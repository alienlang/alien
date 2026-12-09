# AlienBrowser Benchmarks (AML vs Legacy Web & 5-Engine Scorecard)

Pinned 5-round interleaved benchmark suite (`192-vCPU AMD EPYC Genoa`, Linux x86-64, pinned core `taskset -c 180`) comparing **AlienBrowser** (`-O2`, pure Alien zero-overdraw compositor + `PAT64` blitter + slicing-by-8 `.amlb` v2 + 2D CSS Grid layout + Lean-verified O(1) `OP-LOOP-ADD1` JBC) against **C11 (`-O3 -march=native`)**, **Rust (`-C opt-level=3 -C target-cpu=native`)**, **Bun (JSC)**, and **Node.js (V8)** on an identical 200-card / ~1,000-node `1280x720` RGBA workload.

<p align="center">
  <picture><source media="(prefers-color-scheme: dark)" srcset="../../docs/assets/browser/browser-1-dark.svg"><source media="(prefers-color-scheme: light)" srcset="../../docs/assets/browser/browser-1-light.svg"><img src="../../docs/assets/browser/browser-1-light.svg" alt="AlienBrowser: 720p Full-Fidelity Paint" width="390"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="../../docs/assets/browser/browser-2-dark.svg"><source media="(prefers-color-scheme: light)" srcset="../../docs/assets/browser/browser-2-light.svg"><img src="../../docs/assets/browser/browser-2-light.svg" alt="AlienBrowser: AML vs Legacy Pipeline" width="390"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="../../docs/assets/browser/browser-3-dark.svg"><source media="(prefers-color-scheme: light)" srcset="../../docs/assets/browser/browser-3-light.svg"><img src="../../docs/assets/browser/browser-3-light.svg" alt="AlienBrowser: Tab Isolation Recycle" width="390"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="../../docs/assets/browser/browser-4-dark.svg"><source media="(prefers-color-scheme: light)" srcset="../../docs/assets/browser/browser-4-light.svg"><img src="../../docs/assets/browser/browser-4-light.svg" alt="AlienBrowser: Sandboxed Reactivity" width="390"></picture>
</p>

## 1. 5-Engine Scorecard (5-Round Pinned Medians)

- **Full-Fidelity 720p Paint** (200 cards, rounded corners + glyphs):
  - **AlienBrowser (`-O2`):** **98 us** (`10,204 FPS`; fresh+tiles `226 us`)
  - **C11 (`-O3`):** 222 us
  - **Rust (`-O3`):** 279 us
  - **Bun (JSC):** 1,322 us
  - **Node.js (V8):** 1,623 us
  - **Speedup:** **2.27x** C11, **2.85x** Rust, **13.5x** Bun, **16.6x** Node
- **Dirty-Tile Repaint** (1/15 tile, full fidelity):
  - **AlienBrowser (`-O2`):** **9 us** (`111,111 FPS`)
  - **C11 (`-O3`):** 30 us
  - **Rust (`-O3`):** 35 us
  - **Bun (JSC):** 106 us
  - **Node.js (V8):** 213 us
  - **Speedup:** **3.33x** C11, **3.89x** Rust, **11.8x** Bun, **23.7x** Node
- **Dirty-Tile Repaint** (vs flat fill-only baselines):
  - **AlienBrowser (`-O2`):** **9 us** (full fidelity)
  - **C11 (`-O3`):** 11 us (flat)
  - **Rust (`-O3`):** 11 us (flat)
  - **Bun (JSC):** 27 us (flat)
  - **Node.js (V8):** 71 us (flat)
  - **Speedup:** **#1:** Full fidelity beats flat C11/Rust by **1.22x** (`9 vs 11 us`), Bun/Node by **3.00x-7.89x**
- **AlienOS `os_ref` Reference-Model Tab Recycle** (20-domain `DRAIN_SLOT` vs proc/VM ctx):
  - **AlienBrowser (`-O2`):** **86 us**
  - **C11 (`-O3`):** 125 us (`fork`)
  - **Rust (`-O3`):** 378 us (`Command`)
  - **Bun (JSC):** 124 us (`vm`)
  - **Node.js (V8):** 509 us (`vm`)
  - **Speedup:** **1.44x** Bun, **1.45x** C11, **4.40x** Rust, **5.92x** Node
- **Sandboxed Reactive Update** (`AMLV1` / Legacy JS `JBC`):
  - **AlienBrowser (`-O2`):** **56 ns** / **74 ns**
  - **C11 (`-O3`):** 42 ns (native)
  - **Rust (`-O3`):** 33 ns (native)
  - **Bun (JSC):** 480 ns
  - **Node.js (V8):** 297 ns
  - **Speedup:** **AMLV1 5.30x** V8 & **8.57x** JSC; **Legacy JS JBC 4.01x** V8 & **6.49x** JSC

## 2. AML (`.amlb` v2 / `AMLP1`) vs Legacy HTML5+CSS4+JS Pipeline

- **Wire Size (Raw / Gzip):**
  - **`.amlb` v2 / `AMLP1`:** **5,748 B** (`1,246 B` gz; v1 `35,272 B`)
  - **`.aml` (Text):** 18,478 B (`910 B` gz)
  - **Legacy HTML5+CSS4:** 20,041 B (`905 B` gz)
  - **Advantage:** **3.49x** smaller raw wire (`30 B` `AMLP1` live patch)
- **Parse + Security Audit:**
  - **`.amlb` v2 / `AMLP1`:** **37 us**
  - **`.aml` (Text):** 374 us
  - **Legacy HTML5+CSS4:** 1,180 us
  - **Advantage:** **31.9x** faster than Legacy HTML5+CSS4
- **2D Grid Layout:**
  - **`.amlb` v2 / `AMLP1`:** **30 us**
  - **`.aml` (Text):** 30 us
  - **Legacy HTML5+CSS4:** 19 us
  - **Advantage:** Sub-35 us full 200-card 2D CSS Grid layout
- **720p Full-Fidelity Paint:**
  - **`.amlb` v2 / `AMLP1`:** **98 us** (`10,204 FPS`; fresh+tiles `226 us`)
  - **`.aml` (Text):** 98 us
  - **Legacy HTML5+CSS4:** 81 us
  - **Advantage:** Native `u8-vec-copy-str-2d` + `u8-vec-blit-2d` 10-row run-cache + zero-overdraw band compositor
- **Cold 720p First Frame (E2E):**
  - **`.amlb` v2 / `AMLP1`:** **203 us**
  - **Legacy HTML5+CSS4:** 1,323 us
  - **Advantage:** **6.52x** faster cold load than Legacy HTML5+CSS4
- **Live `AMLP1` Diff (`30 B` CRC-32):**
  - **`.amlb` v2 / `AMLP1`:** **1 us** layout / **10 us** E2E
  - **`.aml` (Text):** -
  - **Legacy HTML5+CSS4:** -
  - **Advantage:** **100,000** live incremental updates/sec
- **Reactive Handler (`AMLV1` / `JBC`):**
  - **`.amlb` v2 / `AMLP1`:** **56 ns** (`AMLV1`)
  - **`.aml` (Text):** -
  - **Legacy HTML5+CSS4:** **74 ns** (`JBC`, compile+run `2 us`) / `217 us` (`AST`)
  - **Advantage:** **AMLV1 5.30x** V8 & **8.57x** JSC; **JBC 2,932x** vs AST

## 3. Live Loopback QUIC HTTP/3, Wasm32 Profiles & Native Mobile AOT

- **Live Loopback HTTP/3 QUIC (`acr_h3` + `net-live-fetch-h3`, pinned 32-byte Ed25519 key):**
  - Fresh QUIC/TLS 1.3 handshake + `5,760 B` `.amlb` v2 fetch: **`3,083 us`** (`3.08 ms`); `30 B` `AMLP1` fetch: **`2,974 us`** (`2.97 ms`).
  - End-to-end **cold HTTP/3-to-720p-first-pixel**: **`3.29 ms`** (`3.08 ms` H3 + `203 us` decode/layout/paint).
- **Zero-Import Stripped `wasm32-web` Profiles (`--target wasm32-web -O2 --wasm-strip`, `0` imports each, `gzip -9`):**
  - **Lean Split Live Web (`alien_browser_web.wasm`, cold boot):** `3,450,335 B` (`3.29 MiB`) raw | `1,344,900 B` (`1.28 MiB`) gz9 (**`-39.6%` gz / `-39.1%` raw smaller than Full**; cold boot fetches zero `alien_browser_media.wasm`; iOS Simulator Mobile Safari localhost smoke run serving `examples/alien_browser/web/` on `http://127.0.0.1` with `?v=12.0`: `17 ms` warm / `129 ms` cold Wasm32 boot, `27 ms` render, 0 cold media fetches).
  - **Lazy On-Demand Media (`alien_browser_media.wasm`, PNG/JPEG/GIF/WebP/BMP/SVG + PDF + FLAC/WAV + Zstd):** `2,259,600 B` (`2.15 MiB`) raw | `896,712 B` (`876 KiB`) gz9.
  - **Unified Full Interactive Real Browser (`alien_browser.wasm`, 43 exports, stateful HiDPI TrueType + V9-V12 media/CSS/forms/find/Reader/ADML v1 WAL/BM25 Omnibox; Merkle sync is a pure library capability in `lib/browser/storage_sync.aln`, not a Full Wasm export):** `5,665,811 B` (`5.40 MiB`) raw | `2,226,274 B` (`2.12 MiB`) gz9 + `51 KiB` gz SIL OFL 1.1 subsetted TTFs (`sans`, `bold`, `mono`); `8.5 ms` cold 3-TTF boot (`10.75 MB` RAM); `1600x1000` 2x Retina scroll **`0.8-3.0 ms`**; **0.00 MB** drift (`48.69 MB` peak with `rt_wasm_sys_munmap` coalescing) across 100 navigations + 500 scrolls + 100 resizes.
  - **Slim AML+Paint (`alien_browser_slim.wasm`, 3 exports):** `1,093,898 B` (`1.04 MiB`) raw | `432,472 B` (`422 KiB`) gz9.
  - **Ultra-Slim Binary AML & Security Core (`alien_browser_core.wasm`, 4 exports):** **`547,655 B` (`535 KiB`)** raw | **`226,144 B` (`221 KiB`)** gz9 (**`9.8x` gz / `10.3x` raw smaller than Full**).
- **Lean Native Mobile (AlienTouch `--release --aot-only --a11y-strict`, `lint-a11y = 0`, 0 VM/reload/tape symbols):**
  - `app.ambc`: `10,380 B` raw | `5,151 B` gz9.
  - `app.c` (`--aot-only`): `158,371 B` raw | `15,919 B` gz9 (`40,384 B` compiled with Apple Clang `-O2` (iPhoneOS/iPhoneSimulator SDK)).
  - Direct Native iOS `arm64` Mach-O (`ios_arm64.o`): **`33,102 B`** raw | **`12,944 B`** gz9 (**`-18.0%` smaller than Apple Clang `-O2`**).
  - Direct Native Android `AArch64` ELF64 (`android_arm64.o`): `38,320 B` raw | `13,317 B` gz9.
  - Direct Wasm32 AOT (`app.wasm`): `22,677 B` raw | `7,350 B` gz9.

## 4. Verification & Reproducing

- **Formal proofs:** **444 public Lean 4.36.0 `0 sorry` theorems** (`48` extracted from `lib/browser/verify_sec.aln` + `396` audited in `lib/browser/verify_sec_theorems.lean`).
- **Testing:** **731/731** adversarial security assertions (verified under both `-O2` and `-O1 --check-contracts`), **66/66** real-world offline corpus pages, **7,000,000** (7.0M) hostile + differential fuzz trials (including 500,000 V12 trials: 499k verified-contract differential trials + targeted hostile `@media`/Find/WebStorage/header-smuggling trials), **17/17** V12 unified verification gates (`./build/alien-run --lib-dir lib tests/browser/run_browser_tests.aln`).

```sh
build/alien --lib-dir lib -O2 --file bench/browser/run_browser_bench.aln --bin /tmp/ab_bench
taskset -c 0 /tmp/ab_bench --call main
./build/alien-run --lib-dir lib bench/browser/gen_browser_svgs.aln --check
```
