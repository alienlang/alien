# Text formats benchmark (YAML, TOML, XML, Markdown)

Pinned, SHA-256-verified 6-language benchmark comparing Alien `-O2` against C, Rust, Go, Node V8, and Python 3 on ~1.5-1.8 MiB YAML, TOML, XML, and CommonMark Markdown corpora using process-level `wait4` wall/CPU/RSS timing plus in-process op timing.

## Run

```sh
taskset -c 0 ./bench/textfmt/run.aln --out bench/textfmt/results.json --reps 7
```

All tool version banners, medians, and host load averages are recorded directly into [`results.json`](results.json).

## Latest Verified Results (`bench/textfmt/results.json`, Pinned CPU 14, 7 Reps, GCC 15.2.1, Rust 1.100.0, Go 1.27.4, Node v24.19.0, Python 3.12.15, Exact SHA-256 Parity)

One-minute host load average ran from 22.93 to 22.26 on a 166-CPU host under symmetric THP policy. C sanitizer runtimes (`libasan`/`libclang_rt.asan`) were unavailable on the measurement host (`c_sanitizers: skip: compiler lacks sanitizer runtime` recorded in `results.json`; all timed rival baselines ran 100%; `results.json` records medians over 7 runs without per-run min samples).

Alien sweeps **4/4 (`100%`) `#1`** across all four workloads on both in-process op latency (**1.949x** geomean vs best native, up from `1.761x`) and process-level wall time (**1.395x** geomean vs best native, up from `1.264x`; C `1.400x`, Rust `1.857x`, Go `3.733x`, Node `22.404x`, Python `14.982x`; retains the prior comparator Python skips on `yaml` and `markdown`). Managed `alloc_bytes` rose on `yaml` (`5,503,952 -> 5,990,376 B`, `+8.8%`) and `xml` (`6,735,088 -> 7,889,680 B`, `+17.1%`) with identical `6.48 MiB` RSS as flat-buffer wins cut op time `-16.0%` on `yaml` (`5,327 -> 4,475 us`) and `-11.4%` on `xml` (`5,879 -> 5,210 us`):

- **`yaml` (`#1` overall):** Alien **4.47 ms op / 7.45 ms wall / 5.99 MB alloc / 6.48 MiB RSS** (beats C `7.77 / 10.53 ms` by **1.736x** op and **1.412x** wall, Rust `7.80 / 13.26 ms` by **1.743x / 1.780x**, Go `19.46 / 23.25 ms`, Node `87.67 / 162.04 ms`; `yaml/python` skipped by comparator).
- **`toml` (`#1` overall):** Alien **4.40 ms op / 7.46 ms wall / 5.07 MB alloc / 6.48 MiB RSS** (beats C `9.29 / 11.72 ms` by **2.111x** op and **1.571x** wall, Rust `11.04 / 16.41 ms` by **2.508x / 2.200x**, Go `24.92 / 28.79 ms`, Node `85.62 / 151.23 ms`, Python `207.51 / 240.98 ms`).
- **`xml` (`#1` overall):** Alien **5.21 ms op / 8.86 ms wall / 7.89 MB alloc / 6.48 MiB RSS** (beats C `9.28 / 11.89 ms` by **1.780x** op and **1.343x** wall, Rust `13.89 / 21.16 ms` by **2.666x / 2.389x**, Python `29.42 / 61.53 ms`, Go `52.96 / 56.40 ms`, Node `87.22 / 150.58 ms`).
- **`markdown` (`#1` overall):** Alien **2.67 ms op / 6.47 ms wall / 4.00 MB alloc / 2.59 MiB RSS** (beats Rust `5.92 / 8.23 ms` by **2.212x** op and **1.272x** wall, C `6.29 / 8.33 ms` by **2.352x / 1.288x**, Go `12.65 / 16.39 ms`, Node `135.45 / 217.45 ms` [`33.615x` vs prior `35.016x`]; `markdown/python` skipped by comparator).
