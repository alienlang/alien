# HTML5 Parse, Query and Sanitize Benchmark

Head-to-head benchmark of [`html5`](../../lib/document_mods/html5.aln), [`css_selector`](../../lib/document_mods/css_selector.aln) and [`html5_sanitize`](../../lib/document_mods/html5_sanitize.aln) against self-contained ports in C, Go, Node.js and Python 3.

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

[Median times](results.json) over nine interleaved rounds on CPU 53 at [`77070644d4`](https://github.com/alienlang/alien/commit/77070644d4037fb4e75c27fe593f8b0a37f7eafc) (GCC 15.2.1 `-O3`, Go 1.27.4, Node v24.19.0, Python 3.14.11; symmetric `PR_SET_THP_DISABLE=0`; exact SHA-256 parity across all five arms). The one-minute host load average moved from 55.01 to 51.31 on a 192-CPU host. The `clang 23.1.3` C ASan+UBSan+LSan check passed across all three workloads (`c_sanitizers: pass`, upgraded from `skip`; all timed rival baselines ran 100%).

- Zero rival slowdowns over `+10%` vs the prior capture: 11 of 12 rival cells sped up (`-3.0%` to `-22.7%`), and `Node parse` moved `+1.4%` (`58.06` to `58.90 ms`).
- All three Alien workloads sped up (`parse -9.1%`, `query -21.2%`, `sanitize -25.5%`); note that the host, CPU, and Python version (`3.12.15 -> 3.14.11`) changed between captures and most rivals sped up by similar amounts, so interleaved per-round ratios against C/Go/Node/Python are the fair cross-run comparison. On `query`, Alien's 9 samples (`21.511..44.595 ms`, `med/min 1.369`) are now completely disjoint from every C sample (`83.045..108.628 ms`, `med/min 1.046`). On `parse`, Alien (`4.779..5.843 ms`, `med/min 1.038`) and C (`4.889..6.188 ms`, `med/min 1.044`) sample ranges overlap (`1.029x` median; `1.074x` on a companion 7-round run on CPU 126).
- Companion 7-round run on CPU 126 (same commit, load `50.93 -> 47.20`, `c_sanitizers: pass`): `2.221x` vs best native / C (`parse 4.606 vs 4.946 ms [1.074x]`, `query 29.649 vs 91.926 ms [3.100x]`, `sanitize 3.500 vs 11.510 ms [3.289x]`). The checked-in JSON records the more conservative 9-round run.

Alien has the lowest median on all 3 workloads, with `parse` a near-tie (**2.058x** geometric mean vs best native / C, up from `2.012x`; Go **4.760x** up from `4.664x`, Node **14.735x** up from `12.264x`, Python **132.053x** up from `124.271x`).

- **`parse`** (near-tie with C, ranges overlap; **1.029x** vs C, down from `1.148x`; `med/min 1.038` Alien / `1.044` C):
  - Alien: 4.960 ms
  - C: 5.105 ms
  - Go: 14.427 ms
  - Node: 58.897 ms
  - Python: 505.853 ms
- **`query`** (`#1` overall, disjoint ranges; **2.949x** vs C, up from `2.582x`; `med/min 1.369` Alien / `1.046` C):
  - Alien: 29.450 ms
  - C: 86.850 ms
  - Go: 194.307 ms
  - Node: 268.222 ms
  - Python: 4,377.312 ms
- **`sanitize`** (`#1` overall; **2.870x** vs C, up from `2.746x`; `med/min 1.058` Alien / `1.025` C):
  - Alien: 3.858 ms
  - C: 11.072 ms
  - Go: 21.682 ms
  - Node: 114.134 ms
  - Python: 586.061 ms
