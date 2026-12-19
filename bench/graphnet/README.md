# Graph and protocol library benchmark

Run from a Linux checkout with a rebuilt Alien compiler and tools:

```sh
scratch=$(mktemp -d)
base=45a9ab44556aef75d2c5c48ff8eb94e695208a13
mkdir "$scratch/oracle"
git archive "$base" lib | tar -xf - -C "$scratch/oracle"
# Pick an allowed, otherwise idle logical CPU on your host.
PATH="$PWD/build:$PATH" ./bench/graphnet/run.aln 0 "$scratch" "$scratch/oracle/lib" 9
```

`run.aln` is the benchmark driver. Both Alien arms use the same `-O2` compiler, strict types, source driver and runtime; only the library import root differs. The driver uses I/O to load fixtures and write verification bytes. The five libraries also have separate `--caps none --strict-types` package gates. Rival baselines are C (`-O3`, libc), Rust (`-O`, std), Go (Go 1.24+, std), Node (`URL`/`net.isIP` with fixture-grammar adapters), and CPython (`urllib.parse`, `ipaddress`, `email`). The Node and Python executables can be overridden with `GRAPHNET_NODE` and `GRAPHNET_PYTHON`.

Each workload pins both input and complete canonical output SHA-256. An arm producing a different digest, missing a timing field, or exiting nonzero fails the run. Only after verification does the runner take at least nine serial rounds, each with a rotated arm order on the same `taskset` CPU. The measurement includes process startup, loading the common fixture, the computation, and constructing the canonical output, but not compilation, fixture generation, hashing, or writing the output file. The measured invocation checks output length and one byte; it does not replace full digest verification. The wait4 adapter records wall, user+system CPU, and maximum RSS. The separate `ALLOC_BYTES` run records cumulative Alien managed allocations, not peak memory or a comparable metric for other runtimes. All samples and uptime snapshots are written to `results.json` in the new run directory.

## Workloads and canonical outputs

- **Dijkstra, BFS:** 50,000 vertices and 400,000 directed weighted edges, including repeated arcs. Exact distances and parents, with a fixed unreachable sentinel.
- **Tarjan SCC:** The same CSR construction and an iterative DFS. Verify every vertex's component, labeled by the minimum member. There is no separate `graph` DFS entry point.
- **Topological sort:** Keep only forward arcs from the graph fixture. Verify lexicographically smallest order.
- **Kruskal MST:** Undirected projection of the 400,000 input edges. Verify forest weight and number of components; the differential suite also checks the exact chosen edges and order.
- **Dinic max flow:** Same directed graph with weights interpreted as capacities. Verify flow value from vertex 0 to 49,999; the differential suite compares the full exact cut and edge-flow certificate.
- **URI:** 100,000 absolute URLs and relative references with IPv6, a default port, dot segments, and escapes. Verify normalized URI, resolved URI and decoded/re-encoded ordered form query. Rivals implement the common fixture grammar, not all RFC 3986 error semantics.
- **CIDR:** 200,000 dual-stack address/prefix queries plus 514 routing records. Verify parsed address words, masked prefixes, route IDs, overlap decisions, and the collapsed route union.
- **MIME:** 20,000 two-part MIME messages with preamble, epilogue, a false boundary candidate, Content-Type and RFC 2047 subjects. Verify the parsed part metadata, decoded subjects and exact bodies.
- **Cron:** 500 schedules varying minute/hour/weekday masks and steps. Verify each of the first 1,000 UTC timestamps strictly after 2024-01-01 00:00:00 UTC.

C and Rust arms are not defined for MIME and cron. The smaller fixture grammar in some rival adapters is not a claim of matching Alien's complete public API. The graph runs include each arm's input representation and construction; they are not traversal-only microbenchmarks.

## Measured results

Median end-to-end wall time in milliseconds on pinned logical CPU `136`, nine interleaved rounds, GCC 15.2.1, `rustc 1.99.1`, Go 1.27.3, Node v24.19.0, Python 3.12.15, and Clang 21.1.0 C ASan+UBSan+LSan clean (all compiled and Python arms `med/min <= 1.114`; Node `cron` `1.365` without affecting rank). Start/end one-minute load averages were `14.68` and `13.10`. [Raw results](results.json) include all wall, CPU, peak RSS, and Alien allocation samples, comparing pre-`#1036` (`alien-before`) against `#1036` (`alien-after`).

- **Dijkstra (`#1` overall):**
  - **Alien before:** 21.85
  - **Alien after:** **14.29** (**1.16x** C, **1.44x** Go, **1.56x** Rust)
  - **Wall change:** -34.6%
  - **C:** 16.60
  - **Rust:** 22.24
  - **Go:** 20.51
  - **Node:** 85.57
  - **Python:** 244.51
- **BFS (`#1` overall):**
  - **Alien before:** 12.39
  - **Alien after:** **7.82** (**1.45x** C, **1.54x** Go, **1.70x** Rust)
  - **Wall change:** -36.9%
  - **C:** 11.32
  - **Rust:** 13.30
  - **Go:** 12.07
  - **Node:** 69.33
  - **Python:** 174.19
- **Tarjan SCC (`#1` overall):**
  - **Alien before:** 11.98
  - **Alien after:** **7.22** (**1.52x** C, **1.62x** Go, **1.87x** Rust)
  - **Wall change:** -39.7%
  - **C:** 10.97
  - **Rust:** 13.49
  - **Go:** 11.69
  - **Node:** 78.22
  - **Python:** 271.24
- **Topological sort (`#1` overall):**
  - **Alien before:** 10.64
  - **Alien after:** **8.03** (**1.10x** C, **1.41x** Go, **1.47x** Rust)
  - **Wall change:** -24.5%
  - **C:** 8.84
  - **Rust:** 11.82
  - **Go:** 11.32
  - **Node:** 81.00
  - **Python:** 163.85
- **Kruskal MST (`#1` overall):**
  - **Alien before:** 16.13
  - **Alien after:** **15.61** (**1.05x** Rust, **2.48x** Go, **4.59x** C)
  - **Wall change:** -3.3%
  - **C:** 71.61
  - **Rust:** 16.45
  - **Go:** 38.74
  - **Node:** 183.12
  - **Python:** 445.27
- **Dinic max flow (`#1` overall):**
  - **Alien before:** 87.09
  - **Alien after:** **40.68** (**2.09x** C, **5.56x** Go, **5.78x** Rust)
  - **Wall change:** -53.3%
  - **C:** 85.19
  - **Rust:** 234.93
  - **Go:** 226.17
  - **Node:** 272.18
  - **Python:** 2,709.77
- **URI (`#1` overall):**
  - **Alien before:** 108.26
  - **Alien after:** **70.26** (**1.03x** C, **1.25x** Rust, **3.91x** Go)
  - **Wall change:** -35.1%
  - **C:** 72.56
  - **Rust:** 88.06
  - **Go:** 275.04
  - **Node:** 1,101.00
  - **Python:** 3,698.77
- **CIDR (`+1.3%` near-tie vs C; beats Go `1.74x` and Rust `1.86x`):**
  - **Alien before:** 38.73
  - **Alien after:** 27.19
  - **Wall change:** -29.8%
  - **C:** 26.85
  - **Rust:** 50.44
  - **Go:** 47.19
  - **Node:** 663.65
  - **Python:** 2,402.89
- **MIME (`#1` overall):**
  - **Alien before:** 74.58
  - **Alien after:** **73.62** (**1.85x** Go, **4.01x** Node)
  - **Wall change:** -1.3%
  - **C:** n/a
  - **Rust:** n/a
  - **Go:** 136.09
  - **Node:** 295.36
  - **Python:** 22,370.34
- **Cron (`#1` overall):**
  - **Alien before:** 3.58
  - **Alien after:** **3.63** (**1.12x** Go, **25.62x** Node)
  - **Wall change:** +1.4%
  - **C:** n/a
  - **Rust:** n/a
  - **Go:** 4.05
  - **Node:** 92.95
  - **Python:** 150.46

All 66 workload/arm pairs matched the canonical SHA-256, and all 594 timed runs returned the expected output signature. Alien leads 9 of 10 workloads overall (`dijkstra`, `bfs`, `scc`, `topo`, `mst`, `flow`, `uri`, `mime`, `cron`), with `cidr` sitting within `+1.3%` of C (`27.19` vs `26.85 ms`, beating Rust `50.44` and Go `47.19 ms`).

## What changed in Alien

- **Graph:** Keep public 64-bit CSR and result layouts. Use a four-way indexed heap, 32-bit Tarjan scratch, a fixnum fast path for edge validation, stable adaptive radix passes for large forests, and a current-arc scan that does not rewrite a cursor for every rejected residual arc.
- **URI:** Preserve the existing bounded LUT parser. Normalize and percent-convert into affine builders with bulk literal-span copies. Clean components bypass the builder; query pair validation and exact output budgets still precede emission.
- **CIDR:** Scan address digits directly and parse bounded address spans from CIDR text, without substring or per-hextet tuple copies. Retain the Patricia trie and its existing public lookup semantics.
- **MIME:** Keep SIMD-backed boundary search and skip seven ordinary header bytes per word. Any possible control byte, including CR, LF, or HTAB, returns to scalar validation in source order.
- **Cron:** Use a de Bruijn word lookup for the lowest set bit. For bounded five-field weekly batches, materialize daily offsets once and jump between allowed weekdays. Calendar-heavy cron and all RRULE paths keep the original search and work budgets.

The profiles identify remaining work in boxed graph construction/GC, heap and residual-arc walks, URI component validation, CIDR parsing and route lookup, and MIME token scanning. These are implementation costs, not evidence of a hardware ceiling.

## Differential verification

`diff.aln` generates 1,200 cases for each library plus 12 large, signed and tie-heavy MST cases. It compares full public results where order is observable, including parents, SCC IDs, forest edges, residual edge flows, and exact Result errors. URI cases mix non-ASCII bytes, malformed escapes and authority spellings. CIDR cases cover dotted and compressed address forms, prefix errors, lookup and deletion. MIME cases exercise byte values at different word offsets and truncated delimiters. Cron cases include both directions, calendar boundaries, invalid schedules, and RRULE `BYSETPOS`.

The following uses the same `scratch` and untouched `oracle/lib` from above:

```sh
set -eu
for mode in o1 o2 a64; do
  opt=-O2; target=x86-64-linux
  case "$mode" in o1) opt=-O1;; a64) target=aarch64-linux;; esac
  for side in baseline candidate; do
    lib=lib
    if [ "$side" = baseline ]; then lib="$scratch/oracle/lib"; fi
    build/alien "$opt" --target "$target" --lib-dir "$lib" --strict-types --caps fs \
      --file bench/graphnet/diff.aln --bin "$scratch/$side-$mode"
  done
done
for mode in o1 o2 gc64k a64; do
  if [ "$mode" = a64 ] && ! command -v qemu-aarch64 >/dev/null; then
    printf '%s\n' '[SKIP] AArch64 differential: qemu-aarch64 not found'
    continue
  fi
  for side in baseline candidate; do
    for work in graph uri cidr mime cron; do
      bin="$scratch/$side-$mode"
      case "$mode" in
        gc64k) set -- "$scratch/$side-o2" --gc-size 65536;;
        a64) set -- qemu-aarch64 "$bin";;
        *) set -- "$bin";;
      esac
      "$@" --call write-cases --args "(\"$work\" \"$scratch/$side-$mode.$work\")"
      n=1200
      if [ "$work" = graph ]; then n=1212; fi
      test "$(wc -l < "$scratch/$side-$mode.$work")" -eq "$n"
    done
  done
  for work in graph uri cidr mime cron; do
    cmp "$scratch/baseline-o1.$work" "$scratch/baseline-$mode.$work"
    cmp "$scratch/baseline-$mode.$work" "$scratch/candidate-$mode.$work"
  done
done
```
