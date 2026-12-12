# 2D Vector Rasterizer, SVG & TrueType Benchmark

Pinned, interleaved benchmark comparing Alien `-O2` (`raster`, `svg`, `ttf`) against C (`gcc -O3 -march=native`), Go (`go build`), Node.js (V8), and Python/NumPy on a 1024x1024 500-cubic-Bezier vector scene (solid/linear/radial gradients, anti-aliased strokes, Porter-Duff compositing), plus real-world SVG-to-PNG rendering with and without TrueType text.

## Running

```sh
PATH="$PWD/build:$PATH" ./bench/raster/run.aln --reps 5 --cpu 24 --out-json bench/raster/results.json
```

Pass `--out-json <path>` (or set `ALIEN_OUT_JSON`) to write structured JSON results. Tool overrides are `ALIEN_CC`, `ALIEN_NODE_BIN`, `ALIEN_PYTHON_BIN`, and `ALIEN_SANITIZER_CC`. The runner verifies the C baseline under ASan+UBSan+LSan and enforces exact RGBA SHA-256 parity (`66d5606a2463...`) across all exact-parity arms.

## Reference Results (5 Interleaved Rounds, Pinned Core)

Checked-in measurements live in [`results.json`](results.json) (CPU 24, GCC 15.2.1, Go 1.27.3, Node v24.19.0, Python 3.14.10 / NumPy 2.5.5, C ASan+UBSan+LSan clean):

- **1024x1024 500-Bezier Scene, end-to-end wall time:**
  - **Alien `-O2`:** 96.0 ms (#1; C 106.5 ms, Go 143.1 ms, Node 384.8 ms, Python/NumPy 473.3 ms)
- **1024x1024 500-Bezier Scene, inner kernel time (Active WIP vs C):**
  - **Alien `-O2`:** 89.3 ms (beats Go 135.5 ms, Node 342.2 ms, Python/NumPy 382.6 ms; trails C 85.8 ms by 4%)
- **SVG-to-PNG (`docs/assets/bench-steady-state.svg`, 820x507):**
  - **Alien `-O2` (shapes only):** 11.2 ms kernel / 14.4 ms wall
  - **Alien `-O2` (+DejaVu TTF):** 18.7 ms kernel / 22.6 ms wall

## Open Compiler Optimization Opportunities

- **Inner kernel time (Active WIP):** The remaining ~3.5 ms inner-kernel gap vs C `-O3 -march=native` comes from scalar span-blending and active-edge loop bounds checks in `lib/raster.aln`; AVX2 span-blending vectorization and loop bounds-check hoisting will close this gap.
