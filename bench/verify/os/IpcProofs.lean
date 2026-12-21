-- @alien-proof: design-spec
-- Abstract SPSC power-of-2 IPC ring FIFO refinement theorems (T6) proved over pinned AlienOSModel (zero concrete constants of its own; refined by extracted S1RefinementProofs.lean).
/-
  IpcProofs.lean -- Machine-Checked Proofs for T6: SPSC Power-of-2 IPC Ring FIFO Refinement
  (Init-only Lean 4)

  Proves (0 sorry, 0 axiom, 0 native_decide, 0 bv_decide):
    - Exact bitmask-to-modulo identity for power-of-2 rings: `idx &&& mask = idx % capacity`.
    - Wraparound non-collision: any two distinct live logical indices `a < b` with `b - a < capacity`
      map to strictly distinct physical ring slots `(a &&& mask) != (b &&& mask)`.
    - Inductive bounds invariant `pow < 64 /\ 0 <= tail - head <= capacity` preserved across
      `ipc_push` and `ipc_pop`.
    - Clean fail-closed overflow: `ipc_push` returns `none` iff the ring is full, without altering
      existing entries.
    - Mathematical FIFO queue refinement via `ring_to_list`:
        * `ipc_push r item = some r'  ->  ring_to_list r' = ring_to_list r ++ [item]`
        * `ipc_pop r = some (item, r') -> ring_to_list r = item :: ring_to_list r'`
    - Batch FIFO round-trip: pushing any list `xs` within remaining capacity and draining yields
      `xs` in exact FIFO order, regardless of arbitrary prior wraparound of `head` and `tail`.
    - Exact 64-bit unsigned counter modular wraparound refinement (`u64_ring_wrap_refines_nat`):
      for `head64 = BitVec.ofNat 64 head`, `tail64 = BitVec.ofNat 64 tail`, and `pow < 64`,
      `(tail64 - head64).toNat = tail - head` and `(idx64 &&& mask64).toNat = idx % 2^pow`
      even after `tail` wraps past `2^64` (`tail64 < head64`).

  Model scope note: this module verifies sequential `ipc_push` / `ipc_pop` FIFO semantics and
  64-bit modular counter arithmetic. Lock-free multi-core acquire/release memory-ordering
  interleavings sit outside this sequential transition model.
-/

import AlienOSModel

namespace AlienOS

/-! ## Power-of-2 Masking & Wraparound Non-Collision -/

theorem pow2_pos (k : Nat) : 0 < 2 ^ k := by
  induction k with
  | zero => decide
  | succ k ih =>
    rw [Nat.pow_succ]
    omega

theorem ring_cap_pos {α : Type} (r : SpscRing α) : 0 < r.capacity :=
  pow2_pos r.pow

theorem ring_mask_eq_mod {α : Type} (r : SpscRing α) (idx : Nat) :
    (idx &&& r.mask) = idx % r.capacity := by
  unfold SpscRing.mask SpscRing.capacity
  exact Nat.and_two_pow_sub_one_eq_mod idx r.pow

theorem ring_slot_index_lt {α : Type} (r : SpscRing α) (idx : Nat) :
    (idx &&& r.mask) < r.capacity := by
  rw [ring_mask_eq_mod]
  exact Nat.mod_lt idx (ring_cap_pos r)

theorem mod_ne_of_lt_diff {a b cap : Nat} (hlt : a < b) (hdiff : b - a < cap) :
    a % cap ≠ b % cap := by
  intro heq
  have hpos : 0 < cap := by omega
  have hb : b = a + (b - a) := by omega
  have ha_dm := Nat.div_add_mod a cap
  have hb_dm := Nat.div_add_mod b cap
  rw [heq] at ha_dm
  have hqa_le : a / cap ≤ b / cap := Nat.div_le_div_right (Nat.le_of_lt hlt)
  by_cases hq : a / cap = b / cap
  · rw [hq] at ha_dm; omega
  · have hq1 : a / cap + 1 ≤ b / cap := by omega
    have hmul : cap * (a / cap + 1) ≤ cap * (b / cap) := Nat.mul_le_mul_left cap hq1
    rw [Nat.mul_add, Nat.mul_one] at hmul
    omega

theorem ring_live_mask_distinct {α : Type} (r : SpscRing α) {a b : Nat}
    (hlt : a < b) (hdiff : b - a < r.capacity) :
    (a &&& r.mask) ≠ (b &&& r.mask) := by
  rw [ring_mask_eq_mod, ring_mask_eq_mod]
  exact mod_ne_of_lt_diff hlt hdiff

/-! ## Structural Properties of `ring_to_list` -/

theorem emptyRing_inv {α : Type} {pow : Nat} (hpow : pow < 64) (dflt : α) :
    RingInv (emptyRing pow dflt) := by
  refine ⟨hpow, Nat.le_refl 0, ?_⟩
  simp [emptyRing]

theorem emptyRing_to_list {α : Type} (pow : Nat) (dflt : α) :
    ring_to_list (emptyRing pow dflt) = [] := by
  simp [ring_to_list, emptyRing, ringToListAux]

private theorem ringToListAux_length {α : Type} (slots : Nat → α) (mask start n : Nat) :
    (ringToListAux slots mask start n).length = n := by
  induction n generalizing start with
  | zero => rfl
  | succ n ih => simp [ringToListAux, ih]

theorem ring_to_list_length {α : Type} (r : SpscRing α) :
    (ring_to_list r).length = r.tail - r.head :=
  ringToListAux_length r.slots r.mask r.head (r.tail - r.head)

theorem ring_to_list_length_le_cap {α : Type} {r : SpscRing α} (hinv : RingInv r) :
    (ring_to_list r).length ≤ r.capacity := by
  rw [ring_to_list_length]
  exact hinv.2.2

private theorem ringToListAux_snoc {α : Type} (slots : Nat → α) (mask start n : Nat) :
    ringToListAux slots mask start (n + 1) =
      ringToListAux slots mask start n ++ [slots ((start + n) &&& mask)] := by
  induction n generalizing start with
  | zero => simp [ringToListAux]
  | succ n ih =>
    change slots (start &&& mask) :: ringToListAux slots mask (start + 1) (n + 1) =
      slots (start &&& mask) :: ringToListAux slots mask (start + 1) n ++
        [slots ((start + (n + 1)) &&& mask)]
    rw [ih (start + 1)]
    have hadd : start + 1 + n = start + (n + 1) := by omega
    rw [hadd]
    rfl

private theorem ringToListAux_congr {α : Type} (s1 s2 : Nat → α) (mask start n : Nat)
    (h : ∀ k, start ≤ k → k < start + n → s1 (k &&& mask) = s2 (k &&& mask)) :
    ringToListAux s1 mask start n = ringToListAux s2 mask start n := by
  induction n generalizing start with
  | zero => rfl
  | succ n ih =>
    simp only [ringToListAux]
    have h0 := h start (Nat.le_refl _) (by omega)
    rw [h0]
    congr 1
    exact ih (start + 1) (fun k hk1 hk2 => h k (by omega) (by omega))

/-! ## T6: `ipc_push` No-Overflow, Non-Corruption & Snoc Refinement -/

theorem ipc_push_full_none {α : Type} {r : SpscRing α} (item : α)
    (hfull : r.tail - r.head ≥ r.capacity) :
    ipc_push r item = none := by
  simp [ipc_push, hfull]

theorem ipc_push_none_iff_full {α : Type} {r : SpscRing α} (hinv : RingInv r) (item : α) :
    ipc_push r item = none ↔ r.tail - r.head = r.capacity := by
  unfold ipc_push
  constructor
  · intro h
    split at h
    · rename_i hge
      have := hinv.2.2
      omega
    · cases h
  · intro heq
    have hge : r.tail - r.head ≥ r.capacity := by omega
    simp [hge]

theorem ipc_push_preserves_inv {α : Type} {r r' : SpscRing α} {item : α}
    (hinv : RingInv r) (h : ipc_push r item = some r') :
    RingInv r' ∧ r'.capacity = r.capacity ∧ r'.head = r.head ∧ r'.tail = r.tail + 1 := by
  unfold ipc_push at h
  split at h
  · cases h
  · rename_i hlt
    injection h with hr'
    subst hr'
    have hpow := hinv.1
    have h1 := hinv.2.1
    refine ⟨⟨hpow, ?_, ?_⟩, rfl, rfl, rfl⟩
    · dsimp only; omega
    · dsimp only [SpscRing.capacity] at hlt ⊢
      omega

theorem ipc_push_no_corrupt_existing {α : Type} {r r' : SpscRing α} {item : α}
    (hinv : RingInv r) (h : ipc_push r item = some r')
    {k : Nat} (hk1 : r.head ≤ k) (hk2 : k < r.tail) :
    r'.slots (k &&& r'.mask) = r.slots (k &&& r.mask) := by
  unfold ipc_push at h
  split at h
  · cases h
  · rename_i hlt
    injection h with hr'
    subst hr'
    have hdiff : r.tail - k < r.capacity := by
      have := hinv.2.1
      omega
    have hne : (k &&& r.mask) ≠ (r.tail &&& r.mask) :=
      ring_live_mask_distinct r hk2 hdiff
    have hbeq : ((k &&& r.mask) == (r.tail &&& r.mask)) = false := beq_false_of_ne hne
    have hmask : ({ pow := r.pow, head := r.head, tail := r.tail + 1,
                    slots := fun i => if i == (r.tail &&& r.mask) then item else r.slots i } : SpscRing α).mask =
                 r.mask := rfl
    dsimp only
    rw [hmask, hbeq]
    rfl

theorem ipc_push_refines_snoc {α : Type} {r r' : SpscRing α} {item : α}
    (hinv : RingInv r) (h : ipc_push r item = some r') :
    ring_to_list r' = ring_to_list r ++ [item] := by
  unfold ipc_push at h
  split at h
  · cases h
  · rename_i hlt
    injection h with hr'
    subst hr'
    unfold ring_to_list
    have hlen : r.tail + 1 - r.head = (r.tail - r.head) + 1 := by
      have := hinv.2.1; omega
    dsimp only
    rw [hlen, ringToListAux_snoc]
    have hlast : r.head + (r.tail - r.head) = r.tail := by
      have := hinv.2.1; omega
    rw [hlast]
    have hmask : ({ pow := r.pow, head := r.head, tail := r.tail + 1,
                    slots := fun i => if i == (r.tail &&& r.mask) then item else r.slots i } : SpscRing α).mask =
                 r.mask := rfl
    rw [hmask]
    simp only [beq_self_eq_true, ↓reduceIte]
    congr 1
    apply ringToListAux_congr
    intro k hk1 hk2
    have hklt : k < r.tail := by
      have := hinv.2.1; omega
    have hdiff : r.tail - k < r.capacity := by
      have := hinv.2.1; omega
    have hne : (k &&& r.mask) ≠ (r.tail &&& r.mask) :=
      ring_live_mask_distinct r hklt hdiff
    have hbeq : ((k &&& r.mask) == (r.tail &&& r.mask)) = false := beq_false_of_ne hne
    simp [hbeq]

/-! ## T6: `ipc_pop` Empty Safety & Cons Refinement -/

theorem ipc_pop_empty_none {α : Type} {r : SpscRing α} (hempty : r.head = r.tail) :
    ipc_pop r = none := by
  simp [ipc_pop, hempty]

theorem ipc_pop_none_iff_empty {α : Type} {r : SpscRing α} (hinv : RingInv r) :
    ipc_pop r = none ↔ ring_to_list r = [] := by
  unfold ipc_pop
  constructor
  · intro h
    split at h
    · rename_i heq
      have hht : r.head = r.tail := eq_of_beq heq
      unfold ring_to_list
      have h0 : r.tail - r.head = 0 := by omega
      rw [h0]; rfl
    · cases h
  · intro hnil
    have hlen : (ring_to_list r).length = 0 := by rw [hnil]; rfl
    rw [ring_to_list_length] at hlen
    have h1 := hinv.2.1
    have hht : r.head = r.tail := by omega
    simp [hht]

theorem ipc_pop_preserves_inv {α : Type} {r r' : SpscRing α} {item : α}
    (hinv : RingInv r) (h : ipc_pop r = some (item, r')) :
    RingInv r' ∧ r'.capacity = r.capacity ∧ r'.head = r.head + 1 ∧ r'.tail = r.tail := by
  unfold ipc_pop at h
  split at h
  · cases h
  · rename_i hne
    have hne' : r.head ≠ r.tail := ne_of_beq_false (Bool.eq_false_iff.mpr hne)
    injection h with hp
    have hr' : { pow := r.pow, head := r.head + 1, tail := r.tail, slots := r.slots } = r' :=
      congrArg Prod.snd hp
    subst hr'
    have hpow := hinv.1
    have h1 := hinv.2.1
    have h2 := hinv.2.2
    refine ⟨⟨hpow, ?_, ?_⟩, rfl, rfl, rfl⟩
    · dsimp only; omega
    · dsimp only [SpscRing.capacity] at h2 ⊢
      omega

theorem ipc_pop_refines_cons {α : Type} {r r' : SpscRing α} {item : α}
    (hinv : RingInv r) (h : ipc_pop r = some (item, r')) :
    ring_to_list r = item :: ring_to_list r' := by
  unfold ipc_pop at h
  split at h
  · cases h
  · rename_i hne
    have hne' : r.head ≠ r.tail := ne_of_beq_false (Bool.eq_false_iff.mpr hne)
    injection h with hp
    have hitem : r.slots (r.head &&& r.mask) = item := congrArg Prod.fst hp
    have hr' : { pow := r.pow, head := r.head + 1, tail := r.tail, slots := r.slots } = r' :=
      congrArg Prod.snd hp
    subst hitem
    subst hr'
    unfold ring_to_list
    have h1 := hinv.2.1
    have hstep : r.tail - r.head = (r.tail - (r.head + 1)) + 1 := by omega
    rw [hstep]
    rfl

/-! ## Multi-Step Batch FIFO Preservation (Across Arbitrary Wraparound) -/

/-- Enqueue a list of items in order; fails cleanly (`none`) if capacity is exceeded. -/
def ipc_push_list {α : Type} (r : SpscRing α) : List α → Option (SpscRing α)
  | [] => some r
  | x :: xs =>
    match ipc_push r x with
    | none => none
    | some r1 => ipc_push_list r1 xs

/-- Dequeue `n` items in order; returns `(popped, r')` if at least `n` items are queued. -/
def ipc_pop_n {α : Type} (r : SpscRing α) : Nat → Option (List α × SpscRing α)
  | 0 => some ([], r)
  | n + 1 =>
    match ipc_pop r with
    | none => none
    | some (x, r1) =>
      match ipc_pop_n r1 n with
      | none => none
      | some (xs, r2) => some (x :: xs, r2)

theorem ipc_push_list_refines {α : Type} (xs : List α) {r : SpscRing α}
    (hinv : RingInv r) (hroom : (r.tail - r.head) + xs.length ≤ r.capacity) :
    ∃ r', ipc_push_list r xs = some r' ∧
      RingInv r' ∧
      r'.capacity = r.capacity ∧
      ring_to_list r' = ring_to_list r ++ xs := by
  induction xs generalizing r with
  | nil =>
    exact ⟨r, rfl, hinv, rfl, by simp⟩
  | cons x xs ih =>
    have hlt : ¬ (r.tail - r.head ≥ r.capacity) := by
      simp only [List.length_cons] at hroom; omega
    have hpush : ∃ r1, ipc_push r x = some r1 := by
      unfold ipc_push; simp [hlt]
    rcases hpush with ⟨r1, hr1⟩
    have ⟨hinv1, hcap1, hhead1, htail1⟩ := ipc_push_preserves_inv hinv hr1
    have hsnoc := ipc_push_refines_snoc hinv hr1
    have hroom1 : (r1.tail - r1.head) + xs.length ≤ r1.capacity := by
      simp only [List.length_cons] at hroom
      have := hinv.2.1
      rw [hcap1, hhead1, htail1]
      omega
    rcases ih hinv1 hroom1 with ⟨r2, hr2, hinv2, hcap2, hlist2⟩
    refine ⟨r2, ?_, hinv2, hcap2.trans hcap1, ?_⟩
    · simp [ipc_push_list, hr1, hr2]
    · rw [hlist2, hsnoc, List.append_assoc]
      rfl

theorem ipc_pop_n_refines {α : Type} (n : Nat) {r : SpscRing α}
    (hinv : RingInv r) (hlen : n ≤ (ring_to_list r).length) :
    ∃ xs r', ipc_pop_n r n = some (xs, r') ∧
      RingInv r' ∧
      xs.length = n ∧
      ring_to_list r = xs ++ ring_to_list r' := by
  induction n generalizing r with
  | zero =>
    exact ⟨[], r, rfl, hinv, rfl, rfl⟩
  | succ n ih =>
    have hnonempty : ring_to_list r ≠ [] := by
      intro hnil; rw [hnil] at hlen; simp at hlen
    have hpop : ∃ x r1, ipc_pop r = some (x, r1) := by
      cases hp : ipc_pop r with
      | none =>
        exfalso
        exact hnonempty ((ipc_pop_none_iff_empty hinv).mp hp)
      | some p => exact ⟨p.1, p.2, rfl⟩
    rcases hpop with ⟨x, r1, hr1⟩
    have ⟨hinv1, _, _, _⟩ := ipc_pop_preserves_inv hinv hr1
    have hcons := ipc_pop_refines_cons hinv hr1
    have hlen1 : n ≤ (ring_to_list r1).length := by
      rw [hcons, List.length_cons] at hlen; omega
    rcases ih hinv1 hlen1 with ⟨xs, r2, hr2, hinv2, hxs_len, hlist1⟩
    refine ⟨x :: xs, r2, ?_, hinv2, by simp [hxs_len], ?_⟩
    · simp [ipc_pop_n, hr1, hr2]
    · rw [hcons, hlist1]
      rfl

/-- Exact FIFO round-trip theorem: pushing any list `xs` (of length `≤ capacity`) into ANY
    empty ring (even after arbitrary prior wraparound where `head = tail = N`) and popping
    `xs.length` items returns `xs` verbatim in exact FIFO order and leaves the ring empty. -/
theorem ipc_fifo_exact_roundtrip {α : Type} {r : SpscRing α} (xs : List α)
    (hpow : r.pow < 64) (hempty : r.head = r.tail) (hfit : xs.length ≤ r.capacity) :
    ∃ r1 r2,
      ipc_push_list r xs = some r1 ∧
      ipc_pop_n r1 xs.length = some (xs, r2) ∧
      ring_to_list r2 = [] ∧
      RingInv r2 := by
  have hinv : RingInv r := ⟨hpow, by omega, by omega⟩
  have hroom : (r.tail - r.head) + xs.length ≤ r.capacity := by omega
  rcases ipc_push_list_refines xs hinv hroom with ⟨r1, hpush, hinv1, _, hlist1⟩
  have hr0 : ring_to_list r = [] := by
    unfold ring_to_list
    have h0 : r.tail - r.head = 0 := by omega
    rw [h0]; rfl
  rw [hr0, List.nil_append] at hlist1
  have hlen1 : xs.length ≤ (ring_to_list r1).length := by rw [hlist1]; exact Nat.le_refl _
  rcases ipc_pop_n_refines xs.length hinv1 hlen1 with ⟨ys, r2, hpop, hinv2, hylen, hsplit⟩
  rw [hlist1] at hsplit
  have hrem_len : (ring_to_list r2).length = 0 := by
    have := congrArg List.length hsplit
    rw [List.length_append, hylen] at this
    omega
  have hr2_nil : ring_to_list r2 = [] := List.eq_nil_of_length_eq_zero hrem_len
  rw [hr2_nil, List.append_nil] at hsplit
  subst hsplit
  exact ⟨r1, r2, hpush, hpop, hr2_nil, hinv2⟩

/-! ## Real 64-Bit Unsigned Counter Modular Wraparound Refinement -/

private theorem pow2_lt_pow2_64 {pow : Nat} (hpow : pow < 64) : 2 ^ pow < 2 ^ 64 :=
  Nat.pow_lt_pow_right (by decide) hpow

private theorem mod_pow2_64_mod_pow {x pow : Nat} (hpow : pow < 64) :
    (x % 2 ^ 64) % 2 ^ pow = x % 2 ^ pow := by
  have hdiv : 2 ^ pow ∣ 2 ^ 64 := Nat.pow_dvd_pow 2 (Nat.le_of_lt hpow)
  exact Nat.mod_mod_of_dvd x hdiv

/-- Exact 64-bit wrapping-counter refinement for power-of-2 SPSC rings (`pow < 64`):
    representing unbounded `Nat` counters `head` and `tail` as wrapping `BitVec 64` machine words
    `head64 = BitVec.ofNat 64 head`, `tail64 = BitVec.ofNat 64 tail` preserves:
    1. Exact occupancy `(tail64 - head64).toNat = tail - head` even after `tail` wraps past `2^64`
       so that `tail64.toNat < head64.toNat`
    2. Exact physical slot index `(tail64 &&& mask64).toNat = tail % 2^pow` and
       `(head64 &&& mask64).toNat = head % 2^pow`
    3. Exact full-ring and empty-ring predicate equivalence. -/
theorem u64_ring_wrap_refines_nat {head tail pow : Nat}
    (hpow : pow < 64) (hle : head ≤ tail) (hcap : tail - head ≤ 2 ^ pow) :
    let head64 : BitVec 64 := BitVec.ofNat 64 head
    let tail64 : BitVec 64 := BitVec.ofNat 64 tail
    let mask64 : BitVec 64 := BitVec.ofNat 64 (2 ^ pow - 1)
    (tail64 - head64).toNat = tail - head ∧
    (tail64 &&& mask64).toNat = tail % 2 ^ pow ∧
    (head64 &&& mask64).toNat = head % 2 ^ pow ∧
    (((tail64 - head64).toNat ≥ 2 ^ pow) ↔ (tail - head ≥ 2 ^ pow)) ∧
    ((head64 == tail64) = decide (head = tail)) := by
  have hlt64 : 2 ^ pow < 2 ^ 64 := pow2_lt_pow2_64 hpow
  have hd_lt : tail - head < 2 ^ 64 := Nat.lt_of_le_of_lt hcap hlt64
  have hdiff_eq : (BitVec.ofNat 64 tail - BitVec.ofNat 64 head).toNat = tail - head := by
    have hsum : tail = head + (tail - head) := by omega
    have hbv : BitVec.ofNat 64 tail = BitVec.ofNat 64 head + BitVec.ofNat 64 (tail - head) := by
      have h1 : BitVec.ofNat 64 (head + (tail - head)) =
          BitVec.ofNat 64 head + BitVec.ofNat 64 (tail - head) := BitVec.ofNat_add _ _
      rw [← hsum] at h1
      exact h1
    rw [hbv, BitVec.add_comm, BitVec.add_sub_cancel, BitVec.toNat_ofNat]
    exact Nat.mod_eq_of_lt hd_lt
  have hmask_lt : 2 ^ pow - 1 < 2 ^ 64 := by omega
  have hmask_eq : ∀ x : Nat,
      (BitVec.ofNat 64 x &&& BitVec.ofNat 64 (2 ^ pow - 1)).toNat = x % 2 ^ pow := by
    intro x
    rw [BitVec.toNat_and, BitVec.toNat_ofNat, BitVec.toNat_ofNat,
        Nat.mod_eq_of_lt hmask_lt, Nat.and_two_pow_sub_one_eq_mod, mod_pow2_64_mod_pow hpow]
  refine ⟨hdiff_eq, hmask_eq tail, hmask_eq head, ?_, ?_⟩
  · rw [hdiff_eq]
  · by_cases heq : head = tail
    · subst heq; simp
    · have hne_d : tail - head ≠ 0 := by omega
      have hne_bv : BitVec.ofNat 64 head ≠ BitVec.ofNat 64 tail := by
        intro hbv
        rw [hbv, BitVec.sub_self, BitVec.toNat_zero] at hdiff_eq
        exact hne_d hdiff_eq.symm
      simp [beq_false_of_ne hne_bv, heq]

/-- 64-bit wrapping-counter push step refinement: when `ipc_push r v = some r'`, incrementing the
    machine `BitVec 64` tail counter by `1#64` matches `BitVec.ofNat 64 r'.tail` and preserves exact
    modulo-`2^64` occupancy (`r'.tail - r'.head`) and slot-index mapping. -/
theorem u64_push_refines {α : Type} {r r' : SpscRing α} {v : α}
    (hinv : RingInv r) (hpush : ipc_push r v = some r') :
    let head64 : BitVec 64 := BitVec.ofNat 64 r.head
    let tail64 : BitVec 64 := BitVec.ofNat 64 r.tail
    let mask64 : BitVec 64 := BitVec.ofNat 64 (2 ^ r.pow - 1)
    let tail64' : BitVec 64 := tail64 + 1#64
    tail64' = BitVec.ofNat 64 r'.tail ∧
    head64 = BitVec.ofNat 64 r'.head ∧
    (tail64' - head64).toNat = r'.tail - r'.head ∧
    (tail64' &&& mask64).toNat = r'.tail % 2 ^ r'.pow := by
  have ⟨hinv', _, hhead, htail⟩ := ipc_push_preserves_inv hinv hpush
  have hpowEq : r'.pow = r.pow := by
    unfold ipc_push at hpush; split at hpush
    · cases hpush
    · injection hpush with h; subst h; rfl
  have htail64 : BitVec.ofNat 64 r.tail + 1#64 = BitVec.ofNat 64 r'.tail := by
    rw [htail, ← BitVec.ofNat_add]
  have ⟨hocc, htm, _, _, _⟩ := u64_ring_wrap_refines_nat hinv'.1 hinv'.2.1 hinv'.2.2
  refine ⟨htail64, by rw [hhead], ?_, ?_⟩
  · rw [htail64, ← hhead]; exact hocc
  · rw [htail64, ← hpowEq]; exact htm

/-- 64-bit wrapping-counter pop step refinement: when `ipc_pop r = some (v, r')`, incrementing the
    machine `BitVec 64` head counter by `1#64` matches `BitVec.ofNat 64 r'.head` and preserves exact
    modulo-`2^64` occupancy (`r'.tail - r'.head`) and slot-index mapping. -/
theorem u64_pop_refines {α : Type} {r r' : SpscRing α} {v : α}
    (hinv : RingInv r) (hpop : ipc_pop r = some (v, r')) :
    let head64 : BitVec 64 := BitVec.ofNat 64 r.head
    let tail64 : BitVec 64 := BitVec.ofNat 64 r.tail
    let mask64 : BitVec 64 := BitVec.ofNat 64 (2 ^ r.pow - 1)
    let head64' : BitVec 64 := head64 + 1#64
    head64' = BitVec.ofNat 64 r'.head ∧
    tail64 = BitVec.ofNat 64 r'.tail ∧
    (tail64 - head64').toNat = r'.tail - r'.head ∧
    (head64' &&& mask64).toNat = r'.head % 2 ^ r'.pow := by
  have ⟨hinv', _, hhead, htail⟩ := ipc_pop_preserves_inv hinv hpop
  have hpowEq : r'.pow = r.pow := by
    unfold ipc_pop at hpop; split at hpop
    · cases hpop
    · injection hpop with h; injection h with _ hr; subst hr; rfl
  have hhead64 : BitVec.ofNat 64 r.head + 1#64 = BitVec.ofNat 64 r'.head := by
    rw [hhead, ← BitVec.ofNat_add]
  have ⟨hocc, _, hhm, _, _⟩ := u64_ring_wrap_refines_nat hinv'.1 hinv'.2.1 hinv'.2.2
  refine ⟨hhead64, by rw [htail], ?_, ?_⟩
  · rw [hhead64, ← htail]; exact hocc
  · rw [hhead64, ← hpowEq]; exact hhm

/-- Concrete 64-bit counter wraparound witness where `tail` crosses `2^64` so `tail64 < head64`
    (`head64 = 0xFFFFFFFFFFFFFFFE`, `tail64 = 0x0000000000000001`, `pow = 4`, capacity 16),
    confirming modular subtraction recovers exact occupancy `3` and slot index `1`. -/
theorem u64_wraparound_witness :
    let head := 2 ^ 64 - 2
    let tail := 2 ^ 64 + 1
    let head64 : BitVec 64 := BitVec.ofNat 64 head
    let tail64 : BitVec 64 := BitVec.ofNat 64 tail
    let mask64 : BitVec 64 := BitVec.ofNat 64 (2 ^ 4 - 1)
    tail64.toNat < head64.toNat ∧
    (tail64 - head64).toNat = 3 ∧
    (tail64 &&& mask64).toNat = 1 ∧
    (head64 &&& mask64).toNat = 14 :=
  ⟨by decide, by decide, by decide, by decide⟩

end AlienOS
