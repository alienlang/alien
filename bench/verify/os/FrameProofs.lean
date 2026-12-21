-- @alien-proof: design-spec
-- Abstract physical-frame bitmap allocator theorems (T5) proved over pinned AlienOSModel (zero concrete constants of its own; refined by extracted S1RefinementProofs.lean).
/-
  FrameProofs.lean -- Machine-Checked Proofs for T5: Physical Frame Bitmap Allocator (Init-only Lean 4)

  Proves (0 sorry, 0 axiom, 0 native_decide, 0 bv_decide):
    - Exact conservation law: `allocated_count bm + bm.free_cnt = bm.total_frames` preserved
      inductively across `emptyBitmap`, `frame_alloc`, `frame_free`, and `reclaim_domain_frames`.
    - Disjointness: `frame_alloc` never returns an already-allocated frame, always returns the
      lowest free frame in `[0, total_frames)`, and consecutive allocations return distinct frames.
    - No double-free: `frame_free` rejects out-of-range or already-free frames, clears only the
      freed frame, and immediately makes a second free fail cleanly.
    - Re-allocatability: freeing any allocated frame makes `bm'.free_cnt > 0` and guarantees
      `frame_alloc` succeeds (and returns the exact freed frame when freeing from a full bitmap).
    - 64-bit word-level correspondence with `phys_alloc_frame` / `phys_free_frame` in
      `tests/alien_s_os_selftest.aln`: `word_ctz64 (~~~w)` finds the exact lowest 0-bit whenever
      `w != BitVec.allOnes 64`, and `word_set_bit` / `word_clear_bit` modify solely bit `b`.
-/

import AlienOSModel

namespace AlienOS

/-! ## Counting & Conservation Helpers -/

theorem countRange_compl (f : Nat → Bool) (n : Nat) :
    countRange f n + countRange (fun i => !f i) n = n := by
  induction n with
  | zero => rfl
  | succ n ih =>
    simp only [countRange]
    by_cases hfn : f n = true
    · simp only [hfn, ↓reduceIte, Bool.not_true, Bool.false_eq_true]; omega
    · have hfnF : f n = false := Bool.eq_false_iff.mpr hfn
      simp only [hfnF, Bool.false_eq_true, ↓reduceIte, Bool.not_false]; omega

theorem bitmap_conservation_raw (bm : FrameBitmap) :
    allocated_count bm + free_count bm = bm.total_frames :=
  countRange_compl bm.bits bm.total_frames

theorem bitmap_conservation {bm : FrameBitmap} (hinv : FrameBitmapInv bm) :
    allocated_count bm + bm.free_cnt = bm.total_frames := by
  rw [hinv.2]
  exact bitmap_conservation_raw bm

private theorem countRange_const_false (n : Nat) :
    countRange (fun _ => false) n = 0 := by
  induction n with
  | zero => rfl
  | succ n ih => simp [countRange, ih]

private theorem countRange_const_true (n : Nat) :
    countRange (fun _ => true) n = n := by
  induction n with
  | zero => rfl
  | succ n ih => simp [countRange, ih]

theorem emptyBitmap_inv (n : Nat) : FrameBitmapInv (emptyBitmap n) := by
  refine ⟨fun _ _ => rfl, ?_⟩
  simp only [emptyBitmap, free_count, Bool.not_false]
  exact (countRange_const_true n).symm

theorem emptyBitmap_all_free (n : Nat) (fid : FrameId) :
    frame_is_allocated (emptyBitmap n) fid = false := by
  simp [frame_is_allocated, emptyBitmap]

theorem countRange_congr {f g : Nat → Bool} {n : Nat}
    (h : ∀ i, i < n → f i = g i) :
    countRange f n = countRange g n := by
  induction n with
  | zero => rfl
  | succ n ih =>
    simp only [countRange]
    rw [ih (fun i hi => h i (by omega)), h n (by omega)]

theorem countRange_update_true (f : Nat → Bool) (n k : Nat)
    (hk : k < n) (hf : f k = false) :
    countRange (fun i => if i == k then true else f i) n = countRange f n + 1 := by
  induction n with
  | zero => omega
  | succ n ih =>
    simp only [countRange]
    by_cases heq : n = k
    · subst heq
      have hrest : countRange (fun i => if i == n then true else f i) n = countRange f n := by
        apply countRange_congr
        intro i hi
        have hne : (i == n) = false := beq_false_of_ne (by omega)
        simp [hne]
      rw [hrest]
      simp [hf]
    · have hk' : k < n := by omega
      have hne : (n == k) = false := beq_false_of_ne heq
      rw [ih hk']
      simp only [hne, Bool.false_eq_true, ↓reduceIte]
      omega

theorem countRange_update_false (f : Nat → Bool) (n k : Nat)
    (hk : k < n) (hf : f k = true) :
    countRange (fun i => if i == k then false else f i) n + 1 = countRange f n := by
  induction n with
  | zero => omega
  | succ n ih =>
    simp only [countRange]
    by_cases heq : n = k
    · subst heq
      have hrest : countRange (fun i => if i == n then false else f i) n = countRange f n := by
        apply countRange_congr
        intro i hi
        have hne : (i == n) = false := beq_false_of_ne (by omega)
        simp [hne]
      rw [hrest]
      simp [hf]
    · have hk' : k < n := by omega
      have hne : (n == k) = false := beq_false_of_ne heq
      have hstep := ih hk'
      simp only [hne, Bool.false_eq_true, ↓reduceIte]
      omega

theorem countRange_eq_zero_iff (f : Nat → Bool) (n : Nat) :
    countRange f n = 0 ↔ ∀ i, i < n → f i = false := by
  induction n with
  | zero =>
    constructor
    · intro _ i hi; omega
    · intro _; rfl
  | succ n ih =>
    simp only [countRange]
    constructor
    · intro h i hi
      cases hfn : f n
      · rw [hfn] at h; simp at h
        by_cases heq : i = n
        · subst heq; exact hfn
        · exact ih.mp h i (by omega)
      · rw [hfn] at h; simp at h
    · intro hall
      have hfn : f n = false := hall n (by omega)
      rw [hfn]
      simp [ih.mpr (fun i hi => hall i (by omega))]

theorem countRange_pos_of_true (f : Nat → Bool) {n k : Nat}
    (hk : k < n) (hf : f k = true) :
    0 < countRange f n := by
  by_cases h0 : countRange f n = 0
  · have := (countRange_eq_zero_iff f n).mp h0 k hk
    rw [hf] at this
    cases this
  · omega

/-! ## `find_free` Soundness, Completeness & Minimality -/

private theorem findFreeAux_some {f : Nat → Bool} {idx rem k : Nat}
    (h : findFreeAux f idx rem = some k) :
    idx ≤ k ∧ k < idx + rem ∧ f k = false ∧ ∀ j, idx ≤ j → j < k → f j = true := by
  induction rem generalizing idx with
  | zero => cases h
  | succ rem ih =>
    unfold findFreeAux at h
    cases hfi : f idx
    · simp only [hfi, Bool.not_false, ↓reduceIte, Option.some.injEq] at h
      subst h
      refine ⟨Nat.le_refl _, by omega, hfi, fun j hj1 hj2 => by omega⟩
    · simp only [hfi, Bool.not_true, Bool.false_eq_true, ↓reduceIte] at h
      have ⟨h1, h2, h3, h4⟩ := ih h
      refine ⟨by omega, by omega, h3, ?_⟩
      intro j hj1 hj2
      by_cases heq : j = idx
      · subst heq; exact hfi
      · exact h4 j (by omega) hj2

private theorem findFreeAux_none (f : Nat → Bool) (idx rem : Nat) :
    findFreeAux f idx rem = none ↔ ∀ j, idx ≤ j → j < idx + rem → f j = true := by
  induction rem generalizing idx with
  | zero =>
    constructor
    · intro _ j h1 h2; omega
    · intro _; rfl
  | succ rem ih =>
    unfold findFreeAux
    cases hfi : f idx
    · simp only [Bool.not_false, ↓reduceIte, reduceCtorEq, false_iff]
      intro hall
      have := hall idx (Nat.le_refl _) (by omega)
      rw [hfi] at this
      cases this
    · simp only [Bool.not_true, Bool.false_eq_true, ↓reduceIte]
      rw [ih (idx + 1)]
      constructor
      · intro h j hj1 hj2
        by_cases heq : j = idx
        · subst heq; exact hfi
        · exact h j (by omega) (by omega)
      · intro hall j hj1 hj2
        exact hall j (by omega) (by omega)

theorem find_free_some {bm : FrameBitmap} {fid : FrameId}
    (h : find_free bm = some fid) :
    fid < bm.total_frames ∧ bm.bits fid = false ∧ ∀ j, j < fid → bm.bits j = true := by
  have ⟨_, hlt, hf, hmin⟩ := findFreeAux_some h
  exact ⟨by simpa using hlt, hf, fun j hj => hmin j (Nat.zero_le _) hj⟩

theorem find_free_none_iff (bm : FrameBitmap) :
    find_free bm = none ↔ ∀ j, j < bm.total_frames → bm.bits j = true := by
  unfold find_free
  rw [findFreeAux_none]
  constructor
  · intro h j hj; exact h j (Nat.zero_le _) (by omega)
  · intro h j _ hj; exact h j (by omega)

theorem find_free_exists_of_free_bit {bm : FrameBitmap} {k : FrameId}
    (hk : k < bm.total_frames) (hf : bm.bits k = false) :
    ∃ fid, find_free bm = some fid := by
  cases h : find_free bm with
  | some fid => exact ⟨fid, rfl⟩
  | none =>
    have hall := (find_free_none_iff bm).mp h k hk
    rw [hf] at hall
    cases hall

theorem find_free_unique_free {bm : FrameBitmap} {k : FrameId}
    (hk : k < bm.total_frames) (hf : bm.bits k = false)
    (hothers : ∀ j, j < bm.total_frames → j ≠ k → bm.bits j = true) :
    find_free bm = some k := by
  have ⟨fid, hfid⟩ := find_free_exists_of_free_bit hk hf
  have ⟨hlt, hbf, _⟩ := find_free_some hfid
  by_cases heq : fid = k
  · subst heq; exact hfid
  · have := hothers fid hlt heq
    rw [hbf] at this
    cases this

/-! ## T5: `frame_alloc` Disjointness, Conservation & Exhaustion -/

theorem frame_alloc_fresh {bm bm' : FrameBitmap} {fid : FrameId}
    (h : frame_alloc bm = some (fid, bm')) :
    fid < bm.total_frames ∧
    frame_is_allocated bm fid = false ∧
    frame_is_allocated bm' fid = true ∧
    bm'.total_frames = bm.total_frames ∧
    (∀ j, j ≠ fid → frame_is_allocated bm' j = frame_is_allocated bm j) := by
  unfold frame_alloc at h
  cases hff : find_free bm with
  | none => rw [hff] at h; cases h
  | some f0 =>
    rw [hff] at h
    injection h with hp
    have hf0 : f0 = fid := congrArg Prod.fst hp
    have hbm' : { total_frames := bm.total_frames,
                  bits := fun i => if i == f0 then true else bm.bits i,
                  free_cnt := bm.free_cnt - 1 } = bm' := congrArg Prod.snd hp
    subst hf0
    subst hbm'
    have ⟨hlt, hfalse, _⟩ := find_free_some hff
    refine ⟨hlt, ?_, ?_, rfl, ?_⟩
    · simp [frame_is_allocated, hfalse]
    · simp [frame_is_allocated, hlt]
    · intro j hj
      have hne : (j == f0) = false := beq_false_of_ne hj
      simp [frame_is_allocated, hne]

theorem frame_alloc_preserves_inv {bm bm' : FrameBitmap} {fid : FrameId}
    (hinv : FrameBitmapInv bm) (h : frame_alloc bm = some (fid, bm')) :
    FrameBitmapInv bm' ∧
    allocated_count bm' = allocated_count bm + 1 ∧
    bm'.free_cnt + 1 = bm.free_cnt := by
  unfold frame_alloc at h
  cases hff : find_free bm with
  | none => rw [hff] at h; cases h
  | some f0 =>
    rw [hff] at h
    injection h with hp
    have hf0 : f0 = fid := congrArg Prod.fst hp
    have hbm' : { total_frames := bm.total_frames,
                  bits := fun i => if i == f0 then true else bm.bits i,
                  free_cnt := bm.free_cnt - 1 } = bm' := congrArg Prod.snd hp
    subst hf0
    subst hbm'
    have ⟨hlt, hfalse, _⟩ := find_free_some hff
    have halloc_eq : allocated_count
        { total_frames := bm.total_frames,
          bits := fun i => if i == f0 then true else bm.bits i,
          free_cnt := bm.free_cnt - 1 } = allocated_count bm + 1 := by
      exact countRange_update_true bm.bits bm.total_frames f0 hlt hfalse
    have hpos : 0 < free_count bm :=
      countRange_pos_of_true (fun i => !bm.bits i) hlt (by simp [hfalse])
    have hfree_eq : free_count
        { total_frames := bm.total_frames,
          bits := fun i => if i == f0 then true else bm.bits i,
          free_cnt := bm.free_cnt - 1 } + 1 = free_count bm := by
      have h1 := bitmap_conservation_raw bm
      have h2 := bitmap_conservation_raw
        { total_frames := bm.total_frames,
          bits := fun i => if i == f0 then true else bm.bits i,
          free_cnt := bm.free_cnt - 1 }
      simp only at h2
      omega
    have hcnt : bm.free_cnt = free_count bm := hinv.2
    refine ⟨⟨?_, ?_⟩, halloc_eq, ?_⟩
    · intro i hi
      dsimp only at hi ⊢
      have hne : (i == f0) = false := beq_false_of_ne (Nat.ne_of_gt (Nat.lt_of_lt_of_le hlt hi))
      simp [hne, hinv.1 i hi]
    · dsimp only
      omega
    · dsimp only
      omega

theorem frame_alloc_consecutive_disjoint {bm bm1 bm2 : FrameBitmap} {f1 f2 : FrameId}
    (h1 : frame_alloc bm = some (f1, bm1))
    (h2 : frame_alloc bm1 = some (f2, bm2)) :
    f1 ≠ f2 := by
  have ⟨_, _, halloc1, _, _⟩ := frame_alloc_fresh h1
  have ⟨_, hfree2, _, _, _⟩ := frame_alloc_fresh h2
  intro heq
  subst heq
  rw [halloc1] at hfree2
  cases hfree2

theorem frame_alloc_none_iff_full {bm : FrameBitmap} (hinv : FrameBitmapInv bm) :
    frame_alloc bm = none ↔ bm.free_cnt = 0 := by
  unfold frame_alloc
  rw [hinv.2]
  constructor
  · intro h
    cases hff : find_free bm with
    | some fid => rw [hff] at h; cases h
    | none =>
      have hall := (find_free_none_iff bm).mp hff
      exact (countRange_eq_zero_iff (fun i => !bm.bits i) bm.total_frames).mpr
        (fun i hi => by simp [hall i hi])
  · intro hzero
    have hall := (countRange_eq_zero_iff (fun i => !bm.bits i) bm.total_frames).mp hzero
    have hnone : find_free bm = none :=
      (find_free_none_iff bm).mpr (fun i hi => by
        have := hall i hi
        cases hbi : bm.bits i <;> simp_all)
    simp [hnone]

/-! ## T5: `frame_free` No-Double-Free, Conservation & Re-Allocatability -/

theorem frame_free_no_double_free {bm : FrameBitmap} {fid : FrameId}
    (hnot : frame_is_allocated bm fid = false) :
    frame_free bm fid = none := by
  simp [frame_free, hnot]

theorem frame_free_post {bm bm' : FrameBitmap} {fid : FrameId}
    (h : frame_free bm fid = some bm') :
    fid < bm.total_frames ∧
    frame_is_allocated bm fid = true ∧
    frame_is_allocated bm' fid = false ∧
    frame_free bm' fid = none ∧
    bm'.total_frames = bm.total_frames ∧
    (∀ j, j ≠ fid → frame_is_allocated bm' j = frame_is_allocated bm j) := by
  unfold frame_free at h
  split at h
  · rename_i halloc
    injection h with hbm'
    subst hbm'
    have halloc' := halloc
    unfold frame_is_allocated at halloc'
    simp only [Bool.and_eq_true, decide_eq_true_eq] at halloc'
    have hnow_false : frame_is_allocated
        { total_frames := bm.total_frames,
          bits := fun i => if i == fid then false else bm.bits i,
          free_cnt := bm.free_cnt + 1 } fid = false := by
      simp [frame_is_allocated]
    refine ⟨halloc'.1, halloc, hnow_false, frame_free_no_double_free hnow_false, rfl, ?_⟩
    intro j hj
    have hne : (j == fid) = false := beq_false_of_ne hj
    simp [frame_is_allocated, hne]
  · cases h

theorem frame_free_preserves_inv {bm bm' : FrameBitmap} {fid : FrameId}
    (hinv : FrameBitmapInv bm) (h : frame_free bm fid = some bm') :
    FrameBitmapInv bm' ∧
    allocated_count bm' + 1 = allocated_count bm ∧
    bm'.free_cnt = bm.free_cnt + 1 := by
  unfold frame_free at h
  split at h
  · rename_i halloc
    injection h with hbm'
    subst hbm'
    unfold frame_is_allocated at halloc
    simp only [Bool.and_eq_true, decide_eq_true_eq] at halloc
    have halloc_eq : allocated_count
        { total_frames := bm.total_frames,
          bits := fun i => if i == fid then false else bm.bits i,
          free_cnt := bm.free_cnt + 1 } + 1 = allocated_count bm := by
      exact countRange_update_false bm.bits bm.total_frames fid halloc.1 halloc.2
    have hfree_eq : free_count
        { total_frames := bm.total_frames,
          bits := fun i => if i == fid then false else bm.bits i,
          free_cnt := bm.free_cnt + 1 } = free_count bm + 1 := by
      have h1 := bitmap_conservation_raw bm
      have h2 := bitmap_conservation_raw
        { total_frames := bm.total_frames,
          bits := fun i => if i == fid then false else bm.bits i,
          free_cnt := bm.free_cnt + 1 }
      simp only at h2
      omega
    have hcnt : bm.free_cnt = free_count bm := hinv.2
    refine ⟨⟨?_, ?_⟩, halloc_eq, rfl⟩
    · intro i hi
      dsimp only at hi ⊢
      have hne : (i == fid) = false := beq_false_of_ne (Nat.ne_of_gt (Nat.lt_of_lt_of_le halloc.1 hi))
      simp [hne, hinv.1 i hi]
    · dsimp only
      omega
  · cases h

theorem frame_free_reallocatable {bm bm' : FrameBitmap} {fid : FrameId}
    (hinv : FrameBitmapInv bm) (h : frame_free bm fid = some bm') :
    0 < bm'.free_cnt ∧ ∃ fid2 bm'', frame_alloc bm' = some (fid2, bm'') := by
  have ⟨hlt, _, hnow, _, htot, _⟩ := frame_free_post h
  have ⟨_, _, hcnt⟩ := frame_free_preserves_inv hinv h
  have hlt' : fid < bm'.total_frames := by rw [htot]; exact hlt
  have hbit : bm'.bits fid = false := by
    unfold frame_is_allocated at hnow
    simp [hlt'] at hnow
    exact hnow
  have ⟨fid2, hff⟩ := find_free_exists_of_free_bit hlt' hbit
  refine ⟨by omega, fid2,
    { total_frames := bm'.total_frames,
      bits := fun i => if i == fid2 then true else bm'.bits i,
      free_cnt := bm'.free_cnt - 1 }, ?_⟩
  unfold frame_alloc
  rw [hff]

theorem frame_free_from_full_reallocates_same {bm bm' : FrameBitmap} {fid : FrameId}
    (hinv : FrameBitmapInv bm) (hfull : bm.free_cnt = 0)
    (h : frame_free bm fid = some bm') :
    ∃ bm'', frame_alloc bm' = some (fid, bm'') := by
  have ⟨hlt, _, hnow, _, htot, hother⟩ := frame_free_post h
  have hlt' : fid < bm'.total_frames := by rw [htot]; exact hlt
  have hall_bm : ∀ j, j < bm.total_frames → bm.bits j = true := by
    have hzero : free_count bm = 0 := by rw [← hinv.2]; exact hfull
    have hcf := (countRange_eq_zero_iff (fun i => !bm.bits i) bm.total_frames).mp hzero
    intro j hj
    have := hcf j hj
    cases hbj : bm.bits j <;> simp_all
  have hbit_fid : bm'.bits fid = false := by
    unfold frame_is_allocated at hnow
    simp [hlt'] at hnow
    exact hnow
  have hbit_others : ∀ j, j < bm'.total_frames → j ≠ fid → bm'.bits j = true := by
    intro j hj hne
    have ho := hother j hne
    unfold frame_is_allocated at ho
    rw [htot] at ho
    have hj' : j < bm.total_frames := by rw [← htot]; exact hj
    simp only [hj', decide_true, Bool.true_and] at ho
    rw [ho]
    exact hall_bm j hj'
  have hff := find_free_unique_free hlt' hbit_fid hbit_others
  refine ⟨{ total_frames := bm'.total_frames,
            bits := fun i => if i == fid then true else bm'.bits i,
            free_cnt := bm'.free_cnt - 1 }, ?_⟩
  unfold frame_alloc
  rw [hff]

/-! ## Domain Frame Reclamation Lemmas (Used in `KernelInvariants.lean`) -/

theorem reclaimFramesAux_spec (bm : FrameBitmap) (owner : FrameId → FrameOwner) (d : DomId)
    (n : Nat) (hn : n ≤ bm.total_frames) (hinv : FrameBitmapInv bm) :
    let bm' := reclaimFramesAux bm owner d n
    FrameBitmapInv bm' ∧
    bm'.total_frames = bm.total_frames ∧
    (∀ f, bm'.bits f = if f < n ∧ owner f = .owned d then false else bm.bits f) := by
  induction n with
  | zero =>
    refine ⟨hinv, rfl, fun f => by simp [reclaimFramesAux]⟩
  | succ n ih =>
    have ⟨hinv1, htot1, hbits1⟩ := ih (by omega)
    dsimp only [reclaimFramesAux]
    by_cases hown : owner n == .owned d
    · simp only [hown, ↓reduceIte]
      have hownEq : owner n = .owned d := eq_of_beq hown
      cases hfree : frame_free (reclaimFramesAux bm owner d n) n with
      | some bm2 =>
        have ⟨hinv2, _, _⟩ := frame_free_preserves_inv hinv1 hfree
        have ⟨_, _, hnow2, _, htot2, hother2⟩ := frame_free_post hfree
        have htot20 : bm2.total_frames = bm.total_frames := htot2.trans htot1
        refine ⟨hinv2, htot20, ?_⟩
        intro f
        by_cases hfn : f = n
        · subst hfn
          have hlt2 : f < bm2.total_frames := by rw [htot20]; exact Nat.lt_of_lt_of_le (Nat.lt_succ_self f) hn
          unfold frame_is_allocated at hnow2
          simp only [hlt2, decide_true, Bool.true_and] at hnow2
          simp [hnow2, hownEq]
        · have ho := hother2 f hfn
          by_cases hlt : f < bm.total_frames
          · unfold frame_is_allocated at ho
            have hlt1 : f < (reclaimFramesAux bm owner d n).total_frames := by rw [htot1]; exact hlt
            have hlt2 : f < bm2.total_frames := by rw [htot20]; exact hlt
            simp only [hlt1, hlt2, decide_true, Bool.true_and] at ho
            rw [ho, hbits1 f]
            have hiff : (f < n ∧ owner f = .owned d) ↔ (f < n + 1 ∧ owner f = .owned d) :=
              ⟨fun ⟨h1, h2⟩ => ⟨Nat.lt_succ_of_lt h1, h2⟩,
               fun ⟨h1, h2⟩ => ⟨Nat.lt_of_le_of_ne (Nat.lt_succ_iff.mp h1) hfn, h2⟩⟩
            by_cases hc : f < n ∧ owner f = .owned d
            · simp [hc, hiff.mp hc]
            · have hc2 : ¬ (f < n + 1 ∧ owner f = .owned d) := fun h => hc (hiff.mpr h)
              simp [hc, hc2]
          · have hge0 : bm.total_frames ≤ f := Nat.le_of_not_lt hlt
            have hge2 : bm2.total_frames ≤ f := by rw [htot20]; exact hge0
            rw [hinv2.1 f hge2, hinv.1 f hge0]
            have hnotlt : ¬ (f < n + 1) := Nat.not_lt.mpr (Nat.le_trans hn hge0)
            simp [hnotlt]
      | none =>
        have hbit_n : (reclaimFramesAux bm owner d n).bits n = false := by
          unfold frame_free at hfree
          split at hfree
          · cases hfree
          · rename_i hnot
            unfold frame_is_allocated at hnot
            have hlt1 : n < (reclaimFramesAux bm owner d n).total_frames := by
              rw [htot1]; exact Nat.lt_of_lt_of_le (Nat.lt_succ_self n) hn
            simp only [hlt1, decide_true, Bool.true_and] at hnot
            exact Bool.eq_false_iff.mpr hnot
        refine ⟨hinv1, htot1, ?_⟩
        intro f
        by_cases hfn : f = n
        · subst hfn
          simp [hbit_n, hownEq]
        · rw [hbits1 f]
          have hiff : (f < n ∧ owner f = .owned d) ↔ (f < n + 1 ∧ owner f = .owned d) :=
            ⟨fun ⟨h1, h2⟩ => ⟨Nat.lt_succ_of_lt h1, h2⟩,
             fun ⟨h1, h2⟩ => ⟨Nat.lt_of_le_of_ne (Nat.lt_succ_iff.mp h1) hfn, h2⟩⟩
          by_cases hc : f < n ∧ owner f = .owned d
          · simp [hc, hiff.mp hc]
          · have hc2 : ¬ (f < n + 1 ∧ owner f = .owned d) := fun h => hc (hiff.mpr h)
            simp [hc, hc2]
    · simp only [hown, Bool.false_eq_true, ↓reduceIte]
      have hownNe : owner n ≠ .owned d := ne_of_beq_false (Bool.eq_false_iff.mpr hown)
      refine ⟨hinv1, htot1, ?_⟩
      intro f
      rw [hbits1 f]
      by_cases hfn : f = n
      · subst hfn
        simp [hownNe]
      · have hiff : (f < n ∧ owner f = .owned d) ↔ (f < n + 1 ∧ owner f = .owned d) :=
          ⟨fun ⟨h1, h2⟩ => ⟨Nat.lt_succ_of_lt h1, h2⟩,
           fun ⟨h1, h2⟩ => ⟨Nat.lt_of_le_of_ne (Nat.lt_succ_iff.mp h1) hfn, h2⟩⟩
        by_cases hc : f < n ∧ owner f = .owned d
        · simp [hc, hiff.mp hc]
        · have hc2 : ¬ (f < n + 1 ∧ owner f = .owned d) := fun h => hc (hiff.mpr h)
          simp [hc, hc2]

/-- Reclaiming all physical frames owned by domain `d` under explicit bitmap/owner coherence:
    1. Preserves `FrameBitmapInv` and `total_frames`
    2. Clears exactly the frames owned by `d`
    3. Never frees any frame currently owned by another domain `d' ≠ d`
    4. Preserves exact bitmap/owner coherence after `revoke_domain` clears `d`'s ownership -/
theorem reclaim_domain_frames_spec {bm : FrameBitmap} {owner : FrameId → FrameOwner} (d : DomId)
    (hinv : FrameBitmapInv bm)
    (hcoh : ∀ f, bm.bits f = decide (owner f ≠ .free))
    (hbound : ∀ f, bm.total_frames ≤ f → owner f = .free) :
    let bm' := reclaim_domain_frames bm owner d
    FrameBitmapInv bm' ∧
    bm'.total_frames = bm.total_frames ∧
    (∀ f, bm'.bits f = if owner f == .owned d then false else bm.bits f) ∧
    (∀ f d', d' ≠ d → owner f = .owned d' → bm'.bits f = true) ∧
    (∀ f, bm'.bits f = decide ((if owner f == .owned d then FrameOwner.free else owner f) ≠ .free)) := by
  have ⟨hinv', htot', hbits'⟩ := reclaimFramesAux_spec bm owner d bm.total_frames (Nat.le_refl _) hinv
  have hbits_clean : ∀ f, (reclaim_domain_frames bm owner d).bits f =
      if owner f == .owned d then false else bm.bits f := by
    intro f
    unfold reclaim_domain_frames
    rw [hbits' f]
    by_cases hlt : f < bm.total_frames
    · by_cases hown : owner f = .owned d
      · simp [hlt, hown]
      · have hbeq : (owner f == .owned d) = false := beq_false_of_ne hown
        simp [hlt, hown, hbeq]
    · have hge : bm.total_frames ≤ f := Nat.le_of_not_lt hlt
      have hfree : owner f = .free := hbound f hge
      have hne : owner f ≠ .owned d := by rw [hfree]; simp
      have hbeq : (owner f == .owned d) = false := beq_false_of_ne hne
      simp [hlt, hbeq]
  refine ⟨hinv', htot', hbits_clean, ?_, ?_⟩
  · intro f d' hne hown
    rw [hbits_clean f]
    have hneq : owner f ≠ .owned d := by
      rw [hown]; intro h; injection h with heq; exact hne heq
    have hbeq : (owner f == .owned d) = false := beq_false_of_ne hneq
    simp only [hbeq, Bool.false_eq_true, ↓reduceIte]
    rw [hcoh f, hown]
    simp
  · intro f
    rw [hbits_clean f, hcoh f]
    by_cases hown : owner f = .owned d
    · simp [hown]
    · have hbeq : (owner f == .owned d) = false := beq_false_of_ne hown
      simp [hbeq]

/-! ## 64-Bit Word-Level Correspondence (`phys_alloc_frame` / `phys_free_frame`) -/

private theorem bit_one_shl_getLsbD (b i : Nat) (hi : i < 64) :
    ((1#64 : BitVec 64) <<< b).getLsbD i = decide (i = b) := by
  rw [BitVec.getLsbD_shiftLeft]
  simp only [hi, decide_true, Bool.true_and]
  by_cases hlt : i < b
  · have hne : i ≠ b := by omega
    simp [hlt, hne]
  · by_cases heq : i = b
    · subst heq
      simp
    · have h0 : (1#64 : BitVec 64).getLsbD (i - b) = false := by
        rw [BitVec.getLsbD_ofNat]
        have : (1 : Nat) = 2 ^ 0 := rfl
        rw [this, Nat.testBit_two_pow]
        simp [show 0 ≠ i - b by omega]
      simp [hlt, heq, h0]

theorem word_set_bit_spec (w : BitVec 64) {b : Nat} (hb : b < 64) :
    (word_set_bit w b).getLsbD b = true ∧
    (∀ i, i < 64 → i ≠ b → (word_set_bit w b).getLsbD i = w.getLsbD i) := by
  refine ⟨?_, ?_⟩
  · simp only [word_set_bit, BitVec.getLsbD_or, bit_one_shl_getLsbD b b hb, decide_true,
      Bool.or_true]
  · intro i hi hne
    simp only [word_set_bit, BitVec.getLsbD_or, bit_one_shl_getLsbD b i hi, hne,
      decide_false, Bool.or_false]

theorem word_clear_bit_spec (w : BitVec 64) {b : Nat} (hb : b < 64) :
    (word_clear_bit w b).getLsbD b = false ∧
    (∀ i, i < 64 → i ≠ b → (word_clear_bit w b).getLsbD i = w.getLsbD i) := by
  refine ⟨?_, ?_⟩
  · simp only [word_clear_bit, BitVec.getLsbD_and, BitVec.getLsbD_not,
      bit_one_shl_getLsbD b b hb, hb, decide_true, Bool.not_true, Bool.and_false]
  · intro i hi hne
    simp only [word_clear_bit, BitVec.getLsbD_and, BitVec.getLsbD_not,
      bit_one_shl_getLsbD b i hi, hi, hne, decide_true, decide_false,
      Bool.not_false, Bool.and_true]

private theorem wordCtzAux_spec (v : BitVec 64) (i rem : Nat) (hbound : i + rem = 64) :
    (∃ k, i ≤ k ∧ k < 64 ∧ v.getLsbD k = true) →
    let b := wordCtzAux v i rem
    i ≤ b ∧ b < 64 ∧ v.getLsbD b = true ∧ (∀ j, i ≤ j → j < b → v.getLsbD j = false) := by
  induction rem generalizing i with
  | zero =>
    intro ⟨k, hk1, hk2, _⟩
    omega
  | succ rem ih =>
    intro ⟨k, hk1, hk2, hvk⟩
    dsimp only [wordCtzAux]
    cases hvi : v.getLsbD i
    · simp only [Bool.false_eq_true, ↓reduceIte]
      have hne : k ≠ i := by intro heq; subst heq; rw [hvi] at hvk; cases hvk
      have ⟨h1, h2, h3, h4⟩ := ih (i + 1) (by omega) ⟨k, by omega, hk2, hvk⟩
      refine ⟨by omega, h2, h3, ?_⟩
      intro j hj1 hj2
      by_cases heq : j = i
      · subst heq; exact hvi
      · exact h4 j (by omega) hj2
    · simp only [↓reduceIte]
      exact ⟨Nat.le_refl _, by omega, hvi, fun j hj1 hj2 => by omega⟩

theorem word_ctz64_of_not_full {w : BitVec 64} (hne : w ≠ BitVec.allOnes 64) :
    let b := word_ctz64 (~~~w)
    b < 64 ∧ w.getLsbD b = false ∧ ∀ j, j < b → w.getLsbD j = true := by
  have hex : ∃ k, 0 ≤ k ∧ k < 64 ∧ (~~~w).getLsbD k = true := by
    by_cases h : ∀ k, k < 64 → w.getLsbD k = true
    · exfalso
      apply hne
      apply BitVec.eq_of_getLsbD_eq
      intro k hk
      rw [h k hk, BitVec.getLsbD_allOnes]
      simp [hk]
    · have hex0 : ∃ k, k < 64 ∧ w.getLsbD k = false := by
        cases hfind : findFreeAux (fun j => w.getLsbD j) 0 64 with
        | some k =>
          have ⟨_, hlt, hwf, _⟩ := findFreeAux_some hfind
          exact ⟨k, by omega, hwf⟩
        | none =>
          exfalso
          apply h
          intro k hk
          exact (findFreeAux_none (fun j => w.getLsbD j) 0 64).mp hfind k (Nat.zero_le _) (by omega)
      rcases hex0 with ⟨k, hk, hwf⟩
      refine ⟨k, Nat.zero_le _, hk, ?_⟩
      rw [BitVec.getLsbD_not]
      simp only [hk, decide_true, Bool.true_and, hwf, Bool.not_false]
  have ⟨_, hlt, htrue, hmin⟩ := wordCtzAux_spec (~~~w) 0 64 rfl hex
  dsimp only [word_ctz64]
  refine ⟨hlt, ?_, ?_⟩
  · rw [BitVec.getLsbD_not] at htrue
    simp only [hlt, decide_true, Bool.true_and, Bool.not_eq_true'] at htrue
    exact htrue
  · intro j hj
    have hjf := hmin j (Nat.zero_le _) hj
    rw [BitVec.getLsbD_not] at hjf
    have hjlt : j < 64 := by omega
    simp only [hjlt, decide_true, Bool.true_and, Bool.not_eq_false'] at hjf
    exact hjf

/-! ## Multi-Word `Array (BitVec 64)` Refinement (Including Partial Tail Words) -/

private theorem emptyBitmapWord_getLsbD (n wi b : Nat) (hb : b < 64) :
    (emptyBitmapWord n wi).getLsbD b = decide (n ≤ wi * 64 + b) := by
  unfold emptyBitmapWord
  split
  · rename_i h1
    have hnot : ¬ (n ≤ wi * 64 + b) := by omega
    simp [hnot]
  · split
    · rename_i h1 h2
      have hle : n ≤ wi * 64 + b := by omega
      rw [BitVec.getLsbD_allOnes]
      simp [hb, hle]
    · rename_i h1 h2
      rw [BitVec.getLsbD_shiftLeft]
      simp only [hb, decide_true, Bool.true_and]
      by_cases hlt : b < n - wi * 64
      · have hnot : ¬ (n ≤ wi * 64 + b) := by omega
        simp [hlt, hnot]
      · have hle : n ≤ wi * 64 + b := by omega
        have hsub : b - (n - wi * 64) < 64 := by omega
        rw [BitVec.getLsbD_allOnes]
        simp [hlt, hle, hsub]

/-- Initial multi-word 64-bit bitmap refines `emptyBitmap n` for every `n : Nat`
    (including `n = 0` and partial tail words where `n % 64 ≠ 0`). -/
theorem word_bitmap_init_refines (n : Nat) :
    WordBitmapRefines (emptyWordBitmap n) (emptyBitmap n) := by
  refine ⟨?_, ?_⟩
  · simp [emptyWordBitmap, emptyBitmap]
  · intro wi hwi b hb
    simp only [emptyWordBitmap, emptyBitmap, Array.getElem_ofFn, emptyBitmapWord_getLsbD n wi b hb]
    by_cases hlt : wi * 64 + b < n
    · have hnot : ¬ (n ≤ wi * 64 + b) := by omega
      simp [hlt, hnot]
    · have hle : n ≤ wi * 64 + b := by omega
      simp [hlt, hle]

private theorem wordBitmapAllocAux_none_iff (words : Array (BitVec 64)) (wi rem : Nat)
    (hbound : wi + rem = words.size) :
    wordBitmapAllocAux words wi rem = none ↔
      ∀ (j : Nat) (hj : j < words.size), wi ≤ j → words[j] = BitVec.allOnes 64 := by
  induction rem generalizing wi with
  | zero =>
    constructor
    · intro _ j hj hle; omega
    · intro _; rfl
  | succ rem ih =>
    have hwi : wi < words.size := by omega
    simp only [wordBitmapAllocAux, hwi, ↓reduceDIte]
    split
    · rename_i hfull
      have hfullEq : words[wi] = BitVec.allOnes 64 := beq_iff_eq.mp hfull
      rw [ih (wi + 1) (by omega)]
      constructor
      · intro hall j hj hle
        by_cases heq : j = wi
        · subst heq; exact hfullEq
        · exact hall j hj (by omega)
      · intro hall j hj hle
        exact hall j hj (by omega)
    · rename_i hnotfull
      constructor
      · intro h; cases h
      · intro hall
        exfalso
        apply hnotfull
        rw [beq_iff_eq]
        exact hall wi hwi (Nat.le_refl _)

private theorem wordBitmapAllocAux_some {words : Array (BitVec 64)} {wi rem fid : Nat}
    {words' : Array (BitVec 64)} (hbound : wi + rem = words.size)
    (h : wordBitmapAllocAux words wi rem = some (fid, words')) :
    ∃ (wj : Nat) (hwj : wj < words.size) (b : Nat),
      wi ≤ wj ∧
      b < 64 ∧
      fid = wj * 64 + b ∧
      words[wj].getLsbD b = false ∧
      (∀ (k : Nat) (hk : k < words.size), wi ≤ k → k < wj → words[k] = BitVec.allOnes 64) ∧
      (∀ (j : Nat), j < b → words[wj].getLsbD j = true) ∧
      words' = words.set wj (word_set_bit words[wj] b) hwj := by
  induction rem generalizing wi with
  | zero => cases h
  | succ rem ih =>
    have hwi : wi < words.size := by omega
    simp only [wordBitmapAllocAux, hwi, ↓reduceDIte] at h
    split at h
    · rename_i hfull
      have hfullEq : words[wi] = BitVec.allOnes 64 := beq_iff_eq.mp hfull
      rcases ih (by omega) h with ⟨wj, hwj, b, hle, hb, hfid, hzero, hprev, hmin, hset⟩
      refine ⟨wj, hwj, b, by omega, hb, hfid, hzero, ?_, hmin, hset⟩
      intro k hk hk1 hk2
      by_cases heq : k = wi
      · subst heq; exact hfullEq
      · exact hprev k hk (by omega) hk2
    · rename_i hnotfull
      have hne : words[wi] ≠ BitVec.allOnes 64 := by
        intro heq; apply hnotfull; exact beq_iff_eq.mpr heq
      have ⟨hb, hzero, hmin⟩ := word_ctz64_of_not_full hne
      injection h with hpair
      injection hpair with hfid hwords'
      refine ⟨wi, hwi, word_ctz64 (~~~words[wi]), Nat.le_refl _, hb, hfid.symm, hzero,
              fun k _ hk1 hk2 => by omega, hmin, hwords'.symm⟩

private theorem div64_lt_words (f n : Nat) (h : f < n) : f / 64 < (n + 63) / 64 := by
  omega

private theorem div64_mul_add_mod (f : Nat) : (f / 64) * 64 + f % 64 = f := by
  have h := Nat.div_add_mod f 64
  omega

private theorem findFreeAux_unique_min {f : Nat → Bool} {n fid : Nat}
    (hbound : fid < n) (hfree : f fid = false) (hmin : ∀ j, j < fid → f j = true) :
    findFreeAux f 0 n = some fid := by
  cases h : findFreeAux f 0 n with
  | none =>
    have hall := (findFreeAux_none f 0 n).mp h fid (Nat.zero_le _) (by omega)
    rw [hfree] at hall; cases hall
  | some k =>
    have ⟨_, hklt, hkfree, hkmin⟩ := findFreeAux_some h
    have hkeq : k = fid := by
      by_cases h1 : k < fid
      · have := hmin k h1; rw [hkfree] at this; cases this
      · by_cases h2 : fid < k
        · have := hkmin fid (Nat.zero_le _) h2; rw [hfree] at this; cases this
        · omega
    rw [hkeq]

/-- Multi-word 64-bit `word_bitmap_alloc` returns `none` iff the abstract `frame_alloc`
    returns `none` (even when `total_frames % 64 ≠ 0`, because tail padding bits are `1`). -/
theorem word_bitmap_alloc_none_iff {words : Array (BitVec 64)} {bm : FrameBitmap}
    (href : WordBitmapRefines words bm) :
    word_bitmap_alloc words = none ↔ frame_alloc bm = none := by
  rcases href with ⟨hsize, hbits⟩
  unfold word_bitmap_alloc
  rw [wordBitmapAllocAux_none_iff words 0 words.size (Nat.zero_add _)]
  constructor
  · intro hall
    unfold frame_alloc find_free
    have hnone : findFreeAux bm.bits 0 bm.total_frames = none := by
      rw [findFreeAux_none]
      intro f _ hflt
      have hflt' : f < bm.total_frames := by omega
      have hwi : f / 64 < words.size := by rw [hsize]; exact div64_lt_words f bm.total_frames hflt'
      have hb : f % 64 < 64 := Nat.mod_lt f (by decide)
      have hw := hbits (f / 64) hwi (f % 64) hb
      rw [div64_mul_add_mod f] at hw
      simp only [hflt', ↓reduceIte] at hw
      rw [hall (f / 64) hwi (Nat.zero_le _), BitVec.getLsbD_allOnes] at hw
      simp only [hb, decide_true] at hw
      exact hw.symm
    rw [hnone]
  · intro hnone j hj _
    have hfn : find_free bm = none := by
      unfold frame_alloc at hnone
      cases hf : find_free bm with
      | none => rfl
      | some fid => rw [hf] at hnone; cases hnone
    have hall_bm := (findFreeAux_none bm.bits 0 bm.total_frames).mp hfn
    apply BitVec.eq_of_getLsbD_eq
    intro b hb
    rw [BitVec.getLsbD_allOnes]
    simp only [hb, decide_true]
    rw [hbits j hj b hb]
    by_cases hlt : j * 64 + b < bm.total_frames
    · simp only [hlt, ↓reduceIte]
      exact hall_bm (j * 64 + b) (Nat.zero_le _) (by omega)
    · simp [hlt]

/-- Full multi-word commutation theorem for `word_bitmap_alloc`:
    whenever `word_bitmap_alloc words = some (fid, words')`, `fid` is strictly in range
    `< bm.total_frames` (tail padding bits are never returned), equals the exact lowest free
    frame chosen by `frame_alloc bm = some (fid, bm')`, and `words'` refines `bm'`. -/
theorem word_bitmap_alloc_refines {words words' : Array (BitVec 64)} {bm : FrameBitmap}
    {fid : FrameId}
    (href : WordBitmapRefines words bm)
    (halloc : word_bitmap_alloc words = some (fid, words')) :
    fid < bm.total_frames ∧
    ∃ bm', frame_alloc bm = some (fid, bm') ∧ WordBitmapRefines words' bm' := by
  rcases href with ⟨hsize, hbits⟩
  rcases wordBitmapAllocAux_some (Nat.zero_add words.size) halloc with
    ⟨wj, hwj, b, _, hb, hfid, hzero, hprev, hmin, hset⟩
  have hbit_eq := hbits wj hwj b hb
  rw [hzero] at hbit_eq
  have hfid_lt : fid < bm.total_frames := by
    rw [hfid]
    by_cases hlt : wj * 64 + b < bm.total_frames
    · exact hlt
    · simp only [hlt, ↓reduceIte] at hbit_eq
      cases hbit_eq
  have hbm_free : bm.bits fid = false := by
    rw [hfid] at hfid_lt ⊢
    simp only [hfid_lt, ↓reduceIte] at hbit_eq
    exact hbit_eq.symm
  have hbm_min : ∀ j, j < fid → bm.bits j = true := by
    intro j hj
    have hj_lt : j < bm.total_frames := Nat.lt_trans hj hfid_lt
    have hkw : j / 64 < words.size := by rw [hsize]; exact div64_lt_words j bm.total_frames hj_lt
    have hkb : j % 64 < 64 := Nat.mod_lt j (by decide)
    have hjb := hbits (j / 64) hkw (j % 64) hkb
    rw [div64_mul_add_mod j] at hjb
    simp only [hj_lt, ↓reduceIte] at hjb
    have hmul_j := div64_mul_add_mod j
    have hj_nat : (j : Nat) < wj * 64 + b := by rw [← hfid]; exact hj
    by_cases hdiv : j / 64 < wj
    · rw [hprev (j / 64) hkw (Nat.zero_le _) hdiv, BitVec.getLsbD_allOnes] at hjb
      simp only [hkb, decide_true] at hjb
      exact hjb.symm
    · have h2 : (wj * 64 + b) / 64 = wj := by omega
      have h1 : j / 64 ≤ wj := by
        have hle := Nat.div_le_div_right (c := 64) (Nat.le_of_lt hj_nat)
        rw [h2] at hle
        exact hle
      have hdeq : j / 64 = wj := Nat.le_antisymm h1 (Nat.le_of_not_lt hdiv)
      have hblt : j % 64 < b := by
        have hmul2 : j / 64 * 64 + j % 64 = j := div64_mul_add_mod j
        rw [hdeq] at hmul2
        rw [← hmul2] at hj_nat
        exact Nat.lt_of_add_lt_add_left hj_nat
      have hjb2 : words[wj].getLsbD (j % 64) = bm.bits j := by
        simpa [hdeq] using hjb
      rw [hmin (j % 64) hblt] at hjb2
      exact hjb2.symm
  have hfind : find_free bm = some fid := findFreeAux_unique_min hfid_lt hbm_free hbm_min
  let bm' : FrameBitmap := {
    total_frames := bm.total_frames
    bits := fun i => if i == fid then true else bm.bits i
    free_cnt := bm.free_cnt - 1
  }
  refine ⟨hfid_lt, bm', ?_, ?_⟩
  · unfold frame_alloc
    rw [hfind]
  · subst hset
    refine ⟨?_, ?_⟩
    · simp [hsize, bm']
    · intro wi hwi' bi hbi
      have hwi : wi < words.size := by simp at hwi'; exact hwi'
      by_cases heq_w : wi = wj
      · subst heq_w
        rw [Array.getElem_set_self]
        by_cases heq_b : bi = b
        · subst heq_b
          rw [(word_set_bit_spec words[wi] hb).1]
          have hlt : wi * 64 + bi < bm.total_frames := by rw [← hfid]; exact hfid_lt
          simp [bm', hlt, hfid]
        · rw [(word_set_bit_spec words[wi] hb).2 bi hbi heq_b, hbits wi hwi bi hbi]
          have hne_f : wi * 64 + bi ≠ fid := by omega
          have hbeq : (wi * 64 + bi == fid) = false := beq_false_of_ne hne_f
          by_cases hlt : wi * 64 + bi < bm.total_frames
          · simp [bm', hlt, hbeq]
          · simp [bm', hlt]
      · rw [Array.getElem_set_ne (pj := hwi) (h := Ne.symm heq_w), hbits wi hwi bi hbi]
        have hne_f : wi * 64 + bi ≠ fid := by omega
        have hbeq : (wi * 64 + bi == fid) = false := beq_false_of_ne hne_f
        by_cases hlt : wi * 64 + bi < bm.total_frames
        · simp [bm', hlt, hbeq]
        · simp [bm', hlt]

/-- Full multi-word commutation theorem for `word_bitmap_free`:
    exact none/some equivalence and refinement preservation with `frame_free`. -/
theorem word_bitmap_free_refines {words : Array (BitVec 64)} {bm : FrameBitmap} {fid : FrameId}
    (href : WordBitmapRefines words bm) :
    (word_bitmap_free words bm.total_frames fid = none ↔ frame_free bm fid = none) ∧
    (∀ words', word_bitmap_free words bm.total_frames fid = some words' →
      ∃ bm', frame_free bm fid = some bm' ∧ WordBitmapRefines words' bm') := by
  rcases href with ⟨hsize, hbits⟩
  have hmain :
      (frame_is_allocated bm fid = false →
        word_bitmap_free words bm.total_frames fid = none ∧ frame_free bm fid = none) ∧
      (frame_is_allocated bm fid = true →
        ∃ words' bm',
          word_bitmap_free words bm.total_frames fid = some words' ∧
          frame_free bm fid = some bm' ∧
          WordBitmapRefines words' bm') := by
    constructor
    · intro hnot
      have hff : frame_free bm fid = none := by simp [frame_free, hnot]
      refine ⟨?_, hff⟩
      unfold word_bitmap_free
      by_cases hlt : fid < bm.total_frames
      · have hwi : fid / 64 < words.size := by rw [hsize]; exact div64_lt_words fid bm.total_frames hlt
        have hb : fid % 64 < 64 := Nat.mod_lt fid (by decide)
        have hw := hbits (fid / 64) hwi (fid % 64) hb
        rw [div64_mul_add_mod fid] at hw
        simp only [hlt, ↓reduceIte] at hw
        unfold frame_is_allocated at hnot
        simp only [hlt, decide_true, Bool.true_and] at hnot
        rw [hnot] at hw
        simp [hlt, hwi, hw]
      · simp [hlt]
    · intro halloc
      unfold frame_is_allocated at halloc
      simp only [Bool.and_eq_true, decide_eq_true_eq] at halloc
      rcases halloc with ⟨hlt, hbit⟩
      have hwi : fid / 64 < words.size := by rw [hsize]; exact div64_lt_words fid bm.total_frames hlt
      have hb : fid % 64 < 64 := Nat.mod_lt fid (by decide)
      have hmul := div64_mul_add_mod fid
      have hw := hbits (fid / 64) hwi (fid % 64) hb
      rw [hmul] at hw
      simp only [hlt, ↓reduceIte, hbit] at hw
      let words' := words.set (fid / 64) (word_clear_bit words[fid / 64] (fid % 64)) hwi
      let bm' : FrameBitmap := {
        total_frames := bm.total_frames
        bits := fun i => if i == fid then false else bm.bits i
        free_cnt := bm.free_cnt + 1
      }
      refine ⟨words', bm', ?_, ?_, ?_⟩
      · simp [word_bitmap_free, hlt, hwi, hw, words']
      · simp [frame_free, frame_is_allocated, hlt, hbit, bm']
      · refine ⟨?_, ?_⟩
        · simp [words', bm', hsize]
        · intro wi hwi' bi hbi
          have hwi0 : wi < words.size := by simp [words'] at hwi'; exact hwi'
          dsimp only [words']
          by_cases heq_w : wi = fid / 64
          · subst heq_w
            rw [Array.getElem_set_self]
            by_cases heq_b : bi = fid % 64
            · subst heq_b
              rw [(word_clear_bit_spec words[fid / 64] hb).1, hmul]
              simp [bm', hlt]
            · rw [(word_clear_bit_spec words[fid / 64] hb).2 bi hbi heq_b, hbits (fid / 64) hwi bi hbi]
              have hne_f : (fid / 64) * 64 + bi ≠ fid := by
                intro heq
                have heq2 : (fid / 64) * 64 + bi = (fid / 64) * 64 + fid % 64 := heq.trans hmul.symm
                exact heq_b (Nat.add_left_cancel heq2)
              have hbeq : ((fid / 64) * 64 + bi == fid) = false := beq_false_of_ne hne_f
              by_cases hlt2 : (fid / 64) * 64 + bi < bm.total_frames
              · simp [bm', hlt2, hbeq]
              · simp [bm', hlt2]
          · rw [Array.getElem_set_ne (pj := hwi0) (h := Ne.symm heq_w), hbits wi hwi0 bi hbi]
            have hne_f : wi * 64 + bi ≠ fid := by
              intro heq; apply heq_w; omega
            have hbeq : (wi * 64 + bi == fid) = false := beq_false_of_ne hne_f
            by_cases hlt2 : wi * 64 + bi < bm.total_frames
            · simp [bm', hlt2, hbeq]
            · simp [bm', hlt2]
  constructor
  · cases hfa : frame_is_allocated bm fid
    · have ⟨h1, h2⟩ := hmain.1 hfa
      simp [h1, h2]
    · rcases hmain.2 hfa with ⟨w', b', hw', hb', _⟩
      simp [hw', hb']
  · intro words' hw'
    cases hfa : frame_is_allocated bm fid
    · have ⟨h1, _⟩ := hmain.1 hfa
      rw [h1] at hw'; cases hw'
    · rcases hmain.2 hfa with ⟨w', b', hw0, hb0, href'⟩
      rw [hw0] at hw'
      injection hw' with heq
      subst heq
      exact ⟨b', hb0, href'⟩

/-- Concrete partial-tail-word witness (`total_frames = 3`, single 64-bit word with bits `3..63`
    padded to `1`): allocates exact frames `0, 1, 2`, rejects the 4th allocation (`none`, never
    returning out-of-range frame `3`), rejects double-free, and reallocates freed frame `1`. -/
theorem word_bitmap_partial_tail_witness :
    let w0 := emptyWordBitmap 3
    let w1 := #[BitVec.allOnes 64 <<< 3 ||| 1#64]
    let w2 := #[BitVec.allOnes 64 <<< 3 ||| 3#64]
    let w3 := #[BitVec.allOnes 64]
    let w4 := #[BitVec.allOnes 64 &&& ~~~2#64]
    word_bitmap_alloc w0 = some (0, w1) ∧
    word_bitmap_alloc w1 = some (1, w2) ∧
    word_bitmap_alloc w2 = some (2, w3) ∧
    word_bitmap_alloc w3 = none ∧
    word_bitmap_free w3 3 3 = none ∧
    word_bitmap_free w3 3 1 = some w4 ∧
    word_bitmap_free w4 3 1 = none ∧
    word_bitmap_alloc w4 = some (1, w3) :=
  ⟨by decide, by decide, by decide, by decide, by decide, by decide, by decide, by decide⟩

end AlienOS
