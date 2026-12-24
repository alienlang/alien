# Alien Interactive Hot-Reload Dev Studio (alien-dev) Agent Iteration A/B Benchmark

## Quick Jump

- [Executive Summary](#executive-summary)
- [What We Built in Pure Alien](#what-we-built-in-pure-alien)
- [Experiment A: Deterministic Edit-Verify Micro-Loop Benchmark](#experiment-a-deterministic-edit-verify-micro-loop-benchmark)
- [Experiment A (Phase 2 Refresh): Split Stock CLI + ACR Daemon, Batch RPC, MCP, and Visual/Structured Diffs](#experiment-a-phase-2-refresh-split-stock-cli--acr-daemon-batch-rpc-mcp-and-visualstructured-diffs)
- [Experiment B: End-to-End Multi-Model Real Agent A/B Benchmark](#experiment-b-end-to-end-multi-model-real-agent-ab-benchmark)
- [Experiment C: Large Multi-Section App Scaling & Real Agent A/B Benchmark (1,200+ LOC, 200+ Functions)](#experiment-c-large-multi-section-app-scaling--real-agent-ab-benchmark-1200-loc-200-functions)
- [Qualitative Behavioral Findings Across All 16 Runs](#qualitative-behavioral-findings-across-all-16-runs)
- [Honest Caveats, Overhead Modes, and Where Hot-Reload Helped Little or Hurt](#honest-caveats-overhead-modes-and-where-hot-reload-helped-little-or-hurt)
- [Recommendations and Next Steps](#recommendations-and-next-steps)

## Executive Summary

This report evaluates whether hot code reloading can provide an interactive development environment for AI coding agents building UIs and graphical applications such as games, and documents an A/B benchmark measuring how much faster Pure-Alien `alien-dev` makes agent iteration.

The short answer is **yes, with a clear Amdahl's Law split between micro-loop latency and end-to-end agent wall clock**:

- **Micro-loop speed (Experiment A, N = 20 cycles x 3 visual modes on the `--acr -O2` binary):**
  - Over persistent JSON-RPC (`alien-dev serve-stdio`), one complete edit-reload-verify-PNG cycle runs in **8.78 ms to 26.68 ms** median (**68 us to 634 us** internal hot-reload), delivering a **795.5x geometric mean speedup** (**368.0x to 1,464.5x**) over full cold `-O1` AOT compile + relaunch + replay (**9,819.62 ms to 12,861.65 ms**) and a **3.00x geometric mean speedup** (**1.26x to 4.92x**) over prebuilt cold relaunch + replay from frame 0 (**33.67 ms to 49.76 ms**).
  - Over per-verb CLI spawns against the resident `--acr -O2` Unix-socket daemon (`alien-dev reload` + `inspect` + `capture`), one full cycle runs in **91.06 ms to 314.65 ms** median (**62.1x geometric mean speedup** vs cold AOT compile; slower than prebuilt cold relaunch due to per-CLI ACR process startup, as detailed honestly below).
- **End-to-end real agent iteration (Experiment B, 2 frontier models x 4 real tasks x 2 arms = 8 matched pairs = 16 runs):**
  - **Hidden deterministic oracle pass rate:** **16/16 (100%) strict ALL-PASS** across both arms (**8/8** Control Arm A and **8/8** Treatment Arm B; **100/100** score on every run, zero quality tradeoff).
  - **End-to-end wall-clock time (including LLM reasoning):** Arm B (`alien-dev`) beat Arm A on **7 of 8 matched pairs** (**4/4** on Gemini 4 Neon, **3/4** on Claude Opus 5.5), reducing total wall clock across all 8 pairs from **2,592.0 s** to **2,085.0 s** (**1.24x total speedup**, **1.20x geometric mean**, **1.21x median**; **1.32x geomean / 1.39x total** on Gemini 4 Neon, peaking at **1.88x** on deep-scroll Touch UI; **1.09x geomean / 1.21x median** on Claude Opus 5.5, with one honest loss on Opus Task 3 at **0.73x**).
  - **Token and tool-call efficiency (the largest end-to-end agent win):** Arm B cut total input tokens from **17.10 M** to **10.00 M** (**1.71x fewer overall**, **1.68x geomean**; **3.18x fewer** on Gemini 4 Neon from **8.97 M** to **2.82 M**, peaking at **5.74x fewer** on Task 3 and **5.56x fewer** on Task 1), cut output tokens by **1.42x** (**229.7 k** down to **161.6 k**), and cut total tool calls by **1.26x** (**240** down to **191**).
- **Why micro-loop gains (795x) compress into 1.20x to 1.88x end-to-end wall-clock gains:** In real LLM coding loops, model thinking and generation account for roughly **85% to 95%** of total wall clock. Hot-reload speeds up end-to-end agent work most dramatically when stateful `reload` + automatic layout/contrast/a11y `inspect` + `snapshot`/`replay` + `export-test` eliminate extra reasoning turns, throwaway verification scripts, and custom physics simulators.

- **Phase 2 micro-loop and scaling gains (split stock CLI `build/alien-dev` + ACR daemon `build/alien-dev-daemon`, `batch`, `serve-mcp`, `--diff-only`, visual diffs, and `AMDP` live bridge):**
  - Splitting the CLI client (stock `-O2`) from the resident epoll daemon (`--acr -O2`) cut per-verb CLI cycle latency by **8.7x to 29.8x** vs Phase 1's single ACR binary: **10.56 ms** (Touch, down from **314.65 ms**), **11.30 ms** (Game, down from **197.03 ms**), and **14.25 ms** (Browser, down from **91.06 ms**).
  - Adding `alien-dev batch` cut CLI cycles further to **4.47 ms to 6.33 ms**, and native MCP (`alien-dev serve-mcp`) brought reload+inspect-diff cycles down to **2.30 ms to 3.20 ms** median across all three modes.
  - On a **1,310 LOC / 223-function** Touch app (Experiment C1), `serve-mcp` `batch([reload, inspect(diff_only=true)])` completed in **5.22 ms** median (**1,817.1x** faster than cold `-O0` AOT driver compile at **9,491.8 ms**, **7.51x** faster than prebuilt cold relaunch at **39.25 ms**), recompiling only **1 of 223 functions** in **3.23 ms** and shrinking structured inspect payload size by **174.52x** (**125,829 B** down to **721 B**).
  - On a **1,213 LOC / 206-function** multi-tab Touch super-app with 6 layout and state bugs (Experiment C2, 2 frontier models x 2 arms = 4 runs, **4/4** hidden oracle ALL-PASS), the iterative test-driven model (`gpt-6.3-astra`) finished **1.36x faster** (**24m 25s** vs **33m 16s**, **39% fewer tool steps**), while the analytical single-pass model (`claude-opus-5-6`) was wall-clock tied (**18m 12s** vs **17m 29s**, **0.96x**) because LLM reasoning dominated both arms.

## What We Built in Pure Alien

We unified Alien's existing Touch UI, AlienGame 2D, and AlienBrowser primitives into a single Pure-Alien interactive hot-reload dev harness (`build/alien-dev`, zero `src/` edits, zero `budgets.json` raises, unanimous 3-LLM adversarial audit `APPROVE (0C/0H/0M)` across Gemini 4 Neon, Claude Opus 5.5, and GPT-6.2 Sol):

- **Core pure libraries (`--caps none --strict-types`, zero `!dyn`, every module <= 1,845 LOC, 100% docblocks):** [`lib/devtools/dev_studio_lint.aln`](../../lib/devtools/dev_studio_lint.aln), [`lib/devtools/dev_studio_render.aln`](../../lib/devtools/dev_studio_render.aln), [`lib/devtools/dev_studio_touch_mig.aln`](../../lib/devtools/dev_studio_touch_mig.aln), [`lib/devtools/dev_studio_touch.aln`](../../lib/devtools/dev_studio_touch.aln), [`lib/devtools/dev_studio_game.aln`](../../lib/devtools/dev_studio_game.aln), [`lib/devtools/dev_studio_browser_hit.aln`](../../lib/devtools/dev_studio_browser_hit.aln), [`lib/devtools/dev_studio_browser.aln`](../../lib/devtools/dev_studio_browser.aln), and [`lib/devtools/dev_studio_session.aln`](../../lib/devtools/dev_studio_session.aln) (paired with `O(V + E)` sound upper-bound + exact context-sensitive schema depth validation in [`lib/touch/fe.aln`](../../lib/touch/fe.aln)).
- **Thin ACR CLI and resident daemon:** [`tools/alien_dev.aln`](../../tools/alien_dev.aln), compiled via `make alien-dev` (`build/alien --acr -O2 ... --out-elf build/alien-dev`) with nonblocking `SOCK_STREAM|SOCK_NONBLOCK|SOCK_CLOEXEC` epoll Unix sockets, `setsid` session and process-group isolation (surviving `SIGHUP` to the launcher process group while retaining direct in-process ACR `rt_proc_tab` `SIGKILL` + `wait4` reaping), private `0700` per-UID runtime directories, and persistent `serve-stdio` JSON-RPC mode.
- **Seven agent-friendly verbs (JSON default, `--human` summary):**
  - `start`: Headless virtual-clock session for `touch`, `game`, or `browser` modes at any viewport `WxH` (`[64..4096]`), with optional private `0600` `--mirror` live PNG/JSON output.
  - `reload`: Sub-millisecond live hot-patch preserving app/game state (`incremental-mir` single-def lowering for Touch UI, parameter/world hot-patch for Game, KV/AML/HTML form-preserving reload for Browser) and returning `DevStateDiff` (`PRESERVED`, `DEFAULTED`, `DROPPED`, `CHANGED`).
  - `input` + `step`: Deterministic pointer/keyboard/text/scroll/resize injection (`tap`, `drag`, `scroll`, `key`, `text`, `resize`) and exact virtual-clock stepping (`N` frames or `Nms`).
  - `inspect`: Structured JSON scene tree with widget/entity/DOM bounding boxes, engine-verified clickable hit targets, named telemetry slots, 120 Hz (`8,333 us`) frame-budget status, and automatic layout/accessibility lint warnings (`OVERLAP_SIBLING`, `CLIPPED_VIEWPORT`, `OFF_SCREEN`, `SMALL_TOUCH_TARGET`, `LOW_CONTRAST` via exact 256-entry WCAG 2.1 sRGB LUT, `TEXT_TRUNCATED`, `HIT_TARGET_OCCLUDED`, `HIT_TARGET_MISALIGNED`, `FRAME_BUDGET_OVER`).
  - `capture`: Headless RGBA8 PNG (`--png`) and multi-frame animated GIF (`--gif --frames N --step-ms M`) visual feedback for multimodal agents.
  - `snapshot` + `replay`: Named state snapshots (`save`/`restore`/`list`) and deterministic JSON input-tape replay for rapid A/B tuning of deep mid-scroll flows, animations, and platformer physics.
  - `export-test`: Freezes the recorded interactive tape plus exact geometry, lint, and bit-exact typed-state fingerprint assertions into a standalone `.aln` regression test (refusing export if password secrets were present in initial source, reload, or typed input).
- **Documentation and tests:**
  - Design document: [`docs/designs/compiler/alien-dev-studio-design.md`](../../docs/designs/compiler/alien-dev-studio-design.md)
  - CLI reference: [`docs/cli-and-tooling.md`](../../docs/cli-and-tooling.md)
  - Test suite: `make test-dev-studio` ([`tests/tooling/dev_studio_test.aln`](../../tests/tooling/dev_studio_test.aln)), wired into [`tools/xa_run_tests.aln`](../../tools/xa_run_tests.aln).

## Experiment A: Deterministic Edit-Verify Micro-Loop Benchmark

### Methodology

We measured **N = 20** consecutive edit-verify cycles across all three visual modes (`touch` at `390x844`, `game` at `640x360`, `browser` at `800x450`) on an unloaded 192-core Linux x86-64 host using `time.perf_counter()` wall-clock timing against the audited `--acr -O2` `build/alien-dev` binary. Every cycle applies a real source mutation on disk and produces BOTH full structured inspection JSON AND a rendered PNG written to disk:

- **Arm A1 (Control, Full Cold AOT Compile):** Cold `build/alien -O1` native compilation of the app runner + fresh process launch + cold app parse + full setup/tape replay from frame 0 + inspect + PNG write.
- **Arm A2 (Control, Prebuilt Cold Relaunch):** Best-case non-hot-reload control using an already-compiled native runner binary that relaunches cold on every edit, re-parses the edited app, replays all setup inputs from frame 0, inspects, and writes PNG.
- **Arm B1 (Treatment, Resident CLI Daemon):** One resident `alien-dev` daemon (`--acr -O2`) invoked via separate per-verb CLI commands (`reload`, optional `snapshot restore` + delta `step`, `inspect`, `capture --png`).
- **Arm B2 (Treatment, Persistent `serve-stdio` JSON-RPC):** One persistent `alien-dev serve-stdio` process exchanging newline-delimited JSON-RPC (zero per-verb process fork/runtime startup overhead), performing the exact same `reload` + optional `snapshot restore` + delta `step` + `inspect` + PNG decode/write.

### Mode 1: Touch UI (`390x844`, deep scroll `y = 1200` + modal open + 160 ms spring settle)

- **Arm A1 (Cold `-O1` AOT + replay):** median **9,819.62 ms** (AOT compile **9,786.0 ms**, min **9,814.37 ms**, p95 **9,854.02 ms**, 10-iteration total **98.20 s**).
- **Arm A2 (Prebuilt cold relaunch + replay):** median **33.67 ms** (parse **2.90 ms**, replay from 0 **0.30 ms**, inspect+PNG **16.79 ms**, min **28.37 ms**, p95 **68.02 ms**).
- **Arm B1 (`alien-dev` CLI daemon, 3 separate `--acr` CLI spawns):** median **314.65 ms** (reload **72.32 ms**, inspect+capture **179.66 ms**; **31.2x faster than Arm A1**, **0.11x vs Arm A2** due to ACR startup per CLI spawn).
- **Arm B2 (`alien-dev serve-stdio` persistent JSON-RPC):** median **26.68 ms** (RPC reload **1.05 ms**, internal incremental MIR reload **634 us**, restore/step **0.00 ms** because state is preserved in place, inspect+PNG **25.66 ms**; **368.0x faster than Arm A1**, **1.26x faster than Arm A2**).

### Mode 2: AlienGame 2D (`640x360`, 180-frame platformer tape vs `pre_jump` snapshot + 30-frame delta)

- **Arm A1 (Cold `-O1` AOT + 180-frame replay):** median **12,861.65 ms** (AOT compile **12,818.4 ms**, min **12,852.49 ms**, p95 **12,922.29 ms**, 10-iteration total **128.62 s**).
- **Arm A2 (Prebuilt cold relaunch + 180-frame replay):** median **43.23 ms** (parse **0.23 ms**, replay **3.40 ms**, inspect+PNG **12.76 ms**, min **34.09 ms**, p95 **103.89 ms**).
- **Arm B1 (`alien-dev` CLI daemon, 6 separate `--acr` CLI spawns):** median **197.03 ms** (reload **18.94 ms**, snapshot restore + jump + 30-frame step **68.28 ms**, inspect+capture **98.44 ms**; **65.3x faster than Arm A1**, **0.22x vs Arm A2**).
- **Arm B2 (`alien-dev serve-stdio` persistent JSON-RPC):** median **8.78 ms** (RPC reload **0.36 ms**, internal hot-patch **79 us**, snapshot restore + 30-frame delta **0.19 ms**, inspect+PNG **8.02 ms**; **1,464.5x faster than Arm A1**, **4.92x faster than Arm A2**).

### Mode 3: AlienBrowser Canvas (`800x450`, 400 ms keyframe animation vs `mid_anim` snapshot + 200 ms delta)

- **Arm A1 (Cold `-O1` AOT + 400 ms replay):** median **10,694.72 ms** (AOT compile **10,645.0 ms**, min **10,683.62 ms**, p95 **10,750.34 ms**, 10-iteration total **106.95 s**).
- **Arm A2 (Prebuilt cold relaunch + 400 ms replay):** median **49.76 ms** (parse **0.20 ms**, replay **0.01 ms**, inspect+PNG **24.91 ms**, min **38.62 ms**, p95 **105.34 ms**).
- **Arm B1 (`alien-dev` CLI daemon, 5 separate `--acr` CLI spawns):** median **91.06 ms** (reload **10.26 ms**, restore+step **30.91 ms**, inspect+capture **39.22 ms**; **117.4x faster than Arm A1**, **0.55x vs Arm A2**).
- **Arm B2 (`alien-dev serve-stdio` persistent JSON-RPC):** median **11.45 ms** (RPC reload **0.35 ms**, internal hot-patch **68 us**, restore+step **0.09 ms**, inspect+PNG **11.04 ms**; **933.9x faster than Arm A1**, **4.35x faster than Arm A2**).

### Experiment A Summary Across All 3 Modes (`N = 60` total measured cycles)

- **Persistent `serve-stdio` (Arm B2) vs Cold AOT Compile (Arm A1):** **795.5x geometric mean speedup** (**368.0x** Touch, **1,464.5x** Game, **933.9x** Browser).
- **Persistent `serve-stdio` (Arm B2) vs Prebuilt Cold Relaunch (Arm A2):** **3.00x geometric mean speedup** (**1.26x** Touch, **4.92x** Game, **4.35x** Browser).
- **Resident CLI Daemon (Arm B1, `--acr -O2`) vs Cold AOT Compile (Arm A1):** **62.1x geometric mean speedup** (**31.2x** Touch, **65.3x** Game, **117.4x** Browser).
- **Stock non-ACR CLI Daemon comparison (measured prior to enabling `--acr` nonblocking sockets on a second Linux x86-64 test host):** Arm B1 CLI cycles ran in **21.16 ms** (Touch), **30.83 ms** (Game), and **58.36 ms** (Browser) (**365.3x geomean** vs Arm A1; **0.86x geomean** vs Arm A2), while Arm B2 `serve-stdio` ran in **10.54 ms**, **7.72 ms**, and **12.02 ms** (**1,238.1x geomean** vs Arm A1; **2.92x geomean** vs Arm A2). This isolates the exact **~10 to 70 ms per short-lived CLI process** cost of `--acr` runtime initialization and confirms that persistent `serve-stdio` JSON-RPC is strictly faster under both builds.

## Experiment A (Phase 2 Refresh): Split Stock CLI + ACR Daemon, Batch RPC, MCP, and Visual/Structured Diffs

Phase 2 resolved Phase 1's per-CLI `--acr` startup bottleneck by splitting the tooling into a fast stock `-O2` CLI client (`build/alien-dev`, `~2.75 ms` warm Unix-socket RPC) and a resident `--acr -O2` nonblocking epoll daemon (`build/alien-dev-daemon`), while adding single-RPC `alien-dev batch`, native JSON-RPC 2.0 MCP (`alien-dev serve-mcp`), O(1) structured scene diffs (`inspect --diff-only`), side-by-side visual diff PNGs (`capture --diff-against`), 6-frame replay filmstrips (`replay --filmstrip`), and `AMDP` live device/browser preview (`amdp-export`, `amdp-push`, `preview`).

### Refreshed Micro-Loop Latencies (`N = 20` cycles x 3 modes, reload + inspect cycle)

- **Touch UI (`390x844`):**
  - Split CLI per-verb (`reload` + `inspect`): median **10.56 ms** (p95 **18.13 ms**, **29.8x faster** than Phase 1's **314.65 ms** ACR CLI cycle).
  - Split CLI `batch` (`[{"cmd":"reload"},{"cmd":"inspect","diff_only":true}]`): median **5.83 ms** (p95 **13.10 ms**).
  - Persistent MCP (`serve-mcp` `alien_dev_batch`): median **2.30 ms** (p95 **5.13 ms**).
  - Structured inspect payload size: **1,437 B** full JSON vs **642 B** `--diff-only` (**2.24x** smaller on a compact 2-widget app).
  - Visual diff capture (`capture --diff-against`): median **10.33 ms**; 6-frame `replay --filmstrip`: **28.32 ms**.
- **AlienGame 2D (`640x360`):**
  - Split CLI per-verb (`reload` + `inspect`): median **11.30 ms** (p95 **24.90 ms**, **17.4x faster** than Phase 1's **197.03 ms** ACR CLI cycle).
  - Split CLI `batch`: median **4.47 ms** (p95 **5.24 ms**).
  - Persistent MCP (`serve-mcp`): median **2.65 ms** (p95 **15.40 ms**).
  - Structured inspect payload size: **1,185 B** full JSON vs **498 B** `--diff-only` (**2.38x** smaller).
  - Visual diff capture (`capture --diff-against`): median **7.99 ms**; 6-frame `replay --filmstrip`: **36.47 ms**.
- **AlienBrowser Canvas (`800x450`):**
  - Split CLI per-verb (`reload` + `inspect`): median **14.25 ms** (p95 **50.20 ms**, **6.4x faster** than Phase 1's **91.06 ms** ACR CLI cycle).
  - Split CLI `batch`: median **6.33 ms** (p95 **17.35 ms**).
  - Persistent MCP (`serve-mcp`): median **3.20 ms** (p95 **16.07 ms**).
  - Structured inspect payload size: **1,092 B** full JSON vs **648 B** `--diff-only` (**1.69x** smaller).
  - Visual diff capture (`capture --diff-against`): median **15.64 ms**; 6-frame `replay --filmstrip`: **40.28 ms**.

## Experiment B: End-to-End Multi-Model Real Agent A/B Benchmark

### Experimental Design

We ran **8 matched pairs (16 independent real agent runs)** spanning **2 frontier models** (`gemini-4-neon` and `claude-opus-5-5`) and **4 realistic UI, game, and graphical-app debugging tasks**, each graded strictly by a hidden deterministic Pure-Alien oracle that neither arm could see or access (`touched_oracles = 0` verified across all 16 runs):

- **Task 1 (Touch UI Feed + Deep-Scroll Modal, `390x844`):** Fix header overflow, low-contrast badge, 20 truncated card titles, `< 44pt` touch targets, modal positioning/contrast, and two state bugs (opening modal at `scroll y = 1200` wiped `liked = 0`; close handler ID `99` instead of `4`), plus deliver a standalone `regression_test.aln`.
- **Task 2 (AlienGame 2D Platformer Feel + 120 Hz Budget + HUD, `640x360`):** Tune `gravity`, `jump-vel`, `move-speed`, `coyote-frames`, and `jump-buffer-frames` so a fixed read-only 180-frame `gameplay_tape.json` clears the level with `0` deaths and `>= 2` coins without changing geometry, fix `particle-burst` causing a `13,600 us > 8,333 us` 120 Hz spike, fix overlapping/truncated/low-contrast/undersized HUD boxes, plus deliver `regression_test.aln`.
- **Task 3 (Responsive Multi-Viewport Metrics Dashboard, `390x844` and `1280x720`):** Wire 4 stubbed interactive handlers (tabs, sort, filter), make rows dynamically reflect tab/sort/filter state, fix mobile overflow/truncation/contrast/targets with zero lint warnings on BOTH mobile and desktop while preserving state across resize, plus deliver `regression_test.aln`.
- **Task 4 (AlienBrowser Animated Z-Layered Canvas Showcase, `800x450`):** Fix out-of-viewport `hero_bar` animation, colliding `hero_orb` trajectory, occluding `controls_bg` z-order (`z = 15` over `z = 3`), stale `btn_theme` hit-rect override, `591,240 us` shadow blur exceeding 120 Hz budget, and `btn_details`/`details_panel` contrast/size/truncation across `t = 0, 200 ms, 400 ms`, plus deliver `regression_test.aln`.
- **Arm A (Control):** Standard tools (`read`, `edit`, `write`, `bash`, `build/alien-run`, `run_cold.aln`), NO `alien-dev` CLI binary (`0` `alien-dev` invocations verified across all 8 Arm A runs).
- **Arm B (Treatment):** Identical tools PLUS `build/alien-dev` and a concise 10-line CLI usage cheatsheet.

### Aggregate Results Across All 8 Matched Pairs (16 Runs)

- **Hidden Oracle Strict ALL-PASS Rate:** Arm A **8/8 (100%, 100/100 mean score)** vs Arm B **8/8 (100%, 100/100 mean score)**.
- **Pairwise Wall-Clock Outcomes:** Arm B beat Arm A on **7 of 8 matched pairs** (**4/4** Gemini 4 Neon, **3/4** Claude Opus 5.5).
- **Total Wall-Clock Time (All 8 Pairs):** Arm A **2,592.0 s** (median **275.5 s**) vs Arm B **2,085.0 s** (median **255.5 s**), yielding **1.24x total speedup** (**1.20x geomean**, **1.21x median**, saving **507.0 s / 19.6%**).
- **Gemini 4 Neon Subtotal (4 Pairs):** Arm A **1,523.0 s** (median **344.0 s**) vs Arm B **1,096.0 s** (median **273.5 s**), yielding **1.39x total speedup** (**1.32x geomean**, **1.23x median**).
- **Claude Opus 5.5 Subtotal (4 Pairs):** Arm A **1,069.0 s** (median **268.0 s**) vs Arm B **989.0 s** (median **246.5 s**), yielding **1.08x total speedup** (**1.09x geomean**, **1.21x median**).
- **Total Input Tokens (All 8 Pairs):** Arm A **17.10 M** vs Arm B **10.00 M**, yielding **1.71x reduction** (**1.68x geomean**, **1.39x median**; **3.18x reduction** on Gemini 4 Neon from **8.97 M** to **2.82 M**; **1.13x reduction** on Claude Opus 5.5 from **8.13 M** to **7.18 M**).
- **Total Output Tokens (All 8 Pairs):** Arm A **229.7 k** vs Arm B **161.6 k**, yielding **1.42x reduction** (**1.63x** on Gemini 4 Neon, **1.22x** on Claude Opus 5.5).
- **Total Tool Calls (All 8 Pairs):** Arm A **240** vs Arm B **191**, yielding **1.26x reduction** (**1.22x geomean**; **1.44x** on Gemini 4 Neon from **118** to **82**; **1.12x** on Claude Opus 5.5 from **122** to **109**).

### Exact Matched Per-Pair Breakdown (Zero Omissions)

- **Pair 1: Gemini 4 Neon, Task 1 (Touch Deep-Scroll Feed + Modal):**
  - Arm A: **582.0 s**, **34** turns, **47** tool calls, **4.19 M** input tokens, **50.0 k** output tokens, oracle **100% ALL-PASS**.
  - Arm B: **310.0 s**, **17** turns, **18** tool calls, **0.75 M** input tokens, **20.2 k** output tokens, oracle **100% ALL-PASS**.
  - Delta: **1.88x faster wall clock**, **5.56x fewer input tokens**, **2.61x fewer tool calls**.
- **Pair 2: Gemini 4 Neon, Task 2 (AlienGame 2D Platformer):**
  - Arm A: **260.0 s**, **16** turns, **19** tool calls, **0.95 M** input tokens, **21.9 k** output tokens, oracle **100% ALL-PASS**.
  - Arm B: **237.0 s**, **18** turns, **23** tool calls, **0.90 M** input tokens, **17.6 k** output tokens, oracle **100% ALL-PASS**.
  - Delta: **1.10x faster wall clock**, **1.05x fewer input tokens**, **0.83x tool calls** (Arm B also captured and visually inspected `verify.png`).
- **Pair 3: Gemini 4 Neon, Task 3 (Responsive Mobile + Desktop Dashboard):**
  - Arm A: **428.0 s**, **29** turns, **33** tool calls, **2.99 M** input tokens, **34.6 k** output tokens, oracle **100% ALL-PASS**.
  - Arm B: **316.0 s**, **16** turns, **22** tool calls, **0.52 M** input tokens, **25.9 k** output tokens, oracle **100% ALL-PASS**.
  - Delta: **1.35x faster wall clock**, **5.74x fewer input tokens**, **1.50x fewer tool calls**.
- **Pair 4: Gemini 4 Neon, Task 4 (AlienBrowser Animated Canvas):**
  - Arm A: **253.0 s**, **17** turns, **19** tool calls, **0.84 M** input tokens, **25.7 k** output tokens, oracle **100% ALL-PASS**.
  - Arm B: **233.0 s**, **17** turns, **19** tool calls, **0.64 M** input tokens, **17.6 k** output tokens, oracle **100% ALL-PASS**.
  - Delta: **1.09x faster wall clock**, **1.32x fewer input tokens**, **1.00x tool calls**.
- **Pair 5: Claude Opus 5.5, Task 1 (Touch Deep-Scroll Feed + Modal):**
  - Arm A: **308.0 s**, **32** turns, **41** tool calls, **2.81 M** input tokens, **28.6 k** output tokens, oracle **100% ALL-PASS**.
  - Arm B: **274.0 s**, **32** turns, **32** tool calls, **1.92 M** input tokens, **21.3 k** output tokens, oracle **100% ALL-PASS**.
  - Delta: **1.12x faster wall clock**, **1.47x fewer input tokens**, **1.28x fewer tool calls**.
- **Pair 6: Claude Opus 5.5, Task 2 (AlienGame 2D Platformer):**
  - Arm A: **291.0 s**, **35** turns, **36** tool calls, **2.39 M** input tokens, **26.0 k** output tokens, oracle **100% ALL-PASS**.
  - Arm B: **219.0 s**, **23** turns, **23** tool calls, **1.21 M** input tokens, **15.7 k** output tokens, oracle **100% ALL-PASS**.
  - Delta: **1.33x faster wall clock**, **1.98x fewer input tokens**, **1.57x fewer tool calls**.
- **Pair 7: Claude Opus 5.5, Task 3 (Responsive Mobile + Desktop Dashboard, Honest Loss):**
  - Arm A: **225.0 s**, **23** turns, **23** tool calls, **1.71 M** input tokens, **22.3 k** output tokens, oracle **100% ALL-PASS**.
  - Arm B: **307.0 s**, **29** turns, **34** tool calls, **2.03 M** input tokens, **24.0 k** output tokens, oracle **100% ALL-PASS**.
  - Delta: **0.73x wall clock (Arm B slower by 82 s)**, **0.84x input tokens**, **0.68x tool calls**.
- **Pair 8: Claude Opus 5.5, Task 4 (AlienBrowser Animated Canvas):**
  - Arm A: **245.0 s**, **21** turns, **22** tool calls, **1.21 M** input tokens, **20.7 k** output tokens, oracle **100% ALL-PASS**.
  - Arm B: **189.0 s**, **20** turns, **20** tool calls, **2.02 M** input tokens, **19.2 k** output tokens, oracle **100% ALL-PASS**.
  - Delta: **1.30x faster wall clock**, **0.60x input tokens**, **1.10x fewer tool calls**.

### Command Execution Time vs LLM Reasoning Time

- **Measured cold-run command latency (Arm A verification commands):** First-time cold `alien-run run_cold.aln` compilation + execution took **2.80 s** (Task 1), **18.23 s** (Task 2), **0.90 s** (Task 3, cached stdlib), and **10.11 s** (Task 4), with cached `regression_test.aln` runs taking **0.04 s to 2.01 s** (plus **3 s to 15 s** each time an Arm A agent edited a throwaway probe or regression script and triggered an `alien-run` recompile).
- **Measured hot-reload command latency (Arm B):** Resident `alien-dev reload` + `inspect` completed in **~0.02 s to 0.06 s** with zero driver recompile.
- **Estimated share of end-to-end wall clock:** Across the 200 s to 580 s Experiment B runs, direct build/relaunch/verify command execution represented roughly **5% to 15%** of Arm A wall clock and **< 2%** of Arm B wall clock, while **LLM reasoning and code generation accounted for 85% to 95%** of total wall time. The bulk of Arm B's **507 s** wall-clock savings and **7.10 M** input-token savings came from eliminating extra debugging turns, library-source reads, and hand-rolled test/physics harnesses.

## Experiment C: Large Multi-Section App Scaling & Real Agent A/B Benchmark (1,200+ LOC, 200+ Functions)

Experiment C evaluates Phase 2 `alien-dev` on larger multi-section Touch UI applications where cold compile/relaunch costs, scene-tree inspect sizes, and multi-screen navigation complexity scale up by an order of magnitude.

### Experiment C1: Deterministic Multi-Function Scaling Sweep (`N = 15` hot-reload cycles per scale)

Each benchmark mutates 1 card function (`render-card-0`) inside a multi-section Touch UI app (`10` cards per section) and compares cold `-O0` AOT driver compile, prebuilt cold binary relaunch + full inspect, and Phase 2 `alien-dev serve-mcp` `alien_dev_batch([reload, inspect(diff_only=true)])`:

- **Small (`10` cards, `1` section, `75` LOC, `14` functions):**
  - Cold `-O0` AOT compile: **10,159.6 ms**; Prebuilt cold relaunch + inspect: **2.24 ms** median.
  - Phase 2 `serve-mcp` batch: **0.58 ms** median (**0.80 ms** p95; internal reload **251 us**, `recompiled_fns = 1`).
  - Speedup: **17,566.7x** vs cold AOT, **3.87x** vs prebuilt cold relaunch.
  - Inspect payload: **6,971 B** full vs **716 B** diff (**9.74x** byte reduction).
- **Medium (`60` cards, `6` sections, `400` LOC, `69` functions):**
  - Cold `-O0` AOT compile: **10,389.9 ms**; Prebuilt cold relaunch + inspect: **9.39 ms** median.
  - Phase 2 `serve-mcp` batch: **1.81 ms** median (**3.42 ms** p95; internal reload **978 us**, `recompiled_fns = 1`).
  - Speedup: **5,738.8x** vs cold AOT, **5.19x** vs prebuilt cold relaunch.
  - Inspect payload: **38,061 B** full vs **719 B** diff (**52.94x** byte reduction).
- **Large (`200` cards, `20` sections, `1,310` LOC, `223` functions):**
  - Cold `-O0` AOT compile: **9,491.8 ms**; Prebuilt cold relaunch + inspect: **39.25 ms** median.
  - Phase 2 `serve-mcp` batch: **5.22 ms** median (**9.87 ms** p95; internal reload **3,225 us**, `recompiled_fns = 1`).
  - Speedup: **1,817.1x** vs cold AOT, **7.51x** vs prebuilt cold relaunch.
  - Inspect payload: **125,829 B** full vs **721 B** diff (**174.52x** byte reduction).
- **Scaling takeaway:** Prebuilt cold relaunch time grew **17.5x** (`2.24 ms -> 39.25 ms`) and full inspect JSON grew **18.1x** (`6.97 KB -> 125.8 KB`) across the `10 -> 200` card sweep. Incremental Touch `AMDP` recompilation kept `recompiled_fns = 1` across all scales, widening the speedup over prebuilt cold relaunch from **3.87x** to **7.51x**, while `--diff-only` kept the inspect payload flat at **~720 B** (**174.52x** smaller at 200 cards, saving ~30k context tokens per inspect turn for LLM agents).

### Experiment C2: Real Multi-Model Agent A/B on 1,213-LOC Multi-Tab Operations Super-App

We ran **2 matched pairs (4 independent real agent runs)** spanning **2 frontier models** (`gpt-6.3-astra` and `claude-opus-5-6`) on a **1,213-line, 206-function** multi-screen Touch UI super-app (`180` cards across `18` sections, `Feed` and `Alerts` tabs, and a `Modal` overlay) containing 6 bugs (dead `Alerts` tab handler `99`, truncated header text `TEXT_TRUNCATED`, Feed card #002 `CLIPPED_VIEWPORT`, Alerts card #092 `30 px` `SMALL_TOUCH_TARGET`, `Like` resetting `tab = 0`, and modal `Close` leaving `modal = 1`), plus a standalone `regression_test.aln` deliverable verified by a hidden oracle:

- **Hidden Oracle Strict ALL-PASS Rate:** **4/4 (100%)** across both models and both arms, with every arm's standalone `regression_test.aln` also exiting `0`.
- **Pair 1 (`gpt-6.3-astra`, iterative test-driven workflow):**
  - Control Arm A (no `alien-dev`, `alien-run` + `run_cold.aln`): **33m 16s** (**1,996 s**), **62** tool steps (compiled and debugged 4 throwaway `.aln` probes plus a hand-written regression harness), **8** app lines changed, hidden oracle **PASS (6/6)**.
  - Treatment Arm B (Phase 2 `alien-dev`): **24m 25s** (**1,465 s**), **38** tool steps (used live `start`/`inspect`/`input tap`/`export-test` directly, strengthening the exported tape with per-step assertions), **8** app lines changed, hidden oracle **PASS (6/6)**.
  - Delta: **1.36x faster wall clock** (saving **8m 51s / 26.6%**), **38.7% fewer tool steps** (**38** vs **62**).
- **Pair 2 (`claude-opus-5-6`, analytical single-file workflow):**
  - Control Arm A (no `alien-dev`, `alien-run` + `run_cold.aln`): **17m 29s** (**1,049 s**), **15** tool steps, **6** app lines changed, hidden oracle **PASS (6/6)**.
  - Treatment Arm B (Phase 2 `alien-dev`): **18m 12s** (**1,092 s**), **17** tool steps (also ran live negative-control mutation checks against the exported tape), **6** app lines changed, hidden oracle **PASS (6/6)**.
  - Delta: **0.96x wall clock** (statistically tied, **+43 s / +4.1%**), **17** vs **15** tool steps.
- **Experiment C2 behavioral findings and honest caveats:**
  - Consistent with Experiment B, `alien-dev` produces the biggest end-to-end speedup (**1.36x**, **-39% steps**) when an agent relies on iterative live probing and negative-control testing (`gpt-6.3-astra`), whereas when a model solves a single-file app analytically in one pass (`claude-opus-5-6`), LLM thinking time (~17 min) dominates both arms.
  - Both Arm B agents independently observed that `alien-dev export-test` currently emits assertions only on the final frame of a recorded tape, prompting both to add per-turn intermediate state assertions manually to catch transient modal open/close regressions. Adding `export-test --assert-every-turn` is a high-ROI follow-up.
  - All 4 runs independently spotted that the synthetic benchmark generator passed `make-style` bounds in `(w h min-w min-h max-w max-h)` order instead of runtime `(w h min-w max-w min-h max-h)` order, which caused the runtime to render card #092's button taller than declared and required static comparison in addition to runtime lint to verify the 30 px declaration fix.

## Qualitative Behavioral Findings Across All 16 Runs

- **Deep-scroll stateful UI debugging (`Task 1`):** Arm B (`gemini_t1_armB`) scrolled to `y = 1200`, opened the modal once, inspected all **48** lint warnings at that exact deep state, edited `feed_app.aln`, hot-reloaded (`incremental-mir`, **4** functions recompiled) without losing `scroll = 1200` or `modal-open = 1`, saw `lint_count` drop `48 -> 0` immediately, and used `export-test` as its regression scaffold. Arm A (`gemini_t1_armA`) spent **20** `read` calls and **4.19 M** input tokens studying Touch layout internals and hand-debugging a custom verification script (**1.88x slower**).
- **Game physics tuning (`Task 2`):** Without `alien-dev`, `opus_t2_armA` wrote a throwaway Python reimplementation of AlienGame's physics loop (`_sim.py` + `_search2.py`) to avoid `18.23 s` cold `alien-run` compiles while searching `gravity`/`jump-vel`/`move-speed` parameters (**291 s**, **36** tool calls). With `alien-dev`, `opus_t2_armB` used `snapshot save init` -> `reload` -> `snapshot restore init` -> `replay` -> `capture --png` (visually inspecting `final.png` directly) and finished in **219 s** (**1.33x faster**, **1.98x fewer input tokens**, zero throwaway simulator).
- **Instant layout-lint feedback (`Task 3`):** On `gemini_t3_armB`, the first reload dropped warnings from `21 -> 1` (`TEXT_TRUNCATED` on the header text node whose `-1` width shrank to `136 px`); a 1-line fix + `0.78 ms` `reload` dropped warnings to `0` immediately, cutting input tokens by **5.74x** (**2.99 M -> 0.52 M**) and wall time by **1.35x** (**428 s -> 316 s**).

## Honest Caveats, Overhead Modes, and Where Hot-Reload Helped Little or Hurt

- **Honest loss on `opus_t3_armB` (`307.0 s` vs `225.0 s`, `0.73x`):** Both arms fixed `dashboard.aln` on the first edit. Arm B then drove `alien-dev` inside a nested bash matrix running **108 separate CLI commands** across all `2 viewports x 3 tabs x 2 sorts x 3 filters` combinations, and after running `export-test`, also wrote a custom Python template generator (`rt/gen_test.py`) and 6 mutation tests. Fast interactive tooling can occasionally tempt an over-thorough agent into extra verification loops when a single pass already succeeded.
- **Per-CLI `--acr` startup overhead in Experiment A (`Arm B1`):** Compiling `build/alien-dev` with `--acr -O2` enables nonblocking `SOCK_NONBLOCK` epoll Unix-socket I/O, but increases short-lived CLI process startup from **~2 to 5 ms** (stock) to **~10 to 70 ms** (`--acr`), making 3 to 6 separate CLI invocations per cycle slower than a single prebuilt cold binary (`91 to 315 ms` vs `34 to 50 ms`), while still **31x to 117x** faster than cold AOT compilation. Persistent `alien-dev serve-stdio` completely avoids per-verb process startup (**8.78 to 26.68 ms** total, **3.00x** faster than prebuilt cold relaunch and **795.5x** faster than cold AOT).
- **Strong Control Arm (`Arm A`) caveat:** Because the dev studio libraries (now `lib/devtools/dev_studio_*.aln`) were on the `lib/` path during Experiment B, Arm A agents could (and did) import the touch, game, browser, and lint modules (now `devtools.dev_studio_{touch,game,browser,lint}`) inside their hand-written probe and regression scripts rather than debugging purely from raw compiler errors. That made Arm A substantially stronger than a bare compiler with no layout linter; Arm B's **1.20x** wall-clock and **1.71x** token advantages were measured against that stronger Control baseline.
- **Small single-file tasks with trivial cold builds:** When an app compiles quickly and can be fixed in a single edit from static code inspection (such as `gemini_t4` at **1.09x** and `gemini_t2` at **1.10x**), wall-clock gains are modest (~9% to 10%) because LLM thinking time dominates. Hot-reload delivers its largest leverage on large compiled codebases (where Arm A1 cold builds take `10 s to 60 s+`), stateful deep-navigation UIs, and iterative visual/physics tuning.
- **Telemetry parser audit note:** During post-run audit of raw telemetry logs, a naive substring counter for `alien-dev` matched the scratch benchmark directory name (`alien-dev-studio`) in Arm A's `alien-run` paths; inspecting every Arm A run directory and step log confirmed **0** actual `alien-dev` CLI invocations and **0** `rt/` daemon directories in Arm A.

## Recommendations and Next Steps

- **Completed in Phase 2 (`9b1b2c45`):**
  - Split stock `-O2` CLI (`build/alien-dev`) and resident `--acr -O2` epoll daemon (`build/alien-dev-daemon`), cutting CLI cycles by **6.4x to 29.8x**.
  - Added single-RPC `alien-dev batch`, native JSON-RPC 2.0 MCP (`alien-dev serve-mcp`), O(1) structured `--diff-only` inspect (**174.52x** payload reduction at 200 cards), side-by-side visual diff PNGs (`capture --diff-against`), 6-frame replay filmstrips (`replay --filmstrip`), and `AMDP` live Web/iOS/Android preview (`amdp-export`, `amdp-push`, `preview`).
- **Next high-ROI follow-ups (Phase 3):**
  - Add `export-test --assert-every-turn` so exported regression tests automatically check typed state and `lint_count == 0` at every intermediate tap/step (directly addressing the gap flagged by both Arm B agents in Experiment C2).
  - Add multi-file project hot-reload watching (`--watch-dir`) so multi-module Alien workspaces trigger automatic incremental reloads without explicit per-file CLI commands.
