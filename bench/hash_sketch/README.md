# Checksums and streaming sketches

`run.aln` pins each worker to one Linux logical CPU, runs one warm-up and seven
rotated rounds, then reports median kernel milliseconds and Alien `ALLOC_BYTES`.
It SHA-256 verifies every arm's complete output against the independent C arm
on every trial. The runner makes no network calls.

- XXH32, XXH64 and SHA-256 process a deterministic 10 MiB byte string, preloaded
  before timing. The C and Python XXH arms use native xxHash; Node uses
  xxhash-wasm, including the input copy into its linear memory. SHA-256 uses
  each arm's dispatched implementation where available.
- Bloom, Count-Min and HLL each insert 1M seeded integer keys into two halves
  and merge them. Bloom and Count-Min query 1M keys, half of them previously
  inserted. HLL queries its final cardinality once. Verification covers the
  full bitset/counter table/register array and the query aggregate. C, Rust,
  Go, Node and Python are direct implementations of the same dense sketch
  math, without Alien's public API validation and HLL sparse startup. The
  references are useful throughput comparisons, not identical API workloads.
- File I/O and verification serialization are out of the timed interval.
  `ALLOC_BYTES` is measured separately and is process-wide, including input
  preparation, returned values and serialization.

## Run

Build `compiler tools` and put the repository's `build/` on `PATH`. Prerequisites
are `cc`, OpenSSL development headers, `taskset`, and the verbatim upstream
[xxHash v0.8.3 header](https://raw.githubusercontent.com/Cyan4973/xxHash/v0.8.3/xxhash.h)
(SHA-256 `17973c0dc49d9854ca26caa191f0e12f7a424b68858d9a78de3860d959d85e4b`).
Optional arms use Go, Cargo/Rust, `/usr/bin/node`, and `/usr/bin/python3`.
Fetch the Go dependencies with `go -C bench/hash_sketch/go_ref mod download`
and the Rust dependencies with
`cargo fetch --locked --manifest-path bench/hash_sketch/rust_ref/Cargo.toml`
before running. For interpreted XXH arms, install `xxhash-wasm@1.1.0` and
`xxhash==3.5.0`. Point `HASH_SKETCH_NODE_MODULE` at the installed Node package
if it is not under `node_modules/xxhash-wasm` in the working directory.

To compare against an earlier revision, use that revision's `lib/` with the
same driver and compiler so compiler and driver changes are not measured as
library speedups:

```sh
export PATH="$PWD/build:$PATH"
export HASH_SKETCH_XXHASH_DIR=/path/to/pinned-header-directory
./bench/hash_sketch/run.aln --cpu 80 --reps 7 --out-json bench/hash_sketch/results.json
```

Optional overrides: `ALIEN_CC` / `ALIEN_GCC`, `ALIEN_SANITIZER_CC`, `ALIEN_PYTHON_BIN`, `ALIEN_OUT_JSON`, `--against <driver>`. Choose an allowed, idle CPU on your host. Omit `--cpu` to use the first allowed CPU. Missing optional interpreters or XXH packages are printed as skips, not as results.

## Latest Verified Results (`bench/hash_sketch/results.json`, pinned 1-core CPU 32)

- **Hashing (10 MiB, exact SHA-256 parity vs C oracle):**
  - `xxh32`: Alien **1.825 ms** (#1, faster than Rust 1.826 ms, Go 1.827 ms, C 1.833 ms)
  - `xxh64`: Alien **0.918 ms** (tied #1 with Rust 0.918 ms; 1.36x faster than C 1.253 ms and 1.47x faster than Go 1.348 ms)
  - `sha256`: Alien **7.353 ms** (faster than Rust 7.742 ms, Node 7.820 ms, Go 7.887 ms, C OpenSSL 8.314 ms; tied with Python 7.350 ms)
- **Streaming sketches (1M inserts + merge + query/cardinality, exact full-state SHA-256 parity):**
  - `hll`: Alien **4.989 ms** (1.23x faster than Go 6.143 ms, 85.2x faster than Node 425.27 ms, 167x faster than Python 835.21 ms; vs C 3.504 ms, Rust 3.587 ms)
  - `cms`: Alien **25.949 ms** (1.32x faster than Go 34.359 ms, 34.6x faster than Node 898.02 ms, 184x faster than Python 4776.26 ms; vs C 14.507 ms, Rust 16.535 ms)
  - `bloom`: Alien **59.595 ms** (1.28x faster than Go 76.134 ms, 16.7x faster than Node 995.68 ms, 67.4x faster than Python 4018.58 ms; vs C 30.843 ms, Rust 33.181 ms)

## Open Compiler Optimization Opportunities (Active WIP)

- **Sketch trailing gaps (`bloom`, `cms`, `hll` vs C/Rust)**: `lib/sketch.aln` now runs L1D/L2-compact `!u8-vec`/`!i32-vec` scratch kernels, 4x-ILP HLL, pure-`u64` branchless CMS queries, and 3-then-4 MLP Bloom range queries (`bloom-count-range`, `cms-sum-range`), beating Go/Node/Python across all 3 sketches. Remaining gap vs C `-O3` / Rust comes from public-API `i64-vec` pack/unpack + full-state validation at API boundaries, HLL++ sparse-to-dense startup (`0.5 ms` per half), and per-store bounds/PWF checks in `bloom-keys7-u8-lo` and `cms-add3-i32-4x`. Compiler bounds-check elimination on non-monotonic bitset indices and register-pressure reduction for multi-accumulator `u64` loops are Active WIP.

## Independent checksum corpus

The same C oracle generates raw fixtures covering every length 0 through 512,
1023 through 1025, 65535 through 65537, 1 MiB, and 10,000 deterministic random
slices. It compares both whole-buffer functions, the zero-copy XXH32 range and
the XXH64 low word. Build and run the check from the repository root:

```sh
scratch=$(mktemp -d)
cc -O3 -Wall -Wextra -Werror -I"$HASH_SKETCH_XXHASH_DIR" \
  bench/hash_sketch/oracle.c -lcrypto -o "$scratch/oracle-c"
"$scratch/oracle-c" corpus "$scratch"
alien -O2 --strict-types --caps none --lib-dir lib \
  --file tests/xxh_oracle_test.aln --bin "$scratch/check"
"$scratch/check" --call main --file-arg "$scratch/input" --file-arg "$scratch/oracle"
```

The expected result is `10520`. Repeat with `-O1`, with `--gc-size 65536`
on the test binary, and with an `--target aarch64-linux` build run under
`qemu-aarch64`.
