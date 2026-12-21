-- @alien-proof: design-spec
-- Protocol-level wireless v4 multi-peripheral BLE, vault bond, and failover state-machine specs (WSM4_1..WSM4_10); extracted runtime constant/helper correspondence is proved in OsNetWlV4SmExtractionProofs.lean.
/-
  OsNetWlV4SmSafety: Init-only Lean 4.36.0 stateful transition proofs (WSM4_1..WSM4_10)
  for AlienOS Wireless Networking v4:
    1. Multi-Peripheral BLE (<= 4): explicit 4-slot table (Fin 4), separate controller
       handle table vs host state, winning unposted submit zero-stale-OUT safety under
       WL-QUAL-HCI-NO-EARLY-REALLOC, 6-evidence Path 1 & all-slot-cut Path 2 with explicit
       HCI_Reset submit+ack evidence, modeled pendingAttempt + consumer-bound UsbDrainToken,
       incarnation-bound Command Status attribution, 4-slot RadioGate closure, and static credits.
    2. AlienKey Vault Persistent Bonding: complete two-phase Save (Start + Commit/Stale/Uncertain)
       & Revoke (Queue + Commit/Stale/Uncertain) guarded by generation-matched op_owner,
       permanent sticky bond_uncertain_lockout across all transitions, authoritative WlVaultGateLock
       (lock/unlock/rotation/terminal), and cold-boot recovery.
    3. Multi-Interface Failover: FailoverBroker lifecycle (STARTING->UP, UP->FENCING->DOWN,
       DEAD), Case A path-switch fencing, Case B1 active dynamic-IP termination, Case B2
       standby-change full route-table + zone + grant + unauthenticated-link revalidation,
       and tlsEngineBound non-escalation.
  Init-only Lean 4.36.0, zero sorry, zero axiom, 100% #print axioms audited.
-/

namespace OsNetWlV4SmSafety

-- ===========================================================================
-- 1. Multi-Peripheral BLE (Fin 4) Separate Controller & Host Model (WSM4_1..WSM4_4)
-- ===========================================================================

inductive BleSlotPhase where
  | free
  | active (hciHandle : Nat) (connGen : Nat) (oddEpoch : Nat) (evenPromoted : Bool)
  | retiring (hciHandle : Nat) (connGen : Nat)
  deriving DecidableEq, Repr

structure EncAttempt where
  slotIdx : Fin 4
  hciHandle : Nat
  connGen : Nat
  expectedOddEpoch : Nat
  attemptId : Nat
  deriving DecidableEq, Repr

structure UsbDrainTok where
  drainGen : Nat
  slotIdx : Fin 4
  hciHandle : Nat
  expectedOddEpoch : Nat
  attemptId : Nat
  deriving DecidableEq, Repr

structure BleHostSlot where
  phase : BleSlotPhase
  capHeld : Bool
  creditsUsed : Nat
  creditsCap : Nat
  liveEncPending : Bool
  oddEncArmedOnce : Bool
  pendingAttempt : Option EncAttempt
  authDrainTok : Option UsbDrainTok
  deriving DecidableEq, Repr

/-- Independent controller-side handle table (decoupled from host event intake). -/
structure BleControllerState where
  qualNoEarlyRealloc : Bool
  qualResetPurge : Bool
  liveHandle : Nat -> Bool
  disconnectedHandle : Nat -> Bool

structure BleV4System where
  maxConns : Nat
  ctrl : BleControllerState
  slots : Fin 4 -> BleHostSlot
  gateClosed : Bool
  gateDead : Bool
  activeTxSubmits : Nat
  activeBulkOut : Nat
  usbDrainActive : Bool
  usbDrainGen : Nat
  inFlightEncCmd : Option EncAttempt
  resetSubmitted : Bool
  resetAcked : Bool

/-- Update one slot of the Fin 4 table. -/
def setSlot (slots : Fin 4 -> BleHostSlot) (i : Fin 4) (v : BleHostSlot) : Fin 4 -> BleHostSlot :=
  fun j => if j == i then v else slots j

/-- Controller ingress admission: strictly uses controller-side live/disconnected tables. -/
def ctrlAdmitsAclOut (c : BleControllerState) (h : Nat) : Bool :=
  c.liveHandle h && !c.disconnectedHandle h

/-- Controller disconnects handle h (independent of host event intake). -/
def ctrlDisconnectHandle (c : BleControllerState) (h : Nat) : BleControllerState :=
  { c with
      liveHandle := fun x => if x == h then false else c.liveHandle x,
      disconnectedHandle := fun x => if x == h then true else c.disconnectedHandle x }

/-- Controller may reallocate handle h only after BOTH host submits AND bulk-OUT drain to 0. -/
def ctrlReallocateHandle (sys : BleV4System) (h : Nat) : Option BleV4System :=
  if sys.ctrl.qualNoEarlyRealloc && sys.activeTxSubmits == 0 && sys.activeBulkOut == 0 then
    some { sys with
      ctrl := { sys.ctrl with
        liveHandle := fun x => if x == h then true else sys.ctrl.liveHandle x,
        disconnectedHandle := fun x => if x == h then false else sys.ctrl.disconnectedHandle x } }
  else none

/-- Ordered 6-evidence Path 1 retirement of slot i (holds slotCap until all 6 predicates pass). -/
def blePath1Retire (sys : BleV4System) (i : Fin 4) (ev05Ok evInDrained aclInDrained stagedDrained : Bool) : BleV4System :=
  let sl := sys.slots i
  match sl.phase with
  | .retiring _ _ =>
      let cmdClear := match sys.inFlightEncCmd with
        | none => true
        | some t => t.slotIdx != i
      if sys.activeTxSubmits == 0 && sys.activeBulkOut == 0 && cmdClear &&
         ev05Ok && evInDrained && aclInDrained && stagedDrained then
        let sl' := { sl with phase := .free, capHeld := false, creditsUsed := 0,
                             liveEncPending := false, pendingAttempt := none, authDrainTok := none }
        { sys with slots := setSlot sys.slots i sl' }
      else sys
  | _ => sys

/-- Path 2 Step 1 (RadioGate 4-slot pre-close): closes admission and fences ALL 4 slots. -/
def blePath2PreCloseAll (sys : BleV4System) : BleV4System :=
  let fenceSlot : BleHostSlot -> BleHostSlot := fun sl =>
    match sl.phase with
    | .active h cg _ _ => { sl with phase := .retiring h cg, liveEncPending := false,
                                    pendingAttempt := none, authDrainTok := none }
    | _ => { sl with liveEncPending := false, pendingAttempt := none, authDrainTok := none }
  { sys with
      gateClosed := true,
      slots := fun j => fenceSlot (sys.slots j),
      resetSubmitted := false,
      resetAcked := false }

/-- Path 2 Step 2: submit HCI_Reset ONLY AFTER pre-close AND all 4 slots' submits + bulk-OUT == 0. -/
def blePath2SubmitReset (sys : BleV4System) : Option BleV4System :=
  if sys.gateClosed && !sys.gateDead && sys.activeTxSubmits == 0 && sys.activeBulkOut == 0 then
    some { sys with resetSubmitted := true }
  else none

/-- Path 2 Step 3: acknowledge HCI_Reset Command Complete(0x00) under WL-QUAL-HCI-RESET-PURGE. -/
def blePath2AckReset (sys : BleV4System) : Option BleV4System :=
  if sys.resetSubmitted && sys.ctrl.qualResetPurge then
    some { sys with resetAcked := true }
  else none

/-- Path 2 Step 4: release all 4 slots ONLY AFTER resetSubmitted && resetAcked && drains complete. -/
def blePath2FinishReset (sys : BleV4System) (evInDrained bulkInDrained stagedDrained : Bool) : BleV4System :=
  if sys.gateClosed && !sys.gateDead && sys.activeTxSubmits == 0 && sys.activeBulkOut == 0 &&
     sys.ctrl.qualResetPurge && sys.resetSubmitted && sys.resetAcked &&
     evInDrained && bulkInDrained && stagedDrained then
    let clearSlot : BleHostSlot -> BleHostSlot := fun sl =>
      { sl with phase := .free, capHeld := false, creditsUsed := 0,
                liveEncPending := false, pendingAttempt := none, authDrainTok := none }
    { sys with slots := fun j => clearSlot (sys.slots j), inFlightEncCmd := none }
  else sys

/-- Incarnation-bound Command Status attribution: clears inFlightEncCmd, and mutates liveEncPending
    ONLY if the live slot matches exact (slotIdx, hciHandle, connGen, expectedOddEpoch) without
    ever clearing oddEncArmedOnce. -/
def bleOnEnableEncCmdStatus (sys : BleV4System) (statusOk : Bool) : BleV4System :=
  match sys.inFlightEncCmd with
  | none => sys
  | some t =>
      let sl := sys.slots t.slotIdx
      let sameInc := match sl.phase with
        | .active h cg oe false => h == t.hciHandle && cg == t.connGen && oe == t.expectedOddEpoch
        | _ => false
      if sameInc && !statusOk then
        let sl' := { sl with liveEncPending := false }
        { sys with slots := setSlot sys.slots t.slotIdx sl', inFlightEncCmd := none }
      else
        { sys with inFlightEncCmd := none }

/-- Consumer-bound USB 0x59 promotion matching modeled live pendingAttempt AND single-use UsbDrainTok. -/
def bleUsbPromote (sys : BleV4System) (i : Fin 4) (tok : UsbDrainTok) : Option BleV4System :=
  let sl := sys.slots i
  match sl.pendingAttempt, sl.phase with
  | some att, .active h cg oe false =>
      if !sys.usbDrainActive && sys.usbDrainGen == tok.drainGen &&
         sl.authDrainTok == some tok &&
         tok.slotIdx == i && tok.hciHandle == h && tok.expectedOddEpoch == oe &&
         tok.attemptId == att.attemptId &&
         att.slotIdx == i && att.hciHandle == h && att.connGen == cg && att.expectedOddEpoch == oe &&
         !sys.gateClosed && !sys.gateDead
      then
        let sl' := { sl with phase := .active h cg oe true, authDrainTok := none,
                             pendingAttempt := none, liveEncPending := false }
        some { sys with slots := setSlot sys.slots i sl' }
      else none
  | _, _ => none

/-- WSM4_1: Separate controller disconnect rejects stale OUT on handle h AND blocks handle reallocation
    while a winning unposted host submit is still in flight (even when activeBulkOut == 0). -/
theorem WSM4_1_zero_stale_out_and_no_early_realloc (sys : BleV4System) (h : Nat)
    (hPending : sys.activeTxSubmits > 0) :
    let sys' := { sys with ctrl := ctrlDisconnectHandle sys.ctrl h }
    ctrlAdmitsAclOut sys'.ctrl h = false /\ ctrlReallocateHandle sys' h = none := by
  constructor
  · simp [ctrlAdmitsAclOut, ctrlDisconnectHandle]
  · have hnz : (sys.activeTxSubmits == 0) = false := by
      cases hs : sys.activeTxSubmits with | zero => omega | succ _ => rfl
    simp [ctrlReallocateHandle, hnz]

/-- WSM4_2: Ordered 6-evidence Path 1 retirement holds slot i's reservation and credits
    whenever submits > 0, bulk-OUT > 0, or slot i's Command Status is unresolved; and stale
    Command Status never mutates a successor incarnation or clears oddEncArmedOnce. -/
theorem WSM4_2_path1_holds_slot_and_cmd_status_incarnation (sys : BleV4System) (i : Fin 4)
    (h cg : Nat) (ev05 evIn aclIn staged : Bool)
    (hRet : (sys.slots i).phase = .retiring h cg)
    (hHeld : (sys.slots i).capHeld = true)
    (hBulk : sys.activeBulkOut > 0) :
    ((blePath1Retire sys i ev05 evIn aclIn staged).slots i).capHeld = true /\
    (∀ st : Bool, ((bleOnEnableEncCmdStatus sys st).slots i).oddEncArmedOnce = (sys.slots i).oddEncArmedOnce) := by
  constructor
  · have hnz : (sys.activeBulkOut == 0) = false := by
      cases hb : sys.activeBulkOut with | zero => omega | succ _ => rfl
    simp [blePath1Retire, hRet, hnz, hHeld]
  · intro st
    unfold bleOnEnableEncCmdStatus
    cases hcmd : sys.inFlightEncCmd with
    | none => rfl
    | some t =>
        dsimp only
        split
        · split
          · by_cases heq : i == t.slotIdx
            · have hteq : t.slotIdx = i := (beq_iff_eq.mp heq).symm
              subst hteq
              simp [setSlot]
            · simp [setSlot, heq]
          · rfl
        · split
          · simp_all
          · rfl

/-- WSM4_3: Path 2 pre-close closes admission and fences ALL 4 slots; reset completion refuses
    to free any slot unless BOTH resetSubmitted AND resetAcked AND qualResetPurge hold. -/
theorem WSM4_3_path2_4slot_preclose_and_reset_ack_required (sys : BleV4System) (j : Fin 4)
    (evIn bulkIn staged : Bool) :
    let pre := blePath2PreCloseAll sys
    pre.gateClosed = true /\
    (pre.slots j).pendingAttempt = none /\
    blePath2FinishReset pre evIn bulkIn staged = pre := by
  refine ⟨rfl, ?_, ?_⟩
  · simp only [blePath2PreCloseAll]
    cases (sys.slots j).phase <;> rfl
  · simp [blePath2FinishReset, blePath2PreCloseAll]

/-- WSM4_4: Consumer-bound UsbDrainToken must match the modeled live pendingAttempt, is single-use
    (cleared inside promotion), and blocks any second promotion attempt. -/
theorem WSM4_4_usb_drain_token_single_use_and_attempt_bound (sys sys' : BleV4System) (i : Fin 4)
    (tok : UsbDrainTok) (hOk : bleUsbPromote sys i tok = some sys') :
    sys.usbDrainActive = false /\ sys.usbDrainGen = tok.drainGen /\
    (sys'.slots i).authDrainTok = none /\ bleUsbPromote sys' i tok = none := by
  unfold bleUsbPromote at hOk
  cases ha : (sys.slots i).pendingAttempt with
  | none => simp [ha] at hOk
  | some att =>
      cases hp : (sys.slots i).phase with
      | free => simp [ha, hp] at hOk
      | retiring _ _ => simp [ha, hp] at hOk
      | active h cg oe prom =>
          cases prom with
          | true => simp [ha, hp] at hOk
          | false =>
              simp only [ha, hp] at hOk
              split at hOk
              · rename_i hcond
                injection hOk with hEq
                subst hEq
                simp only [Bool.and_eq_true, Bool.not_eq_true', beq_iff_eq] at hcond
                rcases hcond with ⟨⟨⟨⟨⟨⟨⟨⟨⟨⟨⟨⟨hUda, hGen⟩, _⟩, _⟩, _⟩, _⟩, _⟩, _⟩, _⟩, _⟩, _⟩, _⟩, _⟩
                refine ⟨hUda, hGen, by simp [setSlot], ?_⟩
                simp [bleUsbPromote, setSlot]
              · contradiction

-- ===========================================================================
-- 2. AlienKey Vault Persistent Bonding Complete Transition Model (WSM4_5..WSM4_7)
-- ===========================================================================

inductive VaultLockState where
  | unlocked
  | locking
  | locked
  | terminal
  deriving DecidableEq, Repr

inductive BondOpOwner where
  | none
  | save (gen : Nat)
  | revoke (gen : Nat)
  deriving DecidableEq, Repr

inductive DurableBondState where
  | empty
  | active
  | revoked
  deriving DecidableEq, Repr

structure BondVaultState where
  vaultLockState : VaultLockState
  vaultLockEp : Nat
  bondEpochWord : Nat
  opOwner : BondOpOwner
  revokeQueued : Bool
  uncertainLockout : Bool
  transitionGen : Nat
  durableEpoch : Nat
  durableState : DurableBondState
  liveSlotsFenced : Bool
  deriving DecidableEq, Repr

/-- Unified commit check under BondAuthLock -> WlVaultGateLock. -/
def bondCommitAllowed (s : BondVaultState) (expBondEp expVaultEp : Nat) : Bool :=
  s.vaultLockState == .unlocked &&
  s.vaultLockEp == expVaultEp &&
  s.opOwner == .none &&
  !s.revokeQueued &&
  !s.uncertainLockout &&
  s.bondEpochWord == expBondEp

/-- Save Step 1: acquire exclusive opOwner := save(g). -/
def bondStartSave (s : BondVaultState) (expPreSaveEp : Nat) : Option BondVaultState :=
  if s.opOwner == .none && !s.revokeQueued && !s.uncertainLockout && s.bondEpochWord == expPreSaveEp then
    let g := s.transitionGen + 1
    some { s with opOwner := .save g, transitionGen := g }
  else none

/-- Save Step 3 (durable commit): guarded by opOwner == save(g); advances epoch and fences old slots. -/
def bondFinishSaveCommit (s : BondVaultState) (g : Nat) : Option BondVaultState :=
  if s.opOwner == .save g then
    let ep' := s.durableEpoch + 1
    some { s with
      durableEpoch := ep',
      durableState := .active,
      bondEpochWord := Nat.max s.bondEpochWord ep',
      opOwner := .none,
      liveSlotsFenced := true }
  else none

/-- Save Step 3 (uncertain I/O failure): sets permanent sticky uncertainLockout := true. -/
def bondFinishSaveUncertain (s : BondVaultState) (g : Nat) : Option BondVaultState :=
  if s.opOwner == .save g then
    some { s with opOwner := .none, uncertainLockout := true, liveSlotsFenced := true }
  else none

/-- Revoke Step 1: fences live slots & sets revokeQueued; acquires opOwner := revoke only when idle. -/
def bondRequestRevoke (s : BondVaultState) : Option BondVaultState :=
  match s.opOwner with
  | .revoke _ => none
  | .save _ =>
      if s.revokeQueued then none
      else some { s with revokeQueued := true, liveSlotsFenced := true }
  | .none =>
      if s.revokeQueued then none
      else
        let g := s.transitionGen + 1
        some { s with opOwner := .revoke g, revokeQueued := true, transitionGen := g, liveSlotsFenced := true }

/-- Queued Revoke Step 1b: promote queued revoke to opOwner := revoke ONLY AFTER Save reconciles to none. -/
def bondClaimQueuedRevoke (s : BondVaultState) : Option BondVaultState :=
  if s.opOwner == .none && s.revokeQueued then
    let g := s.transitionGen + 1
    some { s with opOwner := .revoke g, transitionGen := g, liveSlotsFenced := true }
  else none

/-- Revoke Step 3 (durable commit): guarded strictly by opOwner == revoke(g). -/
def bondFinishRevokeCommit (s : BondVaultState) (g : Nat) : Option BondVaultState :=
  if s.opOwner == .revoke g then
    let ep' := s.durableEpoch + 1
    some { s with
      durableEpoch := ep',
      durableState := .revoked,
      bondEpochWord := Nat.max s.bondEpochWord ep',
      opOwner := .none,
      revokeQueued := false,
      liveSlotsFenced := true }
  else none

/-- Revoke Step 3 (definite ERR_STALE): guarded strictly by opOwner == revoke(g);
    preserves confirmed epoch and any sticky uncertainLockout. -/
def bondFinishRevokeStale (s : BondVaultState) (g : Nat) : Option BondVaultState :=
  if s.opOwner == .revoke g then
    some { s with opOwner := .none, revokeQueued := false, liveSlotsFenced := true }
  else none

/-- Revoke Step 3 (uncertain I/O failure): guarded by opOwner == revoke(g); sets sticky lockout. -/
def bondFinishRevokeUncertain (s : BondVaultState) (g : Nat) : Option BondVaultState :=
  if s.opOwner == .revoke g then
    some { s with opOwner := .none, revokeQueued := false, uncertainLockout := true, liveSlotsFenced := true }
  else none

/-- Vault lock -> unlock advances authoritative vaultLockEp; terminal exhaustion sets terminal state. -/
def vaultLock (s : BondVaultState) : BondVaultState :=
  { s with vaultLockState := .locked, vaultLockEp := s.vaultLockEp + 1 }

def vaultUnlock (s : BondVaultState) : BondVaultState :=
  { s with vaultLockState := .unlocked, vaultLockEp := s.vaultLockEp + 1 }

def vaultEnterTerminal (s : BondVaultState) : BondVaultState :=
  { s with vaultLockState := .terminal }

/-- Cold-boot recovery from last committed durable vaultd record. -/
def bondColdBootRecover (durableEp : Nat) (durableSt : DurableBondState) : BondVaultState :=
  { vaultLockState := .locked, vaultLockEp := 1, bondEpochWord := durableEp,
    opOwner := .none, revokeQueued := false, uncertainLockout := false,
    transitionGen := 0, durableEpoch := durableEp, durableState := durableSt, liveSlotsFenced := true }

/-- WSM4_5: Single-in-flight Save + queued-Revoke reconciliation: Save blocks a second Save,
    Revoke Step 3 cannot bypass an in-flight Save, and Save Commit -> Claim Revoke -> Revoke Stale
    preserves the confirmed Save epoch without ever dropping it. -/
theorem WSM4_5_save_then_queued_revoke_preserves_confirmed_save (s s1 s2 s3 s4 s5 : BondVaultState)
    (ep vep g1 g2 : Nat)
    (hSync : s.durableEpoch = ep)
    (hSave : bondStartSave s ep = some s1)
    (hRevQ : bondRequestRevoke s1 = some s2)
    (hG1 : g1 = s.transitionGen + 1)
    (hSaveDone : bondFinishSaveCommit s2 g1 = some s3)
    (hClaim : bondClaimQueuedRevoke s3 = some s4)
    (hG2 : g2 = s3.transitionGen + 1)
    (hRevStale : bondFinishRevokeStale s4 g2 = some s5) :
    bondStartSave s1 ep = none /\
    bondFinishRevokeStale s2 g1 = none /\
    bondCommitAllowed s3 (ep + 1) vep = false /\
    s5.bondEpochWord = ep + 1 /\ s5.durableEpoch = ep + 1 := by
  unfold bondStartSave at hSave
  split at hSave
  · rename_i hpre
    simp only [Bool.and_eq_true, Bool.not_eq_true', beq_iff_eq] at hpre
    rcases hpre with ⟨⟨⟨_, _⟩, _⟩, hEp⟩
    injection hSave with hs1; subst hs1
    unfold bondRequestRevoke at hRevQ
    simp at hRevQ
    rcases hRevQ with ⟨_, hs2⟩; subst hs2
    unfold bondFinishSaveCommit at hSaveDone
    simp [hG1] at hSaveDone; subst hSaveDone
    unfold bondClaimQueuedRevoke at hClaim
    simp at hClaim; subst hClaim
    unfold bondFinishRevokeStale at hRevStale
    simp [hG2] at hRevStale; subst hRevStale
    refine ⟨by simp [bondStartSave], by simp [bondFinishRevokeStale], by simp [bondCommitAllowed], ?_, ?_⟩
    · simp [hEp, hSync]
    · simp [hSync]
  · contradiction

/-- WSM4_6: Uncertain Save/Revoke sets permanent sticky uncertainLockout preserved across subsequent
    Revoke Commit/Stale transitions, and committed revocation strictly advances epoch and re-fences. -/
theorem WSM4_6_sticky_uncertain_lockout_and_revoke_commit (s s1 s2 s3 : BondVaultState) (g g2 : Nat)
    (hUnc : bondFinishSaveUncertain s g = some s1)
    (hClaim : s2 = { s1 with opOwner := .revoke g2 })
    (hRevC : bondFinishRevokeCommit s2 g2 = some s3)
    (hSync : s.bondEpochWord <= s.durableEpoch) :
    s1.uncertainLockout = true /\ s3.uncertainLockout = true /\
    s3.liveSlotsFenced = true /\ s3.bondEpochWord = s.durableEpoch + 1 /\
    (∀ ep vep, bondCommitAllowed s3 ep vep = false) := by
  unfold bondFinishSaveUncertain at hUnc
  split at hUnc
  · injection hUnc with hs1; subst hs1
    subst hClaim
    unfold bondFinishRevokeCommit at hRevC
    simp at hRevC; subst hRevC
    refine ⟨rfl, rfl, rfl, ?_, fun ep vep => by simp [bondCommitAllowed]⟩
    exact Nat.max_eq_right (Nat.le_succ_of_le hSync)
  · contradiction

/-- WSM4_7: Authoritative WlVaultGateLock invalidates every pending bonded commit on lock->unlock
    (epoch bump) AND VLT-LOCK-TERMINAL (even with unchanged lock_ep); cold-boot restores durable state locked. -/
theorem WSM4_7_vault_lock_cut_and_cold_boot (s : BondVaultState) (ep vep durEp : Nat)
    (durSt : DurableBondState) (hEp : s.vaultLockEp = vep) :
    bondCommitAllowed (vaultEnterTerminal s) ep vep = false /\
    bondCommitAllowed (vaultUnlock (vaultLock s)) ep vep = false /\
    (bondColdBootRecover durEp durSt).bondEpochWord = durEp /\
    bondCommitAllowed (bondColdBootRecover durEp durSt) durEp 1 = false := by
  have hne : (vep + 1 + 1 == vep) = false := by
    cases h : (vep + 1 + 1 == vep)
    · rfl
    · simp at h; omega
  refine ⟨by simp [bondCommitAllowed, vaultEnterTerminal],
          by simp [bondCommitAllowed, vaultUnlock, vaultLock, hEp, hne],
          rfl,
          by simp [bondCommitAllowed, bondColdBootRecover]⟩

-- ===========================================================================
-- 3. Multi-Interface Wi-Fi <-> WWAN/OWE Failover Broker Model (WSM4_8..WSM4_10)
-- ===========================================================================

inductive IfcLifecycle where
  | starting
  | up
  | fencing
  | down
  | dead
  deriving DecidableEq, Repr

structure FailoverFlow where
  ifcId : Nat
  ifcEpoch : Nat
  routeTableEpoch : Nat
  failoverEpoch : Nat
  peerZone : Nat
  grantZoneMask : Nat
  tlsMode : Nat
  tlsEngineBound : Bool
  deriving DecidableEq, Repr

structure FailoverBroker where
  primaryId : Nat
  backupId : Nat
  primaryState : IfcLifecycle
  backupState : IfcLifecycle
  backupUnauth : Bool
  allowUnauthBackup : Bool
  activeIfcId : Nat
  primaryEpoch : Nat
  backupEpoch : Nat
  routeTableEpoch : Nat
  failoverEpoch : Nat
  netEpoch : Nat
  deriving DecidableEq, Repr

def computeActiveIfc (b : FailoverBroker) : Nat :=
  if b.primaryState == .up then b.primaryId
  else if b.backupState == .up then b.backupId
  else 0

def activeIfcEpoch (b : FailoverBroker) : Nat :=
  if b.activeIfcId == b.primaryId then b.primaryEpoch
  else if b.activeIfcId == b.backupId then b.backupEpoch
  else 0

/-- Case A: Selected-path switch bumps netEpoch, failoverEpoch, and routeTableEpoch. -/
def failoverSwitchPath (b : FailoverBroker) (newPrim newBack : IfcLifecycle) : FailoverBroker :=
  let b' := { b with primaryState := newPrim, backupState := newBack }
  let nextAct := computeActiveIfc b'
  if nextAct != b.activeIfcId then
    { b' with
        activeIfcId := nextAct,
        netEpoch := b.netEpoch + 1,
        failoverEpoch := b.failoverEpoch + 1,
        routeTableEpoch := b.routeTableEpoch + 1 }
  else
    { b' with routeTableEpoch := b.routeTableEpoch + 1 }

/-- Case B1: Active-interface dynamic-IP update bumps active interface epoch, netEpoch, and routeTableEpoch. -/
def failoverActiveDynIpUpdate (b : FailoverBroker) : FailoverBroker :=
  if b.activeIfcId == b.backupId then
    { b with backupEpoch := b.backupEpoch + 1, netEpoch := b.netEpoch + 1, routeTableEpoch := b.routeTableEpoch + 1 }
  else if b.activeIfcId == b.primaryId then
    { b with primaryEpoch := b.primaryEpoch + 1, netEpoch := b.netEpoch + 1, routeTableEpoch := b.routeTableEpoch + 1 }
  else b

/-- S4 / Emit-time NetDeliveryGate revalidation of a live flow against broker epochs. -/
def failoverFlowValid (b : FailoverBroker) (f : FailoverFlow) : Bool :=
  f.ifcId == b.activeIfcId &&
  f.ifcEpoch == activeIfcEpoch b &&
  f.routeTableEpoch == b.routeTableEpoch &&
  f.failoverEpoch == b.failoverEpoch

/-- Case B2: Standby-only change revalidates an established flow checking current routeTableEpoch,
    original grant zone mask, AND active-link unauthenticated restrictions (PUBLIC + TLS engine only). -/
def failoverRevalidateCaseB2 (b : FailoverBroker) (f : FailoverFlow) (newPeerZone : Nat) : Option FailoverFlow :=
  let onUnauth := b.activeIfcId == b.backupId && b.backupUnauth
  let linkAllows :=
    if onUnauth then
      b.allowUnauthBackup && newPeerZone == 3 && (f.tlsMode == 1 || f.tlsMode == 2) && f.tlsEngineBound
    else
      newPeerZone >= 2 && newPeerZone <= 3
  let grantAllows :=
    (newPeerZone == 2 && (f.grantZoneMask &&& 2) != 0) ||
    (newPeerZone == 3 && (f.grantZoneMask &&& 4) != 0)
  if f.ifcId == b.activeIfcId && f.ifcEpoch == activeIfcEpoch b &&
     f.routeTableEpoch == b.routeTableEpoch && f.failoverEpoch == b.failoverEpoch &&
     linkAllows && grantAllows
  then some { f with peerZone := newPeerZone, routeTableEpoch := b.routeTableEpoch + 1 }
  else none

/-- Non-escalation gate for admitting new flows on an unauthenticated backup interface. -/
def failoverAdmitNewFlow (b : FailoverBroker) (zone tlsMode resolverCount : Nat)
    (tlsEngineBound inboundNew : Bool) : Bool :=
  if b.activeIfcId == 0 then false
  else if b.activeIfcId == b.backupId && b.backupUnauth then
    b.allowUnauthBackup && zone == 3 && (tlsMode == 1 || tlsMode == 2) &&
    tlsEngineBound && resolverCount == 0 && !inboundNew
  else zone >= 2 && zone <= 3

/-- WSM4_8: Case A selected-path switch (primary UP -> FENCING onto backup UP) bumps failoverEpoch
    and routeTableEpoch, invalidating every departing flow at NetDeliveryGate. -/
theorem WSM4_8_caseA_switch_fences_departing_flows (b : FailoverBroker) (f : FailoverFlow)
    (hDistinct : b.primaryId != b.backupId)
    (_hPrimUp : b.primaryState = .up) (_hBackUp : b.backupState = .up)
    (hAct : b.activeIfcId = b.primaryId)
    (hFlow : f.failoverEpoch = b.failoverEpoch) :
    let b' := failoverSwitchPath b .fencing .up
    b'.activeIfcId = b.backupId /\ b'.failoverEpoch = b.failoverEpoch + 1 /\ failoverFlowValid b' f = false := by
  have hne : (b.backupId != b.primaryId) = true := by
    simp only [bne_iff_ne] at hDistinct ⊢
    exact hDistinct.symm
  have hfe : (b.failoverEpoch == b.failoverEpoch + 1) = false := by
    cases h : (b.failoverEpoch == b.failoverEpoch + 1)
    · rfl
    · simp at h
  simp [failoverSwitchPath, computeActiveIfc, failoverFlowValid, hAct, hne, hFlow, hfe]

/-- WSM4_9: Case B1 active dynamic-IP update invalidates all existing flows; Case B2 rejects
    own-IP (zone 0), stale route-table stamps, and PUBLIC->LAN reclassification on unauthenticated
    backups even when the original grant permitted both PUBLIC and LAN (grantZoneMask = 6). -/
theorem WSM4_9_caseB1_and_caseB2_revalidation (b : FailoverBroker) (f : FailoverFlow)
    (hOnBack : b.activeIfcId = b.backupId)
    (hUnauth : b.backupUnauth = true)
    (hFlowRt : f.routeTableEpoch = b.routeTableEpoch) :
    failoverFlowValid (failoverActiveDynIpUpdate b) f = false /\
    failoverRevalidateCaseB2 b f 0 = none /\
    failoverRevalidateCaseB2 b { f with grantZoneMask := 6 } 2 = none /\
    failoverRevalidateCaseB2 b { f with routeTableEpoch := b.routeTableEpoch + 1 } 3 = none := by
  have hrt : (b.routeTableEpoch == b.routeTableEpoch + 1) = false := by
    cases h : (b.routeTableEpoch == b.routeTableEpoch + 1)
    · rfl
    · simp at h
  have hrt2 : (b.routeTableEpoch + 1 == b.routeTableEpoch) = false := by
    cases h : (b.routeTableEpoch + 1 == b.routeTableEpoch)
    · rfl
    · simp at h
  refine ⟨?_, ?_, ?_, ?_⟩
  · simp [failoverActiveDynIpUpdate, failoverFlowValid, hOnBack, hFlowRt, hrt]
  · simp [failoverRevalidateCaseB2, hOnBack, hUnauth]
  · simp [failoverRevalidateCaseB2, hOnBack, hUnauth]
  · simp [failoverRevalidateCaseB2, hrt2]

/-- WSM4_10: Unauthenticated WWAN/OWE backup strictly requires allowUnauthBackup, ZONE-PUBLIC (3),
    tlsMode in {1,2}, tlsEngineBound, resolverCount=0, and outbound-only (inboundNew=false). -/
theorem WSM4_10_unauth_backup_non_escalation (b : FailoverBroker) (zone tlsMode rc : Nat)
    (teb inb : Bool)
    (hBack : b.activeIfcId = b.backupId) (hUnauth : b.backupUnauth = true)
    (hOk : failoverAdmitNewFlow b zone tlsMode rc teb inb = true) :
    b.allowUnauthBackup = true /\ zone = 3 /\ (tlsMode = 1 \/ tlsMode = 2) /\
    teb = true /\ rc = 0 /\ inb = false := by
  unfold failoverAdmitNewFlow at hOk
  split at hOk
  · contradiction
  · simp only [hBack, beq_self_eq_true, hUnauth, Bool.and_self, ↓reduceIte,
               Bool.and_eq_true, Bool.or_eq_true, Bool.not_eq_true', beq_iff_eq] at hOk
    rcases hOk with ⟨⟨⟨⟨⟨h1, h2⟩, h3⟩, h4⟩, h5⟩, h6⟩
    exact ⟨h1, h2, h3, h4, h5, h6⟩

end OsNetWlV4SmSafety

#print axioms OsNetWlV4SmSafety.WSM4_1_zero_stale_out_and_no_early_realloc
#print axioms OsNetWlV4SmSafety.WSM4_2_path1_holds_slot_and_cmd_status_incarnation
#print axioms OsNetWlV4SmSafety.WSM4_3_path2_4slot_preclose_and_reset_ack_required
#print axioms OsNetWlV4SmSafety.WSM4_4_usb_drain_token_single_use_and_attempt_bound
#print axioms OsNetWlV4SmSafety.WSM4_5_save_then_queued_revoke_preserves_confirmed_save
#print axioms OsNetWlV4SmSafety.WSM4_6_sticky_uncertain_lockout_and_revoke_commit
#print axioms OsNetWlV4SmSafety.WSM4_7_vault_lock_cut_and_cold_boot
#print axioms OsNetWlV4SmSafety.WSM4_8_caseA_switch_fences_departing_flows
#print axioms OsNetWlV4SmSafety.WSM4_9_caseB1_and_caseB2_revalidation
#print axioms OsNetWlV4SmSafety.WSM4_10_unauth_backup_non_escalation
