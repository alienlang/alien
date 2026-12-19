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

Latest CPU-4 GCC 15.2.1 medians ([`results.json`](results.json), 7 interleaved rounds, all compiled and Python codec and wall arms `med/min <= 1.070` [max Alien `1.040` codec / `1.032` wall], Node `h2frames` `1.383` codec / `1.159` wall disclosed; Rust 1.99.1, Go 1.27.3, Node v24.19.0, Python 3.12.15, `clang 21.1.0` C ASan+UBSan clean, exact SHA-256 parity across all 6 languages):

- **`hpack` (`#1` overall, codec and wall):** Alien **62.81 ms codec / 63.67 ms wall** (beats C `67.42 ms` codec / `68.43 ms` wall by **1.07x** / **1.07x**, Rust `78.05 ms` / `79.26 ms` by **1.24x** / **1.24x**, Go `116.68 ms` / `118.49 ms` by **1.86x** / **1.86x**, Node `371.97 ms` / `416.83 ms`, Python `1,530.98 ms` / `1,571.16 ms`).
- **`h2frames` (`#1` overall wall; Active WIP vs C/Rust codec):** Alien **5.93 ms codec / 14.65 ms wall** (wall time leads C `15.13 ms` by **1.03x**, Rust `15.32 ms` by **1.05x**, and Go `16.90 ms` by **1.15x**; codec beats Go `7.22 ms` [`1.22x`], Node `56.17 ms` [`9.48x`], and Python `74.99 ms` [`12.65x`] while trailing Rust `5.89 ms` by `+0.7%` and C `5.75 ms` by `+3.2%`).
- **`ws` (Active WIP on codec and wall time):** Alien **61.93 ms codec / 128.79 ms wall / 256 MiB RSS** (wall improved `-9.6%` vs prior `142.53 ms`, still trailing Rust `92.82 ms`, C `94.74 ms`, and Go `106.03 ms`, driving the `0.928x` wall-time suite geomean in `stdlib_summary.json`; codec beats Go `70.21 ms` [`1.13x`], Node `83.34 ms`, and Python `483.26 ms` while regressing vs prior `17.51 ms` under THP `madvise`/`defer` LOS allocation and trailing Rust `55.69 ms` and C `58.41 ms`).

Open compiler optimization opportunities on trailing rows:

- **THP LOS allocation / pre-timer file load (`ws` codec and wall time):** Resolve the `ws` codec regression (`17.51 -> 61.93 ms`) on `thp=madvise / defrag=defer` hosts and eliminate the pre-timer `read-file` copy to bring both codec and process wall time (`128.79 ms`) and peak RSS (`256 MiB`) below C (`94.74 ms` / `193 MiB`) and Rust (`92.82 ms` / `193 MiB`).
- **Jump-table lowering for dense integer `case`/`cond` dispatch (`h2frames`):** Closing the remaining `+3.2%` codec gap (`5.93` vs `5.75 ms` C) requires jump-table lowering on frame-type dispatch and reducing per-frame allocation overhead.
