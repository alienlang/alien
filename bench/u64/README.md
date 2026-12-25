# Native Unboxed 64-Bit Wrapping Arithmetic (`u64` ALU) Benchmarks and Verification Suite

Reproducible benchmark, cross-target parity (x86-64, AArch64, Wasm32, `alien-eval`), exact-integer oracle, Lean 4 formal proof, and fail-closed OSS hygiene suite for Native Unboxed `u64` ALU.

## Files

- `bench/u64/u64_bench.aln`: Alien BEFORE (`fx` split-limb) and AFTER (`u64` unboxed) implementations, built-in `bytes-xxh64`, and the two-accumulator `(list lo hi)` exit-materialization loop.
- `bench/u64/u64_bench.cpp`: Work-equivalent C++20 reference (`-std=c++20 -O3 -march=x86-64-v3` on x86-64 for matched AVX2, `std::rotl`, `unsigned __int128`).
- `bench/u64/run.aln`: Forward/reverse interleaved benchmark runner (`A,B,C` / `C,B,A`; `A,B,C,D` / `D,C,B,A` for `xxh64`) with CPU pinning (`taskset`), 1 warmup, `0.001 ms`-precision sample recording, median/IQR statistics computed directly from the stored samples, host/toolchain metadata capture, and bit-exact checksum checks. `BEFORE` runs separately (default `3` trials because split-limb takes `~2.8 s/trial`; set `U64_BENCH_BEFORE_TRIALS=7` for matched-N). `--out FILE` (or `U64_BENCH_OUT`) writes the report elsewhere, and `--summarize MS...` prints the statistics of the given samples.
- `bench/u64/results.json`: Captured output from `bench/u64/run.aln` with all summaries reproducible to `0.000 ms` from `samples_ms`.
- `bench/u64/u64_wasm_values.aln`: Pure (`--caps none`, zero `!try`) Wasm32-safe value parity corpus covering all 25 `u64` builtins, interop, loops, `eq` identity, GC raw pointer-pattern stress, and `apply`.
- `bench/u64/wasm32_parity.aln`: Parity check. Requires the same corpus output from x86-64 (`-O1`, `-O2`), AArch64 (`-O2`, when `qemu-aarch64` is installed), `alien-eval` and Wasm32 (`-O1`, `-O2`), native `i64.rotl` by 31 in the Wasm32 `-O2` module, a passing `alien-ir-verify --strict-unpriv` on x86-64 and AArch64, and the same diagnostic line from 7 trap fixtures in 4 modes: x86-64 (`-O2`), `alien-eval` and Wasm32 (`-O1`, `-O2`). Refuses Wasm32 modules whose WASI imports or `_start` have a wrong type. Needs Node (`NODE_BIN` names another executable). Exits 1 on the first failure.
- `bench/u64/u64_parity_checks.aln` and `bench/u64/u64_wasm_scan.aln`: Its pure (`--caps none`) parts: fixtures, verdicts, bridge replies, the instruction walk that counts rotates, and the check of the WASI function types.
- `bench/u64/wasm32_parity.mjs`: Bridge that runs one Wasm32 module on V8 and prints its exit status or trap and its output as JSON. It knows nothing about the corpus or the verdicts.
- `bench/u64/oracle_check.aln` and `bench/u64/oracle_check_core.aln`: Independent Pure-Alien arbitrary-precision exact-integer oracle (capability-free core `--caps none` + hardened runner) checking `tests/regress/codegen/u64_alu_test.expected`, live `bench/u64/u64_wasm_values.aln` execution, and all stored summaries, ratios, and checksums in `bench/u64/results.json`.
- `bench/u64/u64_alu_proofs.aln` & `bench/u64/U64AluProofs.lean`: Extracted `u64` functions and 16 kernel-checked Lean 4 theorems (`0 sorry`, `0 sorryAx`).
- `bench/u64/check_hygiene.aln`: Fail-closed OSS provenance and hygiene gate running `sync-doc-links.aln --check`, `check-test-hygiene.aln`, commit metadata/diff/template/fixture structural scans, and optional `OSS_HYGIENE_DENYLIST` pattern file checks; prints `IP_HITS=<N>` and exits nonzero when `N != 0`.

[`tests/regress/codegen/u64_wasm32_parity_test.aln`](../../tests/regress/codegen/u64_wasm32_parity_test.aln) plants a fault in every part of the parity check, and [`tests/u64/oracle_check_test.aln`](../../tests/u64/oracle_check_test.aln) covers the Pure-Alien oracle core and runner end to end.

## Algorithm Provenance

- **SplitMix64**: Public-domain 64-bit bijective finalizer (Steele, Lea, Flood 2014).
- **TwangMix64**: Public-domain 64-bit integer hash mix (Thomas Wang).
- **MurmurHash64A**: Public-domain 64-bit block hash (Austin Appleby).
- **xxHash64**: Published xxHash64 4-lane stripe specification (Yann Collet, BSD-2-Clause).
- **128-bit multiply-accumulate**: Standard schoolbook 64x64->128 widening multiply-accumulate (`u64*`, `u64-mulhi`, `u64-add-carry`).

## How to Run

```bash
./build/alien-run --lib-dir lib --lib-dir bench/u64 bench/u64/wasm32_parity.aln
./build/alien-run --lib-dir lib --lib-dir bench/u64 bench/u64/oracle_check.aln
./build/alien-run --lib-dir lib bench/u64/check_hygiene.aln origin/main
U64_BENCH_TRIALS=7 U64_BENCH_BEFORE_TRIALS=3 U64_BENCH_CORE=0 \
  ./build/alien-run --lib-dir lib bench/u64/run.aln
```
