# `bench/audio_rt/probe/` - Ordinary `--lib` Thread-Attach & Boxing Reproducer

Reproduces the measurements in `docs/designs/audio/alien-audio-dsp-design.md` section 3.2 showing why ordinary Alien `--lib` FFI objects are not suitable for real-time audio callbacks:

- `gain_arg.aln`: 128-frame `f32` gain loop exported via `export-c "probe_gain"` taking an `f64` gain argument.
- `gain_const.aln`: identical loop with the gain folded to constant `0.5` (no float argument).
- `host.c`: C host that initializes the Alien library on the main thread (`probe_alien_lib_init`), spawns a fresh OS thread (pre-faulting 32 KiB of its stack and warming clock/rusage syscalls), measures latency and `getrusage(RUSAGE_THREAD)` page faults for the first call and for `N` steady-state calls (default `1,000,000`), then detaches and shuts down.
- `run_probe.aln`: builds both variants (`build/alien --lib --lib-prefix probe_ -O2`), inspects the disassembled `probe_gain` trampoline with `objdump -dr`, compiles and runs `host.c` against each object, and prints both rows.

## Running

```sh
build/alien-run --lib-dir lib bench/audio_rt/probe/run_probe.aln
# Faster smoke run:
build/alien-run --lib-dir lib bench/audio_rt/probe/run_probe.aln --iters 10000
```

## Observed Re-Measurements (x86-64 Linux, 3 runs, `1,000,000` calls of 128 frames)

Historical baseline measurements recorded when `docs/designs/audio/alien-audio-dsp-design.md` section 3.2 was authored (prior to leaf C-ABI unboxed `f64` trampoline optimizations on `main`; current `build/alien --lib` compiles both variants with `trampoline_rt_ffi_box_f64=no` and `trampoline_syscall=no`, verified by `tests/audio_rt/linux_rt_test.aln`, while first-call thread attach and GC/nursery boundaries still remain outside real-time audio callback guarantees):

- **`arg_f64` (`gain_arg.aln`, historical pre-leaf-C-ABI baseline):**
  - **First call (us / minflt):** 34.1-76.3 / 11
  - **Steady per call (ns):** 136.5-173.7
  - **Steady minflt:** 1,024 (4 MiB nursery)
  - **Historical trampoline (`box_f64` / `syscall`):** yes / yes (current `main`: no / no)
- **`const_gain` (`gain_const.aln`, historical pre-leaf-C-ABI baseline):**
  - **First call (us / minflt):** 38.0-65.8 / 10
  - **Steady per call (ns):** 134.4-139.4
  - **Steady minflt:** 0
  - **Historical trampoline (`box_f64` / `syscall`):** no / yes (current `main`: no / no)

These figures are development-host measurements explaining the motivation for the standalone `audio_rt` ADSP IR pipeline; they are not real-time audio headline benchmarks.
