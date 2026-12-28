# Alien Embedded & Freestanding Safety-Critical Benchmarks

Single-source pure Alien reference modules (`examples/wasm_embedded/{dsp_signal,interlock_fsm,crc8_frame,power_budget}.aln`) benchmarked head-to-head against matched `C` (`clang -O3/-Oz`) and `Rust` (`#![no_std] -O3`) implementations across native freestanding x86-64 ELF64 (`--lib --freestanding`, `0` undefined libc/GC/pthread symbols), native freestanding AArch64 ELF64, and Wasm32 (both 1-page `64 KiB` MCU `--wasm-embedded --wasm-max-pages 1` and speed `-O2`).

<p align="center">
  <picture><source media="(prefers-color-scheme: dark)" srcset="../../docs/assets/bench/embedded/embedded-native-dark.svg"><source media="(prefers-color-scheme: light)" srcset="../../docs/assets/bench/embedded/embedded-native-light.svg"><img src="../../docs/assets/bench/embedded/embedded-native-light.svg" alt="Alien Freestanding Native x86-64 Throughput vs Clang -O3 and Rust no_std" width="390"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="../../docs/assets/bench/embedded/embedded-wasm-dark.svg"><source media="(prefers-color-scheme: light)" srcset="../../docs/assets/bench/embedded/embedded-wasm-light.svg"><img src="../../docs/assets/bench/embedded/embedded-wasm-light.svg" alt="Alien Wasm32 Embedded 1-Page MCU and V8 Throughput vs Clang" width="390"></picture>
</p>

## Headline Results (`bench/embedded/results.json`)

Measured across 7 rotated rounds with bit-for-bit checksum parity verified on every round (`clang 23.1.3`, `rustc 1.99.1`, `Node.js v24.19.0`):

- **Native x86-64 `--lib --freestanding -O2` vs `clang -O3` and `rustc no_std -O3` (`4/4 #1`):**
  - `dsp_ring_fold` (2,000 x 50k ring fold): Alien **110.1 ms** (`#1`: **1.08x** Clang `118.5 ms`, **1.08x** Rust `118.4 ms`).
  - `interlock_step` (20M FSM transitions): Alien **44.1 ms** (`#1`: **1.15x** Clang `50.8 ms`, **1.16x** Rust `51.0 ms`).
  - `crc8_pack_verify` (4M pack+verify pairs): Alien **182.1 ms** (`#1`: **1.14x** Clang `207.7 ms`, **1.13x** Rust `206.2 ms`).
  - `power_duty_admit` (10M duty+admit pairs): Alien **30.7 ms** (`#1`: **1.04x** Clang `31.9 ms`, **1.36x** Rust `41.7 ms`; `.text = 966 B`).
- **Freestanding native ELF64 object footprint (`0` undefined symbols, links with `-nostdlib -fno-builtin -static`):**
  - `dsp_signal`: x86-64 `.text = 1,141 B` (`undef = 0`), AArch64 `.text = 952 B` (`undef = 0`).
  - `interlock_fsm`: x86-64 `.text = 2,157 B` (`undef = 0`), AArch64 `.text = 1,844 B` (`undef = 0`).
  - `crc8_frame`: x86-64 `.text = 2,766 B` (`undef = 0`), AArch64 `.text = 2,164 B` (`undef = 0`).
  - `power_budget`: x86-64 `.text = 966 B` (`undef = 0`), AArch64 `.text = 916 B` (`undef = 0`).
- **Wasm32 1-Page (`64 KiB` RAM) MCU footprint (`0` imports, `0` EH tags, fixed 1-page `min=1, max=1` linear memory, 100% 61-bit overflow trap safety):**
  - **Matched per-kernel 1-page comparison (`-Os --wasm-embedded --wasm-minimal-abi --wasm-max-pages 1`, `0` globals, `0` data segments, matching Clang `-nostdlib --no-entry --strip-all` export surface while preserving 61-bit overflow traps):**
    - `dsp_signal` (`dsp_ring_fold`): Alien **`166 B`** raw (`159 B` gz9; `-O2` ABI-v1 `914 B`) vs Clang `-O3` `273 B` (`218 B` gz9) / `-Oz` `134 B` (`142 B` gz9) (**1.64x smaller than Clang `-O3`**; `+32 B` over `-Oz`: `27 B` 61-bit overflow guard + `5 B` **Active WIP**).
    - `interlock_fsm` (`interlock_step`): Alien **`310 B`** raw (`228 B` gz9; `-O2` ABI-v1 `854 B`) vs Clang `-O3`/`-Oz` `391 B` (`241 B` gz9) (**`#1`: 1.26x smaller raw and 1.06x smaller gz9 than Clang `-Oz`**).
    - `crc8_frame` (`frame_pack_hdr` + `frame_verify_hdr`): Alien **`366 B`** raw (`255 B` gz9; `-O2` ABI-v1 `1,818 B`) vs Clang `-O3` `1,286 B` (`245 B` gz9) / `-Oz` `284 B` (`224 B` gz9) (**3.51x smaller than Clang `-O3`**; `+82 B` over `-Oz`: **Active WIP**).
    - `power_budget` (`power_duty_limit` + `power_budget_admit`): Alien **`225 B`** raw (`206 B` gz9; `-O2` ABI-v1 `854 B`) vs Clang `-O3`/`-Oz` `204 B` (`202 B` gz9) (`+21 B` raw / `+4 B` gz9 with 5x 61-bit overflow checks: **Active WIP**).
  - **Matched full-kit 1-page comparison (exact same 3-4 kit exports per module vs [`c_fullkit.c`](c_fullkit.c)):**
    - `dsp_signal` (3 kit exports): Alien minimal-ABI `-Os` **`282 B`** (`231 B` gz9), ABI-v1 `-Os` `840 B` (`549 B` gz9), ABI-v1 `-O2` `1,123 B` (`688 B` gz9) vs Clang `-O3` `348 B` (`266 B` gz9) / `-Oz` `209 B` (`188 B` gz9) (**1.23x smaller than Clang `-O3`**).
    - `interlock_fsm` (4 kit exports): Alien minimal-ABI `-Os` **`789 B`** (`502 B` gz9), ABI-v1 `-Os` `1,347 B` (`839 B` gz9), ABI-v1 `-O2` `1,877 B` (`1,032 B` gz9) vs Clang `-O3` `1,298 B` (`682 B` gz9) / `-Oz` `726 B` (`425 B` gz9) (**1.65x smaller than Clang `-O3`**).
    - `crc8_frame` (4 kit exports): Alien minimal-ABI `-Os` **`669 B`** (`389 B` gz9), ABI-v1 `-Os` `1,227 B` (`717 B` gz9), ABI-v1 `-O2` `2,277 B` (`764 B` gz9) vs Clang `-O3` `1,584 B` (`342 B` gz9) / `-Oz` `389 B` (`297 B` gz9) (**2.37x smaller than Clang `-O3`**).
    - `power_budget` (3 kit exports): Alien minimal-ABI `-Os` **`328 B`** (`262 B` gz9), ABI-v1 `-Os` `886 B` (`583 B` gz9), ABI-v1 `-O2` `1,003 B` (`615 B` gz9) vs Clang `-O3`/`-Oz` `284 B` (`250 B` gz9).
  - **Footprint breakdown:** Default `--wasm-embedded` preserves all 15 ABI-v1 host exports (`alien_abi_version() == 1`) and the 117 B 61-bit overflow diagnostic string (`alien_last_error()`), with `-Os` pure-scalar AIR-L sub-chain outlining, proven-fixnum internal call redirection, and shared `rt_wasm_leaf_chk_{i64,u64}` guards cutting full-kit ABI-v1 builds to `840-1,347 B`. Opt-in `--wasm-minimal-abi` omits the 15 `alien_*` host exports, `$g_leaf_err`, and the diagnostic string (`0` globals, `0` data segments) while keeping 100% 61-bit overflow trap safety (`unreachable` on out-of-range `i64`/`u64` args), cutting all 4 kernels by `2.8x-5.5x` (`166-366 B` raw, `159-255 B` gz9). Combined 4-kernel [`c_kernels.c`](c_kernels.c) is `2,364 B` raw (`841 B` gz9) at `-O3` and `1,218 B` (`733 B` gz9) at `-Oz`. Remaining size delta vs Clang `-Oz` across `dsp_signal`, `crc8_frame`, `power_budget`, and full-kit modules remains **Active WIP**.
- **Wasm32 live V8 throughput (`Node.js v24.19.0`, 7 rotated rounds; `3/4 #1` + `1` measured 61-bit/ABI boundary ceiling; SVG bars plot Alien `-O2` speed profile, with 1-page `--wasm-embedded` listed alongside):**
  - `wasm_dsp_ring_fold` (`#1`): Alien `-O2` **22.1 ms** (**1.30x** Clang `-O3` `28.8 ms`, **1.53x** Clang `-Oz` `33.9 ms`); 1-page `--wasm-embedded` **22.0 ms** (**1.31x** `-O3`, **1.54x** `-Oz`).
  - `wasm_crc8_pack_verify` (`#1`): Alien `-O2` **24.2 ms** (**1.26x** Clang `-O3` `30.5 ms`, **1.32x** Clang `-Oz` `32.0 ms`); 1-page `--wasm-embedded` **24.2 ms** (**1.26x** `-O3`, **1.32x** `-Oz`).
  - `wasm_interlock_step` (`#1`): Alien `-O2` **19.8 ms** (**1.08x** Clang `-O3` `21.3 ms`, **1.09x** Clang `-Oz` `21.5 ms`); 1-page `--wasm-embedded` **19.7 ms** (**1.08x** `-O3`, **1.10x** `-Oz`).
  - `wasm_power_duty_admit` (**measured 61-bit/ABI guard ceiling**): Alien `-O2` **10.5 ms** (`0.97x` Clang `-O3` `10.2 ms`, `0.96x` Clang `-Oz` `10.1 ms`); 1-page `--wasm-embedded` **10.5 ms**.
    - Disassembly verification (`node --print-wasm-code`): V8 TurboFan compiles Alien's pair to `47 + 50 = 97` x86-64 instructions for `-O2` speed and `48 + 49 = 97` for 1-page `--wasm-embedded` (confirming the 5x signed 61-bit fixnum range checks, `$g_leaf_err` load/clear for `alien_last_error()`, both cold overflow trap blocks, and the scalar bodies are present) vs Clang `-O3`'s `30 + 25 = 55` unchecked x86-64 instructions. The end-to-end measured deltas are `+0.33 ns/pair` (`-O2` vs `-O3`; `+0.44 ns/pair` vs `-Oz`) and `+0.27 ns/pair` (1-page `--wasm-embedded` vs `-O3`; `+0.38 ns/pair` vs `-Oz`) across 2 JS-to-Wasm calls (the individual timing cost of the guards is not separately isolated); `embedded_wasm_report.aln` and `gen_charts.aln` both enforce the exact same row eligibility (`wasm_power_duty_admit`) and `<= 1.08x` slowdown gate so any larger regression is flagged as `WIP`.

## Reproduce

- The native shootout runs in [`harness.aln`](harness.aln), which owns parity, statistics, and the JSON row, while [`bench_loop.als`](bench_loop.als) holds the timed loops and the clock. The runner builds that one loop source once per arm, changing only which kernel symbols it calls, so Alien, Clang, and Rust still cross identical `extern "C"` boundaries in identical loop code. Stored native numbers came from the earlier C harness, whose loop code carried slightly different common overhead, so compare arms within a run rather than treating old and new absolute times as one series.
- Run the full native + Wasm32 benchmark suite and regenerate `bench/embedded/results.json` and the four Light/Dark SVGs:
  `./build/alien-run bench/embedded/run.aln`
- Check and time the Wasm32 modules in `<work_dir>` alone, on Node, Bun or another engine binary (see [Wasm32 benchmark](#wasm32-benchmark)):
  `./build/alien-run --lib-dir lib bench/embedded/bench_wasm.aln [--engine node|bun|PATH] <work_dir>`
- Test the Wasm32 benchmark itself:
  `./build/alien-run --lib-dir lib tests/multi_target/embedded_bench_wasm_test.aln`
- Verify the four SVG cards match `bench/embedded/results.json` with zero drift:
  `./build/alien-run bench/embedded/gen_charts.aln --root . --check`
- Verify all repository benchmark SVGs including the embedded cards:
  `./build/alien-run tools/scripts/update-bench-docs.aln --check`

## Wasm32 benchmark

`bench_wasm.aln` prints one JSON report, the `wasm32` part of `results.json`. `run.aln` runs the same code.

- **Input:** `<work_dir>` holds the 42 `.wasm` files that [`embedded_wasm_kit.aln`](embedded_wasm_kit.aln) builds: six Alien and four clang builds of each example module, and one clang module per optimization level with all timed kernels. Every file must be a regular file, not a symbolic link, of at most 16 MiB.
- **Checks first:** a first engine process measures every module and calls every kernel in all 42 modules with fixed arguments. Each build must return the known results, and `dsp_ema_step` must trap in Alien builds on the first argument over 61 bits. Every build except the `-O2` speed build and the timed clang modules must have exactly one page that cannot grow.
- **Then timing:** a second process runs the four timed builds interleaved for seven rounds. Every run must return the known checksum, and a sum that does not fit into a signed 64-bit integer is an error. The report is refused when a median is over the 300-second limit of a job, or when a median or ratio rounds to 0, which `gen_charts.aln` would refuse too.
- **Bun:** `engine` shows the Node.js version that Bun reports as its own `process.version`, and gzip sizes come from the engine's zlib, so they can differ by a few bytes.
- **Exit status:** 0 on success, 1 on a failed check, 2 on a bad command line. The value of `--engine` may not start with a minus; write `./-name` for such a file. `--self-test` runs the controls of the pure modules, which also run before every `bench_wasm.aln` benchmark.
- **Files:** [`embedded_wasm_input.aln`](embedded_wasm_input.aln) (command line), [`embedded_wasm_object.aln`](embedded_wasm_object.aln) (module sections), [`embedded_wasm_plan.aln`](embedded_wasm_plan.aln) (engine jobs and exact checks), [`embedded_wasm_report.aln`](embedded_wasm_report.aln) (statistics and JSON) and [`embedded_wasm_selftest.aln`](embedded_wasm_selftest.aln) are pure (`--caps none`). [`embedded_wasm_run.aln`](embedded_wasm_run.aln) holds the effects. [`bench_wasm.mjs`](bench_wasm.mjs) is the only JavaScript. It runs one job on V8 or JavaScriptCore and writes raw words.
