# Alien Embedded & Freestanding Safety-Critical Benchmarks

Single-source pure Alien reference modules (`examples/wasm_embedded/{dsp_signal,interlock_fsm,crc8_frame,power_budget}.aln`) benchmarked head-to-head against matched `C` (`clang -O3/-Oz`) and `Rust` (`#![no_std] -O3`) implementations across native freestanding x86-64 ELF64 (`--lib --freestanding`, `0` undefined libc/GC/pthread symbols), native freestanding AArch64 ELF64, and Wasm32 (both 1-page `64 KiB` MCU `--wasm-embedded --wasm-max-pages 1` and speed `-O2`).

<p align="center">
  <picture><source media="(prefers-color-scheme: dark)" srcset="../../docs/assets/bench/embedded-native-dark.svg"><source media="(prefers-color-scheme: light)" srcset="../../docs/assets/bench/embedded-native-light.svg"><img src="../../docs/assets/bench/embedded-native-light.svg" alt="Alien Freestanding Native x86-64 Throughput vs Clang -O3 and Rust no_std" width="390"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="../../docs/assets/bench/embedded-wasm-dark.svg"><source media="(prefers-color-scheme: light)" srcset="../../docs/assets/bench/embedded-wasm-light.svg"><img src="../../docs/assets/bench/embedded-wasm-light.svg" alt="Alien Wasm32 Embedded 1-Page MCU and V8 Throughput vs Clang" width="390"></picture>
</p>

## Headline Results (`bench/embedded/results.json`)

Measured across 7 interleaved ABBA rounds with bit-for-bit checksum parity verified on every round (`CV <= 1.5%`, `clang 23.1.3`, `rustc 1.99.1`, `Node.js v24.19.0`):

- **Native x86-64 `--lib --freestanding -O2` vs `clang -O3` and `rustc no_std -O3`:**
  - `dsp_ring_fold` (2,000 x 50k ring fold): Alien **112.2 ms** (`1.08x` vs Clang 120.7 ms, `1.08x` vs Rust 120.8 ms).
  - `interlock_step` (20M FSM transitions): Alien **71.2 ms** (`1.10x` vs Clang 78.0 ms, `0.99x` parity with Rust 70.8 ms).
  - `crc8_pack_verify` (4M pack+verify pairs): Alien **200.8 ms** (`1.09x` vs Clang 219.2 ms, `1.04x` vs Rust 209.0 ms).
  - `power_duty_admit` (10M duty+admit pairs): Alien **59.7 ms** vs Clang 36.5 ms / Rust 44.0 ms. Both exported functions compile to branchless straight-line `cmov` bodies; the `~1.1 ns/call` delta is the fail-closed 61-bit C-ABI range check across 5 arguments per pair plus the linearizable atomic lifecycle guard.
- **Freestanding native ELF64 object footprint (`0` undefined symbols, links with `-nostdlib -fno-builtin -static`):**
  - `dsp_signal`: x86-64 `.text = 1,089 B` (`undef = 0`), AArch64 `.text = 1,104 B` (`undef = 0`).
  - `interlock_fsm`: x86-64 `.text = 3,123 B` (`undef = 0`), AArch64 `.text = 2,952 B` (`undef = 0`).
  - `crc8_frame`: x86-64 `.text = 2,758 B` (`undef = 0`), AArch64 `.text = 2,664 B` (`undef = 0`).
  - `power_budget`: x86-64 `.text = 1,026 B` (`undef = 0`), AArch64 `.text = 1,136 B` (`undef = 0`).
- **Wasm32 1-Page (`64 KiB` RAM) MCU footprint (`--wasm-embedded --wasm-max-pages 1 --verify-ir`):**
  - `dsp_signal`: `3,728 B` raw (`1,887 B` gz9), `1` page (`64 KiB`), `0` imports, `0` EH tag.
  - `interlock_fsm`: `4,597 B` raw (`2,179 B` gz9), `1` page (`64 KiB`), `0` imports, `0` EH tag.
  - `crc8_frame`: `4,045 B` raw (`1,909 B` gz9), `1` page (`64 KiB`), `0` imports, `0` EH tag.
  - `power_budget`: `3,693 B` raw (`1,861 B` gz9), `1` page (`64 KiB`), `0` imports, `0` EH tag.
- **Wasm32 live V8 throughput (`Node.js v24.19.0`, Alien `-O2 --wasm-no-eh --wasm-no-simd --wasm-no-tail-call --wasm-strip` vs Clang `wasm32 -O3 / -Oz`):**
  - `wasm_dsp_ring_fold`: Alien **22.4 ms** (`1.31x` vs Clang `-O3` 29.3 ms, `1.55x` vs Clang `-Oz` 34.8 ms; 1-page `--wasm-embedded` **22.5 ms**).
  - `wasm_crc8_pack_verify`: Alien **29.1 ms** (`1.13x` vs Clang `-O3` 32.9 ms, `1.17x` vs Clang `-Oz` 34.0 ms).
  - `wasm_interlock_step`: Alien **37.6 ms** vs Clang `-O3` 28.7 ms (`~4.4 ns/call` for 61-bit FFI range checking and activation guard).
  - `wasm_power_duty_admit`: Alien **21.1 ms** vs Clang `-O3` 14.6 ms (`~3.3 ns/call` for 5-arg 61-bit FFI range checking and activation guard).

## Reproduce

- Run the full native + Wasm32 benchmark suite and regenerate `bench/embedded/results.json` and the four Light/Dark SVGs:
  `./build/alien-run bench/embedded/run.aln`
- Verify the four SVG cards match `bench/embedded/results.json` with zero drift:
  `./build/alien-run bench/embedded/gen_charts.aln --root . --check`
- Verify all repository benchmark SVGs including the embedded cards:
  `./build/alien-run tools/scripts/update-bench-docs.aln --check`
