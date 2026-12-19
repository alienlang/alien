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

Latest CPU-91 GCC 15.2.1 medians ([`results.json`](results.json), 7 interleaved rounds, all 18 codec arms `med/min <= 1.114` [max Alien `1.032`] and all 18 wall arms `med/min <= 1.071` [max Alien `1.020`], Rust 1.99.1, Go 1.27.3, Node v24.19.0, Python 3.12.15, `clang 21.1.0` C ASan+UBSan clean, exact SHA-256 parity across all 6 languages):

- **`hpack` (`#1` overall, codec and wall):** Alien **64.10 ms codec / 64.95 ms wall** (beats C `66.83 ms` codec / `67.79 ms` wall by **1.04x** / **1.04x**, Rust `78.55 ms` / `79.75 ms` by **1.23x** / **1.23x**, Go `113.54 ms` / `115.43 ms` by **1.77x** / **1.78x**, Node `366.42 ms` / `408.20 ms`, Python `1,534.06 ms` / `1,576.57 ms`).
- **`ws` (`#1` overall codec; wall time Active WIP):** Alien **17.51 ms codec** (beats Rust `55.00 ms` by **3.14x**, C `56.18 ms` by **3.21x**, Go `68.36 ms` by **3.90x**, Node `82.69 ms` by **4.72x**, Python `467.45 ms` by **26.69x** via tiled L1d-hot repeating-key `u8-vec` 64-wide AVX-512BW `vpxorq %zmm` masking; process wall time `142.53 ms` trails Rust `93.94 ms`, C `95.19 ms`, and Go `107.44 ms` due to pre-codec file load and drives the `0.883x` wall-time suite geomean in `stdlib_summary.json`).
- **`h2frames` (Active WIP vs C/Rust codec; dead-heat wall):** Alien **5.65 ms codec / 15.78 ms wall** (wall time sits at `+0.0%` vs C `15.77 ms` and beats Rust `15.89 ms` [`1.01x`] and Go `17.61 ms` [`1.12x`]; codec beats Go `6.85 ms` [`1.21x`], Node `50.84 ms` [`8.99x`], and Python `73.71 ms` [`13.03x`] while trailing C `5.41 ms` and Rust `5.41 ms` by `+4.5%`).

Open compiler optimization opportunities on trailing rows:

- **Zero-copy `read-file-u8` (`ws` wall time):** Codec time now leads C by `3.21x` (`17.51 ms`); eliminating the pre-timer `read-file` `str -> u8-vec` copy will bring process wall time (`142.53 ms`) and peak RSS (`256 MiB`) below C (`95.19 ms` / `193 MiB`) and Rust (`93.94 ms` / `193 MiB`).
- **Jump-table lowering for dense integer `case`/`cond` dispatch (`h2frames`):** Closing the remaining `+4.5%` codec gap (`5.65` vs `5.41 ms` C/Rust) requires jump-table lowering on frame-type dispatch and reducing per-frame allocation overhead.
