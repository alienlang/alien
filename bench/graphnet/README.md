# Graph and protocol library benchmark

Use the [previous published suite](https://github.com/alienlang/alien/commit/5bd412b71490c9a0afdd50a5b3a21389b64a3ab2) as a reproducible reference. Its library exports all the names the current driver imports. Run from a Linux checkout with a rebuilt Alien compiler and tools:

```sh
set -eu
scratch=$(mktemp -d)
base=5bd412b71490c9a0afdd50a5b3a21389b64a3ab2
ORACLE_DIR="$scratch/oracle"
ORACLE_TAR="$scratch/oracle.tar"
if [ -e "$ORACLE_DIR" ]; then
  echo "graphnet: $ORACLE_DIR already exists; use a fresh scratch directory" >&2
  exit 1
fi
mkdir "$ORACLE_DIR"
git archive "$base" lib > "$ORACLE_TAR"
tar -xf "$ORACLE_TAR" -C "$ORACLE_DIR"
# Pick an allowed, otherwise idle logical CPU on your host.
PATH="$PWD/build:$PATH" ./bench/graphnet/run.aln 0 "$scratch" \
  "$ORACLE_DIR/lib" 9
```

`run.aln` is the benchmark driver. Both Alien arms use the same `-O2` compiler, strict types, source driver and runtime; only the library import root differs. The driver imports `query.graph` and `http.mime`. For a `BASE_LIB_DIR` that holds either module flat (`graph.aln` before Wave 3P, `mime.aln` before Wave 3R, so a mixed tree with nested `query/graph.aln` and flat `mime.aln` is supported), `run.aln` builds the `alien-before` arm from a scratch copy of the driver whose only changes are `(import graph` in place of `(import query.graph` and `(import mime` in place of `(import http.mime`, each only for the module that is flat. A `BASE_LIB_DIR` holding both layouts or neither of either module, a `query/` or `http/` that is a symlink or not a directory, or a module entry that is a symlink or not a regular file is rejected with exit 1 before anything is built. The driver uses I/O to load fixtures and write verification bytes. The five libraries also have separate `--caps none --strict-types` package gates. Rival baselines are C (`-O3`, libc), Rust (`-O`, std), Go (Go 1.24+, std), Node (`URL`/`net.isIP` with fixture-grammar adapters), and CPython (`urllib.parse`, `ipaddress`, `email`). The Node and Python executables can be overridden with `GRAPHNET_NODE` and `GRAPHNET_PYTHON`.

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

Alien led all ten [wall-time medians](results.json) against non-Alien rivals. The equal-workload geometric mean was **1.788x** against the fastest eligible native rival on each workload.

- Both Alien arms used the [same compiler and driver](https://github.com/alienlang/alien/commit/e5a60155194908d36d0fb147bff6c1b7e6859d61). The reference uses the library from the previous published suite, not the older `exp` layout, which lacks exports the driver needs. It is not a rival. The current library took longer on three tasks (Active WIP):
  - SCC: 0.6% longer than the reference.
  - MST: 2.2% longer.
  - Cron: 3.7% longer.
- Nine rotated rounds ran on CPU 98. The one-minute load went from 15.98 to 19.86 during timing. All 66 arms matched the pinned output hashes. C sanitizers were skipped because the runtimes were unavailable.
- Tools: GCC 15.2.1 `-O3`, Rust 1.100.0 `-O`, Go 1.27.4, Node v24.19.0 and Python 3.12.15.
- The URI and CIDR medians fell sharply across languages compared with the last capture. The input and output hashes match, but this change does not isolate a library speedup.
  - CIDR (Active WIP): the lead over C fell from `1.446x` to `1.121x`. C took 54% less time and Alien took 40% less. Alien won eight of nine rounds, but the ranges overlap (Alien 23.69 to 38.15 ms, C 27.44 to 31.23 ms).
  - Max flow: the lead over C fell from `5.839x` to `5.098x`.

- **`dijkstra`** (`1.378x` vs C):
  - Alien (reference): 13.370 ms
  - Alien (current): 13.241 ms
  - C: 18.245 ms
  - Rust: 24.264 ms
  - Go: 21.230 ms
  - Node: 88.836 ms
  - Python: 256.735 ms
- **`bfs`** (`1.694x` vs Go):
  - Alien (reference): 7.802 ms
  - Alien (current): 7.636 ms
  - C: 13.237 ms
  - Rust: 15.804 ms
  - Go: 12.936 ms
  - Node: 75.958 ms
  - Python: 182.545 ms
- **`scc`** (`1.718x` vs Go):
  - Alien (reference): 7.574 ms
  - Alien (current): 7.616 ms
  - C: 13.156 ms
  - Rust: 16.247 ms
  - Go: 13.085 ms
  - Node: 86.329 ms
  - Python: 281.999 ms
- **`topo`** (`1.296x` vs C):
  - Alien (reference): 8.558 ms
  - Alien (current): 8.166 ms
  - C: 10.580 ms
  - Rust: 14.274 ms
  - Go: 12.909 ms
  - Node: 87.137 ms
  - Python: 169.031 ms
- **`mst`** (`1.365x` vs Rust):
  - Alien (reference): 12.624 ms
  - Alien (current): 12.898 ms
  - C: 73.473 ms
  - Rust: 17.607 ms
  - Go: 40.310 ms
  - Node: 181.894 ms
  - Python: 457.000 ms
- **`flow`** (`5.098x` vs C):
  - Alien (reference): 21.372 ms
  - Alien (current): 20.791 ms
  - C: 105.999 ms
  - Rust: 267.568 ms
  - Go: 253.816 ms
  - Node: 309.627 ms
  - Python: 2,779.455 ms
- **`uri`** (`1.379x` vs C):
  - Alien (reference): 57.168 ms
  - Alien (current): 55.869 ms
  - C: 77.053 ms
  - Rust: 86.049 ms
  - Go: 281.741 ms
  - Node: 1,123.478 ms
  - Python: 3,704.593 ms
- **`cidr`** (`1.121x` vs C, Active WIP):
  - Alien (reference): 27.955 ms
  - Alien (current): 25.244 ms
  - C: 28.289 ms
  - Rust: 48.044 ms
  - Go: 48.194 ms
  - Node: 683.165 ms
  - Python: 2,404.947 ms
- **`mime`** (`3.630x` vs Go):
  - Alien (reference): 51.286 ms
  - Alien (current): 38.603 ms
  - Go: 140.141 ms
  - Node: 318.573 ms
  - Python: 22,523.511 ms
- **`cron`** (`1.643x` vs Go):
  - Alien (reference): 2.841 ms
  - Alien (current): 2.947 ms
  - Go: 4.841 ms
  - Node: 93.840 ms
  - Python: 152.119 ms

## What changed in Alien

- **Graph:** Keep public 64-bit CSR and result layouts. Use a four-way indexed heap, 32-bit Tarjan scratch, a fixnum fast path for edge validation, stable adaptive radix passes for large forests, and a current-arc scan that does not rewrite a cursor for every rejected residual arc.
- **URI:** Preserve the existing bounded LUT parser. Normalize and percent-convert into affine builders with bulk literal-span copies. Clean components bypass the builder; query pair validation and exact output budgets still precede emission.
- **CIDR:** Scan address digits directly and parse bounded address spans from CIDR text, without substring or per-hextet tuple copies. Retain the Patricia trie and its existing public lookup semantics.
- **MIME:** Keep SIMD-backed boundary search and skip seven ordinary header bytes per word. Any possible control byte, including CR, LF, or HTAB, returns to scalar validation in source order.
- **Cron:** Use a de Bruijn word lookup for the lowest set bit. For bounded five-field weekly batches, materialize daily offsets once and jump between allowed weekdays. Calendar-heavy cron and all RRULE paths keep the original search and work budgets.

The profiles identify remaining work in boxed graph construction/GC, heap and residual-arc walks, URI component validation, CIDR parsing and route lookup, and MIME token scanning. These are implementation costs, not evidence of a hardware ceiling.

## Differential verification

`diff.aln` generates 1,200 cases for each library plus 12 large, signed and tie-heavy MST cases. It compares full public results where order is observable, including parents, SCC IDs, forest edges, residual edge flows, and exact Result errors. URI cases mix non-ASCII bytes, malformed escapes and authority spellings. CIDR cases cover dotted and compressed address forms, prefix errors, lookup and deletion. MIME cases exercise byte values at different word offsets and truncated delimiters. Cron cases include both directions, calendar boundaries, invalid schedules, and RRULE `BYSETPOS`.

The following uses the same `scratch` and untouched `$ORACLE_DIR/lib` from above. A pre-reorg flat oracle (`graph.aln` before Wave 3P, `mime.aln` before Wave 3R) gets the same source with the flat `(import graph` or `(import mime` spelling. An oracle with both or neither layout of either module, a package directory (`query/`, `http/`) that is a symlink or not a directory, or a module entry that is a symlink or not a regular file is rejected before anything is built. `diff.aln` renders every graph and MIME result through public accessors, so its output carries no module-qualified record tag and both outputs are compared byte for byte with no rewriting. The private work directory is removed on exit:

```sh
( set -eu
  oracle="$ORACLE_DIR/lib"
  d=$(mktemp -d "$scratch/diff.XXXXXXXX")
  trap 'rm -rf -- "$d"' EXIT
  mkdir "$d/src"
  cp bench/graphnet/diff.aln "$d/src/diff.aln"
  for pm in query.graph http.mime; do
    pkg=${pm%%.*}; mod=${pm#*.}
    want="expected exactly one of $pkg/$mod.aln (nested) or $mod.aln (flat)"
    if [ -L "$oracle/$pkg" ] || { [ -e "$oracle/$pkg" ] && [ ! -d "$oracle/$pkg" ]; }; then
      echo "graphnet: $oracle/$pkg: not a real directory" >&2
      exit 1
    fi
    for f in "$oracle/$pkg/$mod.aln" "$oracle/$mod.aln"; do
      if [ -L "$f" ] || { [ -e "$f" ] && [ ! -f "$f" ]; }; then
        echo "graphnet: $f: not a regular file" >&2
        exit 1
      fi
    done
    if [ -f "$oracle/$pkg/$mod.aln" ] && [ -f "$oracle/$mod.aln" ]; then
      echo "graphnet: $oracle: $want; found both" >&2
      exit 1
    elif [ -f "$oracle/$pkg/$mod.aln" ]; then
      :
    elif [ -f "$oracle/$mod.aln" ]; then
      sed "s/(import $pkg\\.$mod /(import $mod /" "$d/src/diff.aln" > "$d/src/diff.tmp"
      if cmp -s "$d/src/diff.aln" "$d/src/diff.tmp"; then
        echo "graphnet: flat $mod import rewrite changed nothing in bench/graphnet/diff.aln" >&2
        exit 1
      fi
      mv "$d/src/diff.tmp" "$d/src/diff.aln"
    else
      echo "graphnet: $oracle: $want; found neither" >&2
      exit 1
    fi
  done
  for mode in o1 o2 a64; do
    opt=-O2; target=x86-64-linux
    case "$mode" in o1) opt=-O1;; a64) target=aarch64-linux;; esac
    for side in baseline candidate; do
      lib=lib; src=bench/graphnet/diff.aln
      if [ "$side" = baseline ]; then lib="$oracle"; src="$d/src/diff.aln"; fi
      build/alien "$opt" --target "$target" --lib-dir "$lib" --strict-types --caps fs \
        --file "$src" --bin "$d/$side-$mode"
    done
  done
  for mode in o1 o2 gc64k a64; do
    if [ "$mode" = a64 ] && ! command -v qemu-aarch64 >/dev/null; then
      printf '%s\n' '[SKIP] AArch64 differential: qemu-aarch64 not found'
      continue
    fi
    for side in baseline candidate; do
      for work in graph uri cidr mime cron; do
        bin="$d/$side-$mode"
        case "$mode" in
          gc64k) set -- "$d/$side-o2" --gc-size 65536;;
          a64) set -- qemu-aarch64 "$bin";;
          *) set -- "$bin";;
        esac
        "$@" --call write-cases --args "(\"$work\" \"$d/$side-$mode.$work\")"
        n=1200
        if [ "$work" = graph ]; then n=1212; fi
        test "$(wc -l < "$d/$side-$mode.$work")" -eq "$n"
      done
    done
    for work in graph uri cidr mime cron; do
      cmp "$d/baseline-o1.$work" "$d/baseline-$mode.$work"
      cmp "$d/baseline-$mode.$work" "$d/candidate-$mode.$work"
    done
  done
)
```
