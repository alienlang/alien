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

## Latest Verified Results (`results.json`, CPU 68, 7 Reps, GCC 15.2.1, Rust 1.99.1, Go 1.27.3, Node v24.19.0, Python 3.12.15, Clang 21.1.0 C ASan+UBSan+LSan Clean)

6/6 `#1` across all eligible arms (`template` has no C/Rust arm; exact full-output SHA-256 parity across every arm):

- **`regex-scan` (`#1` overall):** Alien **`36.79 ms` CPU / `37.34 ms` wall** (**3.19x** faster than Rust `117.54 ms`, **4.25x** Node `156.42 ms`, **6.62x** C `243.55 ms`, **8.60x** Python `316.56 ms`, **25.1x** Go `922.88 ms`).
- **`regex-cap` (`#1` overall):** Alien **`26.17 ms` CPU / `26.78 ms` wall** (**2.57x** faster than Python `67.14 ms`, **2.91x** Node `76.03 ms`, **4.67x** C `122.27 ms`, **7.35x** Rust `192.44 ms`, **13.8x** Go `361.85 ms`).
- **`regex-redos` (narrow `#1` vs C):** Alien **`0.45 ms` CPU / `0.56 ms` wall** (**1.07x** faster than C `0.49 ms` CPU / `0.59 ms` wall, `33 us` CPU margin; beats Rust `0.65 ms`, Go `1.13 ms`, Node `1,300 ms`, Python `1,408 ms`).
- **`csv` (`#1` overall):** Alien **`31.11 ms` CPU / `32.35 ms` wall** (**1.17x** faster than C `36.41 ms` CPU / `36.94 ms` wall at lower RSS `32,260` vs `43,828 KiB`, **1.39x** Rust `43.18 ms`, **3.09x** Go `96.01 ms`, **10.8x** Node `335.25 ms`, **13.1x** Python `406.31 ms`).
- **`template` (`#1` overall):** Alien **`3.67 ms` CPU / `3.81 ms` wall** (**4.39x** faster than Go `16.07 ms`, **7.79x** Python `28.55 ms`, **14.1x** Node `51.52 ms`).
- **`datetime` (`#1` overall):** Alien **`19.80 ms` CPU / `20.11 ms` wall** (**1.16x** faster than C `23.01 ms`, **1.61x** Rust `31.98 ms`, **5.06x** Go `100.12 ms`, **28.7x** Node `568.24 ms`, **55.2x** Python `1,092.17 ms`).
