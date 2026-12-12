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

## Latest Verified Results (`bench/parquet/results.json`, 8-core pin)

- **Alien `-O2` 8-core wins 8 of 11 projections** against PyArrow 26.0.1 8-core and `parquet-go` 1-core with exact full-column SHA-256 parity:
  - `plain:i`: Alien 8c **3.91 ms** vs PyArrow 8c 11.27 ms (2.88x faster)
  - `plain:d`: Alien 8c **3.47 ms** vs PyArrow 8c 9.67 ms (2.78x faster)
  - `plain:j`: Alien 8c **2.55 ms** vs PyArrow 8c 11.81 ms (4.64x faster)
  - `plain:s`: Alien 8c **3.88 ms** vs PyArrow 8c 23.12 ms (5.95x faster)
  - `plain:all`: Alien 8c **22.82 ms** vs PyArrow 8c 26.89 ms (1.18x faster); Alien 1c **43.47 ms** vs PyArrow 1c 87.24 ms (2.01x faster)
  - `snappy:i`: Alien 8c **3.93 ms** vs PyArrow 8c 10.82 ms (2.75x faster)
  - `dict:i`: Alien 8c **3.33 ms** vs PyArrow 8c 8.84 ms (2.66x faster); Alien 1c **11.20 ms** vs PyArrow 1c 11.91 ms
  - `dict:all`: Alien 8c **16.54 ms** vs PyArrow 8c 29.60 ms (1.79x faster); Alien 1c **60.53 ms** vs PyArrow 1c 101.49 ms (1.68x faster)
- `zstd:i` 8c is essentially tied (**19.78 ms** vs PyArrow 19.66 ms).

## Open Compiler Optimization Opportunities (Active WIP)

- **Single-column 1-core plain/snappy decode (`plain:{i,d,j}`, `snappy:i` 1c)**: Alien's `mmap-file` copies file data onto the GC heap, and the timed decode following the warmup triggers a major GC cycle copying live warmup buffers (~35 ms). Zero-copy file views and generational/region-scoped scratch buffers are Active WIP.
- **Full-table compressed scans (`snappy:all` 8c 71.47 ms vs PyArrow 46.02 ms; `zstd:all` 8c 121.43 ms vs PyArrow 45.39 ms)**: Pure-Alien Zstd and Snappy page decompressors (`lib/zstd.aln`, `lib/snappy.aln`) remain Active WIP for SIMD/table-lookup and bounds-check elimination passes.
