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

## Verified Sweep (`results.json`, CPU 162, 9 Interleaved Rounds, 3/3 `#1`)

Pinned CPU 162 medians (9 interleaved rounds, GCC 15.2.1 `-O3`, Go 1.27.3, Node v24.19.0, Python 3.12.15, Clang 21.1.0 C ASan+UBSan+LSan PASS on 3/3 workloads [`c_sanitizers: "pass"`], all 15 arms `med/min <= 1.126`, exact 5/5 SHA-256 parity, `1.81x` [`1.805x`] equal-suite geomean vs best native):

- **Parse 2 MiB HTML5 document (`#1`):** Alien `-O2` **`6.044 ms`** (min `5.798 ms`) beats C `-O3` (`6.294 ms`, min `6.123 ms`, **1.04x**), Go (`15.195 ms`, **2.51x**), Node V8 (`55.670 ms`, **9.21x**), and Python 3 (`550.589 ms`, **91.10x**).
- **200 `querySelectorAll` queries (`#1`):** Alien `-O2` **`41.316 ms`** beats C `-O3` (`93.468 ms`, **2.26x**), Go (`196.524 ms`, **4.76x**), Node V8 (`269.258 ms`, **6.52x**), and Python 3 (`5,227.520 ms`, **126.53x**).
- **Allowlist sanitize + serialize (`#1`):** Alien `-O2` **`5.711 ms`** beats C `-O3` (`14.252 ms`, **2.50x**), Go (`22.775 ms`, **3.99x**), Node V8 (`115.738 ms`, **20.27x**), and Python 3 (`685.251 ms`, **119.99x**).
