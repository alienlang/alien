# Parquet decoder benchmark

The fixture has 16 equal row groups. It includes signed INT64 (including the
full-width extrema), INT32, DOUBLE (including both signed zeros), and variable
length BYTE_ARRAY. The four files store the same rows with PLAIN, Snappy PLAIN,
Zstd PLAIN, and uncompressed RLE dictionary encoding. At the default 175,000
rows per group the plain file is about 95 MB. Use fewer rows for smoke tests.

From the repository root, with `build/alien` and `build/alien-run` built:

```sh
export PATH="$PWD/build:$PATH"
d=$(mktemp -d)
mkdir "$d/run"
python3 -m venv "$d/venv"
"$d/venv/bin/pip" install numpy==2.5.5 pyarrow==26.0.1
"$d/venv/bin/python" bench/parquet/baseline.py gen "$d/fixtures"
(cd bench/parquet/go && go build -trimpath -o "$d/parquet-go" .)
# Example assumes CPUs 80 through 87 are available on the same NUMA node.
ALIEN_PARQUET_CORES=8 ./bench/parquet/run.aln --out-json bench/parquet/results.json \
  "$d/fixtures" "$d/run" 80 - "$d/venv/bin/python" "$d/parquet-go" 5
```

Pass `-` for an omitted before library, Python executable, or Go binary. The
PyArrow arm is optional once the fixtures and golden hashes have been generated.
The before and after Alien workers use the same `-O2` compiler and driver. The
1c runs use the first CPU and the 16c runs use the 16 contiguous CPUs starting
there. The 16c label describes affinity, not a promise that every CPU is active:
Alien uses `read-parallel` and its runtime-managed worker pool; PyArrow uses
its dataset scanner with 16 CPU and I/O threads. The independent Go arm uses
`parquet-go`'s typed row reader and runs on one pinned CPU. Its row-oriented
output may cost more to materialize than either column-oriented result.

Each fresh process warms the same projection once. Timings exclude process
startup, reader opening, the warm-up, and digesting, but include decoding and
materializing the selected columns. Arms rotate between samples, and the TSV
includes the observed range. The source arrays independently generate the
expected SHA-256; every timed result must match. For each row group in file
order, each projected column contributes the SHA-256 of its canonical typed
bytes (little-endian numeric bits or `u32 length || bytes`, no nulls in this
fixture). The SHA-256 of the ordered 32-byte digests is the reported checksum.

To check exact packed windows, truncation, dictionary bounds, and unused output
slots independently of the file benchmark:

```sh
build/alien -O2 --strict-types --caps none --lib-dir lib \
  --file bench/parquet/hybrid_check.aln --bin "$d/hybrid-check"
"$d/hybrid-check" --call main
```

## Latest Verified Results (`bench/parquet/results.json`, 8-core pin `128-135`, all Alien rows `med/min <= 1.133`)

- **Alien `-O2` 8-core wins 8 of 11 projections cleanly (10 of 11 by median)** against PyArrow 26.0.1 8-core and `parquet-go` 1-core with exact full-column SHA-256 parity:
  - `plain:i`: Alien 8c **2.82 ms** vs PyArrow 8c 9.50 ms (3.37x faster)
  - `plain:d`: Alien 8c **3.01 ms** vs PyArrow 8c 12.00 ms (3.99x faster)
  - `plain:j`: Alien 8c **2.86 ms** vs PyArrow 8c 5.87 ms (2.05x faster)
  - `plain:s`: Alien 8c **3.69 ms** vs PyArrow 8c 16.89 ms (4.57x faster)
  - `plain:all`: Alien 8c **20.56 ms** vs PyArrow 8c 25.65 ms (1.25x faster); Alien 1c **48.27 ms** vs PyArrow 1c 95.54 ms (1.98x faster)
  - `snappy:i`: Alien 8c **3.78 ms** vs PyArrow 8c 7.62 ms (2.02x faster); Alien 1c **8.23 ms** vs PyArrow 1c 19.00 ms (2.31x faster)
  - `snappy:all`: Alien 8c **33.81 ms** vs PyArrow 8c 45.86 ms (1.36x faster, flipped to `#1`!); Alien 1c **159.15 ms** vs PyArrow 1c 199.44 ms (1.25x faster)
  - `dict:all`: Alien 8c **11.87 ms** vs PyArrow 8c 31.59 ms (2.66x faster); Alien 1c **60.22 ms** vs PyArrow 1c 105.72 ms (1.76x faster)
  - `zstd:i` (noisy rival median): Alien 8c **15.49 ms** (min `15.05 ms`, `med/min 1.029`) vs PyArrow 8c **19.86 ms** median, but `pyarrow-8c` is noisy (`med/min 1.715`) and leads on fastest sample (`11.58` vs `15.05 ms`); Alien 1c **64.37 ms** trails PyArrow 1c **34.82 ms** (**Active WIP**).
  - `dict:i` (noisy rival median): Alien 8c **3.16 ms** (min `3.14 ms`, `med/min 1.008`) vs PyArrow 8c **4.34 ms** median, but `pyarrow-8c` is noisy (`med/min 1.602`) and leads on fastest sample (`2.71` vs `3.14 ms`); Alien 1c **11.27 ms** beats PyArrow 1c **12.52 ms** (`1.11x`).
- `zstd:all` 8c dropped `-44.6%` to **67.22 ms** (vs PyArrow 8c 48.30 ms, **Active WIP**); Alien 1c **323.53 ms** trails PyArrow 1c **201.28 ms** (**Active WIP**).

## Open Compiler Optimization Opportunities (Active WIP)

- **Single-column 1-core plain decode (`plain:{i,d,j}` 1c)**: Alien's `mmap-file` copies file data onto the GC heap, and the timed decode following the warmup triggers a major GC cycle copying live warmup buffers (~35 ms). Zero-copy file views and generational/region-scoped scratch buffers are Active WIP.
- **Zstd page decompression (`zstd:all` 8c 67.22 vs 48.30 ms; `zstd:i` 1c 64.37 vs 34.82 ms; `zstd:all` 1c 323.53 vs 201.28 ms)**: Pure-Alien Zstd page decompression (`lib/zstd.aln`) narrowed the 8c `zstd:all` gap substantially (-44.6% from 121.43 ms) and remains Active WIP across both 1c and 8c Zstd projections to close the remaining gap against C `libzstd`.
