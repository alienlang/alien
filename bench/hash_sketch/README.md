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

## Latest Verified Results (`bench/hash_sketch/results.json`, pinned 1-core)

- **Hashing (10 MiB, exact SHA-256 parity vs C oracle):**
  - `xxh32`: Alien **1.826 ms** (tied #1 with C 1.826 ms; faster than Rust 1.831 ms, Go 1.832 ms, Python 1.845 ms)
  - `xxh64`: Alien **0.916 ms** (1.37x faster than C 1.255 ms and 1.44x faster than Go 1.318 ms; tied with Rust 0.914 ms)
  - `sha256`: Alien **7.334 ms** (faster than Rust 7.734 ms, Node 7.810 ms, Go 7.838 ms, C OpenSSL 8.261 ms; Python 7.322 ms)
- **Streaming sketches (1M inserts + merge + query/cardinality, exact full-state SHA-256 parity):**
  - `hll`: Alien **6.893 ms** (vs C 3.525 ms, Rust 3.613 ms, Go 6.196 ms, Node 427.44 ms, Python 830.86 ms)
  - `cms`: Alien **44.855 ms** (vs C 14.554 ms, Rust 16.469 ms, Go 34.230 ms, Node 895.07 ms, Python 4762.79 ms)
  - `bloom`: Alien **103.592 ms** (vs C 30.939 ms, Rust 33.258 ms, Go 76.297 ms, Node 991.71 ms, Python 4026.11 ms)

## Open Compiler Optimization Opportunities (Active WIP)

- **Sketch trailing gaps (`bloom`, `cms`, `hll` vs C/Rust/Go)**: Alien's public sketch API validates the untrusted header/bounds on every individual query call across 1M queries, runs HLL sparse-to-dense startup conversion, and stores Bloom words in 8-byte `i64-vec` lanes (doubling working set above the 1 MiB L2 cache on Genoa). Inter-procedural header-check hoisting and narrow packed bitset/u32-counter vector support are Active WIP.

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
