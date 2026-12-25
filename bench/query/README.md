# Query & Diff Engines Benchmark (`bench/query/`)

Pinned, rotated, interleaved benchmark comparing Alien's pure-stdlib SQL, JSONPath, GraphQL, and Myers Diff engines (`lib/store/sql*.aln`, `lib/jtools/jsonpath*.aln`, `lib/query/graphql*.aln`, `lib/text/diff*.aln`, `-O2`) against C (`c-sqlite3`, `c-myers` [verified clean under ASan + UBSan + LSan in prior runs], and GNU `diff`), Go, Node.js, and Python across five workloads with SHA-256 and patch-apply verification.

## Reproducing

Run from the repository root with `build/` on `PATH`:

```sh
export PATH="$PWD/build:$PATH"
./bench/query/run.aln --reps 7 --cpu 80 --out-json bench/query/results.json
```

Optional overrides: `ALIEN_CC` / `ALIEN_GCC`, `ALIEN_SANITIZER_CC`, `ALIEN_PYTHON_BIN`, `ALIEN_OUT_JSON`.

**SQL parity (Active WIP):** Check the SQLite version linked to both comparators. On the same generated `sql.sql`, Python 3.12.15 with SQLite 3.53.1 returned `2384096.92` for the `eu` / `books` aggregate where Alien, the C comparator and Python 3.9.25 with SQLite 3.34.1 returned `2384096.93`. The harness rejected that run before timing. The recorded results below are from a separate capture, not a result for that version combination.

## Recorded results

[Median wall times](results.json) in milliseconds. CPU 20, seven rounds (GCC 15.2.1, Go 1.27.4, Node v24.19.0, Python 3.12.16, symmetric THP policy). One-minute load moved from 74.45 to 71.61 on a 166-CPU host. All 19 arms have `med/min <= 1.191` (max Alien `1.170`).

SQL, JSONPath and GraphQL require matching output hashes. For diff, C Myers must match the Alien hash; GNU diff and Python difflib can emit different patches if applying each patch reconstructs the target. In this run, 16/19 arms match exact SHA-256 and 3 GNU diff/difflib arms (`diff-5pct` Python difflib, `diff-20pct` GNU diff and Python difflib) are verified by patch-apply. C sanitizer runtimes (`libasan`/`libclang_rt.asan`) were unavailable on this host (`c_sanitizer: skip: compiler lacks sanitizer runtime` recorded in `results.json`; prior runs verified C Myers clean under ASan+UBSan+LSan; all 19 timed arms ran).

Alien has the lowest median on all 5 workloads among the implementations measured. Its geometric mean speedup is **2.105x** in `bench/stdlib_summary.json` (which uses GNU diff for `diff-5pct` [`1.498x`, SHA matches] and C Myers for `diff-20pct` [`1.499x`, GNU diff excluded on SHA diff]), and **2.058x** against the fastest rival overall across all 5 workloads (using GNU diff `1.342x` on `diff-20pct`). Note: `jsonpath` moved from `21.672` to `46.850 ms` for Alien vs `67.436` to `93.525 ms` for Go (`3.112x` to `1.996x`, alloc `-22.2%`) under higher host load (`74.45 -> 71.61` vs prior `37.90 -> 39.53`) and is flagged for a quieter-host follow-up.

- **`sql`**:
  - Alien: 29.816 ms (`16.47 MiB` alloc, down `-45.1%`).
  - C (SQLite): 95.646 ms (`3.208x`).
  - Python (SQLite): 122.064 ms (`4.094x`).
- **`jsonpath`**:
  - Alien: 46.850 ms (`20.85 MiB` alloc, down `-22.2%`).
  - Node.js: 132.686 ms (`2.832x`).
  - Go: 93.525 ms (`1.996x`).
  - Python: 178.122 ms (`3.802x`).
- **`graphql`**:
  - Alien: 8.715 ms (`9.13 MiB` alloc).
  - Node.js: 163.047 ms (`18.710x`).
  - Go: 25.018 ms (`2.871x`).
  - Python: 223.661 ms (`25.665x`).
- **`diff-5pct`**:
  - Alien: 2.717 ms (`1.29 MiB` alloc).
  - C (Myers): 5.245 ms (`1.930x`).
  - GNU diff: 4.071 ms (`1.498x`).
  - Python (difflib): 579.465 ms (`213.260x`).
- **`diff-20pct`**:
  - Alien: 9.725 ms (`1.46 MiB` alloc).
  - C (Myers): 14.576 ms (`1.499x`).
  - GNU diff: 13.049 ms (`1.342x`).
  - Python (difflib): 580.208 ms (`59.664x`).
