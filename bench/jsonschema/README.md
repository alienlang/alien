# JSON Schema, RFC 6902 Patch, and JMESPath benchmark

Pinned, interleaved, SHA-256-verified 5-language benchmark for JSON Schema validation (20,000 orders against a 40-rule schema), RFC 6902 diff + apply (10,000 order pairs), and JMESPath evaluation (20,000 queries) comparing Alien `-O2` against C `-O3` (ASan+UBSan+LSan verified), Go, Node V8, Python stdlib, and Python `jsonschema`/`jsonpatch`.

## Run

```sh
PATH="$PWD/build:$PATH" ./bench/jsonschema/run.aln /tmp/js_bench 0 3 --out-json bench/jsonschema/results.json
```

Raw per-round millisecond samples, medians, verified digests, sanitized tool versions, C sanitizer status, and host load averages are written directly to [`results.json`](results.json).

## Verified Results (`results.json`, CPU 38, 7 Interleaved Rounds, GCC 15.2.1, Go 1.27.3, Node v24.19.0, Python 3.12.15, Clang 21.1.0 C ASan+UBSan+LSan Clean)

All compiled and Python arms `med/min <= 1.137` (Node `query` `1.268` disclosed), exact 5-language SHA-256 parity across all three workloads, `1.14x` equal-suite geomean vs best native (`2/3 #1` + 1 within-3% near-tie):

- **Validate 20,000 orders (`#1`):** Alien `-O2` **`41.26 ms`** beats C `-O3` (`57.27 ms`, **1.39x**), Go (`75.91 ms`, **1.84x**), Node V8 (`111.75 ms`, **2.71x**), and Python stdlib (`730.39 ms`, **17.70x**).
- **Diff + apply 10,000 pairs (`+0.5%` near-tie vs C; regressed from prior `43.81 ms`, flagged for perf investigation):** Alien `-O2` **`70.10 ms`** sits within `+0.5%` of C `-O3` (`69.72 ms`) while beating Go (`200.02 ms`, **2.85x**), Node V8 (`303.02 ms`, **4.32x**), and Python stdlib (`477.72 ms`, **6.82x**).
- **JMESPath 20,000 queries (`#1`):** Alien `-O2` **`3.63 ms`** beats C `-O3` (`3.85 ms`, **1.06x**), Go (`4.53 ms`, **1.25x**), Node V8 (`15.19 ms`, **4.18x**), and Python stdlib (`18.37 ms`, **5.06x**).
