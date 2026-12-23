# XLSX Spreadsheet & Formula DAG Benchmark (`bench/xlsx/`)

Pinned, interleaved head-to-head benchmark comparing Alien's pure-stdlib OOXML `.xlsx` writer, reader, and topological formula DAG evaluator (`lib/doc/xlsx*.aln`, `-O2 --strict-types`) against Python `openpyxl` (3.1.5, default and streaming `write_only`/`read_only` modes) on a 50,000-row x 12-column financial workbook (600,018 cells, 100,006 formulas), verified bit-exact by SHA-256.

## Reproducing

Run from the repository root with `build/` on `PATH`:

```sh
export PATH="$PWD/build:$PATH"
ALIEN_PYTHON_BIN=/path/to/venv/bin/python3 \
  ./bench/xlsx/run.aln --out-json bench/xlsx/results.json /tmp/alien_xlsx_bench 5 50000 80-87
```

Optional overrides: `ALIEN_PYTHON_BIN`, `ALIEN_OUT_JSON`.

## Latest Verified Results (`bench/xlsx/results.json`, 8-core pin)

- **Write (600,018 cells, exact SHA-256):**
  - Alien `-O2` (DEFLATE L1, SST): **343.21 ms (#1, 15.61x faster than openpyxl default 5356.51 ms, 13.42x faster than `write_only=True` 4606.03 ms)**.
  - Alien `-O2` (DEFLATE L6, SST): **1158.69 ms** (4.62x faster than openpyxl default, smaller 3.22 MiB file).
- **Read (600,018 cells, exact SHA-256 on both openpyxl-written and Alien-written files):**
  - Alien `-O2` (openpyxl file): **436.92 ms (#1, 12.11x faster than openpyxl default 5293.25 ms, 8.67x faster than `read_only=True` 3786.33 ms)**.
  - Alien `-O2` (Alien L1 file): **481.05 ms (#1, 4.05x faster than `read_only=True` 1949.18 ms)**.
- **Formula DAG Evaluation (100,006 formulas, exact SHA-256 vs Python ground truth):**
  - Alien `-O2`: **504.78 ms** (273.3 MiB peak RSS).

## Open Compiler Optimization Opportunities (Active WIP)

- Alien ranks #1 on every compared write and read workload. Streaming row-wise XML/DEFLATE emission to bring write/read peak RSS down toward streaming-mode footprints (~40 MiB) and parallel worksheet chunk parsing remain Active WIP.
