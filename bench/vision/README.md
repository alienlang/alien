# Pure Computer Vision 2048x2048 Benchmark

Pinned, interleaved five-language benchmark comparing Alien `-O2` (`vision.vision`, 1-core and 8-core `pmap-vec`) against C (`gcc -O3 -march=native`), Go (`go build`), Node.js (V8), and Python/NumPy across four full-frame 2048x2048 pipelines.

## Running

```sh
PATH="$PWD/build:$PATH" ./bench/vision/run.aln --rounds 5 --cpu1 24 --cpus8 24-31 --out-json bench/vision/results.json
```

Pass `--out-json <path>` (or set `ALIEN_OUT_JSON`) to write structured JSON results. Tool overrides are `ALIEN_CC`, `ALIEN_NODE_BIN`, `ALIEN_PYTHON_BIN`, and `ALIEN_SANITIZER_CC`. Before timing, the harness verifies the C baseline under ASan+UBSan+LSan and requires exact 32-bit FNV-1a pixel/feature checksum parity across every arm and workload.

## Reference Results (7 Interleaved Rounds, Pinned Cores)

Checked-in measurements live in [`results.json`](results.json) (CPU 66 for 1-core, 8 distinct physical cores `66,16,78,68,90,88,72,116` for 8-core, GCC 15.2.1, Go 1.27.3, Node v24.19.0, Python 3.12.15 / NumPy 2.5.5, Clang 21.1.0 C ASan+UBSan+LSan clean; all 20 1-core arms `med/min <= 1.099`, with 8-core sub-10 ms parallel variance on `gauss` `1.179` and `lanczos` `1.293` without affecting rankings; `3.53x` 1-core equal-suite geomean vs best native). Alien ranks `#1` on all four workloads on both 1-core and 8-core:

- **Gaussian Blur (sigma=3.0, hash `6cd9988b`):**
  - **Alien `-O2`:** **28.43 ms** (1c) / **7.45 ms** (8c) (`#1`; **3.54x** 1c vs C `100.73 ms`, **4.66x** Go `132.58 ms`, **8.84x** Node `251.27 ms`, **21.92x** Python `623.16 ms`)
- **Canny Edge Detection (hash `7daeafe5`):**
  - **Alien `-O2`:** **25.73 ms** (1c) / **12.53 ms** (8c) (`#1`; **3.35x** 1c vs C `86.28 ms`, **7.15x** Go `183.88 ms`, **10.76x** Node `276.93 ms`, **35.69x** Python `918.18 ms`)
- **Lanczos-3 Resize 2048->1024 (hash `f34ddc26`):**
  - **Alien `-O2`:** **8.47 ms** (1c) / **1.80 ms** (8c) (`#1`; **3.08x** 1c vs C `26.08 ms`, **3.99x** Go `33.82 ms`, **8.57x** Node `72.61 ms`, **63.43x** Python `537.43 ms`)
- **Otsu + 8-conn CC + Harris Corners (hash `0a7e3b0b`):**
  - **Alien `-O2`:** **53.78 ms** (1c) / **20.73 ms** (8c) (`#1`; **4.23x** 1c vs C `227.35 ms`, **5.56x** Go `298.81 ms`, **11.37x** Node `611.53 ms`, **47.36x** Python `2,546.61 ms`)
