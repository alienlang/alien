-- @alien-proof: proof-of-unshipped
-- This file does not detect regressions in shipped .aln code.
-- The extracted source is bench/verify/alien_s/isr_atomics_fixture.aln, a fixture that only tests and proofs use.
-- End-to-end Init-only Lean 4.36.0 refinement proofs over ExtractedIsrAtomics.lean
-- Covers all 5 extracted (attrs isr) checked-atomic leaves:
--   isr_spin_trylock, isr_spin_unlock, isr_spin_lock_wait, isr_counter_inc, isr_counter_read
-- Proves mutual exclusion, lock acquire/release round-trip, bounded spin acquisition & timeout,
-- atomic counter wrapping increment + readback + byte isolation, short-slice bounds safety,
-- and 8-byte alignment trap safety.
-- Zero sorry, zero sorryAx, zero bv_decide, zero native_decide, zero custom axioms.

import AlienSModel
import ExtractedIsrAtomics

namespace AlienOS.IsrAtomicsProofs

open AlienSModel
open AlienOS.ExtractedIsrAtomics

-- =============================================================================
-- Section 0: Internal Arithmetic & Little-Endian Helpers
-- =============================================================================

private theorem isr_ite_pos {α : Type} {c : Prop} [Decidable c] {a b : α} (h : c) :
    (if c then a else b) = a := by
  simp only [h, ite_true]

private theorem isr_ite_neg {α : Type} {c : Prop} [Decidable c] {a b : α} (h : ¬c) :
    (if c then a else b) = b := by
  simp only [h, ite_false]

private theorem isr_sWord_toInt_small (n : Int) (hlo : -(2 ^ 63 : Int) ≤ n) (hhi : n < 2 ^ 63) :
    (sWord n).toInt = n := by
  unfold sWord
  rw [BitVec.toInt_ofInt, Int.bmod_def]
  have hcast : ((2 ^ 64 : Nat) : Int) = 18446744073709551616 := rfl
  rw [hcast]; omega

private theorem isr_slt_iff (a b : Word) : BitVec.slt a b = true ↔ a.toInt < b.toInt := by
  simp [BitVec.slt]

private theorem isr_slt_false_iff (a b : Word) : BitVec.slt a b = false ↔ b.toInt ≤ a.toInt := by
  constructor
  · intro h
    by_cases hlt : a.toInt < b.toInt
    · have := (isr_slt_iff a b).mpr hlt; rw [h] at this; cases this
    · omega
  · intro h
    cases hst : BitVec.slt a b with
    | false => rfl
    | true => have := (isr_slt_iff a b).mp hst; omega

private theorem isr_toNat_eq_toInt_of_nonneg (x : Word) (h : 0 ≤ x.toInt) :
    (x.toNat : Int) = x.toInt := by
  rw [BitVec.toInt_eq_toNat_cond] at h ⊢
  split at h
  · rename_i hlt; simp [hlt]
  · rename_i hge; have hx := x.isLt; omega

private theorem isr_toNat_lt_2pow63 (x : Word) (h : 0 ≤ x.toInt) : x.toNat < 2 ^ 63 := by
  have heq := isr_toNat_eq_toInt_of_nonneg x h
  have hlt : x.toInt < 2 ^ (64 - 1) := BitVec.toInt_lt
  omega

private theorem isr_ofNat_toInt_lt (n : Nat) (h : n < 2 ^ 63) :
    (BitVec.ofNat 64 n).toInt = (n : Int) := by
  have hnat : (BitVec.ofNat 64 n).toNat = n := by rw [BitVec.toNat_ofNat]; exact Nat.mod_eq_of_lt (by omega)
  rw [BitVec.toInt_eq_toNat_cond, hnat]
  have h2 : 2 * n < 2 ^ 64 := by omega
  simp [h2]

private theorem isr_ofNat_add_sWord1 (n : Nat) (h : n + 1 < 2 ^ 64) :
    BitVec.ofNat 64 n + sWord 1 = BitVec.ofNat 64 (n + 1) := by
  apply BitVec.eq_of_toNat_eq
  rw [BitVec.toNat_add, BitVec.toNat_ofNat, BitVec.toNat_ofNat]
  have h1 : (sWord 1).toNat = 1 := rfl
  rw [h1, Nat.mod_eq_of_lt (by omega), Nat.mod_eq_of_lt (by omega), Nat.mod_eq_of_lt h]

private theorem isr_readLE_writeLE_0 (data : Nat → UInt8) (v : Word) :
    Slice.readLE (Slice.writeLE data 0 8 v) 0 8 = v.toNat := by
  have hbyte : ∀ j < 8, (Slice.writeLE data 0 8 v j).toNat = (v.toNat / 2 ^ (8 * j)) % 256 := by
    intro j hj
    unfold Slice.writeLE
    have hin : 0 ≤ j ∧ j < 0 + 8 := by omega
    simp only [hin, and_self, ite_true, Nat.sub_zero]
    simp [Nat.shiftRight_eq_div_pow]
  have hb0 := hbyte 0 (by omega)
  have hb1 := hbyte 1 (by omega)
  have hb2 := hbyte 2 (by omega)
  have hb3 := hbyte 3 (by omega)
  have hb4 := hbyte 4 (by omega)
  have hb5 := hbyte 5 (by omega)
  have hb6 := hbyte 6 (by omega)
  have hb7 := hbyte 7 (by omega)
  unfold Slice.readLE Slice.readLE Slice.readLE Slice.readLE Slice.readLE Slice.readLE Slice.readLE Slice.readLE Slice.readLE
  rw [hb0, hb1, hb2, hb3, hb4, hb5, hb6, hb7]
  have hv : v.toNat < 2 ^ 64 := v.isLt
  omega

private theorem isr_word_ofNat_toNat (x : Word) : BitVec.ofNat 64 x.toNat = x :=
  BitVec.eq_of_toNat_eq (by rw [BitVec.toNat_ofNat]; exact Nat.mod_eq_of_lt x.isLt)

private theorem isr_inBounds_0_8 (s : Slice) (hlen : 8 ≤ s.len.toInt) :
    s.inBoundsProp (sWord 0) 8 := by
  unfold Slice.inBoundsProp
  have h0 : (sWord 0).toInt = 0 := rfl
  omega

-- =============================================================================
-- Section 1: Bounds Safety (Short Slice < 8 Bytes Rejects Cleanly with -1)
-- =============================================================================

theorem isr_spin_trylock_rejects_short {σ : Type} (lock : Slice)
    (oracle : σ → IoOp → IoReply × σ) (io : IoEnv σ) (hshort : lock.len.toInt < 8) :
    isr_spin_trylock lock oracle io = SRes.ok (sWord (-1)) (lock, io) := by
  unfold isr_spin_trylock
  have h8 : (sWord 8).toInt = 8 := isr_sWord_toInt_small 8 (by omega) (by omega)
  rw [isr_ite_pos ((isr_slt_iff _ _).mpr (by omega))]

theorem isr_spin_unlock_rejects_short {σ : Type} (lock : Slice)
    (oracle : σ → IoOp → IoReply × σ) (io : IoEnv σ) (hshort : lock.len.toInt < 8) :
    isr_spin_unlock lock oracle io = SRes.ok (sWord (-1)) (lock, io) := by
  unfold isr_spin_unlock
  have h8 : (sWord 8).toInt = 8 := isr_sWord_toInt_small 8 (by omega) (by omega)
  rw [isr_ite_pos ((isr_slt_iff _ _).mpr (by omega))]

theorem isr_spin_lock_wait_rejects_short {σ : Type} (lock : Slice) (max_spins : Word)
    (oracle : σ → IoOp → IoReply × σ) (io : IoEnv σ) (hshort : lock.len.toInt < 8) :
    isr_spin_lock_wait lock max_spins oracle io = SRes.ok (sWord (-1)) (lock, io) := by
  unfold isr_spin_lock_wait
  have h8 : (sWord 8).toInt = 8 := isr_sWord_toInt_small 8 (by omega) (by omega)
  rw [isr_ite_pos ((isr_slt_iff _ _).mpr (by omega))]

theorem isr_counter_inc_rejects_short (ctr : Slice) (delta : Word) (hshort : ctr.len.toInt < 8) :
    isr_counter_inc ctr delta = SRes.ok (sWord (-1)) ctr := by
  unfold isr_counter_inc
  have h8 : (sWord 8).toInt = 8 := isr_sWord_toInt_small 8 (by omega) (by omega)
  rw [isr_ite_pos ((isr_slt_iff _ _).mpr (by omega))]

theorem isr_counter_read_rejects_short (ctr : Slice) (hshort : ctr.len.toInt < 8) :
    isr_counter_read ctr = SRes.ok (sWord (-1)) () := by
  unfold isr_counter_read
  have h8 : (sWord 8).toInt = 8 := isr_sWord_toInt_small 8 (by omega) (by omega)
  rw [isr_ite_pos ((isr_slt_iff _ _).mpr (by omega))]

-- =============================================================================
-- Section 2: 8-Byte Alignment Trap Safety
-- =============================================================================

theorem isr_spin_trylock_traps_misaligned {σ : Type} (lock : Slice)
    (oracle : σ → IoOp → IoReply × σ) (io : IoEnv σ)
    (hlen : 8 ≤ lock.len.toInt) (hmis : lock.base.toNat % 8 ≠ 0) :
    isr_spin_trylock lock oracle io = SRes.trap (lock, io) := by
  unfold isr_spin_trylock
  have h8 : (sWord 8).toInt = 8 := isr_sWord_toInt_small 8 (by omega) (by omega)
  rw [isr_ite_neg (by rw [(isr_slt_false_iff _ _).mpr (by omega)]; decide)]
  have hna : ¬lock.isAligned (sWord 0) 8 := fun ⟨h1, _⟩ => hmis h1
  unfold Slice.atomicCas
  rw [isr_ite_neg (fun h => hna h.2)]

theorem isr_spin_unlock_traps_misaligned {σ : Type} (lock : Slice)
    (oracle : σ → IoOp → IoReply × σ) (io : IoEnv σ)
    (hlen : 8 ≤ lock.len.toInt) (hmis : lock.base.toNat % 8 ≠ 0) :
    isr_spin_unlock lock oracle io = SRes.trap (lock, sFence oracle FenceKind.rel io) := by
  unfold isr_spin_unlock
  have h8 : (sWord 8).toInt = 8 := isr_sWord_toInt_small 8 (by omega) (by omega)
  rw [isr_ite_neg (by rw [(isr_slt_false_iff _ _).mpr (by omega)]; decide)]
  have hna : ¬lock.isAligned (sWord 0) 8 := fun ⟨h1, _⟩ => hmis h1
  unfold Slice.atomicStoreRel
  rw [isr_ite_neg (fun h => hna h.2)]

theorem isr_counter_inc_traps_misaligned (ctr : Slice) (delta : Word)
    (hlen : 8 ≤ ctr.len.toInt) (hmis : ctr.base.toNat % 8 ≠ 0) :
    isr_counter_inc ctr delta = SRes.trap ctr := by
  unfold isr_counter_inc
  have h8 : (sWord 8).toInt = 8 := isr_sWord_toInt_small 8 (by omega) (by omega)
  rw [isr_ite_neg (by rw [(isr_slt_false_iff _ _).mpr (by omega)]; decide)]
  have hna : ¬ctr.isAligned (sWord 0) 8 := fun ⟨h1, _⟩ => hmis h1
  unfold Slice.atomicXadd
  rw [isr_ite_neg (fun h => hna h.2)]

theorem isr_counter_read_traps_misaligned (ctr : Slice)
    (hlen : 8 ≤ ctr.len.toInt) (hmis : ctr.base.toNat % 8 ≠ 0) :
    isr_counter_read ctr = SRes.trap () := by
  unfold isr_counter_read
  have h8 : (sWord 8).toInt = 8 := isr_sWord_toInt_small 8 (by omega) (by omega)
  rw [isr_ite_neg (by rw [(isr_slt_false_iff _ _).mpr (by omega)]; decide)]
  have hna : ¬ctr.isAligned (sWord 0) 8 := fun ⟨h1, _⟩ => hmis h1
  unfold Slice.atomicLoadAcq
  rw [isr_ite_neg (fun h => hna h.2)]

-- =============================================================================
-- Section 3: Spinlock Mutual Exclusion, Acquire/Release Round-Trip & Wait Loop
-- =============================================================================

theorem isr_spin_trylock_acquires_when_free {σ : Type} (lock : Slice)
    (oracle : σ → IoOp → IoReply × σ) (io : IoEnv σ)
    (hlen : 8 ≤ lock.len.toInt) (halign : lock.base.toNat % 8 = 0)
    (hfree : BitVec.ofNat 64 (Slice.readLE lock.data 0 8) = 0#64) :
    let lock' : Slice := { lock with data := Slice.writeLE lock.data 0 8 1#64 }
    let (_, st1) := oracle io.state (.fence .acq)
    let io' : IoEnv σ := { state := st1, events := io.events ++ [.fence .acq] }
    isr_spin_trylock lock oracle io = SRes.ok 1#64 (lock', io') ∧
    Slice.readLE lock'.data 0 8 = 1 ∧
    (∀ idx, 8 ≤ idx → lock'.data idx = lock.data idx) := by
  unfold isr_spin_trylock
  have h8 : (sWord 8).toInt = 8 := isr_sWord_toInt_small 8 (by omega) (by omega)
  rw [isr_ite_neg (by rw [(isr_slt_false_iff _ _).mpr (by omega)]; decide)]
  have hb := isr_inBounds_0_8 lock hlen
  have ha : lock.isAligned (sWord 0) 8 := ⟨halign, rfl⟩
  unfold Slice.atomicCas
  rw [isr_ite_pos ⟨hb, ha⟩]
  dsimp only []
  have h0n : (sWord 0).toNat = 0 := rfl
  rw [h0n, hfree, isr_ite_pos (show (0#64 == sWord 0) = true from rfl)]
  rw [isr_ite_pos (show (0#64 == sWord 0) = true from rfl)]
  refine ⟨rfl, ?_, ?_⟩
  · rw [isr_readLE_writeLE_0]; rfl
  · intro idx hge
    unfold Slice.writeLE
    have hnot : ¬(0 ≤ idx ∧ idx < 0 + 8) := by omega
    rw [isr_ite_neg hnot]

theorem isr_spin_trylock_mutual_exclusion {σ : Type} (lock : Slice)
    (oracle : σ → IoOp → IoReply × σ) (io : IoEnv σ)
    (hlen : 8 ≤ lock.len.toInt) (halign : lock.base.toNat % 8 = 0)
    (hheld : BitVec.ofNat 64 (Slice.readLE lock.data 0 8) ≠ 0#64) :
    isr_spin_trylock lock oracle io = SRes.ok 0#64 (lock, io) := by
  unfold isr_spin_trylock
  have h8 : (sWord 8).toInt = 8 := isr_sWord_toInt_small 8 (by omega) (by omega)
  rw [isr_ite_neg (by rw [(isr_slt_false_iff _ _).mpr (by omega)]; decide)]
  have hb := isr_inBounds_0_8 lock hlen
  have ha : lock.isAligned (sWord 0) 8 := ⟨halign, rfl⟩
  unfold Slice.atomicCas
  rw [isr_ite_pos ⟨hb, ha⟩]
  dsimp only []
  have h0n : (sWord 0).toNat = 0 := rfl
  rw [h0n]
  have hbf : (BitVec.ofNat 64 (Slice.readLE lock.data 0 8) == sWord 0) = false := by
    cases h : (BitVec.ofNat 64 (Slice.readLE lock.data 0 8) == sWord 0)
    · rfl
    · exfalso; exact hheld (beq_iff_eq.mp h)
  rw [isr_ite_neg (by rw [hbf]; decide)]
  rw [isr_ite_neg (by rw [hbf]; decide)]
  rfl

theorem isr_spin_trylock_second_acquire_denied {σ : Type} (lock : Slice)
    (oracle : σ → IoOp → IoReply × σ) (io : IoEnv σ)
    (hlen : 8 ≤ lock.len.toInt) (halign : lock.base.toNat % 8 = 0)
    (hfree : BitVec.ofNat 64 (Slice.readLE lock.data 0 8) = 0#64) :
    ∃ lock1 io1,
      isr_spin_trylock lock oracle io = SRes.ok 1#64 (lock1, io1) ∧
      isr_spin_trylock lock1 oracle io1 = SRes.ok 0#64 (lock1, io1) := by
  have ⟨h1, hr1, _⟩ := isr_spin_trylock_acquires_when_free lock oracle io hlen halign hfree
  refine ⟨{ lock with data := Slice.writeLE lock.data 0 8 1#64 },
          { state := (oracle io.state (.fence .acq)).2, events := io.events ++ [.fence .acq] }, h1, ?_⟩
  apply isr_spin_trylock_mutual_exclusion
  · exact hlen
  · exact halign
  · rw [hr1]; decide

theorem isr_spin_unlock_releases_and_reacquires {σ : Type} (lock : Slice)
    (oracle : σ → IoOp → IoReply × σ) (io : IoEnv σ)
    (hlen : 8 ≤ lock.len.toInt) (halign : lock.base.toNat % 8 = 0) :
    let lock' : Slice := { lock with data := Slice.writeLE lock.data 0 8 0#64 }
    let (_, st1) := oracle io.state (.fence .rel)
    let io1 : IoEnv σ := { state := st1, events := io.events ++ [.fence .rel] }
    isr_spin_unlock lock oracle io = SRes.ok 0#64 (lock', io1) ∧
    (∀ idx, 8 ≤ idx → lock'.data idx = lock.data idx) ∧
    ∃ lock2 io2, isr_spin_trylock lock' oracle io1 = SRes.ok 1#64 (lock2, io2) := by
  unfold isr_spin_unlock
  have h8 : (sWord 8).toInt = 8 := isr_sWord_toInt_small 8 (by omega) (by omega)
  rw [isr_ite_neg (by rw [(isr_slt_false_iff _ _).mpr (by omega)]; decide)]
  have hb := isr_inBounds_0_8 lock hlen
  have ha : lock.isAligned (sWord 0) 8 := ⟨halign, rfl⟩
  unfold Slice.atomicStoreRel
  rw [isr_ite_pos ⟨hb, ha⟩]
  have h0n : (sWord 0).toNat = 0 := rfl
  rw [h0n]
  refine ⟨rfl, ?_, ?_⟩
  · intro idx hge
    dsimp only []; unfold Slice.writeLE
    have hnot : ¬(0 ≤ idx ∧ idx < 0 + 8) := by omega
    rw [isr_ite_neg hnot]
  · have hfree' : BitVec.ofNat 64 (Slice.readLE (Slice.writeLE lock.data 0 8 0#64) 0 8) = 0#64 := by
      rw [isr_readLE_writeLE_0]; rfl
    have ⟨h2, _, _⟩ := isr_spin_trylock_acquires_when_free
      { lock with data := Slice.writeLE lock.data 0 8 0#64 } oracle
      { state := (oracle io.state (.fence .rel)).2, events := io.events ++ [.fence .rel] }
      hlen halign hfree'
    exact ⟨_, _, h2⟩

theorem isr_spin_lock_wait_acquires_free {σ : Type} (lock : Slice) (max_spins : Word)
    (oracle : σ → IoOp → IoReply × σ) (io : IoEnv σ)
    (hlen : 8 ≤ lock.len.toInt) (halign : lock.base.toNat % 8 = 0)
    (hpos : 0 < max_spins.toInt)
    (hfree : BitVec.ofNat 64 (Slice.readLE lock.data 0 8) = 0#64) :
    let lock' : Slice := { lock with data := Slice.writeLE lock.data 0 8 1#64 }
    let (_, st1) := oracle io.state (.fence .acq)
    isr_spin_lock_wait lock max_spins oracle io =
      SRes.ok 1#64 (lock', { state := st1, events := io.events ++ [.fence .acq] }) := by
  unfold isr_spin_lock_wait
  have h8 : (sWord 8).toInt = 8 := isr_sWord_toInt_small 8 (by omega) (by omega)
  rw [isr_ite_neg (by rw [(isr_slt_false_iff _ _).mpr (by omega)]; decide)]
  have hdf : defaultFuel = (defaultFuel - 1) + 1 := by unfold defaultFuel; omega
  rw [hdf]
  unfold isr_spin_lock_wait_loop_0; dsimp only []
  have h0i : (sWord 0).toInt = 0 := rfl
  have hlt : BitVec.slt (sWord 0) max_spins = true := (isr_slt_iff _ _).mpr (by omega)
  rw [isr_ite_neg (by rw [hlt]; decide)]
  have hb := isr_inBounds_0_8 lock hlen
  have ha : lock.isAligned (sWord 0) 8 := ⟨halign, rfl⟩
  unfold Slice.atomicCas
  rw [isr_ite_pos ⟨hb, ha⟩]
  dsimp only []
  have h0n : (sWord 0).toNat = 0 := rfl
  rw [h0n, hfree, isr_ite_pos (show (0#64 == sWord 0) = true from rfl)]
  dsimp only []
  rw [isr_ite_pos (show (0#64 == sWord 0) = true from rfl)]
  rfl

private theorem isr_spin_lock_wait_loop_timeout_aux {σ : Type} (lock : Slice) (max_spins : Word)
    (oracle : σ → IoOp → IoReply × σ) (io : IoEnv σ)
    (hlen : 8 ≤ lock.len.toInt) (halign : lock.base.toNat % 8 = 0)
    (hnn : 0 ≤ max_spins.toInt)
    (hheld : BitVec.ofNat 64 (Slice.readLE lock.data 0 8) ≠ 0#64) :
    ∀ rem fuel spins,
      spins + rem = max_spins.toNat → rem < fuel →
      isr_spin_lock_wait_loop_0 fuel oracle max_spins (BitVec.ofNat 64 spins) lock io =
        SRes.ok (Flow.next (BitVec.ofNat 64 max_spins.toNat)) (lock, io)
  | 0, fuel, spins, hsum, hfuel => by
    cases fuel with
    | zero => omega
    | succ f' =>
      have hsp : spins = max_spins.toNat := by omega
      subst hsp
      have hmn_lt := isr_toNat_lt_2pow63 max_spins hnn
      have hmn_eq := isr_toNat_eq_toInt_of_nonneg max_spins hnn
      have hsi := isr_ofNat_toInt_lt max_spins.toNat hmn_lt
      unfold isr_spin_lock_wait_loop_0
      rw [isr_ite_pos (by rw [(isr_slt_false_iff _ _).mpr (by omega)]; decide)]
  | rem + 1, fuel, spins, hsum, hfuel => by
    cases fuel with
    | zero => omega
    | succ f' =>
      have hmn_lt := isr_toNat_lt_2pow63 max_spins hnn
      have hmn_eq := isr_toNat_eq_toInt_of_nonneg max_spins hnn
      have hsi := isr_ofNat_toInt_lt spins (by omega)
      unfold isr_spin_lock_wait_loop_0
      rw [isr_ite_neg (by rw [(isr_slt_iff _ _).mpr (by omega)]; decide)]
      have hb := isr_inBounds_0_8 lock hlen
      have ha : lock.isAligned (sWord 0) 8 := ⟨halign, rfl⟩
      unfold Slice.atomicCas
      rw [isr_ite_pos ⟨hb, ha⟩]
      dsimp only []
      have h0n : (sWord 0).toNat = 0 := rfl
      rw [h0n]
      have hbf : (BitVec.ofNat 64 (Slice.readLE lock.data 0 8) == sWord 0) = false := by
        cases h : (BitVec.ofNat 64 (Slice.readLE lock.data 0 8) == sWord 0)
        · rfl
        · exfalso; exact hheld (beq_iff_eq.mp h)
      rw [isr_ite_neg (by rw [hbf]; decide)]
      rw [isr_ite_neg (by rw [hbf]; decide)]
      rw [isr_ofNat_add_sWord1 spins (by omega)]
      exact isr_spin_lock_wait_loop_timeout_aux lock max_spins oracle io hlen halign hnn hheld
        rem f' (spins + 1) (by omega) (by omega)

theorem isr_spin_lock_wait_timeout_when_held {σ : Type} (lock : Slice) (max_spins : Word)
    (oracle : σ → IoOp → IoReply × σ) (io : IoEnv σ)
    (hlen : 8 ≤ lock.len.toInt) (halign : lock.base.toNat % 8 = 0)
    (hnn : 0 ≤ max_spins.toInt)
    (hheld : BitVec.ofNat 64 (Slice.readLE lock.data 0 8) ≠ 0#64) :
    isr_spin_lock_wait lock max_spins oracle io = SRes.ok 0#64 (lock, io) := by
  unfold isr_spin_lock_wait; dsimp only []
  have h8 : (sWord 8).toInt = 8 := isr_sWord_toInt_small 8 (by omega) (by omega)
  rw [isr_ite_neg (by rw [(isr_slt_false_iff _ _).mpr (by omega)]; decide)]
  have hmn_lt := isr_toNat_lt_2pow63 max_spins hnn
  have hfuel : max_spins.toNat < defaultFuel := by unfold defaultFuel; omega
  have hs0 : sWord 0 = BitVec.ofNat 64 0 := rfl
  rw [hs0, isr_spin_lock_wait_loop_timeout_aux lock max_spins oracle io hlen halign hnn hheld
      max_spins.toNat defaultFuel 0 (by omega) hfuel]

-- =============================================================================
-- Section 4: Atomic Counter Increment & Acquire-Read Round-Trip + Isolation
-- =============================================================================

theorem isr_counter_inc_and_read_roundtrip (ctr : Slice) (delta : Word)
    (hlen : 8 ≤ ctr.len.toInt) (halign : ctr.base.toNat % 8 = 0) :
    let old := BitVec.ofNat 64 (Slice.readLE ctr.data 0 8)
    let ctr' : Slice := { ctr with data := Slice.writeLE ctr.data 0 8 (old + delta) }
    isr_counter_inc ctr delta = SRes.ok old ctr' ∧
    isr_counter_read ctr' = SRes.ok (old + delta) () ∧
    (∀ idx, 8 ≤ idx → ctr'.data idx = ctr.data idx) := by
  have h8 : (sWord 8).toInt = 8 := isr_sWord_toInt_small 8 (by omega) (by omega)
  have hb := isr_inBounds_0_8 ctr hlen
  have ha : ctr.isAligned (sWord 0) 8 := ⟨halign, rfl⟩
  have h0n : (sWord 0).toNat = 0 := rfl
  refine ⟨?_, ?_, ?_⟩
  · unfold isr_counter_inc
    rw [isr_ite_neg (by rw [(isr_slt_false_iff _ _).mpr (by omega)]; decide)]
    unfold Slice.atomicXadd
    rw [isr_ite_pos ⟨hb, ha⟩, h0n]
  · unfold isr_counter_read; dsimp only []
    rw [isr_ite_neg (by rw [(isr_slt_false_iff _ _).mpr (by omega)]; decide)]
    unfold Slice.atomicLoadAcq
    have hb' : ({ ctr with data := Slice.writeLE ctr.data 0 8 (BitVec.ofNat 64 (Slice.readLE ctr.data 0 8) + delta) }).inBoundsProp (sWord 0) 8 := hb
    have ha' : ({ ctr with data := Slice.writeLE ctr.data 0 8 (BitVec.ofNat 64 (Slice.readLE ctr.data 0 8) + delta) }).isAligned (sWord 0) 8 := ha
    rw [isr_ite_pos ⟨hb', ha'⟩, h0n]
    dsimp only []
    exact congrArg (fun x => SRes.ok x ()) (by rw [isr_readLE_writeLE_0]; exact isr_word_ofNat_toNat _)
  · intro idx hge
    dsimp only []; unfold Slice.writeLE
    have hnot : ¬(0 ≤ idx ∧ idx < 0 + 8) := by omega
    rw [isr_ite_neg hnot]

-- =============================================================================
-- Section 5: 1-to-1 Axiom Audits (100% of Public Theorems)
-- =============================================================================

#print axioms AlienOS.IsrAtomicsProofs.isr_spin_trylock_rejects_short
#print axioms AlienOS.IsrAtomicsProofs.isr_spin_unlock_rejects_short
#print axioms AlienOS.IsrAtomicsProofs.isr_spin_lock_wait_rejects_short
#print axioms AlienOS.IsrAtomicsProofs.isr_counter_inc_rejects_short
#print axioms AlienOS.IsrAtomicsProofs.isr_counter_read_rejects_short
#print axioms AlienOS.IsrAtomicsProofs.isr_spin_trylock_traps_misaligned
#print axioms AlienOS.IsrAtomicsProofs.isr_spin_unlock_traps_misaligned
#print axioms AlienOS.IsrAtomicsProofs.isr_counter_inc_traps_misaligned
#print axioms AlienOS.IsrAtomicsProofs.isr_counter_read_traps_misaligned
#print axioms AlienOS.IsrAtomicsProofs.isr_spin_trylock_acquires_when_free
#print axioms AlienOS.IsrAtomicsProofs.isr_spin_trylock_mutual_exclusion
#print axioms AlienOS.IsrAtomicsProofs.isr_spin_trylock_second_acquire_denied
#print axioms AlienOS.IsrAtomicsProofs.isr_spin_unlock_releases_and_reacquires
#print axioms AlienOS.IsrAtomicsProofs.isr_spin_lock_wait_acquires_free
#print axioms AlienOS.IsrAtomicsProofs.isr_spin_lock_wait_timeout_when_held
#print axioms AlienOS.IsrAtomicsProofs.isr_counter_inc_and_read_roundtrip

end AlienOS.IsrAtomicsProofs
