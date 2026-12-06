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

| Workload | Input and verified output |
|---|---|
| Dijkstra, BFS | 50,000 vertices and 400,000 directed weighted edges, including repeated arcs. Exact distances and parents, with a fixed unreachable sentinel. |
| Tarjan SCC | The same CSR construction and an iterative DFS. Verify every vertex's component, labeled by the minimum member. There is no separate `exp.graph` DFS entry point. |
| Topological sort | Keep only forward arcs from the graph fixture. Verify lexicographically smallest order. |
| Kruskal MST | Undirected projection of the 400,000 input edges. Verify forest weight and number of components; the differential suite also checks the exact chosen edges and order. |
| Dinic max flow | Same directed graph with weights interpreted as capacities. Verify flow value from vertex 0 to 49,999; the differential suite compares the full exact cut and edge-flow certificate. |
| URI | 100,000 absolute URLs and relative references with IPv6, a default port, dot segments, and escapes. Verify normalized URI, resolved URI and decoded/re-encoded ordered form query. Rivals implement the common fixture grammar, not all RFC 3986 error semantics. |
| CIDR | 200,000 dual-stack address/prefix queries plus 514 routing records. Verify parsed address words, masked prefixes, route IDs, overlap decisions, and the collapsed route union. |
| MIME | 20,000 two-part MIME messages with preamble, epilogue, a false boundary candidate, Content-Type and RFC 2047 subjects. Verify the parsed part metadata, decoded subjects and exact bodies. |
| Cron | 500 schedules varying minute/hour/weekday masks and steps. Verify each of the first 1,000 UTC timestamps strictly after 2024-01-01 00:00:00 UTC. |

C and Rust arms are not defined for MIME and cron. The smaller fixture grammar in some rival adapters is not a claim of matching Alien's complete public API. The graph runs include each arm's input representation and construction; they are not traversal-only microbenchmarks.

## Measured results

Median end-to-end wall time in milliseconds on one pinned AMD EPYC Genoa logical CPU, nine interleaved rounds. Start/end one-minute load averages were 42.65 and 34.96 on a 192-vCPU host. [Raw results](results.json) include all wall, CPU, peak RSS and Alien allocation samples. The two measured Alien ELF files were byte-identical after rebasing onto `c68ca4fc2`.

| Workload | Alien before | Alien after | Wall change | C | Rust | Go | Node | Python |
|---|---:|---:|---:|---:|---:|---:|---:|---:|
| Dijkstra | 67.9 | 61.6 | -9.3% | 19.1 | 19.1 | 18.8 | 87.5 | 262.5 |
| BFS | 50.8 | 45.9 | -9.6% | 10.6 | 11.8 | 9.4 | 71.2 | 195.0 |
| Tarjan SCC | 57.2 | 52.0 | -9.1% | 10.0 | 12.6 | 9.8 | 83.0 | 303.3 |
| Topological sort | 30.8 | 28.1 | -8.8% | 8.9 | 11.1 | 10.3 | 81.6 | 174.9 |
| Kruskal MST | 205.4 | 87.7 | -57.3% | 69.9 | 13.2 | 39.0 | 173.8 | 426.2 |
| Dinic max flow | 551.7 | 385.3 | -30.2% | 106.3 | 277.1 | 240.9 | 283.9 | 3865.7 |
| URI | 249.8 | 229.0 | -8.3% | 52.6 | 73.3 | 239.5 | 1023.9 | 5740.5 |
| CIDR | 113.4 | 87.8 | -22.6% | 26.0 | 43.3 | 39.8 | 566.1 | 2791.0 |
| MIME | 86.6 | 80.5 | -7.1% | n/a | n/a | 116.1 | 266.1 | 27005.3 |
| Cron | 61.3 | 8.1 | -86.8% | n/a | n/a | 3.5 | 85.9 | 147.8 |

All 66 workload/arm pairs matched the canonical SHA-256, and all 594 timed runs returned the expected output signature. URI and CIDR cumulative managed allocations dropped 42.5% and 24.4%, respectively; none of the Alien peak RSS medians moved materially. MIME had the lowest median of its applicable arms. URI's 4.4% median lead over Go is within Go's sample dispersion. The native graph, CIDR and cron gaps are still substantial.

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
