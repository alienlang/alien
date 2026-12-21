-- @alien-proof: design-spec
-- Abstract zero-copy ownership page-transfer theorems (T4) proved over pinned AlienOSModel (zero concrete constants of its own; refined by extracted UnifiedRefinementProofs.lean).
/-
  MovePageProofs.lean -- Machine-Checked Proofs for T4: Zero-Copy Ownership Exclusivity
  (`!T` Page Transfer & MOVED Tombstones) (Init-only Lean 4)

  Proves (0 sorry, 0 axiom, 0 native_decide, 0 bv_decide):
    - Ownership exclusivity: under `PageInv`, every mapped user physical frame is accessible
      (and in particular writable) by AT MOST ONE live domain at any instant.
    - W^X enforcement: no mapped PTE is simultaneously writable and executable.
    - `move_page src dst p`:
        * Preserves `PageInv`
        * Installs the `.moved` tombstone in `src`'s PTE (`domain_can_access s' src p = false`)
        * Guarantees `src` reading OR writing `p` deterministically produces `.errMoved` (`ERR_MOVED`)
        * Transfers exclusive ownership and access to `dst`
        * Prevents double-move by `src` and preserves every other frame `q != p`
        * Matches the 64-bit hardware `PteWord` tombstone encoding (`pte_moved = true`, `pte_present = false`)
    - `map_page`, `unmap_page`, and `revoke_domain` all preserve `PageInv`, and `revoke_domain`
      strips all page access and reclaims all frames owned by the killed domain without disturbing
      live sibling domains.
-/

import AlienOSModel
import CapProofs

namespace AlienOS

/-! ## Core Exclusivity & W^X Consequences of `PageInv` -/

theorem initPageState_inv (n : Nat) (live : DomId → Bool) :
    PageInv (initPageState n live) := by
  refine ⟨fun _ _ => rfl, ?_, ?_⟩
  · intro _ _ _ _ h; cases h
  · intro _ _ h; cases h

theorem page_access_implies_owner {s : PageState} {d : DomId} {p : FrameId}
    (hinv : PageInv s) (hacc : domain_can_access s d p = true) :
    s.dom_live d = true ∧ s.owner p = .owned d := by
  unfold domain_can_access at hacc
  simp only [Bool.and_eq_true] at hacc
  cases hpte : s.ptes d p with
  | unmapped => rw [hpte] at hacc; cases hacc.2
  | moved => rw [hpte] at hacc; cases hacc.2
  | mapped w x =>
    have ⟨hlive, hown, _⟩ := hinv.2.1 d p w x hpte
    exact ⟨hlive, hown⟩

theorem page_access_exclusive {s : PageState} {d1 d2 : DomId} {p : FrameId}
    (hinv : PageInv s)
    (h1 : domain_can_access s d1 p = true)
    (h2 : domain_can_access s d2 p = true) :
    d1 = d2 := by
  have ⟨_, ho1⟩ := page_access_implies_owner hinv h1
  have ⟨_, ho2⟩ := page_access_implies_owner hinv h2
  rw [ho1] at ho2
  injection ho2

theorem page_write_implies_access {s : PageState} {d : DomId} {p : FrameId}
    (hw : domain_can_write s d p = true) :
    domain_can_access s d p = true := by
  unfold domain_can_write at hw
  unfold domain_can_access
  simp only [Bool.and_eq_true] at hw ⊢
  refine ⟨hw.1, ?_⟩
  cases hpte : s.ptes d p with
  | unmapped => rw [hpte] at hw; cases hw.2
  | moved => rw [hpte] at hw; cases hw.2
  | mapped w x => rfl

theorem page_write_exclusive {s : PageState} {d1 d2 : DomId} {p : FrameId}
    (hinv : PageInv s)
    (h1 : domain_can_write s d1 p = true)
    (h2 : domain_can_write s d2 p = true) :
    d1 = d2 :=
  page_access_exclusive hinv (page_write_implies_access h1) (page_write_implies_access h2)

theorem page_wx_invariant {s : PageState} {d : DomId} {p : FrameId} {w x : Bool}
    (hinv : PageInv s) (hpte : s.ptes d p = .mapped w x) :
    !(w && x) = true :=
  (hinv.2.1 d p w x hpte).2.2

theorem page_dead_domain_no_access {s : PageState} {d : DomId} {p : FrameId}
    (hdead : s.dom_live d = false) :
    domain_can_access s d p = false ∧
    domain_can_write s d p = false ∧
    (∀ is_write, access_page s d p is_write = .errFaulted) := by
  refine ⟨?_, ?_, ?_⟩
  · simp [domain_can_access, hdead]
  · simp [domain_can_write, hdead]
  · intro is_write; simp [access_page, hdead]

theorem page_free_no_domain_access {s : PageState} {p : FrameId}
    (hinv : PageInv s) (hfree : s.owner p = .free) (d : DomId) :
    domain_can_access s d p = false := by
  cases h : domain_can_access s d p
  · rfl
  · have ⟨_, hown⟩ := page_access_implies_owner hinv h
    rw [hfree] at hown
    cases hown

/-! ## `map_page` Invariant Preservation & Rejection Properties -/

theorem map_page_rejects_rwx (s : PageState) (d : DomId) (p : FrameId) :
    map_page s d p true true = none := by
  simp [map_page]

theorem map_page_rejects_owned {s : PageState} {d d0 : DomId} {p : FrameId} {w x : Bool}
    (hown : s.owner p = .owned d0) :
    map_page s d p w x = none := by
  simp [map_page, hown]

theorem map_page_preserves_inv {s s' : PageState} {d : DomId} {p : FrameId} {w x : Bool}
    (hinv : PageInv s) (h : map_page s d p w x = some s') :
    PageInv s' ∧
    s'.owner p = .owned d ∧
    domain_can_access s' d p = true ∧
    (∀ d', domain_can_access s' d' p = true → d' = d) ∧
    (∀ f, f ≠ p → s'.owner f = s.owner f) := by
  unfold map_page at h
  split at h
  · rename_i hcond
    injection h with hs'
    subst hs'
    simp only [Bool.and_eq_true, decide_eq_true_eq, beq_iff_eq] at hcond
    have hlive : s.dom_live d = true := hcond.1.1.1
    have hlt : p < s.total_frames := hcond.1.1.2
    have hfree : s.owner p = .free := hcond.1.2
    have hwx : !(w && x) = true := hcond.2
    have hinv' : PageInv
        { s with
          owner := fun f => if f == p then .owned d else s.owner f
          ptes := fun d' f => if d' == d && f == p then .mapped w x else s.ptes d' f } := by
      refine ⟨?_, ?_, ?_⟩
      · intro f hf
        have hne : (f == p) = false := beq_false_of_ne (Nat.ne_of_gt (Nat.lt_of_lt_of_le hlt hf))
        simp only [hne, Bool.false_eq_true, ↓reduceIte]
        exact hinv.1 f hf
      · intro d' f w' x' hpte
        dsimp only at hpte ⊢
        by_cases hhit : d' == d && f == p
        · simp only [hhit, ↓reduceIte, PteEntry.mapped.injEq] at hpte
          have ⟨hd', hf'⟩ := Bool.and_eq_true_iff.mp hhit
          have hdEq : d' = d := eq_of_beq hd'
          have hfEq : f = p := eq_of_beq hf'
          subst hdEq; subst hfEq
          rw [← hpte.1, ← hpte.2]
          exact ⟨hlive, by simp, hwx⟩
        · simp only [hhit, Bool.false_eq_true, ↓reduceIte] at hpte
          have ⟨hl, ho, hwx0⟩ := hinv.2.1 d' f w' x' hpte
          have hfp : f ≠ p := by
            intro heq; subst heq; rw [hfree] at ho; cases ho
          have hne : (f == p) = false := beq_false_of_ne hfp
          exact ⟨hl, by simp [hne, ho], hwx0⟩
      · intro f d' hown
        dsimp only at hown ⊢
        by_cases hfp : f == p
        · simp only [hfp, ↓reduceIte, FrameOwner.owned.injEq] at hown
          have hfEq : f = p := eq_of_beq hfp
          subst hfEq; subst hown
          exact ⟨hlive, hlt, w, x, by simp⟩
        · simp only [hfp, Bool.false_eq_true, ↓reduceIte] at hown
          have ⟨hl, hflt, w0, x0, hpte0⟩ := hinv.2.2 f d' hown
          exact ⟨hl, hflt, w0, x0, by simp [hfp, hpte0]⟩
    have hacc : domain_can_access
        { s with
          owner := fun f => if f == p then .owned d else s.owner f
          ptes := fun d' f => if d' == d && f == p then .mapped w x else s.ptes d' f } d p = true := by
      simp [domain_can_access, hlive]
    refine ⟨hinv', by simp, hacc, ?_, ?_⟩
    · intro d' hd'
      exact page_access_exclusive hinv' hd' hacc
    · intro f hf
      have hne : (f == p) = false := beq_false_of_ne hf
      simp [hne]
  · cases h

/-! ## T4: `move_page` Zero-Copy Ownership Transfer & `MOVED` Tombstone Proofs -/

theorem move_page_rejects_self (s : PageState) (d : DomId) (p : FrameId) :
    move_page s d d p = none := by
  simp [move_page]

theorem move_page_rejects_non_owner {s : PageState} {src dst : DomId} {p : FrameId}
    (hne : s.owner p ≠ .owned src) :
    move_page s src dst p = none := by
  have hbeq : (s.owner p == .owned src) = false := beq_false_of_ne hne
  simp [move_page, hbeq]

theorem move_page_post {s s' : PageState} {src dst : DomId} {p : FrameId}
    (h : move_page s src dst p = some s') :
    src ≠ dst ∧
    s.dom_live src = true ∧
    s.dom_live dst = true ∧
    p < s.total_frames ∧
    s.owner p = .owned src ∧
    s'.dom_live = s.dom_live ∧
    s'.total_frames = s.total_frames ∧
    s'.owner p = .owned dst ∧
    s'.ptes src p = .moved ∧
    (∃ w x, s.ptes src p = .mapped w x ∧ s'.ptes dst p = .mapped w x) ∧
    (∀ q, q ≠ p → s'.owner q = s.owner q ∧ ∀ d, s'.ptes d q = s.ptes d q) := by
  unfold move_page at h
  split at h
  · rename_i hcond
    simp only [Bool.and_eq_true, bne_iff_ne, ne_eq, decide_eq_true_eq, beq_iff_eq] at hcond
    cases hpte : s.ptes src p with
    | unmapped => rw [hpte] at h; cases h
    | moved => rw [hpte] at h; cases h
    | mapped w x =>
      rw [hpte] at h
      injection h with hs'
      subst hs'
      have hneSD : src ≠ dst := hcond.1.1.1.1
      have hds : (dst == src) = false := beq_false_of_ne (Ne.symm hneSD)
      refine ⟨hneSD, hcond.1.1.1.2, hcond.1.1.2, hcond.1.2, hcond.2, rfl, rfl,
              by simp, by simp, ⟨w, x, rfl, by simp [hds]⟩, ?_⟩
      intro q hq
      have hqp : (q == p) = false := beq_false_of_ne hq
      exact ⟨by simp [hqp], fun d => by simp [hqp]⟩
  · cases h

theorem move_page_preserves_inv {s s' : PageState} {src dst : DomId} {p : FrameId}
    (hinv : PageInv s) (h : move_page s src dst p = some s') :
    PageInv s' := by
  unfold move_page at h
  split at h
  · rename_i hcond
    simp only [Bool.and_eq_true, bne_iff_ne, ne_eq, decide_eq_true_eq, beq_iff_eq] at hcond
    cases hpte : s.ptes src p with
    | unmapped => rw [hpte] at h; cases h
    | moved => rw [hpte] at h; cases h
    | mapped w x =>
      rw [hpte] at h
      injection h with hs'
      subst hs'
      have hneSD : src ≠ dst := hcond.1.1.1.1
      have hliveSrc : s.dom_live src = true := hcond.1.1.1.2
      have hliveDst : s.dom_live dst = true := hcond.1.1.2
      have hlt : p < s.total_frames := hcond.1.2
      have hownSrc : s.owner p = .owned src := hcond.2
      have hwx : !(w && x) = true := (hinv.2.1 src p w x hpte).2.2
      have hds : (dst == src) = false := beq_false_of_ne (Ne.symm hneSD)
      refine ⟨?_, ?_, ?_⟩
      · intro f hf
        have hne : (f == p) = false := beq_false_of_ne (Nat.ne_of_gt (Nat.lt_of_lt_of_le hlt hf))
        simp only [hne, Bool.false_eq_true, ↓reduceIte]
        exact hinv.1 f hf
      · intro d' f w' x' hpte'
        dsimp only at hpte' ⊢
        by_cases hfp : f == p
        · have hfEq : f = p := eq_of_beq hfp
          subst hfEq
          simp only [beq_self_eq_true, ↓reduceIte] at hpte' ⊢
          by_cases hdSrc : d' == src
          · simp only [hdSrc, ↓reduceIte] at hpte'; cases hpte'
          · by_cases hdDst : d' == dst
            · simp only [hdSrc, Bool.false_eq_true, ↓reduceIte, hdDst, PteEntry.mapped.injEq] at hpte'
              have hdEq : d' = dst := eq_of_beq hdDst
              subst hdEq
              rw [← hpte'.1, ← hpte'.2]
              exact ⟨hliveDst, rfl, hwx⟩
            · simp only [hdSrc, hdDst, Bool.false_eq_true, ↓reduceIte] at hpte'
              have ⟨_, hownD', _⟩ := hinv.2.1 d' f w' x' hpte'
              rw [hownSrc] at hownD'
              injection hownD' with hEq
              exact False.elim (hdSrc (by simp [hEq]))
        · simp only [hfp, Bool.false_eq_true, ↓reduceIte] at hpte' ⊢
          exact hinv.2.1 d' f w' x' hpte'
      · intro f d' hown'
        dsimp only at hown' ⊢
        by_cases hfp : f == p
        · have hfEq : f = p := eq_of_beq hfp
          subst hfEq
          simp only [beq_self_eq_true, ↓reduceIte, FrameOwner.owned.injEq] at hown'
          subst hown'
          exact ⟨hliveDst, hlt, w, x, by simp [hds]⟩
        · simp only [hfp, Bool.false_eq_true, ↓reduceIte] at hown' ⊢
          exact hinv.2.2 f d' hown'
  · cases h

theorem move_page_src_tombstone_and_err_moved {s s' : PageState} {src dst : DomId} {p : FrameId}
    (h : move_page s src dst p = some s') :
    s'.ptes src p = .moved ∧
    domain_can_access s' src p = false ∧
    domain_can_write s' src p = false ∧
    (∀ is_write : Bool, access_page s' src p is_write = .errMoved) := by
  have ⟨_, hliveSrc, _, _, _, hliveEq, _, _, htomb, _, _⟩ := move_page_post h
  have hliveSrc' : s'.dom_live src = true := by rw [hliveEq]; exact hliveSrc
  refine ⟨htomb, ?_, ?_, ?_⟩
  · simp [domain_can_access, htomb]
  · simp [domain_can_write, htomb]
  · intro is_write
    simp [access_page, hliveSrc', htomb]

theorem move_page_dst_exclusive {s s' : PageState} {src dst : DomId} {p : FrameId}
    (hinv : PageInv s) (h : move_page s src dst p = some s') :
    domain_can_access s' dst p = true ∧
    s'.owner p = .owned dst ∧
    (∀ d, domain_can_access s' d p = true → d = dst) := by
  have hinv' := move_page_preserves_inv hinv h
  have ⟨_, _, hliveDst, _, _, hliveEq, _, hownDst, _, ⟨w, x, _, hdstPte⟩, _⟩ := move_page_post h
  have hliveDst' : s'.dom_live dst = true := by rw [hliveEq]; exact hliveDst
  have haccDst : domain_can_access s' dst p = true := by
    simp [domain_can_access, hliveDst', hdstPte]
  exact ⟨haccDst, hownDst, fun d hd => page_access_exclusive hinv' hd haccDst⟩

theorem move_page_double_move_fails {s s' : PageState} {src dst dst2 : DomId} {p : FrameId}
    (h : move_page s src dst p = some s') :
    move_page s' src dst2 p = none := by
  have ⟨hne, _, _, _, _, _, _, hownDst, _, _, _⟩ := move_page_post h
  apply move_page_rejects_non_owner
  rw [hownDst]
  intro heq
  injection heq with hEq
  exact hne hEq.symm

theorem move_page_hw_pte_tombstone {s s' : PageState} {src dst : DomId} {p : FrameId}
    (pfn : Pfn) (user : Bool) (h : move_page s src dst p = some s') :
    let w := pteEntryToWord pfn user (s'.ptes src p)
    pte_moved w = true ∧
    pte_present w = false ∧
    pte_writable w = false ∧
    pte_nx w = true ∧
    pte_canonical w = true := by
  have ⟨htomb, _, _, _⟩ := move_page_src_tombstone_and_err_moved h
  simp [htomb, pteEntryToWord, pte_mk_moved_properties]

/-! ## Voluntary `unmap_page` & `revoke_domain` Invariant Preservation -/

/-- Voluntary `unmap_page` clears `d`'s PTE to `.unmapped` (producing `.errUnmapped`, distinct
    from `.moved` / `.errMoved` which is reserved strictly for linear `move_page` ownership
    transfer), releases ownership, and preserves `PageInv`. -/
theorem unmap_page_preserves_inv {s s' : PageState} {d : DomId} {p : FrameId}
    (hinv : PageInv s) (h : unmap_page s d p = some s') :
    PageInv s' ∧
    s'.owner p = .free ∧
    s'.ptes d p = .unmapped ∧
    (∀ d', domain_can_access s' d' p = false) ∧
    (∀ is_write, access_page s' d p is_write = .errUnmapped) ∧
    (∀ f, f ≠ p → s'.owner f = s.owner f) := by
  unfold unmap_page at h
  split at h
  · rename_i hcond
    injection h with hs'
    subst hs'
    simp only [Bool.and_eq_true, decide_eq_true_eq, beq_iff_eq] at hcond
    have hlive : s.dom_live d = true := hcond.1.1
    have hownP : s.owner p = .owned d := hcond.2
    have hinv' : PageInv
        { s with
          owner := fun f => if f == p then .free else s.owner f
          ptes := fun d' f => if d' == d && f == p then .unmapped else s.ptes d' f } := by
      refine ⟨?_, ?_, ?_⟩
      · intro f hf
        by_cases hfp : f == p
        · simp [hfp]
        · simp [hfp, hinv.1 f hf]
      · intro d' f w' x' hpte
        dsimp only at hpte ⊢
        by_cases hhit : d' == d && f == p
        · simp only [hhit, ↓reduceIte] at hpte; cases hpte
        · simp only [hhit, Bool.false_eq_true, ↓reduceIte] at hpte
          have ⟨hl, ho, hwx⟩ := hinv.2.1 d' f w' x' hpte
          have hfp : f ≠ p := by
            intro heq; subst heq
            rw [hownP] at ho
            injection ho with hdEq
            exact False.elim (hhit (by simp [hdEq]))
          have hne : (f == p) = false := beq_false_of_ne hfp
          exact ⟨hl, by simp [hne, ho], hwx⟩
      · intro f d' hown'
        dsimp only at hown' ⊢
        by_cases hfp : f == p
        · simp only [hfp, ↓reduceIte] at hown'; cases hown'
        · simp only [hfp, Bool.false_eq_true, ↓reduceIte] at hown'
          have ⟨hl, hflt, w0, x0, hpte0⟩ := hinv.2.2 f d' hown'
          exact ⟨hl, hflt, w0, x0, by simp [hfp, hpte0]⟩
    refine ⟨hinv', by simp, by simp, fun d' => page_free_no_domain_access hinv' (by simp) d', ?_, ?_⟩
    · intro is_write; simp [access_page, hlive]
    · intro f hf
      have hne : (f == p) = false := beq_false_of_ne hf
      simp [hne]
  · cases h

theorem unmap_page_hw_pte_unmapped {s s' : PageState} {d : DomId} {p : FrameId}
    (pfn : Pfn) (user : Bool) (hinv : PageInv s) (h : unmap_page s d p = some s') :
    let w := pteEntryToWord pfn user (s'.ptes d p)
    pte_present w = false ∧
    pte_moved w = false ∧
    pte_canonical w = true ∧
    (∀ ww wx, pte_check_hw w ww wx = false) := by
  have ⟨_, _, hunm, _, _, _⟩ := unmap_page_preserves_inv hinv h
  simp [hunm, pteEntryToWord, pte_present_pack, pte_moved_pack, pte_pack_canonical, pte_check_hw]

theorem revoke_domain_preserves_inv {s : PageState} (d : DomId) (hinv : PageInv s) :
    PageInv (revoke_domain s d) := by
  unfold revoke_domain
  refine ⟨?_, ?_, ?_⟩
  · intro f hf
    dsimp only
    rw [hinv.1 f hf]
    rfl
  · intro d' f w x hpte
    dsimp only at hpte ⊢
    by_cases hd : d' == d
    · simp only [hd, ↓reduceIte] at hpte; cases hpte
    · simp only [hd, Bool.false_eq_true, ↓reduceIte] at hpte ⊢
      have ⟨hl, ho, hwx⟩ := hinv.2.1 d' f w x hpte
      have hne : d' ≠ d := ne_of_beq_false (Bool.eq_false_iff.mpr hd)
      exact ⟨hl, by simp [ho, hne], hwx⟩
  · intro f d' hown
    dsimp only at hown ⊢
    by_cases hhit : s.owner f == .owned d
    · simp only [hhit, ↓reduceIte] at hown; cases hown
    · simp only [hhit, Bool.false_eq_true, ↓reduceIte] at hown
      have ⟨hl, hflt, w0, x0, hpte0⟩ := hinv.2.2 f d' hown
      have hdNe : d' ≠ d := by
        intro heq; subst heq
        exact hhit (by simp [hown])
      have hbeq : (d' == d) = false := beq_false_of_ne hdNe
      exact ⟨by simp [hbeq, hl], hflt, w0, x0, by simp [hbeq, hpte0]⟩

theorem revoke_domain_isolation (s : PageState) (d : DomId) :
    (revoke_domain s d).dom_live d = false ∧
    (∀ p, (revoke_domain s d).ptes d p = .unmapped) ∧
    (∀ p, domain_can_access (revoke_domain s d) d p = false) ∧
    (∀ p, (revoke_domain s d).owner p ≠ .owned d) ∧
    (∀ d', d' ≠ d → (revoke_domain s d).dom_live d' = s.dom_live d' ∧
      ∀ p, (revoke_domain s d).ptes d' p = s.ptes d' p) := by
  refine ⟨by simp [revoke_domain], fun p => by simp [revoke_domain],
          fun p => by simp [domain_can_access, revoke_domain], ?_, ?_⟩
  · intro p
    unfold revoke_domain
    dsimp only
    by_cases h : s.owner p == .owned d
    · simp [h]
    · simp only [h, Bool.false_eq_true, ↓reduceIte]
      exact ne_of_beq_false (Bool.eq_false_iff.mpr h)
  · intro d' hd'
    exact ⟨by simp [revoke_domain, hd'], fun p => by simp [revoke_domain, hd']⟩

end AlienOS
