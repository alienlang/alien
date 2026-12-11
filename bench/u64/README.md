# Native Unboxed 64-Bit Wrapping Arithmetic (`u64` ALU) Benchmarks

Reproducible benchmark suite comparing Alien BEFORE (exact 61-bit fixnum split-limb emulation), Alien AFTER (native unboxed `u64` ALU), GCC C++20 `-O3`, and Clang C++20 `-O3` on six 64-bit workloads with bit-exact checksum verification.

## Files

- `bench/u64/u64_bench.aln`: Alien BEFORE (`fx` split-limb) and AFTER (`u64` unboxed) implementations, built-in `bytes-xxh64`, and the two-accumulator `(list lo hi)` exit-materialization loop.
- `bench/u64/u64_bench.cpp`: Work-equivalent C++20 reference (`-std=c++20 -O3`, `std::rotl`, `unsigned __int128`).
- `bench/u64/run.sh`: Interleaved ABBA benchmark runner with CPU pinning (`taskset`), warmup, raw sample recording, median/IQR statistics, host/toolchain metadata capture, and bit-exact checksum checks.
- `bench/u64/results.json`: Captured output from `bench/u64/run.sh`.
- `bench/u64/u64_alu_proofs.aln` & `bench/u64/U64AluProofs.lean`: Extracted `u64` functions and 16 kernel-checked Lean 4 theorems (`0 sorry`, `0 sorryAx`).

## Algorithm Provenance

- **SplitMix64**: Public-domain 64-bit bijective finalizer (Steele, Lea, Flood 2014).
- **TwangMix64**: Public-domain 64-bit integer hash mix (Thomas Wang).
- **MurmurHash64A**: Public-domain 64-bit block hash (Austin Appleby).
- **xxHash64**: Published xxHash64 4-lane stripe specification (Yann Collet, BSD-2-Clause).
- **128-bit multiply-accumulate**: Standard schoolbook 64x64->128 widening multiply-accumulate (`u64*`, `u64-mulhi`, `u64-add-carry`).

## How to Run

```bash
chmod +x bench/u64/run.sh
U64_BENCH_TRIALS=7 U64_BENCH_CORE=0 ./bench/u64/run.sh
```
