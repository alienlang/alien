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

## Latest Verified Results (`bench/rope_crdt/results.json`, CPU 80)

- **`rope`:** Alien **84.5 ms (#1: 1.70x faster than C -O3 143.6 ms, 2.51x faster than Go 212.0 ms, 5.16x faster than Node.js 436.4 ms, 17.16x faster than Python 1449.9 ms)**.
- **`rga`:** Alien **278.5 ms** (beats Go 349.3 ms by 1.25x, Node.js 739.8 ms by 2.66x, Python 2191.2 ms by 7.87x; trails C -O3 66.6 ms).

## Open Compiler Optimization Opportunities (Active WIP)

- **Persistent RGA path-copying allocation (`rga` 278.5 ms vs C 66.6 ms):** Alien's persistent `RgaText` API preserves value immutability across 150,000 replica apply operations (allocating ~730 MiB of paged B-tree and chunk copies vs C's in-place mutable arrays). Supporting linear/affine `!RgaText` in-place FBIP mutation and compact unboxed B-tree node layouts are Active WIP.
