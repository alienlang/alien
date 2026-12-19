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

## Latest Verified Results (`bench/tsdb/results.json`, CPU 136 / 128-135, 9 Rounds x 5 Reps, `clang 21.1.0` ASan+UBSan+LSan CLEAN)

All 19 arms have `med/min <= 1.035` (max Alien `1.035`):

- **`query`:** Alien 8-core (`alien-par`) **`2.50 ms` (`#1` overall, `2.31x` faster than C 1-core `5.77 ms`)**; Alien 1-core **`11.17 ms`** (down from 13.06 ms; beats Node `33.81 ms` and Python `871.69 ms`; Active WIP vs C `5.77 ms`, Rust `6.97 ms`, Go `9.72 ms`).
- **`decompress`:** Alien **`10.81 ms`** (`1,480 MB/s`, down from `11.68 ms`; beats Go `12.00 ms`, Node `45.78 ms`, Python `942.21 ms`; Active WIP vs C `9.57 ms` and Rust `10.04 ms`).
- **`compress`:** Alien **`7.58 ms`** (`2,112 MB/s`, 42 MiB RSS, down `-18.3%` from `9.28 ms`; beats Go `10.20 ms`, Node `51.02 ms`, Python `468.63 ms`; Active WIP vs C `5.21 ms` and Rust `7.31 ms`).

## Open Compiler Optimization Opportunities (Active WIP)

- **Reusable large-object (`>= 1 MiB`) slab cache & `strbuf` writable hoisting (`decompress`, `compress`):** Profiling shows ~4.0 ms of `decompress` (35%) is spent in kernel `mmap`/`clear_page_erms` page faults when `i64-vec-make` and `f64-vec-make` allocate fresh 8 MiB LOS buffers on every rep (actual Gorilla decode + summary is ~7.7 ms vs C 9.3 ms). On `compress`, `strbuf-push-u56!` still performs per-flush capacity/writable checks and tagged fixnum shifts (`shl/sar $3`) because Alien lacks unboxed `u64` function parameters.
- **Zero-copy chunk decoding & multi-return scalar unboxing (`query` 1c):** Eliminating intermediate chunk copy in `concat-parts` and unboxed `f64`/`i64` multi-value returns in `tsdb_query` remain Active WIP.
