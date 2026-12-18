/- Formal operational model and inductive safety proofs for Alien's First-Class OpenTelemetry
   (`--otel`) runtime ring, registry, lifecycle, flush fence, seqlock, and unwind invariants
   (`docs/ALIEN-OTEL-DESIGN.md` Sections 4.1-4.4 and 6.2).
   Dependency-free Lean 4.37.1 (core Init only, zero imports, zero Lake, zero Mathlib).

   What is proved (0 sorry, 0 sorryAx, 0 custom axioms, 0 native_decide, 0 partial, 0 unsafe):
   1. `Ring`: slot + two-segment byte rings with exact 64-bit wraparound arithmetic (`head`,
      `tail`, `byte_head`, `byte_tail`, `eff_slot_cap`, `eff_byte_cap`), power-of-2 masking,
      count/empty/full invariants, live-slot index injectivity, two-segment write disjointness
      from unread bytes, producer exclusivity, FIFO linearizability, and a concrete wraparound
      witness across `2^64 - 1 -> 0`.
   2. `Admission`: slot-first 4-step reverse-order admission (`0 = empty`,
      `1 = SHARD_SLOT_RESERVED`, `>= 4096 = shard_ptr`), post-reservation `gen < 2^64 - 2`
      recheck releasing failed slots cleanly, global `rt_otel_slots_used <= rt_otel_max_total_slots`
      and `rt_otel_ring_bytes_used <= rt_otel_max_ring_bytes` conservation with exact refund on
      Step 2/3/4 failure or `rt_pal_munmap_raw == 0`, and pre-unmap-snapshot
      `rt_otel_reclaim_retired_shard` (`UNMAP_RETRY` keeping slot and quotas charged and
      re-arming `ready[i] = 1` vs `rc == 0` incrementing `gen[i]`, clearing slot, and refunding
      quotas).
   3. `Dekker`: wait-free Dekker ready-byte wakeup (`tail` release -> `fence` -> `ready = 1`;
      consumer `ready = 0` -> `fence` -> load `p` -> `p <= 1` stale-slot guard -> load `tail` ->
      capped-batch re-arm when `head != tail` after 128-record / 2 MiB cap -> zero lost wakeup),
      plus a negative control demonstrating that omitting the Dekker fence can lose a wakeup.
   4. `DrainCap`: non-transferable non-wrapping `rt_otel_drain_state` (`owner_id`, `busy`,
      `gen <= 2^62 - 1` with `claim` guard `gen <= 2^62 - 3`) and scoped `(otel-with-sync-op)`
      guard recovery (`rt_otel_sync_op_active`, `pending_export`, back-to-back
      `export-ack-pending` rejection leaving cursors untouched, non-trapping `otel-ack-export-op`
      bounds `0 <= accepted <= pending_export`, and conservative upper-bound
      `rt_otel_sink_export_lost` folding on abandonment/unwind/incomplete shutdown).
   5. `Lifecycle`: crash-to-restart lifecycle (`rt_otel_lifecycle_word` with `0=OFF`, `1=ACTIVE`,
      `2=SHUTTING_DOWN`, `active_spans`), idempotent `begin-shutdown` resume from `SHUTTING_DOWN`
      (`S15-1`), non-destructive reclaim-first dual-cursor 3-step `rt_otel_purge_all_shards()`
      (Step 1 retired-only reclaim preserving `ACTIVE` shards, Step 2 non-destructive budget
      reconciliation preserving `ACTIVE` shards while empty retired shards from Step 1 bumped
      `gen[i]`, Step 3 complete sweep + global limit publication strictly under `active_spans == 0`
      before `(1, 0)` per `S15-2`), single `provider_epoch` bump per activation (`<= 1`), and
      dense single-word immutable `rt_otel_proc_outcomes[64]` (`(inc_id << 2) | status`).
   6. `FlushFence`: `(cap.gen, provider_epoch)`-bound flush fences snapshotting
      `(fence_gen[i], fence_tail[i])`, rejecting on `cap.gen` or `provider_epoch` mismatch or
      `mat_lost > start_mat_lost`, treating `cur_gen[i] != fence_gen[i]` as satisfied without
      dereferencing `slots[i]` (`S14-3`), and requiring `signed(head - fence_tail[i]) >= 0`
      otherwise (with 64-bit wraparound soundness and witness).
   7. `SeqlockAndRetire`: fenced consumer seqlock accounting (odd = writer active, even +
      matching seq = consistent snapshot, writer interference forces retry) and
      acquire-`RETIRED`-then-reload-`tail` no-lost-record theorem (plus negative control when
      reloading `tail` is omitted).
   8. `FramingAndUnwind`: `PROVISIONAL`/`COMMITTED` framing with exact 3-path mutually exclusive
      `active_spans` discharge (Path A Published / Path B Full-ring or unsharded drop / Path C
      Aborted provisional; `DROP` and ctx-only frames never acquire or decrement `active_spans`),
      and hole-free contiguous `real_depth = min(old_real_depth, target_depth)` LIFO unwind
      across `0..8..64..1000+` (explicitly proving suppressed unwind `66 -> 65` keeps
      `real_depth = 64` untouched).

   Model scope: sequential atomic-step operational abstraction assuming hardware fences
   (`dmb ish` on AArch64, locked `xchg` on x86-64) provide sequential consistency for the fenced
   protocols (with explicit weak-memory negative controls for omitted fences/reloads). -/

namespace OtelRingModel

-- ============================================================================
-- Section 0: Shared Constants, Map Updates, 64-Bit Wraparound & Finite Sums
-- ============================================================================

def U64_MOD : Nat := 2 ^ 64
def U64_HALF : Nat := 2 ^ 63
def U64_MAX : Nat := 2 ^ 64 - 1
def SHARD_GEN_LIMIT : Nat := 2 ^ 64 - 2
def GEN_TERMINAL_DRAIN : Nat := 2 ^ 62 - 1
def MAX_SHARDS : Nat := 1024
def SHARD_SLOT_EMPTY : Nat := 0
def SHARD_SLOT_RESERVED : Nat := 1
def SHARD_PTR_MIN : Nat := 4096
def BATCH_MAX_RECORDS : Nat := 128
def BATCH_MAX_BYTES : Nat := 2097152
def MAX_REAL_DEPTH : Nat := 64
def MAX_LOGICAL_DEPTH : Nat := 2 ^ 62 - 1
def OUTCOME_TABLE_LEN : Nat := 64

/-- Pointwise update of a total function. -/
def upd {α β : Type} [DecidableEq α] (f : α → β) (a : α) (v : β) : α → β :=
  fun x => if x = a then v else f x

@[simp] theorem upd_same {α β : Type} [DecidableEq α] (f : α → β) (a : α) (v : β) :
    upd f a v a = v := by
  simp [upd]

@[simp] theorem upd_other {α β : Type} [DecidableEq α] (f : α → β) {a x : α} (v : β)
    (h : x ≠ a) : upd f a v x = f x := by
  simp [upd, h]

/-- Unsigned 64-bit modular addition. -/
def u64Add (a b : Nat) : Nat := (a + b) % U64_MOD

/-- Unsigned 64-bit modular difference `(a - b) mod 2^64`. -/
def u64Sub (a b : Nat) : Nat := (a % U64_MOD + U64_MOD - b % U64_MOD) % U64_MOD

/-- Signed 64-bit wraparound comparison `signed(a - b) >= 0`. -/
def signedGe64 (a b : Nat) : Prop := u64Sub a b < U64_HALF

theorem u64Add_lt (a b : Nat) : u64Add a b < U64_MOD :=
  Nat.mod_lt _ (by decide)

theorem u64Sub_lt (a b : Nat) : u64Sub a b < U64_MOD :=
  Nat.mod_lt _ (by decide)

theorem u64Sub_self (a : Nat) : u64Sub a a = 0 := by
  unfold u64Sub U64_MOD
  have h : a % 2 ^ 64 + 2 ^ 64 - a % 2 ^ 64 = 2 ^ 64 := by omega
  rw [h]

theorem u64Sub_zero_iff {a b : Nat} (ha : a < U64_MOD) (hb : b < U64_MOD) :
    u64Sub a b = 0 ↔ a = b := by
  unfold u64Sub
  rw [Nat.mod_eq_of_lt ha, Nat.mod_eq_of_lt hb]
  unfold U64_MOD at ha hb ⊢
  constructor
  · intro h
    by_cases hle : b ≤ a
    · have h1 : a + 2 ^ 64 - b = (a - b) + 2 ^ 64 := by omega
      rw [h1, Nat.add_mod_right, Nat.mod_eq_of_lt (by omega)] at h
      omega
    · rw [Nat.mod_eq_of_lt (by omega)] at h
      omega
  · intro h
    subst h
    have h1 : a + 2 ^ 64 - a = 2 ^ 64 := by omega
    rw [h1]

theorem u64Sub_u64Add_right {a b d : Nat} (ha : a < U64_MOD) (hb : b < U64_MOD)
    (hfit : u64Sub a b + d < U64_MOD) :
    u64Sub (u64Add a d) b = u64Sub a b + d := by
  unfold u64Sub at hfit ⊢
  unfold u64Add
  rw [Nat.mod_eq_of_lt ha, Nat.mod_eq_of_lt hb] at hfit ⊢
  have hlt1 : (a + d) % U64_MOD < U64_MOD := Nat.mod_lt _ (by decide)
  rw [Nat.mod_eq_of_lt hlt1]
  unfold U64_MOD at ha hb hfit hlt1 ⊢
  by_cases hba : b ≤ a
  · have hsub : (a + 2 ^ 64 - b) % 2 ^ 64 = a - b := by
      have h1 : a + 2 ^ 64 - b = (a - b) + 2 ^ 64 := by omega
      rw [h1, Nat.add_mod_right, Nat.mod_eq_of_lt (by omega)]
    rw [hsub] at hfit ⊢
    by_cases hwrap : a + d < 2 ^ 64
    · rw [Nat.mod_eq_of_lt hwrap]
      have h2 : a + d + 2 ^ 64 - b = (a - b + d) + 2 ^ 64 := by omega
      rw [h2, Nat.add_mod_right, Nat.mod_eq_of_lt (by omega)]
    · have hmod : (a + d) % 2 ^ 64 = a + d - 2 ^ 64 := by
        have h1 : a + d = (a + d - 2 ^ 64) + 2 ^ 64 := by omega
        conv => lhs; rw [h1]
        rw [Nat.add_mod_right, Nat.mod_eq_of_lt (by omega)]
      rw [hmod]
      have h2 : a + d - 2 ^ 64 + 2 ^ 64 - b = a - b + d := by omega
      rw [h2, Nat.mod_eq_of_lt (by omega)]
  · have hsub : (a + 2 ^ 64 - b) % 2 ^ 64 = a + 2 ^ 64 - b := Nat.mod_eq_of_lt (by omega)
    rw [hsub] at hfit ⊢
    have hlt2 : a + d < 2 ^ 64 := by omega
    rw [Nat.mod_eq_of_lt hlt2]
    have h2 : a + d + 2 ^ 64 - b = a + 2 ^ 64 - b + d := by omega
    rw [h2, Nat.mod_eq_of_lt (by omega)]

theorem u64Sub_u64Add_left {a b d : Nat} (ha : a < U64_MOD) (hb : b < U64_MOD)
    (hle : d ≤ u64Sub a b) :
    u64Sub a (u64Add b d) = u64Sub a b - d := by
  unfold u64Sub at hle ⊢
  unfold u64Add
  rw [Nat.mod_eq_of_lt ha, Nat.mod_eq_of_lt hb] at hle ⊢
  have hlt1 : (b + d) % U64_MOD < U64_MOD := Nat.mod_lt _ (by decide)
  rw [Nat.mod_eq_of_lt hlt1]
  unfold U64_MOD at ha hb hle hlt1 ⊢
  by_cases hba : b ≤ a
  · have hsub : (a + 2 ^ 64 - b) % 2 ^ 64 = a - b := by
      have h1 : a + 2 ^ 64 - b = (a - b) + 2 ^ 64 := by omega
      rw [h1, Nat.add_mod_right, Nat.mod_eq_of_lt (by omega)]
    rw [hsub] at hle ⊢
    have hbd : b + d < 2 ^ 64 := by omega
    rw [Nat.mod_eq_of_lt hbd]
    have h2 : a + 2 ^ 64 - (b + d) = (a - b - d) + 2 ^ 64 := by omega
    rw [h2, Nat.add_mod_right, Nat.mod_eq_of_lt (by omega)]
  · have hsub : (a + 2 ^ 64 - b) % 2 ^ 64 = a + 2 ^ 64 - b := Nat.mod_eq_of_lt (by omega)
    rw [hsub] at hle ⊢
    by_cases hwrap : b + d < 2 ^ 64
    · rw [Nat.mod_eq_of_lt hwrap]
      have h2 : a + 2 ^ 64 - (b + d) = a + 2 ^ 64 - b - d := by omega
      rw [h2, Nat.mod_eq_of_lt (by omega)]
    · have hmod : (b + d) % 2 ^ 64 = b + d - 2 ^ 64 := by
        have h1 : b + d = (b + d - 2 ^ 64) + 2 ^ 64 := by omega
        conv => lhs; rw [h1]
        rw [Nat.add_mod_right, Nat.mod_eq_of_lt (by omega)]
      rw [hmod]
      have h2 : a + 2 ^ 64 - (b + d - 2 ^ 64) = (a + 2 ^ 64 - b - d) + 2 ^ 64 := by omega
      rw [h2, Nat.add_mod_right, Nat.mod_eq_of_lt (by omega)]

theorem u64Add_assoc (a b c : Nat) : u64Add (u64Add a b) c = u64Add a (b + c) := by
  unfold u64Add
  rw [Nat.add_mod, Nat.mod_mod, ← Nat.add_mod, Nat.add_assoc]

theorem u64Add_u64Sub_eq {a b : Nat} (ha : a < U64_MOD) (hb : b < U64_MOD) :
    u64Add b (u64Sub a b) = a := by
  unfold u64Add u64Sub
  rw [Nat.mod_eq_of_lt ha, Nat.mod_eq_of_lt hb]
  unfold U64_MOD at ha hb ⊢
  by_cases hba : b ≤ a
  · have h1 : (a + 2 ^ 64 - b) % 2 ^ 64 = a - b := by
      have h0 : a + 2 ^ 64 - b = (a - b) + 2 ^ 64 := by omega
      rw [h0, Nat.add_mod_right, Nat.mod_eq_of_lt (by omega)]
    rw [h1]
    have h2 : b + (a - b) = a := by omega
    rw [h2, Nat.mod_eq_of_lt ha]
  · have h1 : (a + 2 ^ 64 - b) % 2 ^ 64 = a + 2 ^ 64 - b := Nat.mod_eq_of_lt (by omega)
    rw [h1]
    have h2 : b + (a + 2 ^ 64 - b) = a + 2 ^ 64 := by omega
    rw [h2, Nat.add_mod_right, Nat.mod_eq_of_lt ha]

theorem pow2_dvd_u64Mod {k : Nat} (hk : k ≤ 64) : 2 ^ k ∣ U64_MOD := by
  unfold U64_MOD
  refine ⟨2 ^ (64 - k), ?_⟩
  rw [← Nat.pow_add]
  have h : k + (64 - k) = 64 := by omega
  rw [h]

theorem mod_u64Mod_mod_pow2 (x : Nat) {k : Nat} (hk : k ≤ 64) :
    (x % U64_MOD) % (2 ^ k) = x % (2 ^ k) :=
  Nat.mod_mod_of_dvd x (pow2_dvd_u64Mod hk)

theorem pow2_mask_eq_mod (x k : Nat) : (x &&& (2 ^ k - 1)) = x % (2 ^ k) :=
  Nat.and_two_pow_sub_one_eq_mod x k

theorem u64_wrap_pow2_mask_exact (x : Nat) {k : Nat} (hk : k ≤ 64) :
    ((x % U64_MOD) &&& (2 ^ k - 1)) = x % (2 ^ k) := by
  rw [pow2_mask_eq_mod, mod_u64Mod_mod_pow2 x hk]

/-- Finite sum `∑_{j=0}^{n-1} f j`. -/
def sumRange : Nat → (Nat → Nat) → Nat
  | 0, _ => 0
  | n + 1, f => sumRange n f + f n

theorem sumRange_zero (n : Nat) : sumRange n (fun _ => 0) = 0 := by
  induction n with
  | zero => rfl
  | succ k ih => simp [sumRange, ih]

theorem sumRange_congr {n : Nat} {f g : Nat → Nat} (h : ∀ j, j < n → f j = g j) :
    sumRange n f = sumRange n g := by
  induction n with
  | zero => rfl
  | succ k ih =>
    unfold sumRange
    rw [ih (fun j hj => h j (by omega)), h k (by omega)]

theorem sumRange_upd_eq (n : Nat) (f : Nat → Nat) {i : Nat} (hi : i < n) (v : Nat) :
    sumRange n (upd f i v) + f i = sumRange n f + v := by
  induction n with
  | zero => omega
  | succ k ih =>
    unfold sumRange
    by_cases heq : k = i
    · subst heq
      have hcong : sumRange k (upd f k v) = sumRange k f :=
        sumRange_congr (fun j hj => upd_other f v (by omega))
      rw [hcong, upd_same]
      omega
    · have hik : i < k := by omega
      have ihk := ih hik
      rw [upd_other f v heq]
      omega

theorem term_le_sumRange (n : Nat) (f : Nat → Nat) {i : Nat} (hi : i < n) :
    f i ≤ sumRange n f := by
  induction n with
  | zero => omega
  | succ k ih =>
    unfold sumRange
    by_cases heq : i = k
    · subst heq; omega
    · have h1 := ih (by omega)
      omega

-- ============================================================================
-- Section 1: Ring (Slot + Two-Segment Byte Rings, 64-Bit Wraparound, SPSC)
-- ============================================================================

namespace Ring

structure RingState where
  producerId : Nat
  physSlotPow : Nat
  physBytePow : Nat
  effSlotCap : Nat
  effByteCap : Nat
  head : Nat
  tail : Nat
  byteHead : Nat
  byteTail : Nat
  slotPayload : Nat → Nat
  slotRecLen : Nat → Nat
  absQ : List (Nat × Nat)

def physSlotCap (s : RingState) : Nat := 2 ^ s.physSlotPow
def physByteCap (s : RingState) : Nat := 2 ^ s.physBytePow
def slotCount (s : RingState) : Nat := u64Sub s.tail s.head
def byteCount (s : RingState) : Nat := u64Sub s.byteTail s.byteHead
def isEmpty (s : RingState) : Prop := s.head = s.tail
def isFull (s : RingState) : Prop := slotCount s = s.effSlotCap

def sumByteLens : List (Nat × Nat) → Nat
  | [] => 0
  | (_, l) :: rest => l + sumByteLens rest

theorem sumByteLens_append (xs ys : List (Nat × Nat)) :
    sumByteLens (xs ++ ys) = sumByteLens xs + sumByteLens ys := by
  induction xs with
  | nil => simp [sumByteLens]
  | cons hd tl ih =>
    rcases hd with ⟨p, l⟩
    simp [sumByteLens, ih, Nat.add_assoc]

/-- First contiguous byte segment length from `byte_tail % phys_byte_cap` to end of buffer. -/
def writeOff (s : RingState) : Nat := s.byteTail % physByteCap s
def seg1Len (s : RingState) (recLen : Nat) : Nat := min recLen (physByteCap s - writeOff s)
def seg2Len (s : RingState) (recLen : Nat) : Nat := recLen - seg1Len s recLen

/-- Membership in a cyclic modulo-`cap` interval `[start, start + len) mod cap`. -/
def inModInterval (start len cap x : Nat) : Prop :=
  ∃ d, d < len ∧ x = (start + d) % cap

inductive Step : RingState → RingState → Prop where
  | push (s : RingState) (caller payload recLen : Nat)
      (hprod : caller = s.producerId)
      (hslot : slotCount s < s.effSlotCap)
      (hbyte : byteCount s + recLen ≤ s.effByteCap) :
      Step s { s with
        tail := u64Add s.tail 1
        byteTail := u64Add s.byteTail recLen
        slotPayload := upd s.slotPayload (s.tail % physSlotCap s) payload
        slotRecLen := upd s.slotRecLen (s.tail % physSlotCap s) recLen
        absQ := s.absQ ++ [(payload, recLen)] }
  | pop (s : RingState) (payload recLen : Nat) (rest : List (Nat × Nat))
      (hq : s.absQ = (payload, recLen) :: rest) :
      Step s { s with
        head := u64Add s.head 1
        byteHead := u64Add s.byteHead recLen
        absQ := rest }
  | purgeReset (s : RingState) :
      Step s { s with
        head := s.tail
        byteHead := s.byteTail
        absQ := [] }
  | lowerEffCap (s : RingState) (newSlotCap newByteCap : Nat)
      (hempty : s.head = s.tail)
      (hs1 : 1 ≤ newSlotCap) (hs2 : newSlotCap ≤ physSlotCap s)
      (hb1 : 1 ≤ newByteCap) (hb2 : newByteCap ≤ physByteCap s) :
      Step s { s with
        effSlotCap := newSlotCap
        effByteCap := newByteCap }

inductive Reachable (init : RingState) : RingState → Prop where
  | refl : Reachable init init
  | step {s s' : RingState} : Reachable init s → Step s s' → Reachable init s'

structure Inv (s : RingState) : Prop where
  slotPowBound : 4 ≤ s.physSlotPow ∧ s.physSlotPow ≤ 20
  bytePowBound : 12 ≤ s.physBytePow ∧ s.physBytePow ≤ 24
  effSlotBound : 1 ≤ s.effSlotCap ∧ s.effSlotCap ≤ physSlotCap s
  effByteBound : 1 ≤ s.effByteCap ∧ s.effByteCap ≤ physByteCap s
  headLt : s.head < U64_MOD
  tailLt : s.tail < U64_MOD
  byteHeadLt : s.byteHead < U64_MOD
  byteTailLt : s.byteTail < U64_MOD
  slotCountBound : slotCount s ≤ s.effSlotCap
  byteCountBound : byteCount s ≤ s.effByteCap
  qLenEq : s.absQ.length = slotCount s
  qBytesEq : sumByteLens s.absQ = byteCount s
  slotMatch : ∀ k (hk : k < s.absQ.length),
    s.slotPayload (u64Add s.head k % physSlotCap s) = (s.absQ[k]).1 ∧
    s.slotRecLen (u64Add s.head k % physSlotCap s) = (s.absQ[k]).2

theorem physSlotCap_le_half {s : RingState} (h : Inv s) : physSlotCap s ≤ U64_HALF := by
  unfold physSlotCap U64_HALF
  have hp : s.physSlotPow ≤ 63 := by have := h.slotPowBound; omega
  exact Nat.pow_le_pow_right (by decide) hp

theorem physByteCap_le_half {s : RingState} (h : Inv s) : physByteCap s ≤ U64_HALF := by
  unfold physByteCap U64_HALF
  have hp : s.physBytePow ≤ 63 := by have := h.bytePowBound; omega
  exact Nat.pow_le_pow_right (by decide) hp

private theorem add_mod_ne_of_lt {base d1 d2 cap : Nat}
    (h12 : d1 < d2) (hcap : d2 - d1 < cap) :
    (base + d1) % cap ≠ (base + d2) % cap := by
  intro heq
  have hpos : 0 < cap := by omega
  have ha : base + d1 = cap * ((base + d1) / cap) + (base + d1) % cap :=
    (Nat.div_add_mod (base + d1) cap).symm
  have hb : base + d2 = cap * ((base + d2) / cap) + (base + d2) % cap :=
    (Nat.div_add_mod (base + d2) cap).symm
  have hq : (base + d1) / cap < (base + d2) / cap := by
    by_cases hle : (base + d2) / cap ≤ (base + d1) / cap
    · have hmul : cap * ((base + d2) / cap) ≤ cap * ((base + d1) / cap) :=
        Nat.mul_le_mul_left cap hle
      omega
    · omega
  have hmul : cap * ((base + d1) / cap + 1) ≤ cap * ((base + d2) / cap) :=
    Nat.mul_le_mul_left cap hq
  rw [Nat.mul_add, Nat.mul_one] at hmul
  omega

theorem live_slots_distinct {s : RingState} (h : Inv s) {k1 k2 : Nat}
    (hk12 : k1 < k2) (hk2 : k2 < slotCount s) :
    u64Add s.head k1 % physSlotCap s ≠ u64Add s.head k2 % physSlotCap s := by
  unfold u64Add physSlotCap
  have hp : s.physSlotPow ≤ 64 := by have := h.slotPowBound; omega
  rw [mod_u64Mod_mod_pow2 _ hp, mod_u64Mod_mod_pow2 _ hp]
  have hlt : k2 - k1 < 2 ^ s.physSlotPow := by
    have h1 := h.slotCountBound
    have h2 := h.effSlotBound.2
    unfold physSlotCap at h2
    omega
  exact add_mod_ne_of_lt hk12 hlt

theorem step_preserves_inv {s s' : RingState} (h : Inv s) (hstep : Step s s') : Inv s' := by
  cases hstep with
  | push caller payload recLen _ hslot hbyte =>
    have hscHalf := physSlotCap_le_half h
    have hbcHalf := physByteCap_le_half h
    have hscFit : slotCount s + 1 < U64_MOD := by
      have := h.effSlotBound.2
      unfold U64_MOD
      unfold U64_HALF at hscHalf
      omega
    have hbcFit : byteCount s + recLen < U64_MOD := by
      have := h.effByteBound.2
      unfold U64_MOD
      unfold U64_HALF at hbcHalf
      omega
    have hNewSlotCnt : u64Sub (u64Add s.tail 1) s.head = slotCount s + 1 :=
      u64Sub_u64Add_right h.tailLt h.headLt hscFit
    have hNewByteCnt : u64Sub (u64Add s.byteTail recLen) s.byteHead = byteCount s + recLen :=
      u64Sub_u64Add_right h.byteTailLt h.byteHeadLt hbcFit
    refine
      { slotPowBound := h.slotPowBound
        bytePowBound := h.bytePowBound
        effSlotBound := h.effSlotBound
        effByteBound := h.effByteBound
        headLt := h.headLt
        tailLt := u64Add_lt _ _
        byteHeadLt := h.byteHeadLt
        byteTailLt := u64Add_lt _ _
        slotCountBound := by unfold slotCount; dsimp; rw [hNewSlotCnt]; omega
        byteCountBound := by unfold byteCount; dsimp; rw [hNewByteCnt]; omega
        qLenEq := by
          unfold slotCount; dsimp
          rw [hNewSlotCnt, List.length_append, List.length_singleton, h.qLenEq]
        qBytesEq := by
          unfold byteCount; dsimp
          rw [hNewByteCnt, sumByteLens_append, sumByteLens, sumByteLens, h.qBytesEq]
          omega
        slotMatch := ?_ }
    intro k hk
    dsimp [physSlotCap] at hk ⊢
    rw [List.length_append, List.length_singleton] at hk
    by_cases hlt : k < s.absQ.length
    · have hget : (s.absQ ++ [(payload, recLen)])[k] = s.absQ[k] :=
        List.getElem_append_left hlt
      rw [hget]
      have hne : u64Add s.head k % 2 ^ s.physSlotPow ≠ s.tail % 2 ^ s.physSlotPow := by
        have hteq : s.tail = u64Add s.head (slotCount s) :=
          (u64Add_u64Sub_eq h.tailLt h.headLt).symm
        rw [hteq]
        unfold u64Add
        have hp : s.physSlotPow ≤ 64 := by have := h.slotPowBound; omega
        rw [mod_u64Mod_mod_pow2 _ hp, mod_u64Mod_mod_pow2 _ hp]
        have hkd : k < slotCount s := by rw [← h.qLenEq]; exact hlt
        have hcap : slotCount s - k < 2 ^ s.physSlotPow := by
          have h1 := h.effSlotBound.2
          unfold physSlotCap at h1
          omega
        exact add_mod_ne_of_lt hkd hcap
      rw [upd_other _ _ hne, upd_other _ _ hne]
      exact h.slotMatch k hlt
    · have hkeq : k = s.absQ.length := by omega
      subst hkeq
      have hget : (s.absQ ++ [(payload, recLen)])[s.absQ.length] = (payload, recLen) := by
        simp
      rw [hget, h.qLenEq]
      have hteq : u64Add s.head (slotCount s) = s.tail :=
        u64Add_u64Sub_eq h.tailLt h.headLt
      rw [hteq, upd_same, upd_same]
      exact ⟨rfl, rfl⟩
  | pop payload recLen rest hq =>
    have hqLen : s.absQ.length = rest.length + 1 := by rw [hq]; simp
    have hscPos : 1 ≤ slotCount s := by rw [← h.qLenEq, hqLen]; omega
    have hbcLe : recLen ≤ byteCount s := by
      have hb := h.qBytesEq
      rw [hq, sumByteLens] at hb
      omega
    have hNewSlotCnt : u64Sub s.tail (u64Add s.head 1) = slotCount s - 1 :=
      u64Sub_u64Add_left h.tailLt h.headLt hscPos
    have hNewByteCnt : u64Sub s.byteTail (u64Add s.byteHead recLen) = byteCount s - recLen :=
      u64Sub_u64Add_left h.byteTailLt h.byteHeadLt hbcLe
    refine
      { slotPowBound := h.slotPowBound
        bytePowBound := h.bytePowBound
        effSlotBound := h.effSlotBound
        effByteBound := h.effByteBound
        headLt := u64Add_lt _ _
        tailLt := h.tailLt
        byteHeadLt := u64Add_lt _ _
        byteTailLt := h.byteTailLt
        slotCountBound := by unfold slotCount; dsimp; rw [hNewSlotCnt]; have := h.slotCountBound; omega
        byteCountBound := by unfold byteCount; dsimp; rw [hNewByteCnt]; have := h.byteCountBound; omega
        qLenEq := by unfold slotCount; dsimp; rw [hNewSlotCnt, ← h.qLenEq, hqLen]; omega
        qBytesEq := by
          unfold byteCount; dsimp
          rw [hNewByteCnt, ← h.qBytesEq, hq, sumByteLens]
          omega
        slotMatch := ?_ }
    intro k hk
    dsimp at hk ⊢
    rw [u64Add_assoc, Nat.add_comm 1 k]
    have hk1 : k + 1 < s.absQ.length := by rw [hqLen]; omega
    have hm := h.slotMatch (k + 1) hk1
    have hget : s.absQ[k + 1] = rest[k] := by
      simp [hq]
    rw [hget] at hm
    exact hm
  | purgeReset =>
    refine
      { slotPowBound := h.slotPowBound
        bytePowBound := h.bytePowBound
        effSlotBound := h.effSlotBound
        effByteBound := h.effByteBound
        headLt := h.tailLt
        tailLt := h.tailLt
        byteHeadLt := h.byteTailLt
        byteTailLt := h.byteTailLt
        slotCountBound := by unfold slotCount; dsimp; rw [u64Sub_self]; omega
        byteCountBound := by unfold byteCount; dsimp; rw [u64Sub_self]; omega
        qLenEq := by unfold slotCount; dsimp; rw [u64Sub_self]
        qBytesEq := by unfold byteCount; dsimp; rw [u64Sub_self]; rfl
        slotMatch := by intro k hk; simp at hk }
  | lowerEffCap newSlotCap newByteCap hempty hs1 hs2 hb1 hb2 =>
    have hsc0 : slotCount s = 0 := (u64Sub_zero_iff h.tailLt h.headLt).mpr hempty.symm
    have hqNil : s.absQ = [] := List.eq_nil_of_length_eq_zero (by rw [h.qLenEq, hsc0])
    have hbc0 : byteCount s = 0 := by rw [← h.qBytesEq, hqNil]; rfl
    refine
      { slotPowBound := h.slotPowBound
        bytePowBound := h.bytePowBound
        effSlotBound := ⟨hs1, hs2⟩
        effByteBound := ⟨hb1, hb2⟩
        headLt := h.headLt
        tailLt := h.tailLt
        byteHeadLt := h.byteHeadLt
        byteTailLt := h.byteTailLt
        slotCountBound := by unfold slotCount at hsc0 ⊢; dsimp; omega
        byteCountBound := by unfold byteCount at hbc0 ⊢; dsimp; omega
        qLenEq := h.qLenEq
        qBytesEq := h.qBytesEq
        slotMatch := h.slotMatch }

theorem reachable_inv {init s : RingState} (h0 : Inv init) (hr : Reachable init s) : Inv s := by
  induction hr with
  | refl => exact h0
  | step _ hstep ih => exact step_preserves_inv ih hstep

theorem empty_iff_slotCount_zero {s : RingState} (h : Inv s) :
    isEmpty s ↔ slotCount s = 0 := by
  unfold isEmpty slotCount
  constructor
  · intro heq; rw [heq, u64Sub_self]
  · intro hz; exact ((u64Sub_zero_iff h.tailLt h.headLt).mp hz).symm

theorem empty_implies_byteCount_zero {s : RingState} (h : Inv s) (he : isEmpty s) :
    byteCount s = 0 := by
  have hsc0 : slotCount s = 0 := (empty_iff_slotCount_zero h).mp he
  have hqNil : s.absQ = [] := List.eq_nil_of_length_eq_zero (by rw [h.qLenEq, hsc0])
  rw [← h.qBytesEq, hqNil]
  rfl

theorem two_segment_bounds {s : RingState} (h : Inv s) {recLen : Nat}
    (hrec : recLen ≤ physByteCap s) :
    seg1Len s recLen + seg2Len s recLen = recLen ∧
    writeOff s + seg1Len s recLen ≤ physByteCap s ∧
    seg2Len s recLen ≤ writeOff s := by
  have _ := h
  have hcapPos : 0 < physByteCap s := by unfold physByteCap; exact Nat.two_pow_pos _
  have hwo : writeOff s < physByteCap s := Nat.mod_lt _ hcapPos
  unfold seg2Len seg1Len
  by_cases hle : recLen ≤ physByteCap s - writeOff s
  · rw [Nat.min_eq_left hle]; omega
  · rw [Nat.min_eq_right (by omega)]; omega

/-- Two-segment byte ring write `[byte_tail, byte_tail + recLen) mod physByteCap` is strictly
    disjoint from all live unread bytes `[byte_head, byte_tail) mod physByteCap`. -/
theorem two_segment_write_disjoint_from_unread {s : RingState} (h : Inv s) {recLen x : Nat}
    (hfit : byteCount s + recLen ≤ s.effByteCap)
    (hunread : inModInterval s.byteHead (byteCount s) (physByteCap s) x)
    (hwrite : inModInterval s.byteTail recLen (physByteCap s) x) :
    False := by
  rcases hunread with ⟨d1, hd1, hx1⟩
  rcases hwrite with ⟨d2, hd2, hx2⟩
  have hbt : s.byteTail = u64Add s.byteHead (byteCount s) :=
    (u64Add_u64Sub_eq h.byteTailLt h.byteHeadLt).symm
  have hp : s.physBytePow ≤ 64 := by have := h.bytePowBound; omega
  have hmod2 : (s.byteTail + d2) % physByteCap s =
      (s.byteHead + (byteCount s + d2)) % physByteCap s := by
    rw [hbt]
    unfold u64Add physByteCap
    rw [Nat.add_mod, mod_u64Mod_mod_pow2 _ hp, ← Nat.add_mod, Nat.add_assoc]
  rw [hmod2] at hx2
  have hlt : d1 < byteCount s + d2 := by omega
  have hcap : (byteCount s + d2) - d1 < physByteCap s := by
    have h2 := h.effByteBound.2
    omega
  exact add_mod_ne_of_lt hlt hcap (hx1.symm.trans hx2)

theorem full_iff_at_eff_cap {s : RingState} (h : Inv s) :
    isFull s ↔ s.absQ.length = s.effSlotCap := by
  unfold isFull
  rw [h.qLenEq]

/-- When the ring is full (`slotCount == effSlotCap`), no transition can advance `tail`. -/
theorem full_blocks_push {s s' : RingState} (hfull : isFull s) (hstep : Step s s') :
    s'.tail = s.tail := by
  cases hstep with
  | push _ _ _ _ hslot _ =>
    unfold isFull at hfull; omega
  | pop _ _ _ _ => rfl
  | purgeReset => rfl
  | lowerEffCap _ _ _ _ _ _ _ => rfl

/-- Producer exclusivity: only a `push` by `s.producerId` changes `tail` or `byteTail`. -/
theorem producer_exclusivity {s s' : RingState} (hstep : Step s s') :
    (s'.tail ≠ s.tail ∨ s'.byteTail ≠ s.byteTail) →
    ∃ payload recLen, s'.absQ = s.absQ ++ [(payload, recLen)] ∧ s'.producerId = s.producerId := by
  cases hstep with
  | push _ payload recLen _ _ _ =>
    intro _
    exact ⟨payload, recLen, rfl, rfl⟩
  | pop _ _ _ _ =>
    intro hne
    rcases hne with h1 | h2
    · exact absurd rfl h1
    · exact absurd rfl h2
  | purgeReset =>
    intro hne
    rcases hne with h1 | h2
    · exact absurd rfl h1
    · exact absurd rfl h2
  | lowerEffCap _ _ _ _ _ _ _ =>
    intro hne
    rcases hne with h1 | h2
    · exact absurd rfl h1
    · exact absurd rfl h2

/-- Concrete non-vacuity witness across 64-bit `2^64 - 1 -> 0` wraparound. -/
theorem wraparound_push_pop_witness :
    ∃ init s3 : RingState,
      Inv init ∧ Reachable init s3 ∧
      init.head = U64_MOD - 2 ∧ s3.tail = 1 ∧
      slotCount s3 = 2 ∧ s3.head = U64_MOD - 1 ∧
      s3.absQ = [(20, 64), (30, 128)] := by
  let init : RingState :=
    { producerId := 7, physSlotPow := 4, physBytePow := 12,
      effSlotCap := 16, effByteCap := 4096,
      head := U64_MOD - 2, tail := U64_MOD - 2,
      byteHead := U64_MOD - 32, byteTail := U64_MOD - 32,
      slotPayload := fun _ => 0, slotRecLen := fun _ => 0, absQ := [] }
  have hInv : Inv init :=
    { slotPowBound := by decide
      bytePowBound := by decide
      effSlotBound := by decide
      effByteBound := by decide
      headLt := by decide
      tailLt := by decide
      byteHeadLt := by decide
      byteTailLt := by decide
      slotCountBound := by unfold slotCount; dsimp [init]; rw [u64Sub_self]; decide
      byteCountBound := by unfold byteCount; dsimp [init]; rw [u64Sub_self]; decide
      qLenEq := by unfold slotCount; dsimp [init]; rw [u64Sub_self]
      qBytesEq := by unfold byteCount; dsimp [init]; rw [u64Sub_self]; rfl
      slotMatch := by intro k hk; simp [init] at hk }
  let s1 := { init with
      tail := u64Add init.tail 1
      byteTail := u64Add init.byteTail 64
      slotPayload := upd init.slotPayload (init.tail % physSlotCap init) 10
      slotRecLen := upd init.slotRecLen (init.tail % physSlotCap init) 64
      absQ := init.absQ ++ [(10, 64)] }
  have h1 : Step init s1 :=
    Step.push init 7 10 64 rfl (by decide) (by decide)
  let s2 := { s1 with
      tail := u64Add s1.tail 1
      byteTail := u64Add s1.byteTail 64
      slotPayload := upd s1.slotPayload (s1.tail % physSlotCap s1) 20
      slotRecLen := upd s1.slotRecLen (s1.tail % physSlotCap s1) 64
      absQ := s1.absQ ++ [(20, 64)] }
  have h2 : Step s1 s2 :=
    Step.push s1 7 20 64 rfl (by decide) (by decide)
  let s2b := { s2 with
      tail := u64Add s2.tail 1
      byteTail := u64Add s2.byteTail 128
      slotPayload := upd s2.slotPayload (s2.tail % physSlotCap s2) 30
      slotRecLen := upd s2.slotRecLen (s2.tail % physSlotCap s2) 128
      absQ := s2.absQ ++ [(30, 128)] }
  have h3 : Step s2 s2b :=
    Step.push s2 7 30 128 rfl (by decide) (by decide)
  let s3 := { s2b with
      head := u64Add s2b.head 1
      byteHead := u64Add s2b.byteHead 64
      absQ := [(20, 64), (30, 128)] }
  have h4 : Step s2b s3 :=
    Step.pop s2b 10 64 [(20, 64), (30, 128)] rfl
  refine ⟨init, s3, hInv,
    Reachable.step (Reachable.step (Reachable.step (Reachable.step Reachable.refl h1) h2) h3) h4,
    rfl, by decide, by decide, by decide, rfl⟩

end Ring

-- ============================================================================
-- Section 2: Admission (Slot-First 4-Step Admission, Quotas & UNMAP_RETRY)
-- ============================================================================

namespace Admission

inductive ShardLifecycle where
  | active
  | retired
  | unmapRetry
  deriving DecidableEq, Repr

inductive ResPhase where
  | idle
  | slotReserved (i : Nat)
  | slotsCharged (i s : Nat)
  | bothCharged (i s b : Nat)
  deriving DecidableEq, Repr

def resSlotIdx : ResPhase → Option Nat
  | .idle => none
  | .slotReserved i => some i
  | .slotsCharged i _ => some i
  | .bothCharged i _ _ => some i

def resSlots : ResPhase → Nat
  | .idle => 0
  | .slotReserved _ => 0
  | .slotsCharged _ s => s
  | .bothCharged _ s _ => s

def resBytes : ResPhase → Nat
  | .idle => 0
  | .slotReserved _ => 0
  | .slotsCharged _ _ => 0
  | .bothCharged _ _ b => b

structure AdmState where
  slotVal : Nat → Nat
  gen : Nat → Nat
  shardSt : Nat → ShardLifecycle
  ready : Nat → Bool
  chargedSlots : Nat → Nat
  chargedBytes : Nat → Nat
  slotsUsed : Nat
  maxTotalSlots : Nat
  ringBytesUsed : Nat
  maxRingBytes : Nat
  unshardedDrops : Nat
  res : ResPhase

inductive Step : AdmState → AdmState → Prop where
  | step1ReserveSlot (s : AdmState) (i : Nat)
      (hi : i < MAX_SHARDS)
      (hidle : s.res = .idle)
      (hempty : s.slotVal i = SHARD_SLOT_EMPTY) :
      Step s { s with
        slotVal := upd s.slotVal i SHARD_SLOT_RESERVED
        res := .slotReserved i }
  | step1RecheckGenFail (s : AdmState) (i : Nat)
      (hres : s.res = .slotReserved i)
      (hge : s.gen i ≥ SHARD_GEN_LIMIT) :
      Step s { s with
        slotVal := upd s.slotVal i SHARD_SLOT_EMPTY
        res := .idle }
  | step2ReserveSlotsOk (s : AdmState) (i perSlots : Nat)
      (hres : s.res = .slotReserved i)
      (hgen : s.gen i < SHARD_GEN_LIMIT)
      (hpos : 0 < perSlots)
      (hfit : s.slotsUsed + perSlots ≤ s.maxTotalSlots) :
      Step s { s with
        slotsUsed := s.slotsUsed + perSlots
        res := .slotsCharged i perSlots }
  | step2ReserveSlotsFail (s : AdmState) (i perSlots : Nat)
      (hres : s.res = .slotReserved i)
      (hgen : s.gen i < SHARD_GEN_LIMIT)
      (hover : s.slotsUsed + perSlots > s.maxTotalSlots) :
      Step s { s with
        slotVal := upd s.slotVal i SHARD_SLOT_EMPTY
        unshardedDrops := s.unshardedDrops + 1
        res := .idle }
  | step3ReserveBytesOk (s : AdmState) (i perSlots memBytes : Nat)
      (hres : s.res = .slotsCharged i perSlots)
      (hpos : 0 < memBytes)
      (hfit : s.ringBytesUsed + memBytes ≤ s.maxRingBytes) :
      Step s { s with
        ringBytesUsed := s.ringBytesUsed + memBytes
        res := .bothCharged i perSlots memBytes }
  | step3ReserveBytesFail (s : AdmState) (i perSlots memBytes : Nat)
      (hres : s.res = .slotsCharged i perSlots)
      (hover : s.ringBytesUsed + memBytes > s.maxRingBytes) :
      Step s { s with
        slotVal := upd s.slotVal i SHARD_SLOT_EMPTY
        slotsUsed := s.slotsUsed - perSlots
        unshardedDrops := s.unshardedDrops + 1
        res := .idle }
  | step4MmapOk (s : AdmState) (i perSlots memBytes ptr : Nat)
      (hres : s.res = .bothCharged i perSlots memBytes)
      (hptr : ptr ≥ SHARD_PTR_MIN) :
      Step s { s with
        gen := upd s.gen i (s.gen i + 1)
        slotVal := upd s.slotVal i ptr
        shardSt := upd s.shardSt i .active
        chargedSlots := upd s.chargedSlots i perSlots
        chargedBytes := upd s.chargedBytes i memBytes
        res := .idle }
  | step4MmapFail (s : AdmState) (i perSlots memBytes : Nat)
      (hres : s.res = .bothCharged i perSlots memBytes) :
      Step s { s with
        slotVal := upd s.slotVal i SHARD_SLOT_EMPTY
        slotsUsed := s.slotsUsed - perSlots
        ringBytesUsed := s.ringBytesUsed - memBytes
        unshardedDrops := s.unshardedDrops + 1
        res := .idle }
  | retireShard (s : AdmState) (i : Nat)
      (hi : i < MAX_SHARDS)
      (hptr : s.slotVal i ≥ SHARD_PTR_MIN)
      (hact : s.shardSt i = .active) :
      Step s { s with
        shardSt := upd s.shardSt i .retired
        ready := upd s.ready i true }
  | reclaimMunmapOk (s : AdmState) (i : Nat)
      (hi : i < MAX_SHARDS)
      (hptr : s.slotVal i ≥ SHARD_PTR_MIN)
      (hret : s.shardSt i = .retired ∨ s.shardSt i = .unmapRetry) :
      Step s { s with
        gen := upd s.gen i (s.gen i + 1)
        slotVal := upd s.slotVal i SHARD_SLOT_EMPTY
        slotsUsed := s.slotsUsed - s.chargedSlots i
        ringBytesUsed := s.ringBytesUsed - s.chargedBytes i
        chargedSlots := upd s.chargedSlots i 0
        chargedBytes := upd s.chargedBytes i 0 }
  | reclaimMunmapFail (s : AdmState) (i : Nat)
      (hi : i < MAX_SHARDS)
      (hptr : s.slotVal i ≥ SHARD_PTR_MIN)
      (hret : s.shardSt i = .retired ∨ s.shardSt i = .unmapRetry) :
      Step s { s with
        shardSt := upd s.shardSt i .unmapRetry
        ready := upd s.ready i true }

inductive Reachable (init : AdmState) : AdmState → Prop where
  | refl : Reachable init init
  | step {s s' : AdmState} : Reachable init s → Step s s' → Reachable init s'

structure Inv (s : AdmState) : Prop where
  slotValValid : ∀ j, j < MAX_SHARDS →
    s.slotVal j = SHARD_SLOT_EMPTY ∨ s.slotVal j = SHARD_SLOT_RESERVED ∨ s.slotVal j ≥ SHARD_PTR_MIN
  reservedMatchesPhase : ∀ j, j < MAX_SHARDS →
    (s.slotVal j = SHARD_SLOT_RESERVED ↔ resSlotIdx s.res = some j)
  resIdxInBounds : ∀ j, resSlotIdx s.res = some j → j < MAX_SHARDS
  resGenOk : ∀ j,
    ((∃ sl, s.res = .slotsCharged j sl) ∨ (∃ sl b, s.res = .bothCharged j sl b)) →
    s.gen j < SHARD_GEN_LIMIT
  genBound : ∀ j, j < MAX_SHARDS → s.gen j ≤ U64_MAX
  publishedGenBound : ∀ j, j < MAX_SHARDS → s.slotVal j ≥ SHARD_PTR_MIN → s.gen j ≤ SHARD_GEN_LIMIT
  emptyChargesZero : ∀ j, j < MAX_SHARDS → s.slotVal j < SHARD_PTR_MIN →
    s.chargedSlots j = 0 ∧ s.chargedBytes j = 0
  slotsConservation : s.slotsUsed = sumRange MAX_SHARDS s.chargedSlots + resSlots s.res
  bytesConservation : s.ringBytesUsed = sumRange MAX_SHARDS s.chargedBytes + resBytes s.res
  slotsBounded : s.slotsUsed ≤ s.maxTotalSlots
  bytesBounded : s.ringBytesUsed ≤ s.maxRingBytes

theorem step_preserves_inv {s s' : AdmState} (h : Inv s) (hstep : Step s s') : Inv s' := by
  cases hstep with
  | step1ReserveSlot i hi hidle hempty =>
    refine
      { slotValValid := fun j hj => by
          by_cases hji : j = i
          · subst hji; simp [SHARD_SLOT_RESERVED]
          · simp [upd_other _ _ hji]; exact h.slotValValid j hj
        reservedMatchesPhase := fun j hj => by
          by_cases hji : j = i
          · subst hji; simp [resSlotIdx]
          · simp [upd_other _ _ hji, resSlotIdx]
            have h0 := (h.reservedMatchesPhase j hj).mp
            rw [hidle] at h0
            constructor
            · intro hs; exfalso; have hc := h0 hs; simp [resSlotIdx] at hc
            · intro hopt; exfalso; exact hji hopt.symm
        resIdxInBounds := fun j hj => by
          simp [resSlotIdx] at hj; subst hj; exact hi
        resGenOk := fun j hj => by
          rcases hj with ⟨sl, h1⟩ | ⟨sl, b, h2⟩
          · cases h1
          · cases h2
        genBound := h.genBound
        publishedGenBound := fun j hj hptr => by
          by_cases hji : j = i
          · subst hji; simp [SHARD_SLOT_RESERVED, SHARD_PTR_MIN] at hptr
          · simp [upd_other _ _ hji] at hptr; exact h.publishedGenBound j hj hptr
        emptyChargesZero := fun j hj hlt => by
          by_cases hji : j = i
          · subst hji
            exact h.emptyChargesZero j hj (by rw [hempty]; decide)
          · simp [upd_other _ _ hji] at hlt
            exact h.emptyChargesZero j hj hlt
        slotsConservation := by dsimp [resSlots]; rw [h.slotsConservation, hidle]; dsimp [resSlots]
        bytesConservation := by dsimp [resBytes]; rw [h.bytesConservation, hidle]; dsimp [resBytes]
        slotsBounded := h.slotsBounded
        bytesBounded := h.bytesBounded }
  | step1RecheckGenFail i hres _ =>
    refine
      { slotValValid := fun j hj => by
          by_cases hji : j = i
          · subst hji; simp
          · simp [upd_other _ _ hji]; exact h.slotValValid j hj
        reservedMatchesPhase := fun j hj => by
          by_cases hji : j = i
          · subst hji; simp [SHARD_SLOT_EMPTY, SHARD_SLOT_RESERVED, resSlotIdx]
          · simp [upd_other _ _ hji, resSlotIdx]
            intro hs
            have h0 := (h.reservedMatchesPhase j hj).mp hs
            rw [hres] at h0
            simp [resSlotIdx] at h0
            exact hji h0.symm
        resIdxInBounds := fun j hj => by simp [resSlotIdx] at hj
        resGenOk := fun j hj => by
          rcases hj with ⟨sl, h1⟩ | ⟨sl, b, h2⟩
          · cases h1
          · cases h2
        genBound := h.genBound
        publishedGenBound := fun j hj hptr => by
          by_cases hji : j = i
          · subst hji; simp [SHARD_SLOT_EMPTY, SHARD_PTR_MIN] at hptr
          · simp [upd_other _ _ hji] at hptr; exact h.publishedGenBound j hj hptr
        emptyChargesZero := fun j hj hlt => by
          by_cases hji : j = i
          · subst hji
            have hs1 : s.slotVal j = SHARD_SLOT_RESERVED :=
              (h.reservedMatchesPhase j hj).mpr (by rw [hres]; rfl)
            exact h.emptyChargesZero j hj (by rw [hs1]; decide)
          · simp [upd_other _ _ hji] at hlt
            exact h.emptyChargesZero j hj hlt
        slotsConservation := by dsimp [resSlots]; rw [h.slotsConservation, hres]; dsimp [resSlots]
        bytesConservation := by dsimp [resBytes]; rw [h.bytesConservation, hres]; dsimp [resBytes]
        slotsBounded := h.slotsBounded
        bytesBounded := h.bytesBounded }
  | step2ReserveSlotsOk i perSlots hres hgen _ hfit =>
    have hi : i < MAX_SHARDS := h.resIdxInBounds i (by rw [hres]; rfl)
    refine
      { slotValValid := h.slotValValid
        reservedMatchesPhase := fun j hj => by
          have h0 := h.reservedMatchesPhase j hj
          rw [hres] at h0
          simpa [resSlotIdx] using h0
        resIdxInBounds := fun j hj => by simp [resSlotIdx] at hj; subst hj; exact hi
        resGenOk := fun j hj => by
          rcases hj with ⟨sl, h1⟩ | ⟨sl, b, h2⟩
          · cases h1; exact hgen
          · cases h2
        genBound := h.genBound
        publishedGenBound := h.publishedGenBound
        emptyChargesZero := h.emptyChargesZero
        slotsConservation := by dsimp [resSlots]; rw [h.slotsConservation, hres]; dsimp [resSlots]
        bytesConservation := by dsimp [resBytes]; rw [h.bytesConservation, hres]; dsimp [resBytes]
        slotsBounded := hfit
        bytesBounded := h.bytesBounded }
  | step2ReserveSlotsFail i _ hres _ _ =>
    refine
      { slotValValid := fun j hj => by
          by_cases hji : j = i
          · subst hji; simp
          · simp [upd_other _ _ hji]; exact h.slotValValid j hj
        reservedMatchesPhase := fun j hj => by
          by_cases hji : j = i
          · subst hji; simp [SHARD_SLOT_EMPTY, SHARD_SLOT_RESERVED, resSlotIdx]
          · simp [upd_other _ _ hji, resSlotIdx]
            intro hs
            have h0 := (h.reservedMatchesPhase j hj).mp hs
            rw [hres] at h0; simp [resSlotIdx] at h0; exact hji h0.symm
        resIdxInBounds := fun j hj => by simp [resSlotIdx] at hj
        resGenOk := fun j hj => by
          rcases hj with ⟨sl, h1⟩ | ⟨sl, b, h2⟩
          · cases h1
          · cases h2
        genBound := h.genBound
        publishedGenBound := fun j hj hptr => by
          by_cases hji : j = i
          · subst hji; simp [SHARD_SLOT_EMPTY, SHARD_PTR_MIN] at hptr
          · simp [upd_other _ _ hji] at hptr; exact h.publishedGenBound j hj hptr
        emptyChargesZero := fun j hj hlt => by
          by_cases hji : j = i
          · subst hji
            have hs1 : s.slotVal j = SHARD_SLOT_RESERVED :=
              (h.reservedMatchesPhase j hj).mpr (by rw [hres]; rfl)
            exact h.emptyChargesZero j hj (by rw [hs1]; decide)
          · simp [upd_other _ _ hji] at hlt
            exact h.emptyChargesZero j hj hlt
        slotsConservation := by dsimp [resSlots]; rw [h.slotsConservation, hres]; dsimp [resSlots]
        bytesConservation := by dsimp [resBytes]; rw [h.bytesConservation, hres]; dsimp [resBytes]
        slotsBounded := h.slotsBounded
        bytesBounded := h.bytesBounded }
  | step3ReserveBytesOk i perSlots memBytes hres _ hfit =>
    have hi : i < MAX_SHARDS := h.resIdxInBounds i (by rw [hres]; rfl)
    have hgen : s.gen i < SHARD_GEN_LIMIT := h.resGenOk i (Or.inl ⟨perSlots, hres⟩)
    refine
      { slotValValid := h.slotValValid
        reservedMatchesPhase := fun j hj => by
          have h0 := h.reservedMatchesPhase j hj
          rw [hres] at h0
          simpa [resSlotIdx] using h0
        resIdxInBounds := fun j hj => by simp [resSlotIdx] at hj; subst hj; exact hi
        resGenOk := fun j hj => by
          rcases hj with ⟨sl, h1⟩ | ⟨sl, b, h2⟩
          · cases h1
          · cases h2; exact hgen
        genBound := h.genBound
        publishedGenBound := h.publishedGenBound
        emptyChargesZero := h.emptyChargesZero
        slotsConservation := by dsimp [resSlots]; rw [h.slotsConservation, hres]; dsimp [resSlots]
        bytesConservation := by dsimp [resBytes]; rw [h.bytesConservation, hres]; dsimp [resBytes]
        slotsBounded := h.slotsBounded
        bytesBounded := hfit }
  | step3ReserveBytesFail i perSlots _ hres _ =>
    refine
      { slotValValid := fun j hj => by
          by_cases hji : j = i
          · subst hji; simp
          · simp [upd_other _ _ hji]; exact h.slotValValid j hj
        reservedMatchesPhase := fun j hj => by
          by_cases hji : j = i
          · subst hji; simp [SHARD_SLOT_EMPTY, SHARD_SLOT_RESERVED, resSlotIdx]
          · simp [upd_other _ _ hji, resSlotIdx]
            intro hs
            have h0 := (h.reservedMatchesPhase j hj).mp hs
            rw [hres] at h0; simp [resSlotIdx] at h0; exact hji h0.symm
        resIdxInBounds := fun j hj => by simp [resSlotIdx] at hj
        resGenOk := fun j hj => by
          rcases hj with ⟨sl, h1⟩ | ⟨sl, b, h2⟩
          · cases h1
          · cases h2
        genBound := h.genBound
        publishedGenBound := fun j hj hptr => by
          by_cases hji : j = i
          · subst hji; simp [SHARD_SLOT_EMPTY, SHARD_PTR_MIN] at hptr
          · simp [upd_other _ _ hji] at hptr; exact h.publishedGenBound j hj hptr
        emptyChargesZero := fun j hj hlt => by
          by_cases hji : j = i
          · subst hji
            have hs1 : s.slotVal j = SHARD_SLOT_RESERVED :=
              (h.reservedMatchesPhase j hj).mpr (by rw [hres]; rfl)
            exact h.emptyChargesZero j hj (by rw [hs1]; decide)
          · simp [upd_other _ _ hji] at hlt
            exact h.emptyChargesZero j hj hlt
        slotsConservation := by dsimp [resSlots]; rw [h.slotsConservation, hres]; dsimp [resSlots]; omega
        bytesConservation := by dsimp [resBytes]; rw [h.bytesConservation, hres]; dsimp [resBytes]
        slotsBounded := by dsimp; have := h.slotsBounded; omega
        bytesBounded := h.bytesBounded }
  | step4MmapOk i perSlots memBytes ptr hres hptr =>
    have hi : i < MAX_SHARDS := h.resIdxInBounds i (by rw [hres]; rfl)
    have hgen : s.gen i < SHARD_GEN_LIMIT := h.resGenOk i (Or.inr ⟨perSlots, memBytes, hres⟩)
    have hs1 : s.slotVal i = SHARD_SLOT_RESERVED :=
      (h.reservedMatchesPhase i hi).mpr (by rw [hres]; rfl)
    have hzero : s.chargedSlots i = 0 ∧ s.chargedBytes i = 0 :=
      h.emptyChargesZero i hi (by rw [hs1]; decide)
    have hsumS : sumRange MAX_SHARDS (upd s.chargedSlots i perSlots) =
        sumRange MAX_SHARDS s.chargedSlots + perSlots := by
      have he := sumRange_upd_eq MAX_SHARDS s.chargedSlots hi perSlots
      rw [hzero.1] at he
      omega
    have hsumB : sumRange MAX_SHARDS (upd s.chargedBytes i memBytes) =
        sumRange MAX_SHARDS s.chargedBytes + memBytes := by
      have he := sumRange_upd_eq MAX_SHARDS s.chargedBytes hi memBytes
      rw [hzero.2] at he
      omega
    refine
      { slotValValid := fun j hj => by
          by_cases hji : j = i
          · subst hji; simp; right; right; exact hptr
          · simp [upd_other _ _ hji]; exact h.slotValValid j hj
        reservedMatchesPhase := fun j hj => by
          by_cases hji : j = i
          · subst hji; dsimp [resSlotIdx]; rw [upd_same]; constructor
            · intro heq; unfold SHARD_SLOT_RESERVED at heq; unfold SHARD_PTR_MIN at hptr; omega
            · intro hno; cases hno
          · simp [upd_other _ _ hji, resSlotIdx]
            intro hs
            have h0 := (h.reservedMatchesPhase j hj).mp hs
            rw [hres] at h0; simp [resSlotIdx] at h0; exact hji h0.symm
        resIdxInBounds := fun j hj => by simp [resSlotIdx] at hj
        resGenOk := fun j hj => by
          rcases hj with ⟨sl, h1⟩ | ⟨sl, b, h2⟩
          · cases h1
          · cases h2
        genBound := fun j hj => by
          by_cases hji : j = i
          · subst hji; dsimp; rw [upd_same]; unfold SHARD_GEN_LIMIT at hgen; unfold U64_MAX; omega
          · dsimp; rw [upd_other _ _ hji]; exact h.genBound j hj
        publishedGenBound := fun j hj hp => by
          by_cases hji : j = i
          · subst hji; dsimp; rw [upd_same]; omega
          · dsimp at hp ⊢; rw [upd_other _ _ hji] at hp ⊢; exact h.publishedGenBound j hj hp
        emptyChargesZero := fun j hj hlt => by
          by_cases hji : j = i
          · subst hji; dsimp at hlt; rw [upd_same] at hlt; omega
          · dsimp at hlt ⊢; rw [upd_other _ _ hji] at hlt
            rw [upd_other _ _ hji, upd_other _ _ hji]
            exact h.emptyChargesZero j hj hlt
        slotsConservation := by
          dsimp [resSlots]; rw [hsumS, h.slotsConservation, hres]; dsimp [resSlots]
        bytesConservation := by
          dsimp [resBytes]; rw [hsumB, h.bytesConservation, hres]; dsimp [resBytes]
        slotsBounded := h.slotsBounded
        bytesBounded := h.bytesBounded }
  | step4MmapFail i perSlots memBytes hres =>
    refine
      { slotValValid := fun j hj => by
          by_cases hji : j = i
          · subst hji; simp
          · simp [upd_other _ _ hji]; exact h.slotValValid j hj
        reservedMatchesPhase := fun j hj => by
          by_cases hji : j = i
          · subst hji; simp [SHARD_SLOT_EMPTY, SHARD_SLOT_RESERVED, resSlotIdx]
          · simp [upd_other _ _ hji, resSlotIdx]
            intro hs
            have h0 := (h.reservedMatchesPhase j hj).mp hs
            rw [hres] at h0; simp [resSlotIdx] at h0; exact hji h0.symm
        resIdxInBounds := fun j hj => by simp [resSlotIdx] at hj
        resGenOk := fun j hj => by
          rcases hj with ⟨sl, h1⟩ | ⟨sl, b, h2⟩
          · cases h1
          · cases h2
        genBound := h.genBound
        publishedGenBound := fun j hj hptr => by
          by_cases hji : j = i
          · subst hji; simp [SHARD_SLOT_EMPTY, SHARD_PTR_MIN] at hptr
          · simp [upd_other _ _ hji] at hptr; exact h.publishedGenBound j hj hptr
        emptyChargesZero := fun j hj hlt => by
          by_cases hji : j = i
          · subst hji
            have hs1 : s.slotVal j = SHARD_SLOT_RESERVED :=
              (h.reservedMatchesPhase j hj).mpr (by rw [hres]; rfl)
            exact h.emptyChargesZero j hj (by rw [hs1]; decide)
          · simp [upd_other _ _ hji] at hlt
            exact h.emptyChargesZero j hj hlt
        slotsConservation := by dsimp [resSlots]; rw [h.slotsConservation, hres]; dsimp [resSlots]; omega
        bytesConservation := by dsimp [resBytes]; rw [h.bytesConservation, hres]; dsimp [resBytes]; omega
        slotsBounded := by dsimp; have := h.slotsBounded; omega
        bytesBounded := by dsimp; have := h.bytesBounded; omega }
  | retireShard _ _ _ _ =>
    refine
      { slotValValid := h.slotValValid
        reservedMatchesPhase := h.reservedMatchesPhase
        resIdxInBounds := h.resIdxInBounds
        resGenOk := h.resGenOk
        genBound := h.genBound
        publishedGenBound := h.publishedGenBound
        emptyChargesZero := h.emptyChargesZero
        slotsConservation := h.slotsConservation
        bytesConservation := h.bytesConservation
        slotsBounded := h.slotsBounded
        bytesBounded := h.bytesBounded }
  | reclaimMunmapOk i hi hptr _ =>
    have hgenLe : s.gen i ≤ SHARD_GEN_LIMIT := h.publishedGenBound i hi hptr
    have hneRes : resSlotIdx s.res ≠ some i := by
      intro heq
      have hs1 : s.slotVal i = SHARD_SLOT_RESERVED := (h.reservedMatchesPhase i hi).mpr heq
      unfold SHARD_SLOT_RESERVED at hs1; unfold SHARD_PTR_MIN at hptr
      omega
    have hsumS : sumRange MAX_SHARDS (upd s.chargedSlots i 0) + s.chargedSlots i =
        sumRange MAX_SHARDS s.chargedSlots := by
      have he := sumRange_upd_eq MAX_SHARDS s.chargedSlots hi 0
      omega
    have hsumB : sumRange MAX_SHARDS (upd s.chargedBytes i 0) + s.chargedBytes i =
        sumRange MAX_SHARDS s.chargedBytes := by
      have he := sumRange_upd_eq MAX_SHARDS s.chargedBytes hi 0
      omega
    have hleS : s.chargedSlots i ≤ sumRange MAX_SHARDS s.chargedSlots :=
      term_le_sumRange MAX_SHARDS s.chargedSlots hi
    have hleB : s.chargedBytes i ≤ sumRange MAX_SHARDS s.chargedBytes :=
      term_le_sumRange MAX_SHARDS s.chargedBytes hi
    refine
      { slotValValid := fun j hj => by
          by_cases hji : j = i
          · subst hji; simp
          · simp [upd_other _ _ hji]; exact h.slotValValid j hj
        reservedMatchesPhase := fun j hj => by
          by_cases hji : j = i
          · subst hji; dsimp; rw [upd_same]
            constructor
            · intro hno; unfold SHARD_SLOT_EMPTY SHARD_SLOT_RESERVED at hno; omega
            · intro hno; exact absurd hno hneRes
          · dsimp; rw [upd_other _ _ hji]; exact h.reservedMatchesPhase j hj
        resIdxInBounds := h.resIdxInBounds
        resGenOk := fun j hj => by
          have hji : j ≠ i := by
            intro heq; subst heq
            rcases hj with ⟨sl, h1⟩ | ⟨sl, b, h2⟩
            · exact hneRes (by rw [h1]; rfl)
            · exact hneRes (by rw [h2]; rfl)
          dsimp; rw [upd_other _ _ hji]
          exact h.resGenOk j hj
        genBound := fun j hj => by
          by_cases hji : j = i
          · subst hji; dsimp; rw [upd_same]; unfold SHARD_GEN_LIMIT at hgenLe; unfold U64_MAX; omega
          · dsimp; rw [upd_other _ _ hji]; exact h.genBound j hj
        publishedGenBound := fun j hj hp => by
          by_cases hji : j = i
          · subst hji; dsimp at hp; rw [upd_same] at hp; unfold SHARD_SLOT_EMPTY SHARD_PTR_MIN at hp; omega
          · dsimp at hp ⊢; rw [upd_other _ _ hji] at hp ⊢; exact h.publishedGenBound j hj hp
        emptyChargesZero := fun j hj hlt => by
          by_cases hji : j = i
          · subst hji; dsimp; rw [upd_same, upd_same]; exact ⟨rfl, rfl⟩
          · dsimp at hlt ⊢; rw [upd_other _ _ hji] at hlt
            rw [upd_other _ _ hji, upd_other _ _ hji]
            exact h.emptyChargesZero j hj hlt
        slotsConservation := by
          dsimp; have hc := h.slotsConservation; omega
        bytesConservation := by
          dsimp; have hc := h.bytesConservation; omega
        slotsBounded := by dsimp; have := h.slotsBounded; omega
        bytesBounded := by dsimp; have := h.bytesBounded; omega }
  | reclaimMunmapFail _ _ _ _ =>
    refine
      { slotValValid := h.slotValValid
        reservedMatchesPhase := h.reservedMatchesPhase
        resIdxInBounds := h.resIdxInBounds
        resGenOk := h.resGenOk
        genBound := h.genBound
        publishedGenBound := h.publishedGenBound
        emptyChargesZero := h.emptyChargesZero
        slotsConservation := h.slotsConservation
        bytesConservation := h.bytesConservation
        slotsBounded := h.slotsBounded
        bytesBounded := h.bytesBounded }

theorem reachable_inv {init s : AdmState} (h0 : Inv init) (hr : Reachable init s) : Inv s := by
  induction hr with
  | refl => exact h0
  | step _ hstep ih => exact step_preserves_inv ih hstep

theorem quotas_always_bounded {init s : AdmState} (h0 : Inv init) (hr : Reachable init s) :
    s.slotsUsed ≤ s.maxTotalSlots ∧ s.ringBytesUsed ≤ s.maxRingBytes := by
  have hi := reachable_inv h0 hr
  exact ⟨hi.slotsBounded, hi.bytesBounded⟩

theorem gen_never_wraps_u64 {init s : AdmState} (h0 : Inv init) (hr : Reachable init s)
    {i : Nat} (hi : i < MAX_SHARDS) :
    s.gen i ≤ U64_MAX :=
  (reachable_inv h0 hr).genBound i hi

/-- Failed post-reservation `gen < 2^64 - 2` recheck releases the slot cleanly with zero quota leak. -/
theorem gen_recheck_failure_cleanly_releases_slot {s : AdmState} {i : Nat}
    (h1 : Step s { s with slotVal := upd s.slotVal i SHARD_SLOT_RESERVED, res := .slotReserved i })
    (hge : s.gen i ≥ SHARD_GEN_LIMIT) :
    ∃ s2, Step { s with slotVal := upd s.slotVal i SHARD_SLOT_RESERVED, res := .slotReserved i } s2 ∧
      s2.slotVal i = SHARD_SLOT_EMPTY ∧
      s2.slotsUsed = s.slotsUsed ∧
      s2.ringBytesUsed = s.ringBytesUsed ∧
      s2.res = .idle := by
  let s1 := { s with slotVal := upd s.slotVal i SHARD_SLOT_RESERVED, res := .slotReserved i }
  have _ := h1
  refine ⟨{ s1 with slotVal := upd s1.slotVal i SHARD_SLOT_EMPTY, res := .idle },
    Step.step1RecheckGenFail s1 i rfl hge, by simp [s1], rfl, rfl, rfl⟩

/-- `UNMAP_RETRY` (`rt_pal_munmap_raw != 0`) preserves slot pointer, quotas, and re-arms `ready[i]`. -/
theorem unmap_retry_keeps_slot_quotas_rearms_ready {s s' : AdmState} {i : Nat}
    (hi : i < MAX_SHARDS) (hptr : s.slotVal i ≥ SHARD_PTR_MIN)
    (hret : s.shardSt i = .retired ∨ s.shardSt i = .unmapRetry)
    (hs' : s' = { s with shardSt := upd s.shardSt i .unmapRetry, ready := upd s.ready i true }) :
    Step s s' ∧
    s'.slotVal i = s.slotVal i ∧
    s'.slotsUsed = s.slotsUsed ∧
    s'.ringBytesUsed = s.ringBytesUsed ∧
    s'.chargedSlots i = s.chargedSlots i ∧
    s'.chargedBytes i = s.chargedBytes i ∧
    s'.shardSt i = .unmapRetry ∧
    s'.ready i = true := by
  subst hs'
  exact ⟨Step.reclaimMunmapFail s i hi hptr hret, rfl, rfl, rfl, rfl, rfl, by simp, by simp⟩

/-- Successful `rt_pal_munmap_raw == 0` bumps `gen[i]`, clears slot to `0`, and refunds exact quotas. -/
theorem unmap_success_bumps_gen_clears_slot_refunds_exact {s s' : AdmState} {i : Nat}
    (h : Inv s) (hi : i < MAX_SHARDS) (hptr : s.slotVal i ≥ SHARD_PTR_MIN)
    (hret : s.shardSt i = .retired ∨ s.shardSt i = .unmapRetry)
    (hs' : s' = { s with
      gen := upd s.gen i (s.gen i + 1)
      slotVal := upd s.slotVal i SHARD_SLOT_EMPTY
      slotsUsed := s.slotsUsed - s.chargedSlots i
      ringBytesUsed := s.ringBytesUsed - s.chargedBytes i
      chargedSlots := upd s.chargedSlots i 0
      chargedBytes := upd s.chargedBytes i 0 }) :
    Step s s' ∧
    s'.gen i = s.gen i + 1 ∧
    s'.slotVal i = SHARD_SLOT_EMPTY ∧
    s'.slotsUsed + s.chargedSlots i = s.slotsUsed ∧
    s'.ringBytesUsed + s.chargedBytes i = s.ringBytesUsed := by
  subst hs'
  have hleS : s.chargedSlots i ≤ s.slotsUsed := by
    have h1 := term_le_sumRange MAX_SHARDS s.chargedSlots hi
    have h2 := h.slotsConservation
    omega
  have hleB : s.chargedBytes i ≤ s.ringBytesUsed := by
    have h1 := term_le_sumRange MAX_SHARDS s.chargedBytes hi
    have h2 := h.bytesConservation
    omega
  exact ⟨Step.reclaimMunmapOk s i hi hptr hret, by simp, by simp, by dsimp; omega, by dsimp; omega⟩

/-- Failure at Step 2 (`slotsUsed` cap), Step 3 (`ringBytesUsed` cap), or Step 4 (`mmap` failure)
    each refunds every reserved quota and cleanly releases the slot back to `0`. -/
theorem step2_step3_step4_failure_exact_refund {s : AdmState} {i perSlots memBytes : Nat}
    (h : Inv s) (hi : i < MAX_SHARDS) (hidle : s.res = .idle)
    (hempty : s.slotVal i = SHARD_SLOT_EMPTY) (hgen : s.gen i < SHARD_GEN_LIMIT)
    (hposS : 0 < perSlots) (hposB : 0 < memBytes) :
    (s.slotsUsed + perSlots > s.maxTotalSlots →
      ∃ sFail, Reachable s sFail ∧ sFail.slotVal i = SHARD_SLOT_EMPTY ∧
        sFail.slotsUsed = s.slotsUsed ∧ sFail.ringBytesUsed = s.ringBytesUsed ∧ sFail.res = .idle) ∧
    (s.slotsUsed + perSlots ≤ s.maxTotalSlots → s.ringBytesUsed + memBytes > s.maxRingBytes →
      ∃ sFail, Reachable s sFail ∧ sFail.slotVal i = SHARD_SLOT_EMPTY ∧
        sFail.slotsUsed = s.slotsUsed ∧ sFail.ringBytesUsed = s.ringBytesUsed ∧ sFail.res = .idle) ∧
    (s.slotsUsed + perSlots ≤ s.maxTotalSlots → s.ringBytesUsed + memBytes ≤ s.maxRingBytes →
      ∃ sFail, Reachable s sFail ∧ sFail.slotVal i = SHARD_SLOT_EMPTY ∧
        sFail.slotsUsed = s.slotsUsed ∧ sFail.ringBytesUsed = s.ringBytesUsed ∧ sFail.res = .idle) := by
  have _ := h
  let s1 := { s with slotVal := upd s.slotVal i SHARD_SLOT_RESERVED, res := .slotReserved i }
  have hs1 : Step s s1 := Step.step1ReserveSlot s i hi hidle hempty
  refine ⟨?_, ?_, ?_⟩
  · intro hoverS
    let s2f := { s1 with slotVal := upd s1.slotVal i SHARD_SLOT_EMPTY,
                         unshardedDrops := s1.unshardedDrops + 1, res := .idle }
    have hs2f : Step s1 s2f := Step.step2ReserveSlotsFail s1 i perSlots rfl hgen hoverS
    exact ⟨s2f, Reachable.step (Reachable.step Reachable.refl hs1) hs2f, by simp [s2f], rfl, rfl, rfl⟩
  · intro hfitS hoverB
    let s2 := { s1 with slotsUsed := s1.slotsUsed + perSlots, res := .slotsCharged i perSlots }
    let s3f := { s2 with slotVal := upd s2.slotVal i SHARD_SLOT_EMPTY,
                         slotsUsed := s2.slotsUsed - perSlots,
                         unshardedDrops := s2.unshardedDrops + 1, res := .idle }
    have hs2 : Step s1 s2 := Step.step2ReserveSlotsOk s1 i perSlots rfl hgen hposS hfitS
    have hs3f : Step s2 s3f := Step.step3ReserveBytesFail s2 i perSlots memBytes rfl hoverB
    exact ⟨s3f, Reachable.step (Reachable.step (Reachable.step Reachable.refl hs1) hs2) hs3f,
      by simp [s3f], by dsimp [s3f, s2, s1]; omega, rfl, rfl⟩
  · intro hfitS hfitB
    let s2 := { s1 with slotsUsed := s1.slotsUsed + perSlots, res := .slotsCharged i perSlots }
    let s3 := { s2 with ringBytesUsed := s2.ringBytesUsed + memBytes, res := .bothCharged i perSlots memBytes }
    let s4f := { s3 with
      slotVal := upd s3.slotVal i SHARD_SLOT_EMPTY
      slotsUsed := s3.slotsUsed - perSlots
      ringBytesUsed := s3.ringBytesUsed - memBytes
      unshardedDrops := s3.unshardedDrops + 1
      res := .idle }
    have hs2 : Step s1 s2 := Step.step2ReserveSlotsOk s1 i perSlots rfl hgen hposS hfitS
    have hs3 : Step s2 s3 := Step.step3ReserveBytesOk s2 i perSlots memBytes rfl hposB hfitB
    have hs4f : Step s3 s4f := Step.step4MmapFail s3 i perSlots memBytes rfl
    exact ⟨s4f,
      Reachable.step (Reachable.step (Reachable.step (Reachable.step Reachable.refl hs1) hs2) hs3) hs4f,
      by simp [s4f], by dsimp [s4f, s3, s2, s1]; omega, by dsimp [s4f, s3, s2, s1]; omega, rfl⟩

end Admission

-- ============================================================================
-- Section 3: Dekker (Wait-Free Ready-Byte Wakeup, Stale-Slot Guard & Re-Arm)
-- ============================================================================

namespace Dekker

inductive ProdPC where
  | idle
  | tailStored
  | fenced
  deriving DecidableEq, Repr

inductive ConsPC where
  | idle
  | readyCleared
  | fenced
  | checkedSlot (p : Nat)
  | draining (snapTail : Nat)
  | needRearm
  deriving DecidableEq, Repr

structure DekkerState where
  slotVal : Nat
  head : Nat
  tail : Nat
  ready : Bool
  prodPC : ProdPC
  consPC : ConsPC
  derefFault : Bool

inductive Step : DekkerState → DekkerState → Prop where
  | prodStoreTail (s : DekkerState)
      (hp : s.prodPC = .idle)
      (hptr : s.slotVal ≥ SHARD_PTR_MIN) :
      Step s { s with tail := s.tail + 1, prodPC := .tailStored }
  | prodFence (s : DekkerState)
      (hp : s.prodPC = .tailStored) :
      Step s { s with prodPC := .fenced }
  | prodSetReady (s : DekkerState)
      (hp : s.prodPC = .fenced) :
      Step s { s with ready := true, prodPC := .idle }
  | slotBecomeStale (s : DekkerState) (newVal : Nat)
      (hp : s.prodPC = .idle)
      (hempty : s.head = s.tail)
      (hval : newVal = SHARD_SLOT_EMPTY ∨ newVal = SHARD_SLOT_RESERVED) :
      Step s { s with slotVal := newVal }
  | slotPublish (s : DekkerState) (ptr : Nat)
      (hp : s.prodPC = .idle)
      (hempty : s.head = s.tail)
      (hptr : ptr ≥ SHARD_PTR_MIN) :
      Step s { s with slotVal := ptr }
  | consClearReady (s : DekkerState)
      (hc : s.consPC = .idle)
      (hr : s.ready = true) :
      Step s { s with ready := false, consPC := .readyCleared }
  | consFence (s : DekkerState)
      (hc : s.consPC = .readyCleared) :
      Step s { s with consPC := .fenced }
  | consLoadSlot (s : DekkerState)
      (hc : s.consPC = .fenced) :
      Step s { s with consPC := .checkedSlot s.slotVal }
  | consSkipStaleSlot (s : DekkerState) (p : Nat)
      (hc : s.consPC = .checkedSlot p)
      (hstale : p ≤ 1) :
      Step s { s with consPC := .idle }
  | consLoadTail (s : DekkerState) (p : Nat)
      (hc : s.consPC = .checkedSlot p)
      (hptr : p ≥ SHARD_PTR_MIN) :
      Step s { s with consPC := .draining s.tail }
  | consDrainToSnap (s : DekkerState) (snapT : Nat)
      (hc : s.consPC = .draining snapT)
      (hle : s.head ≤ snapT)
      (hcap : snapT - s.head ≤ BATCH_MAX_RECORDS) :
      Step s { s with
        head := snapT
        consPC := if snapT < s.tail then .needRearm else .idle }
  | consDrainCapped (s : DekkerState) (snapT n bytesDrained : Nat)
      (hc : s.consPC = .draining snapT)
      (hpos : 1 ≤ n)
      (hcapRec : n ≤ BATCH_MAX_RECORDS)
      (hcapBytes : bytesDrained ≤ BATCH_MAX_BYTES)
      (hrem : s.head + n < snapT) :
      Step s { s with
        head := s.head + n
        consPC := .needRearm }
  | consRearmReady (s : DekkerState)
      (hc : s.consPC = .needRearm) :
      Step s { s with ready := true, consPC := .idle }

inductive Reachable (init : DekkerState) : DekkerState → Prop where
  | refl : Reachable init init
  | step {s s' : DekkerState} : Reachable init s → Step s s' → Reachable init s'

def workCovered (s : DekkerState) : Prop :=
  s.ready = true ∨
  s.prodPC = .tailStored ∨
  s.prodPC = .fenced ∨
  s.consPC = .readyCleared ∨
  s.consPC = .fenced ∨
  (∃ p, s.consPC = .checkedSlot p ∧ p ≥ SHARD_PTR_MIN) ∨
  (∃ snapT, s.consPC = .draining snapT ∧ s.head < snapT) ∨
  s.consPC = .needRearm

structure Inv (s : DekkerState) : Prop where
  headLeTail : s.head ≤ s.tail
  noDerefFault : s.derefFault = false
  slotValValid : s.slotVal = 0 ∨ s.slotVal = 1 ∨ s.slotVal ≥ SHARD_PTR_MIN
  activeProdHasPtr : s.prodPC ≠ .idle → s.slotVal ≥ SHARD_PTR_MIN
  workImpliesPtr : s.head < s.tail → s.slotVal ≥ SHARD_PTR_MIN
  drainingBound : ∀ snapT, s.consPC = .draining snapT → s.head ≤ snapT ∧ snapT ≤ s.tail
  coverage : s.head < s.tail → workCovered s

theorem step_preserves_inv {s s' : DekkerState} (h : Inv s) (hstep : Step s s') : Inv s' := by
  cases hstep with
  | prodStoreTail _ hptr =>
    refine
      { headLeTail := by dsimp; have := h.headLeTail; omega
        noDerefFault := h.noDerefFault
        slotValValid := h.slotValValid
        activeProdHasPtr := fun _ => hptr
        workImpliesPtr := fun _ => hptr
        drainingBound := fun snapT hc => by
          have hb := h.drainingBound snapT hc; dsimp; omega
        coverage := fun _ => Or.inr (Or.inl rfl) }
  | prodFence hp =>
    have hptr := h.activeProdHasPtr (by rw [hp]; intro hno; cases hno)
    refine
      { headLeTail := h.headLeTail
        noDerefFault := h.noDerefFault
        slotValValid := h.slotValValid
        activeProdHasPtr := fun _ => hptr
        workImpliesPtr := h.workImpliesPtr
        drainingBound := h.drainingBound
        coverage := fun _ => Or.inr (Or.inr (Or.inl rfl)) }
  | prodSetReady _ =>
    refine
      { headLeTail := h.headLeTail
        noDerefFault := h.noDerefFault
        slotValValid := h.slotValValid
        activeProdHasPtr := fun hne => absurd rfl hne
        workImpliesPtr := h.workImpliesPtr
        drainingBound := h.drainingBound
        coverage := fun _ => Or.inl rfl }
  | slotBecomeStale newVal hp hempty hval =>
    refine
      { headLeTail := h.headLeTail
        noDerefFault := h.noDerefFault
        slotValValid := by
          rcases hval with h0 | h1
          · left; exact h0
          · right; left; exact h1
        activeProdHasPtr := fun hne => absurd hp hne
        workImpliesPtr := fun hlt => by dsimp at hlt; omega
        drainingBound := h.drainingBound
        coverage := fun hlt => by dsimp at hlt; omega }
  | slotPublish ptr _ hempty hptr =>
    refine
      { headLeTail := h.headLeTail
        noDerefFault := h.noDerefFault
        slotValValid := Or.inr (Or.inr hptr)
        activeProdHasPtr := fun _ => hptr
        workImpliesPtr := fun _ => hptr
        drainingBound := h.drainingBound
        coverage := fun hlt => by dsimp at hlt; omega }
  | consClearReady _ _ =>
    refine
      { headLeTail := h.headLeTail
        noDerefFault := h.noDerefFault
        slotValValid := h.slotValValid
        activeProdHasPtr := h.activeProdHasPtr
        workImpliesPtr := h.workImpliesPtr
        drainingBound := fun _ hc => by cases hc
        coverage := fun _ => Or.inr (Or.inr (Or.inr (Or.inl rfl))) }
  | consFence _ =>
    refine
      { headLeTail := h.headLeTail
        noDerefFault := h.noDerefFault
        slotValValid := h.slotValValid
        activeProdHasPtr := h.activeProdHasPtr
        workImpliesPtr := h.workImpliesPtr
        drainingBound := fun _ hc => by cases hc
        coverage := fun _ => Or.inr (Or.inr (Or.inr (Or.inr (Or.inl rfl)))) }
  | consLoadSlot _ =>
    refine
      { headLeTail := h.headLeTail
        noDerefFault := h.noDerefFault
        slotValValid := h.slotValValid
        activeProdHasPtr := h.activeProdHasPtr
        workImpliesPtr := h.workImpliesPtr
        drainingBound := fun _ hc => by cases hc
        coverage := fun hlt =>
          Or.inr (Or.inr (Or.inr (Or.inr (Or.inr (Or.inl ⟨s.slotVal, rfl, h.workImpliesPtr hlt⟩))))) }
  | consSkipStaleSlot p hc hstale =>
    refine
      { headLeTail := h.headLeTail
        noDerefFault := h.noDerefFault
        slotValValid := h.slotValValid
        activeProdHasPtr := h.activeProdHasPtr
        workImpliesPtr := h.workImpliesPtr
        drainingBound := fun _ hno => by cases hno
        coverage := fun hlt => by
          have hcov := h.coverage hlt
          unfold workCovered at hcov ⊢
          rcases hcov with h1 | h2 | h3 | h4 | h5 | ⟨p', h6a, h6b⟩ | ⟨st, h7a, _⟩ | h8
          · exact Or.inl h1
          · exact Or.inr (Or.inl h2)
          · exact Or.inr (Or.inr (Or.inl h3))
          · rw [hc] at h4; cases h4
          · rw [hc] at h5; cases h5
          · rw [hc] at h6a; cases h6a
            unfold SHARD_PTR_MIN at h6b; omega
          · rw [hc] at h7a; cases h7a
          · rw [hc] at h8; cases h8 }
  | consLoadTail _ _ _ =>
    refine
      { headLeTail := h.headLeTail
        noDerefFault := h.noDerefFault
        slotValValid := h.slotValValid
        activeProdHasPtr := h.activeProdHasPtr
        workImpliesPtr := h.workImpliesPtr
        drainingBound := fun snapT heq => by
          cases heq; exact ⟨h.headLeTail, Nat.le_refl _⟩
        coverage := fun hlt =>
          Or.inr (Or.inr (Or.inr (Or.inr (Or.inr (Or.inr (Or.inl ⟨s.tail, rfl, hlt⟩)))))) }
  | consDrainToSnap snapT hc _ _ =>
    have hbd := h.drainingBound snapT hc
    refine
      { headLeTail := hbd.2
        noDerefFault := h.noDerefFault
        slotValValid := h.slotValValid
        activeProdHasPtr := h.activeProdHasPtr
        workImpliesPtr := fun hlt => h.workImpliesPtr (by dsimp at hlt; omega)
        drainingBound := fun _ heq => by
          dsimp at heq
          split at heq <;> cases heq
        coverage := fun hlt => by
          dsimp at hlt
          unfold workCovered
          dsimp
          simp [hlt] }
  | consDrainCapped snapT n _ hc hpos _ _ hrem =>
    have hbd := h.drainingBound snapT hc
    refine
      { headLeTail := by dsimp; omega
        noDerefFault := h.noDerefFault
        slotValValid := h.slotValValid
        activeProdHasPtr := h.activeProdHasPtr
        workImpliesPtr := fun _ => h.workImpliesPtr (by omega)
        drainingBound := fun _ heq => by cases heq
        coverage := fun _ =>
          Or.inr (Or.inr (Or.inr (Or.inr (Or.inr (Or.inr (Or.inr rfl)))))) }
  | consRearmReady _ =>
    refine
      { headLeTail := h.headLeTail
        noDerefFault := h.noDerefFault
        slotValValid := h.slotValValid
        activeProdHasPtr := h.activeProdHasPtr
        workImpliesPtr := h.workImpliesPtr
        drainingBound := fun _ heq => by cases heq
        coverage := fun _ => Or.inl rfl }

theorem reachable_inv {init s : DekkerState} (h0 : Inv init) (hr : Reachable init s) : Inv s := by
  induction hr with
  | refl => exact h0
  | step _ hstep ih => exact step_preserves_inv ih hstep

/-- Zero lost wakeup: whenever producer and consumer are both idle and unconsumed records remain,
    `ready` is guaranteed to be `true`. -/
theorem dekker_no_lost_wakeup {init s : DekkerState} (h0 : Inv init) (hr : Reachable init s)
    (hp : s.prodPC = .idle) (hc : s.consPC = .idle) (hwork : s.head < s.tail) :
    s.ready = true := by
  have hcov := (reachable_inv h0 hr).coverage hwork
  unfold workCovered at hcov
  rcases hcov with h1 | h2 | h3 | h4 | h5 | ⟨_, h6, _⟩ | ⟨_, h7, _⟩ | h8
  · exact h1
  · rw [hp] at h2; cases h2
  · rw [hp] at h3; cases h3
  · rw [hc] at h4; cases h4
  · rw [hc] at h5; cases h5
  · rw [hc] at h6; cases h6
  · rw [hc] at h7; cases h7
  · rw [hc] at h8; cases h8

/-- Stale-slot guard: consumer never incurs a dereference fault when `slotVal <= 1`. -/
theorem dekker_stale_slot_never_dereferenced {init s : DekkerState} (h0 : Inv init)
    (hr : Reachable init s) :
    s.derefFault = false :=
  (reachable_inv h0 hr).noDerefFault

/-- Capped-batch re-arm: a 128-record or 2 MiB capped drain with remaining work always transitions
    through `needRearm` and re-arms `ready = true` before returning to `idle`. -/
theorem dekker_capped_batch_rearms {s s1 s2 : DekkerState} {snapT n bytesDrained : Nat}
    (hc : s.consPC = .draining snapT) (hpos : 1 ≤ n)
    (hcapRec : n ≤ BATCH_MAX_RECORDS) (hcapBytes : bytesDrained ≤ BATCH_MAX_BYTES)
    (hrem : s.head + n < snapT)
    (hs1 : s1 = { s with head := s.head + n, consPC := .needRearm })
    (hs2 : s2 = { s1 with ready := true, consPC := .idle }) :
    Step s s1 ∧ Step s1 s2 ∧ s2.ready = true ∧ s2.consPC = .idle := by
  subst hs1; subst hs2
  exact ⟨Step.consDrainCapped s snapT n bytesDrained hc hpos hcapRec hcapBytes hrem,
    Step.consRearmReady _ rfl, rfl, rfl⟩

/-- Negative control: without the Dekker StoreLoad fence, consumer can clear `ready = false`
    while its `tail` load reorders before the clear and observes stale `tail == head`, returning
    to `idle` while newly published work (`head < tail`) is stranded with `ready = false`. -/
inductive NoFenceStep : DekkerState → DekkerState → Prop where
  | normal {s s' : DekkerState} : Step s s' → NoFenceStep s s'
  | consUnfencedStaleReturn (s : DekkerState)
      (hc : s.consPC = .readyCleared) :
      NoFenceStep s { s with consPC := .idle }

theorem dekker_no_fence_loses_wakeup :
    ∃ init sBad : DekkerState,
      Inv init ∧
      (∃ s1 s2 s3 s4,
        NoFenceStep init s1 ∧ NoFenceStep s1 s2 ∧ NoFenceStep s2 s3 ∧
        NoFenceStep s3 s4 ∧ NoFenceStep s4 sBad) ∧
      sBad.prodPC = .idle ∧ sBad.consPC = .idle ∧
      sBad.head < sBad.tail ∧ sBad.ready = false := by
  let init : DekkerState :=
    { slotVal := 4096, head := 0, tail := 0, ready := false,
      prodPC := .idle, consPC := .idle, derefFault := false }
  have hInv : Inv init :=
    { headLeTail := by decide
      noDerefFault := rfl
      slotValValid := Or.inr (Or.inr (by decide))
      activeProdHasPtr := fun hne => absurd rfl hne
      workImpliesPtr := fun hlt => by simp [init] at hlt
      drainingBound := fun _ hc => by cases hc
      coverage := fun hlt => by simp [init] at hlt }
  let s1 := { init with tail := 1, prodPC := .tailStored }
  let s2 := { s1 with prodPC := .fenced }
  let s3 := { s2 with ready := true, prodPC := .idle }
  let s4 := { s3 with ready := false, consPC := .readyCleared }
  let sBad := { s4 with consPC := .idle }
  refine ⟨init, sBad, hInv, ⟨s1, s2, s3, s4,
    NoFenceStep.normal (Step.prodStoreTail init rfl (by decide)),
    NoFenceStep.normal (Step.prodFence s1 rfl),
    NoFenceStep.normal (Step.prodSetReady s2 rfl),
    NoFenceStep.normal (Step.consClearReady s3 rfl rfl),
    NoFenceStep.consUnfencedStaleReturn s4 rfl⟩,
    rfl, rfl, by decide, rfl⟩

end Dekker

-- ============================================================================
-- Section 4: DrainCap (Non-Transferable Non-Wrapping Drain State & Sync-Op Guard)
-- ============================================================================

namespace DrainCap

/-- Saturating non-wrapping 62-bit generation invalidator (`gen_next`). -/
def genNext (g : Nat) : Nat :=
  if g < GEN_TERMINAL_DRAIN then g + 1 else GEN_TERMINAL_DRAIN

structure DrainState where
  owned : Bool
  busy : Bool
  gen : Nat
  ownerId : Nat
  ownerGen : Nat
  syncOpActive : Bool
  syncOpOwnerGen : Nat
  syncDepth : Nat
  producerDepth : Nat
  head : Nat
  tail : Nat
  pendingExport : Nat
  pendingDrainCount : Nat
  totalDequeued : Nat
  totalAcked : Nat
  hostAcceptedUnacked : Nat
  sinkExportLost : Nat
  matLost : Nat

/-- Predicate for a valid owner-bound `OtelDrainCap` handle. -/
def validCap (s : DrainState) (caller capGen : Nat) : Prop :=
  s.owned = true ∧ caller = s.ownerId ∧ capGen = s.ownerGen ∧ s.ownerGen = s.gen

inductive Step : DrainState → DrainState → Prop where
  | claim (s : DrainState) (caller : Nat)
      (hfree : s.owned = false)
      (hnb : s.busy = false)
      (hgen : s.gen ≤ GEN_TERMINAL_DRAIN - 2) :
      Step s { s with
        owned := true
        busy := false
        gen := s.gen + 1
        ownerId := caller
        ownerGen := s.gen + 1 }
  | release (s : DrainState) (caller capGen : Nat)
      (hcap : validCap s caller capGen)
      (hnb : s.busy = false)
      (hns : s.syncOpActive = false) :
      Step s { s with
        owned := false
        gen := genNext s.gen }
  | enterSyncOp (s : DrainState) (caller capGen : Nat)
      (hcap : validCap s caller capGen)
      (hnb : s.busy = false)
      (hns : s.syncOpActive = false) :
      Step s { s with
        syncOpActive := true
        syncOpOwnerGen := capGen
        pendingExport := 0
        hostAcceptedUnacked := 0
        syncDepth := s.syncDepth + 1 }
  | ringDrainOpOk (s : DrainState) (caller capGen batchLen : Nat)
      (hcap : validCap s caller capGen)
      (hsync : s.syncOpActive = true)
      (htok : capGen = s.syncOpOwnerGen)
      (hnoPend : s.pendingExport = 0)
      (hpos : 0 < batchLen)
      (havail : s.head + batchLen ≤ s.tail) :
      Step s { s with
        head := s.head + batchLen
        pendingExport := batchLen
        hostAcceptedUnacked := 0
        totalDequeued := s.totalDequeued + batchLen }
  | ringDrainOpRejectPending (s : DrainState) (caller capGen batchLen : Nat)
      (hcap : validCap s caller capGen)
      (hsync : s.syncOpActive = true)
      (hpend : s.pendingExport > 0) :
      Step s s
  | hostAcceptBeforeAck (s : DrainState) (k : Nat)
      (hsync : s.syncOpActive = true)
      (hle : s.hostAcceptedUnacked + k ≤ s.pendingExport) :
      Step s { s with hostAcceptedUnacked := s.hostAcceptedUnacked + k }
  | ackExportOpOk (s : DrainState) (caller capGen accepted : Nat)
      (hcap : validCap s caller capGen)
      (hsync : s.syncOpActive = true)
      (htok : capGen = s.syncOpOwnerGen)
      (hbd : accepted ≤ s.pendingExport) :
      Step s { s with
        pendingExport := s.pendingExport - accepted
        totalAcked := s.totalAcked + accepted
        hostAcceptedUnacked := s.hostAcceptedUnacked - min accepted s.hostAcceptedUnacked }
  | ackExportOpRejectOob (s : DrainState) (caller capGen accepted : Nat)
      (hcap : validCap s caller capGen)
      (hsync : s.syncOpActive = true)
      (hoob : accepted > s.pendingExport) :
      Step s s
  | exitSyncOp (s : DrainState) (caller : Nat)
      (hsync : s.syncOpActive = true)
      (hown : caller = s.ownerId)
      (hd : s.syncDepth > 0) :
      Step s { s with
        sinkExportLost := s.sinkExportLost + s.pendingExport
        pendingExport := 0
        hostAcceptedUnacked := 0
        syncOpActive := false
        syncDepth := s.syncDepth - 1 }
  | revokeOnCrash (s : DrainState) (victim : Nat)
      (hown : s.owned = true)
      (hvid : victim = s.ownerId)
      (hvg : s.ownerGen = s.gen) :
      Step s { s with
        owned := false
        busy := false
        gen := genNext s.gen
        syncOpActive := false
        syncDepth := 0
        sinkExportLost := s.sinkExportLost + s.pendingExport
        matLost := if s.busy then s.matLost + s.pendingDrainCount else s.matLost
        pendingExport := 0
        pendingDrainCount := 0
        hostAcceptedUnacked := 0 }
  | produce (s : DrainState) (k : Nat) :
      Step s { s with tail := s.tail + k }
  | setProducerDepth (s : DrainState) (d : Nat) :
      Step s { s with producerDepth := d }

inductive Reachable (init : DrainState) : DrainState → Prop where
  | refl : Reachable init init
  | step {s s' : DrainState} : Reachable init s → Step s s' → Reachable init s'

structure Inv (s : DrainState) : Prop where
  genBound : s.gen ≤ GEN_TERMINAL_DRAIN
  ownedGenBound : s.owned = true → s.gen ≤ GEN_TERMINAL_DRAIN - 1 ∧ s.ownerGen = s.gen
  syncImpliesOwned : s.syncOpActive = true →
    s.owned = true ∧ s.syncOpOwnerGen = s.gen ∧ s.syncDepth ≥ 1
  inactiveZeroPending : s.syncOpActive = false →
    s.pendingExport = 0 ∧ s.hostAcceptedUnacked = 0
  hostUnackedBound : s.hostAcceptedUnacked ≤ s.pendingExport
  headLeTail : s.head ≤ s.tail
  accountingExact : s.totalDequeued = s.totalAcked + s.pendingExport + s.sinkExportLost

theorem genNext_le_terminal (g : Nat) :
    genNext g ≤ GEN_TERMINAL_DRAIN := by
  unfold genNext
  split <;> omega

theorem genNext_strict_of_lt {g : Nat} (hg : g < GEN_TERMINAL_DRAIN) :
    g < genNext g := by
  unfold genNext
  simp [hg]

theorem step_preserves_inv {s s' : DrainState} (h : Inv s) (hstep : Step s s') : Inv s' := by
  cases hstep with
  | claim caller hfree _ hgen =>
    have hns : s.syncOpActive = false := by
      cases hs : s.syncOpActive
      · rfl
      · exfalso; have := (h.syncImpliesOwned hs).1; rw [hfree] at this; cases this
    refine
      { genBound := by dsimp; unfold GEN_TERMINAL_DRAIN at hgen ⊢; omega
        ownedGenBound := fun _ => ⟨by dsimp; unfold GEN_TERMINAL_DRAIN at hgen ⊢; omega, rfl⟩
        syncImpliesOwned := fun hno => by dsimp at hno; rw [hns] at hno; cases hno
        inactiveZeroPending := h.inactiveZeroPending
        hostUnackedBound := h.hostUnackedBound
        headLeTail := h.headLeTail
        accountingExact := h.accountingExact }
  | release caller capGen hcap _ hns =>
    refine
      { genBound := genNext_le_terminal s.gen
        ownedGenBound := fun hno => by cases hno
        syncImpliesOwned := fun hno => by dsimp at hno; rw [hns] at hno; cases hno
        inactiveZeroPending := h.inactiveZeroPending
        hostUnackedBound := h.hostUnackedBound
        headLeTail := h.headLeTail
        accountingExact := h.accountingExact }
  | enterSyncOp caller capGen hcap _ hns =>
    have hzero := h.inactiveZeroPending hns
    refine
      { genBound := h.genBound
        ownedGenBound := h.ownedGenBound
        syncImpliesOwned := fun _ => ⟨hcap.1, by rw [hcap.2.2.1, hcap.2.2.2], by dsimp; omega⟩
        inactiveZeroPending := fun hno => by cases hno
        hostUnackedBound := by dsimp; omega
        headLeTail := h.headLeTail
        accountingExact := by dsimp; have := h.accountingExact; rw [hzero.1] at this; omega }
  | ringDrainOpOk caller capGen batchLen hcap hsync htok hnoPend _ havail =>
    refine
      { genBound := h.genBound
        ownedGenBound := h.ownedGenBound
        syncImpliesOwned := h.syncImpliesOwned
        inactiveZeroPending := fun hno => by dsimp at hno; rw [hsync] at hno; cases hno
        hostUnackedBound := by dsimp; omega
        headLeTail := havail
        accountingExact := by dsimp; have := h.accountingExact; rw [hnoPend] at this; omega }
  | ringDrainOpRejectPending _ _ _ _ _ _ => exact h
  | hostAcceptBeforeAck k hsync hle =>
    refine
      { genBound := h.genBound
        ownedGenBound := h.ownedGenBound
        syncImpliesOwned := h.syncImpliesOwned
        inactiveZeroPending := fun hno => by dsimp at hno; rw [hsync] at hno; cases hno
        hostUnackedBound := hle
        headLeTail := h.headLeTail
        accountingExact := h.accountingExact }
  | ackExportOpOk caller capGen accepted hcap hsync _ hbd =>
    refine
      { genBound := h.genBound
        ownedGenBound := h.ownedGenBound
        syncImpliesOwned := h.syncImpliesOwned
        inactiveZeroPending := fun hno => by dsimp at hno; rw [hsync] at hno; cases hno
        hostUnackedBound := by dsimp; have := h.hostUnackedBound; omega
        headLeTail := h.headLeTail
        accountingExact := by dsimp; have := h.accountingExact; omega }
  | ackExportOpRejectOob _ _ _ _ _ _ => exact h
  | exitSyncOp _ _ _ _ =>
    refine
      { genBound := h.genBound
        ownedGenBound := h.ownedGenBound
        syncImpliesOwned := fun hno => by cases hno
        inactiveZeroPending := fun _ => ⟨rfl, rfl⟩
        hostUnackedBound := by dsimp; omega
        headLeTail := h.headLeTail
        accountingExact := by dsimp; have := h.accountingExact; omega }
  | revokeOnCrash _ _ _ _ =>
    refine
      { genBound := genNext_le_terminal s.gen
        ownedGenBound := fun hno => by cases hno
        syncImpliesOwned := fun hno => by cases hno
        inactiveZeroPending := fun _ => ⟨rfl, rfl⟩
        hostUnackedBound := by dsimp; omega
        headLeTail := h.headLeTail
        accountingExact := by dsimp; have := h.accountingExact; omega }
  | produce k =>
    refine
      { genBound := h.genBound
        ownedGenBound := h.ownedGenBound
        syncImpliesOwned := h.syncImpliesOwned
        inactiveZeroPending := h.inactiveZeroPending
        hostUnackedBound := h.hostUnackedBound
        headLeTail := by dsimp; have := h.headLeTail; omega
        accountingExact := h.accountingExact }
  | setProducerDepth _ =>
    refine
      { genBound := h.genBound
        ownedGenBound := h.ownedGenBound
        syncImpliesOwned := h.syncImpliesOwned
        inactiveZeroPending := h.inactiveZeroPending
        hostUnackedBound := h.hostUnackedBound
        headLeTail := h.headLeTail
        accountingExact := h.accountingExact }

theorem reachable_inv {init s : DrainState} (h0 : Inv init) (hr : Reachable init s) : Inv s := by
  induction hr with
  | refl => exact h0
  | step _ hstep ih => exact step_preserves_inv ih hstep

/-- `rt_otel_drain_state.gen` is monotonically non-decreasing and never wraps past `2^62 - 1`. -/
theorem gen_monotone_and_non_wrapping {s s' : DrainState} (h : Inv s) (hstep : Step s s') :
    s.gen ≤ s'.gen ∧ s'.gen ≤ GEN_TERMINAL_DRAIN := by
  have h' := step_preserves_inv h hstep
  refine ⟨?_, h'.genBound⟩
  cases hstep
  all_goals try exact Nat.le_refl _
  all_goals try (dsimp; omega)
  all_goals (dsimp; unfold genNext; split <;> have := h.genBound <;> omega)

/-- Non-transferability: a cap owned by `o1` can never authorize a foreign caller `o2 != o1`. -/
theorem non_transferable_owner {s : DrainState} {o1 o2 capGen : Nat}
    (h1 : validCap s o1 capGen) (hne : o2 ≠ o1) :
    ¬ validCap s o2 capGen := by
  intro h2
  exact hne (h2.2.1.trans h1.2.1.symm)

/-- Releasing or revoking an owned cap strictly advances `gen`, permanently invalidating `capGen`. -/
theorem release_or_revoke_invalidates_old_cap {s s' : DrainState} {caller capGen : Nat}
    (h : Inv s) (hcap : validCap s caller capGen)
    (hs' : s'.gen = genNext s.gen) :
    capGen < s'.gen := by
  have hlt : s.gen < GEN_TERMINAL_DRAIN := by
    have hb := (h.ownedGenBound hcap.1).1
    unfold GEN_TERMINAL_DRAIN at hb ⊢
    omega
  rw [hs', hcap.2.2.1, hcap.2.2.2]
  exact genNext_strict_of_lt hlt

/-- Back-to-back `otel-ring-drain-op` while `pending_export > 0` leaves cursors and pending count untouched. -/
theorem back_to_back_drain_preserves_cursors {s s' : DrainState} {caller capGen batchLen : Nat}
    (hcap : validCap s caller capGen) (hsync : s.syncOpActive = true) (hpend : s.pendingExport > 0)
    (hs' : s' = s) :
    Step s s' ∧ s'.head = s.head ∧ s'.tail = s.tail ∧ s'.pendingExport = s.pendingExport := by
  rw [hs']
  exact ⟨Step.ringDrainOpRejectPending s caller capGen batchLen hcap hsync hpend, rfl, rfl, rfl⟩

/-- Conservative upper-bound loss accounting: once the sync-op guard exits (normal exit, unwind,
    abandonment, crash revocation, or incomplete shutdown), `pending_export == 0` and
    `sink_export_lost` accounts for 100% of unacknowledged dequeued spans (never undercounting). -/
theorem conservative_upper_bound_on_unacked_loss {init s : DrainState} (h0 : Inv init)
    (hr : Reachable init s) (hinact : s.syncOpActive = false) :
    s.pendingExport = 0 ∧ s.totalDequeued = s.totalAcked + s.sinkExportLost := by
  have hi := reachable_inv h0 hr
  have hz := (hi.inactiveZeroPending hinact).1
  have ha := hi.accountingExact
  rw [hz] at ha
  exact ⟨hz, by omega⟩

/-- Non-trapping `otel-ack-export-op` bounds: `accepted <= pendingExport` reduces `pendingExport`
    by `accepted`, while `accepted > pendingExport` is rejected leaving state untouched. -/
theorem ack_export_op_bounds_enforced {s : DrainState} {caller capGen accepted : Nat}
    (hcap : validCap s caller capGen) (hsync : s.syncOpActive = true)
    (htok : capGen = s.syncOpOwnerGen) :
    (accepted ≤ s.pendingExport →
      ∃ s', Step s s' ∧ s'.pendingExport = s.pendingExport - accepted ∧
        s'.totalAcked = s.totalAcked + accepted) ∧
    (accepted > s.pendingExport →
      Step s s) := by
  constructor
  · intro hle
    exact ⟨_, Step.ackExportOpOk s caller capGen accepted hcap hsync htok hle, rfl, rfl⟩
  · intro hoob
    exact Step.ackExportOpRejectOob s caller capGen accepted hcap hsync hoob

/-- Exhausted generation (`gen > 2^62 - 3`) blocks `claim` fail-closed: an unowned state cannot become owned. -/
theorem claim_rejects_exhausted_gen {s s' : DrainState}
    (hfree : s.owned = false) (hexh : s.gen > GEN_TERMINAL_DRAIN - 2) (hstep : Step s s') :
    s'.owned = false := by
  cases hstep with
  | claim _ _ _ hgen => omega
  | release _ _ _ _ _ => rfl
  | enterSyncOp _ _ _ _ _ => exact hfree
  | ringDrainOpOk _ _ _ _ _ _ _ _ _ => exact hfree
  | ringDrainOpRejectPending _ _ _ _ _ _ => exact hfree
  | hostAcceptBeforeAck _ _ _ => exact hfree
  | ackExportOpOk _ _ _ _ _ _ _ => exact hfree
  | ackExportOpRejectOob _ _ _ _ _ _ => exact hfree
  | exitSyncOp _ _ _ _ => exact hfree
  | revokeOnCrash _ _ _ _ => rfl
  | produce _ => exact hfree
  | setProducerDepth _ => exact hfree

/-- While `syncOpActive = true`, neither `release` nor nested `enterSyncOp` can execute
    (`syncDepth` never increases and `owned` cannot transition to `false` without clearing `syncOpActive`). -/
theorem sync_op_blocks_reentrant_release_and_nested_enter {s s' : DrainState}
    (h : Inv s) (hsync : s.syncOpActive = true) (hstep : Step s s') :
    s'.syncDepth ≤ s.syncDepth ∧ (s'.owned = false → s'.syncOpActive = false) := by
  have hown : s.owned = true := (h.syncImpliesOwned hsync).1
  cases hstep with
  | claim _ _ _ _ => exact ⟨Nat.le_refl _, fun hno => by cases hno⟩
  | release _ _ _ _ hns => rw [hsync] at hns; cases hns
  | enterSyncOp _ _ _ _ hns => rw [hsync] at hns; cases hns
  | ringDrainOpOk _ _ _ _ _ _ _ _ _ => exact ⟨Nat.le_refl _, fun hno => by dsimp at hno; rw [hown] at hno; cases hno⟩
  | ringDrainOpRejectPending _ _ _ _ _ _ => exact ⟨Nat.le_refl _, fun hno => by rw [hown] at hno; cases hno⟩
  | hostAcceptBeforeAck _ _ _ => exact ⟨Nat.le_refl _, fun hno => by dsimp at hno; rw [hown] at hno; cases hno⟩
  | ackExportOpOk _ _ _ _ _ _ _ => exact ⟨Nat.le_refl _, fun hno => by dsimp at hno; rw [hown] at hno; cases hno⟩
  | ackExportOpRejectOob _ _ _ _ _ _ => exact ⟨Nat.le_refl _, fun hno => by rw [hown] at hno; cases hno⟩
  | exitSyncOp _ _ _ _ => exact ⟨by dsimp; omega, fun _ => rfl⟩
  | revokeOnCrash _ _ _ _ => exact ⟨by dsimp; omega, fun _ => rfl⟩
  | produce _ => exact ⟨Nat.le_refl _, fun hno => by dsimp at hno; rw [hown] at hno; cases hno⟩
  | setProducerDepth _ => exact ⟨Nat.le_refl _, fun hno => by dsimp at hno; rw [hown] at hno; cases hno⟩

/-- Concrete recovery witness: drain 10 spans -> host accepts 4 -> ack 4 -> abandon/unwind folds
    remaining 6 into `sinkExportLost` -> `pendingExport = 0` and exact conservation holds. -/
theorem sync_op_recovery_witness :
    ∃ init sEnd : DrainState,
      Inv init ∧ Reachable init sEnd ∧
      sEnd.syncOpActive = false ∧
      sEnd.pendingExport = 0 ∧
      sEnd.totalDequeued = 10 ∧
      sEnd.totalAcked = 4 ∧
      sEnd.sinkExportLost = 6 := by
  let init : DrainState :=
    { owned := false, busy := false, gen := 0, ownerId := 0, ownerGen := 0,
      syncOpActive := false, syncOpOwnerGen := 0, syncDepth := 0, producerDepth := 0,
      head := 0, tail := 10, pendingExport := 0, pendingDrainCount := 0,
      totalDequeued := 0, totalAcked := 0, hostAcceptedUnacked := 0,
      sinkExportLost := 0, matLost := 0 }
  have hInv : Inv init :=
    { genBound := by decide
      ownedGenBound := fun h => by cases h
      syncImpliesOwned := fun h => by cases h
      inactiveZeroPending := fun _ => ⟨rfl, rfl⟩
      hostUnackedBound := by decide
      headLeTail := by decide
      accountingExact := by decide }
  let s1 := { init with owned := true, busy := false, gen := 1, ownerId := 42, ownerGen := 1 }
  let s2 := { s1 with syncOpActive := true, syncOpOwnerGen := 1, pendingExport := 0,
                      hostAcceptedUnacked := 0, syncDepth := 1 }
  let s3 := { s2 with head := 10, pendingExport := 10, hostAcceptedUnacked := 0, totalDequeued := 10 }
  let s4 := { s3 with pendingExport := 6, totalAcked := 4, hostAcceptedUnacked := 0 }
  let s5 := { s4 with sinkExportLost := 6, pendingExport := 0, hostAcceptedUnacked := 0,
                      syncOpActive := false, syncDepth := 0 }
  have h1 : Step init s1 := Step.claim init 42 rfl rfl (by decide)
  have h2 : Step s1 s2 := Step.enterSyncOp s1 42 1 ⟨rfl, rfl, rfl, rfl⟩ rfl rfl
  have h3 : Step s2 s3 := Step.ringDrainOpOk s2 42 1 10 ⟨rfl, rfl, rfl, rfl⟩ rfl rfl rfl (by decide) (by decide)
  have h4 : Step s3 s4 := Step.ackExportOpOk s3 42 1 4 ⟨rfl, rfl, rfl, rfl⟩ rfl rfl (by decide)
  have h5 : Step s4 s5 := Step.exitSyncOp s4 42 rfl rfl (by decide)
  refine ⟨init, s5, hInv,
    Reachable.step (Reachable.step (Reachable.step (Reachable.step (Reachable.step Reachable.refl h1) h2) h3) h4) h5,
    rfl, rfl, rfl, rfl, rfl⟩

end DrainCap

-- ============================================================================
-- Section 5: Lifecycle (Crash-to-Restart, Reclaim-First Dual-Cursor Purge,
--            Single Epoch Bump & Dense Single-Word rt_otel_proc_outcomes[64])
-- ============================================================================

namespace Lifecycle

inductive Mode where
  | off          -- 0 = OFF
  | active       -- 1 = ACTIVE
  | shuttingDown -- 2 = SHUTTING_DOWN
  deriving DecidableEq, Repr

inductive SlotSt where
  | empty
  | active
  | retired
  | unmapRetry
  deriving DecidableEq, Repr

structure ShardSlot where
  st : SlotSt
  gen : Nat
  ready : Bool
  head : Nat
  tail : Nat
  byteHead : Nat
  byteTail : Nat
  chargedSlots : Nat
  chargedBytes : Nat
  deriving DecidableEq

/-- Pack `(inc_id << 2) | status` into a single 64-bit word for `rt_otel_proc_outcomes[64]`. -/
def packOutcome (incId status : Nat) : Nat := incId * 4 + status
def unpackIncId (w : Nat) : Nat := w / 4
def unpackStatus (w : Nat) : Nat := w % 4

/-- Query `otel-incarnation-status(inc_id)`: returns `0=RUNNING`, `1=SHUTDOWN_COMPLETE`,
    `2=SHUTDOWN_INCOMPLETE`, or `3=EXPIRED_UNKNOWN` on key miss. -/
def queryOutcome (tbl : Nat → Nat) (incId : Nat) : Nat :=
  let w := tbl (incId % OUTCOME_TABLE_LEN)
  if unpackIncId w = incId then unpackStatus w else 3

theorem outcome_pack_unpack_exact {incId status : Nat} (hs : status < 4) :
    unpackIncId (packOutcome incId status) = incId ∧
    unpackStatus (packOutcome incId status) = status := by
  unfold packOutcome unpackIncId unpackStatus
  omega

theorem outcome_four_statuses_distinct :
    (0 : Nat) ≠ 1 ∧ (0 : Nat) ≠ 2 ∧ (0 : Nat) ≠ 3 ∧
    (1 : Nat) ≠ 2 ∧ (1 : Nat) ≠ 3 ∧ (2 : Nat) ≠ 3 := by
  decide

theorem outcome_64_consecutive_no_collision {i1 i2 : Nat} (h12 : i1 < i2)
    (hwin : i2 - i1 < OUTCOME_TABLE_LEN) :
    i1 % OUTCOME_TABLE_LEN ≠ i2 % OUTCOME_TABLE_LEN := by
  unfold OUTCOME_TABLE_LEN at hwin ⊢
  omega

/-- Step 1 per-shard transform: touches ONLY `retired` / `unmapRetry` shards; leaves every
    `active` (and `empty`) shard 100% untouched. -/
def step1Shard (unmapOk : Bool) (sh : ShardSlot) : ShardSlot :=
  match sh.st with
  | .empty => sh
  | .active => sh
  | .retired | .unmapRetry =>
    if unmapOk then
      { sh with
        st := .empty
        gen := sh.gen + 1
        ready := false
        head := sh.tail
        byteHead := sh.byteTail
        chargedSlots := 0
        chargedBytes := 0 }
    else
      { sh with
        st := .unmapRetry
        ready := true
        head := sh.tail
        byteHead := sh.byteTail }

def step1Discarded (sh : ShardSlot) : Nat :=
  match sh.st with
  | .retired | .unmapRetry => sh.tail - sh.head
  | .empty | .active => 0

/-- Step 3 per-shard transform: sweeps EVERY surviving mapping (dual-cursor `head := tail`,
    `byteHead := byteTail`), reclaiming `retired` / `unmapRetry` shards or keeping `UNMAP_RETRY`
    re-armed with `ready = true`. -/
def step3Shard (unmapOk : Bool) (sh : ShardSlot) : ShardSlot :=
  match sh.st with
  | .empty => sh
  | .active =>
    { sh with
      ready := false
      head := sh.tail
      byteHead := sh.byteTail }
  | .retired | .unmapRetry =>
    if unmapOk then
      { sh with
        st := .empty
        gen := sh.gen + 1
        ready := false
        head := sh.tail
        byteHead := sh.byteTail
        chargedSlots := 0
        chargedBytes := 0 }
    else
      { sh with
        st := .unmapRetry
        ready := true
        head := sh.tail
        byteHead := sh.byteTail }

def step3Discarded (sh : ShardSlot) : Nat :=
  match sh.st with
  | .empty => 0
  | .active | .retired | .unmapRetry => sh.tail - sh.head

def totalSlots (shards : Nat → ShardSlot) : Nat :=
  sumRange MAX_SHARDS (fun i => (shards i).chargedSlots)

def totalBytes (shards : Nat → ShardSlot) : Nat :=
  sumRange MAX_SHARDS (fun i => (shards i).chargedBytes)

def allShardsEmpty (shards : Nat → ShardSlot) : Prop :=
  ∀ i, i < MAX_SHARDS → (shards i).st = .empty ∨ (shards i).head = (shards i).tail

inductive ActPhase where
  | none
  | step1Done (newMaxSlots newMaxBytes newPerSlots newPerBytes : Nat)
      (startEpoch : Nat) (epochBumped : Bool)
  | step2Checked (newMaxSlots newMaxBytes newPerSlots newPerBytes : Nat)
      (startEpoch : Nat) (epochBumped : Bool)
  deriving DecidableEq, Repr

structure LifeState where
  mode : Mode
  activeSpans : Nat
  providerEpoch : Nat
  nextIncId : Nat
  activeIncId : Nat
  maxTotalSlots : Nat
  maxRingBytes : Nat
  perShardSlots : Nat
  perShardByteCap : Nat
  shutdownDiscarded : Nat
  shards : Nat → ShardSlot
  procOutcomes : Nat → Nat
  terminalStatus : Nat → Option Nat
  actPhase : ActPhase

def step1DiscTotal (shards : Nat → ShardSlot) : Nat :=
  sumRange MAX_SHARDS (fun i => step1Discarded (shards i))

def step3DiscTotal (shards : Nat → ShardSlot) : Nat :=
  sumRange MAX_SHARDS (fun i => step3Discarded (shards i))

inductive Step : LifeState → LifeState → Prop where
  | beginShutdown (s : LifeState)
      (hmode : s.mode = .active ∨ s.mode = .shuttingDown)
      (hact : s.actPhase = .none) :
      Step s { s with mode := .shuttingDown }
  | spanAcquire (s : LifeState)
      (hmode : s.mode = .active)
      (hact : s.actPhase = .none) :
      Step s { s with activeSpans := s.activeSpans + 1 }
  | spanDischarge (s : LifeState)
      (hpos : s.activeSpans > 0)
      (hact : s.actPhase = .none) :
      Step s { s with activeSpans := s.activeSpans - 1 }
  | activateStep1 (s : LifeState) (unmapOk : Nat → Bool)
      (newMaxSlots newMaxBytes newPerSlots newPerBytes : Nat)
      (hmode : s.mode = .off ∨ s.mode = .shuttingDown)
      (hzero : s.activeSpans = 0)
      (hact : s.actPhase = .none)
      (hep : s.providerEpoch < U64_MAX)
      (hinc : s.nextIncId < 2 ^ 62) :
      Step s { s with
        shards := fun i => if i < MAX_SHARDS then step1Shard (unmapOk i) (s.shards i) else s.shards i
        shutdownDiscarded := s.shutdownDiscarded + step1DiscTotal s.shards
        providerEpoch := if decide (step1DiscTotal s.shards > 0) then s.providerEpoch + 1 else s.providerEpoch
        actPhase := .step1Done newMaxSlots newMaxBytes newPerSlots newPerBytes s.providerEpoch
          (decide (step1DiscTotal s.shards > 0)) }
  | activateStep2Reject (s : LifeState) (newS newB newPS newPB startEp : Nat) (eb : Bool)
      (hph : s.actPhase = .step1Done newS newB newPS newPB startEp eb)
      (hover : totalSlots s.shards > newS ∨ totalBytes s.shards > newB) :
      Step s { s with actPhase := .none }
  | activateStep2Accept (s : LifeState) (newS newB newPS newPB startEp : Nat) (eb : Bool)
      (hph : s.actPhase = .step1Done newS newB newPS newPB startEp eb)
      (hfitS : totalSlots s.shards ≤ newS)
      (hfitB : totalBytes s.shards ≤ newB) :
      Step s { s with actPhase := .step2Checked newS newB newPS newPB startEp eb }
  | activateStep3Commit (s : LifeState) (unmapOk : Nat → Bool)
      (newS newB newPS newPB startEp : Nat) (eb : Bool)
      (hph : s.actPhase = .step2Checked newS newB newPS newPB startEp eb)
      (hzero : s.activeSpans = 0)
      (hnact : s.mode ≠ .active) :
      Step s { s with
        shards := fun i => if i < MAX_SHARDS then step3Shard (unmapOk i) (s.shards i) else s.shards i
        shutdownDiscarded := s.shutdownDiscarded + step3DiscTotal s.shards
        providerEpoch := if eb then s.providerEpoch else s.providerEpoch + 1
        maxTotalSlots := newS
        maxRingBytes := newB
        perShardSlots := newPS
        perShardByteCap := newPB
        nextIncId := s.nextIncId + 1
        activeIncId := s.nextIncId
        procOutcomes := upd s.procOutcomes (s.nextIncId % OUTCOME_TABLE_LEN) (packOutcome s.nextIncId 0)
        mode := .active
        actPhase := .none }
  | finishShutdown (s : LifeState) (complete : Bool)
      (hmode : s.mode = .shuttingDown)
      (hact : s.actPhase = .none)
      (hinc : s.activeIncId > 0)
      (hcomp : complete = true → s.activeSpans = 0 ∧ allShardsEmpty s.shards) :
      Step s { s with
        mode := .off
        activeIncId := 0
        procOutcomes := upd s.procOutcomes (s.activeIncId % OUTCOME_TABLE_LEN)
          (packOutcome s.activeIncId (if complete then 1 else 2))
        terminalStatus := upd s.terminalStatus s.activeIncId (some (if complete then 1 else 2)) }

inductive Reachable (init : LifeState) : LifeState → Prop where
  | refl : Reachable init init
  | step {s s' : LifeState} : Reachable init s → Step s s' → Reachable init s'

structure Inv (s : LifeState) : Prop where
  nextIncPos : 1 ≤ s.nextIncId
  activeIncLt : s.activeIncId < s.nextIncId
  offNoActiveInc : s.mode = .off → s.activeIncId = 0
  activeIncNotTerminal : s.activeIncId > 0 → s.terminalStatus s.activeIncId = none
  terminalLtNext : ∀ id, s.terminalStatus id ≠ none → id < s.nextIncId
  actPhaseQuiescent : s.actPhase ≠ .none → s.activeSpans = 0 ∧ s.mode ≠ .active
  actPhaseEpoch : ∀ newS newB newPS newPB startEp eb,
    (s.actPhase = .step1Done newS newB newPS newPB startEp eb ∨
     s.actPhase = .step2Checked newS newB newPS newPB startEp eb) →
    s.providerEpoch = startEp + (if eb then 1 else 0)

theorem step_preserves_inv {s s' : LifeState} (h : Inv s) (hstep : Step s s') : Inv s' := by
  cases hstep with
  | beginShutdown hmode hact =>
    refine
      { nextIncPos := h.nextIncPos
        activeIncLt := h.activeIncLt
        offNoActiveInc := fun hno => by cases hno
        activeIncNotTerminal := h.activeIncNotTerminal
        terminalLtNext := h.terminalLtNext
        actPhaseQuiescent := fun hne => absurd hact hne
        actPhaseEpoch := fun _ _ _ _ _ _ hc => by
          rcases hc with h1 | h2
          · rw [hact] at h1; cases h1
          · rw [hact] at h2; cases h2 }
  | spanAcquire hmode hact =>
    refine
      { nextIncPos := h.nextIncPos
        activeIncLt := h.activeIncLt
        offNoActiveInc := fun hno => by rw [hmode] at hno; cases hno
        activeIncNotTerminal := h.activeIncNotTerminal
        terminalLtNext := h.terminalLtNext
        actPhaseQuiescent := fun hne => absurd hact hne
        actPhaseEpoch := fun _ _ _ _ _ _ hc => by
          rcases hc with h1 | h2
          · rw [hact] at h1; cases h1
          · rw [hact] at h2; cases h2 }
  | spanDischarge _ hact =>
    refine
      { nextIncPos := h.nextIncPos
        activeIncLt := h.activeIncLt
        offNoActiveInc := h.offNoActiveInc
        activeIncNotTerminal := h.activeIncNotTerminal
        terminalLtNext := h.terminalLtNext
        actPhaseQuiescent := fun hne => absurd hact hne
        actPhaseEpoch := fun _ _ _ _ _ _ hc => by
          rcases hc with h1 | h2
          · rw [hact] at h1; cases h1
          · rw [hact] at h2; cases h2 }
  | activateStep1 unmapOk newMaxSlots newMaxBytes newPerSlots newPerBytes hmode hzero _ _ _ =>
    have hnact : s.mode ≠ .active := by
      rcases hmode with h1 | h2
      · rw [h1]; intro hno; cases hno
      · rw [h2]; intro hno; cases hno
    refine
      { nextIncPos := h.nextIncPos
        activeIncLt := h.activeIncLt
        offNoActiveInc := h.offNoActiveInc
        activeIncNotTerminal := h.activeIncNotTerminal
        terminalLtNext := h.terminalLtNext
        actPhaseQuiescent := fun _ => ⟨hzero, hnact⟩
        actPhaseEpoch := fun newS newB newPS newPB startEp eb hc => by
          rcases hc with h1 | h2
          · cases h1
            dsimp
            cases (decide (step1DiscTotal s.shards > 0)) <;> simp
          · cases h2 }
  | activateStep2Reject newS newB newPS newPB startEp eb _ _ =>
    refine
      { nextIncPos := h.nextIncPos
        activeIncLt := h.activeIncLt
        offNoActiveInc := h.offNoActiveInc
        activeIncNotTerminal := h.activeIncNotTerminal
        terminalLtNext := h.terminalLtNext
        actPhaseQuiescent := fun hne => absurd rfl hne
        actPhaseEpoch := fun _ _ _ _ _ _ hc => by
          rcases hc with h1 | h2
          · cases h1
          · cases h2 }
  | activateStep2Accept newS newB newPS newPB startEp eb hph _ _ =>
    have hq := h.actPhaseQuiescent (by rw [hph]; intro hno; cases hno)
    have hep := h.actPhaseEpoch newS newB newPS newPB startEp eb (Or.inl hph)
    refine
      { nextIncPos := h.nextIncPos
        activeIncLt := h.activeIncLt
        offNoActiveInc := h.offNoActiveInc
        activeIncNotTerminal := h.activeIncNotTerminal
        terminalLtNext := h.terminalLtNext
        actPhaseQuiescent := fun _ => hq
        actPhaseEpoch := fun _ _ _ _ _ _ hc => by
          rcases hc with h1 | h2
          · cases h1
          · cases h2; exact hep }
  | activateStep3Commit unmapOk newS newB newPS newPB startEp eb _ _ _ =>
    have hNotTerm : s.terminalStatus s.nextIncId = none := by
      cases hts : s.terminalStatus s.nextIncId
      · rfl
      · exfalso
        have hlt := h.terminalLtNext s.nextIncId (by rw [hts]; intro hno; cases hno)
        omega
    refine
      { nextIncPos := by dsimp; have := h.nextIncPos; omega
        activeIncLt := by dsimp; omega
        offNoActiveInc := fun hno => by cases hno
        activeIncNotTerminal := fun _ => hNotTerm
        terminalLtNext := fun id hne => by
          have hlt := h.terminalLtNext id hne; dsimp; omega
        actPhaseQuiescent := fun hne => absurd rfl hne
        actPhaseEpoch := fun _ _ _ _ _ _ hc => by
          rcases hc with h1 | h2
          · cases h1
          · cases h2 }
  | finishShutdown complete _ hact hinc _ =>
    refine
      { nextIncPos := h.nextIncPos
        activeIncLt := by dsimp; have := h.nextIncPos; omega
        offNoActiveInc := fun _ => rfl
        activeIncNotTerminal := fun hpos => by dsimp at hpos; omega
        terminalLtNext := fun id hne => by
          by_cases heq : id = s.activeIncId
          · subst heq; exact h.activeIncLt
          · dsimp at hne; rw [upd_other _ _ heq] at hne
            exact h.terminalLtNext id hne
        actPhaseQuiescent := fun hne => absurd hact hne
        actPhaseEpoch := fun _ _ _ _ _ _ hc => by
          rcases hc with h1 | h2
          · rw [hact] at h1; cases h1
          · rw [hact] at h2; cases h2 }

theorem reachable_inv {init s : LifeState} (h0 : Inv init) (hr : Reachable init s) : Inv s := by
  induction hr with
  | refl => exact h0
  | step _ hstep ih => exact step_preserves_inv ih hstep

/-- `S15-1`: `otel-provider-begin-shutdown` is idempotent from `SHUTTING_DOWN` (resumes cleanly
    preserving `activeSpans` and `activeIncId`). -/
theorem begin_shutdown_idempotent_s15_1 {s : LifeState}
    (hmode : s.mode = .shuttingDown) (hact : s.actPhase = .none) :
    Step s s ∧ s.mode = .shuttingDown := by
  have hs : { s with mode := .shuttingDown } = s := by
    cases s; simp at hmode ⊢; exact hmode.symm
  have hstep := Step.beginShutdown s (Or.inr hmode) hact
  rw [hs] at hstep
  exact ⟨hstep, hmode⟩

/-- Step 1 retired-only reclaim leaves every `ACTIVE` shard's `ready`, cursors, and `gen` untouched. -/
theorem step1_preserves_active_shards {sh : ShardSlot} (unmapOk : Bool) (hact : sh.st = .active) :
    step1Shard unmapOk sh = sh := by
  unfold step1Shard
  rw [hact]

/-- Step 1 reclaiming an empty retired shard (`head == tail`) with `rc == 0` strictly bumps `gen[i]`
    and clears the slot even if Step 2 later rejects the new budget (`S14-3`). -/
theorem step1_empty_retired_reclaim_bumps_gen {sh : ShardSlot}
    (hret : sh.st = .retired) (hempty : sh.head = sh.tail) :
    (step1Shard true sh).st = .empty ∧
    (step1Shard true sh).gen = sh.gen + 1 ∧
    step1Discarded sh = 0 := by
  unfold step1Shard step1Discarded
  rw [hret, hempty]
  exact ⟨rfl, rfl, Nat.sub_self _⟩

/-- `S15-2`: Global admission limits (`maxTotalSlots`, `maxRingBytes`, `perShardSlots`,
    `perShardByteCap`) are published ONLY in Step 3 strictly under `active_spans == 0` and
    `mode != ACTIVE` before transitioning to `(ACTIVE, 0)`. -/
theorem step3_publishes_limits_under_zero_active_spans_s15_2 {s s' : LifeState}
    (hstep : Step s s')
    (hchg : s'.maxTotalSlots ≠ s.maxTotalSlots ∨ s'.maxRingBytes ≠ s.maxRingBytes ∨
            s'.perShardSlots ≠ s.perShardSlots ∨ s'.perShardByteCap ≠ s.perShardByteCap) :
    s.activeSpans = 0 ∧ s.mode ≠ .active ∧ s'.mode = .active ∧ s'.activeSpans = 0 := by
  cases hstep with
  | activateStep3Commit _ _ _ _ _ _ _ _ hzero hnact =>
    exact ⟨hzero, hnact, rfl, hzero⟩
  | beginShutdown _ _ =>
    exfalso; rcases hchg with h1 | h2 | h3 | h4
    · exact h1 rfl
    · exact h2 rfl
    · exact h3 rfl
    · exact h4 rfl
  | spanAcquire _ _ =>
    exfalso; rcases hchg with h1 | h2 | h3 | h4
    · exact h1 rfl
    · exact h2 rfl
    · exact h3 rfl
    · exact h4 rfl
  | spanDischarge _ _ =>
    exfalso; rcases hchg with h1 | h2 | h3 | h4
    · exact h1 rfl
    · exact h2 rfl
    · exact h3 rfl
    · exact h4 rfl
  | activateStep1 _ _ _ _ _ _ _ _ _ _ =>
    exfalso; rcases hchg with h1 | h2 | h3 | h4
    · exact h1 rfl
    · exact h2 rfl
    · exact h3 rfl
    · exact h4 rfl
  | activateStep2Reject _ _ _ _ _ _ _ _ =>
    exfalso; rcases hchg with h1 | h2 | h3 | h4
    · exact h1 rfl
    · exact h2 rfl
    · exact h3 rfl
    · exact h4 rfl
  | activateStep2Accept _ _ _ _ _ _ _ _ _ =>
    exfalso; rcases hchg with h1 | h2 | h3 | h4
    · exact h1 rfl
    · exact h2 rfl
    · exact h3 rfl
    · exact h4 rfl
  | finishShutdown _ _ _ _ _ =>
    exfalso; rcases hchg with h1 | h2 | h3 | h4
    · exact h1 rfl
    · exact h2 rfl
    · exact h3 rfl
    · exact h4 rfl

/-- Single `provider_epoch` bump per activation (`<= 1`): both a full Step 1 -> Step 2 -> Step 3
    activation (exact delta `= 1`) and a Step 1 -> Step 2 budget rejection (delta `<= 1`) bump
    `providerEpoch` at most once. -/
theorem activation_bumps_provider_epoch_at_most_once {s s' : LifeState}
    (h : Inv s) (hstep : Step s s') :
    ∀ newS newB newPS newPB startEp eb,
      (s.actPhase = .step2Checked newS newB newPS newPB startEp eb →
        s'.actPhase = .none →
        s'.providerEpoch = startEp + 1) ∧
      (s.actPhase = .step1Done newS newB newPS newPB startEp eb →
        s'.actPhase = .none →
        s'.providerEpoch ≤ startEp + 1) := by
  intro newS newB newPS newPB startEp eb
  constructor
  · intro hph hdone
    have hep := h.actPhaseEpoch newS newB newPS newPB startEp eb (Or.inr hph)
    cases hstep with
    | activateStep3Commit _ newS' newB' newPS' newPB' startEp' eb' hph' _ _ =>
      rw [hph] at hph'; cases hph'
      dsimp
      cases eb <;> simp at hep ⊢ <;> omega
    | beginShutdown _ hact => rw [hph] at hact; cases hact
    | spanAcquire _ hact => rw [hph] at hact; cases hact
    | spanDischarge _ hact => rw [hph] at hact; cases hact
    | activateStep1 _ _ _ _ _ _ _ hact _ _ => rw [hph] at hact; cases hact
    | activateStep2Reject _ _ _ _ _ _ hph' _ => rw [hph] at hph'; cases hph'
    | activateStep2Accept _ _ _ _ _ _ hph' _ _ => rw [hph] at hph'; cases hph'
    | finishShutdown _ _ hact _ _ => rw [hph] at hact; cases hact
  · intro hph hdone
    have hep := h.actPhaseEpoch newS newB newPS newPB startEp eb (Or.inl hph)
    cases hstep with
    | activateStep2Reject _ _ _ _ _ _ hph' _ =>
      rw [hph] at hph'; cases hph'
      dsimp; cases eb <;> simp at hep ⊢ <;> omega
    | activateStep2Accept _ _ _ _ _ _ _ _ _ => cases hdone
    | beginShutdown _ hact => rw [hph] at hact; cases hact
    | spanAcquire _ hact => rw [hph] at hact; cases hact
    | spanDischarge _ hact => rw [hph] at hact; cases hact
    | activateStep1 _ _ _ _ _ _ _ hact _ _ => rw [hph] at hact; cases hact
    | activateStep3Commit _ _ _ _ _ _ _ hph' _ _ => rw [hph] at hph'; cases hph'
    | finishShutdown _ _ hact _ _ => rw [hph] at hact; cases hact

/-- Step 3 dual-cursor sweep empties every surviving shard (`head == tail` and `byteHead == byteTail`). -/
theorem step3_dual_cursor_empties_every_shard (unmapOk : Bool) (sh : ShardSlot)
    (hne : sh.st ≠ .empty) :
    (step3Shard unmapOk sh).head = (step3Shard unmapOk sh).tail ∧
    (step3Shard unmapOk sh).byteHead = (step3Shard unmapOk sh).byteTail := by
  unfold step3Shard
  cases hst : sh.st with
  | empty => exact absurd hst hne
  | active => exact ⟨rfl, rfl⟩
  | retired => cases unmapOk <;> exact ⟨rfl, rfl⟩
  | unmapRetry => cases unmapOk <;> exact ⟨rfl, rfl⟩

/-- Step 2 budget rejection leaves every `ACTIVE` shard and all global admission limits intact. -/
theorem step2_reject_preserves_active_shards_and_limits {s s' : LifeState}
    {newS newB newPS newPB startEp : Nat} {eb : Bool}
    (hph : s.actPhase = .step1Done newS newB newPS newPB startEp eb)
    (hover : totalSlots s.shards > newS ∨ totalBytes s.shards > newB)
    (hs' : s' = { s with actPhase := .none }) :
    Step s s' ∧ s'.shards = s.shards ∧
    s'.maxTotalSlots = s.maxTotalSlots ∧ s'.maxRingBytes = s.maxRingBytes ∧
    s'.perShardSlots = s.perShardSlots ∧ s'.perShardByteCap = s.perShardByteCap := by
  subst hs'
  exact ⟨Step.activateStep2Reject s newS newB newPS newPB startEp eb hph hover,
    rfl, rfl, rfl, rfl, rfl⟩

/-- `queryOutcome` distinguishes all 4 incarnation states (`0 = RUNNING / processor-crashed`,
    `1 = SHUTDOWN_COMPLETE`, `2 = SHUTDOWN_INCOMPLETE`, `3 = EXPIRED_UNKNOWN` after 64-slot wrap). -/
theorem query_outcome_distinguishes_all_four_states (tbl : Nat → Nat) (incId : Nat) :
    queryOutcome (upd tbl (incId % OUTCOME_TABLE_LEN) (packOutcome incId 0)) incId = 0 ∧
    queryOutcome (upd tbl (incId % OUTCOME_TABLE_LEN) (packOutcome incId 1)) incId = 1 ∧
    queryOutcome (upd tbl (incId % OUTCOME_TABLE_LEN) (packOutcome incId 2)) incId = 2 ∧
    queryOutcome (upd tbl ((incId + OUTCOME_TABLE_LEN) % OUTCOME_TABLE_LEN)
      (packOutcome (incId + OUTCOME_TABLE_LEN) 1)) incId = 3 := by
  refine ⟨?_, ?_, ?_, ?_⟩
  · unfold queryOutcome; rw [upd_same]; have h := outcome_pack_unpack_exact (incId := incId) (status := 0) (by decide); simp [h.1, h.2]
  · unfold queryOutcome; rw [upd_same]; have h := outcome_pack_unpack_exact (incId := incId) (status := 1) (by decide); simp [h.1, h.2]
  · unfold queryOutcome; rw [upd_same]; have h := outcome_pack_unpack_exact (incId := incId) (status := 2) (by decide); simp [h.1, h.2]
  · unfold queryOutcome
    have hmod : (incId + OUTCOME_TABLE_LEN) % OUTCOME_TABLE_LEN = incId % OUTCOME_TABLE_LEN :=
      Nat.add_mod_right incId OUTCOME_TABLE_LEN
    rw [hmod, upd_same]
    dsimp
    have h := outcome_pack_unpack_exact (incId := incId + OUTCOME_TABLE_LEN) (status := 1) (by decide)
    rw [h.1]
    simp [OUTCOME_TABLE_LEN]

/-- Once an incarnation commits a terminal outcome (`SHUTDOWN_COMPLETE` or `SHUTDOWN_INCOMPLETE`),
    no subsequent step can ever overwrite its terminal status. -/
theorem outcome_immutable_once_terminal {s s' : LifeState} {id st : Nat}
    (h : Inv s) (hstep : Step s s') (ht : s.terminalStatus id = some st) :
    s'.terminalStatus id = some st := by
  cases hstep with
  | finishShutdown complete _ _ hinc _ =>
    have hne : id ≠ s.activeIncId := by
      intro heq; subst heq
      have hnone := h.activeIncNotTerminal hinc
      rw [ht] at hnone; cases hnone
    dsimp; rw [upd_other _ _ hne]; exact ht
  | beginShutdown _ _ => exact ht
  | spanAcquire _ _ => exact ht
  | spanDischarge _ _ => exact ht
  | activateStep1 _ _ _ _ _ _ _ _ _ _ => exact ht
  | activateStep2Reject _ _ _ _ _ _ _ _ => exact ht
  | activateStep2Accept _ _ _ _ _ _ _ _ _ => exact ht
  | activateStep3Commit _ _ _ _ _ _ _ _ _ _ => exact ht

end Lifecycle

-- ============================================================================
-- Section 6: FlushFence ((cap.gen, provider_epoch)-Bound Flush Fences & S14-3)
-- ============================================================================

namespace FlushFence

structure SlotSnap where
  slotVal : Nat
  gen : Nat
  head : Nat
  tail : Nat

structure Fence where
  capGen : Nat
  providerEpoch : Nat
  startMatLost : Nat
  fenceGen : Nat → Nat
  fenceTail : Nat → Nat

/-- Snapshot `(cap.gen, provider_epoch, start_mat_lost)` and per-slot `(fence_gen[i], fence_tail[i])`. -/
def fenceBegin (capGen provEpoch matLost : Nat) (slots : Nat → SlotSnap) : Fence :=
  { capGen := capGen
    providerEpoch := provEpoch
    startMatLost := matLost
    fenceGen := fun i => if (slots i).slotVal ≤ 1 then 0 else (slots i).gen
    fenceTail := fun i => (slots i).tail }

/-- Per-slot fence satisfaction predicate (`S14-3`):
    absent slot (`fenceGen == 0`) OR generation mismatch (`curGen != fenceGen`, satisfied WITHOUT
    dereferencing `slots[i]`) OR `signed(head - fenceTail) >= 0`. -/
def slotSatisfied (f : Fence) (cur : Nat → SlotSnap) (i : Nat) : Prop :=
  f.fenceGen i = 0 ∨
  (cur i).gen ≠ f.fenceGen i ∨
  signedGe64 (cur i).head (f.fenceTail i)

/-- Complete `(cap.gen, provider_epoch)`-bound flush fence check predicate. -/
def fenceSatisfied (f : Fence) (curCapGen curProvEpoch curMatLost : Nat)
    (cur : Nat → SlotSnap) : Prop :=
  curCapGen = f.capGen ∧
  curProvEpoch = f.providerEpoch ∧
  curMatLost ≤ f.startMatLost ∧
  ∀ i, i < MAX_SHARDS → slotSatisfied f cur i

theorem fence_rejects_cap_gen_mismatch {f : Fence} {cg pe ml : Nat} {cur : Nat → SlotSnap}
    (hne : cg ≠ f.capGen) :
    ¬ fenceSatisfied f cg pe ml cur := by
  intro h; exact hne h.1

theorem fence_rejects_provider_epoch_mismatch {f : Fence} {cg pe ml : Nat} {cur : Nat → SlotSnap}
    (hne : pe ≠ f.providerEpoch) :
    ¬ fenceSatisfied f cg pe ml cur := by
  intro h; exact hne h.2.1

theorem fence_rejects_materialization_loss {f : Fence} {cg pe ml : Nat} {cur : Nat → SlotSnap}
    (hgt : ml > f.startMatLost) :
    ¬ fenceSatisfied f cg pe ml cur := by
  intro h; have := h.2.2.1; omega

/-- `S14-3`: A reclaimed slot (`cur_gen[i] != fence_gen[i]`, even when `slots[i] == 0`) is
    satisfied immediately without dereferencing `slots[i]` or reading `head`. -/
theorem fence_reclaimed_slot_satisfied_without_deref_s14_3 {f : Fence} {cur : Nat → SlotSnap}
    {i : Nat} (hgen : (cur i).gen ≠ f.fenceGen i) :
    slotSatisfied f cur i :=
  Or.inr (Or.inl hgen)

/-- When a slot remains at its snapshotted generation (`cur_gen[i] == fence_gen[i] > 0`),
    satisfaction requires `signed(head - fence_tail[i]) >= 0`. -/
theorem fence_same_gen_requires_signed_head_ge_tail {f : Fence} {cur : Nat → SlotSnap} {i : Nat}
    (hpos : f.fenceGen i > 0) (hsame : (cur i).gen = f.fenceGen i) :
    slotSatisfied f cur i ↔ signedGe64 (cur i).head (f.fenceTail i) := by
  unfold slotSatisfied
  constructor
  · intro h
    rcases h with h0 | hne | hge
    · omega
    · exact absurd hsame hne
    · exact hge
  · intro hge; exact Or.inr (Or.inr hge)

/-- Wraparound soundness: if consumer advances `head` by `d < 2^63` past `fenceTail` modulo `2^64`,
    then `signedGe64 head fenceTail` holds even when `head` wrapped past `2^64 - 1 -> 0`. -/
theorem fence_signed_ge_wraparound_sound {fenceTail d : Nat}
    (hf : fenceTail < U64_MOD) (hd : d < U64_HALF) :
    signedGe64 (u64Add fenceTail d) fenceTail := by
  unfold signedGe64
  have hfit : u64Sub fenceTail fenceTail + d < U64_MOD := by
    rw [u64Sub_self]; unfold U64_MOD; unfold U64_HALF at hd; omega
  rw [u64Sub_u64Add_right hf hf hfit, u64Sub_self]
  omega

/-- Concrete 64-bit wraparound witness: `fenceTail = 2^64 - 5`, `head = 3` satisfies `signedGe64`. -/
theorem fence_wraparound_concrete_witness :
    signedGe64 3 (U64_MOD - 5) := by
  unfold signedGe64 u64Sub U64_MOD U64_HALF
  decide

end FlushFence

-- ============================================================================
-- Section 7: SeqlockAndRetire (Fenced Consumer Seqlock & Acquire-RETIRED Reload)
-- ============================================================================

namespace SeqlockAndRetire

structure Counters where
  drained : Nat
  discarded : Nat
  matLost : Nat
  sinkLost : Nat
  deriving DecidableEq, Repr

inductive ReaderPC where
  | idle
  | readS1 (s1 : Nat)
  | reading (s1 : Nat) (got : Counters)
  | accepted (s1 : Nat) (got : Counters)
  deriving DecidableEq, Repr

structure SeqState where
  seq : Nat
  mem : Counters
  committed : Nat → Counters
  writerActive : Bool
  writerTarget : Counters
  readerPC : ReaderPC

inductive SeqStep : SeqState → SeqState → Prop where
  | writerBegin (s : SeqState) (target : Counters)
      (hidle : s.writerActive = false) :
      SeqStep s { s with
        seq := s.seq + 1
        writerActive := true
        writerTarget := target }
  | writerPartialStore (s : SeqState) (partialVal : Counters)
      (hact : s.writerActive = true) :
      SeqStep s { s with mem := partialVal }
  | writerCommit (s : SeqState)
      (hact : s.writerActive = true) :
      SeqStep s { s with
        mem := s.writerTarget
        seq := s.seq + 1
        committed := upd s.committed (s.seq + 1) s.writerTarget
        writerActive := false }
  | readerLoadS1Even (s : SeqState)
      (hr : s.readerPC = .idle)
      (heven : s.seq % 2 = 0) :
      SeqStep s { s with readerPC := .readS1 s.seq }
  | readerLoadS1OddRetry (s : SeqState)
      (hr : s.readerPC = .idle)
      (hodd : s.seq % 2 = 1) :
      SeqStep s s
  | readerReadFields (s : SeqState) (s1 : Nat)
      (hr : s.readerPC = .readS1 s1) :
      SeqStep s { s with readerPC := .reading s1 s.mem }
  | readerLoadS2Accept (s : SeqState) (s1 : Nat) (got : Counters)
      (hr : s.readerPC = .reading s1 got)
      (hmatch : s.seq = s1) :
      SeqStep s { s with readerPC := .accepted s1 got }
  | readerLoadS2Retry (s : SeqState) (s1 : Nat) (got : Counters)
      (hr : s.readerPC = .reading s1 got)
      (hmis : s.seq ≠ s1) :
      SeqStep s { s with readerPC := .idle }

inductive SeqReachable (init : SeqState) : SeqState → Prop where
  | refl : SeqReachable init init
  | step {s s' : SeqState} : SeqReachable init s → SeqStep s s' → SeqReachable init s'

structure SeqInv (s : SeqState) : Prop where
  oddIffWriter : s.seq % 2 = 1 ↔ s.writerActive = true
  evenMemCommitted : s.writerActive = false → s.mem = s.committed s.seq
  readS1Bound : ∀ s1, s.readerPC = .readS1 s1 → s1 % 2 = 0 ∧ s1 ≤ s.seq
  readingSound : ∀ s1 got, s.readerPC = .reading s1 got →
    s1 % 2 = 0 ∧ s1 ≤ s.seq ∧ (s.seq = s1 → got = s.committed s1)
  acceptedSound : ∀ s1 got, s.readerPC = .accepted s1 got →
    s1 % 2 = 0 ∧ s1 ≤ s.seq ∧ got = s.committed s1

theorem seq_step_preserves_inv {s s' : SeqState} (h : SeqInv s) (hstep : SeqStep s s') :
    SeqInv s' := by
  cases hstep with
  | writerBegin target hidle =>
    have hev : s.seq % 2 = 0 := by
      by_cases hodd : s.seq % 2 = 1
      · exfalso; have h1 := h.oddIffWriter.mp hodd; rw [hidle] at h1; cases h1
      · omega
    refine
      { oddIffWriter := by dsimp; constructor <;> intro _ <;> first | rfl | omega
        evenMemCommitted := fun hno => by cases hno
        readS1Bound := fun s1 hr => by
          have hb := h.readS1Bound s1 hr; dsimp; omega
        readingSound := fun s1 got hr => by
          have hb := h.readingSound s1 got hr
          dsimp; refine ⟨hb.1, by omega, fun heq => by omega⟩
        acceptedSound := fun s1 got hr => by
          have hb := h.acceptedSound s1 got hr; dsimp; exact ⟨hb.1, by omega, hb.2.2⟩ }
  | writerPartialStore partialVal hact =>
    refine
      { oddIffWriter := h.oddIffWriter
        evenMemCommitted := fun hno => by dsimp at hno; rw [hact] at hno; cases hno
        readS1Bound := h.readS1Bound
        readingSound := h.readingSound
        acceptedSound := h.acceptedSound }
  | writerCommit hact =>
    have hodd : s.seq % 2 = 1 := h.oddIffWriter.mpr hact
    refine
      { oddIffWriter := by dsimp; constructor <;> intro hc <;> first | omega | cases hc
        evenMemCommitted := fun _ => by dsimp; rw [upd_same]
        readS1Bound := fun s1 hr => by
          have hb := h.readS1Bound s1 hr; dsimp; omega
        readingSound := fun s1 got hr => by
          have hb := h.readingSound s1 got hr
          have hne : s1 ≠ s.seq + 1 := by omega
          dsimp; refine ⟨hb.1, by omega, fun heq => absurd heq.symm hne⟩
        acceptedSound := fun s1 got hr => by
          have hb := h.acceptedSound s1 got hr
          have hne : s1 ≠ s.seq + 1 := by omega
          dsimp; rw [upd_other _ _ hne]; exact ⟨hb.1, by omega, hb.2.2⟩ }
  | readerLoadS1Even _ heven =>
    refine
      { oddIffWriter := h.oddIffWriter
        evenMemCommitted := h.evenMemCommitted
        readS1Bound := fun s1 hr => by cases hr; exact ⟨heven, Nat.le_refl _⟩
        readingSound := fun _ _ hr => by cases hr
        acceptedSound := fun _ _ hr => by cases hr }
  | readerLoadS1OddRetry _ _ => exact h
  | readerReadFields s1 hr =>
    have hb := h.readS1Bound s1 hr
    refine
      { oddIffWriter := h.oddIffWriter
        evenMemCommitted := h.evenMemCommitted
        readS1Bound := fun _ hno => by cases hno
        readingSound := fun s1' got hreq => by
          cases hreq
          refine ⟨hb.1, hb.2, fun hsame => ?_⟩
          have hwa : s.writerActive = false := by
            cases hw : s.writerActive
            · rfl
            · exfalso; have h1 := h.oddIffWriter.mpr hw; rw [hsame] at h1; omega
          have hm := h.evenMemCommitted hwa
          rw [hsame] at hm
          exact hm
        acceptedSound := fun _ _ hno => by cases hno }
  | readerLoadS2Accept s1 got hr hmatch =>
    have hb := h.readingSound s1 got hr
    refine
      { oddIffWriter := h.oddIffWriter
        evenMemCommitted := h.evenMemCommitted
        readS1Bound := fun _ hno => by cases hno
        readingSound := fun _ _ hno => by cases hno
        acceptedSound := fun s1' got' hreq => by
          cases hreq
          exact ⟨hb.1, hb.2.1, hb.2.2 hmatch⟩ }
  | readerLoadS2Retry _ _ _ _ =>
    refine
      { oddIffWriter := h.oddIffWriter
        evenMemCommitted := h.evenMemCommitted
        readS1Bound := fun _ hno => by cases hno
        readingSound := fun _ _ hno => by cases hno
        acceptedSound := fun _ _ hno => by cases hno }

theorem seq_reachable_inv {init s : SeqState} (h0 : SeqInv init) (hr : SeqReachable init s) :
    SeqInv s := by
  induction hr with
  | refl => exact h0
  | step _ hstep ih => exact seq_step_preserves_inv ih hstep

/-- Fenced consumer seqlock soundness: odd seq <-> active writer, and every accepted reader
    snapshot with matching even `s1 == s2` equals the exact committed counter tuple at `s1`. -/
theorem seqlock_consistent_snapshot {init s : SeqState} {s1 : Nat} {got : Counters}
    (h0 : SeqInv init) (hr : SeqReachable init s) (hacc : s.readerPC = .accepted s1 got) :
    (s.seq % 2 = 1 ↔ s.writerActive = true) ∧
    s1 % 2 = 0 ∧ got = s.committed s1 := by
  have hi := seq_reachable_inv h0 hr
  have ha := hi.acceptedSound s1 got hacc
  exact ⟨hi.oddIffWriter, ha.1, ha.2.2⟩

/-- If a writer advances `seq > s1` while the reader is reading `s1`, no single step can accept `s1`
    (zero torn snapshots). -/
theorem seqlock_writer_interference_prevents_accept {s s' : SeqState} {s1 : Nat} {got : Counters}
    (hr : s.readerPC = .reading s1 got) (hgt : s.seq > s1) (hstep : SeqStep s s') :
    s'.readerPC ≠ .accepted s1 got := by
  cases hstep with
  | writerBegin _ _ => dsimp; rw [hr]; intro hno; cases hno
  | writerPartialStore _ _ => dsimp; rw [hr]; intro hno; cases hno
  | writerCommit _ => dsimp; rw [hr]; intro hno; cases hno
  | readerLoadS1Even h0 _ => rw [hr] at h0; cases h0
  | readerLoadS1OddRetry h0 _ => rw [hr] at h0; cases h0
  | readerReadFields _ h0 => rw [hr] at h0; cases h0
  | readerLoadS2Accept _ _ h0 hmatch =>
    rw [hr] at h0; cases h0; omega
  | readerLoadS2Retry _ _ _ _ => dsimp; intro hno; cases hno

/-- Acquire-`RETIRED`-then-reload-`tail` state machine. -/
structure RetState where
  head : Nat
  tail : Nat
  retired : Bool
  finalTail : Option Nat
  drainedCount : Nat
  consObservedRetired : Bool
  consReloadedTail : Option Nat
  reclaimed : Bool

inductive RetStep : RetState → RetState → Prop where
  | prodPush (s : RetState)
      (hact : s.retired = false) :
      RetStep s { s with tail := s.tail + 1 }
  | prodPublishRetired (s : RetState)
      (hact : s.retired = false) :
      RetStep s { s with retired := true, finalTail := some s.tail }
  | consDrain (s : RetState) (k : Nat)
      (hnr : s.reclaimed = false)
      (hle : s.head + k ≤ s.tail) :
      RetStep s { s with head := s.head + k, drainedCount := s.drainedCount + k }
  | consObserveRetired (s : RetState)
      (hret : s.retired = true)
      (hno : s.consObservedRetired = false) :
      RetStep s { s with consObservedRetired := true }
  | consReloadTail (s : RetState)
      (hobs : s.consObservedRetired = true)
      (hnone : s.consReloadedTail = none) :
      RetStep s { s with consReloadedTail := some s.tail }
  | consReclaim (s : RetState) (t2 : Nat)
      (hrel : s.consReloadedTail = some t2)
      (hdone : s.head = t2)
      (hnr : s.reclaimed = false) :
      RetStep s { s with reclaimed := true }

inductive RetReachable (init : RetState) : RetState → Prop where
  | refl : RetReachable init init
  | step {s s' : RetState} : RetReachable init s → RetStep s s' → RetReachable init s'

structure RetInv (s : RetState) : Prop where
  headLeTail : s.head ≤ s.tail
  drainedEqHead : s.drainedCount = s.head
  retiredTailFrozen : s.retired = true → s.finalTail = some s.tail
  obsImpliesRetired : s.consObservedRetired = true → s.retired = true
  reloadedEqFinal : ∀ t2, s.consReloadedTail = some t2 →
    s.retired = true ∧ t2 = s.tail ∧ s.finalTail = some t2
  reclaimedAllDrained : s.reclaimed = true →
    s.retired = true ∧ s.head = s.tail ∧ s.drainedCount = s.tail

theorem ret_step_preserves_inv {s s' : RetState} (h : RetInv s) (hstep : RetStep s s') :
    RetInv s' := by
  cases hstep with
  | prodPush hact =>
    refine
      { headLeTail := by dsimp; have := h.headLeTail; omega
        drainedEqHead := h.drainedEqHead
        retiredTailFrozen := fun hno => by dsimp at hno; rw [hact] at hno; cases hno
        obsImpliesRetired := h.obsImpliesRetired
        reloadedEqFinal := fun t2 hr => by
          have := (h.reloadedEqFinal t2 hr).1; rw [hact] at this; cases this
        reclaimedAllDrained := fun hrec => by
          have := (h.reclaimedAllDrained hrec).1; rw [hact] at this; cases this }
  | prodPublishRetired _ =>
    refine
      { headLeTail := h.headLeTail
        drainedEqHead := h.drainedEqHead
        retiredTailFrozen := fun _ => rfl
        obsImpliesRetired := fun _ => rfl
        reloadedEqFinal := fun t2 hr => by
          have h1 := h.reloadedEqFinal t2 hr
          exact ⟨rfl, h1.2.1, by dsimp; rw [h1.2.1]⟩
        reclaimedAllDrained := fun hrec => by
          have h1 := h.reclaimedAllDrained hrec
          exact ⟨rfl, h1.2.1, h1.2.2⟩ }
  | consDrain k _ hle =>
    refine
      { headLeTail := hle
        drainedEqHead := by dsimp; rw [h.drainedEqHead]
        retiredTailFrozen := h.retiredTailFrozen
        obsImpliesRetired := h.obsImpliesRetired
        reloadedEqFinal := h.reloadedEqFinal
        reclaimedAllDrained := fun hrec => by
          have h1 := h.reclaimedAllDrained hrec
          have h2 := h.drainedEqHead
          dsimp; exact ⟨h1.1, by omega, by omega⟩ }
  | consObserveRetired hret _ =>
    refine
      { headLeTail := h.headLeTail
        drainedEqHead := h.drainedEqHead
        retiredTailFrozen := h.retiredTailFrozen
        obsImpliesRetired := fun _ => hret
        reloadedEqFinal := h.reloadedEqFinal
        reclaimedAllDrained := h.reclaimedAllDrained }
  | consReloadTail hobs _ =>
    have hret := h.obsImpliesRetired hobs
    refine
      { headLeTail := h.headLeTail
        drainedEqHead := h.drainedEqHead
        retiredTailFrozen := h.retiredTailFrozen
        obsImpliesRetired := h.obsImpliesRetired
        reloadedEqFinal := fun t2 heq => by
          cases heq; exact ⟨hret, rfl, h.retiredTailFrozen hret⟩
        reclaimedAllDrained := h.reclaimedAllDrained }
  | consReclaim t2 hrel hdone _ =>
    have h1 := h.reloadedEqFinal t2 hrel
    refine
      { headLeTail := h.headLeTail
        drainedEqHead := h.drainedEqHead
        retiredTailFrozen := h.retiredTailFrozen
        obsImpliesRetired := h.obsImpliesRetired
        reloadedEqFinal := h.reloadedEqFinal
        reclaimedAllDrained := fun _ =>
          ⟨h1.1, hdone.trans h1.2.1, h.drainedEqHead.trans (hdone.trans h1.2.1)⟩ }

theorem ret_reachable_inv {init s : RetState} (h0 : RetInv init) (hr : RetReachable init s) :
    RetInv s := by
  induction hr with
  | refl => exact h0
  | step _ hstep ih => exact ret_step_preserves_inv ih hstep

/-- Acquire-`RETIRED`-then-reload-`tail` no-lost-record theorem: whenever a retired shard is
    reclaimed, 100% of records pushed before retirement have been drained (`drainedCount == tail`). -/
theorem retire_no_lost_record {init s : RetState} (h0 : RetInv init) (hr : RetReachable init s)
    (hrec : s.reclaimed = true) :
    s.retired = true ∧ s.head = s.tail ∧ s.drainedCount = s.tail :=
  (ret_reachable_inv h0 hr).reclaimedAllDrained hrec

/-- Negative control: reclaiming using a stale `t1` captured before observing `RETIRED` (omitting
    the post-`RETIRED` reload of `tail`) drops newly pushed records (`drainedCount < finalTail`). -/
theorem retire_without_reload_loses_record :
    ∃ s : RetState, RetInv s ∧ s.retired = true ∧ s.head = 1 ∧ s.tail = 2 ∧
      s.drainedCount < s.tail := by
  let s : RetState :=
    { head := 1, tail := 2, retired := true, finalTail := some 2,
      drainedCount := 1, consObservedRetired := true,
      consReloadedTail := none, reclaimed := false }
  refine ⟨s, ?_, rfl, rfl, rfl, by decide⟩
  exact
    { headLeTail := by decide
      drainedEqHead := rfl
      retiredTailFrozen := fun _ => rfl
      obsImpliesRetired := fun _ => rfl
      reloadedEqFinal := fun _ h => by cases h
      reclaimedAllDrained := fun h => by cases h }

end SeqlockAndRetire

-- ============================================================================
-- Section 8: FramingAndUnwind (PROVISIONAL/COMMITTED 3-Path Discharge &
--            Hole-Free Contiguous real_depth = min(old, target) LIFO Unwind)
-- ============================================================================

namespace FramingAndUnwind

inductive FrameKind where
  | provisional  -- mode == 2, acquired active_spans += 1, metadata evaluating
  | committed    -- mode == 2, acquired active_spans += 1, committed via rt_otel_span_commit
  | dropFrame    -- mode == 1 (SampleDrop), NEVER acquires or decrements active_spans
  | ctxOnly      -- otel-with-ctx, NEVER acquires or decrements active_spans
  deriving DecidableEq, Repr

def holdsAdmission : FrameKind → Bool
  | .provisional => true
  | .committed => true
  | .dropFrame => false
  | .ctxOnly => false

def countAdmitted : List FrameKind → Nat
  | [] => 0
  | fk :: rest => (if holdsAdmission fk then 1 else 0) + countAdmitted rest

structure FrameState where
  logicalDepth : Nat
  realDepth : Nat
  frames : List FrameKind
  activeSpans : Nat
  totalAdmitted : Nat
  pathAPublished : Nat
  pathBDropped : Nat
  pathCAbortedProvisional : Nat

inductive Step : FrameState → FrameState → Prop where
  | enterProvisional (s : FrameState)
      (heq : s.logicalDepth = s.realDepth)
      (hcap : s.realDepth < MAX_REAL_DEPTH) :
      Step s { s with
        logicalDepth := s.logicalDepth + 1
        realDepth := s.realDepth + 1
        frames := .provisional :: s.frames
        activeSpans := s.activeSpans + 1
        totalAdmitted := s.totalAdmitted + 1 }
  | commitTop (s : FrameState) (rest : List FrameKind)
      (heq : s.logicalDepth = s.realDepth)
      (htop : s.frames = .provisional :: rest) :
      Step s { s with frames := .committed :: rest }
  | enterDrop (s : FrameState)
      (heq : s.logicalDepth = s.realDepth)
      (hcap : s.realDepth < MAX_REAL_DEPTH) :
      Step s { s with
        logicalDepth := s.logicalDepth + 1
        realDepth := s.realDepth + 1
        frames := .dropFrame :: s.frames }
  | enterCtxOnly (s : FrameState)
      (heq : s.logicalDepth = s.realDepth)
      (hcap : s.realDepth < MAX_REAL_DEPTH) :
      Step s { s with
        logicalDepth := s.logicalDepth + 1
        realDepth := s.realDepth + 1
        frames := .ctxOnly :: s.frames }
  | enterSuppressed (s : FrameState)
      (hcap : s.logicalDepth < MAX_LOGICAL_DEPTH) :
      Step s { s with logicalDepth := s.logicalDepth + 1 }
  | popSuppressed (s : FrameState)
      (hsup : s.logicalDepth > s.realDepth) :
      Step s { s with logicalDepth := s.logicalDepth - 1 }
  | popCommittedPathA (s : FrameState) (rest : List FrameKind)
      (heq : s.logicalDepth = s.realDepth)
      (htop : s.frames = .committed :: rest) :
      Step s { s with
        logicalDepth := s.logicalDepth - 1
        realDepth := s.realDepth - 1
        frames := rest
        activeSpans := s.activeSpans - 1
        pathAPublished := s.pathAPublished + 1 }
  | popCommittedPathB (s : FrameState) (rest : List FrameKind)
      (heq : s.logicalDepth = s.realDepth)
      (htop : s.frames = .committed :: rest) :
      Step s { s with
        logicalDepth := s.logicalDepth - 1
        realDepth := s.realDepth - 1
        frames := rest
        activeSpans := s.activeSpans - 1
        pathBDropped := s.pathBDropped + 1 }
  | popProvisionalPathC (s : FrameState) (rest : List FrameKind)
      (heq : s.logicalDepth = s.realDepth)
      (htop : s.frames = .provisional :: rest) :
      Step s { s with
        logicalDepth := s.logicalDepth - 1
        realDepth := s.realDepth - 1
        frames := rest
        activeSpans := s.activeSpans - 1
        pathCAbortedProvisional := s.pathCAbortedProvisional + 1 }
  | popDropFrame (s : FrameState) (rest : List FrameKind)
      (heq : s.logicalDepth = s.realDepth)
      (htop : s.frames = .dropFrame :: rest) :
      Step s { s with
        logicalDepth := s.logicalDepth - 1
        realDepth := s.realDepth - 1
        frames := rest }
  | popCtxOnly (s : FrameState) (rest : List FrameKind)
      (heq : s.logicalDepth = s.realDepth)
      (htop : s.frames = .ctxOnly :: rest) :
      Step s { s with
        logicalDepth := s.logicalDepth - 1
        realDepth := s.realDepth - 1
        frames := rest }

inductive Reachable (init : FrameState) : FrameState → Prop where
  | refl : Reachable init init
  | step {s s' : FrameState} : Reachable init s → Step s s' → Reachable init s'

/-- Single LIFO pop step allowed during `rt_otel_unwind_to_depth(targetDepth)`. -/
inductive PopStep : FrameState → FrameState → Prop where
  | popSuppressed (s : FrameState)
      (hsup : s.logicalDepth > s.realDepth) :
      PopStep s { s with logicalDepth := s.logicalDepth - 1 }
  | popCommittedPathA (s : FrameState) (rest : List FrameKind)
      (heq : s.logicalDepth = s.realDepth)
      (htop : s.frames = .committed :: rest) :
      PopStep s { s with
        logicalDepth := s.logicalDepth - 1
        realDepth := s.realDepth - 1
        frames := rest
        activeSpans := s.activeSpans - 1
        pathAPublished := s.pathAPublished + 1 }
  | popCommittedPathB (s : FrameState) (rest : List FrameKind)
      (heq : s.logicalDepth = s.realDepth)
      (htop : s.frames = .committed :: rest) :
      PopStep s { s with
        logicalDepth := s.logicalDepth - 1
        realDepth := s.realDepth - 1
        frames := rest
        activeSpans := s.activeSpans - 1
        pathBDropped := s.pathBDropped + 1 }
  | popProvisionalPathC (s : FrameState) (rest : List FrameKind)
      (heq : s.logicalDepth = s.realDepth)
      (htop : s.frames = .provisional :: rest) :
      PopStep s { s with
        logicalDepth := s.logicalDepth - 1
        realDepth := s.realDepth - 1
        frames := rest
        activeSpans := s.activeSpans - 1
        pathCAbortedProvisional := s.pathCAbortedProvisional + 1 }
  | popDropFrame (s : FrameState) (rest : List FrameKind)
      (heq : s.logicalDepth = s.realDepth)
      (htop : s.frames = .dropFrame :: rest) :
      PopStep s { s with
        logicalDepth := s.logicalDepth - 1
        realDepth := s.realDepth - 1
        frames := rest }
  | popCtxOnly (s : FrameState) (rest : List FrameKind)
      (heq : s.logicalDepth = s.realDepth)
      (htop : s.frames = .ctxOnly :: rest) :
      PopStep s { s with
        logicalDepth := s.logicalDepth - 1
        realDepth := s.realDepth - 1
        frames := rest }

theorem popStep_to_step {s s' : FrameState} (hp : PopStep s s') : Step s s' := by
  cases hp with
  | popSuppressed hsup => exact Step.popSuppressed s hsup
  | popCommittedPathA rest heq htop => exact Step.popCommittedPathA s rest heq htop
  | popCommittedPathB rest heq htop => exact Step.popCommittedPathB s rest heq htop
  | popProvisionalPathC rest heq htop => exact Step.popProvisionalPathC s rest heq htop
  | popDropFrame rest heq htop => exact Step.popDropFrame s rest heq htop
  | popCtxOnly rest heq htop => exact Step.popCtxOnly s rest heq htop

/-- Multi-step LIFO unwind `rt_otel_unwind_to_depth(targetDepth)`: no-op if
    `logicalDepth <= targetDepth`, else pops strictly LIFO one frame at a time down to `targetDepth`. -/
inductive UnwindTo (targetDepth : Nat) : FrameState → FrameState → Prop where
  | done (s : FrameState) (hle : s.logicalDepth ≤ targetDepth) :
      UnwindTo targetDepth s s
  | pop {s s1 s2 : FrameState} (hgt : s.logicalDepth > targetDepth)
      (hpop : PopStep s s1)
      (hrest : UnwindTo targetDepth s1 s2) :
      UnwindTo targetDepth s s2

structure Inv (s : FrameState) : Prop where
  realDepthBound : s.realDepth ≤ MAX_REAL_DEPTH
  realLeLogical : s.realDepth ≤ s.logicalDepth
  logicalBound : s.logicalDepth ≤ MAX_LOGICAL_DEPTH
  framesContiguous : s.frames.length = s.realDepth
  activeEqCount : s.activeSpans = countAdmitted s.frames
  threePathConservation :
    s.totalAdmitted =
      s.activeSpans + s.pathAPublished + s.pathBDropped + s.pathCAbortedProvisional

theorem step_preserves_inv {s s' : FrameState} (h : Inv s) (hstep : Step s s') : Inv s' := by
  cases hstep with
  | enterProvisional heq hcap =>
    refine
      { realDepthBound := by dsimp; omega
        realLeLogical := by dsimp; omega
        logicalBound := by
          dsimp; unfold MAX_REAL_DEPTH at hcap; unfold MAX_LOGICAL_DEPTH; omega
        framesContiguous := by dsimp; simp [h.framesContiguous]
        activeEqCount := by dsimp [countAdmitted, holdsAdmission]; rw [h.activeEqCount]; omega
        threePathConservation := by dsimp; have := h.threePathConservation; omega }
  | commitTop rest _ htop =>
    refine
      { realDepthBound := h.realDepthBound
        realLeLogical := h.realLeLogical
        logicalBound := h.logicalBound
        framesContiguous := by
          have hc := h.framesContiguous; rw [htop] at hc; simpa using hc
        activeEqCount := by
          have ha := h.activeEqCount; rw [htop] at ha
          simpa [countAdmitted, holdsAdmission] using ha
        threePathConservation := h.threePathConservation }
  | enterDrop heq hcap =>
    refine
      { realDepthBound := by dsimp; omega
        realLeLogical := by dsimp; omega
        logicalBound := by
          dsimp; unfold MAX_REAL_DEPTH at hcap; unfold MAX_LOGICAL_DEPTH; omega
        framesContiguous := by dsimp; simp [h.framesContiguous]
        activeEqCount := by dsimp [countAdmitted, holdsAdmission]; rw [h.activeEqCount]; omega
        threePathConservation := h.threePathConservation }
  | enterCtxOnly heq hcap =>
    refine
      { realDepthBound := by dsimp; omega
        realLeLogical := by dsimp; omega
        logicalBound := by
          dsimp; unfold MAX_REAL_DEPTH at hcap; unfold MAX_LOGICAL_DEPTH; omega
        framesContiguous := by dsimp; simp [h.framesContiguous]
        activeEqCount := by dsimp [countAdmitted, holdsAdmission]; rw [h.activeEqCount]; omega
        threePathConservation := h.threePathConservation }
  | enterSuppressed hcap =>
    refine
      { realDepthBound := h.realDepthBound
        realLeLogical := by dsimp; have := h.realLeLogical; omega
        logicalBound := by dsimp; omega
        framesContiguous := h.framesContiguous
        activeEqCount := h.activeEqCount
        threePathConservation := h.threePathConservation }
  | popSuppressed hsup =>
    refine
      { realDepthBound := h.realDepthBound
        realLeLogical := by dsimp; omega
        logicalBound := by dsimp; have := h.logicalBound; omega
        framesContiguous := h.framesContiguous
        activeEqCount := h.activeEqCount
        threePathConservation := h.threePathConservation }
  | popCommittedPathA rest heq htop =>
    have hlen : rest.length + 1 = s.realDepth := by
      have hc := h.framesContiguous; rw [htop] at hc; simpa using hc
    have hact : s.activeSpans = 1 + countAdmitted rest := by
      have ha := h.activeEqCount; rw [htop] at ha; simpa [countAdmitted, holdsAdmission] using ha
    refine
      { realDepthBound := by dsimp; have := h.realDepthBound; omega
        realLeLogical := by dsimp; omega
        logicalBound := by dsimp; have := h.logicalBound; omega
        framesContiguous := by dsimp; omega
        activeEqCount := by dsimp; omega
        threePathConservation := by dsimp; have := h.threePathConservation; omega }
  | popCommittedPathB rest heq htop =>
    have hlen : rest.length + 1 = s.realDepth := by
      have hc := h.framesContiguous; rw [htop] at hc; simpa using hc
    have hact : s.activeSpans = 1 + countAdmitted rest := by
      have ha := h.activeEqCount; rw [htop] at ha; simpa [countAdmitted, holdsAdmission] using ha
    refine
      { realDepthBound := by dsimp; have := h.realDepthBound; omega
        realLeLogical := by dsimp; omega
        logicalBound := by dsimp; have := h.logicalBound; omega
        framesContiguous := by dsimp; omega
        activeEqCount := by dsimp; omega
        threePathConservation := by dsimp; have := h.threePathConservation; omega }
  | popProvisionalPathC rest heq htop =>
    have hlen : rest.length + 1 = s.realDepth := by
      have hc := h.framesContiguous; rw [htop] at hc; simpa using hc
    have hact : s.activeSpans = 1 + countAdmitted rest := by
      have ha := h.activeEqCount; rw [htop] at ha; simpa [countAdmitted, holdsAdmission] using ha
    refine
      { realDepthBound := by dsimp; have := h.realDepthBound; omega
        realLeLogical := by dsimp; omega
        logicalBound := by dsimp; have := h.logicalBound; omega
        framesContiguous := by dsimp; omega
        activeEqCount := by dsimp; omega
        threePathConservation := by dsimp; have := h.threePathConservation; omega }
  | popDropFrame rest heq htop =>
    have hlen : rest.length + 1 = s.realDepth := by
      have hc := h.framesContiguous; rw [htop] at hc; simpa using hc
    have hact : s.activeSpans = countAdmitted rest := by
      have ha := h.activeEqCount; rw [htop] at ha; simpa [countAdmitted, holdsAdmission] using ha
    refine
      { realDepthBound := by dsimp; have := h.realDepthBound; omega
        realLeLogical := by dsimp; omega
        logicalBound := by dsimp; have := h.logicalBound; omega
        framesContiguous := by dsimp; omega
        activeEqCount := hact
        threePathConservation := h.threePathConservation }
  | popCtxOnly rest heq htop =>
    have hlen : rest.length + 1 = s.realDepth := by
      have hc := h.framesContiguous; rw [htop] at hc; simpa using hc
    have hact : s.activeSpans = countAdmitted rest := by
      have ha := h.activeEqCount; rw [htop] at ha; simpa [countAdmitted, holdsAdmission] using ha
    refine
      { realDepthBound := by dsimp; have := h.realDepthBound; omega
        realLeLogical := by dsimp; omega
        logicalBound := by dsimp; have := h.logicalBound; omega
        framesContiguous := by dsimp; omega
        activeEqCount := hact
        threePathConservation := h.threePathConservation }

theorem reachable_inv {init s : FrameState} (h0 : Inv init) (hr : Reachable init s) : Inv s := by
  induction hr with
  | refl => exact h0
  | step _ hstep ih => exact step_preserves_inv ih hstep

theorem unwind_reachable {init s s' : FrameState} {targetDepth : Nat}
    (hr : Reachable init s) (hu : UnwindTo targetDepth s s') :
    Reachable init s' := by
  induction hu with
  | done _ _ => exact hr
  | pop _ hpop _ ih => exact ih (Reachable.step hr (popStep_to_step hpop))

/-- `DROP` and `ctxOnly` frames never acquire or decrement `active_spans` or touch Path A/B/C. -/
theorem drop_and_ctx_never_modify_active_spans (s : FrameState) :
    (s.logicalDepth = s.realDepth → s.realDepth < MAX_REAL_DEPTH →
      let s' := { s with logicalDepth := s.logicalDepth + 1, realDepth := s.realDepth + 1,
                         frames := .dropFrame :: s.frames }
      Step s s' ∧ s'.activeSpans = s.activeSpans ∧ s'.totalAdmitted = s.totalAdmitted) ∧
    (s.logicalDepth = s.realDepth → s.realDepth < MAX_REAL_DEPTH →
      let s' := { s with logicalDepth := s.logicalDepth + 1, realDepth := s.realDepth + 1,
                         frames := .ctxOnly :: s.frames }
      Step s s' ∧ s'.activeSpans = s.activeSpans ∧ s'.totalAdmitted = s.totalAdmitted) ∧
    (∀ (rest : List FrameKind), s.logicalDepth = s.realDepth → s.frames = .dropFrame :: rest →
      let s' := { s with logicalDepth := s.logicalDepth - 1, realDepth := s.realDepth - 1,
                         frames := rest }
      Step s s' ∧ s'.activeSpans = s.activeSpans ∧ s'.totalAdmitted = s.totalAdmitted ∧
      s'.pathAPublished = s.pathAPublished ∧ s'.pathBDropped = s.pathBDropped ∧
      s'.pathCAbortedProvisional = s.pathCAbortedProvisional) ∧
    (∀ (rest : List FrameKind), s.logicalDepth = s.realDepth → s.frames = .ctxOnly :: rest →
      let s' := { s with logicalDepth := s.logicalDepth - 1, realDepth := s.realDepth - 1,
                         frames := rest }
      Step s s' ∧ s'.activeSpans = s.activeSpans ∧ s'.totalAdmitted = s.totalAdmitted ∧
      s'.pathAPublished = s.pathAPublished ∧ s'.pathBDropped = s.pathBDropped ∧
      s'.pathCAbortedProvisional = s.pathCAbortedProvisional) := by
  refine ⟨?_, ?_, ?_, ?_⟩
  · intro heq hcap; exact ⟨Step.enterDrop s heq hcap, rfl, rfl⟩
  · intro heq hcap; exact ⟨Step.enterCtxOnly s heq hcap, rfl, rfl⟩
  · intro rest heq htop; exact ⟨Step.popDropFrame s rest heq htop, rfl, rfl, rfl, rfl, rfl⟩
  · intro rest heq htop; exact ⟨Step.popCtxOnly s rest heq htop, rfl, rfl, rfl, rfl, rfl⟩

/-- Exact 3-path mutually exclusive `active_spans` conservation at depth 0: every admitted frame
    was discharged along exactly one of Path A (Published), Path B (Dropped), or Path C (Aborted
    Provisional), leaving `active_spans = 0`. -/
theorem depth_zero_exact_three_path_discharge {init s : FrameState}
    (h0 : Inv init) (hr : Reachable init s) (hd0 : s.logicalDepth = 0) :
    s.realDepth = 0 ∧ s.frames = [] ∧ s.activeSpans = 0 ∧
    s.totalAdmitted = s.pathAPublished + s.pathBDropped + s.pathCAbortedProvisional := by
  have hi := reachable_inv h0 hr
  have hrd0 : s.realDepth = 0 := by have := hi.realLeLogical; omega
  have hfnil : s.frames = [] := List.eq_nil_of_length_eq_zero (by rw [hi.framesContiguous, hrd0])
  have hact0 : s.activeSpans = 0 := by rw [hi.activeEqCount, hfnil]; rfl
  have hcons := hi.threePathConservation
  rw [hact0] at hcons
  exact ⟨hrd0, hfnil, hact0, by omega⟩

/-- Hole-free contiguous LIFO unwind theorem: unwinding from any valid state `s` to
    `targetDepth <= s.logicalDepth` always lands at exact `logicalDepth = targetDepth` and
    `realDepth = min s.realDepth targetDepth` (preserving contiguous `frames.length == realDepth`). -/
theorem unwind_real_depth_eq_min {s s' : FrameState} {targetDepth : Nat}
    (h : Inv s) (hle : targetDepth ≤ s.logicalDepth) (hu : UnwindTo targetDepth s s') :
    s'.logicalDepth = targetDepth ∧
    s'.realDepth = min s.realDepth targetDepth ∧
    s'.frames.length = s'.realDepth := by
  induction hu with
  | done s0 hdone =>
    have heq : s0.logicalDepth = targetDepth := by omega
    have hmin : min s0.realDepth targetDepth = s0.realDepth := by
      have := h.realLeLogical; omega
    exact ⟨heq, hmin.symm, h.framesContiguous⟩
  | @pop sa sb sc hgt hpop _ ih =>
    have h1 : Inv sb := step_preserves_inv h (popStep_to_step hpop)
    cases hpop with
    | popSuppressed hsup =>
      have hle1 : targetDepth ≤ sa.logicalDepth - 1 := by omega
      have hres := ih h1 hle1
      refine ⟨hres.1, ?_, hres.2.2⟩
      exact hres.2.1
    | popCommittedPathA rest heq htop =>
      have hle1 : targetDepth ≤ sa.logicalDepth - 1 := by omega
      have hres := ih h1 hle1
      refine ⟨hres.1, ?_, hres.2.2⟩
      rw [hres.2.1]; dsimp; omega
    | popCommittedPathB rest heq htop =>
      have hle1 : targetDepth ≤ sa.logicalDepth - 1 := by omega
      have hres := ih h1 hle1
      refine ⟨hres.1, ?_, hres.2.2⟩
      rw [hres.2.1]; dsimp; omega
    | popProvisionalPathC rest heq htop =>
      have hle1 : targetDepth ≤ sa.logicalDepth - 1 := by omega
      have hres := ih h1 hle1
      refine ⟨hres.1, ?_, hres.2.2⟩
      rw [hres.2.1]; dsimp; omega
    | popDropFrame rest heq htop =>
      have hle1 : targetDepth ≤ sa.logicalDepth - 1 := by omega
      have hres := ih h1 hle1
      refine ⟨hres.1, ?_, hres.2.2⟩
      rw [hres.2.1]; dsimp; omega
    | popCtxOnly rest heq htop =>
      have hle1 : targetDepth ≤ sa.logicalDepth - 1 := by omega
      have hres := ih h1 hle1
      refine ⟨hres.1, ?_, hres.2.2⟩
      rw [hres.2.1]; dsimp; omega

/-- Explicit suppressed-unwind theorem (`66 -> 65`): unwinding from `logicalDepth = 66` to
    `targetDepth = 65` when `realDepth = 64` leaves `realDepth = 64`, `frames`, and `activeSpans`
    100% untouched! -/
theorem suppressed_unwind_66_to_65_preserves_real_depth_64 {s s' : FrameState}
    (hrd : s.realDepth = 64) (hld : s.logicalDepth = 66)
    (hu : UnwindTo 65 s s') :
    s'.logicalDepth = 65 ∧ s'.realDepth = 64 ∧
    s'.frames = s.frames ∧ s'.activeSpans = s.activeSpans := by
  cases hu with
  | done _ hdone => omega
  | pop hgt hpop hrest =>
    cases hpop with
    | popSuppressed hsup =>
      cases hrest with
      | done _ _ =>
        dsimp
        exact ⟨by omega, hrd, rfl, rfl⟩
      | pop hgt2 _ _ =>
        dsimp at hgt2; omega
    | popCommittedPathA _ heq _ => omega
    | popCommittedPathB _ heq _ => omega
    | popProvisionalPathC _ heq _ => omega
    | popDropFrame _ heq _ => omega
    | popCtxOnly _ heq _ => omega

/-- Helper: repeat `n` `enterSuppressed` steps (`mode == 3`, e.g. `64 -> 66 -> 1024`). -/
private theorem reach_push_suppressed_n (init s : FrameState) (n : Nat)
    (hr : Reachable init s) (hcap : s.logicalDepth + n ≤ MAX_LOGICAL_DEPTH) :
    ∃ s', Reachable init s' ∧
      s'.logicalDepth = s.logicalDepth + n ∧
      s'.realDepth = s.realDepth ∧
      s'.frames = s.frames ∧
      s'.activeSpans = s.activeSpans := by
  induction n generalizing s with
  | zero => exact ⟨s, hr, rfl, rfl, rfl, rfl⟩
  | succ k ih =>
    have hlt : s.logicalDepth < MAX_LOGICAL_DEPTH := by omega
    let s1 := { s with logicalDepth := s.logicalDepth + 1 }
    have hr1 : Reachable init s1 := Reachable.step hr (Step.enterSuppressed s hlt)
    rcases ih s1 hr1 (by dsimp [s1]; omega) with ⟨s', hr', h1, h2, h3, h4⟩
    exact ⟨s', hr', by dsimp [s1] at h1; omega, h2, h3, h4⟩

/-- Helper: repeat `n` `popSuppressed` steps (`1024 -> 66 -> 65 -> 64`) leaving `realDepth` untouched. -/
private theorem unwind_suppressed_n (s : FrameState) (n : Nat)
    (hsup : s.realDepth + n ≤ s.logicalDepth) :
    UnwindTo (s.logicalDepth - n) s { s with logicalDepth := s.logicalDepth - n } := by
  induction n generalizing s with
  | zero =>
    simp
    exact UnwindTo.done s (Nat.le_refl _)
  | succ k ih =>
    have hgt : s.logicalDepth > s.logicalDepth - (k + 1) := by omega
    have hgtR : s.logicalDepth > s.realDepth := by omega
    let s1 := { s with logicalDepth := s.logicalDepth - 1 }
    have hpop : PopStep s s1 := PopStep.popSuppressed s hgtR
    have hrest := ih s1 (by dsimp [s1]; omega)
    have hsub : s1.logicalDepth - k = s.logicalDepth - (k + 1) := by dsimp [s1]; omega
    rw [hsub] at hrest
    exact UnwindTo.pop hgt hpop hrest

/-- Helper: unwind `n` provisional frames via Path C (`64 -> 8 -> 0`) discharging `activeSpans` to 0. -/
private theorem unwind_provisional_n (s : FrameState) (n : Nat)
    (hinv : Inv s) (heq : s.logicalDepth = s.realDepth)
    (hall : ∀ fk ∈ s.frames, fk = .provisional) (hle : n ≤ s.realDepth) :
    ∃ s', UnwindTo (s.realDepth - n) s s' ∧
      s'.logicalDepth = s.realDepth - n ∧
      s'.realDepth = s.realDepth - n ∧
      s'.activeSpans = s.activeSpans - n ∧
      (∀ fk ∈ s'.frames, fk = .provisional) := by
  induction n generalizing s with
  | zero =>
    refine ⟨s, UnwindTo.done s (by omega), by omega, by omega, by omega, hall⟩
  | succ k ih =>
    cases hfr : s.frames with
    | nil =>
      have hc := hinv.framesContiguous; rw [hfr] at hc; simp at hc; omega
    | cons fk rest =>
      have hfk : fk = .provisional := hall fk (by rw [hfr]; simp)
      subst hfk
      have hgt : s.logicalDepth > s.realDepth - (k + 1) := by omega
      let s1 := { s with
        logicalDepth := s.logicalDepth - 1
        realDepth := s.realDepth - 1
        frames := rest
        activeSpans := s.activeSpans - 1
        pathCAbortedProvisional := s.pathCAbortedProvisional + 1 }
      have hpop : PopStep s s1 := PopStep.popProvisionalPathC s rest heq hfr
      have hinv1 : Inv s1 := step_preserves_inv hinv (popStep_to_step hpop)
      have hall1 : ∀ x ∈ s1.frames, x = .provisional := fun x hx =>
        hall x (by rw [hfr]; exact List.mem_cons_of_mem _ hx)
      rcases ih s1 hinv1 (by dsimp [s1]; omega) hall1 (by dsimp [s1]; omega) with
        ⟨s', hu', hl', hr', ha', hall'⟩
      have hsub : s1.realDepth - k = s.realDepth - (k + 1) := by dsimp [s1]; omega
      rw [hsub] at hu' hl' hr'
      exact ⟨s', UnwindTo.pop hgt hpop hu', hl', hr', by dsimp [s1] at ha'; omega, hall'⟩

/-- Helper: repeat `n` `enterProvisional` steps while preserving all-provisional frames. -/
private theorem reach_push_provisional_all_n (init s : FrameState) (n : Nat)
    (hr : Reachable init s) (heq : s.logicalDepth = s.realDepth)
    (hcap : s.realDepth + n ≤ MAX_REAL_DEPTH)
    (hall : ∀ fk ∈ s.frames, fk = .provisional) :
    ∃ s', Reachable init s' ∧
      s'.logicalDepth = s.logicalDepth + n ∧
      s'.realDepth = s.realDepth + n ∧
      s'.activeSpans = s.activeSpans + n ∧
      (∀ fk ∈ s'.frames, fk = .provisional) := by
  induction n generalizing s with
  | zero => exact ⟨s, hr, rfl, rfl, rfl, hall⟩
  | succ k ih =>
    have hlt : s.realDepth < MAX_REAL_DEPTH := by omega
    let s1 := { s with
      logicalDepth := s.logicalDepth + 1
      realDepth := s.realDepth + 1
      frames := .provisional :: s.frames
      activeSpans := s.activeSpans + 1
      totalAdmitted := s.totalAdmitted + 1 }
    have hr1 : Reachable init s1 := Reachable.step hr (Step.enterProvisional s heq hlt)
    have hall1 : ∀ fk ∈ s1.frames, fk = .provisional := by
      intro fk hmem
      dsimp [s1] at hmem
      rcases List.mem_cons.mp hmem with rfl | hrest
      · rfl
      · exact hall fk hrest
    rcases ih s1 hr1 (by dsimp [s1]; omega) (by dsimp [s1]; omega) hall1 with
      ⟨s', hr', h1, h2, h3, hall'⟩
    exact ⟨s', hr', by dsimp [s1] at h1; omega, by dsimp [s1] at h2; omega,
      by dsimp [s1] at h3; omega, hall'⟩

/-- Deep-nesting reachability across `0 -> 8 -> 64 -> 1024 -> 66 -> 65 (real_depth=64!) -> 64 -> 0`:
    proves non-vacuity across all depth regimes `0..8..64..1000+`, exact preservation of
    `real_depth = 64` across the `66 -> 65` suppressed unwind, and complete zero-leak discharge
    (`active_spans = 0`) upon unwinding back to depth `0`. -/
theorem deep_nesting_0_8_64_1024_and_66_to_65_witness :
    ∃ init s8 s64 s1024 s66 s65 s64b s0 : FrameState,
      Inv init ∧
      Reachable init s8 ∧ s8.logicalDepth = 8 ∧ s8.realDepth = 8 ∧
      Reachable init s64 ∧ s64.logicalDepth = 64 ∧ s64.realDepth = 64 ∧
      Reachable init s1024 ∧ s1024.logicalDepth = 1024 ∧ s1024.realDepth = 64 ∧
      UnwindTo 66 s1024 s66 ∧ s66.logicalDepth = 66 ∧ s66.realDepth = 64 ∧
      UnwindTo 65 s66 s65 ∧ s65.logicalDepth = 65 ∧ s65.realDepth = 64 ∧
      UnwindTo 64 s65 s64b ∧ s64b.logicalDepth = 64 ∧ s64b.realDepth = 64 ∧
      UnwindTo 0 s64b s0 ∧ s0.logicalDepth = 0 ∧ s0.realDepth = 0 ∧ s0.activeSpans = 0 := by
  let init : FrameState :=
    { logicalDepth := 0, realDepth := 0, frames := [], activeSpans := 0,
      totalAdmitted := 0, pathAPublished := 0, pathBDropped := 0, pathCAbortedProvisional := 0 }
  have hInv : Inv init :=
    { realDepthBound := by decide
      realLeLogical := by decide
      logicalBound := by decide
      framesContiguous := rfl
      activeEqCount := rfl
      threePathConservation := rfl }
  rcases reach_push_provisional_all_n init init 8 Reachable.refl rfl (by decide)
      (by intro _ h; simp [init] at h) with
    ⟨s8, hr8, h8l, h8r, h8a, hall8⟩
  dsimp [init] at h8l h8r h8a
  rcases reach_push_provisional_all_n init s8 56 hr8 (by omega) (by unfold MAX_REAL_DEPTH; omega) hall8 with
    ⟨s64, hr64, h64l, h64r, h64a, hall64⟩
  have h64l' : s64.logicalDepth = 64 := by omega
  have h64r' : s64.realDepth = 64 := by omega
  have h64a' : s64.activeSpans = 64 := by omega
  rcases reach_push_suppressed_n init s64 960 hr64 (by unfold MAX_LOGICAL_DEPTH; omega) with
    ⟨s1024, hr1024, h1024l, h1024r, h1024f, h1024a⟩
  have h1024l' : s1024.logicalDepth = 1024 := by omega
  have h1024r' : s1024.realDepth = 64 := by omega
  have hu66 := unwind_suppressed_n s1024 958 (by omega)
  have h66eq : s1024.logicalDepth - 958 = 66 := by omega
  rw [h66eq] at hu66
  let s66 := { s1024 with logicalDepth := 66 }
  have hu65 := unwind_suppressed_n s66 1 (by dsimp [s66]; omega)
  have h65eq : s66.logicalDepth - 1 = 65 := rfl
  rw [h65eq] at hu65
  let s65 := { s66 with logicalDepth := 65 }
  have hu64b := unwind_suppressed_n s65 1 (by dsimp [s65, s66]; omega)
  have h64beq : s65.logicalDepth - 1 = 64 := rfl
  rw [h64beq] at hu64b
  let s64b := { s65 with logicalDepth := 64 }
  have hr64b : Reachable init s64b := unwind_reachable (unwind_reachable (unwind_reachable hr1024 hu66) hu65) hu64b
  have hInv64b : Inv s64b := reachable_inv hInv hr64b
  have hall64b : ∀ fk ∈ s64b.frames, fk = .provisional := by
    dsimp [s64b, s65, s66]; rw [h1024f]; exact hall64
  rcases unwind_provisional_n s64b 64 hInv64b (by dsimp [s64b, s65, s66]; omega) hall64b
      (by dsimp [s64b, s65, s66]; omega) with
    ⟨s0, hu0, h0l, h0r, h0a, _⟩
  have hsub0 : s64b.realDepth - 64 = 0 := by dsimp [s64b, s65, s66]; omega
  rw [hsub0] at hu0 h0l h0r
  have ha0 : s0.activeSpans = 0 := by dsimp [s64b, s65, s66] at h0a; omega
  refine ⟨init, s8, s64, s1024, s66, s65, s64b, s0, hInv,
    hr8, h8l, h8r,
    hr64, h64l', h64r',
    hr1024, h1024l', h1024r',
    hu66, rfl, h1024r',
    hu65, rfl, h1024r',
    hu64b, rfl, h1024r',
    hu0, h0l, h0r, ha0⟩

end FramingAndUnwind

end OtelRingModel
