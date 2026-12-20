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

Latest CPU-4 GCC 15.2.1 medians ([`results.json`](results.json), 9 interleaved rounds, all 36 codec and wall arms `med/min <= 1.090` [max Alien `1.036`]; Rust 1.99.1, Go 1.27.3, Node v24.19.0, Python 3.12.15, `clang 21.1.0` C ASan+UBSan clean, exact SHA-256 parity across all 6 languages, `1.02x` [`1.020x`] wall / `1.45x` [`1.446x`] codec suite geomean vs best native):

- **`hpack` (`#1` overall, codec and wall):** Alien **62.97 ms codec / 63.87 ms wall** (beats C `66.76 ms` codec / `67.68 ms` wall by **1.06x** / **1.06x**, Rust `77.25 ms` / `78.44 ms` by **1.23x** / **1.23x**, Go `113.48 ms` / `115.49 ms` by **1.80x** / **1.81x**, Node `364.89 ms` / `411.68 ms`, Python `1,505.45 ms` / `1,544.82 ms`).
- **`h2frames` (`#1` overall wall; Active WIP vs Rust codec):** Alien **5.79 ms codec / 15.57 ms wall** (wall time leads C `15.91 ms` by **1.02x**, Rust `15.97 ms` by **1.03x**, and Go `18.12 ms` by **1.16x**; codec beats Go `7.08 ms` [`1.22x`], Node `52.56 ms` [`9.08x`], and Python `74.35 ms` [`12.85x`] while sitting `+2.7%` behind C `5.63 ms` and `+3.3%` behind Rust `5.60 ms`).
- **`ws` (`#1` overall codec and peak RSS; `+1.9%` near-tie wall):** Alien **19.20 ms codec / 98.50 ms wall / 192.5 MiB RSS** (codec leads Rust `56.61 ms` by **2.95x**, C `57.92 ms` by **3.02x**, Go `69.66 ms` by **3.63x**, Node `83.98 ms` by **4.37x**, and Python `488.77 ms` by **25.46x**; peak RSS `192.5 MiB` beats C `193.3 MiB`, Rust `193.3 MiB`, and Go `194.5 MiB`; process wall time `98.50 ms` beats Go `108.47 ms` [**1.10x**] and sits within `+1.1%` of C `97.41 ms` and `+1.9%` of Rust `96.65 ms`).

Open compiler optimization opportunities on trailing rows:

- **Pre-timer file load (`ws` wall time):** Batched `MADV_POPULATE_WRITE` LOS allocation keeps `ws` codec at `19.20 ms` (`3.02x` C / `2.95x` Rust) and peak RSS at `192.5 MiB`; eliminating the remaining pre-timer `read-file` copy would pull process wall time (`98.50 ms`) cleanly ahead of C (`97.41 ms`) and Rust (`96.65 ms`).
- **Jump-table lowering for dense integer `case`/`cond` dispatch (`h2frames`):** Closing the remaining `+3.3%` codec gap (`5.79` vs `5.60 ms` Rust) requires jump-table lowering on frame-type dispatch and reducing per-frame allocation overhead.
