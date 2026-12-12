# JSON Schema, RFC 6902 Patch, and JMESPath benchmark

Pinned, interleaved, SHA-256-verified 5-language benchmark for JSON Schema validation (20,000 orders against a 40-rule schema), RFC 6902 diff + apply (10,000 order pairs), and JMESPath evaluation (20,000 queries) comparing Alien `-O2` against C `-O3` (ASan+UBSan+LSan verified), Go, Node V8, Python stdlib, and Python `jsonschema`/`jsonpatch`.

## Run

```sh
PATH="$PWD/build:$PATH" ./bench/jsonschema/run.aln /tmp/js_bench 0 3 --out-json bench/jsonschema/results.json
```

Raw per-round millisecond samples, medians, verified digests, sanitized tool versions, C sanitizer status, and host load averages are written directly to [`results.json`](results.json).

## Verified Results (`results.json`, CPU 16, 5 Rounds, GCC 15.2.1, Clang 21.1.0 ASan+UBSan+LSan PASS)

- **`patch` (`#1` across all 5 languages!):** Alien **`50.2 ms`** vs C `67.7 ms` (`1.35x` faster), Go `180.3 ms` (`3.59x` faster), Node V8 `297.3 ms` (`5.92x` faster), Python stdlib `406.6 ms` (`8.10x` faster). Direct-slice zero-zipper `apply-fast-ops` (`lib/jsonpatch.aln`), single-token `ptr-of` / bulk `strbuf-push-str!` escaping, unchanged-scalar fast skips in `sdiff-arr-direct`/`sdiff-obj-direct`, and typed `json-diff-ops` -> `json-patch-apply-ops` (matching C/Go typed op lists) cut `patch` from `73.9 ms` to `50.2 ms` with exact SHA-256 parity (`b882dd767038726b371cf233eef0741e5f201128a123225263b8a586a736c62f`).
- **`validate` (Active WIP, `81.1 ms` vs C `56.3 ms`, Go `74.8 ms`):** Beats Node V8 (`114.3 ms`, `1.41x`) and Python stdlib (`557.9 ms`, `6.88x`).
- **`query` (Active WIP, `7.7 ms` vs C `3.7 ms`, Go `4.4 ms`):** Beats Node V8 (`13.3 ms`, `1.73x`) and Python stdlib (`17.4 ms`, `2.26x`).
- **Open compiler/runtime opportunities:** Keeping all 20,000 parsed immutable `JVal` orders (~69 MiB) live in the old generation places validation allocations near the major-GC mark threshold; reducing nursery churn and tuning major-GC promotion pacing are Active WIP.
