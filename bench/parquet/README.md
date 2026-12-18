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

## Latest Verified Results (`bench/parquet/results.json`, 8-core pin `128-135`, 5 reps; noise caveats disclosed)

- **Alien `-O2` 8-core wins 9 of 11 projections cleanly (10 of 11 by median)** against PyArrow 26.0.1 8-core and `parquet-go` 1-core with exact full-column SHA-256 parity (note: PyArrow 8c shows bimodal `med/min 1.45-1.98` on `plain:i/d/s`, `zstd:i`, and `dict:i`; Alien 8c is `med/min 1.19` on `plain:i` and `<= 1.12` elsewhere):
  - `plain:i`: Alien 8c **3.65 ms** (`med/min 1.19`) vs PyArrow 8c 10.23 ms (2.80x by median; PyArrow min `6.14 ms`)
  - `plain:d`: Alien 8c **2.93 ms** vs PyArrow 8c 9.80 ms (3.35x by median; PyArrow min `5.57 ms`)
  - `plain:j`: Alien 8c **2.86 ms** vs PyArrow 8c 5.96 ms (2.08x faster)
  - `plain:s`: Alien 8c **3.48 ms** vs PyArrow 8c 28.67 ms (8.24x by median on a bimodal PyArrow arm; **4.17x** against PyArrow's fastest sample `14.50 ms`)
  - `plain:all`: Alien 8c **20.61 ms** vs PyArrow 8c 27.03 ms (1.31x faster); Alien 1c **45.35 ms** vs PyArrow 1c 93.23 ms (2.06x faster)
  - `snappy:i`: Alien 8c **3.87 ms** vs PyArrow 8c 9.36 ms (2.42x faster); Alien 1c **8.10 ms** vs PyArrow 1c 19.79 ms (2.44x faster)
  - `snappy:all`: Alien 8c **32.99 ms** vs PyArrow 8c 44.20 ms (1.34x faster); Alien 1c **161.36 ms** vs PyArrow 1c 199.55 ms (1.24x faster)
  - `dict:all`: Alien 8c **13.10 ms** vs PyArrow 8c 34.30 ms (2.62x faster); Alien 1c **60.50 ms** vs PyArrow 1c 101.92 ms (1.68x faster)
  - `zstd:i`: Alien 8c **15.55 ms** (min `15.24 ms`, `med/min 1.020`) beats both noisy PyArrow 8c median (**27.20 ms**, `1.75x`) and PyArrow fastest sample (`16.72 ms`); Alien 1c **63.42 ms** trails PyArrow 1c **34.48 ms** (**Active WIP**).
  - `dict:i` (noisy rival median): Alien 8c **3.37 ms** (`med/min 1.114`) beats PyArrow 8c median (**4.74 ms**, `1.41x`), and Alien's fastest sample (`3.02 ms`) beats PyArrow's fastest sample (`3.27 ms`), though Alien's median (`3.37 ms`) is slightly above PyArrow's min; Alien 1c **12.47 ms** beats PyArrow 1c **13.22 ms** (`1.06x`).
- `zstd:all` 8c **69.02 ms** trails PyArrow 8c **48.97 ms** (**Active WIP**); Alien 1c **325.30 ms** trails PyArrow 1c **202.80 ms** (**Active WIP**).

## Open Compiler Optimization Opportunities (Active WIP)

- **Single-column 1-core plain decode (`plain:{i,d,j}` 1c)**: Alien's `mmap-file` copies file data onto the GC heap, and the timed decode following the warmup triggers a major GC cycle copying live warmup buffers (~35 ms). Zero-copy file views and generational/region-scoped scratch buffers are Active WIP.
- **Zstd page decompression (`zstd:all` 8c 69.02 vs 48.97 ms; `zstd:i` 1c 63.42 vs 34.48 ms; `zstd:all` 1c 325.30 vs 202.80 ms)**: Pure-Alien Zstd page decompression (`lib/zstd.aln`) remains Active WIP across both 1c and 8c Zstd projections to close the remaining gap against C `libzstd`.
