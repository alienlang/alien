/- Memory safety of the Alien-ML compiled-plan CPU scratch arena and of the
   plan-run failure rollback in `ext/ml/rt_plan.h`
   (`rt_plan_arena_build`, `RtArenaCand`, `RtArenaPlaced`, the `plan_exec`
   loop and the `plan_failed` cleanup of `handle_plan_run`).

   Pure Lean 4 `Init` only (no Mathlib). What is proved (0 sorry, 0 axiom, 0 admit):
   1. Aligned block sizes.  `aligned = max(64, (n + 63) & ~63) + RT_ARENA_REDZONE`
      is a multiple of 64, at least `n + redzone` (the raw bytes plus the
      trailing redzone fit), below `n + 64 + redzone`, monotone in `n`, and the
      bit mask `& ~63` equals rounding down to a multiple of 64.
   2. Gap scan.  For `placed[]` sorted by offset, the best-fit gap scan over
      the time-overlapping blocks returns an offset whose `[off, off + sz)` is
      disjoint from every placed block whose live interval
      `[op_idx, last_use]` overlaps the candidate's
      (`chosen_disjoint`), never below the leading redzone, and 64-aligned when
      all sizes and the redzone are.
   3. Whole build.  Inserting each block into `placed[]` by offset keeps it
      sorted and, by induction over every candidate, any two distinct ops
      whose live intervals overlap get non-aliasing byte ranges
      (`build_disjoint`), separated by at least one redzone
      (`build_redzone_separation`); all blocks are 64-aligned and end within
      `arena_bytes ≤ RT_PLAN_ARENA_MAX_BYTES`.  In particular an op's output
      block never aliases an input it reads, nor any intermediate live at the
      op's execution time.
   4. Failure rollback.  Over every reachable `plan_exec` state (fresh
      allocations, ops that release their own result, eager expiry), the
      `plan_failed` loop frees each still-held register handle exactly once,
      never frees a caller handle, and restores the live-handle set exactly:
      `live_handles_after_error = live_handles_before` (`rollback_restores_live`).
-/

namespace AlienML.Arena

/-! ## 1. Aligned block sizes -/

/-- `(n + 63) & ~63` as arithmetic: round up to a multiple of 64. -/
def alignUp64 (n : Nat) : Nat := (n + 63) / 64 * 64

/-- `RtArenaCand.aligned_bytes`: `max(64, alignUp64 n) + rz`. -/
def blockBytes (rz n : Nat) : Nat :=
  let a := alignUp64 n
  (if a < 64 then 64 else a) + rz

theorem alignUp64_mod (n : Nat) : alignUp64 n % 64 = 0 := by
  unfold alignUp64; exact Nat.mul_mod_left _ _

theorem alignUp64_ge (n : Nat) : n ≤ alignUp64 n := by
  unfold alignUp64
  have := Nat.div_add_mod (n + 63) 64
  have := Nat.mod_lt (n + 63) (show 0 < 64 by omega)
  rw [Nat.mul_comm] at *; omega

theorem alignUp64_lt (n : Nat) : alignUp64 n < n + 64 := by
  unfold alignUp64
  have := Nat.div_add_mod (n + 63) 64
  rw [Nat.mul_comm] at *; omega

theorem alignUp64_mono (a b : Nat) (h : a ≤ b) : alignUp64 a ≤ alignUp64 b := by
  unfold alignUp64
  exact Nat.mul_le_mul_right 64 (Nat.div_le_div_right (by omega))

theorem alignUp64_of_aligned (n : Nat) (h : n % 64 = 0) : alignUp64 n = n := by
  have h1 := alignUp64_ge n; have h2 := alignUp64_lt n; have h3 := alignUp64_mod n
  omega

theorem alignUp64_idem (n : Nat) : alignUp64 (alignUp64 n) = alignUp64 n :=
  alignUp64_of_aligned _ (alignUp64_mod n)

/-- The C mask `x & ~(size_t)63` on a 64-bit value rounds down to a multiple of 64. -/
theorem mask_eq_round_down (x : Nat) (hx : x < 2 ^ 64) :
    x &&& (2 ^ 64 - 64) = x / 64 * 64 := by
  apply Nat.eq_of_testBit_eq
  intro i
  rw [Nat.testBit_and]
  by_cases hi : i < 6
  · have hm : (2 ^ 64 - 64).testBit i = false := by
      have : (2 ^ 64 - 64) = 2 ^ 6 * (2 ^ 58 - 1) := by decide
      rw [this, Nat.testBit_two_pow_mul]; simp; omega
    have hr : (x / 64 * 64).testBit i = false := by
      rw [show x / 64 * 64 = 2 ^ 6 * (x / 2 ^ 6) by rw [Nat.mul_comm], Nat.testBit_two_pow_mul]
      simp; omega
    rw [hm, hr]; simp
  · by_cases hi2 : i < 64
    · have hm : (2 ^ 64 - 64).testBit i = true := by
        have : (2 ^ 64 - 64) = 2 ^ 6 * (2 ^ 58 - 1) := by decide
        rw [this, Nat.testBit_two_pow_mul]
        simp only [Bool.and_eq_true, decide_eq_true_eq]
        refine ⟨by omega, ?_⟩
        rw [Nat.testBit_two_pow_sub_one]; simp; omega
      have hr : (x / 64 * 64).testBit i = x.testBit i := by
        rw [show x / 64 * 64 = 2 ^ 6 * (x / 2 ^ 6) by rw [Nat.mul_comm], Nat.testBit_two_pow_mul,
          Nat.testBit_div_two_pow]
        simp only [show 6 ≤ i by omega, decide_true, Bool.true_and]
        congr 1; omega
      rw [hm, hr]; simp
    · have hx' : x.testBit i = false :=
        Nat.testBit_lt_two_pow (Nat.lt_of_lt_of_le hx (Nat.pow_le_pow_right (by omega) (by omega)))
      have hr : (x / 64 * 64).testBit i = false := by
        apply Nat.testBit_lt_two_pow
        have : x / 64 * 64 ≤ x := Nat.div_mul_le_self x 64
        exact Nat.lt_of_le_of_lt this (Nat.lt_of_lt_of_le hx (Nat.pow_le_pow_right (by omega) (by omega)))
      rw [hx', hr]; simp

/-- With a 64-multiple redzone (`0` or ASan's `64`), block sizes are 64-multiples. -/
theorem blockBytes_mod (rz n : Nat) (hrz : rz % 64 = 0) : blockBytes rz n % 64 = 0 := by
  unfold blockBytes; have := alignUp64_mod n
  simp only; split <;> omega

/-- The raw `rec_nbytes` plus the trailing redzone fit inside the block. -/
theorem blockBytes_fits (rz n : Nat) : n + rz ≤ blockBytes rz n := by
  unfold blockBytes; have := alignUp64_ge n
  simp only; split <;> omega

/-- Every block is at least one cache line plus the redzone. -/
theorem blockBytes_min (rz n : Nat) : 64 + rz ≤ blockBytes rz n := by
  unfold blockBytes; simp only; split <;> omega

/-- Padding waste is below one cache line for non-empty buffers. -/
theorem blockBytes_tight (rz n : Nat) (hn : 1 ≤ n) : blockBytes rz n < n + 64 + rz := by
  unfold blockBytes; have := alignUp64_lt n
  simp only; split <;> omega

theorem blockBytes_mono (rz a b : Nat) (h : a ≤ b) : blockBytes rz a ≤ blockBytes rz b := by
  unfold blockBytes; have := alignUp64_mono a b h
  simp only; split <;> split <;> omega

/-! ## 2. The best-fit gap scan of `rt_plan_arena_build` -/

/-- One `RtArenaPlaced` entry: byte range `[off, off + size)`, live over ops `[s, e]`. -/
structure Blk where
  off : Nat
  size : Nat
  s : Nat
  e : Nat
  deriving DecidableEq

/-- `placed[pi].start_idx <= e && s <= placed[pi].end_idx`. -/
def overlapT (b : Blk) (s e : Nat) : Prop := b.s ≤ e ∧ s ≤ b.e

instance (b : Blk) (s e : Nat) : Decidable (overlapT b s e) := by
  unfold overlapT; infer_instance

/-- Two blocks' byte ranges do not alias. -/
def bytesDisjoint (o1 z1 o2 z2 : Nat) : Prop := o1 + z1 ≤ o2 ∨ o2 + z2 ≤ o1

/-- Whether the gap `[pe, b.off)` improves the current best fit. -/
def better (sz pe : Nat) (b : Blk) (best : Option (Nat × Nat)) : Bool :=
  decide (pe ≤ b.off) && decide (sz ≤ b.off - pe) &&
    (match best with
     | none => true
     | some (g, _) => decide (b.off - pe < g))

/-- The inner `for (pi ...)` loop: `pe` is `prev_end`, `best` is
    `(best_gap, best_off)`; non-overlapping blocks are skipped. -/
def scanL (sz s e : Nat) : List Blk → Nat → Option (Nat × Nat) → Nat × Option (Nat × Nat)
  | [], pe, best => (pe, best)
  | b :: bs, pe, best =>
    if overlapT b s e then
      let best' := if better sz pe b best then some (b.off - pe, pe) else best
      let pe' := if b.off + b.size > pe then b.off + b.size else pe
      scanL sz s e bs pe' best'
    else scanL sz s e bs pe best

/-- `chosen = (best_off != SIZE_MAX) ? best_off : prev_end`, starting at `prev_end = RT_ARENA_REDZONE`. -/
def chosen (rz sz s e : Nat) (placed : List Blk) : Nat :=
  match (scanL sz s e placed rz none).2 with
  | some (_, o) => o
  | none => (scanL sz s e placed rz none).1

/-- `placed[]` is kept sorted by offset. -/
def SortedOff (l : List Blk) : Prop := l.Pairwise (fun a b => a.off ≤ b.off)

/-- Scan invariant over `processed ++ l` (with `Q` the processed blocks). -/
theorem scanL_spec (sz s e : Nat) :
    ∀ (l : List Blk) (pe : Nat) (best : Option (Nat × Nat)) (Q : Blk → Prop),
      SortedOff l →
      (∀ b, Q b → overlapT b s e → b.off + b.size ≤ pe) →
      (∀ g o, best = some (g, o) →
        (∀ b, Q b → overlapT b s e → bytesDisjoint o sz b.off b.size) ∧
        (∀ b ∈ l, o + sz ≤ b.off)) →
      (∀ b, (Q b ∨ b ∈ l) → overlapT b s e → b.off + b.size ≤ (scanL sz s e l pe best).1) ∧
      (∀ g o, (scanL sz s e l pe best).2 = some (g, o) →
        ∀ b, (Q b ∨ b ∈ l) → overlapT b s e → bytesDisjoint o sz b.off b.size) := by
  intro l
  induction l with
  | nil =>
    intro pe best Q _ h1 h2
    simp only [scanL, List.not_mem_nil, or_false]
    exact ⟨h1, fun g o hb b hq ho => (h2 g o hb).1 b hq ho⟩
  | cons x xs ih =>
    intro pe best Q hs h1 h2
    have hsx : ∀ b ∈ xs, x.off ≤ b.off := (List.pairwise_cons.mp hs).1
    have hs' : SortedOff xs := (List.pairwise_cons.mp hs).2
    simp only [scanL]
    by_cases hov : overlapT x s e
    · simp only [hov, ite_true]
      let Q' : Blk → Prop := fun b => Q b ∨ b = x
      have r := ih (if x.off + x.size > pe then x.off + x.size else pe)
        (if better sz pe x best then some (x.off - pe, pe) else best) Q' hs'
        (by
          intro b hb hob
          rcases hb with hb | hb
          · have := h1 b hb hob; split <;> omega
          · subst hb; split <;> omega)
        (by
          intro g o hbo
          by_cases hbt : better sz pe x best = true
          · simp only [hbt, ite_true, Option.some.injEq, Prod.mk.injEq] at hbo
            obtain ⟨_, rfl⟩ := hbo
            simp only [better, Bool.and_eq_true, decide_eq_true_eq] at hbt
            obtain ⟨⟨hpe, hsz⟩, _⟩ := hbt
            refine ⟨?_, ?_⟩
            · intro b hb hob
              rcases hb with hb | hb
              · exact Or.inr (h1 b hb hob)
              · subst hb; left; omega
            · intro b hb; have := hsx b hb; omega
          · simp only [hbt, Bool.false_eq_true, ite_false] at hbo
            obtain ⟨hq, hl⟩ := h2 g o hbo
            refine ⟨?_, fun b hb => hl b (List.mem_cons_of_mem _ hb)⟩
            intro b hb hob
            rcases hb with hb | hb
            · exact hq b hb hob
            · subst hb; left; exact hl _ List.mem_cons_self)
      refine ⟨fun b hb hob => r.1 b ?_ hob, fun g o hr b hb hob => r.2 g o hr b ?_ hob⟩
      · rcases hb with hb | hb
        · exact Or.inl (Or.inl hb)
        · rcases List.mem_cons.mp hb with hb | hb
          · exact Or.inl (Or.inr hb)
          · exact Or.inr hb
      · rcases hb with hb | hb
        · exact Or.inl (Or.inl hb)
        · rcases List.mem_cons.mp hb with hb | hb
          · exact Or.inl (Or.inr hb)
          · exact Or.inr hb
    · simp only [hov, ite_false]
      let Q' : Blk → Prop := fun b => Q b ∨ b = x
      have r := ih pe best Q' hs'
        (by
          intro b hb hob
          rcases hb with hb | hb
          · exact h1 b hb hob
          · subst hb; exact absurd hob hov)
        (by
          intro g o hbo
          obtain ⟨hq, hl⟩ := h2 g o hbo
          refine ⟨?_, fun b hb => hl b (List.mem_cons_of_mem _ hb)⟩
          intro b hb hob
          rcases hb with hb | hb
          · exact hq b hb hob
          · subst hb; exact absurd hob hov)
      refine ⟨fun b hb hob => r.1 b ?_ hob, fun g o hr b hb hob => r.2 g o hr b ?_ hob⟩
      · rcases hb with hb | hb
        · exact Or.inl (Or.inl hb)
        · rcases List.mem_cons.mp hb with hb | hb
          · exact Or.inl (Or.inr hb)
          · exact Or.inr hb
      · rcases hb with hb | hb
        · exact Or.inl (Or.inl hb)
        · rcases List.mem_cons.mp hb with hb | hb
          · exact Or.inl (Or.inr hb)
          · exact Or.inr hb

/-- Core non-aliasing: the chosen offset is byte-disjoint from every placed
    block whose live interval overlaps the candidate's `[s, e]`. -/
theorem chosen_disjoint (rz sz s e : Nat) (placed : List Blk) (hs : SortedOff placed) :
    ∀ b ∈ placed, overlapT b s e → bytesDisjoint (chosen rz sz s e placed) sz b.off b.size := by
  have r := scanL_spec sz s e placed rz none (fun _ => False) hs
    (fun b hb _ => absurd hb id) (fun g o h => by cases h)
  intro b hb hob
  unfold chosen
  split
  · rename_i g o heq
    exact r.2 g o heq b (Or.inr hb) hob
  · exact Or.inr (r.1 b (Or.inr hb) hob)

/-- `prev_end` never drops below its start and every best offset is a past `prev_end`. -/
theorem scanL_lower (sz s e lo : Nat) :
    ∀ (l : List Blk) (pe : Nat) (best : Option (Nat × Nat)),
      lo ≤ pe → (∀ g o, best = some (g, o) → lo ≤ o) →
      lo ≤ (scanL sz s e l pe best).1 ∧
      (∀ g o, (scanL sz s e l pe best).2 = some (g, o) → lo ≤ o) := by
  intro l
  induction l with
  | nil => intro pe best h1 h2; exact ⟨h1, h2⟩
  | cons x xs ih =>
    intro pe best h1 h2
    simp only [scanL]
    split
    · apply ih
      · split <;> omega
      · intro g o hb
        split at hb
        · simp only [Option.some.injEq, Prod.mk.injEq] at hb; omega
        · exact h2 g o hb
    · exact ih pe best h1 h2

/-- Leading redzone: no block starts below `RT_ARENA_REDZONE`. -/
theorem chosen_ge_rz (rz sz s e : Nat) (placed : List Blk) : rz ≤ chosen rz sz s e placed := by
  have r := scanL_lower sz s e rz placed rz none (Nat.le_refl _) (fun g o h => by cases h)
  unfold chosen; split
  · rename_i g o heq; exact r.2 g o heq
  · exact r.1

/-- Alignment is preserved by the scan when all offsets and sizes are aligned. -/
theorem scanL_aligned (sz s e : Nat) :
    ∀ (l : List Blk) (pe : Nat) (best : Option (Nat × Nat)),
      (∀ b ∈ l, b.off % 64 = 0 ∧ b.size % 64 = 0) → pe % 64 = 0 →
      (∀ g o, best = some (g, o) → o % 64 = 0) →
      (scanL sz s e l pe best).1 % 64 = 0 ∧
      (∀ g o, (scanL sz s e l pe best).2 = some (g, o) → o % 64 = 0) := by
  intro l
  induction l with
  | nil => intro pe best _ h1 h2; exact ⟨h1, h2⟩
  | cons x xs ih =>
    intro pe best ha h1 h2
    have hx := ha x List.mem_cons_self
    have ha' : ∀ b ∈ xs, b.off % 64 = 0 ∧ b.size % 64 = 0 :=
      fun b hb => ha b (List.mem_cons_of_mem _ hb)
    simp only [scanL]
    split
    · apply ih _ _ ha'
      · split <;> omega
      · intro g o hb
        split at hb
        · simp only [Option.some.injEq, Prod.mk.injEq] at hb; omega
        · exact h2 g o hb
    · exact ih pe best ha' h1 h2

theorem chosen_aligned (rz sz s e : Nat) (placed : List Blk)
    (ha : ∀ b ∈ placed, b.off % 64 = 0 ∧ b.size % 64 = 0) (hrz : rz % 64 = 0) :
    chosen rz sz s e placed % 64 = 0 := by
  have r := scanL_aligned sz s e placed rz none ha hrz (fun g o h => by cases h)
  unfold chosen; split
  · rename_i g o heq; exact r.2 g o heq
  · exact r.1

/-! ## 3. The whole build: insertion, non-aliasing, alignment and bounds -/

/-- Insert into `placed[]` after every entry with `offset ≤ chosen`
    (the `while (placed[ins - 1].offset > chosen)` shift). -/
def insertOff (b : Blk) : List Blk → List Blk
  | [] => [b]
  | x :: xs => if x.off > b.off then b :: x :: xs else x :: insertOff b xs

theorem mem_insertOff (b x : Blk) (l : List Blk) : x ∈ insertOff b l ↔ x = b ∨ x ∈ l := by
  induction l with
  | nil => simp [insertOff]
  | cons y ys ih =>
    simp only [insertOff]
    split
    · simp
    · simp only [List.mem_cons, ih]; constructor <;> intro h <;> rcases h with h | h | h <;> simp [h]

theorem insertOff_sorted (b : Blk) (l : List Blk) (hs : SortedOff l) : SortedOff (insertOff b l) := by
  induction l with
  | nil => simp [insertOff, SortedOff]
  | cons y ys ih =>
    have hy : ∀ z ∈ ys, y.off ≤ z.off := (List.pairwise_cons.mp hs).1
    have hys : SortedOff ys := (List.pairwise_cons.mp hs).2
    simp only [insertOff]
    split
    · rename_i hgt
      refine List.Pairwise.cons ?_ hs
      intro z hz
      rcases List.mem_cons.mp hz with hz | hz
      · subst hz; omega
      · have := hy z hz; omega
    · rename_i hle
      refine List.Pairwise.cons ?_ (ih hys)
      intro z hz
      rcases (mem_insertOff b z ys).mp hz with hz | hz
      · subst hz; omega
      · exact hy z hz

/-- A plan intermediate to place: `op_idx`, `last_use[op_idx]`, aligned bytes. -/
structure Cand where
  s : Nat
  e : Nat
  sz : Nat

/-- The placement loop with the `block_end > RT_PLAN_ARENA_MAX_BYTES` bailout;
    returns `(placed, total)` or `none` (arena disabled). -/
def build (rz maxB : Nat) : List Cand → List Blk → Nat → Option (List Blk × Nat)
  | [], placed, total => some (placed, total)
  | c :: cs, placed, total =>
    let off := chosen rz c.sz c.s c.e placed
    if off + c.sz > maxB then none
    else build rz maxB cs (insertOff ⟨off, c.sz, c.s, c.e⟩ placed)
      (if off + c.sz > total then off + c.sz else total)

/-- Symmetric live-interval overlap of two placed blocks. -/
def liveOverlap (a b : Blk) : Prop := a.s ≤ b.e ∧ b.s ≤ a.e

/-- Build invariant: sorted, pairwise non-aliasing for distinct ops with
    overlapping lifetimes, every block at or above the redzone and inside
    `total ≤ maxB`. -/
def BuildInv (rz maxB : Nat) (placed : List Blk) (total : Nat) : Prop :=
  SortedOff placed ∧
  (∀ a ∈ placed, ∀ b ∈ placed, a.s ≠ b.s → liveOverlap a b →
    bytesDisjoint a.off a.size b.off b.size) ∧
  (∀ a ∈ placed, rz ≤ a.off ∧ a.off + a.size ≤ total) ∧ total ≤ maxB

theorem bytesDisjoint_symm (o1 z1 o2 z2 : Nat) :
    bytesDisjoint o1 z1 o2 z2 → bytesDisjoint o2 z2 o1 z1 := by
  unfold bytesDisjoint; omega

theorem build_inv (rz maxB : Nat) :
    ∀ (cs : List Cand) (placed : List Blk) (total : Nat) (res : List Blk × Nat),
      BuildInv rz maxB placed total → build rz maxB cs placed total = some res →
      BuildInv rz maxB res.1 res.2 := by
  intro cs
  induction cs with
  | nil => intro placed total res h hb; simp [build] at hb; subst hb; exact h
  | cons c cs ih =>
    intro placed total res h hb
    simp only [build] at hb
    split at hb
    · cases hb
    · rename_i hmax
      apply ih _ _ res _ hb
      obtain ⟨hs, hd, hr, ht⟩ := h
      let nb : Blk := ⟨chosen rz c.sz c.s c.e placed, c.sz, c.s, c.e⟩
      have hnew : ∀ b ∈ placed, overlapT b c.s c.e →
          bytesDisjoint nb.off nb.size b.off b.size :=
        chosen_disjoint rz c.sz c.s c.e placed hs
      refine ⟨insertOff_sorted _ _ hs, ?_, ?_, ?_⟩
      · intro a ha b hb' hne hov
        rcases (mem_insertOff _ a placed).mp ha with ha | ha <;>
        rcases (mem_insertOff _ b placed).mp hb' with hb' | hb'
        · subst ha hb'; exact absurd rfl hne
        · subst ha
          exact hnew b hb' ⟨hov.2, hov.1⟩
        · subst hb'
          exact bytesDisjoint_symm _ _ _ _ (hnew a ha ⟨hov.1, hov.2⟩)
        · exact hd a ha b hb' hne hov
      · intro a ha
        rcases (mem_insertOff _ a placed).mp ha with ha | ha
        · subst ha
          exact ⟨chosen_ge_rz rz c.sz c.s c.e placed, by simp only; split <;> omega⟩
        · have := hr a ha; exact ⟨this.1, by split <;> omega⟩
      · split <;> omega

/-- Every successfully built arena satisfies the invariant. -/
theorem build_sound (rz maxB : Nat) (cs : List Cand) (res : List Blk × Nat)
    (hb : build rz maxB cs [] 0 = some res) : BuildInv rz maxB res.1 res.2 := by
  apply build_inv rz maxB cs [] 0 res _ hb
  refine ⟨List.Pairwise.nil, ?_, ?_, Nat.zero_le _⟩ <;> intro a ha <;> cases ha

/-- Non-aliasing: distinct ops whose live intervals overlap get disjoint bytes. -/
theorem build_disjoint (rz maxB : Nat) (cs : List Cand) (res : List Blk × Nat)
    (hb : build rz maxB cs [] 0 = some res) :
    ∀ a ∈ res.1, ∀ b ∈ res.1, a.s ≠ b.s → liveOverlap a b →
      bytesDisjoint a.off a.size b.off b.size :=
  (build_sound rz maxB cs res hb).2.1

/-- Contrapositive: two ops may share bytes only when their lifetimes are disjoint. -/
theorem build_sharing_needs_disjoint_lifetimes (rz maxB : Nat) (cs : List Cand)
    (res : List Blk × Nat) (hb : build rz maxB cs [] 0 = some res)
    (a b : Blk) (ha : a ∈ res.1) (hb' : b ∈ res.1) (hne : a.s ≠ b.s)
    (hshare : ¬ bytesDisjoint a.off a.size b.off b.size) : a.e < b.s ∨ b.e < a.s := by
  have := build_disjoint rz maxB cs res hb a ha b hb' hne
  unfold liveOverlap at this
  by_cases h1 : a.s ≤ b.e <;> by_cases h2 : b.s ≤ a.e
  · exact absurd (this ⟨h1, h2⟩) hshare
  · omega
  · omega
  · omega

/-- Blocks live at the same op `t` never alias (the arena is safe while op `t` runs). -/
theorem build_live_at_same_op (rz maxB : Nat) (cs : List Cand) (res : List Blk × Nat)
    (hb : build rz maxB cs [] 0 = some res) (a b : Blk) (ha : a ∈ res.1) (hb' : b ∈ res.1)
    (hne : a.s ≠ b.s) (t : Nat) (hta : a.s ≤ t ∧ t ≤ a.e) (htb : b.s ≤ t ∧ t ≤ b.e) :
    bytesDisjoint a.off a.size b.off b.size :=
  build_disjoint rz maxB cs res hb a ha b hb' hne ⟨by omega, by omega⟩

/-- An op's output block never aliases an input it reads: input `j < i` is
    read by op `i`, so `i ≤ last_use[j]` and the lifetimes overlap. -/
theorem output_never_aliases_input (rz maxB : Nat) (cs : List Cand) (res : List Blk × Nat)
    (hb : build rz maxB cs [] 0 = some res) (inp out : Blk) (hi : inp ∈ res.1) (ho : out ∈ res.1)
    (hlt : inp.s < out.s) (hread : out.s ≤ inp.e) (hown : out.s ≤ out.e) :
    bytesDisjoint inp.off inp.size out.off out.size :=
  build_disjoint rz maxB cs res hb inp hi out ho (by omega) ⟨by omega, hread⟩

/-- Bounds: every block lies in `[RT_ARENA_REDZONE, arena_bytes)` and
    `arena_bytes ≤ RT_PLAN_ARENA_MAX_BYTES`, so `arena_buf + arena_off[i]` and
    the whole block stay inside the `posix_memalign` allocation. -/
theorem build_bounds (rz maxB : Nat) (cs : List Cand) (res : List Blk × Nat)
    (hb : build rz maxB cs [] 0 = some res) :
    (∀ a ∈ res.1, rz ≤ a.off ∧ a.off + a.size ≤ res.2) ∧ res.2 ≤ maxB :=
  (build_sound rz maxB cs res hb).2.2

/-- Placed blocks and the candidates' aligned sizes. -/
theorem build_sizes (rz maxB : Nat) :
    ∀ (cs : List Cand) (placed : List Blk) (total : Nat) (res : List Blk × Nat),
      build rz maxB cs placed total = some res →
      ∀ a ∈ res.1, a ∈ placed ∨ ∃ c ∈ cs, a.size = c.sz ∧ a.s = c.s ∧ a.e = c.e := by
  intro cs
  induction cs with
  | nil => intro placed total res hb a ha; simp [build] at hb; subst hb; exact Or.inl ha
  | cons c cs ih =>
    intro placed total res hb a ha
    simp only [build] at hb
    split at hb
    · cases hb
    · rcases ih _ _ res hb a ha with h | ⟨c', hc', h'⟩
      · rcases (mem_insertOff _ a placed).mp h with h | h
        · subst h; exact Or.inr ⟨c, List.mem_cons_self, rfl, rfl, rfl⟩
        · exact Or.inl h
      · exact Or.inr ⟨c', List.mem_cons_of_mem _ hc', h'⟩

/-- Alignment: with 64-multiple sizes and redzone, every offset is 64-aligned. -/
theorem build_aligned (rz maxB : Nat) (hrz : rz % 64 = 0) :
    ∀ (cs : List Cand) (placed : List Blk) (total : Nat) (res : List Blk × Nat),
      (∀ c ∈ cs, c.sz % 64 = 0) →
      (∀ b ∈ placed, b.off % 64 = 0 ∧ b.size % 64 = 0) →
      build rz maxB cs placed total = some res →
      ∀ a ∈ res.1, a.off % 64 = 0 ∧ a.size % 64 = 0 := by
  intro cs
  induction cs with
  | nil => intro placed total res _ hp hb; simp [build] at hb; subst hb; exact hp
  | cons c cs ih =>
    intro placed total res hc hp hb
    simp only [build] at hb
    split at hb
    · cases hb
    · apply ih _ _ res (fun c' hc' => hc c' (List.mem_cons_of_mem _ hc')) _ hb
      intro b hb'
      rcases (mem_insertOff _ b placed).mp hb' with h | h
      · subst h
        exact ⟨chosen_aligned rz c.sz c.s c.e placed hp hrz, hc c List.mem_cons_self⟩
      · exact hp b h

/-- Redzone separation: if each block holds `raw` data bytes with
    `raw + rz ≤ size` (`blockBytes_fits`), the data of two simultaneously live
    distinct ops is separated by at least `rz` poisoned bytes. -/
theorem build_redzone_separation (rz maxB : Nat) (cs : List Cand) (res : List Blk × Nat)
    (hb : build rz maxB cs [] 0 = some res) (a b : Blk) (ha : a ∈ res.1) (hb' : b ∈ res.1)
    (hne : a.s ≠ b.s) (hov : liveOverlap a b) (rawA rawB : Nat)
    (hfa : rawA + rz ≤ a.size) (hfb : rawB + rz ≤ b.size) :
    a.off + rawA + rz ≤ b.off ∨ b.off + rawB + rz ≤ a.off := by
  have := build_disjoint rz maxB cs res hb a ha b hb' hne hov
  unfold bytesDisjoint at this; omega

/-! ## 4. Failure rollback: handle conservation -/

/-- Point update of a finite map modelled as a function. -/
def upd {α : Type} (f : Nat → α) (a : Nat) (v : α) : Nat → α := fun x => if x = a then v else f x

/-- Plan-run state: the live-handle set, `reg_h[]` (`0` = empty) and `n_written`. -/
structure RS where
  live : Nat → Bool
  reg : Nat → Nat
  written : Nat

/-- Op `i = written` allocates its fresh result `h` and records it in `reg_h[i]`. -/
def allocS (st : RS) (h : Nat) : RS :=
  ⟨upd st.live h true, upd st.reg st.written h, st.written + 1⟩

/-- Op `i` failed after releasing its own result: `reg_h[i] = 0`, `n_written = i + 1`. -/
def noResultS (st : RS) : RS := ⟨st.live, st.reg, st.written + 1⟩

/-- CPU eager expiry of `reg_h[j]`: free it and zero the register. -/
def expireS (st : RS) (j : Nat) : RS :=
  if st.reg j ≠ 0 then ⟨upd st.live (st.reg j) false, upd st.reg j 0, st.written⟩ else st

/-- Every state reachable by `plan_exec` from the caller's live set `before`. -/
inductive Reach (before : Nat → Bool) : RS → Prop where
  | init : Reach before ⟨before, fun _ => 0, 0⟩
  | alloc (st : RS) (h : Nat) : Reach before st → h ≠ 0 → st.live h = false →
      Reach before (allocS st h)
  | noResult (st : RS) : Reach before st → Reach before (noResultS st)
  | expire (st : RS) (j : Nat) : Reach before st → Reach before (expireS st j)

/-- Invariant: live = before ⊎ held registers; registers are fresh and distinct. -/
def RInv (before : Nat → Bool) (st : RS) : Prop :=
  (∀ h, st.live h = true ↔ (before h = true ∨ ∃ j, j < st.written ∧ st.reg j = h ∧ h ≠ 0)) ∧
  (∀ j, st.reg j ≠ 0 → before (st.reg j) = false) ∧
  (∀ j k, st.reg j ≠ 0 → st.reg j = st.reg k → j = k) ∧
  (∀ j, st.written ≤ j → st.reg j = 0)

theorem rinv_init (before : Nat → Bool) : RInv before ⟨before, fun _ => 0, 0⟩ := by
  refine ⟨?_, ?_, ?_, ?_⟩
  · intro h; simp
  · intro j hj; exact absurd rfl hj
  · intro j k hj; exact absurd rfl hj
  · intro j _; rfl

theorem rinv_alloc (before : Nat → Bool) (st : RS) (h : Nat) (hi : RInv before st)
    (h0 : h ≠ 0) (hf : st.live h = false) : RInv before (allocS st h) := by
  obtain ⟨hl, hb, hu, hw⟩ := hi
  have hnb : before h = false := by
    cases hbh : before h
    · rfl
    · have := (hl h).mpr (Or.inl hbh); rw [hf] at this; cases this
  have hnr : ∀ j, st.reg j ≠ h := by
    intro j hj
    by_cases hjw : st.written ≤ j
    · rw [hw j hjw] at hj; exact h0 hj.symm
    · have := (hl h).mpr (Or.inr ⟨j, by omega, hj, h0⟩); rw [hf] at this; cases this
  refine ⟨?_, ?_, ?_, ?_⟩
  · intro x
    simp only [allocS, upd]
    by_cases hx : x = h
    · subst hx; simp only [ite_true, true_iff]
      exact Or.inr ⟨st.written, by omega, by simp, h0⟩
    · simp only [hx, ite_false]
      rw [hl x]
      constructor
      · rintro (hx' | ⟨j, hj, hr, hn⟩)
        · exact Or.inl hx'
        · refine Or.inr ⟨j, by omega, ?_, hn⟩
          have : j ≠ st.written := by intro e; subst e; exact hn (hr ▸ hw _ (Nat.le_refl _))
          simp [this, hr]
      · rintro (hx' | ⟨j, hj, hr, hn⟩)
        · exact Or.inl hx'
        · by_cases hjw : j = st.written
          · subst hjw; simp at hr; exact absurd hr.symm hx
          · simp only [hjw, ite_false] at hr
            exact Or.inr ⟨j, by omega, hr, hn⟩
  · intro j hj
    simp only [allocS, upd] at hj ⊢
    by_cases hjw : j = st.written
    · simp only [hjw, ite_true]; exact hnb
    · simp only [hjw, ite_false] at hj ⊢; exact hb j hj
  · intro j k hj hjk
    simp only [allocS, upd] at hj hjk
    by_cases hjw : j = st.written <;> by_cases hkw : k = st.written
    · omega
    · simp only [hjw, hkw, ite_true, ite_false] at hjk; exact absurd hjk.symm (hnr k)
    · simp only [hjw, hkw, ite_true, ite_false] at hjk; exact absurd hjk (hnr j)
    · simp only [hjw, hkw, ite_false] at hj hjk; exact hu j k hj hjk
  · intro j hj
    simp only [allocS, upd]
    have : j ≠ st.written := by simp only [allocS] at hj; omega
    simp only [this, ite_false]; exact hw j (by simp only [allocS] at hj; omega)

theorem rinv_noResult (before : Nat → Bool) (st : RS) (hi : RInv before st) :
    RInv before (noResultS st) := by
  obtain ⟨hl, hb, hu, hw⟩ := hi
  refine ⟨?_, hb, hu, ?_⟩
  · intro x
    simp only [noResultS]
    rw [hl x]
    constructor
    · rintro (h | ⟨j, hj, hr, hn⟩)
      · exact Or.inl h
      · exact Or.inr ⟨j, by omega, hr, hn⟩
    · rintro (h | ⟨j, hj, hr, hn⟩)
      · exact Or.inl h
      · by_cases hjw : j = st.written
        · subst hjw; rw [hw _ (Nat.le_refl _)] at hr; exact absurd hr.symm hn
        · exact Or.inr ⟨j, by omega, hr, hn⟩
  · intro j hj; simp only [noResultS] at hj; exact hw j (by omega)

theorem rinv_expire (before : Nat → Bool) (st : RS) (j : Nat) (hi : RInv before st) :
    RInv before (expireS st j) := by
  unfold expireS
  split
  · rename_i hj0
    obtain ⟨hl, hb, hu, hw⟩ := hi
    refine ⟨?_, ?_, ?_, ?_⟩
    · intro x
      simp only [upd]
      by_cases hx : x = st.reg j
      · subst hx
        simp only [ite_true, Bool.false_eq_true, false_iff]
        rintro (h | ⟨k, _, hr, hn⟩)
        · rw [hb j hj0] at h; cases h
        · by_cases hkj : k = j
          · simp [hkj] at hr; exact hn hr.symm
          · simp only [hkj, ite_false] at hr
            exact hkj (hu j k hj0 hr.symm).symm
      · simp only [hx, ite_false]
        rw [hl x]
        constructor
        · rintro (h | ⟨k, hk, hr, hn⟩)
          · exact Or.inl h
          · refine Or.inr ⟨k, hk, ?_, hn⟩
            have : k ≠ j := by intro e; subst e; exact hx hr.symm
            simp [this, hr]
        · rintro (h | ⟨k, hk, hr, hn⟩)
          · exact Or.inl h
          · by_cases hkj : k = j
            · simp [hkj] at hr; exact absurd hr.symm hn
            · simp only [hkj, ite_false] at hr; exact Or.inr ⟨k, hk, hr, hn⟩
    · intro k hk
      simp only [upd] at hk ⊢
      by_cases hkj : k = j
      · simp [hkj] at hk
      · simp only [hkj, ite_false] at hk ⊢; exact hb k hk
    · intro a b ha hab
      simp only [upd] at ha hab
      by_cases haj : a = j <;> by_cases hbj : b = j
      · omega
      · simp [haj] at ha
      · simp only [haj, hbj, ite_true, ite_false] at ha hab; exact absurd hab ha
      · simp only [haj, hbj, ite_false] at ha hab; exact hu a b ha hab
    · intro k hk
      simp only [upd]
      by_cases hkj : k = j
      · simp [hkj]
      · simp only [hkj, ite_false]; exact hw k hk
  · exact hi

/-- Every reachable `plan_exec` state satisfies the invariant. -/
theorem reach_inv (before : Nat → Bool) (st : RS) (h : Reach before st) : RInv before st := by
  induction h with
  | init => exact rinv_init before
  | alloc st h _ h0 hf ih => exact rinv_alloc before st h ih h0 hf
  | noResult st _ ih => exact rinv_noResult before st ih
  | expire st j _ ih => exact rinv_expire before st j ih

/-- The `plan_failed` loop: `for (j = 0; j < n_written; ++j) if (reg_h[j]) free(reg_h[j]);`. -/
def cleanup (live : Nat → Bool) (reg : Nat → Nat) : Nat → (Nat → Bool)
  | 0 => live
  | n + 1 => let l := cleanup live reg n; if reg n ≠ 0 then upd l (reg n) false else l

theorem cleanup_spec (live : Nat → Bool) (reg : Nat → Nat) (n h : Nat) :
    cleanup live reg n h = true ↔ (live h = true ∧ ¬ ∃ j, j < n ∧ reg j = h ∧ h ≠ 0) := by
  induction n with
  | zero => simp [cleanup]
  | succ n ih =>
    simp only [cleanup]
    split
    · rename_i hn
      simp only [upd]
      by_cases hx : h = reg n
      · subst hx; simp only [ite_true, Bool.false_eq_true, false_iff, not_and, Classical.not_not]
        intro _; exact ⟨n, by omega, rfl, hn⟩
      · simp only [hx, ite_false, ih]
        constructor
        · rintro ⟨h1, h2⟩
          refine ⟨h1, ?_⟩
          rintro ⟨j, hj, hr, hne⟩
          by_cases hjn : j = n
          · subst hjn; exact hx hr.symm
          · exact h2 ⟨j, by omega, hr, hne⟩
        · rintro ⟨h1, h2⟩
          exact ⟨h1, fun ⟨j, hj, hr, hne⟩ => h2 ⟨j, by omega, hr, hne⟩⟩
    · rename_i hn
      rw [ih]
      constructor
      · rintro ⟨h1, h2⟩
        refine ⟨h1, ?_⟩
        rintro ⟨j, hj, hr, hne⟩
        by_cases hjn : j = n
        · subst hjn; exact hne (hr ▸ (Classical.not_not.mp hn))
        · exact h2 ⟨j, by omega, hr, hne⟩
      · rintro ⟨h1, h2⟩
        exact ⟨h1, fun ⟨j, hj, hr, hne⟩ => h2 ⟨j, by omega, hr, hne⟩⟩

/-- Rollback conservation: after any failure, the live-handle set is exactly
    the caller's: `live_handles_after_error = live_handles_before`. -/
theorem rollback_restores_live (before : Nat → Bool) (st : RS) (h : Reach before st) :
    cleanup st.live st.reg st.written = before := by
  obtain ⟨hl, hb, _, _⟩ := reach_inv before st h
  funext x
  apply Bool.eq_iff_iff.mpr
  rw [cleanup_spec, hl x]
  constructor
  · rintro ⟨h1 | ⟨j, hj, hr, hn⟩, h2⟩
    · exact h1
    · exact absurd ⟨j, hj, hr, hn⟩ h2
  · intro h1
    refine ⟨Or.inl h1, ?_⟩
    rintro ⟨j, _, hr, hn⟩
    have := hb j (by rw [hr]; exact hn)
    rw [hr, h1] at this; cases this

/-- Count form over any handle universe `[0, N)`. -/
def liveCount (live : Nat → Bool) (N : Nat) : Nat := ((List.range N).filter live).length

theorem rollback_count (before : Nat → Bool) (st : RS) (h : Reach before st) (N : Nat) :
    liveCount (cleanup st.live st.reg st.written) N = liveCount before N := by
  rw [rollback_restores_live before st h]

/-- Caller handles are never freed by the rollback. -/
theorem rollback_never_frees_caller (before : Nat → Bool) (st : RS) (h : Reach before st)
    (j : Nat) (hj : st.reg j ≠ 0) : before (st.reg j) = false :=
  (reach_inv before st h).2.1 j hj

/-- No double free: when the rollback reaches `reg_h[j]`, that handle is still live. -/
theorem rollback_no_double_free (before : Nat → Bool) (st : RS) (h : Reach before st)
    (j : Nat) (hj : j < st.written) (h0 : st.reg j ≠ 0) :
    cleanup st.live st.reg j (st.reg j) = true := by
  obtain ⟨hl, _, hu, _⟩ := reach_inv before st h
  rw [cleanup_spec]
  refine ⟨(hl _).mpr (Or.inr ⟨j, hj, rfl, h0⟩), ?_⟩
  rintro ⟨k, hk, hr, _⟩
  have := hu j k h0 hr.symm
  omega

/-- Every handle a reachable state holds in a register is live, so the
    rollback frees only live slots. -/
theorem held_handles_live (before : Nat → Bool) (st : RS) (h : Reach before st)
    (j : Nat) (hj : j < st.written) (h0 : st.reg j ≠ 0) : st.live (st.reg j) = true :=
  ((reach_inv before st h).1 _).mpr (Or.inr ⟨j, hj, rfl, h0⟩)

end AlienML.Arena
