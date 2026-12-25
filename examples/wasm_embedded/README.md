# Freestanding Embedded Safety-Critical Reference Kit (`--wasm-embedded`)

Four freestanding, zero-allocation, zero-GC embedded modules compiled from single-source pure Alien across Wasm32 (`--wasm-embedded --wasm-max-pages 1 --verify-ir`: `1` page / `64 KiB` RAM, `0` imports, no EH/SIMD/tail-call proposals, stripped debug names, `840-1,347 B` raw at `-Os` / `1,003-2,277 B` at `-O2` with full 15-export ABI v1, or `282-789 B` full-kit / `166-366 B` per-kernel with `-Os --wasm-minimal-abi`, `0` globals, `0` data segments), freestanding native x86-64 ELF64 (`--lib --freestanding`, `966-2,766 B` `.text`, `0` undefined symbols, links with `-nostdlib -static`), and freestanding native AArch64 ELF64 (`--lib --freestanding`, `916-2,164 B` `.text`, `0` undefined symbols), with **zero-drift Lean 4 formal proofs** extracted directly via `build/alien-lean` across all four modules. See [`bench/embedded/README.md`](../../bench/embedded/README.md) for live native (`clang -O3` / `rustc no_std`) and Wasm32 V8 benchmarks.

<p align="center">
  <picture><source media="(prefers-color-scheme: dark)" srcset="../../docs/assets/bench/embedded/embedded-native-dark.svg"><source media="(prefers-color-scheme: light)" srcset="../../docs/assets/bench/embedded/embedded-native-light.svg"><img src="../../docs/assets/bench/embedded/embedded-native-light.svg" alt="Alien Freestanding Native x86-64 Throughput" width="390"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="../../docs/assets/bench/embedded/embedded-wasm-dark.svg"><source media="(prefers-color-scheme: light)" srcset="../../docs/assets/bench/embedded/embedded-wasm-light.svg"><img src="../../docs/assets/bench/embedded/embedded-wasm-light.svg" alt="Alien Wasm32 Embedded 1-Page MCU and V8 Throughput" width="390"></picture>
</p>

## Modules

- `dsp_signal.aln`: Fixed-point Q0 EMA smoothing filter (`dsp_ema_step`), 10k-sample ring-buffer fold (`dsp_ring_fold`), and sensor clamp (`dsp_clamp`). Extracted roots: `dsp-ema-step`, `dsp-clamp`.
- `interlock_fsm.aln`: 5-bit safety-critical hardware capability interlock FSM (`interlock_pack`, `interlock_step`, `interlock_is_safe`, `interlock_sweep_two`), formally proved bit-for-bit equivalent to `bench/verify/interlock/InterlockFsm.lean` across all 288 state/action transitions. Extracted roots: `interlock-pack`, `interlock-step`, `interlock-is-safe`.
- `crc8_frame.aln`: CRC-8/SMBUS (`poly = 0x07`) byte update (`crc8_byte`), 32-bit MCU frame header pack/verify (`frame_pack_hdr`, `frame_verify_hdr`) with universal single-bit flip detection across all 32 bit positions, and overflow-free fail-closed 32-slot sliding anti-replay window (`replay_window_accept`, bit `k` tracks `high-water - k`). Extracted roots: `crc8-byte`, `crc8-hdr24`, `frame-pack-hdr`, `frame-verify-hdr`, `replay-window-accept`.
- `power_budget.aln`: Fixed-point EWMA power integrator (`power_ewma_step`), universally monotonic thermal and peak-power duty-cycle limiter (`power_duty_limit`, hard fail-safe `0` cutoff at `>= 85 C` or `>= 3000 mW`), and overflow-free fail-closed budget admission gate (`power_budget_admit`). Extracted roots: `power-clamp`, `power-ewma-step`, `power-duty-limit`, `power-budget-admit`.

## Build and Verify

- Build a 1-page (`64 KiB` RAM) freestanding Wasm32 module with IR verification:
  `build/alien --target wasm32-unknown-unknown --lib -O2 --wasm-embedded --wasm-max-pages 1 --verify-ir --file examples/wasm_embedded/dsp_signal.aln --out-obj /tmp/dsp_signal.wasm`
- Build a 0-global, 0-data minimal-ABI 1-page Wasm32 module (`282 B` raw / `231 B` gz9 for `dsp_signal`):
  `build/alien --target wasm32-unknown-unknown --lib -Os --wasm-embedded --wasm-minimal-abi --wasm-max-pages 1 --verify-ir --file examples/wasm_embedded/dsp_signal.aln --out-obj /tmp/dsp_signal_min.wasm`
- Build a zero-libc, zero-GC freestanding native ELF64 object (`0` undefined symbols, `-nostdlib` linkable) for x86-64 or AArch64:
  `build/alien --target x86-64-linux --lib --freestanding -O2 --file examples/wasm_embedded/dsp_signal.aln --out-obj /tmp/dsp_signal.o`
- Run the 4-module Wasm32 1-page build, smoke size caps (`<= 1,050-2,350 B` ABI-v1; `<= 320-850 B` minimal-ABI), and live Node/V8 runtime audit:
  `build/alien-run --lib-dir lib tests/multi_target/wasm32/wasm_embedded_example_test.aln`
- Run the tighter 1-page MCU size diet ratchet (`<= 1,060-2,360 B` raw / `<= 670-1,100 B` gzip-9), ABI-v1 export, and `retguard` recovery suite:
  `build/alien-run --lib-dir lib --lib-dir tests/multi_target tests/multi_target/wasm32/wasm32_lib_mcu_size_diet_test.aln`
- Run the freestanding native ELF64 (`x86-64-linux` + `aarch64-linux` bare-metal `-nostdlib -static`, `qemu-aarch64`, negative fail-closed rejections, and AIR-L optimizer) suite:
  `build/alien-run --lib-dir lib --lib-dir tests/multi_target tests/multi_target/freestanding/freestanding_lib_and_air_opt_test.aln`
- Run the hostile 64-bit boundary fuzz (host Linux native ELF `--lib` + Wasm32) and `--gc-max-heap` / `ALIEN_MAX_HEAP` fail-closed OOM security gate (Linux x86-64 and AArch64):
  `build/alien-run --lib-dir lib tests/multi_target/wasm32/embedded_maturity_security_test.aln`
- Run the [Wasm32 benchmark](../../bench/embedded/README.md#wasm32-benchmark)'s regression suite (exact results of every export, report parity on Node and Bun, planted faults):
  `build/alien-run --lib-dir lib tests/multi_target/embedded_bench_wasm_test.aln`
- Run the zero-drift `alien-lean` extraction check + Lean 4 kernel proof gate (24 public theorems across `InterlockFsm.lean` and `EmbeddedKitProofs.lean`, `-DwarningAsError=true` across all 7 modules, audited by `bench/verify/run_verify.aln --verify-acr-file`, `0 sorry`, strict standard axioms only) + SHA-256 tamper gate:
  `make verify-interlock`
