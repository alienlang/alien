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

- **1.747x** geometric mean for codec time against the fastest native rival on each workload.
- **1.073x** geometric mean for process wall time, including startup and input handling.
- **One loss:** WebSocket wall time trails Rust by 1.0% (Active WIP).

[All 18 arms](results.json) matched the reference outputs at [`35e30cb8c5c`](https://github.com/alienlang/alien/commit/35e30cb8c5c250ab4c3e6a8e7ab20df3b97c93e8). Nine rotated rounds ran on CPU 30 of a shared 166-CPU AMD EPYC Genoa host. Toolchains: GCC 15.2.1, Rust 1.100.0, Go 1.27.4, Node v24.19.0 and Python 3.12.15. The sanitizer runtimes were unavailable, so the C sanitizer check was skipped.

Both hardware threads of the core were at least 98% idle over the three-second preflight. One-minute load then rose from 19.28 to 33.14 during the run, and idle time was not sampled again. Treat small margins with caution.

Each bullet compares medians with the fastest native rival. Brackets give the full sample range, not a confidence interval.

- **`hpack`**
  - Codec: 61.42 ms [60.76-81.76] vs C 67.18 ms [66.79-68.22] (1.094x). The ranges overlap because of one slow Alien round; Alien won the other eight.
  - Wall: 62.71 ms [61.82-84.36] vs C 68.15 ms [67.73-69.44] (1.087x). The same slow round makes these ranges overlap.
- **`h2frames`**
  - Codec: 3.66 ms [3.45-5.03] vs Rust 6.59 ms [6.48-7.28] (1.803x).
  - Wall: 15.98 ms [14.80-17.55] vs Rust 18.32 ms [17.70-20.71] (1.146x).
- **`ws`**
  - Codec: 23.45 ms [22.83-29.88] vs Rust 63.39 ms [61.85-69.30] (2.703x).
  - Wall: 109.04 ms [101.43-123.45] vs Rust 107.99 ms [104.27-118.45] (0.990x, Active WIP). The ranges overlap, and Alien won four of nine rounds.

### Change from the previous capture

The [previous capture](https://github.com/alienlang/alien/blob/731268cc2b8/bench/h2_ws/results.json) ran on CPU 8 with one-minute load near 10.5. The HTTP/2 frame codec has also changed since then, so these two runs cannot separate a code regression from host load.

- **`h2frames` codec, Alien:** the median rose 48%, from 2.47 ms to 3.66 ms (Active WIP).
- **`h2frames` codec, C:** the median rose 11%, from 6.13 ms to 6.78 ms.
- **`h2frames` codec, Rust:** the median rose 5%, from 6.26 ms to 6.59 ms. Rust replaced C as the fastest rival.
- **`ws` codec, Alien:** the median rose 23%, from 19.10 ms to 23.45 ms (Active WIP).
- **`ws` codec, Rust:** the median rose 9%, from 58.32 ms to 63.39 ms.
