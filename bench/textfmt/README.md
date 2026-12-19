# Text formats benchmark (YAML, TOML, XML, Markdown)

Pinned, SHA-256-verified 6-language benchmark comparing Alien `-O2` against C, Rust, Go, Node V8, and Python 3 on ~1.5-1.8 MiB YAML, TOML, XML, and CommonMark Markdown corpora using process-level `wait4` wall/CPU/RSS timing plus in-process op timing.

## Run

```sh
taskset -c 0 ./bench/textfmt/run.aln --out bench/textfmt/results.json --reps 7
```

All tool version banners, medians, and host load averages are recorded directly into [`results.json`](results.json).

## Latest Verified Results (`bench/textfmt/results.json`, Pinned CPU 6, 7 Reps, GCC 15.2.1, Rust 1.99.1, Go 1.27.3, Node v24.19.0, Python 3.12.15, Clang 21.1.0 C ASan+UBSan Clean, Exact SHA-256 Parity)

Alien sweeps **4/4 (`100%`) `#1`** across all four workloads on both in-process op latency and process-level wall time (`1.53x` equal-suite wall-time geomean vs best native):

- **`yaml` (`#1` overall):** Alien **4.48 ms op / 6.30 ms wall** (beats C `6.73 / 8.90 ms` by **1.50x** op and **1.41x** wall, Rust `7.17 / 11.72 ms` by **1.60x / 1.86x**, Go `17.47 / 21.08 ms`, Node `88.56 / 154.68 ms`; `yaml/python` skipped by comparator).
- **`toml` (`#1` overall):** Alien **4.13 ms op / 5.84 ms wall** (beats C `8.61 / 10.67 ms` by **2.08x** op and **1.83x** wall, Rust `10.75 / 15.77 ms` by **2.60x / 2.70x**, Go `23.86 / 27.46 ms`, Node `83.18 / 148.06 ms`, Python `206.70 / 239.29 ms`).
- **`xml` (`#1` overall):** Alien **6.08 ms op / 8.24 ms wall** (beats C `8.41 / 10.80 ms` by **1.38x** op and **1.31x** wall, Rust `13.08 / 19.88 ms` by **2.15x / 2.41x**, Python `29.56 / 61.05 ms`, Go `53.88 / 57.11 ms`, Node `81.85 / 144.14 ms`).
- **`markdown` (`#1` overall):** Alien **3.21 ms op / 4.89 ms wall / 4.00 MB alloc / 5.20 MiB RSS** (beats C `5.88 / 7.96 ms` by **1.83x** op and **1.63x** wall, Rust `6.39 / 8.62 ms` by **1.99x / 1.76x**, Go `12.59 / 15.96 ms`, Node `133.05 / 216.33 ms`; `markdown/python` skipped by comparator).
