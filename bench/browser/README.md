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
| **Full-Fidelity 720p Paint** (200 cards, rounded corners + glyphs) | **124 us** (`8,065 FPS`) | 222 us | 279 us | 1,322 us | 1,623 us | **1.79x** C11, **2.25x** Rust, **10.7x** Bun, **13.1x** Node |
| **Dirty-Tile Repaint** (1/15 tile, full fidelity) | **11 us** (`90,909 FPS`) | 30 us | 35 us | 106 us | 213 us | **2.73x** C11, **3.18x** Rust, **9.64x** Bun, **19.4x** Node |
| **Dirty-Tile Repaint** (vs flat fill-only baselines) | **11 us** (full fidelity) | 11 us (flat) | 11 us (flat) | 27 us (flat) | 71 us (flat) | Full fidelity ties flat C11/Rust (`11 us`), **2.45x-6.45x** faster than Bun/Node |
| **20-Domain Tab Isolation Recycle** (`DRAIN_SLOT` vs proc/VM ctx) | **32 us** | 125 us (`fork`) | 378 us (`Command`) | 124 us (`vm`) | 509 us (`vm`) | **3.88x** Bun, **3.91x** C11, **11.8x** Rust, **15.9x** Node |
| **Sandboxed Reactive Update** (`AMLV1` / Legacy JS `JBC`) | **147 ns** / **155 ns** | 42 ns (native) | 33 ns (native) | 480 ns | 297 ns | **AMLV1 2.02x** V8 & **3.27x** JSC; **Legacy JS JBC 1.92x** V8 & **3.10x** JSC |

## 2. AML (`.amlb` v2 / `AMLP1`) vs Legacy HTML5+CSS4+JS Pipeline

| Stage (200-card / ~1,000-node 720p page) | `.amlb` v2 / `AMLP1` | `.aml` (Text) | Legacy HTML5+CSS4 | Advantage |
| :--- | :---: | :---: | :---: | :--- |
| **Wire Size (Raw / Gzip)** | **5,748 B** (`1,246 B` gz) | 18,478 B (`910 B` gz) | 20,041 B (`905 B` gz) | **3.49x** smaller raw wire (`30 B` `AMLP1` live patch) |
| **Parse + Security Audit** | **39 us** | 376 us | 1,306 us | **33.5x** faster than Legacy HTML5+CSS4 |
| **2D Grid Layout** | **37 us** | 37 us | 25 us | Sub-40 us full 200-card 2D CSS Grid layout |
| **720p Full-Fidelity Paint** | **124 us** | 124 us | 96 us | Row-copy text + zero-overdraw band compositor + `PAT64` |
| **Cold 720p First Frame (E2E)** | **207 us** | 540 us | 1,441 us | **6.96x** faster cold load than Legacy HTML5+CSS4 |
| **Live `AMLP1` Diff (`30 B` CRC-32)** | **11 us** layout / **22 us** E2E | - | - | **45,455** live incremental updates/sec |
| **Reactive Handler (`AMLV1` / `JBC`)** | **147 ns** (`AMLV1`) | - | **155 ns** (`JBC`) / `108,000 ns` (`AST`) | **697x** faster JBC vs AST; both ~2x V8 & ~3x JSC |

## 3. Live Loopback QUIC HTTP/3 Transport-to-Pixel & Wasm32 Profiles

- **Live Loopback HTTP/3 QUIC (`acr_h3` + `net-live-fetch-h3`, pinned 32-byte Ed25519 key):**
  - Fresh QUIC/TLS 1.3 handshake + `5,760 B` `.amlb` v2 fetch: **`3,083 us`** (`3.08 ms`); `30 B` `AMLP1` fetch: **`2,974 us`** (`2.97 ms`).
  - End-to-end **cold HTTP/3-to-720p-first-pixel**: **`3.29 ms`** (`3.08 ms` H3 + `207 us` decode/layout/paint).
- **Zero-Import Stripped `wasm32-web` Profiles (`strip_wasm.aln`):**
  - **Full Interactive Real Browser (24 exports, stateful HiDPI TrueType):** `3,473,679 B` (`3.31 MB`) raw | `1,372,812 B` (`1.31 MB`) gzip + `51 KiB` gz SIL OFL 1.1 subsetted TTFs (`sans`, `bold`, `mono`); `39.7 ms` 3-TTF boot (`14.8 MB` RAM); `1600x1000` 2x Retina scroll **`0.8-3.0 ms`**; **0.00 MB** drift across 100 navigations + 500 scrolls.
  - **Slim AML+Paint (3 exports):** `1,114,261 B` (`1.06 MB`) raw | `440,850 B` (`431 KiB`) gzip.
  - **Ultra-Slim Binary AML & Security Core (4 exports):** **`581,744 B` (`568 KiB`)** raw | **`234,464 B` (`229 KiB`)** gzip.

## 4. Verification & Reproducing

- **Formal proofs:** **261 public Lean 4.36.0 `0 sorry` theorems** (`18` extracted from `lib/browser/verify_sec.aln` + `243` in `lib/browser/verify_sec_theorems.lean`).
- **Testing:** **412/412** security assertions, **32/32** real-world corpus pages, **3,500,000** fuzz trials, **16/16** unified gates (`./build/alien-run --lib-dir lib tests/browser/run_browser_tests.aln`).

```sh
build/alien --lib-dir lib -O2 --file bench/browser/run_browser_bench.aln --bin /tmp/ab_bench
taskset -c 0 /tmp/ab_bench --call main
./build/alien-run --lib-dir lib bench/browser/gen_browser_svgs.aln --check
```
