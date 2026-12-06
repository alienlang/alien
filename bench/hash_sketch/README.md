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
before=$(alien-run -O2 --lib-dir /path/to/baseline/lib --build-only bench/hash_sketch/driver.aln)
./bench/hash_sketch/run.aln --cpu 2 --against "$before"
```

Choose an allowed, idle CPU on your host. Omit `--cpu` to use the first allowed
CPU, or `--against` to omit the comparison revision. Missing optional
interpreters or XXH packages are printed as skips, not as results.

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
  --file tests/exp_xxh_oracle_test.aln --bin "$scratch/check"
"$scratch/check" --call main --file-arg "$scratch/input" --file-arg "$scratch/oracle"
```

The expected result is `10520`. Repeat with `-O1`, with `--gc-size 65536`
on the test binary, and with an `--target aarch64-linux` build run under
`qemu-aarch64`.
