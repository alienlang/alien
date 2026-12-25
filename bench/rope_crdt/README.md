# Persistent Rope & RGA CRDT Benchmark (`bench/rope_crdt/`)

This suite compares Alien (`lib/text/rope.aln` and `lib/store/crdt_rga.aln`, `-O2 --strict-types`) with C11 (`-O3 -march=native`), Go, Node.js and Python. Every arm runs the same algorithms. Runs are pinned to one CPU, and the arm order rotates each round. Every sample must produce the same final-document SHA-256.

- **`rope`:** 100,000 random edits (45% inserts, 45% deletes, 10% line fetches, persistent snapshot every 10,000 ops) on a ~1 MiB UTF-8 document.
- **`rga`:** 50,000 collaborative edits across 3 RGA replicas exchanging ops one round late in shuffled order, then converging.

## Reproducing

Run from the repository root with `build/` on `PATH`:

```sh
export PATH="$PWD/build:$PATH"
./bench/rope_crdt/run.aln --cpu 90 --reps 7 --out-json bench/rope_crdt/results.json
```

Optional overrides: `ALIEN_CC` / `ALIEN_GCC`, `ALIEN_SANITIZER_CC`, `ALIEN_PYTHON_BIN`, `ALIEN_OUT_JSON`.

The runner also checks the C arm under ASan, UBSan and LSan when a compiler can link them. Set `ALIEN_SANITIZER_CC` to choose one.

## Latest Verified Results

The [current capture](results.json) uses the [measured source](https://github.com/alienlang/alien/commit/b64d66d19270f259223b36dd0ad72f732b60d1e6). It ran seven rounds on CPU 90 (AMD EPYC Genoa) with GCC 15.2.1, Go 1.27.4, Node.js v24.19.0 and Python 3.12.15. Both hardware threads were at least 98% idle in the three-second preflight. One-minute load was 6.83 before timing and 7.67 after.

Alien had the lowest median on both workloads, by kernel time and by wall time. C was the fastest rival on both. The geometric mean against C was **1.455x** by kernel time and **1.422x** by wall time.

Kernel time is measured inside each process. Wall time also includes process startup and setup. Ratios are the rival's median divided by Alien's.

- **`rope`:** Alien took **80.09 ms** kernel and **90.56 ms** wall.
  - C: `1.824x` kernel (146.05 ms), `1.784x` wall (161.54 ms).
  - Go: `2.848x` kernel (228.12 ms), `2.648x` wall (239.82 ms).
  - Node.js: `5.779x` kernel (462.84 ms), `6.041x` wall (547.12 ms).
  - Python: `22.306x` kernel (1,786.39 ms), `21.223x` wall (1,921.99 ms).
- **`rga`:** Alien took **60.63 ms** kernel and **66.51 ms** wall.
  - C: `1.160x` kernel (70.35 ms), `1.133x` wall (75.36 ms).
  - Go: `8.296x` kernel (502.96 ms), `7.685x` wall (511.09 ms).
  - Node.js: `12.829x` kernel (777.80 ms), `13.240x` wall (880.57 ms).
  - Python: `41.092x` kernel (2,491.40 ms), `38.822x` wall (2,581.95 ms).

### Limits

- **Sanitizers did not run:** no available compiler could link them, so this capture has no ASan, UBSan or LSan result. The [previous capture](https://github.com/alienlang/alien/blob/abd184c56e7d316f7183788213ce6ee285374736/bench/rope_crdt/results.json) passed all three, and `workload.c` has not changed since.
- **Memory (Active WIP):** Alien's median peak resident memory was 46.6 MiB on `rope` and 33.7 MiB on `rga`.
  - C on `rope`: Alien used `2.98x` as much (C 15.6 MiB).
  - C on `rga`: Alien used `2.59x` as much (C 13.0 MiB).
  - Python on `rope`: Alien used `1.43x` as much (Python 32.6 MiB).
  - Go on `rope`: Alien used `1.16x` as much (Go 40.2 MiB).
- **Go variation:** on `rga`, Go's kernel samples ranged from 470.45 to 537.15 ms.

### Changes since the previous capture

These compare kernel medians with the [previous capture](https://github.com/alienlang/alien/blob/abd184c56e7d316f7183788213ce6ee285374736/bench/rope_crdt/results.json). The CPU changed from 47 to 90, and load fell from about 88 to 7. Python changed from 3.12.16 to 3.12.15. GCC, Go and Node.js versions did not change. These differences do not establish a cause.

- **`rope`:** every arm slowed by 6.0% to 7.7%.
  - Alien slowed 7.2%, from 74.74 to 80.09 ms (Active WIP).
  - The lead over C narrowed from `1.843x` to `1.824x`.
- **`rga`:** Alien's wider leads come from slower rivals, not a faster Alien.
  - Alien slowed 0.8%, from 60.15 to 60.63 ms (Active WIP).
  - C slowed 10.9%, from 63.46 to 70.35 ms.
  - Go slowed 52.3%, from 330.29 to 502.96 ms.
  - Node.js slowed 15.2%, from 675.41 to 777.80 ms.
  - Python slowed 2.2%, from 2,438.28 to 2,491.40 ms.
  - Alien's peak resident memory fell 29.8%, from 48.0 to 33.7 MiB.

## Open Compiler Optimization Opportunities

- **Compact unboxed B-tree node layouts (`rga`, Active WIP):** these could widen the lead over C. This capture does not test them.
