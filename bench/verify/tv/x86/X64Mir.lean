/-
  X64Mir.lean -- Clean-room Lean 4.36.0 (Init-only) concrete x86-64 MIR, `SafePrefixTree`,
  verifier-owned `X64HelperAbi`, unified plain-overwrite TC-interval store authorization,
  generalized balanced `FrameState`, provenance-tagged `ProjProcObs` / `flattenFdBytes`,
  heap-parameterized sequenced `AirLauncherObs`, and relocation-aware `X64RuntimeContract`.

  Design inspired by anthropics/rattle (https://github.com/anthropics/rattle, Anthropic PBC,
  Apache-2.0); implemented 100% clean-room from scratch.
  Zero sorry, standard Lean axioms only, Init-only.
-/

import X64Elf

namespace Alien.Tv.X64

/-! ### 1. Lazy `SafePrefixTree` (`O(log K)` Point Writes, `O(1)` Prefix Query & Reset) -/

/-- Static-shape balanced binary tree over `[0, extra_argc_max)` with lazy `.allFalse` subtrees
    and cached `prefixLen` per node. Delivers worst-case `O(log(2 + K))` point writes even
    under adversarial alternating slot-0 rewrites, `O(1)` `gs:[200] := K` publication/call checks,
    and `O(1)` full extra-arg reset via `.allFalse len`. -/
inductive SafePrefixTree where
  | allFalse (len : Nat)
  | leaf     (safe : Bool)
  | node     (len leftLen prefLen : Nat) (l r : SafePrefixTree)
  deriving DecidableEq, Repr

namespace SafePrefixTree

@[inline] def byteSpan : SafePrefixTree → Nat
  | .allFalse n        => n
  | .leaf _            => 1
  | .node n _ _ _ _    => n

@[inline] def prefixLen : SafePrefixTree → Nat
  | .allFalse _        => 0
  | .leaf b            => if b then 1 else 0
  | .node _ _ p _ _    => p

@[inline] def mkNode (l r : SafePrefixTree) : SafePrefixTree :=
  let ln := l.byteSpan
  let rn := r.byteSpan
  let lp := l.prefixLen
  let p  := if lp == ln then ln + r.prefixLen else lp
  .node (ln + rn) ln p l r

/-- `O(1)` full logical reset of all extra-arg slots. -/
@[inline] def reset (len : Nat) : SafePrefixTree := .allFalse len

/-- Point lookup (`O(log K)`). -/
def getSlot : SafePrefixTree → Nat → Bool
  | .allFalse _, _      => false
  | .leaf b, 0          => b
  | .leaf _, _ + 1      => false
  | .node _ ln _ l r, i => if i < ln then l.getSlot i else r.getSlot (i - ln)

/-- Structural well-formedness asserting exact cached `len`, `leftLen`, and `prefixLen`. -/
def wf : SafePrefixTree → Prop
  | .allFalse _ => True
  | .leaf _     => True
  | .node n ln p l r =>
    n = l.byteSpan + r.byteSpan ∧
    ln = l.byteSpan ∧
    p = (if l.prefixLen == l.byteSpan then l.byteSpan + r.prefixLen else l.prefixLen) ∧
    l.wf ∧ r.wf

/-- Structurally recursive helper expanding `.allFalse n` along the single root-to-leaf path for `i` (`O(log n)`, pure kernel-reducible). -/
def setAllFalseAux : Nat → Nat → Nat → SafePrefixTree
  | 0, n, _ => if n ≤ 1 then .leaf true else .allFalse n
  | fuel + 1, n, i =>
    if n ≤ 1 then .leaf true
    else if i < n / 2 then
      mkNode (setAllFalseAux fuel (n / 2) i) (.allFalse (n - n / 2))
    else
      mkNode (.allFalse (n / 2)) (setAllFalseAux fuel (n - n / 2) (i - n / 2))

/-- Point update (`O(log K)` worst-case, expanding `.allFalse` lazily only along the root-to-leaf path; structural recursion for kernel `rfl`/`decide`). -/
def setSlot : SafePrefixTree → Nat → Bool → SafePrefixTree
  | .allFalse n, i, v =>
    if i ≥ n then .allFalse n
    else if !v then .allFalse n
    else setAllFalseAux n n i
  | .leaf b, i, v =>
    if i == 0 then .leaf v else .leaf b
  | .node n ln p l r, i, v =>
    if i ≥ n then .node n ln p l r
    else if i < ln then mkNode (l.setSlot i v) r
    else mkNode l (r.setSlot (i - ln) v)

/-- Build a `SafePrefixTree` over `[0, len)` from a list of initially safe slot indices. -/
def ofIndices (len : Nat) (idxs : List Nat) : SafePrefixTree :=
  idxs.foldl (fun t i => t.setSlot i true) (.allFalse len)

/-- Pointwise subset check (`a ⊆ b`), skipping `.allFalse` subtrees in `O(1)`. -/
def subset : SafePrefixTree → SafePrefixTree → Bool
  | .allFalse _, _ => true
  | .leaf false, _ => true
  | .leaf true, b  => b.getSlot 0
  | .node _ ln _ la ra, .allFalse _ =>
    subset la (.allFalse ln) && subset ra (.allFalse (la.byteSpan + ra.byteSpan - ln))
  | .node _ _ _ la ra, .node _ _ _ lb rb =>
    subset la lb && subset ra rb
  | _, _ => false

theorem prefixLen_le_span (t : SafePrefixTree) (hwf : t.wf) : t.prefixLen ≤ t.byteSpan := by
  induction t with
  | allFalse n => simp [prefixLen]
  | leaf b => cases b <;> simp [prefixLen, byteSpan]
  | node n ln p l r ihl ihr =>
    obtain ⟨hn, _, hp, hwl, hwr⟩ := hwf
    have hl := ihl hwl
    have hr := ihr hwr
    change p ≤ n
    rw [hn, hp]
    split <;> omega

/-- **Proved `SafePrefixTree` prefix soundness (`0 sorry`):**
    every index strictly below `t.prefixLen` is guaranteed `.valSafe` (`t.getSlot i = true`). -/
theorem prefixLen_sound (t : SafePrefixTree) (hwf : t.wf) :
    ∀ i, i < t.prefixLen → t.getSlot i = true := by
  induction t with
  | allFalse n => intro i hi; simp [prefixLen] at hi
  | leaf b =>
    intro i hi
    cases b
    · simp [prefixLen] at hi
    · simp [prefixLen] at hi
      have : i = 0 := by omega
      subst this; rfl
  | node n ln p l r ihl ihr =>
    obtain ⟨hn, hln, hp, hwl, hwr⟩ := hwf
    intro i hi
    change i < p at hi
    rw [hp] at hi
    change (if i < ln then l.getSlot i else r.getSlot (i - ln)) = true
    rw [hln]
    by_cases hFull : (l.prefixLen == l.byteSpan) = true
    · simp only [hFull, ↓reduceIte] at hi
      have hFull' : l.prefixLen = l.byteSpan := by simpa using hFull
      by_cases hlt : i < l.byteSpan
      · simp only [hlt, ↓reduceIte]; exact ihl hwl i (by omega)
      · simp only [hlt, ↓reduceIte]; exact ihr hwr (i - l.byteSpan) (by omega)
    · simp only [hFull, Bool.false_eq_true, ↓reduceIte] at hi
      have hlLe := prefixLen_le_span l hwl
      have hlt : i < l.byteSpan := by omega
      simp only [hlt, ↓reduceIte]
      exact ihl hwl i hi

theorem mkNode_wf (l r : SafePrefixTree) (hl : l.wf) (hr : r.wf) : (mkNode l r).wf :=
  ⟨rfl, rfl, rfl, hl, hr⟩

private theorem setAllFalseAux_span (fuel n i : Nat) (hPos : 0 < n) :
    (setAllFalseAux fuel n i).byteSpan = n := by
  induction fuel generalizing n i with
  | zero =>
    unfold setAllFalseAux
    split
    · have : n = 1 := by omega
      simp [byteSpan, this]
    · rfl
  | succ f ih =>
    unfold setAllFalseAux
    split
    · have : n = 1 := by omega
      simp [byteSpan, this]
    · rename_i hGt1
      split
      · change (setAllFalseAux f (n / 2) i).byteSpan + (n - n / 2) = n
        rw [ih (n / 2) i (by omega)]; omega
      · change n / 2 + (setAllFalseAux f (n - n / 2) (i - n / 2)).byteSpan = n
        rw [ih (n - n / 2) (i - n / 2) (by omega)]; omega

theorem set_allFalse_span (n i : Nat) (v : Bool) : (setSlot (.allFalse n) i v).byteSpan = n := by
  unfold setSlot
  split; · rfl
  · split; · rfl
    · exact setAllFalseAux_span n n i (by omega)

theorem set_span (t : SafePrefixTree) (hwf : t.wf) (i : Nat) (v : Bool) :
    (t.setSlot i v).byteSpan = t.byteSpan := by
  induction t generalizing i with
  | allFalse n => exact set_allFalse_span n i v
  | leaf b => unfold setSlot; split <;> rfl
  | node n ln p l r ihl ihr =>
    obtain ⟨hn, hln, _, hwl, hwr⟩ := hwf
    unfold setSlot
    split; · rfl
    · split
      · change (l.setSlot i v).byteSpan + r.byteSpan = n
        rw [ihl hwl i, hn]
      · change l.byteSpan + (r.setSlot (i - ln) v).byteSpan = n
        rw [ihr hwr (i - ln), hn]

private theorem setAllFalseAux_wf (fuel n i : Nat) : (setAllFalseAux fuel n i).wf := by
  induction fuel generalizing n i with
  | zero => unfold setAllFalseAux; split <;> trivial
  | succ f ih =>
    unfold setAllFalseAux
    split; · trivial
    · split
      · exact mkNode_wf _ _ (ih (n / 2) i) trivial
      · exact mkNode_wf _ _ trivial (ih (n - n / 2) (i - n / 2))

theorem set_allFalse_wf (n i : Nat) (v : Bool) : (setSlot (.allFalse n) i v).wf := by
  unfold setSlot
  split; · trivial
  · split; · trivial
    · exact setAllFalseAux_wf n n i

/-- **Proved `SafePrefixTree.set` well-formedness preservation (`0 sorry`).** -/
theorem set_wf (t : SafePrefixTree) (hwf : t.wf) (i : Nat) (v : Bool) :
    (t.setSlot i v).wf := by
  induction t generalizing i with
  | allFalse n => exact set_allFalse_wf n i v
  | leaf b => unfold setSlot; split <;> trivial
  | node n ln p l r ihl ihr =>
    obtain ⟨hn, hln, hp, hwl, hwr⟩ := hwf
    unfold setSlot
    split
    · exact ⟨hn, hln, hp, hwl, hwr⟩
    · split
      · exact mkNode_wf _ _ (ihl hwl i) hwr
      · exact mkNode_wf _ _ hwl (ihr hwr (i - ln))

private theorem get_setAllFalseAux_same (fuel n i : Nat) (hFuel : n ≤ fuel) (hi : i < n) :
    (setAllFalseAux fuel n i).getSlot i = true := by
  induction fuel generalizing n i with
  | zero => omega
  | succ f ih =>
    unfold setAllFalseAux
    split
    · rename_i hLe1; have : i = 0 := by omega
      subst this; rfl
    · rename_i hGt1
      split
      · rename_i hlt
        change (if i < (setAllFalseAux f (n / 2) i).byteSpan then (setAllFalseAux f (n / 2) i).getSlot i else _) = true
        rw [setAllFalseAux_span f (n / 2) i (by omega)]; simp only [hlt, ↓reduceIte]
        exact ih (n / 2) i (by omega) hlt
      · rename_i hge
        change (if i < n / 2 then _ else (setAllFalseAux f (n - n / 2) (i - n / 2)).getSlot (i - n / 2)) = true
        simp only [hge, ↓reduceIte]
        exact ih (n - n / 2) (i - n / 2) (by omega) (by omega)

theorem get_set_allFalse_same (n i : Nat) (v : Bool) (hi : i < n) :
    (setSlot (.allFalse n) i v).getSlot i = v := by
  cases v
  · unfold setSlot; have hNotGe : ¬ (i ≥ n) := by omega
    simp [hNotGe, getSlot]
  · unfold setSlot
    have hNotGe : ¬ (i ≥ n) := by omega
    simp only [hNotGe, ↓reduceIte, Bool.not_true, Bool.false_eq_true]
    exact get_setAllFalseAux_same n n i (Nat.le_refl n) hi

/-- **Proved `SafePrefixTree` read-after-write same-index correctness (`0 sorry`).** -/
theorem get_set_same (t : SafePrefixTree) (hwf : t.wf) (i : Nat) (v : Bool) (hi : i < t.byteSpan) :
    (t.setSlot i v).getSlot i = v := by
  induction t generalizing i with
  | allFalse n => exact get_set_allFalse_same n i v hi
  | leaf b =>
    have : i = 0 := by simp [byteSpan] at hi; omega
    subst this; simp [setSlot, getSlot]
  | node n ln p l r ihl ihr =>
    obtain ⟨hn, hln, _, hwl, hwr⟩ := hwf
    unfold setSlot
    have hNotGe : ¬ (i ≥ n) := by simp [byteSpan] at hi; omega
    simp only [hNotGe, ↓reduceIte]
    by_cases hlt : i < ln
    · simp only [hlt, ↓reduceIte]
      change (if i < (l.setSlot i v).byteSpan then (l.setSlot i v).getSlot i else _) = v
      rw [set_span l hwl i v, ← hln]; simp only [hlt, ↓reduceIte]
      exact ihl hwl i (by omega)
    · simp only [hlt, ↓reduceIte]
      change (if i < l.byteSpan then _ else (r.setSlot (i - ln) v).getSlot (i - l.byteSpan)) = v
      rw [← hln]; simp only [hlt, ↓reduceIte]
      exact ihr hwr (i - ln) (by simp [byteSpan] at hi; omega)

private theorem get_setAllFalseAux_other (fuel n i j : Nat) (hi : i < n) (hne : j ≠ i) :
    (setAllFalseAux fuel n i).getSlot j = false := by
  induction fuel generalizing n i j with
  | zero =>
    unfold setAllFalseAux
    split
    · cases j
      · exfalso; omega
      · rfl
    · rfl
  | succ f ih =>
    unfold setAllFalseAux
    split
    · cases j
      · exfalso; omega
      · rfl
    · rename_i hGt1
      split
      · rename_i hlt
        change (if j < (setAllFalseAux f (n / 2) i).byteSpan then (setAllFalseAux f (n / 2) i).getSlot j else false) = false
        rw [setAllFalseAux_span f (n / 2) i (by omega)]
        split
        · exact ih (n / 2) i j hlt hne
        · rfl
      · rename_i hge
        change (if j < n / 2 then false else (setAllFalseAux f (n - n / 2) (i - n / 2)).getSlot (j - n / 2)) = false
        split
        · rfl
        · rename_i hjge; exact ih (n - n / 2) (i - n / 2) (j - n / 2) (by omega) (by omega)

theorem get_set_allFalse_other (n i j : Nat) (v : Bool) (hne : j ≠ i) :
    (setSlot (.allFalse n) i v).getSlot j = false := by
  cases v
  · unfold setSlot; split <;> rfl
  · unfold setSlot
    split; · rfl
    · rename_i hNotGe
      simp only [Bool.not_true, Bool.false_eq_true, ↓reduceIte]
      exact get_setAllFalseAux_other n n i j (by omega) hne

/-- **Proved `SafePrefixTree` read-after-write other-index frame correctness (`0 sorry`).** -/
theorem get_set_other (t : SafePrefixTree) (hwf : t.wf) (i j : Nat) (v : Bool) (hne : j ≠ i) :
    (t.setSlot i v).getSlot j = t.getSlot j := by
  induction t generalizing i j with
  | allFalse n => exact get_set_allFalse_other n i j v hne
  | leaf b =>
    unfold setSlot
    split
    · rename_i hi0
      have hi0' : i = 0 := by simpa using hi0
      cases j
      · exact absurd hi0'.symm hne
      · rfl
    · rfl
  | node n ln p l r ihl ihr =>
    obtain ⟨hn, hln, _, hwl, hwr⟩ := hwf
    unfold setSlot
    split; · rfl
    · split
      · rename_i _ hilt
        change (if j < (l.setSlot i v).byteSpan then (l.setSlot i v).getSlot j else r.getSlot (j - (l.setSlot i v).byteSpan)) =
               if j < ln then l.getSlot j else r.getSlot (j - ln)
        rw [set_span l hwl i v, ← hln]
        split
        · exact ihl hwl i j hne
        · rfl
      · rename_i _ hige
        change (if j < l.byteSpan then l.getSlot j else (r.setSlot (i - ln) v).getSlot (j - l.byteSpan)) =
               if j < ln then l.getSlot j else r.getSlot (j - ln)
        rw [← hln]
        split
        · rfl
        · rename_i hjge; exact ihr hwr (i - ln) (j - ln) (by omega)

theorem reset_wf (len : Nat) : (reset len).wf := trivial
theorem reset_prefixLen (len : Nat) : (reset len).prefixLen = 0 := rfl

end SafePrefixTree

/-! ### 2. Verifier-Owned `X64HelperAbi` & Pinned Runtime Registry -/

/-- Per-symbol trap payload specification (`ObsRel` / `OptValRel` alignment). -/
inductive TrapPayloadSpec where
  | none
  | noPayload  (kind : TrapKind)
  | regPayload (kind : TrapKind) (reg : Reg64)
  deriving DecidableEq, Repr

/-- Verifier-owned ABI signature for every grounded runtime helper.
    Note: `clobbersExtraBank` is strictly separated from `mayCollect` (every collecting helper
    and every template helper not proved free of `gs:[200]`/`gs:[512..)` writes sets
    `clobbersExtraBank := true`, requiring `curExtraArgc == 0` at entry and resetting
    `extraSafe := .allFalse extra_argc_max` in `O(1)` on return). -/
structure X64HelperAbi where
  sym               : String
  mayCollect        : Bool
  noReturn          : Bool
  requiresAlign16   : Bool
  clobbersExtraBank : Bool
  trapPayload       : TrapPayloadSpec
  argRegs           : List Reg64
  retRegs           : List Reg64
  clobberRegs       : List Reg64
  deriving DecidableEq, Repr

/-- Closed verifier-owned helper ABI registry.
    Explicitly rejects `rt_err_val` (allocating formatter, `XM28`) and `rt_b_xa_try`
    (callback/unwind helper) fail-closed in H1 v1 by returning `none`. -/
def lookupHelperAbi (sym : String) : Option X64HelperAbi :=
  match sym with
  -- Pinned zero-push assembly write-barrier slow path (`src/xa_comp_mod_tramp.aln:388-405`)
  | "rt_x64_wr_slow" => some
    { sym := sym, mayCollect := false, noReturn := false, requiresAlign16 := false
    , clobbersExtraBank := false, trapPayload := .none
    , argRegs := [Reg64.r10], retRegs := [Reg64.r10], clobberRegs := [Reg64.r10, Reg64.r11] }
  -- Collecting allocator / GC slow paths (`curExtraArgc == 0` required at entry, returns `gs:[200] == 0`)
  | "rt_alloc_slow" | "rt_gc_entry" => some
    { sym := sym, mayCollect := true, noReturn := false, requiresAlign16 := true
    , clobbersExtraBank := true, trapPayload := .none
    , argRegs := [Reg64.rdi], retRegs := [Reg64.rax]
    , clobberRegs := [Reg64.rax, Reg64.rcx, Reg64.rdx, Reg64.rsi, Reg64.rdi, Reg64.r8, Reg64.r9, Reg64.r10, Reg64.r11] }
  -- Non-collecting noreturn payload-less trap stubs (`src/xa_air_rt_core.aln:236-304`)
  | "rt_div_zero"       => some { sym := sym, mayCollect := false, noReturn := true, requiresAlign16 := false, clobbersExtraBank := true, trapPayload := .noPayload .div0,   argRegs := [], retRegs := [], clobberRegs := [] }
  | "rt_prim_oob"       => some { sym := sym, mayCollect := false, noReturn := true, requiresAlign16 := false, clobbersExtraBank := true, trapPayload := .noPayload .bounds, argRegs := [], retRegs := [], clobberRegs := [] }
  | "rt_prim_oob_val"   => some { sym := sym, mayCollect := false, noReturn := true, requiresAlign16 := false, clobbersExtraBank := true, trapPayload := .noPayload .bounds, argRegs := [], retRegs := [], clobberRegs := [] }
  | "rt_err_pair"       => some { sym := sym, mayCollect := false, noReturn := true, requiresAlign16 := false, clobbersExtraBank := true, trapPayload := .noPayload .pair,   argRegs := [], retRegs := [], clobberRegs := [] }
  | "rt_err_pair_val"   => some { sym := sym, mayCollect := false, noReturn := true, requiresAlign16 := false, clobbersExtraBank := true, trapPayload := .noPayload .pair,   argRegs := [], retRegs := [], clobberRegs := [] }
  | "rt_err_type"       => some { sym := sym, mayCollect := false, noReturn := true, requiresAlign16 := false, clobbersExtraBank := true, trapPayload := .noPayload .type,   argRegs := [], retRegs := [], clobberRegs := [] }
  | "rt_err_type_val"   => some { sym := sym, mayCollect := false, noReturn := true, requiresAlign16 := false, clobbersExtraBank := true, trapPayload := .noPayload .type,   argRegs := [], retRegs := [], clobberRegs := [] }
  | "rt_err_not_str_val"=> some { sym := sym, mayCollect := false, noReturn := true, requiresAlign16 := false, clobbersExtraBank := true, trapPayload := .noPayload .type,   argRegs := [], retRegs := [], clobberRegs := [] }
  | "rt_err_not_num_val"=> some { sym := sym, mayCollect := false, noReturn := true, requiresAlign16 := false, clobbersExtraBank := true, trapPayload := .noPayload .type,   argRegs := [], retRegs := [], clobberRegs := [] }
  | "rt_err_str_big_val"=> some { sym := sym, mayCollect := false, noReturn := true, requiresAlign16 := false, clobbersExtraBank := true, trapPayload := .noPayload .cap,    argRegs := [], retRegs := [], clobberRegs := [] }
  | "rt_sb_stack_err"   => some { sym := sym, mayCollect := false, noReturn := true, requiresAlign16 := false, clobbersExtraBank := true, trapPayload := .noPayload .stack,  argRegs := [], retRegs := [], clobberRegs := [] }
  -- Non-collecting noreturn payload-bearing trap stub (`src/xa_be_x64_term.aln:1420-1433`)
  | "rt_err_i64_val"    => some { sym := sym, mayCollect := false, noReturn := true, requiresAlign16 := false, clobbersExtraBank := true, trapPayload := .regPayload .i64 Reg64.rdi, argRegs := [Reg64.rdi], retRegs := [], clobberRegs := [] }
  -- Explicit v1 exclusions (`rt_err_val` allocates via `rt_b_format_sexp`, `rt_b_xa_try` re-enters callbacks)
  | _ => none

/-! ### 3. Unified Plain-Overwrite Resolved-TC-Byte-Interval Transfer & Proved Zero JIT-Table Invariant -/

/-- Static classification of the source value written by a TC plain-overwrite store. -/
inductive TcStoreVal where
  | constNat (k : Nat) (isValSafe : Bool) -- known constant (e.g. `mov-gsi64` or compacted `mov-gsr` after `mov-ri` / self-`xor`)
  | valSafe                               -- proved GC-safe tagged `.val` word
  | heapReg (r : Reg64)                   -- `r12` (`hp`) or `r13` (`hl`)
  | raw                                   -- arbitrary raw word (invalidates root slots)
  deriving DecidableEq, Repr

/-- Closed AOT TC allowlist intervals:
    `[200, 208)` (`extra_argc`), `[216, 264)` (MV count/marker + 4 MV roots `[232, 264)`),
    `[512, 8704)` (1024 extra-arg words), `[70016, 70024)` (`hp`), `[70024, 70032)` (`hl`). -/
def tcIntervalAllowed (off width : Nat) : Bool :=
  let hi := off + width
  width > 0 &&
  ((200 ≤ off && hi ≤ 208) ||
   (216 ≤ off && hi ≤ 264) ||
   (512 ≤ off && hi ≤ 8704) ||
   (70016 ≤ off && hi ≤ 70024) ||
   (70024 ≤ off && hi ≤ 70032))

/-- Two half-open byte intervals `[a1, b1)` and `[a2, b2)` overlap iff `a1 < b2 ∧ a2 < b1`. -/
@[inline] def byteIntervalsOverlap (a1 b1 a2 b2 : Nat) : Bool :=
  a1 < b2 && a2 < b1

/-- Invalidate every MV-root bit `j ∈ {0, 1, 2, 3}` whose 8-byte word `[232 + 8*j, 240 + 8*j)`
    overlaps `[off, off + width)`. -/
def invalidateMvOverlaps (mvSafe : BitVec 4) (off width : Nat) : BitVec 4 :=
  let hi := off + width
  let clr (m : BitVec 4) (j : Nat) : BitVec 4 :=
    if byteIntervalsOverlap off hi (232 + 8 * j) (240 + 8 * j) then m &&& ~~~(1#4 <<< j) else m
  clr (clr (clr (clr mvSafe 0) 1) 2) 3

/-- Invalidate every extra-arg slot `i` whose 8-byte word `[512 + 8*i, 520 + 8*i)` overlaps `[off, off + width)`. -/
def invalidateExtraOverlaps (extra : SafePrefixTree) (off width : Nat) : SafePrefixTree :=
  let hi := off + width
  if hi ≤ 512 || off ≥ 8704 then extra
  else
    let loIdx := if off ≤ 512 then 0 else (off - 512) / 8
    let hiIdx := (min hi 8704 - 512 + 7) / 8
    let rec go (t : SafePrefixTree) (idx : Nat) : Nat → SafePrefixTree
      | 0     => t
      | k + 1 => go (t.setSlot idx false) (idx + 1) k
    go extra loIdx (hiIdx - loIdx)

/-- Unified checked TC store transfer on resolved byte interval `[off, off + width)`.
    - Rejects RMW (`!ins.isPlainStore`, e.g. `aluIdxMR64` numeric `190`) unconditionally.
    - Rejects any byte outside the closed AOT TC allowlist (`XM29a`).
    - Any overlap with `[200, 208)` MUST be exact 8-byte store to `off = 200` with proved constant
      `0 ≤ K ≤ 1024` AND `K ≤ extraSafe.prefixLen` (`XM35c`, `XM37a`).
    - Any overlap with `[232, 264)` / `[512, 8704)` invalidates EVERY overlapping root word
      unless exact 8-byte aligned plain overwrite (`off % 8 = 0 ∧ width = 8`) of a proved `.valSafe` word (`XM37b`). -/
def checkTcStoreTransfer (ins : X64Inst) (off width : Nat) (sv : TcStoreVal)
    (curExtraArgc : Nat) (mvSafe : BitVec 4) (extraSafe : SafePrefixTree) :
    Option (Nat × BitVec 4 × SafePrefixTree) :=
  if !ins.isPlainStore then none
  else if !tcIntervalAllowed off width then none
  else if byteIntervalsOverlap off (off + width) 200 208 then
    if off == 200 && width == 8 then
      match sv with
      | .constNat k _ =>
        if k ≤ 1024 && k ≤ extraSafe.prefixLen then some (k, mvSafe, extraSafe) else none
      | _ => none
    else none
  else if byteIntervalsOverlap off (off + width) 70016 70024 then
    if off == 70016 && width == 8 && sv == .heapReg Reg64.r12 then some (curExtraArgc, mvSafe, extraSafe) else none
  else if byteIntervalsOverlap off (off + width) 70024 70032 then
    if off == 70024 && width == 8 && sv == .heapReg Reg64.r13 then some (curExtraArgc, mvSafe, extraSafe) else none
  else if byteIntervalsOverlap off (off + width) 232 264 then
    let mvCleared := invalidateMvOverlaps mvSafe off width
    let isSafeVal := match sv with | .valSafe => true | .constNat _ b => b | _ => false
    if off % 8 == 0 && width == 8 && isSafeVal && 232 ≤ off && off < 264 then
      let j := (off - 232) / 8
      some (curExtraArgc, mvCleared ||| (1#4 <<< j), extraSafe)
    else
      some (curExtraArgc, mvCleared, extraSafe)
  else if byteIntervalsOverlap off (off + width) 512 8704 then
    let exCleared := invalidateExtraOverlaps extraSafe off width
    let isSafeVal := match sv with | .valSafe => true | .constNat _ b => b | _ => false
    if off % 8 == 0 && width == 8 && isSafeVal && 512 ≤ off && off < 8704 then
      let i := (off - 512) / 8
      some (curExtraArgc, mvSafe, exCleared.setSlot i true)
    else
      some (curExtraArgc, mvSafe, exCleared)
  else
    some (curExtraArgc, mvSafe, extraSafe)

/-- **Proved Zero JIT-Table Invariant across ALL certified user TC stores (`0 sorry`):**
    every TC store accepted by `checkTcStoreTransfer` is strictly disjoint from `[296, 312)`
    (`jit_exp` at `tc[296]` and `jit_end` at `tc[304]`), and rejects all RMW opcodes. -/
theorem checkTcStoreTransfer_preserves_jit_zero (ins : X64Inst) (off width : Nat)
    (sv : TcStoreVal) (curExtra : Nat) (mv : BitVec 4) (ex : SafePrefixTree) (res : Nat × BitVec 4 × SafePrefixTree)
    (hOk : checkTcStoreTransfer ins off width sv curExtra mv ex = some res) :
    ins.isRmwMem = false ∧ byteIntervalsOverlap off (off + width) 296 312 = false := by
  unfold checkTcStoreTransfer at hOk
  split at hOk; · contradiction
  rename_i hPlain
  split at hOk; · contradiction
  rename_i hAllow
  have hPlainT : ins.isPlainStore = true := by cases hc : ins.isPlainStore <;> simp_all
  have hNotRmw : ins.isRmwMem = false := by
    cases hr : ins.isRmwMem
    · rfl
    · exfalso; have := X64Inst.isRmwMem_not_plainStore ins hr; rw [hPlainT] at this; contradiction
  have hAllowT : tcIntervalAllowed off width = true := by cases hc : tcIntervalAllowed off width <;> simp_all
  simp only [tcIntervalAllowed, Bool.and_eq_true, Bool.or_eq_true, decide_eq_true_eq] at hAllowT
  have hDisj : byteIntervalsOverlap off (off + width) 296 312 = false := by
    simp only [byteIntervalsOverlap, Bool.and_eq_false_iff, decide_eq_false_iff_not]
    rcases hAllowT.2 with (((⟨_, h1⟩ | ⟨_, h2⟩) | ⟨h3, _⟩) | ⟨h4, _⟩) | ⟨h5, _⟩ <;> omega
  exact ⟨hNotRmw, hDisj⟩

/-! ### 4. Generalized Balanced Canonical `FrameState` & Universal 4-Region Root Checking -/

inductive FrameMode where
  | unframed
  | framed
  | trapTail
  deriving DecidableEq, Repr

inductive HdrState where
  | absent
  | allocatedUninit
  | liveHeader (gcSlots : Nat)
  deriving DecidableEq, Repr

/-- Fixed-width per-block frame & root summary state joined by exact equality across CFG merges. -/
structure FrameState where
  mode          : FrameMode
  stkDepth      : Int
  rbpRel        : Option Int
  frameMinDepth : Int
  hdrState      : HdrState
  rootRegSafe   : BitVec 3   -- bits 0,1,2 = `rbx`, `r14`, `r15`
  tcMvSafe      : BitVec 4   -- bits 0..3  = TC MV-root slots `[232, 264)`
  curExtraArgc  : Nat        -- currently published `gs:[200]` (`0..1024`)
  deriving DecidableEq, Repr

/-- Initial function-entry `FrameState` (matching stock AOT entry ABI). -/
def FrameState.entry (arity : Nat) : FrameState :=
  { mode          := .unframed
  , stkDepth      := 0
  , rbpRel        := none
  , frameMinDepth := 0
  , hdrState      := .absent
  , rootRegSafe   := 7#3
  , tcMvSafe      := 15#4
  , curExtraArgc  := if arity > 6 then arity - 6 else 0 }

/-- Check that every counted stack slot `0 ≤ k < n` is present in `stackInit`. -/
def allCountedSlotsSafe (stackInit : List Nat) : Nat → Bool
  | 0     => true
  | k + 1 => stackInit.contains k && allCountedSlotsSafe stackInit k

/-- Universal 4-region user-call check (ALL user calls treated uniformly as `mayCollect = true` in H1 v1):
    requires `.framed`, `.liveHeader n` with all `0 ≤ k < n` in `stackInit`,
    `rootRegSafe == 7#3`, `tcMvSafe == 15#4`, `curExtraArgc == max(0, calleeArity - 6)`,
    `curExtraArgc ≤ extraSafe.prefixLen`, and SysV 16-byte stack alignment (`stkDepth % 16 = -8`).
    On return: drops unscanned stack slots `k ≥ n`, resets `extraSafe := .allFalse extraMax` in `O(1)`,
    sets `curExtraArgc := 0`, and restores `tcMvSafe := 15#4`. -/
def checkUserCallBoundary (fs : FrameState) (stackInit : List Nat) (extraSafe : SafePrefixTree)
    (extraMax calleeArity : Nat) : Option (FrameState × List Nat × SafePrefixTree) :=
  let needExtra := if calleeArity > 6 then calleeArity - 6 else 0
  match fs.mode, fs.hdrState with
  | .framed, .liveHeader n =>
    let aligned := (fs.stkDepth % 16 == 8) || (fs.stkDepth % 16 == -8)
    if aligned && allCountedSlotsSafe stackInit n &&
       fs.rootRegSafe == 7#3 && fs.tcMvSafe == 15#4 &&
       fs.curExtraArgc == needExtra && needExtra ≤ extraSafe.prefixLen then
      let stackPost := stackInit.filter (fun k => k < n)
      let fsPost := { fs with curExtraArgc := 0, tcMvSafe := 15#4 }
      some (fsPost, stackPost, SafePrefixTree.reset extraMax)
    else none
  | _, _ => none

/-- Check grounded runtime helper call boundary per verifier-owned `X64HelperAbi`:
    - Collecting helpers require `.framed`, `.liveHeader n`, all `0 ≤ k < n` in `stackInit`,
      `rootRegSafe == 7#3`, `tcMvSafe == 15#4`, AND `curExtraArgc == 0` (`XM35f`).
    - Non-collecting `clobbersExtraBank` helpers require `curExtraArgc == 0` and reset `extraSafe` in `O(1)`.
    - Non-collecting non-clobbering helpers (`rt_x64_wr_slow`) preserve `stackInit`/`extraSafe`/`curExtraArgc`. -/
def checkHelperCallBoundary (abi : X64HelperAbi) (fs : FrameState) (stackInit : List Nat)
    (extraSafe : SafePrefixTree) (extraMax : Nat) : Option (FrameState × List Nat × SafePrefixTree) :=
  let alignOk := !abi.requiresAlign16 || (fs.stkDepth % 16 == 8) || (fs.stkDepth % 16 == -8)
  if !alignOk then none
  else if abi.mayCollect then
    match fs.mode, fs.hdrState with
    | .framed, .liveHeader n =>
      if allCountedSlotsSafe stackInit n && fs.rootRegSafe == 7#3 &&
         fs.tcMvSafe == 15#4 && fs.curExtraArgc == 0 then
        some ({ fs with curExtraArgc := 0, tcMvSafe := 15#4 }, stackInit.filter (fun k => k < n), SafePrefixTree.reset extraMax)
      else none
    | _, _ => none
  else if abi.noReturn then
    -- Walker-safe header required on every framed trapping transfer (`.trapTail` admitted only frameless)
    match fs.mode, fs.hdrState with
    | .framed, .liveHeader _ => some (fs, stackInit, extraSafe)
    | .trapTail, .absent     => some (fs, stackInit, extraSafe)
    | _, _                   => none
  else if abi.clobbersExtraBank then
    if fs.curExtraArgc == 0 then some (fs, stackInit, SafePrefixTree.reset extraMax) else none
  else
    some (fs, stackInit, extraSafe)

/-- Universal 4-region tail-call boundary check (`src/xa_be_x64_term.aln:1329-1343`, `XM35d`). -/
def checkTailCallBoundary (fs : FrameState) (extraSafe : SafePrefixTree) (calleeArity : Nat) : Bool :=
  let needExtra := if calleeArity > 6 then calleeArity - 6 else 0
  fs.mode == .unframed && fs.stkDepth == 0 && fs.rbpRel.isNone && fs.hdrState == .absent &&
  fs.rootRegSafe == 7#3 && fs.tcMvSafe == 15#4 &&
  fs.curExtraArgc == needExtra && needExtra ≤ extraSafe.prefixLen

/-- Universal function-return boundary check (`ret`). -/
def checkRetBoundary (fs : FrameState) : Bool :=
  fs.mode == .unframed && fs.stkDepth == 0 && fs.rbpRel.isNone && fs.hdrState == .absent &&
  fs.rootRegSafe == 7#3 && fs.tcMvSafe == 15#4 && fs.curExtraArgc == 0

/-! ### 5. Concrete Numeric x86-64 MIR (`X64MirMod`) -/

/-- Concrete numeric x86-64 MIR instruction (107 Tier-1 opcodes + 9 layout/data pseudo-ops). -/
inductive X64MirItem where
  | inst       (ins : X64Inst) (symTarget : Option String := none)
  | label      (name : String)
  | quadData   (val : BitVec 64)
  | quadLabel  (lbl : String)
  | ascii      (bytes : List UInt8)
  | zeroBytes  (count : Nat)
  | alignPad   (align : Nat)  -- 8, 16, 32, or 64
  deriving DecidableEq, Repr

/-- One certified concrete x86-64 MIR function bound to its decoded ELF code span. -/
structure X64MirFn where
  name         : String
  codeStartVA  : BitVec 64
  codeEndVA    : BitVec 64
  arity        : Nat
  retShape     : Nat
  maxGcSlots   : Nat
  items        : List X64MirItem
  deriving DecidableEq, Repr

/-- Complete concrete numeric x86-64 MIR module (Layer 3A semantic target). -/
structure X64MirMod where
  fns      : List X64MirFn
  initRoot : Option String
  deriving DecidableEq, Repr

/-! ### 6. Provenance-Tagged `ProjProcObs`, `flattenFdBytes` & Sequenced `AirLauncherObs` -/

/-- Write provenance separating user/postlude semantic I/O from runtime trap diagnostics. -/
inductive WriteOrigin where
  | userOrPostlude
  | trapDiag
  deriving DecidableEq, Repr

structure RawWriteEvent where
  fd     : Nat
  origin : WriteOrigin
  bytes  : List UInt8
  deriving DecidableEq, Repr

/-- Flatten provenance-filtered `WriteOrigin.userOrPostlude` write events into an ordered
    `(fd, byte)` stream, erasing zero-length writes and never reordering across fds. -/
def flattenFdBytes : List RawWriteEvent → List (Nat × UInt8)
  | []      => []
  | e :: rs =>
    match e.origin with
    | .trapDiag       => flattenFdBytes rs
    | .userOrPostlude => e.bytes.map (fun b => (e.fd, b)) ++ flattenFdBytes rs

/-- **Proved append homomorphism of `flattenFdBytes` (`0 sorry`).** -/
theorem flattenFdBytes_append (a b : List RawWriteEvent) :
    flattenFdBytes (a ++ b) = flattenFdBytes a ++ flattenFdBytes b := by
  induction a with
  | nil => rfl
  | cons e rs ih =>
    cases ho : e.origin <;> simp [flattenFdBytes, ho, ih, List.append_assoc]

/-- **Proved `List.IsPrefix` monotonicity of `flattenFdBytes` (`0 sorry`).** -/
theorem flattenFdBytes_prefix_mono (a b : List RawWriteEvent) (h : a <+: b) :
    flattenFdBytes a <+: flattenFdBytes b := by
  obtain ⟨suf, rfl⟩ := h
  rw [flattenFdBytes_append]
  exact ⟨flattenFdBytes suf, rfl⟩

/-- **Proved zero-length write erasure (`0 sorry`).** -/
theorem flattenFdBytes_erases_empty (e : RawWriteEvent) (rs : List RawWriteEvent) (h : e.bytes = []) :
    flattenFdBytes (e :: rs) = flattenFdBytes rs := by
  cases ho : e.origin <;> simp [flattenFdBytes, ho, h]

/-- **Proved trap-diagnostic provenance isolation (`0 sorry`):**
    `WriteOrigin.trapDiag` writes are excluded purely by provenance (never by stderr text content). -/
theorem flattenFdBytes_ignores_trapDiag (e : RawWriteEvent) (rs : List RawWriteEvent)
    (h : e.origin = .trapDiag) :
    flattenFdBytes (e :: rs) = flattenFdBytes rs := by
  simp [flattenFdBytes, h]

/-- Projected process observation (`ProjProcObs`), separating AIR semantic traps from
    dedicated launcher postlude formatter traps (`LauncherPostludeTrap`). -/
inductive ProjOutcome where
  | exitCode     (wexit : UInt8)
  | rtTrap       (kind : TrapKind) (payload : Option Val64)
  | postludeTrap (pt : LauncherPostludeTrap)
  | hwFault      (f : X64HwFault)
  | diverge
  deriving DecidableEq, Repr

structure ProjProcObs where
  ioBytes : List (Nat × UInt8)
  outcome : ProjOutcome
  deriving DecidableEq, Repr

/-- Sequenced `(init, root, postlude)` launcher observation parameterized by `fmt : RouteBFormatter`
    and explicit post-root heap `H_post` (`AirLauncherObs`). -/
def projectRouteOutcome (route : ParsedCliRoute) (fmt : RouteBFormatter)
    (initTrapped : Option (TrapKind × Option Val64))
    (rootRes : Option (Val64 × HeapModel))
    (rootTrapped : Option (TrapKind × Option Val64))
    (userWrites : List RawWriteEvent) : ProjProcObs :=
  let baseIo := flattenFdBytes userWrites
  match initTrapped with
  | some (k, p) => { ioBytes := baseIo, outcome := .rtTrap k p }
  | none =>
    match rootTrapped with
    | some (k, p) => { ioBytes := baseIo, outcome := .rtTrap k p }
    | none =>
      match route, rootRes with
      | .routeC _, _ => { ioBytes := baseIo, outcome := .exitCode 0 }
      | .routeA, some (res0, _) =>
        let rawCode : UInt8 :=
          if res0.isDefined && res0.val.extractLsb' 0 3 == 0#3 then
            UInt8.ofNat ((BitVec.sshiftRight res0.val 3).toNat % 256)
          else 0
        { ioBytes := baseIo, outcome := .exitCode rawCode }
      | .routeB _ _, some (res0, hPost) =>
        match formatRouteB fmt res0 hPost with
        | .ok bs =>
          let postEvt : RawWriteEvent := { fd := 1, origin := .userOrPostlude, bytes := bs ++ [0x0A] }
          { ioBytes := flattenFdBytes (userWrites ++ [postEvt]), outcome := .exitCode 0 }
        | .error pt =>
          { ioBytes := baseIo, outcome := .postludeTrap pt }
      | _, none => { ioBytes := baseIo, outcome := .diverge }

/-! ### 7. Relocation-Aware `X64RuntimeContract` & Visible World Completion Premises -/

/-- Abstract relocation-aware runtime oracle parameterizing `checkX64ElfStage3_sound`. -/
structure X64RuntimeOracle where
  stepHelper : String → List Val64 → HeapModel → Option (List Val64 × HeapModel × List RawWriteEvent)

/-- Three explicit runtime-world completion premises printed verbatim in `tv-report-v1`. -/
structure RuntimeCompletionPremises where
  marshallingCompletes        : Prop  -- Route B pre-dispatch boxing, `rt_b_reverse`, `rt_apply_list`, `rt_call_clo` (`k<=16`) / `rt_call_clo_vec` (`k>16`), `.Lm4b_cclo_unpack` (`k>6`) complete without OOM/fault
  ioWritesTerminateAndSucceed : Prop  -- every `rt_write_all` terminates with `off == n` (finite `-EINTR` retries, zero non-`EINTR` `rc <= 0`)
  postludeAndTrapComplete     : Prop  -- grounded formatter alias & non-collecting trap stubs complete without OOM/fault/divergence

/-- Visible relocation-aware runtime contract separating Clause 1 (startup, runtime JIT-table
    preservation & route-indexed transfer) from Clause 2 (grounded helper ABI simulation over the
    3 caller-live user root regions with `gs:[200] == 0` on collecting helper entry/exit). -/
structure X64RuntimeContract
    (img : Elf64Image) (info : GroundedLauncherInfo) (dataSpec : X64StaticDataSpec)
    (initRoot : Option String) (routeTable : LauncherRouteTable)
    (bmi2FlagVA : BitVec 64) (hw : CpuFeatures) (R : X64RuntimeOracle)
    (P : RuntimeCompletionPremises) : Prop where
  marshallingOk           : P.marshallingCompletes
  ioWritesOk              : P.ioWritesTerminateAndSucceed
  postludeTrapOk          : P.postludeAndTrapComplete
  staticDataValid         : checkStaticDataSpec img dataSpec = true
  exportsValid            : checkExportsTable img info.exportsTableVA info.exports = true
  btbl2Valid              : checkBtbl2Table img info.btbl2VA info.btbl2 = true
  coverageNonempty        : launcherCoverageNonempty routeTable = true
  bmi2DetectSound         : ∀ (st : X64State) (v : BitVec 64),
                            st.mem.readU64 false bmi2FlagVA = .ok v → v ≠ 0#64 → hw.hasBmi2 = true
  runtimePreservesJitZero : ∀ (stBefore stAfter : X64State),
                            stBefore.mem.readTc64 296#32 = .ok 0#64 →
                            stBefore.mem.readTc64 304#32 = .ok 0#64 →
                            (∃ sym args h0 res h1 io, lookupHelperAbi sym ≠ none ∧ R.stepHelper sym args h0 = some (res, h1, io)) →
                            stAfter.mem.readTc64 296#32 = .ok 0#64 ∧ stAfter.mem.readTc64 304#32 = .ok 0#64
  clause1StartupTransfer  : ∀ argv route, ParsedCliInvocation info routeTable argv route →
                            fitsLinuxLaunchEnvelope argv = true
  clause2HelperSim        : ∀ sym abi, lookupHelperAbi sym = some abi →
                            (abi.mayCollect = true → abi.clobbersExtraBank = true) ∧
                            (abi.noReturn = true → abi.trapPayload ≠ .none)

end Alien.Tv.X64

#print axioms Alien.Tv.X64.SafePrefixTree.prefixLen_le_span
#print axioms Alien.Tv.X64.SafePrefixTree.prefixLen_sound
#print axioms Alien.Tv.X64.SafePrefixTree.mkNode_wf
#print axioms Alien.Tv.X64.SafePrefixTree.set_allFalse_span
#print axioms Alien.Tv.X64.SafePrefixTree.set_span
#print axioms Alien.Tv.X64.SafePrefixTree.set_allFalse_wf
#print axioms Alien.Tv.X64.SafePrefixTree.set_wf
#print axioms Alien.Tv.X64.SafePrefixTree.get_set_allFalse_same
#print axioms Alien.Tv.X64.SafePrefixTree.get_set_same
#print axioms Alien.Tv.X64.SafePrefixTree.get_set_allFalse_other
#print axioms Alien.Tv.X64.SafePrefixTree.get_set_other
#print axioms Alien.Tv.X64.SafePrefixTree.reset_wf
#print axioms Alien.Tv.X64.SafePrefixTree.reset_prefixLen
#print axioms Alien.Tv.X64.checkTcStoreTransfer_preserves_jit_zero
#print axioms Alien.Tv.X64.flattenFdBytes_append
#print axioms Alien.Tv.X64.flattenFdBytes_prefix_mono
#print axioms Alien.Tv.X64.flattenFdBytes_erases_empty
#print axioms Alien.Tv.X64.flattenFdBytes_ignores_trapDiag
