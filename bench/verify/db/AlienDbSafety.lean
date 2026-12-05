/-
  AlienDbSafety.lean
  Kernel-checked Lean 4 safety proofs for AlienDB (lib/exp/db/).

  Proves five core database invariants using only Lean 4 core Init (zero Mathlib, zero sorry,
  zero native_decide, standard kernel axioms only):
    1. Secondary Index Coherence (index_coherent_empty, index_coherent_put,
       index_coherent_del, index_coherent_apply_ops)
    2. WAL Crash-Recovery Atomicity (wal_recovery_atomic, wal_torn_tail_preserves_committed,
       wal_strict_fails_on_corrupt, wal_fsm_rejects_nested_begin, plus non-vacuity witness)
    3. MVCC Snapshot Isolation & First-Committer-Wins SI (mvcc_snapshot_immutable,
       mvcc_read_monotonic, si_fcw_overlap_rejected, si_missing_lease_rejected,
       si_schema_mismatch_rejected, si_fcw_disjoint_preserves_both)
    4. Relational Query Optimizer Rewrite Soundness (filter_fusion_sound,
       filter_commute_sound, index_seek_sound)
    5. TAO Social Graph Safety (tao_count_exact_add_new, tao_count_exact_overwrite,
       tao_count_exact_del, tao_inverse_symmetric_same_shard, tao_inverse_symmetric_self,
       tao_follower_invalidation_fresh, tao_refill_fence_prevents_stale_cache,
       tao_refill_fence_accepts_fresh, tao_flush_all_clears_cache)

  Abstraction boundary (matches docs/ALIEN-DB-DESIGN.md Section 5):
    * DbSnap is modeled as an abstract finite map `Nat -> Option Row` (Alien's 32-way HAMT
      is assumed to implement finite-map semantics and checked via differential tests).
    * WAL frames are abstract typed records parameterized on an integrity predicate `valid`
      (covering both CRC32C and HMAC); byte-level LE framing is tested by ChaosDisk.
    * Isolation proves First-Committer-Wins Snapshot Isolation (SI), explicitly not SSI.
    * Relational rewrites cover pure total predicates without ORDER BY / LIMIT / float NaN.
-/

namespace AlienDbSafety

/-! ## 1. Abstract Table & Secondary Index Coherence -/

structure Row where
  pk : Nat
  idxKey : Nat
  payload : Nat
  deriving DecidableEq, Repr

abbrev Table := Nat → Option Row
abbrev SecIdx := Nat → Nat → Bool

def emptyTable : Table := fun _ => none
def emptyIdx : SecIdx := fun _ _ => false

def tblPut (tbl : Table) (r : Row) : Table :=
  fun pk => if pk == r.pk then some r else tbl pk

def tblDel (tbl : Table) (pk : Nat) : Table :=
  fun k => if k == pk then none else tbl k

def idxUnindex (idx : SecIdx) (old : Option Row) : SecIdx :=
  match old with
  | none => idx
  | some r => fun k pk => if k == r.idxKey && pk == r.pk then false else idx k pk

def idxInsert (idx : SecIdx) (r : Row) : SecIdx :=
  fun k pk => if k == r.idxKey && pk == r.pk then true else idx k pk

def idxPut (tbl : Table) (idx : SecIdx) (r : Row) : SecIdx :=
  idxInsert (idxUnindex idx (tbl r.pk)) r

def idxDel (tbl : Table) (idx : SecIdx) (pk : Nat) : SecIdx :=
  idxUnindex idx (tbl pk)

/-- Bidirectional coherence invariant: `(k, pk)` is in `idx` iff `tbl pk = some r` with `r.idxKey = k`. -/
def IndexCoherent (tbl : Table) (idx : SecIdx) : Prop :=
  ∀ k pk, idx k pk = true ↔ ∃ r, tbl pk = some r ∧ r.idxKey = k ∧ r.pk = pk

/-- All rows stored in `tbl` carry their own storage key as `r.pk`. -/
def WellKeyed (tbl : Table) : Prop :=
  ∀ pk r, tbl pk = some r → r.pk = pk

theorem empty_wellKeyed : WellKeyed emptyTable := by
  intro pk r h
  simp [emptyTable] at h

theorem put_wellKeyed (tbl : Table) (r : Row) (hw : WellKeyed tbl) :
    WellKeyed (tblPut tbl r) := by
  intro pk r' h
  simp only [tblPut] at h
  by_cases heq : pk = r.pk
  · simp [heq] at h
    subst h
    exact heq.symm
  · simp [beq_iff_eq, heq] at h
    exact hw pk r' h

theorem del_wellKeyed (tbl : Table) (dpk : Nat) (hw : WellKeyed tbl) :
    WellKeyed (tblDel tbl dpk) := by
  intro pk r h
  simp only [tblDel] at h
  by_cases heq : pk = dpk
  · simp [heq] at h
  · simp [beq_iff_eq, heq] at h
    exact hw pk r h

theorem index_coherent_empty : IndexCoherent emptyTable emptyIdx := by
  intro k pk
  simp [emptyTable, emptyIdx]

theorem index_coherent_del (tbl : Table) (idx : SecIdx) (dpk : Nat)
    (hw : WellKeyed tbl) (hc : IndexCoherent tbl idx) :
    IndexCoherent (tblDel tbl dpk) (idxDel tbl idx dpk) := by
  intro k pk
  unfold idxDel idxUnindex tblDel
  cases hold : tbl dpk with
  | none =>
    constructor
    · intro hidx
      obtain ⟨r, hr, hk, hpk⟩ := (hc k pk).mp hidx
      have hne : pk ≠ dpk := by
        intro heq
        subst heq
        rw [hold] at hr
        cases hr
      exact ⟨r, by simp [beq_iff_eq, hne, hr], hk, hpk⟩
    · rintro ⟨r, hr, hk, hpk⟩
      by_cases heq : pk = dpk
      · simp [heq] at hr
      · simp [beq_iff_eq, heq] at hr
        exact (hc k pk).mpr ⟨r, hr, hk, hpk⟩
  | some oldr =>
    have holdpk : oldr.pk = dpk := hw dpk oldr hold
    constructor
    · intro hidx
      by_cases hmatch : k = oldr.idxKey ∧ pk = oldr.pk
      · rcases hmatch with ⟨hk, hpk⟩
        simp [hk, hpk] at hidx
      · have hcond : (k == oldr.idxKey && pk == oldr.pk) = false := by
          cases h1 : (k == oldr.idxKey) <;> cases h2 : (pk == oldr.pk) <;> simp_all
        simp only [hcond, Bool.false_eq_true, ↓reduceIte] at hidx
        obtain ⟨r, hr, hrk, hrpk⟩ := (hc k pk).mp hidx
        have hne : pk ≠ dpk := by
          intro heq
          subst heq
          rw [hold] at hr
          injection hr with hreq
          subst hreq
          exact hmatch ⟨hrk.symm, holdpk.symm⟩
        exact ⟨r, by simp [beq_iff_eq, hne, hr], hrk, hrpk⟩
    · rintro ⟨r, hr, hrk, hrpk⟩
      by_cases heq : pk = dpk
      · simp [heq] at hr
      · simp [beq_iff_eq, heq] at hr
        have hnepk : pk ≠ oldr.pk := by rw [holdpk]; exact heq
        have hcond : (k == oldr.idxKey && pk == oldr.pk) = false := by
          have : (pk == oldr.pk) = false := beq_false_of_ne hnepk
          simp [this]
        simp [hcond]
        exact (hc k pk).mpr ⟨r, hr, hrk, hrpk⟩

theorem index_coherent_put (tbl : Table) (idx : SecIdx) (nr : Row)
    (hw : WellKeyed tbl) (hc : IndexCoherent tbl idx) :
    IndexCoherent (tblPut tbl nr) (idxPut tbl idx nr) := by
  intro k pk
  have hdel := index_coherent_del tbl idx nr.pk hw hc
  unfold idxPut idxInsert tblPut
  by_cases hpk : pk = nr.pk
  · subst hpk
    by_cases hk : k = nr.idxKey
    · subst hk
      simp
    · simp [hk]
      constructor
      · intro hidx
        have hdel' : idxDel tbl idx nr.pk k nr.pk = true := hidx
        obtain ⟨r, hr, _, _⟩ := (hdel k nr.pk).mp hdel'
        simp [tblDel] at hr
      · intro heq
        exact False.elim (hk heq.symm)
  · have hbeq : (pk == nr.pk) = false := beq_false_of_ne hpk
    simp [hbeq]
    have hdel' := hdel k pk
    unfold tblDel idxDel at hdel'
    simp [hbeq] at hdel'
    exact hdel'

/-! ## 2. WAL Crash-Recovery Atomicity -/

inductive TxnOp where
  | put (r : Row)
  | del (pk : Nat)
  deriving DecidableEq, Repr

def applyOp (tbl : Table) : TxnOp → Table
  | .put r => tblPut tbl r
  | .del pk => tblDel tbl pk

def applyOps (tbl : Table) : List TxnOp → Table
  | [] => tbl
  | op :: rest => applyOps (applyOp tbl op) rest

theorem index_coherent_apply_ops (tbl : Table) (idx : SecIdx) (ops : List TxnOp)
    (hw : WellKeyed tbl) (hc : IndexCoherent tbl idx) :
    ∃ idx', WellKeyed (applyOps tbl ops) ∧ IndexCoherent (applyOps tbl ops) idx' := by
  induction ops generalizing tbl idx with
  | nil => exact ⟨idx, hw, hc⟩
  | cons op rest ih =>
    cases op with
    | put r =>
      exact ih (tblPut tbl r) (idxPut tbl idx r)
        (put_wellKeyed tbl r hw) (index_coherent_put tbl idx r hw hc)
    | del pk =>
      exact ih (tblDel tbl pk) (idxDel tbl idx pk)
        (del_wellKeyed tbl pk hw) (index_coherent_del tbl idx pk hw hc)

inductive WalFrame where
  | beginTx (txId : Nat)
  | opFrame (txId : Nat) (op : TxnOp)
  | commitTx (txId : Nat)
  deriving DecidableEq, Repr

structure ReplayAcc where
  committed : Table
  inTxn : Bool
  curTx : Nat
  staged : List TxnOp

/-- Non-interleaved single-writer WAL replay FSM (uncommitted tail discarded cleanly on EOF). -/
def replayStep (acc : ReplayAcc) (f : WalFrame) : ReplayAcc :=
  match f with
  | .beginTx tid =>
    if acc.inTxn then acc
    else { acc with inTxn := true, curTx := tid, staged := [] }
  | .opFrame tid op =>
    if acc.inTxn && acc.curTx == tid then
      { acc with staged := acc.staged ++ [op] }
    else acc
  | .commitTx tid =>
    if acc.inTxn && acc.curTx == tid then
      { committed := applyOps acc.committed acc.staged, inTxn := false, curTx := 0, staged := [] }
    else acc

def replayFrames (acc : ReplayAcc) : List WalFrame → ReplayAcc
  | [] => acc
  | f :: rest => replayFrames (replayStep acc f) rest

def recover (base : Table) (wal : List WalFrame) : Table :=
  (replayFrames { committed := base, inTxn := false, curTx := 0, staged := [] } wal).committed

/-- Encode a single transaction as `[beginTx, opFrame ..., commitTx]`. -/
def encodeTxn (tid : Nat) (ops : List TxnOp) : List WalFrame :=
  [.beginTx tid] ++ ops.map (.opFrame tid) ++ [.commitTx tid]

theorem replayFrames_append (acc : ReplayAcc) (xs ys : List WalFrame) :
    replayFrames acc (xs ++ ys) = replayFrames (replayFrames acc xs) ys := by
  induction xs generalizing acc with
  | nil => rfl
  | cons x rest ih => exact ih (replayStep acc x)

theorem replay_opFrames_accum (base : Table) (tid : Nat) (pre ops : List TxnOp) :
    replayFrames { committed := base, inTxn := true, curTx := tid, staged := pre }
                 (ops.map (.opFrame tid)) =
    { committed := base, inTxn := true, curTx := tid, staged := pre ++ ops } := by
  induction ops generalizing pre with
  | nil => simp [replayFrames]
  | cons op rest ih =>
    simp only [List.map_cons, replayFrames, replayStep, beq_self_eq_true, Bool.and_self, ↓reduceIte]
    rw [ih (pre ++ [op])]
    simp [List.append_assoc]

/-- Replaying one complete encoded transaction applies all its ops atomically and returns to IDLE. -/
theorem replay_encodeTxn_idle (base : Table) (tid : Nat) (ops : List TxnOp) :
    replayFrames { committed := base, inTxn := false, curTx := 0, staged := [] }
                 (encodeTxn tid ops) =
    { committed := applyOps base ops, inTxn := false, curTx := 0, staged := [] } := by
  unfold encodeTxn
  rw [replayFrames_append, replayFrames_append]
  simp only [replayFrames, replayStep, Bool.false_eq_true, ↓reduceIte]
  rw [replay_opFrames_accum]
  simp

/-- Any uncommitted tail (Begin + arbitrary ops, no Commit) leaves committed state unchanged. -/
theorem wal_uncommitted_tail_preserves_committed (base : Table) (tid : Nat) (ops : List TxnOp) :
    recover base ([.beginTx tid] ++ ops.map (.opFrame tid)) = base := by
  unfold recover
  rw [replayFrames_append]
  simp only [replayFrames, replayStep, Bool.false_eq_true, ↓reduceIte]
  rw [replay_opFrames_accum]

/-- WAL Crash-Recovery Atomicity: committed prefix followed by any torn uncommitted tail recovers exact committed state. -/
theorem wal_torn_tail_preserves_committed (base : Table) (tid1 tid2 : Nat)
    (ops1 tornOps : List TxnOp) :
    recover base (encodeTxn tid1 ops1 ++ ([.beginTx tid2] ++ tornOps.map (.opFrame tid2))) =
    applyOps base ops1 := by
  unfold recover
  rw [replayFrames_append, replay_encodeTxn_idle]
  rw [replayFrames_append]
  simp only [replayFrames, replayStep, Bool.false_eq_true, ↓reduceIte]
  rw [replay_opFrames_accum]

/-- Strict replay parameterized on an opaque integrity predicate `valid` (CRC32C or HMAC): fails closed on any invalid frame. -/
def replayStrict (valid : WalFrame → Bool) (acc : ReplayAcc) : List WalFrame → Option ReplayAcc
  | [] => some acc
  | f :: rest =>
    if valid f then replayStrict valid (replayStep acc f) rest
    else none

theorem wal_strict_fails_on_corrupt (valid : WalFrame → Bool) (acc : ReplayAcc)
    (pre suf : List WalFrame) (bad : WalFrame) (hbad : valid bad = false) :
    replayStrict valid acc (pre ++ bad :: suf) = none := by
  induction pre generalizing acc with
  | nil => simp [replayStrict, hbad]
  | cons f rest ih =>
    simp only [List.cons_append, replayStrict]
    cases hv : valid f with
    | false => rfl
    | true => exact ih (replayStep acc f)

/-- Fail-closed WAL FSM step matching wal.aln (rejects nested BEGIN, mismatched tx_id, and orphan COMMIT). -/
def replayStepFailClosed (acc : ReplayAcc) (f : WalFrame) : Option ReplayAcc :=
  match f with
  | .beginTx tid =>
    if acc.inTxn then none
    else some { acc with inTxn := true, curTx := tid, staged := [] }
  | .opFrame tid op =>
    if acc.inTxn && acc.curTx == tid then
      some { acc with staged := acc.staged ++ [op] }
    else none
  | .commitTx tid =>
    if acc.inTxn && acc.curTx == tid then
      some { committed := applyOps acc.committed acc.staged, inTxn := false, curTx := 0, staged := [] }
    else none

theorem wal_fsm_rejects_nested_begin (acc : ReplayAcc) (tid : Nat) (hin : acc.inTxn = true) :
    replayStepFailClosed acc (.beginTx tid) = none := by
  simp [replayStepFailClosed, hin]

/-- Multi-transaction WAL Crash-Recovery Atomicity by induction over an arbitrary list of committed transactions followed by any torn uncommitted tail. -/
def encodeTxns : List (Nat × List TxnOp) → List WalFrame
  | [] => []
  | (tid, ops) :: rest => encodeTxn tid ops ++ encodeTxns rest

def applyTxns (base : Table) : List (Nat × List TxnOp) → Table
  | [] => base
  | (_, ops) :: rest => applyTxns (applyOps base ops) rest

theorem replay_encodeTxns_idle (base : Table) (txns : List (Nat × List TxnOp)) :
    replayFrames { committed := base, inTxn := false, curTx := 0, staged := [] }
                 (encodeTxns txns) =
    { committed := applyTxns base txns, inTxn := false, curTx := 0, staged := [] } := by
  induction txns generalizing base with
  | nil => rfl
  | cons tx rest ih =>
    rcases tx with ⟨tid, ops⟩
    simp only [encodeTxns, applyTxns]
    rw [replayFrames_append, replay_encodeTxn_idle]
    exact ih (applyOps base ops)

theorem wal_recovery_atomic (base : Table) (committed : List (Nat × List TxnOp))
    (tornTid : Nat) (tornOps : List TxnOp) :
    recover base (encodeTxns committed ++ ([.beginTx tornTid] ++ tornOps.map (.opFrame tornTid))) =
    applyTxns base committed := by
  unfold recover
  rw [replayFrames_append, replay_encodeTxns_idle]
  rw [replayFrames_append]
  simp only [replayFrames, replayStep, Bool.false_eq_true, ↓reduceIte]
  rw [replay_opFrames_accum]

/-- Non-vacuity witness: committed tx1 (pk=1 -> 100) + torn uncommitted tx2 (pk=1 -> 999) recovers 100. -/
theorem wal_nonvacuity_torn_tail :
    let r1 : Row := ⟨1, 10, 100⟩
    let r2 : Row := ⟨1, 20, 999⟩
    let wal := encodeTxn 1 [.put r1] ++ ([.beginTx 2] ++ [TxnOp.put r2].map (.opFrame 2))
    recover emptyTable wal 1 = some r1 := by
  dsimp only
  rw [wal_torn_tail_preserves_committed]
  simp [applyOps, applyOp, tblPut]

/-! ## 3. MVCC Snapshot Isolation & First-Committer-Wins SI -/

structure VersionedEntry where
  txId : Nat
  row : Option Row
  deriving DecidableEq, Repr

/-- History log of versioned writes for a key, newest first (`txId` strictly decreasing). -/
abbrev VersionChain := List VersionedEntry

def readAtVersion (snapTx : Nat) : VersionChain → Option Row
  | [] => none
  | e :: rest => if e.txId ≤ snapTx then e.row else readAtVersion snapTx rest

/-- MVCC Snapshot Immutability: appending any write with `newTx > snapTx` never alters reads at `snapTx`. -/
theorem mvcc_snapshot_immutable (snapTx newTx : Nat) (val : Option Row) (chain : VersionChain)
    (hgt : snapTx < newTx) :
    readAtVersion snapTx ({ txId := newTx, row := val } :: chain) =
    readAtVersion snapTx chain := by
  have hnotle : ¬ (newTx ≤ snapTx) := Nat.not_le_of_gt hgt
  simp [readAtVersion, hnotle]

/-- MVCC Monotonic Visibility: a snapshot at `snapTx >= writeTx` immediately sees a prepended write at `writeTx`. -/
theorem mvcc_read_monotonic (snapTx writeTx : Nat) (val : Option Row) (chain : VersionChain)
    (hle : writeTx ≤ snapTx) :
    readAtVersion snapTx ({ txId := writeTx, row := val } :: chain) = val := by
  simp [readAtVersion, hle]

/-- First-Committer-Wins SI write-write conflict predicate between two key write sets. -/
def setsOverlap (ws1 ws2 : List Nat) : Bool :=
  ws1.any (fun k => ws2.contains k)

def siCanCommit (baseTx : Nat) (hist : List (Nat × List Nat)) (stagedKeys : List Nat) : Bool :=
  !(hist.any (fun e => decide (baseTx < e.1) && setsOverlap stagedKeys e.2))

/-- FCW Conflict Soundness: if any later committed txn (`e.1 > baseTx`) wrote a key in `stagedKeys`, SI rejects commit. -/
theorem si_fcw_overlap_rejected (baseTx commitTx : Nat) (hist : List (Nat × List Nat))
    (stagedKeys otherKeys : List Nat) (k : Nat)
    (hmem : (commitTx, otherKeys) ∈ hist)
    (hgt : baseTx < commitTx)
    (hk1 : k ∈ stagedKeys)
    (hk2 : k ∈ otherKeys) :
    siCanCommit baseTx hist stagedKeys = false := by
  unfold siCanCommit
  have hov : setsOverlap stagedKeys otherKeys = true := by
    unfold setsOverlap
    rw [List.any_eq_true]
    exact ⟨k, hk1, List.contains_iff_mem.mpr hk2⟩
  have hany : hist.any (fun e => decide (baseTx < e.1) && setsOverlap stagedKeys e.2) = true := by
    rw [List.any_eq_true]
    exact ⟨(commitTx, otherKeys), hmem, by simp [hgt, hov]⟩
  simp [hany]

/-- Full SI commit guard checking active lease existence, schema version equality, and FCW key overlap. -/
def siCommitGuard (leaseActive : Bool) (schemaOk : Bool) (baseTx : Nat)
    (hist : List (Nat × List Nat)) (stagedKeys : List Nat) : Bool :=
  leaseActive && schemaOk && siCanCommit baseTx hist stagedKeys

theorem si_missing_lease_rejected (schemaOk : Bool) (baseTx : Nat)
    (hist : List (Nat × List Nat)) (stagedKeys : List Nat) :
    siCommitGuard false schemaOk baseTx hist stagedKeys = false := by
  rfl

theorem si_schema_mismatch_rejected (leaseActive : Bool) (baseTx : Nat)
    (hist : List (Nat × List Nat)) (stagedKeys : List Nat) :
    siCommitGuard leaseActive false baseTx hist stagedKeys = false := by
  cases leaseActive <;> rfl

/-- Disjoint row updates preserve both writes identically under SI merge. -/
theorem si_fcw_disjoint_preserves_both (tbl : Table) (r1 r2 : Row) (hne : r1.pk ≠ r2.pk) :
    tblPut (tblPut tbl r1) r2 r1.pk = some r1 ∧
    tblPut (tblPut tbl r1) r2 r2.pk = some r2 := by
  constructor
  · simp [tblPut, beq_iff_eq, hne]
  · simp [tblPut]

/-! ## 4. Relational Query Optimizer Rewrite Soundness -/

/-- Filter Fusion: cascading two pure total predicates equals a single fused conjunction filter. -/
theorem filter_fusion_sound (p1 p2 : Row → Bool) (rows : List Row) :
    (rows.filter p2).filter p1 = rows.filter (fun r => p2 r && p1 r) := by
  induction rows with
  | nil => rfl
  | cons r rest ih =>
    simp only [List.filter_cons]
    cases h2 : p2 r <;> cases h1 : p1 r <;> simp [h1, ih]

/-- Filter Commutation: two pure total predicates commute over any finite row list. -/
theorem filter_commute_sound (p1 p2 : Row → Bool) (rows : List Row) :
    (rows.filter p2).filter p1 = (rows.filter p1).filter p2 := by
  rw [filter_fusion_sound, filter_fusion_sound]
  congr 1
  funext r
  exact Bool.and_comm (p2 r) (p1 r)

/-- Index Seek Equivalence: given `IndexCoherent tbl idx`, probing `idx val pk` matches scanning `tbl pk` for `idxKey == val`. -/
theorem index_seek_sound (tbl : Table) (idx : SecIdx) (val pk : Nat)
    (hc : IndexCoherent tbl idx) :
    idx val pk = true ↔
    (match tbl pk with | some r => r.idxKey == val && r.pk == pk | none => false) = true := by
  rw [hc val pk]
  cases h : tbl pk with
  | none => simp
  | some r =>
    simp [beq_iff_eq]

/-! ## 5. TAO Social Graph Safety (Count Exactness, Inverse Symmetry & Follower Freshness) -/

/-- Abstract TAO association list storing distinct `(id2, time)` pairs (no duplicate `id2`). -/
def taoDelEdge (id2 : Nat) : List (Nat × Nat) → List (Nat × Nat)
  | [] => []
  | e :: rest => if e.1 == id2 then taoDelEdge id2 rest else e :: taoDelEdge id2 rest

def taoAddEdge (id2 time : Nat) (edges : List (Nat × Nat)) : List (Nat × Nat) :=
  (id2, time) :: taoDelEdge id2 edges

def taoHasId2 (id2 : Nat) (edges : List (Nat × Nat)) : Bool :=
  edges.any (fun e => e.1 == id2)

theorem taoDelEdge_not_mem (id2 : Nat) (edges : List (Nat × Nat)) :
    taoHasId2 id2 (taoDelEdge id2 edges) = false := by
  induction edges with
  | nil => rfl
  | cons e rest ih =>
    simp only [taoDelEdge, taoHasId2] at *
    cases h : (e.1 == id2) <;> simp [h, ih]

theorem taoDelEdge_len_absent (id2 : Nat) (edges : List (Nat × Nat))
    (habs : taoHasId2 id2 edges = false) :
    (taoDelEdge id2 edges).length = edges.length := by
  induction edges with
  | nil => rfl
  | cons e rest ih =>
    simp only [taoHasId2, List.any_cons, Bool.or_eq_false_iff] at habs
    simp only [taoDelEdge, habs.1, Bool.false_eq_true, ↓reduceIte, List.length_cons]
    exact congrArg Nat.succ (ih habs.2)

/-- TAO O(1) Count Exactness on Add: adding a brand-new `id2` increments count by exactly 1. -/
theorem tao_count_exact_add_new (id2 time : Nat) (edges : List (Nat × Nat))
    (habs : taoHasId2 id2 edges = false) :
    (taoAddEdge id2 time edges).length = edges.length + 1 := by
  unfold taoAddEdge
  simp [taoDelEdge_len_absent id2 edges habs]

/-- TAO uniqueness invariant: no duplicate `id2` entries in an association list. -/
def taoNoDup : List (Nat × Nat) → Prop
  | [] => True
  | e :: rest => taoHasId2 e.1 rest = false ∧ taoNoDup rest

/-- TAO O(1) Count Exactness on Delete: deleting a present `id2` from a unique list decrements count by 1. -/
theorem tao_count_exact_del (id2 : Nat) (edges : List (Nat × Nat))
    (hnd : taoNoDup edges) (hmem : taoHasId2 id2 edges = true) :
    (taoDelEdge id2 edges).length + 1 = edges.length := by
  induction edges with
  | nil => simp [taoHasId2] at hmem
  | cons e rest ih =>
    rcases hnd with ⟨hnot, hndRest⟩
    simp only [taoDelEdge, List.length_cons]
    cases h : (e.1 == id2) with
    | true =>
      have heq : e.1 = id2 := beq_iff_eq.mp h
      subst heq
      simp [taoDelEdge_len_absent e.1 rest hnot]
    | false =>
      simp only [taoHasId2, List.any_cons, h, Bool.false_or] at hmem
      simp only [Bool.false_eq_true, ↓reduceIte, List.length_cons]
      have hsub := ih hndRest hmem
      omega

/-- TAO O(1) Count Exactness on Overwrite: overwriting an existing `id2` preserves exact count. -/
theorem tao_count_exact_overwrite (id2 time : Nat) (edges : List (Nat × Nat))
    (hnd : taoNoDup edges) (hmem : taoHasId2 id2 edges = true) :
    (taoAddEdge id2 time edges).length = edges.length := by
  unfold taoAddEdge
  simp only [List.length_cons]
  exact tao_count_exact_del id2 edges hnd hmem

/-- Abstract same-shard TAO graph relation `(id1, atype, id2) -> Bool` with atomic inverse maintenance. -/
abbrev TaoGraph := Nat → Nat → Nat → Bool

def taoGraphAddSingle (g : TaoGraph) (a atype b : Nat) : TaoGraph :=
  fun x t y => if x == a && t == atype && y == b then true else g x t y

def taoGraphAddBidi (g : TaoGraph) (a atype inv b : Nat) : TaoGraph :=
  taoGraphAddSingle (taoGraphAddSingle g a atype b) b inv a

def TaoSymmetric (g : TaoGraph) (atype inv : Nat) : Prop :=
  ∀ x y, g x atype y = g y inv x

/-- Same-Shard Bidirectional Symmetry (distinct types): atomic `assoc_add` preserves `g x atype y = g y inv x`. -/
theorem tao_inverse_symmetric_same_shard (g : TaoGraph) (atype inv a b : Nat)
    (hneq : atype ≠ inv) (hsym : TaoSymmetric g atype inv) :
    TaoSymmetric (taoGraphAddBidi g a atype inv b) atype inv := by
  intro x y
  unfold taoGraphAddBidi taoGraphAddSingle
  have h1 : (inv == atype) = false := beq_false_of_ne hneq.symm
  have h2 : (atype == inv) = false := beq_false_of_ne hneq
  simp [h1, h2, hsym x y, Bool.and_comm]

/-- Same-Shard Self-Inverse Symmetry (e.g. FRIEND <-> FRIEND): atomic `assoc_add` preserves `g x t y = g y t x`. -/
theorem tao_inverse_symmetric_self (g : TaoGraph) (atype a b : Nat)
    (hsym : TaoSymmetric g atype atype) :
    TaoSymmetric (taoGraphAddBidi g a atype atype b) atype atype := by
  intro x y
  unfold taoGraphAddBidi taoGraphAddSingle
  simp only [beq_self_eq_true, Bool.and_true]
  cases hxa : (x == a) <;> cases hyb : (y == b) <;> cases hxb : (x == b) <;> cases hya : (y == a) <;> simp [hsym x y]

/-- Follower Cache Freshness: after leader write `v` + follower invalidation, read-through returns `v`. -/
def followerRead (leader : Nat → Option Nat) (cache : Nat → Option Nat) (k : Nat) : Option Nat :=
  match cache k with
  | some v => some v
  | none => leader k

def followerInvalidate (cache : Nat → Option Nat) (k : Nat) : Nat → Option Nat :=
  fun x => if x == k then none else cache x

def leaderWrite (leader : Nat → Option Nat) (k v : Nat) : Nat → Option Nat :=
  fun x => if x == k then some v else leader x

theorem tao_follower_invalidation_fresh (leader cache : Nat → Option Nat) (k v : Nat) :
    followerRead (leaderWrite leader k v) (followerInvalidate cache k) k = some v := by
  simp [followerRead, followerInvalidate, leaderWrite]

/-- Version-fenced follower cache state tracking cached `(ver, val)` and monotonic per-key `invVer`. -/
structure FencedFollowerCache where
  entries : Nat → Option (Nat × Nat)
  invVer : Nat → Nat

def fencedInvalidate (st : FencedFollowerCache) (k ver : Nat) : FencedFollowerCache :=
  { entries := fun x => if x == k then none else st.entries x
    invVer := fun x => if x == k then max (st.invVer k) ver else st.invVer x }

def fencedRefill (st : FencedFollowerCache) (k ver payload : Nat) : FencedFollowerCache :=
  if st.invVer k ≤ ver then
    { st with entries := fun x => if x == k then some (ver, payload) else st.entries x }
  else
    st

def fencedFlushAll (st : FencedFollowerCache) : FencedFollowerCache :=
  { entries := fun _ => none, invVer := st.invVer }

/-- Refill-Version Fencing Safety: any stale refill carrying `refillVer < invVer` is rejected and never poisons the cache. -/
theorem tao_refill_fence_prevents_stale_cache (st : FencedFollowerCache)
    (k invV refillV staleVal : Nat) (hlt : refillV < invV) :
    (fencedRefill (fencedInvalidate st k invV) k refillV staleVal).entries k = none := by
  unfold fencedRefill fencedInvalidate
  have hle : invV ≤ max (st.invVer k) invV := Nat.le_max_right (st.invVer k) invV
  have hnotle : ¬ (max (st.invVer k) invV ≤ refillV) := by omega
  simp [hnotle]

/-- Refill-Version Fencing Liveness: a fresh refill carrying `refillVer >= max(prevInv, invV)` populates the cache cleanly. -/
theorem tao_refill_fence_accepts_fresh (st : FencedFollowerCache)
    (k invV refillV freshVal : Nat) (hge : max (st.invVer k) invV ≤ refillV) :
    (fencedRefill (fencedInvalidate st k invV) k refillV freshVal).entries k =
    some (refillV, freshVal) := by
  unfold fencedRefill fencedInvalidate
  simp [hge]

/-- Flush-All Determinism: `TaoFFlushAll` clears every cached key to `none` while preserving monotonic `invVer` fences. -/
theorem tao_flush_all_clears_cache (st : FencedFollowerCache) (k : Nat) :
    (fencedFlushAll st).entries k = none := by
  rfl

/-- Post-Flush Refill Safety: a stale in-flight refill arriving after `TaoFFlushAll` is still rejected by preserved `invVer`. -/
theorem tao_post_flush_refill_fence_safe (st : FencedFollowerCache)
    (k invV refillV staleVal : Nat) (hlt : refillV < invV) :
    (fencedRefill (fencedFlushAll (fencedInvalidate st k invV)) k refillV staleVal).entries k = none := by
  unfold fencedRefill fencedFlushAll fencedInvalidate
  have hle : invV ≤ max (st.invVer k) invV := Nat.le_max_right (st.invVer k) invV
  have hnotle : ¬ (max (st.invVer k) invV ≤ refillV) := by omega
  simp [hnotle]

#print axioms empty_wellKeyed
#print axioms put_wellKeyed
#print axioms del_wellKeyed
#print axioms index_coherent_empty
#print axioms index_coherent_del
#print axioms index_coherent_put
#print axioms index_coherent_apply_ops
#print axioms replayFrames_append
#print axioms replay_opFrames_accum
#print axioms replay_encodeTxn_idle
#print axioms replay_encodeTxns_idle
#print axioms wal_fsm_rejects_nested_begin
#print axioms wal_recovery_atomic
#print axioms wal_uncommitted_tail_preserves_committed
#print axioms wal_torn_tail_preserves_committed
#print axioms wal_strict_fails_on_corrupt
#print axioms wal_nonvacuity_torn_tail
#print axioms mvcc_snapshot_immutable
#print axioms mvcc_read_monotonic
#print axioms si_fcw_overlap_rejected
#print axioms si_missing_lease_rejected
#print axioms si_schema_mismatch_rejected
#print axioms si_fcw_disjoint_preserves_both
#print axioms filter_fusion_sound
#print axioms filter_commute_sound
#print axioms index_seek_sound
#print axioms taoDelEdge_not_mem
#print axioms taoDelEdge_len_absent
#print axioms tao_count_exact_add_new
#print axioms tao_count_exact_del
#print axioms tao_count_exact_overwrite
#print axioms tao_inverse_symmetric_same_shard
#print axioms tao_inverse_symmetric_self
#print axioms tao_follower_invalidation_fresh
#print axioms tao_refill_fence_prevents_stale_cache
#print axioms tao_refill_fence_accepts_fresh
#print axioms tao_flush_all_clears_cache
#print axioms tao_post_flush_refill_fence_safe

end AlienDbSafety
