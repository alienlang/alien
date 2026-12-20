# JSON Schema, RFC 6902 Patch, and JMESPath benchmark

Pinned, interleaved, SHA-256-verified 5-language benchmark for JSON Schema validation (20,000 orders against a 40-rule schema), RFC 6902 diff + apply (10,000 order pairs), and JMESPath evaluation (20,000 queries) comparing Alien `-O2` against C `-O3` (ASan+UBSan+LSan verified), Go, Node V8, Python stdlib, and Python `jsonschema`/`jsonpatch`.

## Run

```sh
PATH="$PWD/build:$PATH" ./bench/jsonschema/run.aln /tmp/js_bench 0 3 --out-json bench/jsonschema/results.json
```

Raw per-round millisecond samples, medians, verified digests, sanitized tool versions, C sanitizer status, and host load averages are written directly to [`results.json`](results.json).

## Verified Results (`results.json`, CPU 74, 7 Interleaved Rounds, GCC 15.2.1, Go 1.27.3, Node v24.19.0, Python 3.12.15, Clang 21.1.0 C ASan+UBSan+LSan Clean)

Alien, C, and Python arms `med/min <= 1.110` (Go `patch` `1.445` and Node `query` `1.271` disclosed), exact 5-language SHA-256 parity across all three workloads, `1.15x` equal-suite geomean vs best native (`2/3 #1` + 1 within-3% near-tie):

- **Validate 20,000 orders (`#1`):** Alien `-O2` **`40.39 ms`** beats C `-O3` (`57.46 ms`, **1.42x**), Go (`75.09 ms`, **1.86x**), Node V8 (`114.74 ms`, **2.84x**), and Python stdlib (`730.00 ms`, **18.07x**).
- **Diff + apply 10,000 pairs (`+2.0%` near-tie vs C):** Alien `-O2` **`71.98 ms`** sits within `+2.0%` (`0.98x`) of C `-O3` (`70.55 ms`) while beating Go (`185.86 ms`, **2.58x**), Node V8 (`313.50 ms`, **4.36x**), and Python stdlib (`479.43 ms`, **6.66x**).
- **JMESPath 20,000 queries (`#1`):** Alien `-O2` **`3.52 ms`** beats C `-O3` (`3.84 ms`, **1.09x**), Go (`4.62 ms`, **1.32x**), Node V8 (`15.41 ms`, **4.38x**), and Python stdlib (`18.62 ms`, **5.30x**).
