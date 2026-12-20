# JSON Schema, RFC 6902 Patch, and JMESPath benchmark

Pinned, interleaved, SHA-256-verified 5-language benchmark for JSON Schema validation (20,000 orders against a 40-rule schema), RFC 6902 diff + apply (10,000 order pairs), and JMESPath evaluation (20,000 queries) comparing Alien `-O2` against C `-O3` (ASan+UBSan+LSan verified), Go, Node V8, Python stdlib, and Python `jsonschema`/`jsonpatch`.

## Run

```sh
PATH="$PWD/build:$PATH" ./bench/jsonschema/run.aln /tmp/js_bench 0 3 --out-json bench/jsonschema/results.json
```

Raw per-round millisecond samples, medians, verified digests, sanitized tool versions, C sanitizer status, and host load averages are written directly to [`results.json`](results.json).

## Verified Sweep (`results.json`, CPU 140, 7 Interleaved Rounds, GCC 15.2.1, Go 1.27.3, Node v24.19.0, Python 3.12.15, Clang 21.1.0 C ASan+UBSan+LSan Clean)

All compiled and Python arms `med/min <= 1.122` (Node `query` `1.267` disclosed), exact 5-language SHA-256 parity across all three workloads, **`1.28x` (`1.280x`)** equal-suite geomean vs best native (**`3/3 #1`** sweep):

- **Validate 20,000 orders (`#1`):** Alien `-O2` **`39.03 ms`** beats C `-O3` (`57.29 ms`, **1.47x**), Go (`75.89 ms`, **1.94x**), Node V8 (`114.83 ms`, **2.94x**), and Python stdlib (`731.58 ms`, **18.75x**).
- **Diff + apply 10,000 pairs (`#1`):** Alien `-O2` **`52.01 ms`** beats C `-O3` (`70.14 ms`, **1.35x**), Go (`211.58 ms`, **4.07x**), Node V8 (`310.47 ms`, **5.97x**), and Python stdlib (`485.90 ms`, **9.34x**).
- **JMESPath 20,000 queries (`#1`):** Alien `-O2` **`3.65 ms`** beats C `-O3` (`3.86 ms`, **1.06x**), Go (`4.63 ms`, **1.27x**), Node V8 (`15.07 ms`, **4.14x**), and Python stdlib (`18.51 ms`, **5.08x**).
