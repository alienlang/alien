# Arrow IPC Benchmark (`bench/arrow_ipc/`)

Pinned, interleaved head-to-head benchmark comparing Alien's pure-stdlib Arrow IPC reader and writer (`lib/arrow_ipc*.aln`, `-O2`) against PyArrow (Arrow C++ 26.0.1) over 3,000,000-row (~100 MiB) UNCOMPRESSED, LZ4_FRAME, and ZSTD IPC files.

## Reproducing

Run from the repository root with `build/` on `PATH`:

```sh
export PATH="$PWD/build:$PATH"
ALIEN_PYTHON_BIN=/path/to/venv/bin/python3 \
  ./bench/arrow_ipc/run_bench.aln --out-json bench/arrow_ipc/results.json /tmp/alien_arrow_ipc_bench 3 5 80-87
```

Optional overrides: `ALIEN_PYTHON_BIN`, `ALIEN_OUT_JSON`.

## Latest Verified Results (`bench/arrow_ipc/results.json`, 8-core pin `128-135`, 5 rounds x 5 iters, Python 3.12.15 / PyArrow 26.0.1, all arms `med/min <= 1.135`; exact row/schema parity verified in runner output, not serialized as a JSON field)

- **Write in-memory (plain) (`#1`):** Alien **11.00 ms** vs PyArrow 19.93 ms (**1.81x faster**, 199.7 vs 370.4 MiB RSS).
- **Write in-memory (LZ4_FRAME) (`#1`):** Alien **57.90 ms** vs PyArrow 101.24 ms (**1.75x faster**, 453.7 vs 475.4 MiB RSS).
- **Read in-memory bytes + full validation (plain) (`#1`):** Alien **1.70 ms** vs PyArrow 28.81 ms (**16.95x faster**, 101.1 vs 155.0 MiB RSS).
- **Read in-memory bytes (`LZ4_FRAME`) (near-tie):** Alien **17.70 ms** vs PyArrow 18.09 ms (`1.02x`, within arm variance `med/min ~1.04`; `144` vs `164 ms` CPU, higher RSS `438.9` vs `258.8 MiB`).
- **Read file via OSFile (plain):** Alien **21.70 ms** (100.3 MiB RSS) vs PyArrow 18.61 ms (253.6 MiB RSS, 2.53x lower RSS).
- **Read compressed (`LZ4_FRAME` file / `ZSTD`):** `read file (ZSTD)` dropped `-33.3%` (from `106.30 ms`) to **70.90 ms** (`261.3 MiB` RSS vs PyArrow `43.90 ms`), `read in-memory bytes (ZSTD)` **54.10 ms** (vs `38.76 ms`), and `read file (LZ4_FRAME)` **37.40 ms** (`247.3 MiB` RSS vs `28.26 ms`).

## Open Compiler Optimization Opportunities (Active WIP)

- **Zero-copy `mmap-file` and lazy buffer views (`read file (plain)` 22.70 ms vs PyArrow `pa.memory_map` 0.38 ms; `read in-memory bytes (plain)` 1.70 ms vs PyArrow unvalidated 0.05 ms):** Alien's `mmap-file` copies the file into a GC-managed string and eagerly validates FlatBuffers/UTF-8 offsets. True zero-copy foreign-memory views are Active WIP.
- **Compressed IPC decode (`LZ4_FRAME` file read, `ZSTD` reads):** Pure-Alien LZ4/Zstd frame decompression (`lib/lz4.aln`, `lib/zstd.aln`) and multi-batch decompression scheduling remain Active WIP.
