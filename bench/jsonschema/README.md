# JSON Schema, RFC 6902 Patch, and JMESPath benchmark

Pinned, interleaved, SHA-256-verified 5-language benchmark for JSON Schema validation (20,000 orders against a 40-rule schema), RFC 6902 diff + apply (10,000 order pairs), and JMESPath evaluation (20,000 queries) comparing Alien `-O2` against C `-O3` (ASan+UBSan+LSan verified), Go, Node V8, Python stdlib, and Python `jsonschema`/`jsonpatch`.

## Run

```sh
PATH="$PWD/build:$PATH" ./bench/jsonschema/run.aln /tmp/js_bench 0 3 --out-json bench/jsonschema/results.json
```

Raw per-round millisecond samples, medians, verified digests, sanitized tool versions, C sanitizer status, and host load averages are written directly to [`results.json`](results.json).

## Open Compiler Optimization Opportunities (Active WIP)

- **Validate, Patch, and Query (Active WIP vs C and Go):** Alien beats Python stdlib (4.5x-7x), Python `jsonschema`/`jsonpatch` (20x-47x), Node V8 on patch and query (2x-4x), and Go on patch (2.4x), while trailing C `-O3` on all three workloads and Go on validate/query.
- **Major-GC pacing on large live fixtures:** Keeping all 20,000 parsed immutable `JVal` orders (~69 MiB) live in the old generation places small query/validation allocations near the major-GC mark threshold. Reducing nursery churn and tuning major-GC promotion pacing are open compiler/runtime optimization opportunities.
