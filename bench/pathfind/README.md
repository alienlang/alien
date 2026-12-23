# Spatial Pathfinding and Road-Network Routing Benchmark

Pinned, interleaved five-language benchmark comparing Alien (`query.pathfind`, `-O2`) against C (`gcc -std=c11 -O3 -march=native`), Go (`go build`, `GOMAXPROCS=1`), Node.js (V8), and CPython 3.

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

All five arms load identical binary fixtures (`grid.bin`, `road.bin`, `ch.bin`) outside the timed region and reuse generation-stamped search buffers across batch queries. Input I/O and offline CH preprocessing (`query.pathfind/ch-build`) run outside the query timing window.

## Reference Results (7 Interleaved Rounds, Pinned Core)

Medians of 7 interleaved rounds pinned to one core on an x86-64 host (pass `--out-json <path>` or set `ALIEN_OUT_JSON`; CPU 66, GCC 15.2.1 `-O3 -march=native`, Go 1.27.3, Node v24.19.0, Python 3.12.15, Clang 21.1.0 ASan+UBSan+LSan clean; all 20 arms `med/min <= 1.135`, max Alien `1.045`, `3.66x` equal-suite geomean vs best native; see [`results.json`](results.json)). Single-core `taskset` pinning serializes V8's background JIT/GC threads onto the same core as JS execution, so relative Node.js timings shift on quiet or multi-core runs:

- **`grid_astar` (512x512, 200 queries, `#1` overall):**
  - **Alien `-O2`:** 23.55 ms (**4.55x** faster than C `107.03 ms`, **7.01x** Go `165.16 ms`, **12.26x** Node `288.72 ms`, **167.10x** Python `3,934.36 ms`)
- **`grid_jps` (512x512, 200 queries, `#1` overall):**
  - **Alien `-O2`:** 5.09 ms (**3.11x** faster than C `15.81 ms`, **3.79x** Go `19.26 ms`, **17.10x** Node `86.97 ms`, **260.64x** Python `1,325.60 ms`)
- **`road_bidir` (50k nodes, 200 queries, `#1` overall):**
  - **Alien `-O2`:** 59.13 ms (**3.54x** faster than C `209.32 ms`, **6.64x** Go `392.79 ms`, **9.78x** Node `578.21 ms`, **86.23x** Python `5,098.88 ms`)
- **`road_ch` (50k nodes, 2,000 queries, `#1` overall):**
  - **Alien `-O2`:** 40.94 ms (**3.57x** faster than C `146.11 ms`, **4.54x** Go `185.73 ms`, **7.89x** Node `322.99 ms`, **70.50x** Python `2,886.37 ms`)

In pure Alien `-O2`, JPS runs **4.6x** faster than A* on the 512x512 map with identical optimal path costs, and Contraction Hierarchies runs **14.4x** faster per query than Bidirectional Dijkstra on the 50,000-node road network with identical shortest-path distances and unpacked paths.

## Pure-Stdlib Optimizations Driving the 4/4 #1 Sweep

- **64-bit JPS bitset scanning (`lib/query/pathfind_grid.aln`):** Packs grid rows and columns into split 32-bit fixnum word pairs (avoiding BigInt allocation on bit-word fills) so Jump Point Search scans up to 64 cells per step with bitwise forced-neighbor detection.
- **62-bit A* and 256-bucket Dial road queues (`lib/query/pathfind_grid.aln`, `lib/query/pathfind_road.aln`):** Uses compact generation-stamped priority buckets with automatic tier-2 fallback above `2^19` cells / `2^37` cost and fast stamp resets across batch queries.
- **Contraction Hierarchies Stall-on-Demand (`lib/query/pathfind_road.aln`):** Prunes suboptimal settled upward vertices using generation-stamped downward neighbor checks and iterative shortcut unpacking.
