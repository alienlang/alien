# Text formats benchmark (YAML, TOML, XML, Markdown)

Pinned, SHA-256-verified 6-language benchmark comparing Alien `-O2` against C, Rust, Go, Node V8, and Python 3 on ~1.5-1.8 MiB YAML, TOML, XML, and CommonMark Markdown corpora using process-level `wait4` wall/CPU/RSS timing plus in-process op timing.

## Run

```sh
taskset -c 0 ./bench/textfmt/run.aln --out bench/textfmt/results.json --reps 7
```

All tool version banners, medians, and host load averages are recorded directly into [`results.json`](results.json).

## Latest Verified Results (`bench/textfmt/results.json`, 5 Reps, Unpinned `cpu_affinity 0-165`, GCC 15.2.1, C Sanitizers Skipped, Exact SHA-256 Parity)

Note: in this snapshot `c_sanitizers` was skipped (`skip: compiler lacks sanitizer runtime`) and the run used unpinned `cpu_affinity 0-165` across 5 reps (pending pinned + sanitizer re-verification). Alien leads **4/4** across all four workloads on both in-process op latency and process-level wall time:

- **`yaml` (`#1` overall):** Alien **5.56 ms op / 7.63 ms wall** (beats C `6.43 / 8.66 ms` by **1.16x** op and **1.14x** wall, Rust `7.14 / 11.13 ms`, Go `15.63 / 19.71 ms`, Node `28.15 / 76.76 ms`, Python `395.92 / 433.56 ms`).
- **`toml` (`#1` overall):** Alien **5.53 ms op / 7.67 ms wall** (beats C `8.60 / 10.73 ms` by **1.56x** op and **1.40x** wall, Rust `10.88 / 15.32 ms`, Go `21.77 / 25.72 ms`, Node `29.26 / 77.13 ms`).
- **`xml` (`#1` overall):** Alien **6.21 ms op / 8.49 ms wall** (beats C `7.89 / 10.74 ms` by **1.27x** op and **1.26x** wall, Rust `13.00 / 19.37 ms`, Python `28.62 / 56.16 ms`, Go `50.17 / 54.12 ms`, Node `35.27 / 80.35 ms`).
- **`markdown` (`#1` overall):** Alien **4.94 ms op / 6.97 ms wall / 4.02 MB alloc / 5.55 MiB RSS** (beats Rust `5.62 / 7.72 ms` by **1.14x** op and **1.11x** wall, C `5.83 / 7.72 ms` by **1.18x** op and **1.11x** wall, Go `11.21 / 15.22 ms`, Node `55.41 / 117.26 ms`).
