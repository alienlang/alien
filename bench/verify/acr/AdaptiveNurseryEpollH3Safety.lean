/- Wave 14C ACR formal verification (Proof #17):
   1. Wave 13D adaptive slab-actor nursery lifecycle (`AdaptiveNurserySafety`):
      environment cap computation (`ALIEN_ACR_NURSERY_MAX`, 16 KiB rounding, `SLAB=0` disablement),
      bounded power-of-2 doubling (`rt_acr_nursery_grow`, `xa-air-rt-w1s-acr-grow-young`),
      zero external VMA creation during `rt_acr_nursery_unspill` and `rt_acr_park_evac`
      (via `TC+122904` preemption-suppression guard), steady-state compact-detach eligibility for
      parked actors allocating 8..15 KiB, OOM `rt_acr_actor_catch` unwind resetting `TC+122904 = 0`,
      zero double-`munmap` and zero VMA leak across `rt_acr_actor_finish` and `rt_acr_actor_catch`,
      plus explicit mutated negative control `parkEvacWithoutSuppress` reproducing the pre-R2
      `+1` external VMA leak per parked actor and compact-detach defeat.
   2. Wave 13D Linux `epoll` (`EPOLLET`) shared-listener readiness-epoch protocol
      (`SharedListenerEpollSafety`):
      concurrent multi-accepter interleaving over listener backlog, `EPOLLET` edge state,
      32-bit readiness epoch `epp` with sticky bit 31 (`PRI|RDHUP|ERR|HUP`), shard-lock
      serialization, pre-`accept4` token capture `tok = zext(load-acq epp) + 1`, first-link
      `0 -> 1` epoch bump in `rt_acr_reactor_epoll_link_locked`, dispatch epoch bump and
      unclaimed-bit caching in `rt_acr_reactor_dispatch_locked`, and under-lock recheck in
      `rt_acr_reactor_wait_park`: proves both per-step and global reachable-state zero lost
      wakeup across all interleavings of arrivals, first-link races, and multiple accepters
      (within `2^31` dispatches), sticky bit-31 non-spin termination, plus explicit mutated
      negative controls `waitParkWithoutTok` (reproducing the pre-fix 2-accepter and 3-accepter
      stranded-backlog edge drop) and `captureTokStrippedBit31` (reproducing bit-31 spin).
   3. Wave 13H HTTP/3 streaming cap and RFC 9114/9000 abort protocol (`H3CapAbortSafety`):
      byte-level RFC 9000 varint decoder (`vlq-decode` with `2^60 - 1` fixnum ceiling),
      incremental chunked frame scanner `scan-chunk` (forbidden request-stream frame types
      `{2,3,4,5,6,7,8,9,13}`, 8-byte type and 8-byte length overflow rules setting absorbing
      `ft = -2`), exact inductive scanner-validator coherence (`scanAll` reaching `ft = -2`
      unconditionally implies `requestFrameCode (joinBytes cs) 0 fromServer ∈ {261, 262, 264}`),
      `read-response` raw-cap formula `min(67108864, cap + 131072)` and unconditional strict
      `ft = -2` precedence routing to `finish-response` connection close (`261`/`264`/`262`,
      never downgraded to stream-only `268`),
      `abort-stream` RFC 9000 Section 3.1/3.5 (`RESET_STREAM` skipped after completed `FIN`,
      idempotent `rx-reset = -2` for at most one `STOP_SENDING`), `stream-rx-step` preserving
      `rx-reset = -2` inductively across arbitrary in-order and out-of-order frames,
      `consume-credit` (`w = 0` emitting zero `MAX_STREAM_DATA` while preserving `MAX_DATA`),
      plus explicit mutated negative controls `readRespCheckBadOrder` and
      `streamRxStepClobberNeg1` (reproducing R2's `-2 -> -1` clobber and `MAX_STREAM_DATA` leak).
   4. Kernel-reduced non-vacuous concrete witnesses (`AdaptiveNurseryEpollH3Witnesses`) verified
      by `decide`, instantiating every headline theorem and every negative control.

   Dependency-free Lean 4 (core Init only, no imports, no Lake, no Mathlib). 0 sorry, 0 axiom,
   0 admit, 0 native_decide, 0 partial, 0 unsafe.

   Sources modeled (`origin/main` at `5f0a54384`):
   - `src/xa_acr_runtime.aln`: `rt_acr_nursery_grow` (:611-634), `rt_acr_nursery_unspill`
     (:637-652), `rt_acr_park_evac` (:677-783, `TC+122904` suppression at :732-734, detach flag
     at :780-782), `rt_acr_park_restore` (:791).
   - `src/xa_acr_runtime_sched.aln`: `acr_nursery_bytes` (:1538-1541, publish :1564),
     `acr_nursery_max` (:1565-1568), `rt_acr_reclaim_heap_keep_rb` (:1587-1624),
     `rt_acr_actor_catch` (:1627-1672, `TC+122904 = 0` reset at :1670),
     `rt_acr_actor_finish` (:1776-1870).
   - `src/xa_air_rt_w1_sys_gc_b.aln`: `xa-air-rt-w1s-acr-grow-young` (:340, :354-360, :497).
   - `src/xa_acr_reactor_net.aln`: `rt_acr_tcp_accept_poll` (:884-908, token capture :895-896,
     `accept4` :897, `wait_fd_tok` :906).
   - `src/xa_acr_reactor_core.aln`: `rt_acr_reactor_fdep_ptr` (:434-439),
     `rt_acr_reactor_dispatch_locked` (:868-939, epoch bump :925-929, unclaimed cache :930-933),
     `rt_acr_reactor_wait_fd_tok` (:1281-1285), `rt_acr_reactor_epoll_link_locked` (:1317-1375,
     first-link epoch bump :1343-1344, cached fast return :1347-1352),
     `rt_acr_reactor_wait_park` (:1470-1580, epoch recheck :1506-1509).
   - `lib/acr_h3.aln`: `request-frame-code` (:548-556), `req-forbidden` (:560), `H3Scan` (:572),
     `scan-chunk` (:575-590), `scan-all` (:597-598), `read-response` (:604-616, raw cap :607,
     dispatch branches :609-614), `cancel-stream` (:621-625), `acr-h3-request-cap` (:1588-1616),
     `finish-response` (:1621-1632).
   - `lib/acr_quic.aln`: `reset-local` (:740-745), `abort-stream` (:748-753),
     `consume-credit` (:1271-1277), `read-ready` (:1280-1297).
   - `lib/acr_quic_wire.aln`: `vlq-ceiling` (:170), `vlq-size-at` (:187), `vlq-ok` (:190-192),
     `vlq-at` (:195-196), `vlq-decode` (:199-200), `QFlow` (:335), `window-end` (:1058-1059),
     `stream-rx-step` (:1075-1114, preserving `qstream-rx-reset` at :1103 and :1113),
     `stream-reset-step` (:1120-1137), `flow-consume-credit` (:1162-1172).

   Modeling boundaries:
   - Pillar 1 abstracts pointer arithmetic (`ns == cns`, `hp - cns`) into exact boolean/size/VMA-id
     state (`nsIsExt`, `nsVmaId`, `nsSize`, `used`, `liveExtVmas`, `unmappedSet`) and models
     sequential single-actor ownership of TC (exact at GC safepoints and teardown). `parkEvacStep`
     models the nursery-growth/suppression and compact-detach-eligibility core (`TC+122904`,
     `os != 0`, `ns == cns`, `used <= 1024`), abstracting live early-return gates
     (`acr_tc_attached <= acr_tc_cache`, `TC+168/192` actor flags, `rt_acr_tc_clean`, `TC+64`
     alt-ring swap, `TC+96`/`TC+280`/`480`/`69648`/`69720`, unwind record checks, stack depth
     `> 2048` B, old-gen fit, block class `<= 31`, and `rt_acr_cblk_alloc` OOM); accordingly,
     `compactDetached = true` denotes compact-detach eligibility rather than guaranteed live
     detachment. `gcEntryStep` abstracts the GC's old-alt nursery swap
     (`src/xa_air_rt_w1_sys_gc_b.aln:327-337,485-494`). Heap object graph contents, stack frame
     copy bytes, and OS `madvise` reclamation are abstracted. The live budget retention gate of
     `rt_acr_park_evac` (a grown nursery kept warm, with no unspill, while `acr_nur_grown <=
     acr_nur_budget`) and the automatic growth policy past 64 KiB (`rt_acr_nursery_auto`: live
     actors x target <= 4 MiB, or survivors >= 1/16 of the nursery within that budget) are not
     separate choices here: retention parks with an external nursery and no compact detach,
     the state `parkEvacStep` reaches when unspill cannot empty the nursery, and the policy
     only picks a size `growNextSize` already bounds, so the VMA, unmap and teardown
     invariants cover both, while the compact-detach eligibility results speak only of
     nurseries that never grew.
   - Pillar 2 models arbitrary interleavings of `N` accepters (`Nat`), kernel listen queue
     `backlog`, Linux `EPOLLET` edge delivery (new arrival on linked fd or `EPOLL_CTL_ADD` on
     non-empty backlog), shard-lock atomic sections (`dispatch`, `waitPark`), and exact 32-bit
     `epp` arithmetic with sticky bit 31. No-lost-wakeup assumes fewer than `2^31` dispatches
     occur within the tracked window (`epochBumps - sampleBump < 2^31` per step, or
     `epochBumps < 2^31` globally), matching the 31-bit counter width in `acr_reactor_fdst`.
     The `fd >= 65536` (`tok = 0`) opt-out in `src/xa_acr_reactor_net.aln:896`, `io_uring`
     multishot accept, fd close/re-home generations, and timer deadlines are abstracted.
   - Pillar 3 models byte arrays as `List Nat` (octet values `< 256`), exact RFC 9000 varint
     decoding up to the `2^60 - 1` fixnum ceiling, exact `scan-chunk` / `request-frame-code` /
     `read-response` / `finish-response` branching, and QUIC stream/flow state transitions for
     `abort-stream`, `stream-rx-step`, `stream-reset-step`, and `consume-credit`. On
     `streamRxStep`'s out-of-order path, reassembly is abstracted (`rxOff` stays fixed and
     `rxChunksEmpty := false`, whereas live `reasm-insert` can advance `rx-off`). QPACK
     dynamic-table decoding, UDP packetization, and loss recovery are abstracted. -/

/-- Point update on a function (shared across pillars). -/
def upd {α : Type} {β : Type} [DecidableEq α] (f : α → β) (a : α) (b : β) : α → β :=
  fun x => if x = a then b else f x

/-- Reading the updated point returns the new value. -/
theorem upd_same {α β : Type} [DecidableEq α] (f : α → β) (a : α) (b : β) : upd f a b a = b := by
  simp [upd]

/-- Reading any distinct point returns the old value. -/
theorem upd_other {α β : Type} [DecidableEq α] (f : α → β) {a x : α} (b : β) (h : x ≠ a) :
    upd f a b x = f x := by
  simp [upd, h]

/-- Updating the same key twice overwrites the first update. -/
theorem upd_upd {α β : Type} [DecidableEq α] (f : α → β) (a : α) (b c : β) :
    upd (upd f a b) a c = upd f a c := by
  funext x
  by_cases hx : x = a <;> simp [upd, hx]

/-- Updating a key with its current value is a no-op. -/
theorem upd_self {α β : Type} [DecidableEq α] (f : α → β) (a : α) :
    upd f a (f a) = f := by
  funext x
  by_cases hx : x = a <;> simp [upd, hx]

/-- Non-membership in a list is preserved by prepending a distinct element. -/
theorem not_mem_cons_of_ne {α : Type} {a b : α} {xs : List α} (hne : a ≠ b) (h : a ∉ xs) :
    a ∉ b :: xs := by
  intro hm
  cases hm with
  | head => exact hne rfl
  | tail _ ht => exact h ht

/-- Strict upper bound on all elements implies non-membership of the bound itself. -/
theorem not_mem_of_forall_lt {n : Nat} {xs : List Nat} (h : ∀ x ∈ xs, x < n) : n ∉ xs := by
  intro hm
  have hlt := h n hm
  omega

-- ============================================================================
-- PILLAR 1: Wave 13D Adaptive Slab-Actor Nursery Safety
-- ============================================================================

namespace AdaptiveNurserySafety

/-- Default slab nursery base size (`ALIEN_ACR_NURSERY_KB=16`, 16 KiB). -/
def baseDefault : Nat := 16384

/-- Hard upper bound on adaptive nursery size (`ALIEN_ACR_NURSERY_MAX` max, 256 KiB). -/
def hardNurseryCap : Nat := 262144

/-- Upper bound on `maj_req` that triggers `xa-air-rt-w1s-acr-grow-young` (128 KiB). -/
def majReqGrowCap : Nat := 131072

/-- Maximum nursery bytes allowed for no-old-gen stack-scratch `rt_acr_park_evac` (1 KiB). -/
def parkEvacNoOldMaxUsed : Nat := 1024

/-- Round down to a multiple of 16,384, matching `(and cap -16384)` in `xa_acr_runtime_sched.aln:1568`. -/
def roundDown16K (n : Nat) : Nat := (n / 16384) * 16384

/-- `roundDown16K n` never exceeds `n`. -/
theorem roundDown16K_le (n : Nat) : roundDown16K n ≤ n := by
  unfold roundDown16K
  omega

/-- `roundDown16K n` is always a multiple of 16,384. -/
theorem roundDown16K_mod (n : Nat) : roundDown16K n % 16384 = 0 := by
  unfold roundDown16K
  omega

/-- `roundDown16K` is monotone. -/
theorem roundDown16K_mono {a b : Nat} (h : a ≤ b) : roundDown16K a ≤ roundDown16K b := by
  unfold roundDown16K
  omega

/-- `roundDown16K` is idempotent. -/
theorem roundDown16K_idemp (n : Nat) : roundDown16K (roundDown16K n) = roundDown16K n := by
  unfold roundDown16K
  omega

/-- Static runtime configuration governing adaptive nursery growth. -/
structure NurseryCfg where
  slabEnabled : Bool
  sandboxMode : Nat
  baseSize : Nat
  envMax : Nat
  mainNurserySize : Nat
  workerAttached : Bool
  hasActorStack : Bool
  deriving DecidableEq, Repr

/-- Default slab-enabled configuration (`base = 16 KiB`, `cap = 256 KiB`, no sandbox). -/
def defaultCfg : NurseryCfg :=
  { slabEnabled := true
    sandboxMode := 0
    baseSize := baseDefault
    envMax := hardNurseryCap
    mainNurserySize := 0
    workerAttached := true
    hasActorStack := true }

/-- Effective `acr_nursery_max` published at startup (`src/xa_acr_runtime_sched.aln:1565-1568`). -/
def effectiveCap (cfg : NurseryCfg) : Nat :=
  if !cfg.slabEnabled then 0
  else
    let rawMax := if cfg.envMax ≤ hardNurseryCap then cfg.envMax else hardNurseryCap
    let clamped := if cfg.mainNurserySize > 0 && cfg.mainNurserySize < rawMax
                   then cfg.mainNurserySize else rawMax
    roundDown16K clamped

/-- `effectiveCap` is always at most 262,144 (256 KiB). -/
theorem effectiveCap_le_hardCap (cfg : NurseryCfg) : effectiveCap cfg ≤ hardNurseryCap := by
  unfold effectiveCap hardNurseryCap
  split
  · omega
  · dsimp only
    have hraw : (if cfg.envMax ≤ 262144 then cfg.envMax else 262144) ≤ 262144 := by
      split <;> omega
    have hcl : (if (decide (cfg.mainNurserySize > 0) &&
        decide (cfg.mainNurserySize < if cfg.envMax ≤ 262144 then cfg.envMax else 262144)) = true
        then cfg.mainNurserySize
        else if cfg.envMax ≤ 262144 then cfg.envMax else 262144) ≤ 262144 := by
      by_cases hm : (decide (cfg.mainNurserySize > 0) &&
          decide (cfg.mainNurserySize < if cfg.envMax ≤ 262144 then cfg.envMax else 262144)) = true
      · simp only [hm, ↓reduceIte]
        simp only [Bool.and_eq_true, decide_eq_true_eq] at hm
        omega
      · simp only [hm, Bool.false_eq_true, ↓reduceIte]
        exact hraw
    exact Nat.le_trans (roundDown16K_le _) hcl

/-- `ALIEN_ACR_SLAB=0` disables adaptive nursery growth by setting `acr_nursery_max = 0`. -/
theorem effectiveCap_zero_of_slab_disabled (cfg : NurseryCfg) (h : cfg.slabEnabled = false) :
    effectiveCap cfg = 0 := by
  simp [effectiveCap, h]

/-- `effectiveCap` is always aligned to 16 KiB. -/
theorem effectiveCap_mod_16K (cfg : NurseryCfg) : effectiveCap cfg % 16384 = 0 := by
  unfold effectiveCap
  split
  · simp
  · exact roundDown16K_mod _

/-- When `mainNurserySize > 0`, `effectiveCap` never exceeds `mainNurserySize`. -/
theorem effectiveCap_le_mainNursery (cfg : NurseryCfg) (h : cfg.mainNurserySize > 0) :
    effectiveCap cfg ≤ cfg.mainNurserySize := by
  unfold effectiveCap
  split
  · omega
  · dsimp only
    have hcl : (if (decide (cfg.mainNurserySize > 0) &&
        decide (cfg.mainNurserySize < if cfg.envMax ≤ hardNurseryCap then cfg.envMax else hardNurseryCap)) = true
        then cfg.mainNurserySize
        else if cfg.envMax ≤ hardNurseryCap then cfg.envMax else hardNurseryCap) ≤ cfg.mainNurserySize := by
      by_cases hm : (decide (cfg.mainNurserySize > 0) &&
          decide (cfg.mainNurserySize < if cfg.envMax ≤ hardNurseryCap then cfg.envMax else hardNurseryCap)) = true
      · simp only [hm, ↓reduceIte]; exact Nat.le_refl _
      · simp only [hm, Bool.false_eq_true, ↓reduceIte]
        simp only [Bool.and_eq_true, decide_eq_true_eq] at hm
        omega
    exact Nat.le_trans (roundDown16K_le _) hcl

/-- Default configuration computes `effectiveCap defaultCfg = 262144`. -/
theorem effectiveCap_default : effectiveCap defaultCfg = 262144 := by
  decide

/-- Well-formedness predicate for a nursery configuration (`baseSize ≥ 16384`). -/
def CfgOk (cfg : NurseryCfg) : Prop :=
  cfg.baseSize ≥ baseDefault

/-- Default configuration satisfies `CfgOk`. -/
theorem defaultCfg_ok : CfgOk defaultCfg := by
  unfold CfgOk defaultCfg baseDefault
  exact Nat.le_refl 16384

/-- Live actor nursery and VMA-accounting state. -/
structure NurserySt where
  exited : Bool
  parked : Bool
  nsIsExt : Bool
  nsVmaId : Nat
  nextVmaId : Nat
  nsSize : Nat
  used : Nat
  remsetCount : Nat
  gcBytesAlloc : Nat
  hasOldGen : Bool
  preemptSuppress : Nat
  compactDetached : Bool
  liveExtVmas : List Nat
  unmappedSet : List Nat
  doubleUnmapCount : Nat
  madviseCount : Nat
  deriving DecidableEq, Repr

/-- Fresh slab actor starting on its embedded in-slot canonical nursery `cns`. -/
def NurserySt.init (cfg : NurseryCfg) : NurserySt :=
  { exited := false
    parked := false
    nsIsExt := false
    nsVmaId := 0
    nextVmaId := 1
    nsSize := cfg.baseSize
    used := 0
    remsetCount := 0
    gcBytesAlloc := 0
    hasOldGen := false
    preemptSuppress := 0
    compactDetached := false
    liveExtVmas := []
    unmappedSet := []
    doubleUnmapCount := 0
    madviseCount := 0 }

/-- Unmap an external VMA id, tracking `liveExtVmas`, `unmappedSet`, and any double-`munmap`. -/
def unmapExtVma (st : NurserySt) (vid : Nat) : NurserySt :=
  let isDouble := st.unmappedSet.contains vid || !st.liveExtVmas.contains vid
  { st with
    liveExtVmas := st.liveExtVmas.filter (fun x => x != vid)
    unmappedSet := vid :: st.unmappedSet
    doubleUnmapCount := if isDouble then st.doubleUnmapCount + 1 else st.doubleUnmapCount }

/-- Unsandboxed trap modes allowed to grow an ACR slab nursery: normal (`0`) and `xa-try` / `--lib`
    contained trap mode (`3`). Tier-1 sandboxes (`1`, `2`) are never allowed to grow. -/
def sandboxAllowsGrow (mode : Nat) : Bool :=
  mode == 0 || mode == 3

/-- Power-of-2 doubling loop matching `rt_acr_nursery_grow` (`src/xa_acr_runtime.aln`): starts at
    `target = size * 2` and doubles while `target < need2 ∧ target < cap`, then clamps to `cap`.
    Fuel 5 covers `16384 * 2^5 = 524288 > 262144 = hardNurseryCap`. -/
def growTargetLoop (target need2 cap : Nat) : Nat → Nat
  | 0 => if target > cap then cap else target
  | fuel + 1 =>
    if target < need2 && target < cap then
      growTargetLoop (target * 2) need2 cap fuel
    else if target > cap then cap else target

/-- `growTargetLoop` never exceeds `cap`. -/
theorem growTargetLoop_le_cap (target need2 cap fuel : Nat) :
    growTargetLoop target need2 cap fuel ≤ cap := by
  induction fuel generalizing target with
  | zero =>
    unfold growTargetLoop
    split <;> omega
  | succ f ih =>
    unfold growTargetLoop
    split
    · exact ih (target * 2)
    · split <;> omega

/-- `growTargetLoop` stays strictly above `size` when `target > size` and `size < cap`. -/
theorem growTargetLoop_gt {size target need2 cap fuel : Nat}
    (hgt : size < target) (hlt : size < cap) :
    size < growTargetLoop target need2 cap fuel := by
  induction fuel generalizing target with
  | zero =>
    unfold growTargetLoop
    split <;> omega
  | succ f ih =>
    unfold growTargetLoop
    split
    · exact ih (by omega)
    · split <;> omega

/-- Next nursery size computed by `rt_acr_nursery_grow` for medium request `want` (0 on ordinary GCs). -/
def growNextSizeFor (cfg : NurseryCfg) (size want : Nat) : Nat :=
  growTargetLoop (size * 2) (want * 2) (effectiveCap cfg) 5

/-- Next nursery size computed by `rt_acr_nursery_grow` on an ordinary GC (`want = 0`). -/
def growNextSize (cfg : NurseryCfg) (size : Nat) : Nat :=
  growNextSizeFor cfg size 0

/-- `growNextSizeFor` is strictly larger than `size` whenever `size < effectiveCap cfg` and `size > 0`. -/
theorem growNextSizeFor_gt {cfg : NurseryCfg} {size want : Nat} (hpos : size > 0)
    (hlt : size < effectiveCap cfg) : size < growNextSizeFor cfg size want := by
  unfold growNextSizeFor
  exact growTargetLoop_gt (by omega) hlt

/-- `growNextSize` is strictly larger than `size` whenever `size < effectiveCap cfg` and `size > 0`. -/
theorem growNextSize_gt {cfg : NurseryCfg} {size : Nat} (hpos : size > 0)
    (hlt : size < effectiveCap cfg) : size < growNextSize cfg size :=
  growNextSizeFor_gt hpos hlt

/-- `growNextSizeFor` never exceeds `effectiveCap cfg`. -/
theorem growNextSizeFor_le_cap (cfg : NurseryCfg) (size want : Nat) :
    growNextSizeFor cfg size want ≤ effectiveCap cfg :=
  growTargetLoop_le_cap (size * 2) (want * 2) (effectiveCap cfg) 5

/-- `growNextSize` never exceeds `effectiveCap cfg`. -/
theorem growNextSize_le_cap (cfg : NurseryCfg) (size : Nat) :
    growNextSize cfg size ≤ effectiveCap cfg :=
  growNextSizeFor_le_cap cfg size 0

/-- Power-of-2 membership for the default 16 KiB .. 256 KiB adaptive ladder. -/
def IsPow2Ladder (sz : Nat) : Prop :=
  sz = 16384 ∨ sz = 32768 ∨ sz = 65536 ∨ sz = 131072 ∨ sz = 262144

/-- Helper: `growTargetLoop` on any ladder value with `cap = 262144` stays on the ladder for any `need2`. -/
theorem growTargetLoop_pow2_ladder {target need2 fuel : Nat}
    (ht : target = 32768 ∨ target = 65536 ∨ target = 131072 ∨ target = 262144 ∨ target = 524288) :
    IsPow2Ladder (growTargetLoop target need2 262144 fuel) := by
  induction fuel generalizing target with
  | zero =>
    unfold growTargetLoop IsPow2Ladder
    rcases ht with rfl | rfl | rfl | rfl | rfl <;> decide
  | succ f ih =>
    unfold growTargetLoop
    by_cases hcond : (decide (target < need2) && decide (target < 262144)) = true
    · simp only [hcond, ↓reduceIte]
      simp only [Bool.and_eq_true, decide_eq_true_eq] at hcond
      rcases ht with rfl | rfl | rfl | rfl | rfl
      · exact ih (Or.inr (Or.inl rfl))
      · exact ih (Or.inr (Or.inr (Or.inl rfl)))
      · exact ih (Or.inr (Or.inr (Or.inr (Or.inl rfl))))
      · omega
      · omega
    · simp only [hcond, Bool.false_eq_true, ↓reduceIte]
      unfold IsPow2Ladder
      rcases ht with rfl | rfl | rfl | rfl | rfl <;> decide

/-- Direct power-of-2 jump for any `want` inside the 16 KiB .. 256 KiB ladder stays on the ladder. -/
theorem growNextSizeFor_pow2_ladder {cfg : NurseryCfg} (hcap : effectiveCap cfg = 262144)
    {sz want : Nat} (hlad : IsPow2Ladder sz) : IsPow2Ladder (growNextSizeFor cfg sz want) := by
  unfold growNextSizeFor
  rw [hcap]
  rcases hlad with rfl | rfl | rfl | rfl | rfl
  · exact growTargetLoop_pow2_ladder (Or.inl rfl)
  · exact growTargetLoop_pow2_ladder (Or.inr (Or.inl rfl))
  · exact growTargetLoop_pow2_ladder (Or.inr (Or.inr (Or.inl rfl)))
  · exact growTargetLoop_pow2_ladder (Or.inr (Or.inr (Or.inr (Or.inl rfl))))
  · exact growTargetLoop_pow2_ladder (Or.inr (Or.inr (Or.inr (Or.inr rfl))))

/-- Doubling inside the 16 KiB .. 256 KiB ladder stays on the ladder. -/
theorem growNextSize_pow2_ladder {cfg : NurseryCfg} (hcap : effectiveCap cfg = 262144)
    {sz : Nat} (hlad : IsPow2Ladder sz) : IsPow2Ladder (growNextSize cfg sz) :=
  growNextSizeFor_pow2_ladder hcap hlad

/-- Helper: `growTargetLoop` reaches at least `need2` whenever `need2 ≤ cap` and `target * 2^fuel ≥ need2`. -/
theorem growTargetLoop_ge_need2 {target need2 cap fuel : Nat}
    (hfit : need2 ≤ cap) (hreach : need2 ≤ target * (2 ^ fuel)) :
    need2 ≤ growTargetLoop target need2 cap fuel := by
  induction fuel generalizing target with
  | zero =>
    unfold growTargetLoop
    simp only [Nat.pow_zero, Nat.mul_one] at hreach
    split <;> omega
  | succ f ih =>
    unfold growTargetLoop
    by_cases hcond : (decide (target < need2) && decide (target < cap)) = true
    · simp only [hcond, ↓reduceIte]
      have hreach' : need2 ≤ (target * 2) * (2 ^ f) := by
        rw [Nat.mul_assoc, ← Nat.pow_succ']
        exact hreach
      exact ih hreach'
    · simp only [hcond, Bool.false_eq_true, ↓reduceIte]
      have hnot : ¬ (target < need2 ∧ target < cap) := by
        intro ⟨h1, h2⟩
        have ht : (decide (target < need2) && decide (target < cap)) = true := by simp [h1, h2]
        exact hcond ht
      split <;> omega

/-- Any medium allocation with `want * 2 ≤ effectiveCap cfg` on a `size ≥ 16384` nursery jumps in ONE step
    to `growNextSizeFor cfg size want ≥ want * 2` (so `want ≤ next / 2`, ending old-gen bypass). -/
theorem growNextSizeFor_covers_medium {cfg : NurseryCfg} {size want : Nat}
    (hsz : size ≥ 16384) (hfit : want * 2 ≤ effectiveCap cfg) :
    want * 2 ≤ growNextSizeFor cfg size want := by
  have hcap : effectiveCap cfg ≤ 262144 := effectiveCap_le_hardCap cfg
  unfold growNextSizeFor
  exact growTargetLoop_ge_need2 hfit (by have : 2 ^ 5 = 32 := rfl; rw [this]; omega)

/-- Exact guard condition of `rt_acr_nursery_grow` (`src/xa_acr_runtime.aln`): allows unsandboxed normal
    mode (`0`) and `xa-try` / `--lib` contained trap mode (`3`), and skips the `4 * nsSize` churn gate
    when a medium request (`want ≠ 0`) explicitly exceeds `nsSize / 2`. -/
def growGuardOk (cfg : NurseryCfg) (st : NurserySt) (want : Nat := 0) : Bool :=
  !st.exited &&
  st.preemptSuppress == 0 &&
  st.nsSize ≥ cfg.baseSize &&
  st.nsSize < effectiveCap cfg &&
  (want != 0 || st.gcBytesAlloc ≥ 4 * st.nsSize) &&
  sandboxAllowsGrow cfg.sandboxMode &&
  cfg.workerAttached &&
  cfg.hasActorStack

/-- `growGuardOk` is false whenever `preemptSuppress ≠ 0` (`TC+122904 != 0`). -/
theorem growGuardOk_false_of_suppress (cfg : NurseryCfg) (st : NurserySt) (want : Nat := 0)
    (h : st.preemptSuppress ≠ 0) : growGuardOk cfg st want = false := by
  unfold growGuardOk
  have hbeq : (st.preemptSuppress == 0) = false := by simp [h]
  simp [hbeq]

/-- `growGuardOk` is false whenever `slabEnabled = false` (`SLAB=0`). -/
theorem growGuardOk_false_of_slab_disabled (cfg : NurseryCfg) (st : NurserySt) (want : Nat := 0)
    (h : cfg.slabEnabled = false) : growGuardOk cfg st want = false := by
  unfold growGuardOk
  rw [effectiveCap_zero_of_slab_disabled cfg h]
  simp

/-- `growGuardOk` is false whenever `sandboxMode` is a Tier-1 sandbox (`sandboxMode ≠ 0 ∧ sandboxMode ≠ 3`). -/
theorem growGuardOk_false_of_sandbox (cfg : NurseryCfg) (st : NurserySt) (want : Nat := 0)
    (h : cfg.sandboxMode ≠ 0 ∧ cfg.sandboxMode ≠ 3) : growGuardOk cfg st want = false := by
  unfold growGuardOk sandboxAllowsGrow
  have h0 : (cfg.sandboxMode == 0) = false := by simp [h.1]
  have h3 : (cfg.sandboxMode == 3) = false := by simp [h.2]
  simp [h0, h3]

/-- `growGuardOk` is false once `nsSize ≥ effectiveCap cfg`. -/
theorem growGuardOk_false_of_at_cap (cfg : NurseryCfg) (st : NurserySt) (want : Nat := 0)
    (h : st.nsSize ≥ effectiveCap cfg) : growGuardOk cfg st want = false := by
  unfold growGuardOk
  have hlt : ¬ (st.nsSize < effectiveCap cfg) := by omega
  simp [hlt]

/-- `rt_acr_nursery_grow` transition (`src/xa_acr_runtime.aln`) for request size `want` (0 on ordinary GCs). -/
def nurseryGrowStep (cfg : NurseryCfg) (st : NurserySt) (mmapOk : Bool) (want : Nat := 0) : NurserySt :=
  if !growGuardOk cfg st want || !mmapOk then st
  else
    let nextSz := growNextSizeFor cfg st.nsSize want
    let newId := st.nextVmaId
    let st1 := if st.nsIsExt then unmapExtVma st st.nsVmaId
               else { st with madviseCount := st.madviseCount + 1 }
    { st1 with
      nsIsExt := true
      nsVmaId := newId
      nextVmaId := newId + 1
      nsSize := nextSz
      liveExtVmas := newId :: st1.liveExtVmas }

/-- `xa-air-rt-w1s-acr-grow-young` trigger (`src/xa_air_rt_w1_sys_gc_b.aln`). -/
def growYoungTrigger (st : NurserySt) (altS : Nat) (majReq : Nat) : Bool :=
  altS == 0 &&
  st.nsSize ≥ 16384 &&
  (st.used ≥ st.nsSize / 2 || (majReq ≥ st.nsSize / 2 && majReq ≤ majReqGrowCap))

/-- `growYoungTrigger` is false when `altS ≠ 0` (old-alt ring active). -/
theorem growYoungTrigger_false_of_altS (st : NurserySt) {altS majReq : Nat} (h : altS ≠ 0) :
    growYoungTrigger st altS majReq = false := by
  unfold growYoungTrigger
  have hbeq : (altS == 0) = false := by simp [h]
  simp [hbeq]

/-- `growYoungTrigger` is false when `used ≤ 1024`, `nsSize ≥ 16384`, and `majReq = 0`
    (the no-old-gen stack-scratch branch of `rt_acr_park_evac`). -/
theorem growYoungTrigger_false_of_small_used (st : NurserySt) (altS : Nat)
    (hsz : st.nsSize ≥ 16384) (hused : st.used ≤ parkEvacNoOldMaxUsed) :
    growYoungTrigger st altS 0 = false := by
  unfold growYoungTrigger parkEvacNoOldMaxUsed at *
  have h1 : ¬ (st.used ≥ st.nsSize / 2) := by omega
  have h2 : ¬ (0 ≥ st.nsSize / 2) := by omega
  simp [h1, h2]

/-- `xa-air-rt-w1s-acr-grow-young` step (`src/xa_air_rt_w1_sys_gc_b.aln`): forwards `want = majReq`
    when `majReq ∈ [nsSize / 2, majReqGrowCap]` (0 otherwise) to `nurseryGrowStep`. -/
def growYoungStep (cfg : NurseryCfg) (st : NurserySt) (altS : Nat) (majReq : Nat)
    (mmapOk : Bool) : NurserySt :=
  let want := if majReq ≥ st.nsSize / 2 && majReq ≤ majReqGrowCap then majReq else 0
  if growYoungTrigger st altS majReq then nurseryGrowStep cfg st mmapOk want else st

/-- One minor or major GC cycle (`rt_gc_entry` followed by `xa-air-rt-w1s-acr-grow-young`). -/
def gcEntryStep (cfg : NurseryCfg) (st : NurserySt) (altS : Nat) (majReq : Nat)
    (mmapOk : Bool) : NurserySt :=
  if st.exited then st
  else
    let st1 := growYoungStep cfg st altS majReq mmapOk
    { st1 with used := 0, remsetCount := 0 }

/-- `rt_acr_nursery_unspill` (`src/xa_acr_runtime.aln:637-652`). -/
def nurseryUnspillStep (cfg : NurseryCfg) (st : NurserySt) (mmapOk : Bool) : NurserySt :=
  if st.exited || !st.nsIsExt then st
  else
    let st1 :=
      if st.used != 0 || st.remsetCount != 0 then
        let sSup := { st with preemptSuppress := 1 }
        let sGc := gcEntryStep cfg sSup 0 0 mmapOk
        { sGc with preemptSuppress := 0 }
      else st
    if !st1.nsIsExt || st1.used != 0 || st1.remsetCount != 0 then st1
    else
      let st2 := unmapExtVma st1 st1.nsVmaId
      { st2 with
        nsIsExt := false
        nsVmaId := 0
        nsSize := cfg.baseSize
        used := 0 }

/-- Live `rt_acr_park_evac` (`src/xa_acr_runtime.aln:677-783`, including `TC+122904 = 1..0` at :732-734). -/
def parkEvacStep (cfg : NurseryCfg) (st : NurserySt) (mmapOk : Bool) : NurserySt :=
  if st.exited || st.parked || !cfg.slabEnabled || st.preemptSuppress != 0 then st
  else
    let st1 := if st.nsIsExt then nurseryUnspillStep cfg st mmapOk else st
    if st1.nsIsExt || st1.nsSize != cfg.baseSize then
      { st1 with parked := true, compactDetached := false }
    else if !st1.hasOldGen && (st1.used > parkEvacNoOldMaxUsed || st1.remsetCount != 0) then
      { st1 with parked := true, compactDetached := false }
    else
      let st2 :=
        if st1.used > 0 || st1.remsetCount != 0 then
          if st1.hasOldGen then
            let sSup := { st1 with preemptSuppress := 1 }
            let sGc := gcEntryStep cfg sSup 0 0 mmapOk
            { sGc with preemptSuppress := 0 }
          else
            gcEntryStep cfg st1 0 0 mmapOk
        else st1
      let canDetach := !st2.nsIsExt && st2.used == 0 && st2.remsetCount == 0
      { st2 with parked := true, compactDetached := canDetach }

/-- EXPLICIT MUTATED NEGATIVE CONTROL (pre-R2 bug): identical to `parkEvacStep` except it omits
    setting `TC+122904 = 1` around `rt_gc_entry` on the `hasOldGen` branch
    (`src/xa_acr_runtime.aln:732-734`). -/
def parkEvacWithoutSuppress (cfg : NurseryCfg) (st : NurserySt) (mmapOk : Bool) : NurserySt :=
  if st.exited || st.parked || !cfg.slabEnabled || st.preemptSuppress != 0 then st
  else
    let st1 := if st.nsIsExt then nurseryUnspillStep cfg st mmapOk else st
    if st1.nsIsExt || st1.nsSize != cfg.baseSize then
      { st1 with parked := true, compactDetached := false }
    else if !st1.hasOldGen && (st1.used > parkEvacNoOldMaxUsed || st1.remsetCount != 0) then
      { st1 with parked := true, compactDetached := false }
    else
      let st2 :=
        if st1.used > 0 || st1.remsetCount != 0 then
          gcEntryStep cfg st1 0 0 mmapOk
        else st1
      let canDetach := !st2.nsIsExt && st2.used == 0 && st2.remsetCount == 0
      { st2 with parked := true, compactDetached := canDetach }

/-- Wake and reattach a parked green actor (`rt_acr_park_restore`, `src/xa_acr_runtime.aln:791`). -/
def wakeReattachStep (st : NurserySt) : NurserySt :=
  if st.exited then st else { st with parked := false, compactDetached := false }

/-- Young allocation step while actor is running (optionally creating old gen / remset entry). -/
def allocStep (st : NurserySt) (bytes : Nat) (makeOld : Bool) (addRem : Bool) : NurserySt :=
  if st.exited || st.parked then st
  else
    let newUsed := if st.used + bytes ≤ st.nsSize then st.used + bytes else st.nsSize
    { st with
      used := newUsed
      gcBytesAlloc := st.gcBytesAlloc + bytes
      hasOldGen := st.hasOldGen || makeOld
      remsetCount := if addRem then st.remsetCount + 1 else st.remsetCount }

/-- `rt_acr_actor_finish` teardown (`src/xa_acr_runtime_sched.aln:1776-1870`). -/
def actorFinishStep (st : NurserySt) : NurserySt :=
  if st.exited then st
  else
    let st1 := { st with preemptSuppress := 1 }
    let st2 := if st1.nsIsExt && st1.nsSize > 0 then unmapExtVma st1 st1.nsVmaId else st1
    { st2 with
      exited := true
      parked := false
      nsIsExt := false
      nsVmaId := 0
      nsSize := 0
      used := 0
      remsetCount := 0
      hasOldGen := false
      compactDetached := false }

/-- `rt_acr_actor_catch` OOM unwind (`src/xa_acr_runtime_sched.aln:1627-1672`):
    increments `TC+122904`, runs `rt_acr_reclaim_heap_keep_rb` (leaving any grown nursery whole
    for `rt_acr_actor_finish`, :1620), resets `TC+122904 = 0` (:1670), and calls
    `rt_acr_actor_finish` (:1671). -/
def actorCatchStep (st : NurserySt) : NurserySt :=
  if st.exited then st
  else
    let st1 := { st with
      preemptSuppress := st.preemptSuppress + 1
      hasOldGen := false
      remsetCount := 0
      used := 0 }
    let st2 := { st1 with preemptSuppress := 0 }
    actorFinishStep st2

/-- Intermediate pre-finish state of `rt_acr_actor_catch` at line `:1670` right after resetting
    `TC+122904 = 0` and before calling `rt_acr_actor_finish`. -/
def actorCatchPreFinish (st : NurserySt) : NurserySt :=
  if st.exited then st
  else
    { st with
      preemptSuppress := 0
      hasOldGen := false
      remsetCount := 0
      used := 0 }

/-- `actorCatchStep` equals `actorFinishStep (actorCatchPreFinish st)`. -/
theorem actorCatchStep_eq_finish_pre (st : NurserySt) :
    actorCatchStep st = actorFinishStep (actorCatchPreFinish st) := by
  unfold actorCatchStep actorCatchPreFinish
  cases hex : st.exited
  · simp
  · simp [actorFinishStep, hex]

/-- Interleaved actor nursery actions. -/
inductive NurseryAct where
  | alloc (bytes : Nat) (makeOld : Bool) (addRem : Bool)
  | minorGc (altS : Nat) (mmapOk : Bool)
  | majorGc (altS : Nat) (majReq : Nat) (mmapOk : Bool)
  | parkEvac (mmapOk : Bool)
  | wakeReattach
  | finish
  | oomCatch
  | oomCatchMidSuppress
  deriving DecidableEq, Repr

/-- Single-step transition semantics over `NurseryAct`. -/
def nurseryStep (cfg : NurseryCfg) (st : NurserySt) (act : NurseryAct) : NurserySt :=
  match act with
  | .alloc b mo ar => allocStep st b mo ar
  | .minorGc altS ok => if st.parked then st else gcEntryStep cfg st altS 0 ok
  | .majorGc altS req ok => if st.parked then st else gcEntryStep cfg st altS req ok
  | .parkEvac ok => parkEvacStep cfg st ok
  | .wakeReattach => wakeReattachStep st
  | .finish => actorFinishStep st
  | .oomCatch => actorCatchStep st
  | .oomCatchMidSuppress =>
    if st.exited then st else actorCatchStep { st with preemptSuppress := 1 }

/-- Execute a finite trace of nursery actions. -/
def runNursery (cfg : NurseryCfg) (st : NurserySt) (acts : List NurseryAct) : NurserySt :=
  acts.foldl (nurseryStep cfg) st

/-- Core VMA/heap structural invariant (also valid mid-suppression before `rt_acr_actor_catch`). -/
structure VmaCoreInv (cfg : NurseryCfg) (st : NurserySt) : Prop where
  nextIdPos : st.nextVmaId ≥ 1
  exitedClean : st.exited = true →
    st.nsIsExt = false ∧ st.nsVmaId = 0 ∧ st.nsSize = 0 ∧ st.liveExtVmas = [] ∧
    st.parked = false ∧ st.compactDetached = false
  inSlotClean : st.exited = false → st.nsIsExt = false →
    st.nsVmaId = 0 ∧ st.nsSize = cfg.baseSize ∧ st.liveExtVmas = []
  extClean : st.exited = false → st.nsIsExt = true →
    st.nsVmaId ≥ 1 ∧ st.nsVmaId < st.nextVmaId ∧ st.liveExtVmas = [st.nsVmaId] ∧
    cfg.baseSize ≤ st.nsSize ∧ st.nsSize ≤ effectiveCap cfg ∧
    cfg.slabEnabled = true ∧ (cfg.sandboxMode = 0 ∨ cfg.sandboxMode = 3) ∧ st.nsVmaId ∉ st.unmappedSet
  unmappedBounds : ∀ x ∈ st.unmappedSet, 1 ≤ x ∧ x < st.nextVmaId
  unmappedNodup : st.unmappedSet.Nodup
  zeroDoubleUnmap : st.doubleUnmapCount = 0
  compactRequiresInSlot : st.compactDetached = true →
    st.parked = true ∧ st.nsIsExt = false ∧ st.liveExtVmas = []

/-- Full inductive nursery invariant between top-level actor steps. -/
structure NurseryInv (cfg : NurseryCfg) (st : NurserySt) : Prop where
  core : VmaCoreInv cfg st
  suppressClean : st.exited = false → st.preemptSuppress = 0

/-- Helper: unmapping a live, not-yet-unmapped VMA produces `doubleUnmapCount = st.doubleUnmapCount`. -/
theorem unmapExtVma_doubleCount_eq (st : NurserySt) (vid : Nat)
    (hnotUnmap : vid ∉ st.unmappedSet) (hlive : st.liveExtVmas = [vid]) :
    (unmapExtVma st vid).doubleUnmapCount = st.doubleUnmapCount ∧
    (unmapExtVma st vid).liveExtVmas = [] ∧
    (unmapExtVma st vid).unmappedSet = vid :: st.unmappedSet := by
  unfold unmapExtVma
  have h3 : st.liveExtVmas.filter (fun x => x != vid) = [] := by simp [hlive]
  refine ⟨?_, h3, rfl⟩
  dsimp only
  simp [hnotUnmap, hlive]

/-- Helper: updating only `preemptSuppress`, `used`, `remsetCount`, or `hasOldGen` preserves `VmaCoreInv`. -/
theorem vmaCoreInv_of_fields (cfg : NurseryCfg) (s1 s2 : NurserySt)
    (hinv : VmaCoreInv cfg s1)
    (h1 : s2.exited = s1.exited) (h2 : s2.parked = s1.parked)
    (h3 : s2.nsIsExt = s1.nsIsExt) (h4 : s2.nsVmaId = s1.nsVmaId)
    (h5 : s2.nextVmaId = s1.nextVmaId) (h6 : s2.nsSize = s1.nsSize)
    (h7 : s2.compactDetached = s1.compactDetached)
    (h8 : s2.liveExtVmas = s1.liveExtVmas) (h9 : s2.unmappedSet = s1.unmappedSet)
    (h10 : s2.doubleUnmapCount = s1.doubleUnmapCount) :
    VmaCoreInv cfg s2 := by
  refine ⟨?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_⟩
  · rw [h5]; exact hinv.nextIdPos
  · rw [h1, h3, h4, h6, h8, h2, h7]; exact hinv.exitedClean
  · rw [h1, h3, h4, h6, h8]; exact hinv.inSlotClean
  · rw [h1, h3, h4, h5, h8, h6, h9]; exact hinv.extClean
  · rw [h9, h5]; exact hinv.unmappedBounds
  · rw [h9]; exact hinv.unmappedNodup
  · rw [h10]; exact hinv.zeroDoubleUnmap
  · rw [h7, h2, h3, h8]; exact hinv.compactRequiresInSlot

/-- Initial state satisfies `VmaCoreInv`. -/
theorem init_vmaCoreInv (cfg : NurseryCfg) : VmaCoreInv cfg (NurserySt.init cfg) := by
  refine ⟨Nat.le_refl 1, ?_, ?_, ?_, ?_, ?_, rfl, ?_⟩
  · intro h; simp [NurserySt.init] at h
  · intro _ _; simp [NurserySt.init]
  · intro _ h; simp [NurserySt.init] at h
  · intro x hx; simp [NurserySt.init] at hx
  · simp [NurserySt.init]
  · intro h; simp [NurserySt.init] at h

/-- Initial state satisfies `NurseryInv`. -/
theorem init_nurseryInv (cfg : NurseryCfg) : NurseryInv cfg (NurserySt.init cfg) :=
  ⟨init_vmaCoreInv cfg, fun _ => rfl⟩

/-- `gcEntryStep` with `preemptSuppress ≠ 0` never grows the nursery or creates any external VMA. -/
theorem gcEntryStep_suppressed_no_grow (cfg : NurseryCfg) (st : NurserySt)
    (altS majReq : Nat) (ok : Bool) (hsup : st.preemptSuppress ≠ 0) :
    gcEntryStep cfg st altS majReq ok =
      if st.exited then st else { st with used := 0, remsetCount := 0 } := by
  unfold gcEntryStep
  split
  · rfl
  · unfold growYoungStep nurseryGrowStep
    dsimp only
    rw [growGuardOk_false_of_suppress cfg st _ hsup]
    split <;> simp

/-- `nurseryGrowStep` preserves `VmaCoreInv` whenever the actor is not parked. -/
theorem nurseryGrowStep_preserves_core (cfg : NurseryCfg) (st : NurserySt) (ok : Bool) (want : Nat := 0)
    (hcfg : CfgOk cfg) (hinv : VmaCoreInv cfg st) (hnp : st.parked = false) :
    VmaCoreInv cfg (nurseryGrowStep cfg st ok want) := by
  unfold nurseryGrowStep
  by_cases hg : !growGuardOk cfg st want || !ok
  · simp [hg]; exact hinv
  · simp only [hg, Bool.false_eq_true, ↓reduceIte]
    have hguard : growGuardOk cfg st want = true := by
      cases h1 : growGuardOk cfg st want <;> cases ok <;> simp_all
    have hnotEx : st.exited = false := by
      unfold growGuardOk at hguard; cases he : st.exited <;> simp_all
    have hbaseLe : cfg.baseSize ≤ st.nsSize := by
      unfold growGuardOk at hguard; simp_all
    have hltCap : st.nsSize < effectiveCap cfg := by
      unfold growGuardOk at hguard; simp_all
    have hsb : cfg.sandboxMode = 0 ∨ cfg.sandboxMode = 3 := by
      unfold growGuardOk sandboxAllowsGrow at hguard; simp_all
    have hslab : cfg.slabEnabled = true := by
      cases hs : cfg.slabEnabled
      · have h0 := effectiveCap_zero_of_slab_disabled cfg hs; omega
      · rfl
    have hpos : st.nsSize > 0 := by unfold CfgOk baseDefault at hcfg; omega
    have hnextGt : st.nsSize < growNextSizeFor cfg st.nsSize want := growNextSizeFor_gt hpos hltCap
    have hnextLe : growNextSizeFor cfg st.nsSize want ≤ effectiveCap cfg := growNextSizeFor_le_cap cfg st.nsSize want
    have hnotComp : st.compactDetached = false := by
      cases hc : st.compactDetached
      · rfl
      · have := (hinv.compactRequiresInSlot hc).1; rw [hnp] at this; cases this
    have hnid : st.nextVmaId ≥ 1 := hinv.nextIdPos
    cases hext : st.nsIsExt
    · simp only [Bool.false_eq_true, ↓reduceIte]
      have hin := hinv.inSlotClean hnotEx hext
      have hnotMem : st.nextVmaId ∉ st.unmappedSet :=
        not_mem_of_forall_lt (fun x hx => (hinv.unmappedBounds x hx).2)
      refine ⟨by dsimp only; omega, ?_, ?_, ?_, ?_, ?_, ?_, ?_⟩
      · intro hex; simp [hnotEx] at hex
      · intro _ hne; simp at hne
      · intro _ _
        refine ⟨hnid, by dsimp only; omega, by simp [hin.2.2], by dsimp only; omega,
                hnextLe, hslab, hsb, hnotMem⟩
      · intro x hx; have hb := hinv.unmappedBounds x hx; dsimp only; exact ⟨hb.1, by omega⟩
      · exact hinv.unmappedNodup
      · exact hinv.zeroDoubleUnmap
      · intro hc; simp [hnotComp] at hc
    · simp only [↓reduceIte]
      have hex := hinv.extClean hnotEx hext
      have hun := unmapExtVma_doubleCount_eq st st.nsVmaId hex.2.2.2.2.2.2.2 hex.2.2.1
      have hnotMemOld : st.nextVmaId ∉ st.unmappedSet :=
        not_mem_of_forall_lt (fun x hx => (hinv.unmappedBounds x hx).2)
      have hnotMemNew : st.nextVmaId ∉ st.nsVmaId :: st.unmappedSet :=
        not_mem_cons_of_ne (by have := hex.2.1; omega) hnotMemOld
      refine ⟨by dsimp only; omega, ?_, ?_, ?_, ?_, ?_, ?_, ?_⟩
      · intro hx; simp [unmapExtVma, hnotEx] at hx
      · intro _ hne; simp at hne
      · intro _ _
        refine ⟨hnid, by dsimp only; omega, ?_, by dsimp only; omega, hnextLe, hslab, hsb, ?_⟩
        · dsimp only; rw [hun.2.1]
        · dsimp only; rw [hun.2.2]; exact hnotMemNew
      · intro x hx
        dsimp only at hx ⊢
        rw [hun.2.2, List.mem_cons] at hx
        rcases hx with rfl | hx'
        · have := hex.1; have := hex.2.1; omega
        · have hb := hinv.unmappedBounds x hx'; omega
      · dsimp only; rw [hun.2.2]
        exact List.nodup_cons.mpr ⟨hex.2.2.2.2.2.2.2, hinv.unmappedNodup⟩
      · dsimp only; rw [hun.1]; exact hinv.zeroDoubleUnmap
      · intro hc; simp [unmapExtVma, hnotComp] at hc

/-- `nurseryGrowStep` preserves `preemptSuppress` and `parked`. -/
theorem nurseryGrowStep_preserves_meta (cfg : NurseryCfg) (st : NurserySt) (ok : Bool) (want : Nat := 0) :
    (nurseryGrowStep cfg st ok want).preemptSuppress = st.preemptSuppress ∧
    (nurseryGrowStep cfg st ok want).parked = st.parked ∧
    (nurseryGrowStep cfg st ok want).exited = st.exited := by
  unfold nurseryGrowStep
  split
  · exact ⟨rfl, rfl, rfl⟩
  · cases st.nsIsExt <;> simp [unmapExtVma]

/-- `gcEntryStep` preserves `VmaCoreInv` when the actor is not parked. -/
theorem gcEntryStep_preserves_core (cfg : NurseryCfg) (st : NurserySt)
    (altS majReq : Nat) (ok : Bool) (hcfg : CfgOk cfg) (hinv : VmaCoreInv cfg st)
    (hnp : st.parked = false) :
    VmaCoreInv cfg (gcEntryStep cfg st altS majReq ok) := by
  unfold gcEntryStep
  cases hex : st.exited
  · simp only [Bool.false_eq_true, ↓reduceIte]
    unfold growYoungStep
    dsimp only
    have hcore : VmaCoreInv cfg (if growYoungTrigger st altS majReq
                                 then nurseryGrowStep cfg st ok
                                   (if majReq ≥ st.nsSize / 2 && majReq ≤ majReqGrowCap then majReq else 0)
                                 else st) := by
      split
      · exact nurseryGrowStep_preserves_core cfg st ok _ hcfg hinv hnp
      · exact hinv
    exact ⟨hcore.nextIdPos, hcore.exitedClean, hcore.inSlotClean, hcore.extClean,
           hcore.unmappedBounds, hcore.unmappedNodup, hcore.zeroDoubleUnmap,
           hcore.compactRequiresInSlot⟩
  · simp; exact hinv

/-- `gcEntryStep` preserves `NurseryInv` when the actor is not parked. -/
theorem gcEntryStep_preserves_inv (cfg : NurseryCfg) (st : NurserySt)
    (altS majReq : Nat) (ok : Bool) (hcfg : CfgOk cfg) (hinv : NurseryInv cfg st)
    (hnp : st.parked = false) :
    NurseryInv cfg (gcEntryStep cfg st altS majReq ok) := by
  refine ⟨gcEntryStep_preserves_core cfg st altS majReq ok hcfg hinv.core hnp, ?_⟩
  unfold gcEntryStep
  cases hex : st.exited
  · simp only [Bool.false_eq_true, ↓reduceIte]
    unfold growYoungStep
    dsimp only
    split
    · have hm := nurseryGrowStep_preserves_meta cfg st ok
        (if majReq ≥ st.nsSize / 2 && majReq ≤ majReqGrowCap then majReq else 0)
      intro _; rw [hm.1]; exact hinv.suppressClean hex
    · intro _; exact hinv.suppressClean hex
  · intro h; simp [hex] at h

/-- `nurseryUnspillStep` always returns to in-slot `cns` with zero live external VMAs,
    preserving `VmaCoreInv`, without creating any new VMA. -/
theorem nurseryUnspillStep_returns_to_cns (cfg : NurseryCfg) (st : NurserySt) (ok : Bool)
    (hinv : VmaCoreInv cfg st) (hnotEx : st.exited = false) :
    let st' := nurseryUnspillStep cfg st ok
    st'.exited = false ∧ st'.nsIsExt = false ∧ st'.nsVmaId = 0 ∧
    st'.nsSize = cfg.baseSize ∧ st'.liveExtVmas = [] ∧
    st'.nextVmaId = st.nextVmaId ∧
    VmaCoreInv cfg st' := by
  dsimp only
  unfold nurseryUnspillStep
  by_cases hext : st.nsIsExt = true
  · have hguard0 : (st.exited || !st.nsIsExt) = false := by simp [hnotEx, hext]
    simp only [hguard0, Bool.false_eq_true, ↓reduceIte]
    have hex := hinv.extClean hnotEx hext
    have hgc : gcEntryStep cfg { st with preemptSuppress := 1 } 0 0 ok =
        { st with preemptSuppress := 1, used := 0, remsetCount := 0 } := by
      rw [gcEntryStep_suppressed_no_grow cfg _ 0 0 ok (Nat.succ_ne_zero 0)]
      simp [hnotEx]
    have hst1 :
        (if (st.used != 0 || st.remsetCount != 0) = true then
          { gcEntryStep cfg { st with preemptSuppress := 1 } 0 0 ok with preemptSuppress := 0 }
        else st) =
        { st with used := 0, remsetCount := 0,
                  preemptSuppress := if st.used != 0 || st.remsetCount != 0 then 0 else st.preemptSuppress } := by
      by_cases hcond : (st.used != 0 || st.remsetCount != 0) = true
      · simp only [hcond, ↓reduceIte, hgc]
      · simp only [hcond]
        have hu0 : st.used = 0 := by cases hu : st.used <;> simp_all
        have hr0 : st.remsetCount = 0 := by cases hr : st.remsetCount <;> simp_all
        cases st; simp_all
    rw [hst1]
    have hguard1 : (!st.nsIsExt || (0 : Nat) != 0 || (0 : Nat) != 0) = false := by simp [hext]
    simp only [hguard1, Bool.false_eq_true, ↓reduceIte]
    have hun := unmapExtVma_doubleCount_eq
      { st with used := 0, remsetCount := 0,
                preemptSuppress := if st.used != 0 || st.remsetCount != 0 then 0 else st.preemptSuppress }
      st.nsVmaId hex.2.2.2.2.2.2.2 hex.2.2.1
    refine ⟨by simp [unmapExtVma, hnotEx], trivial, trivial, trivial, hun.2.1, rfl, ?_⟩
    refine ⟨hinv.nextIdPos, ?_, ?_, ?_, ?_, ?_, ?_, ?_⟩
    · intro hx; simp [unmapExtVma, hnotEx] at hx
    · intro _ _; exact ⟨rfl, rfl, hun.2.1⟩
    · intro _ h; simp at h
    · intro x hx
      dsimp only at hx
      rw [hun.2.2, List.mem_cons] at hx
      rcases hx with rfl | hx'
      · exact ⟨hex.1, hex.2.1⟩
      · exact hinv.unmappedBounds x hx'
    · dsimp only; rw [hun.2.2]
      exact List.nodup_cons.mpr ⟨hex.2.2.2.2.2.2.2, hinv.unmappedNodup⟩
    · dsimp only; rw [hun.1]; exact hinv.zeroDoubleUnmap
    · intro hc
      have hcomp := hinv.compactRequiresInSlot hc
      rw [hext] at hcomp
      cases hcomp.2.1
  · have hnotExt : st.nsIsExt = false := by cases h : st.nsIsExt <;> simp_all
    have hguard0 : (st.exited || !st.nsIsExt) = true := by simp [hnotEx, hnotExt]
    simp only [hguard0, ↓reduceIte]
    have hin := hinv.inSlotClean hnotEx hnotExt
    exact ⟨hnotEx, hnotExt, hin.1, hin.2.1, hin.2.2, trivial, hinv⟩

/-- `nurseryUnspillStep` never allocates a new external VMA (`nextVmaId` unchanged). -/
theorem nurseryUnspillStep_zero_vma_created (cfg : NurseryCfg) (st : NurserySt) (ok : Bool)
    (hinv : VmaCoreInv cfg st) :
    (nurseryUnspillStep cfg st ok).nextVmaId = st.nextVmaId := by
  cases hex : st.exited
  · exact (nurseryUnspillStep_returns_to_cns cfg st ok hinv hex).2.2.2.2.2.1
  · simp [nurseryUnspillStep, hex]

/-- Helper: `nurseryUnspillStep` leaves `preemptSuppress = 0` when starting from `preemptSuppress = 0`. -/
theorem nurseryUnspillStep_suppress_zero (cfg : NurseryCfg) (st : NurserySt) (ok : Bool)
    (hnotEx : st.exited = false) (hsup0 : st.preemptSuppress = 0) :
    (nurseryUnspillStep cfg st ok).preemptSuppress = 0 := by
  unfold nurseryUnspillStep
  by_cases hext : st.nsIsExt = true
  · have hg0 : (st.exited || !st.nsIsExt) = false := by simp [hnotEx, hext]
    simp only [hg0, Bool.false_eq_true, ↓reduceIte]
    by_cases hcond : (st.used != 0 || st.remsetCount != 0) = true
    · have hgc : gcEntryStep cfg { st with preemptSuppress := 1 } 0 0 ok =
          { st with preemptSuppress := 1, used := 0, remsetCount := 0 } := by
        rw [gcEntryStep_suppressed_no_grow cfg _ 0 0 ok (Nat.succ_ne_zero 0)]; simp [hnotEx]
      simp only [hcond, ↓reduceIte, hgc]
      simp [hext, unmapExtVma]
    · simp only [hcond]
      have hu0 : st.used = 0 := by cases h1 : st.used <;> simp_all
      have hr0 : st.remsetCount = 0 := by cases h2 : st.remsetCount <;> simp_all
      simp [hext, hu0, hr0, unmapExtVma, hsup0]
  · have hnotExt : st.nsIsExt = false := by cases h : st.nsIsExt <;> simp_all
    simp [hnotEx, hnotExt, hsup0]

/-- Live `rt_acr_park_evac` NEVER creates an external VMA (`nextVmaId` unchanged) and ALWAYS
    leaves a running slab actor on `cns` with `liveExtVmas = []`. -/
theorem parkEvacStep_zero_vma_created (cfg : NurseryCfg) (st : NurserySt) (ok : Bool)
    (hcfg : CfgOk cfg) (hinv : NurseryInv cfg st)
    (hnotEx : st.exited = false) (hnp : st.parked = false) (hslab : cfg.slabEnabled = true) :
    let st' := parkEvacStep cfg st ok
    st'.exited = false ∧ st'.parked = true ∧ st'.nsIsExt = false ∧
    st'.liveExtVmas = [] ∧ st'.nextVmaId = st.nextVmaId ∧
    st'.preemptSuppress = 0 ∧ NurseryInv cfg st' := by
  dsimp only
  have hsup0 : st.preemptSuppress = 0 := hinv.suppressClean hnotEx
  unfold parkEvacStep
  have hg0 : (st.exited || st.parked || !cfg.slabEnabled || st.preemptSuppress != 0) = false := by
    simp [hnotEx, hnp, hslab, hsup0]
  simp only [hg0, Bool.false_eq_true, ↓reduceIte]
  have hst1 :
      let st1 := if st.nsIsExt then nurseryUnspillStep cfg st ok else st
      st1.exited = false ∧ st1.nsIsExt = false ∧ st1.nsVmaId = 0 ∧
      st1.nsSize = cfg.baseSize ∧ st1.liveExtVmas = [] ∧
      st1.nextVmaId = st.nextVmaId ∧ st1.preemptSuppress = 0 ∧
      VmaCoreInv cfg st1 := by
    dsimp only
    by_cases hext : st.nsIsExt = true
    · simp only [hext, ↓reduceIte]
      have hu := nurseryUnspillStep_returns_to_cns cfg st ok hinv.core hnotEx
      exact ⟨hu.1, hu.2.1, hu.2.2.1, hu.2.2.2.1, hu.2.2.2.2.1, hu.2.2.2.2.2.1,
             nurseryUnspillStep_suppress_zero cfg st ok hnotEx hsup0, hu.2.2.2.2.2.2⟩
    · have hnotExt : st.nsIsExt = false := by cases h : st.nsIsExt <;> simp_all
      simp only [hnotExt, Bool.false_eq_true, ↓reduceIte]
      have hin := hinv.core.inSlotClean hnotEx hnotExt
      exact ⟨hnotEx, trivial, hin.1, hin.2.1, hin.2.2, trivial, hsup0, hinv.core⟩
  dsimp only at hst1
  generalize hst1eq : (if st.nsIsExt then nurseryUnspillStep cfg st ok else st) = st1 at hst1 ⊢
  rcases hst1 with ⟨h1ex, h1ext, h1vid, h1sz, h1live, h1next, h1sup, h1core⟩
  have hg1 : (st1.nsIsExt || st1.nsSize != cfg.baseSize) = false := by simp [h1ext, h1sz]
  simp only [hg1, Bool.false_eq_true, ↓reduceIte]
  by_cases hnoOldSkip : (!st1.hasOldGen && (st1.used > parkEvacNoOldMaxUsed || st1.remsetCount != 0)) = true
  · simp only [hnoOldSkip, ↓reduceIte]
    refine ⟨h1ex, trivial, h1ext, h1live, h1next, h1sup, ?_⟩
    refine ⟨⟨h1core.nextIdPos, ?_, ?_, ?_, h1core.unmappedBounds, h1core.unmappedNodup,
             h1core.zeroDoubleUnmap, ?_⟩, ?_⟩
    · intro h; simp [h1ex] at h
    · intro _ _; exact ⟨h1vid, h1sz, h1live⟩
    · intro _ h; simp [h1ext] at h
    · intro h; simp at h
    · intro _; exact h1sup
  · have hnoOldFalse : (!st1.hasOldGen && (st1.used > parkEvacNoOldMaxUsed || st1.remsetCount != 0)) = false := by
      cases hb : (!st1.hasOldGen && (st1.used > parkEvacNoOldMaxUsed || st1.remsetCount != 0)) <;> simp_all
    simp only [hnoOldFalse, Bool.false_eq_true, ↓reduceIte]
    have hst2_eq :
        (if (st1.used > 0 || st1.remsetCount != 0) = true then
          if st1.hasOldGen = true then
            { gcEntryStep cfg { st1 with preemptSuppress := 1 } 0 0 ok with preemptSuppress := 0 }
          else gcEntryStep cfg st1 0 0 ok
        else st1) =
        { st1 with used := 0, remsetCount := 0, preemptSuppress := 0 } := by
      by_cases hwork : (st1.used > 0 || st1.remsetCount != 0) = true
      · simp only [hwork, ↓reduceIte]
        by_cases hold : st1.hasOldGen = true
        · rw [gcEntryStep_suppressed_no_grow cfg { st1 with preemptSuppress := 1 } 0 0 ok (Nat.succ_ne_zero 0)]
          simp [hold, h1ex]
        · have hnoOld : st1.hasOldGen = false := by cases h : st1.hasOldGen <;> simp_all
          have hule : st1.used ≤ parkEvacNoOldMaxUsed := by
            simp only [hnoOld, Bool.not_false, Bool.true_and, Bool.or_eq_true, decide_eq_true_eq] at hnoOldSkip
            omega
          have hszge : st1.nsSize ≥ 16384 := by rw [h1sz]; exact hcfg
          rw [ite_eq_right (fun h => absurd h hold)]
          unfold gcEntryStep growYoungStep
          rw [ite_eq_right (fun h => by rw [h1ex] at h; cases h)]
          rw [growYoungTrigger_false_of_small_used st1 0 hszge hule]
          simp [h1sup]
      · simp only [hwork]
        have hu0 : st1.used = 0 := by
          simp only [Bool.or_eq_true, decide_eq_true_eq, bne_iff_ne] at hwork; omega
        have hr0 : st1.remsetCount = 0 := by
          simp only [Bool.or_eq_true, decide_eq_true_eq, bne_iff_ne] at hwork
          cases hr : st1.remsetCount <;> simp_all
        cases st1; simp_all
    rw [hst2_eq]
    simp only [h1ext, Bool.not_false, beq_self_eq_true, Bool.and_self]
    refine ⟨h1ex, trivial, trivial, h1live, h1next, trivial, ?_⟩
    refine ⟨⟨h1core.nextIdPos, ?_, ?_, ?_, h1core.unmappedBounds, h1core.unmappedNodup,
             h1core.zeroDoubleUnmap, ?_⟩, ?_⟩
    · intro h; simp [h1ex] at h
    · intro _ _; exact ⟨h1vid, h1sz, h1live⟩
    · intro _ h; simp at h
    · intro _; exact ⟨rfl, rfl, h1live⟩
    · intro _; rfl

/-- Steady-state parked actors after allocating 8..15 KiB with an old generation stay on `cns`,
    keep `liveExtVmas = []`, and achieve `compactDetached = true` under live `parkEvacStep`. -/
theorem parkEvac_steady_state_8_15kib_compact_detach (cfg : NurseryCfg) (st : NurserySt)
    (ok : Bool) (_hcfg : CfgOk cfg) (hinv : NurseryInv cfg st)
    (hnotEx : st.exited = false) (hnp : st.parked = false) (hslab : cfg.slabEnabled = true)
    (hnotExt : st.nsIsExt = false) (hold : st.hasOldGen = true)
    (husedLo : 8192 ≤ st.used) (_husedHi : st.used ≤ 15360) :
    let st' := parkEvacStep cfg st ok
    st'.nsIsExt = false ∧ st'.nsSize = cfg.baseSize ∧ st'.liveExtVmas = [] ∧
    st'.compactDetached = true ∧ st'.parked = true ∧ st'.nextVmaId = st.nextVmaId := by
  dsimp only
  have hsup0 : st.preemptSuppress = 0 := hinv.suppressClean hnotEx
  have hin := hinv.core.inSlotClean hnotEx hnotExt
  have hpos : st.used > 0 := by omega
  have hgc : gcEntryStep cfg { st with preemptSuppress := 1 } 0 0 ok =
      { st with preemptSuppress := 1, used := 0, remsetCount := 0 } := by
    rw [gcEntryStep_suppressed_no_grow cfg _ 0 0 ok (Nat.succ_ne_zero 0)]
    simp [hnotEx]
  have hst' : parkEvacStep cfg st ok =
      { st with used := 0, remsetCount := 0, preemptSuppress := 0, parked := true, compactDetached := true } := by
    unfold parkEvacStep
    have hg0 : (st.exited || st.parked || !cfg.slabEnabled || st.preemptSuppress != 0) = false := by
      simp [hnotEx, hnp, hslab, hsup0]
    have hg1 : (st.nsIsExt || st.nsSize != cfg.baseSize) = false := by simp [hnotExt, hin.2.1]
    have hg2 : (!st.hasOldGen && (st.used > parkEvacNoOldMaxUsed || st.remsetCount != 0)) = false := by
      simp [hold]
    have hg3 : (st.used > 0 || st.remsetCount != 0) = true := by simp [hpos]
    rw [ite_eq_right (fun h => by rw [hg0] at h; cases h)]
    have hns1 : (if st.nsIsExt = true then nurseryUnspillStep cfg st ok else st) = st :=
      ite_eq_right (fun h => by rw [hnotExt] at h; cases h)
    dsimp only
    rw [hns1]
    rw [ite_eq_right (fun h => by rw [hg1] at h; cases h)]
    rw [ite_eq_right (fun h => by rw [hg2] at h; cases h)]
    have hst2 : (if (decide (st.used > 0) || st.remsetCount != 0) = true then
        if st.hasOldGen = true then
          { gcEntryStep cfg { st with preemptSuppress := 1 } 0 0 ok with preemptSuppress := 0 }
        else gcEntryStep cfg st 0 0 ok
      else st) = { st with used := 0, remsetCount := 0, preemptSuppress := 0 } := by
      rw [hg3]; simp only [↓reduceIte]
      have hhold : (if st.hasOldGen = true then
          { gcEntryStep cfg { st with preemptSuppress := 1 } 0 0 ok with preemptSuppress := 0 }
        else gcEntryStep cfg st 0 0 ok) =
        { gcEntryStep cfg { st with preemptSuppress := 1 } 0 0 ok with preemptSuppress := 0 } := by
        split
        · rfl
        · rename_i hn; exact absurd hold hn
      rw [hhold, hgc]
    rw [hst2]
    simp [hnotExt]
  rw [hst']
  exact ⟨hnotExt, hin.2.1, hin.2.2, rfl, rfl, rfl⟩

/-- EXPLICIT MUTATED NEGATIVE CONTROL (pre-R2 bug): `parkEvacWithoutSuppress` on the EXACT
    same 8..15 KiB steady-state actor with `gcBytesAlloc ≥ 4 * baseSize` and `effectiveCap > baseSize`
    leaks `+1` external VMA (`liveExtVmas.length = 1`) and DEFEATS compact detach
    (`compactDetached = false`)! -/
theorem parkEvacWithoutSuppress_leaks_vma_and_defeats_detach (cfg : NurseryCfg) (st : NurserySt)
    (hcfg : CfgOk cfg) (hinv : NurseryInv cfg st)
    (hnotEx : st.exited = false) (hnp : st.parked = false)
    (hnotExt : st.nsIsExt = false) (hold : st.hasOldGen = true)
    (husedLo : cfg.baseSize / 2 ≤ st.used) (halloc : 4 * cfg.baseSize ≤ st.gcBytesAlloc)
    (hcapGt : cfg.baseSize < effectiveCap cfg)
    (hsb : cfg.sandboxMode = 0) (hw : cfg.workerAttached = true) (hstk : cfg.hasActorStack = true) :
    let stBad := parkEvacWithoutSuppress cfg st true
    stBad.nsIsExt = true ∧
    stBad.liveExtVmas.length = 1 ∧
    stBad.nextVmaId = st.nextVmaId + 1 ∧
    stBad.compactDetached = false ∧
    stBad.nsSize = growNextSize cfg cfg.baseSize := by
  have hslab : cfg.slabEnabled = true := by
    cases hs : cfg.slabEnabled
    · have h0 := effectiveCap_zero_of_slab_disabled cfg hs; omega
    · rfl
  have hsup0 : st.preemptSuppress = 0 := hinv.suppressClean hnotEx
  have hin := hinv.core.inSlotClean hnotEx hnotExt
  have hszGe16K : st.nsSize ≥ 16384 := by rw [hin.2.1]; exact hcfg
  have husedPos : st.used > 0 := by unfold CfgOk baseDefault at hcfg; omega
  have htrig : growYoungTrigger st 0 0 = true := by
    unfold growYoungTrigger
    have h1 : st.used ≥ st.nsSize / 2 := by rw [hin.2.1]; exact husedLo
    simp [hszGe16K, h1]
  have hguard : growGuardOk cfg st 0 = true := by
    unfold growGuardOk sandboxAllowsGrow
    rw [hin.2.1]
    simp [hnotEx, hsup0, hcapGt, halloc, hsb, hw, hstk]
  unfold parkEvacWithoutSuppress
  simp only [hnotEx, hnp, hslab, hsup0, hnotExt, hin.2.1, hold, Bool.not_true,
             bne_self_eq_false, Bool.or_self, Bool.false_eq_true, Bool.false_and, ↓reduceIte,
             husedPos, decide_true, Bool.true_or]
  unfold gcEntryStep growYoungStep
  have hwant0 : (if (0 ≥ cfg.baseSize / 2 && 0 ≤ majReqGrowCap) then 0 else 0) = 0 := by split <;> rfl
  simp only [hnotEx, Bool.false_eq_true, ↓reduceIte, htrig, hin.2.1, hwant0]
  unfold nurseryGrowStep growNextSize
  simp only [hguard, Bool.not_true, Bool.or_self, Bool.false_eq_true, ↓reduceIte, hnotExt, hin.2.1,
             hin.2.2]
  simp

/-- Sum of live external VMAs across a fleet of actors. -/
def fleetLiveVmas (fleet : List NurserySt) : Nat :=
  fleet.foldl (fun acc s => acc + s.liveExtVmas.length) 0

/-- Helper: `fleetLiveVmas` decomposes over cons. -/
theorem fleetLiveVmas_cons (s : NurserySt) (rest : List NurserySt) :
    fleetLiveVmas (s :: rest) = s.liveExtVmas.length + fleetLiveVmas rest := by
  unfold fleetLiveVmas
  have hgen : ∀ (xs : List NurserySt) (a b : Nat),
      xs.foldl (fun acc x => acc + x.liveExtVmas.length) (a + b) =
      a + xs.foldl (fun acc x => acc + x.liveExtVmas.length) b := by
    intro xs
    induction xs with
    | nil => intro a b; rfl
    | cons y ys ih =>
      intro a b
      simp only [List.foldl_cons]
      rw [Nat.add_assoc, ih a (b + y.liveExtVmas.length)]
  simpa using hgen rest s.liveExtVmas.length 0

/-- Fleet contrast: over `N` steady-state actors allocating 8..15 KiB, live `parkEvacStep`
    leaves 0 external VMAs across the entire fleet, whereas mutated `parkEvacWithoutSuppress`
    leaks `N` external VMAs (1 per parked actor)! -/
theorem fleet_parkEvac_zero_vs_mutated_n_leaks (cfg : NurseryCfg) (fleet : List NurserySt)
    (hcfg : CfgOk cfg)
    (hcapGt : cfg.baseSize < effectiveCap cfg)
    (hsb : cfg.sandboxMode = 0) (hw : cfg.workerAttached = true) (hstk : cfg.hasActorStack = true)
    (hall : ∀ s ∈ fleet, NurseryInv cfg s ∧ s.exited = false ∧ s.parked = false ∧
      s.nsIsExt = false ∧ s.hasOldGen = true ∧
      cfg.baseSize / 2 ≤ s.used ∧ 4 * cfg.baseSize ≤ s.gcBytesAlloc) :
    fleetLiveVmas (fleet.map (fun s => parkEvacStep cfg s true)) = 0 ∧
    fleetLiveVmas (fleet.map (fun s => parkEvacWithoutSuppress cfg s true)) = fleet.length := by
  have hslab : cfg.slabEnabled = true := by
    cases hs : cfg.slabEnabled
    · have h0 := effectiveCap_zero_of_slab_disabled cfg hs; omega
    · rfl
  induction fleet with
  | nil => simp [fleetLiveVmas]
  | cons s rest ih =>
    have hs := hall s (List.mem_cons_self ..)
    have hrest := ih (fun x hx => hall x (List.mem_cons_of_mem s hx))
    rcases hs with ⟨hinv, hnotEx, hnp, hnotExt, hold, husedLo, halloc⟩
    have hgood := parkEvacStep_zero_vma_created cfg s true hcfg hinv hnotEx hnp hslab
    have hbad := parkEvacWithoutSuppress_leaks_vma_and_defeats_detach cfg s hcfg hinv
      hnotEx hnp hnotExt hold husedLo halloc hcapGt hsb hw hstk
    simp only [List.map_cons, fleetLiveVmas_cons, List.length_cons]
    constructor
    · rw [hgood.2.2.2.1, hrest.1]; rfl
    · rw [hbad.2.1, hrest.2]; omega

/-- `actorFinishStep` preserves `VmaCoreInv`, unmaps any external nursery exactly once,
    leaves `liveExtVmas = []`, and maintains zero double-`munmap`. -/
theorem actorFinishStep_preserves_core (cfg : NurseryCfg) (st : NurserySt)
    (hcfg : CfgOk cfg) (hinv : VmaCoreInv cfg st) :
    let st' := actorFinishStep st
    st'.exited = true ∧ st'.liveExtVmas = [] ∧ st'.nsIsExt = false ∧
    st'.doubleUnmapCount = 0 ∧ st'.unmappedSet.Nodup ∧ VmaCoreInv cfg st' := by
  dsimp only
  unfold actorFinishStep
  by_cases hex : st.exited = true
  · simp only [hex, ↓reduceIte]
    have hcl := hinv.exitedClean hex
    exact ⟨trivial, hcl.2.2.2.1, hcl.1, hinv.zeroDoubleUnmap, hinv.unmappedNodup, hinv⟩
  · have hnotEx : st.exited = false := by cases h : st.exited <;> simp_all
    rw [ite_eq_right (fun h => by rw [hnotEx] at h; cases h)]
    dsimp only
    by_cases hext : st.nsIsExt = true
    · have hexC := hinv.extClean hnotEx hext
      have hpos : st.nsSize > 0 := by unfold CfgOk baseDefault at hcfg; omega
      have hcond : (st.nsIsExt && decide (st.nsSize > 0)) = true := by simp [hext, hpos]
      have hst2eq : (if (st.nsIsExt && decide (st.nsSize > 0)) = true
                     then unmapExtVma { st with preemptSuppress := 1 } st.nsVmaId
                     else { st with preemptSuppress := 1 }) =
                     unmapExtVma { st with preemptSuppress := 1 } st.nsVmaId :=
        by split
           · rfl
           · rename_i hn; exact absurd hcond hn
      rw [hst2eq]
      have hun := unmapExtVma_doubleCount_eq { st with preemptSuppress := 1 }
        st.nsVmaId hexC.2.2.2.2.2.2.2 hexC.2.2.1
      have hnodup' : (st.nsVmaId :: st.unmappedSet).Nodup :=
        List.nodup_cons.mpr ⟨hexC.2.2.2.2.2.2.2, hinv.unmappedNodup⟩
      have hdbl : (unmapExtVma { st with preemptSuppress := 1 } st.nsVmaId).doubleUnmapCount = 0 := by
        rw [hun.1]; exact hinv.zeroDoubleUnmap
      have hnodupUn : (unmapExtVma { st with preemptSuppress := 1 } st.nsVmaId).unmappedSet.Nodup := by
        rw [hun.2.2]; exact hnodup'
      refine ⟨rfl, hun.2.1, rfl, hdbl, hnodupUn, ?_⟩
      refine ⟨hinv.nextIdPos, ?_, ?_, ?_, ?_, hnodupUn, hdbl, ?_⟩
      · intro _; exact ⟨rfl, rfl, rfl, hun.2.1, rfl, rfl⟩
      · intro h; simp at h
      · intro h; simp at h
      · intro x hx
        dsimp only at hx
        rw [hun.2.2, List.mem_cons] at hx
        rcases hx with rfl | hx'
        · exact ⟨hexC.1, hexC.2.1⟩
        · exact hinv.unmappedBounds x hx'
      · intro h; simp at h
    · have hnotExt : st.nsIsExt = false := by cases h : st.nsIsExt <;> simp_all
      have hcond : (st.nsIsExt && decide (st.nsSize > 0)) = false := by simp [hnotExt]
      have hst2eq : (if (st.nsIsExt && decide (st.nsSize > 0)) = true
                     then unmapExtVma { st with preemptSuppress := 1 } st.nsVmaId
                     else { st with preemptSuppress := 1 }) =
                     { st with preemptSuppress := 1 } :=
        ite_eq_right (fun h => by rw [hcond] at h; cases h)
      rw [hst2eq]
      have hin := hinv.inSlotClean hnotEx hnotExt
      refine ⟨rfl, hin.2.2, rfl, hinv.zeroDoubleUnmap, hinv.unmappedNodup, ?_⟩
      refine ⟨hinv.nextIdPos, ?_, ?_, ?_, hinv.unmappedBounds, hinv.unmappedNodup,
              hinv.zeroDoubleUnmap, ?_⟩
      · intro _; exact ⟨rfl, rfl, rfl, hin.2.2, rfl, rfl⟩
      · intro h; simp at h
      · intro h; simp at h
      · intro h; simp at h

/-- Calling `actorFinishStep` a second time is a no-op and never double-unmaps. -/
theorem actorFinishStep_idempotent (st : NurserySt) :
    actorFinishStep (actorFinishStep st) = actorFinishStep st := by
  unfold actorFinishStep
  cases hex : st.exited <;> simp [hex]

/-- `actorCatchPreFinish` resets `TC+122904 = 0` (`preemptSuppress = 0`) even when invoked
    during an OOM inside a suppressed section (`preemptSuppress > 0`), while preserving `VmaCoreInv`. -/
theorem actorCatchPreFinish_resets_suppress (cfg : NurseryCfg) (st : NurserySt)
    (hinv : VmaCoreInv cfg st) (hnotEx : st.exited = false) :
    let st' := actorCatchPreFinish st
    st'.preemptSuppress = 0 ∧ st'.exited = false ∧ VmaCoreInv cfg st' := by
  dsimp only
  unfold actorCatchPreFinish
  simp only [hnotEx, Bool.false_eq_true, ↓reduceIte]
  exact ⟨trivial, trivial, vmaCoreInv_of_fields cfg st _ hinv hnotEx.symm rfl rfl rfl rfl rfl rfl rfl rfl rfl⟩

/-- `actorCatchStep` (OOM unwind from any `VmaCoreInv` state, even mid-suppression) leaves zero
    leaked VMAs, zero double-`munmap`, and satisfies `NurseryInv`. -/
theorem actorCatchStep_preserves_inv (cfg : NurseryCfg) (st : NurserySt)
    (hcfg : CfgOk cfg) (hinv : VmaCoreInv cfg st) :
    let st' := actorCatchStep st
    st'.exited = true ∧ st'.liveExtVmas = [] ∧ st'.nsIsExt = false ∧
    st'.doubleUnmapCount = 0 ∧ st'.unmappedSet.Nodup ∧ NurseryInv cfg st' := by
  dsimp only
  rw [actorCatchStep_eq_finish_pre]
  by_cases hex : st.exited = true
  · unfold actorCatchPreFinish
    simp only [hex, ↓reduceIte]
    have hfin := actorFinishStep_preserves_core cfg st hcfg hinv
    refine ⟨hfin.1, hfin.2.1, hfin.2.2.1, hfin.2.2.2.1, hfin.2.2.2.2.1, hfin.2.2.2.2.2, ?_⟩
    intro hne; rw [hfin.1] at hne; cases hne
  · have hnotEx : st.exited = false := by cases h : st.exited <;> simp_all
    have hpre := actorCatchPreFinish_resets_suppress cfg st hinv hnotEx
    have hfin := actorFinishStep_preserves_core cfg (actorCatchPreFinish st) hcfg hpre.2.2
    refine ⟨hfin.1, hfin.2.1, hfin.2.2.1, hfin.2.2.2.1, hfin.2.2.2.2.1, hfin.2.2.2.2.2, ?_⟩
    intro hne; rw [hfin.1] at hne; cases hne

/-- `allocStep` preserves `NurseryInv`. -/
theorem allocStep_preserves_inv (cfg : NurseryCfg) (st : NurserySt) (b : Nat)
    (mo ar : Bool) (hinv : NurseryInv cfg st) :
    NurseryInv cfg (allocStep st b mo ar) := by
  unfold allocStep
  by_cases h : (st.exited || st.parked) = true
  · simp only [h, ↓reduceIte]; exact hinv
  · simp only [h]
    exact ⟨vmaCoreInv_of_fields cfg st _ hinv.core rfl rfl rfl rfl rfl rfl rfl rfl rfl rfl,
           hinv.suppressClean⟩

/-- `wakeReattachStep` preserves `NurseryInv`. -/
theorem wakeReattachStep_preserves_inv (cfg : NurseryCfg) (st : NurserySt)
    (hinv : NurseryInv cfg st) : NurseryInv cfg (wakeReattachStep st) := by
  unfold wakeReattachStep
  by_cases hex : st.exited = true
  · simp only [hex, ↓reduceIte]; exact hinv
  · have hnotEx : st.exited = false := by cases h : st.exited <;> simp_all
    simp only [hnotEx, Bool.false_eq_true, ↓reduceIte]
    refine ⟨⟨hinv.core.nextIdPos, ?_, ?_, ?_, hinv.core.unmappedBounds, hinv.core.unmappedNodup,
             hinv.core.zeroDoubleUnmap, ?_⟩, ?_⟩
    · intro h; simp at h
    · intro _ hne; exact hinv.core.inSlotClean hnotEx hne
    · intro _ he; exact hinv.core.extClean hnotEx he
    · intro h; simp at h
    · intro _; exact hinv.suppressClean hnotEx

/-- Every action in `NurseryAct` preserves `NurseryInv`. -/
theorem nurseryStep_preserves_inv (cfg : NurseryCfg) (st : NurserySt) (act : NurseryAct)
    (hcfg : CfgOk cfg) (hinv : NurseryInv cfg st) :
    NurseryInv cfg (nurseryStep cfg st act) := by
  cases act with
  | alloc b mo ar => exact allocStep_preserves_inv cfg st b mo ar hinv
  | minorGc altS ok =>
    dsimp only [nurseryStep]
    by_cases hp : st.parked = true
    · simp only [hp, ↓reduceIte]; exact hinv
    · have hnp : st.parked = false := by cases h : st.parked <;> simp_all
      simp only [hnp, Bool.false_eq_true, ↓reduceIte]
      exact gcEntryStep_preserves_inv cfg st altS 0 ok hcfg hinv hnp
  | majorGc altS req ok =>
    dsimp only [nurseryStep]
    by_cases hp : st.parked = true
    · simp only [hp, ↓reduceIte]; exact hinv
    · have hnp : st.parked = false := by cases h : st.parked <;> simp_all
      simp only [hnp, Bool.false_eq_true, ↓reduceIte]
      exact gcEntryStep_preserves_inv cfg st altS req ok hcfg hinv hnp
  | parkEvac ok =>
    dsimp only [nurseryStep]
    by_cases hex : st.exited = true
    · unfold parkEvacStep; simp [hex]; exact hinv
    · have hnotEx : st.exited = false := by cases h : st.exited <;> simp_all
      by_cases hp : st.parked = true
      · unfold parkEvacStep; simp [hp]; exact hinv
      · have hnp : st.parked = false := by cases h : st.parked <;> simp_all
        by_cases hslab : cfg.slabEnabled = true
        · exact (parkEvacStep_zero_vma_created cfg st ok hcfg hinv hnotEx hnp hslab).2.2.2.2.2.2
        · have hns : cfg.slabEnabled = false := by cases h : cfg.slabEnabled <;> simp_all
          unfold parkEvacStep; simp [hns]; exact hinv
  | wakeReattach => exact wakeReattachStep_preserves_inv cfg st hinv
  | finish =>
    dsimp only [nurseryStep]
    have hf := actorFinishStep_preserves_core cfg st hcfg hinv.core
    refine ⟨hf.2.2.2.2.2, ?_⟩
    intro hne; rw [hf.1] at hne; cases hne
  | oomCatch =>
    exact (actorCatchStep_preserves_inv cfg st hcfg hinv.core).2.2.2.2.2
  | oomCatchMidSuppress =>
    dsimp only [nurseryStep]
    by_cases hex : st.exited = true
    · simp only [hex, ↓reduceIte]; exact hinv
    · have hnotEx : st.exited = false := by cases h : st.exited <;> simp_all
      simp only [hnotEx, Bool.false_eq_true, ↓reduceIte]
      have hcore' := vmaCoreInv_of_fields cfg st
        { st with exited := false, preemptSuppress := 1 } hinv.core
        hnotEx.symm rfl rfl rfl rfl rfl rfl rfl rfl rfl
      exact (actorCatchStep_preserves_inv cfg _ hcfg hcore').2.2.2.2.2

/-- Inductive trace preservation: ANY arbitrary interleaved trace of `NurseryAct` preserves `NurseryInv`. -/
theorem runNursery_preserves_inv (cfg : NurseryCfg) (acts : List NurseryAct)
    (hcfg : CfgOk cfg) : NurseryInv cfg (runNursery cfg (NurserySt.init cfg) acts) := by
  have hgen : ∀ (xs : List NurseryAct) (s : NurserySt),
      NurseryInv cfg s → NurseryInv cfg (runNursery cfg s xs) := by
    intro xs
    induction xs with
    | nil => intro s hs; exact hs
    | cons a rest ih =>
      intro s hs
      exact ih (nurseryStep cfg s a) (nurseryStep_preserves_inv cfg s a hcfg hs)
  exact hgen acts (NurserySt.init cfg) (init_nurseryInv cfg)

/-- Headline P1-1: Across any trace, a grown external nursery is strictly bounded by
    `cfg.baseSize ≤ nsSize ≤ effectiveCap cfg ≤ 262144`. -/
theorem nursery_bounded_size (cfg : NurseryCfg) (acts : List NurseryAct) (hcfg : CfgOk cfg) :
    let st := runNursery cfg (NurserySt.init cfg) acts
    st.exited = false → st.nsIsExt = true →
    cfg.baseSize ≤ st.nsSize ∧ st.nsSize ≤ effectiveCap cfg ∧ st.nsSize ≤ hardNurseryCap := by
  dsimp only
  have hinv := runNursery_preserves_inv cfg acts hcfg
  intro hex hext
  have hc := hinv.core.extClean hex hext
  exact ⟨hc.2.2.2.1, hc.2.2.2.2.1, Nat.le_trans hc.2.2.2.2.1 (effectiveCap_le_hardCap cfg)⟩

/-- Headline P1-2: When `SLAB=0` (`slabEnabled = false`), no trace can ever allocate an external nursery. -/
theorem nursery_disabled_when_slab_zero (cfg : NurseryCfg) (acts : List NurseryAct)
    (hcfg : CfgOk cfg) (hnoSlab : cfg.slabEnabled = false) :
    let st := runNursery cfg (NurserySt.init cfg) acts
    st.nsIsExt = false ∧ st.liveExtVmas = [] := by
  have hinv := runNursery_preserves_inv cfg acts hcfg
  dsimp only
  cases hex : (runNursery cfg (NurserySt.init cfg) acts).exited
  · cases hext : (runNursery cfg (NurserySt.init cfg) acts).nsIsExt
    · exact ⟨rfl, (hinv.core.inSlotClean hex hext).2.2⟩
    · have hc := hinv.core.extClean hex hext
      rw [hnoSlab] at hc; cases hc.2.2.2.2.2.1
  · have hcl := hinv.core.exitedClean hex
    exact ⟨hcl.1, hcl.2.2.2.1⟩

/-- Headline P1-3: Under any Tier-1 sandbox (`sandboxMode ≠ 0 ∧ sandboxMode ≠ 3`, i.e. modes 1/2),
    no trace can ever allocate an external nursery (mode 0 and mode 3 `xa-try` / `--lib` are unsandboxed). -/
theorem nursery_disabled_when_sandbox_nonzero (cfg : NurseryCfg) (acts : List NurseryAct)
    (hcfg : CfgOk cfg) (hsb : cfg.sandboxMode ≠ 0 ∧ cfg.sandboxMode ≠ 3) :
    let st := runNursery cfg (NurserySt.init cfg) acts
    st.nsIsExt = false ∧ st.liveExtVmas = [] := by
  have hinv := runNursery_preserves_inv cfg acts hcfg
  dsimp only
  cases hex : (runNursery cfg (NurserySt.init cfg) acts).exited
  · cases hext : (runNursery cfg (NurserySt.init cfg) acts).nsIsExt
    · exact ⟨rfl, (hinv.core.inSlotClean hex hext).2.2⟩
    · have hc := hinv.core.extClean hex hext
      rcases hc.2.2.2.2.2.2.1 with h0 | h3
      · exact absurd h0 hsb.1
      · exact absurd h3 hsb.2
  · have hcl := hinv.core.exitedClean hex
    exact ⟨hcl.1, hcl.2.2.2.1⟩

/-- Headline P1-4: Across any trace, ZERO double-`munmap` ever occurs (`doubleUnmapCount = 0`,
    `unmappedSet.Nodup`), and the embedded in-slot canonical nursery `cns` (`0`) is NEVER unmapped. -/
theorem nursery_zero_double_munmap_and_cns_preserved (cfg : NurseryCfg) (acts : List NurseryAct)
    (hcfg : CfgOk cfg) :
    let st := runNursery cfg (NurserySt.init cfg) acts
    st.doubleUnmapCount = 0 ∧ st.unmappedSet.Nodup ∧ 0 ∉ st.unmappedSet := by
  dsimp only
  have hinv := runNursery_preserves_inv cfg acts hcfg
  refine ⟨hinv.core.zeroDoubleUnmap, hinv.core.unmappedNodup, ?_⟩
  intro hmem
  have hb := hinv.core.unmappedBounds 0 hmem
  omega

/-- Headline P1-5: Both normal exit (`finish`) and OOM unwind (`oomCatch` or `oomCatchMidSuppress`)
    after ANY trace leave `liveExtVmas = []`, `doubleUnmapCount = 0`, and `unmappedSet.Nodup`. -/
theorem nursery_exit_zero_leak (cfg : NurseryCfg) (acts : List NurseryAct) (hcfg : CfgOk cfg) :
    let s0 := runNursery cfg (NurserySt.init cfg) acts
    let sf := nurseryStep cfg s0 .finish
    let sc := nurseryStep cfg s0 .oomCatch
    let sm := nurseryStep cfg s0 .oomCatchMidSuppress
    sf.liveExtVmas = [] ∧ sf.doubleUnmapCount = 0 ∧ sf.unmappedSet.Nodup ∧
    sc.liveExtVmas = [] ∧ sc.doubleUnmapCount = 0 ∧ sc.unmappedSet.Nodup ∧
    sm.liveExtVmas = [] ∧ sm.doubleUnmapCount = 0 ∧ sm.unmappedSet.Nodup := by
  dsimp only
  have hinv : NurseryInv cfg (runNursery cfg (NurserySt.init cfg) acts) :=
    runNursery_preserves_inv cfg acts hcfg
  generalize hs0 : runNursery cfg (NurserySt.init cfg) acts = s0 at hinv ⊢
  have hf := actorFinishStep_preserves_core cfg s0 hcfg hinv.core
  have hc := actorCatchStep_preserves_inv cfg s0 hcfg hinv.core
  have hm := nurseryStep_preserves_inv cfg s0 .oomCatchMidSuppress hcfg hinv
  have hmlive : (nurseryStep cfg s0 .oomCatchMidSuppress).liveExtVmas = [] := by
    dsimp only [nurseryStep]
    by_cases hex : s0.exited = true
    · simp only [hex, ↓reduceIte]
      exact (hinv.core.exitedClean hex).2.2.2.1
    · have hnotEx : s0.exited = false := by cases h : s0.exited <;> simp_all
      simp only [hnotEx, Bool.false_eq_true, ↓reduceIte]
      have hcore' := vmaCoreInv_of_fields cfg s0
        { s0 with exited := false, preemptSuppress := 1 } hinv.core
        hnotEx.symm rfl rfl rfl rfl rfl rfl rfl rfl rfl
      exact (actorCatchStep_preserves_inv cfg _ hcfg hcore').2.1
  exact ⟨hf.2.1, hf.2.2.2.1, hf.2.2.2.2.1, hc.2.1, hc.2.2.2.1, hc.2.2.2.2.1,
         hmlive, hm.core.zeroDoubleUnmap, hm.core.unmappedNodup⟩

/-- Headline P1-6: Under `defaultCfg` (`base = 16 KiB`, `cap = 256 KiB`), every reachable non-exited
    state has `nsSize` on the exact power-of-2 doubling ladder `{16384, 32768, 65536, 131072, 262144}`. -/
theorem nursery_default_pow2_ladder (acts : List NurseryAct) :
    let st := runNursery defaultCfg (NurserySt.init defaultCfg) acts
    st.exited = false → IsPow2Ladder st.nsSize := by
  dsimp only
  have hstep : ∀ (s : NurserySt) (a : NurseryAct),
      NurseryInv defaultCfg s → (s.exited = false → IsPow2Ladder s.nsSize) →
      (nurseryStep defaultCfg s a).exited = false →
      IsPow2Ladder (nurseryStep defaultCfg s a).nsSize := by
    intro s a hinv hlad hnotEx
    cases a with
    | alloc b mo ar =>
      dsimp only [nurseryStep] at hnotEx ⊢
      unfold allocStep at hnotEx ⊢
      by_cases hp : (s.exited || s.parked) = true
      · simp only [hp, ↓reduceIte] at hnotEx ⊢; exact hlad hnotEx
      · simp only [hp] at hnotEx ⊢; exact hlad hnotEx
    | minorGc altS ok =>
      dsimp only [nurseryStep] at hnotEx ⊢
      by_cases hp : s.parked = true
      · simp only [hp, ↓reduceIte] at hnotEx ⊢; exact hlad hnotEx
      · have hnp : s.parked = false := by cases h : s.parked <;> simp_all
        simp only [hnp, Bool.false_eq_true, ↓reduceIte] at hnotEx ⊢
        unfold gcEntryStep at hnotEx ⊢
        by_cases hex : s.exited = true
        · simp only [hex, ↓reduceIte] at hnotEx; cases hnotEx
        · have hne : s.exited = false := by cases h : s.exited <;> simp_all
          simp only [hne, Bool.false_eq_true, ↓reduceIte] at hnotEx ⊢
          unfold growYoungStep nurseryGrowStep
          dsimp only
          generalize (if (decide (0 ≥ s.nsSize / 2) && decide (0 ≤ majReqGrowCap)) = true then 0 else 0) = w
          split
          · split
            · exact hlad hne
            · cases s.nsIsExt <;> exact growNextSizeFor_pow2_ladder effectiveCap_default (hlad hne)
          · exact hlad hne
    | majorGc altS req ok =>
      dsimp only [nurseryStep] at hnotEx ⊢
      by_cases hp : s.parked = true
      · simp only [hp, ↓reduceIte] at hnotEx ⊢; exact hlad hnotEx
      · have hnp : s.parked = false := by cases h : s.parked <;> simp_all
        simp only [hnp, Bool.false_eq_true, ↓reduceIte] at hnotEx ⊢
        unfold gcEntryStep at hnotEx ⊢
        by_cases hex : s.exited = true
        · simp only [hex, ↓reduceIte] at hnotEx; cases hnotEx
        · have hne : s.exited = false := by cases h : s.exited <;> simp_all
          simp only [hne, Bool.false_eq_true, ↓reduceIte] at hnotEx ⊢
          unfold growYoungStep nurseryGrowStep
          dsimp only
          generalize (if (decide (req ≥ s.nsSize / 2) && decide (req ≤ majReqGrowCap)) = true then req else 0) = w
          split
          · split
            · exact hlad hne
            · cases s.nsIsExt <;> exact growNextSizeFor_pow2_ladder effectiveCap_default (hlad hne)
          · exact hlad hne
    | parkEvac ok =>
      dsimp only [nurseryStep] at hnotEx ⊢
      by_cases hex : s.exited = true
      · unfold parkEvacStep at hnotEx; simp [hex] at hnotEx
      · have hne : s.exited = false := by cases h : s.exited <;> simp_all
        by_cases hp : s.parked = true
        · unfold parkEvacStep at hnotEx ⊢; simp [hp] at hnotEx ⊢; exact hlad hne
        · have hnp : s.parked = false := by cases h : s.parked <;> simp_all
          have hpe := parkEvacStep_zero_vma_created defaultCfg s ok defaultCfg_ok hinv hne hnp rfl
          have hin := hpe.2.2.2.2.2.2.core.inSlotClean hpe.1 hpe.2.2.1
          rw [hin.2.1]; left; rfl
    | wakeReattach =>
      dsimp only [nurseryStep] at hnotEx ⊢
      unfold wakeReattachStep at hnotEx ⊢
      by_cases hex : s.exited = true
      · simp only [hex, ↓reduceIte] at hnotEx; cases hnotEx
      · have hne : s.exited = false := by cases h : s.exited <;> simp_all
        simp only [hne, Bool.false_eq_true, ↓reduceIte] at hnotEx ⊢; exact hlad hne
    | finish =>
      have hf := actorFinishStep_preserves_core defaultCfg s defaultCfg_ok hinv.core
      dsimp only [nurseryStep] at hnotEx; rw [hf.1] at hnotEx; cases hnotEx
    | oomCatch =>
      have hc := actorCatchStep_preserves_inv defaultCfg s defaultCfg_ok hinv.core
      dsimp only [nurseryStep] at hnotEx; rw [hc.1] at hnotEx; cases hnotEx
    | oomCatchMidSuppress =>
      dsimp only [nurseryStep] at hnotEx
      by_cases hex : s.exited = true
      · simp only [hex, ↓reduceIte] at hnotEx; cases hnotEx
      · have hne : s.exited = false := by cases h : s.exited <;> simp_all
        simp only [hne, Bool.false_eq_true, ↓reduceIte] at hnotEx
        have hcore' := vmaCoreInv_of_fields defaultCfg s
          { s with exited := false, preemptSuppress := 1 } hinv.core
          hne.symm rfl rfl rfl rfl rfl rfl rfl rfl rfl
        have hc := actorCatchStep_preserves_inv defaultCfg _ defaultCfg_ok hcore'
        rw [hc.1] at hnotEx; cases hnotEx
  have hgen : ∀ (xs : List NurseryAct) (s : NurserySt),
      NurseryInv defaultCfg s → (s.exited = false → IsPow2Ladder s.nsSize) →
      (runNursery defaultCfg s xs).exited = false →
      IsPow2Ladder (runNursery defaultCfg s xs).nsSize := by
    intro xs
    induction xs with
    | nil => intro s _ hl hne; exact hl hne
    | cons a rest ih =>
      intro s hs hl hne
      exact ih (nurseryStep defaultCfg s a)
        (nurseryStep_preserves_inv defaultCfg s a defaultCfg_ok hs)
        (hstep s a hs hl) hne
  exact hgen acts (NurserySt.init defaultCfg) (init_nurseryInv defaultCfg)
    (fun _ => Or.inl rfl)

end AdaptiveNurserySafety

-- ============================================================================
-- PILLAR 2: Wave 13D Linux epoll Shared-Listener Readiness-Epoch Safety
-- ============================================================================

namespace SharedListenerEpollSafety

/-- 31-bit epoch mask `0x7fffffff` (`src/xa_acr_reactor_core.aln:928,1344`). -/
def EPOCH_MASK : Nat := 2147483647

/-- Sticky bit 31 `0x80000000` for `EPOLLPRI|EPOLLERR|EPOLLHUP|EPOLLRDHUP` (`:928-929`). -/
def STICKY_BIT : Nat := 2147483648

/-- Bitmask `EPOLLIN|EPOLLPRI|EPOLLERR|EPOLLHUP|EPOLLRDHUP` (8219) advancing epoch (`:925`). -/
def REV_EPOCH_MASK : Nat := 8219

/-- Bitmask `EPOLLPRI|EPOLLERR|EPOLLHUP|EPOLLRDHUP` (8218) setting sticky bit 31 (`:929`). -/
def REV_STICKY_MASK : Nat := 8218

/-- Readiness epoch advance in `rt_acr_reactor_dispatch_locked` (`src/xa_acr_reactor_core.aln:927-929`):
    increments bits `0..30` mod `2^31`, preserves bit 31, and sets bit 31 on sticky events. -/
def bumpEppDispatch (e : Nat) (setSticky : Bool) : Nat :=
  let low := ((e % STICKY_BIT) + 1) % STICKY_BIT
  let high := if (e ≥ STICKY_BIT) || setSticky then STICKY_BIT else 0
  low + high

/-- First-link epoch advance in `rt_acr_reactor_epoll_link_locked` (`src/xa_acr_reactor_core.aln:1343-1344`):
    increments bits `0..30` mod `2^31` and clears sticky bit 31 for the fresh socket registration. -/
def bumpEppFirstLink (e : Nat) : Nat :=
  ((e % STICKY_BIT) + 1) % STICKY_BIT

/-- Pre-`accept4` token capture in `rt_acr_tcp_accept_poll` (`src/xa_acr_reactor_net.aln:895-896`):
    `tok = (if tableInited then epp else 0) + 1`. -/
def captureTok (tableInited : Bool) (epp : Nat) : Nat :=
  (if tableInited then epp else 0) + 1

/-- Under-shard-lock token recheck in `rt_acr_reactor_wait_park` (`src/xa_acr_reactor_core.aln:1506-1509`):
    returns `true` (retry `accept4` immediately) when `tok ≠ 0` and either table absent or `epp ≠ tok - 1`. -/
def tokMismatch (tableInited : Bool) (epp : Nat) (tok : Nat) : Bool :=
  tok != 0 && (!tableInited || epp != tok - 1)

/-- EXPLICIT MUTATED NEGATIVE CONTROL: stripping sticky bit 31 during token capture. -/
def captureTokStrippedBit31 (tableInited : Bool) (epp : Nat) : Nat :=
  (if tableInited then epp % STICKY_BIT else 0) + 1

/-- `bumpEppDispatch` always stays strictly below `2^32`. -/
theorem bumpEppDispatch_lt_u32 (e : Nat) (s : Bool) :
    bumpEppDispatch e s < 2 * STICKY_BIT := by
  unfold bumpEppDispatch STICKY_BIT
  dsimp only
  split <;> omega

/-- `bumpEppDispatch` advances `e % 2^31` by `+1 (mod 2^31)`. -/
theorem bumpEppDispatch_mod_sticky (e : Nat) (s : Bool) :
    bumpEppDispatch e s % STICKY_BIT = ((e % STICKY_BIT) + 1) % STICKY_BIT := by
  unfold bumpEppDispatch STICKY_BIT
  dsimp only
  split <;> omega

/-- Sticky bit 31 is preserved by every subsequent `bumpEppDispatch`. -/
theorem bumpEppDispatch_preserves_sticky (e : Nat) (s : Bool) (h : e ≥ STICKY_BIT) :
    bumpEppDispatch e s ≥ STICKY_BIT := by
  unfold bumpEppDispatch
  dsimp only
  have hc : (decide (e ≥ STICKY_BIT) || s) = true := by simp [h]
  simp only [hc, ↓reduceIte]
  omega

/-- Passing `setSticky = true` to `bumpEppDispatch` sets bit 31. -/
theorem bumpEppDispatch_sets_sticky (e : Nat) :
    bumpEppDispatch e true ≥ STICKY_BIT := by
  unfold bumpEppDispatch
  dsimp only
  simp only [Bool.or_true, ↓reduceIte]
  omega

/-- `bumpEppDispatch` always strictly changes `epp` (`bumpEppDispatch e s ≠ e`). -/
theorem bumpEppDispatch_ne_self (e : Nat) (s : Bool) :
    bumpEppDispatch e s ≠ e := by
  intro heq
  have hmod := congrArg (fun x => x % STICKY_BIT) heq
  rw [bumpEppDispatch_mod_sticky] at hmod
  unfold STICKY_BIT at hmod
  omega

/-- `bumpEppFirstLink` always produces a non-sticky epoch `< 2^31`. -/
theorem bumpEppFirstLink_lt_sticky (e : Nat) : bumpEppFirstLink e < STICKY_BIT := by
  unfold bumpEppFirstLink STICKY_BIT
  omega

/-- `bumpEppFirstLink` is strictly below `2^32`. -/
theorem bumpEppFirstLink_lt_u32 (e : Nat) : bumpEppFirstLink e < 2 * STICKY_BIT := by
  have := bumpEppFirstLink_lt_sticky e
  unfold STICKY_BIT at *
  omega

/-- First link on an uninitialized zero epoch bumps `0 -> 1`. -/
theorem bumpEppFirstLink_zero_eq_one : bumpEppFirstLink 0 = 1 := by
  decide

/-- `bumpEppFirstLink` advances `e % 2^31` by `+1 (mod 2^31)`. -/
theorem bumpEppFirstLink_mod_sticky (e : Nat) :
    bumpEppFirstLink e % STICKY_BIT = ((e % STICKY_BIT) + 1) % STICKY_BIT := by
  unfold bumpEppFirstLink STICKY_BIT
  omega

/-- `captureTok` is always strictly positive (`≥ 1`), even before reactor table init. -/
theorem captureTok_pos (inited : Bool) (epp : Nat) : captureTok inited epp ≥ 1 := by
  unfold captureTok
  omega

/-- Before reactor table init (`epp = 0`), `captureTok` returns `1` (never `0` opt-out). -/
theorem captureTok_uninit_eq_one (epp : Nat) : captureTok false epp = 1 := by
  rfl

/-- With reactor table initialized, `captureTok true epp - 1 = epp`. -/
theorem captureTok_inited_sub_one (epp : Nat) : captureTok true epp - 1 = epp := by
  unfold captureTok
  simp

/-- When `tableInited = true` and `epp` is unchanged, `tokMismatch` returns `false`
    for ALL `epp`, INCLUDING sticky bit 31 (`epp ≥ 2^31`)! -/
theorem tokMismatch_false_when_unchanged (epp : Nat) :
    tokMismatch true epp (captureTok true epp) = false := by
  unfold tokMismatch captureTok
  simp

/-- When `tok = 0` (token check disabled), `tokMismatch` is always `false`. -/
theorem tokMismatch_false_when_zero (inited : Bool) (epp : Nat) :
    tokMismatch inited epp 0 = false := by
  simp [tokMismatch]

/-- Token captured before table init (`tok = 1`) mismatches after first-link (`epp = 1`). -/
theorem tokMismatch_true_uninit_then_first_link :
    tokMismatch true (bumpEppFirstLink 0) (captureTok false 0) = true := by
  decide

/-- Core modular inequality: if `sb < eb` and `eb - sb < 2^31`, then `sb % 2^31 ≠ eb % 2^31`. -/
theorem mod_ne_of_strict_gap {sb eb : Nat} (hlt : sb < eb) (hgap : eb - sb < STICKY_BIT) :
    sb % STICKY_BIT ≠ eb % STICKY_BIT := by
  unfold STICKY_BIT at hgap ⊢
  omega

/-- Whenever `tok ≥ 1`, `(tok - 1) % 2^31 = sb % 2^31`, `epp % 2^31 = eb % 2^31`,
    `sb < eb`, and `eb - sb < 2^31`, `tokMismatch true epp tok = true`! -/
theorem tokMismatch_true_of_bump_gap {epp tok sb eb : Nat}
    (htok : tok ≥ 1) (htokMod : (tok - 1) % STICKY_BIT = sb % STICKY_BIT)
    (heppMod : epp % STICKY_BIT = eb % STICKY_BIT)
    (hlt : sb < eb) (hgap : eb - sb < STICKY_BIT) :
    tokMismatch true epp tok = true := by
  have hmodNe : sb % STICKY_BIT ≠ eb % STICKY_BIT := mod_ne_of_strict_gap hlt hgap
  have hne : epp ≠ tok - 1 := by
    intro heq
    have hm := congrArg (fun x => x % STICKY_BIT) heq
    rw [heppMod, htokMod] at hm
    exact hmodNe hm.symm
  unfold tokMismatch
  have ht0 : (tok != 0) = true := by simp; omega
  have hneB : (epp != tok - 1) = true := by simp [hne]
  simp [ht0, hneB]

/-- EXPLICIT NEGATIVE CONTROL: stripping bit 31 during token capture causes a FALSE mismatch
    on a quiet socket whose bit 31 was already sticky (`epp ≥ 2^31`), forcing an infinite spin! -/
theorem captureTokStrippedBit31_false_mismatch_on_sticky {epp : Nat} (hsticky : epp ≥ STICKY_BIT) :
    tokMismatch true epp (captureTokStrippedBit31 true epp) = true := by
  unfold tokMismatch captureTokStrippedBit31
  have hlt : epp % STICKY_BIT < STICKY_BIT := Nat.mod_lt epp (by unfold STICKY_BIT; omega)
  have hne : epp ≠ epp % STICKY_BIT := by omega
  simp [hne]

/-- Per-accepter lifecycle phase in the shared-listener `EPOLLET` state machine. -/
inductive AccPhase where
  | ready
  | sampled (tok : Nat) (sampleBump : Nat) (sampleArrivals : Nat)
  | eagain (tok : Nat) (sampleBump : Nat) (sawEmptyAt : Nat)
  | parked
  | woken
  | busy
  deriving DecidableEq, Repr

/-- Shared-listener Linux `epoll` (`EPOLLET`) concurrent state across arbitrary accepters `Nat`. -/
structure ListenerSt where
  tableInited : Bool
  etLinked : Bool
  epp : Nat
  epochBumps : Nat
  cachedIn : Bool
  cachedErrHup : Bool
  backlog : Nat
  totalArrivals : Nat
  edgePending : Bool
  errHupPending : Bool
  waiters : List Nat
  phase : Nat → AccPhase

/-- Initial shared listener state (before reactor init, zero backlog, all accepters ready). -/
def ListenerSt.init : ListenerSt :=
  { tableInited := false
    etLinked := false
    epp := 0
    epochBumps := 0
    cachedIn := false
    cachedErrHup := false
    backlog := 0
    totalArrivals := 0
    edgePending := false
    errHupPending := false
    waiters := []
    phase := fun _ => .ready }

/-- Reactor initializes `acr_reactor_fdst` (`rt_acr_reactor_ensure`). -/
def initTableStep (st : ListenerSt) : ListenerSt :=
  { st with tableInited := true }

/-- `k ≥ 1` new TCP connections arrive on the listening socket; Linux `EPOLLET` arms an edge
    when the fd is already linked. -/
def arriveStep (st : ListenerSt) (k : Nat) : ListenerSt :=
  if k == 0 then st
  else
    { st with
      backlog := st.backlog + k
      totalArrivals := st.totalArrivals + k
      edgePending := st.edgePending || st.etLinked }

/-- Kernel delivers an ERR/HUP/RDHUP condition on the listening socket. -/
def arriveErrHupStep (st : ListenerSt) : ListenerSt :=
  { st with
    errHupPending := true
    edgePending := st.edgePending || st.etLinked }

/-- Accepter `a` samples `tok = captureTok st.tableInited st.epp` before calling `accept4`
    (`src/xa_acr_reactor_net.aln:895-896`). -/
def sampleStep (st : ListenerSt) (a : Nat) : ListenerSt :=
  match st.phase a with
  | .ready | .woken =>
    let tok := captureTok st.tableInited st.epp
    { st with phase := upd st.phase a (.sampled tok st.epochBumps st.totalArrivals) }
  | _ => st

/-- Accepter `a` executes non-blocking `accept4` (`src/xa_acr_reactor_net.aln:897`):
    pops 1 queued connection into `.busy`, or records `-EAGAIN` preserving its sampled `tok`. -/
def acceptTryStep (st : ListenerSt) (a : Nat) : ListenerSt :=
  match st.phase a with
  | .sampled tok sb _ =>
    if st.backlog > 0 then
      { st with
        backlog := st.backlog - 1
        phase := upd st.phase a .busy }
    else
      { st with
        phase := upd st.phase a (.eagain tok sb st.totalArrivals) }
  | _ => st

/-- Reactor thread executes `rt_acr_reactor_dispatch_locked` under the shard lock
    (`src/xa_acr_reactor_core.aln:868-939`). -/
def dispatchStep (st : ListenerSt) : ListenerSt :=
  if !st.etLinked || !st.edgePending then st
  else
    let taken := !st.waiters.isEmpty
    let revIn := st.backlog > 0
    let revSticky := st.errHupPending
    let wakePhase := fun x => if st.waiters.contains x then AccPhase.woken else st.phase x
    { st with
      epp := bumpEppDispatch st.epp revSticky
      epochBumps := st.epochBumps + 1
      edgePending := false
      errHupPending := false
      waiters := []
      cachedIn := st.cachedIn || (!taken && revIn)
      cachedErrHup := st.cachedErrHup || (!taken && revSticky)
      phase := wakePhase }

/-- Live `rt_acr_reactor_wait_park` + `rt_acr_reactor_epoll_link_locked` under the shard lock
    (`src/xa_acr_reactor_core.aln:1317-1375,1470-1580`). -/
def waitParkStep (st : ListenerSt) (a : Nat) : ListenerSt :=
  match st.phase a with
  | .eagain tok _ _ =>
    let st0 := { st with tableInited := true }
    if tokMismatch st0.tableInited st0.epp tok then
      { st0 with phase := upd st0.phase a .ready }
    else
      let st1 :=
        if !st0.etLinked then
          { st0 with
            etLinked := true
            epp := bumpEppFirstLink st0.epp
            epochBumps := st0.epochBumps + 1
            edgePending := st0.backlog > 0 || st0.errHupPending }
        else st0
      if st1.cachedIn || st1.cachedErrHup then
        { st1 with
          cachedIn := false
          cachedErrHup := false
          phase := upd st1.phase a .ready }
      else
        { st1 with
          waiters := a :: st1.waiters
          phase := upd st1.phase a .parked }
  | _ => st

/-- EXPLICIT MUTATED PRE-FIX NEGATIVE CONTROL (`waitParkWithoutTok`): identical to `waitParkStep`
    except it omits the `tokMismatch` epoch recheck (corresponding to `wait_fd_dl` / `dtok = 0`). -/
def waitParkWithoutTok (st : ListenerSt) (a : Nat) : ListenerSt :=
  match st.phase a with
  | .eagain _ _ _ =>
    let st0 := { st with tableInited := true }
    let st1 :=
      if !st0.etLinked then
        { st0 with
          etLinked := true
          epp := bumpEppFirstLink st0.epp
          epochBumps := st0.epochBumps + 1
          edgePending := st0.backlog > 0 || st0.errHupPending }
      else st0
    if st1.cachedIn || st1.cachedErrHup then
      { st1 with
        cachedIn := false
        cachedErrHup := false
        phase := upd st1.phase a .ready }
    else
      { st1 with
        waiters := a :: st1.waiters
        phase := upd st1.phase a .parked }
  | _ => st

/-- Accepter `a` finishes handling its accepted connection and returns to the accept loop. -/
def resumeBusyStep (st : ListenerSt) (a : Nat) : ListenerSt :=
  match st.phase a with
  | .busy => { st with phase := upd st.phase a .ready }
  | _ => st

/-- Concurrent shared-listener actions. -/
inductive EpollAct where
  | initTable
  | arrive (k : Nat)
  | arriveErrHup
  | sample (a : Nat)
  | acceptTry (a : Nat)
  | dispatch
  | waitPark (a : Nat)
  | resumeBusy (a : Nat)
  deriving DecidableEq, Repr

/-- Single-step concurrent transition over `EpollAct`. -/
def epollStep (st : ListenerSt) (act : EpollAct) : ListenerSt :=
  match act with
  | .initTable => initTableStep st
  | .arrive k => arriveStep st k
  | .arriveErrHup => arriveErrHupStep st
  | .sample a => sampleStep st a
  | .acceptTry a => acceptTryStep st a
  | .dispatch => dispatchStep st
  | .waitPark a => waitParkStep st a
  | .resumeBusy a => resumeBusyStep st a

/-- Execute a finite concurrent interleaving trace. -/
def runEpoll (st : ListenerSt) (acts : List EpollAct) : ListenerSt :=
  acts.foldl epollStep st

/-- Inductive safety invariant tying 32-bit `epp`, `epochBumps`, `EPOLLET` edge state,
    and every accepter's sampled readiness token. -/
structure EpollInv (st : ListenerSt) : Prop where
  eppBound : st.epp < 2 * STICKY_BIT
  eppMod : st.epp % STICKY_BIT = st.epochBumps % STICKY_BIT
  uninitClean : st.tableInited = false →
    st.etLinked = false ∧ st.epp = 0 ∧ st.epochBumps = 0 ∧
    st.waiters = [] ∧ st.cachedIn = false ∧ st.cachedErrHup = false
  unlinkedClean : st.etLinked = false →
    st.waiters = [] ∧ st.edgePending = false ∧ st.cachedIn = false ∧ st.cachedErrHup = false
  waiterParked : ∀ w ∈ st.waiters, st.phase w = .parked
  sampledTokInv : ∀ a tok sb sa, st.phase a = .sampled tok sb sa →
    tok ≥ 1 ∧ (tok - 1) % STICKY_BIT = sb % STICKY_BIT ∧ sb ≤ st.epochBumps ∧
    (st.totalArrivals > sa → st.etLinked = true → st.edgePending = false → sb < st.epochBumps)
  eagainTokInv : ∀ a tok sb sa, st.phase a = .eagain tok sb sa →
    tok ≥ 1 ∧ (tok - 1) % STICKY_BIT = sb % STICKY_BIT ∧ sb ≤ st.epochBumps ∧
    (st.totalArrivals > sa → st.etLinked = true → st.edgePending = false → sb < st.epochBumps)

/-- Initial shared listener state satisfies `EpollInv`. -/
theorem init_epollInv : EpollInv ListenerSt.init := by
  refine ⟨by unfold ListenerSt.init STICKY_BIT; dsimp only; omega, rfl, ?_, ?_, ?_, ?_, ?_⟩
  · intro _; simp [ListenerSt.init]
  · intro _; simp [ListenerSt.init]
  · intro w hw; simp [ListenerSt.init] at hw
  · intro a tok sb sa h; simp [ListenerSt.init] at h
  · intro a tok sb sa h; simp [ListenerSt.init] at h

/-- `initTableStep` preserves `EpollInv`. -/
theorem initTableStep_preserves_inv (st : ListenerSt) (hinv : EpollInv st) :
    EpollInv (initTableStep st) := by
  unfold initTableStep
  refine ⟨hinv.eppBound, hinv.eppMod, ?_, hinv.unlinkedClean, hinv.waiterParked,
          hinv.sampledTokInv, hinv.eagainTokInv⟩
  intro h; simp at h

/-- `arriveStep` preserves `EpollInv`. -/
theorem arriveStep_preserves_inv (st : ListenerSt) (k : Nat) (hinv : EpollInv st) :
    EpollInv (arriveStep st k) := by
  unfold arriveStep
  by_cases hk : (k == 0) = true
  · simp only [hk, ↓reduceIte]; exact hinv
  · have hkF : (k == 0) = false := by cases h : (k == 0) <;> simp_all
    simp only [hkF, Bool.false_eq_true, ↓reduceIte]
    refine ⟨hinv.eppBound, hinv.eppMod, hinv.uninitClean, ?_, hinv.waiterParked, ?_, ?_⟩
    · intro hul
      dsimp only at hul ⊢
      have hc := hinv.unlinkedClean hul
      simp [hul, hc.1, hc.2.1, hc.2.2.1, hc.2.2.2]
    · intro a tok sb sa hph
      dsimp only at hph ⊢
      have hs := hinv.sampledTokInv a tok sb sa hph
      refine ⟨hs.1, hs.2.1, hs.2.2.1, ?_⟩
      intro _ hlink hedge
      simp [hlink] at hedge
    · intro a tok sb sa hph
      dsimp only at hph ⊢
      have he := hinv.eagainTokInv a tok sb sa hph
      refine ⟨he.1, he.2.1, he.2.2.1, ?_⟩
      intro _ hlink hedge
      simp [hlink] at hedge

/-- `arriveErrHupStep` preserves `EpollInv`. -/
theorem arriveErrHupStep_preserves_inv (st : ListenerSt) (hinv : EpollInv st) :
    EpollInv (arriveErrHupStep st) := by
  unfold arriveErrHupStep
  refine ⟨hinv.eppBound, hinv.eppMod, hinv.uninitClean, ?_, hinv.waiterParked, ?_, ?_⟩
  · intro hul
    dsimp only at hul ⊢
    have hc := hinv.unlinkedClean hul
    simp [hul, hc.1, hc.2.1, hc.2.2.1, hc.2.2.2]
  · intro a tok sb sa hph
    dsimp only at hph ⊢
    have hs := hinv.sampledTokInv a tok sb sa hph
    refine ⟨hs.1, hs.2.1, hs.2.2.1, ?_⟩
    intro _ hlink hedge
    simp [hlink] at hedge
  · intro a tok sb sa hph
    dsimp only at hph ⊢
    have he := hinv.eagainTokInv a tok sb sa hph
    refine ⟨he.1, he.2.1, he.2.2.1, ?_⟩
    intro _ hlink hedge
    simp [hlink] at hedge

/-- `sampleStep` preserves `EpollInv`. -/
theorem sampleStep_preserves_inv (st : ListenerSt) (a : Nat) (hinv : EpollInv st) :
    EpollInv (sampleStep st a) := by
  unfold sampleStep
  have hcapMod : (captureTok st.tableInited st.epp - 1) % STICKY_BIT = st.epochBumps % STICKY_BIT := by
    unfold captureTok
    cases hi : st.tableInited
    · simp only [Bool.false_eq_true, ↓reduceIte]
      have hu := hinv.uninitClean hi
      simp [hu.2.2.1]
    · simp only [↓reduceIte, Nat.add_sub_cancel]
      exact hinv.eppMod
  cases hpa : st.phase a with
  | ready =>
    dsimp only
    refine ⟨hinv.eppBound, hinv.eppMod, hinv.uninitClean, hinv.unlinkedClean, ?_, ?_, ?_⟩
    · intro w hw
      dsimp only at hw ⊢
      have hwp := hinv.waiterParked w hw
      have hne : w ≠ a := by intro heq; subst heq; rw [hpa] at hwp; cases hwp
      rw [upd_other _ _ hne]; exact hwp
    · intro b tok sb sa hb
      dsimp only at hb ⊢
      by_cases hba : b = a
      · subst hba
        rw [upd_same] at hb
        injection hb with h1 h2 h3
        subst h1; subst h2; subst h3
        exact ⟨captureTok_pos _ _, hcapMod, Nat.le_refl _, fun hgt _ _ => by omega⟩
      · rw [upd_other _ _ hba] at hb
        exact hinv.sampledTokInv b tok sb sa hb
    · intro b tok sb sa hb
      dsimp only at hb ⊢
      by_cases hba : b = a
      · subst hba; rw [upd_same] at hb; cases hb
      · rw [upd_other _ _ hba] at hb
        exact hinv.eagainTokInv b tok sb sa hb
  | woken =>
    dsimp only
    refine ⟨hinv.eppBound, hinv.eppMod, hinv.uninitClean, hinv.unlinkedClean, ?_, ?_, ?_⟩
    · intro w hw
      dsimp only at hw ⊢
      have hwp := hinv.waiterParked w hw
      have hne : w ≠ a := by intro heq; subst heq; rw [hpa] at hwp; cases hwp
      rw [upd_other _ _ hne]; exact hwp
    · intro b tok sb sa hb
      dsimp only at hb ⊢
      by_cases hba : b = a
      · subst hba
        rw [upd_same] at hb
        injection hb with h1 h2 h3
        subst h1; subst h2; subst h3
        exact ⟨captureTok_pos _ _, hcapMod, Nat.le_refl _, fun hgt _ _ => by omega⟩
      · rw [upd_other _ _ hba] at hb
        exact hinv.sampledTokInv b tok sb sa hb
    · intro b tok sb sa hb
      dsimp only at hb ⊢
      by_cases hba : b = a
      · subst hba; rw [upd_same] at hb; cases hb
      · rw [upd_other _ _ hba] at hb
        exact hinv.eagainTokInv b tok sb sa hb
  | sampled _ _ _ => exact hinv
  | eagain _ _ _ => exact hinv
  | parked => exact hinv
  | busy => exact hinv

/-- `acceptTryStep` preserves `EpollInv`. -/
theorem acceptTryStep_preserves_inv (st : ListenerSt) (a : Nat) (hinv : EpollInv st) :
    EpollInv (acceptTryStep st a) := by
  unfold acceptTryStep
  cases hpa : st.phase a with
  | sampled tok0 sb0 sa0 =>
    dsimp only
    have hs0 := hinv.sampledTokInv a tok0 sb0 sa0 hpa
    split
    · refine ⟨hinv.eppBound, hinv.eppMod, hinv.uninitClean, hinv.unlinkedClean, ?_, ?_, ?_⟩
      · intro w hw
        dsimp only at hw ⊢
        have hwp := hinv.waiterParked w hw
        have hne : w ≠ a := by intro heq; subst heq; rw [hpa] at hwp; cases hwp
        rw [upd_other _ _ hne]; exact hwp
      · intro b tok sb sa hb
        dsimp only at hb ⊢
        by_cases hba : b = a
        · subst hba; rw [upd_same] at hb; cases hb
        · rw [upd_other _ _ hba] at hb; exact hinv.sampledTokInv b tok sb sa hb
      · intro b tok sb sa hb
        dsimp only at hb ⊢
        by_cases hba : b = a
        · subst hba; rw [upd_same] at hb; cases hb
        · rw [upd_other _ _ hba] at hb; exact hinv.eagainTokInv b tok sb sa hb
    · refine ⟨hinv.eppBound, hinv.eppMod, hinv.uninitClean, hinv.unlinkedClean, ?_, ?_, ?_⟩
      · intro w hw
        dsimp only at hw ⊢
        have hwp := hinv.waiterParked w hw
        have hne : w ≠ a := by intro heq; subst heq; rw [hpa] at hwp; cases hwp
        rw [upd_other _ _ hne]; exact hwp
      · intro b tok sb sa hb
        dsimp only at hb ⊢
        by_cases hba : b = a
        · subst hba; rw [upd_same] at hb; cases hb
        · rw [upd_other _ _ hba] at hb; exact hinv.sampledTokInv b tok sb sa hb
      · intro b tok sb sa hb
        dsimp only at hb ⊢
        by_cases hba : b = a
        · subst hba
          rw [upd_same] at hb
          injection hb with h1 h2 h3
          subst h1; subst h2; subst h3
          exact ⟨hs0.1, hs0.2.1, hs0.2.2.1, fun hgt _ _ => by omega⟩
        · rw [upd_other _ _ hba] at hb; exact hinv.eagainTokInv b tok sb sa hb
  | ready => exact hinv
  | eagain _ _ _ => exact hinv
  | parked => exact hinv
  | woken => exact hinv
  | busy => exact hinv

/-- `dispatchStep` preserves `EpollInv` (bumping `epochBumps` guarantees `sb < epochBumps + 1`
    for every existing `.sampled` / `.eagain` accepter!). -/
theorem dispatchStep_preserves_inv (st : ListenerSt) (hinv : EpollInv st) :
    EpollInv (dispatchStep st) := by
  unfold dispatchStep
  by_cases hcond : (!st.etLinked || !st.edgePending) = true
  · simp only [hcond, ↓reduceIte]; exact hinv
  · have hcondF : (!st.etLinked || !st.edgePending) = false := by
      cases h : (!st.etLinked || !st.edgePending) <;> simp_all
    simp only [hcondF, Bool.false_eq_true, ↓reduceIte]
    have hlink : st.etLinked = true := by cases h : st.etLinked <;> simp_all
    have hmod' : bumpEppDispatch st.epp st.errHupPending % STICKY_BIT =
        (st.epochBumps + 1) % STICKY_BIT := by
      rw [bumpEppDispatch_mod_sticky, hinv.eppMod, Nat.add_mod, Nat.mod_mod, ← Nat.add_mod]
    refine ⟨bumpEppDispatch_lt_u32 _ _, hmod', ?_, ?_, ?_, ?_, ?_⟩
    · intro hnotInit
      have hu := hinv.uninitClean hnotInit
      rw [hlink] at hu; cases hu.1
    · intro hul; rw [hlink] at hul; cases hul
    · intro w hw; simp at hw
    · intro a tok sb sa hph
      dsimp only at hph ⊢
      by_cases hmem : st.waiters.contains a = true
      · simp only [hmem, ↓reduceIte] at hph; cases hph
      · have hmemF : st.waiters.contains a = false := by cases h : st.waiters.contains a <;> simp_all
        simp only [hmemF, Bool.false_eq_true, ↓reduceIte] at hph
        have hs := hinv.sampledTokInv a tok sb sa hph
        exact ⟨hs.1, hs.2.1, by have := hs.2.2.1; omega, fun _ _ _ => by have := hs.2.2.1; omega⟩
    · intro a tok sb sa hph
      dsimp only at hph ⊢
      by_cases hmem : st.waiters.contains a = true
      · simp only [hmem, ↓reduceIte] at hph; cases hph
      · have hmemF : st.waiters.contains a = false := by cases h : st.waiters.contains a <;> simp_all
        simp only [hmemF, Bool.false_eq_true, ↓reduceIte] at hph
        have he := hinv.eagainTokInv a tok sb sa hph
        exact ⟨he.1, he.2.1, by have := he.2.2.1; omega, fun _ _ _ => by have := he.2.2.1; omega⟩

/-- `waitParkStep` preserves `EpollInv` (including first-link `0 -> 1` epoch bump!). -/
theorem waitParkStep_preserves_inv (st : ListenerSt) (a : Nat) (hinv : EpollInv st) :
    EpollInv (waitParkStep st a) := by
  unfold waitParkStep
  cases hpa : st.phase a with
  | eagain tok0 sb0 sa0 =>
    dsimp only
    by_cases hmis : tokMismatch true st.epp tok0 = true
    · simp only [hmis, ↓reduceIte]
      refine ⟨hinv.eppBound, hinv.eppMod, fun h => by simp at h, hinv.unlinkedClean, ?_, ?_, ?_⟩
      · intro w hw
        dsimp only at hw ⊢
        have hwp := hinv.waiterParked w hw
        have hne : w ≠ a := by intro heq; subst heq; rw [hpa] at hwp; cases hwp
        rw [upd_other _ _ hne]; exact hwp
      · intro b tok sb sa hb
        dsimp only at hb ⊢
        by_cases hba : b = a
        · subst hba; rw [upd_same] at hb; cases hb
        · rw [upd_other _ _ hba] at hb; exact hinv.sampledTokInv b tok sb sa hb
      · intro b tok sb sa hb
        dsimp only at hb ⊢
        by_cases hba : b = a
        · subst hba; rw [upd_same] at hb; cases hb
        · rw [upd_other _ _ hba] at hb; exact hinv.eagainTokInv b tok sb sa hb
    · have hmisF : tokMismatch true st.epp tok0 = false := by
        cases h : tokMismatch true st.epp tok0 <;> simp_all
      simp only [hmisF, Bool.false_eq_true, ↓reduceIte]
      by_cases hlink : st.etLinked = true
      · have hnotLink : (!st.etLinked) = false := by simp [hlink]
        simp only [hnotLink, Bool.false_eq_true, ↓reduceIte]
        by_cases hcache : (st.cachedIn || st.cachedErrHup) = true
        · simp only [hcache, ↓reduceIte]
          refine ⟨hinv.eppBound, hinv.eppMod, (fun h => by simp at h),
                  (fun h => by dsimp only at h; rw [hlink] at h; cases h), ?_, ?_, ?_⟩
          · intro w hw
            dsimp only at hw ⊢
            have hwp := hinv.waiterParked w hw
            have hne : w ≠ a := by intro heq; subst heq; rw [hpa] at hwp; cases hwp
            rw [upd_other _ _ hne]; exact hwp
          · intro b tok sb sa hb
            dsimp only at hb ⊢
            by_cases hba : b = a
            · subst hba; rw [upd_same] at hb; cases hb
            · rw [upd_other _ _ hba] at hb; exact hinv.sampledTokInv b tok sb sa hb
          · intro b tok sb sa hb
            dsimp only at hb ⊢
            by_cases hba : b = a
            · subst hba; rw [upd_same] at hb; cases hb
            · rw [upd_other _ _ hba] at hb; exact hinv.eagainTokInv b tok sb sa hb
        · have hcacheF : (st.cachedIn || st.cachedErrHup) = false := by
            cases h : (st.cachedIn || st.cachedErrHup) <;> simp_all
          simp only [hcacheF, Bool.false_eq_true, ↓reduceIte]
          refine ⟨hinv.eppBound, hinv.eppMod, (fun h => by simp at h),
                  (fun h => by dsimp only at h; rw [hlink] at h; cases h), ?_, ?_, ?_⟩
          · intro w hw
            dsimp only at hw ⊢
            simp only [List.mem_cons] at hw
            rcases hw with rfl | hw'
            · rw [upd_same]
            · have hwp := hinv.waiterParked w hw'
              have hne : w ≠ a := by intro heq; subst heq; rw [hpa] at hwp; cases hwp
              rw [upd_other _ _ hne]; exact hwp
          · intro b tok sb sa hb
            dsimp only at hb ⊢
            by_cases hba : b = a
            · subst hba; rw [upd_same] at hb; cases hb
            · rw [upd_other _ _ hba] at hb; exact hinv.sampledTokInv b tok sb sa hb
          · intro b tok sb sa hb
            dsimp only at hb ⊢
            by_cases hba : b = a
            · subst hba; rw [upd_same] at hb; cases hb
            · rw [upd_other _ _ hba] at hb; exact hinv.eagainTokInv b tok sb sa hb
      · have hul : st.etLinked = false := by cases h : st.etLinked <;> simp_all
        have huc := hinv.unlinkedClean hul
        have hnotLink : (!st.etLinked) = true := by simp [hul]
        simp only [hnotLink, ↓reduceIte]
        have hnoCache : (st.cachedIn || st.cachedErrHup) = false := by simp [huc.2.2.1, huc.2.2.2]
        simp only [hnoCache, Bool.false_eq_true, ↓reduceIte]
        have hmod' : bumpEppFirstLink st.epp % STICKY_BIT = (st.epochBumps + 1) % STICKY_BIT := by
          rw [bumpEppFirstLink_mod_sticky, hinv.eppMod, Nat.add_mod, Nat.mod_mod, ← Nat.add_mod]
        refine ⟨bumpEppFirstLink_lt_u32 _, hmod', fun h => by simp at h, fun h => by simp at h,
                ?_, ?_, ?_⟩
        · intro w hw
          dsimp only at hw ⊢
          simp only [huc.1, List.mem_cons, List.not_mem_nil, or_false] at hw
          subst hw; rw [upd_same]
        · intro b tok sb sa hb
          dsimp only at hb ⊢
          by_cases hba : b = a
          · subst hba; rw [upd_same] at hb; cases hb
          · rw [upd_other _ _ hba] at hb
            have hs := hinv.sampledTokInv b tok sb sa hb
            exact ⟨hs.1, hs.2.1, by have := hs.2.2.1; omega, fun _ _ _ => by have := hs.2.2.1; omega⟩
        · intro b tok sb sa hb
          dsimp only at hb ⊢
          by_cases hba : b = a
          · subst hba; rw [upd_same] at hb; cases hb
          · rw [upd_other _ _ hba] at hb
            have he := hinv.eagainTokInv b tok sb sa hb
            exact ⟨he.1, he.2.1, by have := he.2.2.1; omega, fun _ _ _ => by have := he.2.2.1; omega⟩
  | ready => exact hinv
  | sampled _ _ _ => exact hinv
  | parked => exact hinv
  | woken => exact hinv
  | busy => exact hinv

/-- `resumeBusyStep` preserves `EpollInv`. -/
theorem resumeBusyStep_preserves_inv (st : ListenerSt) (a : Nat) (hinv : EpollInv st) :
    EpollInv (resumeBusyStep st a) := by
  unfold resumeBusyStep
  cases hpa : st.phase a with
  | busy =>
    dsimp only
    refine ⟨hinv.eppBound, hinv.eppMod, hinv.uninitClean, hinv.unlinkedClean, ?_, ?_, ?_⟩
    · intro w hw
      dsimp only at hw ⊢
      have hwp := hinv.waiterParked w hw
      have hne : w ≠ a := by intro heq; subst heq; rw [hpa] at hwp; cases hwp
      rw [upd_other _ _ hne]; exact hwp
    · intro b tok sb sa hb
      dsimp only at hb ⊢
      by_cases hba : b = a
      · subst hba; rw [upd_same] at hb; cases hb
      · rw [upd_other _ _ hba] at hb; exact hinv.sampledTokInv b tok sb sa hb
    · intro b tok sb sa hb
      dsimp only at hb ⊢
      by_cases hba : b = a
      · subst hba; rw [upd_same] at hb; cases hb
      · rw [upd_other _ _ hba] at hb; exact hinv.eagainTokInv b tok sb sa hb
  | ready => exact hinv
  | sampled _ _ _ => exact hinv
  | eagain _ _ _ => exact hinv
  | parked => exact hinv
  | woken => exact hinv

/-- Every concurrent action in `EpollAct` preserves `EpollInv`. -/
theorem epollStep_preserves_inv (st : ListenerSt) (act : EpollAct) (hinv : EpollInv st) :
    EpollInv (epollStep st act) := by
  cases act with
  | initTable => exact initTableStep_preserves_inv st hinv
  | arrive k => exact arriveStep_preserves_inv st k hinv
  | arriveErrHup => exact arriveErrHupStep_preserves_inv st hinv
  | sample a => exact sampleStep_preserves_inv st a hinv
  | acceptTry a => exact acceptTryStep_preserves_inv st a hinv
  | dispatch => exact dispatchStep_preserves_inv st hinv
  | waitPark a => exact waitParkStep_preserves_inv st a hinv
  | resumeBusy a => exact resumeBusyStep_preserves_inv st a hinv

/-- Inductive trace preservation: ANY concurrent interleaving trace from `ListenerSt.init`
    preserves `EpollInv`. -/
theorem runEpoll_preserves_inv (acts : List EpollAct) :
    EpollInv (runEpoll ListenerSt.init acts) := by
  have hgen : ∀ (xs : List EpollAct) (s : ListenerSt),
      EpollInv s → EpollInv (runEpoll s xs) := by
    intro xs
    induction xs with
    | nil => intro s hs; exact hs
    | cons a rest ih =>
      intro s hs
      exact ih (epollStep s a) (epollStep_preserves_inv s a hs)
  exact hgen acts ListenerSt.init init_epollInv

/-- Headline P2-1 (ZERO LOST WAKEUP across ALL interleavings):
    In ANY reachable state `st` (`EpollInv st`), if accepter `a` observed `-EAGAIN`
    (`phase a = .eagain tok sb sa`), an arrival occurred afterwards (`st.totalArrivals > sa`),
    `st.backlog > 0`, and fewer than `2^31` dispatches occurred since `a` sampled
    (`st.epochBumps - sb < STICKY_BIT`), then when `a` enters `waitParkStep`:
    - EITHER `a` immediately retries `accept4` (`phase' a = .ready`, never parking!),
    - OR `a` links onto `waiters` with `edgePending' = true` and `etLinked' = true`,
      guaranteeing the next `dispatch` wakes `a` directly!
    Parking with `edgePending = false` while `backlog > 0` is IMPOSSIBLE. -/
theorem waitPark_zero_lost_wakeup (st : ListenerSt) (a tok sb sa : Nat)
    (hinv : EpollInv st) (hpa : st.phase a = .eagain tok sb sa)
    (harr : st.totalArrivals > sa) (hbl : st.backlog > 0)
    (hnowrap : st.epochBumps - sb < STICKY_BIT) :
    let st' := waitParkStep st a
    st'.phase a = .ready ∨
    (st'.phase a = .parked ∧ a ∈ st'.waiters ∧ st'.etLinked = true ∧ st'.edgePending = true) := by
  dsimp only
  have he := hinv.eagainTokInv a tok sb sa hpa
  unfold waitParkStep
  rw [hpa]
  dsimp only
  by_cases hmis : tokMismatch true st.epp tok = true
  · simp only [hmis, ↓reduceIte]
    left; rw [upd_same]
  · have hmisF : tokMismatch true st.epp tok = false := by
      cases h : tokMismatch true st.epp tok <;> simp_all
    simp only [hmisF, Bool.false_eq_true, ↓reduceIte]
    by_cases hlink : st.etLinked = true
    · have hnotLink : (!st.etLinked) = false := by simp [hlink]
      simp only [hnotLink, Bool.false_eq_true, ↓reduceIte]
      by_cases hcache : (st.cachedIn || st.cachedErrHup) = true
      · simp only [hcache, ↓reduceIte]
        left; rw [upd_same]
      · have hcacheF : (st.cachedIn || st.cachedErrHup) = false := by
          cases h : (st.cachedIn || st.cachedErrHup) <;> simp_all
        simp only [hcacheF, Bool.false_eq_true, ↓reduceIte]
        have hedgeTrue : st.edgePending = true := by
          cases hed : st.edgePending
          · have hlt : sb < st.epochBumps := he.2.2.2 harr hlink hed
            have hmT := tokMismatch_true_of_bump_gap he.1 he.2.1 hinv.eppMod hlt hnowrap
            exact absurd hmT hmis
          · rfl
        right
        exact ⟨upd_same _ _ _, List.mem_cons_self .., hlink, hedgeTrue⟩
    · have hul : st.etLinked = false := by cases h : st.etLinked <;> simp_all
      have huc := hinv.unlinkedClean hul
      have hnotLink : (!st.etLinked) = true := by simp [hul]
      have hnoCache : (st.cachedIn || st.cachedErrHup) = false := by simp [huc.2.2.1, huc.2.2.2]
      simp only [hnotLink, ↓reduceIte, hnoCache, Bool.false_eq_true]
      right
      exact ⟨upd_same _ _ _, List.mem_cons_self .., trivial, by simp [hbl]⟩

/-- Headline P2-2: Whenever `waitParkStep` links `a` with `etLinked = true ∧ edgePending = true`,
    the subsequent `dispatchStep` wakes `a` directly (`phase a = .woken`). -/
theorem dispatch_wakes_linked_waiter (st : ListenerSt) (a : Nat)
    (hlink : st.etLinked = true) (hedge : st.edgePending = true) (hmem : a ∈ st.waiters) :
    (dispatchStep st).phase a = .woken := by
  unfold dispatchStep
  have hcond : (!st.etLinked || !st.edgePending) = false := by simp [hlink, hedge]
  simp only [hcond, Bool.false_eq_true, ↓reduceIte]
  simp [hmem]

/-- Headline P2-3 (End-to-end delivery / retry dichotomy):
    After `waitParkStep` under `waitPark_zero_lost_wakeup`, either `a` is already `.ready`
    (immediate retry) OR `dispatchStep (waitParkStep st a)` wakes `a` to `.woken`! -/
theorem waitPark_zero_lost_wakeup_end_to_end (st : ListenerSt) (a tok sb sa : Nat)
    (hinv : EpollInv st) (hpa : st.phase a = .eagain tok sb sa)
    (harr : st.totalArrivals > sa) (hbl : st.backlog > 0)
    (hnowrap : st.epochBumps - sb < STICKY_BIT) :
    (waitParkStep st a).phase a = .ready ∨
    (dispatchStep (waitParkStep st a)).phase a = .woken := by
  rcases waitPark_zero_lost_wakeup st a tok sb sa hinv hpa harr hbl hnowrap with hr | hp
  · left; exact hr
  · right; exact dispatch_wakes_linked_waiter _ a hp.2.2.1 hp.2.2.2 hp.2.1

/-- Headline P2-4 (First-link pre-init race immunity):
    If accepter `a` sampled before reactor table init (`tok = 1, sb = 0`) and a peer subsequently
    first-linked the fd (`epochBumps ≥ 1`, `< 2^31`), `waitParkStep st a` ALWAYS returns `.ready`
    immediately without parking. -/
theorem waitPark_first_link_pre_init_retries (st : ListenerSt) (a sa : Nat)
    (hinv : EpollInv st) (hpa : st.phase a = .eagain 1 0 sa)
    (hbpos : st.epochBumps ≥ 1) (hnowrap : st.epochBumps < STICKY_BIT) :
    (waitParkStep st a).phase a = .ready := by
  have he := hinv.eagainTokInv a 1 0 sa hpa
  have hmT : tokMismatch true st.epp 1 = true :=
    tokMismatch_true_of_bump_gap he.1 he.2.1 hinv.eppMod (by omega) (by omega)
  unfold waitParkStep
  rw [hpa]
  dsimp only
  simp only [hmT, ↓reduceIte]
  rw [upd_same]

/-- Headline P2-5 (Bit-31 sticky ERR/HUP non-spin termination):
    When bit 31 was already sticky (`st.epp ≥ STICKY_BIT`) before accepter `a` sampled,
    the listener is linked with no cached unclaimed bits, and `accept4` observes empty queue
    (`backlog = 0`) with no intervening dispatch, `waitParkStep` parks `a` cleanly in 1 step
    (ZERO spin loop!). -/
theorem waitPark_sticky_bit31_no_spin (st : ListenerSt) (a : Nat)
    (hinit : st.tableInited = true) (hlink : st.etLinked = true)
    (hnoIn : st.cachedIn = false) (hnoErr : st.cachedErrHup = false)
    (hbl0 : st.backlog = 0) (_hsticky : st.epp ≥ STICKY_BIT)
    (hready : st.phase a = .ready) :
    let s1 := sampleStep st a
    let s2 := acceptTryStep s1 a
    let s3 := waitParkStep s2 a
    s3.phase a = .parked ∧ a ∈ s3.waiters := by
  dsimp only
  have hs1 : sampleStep st a =
      { st with phase := upd st.phase a (.sampled (captureTok true st.epp) st.epochBumps st.totalArrivals) } := by
    unfold sampleStep; rw [hready, hinit]
  rw [hs1]
  have hs2 : acceptTryStep
      { st with phase := upd st.phase a (.sampled (captureTok true st.epp) st.epochBumps st.totalArrivals) } a =
      { st with phase := upd st.phase a (.eagain (captureTok true st.epp) st.epochBumps st.totalArrivals) } := by
    unfold acceptTryStep
    dsimp only
    rw [upd_same]
    simp [hbl0, upd_upd]
  rw [hs2]
  unfold waitParkStep
  dsimp only
  rw [upd_same]
  dsimp only
  rw [tokMismatch_false_when_unchanged st.epp]
  simp [hlink, hnoIn, hnoErr, upd_same]

/-- Headline P2-6: Even when bit 31 was already sticky before `sample`, an intervening `dispatch`
    advances bits `0..30`, so `waitParkStep` STILL detects the mismatch and retries immediately! -/
theorem waitPark_sticky_bit31_new_dispatch_still_retries (st : ListenerSt) (a : Nat)
    (hinit : st.tableInited = true) (hlink : st.etLinked = true) (hedge : st.edgePending = true)
    (hbl0 : st.backlog = 0) (_hsticky : st.epp ≥ STICKY_BIT)
    (hready : st.phase a = .ready) (hnotW : a ∉ st.waiters) :
    let s1 := sampleStep st a
    let s2 := acceptTryStep s1 a
    let s3 := dispatchStep s2
    (waitParkStep s3 a).phase a = .ready := by
  dsimp only
  have hs1 : sampleStep st a =
      { st with phase := upd st.phase a (.sampled (captureTok true st.epp) st.epochBumps st.totalArrivals) } := by
    unfold sampleStep; rw [hready, hinit]
  rw [hs1]
  have hs2 : acceptTryStep
      { st with phase := upd st.phase a (.sampled (captureTok true st.epp) st.epochBumps st.totalArrivals) } a =
      { st with phase := upd st.phase a (.eagain (captureTok true st.epp) st.epochBumps st.totalArrivals) } := by
    unfold acceptTryStep; dsimp only; rw [upd_same]; simp [hbl0, upd_upd]
  rw [hs2]
  have hcont : st.waiters.contains a = false := by
    cases hc : st.waiters.contains a
    · rfl
    · exact absurd (List.mem_of_elem_eq_true hc) hnotW
  have hs3 : (dispatchStep { st with phase := upd st.phase a (.eagain (captureTok true st.epp) st.epochBumps st.totalArrivals) }).phase a =
      .eagain (captureTok true st.epp) st.epochBumps st.totalArrivals := by
    unfold dispatchStep
    have hc : (!st.etLinked || !st.edgePending) = false := by simp [hlink, hedge]
    simp only [hc, Bool.false_eq_true, ↓reduceIte]
    simp [hnotW, upd_same]
  have hs3epp : (dispatchStep { st with phase := upd st.phase a (.eagain (captureTok true st.epp) st.epochBumps st.totalArrivals) }).epp =
      bumpEppDispatch st.epp st.errHupPending := by
    unfold dispatchStep
    have hc : (!st.etLinked || !st.edgePending) = false := by simp [hlink, hedge]
    simp only [hc, Bool.false_eq_true, ↓reduceIte]
  unfold waitParkStep
  rw [hs3]
  dsimp only
  rw [hs3epp]
  have hne : bumpEppDispatch st.epp st.errHupPending ≠ st.epp := bumpEppDispatch_ne_self _ _
  have hmis : tokMismatch true (bumpEppDispatch st.epp st.errHupPending) (captureTok true st.epp) = true := by
    unfold tokMismatch captureTok
    simp [hne]
  simp only [hmis, ↓reduceIte]
  rw [upd_same]

/-- Unclaimed `EPOLLIN` dispatch caches `cachedIn = true` when no waiters are linked. -/
theorem dispatch_unclaimed_caches_in (st : ListenerSt)
    (hlink : st.etLinked = true) (hedge : st.edgePending = true)
    (hnow : st.waiters = []) (hbl : st.backlog > 0) :
    (dispatchStep st).cachedIn = true := by
  unfold dispatchStep
  have hc : (!st.etLinked || !st.edgePending) = false := by simp [hlink, hedge]
  simp [hc, hnow, hbl]

/-- When a waiter is linked, `dispatchStep` sets `taken = true` and does NOT cache `EPOLLIN`
    (`src/xa_acr_reactor_core.aln:932-933`), which is why peer accepters MUST use `tok`. -/
theorem dispatch_claimed_does_not_cache_in (st : ListenerSt) (w : Nat) (ws : List Nat)
    (hlink : st.etLinked = true) (hedge : st.edgePending = true)
    (hw : st.waiters = w :: ws) (hnoCache : st.cachedIn = false) :
    (dispatchStep st).cachedIn = false ∧ (dispatchStep st).edgePending = false := by
  unfold dispatchStep
  have hc : (!st.etLinked || !st.edgePending) = false := by simp [hlink, hedge]
  simp [hc, hw, hnoCache]

/-- Shared pre-park 2-accepter race state:
    1. `initTable`, accepter `0` samples, gets `-EAGAIN`, first-links & parks (`epp = 1`).
    2. Accepter `1` samples (`tok = 2`) and calls `accept4` -> `-EAGAIN` (`backlog = 0`).
    3. 2 connections arrive (`arrive 2`), `dispatch` wakes accepter `0` (`epp = 2`,
       `edgePending = false`, `cachedIn = false`).
    4. Accepter `0` samples and accepts 1 of the 2 connections (`backlog = 1`, `phase 0 = .busy`).
    Accepter `1` is now about to enter `wait_park`! -/
def twoAccepterRacePrePark : ListenerSt :=
  runEpoll ListenerSt.init
    [ .initTable
    , .sample 0, .acceptTry 0, .waitPark 0
    , .sample 1, .acceptTry 1
    , .arrive 2
    , .dispatch
    , .sample 0, .acceptTry 0 ]

/-- Headline P2-7 (EXPLICIT MUTATED PRE-FIX NEGATIVE CONTROL on 2 accepters):
    On `twoAccepterRacePrePark`:
    - Mutated `waitParkWithoutTok` drops the `EPOLLET` edge and parks accepter `1`, STRANDING
      `backlog = 1` with `edgePending = false`, `cachedIn = false`, accepter `0` `.busy`, and
      accepter `1` `.parked`!
    - Live `waitParkStep` observes `epp = 2 ≠ tok - 1 = 1`, retries accepter `1` immediately
      (`.ready`), and accepter `1` drains the remaining connection (`backlog = 0`)! -/
theorem waitParkWithoutTok_strands_vs_live_drains_2_accepters :
    let sBad := waitParkWithoutTok twoAccepterRacePrePark 1
    let sGood1 := waitParkStep twoAccepterRacePrePark 1
    let sGood2 := runEpoll sGood1 [.sample 1, .acceptTry 1]
    sBad.backlog = 1 ∧ sBad.edgePending = false ∧ sBad.cachedIn = false ∧
    sBad.phase 0 = .busy ∧ sBad.phase 1 = .parked ∧ sBad.waiters = [1] ∧
    sGood1.phase 1 = .ready ∧ sGood1.waiters = [] ∧
    sGood2.backlog = 0 ∧ sGood2.phase 1 = .busy := by
  decide

/-- 3-accepter race pre-park state where BOTH spare accepters (`1` and `2`) observed `-EAGAIN`
    before `arrive 2` + `dispatch` woke accepter `0` (which accepted 1 connection into `.busy`). -/
def threeAccepterRacePrePark : ListenerSt :=
  runEpoll ListenerSt.init
    [ .initTable
    , .sample 0, .acceptTry 0, .waitPark 0
    , .sample 1, .acceptTry 1
    , .sample 2, .acceptTry 2
    , .arrive 2
    , .dispatch
    , .sample 0, .acceptTry 0 ]

/-- Headline P2-8 (EXPLICIT MUTATED PRE-FIX NEGATIVE CONTROL on 3 accepters):
    `waitParkWithoutTok` parks BOTH spare accepters `1` and `2` (`waiters = [2, 1]`) with
    `backlog = 1` stranded and `edgePending = false`, whereas live `waitParkStep` retries `1`
    immediately and drains `backlog = 0`. -/
theorem waitParkWithoutTok_parks_both_spares_3_accepters :
    let sBad := waitParkWithoutTok (waitParkWithoutTok threeAccepterRacePrePark 1) 2
    let sGood := runEpoll (waitParkStep threeAccepterRacePrePark 1) [.sample 1, .acceptTry 1]
    sBad.backlog = 1 ∧ sBad.edgePending = false ∧ sBad.cachedIn = false ∧
    sBad.phase 1 = .parked ∧ sBad.phase 2 = .parked ∧ sBad.waiters = [2, 1] ∧
    sGood.backlog = 0 ∧ sGood.phase 1 = .busy := by
  decide

/-- Composing `runEpoll_preserves_inv` with `waitPark_zero_lost_wakeup_end_to_end`:
    in ANY state reachable from `ListenerSt.init` via ANY interleaving trace `acts`,
    if accepter `a` observed `-EAGAIN` and a subsequent arrival left `backlog > 0`
    (within `2^31` dispatches), `a` either retries immediately or wakes on the next `dispatch`. -/
theorem trace_zero_lost_wakeup (acts : List EpollAct) (a tok sb sa : Nat) :
    let st := runEpoll ListenerSt.init acts
    st.phase a = .eagain tok sb sa →
    st.totalArrivals > sa →
    st.backlog > 0 →
    st.epochBumps - sb < STICKY_BIT →
    (waitParkStep st a).phase a = .ready ∨
    (dispatchStep (waitParkStep st a)).phase a = .woken := by
  dsimp only
  intro hpa harr hbl hnowrap
  exact waitPark_zero_lost_wakeup_end_to_end _ a tok sb sa (runEpoll_preserves_inv acts)
    hpa harr hbl hnowrap

/-- Every `epollStep` is monotone in `epochBumps`. -/
theorem epollStep_epochBumps_le (st : ListenerSt) (act : EpollAct) :
    st.epochBumps ≤ (epollStep st act).epochBumps := by
  cases act with
  | initTable => exact Nat.le_refl _
  | arrive k =>
    dsimp only [epollStep]; unfold arriveStep
    split <;> exact Nat.le_refl _
  | arriveErrHup => exact Nat.le_refl _
  | sample a =>
    dsimp only [epollStep]; unfold sampleStep
    cases st.phase a <;> exact Nat.le_refl _
  | acceptTry a =>
    dsimp only [epollStep]; unfold acceptTryStep
    cases st.phase a with
    | sampled _ _ _ => dsimp only; split <;> exact Nat.le_refl _
    | _ => exact Nat.le_refl _
  | dispatch =>
    dsimp only [epollStep]; unfold dispatchStep
    split
    · exact Nat.le_refl _
    · dsimp only; omega
  | waitPark a =>
    dsimp only [epollStep]; unfold waitParkStep
    cases st.phase a with
    | eagain _ _ _ =>
      dsimp only
      split
      · exact Nat.le_refl _
      · by_cases hlink : (!st.etLinked) = true
        · simp only [hlink, ↓reduceIte]
          split <;> dsimp only <;> omega
        · have hlinkF : (!st.etLinked) = false := by cases h : (!st.etLinked) <;> simp_all
          simp only [hlinkF, Bool.false_eq_true, ↓reduceIte]
          split <;> exact Nat.le_refl _
    | _ => exact Nat.le_refl _
  | resumeBusy a =>
    dsimp only [epollStep]; unfold resumeBusyStep
    cases st.phase a <;> exact Nat.le_refl _

/-- Every trace `runEpoll` is monotone in `epochBumps`. -/
theorem runEpoll_epochBumps_le (st : ListenerSt) (acts : List EpollAct) :
    st.epochBumps ≤ (runEpoll st acts).epochBumps := by
  induction acts generalizing st with
  | nil => exact Nat.le_refl _
  | cons a rest ih =>
    exact Nat.le_trans (epollStep_epochBumps_le st a) (ih (epollStep st a))

/-- Strengthened global inductive invariant supporting the reachable-state zero-lost-wakeup
    theorem across all interleavings within `2^31` dispatches. -/
structure EpollGlobalInv (st : ListenerSt) : Prop where
  inv : EpollInv st
  parkedInWaiters : ∀ a, st.phase a = .parked → a ∈ st.waiters
  cachedNoWaiters : (st.cachedIn = true ∨ st.cachedErrHup = true) → st.waiters = []
  eagainArrival : ∀ a tok sb sa, st.phase a = .eagain tok sb sa →
    sa ≤ st.totalArrivals ∧ (st.backlog > 0 → st.totalArrivals > sa)
  noStrandedBacklog : st.backlog > 0 →
    (st.etLinked = true ∧ st.edgePending = true) ∨
    st.cachedIn = true ∨
    (st.waiters = [] ∧ ∀ a, st.phase a ≠ .parked)

/-- Initial shared listener state satisfies `EpollGlobalInv`. -/
theorem init_epollGlobalInv : EpollGlobalInv ListenerSt.init := by
  refine ⟨init_epollInv, ?_, ?_, ?_, ?_⟩
  · intro a h; simp [ListenerSt.init] at h
  · intro h; simp [ListenerSt.init] at h
  · intro a tok sb sa h; simp [ListenerSt.init] at h
  · intro h; simp [ListenerSt.init] at h

/-- Every `epollStep` preserves `EpollGlobalInv` whenever `st.epochBumps < STICKY_BIT`. -/
theorem epollStep_preserves_globalInv (st : ListenerSt) (act : EpollAct)
    (hg : EpollGlobalInv st) (hbound : st.epochBumps < STICKY_BIT) :
    EpollGlobalInv (epollStep st act) := by
  have hinv' : EpollInv (epollStep st act) := epollStep_preserves_inv st act hg.inv
  cases act with
  | initTable =>
    exact ⟨hinv', hg.parkedInWaiters, hg.cachedNoWaiters, hg.eagainArrival, hg.noStrandedBacklog⟩
  | arrive k =>
    dsimp only [epollStep] at hinv' ⊢
    unfold arriveStep at hinv' ⊢
    by_cases hk : (k == 0) = true
    · simp only [hk, ↓reduceIte]
      exact ⟨hg.inv, hg.parkedInWaiters, hg.cachedNoWaiters, hg.eagainArrival, hg.noStrandedBacklog⟩
    · have hkF : (k == 0) = false := by cases h : (k == 0) <;> simp_all
      have hkPos : k > 0 := by
        cases k with
        | zero => simp at hkF
        | succ m => omega
      simp only [hkF, Bool.false_eq_true, ↓reduceIte] at hinv' ⊢
      refine ⟨hinv', hg.parkedInWaiters, hg.cachedNoWaiters, ?_, ?_⟩
      · intro a tok sb sa hph
        dsimp only at hph ⊢
        have he := hg.eagainArrival a tok sb sa hph
        exact ⟨by omega, fun _ => by omega⟩
      · intro _
        cases hlink : st.etLinked with
        | true => left; simp
        | false =>
          have huc := hg.inv.unlinkedClean hlink
          right; right
          refine ⟨huc.1, ?_⟩
          intro a hpk
          have hm := hg.parkedInWaiters a hpk
          rw [huc.1] at hm
          cases hm
  | arriveErrHup =>
    refine ⟨hinv', hg.parkedInWaiters, hg.cachedNoWaiters, hg.eagainArrival, ?_⟩
    intro hbl
    rcases hg.noStrandedBacklog hbl with ⟨hl, he⟩ | hc | hw
    · left; exact ⟨hl, by simp [epollStep, arriveErrHupStep, he]⟩
    · right; left; exact hc
    · right; right; exact hw
  | sample a =>
    dsimp only [epollStep] at hinv' ⊢
    unfold sampleStep at hinv' ⊢
    cases hpa : st.phase a with
    | ready =>
      rw [hpa] at hinv'
      dsimp only at hinv' ⊢
      refine ⟨hinv', ?_, hg.cachedNoWaiters, ?_, ?_⟩
      · intro b hpb
        dsimp only at hpb ⊢
        by_cases hba : b = a
        · subst hba; rw [upd_same] at hpb; cases hpb
        · rw [upd_other _ _ hba] at hpb; exact hg.parkedInWaiters b hpb
      · intro b tok sb sa hpb
        dsimp only at hpb ⊢
        by_cases hba : b = a
        · subst hba; rw [upd_same] at hpb; cases hpb
        · rw [upd_other _ _ hba] at hpb; exact hg.eagainArrival b tok sb sa hpb
      · intro hbl
        dsimp only at hbl ⊢
        rcases hg.noStrandedBacklog hbl with h1 | h2 | ⟨hw, hnp⟩
        · left; exact h1
        · right; left; exact h2
        · right; right
          refine ⟨hw, ?_⟩
          intro b hpb
          by_cases hba : b = a
          · subst hba; rw [upd_same] at hpb; cases hpb
          · rw [upd_other _ _ hba] at hpb; exact hnp b hpb
    | woken =>
      rw [hpa] at hinv'
      dsimp only at hinv' ⊢
      refine ⟨hinv', ?_, hg.cachedNoWaiters, ?_, ?_⟩
      · intro b hpb
        dsimp only at hpb ⊢
        by_cases hba : b = a
        · subst hba; rw [upd_same] at hpb; cases hpb
        · rw [upd_other _ _ hba] at hpb; exact hg.parkedInWaiters b hpb
      · intro b tok sb sa hpb
        dsimp only at hpb ⊢
        by_cases hba : b = a
        · subst hba; rw [upd_same] at hpb; cases hpb
        · rw [upd_other _ _ hba] at hpb; exact hg.eagainArrival b tok sb sa hpb
      · intro hbl
        dsimp only at hbl ⊢
        rcases hg.noStrandedBacklog hbl with h1 | h2 | ⟨hw, hnp⟩
        · left; exact h1
        · right; left; exact h2
        · right; right
          refine ⟨hw, ?_⟩
          intro b hpb
          by_cases hba : b = a
          · subst hba; rw [upd_same] at hpb; cases hpb
          · rw [upd_other _ _ hba] at hpb; exact hnp b hpb
    | sampled _ _ _ => exact hg
    | eagain _ _ _ => exact hg
    | parked => exact hg
    | busy => exact hg
  | acceptTry a =>
    dsimp only [epollStep] at hinv' ⊢
    unfold acceptTryStep at hinv' ⊢
    cases hpa : st.phase a with
    | sampled tok sb sa =>
      rw [hpa] at hinv'
      dsimp only at hinv' ⊢
      by_cases hbl : st.backlog > 0
      · simp only [hbl, ↓reduceIte] at hinv' ⊢
        refine ⟨hinv', ?_, hg.cachedNoWaiters, ?_, ?_⟩
        · intro b hpb
          dsimp only at hpb ⊢
          by_cases hba : b = a
          · subst hba; rw [upd_same] at hpb; cases hpb
          · rw [upd_other _ _ hba] at hpb; exact hg.parkedInWaiters b hpb
        · intro b tok' sb' sa' hpb
          dsimp only at hpb ⊢
          by_cases hba : b = a
          · subst hba; rw [upd_same] at hpb; cases hpb
          · rw [upd_other _ _ hba] at hpb
            have he := hg.eagainArrival b tok' sb' sa' hpb
            exact ⟨he.1, fun _ => he.2 hbl⟩
        · intro _
          dsimp only
          rcases hg.noStrandedBacklog hbl with h1 | h2 | ⟨hw, hnp⟩
          · left; exact h1
          · right; left; exact h2
          · right; right
            refine ⟨hw, ?_⟩
            intro b hpb
            by_cases hba : b = a
            · subst hba; rw [upd_same] at hpb; cases hpb
            · rw [upd_other _ _ hba] at hpb; exact hnp b hpb
      · simp only [hbl, ↓reduceIte] at hinv' ⊢
        refine ⟨hinv', ?_, hg.cachedNoWaiters, ?_, ?_⟩
        · intro b hpb
          dsimp only at hpb ⊢
          by_cases hba : b = a
          · subst hba; rw [upd_same] at hpb; cases hpb
          · rw [upd_other _ _ hba] at hpb; exact hg.parkedInWaiters b hpb
        · intro b tok' sb' sa' hpb
          dsimp only at hpb ⊢
          by_cases hba : b = a
          · subst hba; rw [upd_same] at hpb; cases hpb
            exact ⟨Nat.le_refl _, fun h => by omega⟩
          · rw [upd_other _ _ hba] at hpb; exact hg.eagainArrival b tok' sb' sa' hpb
        · intro h; dsimp only at h; omega
    | ready => exact hg
    | eagain _ _ _ => exact hg
    | parked => exact hg
    | woken => exact hg
    | busy => exact hg
  | dispatch =>
    dsimp only [epollStep] at hinv' ⊢
    unfold dispatchStep at hinv' ⊢
    by_cases hc : (!st.etLinked || !st.edgePending) = true
    · simp only [hc, ↓reduceIte]; exact hg
    · have hcF : (!st.etLinked || !st.edgePending) = false := by
        cases h : (!st.etLinked || !st.edgePending) <;> simp_all
      simp only [hcF, Bool.false_eq_true, ↓reduceIte] at hinv' ⊢
      have hallNotParked : ∀ b,
          (if st.waiters.contains b = true then AccPhase.woken else st.phase b) ≠ .parked := by
        intro b hpb
        by_cases hmem : st.waiters.contains b = true
        · simp only [hmem, ↓reduceIte] at hpb; cases hpb
        · simp only [hmem] at hpb
          have hm := hg.parkedInWaiters b hpb
          exact hmem (List.elem_eq_true_of_mem hm)
      refine ⟨hinv', ?_, ?_, ?_, ?_⟩
      · intro b hpb; exact absurd hpb (hallNotParked b)
      · intro _; rfl
      · intro b tok sb sa hpb
        dsimp only at hpb ⊢
        by_cases hmem : st.waiters.contains b = true
        · simp only [hmem, ↓reduceIte] at hpb; cases hpb
        · simp only [hmem] at hpb
          exact hg.eagainArrival b tok sb sa hpb
      · intro _; right; right; exact ⟨rfl, hallNotParked⟩
  | waitPark a =>
    dsimp only [epollStep] at hinv' ⊢
    unfold waitParkStep at hinv' ⊢
    cases hpa : st.phase a with
    | eagain tok sb sa =>
      rw [hpa] at hinv'
      dsimp only at hinv' ⊢
      by_cases hmis : tokMismatch true st.epp tok = true
      · simp only [hmis, ↓reduceIte] at hinv' ⊢
        refine ⟨hinv', ?_, hg.cachedNoWaiters, ?_, ?_⟩
        · intro b hpb
          dsimp only at hpb ⊢
          by_cases hba : b = a
          · subst hba; rw [upd_same] at hpb; cases hpb
          · rw [upd_other _ _ hba] at hpb; exact hg.parkedInWaiters b hpb
        · intro b tok' sb' sa' hpb
          dsimp only at hpb ⊢
          by_cases hba : b = a
          · subst hba; rw [upd_same] at hpb; cases hpb
          · rw [upd_other _ _ hba] at hpb; exact hg.eagainArrival b tok' sb' sa' hpb
        · intro hbl
          dsimp only at hbl ⊢
          rcases hg.noStrandedBacklog hbl with h1 | h2 | ⟨hw, hnp⟩
          · left; exact h1
          · right; left; exact h2
          · right; right
            refine ⟨hw, ?_⟩
            intro b hpb
            by_cases hba : b = a
            · subst hba; rw [upd_same] at hpb; cases hpb
            · rw [upd_other _ _ hba] at hpb; exact hnp b hpb
      · have hmisF : tokMismatch true st.epp tok = false := by
          cases h : tokMismatch true st.epp tok <;> simp_all
        simp only [hmisF, Bool.false_eq_true, ↓reduceIte] at hinv' ⊢
        by_cases hlink : st.etLinked = true
        · have hnotLink : (!st.etLinked) = false := by simp [hlink]
          simp only [hnotLink, Bool.false_eq_true, ↓reduceIte] at hinv' ⊢
          by_cases hcache : (st.cachedIn || st.cachedErrHup) = true
          · simp only [hcache, ↓reduceIte] at hinv' ⊢
            have hcacheOr : st.cachedIn = true ∨ st.cachedErrHup = true := by
              simpa [Bool.or_eq_true] using hcache
            have hwNil : st.waiters = [] := hg.cachedNoWaiters hcacheOr
            have hnpAll : ∀ b, upd st.phase a .ready b ≠ .parked := by
              intro b hpb
              by_cases hba : b = a
              · subst hba; rw [upd_same] at hpb; cases hpb
              · rw [upd_other _ _ hba] at hpb
                have hm := hg.parkedInWaiters b hpb
                rw [hwNil] at hm; cases hm
            refine ⟨hinv', ?_, ?_, ?_, ?_⟩
            · intro b hpb; exact absurd hpb (hnpAll b)
            · intro h; simp at h
            · intro b tok' sb' sa' hpb
              dsimp only at hpb ⊢
              by_cases hba : b = a
              · subst hba; rw [upd_same] at hpb; cases hpb
              · rw [upd_other _ _ hba] at hpb; exact hg.eagainArrival b tok' sb' sa' hpb
            · intro _; right; right; exact ⟨hwNil, hnpAll⟩
          · have hcacheF : (st.cachedIn || st.cachedErrHup) = false := by
              cases h : (st.cachedIn || st.cachedErrHup) <;> simp_all
            simp only [hcacheF, Bool.false_eq_true, ↓reduceIte] at hinv' ⊢
            have hnoIn : st.cachedIn = false := by
              cases h : st.cachedIn <;> simp_all
            have hnoErr : st.cachedErrHup = false := by
              cases h : st.cachedErrHup <;> simp_all
            refine ⟨hinv', ?_, ?_, ?_, ?_⟩
            · intro b hpb
              dsimp only at hpb ⊢
              by_cases hba : b = a
              · subst hba; exact List.mem_cons_self ..
              · rw [upd_other _ _ hba] at hpb
                exact List.mem_cons_of_mem _ (hg.parkedInWaiters b hpb)
            · intro h; simp [hnoIn, hnoErr] at h
            · intro b tok' sb' sa' hpb
              dsimp only at hpb ⊢
              by_cases hba : b = a
              · subst hba; rw [upd_same] at hpb; cases hpb
              · rw [upd_other _ _ hba] at hpb; exact hg.eagainArrival b tok' sb' sa' hpb
            · intro hbl
              dsimp only at hbl ⊢
              have harr : st.totalArrivals > sa := (hg.eagainArrival a tok sb sa hpa).2 hbl
              have he := hg.inv.eagainTokInv a tok sb sa hpa
              have hedgeTrue : st.edgePending = true := by
                cases hed : st.edgePending
                · have hlt : sb < st.epochBumps := he.2.2.2 harr hlink hed
                  have hnw : st.epochBumps - sb < STICKY_BIT := by omega
                  have hmT := tokMismatch_true_of_bump_gap he.1 he.2.1 hg.inv.eppMod hlt hnw
                  exact absurd hmT hmis
                · rfl
              left; exact ⟨hlink, hedgeTrue⟩
        · have hul : st.etLinked = false := by cases h : st.etLinked <;> simp_all
          have huc := hg.inv.unlinkedClean hul
          have hnotLink : (!st.etLinked) = true := by simp [hul]
          have hnoCache : (st.cachedIn || st.cachedErrHup) = false := by simp [huc.2.2.1, huc.2.2.2]
          simp only [hnotLink, ↓reduceIte, hnoCache, Bool.false_eq_true] at hinv' ⊢
          refine ⟨hinv', ?_, ?_, ?_, ?_⟩
          · intro b hpb
            dsimp only at hpb ⊢
            by_cases hba : b = a
            · subst hba; exact List.mem_cons_self ..
            · rw [upd_other _ _ hba] at hpb
              exact List.mem_cons_of_mem _ (hg.parkedInWaiters b hpb)
          · intro h; simp [huc.2.2.1, huc.2.2.2] at h
          · intro b tok' sb' sa' hpb
            dsimp only at hpb ⊢
            by_cases hba : b = a
            · subst hba; rw [upd_same] at hpb; cases hpb
            · rw [upd_other _ _ hba] at hpb; exact hg.eagainArrival b tok' sb' sa' hpb
          · intro hbl
            dsimp only at hbl ⊢
            left; exact ⟨rfl, by simp [hbl]⟩
    | ready => exact hg
    | sampled _ _ _ => exact hg
    | parked => exact hg
    | woken => exact hg
    | busy => exact hg
  | resumeBusy a =>
    dsimp only [epollStep] at hinv' ⊢
    unfold resumeBusyStep at hinv' ⊢
    cases hpa : st.phase a with
    | busy =>
      rw [hpa] at hinv'
      dsimp only at hinv' ⊢
      refine ⟨hinv', ?_, hg.cachedNoWaiters, ?_, ?_⟩
      · intro b hpb
        dsimp only at hpb ⊢
        by_cases hba : b = a
        · subst hba; rw [upd_same] at hpb; cases hpb
        · rw [upd_other _ _ hba] at hpb; exact hg.parkedInWaiters b hpb
      · intro b tok sb sa hpb
        dsimp only at hpb ⊢
        by_cases hba : b = a
        · subst hba; rw [upd_same] at hpb; cases hpb
        · rw [upd_other _ _ hba] at hpb; exact hg.eagainArrival b tok sb sa hpb
      · intro hbl
        dsimp only at hbl ⊢
        rcases hg.noStrandedBacklog hbl with h1 | h2 | ⟨hw, hnp⟩
        · left; exact h1
        · right; left; exact h2
        · right; right
          refine ⟨hw, ?_⟩
          intro b hpb
          by_cases hba : b = a
          · subst hba; rw [upd_same] at hpb; cases hpb
          · rw [upd_other _ _ hba] at hpb; exact hnp b hpb
    | ready => exact hg
    | sampled _ _ _ => exact hg
    | eagain _ _ _ => exact hg
    | parked => exact hg
    | woken => exact hg

/-- Inductive global trace preservation: ANY concurrent interleaving trace from `ListenerSt.init`
    within `2^31` dispatches preserves `EpollGlobalInv`. -/
theorem runEpoll_preserves_globalInv (acts : List EpollAct)
    (hbound : (runEpoll ListenerSt.init acts).epochBumps < STICKY_BIT) :
    EpollGlobalInv (runEpoll ListenerSt.init acts) := by
  have hgen : ∀ (xs : List EpollAct) (s : ListenerSt),
      EpollGlobalInv s → (runEpoll s xs).epochBumps < STICKY_BIT →
      EpollGlobalInv (runEpoll s xs) := by
    intro xs
    induction xs with
    | nil => intro s hs _; exact hs
    | cons a rest ih =>
      intro s hs hlt
      have hsLe : s.epochBumps ≤ (runEpoll s (a :: rest)).epochBumps :=
        runEpoll_epochBumps_le s (a :: rest)
      have hsLt : s.epochBumps < STICKY_BIT := Nat.lt_of_le_of_lt hsLe hlt
      exact ih (epollStep s a) (epollStep_preserves_globalInv s a hs hsLt) hlt
  exact hgen acts ListenerSt.init init_epollGlobalInv hbound

/-- Headline P2-9 (GLOBAL REACHABLE-STATE ZERO-LOST-WAKEUP INVARIANT across ALL interleavings):
    For EVERY reachable state `s = runEpoll ListenerSt.init acts` within `2^31` dispatches,
    whenever `s.backlog > 0`:
    - EITHER `s.etLinked = true ∧ s.edgePending = true` (pending `EPOLLET` edge will wake waiters),
    - OR `s.cachedIn = true` (cached unclaimed `EPOLLIN` gives immediate retry),
    - OR `s.waiters = [] ∧ ∀ a, s.phase a ≠ .parked` (ZERO accepters are parked; no waiter is
      stranded asleep while backlog sits queued!).
    Contrast with mutated `waitParkWithoutTok`, which violates this exact invariant on
    `twoAccepterRacePrePark` (`backlog = 1, edgePending = false, cachedIn = false, waiters = [1]`). -/
theorem reachable_zero_lost_wakeup_global (acts : List EpollAct)
    (hbound : (runEpoll ListenerSt.init acts).epochBumps < STICKY_BIT) :
    let s := runEpoll ListenerSt.init acts
    s.backlog > 0 →
      (s.etLinked = true ∧ s.edgePending = true) ∨
      s.cachedIn = true ∨
      (s.waiters = [] ∧ ∀ a, s.phase a ≠ .parked) :=
  (runEpoll_preserves_globalInv acts hbound).noStrandedBacklog

/-- Finite-pool corollary of `reachable_zero_lost_wakeup_global`: for any non-empty accepter pool
    `0 .. N-1` (`N > 0`), in EVERY reachable state `s` within `2^31` dispatches,
    `s.backlog > 0 → (s.etLinked ∧ s.edgePending) ∨ s.cachedIn ∨ ∃ a < N, s.phase a ≠ .parked`. -/
theorem reachable_zero_lost_wakeup_pool (acts : List EpollAct) (N : Nat) (hN : N > 0)
    (hbound : (runEpoll ListenerSt.init acts).epochBumps < STICKY_BIT) :
    let s := runEpoll ListenerSt.init acts
    s.backlog > 0 →
      (s.etLinked = true ∧ s.edgePending = true) ∨
      s.cachedIn = true ∨
      ∃ a, a < N ∧ s.phase a ≠ .parked := by
  dsimp only
  intro hbl
  rcases reachable_zero_lost_wakeup_global acts hbound hbl with h1 | h2 | ⟨_, hnp⟩
  · left; exact h1
  · right; left; exact h2
  · right; right; exact ⟨0, hN, hnp 0⟩

end SharedListenerEpollSafety

-- ============================================================================
-- PILLAR 3: Wave 13H HTTP/3 Streaming Cap & RFC 9114/9000 Abort Safety
-- ============================================================================

namespace H3CapAbortSafety

/-- Fixnum varint ceiling `2^60 - 1` (`lib/acr_quic_wire.aln:170`). -/
def vlqCeiling : Nat := 1152921504606846975

/-- Raw stream byte cap ceiling: 64 MiB (`lib/acr_h3.aln:607`). -/
def RAW_MAX_CAP : Nat := 67108864

/-- Header and framing headroom above `cap`: 128 KiB (`lib/acr_h3.aln:607`). -/
def RAW_HEADROOM : Nat := 131072

/-- Encoded RFC 9000 varint length announced by the two high bits of byte `b0`
    (`lib/acr_quic_wire.aln:187`: `fxshl 1 (fxshr b0 6)`). -/
def vlqSizeAt (b0 : Nat) : Nat :=
  match b0 / 64 with
  | 0 => 1
  | 1 => 2
  | 2 => 4
  | _ => 8

/-- True iff byte `b0` fits inside the `2^60 - 1` fixnum ceiling (`lib/acr_quic_wire.aln:192`):
    `< 192` (1/2/4-byte varint) or 8-byte varint with `(b0 % 64) < 16` (`b0 < 208`). -/
def vlqByteOk (b0 : Nat) : Bool :=
  b0 < 192 || b0 % 64 < 16

/-- Big-endian integer accumulator (`lib/acr_quic_wire.aln:196`). -/
def beIntAcc : List Nat → Nat → Nat
  | [], acc => acc
  | b :: bs, acc => beIntAcc bs (acc * 256 + b)

/-- Decode one RFC 9000 varint at offset `off` in byte list `bs`, returning `some (val, nextOff)`
    or `none` when truncated or overflowing `2^60 - 1` (`lib/acr_quic_wire.aln:190-200`). -/
def vlqDecodeAt (bs : List Nat) (off : Nat) : Option (Nat × Nat) :=
  match bs[off]? with
  | none => none
  | some b0 =>
    let sz := vlqSizeAt b0
    if off + sz ≤ bs.length && vlqByteOk b0 then
      let val := beIntAcc ((bs.drop (off + 1)).take (sz - 1)) (b0 % 64)
      some (val, off + sz)
    else none

/-- `vlqSizeAt` is always at least 1. -/
theorem vlqSizeAt_pos (b0 : Nat) : vlqSizeAt b0 ≥ 1 := by
  unfold vlqSizeAt
  split <;> omega

/-- `vlqSizeAt` is always at most 8. -/
theorem vlqSizeAt_le_8 (b0 : Nat) : vlqSizeAt b0 ≤ 8 := by
  unfold vlqSizeAt
  split <;> omega

/-- `vlqSizeAt` is always in `{1, 2, 4, 8}`. -/
theorem vlqSizeAt_values (b0 : Nat) :
    vlqSizeAt b0 = 1 ∨ vlqSizeAt b0 = 2 ∨ vlqSizeAt b0 = 4 ∨ vlqSizeAt b0 = 8 := by
  unfold vlqSizeAt
  split <;> simp

/-- Any 8-byte varint header octet `208 ≤ b0 < 256` (`0xd0..0xff`, value `≥ 2^60`) fails `vlqByteOk`. -/
theorem vlqByteOk_false_of_overflow_8b {b0 : Nat} (hlo : 208 ≤ b0) (hhi : b0 < 256) :
    vlqByteOk b0 = false := by
  unfold vlqByteOk
  have h1 : ¬ (b0 < 192) := by omega
  have h2 : ¬ (b0 % 64 < 16) := by omega
  simp [h1, h2]

/-- Decoding an 8-byte overflowing varint (`208 ≤ b0 < 256`) ALWAYS returns `none`,
    even when 8 or more bytes are available. -/
theorem vlqDecodeAt_none_of_overflow_8b (bs : List Nat) (off b0 : Nat)
    (hget : bs[off]? = some b0) (hlo : 208 ≤ b0) (hhi : b0 < 256) :
    vlqDecodeAt bs off = none := by
  unfold vlqDecodeAt
  rw [hget]
  dsimp only
  rw [vlqByteOk_false_of_overflow_8b hlo hhi]
  simp

/-- Decoding past the end of `bs` returns `none`. -/
theorem vlqDecodeAt_none_of_oob (bs : List Nat) (off : Nat) (h : bs.length ≤ off) :
    vlqDecodeAt bs off = none := by
  unfold vlqDecodeAt
  have hnone : bs[off]? = none := List.getElem?_eq_none h
  rw [hnone]

/-- Every successful `vlqDecodeAt` advances strictly by `1..8` bytes within `bs.length`. -/
theorem vlqDecodeAt_bounds {bs : List Nat} {off v nextOff : Nat}
    (h : vlqDecodeAt bs off = some (v, nextOff)) :
    off < nextOff ∧ nextOff ≤ bs.length ∧ nextOff - off ≤ 8 := by
  unfold vlqDecodeAt at h
  cases hget : bs[off]? with
  | none => rw [hget] at h; cases h
  | some b0 =>
    rw [hget] at h
    dsimp only at h
    by_cases hok : (decide (off + vlqSizeAt b0 ≤ bs.length) && vlqByteOk b0) = true
    · simp only [hok, ↓reduceIte, Option.some.injEq, Prod.mk.injEq] at h
      simp only [Bool.and_eq_true, decide_eq_true_eq] at hok
      have hpos := vlqSizeAt_pos b0
      have hle8 := vlqSizeAt_le_8 b0
      omega
    · have hokF : (decide (off + vlqSizeAt b0 ≤ bs.length) && vlqByteOk b0) = false := by
        cases hc : (decide (off + vlqSizeAt b0 ≤ bs.length) && vlqByteOk b0) <;> simp_all
      simp only [hokF, Bool.false_eq_true, ↓reduceIte] at h
      cases h

/-- One-byte varint (`b0 < 64`) decodes directly to `(b0, 1)`. -/
theorem vlqDecodeAt_one_byte {b0 : Nat} (h : b0 < 64) (rest : List Nat) :
    vlqDecodeAt (b0 :: rest) 0 = some (b0, 1) := by
  unfold vlqDecodeAt vlqSizeAt vlqByteOk
  have hd : b0 / 64 = 0 := by omega
  have hm : b0 % 64 = b0 := Nat.mod_eq_of_lt h
  have hlt192 : b0 < 192 := by omega
  simp [hd, hm, hlt192, beIntAcc]

/-- Request-stream forbidden frame types (`lib/acr_h3.aln:560`, RFC 9114 Section 7.2):
    reserved HTTP/2 types, CANCEL_PUSH, SETTINGS, PUSH_PROMISE, GOAWAY, MAX_PUSH_ID. -/
def reqForbidden (ft : Int) : Bool :=
  (2 ≤ ft && ft ≤ 9) || ft == 13

/-- Exact set characterization of `reqForbidden`: `{2,3,4,5,6,7,8,9,13}`. -/
theorem reqForbidden_iff (ft : Int) :
    reqForbidden ft = true ↔ (2 ≤ ft ∧ ft ≤ 9) ∨ ft = 13 := by
  unfold reqForbidden
  simp

/-- `DATA` (0) is allowed on a request stream. -/
theorem reqForbidden_data_false : reqForbidden 0 = false := by decide

/-- `HEADERS` (1) is allowed on a request stream. -/
theorem reqForbidden_headers_false : reqForbidden 1 = false := by decide

/-- GREASE/unknown frame type `0x21` (33) is allowed on a request stream. -/
theorem reqForbidden_grease_false : reqForbidden 33 = false := by decide

/-- `SETTINGS` (4) is forbidden on a request stream. -/
theorem reqForbidden_settings_true : reqForbidden 4 = true := by decide

/-- `PUSH_PROMISE` (5) is forbidden on a request stream. -/
theorem reqForbidden_push_promise_true : reqForbidden 5 = true := by decide

/-- `GOAWAY` (7) is forbidden on a request stream. -/
theorem reqForbidden_goaway_true : reqForbidden 7 = true := by decide

/-- `MAX_PUSH_ID` (13) is forbidden on a request stream. -/
theorem reqForbidden_max_push_id_true : reqForbidden 13 = true := by decide

/-- Negative sentinel frame types (`-1`, `-2`) are not classified by `reqForbidden`. -/
theorem reqForbidden_neg_false {ft : Int} (h : ft < 0) : reqForbidden ft = false := by
  unfold reqForbidden
  have h1 : ¬ (2 ≤ ft) := by omega
  have h2 : ¬ (ft = 13) := by omega
  simp [h1, h2]

/-- Incremental H3 response-stream scanner state (`lib/acr_h3.aln:572`). -/
structure H3Scan where
  ft : Int
  rem : Nat
  dataBytes : Nat
  hb : List Nat
  deriving DecidableEq, Repr

/-- Initial scanner state before the first frame (`make-h3scan -1 0 0 ""`). -/
def H3Scan.init : H3Scan :=
  { ft := -1, rem := 0, dataBytes := 0, hb := [] }

/-- Structural-recursion core of `scan-chunk` (`lib/acr_h3.aln:575-590`), parameterized by `fuel`
    so both formal proofs and kernel `decide` witnesses reduce directly without `WellFounded.fix`. -/
def scanChunkAux : Nat → H3Scan → List Nat → Nat → H3Scan
  | 0, sc, _, _ => sc
  | fuel + 1, sc, s, i =>
    if i ≥ s.length || sc.ft == -2 then sc
    else if sc.rem > 0 then
      let avail := s.length - i
      let k := if sc.rem < avail then sc.rem else avail
      let nextData := if sc.ft == 0 then sc.dataBytes + k else sc.dataBytes
      scanChunkAux fuel { ft := sc.ft, rem := sc.rem - k, dataBytes := nextData, hb := [] } s (i + k)
    else
      let b := sc.hb ++ (s.drop i).take 16
      let t1 := vlqDecodeAt b 0
      let l1 := match t1 with | none => none | some (_, tl) => vlqDecodeAt b tl
      let ty : Int := match t1 with | none => -1 | some (v, _) => Int.ofNat v
      let tl : Nat := match t1 with | none => 0 | some (_, e) => e
      if reqForbidden ty || (l1.isNone && decide (b.length - tl ≥ 8)) then
        { ft := -2, rem := 0, dataBytes := sc.dataBytes, hb := [] }
      else
        match l1 with
        | some (flen, lend) =>
          if lend > sc.hb.length then
            scanChunkAux fuel { ft := ty, rem := flen, dataBytes := sc.dataBytes, hb := [] } s
              (i + (lend - sc.hb.length))
          else
            { ft := -2, rem := 0, dataBytes := sc.dataBytes, hb := [] }
        | none =>
          { ft := sc.ft, rem := 0, dataBytes := sc.dataBytes, hb := sc.hb ++ s.drop i }

/-- Incremental chunk scanner (`lib/acr_h3.aln:575-590`) with strictly sufficient fuel `s.length - i + 1`. -/
def scanChunk (sc : H3Scan) (s : List Nat) (i : Nat) : H3Scan :=
  scanChunkAux (s.length - i + 1) sc s i

/-- Fuel-sufficiency proof: `scanChunkAux` never exhausts fuel when `fuel ≥ s.length - i + 1`,
    so `scanChunk` agrees identically with every larger fuel bound. -/
theorem scanChunkAux_fuel_irrelevant (f1 f2 : Nat) (sc : H3Scan) (s : List Nat) (i : Nat)
    (hf1 : s.length - i + 1 ≤ f1) (hf2 : s.length - i + 1 ≤ f2) :
    scanChunkAux f1 sc s i = scanChunkAux f2 sc s i := by
  induction f1 generalizing f2 sc i with
  | zero => omega
  | succ k1 ih =>
    cases f2 with
    | zero => omega
    | succ k2 =>
      unfold scanChunkAux
      by_cases hEnd : (decide (i ≥ s.length) || sc.ft == -2) = true
      · simp only [hEnd, ↓reduceIte]
      · have hEndF : (decide (i ≥ s.length) || sc.ft == -2) = false := by
          cases h : (decide (i ≥ s.length) || sc.ft == -2) <;> simp_all
        simp only [hEndF, Bool.false_eq_true, ↓reduceIte]
        have hlt : i < s.length := by
          simp only [Bool.or_eq_true, decide_eq_true_eq, beq_iff_eq] at hEnd; omega
        by_cases hRem : sc.rem > 0
        · simp only [hRem, ↓reduceIte]
          have hkPos : (if sc.rem < s.length - i then sc.rem else s.length - i) > 0 := by
            split <;> omega
          exact ih k2 _ (i + if sc.rem < s.length - i then sc.rem else s.length - i)
            (by omega) (by omega)
        · simp only [hRem, ↓reduceIte]
          cases ht1 : vlqDecodeAt (sc.hb ++ (s.drop i).take 16) 0 with
          | none => rfl
          | some p1 =>
            rcases p1 with ⟨ty, tl⟩
            dsimp only
            split
            · rfl
            · cases hl1 : vlqDecodeAt (sc.hb ++ (s.drop i).take 16) tl with
              | none => rfl
              | some p2 =>
                rcases p2 with ⟨flen, lend⟩
                dsimp only
                split
                · rename_i hAdv
                  exact ih k2 _ (i + (lend - sc.hb.length)) (by omega) (by omega)
                · rfl

/-- Scan a list of response chunks in order (`lib/acr_h3.aln:597-598`). -/
def scanAll (sc : H3Scan) : List (List Nat) → H3Scan
  | [] => sc
  | c :: cs => scanAll (scanChunk sc c 0) cs

/-- Once `ft = -2` (malformed or forbidden frame header), `scanChunk` is absorbing:
    it returns `sc` unchanged without consuming any trailing `DATA` bytes. -/
theorem scanChunk_malformed_absorbing (sc : H3Scan) (s : List Nat) (i : Nat)
    (h : sc.ft = -2) : scanChunk sc s i = sc := by
  unfold scanChunk scanChunkAux
  have hc : (decide (i ≥ s.length) || sc.ft == -2) = true := by simp [h]
  simp [hc]

/-- `scanAll` preserves `ft = -2` across arbitrarily many subsequent chunks (even oversized `DATA`). -/
theorem scanAll_malformed_absorbing (sc : H3Scan) (chunks : List (List Nat))
    (h : sc.ft = -2) : scanAll sc chunks = sc := by
  induction chunks with
  | nil => rfl
  | cons c cs ih =>
    unfold scanAll
    rw [scanChunk_malformed_absorbing sc c 0 h]
    exact ih

/-- `scanChunk` at or past end of chunk is a no-op. -/
theorem scanChunk_end_of_slice (sc : H3Scan) (s : List Nat) (i : Nat)
    (h : i ≥ s.length) : scanChunk sc s i = sc := by
  unfold scanChunk scanChunkAux
  have hc : (decide (i ≥ s.length) || sc.ft == -2) = true := by simp [h]
  simp [hc]

/-- `scanChunkAux` never decreases `dataBytes` for any fuel. -/
theorem scanChunkAux_data_monotone (fuel : Nat) (sc : H3Scan) (s : List Nat) (i : Nat) :
    sc.dataBytes ≤ (scanChunkAux fuel sc s i).dataBytes := by
  induction fuel generalizing sc i with
  | zero => exact Nat.le_refl _
  | succ f ih =>
    unfold scanChunkAux
    split
    · exact Nat.le_refl _
    · split
      · dsimp only
        have hstep : sc.dataBytes ≤
            (if sc.ft == 0 then sc.dataBytes + (if sc.rem < s.length - i then sc.rem else s.length - i)
             else sc.dataBytes) := by
          split <;> omega
        exact Nat.le_trans hstep (ih
          { ft := sc.ft
            rem := sc.rem - if sc.rem < s.length - i then sc.rem else s.length - i
            dataBytes := if sc.ft == 0 then sc.dataBytes + (if sc.rem < s.length - i then sc.rem else s.length - i) else sc.dataBytes
            hb := [] }
          (i + if sc.rem < s.length - i then sc.rem else s.length - i))
      · dsimp only
        cases ht1 : vlqDecodeAt (sc.hb ++ (s.drop i).take 16) 0 with
        | none =>
          dsimp only
          split <;> exact Nat.le_refl _
        | some p1 =>
          rcases p1 with ⟨ty, tl⟩
          dsimp only
          split
          · exact Nat.le_refl _
          · cases hl1 : vlqDecodeAt (sc.hb ++ (s.drop i).take 16) tl with
            | none => exact Nat.le_refl _
            | some p2 =>
              rcases p2 with ⟨flen, lend⟩
              dsimp only
              split
              · exact ih { ft := Int.ofNat ty, rem := flen, dataBytes := sc.dataBytes, hb := [] }
                  (i + (lend - sc.hb.length))
              · exact Nat.le_refl _

/-- `scanChunk` never decreases `dataBytes`. -/
theorem scanChunk_data_monotone (sc : H3Scan) (s : List Nat) (i : Nat) :
    sc.dataBytes ≤ (scanChunk sc s i).dataBytes :=
  scanChunkAux_data_monotone _ sc s i

/-- `scanAll` never decreases `dataBytes`. -/
theorem scanAll_data_monotone (sc : H3Scan) (chunks : List (List Nat)) :
    sc.dataBytes ≤ (scanAll sc chunks).dataBytes := by
  induction chunks generalizing sc with
  | nil => exact Nat.le_refl _
  | cons c cs ih =>
    unfold scanAll
    exact Nat.le_trans (scanChunk_data_monotone sc c 0) (ih (scanChunk sc c 0))

/-- At a frame boundary (`rem = 0, hb = []`), decoding a forbidden frame type (`reqForbidden ty`)
    immediately sets `ft = -2` and stops counting `dataBytes` (even if huge `DATA` follows in the
    same chunk!). -/
theorem scanChunk_forbidden_type_sets_neg2 (sc : H3Scan) (s : List Nat) (i ty tl : Nat)
    (hi : i < s.length) (hnotBad : sc.ft ≠ -2) (hrem : sc.rem = 0) (hhb : sc.hb = [])
    (ht1 : vlqDecodeAt ((s.drop i).take 16) 0 = some (ty, tl))
    (hforb : reqForbidden (Int.ofNat ty) = true) :
    let sc' := scanChunk sc s i
    sc'.ft = -2 ∧ sc'.dataBytes = sc.dataBytes := by
  dsimp only
  unfold scanChunk scanChunkAux
  have hcEnd : (decide (i ≥ s.length) || sc.ft == -2) = false := by
    have h1 : ¬ (i ≥ s.length) := by omega
    simp [h1, hnotBad]
  have hrem0 : ¬ (sc.rem > 0) := by omega
  simp only [hcEnd, Bool.false_eq_true, ↓reduceIte, hrem0, hhb, List.nil_append, ht1]
  have hfail : (reqForbidden (Int.ofNat ty) ||
      (vlqDecodeAt ((s.drop i).take 16) tl).isNone &&
      decide (((s.drop i).take 16).length - tl ≥ 8)) = true := by
    rw [hforb]; rfl
  simp only [hfail, ↓reduceIte, and_self]

/-- At a frame boundary (`rem = 0, hb = []`) with `≥ 8` bytes whose first byte is an overflowing
    8-byte varint (`208 ≤ b0 < 256`), `scanChunk` immediately sets `ft = -2`. -/
theorem scanChunk_overflow_type_8b_sets_neg2 (sc : H3Scan) (s : List Nat) (i b0 : Nat)
    (hi : i + 8 ≤ s.length) (hnotBad : sc.ft ≠ -2) (hrem : sc.rem = 0) (hhb : sc.hb = [])
    (hget : ((s.drop i).take 16)[0]? = some b0) (hlo : 208 ≤ b0) (hhi : b0 < 256) :
    let sc' := scanChunk sc s i
    sc'.ft = -2 ∧ sc'.dataBytes = sc.dataBytes := by
  dsimp only
  have ht1 : vlqDecodeAt ((s.drop i).take 16) 0 = none :=
    vlqDecodeAt_none_of_overflow_8b _ 0 b0 hget hlo hhi
  have hlen : ((s.drop i).take 16).length - 0 ≥ 8 := by
    simp [List.length_take, List.length_drop]; omega
  unfold scanChunk scanChunkAux
  have hcEnd : (decide (i ≥ s.length) || sc.ft == -2) = false := by
    have h1 : ¬ (i ≥ s.length) := by omega
    simp [h1, hnotBad]
  have hrem0 : ¬ (sc.rem > 0) := by omega
  simp only [hcEnd, Bool.false_eq_true, ↓reduceIte, hrem0, hhb, List.nil_append, ht1]
  have hfail : (reqForbidden (-1) ||
      (none : Option (Nat × Nat)).isNone &&
      decide (((s.drop i).take 16).length - 0 ≥ 8)) = true := by
    simp only [Option.isNone_none, hlen, decide_true, Bool.and_self, Bool.or_true]
  simp only [hfail, ↓reduceIte, and_self]

/-- At a frame boundary (`rem = 0, hb = []`), a valid frame type `(ty, tl)` followed by `≥ 8` bytes
    starting with an overflowing 8-byte length varint (`208 ≤ bLen < 256`) sets `ft = -2`. -/
theorem scanChunk_overflow_len_8b_sets_neg2 (sc : H3Scan) (s : List Nat) (i ty tl bLen : Nat)
    (hi : i + tl + 8 ≤ s.length) (htlLe : tl ≤ 8) (hnotBad : sc.ft ≠ -2)
    (hrem : sc.rem = 0) (hhb : sc.hb = [])
    (ht1 : vlqDecodeAt ((s.drop i).take 16) 0 = some (ty, tl))
    (hgetLen : ((s.drop i).take 16)[tl]? = some bLen) (hlo : 208 ≤ bLen) (hhi : bLen < 256) :
    let sc' := scanChunk sc s i
    sc'.ft = -2 ∧ sc'.dataBytes = sc.dataBytes := by
  dsimp only
  have hl1 : vlqDecodeAt ((s.drop i).take 16) tl = none :=
    vlqDecodeAt_none_of_overflow_8b _ tl bLen hgetLen hlo hhi
  have hlen : ((s.drop i).take 16).length - tl ≥ 8 := by
    simp [List.length_take, List.length_drop]; omega
  unfold scanChunk scanChunkAux
  have hcEnd : (decide (i ≥ s.length) || sc.ft == -2) = false := by
    have h1 : ¬ (i ≥ s.length) := by omega
    simp [h1, hnotBad]
  have hrem0 : ¬ (sc.rem > 0) := by omega
  simp only [hcEnd, Bool.false_eq_true, ↓reduceIte, hrem0, hhb, List.nil_append, ht1, hl1]
  have hfail : (reqForbidden (Int.ofNat ty) ||
      (none : Option (Nat × Nat)).isNone &&
      decide (((s.drop i).take 16).length - tl ≥ 8)) = true := by
    simp only [Option.isNone_none, hlen, decide_true, Bool.and_self, Bool.or_true]
  simp only [hfail, ↓reduceIte, and_self]

/-- Exact raw stream byte cap in `read-response` (`lib/acr_h3.aln:607`):
    `min(67108864, cap + 131072)` when `cap ≥ 0`, else `67108864`. -/
def rawCap (cap : Int) : Nat :=
  if cap ≥ 0 && cap < Int.ofNat (RAW_MAX_CAP - RAW_HEADROOM)
  then cap.toNat + RAW_HEADROOM
  else RAW_MAX_CAP

/-- `rawCap` never exceeds 64 MiB (`67108864`). -/
theorem rawCap_le_64MiB (cap : Int) : rawCap cap ≤ RAW_MAX_CAP := by
  unfold rawCap RAW_MAX_CAP RAW_HEADROOM
  split <;> rename_i h
  · simp only [Bool.and_eq_true, decide_eq_true_eq] at h
    have hnum : Int.ofNat (67108864 - 131072) = 66977792 := rfl
    rw [hnum] at h
    omega
  · exact Nat.le_refl _

/-- Uncapped requests (`cap < 0`) use the 64 MiB raw ceiling. -/
theorem rawCap_neg_eq_64MiB {cap : Int} (h : cap < 0) : rawCap cap = RAW_MAX_CAP := by
  unfold rawCap
  have h1 : ¬ (cap ≥ 0) := by omega
  simp [h1]

/-- For every `cap ≥ 0`, `rawCap cap = min 67108864 (cap.toNat + 131072)`. -/
theorem rawCap_nonneg_eq_min {cap : Int} (h : cap ≥ 0) :
    rawCap cap = if cap.toNat + RAW_HEADROOM ≤ RAW_MAX_CAP
                 then cap.toNat + RAW_HEADROOM else RAW_MAX_CAP := by
  unfold rawCap RAW_MAX_CAP RAW_HEADROOM
  have hnum : Int.ofNat (67108864 - 131072) = 66977792 := rfl
  rw [hnum]
  by_cases hlt : cap < 66977792
  · have h1 : (decide (cap ≥ 0) && decide (cap < 66977792)) = true := by simp [h, hlt]
    simp only [h1, ↓reduceIte]
    split <;> omega
  · have h1 : (decide (cap ≥ 0) && decide (cap < 66977792)) = false := by simp [h, hlt]
    simp only [h1, Bool.false_eq_true, ↓reduceIte]
    split <;> omega

/-- Structural-recursion core of `request-frame-code` (`lib/acr_h3.aln:548-556`). -/
def requestFrameCodeAux : Nat → List Nat → Nat → Bool → Nat
  | 0, _, _, _ => 0
  | fuel + 1, bs, off, fromServer =>
    if off ≥ bs.length then 0
    else
      match vlqDecodeAt bs off with
      | none => 262
      | some (ft, tl) =>
        if ft == 5 then (if fromServer then 264 else 261)
        else if reqForbidden (Int.ofNat ft) then 261
        else
          match vlqDecodeAt bs tl with
          | none => 262
          | some (flen, lend) =>
            if flen > bs.length - lend then 262
            else requestFrameCodeAux fuel bs (lend + flen) fromServer

/-- Complete response/request frame validator (`lib/acr_h3.aln:548-556`):
    `PUSH_PROMISE (5)` -> `264` (server) / `261` (client); other forbidden -> `261`;
    truncated/overflowing varint or length past end -> `262`; valid -> `0`. -/
def requestFrameCode (bs : List Nat) (off : Nat) (fromServer : Bool) : Nat :=
  requestFrameCodeAux (bs.length - off + 1) bs off fromServer

/-- Fuel-sufficiency proof: `requestFrameCodeAux` never exhausts fuel when `fuel ≥ bs.length - off + 1`,
    guaranteeing zero silent fuel-exhaustion false passes (`0`). -/
theorem requestFrameCodeAux_fuel_irrelevant (f1 f2 : Nat) (bs : List Nat) (off : Nat)
    (fromServer : Bool) (hf1 : bs.length - off + 1 ≤ f1) (hf2 : bs.length - off + 1 ≤ f2) :
    requestFrameCodeAux f1 bs off fromServer = requestFrameCodeAux f2 bs off fromServer := by
  induction f1 generalizing f2 off with
  | zero => omega
  | succ k1 ih =>
    cases f2 with
    | zero => omega
    | succ k2 =>
      unfold requestFrameCodeAux
      by_cases hEnd : off ≥ bs.length
      · simp only [hEnd, ↓reduceIte]
      · simp only [hEnd, ↓reduceIte]
        cases ht1 : vlqDecodeAt bs off with
        | none => rfl
        | some p1 =>
          rcases p1 with ⟨ft, tl⟩
          dsimp only
          split
          · rfl
          · split
            · rfl
            · cases hl1 : vlqDecodeAt bs tl with
              | none => rfl
              | some p2 =>
                rcases p2 with ⟨flen, lend⟩
                dsimp only
                split
                · rfl
                · have hb1 := vlqDecodeAt_bounds ht1
                  have hb2 := vlqDecodeAt_bounds hl1
                  exact ih k2 (lend + flen) (by omega) (by omega)

/-- Server `PUSH_PROMISE` (`ft = 5`) closes the connection with `H3_ID_ERROR` (264). -/
theorem requestFrameCode_server_push_promise (bs : List Nat) (off tl : Nat)
    (hoff : off < bs.length) (ht1 : vlqDecodeAt bs off = some (5, tl)) :
    requestFrameCode bs off true = 264 := by
  unfold requestFrameCode requestFrameCodeAux
  have hnotEnd : ¬ (off ≥ bs.length) := by omega
  simp [hnotEnd, ht1]

/-- Client `PUSH_PROMISE` (`ft = 5`) closes the connection with `H3_FRAME_UNEXPECTED` (261). -/
theorem requestFrameCode_client_push_promise (bs : List Nat) (off tl : Nat)
    (hoff : off < bs.length) (ht1 : vlqDecodeAt bs off = some (5, tl)) :
    requestFrameCode bs off false = 261 := by
  unfold requestFrameCode requestFrameCodeAux
  have hnotEnd : ¬ (off ≥ bs.length) := by omega
  simp [hnotEnd, ht1]

/-- Any other forbidden frame type (`reqForbidden ft ∧ ft ≠ 5`) closes with `H3_FRAME_UNEXPECTED` (261). -/
theorem requestFrameCode_forbidden_other (bs : List Nat) (off ft tl : Nat) (fromServer : Bool)
    (hoff : off < bs.length) (ht1 : vlqDecodeAt bs off = some (ft, tl))
    (hne5 : ft ≠ 5) (hforb : reqForbidden (Int.ofNat ft) = true) :
    requestFrameCode bs off fromServer = 261 := by
  unfold requestFrameCode requestFrameCodeAux
  have hnotEnd : ¬ (off ≥ bs.length) := by omega
  have hne5B : (ft == 5) = false := by simp [hne5]
  simp only [hnotEnd, ↓reduceIte, ht1, hne5B, Bool.false_eq_true, hforb]

/-- Any undecodable/overflowing type varint closes with `H3_FRAME_ERROR` (262). -/
theorem requestFrameCode_bad_type_262 (bs : List Nat) (off : Nat) (fromServer : Bool)
    (hoff : off < bs.length) (ht1 : vlqDecodeAt bs off = none) :
    requestFrameCode bs off fromServer = 262 := by
  unfold requestFrameCode requestFrameCodeAux
  have hnotEnd : ¬ (off ≥ bs.length) := by omega
  simp [hnotEnd, ht1]

/-- A non-forbidden type followed by an undecodable/overflowing length varint closes with `H3_FRAME_ERROR` (262). -/
theorem requestFrameCode_bad_len_262 (bs : List Nat) (off ft tl : Nat) (fromServer : Bool)
    (hoff : off < bs.length) (ht1 : vlqDecodeAt bs off = some (ft, tl))
    (hnotForb : reqForbidden (Int.ofNat ft) = false) (hl1 : vlqDecodeAt bs tl = none) :
    requestFrameCode bs off fromServer = 262 := by
  unfold requestFrameCode requestFrameCodeAux
  have hnotEnd : ¬ (off ≥ bs.length) := by omega
  have hne5 : ft ≠ 5 := by
    intro h5; subst h5; simp [reqForbidden_push_promise_true] at hnotForb
  have hne5B : (ft == 5) = false := by simp [hne5]
  simp only [hnotEnd, ↓reduceIte, ht1, hne5B, Bool.false_eq_true, hnotForb, hl1]

/-- Decision status of `read-response` (`lib/acr_h3.aln:609-614`). -/
inductive ReadRespStatus where
  | okComplete
  | cancelCapOrTimeout
  | resetOrFail
  | needMore
  deriving DecidableEq, Repr

/-- Exact branching condition of `read-response` (`lib/acr_h3.aln:609-611`):
    `sc.ft = -2` is guarded out of Branch 1 so malformed/forbidden frame headers ALWAYS take
    Branch 2 (`.okComplete`), routing to `finish-response` -> `request-frame-code` connection close. -/
def readRespCheck (total : Nat) (sc : H3Scan) (fin : Bool) (cap : Int) (leftMs : Int) :
    ReadRespStatus :=
  let raw := rawCap cap
  if sc.ft != -2 && (total > raw || (cap ≥ 0 && sc.dataBytes > cap.toNat)) then
    .cancelCapOrTimeout
  else if fin || sc.ft == -2 then
    .okComplete
  else if leftMs ≤ 0 then
    .cancelCapOrTimeout
  else
    .needMore

/-- EXPLICIT MUTATED NEGATIVE CONTROL (`readRespCheckBadOrder`): omits the `sc.ft != -2` guard
    from Branch 1, checking `total > raw || data > cap` BEFORE `sc.ft == -2`. -/
def readRespCheckBadOrder (total : Nat) (sc : H3Scan) (fin : Bool) (cap : Int) (leftMs : Int) :
    ReadRespStatus :=
  let raw := rawCap cap
  if total > raw || (cap ≥ 0 && sc.dataBytes > cap.toNat) then
    .cancelCapOrTimeout
  else if fin || sc.ft == -2 then
    .okComplete
  else if leftMs ≤ 0 then
    .cancelCapOrTimeout
  else
    .needMore

/-- Action taken by `finish-response` (`lib/acr_h3.aln:1621-1632`). -/
inductive FinishAction where
  | connClose (code : Nat)
  | parsedOk
  | streamCancel268
  | silentNil
  deriving DecidableEq, Repr

/-- Exact dispatch of `finish-response` (`lib/acr_h3.aln:1621-1632`). -/
def finishResponseDecision (st : ReadRespStatus) (wire : List Nat) (fromServer : Bool)
    (parseOk : Bool) : FinishAction :=
  let ok := st == .okComplete
  let code := if ok then requestFrameCode wire 0 fromServer else 0
  if code > 0 then .connClose code
  else if ok && parseOk then .parsedOk
  else if st == .cancelCapOrTimeout then .streamCancel268
  else .silentNil

/-- Headline P3-1 (STRICT PRECEDENCE OF `ft = -2`):
    Whenever `sc.ft = -2`, `readRespCheck` ALWAYS returns `.okComplete`, EVEN IF `total > rawCap cap`,
    `sc.dataBytes > cap`, `fin = false`, or `leftMs ≤ 0`! -/
theorem readRespCheck_ft_neg2_strict_precedence (total : Nat) (sc : H3Scan) (fin : Bool)
    (cap leftMs : Int) (h : sc.ft = -2) :
    readRespCheck total sc fin cap leftMs = .okComplete := by
  unfold readRespCheck
  simp [h]

/-- Unconditional safety half (NO `hcode` assumption): whenever `sc.ft = -2`, `finishResponseDecision`
    NEVER emits `.streamCancel268`, regardless of `total`, `cap`, `fin`, `leftMs`, `wire`, or `parseOk`. -/
theorem finishResponse_ft_neg2_never_streamCancel268 (total : Nat) (sc : H3Scan)
    (fin : Bool) (cap leftMs : Int) (wire : List Nat) (fromServer parseOk : Bool)
    (hbad : sc.ft = -2) :
    finishResponseDecision (readRespCheck total sc fin cap leftMs) wire fromServer parseOk ≠
      .streamCancel268 := by
  rw [readRespCheck_ft_neg2_strict_precedence total sc fin cap leftMs hbad]
  unfold finishResponseDecision
  by_cases h1 : requestFrameCode wire 0 fromServer > 0
  · simp [h1]
  · cases parseOk <;> simp [h1]

/-- Headline P3-2 (Conditional helper): when `sc.ft = -2` and `requestFrameCode wire 0 fromServer > 0`,
    `finishResponseDecision` ALWAYS emits `.connClose (requestFrameCode wire 0 fromServer)` and
    NEVER downgrades to `.streamCancel268`. (Discharged unconditionally for every scanned chunk
    sequence in `finishResponse_scanAll_neg2_routes_connClose` below!) -/
theorem finishResponse_ft_neg2_never_downgraded_to_cancel (total : Nat) (sc : H3Scan)
    (fin : Bool) (cap leftMs : Int) (wire : List Nat) (fromServer parseOk : Bool)
    (hbad : sc.ft = -2) (hcode : requestFrameCode wire 0 fromServer > 0) :
    finishResponseDecision (readRespCheck total sc fin cap leftMs) wire fromServer parseOk =
      .connClose (requestFrameCode wire 0 fromServer) := by
  rw [readRespCheck_ft_neg2_strict_precedence total sc fin cap leftMs hbad]
  unfold finishResponseDecision
  simp [hcode]

-- ----------------------------------------------------------------------------
-- Exact inductive coherence between incremental `scanChunk`/`scanAll` and
-- whole-wire `requestFrameCode` (discharging `hcode` unconditionally!)
-- ----------------------------------------------------------------------------

/-- Concatenate a chunk sequence into the assembled response wire (`bytes-concat`). -/
def joinBytes : List (List Nat) → List Nat
  | [] => []
  | c :: cs => c ++ joinBytes cs

/-- A buffered header fragment `hb` never holds a complete `(type, length)` pair. -/
def headerIncomplete (hb : List Nat) : Prop :=
  vlqDecodeAt hb 0 = none ∨
  ∀ ty tl, vlqDecodeAt hb 0 = some (ty, tl) → vlqDecodeAt hb tl = none

/-- Appending bytes preserves a successful `vlqDecodeAt`. -/
theorem vlqDecodeAt_append_some {xs ys : List Nat} {off v nextOff : Nat}
    (h : vlqDecodeAt xs off = some (v, nextOff)) :
    vlqDecodeAt (xs ++ ys) off = some (v, nextOff) := by
  unfold vlqDecodeAt at h ⊢
  cases hget : xs[off]? with
  | none => rw [hget] at h; cases h
  | some b0 =>
    rw [hget] at h
    dsimp only at h
    by_cases hok : (decide (off + vlqSizeAt b0 ≤ xs.length) && vlqByteOk b0) = true
    · simp only [hok, ↓reduceIte, Option.some.injEq, Prod.mk.injEq] at h
      simp only [Bool.and_eq_true, decide_eq_true_eq] at hok
      have hpos := vlqSizeAt_pos b0
      have hoffLt : off < xs.length := by omega
      have hgetApp : (xs ++ ys)[off]? = some b0 := by
        rw [List.getElem?_append_left hoffLt, hget]
      rw [hgetApp]
      dsimp only
      have hokApp : (decide (off + vlqSizeAt b0 ≤ (xs ++ ys).length) && vlqByteOk b0) = true := by
        simp [hok.2]; omega
      simp only [hokApp, ↓reduceIte, Option.some.injEq, Prod.mk.injEq]
      have hdrop : (xs ++ ys).drop (off + 1) = xs.drop (off + 1) ++ ys :=
        List.drop_append_of_le_length (by omega)
      have htake : (xs.drop (off + 1) ++ ys).take (vlqSizeAt b0 - 1) =
          (xs.drop (off + 1)).take (vlqSizeAt b0 - 1) :=
        List.take_append_of_le_length (by simp [List.length_drop]; omega)
      rw [hdrop, htake]
      exact h
    · have hokF : (decide (off + vlqSizeAt b0 ≤ xs.length) && vlqByteOk b0) = false := by
        cases hc : (decide (off + vlqSizeAt b0 ≤ xs.length) && vlqByteOk b0) <;> simp_all
      simp only [hokF, Bool.false_eq_true, ↓reduceIte] at h
      cases h

/-- When `xs.length - off ≥ 8`, a failed `vlqDecodeAt xs off = none` is caused by an overflowing
    header byte (`vlqByteOk b0 = false`), so appending any suffix `ys` still returns `none`. -/
theorem vlqDecodeAt_append_none_of_ge8 {xs ys : List Nat} {off : Nat}
    (h : vlqDecodeAt xs off = none) (hge8 : xs.length - off ≥ 8) :
    vlqDecodeAt (xs ++ ys) off = none := by
  have hoffLt : off < xs.length := by omega
  have hget : xs[off]? = some xs[off] := List.getElem?_eq_getElem hoffLt
  have hgetApp : (xs ++ ys)[off]? = some xs[off] := by
    rw [List.getElem?_append_left hoffLt, hget]
  unfold vlqDecodeAt at h ⊢
  rw [hget] at h
  rw [hgetApp]
  dsimp only at h ⊢
  have hszLe : vlqSizeAt xs[off] ≤ 8 := vlqSizeAt_le_8 xs[off]
  have hfit : off + vlqSizeAt xs[off] ≤ xs.length := by omega
  cases hbok : vlqByteOk xs[off] with
  | true =>
    simp [hfit, hbok] at h
  | false =>
    simp

/-- If `vlqDecodeAt (xs ++ ys) off = some (v, nextOff)` finishes within `xs` (`nextOff ≤ xs.length`),
    then `vlqDecodeAt xs off = some (v, nextOff)`. -/
theorem vlqDecodeAt_prefix_of_le {xs ys : List Nat} {off v nextOff : Nat}
    (h : vlqDecodeAt (xs ++ ys) off = some (v, nextOff)) (hle : nextOff ≤ xs.length) :
    vlqDecodeAt xs off = some (v, nextOff) := by
  unfold vlqDecodeAt at h ⊢
  cases hgetApp : (xs ++ ys)[off]? with
  | none => rw [hgetApp] at h; cases h
  | some b0 =>
    rw [hgetApp] at h
    dsimp only at h
    by_cases hok : (decide (off + vlqSizeAt b0 ≤ (xs ++ ys).length) && vlqByteOk b0) = true
    · simp only [hok, ↓reduceIte, Option.some.injEq, Prod.mk.injEq] at h
      simp only [Bool.and_eq_true, decide_eq_true_eq] at hok
      have hpos := vlqSizeAt_pos b0
      have hoffLt : off < xs.length := by omega
      have hget : xs[off]? = some b0 := by
        rw [List.getElem?_append_left hoffLt] at hgetApp
        exact hgetApp
      rw [hget]
      dsimp only
      have hokXs : (decide (off + vlqSizeAt b0 ≤ xs.length) && vlqByteOk b0) = true := by
        have hEq : off + vlqSizeAt b0 = nextOff := h.2
        have hfitXs : off + vlqSizeAt b0 ≤ xs.length := by omega
        simp [hfitXs, hok.2]
      simp only [hokXs, ↓reduceIte, Option.some.injEq, Prod.mk.injEq]
      have hdrop : (xs ++ ys).drop (off + 1) = xs.drop (off + 1) ++ ys :=
        List.drop_append_of_le_length (by omega)
      have htake : (xs.drop (off + 1) ++ ys).take (vlqSizeAt b0 - 1) =
          (xs.drop (off + 1)).take (vlqSizeAt b0 - 1) :=
        List.take_append_of_le_length (by simp [List.length_drop]; omega)
      rw [hdrop, htake] at h
      exact h
    · have hokF : (decide (off + vlqSizeAt b0 ≤ (xs ++ ys).length) && vlqByteOk b0) = false :=
        Bool.eq_false_iff.mpr hok
      simp only [hokF, Bool.false_eq_true, ↓reduceIte] at h
      cases h

/-- Shifting a byte buffer by `off` shifts `vlqDecodeAt` offsets by `off`. -/
theorem vlqDecodeAt_shift (bs : List Nat) (off k : Nat) :
    vlqDecodeAt bs (off + k) =
      (vlqDecodeAt (bs.drop off) k).map (fun p => (p.1, off + p.2)) := by
  unfold vlqDecodeAt
  have hget : bs[off + k]? = (bs.drop off)[k]? := by
    rw [List.getElem?_drop]
  rw [hget]
  cases h : (bs.drop off)[k]? with
  | none => rfl
  | some b0 =>
    dsimp only
    have hkLt : k < (bs.drop off).length := by
      cases Nat.lt_or_ge k (bs.drop off).length with
      | inl hlt => exact hlt
      | inr hge => rw [List.getElem?_eq_none hge] at h; cases h
    have hdropLen : (bs.drop off).length = bs.length - off := List.length_drop
    have hoffLe : off ≤ bs.length := by omega
    have hlen : (off + k + vlqSizeAt b0 ≤ bs.length) ↔
        (k + vlqSizeAt b0 ≤ (bs.drop off).length) := by
      rw [hdropLen]; omega
    by_cases hcond : k + vlqSizeAt b0 ≤ (bs.drop off).length
    · have hcond' : off + k + vlqSizeAt b0 ≤ bs.length := hlen.mpr hcond
      by_cases hbok : vlqByteOk b0 = true
      · simp only [hcond, hcond', hbok, decide_true, Bool.and_self, ↓reduceIte, Option.map_some]
        have hdrop : bs.drop (off + k + 1) = (bs.drop off).drop (k + 1) := by
          rw [List.drop_drop, Nat.add_assoc]
        rw [hdrop, Nat.add_assoc]
      · have hbokF : vlqByteOk b0 = false := by cases hb : vlqByteOk b0 <;> simp_all
        simp [hbokF]
    · have hcond' : ¬ (off + k + vlqSizeAt b0 ≤ bs.length) := fun hc => hcond (hlen.mp hc)
      simp only [hcond, hcond', decide_false, Bool.false_and, Bool.false_eq_true, ↓reduceIte,
        Option.map_none]

/-- Shifting `requestFrameCodeAux` by `off` equals running on `bs.drop off`. -/
theorem requestFrameCodeAux_shift (fuel : Nat) (bs : List Nat) (off k : Nat) (fromServer : Bool) :
    requestFrameCodeAux fuel bs (off + k) fromServer =
      requestFrameCodeAux fuel (bs.drop off) k fromServer := by
  induction fuel generalizing k with
  | zero => rfl
  | succ f ih =>
    unfold requestFrameCodeAux
    have hge : (off + k ≥ bs.length) ↔ (k ≥ (bs.drop off).length) := by
      simp [List.length_drop]; omega
    by_cases hEnd : k ≥ (bs.drop off).length
    · have hEnd' : off + k ≥ bs.length := hge.mpr hEnd
      simp only [hEnd, hEnd', ↓reduceIte]
    · have hEnd' : ¬ (off + k ≥ bs.length) := fun hc => hEnd (hge.mp hc)
      simp only [hEnd, hEnd', ↓reduceIte]
      rw [vlqDecodeAt_shift bs off k]
      cases ht1 : vlqDecodeAt (bs.drop off) k with
      | none => rfl
      | some p1 =>
        rcases p1 with ⟨ft, tl⟩
        dsimp only [Option.map_some]
        split
        · rfl
        · split
          · rfl
          · rw [vlqDecodeAt_shift bs off tl]
            cases hl1 : vlqDecodeAt (bs.drop off) tl with
            | none => rfl
            | some p2 =>
              rcases p2 with ⟨flen, lend⟩
              dsimp only [Option.map_some]
              have hrem : (flen > bs.length - (off + lend)) ↔
                  (flen > (bs.drop off).length - lend) := by
                simp [List.length_drop]; omega
              by_cases hov : flen > (bs.drop off).length - lend
              · have hov' : flen > bs.length - (off + lend) := hrem.mpr hov
                simp only [hov, hov', ↓reduceIte]
              · have hov' : ¬ (flen > bs.length - (off + lend)) := fun hc => hov (hrem.mp hc)
                simp only [hov, hov', ↓reduceIte]
                rw [Nat.add_assoc]
                exact ih (lend + flen)

/-- Shifting `requestFrameCode` by `off` equals running on `bs.drop off` from `0`. -/
theorem requestFrameCode_shift (bs : List Nat) (off : Nat) (fromServer : Bool) :
    requestFrameCode bs off fromServer = requestFrameCode (bs.drop off) 0 fromServer := by
  unfold requestFrameCode
  have h1 := requestFrameCodeAux_shift (bs.length - off + 1) bs off 0 fromServer
  simp only [Nat.add_zero] at h1
  rw [h1]
  have hlen : (bs.drop off).length - 0 + 1 = bs.length - off + 1 := by
    simp [List.length_drop]
  rw [hlen]

/-- Exact inductive coherence invariant linking incremental scanner state `sc` after prefix `pre`
    to whole-wire validation `requestFrameCode (pre ++ suf) 0 fromServer` for EVERY suffix `suf`. -/
def ScanCoherent (pre : List Nat) (sc : H3Scan) : Prop :=
  if sc.ft = -2 then
    ∀ (suf : List Nat) (fromServer : Bool),
      let code := requestFrameCode (pre ++ suf) 0 fromServer
      code = 261 ∨ code = 262 ∨ code = 264
  else if sc.rem > 0 then
    sc.hb = [] ∧
    ∀ (suf : List Nat) (fromServer : Bool), sc.rem ≤ suf.length →
      requestFrameCode (pre ++ suf) 0 fromServer = requestFrameCode (suf.drop sc.rem) 0 fromServer
  else
    headerIncomplete sc.hb ∧
    ∀ (suf : List Nat) (fromServer : Bool),
      requestFrameCode (pre ++ suf) 0 fromServer = requestFrameCode (sc.hb ++ suf) 0 fromServer

/-- `H3Scan.init` is coherent with the empty prefix `[]`. -/
theorem scanCoherent_init : ScanCoherent [] H3Scan.init := by
  unfold ScanCoherent H3Scan.init
  simp only [show ((-1 : Int) ≠ -2) by decide, ↓reduceIte, show ¬ (0 > 0) by decide]
  exact ⟨Or.inl rfl, fun _ _ => trivial⟩

/-- `scanChunkAux` preserves `ScanCoherent` across every byte, frame boundary, and header split. -/
theorem scanChunkAux_coherent (fuel : Nat) (pre : List Nat) (sc : H3Scan) (s : List Nat) (i : Nat)
    (hi : i ≤ s.length) (hfuel : s.length - i + 1 ≤ fuel)
    (hcoh : ScanCoherent (pre ++ s.take i) sc) :
    ScanCoherent (pre ++ s) (scanChunkAux fuel sc s i) := by
  induction fuel generalizing sc i with
  | zero => omega
  | succ f ih =>
    unfold scanChunkAux
    by_cases hEnd : (decide (i ≥ s.length) || sc.ft == -2) = true
    · simp only [hEnd, ↓reduceIte]
      simp only [Bool.or_eq_true, decide_eq_true_eq, beq_iff_eq] at hEnd
      rcases hEnd with hge | hbad
      · have heq : i = s.length := by omega
        subst heq
        simpa [List.take_length] using hcoh
      · unfold ScanCoherent at hcoh ⊢
        simp only [hbad, ↓reduceIte] at hcoh ⊢
        intro suf fromServer
        have hsplit : (pre ++ s) ++ suf = (pre ++ s.take i) ++ (s.drop i ++ suf) := by
          rw [List.append_assoc, List.append_assoc, ← List.append_assoc (s.take i),
              List.take_append_drop]
        rw [hsplit]
        exact hcoh (s.drop i ++ suf) fromServer
    · have hEndF : (decide (i ≥ s.length) || sc.ft == -2) = false := by
        cases hc : (decide (i ≥ s.length) || sc.ft == -2) <;> simp_all
      simp only [hEndF, Bool.false_eq_true, ↓reduceIte]
      have hlt : i < s.length := by
        simp only [Bool.or_eq_true, decide_eq_true_eq, beq_iff_eq] at hEnd; omega
      have hnotBad : sc.ft ≠ -2 := by
        intro hb; simp [hb] at hEnd
      by_cases hRem : sc.rem > 0
      · simp only [hRem, ↓reduceIte]
        let k := if sc.rem < s.length - i then sc.rem else s.length - i
        have hkPos : k > 0 := by dsimp only [k]; split <;> omega
        have hkLeRem : k ≤ sc.rem := by dsimp only [k]; split <;> omega
        have hkLeAvail : k ≤ s.length - i := by dsimp only [k]; split <;> omega
        have hcohRem : sc.hb = [] ∧
            ∀ (suf : List Nat) (fromServer : Bool), sc.rem ≤ suf.length →
              requestFrameCode ((pre ++ s.take i) ++ suf) 0 fromServer =
                requestFrameCode (suf.drop sc.rem) 0 fromServer := by
          unfold ScanCoherent at hcoh
          simp only [hnotBad, ↓reduceIte, hRem] at hcoh
          exact hcoh
        have htakeAdd : pre ++ s.take (i + k) = (pre ++ s.take i) ++ (s.drop i).take k := by
          rw [List.take_add, List.append_assoc]
        have hchunkLen : ((s.drop i).take k).length = k := by
          simp [List.length_take, List.length_drop]; omega
        apply ih
          { ft := sc.ft
            rem := sc.rem - k
            dataBytes := if sc.ft == 0 then sc.dataBytes + k else sc.dataBytes
            hb := [] }
          (i + k) (by omega) (by omega)
        unfold ScanCoherent
        simp only [hnotBad, ↓reduceIte]
        by_cases hRem2 : sc.rem - k > 0
        · simp only [hRem2, ↓reduceIte]
          refine ⟨trivial, ?_⟩
          intro suf fromServer hsuf
          rw [htakeAdd, List.append_assoc]
          have hlen' : sc.rem ≤ ((s.drop i).take k ++ suf).length := by
            simp [hchunkLen]; omega
          rw [hcohRem.2 ((s.drop i).take k ++ suf) fromServer hlen']
          have hdrop : ((s.drop i).take k ++ suf).drop sc.rem = suf.drop (sc.rem - k) := by
            rw [List.drop_append, hchunkLen]
            have h1 : ((s.drop i).take k).drop sc.rem = [] :=
              List.drop_eq_nil_of_le (by omega)
            simp [h1]
          rw [hdrop]
        · simp only [hRem2, ↓reduceIte]
          refine ⟨Or.inl rfl, ?_⟩
          intro suf fromServer
          have hkeq : k = sc.rem := by omega
          rw [htakeAdd, List.append_assoc]
          have hlen' : sc.rem ≤ ((s.drop i).take k ++ suf).length := by
            simp [hchunkLen]; omega
          rw [hcohRem.2 ((s.drop i).take k ++ suf) fromServer hlen']
          have hdrop : ((s.drop i).take k ++ suf).drop sc.rem = suf := by
            rw [List.drop_append, hchunkLen, hkeq]
            have h1 : ((s.drop i).take sc.rem).drop sc.rem = [] :=
              List.drop_eq_nil_of_le (by simp [List.length_take, List.length_drop]; omega)
            simp [h1]
          rw [hdrop, List.nil_append]
      · simp only [hRem, ↓reduceIte]
        have hcoh0 : headerIncomplete sc.hb ∧
            ∀ (suf : List Nat) (fromServer : Bool),
              requestFrameCode ((pre ++ s.take i) ++ suf) 0 fromServer =
                requestFrameCode (sc.hb ++ suf) 0 fromServer := by
          unfold ScanCoherent at hcoh
          simp only [hnotBad, ↓reduceIte, hRem] at hcoh
          exact hcoh
        have htailEq : ∀ suf : List Nat,
            sc.hb ++ (s.drop i ++ suf) = (sc.hb ++ (s.drop i).take 16) ++ ((s.drop i).drop 16 ++ suf) := by
          intro suf
          rw [List.append_assoc, ← List.append_assoc ((s.drop i).take 16),
              List.take_append_drop]
        have hpreEq : ∀ suf : List Nat,
            (pre ++ s) ++ suf = (pre ++ s.take i) ++ (s.drop i ++ suf) := by
          intro suf
          rw [List.append_assoc, List.append_assoc, ← List.append_assoc (s.take i),
              List.take_append_drop]
        generalize hbDef : sc.hb ++ (s.drop i).take 16 = b
        have htailEq' : ∀ suf : List Nat,
            sc.hb ++ (s.drop i ++ suf) = b ++ ((s.drop i).drop 16 ++ suf) := by
          intro suf; rw [← hbDef]; exact htailEq suf
        cases ht1 : vlqDecodeAt b 0 with
        | none =>
          dsimp only [ht1]
          have hrfNeg1 : reqForbidden (-1) = false := reqForbidden_neg_false (by omega)
          by_cases hge8 : b.length ≥ 8
          · have hcond : (reqForbidden (-1) ||
                (none : Option (Nat × Nat)).isNone && decide (b.length - 0 ≥ 8)) = true := by
              simp [hrfNeg1]; omega
            simp only [hcond, ↓reduceIte]
            unfold ScanCoherent
            simp only [↓reduceIte]
            intro suf fromServer
            rw [hpreEq suf, hcoh0.2 (s.drop i ++ suf) fromServer, htailEq' suf]
            have hnone : vlqDecodeAt (b ++ ((s.drop i).drop 16 ++ suf)) 0 = none :=
              vlqDecodeAt_append_none_of_ge8 ht1 (by omega)
            have hpos : 0 < (b ++ ((s.drop i).drop 16 ++ suf)).length := by
              simp only [List.length_append]; omega
            rw [requestFrameCode_bad_type_262 _ 0 fromServer hpos hnone]
            right; left; rfl
          · have hcond : (reqForbidden (-1) ||
                (none : Option (Nat × Nat)).isNone && decide (b.length - 0 ≥ 8)) = false := by
              simp [hrfNeg1]; omega
            simp only [hcond, Bool.false_eq_true, ↓reduceIte]
            have hdropLt16 : (s.drop i).length < 16 := by
              have hblen : b.length = sc.hb.length + ((s.drop i).take 16).length := by
                rw [← hbDef]; exact List.length_append
              rw [List.length_take] at hblen
              omega
            have htakeAll : (s.drop i).take 16 = s.drop i :=
              List.take_of_length_le (by omega)
            have hbeq : sc.hb ++ s.drop i = b := by
              rw [← hbDef, htakeAll]
            unfold ScanCoherent
            simp only [hnotBad, ↓reduceIte, show ¬ (0 > 0) by decide]
            refine ⟨?_, ?_⟩
            · rw [hbeq]; exact Or.inl ht1
            · intro suf fromServer
              rw [hpreEq suf, hcoh0.2 (s.drop i ++ suf) fromServer, List.append_assoc]
        | some p1 =>
          rcases p1 with ⟨ty, tl⟩
          dsimp only [ht1]
          have hb1 := vlqDecodeAt_bounds ht1
          have hl1cases : vlqDecodeAt b tl = none ∨ ∃ flen lend, vlqDecodeAt b tl = some (flen, lend) := by
            cases vlqDecodeAt b tl with
            | none => exact Or.inl rfl
            | some p => exact Or.inr ⟨p.1, p.2, rfl⟩
          rcases hl1cases with hl1 | ⟨flen, lend, hl1⟩
          · simp only [hl1]
            by_cases hfail : (reqForbidden (Int.ofNat ty) ||
                (none : Option (Nat × Nat)).isNone && decide (b.length - tl ≥ 8)) = true
            · simp only [hfail, ↓reduceIte]
              unfold ScanCoherent
              simp only [↓reduceIte]
              intro suf fromServer
              rw [hpreEq suf, hcoh0.2 (s.drop i ++ suf) fromServer, htailEq' suf]
              let full := b ++ ((s.drop i).drop 16 ++ suf)
              have ht1Full : vlqDecodeAt full 0 = some (ty, tl) := vlqDecodeAt_append_some ht1
              have hpos : 0 < full.length := by
                have : b.length ≤ full.length := by simp [full]
                omega
              by_cases hforb : reqForbidden (Int.ofNat ty) = true
              · by_cases h5 : ty = 5
                · subst h5
                  cases fromServer with
                  | true =>
                    rw [requestFrameCode_server_push_promise full 0 tl hpos ht1Full]
                    right; right; rfl
                  | false =>
                    rw [requestFrameCode_client_push_promise full 0 tl hpos ht1Full]
                    left; rfl
                · rw [requestFrameCode_forbidden_other full 0 ty tl fromServer hpos ht1Full h5 hforb]
                  left; rfl
              · have hforbF : reqForbidden (Int.ofNat ty) = false := by
                  cases hf : reqForbidden (Int.ofNat ty) <;> simp_all
                have hge8 : b.length - tl ≥ 8 := by
                  rw [hforbF] at hfail
                  simp at hfail
                  exact hfail
                have hl1Full : vlqDecodeAt full tl = none :=
                  vlqDecodeAt_append_none_of_ge8 hl1 hge8
                rw [requestFrameCode_bad_len_262 full 0 ty tl fromServer hpos ht1Full hforbF hl1Full]
                right; left; rfl
            · have hfailF : (reqForbidden (Int.ofNat ty) ||
                  (none : Option (Nat × Nat)).isNone && decide (b.length - tl ≥ 8)) = false :=
                Bool.eq_false_iff.mpr hfail
              simp only [hfailF, Bool.false_eq_true, ↓reduceIte]
              have hlt8 : b.length - tl < 8 := by
                simp only [Bool.or_eq_false_iff, Option.isNone_none, Bool.true_and,
                  decide_eq_false_iff_not] at hfailF
                omega
              have hdropLt16 : (s.drop i).length < 16 := by
                have hblen : b.length = sc.hb.length + ((s.drop i).take 16).length := by
                  rw [← hbDef]; exact List.length_append
                rw [List.length_take] at hblen
                omega
              have htakeAll : (s.drop i).take 16 = s.drop i :=
                List.take_of_length_le (by omega)
              have hbeq : sc.hb ++ s.drop i = b := by
                rw [← hbDef, htakeAll]
              unfold ScanCoherent
              simp only [hnotBad, ↓reduceIte, show ¬ (0 > 0) by decide]
              refine ⟨?_, ?_⟩
              · rw [hbeq]
                right
                intro ty' tl' ht1'
                rw [ht1] at ht1'
                injection ht1' with hp
                injection hp with hty htl
                subst htl
                exact hl1
              · intro suf fromServer
                rw [hpreEq suf, hcoh0.2 (s.drop i ++ suf) fromServer, List.append_assoc]
          · simp only [hl1]
            have hb2 := vlqDecodeAt_bounds hl1
            by_cases hforb : reqForbidden (Int.ofNat ty) = true
            · have hfail : (reqForbidden (Int.ofNat ty) ||
                  (some (flen, lend) : Option (Nat × Nat)).isNone &&
                  decide (b.length - tl ≥ 8)) = true := by
                rw [hforb]; rfl
              simp only [hfail, ↓reduceIte]
              unfold ScanCoherent
              simp only [↓reduceIte]
              intro suf fromServer
              rw [hpreEq suf, hcoh0.2 (s.drop i ++ suf) fromServer, htailEq' suf]
              let full := b ++ ((s.drop i).drop 16 ++ suf)
              have ht1Full : vlqDecodeAt full 0 = some (ty, tl) := vlqDecodeAt_append_some ht1
              have hpos : 0 < full.length := by
                have : b.length ≤ full.length := by simp [full]
                omega
              by_cases h5 : ty = 5
              · subst h5
                cases fromServer with
                | true =>
                  rw [requestFrameCode_server_push_promise full 0 tl hpos ht1Full]
                  right; right; rfl
                | false =>
                  rw [requestFrameCode_client_push_promise full 0 tl hpos ht1Full]
                  left; rfl
              · rw [requestFrameCode_forbidden_other full 0 ty tl fromServer hpos ht1Full h5 hforb]
                left; rfl
            · have hforbF : reqForbidden (Int.ofNat ty) = false := by
                cases hf : reqForbidden (Int.ofNat ty) <;> simp_all
              have hfailF : (reqForbidden (Int.ofNat ty) ||
                  (some (flen, lend) : Option (Nat × Nat)).isNone &&
                  decide (b.length - tl ≥ 8)) = false := by
                rw [hforbF]; rfl
              simp only [hfailF, Bool.false_eq_true, ↓reduceIte]
              have hAdv : lend > sc.hb.length := by
                cases Nat.lt_or_ge sc.hb.length lend with
                | inl hltAdv => exact hltAdv
                | inr hle' =>
                  have ht1Hb : vlqDecodeAt sc.hb 0 = some (ty, tl) := by
                    rw [← hbDef] at ht1
                    exact vlqDecodeAt_prefix_of_le ht1 (by omega)
                  have hl1Hb : vlqDecodeAt sc.hb tl = some (flen, lend) := by
                    rw [← hbDef] at hl1
                    exact vlqDecodeAt_prefix_of_le hl1 hle'
                  rcases hcoh0.1 with hnone | hall
                  · rw [hnone] at ht1Hb; cases ht1Hb
                  · have hc := hall ty tl ht1Hb; rw [hc] at hl1Hb; cases hl1Hb
              simp only [hAdv, ↓reduceIte]
              let adv := lend - sc.hb.length
              have hadvPos : adv > 0 := by omega
              have hadvLe : adv ≤ ((s.drop i).take 16).length := by
                have hblen : b.length = sc.hb.length + ((s.drop i).take 16).length := by
                  rw [← hbDef]; exact List.length_append
                omega
              have hadvLeDrop : adv ≤ s.length - i := by
                rw [List.length_take, List.length_drop] at hadvLe; omega
              have htyNotBad : Int.ofNat ty ≠ -2 := by intro hc; cases hc
              have hne5 : ty ≠ 5 := by
                intro h5; subst h5; simp [reqForbidden_push_promise_true] at hforbF
              have hne5B : (ty == 5) = false := by simp [hne5]
              have hstepFrame : ∀ (suf : List Nat) (fromServer : Bool), flen ≤ suf.length →
                  requestFrameCode ((pre ++ s.take (i + adv)) ++ suf) 0 fromServer =
                    requestFrameCode (suf.drop flen) 0 fromServer := by
                intro suf fromServer hflenLe
                have htakeAdd : pre ++ s.take (i + adv) = (pre ++ s.take i) ++ (s.drop i).take adv := by
                  rw [List.take_add, List.append_assoc]
                rw [htakeAdd, List.append_assoc, hcoh0.2 ((s.drop i).take adv ++ suf) fromServer]
                have htakeMin : ((s.drop i).take 16).take adv = (s.drop i).take adv := by
                  rw [List.take_take]
                  have hmin : min adv 16 = adv := by
                    rw [List.length_take] at hadvLe; omega
                  rw [hmin]
                have hbTake : b.take lend = sc.hb ++ (s.drop i).take adv := by
                  rw [← hbDef, List.take_append, List.take_of_length_le (by omega), htakeMin]
                have hbTakeLen : (b.take lend).length = lend := by
                  rw [List.length_take]; omega
                have hbt1 : vlqDecodeAt (b.take lend) 0 = some (ty, tl) := by
                  have hsplitB : b = b.take lend ++ b.drop lend := (List.take_append_drop lend b).symm
                  rw [hsplitB] at ht1
                  exact vlqDecodeAt_prefix_of_le ht1 (by omega)
                have hbl1 : vlqDecodeAt (b.take lend) tl = some (flen, lend) := by
                  have hsplitB : b = b.take lend ++ b.drop lend := (List.take_append_drop lend b).symm
                  rw [hsplitB] at hl1
                  exact vlqDecodeAt_prefix_of_le hl1 (by omega)
                let w := sc.hb ++ ((s.drop i).take adv ++ suf)
                have hwEq : w = b.take lend ++ suf := by
                  dsimp only [w]; rw [hbTake, List.append_assoc]
                have hwt1 : vlqDecodeAt w 0 = some (ty, tl) := by
                  rw [hwEq]; exact vlqDecodeAt_append_some hbt1
                have hwl1 : vlqDecodeAt w tl = some (flen, lend) := by
                  rw [hwEq]; exact vlqDecodeAt_append_some hbl1
                have hwLen : w.length = lend + suf.length := by
                  rw [hwEq, List.length_append, hbTakeLen]
                have hwPos : ¬ (0 ≥ w.length) := by omega
                have hnotOver : ¬ (flen > w.length - lend) := by omega
                change requestFrameCode w 0 fromServer = requestFrameCode (suf.drop flen) 0 fromServer
                unfold requestFrameCode
                have hstep1 : requestFrameCodeAux (w.length - 0 + 1) w 0 fromServer =
                    requestFrameCodeAux (w.length - 0) w (lend + flen) fromServer := by
                  rw [requestFrameCodeAux]
                  simp only [hwPos, ↓reduceIte, hwt1, hne5B, Bool.false_eq_true, hforbF, hwl1, hnotOver]
                rw [hstep1]
                have hfuelIrr : requestFrameCodeAux (w.length - 0) w (lend + flen) fromServer =
                    requestFrameCodeAux (w.length - (lend + flen) + 1) w (lend + flen) fromServer :=
                  requestFrameCodeAux_fuel_irrelevant _ _ w (lend + flen) fromServer (by omega) (by omega)
                rw [hfuelIrr]
                change requestFrameCode w (lend + flen) fromServer =
                  requestFrameCode (suf.drop flen) 0 fromServer
                rw [requestFrameCode_shift w (lend + flen) fromServer]
                have hwDrop : w.drop (lend + flen) = suf.drop flen := by
                  rw [hwEq, List.drop_append, hbTakeLen]
                  have h1 : (b.take lend).drop (lend + flen) = [] :=
                    List.drop_eq_nil_of_le (by omega)
                  have h2 : lend + flen - lend = flen := by omega
                  simp [h1, h2]
                rw [hwDrop]
              apply ih
                { ft := Int.ofNat ty, rem := flen, dataBytes := sc.dataBytes, hb := [] }
                (i + adv) (by omega) (by omega)
              unfold ScanCoherent
              simp only [htyNotBad, ↓reduceIte]
              by_cases hflenPos : flen > 0
              · simp only [hflenPos, ↓reduceIte]
                exact ⟨trivial, hstepFrame⟩
              · simp only [hflenPos, ↓reduceIte]
                have hflen0 : flen = 0 := by omega
                refine ⟨Or.inl rfl, ?_⟩
                intro suf fromServer
                have hs := hstepFrame suf fromServer (by omega)
                simpa [hflen0] using hs

/-- Single-chunk coherence: `scanChunk` preserves `ScanCoherent`. -/
theorem scanChunk_coherent (pre c : List Nat) (sc : H3Scan) (hcoh : ScanCoherent pre sc) :
    ScanCoherent (pre ++ c) (scanChunk sc c 0) :=
  scanChunkAux_coherent (c.length - 0 + 1) pre sc c 0 (Nat.zero_le _) (Nat.le_refl _)
    (by simpa using hcoh)

/-- Multi-chunk coherence: `scanAll` preserves `ScanCoherent` across arbitrary chunk splits. -/
theorem scanAll_coherent (pre : List Nat) (sc : H3Scan) (cs : List (List Nat))
    (hcoh : ScanCoherent pre sc) :
    ScanCoherent (pre ++ joinBytes cs) (scanAll sc cs) := by
  induction cs generalizing pre sc with
  | nil => simpa [joinBytes, scanAll] using hcoh
  | cons c rest ih =>
    unfold scanAll joinBytes
    rw [← List.append_assoc]
    exact ih (pre ++ c) (scanChunk sc c 0) (scanChunk_coherent pre c sc hcoh)

/-- Headline P3-2a (EXACT SCANNER-VALIDATOR COHERENCE, NO `hcode` HYPOTHESIS):
    For ANY chunk sequence `cs` starting from `H3Scan.init`, if `scanAll H3Scan.init cs`
    reaches `ft = -2`, then `requestFrameCode (joinBytes cs) 0 fromServer` is GUARANTEED
    to be in `{261, 262, 264}` (`H3_FRAME_UNEXPECTED`, `H3_FRAME_ERROR`, `H3_ID_ERROR`)! -/
theorem scanAll_neg2_implies_requestFrameCode_err (cs : List (List Nat)) (fromServer : Bool)
    (hbad : (scanAll H3Scan.init cs).ft = -2) :
    let code := requestFrameCode (joinBytes cs) 0 fromServer
    code = 261 ∨ code = 262 ∨ code = 264 := by
  have hcoh := scanAll_coherent [] H3Scan.init cs scanCoherent_init
  unfold ScanCoherent at hcoh
  simp only [List.nil_append, hbad, ↓reduceIte] at hcoh
  have h0 := hcoh [] fromServer
  simpa using h0

/-- Immediate positive-code corollary of `scanAll_neg2_implies_requestFrameCode_err`. -/
theorem scanAll_neg2_implies_requestFrameCode_pos (cs : List (List Nat)) (fromServer : Bool)
    (hbad : (scanAll H3Scan.init cs).ft = -2) :
    requestFrameCode (joinBytes cs) 0 fromServer > 0 := by
  rcases scanAll_neg2_implies_requestFrameCode_err cs fromServer hbad with h | h | h <;> omega

/-- Headline P3-2b (UNCONDITIONAL FAIL-CLOSED CONNECTION-CLOSE ROUTING, NO `hcode` ASSUMPTION):
    For EVERY chunk sequence `cs` whose incremental scan reaches `ft = -2`, `readRespCheck`
    followed by `finishResponseDecision` on the joined wire `joinBytes cs` UNCONDITIONALLY emits
    `.connClose code` with `code ∈ {261, 262, 264}` (NEVER downgraded to `.streamCancel268`
    and NEVER dropped to `.silentNil` or `.parsedOk`), regardless of `total`, `cap`, `fin`,
    `leftMs`, or `parseOk`! -/
theorem finishResponse_scanAll_neg2_routes_connClose (cs : List (List Nat))
    (total : Nat) (fin : Bool) (cap leftMs : Int) (fromServer parseOk : Bool)
    (hbad : (scanAll H3Scan.init cs).ft = -2) :
    let code := requestFrameCode (joinBytes cs) 0 fromServer
    finishResponseDecision (readRespCheck total (scanAll H3Scan.init cs) fin cap leftMs)
      (joinBytes cs) fromServer parseOk = .connClose code ∧
    (code = 261 ∨ code = 262 ∨ code = 264) := by
  have herr := scanAll_neg2_implies_requestFrameCode_err cs fromServer hbad
  have hpos := scanAll_neg2_implies_requestFrameCode_pos cs fromServer hbad
  exact ⟨finishResponse_ft_neg2_never_downgraded_to_cancel total (scanAll H3Scan.init cs)
    fin cap leftMs (joinBytes cs) fromServer parseOk hbad hpos, herr⟩

/-- Single-chunk unconditional specialization of `finishResponse_scanAll_neg2_routes_connClose`. -/
theorem finishResponse_scanChunk_neg2_routes_connClose (s : List Nat)
    (total : Nat) (fin : Bool) (cap leftMs : Int) (fromServer parseOk : Bool)
    (hbad : (scanChunk H3Scan.init s 0).ft = -2) :
    let code := requestFrameCode s 0 fromServer
    finishResponseDecision (readRespCheck total (scanChunk H3Scan.init s 0) fin cap leftMs)
      s fromServer parseOk = .connClose code ∧
    (code = 261 ∨ code = 262 ∨ code = 264) := by
  have h := finishResponse_scanAll_neg2_routes_connClose [s] total fin cap leftMs fromServer parseOk
    (by simpa [scanAll] using hbad)
  simpa [scanAll, joinBytes] using h

/-- EXPLICIT NEGATIVE CONTROL: `readRespCheckBadOrder` downgrades a malformed/forbidden frame
    (`sc.ft = -2`) to `.streamCancel268` whenever `total > rawCap cap` OR `data > cap`! -/
theorem readRespCheckBadOrder_downgrades_to_cancel (total : Nat) (sc : H3Scan)
    (fin : Bool) (cap leftMs : Int) (wire : List Nat) (fromServer parseOk : Bool)
    (hover : total > rawCap cap ∨ (cap ≥ 0 ∧ sc.dataBytes > cap.toNat)) :
    finishResponseDecision (readRespCheckBadOrder total sc fin cap leftMs) wire fromServer parseOk =
      .streamCancel268 := by
  have hcond : (decide (total > rawCap cap) || (decide (cap ≥ 0) && decide (sc.dataBytes > cap.toNat))) = true := by
    rcases hover with h1 | ⟨h2, h3⟩
    · simp [h1]
    · simp [h2, h3]
  have hst : readRespCheckBadOrder total sc fin cap leftMs = .cancelCapOrTimeout := by
    unfold readRespCheckBadOrder
    simp [hcond]
  rw [hst]
  unfold finishResponseDecision
  simp

/-- When `sc.ft ≠ -2` and `total > rawCap cap`, `readRespCheck` cancels the stream immediately. -/
theorem readRespCheck_raw_exceeded_cancels (total : Nat) (sc : H3Scan) (fin : Bool)
    (cap leftMs : Int) (hne : sc.ft ≠ -2) (htot : total > rawCap cap) :
    readRespCheck total sc fin cap leftMs = .cancelCapOrTimeout := by
  unfold readRespCheck
  simp [hne, htot]

/-- When `sc.ft ≠ -2`, `cap ≥ 0`, and `sc.dataBytes > cap.toNat`, `readRespCheck` cancels the stream. -/
theorem readRespCheck_data_exceeded_cancels (total : Nat) (sc : H3Scan) (fin : Bool)
    (cap leftMs : Int) (hne : sc.ft ≠ -2) (hcap : cap ≥ 0) (hdata : sc.dataBytes > cap.toNat) :
    readRespCheck total sc fin cap leftMs = .cancelCapOrTimeout := by
  unfold readRespCheck
  simp [hne, hcap, hdata]

/-- Streaming execution of `read-response` over incoming `(chunk, fin)` deliveries
    (`lib/acr_h3.aln:604-616`), structurally recursive on `chunks`. -/
def readResponseStream (total : Nat) (sc : H3Scan) (fin : Bool) (cap leftMs : Int) :
    List (List Nat × Bool) → ReadRespStatus × Nat × H3Scan
  | [] =>
    match readRespCheck total sc fin cap leftMs with
    | .needMore => (.resetOrFail, total, sc)
    | st => (st, total, sc)
  | (c, f) :: rest =>
    match readRespCheck total sc fin cap leftMs with
    | .needMore =>
      readResponseStream (total + c.length) (scanChunk sc c 0) f cap leftMs rest
    | st => (st, total, sc)

/-- Headline P3-3 (BOUNDED RAW & DATA MEMORY ON ACCEPTED RESPONSES):
    Every `.okComplete` response returned by `readResponseStream` with `scOut.ft ≠ -2`
    strictly satisfies `totalOut ≤ rawCap cap ≤ 67108864` (and `totalOut ≤ cap + 131072`
    and `scOut.dataBytes ≤ cap` when `cap ≥ 0`), blocking 64 MiB GREASE amplification! -/
theorem readResponseStream_ok_bounded (total : Nat) (sc : H3Scan) (fin : Bool) (cap leftMs : Int)
    (chunks : List (List Nat × Bool)) :
    let res := readResponseStream total sc fin cap leftMs chunks
    res.1 = .okComplete → res.2.2.ft ≠ -2 →
    res.2.1 ≤ rawCap cap ∧ res.2.1 ≤ RAW_MAX_CAP ∧
    (cap ≥ 0 → res.2.2.dataBytes ≤ cap.toNat ∧ res.2.1 ≤ cap.toNat + RAW_HEADROOM) := by
  dsimp only
  have hokBase : ∀ (t : Nat) (s0 : H3Scan) (f0 : Bool),
      readRespCheck t s0 f0 cap leftMs = .okComplete → s0.ft ≠ -2 →
      t ≤ rawCap cap ∧ t ≤ RAW_MAX_CAP ∧
      (cap ≥ 0 → s0.dataBytes ≤ cap.toNat ∧ t ≤ cap.toNat + RAW_HEADROOM) := by
    intro t s0 f0 hchk hne
    unfold readRespCheck at hchk
    have hnotCancel : ¬ (t > rawCap cap ∨ (cap ≥ 0 ∧ s0.dataBytes > cap.toNat)) := by
      intro hor
      have hc : (s0.ft != -2 && (decide (t > rawCap cap) ||
          (decide (cap ≥ 0) && decide (s0.dataBytes > cap.toNat)))) = true := by
        rcases hor with h1 | ⟨h2, h3⟩
        · simp [hne, h1]
        · simp [hne, h2, h3]
      simp [hc] at hchk
    have htotLe : t ≤ rawCap cap := by omega
    refine ⟨htotLe, Nat.le_trans htotLe (rawCap_le_64MiB cap), ?_⟩
    intro hcap
    have hdLe : s0.dataBytes ≤ cap.toNat := by
      by_cases hd : s0.dataBytes > cap.toNat
      · exact absurd (Or.inr ⟨hcap, hd⟩) hnotCancel
      · omega
    have hrawEq := rawCap_nonneg_eq_min hcap
    have hrawLeAdd : rawCap cap ≤ cap.toNat + RAW_HEADROOM := by
      rw [hrawEq]; split <;> omega
    exact ⟨hdLe, Nat.le_trans htotLe hrawLeAdd⟩
  induction chunks generalizing total sc fin with
  | nil =>
    dsimp only [readResponseStream]
    cases hchk : readRespCheck total sc fin cap leftMs with
    | okComplete => intro _ hne; exact hokBase total sc fin hchk hne
    | cancelCapOrTimeout => intro h; cases h
    | resetOrFail => intro h; cases h
    | needMore => intro h; cases h
  | cons hd rest ih =>
    rcases hd with ⟨c, f⟩
    dsimp only [readResponseStream]
    cases hchk : readRespCheck total sc fin cap leftMs with
    | needMore => exact ih (total + c.length) (scanChunk sc c 0) f
    | okComplete => intro _ hne; exact hokBase total sc fin hchk hne
    | cancelCapOrTimeout => intro h; cases h
    | resetOrFail => intro h; cases h

/-- Headline P3-4 (BOUNDED STREAMING BUFFER EVEN ON GREASE FLOOD):
    Across ANY chunk sequence with each chunk `≤ maxChunk`, starting from `total ≤ rawCap cap`,
    `readResponseStream` stops immediately once `total > rawCap cap` (when `ft ≠ -2`),
    so total bytes accumulated before termination NEVER exceed `rawCap cap + maxChunk`! -/
theorem readResponseStream_stops_within_one_chunk (total maxChunk : Nat) (sc : H3Scan)
    (fin : Bool) (cap leftMs : Int) (chunks : List (List Nat × Bool))
    (hinit : total ≤ rawCap cap)
    (hchunks : ∀ p ∈ chunks, p.1.length ≤ maxChunk) :
    (readResponseStream total sc fin cap leftMs chunks).2.1 ≤ rawCap cap + maxChunk := by
  induction chunks generalizing total sc fin with
  | nil =>
    dsimp only [readResponseStream]
    cases readRespCheck total sc fin cap leftMs <;> dsimp only <;> omega
  | cons hd rest ih =>
    rcases hd with ⟨c, f⟩
    dsimp only [readResponseStream]
    cases hchk : readRespCheck total sc fin cap leftMs with
    | needMore =>
      have hcLe : c.length ≤ maxChunk := hchunks (c, f) (List.mem_cons_self ..)
      have hrest : ∀ p ∈ rest, p.1.length ≤ maxChunk :=
        fun p hp => hchunks p (List.mem_cons_of_mem _ hp)
      by_cases hgt : total + c.length > rawCap cap
      · -- Next step sees `total + c.length > rawCap cap`: either `ft = -2` (returns `.okComplete`)
        -- or `ft ≠ -2` (returns `.cancelCapOrTimeout`). Either way it stops immediately!
        have hstop : ∀ st0 : ReadRespStatus,
            readRespCheck (total + c.length) (scanChunk sc c 0) f cap leftMs = st0 →
            st0 ≠ .needMore := by
          intro st0 hst0
          unfold readRespCheck at hst0
          by_cases hbad : (scanChunk sc c 0).ft = -2
          · simp [hbad] at hst0; subst hst0; intro hc; cases hc
          · simp [hbad, hgt] at hst0; subst hst0; intro hc; cases hc
        cases rest with
        | nil =>
          dsimp only [readResponseStream]
          cases h2 : readRespCheck (total + c.length) (scanChunk sc c 0) f cap leftMs <;>
            dsimp only <;> omega
        | cons hd2 rest2 =>
          dsimp only [readResponseStream]
          cases h2 : readRespCheck (total + c.length) (scanChunk sc c 0) f cap leftMs with
          | needMore => exact absurd rfl (hstop .needMore h2)
          | okComplete => dsimp only; omega
          | cancelCapOrTimeout => dsimp only; omega
          | resetOrFail => dsimp only; omega
      · exact ih (total + c.length) (scanChunk sc c 0) f (by omega) hrest
    | okComplete => dsimp only; omega
    | cancelCapOrTimeout => dsimp only; omega
    | resetOrFail => dsimp only; omega

-- ----------------------------------------------------------------------------
-- Sub-component 3B: QUIC `abort-stream`, `stream-rx-step`, `consume-credit`
-- ----------------------------------------------------------------------------

/-- QUIC control frames queued by stream abort, reset, and receive-credit updates. -/
inductive QuicCtrlFrame where
  | stopSending (sid code : Nat)
  | resetStream (sid code finalOff : Nat)
  | maxStreamData (sid limit : Nat)
  | maxData (limit : Nat)
  deriving DecidableEq, Repr

/-- Count `STOP_SENDING` frames in `pending`. -/
def countStopSending : List QuicCtrlFrame → Nat
  | [] => 0
  | .stopSending _ _ :: rest => countStopSending rest + 1
  | _ :: rest => countStopSending rest

/-- Count `RESET_STREAM` frames in `pending`. -/
def countResetStream : List QuicCtrlFrame → Nat
  | [] => 0
  | .resetStream _ _ _ :: rest => countResetStream rest + 1
  | _ :: rest => countResetStream rest

/-- Count `MAX_STREAM_DATA` frames in `pending`. -/
def countMaxStreamData : List QuicCtrlFrame → Nat
  | [] => 0
  | .maxStreamData _ _ :: rest => countMaxStreamData rest + 1
  | _ :: rest => countMaxStreamData rest

/-- Count `MAX_DATA` frames in `pending`. -/
def countMaxData : List QuicCtrlFrame → Nat
  | [] => 0
  | .maxData _ :: rest => countMaxData rest + 1
  | _ :: rest => countMaxData rest

/-- QUIC stream state (`lib/acr_quic_wire.aln:321-325`). -/
structure QuicStreamSt where
  sid : Nat
  isUniLocal : Bool
  isUniRemote : Bool
  txBufLen : Nat
  txPos : Nat
  txOff : Nat
  txFinSent : Bool
  txReset : Bool
  rxChunksEmpty : Bool
  rxOff : Nat
  rxFin : Int
  rxHigh : Nat
  rxMax : Nat
  rxBytesRead : Nat
  rxReset : Int
  deriving DecidableEq, Repr

/-- QUIC connection flow-control state (`lib/acr_quic_wire.aln:335`). -/
structure QuicFlowSt where
  rxData : Nat
  rxMaxData : Nat
  rxBytesRead : Nat
  deriving DecidableEq, Repr

/-- QUIC connection slice tracking one stream, flow state, config windows, and queued frames. -/
structure QuicConnSt where
  connOpen : Bool
  st : QuicStreamSt
  fl : QuicFlowSt
  cfgMaxStreamData : Nat
  cfgMaxData : Nat
  pending : List QuicCtrlFrame
  deriving DecidableEq, Repr

/-- `reset-local` (`lib/acr_quic.aln:740-745`). -/
def resetLocal (c : QuicConnSt) (code : Nat) : QuicConnSt :=
  if c.st.txReset || c.st.isUniRemote then c
  else
    { c with
      st := { c.st with txReset := true, txBufLen := 0, txPos := 0 }
      pending := .resetStream c.st.sid code c.st.txOff :: c.pending }

/-- `abort-stream` (`lib/acr_quic.aln:748-753`, RFC 9000 Sections 3.1 & 3.5):
    queues `STOP_SENDING` at most once (`rxReset := -2`), and skips `RESET_STREAM` when
    `txFinSent ∧ txPos ≥ txBufLen`. -/
def abortStream (c : QuicConnSt) (code : Nat) : QuicConnSt :=
  if !c.connOpen then c
  else
    let c1 :=
      if c.st.rxFin ≥ 0 || c.st.rxReset != -1 || c.st.isUniLocal then c
      else
        { c with
          st := { c.st with rxReset := -2 }
          pending := .stopSending c.st.sid code :: c.pending }
    if c.st.txFinSent && c.st.txPos ≥ c.st.txBufLen then c1
    else resetLocal c1 code

/-- `window-end` (`lib/acr_quic_wire.aln:1058-1059`): capped at `vlqCeiling = 2^60 - 1`. -/
def windowEnd (consumed w : Nat) : Nat :=
  if w > vlqCeiling - consumed then vlqCeiling else consumed + w

/-- `windowEnd` never exceeds `consumed + w`. -/
theorem windowEnd_le_add (consumed w : Nat) : windowEnd consumed w ≤ consumed + w := by
  unfold windowEnd
  split <;> omega

/-- When `w = 0`, `windowEnd consumed 0 ≤ consumed`. -/
theorem windowEnd_zero_le (consumed : Nat) : windowEnd consumed 0 ≤ consumed := by
  have := windowEnd_le_add consumed 0
  omega

/-- Result of `flow-consume-credit` (`lib/acr_quic_wire.aln:1159-1172`). -/
structure CreditOut where
  st : QuicStreamSt
  fl : QuicFlowSt
  smax : Nat
  cmax : Nat
  deriving DecidableEq, Repr

/-- `flow-consume-credit` (`lib/acr_quic_wire.aln:1162-1172`). -/
def flowConsumeCredit (st : QuicStreamSt) (fl : QuicFlowSt) (w cw n : Nat) : CreditOut :=
  let r := st.rxBytesRead + n
  let smax := windowEnd r w
  let sThresh := if w / 2 ≥ 1 then w / 2 else 1
  let bump := st.rxFin < 0 && st.rxMax - r < sThresh && smax > st.rxMax
  let st2 := { st with rxBytesRead := r, rxMax := if bump then smax else st.rxMax }
  let tot := fl.rxBytesRead + n
  let cmax := windowEnd tot cw
  let cThresh := if cw / 2 ≥ 1 then cw / 2 else 1
  let cbump := fl.rxMaxData - tot < cThresh && cmax > fl.rxMaxData
  let fl2 := { fl with rxBytesRead := tot, rxMaxData := if cbump then cmax else fl.rxMaxData }
  { st := st2, fl := fl2, smax := if bump then smax else 0, cmax := if cbump then cmax else 0 }

/-- `consume-credit` (`lib/acr_quic.aln:1271-1277`):
    passes `w = 0` whenever `rxReset ≠ -1` (stopped or reset stream), emitting ZERO
    `MAX_STREAM_DATA` while preserving `MAX_DATA` connection credit! -/
def consumeCredit (c : QuicConnSt) (n : Nat) : QuicConnSt :=
  let w := if c.st.rxReset == -1 then c.cfgMaxStreamData else 0
  let r := flowConsumeCredit c.st c.fl w c.cfgMaxData n
  let c1 := { c with st := r.st, fl := r.fl }
  let c2 := if r.smax > 0 then { c1 with pending := .maxStreamData c.st.sid r.smax :: c1.pending } else c1
  if r.cmax > 0 then { c2 with pending := .maxData r.cmax :: c2.pending } else c2

/-- Result of `stream-rx-step` (`lib/acr_quic_wire.aln:1072-1114`). -/
structure StreamRxOut where
  errCode : Int
  st : QuicStreamSt
  fl : QuicFlowSt
  deriving DecidableEq, Repr

/-- Live `stream-rx-step` (`lib/acr_quic_wire.aln:1075-1114`):
    validates reset/final-size/flow limits and PRESERVES `st.rxReset` on BOTH the in-order
    fast path (`:1103`) AND the out-of-order reassembly path (`:1113`). -/
def streamRxStep (st : QuicStreamSt) (fl : QuicFlowSt) (off dlen : Nat) (fin oooOk : Bool) :
    StreamRxOut :=
  let endOff := off + dlen
  if st.rxReset ≥ 0 then
    if Int.ofNat endOff > st.rxFin then { errCode := 6, st := st, fl := fl }
    else if fin && Int.ofNat endOff != st.rxFin then { errCode := 6, st := st, fl := fl }
    else { errCode := -1, st := st, fl := fl }
  else if endOff > st.rxMax then { errCode := 3, st := st, fl := fl }
  else if st.rxFin ≥ 0 && Int.ofNat endOff > st.rxFin then { errCode := 6, st := st, fl := fl }
  else if fin && st.rxFin ≥ 0 && Int.ofNat endOff != st.rxFin then { errCode := 6, st := st, fl := fl }
  else if fin && endOff < st.rxHigh then { errCode := 6, st := st, fl := fl }
  else
    let delta := if endOff > st.rxHigh then endOff - st.rxHigh else 0
    if delta > fl.rxMaxData - fl.rxData then { errCode := 3, st := st, fl := fl }
    else
      let newFin := if fin then Int.ofNat endOff else st.rxFin
      let newHigh := if endOff > st.rxHigh then endOff else st.rxHigh
      let newFl := { fl with rxData := fl.rxData + delta }
      if off == st.rxOff && st.rxChunksEmpty then
        -- In-order fast path (`lib/acr_quic_wire.aln:1100-1104`): preserves `st.rxReset`!
        let st2 := { st with rxOff := endOff, rxFin := newFin, rxHigh := newHigh, rxReset := st.rxReset }
        { errCode := -1, st := st2, fl := newFl }
      else if !oooOk then
        { errCode := 10, st := st, fl := fl }
      else
        -- Out-of-order path (`lib/acr_quic_wire.aln:1110-1114`): preserves `st.rxReset`!
        let st2 := { st with rxChunksEmpty := false, rxFin := newFin, rxHigh := newHigh, rxReset := st.rxReset }
        { errCode := -1, st := st2, fl := newFl }

/-- EXPLICIT MUTATED NEGATIVE CONTROL (`streamRxStepClobberNeg1`): identical to `streamRxStep`
    except at the two `make-qstream` sites (`lib/acr_quic_wire.aln:1103` and `:1113`) it hardcodes
    `rxReset := -1` instead of `st.rxReset`, reproducing R2's exact `-2 -> -1` bug! -/
def streamRxStepClobberNeg1 (st : QuicStreamSt) (fl : QuicFlowSt) (off dlen : Nat)
    (fin oooOk : Bool) : StreamRxOut :=
  let endOff := off + dlen
  if st.rxReset ≥ 0 then
    if Int.ofNat endOff > st.rxFin then { errCode := 6, st := st, fl := fl }
    else if fin && Int.ofNat endOff != st.rxFin then { errCode := 6, st := st, fl := fl }
    else { errCode := -1, st := st, fl := fl }
  else if endOff > st.rxMax then { errCode := 3, st := st, fl := fl }
  else if st.rxFin ≥ 0 && Int.ofNat endOff > st.rxFin then { errCode := 6, st := st, fl := fl }
  else if fin && st.rxFin ≥ 0 && Int.ofNat endOff != st.rxFin then { errCode := 6, st := st, fl := fl }
  else if fin && endOff < st.rxHigh then { errCode := 6, st := st, fl := fl }
  else
    let delta := if endOff > st.rxHigh then endOff - st.rxHigh else 0
    if delta > fl.rxMaxData - fl.rxData then { errCode := 3, st := st, fl := fl }
    else
      let newFin := if fin then Int.ofNat endOff else st.rxFin
      let newHigh := if endOff > st.rxHigh then endOff else st.rxHigh
      let newFl := { fl with rxData := fl.rxData + delta }
      if off == st.rxOff && st.rxChunksEmpty then
        let st2 := { st with rxOff := endOff, rxFin := newFin, rxHigh := newHigh, rxReset := -1 }
        { errCode := -1, st := st2, fl := newFl }
      else if !oooOk then
        { errCode := 10, st := st, fl := fl }
      else
        let st2 := { st with rxChunksEmpty := false, rxFin := newFin, rxHigh := newHigh, rxReset := -1 }
        { errCode := -1, st := st2, fl := newFl }

/-- Peer `RESET_STREAM` step (`lib/acr_quic_wire.aln:1120-1137`): transitions `rxReset` to `code ≥ 0`. -/
def peerResetStep (c : QuicConnSt) (code final : Nat) : QuicConnSt :=
  if c.st.rxReset ≥ 0 then c
  else if final < c.st.rxHigh || final > c.st.rxMax then c
  else if c.st.rxFin ≥ 0 && Int.ofNat final != c.st.rxFin then c
  else
    let delta := final - c.st.rxHigh
    if delta > c.fl.rxMaxData - c.fl.rxData then c
    else
      let st2 := { c.st with
        rxReset := Int.ofNat code
        rxFin := Int.ofNat final
        rxChunksEmpty := true }
      let fl2 := { c.fl with rxData := c.fl.rxData + delta }
      let credit := if final > c.st.rxBytesRead then final - c.st.rxBytesRead else 0
      consumeCredit { c with st := st2, fl := fl2 } credit

/-- Interleaved stream-drain actions (receive frames, consume drained bytes, re-abort, peer reset). -/
inductive DrainAct where
  | streamRx (off dlen : Nat) (fin oooOk : Bool)
  | consume (n : Nat)
  | abort (code : Nat)
  | peerReset (code final : Nat)
  deriving DecidableEq, Repr

/-- Single-step transition over `DrainAct` (respecting `rxBytesRead + n ≤ rxMax` on consume). -/
def drainStep (c : QuicConnSt) (act : DrainAct) : QuicConnSt :=
  match act with
  | .streamRx off dlen fin oooOk =>
    let r := streamRxStep c.st c.fl off dlen fin oooOk
    if r.errCode ≥ 0 then c else { c with st := r.st, fl := r.fl }
  | .consume n =>
    if c.st.rxBytesRead + n ≤ c.st.rxMax then consumeCredit c n else c
  | .abort code => abortStream c code
  | .peerReset code final => peerResetStep c code final

/-- Execute a finite trace of drain actions. -/
def runDrain (c : QuicConnSt) (acts : List DrainAct) : QuicConnSt :=
  acts.foldl drainStep c

/-- Headline P3-5 (RFC 9000 Section 3.1):
    `abortStream` after a completed request (`txFinSent = true ∧ txPos ≥ txBufLen`)
    emits ZERO `RESET_STREAM` frames! -/
theorem abortStream_completed_tx_zero_reset_stream (c : QuicConnSt) (code : Nat)
    (hfin : c.st.txFinSent = true) (hpos : c.st.txPos ≥ c.st.txBufLen) :
    countResetStream (abortStream c code).pending = countResetStream c.pending := by
  unfold abortStream
  by_cases hopen : (!c.connOpen) = true
  · simp [hopen]
  · have hopenF : (!c.connOpen) = false := by cases h : c.connOpen <;> simp_all
    simp only [hopenF, Bool.false_eq_true, ↓reduceIte, hfin, hpos, decide_true, Bool.and_self]
    split <;> rfl

/-- When request bytes or `FIN` are still unsent on an open bidirectional stream,
    `abortStream` emits `RESET_STREAM`. -/
theorem abortStream_unsent_tx_emits_reset_stream (c : QuicConnSt) (code : Nat)
    (hopen : c.connOpen = true) (hnotRst : c.st.txReset = false) (hnotUniR : c.st.isUniRemote = false)
    (hunsent : c.st.txFinSent = false ∨ c.st.txPos < c.st.txBufLen) :
    countResetStream (abortStream c code).pending = countResetStream c.pending + 1 := by
  unfold abortStream
  have hcond : (c.st.txFinSent && decide (c.st.txPos ≥ c.st.txBufLen)) = false := by
    rcases hunsent with h1 | h2
    · simp [h1]
    · have hnot : ¬ (c.st.txPos ≥ c.st.txBufLen) := by omega
      simp [hnot]
  simp only [hopen, Bool.not_true, Bool.false_eq_true, ↓reduceIte, hcond]
  split <;> unfold resetLocal <;> simp [hnotRst, hnotUniR, countResetStream]

/-- `abortStream` on an open receive side (`rxFin < 0, rxReset = -1, !isUniLocal`) sets `rxReset = -2`
    and queues exactly 1 `STOP_SENDING`. -/
theorem abortStream_open_rx_sets_neg2 (c : QuicConnSt) (code : Nat)
    (hopen : c.connOpen = true) (hnoFin : c.st.rxFin < 0) (hrst : c.st.rxReset = -1)
    (hnotUniL : c.st.isUniLocal = false) :
    (abortStream c code).st.rxReset = -2 ∧
    countStopSending (abortStream c code).pending = countStopSending c.pending + 1 := by
  unfold abortStream
  have hg : (decide (c.st.rxFin ≥ 0) || c.st.rxReset != -1 || c.st.isUniLocal) = false := by
    have h1 : ¬ (c.st.rxFin ≥ 0) := by omega
    simp [h1, hrst, hnotUniL]
  simp only [hopen, Bool.not_true, Bool.false_eq_true, ↓reduceIte, hg]
  split
  · simp [countStopSending]
  · unfold resetLocal
    split <;> simp [countStopSending]

/-- Once `rxReset ≠ -1` (already `-2` draining or `≥ 0` reset by peer), `abortStream` NEVER emits
    another `STOP_SENDING` and preserves `rxReset`. -/
theorem abortStream_idempotent_when_stopped (c : QuicConnSt) (code : Nat)
    (hstopped : c.st.rxReset ≠ -1) :
    (abortStream c code).st.rxReset = c.st.rxReset ∧
    countStopSending (abortStream c code).pending = countStopSending c.pending := by
  unfold abortStream
  by_cases hopen : (!c.connOpen) = true
  · simp [hopen]
  · have hopenF : (!c.connOpen) = false := by cases h : c.connOpen <;> simp_all
    have hg : (decide (c.st.rxFin ≥ 0) || c.st.rxReset != -1 || c.st.isUniLocal) = true := by
      simp [hstopped]
    simp only [hopenF, Bool.false_eq_true, ↓reduceIte, hg]
    split
    · exact ⟨rfl, rfl⟩
    · unfold resetLocal
      split <;> simp [countStopSending]

/-- Headline P3-6: Live `streamRxStep` ALWAYS preserves `rxReset` across EVERY branch
    (error, reset-ignored, in-order fast path `:1103`, AND out-of-order reassembly `:1113`)! -/
theorem streamRxStep_preserves_rxReset (st : QuicStreamSt) (fl : QuicFlowSt)
    (off dlen : Nat) (fin oooOk : Bool) :
    (streamRxStep st fl off dlen fin oooOk).st.rxReset = st.rxReset := by
  unfold streamRxStep
  dsimp only
  repeat (first | rfl | split)

/-- Headline P3-7 (`w = 0` emits ZERO `MAX_STREAM_DATA`):
    In `flowConsumeCredit`, when `w = 0` and `st.rxBytesRead + n ≤ st.rxMax`,
    `smax = 0` and `st.rxMax` is unchanged. -/
theorem flowConsumeCredit_w_zero_no_stream_bump (st : QuicStreamSt) (fl : QuicFlowSt)
    (cw n : Nat) (hle : st.rxBytesRead + n ≤ st.rxMax) :
    let out := flowConsumeCredit st fl 0 cw n
    out.smax = 0 ∧ out.st.rxMax = st.rxMax ∧ out.st.rxReset = st.rxReset := by
  dsimp only
  unfold flowConsumeCredit
  dsimp only
  have hwe : windowEnd (st.rxBytesRead + n) 0 ≤ st.rxMax :=
    Nat.le_trans (windowEnd_zero_le _) hle
  have hnotGt : ¬ (windowEnd (st.rxBytesRead + n) 0 > st.rxMax) := by omega
  simp [hnotGt]

/-- Even with `w = 0`, `flowConsumeCredit` STILL returns connection-level `MAX_DATA` credit
    whenever connection headroom drops below `max(1, cw / 2)` and `windowEnd` strictly grows! -/
theorem flowConsumeCredit_w_zero_preserves_conn_credit (st : QuicStreamSt) (fl : QuicFlowSt)
    (cw n : Nat) (hdrop : fl.rxMaxData - (fl.rxBytesRead + n) < (if cw / 2 ≥ 1 then cw / 2 else 1))
    (hgrow : windowEnd (fl.rxBytesRead + n) cw > fl.rxMaxData) :
    (flowConsumeCredit st fl 0 cw n).cmax = windowEnd (fl.rxBytesRead + n) cw ∧
    (flowConsumeCredit st fl 0 cw n).cmax > 0 := by
  unfold flowConsumeCredit
  dsimp only
  have hcb : (decide (fl.rxMaxData - (fl.rxBytesRead + n) < (if cw / 2 ≥ 1 then cw / 2 else 1)) &&
      decide (windowEnd (fl.rxBytesRead + n) cw > fl.rxMaxData)) = true := by
    simp [hdrop, hgrow]
  simp only [hcb, ↓reduceIte]
  exact ⟨trivial, by omega⟩

/-- Headline P3-8 (`consumeCredit` on stopped/reset stream):
    When `c.st.rxReset ≠ -1` and `c.st.rxBytesRead + n ≤ c.st.rxMax`, `consumeCredit` emits
    ZERO `MAX_STREAM_DATA`, preserves `rxReset`, and preserves `countStopSending`. -/
theorem consumeCredit_stopped_zero_max_stream_data (c : QuicConnSt) (n : Nat)
    (hstopped : c.st.rxReset ≠ -1) (hle : c.st.rxBytesRead + n ≤ c.st.rxMax) :
    let c' := consumeCredit c n
    c'.st.rxReset = c.st.rxReset ∧
    countMaxStreamData c'.pending = countMaxStreamData c.pending ∧
    countStopSending c'.pending = countStopSending c.pending := by
  dsimp only
  unfold consumeCredit
  have hbeq : (c.st.rxReset == -1) = false := by simp [hstopped]
  simp only [hbeq, Bool.false_eq_true, ↓reduceIte]
  have hfc := flowConsumeCredit_w_zero_no_stream_bump c.st c.fl c.cfgMaxData n hle
  dsimp only at hfc
  rw [hfc.1]
  simp only [Nat.lt_irrefl, ↓reduceIte]
  split
  · exact ⟨hfc.2.2, rfl, rfl⟩
  · exact ⟨hfc.2.2, rfl, rfl⟩

/-- Helper: when `st.rxFin ≥ 0`, `consumeCredit` emits ZERO `MAX_STREAM_DATA` and ZERO `STOP_SENDING`,
    preserving `rxReset`. -/
theorem consumeCredit_rxFin_nonneg_clean (c : QuicConnSt) (n : Nat) (hfin : c.st.rxFin ≥ 0) :
    let c' := consumeCredit c n
    c'.st.rxReset = c.st.rxReset ∧
    countStopSending c'.pending = countStopSending c.pending ∧
    countMaxStreamData c'.pending = countMaxStreamData c.pending := by
  dsimp only
  unfold consumeCredit
  dsimp only
  have hsmax0 : (flowConsumeCredit c.st c.fl
      (if c.st.rxReset == -1 then c.cfgMaxStreamData else 0) c.cfgMaxData n).smax = 0 := by
    unfold flowConsumeCredit
    dsimp only
    have hnotLt : ¬ (c.st.rxFin < 0) := by omega
    simp [hnotLt]
  have hrstEq : (flowConsumeCredit c.st c.fl
      (if c.st.rxReset == -1 then c.cfgMaxStreamData else 0) c.cfgMaxData n).st.rxReset =
      c.st.rxReset := rfl
  rw [hsmax0]
  simp only [Nat.lt_irrefl, ↓reduceIte]
  split <;> split <;> exact ⟨hrstEq, rfl, rfl⟩

/-- `peerResetStep` preserves `rxReset ≠ -1` (transitioning `-2` or `-1` to `Int.ofNat code ≥ 0`),
    never emits `STOP_SENDING`, and never emits `MAX_STREAM_DATA` (because `rxFin = final ≥ 0`
    and `rxReset = code ≥ 0` both disable stream-window growth)! -/
theorem peerResetStep_stopped_properties (c : QuicConnSt) (code final : Nat)
    (hstopped : c.st.rxReset ≠ -1) :
    let c' := peerResetStep c code final
    c'.st.rxReset ≠ -1 ∧
    countStopSending c'.pending = countStopSending c.pending ∧
    countMaxStreamData c'.pending = countMaxStreamData c.pending := by
  dsimp only
  unfold peerResetStep
  split
  · exact ⟨hstopped, rfl, rfl⟩
  · split
    · exact ⟨hstopped, rfl, rfl⟩
    · split
      · exact ⟨hstopped, rfl, rfl⟩
      · dsimp only
        split
        · exact ⟨hstopped, rfl, rfl⟩
        · have hc := consumeCredit_rxFin_nonneg_clean
            { c with
              st := { c.st with rxReset := Int.ofNat code, rxFin := Int.ofNat final, rxChunksEmpty := true }
              fl := { c.fl with rxData := c.fl.rxData + (final - c.st.rxHigh) } }
            (if final > c.st.rxBytesRead then final - c.st.rxBytesRead else 0)
            (Int.natCast_nonneg final)
          refine ⟨?_, hc.2.1, hc.2.2⟩
          rw [hc.1]
          intro h; cases h

/-- Headline P3-9 (INDUCTIVE `rxReset = -2` DRAIN INVARIANT before peer `RESET_STREAM`):
    Across ANY arbitrary sequence of in-order/out-of-order `streamRx`, `consume`, and duplicate
    `abort` actions (no `peerReset`), `rxReset` stays `-2`, `countStopSending` NEVER increases,
    and `countMaxStreamData` NEVER increases! -/
theorem drain_rxReset_neg2_inductive (c : QuicConnSt) (acts : List DrainAct)
    (hneg2 : c.st.rxReset = -2)
    (hnoPeerRst : ∀ a ∈ acts, ∀ code final, a ≠ .peerReset code final) :
    let c' := runDrain c acts
    c'.st.rxReset = -2 ∧
    countStopSending c'.pending = countStopSending c.pending ∧
    countMaxStreamData c'.pending = countMaxStreamData c.pending := by
  dsimp only
  induction acts generalizing c with
  | nil => exact ⟨hneg2, rfl, rfl⟩
  | cons a rest ih =>
    have hrest : ∀ x ∈ rest, ∀ code final, x ≠ .peerReset code final :=
      fun x hx => hnoPeerRst x (List.mem_cons_of_mem a hx)
    have hstep : (drainStep c a).st.rxReset = -2 ∧
        countStopSending (drainStep c a).pending = countStopSending c.pending ∧
        countMaxStreamData (drainStep c a).pending = countMaxStreamData c.pending := by
      cases a with
      | streamRx off dlen fin oooOk =>
        dsimp only [drainStep]
        split
        · exact ⟨hneg2, rfl, rfl⟩
        · exact ⟨by rw [streamRxStep_preserves_rxReset, hneg2], rfl, rfl⟩
      | consume n =>
        dsimp only [drainStep]
        split
        · rename_i hle
          have hc := consumeCredit_stopped_zero_max_stream_data c n (by omega) hle
          exact ⟨by rw [hc.1, hneg2], hc.2.2, hc.2.1⟩
        · exact ⟨hneg2, rfl, rfl⟩
      | abort code =>
        dsimp only [drainStep]
        have ha := abortStream_idempotent_when_stopped c code (by omega)
        have hmsd : countMaxStreamData (abortStream c code).pending = countMaxStreamData c.pending := by
          unfold abortStream
          by_cases hopen : (!c.connOpen) = true
          · simp [hopen]
          · have hopenF : (!c.connOpen) = false := by cases h : c.connOpen <;> simp_all
            have hg : (decide (c.st.rxFin ≥ 0) || c.st.rxReset != -1 || c.st.isUniLocal) = true := by
              simp [hneg2]
            simp only [hopenF, Bool.false_eq_true, ↓reduceIte, hg]
            split
            · rfl
            · unfold resetLocal; split <;> rfl
        exact ⟨by rw [ha.1, hneg2], ha.2, hmsd⟩
      | peerReset code final =>
        exact absurd rfl (hnoPeerRst (.peerReset code final) (List.mem_cons_self ..) code final)
    have htail := ih (drainStep c a) hstep.1 hrest
    change (runDrain (drainStep c a) rest).st.rxReset = -2 ∧
      countStopSending (runDrain (drainStep c a) rest).pending = countStopSending c.pending ∧
      countMaxStreamData (runDrain (drainStep c a) rest).pending = countMaxStreamData c.pending
    exact ⟨htail.1, by rw [htail.2.1, hstep.2.1], by rw [htail.2.2, hstep.2.2]⟩

/-- Headline P3-10 (ZERO `MAX_STREAM_DATA` & ZERO EXTRA `STOP_SENDING` ACROSS FULL DRAIN + PEER RESET):
    Once `rxReset ≠ -1` (after `abortStream` sets `-2`, or after peer `RESET_STREAM` sets `≥ 0`),
    across ANY arbitrary sequence of ALL `DrainAct` steps (including in-order/out-of-order `streamRx`,
    `consume`, repeated `abort`, AND `peerReset`), `rxReset` stays `≠ -1`, ZERO additional
    `STOP_SENDING` frames are emitted, and ZERO `MAX_STREAM_DATA` frames are emitted! -/
theorem drain_stopped_zero_max_stream_data_and_stop_sending (c : QuicConnSt) (acts : List DrainAct)
    (hstopped : c.st.rxReset ≠ -1) :
    let c' := runDrain c acts
    c'.st.rxReset ≠ -1 ∧
    countStopSending c'.pending = countStopSending c.pending ∧
    countMaxStreamData c'.pending = countMaxStreamData c.pending := by
  dsimp only
  induction acts generalizing c with
  | nil => exact ⟨hstopped, rfl, rfl⟩
  | cons a rest ih =>
    have hstep : (drainStep c a).st.rxReset ≠ -1 ∧
        countStopSending (drainStep c a).pending = countStopSending c.pending ∧
        countMaxStreamData (drainStep c a).pending = countMaxStreamData c.pending := by
      cases a with
      | streamRx off dlen fin oooOk =>
        dsimp only [drainStep]
        split
        · exact ⟨hstopped, rfl, rfl⟩
        · exact ⟨by rw [streamRxStep_preserves_rxReset]; exact hstopped, rfl, rfl⟩
      | consume n =>
        dsimp only [drainStep]
        split
        · rename_i hle
          have hc := consumeCredit_stopped_zero_max_stream_data c n hstopped hle
          exact ⟨by rw [hc.1]; exact hstopped, hc.2.2, hc.2.1⟩
        · exact ⟨hstopped, rfl, rfl⟩
      | abort code =>
        dsimp only [drainStep]
        have ha := abortStream_idempotent_when_stopped c code hstopped
        have hmsd : countMaxStreamData (abortStream c code).pending = countMaxStreamData c.pending := by
          unfold abortStream
          by_cases hopen : (!c.connOpen) = true
          · simp [hopen]
          · have hopenF : (!c.connOpen) = false := by cases h : c.connOpen <;> simp_all
            have hg : (decide (c.st.rxFin ≥ 0) || c.st.rxReset != -1 || c.st.isUniLocal) = true := by
              simp [hstopped]
            simp only [hopenF, Bool.false_eq_true, ↓reduceIte, hg]
            split
            · rfl
            · unfold resetLocal; split <;> rfl
        exact ⟨by rw [ha.1]; exact hstopped, ha.2, hmsd⟩
      | peerReset code final =>
        exact peerResetStep_stopped_properties c code final hstopped
    have htail := ih (drainStep c a) hstep.1
    change (runDrain (drainStep c a) rest).st.rxReset ≠ -1 ∧
      countStopSending (runDrain (drainStep c a) rest).pending = countStopSending c.pending ∧
      countMaxStreamData (runDrain (drainStep c a) rest).pending = countMaxStreamData c.pending
    exact ⟨htail.1, by rw [htail.2.1, hstep.2.1], by rw [htail.2.2, hstep.2.2]⟩

/-- Helper: `consumeCredit` never queues a `STOP_SENDING` frame. -/
theorem consumeCredit_preserves_stopSending (c : QuicConnSt) (n : Nat) :
    countStopSending (consumeCredit c n).pending = countStopSending c.pending := by
  unfold consumeCredit
  dsimp only
  split <;> split <;> split <;> rfl

/-- Helper: `flowConsumeCredit` preserves `st.rxReset`. -/
theorem flowConsumeCredit_preserves_rxReset (st : QuicStreamSt) (fl : QuicFlowSt)
    (w cw n : Nat) : (flowConsumeCredit st fl w cw n).st.rxReset = st.rxReset :=
  rfl

/-- Helper: `consumeCredit` preserves `st.rxReset`. -/
theorem consumeCredit_preserves_rxReset (c : QuicConnSt) (n : Nat) :
    (consumeCredit c n).st.rxReset = c.st.rxReset := by
  unfold consumeCredit
  dsimp only
  by_cases h1 : (flowConsumeCredit c.st c.fl (if c.st.rxReset == -1 then c.cfgMaxStreamData else 0) c.cfgMaxData n).cmax > 0
  · simp only [h1, ↓reduceIte]
    by_cases h2 : (flowConsumeCredit c.st c.fl (if c.st.rxReset == -1 then c.cfgMaxStreamData else 0) c.cfgMaxData n).smax > 0
    · simp only [h2, ↓reduceIte]; exact flowConsumeCredit_preserves_rxReset _ _ _ _ _
    · simp only [h2, ↓reduceIte]; exact flowConsumeCredit_preserves_rxReset _ _ _ _ _
  · simp only [h1, ↓reduceIte]
    by_cases h2 : (flowConsumeCredit c.st c.fl (if c.st.rxReset == -1 then c.cfgMaxStreamData else 0) c.cfgMaxData n).smax > 0
    · simp only [h2, ↓reduceIte]; exact flowConsumeCredit_preserves_rxReset _ _ _ _ _
    · simp only [h2, ↓reduceIte]; exact flowConsumeCredit_preserves_rxReset _ _ _ _ _

/-- Headline P3-11 (AT MOST ONE `STOP_SENDING` LIFETIME BOUND):
    Starting from any fresh stream (`pending = []`) with `rxReset = -1`, across ANY arbitrary
    interleaving of `DrainAct` steps, `countStopSending ≤ 1`! -/
theorem drain_at_most_one_stop_sending (c : QuicConnSt) (acts : List DrainAct)
    (hpend : countStopSending c.pending = 0) :
    countStopSending (runDrain c acts).pending ≤ 1 := by
  have hgen : ∀ (xs : List DrainAct) (s : QuicConnSt),
      (s.st.rxReset = -1 → countStopSending s.pending = 0) →
      countStopSending s.pending ≤ 1 →
      countStopSending (runDrain s xs).pending ≤ 1 := by
    intro xs
    induction xs with
    | nil => intro s _ hle; exact hle
    | cons a rest ih =>
      intro s hopen hle
      by_cases hst : s.st.rxReset = -1
      · have h0 : countStopSending s.pending = 0 := hopen hst
        cases a with
        | streamRx off dlen fin oooOk =>
          apply ih (drainStep s (.streamRx off dlen fin oooOk))
          · intro _; dsimp only [drainStep]; split <;> exact h0
          · dsimp only [drainStep]; split <;> omega
        | consume n =>
          apply ih (drainStep s (.consume n))
          · intro _
            dsimp only [drainStep]
            split
            · rw [consumeCredit_preserves_stopSending, h0]
            · exact h0
          · dsimp only [drainStep]
            split
            · rw [consumeCredit_preserves_stopSending, h0]; omega
            · omega
        | abort code =>
          change countStopSending (runDrain (abortStream s code) rest).pending ≤ 1
          unfold abortStream
          by_cases hcOpen : (!s.connOpen) = true
          · simp only [hcOpen, ↓reduceIte]
            exact ih s hopen hle
          · have hcOpenF : (!s.connOpen) = false := by cases h : s.connOpen <;> simp_all
            simp only [hcOpenF, Bool.false_eq_true, ↓reduceIte]
            by_cases hskip : (decide (s.st.rxFin ≥ 0) || s.st.rxReset != -1 || s.st.isUniLocal) = true
            · simp only [hskip, ↓reduceIte]
              split
              · exact ih s hopen hle
              · apply ih (resetLocal s code)
                · intro _; unfold resetLocal; split <;> simp [countStopSending, h0]
                · unfold resetLocal; split <;> simp [countStopSending, h0]
            · have hskipF : (decide (s.st.rxFin ≥ 0) || s.st.rxReset != -1 || s.st.isUniLocal) = false := by
                cases h : (decide (s.st.rxFin ≥ 0) || s.st.rxReset != -1 || s.st.isUniLocal)
                · rfl
                · exact absurd h hskip
              simp only [hskipF, Bool.false_eq_true, ↓reduceIte]
              let s1 : QuicConnSt :=
                { s with st := { s.st with rxReset := -2 }, pending := .stopSending s.st.sid code :: s.pending }
              have hs1ne : s1.st.rxReset ≠ -1 := by dsimp only [s1]; omega
              have hs1ss : countStopSending s1.pending = 1 := by simp [s1, countStopSending, h0]
              split
              · have hst2 := drain_stopped_zero_max_stream_data_and_stop_sending s1 rest hs1ne
                change countStopSending (runDrain s1 rest).pending ≤ 1
                rw [hst2.2.1, hs1ss]; exact Nat.le_refl 1
              · have hrstne : (resetLocal s1 code).st.rxReset ≠ -1 := by
                  unfold resetLocal; split <;> exact hs1ne
                have hrstss : countStopSending (resetLocal s1 code).pending = 1 := by
                  unfold resetLocal; split <;> simp [countStopSending, hs1ss]
                have hst2 := drain_stopped_zero_max_stream_data_and_stop_sending (resetLocal s1 code) rest hrstne
                change countStopSending (runDrain (resetLocal s1 code) rest).pending ≤ 1
                rw [hst2.2.1, hrstss]; exact Nat.le_refl 1
        | peerReset code final =>
          change countStopSending (runDrain (peerResetStep s code final) rest).pending ≤ 1
          unfold peerResetStep
          split
          · exact ih s hopen hle
          · split
            · exact ih s hopen hle
            · split
              · exact ih s hopen hle
              · dsimp only
                split
                · exact ih s hopen hle
                · let s2 : QuicConnSt :=
                    consumeCredit
                      { s with
                        st := { s.st with rxReset := Int.ofNat code, rxFin := Int.ofNat final, rxChunksEmpty := true }
                        fl := { s.fl with rxData := s.fl.rxData + (final - s.st.rxHigh) } }
                      (if final > s.st.rxBytesRead then final - s.st.rxBytesRead else 0)
                  have hne : s2.st.rxReset ≠ -1 := by
                    dsimp only [s2]
                    rw [consumeCredit_preserves_rxReset]
                    intro hc; cases hc
                  have hss0 : countStopSending s2.pending = 0 := by
                    dsimp only [s2]; rw [consumeCredit_preserves_stopSending]; exact h0
                  have hst2 := drain_stopped_zero_max_stream_data_and_stop_sending s2 rest hne
                  change countStopSending (runDrain s2 rest).pending ≤ 1
                  rw [hst2.2.1, hss0]; omega
      · have hst2 := drain_stopped_zero_max_stream_data_and_stop_sending s (a :: rest) hst
        rw [hst2.2.1]; exact hle
  exact hgen acts c (fun _ => hpend) (by omega)

/-- EXPLICIT MUTATED NEGATIVE CONTROL (reproducing R2's `-2 -> -1` clobber bug at
    `lib/acr_quic_wire.aln:1103`): an in-order `STREAM` frame clobbers `rxReset` from `-2` to `-1`! -/
theorem streamRxStepClobberNeg1_clobbers_in_order (st : QuicStreamSt) (fl : QuicFlowSt)
    (dlen : Nat) (hneg2 : st.rxReset = -2) (hnoFin : st.rxFin < 0)
    (hempty : st.rxChunksEmpty = true) (hfit : st.rxOff + dlen ≤ st.rxMax)
    (hconn : (if st.rxOff + dlen > st.rxHigh then st.rxOff + dlen - st.rxHigh else 0) ≤
      fl.rxMaxData - fl.rxData) :
    (streamRxStepClobberNeg1 st fl st.rxOff dlen false true).st.rxReset = -1 := by
  unfold streamRxStepClobberNeg1
  have h1 : ¬ (st.rxReset ≥ 0) := by omega
  have h2 : ¬ (st.rxOff + dlen > st.rxMax) := by omega
  have h3 : ¬ (st.rxFin ≥ 0) := by omega
  have h4 : ¬ ((if st.rxOff + dlen > st.rxHigh then st.rxOff + dlen - st.rxHigh else 0) >
      fl.rxMaxData - fl.rxData) := by omega
  simp [h1, h2, h3, h4, hempty]

/-- EXPLICIT MUTATED NEGATIVE CONTROL (reproducing R2's `-2 -> -1` clobber bug at
    `lib/acr_quic_wire.aln:1113`): an out-of-order `STREAM` frame clobbers `rxReset` from `-2` to `-1`! -/
theorem streamRxStepClobberNeg1_clobbers_ooo (st : QuicStreamSt) (fl : QuicFlowSt)
    (off dlen : Nat) (hneg2 : st.rxReset = -2) (hnoFin : st.rxFin < 0)
    (hooo : off ≠ st.rxOff) (hfit : off + dlen ≤ st.rxMax)
    (hconn : (if off + dlen > st.rxHigh then off + dlen - st.rxHigh else 0) ≤
      fl.rxMaxData - fl.rxData) :
    (streamRxStepClobberNeg1 st fl off dlen false true).st.rxReset = -1 := by
  unfold streamRxStepClobberNeg1
  have h1 : ¬ (st.rxReset ≥ 0) := by omega
  have h2 : ¬ (off + dlen > st.rxMax) := by omega
  have h3 : ¬ (st.rxFin ≥ 0) := by omega
  have h4 : ¬ ((if off + dlen > st.rxHigh then off + dlen - st.rxHigh else 0) >
      fl.rxMaxData - fl.rxData) := by omega
  simp [h1, h2, h3, h4, hooo]

/-- Scaled-down concrete QUIC connection state modeled on the abort-drain fixture at
    `lib/acr_quic.aln:1033` (client bidi stream `sid = 0`, request `FIN` already sent, using a
    100-byte stream window and 200-byte connection window instead of the 65536-byte live default
    for compact kernel witnesses). -/
def sampleDrainConn : QuicConnSt :=
  { connOpen := true
    st :=
      { sid := 0
        isUniLocal := false
        isUniRemote := false
        txBufLen := 32
        txPos := 32
        txOff := 32
        txFinSent := true
        txReset := false
        rxChunksEmpty := true
        rxOff := 0
        rxFin := -1
        rxHigh := 0
        rxMax := 100
        rxBytesRead := 0
        rxReset := -1 }
    fl := { rxData := 0, rxMaxData := 200, rxBytesRead := 0 }
    cfgMaxStreamData := 100
    cfgMaxData := 200
    pending := [] }

/-- Apply one `streamRxStepClobberNeg1` step to a `QuicConnSt` (for negative-control comparison). -/
def drainStepMutatedRx (c : QuicConnSt) (off dlen : Nat) : QuicConnSt :=
  let r := streamRxStepClobberNeg1 c.st c.fl off dlen false true
  if r.errCode ≥ 0 then c else { c with st := r.st, fl := r.fl }

/-- Headline P3-12 (EXPLICIT NEGATIVE CONTROL CONTRAST reproducing R2's exact bug):
    On `sampleDrainConn` after `abortStream 268`, receiving an in-order frame `(0, 60)` and an
    out-of-order frame `(70, 10)`, calling `abortStream 268` again, and consuming 60 bytes:
    - Live `runDrain` preserves `rxReset = -2`, emits 1 `STOP_SENDING`, 0 `RESET_STREAM`,
      0 `MAX_STREAM_DATA`, and 0 premature `MAX_DATA`;
    - Mutated `streamRxStepClobberNeg1` clobbers `rxReset` to `-1`, leaks a spurious
      `MAX_STREAM_DATA` frame, AND leaks a duplicate 2nd `STOP_SENDING` frame!
    (See `wit_quic_drain_preserves_max_data_zero_max_stream_data` for the companion trace that
    crosses the connection credit threshold and emits `MAX_DATA` while still emitting 0
    `MAX_STREAM_DATA`.) -/
theorem streamRxStepClobberNeg1_leaks_vs_live_clean :
    let cGood := runDrain sampleDrainConn
      [.abort 268, .streamRx 0 60 false true, .streamRx 70 10 false true, .abort 268, .consume 60]
    let cBad0 := abortStream sampleDrainConn 268
    let cBad1 := drainStepMutatedRx (drainStepMutatedRx cBad0 0 60) 70 10
    let cBad2 := consumeCredit cBad1 60
    let cBad3 := abortStream cBad2 268
    cGood.st.rxReset = -2 ∧
    countStopSending cGood.pending = 1 ∧
    countResetStream cGood.pending = 0 ∧
    countMaxStreamData cGood.pending = 0 ∧
    countMaxData cGood.pending = 0 ∧
    cBad1.st.rxReset = -1 ∧
    countMaxStreamData cBad2.pending = 1 ∧
    countStopSending cBad3.pending = 2 := by
  decide

end H3CapAbortSafety

-- ============================================================================
-- SECTION 4: Concrete Non-Vacuous Kernel Witnesses
-- ============================================================================

namespace AdaptiveNurseryEpollH3Witnesses

open AdaptiveNurserySafety
open SharedListenerEpollSafety
open H3CapAbortSafety

/-- Witness 1: Default nursery cap, 16 KiB rounding, `mainNurserySize` clamp, and `SLAB=0` disablement. -/
theorem wit_nursery_cap_rounding_and_slab_disable :
    let cfgRound : NurseryCfg := { defaultCfg with envMax := 100000 }
    let cfgMain : NurseryCfg := { defaultCfg with mainNurserySize := 50000 }
    let cfgNoSlab : NurseryCfg := { defaultCfg with slabEnabled := false }
    effectiveCap defaultCfg = 262144 ∧
    effectiveCap cfgRound = 98304 ∧
    effectiveCap cfgMain = 49152 ∧
    effectiveCap cfgNoSlab = 0 := by
  decide

/-- Witness 2: Full power-of-2 adaptive growth ladder `16 KiB -> 32 -> 64 -> 128 -> 256 KiB`
    capped at 256 KiB, with `unmappedSet.Nodup` and `doubleUnmapCount = 0`. -/
theorem wit_nursery_power_of_two_ladder_and_cap :
    let acts : List NurseryAct :=
      [ .alloc 16384 true false, .alloc 16384 false false, .alloc 16384 false false, .alloc 16384 false false
      , .minorGc 0 true
      , .alloc 32768 false false, .alloc 32768 false false, .alloc 32768 false false, .alloc 32768 false false
      , .minorGc 0 true
      , .alloc 65536 false false, .alloc 65536 false false, .alloc 65536 false false, .alloc 65536 false false
      , .minorGc 0 true
      , .alloc 131072 false false, .alloc 131072 false false, .alloc 131072 false false, .alloc 131072 false false
      , .minorGc 0 true
      , .alloc 262144 false false, .alloc 262144 false false, .alloc 262144 false false, .alloc 262144 false false
      , .minorGc 0 true ]
    let st := runNursery defaultCfg (NurserySt.init defaultCfg) acts
    st.nsIsExt = true ∧ st.nsSize = 262144 ∧ st.liveExtVmas = [4] ∧
    st.unmappedSet = [3, 2, 1] ∧ st.doubleUnmapCount = 0 ∧ st.madviseCount = 1 := by
  decide

/-- Witness 3: `SLAB=0` and Tier-1 sandboxes (`sandboxMode = 1`, `2`) prevent any external VMA
    allocation, while `sandboxMode = 3` (`xa-try` / `--lib`) grows normally, and medium requests
    (`24,608 B`, `32,800 B`) jump directly in ONE step to `65,536 B` and `131,072 B` even at `gcBytesAlloc = 0`. -/
theorem wit_nursery_slab_zero_and_sandbox_disable :
    let acts : List NurseryAct :=
      [ .alloc 16384 true false, .alloc 65536 false false, .minorGc 0 true ]
    let stNoSlab := runNursery { defaultCfg with slabEnabled := false }
      (NurserySt.init { defaultCfg with slabEnabled := false }) acts
    let stSb1 := runNursery { defaultCfg with sandboxMode := 1 }
      (NurserySt.init { defaultCfg with sandboxMode := 1 }) acts
    let stSandbox := runNursery { defaultCfg with sandboxMode := 2 }
      (NurserySt.init { defaultCfg with sandboxMode := 2 }) acts
    let cfgTry : NurseryCfg := { defaultCfg with sandboxMode := 3 }
    let stTry24k := runNursery cfgTry (NurserySt.init cfgTry) [ .majorGc 0 24608 true ]
    let stTry32k := runNursery cfgTry (NurserySt.init cfgTry) [ .majorGc 0 32800 true ]
    let cfgGc64k : NurseryCfg := { defaultCfg with sandboxMode := 3, mainNurserySize := 65536 }
    let stGc64k := runNursery cfgGc64k (NurserySt.init cfgGc64k) [ .majorGc 0 32800 true ]
    stNoSlab.nsIsExt = false ∧ stNoSlab.liveExtVmas = [] ∧ stNoSlab.nsSize = 16384 ∧
    stSb1.nsIsExt = false ∧ stSb1.liveExtVmas = [] ∧ stSb1.nsSize = 16384 ∧
    stSandbox.nsIsExt = false ∧ stSandbox.liveExtVmas = [] ∧ stSandbox.nsSize = 16384 ∧
    stTry24k.nsIsExt = true ∧ stTry24k.nsSize = 65536 ∧
    stTry32k.nsIsExt = true ∧ stTry32k.nsSize = 131072 ∧
    stGc64k.nsIsExt = true ∧ stGc64k.nsSize = 65536 := by
  decide

/-- Witness 4 (Non-vacuous instantiation of P1 live vs pre-R2 negative control):
    An actor with `hasOldGen = true`, `gcBytesAlloc = 65536`, and `used = 12288` (12 KiB, in `8..15 KiB`):
    - Live `parkEvacStep` keeps `nsIsExt = false`, `liveExtVmas = []`, `compactDetached = true`, `nsSize = 16384`;
    - Mutated `parkEvacWithoutSuppress` leaks VMA #1 (`liveExtVmas = [1]`), sets `nsSize = 32768`,
      and defeats compact detach (`compactDetached = false`)! -/
theorem wit_nursery_park_evac_12kib_live_vs_mutated_r2 :
    let sPre : NurserySt :=
      { NurserySt.init defaultCfg with used := 12288, gcBytesAlloc := 65536, hasOldGen := true }
    let sGood := parkEvacStep defaultCfg sPre true
    let sBad := parkEvacWithoutSuppress defaultCfg sPre true
    sGood.nsIsExt = false ∧ sGood.liveExtVmas = [] ∧ sGood.compactDetached = true ∧
    sGood.nsSize = 16384 ∧ sGood.nextVmaId = 1 ∧
    sBad.nsIsExt = true ∧ sBad.liveExtVmas = [1] ∧ sBad.compactDetached = false ∧
    sBad.nsSize = 32768 ∧ sBad.nextVmaId = 2 := by
  decide

/-- Witness 5: Full grow -> unspill on `parkEvac` -> wake -> grow again -> `finish` lifecycle
    with ZERO leaked VMAs, ZERO double-`munmap`, and `cns` (0) never unmapped. -/
theorem wit_nursery_grow_unspill_regrow_finish_clean :
    let acts : List NurseryAct :=
      [ .alloc 16384 true false, .alloc 65536 false false, .minorGc 0 true
      , .alloc 8192 false false, .parkEvac true
      , .wakeReattach, .alloc 16384 false false, .minorGc 0 true
      , .finish, .finish ]
    let st := runNursery defaultCfg (NurserySt.init defaultCfg) acts
    st.exited = true ∧ st.liveExtVmas = [] ∧ st.unmappedSet = [2, 1] ∧
    st.doubleUnmapCount = 0 ∧ !st.unmappedSet.contains 0 := by
  decide

/-- Witness 6: OOM unwind (`oomCatchMidSuppress`) while `TC+122904 = 1` resets suppression and
    unmaps the active external VMA cleanly with zero double-`munmap`. -/
theorem wit_nursery_oom_catch_mid_suppress_zero_leak :
    let sGrown := runNursery defaultCfg (NurserySt.init defaultCfg)
      [ .alloc 16384 true false, .alloc 65536 false false, .minorGc 0 true, .alloc 4096 false false ]
    let sPre := actorCatchPreFinish { sGrown with preemptSuppress := 1 }
    let sDone := nurseryStep defaultCfg sGrown .oomCatchMidSuppress
    sGrown.liveExtVmas = [1] ∧ sPre.preemptSuppress = 0 ∧
    sDone.exited = true ∧ sDone.liveExtVmas = [] ∧
    sDone.unmappedSet = [1] ∧ sDone.doubleUnmapCount = 0 := by
  decide

/-- Witness 7: Fleet of 4 steady-state 8..15 KiB actors: live `parkEvacStep` has 0 live external
    VMAs while mutated `parkEvacWithoutSuppress` leaks 4 VMAs (1 per actor). -/
theorem wit_nursery_fleet_zero_vs_four_leaks :
    let mk := fun u => { NurserySt.init defaultCfg with used := u, gcBytesAlloc := 65536, hasOldGen := true }
    let fleet := [mk 8192, mk 10240, mk 12288, mk 15360]
    fleetLiveVmas (fleet.map (fun s => parkEvacStep defaultCfg s true)) = 0 ∧
    fleetLiveVmas (fleet.map (fun s => parkEvacWithoutSuppress defaultCfg s true)) = 4 := by
  decide

/-- Witness 8 (Non-vacuous instantiation of `trace_zero_lost_wakeup` on 2 accepters):
    Direct application of the headline theorem on `twoAccepterRacePrePark`, showing accepter `1`
    immediately retries (`phase 1 = .ready`) and accepts the queued connection (`backlog = 0`). -/
theorem wit_epoll_2_accepter_zero_lost_wakeup_instantiation :
    (waitParkStep twoAccepterRacePrePark 1).phase 1 = .ready ∨
    (dispatchStep (waitParkStep twoAccepterRacePrePark 1)).phase 1 = .woken :=
  trace_zero_lost_wakeup
    [ .initTable
    , .sample 0, .acceptTry 0, .waitPark 0
    , .sample 1, .acceptTry 1
    , .arrive 2
    , .dispatch
    , .sample 0, .acceptTry 0 ]
    1 2 1 0
    (by decide) (by decide) (by decide) (by decide)

/-- Witness 9: First-link pre-init race (`A1` samples before `initTable` -> `tok = 1`, peer `A0`
    initializes + first-links `epp: 0 -> 1`, `arrive 2`, `dispatch`, `A0` accepts 1):
    live `waitParkStep` retries `A1` immediately and drains `backlog = 0`, whereas
    mutated `waitParkWithoutTok` strands `backlog = 1`! -/
theorem wit_epoll_first_link_pre_init_race :
    let sPre := runEpoll ListenerSt.init
      [ .sample 1, .acceptTry 1
      , .initTable, .sample 0, .acceptTry 0, .waitPark 0
      , .arrive 2, .dispatch, .sample 0, .acceptTry 0 ]
    let sGood := runEpoll (waitParkStep sPre 1) [.sample 1, .acceptTry 1]
    let sBad := waitParkWithoutTok sPre 1
    sPre.phase 1 = .eagain 1 0 0 ∧ sPre.epp = 2 ∧
    sGood.backlog = 0 ∧ sGood.phase 1 = .busy ∧
    sBad.backlog = 1 ∧ sBad.edgePending = false ∧ sBad.phase 1 = .parked := by
  decide

/-- Witness 10: Bit-31 sticky ERR/HUP non-spin termination vs `captureTokStrippedBit31` spin. -/
theorem wit_epoll_sticky_bit31_no_spin_vs_stripped_spin :
    let sSticky := runEpoll ListenerSt.init
      [ .initTable, .sample 0, .acceptTry 0, .waitPark 0
      , .arriveErrHup, .dispatch ]
    let sParked := runEpoll sSticky [.sample 0, .acceptTry 0, .waitPark 0]
    sSticky.epp = STICKY_BIT + 2 ∧
    sParked.phase 0 = .parked ∧ sParked.waiters = [0] ∧
    tokMismatch true sSticky.epp (captureTok true sSticky.epp) = false ∧
    tokMismatch true sSticky.epp (captureTokStrippedBit31 true sSticky.epp) = true := by
  decide

/-- Witness 11: Even with bit 31 already sticky, a subsequent `dispatch` still advances bits `0..30`
    and causes `waitParkStep` to retry instead of missing the new arrival. -/
theorem wit_epoll_sticky_bit31_new_arrival_retries :
    let sSticky := runEpoll ListenerSt.init
      [ .initTable, .sample 0, .acceptTry 0, .waitPark 0
      , .arriveErrHup, .dispatch ]
    let sAfter := runEpoll sSticky
      [ .sample 0, .acceptTry 0, .arrive 1, .dispatch, .waitPark 0 ]
    sSticky.epp = STICKY_BIT + 2 ∧
    sAfter.epp = STICKY_BIT + 3 ∧
    sAfter.phase 0 = .ready := by
  decide

/-- Witness 12: Forbidden `SETTINGS` frame (`ft = 4`) followed immediately by oversized `DATA`
    in the same chunk: `scanChunk` sets `ft = -2`, `readRespCheck` returns `.okComplete`,
    and `finishResponseDecision` emits `.connClose 261` (NEVER `.streamCancel268`), contrasted
    against mutated `readRespCheckBadOrder`! -/
theorem wit_h3_forbidden_settings_precedence_vs_bad_order :
    -- Frame 1: SETTINGS (type 4, len 0) = [4, 0]; Frame 2: DATA (type 0, len 8, 8 bytes payload)
    let wire : List Nat := [4, 0, 0, 8, 65, 65, 65, 65, 65, 65, 65, 65]
    let sc := scanChunk H3Scan.init wire 0
    -- Even if we pretend `total = 999999` (> rawCap) and `dataBytes` exceeds `cap = 4`:
    let stGood := readRespCheck 999999 sc false 4 100
    let actGood := finishResponseDecision stGood wire true false
    let stBad := readRespCheckBadOrder 999999 sc false 4 100
    let actBad := finishResponseDecision stBad wire true false
    sc.ft = -2 ∧ sc.dataBytes = 0 ∧
    stGood = .okComplete ∧ actGood = .connClose 261 ∧
    stBad = .cancelCapOrTimeout ∧ actBad = .streamCancel268 := by
  decide

/-- Witness 13: Server `PUSH_PROMISE` (`ft = 5`) on a request stream takes strict precedence
    and closes the connection with `H3_ID_ERROR` (264), never stream-cancel `268`. -/
theorem wit_h3_server_push_promise_264_precedence :
    let wire : List Nat := [5, 1, 0]
    let sc := scanChunk H3Scan.init wire 0
    let st := readRespCheck 999999 sc false 0 0
    let act := finishResponseDecision st wire true true
    sc.ft = -2 ∧ st = .okComplete ∧ act = .connClose 264 := by
  decide

/-- Witness 14: 8-byte overflowing type varint (`0xd0 ..`) AND valid type + 8-byte overflowing
    length varint (`0x00, 0xd0 ..`), including split across chunks, set `ft = -2` and close
    the connection with `H3_FRAME_ERROR` (262). -/
theorem wit_h3_8byte_varint_overflow_type_and_len_262 :
    let badType : List Nat := [208, 0, 0, 0, 0, 0, 0, 0]
    let badLen : List Nat := [0, 208, 0, 0, 0, 0, 0, 0, 0]
    let scType := scanAll H3Scan.init [[208, 0, 0], [0, 0, 0, 0, 0]]
    let scLen := scanAll H3Scan.init [[0, 208, 0, 0], [0, 0, 0, 0, 0]]
    scType.ft = -2 ∧
    finishResponseDecision (readRespCheck 999999 scType false 10 0) badType true false = .connClose 262 ∧
    scLen.ft = -2 ∧
    finishResponseDecision (readRespCheck 999999 scLen false 10 0) badLen true false = .connClose 262 := by
  decide

/-- Witness 15: `acr-h3-request-cap` with `cap = 4096` bounds `rawCap = 135168` (`4096 + 131072`),
    cancelling a GREASE/unknown-frame flood with `.streamCancel268` instead of buffering 64 MiB. -/
theorem wit_h3_grease_raw_cap_blocks_amplification :
    -- Mid-frame GREASE type 0x21 (33) scanner state with `rem := 500000` remaining payload bytes
    -- and `dataBytes := 0` (non-DATA frame).
    let scGrease : H3Scan := { ft := 33, rem := 500000, dataBytes := 0, hb := [] }
    rawCap 4096 = 135168 ∧
    rawCap (-1) = 67108864 ∧
    readRespCheck 135168 scGrease false 4096 1000 = .needMore ∧
    readRespCheck 135169 scGrease false 4096 1000 = .cancelCapOrTimeout ∧
    finishResponseDecision (readRespCheck 135169 scGrease false 4096 1000) [] true false = .streamCancel268 := by
  decide

/-- Witness 16: RFC 9000 Section 3.1/3.5: `abortStream` after completed request `FIN` emits
    1 `STOP_SENDING`, 0 `RESET_STREAM`; before `FIN` it emits 1 `STOP_SENDING` + 1 `RESET_STREAM`. -/
theorem wit_quic_abort_completed_vs_unsent_tx :
    let cSent := abortStream sampleDrainConn 268
    let cUnsent := abortStream
      { sampleDrainConn with st := { sampleDrainConn.st with txFinSent := false } } 268
    cSent.st.rxReset = -2 ∧ countStopSending cSent.pending = 1 ∧ countResetStream cSent.pending = 0 ∧
    cUnsent.st.rxReset = -2 ∧ countStopSending cUnsent.pending = 1 ∧ countResetStream cUnsent.pending = 1 := by
  decide

/-- Witness 17: Full QUIC drain cycle (`abort 268` -> in-order `streamRx 0 80` -> OOO `streamRx 85 15`
    -> duplicate `abort 268` -> `consume 80` -> `peerReset 268 100`) starting from `rxMaxData = 150`
    and `cfgMaxData = 200`: keeps `rxReset = -2` through all `streamRx`, transitions to `268` on
    `peerReset`, emits 1 `STOP_SENDING`, 0 `RESET_STREAM`, 0 `MAX_STREAM_DATA`, AND 1 `MAX_DATA`
    advancing the connection limit `150 -> 280` (`windowEnd 80 200 = 280`)! -/
theorem wit_quic_drain_preserves_max_data_zero_max_stream_data :
    let cConn2 : QuicConnSt := { sampleDrainConn with fl := { rxData := 0, rxMaxData := 150, rxBytesRead := 0 } }
    let cMid := runDrain cConn2
      [ .abort 268
      , .streamRx 0 80 false true
      , .streamRx 85 15 false true
      , .abort 268
      , .consume 80 ]
    let cEnd := drainStep cMid (.peerReset 268 100)
    cMid.st.rxReset = -2 ∧
    countStopSending cMid.pending = 1 ∧
    countResetStream cMid.pending = 0 ∧
    countMaxStreamData cMid.pending = 0 ∧
    countMaxData cMid.pending = 1 ∧
    cMid.fl.rxMaxData = 280 ∧
    cEnd.st.rxReset = 268 ∧
    countStopSending cEnd.pending = 1 ∧
    countMaxStreamData cEnd.pending = 0 := by
  decide

/-- Witness 18 (Direct non-vacuous contrast reproducing R2's `-2 -> -1` bug):
    On the exact trace of `streamRxStepClobberNeg1_leaks_vs_live_clean`, live `streamRxStep`
    emits 0 `MAX_STREAM_DATA` and 1 `STOP_SENDING`, whereas mutated `streamRxStepClobberNeg1`
    clobbers `rxReset` to `-1` and leaks both a `MAX_STREAM_DATA` and a duplicate `STOP_SENDING`. -/
theorem wit_quic_mutated_clobber_neg1_r2_reproduction :
    let cGood := runDrain sampleDrainConn
      [.abort 268, .streamRx 0 60 false true, .streamRx 70 10 false true, .abort 268, .consume 60]
    let cBad1 := drainStepMutatedRx (drainStepMutatedRx (abortStream sampleDrainConn 268) 0 60) 70 10
    let cBad2 := consumeCredit cBad1 60
    let cBad3 := abortStream cBad2 268
    cGood.st.rxReset = -2 ∧ countMaxStreamData cGood.pending = 0 ∧ countStopSending cGood.pending = 1 ∧
    cBad1.st.rxReset = -1 ∧ countMaxStreamData cBad2.pending = 1 ∧ countStopSending cBad3.pending = 2 :=
  streamRxStepClobberNeg1_leaks_vs_live_clean.elim (fun h1 hrest =>
    hrest.elim (fun h2 hrest2 =>
      hrest2.elim (fun _ hrest3 =>
        hrest3.elim (fun h4 hrest4 =>
          hrest4.elim (fun _ hrest5 =>
            hrest5.elim (fun h5 hrest6 =>
              hrest6.elim (fun h6 h7 => ⟨h1, h4, h2, h5, h6, h7⟩)))))))

/-- Witness 19 (Non-vacuous instantiation of global `reachable_zero_lost_wakeup_global`):
    After the 2-accepter race + live `waitPark 1`, `reachable_zero_lost_wakeup_global` applies
    directly with `backlog = 1 > 0` (`waiters = []`, zero parked accepters!). -/
theorem wit_epoll_global_reachable_zero_lost_wakeup :
    let acts : List EpollAct :=
      [ .initTable
      , .sample 0, .acceptTry 0, .waitPark 0
      , .sample 1, .acceptTry 1
      , .arrive 2
      , .dispatch
      , .sample 0, .acceptTry 0
      , .waitPark 1 ]
    let s := runEpoll ListenerSt.init acts
    (s.etLinked = true ∧ s.edgePending = true) ∨
    s.cachedIn = true ∨
    (s.waiters = [] ∧ ∀ a, s.phase a ≠ .parked) :=
  reachable_zero_lost_wakeup_global
    [ .initTable
    , .sample 0, .acceptTry 0, .waitPark 0
    , .sample 1, .acceptTry 1
    , .arrive 2
    , .dispatch
    , .sample 0, .acceptTry 0
    , .waitPark 1 ]
    (by decide) (by decide)

/-- Witness 20 (Non-vacuous instantiation of unconditional `finishResponse_scanAll_neg2_routes_connClose`):
    On a split 8-byte overflowing length varint across two chunks (`[[0, 208, 0, 0], [0, 0, 0, 0, 0]]`),
    the unconditional theorem derives `.connClose code ∧ code ∈ {261, 262, 264}` with NO `hcode`
    assumption at all! -/
theorem wit_h3_unconditional_scanAll_connClose_instantiation :
    let cs : List (List Nat) := [[0, 208, 0, 0], [0, 0, 0, 0, 0]]
    let code := requestFrameCode (joinBytes cs) 0 true
    finishResponseDecision (readRespCheck 999999 (scanAll H3Scan.init cs) false 10 0)
      (joinBytes cs) true false = .connClose code ∧
    (code = 261 ∨ code = 262 ∨ code = 264) :=
  finishResponse_scanAll_neg2_routes_connClose
    [[0, 208, 0, 0], [0, 0, 0, 0, 0]] 999999 false 10 0 true false (by decide)

end AdaptiveNurseryEpollH3Witnesses




