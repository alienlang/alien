# JSON and web library cross-language benchmark

Run from the repository root on Linux after building the toolchain (`make compiler tools`):

```sh
export PATH="$PWD/build:$PATH"
mkdir -p /tmp/json-web
./bench/json_web/run.aln CPU /tmp/json-web [ALIEN_BEFORE|-] [REPS] [WORK,...]
```

`CPU` is the idle CPU every timed process is pinned to with `taskset`, `REPS` (9 to 101, default 9) is the number of interleaved rounds, and `WORK` selects workloads (default: all). `ALIEN_BEFORE` adds a previously built `driver.aln` executable to the same rotation, so a library change can be measured against its parent:

```sh
build/alien --lib-dir OLD_TREE/lib --caps io,fs -O2 --file bench/json_web/driver.aln --bin /tmp/json-web-before
./bench/json_web/run.aln 4 /tmp/json-web /tmp/json-web-before 9
```

Each run writes `results.json` (medians, the raw series, `ALLOC_BYTES` from `ALIEN_GC_STATS=1`, tool versions, CPU model and `uptime` before and after) into a fresh child of the scratch directory and prints one summary line per arm.

## What is measured

- **`json`:**
  - **Input and operation:** Parse and re-serialize a 2,090,290-byte nested API payload (3,729 orders: strings with and without escapes and UTF-8, integers, floats, arrays, objects) to canonical compact JSON with sorted keys, through `json`.
  - **Arms:** Alien, C, Rust, Go, Node, Python
- **`sjson`:**
  - **Input and operation:** The same document through `sjson` `decode` and `encode`.
  - **Arms:** Alien, C, Rust, Go, Node, Python
- **`jsonl`:**
  - **Input and operation:** Stream 50,000 log records (13,695,104 bytes), keep `warn`/`error` levels, HTTP status >= 500 or latency >= 950 ms, and emit the 15,756 kept records as JSON Lines (`jsonl` `fold-lines` and `encode-lines`).
  - **Arms:** Alien, C, Rust, Go, Node, Python
- **`jsonrpc`:**
  - **Input and operation:** Parse, validate, dispatch and encode 50,000 JSON-RPC 2.0 lines (requests, notifications, invalid versions, unknown methods and a 3-frame batch every 40th line) with `jsonrpc` `dispatch-frame`.
  - **Arms:** Alien, Go, Node, Python
- **`sse`:**
  - **Input and operation:** Parse a 50,000-chunk OpenAI-style Server-Sent Events stream (content deltas, two tool calls, keep-alive comments, ids, a final stop chunk and `[DONE]`) with `sse` `parse-openai-stream`, then serialize the accumulated choice.
  - **Arms:** Alien, Go, Node, Python
- **`jwt-hs256`:**
  - **Input and operation:** Sign and verify 20,000 HS256 JWTs (`webauth`), checking `exp`/`nbf` at a fixed time.
  - **Arms:** Alien, Go, Node, Python
- **`jwt-eddsa`:**
  - **Input and operation:** Sign and verify 1,000 EdDSA (Ed25519) JWTs.
  - **Arms:** Alien, Go, Node
- **`semver`:**
  - **Input and operation:** Parse 50,000 SemVer 2.0.0 versions, stable-sort them by precedence and format them (`semver`).
  - **Arms:** Alien, Go, Node, Python
- **`glob`:**
  - **Input and operation:** Match 50,000 paths against 12 path-aware glob patterns (`**/`, braces, classes) and emit one bitmap line per pattern (`glob`).
  - **Arms:** Alien, Go, Node, Python

`fixtures.aln` generates every input deterministically; `goldens.json` pins each fixture's length and SHA-256, the full SHA-256 of each workload's canonical output and a timed-call signature (output length and a sampled checksum). Before any timing, every arm writes its complete output to a private verification file that must match the pinned SHA-256; each timed call then prints the signature, which is checked again. Fixture keys are sorted and floats always carry a fraction, so the comparators' canonical output matches byte for byte (Go uses `SetEscapeHTML(false)`).

Measurements include process startup and one input read from a warm page cache, but not compilation or verification-file writes. Every arm runs pinned to one CPU, one process at a time, with the starting arm rotated each round; the `bench/xlang/timer.c` `wait4` adapter records wall time, user plus system CPU time and peak RSS, and each arm also reports its in-process library time. Interpreters are called by absolute path so no wrapper runs inside a timed process.

## Differential check

`difftest.aln` compares the libraries against a reference tree (for example the `lib/` of an untouched `origin/main` checkout):

```sh
./bench/json_web/difftest.aln OLD_TREE/lib /tmp/json-web-diff 600
```

It builds `diff_cases.aln` (10 families, `CASES_PER_FAMILY` each, a quarter as many for the slow Ed25519 and EdDSA JWT families) against both trees, each beside its own `diffcompat/{ref,new}/jwdiff_compat.aln` adapter (the reference side expresses the newer `parse-range`, `fold-lines` and `stringify-lines` through the APIs it already has), runs `-O1`, `-O2` and `-O2` with a 64 KiB GC heap, and AArch64 `-O2` with and without the small heap under `qemu-aarch64` (`[SKIP]` without it), and fails on any line that differs from the reference or between modes. Every result is rendered canonically (maps in `map-keys` order, raw bytes escaped, long strings hashed), raised errors included.

## Profiling

Build the driver with `build/alien --lib-dir lib --caps io,fs -O2 --file bench/json_web/driver.aln --bin DRIVER`, generate inputs with `build/alien-run -O2 bench/json_web/fixtures.aln DIR`, and profile one workload directly: `perf stat -e cycles:u -- DRIVER jsonl DIR/logs.jsonl` or `perf record -e cycles:u -- DRIVER glob DIR/glob.txt` (add `-g` to the build for symbols). A third argument writes the full output to a verification file instead of printing the signature.

## Current Results and Open Compiler Optimization Opportunities

Latest CPU-140 9-rep in-process measurements (`results.json`, C ASan+UBSan+LSan skipped in this snapshot: `[SKIP] sanitizer runtimes unavailable`):

- **Alien #1 on 9 of 9 workloads (pending sanitizer re-verification):** `json` **15.41 ms** (vs Rust 26.10 ms, C 50.64 ms), `sjson` **17.09 ms** (vs Rust 26.44 ms, C 50.90 ms), `jsonl` **47.37 ms** (vs C 52.04 ms, Rust 73.69 ms, Node 197.29 ms, Python 359.41 ms, Go 422.41 ms), `jsonrpc` **34.53 ms** (vs Node 133.14 ms, Go 201.54 ms), `sse` **19.66 ms** (vs Go 100.80 ms, Node 158.07 ms), `jwt-hs256` **51.79 ms** (vs Go 277.51 ms, Python 476.98 ms), `jwt-eddsa` **99.40 ms** (vs Go 120.41 ms, Node 262.75 ms), `semver` **34.52 ms** (vs Go 109.34 ms, Node 130.88 ms), `glob` **12.59 ms** (vs Node 114.73 ms, Go 195.07 ms).

Open compiler optimization opportunities on `jsonl`:

- **Zero-copy borrowed string slices:** Parsing each JSONL object still allocates fresh GC strings for field keys and string values before `jsonl/filter-encode-lines` inspects and re-emits kept records. Borrowed read-only `str` slices backed by the input buffer would cut allocation and GC traffic on discarded lines and close the remaining gap to C.
