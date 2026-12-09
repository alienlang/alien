# `examples/audio_rt/` - Real-Time Audio DSP Driver

`emit_kernel.aln` compiles any built-in Wave 1 `audio_rt` kernel through the pure compiler pipeline (`audio_rt.graph` -> `audio_rt.lower` -> `audio_rt.sched` / `check` / `bounds` / `work` / `guards` -> `audio_rt.emit_c11` + `audio_rt.cert_emit` + `audio_rt.cert`) and atomically emits four files into a trusted, non-symlink output directory:

1. `<stem>.c` - freestanding C11 translation unit implementing all 18 ABI entry points of `ext/audio_rt/adsp_abi.h` with `ADSP_HIDDEN` visibility and zero libc dependencies.
2. `<stem>.h` - matching C11 header declaring the 18 entry points.
3. `<stem>.cert.lean` - standalone self-contained Lean 4 certificate (shared model plus the kernel's `layout_ok`, `access_in_bounds`, and `work_bound` theorems and full `#print axioms` audit block), directly verifiable via `bench/verify/run_verify.aln --verify-acr-file`.
4. `<stem>.manifest.json` - written last via sibling temp file and atomic rename, recording ABI metadata (`fp_profile`, `layout_hash` as both quoted decimal and 16-digit hex, `slab_bytes`, `work_budget`) and per-artifact SHA-256 digests. Unfused variants use the `<prefix>_unfused` filename stem so fused and unfused bundles never overwrite each other.

Validation completes in memory before any file is written, and the CLI driver uses only `(!io !fs !fs-ro !try)` (zero subprocess execution).

## Usage

```sh
# List built-in Wave 1 kernels:
build/alien-run --lib-dir lib examples/audio_rt/emit_kernel.aln --list

# Emit the stereo 8-section biquad cascade (W1) into /tmp/out_w1:
build/alien-run --lib-dir lib examples/audio_rt/emit_kernel.aln biquad8 /tmp/out_w1 c11

# Verify the emitted standalone Lean 4 certificate directly:
build/alien-run --lib-dir lib bench/verify/run_verify.aln \
  --verify-acr-file /tmp/out_w1/adsp_w1_biquad8.cert.lean --lean "$(command -v lean)"

# Compile freestanding AArch64 object with the section 7.2 release flags
# (section 6.5 release object audits run via tests/audio_rt/c11_oracle_test.aln):
clang --target=aarch64-linux-gnu -std=c11 -O2 -ffreestanding -fno-builtin \
  -fno-math-errno -fno-fast-math -ffp-contract=off -fno-strict-aliasing \
  -fno-unwind-tables -fno-asynchronous-unwind-tables -fno-stack-protector \
  -ffixed-x18 -fvisibility=hidden -Iext/audio_rt \
  -c /tmp/out_w1/adsp_w1_biquad8.c -o /tmp/out_w1/adsp_w1_biquad8.o
```
