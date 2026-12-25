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

- **1.993x** geometric mean for codec time against the fastest native rival on each workload.
- **1.115x** geometric mean for process wall time, including startup and input handling.
- **No median losses:** Alien leads every rival on both metrics. The smallest lead is WebSocket wall time, 1.049x vs Rust with overlapping ranges (Active WIP).

[All 18 arms](results.json) matched the reference outputs with the compiler built at [`b64d66d1927`](https://github.com/alienlang/alien/commit/b64d66d19270f259223b36dd0ad72f732b60d1e6) and the library at [`f30143751cb`](https://github.com/alienlang/alien/commit/f30143751cb835e379f132047af4e91d838eff92). Compiler sources are identical at both commits. Nine rotated rounds ran on CPU 108 of a shared 166-CPU AMD EPYC Genoa host. Toolchains: GCC 15.2.1, Rust 1.100.0, Go 1.27.4, Node v24.19.0 and Python 3.12.15. The sanitizer runtimes were unavailable, so the C sanitizer check was skipped.

Both hardware threads of the core were at least 98% idle over the three-second preflight. One-minute load then rose from 5.61 to 7.02 during the run, and idle time was not sampled again. Treat small margins with caution.

Each bullet compares medians with the fastest native rival for that metric. Brackets give the full sample range, not a confidence interval. Alien won all nine rounds unless noted.

- **`hpack`**
  - Codec: 61.32 ms [60.23-63.60] vs C 67.50 ms [67.08-68.21] (1.101x).
  - Wall: 62.18 ms [61.00-64.44] vs C 68.36 ms [67.97-69.20] (1.099x).
- **`h2frames`**
  - Codec: 2.27 ms [2.16-2.87] vs C 5.32 ms [5.09-6.30] (2.343x). Alien's range spans 32% of its median.
  - Wall: 13.06 ms [12.48-13.53] vs Rust 15.71 ms [15.06-16.84] (1.203x).
- **`ws`**
  - Codec: 18.62 ms [17.28-19.40] vs Rust 57.17 ms [54.17-59.98] (3.070x).
  - Wall: 91.64 ms [88.14-99.33] vs Rust 96.08 ms [93.61-104.70] (1.049x). The ranges overlap, and Alien won eight of nine rounds.

### Change from the previous capture

The [previous capture](https://github.com/alienlang/alien/blob/8b2e101f61f/bench/h2_ws/results.json) ran on CPU 30 while one-minute load rose from 19.28 to 33.14. The compiler and HTTP/2 frame codec have also changed since then, and most rival medians fell too, so these two runs cannot separate code gains from lower host load.

- **`h2frames` codec, Alien:** the median fell 38%, from 3.66 ms to 2.27 ms.
- **`h2frames` codec, C:** the median fell 22%, from 6.78 ms to 5.32 ms. C replaced Rust as the fastest rival.
- **`h2frames` codec, Rust:** the median fell 18%, from 6.59 ms to 5.40 ms.
- **`ws` codec, Alien:** the median fell 21%, from 23.45 ms to 18.62 ms.
- **`ws` codec, Rust:** the median fell 10%, from 63.39 ms to 57.17 ms.
- **`ws` wall, Alien:** the median fell 16%, from 109.04 ms to 91.64 ms.
- **`ws` wall, Rust:** the median fell 11%, from 107.99 ms to 96.08 ms.
- **`hpack` codec vs Rust:** the lead narrowed from 1.278x to 1.259x.
- **`hpack` codec vs Go:** the lead narrowed from 1.949x to 1.855x.

No Alien median rose on either metric.
