# String-indexing and automata benchmark

From the checkout root, build the native tools and run:

```sh
PATH="$PWD/build:$PATH" ./bench/automata/run.aln --cpu 2 --rounds 3
```

Choose an allowed, idle logical CPU, preferably with an idle SMT sibling. The runner records compiler/runtime versions, `uptime` before and after, every sample, and each arm's median and range in nanoseconds. It rotates arm order between rounds and pins each sample's entire process tree to the chosen CPU. Use a quiet machine for performance comparisons. `TMPDIR` controls where each run creates its private scratch directory.

- **`sa`:**
  - **Timed workload:** SA-IS and Kasai LCP construction
  - **Data:** 1 MiB of deterministic text over 16 byte values; hashes every suffix offset and LCP
- **`fm`:**
  - **Timed workload:** FM backward-search counts
  - **Data:** 50,000 eight-byte queries over the same 1 MiB; hashes each count
- **`ac`:**
  - **Timed workload:** Aho-Corasick overlapping scan
  - **Data:** 2,000 eight-byte patterns over a 2 MiB corpus; hashes each `(start, end, id)`
- **`fst`:**
  - **Timed workload:** Exact Levenshtein radius-two queries
  - **Data:** 5,000 eight-byte queries over 50,000 sorted eight-byte keys; hashes hit IDs and exact distances, delimited by query

All five arms consume identical fixture files. Input I/O and index builds for `fm`, `ac` and `fst` are outside the timed regions, as are the output digests for `sa` and `ac`. This is an application-level comparison, not a line-for-line port: for example, the reference FM arms use 32-row occurrence masks, and Python's fuzzy search uses a positional three-chunk filter followed by exact distance checks. Alien uses its general-purpose library APIs, which also accept arbitrary bytes and variable-length keys and patterns.

A sample is accepted only if its checksum matches the independent fixed-workload checksum. The C reference also runs every workload with AddressSanitizer, UndefinedBehaviorSanitizer and LeakSanitizer; those runs are excluded from timing. Pass `--out-json bench/automata/results.json` (or set `ALIEN_OUT_JSON`) to write structured medians, raw per-round nanosecond samples, sanitized tool versions, and load averages. For exact per-result oracles and malformed-input tests, run `./tests/run_pkg_test.aln automata`.

## Methodology Notes

- **`fst` comparator note:** Alien runs its compiled minimal FST with parametric Levenshtein automaton intersection, whereas `baseline.c` walks the flat key array with weaker prefix pruning (roughly matching Python's positional chunk filter). The 6x speedup on `fst` reflects both the FST data structure and the simpler C comparator rather than a tuned C FST implementation.
