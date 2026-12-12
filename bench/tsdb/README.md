# TSDB Gorilla Time-Series Benchmark (`bench/tsdb/`)

Pinned, rotated, interleaved six-language benchmark comparing Alien (`lib/tsdb*.aln`, `-O2`) against C11 (`-O3`, verified clean under ASan + UBSan + LSan), Rust (`-O`), Go, Node.js, and Python across three workloads with full canonical SHA-256 parity:

- **`compress`:** Gorilla delta-of-delta timestamp and XOR float64 compression of 1,000,000 telemetry samples (6.12x ratio, 2.61 B/sample).
- **`decompress`:** Full decompression of 1,000,000 samples plus range aggregate.
- **`query`:** 1,000-series label query, rate calculation, and 1-minute rollup (single-core `alien` and 8-core `pmap-vec` `alien-par`).

## Reproducing

Run from the repository root with `build/` on `PATH`:

```sh
export PATH="$PWD/build:$PATH"
./bench/tsdb/run.aln --rounds 9 --reps 5 --cpu 80 --par-cpus 80-87 --out-json bench/tsdb/results.json
```

Optional overrides: `ALIEN_CC` / `ALIEN_GCC`, `ALIEN_SANITIZER_CC`, `ALIEN_PYTHON_BIN`, `ALIEN_OUT_JSON`.

## Latest Verified Results (`bench/tsdb/results.json`, CPU 80 / 80-87)

- **`query`:** Alien 8-core (`alien-par`) **3.69 ms (#1, 1.56x faster than C 5.76 ms)**; Alien 1-core **17.16 ms** vs C 5.76 ms, Rust 7.52 ms, Go 9.61 ms, Node 32.98 ms, Python 838.71 ms.
- **`decompress`:** Alien **15.14 ms (1,057 MB/s)** vs C 8.96 ms, Rust 10.04 ms, Go 12.00 ms, Node 44.45 ms, Python 894.07 ms.
- **`compress`:** Alien **15.09 ms (1,060 MB/s, 42 MiB RSS)** vs C 5.19 ms, Rust 7.51 ms, Go 10.09 ms, Node 52.79 ms, Python 453.54 ms.

## Open Compiler Optimization Opportunities (Active WIP)

- **`strbuf` loop-writable hoisting (`compress`):** AIR-L inspection of `tsdb_bits/gorilla-enc-raw-fx` shows `rt_w1d_vec_writable` and capacity checks execute on every 56-bit byte flush (unlike `i64-vec`/`f64-vec`/`i32-vec`, `strbuf` does not yet participate in `lv_ow` loop-hoisted writable elision). Active WIP.
- **Unboxed 64-bit bit-window extraction (`decompress`, `query` 1c):** Eliminating redundant bounds checks on bounded prefix slices and hoisting series-loop `f64-vec` length guards in `tsdb_query` remain Active WIP.
