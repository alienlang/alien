# JSON Schema, RFC 6902 Patch, and JMESPath benchmark

Pinned, interleaved, SHA-256-verified 5-language benchmark for JSON Schema validation (20,000 orders against a 40-rule schema), RFC 6902 diff + apply (10,000 order pairs), and JMESPath evaluation (20,000 queries) comparing Alien `-O2` against C `-O3` (ASan+UBSan+LSan verified), Go, Node V8, Python stdlib, and Python `jsonschema`/`jsonpatch`.

## Run

```sh
PATH="$PWD/build:$PATH" ./bench/jsonschema/run.aln /tmp/js_bench 0 3 --out-json bench/jsonschema/results.json
```

Raw per-round millisecond samples, medians, verified digests, sanitized tool versions, C sanitizer status, and host load averages are written directly to [`results.json`](results.json).

## Verified Results (`results.json`, CPU 128, 7 Interleaved Rounds, GCC 15.2.1, Go 1.27.3, Node v24.19.0, Python 3.12.15, Clang 21.1.0 C ASan+UBSan+LSan Clean)

Alien, C, and Python arms `med/min <= 1.084` (Go `patch` `1.639` and Node `query` `1.283` disclosed), exact 5-language SHA-256 parity across all three workloads, `1.14x` equal-suite geomean vs best native (`1/3 #1` + 2 within-3% near-ties, 0 rows `> 3%` behind):

- **Validate 20,000 orders (`#1`):** Alien `-O2` **`37.07 ms`** beats C `-O3` (`56.54 ms`, **1.53x**), Go (`76.02 ms`, **2.05x**), Node V8 (`112.60 ms`, **3.04x**), and Python stdlib (`741.27 ms`, **20.00x**).
- **Diff + apply 10,000 pairs (`+2.6%` near-tie vs C):** Alien `-O2` **`72.76 ms`** sits within `+2.6%` (`0.97x`) of C `-O3` (`70.89 ms`) while beating Go (`214.81 ms`, **2.95x**), Node V8 (`308.03 ms`, **4.23x**), and Python stdlib (`484.31 ms`, **6.66x**).
- **JMESPath 20,000 queries (`+0.6%` near-tie vs C):** Alien `-O2` **`3.47 ms`** sits within `+0.6%` (`0.99x`) of C `-O3` (`3.45 ms`) while beating Go (`4.66 ms`, **1.34x**), Node V8 (`15.48 ms`, **4.46x**), and Python stdlib (`18.64 ms`, **5.37x**).
