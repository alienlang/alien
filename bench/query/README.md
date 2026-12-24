# Query & Diff Engines Benchmark (`bench/query/`)

Pinned, rotated, interleaved benchmark comparing Alien's pure-stdlib SQL, JSONPath, GraphQL, and Myers Diff engines (`lib/store/sql*.aln`, `lib/jtools/jsonpath*.aln`, `lib/query/graphql*.aln`, `lib/text/diff*.aln`, `-O2`) against C (`c-sqlite3`, `c-myers` verified clean under ASan + UBSan + LSan, and GNU `diff`), Go, Node.js, and Python across five workloads with full SHA-256 / patch-apply verification.

## Reproducing

Run from the repository root with `build/` on `PATH`:

```sh
export PATH="$PWD/build:$PATH"
./bench/query/run.aln --reps 7 --cpu 80 --out-json bench/query/results.json
```

Optional overrides: `ALIEN_CC` / `ALIEN_GCC`, `ALIEN_SANITIZER_CC`, `ALIEN_PYTHON_BIN`, `ALIEN_OUT_JSON`.

## Recorded results

[Median wall times](results.json) in milliseconds. CPU 13, seven rounds. One-minute load rose from 37.90 to 39.53.

SQL, JSONPath and GraphQL require matching output hashes. For diff, C Myers must match the Alien hash. GNU diff and Python difflib can emit different patches if applying each patch reconstructs the target. The sanitizer result covers C Myers on both diff workloads.

Alien has the lowest median on all 5 workloads among the implementations measured. Its geometric mean speedup over the fastest available C, Rust or Go baseline per workload is **1.918x**.

- **`sql`**:
  - Alien: 26.706 ms.
  - C (SQLite): 73.542 ms.
  - Python (SQLite): 88.051 ms.
- **`jsonpath`**:
  - Alien: 21.672 ms.
  - Node.js: 88.092 ms.
  - Go: 67.436 ms.
  - Python: 128.353 ms.
- **`graphql`**:
  - Alien: 5.920 ms.
  - Node.js: 113.518 ms.
  - Go: 14.117 ms.
  - Python: 202.015 ms.
- **`diff-5pct`**:
  - Alien: 2.473 ms.
  - C (Myers): 3.238 ms.
  - GNU diff: 2.646 ms.
  - Python (difflib): 393.027 ms.
- **`diff-20pct`**:
  - Alien: 7.727 ms.
  - C (Myers): 9.166 ms.
  - GNU diff: 9.406 ms.
  - Python (difflib): 360.533 ms.
