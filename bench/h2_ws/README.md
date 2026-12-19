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

## Current Results and Open Compiler Optimization Opportunities (Active WIP)

Latest CPU-38 GCC 15.2.1 medians ([`results.json`](results.json), 7 interleaved rounds, all 36 codec and wall arms `med/min <= 1.150` [max Alien `1.051` codec / `1.054` wall]; Rust 1.99.1, Go 1.27.3, Node v24.19.0, Python 3.12.15, `clang 21.1.0` C ASan+UBSan clean, exact SHA-256 parity across all 6 languages, flipped `#1` suite geomean `1.02x` vs best native):

- **`hpack` (`#1` overall, codec and wall):** Alien **62.77 ms codec / 63.63 ms wall** (beats C `67.57 ms` codec / `68.52 ms` wall by **1.08x** / **1.08x**, Rust `77.53 ms` / `78.68 ms` by **1.24x** / **1.24x**, Go `113.40 ms` / `115.39 ms` by **1.81x** / **1.81x**, Node `364.60 ms` / `406.04 ms`, Python `1,510.52 ms` / `1,548.48 ms`).
- **`h2frames` (`#1` overall wall; Active WIP vs Rust codec):** Alien **5.62 ms codec / 14.80 ms wall** (wall time leads C `15.06 ms` by **1.02x**, Rust `15.38 ms` by **1.04x**, and Go `16.91 ms` by **1.14x**; codec beats Go `6.81 ms` [`1.21x`], Node `50.12 ms` [`8.92x`], and Python `74.56 ms` [`13.26x`] while sitting within `+1.7%` of C `5.53 ms` and `+3.8%` behind Rust `5.42 ms`).
- **`ws` (`#1` overall codec and peak RSS; `+2.0%` near-tie wall):** Alien **19.53 ms codec / 96.72 ms wall / 192 MiB RSS** (codec leads Rust `55.53 ms` by **2.84x**, C `57.03 ms` by **2.92x**, Go `69.68 ms` by **3.57x**, Node `83.60 ms` by **4.28x**, and Python `474.02 ms` by **24.27x**; peak RSS `192 MiB` beats C `193 MiB`, Rust `193 MiB`, and Go `194 MiB`; process wall time `96.72 ms` beats Go `107.87 ms` [**1.12x**] and sits within `+2.0%` of C `94.85 ms` and `+1.8%` of Rust `95.00 ms`).

Open compiler optimization opportunities on trailing rows:

- **Pre-timer file load (`ws` wall time):** Batched `MADV_POPULATE_WRITE` LOS allocation restored `ws` codec to `19.53 ms` (`2.92x` C / `2.84x` Rust) and cut peak RSS to `192 MiB`; eliminating the remaining pre-timer `read-file` copy would pull process wall time (`96.72 ms`) cleanly ahead of C (`94.85 ms`) and Rust (`95.00 ms`).
- **Jump-table lowering for dense integer `case`/`cond` dispatch (`h2frames`):** Closing the remaining `+3.8%` codec gap (`5.62` vs `5.42 ms` Rust) requires jump-table lowering on frame-type dispatch and reducing per-frame allocation overhead.
