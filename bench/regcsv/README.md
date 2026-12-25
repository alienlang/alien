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

### At a Glance

- **Strongest native baseline:** 3.268x geometric mean wall speedup over the fastest C, Rust or Go arm of each workload.
- **Wall time:** Alien has the lowest median on all 6 workloads among the implementations measured.
- **CSV:** 1.374x vs C.
- **Date and time:** 1.324x vs C.
- **Near tie:** `regex-redos` 1.188x over C is a sub-millisecond difference, where process startup and host noise matter.
- **`regex-redos` against the earlier record (Active WIP):** Alien wall time is 3.6% higher.
- **Peak memory (Active WIP):** Alien uses more peak RSS than C and Rust on `regex-scan` and `regex-cap`, as marked below.

### Run conditions

- **Source:** [`b64d66d1927`](https://github.com/alienlang/alien/commit/b64d66d19270f259223b36dd0ad72f732b60d1e6).
- **Data:** [complete results](results.json), median of nine rounds, pinned to CPU 28 on an x86-64 AMD EPYC-Genoa host. No AArch64 run is recorded here.
- **CPU sample:** CPU 28 and its sibling CPU 29 were each at least 98% idle in a three-second sample before the run.
- **Noise:** shared host; the one-minute load was 8.68 at the start and 9.71 at the end.
- **Verification:** output SHA-256 matched across all eligible arms; inputs and outputs also match the previous record.
- **Not run:** C ASan, UBSan and LSan (sanitizer runtimes unavailable).
- **Not implemented:** `template` has no C or Rust arm.
- **Comparing records:** differences from earlier recordings are not attributed to any code change (the recordings were not interleaved, and host load and pinned CPU differ).

### Comparisons

Each group gives the Alien median, followed by the wall time of each rival. Ratios divide rival time by Alien time. The [full results](results.json) also give CPU time and peak resident memory for every measured arm.

- **`regex-scan`:** Alien took `11.979 ms`.
  - C (`gcc -O3`): `247.436 ms` (`20.656x`).
  - Rust (standard library): `122.509 ms` (`10.227x`).
  - Go: `939.327 ms` (`78.417x`).
  - Node.js: `162.327 ms` (`13.551x`).
  - Python: `321.044 ms` (`26.801x`).
  - Peak RSS vs C (`gcc -O3`): `10,624 KiB` vs `5,316 KiB` (Active WIP).
  - Peak RSS vs Rust (standard library): `10,624 KiB` vs `5,348 KiB` (Active WIP).
- **`regex-cap`:** Alien took `10.564 ms`.
  - C (`gcc -O3`): `124.256 ms` (`11.762x`).
  - Rust (standard library): `193.710 ms` (`18.337x`).
  - Go: `361.548 ms` (`34.225x`).
  - Node.js: `80.364 ms` (`7.607x`).
  - Python: `71.409 ms` (`6.760x`).
  - Peak RSS vs C (`gcc -O3`): `14,608 KiB` vs `9,300 KiB` (Active WIP).
  - Peak RSS vs Rust (standard library): `14,608 KiB` vs `9,332 KiB` (Active WIP).
- **`regex-redos`:** Alien took `0.587 ms`.
  - C (`gcc -O3`): `0.697 ms` (`1.188x`).
  - Rust (standard library): `0.900 ms` (`1.534x`).
  - Go: `1.563 ms` (`2.664x`).
  - Node.js: `1,308.898 ms` (`2,230.578x`).
  - Python: `1,419.367 ms` (`2,418.833x`).
  - Alien wall time vs the earlier record: `0.587 ms` vs `0.566 ms` (Active WIP).
  - Alien CPU time vs the earlier record: `0.460 ms` vs `0.443 ms` (Active WIP).
  - Alien peak RSS was recorded as zero and is treated as missing.
- **`csv`:** Alien took `28.371 ms`.
  - C (`gcc -O3`): `38.982 ms` (`1.374x`).
  - Rust (standard library): `47.778 ms` (`1.684x`).
  - Go: `99.358 ms` (`3.502x`).
  - Node.js: `352.024 ms` (`12.408x`).
  - Python: `418.404 ms` (`14.748x`).
- **`template`:** Alien took `3.459 ms`.
  - Go: `16.205 ms` (`4.685x`).
  - Node.js: `56.156 ms` (`16.236x`).
  - Python: `31.025 ms` (`8.970x`).
- **`datetime`:** Alien took `18.220 ms`.
  - C (`gcc -O3`): `24.115 ms` (`1.324x`).
  - Rust (standard library): `33.543 ms` (`1.841x`).
  - Go: `100.729 ms` (`5.528x`).
  - Node.js: `582.908 ms` (`31.992x`).
  - Python: `1,104.265 ms` (`60.606x`).
