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

## Latest Verified Results (`bench/parquet/results.json`, 1-core `72` / 8-core `72-79`, 5 reps; multi-run & noise caveats disclosed)

- **Alien `-O2` wins 11 of 11 projections by median in the committed run on 8-core (10 of 11 in Run 1 and an independent rerun; 10 of 11 at min-vs-min; `2.29x` [`2.287x`] equal-projection geomean vs PyArrow `27.0.0` 8-core, up from `1.987x` vs PyArrow `26.0.1`; 4-run 8c geomean range `[1.850x, 2.287x, 2.655x, 1.915x]`), 9 of 11 projections on 1-core (`1.49x` [`1.491x`] geomean, up from `1.418x`; `9/11` in Runs 1-3, `8/11` in Run 4 where `plain:j` 1c was `0.976x`), and `53.96x` geomean vs `parquet-go` 1-core** with exact 11/11 full-column SHA-256 parity (`Python 3.14.11`, PyArrow `27.0.0`, Go `1.27.4`). Across 4 independent quiet confirmatory runs (8-core blocks `120-127`, `72-79`, `144-151`, `32-39`), `snappy:i` 8c won 4/4 (`1.49x`, `1.05x`, `3.40x`, `1.25x`) and `zstd:i` 8c is a noise-sensitive near-tie that won 3/4 (`0.988x`, `1.828x`, `2.001x`, `1.009x`; min-vs-min `0.974x` at `8.36 vs 8.15 ms`; Alien 8c medians `8.53-8.65 ms` across Runs 1-4 vs prior `12.73 ms`). Variance disclosure: all 11 1-core Alien arms have `med/min <= 1.17`; 8c `med/min > 1.15` caveats on Alien (`plain:i` `1.25`, `plain:d` `1.32`, `plain:all` `1.57`, `snappy:i` `1.79`, `dict:i` `1.22`, `snappy:all` `1.30`) and PyArrow (`plain:i` `1.83`, `plain:d` `1.91`, `plain:j` `1.80`, `plain:s` `1.22`, `zstd:i` `1.92`, `dict:i` `1.19`, `snappy:all` `1.25`) disclosed:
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

- **1-core Zstd page decompression (`zstd:i` 1c `39.02` vs `27.99 ms` [`+39.4%`]; `zstd:all` 1c `187.07` vs `171.20 ms` [`+9.3%`]) and 8-core `zstd:i` min floor (`8.36` vs PyArrow min `8.15 ms`, `0.974x` min-vs-min; 3/4 median wins `0.988x`, `1.828x`, `2.001x`, `1.009x`):** Single-threaded Zstd page decompression in `lib/data/parquet.aln` + `lib/zstd.aln` remains Active WIP to flip 1-core Zstd projections to `#1` and widen the 8-core `zstd:i` margin past the `8.15 ms` min floor.
- **8-core `dict:all` scaling (`13.07 -> 14.34 ms`, `+9.7%` vs prior load `15-20` capture; Active WIP):** While 1-core `dict:all` sped up `2.99x` (`61.77 -> 20.69 ms`, beating PyArrow 1c by `3.15x`), 8-core `dict:all` moved from `13.07` to `14.34 ms` (still `#1` vs PyArrow `17.37 ms` at `1.21x`, but reducing 8c scaling from `4.73x` to `1.44x`); flagged for matched-load bisect to recover full multi-core scaling.
