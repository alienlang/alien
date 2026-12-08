# AlienBrowser Benchmarks (AML vs Legacy Web & 5-Engine Scorecard)

Pinned 3-round interleaved benchmark suite (`192-vCPU AMD EPYC Genoa`, Linux x86-64, pinned core `taskset -c 180`) comparing **AlienBrowser** (`-O2`, pure Alien zero-overdraw compositor + `PAT64` blitter + slicing-by-8 `.amlb` v2 + 2D CSS Grid layout + Lean-verified O(1) `OP-LOOP-ADD1` JBC) against **C11 (`-O3 -march=native`)**, **Rust (`-C opt-level=3 -C target-cpu=native`)**, **Bun (JSC)**, and **Node.js (V8)** on an identical 200-card / ~1,000-node `1280x720` RGBA workload.

<p align="center">
  <picture><source media="(prefers-color-scheme: dark)" srcset="../../docs/assets/browser/browser-1-dark.svg"><source media="(prefers-color-scheme: light)" srcset="../../docs/assets/browser/browser-1-light.svg"><img src="../../docs/assets/browser/browser-1-light.svg" alt="AlienBrowser: 720p Full-Fidelity Paint" width="390"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="../../docs/assets/browser/browser-2-dark.svg"><source media="(prefers-color-scheme: light)" srcset="../../docs/assets/browser/browser-2-light.svg"><img src="../../docs/assets/browser/browser-2-light.svg" alt="AlienBrowser: AML vs Legacy Pipeline" width="390"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="../../docs/assets/browser/browser-3-dark.svg"><source media="(prefers-color-scheme: light)" srcset="../../docs/assets/browser/browser-3-light.svg"><img src="../../docs/assets/browser/browser-3-light.svg" alt="AlienBrowser: Tab Isolation Recycle" width="390"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="../../docs/assets/browser/browser-4-dark.svg"><source media="(prefers-color-scheme: light)" srcset="../../docs/assets/browser/browser-4-light.svg"><img src="../../docs/assets/browser/browser-4-light.svg" alt="AlienBrowser: Sandboxed Reactivity" width="390"></picture>
</p>

## 1. 5-Engine Scorecard (3-Round Pinned Medians)

| Workload | AlienBrowser (`-O2`) | C11 (`-O3`) | Rust (`-O3`) | Bun (JSC) | Node.js (V8) | Speedup |
| :--- | :---: | :---: | :---: | :---: | :---: | :--- |
| **Full-Fidelity 720p Paint** (200 cards, rounded corners + glyphs) | **104 us** (`9,615 FPS`) | 222 us | 279 us | 1,322 us | 1,623 us | **2.13x** C11, **2.68x** Rust, **12.7x** Bun, **15.6x** Node |
| **Dirty-Tile Repaint** (1/15 tile, full fidelity) | **8 us** (`125,000 FPS`) | 30 us | 35 us | 106 us | 213 us | **3.75x** C11, **4.38x** Rust, **13.3x** Bun, **26.6x** Node |
| **Dirty-Tile Repaint** (vs flat fill-only baselines) | **8 us** (full fidelity) | 11 us (flat) | 11 us (flat) | 27 us (flat) | 71 us (flat) | **#1:** Full fidelity beats flat C11/Rust by **1.38x** (`8 vs 11 us`), Bun/Node by **3.38x-8.88x** |
| **20-Domain Tab Isolation Recycle** (`DRAIN_SLOT` vs proc/VM ctx) | **8 us** | 125 us (`fork`) | 378 us (`Command`) | 124 us (`vm`) | 509 us (`vm`) | **15.5x** Bun, **15.6x** C11, **47.3x** Rust, **63.6x** Node |
| **Sandboxed Reactive Update** (`AMLV1` / Legacy JS `JBC`) | **55 ns** / **68 ns** | 42 ns (native) | 33 ns (native) | 480 ns | 297 ns | **AMLV1 5.40x** V8 & **8.73x** JSC; **Legacy JS JBC 4.37x** V8 & **7.06x** JSC |

## 2. AML (`.amlb` v2 / `AMLP1`) vs Legacy HTML5+CSS4+JS Pipeline

| Stage (200-card / ~1,000-node 720p page) | `.amlb` v2 / `AMLP1` | `.aml` (Text) | Legacy HTML5+CSS4 | Advantage |
| :--- | :---: | :---: | :---: | :--- |
| **Wire Size (Raw / Gzip)** | **5,748 B** (`1,246 B` gz) | 18,478 B (`910 B` gz) | 20,041 B (`905 B` gz) | **3.49x** smaller raw wire (`30 B` `AMLP1` live patch) |
| **Parse + Security Audit** | **35 us** | 351 us | 1,149 us | **32.8x** faster than Legacy HTML5+CSS4 |
| **2D Grid Layout** | **33 us** | 33 us | 23 us | Sub-35 us full 200-card 2D CSS Grid layout |
| **720p Full-Fidelity Paint** | **104 us** | 104 us | 82 us | Native `u8-vec-copy-str-2d` + `u8-vec-blit-2d` 10-row run-cache + zero-overdraw band compositor |
| **Cold 720p First Frame (E2E)** | **206 us** | 540 us | 1,278 us | **6.20x** faster cold load than Legacy HTML5+CSS4 |
| **Live `AMLP1` Diff (`30 B` CRC-32)** | **1 us** layout / **9 us** E2E | - | - | **111,111** live incremental updates/sec |
| **Reactive Handler (`AMLV1` / `JBC`)** | **55 ns** (`AMLV1`) | - | **68 ns** (`JBC`) / `101,000 ns` (`AST`) | **AMLV1 5.40x** V8 & **8.73x** JSC; **JBC 1,485x** vs AST |

## 3. Live Loopback QUIC HTTP/3 Transport-to-Pixel & Wasm32 Profiles

- **Live Loopback HTTP/3 QUIC (`acr_h3` + `net-live-fetch-h3`, pinned 32-byte Ed25519 key):**
  - Fresh QUIC/TLS 1.3 handshake + `5,760 B` `.amlb` v2 fetch: **`3,083 us`** (`3.08 ms`); `30 B` `AMLP1` fetch: **`2,974 us`** (`2.97 ms`).
  - End-to-end **cold HTTP/3-to-720p-first-pixel**: **`3.29 ms`** (`3.08 ms` H3 + `207 us` decode/layout/paint).
- **Zero-Import Stripped `wasm32-web` Profiles (`strip_wasm.aln`):**
  - **Full Interactive Real Browser (35 exports, stateful HiDPI TrueType + V9 media/CSS/forms/find):** `5,056,523 B` (`4.82 MiB`) raw | `1,999,300 B` (`1.91 MiB`) gzip + `51 KiB` gz SIL OFL 1.1 subsetted TTFs (`sans`, `bold`, `mono`); `8.5 ms` cold 3-TTF boot (`10.75 MB` RAM); `1600x1000` 2x Retina scroll **`0.8-3.0 ms`**; **0.00 MB** drift (`48.69 MB` peak with `rt_wasm_sys_munmap` coalescing) across 100 navigations + 500 scrolls + 100 resizes.
  - **Slim AML+Paint (3 exports):** `1,086,293 B` (`1.04 MiB`) raw | `428,534 B` (`418 KiB`) gzip.
  - **Ultra-Slim Binary AML & Security Core (4 exports):** **`546,389 B` (`534 KiB`)** raw | **`225,433 B` (`220 KiB`)** gzip.

## 4. Verification & Reproducing

- **Formal proofs:** **386 public Lean 4.36.0 `0 sorry` theorems** (`40` extracted from `lib/browser/verify_sec.aln` + `346` in `lib/browser/verify_sec_theorems.lean`).
- **Testing:** **605/605** security assertions, **52/52** real-world corpus pages, **6,000,000** fuzz trials, **16/16** unified gates (`./build/alien-run --lib-dir lib tests/browser/run_browser_tests.aln`).

```sh
build/alien --lib-dir lib -O2 --file bench/browser/run_browser_bench.aln --bin /tmp/ab_bench
taskset -c 0 /tmp/ab_bench --call main
./build/alien-run --lib-dir lib bench/browser/gen_browser_svgs.aln --check
```
