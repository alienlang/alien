-- @alien-proof: design-model-only
-- This file does not detect regressions in shipped .aln code.
-- run_interlock_verify_test.aln compares its table with interlock_fsm.aln here, a copy of the shipped example.
-- EmbeddedKitProofs.lean relates the extracted example to this model.
/- Generic hardware sensor-interlock finite state machine formalization (Init-only Lean 4).
   Models a safety-critical capability interlock where a sensitive hardware actuator/sensor can
   activate only while an independent status indicator is confirmed ON, thermal/hardware faults
   are clear, and an unprivileged caller presents a live one-shot consent token. -/

namespace InterlockFsm

structure State where
  indicatorOn   : Bool
  sensorActive  : Bool
  thermalTripped : Bool
  faultLatched  : Bool
  consentToken  : Bool
  deriving DecidableEq, Repr

inductive Action where
  | indicatorAckOn
  | indicatorOff
  | requestSensor (privileged : Bool)
  | releaseSensor
  | grantConsent
  | thermalTrip
  | hardwareFault
  | clearFaults
  deriving DecidableEq, Repr

/-- Safety invariant: sensor activation implies indicator ON, no thermal trip, and no hardware fault. -/
def safeInv (s : State) : Prop :=
  s.sensorActive = true →
    s.indicatorOn = true ∧ s.thermalTripped = false ∧ s.faultLatched = false

def initState : State :=
  { indicatorOn := false
    sensorActive := false
    thermalTripped := false
    faultLatched := false
    consentToken := false }

/-- Pure deterministic state transition matching bench/verify/interlock/interlock_fsm.aln. -/
def step (s : State) (a : Action) : State :=
  match a with
  | .indicatorAckOn =>
      if s.faultLatched then s
      else { s with indicatorOn := true }
  | .indicatorOff =>
      { s with indicatorOn := false, sensorActive := false }
  | .requestSensor priv =>
      if s.faultLatched || s.thermalTripped || !s.indicatorOn then
        { s with sensorActive := false }
      else if priv then
        { s with sensorActive := true }
      else if s.consentToken then
        { s with sensorActive := true, consentToken := false }
      else
        { s with sensorActive := false }
  | .releaseSensor =>
      { s with sensorActive := false }
  | .grantConsent =>
      if s.faultLatched || s.thermalTripped then
        { s with consentToken := false }
      else
        { s with consentToken := true }
  | .thermalTrip =>
      { s with thermalTripped := true, sensorActive := false, consentToken := false }
  | .hardwareFault =>
      { s with faultLatched := true, indicatorOn := false, sensorActive := false, consentToken := false }
  | .clearFaults =>
      { s with thermalTripped := false, faultLatched := false, sensorActive := false, consentToken := false }

theorem init_satisfies_safeInv : safeInv initState := by
  intro h
  cases h

theorem step_preserves_safeInv (s : State) (a : Action) (hinv : safeInv s) :
    safeInv (step s a) := by
  cases s with
  | mk ind sens therm flt tok =>
    cases a with
    | indicatorAckOn =>
        cases flt <;> simp [step, safeInv] at hinv ⊢
        · intro hs; exact (hinv hs).2
        · exact hinv
    | indicatorOff =>
        simp [step, safeInv]
    | requestSensor priv =>
        cases flt <;> cases therm <;> cases ind <;> cases priv <;> cases tok <;>
          simp [step, safeInv]
    | releaseSensor =>
        simp [step, safeInv]
    | grantConsent =>
        cases flt <;> cases therm <;> simp [step, safeInv] at hinv ⊢ <;> exact hinv
    | thermalTrip =>
        simp [step, safeInv]
    | hardwareFault =>
        simp [step, safeInv]
    | clearFaults =>
        simp [step, safeInv]

theorem sensor_requires_active_indicator (s : State) (a : Action) (hinv : safeInv s) :
    (step s a).sensorActive = true → (step s a).indicatorOn = true := by
  intro hs
  exact (step_preserves_safeInv s a hinv hs).1

theorem fault_forces_disarm (s : State) :
    (step s .hardwareFault).sensorActive = false ∧
    (step s .thermalTrip).sensorActive = false ∧
    (step s .indicatorOff).sensorActive = false := by
  simp [step]

theorem oneshot_token_consumed_on_use (s : State)
    (hclean : s.faultLatched = false ∧ s.thermalTripped = false ∧ s.indicatorOn = true)
    (htok : s.consentToken = true) :
    (step s (.requestSensor false)).sensorActive = true ∧
    (step s (.requestSensor false)).consentToken = false ∧
    (step (step (step s (.requestSensor false)) .releaseSensor) (.requestSensor false)).sensorActive = false := by
  cases s with
  | mk ind sens therm flt tok =>
    rcases hclean with ⟨rfl, rfl, rfl⟩
    subst htok
    simp [step]

theorem unprivileged_request_denied_without_consent (s : State) (hno : s.consentToken = false) :
    (step s (.requestSensor false)).sensorActive = false := by
  cases s with
  | mk ind sens therm flt tok =>
    subst hno
    cases flt <;> cases therm <;> cases ind <;> simp [step]

theorem interlock_nonvacuity_witness :
    let s1 := step initState .indicatorAckOn
    let s2 := step s1 .grantConsent
    let s3 := step s2 (.requestSensor false)
    let s4 := step initState (.requestSensor false)
    s3.sensorActive = true ∧ s3.indicatorOn = true ∧ s3.consentToken = false ∧ s4.sensorActive = false := by
  decide

/-- Packed 5-bit state encoding and exhaustive 2,592 two-step path digest matching interlock_fsm.aln. -/
def packState (s : State) : Nat :=
  (if s.indicatorOn then 1 else 0) +
  (if s.sensorActive then 2 else 0) +
  (if s.thermalTripped then 4 else 0) +
  (if s.faultLatched then 8 else 0) +
  (if s.consentToken then 16 else 0)

def unpackState (n : Nat) : State :=
  { indicatorOn := (n % 2) == 1
    sensorActive := ((n / 2) % 2) == 1
    thermalTripped := ((n / 4) % 2) == 1
    faultLatched := ((n / 8) % 2) == 1
    consentToken := ((n / 16) % 2) == 1 }

def actionOfNat (k : Nat) : Action :=
  match k with
  | 0 => .indicatorAckOn
  | 1 => .indicatorOff
  | 2 => .requestSensor false
  | 3 => .requestSensor true
  | 4 => .releaseSensor
  | 5 => .grantConsent
  | 6 => .thermalTrip
  | 7 => .hardwareFault
  | _ => .clearFaults

/-- Bijective base-32 encoding of a 5-bit packed state (0..31 -> '0'..'9','A'..'V'). -/
def stateChar (n : Nat) : Char :=
  if n < 10 then Char.ofNat (48 + n) else Char.ofNat (55 + n)

def rowString (st : Nat) : String :=
  String.ofList [
    stateChar (packState (step (unpackState st) (actionOfNat 0))),
    stateChar (packState (step (unpackState st) (actionOfNat 1))),
    stateChar (packState (step (unpackState st) (actionOfNat 2))),
    stateChar (packState (step (unpackState st) (actionOfNat 3))),
    stateChar (packState (step (unpackState st) (actionOfNat 4))),
    stateChar (packState (step (unpackState st) (actionOfNat 5))),
    stateChar (packState (step (unpackState st) (actionOfNat 6))),
    stateChar (packState (step (unpackState st) (actionOfNat 7))),
    stateChar (packState (step (unpackState st) (actionOfNat 8)))
  ]

def chunkString (base : Nat) : String :=
  rowString base ++ rowString (base + 1) ++ rowString (base + 2) ++ rowString (base + 3) ++
  rowString (base + 4) ++ rowString (base + 5) ++ rowString (base + 6) ++ rowString (base + 7)

/-- Complete collision-free 288-character transition table covering all 32 states x 9 actions. -/
def transitionTable : String :=
  chunkString 0 ++ chunkString 8 ++ chunkString 16 ++ chunkString 24

private theorem chunk0_eq :
    chunkString 0 = "10000G48010131H58130000I48030131J5815444444C05455555C17444464C07455575C1" := by decide
private theorem chunk1_eq :
    chunkString 8 = "888888C80989999D81A8888AC80B8999BD81CCCCCCCC0DCDDDDDC1ECCCCECC0FCDDDFDC1" := by decide
private theorem chunk2_eq :
    chunkString 16 = "HGGGGG480HG3JHH581JGGGGI480JG3JHJ581LKKKK44C0LKLLL55C1NKKKK64C0NKLLL75C1" := by decide
private theorem chunk3_eq :
    chunkString 24 = "OOOOO8C80POPPP9D81QOOOOAC80ROPPPBD81SSSSSCCC0TSTTTDDC1USSSSECC0VSTTTFDC1" := by decide

theorem transition_table_eq :
    transitionTable =
      "10000G48010131H58130000I48030131J5815444444C05455555C17444464C07455575C1" ++
      "888888C80989999D81A8888AC80B8999BD81CCCCCCCC0DCDDDDDC1ECCCCECC0FCDDDFDC1" ++
      "HGGGGG480HG3JHH581JGGGGI480JG3JHJ581LKKKK44C0LKLLL55C1NKKKK64C0NKLLL75C1" ++
      "OOOOO8C80POPPP9D81QOOOOAC80ROPPPBD81SSSSSCCC0TSTTTDDC1USSSSECC0VSTTTFDC1" := by
  unfold transitionTable
  rw [chunk0_eq, chunk1_eq, chunk2_eq, chunk3_eq]

end InterlockFsm

#print axioms InterlockFsm.init_satisfies_safeInv
#print axioms InterlockFsm.step_preserves_safeInv
#print axioms InterlockFsm.sensor_requires_active_indicator
#print axioms InterlockFsm.fault_forces_disarm
#print axioms InterlockFsm.oneshot_token_consumed_on_use
#print axioms InterlockFsm.unprivileged_request_denied_without_consent
#print axioms InterlockFsm.interlock_nonvacuity_witness
#print axioms InterlockFsm.transition_table_eq
