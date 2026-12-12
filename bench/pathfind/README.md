# Spatial Pathfinding and Road-Network Routing Benchmark

Pinned, interleaved five-language benchmark comparing Alien (`pathfind`, `-O2`) against C (`gcc -std=c11 -O3 -march=native`), Go (`go build`, `GOMAXPROCS=1`), Node.js (V8), and CPython 3.

## Running

```bash
PATH="$PWD/build:$PATH" ./bench/pathfind/run.aln --cpu 0 --rounds 5
```

Pass `--cpu N` for an idle logical CPU and an odd `--rounds` between 3 and 11 (default 3). The runner prints toolchain versions, `uptime` before and after, every sample, and per-arm median/min/max durations in nanoseconds. Every timed sample must reproduce the exact rolling distance checksum produced during fixture preparation; the C reference also runs every workload under AddressSanitizer, UndefinedBehaviorSanitizer, and LeakSanitizer (`detect_leaks=1:halt_on_error=1`) before timing.

## Workloads

- **`grid_astar`:**
  - **Fixture:** 512x512 room-and-pillar building floorplan, 200 cross-map queries
  - **Measure:** 8-way strict no-corner-cutting Octile 4-ary heap A* with path reconstruction
- **`grid_jps`:**
  - **Fixture:** Exact same 512x512 floorplan and 200 queries
  - **Measure:** 8-way strict no-corner-cutting Jump Point Search with jump-segment expansion (identical distance checksum to `grid_astar`)
- **`road_bidir`:**
  - **Fixture:** 50,000-node (250x200), 199,100-edge directed arterial+local road grid, 200 queries
  - **Measure:** Bidirectional Dijkstra (`mu <= top_f + top_b`) with full path reconstruction
- **`road_ch`:**
  - **Fixture:** Exact same 50,000-node / 199,100-edge road grid and preprocessed CH, 2,000 queries
  - **Measure:** Bidirectional upward CH query with Stall-on-Demand and iterative shortcut unpacking

All five arms load identical binary fixtures (`grid.bin`, `road.bin`, `ch.bin`) outside the timed region and reuse generation-stamped search buffers across batch queries. Input I/O and offline CH preprocessing (`pathfind/ch-build`) run outside the query timing window.

## Reference Results (5 Interleaved Rounds, Pinned Core)

Medians of 3 interleaved rounds pinned to one core on a shared x86-64 host (pass `--out-json <path>` or set `ALIEN_OUT_JSON`; CPU 64, GCC 15.2.1 `-O3 -march=native`, Go 1.27.3, Node v24.19.0, Python 3.14.10; see [`results.json`](results.json)). Single-core `taskset` pinning serializes V8's background JIT/GC threads onto the same core as JS execution, so relative Node.js timings shift on quiet or multi-core runs:

- **`grid_astar` (512x512, 200 queries, Active WIP vs C):**
  - **Alien `-O2`:** 167.7 ms (down from 188.1 ms via bijective normal-`f64` heap encoding in `lib/pathfind_grid.aln`; beats Go 168.4 ms, Node 295.0 ms, Python 3,893.7 ms; trails C 109.9 ms)
- **`grid_jps` (512x512, 200 queries, Active WIP vs C/Go):**
  - **Alien `-O2`:** 23.0 ms (down from 25.8 ms; beats Node 90.4 ms, Python 1,108.0 ms; trails C 16.0 ms, Go 19.4 ms)
- **`road_bidir` (50k nodes, 200 queries, Active WIP vs C/Go):**
  - **Alien `-O2`:** 501.7 ms (down from 537.5 ms; beats Node 599.0 ms, Python 4,631.2 ms; trails C 240.5 ms, Go 433.7 ms)
- **`road_ch` (50k nodes, 2,000 queries, Active WIP vs C/Go):**
  - **Alien `-O2`:** 232.0 ms (down from 239.6 ms; beats Node 314.7 ms, Python 2,250.4 ms; trails C 143.2 ms, Go 181.7 ms)

In pure Alien `-O2`, JPS runs 7.3x faster than A* on the 512x512 map with identical optimal path costs, and Contraction Hierarchies runs 21.6x faster per query than Bidirectional Dijkstra on the 50,000-node road network with identical shortest-path distances and unpacked paths.

## Open Compiler Optimization Opportunities (Active WIP)

All four pathfinding workloads remain **Active WIP** vs C `-O3` (and Go on JPS/road). Disassembly (`objdump -d`) and `perf` profiling isolate the exact compiler-level gaps:

- **Unboxed `i64-vec` fixnum-range load/store (`imul $8; jo; test $7; sar $3`):** Every `i64-vec-ref` in `lib/pathfind_road.aln` (`pheap-dn-at` 30.3%, `bidir-relax-b` 26.8%, `bidir-relax-f` 23.4%) re-tags the loaded 64-bit integer with `imul $8; jo` plus runtime tag checks `test $7` before comparisons; switching `lib/pathfind_grid.aln` to a bijective normal-`f64` heap eliminated all tag/overflow checks and cut `grid_astar` by 20.4 ms (beating Go). Native unboxed `i64` range/type inference across `i64-vec` loops will unlock the same gain on `road_bidir` and `road_ch`.
- **Inter-procedural `pwf` writability propagation and >6-arg register allocation:** Calling small private `def-` heap/relaxation helpers (`pheap-up-at`, `pheap-dn-at`, `bidir-relax-f/b`, `astar-i64-push`) re-checks `rt_w1d_vec_writable` across call boundaries and spills arguments #7..#13 through `%gs:0x200..0x230` TLS slots on every 3-edge road vertex expansion.
