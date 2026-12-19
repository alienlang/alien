# Persistent Rope & RGA CRDT Benchmark (`bench/rope_crdt/`)

Pinned, rotated, interleaved five-language benchmark comparing Alien (`lib/rope.aln` and `lib/crdt_rga.aln`, `-O2 --strict-types`) against C11 (`-O3 -march=native`, verified clean under ASan + UBSan + LSan with leak detection enabled), Go, Node.js, and Python across two text-editing workloads with exact final-document SHA-256 parity:

- **`rope`:** 100,000 random edits (45% inserts, 45% deletes, 10% line fetches, persistent snapshot every 10,000 ops) on a ~1 MiB UTF-8 document.
- **`rga`:** 50,000 collaborative edits across 3 RGA replicas exchanging ops one round late in shuffled order, then converging.

## Reproducing

Run from the repository root with `build/` on `PATH`:

```sh
export PATH="$PWD/build:$PATH"
./bench/rope_crdt/run.aln --cpu 80 --reps 5 --out-json bench/rope_crdt/results.json
```

Optional overrides: `ALIEN_CC` / `ALIEN_GCC`, `ALIEN_SANITIZER_CC`, `ALIEN_PYTHON_BIN`, `ALIEN_OUT_JSON`.

## Latest Verified Results (`bench/rope_crdt/results.json`, CPU 40, 7 Rounds, GCC 15.2.1, Go 1.27.3, Node v24.19.0, Python 3.12.15, Clang 21.1.0 C ASan+UBSan+LSan CLEAN, `1.18x` Suite Geomean)

- **`rope` (`#1` overall):** Alien **92.28 ms** kernel (`102.91 ms` wall; **1.59x** faster than C -O3 `146.32 ms`, **2.60x** faster than Go `240.11 ms`, **5.12x** faster than Node.js `472.65 ms`, **19.32x** faster than Python `1,783.09 ms`).
- **`rga` (Active WIP vs C -O3):** Alien **80.96 ms** kernel (`86.37 ms` wall; beats Go `375.58 ms` by **4.64x**, Node.js `774.72 ms` by **9.57x**, Python `2,590.78 ms` by **32.00x**; trails GCC 15.2.1 -O3 `71.12 ms` by `+13.8%` [`0.88x`], Active WIP).

## Open Compiler Optimization Opportunities (Active WIP)

- **Persistent RGA path-copying allocation (`rga` `80.96 ms` vs C `71.12 ms`, `+13.8%`):** Alien's persistent `RgaText` API preserves value immutability across 150,000 replica apply operations vs C's in-place mutable arrays. Further linear/affine `!RgaText` in-place FBIP mutation and compact unboxed B-tree node layouts are Active WIP.
