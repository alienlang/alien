# ACR Protocol Proofs

[`AcrProtocols.lean`](AcrProtocols.lean) is a dependency-free Lean 4 formalization of six concurrency protocols in the Alien Concurrent Runtime (ACR). It imports only `Std.Tactic` and needs neither Lake nor Mathlib.

Each protocol is an abstract transition system (`Step`) with an inductive invariant (`Inv`) that is proven to hold for every reachable state (`reachable_inv`). The models are hand-written abstractions of the runtime source listed below, not mechanically extracted from it. The section [Model assumptions](#model-assumptions) lists every simplification.

## Results (33 public theorems)

The 33 public theorems fall into three groups:

- 6 inductive invariants, one `reachable_inv` per protocol. Each is a real induction over every transition.
- 7 non-vacuity witnesses. Each builds a concrete reachable trace showing that the interesting race is actually possible in the model (`IOPin.unpinned_wake_can_target_recycled` is the negative control for the unpinned wake).
- 20 safety or progress corollaries of those invariants. A few of them only project one field of an invariant (`handle_no_refcount_overflow`, `handoff_streak_bounded`, `single_claim_per_sleep_epoch`). They are listed for readability and add no extra proof strength.

The proof suite covers 530 public theorems across 10 files (`AcrProtocols.lean`: 33, `SlabDetachment.lean`: 36, `RaftSafety.lean`: 44, `CrdtSec.lean`: 50, `SessionSafety.lean`: 55, `DirectHandoff.lean`: 63, `QuicH2Safety.lean`: 51, `UringPbufSafety.lean`: 59, `PreemptSafe.lean`: 80, `GcSemiSpaceSafety.lean`: 59). All 530 public theorems across all 10 files are axiom-audited with `#print axioms` by `./bench/verify/run_verify.aln --verify-acr-file`.

### 1. Generational socket handle table (`Handle`)

Models slot word `+0` (48-bit generation), the packed `+8` word (fd number, `CLOSING` bit, 32-bit reference count), and ghost bookkeeping that records who holds each reference. Getters are modeled as the real two-step `rt_acr_tcp_fd_get`: a CAS bump of `+8` that compares only the packed word, followed by a `+0` re-check that either validates or rolls back with `rt_acr_tcp_fd_put` on the newer generation `g2`. Any number of getters may sit between their CAS and their re-check at once.

| Model step | Source |
| --- | --- |
| `publish` | `rt_acr_tcp_fd_publish` (body `rt_acr_tcp_fd_publish_kind`), `src/xa_acr_reactor_net.aln:459-512` (generation wrap at `:497-498`) |
| `casBump`, `validate`, `reject`, `rollbackPut` | `rt_acr_tcp_fd_get`, `src/xa_acr_reactor_net.aln:551-579` (cap at `:564`, CAS at `:569`, rollback at `:577`) |
| `take` | `rt_acr_tcp_fd_take`, `src/xa_acr_reactor_net.aln:583-602` |
| `borrowerPut`, `closerPut`, `drop` | `rt_acr_tcp_fd_put`, `src/xa_acr_reactor_net.aln:606-650` |

- `Handle.reachable_inv`: the count equals active borrows plus in-flight bumps plus pending rollbacks plus the closer. It stays at or below `2^32 - 1`, and at or below `2^32 - 2` while the slot is open. A live count implies a live fd, every active borrow names the current generation, and the close history has no duplicates.
- `Handle.handle_no_refcount_overflow`: projection of the count bounds.
- `Handle.handle_borrow_is_current`: every validated borrow names the slot's current generation and a live fd, so a stale handle never obtains a usable borrow. This holds even after a transient bump on a foreign generation.
- `Handle.handle_close_only_unreferenced`: the step that closes the fd leaves zero references. After it, no borrower, in-flight getter, pending rollback, or closer remains.
- `Handle.handle_foreign_generation_bump_reachable` (witness): the ABA window is reachable. The sequence is close, republish with the same fd number, then a getter that checked the old generation wins its CAS on the new one.

### 2. `ST_WAITING_IO` wake tokens and the caller loop (`IO`)

Models one actor across any number of re-armed I/O operations, for both reactor and dirty-I/O waits. The parts modeled are:

- the caller loop `while completion == 0: park_wait_io` (the reactor variant always parks once first);
- the one-shot `xchg` consumption of `act+216` inside `rt_acr_park_wait_io`;
- publication of the completion word before the wake;
- wakes still in flight from earlier operations (`wakePending`);
- forced-exit cancellation of a reactor wait.

| Model step | Source |
| --- | --- |
| `park`, `returnFrame` (reactor) | `rt_acr_reactor_wait_impl`, `src/xa_acr_reactor_core.aln:1320-1330` |
| `park`, `returnFrame` (dirty I/O) | dirty job submit loop, `src/xa_acr_dirty_io_pool.aln:2284-2285` |
| `consume`, `parkCommit`, `dispatch` | `rt_acr_park_wait_io`, `src/xa_acr_runtime.aln:3358-3374` |
| `completed`, `deliver` | waiter `+56` / job `+120` publication, then `rt_acr_wake_from_io`, `src/xa_acr_runtime.aln:3377` |
| `cancelReactor` | `rt_acr_reactor_cancel_actor`, `src/xa_acr_reactor_core.aln:784-787` |
| `markDirty` | `act+192 = 2` in `rt_acr_otp_force_exit`, `src/xa_acr_links.aln:124-126` |

- `IO.reachable_inv`: a completer owns the waiter frame exactly while the completion is unpublished, and an owned frame is live. A parked actor is inside `park_wait_io` with no token. If the actor is inside `park_wait_io`, its completion is published, and no token is present, then a wake is still in flight.
- `IO.completed_cannot_repark`: once the actor has left `park_wait_io` with its completion published, no step can park it. This rules out the reviewed `init, completed, consume, park` trace.
- `IO.io_parked_published_owes_wake`: a parked actor whose completion is published always has a wake in flight.
- `IO.io_delivered_not_parked`: if the completion is published, the completer has released the frame, and every wake has been delivered, the actor is not in `ST_WAITING_IO`.
- `IO.io_no_lost_wakeup`: in the published-but-parked case, a single `deliver` step makes the actor ready. This is conditional progress. It is not a fairness proof.
- `IO.io_no_premature_stack_reuse`: while a completer owns the frame, the frame is live and the completion is unpublished.
- `IO.published_can_still_be_parked` (witness): the gap between publication and wake is reachable. A stronger claim such as "`waitingIO` implies not published" is therefore false of the real protocol, and is replaced by the owed-wake theorems above.

### 2a. Descriptor pin across a reactor wake (`IOPin`)

Refines `IO` with the lifetime of the `AcrActor` descriptor. A completer publishes waiter `+56 = 1` and only then takes `act+64` and sets the `act+216` token (`deliverWake`). An actor that already holds a stale token (left by an earlier completion that it observed before its wake landed) can consume it in its mandatory first park, see `+56`, return, run to its end and be reaped (`exit`) before that wake runs. The reap drops the owner reference, so the descriptor is recycled unless the completer pinned `act+208` before publishing. `pinned` selects the completer: `rt_acr_reactor_wake_list` and, since Wave 4H (`695db7c0`), `rt_acr_wake_batch_on_worker` pin; the #236 `rt_acr_wake_batch_on_worker` (worker-integrated epoll shards, `52bd9407`) did not. Its local fast path `rt_acr_wake_local_io` publishes `+56` only for an actor parked in `ST_WAITING_IO` on the polling worker and under that worker's lock, so the actor cannot run (or exit) before the wake completes; that path needs no pin and is not modeled.

- `IOPin.reachable_inv`: with pinning, completer pins equal the wakes still in flight, a descriptor is live until its owner exits, and an exited owner's descriptor is live exactly while a pin remains.
- `IOPin.pinned_wake_targets_live_descriptor`: with pinning, every wake still in flight targets a live descriptor.
- `IOPin.pinned_exit_before_wake_reachable` (witness): with pinning, the owner can exit while a wake is still owed, and the pin keeps the descriptor alive.
- `IOPin.unpinned_wake_can_target_recycled` (negative control): without the pin, the stale-token trace (`begin`, `completed`, `consume`, `exit`) reaches a state where a wake is owed to a recycled descriptor.

### 3. Direct recv handoff and `finish_task_switch` locking (`Handoff`)

Models two workers and unboundedly many actors. Roles rotate along any handoff chain (for example A to B to C to A). The modeled steps are:

- `rt_acr_try_recv_handoff`, which keeps `prev.mlk` locked and starts `next`;
- `rt_acr_ctx_switch`;
- `rt_acr_finish_handoff`, which unlocks `prev.mlk`, after which a sender may make `prev` runnable;
- a receiver wake;
- a scheduler on either worker resuming any runnable, unlocked actor;
- the `w+120` streak counter and its reset.

| Model step | Source |
| --- | --- |
| `startHandoff` | `rt_acr_try_recv_handoff`, `src/xa_acr_runtime.aln:2606-2657` (cap at `:2617`, increment at `:2647`) |
| `switchDone` | `rt_acr_ctx_switch` call, `src/xa_acr_runtime.aln:2648` |
| `finish` | `rt_acr_finish_handoff`, `src/xa_acr_runtime.aln:2591-2599`; called or inlined at `:2649-2656` (`tryRecvHandoff`), `:3211-3216` (`schedulerReturn`), `:3371` (`parkIOReturn`), `:3849` (`actorEntry`), `:3971` (`yieldReturn`, in `rt_acr_poll_slow`), `:4391` (`recvMboxReturn`), and `src/xa_acr_reactor.aln:4746` (`nodeBackoffReturn`); the direct handoff in `rt_acr_recv` inlines it at `:5095-5102` |
| `otherWorkerResume`, `enterScheduler`, `resetStreak` | `rt_acr_worker_entry`, `src/xa_acr_runtime.aln:2871` (streak reset at `:2946-2947`) |

- `Handoff.reachable_inv`: no actor is claimed by two workers at once. A claimed actor is not runnable, `prev` differs from `next`, and every streak is at most 64.
- `Handoff.handoff_no_concurrent_stack_exec`: no two workers execute the same actor's stack at once, even though the peer worker can resume any runnable actor.
- `Handoff.handoff_locked_prev_not_runnable`: while `prev.mlk` is held across the switch, `prev` is not runnable, so no worker can resume it before `finish`.
- `Handoff.handoff_streak_bounded`: projection of the streak bound of 64.
- `Handoff.handoff_ring_and_peer_resume` (witness): the chain A to B to C to A is reachable on one worker without a streak reset (streak 3), and the peer worker can then resume C.

### 4. Idle-worker sleep protocol (`Dekker`)

Models two workers, each with its own state:

- `w+176` (sleep mode: `none`, `futex` for `futex_wait` on `w+32`, or `epoll` for an integrated `epoll_pwait` that a claim interrupts with a level-triggered eventfd write);
- `w+32` (wake sequence) and the saved `wseq_s`;
- run-queue length;
- an owed `rt_acr_wake_sleeping_peer` call.

The workers move through repeated epochs: publish idle intent, recheck, then `futex_wait`, `EAGAIN`, or return. Any thread may enqueue (and claim the owner's own wake). Active workers dequeue, or steal when `acr_steal_enabled` is set. `rt_acr_wake_sleeping_peer` skips its own worker and returns early when stealing is disabled.

| Model step | Source |
| --- | --- |
| `publishIdle`, `recheckEmpty`, `recheckFoundWork`, `futexSleep`, `futexEagain`, `futexReturn` | `rt_acr_worker_entry` sleep path, `src/xa_acr_runtime.aln:3027-3146` |
| `enqueue` (claim of the own worker, `head != tail` peer notification) | `rt_acr_deliver_msg` push path, `src/xa_acr_runtime.aln:2570-2585` (same pattern in `rt_acr_wake_from_io` at `:3398-3418`) |
| `claim` | `rt_acr_claim_worker_wake_ex` and its wrapper `rt_acr_claim_worker_wake`, `src/xa_acr_runtime.aln:2005-2028` |
| `wakeSleepingPeer` | `rt_acr_wake_sleeping_peer`, `src/xa_acr_runtime.aln:1786-1798` (steal gate at `:1788`), claiming through `rt_acr_signal_sleeping_peer` at `:1822-1841` |
| `dequeue` (steal case) | `rt_acr_try_steal`, `src/xa_acr_runtime.aln:1881-2001` |

- `Dekker.reachable_inv`: the claim count and sequence obligations hold on both workers across any number of empty and non-empty cycles. A worker in `checked` or `sleeping` whose sequence is unchanged has an empty queue. With stealing enabled, such a worker also has an owed peer wake whenever its peer holds two or more entries.
- `Dekker.local_work_not_asleep`: queued work never coexists with its owner blocked in `futex_wait`.
- `Dekker.remote_work_can_wake`: with stealing enabled, a sleeping peer and two or more queued entries imply an enabled `wakeSleepingPeer` step that makes the peer active.
- `Dekker.single_claim_per_sleep_epoch`: projection; at most one claim wins per epoch.
- `Dekker.sleep_wake_sleep_reachable` (witness): a worker sleeps, is woken by an enqueue, drains its queue, and sleeps again.
- `Dekker.epoll_sleep_wake_reachable` (witness): the same cycle in epoll mode, woken through the eventfd.

The model does not cover the futex-to-epoll mode switch when a reactor waiter lands on a futex-sleeping worker's shard (the registrant claims that worker), nor the deadline publication (`sh+40` against `sh+72`) that decides whether a registrant writes the eventfd.

### 5. Dirty subprocess reaping and forced-exit kill (`DirtyIO`)

Models the following for one process-table slot:

- multi-borrower `acr_dio_proc_refs[slot]`;
- handle retirement under `rt_w1s_proc_lock`, as a separate step from the later `rt_acr_dio_publish_child`;
- `waitid(WNOWAIT)`, reaper unpublish, ref draining, and `wait4`.

Separately, it models the `act.mlk`-serialized race between `rt_acr_dio_publish_child` and `rt_acr_otp_force_exit`, including the `target+88 != 0`, `tc != 0`, and job gates.

| Model step | Source |
| --- | --- |
| `acquireRef`, `releaseRef`, `borrowerPublish`, `borrowerUnpublish` | `src/xa_acr_dirty_io_pool.aln:1151-1155`, `:1209-1215`, `:1254-1260` |
| `retireHandle` | `rt_acr_dio_exec_proc_wait`, `src/xa_acr_dirty_io_pool.aln:1340-1343` (under `rt_w1s_proc_lock`, `:1330-1344`) |
| `publishChild` | `rt_acr_dio_publish_child`, `src/xa_acr_dirty_io_pool.aln:1345` (routine at `:955-965`) |
| `waitidWnowait`, `reaperUnpublish`, `wait4` | `rt_acr_dio_reap_child`, `src/xa_acr_dirty_io_pool.aln:988-1025` (called at `:1361`) |
| `KillStep.forceExit` | `rt_acr_otp_force_exit`, `src/xa_acr_links.aln:112-169` (gates at `:124`, `:133`, `:135`, `:137`) |

- `DirtyIO.reachable_inv`: published borrowers never exceed refs. The PID stays pinned until `wait4`, and a reaped slot has no refs and no publications.
- `DirtyIO.wait4_implies_zero_published`: observing zero refs while draining implies that no job advertises the PID.
- `DirtyIO.dio_no_stale_pid_kill`: any advertised kill target is the pinned, unreaped PID.
- `DirtyIO.reaped_has_no_kill_target`: after `wait4`, no job advertises the old PID.
- `DirtyIO.retired_blocks_new_refs`: after retirement, no step increases the ref count.
- `DirtyIO.force_exit_requests_kill`: a mark implies that the actor was live (`target+88 != 0`). A mark together with an attached TC, an attached job, and a published child implies that `SIGKILL` was requested, under either lock order.

## Slab TC detachment, park/wake and linear send (`SlabDetachment.lean`)

[`SlabDetachment.lean`](SlabDetachment.lean) adds three core-only models (no imports) for the Wave 3E/3F runtime. Each has an inductive invariant (`reachable_inv`) and a non-vacuity trace.

- `TC` models `act+16` states, `act+32` (`Some tc` or `None` after a yield-kind-6 detach), the TC pool, chunk allocation, and the per-worker reserve TC (`sched TC+124104`) for any number of actors, TCs and workers. `tc_single_owner`, `tc_pool_disjoint` and `tc_conservation`: every chunk TC is pooled or owned by exactly one actor. `detach_returns_tc` and `pool_gain_from_owner`: a TC enters the pool exactly when its owner's `act+32` goes `Some -> None`. `attach_source`, `reserve_only_for_teardown` and `reserve_returned_on_reap`: re-attachment claims a pooled or fresh TC, or the reserve, which only a killed actor running on its own worker holds and which the reap never pools. Witness: `detach_oom_teardown_reachable`. Source: `rt_acr_tc_get`/`rt_acr_tc_put` (`src/xa_acr_runtime.aln:868-955`), re-attach (`:3169-3186`), detach (`:3237-3307`), reap (`:2810-2813`).
- `Wake` models a receiver that publishes `ST_WAITING`, fences and rechecks mailbox and kill flag, producers (`rt_acr_deliver_msg`, `rt_acr_otp_force_exit`) that publish and then load the state, and a single-use wake token. `no_lost_wakeup` and `missed_check_observes_waiting`: a committed park with pending work always has a producer whose load observes `ST_WAITING` and wakes it. `single_use_token` and `wakes_bounded`: at most one wake per park epoch. `no_fence_loses_wakeup` is a negative control showing the lost wakeup when the recheck may read pre-store values.
- `Linear` models affine `!T` buffers across isolated heaps (`OwnedBy -> InTransit -> OwnedBy | Reclaimed`). `single_owner`, `dead_owns_nothing`, `dead_pid_send_reclaims`, `crash_reclaims` (the `rt_acr_reap_actor` mailbox drain) and `reclaimed_final`. Witness: `linear_transfer_reachable`.

The same assumptions apply as below. In addition, `Wake` lets a producer's publish and state load interleave freely, which over-approximates the `mbox_lock`-serialized source, and the `acr_tc_attached` counter and snapshot contents are not modeled.

## Wave 6 direct handoff, immediate slot, destination cache and multishot `io_uring` (`DirectHandoff.lean`)

[`DirectHandoff.lean`](DirectHandoff.lean) adds a sixth core-only proof file (zero imports, 63 public theorems audited with `#print axioms`) covering four Wave 6 ACR mechanisms:

1. **`DekkerRunnext` (lock-free `w+80` runnext publish vs idle-worker sleep, `src/xa_acr_runtime.aln:1843-1864, 2341-2381, 3065-3157`)**: models Sender S publishing `W0.runnext := some A` with `xchg` (full StoreLoad fence) before reading `nappers` then `sleepers` (fast path) or `sleepers` then `nappers` (slow locked path), interleaved with idle worker W1 splitting sleep entry into two atomic RMWs (`w1IncSleepers` leaving an intermediate state counted in both `nappers` and `sleepers`, then `w1DecNappers`) before `rt_acr_peer_runnext_locked`, plus background nappers both joining and departing (`extraNapperLeaveToRun` / `extraNapperLeaveToSleep`, draining `extraNappers` down to `0` with the last napper probing `peer_runnext` and signaling). `dekker_no_stranded_actor` and `dekker_zero_nappers_must_signal` prove `A` can never sit stranded in `W0.runnext` while W1 sleeps unnotified with no remaining napper. `dekker_both_outcomes_reachable` witnesses the split two-RMW intermediate state, the sleep-then-signal path, and `extraNappers` draining `1 -> 0` to signal. `broken_no_fence_counterexample` constructs the pre-fix Wave 6 H1 deadlock trace when `nappers`/`sleepers` are read before `runnext` is visible.
2. **`DirectSlot` (direct immediate delivery slot `TC+122960`, `src/xa_acr_runtime.aln:2325-2381, 2472-2521, 5047-5110`)**: models `{ directSlot, queue, cap, tcAttached, parkedUntimed }` with the lazy `tot + 1 >= cap` check (`runtimeHasRoom_iff_exact`). `direct_slot_fifo_equivalence` and `direct_slot_trace_fifo` prove `toList s = directSlot.toList ++ queue` commutes with every enqueue and dequeue step across arbitrary traces. `direct_slot_gc_safe` proves every value in `directSlot` is an immediate word (never a heap pointer). `direct_slot_exact_mbox_bound` proves `(toList s).length <= cap` across all transitions.
3. **`KillAndDestCache` (kill-under-`mlk` liveness & per-actor destination cache, `src/xa_acr_runtime.aln:2761-2776, 3255-3262, 4680-4711, 5054-5102`, `src/xa_acr_links.aln:112-169`)**: `kill_under_mlk_no_lost_kill` proves that once `rt_acr_otp_force_exit` completes under `mlk`, the actor can never remain parked with `killFlag = 2` (with non-vacuity witness `kill_both_interleavings_reachable`). `dest_cache_refcount_conservation` and `dest_cache_pinned_pos` prove across actor cache hits, worker cache hits, misses/swaps, self-sends, TC detach, and actor reap/transfer that each target actor's refcount equals the exact sum of active pins (zero leaks, zero double-releases / UAF).
4. **`ReactorUring` (multishot `io_uring` 44-bit per-ring generation tokens, owner check, closing bit `131072`, and live `io_uring -> epoll` migration, `rt_acr_uring_watch_locked`, `rt_acr_uring_migrate_locked` and `rt_acr_uring_harvest_locked` in `src/xa_acr_reactor_uring.aln`, `rt_acr_reactor_del_fd` in `src/xa_acr_reactor_core.aln`, `rt_acr_tcp_read` in `src/xa_acr_reactor_net.aln`)**: `mkToken_bounded_inj` and `reachable_tokens_bounded` state explicit 64-bit bounds (`gen < 2^44`, `fd < 2^17 - 1`, covering all `fd < 65536 < 2^18`), proving `mkToken gen fd < 2^64` (and `< 2^63`), injectivity on bounded pairs, and that every reachable token stays below `2^64`. `delFd` preserves the slot's generation while clearing `owner` and `watchToken`; generation advances only per-ring (`ringGen`) in `rt_acr_uring_watch_locked`, and CQE dispatch validates both `slot.owner == some ring` and `slot.watchToken == some tok` (`stale_cqe_rejected_on_rehome_or_reuse`, `delFd_then_rehome_or_reuse_rejects_stale_cqe`). `close_then_zero_read_is_closed` connects `ReactorStep.markClosing` (setting bit `131072` in `slotWord`) directly to `classifyRead`, proving 0-byte read maps to `Closed (nil)` while an open watch maps peer FIN to `EOF ("")`. `migration_no_dropped_waiters`, `migration_clears_uring_waiters`, `migration_heap_synced`, `migration_deadline_preservation`, and `migrateToEpoll_sound` prove by induction over the per-waiter `migrateWaiters` loop (wired into `ReactorStep.migrateToEpoll`, matching `rt_acr_uring_migrate_locked`) that every original waiter either stays parked in epoll with its exact original deadline in both the waiter list and timer heap or is woken with its non-zero error code in `wokenWithErr`, with zero remaining `uring` waiters.

## Wave 8D QUIC AVL SentTree, RFC 9002 loss recovery, and HTTP/2 RFC 9113 / HPACK safety (`QuicH2Safety.lean`)

[`QuicH2Safety.lean`](QuicH2Safety.lean) adds a seventh core-only proof file (Init-only, zero imports, 51 public theorems audited with `#print axioms`) covering QUIC transport recovery (`lib/acr_quic.aln`) and HTTP/2 flow control, server stream lifecycle, and HPACK dynamic table eviction (`lib/acr_h2.aln`):

| Module | Theorems | Verified Safety Statements |
| --- | ---: | --- |
| `QuicSentTree` (`lib/acr_quic.aln`) | 35 | Faithful AVL `SentTree` caching `(height, size, tmax)` (`SnNode`, `sn-tmax`), with `rotL`, `rotR`, `rebalance`, `insert`, `deleteMin`, `delete`, `snAll`, `snRangeDesc`, `ackedPackets` (both `rangesDescending` fast path and `ackedScan` fallback), and `lostPackets`. Proves BST ordering, AVL balance, exact `height`/`size`/`tmax` (`metaValid_exact`, `tmax_spec`), exact lookup semantics (`lookup_insert`, `lookup_delete`), exactness and duplicate-freeness of `snAll`/`snRangeDesc`/`ackedPackets`/`lostPackets` (`ackPackets_lookup_iff`, `detectLost_lookup_iff`), logarithmic height bound (`avl_fib_size_bound`, `avl_log_height_bound`: `2 ^ (t.height / 2) <= t.size + 1`), 3-space congestion control with a separate `bytesInFlight` counter updated via `max 0 (b - sz)` across `sendPacket`, `ackSpace`, `declareLoss`, `triggerPto`/`probeSpace`, and `discardSpace` (`cong_reachable_inv`, `cwnd_ge_min_cwnd`, `bif_exact_conservation`), real send-gate bound `bytesInFlight' <= cwnd + 100` for non-probe sends (`send_nonprobe_cwnd_bound`: `probes = 0`, gate `bif + 1200 <= cwnd`, `sz <= 1300`), error-10 rejection of ACKs above `nextPn` (`ack_unsent_pn_rejected`), and non-vacuity witness (`cong_reachable_witness`). |
| `H2Safety.FlowControl` (`lib/acr_h2.aln`) | 5 | Models `H2WState` (`writer-peer-settings`, `writer-window-update`, `drain-pending-pass`, `writer-drop-stream`/`closeStream`): connection and per-stream windows bounded by `MAX_WINDOW = 2^31 - 1` (`fc_reachable_inv`), `DATA` send preserves non-negative windows and exact `totalSent + window = totalWinGranted` conservation (`sendData_nonneg_and_conserves`), step-level check-then-GOAWAY proof for `SETTINGS_INITIAL_WINDOW_SIZE` (`settings_initial_window_step_sound`: either fails closed with `GOAWAY(FLOW_CONTROL_ERROR)` and drops streams on overflow, or preserves `<= MAX_WINDOW` and exact per-stream differences), connection `WINDOW_UPDATE` overflow fails closed (`connWindowUpdate_overflow_fails_closed`), and non-vacuity witness (`fc_reachable_witness`). |
| `H2Safety.SrvStream` (`lib/acr_h2.aln`) | 4 | Faithful model of `H2SrvState`'s `streams` map, 2-bit `active` mask (bit 1 = writer, bit 2 = handler), `lastSid`, and `srv-idle-p` across `HEADERS` (new/invalid/trailers), `DATA`, `RST_STREAM`, `WINDOW_UPDATE`, `PUSH_PROMISE` (rejected), `PRIORITY` (ignored), `writerEv`, and `handlerDone`: proves monotonic odd client stream IDs (`NoDup openedHistory`, zero even push IDs) and active-bit bounds (`srv_stream_reachable_inv`), dropped streams never reopen (`dropped_stream_never_reopens`), even/future IDs are rejected as idle (`srv_idle_rejects_even_and_future`), and non-vacuity witness (`srv_stream_reachable_witness`). |
| `H2Safety.HpackTable` (`lib/acr_h2.aln`) | 7 | RFC 7541 dynamic table over raw octet lists (`List UInt8`, exact octet length `name.length + val.length + 32`) with `protoMax` ceiling (`hpackctx-proto-max-size`): FIFO tail eviction (`evictToFit_spec`), `insert` preserves invariant and clears on oversized entries (`insert_preserves_inv`, `insert_evicts_fifo_tail`), peer-driven `decodeSizeUpdate` rejects `newMax > protoMax` and preserves `tableBytes <= maxSize <= protoMax` otherwise (`decodeSizeUpdate_sound`), `setProtoMax` shrinks safely (`setProtoMax_preserves_inv`), reachable boundedness under hostile peer input (`hpack_reachable_inv`), and non-vacuity witness (`hpack_reachable_witness`). |

Four of these theorems are corollaries of a single step rather than invariants: `send_nonprobe_cwnd_bound` follows from the send gate alone and assumes no reachability, while `ack_unsent_pn_rejected`, `settings_initial_window_step_sound` and `connWindowUpdate_overflow_fails_closed` show that the matching fail-closed step exists and stays reachable, so they are only as strong as the step relation's fidelity to the source. The QUIC model leaves out three source behaviors: ACK-only (non-ack-eliciting) packets, which `send-packet` numbers without the congestion gate and without touching the `SentTree` or `bytesInFlight`; the `keys-ok` guard in `probe-space` (a space with packets in flight always has its keys, because `discard-space` drops both together); and a negative time-threshold cutoff (`detect-loss` passes `now - loss-delay`, while the model's cutoff is a `Nat`). Each of these preserves the proved invariants by inspection (an ACK-only send only advances `nextPn`, and a skipped probe or a smaller loss set removes fewer packets), but no Lean statement covers them.

## Wave 8E completion-based `io_uring` provided-buffer-ring, spill, splice, SEND and disposal safety (`UringPbufSafety.lean`)

[`UringPbufSafety.lean`](UringPbufSafety.lean) adds an eighth core-only proof file (Init-only, zero imports, 59 public theorems audited with `#print axioms`) covering completion-based `io_uring` socket I/O (`src/xa_acr_uring_pbuf.aln`, `src/xa_acr_reactor.aln`):

| Module | Theorems | Verified Safety Statements |
| --- | ---: | --- |
| `UringPbufSafety` (shared) | 2 | Point-update lemmas (`upd_same`, `upd_other`). |
| `PbufRing` (`src/xa_acr_uring_pbuf.aln`) | 16 | Models `N` buffer IDs partitioned across `{kernelOwned, fdStash, draining}` with 16-bit wrapping `tail` (`(N + returned) % 65536`), multishot RECV CQE acquisition (`IORING_CQE_F_BUFFER`), partial reads retaining buffers until `off == len`, `rt_acr_upb_recycle_locked`, `forget`, `retireRing`, and `disposeRing`. Proves pairwise disjointness, completeness, exact conservation of all `N` buffer IDs (`conservation_all_N`), ring capacity bound (`ring_capacity_bound`), non-overwrite safety for power-of-two `N` (`0 < N <= 65536`, `ring_no_overwrite_on_return`: returning a `draining` buffer never overwrites any unconsumed kernel-owned ring slot), multi-step no-double-return (`return_blocks_immediate_double_return`), clean teardown (`clean_teardown_zero_unreturned`), bulk pool reclamation including `oomLost` / unowned-fd unrecycled stashes (`dispose_reclaims_all_N_including_oom`), and a non-vacuity witness (`retire_with_oom_unrecycled_reachable`). |
| `RetireSpill` (`src/xa_acr_uring_pbuf.aln`) | 13 | Models the logical TCP byte stream `delivered ++ spill ++ stash ++ kernelBuf` with handle `slot +32` (`empty | bytes | oomLost`) and pending EOF/error across `recvCqe`, `tcpRead`, `-1000` epoll fallback recheck, and `rt_acr_upb_retire_locked` + `rt_acr_upb_spill_all_locked`. Proves exact FIFO byte-stream preservation without OOM (`fifo_stream_preserved_no_oom`), step-level spill-before-stash read precedence (`tcp_read_drains_spill_before_stash`: any read step when both `spill` and `stash` are non-empty drains `spill` first and leaves `stash` untouched), zero silent mid-stream byte loss on OOM (`oom_blocks_silent_skip_to_stash`, `oom_next_read_returns_error`, `oom_sticky_across_steps`), and a constructive counterexample showing round-0 unspilled retirement silently truncates streams (`broken_unspilled_retire_truncates`). |
| `SpliceHandoff` (`src/xa_acr_uring_pbuf.aln`) | 12 | Models `rt_acr_upb_splice_pre`, `rt_acr_upb_detach_read`, and `rt_acr_tcp_splice_impl` across a full multi-step lifecycle including `rearmRecv` and `exitSplice`: positive-byte fast-path buffered relay without disarming when `0 < count <= spill.length + stash.length` (`buffered_count_relays_without_disarm`), detaching cancel + late-CQE drain before `splice(2)` (`splice_precondition_disarmed_and_empty`, `splice_active_preserves_disarmed_and_empty`, `cancel_then_late_cqe_blocks_enter_splice`), exact byte-stream linearizability (`byte_stream_linearizable`), full splice/re-arm cycle witness (`splice_rearm_cycle_reachable`), and a constructive counterexample showing unsynchronized round-0 `splice(2)` reorders streams (`broken_round0_splice_reorders_stream`). |
| `SendAndDispose` (`src/xa_acr_uring_pbuf.aln`, `src/xa_acr_reactor_net.aln`, `src/xa_acr_reactor_uring.aln`) | 16 | Models single-owner sequential `tcp-write` with genuine `slot +40` in-flight SEND counter transitions across both partial (`completeSendPartial`) and full (`completeSendFull`) `IORING_OP_SEND` completions (`fifo_write_stream_preserved`, `inflight_pos_across_send_loop`, `send_partial_loop_reachable`) plus a step-level design-invariant counterexample showing why the `slot +40 == 0` guard is required (`design_counterexample_ungated_sendto_reorders`), readiness waiter cancellation preserving pinned-fd stash (`cancel_where_pinned_preserves_stash`), state-machine ring disposal where `unregRc` (`0` vs `-EEXIST`) updates `unregDone` and both paths enforce `munmap` strictly after `close(ring_fd)` (`dispose_munmap_requires_closed_fd`, `dispose_both_unreg_outcomes_reachable`), and the exact `rt_acr_uring_inline_poll` pass-0 guards with both `allSubmitted` and `sqFull` outcomes (`inline_poll_bridge_nudge_clears_may_wait`, `inline_poll_rearms_submitted_when_sq_has_room`, `inline_poll_sq_full_leaves_rearms_pending`, `inline_poll_non_owner_skips_submit`). |

### Wave 8E model scope & abstractions

The `UringPbufSafety.lean` models make the following explicit abstractions and assumptions:

- **Single-owning-actor fd writes (`SendAndDispose` SEND):** models the ACR owned-handle invariant where a single owning actor calls `tcp-write` on `fd` sequentially (at most one active write call in `rt_acr_upb_send_loop` at a time). Concurrent multi-actor writers racing `load-acq +40` with `sendto` or interleaving partial SEND chunks on the same socket are outside the model. `design_counterexample_ungated_sendto_reorders` is a design-invariant counterexample showing why the `slot +40 == 0` guard is required (not a claim about a historical round-0 bug, as round 0 had no `sendto` fast path).
- **Abstract synchronous `close(ring_fd)` ring release (`SendAndDispose` dispose):** `DisposeStep.closeRingFd` sets `kernelDetached := true` synchronously. In Linux, kernel `io_uring` ring teardown is asynchronous after `close(ring_fd)`; the model assumes that closing `ring_fd` detaches kernel references to the provided-buffer ring before `munmap(base)` and `munmap(st)`.
- **OOM-spill and unowned-fd bulk unmap reclamation (`PbufRing`):** on `rt_acr_upb_retire_locked`, live handles whose spill `mmap` fails (`ep+32 := 1`, `oomLost`) and fds with no live handle do not recycle their stashed buffers via `rt_acr_upb_recycle_locked`. `PbufRing` models this explicitly: `retireRing` does not require `outCount = 0`, and `disposeRing` reclaims all `N` buffers wholesale when `rt_acr_uring_dispose` unmaps the pool.
- **`-1000` / `-105` fallback paths and relay errors:** `-1000` (retired ring) epoll fallback is modeled in `RetireSpill` (`readFallbackEpoll`), while `-105` (`-ENOBUFS`) re-arm fallback, `rt_acr_upb_send_sync` fallback after ring retirement during a write, and `SpliceHandoff` relay write-error paths are omitted from the abstract models.
- **`inline_poll` SQ-full assumption (`SendAndDispose` inline poll):** `inlinePollPass0` faithfully models both `SubmitResult.allSubmitted` and `SubmitResult.sqFull rem` for the second `rt_acr_uring_submit_locked` when `r+392 != 0`. `inline_poll_rearms_submitted_when_sq_has_room` is conditional on SQ space (`allSubmitted`); `inline_poll_sq_full_leaves_rearms_pending` explicitly records that because the runtime ignores the return value of the second `submit_locked` without re-checking `r+392 != 0 -> may_wait = 0`, an SQ-full second submit leaves rearms queued across `rt_acr_uring_wait`.
- **Source module dependency:** `src/xa_acr_uring_pbuf.aln` is introduced by Wave 8A (`acr/w8a-uring-pbuf`); this proof branch targets that implementation and lands after Wave 8A.

## Wave 10A inline preemption fast path, post-RA preemption verifier and frame guard (`PreemptSafe.lean`)

[`PreemptSafe.lean`](PreemptSafe.lean) adds a ninth core-only proof file (Init-only, zero imports, 80 public theorems audited with `#print axioms`) covering the Wave 10A inline 2-instruction preemption fast path, its cold `rt_acr_poll_slow` stub and the post-RA machine-CFG preemption verifier (`src/xa_acr_pass.aln`, `src/xa_acr_compile_a64.aln`), the `rt_acr_poll` / `rt_acr_poll_slow` budget protocol (`src/xa_acr_runtime.aln`, `src/xa_acr_runtime_sched.aln`) and the green-stack guard margin of `rt_acr_init`:

| Module | Theorems | Verified Safety Statements |
| --- | ---: | --- |
| `PreemptSafe` (shared) | 2 | Point-update lemmas (`upd_same`, `upd_other`). |
| `Encoding` (`xa-acr-inline-dec-bytes-gs`, `xa-acr-inline-dec-bytes-r15`, `xa-acr-inline-poll-a64`) | 22 | Exact 10-byte GS (`65 48 83 2C 25 00 E0 01 00 01`, `decGs_bytes`, built from `bytes-u32 746801253` exactly as the source does, `gs_opcode_word`) and 8-byte tc-r15 (`49 83 AF 00 E0 01 00 01`, `decR15_bytes`) encodings of `sub qword [TC + 0x1e000], 1`; a byte string is the accepted decrement iff its displacement is `0x1e000` and its immediate is `1` (`encGs_accept_iff`, `encR15_accept_iff`, `wrong_offset_never_dec`, `wrong_imm_never_dec`); the verifier accepts only the active mode's encoding, so tc-r15 bytes fail in a GS-mode compile and GS bytes in a tc-r15 compile (`cross_mode_never_dec`); both x86-64 decrements clobber no register and touch only the budget slot, and address the same slot when `r15` pins the TC (`x86_gs_dec_effect`, `x86_r15_dec_effect`, `gs_r15_same_slot`); the AArch64 `add x16, x28, #30, lsl #12; ldr x17, [x16]; subs x17, x17, #1; str x17, [x16]` sequence decrements exactly `[x28 + 0x1e000]`, sets the flags from the new budget and clobbers only IP0/IP1 (`a64_offset_eq`, `a64_seq_effect`); `le` is the unique condition code entering the cold stub exactly when the decremented budget is `<= 0` (`le_unique_slow_cond`), and `jg`/`jge`/`jne` mutations disagree on concrete budgets (`mutated_cc_skips_exhausted`). |
| `Budget` (`rt_acr_poll`, `rt_acr_poll_slow`, worker dispatch) | 14 | Per-actor budget machine (fast path, main-thread `2^50` refill, suppressed deferral via `TC+122912`, preemptive yield, dispatch refill with `acr_slice_budget` or a sim-mode random slice, suppression scopes). Inductive invariant `budget + polls = slice`, positive undeferred budget and non-positive deferred budget (`reachable_inv`, `fast_polls_lt_slice`); the step-characterization lemmas `unsuppressed_exhausted_must_yield` and `dispatch_reload_positive` (an exhausted unsuppressed actor's only poll outcome is a yield; dispatch installs a positive slice), a deferred preemption yields on the next poll that runs with `TC+122904 = 0` (`deferred_then_unsuppressed_yields`), an actor dispatched with budget `k + 1` takes exactly `k` fast polls and yields on poll `k + 1` (`yield_after_exactly_budget_polls`), native main is never preempted (`main_never_preempted`, `main_reload_positive`), and, as a separate trace-level bound, a run with at most `slice` polls and at most `M` consecutive non-poll instructions executes at most `M * (slice + 1)` of them (`instrs_le_of_segOK`, `preemption_latency_bound`; the step from the per-function verifier bound `M` to whole-program traces is not mechanized). |
| `Cfg` (`xa-acr-cfg-scan-cold-stubs`, `xa-acr-cfg-match-inline-poll`, `xa-acr-cfg-split`, `xa-acr-verify-post-ra-cfg-norm`, `xa-acr-inline-poll-x64`) | 36 | Executable model of the x86-64 verifier: address-taken label scan, cold-stub prescan (duplicate or malformed labels poisoned), inline matcher, block splitter that ends a poll block at every `call rt_acr_poll` or verified inline site, label resolution, and the source's longest-path DFS modeled as a checked height certificate. A cold-map `ok res` entry exists only for a real, non-address-taken `lbl cold; call rt_acr_poll_slow; jmp res` stub (`cold_stub_sound`, `cold_stub_sound_init`), and an accepted site is exactly `dec; jle cold; res:` with that stub (`matchInline_sound`). Model acceptance implies every poll-free walk runs at most `100000` instructions and has no poll-free cycle (`cert_walk_bound`, `cert_walk_instr_bound`, `cert_no_pollfree_cycle`, `verify_sound`), so a function with a poll-free loop is always rejected (`cycle_rejected`). The rewriter inlines every poll (`rewrite_no_poll_left`, `rewrite_stub_count`) and its output is accepted in its own mode and rejected in the other (`rewrite_accepted`, `cross_mode_rewrite_rejected`). Mirroring `xa-acr-st-inline-poll-cases`, a skipped-poll backedge, every mutated condition code, a wrong `TC` offset (`122888`), a wrong immediate, a missing decrement, a cold stub that returns or jumps to the wrong label, a wrong callee, a duplicate cold label and an address-taken cold label are each rejected in both modes (`skipped_poll_loop_rejected`, `mutated_cc_loop_rejected`, `wrong_offset_loop_rejected`, `wrong_imm_loop_rejected`, `missing_dec_rejected`, `missing_resume_jmp_rejected`, `wrong_resume_target_rejected`, `wrong_callee_rejected`, `dup_cold_rejected`, `addr_taken_cold_rejected`), with matcher-level versions for arbitrary offsets and condition codes (`matchInline_rejects_*`). |
| `Guard` (`rt_acr_init` `guard_bytes`, `acr_max_frame`) | 6 | `guard_bytes = 266240 + roundUp(acr_max_frame, 4096)` (x86-64) and `278528 + roundUp(acr_max_frame, 16384)` (AArch64) cover the guard page, 256 KiB of noguard runtime headroom and the largest user frame, so `max_frame + guard_margin <= stack_size` for every configured stack size (`guard_x64_covers`, `guard_a64_covers`, `frame_guard_fits`); a guarded entry that passed the `sp >= limit` check never touches the guard page (`guarded_frame_stays_above_guard`), and the first stack touch of a descending probe sequence (step `<= page`) that leaves the usable stack lands inside the `PROT_NONE` page, never below the mapping (`first_touch_below_guard_is_guard`). |

### Wave 10A preemption model scope & abstractions

- **x86-64 verifier only, AArch64 by sequence semantics.** `Cfg` models the x86-64 verifier. The AArch64 verifier (`xa-acr-a64-match-inline-poll`) is covered by the exact sequence semantics of `a64_seq_effect`, not by a separate CFG model.
- **A model of the acceptance criterion, not of the DFS.** The source verifier runs one memoized DFS over every block, rejects a node revisited while on the stack, and bounds the finished path lengths. `Cfg` instead computes heights and checks them as a certificate (every poll-free edge decreases the height by at least the source block's weight). A DFS that finishes without a revisit produces exactly such heights, but that correspondence is argued here, not mechanized: `verify_sound` and `cycle_rejected` are statements about the model verifier.
- **Simplifications.** An unresolved branch target is rejected outright (the source allows known noreturn traps and rejects other external targets only when reachable from an entry root), every block weighs its instruction count plus one, only `lea` takes a label's address (the source also counts call targets, label loads and every string operand), and jump tables, `jmp-r`, traps, alignment directives, the `.L` local-label checks and the near/short `jcc` distinction are not modeled. Labels are naturals, so the rewriter's function-unique string labels and their freshness are not modeled; the concrete acceptance and rejection theorems cover only the listed functions.
- **Forced exit.** The `act+192 == 2` branch of `rt_acr_poll_slow` (`rt_fatal_str`) ends the actor instead of yielding and is not a `Budget` step; `main_never_preempted` and the yield theorems describe live actors.
- **No signed overflow.** Budgets are unbounded integers. The `sub`/`subs` flags equal the signed comparison of the new budget with `0`, which holds unless the budget reaches `-2^63`.
- **Guard assumptions.** The `Guard` theorems are arithmetic over the `rt_acr_init` formulas: they assume the entry check `sp >= limit` (`TC+504`) and that noguard runtime work stays within the 256 KiB headroom, neither of which is derived from the code generator. A single frame of at most `acr_max_frame` bytes cannot jump over the guard page (`guarded_frame_stays_above_guard`); `first_touch_below_guard_is_guard` covers probe sequences with step at most one page. It describes the `ALIEN_ACR_GUARD_PAGES=1` / `ALIEN_ACR_SLAB=0` per-actor mappings with a `PROT_NONE` page; default slab slots rely on the software `TC+504` limit and the same margin (`guarded_frame_stays_above_guard`).

## Wave 10A byte-capped old-gen slab pool, magazines, split VMAs and `--acr --lib` teardown (`GcSemiSpaceSafety.lean`)

[`GcSemiSpaceSafety.lean`](GcSemiSpaceSafety.lean) adds a tenth core-only proof file (Init-only, zero imports, 59 public theorems audited with `#print axioms`) covering the Wave 10A ACR old-gen slab pool (`rt_acr_old_bucket`, `rt_acr_old_pool_reserve`, `rt_acr_old_alloc`, `rt_acr_old_free`, `rt_acr_old_pool_trim_idle`, `rt_acr_old_pool_drain` in `src/xa_acr_runtime_core.aln`), the per-worker magazines at scheduler `TC+127536`, the `TC+184` VMA-split flag set after `MREMAP_DONTUNMAP` / `MREMAP_FIXED` (`src/xa_acr_runtime.aln`) and checked on every old-space release (`rt_gc_run` path C, reap, kill and `rt_acr_stk_drop`), and the `--acr --lib` scheduler release (`rt_acr_lib_drain_old_mags`, `src/xa_acr_compile.aln`):

| Module | Theorems | Verified Safety Statements |
| --- | ---: | --- |
| `GcSemiSpaceSafety` (shared) | 10 | Point-update lemmas and the finite-sum toolbox over region identifiers (`sumTo_congr`, `sumTo_upd`, `sumTo_split`, `sumTo_ind_const`, ...). |
| `Bucket` | 12 | Exact `{64K, 128K, 256K, 512K}` bucket map (`bucket_some_iff`, `bucket_range`, `bucket_inj`), magazine capacity `8 >> b` holding exactly 512 KiB per bucket and 2 MiB per worker (`wcap_bytes`, `worker_mag_capacity`), the path C `new_sz` rounding of every `<= 512 KiB` to-space request to a bucket (`round_bucket_poolable`; the initial old generation and the smaller retry after a failed `mmap` are not rounded and simply bypass the pool when they are not bucket sized), the cap word encoding lemmas (`ocap + 1`, `0` = 64 MiB default, `ALIEN_ACR_OLD_POOL_CAP=0` and the post-drain `-1` both read as effective cap `0`: `effCap_env`, `effCap_default`, `effCap_disabled`, `effCap_after_drain`) and the CAS reserve bound (`reserve_le_cap`, `reserve_fail_iff`). |
| `Pool` | 37 | Every region is in exactly one location: `actor a`, the in-flight `reserved a` (after a successful reserve, before the push), `popped a` (after a pop, before the debit) or `trimming` (trim batch before its debit), `mag w b`, `glob b`, or `unmapped`. One inductive invariant across mmap, OOM, magazine and bucket hits, the debit, split marking and release, bypass and reserve-failure frees, reserve, magazine and bucket push (spill), idle trim and the teardown drains (`step_inv`, `reachable_inv`): `acr_old_pool_bytes <= cap` in every phase (`bytes_le_cap`), and while the pool runs `acr_old_pool_bytes = sum(magazine bytes) + sum(global bucket bytes) + in-flight bytes` (`pooled_bytes_exact`, `bytes_decomposition`, `quiescent_bytes_exact`; during teardown the magazine bytes that `rt_acr_lib_drain_old_mags` unmaps without a debit are a ghost term until `rt_acr_old_pool_drain` resets the counter), with an effective cap of `0` pooling nothing (`cap_zero_bypass`); exact magazine and bucket count words with the magazine bound (`mag_count_exact`, `glob_count_exact`, `mag_slot_valid`, `worker_mag_bytes_le`); pooled slabs are exact bucket sizes (`pooled_bucket_sized`); a split slab is never pooled and is unmapped directly when its actor releases it (`split_never_pooled`, `split_release_unmaps`); an unmapped region is never reused (`unmapped_never_reused`); an actor gains a region only from its own popped slab or a fresh mapping, a popped slab only comes from a magazine or bucket, and the free path starts only from the owning actor (`alloc_source`, `popped_source`, `no_double_free`). `--acr --lib` teardown: once the release has started (the `beginTeardown` precondition: all actors reaped, nothing in flight), draining every worker's magazines and then every global bucket is reachable and leaves `acr_old_pool_bytes = 0` with zero live regions (`drainAll_reachable`, `teardown_zero_bytes`, `lib_teardown_zero`). Witness and negative controls: a slab is recycled through a magazine without a new `mmap`, then split and unmapped (`recycle_split_cycle_reachable`); `rt_acr_old_pool_drain` alone resets the counter while a magazine slab stays mapped (`broken_drain_without_mags_leaks`); skipping the caller-side `TC+184` test (which `rt_acr_old_free` itself does not perform) pools a split slab and breaks the invariant (`split_check_necessary`). |

### Wave 10A pool model scope & abstractions

- **Regions are identities, not addresses.** Each `mmap` creates a fresh region id; an address the kernel reuses after `munmap` is a new id. The `TC+184` flag is modeled per region: the source keeps it per actor TC for the current old generation, sets it on a split, clears it when a new old generation is allocated, and clears it when that old generation is released, so the two views agree.
- **Atomic steps, single-owner magazines.** Each step is atomic. Magazines are read and written only by their own worker, as `rt_acr_mag_slot` guarantees; `pushMag` may target any worker `w < W`, which over-approximates that. Global buckets are serialized by `acr_old_pool_lock`.
- **Over-approximated steps.** `markSplit` may mark any actor-owned region at any time (the source sets `TC+184` after a successful `mremap` move from the old generation and on some failed-restore paths), and both trim steps may fire whenever the pool runs (the source trims magazines only under a low cap and global buckets only above a warm floor, at most 4 slabs per bucket per pass). Extra behaviors only make the invariant stronger. When an actor owns two regions during a path C collection the per-TC flag guards only the current old generation; the per-region model is at least as permissive there.
- **Fixed effective cap and `i64` correspondence.** `Step` takes the effective cap (at most `2^30` after `rt_acr_parse_env_u64`, or the 64 MiB default) as a parameter; the cap word is not state. Since `acr_old_pool_bytes <= cap`, the signed `i64` counter never goes negative or wraps, so the unbounded `Nat` reserve matches `rt_acr_old_pool_reserve`.
- **Teardown precondition.** `beginTeardown` requires that every actor has been reaped and no reserve, pop or trim is in flight, matching the joined workers and zero live actors of the `--acr --lib` release. After `rt_acr_old_pool_drain` the cap word is `-1`, so a late free unmaps directly (`effCap_after_drain`); later re-initialization is not modeled.
- **Contents not modeled.** Slab contents (`rt_acr_old_free` zeroes only the used prefix and relies on untouched demand-zero tail pages) and the `rt_acr_cap_pgz`-sized capture blocks that `rt_acr_old_free` delegates to `rt_acr_cap_release` (4 KiB or 16 KiB, never a bucket size) are outside the model.

## Model assumptions

- **Sequential consistency.** Every step is atomic, and steps interleave in one total order. The source's acquire/release loads, full-barrier CAS/`xchg`/`xadd`, and spinlocks are assumed to provide this. Weak-memory reordering is not modeled generally; the specific pre-fix StoreLoad reordering bug is modeled explicitly as negative controls in `SlabDetachment.Wake.no_fence_loses_wakeup` and `DirectHandoff.DekkerRunnext.broken_no_fence_counterexample`.
- **Abstract fd tokens.** `Handle.Fd` pairs a reusable Linux fd number with a fresh ownership token, and `publish` requires a token that has never been closed. Linux reuses fd numbers; the model allows that through `number`, but tokens are ghost state with no runtime counterpart.
- **Unbounded naturals.** Generations, counts, and sequences are `Nat`. The 48-bit generation wrap is modeled by `nextGen`; 64-bit `w+32` wraparound is not.
- **Over-approximated getter check.** `casBump` accepts any expected generation, which covers every stale `+0` read. `rt_acr_tcp_fd_put`'s own generation re-check is not modeled, since the invariant shows a held reference pins the generation.
- **Scheduler lock check abstracted.** `parkCommit` requires no token, atomically. This stands for the `yk == 5` re-check of `io_done` under `act.mlk` and `w.lock`. A claim plus its `FUTEX_WAKE` is likewise a single step.
- **Coalesced peer wakes.** Each worker has one Boolean for owed `rt_acr_wake_sleeping_peer` calls. With two workers, the second of two coalesced calls has no other target. The model has exactly two workers; `acr_nworkers <= 1` is not covered.
- **ACR Wave 3E steal and peer-wake heuristics are not modeled.** Since `372cdda`, `rt_acr_wake_sleeping_peer` wakes a peer unconditionally only when the caller's run queue holds exactly 2 entries or a multiple of 256, and otherwise only while `acr_idle_sleepers` is nonzero. Producers also call it for a single entry queued behind an owner that is not asleep. `rt_acr_try_steal` robs a victim only when its queue is at least 256 deep or its backlog has persisted for 200 us, taking up to half of it (at most 32 entries), and an idle worker that tracks a peer backlog or lingers after an idle wake naps for at most 250 us. `Dekker` keeps the earlier rule: a peer wake is owed exactly when a queue holds two or more entries, `wakeSleepingPeer` always claims a sleeping peer, and `dequeue` may steal any queued entry. Its peer-wake results describe that rule. The local protocol it checks (publishing `w+176`, the local recheck, `rt_acr_claim_worker_wake`, and `futex_wait` on the saved `w+32`) is unchanged.
- **Abstract resume and receiver wake.** `finish` nondeterministically chooses whether a sender makes `prev` runnable. `Handoff` omits mailbox contents and the forced-exit reduction-budget transfer.
- **Single slot, single job.** `DirtyIO` models one process-table slot. The kill model treats the TC and job attachments as fixed per trace.
- **Progress, not fairness.** Liveness results show that an enabled step exists. They do not prove that a fair scheduler eventually takes it.
- **One reactor shard per waiter.** The reactor is sharded by fd number. A waiter is linked only in its fd's shard, and `rt_acr_reactor_cancel_where` visits every shard under that shard's lock, so cancelling one waiter is still the single atomic `cancelReactor` step.
- **Gate wiring.** `make verify` depends on `make verify-acr`, which runs `./bench/verify/run_verify.aln --verify-acr-file` on every `bench/verify/acr/*.lean`: first the proof-gate scan (forbidden escape hatches such as `sorry`, `axiom`, `native_decide`, the `trace "msg"` printer and the zero-warning suggestion printers such as `simp?`, `exact?` and `recall?`, the import/attribute/`set_option` allowlists on whole identifier tokens, so `[1][0]!set_option` and the focusing-dot `.set_option` are checked too, and no `macro`), then `lean -DwarningAsError=true`, which must exit 0. Every public theorem across all 10 files is axiom-audited with `#print axioms` (either inline in the file or appended by `--verify-acr-file`), and Lean's output must be exactly those line-anchored reports with only `propext`, `Classical.choice` and `Quot.sound`, and no other line (it also fails if any of the ten proof files is missing). `bench/verify/run_verify.aln` does not otherwise run these files.

## Reproduce

From the repository root:

```sh
command -v lean
lean bench/verify/acr/AcrProtocols.lean
grep -En '\b(sorry|axiom|admit|native_decide|sorryAx)\b' bench/verify/acr/AcrProtocols.lean
```

The Lean command exits with status 0 and prints nothing (no warnings, no errors). The grep command exits with status 1 and prints no matches.

Every proof file also compiles with auto-bound implicits disabled and warnings as errors, and passes the full gate:

```sh
for f in bench/verify/acr/*.lean; do lean -DautoImplicit=false -DwarningAsError=true "$f" >/dev/null || echo "FAIL $f"; done
for f in bench/verify/acr/*.lean; do ./bench/verify/run_verify.aln --verify-acr-file "$f"; done
```

The first loop prints nothing. The second prints one `[OK]` line per file (530 public theorems and axiom reports in total).
