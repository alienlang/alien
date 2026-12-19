# Alien Embedded & Freestanding Safety-Critical Benchmarks

Single-source pure Alien reference modules (`examples/wasm_embedded/{dsp_signal,interlock_fsm,crc8_frame,power_budget}.aln`) benchmarked head-to-head against matched `C` (`clang -O3/-Oz`) and `Rust` (`#![no_std] -O3`) implementations across native freestanding x86-64 ELF64 (`--lib --freestanding`, `0` undefined libc/GC/pthread symbols), native freestanding AArch64 ELF64, and Wasm32 (both 1-page `64 KiB` MCU `--wasm-embedded --wasm-max-pages 1` and speed `-O2`).

<p align="center">
  <picture><source media="(prefers-color-scheme: dark)" srcset="../../docs/assets/bench/embedded-native-dark.svg"><source media="(prefers-color-scheme: light)" srcset="../../docs/assets/bench/embedded-native-light.svg"><img src="../../docs/assets/bench/embedded-native-light.svg" alt="Alien Freestanding Native x86-64 Throughput vs Clang -O3 and Rust no_std" width="390"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="../../docs/assets/bench/embedded-wasm-dark.svg"><source media="(prefers-color-scheme: light)" srcset="../../docs/assets/bench/embedded-wasm-light.svg"><img src="../../docs/assets/bench/embedded-wasm-light.svg" alt="Alien Wasm32 Embedded 1-Page MCU and V8 Throughput vs Clang" width="390"></picture>
</p>

## Headline Results (`bench/embedded/results.json`)

Measured across 7 rotated rounds with bit-for-bit checksum parity verified on every round (`clang 23.1.3`, `rustc 1.100.1`, `Node.js v24.19.0`):

- **Native x86-64 `--lib --freestanding -O2` vs `clang -O3` and `rustc no_std -O3` (`4/4 #1`):**
  - `dsp_ring_fold` (2,000 x 50k ring fold): Alien **110.9 ms** (`#1`: **1.08x** Clang `119.6 ms`, **1.08x** Rust `119.4 ms`).
  - `interlock_step` (20M FSM transitions): Alien **43.8 ms** (`#1`: **1.15x** Clang `50.3 ms`, **1.17x** Rust `51.2 ms`).
  - `crc8_pack_verify` (4M pack+verify pairs): Alien **182.7 ms** (`#1`: **1.14x** Clang `209.1 ms`, **1.14x** Rust `207.8 ms`).
  - `power_duty_admit` (10M duty+admit pairs): Alien **32.2 ms** (`#1`: **1.02x** Clang `33.0 ms`, **1.38x** Rust `44.3 ms`; `.text = 966 B`).
- **Freestanding native ELF64 object footprint (`0` undefined symbols, links with `-nostdlib -fno-builtin -static`):**
  - `dsp_signal`: x86-64 `.text = 1,093 B` (`undef = 0`), AArch64 `.text = 952 B` (`undef = 0`).
  - `interlock_fsm`: x86-64 `.text = 2,210 B` (`undef = 0`), AArch64 `.text = 1,844 B` (`undef = 0`).
  - `crc8_frame`: x86-64 `.text = 2,782 B` (`undef = 0`), AArch64 `.text = 2,164 B` (`undef = 0`).
  - `power_budget`: x86-64 `.text = 966 B` (`undef = 0`), AArch64 `.text = 916 B` (`undef = 0`).
- **Wasm32 1-Page (`64 KiB` RAM) MCU footprint (`-O2 --wasm-embedded --wasm-max-pages 1 --verify-ir`; `1` global, `0` imports, `0` EH tag, full 15-export ABI v1):**
  - **Matched full-kit 1-page comparison** (exact same 3-4 kit exports per module + fixed 1-page `min=1, max=1` linear memory vs [`c_fullkit.c`](c_fullkit.c) with `-Wl,-z,stack-size=4096 -Wl,--initial-memory=65536 -Wl,--max-memory=65536`):
    - `power_budget` (3 kit exports): Alien **`1,011 B`** raw (`612 B` gz9) vs Clang `-O3`/`-Oz` `293 B` (`259 B` gz9).
    - `dsp_signal` (3 kit exports): Alien **`1,130 B`** raw (`691 B` gz9) vs Clang `-O3` `357 B` (`275 B` gz9) / `-Oz` `218 B` (`197 B` gz9).
    - `interlock_fsm` (4 kit exports): Alien **`1,917 B`** raw (`1,054 B` gz9) vs Clang `-O3` `1,307 B` (`691 B` gz9) / `-Oz` `735 B` (`433 B` gz9).
    - `crc8_frame` (4 kit exports): Alien **`2,305 B`** raw (`771 B` gz9) vs Clang `-O3` `1,593 B` (`350 B` gz9) / `-Oz` `398 B` (`305 B` gz9).
  - **Matched per-kernel 1-page comparison** (timed kernel(s) only, both sides fixed 1-page `min=1, max=1`):
    - `power_budget` (`power_duty_limit` + `power_budget_admit`): Alien **`861 B`** raw (`557 B` gz9) vs Clang `-O3`/`-Oz` `213 B` (`212 B` gz9).
    - `interlock_fsm` (`interlock_step`): Alien **`882 B`** raw (`571 B` gz9) vs Clang `-O3`/`-Oz` `400 B` (`250 B` gz9).
    - `dsp_signal` (`dsp_ring_fold`): Alien **`919 B`** raw (`612 B` gz9) vs Clang `-O3` `282 B` (`225 B` gz9) / `-Oz` `143 B` (`149 B` gz9).
    - `crc8_frame` (`frame_pack_hdr` + `frame_verify_hdr`): Alien **`1,834 B`** raw (`627 B` gz9) vs Clang `-O3` `1,295 B` (`253 B` gz9) / `-Oz` `293 B` (`231 B` gz9).
  - **Footprint breakdown (Active WIP vs Clang `-O3`/`-Oz`):** Pure-scalar zero-memory `--wasm-embedded` modules shake `__wasm_rt_init`, `rt_wasm_reset_state`, `rt_wasm_leaf_cold`, and 8 dead globals (`-148` to `-309 B` vs pre-shaking builds, leaving `1` global `$g_leaf_err`) while preserving all 15 ABI-v1 runtime exports (`alien_abi_version() == 1`). Unlike unsafe C (which exports raw unchecked functions with zero ABI helpers or error text), each Alien module currently carries the 15 ABI-v1 export entries (~215 B), the 119 B 61-bit overflow diagnostic string, and per-export 61-bit range checks; further footprint reductions (such as an opt-in ABI-minimal MCU profile or size-tuned `-Oz`-style unroll heuristics) remain **Active WIP**. Combined 4-kernel [`c_kernels.c`](c_kernels.c) is `2,251 B` raw (`797 B` gz9) at `-O3` and `1,105 B` (`683 B` gz9) at `-Oz`.
- **Wasm32 live V8 throughput (`Node.js v24.19.0`, 7 rotated rounds; `3/4 #1` + `1` measured 61-bit/ABI boundary ceiling; SVG bars plot Alien `-O2` speed profile, with 1-page `--wasm-embedded` listed alongside):**
  - `wasm_dsp_ring_fold` (`#1`): Alien `-O2` **22.1 ms** (**1.31x** Clang `-O3` `28.9 ms`, **1.54x** Clang `-Oz` `34.0 ms`); 1-page `--wasm-embedded` **22.2 ms** (**1.31x** `-O3`, **1.54x** `-Oz`).
  - `wasm_crc8_pack_verify` (`#1`): Alien `-O2` **24.2 ms** (**1.24x** Clang `-O3` `30.1 ms`, **1.32x** Clang `-Oz` `31.9 ms`); 1-page `--wasm-embedded` **24.3 ms** (**1.24x** `-O3`, **1.31x** `-Oz`).
  - `wasm_interlock_step` (`#1`): Alien `-O2` **20.4 ms** (**1.04x** Clang `-O3` `21.3 ms`, **1.04x** Clang `-Oz` `21.3 ms`); 1-page `--wasm-embedded` **20.8 ms** (**1.02x** `-O3`, **1.03x** `-Oz`).
  - `wasm_power_duty_admit` (**measured 61-bit/ABI guard ceiling**): Alien `-O2` **10.3 ms** (`0.97x` Clang `-O3` `10.0 ms`, `0.97x` Clang `-Oz` `10.0 ms`); 1-page `--wasm-embedded` **10.3 ms** (`0.96x` `-O3`, `0.96x` `-Oz`).
    - Disassembly verification (`node --print-wasm-code`): V8 TurboFan compiles Alien's pair to `47 + 50 = 97` x86-64 instructions for `-O2` speed and `48 + 49 = 97` for 1-page `--wasm-embedded` (confirming the 5x signed 61-bit fixnum range checks, `$g_leaf_err` load/clear for `alien_last_error()`, both cold overflow trap blocks, and the scalar bodies are present) vs Clang `-O3`'s `30 + 25 = 55` unchecked x86-64 instructions. The end-to-end measured deltas are `+0.36 ns/pair` (`-O2` speed) and `+0.38 ns/pair` (1-page `--wasm-embedded`) across 2 JS-to-Wasm calls (the individual timing cost of the guards is not separately isolated); `bench_wasm.mjs` and `gen_charts.aln` both enforce the exact same row eligibility (`wasm_power_duty_admit`) and `<= 1.08x` slowdown gate so any larger regression is flagged as `WIP`.

## Reproduce

- Run the full native + Wasm32 benchmark suite and regenerate `bench/embedded/results.json` and the four Light/Dark SVGs:
  `./build/alien-run bench/embedded/run.aln`
- Verify the four SVG cards match `bench/embedded/results.json` with zero drift:
  `./build/alien-run bench/embedded/gen_charts.aln --root . --check`
- Verify all repository benchmark SVGs including the embedded cards:
  `./build/alien-run tools/scripts/update-bench-docs.aln --check`
