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

[Median times](results.json) over nine interleaved rounds on CPU 100 (GCC 15.2.1 `-O3`, Go 1.27.4, Node v24.19.0, Python 3.12.15; symmetric THP policy; exact SHA-256 parity across all five arms). The one-minute host load average ran from 25.47 down to 22.17 on a 166-CPU host. C sanitizer runtimes (`libasan`/`libclang_rt.asan`) were unavailable on the measurement host (`c_sanitizers: skip` recorded in `results.json`; all timed rival baselines ran 100%). All arms have `med/min <= 1.095` except Alien `query` (`1.162`, `37.379 ms` median / `32.154 ms` min; Alien's 9 `query` samples span `32.154..93.797 ms` with `8/9` faster than every C sample [`min 93.240 ms`, `max 170.855 ms`]). Note that absolute millisecond deltas vs the prior CPU-1 run reflect the CPU/host shift as well as Pass-5 changes, so interleaved per-round ratios are the fair cross-run comparison.

Alien sweeps **3/3 (`100%`) `#1`** (**2.012x** geometric mean vs best native / C, up from `1.655x`; Go `4.664x` up from `3.983x`, Node `12.264x` up from `10.162x`, Python `124.271x` up from `109.780x`), led by `query` jumping from `1.646x` to **2.582x `#1`** against GCC 15.2.1 `-O3` (`37.379 ms` vs `96.522 ms`). Per-workload Python ratios on `parse` (`117.357x -> 102.260x`, `-12.9%`) and `sanitize` (`149.599x -> 133.923x`, `-10.5%`) dipped with the CPU-100 / Python `3.12.16 -> 3.12.15` shift while `query` rose `75.359x -> 140.135x`.

- **`parse`** (`#1` overall; **1.148x** vs C, up from `1.108x`; `med/min 1.079` Alien / `1.024` C):
  - Alien: 5.459 ms
  - C: 6.268 ms
  - Go: 18.665 ms
  - Node: 58.065 ms
  - Python: 558.236 ms
- **`query`** (`#1` overall; **2.582x** vs C, up from `1.646x`; `med/min 1.162` Alien / `1.035` C):
  - Alien: 37.379 ms
  - C: 96.522 ms
  - Go: 223.607 ms
  - Node: 285.068 ms
  - Python: 5,238.088 ms
- **`sanitize`** (`#1` overall; **2.746x** vs C, up from `2.485x`; `med/min 1.023` Alien / `1.009` C):
  - Alien: 5.176 ms
  - C: 14.214 ms
  - Go: 25.671 ms
  - Node: 117.689 ms
  - Python: 693.185 ms
