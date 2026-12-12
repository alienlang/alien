# Query & Diff Engines Benchmark (`bench/query/`)

Pinned, rotated, interleaved benchmark comparing Alien's pure-stdlib SQL, JSONPath, GraphQL, and Myers Diff engines (`lib/sql*.aln`, `lib/jsonpath*.aln`, `lib/graphql*.aln`, `lib/diff*.aln`, `-O2`) against C (`c-sqlite3`, `c-myers` verified clean under ASan + UBSan + LSan, and GNU `diff`), Go, Node.js, and Python across five workloads with full SHA-256 / patch-apply verification.

## Reproducing

Run from the repository root with `build/` on `PATH`:

```sh
export PATH="$PWD/build:$PATH"
./bench/query/run.aln --reps 7 --cpu 80 --out-json bench/query/results.json
```

Optional overrides: `ALIEN_CC` / `ALIEN_GCC`, `ALIEN_SANITIZER_CC`, `ALIEN_PYTHON_BIN`, `ALIEN_OUT_JSON`.

## Latest Verified Results (`bench/query/results.json`, CPU 80)

- **`sql`:** Alien **90.11 ms (#1: 1.10x faster than C-SQLite3 99.24 ms, 1.35x faster than Python-SQLite3 121.70 ms)**.
- **`jsonpath`:** Alien **49.94 ms (#1: 1.50x faster than Go 75.10 ms, 2.07x faster than Node 103.16 ms, 2.67x faster than Python 133.15 ms)**.
- **`graphql`:** Alien **9.55 ms (#1: 1.88x faster than Go 17.94 ms, 12.96x faster than Node 123.79 ms, 16.37x faster than Python 156.35 ms)**.
- **`diff-5pct`:** Alien **4.43 ms** vs GNU diff 2.80 ms, C-Myers 3.51 ms, Python difflib 401.60 ms.
- **`diff-20pct`:** Alien **25.20 ms** vs GNU diff 10.40 ms, C-Myers 10.45 ms, Python difflib 383.48 ms.

## Open Compiler Optimization Opportunities (Active WIP)

- **Descending step-`-2` BCE and `i32` range-check elision (`diff-5pct`, `diff-20pct`):** AIR-L inspection of `diff_myers/fwd-no__pwf` shows 5 bounds and `i32` range checks per diagonal (`vv` index bounds, `i32` lo/hi bounds, and `xv`/`yv` snake bounds) that loop-BCE does not yet hoist on descending step-`-2` loops. Active WIP.
