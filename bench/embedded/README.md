# Alien Embedded & Freestanding Safety-Critical Benchmarks

Single-source pure Alien reference modules (`examples/wasm_embedded/{dsp_signal,interlock_fsm,crc8_frame,power_budget}.aln`) benchmarked head-to-head against matched `C` (`clang -O3/-Oz`) and `Rust` (`#![no_std] -O3`) implementations across native freestanding x86-64 ELF64 (`--lib --freestanding`, `0` undefined libc/GC/pthread symbols), native freestanding AArch64 ELF64, and Wasm32 (both 1-page `64 KiB` MCU `--wasm-embedded --wasm-max-pages 1` and speed `-O2`).

<p align="center">
  <picture><source media="(prefers-color-scheme: dark)" srcset="../../docs/assets/bench/embedded-native-dark.svg"><source media="(prefers-color-scheme: light)" srcset="../../docs/assets/bench/embedded-native-light.svg"><img src="../../docs/assets/bench/embedded-native-light.svg" alt="Alien Freestanding Native x86-64 Throughput vs Clang -O3 and Rust no_std" width="390"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="../../docs/assets/bench/embedded-wasm-dark.svg"><source media="(prefers-color-scheme: light)" srcset="../../docs/assets/bench/embedded-wasm-light.svg"><img src="../../docs/assets/bench/embedded-wasm-light.svg" alt="Alien Wasm32 Embedded 1-Page MCU and V8 Throughput vs Clang" width="390"></picture>
</p>

## Headline Results (`bench/embedded/results.json`)

Measured across 7 rotated rounds with bit-for-bit checksum parity verified on every round (`clang 23.1.3`, `rustc 1.99.1`, `Node.js v24.19.0`):

- **Native x86-64 `--lib --freestanding -O2` vs `clang -O3` and `rustc no_std -O3` (`4/4 #1`):**
  - `dsp_ring_fold` (2,000 x 50k ring fold): Alien **110.0 ms** (`#1`: **1.08x** Clang `118.7 ms`, **1.08x** Rust `118.8 ms`).
  - `interlock_step` (20M FSM transitions): Alien **43.8 ms** (`#1`: **1.15x** Clang `50.3 ms`, **1.16x** Rust `50.8 ms`).
  - `crc8_pack_verify` (4M pack+verify pairs): Alien **182.5 ms** (`#1`: **1.16x** Clang `212.5 ms`, **1.14x** Rust `208.8 ms`).
  - `power_duty_admit` (10M duty+admit pairs): Alien **31.4 ms** (`#1`: **1.04x** Clang `32.5 ms`, **1.37x** Rust `43.0 ms`; `.text = 966 B`).
- **Freestanding native ELF64 object footprint (`0` undefined symbols, links with `-nostdlib -fno-builtin -static`):**
  - `dsp_signal`: x86-64 `.text = 1,093 B` (`undef = 0`), AArch64 `.text = 952 B` (`undef = 0`).
  - `interlock_fsm`: x86-64 `.text = 2,211 B` (`undef = 0`), AArch64 `.text = 1,848 B` (`undef = 0`).
  - `crc8_frame`: x86-64 `.text = 2,782 B` (`undef = 0`), AArch64 `.text = 2,164 B` (`undef = 0`).
  - `power_budget`: x86-64 `.text = 966 B` (`undef = 0`), AArch64 `.text = 916 B` (`undef = 0`).
- **Wasm32 1-Page (`64 KiB` RAM) MCU footprint (`--wasm-embedded --wasm-max-pages 1 --verify-ir`; WIP vs benchmark-only per-kernel Clang `-O3`/`-Oz` baselines):**
  - `dsp_signal`: Alien `1,292 B` raw (`801 B` gz9) vs benchmark-only Clang `-O3` `272 B` (`218 B` gz9) / `-Oz` `133 B` (`141 B` gz9); `1` page (`64 KiB`), `0` imports, `0` EH tag.
  - `interlock_fsm`: Alien `2,224 B` raw (`1,269 B` gz9) vs benchmark-only Clang `-O3`/`-Oz` `390 B` (`240 B` gz9); `1` page (`64 KiB`), `0` imports, `0` EH tag.
  - `crc8_frame`: Alien `2,448 B` raw (`883 B` gz9) vs benchmark-only Clang `-O3` `1,285 B` (`245 B` gz9) / `-Oz` `283 B` (`224 B` gz9); `1` page (`64 KiB`), `0` imports, `0` EH tag.
  - `power_budget`: Alien `1,171 B` raw (`721 B` gz9) vs benchmark-only Clang `-O3`/`-Oz` `203 B` (`198 B` gz9); `1` page (`64 KiB`), `0` imports, `0` EH tag.
  - Scope disclosure: these Clang figures are not ABI-matched. Each benchmark-only Clang module exports only its timed benchmark kernel(s) plus growable linear `memory`, whereas each Alien `--lib --wasm-embedded --wasm-max-pages 1` module also exports full kit functions (state packing, safety checks, exhaustive sweeps), Alien's `--lib` lifecycle/error ABI, and a fixed 1-page memory cap. For context, the combined 4-kernel `c_kernels.c` module builds to `2,364 B` raw (`841 B` gz9) at `-O3` and `1,218 B` raw (`733 B` gz9) at `-Oz`; reducing Alien's Wasm32 footprint toward Clang `-Oz` remains **WIP (optimization in progress)**.
- **Wasm32 live V8 throughput (`Node.js v24.19.0`, 7 rotated rounds; SVG bars show Alien `-O2` speed profile, with 1-page `--wasm-embedded` listed alongside):**
  - `wasm_dsp_ring_fold` (`#1`): Alien `-O2` **22.5 ms** (**1.29x** Clang `-O3` `29.1 ms`, **1.52x** Clang `-Oz` `34.1 ms`); 1-page `--wasm-embedded` **22.5 ms** (**1.29x** `-O3`, **1.52x** `-Oz`).
  - `wasm_crc8_pack_verify` (`#1`): Alien `-O2` **25.0 ms** (**1.25x** Clang `-O3` `31.2 ms`, **1.31x** Clang `-Oz` `32.8 ms`); 1-page `--wasm-embedded` **24.6 ms** (**1.27x** `-O3`, **1.33x** `-Oz`).
  - `wasm_interlock_step` (**WIP, optimization in progress**): Alien `-O2` **22.2 ms** (**0.964x** Clang `-O3` `21.4 ms`, **0.968x** Clang `-Oz` `21.5 ms`); 1-page `--wasm-embedded` **21.9 ms** (**0.975x** `-O3`, **0.979x** `-Oz`).
  - `wasm_power_duty_admit` (**WIP, optimization in progress**): Alien `-O2` **12.1 ms** (**0.963x** Clang `-O3` `11.6 ms`, **0.957x** Clang `-Oz` `11.6 ms`); 1-page `--wasm-embedded` **12.0 ms** (**0.969x** `-O3`, **0.963x** `-Oz`).

## Reproduce

- Run the full native + Wasm32 benchmark suite and regenerate `bench/embedded/results.json` and the four Light/Dark SVGs:
  `./build/alien-run bench/embedded/run.aln`
- Verify the four SVG cards match `bench/embedded/results.json` with zero drift:
  `./build/alien-run bench/embedded/gen_charts.aln --root . --check`
- Verify all repository benchmark SVGs including the embedded cards:
  `./build/alien-run tools/scripts/update-bench-docs.aln --check`
