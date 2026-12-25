# `examples/audio_rt/` - Real-Time Audio DSP Driver

`emit_kernel.aln` compiles any built-in Wave 1 `audio_rt` kernel through the pure compiler pipeline (`audio_rt.graph` -> `audio_rt.lower` -> `audio_rt.sched` / `check` / `bounds` / `work` / `guards` -> `audio_rt.emit_c11` or `audio_rt.emit_wasm` + `audio_rt.wasm_audit` + `audio_rt.cert_emit` + `audio_rt.cert`) and atomically emits four files into a trusted, non-symlink output directory:

For target `c11`:
1. `<stem>.c` - freestanding C11 translation unit implementing all 18 ABI entry points of `ext/audio_rt/adsp_abi.h` with `ADSP_HIDDEN` visibility and zero libc dependencies.
2. `<stem>.h` - matching C11 header declaring the 18 entry points.
3. `<stem>.cert.lean` - standalone self-contained Lean 4 certificate (shared model plus the kernel's `layout_ok`, `access_in_bounds`, and `work_bound` theorems and full `#print axioms` audit block), directly verifiable via `bench/verify/run_verify.aln --verify-acr-file`.
4. `<stem>.manifest.json` - written last via sibling temp file and atomic rename, recording ABI metadata (`fp_profile`, `layout_hash` as both quoted decimal and 16-digit hex, `slab_bytes`, `work_budget`) and per-artifact SHA-256 digests. Unfused variants use the `<prefix>_unfused` filename stem so fused and unfused bundles never overwrite each other.

For target `wasm` (unfused profile only; every emitted binary is decoded and verified by `audio_rt.wasm_audit` against all section 6.5 object rules and decoded section 6.6 static/pointer/base access permissions, exclusive shared header atomics, top-level release ordering, division-guard dominance, and loop-exit CFG invariants; full IR-to-object per-site tagging, dynamic index-grammar bound recomputation, loop-bound matching, release-store source checks, and `event_stage`-before-`cons` ordering remain follow-up section 6.6 hardening):
1. `<stem>.unshared.wasm` - direct `wasm32` SIMD128 module with fixed `ArrayBuffer` memory (`min == max` pages, zero imports/tables/calls).
2. `<stem>.shared.wasm` - direct `wasm32` SIMD128 + Threads module with fixed `SharedArrayBuffer` memory and atomic header words.
3. `<stem>.cert.lean` - standalone self-contained Lean 4 certificate.
4. `<stem>.wasm.manifest.json` - written last (`adsp-wasm32-bundle-v1`), recording `wasm_pages`, `slab_offset`, `header_offsets`, `wasm_offsets` (`mailbox`, `ring`, `io_in`, `io_out`, `table_stage`, `bank_stage`), bank logical-to-physical metadata, and per-artifact SHA-256 digests.

For target `a64` (fused profile only; every emitted ELF64 and Mach-O relocatable object is independently decoded and verified by `audio_rt.a64_audit` against all section 6.5 object rules and decoded section 6.6 CFG, dominator, loop-nest, AAPCS64 frame, NZCV flag, interval-dataflow, ring-protocol, and access invariants):
1. `<stem>.android.arm64.o` - freestanding AArch64 ELF64 (`ET_REL`) object for Android API 29+.
2. `<stem>.macos.arm64.o` - freestanding `arm64` Mach-O (`MH_OBJECT`) object for macOS 14+.
3. `<stem>.ios.arm64.o` - freestanding `arm64` Mach-O (`MH_OBJECT`) object for iOS 17+.
4. `<stem>.iossim.arm64.o` - freestanding `arm64` Mach-O (`MH_OBJECT`) object for iOS 17+ Simulator.
5. `<stem>.h` - matching C ABI header declaring all 18 entry points.
6. `<stem>.cert.lean` - standalone self-contained Lean 4 certificate.
7. `<stem>.a64.manifest.json` - written last (`adsp-a64-bundle-v1`) binding all 6 artifacts by SHA-256.

Validation completes in memory before any file is written, and the CLI driver uses only `(!io !fs !fs-ro !try)` (zero subprocess execution).

## Usage

```sh
# List built-in Wave 1 kernels:
build/alien-run --lib-dir lib examples/audio_rt/emit_kernel.aln --list

# Emit the stereo 8-section biquad cascade (W1) for C11 into /tmp/out_w1:
build/alien-run --lib-dir lib examples/audio_rt/emit_kernel.aln biquad8 /tmp/out_w1 c11

# Emit the audited wasm32 SIMD128 bundle (unshared + shared + cert + manifest) for unfused W1:
build/alien-run --lib-dir lib examples/audio_rt/emit_kernel.aln biquad8_unfused /tmp/out_w1_wasm wasm

# Emit the audited direct AArch64 NEON bundle (ELF64 + 3 Mach-O + header + cert + manifest) for fused W1:
build/alien-run --lib-dir lib examples/audio_rt/emit_kernel.aln biquad8 /tmp/out_w1_a64 a64

# Verify the emitted standalone Lean 4 certificate directly:
build/alien-run --lib-dir lib bench/verify/run_verify.aln \
  --verify-acr-file /tmp/out_w1/adsp_w1_biquad8.cert.lean --lean "$(command -v lean)"

# Compile freestanding AArch64 object with the section 7.2 release flags
# (section 6.5 release object audits run via tests/audio_rt/compiler/c11_oracle_test.aln):
clang --target=aarch64-linux-gnu -std=c11 -O2 -ffreestanding -fno-builtin \
  -fno-math-errno -fno-fast-math -ffp-contract=off -fno-strict-aliasing \
  -fno-unwind-tables -fno-asynchronous-unwind-tables -fno-stack-protector \
  -ffixed-x18 -fvisibility=hidden -Iext/audio_rt \
  -c /tmp/out_w1/adsp_w1_biquad8.c -o /tmp/out_w1/adsp_w1_biquad8.o
```
