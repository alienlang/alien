"""Independent fixture writer and C++ PyArrow benchmark arm. No Python work is timed except entering the reader."""

import hashlib
from pathlib import Path
import sys
import time

import numpy as np
import pyarrow as pa
import pyarrow.dataset as ds
import pyarrow.parquet as pq

COLUMNS = ("i", "d", "j", "s")
FILES = {"plain": ("NONE", False), "snappy": ("SNAPPY", False),
         "zstd": ("ZSTD", False), "dict": ("NONE", True)}


def canonical(arr, name):
    if name == "s":
        return b"".join(len(v).to_bytes(4, "little") + v for v in arr.to_pylist())
    dtype = {"i": "<i8", "d": "<f8", "j": "<i4"}[name]
    return arr.to_numpy().astype(dtype, copy=False).tobytes()


def hashes(batch, names):
    return [hashlib.sha256(canonical(batch[n], n)).digest() for n in names]


def generate(root, rows):
    """Generate 16 equal row groups; 175000 rows/group gives roughly 100 MB plain."""
    root.mkdir(exist_ok=True)
    rng = np.random.Generator(np.random.PCG64(381))
    schema = pa.schema([pa.field(name, typ, nullable=False) for name, typ in
                        zip(COLUMNS, (pa.int64(), pa.float64(), pa.int32(), pa.binary()))])
    palette = [f"{i:04x}".encode() * (1 + i % 4) for i in range(4093)]
    accum = {"all": hashlib.sha256(), **{n: hashlib.sha256() for n in COLUMNS}}
    writers = {name: pq.ParquetWriter(root / f"{name}.parquet", schema, compression=codec,
                                      use_dictionary=dictionary, data_page_version="2.0")
               for name, (codec, dictionary) in FILES.items()}
    try:
        for g in range(16):
            ids = rng.integers(0, len(palette), rows, dtype=np.int32)
            i = (ids.astype(np.int64) - 2046) * 0x235371ac35
            j = (ids - 2046) * 0x1ff3f
            d = (ids.astype(np.float64) - 2046.0) * 0.125
            # Exercise full-width signed lanes while keeping the dictionary fit in a single page.
            i[0] = np.iinfo(np.int64).min + g
            i[-1] = np.iinfo(np.int64).max - g
            d[0], d[-1] = -0.0, +0.0
            batch = pa.Table.from_arrays([i, d, j, [palette[x] for x in ids]], schema=schema)
            chunk_hashes = hashes(batch, COLUMNS)
            for n, h in zip(COLUMNS, chunk_hashes):
                accum[n].update(h)
                accum["all"].update(h)
            for writer in writers.values():
                writer.write_table(batch, row_group_size=rows)
    finally:
        for writer in writers.values():
            writer.close()
    for n, h in accum.items():
        (root / f"{n}.sha256").write_text(h.hexdigest() + "\n", encoding="ascii")
    print(f"Generated {16 * rows} rows in each of {len(writers)} files with PyArrow {pa.__version__}")


def measure(file, name, cores):
    """Parallel row-group scan on the same CPU mask as Alien, with one untimed warm-up."""
    pa.set_cpu_count(cores)
    pa.set_io_thread_count(cores)
    names = COLUMNS if name == "all" else (name,)
    source = ds.dataset(file, format="parquet")
    meta = pq.read_metadata(file)
    groups = [meta.row_group(i).num_rows for i in range(meta.num_row_groups)]
    warm = source.to_table(columns=list(names), use_threads=cores > 1)
    assert warm.num_rows == sum(groups)
    del warm
    start = time.perf_counter_ns()
    table = source.to_table(columns=list(names), use_threads=cores > 1)
    elapsed = time.perf_counter_ns() - start
    assert table.num_rows == sum(groups)
    root, offset = hashlib.sha256(), 0
    for count in groups:
        for h in hashes(table.slice(offset, count), names):
            root.update(h)
        offset += count
    print(root.hexdigest(), elapsed)


if __name__ == "__main__":
    if sys.argv[1] == "gen":
        generate(Path(sys.argv[2]), int(sys.argv[3]) if len(sys.argv) > 3 else 175000)
    elif sys.argv[1] == "read":
        measure(sys.argv[2], sys.argv[3], int(sys.argv[4]))
    else:
        raise SystemExit("usage: baseline.py gen DIR [ROWS_PER_GROUP] | read FILE COLUMN CORES")
