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

## Latest Verified Results (`bench/tsdb/results.json`, CPU 148 / 148-155, 9 Rounds x 5 Reps, GCC 15.2.1, Rust 1.99.1, Go 1.27.3, Node v24.19.0, Python 3.12.15, `clang 21.1.0` ASan+UBSan+LSan CLEAN)

All 18 single-core arms have `med/min <= 1.096` (max Alien 1c `1.010`; 8-core `alien-par` `1.275` disclosed), `1.17x` (`1.168x`) equal-suite geomean vs best native:

- **`decompress` (`#1` overall):** Alien **`8.04 ms`** (`1,990 MB/s`, 56 MiB RSS; **`1.16x`** faster than C `9.34 ms`, **`1.24x`** Rust `10.00 ms`, **`1.50x`** Go `12.06 ms`, **`5.68x`** Node `45.65 ms`, **`117.22x`** Python `942.58 ms`).
- **`query`:** Alien 8-core (`alien-par`) **`2.89 ms` (`#1` overall, `2.00x` faster than C 1-core `5.78 ms`, `2.40x` Rust `6.95 ms`, `3.33x` Go `9.62 ms`)**; Alien 1-core **`9.97 ms`** (beats Node `33.04 ms` and Python `882.84 ms`; Active WIP vs C `5.78 ms`, Rust `6.95 ms`, Go `9.62 ms`).
- **`compress`:** Alien **`7.61 ms`** (`2,103 MB/s`, 43 MiB RSS; beats Go `10.21 ms` [`1.34x`], Node `51.08 ms`, Python `469.15 ms`; Active WIP vs C `5.23 ms` and Rust `7.47 ms`).

## Open Compiler Optimization Opportunities (Active WIP)

- **Reusable large-object (`>= 1 MiB`) slab cache & `strbuf` writable hoisting (`decompress`, `compress`):** Profiling shows ~4.0 ms of `decompress` (35%) is spent in kernel `mmap`/`clear_page_erms` page faults when `i64-vec-make` and `f64-vec-make` allocate fresh 8 MiB LOS buffers on every rep (actual Gorilla decode + summary is ~7.7 ms vs C 9.3 ms). On `compress`, `strbuf-push-u56!` still performs per-flush capacity/writable checks and tagged fixnum shifts (`shl/sar $3`) because Alien lacks unboxed `u64` function parameters.
- **Zero-copy chunk decoding & multi-return scalar unboxing (`query` 1c):** Eliminating intermediate chunk copy in `concat-parts` and unboxed `f64`/`i64` multi-value returns in `tsdb_query` remain Active WIP.
