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

Medians of 5 interleaved rounds pinned to one core on a shared x86-64 host (pass `--out-json <path>` or set `ALIEN_OUT_JSON`; CPU 24, GCC 15.2.1 `-O3 -march=native`, Go 1.27.3, Node v24.19.0, Python 3.14.10; see [`results.json`](results.json)). Single-core `taskset` pinning serializes V8's background JIT/GC threads onto the same core as JS execution, so relative Node.js timings shift on quiet or multi-core runs:

- **`grid_astar` (512x512, 200 queries, Active WIP vs C/Go):**
  - **Alien `-O2`:** 191.0 ms (beats Node 295.6 ms, Python 3,545.2 ms; trails C 107.3 ms, Go 166.6 ms)
- **`grid_jps` (512x512, 200 queries, Active WIP vs C/Go):**
  - **Alien `-O2`:** 24.6 ms (beats Node 90.4 ms, Python 1,106.8 ms; trails C 15.6 ms, Go 19.8 ms)
- **`road_bidir` (50k nodes, 200 queries, Active WIP vs C/Go):**
  - **Alien `-O2`:** 541.1 ms (beats Node 590.2 ms, Python 4,797.7 ms; trails C 232.2 ms, Go 406.5 ms)
- **`road_ch` (50k nodes, 2,000 queries, Active WIP vs C/Go):**
  - **Alien `-O2`:** 254.4 ms (beats Node 340.0 ms, Python 2,464.6 ms; trails C 159.1 ms, Go 201.3 ms)

In pure Alien `-O2`, JPS runs 7.77x faster than A* on the 512x512 map with identical optimal path costs, and Contraction Hierarchies runs 21.3x faster per query than Bidirectional Dijkstra on the 50,000-node road network with identical shortest-path distances and unpacked paths.

## Open Compiler Optimization Opportunities

All four pathfinding workloads remain **Active WIP** vs C `-O3` and Go. Hardware counter profiling (`perf stat`) on `road_bidir` shows Alien incurs 28% fewer L1 data-cache misses than C `-O3` (30.0M vs 41.4M) thanks to its single-buffer packed 1-word 4-ary heap, while executing more instructions and branches due to remaining compiler-level optimization opportunities:

- **Inter-procedural `pwf` writability propagation:** Calling small private `def-` heap/relaxation helpers (`pheap-up-at`, `pheap-dn-at`, `bidir-relax-f`, `astar-i64-push`) re-checks `rt_w1d_vec_writable` across call boundaries even when the caller already proved the single `!i64-vec` buffer writable.
- **Small `def-` helper inlining and range-aware BCE:** Inlining compact private heap/relaxation helpers and hoisting affine bounds checks over static heap and CSR index ranges will close the remaining instruction-count gap to C `-O3`.
