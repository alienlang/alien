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

## Latest Verified Results (`bench/arrow_ipc/results.json`, 8-core pin `120-127`, 5 rounds x 5 iters, Python 3.12.15 / PyArrow 26.0.1, all Alien arms `med/min <= 1.063`; exact row/schema parity verified in runner output, not serialized as a JSON field)

- **Write in-memory (plain):** Alien **11.70 ms** vs PyArrow 20.38 ms (**1.74x faster**, 199.7 vs 371.5 MiB RSS).
- **Write in-memory (LZ4_FRAME):** Alien **59.10 ms** vs PyArrow 100.23 ms (**1.70x faster**, 455.6 vs 493.5 MiB RSS).
- **Read in-memory bytes + full validation (plain):** Alien **2.10 ms** vs PyArrow 28.68 ms (**13.66x faster**, 101.1 vs 155.0 MiB RSS).
- **Read file via OSFile (plain):** Alien **21.10 ms** (100.3 MiB RSS) vs PyArrow 18.10 ms (254.9 MiB RSS, 2.54x lower RSS).
- **Read compressed (`LZ4_FRAME` / `ZSTD`):** Alien in-memory bytes dropped to **18.00 ms** (`LZ4_FRAME`, `-61.2%` vs prior `46.40 ms`, approaching PyArrow `17.26 ms`) and **55.30 ms** (`ZSTD`, `-17.8%` vs prior `67.30 ms`, vs PyArrow `38.54 ms`); file reads dropped to **36.60 ms** (`LZ4_FRAME`, `-64.7%`, vs `24.23 ms`) and **106.30 ms** (`ZSTD`, vs `42.16 ms`).

## Open Compiler Optimization Opportunities (Active WIP)

- **Zero-copy `mmap-file` and lazy buffer views (`read file (plain)` 21.50 ms vs PyArrow `pa.memory_map` 0.37 ms; `read in-memory bytes (plain)` 2.20 ms vs PyArrow unvalidated 0.05 ms):** Alien's `mmap-file` copies the file into a GC-managed string and eagerly validates FlatBuffers/UTF-8 offsets. True zero-copy foreign-memory views are Active WIP.
- **Compressed IPC decode (`LZ4_FRAME`, `ZSTD`):** Pure-Alien LZ4/Zstd frame decompression (`lib/lz4.aln`, `lib/zstd.aln`) and multi-batch decompression scheduling remain Active WIP.
