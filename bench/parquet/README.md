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
The before and after Alien workers use the same `-O2` compiler and driver. A
flat pre-Wave-3J before library (`parquet.aln` at its top level) gets a scratch
copy of the driver with `(import data.<mod>` spelled `(import <mod>`; a tree with
both or neither layout is rejected before anything is timed. The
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

## Latest Verified Results (`bench/parquet/results.json`, 1-core `116` / 8-core `116-123`, 5 reps; noise caveats disclosed)

- **Alien `-O2` wins 9 of 11 projections on 8-core (`1.99x` [`1.987x`] equal-projection geomean vs PyArrow 26.0.1 8-core) and 9 of 11 projections on 1-core (`1.42x` [`1.418x`] geomean)** with exact full-column SHA-256 parity against PyArrow 26.0.1 and `parquet-go` 1-core (note: all 11 1-core Alien arms have `med/min <= 1.11` and 10 of 11 8-core Alien arms have `med/min <= 1.15`; 8c `med/min > 1.15` variance on Alien `zstd:i` `1.28` and PyArrow `plain:i` `1.32`, `plain:j` `2.11`, `plain:s` `2.03`, `snappy:i` `1.16`, `dict:i` `1.17` disclosed):
  - `plain:i`: Alien 8c **2.77 ms** (`min 2.72 ms`) vs PyArrow 8c `8.41 ms` (`min 6.37 ms`, **3.04x**); Alien 1c **9.44 ms** vs PyArrow 1c `12.67 ms` (**1.34x**).
  - `plain:d`: Alien 8c **2.46 ms** (`min 2.22 ms`) vs PyArrow 8c `6.97 ms` (`min 6.53 ms`, **2.84x**); Alien 1c **9.62 ms** vs PyArrow 1c `13.82 ms` (**1.44x**).
  - `plain:j`: Alien 8c **2.53 ms** (`min 2.33 ms`) vs PyArrow 8c `6.95 ms` (`min 3.29 ms`, **2.75x**); Alien 1c **9.10 ms** vs PyArrow 1c `10.56 ms` (**1.16x**).
  - `plain:s`: Alien 8c **3.95 ms** (`min 3.75 ms`) vs PyArrow 8c `29.84 ms` (`min 14.71 ms`, **7.56x**); Alien 1c **16.30 ms** vs PyArrow 1c `57.82 ms` (**3.55x**).
  - `plain:all`: Alien 8c **13.11 ms** vs PyArrow 8c `23.25 ms` (**1.77x**); Alien 1c **57.60 ms** vs PyArrow 1c `92.38 ms` (**1.60x**).
  - `snappy:all`: Alien 8c **32.48 ms** vs PyArrow 8c `47.61 ms` (**1.47x**); Alien 1c **170.06 ms** vs PyArrow 1c `202.07 ms` (**1.19x**).
  - `dict:i`: Alien 8c **3.18 ms** (`min 3.07 ms`, `med/min 1.04`) flips `#1` vs PyArrow 8c `6.27 ms` (`min 5.39 ms`, **1.97x**); Alien 1c **12.71 ms** beats PyArrow 1c `13.22 ms` (**1.04x**).
  - `dict:all`: Alien 8c **13.07 ms** vs PyArrow 8c `30.99 ms` (**2.37x**); Alien 1c **61.77 ms** vs PyArrow 1c `103.69 ms` (**1.68x**).
  - `zstd:all`: Alien 8c **46.40 ms** (`min 46.19 ms`, `med/min 1.00`) flips `#1` vs PyArrow 8c `47.37 ms` (`min 46.60 ms`, **1.02x**); Alien 1c `222.78 ms` trails PyArrow 1c `204.00 ms` (`+9.2%`, **Active WIP**).
  - `snappy:i` (8c **Active WIP**; 1c `#1`): Alien 8c `5.57 ms` (`min 5.41 ms`) trails PyArrow 8c `5.34 ms` (`+4.3%`); Alien 1c **9.06 ms** beats PyArrow 1c `18.90 ms` (**2.09x**).
  - `zstd:i` (**Active WIP**): Alien 8c `12.73 ms` (`min 9.96 ms` beats PyArrow min `10.18 ms`, `med/min 1.28`) trails PyArrow 8c median `11.40 ms` (`+11.7%`); Alien 1c `38.26 ms` trails PyArrow 1c `35.24 ms` (`+8.6%`).

## Open Compiler Optimization Opportunities (Active WIP)

- **Zstd page decompression (`zstd:i` 8c `12.73` vs `11.40 ms` [`+11.7%`] & 1c `38.26` vs `35.24 ms` [`+8.6%`]; `zstd:all` 1c `222.78` vs `204.00 ms` [`+9.2%`]) and 8-core `snappy:i` (`5.57` vs `5.34 ms` [`+4.3%`]):** Pure-Alien Zstd page decompression (`lib/zstd.aln`) and short-projection 8-core dispatch overhead remain Active WIP to close the final single-digit gap against C `libzstd` and PyArrow.
