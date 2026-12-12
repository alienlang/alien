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

## Latest Verified Results (`bench/arrow_ipc/results.json`, 8-core pin)

- **Write in-memory (plain):** Alien **8.90 ms** vs PyArrow 14.89 ms (**1.67x faster**, 199.6 vs 373.0 MiB RSS).
- **Write in-memory (LZ4_FRAME):** Alien **58.40 ms** vs PyArrow 93.23 ms (**1.60x faster**).
- **Read in-memory bytes + full validation (plain):** Alien **2.60 ms** vs PyArrow 28.79 ms (**11.07x faster**).
- **Read file via OSFile (plain):** Alien **19.80 ms** (100.2 MiB RSS) vs PyArrow 18.83 ms (256.3 MiB RSS, 2.56x lower RSS).
- **Read compressed (`LZ4_FRAME` / `ZSTD`):** Alien in-memory bytes **34.40 ms** (`LZ4_FRAME`, vs PyArrow 19.02 ms) and **67.80 ms** (`ZSTD`, vs PyArrow 39.03 ms); file reads **89.80 ms** (`LZ4_FRAME`, vs 26.34 ms) and **117.50 ms** (`ZSTD`, vs 41.81 ms).

## Open Compiler Optimization Opportunities (Active WIP)

- **Zero-copy `mmap-file` and lazy buffer views (`read file (plain)` 19.60 ms vs PyArrow `pa.memory_map` 0.37 ms; `read in-memory bytes (plain)` 2.60 ms vs PyArrow unvalidated 0.05 ms):** Alien's `mmap-file` copies the file into a GC-managed string and eagerly validates FlatBuffers/UTF-8 offsets. True zero-copy foreign-memory views are Active WIP.
- **Compressed IPC decode (`LZ4_FRAME`, `ZSTD`):** Pure-Alien LZ4/Zstd frame decompression (`lib/lz4.aln`, `lib/zstd.aln`) and multi-batch decompression scheduling are Active WIP.
