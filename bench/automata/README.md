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

## Latest Verified Results (`results.json`, CPU 24, 7 Rounds, GCC 15.2.1, Go 1.27.3, Node v24.19.0, Python 3.12.15, Clang 21.1.0 C ASan+UBSan+LSan PASS)

Compiled & Python arms `med/min <= 1.079` (max Alien `1.073`; Node `fst` `1.199` disclosed), exact 5-language checksum parity (`1741430071`, `1153655766`, `1282945994`, `1241733528`), `5.65x` equal-suite geomean vs C (`4/4 #1`, no Rust arm):

- **`sa` (`#1` overall):** Alien **41.66 ms** (**1.94x** vs C `80.65 ms`, **2.89x** Go `120.55 ms`, **4.89x** Node `203.75 ms`, **97.95x** Python `4,080.92 ms`).
- **`fm` (`#1` overall):** Alien **2.00 ms** (**2.48x** vs C `4.95 ms`, **3.57x** Go `7.12 ms`, **7.98x** Node `15.95 ms`, **106.37x** Python `212.53 ms`).
- **`ac` (`#1` overall):** Alien **2.53 ms** (**6.26x** vs C `15.81 ms`, **7.40x** Go `18.70 ms`, **10.34x** Node `26.13 ms`, **93.57x** Python `236.35 ms`).
- **`fst` (`#1` overall, comparator difference disclosed below):** Alien **36.12 ms** (**33.98x** vs C `1,227.20 ms`, **38.15x** Go `1,378.03 ms`, **40.12x** Python `1,449.04 ms`, **67.25x** Node `2,429.00 ms`).

## Methodology Notes

- **`fst` comparator note:** Alien runs its compiled minimal FST with parametric Levenshtein automaton intersection, whereas `baseline.c` walks the flat key array with weaker prefix pruning (roughly matching Python's positional chunk filter). The 33.98x speedup on `fst` reflects both the FST data structure and the simpler C comparator rather than a tuned C FST implementation.
