# Freestanding Embedded Safety-Critical Reference Kit (`--wasm-embedded`)

Four freestanding, zero-allocation, zero-GC embedded modules compiled from single-source pure Alien across Wasm32 (`--wasm-embedded --verify-ir`, `0` imports, no EH/SIMD/tail-call proposals, stripped debug names, `5.3–6.5 KiB` raw / `2.7–3.1 KiB` gzip-9), x86-64 ELF64 `--lib`, and AArch64 ELF64 `--lib`, with **zero-drift Lean 4 formal proofs** extracted directly via `build/alien-lean` across all four modules.

## Modules

- `dsp_signal.aln`: Fixed-point Q0 EMA smoothing filter (`dsp_ema_step`), 10k-sample ring-buffer fold (`dsp_ring_fold`), and sensor clamp (`dsp_clamp`). Extracted roots: `dsp-ema-step`, `dsp-clamp`.
- `interlock_fsm.aln`: 5-bit safety-critical hardware capability interlock FSM (`interlock_pack`, `interlock_step`, `interlock_is_safe`, `interlock_sweep_two`), formally proved bit-for-bit equivalent to `bench/verify/interlock/InterlockFsm.lean` across all 288 state/action transitions. Extracted roots: `interlock-pack`, `interlock-step`, `interlock-is-safe`.
- `crc8_frame.aln`: CRC-8/SMBUS (`poly = 0x07`) byte update (`crc8_byte`), 32-bit MCU frame header pack/verify (`frame_pack_hdr`, `frame_verify_hdr`) with universal single-bit flip detection across all 32 bit positions, and overflow-free fail-closed 32-slot sliding anti-replay window (`replay_window_accept`, bit `k` tracks `high-water - k`). Extracted roots: `crc8-byte`, `crc8-hdr24`, `frame-pack-hdr`, `frame-verify-hdr`, `replay-window-accept`.
- `power_budget.aln`: Fixed-point EWMA power integrator (`power_ewma_step`), universally monotonic thermal and peak-power duty-cycle limiter (`power_duty_limit`, hard fail-safe `0` cutoff at `>= 85 C` or `>= 3000 mW`), and overflow-free fail-closed budget admission gate (`power_budget_admit`). Extracted roots: `power-clamp`, `power-ewma-step`, `power-duty-limit`, `power-budget-admit`.

## Build and Verify

- Build a freestanding Wasm32 module with IR verification:
  `build/alien --target wasm32-unknown-unknown --lib -O2 --wasm-embedded --verify-ir --file examples/wasm_embedded/dsp_signal.aln --out-obj /tmp/dsp_signal.wasm`
- Run the 4-module Wasm32 build, size ratchet (`<= 6,200–6,800 B` raw / `<= 3,379 B` gzip-9), and live Node/V8 runtime audit:
  `build/alien-run --lib-dir lib tests/multi_target/wasm_embedded_example_test.aln`
- Run the hostile 64-bit boundary fuzz (host Linux native ELF `--lib` + Wasm32) and `--gc-max-heap` / `ALIEN_MAX_HEAP` fail-closed OOM security gate (Linux x86-64 and AArch64):
  `build/alien-run --lib-dir lib tests/multi_target/embedded_maturity_security_test.aln`
- Run the zero-drift `alien-lean` extraction check + Lean 4 kernel proof gate (24 public theorems across `InterlockFsm.lean` and `EmbeddedKitProofs.lean`, `-DwarningAsError=true` across all 7 modules, audited by `bench/verify/run_verify.aln --verify-acr-file`, `0 sorry`, strict standard axioms only) + SHA-256 tamper gate:
  `make verify-interlock`
