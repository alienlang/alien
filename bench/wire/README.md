# Binary wire codec benchmark

Run from a Linux checkout with `build/alien` and `build/alien-run`. Choose one mostly idle logical CPU from `taskset -pc $$`, preferably with an idle SMT sibling. The runner pins every measured process to that CPU, rotates arm order every round, and does not overlap samples.

```sh
(
  set -eu
  export PATH="$PWD/build:$PATH"
  scratch=$(mktemp -d)
  # Optional: build the before arm from a reference revision's own lib/ and driver with the same compiler.
  ref=<reference revision>
  ref_dir=$(mktemp -d "$scratch/reference.XXXXXX")
  ref_tar=$(mktemp "$scratch/ref-tar.XXXXXX")
  git archive "$ref" lib bench/wire/driver.aln > "$ref_tar"
  tar -xf "$ref_tar" -C "$ref_dir"
  build/alien --lib-dir "$ref_dir/lib" --strict-types --caps io,fs -O2 \
    --file "$ref_dir/bench/wire/driver.aln" --bin "$scratch/before"
  ./bench/wire/run.aln 0 "$scratch" "$scratch/before" 9
)
```

Replace `0` with the chosen CPU. To omit the before arm, drop the `ref` through `build/alien` lines and pass `-` instead of `"$scratch/before"`. The reference revision must have `bench/wire/driver.aln` and a `lib/` that the current compiler still builds. Its driver imports the codecs under the module names of its own `lib/` (flat before Wave 3J, `data.<mod>` after it), so never pair this driver with an older `lib/`. Results go to a fresh `wire.*` subdirectory of `SCRATCH`. Run on an idle system for publication. The runner records the load average before and after sampling, all wall-time samples, and tool versions. No comparator imports anything beyond its language's standard library. Go module and toolchain downloads are disabled. Node and Python run via their direct binaries, not shell wrappers.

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

## Recorded results

- **Run:**
  - [Median wall times and raw samples](results.json), CPU 22, 11 rounds.
  - Compiler tools built at [`b64d66d1927`](https://github.com/alienlang/alien/commit/b64d66d19270f259223b36dd0ad72f732b60d1e6); run from `f30143751c`, with identical compiler and wire sources.
  - One-minute load was 7.23 at the start and 9.76 at the end.
  - All six arms ran. The optional before arm was omitted.
- **Summary:**
  - Alien has the lowest median on all 4 workloads among the implementations measured.
  - Geometric mean speedup over the fastest C, Rust or Go baseline per workload: **1.242x** (previous record: 1.463x).
- **Active WIP (regressions from the previous record):**
  - Alien medians are higher on all 4 workloads:
    - `protobuf`: 4.503 to 4.577 ms (+1.6%).
    - `msgpack`: 3.816 to 5.469 ms (+43.3%).
    - `cbor`: 3.727 to 5.197 ms (+39.4%).
    - `cbor-det`: 3.585 to 4.441 ms (+23.9%).
  - Cause is not isolated. CPU, load, codec sources, and Rust and Go patch versions differ from the previous run (CPU 9, load about 64 to 65).
  - Raw samples vary (`cbor-det` Alien: 4.053 to 14.396 ms), so treat small differences with caution.
  - MessagePack and CBOR times overlap both C and Rust. Deterministic CBOR overlaps C, Rust and Go.
- **Median wall times:**
  - **`protobuf`:**
    - Alien: 4.577 ms.
    - C: 6.667 ms.
    - Rust: 5.453 ms.
    - Go: 11.267 ms.
    - Node.js: 132.888 ms.
    - Python: 118.117 ms.
  - **`msgpack`:**
    - Alien: 5.469 ms.
    - C: 6.481 ms.
    - Rust: 6.372 ms.
    - Go: 10.308 ms.
    - Node.js: 167.532 ms.
    - Python: 101.320 ms.
  - **`cbor`:**
    - Alien: 5.197 ms.
    - C: 6.266 ms.
    - Rust: 6.337 ms.
    - Go: 9.907 ms.
    - Node.js: 164.095 ms.
    - Python: 111.769 ms.
  - **`cbor-det`:**
    - Alien: 4.441 ms.
    - C: 6.412 ms.
    - Rust: 6.310 ms.
    - Go: 10.820 ms.
    - Node.js: 161.459 ms.
    - Python: 110.795 ms.

Set `ALIEN_OUT_JSON=bench/wire/results.json` or pass `--out-json bench/wire/results.json` to regenerate [`results.json`](results.json) directly from `./bench/wire/run.aln`.

## Byte-for-byte regression

The [differential corpus](../../tests/core/wire_diff_test.aln) emits exact Result diagnostics, decoded values and re-encoded bytes. It exercises 5,200 distinct framed inputs and their unframed variants per format, plus BigInt constructor cases. It includes short and overlong varints, malformed group ends, incompatible packing, UTF-8 boundaries, reserved tags, non-preferred float widths, indefinite CBOR, duplicate keys, and nesting and size caps.

Build the corpus twice with the same compiler and compare stdout: once from a reference revision with its own `lib/` and corpus (it must have `tests/core/wire_diff_test.aln` and a `lib/` that the current compiler still builds), and once from the working tree:

```sh
(
  set -eu
  scratch=$(mktemp -d)
  ref=<reference revision>
  ref_dir=$(mktemp -d "$scratch/reference.XXXXXX")
  ref_tar=$(mktemp "$scratch/ref-tar.XXXXXX")
  git archive "$ref" lib tests/core/wire_diff_test.aln > "$ref_tar"
  tar -xf "$ref_tar" -C "$ref_dir"
  build/alien --lib-dir "$ref_dir/lib" --strict-types --caps io -O2 \
    --file "$ref_dir/tests/core/wire_diff_test.aln" --bin "$scratch/diff-reference"
  "$scratch/diff-reference" > "$scratch/reference.out"
  build/alien --lib-dir lib --strict-types --caps io -O2 \
    --file tests/core/wire_diff_test.aln --bin "$scratch/diff-current"
  "$scratch/diff-current" > "$scratch/current.out"
  python3 - "$scratch" <<'PY'
import re, sys
# One linear scan per transcript: quoted strings are copied verbatim; outside them, struct tags drop the data. prefix
# and each distinct #(<number> constructor tag becomes #(T1, #(T2, ... in order of first appearance.
tok = re.compile(rb'"(?:[^"\\]|\\.)*"?|#\((\d+)(?=[ )])|(?:(?<=[\s(\'#])|^)__struct_data\.', re.S)
for side in ("reference", "current"):
    data = open(sys.argv[1] + "/" + side + ".out", "rb").read()
    ids, out, last = {}, [], 0
    for m in tok.finditer(data):
        if m.group(0)[:1] == b'"':
            continue
        out.append(data[last:m.start()])
        out.append(b"#(T%d" % ids.setdefault(m.group(1), len(ids) + 1) if m.group(1) else b"__struct_")
        last = m.end()
    out.append(data[last:])
    open(sys.argv[1] + "/" + side + ".canon", "wb").write(b"".join(out))
PY
  cmp "$scratch/reference.canon" "$scratch/current.canon"
)
```

Across Wave 3J (flat `lib/<mod>.aln` to `lib/data/<mod>.aln`) the transcripts differ in two ways that do not change behavior: struct tags print as `__struct_data.<mod>/` instead of `__struct_<mod>/`, and the numeric constructor tags printed as `#(N ...)` are compiler hashes of the module-qualified constructor names, so they change too. The Python step scans each transcript once as bytes (string payloads may hold NUL and other raw bytes). It copies quoted strings verbatim and, outside them only, rewrites `__struct_data.` to `__struct_` at the start of a token and renumbers the distinct `#(<number>` constructor tags as `#(T1`, `#(T2`, ... in order of first appearance. `cmp` therefore passes only when the two transcripts agree byte for byte up to a one-to-one renaming of constructor tags: two constructors that merge or split, or any change inside a string payload, still fail. Each recipe is one self-contained `set -eu` subshell with its own `mktemp` scratch directory (so pasting it does not exit an interactive shell, and each recipe also runs on its own); any failed step stops it before the next command, and the reference is always extracted into a fresh directory. Between two revisions with the same layout, compare the raw files.

Repeat for `-O1`, `-O2`, each with `--gc-size 65536`, and `--target aarch64-linux -O2` (run the latter with `qemu-aarch64`). The corpus wrapper needs only `io` to print results; the actual library modules compile with `--caps none --strict-types`.
