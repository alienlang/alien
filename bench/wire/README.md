# Binary wire codec benchmark

Run from a Linux checkout with `build/alien` and `build/alien-run`. Choose one mostly idle logical CPU from `taskset -pc $$`, preferably with an idle SMT sibling. The runner pins every measured process to that CPU, rotates arm order every round, and does not overlap samples.

```sh
export PATH="$PWD/build:$PATH"
scratch=$(mktemp -d)
# Optional: use the same compiler for the before and after driver binaries.
mkdir "$scratch/reference"
git archive 27e0404e lib | tar -x -C "$scratch/reference"
build/alien --lib-dir "$scratch/reference/lib" --strict-types --caps io,fs -O2 \
  --file bench/wire/driver.aln --bin "$scratch/before"
./bench/wire/run.aln 0 "$scratch" "$scratch/before" 9
```

Replace `0` with the chosen CPU. Pass `-` instead of the reference executable to omit the before arm. Results go to a fresh `wire.*` subdirectory of `SCRATCH`. Run on an idle system for publication. The runner records the load average before and after sampling, all wall-time samples, and tool versions. No comparator imports anything beyond its language's standard library. Go module and toolchain downloads are disabled. Node and Python run via their direct binaries, not shell wrappers.

## Workloads

Each fixture describes 3,600 synthetic telemetry events with variable-length binary attachments and a mix of ASCII and multilingual route names. The fixture writer emits prescribed wire bytes without using the codecs under test.

- **`protobuf`:**
  - **Input bytes:** 2,944,595
  - **Operation:** Schema-guided decode and deterministic encode of a batch with nested messages, varints, signed zigzag, fixed32, fixed64, doubles and packed uint32 samples.
- **`msgpack`:**
  - **Input bytes:** 2,802,275
  - **Operation:** Decode and minimal re-encode an array of ordered RPC maps with nested arrays, integers, floats, booleans, nil, text and binary.
- **`cbor`:**
  - **Input bytes:** 2,822,831
  - **Operation:** Decode a tagged batch with indefinite arrays and maps, then emit Core Deterministic CBOR.
- **`cbor-det`:**
  - **Input bytes:** 2,815,632
  - **Operation:** Strict deterministic decode and re-encode of the canonical representation of that same batch.

Each arm materializes decoded scalars and container structure before emission. C, Rust and Go use compact preorder tapes, and Node and Python use trees. Blobs and UTF-8-validated text may borrow the input. The comparison codecs are intentionally **fixture-subset implementations**, not substitutes for full protocol libraries: for example, they require ordered, unique text keys, and the CBOR float subset is binary64 values that need all 64 bits. They do not implement all the compatibility and resource-limit checks performed by Alien's public codecs. The Proto arm is schema-guided for the declared benchmark fields; the reference arms do not parse or reflect on arbitrary `.proto` files.

MsgPack and CBOR emit outputs at or below 4 MiB directly into sized affine builders. Above that threshold they use borrowed fragments and one final concatenation: freezing a `strbuf` copies its storage, so a full-size builder would otherwise add a second payload-sized allocation near the 64 MiB cap.

Every arm must match the pinned full SHA-256 of the output before it is timed. The `cbor` input and output digests differ. The timed processes still materialize the entire output but check only a 64-byte sample, so neither full hashing nor writing multi-megabyte files dominates the timing. Reported wall, user+system CPU and peak RSS are process-level medians from the shared Linux `wait4` adapter. They include process startup, fixture read and any schema initialization. `ALLOC_BYTES` is an Alien GC counter collected in a separate invocation, not a comparable cross-runtime heap statistic. Missing allocation counters for other arms are intentional.

## Latest Verified Results (`bench/wire/results.json`, CPU 96, 9 Interleaved Reps, GCC 15.2.1, `rustc 1.99.1`, Go 1.27.3, Node v24.19.0, Python 3.12.15, Exact SHA-256 Parity)

Alien sweeps **4/4 (`#1` overall)** across all four wire formats on wall-time medians (all 24 arms `med/min <= 1.124`):

- **`protobuf` (`#1` overall):** Alien **5.17 ms** (**1.20x** faster than Rust `6.22 ms`, **1.33x** faster than C `6.88 ms`, **2.22x** faster than Go `11.48 ms`, beats Python `121.38 ms`, Node `139.02 ms`).
- **`msgpack` (`#1` overall):** Alien **4.76 ms** (**1.24x** faster than C `5.91 ms`, **1.28x** faster than Rust `6.08 ms`, **2.01x** faster than Go `9.55 ms`, beats Python `99.75 ms`, Node `161.87 ms`).
- **`cbor` (`#1` overall):** Alien **4.71 ms** (**1.19x** faster than C `5.62 ms`, **1.21x** faster than Rust `5.71 ms`, **1.97x** faster than Go `9.29 ms`, beats Python `110.46 ms`, Node `161.13 ms`).
- **`cbor-det` (`#1` overall):** Alien **5.03 ms** (**1.14x** faster than Rust `5.73 ms`, **1.15x** faster than C `5.78 ms`, **1.91x** faster than Go `9.59 ms`, beats Python `112.50 ms`, Node `157.64 ms`).

Set `ALIEN_OUT_JSON=bench/wire/results.json` or pass `--out-json bench/wire/results.json` to regenerate [`results.json`](results.json) directly from `./bench/wire/run.aln`.

## Byte-for-byte regression

The [differential corpus](../../tests/wire_diff_test.aln) emits exact Result diagnostics, decoded values and re-encoded bytes. It exercises 5,200 distinct framed inputs and their unframed variants per format, plus BigInt constructor cases. It includes short and overlong varints, malformed group ends, incompatible packing, UTF-8 boundaries, reserved tags, non-preferred float widths, indefinite CBOR, duplicate keys, and nesting and size caps.

Build the corpus twice with the same compiler and compare stdout, once with `--lib-dir "$scratch/reference/lib"` and once with `--lib-dir lib`:

```sh
build/alien --lib-dir lib --strict-types --caps io -O2 \
  --file tests/wire_diff_test.aln --bin "$scratch/diff-current"
"$scratch/diff-current" > "$scratch/current.out"
```

Repeat for `-O1`, `-O2`, each with `--gc-size 65536`, and `--target aarch64-linux -O2` (run the latter with `qemu-aarch64`). The corpus wrapper needs only `io` to print results; the actual library modules compile with `--caps none --strict-types`.
