# Hybrid Search (BM25 + HNSW Vector ANN) Benchmark (`bench/search/`)

Pinned, interleaved cross-language benchmark comparing Alien (`lib/text/bm25*.aln` and `lib/ann/hnsw*.aln`, `-O2 --strict-types`) against C (`-O3 -march=native`, verified clean under ASan + UBSan + LSan, plus SQLite3 FTS5), Rust (`-C opt-level=3 -C target-cpu=native`), Go, and Python/NumPy:

- **`bm25`:** 50,000 documents and 1,000 multi-term top-10 queries using Block-Max WAND, with exact top-10 checksum parity across Alien, Rust, Go, and Python.
- **`hnsw`:** 20,000 x 128d `f32` vectors (`M=16`, `ef_c=128`, `ef_s=64`, 1,000 top-10 queries, Recall@10 = 0.9792) with exact checksum parity across Alien 1-core, Alien 8-core `pmap-vec`, C, Rust, and Go.

## Reproducing

Run from the repository root with `build/` on `PATH`:

```sh
export PATH="$PWD/build:$PATH"
./bench/search/run.aln --out-json bench/search/results.json /tmp/alien_search_bench 5 80 80-87
```

Optional overrides: `ALIEN_CC` / `ALIEN_GCC`, `ALIEN_SANITIZER_CC`, `ALIEN_PYTHON_BIN`, `ALIEN_OUT_JSON`.

## Latest Verified Sweep (`bench/search/results.json`, CPU 140 / 140-147, 7 Rounds, GCC 15.2.1, Rust 1.99.1, Go 1.27.3, Python 3.12.15 / NumPy 2.5.5, Clang 21.1.0 C ASan+UBSan+LSan CLEAN, 4/4 = 100% `#1` Overall)

All Alien, C, Rust, and Python/NumPy arms have `med/min <= 1.078` (Go HNSW query `1.183` disclosed), as recorded in [the results file](results.json).

- **BM25:** Alien, Rust, Go and Python agree on the top-10 checksum. SQLite3 FTS5 returns the same hit count but a different checksum. Its timing is not an identical-ranking comparison.
- **HNSW:** The approximate implementations agree on the checksum and achieve 0.9792 recall at 10. NumPy is an exact-search reference, not another HNSW implementation.

- **`bm25` query (1k queries, `#1` overall!):** Alien `-O2` **`29.74 ms` / `33,622.0 QPS`** (**2.18x** faster than Rust `64.82 ms`, **3.03x** faster than Go `90.06 ms`, **95.32x** faster than Python `2,834.88 ms`, **154.97x** faster than C SQLite3 FTS5 `4,608.87 ms`).
- **`bm25` build (50k docs, `#1` overall!):** Alien `-O2` **`84.58 ms`** (storing full token positions for exact phrase queries; beats Go `120.21 ms` by **1.42x**, Rust `137.23 ms` by **1.62x**, C SQLite3 FTS5 `307.06 ms` by **3.63x**, and Python `574.67 ms` by **6.79x**).
- **`hnsw` query (1k queries, Recall@10 = 0.9792, `#1` overall on both 1-core and 8-core!):**
  - Alien `-O2` 1-core: **`90.63 ms` / `11,034.0 QPS`** (**1.36x** faster than Rust `-O3` `123.21 ms`, **1.78x** faster than C `-O3` `161.46 ms`, **2.06x** faster than Go `186.26 ms`, and **4.60x** faster than NumPy 1-core `417.27 ms`).
  - Alien `-O2` 8-core `pmap-vec`: **`15.95 ms` / `62,714.6 QPS`** (**5.68x** over 1-core Alien, **7.72x** faster than 1-core Rust, **10.12x** faster than 1-core C, and **25.12x** faster than NumPy 8-core exact `400.66 ms`).
- **`hnsw` build (20k x 128d, `#1` overall!):** Alien `-O2` **`2,093.36 ms`** 1-core (`2,072.69 ms` 8-core), **2.40x** faster than Rust `-O3` `5,034.43 ms`, **3.43x** faster than C `-O3` `7,172.41 ms`, and **3.77x** faster than Go `7,896.27 ms`.
