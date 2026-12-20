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

## Latest Verified Results (`bench/arrow_ipc/results.json`, 8-core pin `8-15`, 7 rounds x 5 iters, Python 3.12.15 / PyArrow 26.0.1, all 20 arms `med/min <= 1.111`, `6/10 #1`, `1.61x` [`1.606x`] geomean; exact row/schema parity verified in runner output, not serialized as a JSON field)

- **Read file (plain) (`#1`):** Alien **0.071 ms** (`2.3 MiB` RSS) vs PyArrow `0.30 ms` (`43.4 MiB` RSS, **4.2x faster**, `18.6x` lower RSS).
- **Read in-memory bytes (plain) (`#1`):** Alien **0.039 ms** (`101.4 MiB` RSS) vs PyArrow `0.04 ms` (`141.9 MiB` RSS, **1.03x**).
- **Read in-memory bytes + full validation (plain) (`#1`):** Alien **1.39 ms** (`102.1 MiB` RSS, strict RFC 3629 UTF-8 + hardware `popcnt` null counts) vs PyArrow `22.89 ms` (`141.9 MiB` RSS, **16.5x faster**).
- **Read in-memory bytes (`ZSTD`) (`#1`):** Alien **24.38 ms** (`324.4 MiB` RSS) vs PyArrow `38.72 ms` (`236.8 MiB` RSS, **1.59x faster**).
- **Write in-memory (plain) (`#1`):** Alien **10.24 ms** (`373.3 MiB` RSS) vs PyArrow `18.73 ms` (`365.6 MiB` RSS, **1.83x faster**).
- **Write in-memory (`LZ4_FRAME`) (`#1`):** Alien **42.19 ms** (`330.2 MiB` RSS) vs PyArrow `97.76 ms` (`479.0 MiB` RSS, **2.32x faster**).
- **Active WIP (optimization in progress, 4 remaining `> 3%` read lanes):**
  - `read file via OSFile (plain)`: Alien `19.62 ms` (`118.5 MiB` RSS) vs PyArrow `18.36 ms` (`145.4 MiB` RSS, `+6.9%`).
  - `read in-memory bytes (LZ4_FRAME)`: Alien `13.10 ms` (`350.5 MiB` RSS) vs PyArrow `11.18 ms` (`249.0 MiB` RSS, `+17.2%`).
  - `read file (ZSTD)`: Alien `57.21 ms` (`281.6 MiB` RSS) vs PyArrow `42.03 ms` (`233.7 MiB` RSS, `+36.1%`).
  - `read file (LZ4_FRAME)`: Alien `39.98 ms` (`291.2 MiB` RSS) vs PyArrow `16.15 ms` (`250.3 MiB` RSS, `+147.6%`).

## Implementation Notes

- **Zero-copy `fd-mmap-ro` & wave-streamed `fd-pread` (`lib/arrow_ipc_file.aln`):** `read-file` uses opt-in zero-copy `fd-mmap-ro` for uncompressed, mixed, and raw (`-1`) buffers, balanced `<= 48 MiB` contiguous chunk-wave `fd-pread` + parallel decompression (`<= 128 MiB` input / `<= 128 MiB` output) for contiguous `> 64 MiB` all-compressed non-dictionary files when within `ReadLimits`, and selective `~32 MiB` target parallel wave decompression otherwise; `read-osfile` uses seam-aligned 2-chunk and exact-span `fd-pread` waves; `read-bytes` uses two-tier structural validation (`read-ipc-structural`) while `read-bytes-validate` runs parallel `validate-table-full` (schema, monotonic offsets, dict bounds, strict RFC 3629 UTF-8, and hardware `popcnt` null counts); `write` and `write-lz4` use 8 MiB slab-pooled parallel `write-file-parts`.
