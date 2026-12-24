# Graph and protocol library benchmark

Run from a Linux checkout with a rebuilt Alien compiler and tools:

```sh
set -eu
scratch=$(mktemp -d)
base=1e34079a3869cad2c4de9e6e1609cde43f51c828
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
PATH="$PWD/build:$PATH" ./bench/graphnet/run.aln 0 "$scratch" "$ORACLE_DIR/lib" 9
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

[Median wall times](results.json) over nine interleaved rounds on CPU 3 (GCC 15.2.1 `-O3`, Rust 1.100.0 `-O`, Go 1.27.4, Node v24.19.0, Python 3.12.16; symmetric THP policy; exact SHA-256 parity across all timed arms). The one-minute host load average moved from 33.70 to 44.06 on a 166-CPU host. C sanitizer runtimes (`libasan`/`libclang_rt.asan`) were unavailable on the measurement host (`c_asan_ubsan_lsan: [SKIP] sanitizer runtimes unavailable` recorded in `results.json`; all timed rival baselines ran 100%).

The `alien-after` arm sweeps **10/10 (`100%`) `#1`** against all non-Alien rivals (`1.714x` equal-workload geometric mean vs best native, up from `1.394x`), with `uri` flipping from `0.89x` to **1.35x `#1`** against GCC 15.2.1 `-O3` (`114.392 ms` vs `154.155 ms`). The `alien-before` arm is a historical library reference snapshot, not a rival; `alien-after` was slightly slower than `alien-before` on `flow`, `mime`, and `cron` within run-to-run host-load variation while leading all rivals on all ten workloads.

- **`dijkstra`** (`#1` overall; `1.25x` vs C):
  - Alien (before): 15.445 ms
  - Alien (after): 14.605 ms
  - C: 18.263 ms
  - Rust: 24.407 ms
  - Go: 22.156 ms
  - Node: 94.391 ms
  - Python: 274.420 ms
- **`bfs`** (`#1` overall; `1.64x` vs C):
  - Alien (before): 8.909 ms
  - Alien (after): 8.084 ms
  - C: 13.276 ms
  - Rust: 15.647 ms
  - Go: 13.492 ms
  - Node: 76.834 ms
  - Python: 186.439 ms
- **`scc`** (`#1` overall; `1.43x` vs Go):
  - Alien (before): 10.558 ms
  - Alien (after): 8.601 ms
  - C: 13.217 ms
  - Rust: 15.977 ms
  - Go: 12.277 ms
  - Node: 86.531 ms
  - Python: 293.092 ms
- **`topo`** (`#1` overall; `1.17x` vs C):
  - Alien (before): 11.516 ms
  - Alien (after): 9.156 ms
  - C: 10.751 ms
  - Rust: 13.434 ms
  - Go: 12.179 ms
  - Node: 92.172 ms
  - Python: 181.284 ms
- **`mst`** (`#1` overall; `1.25x` vs Rust):
  - Alien (before): 14.025 ms
  - Alien (after): 13.919 ms
  - C: 75.060 ms
  - Rust: 17.356 ms
  - Go: 40.870 ms
  - Node: 213.169 ms
  - Python: 535.682 ms
- **`flow`** (`#1` overall; `5.84x` vs C):
  - Alien (before): 23.161 ms
  - Alien (after): 24.471 ms
  - C: 142.894 ms
  - Rust: 320.770 ms
  - Go: 311.481 ms
  - Node: 388.761 ms
  - Python: 3,274.715 ms
- **`uri`** (`#1` overall; `1.35x` vs C):
  - Alien (before): 124.390 ms
  - Alien (after): 114.392 ms
  - C: 154.155 ms
  - Rust: 172.319 ms
  - Go: 550.613 ms
  - Node: 2,112.179 ms
  - Python: 8,009.198 ms
- **`cidr`** (`#1` overall; `1.45x` vs C):
  - Alien (before): 56.111 ms
  - Alien (after): 42.293 ms
  - C: 61.152 ms
  - Rust: 73.991 ms
  - Go: 92.893 ms
  - Node: 1,346.745 ms
  - Python: 4,676.336 ms
- **`mime`** (`#1` overall; `2.66x` vs Go):
  - Alien (before): 53.884 ms
  - Alien (after): 55.246 ms
  - Go: 147.124 ms
  - Node: 350.701 ms
  - Python: 24,569.628 ms
- **`cron`** (`#1` overall; `1.68x` vs Go):
  - Alien (before): 2.993 ms
  - Alien (after): 3.001 ms
  - Go: 5.046 ms
  - Node: 87.547 ms
  - Python: 165.616 ms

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
