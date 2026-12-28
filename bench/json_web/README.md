# JSON and web library cross-language benchmark

Run from the repository root on Linux after building the toolchain (`make compiler tools`):

```sh
export PATH="$PWD/build:$PATH"
mkdir -p /tmp/json-web
./bench/json_web/run.aln CPU /tmp/json-web [ALIEN_BEFORE|-] [REPS] [WORK,...]
```

`CPU` is the idle CPU every timed process is pinned to with `taskset`, `REPS` (9 to 101, default 9) is the number of interleaved rounds, and `WORK` selects workloads (default: all). `ALIEN_BEFORE` adds a previously built `driver.aln` executable to the same rotation, so a library change can be measured against its parent:

```sh
build/alien --lib-dir OLD_TREE/lib --caps io,fs -O2 --file OLD_TREE/bench/json_web/driver.aln --bin /tmp/json-web-before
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
  - **Input and operation:** Parse a 50,000-chunk OpenAI-style Server-Sent Events stream (content deltas, two tool calls, keep-alive comments, ids, a final stop chunk and `[DONE]`) with `http.sse` `parse-openai-stream`, then serialize the accumulated choice.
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

Measurements include process startup and one input read from a warm page cache, but not compilation or verification-file writes. Every arm runs pinned to one CPU, one process at a time, with the starting arm rotated each round; the shared `wait4` timer in [`bench/wait4_timer.als`](../wait4_timer.als) records wall time, user plus system CPU time and peak RSS, and each arm also reports its in-process library time. Interpreters are called by absolute path so no wrapper runs inside a timed process.

## Differential check

`difftest.aln` compares the libraries against a reference library tree. This recipe extracts the `lib/` of `origin/main` into a private scratch directory, which is removed on exit, and returns the differential's exit status (any failed step stops it with a non-zero status):

```sh
(
  set -eu
  ref=$(git rev-parse --verify 'origin/main^{commit}')
  scratch=$(mktemp -d)
  trap 'rm -rf -- "$scratch"' EXIT
  git archive --format=tar -o "$scratch/ref.tar" "$ref" lib
  mkdir -- "$scratch/ref"
  tar -xf "$scratch/ref.tar" -C "$scratch/ref"
  ./bench/json_web/difftest.aln "$scratch/ref/lib" "$scratch/out" 600
)
```

It builds `diff_cases.aln` (10 families, `CASES_PER_FAMILY` each, an integer in `4..1000000`, a quarter as many for the slow Ed25519 and EdDSA JWT families) against both trees, each beside its own `diffcompat/{ref,new}/jwdiff_compat.aln` adapter (the reference side expresses the newer `parse-range`, `fold-lines` and `stringify-lines` through the APIs it already has), runs `-O1`, `-O2` and `-O2` with a 64 KiB GC heap, and AArch64 `-O2` with and without the small heap under `qemu-aarch64` (`[SKIP]` without it), and fails on any line that differs from the reference or between modes. Each tree must be a symlink-free readable plain directory path holding exactly one layout of every moved module the cases or adapters import (`glob.aln` or `text/glob.aln`, `semver.aln` or `devtools/semver.aln`, `jsonl.aln` or `jtools/jsonl.aln`, `jsonrpc.aln` or `jtools/jsonrpc.aln`, `sse.aln` or `http/sse.aln`), validated in O(1) directory probes without listing directory entries; a symlink anywhere along the path (including before `.` or `..`), a tree with both or neither, a symlinked, non-directory or unreadable package directory (`text`, `devtools`, `jtools`, `http`), a module entry that is not a regular file (a directory, FIFO or symlink, dangling or not), or a scratch directory whose `ref` or `new` subdirectory already exists fails with exit status 1 before creating any directory or starting any build, and a flat tree gets the flat `(import ...)` spelling in both `diff_cases.aln` and `jwdiff_compat.aln`. Both trees must stay unchanged during a run: the layouts are validated once, the case and adapter programs of each side are written into freshly created `ref`/`new` directories from that validated layout, and both are re-validated before the candidate build, so a tree whose layout changed fails with exit status 1 instead of switching imports. Every result is rendered canonically (maps in `map-keys` order, raw bytes escaped, long strings hashed), raised errors included.

## Profiling

Build the driver with `build/alien --lib-dir lib --caps io,fs -O2 --file bench/json_web/driver.aln --bin DRIVER`, generate inputs with `build/alien-run -O2 bench/json_web/fixtures.aln DIR`, and profile one workload directly: `perf stat -e cycles:u -- DRIVER jsonl DIR/logs.jsonl` or `perf record -e cycles:u -- DRIVER glob DIR/glob.txt` (add `-g` to the build for symbols). A third argument writes the full output to a verification file instead of printing the signature.

## Recorded results

[Median wall times](results.json) in milliseconds. CPU 6, nine rounds. One-minute load rose from 36.00 to 36.67. These timings predate later changes to the JSON, JSON-RPC, SSE, SemVer and glob libraries.

The standard library summary uses end-to-end wall time, including startup. The second figure for each implementation measures work inside the process.

Alien has the lowest median on all 9 workloads among the implementations measured. Its geometric mean speedup over the fastest available C, Rust or Go baseline per workload is **2.998x**.

- **`json`**:
  - Alien: 15.867 ms wall, 14.172 ms in process.
  - C: 48.586 ms wall, 33.207 ms in process.
  - Rust: 22.567 ms wall, 20.604 ms in process.
  - Go: 87.984 ms wall, 84.249 ms in process.
  - Node.js: 72.487 ms wall, 30.006 ms in process.
  - Python: 78.347 ms wall, 51.568 ms in process.
- **`sjson`**:
  - Alien: 16.128 ms wall, 14.519 ms in process.
  - C: 47.342 ms wall, 32.763 ms in process.
  - Rust: 22.153 ms wall, 19.789 ms in process.
  - Go: 88.012 ms wall, 84.627 ms in process.
  - Node.js: 72.957 ms wall, 29.950 ms in process.
  - Python: 76.588 ms wall, 50.064 ms in process.
- **`jsonl`**:
  - Alien: 39.100 ms wall, 34.483 ms in process.
  - C: 42.681 ms wall, 35.973 ms in process.
  - Rust: 63.212 ms wall, 56.270 ms in process.
  - Go: 378.071 ms wall, 369.507 ms in process.
  - Node.js: 175.910 ms wall, 100.842 ms in process.
  - Python: 269.085 ms wall, 233.567 ms in process.
- **`jsonrpc`**:
  - Alien: 27.560 ms wall, 25.808 ms in process.
  - Go: 179.243 ms wall, 175.101 ms in process.
  - Node.js: 127.730 ms wall, 72.555 ms in process.
  - Python: 239.494 ms wall, 212.223 ms in process.
- **`sse`**:
  - Alien: 12.472 ms wall, 9.321 ms in process.
  - Go: 87.303 ms wall, 81.080 ms in process.
  - Node.js: 139.028 ms wall, 74.696 ms in process.
  - Python: 196.815 ms wall, 155.664 ms in process.
- **`jwt-hs256`**:
  - Alien: 60.014 ms wall, 56.569 ms in process.
  - Go: 260.024 ms wall, 254.871 ms in process.
  - Node.js: 775.408 ms wall, 719.015 ms in process.
  - Python: 329.124 ms wall, 301.749 ms in process.
- **`jwt-eddsa`**:
  - Alien: 78.122 ms wall, 76.357 ms in process.
  - Go: 93.603 ms wall, 89.942 ms in process.
  - Node.js: 191.538 ms wall, 150.693 ms in process.
- **`semver`**:
  - Alien: 39.486 ms wall, 37.144 ms in process.
  - Go: 91.934 ms wall, 89.470 ms in process.
  - Node.js: 115.444 ms wall, 69.991 ms in process.
  - Python: 152.407 ms wall, 126.399 ms in process.
- **`glob`**:
  - Alien: 9.884 ms wall, 8.775 ms in process.
  - Go: 164.988 ms wall, 162.579 ms in process.
  - Node.js: 92.229 ms wall, 51.445 ms in process.
  - Python: 113.798 ms wall, 89.061 ms in process.

## Optimization opportunities for `jsonl`

- **Zero-copy borrowed string slices:** Parsing each JSONL object still allocates fresh GC strings for field keys and string values before `jsonl/filter-encode-lines` inspects and re-emits kept records. Borrowed read-only `str` slices backed by the input buffer could reduce allocation and GC traffic on discarded lines.
