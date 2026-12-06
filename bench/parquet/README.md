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
# Example assumes CPUs 16 through 31 are available in the same NUMA node.
./bench/parquet/run.aln "$d/fixtures" "$d/run" 16 /path/to/before/lib \
  "$d/venv/bin/python" "$d/parquet-go" 7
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
