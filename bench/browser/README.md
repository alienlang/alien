# AlienBrowser Benchmarks (AML vs Legacy Web & 5-Engine Scorecard)

The [Linux snapshot](https://github.com/alienlang/alien/commit/b8f52659a8d6ab847bb88a296807ecfcb14e1fab) compares AlienBrowser (`-O2`), C11 (GCC 11.5.0 `-O3 -march=native`), Rust (1.100.1 `-C opt-level=3 -C target-cpu=native`), Bun 1.3.11 (JSC), and Node.js 24.19.0 (V8) on a 192-vCPU AMD EPYC Genoa. The paint workload uses 200 cards and a `1280x720` RGBA buffer. See [results.json](results.json) for the measurements.

<p align="center">
  <picture><source media="(prefers-color-scheme: dark)" srcset="../../docs/assets/browser/browser-1-dark.svg"><source media="(prefers-color-scheme: light)" srcset="../../docs/assets/browser/browser-1-light.svg"><img src="../../docs/assets/browser/browser-1-light.svg" alt="AlienBrowser: 720p Full-Fidelity Paint" width="390"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="../../docs/assets/browser/browser-2-dark.svg"><source media="(prefers-color-scheme: light)" srcset="../../docs/assets/browser/browser-2-light.svg"><img src="../../docs/assets/browser/browser-2-light.svg" alt="AlienBrowser: AML vs Legacy Pipeline" width="390"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="../../docs/assets/browser/browser-3-dark.svg"><source media="(prefers-color-scheme: light)" srcset="../../docs/assets/browser/browser-3-light.svg"><img src="../../docs/assets/browser/browser-3-light.svg" alt="AlienBrowser: Tab Isolation Recycle" width="390"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="../../docs/assets/browser/browser-4-dark.svg"><source media="(prefers-color-scheme: light)" srcset="../../docs/assets/browser/browser-4-light.svg"><img src="../../docs/assets/browser/browser-4-light.svg" alt="AlienBrowser: Sandboxed Reactivity" width="390"></picture>
</p>

## 1. 5-Engine Scorecard (12-Round Pinned Medians)

- **Full-Fidelity 720p Paint** (200 cards, rounded corners + glyphs):
  - **AlienBrowser (`-O2`):** **108 us** (`9,259 FPS`; fresh+tiles `245 us`)
  - **C11 (`-O3`):** 232 us
  - **Rust (`-O3`):** 242 us
  - **Bun (JSC):** 1,341 us
  - **Node.js (V8):** 1,720 us
  - **Speedup:** **2.15x** C11, **2.24x** Rust, **12.42x** Bun, **15.93x** Node
- **Dirty-Tile Repaint** (1/15 tile, full fidelity):
  - **AlienBrowser (`-O2`):** **7 us** (`142,857 FPS`)
  - **C11 (`-O3`):** 29 us
  - **Rust (`-O3`):** 32 us
  - **Bun (JSC):** 106 us
  - **Node.js (V8):** 207 us
  - **Speedup:** **4.14x** C11, **4.57x** Rust, **15.14x** Bun, **29.57x** Node
- **Dirty-Tile Repaint** (vs flat fill-only baselines):
  - **AlienBrowser (`-O2`):** **7 us** (full fidelity)
  - **C11 (`-O3`):** 11 us (flat)
  - **Rust (`-O3`):** 10 us (flat)
  - **Bun (JSC):** 27 us (flat)
  - **Node.js (V8):** 68 us (flat)
  - **Speedup vs flat fill:** **1.57x** C11, **1.43x** Rust, **3.86x** Bun, **9.71x** Node
- **AlienOS `os.ref` Reference-Model Tab Recycle** (20-domain `DRAIN_SLOT` vs OS proc/VM ctx):
  - **AlienBrowser (`-O2`) idle-slot `os.ref` recycle (0 queued frames):** **9 us**
  - **AlienBrowser (`-O2`) loaded-queue drained recycle (2 queued outbound IPC frames on `ch-tab-0-svc` and `ch-tab-0-comp`):** **15 us**
  - **Reference OS process / VM context baselines:** Bun (JSC) `126 us` (`vm`), C11 (`-O3`) `130 us` (`fork`), Node.js (V8) `524 us` (`vm`), Rust (`-O3`) `499 us` (`Command`)
  - **Scope note:** C11/Rust/Bun/Node baselines measure OS process or VM teardown rather than in-process reference-kernel slots, so no cross-paradigm speedup ratio is claimed
- **Sandboxed Reactive Update** (`AMLV1` / Legacy JS `JBC`):
  - **AlienBrowser (`-O2`):** **54 ns** / **86 ns**
  - **C11 (`-O3`):** 42 ns (native)
  - **Rust (`-O3`):** 31 ns (native)
  - **Bun (JSC):** 488 ns
  - **Node.js (V8):** 289 ns
  - **Speedup vs VMs:** AMLV1 **5.35x** V8 and **9.04x** JSC; JBC **3.36x** V8 and **5.67x** JSC. The native C and Rust loops are not sandboxed.

## 2. AML (`.amlb` v3 / `AMLP1`) vs Legacy HTML5+CSS4+JS Pipeline

This section uses a later matched run than the scorecard above. The `.amlb`, `.aml` and HTML inputs describe the same page: 200 cards in 5 columns, rounded 1px borders, wrapped paragraphs and an initial click count. Before timing, the runner requires equal display lists (1,203 full and 168 visible commands) and equal `1280x720` RGBA bytes.

- **Same work on every path:** parse or decode, production security audit, layout, visible display list, compositor validation and paint. All run the same full audit walk after decoding, as the production loaders do. The HTML path also resolves CSS. AML also initializes and evaluates its click binding, while the HTML count is static text.
- **Fixture adapter:** legacy lowering keeps the CSS column count but does not mark the node as a grid. The timed HTML path maps that one node to a grid, drops the empty `root` and `html` wrappers and uses `body` as the page.
- **Pairing:** each stage alternates `.amlb`, HTML, HTML, `.amlb` for 10 warmup and 10 measured blocks. Text `.aml` parsing alternates with HTML the same way. Results are medians of 60 pinned runs on a shared host, with every run kept. The fresh-buffer, live-patch and reactive rows are not paired.
- **Cold frame:** a fresh document from memory in a warmed process, not process startup or a network fetch. It is timed separately, not summed from stage medians.
- **Not a full session load:** both paths build only the visible display list. A `BrowserSession` load also parses the URL, builds and validates the full display list, hashes tiles and updates history. Neither path includes that work, so these timings are not session-load latency.

The runner rounds Alien timings half up; C11 and Rust truncate, while Bun and Node round to the nearest integer. Fresh-buffer paint (`248 us`) includes allocation, tile hashing, and amortized GC. It runs last, after four untimed warmups, to keep its allocations out of the other timing windows. The parity checks run first, so their RGBA buffers enlarge the GC nursery for every stage.

- **Wire Size (Raw / Gzip):**
  - **`.amlb` v3 / `AMLP1`:** **5,472 B** (**`796 B`** gz; v1 `35,272 B` / `2,877 B` gz)
  - **`.aml` (Text):** 18,478 B (`910 B` gz)
  - **Legacy HTML5+CSS4:** 20,097 B (`929 B` gz)
  - Binary AML is **3.67x smaller** than HTML and CSS before compression and **14.3% smaller** after gzip.
  - v3 stores strings in first-use order and writes each new text as "next string", so repeated structure compresses away. It replaces v2 (`5,748 B`, `1,246 B` gz). The decoder still reads v1 and v2.
  - This page repeats one card 200 times, which suits v3: 36% smaller than v2 after gzip. On 400 generated pages that mix elements, v3 was 9% smaller in total and 6% at the median, and 32 pages grew, by up to 6%. Of 235 pages built around one feature, 97 grew, by up to 13%. Without gzip the two sizes are about equal there.
- **Parse + Security Audit:**
  - **`.amlb` v3 / `AMLP1`:** **20 us**
  - **`.aml` (Text):** 75 us
  - **Legacy HTML5+CSS4:** **34 us** (parse, CSS lowering, grid adapter and audit)
  - `.amlb` v3 is **1.70x faster** than the HTML path and won all 60 paired runs. `.aml` text is about 2.2x slower than HTML and lost all 60 (**Active WIP (optimization in progress)**).
  - v3 decodes more slowly than v2, because it hashes every string to check that all are distinct. Without the audit:
    - This page went from `6.9` to `9.0 us`. The generated mixed pages took 1.26x as long at the median and 1.41x at worst, and the single-feature pages up to 1.83x (2.2x in an earlier run on a busier host).
    - Pages of short texts take 1.4x to 1.8x as long, and long texts 2x to 3.4x: 100 paragraphs of 520 bytes went from `9.6` to `23.0 us`, and 400 texts of 4,006 bytes from `205.7` to `568.3 us`. v3 is faster when many texts share a long prefix (`73.5` to `27.2 us` for 106 bytes).
    - Strings whose hashes collide are compared by sorting instead. Ordinary text rarely does this: a reviewer saw it in 19 of 64,960 modelled tables, such as the 2,000 file names `0001.html` to `2000.html`, which took 8.5x as long (0.35 ms). Crafted text can: 512 strings of 14 bytes went from `10` to `62 us` (5x to 10x across runs), 512 of 8 KB (a 4 MB file) from `1.9` to `6.5 ms`, and 30,000 of 126 bytes from `5.8` to `18.6 ms`. The cost grows with size times the logarithm of the count.
  - Existing v2 files still decode, but this page as v2 takes `16.9 us` instead of `6.7 us`.
- **2D Grid Layout:**
  - **`.amlb` v3 / `AMLP1`:** 17 us
  - **Legacy HTML5+CSS4:** 16 us
  - Both paths run the same layout engine over the same grid.
- **720p Full-Fidelity Paint:**
  - **`.amlb` v3 / `AMLP1`:** 87 us (fresh+tiles `248 us`)
  - **Legacy HTML5+CSS4:** 90 us
  - **Result:** parity. Both paths paint the same commands and pixels.
- **Cold 720p First Frame (E2E):**
  - **`.amlb` v3 / `AMLP1`:** **139 us**
  - **Legacy HTML5+CSS4:** 155 us
  - **Result:** `.amlb` reaches the first frame **1.12x** faster and won 59 of 60 paired runs. Most of the gain comes from parsing. The v2 decoder reached it in `137 us` under the same runner, so v3 trades about 1% of cold-frame time for smaller gzipped pages.
- **Live `AMLP1` diff (`30 B` CRC-32):** The **7 us** estimate adds two separate timings. It is not a measured end-to-end latency or throughput.
  - Apply a heading patch and update layout: **1 us**.
  - Repaint one dirty tile after a click: **6 us**.
- **Reactive Handler (`AMLV1` / `JBC`):**
  - **`.amlb` v3 / `AMLP1`:** **58 ns** (`AMLV1`)
  - **`.aml` (Text):** -
  - **Legacy HTML5+CSS4:** **86 ns** (`JBC`, compile+run `3 us`) / `45 us` (`AST`)
  - **Result:** JBC is **523x** faster than the AST interpreter on this loop.

## 3. Live Loopback QUIC HTTP/3, Wasm32 Profiles & Native Mobile AOT

The HTTP/3, Apple, Android, and native mobile AOT results below are historical snapshots, not reruns of the Linux build.

- **Live Loopback HTTP/3 QUIC (`acr_h3` + `net-live-fetch-h3`, pinned 32-byte Ed25519 key):**
  - Fresh QUIC/TLS 1.3 handshake + `5,760 B` `.amlb` v2 fetch: **`3,083 us`** (`3.08 ms`); `30 B` `AMLP1` fetch: **`2,974 us`** (`2.97 ms`).
  - End-to-end **cold HTTP/3-to-720p-first-pixel**: **`3.27 ms`** (`3,083 us` H3 + `191 us` decode/layout/paint = `3,274 us`).
- **Side-by-Side Native ARM64 vs Apple WebKit (`WKWebView`) TTFR on Apple Silicon (`macOS 27.0 / Apple M4 Pro`, 12 balanced ABBA paired trials per held-out page, localhost HTTP, `Cache-Control: no-store`, pixel-verified first-render readiness):**
  - `page1_cards` (200-card CSS Grid): Cold **`68.29 ms`** vs `223.41 ms` (**`3.27x` faster**, `12/12`); Warm **`4.20 ms`** vs `8.96 ms` (**`2.13x` faster**, `12/12`).
  - `page2_article` (60-section article): Cold **`65.84 ms`** vs `215.70 ms` (**`3.28x` faster**, `12/12`); Warm **`4.17 ms`** vs `7.95 ms` (**`1.91x` faster**, `12/12`).
  - `page3_dashboard` (120-KPI dashboard): Cold **`65.65 ms`** vs `219.22 ms` (**`3.34x` faster**, `12/12`); Warm **`3.99 ms`** vs `7.79 ms` (**`1.95x` faster**, `12/12`).
  - Combined across the 3 V16 held-out pages: **`72/72` paired wins** (plus **`48/48`** cold full-process wins and **`42/48`** warm wins across the 4 retained M4 Pro pages `page1..page4`, including CSS `calc/clamp` + 2D Grid `page4_v17_grid_calc` at `61.13 ms` vs `1,042.95 ms` cold / `5.63 ms` vs `7.25 ms` warm, beating WebKit 12/12 on both cold and warm while noting the `<= 55 ms` / `<= 3.0 ms` stretch thresholds were not met on this virtualized macOS 27.0 host); hosted `?v=17.0` WebAssembly shell cold FCP inside `WKWebView` measured **`689.0 ms`** (historical V16 non-paired baseline was `1,095.47 ms`, V15 `1,260.56 ms`).
- **8 Zero-Import Stripped Universal `wasm32-web` Profiles (`--target wasm32-web -O1 --wasm-strip --wasm-compact --wasm-no-eh --wasm-no-tail-call`, `0` imports each, `gzip -9 -n`):**
  - **Lean Web (`alien_browser_web.wasm`):** `706,569 B` (`690.0 KiB`) raw, `315,680 B` (`308.3 KiB`) gz9. Node zlib level 9: `315,571 B`. The unstripped name section contains no banned polymorphic runtime functions or banned cold modules (0/52), and at most 21 leaf `verify_sec` contracts. Non-custom sections match the stripped build byte for byte.
  - **Cold shell logic (`alien_browser_shell.wasm`, loaded beside Lean Web):** `243,194 B` (`237.5 KiB`) raw, `96,978 B` (`94.7 KiB`) gz9 (`403.0 KiB` combined cold Wasm32).
  - **Image decoder (`alien_browser_imgdec.wasm`):** `696,056 B` (`679.7 KiB`) raw, `281,125 B` (`274.5 KiB`) gz9. The sandbox is capped at 64 MiB (`--wasm-max-pages 1024`).
  - **Lazy On-Demand JS (`alien_browser_js.wasm`, Live Realm, Async Promise/rAF, Pike VM RegExp, mediated `fetch()`, host-only `CAP_CANVAS` 2D):** `705,715 B` (`689.2 KiB`) raw, `281,282 B` (`274.7 KiB`) gz9.
  - **Lazy On-Demand Media & Tools (`alien_browser_media.wasm`, PNG/JPEG/GIF/WebP/BMP/SVG + PDF + FLAC/WAV + Zstd + ADML WAL + live AlienOS 60-obj status + BM25 Omnibox + stateless Safe Reader Mode + AML Studio + AlienAudio PCM + ADMC v2 3-table sync):** `1,390,808 B` (`1,358.2 KiB`) raw, `529,940 B` (`517.5 KiB`) gz9.
  - **Unified Full Interactive Real Browser (`alien_browser.wasm`, 66 Wasm fn exports (+ memory): 50 `browser_*` C-ABI + 16 runtime functions, plus memory):** `2,764,525 B` (`2,699.7 KiB`) raw, `1,095,409 B` (`1,069.7 KiB`) gz9. The three SIL OFL fonts total `51,938 B` gz9. Cold boot took `34.6 ms` in Node (fresh process pinned to one CPU, synchronous module compilation, instantiation and loading all three fonts from memory, excluding file reads and process startup). The 15-reload, 20-scroll soak peaked at `45.00 MiB` of linear memory with `0.00 MiB` drift from reload three.
  - **Slim AML+Paint (`alien_browser_slim.wasm`):** `330,659 B` (`322.9 KiB`) raw, `137,571 B` (`134.3 KiB`) gz9.
  - **Ultra-Slim Binary AML & Security Core (`alien_browser_core.wasm`):** `164,847 B` (`161.0 KiB`) raw, `70,151 B` (`68.5 KiB`) gz9.
  - **Earlier device checks:** The iOS 26.5 iPhone 17 Pro Simulator verified `?v=18.1` cold boot with no ImgDec, JS, Media, AI or Full fetches, plus lazy JS execution on the HTML demo. AlienBrowser on the M4 Pro won 72/72 cold and 72/72 warm trials against `WKWebView` across six pages. The physical Galaxy S23 rendered those pages in `0.369-0.930 ms` (per-page medians). See the device-specific protocols and build sizes in [results.json](results.json).
- **Lean Native Mobile (`examples/alien_browser/mobile/`, AlienTouch `--release --aot-only --a11y-strict`, `lint-a11y = 0`, 0 VM/reload/tape symbols, shared `web_v17` AOT runtime in [`smoke_v17.aln`](../../examples/alien_browser/mobile/smoke_v17.aln)):**
  - `app.ambc`: `11,659 B` raw | `5,740 B` gz9.
  - `app.c` (`--aot-only`): `179,571 B` raw | `17,750 B` gz9 (`46,464 B` / `18,417 B` gz9 compiled with Apple Clang `-O2`).
  - Direct Native iOS `arm64` Mach-O (`ios-arm64.o`): **`37,454 B`** raw | **`14,390 B`** gz9 (**`-19.4%` raw / `-21.9%` gz9 smaller than Apple Clang `-O2`**).
  - Direct Native Android `AArch64` ELF64 (`android-arm64.o`): `43,320 B` raw | `14,913 B` gz9.
  - Direct Wasm32 AOT (`app.aot.wasm`): `14,386 B` raw | `6,306 B` gz9.

## 4. Verification & Reproducing

- **Formal proofs:** **850 public / 871 total Lean 4.36.0 `0 sorry` theorems** (`81` extracted from `lib/browser/verify_sec.aln` + `9` extracted from `lib/browser/verify_sec_v18.aln` + `760` public / `781` total audited in `bench/verify/browser/verify_sec_theorems.lean`).
- **Testing:** **1,729/1,729** adversarial security assertions (`1,375` core + `354` V18, verified under both `-O2` and `-O1 --check-contracts`; historical physical Android 17 `arm64-v8a` snapshot verified at `328/328` V18 assertions), **180** offline corpus pages (authored fixtures alongside real-world complex layouts), **285/285** Gate 25 spec conformance & layout-ratchet checks (`69` official WPT CSS reftests across `14` CSS suites, `24` `html5lib-tests` vectors, Acid2 parse/layout/paint smoke check, and `191` layout-tree box-dump snapshots & invariants), **25,000,000** (25.0M) hostile + differential fuzz trials (covering CSS V18 LUT-DDA gradients/1-pass hollow multi-shadows/circular `border-radius`/clip-stack/animations, live Unicode 15.1 BiDi/RTL, ES6 & fuel-bounded Event Loop JS-DOM, origin-isolated Storage, direct `acr_tls` `wss://`/SSE wire & chunked parsers, exact-host WebAuthn `create()`/`get()` & Ed25519 COSE `UV=1` fixture, AlienOS Desktop V2 adapter, 256x256 tile cache & integral-row scroll shift, atomic `PresentedFrame`, and verified contracts `#1..#90`), **25/25** unified verification gates including Gate 24 zero-drift extraction & `9/9` V18 caller pinning and Gate 25 WPT/html5lib/Acid2 conformance (`./build/alien-run --lib-dir lib tests/browser/run_browser_tests.aln`).

For the scorecard, run each engine once for warmup, then interleave 12 measured rounds on the same quiet CPU. Rotate the starting engine every two rounds and reverse the order in the second round of each pair. Take each metric's median and round half up to its reported precision. The runner prints the Alien arm only; use the baselines below for the other four arms. The Wasm builds follow [the browser build instructions](../../examples/alien_browser/README.md) and the profiles in [the browser test suite](../../tests/browser/run_browser_tests.aln), including `--gc-size 4194304` for Full and lazy JS.

```sh
build/alien --lib-dir lib -O2 --file bench/browser/run_browser_bench.aln --bin /tmp/ab_bench
gcc -std=c11 -D_POSIX_C_SOURCE=200809L -O3 -march=native bench/browser/baseline_browser.c -o /tmp/ab_c
rustc -C opt-level=3 -C target-cpu=native bench/browser/baseline_browser.rs -o /tmp/ab_rust
# Set CPU to a quiet logical CPU. First round:
taskset -c "$CPU" /tmp/ab_bench --call main
taskset -c "$CPU" /tmp/ab_c
taskset -c "$CPU" /tmp/ab_rust
taskset -c "$CPU" bun bench/browser/baseline_browser.mjs
taskset -c "$CPU" node bench/browser/baseline_browser.mjs
./build/alien-run --lib-dir lib bench/browser/gen_browser_svgs.aln --check
```

### WKWebView and Mobile Safari on a Mac

[`run_macos_v18.aln`](macos/run_macos_v18.aln) measures AlienBrowser V18 against WKWebView on Apple Silicon and checks the web app in the booted iOS Simulator. Both parts are optional, and each needs Xcode's command-line tools.

```sh
build/alien --target aarch64-apple-darwin -O2 --lib --lib-dir lib \
  --file bench/browser/macos/ab_v18_native_arm64.aln --out-obj ab_v18_bench_arm64.o
build/alien-run --lib-dir lib --lib-dir bench/browser/macos bench/browser/macos/run_macos_v18.aln \
  --alien-obj ab_v18_bench_arm64.o --web-dir "$WEB_DIR" --sim-png safari.png --out-json report.json
```

- **Shootout:** 12 rounds per page in the order AB, BA, AB and so on. Pairs that differ by at most 0.25 ms tie. Cold is the time from process start to exit, and warm that of a second frame.
- **Report:** medians, interquartile ranges, speedups, wins, ties and losses as JSON. `page_responses` should be four per round, because no page may come from a cache.
- **Safari check:** the home page and a deep link must be painted, every request must succeed, and the home page must not load the image decoder, script, media, reader or full engine modules. The asset version comes from `index.html` in `WEB_DIR`. A failed check still writes the report, and the exit status is 1.
- **Files:** outputs are replaced atomically. No directory in an output path or in `TMPDIR` may be a symbolic link; `TMPDIR` must resolve without symlinks (on macOS, `/tmp`, `/var`, and `/etc` are mapped under `/private/` automatically). The web app may not contain links either.
- **Tests:** `make test-browser-macos` runs both parts with stand-ins for the Mac programs, so it needs no Mac. It is also part of `make test-browser`.
