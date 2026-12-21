-- @alien-proof: design-spec
-- Abstract capability-table safety theorems (T1, T2, T7) proved over pinned AlienOSModel (zero concrete constants of its own; refined by extracted S1RefinementProofs.lean).
/-
  CapProofs.lean -- Machine-Checked Proofs for T1, T2, and T7 (Init-only Lean 4)

  Proves (0 sorry, 0 axiom, 0 native_decide, 0 bv_decide):
    - T7 (Bitfield Pack/Unpack Round-Trip & Non-Overlap):
        Exact BitVec 64 mask disjointness, full round-trip and bijection for `cap_pack`,
        exact round-trip for `pte_pack` (40-bit PFN, present, writable, user, moved, NX),
        and W^X + MOVED tombstone safety for `pte_pack_wx` / `pte_mk_moved`.
    - T1 (Monotonic Authority Attenuation):
        `cap_derive` never grants any right bit absent from the parent, preserves `obj_id`
        and `epoch`, succeeds iff the parent is valid with `RIGHT_G`, and stays monotonic
        across arbitrarily deep transitive derivation chains (`DerivedFrom`).
    - T2 (O(1) Epoch Revocation Soundness):
        `cap_revoke_epoch` immediately invalidates both the root capability and every
        transitively derived descendant without walking any derivation tree, prevents ABA
        wraparound via fail-closed saturation retirement, and preserves all capabilities
        to every distinct object `oid' != oid`.
-/

import AlienOSModel

namespace AlienOS

/-! ## Internal BitVec Helper Lemmas -/

private theorem getLsbD_ge_false {w : Nat} (x : BitVec w) {i : Nat} (hi : w ≤ i) :
    x.getLsbD i = false := by
  have h1 : x.toNat < 2 ^ w := x.isLt
  have h2 : 2 ^ w ≤ 2 ^ i := Nat.pow_le_pow_right (by omega) hi
  exact Nat.testBit_lt_two_pow (Nat.lt_of_lt_of_le h1 h2)

private theorem testBit_pow_ne (k i : Nat) (h : k ≠ i) :
    (2 ^ k).testBit i = false := by
  rw [Nat.testBit_two_pow]
  simp [h]

private theorem cap_active_mask_bit (i : Nat) :
    CAP_MASK_ACTIVE.getLsbD i = decide (i = 63) := by
  rw [CAP_MASK_ACTIVE, BitVec.getLsbD_ofNat]
  rw [show (0x8000000000000000 : Nat) = 2 ^ 63 by decide, Nat.testBit_two_pow]
  by_cases h : i = 63
  · subst h; decide
  · simp [h, Ne.symm h]

private theorem cap_active_ite_bit (act : Bool) (i : Nat) :
    (if act then CAP_MASK_ACTIVE else 0#64).getLsbD i = (act && decide (i = 63)) := by
  cases act
  · simp
  · simp [cap_active_mask_bit]

private theorem pte_flag_bit_zero (b : Bool) (c : BitVec 64) {i : Nat}
    (hc : c.getLsbD i = false) :
    (if b then c else 0#64).getLsbD i = false := by
  cases b <;> simp [hc]

/-! ## T7: 64-Bit Capability & PTE Bitfield Round-Trip & Non-Overlap -/

theorem cap_masks_disjoint :
    (CAP_MASK_RIGHTS &&& CAP_MASK_OBJID = 0#64) ∧
    (CAP_MASK_RIGHTS &&& CAP_MASK_EPOCH = 0#64) ∧
    (CAP_MASK_RIGHTS &&& CAP_MASK_ACTIVE = 0#64) ∧
    (CAP_MASK_OBJID  &&& CAP_MASK_EPOCH = 0#64) ∧
    (CAP_MASK_OBJID  &&& CAP_MASK_ACTIVE = 0#64) ∧
    (CAP_MASK_EPOCH  &&& CAP_MASK_ACTIVE = 0#64) := by
  decide

theorem cap_masks_cover_all_64_bits :
    (CAP_MASK_RIGHTS ||| CAP_MASK_OBJID ||| CAP_MASK_EPOCH ||| CAP_MASK_ACTIVE) =
      BitVec.allOnes 64 := by
  decide

theorem cap_rights_pack (oid : ObjId) (r : Rights) (ep : Epoch) (act : Bool) :
    cap_rights (cap_pack oid r ep act) = r := by
  apply BitVec.eq_of_getLsbD_eq
  intro i hi
  simp only [cap_rights, cap_pack, BitVec.getLsbD_setWidth, BitVec.getLsbD_or,
    BitVec.getLsbD_shiftLeft, cap_active_ite_bit, hi, decide_true, Bool.true_and]
  have hlt64 : i < 64 := by omega
  have hlt32 : i < 32 := by omega
  have hne63 : i ≠ 63 := by omega
  simp only [hlt64, hlt32, hne63, decide_true, decide_false, Bool.true_and,
    Bool.not_true, Bool.false_and, Bool.or_false, Bool.and_false]

theorem cap_obj_id_pack (oid : ObjId) (r : Rights) (ep : Epoch) (act : Bool) :
    cap_obj_id (cap_pack oid r ep act) = oid := by
  apply BitVec.eq_of_getLsbD_eq
  intro i hi
  simp only [cap_obj_id, cap_pack, BitVec.getLsbD_setWidth, BitVec.getLsbD_ushiftRight,
    BitVec.getLsbD_or, BitVec.getLsbD_shiftLeft, cap_active_ite_bit, hi, decide_true, Bool.true_and]
  have hlt64 : 8 + i < 64 := by omega
  have hge8 : ¬ (8 + i < 8) := by omega
  have hlt32 : 8 + i < 32 := by omega
  have hne63 : 8 + i ≠ 63 := by omega
  have hr : r.getLsbD (8 + i) = false := getLsbD_ge_false r (by omega)
  have hsub : 8 + i - 8 = i := by omega
  have hi64 : i < 64 := by omega
  simp only [hr, hlt64, hge8, hlt32, hne63, hsub, hi64, decide_true, decide_false,
    Bool.true_and, Bool.not_false, Bool.not_true, Bool.false_and, Bool.false_or,
    Bool.or_false, Bool.and_false]

theorem cap_epoch_pack (oid : ObjId) (r : Rights) (ep : Epoch) (act : Bool) :
    cap_epoch (cap_pack oid r ep act) = ep := by
  apply BitVec.eq_of_getLsbD_eq
  intro i hi
  simp only [cap_epoch, cap_pack, BitVec.getLsbD_setWidth, BitVec.getLsbD_ushiftRight,
    BitVec.getLsbD_or, BitVec.getLsbD_shiftLeft, cap_active_ite_bit, hi, decide_true, Bool.true_and]
  have hlt64 : 32 + i < 64 := by omega
  have hge8 : ¬ (32 + i < 8) := by omega
  have hge32 : ¬ (32 + i < 32) := by omega
  have hne63 : 32 + i ≠ 63 := by omega
  have hr : r.getLsbD (32 + i) = false := getLsbD_ge_false r (by omega)
  have hoid : oid.getLsbD (32 + i - 8) = false := getLsbD_ge_false oid (by omega)
  have hsub : 32 + i - 32 = i := by omega
  have hi64 : i < 64 := by omega
  have hsub8lt : 32 + i - 8 < 64 := by omega
  simp only [hr, hoid, hlt64, hge8, hge32, hne63, hsub, hi64, hsub8lt, decide_true, decide_false,
    Bool.true_and, Bool.not_false, Bool.false_or, Bool.or_false, Bool.and_false]

theorem cap_active_pack (oid : ObjId) (r : Rights) (ep : Epoch) (act : Bool) :
    cap_active (cap_pack oid r ep act) = act := by
  simp only [cap_active, cap_pack, BitVec.getLsbD_or, BitVec.getLsbD_setWidth,
    BitVec.getLsbD_shiftLeft, cap_active_ite_bit]
  have hr : r.getLsbD 63 = false := getLsbD_ge_false r (by omega)
  have hoid : oid.getLsbD (63 - 8) = false := getLsbD_ge_false oid (by omega)
  have hep : ep.getLsbD (63 - 32) = false := getLsbD_ge_false ep (by omega)
  simp only [hr, hoid, hep, decide_true, Bool.and_false, Bool.false_or, Bool.and_true]

theorem cap_pack_unpack_eq (w : CapWord) :
    cap_pack (cap_obj_id w) (cap_rights w) (cap_epoch w) (cap_active w) = w := by
  apply BitVec.eq_of_getLsbD_eq
  intro i hi
  simp only [cap_pack, BitVec.getLsbD_or, cap_active_ite_bit]
  simp only [cap_obj_id, cap_rights, cap_epoch, cap_active,
    BitVec.getLsbD_setWidth, BitVec.getLsbD_shiftLeft,
    BitVec.getLsbD_ushiftRight, hi, decide_true, Bool.true_and]
  by_cases h1 : i < 8
  · have h32 : i < 32 := by omega
    have hne63 : i ≠ 63 := by omega
    simp only [h1, h32, hne63, decide_true, decide_false, Bool.true_and, Bool.not_true,
      Bool.false_and, Bool.or_false, Bool.and_false]
  · by_cases h2 : i < 32
    · have hsub1 : i - 8 < 24 := by omega
      have hsub2 : i - 8 < 64 := by omega
      have hadd : 8 + (i - 8) = i := by omega
      have hne63 : i ≠ 63 := by omega
      simp only [h1, h2, hsub1, hsub2, hadd, hne63, decide_true, decide_false,
        Bool.true_and, Bool.not_false, Bool.not_true, Bool.false_and, Bool.false_or,
        Bool.or_false, Bool.and_false]
    · by_cases h3 : i < 63
      · have hsub1 : ¬ (i - 8 < 24) := by omega
        have hsub2 : i - 32 < 31 := by omega
        have hsub3 : i - 32 < 64 := by omega
        have hadd : 32 + (i - 32) = i := by omega
        have hne63 : i ≠ 63 := by omega
        simp only [h1, h2, hsub1, hsub2, hsub3, hadd, hne63, decide_true, decide_false,
          Bool.true_and, Bool.not_false, Bool.false_and, Bool.and_false, Bool.false_or, Bool.or_false]
      · have hi63 : i = 63 := by omega
        subst hi63
        simp only [show ¬ (63 < 8) by omega, show ¬ (63 < 32) by omega,
          show ¬ (63 - 8 < 24) by omega, show ¬ (63 - 32 < 31) by omega,
          decide_true, decide_false, Bool.false_and, Bool.and_false, Bool.false_or, Bool.and_true]

theorem cap_pack_injective {oid1 oid2 : ObjId} {r1 r2 : Rights} {ep1 ep2 : Epoch} {a1 a2 : Bool}
    (h : cap_pack oid1 r1 ep1 a1 = cap_pack oid2 r2 ep2 a2) :
    oid1 = oid2 ∧ r1 = r2 ∧ ep1 = ep2 ∧ a1 = a2 := by
  refine ⟨?_, ?_, ?_, ?_⟩
  · have := congrArg cap_obj_id h; rwa [cap_obj_id_pack, cap_obj_id_pack] at this
  · have := congrArg cap_rights h; rwa [cap_rights_pack, cap_rights_pack] at this
  · have := congrArg cap_epoch h; rwa [cap_epoch_pack, cap_epoch_pack] at this
  · have := congrArg cap_active h; rwa [cap_active_pack, cap_active_pack] at this

theorem pte_masks_disjoint :
    (PTE_BIT_PRESENT &&& PTE_BIT_WRITE = 0#64) ∧
    (PTE_BIT_PRESENT &&& PTE_BIT_USER  = 0#64) ∧
    (PTE_BIT_PRESENT &&& PTE_BIT_MOVED = 0#64) ∧
    (PTE_BIT_PRESENT &&& PTE_MASK_PHYS = 0#64) ∧
    (PTE_BIT_PRESENT &&& PTE_BIT_NX    = 0#64) ∧
    (PTE_BIT_WRITE   &&& PTE_BIT_USER  = 0#64) ∧
    (PTE_BIT_WRITE   &&& PTE_BIT_MOVED = 0#64) ∧
    (PTE_BIT_WRITE   &&& PTE_MASK_PHYS = 0#64) ∧
    (PTE_BIT_WRITE   &&& PTE_BIT_NX    = 0#64) ∧
    (PTE_BIT_USER    &&& PTE_BIT_MOVED = 0#64) ∧
    (PTE_BIT_USER    &&& PTE_MASK_PHYS = 0#64) ∧
    (PTE_BIT_USER    &&& PTE_BIT_NX    = 0#64) ∧
    (PTE_BIT_MOVED   &&& PTE_MASK_PHYS = 0#64) ∧
    (PTE_BIT_MOVED   &&& PTE_BIT_NX    = 0#64) ∧
    (PTE_MASK_PHYS   &&& PTE_BIT_NX    = 0#64) := by
  decide

theorem pte_pfn_pack (pfn : Pfn) (p w u m nx : Bool) :
    pte_pfn (pte_pack pfn p w u m nx) = pfn := by
  apply BitVec.eq_of_getLsbD_eq
  intro i hi
  simp only [pte_pfn, pte_pack, BitVec.getLsbD_setWidth, BitVec.getLsbD_ushiftRight,
    BitVec.getLsbD_or, BitVec.getLsbD_shiftLeft, hi, decide_true, Bool.true_and]
  have hlt64 : 12 + i < 64 := by omega
  have hge12 : ¬ (12 + i < 12) := by omega
  have hsub : 12 + i - 12 = i := by omega
  have hp : PTE_BIT_PRESENT.getLsbD (12 + i) = false := by
    rw [PTE_BIT_PRESENT, BitVec.getLsbD_ofNat]
    have := testBit_pow_ne 0 (12 + i) (by omega); simp [hlt64, this]
  have hw : PTE_BIT_WRITE.getLsbD (12 + i) = false := by
    rw [PTE_BIT_WRITE, BitVec.getLsbD_ofNat]
    have := testBit_pow_ne 1 (12 + i) (by omega); simp [hlt64, this]
  have hu : PTE_BIT_USER.getLsbD (12 + i) = false := by
    rw [PTE_BIT_USER, BitVec.getLsbD_ofNat]
    have := testBit_pow_ne 2 (12 + i) (by omega); simp [hlt64, this]
  have hm : PTE_BIT_MOVED.getLsbD (12 + i) = false := by
    rw [PTE_BIT_MOVED, BitVec.getLsbD_ofNat]
    have := testBit_pow_ne 9 (12 + i) (by omega); simp [hlt64, this]
  have hnx : PTE_BIT_NX.getLsbD (12 + i) = false := by
    rw [PTE_BIT_NX, BitVec.getLsbD_ofNat]
    have := testBit_pow_ne 63 (12 + i) (by omega)
    rw [show (0x8000000000000000 : Nat) = 2 ^ 63 by decide]
    simp [hlt64, this]
  rw [pte_flag_bit_zero p _ hp, pte_flag_bit_zero w _ hw, pte_flag_bit_zero u _ hu,
      pte_flag_bit_zero m _ hm, pte_flag_bit_zero nx _ hnx]
  simp only [hlt64, hge12, hsub, show i < 64 by omega, decide_true, decide_false,
    Bool.true_and, Bool.not_false, Bool.or_false]

theorem pte_phys_pack (pfn : Pfn) (p w u m nx : Bool) :
    pte_phys (pte_pack pfn p w u m nx) = (BitVec.setWidth 64 pfn) <<< 12 := by
  apply BitVec.eq_of_getLsbD_eq
  intro i hi
  simp only [pte_phys, pte_pack, BitVec.getLsbD_and, BitVec.getLsbD_or,
    BitVec.getLsbD_shiftLeft, BitVec.getLsbD_setWidth, hi, decide_true, Bool.true_and]
  by_cases h1 : i < 12
  · have hmask : PTE_MASK_PHYS.getLsbD i = false := by
      rw [PTE_MASK_PHYS, BitVec.getLsbD_ofNat]
      have hpow : (0x000FFFFFFFFFF000 : Nat) = 2 ^ 12 * (2 ^ 40 - 1) := by decide
      rw [hpow, Nat.testBit_two_pow_mul]
      simp only [hi, decide_true, Bool.true_and, show ¬ (12 ≤ i) by omega,
        decide_false, Bool.false_and]
    simp only [h1, hmask, decide_true, Bool.not_true, Bool.and_false, Bool.false_and]
  · by_cases h2 : i < 52
    · have hmask : PTE_MASK_PHYS.getLsbD i = true := by
        rw [PTE_MASK_PHYS, BitVec.getLsbD_ofNat]
        have hpow : (0x000FFFFFFFFFF000 : Nat) = 2 ^ 12 * (2 ^ 40 - 1) := by decide
        rw [hpow, Nat.testBit_two_pow_mul]
        simp only [hi, decide_true, Bool.true_and, Bool.and_eq_true, decide_eq_true_eq]
        refine ⟨by omega, ?_⟩
        rw [Nat.testBit_two_pow_sub_one]; simp; omega
      have hp : PTE_BIT_PRESENT.getLsbD i = false := by
        rw [PTE_BIT_PRESENT, BitVec.getLsbD_ofNat]
        have := testBit_pow_ne 0 i (by omega); simp [hi, this]
      have hw : PTE_BIT_WRITE.getLsbD i = false := by
        rw [PTE_BIT_WRITE, BitVec.getLsbD_ofNat]
        have := testBit_pow_ne 1 i (by omega); simp [hi, this]
      have hu : PTE_BIT_USER.getLsbD i = false := by
        rw [PTE_BIT_USER, BitVec.getLsbD_ofNat]
        have := testBit_pow_ne 2 i (by omega); simp [hi, this]
      have hm : PTE_BIT_MOVED.getLsbD i = false := by
        rw [PTE_BIT_MOVED, BitVec.getLsbD_ofNat]
        have := testBit_pow_ne 9 i (by omega); simp [hi, this]
      have hnx : PTE_BIT_NX.getLsbD i = false := by
        rw [PTE_BIT_NX, BitVec.getLsbD_ofNat]
        have := testBit_pow_ne 63 i (by omega)
        rw [show (0x8000000000000000 : Nat) = 2 ^ 63 by decide]
        simp [hi, this]
      rw [pte_flag_bit_zero p _ hp, pte_flag_bit_zero w _ hw, pte_flag_bit_zero u _ hu,
          pte_flag_bit_zero m _ hm, pte_flag_bit_zero nx _ hnx]
      simp only [hmask, Bool.or_false, Bool.and_true]
    · have hmask : PTE_MASK_PHYS.getLsbD i = false := by
        rw [PTE_MASK_PHYS, BitVec.getLsbD_ofNat]
        have hlti : (0x000FFFFFFFFFF000 : Nat) < 2 ^ i := by
          have hlt : (0x000FFFFFFFFFF000 : Nat) < 2 ^ 52 := by decide
          exact Nat.lt_of_lt_of_le hlt (Nat.pow_le_pow_right (by omega) (by omega))
        simp [hi, Nat.testBit_lt_two_pow hlti]
      have hpfn : pfn.getLsbD (i - 12) = false := getLsbD_ge_false pfn (by omega)
      simp only [hmask, hpfn, Bool.and_false]

theorem pte_present_pack (pfn : Pfn) (p w u m nx : Bool) :
    pte_present (pte_pack pfn p w u m nx) = p := by
  simp only [pte_present, pte_pack, BitVec.getLsbD_or, BitVec.getLsbD_shiftLeft]
  have hw : PTE_BIT_WRITE.getLsbD 0 = false := by decide
  have hu : PTE_BIT_USER.getLsbD 0 = false := by decide
  have hm : PTE_BIT_MOVED.getLsbD 0 = false := by decide
  have hnx : PTE_BIT_NX.getLsbD 0 = false := by decide
  have hp : PTE_BIT_PRESENT.getLsbD 0 = true := by decide
  rw [pte_flag_bit_zero w _ hw, pte_flag_bit_zero u _ hu,
      pte_flag_bit_zero m _ hm, pte_flag_bit_zero nx _ hnx]
  cases p <;> simp [hp]

theorem pte_writable_pack (pfn : Pfn) (p w u m nx : Bool) :
    pte_writable (pte_pack pfn p w u m nx) = w := by
  simp only [pte_writable, pte_pack, BitVec.getLsbD_or, BitVec.getLsbD_shiftLeft]
  have hp : PTE_BIT_PRESENT.getLsbD 1 = false := by decide
  have hu : PTE_BIT_USER.getLsbD 1 = false := by decide
  have hm : PTE_BIT_MOVED.getLsbD 1 = false := by decide
  have hnx : PTE_BIT_NX.getLsbD 1 = false := by decide
  have hw : PTE_BIT_WRITE.getLsbD 1 = true := by decide
  rw [pte_flag_bit_zero p _ hp, pte_flag_bit_zero u _ hu,
      pte_flag_bit_zero m _ hm, pte_flag_bit_zero nx _ hnx]
  cases w <;> simp [hw]

theorem pte_user_pack (pfn : Pfn) (p w u m nx : Bool) :
    pte_user (pte_pack pfn p w u m nx) = u := by
  simp only [pte_user, pte_pack, BitVec.getLsbD_or, BitVec.getLsbD_shiftLeft]
  have hp : PTE_BIT_PRESENT.getLsbD 2 = false := by decide
  have hw : PTE_BIT_WRITE.getLsbD 2 = false := by decide
  have hm : PTE_BIT_MOVED.getLsbD 2 = false := by decide
  have hnx : PTE_BIT_NX.getLsbD 2 = false := by decide
  have hu : PTE_BIT_USER.getLsbD 2 = true := by decide
  rw [pte_flag_bit_zero p _ hp, pte_flag_bit_zero w _ hw,
      pte_flag_bit_zero m _ hm, pte_flag_bit_zero nx _ hnx]
  cases u <;> simp [hu]

theorem pte_moved_pack (pfn : Pfn) (p w u m nx : Bool) :
    pte_moved (pte_pack pfn p w u m nx) = m := by
  simp only [pte_moved, pte_pack, BitVec.getLsbD_or, BitVec.getLsbD_shiftLeft]
  have hp : PTE_BIT_PRESENT.getLsbD 9 = false := by decide
  have hw : PTE_BIT_WRITE.getLsbD 9 = false := by decide
  have hu : PTE_BIT_USER.getLsbD 9 = false := by decide
  have hnx : PTE_BIT_NX.getLsbD 9 = false := by decide
  have hm : PTE_BIT_MOVED.getLsbD 9 = true := by decide
  rw [pte_flag_bit_zero p _ hp, pte_flag_bit_zero w _ hw,
      pte_flag_bit_zero u _ hu, pte_flag_bit_zero nx _ hnx]
  cases m <;> simp [hm]

theorem pte_nx_pack (pfn : Pfn) (p w u m nx : Bool) :
    pte_nx (pte_pack pfn p w u m nx) = nx := by
  simp only [pte_nx, pte_pack, BitVec.getLsbD_or, BitVec.getLsbD_shiftLeft, BitVec.getLsbD_setWidth]
  have hpfn : pfn.getLsbD (63 - 12) = false := getLsbD_ge_false pfn (by omega)
  have hp : PTE_BIT_PRESENT.getLsbD 63 = false := by decide
  have hw : PTE_BIT_WRITE.getLsbD 63 = false := by decide
  have hu : PTE_BIT_USER.getLsbD 63 = false := by decide
  have hm : PTE_BIT_MOVED.getLsbD 63 = false := by decide
  have hnx : PTE_BIT_NX.getLsbD 63 = true := by decide
  rw [hpfn, pte_flag_bit_zero p _ hp, pte_flag_bit_zero w _ hw,
      pte_flag_bit_zero u _ hu, pte_flag_bit_zero m _ hm]
  cases nx <;> simp [hnx]

private theorem pte_used_mask_bit (k : Fin 64) :
    PTE_USED_MASK.getLsbD k.val =
      (k.val == 0 || k.val == 1 || k.val == 2 || k.val == 9 || k.val == 63 ||
       (decide (12 ≤ k.val) && decide (k.val < 52))) := by
  revert k; decide

private theorem pte_bit_zero_outside (k : Fin 64) :
    (k.val ≠ 0 → PTE_BIT_PRESENT.getLsbD k.val = false) ∧
    (k.val ≠ 1 → PTE_BIT_WRITE.getLsbD k.val = false) ∧
    (k.val ≠ 2 → PTE_BIT_USER.getLsbD k.val = false) ∧
    (k.val ≠ 9 → PTE_BIT_MOVED.getLsbD k.val = false) ∧
    (k.val ≠ 63 → PTE_BIT_NX.getLsbD k.val = false) := by
  revert k; decide

theorem pte_pack_canonical (pfn : Pfn) (p w u m nx : Bool) :
    pte_canonical (pte_pack pfn p w u m nx) = true := by
  unfold pte_canonical
  rw [beq_iff_eq]
  apply BitVec.eq_of_getLsbD_eq
  intro i hi
  simp only [BitVec.getLsbD_and, BitVec.getLsbD_not, BitVec.getLsbD_zero, hi,
    decide_true, Bool.true_and]
  have hmask := pte_used_mask_bit ⟨i, hi⟩
  by_cases hused : PTE_USED_MASK.getLsbD i = true
  · simp [hused]
  · have husedF : PTE_USED_MASK.getLsbD i = false := Bool.eq_false_iff.mpr hused
    simp only [husedF] at hmask
    have h0 : i ≠ 0 := by intro h; subst h; simp at hmask
    have h1 : i ≠ 1 := by intro h; subst h; simp at hmask
    have h2 : i ≠ 2 := by intro h; subst h; simp at hmask
    have h9 : i ≠ 9 := by intro h; subst h; simp at hmask
    have h63 : i ≠ 63 := by intro h; subst h; simp at hmask
    have hp : ¬(12 ≤ i ∧ i < 52) := by
      intro ⟨h12, h52⟩
      simp [h12, h52] at hmask
    have hbits := pte_bit_zero_outside ⟨i, hi⟩
    simp only [pte_pack, BitVec.getLsbD_or, BitVec.getLsbD_shiftLeft, BitVec.getLsbD_setWidth]
    rw [pte_flag_bit_zero p _ (hbits.1 h0),
        pte_flag_bit_zero w _ (hbits.2.1 h1),
        pte_flag_bit_zero u _ (hbits.2.2.1 h2),
        pte_flag_bit_zero m _ (hbits.2.2.2.1 h9),
        pte_flag_bit_zero nx _ (hbits.2.2.2.2 h63)]
    by_cases h12 : i < 12
    · simp [h12]
    · have hge40 : 40 ≤ i - 12 := by omega
      have hpfn : pfn.getLsbD (i - 12) = false := getLsbD_ge_false pfn hge40
      simp [h12, hpfn]

theorem pte_pack_no_hugepage_ps (pfn : Pfn) (p w u m nx : Bool) :
    (pte_pack pfn p w u m nx).getLsbD 7 = false := by
  have hcan := pte_pack_canonical pfn p w u m nx
  unfold pte_canonical at hcan
  rw [beq_iff_eq] at hcan
  have h7 := congrArg (fun x : BitVec 64 => x.getLsbD 7) hcan
  have hm7 : (~~~PTE_USED_MASK).getLsbD 7 = true := by decide
  simp only [BitVec.getLsbD_and, BitVec.getLsbD_zero, hm7, Bool.and_true] at h7
  exact h7

theorem pte_pack_unpack_eq {w : PteWord} (hcan : pte_canonical w = true) :
    pte_pack (pte_pfn w) (pte_present w) (pte_writable w) (pte_user w) (pte_moved w) (pte_nx w) = w := by
  unfold pte_canonical at hcan
  rw [beq_iff_eq] at hcan
  apply BitVec.eq_of_getLsbD_eq
  intro i hi
  by_cases h0 : i = 0
  · subst h0; exact pte_present_pack _ _ _ _ _ _
  by_cases h1 : i = 1
  · subst h1; exact pte_writable_pack _ _ _ _ _ _
  by_cases h2 : i = 2
  · subst h2; exact pte_user_pack _ _ _ _ _ _
  by_cases h9 : i = 9
  · subst h9; exact pte_moved_pack _ _ _ _ _ _
  by_cases h63 : i = 63
  · subst h63; exact pte_nx_pack _ _ _ _ _ _
  by_cases hp : 12 ≤ i ∧ i < 52
  · have hpfn := congrArg (fun x : Pfn => x.getLsbD (i - 12))
      (pte_pfn_pack (pte_pfn w) (pte_present w) (pte_writable w) (pte_user w) (pte_moved w) (pte_nx w))
    simp only [pte_pfn, BitVec.getLsbD_setWidth, BitVec.getLsbD_ushiftRight] at hpfn
    have hlt40 : i - 12 < 40 := by omega
    have hsum : 12 + (i - 12) = i := by omega
    simp only [hlt40, decide_true, Bool.true_and, hsum] at hpfn
    exact hpfn
  · have hlhs := congrArg (fun x : PteWord => x.getLsbD i)
      (beq_iff_eq.mp (pte_pack_canonical (pte_pfn w) (pte_present w) (pte_writable w) (pte_user w) (pte_moved w) (pte_nx w)))
    have hrhs := congrArg (fun x : PteWord => x.getLsbD i) hcan
    have hmask := pte_used_mask_bit ⟨i, hi⟩
    have husedF : PTE_USED_MASK.getLsbD i = false := by
      rw [hmask]
      have h0b : (i == 0) = false := beq_false_of_ne h0
      have h1b : (i == 1) = false := beq_false_of_ne h1
      have h2b : (i == 2) = false := beq_false_of_ne h2
      have h9b : (i == 9) = false := beq_false_of_ne h9
      have h63b : (i == 63) = false := beq_false_of_ne h63
      have hpb : (decide (12 ≤ i) && decide (i < 52)) = false := by
        by_cases h12 : 12 ≤ i
        · have h52 : ¬(i < 52) := fun h => hp ⟨h12, h⟩
          simp [h12, h52]
        · simp [h12]
      simp [h0b, h1b, h2b, h9b, h63b, hpb]
    simp only [BitVec.getLsbD_and, BitVec.getLsbD_not, BitVec.getLsbD_zero,
      hi, decide_true, husedF, Bool.not_false, Bool.and_true] at hlhs hrhs
    rw [hlhs, hrhs]

theorem pte_pack_wx_enforces_wx {pfn : Pfn} {p w u m nx : Bool} {pte : PteWord}
    (h : pte_pack_wx pfn p w u m nx = some pte) :
    pte_wx_safe pte = true := by
  unfold pte_pack_wx at h
  split at h
  · cases h
  · injection h with heq
    subst heq
    rename_i hcond
    simp only [pte_wx_safe, pte_writable_pack, pte_nx_pack]
    cases w <;> cases nx <;> simp_all

theorem pte_pack_wx_canonical {pfn : Pfn} {p w u m nx : Bool} {pte : PteWord}
    (h : pte_pack_wx pfn p w u m nx = some pte) :
    pte_canonical pte = true := by
  unfold pte_pack_wx at h
  split at h
  · cases h
  · injection h with heq
    subst heq
    exact pte_pack_canonical pfn p w u m nx

theorem pte_pack_wx_enforces_tombstone {pfn : Pfn} {p w u m nx : Bool} {pte : PteWord}
    (h : pte_pack_wx pfn p w u m nx = some pte) :
    pte_tombstone_safe pte = true := by
  unfold pte_pack_wx at h
  split at h
  · cases h
  · injection h with heq
    subst heq
    rename_i hcond
    simp only [pte_tombstone_safe, pte_moved_pack, pte_present_pack]
    cases m <;> cases p <;> simp_all

theorem pte_pack_wx_rejects_rwx (pfn : Pfn) (p u m : Bool) :
    pte_pack_wx pfn p true u m false = none := by
  simp [pte_pack_wx]

theorem pte_pack_wx_rejects_present_moved (pfn : Pfn) (w u nx : Bool) :
    pte_pack_wx pfn true w u true nx = none := by
  simp [pte_pack_wx]

theorem pte_mk_moved_properties (pfn : Pfn) :
    pte_moved (pte_mk_moved pfn) = true ∧
    pte_present (pte_mk_moved pfn) = false ∧
    pte_writable (pte_mk_moved pfn) = false ∧
    pte_nx (pte_mk_moved pfn) = true ∧
    pte_wx_safe (pte_mk_moved pfn) = true ∧
    pte_tombstone_safe (pte_mk_moved pfn) = true ∧
    pte_canonical (pte_mk_moved pfn) = true ∧
    pte_pfn (pte_mk_moved pfn) = pfn := by
  simp [pte_mk_moved, pte_moved_pack, pte_present_pack, pte_writable_pack, pte_nx_pack,
        pte_wx_safe, pte_tombstone_safe, pte_pack_canonical, pte_pfn_pack]

theorem pte_check_hw_ro_allows_read (pfn : Pfn) (u : Bool) :
    let pte := pte_pack pfn true false u false true
    pte_check_hw pte false false = true ∧
    pte_check_hw pte true false = false ∧
    pte_check_hw pte false true = false := by
  simp [pte_check_hw, pte_present_pack, pte_writable_pack, pte_nx_pack]

theorem pte_check_hw_rx_allows_read_and_exec (pfn : Pfn) (u : Bool) :
    let pte := pte_pack pfn true false u false false
    pte_check_hw pte false false = true ∧
    pte_check_hw pte false true = true ∧
    pte_check_hw pte true false = false := by
  simp [pte_check_hw, pte_present_pack, pte_writable_pack, pte_nx_pack]

theorem pte_check_hw_rw_allows_read_and_write (pfn : Pfn) (u : Bool) :
    let pte := pte_pack pfn true true u false true
    pte_check_hw pte false false = true ∧
    pte_check_hw pte true false = true ∧
    pte_check_hw pte false true = false := by
  simp [pte_check_hw, pte_present_pack, pte_writable_pack, pte_nx_pack]

theorem pte_wx_denies_rwx_check {pte : PteWord} (hwx : pte_wx_safe pte = true) :
    pte_check_hw pte true true = false := by
  unfold pte_wx_safe at hwx
  unfold pte_check_hw
  cases hpr : pte_present pte <;> cases hwr : pte_writable pte <;> cases hnx : pte_nx pte <;> simp_all

theorem pte_mk_moved_denies_all_hw_checks (pfn : Pfn) (want_write want_exec : Bool) :
    pte_check_hw (pte_mk_moved pfn) want_write want_exec = false := by
  simp [pte_check_hw, pte_mk_moved_properties]

theorem pte_entry_word_canonical (pfn : Pfn) (u : Bool) (e : PteEntry) :
    pte_canonical (pteEntryToWord pfn u e) = true := by
  cases e <;> simp [pteEntryToWord, pte_mk_moved, pte_pack_canonical]

theorem pte_entry_word_moved (pfn : Pfn) (u : Bool) :
    pte_moved (pteEntryToWord pfn u .moved) = true ∧
    pte_present (pteEntryToWord pfn u .moved) = false := by
  simp [pteEntryToWord, pte_mk_moved_properties]

theorem pte_entry_word_wx (pfn : Pfn) (u w x : Bool) (hwx : !(w && x) = true) :
    pte_wx_safe (pteEntryToWord pfn u (.mapped w x)) = true := by
  simp only [pteEntryToWord, pte_wx_safe, pte_writable_pack, pte_nx_pack]
  cases w <;> cases x <;> simp_all

/-! ## Rights Bitmask Subset Algebra -/

theorem rights_and_subset (r m : Rights) :
    ((r &&& m) &&& ~~~r) = 0#8 := by
  apply BitVec.eq_of_getLsbD_eq
  intro i hi
  simp only [BitVec.getLsbD_and, BitVec.getLsbD_not, BitVec.getLsbD_zero, hi,
    decide_true, Bool.true_and]
  cases r.getLsbD i <;> simp

theorem rights_subset_refl (r : Rights) :
    (r &&& ~~~r) = 0#8 := by
  apply BitVec.eq_of_getLsbD_eq
  intro i hi
  simp only [BitVec.getLsbD_and, BitVec.getLsbD_not, BitVec.getLsbD_zero, hi,
    decide_true, Bool.true_and]
  cases r.getLsbD i <;> simp

theorem rights_subset_trans {a b c : Rights}
    (hab : (a &&& ~~~b) = 0#8) (hbc : (b &&& ~~~c) = 0#8) :
    (a &&& ~~~c) = 0#8 := by
  apply BitVec.eq_of_getLsbD_eq
  intro i hi
  have h1 := congrArg (fun x : BitVec 8 => x.getLsbD i) hab
  have h2 := congrArg (fun x : BitVec 8 => x.getLsbD i) hbc
  simp only [BitVec.getLsbD_and, BitVec.getLsbD_not, BitVec.getLsbD_zero, hi,
    decide_true, Bool.true_and] at h1 h2 ⊢
  cases ha : a.getLsbD i <;> cases hb : b.getLsbD i <;> cases hc : c.getLsbD i <;> simp_all

theorem rights_req_mono {r1 r2 req : Rights}
    (hsub : (r1 &&& ~~~r2) = 0#8) (hreq : (r1 &&& req) = req) :
    (r2 &&& req) = req := by
  apply BitVec.eq_of_getLsbD_eq
  intro i hi
  have h1 := congrArg (fun x : BitVec 8 => x.getLsbD i) hsub
  have h2 := congrArg (fun x : BitVec 8 => x.getLsbD i) hreq
  simp only [BitVec.getLsbD_and, BitVec.getLsbD_not, BitVec.getLsbD_zero, hi,
    decide_true, Bool.true_and] at h1 h2 ⊢
  cases hr1 : r1.getLsbD i <;> cases hr2 : r2.getLsbD i <;> cases hq : req.getLsbD i <;> simp_all

theorem rights_and_zero (r : Rights) :
    (r &&& 0#8) = 0#8 := by
  apply BitVec.eq_of_getLsbD_eq
  intro i hi
  simp

/-! ## T1: Monotonic Authority Attenuation -/

theorem cap_check_zero_false (objs : ObjTable) (req : Rights) :
    cap_check objs 0#64 req = false := by
  simp [cap_check, cap_active]

theorem cap_check_weaken_zero {objs : ObjTable} {w : CapWord} {req : Rights}
    (h : cap_check objs w req = true) :
    cap_check objs w 0#8 = true := by
  unfold cap_check at h ⊢
  simp only [Bool.and_eq_true, bne_iff_ne, ne_eq, beq_iff_eq] at h ⊢
  exact ⟨h.1, rights_and_zero (cap_rights w)⟩

theorem cap_check_weaken_req {objs : ObjTable} {w : CapWord} {req req' : Rights}
    (h : cap_check objs w req = true) (hsub : (req' &&& ~~~req) = 0#8) :
    cap_check objs w req' = true := by
  unfold cap_check at h ⊢
  simp only [Bool.and_eq_true, bne_iff_ne, ne_eq, beq_iff_eq] at h ⊢
  refine ⟨h.1, ?_⟩
  apply BitVec.eq_of_getLsbD_eq
  intro i hi
  have h1 := congrArg (fun x : BitVec 8 => x.getLsbD i) h.2
  have h2 := congrArg (fun x : BitVec 8 => x.getLsbD i) hsub
  simp only [BitVec.getLsbD_and, BitVec.getLsbD_not, BitVec.getLsbD_zero, hi,
    decide_true, Bool.true_and] at h1 h2 ⊢
  cases hw : (cap_rights w).getLsbD i <;> cases hq : req.getLsbD i <;> cases hq' : req'.getLsbD i <;> simp_all

theorem cap_derive_some_iff (objs : ObjTable) (parent : CapWord) (mask : Rights) :
    (∃ child, cap_derive objs parent mask = some child) ↔
    cap_check objs parent RIGHT_G = true := by
  unfold cap_derive
  constructor
  · intro ⟨child, hc⟩
    split at hc
    · assumption
    · cases hc
  · intro h
    simp [h]

theorem cap_derive_monotonic {objs : ObjTable} {parent child : CapWord} {mask : Rights}
    (h : cap_derive objs parent mask = some child) :
    ((cap_rights child &&& ~~~cap_rights parent) = 0#8) ∧
    (cap_obj_id child = cap_obj_id parent) ∧
    (cap_epoch child = cap_epoch parent) ∧
    (cap_active child = true) ∧
    (cap_rights child = (cap_rights parent &&& mask)) := by
  unfold cap_derive at h
  split at h
  · injection h with hc
    subst hc
    refine ⟨?_, cap_obj_id_pack _ _ _ _, cap_epoch_pack _ _ _ _, cap_active_pack _ _ _ _,
            cap_rights_pack _ _ _ _⟩
    rw [cap_rights_pack]
    exact rights_and_subset (cap_rights parent) mask
  · cases h

theorem cap_derive_preserves_validity {objs : ObjTable} {parent child : CapWord} {mask : Rights}
    (h : cap_derive objs parent mask = some child) :
    cap_check objs child 0#8 = true := by
  unfold cap_derive at h
  split at h
  · rename_i hchk
    injection h with hc
    subst hc
    unfold cap_check at hchk ⊢
    simp only [cap_obj_id_pack, cap_rights_pack, cap_epoch_pack, cap_active_pack,
      Bool.and_eq_true, bne_iff_ne, ne_eq, beq_iff_eq] at hchk ⊢
    exact ⟨⟨⟨⟨trivial, hchk.1.1.1.2⟩, hchk.1.1.2⟩, hchk.1.2⟩, rights_and_zero _⟩
  · cases h

theorem cap_derive_check_iff {objs : ObjTable} {parent child : CapWord} {mask req : Rights}
    (h : cap_derive objs parent mask = some child) :
    cap_check objs child req = true ↔ ((cap_rights parent &&& mask) &&& req) = req := by
  have hvalid := cap_derive_preserves_validity h
  have hmono := cap_derive_monotonic h
  unfold cap_check at hvalid ⊢
  simp only [Bool.and_eq_true, bne_iff_ne, ne_eq, beq_iff_eq] at hvalid ⊢
  rw [hmono.2.2.2.2]
  constructor
  · intro hc; exact hc.2
  · intro hr; exact ⟨hvalid.1, hr⟩

theorem cap_derive_check_implies_parent {objs : ObjTable} {parent child : CapWord} {mask req : Rights}
    (h : cap_derive objs parent mask = some child)
    (hchild : cap_check objs child req = true) :
    cap_check objs parent req = true := by
  unfold cap_derive at h
  split at h
  · rename_i hpar
    injection h with hc
    subst hc
    unfold cap_check at hpar hchild ⊢
    simp only [cap_obj_id_pack, cap_rights_pack, cap_epoch_pack, cap_active_pack,
      Bool.and_eq_true, bne_iff_ne, ne_eq, beq_iff_eq] at hpar hchild ⊢
    exact ⟨hpar.1, rights_req_mono (rights_and_subset (cap_rights parent) mask) hchild.2⟩
  · cases h

/-- Reflexive-transitive capability derivation relation under an object table. -/
inductive DerivedFrom (objs : ObjTable) : CapWord → CapWord → Prop where
  | refl (w : CapWord) : DerivedFrom objs w w
  | step {root mid child : CapWord} {mask : Rights}
      (hprev : DerivedFrom objs root mid)
      (hder : cap_derive objs mid mask = some child) :
      DerivedFrom objs root child

theorem derived_chain_monotonic {objs : ObjTable} {root desc : CapWord}
    (h : DerivedFrom objs root desc) :
    (cap_obj_id desc = cap_obj_id root) ∧
    (cap_epoch desc = cap_epoch root) ∧
    ((cap_rights desc &&& ~~~cap_rights root) = 0#8) := by
  induction h with
  | refl =>
    exact ⟨rfl, rfl, rights_subset_refl (cap_rights root)⟩
  | step _ hder ih =>
    have hm := cap_derive_monotonic hder
    refine ⟨hm.2.1.trans ih.1, hm.2.2.1.trans ih.2.1, rights_subset_trans hm.1 ih.2.2⟩

/-! ## T2: O(1) Epoch Revocation Soundness & Single-Slot Revocation -/

theorem cap_revoke_epoch_monotonic_no_aba (objs : ObjTable) (oid : ObjId) :
    (cap_revoke_epoch objs oid oid).retired = true ∨
    ((cap_revoke_epoch objs oid oid).obj_epoch.toNat = (objs oid).obj_epoch.toNat + 1 ∧
     (cap_revoke_epoch objs oid oid).obj_epoch ≠ (objs oid).obj_epoch) := by
  unfold cap_revoke_epoch
  simp only [beq_self_eq_true, ↓reduceIte]
  by_cases hret : (objs oid).retired = true
  · left; simp [hret]
  · by_cases hmax : (objs oid).obj_epoch == maxEpoch
    · left; simp [hmax]
    · right
      have hretF : (objs oid).retired = false := Bool.eq_false_iff.mpr hret
      have hneMax : (objs oid).obj_epoch ≠ maxEpoch := by
        intro heq; apply hmax; simp [heq]
      have hlt : (objs oid).obj_epoch.toNat < 2 ^ 31 - 1 := by
        have hlt2 := (objs oid).obj_epoch.isLt
        have hneNat : (objs oid).obj_epoch.toNat ≠ 2 ^ 31 - 1 := by
          intro heq
          apply hneMax
          rw [BitVec.toNat_eq, maxEpoch, BitVec.toNat_allOnes]
          exact heq
        omega
      simp only [hretF, hmax, Bool.false_or, Bool.false_eq_true, ↓reduceIte]
      have hadd : ((objs oid).obj_epoch + 1#31).toNat = (objs oid).obj_epoch.toNat + 1 := by
        rw [BitVec.toNat_add]
        have h1 : (1#31 : BitVec 31).toNat = 1 := by decide
        rw [h1]
        exact Nat.mod_eq_of_lt (by omega)
      refine ⟨hadd, ?_⟩
      intro heq
      have := congrArg BitVec.toNat heq
      omega

theorem cap_revoke_epoch_invalidates_all {objs : ObjTable} {oid : ObjId} {w : CapWord}
    {req : Rights}
    (htgt : cap_obj_id w = oid)
    (hwas : cap_check objs w 0#8 = true) :
    cap_check (cap_revoke_epoch objs oid) w req = false := by
  unfold cap_check at hwas ⊢
  simp only [htgt, Bool.and_eq_true, bne_iff_ne, ne_eq, beq_iff_eq] at hwas
  have hmono := cap_revoke_epoch_monotonic_no_aba objs oid
  rw [htgt]
  rcases hmono with hret | ⟨_, hne⟩
  · simp [hret]
  · have hneq : (cap_epoch w == (cap_revoke_epoch objs oid oid).obj_epoch) = false := by
      rw [beq_eq_false_iff_ne]
      rw [hwas.1.2]
      exact fun heq => hne heq.symm
    simp [hneq]

theorem cap_revoke_epoch_invalidates_descendants {objs : ObjTable} {root desc : CapWord}
    {req : Rights}
    (hwas : cap_check objs root 0#8 = true)
    (hder : DerivedFrom objs root desc) :
    cap_check (cap_revoke_epoch objs (cap_obj_id root)) root req = false ∧
    cap_check (cap_revoke_epoch objs (cap_obj_id root)) desc req = false := by
  have hroot := cap_revoke_epoch_invalidates_all rfl hwas (req := req)
  refine ⟨hroot, ?_⟩
  have hchain := derived_chain_monotonic hder
  unfold cap_check at hwas ⊢
  simp only [Bool.and_eq_true, bne_iff_ne, ne_eq, beq_iff_eq] at hwas
  rw [hchain.1, hchain.2.1]
  have hmono := cap_revoke_epoch_monotonic_no_aba objs (cap_obj_id root)
  rcases hmono with hret | ⟨_, hne⟩
  · simp [hret]
  · have hneq : (cap_epoch root == (cap_revoke_epoch objs (cap_obj_id root) (cap_obj_id root)).obj_epoch) = false := by
      rw [beq_eq_false_iff_ne, hwas.1.2]
      exact fun heq => hne heq.symm
    simp [hneq]

theorem cap_revoke_epoch_preserves_other_objects {objs : ObjTable} {oid : ObjId} {w : CapWord}
    {req : Rights}
    (hne : cap_obj_id w ≠ oid) :
    cap_check (cap_revoke_epoch objs oid) w req = cap_check objs w req := by
  unfold cap_check cap_revoke_epoch
  have hbeq : (cap_obj_id w == oid) = false := beq_false_of_ne hne
  simp [hbeq]

theorem cap_revoke_epoch_retired_absorbing {objs : ObjTable} {oid : ObjId}
    (hret : (objs oid).retired = true) :
    (cap_revoke_epoch objs oid oid).retired = true := by
  simp [cap_revoke_epoch, hret]

theorem cap_revoke_slot_invalidates (objs : ObjTable) (w : CapWord) (req : Rights) :
    cap_check objs (cap_revoke_slot w) req = false := by
  unfold cap_check cap_revoke_slot cap_active
  rw [BitVec.getLsbD_and, BitVec.getLsbD_not, cap_active_mask_bit]
  simp

theorem cap_revoke_slot_preserves_fields (w : CapWord) :
    cap_obj_id (cap_revoke_slot w) = cap_obj_id w ∧
    cap_rights (cap_revoke_slot w) = cap_rights w ∧
    cap_epoch  (cap_revoke_slot w) = cap_epoch w ∧
    cap_active (cap_revoke_slot w) = false := by
  refine ⟨?_, ?_, ?_, ?_⟩
  · apply BitVec.eq_of_getLsbD_eq
    intro i hi
    simp only [cap_obj_id, cap_revoke_slot, BitVec.getLsbD_setWidth, BitVec.getLsbD_ushiftRight,
      BitVec.getLsbD_and, BitVec.getLsbD_not, cap_active_mask_bit, hi, decide_true, Bool.true_and]
    have hlt64 : 8 + i < 64 := by omega
    have hne63 : 8 + i ≠ 63 := by omega
    simp only [hlt64, hne63, decide_true, decide_false, Bool.not_false, Bool.and_true]
  · apply BitVec.eq_of_getLsbD_eq
    intro i hi
    simp only [cap_rights, cap_revoke_slot, BitVec.getLsbD_setWidth,
      BitVec.getLsbD_and, BitVec.getLsbD_not, cap_active_mask_bit, hi, decide_true, Bool.true_and]
    have hlt64 : i < 64 := by omega
    have hne63 : i ≠ 63 := by omega
    simp only [hlt64, hne63, decide_true, decide_false, Bool.not_false, Bool.and_true]
  · apply BitVec.eq_of_getLsbD_eq
    intro i hi
    simp only [cap_epoch, cap_revoke_slot, BitVec.getLsbD_setWidth, BitVec.getLsbD_ushiftRight,
      BitVec.getLsbD_and, BitVec.getLsbD_not, cap_active_mask_bit, hi, decide_true, Bool.true_and]
    have hlt64 : 32 + i < 64 := by omega
    have hne63 : 32 + i ≠ 63 := by omega
    simp only [hlt64, hne63, decide_true, decide_false, Bool.not_false, Bool.and_true]
  · unfold cap_active cap_revoke_slot
    rw [BitVec.getLsbD_and, BitVec.getLsbD_not, cap_active_mask_bit]
    simp

/-- Concrete non-vacuity witness matching `tests/alien_s_os_selftest.aln` step 6:
    minting object 1 with rights 39 (`R|W|X|G`), deriving child with mask 3 (`R|W`),
    verifying child passes 3 and rejects 4 (`X`), then revoking object 1 in O(1)
    invalidates both root and child while preserving an unrelated object 2. -/
theorem cap_e2e_witness :
    let objs0 : ObjTable := fun k =>
      if k == 1#24 then
        { obj_epoch := 1#31, retired := false, creator := 10, creator_rights := 39#8, kind := .generic }
      else if k == 2#24 then
        { obj_epoch := 1#31, retired := false, creator := 10, creator_rights := 3#8, kind := .generic }
      else emptyObjRecord
    let root1 := cap_pack 1#24 39#8 1#31 true
    let root2 := cap_pack 2#24 3#8 1#31 true
    let objs1 := cap_revoke_epoch objs0 1#24
    ∃ child1,
      cap_derive objs0 root1 3#8 = some child1 ∧
      cap_check objs0 child1 3#8 = true ∧
      cap_check objs0 child1 4#8 = false ∧
      cap_check objs1 root1 1#8 = false ∧
      cap_check objs1 child1 1#8 = false ∧
      cap_check objs1 root2 1#8 = true :=
  ⟨cap_pack 1#24 3#8 1#31 true, by decide, by decide, by decide, by decide, by decide, by decide⟩

/-- Concrete epoch-saturation non-vacuity witness: revoking an object at `maxEpoch`
    (`2^31 - 1`) transitions `retired` from `false` to `true` (fail-closed) without wrapping
    `obj_epoch` back to `0` or `1`, permanently rejecting any capability on that `ObjId`.
    Combined with `createObj`/`spawnDomain` freshness (`obj_epoch = 0 ∧ retired = false`,
    proved in `KernelInvariants.retired_oid_never_reallocated`), retired `ObjId`s never suffer ABA. -/
theorem cap_epoch_saturation_witness :
    let objs0 : ObjTable := fun k =>
      if k == 7#24 then
        { obj_epoch := maxEpoch, retired := false, creator := 1, creator_rights := RIGHT_K, kind := .generic }
      else emptyObjRecord
    let capMax := cap_pack 7#24 RIGHT_K maxEpoch true
    let objs1 := cap_revoke_epoch objs0 7#24
    let objs2 := cap_revoke_epoch objs1 7#24
    cap_check objs0 capMax RIGHT_K = true ∧
    (objs1 7#24).retired = true ∧
    (objs1 7#24).obj_epoch = maxEpoch ∧
    cap_check objs1 capMax 0#8 = false ∧
    (objs2 7#24).retired = true ∧
    cap_check objs2 capMax 0#8 = false :=
  ⟨by decide, by decide, by decide, by decide, by decide, by decide⟩

end AlienOS

namespace AlienOS

/- Reference SDK slot epoch saturation only. These theorems use the closed
   `RefSlotStep` projection, not `OSStep`, packed object epochs, or binary refinement. -/

/-- Below the exact SDK ceiling, the successor is exact, with no bit-vector wrapping. -/
theorem ref_slot_epoch_next_below {epoch : Nat} (h : epoch < refSlotEpochMax) :
    refSlotEpochNext epoch = some (epoch + 1) := by
  simp [refSlotEpochNext, h]

/-- At or above the ceiling the counter helper fails, matching `os-ctr-next`'s -1 sentinel. -/
theorem ref_slot_epoch_next_exhausted {epoch : Nat} (h : refSlotEpochMax ≤ epoch) :
    refSlotEpochNext epoch = none := by
  simp [refSlotEpochNext, Nat.not_lt.mpr h]

/-- Revocation below the ceiling increments once, clears active, and retains the retirement bit. -/
theorem ref_slot_deactivate_below (c : RefSlot) (h : c.epoch < refSlotEpochMax) :
    refSlotDeactivate c = { c with epoch := c.epoch + 1, active := false } := by
  simp [refSlotDeactivate, ref_slot_epoch_next_below h]

/-- At the exact ceiling revocation retires without changing the saturated epoch. -/
theorem ref_slot_deactivate_at_ceiling (c : RefSlot) (h : c.epoch = refSlotEpochMax) :
    refSlotDeactivate c = { c with active := false, retired := true } := by
  simp [refSlotDeactivate, refSlotEpochNext, h]

/-- The penultimate epoch reaches the ceiling without premature retirement. -/
theorem ref_slot_penultimate_boundary (oneshot : Bool) :
    refSlotDeactivate { epoch := refSlotEpochMax - 1, active := true, retired := false, oneshot := oneshot } =
      { epoch := refSlotEpochMax, active := false, retired := false, oneshot := oneshot } := by
  simp [refSlotDeactivate, refSlotEpochNext, refSlotEpochMax]

/-- A retired record rejects ordinary tokens regardless of its other fields. -/
theorem ref_slot_retired_rejects_live (c : RefSlot) (h : c.retired = true) :
    refSlotLive c = false := by
  simp [refSlotLive, h]

/-- Even an exactly matching reservation epoch cannot reactivate a retired one-shot slot. -/
theorem ref_slot_retired_rejects_reservation (c : RefSlot) (h : c.retired = true)
    (savedEpoch : Nat) : refSlotCommitAllowed c savedEpoch = false := by
  simp [refSlotCommitAllowed, h]

/-- Successful one-shot scope checking requires a successor, so consumption cannot retire. -/
theorem ref_slot_successful_oneshot_below (c : RefSlot) (hone : c.oneshot = true)
    (huse : refSlotUseAllowed c = true) : c.epoch < refSlotEpochMax := by
  by_cases h : c.epoch < refSlotEpochMax
  · exact h
  · simp [refSlotUseAllowed, hone, refSlotEpochNext, h] at huse

/-- The ceiling rejects one-shot use even when the slot is live and not yet retired. -/
theorem ref_slot_ceiling_oneshot_rejected (c : RefSlot) (hone : c.oneshot = true)
    (hmax : c.epoch = refSlotEpochMax) : refSlotUseAllowed c = false := by
  simp [refSlotUseAllowed, hone, refSlotEpochNext, hmax]

/-- Exact bounded behavior of the deactivation helper, including permanent saturation. -/
theorem ref_slot_deactivate_preserves_bound (c : RefSlot) (h : c.epoch ≤ refSlotEpochMax) :
    (refSlotDeactivate c).epoch ≤ refSlotEpochMax := by
  by_cases hlt : c.epoch < refSlotEpochMax
  · rw [ref_slot_deactivate_below c hlt]
    simp only
    omega
  · have heq : c.epoch = refSlotEpochMax := by omega
    rw [ref_slot_deactivate_at_ceiling c heq]
    exact h

/-- Revoking an issued slot at the ceiling establishes permanent retirement's initial condition. -/
theorem ref_slot_revoke_establishes_retirement (s : RefSlotState) (id : Nat) (c : RefSlot)
    (found : s.slots id = some c) (hissued : id < s.nextCap)
    (hmax : c.epoch = refSlotEpochMax) :
    RefSlotStep s (.revoke id) (refSlotPut s id (some (refSlotDeactivate c))) ∧
      RefSlotRetiredAt (refSlotPut s id (some (refSlotDeactivate c))) id := by
  refine ⟨RefSlotStep.revoke found, ?_⟩
  refine ⟨hissued, ?_⟩
  intro d hd
  simp only [refSlotPut, ite_eq_left] at hd
  cases hd
  rw [ref_slot_deactivate_at_ceiling c hmax]
  exact ⟨hmax, rfl, rfl⟩

/-- Every succeeding operation preserves an issued retired id, including eviction and fresh mint. -/
theorem ref_slot_retirement_step {s t : RefSlotState} {event : RefSlotEvent} {id : Nat}
    (hret : RefSlotRetiredAt s id) (hop : RefSlotStep s event t) : RefSlotRetiredAt t id := by
  rcases hret with ⟨hissued, hrecord⟩
  cases hop with
  | revoke found =>
    rename_i k c
    refine ⟨hissued, ?_⟩
    intro d hd
    by_cases hk : id = k
    · subst k
      have hc := hrecord c found
      simp only [refSlotPut, ite_eq_left] at hd
      cases hd
      rw [ref_slot_deactivate_at_ceiling c hc.1]
      exact ⟨hc.1, rfl, rfl⟩
    · exact hrecord d (by simpa [refSlotPut, hk] using hd)
  | use found allowed =>
    rename_i k c
    by_cases hone : c.oneshot = true
    · have hne : id ≠ k := by
        intro heq
        subst k
        have hc := hrecord c found
        have hbelow := ref_slot_successful_oneshot_below c hone allowed
        rw [hc.1] at hbelow
        exact (Nat.lt_irrefl _) hbelow
      simp only [hone, ↓reduceIte]
      refine ⟨hissued, ?_⟩
      intro d hd
      exact hrecord d (by simpa [refSlotPut, hne] using hd)
    · have hoff : c.oneshot = false := Bool.eq_false_iff.mpr hone
      simpa [hoff, RefSlotRetiredAt] using (show RefSlotRetiredAt s id from ⟨hissued, hrecord⟩)
  | evict found =>
    rename_i k c
    refine ⟨hissued, ?_⟩
    intro d hd
    by_cases hk : id = k
    · simp [refSlotPut, hk] at hd
    · exact hrecord d (by simpa [refSlotPut, hk] using hd)
  | mint oneshot room fresh =>
    have hne : id ≠ s.nextCap := Nat.ne_of_lt hissued
    refine ⟨by simpa using Nat.lt_succ_of_lt hissued, ?_⟩
    intro d hd
    exact hrecord d (by simpa [refSlotPut, hne] using hd)
  | commit => exact ⟨hissued, hrecord⟩

/-- Permanent retirement over operational traces, not over arbitrary slot table rewrites. -/
theorem ref_slot_retirement_trace {s t : RefSlotState} {events : List RefSlotEvent} {id : Nat}
    (hret : RefSlotRetiredAt s id) (htrace : RefSlotTrace s events t) :
    RefSlotRetiredAt t id := by
  induction htrace with
  | refl => exact hret
  | step prior op ih => exact ref_slot_retirement_step ih op

/-- Every old ordinary token and every reservation epoch fail after retirement, even after eviction. -/
theorem ref_slot_retired_rejects_all_tokens (s : RefSlotState) (id : Nat)
    (hret : RefSlotRetiredAt s id) :
    refSlotTokenAccepted s id = false ∧
      ∀ savedEpoch, refSlotReservationAccepted s id savedEpoch = false := by
  cases hfound : s.slots id with
  | none => simp [refSlotTokenAccepted, refSlotReservationAccepted, hfound]
  | some c =>
    have hc := hret.2 c hfound
    simp [refSlotTokenAccepted, refSlotReservationAccepted, hfound,
      ref_slot_retired_rejects_live c hc.2.1,
      ref_slot_retired_rejects_reservation c hc.2.1]

/-- Rejection holds at every reachable operational suffix state for every saved epoch. -/
theorem ref_slot_retired_trace_rejects_all_tokens {s t : RefSlotState}
    {events : List RefSlotEvent} {id : Nat} (hret : RefSlotRetiredAt s id)
    (htrace : RefSlotTrace s events t) :
    refSlotTokenAccepted t id = false ∧
      ∀ savedEpoch, refSlotReservationAccepted t id savedEpoch = false :=
  ref_slot_retired_rejects_all_tokens t id (ref_slot_retirement_trace hret htrace)

end AlienOS

namespace AlienOS

/-- Non-vacuous six-event reference trace: reserve/consume at max-1, revoke at max,
    quarantine the single pending transfer, revoke again, evict, and mint a different id.
    The matching post-consumption epoch passes the local gate before revocation.
    One reservation is created, committed once, then unpinned before eviction;
    other handler guards and room are assumed. The active max-1 initial record is
    a supplied boundary fixture, not claimed reachable from boot or ordinary mint.
    No arbitrary slot overwrite occurs in the trace. -/
theorem ref_slot_operational_saturation_witness :
    let c0 : RefSlot :=
      { epoch := refSlotEpochMax - 1, active := true, retired := false, oneshot := true }
    let s0 : RefSlotState := { slots := fun k => if k = 7 then some c0 else none, nextCap := 8 }
    let c1 := refSlotDeactivate c0
    let s1 := refSlotPut s0 7 (some c1)
    let c2 := refSlotDeactivate c1
    let s2 := refSlotPut s1 7 (some c2)
    let s3 := refSlotPut s2 7 (some (refSlotDeactivate c2))
    let s4 := refSlotPut s3 7 none
    let s5 : RefSlotState :=
      { slots := (refSlotPut s4 s4.nextCap
          (some { epoch := 1, active := true, retired := false, oneshot := false })).slots,
        nextCap := s4.nextCap + 1 }
    refSlotTokenAccepted s0 7 = true ∧
    c1.epoch = refSlotEpochMax ∧ c1.retired = false ∧
    refSlotTokenAccepted s1 7 = false ∧
    refSlotReservationAccepted s1 7 refSlotEpochMax = true ∧
    refSlotReservationAccepted s1 7 (refSlotEpochMax - 1) = false ∧
    RefSlotRetiredAt s2 7 ∧
    RefSlotTrace s0
      [.use 7, .revoke 7, .commit 7 refSlotEpochMax false,
       .revoke 7, .evict 7, .mint 8] s5 ∧
    RefSlotRetiredAt s5 7 ∧
    refSlotTokenAccepted s5 8 = true ∧
    refSlotTokenAccepted s5 7 = false ∧
    (∀ savedEpoch, refSlotReservationAccepted s5 7 savedEpoch = false) := by
  intro c0 s0 c1 s1 c2 s2 s3 s4 s5
  have huse : RefSlotStep s0 (.use 7) s1 :=
    RefSlotStep.use (c := c0) (by simp [s0]) (by decide)
  have hrevoke : RefSlotStep s1 (.revoke 7) s2 :=
    RefSlotStep.revoke (c := c1) (by simp [s1, refSlotPut])
  have hcommit2 : RefSlotStep s2 (.commit 7 refSlotEpochMax false) s2 :=
    RefSlotStep.commit s2 7 refSlotEpochMax
  have hrevoke2 : RefSlotStep s2 (.revoke 7) s3 :=
    RefSlotStep.revoke (c := c2) (by simp [s2, refSlotPut])
  have hevict : RefSlotStep s3 (.evict 7) s4 :=
    RefSlotStep.evict (c := refSlotDeactivate c2) (by simp [s3, refSlotPut])
  have hmint : RefSlotStep s4 (.mint 8) s5 :=
    RefSlotStep.mint false (by decide) (by simp [s4, s3, s2, s1, s0, refSlotPut])
  have hret : RefSlotRetiredAt s2 7 :=
    (ref_slot_revoke_establishes_retirement s1 7 c1
      (by simp [s1, refSlotPut]) (by decide) (by decide)).2
  have hprefix := RefSlotTrace.step (RefSlotTrace.refl s0) huse
  have htoRetired := RefSlotTrace.step hprefix hrevoke
  have hsuffix := RefSlotTrace.step
    (RefSlotTrace.step
      (RefSlotTrace.step
        (RefSlotTrace.step (RefSlotTrace.refl s2) hcommit2) hrevoke2) hevict) hmint
  have hfinal := ref_slot_retirement_trace hret hsuffix
  have hreject := ref_slot_retired_rejects_all_tokens s5 7 hfinal
  refine ⟨by decide, by decide, by decide, by decide, by decide, by decide, hret,
    ?_, hfinal, by decide, hreject⟩
  exact RefSlotTrace.step
    (RefSlotTrace.step
      (RefSlotTrace.step
        (RefSlotTrace.step htoRetired hcommit2) hrevoke2) hevict) hmint

end AlienOS

namespace AlienOS

/-- Repeated authorized revokes form an operational trace up to the ceiling. This is
    symbolic induction, not a precomputed list or an arbitrary overwrite of the slot. -/
theorem ref_slot_revocation_prefix (n : Nat) (s : RefSlotState) (id : Nat) (c : RefSlot)
    (found : s.slots id = some c) (bound : c.epoch + n ≤ refSlotEpochMax) :
    ∃ events t, RefSlotTrace s events t ∧ events.length = n ∧ t.nextCap = s.nextCap ∧
      t.slots id = some
        { c with epoch := c.epoch + n, active := if n = 0 then c.active else false } ∧
      ∀ k, k ≠ id → t.slots k = s.slots k := by
  induction n with
  | zero =>
    refine ⟨[], s, RefSlotTrace.refl s, rfl, rfl, ?_, ?_⟩
    · simpa using found
    · intro k _; rfl
  | succ n ih =>
    have hbound : c.epoch + n ≤ refSlotEpochMax := by omega
    obtain ⟨events, t, htrace, hlen, hnext, hfound, hothers⟩ := ih hbound
    let d : RefSlot :=
      { c with epoch := c.epoch + n, active := if n = 0 then c.active else false }
    have hlt : d.epoch < refSlotEpochMax := by dsimp [d]; omega
    let u := refSlotPut t id (some (refSlotDeactivate d))
    refine ⟨events ++ [.revoke id], u,
      RefSlotTrace.step htrace (RefSlotStep.revoke hfound), ?_, hnext, ?_, ?_⟩
    · simp [hlen]
    · simp only [u, refSlotPut, ite_eq_left]
      rw [ref_slot_deactivate_below d hlt]
      simp [d, Nat.add_assoc]
    · intro k hk
      simpa [u, refSlotPut, hk] using hothers k hk

/-- A fresh epoch-1 mint really reaches permanent retirement through exactly max
    authorized revocations (including stale own-slot revokes). Thus retirement and
    its succeeding fresh mint are non-vacuous without assuming an active high epoch.
    The empty single-boot fixture has next_cap=1; external authorization, table room,
    and audit/resource guards remain the reference projection's assumptions. -/
theorem ref_slot_mint_to_retirement_witness :
    let s0 : RefSlotState := { slots := fun _ => none, nextCap := 1 }
    ∃ minted retired final events,
      RefSlotStep s0 (.mint 1) minted ∧
      RefSlotTrace minted events retired ∧ events.length = refSlotEpochMax ∧
      RefSlotRetiredAt retired 1 ∧
      RefSlotStep retired (.mint 2) final ∧
      RefSlotRetiredAt final 1 ∧
      refSlotTokenAccepted final 2 = true ∧
      refSlotTokenAccepted final 1 = false ∧
      (∀ savedEpoch, refSlotReservationAccepted final 1 savedEpoch = false) := by
  intro s0
  let c : RefSlot := { epoch := 1, active := true, retired := false, oneshot := false }
  let minted : RefSlotState :=
    { slots := (refSlotPut s0 1 (some c)).slots, nextCap := 2 }
  have hmint : RefSlotStep s0 (.mint 1) minted :=
    RefSlotStep.mint false (by decide) rfl
  have hfound : minted.slots 1 = some c := by simp [minted, refSlotPut]
  obtain ⟨events, t, htrace, hlen, hnext, hmax, hothers⟩ :=
    ref_slot_revocation_prefix (refSlotEpochMax - 1) minted 1 c hfound (by decide)
  let d : RefSlot :=
    { c with epoch := c.epoch + (refSlotEpochMax - 1), active := if refSlotEpochMax - 1 = 0 then c.active else false }
  have hepoch : d.epoch = refSlotEpochMax := by decide
  have hissued : 1 < t.nextCap := by rw [hnext]; decide
  obtain ⟨hrevoke, hret⟩ :=
    ref_slot_revoke_establishes_retirement t 1 d hmax hissued hepoch
  let retired := refSlotPut t 1 (some (refSlotDeactivate d))
  have hfresh : retired.slots retired.nextCap = none := by
    have htwo := hothers 2 (by decide)
    simpa [retired, refSlotPut, hnext, minted, s0] using htwo
  let final : RefSlotState :=
    { slots := (refSlotPut retired retired.nextCap
        (some { epoch := 1, active := true, retired := false, oneshot := false })).slots,
      nextCap := retired.nextCap + 1 }
  have hn : retired.nextCap = 2 := hnext
  have hmint2 : RefSlotStep retired (.mint 2) final := by
    simpa only [final, hn] using
      RefSlotStep.mint (s := retired) false (by rw [hn]; decide) hfresh
  have hfinal := ref_slot_retirement_step hret hmint2
  refine ⟨minted, retired, final, events ++ [.revoke 1], hmint,
    RefSlotTrace.step htrace hrevoke, ?_, hret, hmint2, hfinal, ?_,
    ref_slot_retired_rejects_all_tokens final 1 hfinal⟩
  · simp [hlen, refSlotEpochMax]
  · simp [final, refSlotTokenAccepted, refSlotPut, hn, refSlotLive]

/-- An evicted record can pass the local live check but fail its external owner/object/ancestor
    checks. Evicting any such record, or the retired record itself, preserves retirement. -/
theorem ref_slot_retirement_after_eviction {s : RefSlotState} {retiredId victim : Nat} {c : RefSlot}
    (hret : RefSlotRetiredAt s retiredId) (found : s.slots victim = some c) :
    RefSlotStep s (.evict victim) (refSlotPut s victim none) ∧
      RefSlotRetiredAt (refSlotPut s victim none) retiredId :=
  ⟨RefSlotStep.evict found, ref_slot_retirement_step hret (RefSlotStep.evict found)⟩

end AlienOS
