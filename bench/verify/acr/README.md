# ACR Formal Proofs (`bench/verify/acr/`)

`bench/verify/acr/` holds four dependency-free Lean 4 formalizations covering ACR runtime concurrency protocols, Raft consensus safety, CRDT/SWIM Strong Eventual Consistency (SEC), and typed actor session safety. Every file imports at most `Std.Tactic`, requires neither Lake nor Mathlib, and is verified by `make verify-acr` (wired into `make verify`) with `lean -DwarningAsError=true`, static rejection of `sorry`/`sorryAx`/`axiom`/`admit`/`native_decide`/`opaque`/`unsafe`/`extern`/`implemented_by`, and a kernel `#print axioms` audit over every public theorem (standard kernel axioms `propext`, `Classical.choice`, `Quot.sound` only).

All models are hand-written abstractions of the Alien runtime and standard-library sources listed below, not mechanically extracted from them. Each file's header and the assumptions section below list every modeling simplification.

## Overview (198 public theorems)

| Module | Theorems | Scope | Source |
| --- | ---: | --- | --- |
| [`AcrProtocols.lean`](AcrProtocols.lean) | 28 | 5 ACR runtime concurrency protocols (generational handles, `ST_WAITING_IO` wake tokens, direct recv handoff, Dekker idle-worker sleep, dirty-I/O reaping & forced-exit kill) | `src/xa_acr_{reactor,runtime,dirty_io,links}.aln` |
| [`RaftSafety.lean`](RaftSafety.lean) | 46 | Finite-cluster Raft transition system (Election Safety, Log Matching, Figure 8 Leader Completeness, State Machine Safety, Snapshot Monotonicity & Safety, plus 1-node and full 8-step 3-node non-vacuity witnesses) | [`lib/acr_raft.aln`](../../../lib/acr_raft.aln) |
| [`CrdtSec.lean`](CrdtSec.lean) | 90 | Generic SEC semilattice laws, G-Counter, PN-Counter, LWW-Register, OR-Set (`ORSet`, `ORSetC`, and wire-closed unique-owner `ORSetU`), finite-antichain `MVReg`, full 5-variant `CrdtValModel` `OrdSum`, and SWIM `(incarnation, statusRank)` rumor-merge & refutation | [`lib/acr_crdt.aln`](../../../lib/acr_crdt.aln), [`lib/acr_swim.aln`](../../../lib/acr_swim.aln) |
| [`SessionSafety.lean`](SessionSafety.lean) | 34 | Finite-state binary session protocol graphs (dual involution, credit balance, deadlock freedom, crash cleanup), batched-credit SPSC channels, and one-shot `session-call` orphan freedom | [`lib/acr_session.aln`](../../../lib/acr_session.aln) |

## 1. ACR Runtime Concurrency Protocols (`AcrProtocols.lean`, 28 theorems)

The 28 public theorems fall into three groups:

- 5 inductive invariants, one `reachable_inv` per protocol. Each is a real induction over every transition.
- 4 non-vacuity witnesses. Each builds a concrete reachable trace showing that the interesting race is actually possible in the model.
- 19 safety or progress corollaries of those invariants. A few of them only project one field of an invariant (`handle_no_refcount_overflow`, `handoff_streak_bounded`, `single_claim_per_sleep_epoch`). They are listed for readability and add no extra proof strength.

None of them is a tautology that holds by `rfl` or by definition alone.

### 1.1 Generational socket handle table (`Handle`)

Models slot word `+0` (48-bit generation), the packed `+8` word (fd number, `CLOSING` bit, 32-bit reference count), and ghost bookkeeping that records who holds each reference. Getters are modeled as the real two-step `rt_acr_tcp_fd_get`: a CAS bump of `+8` that compares only the packed word, followed by a `+0` re-check that either validates or rolls back with `rt_acr_tcp_fd_put` on the newer generation `g2`. Any number of getters may sit between their CAS and their re-check at once.

| Model step | Source |
| --- | --- |
| `publish` | `rt_acr_tcp_fd_publish`, `src/xa_acr_reactor.aln:1233-1269` (generation wrap at `:1259-1260`) |
| `casBump`, `validate`, `reject`, `rollbackPut` | `rt_acr_tcp_fd_get`, `src/xa_acr_reactor.aln:1304-1332` (cap at `:1317`, CAS at `:1322`, rollback at `:1330`) |
| `take` | `rt_acr_tcp_fd_take`, `src/xa_acr_reactor.aln:1336-1355` |
| `borrowerPut`, `closerPut`, `drop` | `rt_acr_tcp_fd_put`, `src/xa_acr_reactor.aln:1359-1401` |

- `Handle.reachable_inv`: the count equals active borrows plus in-flight bumps plus pending rollbacks plus the closer. It stays at or below `2^32 - 1`, and at or below `2^32 - 2` while the slot is open. A live count implies a live fd, every active borrow names the current generation, and the close history has no duplicates.
- `Handle.handle_no_refcount_overflow`: projection of the count bounds.
- `Handle.handle_borrow_is_current`: every validated borrow names the slot's current generation and a live fd, so a stale handle never obtains a usable borrow. This holds even after a transient bump on a foreign generation.
- `Handle.handle_close_only_unreferenced`: the step that closes the fd leaves zero references. After it, no borrower, in-flight getter, pending rollback, or closer remains.
- `Handle.handle_foreign_generation_bump_reachable` (witness): the ABA window is reachable. The sequence is close, republish with the same fd number, then a getter that checked the old generation wins its CAS on the new one.

### 1.2 `ST_WAITING_IO` wake tokens and the caller loop (`IO`)

Models one actor across any number of re-armed I/O operations, for both reactor and dirty-I/O waits: the caller loop `while completion == 0: park_wait_io` (the reactor variant always parks once first), one-shot `xchg` consumption of `act+216`, completion publication before wake, wakes still in flight (`wakePending`), and forced-exit cancellation of a reactor wait.

| Model step | Source |
| --- | --- |
| `park`, `returnFrame` (reactor) | `rt_acr_reactor_wait_impl`, `src/xa_acr_reactor.aln:809-813` |
| `park`, `returnFrame` (dirty I/O) | dirty job submit loop, `src/xa_acr_dirty_io.aln:1563-1564` |
| `consume`, `parkCommit`, `dispatch` | `rt_acr_park_wait_io`, `src/xa_acr_runtime.aln:1100-1114` |
| `completed`, `deliver` | waiter `+56` / job `+120` publication, then `rt_acr_wake_from_io`, `src/xa_acr_runtime.aln:1117` |
| `cancelReactor` | `rt_acr_reactor_cancel_actor`, `src/xa_acr_reactor.aln:464-467` |
| `markDirty` | `act+192 = 2` in `rt_acr_otp_force_exit`, `src/xa_acr_links.aln:64-66` |

- `IO.reachable_inv`: a completer owns the waiter frame exactly while the completion is unpublished, and an owned frame is live. A parked actor is inside `park_wait_io` with no token. If the actor is inside `park_wait_io`, its completion is published, and no token is present, then a wake is still in flight.
- `IO.completed_cannot_repark`: once the actor has left `park_wait_io` with its completion published, no step can park it.
- `IO.io_parked_published_owes_wake`: a parked actor whose completion is published always has a wake in flight.
- `IO.io_delivered_not_parked`: if the completion is published, the completer has released the frame, and every wake has been delivered, the actor is not in `ST_WAITING_IO`.
- `IO.io_no_lost_wakeup`: in the published-but-parked case, a single `deliver` step makes the actor ready (conditional progress, not fairness).
- `IO.io_no_premature_stack_reuse`: while a completer owns the frame, the frame is live and the completion is unpublished.
- `IO.published_can_still_be_parked` (witness): the gap between publication and wake is reachable.

### 1.3 Direct recv handoff and `finish_task_switch` locking (`Handoff`)

Models two workers and unboundedly many actors across rotating handoff chains (`A -> B -> C -> A`), `rt_acr_try_recv_handoff`, `rt_acr_ctx_switch`, `rt_acr_finish_handoff`, receiver wakes, peer worker resumptions, and the `w+120` streak cap of 64.

| Model step | Source |
| --- | --- |
| `startHandoff` | `rt_acr_try_recv_handoff`, `src/xa_acr_runtime.aln:702-739` (cap at `:707`, increment at `:735`) |
| `switchDone` | `rt_acr_ctx_switch` call, `src/xa_acr_runtime.aln:737` |
| `finish` | `rt_acr_finish_handoff`, `src/xa_acr_runtime.aln:688`; called at `:738` (`tryRecvHandoff`), `:1000-1004` (`schedulerReturn`), `:1111` (`parkIOReturn`), `:1423` (`actorEntry`), `:1518` (`yieldReturn`, in `rt_acr_poll_slow`), `:1592` (`recvMboxReturn`), and `src/xa_acr_reactor.aln:2303` (`nodeBackoffReturn`) |
| `otherWorkerResume`, `enterScheduler`, `resetStreak` | `rt_acr_worker_entry`, `src/xa_acr_runtime.aln:857` (streak reset at `:906-907`) |

- `Handoff.reachable_inv`: no actor is claimed by two workers at once; claimed actors are not runnable, `prev != next`, and every streak is at most 64.
- `Handoff.handoff_no_concurrent_stack_exec`: no two workers execute the same actor's stack at once.
- `Handoff.handoff_locked_prev_not_runnable`: while `prev.mlk` is held across the switch, `prev` is not runnable.
- `Handoff.handoff_streak_bounded`: projection of the streak bound of 64.
- `Handoff.handoff_ring_and_peer_resume` (witness): the chain `A -> B -> C -> A` is reachable on one worker without a streak reset (streak 3), and the peer worker can then resume C.

### 1.4 Idle-worker sleep protocol (`Dekker`)

Models two workers moving through repeated sleep epochs (`w+176` flag, `w+32` wake sequence, saved `wseq_s`, run-queue length, and owed `rt_acr_wake_sleeping_peer` notifications).

| Model step | Source |
| --- | --- |
| `publishIdle`, `recheckEmpty`, `recheckFoundWork`, `futexSleep`, `futexEagain`, `futexReturn` | `rt_acr_worker_entry` sleep path, `src/xa_acr_runtime.aln:961-990` |
| `enqueue` | `rt_acr_deliver_msg` push path, `src/xa_acr_runtime.aln:672-683` (same pattern in `rt_acr_wake_from_io` at `:1142-1156`) |
| `claim` | `rt_acr_claim_worker_wake`, `src/xa_acr_runtime.aln:504-512` |
| `wakeSleepingPeer` | `rt_acr_wake_sleeping_peer`, `src/xa_acr_runtime.aln:445-463` (steal gate at `:447`) |
| `dequeue` | `rt_acr_try_steal`, `src/xa_acr_runtime.aln:467-501` |

- `Dekker.reachable_inv`: claim counts, sequence obligations, and owed peer wakes hold across repeated epochs.
- `Dekker.local_work_not_asleep`: queued work never coexists with its owner blocked in `futex_wait`.
- `Dekker.remote_work_can_wake`: with stealing enabled, a sleeping peer and two or more queued entries imply an enabled `wakeSleepingPeer` step that makes the peer active.
- `Dekker.single_claim_per_sleep_epoch`: at most one claim wins per epoch.
- `Dekker.sleep_wake_sleep_reachable` (witness): a worker sleeps, is woken by an enqueue, drains its queue, and sleeps again.

### 1.5 Dirty subprocess reaping and forced-exit kill (`DirtyIO`)

Models one process-table slot (`acr_dio_proc_refs[slot]`, handle retirement under `rt_w1s_proc_lock`, `waitid(WNOWAIT)`, reaper unpublish, ref draining, and `wait4`) plus the `act.mlk`-serialized race between `rt_acr_dio_publish_child` and `rt_acr_otp_force_exit`.

| Model step | Source |
| --- | --- |
| `acquireRef`, `releaseRef`, `borrowerPublish`, `borrowerUnpublish` | `src/xa_acr_dirty_io.aln:977-981`, `:1032-1038`, `:1077-1083` |
| `retireHandle` | `rt_acr_dio_exec_proc_wait`, `src/xa_acr_dirty_io.aln:1146-1150` (under `rt_w1s_proc_lock`) |
| `publishChild` | `rt_acr_dio_publish_child`, `src/xa_acr_dirty_io.aln:1151` (routine at `:812-822`) |
| `waitidWnowait`, `reaperUnpublish`, `wait4` | `rt_acr_dio_reap_child`, `src/xa_acr_dirty_io.aln:843` |
| `KillStep.forceExit` | `rt_acr_otp_force_exit`, `src/xa_acr_links.aln:53-103` (gates at `:64`, `:72`, `:74`, `:76`) |

- `DirtyIO.reachable_inv`: published borrowers never exceed refs; the PID stays pinned until `wait4`; a reaped slot has zero refs and zero publications.
- `DirtyIO.wait4_implies_zero_published`: observing zero refs while draining implies no job advertises the PID.
- `DirtyIO.dio_no_stale_pid_kill`: any advertised kill target is the pinned, unreaped PID.
- `DirtyIO.reaped_has_no_kill_target`: after `wait4`, no job advertises the old PID.
- `DirtyIO.retired_blocks_new_refs`: after retirement, no step increases the ref count.
- `DirtyIO.force_exit_requests_kill`: a mark with an attached TC, attached job, and published child implies `SIGKILL` was requested under either lock order.

## 2. Raft Consensus Safety (`RaftSafety.lean`, 46 theorems)

Models the finite-cluster Raft transition system implemented in [`lib/acr_raft.aln`](../../../lib/acr_raft.aln) across all 8 transitions (`startElection`, `vote`, `becomeLeader`, `appendEntry`, `replicate`, `commit`, `compact`, `installSnapshot`) with a single inductive invariant `Inv` proved over `Reachable`:

- `election_safety`: at most one leader is elected in any term (backed by constructive pigeonhole `quorum_intersection`).
- `log_matching`: equal index and term imply equal entries and identical log prefixes.
- `leader_completeness`: every Figure 8 committed entry is present at the same index in every current and future leader's log.
- `committed_durable`: committed entries remain replicated on a strict majority forever.
- `state_machine_safety`: no two distinct entries ever commit at the same log index.
- `snapshot_monotonic` & `snapshot_committed`: snapshot indices never decrease and cover only committed log prefixes.
- `commit_reachable` (1-node witness) & `three_node_full_protocol_reachable` (3-node witness exercising all 8 `Step` constructors including `vote`, `replicate`, `compact`, and `installSnapshot`).

## 3. CRDT & SWIM Strong Eventual Consistency (`CrdtSec.lean`, 90 theorems)

Models all 5 state-based CRDTs in [`lib/acr_crdt.aln`](../../../lib/acr_crdt.aln) plus SWIM membership rumor merging in [`lib/acr_swim.aln`](../../../lib/acr_swim.aln):

- Generic `JoinSemilattice` SEC theorems: `merge_left_comm`, `merge_absorb_left`/`right`, `merge_four_exchange`, `sec_swap_updates`, `sec_dup_update`, `sec_reverse_updates`.
- `GCounter` & `PNCounter`: `JoinSemilattice` + `value_mono_left`/`right`, `value_inc_mono`.
- `LWWRegister`: lexicographic `(ts, replica, val)` total order, `JoinSemilattice`, `tie_breaker_replica`.
- `ORSet`, `ORSetC`, and `ORSetU`: `JoinSemilattice`, `add_wins_over_concurrent_remove`, clock-invariant preservation (`add_contains`, `merge_then_add_contains`), and wire-closed unique-dot-ownership preservation (`ORSetU.merge_wire_inv`, `colliding_dot_merge_preserves_wire_inv`).
- `MVReg`: finite vector-clock partial order (`vcLeq`/`vcLt`), constructive `finite_max_above`, `JoinSemilattice` for maximal-antichain `MVReg.merge`, `causal_overwrite`, and `concurrent_siblings_preserved`.
- `OrdSum` & `CrdtValModel`: full 5-variant iterated `OrdSum` `JoinSemilattice` closing mixed-variant `crdt-merge`.
- `SwimMemberState`: `(incarnation, statusRank)` `JoinSemilattice` with `alive < suspect < dead` (`same_inc_precedence`) and incarnation-bump refutation dominance (`refute_overrides`).

## Model assumptions

- **Sequential consistency.** In `AcrProtocols.lean`, every step is atomic and steps interleave in one total order. Weak-memory behavior is not modeled.
- **Abstract fd tokens.** `Handle.Fd` pairs a reusable Linux fd number with a ghost ownership token.
- **Unbounded naturals.** Generations, counts, clocks, and sequences are `Nat` (48-bit generation wrap is modeled by `Handle.nextGen`; 61-bit fixnum caps in `lib/acr_crdt.aln` and `lib/acr_swim.aln` fail closed or saturate at `2^60 - 1` instead of wrapping).
- **Over-approximated getter check.** `Handle.casBump` accepts any expected generation; `rt_acr_tcp_fd_put`'s own generation re-check is omitted because held references pin the generation.
- **Scheduler lock check abstracted.** `IO.parkCommit` atomically models the `yk == 5` re-check of `io_done` under `act.mlk` and `w.lock`.
- **Two-worker Dekker & coalesced peer wakes.** `Dekker` models two workers with a single Boolean for owed peer wakes (`acr_nworkers <= 1` is not covered).
- **Abstract Raft transport & KV state machine.** `RaftSafety.lean` models RPC delay/duplication/reordering via leader histories and abstracts commands as an arbitrary type `C`.
- **Progress, not fairness.** Liveness results show that an enabled step exists, not that a fair scheduler eventually takes it.

## Reproduce

From the repository root:

```sh
make NO_RENDER=1 verify-acr
```

This checks every `bench/verify/acr/*.lean` file with `lean -DwarningAsError=true`, rejects forbidden escape hatches (`sorry`, `sorryAx`, `axiom`, `admit`, `native_decide`, `opaque`, `unsafe`, `extern`, `implemented_by`), and audits `#print axioms` for every public theorem against the standard Lean kernel axioms only (`propext`, `Classical.choice`, `Quot.sound`). `make verify` runs `verify-acr` automatically.
