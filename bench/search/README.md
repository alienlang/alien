# Hybrid Search (BM25 + HNSW Vector ANN) Benchmark (`bench/search/`)

Pinned, interleaved cross-language benchmark comparing Alien (`lib/bm25*.aln` and `lib/hnsw*.aln`, `-O2 --strict-types`) against C (`-O3 -march=native`, verified clean under ASan + UBSan + LSan, plus SQLite3 FTS5), Rust (`-C opt-level=3 -C target-cpu=native`), Go, and Python/NumPy:

- **`bm25`:** 50,000 documents and 1,000 multi-term top-10 queries using Block-Max WAND, with exact top-10 checksum parity across Alien, Rust, Go, and Python.
- **`hnsw`:** 20,000 x 128d `f32` vectors (`M=16`, `ef_c=128`, `ef_s=64`, 1,000 top-10 queries, Recall@10 = 0.9792) with exact checksum parity across Alien 1-core, Alien 8-core `pmap-vec`, C, Rust, and Go.

## Reproducing

Run from the repository root with `build/` on `PATH`:

```sh
export PATH="$PWD/build:$PATH"
./bench/search/run.aln --out-json bench/search/results.json /tmp/alien_search_bench 5 80 80-87
```

Optional overrides: `ALIEN_CC` / `ALIEN_GCC`, `ALIEN_SANITIZER_CC`, `ALIEN_PYTHON_BIN`, `ALIEN_OUT_JSON`.

## Latest Verified Results (`bench/search/results.json`, CPU 80 / 80-87)

- **`bm25` query (1k queries):** Alien `-O2` **49.69 ms / 20,124 QPS (#1: 1.28x faster than Rust 63.65 ms, 1.82x faster than Go 90.23 ms, 55.4x faster than Python 2755.1 ms, 92.8x faster than C SQLite3 FTS5 4609.6 ms)**.
- **`bm25` build (50k docs):** Alien `-O2` **180.01 ms** vs Rust 110.87 ms, Go 119.74 ms, C SQLite3 FTS5 304.32 ms, Python 502.77 ms.
- **`hnsw` query (1k queries, Recall@10 = 0.9792):**
  - Alien `-O2` 8-core `pmap-vec`: **21.59 ms / 46,314 QPS (#1 overall: 3.82x faster than Rust 82.39 ms, 6.82x faster than C 147.26 ms, 18.0x faster than NumPy 8-core 387.71 ms)**.
  - Alien `-O2` 1-core: **117.94 ms / 8,479 QPS** (beats C 147.26 ms, Go 149.22 ms, and NumPy 1-core 411.19 ms; trails Rust 82.39 ms).
- **`hnsw` build (20k x 128d):** Alien `-O2` **4072.38 ms** (beats C 6888.37 ms by 1.69x and Go 7571.49 ms by 1.86x; trails Rust 3189.90 ms).

## Open Compiler Optimization Opportunities (Active WIP)

- **`bm25` build (180.01 ms vs Rust 110.87 ms / Go 119.74 ms):** Term-dictionary hashing and posting-list allocation pay GC write-barrier and map-lookup overhead relative to Rust/Go's unboxed mutable hash maps. Zero-copy token interning and open-addressed typed hash maps are Active WIP.
- **`hnsw` 1-core build & query (vs Rust -O3):** AVX2/FMA SIMD distance-kernel auto-vectorization and unboxed min-heap priority queues in `lib/hnsw*.aln` are Active WIP.
