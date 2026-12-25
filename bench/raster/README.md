# 2D Vector Rasterizer, SVG and TrueType Benchmark

Compares Alien `-O2` ([`lib/raster.aln`](https://github.com/alienlang/alien/blob/b64d66d19270f259223b36dd0ad72f732b60d1e6/lib/raster.aln), [`lib/svg.aln`](https://github.com/alienlang/alien/blob/b64d66d19270f259223b36dd0ad72f732b60d1e6/lib/svg.aln), [`lib/ttf.aln`](https://github.com/alienlang/alien/blob/b64d66d19270f259223b36dd0ad72f732b60d1e6/lib/ttf.aln)) with C, Go, Node.js and Python/NumPy on a 1024x1024 scene of 500 cubic Bezier shapes (solid, linear and radial gradients, anti-aliased strokes, Porter-Duff compositing). It also renders a real SVG to PNG, without and with TrueType text.

## Running

```sh
PATH="$PWD/build:$PATH" ./bench/raster/run.aln --reps 9 --cpu 24 --out-json bench/raster/results.json
```

Pass `--out-json <path>` (or set `ALIEN_OUT_JSON`) to write JSON results. Tool overrides are `ALIEN_CC`, `ALIEN_NODE_BIN`, `ALIEN_PYTHON_BIN` and `ALIEN_SANITIZER_CC`. When a sanitizing compiler is available, the runner checks the C baseline under ASan, UBSan and LSan. It writes JSON only if every exact-pixel arm matches.

## Reference Results

### At a Glance

- **Kernel time:** `1.456x` faster than C, the fastest measured rival.
- **Wall time:** `1.637x` faster than C, the fastest measured rival.
- **Kernel time against the earlier record (Active WIP):** Alien is `5.6%` higher.
- **Wall time against the earlier record (Active WIP):** Alien is `4.9%` higher.
- **Peak memory (Active WIP):** Alien uses `3.0x` the peak RSS of C.

### Run conditions

- **Source:** [`b64d66d1927`](https://github.com/alienlang/alien/commit/b64d66d19270f259223b36dd0ad72f732b60d1e6).
- **Data:** [complete timing samples](results.json), median of nine interleaved rounds, pinned to CPU 44 on an x86-64 AMD EPYC-Genoa host. No AArch64 run is recorded here.
- **CPU sample:** CPU 44 and its sibling CPU 45 were each at least 98% idle in a three-second sample before the run.
- **Noise:** shared host; the one-minute load was 7.62 at the start and 7.12 at the end.
- **Tools:** GCC 15.2.1, Go 1.27.4, Node.js 24.19.0, Python 3.12.15 with NumPy 2.5.5; `GOMAXPROCS=2` on the single pinned CPU.
- **Verification:** Alien, C, Go and Node.js produced identical pixels (SHA-256 `66d5606a2463`). Python/NumPy output is approximate (`51c728af4a0e`); the data file's per-workload checksum is from the exact-pixel arms. All three workload checksums match the earlier record.
- **Skipped:** C ASan, UBSan and LSan (no compiler could build and link the sanitizer runtimes).
- **Skipped:** Python Pillow arm (PIL not importable).
- **Comparing records:** differences from the earlier recording are not attributed to any code change or host (the recordings were not interleaved, and conditions and some tool versions differ).

### Scene, inner kernel time

Alien `-O2` took `59.565 ms`.

- Source: [`bench/raster/scene.aln`](https://github.com/alienlang/alien/blob/b64d66d19270f259223b36dd0ad72f732b60d1e6/bench/raster/scene.aln).
- Rivals: [`C`](https://github.com/alienlang/alien/blob/b64d66d19270f259223b36dd0ad72f732b60d1e6/bench/raster/scene.c), [`Go`](https://github.com/alienlang/alien/blob/b64d66d19270f259223b36dd0ad72f732b60d1e6/bench/raster/scene.go), [`Node.js`](https://github.com/alienlang/alien/blob/b64d66d19270f259223b36dd0ad72f732b60d1e6/bench/raster/scene.js), [`Python`](https://github.com/alienlang/alien/blob/b64d66d19270f259223b36dd0ad72f732b60d1e6/bench/raster/scene.py).
- Ratios:
  - C (`gcc -O3 -march=native`): `1.456x` slower than Alien; `86.713 ms` vs `59.565 ms`.
  - Go: `2.245x` slower than Alien; `133.710 ms` vs `59.565 ms`.
  - Node.js: `5.669x` slower than Alien; `337.659 ms` vs `59.565 ms`.
  - Python/NumPy (fills only, approximate pixels): `7.045x` slower than Alien; `419.612 ms` vs `59.565 ms`.

### Scene, end-to-end wall time

Alien `-O2` took `65.643 ms`.

- Runner: [`bench/raster/run.aln`](https://github.com/alienlang/alien/blob/b64d66d19270f259223b36dd0ad72f732b60d1e6/bench/raster/run.aln).
- Ratios:
  - C (`gcc -O3 -march=native`): `1.637x` slower than Alien; `107.460 ms` vs `65.643 ms`.
  - Go: `2.148x` slower than Alien; `141.027 ms` vs `65.643 ms`.
  - Node.js: `5.863x` slower than Alien; `384.838 ms` vs `65.643 ms`.
  - Python/NumPy (fills only, approximate pixels): `7.733x` slower than Alien; `507.627 ms` vs `65.643 ms`.

### Arms against the earlier record

Absolute medians, this recording vs the earlier one. Higher is slower. These are not attributed to code or host.

- **Kernel time:**
  - Alien (Active WIP): `5.6%` higher; `59.565 ms` vs `56.424 ms`.
  - C: `12.9%` higher; `86.713 ms` vs `76.788 ms`.
  - Go: `15.3%` higher; `133.710 ms` vs `115.953 ms`.
  - Node.js: `16.0%` higher; `337.659 ms` vs `291.181 ms`.
  - Python/NumPy: `21.7%` higher; `419.612 ms` vs `344.850 ms`.
- **Wall time:**
  - Alien (Active WIP): `4.9%` higher; `65.643 ms` vs `62.563 ms`.
  - C: `10.0%` higher; `107.460 ms` vs `97.665 ms`.
  - Go: `14.7%` higher; `141.027 ms` vs `122.937 ms`.
  - Node.js: `15.1%` higher; `384.838 ms` vs `334.448 ms`.
  - Python/NumPy: `19.8%` higher; `507.627 ms` vs `423.793 ms`.
- **Alien lead, this recording vs earlier:**
  - Over C, kernel: `1.456x` vs `1.361x`.
  - Over Go, kernel: `2.245x` vs `2.055x`.
  - Over Node.js, kernel: `5.669x` vs `5.161x`.
  - Over Python/NumPy, kernel: `7.045x` vs `6.112x`.
  - Over C, wall: `1.637x` vs `1.561x`.
  - Over Go, wall: `2.148x` vs `1.965x`.
  - Over Node.js, wall: `5.863x` vs `5.346x`.
  - Over Python/NumPy, wall: `7.733x` vs `6.774x`.

### Peak memory and CPU time

These come from the same nine rounds and are printed by the runner; the data file does not store them.

- Peak RSS vs C (Active WIP): Alien uses `3.00x`; `15.6 MiB` vs `5.2 MiB`.
- Peak RSS vs Go (Active WIP): Alien uses `2.40x`; `15.6 MiB` vs `6.5 MiB`.
- Peak RSS vs Node.js: Node.js uses `4.45x`; `69.4 MiB` vs `15.6 MiB`.
- Peak RSS vs Python/NumPy: Python/NumPy uses `2.41x`; `37.6 MiB` vs `15.6 MiB`.
- CPU time vs C: C uses `2.00x`; `100.0 ms` vs `50.0 ms` (10 ms timer resolution).

### SVG to PNG

Input is [`bench-steady-state.svg`](https://github.com/alienlang/alien/blob/b64d66d19270f259223b36dd0ad72f732b60d1e6/docs/assets/charts/bench-steady-state.svg), 820x507. Each figure is a single Alien sample with no rival arm, so it supports no ranking.

- Shapes only: `5.059 ms` kernel.
- Shapes only vs the earlier record: `5.1%` lower; `5.059 ms` vs `5.329 ms`.
- With DejaVu TrueType text: `11.462 ms` kernel.
- With text vs the earlier record (Active WIP): `1.7%` higher; `11.462 ms` vs `11.268 ms`.

## Implementation Highlights and Open Work

- Reusable-delta batch rasterization ([`px32-fill-ops`](https://github.com/alienlang/alien/blob/b64d66d19270f259223b36dd0ad72f732b60d1e6/lib/raster_scan.aln#L1942)).
- Inline one-column edge deposit ([`walk-edge-mid!`](https://github.com/alienlang/alien/blob/b64d66d19270f259223b36dd0ad72f732b60d1e6/lib/raster_scan.aln#L619)).
- Zero-trigonometry round-join bisectors ([`se-join-round!`](https://github.com/alienlang/alien/blob/b64d66d19270f259223b36dd0ad72f732b60d1e6/lib/raster_stroke.aln#L589)).
- Open work: peak memory, AVX2 span blending and pre-sized or stack-allocated edge buffers.
