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

## Recorded results

[Median wall times](results.json) in milliseconds. CPU 27, nine rounds. The first figure is wall time, the second is CPU time. The one-minute load rose from 58.56 to 75.19. These timings predate later library changes. Neither the C nor the Rust comparator implements `template`.

Alien has the lowest median on all 6 workloads among the implementations measured. Its geometric mean speedup over the fastest available C, Rust or Go baseline per workload is **2.310x**.

- **`regex-scan`**:
  - Alien: 23.866 ms wall, 23.375 ms CPU.
  - C: 209.997 ms wall, 208.477 ms CPU.
  - Rust: 106.068 ms wall, 105.166 ms CPU.
  - Go: 809.397 ms wall, 800.925 ms CPU.
  - Node.js: 134.014 ms wall, 131.839 ms CPU.
  - Python: 265.851 ms wall, 263.473 ms CPU.
- **`regex-cap`**:
  - Alien: 19.621 ms wall, 18.781 ms CPU.
  - C: 101.831 ms wall, 100.903 ms CPU.
  - Rust: 156.866 ms wall, 155.710 ms CPU.
  - Go: 291.702 ms wall, 288.790 ms CPU.
  - Node.js: 78.462 ms wall, 77.300 ms CPU.
  - Python: 63.928 ms wall, 62.998 ms CPU.
- **`regex-redos`**:
  - Alien: 0.621 ms wall, 0.522 ms CPU.
  - C: 0.695 ms wall, 0.595 ms CPU.
  - Rust: 0.885 ms wall, 0.778 ms CPU.
  - Go: 1.577 ms wall, 1.264 ms CPU.
  - Node.js: 939.939 ms wall, 934.162 ms CPU.
  - Python: 1,176.841 ms wall, 1,168.465 ms CPU.
- **`csv`**:
  - Alien: 25.595 ms wall, 25.194 ms CPU.
  - C: 31.478 ms wall, 30.946 ms CPU.
  - Rust: 36.870 ms wall, 36.383 ms CPU.
  - Go: 80.777 ms wall, 79.372 ms CPU.
  - Node.js: 331.651 ms wall, 327.288 ms CPU.
  - Python: 344.105 ms wall, 340.505 ms CPU.
- **`template`**:
  - Alien: 3.312 ms wall, 3.159 ms CPU.
  - Go: 13.981 ms wall, 13.239 ms CPU.
  - Node.js: 51.334 ms wall, 50.549 ms CPU.
  - Python: 29.205 ms wall, 28.659 ms CPU.
- **`datetime`**:
  - Alien: 18.227 ms wall, 17.962 ms CPU.
  - C: 20.680 ms wall, 20.271 ms CPU.
  - Rust: 29.378 ms wall, 28.957 ms CPU.
  - Go: 92.454 ms wall, 90.145 ms CPU.
  - Node.js: 539.738 ms wall, 534.557 ms CPU.
  - Python: 966.968 ms wall, 958.865 ms CPU.
