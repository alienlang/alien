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
  - **AlienBrowser (`-O2`):** **98 us** (`10,204 FPS`; fresh+tiles `223 us`)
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
- **AlienOS `os_ref` Reference-Model Tab Recycle** (20-domain `DRAIN_SLOT` vs OS proc/VM ctx):
  - **AlienBrowser (`-O2`) idle-slot `os_ref` recycle (0 queued frames):** **7 us**
  - **AlienBrowser (`-O2`) loaded-queue drained recycle (2 queued outbound IPC frames on `ch-tab-0-svc` and `ch-tab-0-comp`):** **91 us** (matched 5-round Perf Wave 8 A/B cut `184 -> 91 us` = `2.02x` via cap-table identity reuse & empty-queue short-circuiting while preserving full `ipc_recv`, `mem_unmap`, and crash/recovery/respawn)
  - **Reference OS process / VM context baselines:** Bun (JSC) `124 us` (`vm`), C11 (`-O3`) `125 us` (`fork`), Rust (`-O3`) `378 us` (`Command`), Node.js (V8) `509 us` (`vm`)
  - **Scope note:** C11/Rust/Bun/Node baselines measure OS process or VM teardown rather than in-process reference-kernel slots, so no cross-paradigm speedup ratio is claimed
- **Sandboxed Reactive Update** (`AMLV1` / Legacy JS `JBC`):
  - **AlienBrowser (`-O2`):** **57 ns** / **70 ns**
  - **C11 (`-O3`):** 42 ns (native)
  - **Rust (`-O3`):** 33 ns (native)
  - **Bun (JSC):** 480 ns
  - **Node.js (V8):** 297 ns
  - **Speedup:** **AMLV1 5.21x** V8 & **8.42x** JSC; **Legacy JS JBC 4.24x** V8 & **6.86x** JSC

## 2. AML (`.amlb` v2 / `AMLP1`) vs Legacy HTML5+CSS4+JS Pipeline

- **Wire Size (Raw / Gzip):**
  - **`.amlb` v2 / `AMLP1`:** **5,748 B** (`1,246 B` gz; v1 `35,272 B`)
  - **`.aml` (Text):** 18,478 B (`910 B` gz)
  - **Legacy HTML5+CSS4:** 20,041 B (`905 B` gz)
  - **Advantage:** **3.49x** smaller raw wire (`30 B` `AMLP1` live patch)
- **Parse + Security Audit:**
  - **`.amlb` v2 / `AMLP1`:** **35 us**
  - **`.aml` (Text):** 414 us
  - **Legacy HTML5+CSS4:** 449 us
  - **Advantage:** **12.8x** faster than Legacy HTML5+CSS4
- **2D Grid Layout:**
  - **`.amlb` v2 / `AMLP1`:** **27 us**
  - **`.aml` (Text):** 27 us
  - **Legacy HTML5+CSS4:** 19 us
  - **Advantage:** Sub-30 us full 200-card 2D CSS Grid layout
- **720p Full-Fidelity Paint:**
  - **`.amlb` v2 / `AMLP1`:** **98 us** (`10,204 FPS`; fresh+tiles `223 us`)
  - **`.aml` (Text):** 98 us
  - **Legacy HTML5+CSS4:** 81 us
  - **Advantage:** Native `u8-vec-copy-str-2d` + `u8-vec-blit-2d` 10-row run-cache + zero-overdraw band compositor
- **Cold 720p First Frame (E2E):**
  - **`.amlb` v2 / `AMLP1`:** **191 us**
  - **Legacy HTML5+CSS4:** 577 us
  - **Advantage:** **3.02x** faster cold load than Legacy HTML5+CSS4
- **Live `AMLP1` Diff (`30 B` CRC-32):**
  - **`.amlb` v2 / `AMLP1`:** **1 us** layout / **10 us** E2E
  - **`.aml` (Text):** -
  - **Legacy HTML5+CSS4:** -
  - **Advantage:** **100,000** live incremental updates/sec
- **Reactive Handler (`AMLV1` / `JBC`):**
  - **`.amlb` v2 / `AMLP1`:** **57 ns** (`AMLV1`)
  - **`.aml` (Text):** -
  - **Legacy HTML5+CSS4:** **70 ns** (`JBC`, compile+run `2 us`) / `210 us` (`AST`)
  - **Advantage:** **AMLV1 5.21x** V8 & **8.42x** JSC; **JBC 3,000x** vs AST

## 3. Live Loopback QUIC HTTP/3, Wasm32 Profiles & Native Mobile AOT

- **Live Loopback HTTP/3 QUIC (`acr_h3` + `net-live-fetch-h3`, pinned 32-byte Ed25519 key):**
  - Fresh QUIC/TLS 1.3 handshake + `5,760 B` `.amlb` v2 fetch: **`3,083 us`** (`3.08 ms`); `30 B` `AMLP1` fetch: **`2,974 us`** (`2.97 ms`).
  - End-to-end **cold HTTP/3-to-720p-first-pixel**: **`3.27 ms`** (`3,083 us` H3 + `191 us` decode/layout/paint = `3,274 us`).
- **6 Zero-Import Stripped `wasm32-web` Profiles (`--target wasm32-web -O2 --wasm-strip`, `0` imports each, `gzip -9`):**
  - **Lean Split Live Web (`alien_browser_web.wasm`, cold boot):** **`1,735,459 B` (`1.66 MiB`)** raw | **`686,327 B` (`670.2 KiB`)** gz9 (**sub-700 KiB gz9**, **`-71.3%` cold gz / `-71.9%` raw smaller than Full**; live iOS 27.0 iPhone 18 Pro Simulator Mobile Safari localhost smoke run `?v=15.0` verified 7/7 cold assets only with `0` cold fetches of `alien_browser_js.wasm`, `alien_browser_media.wasm`, `browser_persist_alienfs.mjs`, or `browser_reader_ai.mjs`).
  - **Lazy On-Demand JS (`alien_browser_js.wasm`, Live Realm, Pike VM RegExp, mediated `fetch()`):** `1,638,944 B` (`1.56 MiB`) raw | `627,148 B` (`612.4 KiB`) gz9.
  - **Lazy On-Demand Media & Tools (`alien_browser_media.wasm`, PNG/JPEG/GIF/WebP/BMP/SVG + PDF + FLAC/WAV + Zstd + ADML WAL + live AlienOS 60-obj status + BM25 Omnibox + stateless Safe Reader Mode + AML Studio + AlienAudio PCM + ADMC v2 3-table sync):** `4,011,349 B` (`3.83 MiB`) raw | `1,549,100 B` (`1,512.8 KiB`) gz9.
  - **Unified Full Interactive Real Browser (`alien_browser.wasm`, 50 exports):** `6,178,180 B` (`5.89 MiB`) raw | `2,390,560 B` (`2.28 MiB`) gz9 + `51 KiB` gz SIL OFL 1.1 subsetted TTFs (`sans`, `bold`, `mono`); `8.5 ms` cold 3-TTF boot; **0.00 MB** drift across 15-reload + 20-scroll soak (`54.00 MB` peak).
  - **Slim AML+Paint (`alien_browser_slim.wasm`, 3 exports):** `963,167 B` (`0.92 MiB`) raw | `375,752 B` (`366.9 KiB`) gz9.
  - **Ultra-Slim Binary AML & Security Core (`alien_browser_core.wasm`, 4 exports):** **`451,073 B` (`440.5 KiB`)** raw | **`184,403 B` (`180.1 KiB`)** gz9 (**`13.0x` gz / `13.7x` raw smaller than Full**).
- **Lean Native Mobile (Wave 21C, `examples/alien_browser/mobile/`, AlienTouch `--release --aot-only --a11y-strict`, `lint-a11y = 0`, 0 VM/reload/tape symbols):**
  - `app.ambc`: `11,675 B` raw | `5,753 B` gz9.
  - `app.c` (`--aot-only`): `178,286 B` raw | `17,689 B` gz9 (`46,464 B` / `18,417 B` gz9 compiled with Apple Clang `-O2`, Xcode 27.1 iPhoneOS/iPhoneSimulator SDK).
  - Direct Native iOS `arm64` Mach-O (`ios-arm64.o`): **`35,922 B`** raw | **`14,290 B`** gz9 (**`-22.7%` raw / `-22.4%` gz9 smaller than Apple Clang `-O2`**).
  - Direct Native Android `AArch64` ELF64 (`android-arm64.o`): `41,704 B` raw | `14,619 B` gz9.
  - Direct Wasm32 AOT (`app.aot.wasm`): `20,418 B` raw | `7,637 B` gz9.

## 4. Verification & Reproducing

- **Formal proofs:** **611 public / 632 total Lean 4.36.0 `0 sorry` theorems** (`65` extracted from `lib/browser/verify_sec.aln` + `546` public / `567` total audited in `lib/browser/verify_sec_theorems.lean`).
- **Testing:** **1,042/1,042** adversarial security assertions (verified under both `-O2` and `-O1 --check-contracts`), **92** offline corpus pages (authored fixtures alongside real-world captures), **10,000,000** (10.0M) hostile + differential fuzz trials (including 2,000,000 V15 trials covering Pike VM RegExp, mediated `fetch()`, CSS V15 gradients/shadows/occlusion, AlienAudio PCM & verified contracts `#58..#65`), **20/20** unified verification gates (`./build/alien-run --lib-dir lib tests/browser/run_browser_tests.aln`).

```sh
build/alien --lib-dir lib -O2 --file bench/browser/run_browser_bench.aln --bin /tmp/ab_bench
taskset -c 0 /tmp/ab_bench --call main
./build/alien-run --lib-dir lib bench/browser/gen_browser_svgs.aln --check
```
