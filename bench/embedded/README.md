# Alien Embedded & Freestanding Safety-Critical Benchmarks

Single-source pure Alien reference modules (`examples/wasm_embedded/{dsp_signal,interlock_fsm,crc8_frame,power_budget}.aln`) benchmarked head-to-head against matched `C` (`clang -O3/-Oz`) and `Rust` (`#![no_std] -O3`) implementations across native freestanding x86-64 ELF64 (`--lib --freestanding`, `0` undefined libc/GC/pthread symbols), native freestanding AArch64 ELF64, and Wasm32 (both 1-page `64 KiB` MCU `--wasm-embedded --wasm-max-pages 1` and speed `-O2`).

<p align="center">
  <picture><source media="(prefers-color-scheme: dark)" srcset="../../docs/assets/bench/embedded-native-dark.svg"><source media="(prefers-color-scheme: light)" srcset="../../docs/assets/bench/embedded-native-light.svg"><img src="../../docs/assets/bench/embedded-native-light.svg" alt="Alien Freestanding Native x86-64 Throughput vs Clang -O3 and Rust no_std" width="390"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="../../docs/assets/bench/embedded-wasm-dark.svg"><source media="(prefers-color-scheme: light)" srcset="../../docs/assets/bench/embedded-wasm-light.svg"><img src="../../docs/assets/bench/embedded-wasm-light.svg" alt="Alien Wasm32 Embedded 1-Page MCU and V8 Throughput vs Clang" width="390"></picture>
</p>

## Headline Results (`bench/embedded/results.json`)

Measured on `7d26f33d6` across 7 interleaved ABBA rounds with bit-for-bit checksum parity verified on every round (`clang 23.1.3`, `rustc 1.99.1`, `Node.js v24.19.0`):

- **Native x86-64 `--lib --freestanding -O2` vs `clang -O3` and `rustc no_std -O3`:**
  - `dsp_ring_fold` (2,000 x 50k ring fold): Alien **113.1 ms** (`#1`: `1.07x` vs Clang 121.5 ms, `1.07x` vs Rust 121.1 ms).
  - `interlock_step` (20M FSM transitions): Alien **61.2 ms** (`#1`: `1.27x` vs Clang 77.8 ms, `1.27x` vs Rust 77.4 ms).
  - `crc8_pack_verify` (4M pack+verify pairs): Alien **203.4 ms** (`#1`: `1.09x` vs Clang 222.5 ms, `1.06x` vs Rust 215.2 ms).
  - `power_duty_admit` (10M duty+admit pairs): Alien **55.9 ms** vs Clang 36.4 ms / Rust 44.4 ms. Untagged `i64 -> i64` leaf specialization eliminates all `shl 3`/`sar 3`/`and -8` overhead and compiles `power_budget_admit` to Clang's branchless sign-bit-OR + `setcc` conjunction (`power_budget.o` `.text = 982 B`); `perf stat` (`4.68` IPC) confirms the remaining delta is the `18` instructions/pair (`8` in `power_duty_limit`, `10` in `power_budget_admit`) for the fail-closed 61-bit C-ABI range check across 5 arguments and linearizable `rt_lib_fs_guard` lifecycle check.
- **Freestanding native ELF64 object footprint (`0` undefined symbols, links with `-nostdlib -fno-builtin -static`):**
  - `dsp_signal`: x86-64 `.text = 1,054 B` (`undef = 0`), AArch64 `.text = 1,092 B` (`undef = 0`).
  - `interlock_fsm`: x86-64 `.text = 2,423 B` (`undef = 0`), AArch64 `.text = 2,388 B` (`undef = 0`).
  - `crc8_frame`: x86-64 `.text = 2,749 B` (`undef = 0`), AArch64 `.text = 2,440 B` (`undef = 0`).
  - `power_budget`: x86-64 `.text = 982 B` (`undef = 0`), AArch64 `.text = 1,068 B` (`undef = 0`).
- **Wasm32 1-Page (`64 KiB` RAM) MCU footprint (`--wasm-embedded --wasm-max-pages 1 --verify-ir`):**
  - `dsp_signal`: `3,659 B` raw (`1,927 B` gz9), `1` page (`64 KiB`), `0` imports, `0` EH tag.
  - `interlock_fsm`: `4,421 B` raw (`2,268 B` gz9), `1` page (`64 KiB`), `0` imports, `0` EH tag.
  - `crc8_frame`: `4,183 B` raw (`1,741 B` gz9), `1` page (`64 KiB`), `0` imports, `0` EH tag.
  - `power_budget`: `2,880 B` raw (`1,618 B` gz9), `1` page (`64 KiB`), `0` imports, `0` EH tag.
- **Wasm32 live V8 throughput (`Node.js v24.19.0`, Alien `-O2` and 1-page `--wasm-embedded --wasm-max-pages 1` vs Clang `wasm32 -O3 / -Oz`, full `1.00x` `Emb1p` parity across all 4 kernels):**
  - `wasm_dsp_ring_fold`: Alien **22.6 ms** (`#1`: `1.33x` vs Clang `-O3` 30.0 ms, `1.55x` vs Clang `-Oz` 35.1 ms; 1-page `--wasm-embedded` **22.6 ms**).
  - `wasm_crc8_pack_verify`: Alien **29.0 ms** (`#1`: `1.18x` vs Clang `-O3` 34.3 ms, `1.23x` vs Clang `-Oz` 35.7 ms; 1-page `--wasm-embedded` **28.5 ms**).
  - `wasm_interlock_step`: Alien **31.9 ms** (`0.93x` vs Clang `-O3` 29.8 ms / `-Oz` 29.6 ms; 1-page `--wasm-embedded` **32.4 ms**, `~1.1 ns/call` 61-bit FFI guard floor).
  - `wasm_power_duty_admit`: Alien **19.0 ms** (`0.81x` vs Clang `-O3` 15.3 ms / `-Oz` 15.2 ms; 1-page `--wasm-embedded` **19.4 ms**; zero-call inlined `29 B` body matches Clang `-O3` byte-for-byte with `~1.8 ns/call` 5-arg 61-bit FFI range check + `g_inited`/`g_act` guard).

## Reproduce

- Run the full native + Wasm32 benchmark suite and regenerate `bench/embedded/results.json` and the four Light/Dark SVGs:
  `./build/alien-run bench/embedded/run.aln`
- Verify the four SVG cards match `bench/embedded/results.json` with zero drift:
  `./build/alien-run bench/embedded/gen_charts.aln --root . --check`
- Verify all repository benchmark SVGs including the embedded cards:
  `./build/alien-run tools/scripts/update-bench-docs.aln --check`
