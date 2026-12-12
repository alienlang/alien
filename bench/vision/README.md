# Pure Computer Vision 2048x2048 Benchmark

Pinned, interleaved five-language benchmark comparing Alien `-O2` (`vision`, 1-core and 8-core `pmap-vec`) against C (`gcc -O3 -march=native`), Go (`go build`), Node.js (V8), and Python/NumPy across four full-frame 2048x2048 pipelines.

## Running

```sh
PATH="$PWD/build:$PATH" ./bench/vision/run.aln --rounds 5 --cpu1 24 --cpus8 24-31 --out-json bench/vision/results.json
```

Pass `--out-json <path>` (or set `ALIEN_OUT_JSON`) to write structured JSON results. Tool overrides are `ALIEN_CC`, `ALIEN_NODE_BIN`, `ALIEN_PYTHON_BIN`, and `ALIEN_SANITIZER_CC`. Before timing, the harness verifies the C baseline under ASan+UBSan+LSan and requires exact 32-bit FNV-1a pixel/feature checksum parity across every arm and workload.

## Reference Results (5 Interleaved Rounds, Pinned Cores)

Checked-in measurements live in [`results.json`](results.json) (CPU 24 for 1-core, CPUs 24-31 for 8-core, GCC 15.2.1, Go 1.27.3, Node v24.19.0, Python 3.14.10 / NumPy 2.5.5, C ASan+UBSan+LSan clean). Alien ranks #1 on all four workloads on both 1-core and 8-core:

- **Gaussian Blur (sigma=3.0, hash `6cd9988b`):**
  - **Alien `-O2`:** 59.7 ms (1c) / 16.9 ms (8c) (#1; C 98.4 ms, Go 131.0 ms, Node 244.0 ms, Python 590.8 ms)
- **Canny Edge Detection (hash `7daeafe5`):**
  - **Alien `-O2`:** 74.0 ms (1c) / 27.2 ms (8c) (#1; C 83.4 ms, Go 179.1 ms, Node 268.7 ms, Python 866.5 ms)
- **Lanczos-3 Resize 2048->1024 (hash `f34ddc26`):**
  - **Alien `-O2`:** 23.8 ms (1c) / 7.2 ms (8c) (#1; C 25.8 ms, Go 33.3 ms, Node 71.3 ms, Python 482.7 ms)
- **Otsu + 8-conn CC + Harris Corners (hash `0a7e3b0b`):**
  - **Alien `-O2`:** 144.8 ms (1c) / 88.3 ms (8c) (#1; C 214.3 ms, Go 290.0 ms, Node 601.1 ms, Python 2,272.5 ms)
