# HTTP/2 Framing, HPACK, and WebSocket Codec Benchmark

Run from the repository root on Linux after building the compiler and tools (`make compiler tools`):

```sh
PATH="$PWD/build:$PATH" ./bench/h2_ws/run.aln 72 /tmp/h2_ws_scratch 7
```

The runner checks the C comparator under ASan and UBSan on every workload, verifies byte-exact output SHA-256 across all six arms (Alien, C, Rust, Go, Node, Python), pins every timed run to the chosen CPU with rotating arm order, and writes `results.json` inside the scratch directory. Set `ALIEN_CC` to select the C compiler.

## Workloads

- **`hpack`:** Encode and decode HTTP/2 header blocks exercising static/dynamic table indexing and Huffman coding.
- **`h2frames`:** Parse and serialize HTTP/2 binary frame streams (HEADERS, DATA, SETTINGS, WINDOW_UPDATE, PING, RST_STREAM).
- **`ws`:** Mask, frame, unframe, and unmask WebSocket payload streams including large frames.

## Current Results (`results.json`, 3/3 `#1` Clean Sweep, Codec and Wall)

Latest CPU-6 GCC 15.2.1 medians ([`results.json`](results.json), 9 interleaved rounds, one-minute host load `35.13 -> 32.66` on a 166-CPU host, symmetric THP policy; Rust 1.100.0, Go 1.27.4, Node v24.19.0, Python 3.12.16, exact SHA-256 parity across all 6 languages; C sanitizer runtimes `libasan`/`libclang_rt.asan` were unavailable on the measurement host so `c_asan_ubsan: skipped: sanitizer runtimes unavailable` is recorded in `results.json`, while all timed rival baselines ran 100%). Alien sweeps **3/3 (`100%`) `#1`** on both codec (`2.02x` [`2.018x`], vs prior `2.243x`) and wall (`1.13x` [`1.128x`], vs prior `1.183x`) suite geometric means vs best native, with `hpack` flipping from `0.990x`/`0.992x` to **1.086x codec / 1.085x wall `#1`** against GCC 15.2.1 `-O3`:

- **`hpack` (`#1` overall, codec and wall):** Alien **62.16 ms codec / 63.21 ms wall** (`med/min` `1.016` codec / `1.015` wall) beats C (`67.48 ms` codec / `68.58 ms` wall) by **1.086x** codec and **1.085x** wall, Rust (`78.53 ms` / `79.87 ms`) by **1.26x** / **1.26x**, Go (`118.57 ms` / `120.73 ms`) by **1.91x** / **1.91x**, Node (`380.77 ms` / `430.59 ms`), and Python (`1,794.62 ms` / `1,842.92 ms`).
- **`h2frames` (`#1` overall, codec and wall):** Alien **2.49 ms codec / 13.12 ms wall** (`med/min` `1.025` codec / `1.108` wall) leads C (`6.32 ms`) by **2.54x**, Rust (`6.39 ms`) by **2.57x**, Go (`7.91 ms`) by **3.18x**, Node (`52.26 ms`) by **21.01x**, and Python (`85.36 ms`) by **34.31x** on codec; wall leads Rust (`16.99 ms`) by **1.29x**, C (`17.12 ms`) by **1.30x**, and Go (`18.38 ms`) by **1.40x**.
- **`ws` (`#1` overall, codec and wall):** Alien **21.23 ms codec / 105.62 ms wall / 191.9 MiB RSS** (`med/min` `1.113` codec / `1.175` wall) leads Rust (`63.31 ms`) by **2.98x**, C (`67.00 ms`) by **3.16x**, Go (`76.92 ms`) by **3.62x**, Node (`93.98 ms`) by **4.43x**, and Python (`522.43 ms`) by **24.60x** on codec; wall leads Rust (`107.95 ms`) by **1.02x**, C (`110.36 ms`) by **1.04x**, and Go (`121.43 ms`) by **1.15x**; peak RSS `191.9 MiB` (`196,544 KiB`) edges Rust `193.2 MiB` (`197,884 KiB`), C `193.3 MiB` (`197,920 KiB`), and Go `194.6 MiB` (`199,260 KiB`).
