# Arrow IPC Benchmark (`bench/arrow_ipc/`)

Pinned, interleaved head-to-head benchmark comparing Alien's pure-stdlib Arrow IPC reader and writer (`lib/data/arrow_ipc*.aln`, `-O2`) against PyArrow (Arrow C++ 26.0.1) over 3,000,000-row (~100 MiB) UNCOMPRESSED, LZ4_FRAME, and ZSTD IPC files.

## Reproducing

Run from the repository root with `build/` on `PATH`:

```sh
export PATH="$PWD/build:$PATH"
ALIEN_PYTHON_BIN=/path/to/venv/bin/python3 \
  ./bench/arrow_ipc/run_bench.aln --out-json bench/arrow_ipc/results.json /tmp/alien_arrow_ipc_bench 3 5 80-87
```

Optional overrides: `ALIEN_PYTHON_BIN`, `ALIEN_OUT_JSON`.

## Latest Verified Results (`bench/arrow_ipc/results.json`, 8-core pin `22-29`, 7 rounds x 5 iters, Python 3.12.15 / PyArrow 26.0.1, all 10 Alien arms `med/min <= 1.125`, PyArrow `read file (plain)` `1.625`, `read file (LZ4_FRAME)` `1.520`, and `read in-memory bytes (LZ4_FRAME)` `1.295` disclosed, `10/10 #1`, `2.98x` [`2.979x`] geomean; exact row/schema parity verified in runner output, not serialized as a JSON field)

- **Read file (plain) (`#1`):** Alien **0.072 ms** (`2.3 MiB` RSS) vs PyArrow `0.520 ms` (`56.1 MiB` RSS, **7.22x faster**, `24.4x` lower RSS).
- **Read file via OSFile (plain) (`#1`):** Alien **13.400 ms** (`104.7 MiB` RSS) vs PyArrow `14.050 ms` (`153.6 MiB` RSS, **1.05x faster**).
- **Read in-memory bytes (plain) (`#1`):** Alien **0.036 ms** (`101.6 MiB` RSS) vs PyArrow `0.040 ms` (`155.2 MiB` RSS, **1.11x faster**).
- **Read in-memory bytes + full validation (plain) (`#1`):** Alien **0.754 ms** (`102.2 MiB` RSS, strict RFC 3629 UTF-8 + hardware `popcnt` null counts) vs PyArrow `25.740 ms` (`155.2 MiB` RSS, **34.14x faster**).
- **Read file (`LZ4_FRAME`) (`#1`):** Alien **18.290 ms** (`210.9 MiB` RSS) vs PyArrow `22.440 ms` (`255.0 MiB` RSS, **1.23x faster**).
- **Read in-memory bytes (`LZ4_FRAME`) (`#1`):** Alien **4.620 ms** (`363.0 MiB` RSS) vs PyArrow `13.010 ms` (`257.1 MiB` RSS, **2.82x faster**).
- **Read file (`ZSTD`) (`#1`):** Alien **22.200 ms** (`193.9 MiB` RSS) vs PyArrow `31.890 ms` (`241.4 MiB` RSS, **1.44x faster**).
- **Read in-memory bytes (`ZSTD`) (`#1`):** Alien **11.250 ms** (`324.2 MiB` RSS) vs PyArrow `29.830 ms` (`243.7 MiB` RSS, **2.65x faster**).
- **Write in-memory (plain) (`#1`):** Alien **3.070 ms** (`372.8 MiB` RSS) vs PyArrow `12.200 ms` (`371.2 MiB` RSS, **3.97x faster**).
- **Write in-memory (`LZ4_FRAME`) (`#1`):** Alien **25.660 ms** (`354.8 MiB` RSS) vs PyArrow `94.110 ms` (`498.6 MiB` RSS, **3.67x faster**).

### Follow-Up Capture Note (Published JSON Held, Active WIP)

A separate single follow-up capture at [`77070644d4`](https://github.com/alienlang/alien/commit/77070644d4037fb4e75c27fe593f8b0a37f7eafc) (Python 3.14.11 / PyArrow 27.0.0, different 8-core CPU set, published `results.json` held) measured a **2.277x** geomean (down from the published `2.979x`):

- `read file (LZ4_FRAME)` trailed PyArrow (`0.777x`, `20.42` vs `15.86 ms`).
- `read in-memory bytes (plain)` tied PyArrow (`1.000x`, `0.04` vs `0.04 ms`).
- `write in-memory (plain)` slowed to `11.55 ms` vs PyArrow `14.99 ms` (`1.298x`, down from `3.974x`).
- Same-host A/B attribution traced the regression to [`56d6b2598e`](https://github.com/alienlang/alien/commit/56d6b2598e4a2d6201dc2fc753ccc6c10e99fcac), which could collect while the caller was still taking over a batch's results. That delayed slab reuse and copied the live compressed chunk. The runtime now collects before each batch instead. A same-host A/B against [`8329369a2a`](https://github.com/alienlang/alien/commit/8329369a2ab9bcd0489c87fa022a0b3cacbad3e5) measured these medians (21 interleaved processes x 5 iterations per arm, AMD EPYC-Genoa). A new matched PyArrow capture is still pending.
  - 8 cores: `write in-memory (plain)` `10.03 -> 2.50 ms` (peak RSS `453 -> 270 MiB`), `read file (LZ4_FRAME)` `20.06 -> 15.18 ms` (`255 -> 210 MiB`).
  - 16 cores: `write in-memory (plain)` `6.28 -> 2.06 ms` (peak RSS `486 -> 309 MiB`), `read file (LZ4_FRAME)` `19.72 -> 15.26 ms` (`260 -> 216 MiB`).

## Implementation Notes

- **Zero-copy `fd-mmap-ro` & wave-streamed `fd-pread` (`lib/data/arrow_ipc_file.aln`):** `read-file` uses opt-in zero-copy `fd-mmap-ro` for uncompressed, mixed, and raw (`-1`) buffers, balanced `<= 48 MiB` contiguous chunk-wave `fd-pread` + parallel decompression (`<= 128 MiB` input / `<= 128 MiB` output) for contiguous `> 64 MiB` all-compressed non-dictionary files when within `ReadLimits`, and selective `~32 MiB` target parallel wave decompression otherwise; `read-osfile` uses seam-aligned 2-chunk and exact-span `fd-pread` waves; `read-bytes` uses two-tier structural validation (`read-ipc-structural`) while `read-bytes-validate` runs parallel `validate-table-full` (schema, monotonic offsets, dict bounds, strict RFC 3629 UTF-8, and hardware `popcnt` null counts); `write` and `write-lz4` use 8 MiB slab-pooled parallel `write-file-parts`.
