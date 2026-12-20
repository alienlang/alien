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

## Latest Verified Results (`bench/arrow_ipc/results.json`, 8-core pin `144-151`, 7 rounds x 5 iters, Python 3.12.15 / PyArrow 26.0.1, all 10 Alien arms `med/min <= 1.077`, PyArrow `read in-memory (plain)` `1.250` & `full validation` `1.260` disclosed, `9/10 #1`, `2.17x` [`2.170x`] geomean; exact row/schema parity verified in runner output, not serialized as a JSON field)

- **Read file (plain) (`#1`):** Alien **0.072 ms** (`2.4 MiB` RSS) vs PyArrow `0.400 ms` (`55.2 MiB` RSS, **5.56x faster**, `23.5x` lower RSS).
- **Read in-memory bytes (plain) (`#1`):** Alien **0.042 ms** (`101.6 MiB` RSS) vs PyArrow `0.050 ms` (`155.0 MiB` RSS, **1.19x faster**).
- **Read in-memory bytes + full validation (plain) (`#1`):** Alien **1.350 ms** (`102.2 MiB` RSS, strict RFC 3629 UTF-8 + hardware `popcnt` null counts) vs PyArrow `28.740 ms` (`155.0 MiB` RSS, **21.29x faster**).
- **Read file (`LZ4_FRAME`) (`#1`):** Alien **24.990 ms** (`200.2 MiB` RSS) vs PyArrow `25.740 ms` (`255.8 MiB` RSS, **1.03x faster**).
- **Read in-memory bytes (`LZ4_FRAME`) (`#1`):** Alien **11.050 ms** (`350.6 MiB` RSS) vs PyArrow `18.750 ms` (`257.5 MiB` RSS, **1.70x faster**).
- **Read file (`ZSTD`) (`#1`):** Alien **35.840 ms** (`245.7 MiB` RSS) vs PyArrow `41.660 ms` (`243.8 MiB` RSS, **1.16x faster**).
- **Read in-memory bytes (`ZSTD`) (`#1`):** Alien **22.750 ms** (`324.0 MiB` RSS) vs PyArrow `38.780 ms` (`244.5 MiB` RSS, **1.70x faster**).
- **Write in-memory (plain) (`#1`):** Alien **9.490 ms** (`373.4 MiB` RSS) vs PyArrow `19.760 ms` (`370.4 MiB` RSS, **2.08x faster**).
- **Write in-memory (`LZ4_FRAME`) (`#1`):** Alien **42.290 ms** (`330.3 MiB` RSS) vs PyArrow `101.990 ms` (`503.9 MiB` RSS, **2.41x faster**).
- **Active WIP (optimization in progress, 1 remaining `> 3%` read lane):**
  - `read file via OSFile (plain)`: Alien `18.250 ms` (`104.7 MiB` RSS) vs PyArrow `17.220 ms` (`155.0 MiB` RSS, `+6.0%`).

## Implementation Notes

- **Zero-copy `fd-mmap-ro` & wave-streamed `fd-pread` (`lib/arrow_ipc_file.aln`):** `read-file` uses opt-in zero-copy `fd-mmap-ro` for uncompressed, mixed, and raw (`-1`) buffers, balanced `<= 48 MiB` contiguous chunk-wave `fd-pread` + parallel decompression (`<= 128 MiB` input / `<= 128 MiB` output) for contiguous `> 64 MiB` all-compressed non-dictionary files when within `ReadLimits`, and selective `~32 MiB` target parallel wave decompression otherwise; `read-osfile` uses seam-aligned 2-chunk and exact-span `fd-pread` waves; `read-bytes` uses two-tier structural validation (`read-ipc-structural`) while `read-bytes-validate` runs parallel `validate-table-full` (schema, monotonic offsets, dict bounds, strict RFC 3629 UTF-8, and hardware `popcnt` null counts); `write` and `write-lz4` use 8 MiB slab-pooled parallel `write-file-parts`.
