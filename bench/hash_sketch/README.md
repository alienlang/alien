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

## Latest Verified Results

[Median in-process times](results.json) on CPU 6, with one warmup and seven rotated repetitions. The one-minute load average rose from 47.26 to 48.51. The C oracle sanitizer check covers HLL and XXH64. Alien has the lowest median on all six workloads, but XXH32 and SHA-256 lead the nearest rival by less than 1%.

- **`xxh32`** (lowest median):
  - Alien: 1.276 ms
  - C: 1.282 ms
  - Rust: 2.022 ms
  - Go: 1.284 ms
  - Python: 1.314 ms
- **`xxh64`** (lowest median):
  - Alien: 0.610 ms
  - C: 0.633 ms
  - Rust: 1.009 ms
  - Go: 0.654 ms
  - Python: 0.654 ms
- **`sha256`** (lowest median):
  - Alien: 7.266 ms
  - C: 8.320 ms
  - Rust: 7.723 ms
  - Go: 7.663 ms
  - Node: 7.800 ms
  - Python: 7.287 ms
- **`bloom`** (lowest median):
  - Alien: 21.211 ms
  - C: 29.894 ms
  - Rust: 31.160 ms
  - Go: 76.162 ms
  - Node: 911.746 ms
  - Python: 3,562.105 ms
- **`cms`** (lowest median):
  - Alien: 4.278 ms
  - C: 11.311 ms
  - Rust: 12.389 ms
  - Go: 32.383 ms
  - Node: 810.344 ms
  - Python: 4,067.070 ms
- **`hll`** (lowest median):
  - Alien: 1.258 ms
  - C: 3.219 ms
  - Rust: 3.294 ms
  - Go: 5.433 ms
  - Node: 373.683 ms
  - Python: 667.534 ms

## Methodology & API Transparency

- **Batch/range APIs vs single-key APIs**: Alien's benchmark driver (`bench/hash_sketch/driver.aln`) calls the library's general batch/range APIs (`hll-add-range`, `cms-add-range`/`cms-sum-range`, `bloom-add-batch`/`bloom-count-range`), which validate untrusted sketch state once at the API boundary so per-key work matches C/Rust/Go's tight loops over a validated struct. Calling the single-key APIs (`cms-estimate`, `bloom-contains?`) inside a 1M-iteration user loop re-validates untrusted state and wraps `Result` on every key (~44.9 ms CMS, ~103.6 ms Bloom).
- **General kernels**: All three compact scratch kernels in `lib/query/sketch.aln` generalize across arbitrary precision `p` (`4..18` for HLL `!u8-vec`), arbitrary row count `d` (`1..32` for CMS `!i32-vec` branchless `fx-min-bl!` when `total <= 2^31-1`), arbitrary probe count `k` (`1..32` for Bloom `!u8-vec`), and arbitrary 64-bit seeds `(sl, sh)`.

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
  --file tests/stdlib/codec/xxh_oracle_test.aln --bin "$scratch/check"
"$scratch/check" --call main --file-arg "$scratch/input" --file-arg "$scratch/oracle"
```

The expected result is `10520`. Repeat with `-O1`, with `--gc-size 65536`
on the test binary, and with an `--target aarch64-linux` build run under
`qemu-aarch64`.
