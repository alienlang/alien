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

## Latest Verified Results (`bench/parquet/results.json`, 1-core `144` / 8-core `144-151`, 5 reps; noise caveats disclosed)

- **Alien `-O2` wins 8 of 11 projections on 8-core (`1.73x` [`1.725x`] equal-projection geomean vs PyArrow 26.0.1 8-core) and 9 of 11 projections on 1-core** with exact full-column SHA-256 parity against PyArrow 26.0.1 and `parquet-go` 1-core (note: 8c `med/min > 1.15` variance on Alien `plain:i` `1.22`, `plain:j` `1.26`, `snappy:i` `1.33`, `dict:i` `1.41` and PyArrow `plain:i` `1.59`, `plain:j` `1.31`, `plain:s` `1.42`, `zstd:i` `1.91`, `dict:i` `1.19`; 1c Alien `med/min <= 1.16` across all 11 projections):
  - `plain:i`: Alien 8c **3.11 ms** (`min 2.55 ms`) vs PyArrow 8c `6.95 ms` (`min 4.36 ms`, **2.24x**); Alien 1c **10.45 ms** vs PyArrow 1c `13.10 ms` (**1.25x**).
  - `plain:d`: Alien 8c **3.81 ms** (`min 3.40 ms`) vs PyArrow 8c `4.64 ms` (`min 4.38 ms`, **1.22x**); Alien 1c **10.67 ms** vs PyArrow 1c `14.91 ms` (**1.40x**).
  - `plain:j`: Alien 8c **3.30 ms** (`min 2.62 ms`) vs PyArrow 8c `7.20 ms` (`min 5.50 ms`, **2.18x**); Alien 1c **10.31 ms** vs PyArrow 1c `11.22 ms` (**1.09x**).
  - `plain:s`: Alien 8c **3.81 ms** (`min 3.64 ms`) vs PyArrow 8c `21.93 ms` (`min 15.48 ms`, **5.76x**); Alien 1c **21.10 ms** vs PyArrow 1c `59.34 ms` (**2.81x**).
  - `plain:all`: Alien 8c **12.32 ms** vs PyArrow 8c `25.78 ms` (**2.09x**); Alien 1c **56.61 ms** vs PyArrow 1c `91.92 ms` (**1.62x**).
  - `snappy:all`: Alien 8c **33.03 ms** vs PyArrow 8c `46.09 ms` (**1.40x**); Alien 1c **169.62 ms** vs PyArrow 1c `200.84 ms` (**1.18x**).
  - `dict:all`: Alien 8c **12.27 ms** vs PyArrow 8c `34.91 ms` (**2.85x**); Alien 1c **43.92 ms** vs PyArrow 1c `102.26 ms` (**2.33x**).
  - `zstd:i`: Alien 8c **9.87 ms** (`min 9.55 ms`, `med/min 1.03`) beats both PyArrow 8c median (`18.99 ms`, **1.92x**) and PyArrow min (`9.93 ms`); Alien 1c `35.90 ms` trails PyArrow 1c `34.78 ms` (`+3.2%`, **Active WIP**).
  - `snappy:i` (`+1.5%` 8c near-tie): Alien 8c `5.05 ms` (`min 3.81 ms` beats PyArrow min `4.84 ms`) vs PyArrow 8c `4.98 ms`; Alien 1c **9.87 ms** beats PyArrow 1c `17.80 ms` (**1.80x**).
  - `dict:i` (8c **Active WIP**; 1c `#1`): Alien 8c `3.98 ms` (`min 2.82 ms`, `med/min 1.41`) trails PyArrow 8c `3.18 ms` (`+25.0%`); Alien 1c **9.64 ms** beats PyArrow 1c `12.76 ms` (**1.32x**).
  - `zstd:all` (**Active WIP**): Alien 8c `52.69 ms` (`min 46.77 ms`) trails PyArrow 8c `49.17 ms` (`+7.2%`); Alien 1c `219.58 ms` trails PyArrow 1c `201.40 ms` (`+9.0%`).

## Open Compiler Optimization Opportunities (Active WIP)

- **Zstd page decompression (`zstd:all` 8c `52.69` vs `49.17 ms` [`+7.2%`], 1c `219.58` vs `201.40 ms` [`+9.0%`]; `zstd:i` 1c `35.90` vs `34.78 ms` [`+3.2%`]) and 8-core `dict:i` (`3.98` vs `3.18 ms`):** Pure-Alien Zstd page decompression (`lib/zstd.aln`) and short-projection 8-core dispatch variance remain Active WIP to close the final single-digit gap against C `libzstd` and PyArrow 8c.
