# Text formats benchmark (YAML, TOML, XML, Markdown)

Pinned, SHA-256-verified 6-language benchmark comparing Alien `-O2` against C, Rust, Go, Node V8, and Python 3 on ~1.5-1.8 MiB YAML, TOML, XML, and CommonMark Markdown corpora using process-level `wait4` wall/CPU/RSS timing plus in-process op timing.

## Run

```sh
taskset -c 0 ./bench/textfmt/run.aln --out bench/textfmt/results.json --reps 7
```

All tool version banners, medians, and host load averages are recorded directly into [`results.json`](results.json).

## Latest Verified Results (`bench/textfmt/results.json`, Pinned CPU 6, 7 Reps, GCC 15.2.1, Rust 1.100.0, Go 1.27.4, Node v24.19.0, Python 3.12.15, Exact SHA-256 Parity)

One-minute host load average ran from 33.69 to 36.35 on a 166-CPU host under symmetric THP policy. C sanitizer runtimes (`libasan`/`libclang_rt.asan`) were unavailable on the measurement host (`c_sanitizers: skip: compiler lacks sanitizer runtime` recorded in `results.json`; all timed rival baselines ran 100%).

Alien sweeps **4/4 (`100%`) `#1`** across all four workloads on both in-process op latency (`1.761x` geomean vs best native, up from `1.530x`) and process-level wall time (`1.264x` geomean vs best native, compared with `1.478x` prior), with managed allocations cut `-27.5%` on `xml` (`9.28 -> 6.74 MB`) and `-10.4%` on `yaml` (`6.14 -> 5.50 MB`):

- **`yaml` (`#1` overall):** Alien **5.33 ms op / 8.21 ms wall / 5.50 MB alloc / 6.48 MiB RSS** (beats C `7.44 / 10.08 ms` by **1.40x** op and **1.23x** wall, Rust `7.87 / 13.02 ms` by **1.48x / 1.59x**, Go `19.71 / 23.64 ms`, Node `93.12 / 160.50 ms`; `yaml/python` skipped by comparator).
- **`toml` (`#1` overall):** Alien **4.48 ms op / 8.16 ms wall / 5.07 MB alloc / 6.48 MiB RSS** (beats C `9.43 / 11.83 ms` by **2.11x** op and **1.45x** wall, Rust `11.28 / 16.99 ms` by **2.52x / 2.08x**, Go `24.61 / 28.57 ms`, Node `85.50 / 156.11 ms`, Python `207.49 / 241.32 ms`).
- **`xml` (`#1` overall):** Alien **5.88 ms op / 9.91 ms wall / 6.74 MB alloc / 6.48 MiB RSS** (beats C `9.14 / 11.93 ms` by **1.56x** op and **1.20x** wall, Rust `13.98 / 21.14 ms` by **2.38x / 2.13x**, Python `29.86 / 62.44 ms`, Go `52.24 / 55.69 ms`, Node `84.59 / 150.34 ms`).
- **`markdown` (`#1` overall):** Alien **2.81 ms op / 6.88 ms wall / 4.00 MB alloc / 2.59 MiB RSS** (beats Rust `5.92 / 8.19 ms` by **2.10x** op and **1.19x** wall, C `6.29 / 8.48 ms` by **2.23x / 1.23x**, Go `12.87 / 16.86 ms`, Node `144.04 / 240.93 ms`; `markdown/python` skipped by comparator).
