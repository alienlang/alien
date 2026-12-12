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

## Current Results and Open Compiler Optimization Opportunities

Latest CPU-72 GCC 15.2.1 codec medians (`results.json`, C ASan+UBSan pass):

- **`h2frames`:** Alien **6.87 ms** (beats Go 7.11 ms, Node 50.14 ms, Python 105.71 ms; vs Rust 5.73 ms, C 5.86 ms)
- **`hpack`:** Alien **117.62 ms** (beats Node 365.50 ms, Python 2304.95 ms; vs C 67.01 ms, Rust 79.80 ms, Go 113.22 ms)
- **`ws`:** Alien **95.94 ms** (beats Python 403.24 ms; vs Rust 49.13 ms, C 52.63 ms, Go 65.97 ms, Node 78.41 ms)

Open compiler optimization opportunities on trailing rows:

- **256-bit AVX2 `bytes-xor` intrinsic and large-object (`>= 1 MiB`) slab reuse (`ws`):** Profiling shows ~47.5% of `ws` in scalar `websocket/mask-28` XOR loops and ~42.6% in `rt_w1s_los_try_promote` plus kernel `mmap`/page-fault churn for large frame buffers. A SIMD `bytes-xor-mask4` builtin and a reusable LOS slab cache would cut both costs sharply.
- **Zero-copy `str` slices and compact lookup-table dispatch (`hpack`, `h2frames`):** Header-name/value slicing allocates fresh heap strings per header field, and HPACK Huffman decode still checks bounds per byte; borrowed string views and unchecked table indexing on masked 8-bit bytes would close the gap to C and Rust.
