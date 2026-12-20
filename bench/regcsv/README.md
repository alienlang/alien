# Regex, CSV, Template & Datetime Cross-Language Benchmarks

Reproducible Alien-first cross-language benchmark suite comparing pure `--caps none --strict-types` Alien libraries (`regex`, `csv`, `template`, `datetime`) against C (`gcc -O3`), Rust (`rustc -O`), Go stdlib, Node 24 V8, and Python 3.

## Quickstart

Build the toolchain and run all 6 workloads across 9 interleaved single-core pinned rounds:

```sh
make compiler tools
PATH="$PWD/build:$PATH" ./bench/regcsv/run.aln --reps 9 --pin 4
```

Options:
- `--only WORKLOADS`: comma-separated subset of `regex-scan,regex-cap,regex-redos,csv,template,datetime`
- `--reps N`: interleaved rounds per workload (default `9`, rotated arm order each round)
- `--pin CPU`: single CPU core passed to `taskset -c` (default `4`; pass `""` to inherit affinity)
- `--against PATH`: include a frozen `alien-before` driver binary in the exact same rotation
- `--out PATH`: output JSON path (default `bench/regcsv/results.json`)

## Workloads

- **`regex-scan`:**
  - **Input:** 4.1 MiB server log (44,000 lines)
  - **Operation:** Compile + `find-all` across 6 patterns: literal-prefix `X-Trace-Id: [0-9a-f]{16}`, alternation `(GET|POST|PUT|DELETE) /[a-z0-9/_-]+`, RFC 3339 timestamps, IPv4s, UUIDs, and emails.
- **`regex-cap`:**
  - **Input:** 4.1 MiB server log (44,000 lines)
  - **Operation:** Compile + capture-group `find-all` on `(GET|POST|PUT|DELETE) (/[a-z0-9/_-]+) ([0-9]{3})` + `replace-all` rewriting `status=([45][0-9]{2})` to `ALERT[$1]`.
- **`regex-redos`:**
  - **Input:** `a^24` + `a^24b`
  - **Operation:** Linear-time ReDoS immunity test on `(a+)+b` vs backtracking engines.
- **`csv`:**
  - **Input:** 10.2 MiB / 100,000-row 8-col CSV
  - **Operation:** RFC 4180 parse (mixed quoted fields, escaped `""`, embedded commas & newlines) + exact int stats on `amount` + `region` group counts + minimal-quote LF re-encode.
- **`template`:**
  - **Input:** 2,000 HTML report records
  - **Operation:** Compile + render HTML report with loops, conditionals, HTML escaping, and filters (`trim`, `upper`, `lower`, `default`, `truncate`).
- **`datetime`:**
  - **Input:** 200,000 RFC 3339 timestamps
  - **Operation:** Parse timestamps (`Z`, `+/-HH:MM`, fractional seconds), add 17 days + 5 months (clamped), compute weekday & day-of-year, convert offset to `-05:00`, and format back to RFC 3339.

## Comparators

Every non-Alien arm uses only stock host compilers/runtimes with zero external package downloads or Cargo crates:

- **Alien (`driver.aln`)**: Pure `--caps none --strict-types` libraries (`regex`, `csv`, `template`, `datetime`) compiled with `alien -O2`.
- **C (`baseline.c`, `gcc -O3`)**: glibc POSIX ERE `regcomp`/`regexec` for regex, hand-written RFC 4180 CSV parser/serializer, and hand-written Hinnant civil-calendar RFC 3339 datetime codec. No `template` arm (skipped).
- **Rust (`baseline.rs`, `rustc -O`)**: Standard-library-only custom Thompson NFA + lazy DFA regex engine (not the external `regex` crate), hand-written RFC 4180 CSV parser/serializer, and hand-written Hinnant RFC 3339 datetime codec. No `template` arm (skipped).
- **Go (`baseline.go`, `go build`)**: Go standard library `regexp`, `encoding/csv`, `text/template`, and `time`.
- **Node (`baseline.js`, Node 24 V8)**: Built-in V8 `RegExp` (backtracking), hand-written RFC 4180 CSV parser/serializer, hand-written template renderer, and `Date` / RFC 3339 formatting.
- **Python (`baseline.py`, Python 3)**: Python standard library `re` (backtracking), `csv`, hand-written template renderer, and `datetime`.

Every eligible arm is verified via exact full-output **SHA-256** against all other arms before any timed round starts. Each timed sample records `wait4` wall time (`CLOCK_MONOTONIC`), user+sys CPU time, peak RSS, and (for Alien arms) `--gc-stats` `ALLOC_BYTES`, along with host `uptime` before and after the run.

## Latest Verified Results (`results.json`, CPU 154, 9 Reps, GCC 15.2.1, Rust 1.99.1, Go 1.27.3, Node v24.19.0, Python 3.12.15, Clang 21.1.0 C ASan+UBSan+LSan Clean)

6/6 `#1` across all eligible arms (`template` has no C/Rust arm; exact full-output SHA-256 parity across every arm; `2.23x` equal-suite geomean vs best native):

- **`regex-scan` (`#1` overall):** Alien **`31.11 ms` CPU / `31.55 ms` wall** (**3.81x** faster than Rust `118.40 ms`, **5.02x** Node `156.19 ms`, **7.85x** C `244.31 ms`, **10.21x** Python `317.75 ms`, **29.71x** Go `924.29 ms`).
- **`regex-cap` (`#1` overall):** Alien **`23.02 ms` CPU / `23.52 ms` wall** (**3.02x** faster than Python `69.63 ms`, **3.43x** Node `78.87 ms`, **5.28x** C `121.51 ms`, **8.48x** Rust `195.30 ms`, **15.66x** Go `360.64 ms`).
- **`regex-redos` (`#1` overall):** Alien **`0.60 ms` CPU / `0.71 ms` wall** (**1.10x** faster than C `0.66 ms` CPU / **1.08x** wall `0.77 ms`; beats Rust `0.88 ms`, Go `1.36 ms`, Node `1,310.16 ms`, Python `1,397.56 ms`).
- **`csv` (`#1` overall):** Alien **`31.49 ms` CPU / `31.95 ms` wall** (**1.13x** faster than C `35.60 ms` CPU / `36.09 ms` wall at lower RSS `31,872` vs `43,828 KiB`, **1.38x** Rust `43.53 ms`, **3.04x** Go `95.88 ms`, **10.66x** Node `335.85 ms`, **12.73x** Python `400.94 ms`).
- **`template` (`#1` overall):** Alien **`3.53 ms` CPU / `3.71 ms` wall** (**4.43x** faster than Go `15.64 ms`, **8.57x** Python `30.22 ms`, **14.97x** Node `52.79 ms`).
- **`datetime` (`#1` overall):** Alien **`20.50 ms` CPU / `20.75 ms` wall** (**1.15x** faster than C `23.49 ms`, **1.58x** Rust `32.41 ms`, **4.99x** Go `102.25 ms`, **27.93x** Node `572.44 ms`, **54.17x** Python `1,110.29 ms`).
