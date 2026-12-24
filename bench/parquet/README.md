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
"$d/venv/bin/pip" install numpy==2.5.5 pyarrow==27.0.0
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
`1c` runs use the first logical CPU. Parallel runs use `ALIEN_PARQUET_CORES`
consecutive logical CPUs starting there (1 to 64, default 16). The example and
recorded run both use `8c`. This label describes affinity, not eight distinct
physical cores or continuous use of every CPU. Alien uses `read-parallel` and
its runtime-managed pool. PyArrow sets each of its CPU and I/O pools to the
requested count. The independent Go arm uses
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

## Latest Verified Results (`bench/parquet/results.json`, logical CPU `72` / CPUs `72-79`, 5 reps; multi-run & noise caveats disclosed)

All 11 projections matched the full-column SHA-256 digests. Ratios give each projection equal weight. The recorded run used Python 3.14.11, PyArrow 27.0.0 and Go 1.27.4. One-minute load rose from `27.81` to `38.17`.

- **PyArrow, `8c`:** Alien led on all 11 medians (`2.287x` geometric mean), but only 10 minimums. The earlier PyArrow 26.0.1 comparison gave `1.987x`.
  - Four runs on CPU blocks `120-127`, `72-79`, `144-151` and `32-39` gave geometric means of `1.850x`, `2.287x`, `2.655x` and `1.915x`. The second run is checked in. Run 1 and a separate rerun each had 10 wins.
  - `snappy:i` won all four runs (`1.49x`, `1.05x`, `3.40x`, `1.25x`).
  - `zstd:i` won three. Alien medians ranged from `8.53` to `8.65 ms`, compared with `12.73 ms` previously. See the minimum-time caveat below.
- **PyArrow, `1c`:** Alien led on nine medians (`1.491x` geometric mean, previously `1.418x`). The first three runs had nine wins. Run 4 had eight because `plain:j` fell to `0.976x`.
- **parquet-go, `1c`:** Alien's geometric mean speedup was `53.96x`. The Go reader materializes rows rather than columns.
- **Variation:** All Alien `1c` median-to-minimum ratios were at most `1.17`. The following `8c` ratios exceeded `1.15`:
  - Alien: `plain:i` 1.25, `plain:d` 1.32, `plain:all` 1.57, `snappy:i` 1.79, `dict:i` 1.22, `snappy:all` 1.30.
  - PyArrow: `plain:i` 1.83, `plain:d` 1.91, `plain:j` 1.80, `plain:s` 1.22, `zstd:i` 1.92, `dict:i` 1.19, `snappy:all` 1.25.
- **Per-projection medians and minimums:**
  - `plain:i`: Alien 8c **2.09 ms** (`min 1.68 ms`) vs PyArrow 8c `6.45 ms` (`min 3.53 ms`, **3.08x**); Alien 1c **7.25 ms** vs PyArrow 1c `9.24 ms` (**1.27x**).
  - `plain:d`: Alien 8c **2.23 ms** (`min 1.69 ms`) vs PyArrow 8c `7.22 ms` (`min 3.78 ms`, **3.24x**); Alien 1c **7.33 ms** vs PyArrow 1c `10.06 ms` (**1.37x**).
  - `plain:j`: Alien 8c **0.61 ms** (`min 0.57 ms`) vs PyArrow 8c `4.95 ms` (`min 2.75 ms`, **8.18x**); Alien 1c **4.20 ms** vs PyArrow 1c `4.37 ms` (**1.04x**; `0.976x` in Run 4, `8/11` 1c vs `9/11` in Runs 1-3).
  - `plain:s`: Alien 8c **2.38 ms** (`min 2.30 ms`) vs PyArrow 8c `13.94 ms` (`min 11.43 ms`, **5.87x**); Alien 1c **12.35 ms** vs PyArrow 1c `44.33 ms` (**3.59x**).
  - `plain:all`: Alien 8c **8.62 ms** (`min 5.49 ms`) vs PyArrow 8c `19.82 ms` (`min 18.15 ms`, **2.30x**); Alien 1c **26.89 ms** vs PyArrow 1c `63.58 ms` (**2.36x**).
  - `snappy:all`: Alien 8c **21.26 ms** (`min 16.36 ms`) vs PyArrow 8c `38.06 ms` (`min 30.38 ms`, **1.79x**); Alien 1c **143.06 ms** vs PyArrow 1c `170.07 ms` (**1.19x**).
  - `dict:i`: Alien 8c **2.56 ms** (`min 2.10 ms`) vs PyArrow 8c `3.41 ms` (`min 2.87 ms`, **1.33x**); Alien 1c **8.07 ms** vs PyArrow 1c `9.50 ms` (**1.18x**).
  - `dict:all` (8c **Active WIP** scaling check; `#1` vs PyArrow on both 8c and 1c): Alien 8c **14.34 ms** (`min 12.75 ms`; `+9.7%` vs prior `13.07 ms` at load `15.25 -> 16.79`) vs PyArrow 8c `17.37 ms` (`min 16.02 ms`, **1.21x**); Alien 1c **20.69 ms** (`2.99x` faster than prior `61.77 ms`, reducing 8c scaling from `4.73x` to `1.44x`; flagged for matched-load bisect) vs PyArrow 1c `65.16 ms` (**3.15x**).
  - `snappy:i` (8c flipped `#2 -> #1`, 4/4 confirmatory runs; 1c `#1`): Alien 8c **4.66 ms** (`min 2.60 ms`) vs PyArrow 8c `4.89 ms` (`min 4.26 ms`, **1.05x**); Alien 1c **7.36 ms** vs PyArrow 1c `13.30 ms` (**1.81x**).
  - `zstd:all` (8c `#1`; 1c **Active WIP**): Alien 8c **23.89 ms** (`min 23.77 ms`) vs PyArrow 8c `35.08 ms` (`min 31.43 ms`, **1.47x**); Alien 1c `187.07 ms` trails PyArrow 1c `171.20 ms` by `+9.3%` (`0.92x`, **Active WIP**).
  - `zstd:i` (8c noise-sensitive near-tie, **Active WIP**: won 3/4 runs [`0.988x`, `1.828x`, `2.001x`, `1.009x`], min-vs-min `0.974x` at `8.36 vs 8.15 ms`; 1c **Active WIP**): Alien 8c **8.58 ms** (`min 8.36 ms`) vs PyArrow 8c `15.67 ms` (`min 8.15 ms`, **1.83x** median in Run 2, `0.974x` min-vs-min); Alien 1c `39.02 ms` trails PyArrow 1c `27.99 ms` by `+39.4%` (`0.72x`, **Active WIP**).

## Open Compiler Optimization Opportunities (Active WIP)

- **Zstd decompression:** Both single-CPU projections trail PyArrow. The `8c` median for `zstd:i` leads in the recorded run, but the minimum trails PyArrow. See the projection timings above.
- **Dictionary scaling:** `dict:all` remains faster than PyArrow, but the speedup from `1c` to `8c` fell from `4.73x` to `1.44x`. Recheck at matched load before attributing the change to code.
  - `1c` improved from `61.77 ms` to `20.69 ms`.
  - `8c` slowed from `13.07 ms` to `14.34 ms`.
