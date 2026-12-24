# Text formats benchmark (YAML, TOML, XML, Markdown)

Pinned, SHA-256-verified 6-language benchmark comparing Alien `-O2` against C, Rust, Go, Node V8, and Python 3 on ~1.5-1.8 MiB YAML, TOML, XML, and CommonMark Markdown corpora using process-level `wait4` wall/CPU/RSS timing plus in-process op timing.

## Run

```sh
taskset -c 0 ./bench/textfmt/run.aln --out bench/textfmt/results.json --reps 7
```

All tool version banners, medians, and host load averages are recorded directly into [`results.json`](results.json).

## Latest Verified Results (`bench/textfmt/results.json`, Pinned CPU 130, 9 Reps, GCC 15.2.1, Rust 1.100.1, Go 1.27.4, Node v24.19.0, Python 3.12.15, Exact SHA-256 Parity)

One-minute host load average fell from 79.59 to 77.27 on a 192-CPU AMD EPYC-Genoa host under symmetric `PR_SET_THP_DISABLE=0` policy. Note that the before/after comparison spans two different Genoa hosts (prior 166-CPU Genoa host vs this 192-CPU Genoa host) plus `PR_SET_THP_DISABLE=0`: isolated on the same 192-CPU host, the Pass-5 code changes (`5fb19dc0b8`, which left `lib/toml.aln` untouched) contribute `+2-4%` wall-time speedup, with the rest of the `1.395x -> 1.577x` wall shift coming from the host/THP environment. Every single one of all 22 timed arms (4 Alien + 18 rivals) ran faster than the prior 166-CPU baseline (zero rival-slowdown inflation). C sanitizer runtimes (`libasan`/`libclang_rt.asan`) were unavailable on the measurement host (`c_sanitizers: skip: compiler lacks sanitizer runtime` recorded in `results.json`; all timed rival baselines ran 100%; `results.json` records medians over 9 runs without per-run min samples).

Alien sweeps **4/4 (`100%`) `#1`** across all four workloads on both process-level wall time (**1.577x** geomean vs best native and C, vs prior 166-CPU `1.395x` / `1.400x`; Rust `2.218x`, Go `4.601x`, Node `31.538x`, Python `22.095x`; retains the prior comparator Python skips on `yaml` and `markdown`) and in-process op latency (**1.766x** geomean vs best native and C, down from prior 166-CPU `1.949x`). Two regressions vs the prior 166-CPU snapshot are called out explicitly: (1) in-process op geomean moved `1.949x -> 1.766x` because C op times dropped faster than Alien's on 3 of 4 workloads (`yaml`, `xml`, `markdown`) on this 192-CPU Genoa host (even though Alien's own op times dropped across all four: `yaml` `4.47 -> 3.56 ms`, `toml` `4.40 -> 3.33 ms`, `xml` `5.21 -> 3.94 ms`, `markdown` `2.67 -> 2.57 ms`); and (2) Alien peak RSS rose `+16%..+60%` (`yaml` `6.48 -> 8.06 MiB`, `toml` `6.48 -> 10.07 MiB`, `xml` `6.48 -> 10.36 MiB`, `markdown` `2.59 -> 3.00 MiB`), caused by `PR_SET_THP_DISABLE=0` transparent huge pages rather than Pass-5 (pre- and post-Pass-5 share identical RSS, `<= 7.5 MiB` with THP off), while remaining below C RSS (`9.00`, `12.03`, `13.50`, `4.53 MiB`) and keeping `alloc_bytes` flat (`yaml` `5.99 MB`, `toml` `5.07 MB`, `xml` `7.89 MB`, `markdown` `4.00 MB`):

- **`yaml` (`#1` overall):** Alien **3.56 ms op / 5.70 ms wall / 5.99 MB alloc / 8.06 MiB RSS** (beats C `5.54 / 7.11 ms` by **1.557x** op and **1.246x** wall, Rust `5.81 / 9.01 ms` by **1.632x / 1.581x**, Go `13.65 / 16.37 ms`, Node `75.54 / 136.96 ms`; `yaml/python` skipped by comparator).
- **`toml` (`#1` overall):** Alien **3.33 ms op / 4.44 ms wall / 5.07 MB alloc / 10.07 MiB RSS** (beats C `7.06 / 8.64 ms` by **2.118x** op and **1.945x** wall, Rust `9.04 / 12.84 ms` by **2.712x / 2.889x**, Go `17.89 / 20.71 ms`, Node `72.01 / 132.23 ms`, Python `171.30 / 201.16 ms`).
- **`xml` (`#1` overall):** Alien **3.94 ms op / 5.07 ms wall / 7.89 MB alloc / 10.36 MiB RSS** (beats C `6.68 / 8.57 ms` by **1.694x** op and **1.692x** wall, Rust `10.69 / 16.61 ms` by **2.711x / 3.278x**, Python `25.34 / 54.65 ms`, Go `47.54 / 51.07 ms`, Node `72.08 / 140.63 ms`).
- **`markdown` (`#1` overall):** Alien **2.57 ms op / 4.15 ms wall / 4.00 MB alloc / 3.00 MiB RSS** (beats C `4.47 / 6.26 ms` by **1.741x** op and **1.508x** wall, Rust `5.01 / 6.71 ms` by **1.950x / 1.617x**, Go `10.26 / 13.80 ms`, Node `120.98 / 207.05 ms`; `markdown/python` skipped by comparator).
