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

## Results

Seven interleaved rounds on one pinned CPU of a shared 192-vCPU AMD EPYC host under a load average of about 255 to 310, so single rounds are noisy. SHA-256 digests were identical across all five arms: parse `20701ec18413344b7465b67b7129e003bfa89d8dba2cd383f5f537de2ed371d2`, query `ae2290a71cc79887ff28419584b532cb6e5ab93601bfd740b491dd9ac4a207f1`, sanitize `6823c0f49bafe12b774e1a5ebba722dfbeb4e49689011480c59812228577e5f8`.

- **Parse (2 MiB document):**
  - **Alien `-O2`:** **97.6** (71.5)
  - **C `-O3` (ASan/UBSan/LSan clean):** 5.0 (4.4)
  - **Go:** 22.5 (20.3)
  - **Node.js (V8):** 117.3 (85.4)
  - **Python 3.12:** 803.8 (726.5)
- **200 `querySelectorAll` queries:**
  - **Alien `-O2`:** **309.2** (276.3)
  - **C `-O3` (ASan/UBSan/LSan clean):** 109.6 (82.9)
  - **Go:** 314.1 (193.2)
  - **Node.js (V8):** 325.6 (250.6)
  - **Python 3.12:** 6,011.1 (5,512.5)
- **Sanitize + serialize:**
  - **Alien `-O2`:** **135.2** (80.5)
  - **C `-O3` (ASan/UBSan/LSan clean):** 10.8 (9.8)
  - **Go:** 30.4 (27.2)
  - **Node.js (V8):** 342.1 (277.8)
  - **Python 3.12:** 1,026.4 (968.9)

Milliseconds per operation, median (best) of 7 rounds. Alien runs the complete WHATWG algorithms yet beats Node.js (1.20x on parse, 1.05x on queries, 2.53x on sanitize) and Python 3 (8.2x, 19.4x and 7.6x), and matches Go on queries. The profile-limited ports in C (19.5x, 2.8x and 12.5x faster than Alien) and Go (4.4x on parse and 4.5x on sanitize) remain ahead.

## Where the Time Goes

- **Parse**: the profile is flat. The tokenizer and the spec's tree-construction steps cost a few dozen small calls per token through the insertion-mode dispatcher, each reading and writing the `i64-vec` arena, and attributes travel from the tokenizer to the tree builder as lists. The ports skip most of the algorithm for this well-formed input (no scope walks, active formatting reconstruction or foster-parenting checks).
- **Query**: right-to-left matching with a tag and Bloom-signature prefilter over a document-order element index; the remaining cost is ancestor walks for descendant combinators and An+B sibling positions.
- **Sanitize**: one parse plus a single serialization pass that writes allowlisted elements and attributes straight from source slices.
