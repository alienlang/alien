/- Split Chase-Lev lock-free work-stealing deque formal safety verification (Proof #18):
   atomic-step sequentially consistent (SC) transition model of the bounded 256-slot
   power-of-2 ring buffer in `sched_tc`, 3-index split ownership (`CL_TOP <= CL_SPLIT <= CL_BOT`)
   with immediate publish on idle peers/preemption/delivery and reclaim-at-most-1 when peers are
   idle, locked overflow FIFO fallback for unbounded bursts, and the Dekker idle-sleeper wakeup
   protocol. Hardware memory barriers on x86-64 (`lock xchg`, TSO) and AArch64 (`stlr`/`ldar`/
   `dmb ish`/`ldaxr`/`stlxr`) are assumed to provide SC step ordering as in the other ACR proofs
   and are verified separately via `objdump` disassembly audit.
   Dependency-free Lean 4 (core Init only, no imports, no Lake, no Mathlib). 0 sorry, 0 axiom,
   0 admit, 0 native_decide, 0 partial, 0 unsafe.

   Sources modeled:
   - `src/xa_acr_compile.aln`: `xa-acr-cl-len-set-form`, `xa-acr-cl-owner-depth-form`,
     `xa-acr-cl-owner-empty-form`, `xa-acr-cl-push-ex-form`, `xa-acr-cl-pop-bottom-form`,
     `xa-acr-cl-pop-top-form`, `xa-acr-cl-drain-ovf-unlock-form`, `xa-acr-cl-steal-victim-form`.
   - `src/xa_acr_runtime_core.aln`: `rt_acr_wake_sleeping_peer`, `rt_acr_wake_sleeping_peer_io`,
     `rt_acr_peer_runnext_locked` (`CL_TOP < CL_SPLIT` scan), `rt_acr_runq_dec_locked`,
     `rt_acr_try_steal`.
   - `src/xa_acr_runtime_sched.aln`: `rt_acr_deliver_msg` (both the napper-gated local fast
     Chase-Lev path and locked delivery), `rt_acr_worker_entry` (split two-RMW napper-to-sleep
     protocol, departing-prober rescue scan, and `ran == 0` consumed-wake pass-on),
     `rt_acr_park_wait_io`.

   What is proved:
   1. `SchedTcLayout`: exact 64-byte aligned offsets for `CL_TOP`, `CL_STOLEN`, `CL_SPLIT`,
      `CL_BOT`, `CL_CTOP`, `CL_SKIP_EP`, and `CL_BUF[0..255]` inside `sched_tc` (131,072 B),
      strictly above old-gen magazines (`127936`) with zero overlap (`layout_in_bounds`,
      `layout_cacheline_aligned`, `layout_distinct_cachelines`, `buf_slot_in_bounds`,
      `buf_slot_distinct`).
   2. `SplitChaseLev`: atomic-step SC state machine (`CAP = 256`) with stalled thief
      snapshots `(tSnap, sSnap)` (modeling arbitrary scheduler delay between reading
      `CL_TOP`/`CL_SPLIT` and executing `cas(CL_TOP, t, t+1)`), unique monotonic actor tokens
      (handling index reuse across `push`/`pop`/`push` and ring-buffer wraparound), locked
      overflow FIFO fallback, and a shadow sequential deque `absQ`. One inductive invariant
      (`CLInv`) preserved by all 16 transitions (`step_preserves_inv`, `reachable_inv`):
      - Zero duplicate pops or steals across deque and overflow (`reachable_no_dup`),
      - Zero lost elements (`reachable_total_conserved`),
      - Bounded capacity and zero slot overwrite (`reachable_cap_bound`, `reachable_live_inj`),
      - Exact sequential deque linearizability (`reachable_linearizable`),
      - Owner fast-empty `cachedTop` soundness (`cachedTop_empty_sound`),
      - Winning thief CAS always claims an in-bounds live element (`thief_win_valid`).
   3. `SplitDekkerWake`: two genuine inductive transition-system proofs covering both Chase-Lev
      publication wakeup protocols:
      (a) Unconditional publish-on-idle-sleeper paths (spawn local, locked delivery, drain-ovf,
          `YIELD_PREEMPT` via `rt_acr_wake_sleeping_peer`): `DekStep` / `DekReach` / `DekInv`
          (`dek_step_preserves_inv`, `dek_reachable_inv`, `dekker_no_lost_wakeup`,
          `dekker_both_outcomes_reachable`, plus negative control `dekker_no_fence_loses_wakeup`).
      (b) Napper-gated local fast Chase-Lev publication (`rt_acr_deliver_msg` local path and
          `rt_acr_wake_sleeping_peer_io`) paired with split two-RMW napper-to-sleep entry,
          departing-prober rescue (`napperLeaveToRun`), and `ran == 0` consumed-wake pass-on
          (`idleDispatchPassOn`), all scanning `CL_TOP < CL_SPLIT` in `rt_acr_peer_runnext_locked`:
          `NapperDekStep` / `NapperDekReach` / `NapperDekInv` (`napper_dek_step_preserves_inv`,
          `napper_dek_reachable_inv`, `napper_dekker_no_lost_wakeup`,
          `napper_dekker_zero_nappers_must_signal`, `napper_dekker_published_work_covered`,
          `napper_dekker_all_paths_reachable`, plus mutated negative controls
          `mut_napper_leave_without_cl_scan_strands_sleeper` and
          `mut_idle_passon_without_cl_scan_strands_sleeper`, and `decide`-verified concrete
          non-vacuity witnesses `wit_napper_dekker_*` / `wit_mut_napper_no_cl_scan_decide`).
   4. Mutated-transition negative controls starting from `Reachable` states proving non-vacuity:
      - `MutBatchCas2Step`: multi-element thief `cas(top, t, t+2)` breaks `listNodup`
        (`mut_batch_cas2_breaks_nodup`),
      - `MutNoFenceReclaimStep`: omitting the reclaim fence/CAS lets a concurrent thief win
        the same slot and breaks `listNodup` (`mut_no_fence_breaks_nodup`),
      - `MutDropOnFullStep`: dropping a push at reachable `bot - top = 256` without overflow
        fallback breaks conservation (`mut_no_overflow_breaks_conservation`, `mut_drop_full_reachable`).
-/

namespace ChaseLevDequeSafety

-- ============================================================================
-- Section 1: Sched TC Memory Layout Safety (src/xa_acr_compile.aln)
-- ============================================================================

def clCap : Nat := 256
def clMask : Nat := 255
def schedTcSize : Nat := 131072
def oldMagEnd : Nat := 127936

def offClTop : Nat := 127936
def offClStolen : Nat := 127944
def offClSplit : Nat := 128000
def offClBot : Nat := 128064
def offClCtop : Nat := 128072
def offClSkipEp : Nat := 128080
def offClBuf : Nat := 128128
def offClBufEnd : Nat := offClBuf + clCap * 8

theorem clCap_pos : 0 < clCap := by decide

theorem clMask_eq : clMask = clCap - 1 := by decide

theorem layout_cacheline_aligned :
    offClTop % 64 = 0 ∧ offClSplit % 64 = 0 ∧ offClBot % 64 = 0 ∧ offClBuf % 64 = 0 := by
  decide

theorem layout_distinct_cachelines :
    offClTop / 64 < offClSplit / 64 ∧
    offClSplit / 64 < offClBot / 64 ∧
    offClBot / 64 < offClBuf / 64 := by
  decide

theorem layout_in_bounds :
    oldMagEnd ≤ offClTop ∧ offClStolen + 8 ≤ offClSplit ∧
    offClSplit + 8 ≤ offClBot ∧ offClSkipEp + 8 ≤ offClBuf ∧
    offClBufEnd ≤ schedTcSize := by
  decide

theorem buf_slot_in_bounds (idx : Nat) :
    offClBuf + (idx % clCap) * 8 + 8 ≤ offClBufEnd := by
  have h : idx % clCap < clCap := Nat.mod_lt idx clCap_pos
  unfold offClBufEnd
  omega

theorem buf_slot_distinct {i j : Nat} (hi : i < j) (hcap : j - i < clCap) :
    i % clCap ≠ j % clCap := by
  intro heq
  have h1 : i = clCap * (i / clCap) + i % clCap := (Nat.div_add_mod i clCap).symm
  have h2 : j = clCap * (j / clCap) + j % clCap := (Nat.div_add_mod j clCap).symm
  rcases Nat.lt_or_ge (i / clCap) (j / clCap) with hdiv | hge
  · have hstep : clCap * (i / clCap + 1) ≤ clCap * (j / clCap) :=
      Nat.mul_le_mul_left clCap hdiv
    have hmul : clCap * (i / clCap + 1) = clCap * (i / clCap) + clCap :=
      Nat.mul_succ clCap (i / clCap)
    omega
  · have hstep : clCap * (j / clCap) ≤ clCap * (i / clCap) :=
      Nat.mul_le_mul_left clCap hge
    omega

-- ============================================================================
-- Section 2: Ring-Buffer Slice, No-Duplicates & List Lemmas
-- ============================================================================

def bufWrite (f : Nat → Nat) (slot v : Nat) : Nat → Nat :=
  fun k => if k = slot then v else f k

theorem bufWrite_eq (f : Nat → Nat) (slot v : Nat) :
    bufWrite f slot v slot = v := by
  simp [bufWrite]

theorem bufWrite_ne (f : Nat → Nat) (slot v k : Nat) (h : k ≠ slot) :
    bufWrite f slot v k = f k := by
  simp [bufWrite, h]

def listNodup : List Nat → Prop
  | [] => True
  | x :: xs => x ∉ xs ∧ listNodup xs

theorem listNodup_cons {x : Nat} {xs : List Nat} (hnot : x ∉ xs) (hnd : listNodup xs) :
    listNodup (x :: xs) :=
  ⟨hnot, hnd⟩

theorem listNodup_append_singleton {xs : List Nat} {x : Nat}
    (hnd : listNodup xs) (hnot : x ∉ xs) : listNodup (xs ++ [x]) := by
  induction xs with
  | nil =>
    constructor
    · intro hm; cases hm
    · trivial
  | cons hd tl ih =>
    have hhd_not : hd ∉ tl := hnd.1
    have htl_nd : listNodup tl := hnd.2
    have hne : hd ≠ x := fun heq => hnot (heq ▸ List.Mem.head _)
    have hx_not_tl : x ∉ tl := fun hm => hnot (List.Mem.tail _ hm)
    refine ⟨?_, ih htl_nd hx_not_tl⟩
    intro hm
    rcases List.mem_append.mp hm with h1 | h2
    · exact hhd_not h1
    · rcases List.mem_cons.mp h2 with heq | hnil
      · exact hne heq
      · cases hnil

/-- Materialize live ring-buffer slice `[lo .. lo + len)` in FIFO order (`top` to `bot - 1`). -/
def ringSlice (buf : Nat → Nat) (lo : Nat) : Nat → List Nat
  | 0 => []
  | k + 1 => buf (lo % clCap) :: ringSlice buf (lo + 1) k

theorem ringSlice_length (buf : Nat → Nat) (lo len : Nat) :
    (ringSlice buf lo len).length = len := by
  induction len generalizing lo with
  | zero => rfl
  | succ k ih => simp [ringSlice, ih]

theorem ringSlice_congr {f g : Nat → Nat} {lo len : Nat}
    (heq : ∀ i, lo ≤ i → i < lo + len → f (i % clCap) = g (i % clCap)) :
    ringSlice f lo len = ringSlice g lo len := by
  induction len generalizing lo with
  | zero => rfl
  | succ k ih =>
    simp only [ringSlice]
    have h0 : f (lo % clCap) = g (lo % clCap) := heq lo (Nat.le_refl lo) (by omega)
    rw [h0]
    congr 1
    apply ih
    intro i h1 h2
    exact heq i (by omega) (by omega)

theorem ringSlice_append_one (buf : Nat → Nat) (lo len : Nat) :
    ringSlice buf lo (len + 1) = ringSlice buf lo len ++ [buf ((lo + len) % clCap)] := by
  induction len generalizing lo with
  | zero => simp [ringSlice]
  | succ k ih =>
    simp only [ringSlice, List.cons_append]
    congr 1
    have h := ih (lo + 1)
    have hidx : lo + 1 + k = lo + (k + 1) := by omega
    rw [hidx] at h
    exact h

theorem ringSlice_cons_head (buf : Nat → Nat) (lo len : Nat) (hpos : 0 < len) :
    ringSlice buf lo len = buf (lo % clCap) :: ringSlice buf (lo + 1) (len - 1) := by
  cases len with
  | zero => omega
  | succ k => simp [ringSlice]

theorem ringSlice_snoc_tail (buf : Nat → Nat) (lo len : Nat) (hpos : 0 < len) :
    ringSlice buf lo len = ringSlice buf lo (len - 1) ++ [buf ((lo + (len - 1)) % clCap)] := by
  cases len with
  | zero => omega
  | succ k =>
    simpa using ringSlice_append_one buf lo k

-- ============================================================================
-- Section 3: Atomic-Step SC Split Chase-Lev State Machine & Overflow FIFO
-- ============================================================================

structure ThiefSnap where
  tSnap : Nat
  sSnap : Nat
  deriving DecidableEq

structure CLState where
  top : Nat
  split : Nat
  bot : Nat
  cachedTop : Nat
  buf : Nat → Nat
  nextId : Nat
  popped : List Nat
  ovf : List Nat
  absQ : List Nat

structure SysState where
  cl : CLState
  thieves : List ThiefSnap

def initSys : SysState :=
  { cl := {
      top := 0
      split := 0
      bot := 0
      cachedTop := 0
      buf := fun _ => 0
      nextId := 0
      popped := []
      ovf := []
      absQ := []
    }
    thieves := [] }

/-- Master inductive invariant of the 3-index Split Chase-Lev deque + overflow FIFO +
    stalled in-flight thief snapshots + shadow sequential deque `absQ` (SC atomic-step model). -/
structure CLInv (sys : SysState) : Prop where
  ct_le_top : sys.cl.cachedTop ≤ sys.cl.top
  top_le_split : sys.cl.top ≤ sys.cl.split
  split_le_bot : sys.cl.split ≤ sys.cl.bot
  cap_bound : sys.cl.bot - sys.cl.top ≤ clCap
  absQ_eq : sys.cl.absQ = ringSlice sys.cl.buf sys.cl.top (sys.cl.bot - sys.cl.top)
  live_lt : ∀ i, sys.cl.top ≤ i → i < sys.cl.bot → sys.cl.buf (i % clCap) < sys.cl.nextId
  live_inj : ∀ i j, sys.cl.top ≤ i → i < j → j < sys.cl.bot →
    sys.cl.buf (i % clCap) ≠ sys.cl.buf (j % clCap)
  ovf_lt : ∀ x, x ∈ sys.cl.ovf → x < sys.cl.nextId
  ovf_nodup : listNodup sys.cl.ovf
  live_disj_ovf : ∀ i, sys.cl.top ≤ i → i < sys.cl.bot → sys.cl.buf (i % clCap) ∉ sys.cl.ovf
  pop_lt : ∀ x, x ∈ sys.cl.popped → x < sys.cl.nextId
  pop_nodup : listNodup sys.cl.popped
  pop_disj_live : ∀ i, sys.cl.top ≤ i → i < sys.cl.bot → sys.cl.buf (i % clCap) ∉ sys.cl.popped
  pop_disj_ovf : ∀ x, x ∈ sys.cl.ovf → x ∉ sys.cl.popped
  total_conserved : sys.cl.popped.length + (sys.cl.bot - sys.cl.top) + sys.cl.ovf.length = sys.cl.nextId
  thief_bound : ∀ th, th ∈ sys.thieves →
    th.tSnap ≤ sys.cl.top ∧ (th.tSnap = sys.cl.top → th.tSnap < sys.cl.split)

theorem initSys_inv : CLInv initSys := by
  refine ⟨Nat.le_refl 0, Nat.le_refl 0, Nat.le_refl 0, by decide, rfl, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, rfl, ?_⟩
  · intro i _ hlt; simp [initSys] at hlt
  · intro i j _ _ hlt; simp [initSys] at hlt
  · intro x hm; cases hm
  · trivial
  · intro i _ hlt; simp [initSys] at hlt
  · intro x hm; cases hm
  · trivial
  · intro i _ hlt; simp [initSys] at hlt
  · intro x hm; cases hm
  · intro th hm; cases hm

/-- All 16 atomic SC transitions of the Split Chase-Lev work-stealing deque, locked overflow FIFO,
    and concurrent stalled thieves (matching `src/xa_acr_compile.aln`). Immediate publish
    (`newSplit = bot + 1` / `newSplit = bot`) and reclaim-at-most-1 (`newSplit = split - 1`) are
    direct instances of `ownerPush`, `drainOverflowToCL`, `ownerPublishSplit`, and `ownerReclaimCase1`. -/
inductive CLStep : SysState → SysState → Prop where
  /-- Owner refreshes `cachedTop := load-acq(CL_TOP)`. -/
  | refreshCachedTop (sys : SysState) :
      CLStep sys { sys with cl := { sys.cl with cachedTop := sys.cl.top } }

  /-- Owner pushes fresh actor token `nextId` into `CL_BUF[bot % 256]` and increments `CL_BOT`
      (`bot - top < 256`). Publishes `CL_SPLIT = newSplit` (either `bot + 1` immediately on
      delivery/steal/idle-peer, `bot - 7` when private >= 16, or unchanged when busy). -/
  | ownerPush (sys : SysState) (newSplit : Nat)
      (hroom : sys.cl.bot - sys.cl.top < clCap)
      (hsp_lo : sys.cl.split ≤ newSplit)
      (hsp_hi : newSplit ≤ sys.cl.bot + 1) :
      CLStep sys
        { sys with
          cl := { sys.cl with
            split := newSplit
            bot := sys.cl.bot + 1
            buf := bufWrite sys.cl.buf (sys.cl.bot % clCap) sys.cl.nextId
            nextId := sys.cl.nextId + 1
            absQ := sys.cl.absQ ++ [sys.cl.nextId] } }

  /-- Owner spills fresh actor token `nextId` to locked overflow FIFO `w+8` when full (`bot - top = 256`). -/
  | ownerPushOverflow (sys : SysState)
      (hfull : sys.cl.bot - sys.cl.top = clCap) :
      CLStep sys
        { sys with
          cl := { sys.cl with
            nextId := sys.cl.nextId + 1
            ovf := sys.cl.ovf ++ [sys.cl.nextId] } }

  /-- Remote producer pushes fresh actor token `nextId` to locked overflow FIFO `w+8`. -/
  | remotePushOverflow (sys : SysState) :
      CLStep sys
        { sys with
          cl := { sys.cl with
            nextId := sys.cl.nextId + 1
            ovf := sys.cl.ovf ++ [sys.cl.nextId] } }

  /-- Owner or thief pops head actor `v` directly from locked overflow FIFO `w+8`. -/
  | popOverflow (sys : SysState) (v : Nat) (rest : List Nat)
      (hovf : sys.cl.ovf = v :: rest) :
      CLStep sys
        { sys with
          cl := { sys.cl with
            ovf := rest
            popped := v :: sys.cl.popped } }

  /-- Owner drains head actor `v` of locked overflow FIFO `w+8` into its own Split Chase-Lev deque
      (`xa-acr-cl-drain-ovf-unlock-form`, publishing `newSplit = bot + 1`). -/
  | drainOverflowToCL (sys : SysState) (v : Nat) (rest : List Nat) (newSplit : Nat)
      (hovf : sys.cl.ovf = v :: rest)
      (hroom : sys.cl.bot - sys.cl.top < clCap)
      (hsp_lo : sys.cl.split ≤ newSplit)
      (hsp_hi : newSplit ≤ sys.cl.bot + 1) :
      CLStep sys
        { sys with
          cl := { sys.cl with
            split := newSplit
            bot := sys.cl.bot + 1
            buf := bufWrite sys.cl.buf (sys.cl.bot % clCap) v
            ovf := rest
            absQ := sys.cl.absQ ++ [v] } }

  /-- Owner publishes private slots to thieves via `store-rel(CL_SPLIT, newSplit)` (`YIELD_PREEMPT` / idle peer). -/
  | ownerPublishSplit (sys : SysState) (newSplit : Nat)
      (hlo : sys.cl.split ≤ newSplit)
      (hhi : newSplit ≤ sys.cl.bot) :
      CLStep sys { sys with cl := { sys.cl with split := newSplit } }

  /-- Owner private fast-path pop (`CL_BOT > CL_SPLIT`): zero fence, zero lock, zero CAS. -/
  | ownerPopPrivate (sys : SysState)
      (hpriv : sys.cl.split < sys.cl.bot) :
      CLStep sys
        { sys with
          cl := { sys.cl with
            bot := sys.cl.bot - 1
            popped := sys.cl.buf ((sys.cl.bot - 1) % clCap) :: sys.cl.popped
            absQ := sys.cl.absQ.dropLast } }

  /-- Owner split reclaim Case 1 (`bot = split`, lowers `CL_SPLIT` to `newSplit`, fence,
      observes `top < newSplit`): reclaims `[newSplit .. split - 1]` (1 item when idle peers exist,
      up to 8 when all workers are busy) and pops `split - 1` with zero CAS. -/
  | ownerReclaimCase1 (sys : SysState) (newSplit : Nat)
      (hpriv_empty : sys.cl.bot = sys.cl.split)
      (hns_lt : newSplit < sys.cl.split)
      (ht_lt : sys.cl.top < newSplit) :
      CLStep sys
        { sys with
          cl := { sys.cl with
            split := newSplit
            bot := sys.cl.split - 1
            cachedTop := sys.cl.top
            popped := sys.cl.buf ((sys.cl.split - 1) % clCap) :: sys.cl.popped
            absQ := sys.cl.absQ.dropLast } }

  /-- Owner split reclaim Case 2 (`bot = split`, `newSplit <= top < split - 1`): leaves `top` public
      by setting `CL_SPLIT := top + 1`, reclaims `[top + 1 .. split - 1]` and pops `split - 1` with zero CAS. -/
  | ownerReclaimCase2 (sys : SysState) (newSplit : Nat)
      (hpriv_empty : sys.cl.bot = sys.cl.split)
      (hns_le : newSplit ≤ sys.cl.top)
      (ht_lt : sys.cl.top + 1 < sys.cl.split) :
      CLStep sys
        { sys with
          cl := { sys.cl with
            split := sys.cl.top + 1
            bot := sys.cl.split - 1
            cachedTop := sys.cl.top
            popped := sys.cl.buf ((sys.cl.split - 1) % clCap) :: sys.cl.popped
            absQ := sys.cl.absQ.dropLast } }

  /-- Owner split reclaim Case 3 (`bot = split`, `top = split - 1` last-element race): wins
      `cas(CL_TOP, top, top + 1)` and resets `split = bot = cachedTop = top + 1`. -/
  | ownerReclaimCase3Win (sys : SysState)
      (hpriv_empty : sys.cl.bot = sys.cl.split)
      (hlast : sys.cl.top + 1 = sys.cl.split) :
      CLStep sys
        { sys with
          cl := { sys.cl with
            top := sys.cl.top + 1
            split := sys.cl.top + 1
            bot := sys.cl.top + 1
            cachedTop := sys.cl.top + 1
            popped := sys.cl.buf (sys.cl.top % clCap) :: sys.cl.popped
            absQ := sys.cl.absQ.dropLast } }

  /-- Owner split reclaim Case 4 (`bot = split = top`): observes empty and refreshes `cachedTop`. -/
  | ownerReclaimEmpty (sys : SysState)
      (hempty : sys.cl.top = sys.cl.split)
      (hpriv_empty : sys.cl.bot = sys.cl.split) :
      CLStep sys { sys with cl := { sys.cl with cachedTop := sys.cl.top } }

  /-- Owner FIFO pop from top (`xa-acr-cl-pop-top-form`): single-element `cas(CL_TOP, top, top + 1)`. -/
  | ownerPopTop (sys : SysState)
      (hpub : sys.cl.top < sys.cl.split) :
      CLStep sys
        { sys with
          cl := { sys.cl with
            top := sys.cl.top + 1
            cachedTop := sys.cl.top + 1
            popped := sys.cl.buf (sys.cl.top % clCap) :: sys.cl.popped
            absQ := sys.cl.absQ.tail } }

  /-- Concurrent thief takes atomic SC snapshot `(CL_TOP, CL_SPLIT)` with `top < split`
      and may stall arbitrarily before executing `cas(CL_TOP, t, t + 1)`. -/
  | thiefSnapshot (sys : SysState)
      (hpub : sys.cl.top < sys.cl.split) :
      CLStep sys { sys with thieves := ⟨sys.cl.top, sys.cl.split⟩ :: sys.thieves }

  /-- Stalled thief succeeds `cas(CL_TOP, th.tSnap, th.tSnap + 1)` (`th.tSnap = sys.cl.top`). -/
  | thiefStealWin (sys : SysState) (pre post : List ThiefSnap) (th : ThiefSnap)
      (hmem : sys.thieves = pre ++ th :: post)
      (hcas : th.tSnap = sys.cl.top) :
      CLStep sys
        { cl := { sys.cl with
            top := sys.cl.top + 1
            popped := sys.cl.buf (th.tSnap % clCap) :: sys.cl.popped
            absQ := sys.cl.absQ.tail }
          thieves := pre ++ post }

  /-- Stalled thief fails `cas(CL_TOP, th.tSnap, th.tSnap + 1)` (`th.tSnap != sys.cl.top`) and aborts cleanly. -/
  | thiefStealAbort (sys : SysState) (pre post : List ThiefSnap) (th : ThiefSnap)
      (hmem : sys.thieves = pre ++ th :: post)
      (hne : th.tSnap ≠ sys.cl.top) :
      CLStep sys { sys with thieves := pre ++ post }

inductive Reachable : SysState → Prop where
  | init : Reachable initSys
  | step {s s' : SysState} : Reachable s → CLStep s s' → Reachable s'

-- Helper lemmas for inductive preservation
private theorem dropLast_append_singleton (xs : List Nat) (x : Nat) :
    (xs ++ [x]).dropLast = xs := by
  induction xs with
  | nil => rfl
  | cons hd tl ih =>
    cases tl with
    | nil => rfl
    | cons hd2 tl2 =>
      simp [List.dropLast]

private theorem mem_of_mem_remove {α : Type} {x y : α} {pre post : List α}
    (h : x ∈ pre ++ post) : x ∈ pre ++ y :: post := by
  induction pre with
  | nil => exact List.Mem.tail _ h
  | cons hd tl ih =>
    cases h with
    | head => exact List.Mem.head _
    | tail _ htl => exact List.Mem.tail _ (ih htl)

private theorem mem_split_mid {α : Type} {x : α} {pre post : List α} :
    x ∈ pre ++ x :: post := by
  induction pre with
  | nil => exact List.Mem.head _
  | cons _ _ ih => exact List.Mem.tail _ ih

private theorem ringSlice_push_eq (buf : Nat → Nat) (top bot v : Nat)
    (hle : top ≤ bot) (hroom : bot - top < clCap) :
    ringSlice (bufWrite buf (bot % clCap) v) top (bot + 1 - top) =
      ringSlice buf top (bot - top) ++ [v] := by
  have hlen : bot + 1 - top = (bot - top) + 1 := by omega
  rw [hlen, ringSlice_append_one]
  have hlast : top + (bot - top) = bot := by omega
  rw [hlast, bufWrite_eq]
  congr 1
  apply ringSlice_congr
  intro i h1 h2
  have hlt : i < bot := by omega
  have hdiff : bot - i < clCap := by omega
  exact bufWrite_ne buf (bot % clCap) v (i % clCap) (buf_slot_distinct hlt hdiff)

private theorem ringSlice_pop_bot_eq (buf : Nat → Nat) (top bot : Nat) (hlt : top < bot) :
    (ringSlice buf top (bot - top)).dropLast = ringSlice buf top (bot - 1 - top) := by
  have hpos : 0 < bot - top := by omega
  rw [ringSlice_snoc_tail buf top (bot - top) hpos, dropLast_append_singleton]
  have hsub : bot - top - 1 = bot - 1 - top := by omega
  rw [hsub]

private theorem ringSlice_pop_top_eq (buf : Nat → Nat) (top bot : Nat) (hlt : top < bot) :
    (ringSlice buf top (bot - top)).tail = ringSlice buf (top + 1) (bot - (top + 1)) := by
  have hpos : 0 < bot - top := by omega
  rw [ringSlice_cons_head buf top (bot - top) hpos]
  simp only [List.tail_cons]
  have hsub : bot - top - 1 = bot - (top + 1) := by omega
  rw [hsub]

theorem step_preserves_inv {s s' : SysState} (hinv : CLInv s) (hstep : CLStep s s') :
    CLInv s' := by
  cases hstep with
  | refreshCachedTop =>
    exact ⟨Nat.le_refl _, hinv.top_le_split, hinv.split_le_bot, hinv.cap_bound, hinv.absQ_eq,
           hinv.live_lt, hinv.live_inj, hinv.ovf_lt, hinv.ovf_nodup, hinv.live_disj_ovf,
           hinv.pop_lt, hinv.pop_nodup, hinv.pop_disj_live, hinv.pop_disj_ovf,
           hinv.total_conserved, hinv.thief_bound⟩
  | ownerPush newSplit hroom hsp_lo hsp_hi =>
    have hle : s.cl.top ≤ s.cl.bot := Nat.le_trans hinv.top_le_split hinv.split_le_bot
    refine ⟨hinv.ct_le_top, Nat.le_trans hinv.top_le_split hsp_lo, hsp_hi, by dsimp only; omega, ?_,
            ?_, ?_, ?_, hinv.ovf_nodup, ?_, ?_, hinv.pop_nodup, ?_, hinv.pop_disj_ovf, ?_, ?_⟩
    · dsimp only
      rw [hinv.absQ_eq, ringSlice_push_eq s.cl.buf s.cl.top s.cl.bot s.cl.nextId hle hroom]
    · intro i hlo hhi
      dsimp only at hlo hhi ⊢
      by_cases heq : i = s.cl.bot
      · subst heq; rw [bufWrite_eq]; exact Nat.lt_succ_self _
      · have hlt : i < s.cl.bot := by omega
        rw [bufWrite_ne _ _ _ _ (buf_slot_distinct hlt (by omega))]
        exact Nat.lt_succ_of_lt (hinv.live_lt i hlo hlt)
    · intro i j hlo hij hhi
      dsimp only at hlo hhi ⊢
      by_cases hj : j = s.cl.bot
      · subst hj
        rw [bufWrite_eq, bufWrite_ne _ _ _ _ (buf_slot_distinct hij (by omega))]
        exact Nat.ne_of_lt (hinv.live_lt i hlo hij)
      · have hjlt : j < s.cl.bot := by omega
        have hilt : i < s.cl.bot := by omega
        rw [bufWrite_ne _ _ _ _ (buf_slot_distinct hilt (by omega)),
            bufWrite_ne _ _ _ _ (buf_slot_distinct hjlt (by omega))]
        exact hinv.live_inj i j hlo hij hjlt
    · intro x hx
      dsimp only at hx ⊢
      exact Nat.lt_succ_of_lt (hinv.ovf_lt x hx)
    · intro i hlo hhi hm
      dsimp only at hlo hhi hm
      by_cases heq : i = s.cl.bot
      · subst heq; rw [bufWrite_eq] at hm; exact Nat.lt_irrefl _ (hinv.ovf_lt _ hm)
      · have hlt : i < s.cl.bot := by omega
        rw [bufWrite_ne _ _ _ _ (buf_slot_distinct hlt (by omega))] at hm
        exact hinv.live_disj_ovf i hlo hlt hm
    · intro x hx
      dsimp only at hx ⊢
      exact Nat.lt_succ_of_lt (hinv.pop_lt x hx)
    · intro i hlo hhi hm
      dsimp only at hlo hhi hm
      by_cases heq : i = s.cl.bot
      · subst heq; rw [bufWrite_eq] at hm; exact Nat.lt_irrefl _ (hinv.pop_lt _ hm)
      · have hlt : i < s.cl.bot := by omega
        rw [bufWrite_ne _ _ _ _ (buf_slot_distinct hlt (by omega))] at hm
        exact hinv.pop_disj_live i hlo hlt hm
    · dsimp only; have hc := hinv.total_conserved; omega
    · intro th hm
      dsimp only at hm ⊢
      have ⟨h1, h2⟩ := hinv.thief_bound th hm
      exact ⟨h1, fun heq => Nat.lt_of_lt_of_le (h2 heq) hsp_lo⟩
  | ownerPushOverflow hfull =>
    have hnot_ovf : s.cl.nextId ∉ s.cl.ovf := fun hm => Nat.lt_irrefl _ (hinv.ovf_lt _ hm)
    have hnot_pop : s.cl.nextId ∉ s.cl.popped := fun hm => Nat.lt_irrefl _ (hinv.pop_lt _ hm)
    refine ⟨hinv.ct_le_top, hinv.top_le_split, hinv.split_le_bot, hinv.cap_bound, hinv.absQ_eq,
            ?_, hinv.live_inj, ?_, listNodup_append_singleton hinv.ovf_nodup hnot_ovf, ?_, ?_,
            hinv.pop_nodup, hinv.pop_disj_live, ?_, ?_, hinv.thief_bound⟩
    · intro i h1 h2; dsimp only at h1 h2 ⊢; exact Nat.lt_succ_of_lt (hinv.live_lt i h1 h2)
    · intro x hx
      dsimp only at hx ⊢
      rcases List.mem_append.mp hx with h1 | h2
      · exact Nat.lt_succ_of_lt (hinv.ovf_lt x h1)
      · rcases List.mem_cons.mp h2 with heq | hnil
        · subst heq; exact Nat.lt_succ_self _
        · cases hnil
    · intro i h1 h2 hm
      dsimp only at h1 h2 hm
      rcases List.mem_append.mp hm with h_old | h_new
      · exact hinv.live_disj_ovf i h1 h2 h_old
      · rcases List.mem_cons.mp h_new with heq | hnil
        · exact Nat.ne_of_lt (hinv.live_lt i h1 h2) heq
        · cases hnil
    · intro x hx; dsimp only at hx ⊢; exact Nat.lt_succ_of_lt (hinv.pop_lt x hx)
    · intro x hx hm
      dsimp only at hx hm
      rcases List.mem_append.mp hx with h_old | h_new
      · exact hinv.pop_disj_ovf x h_old hm
      · rcases List.mem_cons.mp h_new with heq | hnil
        · subst heq; exact hnot_pop hm
        · cases hnil
    · dsimp only; have hc := hinv.total_conserved; simp [List.length_append]; omega
  | remotePushOverflow =>
    have hnot_ovf : s.cl.nextId ∉ s.cl.ovf := fun hm => Nat.lt_irrefl _ (hinv.ovf_lt _ hm)
    have hnot_pop : s.cl.nextId ∉ s.cl.popped := fun hm => Nat.lt_irrefl _ (hinv.pop_lt _ hm)
    refine ⟨hinv.ct_le_top, hinv.top_le_split, hinv.split_le_bot, hinv.cap_bound, hinv.absQ_eq,
            ?_, hinv.live_inj, ?_, listNodup_append_singleton hinv.ovf_nodup hnot_ovf, ?_, ?_,
            hinv.pop_nodup, hinv.pop_disj_live, ?_, ?_, hinv.thief_bound⟩
    · intro i h1 h2; dsimp only at h1 h2 ⊢; exact Nat.lt_succ_of_lt (hinv.live_lt i h1 h2)
    · intro x hx
      dsimp only at hx ⊢
      rcases List.mem_append.mp hx with h1 | h2
      · exact Nat.lt_succ_of_lt (hinv.ovf_lt x h1)
      · rcases List.mem_cons.mp h2 with heq | hnil
        · subst heq; exact Nat.lt_succ_self _
        · cases hnil
    · intro i h1 h2 hm
      dsimp only at h1 h2 hm
      rcases List.mem_append.mp hm with h_old | h_new
      · exact hinv.live_disj_ovf i h1 h2 h_old
      · rcases List.mem_cons.mp h_new with heq | hnil
        · exact Nat.ne_of_lt (hinv.live_lt i h1 h2) heq
        · cases hnil
    · intro x hx; dsimp only at hx ⊢; exact Nat.lt_succ_of_lt (hinv.pop_lt x hx)
    · intro x hx hm
      dsimp only at hx hm
      rcases List.mem_append.mp hx with h_old | h_new
      · exact hinv.pop_disj_ovf x h_old hm
      · rcases List.mem_cons.mp h_new with heq | hnil
        · subst heq; exact hnot_pop hm
        · cases hnil
    · dsimp only; have hc := hinv.total_conserved; simp [List.length_append]; omega
  | popOverflow v rest hovf =>
    have hv_in : v ∈ s.cl.ovf := hovf ▸ List.Mem.head _
    have hnd_ovf := hinv.ovf_nodup
    rw [hovf] at hnd_ovf
    have hv_not_rest : v ∉ rest := hnd_ovf.1
    have hrest_nd : listNodup rest := hnd_ovf.2
    have hv_not_pop : v ∉ s.cl.popped := hinv.pop_disj_ovf v hv_in
    refine ⟨hinv.ct_le_top, hinv.top_le_split, hinv.split_le_bot, hinv.cap_bound, hinv.absQ_eq,
            hinv.live_lt, hinv.live_inj, ?_, hrest_nd, ?_, ?_,
            listNodup_cons hv_not_pop hinv.pop_nodup, ?_, ?_, ?_, hinv.thief_bound⟩
    · intro x hx; exact hinv.ovf_lt x (hovf ▸ List.Mem.tail _ hx)
    · intro i h1 h2 hm; exact hinv.live_disj_ovf i h1 h2 (hovf ▸ List.Mem.tail _ hm)
    · intro x hx
      dsimp only at hx
      rcases List.mem_cons.mp hx with heq | htl
      · rw [heq]; exact hinv.ovf_lt v hv_in
      · exact hinv.pop_lt x htl
    · intro i h1 h2 hm
      dsimp only at h1 h2 hm
      rcases List.mem_cons.mp hm with heq | htl
      · exact hinv.live_disj_ovf i h1 h2 (heq ▸ hv_in)
      · exact hinv.pop_disj_live i h1 h2 htl
    · intro x hx hm
      dsimp only at hx hm
      rcases List.mem_cons.mp hm with heq | htl
      · subst heq; exact hv_not_rest hx
      · exact hinv.pop_disj_ovf x (hovf ▸ List.Mem.tail _ hx) htl
    · dsimp only; have hc := hinv.total_conserved; rw [hovf] at hc; simp at hc ⊢; omega
  | drainOverflowToCL v rest newSplit hovf hroom hsp_lo hsp_hi =>
    have hle : s.cl.top ≤ s.cl.bot := Nat.le_trans hinv.top_le_split hinv.split_le_bot
    have hv_in : v ∈ s.cl.ovf := hovf ▸ List.Mem.head _
    have hnd_ovf := hinv.ovf_nodup
    rw [hovf] at hnd_ovf
    have hv_not_rest : v ∉ rest := hnd_ovf.1
    have hrest_nd : listNodup rest := hnd_ovf.2
    refine ⟨hinv.ct_le_top, Nat.le_trans hinv.top_le_split hsp_lo, hsp_hi, by dsimp only; omega, ?_,
            ?_, ?_, ?_, hrest_nd, ?_, hinv.pop_lt, hinv.pop_nodup, ?_, ?_, ?_, ?_⟩
    · dsimp only
      rw [hinv.absQ_eq, ringSlice_push_eq s.cl.buf s.cl.top s.cl.bot v hle hroom]
    · intro i hlo hhi
      dsimp only at hlo hhi ⊢
      by_cases heq : i = s.cl.bot
      · subst heq; rw [bufWrite_eq]; exact hinv.ovf_lt v hv_in
      · have hlt : i < s.cl.bot := by omega
        rw [bufWrite_ne _ _ _ _ (buf_slot_distinct hlt (by omega))]
        exact hinv.live_lt i hlo hlt
    · intro i j hlo hij hhi
      dsimp only at hlo hhi ⊢
      by_cases hj : j = s.cl.bot
      · subst hj
        rw [bufWrite_eq, bufWrite_ne _ _ _ _ (buf_slot_distinct hij (by omega))]
        intro heq
        exact hinv.live_disj_ovf i hlo hij (heq ▸ hv_in)
      · have hjlt : j < s.cl.bot := by omega
        have hilt : i < s.cl.bot := by omega
        rw [bufWrite_ne _ _ _ _ (buf_slot_distinct hilt (by omega)),
            bufWrite_ne _ _ _ _ (buf_slot_distinct hjlt (by omega))]
        exact hinv.live_inj i j hlo hij hjlt
    · intro x hx; exact hinv.ovf_lt x (hovf ▸ List.Mem.tail _ hx)
    · intro i hlo hhi hm
      dsimp only at hlo hhi hm
      by_cases heq : i = s.cl.bot
      · subst heq; rw [bufWrite_eq] at hm; exact hv_not_rest hm
      · have hlt : i < s.cl.bot := by omega
        rw [bufWrite_ne _ _ _ _ (buf_slot_distinct hlt (by omega))] at hm
        exact hinv.live_disj_ovf i hlo hlt (hovf ▸ List.Mem.tail _ hm)
    · intro i hlo hhi hm
      dsimp only at hlo hhi hm
      by_cases heq : i = s.cl.bot
      · subst heq; rw [bufWrite_eq] at hm; exact hinv.pop_disj_ovf v hv_in hm
      · have hlt : i < s.cl.bot := by omega
        rw [bufWrite_ne _ _ _ _ (buf_slot_distinct hlt (by omega))] at hm
        exact hinv.pop_disj_live i hlo hlt hm
    · intro x hx; exact hinv.pop_disj_ovf x (hovf ▸ List.Mem.tail _ hx)
    · dsimp only; have hc := hinv.total_conserved; rw [hovf] at hc; simp at hc ⊢; omega
    · intro th hm
      dsimp only at hm ⊢
      have ⟨h1, h2⟩ := hinv.thief_bound th hm
      exact ⟨h1, fun heq => Nat.lt_of_lt_of_le (h2 heq) hsp_lo⟩
  | ownerPublishSplit newSplit hlo hhi =>
    refine ⟨hinv.ct_le_top, Nat.le_trans hinv.top_le_split hlo, hhi, hinv.cap_bound, hinv.absQ_eq,
            hinv.live_lt, hinv.live_inj, hinv.ovf_lt, hinv.ovf_nodup, hinv.live_disj_ovf,
            hinv.pop_lt, hinv.pop_nodup, hinv.pop_disj_live, hinv.pop_disj_ovf,
            hinv.total_conserved, ?_⟩
    intro th hm
    dsimp only at hm ⊢
    have ⟨h1, h2⟩ := hinv.thief_bound th hm
    exact ⟨h1, fun heq => Nat.lt_of_lt_of_le (h2 heq) hlo⟩
  | ownerPopPrivate hpriv =>
    have hlt_tb : s.cl.top < s.cl.bot := Nat.lt_of_le_of_lt hinv.top_le_split hpriv
    have hlast_ge : s.cl.top ≤ s.cl.bot - 1 := by omega
    have hlast_lt : s.cl.bot - 1 < s.cl.bot := by omega
    refine ⟨hinv.ct_le_top, hinv.top_le_split, by dsimp only; omega, by dsimp only; have := hinv.cap_bound; omega, ?_,
            ?_, ?_, hinv.ovf_lt, hinv.ovf_nodup, ?_, ?_,
            listNodup_cons (hinv.pop_disj_live _ hlast_ge hlast_lt) hinv.pop_nodup,
            ?_, ?_, ?_, hinv.thief_bound⟩
    · dsimp only; rw [hinv.absQ_eq, ringSlice_pop_bot_eq s.cl.buf s.cl.top s.cl.bot hlt_tb]
    · intro i h1 h2; dsimp only at h1 h2 ⊢; exact hinv.live_lt i h1 (by omega)
    · intro i j h1 h2 h3; dsimp only at h1 h2 h3 ⊢; exact hinv.live_inj i j h1 h2 (by omega)
    · intro i h1 h2; dsimp only at h1 h2 ⊢; exact hinv.live_disj_ovf i h1 (by omega)
    · intro x hx
      dsimp only at hx
      rcases List.mem_cons.mp hx with heq | htl
      · subst heq; exact hinv.live_lt _ hlast_ge hlast_lt
      · exact hinv.pop_lt x htl
    · intro i h1 h2 hm
      dsimp only at h1 h2 hm
      rcases List.mem_cons.mp hm with heq | htl
      · exact hinv.live_inj i (s.cl.bot - 1) h1 h2 hlast_lt heq
      · exact hinv.pop_disj_live i h1 (by omega) htl
    · intro x hx hm
      dsimp only at hx hm
      rcases List.mem_cons.mp hm with heq | htl
      · subst heq; exact hinv.live_disj_ovf _ hlast_ge hlast_lt hx
      · exact hinv.pop_disj_ovf x hx htl
    · dsimp only; have hc := hinv.total_conserved; simp; omega
  | ownerReclaimCase1 newSplit hpriv_empty hns_lt ht_lt =>
    have hlt_tb : s.cl.top < s.cl.bot := by omega
    have hlast_ge : s.cl.top ≤ s.cl.split - 1 := by omega
    have hlast_lt : s.cl.split - 1 < s.cl.bot := by omega
    refine ⟨Nat.le_refl _, Nat.le_of_lt ht_lt, by dsimp only; omega, by dsimp only; have := hinv.cap_bound; omega, ?_,
            ?_, ?_, hinv.ovf_lt, hinv.ovf_nodup, ?_, ?_,
            listNodup_cons (hinv.pop_disj_live _ hlast_ge hlast_lt) hinv.pop_nodup,
            ?_, ?_, ?_, ?_⟩
    · dsimp only; rw [hinv.absQ_eq, ringSlice_pop_bot_eq s.cl.buf s.cl.top s.cl.bot hlt_tb, hpriv_empty]
    · intro i h1 h2; dsimp only at h1 h2 ⊢; exact hinv.live_lt i h1 (by omega)
    · intro i j h1 h2 h3; dsimp only at h1 h2 h3 ⊢; exact hinv.live_inj i j h1 h2 (by omega)
    · intro i h1 h2; dsimp only at h1 h2 ⊢; exact hinv.live_disj_ovf i h1 (by omega)
    · intro x hx
      dsimp only at hx
      rcases List.mem_cons.mp hx with heq | htl
      · subst heq; exact hinv.live_lt _ hlast_ge hlast_lt
      · exact hinv.pop_lt x htl
    · intro i h1 h2 hm
      dsimp only at h1 h2 hm
      rcases List.mem_cons.mp hm with heq | htl
      · exact hinv.live_inj i (s.cl.split - 1) h1 h2 hlast_lt heq
      · exact hinv.pop_disj_live i h1 (by omega) htl
    · intro x hx hm
      dsimp only at hx hm
      rcases List.mem_cons.mp hm with heq | htl
      · subst heq; exact hinv.live_disj_ovf _ hlast_ge hlast_lt hx
      · exact hinv.pop_disj_ovf x hx htl
    · dsimp only; have hc := hinv.total_conserved; simp; omega
    · intro th hm
      dsimp only at hm ⊢
      have ⟨h1, _⟩ := hinv.thief_bound th hm
      exact ⟨h1, fun heq => heq ▸ ht_lt⟩
  | ownerReclaimCase2 newSplit hpriv_empty hns_le ht_lt =>
    have hlt_tb : s.cl.top < s.cl.bot := by omega
    have hlast_ge : s.cl.top ≤ s.cl.split - 1 := by omega
    have hlast_lt : s.cl.split - 1 < s.cl.bot := by omega
    refine ⟨Nat.le_refl _, by dsimp only; omega, by dsimp only; omega, by dsimp only; have := hinv.cap_bound; omega, ?_,
            ?_, ?_, hinv.ovf_lt, hinv.ovf_nodup, ?_, ?_,
            listNodup_cons (hinv.pop_disj_live _ hlast_ge hlast_lt) hinv.pop_nodup,
            ?_, ?_, ?_, ?_⟩
    · dsimp only; rw [hinv.absQ_eq, ringSlice_pop_bot_eq s.cl.buf s.cl.top s.cl.bot hlt_tb, hpriv_empty]
    · intro i h1 h2; dsimp only at h1 h2 ⊢; exact hinv.live_lt i h1 (by omega)
    · intro i j h1 h2 h3; dsimp only at h1 h2 h3 ⊢; exact hinv.live_inj i j h1 h2 (by omega)
    · intro i h1 h2; dsimp only at h1 h2 ⊢; exact hinv.live_disj_ovf i h1 (by omega)
    · intro x hx
      dsimp only at hx
      rcases List.mem_cons.mp hx with heq | htl
      · subst heq; exact hinv.live_lt _ hlast_ge hlast_lt
      · exact hinv.pop_lt x htl
    · intro i h1 h2 hm
      dsimp only at h1 h2 hm
      rcases List.mem_cons.mp hm with heq | htl
      · exact hinv.live_inj i (s.cl.split - 1) h1 h2 hlast_lt heq
      · exact hinv.pop_disj_live i h1 (by omega) htl
    · intro x hx hm
      dsimp only at hx hm
      rcases List.mem_cons.mp hm with heq | htl
      · subst heq; exact hinv.live_disj_ovf _ hlast_ge hlast_lt hx
      · exact hinv.pop_disj_ovf x hx htl
    · dsimp only; have hc := hinv.total_conserved; simp; omega
    · intro th hm
      dsimp only at hm ⊢
      have ⟨h1, _⟩ := hinv.thief_bound th hm
      exact ⟨h1, fun heq => by omega⟩
  | ownerReclaimCase3Win hpriv_empty hlast =>
    have hlt_tb : s.cl.top < s.cl.bot := by omega
    refine ⟨Nat.le_refl _, Nat.le_refl _, Nat.le_refl _, by dsimp only; omega, ?_,
            ?_, ?_, hinv.ovf_lt, hinv.ovf_nodup, ?_, ?_,
            listNodup_cons (hinv.pop_disj_live s.cl.top (Nat.le_refl _) hlt_tb) hinv.pop_nodup,
            ?_, ?_, ?_, ?_⟩
    · dsimp only
      rw [hinv.absQ_eq, ringSlice_pop_bot_eq s.cl.buf s.cl.top s.cl.bot hlt_tb]
      have hz1 : s.cl.bot - 1 - s.cl.top = 0 := by omega
      have hz2 : s.cl.top + 1 - (s.cl.top + 1) = 0 := by omega
      rw [hz1, hz2]; rfl
    · intro i h1 h2; dsimp only at h1 h2; omega
    · intro i j h1 h2 h3; dsimp only at h1 h2 h3; omega
    · intro i h1 h2; dsimp only at h1 h2; omega
    · intro x hx
      dsimp only at hx
      rcases List.mem_cons.mp hx with heq | htl
      · subst heq; exact hinv.live_lt s.cl.top (Nat.le_refl _) hlt_tb
      · exact hinv.pop_lt x htl
    · intro i h1 h2; dsimp only at h1 h2; omega
    · intro x hx hm
      dsimp only at hx hm
      rcases List.mem_cons.mp hm with heq | htl
      · subst heq; exact hinv.live_disj_ovf s.cl.top (Nat.le_refl _) hlt_tb hx
      · exact hinv.pop_disj_ovf x hx htl
    · dsimp only; have hc := hinv.total_conserved; simp; omega
    · intro th hm
      dsimp only at hm ⊢
      have ⟨h1, _⟩ := hinv.thief_bound th hm
      exact ⟨Nat.le_succ_of_le h1, fun heq => by omega⟩
  | ownerReclaimEmpty hempty hpriv_empty =>
    exact ⟨Nat.le_refl _, hinv.top_le_split, hinv.split_le_bot, hinv.cap_bound, hinv.absQ_eq,
           hinv.live_lt, hinv.live_inj, hinv.ovf_lt, hinv.ovf_nodup, hinv.live_disj_ovf,
           hinv.pop_lt, hinv.pop_nodup, hinv.pop_disj_live, hinv.pop_disj_ovf,
           hinv.total_conserved, hinv.thief_bound⟩
  | ownerPopTop hpub =>
    have hlt_tb : s.cl.top < s.cl.bot := Nat.lt_of_lt_of_le hpub hinv.split_le_bot
    refine ⟨Nat.le_refl _, hpub, hinv.split_le_bot, by dsimp only; have := hinv.cap_bound; omega, ?_,
            ?_, ?_, hinv.ovf_lt, hinv.ovf_nodup, ?_, ?_,
            listNodup_cons (hinv.pop_disj_live s.cl.top (Nat.le_refl _) hlt_tb) hinv.pop_nodup,
            ?_, ?_, ?_, ?_⟩
    · dsimp only; rw [hinv.absQ_eq, ringSlice_pop_top_eq s.cl.buf s.cl.top s.cl.bot hlt_tb]
    · intro i h1 h2; dsimp only at h1 h2 ⊢; exact hinv.live_lt i (by omega) h2
    · intro i j h1 h2 h3; dsimp only at h1 h2 h3 ⊢; exact hinv.live_inj i j (by omega) h2 h3
    · intro i h1 h2; dsimp only at h1 h2 ⊢; exact hinv.live_disj_ovf i (by omega) h2
    · intro x hx
      dsimp only at hx
      rcases List.mem_cons.mp hx with heq | htl
      · subst heq; exact hinv.live_lt s.cl.top (Nat.le_refl _) hlt_tb
      · exact hinv.pop_lt x htl
    · intro i h1 h2 hm
      dsimp only at h1 h2 hm
      rcases List.mem_cons.mp hm with heq | htl
      · exact hinv.live_inj s.cl.top i (Nat.le_refl _) h1 h2 heq.symm
      · exact hinv.pop_disj_live i (by omega) h2 htl
    · intro x hx hm
      dsimp only at hx hm
      rcases List.mem_cons.mp hm with heq | htl
      · subst heq; exact hinv.live_disj_ovf s.cl.top (Nat.le_refl _) hlt_tb hx
      · exact hinv.pop_disj_ovf x hx htl
    · dsimp only; have hc := hinv.total_conserved; simp; omega
    · intro th hm
      dsimp only at hm ⊢
      have ⟨h1, _⟩ := hinv.thief_bound th hm
      exact ⟨Nat.le_succ_of_le h1, fun heq => by omega⟩
  | thiefSnapshot hpub =>
    refine ⟨hinv.ct_le_top, hinv.top_le_split, hinv.split_le_bot, hinv.cap_bound, hinv.absQ_eq,
            hinv.live_lt, hinv.live_inj, hinv.ovf_lt, hinv.ovf_nodup, hinv.live_disj_ovf,
            hinv.pop_lt, hinv.pop_nodup, hinv.pop_disj_live, hinv.pop_disj_ovf,
            hinv.total_conserved, ?_⟩
    intro th hm
    dsimp only at hm ⊢
    rcases List.mem_cons.mp hm with heq | htl
    · subst heq; exact ⟨Nat.le_refl _, fun _ => hpub⟩
    · exact hinv.thief_bound th htl
  | thiefStealWin pre post th hmem hcas =>
    have hth_in : th ∈ s.thieves := hmem ▸ mem_split_mid
    have hpub : s.cl.top < s.cl.split := hcas ▸ (hinv.thief_bound th hth_in).2 hcas
    have hlt_tb : s.cl.top < s.cl.bot := Nat.lt_of_lt_of_le hpub hinv.split_le_bot
    refine ⟨Nat.le_succ_of_le hinv.ct_le_top, hpub, hinv.split_le_bot, by dsimp only; have := hinv.cap_bound; omega, ?_,
            ?_, ?_, hinv.ovf_lt, hinv.ovf_nodup, ?_, ?_,
            listNodup_cons (hcas ▸ hinv.pop_disj_live s.cl.top (Nat.le_refl _) hlt_tb) hinv.pop_nodup,
            ?_, ?_, ?_, ?_⟩
    · dsimp only; rw [hinv.absQ_eq, ringSlice_pop_top_eq s.cl.buf s.cl.top s.cl.bot hlt_tb]
    · intro i h1 h2; dsimp only at h1 h2 ⊢; exact hinv.live_lt i (by omega) h2
    · intro i j h1 h2 h3; dsimp only at h1 h2 h3 ⊢; exact hinv.live_inj i j (by omega) h2 h3
    · intro i h1 h2; dsimp only at h1 h2 ⊢; exact hinv.live_disj_ovf i (by omega) h2
    · intro x hx
      dsimp only at hx
      rcases List.mem_cons.mp hx with heq | htl
      · subst heq; rw [hcas]; exact hinv.live_lt s.cl.top (Nat.le_refl _) hlt_tb
      · exact hinv.pop_lt x htl
    · intro i h1 h2 hm
      dsimp only at h1 h2 hm
      rcases List.mem_cons.mp hm with heq | htl
      · rw [hcas] at heq
        exact hinv.live_inj s.cl.top i (Nat.le_refl _) h1 h2 heq.symm
      · exact hinv.pop_disj_live i (by omega) h2 htl
    · intro x hx hm
      dsimp only at hx hm
      rcases List.mem_cons.mp hm with heq | htl
      · subst heq; rw [hcas] at hx; exact hinv.live_disj_ovf s.cl.top (Nat.le_refl _) hlt_tb hx
      · exact hinv.pop_disj_ovf x hx htl
    · dsimp only; have hc := hinv.total_conserved; simp; omega
    · intro th2 hm2
      dsimp only at hm2 ⊢
      have hth2_in : th2 ∈ s.thieves := hmem ▸ mem_of_mem_remove hm2
      have ⟨h1, _⟩ := hinv.thief_bound th2 hth2_in
      exact ⟨Nat.le_succ_of_le h1, fun heq => by omega⟩
  | thiefStealAbort pre post th hmem _ =>
    refine ⟨hinv.ct_le_top, hinv.top_le_split, hinv.split_le_bot, hinv.cap_bound, hinv.absQ_eq,
            hinv.live_lt, hinv.live_inj, hinv.ovf_lt, hinv.ovf_nodup, hinv.live_disj_ovf,
            hinv.pop_lt, hinv.pop_nodup, hinv.pop_disj_live, hinv.pop_disj_ovf,
            hinv.total_conserved, ?_⟩
    intro th2 hm2
    exact hinv.thief_bound th2 (hmem ▸ mem_of_mem_remove hm2)

-- ============================================================================
-- Section 4: Master Safety, Conservation, Linearizability & Fast-Empty Corollaries
-- ============================================================================

theorem reachable_inv {s : SysState} (hr : Reachable s) : CLInv s := by
  induction hr with
  | init => exact initSys_inv
  | step _ hstep ih => exact step_preserves_inv ih hstep

/-- Zero duplicate pops or steals across any interleaving of owner push/pop/reclaim/popTop,
    overflow spill/drain, and concurrent stalled thieves in the SC model. -/
theorem reachable_no_dup {s : SysState} (hr : Reachable s) : listNodup s.cl.popped :=
  (reachable_inv hr).pop_nodup

/-- Zero lost elements: every actor token pushed (deque or overflow) is either live in the
    Split Chase-Lev deque, waiting in the locked overflow FIFO, or popped exactly once. -/
theorem reachable_total_conserved {s : SysState} (hr : Reachable s) :
    s.cl.popped.length + (s.cl.bot - s.cl.top) + s.cl.ovf.length = s.cl.nextId :=
  (reachable_inv hr).total_conserved

/-- Bounded capacity: the Split Chase-Lev ring buffer never exceeds 256 live elements,
    preventing silent slot overwrite on any burst size (e.g. 100k-500k actors). -/
theorem reachable_cap_bound {s : SysState} (hr : Reachable s) :
    s.cl.bot - s.cl.top ≤ clCap :=
  (reachable_inv hr).cap_bound

/-- Exact linearizability against the shadow sequential deque `absQ`: at every reachable state,
    `absQ` equals the FIFO ring-buffer slice `[CL_TOP .. CL_BOT)`. -/
theorem reachable_linearizable {s : SysState} (hr : Reachable s) :
    s.cl.absQ = ringSlice s.cl.buf s.cl.top (s.cl.bot - s.cl.top) :=
  (reachable_inv hr).absQ_eq

/-- Distinct live positions in `[CL_TOP .. CL_BOT)` always hold distinct actor tokens. -/
theorem reachable_live_inj {s : SysState} (hr : Reachable s) :
    ∀ i j, s.cl.top ≤ i → i < j → j < s.cl.bot →
      s.cl.buf (i % clCap) ≠ s.cl.buf (j % clCap) :=
  (reachable_inv hr).live_inj

/-- Owner zero-fence fast-empty soundness (`xa-acr-cl-owner-empty-form` / `xa-acr-cl-pop-bottom-form`):
    whenever `CL_BOT <= CL_CTOP`, the deque is provably empty (`CL_TOP = CL_BOT`). -/
theorem cachedTop_empty_sound {s : SysState} (hr : Reachable s)
    (hle : s.cl.bot ≤ s.cl.cachedTop) : s.cl.top = s.cl.bot := by
  have hinv := reachable_inv hr
  have h1 := hinv.ct_le_top
  have h2 := hinv.top_le_split
  have h3 := hinv.split_le_bot
  omega

/-- Every winning thief CAS steals a strictly live, in-bounds element at the head of `absQ`. -/
theorem thief_win_valid {s : SysState} (hr : Reachable s)
    {th : ThiefSnap} (hm : th ∈ s.thieves) (hcas : th.tSnap = s.cl.top) :
    s.cl.top < s.cl.bot ∧
    s.cl.absQ = s.cl.buf (th.tSnap % clCap) :: ringSlice s.cl.buf (s.cl.top + 1) (s.cl.bot - s.cl.top - 1) := by
  have hinv := reachable_inv hr
  have hpub : s.cl.top < s.cl.split := hcas ▸ (hinv.thief_bound th hm).2 hcas
  have hlt : s.cl.top < s.cl.bot := Nat.lt_of_lt_of_le hpub hinv.split_le_bot
  refine ⟨hlt, ?_⟩
  rw [hinv.absQ_eq, hcas, ringSlice_cons_head s.cl.buf s.cl.top (s.cl.bot - s.cl.top) (by omega)]

/-- Every popped element is strictly disjoint from all remaining live deque and overflow elements. -/
theorem reachable_pop_disjoint_all {s : SysState} (hr : Reachable s) :
    (∀ i, s.cl.top ≤ i → i < s.cl.bot → s.cl.buf (i % clCap) ∉ s.cl.popped) ∧
    (∀ x, x ∈ s.cl.ovf → x ∉ s.cl.popped) :=
  ⟨(reachable_inv hr).pop_disj_live, (reachable_inv hr).pop_disj_ovf⟩

-- ============================================================================
-- Section 5: Transition-System Dekker Idle-Sleeper Wakeup Protocol
-- ============================================================================

/-- Owner program counter for the publish-on-idle-sleeper Dekker protocol
    (`xa-acr-cl-push-ex-form` / `xa-acr-cl-drain-ovf-unlock-form` / `YIELD_PREEMPT`
    paired with `rt_acr_wake_sleeping_peer`). -/
inductive OwnerPC where
  | idle
  | published
  | done
  deriving DecidableEq, Repr

/-- Idle peer worker program counter (`rt_acr_worker_entry` + `rt_acr_try_steal`). -/
inductive SleeperPC where
  | active
  | registered
  | probed (seenLen : Nat)
  | sleeping
  | awake
  deriving DecidableEq, Repr

/-- Joint state of the owner publish-and-wake path and an idle peer entering unbounded sleep. -/
structure DekState where
  top : Nat
  split : Nat
  bot : Nat
  extraSleepers : Nat
  ownerPC : OwnerPC
  sleeperPC : SleeperPC
  wakeSignaled : Bool
  deriving DecidableEq, Repr

/-- Total `acr_idle_sleepers` observed by `load-acq`. -/
def DekState.sleepers (s : DekState) : Nat :=
  (match s.sleeperPC with
   | .registered | .probed _ | .sleeping => 1
   | _ => 0) + s.extraSleepers

/-- Initial state before the owner publishes work to `CL_SPLIT` and before the peer registers sleep. -/
def DekInit (s : DekState) : Prop :=
  s.top = s.split ∧ s.split ≤ s.bot ∧ s.ownerPC = .idle ∧ s.sleeperPC = .active ∧ s.wakeSignaled = false

/-- Atomic SC steps of the publish-on-idle-sleeper Dekker wakeup protocol.
    Hardware StoreLoad fences (`rt_acr_wake_sleeping_peer` `(fence)` and `rt_acr_worker_entry`
    `xadd(acr_idle_sleepers, +1) + (fence)`) serialize publication before reading `sleepers`
    and registration before reading `CL_SPLIT - CL_TOP`. -/
inductive DekStep : DekState → DekState → Prop where
  /-- Owner pushes an actor and immediately publishes `CL_SPLIT := CL_BOT` (delivery / drain / idle peer). -/
  | ownerPushAndPublish (s : DekState) (h : s.ownerPC = .idle) :
      DekStep s { s with bot := s.bot + 1, split := s.bot + 1, ownerPC := .published }
  /-- Owner exposes already-private items (`split < bot`) via `store-rel(CL_SPLIT, bot)` (preempt / idle peer). -/
  | ownerPublishPending (s : DekState) (h : s.ownerPC = .idle) (hpriv : s.split < s.bot) :
      DekStep s { s with split := s.bot, ownerPC := .published }
  /-- Owner executes `(fence)` and reads `acr_idle_sleepers`, signaling a sleeper if nonzero. -/
  | ownerCheckSleepers (s : DekState) (h : s.ownerPC = .published) :
      DekStep s { s with
        ownerPC := .done
        wakeSignaled := s.wakeSignaled || decide (0 < s.sleepers) }
  /-- Idle peer executes `xadd(acr_idle_sleepers, +1)` + `(fence)`. -/
  | sleeperRegister (s : DekState) (h : s.sleeperPC = .active) :
      DekStep s { s with sleeperPC := .registered }
  /-- Idle peer probes `CL_SPLIT - CL_TOP` in `rt_acr_try_steal`. -/
  | sleeperProbe (s : DekState) (h : s.sleeperPC = .registered) :
      DekStep s { s with sleeperPC := .probed (s.split - s.top) }
  /-- Idle peer commits to unbounded `futex_wait` after observing empty public deque (`seenLen = 0`). -/
  | sleeperCommitSleep (s : DekState) (h : s.sleeperPC = .probed 0) :
      DekStep s { s with sleeperPC := .sleeping }
  /-- Idle peer aborts sleep after observing nonempty public deque (`seenLen > 0`). -/
  | sleeperAbortSleep (s : DekState) (n : Nat) (h : s.sleeperPC = .probed (n + 1)) :
      DekStep s { s with sleeperPC := .awake }
  /-- Sleeping peer wakes on `rt_acr_signal_sleeping_peer` (`wakeSignaled = true`). -/
  | sleeperWake (s : DekState) (h : s.sleeperPC = .sleeping) (hsig : s.wakeSignaled = true) :
      DekStep s { s with sleeperPC := .awake }
  /-- Another peer worker enters unbounded sleep. -/
  | extraSleeperJoin (s : DekState) :
      DekStep s { s with extraSleepers := s.extraSleepers + 1 }
  /-- Another peer worker leaves unbounded sleep. -/
  | extraSleeperLeave (s : DekState) (h : 0 < s.extraSleepers) :
      DekStep s { s with extraSleepers := s.extraSleepers - 1 }

inductive DekReach : DekState → Prop where
  | init {s : DekState} : DekInit s → DekReach s
  | step {s s' : DekState} : DekReach s → DekStep s s' → DekReach s'

/-- Inductive invariant of the publish-on-idle-sleeper Dekker wakeup protocol. -/
structure DekInv (s : DekState) : Prop where
  top_le_split : s.top ≤ s.split
  split_le_bot : s.split ≤ s.bot
  pub_vis : s.ownerPC ≠ .idle → s.top < s.split
  zero_probe_safe :
    (s.sleeperPC = .probed 0 ∨ s.sleeperPC = .sleeping) →
    (s.ownerPC = .idle ∨ s.ownerPC = .published ∨ s.wakeSignaled = true)

theorem dek_init_inv {s : DekState} (hi : DekInit s) : DekInv s := by
  obtain ⟨h1, h2, ho, hs, _⟩ := hi
  refine ⟨by omega, h2, ?_, ?_⟩
  · intro hne; exact absurd ho hne
  · intro hbad
    rcases hbad with h | h <;> rw [hs] at h <;> cases h

theorem dek_step_preserves_inv {s s' : DekState} (hinv : DekInv s) (hst : DekStep s s') :
    DekInv s' := by
  cases hst with
  | ownerPushAndPublish h =>
    have h1 := hinv.top_le_split
    have h2 := hinv.split_le_bot
    refine ⟨by dsimp only; omega, Nat.le_refl _, ?_, ?_⟩
    · intro _; dsimp only; omega
    · intro _; exact Or.inr (Or.inl rfl)
  | ownerPublishPending h hpriv =>
    have h1 := hinv.top_le_split
    refine ⟨by dsimp only; omega, Nat.le_refl _, ?_, ?_⟩
    · intro _; dsimp only; omega
    · intro _; exact Or.inr (Or.inl rfl)
  | ownerCheckSleepers h =>
    refine ⟨hinv.top_le_split, hinv.split_le_bot, ?_, ?_⟩
    · intro _; exact hinv.pub_vis (by rw [h]; intro hc; cases hc)
    · intro hbad
      dsimp only at hbad ⊢
      have hsl : 0 < s.sleepers := by
        rcases hbad with hs | hs <;> simp [DekState.sleepers, hs] <;> omega
      have hd : decide (0 < s.sleepers) = true := decide_eq_true hsl
      rw [hd, Bool.or_true]
      exact Or.inr (Or.inr rfl)
  | sleeperRegister h =>
    refine ⟨hinv.top_le_split, hinv.split_le_bot, hinv.pub_vis, ?_⟩
    intro hbad; dsimp only at hbad; rcases hbad with h1 | h1 <;> cases h1
  | sleeperProbe h =>
    refine ⟨hinv.top_le_split, hinv.split_le_bot, hinv.pub_vis, ?_⟩
    intro hbad
    dsimp only at hbad ⊢
    rcases hbad with hzero | hbad2
    · injection hzero with hdiff
      cases ho : s.ownerPC with
      | idle => exact Or.inl rfl
      | published =>
        have hlt := hinv.pub_vis (by rw [ho]; intro hc; cases hc)
        omega
      | done =>
        have hlt := hinv.pub_vis (by rw [ho]; intro hc; cases hc)
        omega
    · cases hbad2
  | sleeperCommitSleep h =>
    refine ⟨hinv.top_le_split, hinv.split_le_bot, hinv.pub_vis, ?_⟩
    intro _; exact hinv.zero_probe_safe (Or.inl h)
  | sleeperAbortSleep n h =>
    refine ⟨hinv.top_le_split, hinv.split_le_bot, hinv.pub_vis, ?_⟩
    intro hbad; dsimp only at hbad; rcases hbad with h1 | h1 <;> cases h1
  | sleeperWake h hsig =>
    refine ⟨hinv.top_le_split, hinv.split_le_bot, hinv.pub_vis, ?_⟩
    intro hbad; dsimp only at hbad; rcases hbad with h1 | h1 <;> cases h1
  | extraSleeperJoin =>
    exact ⟨hinv.top_le_split, hinv.split_le_bot, hinv.pub_vis, hinv.zero_probe_safe⟩
  | extraSleeperLeave h =>
    exact ⟨hinv.top_le_split, hinv.split_le_bot, hinv.pub_vis, hinv.zero_probe_safe⟩

theorem dek_reachable_inv {s : DekState} (hr : DekReach s) : DekInv s := by
  induction hr with
  | init hi => exact dek_init_inv hi
  | step _ hst ih => exact dek_step_preserves_inv ih hst

/-- **Dekker no-lost-wakeup (genuine transition-system theorem)**: in every reachable interleaving
    of `DekStep`, if the owner finished publishing + checking sleepers (`ownerPC = .done`) and the
    idle peer committed to unbounded sleep (`sleeperPC = .sleeping`), `wakeSignaled = true` MUST hold. -/
theorem dekker_no_lost_wakeup {s : DekState} (hr : DekReach s)
    (ho : s.ownerPC = .done) (hs : s.sleeperPC = .sleeping) :
    s.wakeSignaled = true := by
  have hsafe := (dek_reachable_inv hr).zero_probe_safe (Or.inr hs)
  rcases hsafe with h1 | h2 | h3
  · rw [ho] at h1; cases h1
  · rw [ho] at h2; cases h2
  · exact h3

/-- Non-vacuity witness for `SplitDekkerWake`: both interleaving outcomes are reachable from
    `DekInit`: (1) peer sees published work and aborts sleep without a signal, and
    (2) peer probes before publication, commits to sleep, and receives `wakeSignaled = true`. -/
theorem dekker_both_outcomes_reachable :
    (∃ s1, DekReach s1 ∧ s1.ownerPC = .done ∧ s1.sleeperPC = .awake ∧ s1.wakeSignaled = false) ∧
    (∃ s2, DekReach s2 ∧ s2.ownerPC = .done ∧ s2.sleeperPC = .sleeping ∧ s2.wakeSignaled = true) := by
  let s0 : DekState := ⟨0, 0, 0, 0, .idle, .active, false⟩
  have h0 : DekReach s0 := DekReach.init ⟨rfl, Nat.le_refl 0, rfl, rfl, rfl⟩
  -- Outcome 1: owner publishes and finishes while peer is still active; peer registers, probes 1, aborts.
  have h1a : DekReach ⟨0, 1, 1, 0, .published, .active, false⟩ :=
    DekReach.step h0 (DekStep.ownerPushAndPublish s0 rfl)
  have h1b : DekReach ⟨0, 1, 1, 0, .done, .active, false⟩ :=
    DekReach.step h1a (DekStep.ownerCheckSleepers _ rfl)
  have h1c : DekReach ⟨0, 1, 1, 0, .done, .registered, false⟩ :=
    DekReach.step h1b (DekStep.sleeperRegister _ rfl)
  have h1d : DekReach ⟨0, 1, 1, 0, .done, .probed 1, false⟩ :=
    DekReach.step h1c (DekStep.sleeperProbe _ rfl)
  have h1e : DekReach ⟨0, 1, 1, 0, .done, .awake, false⟩ :=
    DekReach.step h1d (DekStep.sleeperAbortSleep _ 0 rfl)
  -- Outcome 2: peer registers, probes 0, sleeps; owner publishes and checks sleepers -> wakeSignaled = true.
  have h2a : DekReach ⟨0, 0, 0, 0, .idle, .registered, false⟩ :=
    DekReach.step h0 (DekStep.sleeperRegister s0 rfl)
  have h2b : DekReach ⟨0, 0, 0, 0, .idle, .probed 0, false⟩ :=
    DekReach.step h2a (DekStep.sleeperProbe _ rfl)
  have h2c : DekReach ⟨0, 0, 0, 0, .idle, .sleeping, false⟩ :=
    DekReach.step h2b (DekStep.sleeperCommitSleep _ rfl)
  have h2d : DekReach ⟨0, 1, 1, 0, .published, .sleeping, false⟩ :=
    DekReach.step h2c (DekStep.ownerPushAndPublish _ rfl)
  have h2e : DekReach ⟨0, 1, 1, 0, .done, .sleeping, true⟩ :=
    DekReach.step h2d (DekStep.ownerCheckSleepers _ rfl)
  exact ⟨⟨_, h1e, rfl, rfl, rfl⟩, ⟨_, h2e, rfl, rfl, rfl⟩⟩

/-- Mutated Dekker transition modeling StoreLoad reordering when the owner omits `(fence)` and
    reads `acr_idle_sleepers` before `CL_SPLIT` becomes visible to the peer. -/
inductive MutDekNoFenceStep : DekState → DekState → Prop where
  | normal {s s' : DekState} : DekStep s s' → MutDekNoFenceStep s s'
  | ownerReadBeforePublish (s : DekState) (h : s.ownerPC = .idle) (hzero : s.sleepers = 0) :
      MutDekNoFenceStep s { s with ownerPC := .done, wakeSignaled := false }
  | ownerLatePublish (s : DekState) (h : s.ownerPC = .done) :
      MutDekNoFenceStep s { s with bot := s.bot + 1, split := s.bot + 1 }

inductive MutDekReach : DekState → Prop where
  | init {s : DekState} : DekInit s → MutDekReach s
  | step {s s' : DekState} : MutDekReach s → MutDekNoFenceStep s s' → MutDekReach s'

/-- Negative control for `SplitDekkerWake`: omitting the owner `(fence)` reaches a lost-wakeup
    state where work is published (`top < split`), the owner is `.done`, the peer is `.sleeping`,
    and `wakeSignaled = false`. -/
theorem dekker_no_fence_loses_wakeup :
    ∃ s, MutDekReach s ∧ s.top < s.split ∧ s.ownerPC = .done ∧
      s.sleeperPC = .sleeping ∧ s.wakeSignaled = false := by
  let s0 : DekState := ⟨0, 0, 0, 0, .idle, .active, false⟩
  have h0 : MutDekReach s0 := MutDekReach.init ⟨rfl, Nat.le_refl 0, rfl, rfl, rfl⟩
  have h1 : MutDekReach ⟨0, 0, 0, 0, .done, .active, false⟩ :=
    MutDekReach.step h0 (MutDekNoFenceStep.ownerReadBeforePublish s0 rfl rfl)
  have h2 : MutDekReach ⟨0, 0, 0, 0, .done, .registered, false⟩ :=
    MutDekReach.step h1 (MutDekNoFenceStep.normal (DekStep.sleeperRegister _ rfl))
  have h3 : MutDekReach ⟨0, 0, 0, 0, .done, .probed 0, false⟩ :=
    MutDekReach.step h2 (MutDekNoFenceStep.normal (DekStep.sleeperProbe _ rfl))
  have h4 : MutDekReach ⟨0, 0, 0, 0, .done, .sleeping, false⟩ :=
    MutDekReach.step h3 (MutDekNoFenceStep.normal (DekStep.sleeperCommitSleep _ rfl))
  have h5 : MutDekReach ⟨0, 1, 1, 0, .done, .sleeping, false⟩ :=
    MutDekReach.step h4 (MutDekNoFenceStep.ownerLatePublish _ rfl)
  exact ⟨_, h5, by decide, rfl, rfl, rfl⟩

-- ============================================================================
-- Section 5b: Napper-Gated Local Chase-Lev Publication & Departing-Prober Rescue
-- ============================================================================

/-- Owner program counter for the napper-gated local Chase-Lev publication path
    (`src/xa_acr_runtime_sched.aln:345-355` and `rt_acr_wake_sleeping_peer_io` at
    `src/xa_acr_runtime_core.aln:2139-2144`). Models two separate acquire loads
    after the StoreLoad `(fence)`: `acr_idle_nappers` first, then `acr_idle_sleepers`. -/
inductive NapperOwnerPC where
  | idle
  | published
  | readNappers (n : Nat)
  | done
  deriving DecidableEq, Repr

/-- Tracked idle peer program counter (`src/xa_acr_runtime_sched.aln:1052-1110`):
    models both a non-probing peer (`active -> enteringSleep`) and a probing napper
    splitting sleep entry into two RMWs (`napping -> nappingAndSleeper -> enteringSleep`)
    before executing `rt_acr_peer_runnext_locked` (`CL_TOP < CL_SPLIT` scan). -/
inductive NapperSleeperPC where
  | active
  | napping
  | nappingAndSleeper
  | enteringSleep
  | probed (seenLen : Nat)
  | sleeping
  | awake
  deriving DecidableEq, Repr

/-- Joint state of the napper-gated local Chase-Lev publisher, a tracked idle peer,
    and arbitrary background nappers (`extraNappers`) and sleepers (`extraSleepers`). -/
structure NapperDekState where
  top : Nat
  split : Nat
  bot : Nat
  extraNappers : Nat
  extraSleepers : Nat
  ownerPC : NapperOwnerPC
  sleeperPC : NapperSleeperPC
  wakeSignaled : Bool
  deriving DecidableEq, Repr

/-- Total `acr_idle_nappers` observed by `load-acq`. -/
def NapperDekState.nappers (s : NapperDekState) : Nat :=
  (match s.sleeperPC with
   | .napping | .nappingAndSleeper => 1
   | _ => 0) + s.extraNappers

/-- Total `acr_idle_sleepers` observed by `load-acq`. -/
def NapperDekState.sleepers (s : NapperDekState) : Nat :=
  (match s.sleeperPC with
   | .nappingAndSleeper | .enteringSleep | .probed _ | .sleeping => 1
   | _ => 0) + s.extraSleepers

/-- Initial state before the owner publishes work to `CL_SPLIT` and before the tracked
    peer registers unbounded sleep (starting either active or already probing). -/
def NapperDekInit (s : NapperDekState) : Prop :=
  s.top = s.split ∧
  s.split ≤ s.bot ∧
  s.ownerPC = .idle ∧
  (s.sleeperPC = .active ∨ s.sleeperPC = .napping) ∧
  s.wakeSignaled = false

/-- Atomic SC steps of the napper-gated local Chase-Lev publication & departing-prober
    rescue protocol (`src/xa_acr_runtime_sched.aln:345-355`, `:1089-1097`, `:1360-1367`,
    and `rt_acr_peer_runnext_locked` at `src/xa_acr_runtime_core.aln:2150-2162`). -/
inductive NapperDekStep : NapperDekState → NapperDekState → Prop where
  /-- Owner pushes an actor and publishes `CL_SPLIT := CL_BOT + 1` + `(fence)`. -/
  | ownerPushAndPublish (s : NapperDekState) (h : s.ownerPC = .idle) :
      NapperDekStep s { s with bot := s.bot + 1, split := s.bot + 1, ownerPC := .published }
  /-- Owner publishes already-private items (`split < bot`) via `store-rel(CL_SPLIT, bot)` + `(fence)`. -/
  | ownerPublishPending (s : NapperDekState) (h : s.ownerPC = .idle) (hpriv : s.split < s.bot) :
      NapperDekStep s { s with split := s.bot, ownerPC := .published }
  /-- Owner executes `load-acq(acr_idle_nappers)` after the StoreLoad `(fence)`. -/
  | ownerReadNappers (s : NapperDekState) (h : s.ownerPC = .published) :
      NapperDekStep s { s with ownerPC := .readNappers s.nappers }
  /-- Owner executes `load-acq(acr_idle_sleepers)` and signals iff `nappers == 0 ∧ sleepers > 0`. -/
  | ownerReadSleepers (s : NapperDekState) (n : Nat) (h : s.ownerPC = .readNappers n) :
      NapperDekStep s { s with
        ownerPC := .done
        wakeSignaled := s.wakeSignaled || (decide (n = 0) && decide (0 < s.sleepers)) }
  /-- Non-probing tracked peer executes `xadd(acr_idle_sleepers, +1)` + `(fence)`. -/
  | sleeperActiveRegister (s : NapperDekState) (h : s.sleeperPC = .active) :
      NapperDekStep s { s with sleeperPC := .enteringSleep }
  /-- Probing tracked peer RMW 1 (`sched.aln:1052-1054`): `xadd(acr_idle_sleepers, +1)` + `(fence)`
      while still counted in `acr_idle_nappers` (counted in BOTH `nappers` and `sleepers`). -/
  | sleeperNapperIncSleepers (s : NapperDekState) (h : s.sleeperPC = .napping) :
      NapperDekStep s { s with sleeperPC := .nappingAndSleeper }
  /-- Probing tracked peer RMW 2 (`sched.aln:1093-1096`): `set! probing 0; xadd(acr_idle_nappers, -1)`
      before calling `rt_acr_peer_runnext_locked`. -/
  | sleeperNapperDecNappers (s : NapperDekState) (h : s.sleeperPC = .nappingAndSleeper) :
      NapperDekStep s { s with sleeperPC := .enteringSleep }
  /-- Tracked peer calls `rt_acr_peer_runnext_locked`: `(fence)` + `load-acq(CL_TOP) < load-acq(CL_SPLIT)`. -/
  | sleeperProbeCl (s : NapperDekState) (h : s.sleeperPC = .enteringSleep) :
      NapperDekStep s { s with sleeperPC := .probed (s.split - s.top) }
  /-- Tracked peer commits to unbounded `futex_wait` ONLY when the deque probe is empty (`seenLen = 0`). -/
  | sleeperCommitSleep (s : NapperDekState) (h : s.sleeperPC = .probed 0) :
      NapperDekStep s { s with sleeperPC := .sleeping }
  /-- Tracked peer aborts unbounded sleep on non-empty public deque (`seenLen > 0`), setting `watch = 1`
      and re-entering `acr_idle_nappers` (`sched.aln:1097-1106`). -/
  | sleeperAbortToWatch (s : NapperDekState) (k : Nat) (h : s.sleeperPC = .probed (k + 1)) :
      NapperDekStep s { s with sleeperPC := .napping }
  /-- Tracked probing peer steals/dispatches an actor (`sched.aln:1360-1367`), decrementing `nappers`,
      fencing, scanning `CL_TOP < CL_SPLIT`, and signaling a sleeper if it was the last napper. -/
  | sleeperNapperLeaveToRun (s : NapperDekState) (h : s.sleeperPC = .napping) :
      NapperDekStep s { s with
        sleeperPC := .awake
        wakeSignaled := s.wakeSignaled ||
          (decide (s.nappers = 1) && decide (0 < s.sleepers) && decide (s.top < s.split)) }
  /-- Tracked sleeper wakes on `rt_acr_signal_sleeping_peer` (`wakeSignaled = true`). -/
  | sleeperWake (s : NapperDekState) (h : s.sleeperPC = .sleeping) (hsig : s.wakeSignaled = true) :
      NapperDekStep s { s with sleeperPC := .awake }
  /-- Another peer worker enters bounded nap probing (`xadd(acr_idle_nappers, +1)`). -/
  | napperJoin (s : NapperDekState) :
      NapperDekStep s { s with extraNappers := s.extraNappers + 1 }
  /-- Departing probing peer leaves nap to run an actor (`sched.aln:1360-1367`, `probing != 0`):
      decrements `acr_idle_nappers`, fences, scans `CL_TOP < CL_SPLIT` in `rt_acr_peer_runnext_locked`,
      and signals a sleeper when it was the last napper (`s.nappers = 1`) with `sleepers > 0`
      and a non-empty public Chase-Lev deque. -/
  | napperLeaveToRun (s : NapperDekState) (hn : 0 < s.extraNappers) :
      NapperDekStep s { s with
        extraNappers := s.extraNappers - 1
        wakeSignaled := s.wakeSignaled ||
          (decide (s.nappers = 1) && decide (0 < s.sleepers) && decide (s.top < s.split)) }
  /-- Non-probing worker dispatching from idle (`sched.aln:1360-1367`, `ran == 0 && probing == 0`):
      consumes a rescue wake to run its own timer/I/O actor, reads `acr_idle_nappers`, fences,
      scans `CL_TOP < CL_SPLIT` in `rt_acr_peer_runnext_locked`, and passes on the wake when
      `nappers == 0 ∧ sleepers > 0 ∧ CL_TOP < CL_SPLIT`. -/
  | idleDispatchPassOn (s : NapperDekState) (hsig : s.wakeSignaled = true) :
      NapperDekStep s { s with
        wakeSignaled :=
          decide (s.nappers = 0) && decide (0 < s.sleepers) && decide (s.top < s.split) }
  /-- Background probing peer transitions to unbounded sleep (`sched.aln:1052-1097`): registers
      sleeper before leaving `probing`, fences, scans `CL_TOP < CL_SPLIT`, and commits to
      unbounded sleep ONLY when the peer public Chase-Lev deque probe is empty (`top = split`). -/
  | napperLeaveToSleep (s : NapperDekState) (hn : 0 < s.extraNappers) (hempty : s.top = s.split) :
      NapperDekStep s { s with
        extraNappers := s.extraNappers - 1
        extraSleepers := s.extraSleepers + 1 }
  /-- Another peer worker enters unbounded sleep. -/
  | extraSleeperJoin (s : NapperDekState) :
      NapperDekStep s { s with extraSleepers := s.extraSleepers + 1 }
  /-- Another peer worker leaves unbounded sleep. -/
  | extraSleeperLeave (s : NapperDekState) (hs : 0 < s.extraSleepers) :
      NapperDekStep s { s with extraSleepers := s.extraSleepers - 1 }

inductive NapperDekReach : NapperDekState → Prop where
  | init {s : NapperDekState} : NapperDekInit s → NapperDekReach s
  | step {s s' : NapperDekState} : NapperDekReach s → NapperDekStep s s' → NapperDekReach s'

/-- Master inductive invariant of the napper-gated local Chase-Lev publication & departing-prober
    rescue protocol. -/
structure NapperDekInv (s : NapperDekState) : Prop where
  top_le_split : s.top ≤ s.split
  split_le_bot : s.split ≤ s.bot
  pub_vis : s.ownerPC ≠ .idle → s.top < s.split
  zero_probe_safe :
    (s.sleeperPC = .probed 0 ∨ s.sleeperPC = .sleeping) →
    (s.ownerPC = .idle ∨
     s.ownerPC = .published ∨
     s.ownerPC = .readNappers 0 ∨
     s.wakeSignaled = true ∨
     0 < s.nappers)

theorem napper_dek_init_inv {s : NapperDekState} (hi : NapperDekInit s) : NapperDekInv s := by
  obtain ⟨h1, h2, ho, hs, _⟩ := hi
  refine ⟨by omega, h2, ?_, ?_⟩
  · intro hne; exact absurd ho hne
  · intro hbad
    rcases hs with hact | hnap
    · rcases hbad with h | h <;> rw [hact] at h <;> cases h
    · rcases hbad with h | h <;> rw [hnap] at h <;> cases h

theorem napper_dek_step_preserves_inv {s s' : NapperDekState}
    (hinv : NapperDekInv s) (hst : NapperDekStep s s') : NapperDekInv s' := by
  cases hst with
  | ownerPushAndPublish h =>
    have h1 := hinv.top_le_split
    have h2 := hinv.split_le_bot
    refine ⟨by dsimp only; omega, Nat.le_refl _, ?_, ?_⟩
    · intro _; dsimp only; omega
    · intro _; exact Or.inr (Or.inl rfl)
  | ownerPublishPending h hpriv =>
    have h1 := hinv.top_le_split
    refine ⟨by dsimp only; omega, Nat.le_refl _, ?_, ?_⟩
    · intro _; dsimp only; omega
    · intro _; exact Or.inr (Or.inl rfl)
  | ownerReadNappers h =>
    refine ⟨hinv.top_le_split, hinv.split_le_bot, ?_, ?_⟩
    · intro _; exact hinv.pub_vis (by rw [h]; intro hc; cases hc)
    · intro _
      dsimp only
      cases hn : s.nappers with
      | zero => exact Or.inr (Or.inr (Or.inl rfl))
      | succ k => exact Or.inr (Or.inr (Or.inr (Or.inr (by dsimp [NapperDekState.nappers] at hn ⊢; omega))))
  | ownerReadSleepers n h =>
    refine ⟨hinv.top_le_split, hinv.split_le_bot, ?_, ?_⟩
    · intro _; exact hinv.pub_vis (by rw [h]; intro hc; cases hc)
    · intro hbad
      dsimp only at hbad ⊢
      have hsafe := hinv.zero_probe_safe hbad
      rcases hsafe with hi | hp | hr0 | hsig | hnap
      · rw [h] at hi; cases hi
      · rw [h] at hp; cases hp
      · rw [h] at hr0
        injection hr0 with hn0
        subst hn0
        have hsl : 0 < s.sleepers := by
          rcases hbad with hs | hs <;> simp [NapperDekState.sleepers, hs] <;> omega
        have hd1 : decide (0 = 0) = true := rfl
        have hd2 : decide (0 < s.sleepers) = true := decide_eq_true hsl
        rw [hd1, hd2]
        exact Or.inr (Or.inr (Or.inr (Or.inl (by simp))))
      · rw [hsig]
        exact Or.inr (Or.inr (Or.inr (Or.inl (by simp))))
      · exact Or.inr (Or.inr (Or.inr (Or.inr hnap)))
  | sleeperActiveRegister h =>
    refine ⟨hinv.top_le_split, hinv.split_le_bot, hinv.pub_vis, ?_⟩
    intro hbad; dsimp only at hbad; rcases hbad with h1 | h1 <;> cases h1
  | sleeperNapperIncSleepers h =>
    refine ⟨hinv.top_le_split, hinv.split_le_bot, hinv.pub_vis, ?_⟩
    intro hbad; dsimp only at hbad; rcases hbad with h1 | h1 <;> cases h1
  | sleeperNapperDecNappers h =>
    refine ⟨hinv.top_le_split, hinv.split_le_bot, hinv.pub_vis, ?_⟩
    intro hbad; dsimp only at hbad; rcases hbad with h1 | h1 <;> cases h1
  | sleeperProbeCl h =>
    refine ⟨hinv.top_le_split, hinv.split_le_bot, hinv.pub_vis, ?_⟩
    intro hbad
    dsimp only at hbad ⊢
    rcases hbad with hzero | hbad2
    · injection hzero with hdiff
      cases ho : s.ownerPC with
      | idle => exact Or.inl rfl
      | published =>
        have hlt := hinv.pub_vis (by rw [ho]; intro hc; cases hc)
        omega
      | readNappers m =>
        have hlt := hinv.pub_vis (by rw [ho]; intro hc; cases hc)
        omega
      | done =>
        have hlt := hinv.pub_vis (by rw [ho]; intro hc; cases hc)
        omega
    · cases hbad2
  | sleeperCommitSleep h =>
    refine ⟨hinv.top_le_split, hinv.split_le_bot, hinv.pub_vis, ?_⟩
    intro _
    have hsafe := hinv.zero_probe_safe (Or.inl h)
    simpa [NapperDekState.nappers, h] using hsafe
  | sleeperAbortToWatch k h =>
    refine ⟨hinv.top_le_split, hinv.split_le_bot, hinv.pub_vis, ?_⟩
    intro hbad; dsimp only at hbad; rcases hbad with h1 | h1 <;> cases h1
  | sleeperNapperLeaveToRun h =>
    refine ⟨hinv.top_le_split, hinv.split_le_bot, hinv.pub_vis, ?_⟩
    intro hbad; dsimp only at hbad; rcases hbad with h1 | h1 <;> cases h1
  | sleeperWake h hsig =>
    refine ⟨hinv.top_le_split, hinv.split_le_bot, hinv.pub_vis, ?_⟩
    intro hbad; dsimp only at hbad; rcases hbad with h1 | h1 <;> cases h1
  | napperJoin =>
    refine ⟨hinv.top_le_split, hinv.split_le_bot, hinv.pub_vis, ?_⟩
    intro _
    exact Or.inr (Or.inr (Or.inr (Or.inr (by dsimp [NapperDekState.nappers]; omega))))
  | napperLeaveToRun hn =>
    refine ⟨hinv.top_le_split, hinv.split_le_bot, hinv.pub_vis, ?_⟩
    intro hbad
    dsimp only at hbad ⊢
    have hsafe := hinv.zero_probe_safe hbad
    rcases hsafe with hi | hp | hr0 | hsig | hnap
    · exact Or.inl hi
    · exact Or.inr (Or.inl hp)
    · exact Or.inr (Or.inr (Or.inl hr0))
    · rw [hsig]; exact Or.inr (Or.inr (Or.inr (Or.inl (by simp))))
    · have hnap_eq : s.nappers = s.extraNappers := by
        rcases hbad with hs | hs <;> simp [NapperDekState.nappers, hs]
      cases hne : s.ownerPC with
      | idle => exact Or.inl rfl
      | published => exact Or.inr (Or.inl rfl)
      | readNappers m =>
        by_cases h1 : s.extraNappers = 1
        · have hsl : 0 < s.sleepers := by
            rcases hbad with hs | hs <;> simp [NapperDekState.sleepers, hs] <;> omega
          have hpub : s.top < s.split := hinv.pub_vis (by rw [hne]; intro hc; cases hc)
          have hd1 : decide (s.nappers = 1) = true := decide_eq_true (by omega)
          have hd2 : decide (0 < s.sleepers) = true := decide_eq_true hsl
          have hd3 : decide (s.top < s.split) = true := decide_eq_true hpub
          rw [hd1, hd2, hd3]
          exact Or.inr (Or.inr (Or.inr (Or.inl (by simp))))
        · exact Or.inr (Or.inr (Or.inr (Or.inr (by dsimp [NapperDekState.nappers]; omega))))
      | done =>
        by_cases h1 : s.extraNappers = 1
        · have hsl : 0 < s.sleepers := by
            rcases hbad with hs | hs <;> simp [NapperDekState.sleepers, hs] <;> omega
          have hpub : s.top < s.split := hinv.pub_vis (by rw [hne]; intro hc; cases hc)
          have hd1 : decide (s.nappers = 1) = true := decide_eq_true (by omega)
          have hd2 : decide (0 < s.sleepers) = true := decide_eq_true hsl
          have hd3 : decide (s.top < s.split) = true := decide_eq_true hpub
          rw [hd1, hd2, hd3]
          exact Or.inr (Or.inr (Or.inr (Or.inl (by simp))))
        · exact Or.inr (Or.inr (Or.inr (Or.inr (by dsimp [NapperDekState.nappers]; omega))))
  | idleDispatchPassOn hsig =>
    refine ⟨hinv.top_le_split, hinv.split_le_bot, hinv.pub_vis, ?_⟩
    intro hbad
    dsimp only at hbad ⊢
    cases ho : s.ownerPC with
    | idle => exact Or.inl rfl
    | published => exact Or.inr (Or.inl rfl)
    | readNappers m =>
      have hpub : s.top < s.split := hinv.pub_vis (by rw [ho]; intro hc; cases hc)
      have hsl : 0 < s.sleepers := by
        rcases hbad with hs | hs <;> simp [NapperDekState.sleepers, hs] <;> omega
      cases hnap : s.nappers with
      | zero =>
        have hd2 : decide (0 < s.sleepers) = true := decide_eq_true hsl
        have hd3 : decide (s.top < s.split) = true := decide_eq_true hpub
        rw [hd2, hd3]
        exact Or.inr (Or.inr (Or.inr (Or.inl rfl)))
      | succ k =>
        exact Or.inr (Or.inr (Or.inr (Or.inr (by dsimp [NapperDekState.nappers] at hnap ⊢; omega))))
    | done =>
      have hpub : s.top < s.split := hinv.pub_vis (by rw [ho]; intro hc; cases hc)
      have hsl : 0 < s.sleepers := by
        rcases hbad with hs | hs <;> simp [NapperDekState.sleepers, hs] <;> omega
      cases hnap : s.nappers with
      | zero =>
        have hd2 : decide (0 < s.sleepers) = true := decide_eq_true hsl
        have hd3 : decide (s.top < s.split) = true := decide_eq_true hpub
        rw [hd2, hd3]
        exact Or.inr (Or.inr (Or.inr (Or.inl rfl)))
      | succ k =>
        exact Or.inr (Or.inr (Or.inr (Or.inr (by dsimp [NapperDekState.nappers] at hnap ⊢; omega))))
  | napperLeaveToSleep hn hempty =>
    refine ⟨hinv.top_le_split, hinv.split_le_bot, hinv.pub_vis, ?_⟩
    intro _
    cases ho : s.ownerPC with
    | idle => exact Or.inl rfl
    | published =>
      have hlt := hinv.pub_vis (by rw [ho]; intro hc; cases hc)
      omega
    | readNappers m =>
      have hlt := hinv.pub_vis (by rw [ho]; intro hc; cases hc)
      omega
    | done =>
      have hlt := hinv.pub_vis (by rw [ho]; intro hc; cases hc)
      omega
  | extraSleeperJoin =>
    exact ⟨hinv.top_le_split, hinv.split_le_bot, hinv.pub_vis, hinv.zero_probe_safe⟩
  | extraSleeperLeave hs =>
    exact ⟨hinv.top_le_split, hinv.split_le_bot, hinv.pub_vis, hinv.zero_probe_safe⟩

theorem napper_dek_reachable_inv {s : NapperDekState} (hr : NapperDekReach s) : NapperDekInv s := by
  induction hr with
  | init hi => exact napper_dek_init_inv hi
  | step _ hst ih => exact napper_dek_step_preserves_inv ih hst

/-- **Napper-gated Chase-Lev Dekker liveness (genuine transition-system theorem)**:
    in every reachable interleaving of `NapperDekStep`, whenever the owner finished publishing
    Chase-Lev work (`ownerPC = .done`) and the tracked peer committed to unbounded sleep
    (`sleeperPC = .sleeping`), either a wake has already been signaled (`wakeSignaled = true`)
    or an active bounded napper remains (`0 < s.nappers`) to probe or rescue on departure. -/
theorem napper_dekker_no_lost_wakeup {s : NapperDekState} (hr : NapperDekReach s)
    (ho : s.ownerPC = .done) (hs : s.sleeperPC = .sleeping) :
    s.wakeSignaled = true ∨ 0 < s.nappers := by
  have hsafe := (napper_dek_reachable_inv hr).zero_probe_safe (Or.inr hs)
  rcases hsafe with h1 | h2 | h3 | h4 | h5
  · rw [ho] at h1; cases h1
  · rw [ho] at h2; cases h2
  · rw [ho] at h3; cases h3
  · exact Or.inl h4
  · exact Or.inr h5

/-- **No stranded sleeper at `nappers = 0`**: when the last napper has departed (`s.nappers = 0`),
    every reachable terminal state with published Chase-Lev work and a sleeping peer MUST satisfy
    `wakeSignaled = true`. -/
theorem napper_dekker_zero_nappers_must_signal {s : NapperDekState} (hr : NapperDekReach s)
    (ho : s.ownerPC = .done) (hs : s.sleeperPC = .sleeping) (hn : s.nappers = 0) :
    s.wakeSignaled = true := by
  rcases napper_dekker_no_lost_wakeup hr ho hs with hsig | hpos
  · exact hsig
  · omega

/-- Every reachable terminal state (`ownerPC = .done`, `sleeperPC = .sleeping`) has visible
    published Chase-Lev work (`top < split`) covered by either a signal or an active napper. -/
theorem napper_dekker_published_work_covered {s : NapperDekState} (hr : NapperDekReach s)
    (ho : s.ownerPC = .done) (hs : s.sleeperPC = .sleeping) :
    s.top < s.split ∧ (s.wakeSignaled = true ∨ 0 < s.nappers) := by
  have hinv := napper_dek_reachable_inv hr
  exact ⟨hinv.pub_vis (by rw [ho]; intro hc; cases hc), napper_dekker_no_lost_wakeup hr ho hs⟩

/-- Explicit mutated negative control modeling removal of the `CL_TOP < CL_SPLIT` clause from
    `rt_acr_peer_runnext_locked` (`src/xa_acr_runtime_core.aln:2159-2160`): departing probers
    (`napperLeaveWithoutClScan`) and `ran == 0` pass-on dispatchers (`idleDispatchWithoutClScan`)
    observe no peer work on the public Chase-Lev deque and fail to signal sleeping peers. -/
inductive MutNapperNoClScanStep : NapperDekState → NapperDekState → Prop where
  | normal {s s' : NapperDekState} : NapperDekStep s s' → MutNapperNoClScanStep s s'
  | napperLeaveWithoutClScan (s : NapperDekState) (hn : 0 < s.extraNappers) :
      MutNapperNoClScanStep s { s with extraNappers := s.extraNappers - 1 }
  | idleDispatchWithoutClScan (s : NapperDekState) (hsig : s.wakeSignaled = true) :
      MutNapperNoClScanStep s { s with wakeSignaled := false }

inductive MutNapperNoClScanReach : NapperDekState → Prop where
  | init {s : NapperDekState} : NapperDekInit s → MutNapperNoClScanReach s
  | step {s s' : NapperDekState} :
      MutNapperNoClScanReach s → MutNapperNoClScanStep s s' → MutNapperNoClScanReach s'

/-- Negative control 1 (`napperLeaveWithoutClScan`): removing the `CL_TOP < CL_SPLIT` clause
    from `rt_acr_peer_runnext_locked` strands a sleeping peer (`sleeperPC = .sleeping`,
    `nappers = 0`, `wakeSignaled = false`) behind a published Chase-Lev item (`top < split`). -/
theorem mut_napper_leave_without_cl_scan_strands_sleeper :
    ∃ s, MutNapperNoClScanReach s ∧ s.top < s.split ∧ s.ownerPC = .done ∧
      s.sleeperPC = .sleeping ∧ s.nappers = 0 ∧ s.wakeSignaled = false := by
  let s0 : NapperDekState := ⟨0, 0, 0, 1, 0, .idle, .active, false⟩
  have h0 : MutNapperNoClScanReach s0 :=
    MutNapperNoClScanReach.init ⟨rfl, Nat.le_refl 0, rfl, Or.inl rfl, rfl⟩
  have h1 : MutNapperNoClScanReach ⟨0, 0, 0, 1, 0, .idle, .enteringSleep, false⟩ :=
    MutNapperNoClScanReach.step h0 (MutNapperNoClScanStep.normal (NapperDekStep.sleeperActiveRegister s0 rfl))
  have h2 : MutNapperNoClScanReach ⟨0, 0, 0, 1, 0, .idle, .probed 0, false⟩ :=
    MutNapperNoClScanReach.step h1 (MutNapperNoClScanStep.normal (NapperDekStep.sleeperProbeCl _ rfl))
  have h3 : MutNapperNoClScanReach ⟨0, 0, 0, 1, 0, .idle, .sleeping, false⟩ :=
    MutNapperNoClScanReach.step h2 (MutNapperNoClScanStep.normal (NapperDekStep.sleeperCommitSleep _ rfl))
  have h4 : MutNapperNoClScanReach ⟨0, 1, 1, 1, 0, .published, .sleeping, false⟩ :=
    MutNapperNoClScanReach.step h3 (MutNapperNoClScanStep.normal (NapperDekStep.ownerPushAndPublish _ rfl))
  have h5 : MutNapperNoClScanReach ⟨0, 1, 1, 1, 0, .readNappers 1, .sleeping, false⟩ :=
    MutNapperNoClScanReach.step h4 (MutNapperNoClScanStep.normal (NapperDekStep.ownerReadNappers _ rfl))
  have h6 : MutNapperNoClScanReach ⟨0, 1, 1, 1, 0, .done, .sleeping, false⟩ :=
    MutNapperNoClScanReach.step h5 (MutNapperNoClScanStep.normal (NapperDekStep.ownerReadSleepers _ 1 rfl))
  have h7 : MutNapperNoClScanReach ⟨0, 1, 1, 0, 0, .done, .sleeping, false⟩ :=
    MutNapperNoClScanReach.step h6 (MutNapperNoClScanStep.napperLeaveWithoutClScan _ (by decide))
  exact ⟨_, h7, by decide, rfl, rfl, rfl, rfl⟩

/-- Negative control 2 (`idleDispatchWithoutClScan`): omitting `CL_TOP < CL_SPLIT` on the
    non-probing `ran == 0` pass-on path allows a woken peer running its own timer/I/O actor to
    consume the rescue wake and strand a remaining sleeping peer behind a published Chase-Lev item. -/
theorem mut_idle_passon_without_cl_scan_strands_sleeper :
    ∃ s, MutNapperNoClScanReach s ∧ s.top < s.split ∧ s.ownerPC = .done ∧
      s.sleeperPC = .sleeping ∧ s.nappers = 0 ∧ s.wakeSignaled = false := by
  let s0 : NapperDekState := ⟨0, 0, 0, 0, 0, .idle, .active, false⟩
  have h0 : MutNapperNoClScanReach s0 :=
    MutNapperNoClScanReach.init ⟨rfl, Nat.le_refl 0, rfl, Or.inl rfl, rfl⟩
  have h1 : MutNapperNoClScanReach ⟨0, 0, 0, 0, 0, .idle, .enteringSleep, false⟩ :=
    MutNapperNoClScanReach.step h0 (MutNapperNoClScanStep.normal (NapperDekStep.sleeperActiveRegister s0 rfl))
  have h2 : MutNapperNoClScanReach ⟨0, 0, 0, 0, 0, .idle, .probed 0, false⟩ :=
    MutNapperNoClScanReach.step h1 (MutNapperNoClScanStep.normal (NapperDekStep.sleeperProbeCl _ rfl))
  have h3 : MutNapperNoClScanReach ⟨0, 0, 0, 0, 0, .idle, .sleeping, false⟩ :=
    MutNapperNoClScanReach.step h2 (MutNapperNoClScanStep.normal (NapperDekStep.sleeperCommitSleep _ rfl))
  have h4 : MutNapperNoClScanReach ⟨0, 1, 1, 0, 0, .published, .sleeping, false⟩ :=
    MutNapperNoClScanReach.step h3 (MutNapperNoClScanStep.normal (NapperDekStep.ownerPushAndPublish _ rfl))
  have h5 : MutNapperNoClScanReach ⟨0, 1, 1, 0, 0, .readNappers 0, .sleeping, false⟩ :=
    MutNapperNoClScanReach.step h4 (MutNapperNoClScanStep.normal (NapperDekStep.ownerReadNappers _ rfl))
  have h6 : MutNapperNoClScanReach ⟨0, 1, 1, 0, 0, .done, .sleeping, true⟩ :=
    MutNapperNoClScanReach.step h5 (MutNapperNoClScanStep.normal (NapperDekStep.ownerReadSleepers _ 0 rfl))
  have h7 : MutNapperNoClScanReach ⟨0, 1, 1, 0, 0, .done, .sleeping, false⟩ :=
    MutNapperNoClScanReach.step h6 (MutNapperNoClScanStep.idleDispatchWithoutClScan _ rfl)
  exact ⟨_, h7, by decide, rfl, rfl, rfl, rfl⟩

/-- Executable operation tags for `decide`-checked concrete traces of both the live protocol
    (`withClScan = true`) and the mutated negative control (`withClScan = false`). -/
inductive NapperOp where
  | opPushPub
  | opPubPend
  | opOwnerReadNappers
  | opOwnerReadSleepers
  | opActiveReg
  | opNapperIncSl
  | opNapperDecNap
  | opProbeCl
  | opCommitSleep
  | opAbortWatch
  | opTrackedNapperRun
  | opWake
  | opNapperJoin
  | opNapperRun
  | opIdlePassOn
  | opNapperSleep
  | opExtraSlJoin
  | opExtraSlLeave
  deriving DecidableEq, Repr

/-- Computable single-step interpreter for `NapperDekStep` (`withClScan = true`) and
    `MutNapperNoClScanStep` (`withClScan = false`). -/
def execNapperOp (withClScan : Bool) (s : NapperDekState) : NapperOp → Option NapperDekState
  | .opPushPub =>
    if s.ownerPC = .idle then
      Option.some { s with bot := s.bot + 1, split := s.bot + 1, ownerPC := .published }
    else Option.none
  | .opPubPend =>
    if s.ownerPC = .idle ∧ s.split < s.bot then
      Option.some { s with split := s.bot, ownerPC := .published }
    else Option.none
  | .opOwnerReadNappers =>
    if s.ownerPC = .published then
      Option.some { s with ownerPC := .readNappers s.nappers }
    else Option.none
  | .opOwnerReadSleepers =>
    match s.ownerPC with
    | .readNappers n =>
      Option.some { s with
        ownerPC := .done
        wakeSignaled := s.wakeSignaled || (decide (n = 0) && decide (0 < s.sleepers)) }
    | _ => Option.none
  | .opActiveReg =>
    if s.sleeperPC = .active then
      Option.some { s with sleeperPC := .enteringSleep }
    else Option.none
  | .opNapperIncSl =>
    if s.sleeperPC = .napping then
      Option.some { s with sleeperPC := .nappingAndSleeper }
    else Option.none
  | .opNapperDecNap =>
    if s.sleeperPC = .nappingAndSleeper then
      Option.some { s with sleeperPC := .enteringSleep }
    else Option.none
  | .opProbeCl =>
    if s.sleeperPC = .enteringSleep then
      Option.some { s with sleeperPC := .probed (s.split - s.top) }
    else Option.none
  | .opCommitSleep =>
    if s.sleeperPC = .probed 0 then
      Option.some { s with sleeperPC := .sleeping }
    else Option.none
  | .opAbortWatch =>
    match s.sleeperPC with
    | .probed (_ + 1) => Option.some { s with sleeperPC := .napping }
    | _ => Option.none
  | .opTrackedNapperRun =>
    if s.sleeperPC = .napping then
      Option.some { s with
        sleeperPC := .awake
        wakeSignaled := s.wakeSignaled ||
          (decide (s.nappers = 1) && decide (0 < s.sleepers) && decide (s.top < s.split)) }
    else Option.none
  | .opWake =>
    if s.sleeperPC = .sleeping ∧ s.wakeSignaled = true then
      Option.some { s with sleeperPC := .awake }
    else Option.none
  | .opNapperJoin =>
    Option.some { s with extraNappers := s.extraNappers + 1 }
  | .opNapperRun =>
    if 0 < s.extraNappers then
      if withClScan then
        Option.some { s with
          extraNappers := s.extraNappers - 1
          wakeSignaled := s.wakeSignaled ||
            (decide (s.nappers = 1) && decide (0 < s.sleepers) && decide (s.top < s.split)) }
      else
        Option.some { s with extraNappers := s.extraNappers - 1 }
    else Option.none
  | .opIdlePassOn =>
    if s.wakeSignaled = true then
      if withClScan then
        Option.some { s with
          wakeSignaled :=
            decide (s.nappers = 0) && decide (0 < s.sleepers) && decide (s.top < s.split) }
      else
        Option.some { s with wakeSignaled := false }
    else Option.none
  | .opNapperSleep =>
    if 0 < s.extraNappers ∧ s.top = s.split then
      Option.some { s with extraNappers := s.extraNappers - 1, extraSleepers := s.extraSleepers + 1 }
    else Option.none
  | .opExtraSlJoin =>
    Option.some { s with extraSleepers := s.extraSleepers + 1 }
  | .opExtraSlLeave =>
    if 0 < s.extraSleepers then
      Option.some { s with extraSleepers := s.extraSleepers - 1 }
    else Option.none

/-- Multi-step trace evaluator for concrete `decide` witnesses. -/
def execNapperTrace (withClScan : Bool) : NapperDekState → List NapperOp → Option NapperDekState
  | s, [] => Option.some s
  | s, op :: ops =>
    match execNapperOp withClScan s op with
    | Option.none => Option.none
    | Option.some s' => execNapperTrace withClScan s' ops

theorem execNapperOp_true_sound {s s' : NapperDekState} {op : NapperOp}
    (h : execNapperOp true s op = Option.some s') : NapperDekStep s s' := by
  cases op with
  | opPushPub =>
    simp only [execNapperOp] at h
    split at h
    · injection h with hs; subst hs; exact NapperDekStep.ownerPushAndPublish s ‹_›
    · cases h
  | opPubPend =>
    simp only [execNapperOp] at h
    split at h
    · rename_i hcond
      injection h with hs; subst hs; exact NapperDekStep.ownerPublishPending s hcond.1 hcond.2
    · cases h
  | opOwnerReadNappers =>
    simp only [execNapperOp] at h
    split at h
    · injection h with hs; subst hs; exact NapperDekStep.ownerReadNappers s ‹_›
    · cases h
  | opOwnerReadSleepers =>
    simp only [execNapperOp] at h
    cases ho : s.ownerPC <;> simp [ho] at h
    subst h; exact NapperDekStep.ownerReadSleepers s _ ho
  | opActiveReg =>
    simp only [execNapperOp] at h
    split at h
    · injection h with hs; subst hs; exact NapperDekStep.sleeperActiveRegister s ‹_›
    · cases h
  | opNapperIncSl =>
    simp only [execNapperOp] at h
    split at h
    · injection h with hs; subst hs; exact NapperDekStep.sleeperNapperIncSleepers s ‹_›
    · cases h
  | opNapperDecNap =>
    simp only [execNapperOp] at h
    split at h
    · injection h with hs; subst hs; exact NapperDekStep.sleeperNapperDecNappers s ‹_›
    · cases h
  | opProbeCl =>
    simp only [execNapperOp] at h
    split at h
    · injection h with hs; subst hs; exact NapperDekStep.sleeperProbeCl s ‹_›
    · cases h
  | opCommitSleep =>
    simp only [execNapperOp] at h
    split at h
    · injection h with hs; subst hs; exact NapperDekStep.sleeperCommitSleep s ‹_›
    · cases h
  | opAbortWatch =>
    simp only [execNapperOp] at h
    cases hs : s.sleeperPC with
    | probed m =>
      cases m with
      | zero => simp [hs] at h
      | succ k => simp [hs] at h; subst h; exact NapperDekStep.sleeperAbortToWatch s k hs
    | _ => simp [hs] at h
  | opTrackedNapperRun =>
    simp only [execNapperOp] at h
    split at h
    · injection h with hs; subst hs; exact NapperDekStep.sleeperNapperLeaveToRun s ‹_›
    · cases h
  | opWake =>
    simp only [execNapperOp] at h
    split at h
    · rename_i hcond
      injection h with hs; subst hs; exact NapperDekStep.sleeperWake s hcond.1 hcond.2
    · cases h
  | opNapperJoin =>
    simp only [execNapperOp] at h; injection h with hs; subst hs; exact NapperDekStep.napperJoin s
  | opNapperRun =>
    simp only [execNapperOp, ↓reduceIte] at h
    split at h
    · injection h with hs; subst hs; exact NapperDekStep.napperLeaveToRun s ‹_›
    · cases h
  | opIdlePassOn =>
    simp only [execNapperOp, ↓reduceIte] at h
    split at h
    · injection h with hs; subst hs; exact NapperDekStep.idleDispatchPassOn s ‹_›
    · cases h
  | opNapperSleep =>
    simp only [execNapperOp] at h
    split at h
    · rename_i hcond
      injection h with hs; subst hs; exact NapperDekStep.napperLeaveToSleep s hcond.1 hcond.2
    · cases h
  | opExtraSlJoin =>
    simp only [execNapperOp] at h; injection h with hs; subst hs; exact NapperDekStep.extraSleeperJoin s
  | opExtraSlLeave =>
    simp only [execNapperOp] at h
    split at h
    · injection h with hs; subst hs; exact NapperDekStep.extraSleeperLeave s ‹_›
    · cases h

theorem execNapperOp_false_sound {s s' : NapperDekState} {op : NapperOp}
    (h : execNapperOp false s op = Option.some s') : MutNapperNoClScanStep s s' := by
  cases op with
  | opNapperRun =>
    simp only [execNapperOp, Bool.false_eq_true, ↓reduceIte] at h
    split at h
    · injection h with hs; subst hs; exact MutNapperNoClScanStep.napperLeaveWithoutClScan s ‹_›
    · cases h
  | opIdlePassOn =>
    simp only [execNapperOp, Bool.false_eq_true, ↓reduceIte] at h
    split at h
    · injection h with hs; subst hs; exact MutNapperNoClScanStep.idleDispatchWithoutClScan s ‹_›
    · cases h
  | opPushPub => exact MutNapperNoClScanStep.normal (execNapperOp_true_sound (op := .opPushPub) h)
  | opPubPend => exact MutNapperNoClScanStep.normal (execNapperOp_true_sound (op := .opPubPend) h)
  | opOwnerReadNappers => exact MutNapperNoClScanStep.normal (execNapperOp_true_sound (op := .opOwnerReadNappers) h)
  | opOwnerReadSleepers => exact MutNapperNoClScanStep.normal (execNapperOp_true_sound (op := .opOwnerReadSleepers) h)
  | opActiveReg => exact MutNapperNoClScanStep.normal (execNapperOp_true_sound (op := .opActiveReg) h)
  | opNapperIncSl => exact MutNapperNoClScanStep.normal (execNapperOp_true_sound (op := .opNapperIncSl) h)
  | opNapperDecNap => exact MutNapperNoClScanStep.normal (execNapperOp_true_sound (op := .opNapperDecNap) h)
  | opProbeCl => exact MutNapperNoClScanStep.normal (execNapperOp_true_sound (op := .opProbeCl) h)
  | opCommitSleep => exact MutNapperNoClScanStep.normal (execNapperOp_true_sound (op := .opCommitSleep) h)
  | opAbortWatch => exact MutNapperNoClScanStep.normal (execNapperOp_true_sound (op := .opAbortWatch) h)
  | opTrackedNapperRun => exact MutNapperNoClScanStep.normal (execNapperOp_true_sound (op := .opTrackedNapperRun) h)
  | opWake => exact MutNapperNoClScanStep.normal (execNapperOp_true_sound (op := .opWake) h)
  | opNapperJoin => exact MutNapperNoClScanStep.normal (execNapperOp_true_sound (op := .opNapperJoin) h)
  | opNapperSleep => exact MutNapperNoClScanStep.normal (execNapperOp_true_sound (op := .opNapperSleep) h)
  | opExtraSlJoin => exact MutNapperNoClScanStep.normal (execNapperOp_true_sound (op := .opExtraSlJoin) h)
  | opExtraSlLeave => exact MutNapperNoClScanStep.normal (execNapperOp_true_sound (op := .opExtraSlLeave) h)

theorem execNapperTrace_true_sound {s s' : NapperDekState} {ops : List NapperOp}
    (hr : NapperDekReach s) (h : execNapperTrace true s ops = Option.some s') :
    NapperDekReach s' := by
  induction ops generalizing s with
  | nil =>
    simp only [execNapperTrace] at h; injection h with hs; subst hs; exact hr
  | cons op rest ih =>
    simp only [execNapperTrace] at h
    cases hop : execNapperOp true s op with
    | none => simp [hop] at h
    | some sm =>
      simp [hop] at h
      exact ih (NapperDekReach.step hr (execNapperOp_true_sound hop)) h

theorem execNapperTrace_false_sound {s s' : NapperDekState} {ops : List NapperOp}
    (hr : MutNapperNoClScanReach s) (h : execNapperTrace false s ops = Option.some s') :
    MutNapperNoClScanReach s' := by
  induction ops generalizing s with
  | nil =>
    simp only [execNapperTrace] at h; injection h with hs; subst hs; exact hr
  | cons op rest ih =>
    simp only [execNapperTrace] at h
    cases hop : execNapperOp false s op with
    | none => simp [hop] at h
    | some sm =>
      simp [hop] at h
      exact ih (MutNapperNoClScanReach.step hr (execNapperOp_false_sound hop)) h

/-- Concrete `decide` non-vacuity witness for the live napper-gated protocol:
    (1) owner suppresses signal while `nappers = 1`, (2) last napper leaves via `napperLeaveToRun`
    and rescues via `CL_TOP < CL_SPLIT`, (3) an idle peer consumes the wake via `idleDispatchPassOn`
    (`ran == 0 && probing == 0`) and passes it on, and (4) the tracked sleeper wakes to `.awake`. -/
theorem wit_napper_dekker_live_rescue_decide :
    execNapperTrace true ⟨0, 0, 0, 1, 0, .idle, .active, false⟩
      [.opActiveReg, .opProbeCl, .opCommitSleep,
       .opPushPub, .opOwnerReadNappers, .opOwnerReadSleepers,
       .opNapperRun, .opIdlePassOn, .opWake] =
      Option.some ⟨0, 1, 1, 0, 0, .done, .awake, true⟩ := by
  decide

/-- Concrete `decide` non-vacuity witness for the split two-RMW napper-to-sleep path:
    tracked prober executes `xadd(sleepers, +1)` (`.nappingAndSleeper`), owner publishes and
    reads `nappers = 1`, prober executes `xadd(nappers, -1)`, probes `CL_SPLIT - CL_TOP = 1`,
    and aborts unbounded sleep back to `.napping`. -/
theorem wit_napper_dekker_two_rmw_abort_decide :
    execNapperTrace true ⟨0, 0, 0, 0, 0, .idle, .napping, false⟩
      [.opNapperIncSl, .opPushPub, .opOwnerReadNappers, .opOwnerReadSleepers,
       .opNapperDecNap, .opProbeCl, .opAbortWatch] =
      Option.some ⟨0, 1, 1, 0, 0, .done, .napping, false⟩ := by
  decide

/-- Concrete `decide` non-vacuity witness for `napperLeaveToSleep` followed by zero-napper
    direct signal from the owner (`nappers = 0 ∧ sleepers > 0 -> wakeSignaled = true`). -/
theorem wit_napper_dekker_leave_to_sleep_and_direct_signal_decide :
    execNapperTrace true ⟨0, 0, 0, 1, 0, .idle, .active, false⟩
      [.opNapperSleep, .opActiveReg, .opProbeCl, .opCommitSleep,
       .opPushPub, .opOwnerReadNappers, .opOwnerReadSleepers] =
      Option.some ⟨0, 1, 1, 0, 1, .done, .sleeping, true⟩ := by
  decide

/-- Concrete `decide` side-by-side witness comparing the exact same 7-step trace under
    `withClScan = true` (live protocol: sleeper rescued with `wakeSignaled = true`) vs
    `withClScan = false` (mutated `napperLeaveWithoutClScan`: sleeper stranded with
    `top < split ∧ nappers = 0 ∧ sleeperPC = .sleeping ∧ wakeSignaled = false`). -/
theorem wit_mut_napper_no_cl_scan_decide :
    let s0 : NapperDekState := ⟨0, 0, 0, 1, 0, .idle, .active, false⟩
    let ops : List NapperOp :=
      [.opActiveReg, .opProbeCl, .opCommitSleep,
       .opPushPub, .opOwnerReadNappers, .opOwnerReadSleepers, .opNapperRun]
    execNapperTrace true s0 ops = Option.some ⟨0, 1, 1, 0, 0, .done, .sleeping, true⟩ ∧
    execNapperTrace false s0 ops = Option.some ⟨0, 1, 1, 0, 0, .done, .sleeping, false⟩ := by
  decide

/-- End-to-end non-vacuity theorem lifting the concrete `decide` witnesses directly into
    `NapperDekReach` (covering prober-suppressed publish, departing-prober rescue,
    `ran == 0` pass-on, two-RMW sleep abort, and `napperLeaveToSleep` + direct signal). -/
theorem napper_dekker_all_paths_reachable :
    (∃ s1, NapperDekReach s1 ∧ s1.ownerPC = .done ∧ s1.sleeperPC = .sleeping ∧
      s1.nappers = 1 ∧ s1.wakeSignaled = false) ∧
    (∃ s2, NapperDekReach s2 ∧ s2.ownerPC = .done ∧ s2.sleeperPC = .sleeping ∧
      s2.nappers = 0 ∧ s2.wakeSignaled = true) ∧
    (∃ s3, NapperDekReach s3 ∧ s3.ownerPC = .done ∧ s3.sleeperPC = .awake ∧
      s3.nappers = 0 ∧ s3.wakeSignaled = true) ∧
    (∃ s4, NapperDekReach s4 ∧ s4.ownerPC = .done ∧ s4.sleeperPC = .napping ∧
      s4.nappers = 1 ∧ s4.wakeSignaled = false) := by
  let s0a : NapperDekState := ⟨0, 0, 0, 1, 0, .idle, .active, false⟩
  have h0a : NapperDekReach s0a := NapperDekReach.init ⟨rfl, Nat.le_refl 0, rfl, Or.inl rfl, rfl⟩
  let s0n : NapperDekState := ⟨0, 0, 0, 0, 0, .idle, .napping, false⟩
  have h0n : NapperDekReach s0n := NapperDekReach.init ⟨rfl, Nat.le_refl 0, rfl, Or.inr rfl, rfl⟩
  have hr1 : NapperDekReach ⟨0, 1, 1, 1, 0, .done, .sleeping, false⟩ :=
    execNapperTrace_true_sound h0a (ops := [.opActiveReg, .opProbeCl, .opCommitSleep,
      .opPushPub, .opOwnerReadNappers, .opOwnerReadSleepers]) (by decide)
  have hr2 : NapperDekReach ⟨0, 1, 1, 0, 0, .done, .sleeping, true⟩ :=
    execNapperTrace_true_sound h0a (ops := [.opActiveReg, .opProbeCl, .opCommitSleep,
      .opPushPub, .opOwnerReadNappers, .opOwnerReadSleepers, .opNapperRun]) (by decide)
  have hr3 : NapperDekReach ⟨0, 1, 1, 0, 0, .done, .awake, true⟩ :=
    execNapperTrace_true_sound h0a wit_napper_dekker_live_rescue_decide
  have hr4 : NapperDekReach ⟨0, 1, 1, 0, 0, .done, .napping, false⟩ :=
    execNapperTrace_true_sound h0n wit_napper_dekker_two_rmw_abort_decide
  exact ⟨⟨_, hr1, rfl, rfl, rfl, rfl⟩, ⟨_, hr2, rfl, rfl, rfl, rfl⟩,
         ⟨_, hr3, rfl, rfl, rfl, rfl⟩, ⟨_, hr4, rfl, rfl, rfl, rfl⟩⟩

-- ============================================================================
-- Section 6: Mutated-Transition Negative Controls & Execution Witness
-- ============================================================================

/-- Mutated thief transition 1: steals 2 elements with a single `cas(CL_TOP, t, t + 2)`
    using snapshot `(tSnap, sSnap)` (`tSnap + 2 <= sSnap`), without re-checking `CL_SPLIT`
    after owner reclaimed `tSnap + 1`. -/
inductive MutBatchCas2Step : SysState → SysState → Prop where
  | stealTwo (sys : SysState) (pre post : List ThiefSnap) (th : ThiefSnap)
      (hmem : sys.thieves = pre ++ th :: post)
      (hcas : th.tSnap = sys.cl.top)
      (htwo : th.tSnap + 2 ≤ th.sSnap) :
      MutBatchCas2Step sys
        { cl := { sys.cl with
            top := sys.cl.top + 2
            popped := sys.cl.buf ((th.tSnap + 1) % clCap) ::
                      sys.cl.buf (th.tSnap % clCap) :: sys.cl.popped
            absQ := sys.cl.absQ.tail.tail }
          thieves := pre ++ post }

/-- Negative control 1: from a `Reachable` state (`top = 0, split = 1, bot = 1` after owner
    reclaimed `3, 2, 1` while a thief held snapshot `(0, 4)`), one `MutBatchCas2Step` duplicates
    element `1` in `popped`, breaking `listNodup`. -/
theorem mut_batch_cas2_breaks_nodup :
    ∃ s sBad : SysState, Reachable s ∧ MutBatchCas2Step s sBad ∧ ¬ listNodup sBad.cl.popped := by
  let s1 : SysState :=
    { initSys with cl := { initSys.cl with
        split := 1, bot := 1, buf := bufWrite initSys.cl.buf 0 0, nextId := 1, absQ := [0] } }
  let s2 : SysState :=
    { s1 with cl := { s1.cl with
        split := 2, bot := 2, buf := bufWrite s1.cl.buf 1 1, nextId := 2, absQ := [0, 1] } }
  let s3 : SysState :=
    { s2 with cl := { s2.cl with
        split := 3, bot := 3, buf := bufWrite s2.cl.buf 2 2, nextId := 3, absQ := [0, 1, 2] } }
  let s4 : SysState :=
    { s3 with cl := { s3.cl with
        split := 4, bot := 4, buf := bufWrite s3.cl.buf 3 3, nextId := 4, absQ := [0, 1, 2, 3] } }
  let s5 : SysState := { s4 with thieves := [⟨0, 4⟩] }
  let s6 : SysState :=
    { s5 with cl := { s5.cl with
        split := 1, bot := 3, cachedTop := 0,
        popped := s5.cl.buf (3 % clCap) :: s5.cl.popped, absQ := s5.cl.absQ.dropLast } }
  let s7 : SysState :=
    { s6 with cl := { s6.cl with
        bot := 2, popped := s6.cl.buf (2 % clCap) :: s6.cl.popped, absQ := s6.cl.absQ.dropLast } }
  let s8 : SysState :=
    { s7 with cl := { s7.cl with
        bot := 1, popped := s7.cl.buf (1 % clCap) :: s7.cl.popped, absQ := s7.cl.absQ.dropLast } }
  let sBad : SysState :=
    { cl := { s8.cl with
        top := 2,
        popped := s8.cl.buf (1 % clCap) :: s8.cl.buf (0 % clCap) :: s8.cl.popped,
        absQ := s8.cl.absQ.tail.tail }
      thieves := [] }
  have hr1 : Reachable s1 := Reachable.step Reachable.init (CLStep.ownerPush initSys 1 (by decide) (by decide) (by decide))
  have hr2 : Reachable s2 := Reachable.step hr1 (CLStep.ownerPush s1 2 (by decide) (by decide) (by decide))
  have hr3 : Reachable s3 := Reachable.step hr2 (CLStep.ownerPush s2 3 (by decide) (by decide) (by decide))
  have hr4 : Reachable s4 := Reachable.step hr3 (CLStep.ownerPush s3 4 (by decide) (by decide) (by decide))
  have hr5 : Reachable s5 := Reachable.step hr4 (CLStep.thiefSnapshot s4 (by decide))
  have hr6 : Reachable s6 := Reachable.step hr5 (CLStep.ownerReclaimCase2 s5 0 rfl (by decide) (by decide))
  have hr7 : Reachable s7 := Reachable.step hr6 (CLStep.ownerPopPrivate s6 (by decide))
  have hr8 : Reachable s8 := Reachable.step hr7 (CLStep.ownerPopPrivate s7 (by decide))
  have hmut : MutBatchCas2Step s8 sBad := MutBatchCas2Step.stealTwo s8 [] [] ⟨0, 4⟩ rfl rfl (by decide)
  refine ⟨s8, sBad, hr8, hmut, ?_⟩
  have hpop : sBad.cl.popped = [1, 0, 1, 2, 3] := by decide
  rw [hpop]
  intro hnd
  exact hnd.1 (List.Mem.tail _ (List.Mem.head _))

/-- Mutated owner reclaim transition 2: omits the Dekker fence / last-element CAS and pops
    `split - 1 = top` without advancing `CL_TOP`, leaving a concurrent thief free to win
    `cas(CL_TOP, top, top + 1)` on the exact same slot. -/
inductive MutNoFenceReclaimStep : SysState → SysState → Prop where
  | popLastNoCas (sys : SysState)
      (hpriv_empty : sys.cl.bot = sys.cl.split)
      (hlast : sys.cl.top + 1 = sys.cl.split) :
      MutNoFenceReclaimStep sys
        { sys with
          cl := { sys.cl with
            bot := sys.cl.split - 1
            popped := sys.cl.buf ((sys.cl.split - 1) % clCap) :: sys.cl.popped
            absQ := sys.cl.absQ.dropLast } }

/-- Negative control 2: from a `Reachable` 1-element state with an in-flight thief snapshot `(0, 1)`,
    one `MutNoFenceReclaimStep` followed by a legal `CLStep.thiefStealWin` yields `popped = [0, 0]`,
    breaking `listNodup`. -/
theorem mut_no_fence_breaks_nodup :
    ∃ s sMid sBad : SysState,
      Reachable s ∧ MutNoFenceReclaimStep s sMid ∧ CLStep sMid sBad ∧ ¬ listNodup sBad.cl.popped := by
  let s1 : SysState :=
    { initSys with cl := { initSys.cl with
        split := 1, bot := 1, buf := bufWrite initSys.cl.buf 0 0, nextId := 1, absQ := [0] } }
  let s2 : SysState := { s1 with thieves := [⟨0, 1⟩] }
  let sMid : SysState :=
    { s2 with cl := { s2.cl with
        bot := 0, popped := [s2.cl.buf (0 % clCap)], absQ := s2.cl.absQ.dropLast } }
  let sBad : SysState :=
    { cl := { sMid.cl with
        top := 1, popped := sMid.cl.buf (0 % clCap) :: sMid.cl.popped, absQ := sMid.cl.absQ.tail }
      thieves := [] }
  have hr1 : Reachable s1 := Reachable.step Reachable.init (CLStep.ownerPush initSys 1 (by decide) (by decide) (by decide))
  have hr2 : Reachable s2 := Reachable.step hr1 (CLStep.thiefSnapshot s1 (by decide))
  have hmut : MutNoFenceReclaimStep s2 sMid := MutNoFenceReclaimStep.popLastNoCas s2 rfl rfl
  have hsteal : CLStep sMid sBad := CLStep.thiefStealWin sMid [] [] ⟨0, 1⟩ rfl rfl
  refine ⟨s2, sMid, sBad, hr2, hmut, hsteal, ?_⟩
  have hpop : sBad.cl.popped = [0, 0] := by decide
  rw [hpop]
  intro hnd
  exact hnd.1 (List.Mem.head _)

/-- Mutated push transition 3: when the ring buffer is full (`bot - top = 256`), drops the
    fresh actor token `nextId` instead of spilling it to the locked overflow FIFO `ovf`. -/
inductive MutDropOnFullStep : SysState → SysState → Prop where
  | dropFull (sys : SysState) (hfull : sys.cl.bot - sys.cl.top = clCap) :
      MutDropOnFullStep sys { sys with cl := { sys.cl with nextId := sys.cl.nextId + 1 } }

private theorem reach_push_n :
    ∀ n, n ≤ clCap → ∃ s : SysState, Reachable s ∧ s.cl.top = 0 ∧ s.cl.bot = n := by
  intro n
  induction n with
  | zero =>
    intro _
    exact ⟨initSys, Reachable.init, rfl, rfl⟩
  | succ k ih =>
    intro hle
    obtain ⟨s, hr, ht, hb⟩ := ih (by omega)
    have hinv := reachable_inv hr
    have hroom : s.cl.bot - s.cl.top < clCap := by omega
    have hsp_lo : s.cl.split ≤ s.cl.bot + 1 := by have := hinv.split_le_bot; omega
    let s' : SysState :=
      { s with cl := { s.cl with
          split := s.cl.bot + 1, bot := s.cl.bot + 1,
          buf := bufWrite s.cl.buf (s.cl.bot % clCap) s.cl.nextId,
          nextId := s.cl.nextId + 1, absQ := s.cl.absQ ++ [s.cl.nextId] } }
    exact ⟨s', Reachable.step hr (CLStep.ownerPush s (s.cl.bot + 1) hroom hsp_lo (Nat.le_refl _)), ht, by dsimp [s']; omega⟩

/-- Negative control 3 (universal): from ANY `Reachable` full state, applying `MutDropOnFullStep`
    breaks total element conservation. -/
theorem mut_no_overflow_breaks_conservation {s sBad : SysState}
    (hr : Reachable s) (hmut : MutDropOnFullStep s sBad) :
    sBad.cl.popped.length + (sBad.cl.bot - sBad.cl.top) + sBad.cl.ovf.length ≠ sBad.cl.nextId := by
  have hc := reachable_total_conserved hr
  cases hmut with
  | dropFull => dsimp only; omega

/-- Non-vacuity witness for negative control 3: a full 256-slot state is `Reachable`, and
    applying `MutDropOnFullStep` to it breaks conservation. -/
theorem mut_drop_full_reachable :
    ∃ s sBad : SysState,
      Reachable s ∧ MutDropOnFullStep s sBad ∧
      sBad.cl.popped.length + (sBad.cl.bot - sBad.cl.top) + sBad.cl.ovf.length ≠ sBad.cl.nextId := by
  obtain ⟨s, hr, ht, hb⟩ := reach_push_n clCap (Nat.le_refl _)
  have hfull : s.cl.bot - s.cl.top = clCap := by omega
  let sBad : SysState := { s with cl := { s.cl with nextId := s.cl.nextId + 1 } }
  have hmut : MutDropOnFullStep s sBad := MutDropOnFullStep.dropFull s hfull
  exact ⟨s, sBad, hr, hmut, mut_no_overflow_breaks_conservation hr hmut⟩

/-- Concrete kernel-checked execution witness: push 3 elements (`0, 1, 2`), publish split `2`,
    owner pops private `2` (zero fence), thief snapshots `(0, 2)`, owner reclaims `1` via
    Case 2 leaving `0` public, thief wins `cas(0, 1)` stealing `0`, leaving empty deque with
    `popped = [0, 1, 2]` (0 duplicates, 0 lost elements). -/
theorem trace_split_steal_reclaim_exact :
    ∃ s : SysState,
      Reachable s ∧
      s.cl.top = 1 ∧ s.cl.bot = 1 ∧
      s.cl.popped = [0, 1, 2] ∧
      listNodup s.cl.popped ∧
      s.cl.popped.length + (s.cl.bot - s.cl.top) + s.cl.ovf.length = s.cl.nextId := by
  let s1 : SysState :=
    { initSys with
      cl := { initSys.cl with
        split := 0, bot := 1, buf := bufWrite initSys.cl.buf 0 0, nextId := 1, absQ := [0] } }
  let s2 : SysState :=
    { s1 with
      cl := { s1.cl with
        split := 0, bot := 2, buf := bufWrite s1.cl.buf 1 1, nextId := 2, absQ := [0, 1] } }
  let s3 : SysState :=
    { s2 with
      cl := { s2.cl with
        split := 2, bot := 3, buf := bufWrite s2.cl.buf 2 2, nextId := 3, absQ := [0, 1, 2] } }
  let s4 : SysState :=
    { s3 with
      cl := { s3.cl with
        bot := 2, popped := [s3.cl.buf (2 % clCap)], absQ := s3.cl.absQ.dropLast } }
  let s5 : SysState :=
    { s4 with thieves := [⟨0, 2⟩] }
  let s6 : SysState :=
    { s5 with
      cl := { s5.cl with
        split := 1, bot := 1, cachedTop := 0,
        popped := s5.cl.buf (1 % clCap) :: s5.cl.popped,
        absQ := s5.cl.absQ.dropLast } }
  let s7 : SysState :=
    { cl := { s6.cl with
        top := 1, popped := s6.cl.buf (0 % clCap) :: s6.cl.popped, absQ := s6.cl.absQ.tail }
      thieves := [] }
  have hr1 : Reachable s1 := Reachable.step Reachable.init (CLStep.ownerPush initSys 0 (by decide) (by decide) (by decide))
  have hr2 : Reachable s2 := Reachable.step hr1 (CLStep.ownerPush s1 0 (by decide) (by decide) (by decide))
  have hr3 : Reachable s3 := Reachable.step hr2 (CLStep.ownerPush s2 2 (by decide) (by decide) (by decide))
  have hr4 : Reachable s4 := Reachable.step hr3 (CLStep.ownerPopPrivate s3 (by decide))
  have hr5 : Reachable s5 := Reachable.step hr4 (CLStep.thiefSnapshot s4 (by decide))
  have hr6 : Reachable s6 := Reachable.step hr5 (CLStep.ownerReclaimCase2 s5 0 rfl (by decide) (by decide))
  have hr7 : Reachable s7 := Reachable.step hr6 (CLStep.thiefStealWin s6 [] [] ⟨0, 2⟩ rfl rfl)
  refine ⟨s7, hr7, rfl, rfl, ?_, reachable_no_dup hr7, reachable_total_conserved hr7⟩
  decide

end ChaseLevDequeSafety

-- 100% public theorem `#print axioms` audit
#print axioms ChaseLevDequeSafety.clCap_pos
#print axioms ChaseLevDequeSafety.clMask_eq
#print axioms ChaseLevDequeSafety.layout_cacheline_aligned
#print axioms ChaseLevDequeSafety.layout_distinct_cachelines
#print axioms ChaseLevDequeSafety.layout_in_bounds
#print axioms ChaseLevDequeSafety.buf_slot_in_bounds
#print axioms ChaseLevDequeSafety.buf_slot_distinct
#print axioms ChaseLevDequeSafety.bufWrite_eq
#print axioms ChaseLevDequeSafety.bufWrite_ne
#print axioms ChaseLevDequeSafety.listNodup_cons
#print axioms ChaseLevDequeSafety.listNodup_append_singleton
#print axioms ChaseLevDequeSafety.ringSlice_length
#print axioms ChaseLevDequeSafety.ringSlice_congr
#print axioms ChaseLevDequeSafety.ringSlice_append_one
#print axioms ChaseLevDequeSafety.ringSlice_cons_head
#print axioms ChaseLevDequeSafety.ringSlice_snoc_tail
#print axioms ChaseLevDequeSafety.initSys_inv
#print axioms ChaseLevDequeSafety.step_preserves_inv
#print axioms ChaseLevDequeSafety.reachable_inv
#print axioms ChaseLevDequeSafety.reachable_no_dup
#print axioms ChaseLevDequeSafety.reachable_total_conserved
#print axioms ChaseLevDequeSafety.reachable_cap_bound
#print axioms ChaseLevDequeSafety.reachable_linearizable
#print axioms ChaseLevDequeSafety.reachable_live_inj
#print axioms ChaseLevDequeSafety.cachedTop_empty_sound
#print axioms ChaseLevDequeSafety.thief_win_valid
#print axioms ChaseLevDequeSafety.reachable_pop_disjoint_all
#print axioms ChaseLevDequeSafety.dek_init_inv
#print axioms ChaseLevDequeSafety.dek_step_preserves_inv
#print axioms ChaseLevDequeSafety.dek_reachable_inv
#print axioms ChaseLevDequeSafety.dekker_no_lost_wakeup
#print axioms ChaseLevDequeSafety.dekker_both_outcomes_reachable
#print axioms ChaseLevDequeSafety.dekker_no_fence_loses_wakeup
#print axioms ChaseLevDequeSafety.napper_dek_init_inv
#print axioms ChaseLevDequeSafety.napper_dek_step_preserves_inv
#print axioms ChaseLevDequeSafety.napper_dek_reachable_inv
#print axioms ChaseLevDequeSafety.napper_dekker_no_lost_wakeup
#print axioms ChaseLevDequeSafety.napper_dekker_zero_nappers_must_signal
#print axioms ChaseLevDequeSafety.napper_dekker_published_work_covered
#print axioms ChaseLevDequeSafety.mut_napper_leave_without_cl_scan_strands_sleeper
#print axioms ChaseLevDequeSafety.mut_idle_passon_without_cl_scan_strands_sleeper
#print axioms ChaseLevDequeSafety.execNapperOp_true_sound
#print axioms ChaseLevDequeSafety.execNapperOp_false_sound
#print axioms ChaseLevDequeSafety.execNapperTrace_true_sound
#print axioms ChaseLevDequeSafety.execNapperTrace_false_sound
#print axioms ChaseLevDequeSafety.wit_napper_dekker_live_rescue_decide
#print axioms ChaseLevDequeSafety.wit_napper_dekker_two_rmw_abort_decide
#print axioms ChaseLevDequeSafety.wit_napper_dekker_leave_to_sleep_and_direct_signal_decide
#print axioms ChaseLevDequeSafety.wit_mut_napper_no_cl_scan_decide
#print axioms ChaseLevDequeSafety.napper_dekker_all_paths_reachable
#print axioms ChaseLevDequeSafety.mut_batch_cas2_breaks_nodup
#print axioms ChaseLevDequeSafety.mut_no_fence_breaks_nodup
#print axioms ChaseLevDequeSafety.mut_no_overflow_breaks_conservation
#print axioms ChaseLevDequeSafety.mut_drop_full_reachable
#print axioms ChaseLevDequeSafety.trace_split_steal_reclaim_exact
