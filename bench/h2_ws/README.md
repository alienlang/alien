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

Latest CPU-14 GCC 15.2.1 medians ([`results.json`](results.json), 9 interleaved rounds, one-minute host load `28.89 -> 29.38` on a 166-CPU host, symmetric THP policy; Rust 1.100.0, Go 1.27.4, Node v24.19.0, Python 3.12.15, exact SHA-256 parity across all 6 languages and all 18 arms; C sanitizer runtimes `libasan`/`libclang_rt.asan` were unavailable on the measurement host so `c_asan_ubsan: skipped: sanitizer runtimes unavailable` is recorded in `results.json`, while all timed rival baselines ran 100%). All Alien arms have `med/min <= 1.052` codec and `<= 1.077` wall (rival spread: Go `ws` codec `1.414`, Node `h2frames` codec `1.130`; all other arms `<= 1.084`). Alien sweeps **3/3 (`100%`) `#1`** on both codec (**2.082x**, up from `2.018x`) and wall (**1.160x**, up from `1.128x`) suite geometric means vs best native, improving on all three workloads:

- **`hpack` (`#1` overall, codec and wall):** Alien **60.44 ms codec / 61.54 ms wall** (`med/min` `1.009` codec / `1.012` wall) beats C (`67.25 ms` codec / `68.25 ms` wall) by **1.113x** codec and **1.109x** wall (up from `1.086x` / `1.085x`), Rust (`78.66 ms` / `79.94 ms`) by **1.302x** / **1.299x**, Go (`116.30 ms` / `118.14 ms`) by **1.924x** / **1.920x**, Node (`370.15 ms` / `417.87 ms`), and Python (`1,533.25 ms` / `1,575.68 ms`).
- **`h2frames` (`#1` overall, codec and wall):** Alien **2.41 ms codec / 13.14 ms wall** (`med/min` `1.052` codec / `1.064` wall) leads C (`6.30 ms`) by **2.615x** (up from `2.541x`), Rust (`6.40 ms`) by **2.658x**, Go (`7.88 ms`) by **3.272x**, Node (`55.57 ms`, `med/min 1.130`) by **23.065x**, and Python (`75.25 ms`) by **31.233x** on codec; wall leads C (`17.47 ms`) by **1.329x** (up from `1.295x` vs Rust), Rust (`17.91 ms`) by **1.363x**, and Go (`20.16 ms`) by **1.534x**.
- **`ws` (`#1` overall, codec and wall):** Alien **19.83 ms codec / 96.42 ms wall / 191.9 MiB RSS** (`med/min` `1.026` codec / `1.077` wall) leads Rust (`61.48 ms`) by **3.101x** (up from `2.982x`), C (`63.76 ms`) by **3.216x**, Go (`73.25 ms`, `med/min 1.414`) by **3.694x**, Node (`90.16 ms`) by **4.547x**, and Python (`504.94 ms`) by **25.468x** on codec; wall leads Rust (`102.08 ms`) by **1.059x** (up from `1.022x`), C (`105.32 ms`) by **1.092x**, and Go (`111.92 ms`) by **1.161x**; peak RSS `191.9 MiB` (`196,544 KiB`) edges Rust `193.2 MiB` (`197,884 KiB`), C `193.3 MiB` (`197,920 KiB`), and Go `194.6 MiB` (`199,260 KiB`).
