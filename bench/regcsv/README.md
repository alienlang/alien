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

- **Strongest native baseline:** 3.000x geometric mean wall speedup over the fastest C, Rust or Go arm of each workload.
- **Wall time:** Alien has the lowest median on all 6 workloads among the implementations measured.
- **CSV:** 1.219x vs C.
- **Date and time:** 1.211x vs C.
- **Near tie:** `regex-redos` 1.261x over C is a sub-millisecond difference, where process startup and host noise matter.
- **Peak memory (Active WIP):** Alien uses more peak RSS than some baselines on `regex-scan` and `regex-cap`, as marked below.

### Run conditions

- **Source:** [`35e30cb8c5c`](https://github.com/alienlang/alien/commit/35e30cb8c5c250ab4c3e6a8e7ab20df3b97c93e8).
- **Data:** [complete results](results.json), median of nine rounds, pinned to CPU 98 on an x86-64 AMD EPYC-Genoa host. No AArch64 run is recorded here.
- **Noise:** shared host; the one-minute load was 38.01 at the start and 39.44 at the end.
- **Verification:** output SHA-256 matched across all eligible arms; inputs and outputs also match the previous record.
- **Not run:** C ASan, UBSan and LSan (sanitizer runtimes unavailable).
- **Not implemented:** `template` has no C or Rust arm.
- **Comparing records:** differences from earlier recordings are not attributed to any code change (host load, pinned CPU and some toolchain versions differ).

### Comparisons

Each group gives the Alien median, followed by the wall time of each rival. Ratios divide rival time by Alien time. The [full results](results.json) also give CPU time and peak resident memory for every measured arm.

- **`regex-scan`:** Alien took `15.047 ms`.
  - C (`gcc -O3`): `246.894 ms` (`16.409x`).
  - Rust (standard library): `121.619 ms` (`8.083x`).
  - Go: `942.753 ms` (`62.656x`).
  - Node.js: `164.254 ms` (`10.916x`).
  - Python: `323.112 ms` (`21.474x`).
  - Peak RSS vs C (`gcc -O3`): `17,264 KiB` vs `5,316 KiB` (Active WIP).
  - Peak RSS vs Rust (standard library): `17,264 KiB` vs `5,348 KiB` (Active WIP).
  - Peak RSS vs Go: `17,264 KiB` vs `14,628 KiB` (Active WIP).
  - Peak RSS vs Python: `17,264 KiB` vs `16,108 KiB` (Active WIP).
- **`regex-cap`:** Alien took `11.869 ms`.
  - C (`gcc -O3`): `123.498 ms` (`10.405x`).
  - Rust (standard library): `193.519 ms` (`16.304x`).
  - Go: `361.877 ms` (`30.489x`).
  - Node.js: `81.213 ms` (`6.842x`).
  - Python: `69.733 ms` (`5.875x`).
  - Peak RSS vs C (`gcc -O3`): `17,264 KiB` vs `9,300 KiB` (Active WIP).
  - Peak RSS vs Rust (standard library): `17,264 KiB` vs `9,332 KiB` (Active WIP).
- **`regex-redos`:** Alien took `0.566 ms`.
  - C (`gcc -O3`): `0.714 ms` (`1.261x`).
  - Rust (standard library): `0.915 ms` (`1.615x`).
  - Go: `1.538 ms` (`2.716x`).
  - Node.js: `1,326.353 ms` (`2,341.902x`).
  - Python: `1,425.553 ms` (`2,517.058x`).
  - Alien peak RSS was recorded as zero and is treated as missing.
- **`csv`:** Alien took `30.757 ms`.
  - C (`gcc -O3`): `37.486 ms` (`1.219x`).
  - Rust (standard library): `44.905 ms` (`1.460x`).
  - Go: `97.355 ms` (`3.165x`).
  - Node.js: `342.655 ms` (`11.141x`).
  - Python: `411.684 ms` (`13.385x`).
- **`template`:** Alien took `3.476 ms`.
  - Go: `16.203 ms` (`4.662x`).
  - Node.js: `56.027 ms` (`16.120x`).
  - Python: `30.584 ms` (`8.800x`).
- **`datetime`:** Alien took `19.139 ms`.
  - C (`gcc -O3`): `23.174 ms` (`1.211x`).
  - Rust (standard library): `32.753 ms` (`1.711x`).
  - Go: `100.045 ms` (`5.227x`).
  - Node.js: `583.584 ms` (`30.491x`).
  - Python: `1,113.276 ms` (`58.167x`).
