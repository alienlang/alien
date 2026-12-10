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

Medians of 5 interleaved rounds pinned to one core on a shared 192-vCPU x86-64 host (load average 195 to 248, GCC 11.5 `-O3 -march=native`, Go 1.27, Node v24.19, CPython 3.9). Single-core `taskset` pinning serializes V8's background JIT/GC threads onto the same core as JS execution, so relative Node.js timings shift on quiet or multi-core runs; re-run `./bench/pathfind/run.aln` in a quiet window for machine-specific comparisons:

- **`grid_astar` (512x512, 200 queries):**
  - **Alien `-O2`:** 364.6 ms
  - **C `-O3`:** 174.6 ms
  - **Go 1.27:** 193.4 ms
  - **Node v24:** 367.4 ms
  - **Python 3.9:** 5,780.0 ms
- **`grid_jps` (512x512, 200 queries):**
  - **Alien `-O2`:** 41.2 ms
  - **C `-O3`:** 26.1 ms
  - **Go 1.27:** 27.4 ms
  - **Node v24:** 113.5 ms
  - **Python 3.9:** 1,499.9 ms
- **`road_bidir` (50k nodes, 200 queries):**
  - **Alien `-O2`:** 798.0 ms
  - **C `-O3`:** 376.2 ms
  - **Go 1.27:** 478.4 ms
  - **Node v24:** 626.4 ms
  - **Python 3.9:** 7,386.1 ms
- **`road_ch` (50k nodes, 2,000 queries):**
  - **Alien `-O2`:** 360.1 ms
  - **C `-O3`:** 202.0 ms
  - **Go 1.27:** 226.5 ms
  - **Node v24:** 412.3 ms
  - **Python 3.9:** 3,820.8 ms

In pure Alien `-O2`, JPS runs 8.85x faster than A* on the 512x512 map (41.2x fewer node expansions) with identical optimal path costs, and Contraction Hierarchies runs 22.2x faster per query than Bidirectional Dijkstra on the 50,000-node road network (43.2x fewer node expansions per query) with identical shortest-path distances and unpacked paths.
