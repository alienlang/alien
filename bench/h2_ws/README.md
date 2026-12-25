# HTTP/2 Framing, HPACK, and WebSocket Codec Benchmark

Run from the repository root on Linux after building the compiler and tools (`make compiler tools`):

```sh
PATH="$PWD/build:$PATH" ./bench/h2_ws/run.aln 8 /tmp/h2_ws_scratch 9
```

The runner checks the C comparator under ASan and UBSan when the runtimes are available, verifies byte-exact output SHA-256 across all six arms (Alien, C, Rust, Go, Node, Python), pins every timed run to the chosen CPU with rotating arm order, and writes `results.json` inside the scratch directory. Set `ALIEN_CC` to select the C compiler.

## Workloads

- **`hpack`:** Encode and decode HTTP/2 header blocks exercising static/dynamic table indexing and Huffman coding.
- **`h2frames`:** Parse and serialize HTTP/2 binary frame streams (HEADERS, DATA, SETTINGS, WINDOW_UPDATE, PING, RST_STREAM).
- **`ws`:** Mask, frame, unframe, and unmask WebSocket payload streams including large frames.

## Recorded results

- **2.021x** geometric mean for codec time against the fastest native rival on each workload.
- **1.136x** geometric mean for process wall time, including startup and input handling.

[All 18 arms](results.json) matched the reference outputs. Nine rotated rounds ran on CPU 8 of a 166-CPU AMD EPYC Genoa host. One-minute load moved from 10.50 to 10.43. Both hardware threads were at least 98% idle over the three-second preflight. Toolchains: GCC 15.2.1, Rust 1.100.0, Go 1.27.4, Node v24.19.0 and Python 3.12.15. The sanitizer runtimes were unavailable, so the C sanitizer check was skipped.

Alien had the lowest median for each metric. Brackets below give the full sample range, not a confidence interval. The WebSocket wall times overlap, so the median lead is not decisive (Active WIP).

- **`hpack`**
  - Codec: 61.44 ms [60.79-63.20] vs C 67.01 ms [66.65-68.03] (1.091x).
  - Wall: 62.44 ms [61.71-64.20] vs C 68.25 ms [67.62-68.98] (1.093x).
- **`h2frames`**
  - Codec: 2.47 ms [2.35-3.55] vs C 6.13 ms [6.01-6.57] (2.480x).
  - Wall: 13.71 ms [13.33-15.29] vs C 17.84 ms [17.38-19.02] (1.301x).
- **`ws`**
  - Codec: 19.10 ms [18.42-19.43] vs Rust 58.32 ms [56.97-64.24] (3.053x).
  - Wall: 97.01 ms [89.50-109.02] vs Rust 99.92 ms [98.70-112.99] (1.030x).
