# 2D Vector Rasterizer, SVG & TrueType Benchmark

Pinned, interleaved benchmark comparing Alien `-O2` (`raster`, `svg`, `ttf`) against C (`gcc -O3 -march=native`), Go (`go build`), Node.js (V8), and Python/NumPy on a 1024x1024 500-cubic-Bezier vector scene (solid/linear/radial gradients, anti-aliased strokes, Porter-Duff compositing), plus real-world SVG-to-PNG rendering with and without TrueType text.

## Running

```sh
PATH="$PWD/build:$PATH" ./bench/raster/run.aln --reps 5 --cpu 24 --out-json bench/raster/results.json
```

Pass `--out-json <path>` (or set `ALIEN_OUT_JSON`) to write structured JSON results. Tool overrides are `ALIEN_CC`, `ALIEN_NODE_BIN`, `ALIEN_PYTHON_BIN`, and `ALIEN_SANITIZER_CC`. The runner verifies the C baseline under ASan+UBSan+LSan and enforces exact RGBA SHA-256 parity (`66d5606a2463...`) across all exact-parity arms.

## Reference Results (7 Interleaved Rounds, Pinned Core, 2/2 `#1`)

Checked-in measurements live in [`results.json`](results.json) (CPU 96, 7 interleaved rounds, GCC 15.2.1, Go 1.27.3, Node v24.19.0, Python 3.12.15 / NumPy 2.5.5, Clang 21.1.0 C ASan+UBSan+LSan clean; all 10 arms `med/min <= 1.085`, max Alien `1.025`):

- **1024x1024 500-Bezier Scene, inner kernel time (`#1` overall):**
  - **Alien `-O2`:** **68.2 ms** (**1.26x** faster than C `86.1 ms`, **1.97x** Go `134.3 ms`, **5.11x** Node `348.5 ms`, **6.18x** Python/NumPy `421.4 ms`; exact RGBA SHA-256 parity `66d5606a2463...`)
- **1024x1024 500-Bezier Scene, end-to-end wall time (`#1` overall):**
  - **Alien `-O2`:** **75.3 ms** (**1.42x** faster than C `107.3 ms`, **1.89x** Go `142.1 ms`, **5.24x** Node `394.6 ms`, **6.77x** Python/NumPy `509.9 ms`)
- **SVG-to-PNG (`docs/assets/charts/bench-steady-state.svg`, 820x507):**
  - **Alien `-O2` (shapes only):** **7.4 ms** kernel
  - **Alien `-O2` (+DejaVu TTF):** **15.5 ms** kernel

## Implementation Highlights & Open Compiler Optimization Opportunities

- **Optimizations landed:** Added reusable-delta batch rasterization (`px32-fill-ops`, cutting scene allocations from `84.4 MB` to `44.1 MB`), circle-chord splitting with exact-guarded zero-division radial spans (`fill-rad-in-opq2!`), sequential low-spill 2x linear/solid span blending (`fill-span-semi-opq2!` packed to 6 GPRs), inline 1-column edge deposit (`walk-edge-mid!`), and zero-trig round-join bisectors (`se-join-round!`).
- **Remaining compiler headroom:** `perf stat` shows Alien already beats C on user cycles (`306.9M` vs `337.2M`) while paying `~13.7 ms` in kernel page faults (`8,893` faults vs C's `1,136`) from nursery growth on 21 MB of edge buffers; AVX2 span blending and pre-sized nursery / stack-ephemeral edge buffers would widen the lead further.
