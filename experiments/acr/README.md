# ACR: Alien Concurrent Runtime (`experiments/acr/`)

Opt-in M:N preemptive green-actor runtime and companion compiler for Alien, living entirely under `experiments/acr/` with zero edits to stock Alien compiler sources, tools, stdlib, or `Makefile`. See [docs/ACR.md](../../docs/ACR.md) for architecture, invariants, and measured benchmark results.

## Quickstart

From the checkout root (after building stock `build/alien-compiler`, `build/alien`, and `build/alien-run`):

```sh
# Compile and run an Alien actor program on 4 OS worker threads
build/alien-run --lib-dir lib experiments/acr/alien-acr.aln \
  --file experiments/acr/tests/t01_basic_ping_pong.aln \
  --out-elf /tmp/ping_pong --run --workers 4

# Optimize (-O2) and tune preemption budget / stack size
build/alien-run --lib-dir lib experiments/acr/alien-acr.aln \
  -O2 --file experiments/acr/tests/t02_cpu_hog_fairness.aln \
  --run --workers 1 --budget 2000

# Run supervision tree example (links, trap-exit, one-for-one restarts)
build/alien-run --lib-dir lib experiments/acr/alien-acr.aln \
  --lib-dir experiments/acr -O2 \
  --file experiments/acr/tests/t12_links_supervisor.aln --run --workers 4

# Run compiler & runtime self-tests (5/5, 57 AIR-verified routines)
build/alien-run --lib-dir lib experiments/acr/alien-acr.aln --selftest
```

`alien-acr.aln` automatically builds and caches `acr-compiler` in a private mode-0700 directory keyed by SHA-256 of the stock compiler and `experiments/acr/*.aln` sources, delegates strictly actor-free single-file programs to stock `alien-compiler` (`--no-actor-fastpath` to opt out), and publishes static ELF64 binaries atomically.

## Layout

- `driver.aln` -- Checked optional runtime manifest validator and narrow sequential M4b Stage 2/ELF adapter.
- `x64-switch.aln` -- Audited x86-64 green-context switch (`rt_acr_ctx_switch` with runtime-probed FSGSBASE `wrgsbase` fast path and `arch_prctl` fallback), trampoline, and fresh aligned frame synthesizer.
- `a64-switch.aln`, `a64-probe.aln`, `build-a64.aln` -- Audited AArch64 green-context switch (`x28` pinned TC, AAPCS64 GPR + `d8..d15` preservation) and QEMU-verified probe.
- `acr-runtime.aln` -- Core M:N preemptive green-actor runtime in Alien-S v2 (work-stealing, per-worker `(stack, TC)` freelist pooling, 5-instruction `rt_acr_poll` fast path, timers, monitors, off-stack reaping).
- `acr-links.aln` & `supervisor.aln` -- Bidirectional actor links, `trap-exit`, exit signal propagation, and reusable `one-for-one` supervisor module.
- `acr-dirty-io.aln` -- Bounded dirty I/O thread pool offloading blocking filesystem builtins (`read-file`, `write-file`, `append-file`, `bytes-write-file`, `sys-stat`, `sys-mkdir`, `sys-rename`, `sys-unlink`) plus raw Linux `epoll`/`eventfd` wait.
- `acr-pass.aln` -- AIR-L static feature audit, actor/dirty-I/O/link rewriting, DFS entry/loop-header checkpoint insertion, and post-RA x86-64 machine CFG verifier.
- `acr-compile.aln` & `alien-acr.aln` -- Companion compiler entrypoints and standalone user CLI wrapper.
- `scheduler-model.aln` & `scheduler-model-test.aln` -- Pure deterministic reference transition model and mutant suite (11/11 at `-O1` and `-O2`).
- `switch-probe.aln`, `integrated-probe.aln`, `build.aln` -- Native x86-64 context-switch, relocation, and fail-stop probes.
- `tests/t01..t12*.aln` & `run-acr-tests.aln` -- Full functional, fairness ablation, work-stealing, FSGSBASE/pool churn, dirty I/O, supervision, negative rejection, stock parity, and 100k-actor scale suite.
- `bench/acr_vs_stock.aln` & `bench/run_acr_bench.aln` -- Head-to-head ACR vs stock `air-m4b` benchmark suite (including `examples/multicore_actors.aln`).
- `stock-cost-check.aln` & `testdata/*.aln` -- Zero-stock-cost source isolation, binary/ELF byte-parity, and `strace` syscall acceptance gate.

## Verification commands

```sh
# 1. Full ACR suite (57 checks including t01..t11, fairness ablation, stock parity, negatives, 100k actors)
build/alien-run --lib-dir lib experiments/acr/run-acr-tests.aln --strict --scale-100k

# 2. x86-64 native switch/relocation probe + AArch64 QEMU switch probe
build/alien-run --lib-dir lib experiments/acr/build.aln
build/alien-run --lib-dir lib experiments/acr/build-a64.aln

# 3. Head-to-head ACR vs stock OS-thread benchmark report
build/alien-run --lib-dir lib experiments/acr/bench/run_acr_bench.aln

# 4. Zero-stock-cost byte-parity gate against an independently built stock baseline
build/alien-run --lib-dir lib experiments/acr/stock-cost-check.aln \
  --base-ref "$base_commit" --allow-path docs/ACR.md \
  --baseline-dir "$baseline_build" --candidate-dir "$candidate_build" --strict
```
