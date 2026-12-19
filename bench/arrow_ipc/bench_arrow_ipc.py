"""pyarrow side of the Arrow IPC head-to-head with arrow_ipc (bench/arrow_ipc/bench_arrow_ipc.aln).

Modes: read-file (memory-map the file, then read every batch; Arrow C++ maps lazily and copies nothing),
read-osfile (read the file through pa.OSFile, which loads the buffers), read-bytes (read every batch from bytes
already in memory), read-bytes-validate (the same plus validate(full=True), which checks offsets as the Alien
reader always does, and UTF-8), write and write-lz4 (write the table to an in-memory IPC file, UNCOMPRESSED or LZ4_FRAME), and
gen OUT_DIR (writes the ~100 MB benchmark files: int64, float64, int32 and utf8 columns, 3,000,000 rows in batches
of 262,144, UNCOMPRESSED, LZ4_FRAME and ZSTD). Prints one RESULT line like the Alien side.
Usage: python3 bench/arrow_ipc/bench_arrow_ipc.py <mode> <file.arrow|out-dir> [iterations]
"""
import os
import random
import resource
import sys
import time

import pyarrow as pa
import pyarrow.ipc as ipc


def gen(out_dir):
    n = 3_000_000
    rng = random.Random(42)
    words = ["alpha", "beta", "gamma", "delta", "epsilon", "zeta", "eta", "theta"]
    t = pa.table({"i64": pa.array([rng.randint(-2**62, 2**62) for _ in range(n)], pa.int64()),
                  "f64": pa.array([rng.gauss(0.0, 1e6) for _ in range(n)], pa.float64()),
                  "i32": pa.array([rng.randint(-2**31, 2**31 - 1) for _ in range(n)], pa.int32()),
                  "s": pa.array([rng.choice(words) + str(rng.randint(0, 10**6)) for _ in range(n)])})
    os.makedirs(out_dir, exist_ok=True)
    for name, comp in (("plain", None), ("lz4", "lz4"), ("zstd", "zstd")):
        with pa.OSFile(os.path.join(out_dir, "bench_%s.arrow" % name), "wb") as f:
            with ipc.new_file(f, t.schema, options=ipc.IpcWriteOptions(compression=comp)) as w:
                w.write_table(t, max_chunksize=262144)


def once(mode, path, data, table):
    if mode == "read-file":
        return ipc.open_file(pa.memory_map(path)).read_all().num_rows
    if mode == "read-osfile":
        with pa.OSFile(path) as f:
            return ipc.open_file(f).read_all().num_rows
    if mode == "read-bytes":
        return ipc.open_file(data).read_all().num_rows
    if mode == "read-bytes-validate":
        t = ipc.open_file(data).read_all()
        t.validate(full=True)
        return t.num_rows
    sink = pa.BufferOutputStream()
    comp = "lz4" if mode == "write-lz4" else None
    with ipc.new_file(sink, table.schema, options=ipc.IpcWriteOptions(compression=comp)) as w:
        w.write_table(table, max_chunksize=262144)
    return sink.getvalue().size


def main():
    mode, path = sys.argv[1], sys.argv[2]
    if mode == "gen":
        gen(path)
        return
    k = int(sys.argv[3]) if len(sys.argv) > 3 else 7
    data = pa.py_buffer(open(path, "rb").read()) if mode not in ("read-file", "read-osfile") else None
    table = ipc.open_file(data).read_all() if mode in ("write", "write-lz4") else None
    r0 = resource.getrusage(resource.RUSAGE_SELF)
    ts, check = [], 0
    for _ in range(k):
        t0 = time.perf_counter_ns()
        check = once(mode, path, data, table)
        ts.append(time.perf_counter_ns() - t0)
    r1 = resource.getrusage(resource.RUSAGE_SELF)
    ts.sort()
    cpu = ((r1.ru_utime + r1.ru_stime) - (r0.ru_utime + r0.ru_stime)) * 1000.0 / k
    print("RESULT impl=pyarrow mode=%s iters=%d check=%d median_ms=%.2f min_ms=%.2f cpu_ms=%d rss_kb=%d file=%s"
          % (mode, k, check, ts[k // 2] / 1e6, ts[0] / 1e6, cpu, r1.ru_maxrss, path))


if __name__ == "__main__":
    main()
