# HTML5 Parse, Query and Sanitize Benchmark

Head-to-head benchmark of [`html5`](../../lib/html5.aln), [`css_selector`](../../lib/css_selector.aln) and [`html5_sanitize`](../../lib/html5_sanitize.aln) against self-contained ports in C, Go, Node.js and Python 3.

```sh
PATH="$PWD/build:$PATH" ./bench/html5/run.aln /tmp/html5-bench [cpu] [rounds]
```

## Workloads

[`alien_arm.aln`](alien_arm.aln) generates a deterministic 2,082,022-byte HTML5 document from a fixed LCG seed: a head with meta, title, style and script raw text, navigation, sections of articles (titles, meta lines with links of varying schemes, paragraphs with inline formatting, tag lists, images, comments), data tables, forms, quotes, UTF-8 prose and markup that the sanitizer must remove (`<script>`, `<iframe>`, `on*` handlers, `javascript:` and `data:` URLs). It holds 39,791 start tags, 53,653 attributes, 28,612 character references and 1,763 comments, and parses into 94,496 nodes. It also writes 200 selectors (5 variants of 40 templates covering type, class, id and attribute selectors with every operator, `:not()`, the child-indexed and typed structural pseudo-classes with An+B, all four combinators and selector lists), which match 136,980 elements in total.

- **Parse:** Full parse of the document into a DOM (tokenizer, tree construction, finalized node index)
- **Query:** 200 `querySelectorAll` calls on a parsed document, with selectors parsed before timing
- **Sanitize:** Parse the document as a body fragment, apply the allowlist, serialize the result (one pass in every arm; the library's default options add a verification pass that re-parses and re-sanitizes the output)

## Arms and Verification

- **Alien `-O2`** runs the full WHATWG algorithms of the library (every insertion mode, adoption agency, foster parenting, the complete named reference table, Selectors 4 matching).
- **C `-O3`** ([`baseline.c`](baseline.c)), **Go** ([`baseline.go`](baseline.go), standard library only), **Node.js** ([`baseline.cjs`](baseline.cjs), V8) and **Python 3** ([`baseline.py`](baseline.py), the standard `html.parser` tokenizer with a tree builder on top) implement the benchmark profile: the explicit-end-tag, explicit-`tbody` markup the generator emits, raw-text and RCDATA elements, the named references the document uses plus numeric references, the selector forms above and the same sanitizer allowlists and URL scheme rules. They are therefore lighter than a complete HTML5 parser, which favors them.
- Before timing, the runner writes every arm's DOM serialization, query results (match counts and document-order element indices) and sanitized output, and aborts unless all five SHA-256 digests agree for each workload. The C arm is also built with `-fsanitize=address,undefined` and run on all three workloads with leak detection (`[SKIP]` when no compiler links a sanitizer build).
- Each round runs every arm pinned to one CPU with `taskset`, rotating the arm order; each arm reports milliseconds per operation after a warmup (5 repetitions for parse and sanitize, 3 for query; Python runs fewer). The table reports the median over rounds, and the runner prints the load average at the start and end.

## Measured results

[Median times](results.json) over nine interleaved rounds on CPU 1 (GCC 15.2.1 `-O3`, Go 1.27.4, Node v24.19.0, Python 3.12.16; symmetric THP policy; exact SHA-256 parity across all five arms). The one-minute host load average ran from 29.25 down to 25.83 on a 166-CPU host. C sanitizer runtimes (`libasan`/`libclang_rt.asan`) were unavailable on the measurement host (`c_sanitizers: skip` recorded in `results.json`; all timed rival baselines ran 100%).

Alien sweeps **3/3 (`100%`) `#1`** (`1.655x` geometric mean vs best native / C, compared with `1.681x` prior), with `parse` flipping from `0.86x` to **1.11x `#1`** against GCC 15.2.1 `-O3` (`6.825 ms` vs `7.561 ms`).

- **`parse`** (`#1` overall; `1.11x` vs C):
  - Alien: 6.825 ms
  - C: 7.561 ms
  - Go: 20.544 ms
  - Node: 74.219 ms
  - Python: 800.960 ms
- **`query`** (`#1` overall; `1.65x` vs C):
  - Alien: 95.778 ms
  - C: 157.636 ms
  - Go: 443.471 ms
  - Node: 416.837 ms
  - Python: 7,217.722 ms
- **`sanitize`** (`#1` overall; `2.49x` vs C):
  - Alien: 6.692 ms
  - C: 16.630 ms
  - Go: 30.345 ms
  - Node: 148.372 ms
  - Python: 1,001.114 ms
