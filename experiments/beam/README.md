# Alien BEAM-style M:N preemptive green-actor runtime (`experiments/beam/`)

Opt-in Linux x86-64 M:N preemptive green-actor compiler and runtime for Alien. Lives entirely under `experiments/beam/` with zero edits to stock Alien compiler sources, tools, stdlib, or `Makefile`. See [docs/BEAM.md](../../docs/BEAM.md) for architecture, invariants, and measured results.

## Quickstart

From the checkout root (after building stock `build/alien-compiler`, `build/alien`, and `build/alien-run`):

```sh
# Compile and run an Alien actor program on 4 OS worker threads
build/alien-run --lib-dir lib experiments/beam/alien-beam.aln \
  --file experiments/beam/tests/t01_basic_ping_pong.aln \
  --out-elf /tmp/ping_pong --run --workers 4

# Optimize (-O2) and tune preemption budget / stack size
build/alien-run --lib-dir lib experiments/beam/alien-beam.aln \
  -O2 --file experiments/beam/tests/t02_cpu_hog_fairness.aln \
  --run --workers 1 --budget 2000

# Run compiler & runtime self-tests
build/alien-run --lib-dir lib experiments/beam/alien-beam.aln --selftest
```

`alien-beam.aln` automatically builds and caches the companion `beam-compiler` in a private mode-0700 directory keyed by SHA-256 of the stock compiler and `experiments/beam/*.aln` sources, and publishes compiled static ELF64 binaries atomically.

## Layout

- `driver.aln` -- Checked optional runtime manifest validator and narrow sequential M4b Stage 2/ELF adapter.
- `x64-switch.aln` -- Audited x86-64 green-context switch (`rt_beam_ctx_switch`), non-returning trampoline, and fresh aligned frame synthesizer.
- `beam-runtime.aln` -- Full M:N preemptive green-actor runtime in Alien-S v2 + 5-instruction `rt_beam_poll` fast path.
- `beam-pass.aln` -- AIR-L static feature audit, actor ABI/closure rewriting, loop/entry checkpoint insertion, and post-RA x86-64 machine CFG cycle/tail-jump verifier.
- `beam-compile.aln` -- Companion compiler entrypoints (`xa-beam-compile-elf-packed`, `xa-beam-compile-elf-o2-packed`, `xa-beam-compile-elf-coop-packed`, `xa-beam-selftest-all`).
- `alien-beam.aln` -- Executable user CLI wrapper for compiling and running programs under the BEAM runtime.
- `scheduler-model.aln` & `scheduler-model-test.aln` -- Pure deterministic single-scheduler reference transition model and mutant suite (11/11 at `-O1` and `-O2`).
- `switch-probe.aln`, `integrated-probe.aln`, `build.aln` -- P0 standalone and hosted context-switch/relocation/fail-stop native probes.
- `tests/t01..t08*.aln` & `run-beam-tests.aln` -- End-to-end test, CPU-hog fairness ablation, stock `air-m4b` parity, negative rejection, and 10k/100k actor scale suite.
- `stock-cost-check.aln` & `testdata/*.aln` -- Zero-stock-cost source isolation, binary/ELF byte-parity, and `strace` syscall acceptance gate.

## Verification commands

```sh
# 1. Full end-to-end BEAM suite (selftests, model, t01..t07 O1/O2 W=1/4, fairness ablation, stock parity, t08 rejects, 10k scale)
build/alien-run --lib-dir lib experiments/beam/run-beam-tests.aln --strict

# 1b. Full suite including 100,000 simultaneous live green actors on 4 worker threads
build/alien-run --lib-dir lib experiments/beam/run-beam-tests.aln --strict --scale-100k

# 2. P0 native relocation + guarded-stack switch + fail-stop probe
build/alien-run --lib-dir lib experiments/beam/build.aln

# 3. Deterministic scheduler reference model (-O1 and -O2)
build/alien-run --lib-dir experiments/beam experiments/beam/scheduler-model-test.aln
build/alien-run -O2 --lib-dir experiments/beam experiments/beam/scheduler-model-test.aln

# 4. Zero-stock-cost byte-parity gate against an independently built stock baseline
build/alien-run --lib-dir lib experiments/beam/stock-cost-check.aln \
  --base-ref "$base_commit" --allow-path docs/BEAM.md \
  --baseline-dir "$baseline_build" --candidate-dir "$candidate_build" --strict
```

## Current limits

- Linux x86-64 only (AArch64 green context switching is future work).
- Blocking filesystem/stdin/subprocess/socket/TCP/JIT/parallel-pool primitives are rejected fail-closed at compile time (`beam-pass:`).
- Individual native runtime builtins run to completion without internal preemption.
