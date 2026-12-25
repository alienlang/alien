# Hosted Alien ML session flags

## At a Glance

- **No-go for replacing the daemon.** At `-O2` with the default heap, the hosted CPU endpoint matched every tested flag reply, but median RPC latency rose 4.9%, p99 rose 6.6% and throughput fell 6.9%.
- Steady RSS grew 63.8% and the deployed pair grew 9.0%. Both shipping artifacts are unchanged. Active WIP (optimization in progress).

## Reproduce

From the repo root with the native tools built, run `build/alien-run --lib-dir lib tests/ml/ffi/inproc/daemon_flags_test.aln`. The [ML runner](../../../tests/ml/run_ml_tests.aln) runs the same [test](../../../tests/ml/ffi/inproc/daemon_flags_test.aln). It requests `ML_RT_PACK_PTX=1`, verifies both outputs with `--require-packed`, links the [experimental server](../../../tests/ml/ffi/inproc/daemon_flags.aln) at `-O2` and starts two private CPU sessions on Linux. A missing prerequisite is not a measurement.

- A: stock [alien-ml-rt](../../../ext/ml/alien_ml_rt.c). B: regular `.aln` with [runtime_ffi](../../../lib/ml/runtime_ffi.aln) and the same build's `libalien_ml_rt.so`. One persistent AF_UNIX stream per arm, one request outstanding. No SHM, GPU, kernel timing or production routing change.
- B owns line framing, header and unsigned ID parsing, dispatch, argument validation and exact responses for `SET_DETERMINISTIC`, `SET_TF32` and `SET_PLAN_CGRAPH`. Only validated setters and `INFO` readback cross the RPC boundary, with fresh canonical headers. The existing dispatcher parses them again and owns state changes and plan invalidation. This measures the cost of the available ABI, not a hypothetical direct setter.
- Both endpoints must independently match the same byte expectations, including LF, error code, operation index and message. Cases include the uint64 boundary, bad versions, tabs, extra arguments, token overflow, NUL before CR in error precedence, fragmented and pipelined requests, truncated EOF, 16 MiB including LF, overflow close and shutdown. `INFO` checks the deterministic bit after changes and rejections, not session-specific payload equality. The other two flags have no equivalent CPU readback here. Other verbs and CUDA capture are outside the contract.

## Measurements

Three fresh x86-64 Linux runs. After 1,200 warmups per arm, alternate 20 pairs of 600-call blocks (AB, BA). Each arm toggles each flag 4,000 times. Measure from write through validated response with a monotonic clock. Report nearest ranks over 12,000 samples per arm, in microseconds, and calls per second over that arm's blocks including client bookkeeping. Each line below gives p50 / p95 / p99, then throughput. These are observations on a shared host, not timing assertions. Small differences may reflect scheduling noise.

- Run 1: A 14.472 / 18.700 / 26.089, 71,045/s. B 15.363 / 19.991 / 29.894, 66,108/s.
- Run 2: A 14.092 / 17.387 / 24.547, 73,286/s. B 14.211 / 19.228 / 27.822, 71,759/s.
- Run 3: A 14.242 / 19.359 / 27.001, 68,863/s. B 14.942 / 20.220 / 27.712, 64,833/s.
- Per-metric medians: A 14.242 / 18.700 / 26.089, 71,045/s. B 14.942 / 19.991 / 27.822, 66,108/s.
- Server RSS from `smaps_rollup` after timing: A 5,244 / 5,248 / 5,248 KiB; B 8,600 / 8,596 / 8,596 KiB. Median delta +3,348 KiB. After separate maximum-frame tests, median `VmHWM` rose from 21,536 to 41,320 KiB. B materializes a completed fragmented line as a managed string in addition to the receive buffer.
- On disk, A 8,656,864 bytes versus B 269,600 + 9,166,944 = 9,436,544 bytes (+779,680), excluding system libraries. [check-ml-rt-size](../../../tools/scripts/check-ml-rt-size.aln) checks A and the packed library individually against 12,582,912 bytes. Even B's sum fits, but the check does not enforce that sum. [Perf guard](../../../bench/perf_guard/budgets.json) covers ML source size, not this endpoint's RSS or latency. No budget changes.

## What could move

Physical lines, inclusive, on the [measured base](https://github.com/alienlang/alien/commit/83b32aededaa269c57b55d3af0fd83e352b87c48). The four daemon leaf files total 4,414 lines, not all control logic. **Zero lines can be deleted by this prototype**: the library still needs the old dispatcher. A conservative full routing cut targets 1,364 gross lines for replacement, not net savings:

- C: 653 of 4,994. `w7_parse_ctrl` (3692-3699), `handle_line` (4349-4768) and server entry (4770-4994). Extract stateful operations and initialization before deleting those ranges.
- [RPC](../../../ext/ml/kernels/rt_daemon_leaves_rpc.aln): 222 of 1,379. Dispatch IDs (1033-1127) and control arguments (1244-1370).
- [Wire](../../../ext/ml/kernels/rt_daemon_leaves_wire.aln): 489 of 1,041. Replies and headers (113-308), receive scanner (363-384), INFO (596-802) and CLI (978-1041). Retain shared helpers until the last native caller moves.
- Exclude [batch](../../../ext/ml/kernels/rt_daemon_leaves_batch.aln) (978) and [compute](../../../ext/ml/kernels/rt_daemon_leaves_compute.aln) (1,016). No claim that their planning, execution or low-level storage belongs in a hosted loop.

First expose typed flag setters with the same session guards so successful calls do not reparse V1. Add bounded raw byte reads on generation-checked Unix handles: today's line reader normalizes CRLF, and raw descriptor reads cannot consume those handles. The prototype uses a small Linux socket FFI adapter and a single bounded buffer instead. Retest latency, RSS and size before moving INFO and lifecycle routing. Require stateful differential traces for capture, poison, staged uploads, stale handles and disconnects, then separate SHM and compute replay measurements. Keep the native path until those contracts and performance match and a production design is reviewed.
