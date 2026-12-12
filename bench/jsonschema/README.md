# JSON Schema, RFC 6902 Patch, and JMESPath benchmark

Pinned, interleaved, SHA-256-verified 5-language benchmark for JSON Schema validation (20,000 orders against a 40-rule schema), RFC 6902 diff + apply (10,000 order pairs), and JMESPath evaluation (20,000 queries) comparing Alien `-O2` against C `-O3` (ASan+UBSan+LSan verified), Go, Node V8, Python stdlib, and Python `jsonschema`/`jsonpatch`.

## Run

```sh
PATH="$PWD/build:$PATH" ./bench/jsonschema/run.aln /tmp/js_bench 0 3 --out-json bench/jsonschema/results.json
```

Raw per-round millisecond samples, medians, verified digests, sanitized tool versions, C sanitizer status, and host load averages are written directly to [`results.json`](results.json).

## Verified Results (`results.json`, CPU 16, 5 Rounds, GCC 15.2.1, Clang 21.1.0 ASan+UBSan+LSan PASS)

- **`patch` (`#1` across all 5 languages!):** Alien **`59.8 ms`** vs C `68.2 ms` (`1.14x` faster), Go `205.8 ms` (`3.44x` faster), Node V8 `297.9 ms` (`4.98x` faster), Python stdlib `407.3 ms` (`6.81x` faster), with all 20,000 `orders.jsonl` documents parsed into live heap identically to C, Go, Node, and Python. Direct-slice zero-zipper `apply-fast-ops` (`lib/jsonpatch.aln`) with exact `1 + len` array step accounting, single-token `ptr-of` / bulk `strbuf-push-str!` escaping, unchanged-scalar fast skips in `sdiff-arr-direct`/`sdiff-obj-direct`, and typed `json-diff-ops` -> `json-patch-apply-ops` (matching C/Go typed op lists) deliver `#1` with exact SHA-256 parity (`b882dd767038726b371cf233eef0741e5f201128a123225263b8a586a736c62f`).
- **`validate` (Active WIP, `120.2 ms` median, `79.6 ms` without major-GC mark vs C `56.3 ms`, Go `73.8 ms`, Node `112.1 ms`):** Beats Python stdlib (`558.2 ms`, `4.64x`).
- **`query` (Active WIP, `74.6 ms` median, `5.4 ms` without major-GC mark vs C `3.8 ms`, Go `4.4 ms`, Node `12.0 ms`, Python `17.2 ms`):** Major-GC mark triggered by the 69 MiB live `orders.jsonl` old-gen heap adds ~70 ms on rounds that cross the mark threshold.
- **Open compiler/runtime opportunities:** Keeping all 20,000 parsed immutable `JVal` orders (~69 MiB) live in the old generation places validation and query allocations near the major-GC mark threshold; reducing nursery churn and tuning major-GC promotion pacing are Active WIP.
