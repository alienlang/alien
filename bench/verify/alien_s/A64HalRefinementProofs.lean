-- End-to-end Init-only Lean 4.36.0 refinement proofs over ExtractedA64Hal.lean
-- Covers all 13 extracted AArch64 HW-HAL leaves (4 unprivileged GICv3, 4 unprivileged VirtIO-MMIO,
-- 5 privileged EL1 GICv3 CPU-interface/MPIDR leaves) plus MMIO/atomic alignment-trap safety.
-- Zero sorry, zero sorryAx, zero bv_decide, zero native_decide, zero custom axioms.

import AlienSModel
import ExtractedA64Hal

namespace AlienOS.A64HalRefinementProofs

open AlienSModel
open AlienOS.ExtractedA64Hal

-- =============================================================================
-- Section 0: Internal BitVec / Slice / Fuel arithmetic helpers
-- =============================================================================

private theorem ite_pos {α : Type} {c : Prop} [Decidable c] {a b : α} (h : c) :
    (if c then a else b) = a := by
  simp only [h, ite_true]

private theorem ite_neg {α : Type} {c : Prop} [Decidable c] {a b : α} (h : ¬c) :
    (if c then a else b) = b := by
  simp only [h, ite_false]

private theorem sWord_toInt_small (n : Int) (hlo : -(2 ^ 63 : Int) ≤ n) (hhi : n < 2 ^ 63) :
    (sWord n).toInt = n := by
  unfold sWord
  rw [BitVec.toInt_ofInt, Int.bmod_def]
  have hcast : ((2 ^ 64 : Nat) : Int) = 18446744073709551616 := rfl
  rw [hcast]
  omega

private theorem defaultFuel_ge_2m : 2000000 ≤ defaultFuel := by
  unfold defaultFuel
  have h20 : (2 : Nat) ^ 21 = 2097152 := rfl
  have hpow : (2 : Nat) ^ 21 ≤ 2 ^ 64 := Nat.pow_le_pow_right (by omega) (by omega)
  omega

private theorem slt_iff_toInt_lt (a b : Word) :
    BitVec.slt a b = true ↔ a.toInt < b.toInt := by
  simp [BitVec.slt]

private theorem sle_iff_toInt_le (a b : Word) :
    BitVec.sle a b = true ↔ a.toInt ≤ b.toInt := by
  simp [BitVec.sle]

private theorem slt_false_iff (a b : Word) :
    BitVec.slt a b = false ↔ b.toInt ≤ a.toInt := by
  constructor
  · intro h
    by_cases hlt : a.toInt < b.toInt
    · have : BitVec.slt a b = true := (slt_iff_toInt_lt a b).mpr hlt
      rw [h] at this; cases this
    · omega
  · intro h
    cases hst : BitVec.slt a b with
    | false => rfl
    | true =>
      have := (slt_iff_toInt_lt a b).mp hst
      omega

private theorem sle_false_iff (a b : Word) :
    BitVec.sle a b = false ↔ b.toInt < a.toInt := by
  constructor
  · intro h
    by_cases hle : a.toInt ≤ b.toInt
    · have : BitVec.sle a b = true := (sle_iff_toInt_le a b).mpr hle
      rw [h] at this; cases this
    · omega
  · intro h
    cases hst : BitVec.sle a b with
    | false => rfl
    | true =>
      have := (sle_iff_toInt_le a b).mp hst
      omega

private theorem toNat_eq_toInt_of_nonneg (x : Word) (h : 0 ≤ x.toInt) :
    (x.toNat : Int) = x.toInt := by
  rw [BitVec.toInt_eq_toNat_cond] at h ⊢
  split at h
  · rename_i hlt; simp [hlt]
  · rename_i hge
    have hx : x.toNat < 2 ^ 64 := x.isLt
    omega

private theorem toInt_nonneg_of_toNat_lt (x : Word) (h : x.toNat < 2 ^ 63) :
    0 ≤ x.toInt ∧ x.toInt = (x.toNat : Int) := by
  rw [BitVec.toInt_eq_toNat_cond]
  have h2 : 2 * x.toNat < 2 ^ 64 := by omega
  simp [h2]

private theorem ofNat_add_one (n : Nat) (h : n + 1 < 2 ^ 64) :
    BitVec.ofNat 64 n + sWord 1 = BitVec.ofNat 64 (n + 1) := by
  apply BitVec.eq_of_toNat_eq
  rw [BitVec.toNat_add, BitVec.toNat_ofNat, BitVec.toNat_ofNat]
  have h1 : (sWord 1).toNat = 1 := rfl
  rw [h1, Nat.mod_eq_of_lt (by omega), Nat.mod_eq_of_lt (by omega), Nat.mod_eq_of_lt h]

private theorem byte_and_ff (b : BitVec 8) : b &&& 0xff#8 = b :=
  of_decide_eq_true (forall_byte_of_checkBytes (fun x => decide ((x &&& 0xff#8) = x)) rfl b)

private theorem readLE_bound (data : Nat → UInt8) (pos : Nat) :
    ∀ k, Slice.readLE data pos k < 256 ^ k
  | 0 => by simp [Slice.readLE]
  | k + 1 => by
    unfold Slice.readLE
    have hb : (data pos).toNat < 256 := (data pos).toBitVec.isLt
    have ih := readLE_bound data (pos + 1) k
    have hpow : 256 ^ (k + 1) = 256 * 256 ^ k := Nat.pow_succ'
    omega

private theorem readLE_writeLE_eq (data : Nat → UInt8) (pos : Nat) (v : Word) :
    Slice.readLE (Slice.writeLE data pos 8 v) pos 8 = v.toNat := by
  have hbyte : ∀ j < 8, (Slice.writeLE data pos 8 v (pos + j)).toNat = (v.toNat / 2 ^ (8 * j)) % 256 := by
    intro j hj
    unfold Slice.writeLE
    have hin : pos ≤ pos + j ∧ pos + j < pos + 8 := by omega
    simp only [hin, and_self, ite_true, show pos + j - pos = j by omega]
    simp [Nat.shiftRight_eq_div_pow]
  have hb0 := hbyte 0 (by omega)
  have hb1 := hbyte 1 (by omega)
  have hb2 := hbyte 2 (by omega)
  have hb3 := hbyte 3 (by omega)
  have hb4 := hbyte 4 (by omega)
  have hb5 := hbyte 5 (by omega)
  have hb6 := hbyte 6 (by omega)
  have hb7 := hbyte 7 (by omega)
  simp only [Nat.add_zero] at hb0
  unfold Slice.readLE Slice.readLE Slice.readLE Slice.readLE Slice.readLE Slice.readLE Slice.readLE Slice.readLE Slice.readLE
  simp only [Nat.add_assoc]
  rw [hb0, hb1, hb2, hb3, hb4, hb5, hb6, hb7]
  have hv : v.toNat < 2 ^ 64 := v.isLt
  omega

-- =============================================================================
-- Section 1: General MMIO & Checked Atomic Bounds/Alignment Trap Safety
-- =============================================================================

theorem mmioLoad_traps_on_oob {σ : Type} (w : Nat) (oracle : σ → IoOp → IoReply × σ)
    (s : Slice) (off : Word) (io : IoEnv σ) (hoob : ¬s.inBoundsProp off w) :
    Slice.mmioLoad w oracle s off io = none := by
  unfold Slice.mmioLoad
  rw [ite_neg (fun h => hoob h.1)]

theorem mmioLoad_traps_on_misaligned {σ : Type} (w : Nat) (oracle : σ → IoOp → IoReply × σ)
    (s : Slice) (off : Word) (io : IoEnv σ)
    (hmis : s.base.toNat % w ≠ 0 ∨ off.toNat % w ≠ 0) :
    Slice.mmioLoad w oracle s off io = none := by
  unfold Slice.mmioLoad
  have hna : ¬s.isAligned off w := by
    unfold Slice.isAligned
    omega
  rw [ite_neg (fun h => hna h.2)]

theorem mmioStore_traps_on_invalid {σ : Type} (w : Nat) (oracle : σ → IoOp → IoReply × σ)
    (s : Slice) (off v : Word) (io : IoEnv σ)
    (hbad : ¬s.inBoundsProp off w ∨ ¬s.isAligned off w ∨ ¬valFits w v) :
    Slice.mmioStore w oracle s off v io = none := by
  unfold Slice.mmioStore
  have hn : ¬(s.inBoundsProp off w ∧ s.isAligned off w ∧ valFits w v) := by
    intro ⟨h1, h2, h3⟩
    rcases hbad with h | h | h
    · exact h h1
    · exact h h2
    · exact h h3
  rw [ite_neg hn]

theorem mmioLoad4_aligned_step {σ : Type} (oracle : σ → IoOp → IoReply × σ)
    (s : Slice) (off : Word) (io : IoEnv σ)
    (hb : s.inBoundsProp off 4) (ha : s.isAligned off 4) :
    let (raw, st') := oracle io.state (.mmioLoad s.base 4 off)
    let val := raw.wordVal &&& 0xffffffff#64
    Slice.mmioLoad 4 oracle s off io =
      some (val, { state := st', events := io.events ++ [.mmioLoad s.base 4 off val] }) := by
  unfold Slice.mmioLoad
  rw [ite_pos ⟨hb, ha⟩]
  unfold IoEnv.step IoOp.normalize normalizeReply widthMask mkEvent
  rfl

theorem mmioStore4_aligned_step {σ : Type} (oracle : σ → IoOp → IoReply × σ)
    (s : Slice) (off v : Word) (io : IoEnv σ)
    (hb : s.inBoundsProp off 4) (ha : s.isAligned off 4) (hfit : v.toNat < 2 ^ 32) :
    let (_, st') := oracle io.state (.mmioStore s.base 4 off v)
    Slice.mmioStore 4 oracle s off v io =
      some { state := st', events := io.events ++ [.mmioStore s.base 4 off v] } := by
  unfold Slice.mmioStore
  have hvf : valFits 4 v := Or.inr hfit
  rw [ite_pos ⟨hb, ha, hvf⟩]
  unfold IoEnv.step IoOp.normalize normalizeReply mkEvent
  rfl

theorem atomic_traps_on_base1_off7 (len : Word) (data : Nat → UInt8) (v e d : Word) :
    let s : Slice := { base := 1#64, len := len, data := data }
    Slice.atomicLoadAcq s 7#64 = none ∧
    Slice.atomicStoreRel s 7#64 v = none ∧
    Slice.atomicCas s 7#64 e d = none ∧
    Slice.atomicXadd s 7#64 d = none := by
  let s : Slice := { base := 1#64, len := len, data := data }
  have hna : ¬s.isAligned 7#64 8 := by
    unfold Slice.isAligned
    intro ⟨h1, _⟩
    have : (1#64 : Word).toNat % 8 = 1 := rfl
    change (1#64 : Word).toNat % 8 = 0 at h1
    omega
  refine ⟨?_, ?_, ?_, ?_⟩
  · unfold Slice.atomicLoadAcq; rw [ite_neg (fun h => hna h.2)]
  · unfold Slice.atomicStoreRel; rw [ite_neg (fun h => hna h.2)]
  · unfold Slice.atomicCas; rw [ite_neg (fun h => hna h.2)]
  · unfold Slice.atomicXadd; rw [ite_neg (fun h => hna h.2)]

theorem atomic_cas_spinlock_spec (s : Slice) (off expected desired : Word)
    (hb : s.inBoundsProp off 8) (ha : s.isAligned off 8) :
    let old := BitVec.ofNat 64 (Slice.readLE s.data off.toNat 8)
    ∃ s', Slice.atomicCas s off expected desired = some (old, s') ∧
      (old = expected → Slice.atomicLoadAcq s' off = some desired) ∧
      (old ≠ expected → s' = s) ∧
      (∀ idx, idx < off.toNat ∨ off.toNat + 8 ≤ idx → s'.data idx = s.data idx) := by
  let old := BitVec.ofNat 64 (Slice.readLE s.data off.toNat 8)
  let s' := if old == expected then { s with data := Slice.writeLE s.data off.toNat 8 desired } else s
  have hcas : Slice.atomicCas s off expected desired = some (old, s') := by
    unfold Slice.atomicCas
    rw [ite_pos ⟨hb, ha⟩]
  refine ⟨s', hcas, ?_, ?_, ?_⟩
  · intro heq
    have hs' : s' = { s with data := Slice.writeLE s.data off.toNat 8 desired } := by
      dsimp only [s', old]
      rw [ite_pos (show (BitVec.ofNat 64 (Slice.readLE s.data off.toNat 8) == expected) = true by rw [heq]; exact beq_self_eq_true _)]
    rw [hs']
    unfold Slice.atomicLoadAcq
    have hb' : ({ s with data := Slice.writeLE s.data off.toNat 8 desired }).inBoundsProp off 8 := hb
    have ha' : ({ s with data := Slice.writeLE s.data off.toNat 8 desired }).isAligned off 8 := ha
    rw [ite_pos ⟨hb', ha'⟩]
    exact congrArg some (by rw [readLE_writeLE_eq]; exact BitVec.eq_of_toNat_eq (by rw [BitVec.toNat_ofNat]; exact Nat.mod_eq_of_lt desired.isLt))
  · intro hne
    have hbf : (old == expected) = false := by
      cases h : (old == expected)
      · rfl
      · exfalso; exact hne (beq_iff_eq.mp h)
    simp [s', hbf]
  · intro idx hdisj
    dsimp only [s']
    split
    · unfold Slice.writeLE
      have hnot : ¬(off.toNat ≤ idx ∧ idx < off.toNat + 8) := by omega
      simp [hnot]
    · rfl

theorem atomic_xadd_wraps_and_isolates (s : Slice) (off delta : Word)
    (hb : s.inBoundsProp off 8) (ha : s.isAligned off 8) :
    let old := BitVec.ofNat 64 (Slice.readLE s.data off.toNat 8)
    ∃ s', Slice.atomicXadd s off delta = some (old, s') ∧
      Slice.atomicLoadAcq s' off = some (old + delta) ∧
      (∀ idx, idx < off.toNat ∨ off.toNat + 8 ≤ idx → s'.data idx = s.data idx) := by
  let old := BitVec.ofNat 64 (Slice.readLE s.data off.toNat 8)
  let s' := { s with data := Slice.writeLE s.data off.toNat 8 (old + delta) }
  have hx : Slice.atomicXadd s off delta = some (old, s') := by
    unfold Slice.atomicXadd
    rw [ite_pos ⟨hb, ha⟩]
  refine ⟨s', hx, ?_, ?_⟩
  · unfold Slice.atomicLoadAcq
    have hb' : s'.inBoundsProp off 8 := hb
    have ha' : s'.isAligned off 8 := ha
    rw [ite_pos ⟨hb', ha'⟩]
    exact congrArg some (by rw [readLE_writeLE_eq]; exact BitVec.eq_of_toNat_eq (by rw [BitVec.toNat_ofNat]; exact Nat.mod_eq_of_lt (old + delta).isLt))
  · intro idx hdisj
    dsimp only [s']
    unfold Slice.writeLE
    have hnot : ¬(off.toNat ≤ idx ∧ idx < off.toNat + 8) := by omega
    simp [hnot]

-- =============================================================================
-- Section 2: Unprivileged GICv3 Leaves
-- =============================================================================

theorem gic_intid_allowed_rejects_invalid_args (owners : Slice) (caller_slot intid : Word)
    (hbad : intid.toInt < 0 ∨ 96 ≤ intid.toInt ∨ caller_slot.toInt < 0 ∨ owners.len.toInt < 384) :
    hal_a64_gic_intid_allowed owners caller_slot intid = SRes.ok 0#64 () := by
  unfold hal_a64_gic_intid_allowed
  have h0 : (sWord 0).toInt = 0 := sWord_toInt_small 0 (by omega) (by omega)
  have h96 : (sWord 96).toInt = 96 := sWord_toInt_small 96 (by omega) (by omega)
  have h384 : (sWord 384).toInt = 384 := sWord_toInt_small 384 (by omega) (by omega)
  have hcond : (BitVec.slt intid (sWord 0) || BitVec.sle (sWord 96) intid ||
      BitVec.slt caller_slot (sWord 0) || BitVec.slt owners.len (sWord 384)) = true := by
    rcases hbad with h1 | h2 | h3 | h4
    · have : BitVec.slt intid (sWord 0) = true := (slt_iff_toInt_lt _ _).mpr (by omega)
      simp [this]
    · have : BitVec.sle (sWord 96) intid = true := (sle_iff_toInt_le _ _).mpr (by omega)
      simp [this]
    · have : BitVec.slt caller_slot (sWord 0) = true := (slt_iff_toInt_lt _ _).mpr (by omega)
      simp [this]
    · have : BitVec.slt owners.len (sWord 384) = true := (slt_iff_toInt_lt _ _).mpr (by omega)
      simp [this]
  rw [ite_pos hcond]
  rfl

private theorem gic_intid_mul4_inBounds (owners : Slice) (intid : Word)
    (hlo : 0 ≤ intid.toInt) (hhi : intid.toInt < 96) (hlen : 384 ≤ owners.len.toInt) :
    owners.inBoundsProp (intid * sWord 4) 4 ∧ (intid * sWord 4).toNat = intid.toNat * 4 := by
  have hint_nat : (intid.toNat : Int) = intid.toInt := toNat_eq_toInt_of_nonneg intid hlo
  have hmul_nat : (intid * sWord 4).toNat = intid.toNat * 4 := by
    rw [BitVec.toNat_mul]
    have h4 : (sWord 4).toNat = 4 := rfl
    rw [h4]
    exact Nat.mod_eq_of_lt (by omega)
  have hmul_int : (intid * sWord 4).toInt = (intid.toNat * 4 : Int) := by
    have ⟨_, heq⟩ := toInt_nonneg_of_toNat_lt (intid * sWord 4) (by omega)
    omega
  refine ⟨?_, hmul_nat⟩
  unfold Slice.inBoundsProp
  omega

theorem gic_intid_allowed_total (owners : Slice) (caller_slot intid : Word) :
    ∃ v, hal_a64_gic_intid_allowed owners caller_slot intid = SRes.ok v () ∧ (v = 0#64 ∨ v = 1#64) := by
  by_cases hbad : intid.toInt < 0 ∨ 96 ≤ intid.toInt ∨ caller_slot.toInt < 0 ∨ owners.len.toInt < 384
  · exact ⟨0#64, gic_intid_allowed_rejects_invalid_args owners caller_slot intid hbad, Or.inl rfl⟩
  · have hlo : 0 ≤ intid.toInt := by omega
    have hhi : intid.toInt < 96 := by omega
    have hcs : 0 ≤ caller_slot.toInt := by omega
    have hlen : 384 ≤ owners.len.toInt := by omega
    have ⟨hinb, _⟩ := gic_intid_mul4_inBounds owners intid hlo hhi hlen
    unfold hal_a64_gic_intid_allowed
    have h0 : (sWord 0).toInt = 0 := sWord_toInt_small 0 (by omega) (by omega)
    have h96 : (sWord 96).toInt = 96 := sWord_toInt_small 96 (by omega) (by omega)
    have h384 : (sWord 384).toInt = 384 := sWord_toInt_small 384 (by omega) (by omega)
    have hc1 : BitVec.slt intid (sWord 0) = false := (slt_false_iff _ _).mpr (by omega)
    have hc2 : BitVec.sle (sWord 96) intid = false := (sle_false_iff _ _).mpr (by omega)
    have hc3 : BitVec.slt caller_slot (sWord 0) = false := (slt_false_iff _ _).mpr (by omega)
    have hc4 : BitVec.slt owners.len (sWord 384) = false := (slt_false_iff _ _).mpr (by omega)
    simp only [hc1, hc2, hc3, hc4, Bool.or_self, Bool.false_eq_true, ite_false]
    have hld : Slice.load 4 owners (intid * sWord 4) =
        some (BitVec.ofNat 64 (Slice.readLE owners.data (intid * sWord 4).toNat 4)) := by
      unfold Slice.load; rw [ite_pos hinb]
    rw [hld]
    dsimp only []
    split
    · exact ⟨0#64, rfl, Or.inl rfl⟩
    · split
      · exact ⟨1#64, rfl, Or.inr rfl⟩
      · exact ⟨0#64, rfl, Or.inl rfl⟩

theorem gic_intid_allowed_rejects_negative_owner (owners : Slice) (caller_slot intid : Word)
    (hlo : 0 ≤ intid.toInt) (hhi : intid.toInt < 96) (hlen : 384 ≤ owners.len.toInt)
    (hneg : 2147483648 ≤ Slice.readLE owners.data (intid.toNat * 4) 4) :
    hal_a64_gic_intid_allowed owners caller_slot intid = SRes.ok 0#64 () := by
  by_cases hcs : caller_slot.toInt < 0
  · exact gic_intid_allowed_rejects_invalid_args owners caller_slot intid (Or.inr (Or.inr (Or.inl hcs)))
  · have ⟨hinb, hmul⟩ := gic_intid_mul4_inBounds owners intid hlo hhi hlen
    unfold hal_a64_gic_intid_allowed
    have h0 : (sWord 0).toInt = 0 := sWord_toInt_small 0 (by omega) (by omega)
    have h96 : (sWord 96).toInt = 96 := sWord_toInt_small 96 (by omega) (by omega)
    have h384 : (sWord 384).toInt = 384 := sWord_toInt_small 384 (by omega) (by omega)
    have hc1 : BitVec.slt intid (sWord 0) = false := (slt_false_iff _ _).mpr (by omega)
    have hc2 : BitVec.sle (sWord 96) intid = false := (sle_false_iff _ _).mpr (by omega)
    have hc3 : BitVec.slt caller_slot (sWord 0) = false := (slt_false_iff _ _).mpr (by omega)
    have hc4 : BitVec.slt owners.len (sWord 384) = false := (slt_false_iff _ _).mpr (by omega)
    simp only [hc1, hc2, hc3, hc4, Bool.or_self, Bool.false_eq_true, ite_false]
    have hld : Slice.load 4 owners (intid * sWord 4) =
        some (BitVec.ofNat 64 (Slice.readLE owners.data (intid.toNat * 4) 4)) := by
      unfold Slice.load; rw [ite_pos hinb, hmul]
    rw [hld]
    dsimp only []
    have hlt4 : Slice.readLE owners.data (intid.toNat * 4) 4 < 256 ^ 4 :=
      readLE_bound owners.data (intid.toNat * 4) 4
    have hown_nat : (BitVec.ofNat 64 (Slice.readLE owners.data (intid.toNat * 4) 4)).toNat =
        Slice.readLE owners.data (intid.toNat * 4) 4 := by
      rw [BitVec.toNat_ofNat]; exact Nat.mod_eq_of_lt (by omega)
    have ⟨_, hown_int⟩ := toInt_nonneg_of_toNat_lt (BitVec.ofNat 64 (Slice.readLE owners.data (intid.toNat * 4) 4)) (by omega)
    have h21 : (sWord 2147483648).toInt = 2147483648 := sWord_toInt_small 2147483648 (by omega) (by omega)
    have hge : BitVec.sle (sWord 2147483648) (BitVec.ofNat 64 (Slice.readLE owners.data (intid.toNat * 4) 4)) = true :=
      (sle_iff_toInt_le _ _).mpr (by omega)
    rw [ite_pos hge]
    rfl

theorem gic_intid_allowed_iff (owners : Slice) (caller_slot intid : Word) :
    hal_a64_gic_intid_allowed owners caller_slot intid = SRes.ok 1#64 () ↔
      0 ≤ intid.toInt ∧ intid.toInt < 96 ∧ 0 ≤ caller_slot.toInt ∧ 384 ≤ owners.len.toInt ∧
      Slice.readLE owners.data (intid.toNat * 4) 4 < 2147483648 ∧
      BitVec.ofNat 64 (Slice.readLE owners.data (intid.toNat * 4) 4) = caller_slot := by
  by_cases hbad : intid.toInt < 0 ∨ 96 ≤ intid.toInt ∨ caller_slot.toInt < 0 ∨ owners.len.toInt < 384
  · rw [gic_intid_allowed_rejects_invalid_args owners caller_slot intid hbad]
    constructor
    · intro h; cases h
    · intro ⟨h1, h2, h3, h4, _, _⟩; omega
  · have hlo : 0 ≤ intid.toInt := by omega
    have hhi : intid.toInt < 96 := by omega
    have hcs : 0 ≤ caller_slot.toInt := by omega
    have hlen : 384 ≤ owners.len.toInt := by omega
    have ⟨hinb, hmul⟩ := gic_intid_mul4_inBounds owners intid hlo hhi hlen
    unfold hal_a64_gic_intid_allowed
    have h0 : (sWord 0).toInt = 0 := sWord_toInt_small 0 (by omega) (by omega)
    have h96 : (sWord 96).toInt = 96 := sWord_toInt_small 96 (by omega) (by omega)
    have h384 : (sWord 384).toInt = 384 := sWord_toInt_small 384 (by omega) (by omega)
    have h21 : (sWord 2147483648).toInt = 2147483648 := sWord_toInt_small 2147483648 (by omega) (by omega)
    have hc1 : BitVec.slt intid (sWord 0) = false := (slt_false_iff _ _).mpr (by omega)
    have hc2 : BitVec.sle (sWord 96) intid = false := (sle_false_iff _ _).mpr (by omega)
    have hc3 : BitVec.slt caller_slot (sWord 0) = false := (slt_false_iff _ _).mpr (by omega)
    have hc4 : BitVec.slt owners.len (sWord 384) = false := (slt_false_iff _ _).mpr (by omega)
    simp only [hc1, hc2, hc3, hc4, Bool.or_self, Bool.false_eq_true, ite_false]
    have hld : Slice.load 4 owners (intid * sWord 4) =
        some (BitVec.ofNat 64 (Slice.readLE owners.data (intid.toNat * 4) 4)) := by
      unfold Slice.load; rw [ite_pos hinb, hmul]
    rw [hld]
    dsimp only []
    have hlt4 : Slice.readLE owners.data (intid.toNat * 4) 4 < 256 ^ 4 :=
      readLE_bound owners.data (intid.toNat * 4) 4
    have hown_nat : (BitVec.ofNat 64 (Slice.readLE owners.data (intid.toNat * 4) 4)).toNat =
        Slice.readLE owners.data (intid.toNat * 4) 4 := by
      rw [BitVec.toNat_ofNat]; exact Nat.mod_eq_of_lt (by omega)
    have ⟨_, hown_int⟩ := toInt_nonneg_of_toNat_lt (BitVec.ofNat 64 (Slice.readLE owners.data (intid.toNat * 4) 4)) (by omega)
    by_cases hneg : 2147483648 ≤ Slice.readLE owners.data (intid.toNat * 4) 4
    · have hge : BitVec.sle (sWord 2147483648) (BitVec.ofNat 64 (Slice.readLE owners.data (intid.toNat * 4) 4)) = true :=
        (sle_iff_toInt_le _ _).mpr (by omega)
      rw [ite_pos hge]
      constructor
      · intro h; cases h
      · intro ⟨_, _, _, _, hlt, _⟩; omega
    · have hlt : BitVec.sle (sWord 2147483648) (BitVec.ofNat 64 (Slice.readLE owners.data (intid.toNat * 4) 4)) = false :=
        (sle_false_iff _ _).mpr (by omega)
      rw [ite_neg (by rw [hlt]; decide)]
      by_cases heq : BitVec.ofNat 64 (Slice.readLE owners.data (intid.toNat * 4) 4) = caller_slot
      · rw [ite_pos (by simp [heq])]
        have hs1 : sWord 1 = 1#64 := rfl
        rw [hs1]
        exact ⟨fun _ => ⟨hlo, hhi, hcs, hlen, by omega, heq⟩, fun _ => rfl⟩
      · have hbf : (BitVec.ofNat 64 (Slice.readLE owners.data (intid.toNat * 4) 4) == caller_slot) = false := by
          cases h : (BitVec.ofNat 64 (Slice.readLE owners.data (intid.toNat * 4) 4) == caller_slot)
          · rfl
          · exfalso; exact heq (beq_iff_eq.mp h)
        rw [ite_neg (by rw [hbf]; decide)]
        constructor
        · intro h; cases h
        · intro ⟨_, _, _, _, _, h5⟩; exact absurd h5 heq

theorem gic_spi_enable_rejects_invalid_intid {σ : Type} (gicd : Slice) (intid : Word)
    (oracle : σ → IoOp → IoReply × σ) (io : IoEnv σ)
    (hbad : intid.toInt < 32 ∨ 96 ≤ intid.toInt) :
    hal_a64_gic_spi_enable gicd intid oracle io = SRes.ok (sWord (-1)) io := by
  unfold hal_a64_gic_spi_enable
  have h32 : (sWord 32).toInt = 32 := sWord_toInt_small 32 (by omega) (by omega)
  have h96 : (sWord 96).toInt = 96 := sWord_toInt_small 96 (by omega) (by omega)
  have hc : (BitVec.slt intid (sWord 32) || BitVec.sle (sWord 96) intid) = true := by
    rcases hbad with h1 | h2
    · have : BitVec.slt intid (sWord 32) = true := (slt_iff_toInt_lt _ _).mpr (by omega)
      simp [this]
    · have : BitVec.sle (sWord 96) intid = true := (sle_iff_toInt_le _ _).mpr (by omega)
      simp [this]
  rw [ite_pos hc]

private theorem spi_enable_offsets (intid : Word) (hlo : 32 ≤ intid.toInt) (hhi : intid.toInt < 96) :
    let reg_idx := sShr intid (sWord 5)
    let bit := sShl (sWord 1) (intid &&& sWord 31)
    let igroupr := sWord 128 + reg_idx * sWord 4
    let isenabler := sWord 256 + reg_idx * sWord 4
    (reg_idx.toNat = intid.toNat / 32) ∧
    (igroupr.toNat = 128 + (intid.toNat / 32) * 4) ∧
    (isenabler.toNat = 256 + (intid.toNat / 32) * 4) ∧
    (igroupr.toNat % 4 = 0) ∧
    (isenabler.toNat % 4 = 0) ∧
    (bit.toNat < 2 ^ 32) ∧
    (igroupr.toInt = (igroupr.toNat : Int)) ∧
    (isenabler.toInt = (isenabler.toNat : Int)) ∧
    ((isenabler + sWord 4).toInt = (isenabler.toNat : Int) + 4) := by
  have hint_nat : (intid.toNat : Int) = intid.toInt := toNat_eq_toInt_of_nonneg intid (by omega)
  have hreg : (sShr intid (sWord 5)).toNat = intid.toNat / 32 := by
    unfold sShr
    have h5 : (sWord 5).toNat % 64 = 5 := rfl
    rw [h5, BitVec.toNat_ushiftRight, Nat.shiftRight_eq_div_pow]
  have hreg_le : (sShr intid (sWord 5)).toNat ≤ 2 := by omega
  have hmul : ((sShr intid (sWord 5)) * sWord 4).toNat = (intid.toNat / 32) * 4 := by
    rw [BitVec.toNat_mul, hreg]
    have h4 : (sWord 4).toNat = 4 := rfl
    rw [h4]; exact Nat.mod_eq_of_lt (by omega)
  have hig : (sWord 128 + (sShr intid (sWord 5)) * sWord 4).toNat = 128 + (intid.toNat / 32) * 4 := by
    rw [BitVec.toNat_add, hmul]
    have h128 : (sWord 128).toNat = 128 := rfl
    rw [h128]; exact Nat.mod_eq_of_lt (by omega)
  have his : (sWord 256 + (sShr intid (sWord 5)) * sWord 4).toNat = 256 + (intid.toNat / 32) * 4 := by
    rw [BitVec.toNat_add, hmul]
    have h256 : (sWord 256).toNat = 256 := rfl
    rw [h256]; exact Nat.mod_eq_of_lt (by omega)
  have his4 : ((sWord 256 + (sShr intid (sWord 5)) * sWord 4) + sWord 4).toNat =
      256 + (intid.toNat / 32) * 4 + 4 := by
    rw [BitVec.toNat_add, his]
    have h4 : (sWord 4).toNat = 4 := rfl
    rw [h4]; exact Nat.mod_eq_of_lt (by omega)
  have hmask : (intid &&& sWord 31).toNat < 32 := by
    rw [BitVec.toNat_and]
    have h31 : (sWord 31).toNat = 31 := rfl
    rw [h31]
    have := Nat.and_le_right (n := intid.toNat) (m := 31)
    omega
  have hbit : (sShl (sWord 1) (intid &&& sWord 31)).toNat < 2 ^ 32 := by
    unfold sShl
    rw [BitVec.toNat_shiftLeft]
    have h1 : (sWord 1).toNat = 1 := rfl
    rw [h1, Nat.shiftLeft_eq, Nat.one_mul]
    have hmod : (intid &&& sWord 31).toNat % 64 < 32 := by omega
    have hpow : 2 ^ ((intid &&& sWord 31).toNat % 64) < 2 ^ 32 :=
      Nat.pow_lt_pow_right (by omega) hmod
    have hlt64 : 2 ^ ((intid &&& sWord 31).toNat % 64) < 2 ^ 64 := by omega
    rw [Nat.mod_eq_of_lt hlt64]; exact hpow
  have ⟨_, hig_i⟩ := toInt_nonneg_of_toNat_lt (sWord 128 + (sShr intid (sWord 5)) * sWord 4) (by omega)
  have ⟨_, his_i⟩ := toInt_nonneg_of_toNat_lt (sWord 256 + (sShr intid (sWord 5)) * sWord 4) (by omega)
  have ⟨_, his4_i⟩ := toInt_nonneg_of_toNat_lt ((sWord 256 + (sShr intid (sWord 5)) * sWord 4) + sWord 4) (by omega)
  refine ⟨hreg, hig, his, by omega, by omega, hbit, hig_i, his_i, by omega⟩

theorem gic_spi_enable_rejects_short_slice {σ : Type} (gicd : Slice) (intid : Word)
    (oracle : σ → IoOp → IoReply × σ) (io : IoEnv σ)
    (hlo : 32 ≤ intid.toInt) (hhi : intid.toInt < 96)
    (hshort : gicd.len.toInt < (256 + (intid.toNat / 32) * 4 + 4 : Int)) :
    hal_a64_gic_spi_enable gicd intid oracle io = SRes.ok (sWord (-1)) io := by
  have ⟨_, _, his, _, _, _, _, _, his4⟩ := spi_enable_offsets intid hlo hhi
  unfold hal_a64_gic_spi_enable
  have h32 : (sWord 32).toInt = 32 := sWord_toInt_small 32 (by omega) (by omega)
  have h96 : (sWord 96).toInt = 96 := sWord_toInt_small 96 (by omega) (by omega)
  have hc1 : BitVec.slt intid (sWord 32) = false := (slt_false_iff _ _).mpr (by omega)
  have hc2 : BitVec.sle (sWord 96) intid = false := (sle_false_iff _ _).mpr (by omega)
  simp only [hc1, hc2, Bool.or_self, Bool.false_eq_true, ite_false]
  have hlt : BitVec.slt gicd.len ((sWord 256 + sShr intid (sWord 5) * sWord 4) + sWord 4) = true :=
    (slt_iff_toInt_lt _ _).mpr (by omega)
  rw [ite_pos hlt]

theorem gic_spi_enable_traps_misaligned {σ : Type} (gicd : Slice) (intid : Word)
    (oracle : σ → IoOp → IoReply × σ) (io : IoEnv σ)
    (hlo : 32 ≤ intid.toInt) (hhi : intid.toInt < 96)
    (hlen : (256 + (intid.toNat / 32) * 4 + 4 : Int) ≤ gicd.len.toInt)
    (hmis : gicd.base.toNat % 4 ≠ 0) :
    hal_a64_gic_spi_enable gicd intid oracle io = SRes.trap io := by
  have ⟨_, _, his, _, _, _, _, _, his4⟩ := spi_enable_offsets intid hlo hhi
  unfold hal_a64_gic_spi_enable
  have h32 : (sWord 32).toInt = 32 := sWord_toInt_small 32 (by omega) (by omega)
  have h96 : (sWord 96).toInt = 96 := sWord_toInt_small 96 (by omega) (by omega)
  have hc1 : BitVec.slt intid (sWord 32) = false := (slt_false_iff _ _).mpr (by omega)
  have hc2 : BitVec.sle (sWord 96) intid = false := (sle_false_iff _ _).mpr (by omega)
  have hc3 : BitVec.slt gicd.len ((sWord 256 + sShr intid (sWord 5) * sWord 4) + sWord 4) = false :=
    (slt_false_iff _ _).mpr (by omega)
  simp only [hc1, hc2, hc3, Bool.or_self, Bool.false_eq_true, ite_false]
  rw [mmioLoad_traps_on_misaligned 4 oracle gicd _ io (Or.inl hmis)]

theorem gic_spi_enable_exact_trace {σ : Type} (gicd : Slice) (intid : Word)
    (oracle : σ → IoOp → IoReply × σ) (io : IoEnv σ)
    (hlo : 32 ≤ intid.toInt) (hhi : intid.toInt < 96)
    (hlen : (256 + (intid.toNat / 32) * 4 + 4 : Int) ≤ gicd.len.toInt)
    (halign : gicd.base.toNat % 4 = 0) :
    let reg_idx := sShr intid (sWord 5)
    let bit := sShl (sWord 1) (intid &&& sWord 31)
    let igroupr := sWord 128 + reg_idx * sWord 4
    let isenabler := sWord 256 + reg_idx * sWord 4
    let (r1, st1) := oracle io.state (.mmioLoad gicd.base 4 igroupr)
    let cur := r1.wordVal &&& 0xffffffff#64
    let (_, st2) := oracle st1 (.mmioStore gicd.base 4 igroupr (cur ||| bit))
    let (_, st3) := oracle st2 (.mmioStore gicd.base 4 isenabler bit)
    hal_a64_gic_spi_enable gicd intid oracle io =
      SRes.ok 0#64 {
        state := st3,
        events := io.events ++ [
          .mmioLoad gicd.base 4 igroupr cur,
          .mmioStore gicd.base 4 igroupr (cur ||| bit),
          .mmioStore gicd.base 4 isenabler bit
        ]
      } := by
  have ⟨_, hig, his, hig_al, his_al, hbit_lt, hig_i, his_i, his4⟩ := spi_enable_offsets intid hlo hhi
  unfold hal_a64_gic_spi_enable
  have h32 : (sWord 32).toInt = 32 := sWord_toInt_small 32 (by omega) (by omega)
  have h96 : (sWord 96).toInt = 96 := sWord_toInt_small 96 (by omega) (by omega)
  have hc1 : BitVec.slt intid (sWord 32) = false := (slt_false_iff _ _).mpr (by omega)
  have hc2 : BitVec.sle (sWord 96) intid = false := (sle_false_iff _ _).mpr (by omega)
  have hc3 : BitVec.slt gicd.len ((sWord 256 + sShr intid (sWord 5) * sWord 4) + sWord 4) = false :=
    (slt_false_iff _ _).mpr (by omega)
  simp only [hc1, hc2, hc3, Bool.or_self, Bool.false_eq_true, ite_false]
  let igroupr := sWord 128 + sShr intid (sWord 5) * sWord 4
  let isenabler := sWord 256 + sShr intid (sWord 5) * sWord 4
  let bit := sShl (sWord 1) (intid &&& sWord 31)
  have hbin_ig : gicd.inBoundsProp igroupr 4 := by
    unfold Slice.inBoundsProp
    have h1 : igroupr.toInt = (igroupr.toNat : Int) := hig_i
    have h2 : igroupr.toNat = 128 + (intid.toNat / 32) * 4 := hig
    omega
  have hbin_is : gicd.inBoundsProp isenabler 4 := by
    unfold Slice.inBoundsProp
    have h1 : isenabler.toInt = (isenabler.toNat : Int) := his_i
    have h2 : isenabler.toNat = 256 + (intid.toNat / 32) * 4 := his
    omega
  have hal_ig : gicd.isAligned igroupr 4 := ⟨halign, hig_al⟩
  have hal_is : gicd.isAligned isenabler 4 := ⟨halign, his_al⟩
  rw [mmioLoad4_aligned_step oracle gicd igroupr io hbin_ig hal_ig]
  dsimp only []
  let cur := (oracle io.state (.mmioLoad gicd.base 4 igroupr)).1.wordVal &&& 0xffffffff#64
  have hcur_lt : cur.toNat < 2 ^ 32 := by
    have : cur.toNat = ((oracle io.state (.mmioLoad gicd.base 4 igroupr)).1.wordVal).toNat &&& 0xffffffff := by
      simp [cur, BitVec.toNat_and]
    rw [this]
    have := Nat.and_le_right (n := ((oracle io.state (.mmioLoad gicd.base 4 igroupr)).1.wordVal).toNat) (m := 0xffffffff)
    omega
  have hor_lt : (cur ||| bit).toNat < 2 ^ 32 := by
    rw [BitVec.toNat_or]
    exact Nat.or_lt_two_pow hcur_lt hbit_lt
  rw [mmioStore4_aligned_step oracle gicd igroupr (cur ||| bit) _ hbin_ig hal_ig hor_lt]
  dsimp only []
  rw [mmioStore4_aligned_step oracle gicd isenabler bit _ hbin_is hal_is hbit_lt]
  dsimp only []
  simp only [List.append_assoc]
  rfl

theorem gic_dist_enable_rejects_short_slice {σ : Type} (gicd : Slice)
    (oracle : σ → IoOp → IoReply × σ) (io : IoEnv σ)
    (hshort : gicd.len.toInt < 4) :
    hal_a64_gic_dist_enable gicd oracle io = SRes.ok (sWord (-1)) io := by
  unfold hal_a64_gic_dist_enable
  have h4 : (sWord 4).toInt = 4 := sWord_toInt_small 4 (by omega) (by omega)
  have hc : BitVec.slt gicd.len (sWord 4) = true := (slt_iff_toInt_lt _ _).mpr (by omega)
  rw [ite_pos hc]

theorem gic_dist_enable_traps_misaligned {σ : Type} (gicd : Slice)
    (oracle : σ → IoOp → IoReply × σ) (io : IoEnv σ)
    (hlen : 4 ≤ gicd.len.toInt) (hmis : gicd.base.toNat % 4 ≠ 0) :
    hal_a64_gic_dist_enable gicd oracle io = SRes.trap io := by
  unfold hal_a64_gic_dist_enable
  have h4 : (sWord 4).toInt = 4 := sWord_toInt_small 4 (by omega) (by omega)
  have hc : BitVec.slt gicd.len (sWord 4) = false := (slt_false_iff _ _).mpr (by omega)
  simp only [hc, Bool.false_eq_true, ite_false]
  rw [mmioLoad_traps_on_misaligned 4 oracle gicd (sWord 0) io (Or.inl hmis)]

theorem gic_dist_enable_loop0_clear_immediate {σ : Type} (f : Nat)
    (oracle : σ → IoOp → IoReply × σ) (gicd : Slice) (io : IoEnv σ)
    (hlen : 4 ≤ gicd.len.toInt) (halign : gicd.base.toNat % 4 = 0)
    (hclr : (((oracle io.state (.mmioLoad gicd.base 4 0#64)).1.wordVal &&& 0xffffffff#64) &&& sWord 2147483648) = 0#64) :
    let (raw, st') := oracle io.state (.mmioLoad gicd.base 4 0#64)
    let val := raw.wordVal &&& 0xffffffff#64
    hal_a64_gic_dist_enable_loop_0 (f + 2) oracle gicd 0#64 0#64 io =
      SRes.ok (Flow.next (1#64, 0#64)) { state := st', events := io.events ++ [.mmioLoad gicd.base 4 0#64 val] } := by
  unfold hal_a64_gic_dist_enable_loop_0
  have hc1 : BitVec.slt 0#64 (sWord 1000000) = true := by decide
  have hc2 : (0#64 == sWord 0) = true := rfl
  simp only [hc1, hc2, Bool.and_self, Bool.not_true, Bool.false_eq_true, ite_false]
  have hb : gicd.inBoundsProp 0#64 4 := by
    unfold Slice.inBoundsProp
    have h0 : (0#64 : Word).toInt = 0 := rfl
    omega
  have ha : gicd.isAligned 0#64 4 := ⟨halign, rfl⟩
  have hs0 : sWord 0 = 0#64 := rfl
  rw [hs0, mmioLoad4_aligned_step oracle gicd 0#64 io hb ha]
  dsimp only []
  rw [ite_pos (by rw [hclr]; rfl)]
  unfold hal_a64_gic_dist_enable_loop_0
  have hne : (sWord 1 == sWord 0) = false := rfl
  simp only [hne, Bool.and_false, Bool.not_false, ite_true]
  rfl

private theorem gic_dist_loop0_timeout_aux {σ : Type}
    (oracle : σ → IoOp → IoReply × σ) (gicd : Slice)
    (hlen : 4 ≤ gicd.len.toInt) (halign : gicd.base.toNat % 4 = 0)
    (hbusy : ∀ st, (((oracle st (.mmioLoad gicd.base 4 0#64)).1.wordVal &&& 0xffffffff#64) &&& sWord 2147483648) ≠ 0#64) :
    ∀ k f (spins : Nat) (io : IoEnv σ),
      spins + k = 1000000 → k < f →
      ∃ (st' : σ) (polls : List IoEvent),
        polls.length = k ∧
        (∀ e ∈ polls, ∃ v, e = .mmioLoad gicd.base 4 0#64 v) ∧
        hal_a64_gic_dist_enable_loop_0 f oracle gicd 0#64 (BitVec.ofNat 64 spins) io =
          SRes.ok (Flow.next (0#64, BitVec.ofNat 64 1000000)) { state := st', events := io.events ++ polls }
  | 0, f, spins, io, hsum, hf => by
    cases f with
    | zero => omega
    | succ f' =>
      have hsp : spins = 1000000 := by omega
      subst hsp
      unfold hal_a64_gic_dist_enable_loop_0
      have hc : BitVec.slt (BitVec.ofNat 64 1000000) (sWord 1000000) = false := by decide
      exact ⟨io.state, [], rfl, fun _ h => by simp at h, by simp [hc]⟩
  | k + 1, f, spins, io, hsum, hf => by
    cases f with
    | zero => omega
    | succ f' =>
      unfold hal_a64_gic_dist_enable_loop_0
      have hsp_n : (BitVec.ofNat 64 spins).toNat = spins := by rw [BitVec.toNat_ofNat]; exact Nat.mod_eq_of_lt (by omega)
      have ⟨_, hsp_i⟩ := toInt_nonneg_of_toNat_lt (BitVec.ofNat 64 spins) (by omega)
      have h1m : (sWord 1000000).toInt = 1000000 := sWord_toInt_small 1000000 (by omega) (by omega)
      have hlt : BitVec.slt (BitVec.ofNat 64 spins) (sWord 1000000) = true :=
        (slt_iff_toInt_lt _ _).mpr (by omega)
      have hok0 : (0#64 == sWord 0) = true := rfl
      simp only [hlt, hok0, Bool.and_self, Bool.not_true, Bool.false_eq_true, ite_false]
      have hb : gicd.inBoundsProp 0#64 4 := by
        unfold Slice.inBoundsProp; have h0 : (0#64 : Word).toInt = 0 := rfl; omega
      have ha : gicd.isAligned 0#64 4 := ⟨halign, rfl⟩
      have hs0 : sWord 0 = 0#64 := rfl
      rw [hs0, mmioLoad4_aligned_step oracle gicd 0#64 io hb ha]
      dsimp only []
      have hnz := hbusy io.state
      have hbf : (((oracle io.state (.mmioLoad gicd.base 4 0#64)).1.wordVal &&& 0xffffffff#64) &&& sWord 2147483648 == 0#64) = false := by
        cases h : (((oracle io.state (.mmioLoad gicd.base 4 0#64)).1.wordVal &&& 0xffffffff#64) &&& sWord 2147483648 == 0#64)
        · rfl
        · exfalso; exact hnz (beq_iff_eq.mp h)
      rw [ite_neg (by rw [hbf]; decide)]
      rw [ofNat_add_one spins (by omega)]
      let v0 := (oracle io.state (.mmioLoad gicd.base 4 0#64)).1.wordVal &&& 0xffffffff#64
      obtain ⟨st', polls', hplen, hpall, hrec⟩ := gic_dist_loop0_timeout_aux oracle gicd hlen halign hbusy k f' (spins + 1)
        { state := (oracle io.state (.mmioLoad gicd.base 4 0#64)).2,
          events := io.events ++ [.mmioLoad gicd.base 4 0#64 v0] }
        (by omega) (by omega)
      refine ⟨st', .mmioLoad gicd.base 4 0#64 v0 :: polls', ?_, ?_, ?_⟩
      · simp [hplen]
      · intro e he
        simp only [List.mem_cons] at he
        rcases he with rfl | hm
        · exact ⟨v0, rfl⟩
        · exact hpall e hm
      · rw [hrec]; simp [List.append_assoc]

theorem gic_dist_enable_timeout_returns_neg2 {σ : Type} (gicd : Slice)
    (oracle : σ → IoOp → IoReply × σ) (io : IoEnv σ)
    (hlen : 4 ≤ gicd.len.toInt) (halign : gicd.base.toNat % 4 = 0)
    (hbusy : ∀ st, (((oracle st (.mmioLoad gicd.base 4 0#64)).1.wordVal &&& 0xffffffff#64) &&& sWord 2147483648) ≠ 0#64) :
    let cur := (oracle io.state (.mmioLoad gicd.base 4 0#64)).1.wordVal &&& 0xffffffff#64
    ∃ (st' : σ) (polls : List IoEvent),
      polls.length = 1000000 ∧
      (∀ e ∈ polls, ∃ v, e = .mmioLoad gicd.base 4 0#64 v) ∧
      hal_a64_gic_dist_enable gicd oracle io =
        SRes.ok (sWord (-2)) {
          state := st',
          events := io.events ++ [
            .mmioLoad gicd.base 4 0#64 cur,
            .mmioStore gicd.base 4 0#64 (cur &&& sWord 4294967288),
            .fence .seq
          ] ++ polls
        } := by
  unfold hal_a64_gic_dist_enable
  have h4 : (sWord 4).toInt = 4 := sWord_toInt_small 4 (by omega) (by omega)
  have hc : BitVec.slt gicd.len (sWord 4) = false := (slt_false_iff _ _).mpr (by omega)
  simp only [hc, Bool.false_eq_true, ite_false]
  have hb : gicd.inBoundsProp 0#64 4 := by
    unfold Slice.inBoundsProp; have h0 : (0#64 : Word).toInt = 0 := rfl; omega
  have ha : gicd.isAligned 0#64 4 := ⟨halign, rfl⟩
  have hs0 : sWord 0 = 0#64 := rfl
  rw [hs0, mmioLoad4_aligned_step oracle gicd 0#64 io hb ha]
  dsimp only []
  let cur := (oracle io.state (.mmioLoad gicd.base 4 0#64)).1.wordVal &&& 0xffffffff#64
  have hfit : (cur &&& sWord 4294967288).toNat < 2 ^ 32 := by
    rw [BitVec.toNat_and]
    have hm : (sWord 4294967288).toNat = 4294967288 := rfl
    rw [hm]
    have := Nat.and_le_right (n := cur.toNat) (m := 4294967288)
    omega
  rw [mmioStore4_aligned_step oracle gicd 0#64 (cur &&& sWord 4294967288) _ hb ha hfit]
  dsimp only []
  let st3 := (oracle (oracle (oracle io.state (.mmioLoad gicd.base 4 0#64)).2 (.mmioStore gicd.base 4 0#64 (cur &&& sWord 4294967288))).2 (.fence .seq)).2
  let io4 : IoEnv σ := {
    state := st3,
    events := io.events ++ [.mmioLoad gicd.base 4 0#64 cur, .mmioStore gicd.base 4 0#64 (cur &&& sWord 4294967288), .fence .seq]
  }
  have hio4_eq : sFence oracle FenceKind.seq
      { state := (oracle (oracle io.state (.mmioLoad gicd.base 4 0#64)).2 (.mmioStore gicd.base 4 0#64 (cur &&& sWord 4294967288))).2,
        events := (io.events ++ [.mmioLoad gicd.base 4 0#64 cur]) ++ [.mmioStore gicd.base 4 0#64 (cur &&& sWord 4294967288)] } = io4 := by
    unfold sFence IoEnv.step IoOp.normalize normalizeReply mkEvent
    dsimp only [io4, st3]; simp only [List.append_assoc]; rfl
  rw [hio4_eq]
  have hfuel : 1000000 < defaultFuel := by have := defaultFuel_ge_2m; omega
  obtain ⟨st', polls, hplen, hpall, hloop⟩ :=
    gic_dist_loop0_timeout_aux oracle gicd hlen halign hbusy 1000000 defaultFuel 0 io4 rfl hfuel
  have h0b : (BitVec.ofNat 64 0) = 0#64 := rfl
  rw [h0b] at hloop
  rw [hloop]
  exact ⟨st', polls, hplen, hpall, rfl⟩

-- Simple latching GICD_CTLR oracle (stores update the 32-bit register immediately, RWP = 0)
private def gicdLatchOracle (st : Word) (op : IoOp) : IoReply × Word :=
  match op with
  | .mmioLoad _ 4 _ => (.word st, st)
  | .mmioStore _ 4 _ v => (.unit, v &&& 0xffffffff#64)
  | _ => (.unit, st)

private theorem mask32_id (x : Word) (hx : x.toNat < 2 ^ 32) : x &&& 0xffffffff#64 = x := by
  apply BitVec.eq_of_getLsbD_eq; intro i hi
  rw [BitVec.getLsbD_and]
  by_cases hi32 : i < 32
  · have ht : (0xffffffff#64 : Word).getLsbD i = true := by
      rw [BitVec.getLsbD_eq_getElem hi, BitVec.getElem_eq_testBit_toNat]
      have : (0xffffffff#64 : Word).toNat = 2 ^ 32 - 1 := rfl
      rw [this, Nat.testBit_two_pow_sub_one]; exact decide_eq_true hi32
    simp [ht]
  · have hf : x.getLsbD i = false := by
      rw [BitVec.getLsbD_eq_getElem hi, BitVec.getElem_eq_testBit_toNat, Nat.testBit_eq_decide_div_mod_eq]
      have hpow : 2 ^ 32 ≤ 2 ^ i := Nat.pow_le_pow_right (by omega) (by omega)
      have hq : x.toNat / 2 ^ i = 0 := Nat.div_eq_of_lt (by omega)
      simp [hq]
    simp [hf]

private theorem rwp0_of_lt_2pow31 (x : Word) (hx : x.toNat < 2 ^ 31) :
    x &&& sWord 2147483648 = 0#64 := by
  apply BitVec.eq_of_getLsbD_eq; intro i hi
  rw [BitVec.getLsbD_and]
  by_cases hi31 : i = 31
  · subst hi31
    have hf : x.getLsbD 31 = false := by
      rw [BitVec.getLsbD_eq_getElem (by omega), BitVec.getElem_eq_testBit_toNat, Nat.testBit_eq_decide_div_mod_eq]
      have hq : x.toNat / 2 ^ 31 = 0 := Nat.div_eq_of_lt hx
      simp [hq]
    rw [hf]; rfl
  · have hm : (sWord 2147483648).getLsbD i = false := by
      rw [BitVec.getLsbD_eq_getElem hi, BitVec.getElem_eq_testBit_toNat]
      have : (sWord 2147483648).toNat = 2 ^ 31 := rfl
      rw [this, Nat.testBit_two_pow]; exact decide_eq_false (Ne.symm hi31)
    simp [hm]

private theorem gic_dist_loop1_clear_immediate {σ : Type} (f : Nat)
    (oracle : σ → IoOp → IoReply × σ) (gicd : Slice) (io : IoEnv σ)
    (hlen : 4 ≤ gicd.len.toInt) (halign : gicd.base.toNat % 4 = 0)
    (hclr : (((oracle io.state (.mmioLoad gicd.base 4 0#64)).1.wordVal &&& 0xffffffff#64) &&& sWord 2147483648) = 0#64) :
    let (raw, st') := oracle io.state (.mmioLoad gicd.base 4 0#64)
    let val := raw.wordVal &&& 0xffffffff#64
    hal_a64_gic_dist_enable_loop_1 (f + 2) oracle gicd 0#64 0#64 io =
      SRes.ok (Flow.next (1#64, 0#64)) { state := st', events := io.events ++ [.mmioLoad gicd.base 4 0#64 val] } := by
  unfold hal_a64_gic_dist_enable_loop_1
  have hc1 : BitVec.slt 0#64 (sWord 1000000) = true := by decide
  have hc2 : (0#64 == sWord 0) = true := rfl
  simp only [hc1, hc2, Bool.and_self, Bool.not_true, Bool.false_eq_true, ite_false]
  have hb : gicd.inBoundsProp 0#64 4 := by
    unfold Slice.inBoundsProp; have h0 : (0#64 : Word).toInt = 0 := rfl; omega
  have ha : gicd.isAligned 0#64 4 := ⟨halign, rfl⟩
  have hs0 : sWord 0 = 0#64 := rfl
  rw [hs0, mmioLoad4_aligned_step oracle gicd 0#64 io hb ha]
  dsimp only []
  rw [ite_pos (by rw [hclr]; rfl)]
  unfold hal_a64_gic_dist_enable_loop_1
  have hne : (sWord 1 == sWord 0) = false := rfl
  simp only [hne, Bool.and_false, Bool.not_false, ite_true]
  rfl

private theorem gic_dist_loop2_clear_immediate {σ : Type} (f : Nat)
    (oracle : σ → IoOp → IoReply × σ) (gicd : Slice) (io : IoEnv σ)
    (hlen : 4 ≤ gicd.len.toInt) (halign : gicd.base.toNat % 4 = 0)
    (hclr : (((oracle io.state (.mmioLoad gicd.base 4 0#64)).1.wordVal &&& 0xffffffff#64) &&& sWord 2147483648) = 0#64) :
    let (raw, st') := oracle io.state (.mmioLoad gicd.base 4 0#64)
    let val := raw.wordVal &&& 0xffffffff#64
    hal_a64_gic_dist_enable_loop_2 (f + 2) oracle gicd 0#64 0#64 io =
      SRes.ok (Flow.next (1#64, 0#64)) { state := st', events := io.events ++ [.mmioLoad gicd.base 4 0#64 val] } := by
  unfold hal_a64_gic_dist_enable_loop_2
  have hc1 : BitVec.slt 0#64 (sWord 1000000) = true := by decide
  have hc2 : (0#64 == sWord 0) = true := rfl
  simp only [hc1, hc2, Bool.and_self, Bool.not_true, Bool.false_eq_true, ite_false]
  have hb : gicd.inBoundsProp 0#64 4 := by
    unfold Slice.inBoundsProp; have h0 : (0#64 : Word).toInt = 0 := rfl; omega
  have ha : gicd.isAligned 0#64 4 := ⟨halign, rfl⟩
  have hs0 : sWord 0 = 0#64 := rfl
  rw [hs0, mmioLoad4_aligned_step oracle gicd 0#64 io hb ha]
  dsimp only []
  rw [ite_pos (by rw [hclr]; rfl)]
  unfold hal_a64_gic_dist_enable_loop_2
  have hne : (sWord 1 == sWord 0) = false := rfl
  simp only [hne, Bool.and_false, Bool.not_false, ite_true]
  rfl

theorem gic_dist_enable_latch_exact_trace (gicd : Slice) (init_ctlr : Word) (events : List IoEvent)
    (hlen : 4 ≤ gicd.len.toInt) (halign : gicd.base.toNat % 4 = 0)
    (hinit : init_ctlr.toNat < 2 ^ 31) :
    let v1 := init_ctlr &&& sWord 4294967288
    let v2 := v1 ||| sWord 16
    let v3 := v2 ||| sWord 2
    hal_a64_gic_dist_enable gicd gicdLatchOracle { state := init_ctlr, events := events } =
      SRes.ok 0#64 {
        state := v3,
        events := events ++ [
          .mmioLoad gicd.base 4 0#64 init_ctlr,
          .mmioStore gicd.base 4 0#64 v1,
          .fence .seq,
          .mmioLoad gicd.base 4 0#64 v1,
          .mmioLoad gicd.base 4 0#64 v1,
          .mmioStore gicd.base 4 0#64 v2,
          .fence .seq,
          .mmioLoad gicd.base 4 0#64 v2,
          .mmioLoad gicd.base 4 0#64 v2,
          .mmioStore gicd.base 4 0#64 v3,
          .fence .seq,
          .mmioLoad gicd.base 4 0#64 v3,
          .mmioLoad gicd.base 4 0#64 v3,
          .fence .seq
        ]
      } := by
  let v1 := init_ctlr &&& sWord 4294967288
  let v2 := v1 ||| sWord 16
  let v3 := v2 ||| sWord 2
  have hv1_lt : v1.toNat < 2 ^ 31 := by
    rw [BitVec.toNat_and]
    have := Nat.and_le_left (n := init_ctlr.toNat) (m := (sWord 4294967288).toNat)
    omega
  have hv2_lt : v2.toNat < 2 ^ 31 := by
    rw [BitVec.toNat_or]
    have h16 : (sWord 16).toNat < 2 ^ 31 := by decide
    exact Nat.or_lt_two_pow hv1_lt h16
  have hv3_lt : v3.toNat < 2 ^ 31 := by
    rw [BitVec.toNat_or]
    have h2 : (sWord 2).toNat < 2 ^ 31 := by decide
    exact Nat.or_lt_two_pow hv2_lt h2
  have hv1_7 : v1 &&& sWord 7 = 0#64 := by
    apply BitVec.eq_of_getLsbD_eq; intro i hi
    simp only [v1, BitVec.getLsbD_and, BitVec.getLsbD_zero]
    by_cases hi3 : i < 3
    · match i with
      | 0 => simp [sWord]
      | 1 => simp [sWord]
      | 2 => simp [sWord]
    · have hf : (sWord 7).getLsbD i = false := by
        rw [BitVec.getLsbD_eq_getElem hi, BitVec.getElem_eq_testBit_toNat]
        have : (sWord 7).toNat = 2 ^ 3 - 1 := rfl
        rw [this, Nat.testBit_two_pow_sub_one]; exact decide_eq_false (by omega)
      simp [hf]
  have hv2_7 : v2 &&& sWord 7 = 0#64 := by
    apply BitVec.eq_of_getLsbD_eq; intro i hi
    simp only [v2, BitVec.getLsbD_and, BitVec.getLsbD_or, BitVec.getLsbD_zero]
    by_cases hi3 : i < 3
    · match i with
      | 0 => simp [v1, sWord]
      | 1 => simp [v1, sWord]
      | 2 => simp [v1, sWord]
    · have hf : (sWord 7).getLsbD i = false := by
        rw [BitVec.getLsbD_eq_getElem hi, BitVec.getElem_eq_testBit_toNat]
        have : (sWord 7).toNat = 2 ^ 3 - 1 := rfl
        rw [this, Nat.testBit_two_pow_sub_one]; exact decide_eq_false (by omega)
      simp [hf]
  have hv2_16 : v2 &&& sWord 16 = sWord 16 := by
    apply BitVec.eq_of_getLsbD_eq; intro i hi
    simp only [v2, BitVec.getLsbD_and, BitVec.getLsbD_or]
    cases (sWord 16).getLsbD i <;> simp
  have hv3_18 : v3 &&& sWord 18 = sWord 18 := by
    apply BitVec.eq_of_getLsbD_eq; intro i hi
    simp only [v3, v2, BitVec.getLsbD_and, BitVec.getLsbD_or]
    by_cases h1 : i = 1
    · subst h1; simp [sWord]
    · by_cases h4 : i = 4
      · subst h4; simp [sWord]
      · have hf : (sWord 18).getLsbD i = false := by
          rw [BitVec.getLsbD_eq_getElem hi, BitVec.getElem_eq_testBit_toNat, Nat.testBit_eq_decide_div_mod_eq]
          have : (sWord 18).toNat = 18 := rfl
          rw [this]
          match i with
          | 0 => rfl
          | 1 => exact absurd rfl h1
          | 2 => rfl
          | 3 => rfl
          | 4 => exact absurd rfl h4
          | k + 5 =>
            have hpow : 32 ≤ 2 ^ (k + 5) := by
              have : 2 ^ 5 ≤ 2 ^ (k + 5) := Nat.pow_le_pow_right (by omega) (by omega)
              omega
            have hq : 18 / 2 ^ (k + 5) = 0 := Nat.div_eq_of_lt (by omega)
            simp [hq]
        simp [hf]
  have hb : gicd.inBoundsProp 0#64 4 := by
    unfold Slice.inBoundsProp; have h0 : (0#64 : Word).toInt = 0 := rfl; omega
  have ha : gicd.isAligned 0#64 4 := ⟨halign, rfl⟩
  have h4 : (sWord 4).toInt = 4 := sWord_toInt_small 4 (by omega) (by omega)
  have hc : BitVec.slt gicd.len (sWord 4) = false := (slt_false_iff _ _).mpr (by omega)
  have hdf : defaultFuel = (defaultFuel - 2) + 2 := by have := defaultFuel_ge_2m; omega
  have hs0 : sWord 0 = 0#64 := rfl
  unfold hal_a64_gic_dist_enable
  rw [ite_neg (by rw [hc]; decide)]
  rw [hs0]
  rw [mmioLoad4_aligned_step gicdLatchOracle gicd 0#64 _ hb ha]
  dsimp only [gicdLatchOracle, IoReply.wordVal]
  rw [mask32_id init_ctlr (by omega)]
  rw [mmioStore4_aligned_step gicdLatchOracle gicd 0#64 v1 _ hb ha (by omega)]
  dsimp only [gicdLatchOracle]
  rw [mask32_id v1 (by omega)]
  have hf1 : sFence gicdLatchOracle FenceKind.seq
      { state := v1, events := (events ++ [.mmioLoad gicd.base 4 0#64 init_ctlr]) ++ [.mmioStore gicd.base 4 0#64 v1] } =
      { state := v1, events := ((events ++ [.mmioLoad gicd.base 4 0#64 init_ctlr]) ++ [.mmioStore gicd.base 4 0#64 v1]) ++ [.fence .seq] } := rfl
  rw [hf1, hdf]
  rw [gic_dist_enable_loop0_clear_immediate (defaultFuel - 2) gicdLatchOracle gicd _ hlen halign
      (by change (v1 &&& 0xffffffff#64) &&& sWord 2147483648 = 0#64; rw [mask32_id v1 (by omega)]; exact rwp0_of_lt_2pow31 v1 hv1_lt)]
  dsimp only [gicdLatchOracle, IoReply.wordVal]
  rw [mask32_id v1 (by omega)]
  rw [ite_neg (by decide)]
  rw [mmioLoad4_aligned_step gicdLatchOracle gicd 0#64 _ hb ha]
  dsimp only [gicdLatchOracle, IoReply.wordVal]
  rw [mask32_id v1 (by omega), hv1_7]
  rw [ite_neg (by decide)]
  rw [mmioStore4_aligned_step gicdLatchOracle gicd 0#64 v2 _ hb ha (by omega)]
  dsimp only [gicdLatchOracle]
  rw [mask32_id v2 (by omega)]
  have hf2 : ∀ evs, sFence gicdLatchOracle FenceKind.seq { state := v2, events := evs } =
      { state := v2, events := evs ++ [.fence .seq] } := fun _ => rfl
  rw [hf2]
  rw [gic_dist_loop1_clear_immediate (defaultFuel - 2) gicdLatchOracle gicd _ hlen halign
      (by change (v2 &&& 0xffffffff#64) &&& sWord 2147483648 = 0#64; rw [mask32_id v2 (by omega)]; exact rwp0_of_lt_2pow31 v2 hv2_lt)]
  dsimp only [gicdLatchOracle, IoReply.wordVal]
  rw [mask32_id v2 (by omega)]
  rw [ite_neg (by decide)]
  rw [mmioLoad4_aligned_step gicdLatchOracle gicd 0#64 _ hb ha]
  dsimp only [gicdLatchOracle, IoReply.wordVal]
  rw [mask32_id v2 (by omega), hv2_16, hv2_7]
  rw [ite_neg (by decide)]
  rw [mmioStore4_aligned_step gicdLatchOracle gicd 0#64 v3 _ hb ha (by omega)]
  dsimp only [gicdLatchOracle]
  rw [mask32_id v3 (by omega)]
  have hf3 : ∀ evs, sFence gicdLatchOracle FenceKind.seq { state := v3, events := evs } =
      { state := v3, events := evs ++ [.fence .seq] } := fun _ => rfl
  rw [hf3]
  rw [gic_dist_loop2_clear_immediate (defaultFuel - 2) gicdLatchOracle gicd _ hlen halign
      (by change (v3 &&& 0xffffffff#64) &&& sWord 2147483648 = 0#64; rw [mask32_id v3 (by omega)]; exact rwp0_of_lt_2pow31 v3 hv3_lt)]
  dsimp only [gicdLatchOracle, IoReply.wordVal]
  rw [mask32_id v3 (by omega)]
  rw [ite_neg (by decide)]
  rw [mmioLoad4_aligned_step gicdLatchOracle gicd 0#64 _ hb ha]
  dsimp only [gicdLatchOracle, IoReply.wordVal]
  rw [mask32_id v3 (by omega), hv3_18]
  rw [ite_neg (by decide)]
  rw [hf3]
  simp only [List.append_assoc]
  rfl

private theorem and_mask32_lt (x : Word) : (x &&& 0xffffffff#64).toNat < 2 ^ 32 := by
  rw [BitVec.toNat_and]
  have hm : (0xffffffff#64 : Word).toNat = 0xffffffff := rfl
  rw [hm]; have := Nat.and_le_right (n := x.toNat) (m := 0xffffffff); omega

private theorem and_lt_2pow32 (a m : Word) (hm : m.toNat < 2 ^ 32) : (a &&& m).toNat < 2 ^ 32 := by
  rw [BitVec.toNat_and]; have := Nat.and_le_right (n := a.toNat) (m := m.toNat); omega

private theorem or_lt_2pow32 (a b : Word) (ha : a.toNat < 2 ^ 32) (hb : b.toNat < 2 ^ 32) :
    (a ||| b).toNat < 2 ^ 32 := by
  rw [BitVec.toNat_or]; exact Nat.or_lt_two_pow ha hb

private theorem sFence_eq {σ : Type} (oracle : σ → IoOp → IoReply × σ) (k : FenceKind) (io : IoEnv σ) :
    sFence oracle k io = { state := (oracle io.state (.fence k)).2, events := io.events ++ [.fence k] } := rfl

-- Helper: step a single 32-bit MMIO load on any conforming oracle
private abbrev stepLoad4 {σ : Type} (oracle : σ → IoOp → IoReply × σ) (base off : Word) (st : σ) : Word × σ :=
  ((oracle st (.mmioLoad base 4 off)).1.wordVal &&& 0xffffffff#64, (oracle st (.mmioLoad base 4 off)).2)

-- Helper: step a single 32-bit MMIO store on any conforming oracle
private abbrev stepStore4 {σ : Type} (oracle : σ → IoOp → IoReply × σ) (base off v : Word) (st : σ) : σ :=
  (oracle st (.mmioStore base 4 off v)).2

-- Helper: step a fence on any conforming oracle
private abbrev stepFence {σ : Type} (oracle : σ → IoOp → IoReply × σ) (k : FenceKind) (st : σ) : σ :=
  (oracle st (.fence k)).2

-- Compact sequential oracle-trace record for GICD_CTLR 3-phase enable (avoids nested term duplication).
structure GicdTrace (σ : Type) where
  cur : Word
  st1 : σ
  w1 : Word
  st2 : σ
  st3 : σ
  p1 : Word
  st4 : σ
  v1 : Word
  st5 : σ
  w2 : Word
  st6 : σ
  st7 : σ
  p2 : Word
  st8 : σ
  v2 : Word
  st9 : σ
  w3 : Word
  st10 : σ
  st11 : σ
  p3 : Word
  st12 : σ
  v3 : Word
  st13 : σ
  st14 : σ

def mkGicdTrace {σ : Type} (oracle : σ → IoOp → IoReply × σ) (base : Word) (st0 : σ) : GicdTrace σ :=
  let cur := (oracle st0 (.mmioLoad base 4 0#64)).1.wordVal &&& 0xffffffff#64
  let st1 := (oracle st0 (.mmioLoad base 4 0#64)).2
  let w1 := cur &&& sWord 4294967288
  let st2 := (oracle st1 (.mmioStore base 4 0#64 w1)).2
  let st3 := (oracle st2 (.fence .seq)).2
  let p1 := (oracle st3 (.mmioLoad base 4 0#64)).1.wordVal &&& 0xffffffff#64
  let st4 := (oracle st3 (.mmioLoad base 4 0#64)).2
  let v1 := (oracle st4 (.mmioLoad base 4 0#64)).1.wordVal &&& 0xffffffff#64
  let st5 := (oracle st4 (.mmioLoad base 4 0#64)).2
  let w2 := v1 ||| sWord 16
  let st6 := (oracle st5 (.mmioStore base 4 0#64 w2)).2
  let st7 := (oracle st6 (.fence .seq)).2
  let p2 := (oracle st7 (.mmioLoad base 4 0#64)).1.wordVal &&& 0xffffffff#64
  let st8 := (oracle st7 (.mmioLoad base 4 0#64)).2
  let v2 := (oracle st8 (.mmioLoad base 4 0#64)).1.wordVal &&& 0xffffffff#64
  let st9 := (oracle st8 (.mmioLoad base 4 0#64)).2
  let w3 := v2 ||| sWord 2
  let st10 := (oracle st9 (.mmioStore base 4 0#64 w3)).2
  let st11 := (oracle st10 (.fence .seq)).2
  let p3 := (oracle st11 (.mmioLoad base 4 0#64)).1.wordVal &&& 0xffffffff#64
  let st12 := (oracle st11 (.mmioLoad base 4 0#64)).2
  let v3 := (oracle st12 (.mmioLoad base 4 0#64)).1.wordVal &&& 0xffffffff#64
  let st13 := (oracle st12 (.mmioLoad base 4 0#64)).2
  let st14 := (oracle st13 (.fence .seq)).2
  { cur, st1, w1, st2, st3, p1, st4, v1, st5, w2, st6, st7, p2, st8, v2, st9, w3, st10, st11, p3, st12, v3, st13, st14 }

theorem gic_dist_enable_readback1_mismatch {σ : Type} (gicd : Slice)
    (oracle : σ → IoOp → IoReply × σ) (io : IoEnv σ)
    (hlen : 4 ≤ gicd.len.toInt) (halign : gicd.base.toNat % 4 = 0)
    (hrwp1 : ((mkGicdTrace oracle gicd.base io.state).p1 &&& sWord 2147483648) = 0#64)
    (hbad1 : ((mkGicdTrace oracle gicd.base io.state).v1 &&& sWord 7) ≠ 0#64) :
    let tr := mkGicdTrace oracle gicd.base io.state
    hal_a64_gic_dist_enable gicd oracle io =
      SRes.ok (sWord (-3)) {
        state := tr.st5,
        events := io.events ++ [
          .mmioLoad gicd.base 4 0#64 tr.cur,
          .mmioStore gicd.base 4 0#64 tr.w1,
          .fence .seq,
          .mmioLoad gicd.base 4 0#64 tr.p1,
          .mmioLoad gicd.base 4 0#64 tr.v1
        ]
      } := by
  have hb : gicd.inBoundsProp 0#64 4 := by unfold Slice.inBoundsProp; have : (0#64 : Word).toInt = 0 := rfl; omega
  have ha : gicd.isAligned 0#64 4 := ⟨halign, rfl⟩
  have h4 : (sWord 4).toInt = 4 := sWord_toInt_small 4 (by omega) (by omega)
  have hdf : defaultFuel = (defaultFuel - 2) + 2 := by have := defaultFuel_ge_2m; omega
  have hs0 : sWord 0 = 0#64 := rfl
  unfold hal_a64_gic_dist_enable
  rw [ite_neg (by rw [(slt_false_iff _ _).mpr (by omega)]; decide), hs0]
  rw [mmioLoad4_aligned_step oracle gicd 0#64 io hb ha]; dsimp only []
  rw [mmioStore4_aligned_step oracle gicd 0#64 _ _ hb ha (and_lt_2pow32 _ _ (by decide))]; dsimp only []
  rw [sFence_eq, hdf]
  rw [gic_dist_enable_loop0_clear_immediate (defaultFuel - 2) oracle gicd _ hlen halign (by exact hrwp1)]; dsimp only []
  rw [ite_neg (by decide)]
  rw [mmioLoad4_aligned_step oracle gicd 0#64 _ hb ha]; dsimp only []
  have hne : ((mkGicdTrace oracle gicd.base io.state).v1 &&& sWord 7 != 0#64) = true := by
    cases h : ((mkGicdTrace oracle gicd.base io.state).v1 &&& sWord 7 != 0#64)
    · exfalso; exact hbad1 (by simpa using h)
    · rfl
  rw [ite_pos (by change ((mkGicdTrace oracle gicd.base io.state).v1 &&& sWord 7 != 0#64) = true; exact hne)]
  simp only [List.append_assoc]; rfl

theorem gic_dist_enable_readback2_mismatch {σ : Type} (gicd : Slice)
    (oracle : σ → IoOp → IoReply × σ) (io : IoEnv σ)
    (hlen : 4 ≤ gicd.len.toInt) (halign : gicd.base.toNat % 4 = 0)
    (hrwp1 : ((mkGicdTrace oracle gicd.base io.state).p1 &&& sWord 2147483648) = 0#64)
    (hok1 : ((mkGicdTrace oracle gicd.base io.state).v1 &&& sWord 7) = 0#64)
    (hrwp2 : ((mkGicdTrace oracle gicd.base io.state).p2 &&& sWord 2147483648) = 0#64)
    (hbad2 : ((mkGicdTrace oracle gicd.base io.state).v2 &&& sWord 16) ≠ sWord 16 ∨
             ((mkGicdTrace oracle gicd.base io.state).v2 &&& sWord 7) ≠ 0#64) :
    let tr := mkGicdTrace oracle gicd.base io.state
    hal_a64_gic_dist_enable gicd oracle io =
      SRes.ok (sWord (-3)) {
        state := tr.st9,
        events := io.events ++ [
          .mmioLoad gicd.base 4 0#64 tr.cur, .mmioStore gicd.base 4 0#64 tr.w1, .fence .seq,
          .mmioLoad gicd.base 4 0#64 tr.p1, .mmioLoad gicd.base 4 0#64 tr.v1,
          .mmioStore gicd.base 4 0#64 tr.w2, .fence .seq,
          .mmioLoad gicd.base 4 0#64 tr.p2, .mmioLoad gicd.base 4 0#64 tr.v2
        ]
      } := by
  have hb : gicd.inBoundsProp 0#64 4 := by unfold Slice.inBoundsProp; have : (0#64 : Word).toInt = 0 := rfl; omega
  have ha : gicd.isAligned 0#64 4 := ⟨halign, rfl⟩
  have h4 : (sWord 4).toInt = 4 := sWord_toInt_small 4 (by omega) (by omega)
  have hdf : defaultFuel = (defaultFuel - 2) + 2 := by have := defaultFuel_ge_2m; omega
  have hs0 : sWord 0 = 0#64 := rfl
  unfold hal_a64_gic_dist_enable
  rw [ite_neg (by rw [(slt_false_iff _ _).mpr (by omega)]; decide), hs0]
  rw [mmioLoad4_aligned_step oracle gicd 0#64 io hb ha]; dsimp only []
  rw [mmioStore4_aligned_step oracle gicd 0#64 _ _ hb ha (and_lt_2pow32 _ _ (by decide))]; dsimp only []
  rw [sFence_eq, hdf]
  rw [gic_dist_enable_loop0_clear_immediate (defaultFuel - 2) oracle gicd _ hlen halign (by exact hrwp1)]; dsimp only []
  rw [ite_neg (by decide)]
  rw [mmioLoad4_aligned_step oracle gicd 0#64 _ hb ha]; dsimp only []
  rw [ite_neg (by change ¬(((mkGicdTrace oracle gicd.base io.state).v1 &&& sWord 7 != 0#64) = true); rw [hok1]; decide)]
  rw [mmioStore4_aligned_step oracle gicd 0#64 _ _ hb ha (or_lt_2pow32 _ _ (and_mask32_lt _) (by decide))]; dsimp only []
  rw [sFence_eq]
  rw [gic_dist_loop1_clear_immediate (defaultFuel - 2) oracle gicd _ hlen halign (by exact hrwp2)]; dsimp only []
  rw [ite_neg (by decide)]
  rw [mmioLoad4_aligned_step oracle gicd 0#64 _ hb ha]; dsimp only []
  have hbad2_b : (((mkGicdTrace oracle gicd.base io.state).v2 &&& sWord 16 != sWord 16) ||
      ((mkGicdTrace oracle gicd.base io.state).v2 &&& sWord 7 != 0#64)) = true := by
    rcases hbad2 with h1 | h2
    · have ht : ((mkGicdTrace oracle gicd.base io.state).v2 &&& sWord 16 != sWord 16) = true := by
        cases h : ((mkGicdTrace oracle gicd.base io.state).v2 &&& sWord 16 != sWord 16); exfalso; exact h1 (by simpa using h); rfl
      simp [ht]
    · have ht : ((mkGicdTrace oracle gicd.base io.state).v2 &&& sWord 7 != 0#64) = true := by
        cases h : ((mkGicdTrace oracle gicd.base io.state).v2 &&& sWord 7 != 0#64); exfalso; exact h2 (by simpa using h); rfl
      simp [ht]
  rw [ite_pos (by change (((mkGicdTrace oracle gicd.base io.state).v2 &&& sWord 16 != sWord 16) ||
      ((mkGicdTrace oracle gicd.base io.state).v2 &&& sWord 7 != 0#64)) = true; exact hbad2_b)]
  simp only [List.append_assoc]; rfl

theorem gic_dist_enable_readback3_mismatch {σ : Type} (gicd : Slice)
    (oracle : σ → IoOp → IoReply × σ) (io : IoEnv σ)
    (hlen : 4 ≤ gicd.len.toInt) (halign : gicd.base.toNat % 4 = 0)
    (hrwp1 : ((mkGicdTrace oracle gicd.base io.state).p1 &&& sWord 2147483648) = 0#64)
    (hok1 : ((mkGicdTrace oracle gicd.base io.state).v1 &&& sWord 7) = 0#64)
    (hrwp2 : ((mkGicdTrace oracle gicd.base io.state).p2 &&& sWord 2147483648) = 0#64)
    (hok2 : ((mkGicdTrace oracle gicd.base io.state).v2 &&& sWord 16) = sWord 16 ∧
            ((mkGicdTrace oracle gicd.base io.state).v2 &&& sWord 7) = 0#64)
    (hrwp3 : ((mkGicdTrace oracle gicd.base io.state).p3 &&& sWord 2147483648) = 0#64)
    (hbad3 : ((mkGicdTrace oracle gicd.base io.state).v3 &&& sWord 18) ≠ sWord 18) :
    let tr := mkGicdTrace oracle gicd.base io.state
    hal_a64_gic_dist_enable gicd oracle io =
      SRes.ok (sWord (-3)) {
        state := tr.st13,
        events := io.events ++ [
          .mmioLoad gicd.base 4 0#64 tr.cur, .mmioStore gicd.base 4 0#64 tr.w1, .fence .seq,
          .mmioLoad gicd.base 4 0#64 tr.p1, .mmioLoad gicd.base 4 0#64 tr.v1,
          .mmioStore gicd.base 4 0#64 tr.w2, .fence .seq,
          .mmioLoad gicd.base 4 0#64 tr.p2, .mmioLoad gicd.base 4 0#64 tr.v2,
          .mmioStore gicd.base 4 0#64 tr.w3, .fence .seq,
          .mmioLoad gicd.base 4 0#64 tr.p3, .mmioLoad gicd.base 4 0#64 tr.v3
        ]
      } := by
  have hb : gicd.inBoundsProp 0#64 4 := by unfold Slice.inBoundsProp; have : (0#64 : Word).toInt = 0 := rfl; omega
  have ha : gicd.isAligned 0#64 4 := ⟨halign, rfl⟩
  have h4 : (sWord 4).toInt = 4 := sWord_toInt_small 4 (by omega) (by omega)
  have hdf : defaultFuel = (defaultFuel - 2) + 2 := by have := defaultFuel_ge_2m; omega
  have hs0 : sWord 0 = 0#64 := rfl
  unfold hal_a64_gic_dist_enable
  rw [ite_neg (by rw [(slt_false_iff _ _).mpr (by omega)]; decide), hs0]
  rw [mmioLoad4_aligned_step oracle gicd 0#64 io hb ha]; dsimp only []
  rw [mmioStore4_aligned_step oracle gicd 0#64 _ _ hb ha (and_lt_2pow32 _ _ (by decide))]; dsimp only []
  rw [sFence_eq, hdf]
  rw [gic_dist_enable_loop0_clear_immediate (defaultFuel - 2) oracle gicd _ hlen halign (by exact hrwp1)]; dsimp only []
  rw [ite_neg (by decide)]
  rw [mmioLoad4_aligned_step oracle gicd 0#64 _ hb ha]; dsimp only []
  rw [ite_neg (by change ¬(((mkGicdTrace oracle gicd.base io.state).v1 &&& sWord 7 != 0#64) = true); rw [hok1]; decide)]
  rw [mmioStore4_aligned_step oracle gicd 0#64 _ _ hb ha (or_lt_2pow32 _ _ (and_mask32_lt _) (by decide))]; dsimp only []
  rw [sFence_eq]
  rw [gic_dist_loop1_clear_immediate (defaultFuel - 2) oracle gicd _ hlen halign (by exact hrwp2)]; dsimp only []
  rw [ite_neg (by decide)]
  rw [mmioLoad4_aligned_step oracle gicd 0#64 _ hb ha]; dsimp only []
  rw [ite_neg (by change ¬((((mkGicdTrace oracle gicd.base io.state).v2 &&& sWord 16 != sWord 16) || ((mkGicdTrace oracle gicd.base io.state).v2 &&& sWord 7 != 0#64)) = true); rw [hok2.1, hok2.2]; decide)]
  rw [mmioStore4_aligned_step oracle gicd 0#64 _ _ hb ha (or_lt_2pow32 _ _ (and_mask32_lt _) (by decide))]; dsimp only []
  rw [sFence_eq]
  rw [gic_dist_loop2_clear_immediate (defaultFuel - 2) oracle gicd _ hlen halign (by exact hrwp3)]; dsimp only []
  rw [ite_neg (by decide)]
  rw [mmioLoad4_aligned_step oracle gicd 0#64 _ hb ha]; dsimp only []
  have hbad3_b : ((mkGicdTrace oracle gicd.base io.state).v3 &&& sWord 18 != sWord 18) = true := by
    cases h : ((mkGicdTrace oracle gicd.base io.state).v3 &&& sWord 18 != sWord 18); exfalso; exact hbad3 (by simpa using h); rfl
  rw [ite_pos (by change ((mkGicdTrace oracle gicd.base io.state).v3 &&& sWord 18 != sWord 18) = true; exact hbad3_b)]
  simp only [List.append_assoc]; rfl

-- Generalized arbitrary-oracle GICD enable theorem: works for ANY initial cur (including bit 31 RWP set!)
theorem gic_dist_enable_any_oracle_exact_trace {σ : Type} (gicd : Slice)
    (oracle : σ → IoOp → IoReply × σ) (io : IoEnv σ)
    (hlen : 4 ≤ gicd.len.toInt) (halign : gicd.base.toNat % 4 = 0)
    (hrwp1 : ((mkGicdTrace oracle gicd.base io.state).p1 &&& sWord 2147483648) = 0#64)
    (hok1 : ((mkGicdTrace oracle gicd.base io.state).v1 &&& sWord 7) = 0#64)
    (hrwp2 : ((mkGicdTrace oracle gicd.base io.state).p2 &&& sWord 2147483648) = 0#64)
    (hok2 : ((mkGicdTrace oracle gicd.base io.state).v2 &&& sWord 16) = sWord 16 ∧
            ((mkGicdTrace oracle gicd.base io.state).v2 &&& sWord 7) = 0#64)
    (hrwp3 : ((mkGicdTrace oracle gicd.base io.state).p3 &&& sWord 2147483648) = 0#64)
    (hok3 : ((mkGicdTrace oracle gicd.base io.state).v3 &&& sWord 18) = sWord 18) :
    let tr := mkGicdTrace oracle gicd.base io.state
    hal_a64_gic_dist_enable gicd oracle io =
      SRes.ok 0#64 {
        state := tr.st14,
        events := io.events ++ [
          .mmioLoad gicd.base 4 0#64 tr.cur, .mmioStore gicd.base 4 0#64 tr.w1, .fence .seq,
          .mmioLoad gicd.base 4 0#64 tr.p1, .mmioLoad gicd.base 4 0#64 tr.v1,
          .mmioStore gicd.base 4 0#64 tr.w2, .fence .seq,
          .mmioLoad gicd.base 4 0#64 tr.p2, .mmioLoad gicd.base 4 0#64 tr.v2,
          .mmioStore gicd.base 4 0#64 tr.w3, .fence .seq,
          .mmioLoad gicd.base 4 0#64 tr.p3, .mmioLoad gicd.base 4 0#64 tr.v3, .fence .seq
        ]
      } := by
  have hb : gicd.inBoundsProp 0#64 4 := by unfold Slice.inBoundsProp; have : (0#64 : Word).toInt = 0 := rfl; omega
  have ha : gicd.isAligned 0#64 4 := ⟨halign, rfl⟩
  have h4 : (sWord 4).toInt = 4 := sWord_toInt_small 4 (by omega) (by omega)
  have hdf : defaultFuel = (defaultFuel - 2) + 2 := by have := defaultFuel_ge_2m; omega
  have hs0 : sWord 0 = 0#64 := rfl
  unfold hal_a64_gic_dist_enable
  rw [ite_neg (by rw [(slt_false_iff _ _).mpr (by omega)]; decide), hs0]
  rw [mmioLoad4_aligned_step oracle gicd 0#64 io hb ha]; dsimp only []
  rw [mmioStore4_aligned_step oracle gicd 0#64 _ _ hb ha (and_lt_2pow32 _ _ (by decide))]; dsimp only []
  rw [sFence_eq, hdf]
  rw [gic_dist_enable_loop0_clear_immediate (defaultFuel - 2) oracle gicd _ hlen halign (by exact hrwp1)]; dsimp only []
  rw [ite_neg (by decide)]
  rw [mmioLoad4_aligned_step oracle gicd 0#64 _ hb ha]; dsimp only []
  rw [ite_neg (by change ¬(((mkGicdTrace oracle gicd.base io.state).v1 &&& sWord 7 != 0#64) = true); rw [hok1]; decide)]
  rw [mmioStore4_aligned_step oracle gicd 0#64 _ _ hb ha (or_lt_2pow32 _ _ (and_mask32_lt _) (by decide))]; dsimp only []
  rw [sFence_eq]
  rw [gic_dist_loop1_clear_immediate (defaultFuel - 2) oracle gicd _ hlen halign (by exact hrwp2)]; dsimp only []
  rw [ite_neg (by decide)]
  rw [mmioLoad4_aligned_step oracle gicd 0#64 _ hb ha]; dsimp only []
  rw [ite_neg (by change ¬((((mkGicdTrace oracle gicd.base io.state).v2 &&& sWord 16 != sWord 16) || ((mkGicdTrace oracle gicd.base io.state).v2 &&& sWord 7 != 0#64)) = true); rw [hok2.1, hok2.2]; decide)]
  rw [mmioStore4_aligned_step oracle gicd 0#64 _ _ hb ha (or_lt_2pow32 _ _ (and_mask32_lt _) (by decide))]; dsimp only []
  rw [sFence_eq]
  rw [gic_dist_loop2_clear_immediate (defaultFuel - 2) oracle gicd _ hlen halign (by exact hrwp3)]; dsimp only []
  rw [ite_neg (by decide)]
  rw [mmioLoad4_aligned_step oracle gicd 0#64 _ hb ha]; dsimp only []
  rw [ite_neg (by change ¬(((mkGicdTrace oracle gicd.base io.state).v3 &&& sWord 18 != sWord 18) = true); rw [hok3]; decide)]
  rw [sFence_eq]
  simp only [List.append_assoc]; rfl

theorem gic_redist_wake_rejects_short_slice {σ : Type} (gicr : Slice) (aff32 : Word)
    (oracle : σ → IoOp → IoReply × σ) (io : IoEnv σ)
    (hshort : gicr.len.toInt < 131072) :
    hal_a64_gic_redist_wake gicr aff32 oracle io = SRes.ok (sWord (-1)) io := by
  unfold hal_a64_gic_redist_wake
  have h128k : (sWord 131072).toInt = 131072 := sWord_toInt_small 131072 (by omega) (by omega)
  have hc : BitVec.slt gicr.len (sWord 131072) = true := (slt_iff_toInt_lt _ _).mpr (by omega)
  rw [ite_pos hc]

theorem gic_redist_wake_traps_misaligned {σ : Type} (gicr : Slice) (aff32 : Word)
    (oracle : σ → IoOp → IoReply × σ) (io : IoEnv σ)
    (hlen : 131072 ≤ gicr.len.toInt) (hmis : gicr.base.toNat % 4 ≠ 0) :
    hal_a64_gic_redist_wake gicr aff32 oracle io = SRes.trap io := by
  unfold hal_a64_gic_redist_wake
  have h128k : (sWord 131072).toInt = 131072 := sWord_toInt_small 131072 (by omega) (by omega)
  have hc : BitVec.slt gicr.len (sWord 131072) = false := (slt_false_iff _ _).mpr (by omega)
  rw [ite_neg (by rw [hc]; decide)]
  have hdf : defaultFuel = (defaultFuel - 1) + 1 := by have := defaultFuel_ge_2m; omega
  rw [hdf]
  dsimp only [hal_a64_gic_redist_wake_loop_0]
  have hle : BitVec.sle (sWord 0 + sWord 131072) gicr.len = true := by
    have hs : sWord 0 + sWord 131072 = sWord 131072 := rfl
    rw [hs]; exact (sle_iff_toInt_le _ _).mpr (by omega)
  rw [ite_neg (by rw [hle]; decide)]
  rw [mmioLoad_traps_on_misaligned 4 oracle gicr _ io (Or.inl hmis)]

theorem gic_redist_wake_last_frame_not_found {σ : Type} (gicr : Slice) (aff32 : Word)
    (oracle : σ → IoOp → IoReply × σ) (io : IoEnv σ)
    (hlen : 131072 ≤ gicr.len.toInt) (halign : gicr.base.toNat % 4 = 0)
    (hne : ((oracle (oracle io.state (.mmioLoad gicr.base 4 8#64)).2 (.mmioLoad gicr.base 4 12#64)).1.wordVal &&& 0xffffffff#64) ≠
      (aff32 &&& sWord 4294967295))
    (hlast : (((oracle io.state (.mmioLoad gicr.base 4 8#64)).1.wordVal &&& 0xffffffff#64) &&& sWord 16) ≠ 0#64) :
    let (r1, st1) := oracle io.state (.mmioLoad gicr.base 4 8#64)
    let lo := r1.wordVal &&& 0xffffffff#64
    let (r2, st2) := oracle st1 (.mmioLoad gicr.base 4 12#64)
    let hi := r2.wordVal &&& 0xffffffff#64
    hal_a64_gic_redist_wake gicr aff32 oracle io =
      SRes.ok (sWord (-4)) {
        state := st2,
        events := io.events ++ [.mmioLoad gicr.base 4 8#64 lo, .mmioLoad gicr.base 4 12#64 hi]
      } := by
  unfold hal_a64_gic_redist_wake
  have h128k : (sWord 131072).toInt = 131072 := sWord_toInt_small 131072 (by omega) (by omega)
  have hc : BitVec.slt gicr.len (sWord 131072) = false := (slt_false_iff _ _).mpr (by omega)
  rw [ite_neg (by rw [hc]; decide)]
  have hdf : defaultFuel = (defaultFuel - 1) + 1 := by have := defaultFuel_ge_2m; omega
  rw [hdf]
  dsimp only [hal_a64_gic_redist_wake_loop_0]
  have hle : BitVec.sle (sWord 0 + sWord 131072) gicr.len = true := by
    have hs : sWord 0 + sWord 131072 = sWord 131072 := rfl
    rw [hs]; exact (sle_iff_toInt_le _ _).mpr (by omega)
  rw [ite_neg (by rw [hle]; decide)]
  have hb8 : gicr.inBoundsProp 8#64 4 := by unfold Slice.inBoundsProp; have : (8#64 : Word).toInt = 8 := rfl; omega
  have hb12 : gicr.inBoundsProp 12#64 4 := by unfold Slice.inBoundsProp; have : (12#64 : Word).toInt = 12 := rfl; omega
  have h8 : sWord 0 + sWord 8 = 8#64 := rfl
  have h12 : sWord 0 + sWord 12 = 12#64 := rfl
  rw [h8, h12]
  rw [mmioLoad4_aligned_step oracle gicr 8#64 io hb8 ⟨halign, rfl⟩]
  dsimp only []
  rw [mmioLoad4_aligned_step oracle gicr 12#64 _ hb12 ⟨halign, rfl⟩]
  dsimp only []
  have hne_b : (((oracle (oracle io.state (.mmioLoad gicr.base 4 8#64)).2 (.mmioLoad gicr.base 4 12#64)).1.wordVal &&& 0xffffffff#64) ==
      (aff32 &&& sWord 4294967295)) = false := by
    cases h : (((oracle (oracle io.state (.mmioLoad gicr.base 4 8#64)).2 (.mmioLoad gicr.base 4 12#64)).1.wordVal &&& 0xffffffff#64) ==
        (aff32 &&& sWord 4294967295))
    · rfl
    · exfalso; exact hne (beq_iff_eq.mp h)
  rw [ite_neg (by rw [hne_b]; decide)]
  have hlast_b : ((((oracle io.state (.mmioLoad gicr.base 4 8#64)).1.wordVal &&& 0xffffffff#64) &&& sWord 16) != sWord 0) = true := by
    cases h : ((((oracle io.state (.mmioLoad gicr.base 4 8#64)).1.wordVal &&& 0xffffffff#64) &&& sWord 16) != sWord 0)
    · exfalso; apply hlast; simpa [sWord] using h
    · rfl
  rw [ite_pos hlast_b]
  dsimp only []
  simp only [List.append_assoc]
  rfl

private theorem gic_redist_loop1_timeout_aux {σ : Type}
    (oracle : σ → IoOp → IoReply × σ) (gicr : Slice) (frame : Word)
    (hb : gicr.inBoundsProp (frame + sWord 20) 4) (ha : gicr.isAligned (frame + sWord 20) 4)
    (hasleep : ∀ st, (((oracle st (.mmioLoad gicr.base 4 (frame + sWord 20))).1.wordVal &&& 0xffffffff#64) &&& sWord 4) ≠ 0#64) :
    ∀ k f (spins : Nat) (io : IoEnv σ),
      spins + k = 1000000 → k < f →
      ∃ (st' : σ) (polls : List IoEvent),
        polls.length = k ∧
        (∀ e ∈ polls, ∃ v, e = .mmioLoad gicr.base 4 (frame + sWord 20) v) ∧
        hal_a64_gic_redist_wake_loop_1 f oracle frame gicr 0#64 (BitVec.ofNat 64 spins) io =
          SRes.ok (Flow.next (0#64, BitVec.ofNat 64 1000000)) { state := st', events := io.events ++ polls }
  | 0, f, spins, io, hsum, hf => by
    cases f with
    | zero => omega
    | succ f' =>
      have hsp : spins = 1000000 := by omega
      subst hsp
      unfold hal_a64_gic_redist_wake_loop_1
      have hc : BitVec.slt (BitVec.ofNat 64 1000000) (sWord 1000000) = false := by decide
      exact ⟨io.state, [], rfl, fun _ h => by simp at h, by simp [hc]⟩
  | k + 1, f, spins, io, hsum, hf => by
    cases f with
    | zero => omega
    | succ f' =>
      unfold hal_a64_gic_redist_wake_loop_1
      have hsp_n : (BitVec.ofNat 64 spins).toNat = spins := by rw [BitVec.toNat_ofNat]; exact Nat.mod_eq_of_lt (by omega)
      have ⟨_, hsp_i⟩ := toInt_nonneg_of_toNat_lt (BitVec.ofNat 64 spins) (by omega)
      have h1m : (sWord 1000000).toInt = 1000000 := sWord_toInt_small 1000000 (by omega) (by omega)
      have hlt : BitVec.slt (BitVec.ofNat 64 spins) (sWord 1000000) = true := (slt_iff_toInt_lt _ _).mpr (by omega)
      have hok0 : (0#64 == sWord 0) = true := rfl
      simp only [hlt, hok0, Bool.and_self, Bool.not_true, Bool.false_eq_true, ite_false]
      rw [mmioLoad4_aligned_step oracle gicr (frame + sWord 20) io hb ha]
      dsimp only []
      have hnz := hasleep io.state
      have hbf : (((oracle io.state (.mmioLoad gicr.base 4 (frame + sWord 20))).1.wordVal &&& 0xffffffff#64) &&& sWord 4 == sWord 0) = false := by
        cases h : (((oracle io.state (.mmioLoad gicr.base 4 (frame + sWord 20))).1.wordVal &&& 0xffffffff#64) &&& sWord 4 == sWord 0)
        · rfl
        · exfalso; exact hnz (beq_iff_eq.mp h)
      rw [ite_neg (by rw [hbf]; decide)]
      rw [ofNat_add_one spins (by omega)]
      let v0 := (oracle io.state (.mmioLoad gicr.base 4 (frame + sWord 20))).1.wordVal &&& 0xffffffff#64
      obtain ⟨st', polls', hplen, hpall, hrec⟩ := gic_redist_loop1_timeout_aux oracle gicr frame hb ha hasleep k f' (spins + 1)
        { state := (oracle io.state (.mmioLoad gicr.base 4 (frame + sWord 20))).2,
          events := io.events ++ [.mmioLoad gicr.base 4 (frame + sWord 20) v0] }
        (by omega) (by omega)
      refine ⟨st', .mmioLoad gicr.base 4 (frame + sWord 20) v0 :: polls', ?_, ?_, ?_⟩
      · simp [hplen]
      · intro e he
        simp only [List.mem_cons] at he
        rcases he with rfl | hm
        · exact ⟨v0, rfl⟩
        · exact hpall e hm
      · rw [hrec]; simp [List.append_assoc]

theorem gic_redist_wake_asleep_timeout {σ : Type} (gicr : Slice) (aff32 : Word)
    (oracle : σ → IoOp → IoReply × σ) (io : IoEnv σ)
    (hlen : 131072 ≤ gicr.len.toInt) (halign : gicr.base.toNat % 4 = 0)
    (hmatch : ((oracle (oracle io.state (.mmioLoad gicr.base 4 8#64)).2 (.mmioLoad gicr.base 4 12#64)).1.wordVal &&& 0xffffffff#64) =
      (aff32 &&& sWord 4294967295))
    (hasleep : ∀ st, (((oracle st (.mmioLoad gicr.base 4 20#64)).1.wordVal &&& 0xffffffff#64) &&& sWord 4) ≠ 0#64) :
    let (lo, st1) := stepLoad4 oracle gicr.base 8#64 io.state
    let (hi, st2) := stepLoad4 oracle gicr.base 12#64 st1
    let (waker, _) := stepLoad4 oracle gicr.base 20#64 st2
    ∃ (st' : σ) (polls : List IoEvent),
      polls.length = 1000000 ∧
      (∀ e ∈ polls, ∃ v, e = .mmioLoad gicr.base 4 20#64 v) ∧
      hal_a64_gic_redist_wake gicr aff32 oracle io =
        SRes.ok (sWord (-2)) {
          state := st',
          events := io.events ++ [
            .mmioLoad gicr.base 4 8#64 lo,
            .mmioLoad gicr.base 4 12#64 hi,
            .mmioLoad gicr.base 4 20#64 waker,
            .mmioStore gicr.base 4 20#64 (waker &&& sWord 4294967293),
            .fence .seq
          ] ++ polls
        } := by
  unfold hal_a64_gic_redist_wake
  have h128k : (sWord 131072).toInt = 131072 := sWord_toInt_small 131072 (by omega) (by omega)
  have hc : BitVec.slt gicr.len (sWord 131072) = false := (slt_false_iff _ _).mpr (by omega)
  rw [ite_neg (by rw [hc]; decide)]
  have hdf : defaultFuel = (defaultFuel - 1) + 1 := by have := defaultFuel_ge_2m; omega
  rw [hdf]
  dsimp only [hal_a64_gic_redist_wake_loop_0]
  have hle : BitVec.sle (sWord 0 + sWord 131072) gicr.len = true := by
    have hs : sWord 0 + sWord 131072 = sWord 131072 := rfl
    rw [hs]; exact (sle_iff_toInt_le _ _).mpr (by omega)
  rw [ite_neg (by rw [hle]; decide)]
  have hb8 : gicr.inBoundsProp 8#64 4 := by unfold Slice.inBoundsProp; have : (8#64 : Word).toInt = 8 := rfl; omega
  have hb12 : gicr.inBoundsProp 12#64 4 := by unfold Slice.inBoundsProp; have : (12#64 : Word).toInt = 12 := rfl; omega
  have hb20 : gicr.inBoundsProp 20#64 4 := by unfold Slice.inBoundsProp; have : (20#64 : Word).toInt = 20 := rfl; omega
  have h8 : sWord 0 + sWord 8 = 8#64 := rfl
  have h12 : sWord 0 + sWord 12 = 12#64 := rfl
  have h20 : sWord 0 + sWord 20 = 20#64 := rfl
  rw [h8, h12, h20]
  rw [mmioLoad4_aligned_step oracle gicr 8#64 io hb8 ⟨halign, rfl⟩]
  dsimp only []
  rw [mmioLoad4_aligned_step oracle gicr 12#64 _ hb12 ⟨halign, rfl⟩]
  dsimp only []
  rw [ite_pos (by rw [hmatch]; exact beq_self_eq_true _)]
  rw [mmioLoad4_aligned_step oracle gicr 20#64 _ hb20 ⟨halign, rfl⟩]
  dsimp only []
  let st2 := (oracle (oracle io.state (.mmioLoad gicr.base 4 8#64)).2 (.mmioLoad gicr.base 4 12#64)).2
  let waker := (oracle st2 (.mmioLoad gicr.base 4 20#64)).1.wordVal &&& 0xffffffff#64
  rw [mmioStore4_aligned_step oracle gicr 20#64 (waker &&& sWord 4294967293) _ hb20 ⟨halign, rfl⟩ (and_lt_2pow32 _ _ (by decide))]
  dsimp only []
  let lo := (oracle io.state (.mmioLoad gicr.base 4 8#64)).1.wordVal &&& 0xffffffff#64
  let hi := (oracle (oracle io.state (.mmioLoad gicr.base 4 8#64)).2 (.mmioLoad gicr.base 4 12#64)).1.wordVal &&& 0xffffffff#64
  let st5 := (oracle (oracle (oracle st2 (.mmioLoad gicr.base 4 20#64)).2 (.mmioStore gicr.base 4 20#64 (waker &&& sWord 4294967293))).2 (.fence .seq)).2
  let io17 : IoEnv σ := {
    state := st5,
    events := io.events ++ [
      .mmioLoad gicr.base 4 8#64 lo,
      .mmioLoad gicr.base 4 12#64 hi,
      .mmioLoad gicr.base 4 20#64 waker,
      .mmioStore gicr.base 4 20#64 (waker &&& sWord 4294967293),
      .fence .seq
    ]
  }
  have hio17_eq : sFence oracle FenceKind.seq
      { state := (oracle (oracle st2 (.mmioLoad gicr.base 4 20#64)).2 (.mmioStore gicr.base 4 20#64 (waker &&& sWord 4294967293))).2,
        events := (((io.events ++ [.mmioLoad gicr.base 4 8#64 lo]) ++ [.mmioLoad gicr.base 4 12#64 hi]) ++
          [.mmioLoad gicr.base 4 20#64 waker]) ++ [.mmioStore gicr.base 4 20#64 (waker &&& sWord 4294967293)] } = io17 := by
    unfold sFence IoEnv.step IoOp.normalize normalizeReply mkEvent
    dsimp only [io17, st5]; simp only [List.append_assoc]; rfl
  rw [hio17_eq]
  have hfuel : 1000000 < defaultFuel := by have := defaultFuel_ge_2m; omega
  obtain ⟨st', polls, hplen, hpall, hloop⟩ := gic_redist_loop1_timeout_aux oracle gicr (sWord 0)
    (by rw [h20]; exact hb20) (by rw [h20]; exact ⟨halign, rfl⟩)
    (by rw [h20]; exact hasleep)
    1000000 defaultFuel 0 io17 rfl hfuel
  have h0b : (BitVec.ofNat 64 0) = sWord 0 := rfl
  rw [h0b] at hloop
  rw [hloop]
  exact ⟨st', polls, hplen, fun e he => by simpa [h20] using hpall e he, rfl⟩

-- Simple conforming GICR frame-0 wake oracle
private def gicrReadyOracle (want_aff : Word) (_st : Unit) (op : IoOp) : IoReply × Unit :=
  match op with
  | .mmioLoad _ 4 off =>
    if off == 8#64 then (.word 0#64, ())
    else if off == 12#64 then (.word (want_aff &&& 0xffffffff#64), ())
    else if off == 20#64 then (.word 0#64, ())
    else if off == 65664#64 then (.word 1#64, ())
    else if off == 68864#64 then (.word 0#64, ())
    else if off == 66560#64 then (.word 128#64, ())
    else if off == 65792#64 then (.word 1#64, ())
    else if off == 0#64 then (.word 0#64, ())
    else (.word 0#64, ())
  | _ => (.unit, ())

private theorem gic_redist_loop1_ready_immediate (gicr : Slice) (aff32 : Word) (events : List IoEvent)
    (hlen : 131072 ≤ gicr.len.toInt) (halign : gicr.base.toNat % 4 = 0) :
    hal_a64_gic_redist_wake_loop_1 defaultFuel (gicrReadyOracle aff32) (sWord 0) gicr (sWord 0) (sWord 0)
      { state := (), events := events } =
      SRes.ok (Flow.next (sWord 1, sWord 0))
        { state := (), events := events ++ [.mmioLoad gicr.base 4 (sWord 20) 0#64] } := by
  have hdf : defaultFuel = (defaultFuel - 2) + 2 := by have := defaultFuel_ge_2m; omega
  have hb20 : gicr.inBoundsProp (sWord 20) 4 := by
    unfold Slice.inBoundsProp; have : (sWord 20).toInt = 20 := rfl; omega
  rw [hdf]
  unfold hal_a64_gic_redist_wake_loop_1
  simp only [show BitVec.slt (sWord 0) (sWord 1000000) = true by decide, beq_self_eq_true,
    Bool.and_self, Bool.not_true, Bool.false_eq_true, ite_false, show sWord 0 + sWord 20 = sWord 20 from rfl]
  rw [mmioLoad4_aligned_step (gicrReadyOracle aff32) gicr (sWord 20) _ hb20 ⟨halign, rfl⟩]
  dsimp only [gicrReadyOracle, IoReply.wordVal]
  rw [ite_pos (show ((0#64 &&& 0xffffffff#64) &&& sWord 4 == sWord 0) = true from rfl)]
  unfold hal_a64_gic_redist_wake_loop_1
  simp only [show (sWord 1 == sWord 0) = false from rfl, Bool.and_false, Bool.not_false, ite_true]
  rfl

private theorem gic_redist_loop2_ready_immediate (gicr : Slice) (aff32 : Word) (events : List IoEvent)
    (hlen : 131072 ≤ gicr.len.toInt) (halign : gicr.base.toNat % 4 = 0) :
    hal_a64_gic_redist_wake_loop_2 defaultFuel (gicrReadyOracle aff32) (sWord 0) gicr (sWord 0) (sWord 0)
      { state := (), events := events } =
      SRes.ok (Flow.next (sWord 1, sWord 0))
        { state := (), events := events ++ [.mmioLoad gicr.base 4 (sWord 0) 0#64] } := by
  have hdf : defaultFuel = (defaultFuel - 2) + 2 := by have := defaultFuel_ge_2m; omega
  have hb0 : gicr.inBoundsProp (sWord 0) 4 := by
    unfold Slice.inBoundsProp; have : (sWord 0).toInt = 0 := rfl; omega
  rw [hdf]
  unfold hal_a64_gic_redist_wake_loop_2
  simp only [show BitVec.slt (sWord 0) (sWord 1000000) = true by decide, beq_self_eq_true,
    Bool.and_self, Bool.not_true, Bool.false_eq_true, ite_false]
  rw [mmioLoad4_aligned_step (gicrReadyOracle aff32) gicr (sWord 0) _ hb0 ⟨halign, rfl⟩]
  dsimp only [gicrReadyOracle, IoReply.wordVal]
  rw [ite_pos (show ((0#64 &&& 0xffffffff#64) &&& sWord 8 == sWord 0) = true from rfl)]
  unfold hal_a64_gic_redist_wake_loop_2
  simp only [show (sWord 1 == sWord 0) = false from rfl, Bool.and_false, Bool.not_false, ite_true]
  rfl

theorem gic_redist_wake_matching_frame_succeeds (gicr : Slice) (aff32 : Word) (events : List IoEvent)
    (hlen : 131072 ≤ gicr.len.toInt) (halign : gicr.base.toNat % 4 = 0) :
    ∃ io', hal_a64_gic_redist_wake gicr aff32 (gicrReadyOracle aff32) { state := (), events := events } =
      SRes.ok 0#64 io' ∧ io'.events.length = events.length + 19 := by
  have h128k : (sWord 131072).toInt = 131072 := sWord_toInt_small 131072 (by omega) (by omega)
  have hc : BitVec.slt gicr.len (sWord 131072) = false := (slt_false_iff _ _).mpr (by omega)
  have hdf : defaultFuel = (defaultFuel - 1) + 1 := by have := defaultFuel_ge_2m; omega
  have hb_of : ∀ off : Word, off.toNat ≤ 68864 → gicr.inBoundsProp off 4 := by
    intro off hoff
    have ⟨_, hoi⟩ := toInt_nonneg_of_toNat_lt off (by omega)
    unfold Slice.inBoundsProp; omega
  have ha_of : ∀ off : Word, off.toNat % 4 = 0 → gicr.isAligned off 4 := fun _ ho => ⟨halign, ho⟩
  have haff_mask : ((aff32 &&& 0xffffffff#64) &&& 0xffffffff#64) = (aff32 &&& sWord 4294967295) := by
    apply BitVec.eq_of_getLsbD_eq; intro i hi
    simp [sWord, BitVec.getLsbD_and]
  have hadd0 : ∀ k : Int, sWord 0 + sWord k = sWord k := fun k => by
    have : sWord 0 = 0#64 := rfl; rw [this, BitVec.zero_add]
  have hf_eq : ∀ evs, sFence (gicrReadyOracle aff32) FenceKind.seq { state := (), events := evs } =
      { state := (), events := evs ++ [.fence .seq] } := fun _ => rfl
  unfold hal_a64_gic_redist_wake
  rw [ite_neg (by rw [hc]; decide)]
  rw [hdf]
  dsimp only [hal_a64_gic_redist_wake_loop_0]
  have hle : BitVec.sle (sWord 0 + sWord 131072) gicr.len = true := by
    have hs : sWord 0 + sWord 131072 = sWord 131072 := rfl
    rw [hs]; exact (sle_iff_toInt_le _ _).mpr (by omega)
  rw [ite_neg (by rw [hle]; decide)]
  simp only [hadd0]
  rw [mmioLoad4_aligned_step (gicrReadyOracle aff32) gicr (sWord 8) _ (hb_of _ (by decide)) (ha_of _ (by decide))]
  dsimp only [gicrReadyOracle, IoReply.wordVal]
  rw [mmioLoad4_aligned_step (gicrReadyOracle aff32) gicr (sWord 12) _ (hb_of _ (by decide)) (ha_of _ (by decide))]
  dsimp only [gicrReadyOracle, IoReply.wordVal]
  rw [ite_pos (by change ((aff32 &&& 0xffffffff#64) &&& 0xffffffff#64 == aff32 &&& sWord 4294967295) = true; rw [haff_mask]; exact beq_self_eq_true _)]
  rw [mmioLoad4_aligned_step (gicrReadyOracle aff32) gicr (sWord 20) _ (hb_of _ (by decide)) (ha_of _ (by decide))]
  dsimp only [gicrReadyOracle, IoReply.wordVal]
  rw [mmioStore4_aligned_step (gicrReadyOracle aff32) gicr (sWord 20) _ _ (hb_of _ (by decide)) (ha_of _ (by decide)) (by decide)]
  dsimp only []
  rw [hf_eq, gic_redist_loop1_ready_immediate gicr aff32 _ hlen halign]
  dsimp only []
  rw [ite_neg (by decide)]
  rw [mmioLoad4_aligned_step (gicrReadyOracle aff32) gicr (sWord 65664) _ (hb_of _ (by decide)) (ha_of _ (by decide))]
  dsimp only [gicrReadyOracle, IoReply.wordVal]
  rw [mmioStore4_aligned_step (gicrReadyOracle aff32) gicr (sWord 65664) _ _ (hb_of _ (by decide)) (ha_of _ (by decide)) (by decide)]
  dsimp only []
  rw [mmioLoad4_aligned_step (gicrReadyOracle aff32) gicr (sWord 68864) _ (hb_of _ (by decide)) (ha_of _ (by decide))]
  dsimp only [gicrReadyOracle, IoReply.wordVal]
  rw [mmioStore4_aligned_step (gicrReadyOracle aff32) gicr (sWord 68864) _ _ (hb_of _ (by decide)) (ha_of _ (by decide)) (by decide)]
  dsimp only []
  rw [mmioLoad4_aligned_step (gicrReadyOracle aff32) gicr (sWord 66560) _ (hb_of _ (by decide)) (ha_of _ (by decide))]
  dsimp only [gicrReadyOracle, IoReply.wordVal]
  rw [mmioStore4_aligned_step (gicrReadyOracle aff32) gicr (sWord 66560) _ _ (hb_of _ (by decide)) (ha_of _ (by decide)) (by decide)]
  dsimp only []
  rw [mmioStore4_aligned_step (gicrReadyOracle aff32) gicr (sWord 65792) _ _ (hb_of _ (by decide)) (ha_of _ (by decide)) (by decide)]
  dsimp only []
  rw [hf_eq, gic_redist_loop2_ready_immediate gicr aff32 _ hlen halign]
  dsimp only []
  rw [ite_neg (by decide)]
  rw [mmioLoad4_aligned_step (gicrReadyOracle aff32) gicr (sWord 65664) _ (hb_of _ (by decide)) (ha_of _ (by decide))]
  dsimp only [gicrReadyOracle, IoReply.wordVal]
  rw [ite_neg (by decide)]
  rw [mmioLoad4_aligned_step (gicrReadyOracle aff32) gicr (sWord 68864) _ (hb_of _ (by decide)) (ha_of _ (by decide))]
  dsimp only [gicrReadyOracle, IoReply.wordVal]
  rw [ite_neg (by decide)]
  rw [mmioLoad4_aligned_step (gicrReadyOracle aff32) gicr (sWord 66560) _ (hb_of _ (by decide)) (ha_of _ (by decide))]
  dsimp only [gicrReadyOracle, IoReply.wordVal]
  rw [ite_neg (by decide)]
  rw [mmioLoad4_aligned_step (gicrReadyOracle aff32) gicr (sWord 65792) _ (hb_of _ (by decide)) (ha_of _ (by decide))]
  dsimp only [gicrReadyOracle, IoReply.wordVal]
  rw [ite_neg (by decide)]
  refine ⟨_, rfl, ?_⟩
  simp only [List.length_append, List.length_singleton]

private theorem gic_redist_loop1_any_clear {σ : Type}
    (oracle : σ → IoOp → IoReply × σ) (gicr : Slice) (io : IoEnv σ)
    (hlen : 131072 ≤ gicr.len.toInt) (halign : gicr.base.toNat % 4 = 0)
    (hclr : ((stepLoad4 oracle gicr.base (sWord 20) io.state).1 &&& sWord 4) = 0#64) :
    let (v, st') := stepLoad4 oracle gicr.base (sWord 20) io.state
    hal_a64_gic_redist_wake_loop_1 defaultFuel oracle (sWord 0) gicr (sWord 0) (sWord 0) io =
      SRes.ok (Flow.next (sWord 1, sWord 0))
        { state := st', events := io.events ++ [.mmioLoad gicr.base 4 (sWord 20) v] } := by
  have hdf : defaultFuel = (defaultFuel - 2) + 2 := by have := defaultFuel_ge_2m; omega
  have hb20 : gicr.inBoundsProp (sWord 20) 4 := by
    unfold Slice.inBoundsProp; have : (sWord 20).toInt = 20 := rfl; omega
  rw [hdf]
  unfold hal_a64_gic_redist_wake_loop_1
  simp only [show BitVec.slt (sWord 0) (sWord 1000000) = true by decide, beq_self_eq_true,
    Bool.and_self, Bool.not_true, Bool.false_eq_true, ite_false, show sWord 0 + sWord 20 = sWord 20 from rfl]
  rw [mmioLoad4_aligned_step oracle gicr (sWord 20) io hb20 ⟨halign, rfl⟩]; dsimp only []
  rw [ite_pos (by change ((stepLoad4 oracle gicr.base (sWord 20) io.state).1 &&& sWord 4 == sWord 0) = true; rw [hclr]; rfl)]
  unfold hal_a64_gic_redist_wake_loop_1
  simp only [show (sWord 1 == sWord 0) = false from rfl, Bool.and_false, Bool.not_false, ite_true]

private theorem gic_redist_loop2_any_clear {σ : Type}
    (oracle : σ → IoOp → IoReply × σ) (gicr : Slice) (io : IoEnv σ)
    (hlen : 131072 ≤ gicr.len.toInt) (halign : gicr.base.toNat % 4 = 0)
    (hclr : ((stepLoad4 oracle gicr.base (sWord 0) io.state).1 &&& sWord 8) = 0#64) :
    let (v, st') := stepLoad4 oracle gicr.base (sWord 0) io.state
    hal_a64_gic_redist_wake_loop_2 defaultFuel oracle (sWord 0) gicr (sWord 0) (sWord 0) io =
      SRes.ok (Flow.next (sWord 1, sWord 0))
        { state := st', events := io.events ++ [.mmioLoad gicr.base 4 (sWord 0) v] } := by
  have hdf : defaultFuel = (defaultFuel - 2) + 2 := by have := defaultFuel_ge_2m; omega
  have hb0 : gicr.inBoundsProp (sWord 0) 4 := by
    unfold Slice.inBoundsProp; have : (sWord 0).toInt = 0 := rfl; omega
  rw [hdf]
  unfold hal_a64_gic_redist_wake_loop_2
  simp only [show BitVec.slt (sWord 0) (sWord 1000000) = true by decide, beq_self_eq_true,
    Bool.and_self, Bool.not_true, Bool.false_eq_true, ite_false]
  rw [mmioLoad4_aligned_step oracle gicr (sWord 0) io hb0 ⟨halign, rfl⟩]; dsimp only []
  rw [ite_pos (by change ((stepLoad4 oracle gicr.base (sWord 0) io.state).1 &&& sWord 8 == sWord 0) = true; rw [hclr]; rfl)]
  unfold hal_a64_gic_redist_wake_loop_2
  simp only [show (sWord 1 == sWord 0) = false from rfl, Bool.and_false, Bool.not_false, ite_true]

-- Compact sequential oracle-trace record for GICR frame-0 wake + SGI0 enable (19 events).
structure GicrWakeTrace (σ : Type) where
  lo : Word
  st1 : σ
  hi : Word
  st2 : σ
  waker : Word
  st3 : σ
  st4 : σ
  st5 : σ
  wp : Word
  st6 : σ
  ig : Word
  st7 : σ
  st8 : σ
  im : Word
  st9 : σ
  st10 : σ
  ip : Word
  st11 : σ
  st12 : σ
  st13 : σ
  st14 : σ
  rp : Word
  st15 : σ
  rb1 : Word
  st16 : σ
  rb2 : Word
  st17 : σ
  rb3 : Word
  st18 : σ
  rb4 : Word
  st19 : σ

def mkGicrWakeTrace {σ : Type} (oracle : σ → IoOp → IoReply × σ) (base : Word) (st0 : σ) : GicrWakeTrace σ :=
  let lo := (oracle st0 (.mmioLoad base 4 8#64)).1.wordVal &&& 0xffffffff#64
  let st1 := (oracle st0 (.mmioLoad base 4 8#64)).2
  let hi := (oracle st1 (.mmioLoad base 4 12#64)).1.wordVal &&& 0xffffffff#64
  let st2 := (oracle st1 (.mmioLoad base 4 12#64)).2
  let waker := (oracle st2 (.mmioLoad base 4 20#64)).1.wordVal &&& 0xffffffff#64
  let st3 := (oracle st2 (.mmioLoad base 4 20#64)).2
  let st4 := (oracle st3 (.mmioStore base 4 20#64 (waker &&& sWord 4294967293))).2
  let st5 := (oracle st4 (.fence .seq)).2
  let wp := (oracle st5 (.mmioLoad base 4 20#64)).1.wordVal &&& 0xffffffff#64
  let st6 := (oracle st5 (.mmioLoad base 4 20#64)).2
  let ig := (oracle st6 (.mmioLoad base 4 65664#64)).1.wordVal &&& 0xffffffff#64
  let st7 := (oracle st6 (.mmioLoad base 4 65664#64)).2
  let st8 := (oracle st7 (.mmioStore base 4 65664#64 (ig ||| sWord 1))).2
  let im := (oracle st8 (.mmioLoad base 4 68864#64)).1.wordVal &&& 0xffffffff#64
  let st9 := (oracle st8 (.mmioLoad base 4 68864#64)).2
  let st10 := (oracle st9 (.mmioStore base 4 68864#64 (im &&& sWord 4294967294))).2
  let ip := (oracle st10 (.mmioLoad base 4 66560#64)).1.wordVal &&& 0xffffffff#64
  let st11 := (oracle st10 (.mmioLoad base 4 66560#64)).2
  let st12 := (oracle st11 (.mmioStore base 4 66560#64 ((ip &&& sWord 4294967040) ||| sWord 128))).2
  let st13 := (oracle st12 (.mmioStore base 4 65792#64 (sWord 1))).2
  let st14 := (oracle st13 (.fence .seq)).2
  let rp := (oracle st14 (.mmioLoad base 4 0#64)).1.wordVal &&& 0xffffffff#64
  let st15 := (oracle st14 (.mmioLoad base 4 0#64)).2
  let rb1 := (oracle st15 (.mmioLoad base 4 65664#64)).1.wordVal &&& 0xffffffff#64
  let st16 := (oracle st15 (.mmioLoad base 4 65664#64)).2
  let rb2 := (oracle st16 (.mmioLoad base 4 68864#64)).1.wordVal &&& 0xffffffff#64
  let st17 := (oracle st16 (.mmioLoad base 4 68864#64)).2
  let rb3 := (oracle st17 (.mmioLoad base 4 66560#64)).1.wordVal &&& 0xffffffff#64
  let st18 := (oracle st17 (.mmioLoad base 4 66560#64)).2
  let rb4 := (oracle st18 (.mmioLoad base 4 65792#64)).1.wordVal &&& 0xffffffff#64
  let st19 := (oracle st18 (.mmioLoad base 4 65792#64)).2
  { lo, st1, hi, st2, waker, st3, st4, st5, wp, st6, ig, st7, st8, im, st9, st10,
    ip, st11, st12, st13, st14, rp, st15, rb1, st16, rb2, st17, rb3, st18, rb4, st19 }

-- Exact 19-event chronological trace proof for hal_a64_gic_redist_wake over ANY conforming oracle
-- (pinning GICR_TYPER, GICR_WAKER, fence, IGROUPR0, IGRPMODR0, IPRIORITYR0, ISENABLER0, RWP, and 4 readbacks).
theorem gic_redist_wake_matching_frame_exact_trace {σ : Type} (gicr : Slice) (aff32 : Word)
    (oracle : σ → IoOp → IoReply × σ) (io : IoEnv σ)
    (hlen : 131072 ≤ gicr.len.toInt) (halign : gicr.base.toNat % 4 = 0)
    (hmatch : (mkGicrWakeTrace oracle gicr.base io.state).hi = (aff32 &&& sWord 4294967295))
    (hawake : ((mkGicrWakeTrace oracle gicr.base io.state).wp &&& sWord 4) = 0#64)
    (hrwp : ((mkGicrWakeTrace oracle gicr.base io.state).rp &&& sWord 8) = 0#64)
    (hrb : ((mkGicrWakeTrace oracle gicr.base io.state).rb1 &&& sWord 1) ≠ 0#64 ∧
           ((mkGicrWakeTrace oracle gicr.base io.state).rb2 &&& sWord 1) = 0#64 ∧
           ((mkGicrWakeTrace oracle gicr.base io.state).rb3 &&& sWord 255) = sWord 128 ∧
           ((mkGicrWakeTrace oracle gicr.base io.state).rb4 &&& sWord 1) ≠ 0#64) :
    let tr := mkGicrWakeTrace oracle gicr.base io.state
    hal_a64_gic_redist_wake gicr aff32 oracle io =
      SRes.ok 0#64 {
        state := tr.st19,
        events := io.events ++ [
          .mmioLoad gicr.base 4 8#64 tr.lo,
          .mmioLoad gicr.base 4 12#64 tr.hi,
          .mmioLoad gicr.base 4 20#64 tr.waker,
          .mmioStore gicr.base 4 20#64 (tr.waker &&& sWord 4294967293),
          .fence .seq,
          .mmioLoad gicr.base 4 20#64 tr.wp,
          .mmioLoad gicr.base 4 65664#64 tr.ig,
          .mmioStore gicr.base 4 65664#64 (tr.ig ||| sWord 1),
          .mmioLoad gicr.base 4 68864#64 tr.im,
          .mmioStore gicr.base 4 68864#64 (tr.im &&& sWord 4294967294),
          .mmioLoad gicr.base 4 66560#64 tr.ip,
          .mmioStore gicr.base 4 66560#64 ((tr.ip &&& sWord 4294967040) ||| sWord 128),
          .mmioStore gicr.base 4 65792#64 (sWord 1),
          .fence .seq,
          .mmioLoad gicr.base 4 0#64 tr.rp,
          .mmioLoad gicr.base 4 65664#64 tr.rb1,
          .mmioLoad gicr.base 4 68864#64 tr.rb2,
          .mmioLoad gicr.base 4 66560#64 tr.rb3,
          .mmioLoad gicr.base 4 65792#64 tr.rb4
        ]
      } := by
  have h128k : (sWord 131072).toInt = 131072 := sWord_toInt_small 131072 (by omega) (by omega)
  have hc : BitVec.slt gicr.len (sWord 131072) = false := (slt_false_iff _ _).mpr (by omega)
  have hdf : defaultFuel = (defaultFuel - 1) + 1 := by have := defaultFuel_ge_2m; omega
  have hb_of : ∀ off : Word, off.toNat ≤ 68864 → gicr.inBoundsProp off 4 := by
    intro off hoff
    have ⟨_, hoi⟩ := toInt_nonneg_of_toNat_lt off (by omega)
    unfold Slice.inBoundsProp; omega
  have ha_of : ∀ off : Word, off.toNat % 4 = 0 → gicr.isAligned off 4 := fun _ ho => ⟨halign, ho⟩
  have hadd0 : ∀ k : Int, sWord 0 + sWord k = sWord k := fun k => by
    have : sWord 0 = 0#64 := rfl; rw [this, BitVec.zero_add]
  have hrb1_f : ∀ w : Word, w &&& sWord 1 ≠ 0#64 → (w &&& sWord 1 == sWord 0) = false := fun w hne => by
    cases h : (w &&& sWord 1 == sWord 0); rfl; exfalso; exact hne (beq_iff_eq.mp h)
  unfold hal_a64_gic_redist_wake
  rw [ite_neg (by rw [hc]; decide), hdf]
  dsimp only [hal_a64_gic_redist_wake_loop_0]
  have hle : BitVec.sle (sWord 0 + sWord 131072) gicr.len = true := by
    have hs : sWord 0 + sWord 131072 = sWord 131072 := rfl
    rw [hs]; exact (sle_iff_toInt_le _ _).mpr (by omega)
  rw [ite_neg (by rw [hle]; decide)]
  simp only [hadd0]
  rw [mmioLoad4_aligned_step oracle gicr (sWord 8) _ (hb_of _ (by decide)) (ha_of _ (by decide))]; dsimp only []
  rw [mmioLoad4_aligned_step oracle gicr (sWord 12) _ (hb_of _ (by decide)) (ha_of _ (by decide))]; dsimp only []
  rw [ite_pos (by change (((mkGicrWakeTrace oracle gicr.base io.state).hi == aff32 &&& sWord 4294967295) = true); rw [hmatch]; exact beq_self_eq_true _)]
  rw [mmioLoad4_aligned_step oracle gicr (sWord 20) _ (hb_of _ (by decide)) (ha_of _ (by decide))]; dsimp only []
  rw [mmioStore4_aligned_step oracle gicr (sWord 20) _ _ (hb_of _ (by decide)) (ha_of _ (by decide)) (and_lt_2pow32 _ _ (by decide))]; dsimp only []
  rw [sFence_eq, gic_redist_loop1_any_clear oracle gicr _ hlen halign (by exact hawake)]; dsimp only []
  rw [ite_neg (by decide)]
  rw [mmioLoad4_aligned_step oracle gicr (sWord 65664) _ (hb_of _ (by decide)) (ha_of _ (by decide))]; dsimp only []
  rw [mmioStore4_aligned_step oracle gicr (sWord 65664) _ _ (hb_of _ (by decide)) (ha_of _ (by decide)) (or_lt_2pow32 _ _ (and_mask32_lt _) (by decide))]; dsimp only []
  rw [mmioLoad4_aligned_step oracle gicr (sWord 68864) _ (hb_of _ (by decide)) (ha_of _ (by decide))]; dsimp only []
  rw [mmioStore4_aligned_step oracle gicr (sWord 68864) _ _ (hb_of _ (by decide)) (ha_of _ (by decide)) (and_lt_2pow32 _ _ (by decide))]; dsimp only []
  rw [mmioLoad4_aligned_step oracle gicr (sWord 66560) _ (hb_of _ (by decide)) (ha_of _ (by decide))]; dsimp only []
  rw [mmioStore4_aligned_step oracle gicr (sWord 66560) _ _ (hb_of _ (by decide)) (ha_of _ (by decide)) (or_lt_2pow32 _ _ (and_lt_2pow32 _ _ (by decide)) (by decide))]; dsimp only []
  rw [mmioStore4_aligned_step oracle gicr (sWord 65792) _ _ (hb_of _ (by decide)) (ha_of _ (by decide)) (by decide)]; dsimp only []
  rw [sFence_eq, gic_redist_loop2_any_clear oracle gicr _ hlen halign (by exact hrwp)]; dsimp only []
  rw [ite_neg (by decide)]
  rw [mmioLoad4_aligned_step oracle gicr (sWord 65664) _ (hb_of _ (by decide)) (ha_of _ (by decide))]; dsimp only []
  rw [ite_neg (by change ¬(((mkGicrWakeTrace oracle gicr.base io.state).rb1 &&& sWord 1 == sWord 0) = true); rw [hrb1_f _ hrb.1]; decide)]
  rw [mmioLoad4_aligned_step oracle gicr (sWord 68864) _ (hb_of _ (by decide)) (ha_of _ (by decide))]; dsimp only []
  rw [ite_neg (by change ¬(((mkGicrWakeTrace oracle gicr.base io.state).rb2 &&& sWord 1 != sWord 0) = true); rw [hrb.2.1]; decide)]
  rw [mmioLoad4_aligned_step oracle gicr (sWord 66560) _ (hb_of _ (by decide)) (ha_of _ (by decide))]; dsimp only []
  rw [ite_neg (by change ¬(((mkGicrWakeTrace oracle gicr.base io.state).rb3 &&& sWord 255 != sWord 128) = true); rw [hrb.2.2.1]; decide)]
  rw [mmioLoad4_aligned_step oracle gicr (sWord 65792) _ (hb_of _ (by decide)) (ha_of _ (by decide))]; dsimp only []
  rw [ite_neg (by change ¬(((mkGicrWakeTrace oracle gicr.base io.state).rb4 &&& sWord 1 == sWord 0) = true); rw [hrb1_f _ hrb.2.2.2]; decide)]
  simp only [List.append_assoc]; rfl

-- Helpers: final-frame step at concrete 128 KiB and 256 KiB strides (keeps kernel recursion shallow).
private theorem gic_redist_loop0_last_128k {σ : Type} (fuel : Nat) (gicr : Slice) (want_aff lo hi : Word)
    (oracle : σ → IoOp → IoReply × σ) (io io1 io2 : IoEnv σ)
    (hle : BitVec.sle (sWord 131072 + sWord 131072) gicr.len = true)
    (h8 : Slice.mmioLoad 4 oracle gicr (sWord 131072 + sWord 8) io = some (lo, io1))
    (h12 : Slice.mmioLoad 4 oracle gicr (sWord 131072 + sWord 12) io1 = some (hi, io2))
    (hne : (hi == want_aff) = false)
    (hlast : ((lo &&& sWord 16) != sWord 0) = true) :
    hal_a64_gic_redist_wake_loop_0 (fuel + 1) oracle want_aff gicr (sWord 131072) io =
      SRes.ok (Flow.ret (sWord (-4))) io2 := by
  dsimp only [hal_a64_gic_redist_wake_loop_0]
  rw [ite_neg (by rw [hle]; decide)]
  rw [h8]; dsimp only []
  rw [h12]; dsimp only []
  rw [ite_neg (by rw [hne]; decide)]
  rw [ite_pos hlast]

private theorem gic_redist_loop0_last_256k {σ : Type} (fuel : Nat) (gicr : Slice) (want_aff lo hi : Word)
    (oracle : σ → IoOp → IoReply × σ) (io io1 io2 : IoEnv σ)
    (hle : BitVec.sle (sWord 262144 + sWord 131072) gicr.len = true)
    (h8 : Slice.mmioLoad 4 oracle gicr (sWord 262144 + sWord 8) io = some (lo, io1))
    (h12 : Slice.mmioLoad 4 oracle gicr (sWord 262144 + sWord 12) io1 = some (hi, io2))
    (hne : (hi == want_aff) = false)
    (hlast : ((lo &&& sWord 16) != sWord 0) = true) :
    hal_a64_gic_redist_wake_loop_0 (fuel + 1) oracle want_aff gicr (sWord 262144) io =
      SRes.ok (Flow.ret (sWord (-4))) io2 := by
  dsimp only [hal_a64_gic_redist_wake_loop_0]
  rw [ite_neg (by rw [hle]; decide)]
  rw [h8]; dsimp only []
  rw [h12]; dsimp only []
  rw [ite_neg (by rw [hne]; decide)]
  rw [ite_pos hlast]

private theorem gic_redist_loop0_advance_0 {σ : Type} (fuel : Nat) (gicr : Slice) (want_aff lo hi : Word)
    (oracle : σ → IoOp → IoReply × σ) (io io1 io2 : IoEnv σ)
    (hle : BitVec.sle (sWord 0 + sWord 131072) gicr.len = true)
    (h8 : Slice.mmioLoad 4 oracle gicr (sWord 0 + sWord 8) io = some (lo, io1))
    (h12 : Slice.mmioLoad 4 oracle gicr (sWord 0 + sWord 12) io1 = some (hi, io2))
    (hne : (hi == want_aff) = false)
    (hnotlast : ((lo &&& sWord 16) != sWord 0) = false)
    (hstride_ok : BitVec.slt gicr.len (sWord 0 + (if ((lo &&& sWord 2) != sWord 0) then sWord 262144 else sWord 131072)) = false) :
    hal_a64_gic_redist_wake_loop_0 (fuel + 1) oracle want_aff gicr (sWord 0) io =
      hal_a64_gic_redist_wake_loop_0 fuel oracle want_aff gicr
        (sWord 0 + (if ((lo &&& sWord 2) != sWord 0) then sWord 262144 else sWord 131072)) io2 := by
  dsimp only [hal_a64_gic_redist_wake_loop_0]
  rw [ite_neg (by rw [hle]; decide)]
  rw [h8]; dsimp only []
  rw [h12]; dsimp only []
  rw [ite_neg (by rw [hne]; decide)]
  rw [ite_neg (by rw [hnotlast]; decide)]
  rw [ite_neg (by rw [hstride_ok]; decide)]

-- Frame-walk stride proof for hal_a64_gic_redist_wake: covers both 128 KiB (VLPIS=0) and 256 KiB (VLPIS=1) strides.
theorem gic_redist_wake_stride_walk_not_found {σ : Type} (gicr : Slice) (aff32 : Word)
    (oracle : σ → IoOp → IoReply × σ) (io : IoEnv σ)
    (halign : gicr.base.toNat % 4 = 0)
    (hmiss0 : ((oracle (oracle io.state (.mmioLoad gicr.base 4 8#64)).2 (.mmioLoad gicr.base 4 12#64)).1.wordVal &&& 0xffffffff#64) ≠
      (aff32 &&& sWord 4294967295))
    (hnotlast0 : (((oracle io.state (.mmioLoad gicr.base 4 8#64)).1.wordVal &&& 0xffffffff#64) &&& sWord 16) = 0#64)
    (hlen :
      let lo0 := (oracle io.state (.mmioLoad gicr.base 4 8#64)).1.wordVal &&& 0xffffffff#64
      let stride : Int := if (lo0 &&& sWord 2) ≠ 0#64 then 262144 else 131072
      stride + 131072 ≤ gicr.len.toInt)
    (hmiss1 :
      let lo0 := (oracle io.state (.mmioLoad gicr.base 4 8#64)).1.wordVal &&& 0xffffffff#64
      let st2 := (oracle (oracle io.state (.mmioLoad gicr.base 4 8#64)).2 (.mmioLoad gicr.base 4 12#64)).2
      let stride : Word := if (lo0 &&& sWord 2) != sWord 0 then sWord 262144 else sWord 131072
      let st3 := (oracle st2 (.mmioLoad gicr.base 4 (stride + sWord 8))).2
      ((oracle st3 (.mmioLoad gicr.base 4 (stride + sWord 12))).1.wordVal &&& 0xffffffff#64) ≠ (aff32 &&& sWord 4294967295))
    (hlast1 :
      let lo0 := (oracle io.state (.mmioLoad gicr.base 4 8#64)).1.wordVal &&& 0xffffffff#64
      let st2 := (oracle (oracle io.state (.mmioLoad gicr.base 4 8#64)).2 (.mmioLoad gicr.base 4 12#64)).2
      let stride : Word := if (lo0 &&& sWord 2) != sWord 0 then sWord 262144 else sWord 131072
      (((oracle st2 (.mmioLoad gicr.base 4 (stride + sWord 8))).1.wordVal &&& 0xffffffff#64) &&& sWord 16) ≠ 0#64) :
    let lo0 := (oracle io.state (.mmioLoad gicr.base 4 8#64)).1.wordVal &&& 0xffffffff#64
    let st1 := (oracle io.state (.mmioLoad gicr.base 4 8#64)).2
    let hi0 := (oracle st1 (.mmioLoad gicr.base 4 12#64)).1.wordVal &&& 0xffffffff#64
    let st2 := (oracle st1 (.mmioLoad gicr.base 4 12#64)).2
    let stride : Word := if (lo0 &&& sWord 2) != sWord 0 then sWord 262144 else sWord 131072
    let lo1 := (oracle st2 (.mmioLoad gicr.base 4 (stride + sWord 8))).1.wordVal &&& 0xffffffff#64
    let st3 := (oracle st2 (.mmioLoad gicr.base 4 (stride + sWord 8))).2
    let hi1 := (oracle st3 (.mmioLoad gicr.base 4 (stride + sWord 12))).1.wordVal &&& 0xffffffff#64
    let st4 := (oracle st3 (.mmioLoad gicr.base 4 (stride + sWord 12))).2
    hal_a64_gic_redist_wake gicr aff32 oracle io =
      SRes.ok (sWord (-4)) {
        state := st4,
        events := io.events ++ [
          .mmioLoad gicr.base 4 8#64 lo0,
          .mmioLoad gicr.base 4 12#64 hi0,
          .mmioLoad gicr.base 4 (stride + sWord 8) lo1,
          .mmioLoad gicr.base 4 (stride + sWord 12) hi1
        ]
      } := by
  let lo0 := (oracle io.state (.mmioLoad gicr.base 4 8#64)).1.wordVal &&& 0xffffffff#64
  have hlen128 : 131072 ≤ gicr.len.toInt := by
    dsimp only [] at hlen; split at hlen <;> omega
  have h128k : (sWord 131072).toInt = 131072 := sWord_toInt_small 131072 (by omega) (by omega)
  have h256k : (sWord 262144).toInt = 262144 := sWord_toInt_small 262144 (by omega) (by omega)
  have hc : BitVec.slt gicr.len (sWord 131072) = false := (slt_false_iff _ _).mpr (by omega)
  have hdf : defaultFuel = (defaultFuel - 2) + 2 := by have := defaultFuel_ge_2m; omega
  have hadd0 : ∀ w : Word, sWord 0 + w = w := fun w => by
    have : sWord 0 = 0#64 := rfl; rw [this, BitVec.zero_add]
  have hb8 : gicr.inBoundsProp 8#64 4 := by unfold Slice.inBoundsProp; have : (8#64 : Word).toInt = 8 := rfl; omega
  have hb12 : gicr.inBoundsProp 12#64 4 := by unfold Slice.inBoundsProp; have : (12#64 : Word).toInt = 12 := rfl; omega
  have hne0 : (((oracle (oracle io.state (.mmioLoad gicr.base 4 8#64)).2 (.mmioLoad gicr.base 4 12#64)).1.wordVal &&& 0xffffffff#64) == aff32 &&& sWord 4294967295) = false := by
    cases h : (((oracle (oracle io.state (.mmioLoad gicr.base 4 8#64)).2 (.mmioLoad gicr.base 4 12#64)).1.wordVal &&& 0xffffffff#64) == aff32 &&& sWord 4294967295)
    · rfl
    · exfalso; exact hmiss0 (beq_iff_eq.mp h)
  have hnl0_b : (lo0 &&& sWord 16 != sWord 0) = false := by rw [hnotlast0]; rfl
  let io1 : IoEnv σ := {
    state := (oracle io.state (.mmioLoad gicr.base 4 8#64)).2,
    events := io.events ++ [.mmioLoad gicr.base 4 8#64 lo0]
  }
  let io2 : IoEnv σ := {
    state := (oracle io1.state (.mmioLoad gicr.base 4 12#64)).2,
    events := io1.events ++ [.mmioLoad gicr.base 4 12#64 ((oracle io1.state (.mmioLoad gicr.base 4 12#64)).1.wordVal &&& 0xffffffff#64)]
  }
  have hstride_ok : BitVec.slt gicr.len (sWord 0 + (if ((lo0 &&& sWord 2) != sWord 0) then sWord 262144 else sWord 131072)) = false := by
    rw [hadd0]
    by_cases hvlpi : (lo0 &&& sWord 2) ≠ 0#64
    · have hbt : (lo0 &&& sWord 2 != sWord 0) = true := by
        cases h : (lo0 &&& sWord 2 != sWord 0); exfalso; exact hvlpi (by simpa [sWord] using h); rfl
      rw [ite_pos hbt]
      have hlen' : 262144 + 131072 ≤ gicr.len.toInt := by simpa [lo0, hvlpi] using hlen
      exact (slt_false_iff _ _).mpr (by omega)
    · have h0eq : lo0 &&& sWord 2 = 0#64 := Classical.byContradiction hvlpi
      rw [ite_neg (by rw [h0eq]; decide)]
      have hlen' : 131072 + 131072 ≤ gicr.len.toInt := by simpa [lo0, h0eq] using hlen
      exact (slt_false_iff _ _).mpr (by omega)
  have h8_0 : Slice.mmioLoad 4 oracle gicr (sWord 0 + sWord 8) io = some (lo0, io1) :=
    mmioLoad4_aligned_step oracle gicr 8#64 io hb8 ⟨halign, rfl⟩
  have h12_0 : Slice.mmioLoad 4 oracle gicr (sWord 0 + sWord 12) io1 =
      some ((oracle io1.state (.mmioLoad gicr.base 4 12#64)).1.wordVal &&& 0xffffffff#64, io2) :=
    mmioLoad4_aligned_step oracle gicr 12#64 io1 hb12 ⟨halign, rfl⟩
  unfold hal_a64_gic_redist_wake; dsimp only []
  rw [ite_neg (by rw [hc]; decide), hdf]
  generalize defaultFuel - 2 = f2
  have hadv := gic_redist_loop0_advance_0 (f2 + 1) gicr (aff32 &&& sWord 4294967295) lo0 _ oracle io io1 io2
    ((sle_iff_toInt_le _ _).mpr (by rw [hadd0]; omega)) h8_0 h12_0 hne0 hnl0_b hstride_ok
  rw [hadv, hadd0]
  by_cases hvlpi : (lo0 &&& sWord 2) ≠ 0#64
  · have hbt : (lo0 &&& sWord 2 != sWord 0) = true := by
      cases h : (lo0 &&& sWord 2 != sWord 0); exfalso; exact hvlpi (by simpa [sWord] using h); rfl
    have hlen' : 262144 + 131072 ≤ gicr.len.toInt := by simpa [lo0, hvlpi] using hlen
    have hsum : (sWord 262144 + sWord 131072).toInt = 393216 := rfl
    have h8i : (sWord 262144 + sWord 8).toInt = 262152 := rfl
    have h12i : (sWord 262144 + sWord 12).toInt = 262156 := rfl
    rw [ite_pos hbt]
    have hmiss1' : ((oracle (oracle io2.state (.mmioLoad gicr.base 4 (sWord 262144 + sWord 8))).2
        (.mmioLoad gicr.base 4 (sWord 262144 + sWord 12))).1.wordVal &&& 0xffffffff#64) ≠
        (aff32 &&& sWord 4294967295) := by simpa [io2, io1, lo0, hbt] using hmiss1
    have hlast1' : (((oracle io2.state (.mmioLoad gicr.base 4 (sWord 262144 + sWord 8))).1.wordVal &&& 0xffffffff#64) &&& sWord 16) ≠ 0#64 := by
      simpa [io2, io1, lo0, hbt] using hlast1
    have hne1 : (((oracle (oracle io2.state (.mmioLoad gicr.base 4 (sWord 262144 + sWord 8))).2
        (.mmioLoad gicr.base 4 (sWord 262144 + sWord 12))).1.wordVal &&& 0xffffffff#64) ==
        aff32 &&& sWord 4294967295) = false := by
      cases h : (((oracle (oracle io2.state (.mmioLoad gicr.base 4 (sWord 262144 + sWord 8))).2
        (.mmioLoad gicr.base 4 (sWord 262144 + sWord 12))).1.wordVal &&& 0xffffffff#64) ==
        aff32 &&& sWord 4294967295)
      · rfl
      · exfalso; exact hmiss1' (beq_iff_eq.mp h)
    have hlast1_b : ((((oracle io2.state (.mmioLoad gicr.base 4 (sWord 262144 + sWord 8))).1.wordVal &&& 0xffffffff#64) &&& sWord 16) != sWord 0) = true := by
      cases h : ((((oracle io2.state (.mmioLoad gicr.base 4 (sWord 262144 + sWord 8))).1.wordVal &&& 0xffffffff#64) &&& sWord 16) != sWord 0)
      · exfalso; exact hlast1' (by simpa [sWord] using h)
      · rfl
    have hm8 := mmioLoad4_aligned_step oracle gicr (sWord 262144 + sWord 8) io2 (by unfold Slice.inBoundsProp; omega) ⟨halign, rfl⟩
    have hm12 := mmioLoad4_aligned_step oracle gicr (sWord 262144 + sWord 12)
      { state := (oracle io2.state (.mmioLoad gicr.base 4 (sWord 262144 + sWord 8))).2,
        events := io2.events ++ [.mmioLoad gicr.base 4 (sWord 262144 + sWord 8) ((oracle io2.state (.mmioLoad gicr.base 4 (sWord 262144 + sWord 8))).1.wordVal &&& 0xffffffff#64)] }
      (by unfold Slice.inBoundsProp; omega) ⟨halign, rfl⟩
    have hstep := gic_redist_loop0_last_256k f2 gicr (aff32 &&& sWord 4294967295) _ _ oracle io2 _ _
      ((sle_iff_toInt_le _ _).mpr (by omega)) hm8 hm12 hne1 hlast1_b
    rw [hstep]
    simp only [io2, io1, lo0, List.append_assoc]; rfl
  · have h0eq : lo0 &&& sWord 2 = 0#64 := Classical.byContradiction hvlpi
    have hbf : (lo0 &&& sWord 2 != sWord 0) = false := by rw [h0eq]; rfl
    have hlen' : 131072 + 131072 ≤ gicr.len.toInt := by simpa [lo0, h0eq] using hlen
    have hsum : (sWord 131072 + sWord 131072).toInt = 262144 := rfl
    have h8i : (sWord 131072 + sWord 8).toInt = 131080 := rfl
    have h12i : (sWord 131072 + sWord 12).toInt = 131084 := rfl
    rw [ite_neg (by rw [hbf]; decide)]
    have hmiss1' : ((oracle (oracle io2.state (.mmioLoad gicr.base 4 (sWord 131072 + sWord 8))).2
        (.mmioLoad gicr.base 4 (sWord 131072 + sWord 12))).1.wordVal &&& 0xffffffff#64) ≠
        (aff32 &&& sWord 4294967295) := by simpa [io2, io1, lo0, hbf] using hmiss1
    have hlast1' : (((oracle io2.state (.mmioLoad gicr.base 4 (sWord 131072 + sWord 8))).1.wordVal &&& 0xffffffff#64) &&& sWord 16) ≠ 0#64 := by
      simpa [io2, io1, lo0, hbf] using hlast1
    have hne1 : (((oracle (oracle io2.state (.mmioLoad gicr.base 4 (sWord 131072 + sWord 8))).2
        (.mmioLoad gicr.base 4 (sWord 131072 + sWord 12))).1.wordVal &&& 0xffffffff#64) ==
        aff32 &&& sWord 4294967295) = false := by
      cases h : (((oracle (oracle io2.state (.mmioLoad gicr.base 4 (sWord 131072 + sWord 8))).2
        (.mmioLoad gicr.base 4 (sWord 131072 + sWord 12))).1.wordVal &&& 0xffffffff#64) ==
        aff32 &&& sWord 4294967295)
      · rfl
      · exfalso; exact hmiss1' (beq_iff_eq.mp h)
    have hlast1_b : ((((oracle io2.state (.mmioLoad gicr.base 4 (sWord 131072 + sWord 8))).1.wordVal &&& 0xffffffff#64) &&& sWord 16) != sWord 0) = true := by
      cases h : ((((oracle io2.state (.mmioLoad gicr.base 4 (sWord 131072 + sWord 8))).1.wordVal &&& 0xffffffff#64) &&& sWord 16) != sWord 0)
      · exfalso; exact hlast1' (by simpa [sWord] using h)
      · rfl
    have hm8 := mmioLoad4_aligned_step oracle gicr (sWord 131072 + sWord 8) io2 (by unfold Slice.inBoundsProp; omega) ⟨halign, rfl⟩
    have hm12 := mmioLoad4_aligned_step oracle gicr (sWord 131072 + sWord 12)
      { state := (oracle io2.state (.mmioLoad gicr.base 4 (sWord 131072 + sWord 8))).2,
        events := io2.events ++ [.mmioLoad gicr.base 4 (sWord 131072 + sWord 8) ((oracle io2.state (.mmioLoad gicr.base 4 (sWord 131072 + sWord 8))).1.wordVal &&& 0xffffffff#64)] }
      (by unfold Slice.inBoundsProp; omega) ⟨halign, rfl⟩
    have hstep := gic_redist_loop0_last_128k f2 gicr (aff32 &&& sWord 4294967295) _ _ oracle io2 _ _
      ((sle_iff_toInt_le _ _).mpr (by omega)) hm8 hm12 hne1 hlast1_b
    rw [hstep]
    simp only [io2, io1, lo0, List.append_assoc]; rfl

-- =============================================================================
-- Section 3: Unprivileged VirtIO-MMIO Leaves
-- =============================================================================

theorem virtio_io_admit_exact_spec (caller_slot op mmio_base owner_slot dma_quarantined : Word) :
    let opValid := (1 ≤ op.toInt ∧ op.toInt ≤ 5) ∨ op = 7#64 ∨ op = 8#64
    (¬opValid → hal_a64_virtio_io_admit caller_slot op mmio_base owner_slot dma_quarantined = SRes.ok (sWord (-22)) ()) ∧
    (opValid → mmio_base = 0#64 → hal_a64_virtio_io_admit caller_slot op mmio_base owner_slot dma_quarantined = SRes.ok (sWord (-116)) ()) ∧
    (opValid → mmio_base ≠ 0#64 → (owner_slot.toInt < 0 ∨ owner_slot ≠ caller_slot) →
      hal_a64_virtio_io_admit caller_slot op mmio_base owner_slot dma_quarantined = SRes.ok (sWord (-1)) ()) ∧
    (opValid → mmio_base ≠ 0#64 → 0 ≤ owner_slot.toInt → owner_slot = caller_slot → dma_quarantined ≠ 0#64 →
      hal_a64_virtio_io_admit caller_slot op mmio_base owner_slot dma_quarantined = SRes.ok (sWord (-116)) ()) ∧
    (hal_a64_virtio_io_admit caller_slot op mmio_base owner_slot dma_quarantined = SRes.ok 0#64 () ↔
      opValid ∧ mmio_base ≠ 0#64 ∧ 0 ≤ owner_slot.toInt ∧ owner_slot = caller_slot ∧ dma_quarantined = 0#64) := by
  have h1 : (sWord 1).toInt = 1 := sWord_toInt_small 1 (by omega) (by omega)
  have h5 : (sWord 5).toInt = 5 := sWord_toInt_small 5 (by omega) (by omega)
  have h0 : (sWord 0).toInt = 0 := sWord_toInt_small 0 (by omega) (by omega)
  have hop_iff : ((BitVec.sle (sWord 1) op && BitVec.sle op (sWord 5)) || (op == sWord 7) || (op == sWord 8)) = true ↔
      ((1 ≤ op.toInt ∧ op.toInt ≤ 5) ∨ op = 7#64 ∨ op = 8#64) := by
    simp only [Bool.or_eq_true, Bool.and_eq_true, sle_iff_toInt_le, h1, h5, beq_iff_eq]
    have h7 : sWord 7 = 7#64 := rfl
    have h8 : sWord 8 = 8#64 := rfl
    rw [h7, h8]
    constructor
    · intro h; rcases h with (h | h) | h; exact Or.inl h; exact Or.inr (Or.inl h); exact Or.inr (Or.inr h)
    · intro h; rcases h with h | h | h; exact Or.inl (Or.inl h); exact Or.inl (Or.inr h); exact Or.inr h
  have hop_false : ((BitVec.sle (sWord 1) op && BitVec.sle op (sWord 5)) || (op == sWord 7) || (op == sWord 8)) = false ↔
      ¬((1 ≤ op.toInt ∧ op.toInt ≤ 5) ∨ op = 7#64 ∨ op = 8#64) := by
    cases h : ((BitVec.sle (sWord 1) op && BitVec.sle op (sWord 5)) || (op == sWord 7) || (op == sWord 8))
    · simp only [true_iff]; intro hp; have := hop_iff.mpr hp; rw [h] at this; cases this
    · constructor
      · intro hc; cases hc
      · intro hnp; exact absurd (hop_iff.mp h) hnp
  refine ⟨?_, ?_, ?_, ?_, ?_⟩
  · intro hno; unfold hal_a64_virtio_io_admit; rw [hop_false.mpr hno]; rfl
  · intro hop hm0; unfold hal_a64_virtio_io_admit; rw [hop_iff.mpr hop]; simp [hm0, sWord]
  · intro hop hmn hbad; unfold hal_a64_virtio_io_admit; rw [hop_iff.mpr hop]
    have hmbf : (mmio_base == sWord 0) = false := by
      cases h : (mmio_base == sWord 0); rfl; exfalso; exact hmn (beq_iff_eq.mp h)
    have hown : (BitVec.slt owner_slot (sWord 0) || (owner_slot != caller_slot)) = true := by
      rcases hbad with hlt | hne
      · have : BitVec.slt owner_slot (sWord 0) = true := (slt_iff_toInt_lt _ _).mpr (by omega)
        simp [this]
      · have : (owner_slot != caller_slot) = true := by
          cases h : (owner_slot != caller_slot); exfalso; exact hne (by simpa using h); rfl
        simp [this]
    simp [hmbf, hown]
  · intro hop hmn hown0 heq hq; unfold hal_a64_virtio_io_admit; rw [hop_iff.mpr hop]
    have hmbf : (mmio_base == sWord 0) = false := by
      cases h : (mmio_base == sWord 0); rfl; exfalso; exact hmn (beq_iff_eq.mp h)
    have hslt : BitVec.slt owner_slot (sWord 0) = false := (slt_false_iff _ _).mpr (by omega)
    have hqt : (dma_quarantined != sWord 0) = true := by
      cases h : (dma_quarantined != sWord 0); exfalso; exact hq (by simpa [sWord] using h); rfl
    rw [ite_neg (by decide), ite_neg (by rw [hmbf]; decide), ite_neg (by rw [hslt, heq]; simp), ite_pos hqt]
  · unfold hal_a64_virtio_io_admit
    by_cases hop : (1 ≤ op.toInt ∧ op.toInt ≤ 5) ∨ op = 7#64 ∨ op = 8#64
    · rw [hop_iff.mpr hop, ite_neg (by decide)]
      by_cases hm0 : mmio_base = 0#64
      · rw [ite_pos (by rw [hm0]; rfl)]
        constructor
        · intro h; cases h
        · intro ⟨_, h, _, _, _⟩; exact absurd hm0 h
      · have hmbf : (mmio_base == sWord 0) = false := by
          cases h : (mmio_base == sWord 0); rfl; exfalso; exact hm0 (beq_iff_eq.mp h)
        rw [ite_neg (by rw [hmbf]; decide)]
        by_cases hown : owner_slot.toInt < 0 ∨ owner_slot ≠ caller_slot
        · have ht : (BitVec.slt owner_slot (sWord 0) || (owner_slot != caller_slot)) = true := by
            rcases hown with hlt | hne
            · have : BitVec.slt owner_slot (sWord 0) = true := (slt_iff_toInt_lt _ _).mpr (by omega)
              simp [this]
            · have : (owner_slot != caller_slot) = true := by
                cases h : (owner_slot != caller_slot); exfalso; exact hne (by simpa using h); rfl
              simp [this]
          rw [ite_pos ht]
          constructor
          · intro h; cases h
          · intro ⟨_, _, h1, h2, _⟩
            rcases hown with h | h
            · omega
            · exact absurd h2 h
        · have hown0 : 0 ≤ owner_slot.toInt := by omega
          have heq : owner_slot = caller_slot := by
            by_cases h : owner_slot = caller_slot; exact h; exact absurd (Or.inr h) hown
          have hslt : BitVec.slt owner_slot (sWord 0) = false := (slt_false_iff _ _).mpr (by omega)
          rw [ite_neg (by rw [hslt, heq]; simp)]
          by_cases hq : dma_quarantined = 0#64
          · rw [ite_neg (by rw [hq]; decide)]
            have hs0 : sWord 0 = 0#64 := rfl
            rw [hs0]
            exact ⟨fun _ => ⟨hop, hm0, hown0, heq, hq⟩, fun _ => rfl⟩
          · have hqt : (dma_quarantined != sWord 0) = true := by
              cases h : (dma_quarantined != sWord 0); exfalso; exact hq (by simpa [sWord] using h); rfl
            rw [ite_pos hqt]
            constructor
            · intro h; cases h
            · intro ⟨_, _, _, _, h5⟩; exact absurd h5 hq
    · rw [hop_false.mpr hop, ite_pos (by decide)]
      constructor
      · intro h; cases h
      · intro ⟨h, _, _, _, _⟩; exact absurd h hop

theorem virtio_role_classify_exact_spec (magic : Word) :
    ((magic &&& sWord 4294967295) = sWord 1129533249 →
      hal_a64_virtio_role_classify magic = SRes.ok 0#64 ()) ∧
    ((magic &&& sWord 4294967295) ≠ sWord 1129533249 → magic = sWord 13882761409679169 →
      hal_a64_virtio_role_classify magic = SRes.ok 2#64 ()) ∧
    ((magic &&& sWord 4294967295) ≠ sWord 1129533249 → magic ≠ sWord 13882761409679169 →
      hal_a64_virtio_role_classify magic = SRes.ok (sWord (-2)) ()) := by
  refine ⟨?_, ?_, ?_⟩
  · intro h; unfold hal_a64_virtio_role_classify; rw [ite_pos (by rw [h]; exact beq_self_eq_true _)]; rfl
  · intro h1 h2; unfold hal_a64_virtio_role_classify
    have hb1 : ((magic &&& sWord 4294967295) == sWord 1129533249) = false := by
      cases h : ((magic &&& sWord 4294967295) == sWord 1129533249); rfl; exfalso; exact h1 (beq_iff_eq.mp h)
    rw [ite_neg (by rw [hb1]; decide), ite_pos (by rw [h2]; exact beq_self_eq_true _)]; rfl
  · intro h1 h2; unfold hal_a64_virtio_role_classify
    have hb1 : ((magic &&& sWord 4294967295) == sWord 1129533249) = false := by
      cases h : ((magic &&& sWord 4294967295) == sWord 1129533249); rfl; exfalso; exact h1 (beq_iff_eq.mp h)
    have hb2 : (magic == sWord 13882761409679169) = false := by
      cases h : (magic == sWord 13882761409679169); rfl; exfalso; exact h2 (beq_iff_eq.mp h)
    rw [ite_neg (by rw [hb1]; decide), ite_neg (by rw [hb2]; decide)]

theorem virtio_probe_slot_rejects_short_slice {σ : Type} (mmio : Slice)
    (oracle : σ → IoOp → IoReply × σ) (io : IoEnv σ)
    (hshort : mmio.len.toInt < 16) :
    hal_a64_virtio_probe_slot mmio oracle io = SRes.ok (sWord (-1)) io := by
  unfold hal_a64_virtio_probe_slot
  have h16 : (sWord 16).toInt = 16 := sWord_toInt_small 16 (by omega) (by omega)
  have hc : BitVec.slt mmio.len (sWord 16) = true := (slt_iff_toInt_lt _ _).mpr (by omega)
  rw [ite_pos hc]

theorem virtio_probe_slot_traps_misaligned {σ : Type} (mmio : Slice)
    (oracle : σ → IoOp → IoReply × σ) (io : IoEnv σ)
    (hlen : 16 ≤ mmio.len.toInt) (hmis : mmio.base.toNat % 4 ≠ 0) :
    hal_a64_virtio_probe_slot mmio oracle io = SRes.trap io := by
  unfold hal_a64_virtio_probe_slot
  have h16 : (sWord 16).toInt = 16 := sWord_toInt_small 16 (by omega) (by omega)
  have hc : BitVec.slt mmio.len (sWord 16) = false := (slt_false_iff _ _).mpr (by omega)
  rw [ite_neg (by rw [hc]; decide)]
  rw [mmioLoad_traps_on_misaligned 4 oracle mmio (sWord 0) io (Or.inl hmis)]

theorem virtio_probe_slot_bad_magic {σ : Type} (mmio : Slice)
    (oracle : σ → IoOp → IoReply × σ) (io : IoEnv σ)
    (hlen : 16 ≤ mmio.len.toInt) (halign : mmio.base.toNat % 4 = 0)
    (hbad : ((oracle io.state (.mmioLoad mmio.base 4 0#64)).1.wordVal &&& 0xffffffff#64) ≠ sWord 1953655158) :
    let (r0, st1) := oracle io.state (.mmioLoad mmio.base 4 0#64)
    let m0 := r0.wordVal &&& 0xffffffff#64
    hal_a64_virtio_probe_slot mmio oracle io =
      SRes.ok 0#64 { state := st1, events := io.events ++ [.mmioLoad mmio.base 4 0#64 m0] } := by
  unfold hal_a64_virtio_probe_slot
  have h16 : (sWord 16).toInt = 16 := sWord_toInt_small 16 (by omega) (by omega)
  have hc : BitVec.slt mmio.len (sWord 16) = false := (slt_false_iff _ _).mpr (by omega)
  rw [ite_neg (by rw [hc]; decide)]
  have hb0 : mmio.inBoundsProp 0#64 4 := by unfold Slice.inBoundsProp; have : (0#64 : Word).toInt = 0 := rfl; omega
  have hs0 : sWord 0 = 0#64 := rfl
  rw [hs0, mmioLoad4_aligned_step oracle mmio 0#64 io hb0 ⟨halign, rfl⟩]
  dsimp only []
  have hne : (((oracle io.state (.mmioLoad mmio.base 4 0#64)).1.wordVal &&& 0xffffffff#64) != sWord 1953655158) = true := by
    cases h : (((oracle io.state (.mmioLoad mmio.base 4 0#64)).1.wordVal &&& 0xffffffff#64) != sWord 1953655158)
    · exfalso; exact hbad (by simpa using h)
    · rfl
  rw [ite_pos hne]

theorem virtio_probe_slot_v1_rejected {σ : Type} (mmio : Slice)
    (oracle : σ → IoOp → IoReply × σ) (io : IoEnv σ)
    (hlen : 16 ≤ mmio.len.toInt) (halign : mmio.base.toNat % 4 = 0)
    (hmag : ((oracle io.state (.mmioLoad mmio.base 4 0#64)).1.wordVal &&& 0xffffffff#64) = sWord 1953655158)
    (hdev : let st1 := (oracle io.state (.mmioLoad mmio.base 4 0#64)).2
            let d := (oracle st1 (.mmioLoad mmio.base 4 8#64)).1.wordVal &&& 0xffffffff#64
            d = 1#64 ∨ d = 2#64)
    (hver : let st1 := (oracle io.state (.mmioLoad mmio.base 4 0#64)).2
            let st2 := (oracle st1 (.mmioLoad mmio.base 4 8#64)).2
            ((oracle st2 (.mmioLoad mmio.base 4 4#64)).1.wordVal &&& 0xffffffff#64) ≠ 2#64) :
    let (_, st1) := oracle io.state (.mmioLoad mmio.base 4 0#64)
    let (r2, st2) := oracle st1 (.mmioLoad mmio.base 4 8#64)
    let dev := r2.wordVal &&& 0xffffffff#64
    let (r3, st3) := oracle st2 (.mmioLoad mmio.base 4 4#64)
    let ver := r3.wordVal &&& 0xffffffff#64
    hal_a64_virtio_probe_slot mmio oracle io =
      SRes.ok (sWord (-2)) {
        state := st3,
        events := io.events ++ [
          .mmioLoad mmio.base 4 0#64 (sWord 1953655158),
          .mmioLoad mmio.base 4 8#64 dev,
          .mmioLoad mmio.base 4 4#64 ver
        ]
      } := by
  unfold hal_a64_virtio_probe_slot
  have h16 : (sWord 16).toInt = 16 := sWord_toInt_small 16 (by omega) (by omega)
  have hc : BitVec.slt mmio.len (sWord 16) = false := (slt_false_iff _ _).mpr (by omega)
  rw [ite_neg (by rw [hc]; decide)]
  have hb0 : mmio.inBoundsProp 0#64 4 := by unfold Slice.inBoundsProp; have : (0#64 : Word).toInt = 0 := rfl; omega
  have hb8 : mmio.inBoundsProp 8#64 4 := by unfold Slice.inBoundsProp; have : (8#64 : Word).toInt = 8 := rfl; omega
  have hb4 : mmio.inBoundsProp 4#64 4 := by unfold Slice.inBoundsProp; have : (4#64 : Word).toInt = 4 := rfl; omega
  have hs0 : sWord 0 = 0#64 := rfl
  have hs8 : sWord 8 = 8#64 := rfl
  have hs4 : sWord 4 = 4#64 := rfl
  rw [hs0, hs8, hs4]
  rw [mmioLoad4_aligned_step oracle mmio 0#64 io hb0 ⟨halign, rfl⟩]
  dsimp only []
  rw [hmag, ite_neg (by decide)]
  rw [mmioLoad4_aligned_step oracle mmio 8#64 _ hb8 ⟨halign, rfl⟩]
  dsimp only []
  have hdev_f : ((((oracle (oracle io.state (.mmioLoad mmio.base 4 0#64)).2 (.mmioLoad mmio.base 4 8#64)).1.wordVal &&& 0xffffffff#64) != sWord 1) &&
      (((oracle (oracle io.state (.mmioLoad mmio.base 4 0#64)).2 (.mmioLoad mmio.base 4 8#64)).1.wordVal &&& 0xffffffff#64) != sWord 2)) = false := by
    rcases hdev with h1 | h2
    · rw [h1]; decide
    · rw [h2]; decide
  rw [ite_neg (by rw [hdev_f]; decide)]
  rw [mmioLoad4_aligned_step oracle mmio 4#64 _ hb4 ⟨halign, rfl⟩]
  dsimp only []
  have hver_t : (((oracle (oracle (oracle io.state (.mmioLoad mmio.base 4 0#64)).2 (.mmioLoad mmio.base 4 8#64)).2 (.mmioLoad mmio.base 4 4#64)).1.wordVal &&& 0xffffffff#64) != sWord 2) = true := by
    cases h : (((oracle (oracle (oracle io.state (.mmioLoad mmio.base 4 0#64)).2 (.mmioLoad mmio.base 4 8#64)).2 (.mmioLoad mmio.base 4 4#64)).1.wordVal &&& 0xffffffff#64) != sWord 2)
    · exfalso; exact hver (by simpa [sWord] using h)
    · rfl
  rw [ite_pos hver_t]
  simp only [List.append_assoc]
  rfl

theorem virtio_probe_slot_v2_match {σ : Type} (mmio : Slice)
    (oracle : σ → IoOp → IoReply × σ) (io : IoEnv σ)
    (hlen : 16 ≤ mmio.len.toInt) (halign : mmio.base.toNat % 4 = 0)
    (hmag : ((oracle io.state (.mmioLoad mmio.base 4 0#64)).1.wordVal &&& 0xffffffff#64) = sWord 1953655158)
    (hdev : let st1 := (oracle io.state (.mmioLoad mmio.base 4 0#64)).2
            let d := (oracle st1 (.mmioLoad mmio.base 4 8#64)).1.wordVal &&& 0xffffffff#64
            d = 1#64 ∨ d = 2#64)
    (hver : let st1 := (oracle io.state (.mmioLoad mmio.base 4 0#64)).2
            let st2 := (oracle st1 (.mmioLoad mmio.base 4 8#64)).2
            ((oracle st2 (.mmioLoad mmio.base 4 4#64)).1.wordVal &&& 0xffffffff#64) = 2#64) :
    let (_, st1) := oracle io.state (.mmioLoad mmio.base 4 0#64)
    let (r2, st2) := oracle st1 (.mmioLoad mmio.base 4 8#64)
    let dev := r2.wordVal &&& 0xffffffff#64
    let (_, st3) := oracle st2 (.mmioLoad mmio.base 4 4#64)
    hal_a64_virtio_probe_slot mmio oracle io =
      SRes.ok dev {
        state := st3,
        events := io.events ++ [
          .mmioLoad mmio.base 4 0#64 (sWord 1953655158),
          .mmioLoad mmio.base 4 8#64 dev,
          .mmioLoad mmio.base 4 4#64 2#64
        ]
      } := by
  unfold hal_a64_virtio_probe_slot
  have h16 : (sWord 16).toInt = 16 := sWord_toInt_small 16 (by omega) (by omega)
  have hc : BitVec.slt mmio.len (sWord 16) = false := (slt_false_iff _ _).mpr (by omega)
  rw [ite_neg (by rw [hc]; decide)]
  have hb0 : mmio.inBoundsProp 0#64 4 := by unfold Slice.inBoundsProp; have : (0#64 : Word).toInt = 0 := rfl; omega
  have hb8 : mmio.inBoundsProp 8#64 4 := by unfold Slice.inBoundsProp; have : (8#64 : Word).toInt = 8 := rfl; omega
  have hb4 : mmio.inBoundsProp 4#64 4 := by unfold Slice.inBoundsProp; have : (4#64 : Word).toInt = 4 := rfl; omega
  have hs0 : sWord 0 = 0#64 := rfl
  have hs8 : sWord 8 = 8#64 := rfl
  have hs4 : sWord 4 = 4#64 := rfl
  rw [hs0, hs8, hs4]
  rw [mmioLoad4_aligned_step oracle mmio 0#64 io hb0 ⟨halign, rfl⟩]
  dsimp only []
  rw [hmag, ite_neg (by decide)]
  rw [mmioLoad4_aligned_step oracle mmio 8#64 _ hb8 ⟨halign, rfl⟩]
  dsimp only []
  have hdev_f : ((((oracle (oracle io.state (.mmioLoad mmio.base 4 0#64)).2 (.mmioLoad mmio.base 4 8#64)).1.wordVal &&& 0xffffffff#64) != sWord 1) &&
      (((oracle (oracle io.state (.mmioLoad mmio.base 4 0#64)).2 (.mmioLoad mmio.base 4 8#64)).1.wordVal &&& 0xffffffff#64) != sWord 2)) = false := by
    rcases hdev with h1 | h2
    · rw [h1]; decide
    · rw [h2]; decide
  rw [ite_neg (by rw [hdev_f]; decide)]
  rw [mmioLoad4_aligned_step oracle mmio 4#64 _ hb4 ⟨halign, rfl⟩]
  dsimp only []
  rw [hver, ite_neg (by decide)]
  simp only [List.append_assoc]
  rfl

theorem virtio_reset_slot_rejects_short_slice {σ : Type} (mmio : Slice)
    (oracle : σ → IoOp → IoReply × σ) (io : IoEnv σ)
    (hshort : mmio.len.toInt < 116) :
    hal_a64_virtio_reset_slot mmio oracle io = SRes.ok (sWord (-1)) io := by
  unfold hal_a64_virtio_reset_slot
  have h116 : (sWord 116).toInt = 116 := sWord_toInt_small 116 (by omega) (by omega)
  have hc : BitVec.slt mmio.len (sWord 116) = true := (slt_iff_toInt_lt _ _).mpr (by omega)
  rw [ite_pos hc]

theorem virtio_reset_slot_traps_misaligned {σ : Type} (mmio : Slice)
    (oracle : σ → IoOp → IoReply × σ) (io : IoEnv σ)
    (hlen : 116 ≤ mmio.len.toInt) (hmis : mmio.base.toNat % 4 ≠ 0) :
    hal_a64_virtio_reset_slot mmio oracle io = SRes.trap io := by
  unfold hal_a64_virtio_reset_slot
  have h116 : (sWord 116).toInt = 116 := sWord_toInt_small 116 (by omega) (by omega)
  have hc : BitVec.slt mmio.len (sWord 116) = false := (slt_false_iff _ _).mpr (by omega)
  rw [ite_neg (by rw [hc]; decide)]
  rw [mmioStore_traps_on_invalid 4 oracle mmio (sWord 112) (sWord 0) io (Or.inr (Or.inl (by unfold Slice.isAligned; omega)))]

-- Helper: iterate oracle on status poll at offset 112
def virtioPollState {σ : Type} (oracle : σ → IoOp → IoReply × σ) (base : Word) : Nat → σ → σ
  | 0, st => st
  | k + 1, st => virtioPollState oracle base k (oracle st (.mmioLoad base 4 112#64)).2

private theorem virtio_reset_loop_succeeds_aux {σ : Type}
    (oracle : σ → IoOp → IoReply × σ) (mmio : Slice)
    (hlen : 116 ≤ mmio.len.toInt) (halign : mmio.base.toNat % 4 = 0) :
    ∀ k f (spins : Nat) (io : IoEnv σ),
      spins + k < 1000000 → k < f →
      (∀ j < k, ((oracle (virtioPollState oracle mmio.base j io.state) (.mmioLoad mmio.base 4 112#64)).1.wordVal &&& 0xffffffff#64) ≠ 0#64) →
      ((oracle (virtioPollState oracle mmio.base k io.state) (.mmioLoad mmio.base 4 112#64)).1.wordVal &&& 0xffffffff#64) = 0#64 →
      ∃ polls : List IoEvent,
        polls.length = k + 1 ∧
        (∀ e ∈ polls, ∃ v, e = .mmioLoad mmio.base 4 112#64 v) ∧
        hal_a64_virtio_reset_slot_loop_0 f oracle mmio (BitVec.ofNat 64 spins) io =
          SRes.ok (Flow.ret 0#64) {
            state := virtioPollState oracle mmio.base (k + 1) io.state,
            events := io.events ++ polls
          }
  | 0, f, spins, io, hbd, hf, _, hzero => by
    cases f with
    | zero => omega
    | succ f' =>
      unfold hal_a64_virtio_reset_slot_loop_0
      have hsp_n : (BitVec.ofNat 64 spins).toNat = spins := by rw [BitVec.toNat_ofNat]; exact Nat.mod_eq_of_lt (by omega)
      have ⟨_, hsp_i⟩ := toInt_nonneg_of_toNat_lt (BitVec.ofNat 64 spins) (by omega)
      have h1m : (sWord 1000000).toInt = 1000000 := sWord_toInt_small 1000000 (by omega) (by omega)
      have hlt : BitVec.slt (BitVec.ofNat 64 spins) (sWord 1000000) = true := (slt_iff_toInt_lt _ _).mpr (by omega)
      rw [ite_neg (by rw [hlt]; decide)]
      have hb : mmio.inBoundsProp 112#64 4 := by unfold Slice.inBoundsProp; have : (112#64 : Word).toInt = 112 := rfl; omega
      have h112 : sWord 112 = 112#64 := rfl
      rw [h112, mmioLoad4_aligned_step oracle mmio 112#64 io hb ⟨halign, rfl⟩]
      dsimp only []
      simp only [virtioPollState] at hzero
      rw [hzero, ite_pos (show (0#64 == sWord 0) = true from rfl)]
      refine ⟨[.mmioLoad mmio.base 4 112#64 0#64], rfl, ?_, ?_⟩
      · intro e he; simp at he; exact ⟨0#64, he⟩
      · rfl
  | k + 1, f, spins, io, hbd, hf, hnz, hzero => by
    cases f with
    | zero => omega
    | succ f' =>
      unfold hal_a64_virtio_reset_slot_loop_0
      have hsp_n : (BitVec.ofNat 64 spins).toNat = spins := by rw [BitVec.toNat_ofNat]; exact Nat.mod_eq_of_lt (by omega)
      have ⟨_, hsp_i⟩ := toInt_nonneg_of_toNat_lt (BitVec.ofNat 64 spins) (by omega)
      have h1m : (sWord 1000000).toInt = 1000000 := sWord_toInt_small 1000000 (by omega) (by omega)
      have hlt : BitVec.slt (BitVec.ofNat 64 spins) (sWord 1000000) = true := (slt_iff_toInt_lt _ _).mpr (by omega)
      rw [ite_neg (by rw [hlt]; decide)]
      have hb : mmio.inBoundsProp 112#64 4 := by unfold Slice.inBoundsProp; have : (112#64 : Word).toInt = 112 := rfl; omega
      have h112 : sWord 112 = 112#64 := rfl
      rw [h112, mmioLoad4_aligned_step oracle mmio 112#64 io hb ⟨halign, rfl⟩]
      dsimp only []
      have hnz0 : ((oracle io.state (.mmioLoad mmio.base 4 112#64)).1.wordVal &&& 0xffffffff#64) ≠ 0#64 :=
        hnz 0 (Nat.zero_lt_succ k)
      have hbf : (((oracle io.state (.mmioLoad mmio.base 4 112#64)).1.wordVal &&& 0xffffffff#64) == sWord 0) = false := by
        cases h : (((oracle io.state (.mmioLoad mmio.base 4 112#64)).1.wordVal &&& 0xffffffff#64) == sWord 0)
        · rfl
        · exfalso; exact hnz0 (beq_iff_eq.mp h)
      rw [ite_neg (by rw [hbf]; decide)]
      rw [ofNat_add_one spins (by omega)]
      let v0 := (oracle io.state (.mmioLoad mmio.base 4 112#64)).1.wordVal &&& 0xffffffff#64
      let st1 := (oracle io.state (.mmioLoad mmio.base 4 112#64)).2
      obtain ⟨polls', hlen', hall', hrec⟩ := virtio_reset_loop_succeeds_aux oracle mmio hlen halign k f' (spins + 1)
        { state := st1, events := io.events ++ [.mmioLoad mmio.base 4 112#64 v0] }
        (by omega) (by omega)
        (fun j hj => hnz (j + 1) (Nat.succ_lt_succ hj))
        hzero
      refine ⟨.mmioLoad mmio.base 4 112#64 v0 :: polls', ?_, ?_, ?_⟩
      · simp [hlen']
      · intro e he
        simp only [List.mem_cons] at he
        rcases he with rfl | hm
        · exact ⟨v0, rfl⟩
        · exact hall' e hm
      · rw [hrec]
        simp [virtioPollState, st1, List.append_assoc]

theorem virtio_reset_slot_succeeds_within_bound {σ : Type} (mmio : Slice)
    (oracle : σ → IoOp → IoReply × σ) (io : IoEnv σ) (k : Nat)
    (hlen : 116 ≤ mmio.len.toInt) (halign : mmio.base.toNat % 4 = 0)
    (hk : k < 1000000)
    (hnz : let st0 := (oracle (oracle io.state (.mmioStore mmio.base 4 112#64 0#64)).2 (.fence .seq)).2
           ∀ j < k, ((oracle (virtioPollState oracle mmio.base j st0) (.mmioLoad mmio.base 4 112#64)).1.wordVal &&& 0xffffffff#64) ≠ 0#64)
    (hzero : let st0 := (oracle (oracle io.state (.mmioStore mmio.base 4 112#64 0#64)).2 (.fence .seq)).2
             ((oracle (virtioPollState oracle mmio.base k st0) (.mmioLoad mmio.base 4 112#64)).1.wordVal &&& 0xffffffff#64) = 0#64) :
    let st0 := (oracle (oracle io.state (.mmioStore mmio.base 4 112#64 0#64)).2 (.fence .seq)).2
    ∃ polls : List IoEvent,
      polls.length = k + 1 ∧
      (∀ e ∈ polls, ∃ v, e = .mmioLoad mmio.base 4 112#64 v) ∧
      hal_a64_virtio_reset_slot mmio oracle io =
        SRes.ok 0#64 {
          state := virtioPollState oracle mmio.base (k + 1) st0,
          events := io.events ++ [.mmioStore mmio.base 4 112#64 0#64, .fence .seq] ++ polls
        } := by
  unfold hal_a64_virtio_reset_slot
  have h116 : (sWord 116).toInt = 116 := sWord_toInt_small 116 (by omega) (by omega)
  have hc : BitVec.slt mmio.len (sWord 116) = false := (slt_false_iff _ _).mpr (by omega)
  rw [ite_neg (by rw [hc]; decide)]
  have hb : mmio.inBoundsProp 112#64 4 := by unfold Slice.inBoundsProp; have : (112#64 : Word).toInt = 112 := rfl; omega
  have h112 : sWord 112 = 112#64 := rfl
  have hs0 : sWord 0 = 0#64 := rfl
  rw [h112, hs0, mmioStore4_aligned_step oracle mmio 112#64 0#64 io hb ⟨halign, rfl⟩ (by decide)]
  dsimp only []
  let st0 := (oracle (oracle io.state (.mmioStore mmio.base 4 112#64 0#64)).2 (.fence .seq)).2
  let io1 : IoEnv σ := { state := st0, events := io.events ++ [.mmioStore mmio.base 4 112#64 0#64, .fence .seq] }
  have hio1_eq : sFence oracle FenceKind.seq
      { state := (oracle io.state (.mmioStore mmio.base 4 112#64 0#64)).2,
        events := io.events ++ [.mmioStore mmio.base 4 112#64 0#64] } = io1 := by
    unfold sFence IoEnv.step IoOp.normalize normalizeReply mkEvent
    dsimp only [io1, st0]
    rw [List.append_assoc]
    rfl
  rw [hio1_eq]
  have hk_fuel : k < defaultFuel := by have := defaultFuel_ge_2m; omega
  obtain ⟨polls, hplen, hpall, hloop⟩ :=
    virtio_reset_loop_succeeds_aux oracle mmio hlen halign k defaultFuel 0 io1 (by omega) hk_fuel hnz hzero
  have h0b : (BitVec.ofNat 64 0) = 0#64 := rfl
  rw [h0b] at hloop
  refine ⟨polls, hplen, hpall, ?_⟩
  rw [hloop]

private theorem virtio_reset_loop_timeout_aux {σ : Type}
    (oracle : σ → IoOp → IoReply × σ) (mmio : Slice)
    (hlen : 116 ≤ mmio.len.toInt) (halign : mmio.base.toNat % 4 = 0)
    (hnz : ∀ st, ((oracle st (.mmioLoad mmio.base 4 112#64)).1.wordVal &&& 0xffffffff#64) ≠ 0#64) :
    ∀ k f (spins : Nat) (io : IoEnv σ),
      spins + k = 1000000 → k < f →
      ∃ polls : List IoEvent,
        polls.length = k ∧
        (∀ e ∈ polls, ∃ v, e = .mmioLoad mmio.base 4 112#64 v) ∧
        hal_a64_virtio_reset_slot_loop_0 f oracle mmio (BitVec.ofNat 64 spins) io =
          SRes.ok (Flow.next (BitVec.ofNat 64 1000000)) {
            state := virtioPollState oracle mmio.base k io.state,
            events := io.events ++ polls
          }
  | 0, f, spins, io, hsum, hf => by
    cases f with
    | zero => omega
    | succ f' =>
      have hsp : spins = 1000000 := by omega
      subst hsp
      unfold hal_a64_virtio_reset_slot_loop_0
      have hc : BitVec.slt (BitVec.ofNat 64 1000000) (sWord 1000000) = false := by decide
      simp [hc, virtioPollState]
  | k + 1, f, spins, io, hsum, hf => by
    cases f with
    | zero => omega
    | succ f' =>
      unfold hal_a64_virtio_reset_slot_loop_0
      have hsp_n : (BitVec.ofNat 64 spins).toNat = spins := by rw [BitVec.toNat_ofNat]; exact Nat.mod_eq_of_lt (by omega)
      have ⟨_, hsp_i⟩ := toInt_nonneg_of_toNat_lt (BitVec.ofNat 64 spins) (by omega)
      have h1m : (sWord 1000000).toInt = 1000000 := sWord_toInt_small 1000000 (by omega) (by omega)
      have hlt : BitVec.slt (BitVec.ofNat 64 spins) (sWord 1000000) = true := (slt_iff_toInt_lt _ _).mpr (by omega)
      rw [ite_neg (by rw [hlt]; decide)]
      have hb : mmio.inBoundsProp 112#64 4 := by unfold Slice.inBoundsProp; have : (112#64 : Word).toInt = 112 := rfl; omega
      have h112 : sWord 112 = 112#64 := rfl
      rw [h112, mmioLoad4_aligned_step oracle mmio 112#64 io hb ⟨halign, rfl⟩]
      dsimp only []
      have hnz0 := hnz io.state
      have hbf : (((oracle io.state (.mmioLoad mmio.base 4 112#64)).1.wordVal &&& 0xffffffff#64) == sWord 0) = false := by
        cases h : (((oracle io.state (.mmioLoad mmio.base 4 112#64)).1.wordVal &&& 0xffffffff#64) == sWord 0)
        · rfl
        · exfalso; exact hnz0 (beq_iff_eq.mp h)
      rw [ite_neg (by rw [hbf]; decide)]
      rw [ofNat_add_one spins (by omega)]
      let v0 := (oracle io.state (.mmioLoad mmio.base 4 112#64)).1.wordVal &&& 0xffffffff#64
      let st1 := (oracle io.state (.mmioLoad mmio.base 4 112#64)).2
      obtain ⟨polls', hlen', hall', hrec⟩ := virtio_reset_loop_timeout_aux oracle mmio hlen halign hnz k f' (spins + 1)
        { state := st1, events := io.events ++ [.mmioLoad mmio.base 4 112#64 v0] }
        (by omega) (by omega)
      refine ⟨.mmioLoad mmio.base 4 112#64 v0 :: polls', ?_, ?_, ?_⟩
      · simp [hlen']
      · intro e he
        simp only [List.mem_cons] at he
        rcases he with rfl | hm
        · exact ⟨v0, rfl⟩
        · exact hall' e hm
      · rw [hrec]
        simp [virtioPollState, st1, List.append_assoc]

theorem virtio_reset_slot_timeout {σ : Type} (mmio : Slice)
    (oracle : σ → IoOp → IoReply × σ) (io : IoEnv σ)
    (hlen : 116 ≤ mmio.len.toInt) (halign : mmio.base.toNat % 4 = 0)
    (hnz : ∀ st, ((oracle st (.mmioLoad mmio.base 4 112#64)).1.wordVal &&& 0xffffffff#64) ≠ 0#64) :
    let st0 := (oracle (oracle io.state (.mmioStore mmio.base 4 112#64 0#64)).2 (.fence .seq)).2
    ∃ polls : List IoEvent,
      polls.length = 1000000 ∧
      (∀ e ∈ polls, ∃ v, e = .mmioLoad mmio.base 4 112#64 v) ∧
      hal_a64_virtio_reset_slot mmio oracle io =
        SRes.ok (sWord (-2)) {
          state := virtioPollState oracle mmio.base 1000000 st0,
          events := io.events ++ [.mmioStore mmio.base 4 112#64 0#64, .fence .seq] ++ polls
        } := by
  unfold hal_a64_virtio_reset_slot
  have h116 : (sWord 116).toInt = 116 := sWord_toInt_small 116 (by omega) (by omega)
  have hc : BitVec.slt mmio.len (sWord 116) = false := (slt_false_iff _ _).mpr (by omega)
  rw [ite_neg (by rw [hc]; decide)]
  have hb : mmio.inBoundsProp 112#64 4 := by unfold Slice.inBoundsProp; have : (112#64 : Word).toInt = 112 := rfl; omega
  have h112 : sWord 112 = 112#64 := rfl
  have hs0 : sWord 0 = 0#64 := rfl
  rw [h112, hs0, mmioStore4_aligned_step oracle mmio 112#64 0#64 io hb ⟨halign, rfl⟩ (by decide)]
  dsimp only []
  let st0 := (oracle (oracle io.state (.mmioStore mmio.base 4 112#64 0#64)).2 (.fence .seq)).2
  let io1 : IoEnv σ := { state := st0, events := io.events ++ [.mmioStore mmio.base 4 112#64 0#64, .fence .seq] }
  have hio1_eq : sFence oracle FenceKind.seq
      { state := (oracle io.state (.mmioStore mmio.base 4 112#64 0#64)).2,
        events := io.events ++ [.mmioStore mmio.base 4 112#64 0#64] } = io1 := by
    unfold sFence IoEnv.step IoOp.normalize normalizeReply mkEvent
    dsimp only [io1, st0]
    rw [List.append_assoc]
    rfl
  rw [hio1_eq]
  have hfuel : 1000000 < defaultFuel := by have := defaultFuel_ge_2m; omega
  obtain ⟨polls, hplen, hpall, hloop⟩ :=
    virtio_reset_loop_timeout_aux oracle mmio hlen halign hnz 1000000 defaultFuel 0 io1 rfl hfuel
  have h0b : (BitVec.ofNat 64 0) = 0#64 := rfl
  rw [h0b] at hloop
  refine ⟨polls, hplen, hpall, ?_⟩
  rw [hloop]

-- =============================================================================
-- Section 4: Privileged D4a AArch64 EL1 Leaves
-- =============================================================================

theorem gic_mpidr_aff_exact_trace_and_pack {σ : Type}
    (oracle : σ → IoOp → IoReply × σ) (io : IoEnv σ) :
    let (r, st') := oracle io.state (.a64Mrs "MPIDR_EL1")
    let m := r.wordVal
    let aff := (m &&& sWord 16777215) ||| ((sShr m (sWord 8)) &&& sWord 4278190080)
    hal_a64_gic_mpidr_aff oracle io =
      SRes.ok aff { state := st', events := io.events ++ [.a64Mrs "MPIDR_EL1" m] } ∧
    aff.toNat < 2 ^ 32 ∧
    byteAt aff 0 = byteAt m 0 ∧
    byteAt aff 1 = byteAt m 1 ∧
    byteAt aff 2 = byteAt m 2 ∧
    byteAt aff 3 = byteAt m 4 := by
  let m := (oracle io.state (.a64Mrs "MPIDR_EL1")).1.wordVal
  let aff := (m &&& sWord 16777215) ||| ((sShr m (sWord 8)) &&& sWord 4278190080)
  have htrace : hal_a64_gic_mpidr_aff oracle io =
      SRes.ok aff { state := (oracle io.state (.a64Mrs "MPIDR_EL1")).2, events := io.events ++ [.a64Mrs "MPIDR_EL1" m] } := rfl
  have hlt1 : (m &&& sWord 16777215).toNat < 2 ^ 32 := by
    rw [BitVec.toNat_and]
    have hm : (sWord 16777215).toNat = 16777215 := rfl
    rw [hm]; have := Nat.and_le_right (n := m.toNat) (m := 16777215); omega
  have hlt2 : ((sShr m (sWord 8)) &&& sWord 4278190080).toNat < 2 ^ 32 := by
    rw [BitVec.toNat_and]
    have hm : (sWord 4278190080).toNat = 4278190080 := rfl
    rw [hm]; have := Nat.and_le_right (n := (sShr m (sWord 8)).toNat) (m := 4278190080); omega
  have hlt32 : aff.toNat < 2 ^ 32 := by
    rw [BitVec.toNat_or]; exact Nat.or_lt_two_pow hlt1 hlt2
  have hb0 : byteAt aff 0 = byteAt m 0 := by
    simp only [aff, byteAt_or, byteAt_and]
    have h1 : byteAt (sWord 16777215) 0 = 0xff#8 := rfl
    have h2 : byteAt (sWord 4278190080) 0 = 0x00#8 := rfl
    rw [h1, h2, byte_and_ff]; simp
  have hb1 : byteAt aff 1 = byteAt m 1 := by
    simp only [aff, byteAt_or, byteAt_and]
    have h1 : byteAt (sWord 16777215) 1 = 0xff#8 := rfl
    have h2 : byteAt (sWord 4278190080) 1 = 0x00#8 := rfl
    rw [h1, h2, byte_and_ff]; simp
  have hb2 : byteAt aff 2 = byteAt m 2 := by
    simp only [aff, byteAt_or, byteAt_and]
    have h1 : byteAt (sWord 16777215) 2 = 0xff#8 := rfl
    have h2 : byteAt (sWord 4278190080) 2 = 0x00#8 := rfl
    rw [h1, h2, byte_and_ff]; simp
  have hb3 : byteAt aff 3 = byteAt m 4 := by
    simp only [aff, byteAt_or, byteAt_and]
    have h1 : byteAt (sWord 16777215) 3 = 0x00#8 := rfl
    have h2 : byteAt (sWord 4278190080) 3 = 0xff#8 := rfl
    rw [h1, h2, byte_and_ff]; simp only [BitVec.and_zero, BitVec.zero_or]
    apply BitVec.eq_of_getLsbD_eq; intro i hi
    unfold sShr
    have h8 : (sWord 8).toNat % 64 = 8 := rfl
    rw [h8, byteAt_getLsbD (m >>> 8) 3 i hi, byteAt_getLsbD m 4 i hi, BitVec.getLsbD_ushiftRight]
    congr 1; omega
  exact ⟨htrace, hlt32, hb0, hb1, hb2, hb3⟩

theorem gic_ack_exact_trace_and_mask {σ : Type}
    (oracle : σ → IoOp → IoReply × σ) (io : IoEnv σ) :
    let (r, st') := oracle io.state (.a64Mrs "ICC_IAR1_EL1")
    let raw := r.wordVal
    let intid := raw &&& sWord 16777215
    hal_a64_gic_ack oracle io =
      SRes.ok intid { state := st', events := io.events ++ [.a64Mrs "ICC_IAR1_EL1" raw] } ∧
    intid.toNat < 2 ^ 24 := by
  refine ⟨rfl, ?_⟩
  rw [BitVec.toNat_and]
  have hm : (sWord 16777215).toNat = 16777215 := rfl
  rw [hm]
  have := Nat.and_le_right (n := ((oracle io.state (.a64Mrs "ICC_IAR1_EL1")).1.wordVal).toNat) (m := 16777215)
  omega

theorem gic_eoi_spurious_noop {σ : Type} (intid : Word)
    (oracle : σ → IoOp → IoReply × σ) (io : IoEnv σ)
    (hskip : intid.toInt < 0 ∨ (1020 ≤ intid.toInt ∧ intid.toInt ≤ 1023) ∨ 16777216 ≤ intid.toInt) :
    hal_a64_gic_eoi intid oracle io = SRes.ok 0#64 io := by
  unfold hal_a64_gic_eoi
  have h0 : (sWord 0).toInt = 0 := sWord_toInt_small 0 (by omega) (by omega)
  have h1020 : (sWord 1020).toInt = 1020 := sWord_toInt_small 1020 (by omega) (by omega)
  have h1023 : (sWord 1023).toInt = 1023 := sWord_toInt_small 1023 (by omega) (by omega)
  have h16m : (sWord 16777216).toInt = 16777216 := sWord_toInt_small 16777216 (by omega) (by omega)
  have hc : (BitVec.slt intid (sWord 0) || (BitVec.sle (sWord 1020) intid && BitVec.sle intid (sWord 1023)) ||
      BitVec.sle (sWord 16777216) intid) = true := by
    rcases hskip with h1 | ⟨h2, h3⟩ | h4
    · have ht : BitVec.slt intid (sWord 0) = true := (slt_iff_toInt_lt _ _).mpr (by omega)
      simp [ht]
    · have ht1 : BitVec.sle (sWord 1020) intid = true := (sle_iff_toInt_le _ _).mpr (by omega)
      have ht2 : BitVec.sle intid (sWord 1023) = true := (sle_iff_toInt_le _ _).mpr (by omega)
      simp [ht1, ht2]
    · have ht : BitVec.sle (sWord 16777216) intid = true := (sle_iff_toInt_le _ _).mpr (by omega)
      simp [ht]
  rw [ite_pos hc]
  rfl

theorem gic_eoi_valid_exact_trace {σ : Type} (intid : Word)
    (oracle : σ → IoOp → IoReply × σ) (io : IoEnv σ)
    (hlo : 0 ≤ intid.toInt) (hhi : intid.toInt < 16777216)
    (hnospur : ¬(1020 ≤ intid.toInt ∧ intid.toInt ≤ 1023)) :
    let v := intid &&& sWord 16777215
    let (_, st1) := oracle io.state (.a64Msr "ICC_EOIR1_EL1" v)
    let (_, st2) := oracle st1 .a64Isb
    hal_a64_gic_eoi intid oracle io =
      SRes.ok 0#64 {
        state := st2,
        events := io.events ++ [.a64Msr "ICC_EOIR1_EL1" v, .a64Isb]
      } := by
  unfold hal_a64_gic_eoi
  have h0 : (sWord 0).toInt = 0 := sWord_toInt_small 0 (by omega) (by omega)
  have h1020 : (sWord 1020).toInt = 1020 := sWord_toInt_small 1020 (by omega) (by omega)
  have h1023 : (sWord 1023).toInt = 1023 := sWord_toInt_small 1023 (by omega) (by omega)
  have h16m : (sWord 16777216).toInt = 16777216 := sWord_toInt_small 16777216 (by omega) (by omega)
  have hc1 : BitVec.slt intid (sWord 0) = false := (slt_false_iff _ _).mpr (by omega)
  have hc3 : BitVec.sle (sWord 16777216) intid = false := (sle_false_iff _ _).mpr (by omega)
  have hc2 : (BitVec.sle (sWord 1020) intid && BitVec.sle intid (sWord 1023)) = false := by
    by_cases hlt : intid.toInt < 1020
    · have hf : BitVec.sle (sWord 1020) intid = false := (sle_false_iff _ _).mpr (by omega)
      simp [hf]
    · have hf : BitVec.sle intid (sWord 1023) = false := (sle_false_iff _ _).mpr (by omega)
      simp [hf]
  rw [ite_neg (by rw [hc1, hc2, hc3]; decide)]
  unfold sIsaVoid IoEnv.step IoOp.normalize normalizeReply mkEvent
  simp only [List.append_assoc]
  rfl

theorem gic_send_sgi0_exact_trace {σ : Type} (target_mask : Word)
    (oracle : σ → IoOp → IoReply × σ) (io : IoEnv σ) :
    let m := target_mask &&& sWord 65535
    let (_, st1) := oracle io.state .a64DsbIshst
    let (_, st2) := oracle st1 (.a64Msr "ICC_SGI1R_EL1" m)
    let (_, st3) := oracle st2 .a64Isb
    hal_a64_gic_send_sgi0 target_mask oracle io =
      SRes.ok 0#64 {
        state := st3,
        events := io.events ++ [.a64DsbIshst, .a64Msr "ICC_SGI1R_EL1" m, .a64Isb]
      } := by
  unfold hal_a64_gic_send_sgi0 sIsaVoid IoEnv.step IoOp.normalize normalizeReply mkEvent
  simp only [List.append_assoc]
  rfl

theorem gic_cpu_init_sre_readback_abort {σ : Type}
    (oracle : σ → IoOp → IoReply × σ) (io : IoEnv σ)
    (habort :
      let (r1, st1) := oracle io.state (.a64Mrs "ICC_SRE_EL1")
      let (_, st2) := oracle st1 (.a64Msr "ICC_SRE_EL1" (r1.wordVal ||| sWord 1))
      let (_, st3) := oracle st2 .a64Isb
      let (r4, _) := oracle st3 (.a64Mrs "ICC_SRE_EL1")
      (r4.wordVal &&& sWord 1) = 0#64) :
    let (r1, st1) := oracle io.state (.a64Mrs "ICC_SRE_EL1")
    let (_, st2) := oracle st1 (.a64Msr "ICC_SRE_EL1" (r1.wordVal ||| sWord 1))
    let (_, st3) := oracle st2 .a64Isb
    let (r4, st4) := oracle st3 (.a64Mrs "ICC_SRE_EL1")
    hal_a64_gic_cpu_init oracle io =
      SRes.ok (sWord (-2)) {
        state := st4,
        events := io.events ++ [
          .a64Mrs "ICC_SRE_EL1" r1.wordVal,
          .a64Msr "ICC_SRE_EL1" (r1.wordVal ||| sWord 1),
          .a64Isb,
          .a64Mrs "ICC_SRE_EL1" r4.wordVal
        ]
      } := by
  unfold hal_a64_gic_cpu_init sIsaWord sIsaVoid IoEnv.step IoOp.normalize normalizeReply mkEvent
  dsimp only [] at habort ⊢
  change (if ((oracle (oracle (oracle (oracle io.state (.a64Mrs "ICC_SRE_EL1")).2
      (.a64Msr "ICC_SRE_EL1" ((oracle io.state (.a64Mrs "ICC_SRE_EL1")).1.wordVal ||| sWord 1))).2
      .a64Isb).2 (.a64Mrs "ICC_SRE_EL1")).1.wordVal &&& sWord 1) == sWord 0 then _ else _) = _
  rw [habort, ite_pos (show (0#64 == sWord 0) = true from rfl)]
  simp only [List.append_assoc]
  rfl

theorem gic_cpu_init_success_exact_trace {σ : Type}
    (oracle : σ → IoOp → IoReply × σ) (io : IoEnv σ)
    (hok :
      let (r1, st1) := oracle io.state (.a64Mrs "ICC_SRE_EL1")
      let (_, st2) := oracle st1 (.a64Msr "ICC_SRE_EL1" (r1.wordVal ||| sWord 1))
      let (_, st3) := oracle st2 .a64Isb
      let (r4, _) := oracle st3 (.a64Mrs "ICC_SRE_EL1")
      (r4.wordVal &&& sWord 1) ≠ 0#64) :
    let (r1, st1) := oracle io.state (.a64Mrs "ICC_SRE_EL1")
    let (_, st2) := oracle st1 (.a64Msr "ICC_SRE_EL1" (r1.wordVal ||| sWord 1))
    let (_, st3) := oracle st2 .a64Isb
    let (r4, st4) := oracle st3 (.a64Mrs "ICC_SRE_EL1")
    let (_, st5) := oracle st4 (.a64Msr "ICC_BPR1_EL1" (sWord 0))
    let (r6, st6) := oracle st5 (.a64Mrs "ICC_CTLR_EL1")
    let (_, st7) := oracle st6 (.a64Msr "ICC_CTLR_EL1" (r6.wordVal &&& sWord (-3)))
    let (_, st8) := oracle st7 (.a64Msr "ICC_PMR_EL1" (sWord 255))
    let (_, st9) := oracle st8 (.a64Msr "ICC_IGRPEN1_EL1" (sWord 1))
    let (_, st10) := oracle st9 .a64Isb
    hal_a64_gic_cpu_init oracle io =
      SRes.ok 0#64 {
        state := st10,
        events := io.events ++ [
          .a64Mrs "ICC_SRE_EL1" r1.wordVal,
          .a64Msr "ICC_SRE_EL1" (r1.wordVal ||| sWord 1),
          .a64Isb,
          .a64Mrs "ICC_SRE_EL1" r4.wordVal,
          .a64Msr "ICC_BPR1_EL1" (sWord 0),
          .a64Mrs "ICC_CTLR_EL1" r6.wordVal,
          .a64Msr "ICC_CTLR_EL1" (r6.wordVal &&& sWord (-3)),
          .a64Msr "ICC_PMR_EL1" (sWord 255),
          .a64Msr "ICC_IGRPEN1_EL1" (sWord 1),
          .a64Isb
        ]
      } := by
  unfold hal_a64_gic_cpu_init sIsaWord sIsaVoid IoEnv.step IoOp.normalize normalizeReply mkEvent
  dsimp only [] at hok ⊢
  have hbf : (((oracle (oracle (oracle (oracle io.state (.a64Mrs "ICC_SRE_EL1")).2
      (.a64Msr "ICC_SRE_EL1" ((oracle io.state (.a64Mrs "ICC_SRE_EL1")).1.wordVal ||| sWord 1))).2
      .a64Isb).2 (.a64Mrs "ICC_SRE_EL1")).1.wordVal &&& sWord 1) == sWord 0) = false := by
    cases h : (((oracle (oracle (oracle (oracle io.state (.a64Mrs "ICC_SRE_EL1")).2
      (.a64Msr "ICC_SRE_EL1" ((oracle io.state (.a64Mrs "ICC_SRE_EL1")).1.wordVal ||| sWord 1))).2
      .a64Isb).2 (.a64Mrs "ICC_SRE_EL1")).1.wordVal &&& sWord 1) == sWord 0)
    · rfl
    · exfalso; exact hok (beq_iff_eq.mp h)
  change (if ((oracle (oracle (oracle (oracle io.state (.a64Mrs "ICC_SRE_EL1")).2
      (.a64Msr "ICC_SRE_EL1" ((oracle io.state (.a64Mrs "ICC_SRE_EL1")).1.wordVal ||| sWord 1))).2
      .a64Isb).2 (.a64Mrs "ICC_SRE_EL1")).1.wordVal &&& sWord 1) == sWord 0 then _ else _) = _
  rw [ite_neg (by rw [hbf]; decide)]
  simp only [List.append_assoc]
  rfl

-- =============================================================================
-- Section 5: 1-to-1 Axiom Audits (100% of Public Theorems)
-- =============================================================================

#print axioms AlienOS.A64HalRefinementProofs.mmioLoad_traps_on_oob
#print axioms AlienOS.A64HalRefinementProofs.mmioLoad_traps_on_misaligned
#print axioms AlienOS.A64HalRefinementProofs.mmioStore_traps_on_invalid
#print axioms AlienOS.A64HalRefinementProofs.mmioLoad4_aligned_step
#print axioms AlienOS.A64HalRefinementProofs.mmioStore4_aligned_step
#print axioms AlienOS.A64HalRefinementProofs.atomic_traps_on_base1_off7
#print axioms AlienOS.A64HalRefinementProofs.atomic_cas_spinlock_spec
#print axioms AlienOS.A64HalRefinementProofs.atomic_xadd_wraps_and_isolates
#print axioms AlienOS.A64HalRefinementProofs.gic_intid_allowed_rejects_invalid_args
#print axioms AlienOS.A64HalRefinementProofs.gic_intid_allowed_total
#print axioms AlienOS.A64HalRefinementProofs.gic_intid_allowed_rejects_negative_owner
#print axioms AlienOS.A64HalRefinementProofs.gic_intid_allowed_iff
#print axioms AlienOS.A64HalRefinementProofs.gic_spi_enable_rejects_invalid_intid
#print axioms AlienOS.A64HalRefinementProofs.gic_spi_enable_rejects_short_slice
#print axioms AlienOS.A64HalRefinementProofs.gic_spi_enable_traps_misaligned
#print axioms AlienOS.A64HalRefinementProofs.gic_spi_enable_exact_trace
#print axioms AlienOS.A64HalRefinementProofs.gic_dist_enable_rejects_short_slice
#print axioms AlienOS.A64HalRefinementProofs.gic_dist_enable_traps_misaligned
#print axioms AlienOS.A64HalRefinementProofs.gic_dist_enable_loop0_clear_immediate
#print axioms AlienOS.A64HalRefinementProofs.gic_dist_enable_timeout_returns_neg2
#print axioms AlienOS.A64HalRefinementProofs.gic_dist_enable_latch_exact_trace
#print axioms AlienOS.A64HalRefinementProofs.gic_dist_enable_readback1_mismatch
#print axioms AlienOS.A64HalRefinementProofs.gic_dist_enable_readback2_mismatch
#print axioms AlienOS.A64HalRefinementProofs.gic_dist_enable_readback3_mismatch
#print axioms AlienOS.A64HalRefinementProofs.gic_dist_enable_any_oracle_exact_trace
#print axioms AlienOS.A64HalRefinementProofs.gic_redist_wake_rejects_short_slice
#print axioms AlienOS.A64HalRefinementProofs.gic_redist_wake_traps_misaligned
#print axioms AlienOS.A64HalRefinementProofs.gic_redist_wake_last_frame_not_found
#print axioms AlienOS.A64HalRefinementProofs.gic_redist_wake_asleep_timeout
#print axioms AlienOS.A64HalRefinementProofs.gic_redist_wake_matching_frame_succeeds
#print axioms AlienOS.A64HalRefinementProofs.gic_redist_wake_matching_frame_exact_trace
#print axioms AlienOS.A64HalRefinementProofs.gic_redist_wake_stride_walk_not_found
#print axioms AlienOS.A64HalRefinementProofs.virtio_io_admit_exact_spec
#print axioms AlienOS.A64HalRefinementProofs.virtio_role_classify_exact_spec
#print axioms AlienOS.A64HalRefinementProofs.virtio_probe_slot_rejects_short_slice
#print axioms AlienOS.A64HalRefinementProofs.virtio_probe_slot_traps_misaligned
#print axioms AlienOS.A64HalRefinementProofs.virtio_probe_slot_bad_magic
#print axioms AlienOS.A64HalRefinementProofs.virtio_probe_slot_v1_rejected
#print axioms AlienOS.A64HalRefinementProofs.virtio_probe_slot_v2_match
#print axioms AlienOS.A64HalRefinementProofs.virtio_reset_slot_rejects_short_slice
#print axioms AlienOS.A64HalRefinementProofs.virtio_reset_slot_traps_misaligned
#print axioms AlienOS.A64HalRefinementProofs.virtio_reset_slot_succeeds_within_bound
#print axioms AlienOS.A64HalRefinementProofs.virtio_reset_slot_timeout
#print axioms AlienOS.A64HalRefinementProofs.gic_mpidr_aff_exact_trace_and_pack
#print axioms AlienOS.A64HalRefinementProofs.gic_ack_exact_trace_and_mask
#print axioms AlienOS.A64HalRefinementProofs.gic_eoi_spurious_noop
#print axioms AlienOS.A64HalRefinementProofs.gic_eoi_valid_exact_trace
#print axioms AlienOS.A64HalRefinementProofs.gic_send_sgi0_exact_trace
#print axioms AlienOS.A64HalRefinementProofs.gic_cpu_init_sre_readback_abort
#print axioms AlienOS.A64HalRefinementProofs.gic_cpu_init_success_exact_trace

end AlienOS.A64HalRefinementProofs
