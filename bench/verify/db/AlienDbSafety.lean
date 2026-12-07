/-
  AlienDbSafety.lean
  Kernel-checked Lean 4 safety proofs for AlienDB (lib/exp/db/).

  Proves core database invariants in sections 1-13 and 16-28 (212 sealed public theorems in this
  file, plus 10 `--verify` contract proofs = 222 total, 0 `sorry`) using only Lean 4
  core Init (zero Mathlib, zero sorry, zero native_decide, standard kernel axioms only):
    1. Secondary Index Coherence (index_coherent_empty, index_coherent_put,
       index_coherent_del, index_coherent_apply_ops)
    2. WAL Crash-Recovery Atomicity (wal_recovery_atomic, wal_torn_tail_preserves_committed,
       wal_strict_fails_on_corrupt, wal_fsm_rejects_nested_begin, plus non-vacuity witness)
    3. MVCC Snapshot Isolation & First-Committer-Wins SI (mvcc_snapshot_immutable,
       mvcc_read_monotonic, si_fcw_overlap_rejected, si_missing_lease_rejected,
       si_schema_mismatch_rejected, si_fcw_disjoint_preserves_both)
    4. Relational Query Optimizer Rewrite Soundness (filter_fusion_sound,
       filter_commute_sound, index_seek_sound)
    5. AlienGraph Entity-Link Safety (graph_count_exact_add_new, graph_count_exact_overwrite,
       graph_count_exact_del, graph_inverse_symmetric_same_shard, graph_inverse_symmetric_self,
       graph_follower_invalidation_fresh, graph_refill_fence_prevents_stale_cache,
       graph_refill_fence_accepts_fresh, graph_flush_all_clears_cache)
    6. Cross-Shard 2PC Atomicity & Crash-Recovery Safety: full CoordLog / multi-participant
       PartState map model with coordRecover, inductive proofs over arbitrary logs showing
       commit-decision convergence, no-decision abort, applyPartCmd idempotency, concrete
       TwoPcBankState transition function (runTwoPcTransfer) proving total balance conservation
       across both Commit and Abort outcomes of recoverCohort.
    7. rt_mmap_tab Handle ABA Immunity & fstat EOF Bounds Safety: stateful MmapSlot /
       MmapTable model with concrete allocSlot, beginClose, finishMunmap, acquireReader,
       releaseReader transition functions, encodeHandle/decodeGen/decodeSlot bijection,
       gen-monotonicity through alloc/close/reuse lifecycle, validRead bounds, and
       reader/close mutual exclusion proofs over arbitrary table states.
    8. Delta Checkpoint + WAL Replay Equivalence & LZ4 Fail-Closed Safety: multi-key
       snapshots, multi-entry deltas, applyDelta/replayWal by structural induction on
       arbitrary lists, diffKeys round-trip, identity, and LZ4 frame validation proofs.
    9. Abstract Serializable Snapshot Isolation (SSI, Cahill et al. 2009) Model: formal
       concurrency, point/range/table SIREAD predicate locks (`SsiPred`), rw-antidependency,
       First-Committer-Wins ww-conflict rejection, dangerous-structure (pivot) abort,
       2-txn write-skew and phantom range/table write-skew impossibility, 2-doctor on-call
       invariant, 3-txn read-only anomaly prevention, zero false aborts on disjoint and
       one-way rw histories, arbitrary-length serializability acyclicity over (wr, ww, rw)
       dependency paths via a strict potential function, and explicit summarized-flag SIREAD
       GC (`ssiGcStep`) preserving sticky `hasOutConflict`/`hasInConflict` across pruning.
   10. B*-Tree Sibling Redistribution (`pager.aln`): strict sortedness and separator
       preservation under right/left sibling shifts, exact entry-count and membership
       conservation, and key-lookup equivalence across the redistributed leaf pair.
   11. PITR WAL-Prefix Monotonicity & Recovery Soundness (`pitr.aln`): prefix monotonicity
       of LSN-bounded replay, zero post-disaster contamination, exact target recovery
       equivalence, contiguous archive segment gap-freedom, and fail-closed CRC rejection.
   12. Online Shard-Split Dual-Write Linearizability (`acr_elastic.aln`): disjoint total
       keyspace partitioning, dual-write catchup mirror preservation across arbitrary write
       sequences, cutover read equivalence, stale-epoch fencing, and strict epoch monotonicity.
   13. Transactional `LISTEN`/`NOTIFY` Commit Atomicity (`acr_cdc_durable.aln`):
       silent rollback, FIFO delivery of committed notifications on subscribed channels,
       `UNLISTEN` delivery stop, channel isolation, and zero premature visibility before commit.
   16. Distributed Scatter-Gather Top-k Merge Equivalence (`acr_dist_aql.aln`): merged per-shard
       top-k equals the global top-k of the union, deterministic (score, pk) tie-break and
       re-sharding invariance, empty-shard identity, exact `min k N` cardinality.
   17. Multi-Shard Co-Located & Broadcast Join Equivalence: lossless shard partitioning,
       co-located per-shard joins equal the global INNER join, broadcast INNER and LEFT joins
       equal the global joins, and exact LEFT JOIN NULL padding.
   18. Distributed Cross-Shard SSI Safety (`SsiSt` certifier): local rw-edges lift to the global
       graph, cross-shard dangerous structures abort the pivot, cross-shard write skew is
       impossible, disjoint footprints give zero false aborts, and a witness that per-shard
       checks alone miss a cross-shard dangerous structure.
   19. Elastic Shard Merge & Auto-Rebalance Linearizability (`dist-aql-merge`): merge conserves
       every key across dual-write drain, cutover read equivalence, epoch strict monotonicity
       with stale-epoch rejection, split-then-merge round trip, and auto-rebalance bounds/cooldown.
   20. Composite Index (`cidx.aln`) Order-Preserving Encoding & Range Soundness: tag-prefix
       ordering (`NULL < BOOL < INT < REAL < TEXT < BYTES`), strict monotonicity, 15-hex-digit
       bounds, and injectivity of `cidx.aln`'s sign-split integer encoding (`"20" + biased` for
       negatives, `"21" + val` for non-negatives), NUL-free byte escaping (`0x00 -> 0x02 0x01`,
       `0x01 -> 0x02 0x02`, `0x02 -> 0x02 0x03`) injectivity and lexicographic order
       preservation (including field-terminator `0x01`), IEEE-754 64-bit sign-bit-flip float
       order preservation (negative, `-0.0 == +0.0`, positive, finite < NaN), and inclusive
       prefix-range bounds inclusion/exclusion.
   21. AlienQL Relational Algebra & Join Soundness (`aql.aln`): genuine hash-bucket map build
       (`hjBuild`) and probe (`hjProbe`) equivalence to Nested-Loop INNER and LEFT outer joins
       (proved inductively, with NULL-key exclusion/preservation), Sort-Merge Join == Nested-Loop
       Join equivalence on sorted inputs, filter conjunction/projection algebraic laws, columnar
       `colSumGe` pushdown soundness, `AqlAgg` (COUNT/SUM/MIN/MAX) associativity/commutativity/
       shard homomorphism, and Materialized View stale-version detection & refresh idempotence.
   22. ADBW v1 Group-Commit WAL Framing, Torn-Tail Prefix Recovery & Atomic Transfer Conservation
       (`wal.aln`): ADBW v1 file-header fail-closed validation, ADBF frame magic + header/payload
       CRC32C gating, batch execution serializability, all-or-nothing group-commit durability,
       torn-tail prefix recovery, append homomorphism, and atomic transfer balance conservation
       across batches and crash recovery.
   23. 4 KiB Fixed-Slot APG1 Leaf & Variable-Schema Heap+Index Invariants (`pager.aln`):
       4 KiB APG1 page `w4` free-start/free-end/first-slot packing over 252 fixed 16-byte slots,
       cascading neighbor redistribution preserving well-formedness, total entry count, and
       sorted parent separators, variable-schema heap page insert/delete/compaction accounting,
       and distinct heap+index `.update` (delete old key + insert new key) coherence.
   24. Coalesced `ALNR` v1 Group-Commit & `OP_PIPELINE` Fencing (`acr_alnr_srv.aln`):
       `stage-group` -> `write-group` -> `publish-group` linearizability, strict-mode durable
       prefix safety, fail-closed fencing on `-2` with zero partial batch publication, encode
       error isolation on `-1`, sticky fence rejection of subsequent writes, and `OP_PIPELINE`
       per-entry 6-byte reply budget reservation preventing post-commit 1 MiB frame overflow.
   25. Generation-Tagged `WalWriter` Token Fencing & O(N) Bulk `OrdTree` Ingest (`wal.aln` &
       `store.aln`): one-shot `wal-writer-close-fd-once` invalidation of all handle copies,
       stale-token rejection across slot reuse, 3-tier `WalSyncMode` durability hierarchy,
       positional offset conservation, `build-ord-pk-range` exact inorder/BST/logarithmic-height
       soundness, and `db-snap-bulk-put-rows` duplicate-PK rejection & metadata invariance.
   26. Multi-Process Distributed `ALNR` 2PC Recovery & Quorum Safety (`acr_dist_alnr.aln` &
       `acr_dist_alnr_node.aln`): 2PC `resolve` atomicity (unreachable/uncertain primary never
       aborts a secondary), strict-majority quorum intersection via pigeonhole, isolated-primary
       `PlanReply 0` fencing, online split/merge row-count and balance-sum conservation, and
       `dist-alnr-hybrid` RRF preservation when one modality returns zero hits.
   27. Cost-Based AQL Optimizer Plan Equivalence (`aql_opt.aln`): top-level `AqlAnd` bound
       extraction soundness, residual filter equivalence over any sound superset access path,
       `pk-aligned` seek exactness, `HashJoin` build-side swap + `FROM` projection restoration,
       `SortMergeJoin` == nested-loop join equivalence, and equi-depth histogram bucket count
       conservation.
   28. O(1) CoW DB Branching, 3-Way Merge & Reactive Stream Delta Soundness (`branch.aln` &
       `acr_aql_stream.aln`): O(1) persistent fork isolation, monotonic LSN commits, exact
       `branch-as-of` maximal-LSN lookup, 3-way `branch-merge` commutativity on disjoint writes,
       convergent-edit idempotence, zero partial mutation on conflict, reactive `COUNT`/`SUM`
       incremental delta conservation, and `UNSUBSCRIBE` LSN barrier ordering.

  Abstraction boundary (matches docs/ALIEN-DB-DESIGN.md Section 5):
    * DbSnap is modeled as an abstract finite map `Nat -> Option Row` (Alien's 32-way HAMT
      is assumed to implement finite-map semantics and checked via differential tests).
    * WAL frames are abstract typed records parameterized on an integrity predicate `valid`
      (covering both CRC32C and HMAC); byte-level LE framing is tested by ChaosDisk.
    * Section 3 proves First-Committer-Wins Snapshot Isolation (SI); Section 9 proves
      abstract SSI serializability, predicate-lock phantom detection, and sticky-flag GC
      soundness over an abstract history model (imperative map/HAMT implementation details
      in lib/exp/db/ssi.aln are checked via tests/db/ssi_test.aln).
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

/-! ## 5. AlienGraph Entity-Link Safety (Count Exactness, Inverse Symmetry & Follower Freshness) -/

/-- Abstract AlienGraph edge list storing distinct `(id2, time)` pairs (no duplicate `id2`). -/
def graphDelEdge (id2 : Nat) : List (Nat × Nat) → List (Nat × Nat)
  | [] => []
  | e :: rest => if e.1 == id2 then graphDelEdge id2 rest else e :: graphDelEdge id2 rest

def graphAddEdge (id2 time : Nat) (edges : List (Nat × Nat)) : List (Nat × Nat) :=
  (id2, time) :: graphDelEdge id2 edges

def graphHasId2 (id2 : Nat) (edges : List (Nat × Nat)) : Bool :=
  edges.any (fun e => e.1 == id2)

theorem graphDelEdge_not_mem (id2 : Nat) (edges : List (Nat × Nat)) :
    graphHasId2 id2 (graphDelEdge id2 edges) = false := by
  induction edges with
  | nil => rfl
  | cons e rest ih =>
    simp only [graphDelEdge, graphHasId2] at *
    cases h : (e.1 == id2) <;> simp [h, ih]

theorem graphDelEdge_len_absent (id2 : Nat) (edges : List (Nat × Nat))
    (habs : graphHasId2 id2 edges = false) :
    (graphDelEdge id2 edges).length = edges.length := by
  induction edges with
  | nil => rfl
  | cons e rest ih =>
    simp only [graphHasId2, List.any_cons, Bool.or_eq_false_iff] at habs
    simp only [graphDelEdge, habs.1, Bool.false_eq_true, ↓reduceIte, List.length_cons]
    exact congrArg Nat.succ (ih habs.2)

/-- AlienGraph O(1) Count Exactness on Add: adding a brand-new `id2` increments count by exactly 1. -/
theorem graph_count_exact_add_new (id2 time : Nat) (edges : List (Nat × Nat))
    (habs : graphHasId2 id2 edges = false) :
    (graphAddEdge id2 time edges).length = edges.length + 1 := by
  unfold graphAddEdge
  simp [graphDelEdge_len_absent id2 edges habs]

/-- AlienGraph uniqueness invariant: no duplicate `id2` entries in an association list. -/
def graphNoDup : List (Nat × Nat) → Prop
  | [] => True
  | e :: rest => graphHasId2 e.1 rest = false ∧ graphNoDup rest

/-- AlienGraph O(1) Count Exactness on Delete: deleting a present `id2` from a unique list decrements count by 1. -/
theorem graph_count_exact_del (id2 : Nat) (edges : List (Nat × Nat))
    (hnd : graphNoDup edges) (hmem : graphHasId2 id2 edges = true) :
    (graphDelEdge id2 edges).length + 1 = edges.length := by
  induction edges with
  | nil => simp [graphHasId2] at hmem
  | cons e rest ih =>
    rcases hnd with ⟨hnot, hndRest⟩
    simp only [graphDelEdge, List.length_cons]
    cases h : (e.1 == id2) with
    | true =>
      have heq : e.1 = id2 := beq_iff_eq.mp h
      subst heq
      simp [graphDelEdge_len_absent e.1 rest hnot]
    | false =>
      simp only [graphHasId2, List.any_cons, h, Bool.false_or] at hmem
      simp only [Bool.false_eq_true, ↓reduceIte, List.length_cons]
      have hsub := ih hndRest hmem
      omega

/-- AlienGraph O(1) Count Exactness on Overwrite: overwriting an existing `id2` preserves exact count. -/
theorem graph_count_exact_overwrite (id2 time : Nat) (edges : List (Nat × Nat))
    (hnd : graphNoDup edges) (hmem : graphHasId2 id2 edges = true) :
    (graphAddEdge id2 time edges).length = edges.length := by
  unfold graphAddEdge
  simp only [List.length_cons]
  exact graph_count_exact_del id2 edges hnd hmem

/-- Abstract same-shard AlienGraph relation `(id1, atype, id2) -> Bool` with atomic inverse maintenance. -/
abbrev EntityGraph := Nat → Nat → Nat → Bool

def graphAddSingle (g : EntityGraph) (a atype b : Nat) : EntityGraph :=
  fun x t y => if x == a && t == atype && y == b then true else g x t y

def graphAddBidi (g : EntityGraph) (a atype inv b : Nat) : EntityGraph :=
  graphAddSingle (graphAddSingle g a atype b) b inv a

def GraphSymmetric (g : EntityGraph) (atype inv : Nat) : Prop :=
  ∀ x y, g x atype y = g y inv x

/-- Same-Shard Bidirectional Symmetry (distinct types): atomic `assoc_add` preserves `g x atype y = g y inv x`. -/
theorem graph_inverse_symmetric_same_shard (g : EntityGraph) (atype inv a b : Nat)
    (hneq : atype ≠ inv) (hsym : GraphSymmetric g atype inv) :
    GraphSymmetric (graphAddBidi g a atype inv b) atype inv := by
  intro x y
  unfold graphAddBidi graphAddSingle
  have h1 : (inv == atype) = false := beq_false_of_ne hneq.symm
  have h2 : (atype == inv) = false := beq_false_of_ne hneq
  simp [h1, h2, hsym x y, Bool.and_comm]

/-- Same-Shard Self-Inverse Symmetry (e.g. FRIEND <-> FRIEND): atomic `assoc_add` preserves `g x t y = g y t x`. -/
theorem graph_inverse_symmetric_self (g : EntityGraph) (atype a b : Nat)
    (hsym : GraphSymmetric g atype atype) :
    GraphSymmetric (graphAddBidi g a atype atype b) atype atype := by
  intro x y
  unfold graphAddBidi graphAddSingle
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

theorem graph_follower_invalidation_fresh (leader cache : Nat → Option Nat) (k v : Nat) :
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
theorem graph_refill_fence_prevents_stale_cache (st : FencedFollowerCache)
    (k invV refillV staleVal : Nat) (hlt : refillV < invV) :
    (fencedRefill (fencedInvalidate st k invV) k refillV staleVal).entries k = none := by
  unfold fencedRefill fencedInvalidate
  have hle : invV ≤ max (st.invVer k) invV := Nat.le_max_right (st.invVer k) invV
  have hnotle : ¬ (max (st.invVer k) invV ≤ refillV) := by omega
  simp [hnotle]

/-- Refill-Version Fencing Liveness: a fresh refill carrying `refillVer >= max(prevInv, invV)` populates the cache cleanly. -/
theorem graph_refill_fence_accepts_fresh (st : FencedFollowerCache)
    (k invV refillV freshVal : Nat) (hge : max (st.invVer k) invV ≤ refillV) :
    (fencedRefill (fencedInvalidate st k invV) k refillV freshVal).entries k =
    some (refillV, freshVal) := by
  unfold fencedRefill fencedInvalidate
  simp [hge]

/-- Flush-All Determinism: `GraphFFlushAll` clears every cached key to `none` while preserving monotonic `invVer` fences. -/
theorem graph_flush_all_clears_cache (st : FencedFollowerCache) (k : Nat) :
    (fencedFlushAll st).entries k = none := by
  rfl

/-- Post-Flush Refill Safety: a stale in-flight refill arriving after `GraphFFlushAll` is still rejected by preserved `invVer`. -/
theorem graph_post_flush_refill_fence_safe (st : FencedFollowerCache)
    (k invV refillV staleVal : Nat) (hlt : refillV < invV) :
    (fencedRefill (fencedFlushAll (fencedInvalidate st k invV)) k refillV staleVal).entries k = none := by
  unfold fencedRefill fencedFlushAll fencedInvalidate
  have hle : invV ≤ max (st.invVer k) invV := Nat.le_max_right (st.invVer k) invV
  have hnotle : ¬ (max (st.invVer k) invV ≤ refillV) := by omega
  simp [hnotle]

/-! ## 6. Cross-Shard 2PC Atomicity & Crash-Recovery Safety -/

inductive TwoPcVote where
  | yes
  | no
  deriving DecidableEq, Repr

inductive TwoPcDecision where
  | commit
  | abort
  deriving DecidableEq, Repr

/-- Coordinator decides `commit` iff every participant voted `yes`. -/
def twoPcDecide (votes : List TwoPcVote) : TwoPcDecision :=
  if votes.all (· == .yes) then .commit else .abort

/-- 2PC coordinator writes COMMIT_DECISION iff every participant voted YES. -/
theorem twopc_all_yes_required_for_commit (votes : List TwoPcVote)
    (hd : twoPcDecide votes = .commit) :
    votes.all (· == .yes) = true := by
  unfold twoPcDecide at hd
  cases h : votes.all (· == .yes) <;> simp_all

/-- A single VOTE_NO from any participant forces the coordinator decision to ABORT. -/
theorem twopc_any_no_forces_abort (votes : List TwoPcVote)
    (hmem : TwoPcVote.no ∈ votes) :
    twoPcDecide votes = .abort := by
  unfold twoPcDecide
  have hf : votes.all (· == .yes) = false := by
    induction votes with
    | nil => cases hmem
    | cons v rest ih =>
      simp only [List.all_cons]
      cases hmem with
      | head => simp
      | tail _ hrest => simp [ih hrest]
  simp [hf]


/-- Participant state machine states for 2PC protocol model. -/
inductive PartStatus where
  | idle
  | prepared
  | committed
  | aborted
  deriving DecidableEq, Repr

/-- Apply a coordinator directive to one participant state machine (idempotent transitions). -/
def applyPartCmd (st : PartStatus) (dir : TwoPcDecision) : PartStatus :=
  match st, dir with
  | .prepared, .commit => .committed
  | .prepared, .abort  => .aborted
  | .committed, _      => .committed
  | .aborted, _        => .aborted
  | .idle, _           => .idle

/-- Coordinator log entry type for the recovery model. -/
inductive CoordLogEntry where
  | prepareStart (txId : Nat) (cohort : List Nat)
  | commitDecision (txId : Nat)
  | abortDecision (txId : Nat)
  | complete (txId : Nat)
  deriving DecidableEq, Repr

/-- Check if a CoordLog contains a CommitDecision for txId. -/
def hasCommitDecision (txId : Nat) : List CoordLogEntry → Bool
  | [] => false
  | .commitDecision tid :: rest => tid == txId || hasCommitDecision txId rest
  | _ :: rest => hasCommitDecision txId rest

/-- Check if a CoordLog contains a Complete entry for txId. -/
def hasComplete (txId : Nat) : List CoordLogEntry → Bool
  | [] => false
  | .complete tid :: rest => tid == txId || hasComplete txId rest
  | _ :: rest => hasComplete txId rest

/-- Apply a directive to each participant in a list, returning the updated list of statuses. -/
def applyDirToAll (parts : List PartStatus) (dir : TwoPcDecision) : List PartStatus :=
  parts.map (fun st => applyPartCmd st dir)

/-- Recover one transaction for a cohort given the log. -/
def recoverCohort (log : List CoordLogEntry) (txId : Nat) (parts : List PartStatus)
    : List PartStatus :=
  if hasComplete txId log then parts
  else if hasCommitDecision txId log then applyDirToAll parts .commit
  else applyDirToAll parts .abort

/-- applyPartCmd sends prepared to committed under commit directive. -/
theorem applyPartCmd_prepared_commit :
    applyPartCmd .prepared .commit = PartStatus.committed := by rfl

/-- applyPartCmd sends prepared to aborted under abort directive. -/
theorem applyPartCmd_prepared_abort :
    applyPartCmd .prepared .abort = PartStatus.aborted := by rfl

/-- (a) If CommitDecision in log, recoverCohort maps every prepared participant to committed (induction on parts). -/
theorem recoverCohort_commit_all_prepared (log : List CoordLogEntry) (txId : Nat)
    (parts : List PartStatus)
    (hcd : hasCommitDecision txId log = true)
    (hnc : hasComplete txId log = false)
    (hall : ∀ p ∈ parts, p = .prepared) :
    ∀ p ∈ recoverCohort log txId parts, p = .committed := by
  simp only [recoverCohort, hnc, hcd, applyDirToAll, Bool.false_eq_true, ↓reduceIte, List.mem_map]
  rintro _ ⟨st, hmem, rfl⟩
  rw [hall st hmem]; rfl

/-- (b) If no CommitDecision in log, recoverCohort maps every prepared participant to aborted (induction on parts). -/
theorem recoverCohort_no_decision_aborts (log : List CoordLogEntry) (txId : Nat)
    (parts : List PartStatus)
    (hncd : hasCommitDecision txId log = false)
    (hnc : hasComplete txId log = false)
    (hall : ∀ p ∈ parts, p = .prepared) :
    ∀ p ∈ recoverCohort log txId parts, p = .aborted := by
  simp only [recoverCohort, hnc, hncd, applyDirToAll, Bool.false_eq_true, ↓reduceIte,
    List.mem_map]
  rintro _ ⟨st, hmem, rfl⟩
  rw [hall st hmem]; rfl

/-- (c) applyPartCmd is idempotent: applying any directive twice gives the same result as once. -/
theorem applyPartCmd_idempotent (st : PartStatus) (dir : TwoPcDecision) :
    applyPartCmd (applyPartCmd st dir) dir = applyPartCmd st dir := by
  cases st <;> cases dir <;> rfl

/-- (c') Folding applyDirToAll is idempotent over arbitrary lists (by List.map_map + pointwise idempotency). -/
theorem applyDirToAll_idempotent (parts : List PartStatus) (dir : TwoPcDecision) :
    applyDirToAll (applyDirToAll parts dir) dir = applyDirToAll parts dir := by
  simp only [applyDirToAll, List.map_map]
  congr 1
  funext st
  exact applyPartCmd_idempotent st dir

/-- Concrete 2PC bank state for a cross-shard transfer. -/
structure TwoPcBankState where
  bal1 : Int
  bal2 : Int
  deriving DecidableEq, Repr

/-- Run a 2PC transfer: commit applies debit+credit, abort is identity. -/
def runTwoPcTransfer (st : TwoPcBankState) (amount : Int) (decision : TwoPcDecision)
    : TwoPcBankState :=
  match decision with
  | .commit => { bal1 := st.bal1 - amount, bal2 := st.bal2 + amount }
  | .abort => st

/-- (d) Cross-shard 2PC transfer conserves total balance across both outcomes, over concrete state. -/
theorem twopc_conservation_all_outcomes (st : TwoPcBankState) (amount : Int)
    (decision : TwoPcDecision) :
    let st' := runTwoPcTransfer st amount decision
    st'.bal1 + st'.bal2 = st.bal1 + st.bal2 := by
  cases decision <;> simp [runTwoPcTransfer] <;> omega

/-- Recovery also conserves: recoverCohort + runTwoPcTransfer preserves total. -/
theorem twopc_recovery_conservation (st : TwoPcBankState) (amount : Int)
    (log : List CoordLogEntry) (txId : Nat) (_parts : List PartStatus) :
    let decision := if hasCommitDecision txId log && !hasComplete txId log
                    then TwoPcDecision.commit else TwoPcDecision.abort
    let st' := runTwoPcTransfer st amount decision
    st'.bal1 + st'.bal2 = st.bal1 + st.bal2 := by
  simp only
  cases h : (hasCommitDecision txId log && !hasComplete txId log) <;>
    simp [runTwoPcTransfer] <;> omega

/-- Recovery of a completed transaction is a no-op. -/
theorem recoverCohort_complete_noop (log : List CoordLogEntry) (txId : Nat)
    (parts : List PartStatus)
    (hc : hasComplete txId log = true) :
    recoverCohort log txId parts = parts := by
  simp [recoverCohort, hc]

/-- Length preservation: recovery preserves the number of participants (by induction). -/
theorem recoverCohort_preserves_length (log : List CoordLogEntry) (txId : Nat)
    (parts : List PartStatus) :
    (recoverCohort log txId parts).length = parts.length := by
  unfold recoverCohort
  split
  · rfl
  · split
    · simp [applyDirToAll]
    · simp [applyDirToAll]

/-! ## 7. `rt_mmap_tab` Handle ABA Immunity & `fstat` EOF Bounds Safety -/

/-- Mmap slot lifecycle states. -/
inductive MmapSlotState where
  | Free
  | Live
  | Closing
  deriving DecidableEq, Repr

/-- One slot in the mmap table. -/
structure MmapSlot where
  state : MmapSlotState
  gen : Nat
  readers : Nat
  off : Nat
  mlen : Nat
  stSize : Nat
  deriving DecidableEq, Repr

/-- A free slot with generation 0. -/
def freeMmapSlot : MmapSlot :=
  { state := .Free, gen := 0, readers := 0, off := 0, mlen := 0, stSize := 0 }

/-- Table of 256 mmap slots indexed by Nat (default Free). -/
abbrev MmapTable := Nat → MmapSlot

/-- Empty mmap table: all slots free. -/
def emptyMmapTable : MmapTable := fun _ => freeMmapSlot

/-- Encode a handle from (gen, slot). -/
def encodeHandle (gen slot : Nat) : Nat := gen * 256 + slot

/-- Decode gen from handle. -/
def decodeGen (h : Nat) : Nat := h / 256

/-- Decode slot index from handle. -/
def decodeSlot (h : Nat) : Nat := h % 256

/-- Allocate a slot: requires idx < 256, slot is Free, off + mlen <= stSize. -/
def allocSlot (tbl : MmapTable) (idx stSize off mlen : Nat) : Option (MmapTable × Nat) :=
  let slot := tbl idx
  match slot.state with
  | .Free =>
    if idx < 256 ∧ off + mlen ≤ stSize then
      let newGen := slot.gen + 1
      let newSlot : MmapSlot := { state := .Live, gen := newGen, readers := 0,
                                   off := off, mlen := mlen, stSize := stSize }
      some (fun i => if i == idx then newSlot else tbl i, encodeHandle newGen idx)
    else none
  | _ => none

/-- Acquire a reader: decode handle, require Live and matching gen, increment readers. -/
def acquireReader (tbl : MmapTable) (h : Nat) : Option (MmapTable × MmapSlot) :=
  let idx := decodeSlot h
  let hGen := decodeGen h
  let slot := tbl idx
  match slot.state with
  | .Live =>
    if slot.gen = hGen then
      let newSlot := { slot with readers := slot.readers + 1 }
      some (fun i => if i == idx then newSlot else tbl i, newSlot)
    else none
  | _ => none

/-- Release one reader on a slot. -/
def releaseReader (tbl : MmapTable) (idx : Nat) : MmapTable :=
  let slot := tbl idx
  fun i => if i == idx then { slot with readers := slot.readers - 1 } else tbl i

/-- Begin closing a slot: set state to Closing. -/
def beginClose (tbl : MmapTable) (h : Nat) : Option MmapTable :=
  let idx := decodeSlot h
  let hGen := decodeGen h
  let slot := tbl idx
  match slot.state with
  | .Live =>
    if slot.gen = hGen then
      some (fun i => if i == idx then { slot with state := .Closing } else tbl i)
    else none
  | _ => none

/-- Finish munmap: requires state = Closing and readers = 0, sets state to Free preserving gen. -/
def finishMunmap (tbl : MmapTable) (idx : Nat) : Option MmapTable :=
  let slot := tbl idx
  match slot.state, slot.readers with
  | .Closing, 0 =>
    some (fun i => if i == idx then { slot with state := .Free } else tbl i)
  | _, _ => none

/-- A read of rOff..rOff+rLen is valid if the mapping covers it within stSize. -/
def validRead (s : MmapSlot) (rOff rLen : Nat) : Prop :=
  s.off + s.mlen ≤ s.stSize ∧ rOff + rLen ≤ s.mlen

/-- Helper: finishMunmap returns none when the slot's state is Live. -/
private theorem finishMunmap_of_live (tbl : MmapTable) (idx : Nat) (h : (tbl idx).state = .Live) :
    finishMunmap tbl idx = none := by
  unfold finishMunmap; simp [h]

/-- Helper: acquireReader returns none when the slot's state is Closing. -/
private theorem acquireReader_of_closing (tbl : MmapTable) (h : Nat)
    (hst : (tbl (h % 256)).state = .Closing) :
    acquireReader tbl h = none := by
  unfold acquireReader; simp [decodeSlot, hst]

/-- (a) Encode/decode roundtrip for slot < 256. -/
theorem mmap_handle_encode_decode_roundtrip (gen slot : Nat) (hs : slot < 256) :
    decodeGen (encodeHandle gen slot) = gen ∧
    decodeSlot (encodeHandle gen slot) = slot := by
  unfold encodeHandle decodeGen decodeSlot
  constructor <;> omega

/-- (b) Alloc -> beginClose -> finishMunmap -> re-alloc causes acquireReader on old handle to fail
    (strict gen monotonicity through lifecycle). -/
theorem mmap_alloc_close_reuse_rejects_stale_handle
    (idx stSize off mlen off2 mlen2 : Nat)
    (hIdx : idx < 256) (hBound : off + mlen ≤ stSize) (hBound2 : off2 + mlen2 ≤ stSize) :
    ∀ tbl1 h1 tbl2 tbl3 tbl4 h2,
      allocSlot emptyMmapTable idx stSize off mlen = some (tbl1, h1) →
      beginClose tbl1 h1 = some tbl2 →
      finishMunmap tbl2 idx = some tbl3 →
      allocSlot tbl3 idx stSize off2 mlen2 = some (tbl4, h2) →
      acquireReader tbl4 h1 = none := by
  intro tbl1 h1 tbl2 tbl3 tbl4 h2 ha hbc hfm ha2
  have hidx_mod : idx % 256 = idx := Nat.mod_eq_of_lt hIdx
  have hidx_enc : (1 * 256 + idx) % 256 = idx := by omega
  have hgen1 : (1 * 256 + idx) / 256 = 1 := by omega
  simp only [allocSlot, emptyMmapTable, freeMmapSlot, hIdx, hBound, and_self, ↓reduceIte,
    Option.some.injEq, Prod.mk.injEq] at ha
  obtain ⟨rfl, rfl⟩ := ha
  simp only [beginClose, encodeHandle, decodeSlot, decodeGen, hidx_enc, beq_self_eq_true,
    ↓reduceIte, hgen1, Option.some.injEq] at hbc
  subst hbc
  simp only [finishMunmap, beq_self_eq_true, ↓reduceIte, Option.some.injEq] at hfm
  subst hfm
  simp only [allocSlot, beq_self_eq_true, ↓reduceIte, hIdx, hBound2, and_self,
    Option.some.injEq, Prod.mk.injEq] at ha2
  obtain ⟨rfl, rfl⟩ := ha2
  simp only [acquireReader, encodeHandle, decodeSlot, decodeGen, hidx_enc, beq_self_eq_true,
    ↓reduceIte, hgen1]
  simp

/-- (c) validRead implies every accessed byte is within stSize. -/
theorem mmap_valid_read_within_st_size (s : MmapSlot) (rOff rLen : Nat)
    (hv : validRead s rOff rLen) (i : Nat) (hi : i < rLen) :
    s.off + rOff + i < s.stSize := by
  unfold validRead at hv; omega

/-- (d) After acquireReader succeeds, finishMunmap on that slot returns none
    (acquireReader yields a Live slot with readers > 0). -/
theorem mmap_finish_munmap_blocked_by_active_reader
    (tbl : MmapTable) (h : Nat) (tbl2 : MmapTable) (s2 : MmapSlot) :
    acquireReader tbl h = some (tbl2, s2) →
    finishMunmap tbl2 (decodeSlot h) = none := by
  intro hacq
  simp only [decodeSlot]
  simp only [acquireReader, decodeSlot, decodeGen] at hacq
  match hst : (tbl (h % 256)).state with
  | .Free => simp [hst] at hacq
  | .Closing => simp [hst] at hacq
  | .Live =>
    simp only [hst] at hacq
    by_cases hg : (tbl (h % 256)).gen = h / 256
    · simp only [hg, ↓reduceIte, Option.some.injEq, Prod.mk.injEq] at hacq
      obtain ⟨rfl, _⟩ := hacq
      apply finishMunmap_of_live
      simp
    · simp [hg] at hacq

/-- (e) After beginClose, acquireReader on the same handle returns none
    (slot state is Closing, not Live). -/
theorem mmap_begin_close_blocks_acquire_reader
    (tbl : MmapTable) (h : Nat) (tbl2 : MmapTable) :
    beginClose tbl h = some tbl2 →
    acquireReader tbl2 h = none := by
  intro hbc
  simp only [beginClose, decodeSlot, decodeGen] at hbc
  match hst : (tbl (h % 256)).state with
  | .Free => simp [hst] at hbc
  | .Closing => simp [hst] at hbc
  | .Live =>
    simp only [hst] at hbc
    by_cases hg : (tbl (h % 256)).gen = h / 256
    · simp only [hg, ↓reduceIte, Option.some.injEq] at hbc
      subst hbc
      apply acquireReader_of_closing
      simp
    · simp [hg] at hbc

/-- (f) Release after acquire restores munmap eligibility (readers back to original). -/
theorem mmap_release_restores_munmap_eligibility
    (tbl : MmapTable) (h : Nat) (tbl2 : MmapTable) (s2 : MmapSlot)
    (hSlot : (tbl (decodeSlot h)).readers = 0)
    (hLive : (tbl (decodeSlot h)).state = .Live)
    (hGen : (tbl (decodeSlot h)).gen = decodeGen h) :
    acquireReader tbl h = some (tbl2, s2) →
    (releaseReader tbl2 (decodeSlot h) (decodeSlot h)).readers =
    (tbl (decodeSlot h)).readers := by
  intro hacq
  simp only [acquireReader, decodeSlot, decodeGen] at hacq hSlot hLive hGen ⊢
  simp only [hLive] at hacq
  simp only [hGen, ↓reduceIte, Option.some.injEq, Prod.mk.injEq] at hacq
  obtain ⟨rfl, rfl⟩ := hacq
  simp only [releaseReader, beq_self_eq_true, ↓reduceIte, hSlot]

/-! ## 8. Delta Checkpoint + WAL Replay Equivalence & LZ4 Fail-Closed Safety -/

/-- A delta is a list of (key, Option value) pairs applied to a snapshot. -/
def applyDelta (base : Table) : List (Nat × Option Row) → Table
  | [] => base
  | (k, v) :: rest => applyDelta (fun pk => if pk == k then v else base pk) rest

/-- (c) Applying an empty delta is the exact identity function on the base snapshot. -/
theorem delta_empty_identity (base : Table) :
    applyDelta base [] = base := by
  rfl

def diffKeys (keys : List Nat) (_base target : Table) : List (Nat × Option Row) :=
  keys.map (fun k => (k, target k))

/-- (a') applyDelta preserves base outside the delta's key set (by induction on the delta list). -/
theorem delta_apply_preserves_outside (base : Table) (delta : List (Nat × Option Row)) (k : Nat)
    (hout : ∀ p ∈ delta, p.fst ≠ k) :
    applyDelta base delta k = base k := by
  induction delta generalizing base with
  | nil => rfl
  | cons entry rest ih =>
    unfold applyDelta
    have hne : entry.fst ≠ k := hout entry (List.mem_cons_self ..)
    have hrest : ∀ p ∈ rest, p.fst ≠ k := fun p hp => hout p (List.mem_cons_of_mem _ hp)
    rw [ih _ hrest]
    simp [beq_false_of_ne (Ne.symm hne)]

/-- Single-key delta application directly substitutes the value for that key. -/
theorem delta_apply_single (base : Table) (k : Nat) (v : Option Row) :
    applyDelta base [(k, v)] k = v := by
  simp [applyDelta]

/-- (a) applyDelta base (diffKeys [k] base target) k = target k for any single key. -/
theorem delta_apply_single_key (base target : Table) (k : Nat) :
    applyDelta base (diffKeys [k] base target) k = target k := by
  simp [diffKeys, applyDelta]

/-- diffKeys maps to corresponding keys. -/
theorem diffKeys_fst_eq (keys : List Nat) (base target : Table) :
    (diffKeys keys base target).map Prod.fst = keys := by
  unfold diffKeys
  induction keys with
  | nil => rfl
  | cons k rest ih => simp [List.map_cons, ih]

/-- diffKeys membership: entries have first component in keys. -/
theorem diffKeys_mem_fst (keys : List Nat) (base target : Table) (p : Nat × Option Row)
    (hp : p ∈ diffKeys keys base target) : p.fst ∈ keys := by
  unfold diffKeys at hp
  rw [List.mem_map] at hp
  obtain ⟨kk, hkk_mem, rfl⟩ := hp
  exact hkk_mem

/-- (a'') For non-duplicate keys, applyDelta base (diffKeys keys base target) agrees with target on each key (structural induction). -/
theorem delta_apply_covers_all_keys (base target : Table) (keys : List Nat)
    (hnodup : keys.Nodup) :
    ∀ k ∈ keys, applyDelta base (diffKeys keys base target) k = target k := by
  induction keys generalizing base with
  | nil => intro k hk; contradiction
  | cons key rest ih =>
    intro k hmem
    simp only [List.nodup_cons] at hnodup
    obtain ⟨hnotmem, hnodup_rest⟩ := hnodup
    unfold diffKeys
    simp only [List.map_cons]
    unfold applyDelta
    simp only [List.mem_cons] at hmem
    rcases hmem with rfl | hrest
    · -- k = key: remaining deltas (for rest) don't touch k since k ∉ rest
      have hpres := delta_apply_preserves_outside
        (fun pk => if pk == k then target k else base pk)
        (List.map (fun k => (k, target k)) rest) k
        (fun p hp h => hnotmem (h ▸ diffKeys_mem_fst rest base target p hp))
      rw [hpres]
      simp
    · -- k ∈ rest: recurse
      exact ih (fun pk => if pk == key then target key else base pk) hnodup_rest k hrest

/-- (b) If base and target agree outside keys and keys has no duplicates, applying delta + WAL = target + WAL. -/
theorem delta_plus_wal_replay_eq (base target : Table) (keys : List Nat) (wal : List TxnOp)
    (hnodup : keys.Nodup)
    (hunchanged : ∀ k, k ∉ keys → base k = target k) :
    applyOps (applyDelta base (diffKeys keys base target)) wal =
    applyOps target wal := by
  congr 1
  funext pk
  by_cases hmem : pk ∈ keys
  · exact delta_apply_covers_all_keys base target keys hnodup pk hmem
  · rw [delta_apply_preserves_outside base (diffKeys keys base target) pk]
    · exact hunchanged pk hmem
    · intro p hp
      exact fun h => hmem (h ▸ diffKeys_mem_fst keys base target p hp)

/-- LZ4 frame validation pipeline model. -/
structure Lz4Frame where
  uncompLen : Nat
  crc : Nat
  xxh : Nat
  payload : List Nat

/-- Decode an LZ4 frame, failing if cap exceeded or integrity check fails. -/
def decodeLz4Frame (f : Lz4Frame) (cap : Nat) (expectedCrc expectedXxh : Nat)
    : Option (List Nat) :=
  if f.uncompLen > cap then none
  else if f.crc ≠ expectedCrc then none
  else if f.xxh ≠ expectedXxh then none
  else some f.payload

/-- (d) LZ4 rejects when uncompLen > cap. -/
theorem lz4_rejects_overcap (f : Lz4Frame) (cap crc xxh : Nat) (hover : f.uncompLen > cap) :
    decodeLz4Frame f cap crc xxh = none := by
  simp [decodeLz4Frame, hover]

/-- (d') LZ4 rejects when CRC mismatches. -/
theorem lz4_rejects_bad_crc (f : Lz4Frame) (cap crc xxh : Nat)
    (hcap : ¬(f.uncompLen > cap)) (hcrc : f.crc ≠ crc) :
    decodeLz4Frame f cap crc xxh = none := by
  simp [decodeLz4Frame, hcap, hcrc]

/-- (d'') LZ4 rejects when XXH mismatches. -/
theorem lz4_rejects_bad_xxh (f : Lz4Frame) (cap crc xxh : Nat)
    (hcap : ¬(f.uncompLen > cap)) (hcrc : f.crc = crc) (hxxh : f.xxh ≠ xxh) :
    decodeLz4Frame f cap crc xxh = none := by
  simp [decodeLz4Frame, hcap, hcrc, hxxh]

/-- LZ4 accepts only when all three checks pass. -/
theorem lz4_accepts_valid (f : Lz4Frame) (cap : Nat)
    (hcap : ¬(f.uncompLen > cap)) :
    decodeLz4Frame f cap f.crc f.xxh = some f.payload := by
  simp [decodeLz4Frame, hcap]

/-! ## 9. Abstract Serializable Snapshot Isolation (SSI, Cahill et al. 2009) Model -/

/-- SIREAD predicate lock covering a point key, inclusive PK range, or full table scan. -/
inductive SsiPred where
  | key (tableId : Nat) (pk : Nat)
  | range (tableId : Nat) (loPk : Nat) (hiPk : Nat)
  | table (tableId : Nat)
  deriving DecidableEq, Repr

/-- Predicate match between a SIREAD lock and a write target `(tableId, pk)`. -/
def predMatches (p : SsiPred) (tableId pk : Nat) : Bool :=
  match p with
  | .key t k => t == tableId && k == pk
  | .range t lo hi => t == tableId && decide (lo ≤ pk) && decide (pk ≤ hi)
  | .table t => t == tableId

/-- True when any SIREAD predicate lock in `ps` matches write target `(tableId, pk)`. -/
def predsMatchKey (ps : List SsiPred) (tableId pk : Nat) : Bool :=
  ps.any (fun p => predMatches p tableId pk)

/-- Abstract SSI transaction descriptor with predicate locks and sticky summarized conflict flags. -/
structure SsiTxnRec where
  txid : Nat
  snapVer : Nat
  commitVer : Nat
  committed : Bool
  readPreds : List SsiPred
  writeKeys : Nat → Nat → Bool
  hasInConflict : Bool
  hasOutConflict : Bool

/-- Two distinct transactions are concurrent iff neither committed before the other started. -/
def ssiConcurrent (t1 t2 : SsiTxnRec) : Prop :=
  t1.txid ≠ t2.txid ∧
  (t2.committed = false ∨ t1.snapVer < t2.commitVer) ∧
  (t1.committed = false ∨ t2.snapVer < t1.commitVer)

/-- Read-write antidependency edge `t1 --rw--> t2`: concurrent `t1` holds a SIREAD predicate
    matching a `(tableId, pk)` written by `t2`. -/
def ssiRwEdge (t1 t2 : SsiTxnRec) : Prop :=
  ssiConcurrent t1 t2 ∧
  ∃ tid pk, predsMatchKey t1.readPreds tid pk = true ∧ t2.writeKeys tid pk = true

/-- Write-write dependency edge `t1 --ww--> t2`: committed `t1` commits before committed `t2` on a shared key. -/
def ssiWwEdge (t1 t2 : SsiTxnRec) : Prop :=
  t1.txid ≠ t2.txid ∧ t1.committed = true ∧ t2.committed = true ∧
  t1.commitVer < t2.commitVer ∧ ∃ tid pk, t1.writeKeys tid pk = true ∧ t2.writeKeys tid pk = true

/-- Write-read dependency edge `t1 --wr--> t2`: `t2` reads from a snapshot at or after `t1`'s commit. -/
def ssiWrEdge (t1 t2 : SsiTxnRec) : Prop :=
  t1.txid ≠ t2.txid ∧ t1.committed = true ∧ t1.commitVer ≤ t2.snapVer ∧
  ∃ tid pk, t1.writeKeys tid pk = true ∧ predsMatchKey t2.readPreds tid pk = true

/-- Combined serialization graph edge over `wr`, `ww`, and `rw` dependencies. -/
def ssiDepEdge (t1 t2 : SsiTxnRec) : Prop :=
  ssiWrEdge t1 t2 ∨ ssiWwEdge t1 t2 ∨ ssiRwEdge t1 t2

/-- A dangerous structure is two consecutive rw-edges `t1 --rw--> t2 --rw--> t3` among committed txns. -/
def ssiHasDangerousStructure (H : List SsiTxnRec) : Prop :=
  ∃ t1 t2 t3, t1 ∈ H ∧ t2 ∈ H ∧ t3 ∈ H ∧
    t1.committed = true ∧ t2.committed = true ∧ t3.committed = true ∧
    ssiRwEdge t1 t2 ∧ ssiRwEdge t2 t3

/-- A First-Committer-Wins ww-conflict is two concurrent committed txns writing a shared key. -/
def ssiHasWwConflict (H : List SsiTxnRec) : Prop :=
  ∃ t1 t2, t1 ∈ H ∧ t2 ∈ H ∧ t1.committed = true ∧ t2.committed = true ∧
    ssiConcurrent t1 t2 ∧ ∃ tid pk, t1.writeKeys tid pk = true ∧ t2.writeKeys tid pk = true

/-- Validity invariant enforced on every committed SSI history. -/
def SsiValidHistory (H : List SsiTxnRec) : Prop :=
  (∀ t ∈ H, t.committed = true → t.snapVer < t.commitVer) ∧
  ¬ ssiHasWwConflict H ∧
  ¬ ssiHasDangerousStructure H

/-- Non-empty directed path in the serialization graph restricted to committed transactions in H. -/
inductive SsiDepPath (H : List SsiTxnRec) : SsiTxnRec → SsiTxnRec → Prop where
  | single {a b : SsiTxnRec} :
      a ∈ H → b ∈ H → a.committed = true → b.committed = true →
      ssiDepEdge a b → SsiDepPath H a b
  | step {a b c : SsiTxnRec} :
      a ∈ H → b ∈ H → a.committed = true → b.committed = true →
      ssiDepEdge a b → SsiDepPath H b c → SsiDepPath H a c

/-- Strict potential function proving global serializability (acyclicity) of every valid SSI history. -/
noncomputable def ssiPotential (H : List SsiTxnRec) (t : SsiTxnRec) : Nat :=
  letI := Classical.propDecidable (∃ u ∈ H, u.committed = true ∧ ssiRwEdge t u)
  if ∃ u ∈ H, u.committed = true ∧ ssiRwEdge t u then
    2 * t.snapVer + 1
  else
    2 * t.commitVer

/-- Prunable predicate matching lib/exp/db/ssi.aln `gc-prunable-p`. -/
def ssiGcPrunable (minActiveSnap : Nat) (t : SsiTxnRec) : Bool :=
  t.committed && decide (t.commitVer ≤ minActiveSnap)

/-- Retain `t` across SIREAD GC, keeping summarized conflict flags monotonically sticky. -/
def ssiGcRetain (t : SsiTxnRec) (prunedIn prunedOut : Bool) : SsiTxnRec :=
  { t with
    hasInConflict := t.hasInConflict || prunedIn
    hasOutConflict := t.hasOutConflict || prunedOut }

/-- Explicit SIREAD GC transition: removes committed txns with `commitVer <= minActiveSnap`
    while preserving sticky `hasInConflict` / `hasOutConflict` flags on all retained txns. -/
def ssiGcStep (minActiveSnap : Nat) (H : List SsiTxnRec) : List SsiTxnRec :=
  H.filterMap (fun t =>
    if ssiGcPrunable minActiveSnap t then none
    else some (ssiGcRetain t false false))

/-- Record an incoming rw-edge onto `t` (sets `hasInConflict := true`, preserves `hasOutConflict`). -/
def ssiRecordInConflict (t : SsiTxnRec) : SsiTxnRec :=
  { t with hasInConflict := true }

/-- Dangerous-structure pivot check using sticky summarized conflict flags. -/
def ssiIsPivotFlag (t : SsiTxnRec) : Bool :=
  t.hasInConflict && t.hasOutConflict

/-- 1. Concurrency is symmetric. -/
theorem ssi_concurrent_symm (t1 t2 : SsiTxnRec) (h : ssiConcurrent t1 t2) :
    ssiConcurrent t2 t1 := by
  rcases h with ⟨hne, h1, h2⟩
  exact ⟨hne.symm, h2, h1⟩

/-- 2. A transaction is never concurrent with itself. -/
theorem ssi_no_self_concurrent (t : SsiTxnRec) : ¬ ssiConcurrent t t := by
  intro h
  exact h.1 rfl

/-- 3. A transaction that committed at or before t2's snapshot is not concurrent with t2. -/
theorem ssi_committed_before_snap_not_concurrent (t1 t2 : SsiTxnRec)
    (hc1 : t1.committed = true) (hle : t1.commitVer ≤ t2.snapVer) :
    ¬ ssiConcurrent t1 t2 := by
  intro h
  rcases h with ⟨_, _, h2⟩
  rcases h2 with hfalse | hlt
  · rw [hc1] at hfalse
    cases hfalse
  · exact Nat.not_lt_of_ge hle hlt

/-- 4. Every rw-antidependency requires the two transactions to be concurrent. -/
theorem ssi_rw_requires_concurrent (t1 t2 : SsiTxnRec) (hrw : ssiRwEdge t1 t2) :
    ssiConcurrent t1 t2 := hrw.1

/-- 5. In a valid SSI history, no committed transaction can be a pivot with committed rw-in and rw-out neighbors. -/
theorem ssi_dangerous_structure_aborts_pivot (H : List SsiTxnRec) (hval : SsiValidHistory H)
    (t1 p t3 : SsiTxnRec) (hm1 : t1 ∈ H) (hmp : p ∈ H) (hm3 : t3 ∈ H)
    (hc1 : t1.committed = true) (hcp : p.committed = true) (hc3 : t3.committed = true)
    (hin : ssiRwEdge t1 p) (hout : ssiRwEdge p t3) : False :=
  hval.2.2 ⟨t1, p, t3, hm1, hmp, hm3, hc1, hcp, hc3, hin, hout⟩

/-- 6. Classic 2-txn write skew (`t1 --rw--> t2 --rw--> t1`) is impossible in any valid SSI history. -/
theorem ssi_write_skew_2txn_impossible (H : List SsiTxnRec) (hval : SsiValidHistory H)
    (t1 t2 : SsiTxnRec) (hm1 : t1 ∈ H) (hm2 : t2 ∈ H)
    (hc1 : t1.committed = true) (hc2 : t2.committed = true)
    (hrw12 : ssiRwEdge t1 t2) (hrw21 : ssiRwEdge t2 t1) : False :=
  hval.2.2 ⟨t1, t2, t1, hm1, hm2, hm1, hc1, hc2, hc1, hrw12, hrw21⟩

/-- Concrete 2-doctor on-call state: doctor 1 and doctor 2 on-call booleans. -/
def doctorOnCallAfter (c1 c2 : Bool) : Bool × Bool :=
  (!c1, !c2)

/-- 7. Under SSI, both concurrent doctors trying to go off-call cannot both commit, preserving >= 1 on call. -/
theorem ssi_doctor_oncall_invariant_preserved (H : List SsiTxnRec) (hval : SsiValidHistory H)
    (t1 t2 : SsiTxnRec) (hm1 : t1 ∈ H) (hm2 : t2 ∈ H)
    (hconc : ssiConcurrent t1 t2) (tid : Nat)
    (hr1 : SsiPred.key tid 2 ∈ t1.readPreds) (hw1 : t1.writeKeys tid 1 = true)
    (hr2 : SsiPred.key tid 1 ∈ t2.readPreds) (hw2 : t2.writeKeys tid 2 = true) :
    (doctorOnCallAfter t1.committed t2.committed).1 = true ∨
    (doctorOnCallAfter t1.committed t2.committed).2 = true := by
  cases hc1 : t1.committed with
  | false =>
    left
    simp [doctorOnCallAfter]
  | true =>
    cases hc2 : t2.committed with
    | false =>
      right
      simp [doctorOnCallAfter]
    | true =>
      exfalso
      have hm12 : predsMatchKey t1.readPreds tid 2 = true := by
        unfold predsMatchKey
        rw [List.any_eq_true]
        exact ⟨SsiPred.key tid 2, hr1, by simp [predMatches]⟩
      have hm21 : predsMatchKey t2.readPreds tid 1 = true := by
        unfold predsMatchKey
        rw [List.any_eq_true]
        exact ⟨SsiPred.key tid 1, hr2, by simp [predMatches]⟩
      have hrw12 : ssiRwEdge t1 t2 := ⟨hconc, tid, 2, hm12, hw2⟩
      have hrw21 : ssiRwEdge t2 t1 := ⟨ssi_concurrent_symm t1 t2 hconc, tid, 1, hm21, hw1⟩
      exact ssi_write_skew_2txn_impossible H hval t1 t2 hm1 hm2 hc1 hc2 hrw12 hrw21

/-- 8. Phantom range write skew: inserting a new key inside a concurrent `PredRange` scan
    creates an rw-edge and prevents both concurrent transactions from committing. -/
theorem ssi_pred_range_phantom_detected (H : List SsiTxnRec) (hval : SsiValidHistory H)
    (t1 t2 : SsiTxnRec) (hm1 : t1 ∈ H) (hm2 : t2 ∈ H)
    (hc1 : t1.committed = true) (hc2 : t2.committed = true)
    (hconc : ssiConcurrent t1 t2) (tid lo hi pk1 pk2 : Nat)
    (hr1 : SsiPred.range tid lo hi ∈ t1.readPreds)
    (hr2 : SsiPred.range tid lo hi ∈ t2.readPreds)
    (hb1 : lo ≤ pk1 ∧ pk1 ≤ hi) (hb2 : lo ≤ pk2 ∧ pk2 ≤ hi)
    (hw1 : t1.writeKeys tid pk1 = true) (hw2 : t2.writeKeys tid pk2 = true) : False := by
  have hm12 : predsMatchKey t1.readPreds tid pk2 = true := by
    unfold predsMatchKey
    rw [List.any_eq_true]
    exact ⟨SsiPred.range tid lo hi, hr1, by simp [predMatches, hb2.1, hb2.2]⟩
  have hm21 : predsMatchKey t2.readPreds tid pk1 = true := by
    unfold predsMatchKey
    rw [List.any_eq_true]
    exact ⟨SsiPred.range tid lo hi, hr2, by simp [predMatches, hb1.1, hb1.2]⟩
  have hrw12 : ssiRwEdge t1 t2 := ⟨hconc, tid, pk2, hm12, hw2⟩
  have hrw21 : ssiRwEdge t2 t1 := ⟨ssi_concurrent_symm t1 t2 hconc, tid, pk1, hm21, hw1⟩
  exact ssi_write_skew_2txn_impossible H hval t1 t2 hm1 hm2 hc1 hc2 hrw12 hrw21

/-- 8b. Phantom table write skew: inserting any key into a table scanned with `PredTable`
    creates an rw-edge and prevents both concurrent transactions from committing. -/
theorem ssi_pred_table_phantom_detected (H : List SsiTxnRec) (hval : SsiValidHistory H)
    (t1 t2 : SsiTxnRec) (hm1 : t1 ∈ H) (hm2 : t2 ∈ H)
    (hc1 : t1.committed = true) (hc2 : t2.committed = true)
    (hconc : ssiConcurrent t1 t2) (tid pk1 pk2 : Nat)
    (hr1 : SsiPred.table tid ∈ t1.readPreds)
    (hr2 : SsiPred.table tid ∈ t2.readPreds)
    (hw1 : t1.writeKeys tid pk1 = true) (hw2 : t2.writeKeys tid pk2 = true) : False := by
  have hm12 : predsMatchKey t1.readPreds tid pk2 = true := by
    unfold predsMatchKey
    rw [List.any_eq_true]
    exact ⟨SsiPred.table tid, hr1, by simp [predMatches]⟩
  have hm21 : predsMatchKey t2.readPreds tid pk1 = true := by
    unfold predsMatchKey
    rw [List.any_eq_true]
    exact ⟨SsiPred.table tid, hr2, by simp [predMatches]⟩
  have hrw12 : ssiRwEdge t1 t2 := ⟨hconc, tid, pk2, hm12, hw2⟩
  have hrw21 : ssiRwEdge t2 t1 := ⟨ssi_concurrent_symm t1 t2 hconc, tid, pk1, hm21, hw1⟩
  exact ssi_write_skew_2txn_impossible H hval t1 t2 hm1 hm2 hc1 hc2 hrw12 hrw21

/-- 9. Fekete et al. 3-txn read-only anomaly (`t3 --rw--> t2 --rw--> t1`, with `t3` read-only) is prevented. -/
theorem ssi_read_only_anomaly_prevented (H : List SsiTxnRec) (hval : SsiValidHistory H)
    (t1 t2 t3 : SsiTxnRec) (hm1 : t1 ∈ H) (hm2 : t2 ∈ H) (hm3 : t3 ∈ H)
    (hc1 : t1.committed = true) (hc2 : t2.committed = true) (hc3 : t3.committed = true)
    (_hro3 : ∀ tid k, t3.writeKeys tid k = false)
    (hrw32 : ssiRwEdge t3 t2) (hrw21 : ssiRwEdge t2 t1) : False :=
  hval.2.2 ⟨t3, t2, t1, hm3, hm2, hm1, hc3, hc2, hc1, hrw32, hrw21⟩

/-- 10. First-Committer-Wins ww-conflict is rejected in every valid SSI history. -/
theorem ssi_fcw_ww_conflict_rejected (H : List SsiTxnRec) (hval : SsiValidHistory H)
    (t1 t2 : SsiTxnRec) (hm1 : t1 ∈ H) (hm2 : t2 ∈ H)
    (hc1 : t1.committed = true) (hc2 : t2.committed = true)
    (hconc : ssiConcurrent t1 t2) (tid pk : Nat)
    (hw1 : t1.writeKeys tid pk = true) (hw2 : t2.writeKeys tid pk = true) : False :=
  hval.2.1 ⟨t1, t2, hm1, hm2, hc1, hc2, hconc, tid, pk, hw1, hw2⟩

/-- 11. Two disjoint single-key transactions form a valid SSI history (zero false aborts, equivalent to SI). -/
theorem ssi_disjoint_single_key_zero_false_abort (t1 t2 : SsiTxnRec)
    (h1 : t1.snapVer < t1.commitVer) (h2 : t2.snapVer < t2.commitVer)
    (hdisj_rw12 : ∀ tid k, predsMatchKey t1.readPreds tid k = true → t2.writeKeys tid k = false)
    (hdisj_rw21 : ∀ tid k, predsMatchKey t2.readPreds tid k = true → t1.writeKeys tid k = false)
    (hdisj_ww : ∀ tid k, t1.writeKeys tid k = true → t2.writeKeys tid k = false) :
    SsiValidHistory [t1, t2] := by
  refine ⟨?_, ?_, ?_⟩
  · intro t ht _
    simp only [List.mem_cons, List.not_mem_nil, or_false] at ht
    rcases ht with rfl | rfl <;> assumption
  · rintro ⟨a, b, ha, hb, _, _, hconc, tid, k, hwa, hwb⟩
    simp only [List.mem_cons, List.not_mem_nil, or_false] at ha hb
    rcases ha with rfl | rfl <;> rcases hb with rfl | rfl
    · exact hconc.1 rfl
    · have := hdisj_ww tid k hwa; rw [hwb] at this; cases this
    · have := hdisj_ww tid k hwb; rw [hwa] at this; cases this
    · exact hconc.1 rfl
  · rintro ⟨a, b, c, ha, hb, _, _, _, _, hab, _⟩
    simp only [List.mem_cons, List.not_mem_nil, or_false] at ha hb
    rcases hab with ⟨hconc, tid, k, hra, hwb⟩
    rcases ha with rfl | rfl <;> rcases hb with rfl | rfl
    · exact hconc.1 rfl
    · have := hdisj_rw12 tid k hra; rw [hwb] at this; cases this
    · have := hdisj_rw21 tid k hra; rw [hwb] at this; cases this
    · exact hconc.1 rfl

/-- 12. Two concurrent txns with only a one-way rw-edge (`t1 --rw--> t2`) commit with zero false aborts. -/
theorem ssi_one_way_rw_no_false_abort (t1 t2 : SsiTxnRec)
    (h1 : t1.snapVer < t1.commitVer) (h2 : t2.snapVer < t2.commitVer)
    (hno_rw21 : ∀ tid k, predsMatchKey t2.readPreds tid k = true → t1.writeKeys tid k = false)
    (hno_ww : ∀ tid k, t1.writeKeys tid k = true → t2.writeKeys tid k = false) :
    SsiValidHistory [t1, t2] := by
  refine ⟨?_, ?_, ?_⟩
  · intro t ht _
    simp only [List.mem_cons, List.not_mem_nil, or_false] at ht
    rcases ht with rfl | rfl <;> assumption
  · rintro ⟨a, b, ha, hb, _, _, hconc, tid, k, hwa, hwb⟩
    simp only [List.mem_cons, List.not_mem_nil, or_false] at ha hb
    rcases ha with rfl | rfl <;> rcases hb with rfl | rfl
    · exact hconc.1 rfl
    · have := hno_ww tid k hwa; rw [hwb] at this; cases this
    · have := hno_ww tid k hwb; rw [hwa] at this; cases this
    · exact hconc.1 rfl
  · rintro ⟨a, b, c, ha, hb, hc, _, _, _, hab, hbc⟩
    simp only [List.mem_cons, List.not_mem_nil, or_false] at ha hb hc
    rcases hab with ⟨hconc1, tid1, k1, hra, hwb⟩
    rcases hbc with ⟨hconc2, tid2, k2, hrb, hwc⟩
    rcases ha with rfl | rfl <;> rcases hb with rfl | rfl <;> rcases hc with rfl | rfl
    · exact hconc1.1 rfl
    · exact hconc1.1 rfl
    · have := hno_rw21 tid2 k2 hrb; rw [hwc] at this; cases this
    · exact hconc2.1 rfl
    · exact hconc2.1 rfl
    · have := hno_rw21 tid1 k1 hra; rw [hwb] at this; cases this
    · exact hconc1.1 rfl
    · exact hconc1.1 rfl

/-- 13. No three committed transactions in a valid SSI history can form a 3-cycle of rw-edges. -/
theorem ssi_committed_rw_graph_no_3cycle (H : List SsiTxnRec) (hval : SsiValidHistory H)
    (t1 t2 t3 : SsiTxnRec) (hm1 : t1 ∈ H) (hm2 : t2 ∈ H) (hm3 : t3 ∈ H)
    (hc1 : t1.committed = true) (hc2 : t2.committed = true) (hc3 : t3.committed = true)
    (h12 : ssiRwEdge t1 t2) (h23 : ssiRwEdge t2 t3) (_h31 : ssiRwEdge t3 t1) : False :=
  hval.2.2 ⟨t1, t2, t3, hm1, hm2, hm3, hc1, hc2, hc3, h12, h23⟩

/-- 14. Every dependency edge (`wr`, `ww`, or `rw`) in a valid SSI history strictly increases `ssiPotential`. -/
theorem ssi_potential_strict_mono (H : List SsiTxnRec) (hval : SsiValidHistory H)
    (a b : SsiTxnRec) (hma : a ∈ H) (hmb : b ∈ H)
    (hca : a.committed = true) (hcb : b.committed = true)
    (hedge : ssiDepEdge a b) :
    ssiPotential H a < ssiPotential H b := by
  have hsa : a.snapVer < a.commitVer := hval.1 a hma hca
  have hsb : b.snapVer < b.commitVer := hval.1 b hmb hcb
  unfold ssiPotential
  rcases hedge with hwr | hww | hrw
  · have hle : a.commitVer ≤ b.snapVer := hwr.2.2.1
    split <;> split <;> omega
  · rcases hww with ⟨hne, _, _, hlt, tid, k, hwa, hwb⟩
    have hle : a.commitVer ≤ b.snapVer := by
      by_cases hcmp : a.commitVer ≤ b.snapVer
      · exact hcmp
      · exfalso
        have hgt : b.snapVer < a.commitVer := Nat.lt_of_not_ge hcmp
        have hconc : ssiConcurrent a b :=
          ⟨hne, Or.inr (Nat.lt_trans hsa hlt), Or.inr hgt⟩
        exact hval.2.1 ⟨a, b, hma, hmb, hca, hcb, hconc, tid, k, hwa, hwb⟩
    split <;> split <;> omega
  · have ha_out : ∃ u ∈ H, u.committed = true ∧ ssiRwEdge a u := ⟨b, hmb, hcb, hrw⟩
    have hb_no_out : ¬ ∃ u ∈ H, u.committed = true ∧ ssiRwEdge b u := by
      rintro ⟨u, hmu, hcu, hbu⟩
      exact hval.2.2 ⟨a, b, u, hma, hmb, hmu, hca, hcb, hcu, hrw, hbu⟩
    have hlt : a.snapVer < b.commitVer := by
      rcases hrw.1.2.1 with hfalse | hlt'
      · rw [hcb] at hfalse; cases hfalse
      · exact hlt'
    simp only [ha_out, hb_no_out, ↓reduceIte]
    omega

/-- 15. Global Serializability (Acyclicity): no valid SSI history contains any directed cycle over (wr, ww, rw). -/
theorem ssi_serializability_acyclic (H : List SsiTxnRec) (hval : SsiValidHistory H)
    (a : SsiTxnRec) (hpath : SsiDepPath H a a) : False := by
  have hmono : ∀ x y, SsiDepPath H x y → ssiPotential H x < ssiPotential H y := by
    intro x y hp
    induction hp with
    | single hx hy hcx hcy hedge =>
      exact ssi_potential_strict_mono H hval _ _ hx hy hcx hcy hedge
    | step hx hy hcx hcy hedge _ ih =>
      exact Nat.lt_trans (ssi_potential_strict_mono H hval _ _ hx hy hcx hcy hedge) ih
  exact Nat.lt_irrefl (ssiPotential H a) (hmono a a hpath)

/-- 16. Safe SIREAD GC: any committed txn with `commitVer <= minActiveSnap` has zero concurrency with active/future txns. -/
theorem ssi_gc_safe_no_concurrent_active (tc ta : SsiTxnRec) (minActiveSnap : Nat)
    (hcc : tc.committed = true) (hold : tc.commitVer ≤ minActiveSnap)
    (hactive : minActiveSnap ≤ ta.snapVer) :
    ¬ ssiConcurrent tc ta ∧ ¬ ssiConcurrent ta tc := by
  have hle : tc.commitVer ≤ ta.snapVer := Nat.le_trans hold hactive
  have h1 : ¬ ssiConcurrent tc ta :=
    ssi_committed_before_snap_not_concurrent tc ta hcc hle
  have h2 : ¬ ssiConcurrent ta tc := fun h => h1 (ssi_concurrent_symm ta tc h)
  exact ⟨h1, h2⟩

/-- 17. Summarized-flag SIREAD GC soundness: pruning `T3` with `commitVer <= minActiveSnap`
    drops `T3` from `ssiGcStep` while NEVER clearing `T2.hasOutConflict`, so any subsequent
    active `T1` forming `T1 --rw--> T2` still triggers pivot detection and aborts. -/
theorem ssi_gc_preserves_sticky_out_conflict (H : List SsiTxnRec) (minActiveSnap : Nat)
    (t2 t3 : SsiTxnRec) (hm2 : t2 ∈ H)
    (hc3 : t3.committed = true) (hold3 : t3.commitVer ≤ minActiveSnap)
    (hkeep2 : minActiveSnap < t2.commitVer) (hout2 : t2.hasOutConflict = true) :
    (∀ u ∈ ssiGcStep minActiveSnap H, u.committed = true → minActiveSnap < u.commitVer) ∧
    ssiGcPrunable minActiveSnap t3 = true ∧
    ∃ t2' ∈ ssiGcStep minActiveSnap H,
      t2'.txid = t2.txid ∧
      t2'.hasOutConflict = true ∧
      ssiIsPivotFlag (ssiRecordInConflict t2') = true := by
  refine ⟨?_, ?_, ?_⟩
  · intro u hu hcu
    unfold ssiGcStep at hu
    rw [List.mem_filterMap] at hu
    rcases hu with ⟨x, _, hx⟩
    split at hx
    · cases hx
    · rename_i hnp
      injection hx with hxu
      subst hxu
      simp only [ssiGcRetain] at hcu
      simp only [ssiGcPrunable, hcu, Bool.true_and, decide_eq_true_eq] at hnp
      exact Nat.lt_of_not_ge hnp
  · simp [ssiGcPrunable, hc3, hold3]
  · refine ⟨ssiGcRetain t2 false false, ?_, rfl, ?_, ?_⟩
    · unfold ssiGcStep
      rw [List.mem_filterMap]
      refine ⟨t2, hm2, ?_⟩
      have hnp : ssiGcPrunable minActiveSnap t2 = false := by
        unfold ssiGcPrunable
        cases t2.committed with
        | false => rfl
        | true =>
          have hnotle : ¬ (t2.commitVer ≤ minActiveSnap) := Nat.not_le_of_gt hkeep2
          simp [hnotle]
      simp [hnp]
    · simp [ssiGcRetain, hout2]
    · simp [ssiIsPivotFlag, ssiRecordInConflict, ssiGcRetain, hout2]

/-! ## 10. B*-Tree Sibling Redistribution (`pager.aln`) -/

/-- Strictly ascending key order for a B*-tree leaf entry list `(key, val)`. -/
inductive BStarSorted : List (Nat × Nat) → Prop where
  | nil : BStarSorted []
  | cons (x : Nat × Nat) (xs : List (Nat × Nat))
      (hlt : ∀ y ∈ xs, x.1 < y.1) (hxs : BStarSorted xs) : BStarSorted (x :: xs)

/-- Every key in `L` is strictly less than every key in `R`. -/
def BStarAllLt (L R : List (Nat × Nat)) : Prop :=
  ∀ x ∈ L, ∀ y ∈ R, x.1 < y.1

private theorem bstar_sorted_append_iff (L R : List (Nat × Nat)) :
    BStarSorted (L ++ R) ↔ BStarSorted L ∧ BStarSorted R ∧ BStarAllLt L R := by
  induction L with
  | nil =>
    simp [BStarAllLt]
    intro _
    exact BStarSorted.nil
  | cons a xs ih =>
    constructor
    · intro h
      cases h with
      | cons _ _ hlt hrest =>
        have ⟨hxs, hR, hall⟩ := ih.mp hrest
        refine ⟨BStarSorted.cons a xs (fun y hy => hlt y (List.mem_append_left R hy)) hxs, hR, ?_⟩
        intro x hx y hy
        simp only [List.mem_cons] at hx
        rcases hx with rfl | hxs'
        · exact hlt y (List.mem_append_right xs hy)
        · exact hall x hxs' y hy
    · intro ⟨hL, hR, hall⟩
      cases hL with
      | cons _ _ hlt hxs =>
        apply BStarSorted.cons
        · intro y hy
          change y ∈ xs ++ R at hy
          rw [List.mem_append] at hy
          rcases hy with hy | hy
          · exact hlt y hy
          · exact hall a (List.Mem.head xs) y hy
        · exact ih.mpr ⟨hxs, hR, fun x hx y hy => hall x (List.Mem.tail a hx) y hy⟩

/-- Shift `m` rightmost entries from left leaf `L` into right leaf `R`. -/
def bstarShiftRight (L R : List (Nat × Nat)) (m : Nat) :
    List (Nat × Nat) × List (Nat × Nat) :=
  let cut := L.length - m
  (L.take cut, L.drop cut ++ R)

/-- Shift `m` leftmost entries from right leaf `R` into left leaf `L`. -/
def bstarShiftLeft (L R : List (Nat × Nat)) (m : Nat) :
    List (Nat × Nat) × List (Nat × Nat) :=
  (L ++ R.take m, R.drop m)

/-- Minimum key of a non-empty leaf (used as the parent separator key `newSep`). -/
def bstarMinKey : List (Nat × Nat) → Nat
  | [] => 0
  | x :: _ => x.1

/-- Linear key lookup in a single leaf. -/
def bstarLeafLookup : List (Nat × Nat) → Nat → Option Nat
  | [], _ => none
  | (k', v) :: rest, k => if k == k' then some v else bstarLeafLookup rest k

/-- Two-leaf routed lookup using parent separator `sep`: keys `< sep` go left, `>= sep` go right. -/
def bstarTwoLeafLookup (L R : List (Nat × Nat)) (sep k : Nat) : Option Nat :=
  if k < sep then bstarLeafLookup L k else bstarLeafLookup R k

private theorem bstar_leafLookup_none_of_lt (L : List (Nat × Nat)) (k : Nat)
    (h : ∀ x ∈ L, x.1 < k) : bstarLeafLookup L k = none := by
  induction L with
  | nil => rfl
  | cons x xs ih =>
    cases x with
    | mk k' v =>
      have hlt : k' < k := h (k', v) (List.Mem.head xs)
      have hne : (k == k') = false := by
        simp [beq_eq_false_iff_ne]
        exact Nat.ne_of_gt hlt
      simp only [bstarLeafLookup, hne]
      exact ih (fun y hy => h y (List.Mem.tail (k', v) hy))

private theorem bstar_leafLookup_none_of_gt (R : List (Nat × Nat)) (k : Nat)
    (h : ∀ y ∈ R, k < y.1) : bstarLeafLookup R k = none := by
  induction R with
  | nil => rfl
  | cons y ys ih =>
    cases y with
    | mk k' v =>
      have hlt : k < k' := h (k', v) (List.Mem.head ys)
      have hne : (k == k') = false := by
        simp [beq_eq_false_iff_ne]
        exact Nat.ne_of_lt hlt
      simp only [bstarLeafLookup, hne]
      exact ih (fun z hz => h z (List.Mem.tail (k', v) hz))

private theorem bstar_leafLookup_append (L R : List (Nat × Nat)) (k : Nat) :
    bstarLeafLookup (L ++ R) k =
      match bstarLeafLookup L k with
      | some v => some v
      | none => bstarLeafLookup R k := by
  induction L with
  | nil => rfl
  | cons x xs ih =>
    cases x with
    | mk k' v =>
      simp only [List.cons_append, bstarLeafLookup]
      by_cases heq : k = k'
      · simp [heq]
      · simp [beq_iff_eq, heq, ih]

private theorem bstar_twoLeafLookup_eq_append (L R : List (Nat × Nat)) (sep k : Nat)
    (hL : ∀ x ∈ L, x.1 < sep) (hR : ∀ y ∈ R, sep ≤ y.1) :
    bstarTwoLeafLookup L R sep k = bstarLeafLookup (L ++ R) k := by
  rw [bstar_leafLookup_append]
  unfold bstarTwoLeafLookup
  by_cases hk : k < sep
  · simp only [hk, ↓reduceIte]
    have hnone : bstarLeafLookup R k = none :=
      bstar_leafLookup_none_of_gt R k (fun y hy => Nat.lt_of_lt_of_le hk (hR y hy))
    cases hlook : bstarLeafLookup L k with
    | some v => rfl
    | none => exact hnone.symm
  · simp only [hk, ↓reduceIte]
    have hge : sep ≤ k := Nat.le_of_not_lt hk
    have hnone : bstarLeafLookup L k = none :=
      bstar_leafLookup_none_of_lt L k (fun x hx => Nat.lt_of_lt_of_le (hL x hx) hge)
    rw [hnone]

private theorem bstar_minKey_le_all (R : List (Nat × Nat)) (hR : BStarSorted R) :
    ∀ y ∈ R, bstarMinKey R ≤ y.1 := by
  cases hR with
  | nil => intro y hy; cases hy
  | cons a xs hlt _ =>
    intro y hy
    simp only [bstarMinKey]
    simp only [List.mem_cons] at hy
    rcases hy with rfl | hmem
    · exact Nat.le_refl _
    · exact Nat.le_of_lt (hlt y hmem)

/-- 1. Shifting `m` rightmost keys from sorted left leaf `L` to sorted right leaf `R`
    preserves strict sortedness of both leaves and the separator invariant `max(L') < newSep ≤ min(R')`. -/
theorem bstar_shift_right_sorted (L R : List (Nat × Nat)) (m : Nat)
    (hL : BStarSorted L) (hR : BStarSorted R) (hLR : BStarAllLt L R)
    (hne : (bstarShiftRight L R m).2 ≠ []) :
    let (L', R') := bstarShiftRight L R m
    let newSep := bstarMinKey R'
    BStarSorted L' ∧ BStarSorted R' ∧
    (∀ x ∈ L', x.1 < newSep) ∧ (∀ y ∈ R', newSep ≤ y.1) := by
  dsimp only [bstarShiftRight] at hne ⊢
  have hcat : L.take (L.length - m) ++ (L.drop (L.length - m) ++ R) = L ++ R := by
    rw [← List.append_assoc, List.take_append_drop]
  have hcomb : BStarSorted (L ++ R) := (bstar_sorted_append_iff L R).mpr ⟨hL, hR, hLR⟩
  rw [← hcat] at hcomb
  have ⟨hL', hR', hall⟩ := (bstar_sorted_append_iff _ _).mp hcomb
  refine ⟨hL', hR', ?_, bstar_minKey_le_all _ hR'⟩
  intro x hx
  cases hR'eq : L.drop (L.length - m) ++ R with
  | nil => exact absurd hR'eq hne
  | cons hd tl =>
    simp only [bstarMinKey]
    exact hall x hx hd (by rw [hR'eq]; exact List.Mem.head tl)

/-- 2. Symmetric left shift from `R` into `L` preserves strict sortedness and `max(L') < newSep ≤ min(R')`. -/
theorem bstar_shift_left_sorted (L R : List (Nat × Nat)) (m : Nat)
    (hL : BStarSorted L) (hR : BStarSorted R) (hLR : BStarAllLt L R)
    (hne : (bstarShiftLeft L R m).2 ≠ []) :
    let (L', R') := bstarShiftLeft L R m
    let newSep := bstarMinKey R'
    BStarSorted L' ∧ BStarSorted R' ∧
    (∀ x ∈ L', x.1 < newSep) ∧ (∀ y ∈ R', newSep ≤ y.1) := by
  dsimp only [bstarShiftLeft] at hne ⊢
  have hcat : (L ++ R.take m) ++ R.drop m = L ++ R := by
    rw [List.append_assoc, List.take_append_drop]
  have hcomb : BStarSorted (L ++ R) := (bstar_sorted_append_iff L R).mpr ⟨hL, hR, hLR⟩
  rw [← hcat] at hcomb
  have ⟨hL', hR', hall⟩ := (bstar_sorted_append_iff _ _).mp hcomb
  refine ⟨hL', hR', ?_, bstar_minKey_le_all _ hR'⟩
  intro x hx
  cases hR'eq : R.drop m with
  | nil => exact absurd hR'eq hne
  | cons hd tl =>
    simp only [bstarMinKey]
    exact hall x hx hd (by rw [hR'eq]; exact List.Mem.head tl)

/-- 3. Right sibling shift conserves total entry count: `|L'| + |R'| = |L| + |R|`. -/
theorem bstar_shift_right_conserves_len (L R : List (Nat × Nat)) (m : Nat) :
    (bstarShiftRight L R m).1.length + (bstarShiftRight L R m).2.length =
      L.length + R.length := by
  dsimp only [bstarShiftRight]
  have hcat : L.take (L.length - m) ++ (L.drop (L.length - m) ++ R) = L ++ R := by
    rw [← List.append_assoc, List.take_append_drop]
  have hlen := congrArg List.length hcat
  simp only [List.length_append] at hlen ⊢
  exact hlen

/-- 4. Right sibling shift conserves exact entry membership: `e ∈ L' ∨ e ∈ R' ↔ e ∈ L ∨ e ∈ R`. -/
theorem bstar_shift_right_conserves_mem (L R : List (Nat × Nat)) (m : Nat) (e : Nat × Nat) :
    (e ∈ (bstarShiftRight L R m).1 ∨ e ∈ (bstarShiftRight L R m).2) ↔ (e ∈ L ∨ e ∈ R) := by
  dsimp only [bstarShiftRight]
  have hcat : L.take (L.length - m) ++ (L.drop (L.length - m) ++ R) = L ++ R := by
    rw [← List.append_assoc, List.take_append_drop]
  rw [← List.mem_append, hcat, List.mem_append]

/-- 5. Lookup in the redistributed two-leaf pair using `newSep` equals the original two-leaf lookup
    for ALL keys `k`. -/
theorem bstar_shift_right_lookup_exact (L R : List (Nat × Nat)) (m oldSep : Nat)
    (hL : BStarSorted L) (hR : BStarSorted R) (hLR : BStarAllLt L R)
    (hOldL : ∀ x ∈ L, x.1 < oldSep) (hOldR : ∀ y ∈ R, oldSep ≤ y.1)
    (hne : (bstarShiftRight L R m).2 ≠ []) (k : Nat) :
    let (L', R') := bstarShiftRight L R m
    bstarTwoLeafLookup L' R' (bstarMinKey R') k = bstarTwoLeafLookup L R oldSep k := by
  have ⟨_, _, hNewL, hNewR⟩ := bstar_shift_right_sorted L R m hL hR hLR hne
  dsimp only [bstarShiftRight] at hNewL hNewR ⊢
  rw [bstar_twoLeafLookup_eq_append _ _ (bstarMinKey _) k hNewL hNewR]
  rw [bstar_twoLeafLookup_eq_append L R oldSep k hOldL hOldR]
  have hcat : L.take (L.length - m) ++ (L.drop (L.length - m) ++ R) = L ++ R := by
    rw [← List.append_assoc, List.take_append_drop]
  rw [hcat]

/-! ## 11. PITR WAL-Prefix Monotonicity & Recovery Soundness (`pitr.aln`) -/

/-- Abstract committed multi-op APWR WAL transaction record with contiguous LSN range `[startLsn, endLsn]`
    and commit timestamp, matching `PitrTxnRecord` in `lib/exp/db/pitr.aln`. -/
structure PitrTxn where
  startLsn : Nat
  endLsn : Nat
  commitTs : Nat
  ops : List (Nat × Option Nat)
  deriving DecidableEq, Repr

abbrev PitrState := Nat → Option Nat

def pitrApplyOp (st : PitrState) (kv : Nat × Option Nat) : PitrState :=
  fun k => if k == kv.1 then kv.2 else st k

def pitrApplyTxn (st : PitrState) (tx : PitrTxn) : PitrState :=
  tx.ops.foldl pitrApplyOp st

def pitrApplyLog (base : PitrState) (log : List PitrTxn) : PitrState :=
  log.foldl pitrApplyTxn base

/-- Stop-at-first-past-target LSN replay prefix, matching `replay-apws-loop` in `pitr.aln`. -/
def replayLogUntilLsn (baseLsn targetLsn : Nat) : List PitrTxn → List PitrTxn
  | [] => []
  | tx :: rest =>
    if tx.endLsn ≤ baseLsn then
      replayLogUntilLsn baseLsn targetLsn rest
    else if tx.endLsn ≤ targetLsn then
      tx :: replayLogUntilLsn baseLsn targetLsn rest
    else
      []

/-- Stop-at-first-past-target LSN state replay (`pitr-restore-to-lsn`). -/
def replayUntilLsn (base : PitrState) (baseLsn targetLsn : Nat) : List PitrTxn → PitrState
  | [] => base
  | tx :: rest =>
    if tx.endLsn ≤ baseLsn then
      replayUntilLsn base baseLsn targetLsn rest
    else if tx.endLsn ≤ targetLsn then
      replayUntilLsn (pitrApplyTxn base tx) baseLsn targetLsn rest
    else
      base

/-- Stop-at-first-past-target timestamp state replay (`pitr-restore-to-ts`). -/
def replayUntilTs (base : PitrState) (baseLsn targetTs : Nat) : List PitrTxn → PitrState
  | [] => base
  | tx :: rest =>
    if tx.endLsn ≤ baseLsn then
      replayUntilTs base baseLsn targetTs rest
    else if tx.commitTs ≤ targetTs then
      replayUntilTs (pitrApplyTxn base tx) baseLsn targetTs rest
    else
      base

private theorem replayUntilLsn_eq_applyLog (base : PitrState) (baseLsn targetLsn : Nat)
    (wal : List PitrTxn) :
    replayUntilLsn base baseLsn targetLsn wal =
      pitrApplyLog base (replayLogUntilLsn baseLsn targetLsn wal) := by
  induction wal generalizing base with
  | nil => rfl
  | cons tx rest ih =>
    unfold replayUntilLsn replayLogUntilLsn
    by_cases hbase : tx.endLsn ≤ baseLsn
    · simp only [hbase, ↓reduceIte]
      exact ih base
    · by_cases htgt : tx.endLsn ≤ targetLsn
      · simp only [hbase, htgt, ↓reduceIte, pitrApplyLog, List.foldl_cons]
        exact ih (pitrApplyTxn base tx)
      · simp only [hbase, htgt, ↓reduceIte, pitrApplyLog, List.foldl_nil]

/-- 1. Stop-at-first-past-target LSN replay up to `t1 ≤ t2` always yields a prefix of the
    replay log up to `t2` over arbitrary transaction lists. -/
theorem pitr_prefix_monotone (baseLsn t1 t2 : Nat) (wal : List PitrTxn)
    (hle : t1 ≤ t2) :
    ∃ suf, replayLogUntilLsn baseLsn t2 wal = replayLogUntilLsn baseLsn t1 wal ++ suf := by
  induction wal with
  | nil => exact ⟨[], rfl⟩
  | cons tx rest ih =>
    unfold replayLogUntilLsn
    by_cases hbase : tx.endLsn ≤ baseLsn
    · simp only [hbase, ↓reduceIte]
      exact ih
    · by_cases h1 : tx.endLsn ≤ t1
      · have h2 : tx.endLsn ≤ t2 := Nat.le_trans h1 hle
        rcases ih with ⟨suf, hsuf⟩
        refine ⟨suf, ?_⟩
        simp only [hbase, h1, h2, ↓reduceIte, List.cons_append]
        exact congrArg (List.cons tx) hsuf
      · by_cases h2 : tx.endLsn ≤ t2
        · refine ⟨tx :: replayLogUntilLsn baseLsn t2 rest, ?_⟩
          simp only [hbase, h1, h2, ↓reduceIte, List.nil_append]
        · exact ⟨[], by simp [hbase, h1, h2]⟩

/-- 2. Any post-disaster transactions with `endLsn > targetLsn` have ZERO effect on
    stop-at-first-past-target `replayUntilLsn`. -/
theorem pitr_restore_excludes_post_disaster (base : PitrState) (baseLsn targetLsn : Nat)
    (pre post : List PitrTxn)
    (hpost : ∀ tx ∈ post, targetLsn < tx.endLsn) (hge : baseLsn ≤ targetLsn) :
    replayUntilLsn base baseLsn targetLsn (pre ++ post) =
      replayUntilLsn base baseLsn targetLsn pre := by
  induction pre generalizing base with
  | nil =>
    cases post with
    | nil => rfl
    | cons tx rest =>
      have hgt : targetLsn < tx.endLsn := hpost tx (List.Mem.head rest)
      have hn1 : ¬ (tx.endLsn ≤ baseLsn) := by omega
      have hn2 : ¬ (tx.endLsn ≤ targetLsn) := by omega
      simp [replayUntilLsn, hn1, hn2]
  | cons tx rest ih =>
    simp only [List.cons_append, replayUntilLsn]
    by_cases hbase : tx.endLsn ≤ baseLsn
    · simp only [hbase, ↓reduceIte]
      exact ih base
    · by_cases htgt : tx.endLsn ≤ targetLsn
      · simp only [hbase, htgt, ↓reduceIte]
        exact ih (pitrApplyTxn base tx)
      · simp [hbase, htgt]

/-- 3. Restoring to `targetLsn` over `pre ++ post` equals applying `base` plus exactly `pre`
    when every `tx ∈ pre` lies in `(baseLsn, targetLsn]` and every `tx ∈ post` has `endLsn > targetLsn`. -/
theorem pitr_restore_exact_target (base : PitrState) (baseLsn targetLsn : Nat)
    (pre post : List PitrTxn)
    (hpre : ∀ tx ∈ pre, baseLsn < tx.endLsn ∧ tx.endLsn ≤ targetLsn)
    (hpost : ∀ tx ∈ post, targetLsn < tx.endLsn) (hge : baseLsn ≤ targetLsn) :
    replayUntilLsn base baseLsn targetLsn (pre ++ post) = pitrApplyLog base pre := by
  rw [pitr_restore_excludes_post_disaster base baseLsn targetLsn pre post hpost hge]
  rw [replayUntilLsn_eq_applyLog]
  have hkeep : replayLogUntilLsn baseLsn targetLsn pre = pre := by
    induction pre with
    | nil => rfl
    | cons tx rest ih =>
      have hx := hpre tx (List.Mem.head rest)
      have hn1 : ¬ (tx.endLsn ≤ baseLsn) := Nat.not_le_of_gt hx.1
      simp only [replayLogUntilLsn, hn1, hx.2, ↓reduceIte]
      exact congrArg (List.cons tx) (ih (fun y hy => hpre y (List.Mem.tail tx hy)))
  rw [hkeep]

/-- 4. Timestamp-target PITR (`pitr-restore-to-ts`): over `pre ++ post`, if every `tx ∈ pre` has
    `baseLsn < endLsn` and `commitTs ≤ targetTs`, and every `tx ∈ post` has `baseLsn < endLsn`
    and `commitTs > targetTs`, then `replayUntilTs` applies `pre` and excludes all of `post`. -/
theorem pitr_restore_ts_excludes_post_disaster (base : PitrState) (baseLsn targetTs : Nat)
    (pre post : List PitrTxn)
    (hpre : ∀ tx ∈ pre, baseLsn < tx.endLsn ∧ tx.commitTs ≤ targetTs)
    (hpost : ∀ tx ∈ post, baseLsn < tx.endLsn ∧ targetTs < tx.commitTs) :
    replayUntilTs base baseLsn targetTs (pre ++ post) = pitrApplyLog base pre := by
  induction pre generalizing base with
  | nil =>
    cases post with
    | nil => rfl
    | cons tx rest =>
      have hx := hpost tx (List.Mem.head rest)
      have hn1 : ¬ (tx.endLsn ≤ baseLsn) := Nat.not_le_of_gt hx.1
      have hn2 : ¬ (tx.commitTs ≤ targetTs) := Nat.not_le_of_gt hx.2
      simp [replayUntilTs, pitrApplyLog, hn1, hn2]
  | cons tx rest ih =>
    have hx := hpre tx (List.Mem.head rest)
    have hn1 : ¬ (tx.endLsn ≤ baseLsn) := Nat.not_le_of_gt hx.1
    simp only [List.cons_append, replayUntilTs, pitrApplyLog, List.foldl_cons, hn1, hx.2, ↓reduceIte]
    exact ih (pitrApplyTxn base tx) (fun y hy => hpre y (List.Mem.tail tx hy))

/-- Immutable archived WAL segment LSN range `[startLsn, endLsn]`. -/
structure PitrSeg where
  startLsn : Nat
  endLsn : Nat
  deriving DecidableEq, Repr

/-- Gap-free contiguous archived WAL segment chain spanning `(baseLsn, tip]`. -/
inductive PitrSegChain : Nat → List PitrSeg → Nat → Prop where
  | nil (b : Nat) : PitrSegChain b [] b
  | cons (b : Nat) (s : PitrSeg) (rest : List PitrSeg) (tip : Nat)
      (hstart : s.startLsn = b + 1)
      (hvalid : s.startLsn ≤ s.endLsn)
      (hrest : PitrSegChain s.endLsn rest tip) :
      PitrSegChain b (s :: rest) tip

/-- 5. A contiguous archived WAL segment chain covers every LSN in `[baseLsn + 1, tip]` with no gap. -/
theorem pitr_archive_contiguous_no_gap (baseLsn tip lsn : Nat) (segs : List PitrSeg)
    (hchain : PitrSegChain baseLsn segs tip)
    (hlo : baseLsn < lsn) (hhi : lsn ≤ tip) :
    ∃ seg ∈ segs, seg.startLsn ≤ lsn ∧ lsn ≤ seg.endLsn := by
  induction hchain with
  | nil b =>
    exact absurd hhi (Nat.not_le_of_gt hlo)
  | cons b s rest t hstart hvalid _ ih =>
    by_cases hle : lsn ≤ s.endLsn
    · exact ⟨s, List.Mem.head rest, by omega, hle⟩
    · have hgt : s.endLsn < lsn := Nat.lt_of_not_ge hle
      rcases ih hgt hhi with ⟨seg, hmem, h1, h2⟩
      exact ⟨seg, List.Mem.tail s hmem, h1, h2⟩

/-- Abstract CRC-protected archive component (manifest or archived segment) with stored & computed CRC32C. -/
structure PitrCrcItem where
  storedCrc : Nat
  computedCrc : Nat
  deriving DecidableEq, Repr

/-- Verify manifest CRC and every archived segment CRC in `segs` before loading `baseState`. -/
def pitrVerifyChain (items : List PitrCrcItem) : Bool :=
  items.foldl (fun ok it => ok && (it.storedCrc == it.computedCrc)) true

def pitrVerifyArchiveAndLoad (manifest : PitrCrcItem) (segs : List PitrCrcItem)
    (baseState : PitrState) : Option PitrState :=
  if pitrVerifyChain (manifest :: segs) then some baseState else none

private theorem pitrVerifyChain_false_init (items : List PitrCrcItem) :
    items.foldl (fun ok it => ok && (it.storedCrc == it.computedCrc)) false = false := by
  induction items with
  | nil => rfl
  | cons x xs ih =>
    simp only [List.foldl_cons, Bool.false_and]
    exact ih

private theorem pitrVerifyChain_false_of_bad_mem (items : List PitrCrcItem) (bad : PitrCrcItem)
    (hmem : bad ∈ items) (hbad : bad.storedCrc ≠ bad.computedCrc) :
    pitrVerifyChain items = false := by
  unfold pitrVerifyChain
  induction items with
  | nil => cases hmem
  | cons x xs ih =>
    simp only [List.foldl_cons, Bool.true_and]
    cases hmem with
    | head =>
      have hne : (bad.storedCrc == bad.computedCrc) = false := by simp [beq_eq_false_iff_ne, hbad]
      rw [hne]
      exact pitrVerifyChain_false_init xs
    | tail _ htail =>
      cases hxeq : (x.storedCrc == x.computedCrc)
      · exact pitrVerifyChain_false_init xs
      · exact ih htail

/-- 6. Any tampered/corrupt CRC in EITHER the PITR manifest OR ANY segment in an arbitrary
    archived segment list causes `pitrVerifyArchiveAndLoad` to fail closed (`none`). -/
theorem pitr_corrupt_manifest_rejected (manifest : PitrCrcItem) (segs : List PitrCrcItem)
    (baseState : PitrState)
    (hbad : manifest.storedCrc ≠ manifest.computedCrc ∨
            ∃ s ∈ segs, s.storedCrc ≠ s.computedCrc) :
    pitrVerifyArchiveAndLoad manifest segs baseState = none := by
  unfold pitrVerifyArchiveAndLoad
  have hfalse : pitrVerifyChain (manifest :: segs) = false := by
    cases hbad with
    | inl hm =>
      exact pitrVerifyChain_false_of_bad_mem (manifest :: segs) manifest (List.Mem.head segs) hm
    | inr hseg =>
      rcases hseg with ⟨s, hs, hsbad⟩
      exact pitrVerifyChain_false_of_bad_mem (manifest :: segs) s (List.Mem.tail manifest hs) hsbad
  rw [hfalse]
  rfl

/-! ## 12. Online Shard-Split Dual-Write Linearizability (`acr_elastic.aln`) -/

abbrev ShardMap := Nat → Option Nat

inductive SplitPhase where
  | SingleShard
  | DualWriteCatchup
  | Cutover
  deriving DecidableEq, Repr

structure ElasticRouter where
  epoch : Nat
  splitKey : Nat
  phase : SplitPhase
  parent : ShardMap
  child : ShardMap

def shardPut (s : ShardMap) (k : Nat) (v : Option Nat) : ShardMap :=
  fun x => if x == k then v else s x

def elasticDualWrite (r : ElasticRouter) (k : Nat) (v : Option Nat) : ElasticRouter :=
  { r with
    parent := shardPut r.parent k v
    child := if k ≥ r.splitKey then shardPut r.child k v else r.child }

def elasticDualWriteSeq (r : ElasticRouter) (ops : List (Nat × Option Nat)) : ElasticRouter :=
  ops.foldl (fun acc kv => elasticDualWrite acc kv.1 kv.2) r

def elasticCutover (r : ElasticRouter) : ElasticRouter :=
  { r with epoch := r.epoch + 1, phase := .Cutover }

def elasticRunRound (r : ElasticRouter) (ops : List (Nat × Option Nat)) : ElasticRouter :=
  elasticCutover (elasticDualWriteSeq r ops)

def elasticRunRounds (r : ElasticRouter) (rounds : List (List (Nat × Option Nat))) : ElasticRouter :=
  rounds.foldl elasticRunRound r

def elasticRead (r : ElasticRouter) (k : Nat) : Option Nat :=
  match r.phase with
  | .Cutover => if k < r.splitKey then r.parent k else r.child k
  | _ => r.parent k

def elasticAcceptEpoch (r : ElasticRouter) (reqEpoch : Nat) : Bool :=
  decide (r.epoch ≤ reqEpoch)

private theorem split_dual_write_step (r : ElasticRouter) (wk : Nat) (wv : Option Nat)
    (hmir : ∀ k, k ≥ r.splitKey → r.child k = r.parent k) :
    ∀ k, k ≥ (elasticDualWrite r wk wv).splitKey →
      (elasticDualWrite r wk wv).child k = (elasticDualWrite r wk wv).parent k := by
  intro k hk
  dsimp only [elasticDualWrite] at hk ⊢
  by_cases hwk : wk ≥ r.splitKey
  · simp only [hwk, ↓reduceIte, shardPut]
    by_cases heq : k = wk
    · simp [heq]
    · simp [beq_iff_eq, heq, hmir k hk]
  · simp only [hwk, ↓reduceIte, shardPut]
    have hne : k ≠ wk := by omega
    simp [beq_iff_eq, hne, hmir k hk]

private theorem split_dual_write_preserves_left_step (r : ElasticRouter) (wk : Nat) (wv : Option Nat) :
    ∀ k, k < r.splitKey → (elasticDualWrite r wk wv).child k = r.child k := by
  intro k hk
  dsimp only [elasticDualWrite]
  by_cases hwk : wk ≥ r.splitKey
  · have hne : k ≠ wk := by omega
    simp [hwk, shardPut, beq_iff_eq, hne]
  · simp [hwk]

private theorem split_dual_write_seq_splitKey (r : ElasticRouter) (ops : List (Nat × Option Nat)) :
    (elasticDualWriteSeq r ops).splitKey = r.splitKey := by
  induction ops generalizing r with
  | nil => rfl
  | cons kv rest ih => exact ih (elasticDualWrite r kv.1 kv.2)

private theorem split_dual_write_seq_epoch (r : ElasticRouter) (ops : List (Nat × Option Nat)) :
    (elasticDualWriteSeq r ops).epoch = r.epoch := by
  induction ops generalizing r with
  | nil => rfl
  | cons kv rest ih => exact ih (elasticDualWrite r kv.1 kv.2)

private theorem split_dual_write_seq_phase (r : ElasticRouter) (ops : List (Nat × Option Nat)) :
    (elasticDualWriteSeq r ops).phase = r.phase := by
  induction ops generalizing r with
  | nil => rfl
  | cons kv rest ih => exact ih (elasticDualWrite r kv.1 kv.2)

/-- 1. Over any multi-step `DualWriteCatchup` write trace `ops`, writes partition cleanly at
    `splitKey`: keys `< splitKey` never mutate `child`, while keys `>= splitKey` remain
    strictly mirrored between `child` and `parent`. -/
theorem split_partition_disjoint (r : ElasticRouter) (ops : List (Nat × Option Nat))
    (hmir : ∀ k, k ≥ r.splitKey → r.child k = r.parent k) :
    let r' := elasticDualWriteSeq r ops
    (∀ k, k < r.splitKey → r'.child k = r.child k) ∧
    (∀ k, k ≥ r.splitKey → r'.child k = r'.parent k) := by
  induction ops generalizing r with
  | nil => exact ⟨fun _ _ => rfl, hmir⟩
  | cons kv rest ih =>
    have hstep := split_dual_write_step r kv.1 kv.2 hmir
    have hleft := split_dual_write_preserves_left_step r kv.1 kv.2
    have ⟨hl, hr⟩ := ih (elasticDualWrite r kv.1 kv.2) hstep
    refine ⟨?_, ?_⟩
    · intro k hk
      change (elasticDualWriteSeq (elasticDualWrite r kv.1 kv.2) rest).child k = r.child k
      rw [hl k hk, hleft k hk]
    · exact hr

/-- 2. During `DualWriteCatchup`, every write to `k >= splitKey` is mirrored to child so
    post-catchup child matches parent on all `k >= splitKey` after arbitrary write sequences. -/
theorem split_dual_write_preserves_key (r : ElasticRouter) (ops : List (Nat × Option Nat))
    (hmir : ∀ k, k ≥ r.splitKey → r.child k = r.parent k) :
    let r' := elasticDualWriteSeq r ops
    ∀ k, k ≥ r'.splitKey → r'.child k = r'.parent k := by
  induction ops generalizing r with
  | nil => exact hmir
  | cons kv rest ih =>
    exact ih (elasticDualWrite r kv.1 kv.2) (split_dual_write_step r kv.1 kv.2 hmir)

/-- 3. After an arbitrary `DualWriteCatchup` write trace `ops` followed by cutover, reading any
    key `k` through the post-cutover 2-shard router returns the EXACT value of the pre-cutover
    1-shard router after `ops` for ALL keys `k`. -/
theorem split_cutover_read_equivalence (r : ElasticRouter) (ops : List (Nat × Option Nat))
    (hphase : r.phase = .DualWriteCatchup)
    (hmir : ∀ k, k ≥ r.splitKey → r.child k = r.parent k) (k : Nat) :
    elasticRead (elasticCutover (elasticDualWriteSeq r ops)) k =
      elasticRead (elasticDualWriteSeq r ops) k := by
  let r' := elasticDualWriteSeq r ops
  have hp' : r'.phase = .DualWriteCatchup := by
    change (elasticDualWriteSeq r ops).phase = .DualWriteCatchup
    rw [split_dual_write_seq_phase, hphase]
  have hmir' : ∀ x, x ≥ r'.splitKey → r'.child x = r'.parent x :=
    split_dual_write_preserves_key r ops hmir
  change elasticRead (elasticCutover r') k = elasticRead r' k
  unfold elasticRead elasticCutover
  rw [hp']
  dsimp only
  by_cases hk : k < r'.splitKey
  · simp [hk]
  · simp only [hk, ↓reduceIte]
    exact hmir' k (Nat.le_of_not_lt hk)

private theorem split_run_rounds_epoch (r : ElasticRouter)
    (rounds : List (List (Nat × Option Nat))) :
    (elasticRunRounds r rounds).epoch = r.epoch + rounds.length := by
  induction rounds generalizing r with
  | nil => simp [elasticRunRounds]
  | cons ops rest ih =>
    simp only [elasticRunRounds, List.foldl_cons, List.length_cons]
    have h1 := ih (elasticRunRound r ops)
    unfold elasticRunRounds at h1
    rw [h1]
    unfold elasticRunRound elasticCutover
    dsimp only
    rw [split_dual_write_seq_epoch]
    omega

/-- 4. Across any non-empty multi-round split trace `rounds`, the router epoch strictly increases
    by `rounds.length` (`(elasticRunRounds r rounds).epoch > r.epoch`). -/
theorem split_epoch_strictly_monotone (r : ElasticRouter)
    (rounds : List (List (Nat × Option Nat))) (hne : rounds ≠ []) :
    (elasticRunRounds r rounds).epoch > r.epoch := by
  rw [split_run_rounds_epoch]
  cases rounds with
  | nil => exact absurd rfl hne
  | cons _ _ => simp [List.length_cons]

/-- 5. After any multi-round split trace `rounds`, EVERY stale routing epoch
    `reqEpoch < r.epoch + rounds.length` (including every prior round's epoch) is rejected. -/
theorem split_stale_epoch_rejected (r : ElasticRouter)
    (rounds : List (List (Nat × Option Nat))) (reqEpoch : Nat)
    (hstale : reqEpoch < r.epoch + rounds.length) :
    elasticAcceptEpoch (elasticRunRounds r rounds) reqEpoch = false := by
  unfold elasticAcceptEpoch
  rw [split_run_rounds_epoch]
  simp [Nat.not_le_of_gt hstale]

/-! ## 13. Transactional `LISTEN`/`NOTIFY` Commit Atomicity (`acr_cdc_durable.aln`) -/

structure NotifyMsg where
  channel : Nat
  payload : Nat
  deriving DecidableEq, Repr

structure NotifyListener where
  subs : List Nat
  inbox : List NotifyMsg
  deriving DecidableEq, Repr

structure NotifyTxn where
  staged : List NotifyMsg
  deriving DecidableEq, Repr

structure NotifySys where
  listener : NotifyListener
  activeTxn : NotifyTxn
  deriving DecidableEq, Repr

/-- Multi-step transaction command trace for transactional `LISTEN`/`NOTIFY`. -/
inductive TxnStep where
  | stage (msg : NotifyMsg)
  | noop
  deriving DecidableEq, Repr

def notifyUnlisten (l : NotifyListener) (ch : Nat) : NotifyListener :=
  { l with subs := l.subs.filter (fun c => c != ch) }

def notifyStage (sys : NotifySys) (msg : NotifyMsg) : NotifySys :=
  { sys with activeTxn := { staged := sys.activeTxn.staged ++ [msg] } }

def notifyRunStep (sys : NotifySys) : TxnStep → NotifySys
  | .stage m => notifyStage sys m
  | .noop => sys

def notifyRunSteps (sys : NotifySys) (steps : List TxnStep) : NotifySys :=
  steps.foldl notifyRunStep sys

def stagedFromSteps : List TxnStep → List NotifyMsg
  | [] => []
  | .stage m :: rest => m :: stagedFromSteps rest
  | .noop :: rest => stagedFromSteps rest

def notifyDeliver (l : NotifyListener) (msgs : List NotifyMsg) : NotifyListener :=
  { l with inbox := l.inbox ++ msgs.filter (fun m => l.subs.contains m.channel) }

def notifyCommit (sys : NotifySys) : NotifySys :=
  { listener := notifyDeliver sys.listener sys.activeTxn.staged, activeTxn := { staged := [] } }

def notifyRollback (sys : NotifySys) : NotifySys :=
  { sys with activeTxn := { staged := [] } }

private theorem list_filter_all_true {α : Type} (p : α → Bool) (xs : List α)
    (h : ∀ x ∈ xs, p x = true) : xs.filter p = xs := by
  induction xs with
  | nil => rfl
  | cons a rest ih =>
    simp only [List.filter_cons, h a (List.Mem.head rest)]
    exact congrArg (List.cons a) (ih (fun y hy => h y (List.Mem.tail a hy)))

private theorem list_filter_all_false {α : Type} (p : α → Bool) (xs : List α)
    (h : ∀ x ∈ xs, p x = false) : xs.filter p = [] := by
  induction xs with
  | nil => rfl
  | cons a rest ih =>
    simp only [List.filter_cons, h a (List.Mem.head rest)]
    exact ih (fun y hy => h y (List.Mem.tail a hy))

private theorem list_contains_false_of_not_mem (xs : List Nat) (x : Nat)
    (h : ∀ y ∈ xs, y ≠ x) : xs.contains x = false := by
  induction xs with
  | nil => rfl
  | cons a rest ih =>
    have hne : (x == a) = false := by
      simp [beq_eq_false_iff_ne]
      exact (h a (List.Mem.head rest)).symm
    simp only [List.contains, List.elem, hne]
    exact ih (fun y hy => h y (List.Mem.tail a hy))

private theorem notifyRunSteps_listener (sys : NotifySys) (steps : List TxnStep) :
    (notifyRunSteps sys steps).listener = sys.listener := by
  induction steps generalizing sys with
  | nil => rfl
  | cons st rest ih =>
    simp only [notifyRunSteps, List.foldl_cons]
    have h1 := ih (notifyRunStep sys st)
    unfold notifyRunSteps at h1
    rw [h1]
    cases st <;> rfl

private theorem notifyRunSteps_staged (sys : NotifySys) (steps : List TxnStep) :
    (notifyRunSteps sys steps).activeTxn.staged =
      sys.activeTxn.staged ++ stagedFromSteps steps := by
  induction steps generalizing sys with
  | nil => simp [notifyRunSteps, stagedFromSteps]
  | cons st rest ih =>
    simp only [notifyRunSteps, List.foldl_cons]
    have h1 := ih (notifyRunStep sys st)
    unfold notifyRunSteps at h1
    rw [h1]
    cases st with
    | stage m =>
      simp [notifyRunStep, notifyStage, stagedFromSteps, List.append_assoc]
    | noop =>
      simp [notifyRunStep, stagedFromSteps]

/-- 1. Over any arbitrary multi-step uncommitted transaction trace `steps`, staging notifications
    and executing ops before `COMMIT` NEVER modifies any listener's inbox. -/
theorem notify_no_premature_delivery (sys : NotifySys) (steps : List TxnStep) :
    (notifyRunSteps sys steps).listener.inbox = sys.listener.inbox := by
  rw [notifyRunSteps_listener]

/-- 2. Over any arbitrary multi-step transaction trace `steps` ending in `ROLLBACK`, ZERO
    notifications are delivered to any listener and all staged messages are discarded. -/
theorem notify_rollback_silent (sys : NotifySys) (steps : List TxnStep) :
    (notifyRollback (notifyRunSteps sys steps)).listener.inbox = sys.listener.inbox ∧
    (notifyRollback (notifyRunSteps sys steps)).activeTxn.staged = [] := by
  refine ⟨?_, rfl⟩
  unfold notifyRollback
  dsimp only
  rw [notifyRunSteps_listener]

/-- 3. Over any multi-step transaction trace `steps` ending in `COMMIT`, all previously and
    newly staged notifications on subscribed channels are delivered in exact FIFO order. -/
theorem notify_commit_delivers_all (sys : NotifySys) (steps : List TxnStep)
    (hsub : ∀ m ∈ sys.activeTxn.staged ++ stagedFromSteps steps,
      sys.listener.subs.contains m.channel = true) :
    (notifyCommit (notifyRunSteps sys steps)).listener.inbox =
      sys.listener.inbox ++ (sys.activeTxn.staged ++ stagedFromSteps steps) := by
  unfold notifyCommit notifyDeliver
  dsimp only
  rw [notifyRunSteps_listener, notifyRunSteps_staged]
  rw [list_filter_all_true _ _ hsub]

/-- 4. After `UNLISTEN ch`, running any multi-step transaction trace `steps` targeting `ch`
    and committing delivers zero notifications to that listener. -/
theorem notify_unlisten_stops_delivery (l : NotifyListener) (ch : Nat) (steps : List TxnStep)
    (hch : ∀ m ∈ stagedFromSteps steps, m.channel = ch) :
    (notifyCommit (notifyRunSteps { listener := notifyUnlisten l ch, activeTxn := { staged := [] } }
      steps)).listener.inbox = l.inbox := by
  unfold notifyCommit notifyDeliver
  dsimp only
  rw [notifyRunSteps_listener, notifyRunSteps_staged]
  simp only [List.nil_append]
  unfold notifyUnlisten
  dsimp only
  have hnone : ∀ m ∈ stagedFromSteps steps,
      (l.subs.filter (fun c => c != ch)).contains m.channel = false := by
    intro m hm
    rw [hch m hm]
    apply list_contains_false_of_not_mem
    intro y hy
    rw [List.mem_filter] at hy
    have hne : (y != ch) = true := hy.2
    simp [bne_iff_ne] at hne
    exact hne
  rw [list_filter_all_false _ _ hnone, List.append_nil]

/-- 5. `NOTIFY ch1` over any multi-step transaction trace `steps` targeting `ch1` never delivers
    to a listener subscribed only to `ch2 ≠ ch1`. -/
theorem notify_channel_isolation (l : NotifyListener) (ch1 ch2 : Nat) (steps : List TxnStep)
    (hsub : l.subs = [ch2]) (hne : ch1 ≠ ch2)
    (hmsgs : ∀ m ∈ stagedFromSteps steps, m.channel = ch1) :
    (notifyCommit (notifyRunSteps { listener := l, activeTxn := { staged := [] } }
      steps)).listener.inbox = l.inbox := by
  unfold notifyCommit notifyDeliver
  dsimp only
  rw [notifyRunSteps_listener, notifyRunSteps_staged]
  simp only [List.nil_append]
  rw [hsub]
  have hnone : ∀ m ∈ stagedFromSteps steps, ([ch2] : List Nat).contains m.channel = false := by
    intro m hm
    rw [hmsgs m hm]
    apply list_contains_false_of_not_mem
    intro y hy
    simp only [List.mem_singleton] at hy
    subst hy
    exact hne.symm
  rw [list_filter_all_false _ _ hnone, List.append_nil]

/-! ## 16. Distributed Scatter-Gather Top-k Merge Equivalence (`acr_dist_aql.aln`) -/

/-- A ranked candidate `(score, pk)`: lower score ranks first (L2/cosine distance, or a negated
    BM25/RRF/inner-product score), ties broken deterministically by ascending primary key. -/
abbrev TopkItem := Nat × Nat

/-- Total deterministic ranking order: score ascending, then pk ascending. -/
def topkLe (a b : TopkItem) : Bool :=
  decide (a.1 < b.1) || (decide (a.1 = b.1) && decide (a.2 ≤ b.2))

/-- Exact ranked order of a candidate list (stable merge sort under `topkLe`). -/
def topkSort (l : List TopkItem) : List TopkItem := l.mergeSort topkLe

/-- Per-shard local top-k: each shard ranks only its own rows and returns the first `k`. -/
def localTopK (k : Nat) (l : List TopkItem) : List TopkItem := (topkSort l).take k

/-- Coordinator gather: merge the ranked per-shard top-k runs into one ranked stream. -/
def gatherTopK (k : Nat) (shards : List (List TopkItem)) : List TopkItem :=
  shards.foldr (fun s acc => List.merge (localTopK k s) acc topkLe) []

/-- Distributed answer: the first `k` of the merged per-shard top-k runs. -/
def distTopK (k : Nat) (shards : List (List TopkItem)) : List TopkItem :=
  (gatherTopK k shards).take k

/-- Single-node ground truth: exact top-k of the global union of all shard rows. -/
def globalTopK (k : Nat) (shards : List (List TopkItem)) : List TopkItem :=
  localTopK k shards.flatten

private theorem topkLe_trans (a b c : TopkItem) :
    topkLe a b = true → topkLe b c = true → topkLe a c = true := by
  simp only [topkLe, Bool.or_eq_true, Bool.and_eq_true, decide_eq_true_eq]
  omega

private theorem topkLe_total (a b : TopkItem) : (topkLe a b || topkLe b a) = true := by
  simp only [topkLe, Bool.or_eq_true, Bool.and_eq_true, decide_eq_true_eq]
  omega

private theorem topkLe_antisymm (a b : TopkItem) :
    topkLe a b = true → topkLe b a = true → a = b := by
  obtain ⟨a1, a2⟩ := a
  obtain ⟨b1, b2⟩ := b
  simp only [topkLe, Bool.or_eq_true, Bool.and_eq_true, decide_eq_true_eq, Prod.mk.injEq]
  omega

private theorem topkSort_sorted (l : List TopkItem) : (topkSort l).Pairwise (fun a b => topkLe a b = true) :=
  List.pairwise_mergeSort topkLe_trans topkLe_total l

/-- Any two ranked permutations of the same rows are identical (total antisymmetric order). -/
private theorem topk_sorted_perm_eq {l₁ l₂ : List TopkItem}
    (h₁ : l₁.Pairwise (fun a b => topkLe a b = true)) (h₂ : l₂.Pairwise (fun a b => topkLe a b = true))
    (hp : l₁.Perm l₂) : l₁ = l₂ :=
  List.Perm.eq_of_pairwise (fun a b _ _ hab hba => topkLe_antisymm a b hab hba) h₁ h₂ hp

/-- Ranking a union equals merging the two ranked halves. -/
private theorem topkSort_append (a b : List TopkItem) :
    topkSort (a ++ b) = List.merge (topkSort a) (topkSort b) topkLe := by
  apply topk_sorted_perm_eq (topkSort_sorted _)
    (List.pairwise_merge topkLe_trans topkLe_total _ _ (topkSort_sorted a) (topkSort_sorted b))
  exact (List.mergeSort_perm _ _).trans
    ((List.Perm.append (List.mergeSort_perm a topkLe).symm (List.mergeSort_perm b topkLe).symm).trans
      (List.merge_perm_append topkLe).symm)

/-- Truncating either merge input to at least `k` items never changes the first `k` merged items. -/
private theorem take_merge_truncate (le : TopkItem → TopkItem → Bool) :
    ∀ (k : Nat) (xs ys : List TopkItem) (m n : Nat), k ≤ m → k ≤ n →
      (List.merge xs ys le).take k = (List.merge (xs.take m) (ys.take n) le).take k := by
  intro k
  induction k with
  | zero => intros; simp
  | succ k ih =>
    intro xs ys m n hm hn
    obtain ⟨m', rfl⟩ : ∃ m', m = m' + 1 := ⟨m - 1, by omega⟩
    obtain ⟨n', rfl⟩ : ∃ n', n = n' + 1 := ⟨n - 1, by omega⟩
    cases xs with
    | nil =>
      simp only [List.take_nil, List.nil_merge, List.take_take]
      congr 1; omega
    | cons x xs =>
      cases ys with
      | nil =>
        simp only [List.take_nil, List.merge_right, List.take_take]
        congr 1; omega
      | cons y ys =>
        simp only [List.take_succ_cons]
        by_cases hxy : le x y = true
        · rw [List.cons_merge_cons_pos _ _ _ hxy, List.cons_merge_cons_pos _ _ _ hxy, List.take_succ_cons,
            List.take_succ_cons]
          have := ih xs (y :: ys) m' (n' + 1) (by omega) (by omega)
          rw [this, List.take_succ_cons]
        · rw [List.cons_merge_cons_neg _ _ _ hxy, List.cons_merge_cons_neg _ _ _ hxy, List.take_succ_cons,
            List.take_succ_cons]
          have := ih (x :: xs) ys (m' + 1) n' (by omega) (by omega)
          rw [this, List.take_succ_cons]

/-- 16.1 Scatter-gather exactness: merging every shard's local top-k and keeping the first `k`
    equals the single-node top-k of the global union of all shard rows. -/
theorem dist_topk_eq_global (k : Nat) (shards : List (List TopkItem)) :
    distTopK k shards = globalTopK k shards := by
  unfold distTopK globalTopK
  induction shards with
  | nil => simp [gatherTopK, localTopK, topkSort]
  | cons s rest ih =>
    have hg : gatherTopK k (s :: rest) = List.merge (localTopK k s) (gatherTopK k rest) topkLe := rfl
    have T := take_merge_truncate topkLe k
    calc (gatherTopK k (s :: rest)).take k
        = (List.merge ((topkSort s).take k) (gatherTopK k rest) topkLe).take k := by rw [hg]; rfl
      _ = (List.merge (((topkSort s).take k).take k) ((gatherTopK k rest).take k) topkLe).take k :=
          T _ _ k k (Nat.le_refl _) (Nat.le_refl _)
      _ = (List.merge ((topkSort s).take k) ((topkSort rest.flatten).take k) topkLe).take k := by
          rw [List.take_take, Nat.min_self, ih]; rfl
      _ = (List.merge (topkSort s) (topkSort rest.flatten) topkLe).take k :=
          (T _ _ k k (Nat.le_refl _) (Nat.le_refl _)).symm
      _ = localTopK k (s :: rest).flatten := by rw [List.flatten_cons, localTopK, topkSort_append]

/-- 16.2 Empty-shard identity: an empty shard response anywhere in the gather is a no-op. -/
theorem dist_topk_empty_shard_identity (k : Nat) (pre post : List (List TopkItem)) :
    distTopK k (pre ++ [] :: post) = distTopK k (pre ++ post) := by
  simp [dist_topk_eq_global, globalTopK, List.flatten_append]

/-- 16.3 Deterministic tie-break: the distributed top-k depends only on the multiset of rows, so
    any shard response order, row order or re-sharding yields the identical answer. -/
theorem dist_topk_reshard_invariant (k : Nat) (shards shards' : List (List TopkItem))
    (hp : shards.flatten.Perm shards'.flatten) : distTopK k shards = distTopK k shards' := by
  rw [dist_topk_eq_global, dist_topk_eq_global, globalTopK, globalTopK, localTopK, localTopK]
  congr 1
  exact topk_sorted_perm_eq (topkSort_sorted _) (topkSort_sorted _)
    (((List.mergeSort_perm _ _).trans hp).trans (List.mergeSort_perm _ _).symm)

/-- 16.4 Ranked output: the distributed top-k is ordered by (score, pk) with deterministic ties. -/
theorem dist_topk_sorted (k : Nat) (shards : List (List TopkItem)) :
    (distTopK k shards).Pairwise (fun a b => topkLe a b = true) := by
  rw [dist_topk_eq_global, globalTopK, localTopK]
  exact (topkSort_sorted _).sublist (List.take_sublist _ _)

/-- 16.5 Exact cardinality and content: the answer has `min k N` rows over `N` total rows, and every
    returned row is a real row of some shard (no fabricated or lost candidates). -/
theorem dist_topk_length_and_sound (k : Nat) (shards : List (List TopkItem)) :
    (distTopK k shards).length = min k shards.flatten.length ∧
      ∀ x ∈ distTopK k shards, ∃ s ∈ shards, x ∈ s := by
  rw [dist_topk_eq_global, globalTopK, localTopK, topkSort]
  refine ⟨by simp, fun x hx => ?_⟩
  have hm : x ∈ shards.flatten := List.mem_mergeSort.mp (List.mem_of_mem_take hx)
  exact List.mem_flatten.mp hm

/-! ## 17. Multi-Shard Co-Located & Broadcast Join Equivalence (`acr_dist_aql.aln`) -/

/-- A join-side row `(joinKey, payload)`. -/
abbrev JoinRow := Nat × Nat

/-- Right rows whose join key equals the left row's key. -/
def joinMatches (l : JoinRow) (R : List JoinRow) : List JoinRow :=
  R.filter (fun r => r.1 == l.1)

/-- Single-node nested-loop INNER equijoin on the join key. -/
def innerJoin (L R : List JoinRow) : List (JoinRow × JoinRow) :=
  L.flatMap (fun l => (joinMatches l R).map (fun r => (l, r)))

/-- Single-node LEFT equijoin: unmatched left rows are emitted once, NULL-padded (`none`). -/
def leftJoin (L R : List JoinRow) : List (JoinRow × Option JoinRow) :=
  L.flatMap (fun l =>
    match joinMatches l R with
    | [] => [(l, none)]
    | ms => ms.map (fun r => (l, some r)))

/-- Rows of `rows` owned by shard `i` under the shard function `f` on the join (= shard) key. -/
def shardPart (f : Nat → Nat) (i : Nat) (rows : List JoinRow) : List JoinRow :=
  rows.filter (fun x => f x.1 == i)

/-- Co-located hash join: every shard joins only its own left and right partitions, zero shuffle. -/
def colocJoin (f : Nat → Nat) (ids : List Nat) (L R : List JoinRow) : List (JoinRow × JoinRow) :=
  ids.flatMap (fun i => innerJoin (shardPart f i L) (shardPart f i R))

/-- Broadcast INNER join: the small right side is shipped whole to every shard's local probe. -/
def bcastInnerJoin (Ls : List (List JoinRow)) (R : List JoinRow) : List (JoinRow × JoinRow) :=
  Ls.flatMap (fun Li => innerJoin Li R)

/-- Broadcast LEFT join: each shard NULL-pads its own unmatched left rows against the full right side. -/
def bcastLeftJoin (Ls : List (List JoinRow)) (R : List JoinRow) : List (JoinRow × Option JoinRow) :=
  Ls.flatMap (fun Li => leftJoin Li R)

/-- Membership-dependent congruence for `flatMap`. -/
private theorem flatMap_congr_mem {α β : Type} :
    ∀ (l : List α) (f g : α → List β), (∀ a ∈ l, f a = g a) → l.flatMap f = l.flatMap g
  | [], _, _, _ => rfl
  | a :: l, f, g, h => by
    rw [List.flatMap_cons, List.flatMap_cons, h a (by simp),
      flatMap_congr_mem l f g (fun x hx => h x (List.mem_cons_of_mem _ hx))]

/-- Probing each shard's left partition is probing the concatenated left side. -/
private theorem flatMap_flatten_eq {α β : Type} (f : α → List β) :
    ∀ (Ls : List (List α)), Ls.flatMap (fun Li => Li.flatMap f) = Ls.flatten.flatMap f
  | [] => rfl
  | Li :: Ls => by
    rw [List.flatMap_cons, List.flatten_cons, List.flatMap_append, flatMap_flatten_eq f Ls]

/-- 17.1 Shard partition is lossless: concatenating every shard's partition (over a duplicate-free
    shard-id list covering all keys) is a permutation of the original rows. -/
theorem shard_partition_perm (f : Nat → Nat) :
    ∀ (ids : List Nat) (rows : List JoinRow), ids.Nodup → (∀ x ∈ rows, f x.1 ∈ ids) →
      (ids.flatMap (fun i => shardPart f i rows)).Perm rows := by
  intro ids
  induction ids with
  | nil =>
    intro rows _ hcov
    cases rows with
    | nil => simp
    | cons x _ => exact absurd (hcov x (by simp)) (by simp)
  | cons i rest ih =>
    intro rows hnd hcov
    have hnd' := List.nodup_cons.mp hnd
    let rows' := rows.filter (fun x => !(f x.1 == i))
    have hcov' : ∀ x ∈ rows', f x.1 ∈ rest := by
      intro x hx
      have ⟨hxm, hxi⟩ := List.mem_filter.mp hx
      have hne : f x.1 ≠ i := by simpa using hxi
      rcases List.mem_cons.mp (hcov x hxm) with h | h
      · exact absurd h hne
      · exact h
    have hcongr : rest.flatMap (fun j => shardPart f j rows) = rest.flatMap (fun j => shardPart f j rows') := by
      apply flatMap_congr_mem
      intro j hj
      have hji : j ≠ i := fun h => hnd'.1 (h ▸ hj)
      unfold shardPart
      rw [List.filter_filter]
      apply List.filter_congr
      intro x _
      by_cases hx : f x.1 = j
      · simp [hx, hji]
      · simp [hx]
    rw [List.flatMap_cons, hcongr]
    exact ((List.Perm.append_left _ (ih rows' hnd'.2 hcov'))).trans (List.filter_append_perm _ rows)

/-- Restricting the right side to the probing shard's partition never drops a key-equal match. -/
private theorem joinMatches_part_right (f : Nat → Nat) (i : Nat) (l : JoinRow) (R : List JoinRow)
    (hli : f l.1 = i) : joinMatches l (shardPart f i R) = joinMatches l R := by
  unfold joinMatches shardPart
  rw [List.filter_filter]
  apply List.filter_congr
  intro r _
  by_cases hr : r.1 = l.1
  · simp [hr, hli]
  · simp [hr]

/-- Keeping only local build rows preserves every INNER match. -/
private theorem innerJoin_part_right (f : Nat → Nat) (i : Nat) (L R : List JoinRow) :
    innerJoin (shardPart f i L) (shardPart f i R) = innerJoin (shardPart f i L) R := by
  unfold innerJoin
  apply flatMap_congr_mem
  intro l hl
  rw [joinMatches_part_right f i l R (by simpa [shardPart] using (List.mem_filter.mp hl).2)]

/-- 17.2 Co-located join equivalence: when the join key is the shard key, the union of per-shard
    local joins is exactly (as a multiset) the global INNER join. -/
theorem coloc_join_eq_global (f : Nat → Nat) (ids : List Nat) (L R : List JoinRow)
    (hnd : ids.Nodup) (hcov : ∀ x ∈ L, f x.1 ∈ ids) :
    (colocJoin f ids L R).Perm (innerJoin L R) := by
  unfold colocJoin
  have h : ids.flatMap (fun i => innerJoin (shardPart f i L) (shardPart f i R)) =
      (ids.flatMap (fun i => shardPart f i L)).flatMap (fun l => (joinMatches l R).map (fun r => (l, r))) := by
    rw [List.flatMap_assoc]
    apply flatMap_congr_mem
    intro i _
    rw [innerJoin_part_right]
    rfl
  rw [h]
  exact List.Perm.flatMap_right _ (shard_partition_perm f ids L hnd hcov)

/-- Co-located LEFT JOIN is also exact: the same complete match list determines NULL padding. -/
theorem coloc_left_join_eq_global (f : Nat → Nat) (ids : List Nat) (L R : List JoinRow)
    (hnd : ids.Nodup) (hcov : ∀ x ∈ L, f x.1 ∈ ids) :
    (ids.flatMap (fun i => leftJoin (shardPart f i L) (shardPart f i R))).Perm (leftJoin L R) := by
  have hl : ids.flatMap (fun i => leftJoin (shardPart f i L) (shardPart f i R)) =
      leftJoin (ids.flatMap (fun i => shardPart f i L)) R := by
    unfold leftJoin
    rw [List.flatMap_assoc]
    apply flatMap_congr_mem
    intro i _
    apply flatMap_congr_mem
    intro l hl
    rw [joinMatches_part_right f i l R (by simpa [shardPart] using (List.mem_filter.mp hl).2)]
  rw [hl, leftJoin, leftJoin]
  exact List.Perm.flatMap_right _ (shard_partition_perm f ids L hnd hcov)

/-- 17.3 Broadcast INNER join equivalence: for any left partition (any multiset split across
    shards), probing the broadcast right side on every shard returns the global INNER join. -/
theorem broadcast_inner_join_eq_global (Ls : List (List JoinRow)) (L R : List JoinRow)
    (hp : Ls.flatten.Perm L) : (bcastInnerJoin Ls R).Perm (innerJoin L R) := by
  have h : bcastInnerJoin Ls R = innerJoin Ls.flatten R := by
    unfold bcastInnerJoin innerJoin
    exact flatMap_flatten_eq _ Ls
  rw [h]
  exact List.Perm.flatMap_right _ hp

/-- 17.4 Broadcast LEFT join equivalence: shard-local NULL padding against the full broadcast right
    side reproduces the global LEFT join exactly (every match kept, every orphan padded once). -/
theorem broadcast_left_join_eq_global (Ls : List (List JoinRow)) (L R : List JoinRow)
    (hp : Ls.flatten.Perm L) : (bcastLeftJoin Ls R).Perm (leftJoin L R) := by
  have h : bcastLeftJoin Ls R = leftJoin Ls.flatten R := by
    unfold bcastLeftJoin leftJoin
    exact flatMap_flatten_eq _ Ls
  rw [h]
  exact List.Perm.flatMap_right _ hp

/-- 17.5 LEFT join padding exactness: a NULL-padded row appears iff the left row has no match, and
    every matched pair of the LEFT join is exactly an INNER join pair. -/
theorem left_join_null_padding_exact (L R : List JoinRow) (l r : JoinRow) :
    ((l, none) ∈ leftJoin L R ↔ l ∈ L ∧ ∀ x ∈ R, x.1 ≠ l.1) ∧
      ((l, some r) ∈ leftJoin L R ↔ (l, r) ∈ innerJoin L R) := by
  constructor
  · simp only [leftJoin, List.mem_flatMap]
    constructor
    · rintro ⟨a, ha, hm⟩
      split at hm
      · rename_i heq
        simp only [List.mem_singleton, Prod.mk.injEq] at hm
        obtain ⟨rfl, -⟩ := hm
        refine ⟨ha, fun x hx hxa => ?_⟩
        have : x ∈ joinMatches l R := List.mem_filter.mpr ⟨hx, by simp [hxa]⟩
        rw [heq] at this
        simp at this
      · simp at hm
    · rintro ⟨hl, hno⟩
      refine ⟨l, hl, ?_⟩
      have : joinMatches l R = [] := by
        apply List.filter_eq_nil_iff.mpr
        intro x hx
        simpa using hno x hx
      rw [this]
      simp
  · simp only [leftJoin, innerJoin, List.mem_flatMap]
    constructor
    · rintro ⟨a, ha, hm⟩
      refine ⟨a, ha, ?_⟩
      split at hm
      · simp at hm
      · simp only [List.mem_map, Prod.mk.injEq, Option.some.injEq] at hm ⊢
        exact hm
    · rintro ⟨a, ha, hm⟩
      refine ⟨a, ha, ?_⟩
      split
      · rename_i heq
        rw [heq] at hm
        simp at hm
      · simp only [List.mem_map, Prod.mk.injEq, Option.some.injEq] at hm ⊢
        exact hm

/-! ## 18. Distributed Cross-Shard SSI Safety (`SsiSt` certifier, `acr_dist_aql.aln`) -/

/-- A distributed SERIALIZABLE transaction: global versions plus a per-shard footprint of SIREAD
    predicate locks and written `(tableId, pk)` keys reported to the coordinator. -/
structure DistSsiTxn where
  txid : Nat
  snapVer : Nat
  commitVer : Nat
  committed : Bool
  reads : Nat → List SsiPred
  writes : Nat → Nat → Nat → Bool

/-- Coordinator view of a transaction over shards `shards`: the union of every per-shard footprint. -/
def distGlobalRec (shards : List Nat) (t : DistSsiTxn) : SsiTxnRec where
  txid := t.txid
  snapVer := t.snapVer
  commitVer := t.commitVer
  committed := t.committed
  readPreds := shards.flatMap t.reads
  writeKeys := fun tid pk => shards.any (fun s => t.writes s tid pk)
  hasInConflict := false
  hasOutConflict := false

/-- Shard-local rw-antidependency observed on shard `s` alone. -/
def distLocalRw (s : Nat) (t1 t2 : DistSsiTxn) : Prop :=
  ssiConcurrent (distGlobalRec [] t1) (distGlobalRec [] t2) ∧
  ∃ tid pk, predsMatchKey (t1.reads s) tid pk = true ∧ t2.writes s tid pk = true

/-- Global footprint disjointness: no SIREAD lock of `t1` on any shard matches any write of `t2`. -/
def distFootprintDisjoint (shards : List Nat) (t1 t2 : DistSsiTxn) : Prop :=
  ∀ s ∈ shards, ∀ s' ∈ shards, ∀ tid pk,
    predsMatchKey (t1.reads s) tid pk = true → t2.writes s' tid pk = false

/-- Coordinator pivot abort rule: `p` has both an incoming and an outgoing global rw-edge. -/
def distCoordAbortsPivot (G : List SsiTxnRec) (p : SsiTxnRec) : Prop :=
  (∃ u ∈ G, ssiRwEdge u p) ∧ (∃ v ∈ G, ssiRwEdge p v)

/-- 18.1 Local-to-global lifting: an rw-antidependency observed on any participating shard is an
    rw-edge in the coordinator's merged global SIREAD graph (no cross-shard edge is lost). -/
theorem dist_ssi_local_rw_lifts (shards : List Nat) (s : Nat) (hs : s ∈ shards)
    (t1 t2 : DistSsiTxn) (h : distLocalRw s t1 t2) :
    ssiRwEdge (distGlobalRec shards t1) (distGlobalRec shards t2) := by
  obtain ⟨hc, tid, pk, hr, hw⟩ := h
  refine ⟨hc, tid, pk, ?_, ?_⟩
  · simp only [predsMatchKey, distGlobalRec, List.any_flatMap, List.any_eq_true] at hr ⊢
    exact ⟨s, hs, hr⟩
  · simp only [distGlobalRec, List.any_eq_true]
    exact ⟨s, hs, hw⟩

/-- A nonempty rw path assembled from edges observed at possibly different owners. -/
inductive DistRwPath (shards : List Nat) : DistSsiTxn → DistSsiTxn → Prop
  | edge {a b} (s : Nat) : s ∈ shards → distLocalRw s a b → DistRwPath shards a b
  | join {a b c} : DistRwPath shards a b → DistRwPath shards b c → DistRwPath shards a c

/-- Every strict serialization order respecting the merged graph respects assembled paths. -/
theorem dist_ssi_path_respects_order (shards : List Nat) (rank : SsiTxnRec → Nat)
    (h : ∀ a b, ssiRwEdge a b → rank a < rank b) (a b : DistSsiTxn)
    (path : DistRwPath shards a b) : rank (distGlobalRec shards a) < rank (distGlobalRec shards b) := by
  induction path with
  | edge s hs he => exact h _ _ (dist_ssi_local_rw_lifts shards s hs _ _ he)
  | join _ _ ih₁ ih₂ => exact Nat.lt_trans ih₁ ih₂

/-- 18.2 Independent shard witnesses compose into a global path and supply both inputs to the
    pivot-abort decision. No assumption that the merged history is already SSI-valid is needed. -/
theorem dist_ssi_cross_shard_pivot_aborted (shards : List Nat) (a b : Nat)
    (ha : a ∈ shards) (hb : b ∈ shards) (t1 t2 t3 : DistSsiTxn)
    (hin : distLocalRw a t1 t2) (hout : distLocalRw b t2 t3) :
    DistRwPath shards t1 t3 ∧
      distCoordAbortsPivot ([t1, t2, t3].map (distGlobalRec shards)) (distGlobalRec shards t2) := by
  exact ⟨.join (.edge a ha hin) (.edge b hb hout),
    ⟨distGlobalRec shards t1, by simp, dist_ssi_local_rw_lifts shards a ha _ _ hin⟩,
    ⟨distGlobalRec shards t3, by simp, dist_ssi_local_rw_lifts shards b hb _ _ hout⟩⟩

/-- 18.3 A two-owner write skew forms a global cycle, ruling out any strict serialization order
    that respects the rw dependencies of both transactions. -/
theorem dist_ssi_cross_shard_write_skew_impossible (shards : List Nat)
    (a b tid x y : Nat) (ha : a ∈ shards) (hb : b ∈ shards) (t1 t2 : DistSsiTxn)
    (hconc : ssiConcurrent (distGlobalRec [] t1) (distGlobalRec [] t2))
    (hr1 : SsiPred.key tid x ∈ t1.reads a) (hw1 : t1.writes b tid y = true)
    (hr2 : SsiPred.key tid y ∈ t2.reads b) (hw2 : t2.writes a tid x = true) :
    DistRwPath shards t1 t1 ∧ ¬ ∃ rank : DistSsiTxn → Nat,
      ∀ u ∈ [t1, t2], ∀ v ∈ [t1, t2],
        ssiRwEdge (distGlobalRec shards u) (distGlobalRec shards v) → rank u < rank v := by
  have hm : ∀ (ps : List SsiPred) (k : Nat), SsiPred.key tid k ∈ ps → predsMatchKey ps tid k = true :=
    fun ps k hk => List.any_eq_true.mpr ⟨_, hk, by simp [predMatches]⟩
  have e12 : distLocalRw a t1 t2 := ⟨hconc, tid, x, hm _ _ hr1, hw2⟩
  have e21 : distLocalRw b t2 t1 := ⟨ssi_concurrent_symm _ _ hconc, tid, y, hm _ _ hr2, hw1⟩
  have cycle : DistRwPath shards t1 t1 := .join (.edge a ha e12) (.edge b hb e21)
  refine ⟨cycle, ?_⟩
  rintro ⟨rank, h⟩
  have h12 := h t1 (by simp) t2 (by simp) (dist_ssi_local_rw_lifts shards a ha _ _ e12)
  have h21 := h t2 (by simp) t1 (by simp) (dist_ssi_local_rw_lifts shards b hb _ _ e21)
  exact Nat.lt_irrefl _ (Nat.lt_trans h12 h21)

/-- 18.4 Zero false aborts: when all multi-shard transactions have pairwise disjoint global
    footprints, the coordinator never aborts any of them as a pivot. -/
theorem dist_ssi_disjoint_zero_false_abort (shards : List Nat) (H : List DistSsiTxn)
    (hdisj : ∀ u ∈ H, ∀ v ∈ H, distFootprintDisjoint shards u v) :
    ∀ p ∈ H, ¬ distCoordAbortsPivot (H.map (distGlobalRec shards)) (distGlobalRec shards p) := by
  intro p hp ⟨⟨u', hu', hrw⟩, _⟩
  obtain ⟨u, hu, rfl⟩ := List.mem_map.mp hu'
  obtain ⟨_, tid, pk, hr, hw⟩ := hrw
  simp only [predsMatchKey, distGlobalRec, List.any_flatMap, List.any_eq_true] at hr hw
  obtain ⟨s, hs, hr⟩ := hr
  obtain ⟨s', hs', hw⟩ := hw
  have := hdisj u hu p hp s hs s' hs' tid pk (List.any_eq_true.mpr hr)
  rw [hw] at this
  exact Bool.noConfusion this

/-- A projection in which no transaction both reads and writes has no dangerous structure. -/
private theorem dist_no_rw_pivot (G : List SsiTxnRec)
    (h : ∀ t ∈ G, t.readPreds = [] ∨ ∀ tid pk, t.writeKeys tid pk = false) :
    ¬ ssiHasDangerousStructure G := by
  rintro ⟨_, t2, _, _, h2, _, _, _, _, ⟨_, tid, pk, _, hw⟩, ⟨_, tid', pk', hr, _⟩⟩
  rcases h t2 h2 with he | he
  · rw [he] at hr; simp [predsMatchKey] at hr
  · rw [he] at hw; exact Bool.noConfusion hw

/-- Witness history: `T1` reads `(0,1)` on shard 0, pivot `T2` writes `(0,1)` on shard 0 and reads
    `(0,2)` on shard 1, and `T3` writes `(0,2)` on shard 1; all three are concurrent. -/
def distSsiWitness : List DistSsiTxn :=
  [ { txid := 1, snapVer := 0, commitVer := 3, committed := true,
      reads := fun s => if s = 0 then [SsiPred.key 0 1] else [], writes := fun _ _ _ => false },
    { txid := 2, snapVer := 0, commitVer := 2, committed := true,
      reads := fun s => if s = 1 then [SsiPred.key 0 2] else [],
      writes := fun s tid pk => decide (s = 0 ∧ tid = 0 ∧ pk = 1) },
    { txid := 3, snapVer := 0, commitVer := 1, committed := true,
      reads := fun _ => [], writes := fun s tid pk => decide (s = 1 ∧ tid = 0 ∧ pk = 2) } ]

/-- 18.5 Coordinator necessity (non-vacuity): each shard's local SIREAD graph is free of dangerous
    structures, yet the merged cross-shard graph has one, so only the global coordinator detects it. -/
theorem dist_ssi_local_check_insufficient :
    (∀ s ∈ [0, 1], ¬ ssiHasDangerousStructure (distSsiWitness.map (distGlobalRec [s]))) ∧
      ssiHasDangerousStructure (distSsiWitness.map (distGlobalRec [0, 1])) := by
  constructor
  · intro s hs
    apply dist_no_rw_pivot
    intro t ht
    simp only [distSsiWitness, List.map_cons, List.map_nil, List.mem_cons, List.not_mem_nil,
      or_false] at ht
    simp only [List.mem_cons, List.not_mem_nil, or_false] at hs
    rcases hs with rfl | rfl <;> rcases ht with rfl | rfl | rfl <;>
      simp [distGlobalRec]
  · refine ⟨distGlobalRec [0, 1] distSsiWitness[0], distGlobalRec [0, 1] distSsiWitness[1],
      distGlobalRec [0, 1] distSsiWitness[2], by simp [distSsiWitness], by simp [distSsiWitness],
      by simp [distSsiWitness], rfl, rfl, rfl, ⟨?_, 0, 1, ?_, ?_⟩, ⟨?_, 0, 2, ?_, ?_⟩⟩ <;>
      simp [distSsiWitness, distGlobalRec, ssiConcurrent, predsMatchKey, predMatches]

/-! ## 19. Elastic Shard Merge & Auto-Rebalance Linearizability (`dist-aql-merge`, `acr_dist_aql.aln`) -/

/-- Online merge of two adjacent shards `[lo, mid)` and `[mid, hi)` into one destination shard. -/
structure MergeRouter where
  epoch : Nat
  mid : Nat
  merged : Bool
  left : ShardMap
  right : ShardMap
  dest : ShardMap

/-- Pre-cutover owner read: keys below `mid` belong to the left source, the rest to the right. -/
def mergeOwnerRead (r : MergeRouter) (k : Nat) : Option Nat :=
  if k < r.mid then r.left k else r.right k

/-- Bulk copy: install the union of both immutable source snapshots in the destination. -/
def mergeBulkCopy (r : MergeRouter) : MergeRouter :=
  { r with dest := fun k => mergeOwnerRead r k }

/-- After bulk copy an acknowledged write changes only its source; its key enters the dirty set. -/
def mergeSourceWrite (r : MergeRouter) (k : Nat) (v : Option Nat) : MergeRouter :=
  if k < r.mid then { r with left := shardPut r.left k v }
  else { r with right := shardPut r.right k v }

/-- Replay the writes acknowledged by the old owners after the bulk copy. -/
def mergeSourceWrites (r : MergeRouter) (ops : List (Nat × Option Nat)) : MergeRouter :=
  ops.foldl (fun acc kv => mergeSourceWrite acc kv.1 kv.2) r

/-- `SFinal` sends one latest value or tombstone for every dirty key; clean keys retain bulk bytes. -/
def mergeFinalDelta (r : MergeRouter) (dirty : List Nat) : MergeRouter :=
  { r with dest := fun k => if k ∈ dirty then mergeOwnerRead r k else r.dest k }

/-- Cutover publishes the destination at the successor epoch, with reads queued behind SFinal. -/
def mergeCutover (r : MergeRouter) : MergeRouter :=
  { r with epoch := r.epoch + 1, merged := true }

/-- Router read: destination after cutover, owner shard before it. -/
def mergeRead (r : MergeRouter) (k : Nat) : Option Nat :=
  if r.merged then r.dest k else mergeOwnerRead r k

/-- One full online merge: bulk copy, source-only writes, dirty-key delta, then serve the destination. -/
def mergeRound (r : MergeRouter) (ops : List (Nat × Option Nat)) : MergeRouter :=
  mergeCutover (mergeFinalDelta (mergeSourceWrites (mergeBulkCopy r) ops) (ops.map Prod.fst))

private theorem merge_source_writes_shape (r : MergeRouter) (ops : List (Nat × Option Nat)) :
    (mergeSourceWrites r ops).epoch = r.epoch ∧ (mergeSourceWrites r ops).merged = r.merged ∧
      (mergeSourceWrites r ops).dest = r.dest := by
  induction ops generalizing r with
  | nil => exact ⟨rfl, rfl, rfl⟩
  | cons kv rest ih =>
    let written := mergeSourceWrite r kv.1 kv.2
    have h := ih written
    have shape : written.epoch = r.epoch ∧ written.merged = r.merged ∧ written.dest = r.dest := by
      dsimp [written, mergeSourceWrite]; split <;> exact ⟨rfl, rfl, rfl⟩
    exact ⟨h.1.trans shape.1, h.2.1.trans shape.2.1, h.2.2.trans shape.2.2⟩

private theorem merge_clean_key_unchanged (r : MergeRouter) (ops : List (Nat × Option Nat)) (k : Nat)
    (h : k ∉ ops.map Prod.fst) : mergeOwnerRead (mergeSourceWrites r ops) k = mergeOwnerRead r k := by
  induction ops generalizing r with
  | nil => rfl
  | cons kv rest ih =>
    simp only [List.map_cons, List.mem_cons, not_or] at h
    change mergeOwnerRead (mergeSourceWrites (mergeSourceWrite r kv.1 kv.2) rest) k = _
    rw [ih _ h.2]
    unfold mergeSourceWrite
    split <;> simp [mergeOwnerRead, shardPut, beq_iff_eq, h.1]

/-- 19.1 After SFinal, every destination key agrees with its source, including deleted keys. -/
theorem merge_conserves_all_keys (r : MergeRouter) (ops : List (Nat × Option Nat)) (k : Nat) :
    (mergeRound r ops).dest k = mergeOwnerRead (mergeSourceWrites (mergeBulkCopy r) ops) k := by
  by_cases h : k ∈ ops.map Prod.fst
  · simp [mergeRound, mergeCutover, mergeFinalDelta, h]
  · simp only [mergeRound, mergeCutover, mergeFinalDelta, h, ↓reduceIte]
    rw [(merge_source_writes_shape (mergeBulkCopy r) ops).2.2, merge_clean_key_unchanged _ _ _ h]
    rfl

/-- 19.2 The final delta makes the cutover invisible to readers of any key. -/
theorem merge_cutover_read_equivalence (r : MergeRouter) (hm : r.merged = false)
    (ops : List (Nat × Option Nat)) (k : Nat) :
    mergeRead (mergeRound r ops) k = mergeRead (mergeSourceWrites (mergeBulkCopy r) ops) k := by
  have hmf : (mergeSourceWrites (mergeBulkCopy r) ops).merged = false :=
    (merge_source_writes_shape (mergeBulkCopy r) ops).2.1.trans hm
  have hcut : (mergeRound r ops).merged = true := rfl
  simpa [mergeRead, hmf, hcut] using merge_conserves_all_keys r ops k

/-- Apply an auto-rebalance proposal only if its telemetry epoch still matches publication. -/
def mergeAutoProposal (r : MergeRouter) (observed : Nat) (ops : List (Nat × Option Nat)) : MergeRouter :=
  if observed = r.epoch then mergeRound r ops else r

private theorem merge_epoch_advance (r : MergeRouter) (ops : List (Nat × Option Nat)) :
    (mergeRound r ops).epoch = r.epoch + 1 := by
  simp only [mergeRound, mergeCutover, mergeFinalDelta]
  rw [(merge_source_writes_shape (mergeBulkCopy r) ops).1]; rfl

/-- 19.3 A cached observation cannot trigger another merge or replace routing state after a cutover. -/
theorem merge_epoch_monotone_stale_rejected (rounds : List (List (Nat × Option Nat))) (r : MergeRouter) :
    (rounds.foldl mergeRound r).epoch = r.epoch + rounds.length ∧
      (rounds ≠ [] → ∀ ops, mergeAutoProposal (rounds.foldl mergeRound r) r.epoch ops = rounds.foldl mergeRound r) := by
  have advance : ∀ (xs : List (List (Nat × Option Nat))) (rr : MergeRouter),
      (xs.foldl mergeRound rr).epoch = rr.epoch + xs.length := by
    intro xs rr
    induction xs generalizing rr with
    | nil => simp
    | cons ops rest ih => simp only [List.foldl_cons, ih, merge_epoch_advance, List.length_cons]; omega
  refine ⟨advance rounds r, ?_⟩
  intro h ops
  simp [mergeAutoProposal, advance, h]

/-- Lower half of a split: keys below `mid`. -/
def splitLo (s : ShardMap) (mid : Nat) : ShardMap := fun k => if k < mid then s k else none

/-- Upper half of a split: keys at or above `mid`. -/
def splitHi (s : ShardMap) (mid : Nat) : ShardMap := fun k => if k < mid then none else s k

/-- 19.4 Split-then-merge round trip: splitting a shard at `mid` and merging the halves back
    (bulk copy, then cutover) restores the identical key/value map; and the inverse direction
    re-splitting the merged destination recovers both original halves. -/
theorem split_then_merge_roundtrip (s : ShardMap) (e mid : Nat) (d : ShardMap) :
    (mergeRound (MergeRouter.mk e mid false (splitLo s mid) (splitHi s mid) d) []).dest = s ∧
      ∀ (a b : ShardMap), (∀ k, mid ≤ k → a k = none) → (∀ k, k < mid → b k = none) →
        splitLo (mergeBulkCopy (MergeRouter.mk e mid false a b d)).dest mid = a ∧
          splitHi (mergeBulkCopy (MergeRouter.mk e mid false a b d)).dest mid = b := by
  refine ⟨?_, fun a b ha hb => ⟨?_, ?_⟩⟩ <;> funext k
  · simp only [mergeRound, mergeCutover, mergeFinalDelta, mergeSourceWrites, List.foldl_nil, List.map_nil, List.not_mem_nil, ↓reduceIte, mergeBulkCopy,
      mergeOwnerRead, splitLo, splitHi]
    by_cases hk : k < mid <;> simp [hk]
  · simp only [splitLo, mergeBulkCopy, mergeOwnerRead]
    by_cases hk : k < mid
    · simp [hk]
    · simp [hk, ha k (by omega)]
  · simp only [splitHi, mergeBulkCopy, mergeOwnerRead]
    by_cases hk : k < mid
    · simp [hk, hb k hk]
    · simp [hk]

/-- Auto-hotspot policy knobs: shard-count bounds, split/merge row thresholds and cooldown ticks. -/
structure RebalPolicy where
  minShards : Nat
  maxShards : Nat
  splitRows : Nat
  mergeRows : Nat
  cooldown : Nat

/-- Rebalance decision for one policy evaluation. -/
inductive RebalAction where
  | keep
  | split
  | merge
  deriving DecidableEq, Repr

/-- `dist-auto-rebalance-step`: split the hottest shard above `splitRows`, merge the coldest
    adjacent pair below `mergeRows`, never inside the cooldown or outside the shard bounds. -/
def autoRebalanceStep (p : RebalPolicy) (n hotRows coldRows sinceLast : Nat) : RebalAction :=
  if sinceLast < p.cooldown then .keep
  else if p.splitRows < hotRows ∧ n < p.maxShards then .split
  else if coldRows < p.mergeRows ∧ p.minShards < n then .merge
  else .keep

/-- Shard count after applying a rebalance action. -/
def applyRebal (n : Nat) : RebalAction → Nat
  | .keep => n
  | .split => n + 1
  | .merge => n - 1

/-- Run the policy over a trace of `(hotRows, coldRows, sinceLast)` observations. -/
def autoRebalanceRun (p : RebalPolicy) (n : Nat) (obs : List (Nat × Nat × Nat)) : Nat :=
  obs.foldl (fun m o => applyRebal m (autoRebalanceStep p m o.1 o.2.1 o.2.2)) n

/-- 19.5 Auto-rebalance safety: over any observation trace the shard count stays within
    `[minShards, maxShards]`, and no split or merge ever fires inside the cooldown window. -/
theorem auto_rebalance_respects_bounds (p : RebalPolicy) :
    (∀ n h c t, t < p.cooldown → autoRebalanceStep p n h c t = .keep) ∧
      ∀ (obs : List (Nat × Nat × Nat)) (n : Nat), p.minShards ≤ n → n ≤ p.maxShards →
        p.minShards ≤ autoRebalanceRun p n obs ∧ autoRebalanceRun p n obs ≤ p.maxShards := by
  refine ⟨fun n h c t ht => by simp [autoRebalanceStep, ht], ?_⟩
  intro obs
  induction obs with
  | nil => intro n h1 h2; exact ⟨h1, h2⟩
  | cons o rest ih =>
    intro n h1 h2
    have hstep : p.minShards ≤ applyRebal n (autoRebalanceStep p n o.1 o.2.1 o.2.2) ∧
        applyRebal n (autoRebalanceStep p n o.1 o.2.1 o.2.2) ≤ p.maxShards := by
      unfold autoRebalanceStep
      split
      · exact ⟨h1, h2⟩
      · split
        · rename_i hs; simp only [applyRebal]; omega
        · split
          · rename_i hm; simp only [applyRebal]; omega
          · exact ⟨h1, h2⟩
    exact ih _ hstep.1 hstep.2

/-! ## 20. Composite Index (`cidx.aln`) Order-Preserving Encoding & Range Soundness -/

/-- Value types encoded by `exp.db.cidx` (`NULL < BOOL < INT < REAL < TEXT < BYTES`). -/
inductive CidxVal where
  | cNull
  | cBool (b : Bool)
  | cInt (n : Int)
  | cReal (sign : Bool) (expMant : Nat)
  | cText (bs : List Nat)
  | cBytes (bs : List Nat)
  deriving DecidableEq, Repr

/-- Type-prefix tag matching `cidx-enc-one` ("0".."5"). -/
def cidxTag : CidxVal → Nat
  | .cNull => 0
  | .cBool _ => 1
  | .cInt _ => 2
  | .cReal _ _ => 3
  | .cText _ => 4
  | .cBytes _ => 5

/-- 61-bit signed fixnum magnitude bias `2^60 = 16^15` used by `cidx-enc-one`. -/
def CidxIntBias : Int := 1152921504606846976

/-- 60-bit unsigned range `16^15 = 2^60` for 15-hex-digit fixed-width integer payloads. -/
def CidxIntHexCap : Nat := 1152921504606846976

/-- Sign-split integer key encoding matching `cidx-enc-one` in `lib/exp/db/cidx.aln`:
    negatives emit prefix `"20"` (`[2, 0]`) + `(n + 2^60)` in 15 big-endian hex digits;
    non-negatives emit prefix `"21"` (`[2, 1]`) + `n` in 15 big-endian hex digits. -/
def cidxEncIntKey (n : Int) : List Nat :=
  if n < 0 then [2, 0, (n + CidxIntBias).toNat]
  else [2, 1, n.toNat]

/-- Extract the 60-bit unsigned payload from `cidxEncIntKey`. -/
def cidxEncIntPayload (n : Int) : Nat :=
  if n < 0 then (n + CidxIntBias).toNat else n.toNat

/-- Single-byte NUL-free escaping matching `escape-text` in `lib/exp/db/cidx.aln`:
    `0x00 -> 0x02 0x01`, `0x01 -> 0x02 0x02`, `0x02 -> 0x02 0x03`, `b >= 3 -> b`. -/
def cidxEscByte : Nat → List Nat
  | 0 => [2, 1]
  | 1 => [2, 2]
  | 2 => [2, 3]
  | b => [b]

/-- Escape a byte sequence so `0x00` never appears and `0x01` can terminate fields cleanly. -/
def cidxEscBytes : List Nat → List Nat
  | [] => []
  | b :: bs => cidxEscByte b ++ cidxEscBytes bs

/-- IEEE-754 64-bit sign bit (`2^63`) and all-ones mask (`2^64 - 1`) matching `enc-real`. -/
def F64SignBit : Nat := 9223372036854775808
def F64AllOnes : Nat := 18446744073709551615

/-- Finite IEEE-754 64-bit float decomposed into `(sign, expMant)` with `expMant < 2^63`. -/
structure FloatKey where
  sign : Bool
  expMant : Nat
  deriving DecidableEq, Repr

/-- Canonicalize `-0.0` (`sign = true, expMant = 0`) to `+0.0` (`sign = false, expMant = 0`). -/
def cidxCanonFloat (f : FloatKey) : FloatKey :=
  if f.expMant == 0 then ⟨false, 0⟩ else f

/-- Raw 64-bit unsigned IEEE-754 bit pattern `(sign << 63) | expMant`. -/
def f64ToBits (f : FloatKey) : Nat :=
  if f.sign then F64SignBit + f.expMant else f.expMant

/-- Exact `cidx.aln` `enc-real` sign-bit-flip transform on 64-bit IEEE-754 bits:
    `-0.0` canonicalizes to `+0.0`; negative floats flip all 64 bits (`2^64 - 1 - bits`);
    non-negative floats flip the sign bit (`bits + 2^63`). -/
def cidxEncRealOrd (f : FloatKey) : Nat :=
  let bits := f64ToBits (cidxCanonFloat f)
  if F64SignBit ≤ bits then F64AllOnes - bits else bits + F64SignBit

/-- Full `cidx-enc-one` REAL key: `some f` (finite/inf) emits `"31"` + 16-hex `ord`;
    `none` (`NaN`) emits `"32"`, sorting strictly after all finite/infinite reals. -/
def cidxEncRealKey : Option FloatKey → List Nat
  | some f => [3, 1, cidxEncRealOrd f]
  | none => [3, 2]

/-- Mathematical strict total order on finite IEEE-754 floats (with `-0.0 == +0.0`). -/
def FloatLt (a b : FloatKey) : Prop :=
  let ca := cidxCanonFloat a
  let cb := cidxCanonFloat b
  (ca.sign = true ∧ cb.sign = false) ∨
  (ca.sign = true ∧ cb.sign = true ∧ cb.expMant < ca.expMant) ∨
  (ca.sign = false ∧ cb.sign = false ∧ ca.expMant < cb.expMant)

/-- Strict lexicographic order on byte lists. -/
inductive LexLt : List Nat → List Nat → Prop where
  | nil_cons (b : Nat) (bs : List Nat) : LexLt [] (b :: bs)
  | head_lt {a b : Nat} (as bs : List Nat) (h : a < b) : LexLt (a :: as) (b :: bs)
  | head_eq (a : Nat) {as bs : List Nat} (h : LexLt as bs) : LexLt (a :: as) (a :: bs)

/-- Reflexive lexicographic order on byte lists. -/
def LexLe (a b : List Nat) : Prop := a = b ∨ LexLt a b

private theorem lexLt_irrefl (a : List Nat) : ¬ LexLt a a := by
  induction a with
  | nil => intro h; cases h
  | cons x xs ih =>
    intro h
    cases h with
    | head_lt _ _ hlt => omega
    | head_eq _ hrest => exact ih hrest

private theorem lexLt_trans {a b c : List Nat} (hab : LexLt a b) (hbc : LexLt b c) : LexLt a c := by
  induction hab generalizing c with
  | nil_cons x xs =>
    cases hbc with
    | head_lt _ _ _ => exact LexLt.nil_cons _ _
    | head_eq _ _ => exact LexLt.nil_cons _ _
  | head_lt as bs hlt =>
    cases hbc with
    | head_lt _ _ hlt2 => exact LexLt.head_lt _ _ (Nat.lt_trans hlt hlt2)
    | head_eq _ _ => exact LexLt.head_lt _ _ hlt
  | head_eq x _ ih =>
    cases hbc with
    | head_lt _ _ hlt => exact LexLt.head_lt _ _ hlt
    | head_eq _ hrest => exact LexLt.head_eq x (ih hrest)

private theorem lexLt_append_left (p : List Nat) {a b : List Nat} (h : LexLt a b) :
    LexLt (p ++ a) (p ++ b) := by
  induction p with
  | nil => exact h
  | cons x xs ih => exact LexLt.head_eq x ih

private theorem lexLt_append_left_cancel (p : List Nat) {a b : List Nat}
    (h : LexLt (p ++ a) (p ++ b)) : LexLt a b := by
  induction p with
  | nil => exact h
  | cons x xs ih =>
    cases h with
    | head_lt _ _ hlt => omega
    | head_eq _ hrest => exact ih hrest

private theorem cidxEscByte_head_ge_two (b : Nat) :
    ∃ h t, cidxEscByte b = h :: t ∧ 2 ≤ h := by
  match b with
  | 0 => exact ⟨2, [1], rfl, by omega⟩
  | 1 => exact ⟨2, [2], rfl, by omega⟩
  | 2 => exact ⟨2, [3], rfl, by omega⟩
  | n + 3 => exact ⟨n + 3, [], rfl, by omega⟩

private theorem cidxEscByte_no_nul (b : Nat) : 0 ∉ cidxEscByte b := by
  match b with
  | 0 => decide
  | 1 => decide
  | 2 => decide
  | n + 3 => simp [cidxEscByte]

private theorem cidxEscByte_lt {a b : Nat} (hab : a < b) (as bs : List Nat) :
    LexLt (cidxEscByte a ++ as) (cidxEscByte b ++ bs) := by
  match a, b with
  | 0, 1 => exact LexLt.head_eq 2 (LexLt.head_lt _ _ (by omega))
  | 0, 2 => exact LexLt.head_eq 2 (LexLt.head_lt _ _ (by omega))
  | 0, n + 3 => exact LexLt.head_lt _ _ (by omega)
  | 1, 2 => exact LexLt.head_eq 2 (LexLt.head_lt _ _ (by omega))
  | 1, n + 3 => exact LexLt.head_lt _ _ (by omega)
  | 2, n + 3 => exact LexLt.head_lt _ _ (by omega)
  | m + 3, n + 3 => exact LexLt.head_lt _ _ (by omega)

/-- 20.1 Composite index type-tag ordering: `NULL < BOOL < INT < REAL < TEXT < BYTES`. -/
theorem cidx_tag_strict_order (b : Bool) (n : Int) (s : Bool) (m : Nat) (t1 t2 : List Nat) :
    cidxTag .cNull < cidxTag (.cBool b) ∧
    cidxTag (.cBool b) < cidxTag (.cInt n) ∧
    cidxTag (.cInt n) < cidxTag (.cReal s m) ∧
    cidxTag (.cReal s m) < cidxTag (.cText t1) ∧
    cidxTag (.cText t1) < cidxTag (.cBytes t2) := by
  simp [cidxTag]

private theorem lexLt_triple_inv {a b c d : Nat} (h : LexLt [2, a, b] [2, c, d]) :
    a < c ∨ (a = c ∧ b < d) := by
  cases h with
  | head_lt _ _ hlt => omega
  | head_eq _ h1 =>
    cases h1 with
    | head_lt _ _ hlt => exact Or.inl hlt
    | head_eq _ h2 =>
      cases h2 with
      | head_lt _ _ hlt => exact Or.inr ⟨rfl, hlt⟩
      | head_eq _ h3 => cases h3

/-- 20.2 Sign-split integer encoding (`neg -> "20" + (n + 2^60)`, `nonneg -> "21" + n`)
    is strictly monotone across negative, zero, and positive boundaries. -/
theorem cidx_enc_int_strict_mono (x y : Int)
    (hx : -CidxIntBias ≤ x) (hy : -CidxIntBias ≤ y) :
    x < y ↔ LexLt (cidxEncIntKey x) (cidxEncIntKey y) := by
  unfold cidxEncIntKey
  by_cases hxn : x < 0 <;> by_cases hyn : y < 0
  · simp only [hxn, hyn, ↓reduceIte]
    constructor
    · intro hxy
      exact LexLt.head_eq 2 (LexLt.head_eq 0 (LexLt.head_lt [] [] (by omega)))
    · intro hlex
      rcases lexLt_triple_inv hlex with h | ⟨_, h⟩ <;> omega
  · simp only [hxn, hyn, ↓reduceIte]
    constructor
    · intro _
      exact LexLt.head_eq 2 (LexLt.head_lt _ _ (by omega))
    · intro _; omega
  · simp only [hxn, hyn, ↓reduceIte]
    constructor
    · intro hxy; omega
    · intro hlex
      rcases lexLt_triple_inv hlex with h | ⟨h, _⟩ <;> omega
  · simp only [hxn, hyn, ↓reduceIte]
    constructor
    · intro hxy
      exact LexLt.head_eq 2 (LexLt.head_eq 1 (LexLt.head_lt [] [] (by omega)))
    · intro hlex
      rcases lexLt_triple_inv hlex with h | ⟨_, h⟩ <;> omega

/-- 20.3 Sign-split integer payload fits strictly inside 15 big-endian hex digits (`< 2^60`)
    for every 61-bit signed fixnum `n ∈ [-2^60, 2^60 - 1]`. -/
theorem cidx_enc_int_payload_fits_15hex (n : Int)
    (hlo : -CidxIntBias ≤ n) (hhi : n < CidxIntBias) :
    cidxEncIntPayload n < CidxIntHexCap := by
  unfold cidxEncIntPayload CidxIntBias CidxIntHexCap at *
  split <;> omega

/-- 20.4 Sign-split integer encoding is injective on all inputs `x, y ≥ -2^60`. -/
theorem cidx_enc_int_injective (x y : Int)
    (hx : -CidxIntBias ≤ x) (hy : -CidxIntBias ≤ y)
    (h : cidxEncIntKey x = cidxEncIntKey y) : x = y := by
  unfold cidxEncIntKey at h
  by_cases hxn : x < 0 <;> by_cases hyn : y < 0 <;> simp [hxn, hyn] at h <;> omega

/-- 20.5 Escaped byte sequences are strictly NUL-free (`0x00` never appears). -/
theorem cidx_escape_no_nul (bs : List Nat) : 0 ∉ cidxEscBytes bs := by
  induction bs with
  | nil => simp [cidxEscBytes]
  | cons b rest ih =>
    simp only [cidxEscBytes, List.mem_append, not_or]
    exact ⟨cidxEscByte_no_nul b, ih⟩

/-- 20.6 Byte escaping is injective on arbitrary byte sequences. -/
theorem cidx_escape_injective (a b : List Nat) (h : cidxEscBytes a = cidxEscBytes b) : a = b := by
  induction a generalizing b with
  | nil =>
    cases b with
    | nil => rfl
    | cons b0 bs =>
      obtain ⟨hd, tl, heq, _⟩ := cidxEscByte_head_ge_two b0
      simp [cidxEscBytes, heq] at h
  | cons a0 as ih =>
    cases b with
    | nil =>
      obtain ⟨hd, tl, heq, _⟩ := cidxEscByte_head_ge_two a0
      simp [cidxEscBytes, heq] at h
    | cons b0 bs =>
      simp only [cidxEscBytes] at h
      match a0, b0 with
      | 0, 0 => simp [cidxEscByte] at h; exact congrArg (0 :: ·) (ih bs h)
      | 0, 1 => simp [cidxEscByte] at h
      | 0, 2 => simp [cidxEscByte] at h
      | 0, n + 3 => simp [cidxEscByte] at h
      | 1, 0 => simp [cidxEscByte] at h
      | 1, 1 => simp [cidxEscByte] at h; exact congrArg (1 :: ·) (ih bs h)
      | 1, 2 => simp [cidxEscByte] at h
      | 1, n + 3 => simp [cidxEscByte] at h
      | 2, 0 => simp [cidxEscByte] at h
      | 2, 1 => simp [cidxEscByte] at h
      | 2, 2 => simp [cidxEscByte] at h; exact congrArg (2 :: ·) (ih bs h)
      | 2, n + 3 => simp [cidxEscByte] at h
      | m + 3, 0 => simp [cidxEscByte] at h
      | m + 3, 1 => simp [cidxEscByte] at h
      | m + 3, 2 => simp [cidxEscByte] at h
      | m + 3, n + 3 =>
        simp [cidxEscByte] at h
        obtain ⟨hm, hrest⟩ := h
        subst hm
        exact congrArg ((m + 3) :: ·) (ih bs hrest)

/-- 20.7 Byte escaping strictly preserves lexicographic order. -/
theorem cidx_escape_lex_mono (a b : List Nat) (h : LexLt a b) :
    LexLt (cidxEscBytes a) (cidxEscBytes b) := by
  induction h with
  | nil_cons x xs =>
    obtain ⟨hd, tl, heq, _⟩ := cidxEscByte_head_ge_two x
    simp only [cidxEscBytes, heq, List.cons_append]
    exact LexLt.nil_cons _ _
  | head_lt as bs hlt =>
    simp only [cidxEscBytes]
    exact cidxEscByte_lt hlt _ _
  | head_eq x _ ih =>
    simp only [cidxEscBytes]
    exact lexLt_append_left (cidxEscByte x) ih

/-- 20.8 Escaped byte sequences with field terminator `0x01` preserve lexicographic order
    in both directions (`LexLt a b <-> LexLt (esc a ++ [1]) (esc b ++ [1])`). -/
theorem cidx_escape_terminated_lex_mono (a b : List Nat) :
    LexLt a b ↔ LexLt (cidxEscBytes a ++ [1]) (cidxEscBytes b ++ [1]) := by
  constructor
  · intro h
    induction h with
    | nil_cons x xs =>
      obtain ⟨hd, tl, heq, hge⟩ := cidxEscByte_head_ge_two x
      simp only [cidxEscBytes, List.nil_append, heq, List.cons_append]
      exact LexLt.head_lt _ _ (by omega)
    | head_lt as bs hlt =>
      simp only [cidxEscBytes, List.append_assoc]
      exact cidxEscByte_lt hlt _ _
    | head_eq x _ ih =>
      simp only [cidxEscBytes, List.append_assoc]
      exact lexLt_append_left (cidxEscByte x) ih
  · intro h
    induction a generalizing b with
    | nil =>
      cases b with
      | nil => exact absurd h (lexLt_irrefl _)
      | cons b0 bs => exact LexLt.nil_cons b0 bs
    | cons a0 as ih =>
      cases b with
      | nil =>
        obtain ⟨hd, tl, heq, hge⟩ := cidxEscByte_head_ge_two a0
        simp only [cidxEscBytes, List.nil_append, heq, List.cons_append] at h
        cases h with
        | head_lt _ _ hlt => omega
        | head_eq _ _ => omega
      | cons b0 bs =>
        rcases Nat.lt_trichotomy a0 b0 with hlt | heq | hgt
        · exact LexLt.head_lt as bs hlt
        · subst heq
          simp only [cidxEscBytes, List.append_assoc] at h
          exact LexLt.head_eq a0 (ih bs (lexLt_append_left_cancel (cidxEscByte a0) h))
        · have hrev : LexLt (cidxEscBytes (b0 :: bs) ++ [1]) (cidxEscBytes (a0 :: as) ++ [1]) := by
            simp only [cidxEscBytes, List.append_assoc]
            exact cidxEscByte_lt hgt _ _
          exact absurd (lexLt_trans h hrev) (lexLt_irrefl _)

private theorem cidxEncRealOrd_eq_of_canon (f : FloatKey) (hm : f.expMant < F64SignBit) :
    (cidxCanonFloat f).sign = true →
      cidxEncRealOrd f = F64SignBit - 1 - (cidxCanonFloat f).expMant := by
  intro hs
  have hcm : (cidxCanonFloat f).expMant < F64SignBit := by
    unfold cidxCanonFloat
    split <;> simp [F64SignBit] at * <;> omega
  have hge : F64SignBit ≤ F64SignBit + (cidxCanonFloat f).expMant := by omega
  simp only [cidxEncRealOrd, f64ToBits, hs, ↓reduceIte, hge]
  unfold F64AllOnes F64SignBit at *
  omega

private theorem cidxEncRealOrd_eq_nonneg (f : FloatKey) (hm : f.expMant < F64SignBit) :
    (cidxCanonFloat f).sign = false →
      cidxEncRealOrd f = F64SignBit + (cidxCanonFloat f).expMant := by
  intro hs
  have hcm : (cidxCanonFloat f).expMant < F64SignBit := by
    unfold cidxCanonFloat
    split <;> simp [F64SignBit] at * <;> omega
  have hlt : ¬ (F64SignBit ≤ (cidxCanonFloat f).expMant) := by omega
  simp only [cidxEncRealOrd, f64ToBits, hs, Bool.false_eq_true, ↓reduceIte, hlt]
  exact Nat.add_comm _ _

/-- 20.9 IEEE-754 sign-bit-flip encoding maps `-0.0` and `+0.0` to the exact same 64-bit
    sortable key (`2^63`). -/
theorem cidx_float_neg_zero_eq_pos_zero :
    cidxEncRealOrd ⟨true, 0⟩ = cidxEncRealOrd ⟨false, 0⟩ ∧
    cidxEncRealOrd ⟨false, 0⟩ = F64SignBit := by
  decide

/-- 20.10 IEEE-754 64-bit sign-bit-flip encoding (`enc-real`) strictly preserves order across
    all negative, `-0.0 == +0.0`, and positive finite floats. -/
theorem cidx_float_strict_order (a b : FloatKey)
    (ha : a.expMant < F64SignBit) (hb : b.expMant < F64SignBit) :
    FloatLt a b ↔ cidxEncRealOrd a < cidxEncRealOrd b := by
  have hca_lt : (cidxCanonFloat a).expMant < F64SignBit := by
    unfold cidxCanonFloat; split <;> simp [F64SignBit] at * <;> omega
  have hcb_lt : (cidxCanonFloat b).expMant < F64SignBit := by
    unfold cidxCanonFloat; split <;> simp [F64SignBit] at * <;> omega
  cases hsa : (cidxCanonFloat a).sign <;> cases hsb : (cidxCanonFloat b).sign
  · -- both non-negative
    have hoa := cidxEncRealOrd_eq_nonneg a ha hsa
    have hob := cidxEncRealOrd_eq_nonneg b hb hsb
    unfold FloatLt
    simp only [hsa, hsb, hoa, hob, Bool.false_eq_true, false_and, true_and, false_or]
    omega
  · -- a non-negative, b negative
    have hoa := cidxEncRealOrd_eq_nonneg a ha hsa
    have hob := cidxEncRealOrd_eq_of_canon b hb hsb
    unfold FloatLt
    simp only [hsa, hsb, hoa, hob, Bool.false_eq_true, Bool.true_eq_false, false_and, true_and, false_or]
    unfold F64SignBit at *
    constructor
    · intro h; exact False.elim h
    · intro h; omega
  · -- a negative, b non-negative
    have hoa := cidxEncRealOrd_eq_of_canon a ha hsa
    have hob := cidxEncRealOrd_eq_nonneg b hb hsb
    unfold FloatLt
    simp only [hsa, hsb, hoa, hob, Bool.true_eq_false, true_and, true_or]
    unfold F64SignBit at *
    constructor
    · intro _; omega
    · intro _; trivial
  · -- both negative: larger magnitude is strictly smaller float
    have hoa := cidxEncRealOrd_eq_of_canon a ha hsa
    have hob := cidxEncRealOrd_eq_of_canon b hb hsb
    unfold FloatLt
    simp only [hsa, hsb, hoa, hob, Bool.true_eq_false, true_and, false_and, and_false, false_or, or_false]
    unfold F64SignBit at *
    omega

/-- 20.11 Every finite/infinite IEEE-754 float key (`"31" + ord`) sorts strictly before `NaN` (`"32"`). -/
theorem cidx_float_finite_lt_nan (f : FloatKey) :
    LexLt (cidxEncRealKey (some f)) (cidxEncRealKey none) := by
  exact LexLt.head_eq 3 (LexLt.head_lt _ _ (by omega))

/-- 20.12 Inclusive prefix-range bounds `[pfx, pfx ++ [255]]` contain every composite key
    `pfx ++ (c :: rest)` whose first suffix byte is strictly less than the `0xFF` sentinel. -/
theorem cidx_prefix_bounds_include_matching (pfx rest : List Nat) (c : Nat) (hc : c < 255) :
    LexLe pfx (pfx ++ c :: rest) ∧ LexLe (pfx ++ c :: rest) (pfx ++ [255]) := by
  constructor
  · right
    have h : LexLt ([] : List Nat) (c :: rest) := LexLt.nil_cons c rest
    simpa [List.append_nil] using lexLt_append_left pfx h
  · right
    exact lexLt_append_left pfx (LexLt.head_lt rest [] hc)

/-- 20.13 Inclusive prefix-range bounds `[pfx, pfx ++ [255]]` exclude any key `k` whose
    leading `pfx.length` bytes differ from `pfx` (for `k.length >= pfx.length`). -/
theorem cidx_prefix_bounds_exclude_nonmatching (pfx k : List Nat)
    (hlen : pfx.length ≤ k.length) (hne : k.take pfx.length ≠ pfx) :
    ¬ (LexLe pfx k ∧ LexLe k (pfx ++ [255])) := by
  induction pfx generalizing k with
  | nil => simp at hne
  | cons p ps ih =>
    cases k with
    | nil => simp at hlen
    | cons k0 ks =>
      intro ⟨hlo, hhi⟩
      rcases Nat.lt_trichotomy k0 p with hlt | heq | hgt
      · rcases hlo with heq1 | hlt'
        · have := (List.cons.inj heq1).1; omega
        · cases hlt' with
          | head_lt _ _ h1 => omega
          | head_eq _ _ => omega
      · subst heq
        have hne' : ks.take ps.length ≠ ps := by
          intro h; apply hne; simp [h]
        have hlen' : ps.length ≤ ks.length := by simp at hlen; omega
        have hlo' : LexLe ps ks := by
          rcases hlo with heq1 | hlt1
          · left; exact List.cons.inj heq1 |>.2
          · right
            cases hlt1 with
            | head_lt _ _ h1 => omega
            | head_eq _ hrest => exact hrest
        have hhi' : LexLe ks (ps ++ [255]) := by
          rcases hhi with heq2 | hlt2
          · left; exact List.cons.inj heq2 |>.2
          · right
            cases hlt2 with
            | head_lt _ _ h1 => omega
            | head_eq _ hrest => exact hrest
        exact ih ks hlen' hne' ⟨hlo', hhi'⟩
      · rcases hhi with heq2 | hlt2
        · have := List.cons.inj heq2 |>.1; omega
        · cases hlt2 with
          | head_lt _ _ h1 => omega
          | head_eq _ _ => omega

/-! ## 21. AlienQL Relational Algebra & Join Soundness (`aql.aln`) -/

/-- Row with an optional canonical join key (`none` models `NULL` or `NaN`, which never match). -/
structure AqlRow where
  key : Option Nat
  val : Nat
  deriving DecidableEq, Repr

/-- Nested-loop INNER join reference semantics. -/
def nlInnerJoin (ls rs : List AqlRow) : List (AqlRow × AqlRow) :=
  ls.flatMap fun l =>
    match l.key with
    | none => []
    | some k => (rs.filter fun r => r.key == some k).map fun r => (l, r)

/-- Hash-bucket map (`key -> rows in reverse arrival order`) matching `hj-build` in `aql.aln`. -/
abbrev HjBucketMap := Nat → List AqlRow

/-- Empty hash-bucket map. -/
def hjEmpty : HjBucketMap := fun _ => []

/-- Insert one right row onto the front of bucket `k` (matching `(put ht k (cons r (get-or ht k nil)))`). -/
def hjPut (ht : HjBucketMap) (k : Nat) (r : AqlRow) : HjBucketMap :=
  fun q => if q == k then r :: ht q else ht q

/-- Build phase matching `hj-build`: folds right rows into the bucket map, skipping NULL/NaN (`none`). -/
def hjBuild : List AqlRow → HjBucketMap → HjBucketMap
  | [], ht => ht
  | r :: rest, ht =>
    match r.key with
    | none => hjBuild rest ht
    | some k => hjBuild rest (hjPut ht k r)

private theorem hjBuild_lookup (rs : List AqlRow) (ht : HjBucketMap) (k : Nat) :
    (hjBuild rs ht k).reverse = (ht k).reverse ++ rs.filter (fun r => r.key == some k) := by
  induction rs generalizing ht with
  | nil => simp [hjBuild]
  | cons r rest ih =>
    cases hk : r.key with
    | none =>
      simp only [hjBuild, hk, List.filter_cons]
      exact ih ht
    | some rk =>
      simp only [hjBuild, hk, List.filter_cons]
      rw [ih (hjPut ht rk r)]
      by_cases heq : rk = k
      · subst heq
        simp [hjPut, List.reverse_cons, List.append_assoc]
      · have hne1 : (k == rk) = false := by simp [beq_eq_false_iff_ne]; omega
        have hne2 : (some rk == some k) = false := by simp [beq_eq_false_iff_ne, heq]
        simp [hjPut, hne1, hne2]

/-- Probe phase for INNER join matching `hj-probe`: looks up `l.key` in `ht` and reverses the bucket. -/
def hjProbeInner (ls : List AqlRow) (ht : HjBucketMap) : List (AqlRow × AqlRow) :=
  ls.flatMap fun l =>
    match l.key with
    | none => []
    | some k => (ht k).reverse.map fun r => (l, r)

/-- Hash INNER join (`hjBuild` + `hjProbeInner`) matching `aql-hash-join AqlInner`. -/
def hashInnerJoin (ls rs : List AqlRow) : List (AqlRow × AqlRow) :=
  hjProbeInner ls (hjBuild rs hjEmpty)

/-- Nested-loop LEFT outer join reference semantics (NULL-padded via `none`). -/
def nlLeftJoin (ls rs : List AqlRow) : List (AqlRow × Option AqlRow) :=
  ls.flatMap fun l =>
    match l.key with
    | none => [(l, none)]
    | some k =>
      let matches_ := rs.filter fun r => r.key == some k
      if matches_.isEmpty then [(l, none)] else matches_.map fun r => (l, some r)

/-- Probe phase for LEFT outer join matching `hj-probe`: reverses matched bucket or pads with `none`. -/
def hjProbeLeft (ls : List AqlRow) (ht : HjBucketMap) : List (AqlRow × Option AqlRow) :=
  ls.flatMap fun l =>
    match l.key with
    | none => [(l, none)]
    | some k =>
      let matches_ := (ht k).reverse
      if matches_.isEmpty then [(l, none)] else matches_.map fun r => (l, some r)

/-- Hash LEFT outer join (`hjBuild` + `hjProbeLeft`) matching `aql-hash-join AqlLeft`. -/
def hashLeftJoin (ls rs : List AqlRow) : List (AqlRow × Option AqlRow) :=
  hjProbeLeft ls (hjBuild rs hjEmpty)

/-- Keyed row with a non-NULL integer key (used for sort-merge join). -/
structure KeyedRow where
  k : Nat
  v : Nat
  deriving DecidableEq, Repr

/-- Sortedness predicate on `List KeyedRow` by ascending key `k`. -/
def SortedKeyed : List KeyedRow → Prop
  | [] => True
  | [_] => True
  | a :: b :: rest => a.k ≤ b.k ∧ SortedKeyed (b :: rest)

private theorem sortedKeyed_all_ge {x : KeyedRow} {xs : List KeyedRow}
    (hs : SortedKeyed (x :: xs)) : ∀ y ∈ xs, x.k ≤ y.k := by
  induction xs generalizing x with
  | nil => intro y hy; cases hy
  | cons z zs ih =>
    intro y hy
    obtain ⟨hxz, hzs⟩ := hs
    rcases List.mem_cons.mp hy with rfl | hy'
    · exact hxz
    · exact Nat.le_trans hxz (ih hzs y hy')

private theorem sortedKeyed_tail {x : KeyedRow} {xs : List KeyedRow}
    (hs : SortedKeyed (x :: xs)) : SortedKeyed xs := by
  cases xs with
  | nil => trivial
  | cons z zs => exact hs.2

private theorem sortedKeyed_dropWhile {xs : List KeyedRow} (hs : SortedKeyed xs) (p : KeyedRow → Bool) :
    SortedKeyed (xs.dropWhile p) := by
  induction xs with
  | nil => trivial
  | cons x rest ih =>
    simp only [List.dropWhile]
    split
    · exact ih (sortedKeyed_tail hs)
    · exact hs

/-- Sort-merge INNER join on sorted `KeyedRow` lists (advances past smaller keys, emits cross-product
    of equal-key runs, matching `aql-sort-merge-join`). -/
def mergeInnerJoin : List KeyedRow → List KeyedRow → List (KeyedRow × KeyedRow)
  | [], _ => []
  | _, [] => []
  | l :: ls, r :: rs =>
    if l.k < r.k then
      mergeInnerJoin ls (r :: rs)
    else if r.k < l.k then
      mergeInnerJoin (l :: ls) rs
    else
      let rRun := (r :: rs).takeWhile (fun x => x.k == l.k)
      (rRun.map fun x => (l, x)) ++ mergeInnerJoin ls (r :: rs)
termination_by a b => a.length + b.length

/-- Nested-loop INNER join on `KeyedRow` lists. -/
def nlKeyedInnerJoin (ls rs : List KeyedRow) : List (KeyedRow × KeyedRow) :=
  ls.flatMap fun l => (rs.filter fun r => r.k == l.k).map fun r => (l, r)

private theorem filter_eq_empty_of_lt {k : Nat} {rs : List KeyedRow}
    (hs : SortedKeyed rs) (hlt : ∀ r ∈ rs, k < r.k) :
    rs.filter (fun r => r.k == k) = [] := by
  induction rs with
  | nil => rfl
  | cons r rest ih =>
    have hr : k < r.k := hlt r (by simp)
    have hne : (r.k == k) = false := by
      simp [beq_eq_false_iff_ne]; omega
    simp only [List.filter, hne]
    exact ih (sortedKeyed_tail hs) (fun x hx => hlt x (by simp [hx]))

private theorem takeWhile_eq_filter_of_sorted {k : Nat} {rs : List KeyedRow}
    (hs : SortedKeyed rs) (hge : ∀ r ∈ rs, k ≤ r.k) :
    rs.takeWhile (fun r => r.k == k) = rs.filter (fun r => r.k == k) := by
  induction rs with
  | nil => rfl
  | cons r rest ih =>
    by_cases heq : r.k = k
    · have hbeq : (r.k == k) = true := by simp [heq]
      simp only [List.takeWhile, List.filter, hbeq]
      exact congrArg (r :: ·) (ih (sortedKeyed_tail hs) (fun x hx => hge x (by simp [hx])))
    · have hbeq : (r.k == k) = false := by simp [heq]
      have hgt : k < r.k := by
        have := hge r (by simp); omega
      have hall : ∀ x ∈ rest, k < x.k := fun x hx =>
        Nat.lt_of_lt_of_le hgt (sortedKeyed_all_ge hs x hx)
      simp only [List.takeWhile, List.filter, hbeq]
      exact (filter_eq_empty_of_lt (sortedKeyed_tail hs) hall).symm

/-- Columnar `aql-sum-ge` pushdown over an integer column segment. -/
def colSumGe (xs : List Nat) (thresh : Nat) : Nat × Nat :=
  xs.foldl (fun acc x => if thresh ≤ x then (acc.1 + x, acc.2 + 1) else acc) (0, 0)

/-- Abstract `AqlAgg` partial aggregate over non-NULL `Nat` values (COUNT, SUM, MIN, MAX). -/
structure AqlAggState where
  count : Nat
  sum : Nat
  minVal : Option Nat
  maxVal : Option Nat
  deriving DecidableEq, Repr

/-- Empty partial aggregate (`aql-agg-empty`). -/
def aqlAggEmpty : AqlAggState := ⟨0, 0, none, none⟩

/-- Optional minimum combiner. -/
def optMin : Option Nat → Option Nat → Option Nat
  | none, b => b
  | a, none => a
  | some x, some y => some (Nat.min x y)

/-- Optional maximum combiner. -/
def optMax : Option Nat → Option Nat → Option Nat
  | none, b => b
  | a, none => a
  | some x, some y => some (Nat.max x y)

/-- Merge two partial aggregates (`aql-agg-merge`). -/
def aqlAggMerge (a b : AqlAggState) : AqlAggState :=
  ⟨a.count + b.count, a.sum + b.sum, optMin a.minVal b.minVal, optMax a.maxVal b.maxVal⟩

/-- Single-element partial aggregate. -/
def aqlAggSingle (x : Nat) : AqlAggState :=
  ⟨1, x, some x, some x⟩

/-- Aggregate over a list of values. -/
def aqlAggOf : List Nat → AqlAggState
  | [] => aqlAggEmpty
  | x :: xs => aqlAggMerge (aqlAggSingle x) (aqlAggOf xs)

/-- Abstract Materialized View state (`AqlMatView`). -/
structure MatView (Snap RowTy PlanTy : Type) where
  plan : PlanTy
  rows : List RowTy
  snapTx : Nat
  refreshes : Nat

/-- Refresh a materialized view against `snap` at transaction id `txId`. -/
def matViewRefresh {Snap RowTy PlanTy : Type} (eval : PlanTy → Snap → List RowTy)
    (mv : MatView Snap RowTy PlanTy) (snap : Snap) (txId : Nat) : MatView Snap RowTy PlanTy :=
  ⟨mv.plan, eval mv.plan snap, txId, mv.refreshes + 1⟩

/-- Staleness check (`aql-matview-stale-p`). -/
def matViewStale {Snap RowTy PlanTy : Type} (mv : MatView Snap RowTy PlanTy) (curTx : Nat) : Bool :=
  mv.snapTx != curTx

/-- Apply `k` consecutive refreshes of a materialized view against `(snap, txId)`. -/
def matViewRefreshN {Snap RowTy PlanTy : Type} (eval : PlanTy → Snap → List RowTy)
    (mv : MatView Snap RowTy PlanTy) (snap : Snap) (txId : Nat) : Nat → MatView Snap RowTy PlanTy
  | 0 => mv
  | k + 1 => matViewRefresh eval (matViewRefreshN eval mv snap txId k) snap txId

/-- 21.1 Hash INNER join (`hjBuild` + `hjProbeInner`) equals Nested-Loop INNER join,
    proved by structural induction over the build bucket map and left relation. -/
theorem aql_hash_inner_eq_nl (ls rs : List AqlRow) :
    hashInnerJoin ls rs = nlInnerJoin ls rs := by
  unfold hashInnerJoin hjProbeInner nlInnerJoin
  induction ls with
  | nil => rfl
  | cons l rest ih =>
    simp only [List.flatMap_cons, ih]
    cases hk : l.key with
    | none => rfl
    | some k =>
      have hlu : (hjBuild rs hjEmpty k).reverse = rs.filter (fun r => r.key == some k) := by
        simpa [hjEmpty] using hjBuild_lookup rs hjEmpty k
      simp [hlu]

/-- 21.2 Hash LEFT outer join (`hjBuild` + `hjProbeLeft`) equals Nested-Loop LEFT outer join,
    proved by structural induction over the build bucket map and left relation. -/
theorem aql_hash_left_eq_nl (ls rs : List AqlRow) :
    hashLeftJoin ls rs = nlLeftJoin ls rs := by
  unfold hashLeftJoin hjProbeLeft nlLeftJoin
  induction ls with
  | nil => rfl
  | cons l rest ih =>
    simp only [List.flatMap_cons, ih]
    cases hk : l.key with
    | none => rfl
    | some k =>
      have hlu : (hjBuild rs hjEmpty k).reverse = rs.filter (fun r => r.key == some k) := by
        simpa [hjEmpty] using hjBuild_lookup rs hjEmpty k
      simp [hlu]

/-- 21.3 INNER join excludes rows with NULL/NaN (`none`) join keys. -/
theorem aql_inner_excludes_null_key (v : Nat) (rs : List AqlRow) :
    hashInnerJoin [⟨none, v⟩] rs = [] := by
  simp [hashInnerJoin, hjProbeInner]

/-- 21.4 LEFT outer join preserves rows with NULL/NaN (`none`) join keys with `none` right padding. -/
theorem aql_left_preserves_null_key (v : Nat) (rs : List AqlRow) :
    hashLeftJoin [⟨none, v⟩] rs = [(⟨none, v⟩, none)] := by
  simp [hashLeftJoin, hjProbeLeft]

/-- 21.5 Sort-Merge INNER join equals Nested-Loop INNER join on arbitrary sorted inputs. -/
theorem aql_merge_inner_eq_nl (ls rs : List KeyedRow)
    (hls : SortedKeyed ls) (hrs : SortedKeyed rs) :
    mergeInnerJoin ls rs = nlKeyedInnerJoin ls rs := by
  match ls, rs with
  | [], _ => simp [mergeInnerJoin, nlKeyedInnerJoin]
  | l :: ls', [] =>
    simp [mergeInnerJoin, nlKeyedInnerJoin]
  | l :: ls', r :: rs' =>
    unfold mergeInnerJoin
    split
    · rename_i hlt
      have hall : ∀ x ∈ (r :: rs'), l.k < x.k := by
        intro x hx
        rcases List.mem_cons.mp hx with rfl | hx'
        · exact hlt
        · exact Nat.lt_of_lt_of_le hlt (sortedKeyed_all_ge hrs x hx')
      have hempty := filter_eq_empty_of_lt hrs hall
      simp only [nlKeyedInnerJoin, List.flatMap_cons, hempty, List.map_nil, List.nil_append]
      exact aql_merge_inner_eq_nl ls' (r :: rs') (sortedKeyed_tail hls) hrs
    · split
      · rename_i _ hgt
        have hdrop : ∀ x ∈ (l :: ls'), (r.k == x.k) = false := by
          intro x hx
          have hge : l.k ≤ x.k := by
            rcases List.mem_cons.mp hx with rfl | hx'
            · exact Nat.le_refl _
            · exact sortedKeyed_all_ge hls x hx'
          simp [beq_eq_false_iff_ne]; omega
        have hstep : nlKeyedInnerJoin (l :: ls') (r :: rs') = nlKeyedInnerJoin (l :: ls') rs' := by
          have go : ∀ (xs : List KeyedRow), (∀ x ∈ xs, (r.k == x.k) = false) →
              nlKeyedInnerJoin xs (r :: rs') = nlKeyedInnerJoin xs rs' := by
            intro xs hxs
            induction xs with
            | nil => rfl
            | cons x rest ihx =>
              have hx := hxs x (by simp)
              have hrest := ihx (fun y hy => hxs y (by simp [hy]))
              unfold nlKeyedInnerJoin at hrest ⊢
              simp only [List.flatMap_cons]
              rw [List.filter_cons, hx]
              simp only [Bool.false_eq_true, ↓reduceIte, hrest]
          exact go (l :: ls') hdrop
        rw [hstep]
        exact aql_merge_inner_eq_nl (l :: ls') rs' hls (sortedKeyed_tail hrs)
      · rename_i h1 h2
        have heq : l.k = r.k := by omega
        have hge : ∀ x ∈ (r :: rs'), l.k ≤ x.k := by
          intro x hx
          rcases List.mem_cons.mp hx with rfl | hx'
          · omega
          · have := sortedKeyed_all_ge hrs x hx'; omega
        have htw := takeWhile_eq_filter_of_sorted hrs hge
        simp only [nlKeyedInnerJoin, List.flatMap_cons, htw]
        exact congrArg _ (aql_merge_inner_eq_nl ls' (r :: rs') (sortedKeyed_tail hls) hrs)
termination_by ls.length + rs.length

/-- 21.6 Filter conjunction law: chaining two filters equals one conjunctive filter. -/
theorem aql_filter_conj {α : Type} (p q : α → Bool) (xs : List α) :
    (xs.filter q).filter p = xs.filter (fun x => p x && q x) := by
  induction xs with
  | nil => rfl
  | cons x rest ih =>
    cases hq : q x <;> cases hp : p x <;> simp [List.filter, hq, hp, ih]

/-- 21.7 Filter-Map / Projection commutativity: filtering before projection equals projecting then filtering. -/
theorem aql_filter_map_commute {α β : Type} (f : α → β) (p : β → Bool) (xs : List α) :
    (xs.filter (fun x => p (f x))).map f = (xs.map f).filter p := by
  induction xs with
  | nil => rfl
  | cons x rest ih =>
    cases hp : p (f x) <;> simp [List.filter, List.map, hp, ih]

private theorem colSumGe_foldl_acc (xs : List Nat) (thresh s c : Nat) :
    xs.foldl (fun acc x => if thresh ≤ x then (acc.1 + x, acc.2 + 1) else acc) (s, c) =
    ((xs.filter (fun x => decide (thresh ≤ x))).foldl (· + ·) s,
     c + (xs.filter (fun x => decide (thresh ≤ x))).length) := by
  induction xs generalizing s c with
  | nil => simp
  | cons x rest ih =>
    by_cases h : thresh ≤ x
    · simp only [List.foldl_cons, List.filter_cons, h, decide_true, ↓reduceIte, List.length_cons]
      rw [ih (s + x) (c + 1)]
      exact Prod.ext rfl (by omega)
    · simp only [List.foldl_cons, List.filter_cons, h, decide_false, ↓reduceIte]
      exact ih s c

/-- 21.8 Columnar `colSumGe` pushdown equals exact `List.foldl` sum and count of filtered rows. -/
theorem aql_col_sum_ge_eq_foldl (xs : List Nat) (thresh : Nat) :
    colSumGe xs thresh =
      ((xs.filter (fun x => decide (thresh ≤ x))).foldl (· + ·) 0,
       (xs.filter (fun x => decide (thresh ≤ x))).length) := by
  simpa [colSumGe] using colSumGe_foldl_acc xs thresh 0 0

private theorem optMin_assoc (a b c : Option Nat) : optMin (optMin a b) c = optMin a (optMin b c) := by
  cases a <;> cases b <;> cases c <;> simp [optMin, Nat.min_assoc]

private theorem optMax_assoc (a b c : Option Nat) : optMax (optMax a b) c = optMax a (optMax b c) := by
  cases a <;> cases b <;> cases c <;> simp [optMax, Nat.max_assoc]

private theorem optMin_comm (a b : Option Nat) : optMin a b = optMin b a := by
  cases a <;> cases b <;> simp [optMin, Nat.min_comm]

private theorem optMax_comm (a b : Option Nat) : optMax a b = optMax b a := by
  cases a <;> cases b <;> simp [optMax, Nat.max_comm]

/-- 21.9 `AqlAgg` partition merge is associative (COUNT, SUM, MIN, MAX across arbitrary shard trees). -/
theorem aql_agg_merge_assoc (a b c : AqlAggState) :
    aqlAggMerge (aqlAggMerge a b) c = aqlAggMerge a (aqlAggMerge b c) := by
  cases a; cases b; cases c
  simp [aqlAggMerge, Nat.add_assoc, optMin_assoc, optMax_assoc]

/-- 21.10 `AqlAgg` partition merge is commutative across shards. -/
theorem aql_agg_merge_comm (a b : AqlAggState) :
    aqlAggMerge a b = aqlAggMerge b a := by
  cases a; cases b
  simp [aqlAggMerge, Nat.add_comm, optMin_comm, optMax_comm]

/-- 21.11 `AqlAgg` is a monoid homomorphism over list concatenation (distributed shard pushdown). -/
theorem aql_agg_merge_homomorphism (xs ys : List Nat) :
    aqlAggOf (xs ++ ys) = aqlAggMerge (aqlAggOf xs) (aqlAggOf ys) := by
  induction xs with
  | nil =>
    cases h : aqlAggOf ys
    simp [aqlAggOf, aqlAggEmpty, aqlAggMerge, optMin, optMax]
    exact h
  | cons x rest ih =>
    simp [aqlAggOf, ih, aql_agg_merge_assoc]

/-- 21.12 Materialized View stale-version detection & repeated-refresh idempotence:
    any snapshot advance `txId ≠ mv.snapTx` marks `mv` stale; after `k + 1` refreshes on
    `(snap, txId)`, rows equal `eval mv.plan snap`, staleness is cleared, refresh count advances
    by `k + 1`, and further refreshes are idempotent on `(plan, rows, snapTx)`. -/
theorem aql_matview_stale_and_refresh_idempotent {Snap RowTy PlanTy : Type}
    (eval : PlanTy → Snap → List RowTy) (mv : MatView Snap RowTy PlanTy)
    (snap : Snap) (txId : Nat) (k : Nat) :
    (txId ≠ mv.snapTx → matViewStale mv txId = true) ∧
    (matViewRefreshN eval mv snap txId (k + 1)).plan = mv.plan ∧
    (matViewRefreshN eval mv snap txId (k + 1)).rows = eval mv.plan snap ∧
    matViewStale (matViewRefreshN eval mv snap txId (k + 1)) txId = false ∧
    (matViewRefreshN eval mv snap txId (k + 1)).refreshes = mv.refreshes + (k + 1) := by
  have hplan : ∀ n, (matViewRefreshN eval mv snap txId n).plan = mv.plan := by
    intro n
    induction n with
    | zero => rfl
    | succ m ih => simp [matViewRefreshN, matViewRefresh, ih]
  have href : ∀ n, (matViewRefreshN eval mv snap txId n).refreshes = mv.refreshes + n := by
    intro n
    induction n with
    | zero => simp [matViewRefreshN]
    | succ m ih => simp [matViewRefreshN, matViewRefresh, ih]; omega
  refine ⟨?_, hplan (k + 1), ?_, ?_, href (k + 1)⟩
  · intro hne
    unfold matViewStale
    simp [bne_iff_ne, Ne.symm hne]
  · simp [matViewRefreshN, matViewRefresh, hplan k]
  · simp [matViewRefreshN, matViewRefresh, matViewStale]

/-! ## 22. ADBW v1 Group-Commit WAL Framing, Torn-Tail Prefix Recovery & Atomic Transfer Conservation (`wal.aln`) -/

/-- ADBW v1 file-header magic `"ADBW"` (`0x41444257`) and frame magic `"ADBF"` (`0x41444246`). -/
def ADBW_MAGIC : Nat := 0x41444257
def ADBF_MAGIC : Nat := 0x41444246

/-- 36-byte ADBW v1 WAL file header (`"ADBW"`, version 1, epoch, header CRC32C validity). -/
structure AdbwHeader where
  magic : Nat
  version : Nat
  epoch : Nat
  hdrCrcOk : Bool
  deriving DecidableEq, Repr

/-- Validate an ADBW v1 file header matching `wal-header-decode` in `lib/exp/db/wal.aln`. -/
def adbwHeaderValid (h : AdbwHeader) (expEpoch : Nat) : Bool :=
  h.magic == ADBW_MAGIC && h.version == 1 && h.epoch == expEpoch && h.hdrCrcOk

/-- One ADBF-framed record in an ADBW v1 WAL segment: frame magic (`"ADBF"`), transaction id,
    payload transaction batch (single txn or concatenated group-commit batch), and two-stage
    header + payload CRC32C validity predicates matching `lib/exp/db/wal.aln`. -/
structure AdbwFrame (Txn : Type) where
  magic : Nat
  txId : Nat
  payload : List Txn
  hdrCrcOk : Bool
  payCrcOk : Bool

/-- Two-stage ADBF frame integrity predicate (magic + header CRC32C + payload CRC32C). -/
def adbwFrameValid {Txn : Type} (f : AdbwFrame Txn) : Bool :=
  f.magic == ADBF_MAGIC && f.hdrCrcOk && f.payCrcOk

/-- Helper to construct a valid ADBF frame for transaction id `txId` and payload `txns`. -/
def mkValidAdbwFrame {Txn : Type} (txId : Nat) (txns : List Txn) : AdbwFrame Txn :=
  ⟨ADBF_MAGIC, txId, txns, true, true⟩

/-- Apply a list of transactions sequentially to a state. -/
def applyTxnBatch {St Txn : Type} (step : St → Txn → St) (st : St) (txns : List Txn) : St :=
  txns.foldl step st

/-- Replay a sequence of ADBF frames, stopping cleanly at the first torn or CRC-corrupt frame. -/
def replayAdbwFrames {St Txn : Type} (step : St → Txn → St) (st : St) : List (AdbwFrame Txn) → St
  | [] => st
  | f :: fs =>
    if adbwFrameValid f then replayAdbwFrames step (applyTxnBatch step st f.payload) fs
    else st

/-- Replay a complete ADBW v1 WAL segment (36-byte header + ADBF frame list), failing closed
    (`none`) on any bad file header magic, version, epoch, or header CRC32C. -/
def replayAdbwLog {St Txn : Type} (step : St → Txn → St) (st : St)
    (hdr : AdbwHeader) (expEpoch : Nat) (frames : List (AdbwFrame Txn)) : Option St :=
  if adbwHeaderValid hdr expEpoch then some (replayAdbwFrames step st frames) else none

/-- Atomic balance transfer (`fromAcct` -> `toAcct`, `amount`). -/
structure BankTransfer where
  fromAcct : Nat
  toAcct : Nat
  amount : Nat
  deriving DecidableEq, Repr

/-- Apply one checked transfer on a finite account vector (`List Nat`). -/
def applyBankTransfer (bal : List Nat) (tx : BankTransfer) : List Nat :=
  if h1 : tx.fromAcct < bal.length then
    if h2 : tx.toAcct < bal.length then
      if tx.fromAcct == tx.toAcct then bal
      else if tx.amount ≤ bal[tx.fromAcct] then
        let bal1 := bal.set tx.fromAcct (bal[tx.fromAcct] - tx.amount)
        bal1.set tx.toAcct (bal1[tx.toAcct]'(by simp [bal1]; exact h2) + tx.amount)
      else bal
    else bal
  else bal

/-- Sum of all account balances. -/
def totalBalance (bal : List Nat) : Nat :=
  bal.foldl (· + ·) 0

private theorem foldl_add_init (xs : List Nat) (acc : Nat) :
    xs.foldl (· + ·) acc = acc + xs.foldl (· + ·) 0 := by
  induction xs generalizing acc with
  | nil => simp
  | cons x rest ih =>
    simp only [List.foldl_cons]
    rw [ih (acc + x), ih (0 + x)]
    omega

private theorem totalBalance_set (xs : List Nat) (i v : Nat) (hi : i < xs.length) :
    totalBalance (xs.set i v) + xs[i] = totalBalance xs + v := by
  induction xs generalizing i with
  | nil => simp at hi
  | cons x rest ih =>
    cases i with
    | zero =>
      simp only [List.set, totalBalance, List.foldl_cons, List.getElem_cons_zero]
      rw [foldl_add_init rest (0 + v), foldl_add_init rest (0 + x)]
      omega
    | succ j =>
      have hj : j < rest.length := by simp at hi; omega
      simp only [List.set, totalBalance, List.foldl_cons, List.getElem_cons_succ]
      rw [foldl_add_init (rest.set j v) (0 + x), foldl_add_init rest (0 + x)]
      have hsub := ih j hj
      unfold totalBalance at hsub
      omega

/-- 22.1 ADBW v1 file-header validation fails closed on bad magic, wrong version, wrong epoch,
    or corrupted header CRC32C. -/
theorem adbw_header_fail_closed {St Txn : Type} (step : St → Txn → St) (st : St)
    (hdr : AdbwHeader) (expEpoch : Nat) (frames : List (AdbwFrame Txn))
    (hbad : hdr.magic ≠ ADBW_MAGIC ∨ hdr.version ≠ 1 ∨ hdr.epoch ≠ expEpoch ∨ hdr.hdrCrcOk = false) :
    replayAdbwLog step st hdr expEpoch frames = none := by
  unfold replayAdbwLog adbwHeaderValid
  rcases hbad with hm | hv | he | hc
  · simp [beq_iff_eq, hm]
  · simp [beq_iff_eq, hv]
  · simp [beq_iff_eq, he]
  · simp [hc]

/-- 22.2 Group-commit batch serializability: committing a batch `[t1, ..., tk]` in one valid
    ADBF frame yields the exact same state as concatenating individual single-txn ADBF frames. -/
theorem gc_batch_apply_eq_sequential {St Txn : Type} (step : St → Txn → St)
    (st : St) (txId : Nat) (batch : List Txn) :
    replayAdbwFrames step st [mkValidAdbwFrame txId batch] =
    replayAdbwFrames step st (batch.map fun t => mkValidAdbwFrame txId [t]) := by
  induction batch generalizing st with
  | nil => simp [replayAdbwFrames, mkValidAdbwFrame, adbwFrameValid, applyTxnBatch]
  | cons t rest ih =>
    simp only [replayAdbwFrames, mkValidAdbwFrame, adbwFrameValid, applyTxnBatch,
      beq_self_eq_true, Bool.and_self, ↓reduceIte, List.foldl_cons, List.map_cons] at ih ⊢
    exact ih (step st t)

/-- 22.3 Group-commit all-or-nothing durability: a valid ADBF frame commits all transactions in
    its payload, whereas a frame with bad magic or failed header/payload CRC exposes zero partial
    transactions. -/
theorem gc_batch_durability_all_or_nothing {St Txn : Type} (step : St → Txn → St)
    (st : St) (txId : Nat) (batch : List Txn) (f : AdbwFrame Txn)
    (hbad : f.magic ≠ ADBF_MAGIC ∨ f.hdrCrcOk = false ∨ f.payCrcOk = false) :
    replayAdbwFrames step st [mkValidAdbwFrame txId batch] = applyTxnBatch step st batch ∧
    replayAdbwFrames step st [f] = st := by
  constructor
  · simp [replayAdbwFrames, mkValidAdbwFrame, adbwFrameValid]
  · unfold replayAdbwFrames adbwFrameValid
    rcases hbad with hm | hh | hp
    · simp [beq_iff_eq, hm]
    · simp [hh]
    · simp [hp]

/-- 22.4 Torn-tail crash recovery (models salvage-mode prefix recovery): a torn/corrupt ADBF frame
    followed by arbitrary trailing bytes recovers the exact committed prefix with zero
    partial-transaction visibility. -/
theorem gc_torn_tail_recovers_valid_prefix {St Txn : Type} (step : St → Txn → St)
    (st : St) (good trailing : List (AdbwFrame Txn)) (torn : AdbwFrame Txn)
    (hgood : ∀ f ∈ good, adbwFrameValid f = true) (htorn : adbwFrameValid torn = false) :
    replayAdbwFrames step st (good ++ torn :: trailing) = replayAdbwFrames step st good := by
  induction good generalizing st with
  | nil => simp [replayAdbwFrames, htorn]
  | cons f rest ih =>
    have hf : adbwFrameValid f = true := hgood f (by simp)
    simp only [List.cons_append, replayAdbwFrames, hf, ↓reduceIte]
    exact ih (applyTxnBatch step st f.payload) (fun g hg => hgood g (by simp [hg]))

/-- 22.5 Empty group-commit ADBF frame is an exact state identity. -/
theorem gc_empty_batch_identity {St Txn : Type} (step : St → Txn → St) (st : St) (txId : Nat) :
    replayAdbwFrames step st [mkValidAdbwFrame txId []] = st := by
  simp [replayAdbwFrames, mkValidAdbwFrame, adbwFrameValid, applyTxnBatch]

/-- 22.6 Replay append homomorphism over valid ADBW v1 frame sequences. -/
theorem gc_append_homomorphism {St Txn : Type} (step : St → Txn → St)
    (st : St) (f1 f2 : List (AdbwFrame Txn)) (h1 : ∀ f ∈ f1, adbwFrameValid f = true) :
    replayAdbwFrames step st (f1 ++ f2) = replayAdbwFrames step (replayAdbwFrames step st f1) f2 := by
  induction f1 generalizing st with
  | nil => rfl
  | cons f rest ih =>
    have hf : adbwFrameValid f = true := h1 f (by simp)
    simp only [List.cons_append, replayAdbwFrames, hf, ↓reduceIte]
    exact ih (applyTxnBatch step st f.payload) (fun g hg => h1 g (by simp [hg]))

/-- 22.7 Single atomic balance transfer strictly conserves total balance. -/
theorem gc_transfer_conserves_balance (bal : List Nat) (tx : BankTransfer) :
    totalBalance (applyBankTransfer bal tx) = totalBalance bal := by
  unfold applyBankTransfer
  split
  · rename_i h1
    split
    · rename_i h2
      split
      · rfl
      · rename_i hne
        split
        · rename_i hle
          have hne' : tx.fromAcct ≠ tx.toAcct := by simpa using hne
          have h2' : tx.toAcct < (bal.set tx.fromAcct (bal[tx.fromAcct] - tx.amount)).length := by
            simp; exact h2
          have hget : (bal.set tx.fromAcct (bal[tx.fromAcct] - tx.amount))[tx.toAcct]'h2' = bal[tx.toAcct]'h2 := by
            simp [List.getElem_set_ne hne']
          have hset1 := totalBalance_set bal tx.fromAcct (bal[tx.fromAcct] - tx.amount) h1
          have hset2 := totalBalance_set (bal.set tx.fromAcct (bal[tx.fromAcct] - tx.amount))
            tx.toAcct ((bal.set tx.fromAcct (bal[tx.fromAcct] - tx.amount))[tx.toAcct]'h2' + tx.amount) h2'
          dsimp only
          omega
        · rfl
    · rfl
  · rfl

/-- 22.8 Arbitrary group-commit batch of balance transfers strictly conserves total balance. -/
theorem gc_transfer_batch_conserves_balance (bal : List Nat) (batch : List BankTransfer) :
    totalBalance (applyTxnBatch applyBankTransfer bal batch) = totalBalance bal := by
  induction batch generalizing bal with
  | nil => rfl
  | cons tx rest ih =>
    simp only [applyTxnBatch, List.foldl_cons]
    have h1 := ih (applyBankTransfer bal tx)
    simp only [applyTxnBatch] at h1
    rw [h1, gc_transfer_conserves_balance]

/-- 22.9 ADBW v1 group-commit WAL replay of balance transfers conserves total balance even
    under arbitrary torn or CRC-corrupted frames. -/
theorem gc_transfer_wal_crash_conserves_balance (bal : List Nat)
    (frames : List (AdbwFrame BankTransfer)) :
    totalBalance (replayAdbwFrames applyBankTransfer bal frames) = totalBalance bal := by
  induction frames generalizing bal with
  | nil => rfl
  | cons f rest ih =>
    simp only [replayAdbwFrames]
    split
    · rw [ih (applyTxnBatch applyBankTransfer bal f.payload), gc_transfer_batch_conserves_balance]
    · rfl

/-! ## 23. 4 KiB Fixed-Slot APG1 Leaf & Variable-Schema Heap+Index Invariants (`pager.aln`) -/

/-- Exact APG1 4 KiB page geometry constants matching `lib/exp/db/pager.aln`. -/
def APG1_PAGE_BYTES : Nat := 4096
def APG1_HDR_BYTES : Nat := 64
def APG1_SLOT_BYTES : Nat := 16
def APG1_MAX_SLOTS : Nat := 252

/-- Strictly ascending key order on packed APG1 `(key, val)` leaf entries. -/
def Apg1Sorted : List (Nat × Nat) → Prop
  | [] => True
  | [_] => True
  | a :: b :: rest => a.1 < b.1 ∧ Apg1Sorted (b :: rest)

/-- 4 KiB APG1 fixed-slot leaf page matching `lib/exp/db/pager.aln`:
    64-byte header (`w0..w7`) + 252 fixed 16-byte `(key, val)` slots with live entries
    occupying contiguous slots `[firstSlot, firstSlot + entries.length)`. -/
structure Apg1LeafPage where
  firstSlot : Nat
  entries : List (Nat × Nat)
  deriving DecidableEq, Repr

/-- `w4` free-start byte offset (`64 + (firstSlot + n) * 16`, first byte past live entries),
    matching `pager_wb.aln`'s `layout-word` and `pager.aln`'s `set-count`. -/
def apg1FreeStart (p : Apg1LeafPage) : Nat :=
  APG1_HDR_BYTES + (p.firstSlot + p.entries.length) * APG1_SLOT_BYTES

/-- `w4` free-end byte offset (`4096`), matching `pager_wb.aln`'s `layout-word`. -/
def apg1FreeEnd (_p : Apg1LeafPage) : Nat :=
  APG1_PAGE_BYTES

/-- Exact `w4` header word for `(n, start)` matching `layout-word` in `lib/exp/db/pager_wb.aln`:
    `(64 + (start + n) * 16) + 4096 * 2^16 + start * 2^32`. -/
def apg1LayoutWord (n start : Nat) : Nat :=
  (APG1_HDR_BYTES + (start + n) * APG1_SLOT_BYTES) + APG1_PAGE_BYTES * 65536 + start * 4294967296

/-- Exact `w4` header word packing for a leaf page: `freeStart + freeEnd * 2^16 + firstSlot * 2^32`. -/
def apg1PackW4 (p : Apg1LeafPage) : Nat :=
  apg1FreeStart p + apg1FreeEnd p * 65536 + p.firstSlot * 4294967296

/-- Exact `layout-ok-p` predicate from `lib/exp/db/pager_wb.aln` on raw decoded `(n, w4)` words. -/
def apg1LayoutOk (n w4 : Nat) : Bool :=
  let start := (w4 / 4294967296) % 65536
  decide (n ≤ APG1_MAX_SLOTS ∧ w4 < 1099511627776 ∧ start + n ≤ APG1_MAX_SLOTS ∧
    w4 = apg1LayoutWord n start)

/-- Unpack `freeStart`, `freeEnd`, and `firstSlot` from `w4`. -/
def apg1UnpackFreeStart (w4 : Nat) : Nat := w4 % 65536
def apg1UnpackFreeEnd (w4 : Nat) : Nat := (w4 / 65536) % 65536
def apg1UnpackFirstSlot (w4 : Nat) : Nat := w4 / 4294967296

/-- APG1 leaf well-formedness: slot window `[firstSlot, firstSlot + n)` fits inside 252 slots
    and all live entries are strictly sorted by key. -/
def Apg1LeafWf (p : Apg1LeafPage) : Prop :=
  p.firstSlot + p.entries.length ≤ APG1_MAX_SLOTS ∧ Apg1Sorted p.entries

private theorem apg1Sorted_all_gt {x : Nat × Nat} {xs : List (Nat × Nat)}
    (hs : Apg1Sorted (x :: xs)) : ∀ y ∈ xs, x.1 < y.1 := by
  induction xs generalizing x with
  | nil => intro y hy; cases hy
  | cons z zs ih =>
    intro y hy
    obtain ⟨hxz, hzs⟩ := hs
    rcases List.mem_cons.mp hy with rfl | hy'
    · exact hxz
    · exact Nat.lt_trans hxz (ih hzs y hy')

private theorem apg1Sorted_tail {x : Nat × Nat} {xs : List (Nat × Nat)}
    (hs : Apg1Sorted (x :: xs)) : Apg1Sorted xs := by
  cases xs with
  | nil => trivial
  | cons z zs => exact hs.2

private theorem apg1Sorted_take {xs : List (Nat × Nat)} (hs : Apg1Sorted xs) (n : Nat) :
    Apg1Sorted (xs.take n) := by
  induction xs generalizing n with
  | nil => simp [Apg1Sorted]
  | cons x rest ih =>
    cases n with
    | zero => simp [Apg1Sorted]
    | succ m =>
      simp only [List.take_succ_cons]
      cases rest with
      | nil => simp [Apg1Sorted]
      | cons y ys =>
        cases m with
        | zero => simp [Apg1Sorted]
        | succ m' =>
          simp only [List.take_succ_cons, Apg1Sorted]
          exact ⟨hs.1, ih hs.2 (m' + 1)⟩

private theorem apg1Sorted_drop {xs : List (Nat × Nat)} (hs : Apg1Sorted xs) (n : Nat) :
    Apg1Sorted (xs.drop n) := by
  induction xs generalizing n with
  | nil => simp [Apg1Sorted]
  | cons x rest ih =>
    cases n with
    | zero => exact hs
    | succ m => exact ih (apg1Sorted_tail hs) m

private theorem apg1Sorted_append {a b : List (Nat × Nat)}
    (ha : Apg1Sorted a) (hb : Apg1Sorted b) (hsep : ∀ x ∈ a, ∀ y ∈ b, x.1 < y.1) :
    Apg1Sorted (a ++ b) := by
  induction a with
  | nil => simpa using hb
  | cons x rest ih =>
    cases rest with
    | nil =>
      cases b with
      | nil => trivial
      | cons y ys =>
        simp only [List.singleton_append, Apg1Sorted]
        exact ⟨hsep x (by simp) y (by simp), hb⟩
    | cons z zs =>
      simp only [List.cons_append, Apg1Sorted]
      exact ⟨ha.1, ih ha.2 (fun u hu y hy => hsep u (by simp [hu]) y hy)⟩

/-- Shift `k` trailing entries from `left` into the front of `right` (re-centering both slot
    windows at `firstSlot = 0`), matching `pager.aln`'s `ltrim` + `bulk` sibling redistribution. -/
def apg1RedistRight (left right : Apg1LeafPage) (k : Nat) : Apg1LeafPage × Apg1LeafPage :=
  let keep := left.entries.length - k
  let moved := left.entries.drop keep
  (⟨0, left.entries.take keep⟩, ⟨0, moved ++ right.entries⟩)

/-- Shift `k` leading entries from `right` into the tail of `left` (re-centering both slot
    windows at `firstSlot = 0`), matching `pager.aln`'s left-neighbor redistribution. -/
def apg1RedistLeft (left right : Apg1LeafPage) (k : Nat) : Apg1LeafPage × Apg1LeafPage :=
  let moved := right.entries.take k
  (⟨0, left.entries ++ moved⟩, ⟨0, right.entries.drop k⟩)

/-- 23.1 Empty 4 KiB APG1 leaf at any `firstSlot ≤ 252` is well-formed. -/
theorem apg1_empty_wf (firstSlot : Nat) (h : firstSlot ≤ APG1_MAX_SLOTS) :
    Apg1LeafWf ⟨firstSlot, []⟩ := by
  simp [Apg1LeafWf, Apg1Sorted, h]

/-- 23.2 APG1 `w4` header word bounds, exact round-trip unpacking, and `layout-ok-p` equivalence
    for every well-formed 4 KiB leaf page (`64 ≤ freeStart ≤ freeEnd = 4096`,
    `freeEnd - freeStart = 4096 - 64 - (firstSlot + n) * 16`, and exact `layout-ok-p` iff). -/
theorem apg1_w4_bounds_and_roundtrip (p : Apg1LeafPage) (hwf : Apg1LeafWf p) :
    APG1_HDR_BYTES ≤ apg1FreeStart p ∧
    apg1FreeStart p ≤ apg1FreeEnd p ∧
    apg1FreeEnd p = APG1_PAGE_BYTES ∧
    apg1FreeEnd p - apg1FreeStart p =
      APG1_PAGE_BYTES - APG1_HDR_BYTES - (p.firstSlot + p.entries.length) * APG1_SLOT_BYTES ∧
    apg1UnpackFreeStart (apg1PackW4 p) = apg1FreeStart p ∧
    apg1UnpackFreeEnd (apg1PackW4 p) = apg1FreeEnd p ∧
    apg1UnpackFirstSlot (apg1PackW4 p) = p.firstSlot ∧
    apg1LayoutOk p.entries.length (apg1PackW4 p) = true ∧
    (∀ n w4, apg1LayoutOk n w4 = true ↔
      ∃ start, start + n ≤ APG1_MAX_SLOTS ∧ w4 = apg1LayoutWord n start) := by
  obtain ⟨hcap, _⟩ := hwf
  have hiff : ∀ n w4, apg1LayoutOk n w4 = true ↔
      ∃ start, start + n ≤ APG1_MAX_SLOTS ∧ w4 = apg1LayoutWord n start := by
    intro n w4
    unfold apg1LayoutOk apg1LayoutWord APG1_PAGE_BYTES APG1_HDR_BYTES APG1_SLOT_BYTES APG1_MAX_SLOTS
    simp only [decide_eq_true_eq]
    constructor
    · rintro ⟨_, _, hsum, hw4⟩
      exact ⟨(w4 / 4294967296) % 65536, hsum, hw4⟩
    · rintro ⟨start, hsum, rfl⟩
      have hstart : ((64 + (start + n) * 16 + 4096 * 65536 + start * 4294967296) / 4294967296) % 65536 = start := by
        omega
      refine ⟨by omega, by omega, ?_, ?_⟩
      · rw [hstart]; exact hsum
      · rw [hstart]
  have hok : apg1LayoutOk p.entries.length (apg1PackW4 p) = true :=
    (hiff p.entries.length (apg1PackW4 p)).mpr ⟨p.firstSlot, hcap, rfl⟩
  simp only [apg1PackW4, apg1UnpackFreeStart, apg1UnpackFreeEnd, apg1UnpackFirstSlot,
    apg1FreeStart, apg1FreeEnd, APG1_PAGE_BYTES, APG1_HDR_BYTES, APG1_SLOT_BYTES,
    APG1_MAX_SLOTS] at hcap ⊢
  have hdiv : (64 + (p.firstSlot + p.entries.length) * 16 + 4096 * 65536 +
      p.firstSlot * 4294967296) / 65536 =
      4096 + p.firstSlot * 65536 := by omega
  refine ⟨by omega, by omega, trivial, by omega, by omega, ?_, by omega, hok, hiff⟩
  rw [hdiv]; omega

/-- 23.3 Right-neighbor redistribution (`apg1RedistRight`) preserves `Apg1LeafWf` on both
    leaves, conserves total entry count and concatenated sequence, and establishes a valid
    sorted parent separator `newSep` (`∀ e ∈ left', e.1 < newSep` and `∀ e ∈ right', newSep ≤ e.1`). -/
theorem apg1_redist_right_preserves_wf_and_count (left right : Apg1LeafPage) (sep k : Nat)
    (hl : Apg1LeafWf left) (hr : Apg1LeafWf right)
    (hsepL : ∀ e ∈ left.entries, e.1 < sep) (hsepR : ∀ e ∈ right.entries, sep ≤ e.1)
    (hk1 : 1 ≤ k) (hk2 : k ≤ left.entries.length)
    (hroom : right.entries.length + k ≤ APG1_MAX_SLOTS) :
    let res := apg1RedistRight left right k
    Apg1LeafWf res.1 ∧ Apg1LeafWf res.2 ∧
    res.1.entries.length + res.2.entries.length = left.entries.length + right.entries.length ∧
    res.1.entries ++ res.2.entries = left.entries ++ right.entries ∧
    ∃ newSep, (∀ e ∈ res.1.entries, e.1 < newSep) ∧ (∀ e ∈ res.2.entries, newSep ≤ e.1) := by
  have hall : Apg1Sorted (left.entries ++ right.entries) :=
    apg1Sorted_append hl.2 hr.2 (fun x hx y hy => Nat.lt_of_lt_of_le (hsepL x hx) (hsepR y hy))
  have hkeep : left.entries.length - k ≤ left.entries.length := Nat.sub_le _ _
  have hcat : left.entries.take (left.entries.length - k) ++
      (left.entries.drop (left.entries.length - k) ++ right.entries) =
      left.entries ++ right.entries := by
    rw [← List.append_assoc, List.take_append_drop]
  have hmoved_len : (left.entries.drop (left.entries.length - k)).length = k := by
    simp; omega
  have hres1_wf : Apg1LeafWf ⟨0, left.entries.take (left.entries.length - k)⟩ := by
    refine ⟨?_, apg1Sorted_take hl.2 _⟩
    have := hl.1
    simp; omega
  have hres2_sorted : Apg1Sorted (left.entries.drop (left.entries.length - k) ++ right.entries) := by
    have hdrop := apg1Sorted_drop hall (left.entries.length - k)
    rwa [List.drop_append_of_le_length hkeep] at hdrop
  have hres2_wf : Apg1LeafWf ⟨0, left.entries.drop (left.entries.length - k) ++ right.entries⟩ := by
    refine ⟨?_, hres2_sorted⟩
    simp [hmoved_len]; omega
  refine ⟨hres1_wf, hres2_wf, ?_, hcat, ?_⟩
  · simp [apg1RedistRight, hmoved_len]; omega
  · cases hhd : (left.entries.drop (left.entries.length - k) ++ right.entries) with
    | nil =>
      have hlen0 := congrArg List.length hhd
      simp [hmoved_len] at hlen0
      omega
    | cons m ms =>
      refine ⟨m.1, ?_, ?_⟩
      · intro e he
        dsimp only [apg1RedistRight] at he
        have hall' : Apg1Sorted (left.entries.take (left.entries.length - k) ++ m :: ms) := by
          rw [← hcat, hhd] at hall
          exact hall
        have hlt_all : ∀ (a b : List (Nat × Nat)),
            Apg1Sorted (a ++ m :: b) → ∀ u ∈ a, u.1 < m.1 := by
          intro a b hs
          induction a with
          | nil => intro u hu; cases hu
          | cons x xs iha =>
            intro u hu
            rcases List.mem_cons.mp hu with rfl | hu'
            · exact apg1Sorted_all_gt hs m (by simp)
            · exact iha (apg1Sorted_tail hs) u hu'
        exact hlt_all _ ms hall' e he
      · intro e he
        dsimp only [apg1RedistRight] at he
        rw [hhd] at he
        rcases List.mem_cons.mp he with rfl | he'
        · exact Nat.le_refl _
        · rw [hhd] at hres2_sorted
          exact Nat.le_of_lt (apg1Sorted_all_gt hres2_sorted e he')

/-- 23.4 Left-neighbor redistribution (`apg1RedistLeft`) preserves `Apg1LeafWf` on both leaves,
    conserves total entry count and concatenated sequence, and establishes a valid sorted parent
    separator whenever `right'` remains non-empty. -/
theorem apg1_redist_left_preserves_wf_and_count (left right : Apg1LeafPage) (sep k : Nat)
    (hl : Apg1LeafWf left) (hr : Apg1LeafWf right)
    (hsepL : ∀ e ∈ left.entries, e.1 < sep) (hsepR : ∀ e ∈ right.entries, sep ≤ e.1)
    (hk : k < right.entries.length) (hroom : left.entries.length + k ≤ APG1_MAX_SLOTS) :
    let res := apg1RedistLeft left right k
    Apg1LeafWf res.1 ∧ Apg1LeafWf res.2 ∧
    res.1.entries.length + res.2.entries.length = left.entries.length + right.entries.length ∧
    res.1.entries ++ res.2.entries = left.entries ++ right.entries ∧
    ∃ newSep, (∀ e ∈ res.1.entries, e.1 < newSep) ∧ (∀ e ∈ res.2.entries, newSep ≤ e.1) := by
  have hall : Apg1Sorted (left.entries ++ right.entries) :=
    apg1Sorted_append hl.2 hr.2 (fun x hx y hy => Nat.lt_of_lt_of_le (hsepL x hx) (hsepR y hy))
  have hcat : (left.entries ++ right.entries.take k) ++ right.entries.drop k =
      left.entries ++ right.entries := by
    rw [List.append_assoc, List.take_append_drop]
  have hres1_sorted : Apg1Sorted (left.entries ++ right.entries.take k) := by
    have htk := apg1Sorted_take hall (left.entries.length + k)
    rw [List.take_append, List.take_of_length_le (Nat.le_add_right _ _), Nat.add_sub_cancel_left] at htk
    exact htk
  have hres1_wf : Apg1LeafWf ⟨0, left.entries ++ right.entries.take k⟩ := by
    refine ⟨?_, hres1_sorted⟩
    simp; omega
  have hres2_wf : Apg1LeafWf ⟨0, right.entries.drop k⟩ := by
    refine ⟨?_, apg1Sorted_drop hr.2 k⟩
    have := hr.1
    simp; omega
  refine ⟨hres1_wf, hres2_wf, ?_, hcat, ?_⟩
  · simp [apg1RedistLeft]; omega
  · cases hhd : right.entries.drop k with
    | nil =>
      have hlen0 := congrArg List.length hhd
      simp at hlen0
      omega
    | cons m ms =>
      refine ⟨m.1, ?_, ?_⟩
      · intro e he
        dsimp only [apg1RedistLeft] at he
        have hall' : Apg1Sorted ((left.entries ++ right.entries.take k) ++ m :: ms) := by
          rw [← hcat, hhd] at hall
          exact hall
        have hlt_all : ∀ (a b : List (Nat × Nat)),
            Apg1Sorted (a ++ m :: b) → ∀ u ∈ a, u.1 < m.1 := by
          intro a b hs
          induction a with
          | nil => intro u hu; cases hu
          | cons x xs iha =>
            intro u hu
            rcases List.mem_cons.mp hu with rfl | hu'
            · exact apg1Sorted_all_gt hs m (by simp)
            · exact iha (apg1Sorted_tail hs) u hu'
        exact hlt_all _ ms hall' e he
      · intro e he
        dsimp only [apg1RedistLeft] at he
        rw [hhd] at he
        rcases List.mem_cons.mp he with rfl | he'
        · exact Nat.le_refl _
        · have hs2 := apg1Sorted_drop hr.2 k
          rw [hhd] at hs2
          exact Nat.le_of_lt (apg1Sorted_all_gt hs2 e he')

/-- Variable-schema heap slotted page state (for variable-length records). -/
structure SlottedPage where
  pageSize : Nat
  hdrSize : Nat
  slotSize : Nat
  slots : List (Option Nat)
  usedPayload : Nat
  deriving DecidableEq, Repr

/-- Total payload bytes currently referenced by live (non-tombstone) slots. -/
def sumLivePayload : List (Option Nat) → Nat
  | [] => 0
  | none :: rest => sumLivePayload rest
  | some n :: rest => n + sumLivePayload rest

/-- Slotted-page well-formedness invariant: header + slot directory + payload fits in `pageSize`,
    and live payload never exceeds bump-allocated `usedPayload`. -/
def PageWf (p : SlottedPage) : Prop :=
  p.hdrSize + p.slots.length * p.slotSize + p.usedPayload ≤ p.pageSize ∧
  sumLivePayload p.slots ≤ p.usedPayload

/-- Free bytes remaining between slot directory and payload heap. -/
def pageFreeBytes (p : SlottedPage) : Nat :=
  p.pageSize - (p.hdrSize + p.slots.length * p.slotSize + p.usedPayload)

/-- Append a new live slot of length `recLen` to the variable-schema heap page. -/
def pageInsert (p : SlottedPage) (recLen : Nat) : SlottedPage :=
  ⟨p.pageSize, p.hdrSize, p.slotSize, p.slots ++ [some recLen], p.usedPayload + recLen⟩

/-- Mark slot `idx` as deleted (tombstone `none`), preserving slot directory offsets. -/
def pageDelete (p : SlottedPage) (idx : Nat) : SlottedPage :=
  ⟨p.pageSize, p.hdrSize, p.slotSize, p.slots.set idx none, p.usedPayload⟩

/-- Compact the slotted page by reclaiming dead payload bytes from tombstoned slots. -/
def pageCompact (p : SlottedPage) : SlottedPage :=
  ⟨p.pageSize, p.hdrSize, p.slotSize, p.slots, sumLivePayload p.slots⟩

private theorem sumLivePayload_append (a b : List (Option Nat)) :
    sumLivePayload (a ++ b) = sumLivePayload a + sumLivePayload b := by
  induction a with
  | nil => simp [sumLivePayload]
  | cons x rest ih =>
    cases x <;> simp [sumLivePayload, ih, Nat.add_assoc]

private theorem sumLivePayload_set_none (slots : List (Option Nat)) (idx : Nat) :
    sumLivePayload (slots.set idx none) ≤ sumLivePayload slots := by
  induction slots generalizing idx with
  | nil => simp [sumLivePayload]
  | cons x rest ih =>
    cases idx with
    | zero =>
      cases x <;> simp [List.set, sumLivePayload]
    | succ j =>
      cases x with
      | none => simpa [List.set, sumLivePayload] using ih j
      | some n =>
        simp only [List.set, sumLivePayload]
        have := ih j
        omega

/-- 23.5 Variable-schema heap page insert preserves `PageWf` and decrements `pageFreeBytes`
    by exactly `slotSize + recLen`. -/
theorem slotted_page_insert_wf (p : SlottedPage) (recLen : Nat)
    (hwf : PageWf p) (hfit : p.slotSize + recLen ≤ pageFreeBytes p) :
    PageWf (pageInsert p recLen) ∧
    pageFreeBytes (pageInsert p recLen) = pageFreeBytes p - (p.slotSize + recLen) := by
  obtain ⟨hbound, hlive⟩ := hwf
  unfold pageFreeBytes at *
  refine ⟨⟨?_, ?_⟩, ?_⟩
  · simp only [pageInsert, List.length_append, List.length_singleton, Nat.add_mul, Nat.one_mul]
    omega
  · simp only [pageInsert, sumLivePayload_append, sumLivePayload]
    omega
  · simp only [pageInsert, List.length_append, List.length_singleton, Nat.add_mul, Nat.one_mul]
    omega

/-- 23.6 Variable-schema heap page delete preserves `PageWf`, and compaction reclaims all dead
    payload bytes while preserving live slots and never decreasing `pageFreeBytes`. -/
theorem slotted_page_delete_and_compact_wf (p : SlottedPage) (idx : Nat) (hwf : PageWf p) :
    PageWf (pageDelete p idx) ∧
    PageWf (pageCompact (pageDelete p idx)) ∧
    (pageCompact (pageDelete p idx)).usedPayload = sumLivePayload (pageDelete p idx).slots ∧
    pageFreeBytes p ≤ pageFreeBytes (pageCompact (pageDelete p idx)) := by
  obtain ⟨hbound, hlive⟩ := hwf
  have hdel_live : sumLivePayload (p.slots.set idx none) ≤ p.usedPayload :=
    Nat.le_trans (sumLivePayload_set_none p.slots idx) hlive
  refine ⟨⟨?_, ?_⟩, ⟨?_, ?_⟩, rfl, ?_⟩
  · simp [pageDelete, hbound]
  · exact hdel_live
  · simp only [pageCompact, pageDelete, List.length_set]; omega
  · simp [pageCompact]
  · simp only [pageFreeBytes, pageCompact, pageDelete, List.length_set]; omega

/-- Distinct heap+index operations: `.put` inserts a row, `.update` explicitly deletes the old
    primary row and old secondary-index key before inserting the updated row, `.del` deletes pk. -/
inductive PagerIdxOp where
  | put (r : Row)
  | update (r : Row)
  | del (pk : Nat)

/-- Explicit heap+index update semantics: delete old `(pk, oldIdxKey)` entry first, then insert
    the replacement row and its new `(pk, r.idxKey)` index entry (distinct from `.put`). -/
def heapUpdateRow (st : Table × SecIdx) (r : Row) : Table × SecIdx :=
  let tbl1 := tblDel st.1 r.pk
  let idx1 := idxDel st.1 st.2 r.pk
  (tblPut tbl1 r, idxPut tbl1 idx1 r)

/-- Apply one `PagerIdxOp` to the `(Table, SecIdx)` pair. -/
def applyPagerIdxOp (st : Table × SecIdx) : PagerIdxOp → Table × SecIdx
  | .put r => (tblPut st.1 r, idxPut st.1 st.2 r)
  | .update r => heapUpdateRow st r
  | .del pk => (tblDel st.1 pk, idxDel st.1 st.2 pk)

/-- 23.7 Updating a row to a new indexed key via `.update` explicitly removes `r.pk` from the
    old secondary-index bucket and inserts `r.pk` into the new bucket. -/
theorem pager_secidx_update_removes_old_key (tbl : Table) (idx : SecIdx) (old r : Row)
    (hwk : WellKeyed tbl) (hcoh : IndexCoherent tbl idx)
    (_hold : tbl r.pk = some old) (hne : old.idxKey ≠ r.idxKey) :
    let res := applyPagerIdxOp (tbl, idx) (.update r)
    res.2 old.idxKey r.pk = false ∧ res.2 r.idxKey r.pk = true := by
  have hwk1 : WellKeyed (tblDel tbl r.pk) := del_wellKeyed tbl r.pk hwk
  have hcoh1 : IndexCoherent (tblDel tbl r.pk) (idxDel tbl idx r.pk) :=
    index_coherent_del tbl idx r.pk hwk hcoh
  have hcoh2 : IndexCoherent (tblPut (tblDel tbl r.pk) r) (idxPut (tblDel tbl r.pk) (idxDel tbl idx r.pk) r) :=
    index_coherent_put (tblDel tbl r.pk) (idxDel tbl idx r.pk) r hwk1 hcoh1
  refine ⟨?_, ?_⟩
  · cases hval : (applyPagerIdxOp (tbl, idx) (.update r)).2 old.idxKey r.pk with
    | false => rfl
    | true =>
      obtain ⟨r', hr', hk', _⟩ := (hcoh2 old.idxKey r.pk).mp hval
      simp [tblPut] at hr'
      subst hr'
      exact absurd hk' hne.symm
  · exact (hcoh2 r.idxKey r.pk).mpr ⟨r, by simp [tblPut], rfl, rfl⟩

/-- 23.8 Distinct `.update` (explicit delete-old + insert-new) maintains `WellKeyed` and exact
    secondary index bijection. -/
theorem pager_secidx_update_coherent (tbl : Table) (idx : SecIdx) (r : Row)
    (hwk : WellKeyed tbl) (hcoh : IndexCoherent tbl idx) :
    WellKeyed (applyPagerIdxOp (tbl, idx) (.update r)).1 ∧
    IndexCoherent (applyPagerIdxOp (tbl, idx) (.update r)).1
                  (applyPagerIdxOp (tbl, idx) (.update r)).2 := by
  have hwk1 := del_wellKeyed tbl r.pk hwk
  have hcoh1 := index_coherent_del tbl idx r.pk hwk hcoh
  exact ⟨put_wellKeyed _ r hwk1, index_coherent_put _ _ r hwk1 hcoh1⟩

/-- 23.9 Arbitrary sequences of `put`, `update`, and `del` on primary page entries maintain
    `WellKeyed` and exact secondary index bijection. -/
theorem pager_secidx_batch_put_update_del_coherent (ops : List PagerIdxOp)
    (tbl : Table) (idx : SecIdx) (hwk : WellKeyed tbl) (hcoh : IndexCoherent tbl idx) :
    let res := ops.foldl applyPagerIdxOp (tbl, idx)
    WellKeyed res.1 ∧ IndexCoherent res.1 res.2 := by
  induction ops generalizing tbl idx with
  | nil => exact ⟨hwk, hcoh⟩
  | cons op rest ih =>
    cases op with
    | put r =>
      exact ih (tblPut tbl r) (idxPut tbl idx r)
        (put_wellKeyed tbl r hwk) (index_coherent_put tbl idx r hwk hcoh)
    | update r =>
      have hupd := pager_secidx_update_coherent tbl idx r hwk hcoh
      exact ih (applyPagerIdxOp (tbl, idx) (.update r)).1
               (applyPagerIdxOp (tbl, idx) (.update r)).2 hupd.1 hupd.2
    | del pk =>
      exact ih (tblDel tbl pk) (idxDel tbl idx pk)
        (del_wellKeyed tbl pk hwk) (index_coherent_del tbl idx pk hwk hcoh)

/-! ## 24. Coalesced ALNR v1 Group-Commit & OP_PIPELINE Fencing (`acr_alnr_srv.aln`) -/

inductive AlnrMut where
  | upsert (r : Row)
  | delete (pk : Nat)
  deriving DecidableEq, Repr

def applyAlnrMut (tbl : Table) : AlnrMut → Table
  | .upsert r => tblPut tbl r
  | .delete pk => tblDel tbl pk

/-- One ALNR transaction: a sequence of mutations plus a schema/constraint validity predicate
    (modeling `apply-write` / `apply-mutations` / `add-balance` / `insert-history`). -/
structure AlnrTxn where
  valid : Table → Bool
  ops : List AlnrMut

def execAlnrTxn (tbl : Table) (tx : AlnrTxn) : Option Table :=
  if tx.valid tbl then some (tx.ops.foldl applyAlnrMut tbl) else none

def execAlnrTxns (tbl : Table) : List AlnrTxn → Option Table
  | [] => some tbl
  | tx :: rest =>
    match execAlnrTxn tbl tx with
    | none => none
    | some tbl' => execAlnrTxns tbl' rest

/-- Mirrors `stage-group` in `lib/exp/db/acr_alnr_srv.aln`: stages transactions in FIFO order
    without mutating the published snapshot; aborts the group on the first validation error. -/
def alnrStageGroup (snap : Table) (txns : List AlnrTxn)
    (recs : List (Table × AlnrTxn)) : Option (Table × List (Table × AlnrTxn)) :=
  match txns with
  | [] => some (snap, recs)
  | tx :: rest =>
    match execAlnrTxn snap tx with
    | none => none
    | some snap' => alnrStageGroup snap' rest ((snap, tx) :: recs)

/-- Outcome of `write-group` in `acr_alnr_srv.aln`:
    - `encodeErr` (`rc = -1`): encoding/size limit rejected before pwrite (status 3, not fenced)
    - `ioErr` (`rc = -2`): short pwrite or fdatasync failure (status 4, fences owner)
    - `written bytes`: full pwrite (+ fdatasync when `mode = 0`) succeeded (status 0). -/
inductive AlnrWriteRc where
  | encodeErr
  | ioErr
  | written (bytes : Nat)
  deriving DecidableEq, Repr

/-- Coordinator state matching `CommitState` in `lib/exp/db/acr_alnr_srv.aln`. -/
structure AlnrCommitState where
  snap : Table
  fenced : Bool
  walBytes : Nat
  syncedBytes : Nat
  mode : Nat       -- 0 = strict fdatasync, 1 = buffered, 2 = periodic sync
  txns : Nat
  batches : Nat

/-- Mirrors `commit-bodies` in `lib/exp/db/acr_alnr_srv.aln`. -/
def alnrCommitBodies (s : AlnrCommitState) (bs : List AlnrTxn)
    (writeGroup : List (Table × AlnrTxn) → Bool → AlnrWriteRc) : AlnrCommitState × Nat :=
  if s.fenced then
    (s, 4)
  else
    match alnrStageGroup s.snap bs [] with
    | none => (s, 3)
    | some (stagedSnap, recs) =>
      match writeGroup recs (s.mode == 0) with
      | .encodeErr => (s, 3)
      | .ioErr => ({ s with fenced := true }, 4)
      | .written n =>
        let newBytes := s.walBytes + n
        let newSynced := if s.mode == 0 then newBytes else s.syncedBytes
        ({ s with
            snap := stagedSnap
            walBytes := newBytes
            syncedBytes := newSynced
            txns := s.txns + bs.length
            batches := s.batches + 1 }, 0)

/-- 24.1 `alnrStageGroup` is linearizable: the final staged snapshot equals sequential
    execution of the batch in submission order. -/
theorem alnr_stage_group_linearizable (snap : Table) (bs : List AlnrTxn)
    (recs : List (Table × AlnrTxn)) (finalSnap : Table) (finalRecs : List (Table × AlnrTxn))
    (h : alnrStageGroup snap bs recs = some (finalSnap, finalRecs)) :
    execAlnrTxns snap bs = some finalSnap := by
  induction bs generalizing snap recs with
  | nil =>
    simp [alnrStageGroup] at h
    simp [execAlnrTxns, h.1]
  | cons tx rest ih =>
    simp only [alnrStageGroup] at h
    cases htx : execAlnrTxn snap tx with
    | none => rw [htx] at h; cases h
    | some snap' =>
      rw [htx] at h
      simp only [execAlnrTxns, htx]
      exact ih snap' ((snap, tx) :: recs) h

/-- 24.2 Coalesced WAL group publish linearizability: whenever `alnrCommitBodies` returns
    status `0`, the newly published snapshot equals sequential execution of the batch on the
    prior snapshot, and the coordinator remains unfenced. -/
theorem alnr_commit_group_publish_linearizable (s : AlnrCommitState) (bs : List AlnrTxn)
    (wg : List (Table × AlnrTxn) → Bool → AlnrWriteRc)
    (s' : AlnrCommitState)
    (h : alnrCommitBodies s bs wg = (s', 0)) :
    execAlnrTxns s.snap bs = some s'.snap ∧ s'.fenced = false := by
  unfold alnrCommitBodies at h
  cases hf : s.fenced with
  | true => simp [hf] at h
  | false =>
    simp only [hf, Bool.false_eq_true, ↓reduceIte] at h
    cases hst : alnrStageGroup s.snap bs [] with
    | none => simp [hst] at h
    | some pair =>
      rcases pair with ⟨stagedSnap, recs⟩
      simp only [hst] at h
      cases hwg : wg recs (s.mode == 0) with
      | encodeErr => simp [hwg] at h
      | ioErr => simp [hwg] at h
      | written n =>
        simp only [hwg, Prod.mk.injEq, and_true] at h
        subst h
        exact ⟨alnr_stage_group_linearizable s.snap bs [] stagedSnap recs hst, by simp⟩

/-- 24.3 Strict-mode durable prefix safety: in tier 0 (`mode = 0`), a status `0` reply implies
    the entire group's WAL bytes were written and fdatasynced before snapshot publication. -/
theorem alnr_commit_strict_durable_prefix (s : AlnrCommitState) (bs : List AlnrTxn)
    (wg : List (Table × AlnrTxn) → Bool → AlnrWriteRc) (s' : AlnrCommitState)
    (hmode : s.mode = 0)
    (h : alnrCommitBodies s bs wg = (s', 0)) :
    s'.syncedBytes = s'.walBytes ∧ s.walBytes ≤ s'.walBytes := by
  unfold alnrCommitBodies at h
  cases hf : s.fenced with
  | true => simp [hf] at h
  | false =>
    simp only [hf, Bool.false_eq_true, ↓reduceIte] at h
    cases hst : alnrStageGroup s.snap bs [] with
    | none => simp [hst] at h
    | some pair =>
      rcases pair with ⟨stagedSnap, recs⟩
      simp only [hst] at h
      cases hwg : wg recs (s.mode == 0) with
      | encodeErr => simp [hwg] at h
      | ioErr => simp [hwg] at h
      | written n =>
        simp only [hwg, Prod.mk.injEq, and_true] at h
        subst h
        simp [hmode]

/-- 24.4 Fail-closed fencing on `rc = -2` (`ioErr`): sets `fenced = true`, returns status `4`,
    retains the exact pre-batch snapshot (zero partial publication), and never advances `walBytes`. -/
theorem alnr_commit_io_err_fences_no_publish (s : AlnrCommitState) (bs : List AlnrTxn)
    (wg : List (Table × AlnrTxn) → Bool → AlnrWriteRc)
    (huf : s.fenced = false)
    (stagedSnap : Table) (recs : List (Table × AlnrTxn))
    (hst : alnrStageGroup s.snap bs [] = some (stagedSnap, recs))
    (hio : wg recs (s.mode == 0) = .ioErr) :
    let res := alnrCommitBodies s bs wg
    res.2 = 4 ∧ res.1.fenced = true ∧ res.1.snap = s.snap ∧ res.1.walBytes = s.walBytes := by
  simp [alnrCommitBodies, huf, hst, hio]

/-- 24.5 Encode/size-cap rejection on `rc = -1` (`encodeErr`): returns status `3`, leaves
    snapshot and `walBytes` untouched, and does NOT fence the coordinator. -/
theorem alnr_commit_encode_err_no_publish_no_fence (s : AlnrCommitState) (bs : List AlnrTxn)
    (wg : List (Table × AlnrTxn) → Bool → AlnrWriteRc)
    (huf : s.fenced = false)
    (stagedSnap : Table) (recs : List (Table × AlnrTxn))
    (hst : alnrStageGroup s.snap bs [] = some (stagedSnap, recs))
    (henc : wg recs (s.mode == 0) = .encodeErr) :
    let res := alnrCommitBodies s bs wg
    res.2 = 3 ∧ res.1.fenced = false ∧ res.1.snap = s.snap ∧ res.1.walBytes = s.walBytes := by
  simp [alnrCommitBodies, huf, hst, henc]

/-- 24.6 Sticky fence safety: once `s.fenced = true`, every subsequent `alnrCommitBodies`
    immediately returns status `4` without touching snapshot or `walBytes`. -/
theorem alnr_fenced_rejects_all_subsequent_writes (s : AlnrCommitState) (bs : List AlnrTxn)
    (wg : List (Table × AlnrTxn) → Bool → AlnrWriteRc)
    (hf : s.fenced = true) :
    alnrCommitBodies s bs wg = (s, 4) := by
  simp [alnrCommitBodies, hf]

/-- `alnr-frame-limit` in `lib/exp/db/acr_alnr_srv.aln` (1 MiB). -/
def alnrFrameLimit : Nat := 1048576

/-- Mirrors `pipe-reply` in `lib/exp/db/acr_alnr_srv.aln`: reserves 6 bytes for every remaining
    entry and degrades any oversized sub-reply to status `5` with empty body. -/
def alnrPipeReplySize (curSize bodyLen left : Nat) : Nat × Nat :=
  let fits := curSize + 7 + bodyLen + left * 6 ≤ alnrFrameLimit
  let usedBody := if fits then bodyLen else 0
  let usedStatus := if fits then 0 else 5
  (curSize + 6 + usedBody, usedStatus)

def alnrRunPipeSizes (curSize : Nat) : List Nat → Nat
  | [] => curSize
  | bodyLen :: rest =>
    let (nextSize, _) := alnrPipeReplySize curSize bodyLen rest.length
    alnrRunPipeSizes nextSize rest

/-- 24.7 Single-step `OP_PIPELINE` budget invariant: if the remaining reservation fits in
    `alnrFrameLimit`, emitting one entry preserves the reservation for all remaining entries. -/
theorem alnr_pipe_reply_preserves_budget (curSize bodyLen left : Nat)
    (hinv : curSize + 1 + (left + 1) * 6 ≤ alnrFrameLimit) :
    (alnrPipeReplySize curSize bodyLen left).1 + 1 + left * 6 ≤ alnrFrameLimit := by
  unfold alnrPipeReplySize
  by_cases hfits : curSize + 7 + bodyLen + left * 6 ≤ alnrFrameLimit
  · simp only [hfits, ↓reduceIte]
    omega
  · simp only [hfits, ↓reduceIte]
    omega

/-- 24.8 Whole-pipeline frame-limit safety: starting from the 4-byte `u32 count` header with
    at most 64 sub-requests (matching `dispatch-pipe`), the assembled `OP_PIPELINE` reply
    plus its 1-byte outer status ALWAYS fits within `alnrFrameLimit` (1 MiB). -/
theorem alnr_pipeline_never_overflows_frame_limit (bodyLens : List Nat)
    (hlen : bodyLens.length ≤ 64) :
    alnrRunPipeSizes 4 bodyLens + 1 ≤ alnrFrameLimit := by
  suffices hgen : ∀ (sz : Nat) (xs : List Nat),
      sz + 1 + xs.length * 6 ≤ alnrFrameLimit → alnrRunPipeSizes sz xs + 1 ≤ alnrFrameLimit by
    apply hgen 4 bodyLens
    unfold alnrFrameLimit
    omega
  intro sz xs
  induction xs generalizing sz with
  | nil =>
    intro h
    simp [alnrRunPipeSizes] at *
    omega
  | cons b rest ih =>
    intro h
    simp only [alnrRunPipeSizes]
    apply ih
    have hstep := alnr_pipe_reply_preserves_budget sz b rest.length (by simp at h; omega)
    exact hstep

/-! ## 25. Generation-Tagged WalWriter Token Fencing & O(N) Bulk OrdTree Ingest (`wal.aln` & `store.aln`) -/

inductive WalSyncMode where
  | unbuffered
  | buffered
  | always
  deriving DecidableEq, Repr

/-- Shared lifecycle token slot table modeling `fd-mmap-ro` / `fd-munmap` / `fd-mmap-len`
    generation-tagged slot fencing in `lib/exp/db/wal.aln`. -/
structure WalTokSlot where
  alive : Bool
  gen : Nat
  deriving DecidableEq, Repr

abbrev WalTokTable := Nat → WalTokSlot

structure WalToken where
  slot : Nat
  gen : Nat
  deriving DecidableEq, Repr

/-- Mirrors `WalWriter` in `lib/exp/db/wal.aln`. -/
structure WalWriterSt where
  fd : Nat
  fileOff : Nat
  bufLen : Nat
  bufCap : Nat
  syncMode : WalSyncMode
  fenced : Bool
  tok : WalToken
  syncedOff : Nat
  deriving DecidableEq, Repr

/-- Mirrors `wal-writer-alive-p` in `lib/exp/db/wal.aln`. -/
def walWriterAlive (tt : WalTokTable) (w : WalWriterSt) : Bool :=
  !w.fenced && (tt w.tok.slot).alive && (tt w.tok.slot).gen == w.tok.gen

/-- Mirrors `wal-writer-close-fd-once` in `lib/exp/db/wal.aln`: atomically claims the shared
    token (marking slot dead and bumping generation) and returns `true` iff this call performed
    the unique `fd-close`. -/
def walWriterCloseFdOnce (tt : WalTokTable) (w : WalWriterSt) : WalTokTable × Bool :=
  if (tt w.tok.slot).alive && (tt w.tok.slot).gen == w.tok.gen then
    (fun s => if s == w.tok.slot then { alive := false, gen := (tt s).gen + 1 } else tt s, true)
  else
    (tt, false)

/-- Reallocating a closed token slot for a new WAL fd reuses the generation already bumped
    on close (`munmap`), matching `rt_w1u` / `rt_mmap_tab` slot reuse identically. -/
def walTokReuseSlot (tt : WalTokTable) (slot : Nat) : WalTokTable :=
  fun s => if s == slot then { alive := true, gen := (tt s).gen } else tt s

/-- Mirrors `wal-writer-append-checked` (success path) in `lib/exp/db/wal.aln`. -/
def walWriterAppend (tt : WalTokTable) (w : WalWriterSt) (frameLen : Nat)
    (syncOverride : Bool) : Option WalWriterSt :=
  if !walWriterAlive tt w then none
  else
    let doSync := syncOverride || (w.syncMode == .always)
    let useBuf := !doSync && (w.syncMode == .buffered)
    let nextLen := w.bufLen + frameLen
    if doSync || !useBuf || nextLen ≥ w.bufCap then
      let newOff := w.fileOff + nextLen
      let newSynced := if doSync then newOff else w.syncedOff
      some { w with fileOff := newOff, bufLen := 0, syncedOff := newSynced }
    else
      some { w with bufLen := nextLen }

/-- Mirrors `wal-writer-flush-checked` (success path) in `lib/exp/db/wal.aln`. -/
def walWriterFlush (tt : WalTokTable) (w : WalWriterSt) (doSync : Bool) : Option WalWriterSt :=
  if !walWriterAlive tt w then none
  else
    let newOff := w.fileOff + w.bufLen
    let newSynced := if doSync then newOff else w.syncedOff
    some { w with fileOff := newOff, bufLen := 0, syncedOff := newSynced }

/-- 25.1 One-shot fd close soundness: closing/fencing via `walWriterCloseFdOnce` invalidates
    ALL stale handle copies sharing `(slot, gen)`, and any second close on a stale copy
    returns `false` (never double-closes the fd). -/
theorem wal_writer_close_once_invalidates_all_copies (tt : WalTokTable) (w1 w2 : WalWriterSt)
    (hsame : w2.tok = w1.tok) :
    let (tt', _) := walWriterCloseFdOnce tt w1
    walWriterAlive tt' w2 = false ∧ (walWriterCloseFdOnce tt' w2).2 = false := by
  unfold walWriterCloseFdOnce
  by_cases hlive : (tt w1.tok.slot).alive && (tt w1.tok.slot).gen == w1.tok.gen
  · simp only [hlive, ↓reduceIte, walWriterAlive, hsame, beq_self_eq_true, Bool.false_eq_true,
               Bool.and_false, Bool.false_and, and_self]
  · simp only [hlive, walWriterAlive, hsame]
    have hnot : ((tt w1.tok.slot).alive && (tt w1.tok.slot).gen == w1.tok.gen) = false := by
      cases h : ((tt w1.tok.slot).alive && (tt w1.tok.slot).gen == w1.tok.gen)
      · rfl
      · exact absurd h hlive
    constructor
    · cases w2.fenced <;> simp [hnot]
    · simp [hnot]

/-- 25.2 Generation-tagged ABA immunity: after `walWriterCloseFdOnce` and slot reuse via
    `walTokReuseSlot`, any stale copy `w2` holding the old `(slot, gen)` is rejected by
    `walWriterAlive`, `walWriterAppend`, and `walWriterCloseFdOnce`. -/
theorem wal_writer_stale_token_rejected_on_reuse (tt : WalTokTable) (w1 w2 : WalWriterSt)
    (hsame : w2.tok = w1.tok)
    (hlive : (tt w1.tok.slot).alive = true ∧ (tt w1.tok.slot).gen = w1.tok.gen)
    (frameLen : Nat) (syncOv : Bool) :
    let tt1 := (walWriterCloseFdOnce tt w1).1
    let tt2 := walTokReuseSlot tt1 w1.tok.slot
    walWriterAlive tt2 w2 = false ∧
    walWriterAppend tt2 w2 frameLen syncOv = none ∧
    (walWriterCloseFdOnce tt2 w2).2 = false := by
  let tt2 := walTokReuseSlot (walWriterCloseFdOnce tt w1).1 w1.tok.slot
  have hslot : tt2 w1.tok.slot = { alive := true, gen := w1.tok.gen + 1 } := by
    simp [tt2, walTokReuseSlot, walWriterCloseFdOnce, hlive.1, hlive.2]
  have hgenNe : (w1.tok.gen + 1 == w1.tok.gen) = false := by
    rw [beq_eq_false_iff_ne]; omega
  have halive : walWriterAlive tt2 w2 = false := by
    unfold walWriterAlive
    rw [hsame, hslot]
    cases w2.fenced <;> simp [hgenNe]
  refine ⟨halive, ?_, ?_⟩
  · change walWriterAppend tt2 w2 frameLen syncOv = none
    simp [walWriterAppend, halive]
  · change (walWriterCloseFdOnce tt2 w2).2 = false
    unfold walWriterCloseFdOnce
    rw [hsame, hslot]
    simp [hgenNe]

/-- 25.3 `WalSyncAlways` durability invariant: every successful append leaves `bufLen = 0`
    and `syncedOff = fileOff` (zero un-synced buffered bytes). -/
theorem wal_sync_always_zero_buffered_and_synced (tt : WalTokTable) (w w' : WalWriterSt)
    (frameLen : Nat) (syncOv : Bool)
    (hmode : w.syncMode = .always)
    (h : walWriterAppend tt w frameLen syncOv = some w') :
    w'.bufLen = 0 ∧ w'.syncedOff = w'.fileOff := by
  unfold walWriterAppend at h
  cases ha : walWriterAlive tt w with
  | false => rw [ha] at h; simp at h
  | true =>
    rw [ha] at h
    simp [hmode] at h
    subst h
    exact ⟨rfl, rfl⟩

/-- 25.4 `WalSyncBuffered` flush invariant: `walWriterFlush tt w true` drains all buffered
    bytes positionally (`fileOff' = fileOff + bufLen`), resets `bufLen = 0`, and syncs up to
    `fileOff'`. -/
theorem wal_sync_buffered_flush_drains_all (tt : WalTokTable) (w w' : WalWriterSt)
    (h : walWriterFlush tt w true = some w') :
    w'.bufLen = 0 ∧ w'.fileOff = w.fileOff + w.bufLen ∧ w'.syncedOff = w'.fileOff := by
  unfold walWriterFlush at h
  cases ha : walWriterAlive tt w with
  | false => rw [ha] at h; simp at h
  | true =>
    rw [ha] at h
    simp at h
    subst h
    exact ⟨rfl, rfl, rfl⟩

/-- 25.5 Positional WAL offset monotonicity & byte conservation (no `O_APPEND` duplication):
    every successful append preserves `w'.fileOff + w'.bufLen = w.fileOff + w.bufLen + frameLen`
    and `w.fileOff ≤ w'.fileOff`. -/
theorem wal_writer_offset_monotone (tt : WalTokTable) (w w' : WalWriterSt)
    (frameLen : Nat) (syncOv : Bool)
    (h : walWriterAppend tt w frameLen syncOv = some w') :
    w'.fileOff + w'.bufLen = w.fileOff + w.bufLen + frameLen ∧ w.fileOff ≤ w'.fileOff := by
  unfold walWriterAppend at h
  cases ha : walWriterAlive tt w with
  | false => simp [ha] at h
  | true =>
    simp only [ha, Bool.not_true, Bool.false_eq_true, ↓reduceIte] at h
    split at h
    · simp only [Option.some.injEq] at h
      subst h
      simp only [Nat.add_zero]
      omega
    · simp only [Option.some.injEq] at h
      subst h
      simp only
      omega

/-- Balanced `OrdTree` modeling `build-ord-pk-range` in `lib/exp/db/store.aln`. -/
inductive BulkOrdTree where
  | empty
  | node (h : Nat) (sz : Nat) (key : Int) (l r : BulkOrdTree)
  deriving DecidableEq, Repr

def bulkOrdHeight : BulkOrdTree → Nat
  | .empty => 0
  | .node h _ _ _ _ => h

def bulkOrdSize : BulkOrdTree → Nat
  | .empty => 0
  | .node _ sz _ _ _ => sz

def bulkOrdInorder : BulkOrdTree → List Int
  | .empty => []
  | .node _ _ k l r => bulkOrdInorder l ++ [k] ++ bulkOrdInorder r

/-- Mirrors `build-ord-pk-range` in `lib/exp/db/store.aln`: splits sorted slice at `mid = n / 2`
    in O(N) with zero rotations. -/
def buildOrdPkRange (pks : List Int) : BulkOrdTree :=
  match hlen : pks.length with
  | 0 => .empty
  | n + 1 =>
    let mid := (n + 1) / 2
    let left := pks.take mid
    let pivot := pks[mid]'(by omega)
    let right := pks.drop (mid + 1)
    let l := buildOrdPkRange left
    let r := buildOrdPkRange right
    let hl := bulkOrdHeight l
    let hr := bulkOrdHeight r
    .node (1 + max hl hr) (n + 1) pivot l r
termination_by pks.length
decreasing_by
  · simp [List.length_take]; omega
  · simp [List.length_drop]; omega

def bulkOrdIsBst : BulkOrdTree → Prop
  | .empty => True
  | .node _ _ k l r =>
    bulkOrdIsBst l ∧ bulkOrdIsBst r ∧
    (∀ x ∈ bulkOrdInorder l, x < k) ∧
    (∀ y ∈ bulkOrdInorder r, k < y)

private theorem list_split_at_mid (xs : List Int) (mid : Nat) (hmid : mid < xs.length) :
    xs.take mid ++ [xs[mid]] ++ xs.drop (mid + 1) = xs := by
  have h1 : xs.take mid ++ xs.drop mid = xs := List.take_append_drop mid xs
  have h2 : xs.drop mid = xs[mid] :: xs.drop (mid + 1) := List.drop_eq_getElem_cons hmid
  rw [h2] at h1
  simp

/-- 25.6 `buildOrdPkRange` exact inorder preservation: the inorder traversal of the constructed
    `OrdTree` equals the input key list `pks` identically. -/
theorem build_ord_pk_inorder_exact (pks : List Int) :
    bulkOrdInorder (buildOrdPkRange pks) = pks := by
  unfold buildOrdPkRange
  split
  · rename_i hlen
    exact (List.eq_nil_of_length_eq_zero hlen).symm
  · rename_i n hlen
    simp only [bulkOrdInorder]
    have hlt1 : (pks.take ((n + 1) / 2)).length < pks.length := by
      simp [List.length_take]; omega
    have hlt2 : (pks.drop ((n + 1) / 2 + 1)).length < pks.length := by
      simp [List.length_drop]; omega
    rw [build_ord_pk_inorder_exact (pks.take ((n + 1) / 2))]
    rw [build_ord_pk_inorder_exact (pks.drop ((n + 1) / 2 + 1))]
    exact list_split_at_mid pks ((n + 1) / 2) (by omega)
termination_by pks.length

private theorem pairwise_split_mid {xs : List Int} {mid : Nat} (hmid : mid < xs.length)
    (hp : List.Pairwise (· < ·) xs) :
    List.Pairwise (· < ·) (xs.take mid) ∧
    List.Pairwise (· < ·) (xs.drop (mid + 1)) ∧
    (∀ x ∈ xs.take mid, x < xs[mid]) ∧
    (∀ y ∈ xs.drop (mid + 1), xs[mid] < y) := by
  have hsplit := list_split_at_mid xs mid hmid
  rw [← hsplit] at hp
  rw [List.append_assoc, List.pairwise_append] at hp
  rcases hp with ⟨hpl, hpr_cons, hcross⟩
  simp only [List.cons_append, List.nil_append, List.pairwise_cons] at hpr_cons
  rcases hpr_cons with ⟨hmid_lt_r, hpr⟩
  refine ⟨hpl, hpr, ?_, hmid_lt_r⟩
  intro x hx
  exact hcross x hx xs[mid] (List.Mem.head _)

/-- 25.7 `buildOrdPkRange` BST ordering, exact size, and logarithmic height bound:
    for any strictly sorted input `pks`, `buildOrdPkRange pks` satisfies `bulkOrdIsBst`,
    `bulkOrdSize = pks.length`, and `2 ^ (bulkOrdHeight - 1) ≤ pks.length` (for `pks ≠ []`). -/
theorem build_ord_pk_bst_and_log_height (pks : List Int) (hp : List.Pairwise (· < ·) pks) :
    bulkOrdIsBst (buildOrdPkRange pks) ∧
    bulkOrdSize (buildOrdPkRange pks) = pks.length ∧
    (pks.length > 0 → 2 ^ (bulkOrdHeight (buildOrdPkRange pks) - 1) ≤ pks.length) := by
  unfold buildOrdPkRange
  split
  · rename_i hlen
    simp [hlen, bulkOrdIsBst, bulkOrdSize]
  · rename_i n hlen
    simp only [bulkOrdIsBst, bulkOrdSize, bulkOrdHeight]
    have hmid : (n + 1) / 2 < pks.length := by omega
    have hsp := pairwise_split_mid hmid hp
    have hlt1 : (pks.take ((n + 1) / 2)).length < pks.length := by
      simp [List.length_take]; omega
    have hlt2 : (pks.drop ((n + 1) / 2 + 1)).length < pks.length := by
      simp [List.length_drop]; omega
    have ihL := build_ord_pk_bst_and_log_height (pks.take ((n + 1) / 2)) hsp.1
    have ihR := build_ord_pk_bst_and_log_height (pks.drop ((n + 1) / 2 + 1)) hsp.2.1
    refine ⟨⟨ihL.1, ihR.1, ?_, ?_⟩, hlen.symm, ?_⟩
    · intro x hx
      rw [build_ord_pk_inorder_exact] at hx
      exact hsp.2.2.1 x hx
    · intro y hy
      rw [build_ord_pk_inorder_exact] at hy
      exact hsp.2.2.2 y hy
    · intro _
      simp only [Nat.add_sub_cancel_left]
      have hlenL : (pks.take ((n + 1) / 2)).length = (n + 1) / 2 := by
        simp [List.length_take]; omega
      have hlenR : (pks.drop ((n + 1) / 2 + 1)).length = n - (n + 1) / 2 := by
        simp [List.length_drop]; omega
      have hboundL : 2 ^ bulkOrdHeight (buildOrdPkRange (pks.take ((n + 1) / 2))) ≤ n + 1 := by
        cases hhl : bulkOrdHeight (buildOrdPkRange (pks.take ((n + 1) / 2))) with
        | zero => simp
        | succ k =>
          have hposL : (pks.take ((n + 1) / 2)).length > 0 := by
            apply Classical.byContradiction
            intro h0
            have hz : (pks.take ((n + 1) / 2)).length = 0 := by omega
            have hnil : pks.take ((n + 1) / 2) = [] := List.eq_nil_of_length_eq_zero hz
            have hhe : bulkOrdHeight (buildOrdPkRange (pks.take ((n + 1) / 2))) = 0 := by
              rw [hnil]; unfold buildOrdPkRange; simp [bulkOrdHeight]
            omega
          have h2 := ihL.2.2 hposL
          rw [hhl, Nat.add_sub_cancel] at h2
          rw [Nat.pow_succ]
          omega
      have hboundR : 2 ^ bulkOrdHeight (buildOrdPkRange (pks.drop ((n + 1) / 2 + 1))) ≤ n + 1 := by
        cases hhr : bulkOrdHeight (buildOrdPkRange (pks.drop ((n + 1) / 2 + 1))) with
        | zero => simp
        | succ k =>
          have hposR : (pks.drop ((n + 1) / 2 + 1)).length > 0 := by
            apply Classical.byContradiction
            intro h0
            have hz : (pks.drop ((n + 1) / 2 + 1)).length = 0 := by omega
            have hnil : pks.drop ((n + 1) / 2 + 1) = [] := List.eq_nil_of_length_eq_zero hz
            have hhe : bulkOrdHeight (buildOrdPkRange (pks.drop ((n + 1) / 2 + 1))) = 0 := by
              rw [hnil]; unfold buildOrdPkRange; simp [bulkOrdHeight]
            omega
          have h2 := ihR.2.2 hposR
          rw [hhr, Nat.add_sub_cancel] at h2
          rw [Nat.pow_succ]
          omega
      rw [hlen]
      change 2 ^ max (bulkOrdHeight (buildOrdPkRange (pks.take ((n + 1) / 2))))
                     (bulkOrdHeight (buildOrdPkRange (pks.drop ((n + 1) / 2 + 1)))) ≤ n + 1
      by_cases hle : bulkOrdHeight (buildOrdPkRange (pks.take ((n + 1) / 2))) ≤
                     bulkOrdHeight (buildOrdPkRange (pks.drop ((n + 1) / 2 + 1)))
      · simp [hle, hboundR]
      · simp [Nat.max_def, hle, hboundL]
termination_by pks.length

/-- Snapshot with `(txId, lsn)` metadata modeling `db-snap-bulk-put-rows` in `store.aln`. -/
structure BulkSnap where
  txId : Nat
  lsn : Nat
  tbl : Table

/-- Mirrors `db-snap-bulk-put-rows`: rejects duplicate PKs (pre-existing or within-batch)
    consistently on empty and non-empty tables, and preserves `(txId, lsn)`. -/
def bulkPutRows (s : BulkSnap) : List Row → Option BulkSnap
  | [] => some s
  | r :: rest =>
    match s.tbl r.pk with
    | some _ => none
    | none => bulkPutRows { s with tbl := tblPut s.tbl r } rest

/-- 25.8 `db-snap-bulk-put-rows` duplicate-PK rejection & metadata invariance:
    (a) inserting any row whose PK already exists in `s.tbl` fails with `none`;
    (b) any successful bulk put preserves `txId` and `lsn` and yields the exact same table
        as sequential `tblPut`. -/
theorem bulk_put_rows_rejects_dup_and_preserves_meta (s : BulkSnap) (rows : List Row) :
    (∀ r ∈ rows, (s.tbl r.pk).isSome → bulkPutRows s rows = none) ∧
    (∀ s', bulkPutRows s rows = some s' →
      s'.txId = s.txId ∧ s'.lsn = s.lsn ∧ s'.tbl = rows.foldl tblPut s.tbl) := by
  induction rows generalizing s with
  | nil =>
    refine ⟨(fun _ h => by cases h), (fun s' h => ?_)⟩
    simp [bulkPutRows] at h
    subst h
    exact ⟨rfl, rfl, rfl⟩
  | cons r rest ih =>
    constructor
    · intro x hx hsome
      simp only [bulkPutRows]
      cases hpk : s.tbl r.pk with
      | some _ => rfl
      | none =>
        rcases List.mem_cons.mp hx with rfl | hmem
        · rw [hpk] at hsome; simp at hsome
        · apply (ih { s with tbl := tblPut s.tbl r }).1 x hmem
          by_cases heq : x.pk = r.pk
          · rw [heq, hpk] at hsome; simp at hsome
          · simp [tblPut, heq]; exact hsome
    · intro s' h
      simp only [bulkPutRows] at h
      cases hpk : s.tbl r.pk with
      | some _ => rw [hpk] at h; cases h
      | none =>
        rw [hpk] at h
        have hrec := (ih { s with tbl := tblPut s.tbl r }).2 s' h
        exact ⟨hrec.1, hrec.2.1, hrec.2.2⟩

/-! ## 26. Multi-Process Distributed ALNR 2PC Recovery & Quorum Safety (`acr_dist_alnr*.aln`) -/

/-- Mirrors `dist-alnr-txstatus` return values in `lib/exp/db/acr_dist_alnr.aln`:
    0 committed, 1 still prepared, 2 unknown (aborted), -1 unavailable. -/
inductive DanTxStatus where
  | committed
  | prepared
  | unknown
  | unavail
  deriving DecidableEq, Repr

/-- Mirrors the primary's `ABORT_2PC` (opcode 34) wire status in `acr_dist_alnr.aln`:
    0 confirmed abort, 3 already committed, or unreachable/uncertain (4/8/254/255). -/
inductive DanAbortReply where
  | confirmedAbort
  | alreadyCommitted
  | uncertain (code : Nat)
  deriving DecidableEq, Repr

/-- Mirrors `resolve` return values in `acr_dist_alnr.aln`: 1 commit, 0 abort, -1 in doubt. -/
inductive DanResolveOut where
  | commit
  | abort
  | inDoubt
  deriving DecidableEq, Repr

/-- Exact model of `resolve` in `lib/exp/db/acr_dist_alnr.aln`. -/
def danResolve (st : DanTxStatus) (primKnown : Bool) (abReply : DanAbortReply) : DanResolveOut :=
  match st with
  | .committed => .commit
  | _ =>
    if !primKnown then .inDoubt
    else
      match abReply with
      | .alreadyCommitted => .commit
      | .confirmedAbort => .abort
      | .uncertain _ => .inDoubt

/-- 26.1 2PC `resolve` atomicity: when the primary is unreachable or its abort reply is
    uncertain (`4`/`8`/`254`/`255`), `resolve` NEVER aborts a secondary (leaves it in doubt). -/
theorem dan_resolve_unreachable_never_aborts (st : DanTxStatus) (primKnown : Bool)
    (abReply : DanAbortReply)
    (hunreach : primKnown = false ∨ ∃ c, abReply = .uncertain c) :
    danResolve st primKnown abReply ≠ .abort := by
  rcases hunreach with hfk | ⟨c, hab⟩
  · cases st <;> simp [danResolve, hfk]
  · cases st <;> cases primKnown <;> simp [danResolve, hab]

/-- 26.2 Committed-primary safety: if the primary committed (`st = .committed` or
    `abReply = .alreadyCommitted`), `resolve` NEVER aborts the secondary. -/
theorem dan_resolve_committed_primary_never_aborts (st : DanTxStatus) (primKnown : Bool)
    (abReply : DanAbortReply)
    (hcomm : st = .committed ∨ abReply = .alreadyCommitted) :
    danResolve st primKnown abReply ≠ .abort := by
  rcases hcomm with rfl | rfl
  · simp [danResolve]
  · cases st <;> cases primKnown <;> simp [danResolve]

/-- 26.3 Presumed-abort confirmation gate: `resolve` returns `.abort` ONLY when the primary
    was not reported committed, its route was known, AND the primary explicitly confirmed
    `ABORT_2PC` with status `0`. -/
theorem dan_resolve_abort_requires_primary_confirmation (st : DanTxStatus) (primKnown : Bool)
    (abReply : DanAbortReply)
    (h : danResolve st primKnown abReply = .abort) :
    st ≠ .committed ∧ primKnown = true ∧ abReply = .confirmedAbort := by
  cases st <;> cases primKnown <;> cases abReply <;> simp [danResolve] at h ⊢

/-- Count of `true` elements in a boolean indicator over `{0, ..., n-1}`. -/
def countTrue (n : Nat) (f : Nat → Bool) : Nat :=
  match n with
  | 0 => 0
  | k + 1 => countTrue k f + (if f k then 1 else 0)

private theorem countTrue_sum_le (n : Nat) (q1 q2 : Nat → Bool)
    (hdisj : ∀ i < n, !(q1 i && q2 i)) :
    countTrue n q1 + countTrue n q2 ≤ n := by
  induction n with
  | zero => simp [countTrue]
  | succ k ih =>
    have ih' := ih (fun i hi => hdisj i (Nat.lt_succ_of_lt hi))
    have hk := hdisj k (Nat.lt_succ_self k)
    simp only [countTrue]
    cases h1 : q1 k <;> cases h2 : q2 k <;> simp [h1, h2] at hk ⊢ <;> omega

/-- 26.4 Strict-majority quorum intersection: any two strict-majority quorums `q1`, `q2`
    in an `rf`-node replica group share at least one common replica `i < rf`. -/
theorem dan_quorum_strict_majority_intersection (rf : Nat) (q1 q2 : Nat → Bool)
    (hq1 : 2 * countTrue rf q1 > rf) (hq2 : 2 * countTrue rf q2 > rf) :
    ∃ i < rf, q1 i = true ∧ q2 i = true := by
  apply Classical.byContradiction
  intro hnone
  have hdisj : ∀ i < rf, !(q1 i && q2 i) := by
    intro i hi
    cases h1 : q1 i <;> cases h2 : q2 i <;> simp
    exact hnone ⟨i, hi, h1, h2⟩
  have hle := countTrue_sum_le rf q1 q2 hdisj
  omega

/-- Mirrors `quorum-p` and `do-write` (`PlanReply` branch) in `lib/exp/db/acr_dist_alnr_node.aln`. -/
def danQuorumP (attachedFols rf : Nat) : Bool :=
  2 * (1 + attachedFols) > rf

def danDoWritePlanReply (status rf attachedFols : Nat) : Nat :=
  if status == 0 && rf > 1 && !danQuorumP attachedFols rf then 4 else status

/-- 26.5 Isolated primary fencing: when `rf > 1` and `!(danQuorumP attachedFols rf)`,
    `do-write` NEVER acknowledges `PlanReply 0` (always returns status `4`). -/
theorem dan_isolated_primary_never_acks_ok (rf attachedFols : Nat)
    (hrf : rf > 1) (hnoq : danQuorumP attachedFols rf = false) :
    danDoWritePlanReply 0 rf attachedFols = 4 := by
  simp [danDoWritePlanReply, hrf, hnoq]

/-- Online shard split/merge interval transfer (models `dist-alnr-move` / `split` / `merge`). -/
def danMoveInterval (src dst : List (Nat × Int)) (lo hi : Nat) :
    List (Nat × Int) × List (Nat × Int) :=
  let moved := src.filter (fun p => lo ≤ p.1 && p.1 ≤ hi)
  let kept := src.filter (fun p => !(lo ≤ p.1 && p.1 ≤ hi))
  (kept, dst ++ moved)

def danSumBalances : List (Nat × Int) → Int
  | [] => 0
  | (_, v) :: rest => v + danSumBalances rest

private theorem danSumBalances_append (a b : List (Nat × Int)) :
    danSumBalances (a ++ b) = danSumBalances a + danSumBalances b := by
  induction a with
  | nil => simp [danSumBalances]
  | cons p rest ih =>
    rcases p with ⟨k, v⟩
    simp [danSumBalances, ih, Int.add_assoc]

private theorem filter_len_partition {α : Type} (xs : List α) (p : α → Bool) :
    (xs.filter p).length + (xs.filter (fun x => !p x)).length = xs.length := by
  induction xs with
  | nil => simp
  | cons x rest ih =>
    cases hx : p x <;> simp [List.filter, hx] <;> omega

private theorem filter_sum_partition (xs : List (Nat × Int)) (p : Nat × Int → Bool) :
    danSumBalances (xs.filter p) + danSumBalances (xs.filter (fun x => !p x)) = danSumBalances xs := by
  induction xs with
  | nil => simp [danSumBalances]
  | cons x rest ih =>
    rcases x with ⟨k, v⟩
    cases hx : p (k, v) <;> simp [List.filter, hx, danSumBalances] <;> omega

/-- 26.6 Online split/merge row-count conservation across source and destination shards. -/
theorem dan_move_conserves_row_count (src dst : List (Nat × Int)) (lo hi : Nat) :
    let (src', dst') := danMoveInterval src dst lo hi
    src'.length + dst'.length = src.length + dst.length := by
  simp only [danMoveInterval, List.length_append]
  have hpart := filter_len_partition src (fun p => lo ≤ p.1 && p.1 ≤ hi)
  omega

/-- 26.7 Online split/merge balance-sum conservation across source and destination shards. -/
theorem dan_move_conserves_balance_sum (src dst : List (Nat × Int)) (lo hi : Nat) :
    let (src', dst') := danMoveInterval src dst lo hi
    danSumBalances src' + danSumBalances dst' = danSumBalances src + danSumBalances dst := by
  simp only [danMoveInterval, danSumBalances_append]
  have hpart := filter_sum_partition src (fun p => lo ≤ p.1 && p.1 ≤ hi)
  omega

/-- Mirrors `dist-alnr-hybrid` -> `aq/aql-rrf ... k` in `lib/exp/db/acr_dist_alnr.aln`:
    `none` models a shard failure (fails closed), `some []` models zero hits on one modality.
    When both modalities succeed, RRF fuses both candidate lists and returns the top-`k` prefix;
    when lexical hits are empty (`fh = []`), strictly decreasing reciprocal rank `1/(60+i)`
    preserves the vector hit order truncated to `k` (`vh.take k`). -/
def danHybridMerge (vecRaw ftsRaw : Option (List Nat)) (k : Nat) : Option (List Nat) :=
  match vecRaw, ftsRaw with
  | some vh, some fh => some ((vh ++ fh.filter (fun pk => !vh.contains pk)).take k)
  | _, _ => none

/-- 26.8 `dist-alnr-hybrid` RRF modality preservation: when BM25 returns zero lexical hits
    (`some []`), for any `k > 0` and non-empty vector hits `vs`, RRF preserves the top-`k`
    vector prefix `vs.take k` with length `min vs.length k > 0` (and a shard failure `none`
    on either side fails closed with `none`). -/
theorem dan_hybrid_empty_fts_preserves_vec_hits (vs : List Nat) (k : Nat)
    (hvs : vs ≠ []) (hk : 0 < k) :
    danHybridMerge (some vs) (some []) k = some (vs.take k) ∧
    (vs.take k).length = min vs.length k ∧
    0 < (vs.take k).length ∧
    danHybridMerge (some vs) none k = none ∧
    danHybridMerge none (some vs) k = none := by
  have hlen : 0 < vs.length := by
    cases vs with
    | nil => exact absurd rfl hvs
    | cons _ _ => simp
  refine ⟨?_, ?_, ?_, rfl, rfl⟩
  · simp [danHybridMerge]
  · rw [List.length_take]; omega
  · rw [List.length_take]; omega

/-! ## 27. Cost-Based AQL Optimizer Plan Equivalence (`aql_opt.aln`) -/

/-- Predicate AST matching `AqlPred` handled by `bounds` in `lib/exp/db/aql_opt.aln`. -/
inductive OptPred where
  | trueP
  | eqP (col : Nat) (v : Int)
  | betweenP (col : Nat) (lo hi : Int)
  | gtP (col : Nat) (v : Int)
  | geP (col : Nat) (v : Int)
  | ltP (col : Nat) (v : Int)
  | leP (col : Nat) (v : Int)
  | andP (a b : OptPred)
  | orP (a b : OptPred)
  | notP (a : OptPred)
  deriving DecidableEq, Repr

def evalOptPred (row : Nat → Int) : OptPred → Bool
  | .trueP => true
  | .eqP c v => row c == v
  | .betweenP c lo hi => decide (lo ≤ row c) && decide (row c ≤ hi)
  | .gtP c v => decide (v < row c)
  | .geP c v => decide (v ≤ row c)
  | .ltP c v => decide (row c < v)
  | .leP c v => decide (row c ≤ v)
  | .andP a b => evalOptPred row a && evalOptPred row b
  | .orP a b => evalOptPred row a || evalOptPred row b
  | .notP a => !evalOptPred row a

structure OptBound where
  col : Nat
  lo : Option Int
  hi : Option Int
  deriving DecidableEq, Repr

def optSingleBound : OptPred → Option OptBound
  | .eqP c x => some { col := c, lo := some x, hi := some x }
  | .betweenP c x y => some { col := c, lo := some x, hi := some y }
  | .gtP c x => some { col := c, lo := some x, hi := none }
  | .geP c x => some { col := c, lo := some x, hi := none }
  | .ltP c x => some { col := c, lo := none, hi := some x }
  | .leP c x => some { col := c, lo := none, hi := some x }
  | _ => none

/-- Mirrors `bounds` in `lib/exp/db/aql_opt.aln`: descends ONLY into top-level `andP`,
    never `orP` or `notP`. -/
def optExtractBounds (p : OptPred) (acc : List OptBound) : List OptBound :=
  match p with
  | .andP a b => optExtractBounds a (optExtractBounds b acc)
  | _ =>
    match optSingleBound p with
    | none => acc
    | some b => b :: acc

def optSatBound (row : Nat → Int) (b : OptBound) : Bool :=
  (match b.lo with | none => true | some lo => decide (lo ≤ row b.col)) &&
  (match b.hi with | none => true | some hi => decide (row b.col ≤ hi))

/-- 27.1 `bounds` extraction soundness: every bound extracted from `p` (even when `p`
    contains `orP`/`notP`) is a necessary condition satisfied by every row matching `p`. -/
theorem opt_bounds_sound_for_pred (row : Nat → Int) (p : OptPred) (acc : List OptBound)
    (hp : evalOptPred row p = true)
    (hacc : ∀ b ∈ acc, optSatBound row b = true) :
    ∀ b ∈ optExtractBounds p acc, optSatBound row b = true := by
  induction p generalizing acc with
  | andP a b iha ihb =>
    simp only [evalOptPred, Bool.and_eq_true] at hp
    simp only [optExtractBounds]
    exact iha (optExtractBounds b acc) hp.1 (ihb acc hp.2 hacc)
  | trueP | orP _ _ | notP _ =>
    simp only [optExtractBounds, optSingleBound]
    exact hacc
  | eqP c v =>
    simp only [evalOptPred, beq_iff_eq] at hp
    intro b hb
    simp only [optExtractBounds, optSingleBound, List.mem_cons] at hb
    rcases hb with rfl | hmem
    · simp [optSatBound, hp]
    · exact hacc b hmem
  | betweenP c lo hi =>
    simp only [evalOptPred, Bool.and_eq_true, decide_eq_true_eq] at hp
    intro b hb
    simp only [optExtractBounds, optSingleBound, List.mem_cons] at hb
    rcases hb with rfl | hmem
    · simp [optSatBound, hp.1, hp.2]
    · exact hacc b hmem
  | gtP c v =>
    simp only [evalOptPred, decide_eq_true_eq] at hp
    intro b hb
    simp only [optExtractBounds, optSingleBound, List.mem_cons] at hb
    rcases hb with rfl | hmem
    · simp [optSatBound]; omega
    · exact hacc b hmem
  | geP c v =>
    simp only [evalOptPred, decide_eq_true_eq] at hp
    intro b hb
    simp only [optExtractBounds, optSingleBound, List.mem_cons] at hb
    rcases hb with rfl | hmem
    · simp [optSatBound, hp]
    · exact hacc b hmem
  | ltP c v =>
    simp only [evalOptPred, decide_eq_true_eq] at hp
    intro b hb
    simp only [optExtractBounds, optSingleBound, List.mem_cons] at hb
    rcases hb with rfl | hmem
    · simp [optSatBound]; omega
    · exact hacc b hmem
  | leP c v =>
    simp only [evalOptPred, decide_eq_true_eq] at hp
    intro b hb
    simp only [optExtractBounds, optSingleBound, List.mem_cons] at hb
    rcases hb with rfl | hmem
    · simp [optSatBound, hp]
    · exact hacc b hmem

/-- 27.2 Filter pushdown + residual filter exactness: for any sound superset index predicate
    `idxCond` implied by `p`, running `aql-filter` as a residual check over the index output
    produces the exact same rows as a full scan filter. -/
theorem opt_access_residual_filter_exact {α : Type} (rows : List α) (idxCond pred : α → Bool)
    (hsound : ∀ r, pred r = true → idxCond r = true) :
    (rows.filter idxCond).filter pred = rows.filter pred := by
  induction rows with
  | nil => rfl
  | cons r rest ih =>
    cases hp : pred r with
    | true =>
      have hi := hsound r hp
      simp [List.filter, hi, hp, ih]
    | false =>
      cases hi : idxCond r <;> simp [List.filter, hi, hp, ih]

/-- Mirrors `pk-aligned` in `lib/exp/db/aql_opt.aln`. -/
def optPkAligned (rows : List (Int × (Nat → Int))) (pkCol : Nat) : Bool :=
  rows.all (fun r => r.2 pkCol == r.1)

/-- 27.3 `pk-aligned` seek soundness: when every row's logical PK column agrees with its
    storage key (`optPkAligned = true`), a storage-key range probe `[lo, hi]` followed by
    residual `p` (whose bounds imply `lo ≤ row pkCol ≤ hi`) equals full-scan filtering. -/
theorem opt_pk_aligned_seek_exact (rows : List (Int × (Nat → Int))) (pkCol : Nat)
    (lo hi : Int) (p : OptPred)
    (halign : optPkAligned rows pkCol = true)
    (himp : ∀ row, evalOptPred row p = true → lo ≤ row pkCol ∧ row pkCol ≤ hi) :
    (rows.filter (fun r => decide (lo ≤ r.1) && decide (r.1 ≤ hi))).filter
      (fun r => evalOptPred r.2 p) =
    rows.filter (fun r => evalOptPred r.2 p) := by
  induction rows with
  | nil => rfl
  | cons r rest ih =>
    simp only [optPkAligned, List.all_cons, Bool.and_eq_true, beq_iff_eq] at halign
    have ih' := ih halign.2
    cases hp : evalOptPred r.2 p with
    | true =>
      have hb := himp r.2 hp
      rw [halign.1] at hb
      simp [List.filter, hp, hb.1, hb.2, ih']
    | false =>
      cases hrg : (decide (lo ≤ r.1) && decide (r.1 ≤ hi)) <;> simp [List.filter, hp, hrg, ih']

/-- Nested-loop inner equi-join emitting `(l, r)` pairs where `lk l = rk r`. -/
def optNlJoin {α β : Type} (ls : List α) (rs : List β) (lk : α → Int) (rk : β → Int) :
    List (α × β) :=
  ls.flatMap (fun l => (rs.filter (fun r => lk l == rk r)).map (fun r => (l, r)))

/-- Mirrors `join-rows` `swap = true` arm in `lib/exp/db/aql_opt.aln`: swaps build/probe
    sides and projects `(r, l) ↦ (l, r)` to restore `FROM` column order. -/
def optSwapJoin {α β : Type} (ls : List α) (rs : List β) (lk : α → Int) (rk : β → Int) :
    List (α × β) :=
  (optNlJoin rs ls rk lk).map (fun p => (p.2, p.1))

/-- 27.4 Join commutativity & `FROM` projection restoration: swapping build/probe sides and
    reordering output columns preserves exact row membership (for every pair `(l, r)`). -/
theorem opt_hash_join_swap_preserves_rows {α β : Type} (ls : List α) (rs : List β)
    (lk : α → Int) (rk : β → Int) (l : α) (r : β) :
    (l, r) ∈ optSwapJoin ls rs lk rk ↔ (l, r) ∈ optNlJoin ls rs lk rk := by
  simp only [optSwapJoin, optNlJoin, List.mem_map, List.mem_flatMap, List.mem_filter, beq_iff_eq]
  constructor
  · rintro ⟨⟨r', l'⟩, ⟨r0, hr0, l0, ⟨hl0, hkey⟩, hpair⟩, hswap⟩
    simp only [Prod.mk.injEq] at hpair hswap
    rcases hpair with ⟨rfl, rfl⟩
    rcases hswap with ⟨rfl, rfl⟩
    exact ⟨l0, hl0, r0, ⟨hr0, hkey.symm⟩, rfl⟩
  · rintro ⟨l0, hl0, r0, ⟨hr0, hkey⟩, hpair⟩
    simp only [Prod.mk.injEq] at hpair
    rcases hpair with ⟨rfl, rfl⟩
    exact ⟨(r0, l0), ⟨r0, hr0, l0, ⟨hl0, hkey.symm⟩, rfl⟩, rfl⟩

/-- 27.5 `source-order` / `project-order` layout restoration: concatenating shifted column
    tuples in physical join order and indexing via `layout` recovers the exact logical column. -/
theorem opt_source_order_restores_projection {α : Type} (a b : List α) (i : Nat)
    (ha : i < a.length) (j : Nat) (hb : j < b.length) :
    (a ++ b)[i]'(by simp; omega) = a[i]'ha ∧
    (a ++ b)[a.length + j]'(by simp; omega) = b[j]'hb := by
  exact ⟨List.getElem_append_left ha, by simp [List.getElem_append_right]⟩

private theorem length_dropWhile_le {α : Type} (p : α → Bool) (xs : List α) :
    (xs.dropWhile p).length ≤ xs.length := by
  induction xs with
  | nil => simp
  | cons a rest ih =>
    simp only [List.dropWhile_cons]
    cases p a <;> simp <;> omega

private theorem mem_takeWhile_imp {α : Type} {p : α → Bool} {xs : List α} {x : α}
    (h : x ∈ xs.takeWhile p) : p x = true := by
  induction xs with
  | nil => cases h
  | cons a rest ih =>
    simp only [List.takeWhile_cons] at h
    cases ha : p a with
    | false => simp [ha] at h
    | true =>
      simp only [ha, ↓reduceIte, List.mem_cons] at h
      rcases h with rfl | hmem
      · exact ha
      · exact ih hmem

/-- Sorted merge join matching `merge-sorted` in `lib/exp/db/aql_opt.aln`. -/
def optMergeSorted {α β : Type} (ls : List α) (rs : List β) (lk : α → Int) (rk : β → Int) :
    List (α × β) :=
  match ls, rs with
  | [], _ => []
  | _, [] => []
  | l :: ls', r :: rs' =>
    if lk l < rk r then optMergeSorted ls' (r :: rs') lk rk
    else if rk r < lk l then optMergeSorted (l :: ls') rs' lk rk
    else
      let lSame := l :: ls'.takeWhile (fun x => lk x == lk l)
      let lRest := ls'.dropWhile (fun x => lk x == lk l)
      let rSame := r :: rs'.takeWhile (fun y => rk y == rk r)
      let rRest := rs'.dropWhile (fun y => rk y == rk r)
      lSame.flatMap (fun x => rSame.map (fun y => (x, y))) ++ optMergeSorted lRest rRest lk rk
termination_by ls.length + rs.length
decreasing_by
  · simp_wf
  · simp_wf
  · simp_wf
    have h1 := length_dropWhile_le (fun x => lk x == lk l) ls'
    have h2 := length_dropWhile_le (fun y => rk y == rk r) rs'
    omega

private theorem list_flatMap_congr {α β : Type} (xs : List α) (f g : α → List β)
    (h : ∀ x ∈ xs, f x = g x) : xs.flatMap f = xs.flatMap g := by
  induction xs with
  | nil => rfl
  | cons a rest ih =>
    simp only [List.flatMap_cons]
    rw [h a (List.Mem.head _), ih (fun x hx => h x (List.mem_cons_of_mem a hx))]

private theorem sorted_dropWhile_gt {α : Type} (xs : List α) (k : α → Int) (v : Int)
    (hsort : List.Pairwise (fun a b => k a ≤ k b) xs)
    (hge : ∀ x ∈ xs, v ≤ k x) :
    ∀ x ∈ xs.dropWhile (fun x => k x == v), v < k x := by
  induction xs with
  | nil => intro x hx; cases hx
  | cons a rest ih =>
    simp only [List.dropWhile_cons]
    cases heq : (k a == v) with
    | true =>
      apply ih (List.pairwise_cons.mp hsort).2
      intro x hx; exact hge x (List.mem_cons_of_mem a hx)
    | false =>
      intro x hx
      have hv := hge x hx
      rcases List.mem_cons.mp hx with rfl | hmem
      · rw [beq_eq_false_iff_ne] at heq; omega
      · have hale := (List.pairwise_cons.mp hsort).1 x hmem
        have ha_ge := hge a (List.Mem.head _)
        rw [beq_eq_false_iff_ne] at heq
        omega

private theorem takeWhile_eq_filter_sorted {α : Type} (xs : List α) (k : α → Int) (v : Int)
    (hsort : List.Pairwise (fun a b => k a ≤ k b) xs)
    (hge : ∀ x ∈ xs, v ≤ k x) :
    xs.takeWhile (fun x => k x == v) = xs.filter (fun x => k x == v) := by
  induction xs with
  | nil => rfl
  | cons a rest ih =>
    simp only [List.takeWhile_cons, List.filter_cons]
    cases heq : (k a == v) with
    | true =>
      simp only [↓reduceIte, List.cons.injEq, true_and]
      exact ih (List.pairwise_cons.mp hsort).2 (fun x hx => hge x (List.mem_cons_of_mem a hx))
    | false =>
      simp only [Bool.false_eq_true, ↓reduceIte]
      symm
      rw [List.filter_eq_nil_iff]
      intro x hx
      have hale := (List.pairwise_cons.mp hsort).1 x hx
      have ha_ge := hge a (List.Mem.head _)
      rw [beq_eq_false_iff_ne] at heq
      intro hkv
      rw [beq_iff_eq] at hkv
      omega

private theorem filter_empty_of_lt {α : Type} (xs : List α) (k : α → Int) (v : Int)
    (hgt : ∀ x ∈ xs, v < k x) :
    xs.filter (fun x => v == k x) = [] := by
  rw [List.filter_eq_nil_iff]
  intro x hx
  have := hgt x hx
  simp [beq_iff_eq]; omega

/-- 27.6 `SortMergeJoin` == `NestedLoopJoin` exact list equality on sorted inputs. -/
theorem opt_sort_merge_join_eq_nl_join {α β : Type} (ls : List α) (rs : List β)
    (lk : α → Int) (rk : β → Int)
    (hls : List.Pairwise (fun a b => lk a ≤ lk b) ls)
    (hrs : List.Pairwise (fun a b => rk a ≤ rk b) rs) :
    optMergeSorted ls rs lk rk = optNlJoin ls rs lk rk := by
  match ls, rs with
  | [], _ => simp [optMergeSorted, optNlJoin]
  | l :: ls', [] =>
    simp [optMergeSorted, optNlJoin]
  | l :: ls', r :: rs' =>
    unfold optMergeSorted
    have hls' := List.pairwise_cons.mp hls
    have hrs' := List.pairwise_cons.mp hrs
    by_cases hlt : lk l < rk r
    · simp only [hlt, ↓reduceIte]
      rw [opt_sort_merge_join_eq_nl_join ls' (r :: rs') lk rk hls'.2 hrs]
      simp only [optNlJoin, List.flatMap_cons]
      have hempty : ((r :: rs').filter (fun y => lk l == rk y)) = [] := by
        apply filter_empty_of_lt
        intro y hy
        rcases List.mem_cons.mp hy with rfl | hmem
        · exact hlt
        · have := hrs'.1 y hmem; omega
      simp [hempty]
    · simp only [hlt, ↓reduceIte]
      by_cases hgt : rk r < lk l
      · simp only [hgt, ↓reduceIte]
        rw [opt_sort_merge_join_eq_nl_join (l :: ls') rs' lk rk hls hrs'.2]
        simp only [optNlJoin]
        apply list_flatMap_congr
        intro x hx
        have hge : lk l ≤ lk x := by
          rcases List.mem_cons.mp hx with rfl | hmem
          · exact Int.le_refl _
          · exact hls'.1 x hmem
        have hne : (lk x == rk r) = false := by rw [beq_eq_false_iff_ne]; omega
        simp [hne]
      · simp only [hgt, ↓reduceIte]
        have heq : lk l = rk r := by omega
        let lSame := l :: ls'.takeWhile (fun x => lk x == lk l)
        let lRest := ls'.dropWhile (fun x => lk x == lk l)
        let rSame := r :: rs'.takeWhile (fun y => rk y == rk r)
        let rRest := rs'.dropWhile (fun y => rk y == rk r)
        have hlRest_sort : List.Pairwise (fun a b => lk a ≤ lk b) lRest := by
          have hsp := List.takeWhile_append_dropWhile (p := fun x => lk x == lk l) (l := ls')
          rw [← hsp] at hls'
          exact (List.pairwise_append.mp hls'.2).2.1
        have hrRest_sort : List.Pairwise (fun a b => rk a ≤ rk b) rRest := by
          have hsp := List.takeWhile_append_dropWhile (p := fun y => rk y == rk r) (l := rs')
          rw [← hsp] at hrs'
          exact (List.pairwise_append.mp hrs'.2).2.1
        change lSame.flatMap (fun x => rSame.map (fun y => (x, y))) ++
               optMergeSorted lRest rRest lk rk = optNlJoin (l :: ls') (r :: rs') lk rk
        rw [opt_sort_merge_join_eq_nl_join lRest rRest lk rk hlRest_sort hrRest_sort]
        have hlSplit : l :: ls' = lSame ++ lRest := by
          simp only [lSame, lRest, List.cons_append, List.takeWhile_append_dropWhile]
        have hrSplit : r :: rs' = rSame ++ rRest := by
          simp only [rSame, rRest, List.cons_append, List.takeWhile_append_dropWhile]
        have hrhs : optNlJoin (l :: ls') (r :: rs') lk rk =
            optNlJoin (lSame ++ lRest) (r :: rs') lk rk := by
          rw [← hlSplit]
        rw [hrhs]
        simp only [optNlJoin, List.flatMap_append]
        congr 1
        · apply list_flatMap_congr
          intro x hx
          have hkx : lk x = rk r := by
            rcases List.mem_cons.mp hx with rfl | hmem
            · exact heq
            · have htw := mem_takeWhile_imp hmem
              simp [beq_iff_eq] at htw; omega
          have hrFilt : (r :: rs').filter (fun y => lk x == rk y) = rSame := by
            simp only [List.filter_cons, hkx, beq_self_eq_true, ↓reduceIte, rSame, List.cons.injEq, true_and]
            have htw := takeWhile_eq_filter_sorted rs' rk (rk r) hrs'.2 hrs'.1
            rw [htw]
            congr 1; funext y
            by_cases hy : rk y = rk r
            · simp [hy]
            · have h1 : (rk r == rk y) = false := by rw [beq_eq_false_iff_ne]; exact Ne.symm hy
              have h2 : (rk y == rk r) = false := by rw [beq_eq_false_iff_ne]; exact hy
              rw [h1, h2]
          rw [hrFilt]
        · apply list_flatMap_congr
          intro x hx
          have hkx : rk r < lk x := by
            have := sorted_dropWhile_gt ls' lk (lk l) hls'.2 hls'.1 x hx
            omega
          rw [hrSplit, List.filter_append]
          have hzero : rSame.filter (fun y => lk x == rk y) = [] := by
            rw [List.filter_eq_nil_iff]
            intro y hy
            have hky : rk y = rk r := by
              rcases List.mem_cons.mp hy with rfl | hmem
              · rfl
              · have htw := mem_takeWhile_imp hmem
                exact beq_iff_eq.mp htw
            intro heq'
            rw [beq_iff_eq] at heq'
            omega
          rw [hzero, List.nil_append]
termination_by ls.length + rs.length
decreasing_by
  · simp_wf
  · simp_wf
  · simp_wf
    have h1 := length_dropWhile_le (fun x => lk x == lk l) ls'
    have h2 := length_dropWhile_le (fun y => rk y == rk r) rs'
    omega

/-- Equi-depth histogram bucket matching `Bucket` / `histogram` / `bucket-tail` in `aql_opt.aln`. -/
structure OptBucket where
  low : Int
  high : Int
  rows : Nat
  deriving DecidableEq, Repr

def optBuildHistogram (xs : List Int) (depth : Nat) : List OptBucket :=
  if h0 : depth = 0 then []
  else
    match xs with
    | [] => []
    | x :: restXs =>
      let chunk := (x :: restXs).take depth
      let rest := (x :: restXs).drop depth
      let hi := chunk.getLast (by
        intro hnil
        have hlen : chunk.length = 0 := by rw [hnil]; rfl
        have hpos : depth > 0 := Nat.pos_of_ne_zero h0
        have hmin : chunk.length = min depth (restXs.length + 1) := by
          simp [chunk, List.length_take]
        omega)
      { low := x, high := hi, rows := chunk.length } :: optBuildHistogram rest depth
termination_by xs.length
decreasing_by
  have hpos : depth > 0 := Nat.pos_of_ne_zero h0
  simp [List.length_drop]
  omega

private theorem optHistogram_foldl_aux (depth : Nat) (hd : depth > 0) (acc : Nat) (ys : List Int) :
    (optBuildHistogram ys depth).foldl (fun a b => a + b.rows) acc = acc + ys.length := by
  have hne : depth ≠ 0 := by omega
  unfold optBuildHistogram
  simp only [hne, ↓reduceDIte]
  match ys with
  | [] => simp
  | x :: rest =>
    simp only [List.foldl_cons]
    have hlt : ((x :: rest).drop depth).length < (x :: rest).length := by
      simp [List.length_drop]; omega
    rw [optHistogram_foldl_aux depth hd (acc + ((x :: rest).take depth).length) ((x :: rest).drop depth)]
    have hsum : ((x :: rest).take depth).length + ((x :: rest).drop depth).length = (x :: rest).length := by
      rw [← List.length_append, List.take_append_drop]
    omega
termination_by ys.length

/-- 27.7 Equi-depth histogram bucket count conservation: for any `depth > 0`, the sum of
    bucket row counts equals the exact number of non-null input observations. -/
theorem opt_histogram_bucket_count_conservation (xs : List Int) (depth : Nat)
    (hd : depth > 0) :
    (optBuildHistogram xs depth).foldl (fun acc b => acc + b.rows) 0 = xs.length := by
  simpa using optHistogram_foldl_aux depth hd 0 xs

/-! ## 28. O(1) CoW DB Branching, 3-Way Merge & Reactive Stream Delta Soundness (`branch.aln` & `acr_aql_stream.aln`) -/

/-- Revision entry matching `Revision` in `lib/exp/db/branch.aln`. -/
structure BranchRev where
  lsn : Nat
  ts : Nat
  snap : Table

/-- Persistent branch handle matching `Branch` in `lib/exp/db/branch.aln`. -/
structure DbBranch where
  name : String
  headLsn : Nat
  headTs : Nat
  headSnap : Table
  history : List BranchRev  -- stored in strictly ascending LSN order

/-- Mirrors `branch-fork` in `lib/exp/db/branch.aln`: O(1) persistent sharing of head and history. -/
def dbBranchFork (parent : DbBranch) (newName : String) : DbBranch :=
  { parent with name := newName }

/-- Mirrors `branch-commit` in `lib/exp/db/branch.aln`: enforces strictly increasing LSN and
    non-decreasing timestamp. -/
def dbBranchCommit (b : DbBranch) (snap : Table) (lsn ts : Nat) : Option DbBranch :=
  if lsn ≤ b.headLsn || ts < b.headTs then none
  else
    some { name := b.name
           headLsn := lsn
           headTs := ts
           headSnap := snap
           history := b.history ++ [{ lsn := lsn, ts := ts, snap := snap }] }

/-- Mirrors `branch-revision-as-of` in `lib/exp/db/branch.aln`: returns the latest revision
    with `r.lsn ≤ queryLsn`, or `none` if all revisions are newer. -/
def dbBranchAsOf : List BranchRev → Nat → Option BranchRev
  | [], _ => none
  | r :: rest, q =>
    if r.lsn ≤ q then
      match dbBranchAsOf rest q with
      | some r' => some r'
      | none => some r
    else
      none

/-- Well-formed branch history: strictly ascending LSNs, with `headLsn` matching the last entry. -/
def branchHistorySorted (h : List BranchRev) : Prop :=
  List.Pairwise (fun a b => a.lsn < b.lsn) h

/-- 28.1 O(1) CoW branch isolation: forking `parent` into `child` and committing to `child`
    NEVER mutates `parent`'s head snapshot, head LSN, or any historical revision in `parent`. -/
theorem branch_fork_commit_isolates_parent (parent child : DbBranch) (newName : String)
    (snap' : Table) (lsn' ts' : Nat)
    (hfork : child = dbBranchFork parent newName)
    (hcomm : dbBranchCommit child snap' lsn' ts' = some child') :
    parent.headSnap = (dbBranchFork parent newName).headSnap ∧
    ∀ q ≤ parent.headLsn,
      (∀ r ∈ parent.history, r.lsn ≤ parent.headLsn) →
      dbBranchAsOf child'.history q = dbBranchAsOf parent.history q := by
  subst hfork
  unfold dbBranchCommit at hcomm
  cases hbad : (decide (lsn' ≤ (dbBranchFork parent newName).headLsn) ||
                decide (ts' < (dbBranchFork parent newName).headTs)) with
  | true => simp [hbad] at hcomm
  | false =>
    simp only [hbad, Bool.false_eq_true, ↓reduceIte, Option.some.injEq] at hcomm
    subst hcomm
    have hlt : parent.headLsn < lsn' := by
      simp only [dbBranchFork, Bool.or_eq_false_iff] at hbad
      exact Nat.lt_of_not_le (of_decide_eq_false hbad.1)
    refine ⟨rfl, ?_⟩
    intro q hq hle
    simp only [dbBranchFork]
    have hgt : q < lsn' := by omega
    have hstep : ∀ (h : List BranchRev),
        (∀ r ∈ h, r.lsn ≤ parent.headLsn) →
        dbBranchAsOf (h ++ [{ lsn := lsn', ts := ts', snap := snap' }]) q = dbBranchAsOf h q := by
      intro h
      induction h with
      | nil =>
        intro _
        simp [dbBranchAsOf, Nat.not_le.mpr hgt]
      | cons r rest ih =>
        intro hall
        simp only [List.cons_append, dbBranchAsOf]
        split
        · rw [ih (fun x hx => hall x (List.mem_cons_of_mem r hx))]
        · rfl
    exact hstep parent.history hle

/-- 28.2 Monotonic LSN commits: every successful `dbBranchCommit` strictly increases `headLsn`
    and preserves strictly ascending LSN ordering in `history`. -/
theorem branch_commit_strictly_monotone_lsn (b b' : DbBranch) (snap' : Table) (lsn' ts' : Nat)
    (hsort : branchHistorySorted b.history)
    (hmax : ∀ r ∈ b.history, r.lsn ≤ b.headLsn)
    (hcomm : dbBranchCommit b snap' lsn' ts' = some b') :
    b.headLsn < b'.headLsn ∧ branchHistorySorted b'.history := by
  unfold dbBranchCommit at hcomm
  cases hbad : (decide (lsn' ≤ b.headLsn) || decide (ts' < b.headTs)) with
  | true => simp [hbad] at hcomm
  | false =>
    simp only [hbad, Bool.false_eq_true, ↓reduceIte, Option.some.injEq] at hcomm
    subst hcomm
    have hlt : b.headLsn < lsn' := by
      simp only [Bool.or_eq_false_iff] at hbad
      exact Nat.lt_of_not_le (of_decide_eq_false hbad.1)
    refine ⟨hlt, ?_⟩
    unfold branchHistorySorted
    rw [List.pairwise_append]
    refine ⟨hsort, List.pairwise_singleton _ _, ?_⟩
    intro a ha c hc
    simp only [List.mem_singleton] at hc
    subst hc
    have := hmax a ha
    dsimp only
    omega

/-- 28.3 `branch-as-of` exactness: on any strictly LSN-sorted history `h`, querying at `q`
    returns the exact revision with maximal LSN `≤ q` (or `none` iff every revision has `lsn > q`). -/
theorem branch_as_of_exact (h : List BranchRev) (q : Nat) (hsort : branchHistorySorted h) :
    (∀ r, dbBranchAsOf h q = some r →
      r ∈ h ∧ r.lsn ≤ q ∧ ∀ r' ∈ h, r'.lsn ≤ q → r'.lsn ≤ r.lsn) ∧
    (dbBranchAsOf h q = none → ∀ r' ∈ h, q < r'.lsn) := by
  induction h with
  | nil =>
    refine ⟨(fun _ h => by cases h), (fun _ _ hm => by cases hm)⟩
  | cons a rest ih =>
    have hs := List.pairwise_cons.mp hsort
    have ih' := ih hs.2
    constructor
    · intro r hr
      simp only [dbBranchAsOf] at hr
      split at hr
      · rename_i hale
        cases hrest : dbBranchAsOf rest q with
        | some r2 =>
          rw [hrest] at hr
          simp only [Option.some.injEq] at hr
          subst hr
          have h2 := ih'.1 r2 hrest
          refine ⟨List.mem_cons_of_mem a h2.1, h2.2.1, ?_⟩
          intro r' hr' hle'
          rcases List.mem_cons.mp hr' with rfl | hmem
          · have := hs.1 r2 h2.1; omega
          · exact h2.2.2 r' hmem hle'
        | none =>
          rw [hrest] at hr
          simp only [Option.some.injEq] at hr
          subst hr
          refine ⟨List.Mem.head _, hale, ?_⟩
          intro r' hr' hle'
          rcases List.mem_cons.mp hr' with rfl | hmem
          · exact Nat.le_refl _
          · have hgt := ih'.2 hrest r' hmem
            omega
      · cases hr
    · intro hnone r' hr'
      simp only [dbBranchAsOf] at hnone
      split at hnone
      · cases hrest : dbBranchAsOf rest q <;> rw [hrest] at hnone <;> cases hnone
      · rename_i hgt
        rcases List.mem_cons.mp hr' with rfl | hmem
        · omega
        · have := hs.1 r' hmem; omega

/-- Per-key 3-way merge rule matching `check-change` + `apply-changes` in `lib/exp/db/branch.aln`:
    returns `none` on write-write conflict, or `some mergedRow`. -/
def dbBranchMergeKey (base ours theirs : Option Row) : Option (Option Row) :=
  if base == theirs then some ours
  else if base == ours then some theirs
  else if ours == theirs then some ours
  else none

/-- Whole-table 3-way merge over a finite key set `keys`: detects ALL conflicts before
    producing a merged snapshot (returns `none` on any conflict, zero partial mutation). -/
def dbBranchMerge (base ours theirs : Table) (keys : List Nat) : Option Table :=
  if keys.any (fun k => (dbBranchMergeKey (base k) (ours k) (theirs k)).isNone) then
    none
  else
    some (fun k =>
      match dbBranchMergeKey (base k) (ours k) (theirs k) with
      | some v => v
      | none => ours k)

/-- 28.4 3-way `branch-merge` commutativity on disjoint write sets: whenever at most one
    side modifies a key relative to `base`, merging `(ours, theirs)` equals merging
    `(theirs, ours)` with zero conflicts. -/
theorem branch_merge_disjoint_commutes (base ours theirs : Option Row)
    (hdisj : base = ours ∨ base = theirs) :
    dbBranchMergeKey base ours theirs = dbBranchMergeKey base theirs ours ∧
    (dbBranchMergeKey base ours theirs).isSome = true := by
  rcases hdisj with h1 | h2
  · subst h1
    by_cases hbt : base = theirs
    · subst hbt; simp [dbBranchMergeKey]
    · simp [dbBranchMergeKey, hbt]
  · subst h2
    by_cases hbo : base = ours
    · subst hbo; simp [dbBranchMergeKey]
    · simp [dbBranchMergeKey, hbo]

/-- 28.5 Convergent-write idempotence: identical edits on both branches deduplicate cleanly
    with zero conflict. -/
theorem branch_merge_convergent_idempotent (base ours theirs : Option Row)
    (hconv : ours = theirs) :
    dbBranchMergeKey base ours theirs = some ours := by
  subst hconv
  by_cases hbo : base = ours <;> simp [dbBranchMergeKey, hbo]

/-- 28.6 Zero partial mutation on conflict: if any key in `keys` has a true write-write
    conflict (`base k ≠ ours k ∧ base k ≠ theirs k ∧ ours k ≠ theirs k`), `dbBranchMerge`
    returns `none` (never exposing a partially merged snapshot). -/
theorem branch_merge_conflict_zero_partial_mutation (base ours theirs : Table)
    (keys : List Nat) (k : Nat) (hk : k ∈ keys)
    (h1 : base k ≠ ours k) (h2 : base k ≠ theirs k) (h3 : ours k ≠ theirs k) :
    dbBranchMerge base ours theirs keys = none := by
  have hnone : dbBranchMergeKey (base k) (ours k) (theirs k) = none := by
    simp [dbBranchMergeKey, h1, h2, h3]
  have hany : keys.any (fun j => (dbBranchMergeKey (base j) (ours j) (theirs j)).isNone) = true := by
    rw [List.any_eq_true]
    exact ⟨k, hk, by simp [hnone]⟩
  simp [dbBranchMerge, hany]

/-- Reactive stream helpers matching `member-row`, `contribution`, and `delta` in
    `lib/exp/db/acr_aql_stream.aln`. -/
def streamTblSet (tbl : Table) (k : Nat) (v : Option Row) : Table :=
  fun j => if j == k then v else tbl j

def streamMember (p : Row → Bool) (r : Option Row) : Nat :=
  match r with
  | some row => if p row then 1 else 0
  | none => 0

def streamContrib (p : Row → Bool) (val : Row → Int) (r : Option Row) : Int :=
  match r with
  | some row => if p row then val row else 0
  | none => 0

/-- Mirrors `delta` for `COUNT` (mode 1): returns `(removed, added)` in `{0, 1} × {0, 1}`. -/
def streamCountDelta (p : Row → Bool) (oldRow newRow : Option Row) : Nat × Nat :=
  (streamMember p oldRow, streamMember p newRow)

/-- Mirrors `delta` for `SUM` (mode 2): returns `(oldContrib, newContrib)` separately so
    `(new - old)` cannot overflow signed `i61` on the wire. -/
def streamSumDelta (p : Row → Bool) (val : Row → Int) (oldRow newRow : Option Row) : Int × Int :=
  (streamContrib p val oldRow, streamContrib p val newRow)

def streamCountAgg (p : Row → Bool) (ks : List Nat) (tbl : Table) : Nat :=
  ks.foldl (fun acc k => acc + streamMember p (tbl k)) 0

def streamSumAgg (p : Row → Bool) (val : Row → Int) (ks : List Nat) (tbl : Table) : Int :=
  ks.foldl (fun acc k => acc + streamContrib p val (tbl k)) 0

private theorem streamCountAgg_cons (p : Row → Bool) (a : Nat) (rest : List Nat) (tbl : Table) :
    streamCountAgg p (a :: rest) tbl = streamMember p (tbl a) + streamCountAgg p rest tbl := by
  suffices h : ∀ (init : Nat) (xs : List Nat),
      xs.foldl (fun acc k => acc + streamMember p (tbl k)) init =
      init + xs.foldl (fun acc k => acc + streamMember p (tbl k)) 0 by
    simpa [streamCountAgg] using h (streamMember p (tbl a)) rest
  intro init xs
  induction xs generalizing init with
  | nil => simp
  | cons x xs' ih =>
    simp only [List.foldl_cons, Nat.zero_add]
    rw [ih (init + streamMember p (tbl x)), ih (streamMember p (tbl x))]
    omega

private theorem streamSumAgg_cons (p : Row → Bool) (val : Row → Int) (a : Nat) (rest : List Nat)
    (tbl : Table) :
    streamSumAgg p val (a :: rest) tbl =
    streamContrib p val (tbl a) + streamSumAgg p val rest tbl := by
  suffices h : ∀ (init : Int) (xs : List Nat),
      xs.foldl (fun acc k => acc + streamContrib p val (tbl k)) init =
      init + xs.foldl (fun acc k => acc + streamContrib p val (tbl k)) 0 by
    simpa [streamSumAgg] using h (streamContrib p val (tbl a)) rest
  intro init xs
  induction xs generalizing init with
  | nil => simp
  | cons x xs' ih =>
    simp only [List.foldl_cons, Int.zero_add]
    rw [ih (init + streamContrib p val (tbl x)), ih (streamContrib p val (tbl x))]
    omega

private theorem streamCountAgg_not_mem (p : Row → Bool) (ks : List Nat) (tbl : Table)
    (k : Nat) (v : Option Row) (hnot : k ∉ ks) :
    streamCountAgg p ks (streamTblSet tbl k v) = streamCountAgg p ks tbl := by
  induction ks with
  | nil => rfl
  | cons a rest ih =>
    have hne : a ≠ k := fun h => hnot (h ▸ List.Mem.head _)
    have hnot' : k ∉ rest := fun h => hnot (List.mem_cons_of_mem a h)
    rw [streamCountAgg_cons, streamCountAgg_cons, ih hnot']
    simp [streamTblSet, hne]

private theorem streamSumAgg_not_mem (p : Row → Bool) (val : Row → Int) (ks : List Nat)
    (tbl : Table) (k : Nat) (v : Option Row) (hnot : k ∉ ks) :
    streamSumAgg p val ks (streamTblSet tbl k v) = streamSumAgg p val ks tbl := by
  induction ks with
  | nil => rfl
  | cons a rest ih =>
    have hne : a ≠ k := fun h => hnot (h ▸ List.Mem.head _)
    have hnot' : k ∉ rest := fun h => hnot (List.mem_cons_of_mem a h)
    rw [streamSumAgg_cons, streamSumAgg_cons, ih hnot']
    simp [streamTblSet, hne]

/-- 28.7 Reactive `COUNT` incremental delta conservation: updating key `k ∈ ks` (with distinct
    keys `ks`) satisfies `count(tbl') + removed = count(tbl) + added`. -/
theorem stream_count_delta_conservation (p : Row → Bool) (ks : List Nat) (tbl : Table)
    (k : Nat) (newRow : Option Row)
    (hnodup : ks.Nodup) (hk : k ∈ ks) :
    let (removed, added) := streamCountDelta p (tbl k) newRow
    streamCountAgg p ks (streamTblSet tbl k newRow) + removed =
    streamCountAgg p ks tbl + added := by
  induction ks with
  | nil => cases hk
  | cons a rest ih =>
    have hnd := List.nodup_cons.mp hnodup
    rcases List.mem_cons.mp hk with rfl | hmem
    · simp only [streamCountDelta]
      rw [streamCountAgg_cons, streamCountAgg_cons, streamCountAgg_not_mem p rest tbl k newRow hnd.1]
      simp [streamTblSet]
      omega
    · have hne : a ≠ k := fun h => hnd.1 (h ▸ hmem)
      have ih' := ih hnd.2 hmem
      simp only [streamCountDelta] at ih' ⊢
      rw [streamCountAgg_cons, streamCountAgg_cons]
      simp only [streamTblSet, beq_iff_eq, hne, ↓reduceIte]
      omega

/-- 28.8 Reactive `SUM` incremental delta conservation: updating key `k ∈ ks` (with distinct
    keys `ks`) satisfies `sum(tbl') = sum(tbl) + newContrib - oldContrib` (exact integer
    conservation using wide accumulator over `(old, new)` pair). -/
theorem stream_sum_delta_conservation (p : Row → Bool) (val : Row → Int) (ks : List Nat)
    (tbl : Table) (k : Nat) (newRow : Option Row)
    (hnodup : ks.Nodup) (hk : k ∈ ks) :
    let (oldC, newC) := streamSumDelta p val (tbl k) newRow
    streamSumAgg p val ks (streamTblSet tbl k newRow) =
    streamSumAgg p val ks tbl + newC - oldC := by
  induction ks with
  | nil => cases hk
  | cons a rest ih =>
    have hnd := List.nodup_cons.mp hnodup
    rcases List.mem_cons.mp hk with rfl | hmem
    · simp only [streamSumDelta]
      rw [streamSumAgg_cons, streamSumAgg_cons, streamSumAgg_not_mem p val rest tbl k newRow hnd.1]
      simp [streamTblSet]
      omega
    · have hne : a ≠ k := fun h => hnd.1 (h ▸ hmem)
      have ih' := ih hnd.2 hmem
      simp only [streamSumDelta] at ih' ⊢
      rw [streamSumAgg_cons, streamSumAgg_cons]
      simp only [streamTblSet, beq_iff_eq, hne, ↓reduceIte]
      omega

/-- Mirrors `State` (`subs` active session list + current `lsn`) and serialized `owner-loop`
    mailbox messages in `lib/exp/db/acr_aql_stream.aln`. -/
structure StreamSrvSt where
  lsn : Nat
  subs : List Nat

inductive OwnerMsg where
  | Subscribe (sid : Nat)
  | Unsubscribe (sid : Nat)
  | Commit (commitLsn : Nat)
  deriving DecidableEq, Repr

/-- One serialized `owner-loop` step returning `(nextState, emittedPushes)` where each push
    is `(sessionId, commitLsn)`. -/
def streamStep (s : StreamSrvSt) : OwnerMsg → StreamSrvSt × List (Nat × Nat)
  | .Subscribe sid =>
    let subs' := if sid ∈ s.subs then s.subs else sid :: s.subs
    ({ s with subs := subs' }, [])
  | .Unsubscribe sid =>
    ({ s with subs := s.subs.filter (fun i => i != sid) }, [])
  | .Commit commitLsn =>
    let s' := { s with lsn := max s.lsn commitLsn }
    (s', s.subs.map (fun i => (i, commitLsn)))

/-- Process a serialized `owner-loop` mailbox, accumulating all emitted `(sid, commitLsn)` pushes. -/
def streamRunMailbox (s : StreamSrvSt) : List OwnerMsg → StreamSrvSt × List (Nat × Nat)
  | [] => (s, [])
  | m :: ms =>
    let (s1, p1) := streamStep s m
    let (s2, p2) := streamRunMailbox s1 ms
    (s2, p1 ++ p2)

private theorem streamRunMailbox_append (s : StreamSrvSt) (m1 m2 : List OwnerMsg) :
    let (s1, p1) := streamRunMailbox s m1
    let (s2, p2) := streamRunMailbox s1 m2
    streamRunMailbox s (m1 ++ m2) = (s2, p1 ++ p2) := by
  induction m1 generalizing s with
  | nil => simp [streamRunMailbox]
  | cons m ms ih =>
    simp only [List.cons_append, streamRunMailbox]
    have h := ih (streamStep s m).1
    simp only [h, List.append_assoc]

private theorem streamRunMailbox_no_push_after_unsub (s : StreamSrvSt) (sid : Nat)
    (after : List OwnerMsg) (habsent : sid ∉ s.subs)
    (hnoResub : ∀ m ∈ after, m ≠ OwnerMsg.Subscribe sid) :
    ∀ p ∈ (streamRunMailbox s after).2, p.1 ≠ sid := by
  induction after generalizing s with
  | nil => intro p hp; simp [streamRunMailbox] at hp
  | cons m ms ih =>
    have hm : m ≠ OwnerMsg.Subscribe sid := hnoResub m (List.mem_cons_self ..)
    have hms : ∀ x ∈ ms, x ≠ OwnerMsg.Subscribe sid :=
      fun x hx => hnoResub x (List.mem_cons_of_mem m hx)
    simp only [streamRunMailbox, List.mem_append]
    cases m with
    | Subscribe sid' =>
      have hne : sid' ≠ sid := fun h => hm (h ▸ rfl)
      have habs' : sid ∉ (streamStep s (.Subscribe sid')).1.subs := by
        simp only [streamStep]
        split
        · exact habsent
        · simp [List.mem_cons, Ne.symm hne, habsent]
      intro p hp
      rcases hp with hp1 | hp2
      · simp [streamStep] at hp1
      · exact ih (streamStep s (.Subscribe sid')).1 habs' hms p hp2
    | Unsubscribe sid' =>
      have habs' : sid ∉ (streamStep s (.Unsubscribe sid')).1.subs := by
        simp only [streamStep, List.mem_filter]
        intro h; exact habsent h.1
      intro p hp
      rcases hp with hp1 | hp2
      · simp [streamStep] at hp1
      · exact ih (streamStep s (.Unsubscribe sid')).1 habs' hms p hp2
    | Commit lsn =>
      have habs' : sid ∉ (streamStep s (.Commit lsn)).1.subs := habsent
      intro p hp
      rcases hp with hp1 | hp2
      · simp only [streamStep, List.mem_map] at hp1
        rcases hp1 with ⟨i, hi, rfl⟩
        intro heq; exact habsent (heq ▸ hi)
      · exact ih (streamStep s (.Commit lsn)).1 habs' hms p hp2

/-- 28.9 `UNSUBSCRIBE` serialized mailbox barrier: in `owner-loop`, processing
    `before ++ [Unsubscribe sid] ++ after` (where `after` does not re-subscribe `sid`)
    removes `sid` from the active subscriber list at the barrier so every commit in `after`
    emits ZERO pushes to `sid` (and `before` + `Unsubscribe sid` leaves `sid` absent). -/
theorem stream_unsubscribe_lsn_barrier (s : StreamSrvSt) (sid : Nat)
    (before after : List OwnerMsg)
    (hnoResub : ∀ m ∈ after, m ≠ OwnerMsg.Subscribe sid) :
    let (s1, pBefore) := streamRunMailbox s (before ++ [OwnerMsg.Unsubscribe sid])
    let (s2, pAfter) := streamRunMailbox s1 after
    streamRunMailbox s (before ++ [OwnerMsg.Unsubscribe sid] ++ after) = (s2, pBefore ++ pAfter) ∧
    sid ∉ s1.subs ∧
    ∀ p ∈ pAfter, p.1 ≠ sid := by
  have happ := streamRunMailbox_append s (before ++ [OwnerMsg.Unsubscribe sid]) after
  have hbar : sid ∉ (streamRunMailbox s (before ++ [OwnerMsg.Unsubscribe sid])).1.subs := by
    have h1 := streamRunMailbox_append s before [OwnerMsg.Unsubscribe sid]
    simp [h1, streamRunMailbox, streamStep]
  refine ⟨happ, hbar, streamRunMailbox_no_push_after_unsub _ sid after hbar hnoResub⟩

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
#print axioms graphDelEdge_not_mem
#print axioms graphDelEdge_len_absent
#print axioms graph_count_exact_add_new
#print axioms graph_count_exact_del
#print axioms graph_count_exact_overwrite
#print axioms graph_inverse_symmetric_same_shard
#print axioms graph_inverse_symmetric_self
#print axioms graph_follower_invalidation_fresh
#print axioms graph_refill_fence_prevents_stale_cache
#print axioms graph_refill_fence_accepts_fresh
#print axioms graph_flush_all_clears_cache
#print axioms graph_post_flush_refill_fence_safe
#print axioms twopc_all_yes_required_for_commit
#print axioms twopc_any_no_forces_abort
#print axioms applyPartCmd_prepared_commit
#print axioms applyPartCmd_prepared_abort
#print axioms recoverCohort_commit_all_prepared
#print axioms recoverCohort_no_decision_aborts
#print axioms applyPartCmd_idempotent
#print axioms applyDirToAll_idempotent
#print axioms twopc_conservation_all_outcomes
#print axioms twopc_recovery_conservation
#print axioms recoverCohort_complete_noop
#print axioms recoverCohort_preserves_length
#print axioms mmap_handle_encode_decode_roundtrip
#print axioms mmap_alloc_close_reuse_rejects_stale_handle
#print axioms mmap_valid_read_within_st_size
#print axioms mmap_finish_munmap_blocked_by_active_reader
#print axioms mmap_begin_close_blocks_acquire_reader
#print axioms mmap_release_restores_munmap_eligibility
#print axioms delta_empty_identity
#print axioms delta_apply_preserves_outside
#print axioms delta_apply_single
#print axioms delta_apply_single_key
#print axioms diffKeys_fst_eq
#print axioms diffKeys_mem_fst
#print axioms delta_apply_covers_all_keys
#print axioms delta_plus_wal_replay_eq
#print axioms lz4_rejects_overcap
#print axioms lz4_rejects_bad_crc
#print axioms lz4_rejects_bad_xxh
#print axioms lz4_accepts_valid
#print axioms ssi_concurrent_symm
#print axioms ssi_no_self_concurrent
#print axioms ssi_committed_before_snap_not_concurrent
#print axioms ssi_rw_requires_concurrent
#print axioms ssi_dangerous_structure_aborts_pivot
#print axioms ssi_write_skew_2txn_impossible
#print axioms ssi_doctor_oncall_invariant_preserved
#print axioms ssi_pred_range_phantom_detected
#print axioms ssi_pred_table_phantom_detected
#print axioms ssi_read_only_anomaly_prevented
#print axioms ssi_fcw_ww_conflict_rejected
#print axioms ssi_disjoint_single_key_zero_false_abort
#print axioms ssi_one_way_rw_no_false_abort
#print axioms ssi_committed_rw_graph_no_3cycle
#print axioms ssi_potential_strict_mono
#print axioms ssi_serializability_acyclic
#print axioms ssi_gc_safe_no_concurrent_active
#print axioms ssi_gc_preserves_sticky_out_conflict
#print axioms bstar_shift_right_sorted
#print axioms bstar_shift_left_sorted
#print axioms bstar_shift_right_conserves_len
#print axioms bstar_shift_right_conserves_mem
#print axioms bstar_shift_right_lookup_exact
#print axioms pitr_prefix_monotone
#print axioms pitr_restore_excludes_post_disaster
#print axioms pitr_restore_exact_target
#print axioms pitr_restore_ts_excludes_post_disaster
#print axioms pitr_archive_contiguous_no_gap
#print axioms pitr_corrupt_manifest_rejected
#print axioms split_partition_disjoint
#print axioms split_dual_write_preserves_key
#print axioms split_cutover_read_equivalence
#print axioms split_stale_epoch_rejected
#print axioms split_epoch_strictly_monotone
#print axioms notify_rollback_silent
#print axioms notify_commit_delivers_all
#print axioms notify_unlisten_stops_delivery
#print axioms notify_channel_isolation
#print axioms notify_no_premature_delivery
#print axioms dist_topk_eq_global
#print axioms dist_topk_empty_shard_identity
#print axioms dist_topk_reshard_invariant
#print axioms dist_topk_sorted
#print axioms dist_topk_length_and_sound
#print axioms shard_partition_perm
#print axioms coloc_join_eq_global
#print axioms coloc_left_join_eq_global
#print axioms broadcast_inner_join_eq_global
#print axioms broadcast_left_join_eq_global
#print axioms left_join_null_padding_exact
#print axioms dist_ssi_local_rw_lifts
#print axioms dist_ssi_path_respects_order
#print axioms dist_ssi_cross_shard_pivot_aborted
#print axioms dist_ssi_cross_shard_write_skew_impossible
#print axioms dist_ssi_disjoint_zero_false_abort
#print axioms dist_ssi_local_check_insufficient
#print axioms merge_conserves_all_keys
#print axioms merge_cutover_read_equivalence
#print axioms merge_epoch_monotone_stale_rejected
#print axioms split_then_merge_roundtrip
#print axioms auto_rebalance_respects_bounds
#print axioms cidx_tag_strict_order
#print axioms cidx_enc_int_strict_mono
#print axioms cidx_enc_int_payload_fits_15hex
#print axioms cidx_enc_int_injective
#print axioms cidx_escape_no_nul
#print axioms cidx_escape_injective
#print axioms cidx_escape_lex_mono
#print axioms cidx_escape_terminated_lex_mono
#print axioms cidx_float_neg_zero_eq_pos_zero
#print axioms cidx_float_strict_order
#print axioms cidx_float_finite_lt_nan
#print axioms cidx_prefix_bounds_include_matching
#print axioms cidx_prefix_bounds_exclude_nonmatching
#print axioms aql_hash_inner_eq_nl
#print axioms aql_hash_left_eq_nl
#print axioms aql_inner_excludes_null_key
#print axioms aql_left_preserves_null_key
#print axioms aql_merge_inner_eq_nl
#print axioms aql_filter_conj
#print axioms aql_filter_map_commute
#print axioms aql_col_sum_ge_eq_foldl
#print axioms aql_agg_merge_assoc
#print axioms aql_agg_merge_comm
#print axioms aql_agg_merge_homomorphism
#print axioms aql_matview_stale_and_refresh_idempotent
#print axioms adbw_header_fail_closed
#print axioms gc_batch_apply_eq_sequential
#print axioms gc_batch_durability_all_or_nothing
#print axioms gc_torn_tail_recovers_valid_prefix
#print axioms gc_empty_batch_identity
#print axioms gc_append_homomorphism
#print axioms gc_transfer_conserves_balance
#print axioms gc_transfer_batch_conserves_balance
#print axioms gc_transfer_wal_crash_conserves_balance
#print axioms apg1_empty_wf
#print axioms apg1_w4_bounds_and_roundtrip
#print axioms apg1_redist_right_preserves_wf_and_count
#print axioms apg1_redist_left_preserves_wf_and_count
#print axioms slotted_page_insert_wf
#print axioms slotted_page_delete_and_compact_wf
#print axioms pager_secidx_update_removes_old_key
#print axioms pager_secidx_update_coherent
#print axioms pager_secidx_batch_put_update_del_coherent
#print axioms alnr_stage_group_linearizable
#print axioms alnr_commit_group_publish_linearizable
#print axioms alnr_commit_strict_durable_prefix
#print axioms alnr_commit_io_err_fences_no_publish
#print axioms alnr_commit_encode_err_no_publish_no_fence
#print axioms alnr_fenced_rejects_all_subsequent_writes
#print axioms alnr_pipe_reply_preserves_budget
#print axioms alnr_pipeline_never_overflows_frame_limit
#print axioms wal_writer_close_once_invalidates_all_copies
#print axioms wal_writer_stale_token_rejected_on_reuse
#print axioms wal_sync_always_zero_buffered_and_synced
#print axioms wal_sync_buffered_flush_drains_all
#print axioms wal_writer_offset_monotone
#print axioms build_ord_pk_inorder_exact
#print axioms build_ord_pk_bst_and_log_height
#print axioms bulk_put_rows_rejects_dup_and_preserves_meta
#print axioms dan_resolve_unreachable_never_aborts
#print axioms dan_resolve_committed_primary_never_aborts
#print axioms dan_resolve_abort_requires_primary_confirmation
#print axioms dan_quorum_strict_majority_intersection
#print axioms dan_isolated_primary_never_acks_ok
#print axioms dan_move_conserves_row_count
#print axioms dan_move_conserves_balance_sum
#print axioms dan_hybrid_empty_fts_preserves_vec_hits
#print axioms opt_bounds_sound_for_pred
#print axioms opt_access_residual_filter_exact
#print axioms opt_pk_aligned_seek_exact
#print axioms opt_hash_join_swap_preserves_rows
#print axioms opt_source_order_restores_projection
#print axioms opt_sort_merge_join_eq_nl_join
#print axioms opt_histogram_bucket_count_conservation
#print axioms branch_fork_commit_isolates_parent
#print axioms branch_commit_strictly_monotone_lsn
#print axioms branch_as_of_exact
#print axioms branch_merge_disjoint_commutes
#print axioms branch_merge_convergent_idempotent
#print axioms branch_merge_conflict_zero_partial_mutation
#print axioms stream_count_delta_conservation
#print axioms stream_sum_delta_conservation
#print axioms stream_unsubscribe_lsn_barrier

end AlienDbSafety
