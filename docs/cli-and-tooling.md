# Alien CLI & Tooling Reference

This page is the complete operational reference for building, testing, compiling across all 12 targets (10
hosted native/Wasm32 plus 2 freestanding bare-metal), optimizing, formatting, rendering, profiling, and
debugging Alien programs (including the Alien-native LSP
[`tools/scripts/alien-lsp.aln`](../tools/scripts/alien-lsp.aln), flamegraph profiler
[`tools/scripts/alien-flamegraph.aln`](../tools/scripts/alien-flamegraph.aln), and shrinking property tester
[`tools/scripts/alien-prop.aln`](../tools/scripts/alien-prop.aln)).

> **Related docs:** [README](../README.md) · [Language Guide](language-guide.md) · [Migrate Tool (`alien-migrate`)](https://github.com/alienlang/alien-migrate) · [Concurrency Guide](concurrency-guide.md) · [ACR Reference](acr.md) · [API Reference](api-reference.md) · [Verification & Security](verification-and-security.md) · [Internals & Known Issues](internals.md) · [Benchmarks & Charts](benchmarks.md) · [AIR Spec](air.md)

[Install Alien](install.md) and run `alien --version` to check the release tag. A checkout build reports `alien dev`.

## Table of Contents

- [Execution & Checking Tradeoff Continuum](#execution--checking-tradeoff-continuum)
1. [Building & Test Targets (`Makefile` & `build/alien-runner`)](#1-building--test-targets-makefile--buildalien-runner)
2. [Dependencies & Optional Tools](#2-dependencies--optional-tools)
3. [The `alien` CLI (`build/alien`)](#3-the-alien-cli-buildalien)
4. [Runtime Flags & Telemetry of Compiled Binaries](#4-runtime-flags--telemetry-of-compiled-binaries)
5. [Warm `AF_UNIX` Compile Daemon (`--daemon-*`, `--fast`, `--eval-fast`)](#5-warm-af_unix-compile-daemon---daemon----fast---eval-fast)
6. [Multi-File Incremental Builds (`alien-link` & XAO Cache)](#6-multi-file-incremental-builds-alien-link--xao-cache)
7. [Human Code-Review Rendering & Git Diffs (`alien-render`)](#7-human-code-review-rendering--git-diffs-alien-render)
8. [Formatting & Automatic Macro Discovery (`alien-fmt`)](#8-formatting--automatic-macro-discovery-alien-fmt)
9. [Standalone Toolchain Reference](#9-standalone-toolchain-reference)

---

## Execution & Checking Tradeoff Continuum

Alien lets you dial static checking, build latency, and optimization intensity across one language and runtime, from sub-millisecond exploratory scripting (`--eval-fast` / `--no-typecheck`) through default gradual typing and opt-in `--strict-types` to release SIMD binaries and mechanized Lean 4 proofs:

```text
--eval-fast / --fast  <->  --no-typecheck  <->  default gradual typing  <->  --strict-types  <->  --check-contracts / --verify-native / --verify (Lean 4)
```

- **1. Fast scripting / immediate launch:**
  - **Entrypoint / Flags:** `alien-run` (`#!` shebang, optional `--no-typecheck` or `--strict-types`) · `--eval-fast` · `--jit-aln`
  - **Typical Latency:** Warm W^X RPC (`--eval-fast`) or cached script
  - **Static Checking:** Optional `--no-typecheck` skips offline static typechecking & inference rounds while keeping syntax, arity, `!T` uniqueness, and `--caps`; `--strict-types` enforces full annotations
  - **Runtime & Codegen Profile:** Immediate W^X JIT or cached script launch; all runtime type/bounds/memory guards (`opt:*`, `tup:N`, `future`, `pvec`), `!T` checks, `--caps`, and sandbox limits stay active
- **2. Warm daemon AOT:**
  - **Entrypoint / Flags:** `--fast` (`-O1` / `-O2` / `--shake` / `--caps` / `--no-typecheck` / `--strict-types`)
  - **Typical Latency:** Warm `AF_UNIX` RPC, no compiler start-up
  - **Static Checking:** Full static checking by default, or per-request `--no-typecheck` / `--strict-types` in the `compile-v2` RPC
  - **Runtime & Codegen Profile:** Zero-fork standalone static ELF64 emitted by the persistent pure-Alien daemon
- **3. Fast dev `-O0` & default `-O1` AOT + full gradual typing:**
  - **Entrypoint / Flags:** `alien --file app.aln -O0` *(fast unoptimized dev compile)* or `alien --file app.aln` *(default `-O1`)*
  - **Typical Latency:** Sub-second cold (`-O0` skips AIR-H/AIR-L optimization passes and `--lib` leaf C-ABI clone search for fastest edit-compile-run turnaround; low-level compiler entries: `xa-compile-air-m4b-elf-o0`, `xa-compile-air-a64-to-elf-o0`, and `xa-compile-air-obj-cli -O0`)
  - **Static Checking:** Full unification typechecking: `(? T)` + flow narrowing, `(tuple ...)`, `(future T)`, `(values ...)` + typed `bind`/`lambda`, effect-polymorphic `(fn ... !e)`, parameterized containers, generic `struct`/`data`, `(def (name a b) ...)`, and `(type ...)` aliases
  - **Runtime & Codegen Profile:** Native ELF64 (or `--out-obj` / `--lib` / `wasm32`) with full runtime safety guards and zero libc (`-O0` rejects `--acr`, `--verify-ir`, `-g`, `--debug-prefix-map`, `--xao-cache`, `--auto-xao`, `--fast`, `--profile`, `--trace`, `--check-contracts`, `--caps`, `--no-shake`, `--freestanding`, and freestanding targets; use `-O1` or `-O2` with those flags)
- **4. Release `-O2` & `--strict-types`:**
  - **Entrypoint / Flags:** `alien --file app.aln -O2 --strict-types`
  - **Typical Latency:** Sub-second cold
  - **Static Checking:** `--strict-types` rejects unannotated user defs, explicit `any`/`t`, bare containers/generics/`fn`/`future`, and unconstrained untyped lambdas; full static typing enables type-assumed guard elision
  - **Runtime & Codegen Profile:** `-O2` AST rewrites (CSE, SRA, BCE, inlining), FBIP in-place reuse, known-closure specialization, and running GC-slot counts *(with `-O2 --no-typecheck`, type-assumed guard elision is conservatively disabled so runtime safety and `-O1 == -O2` guard parity hold)*
- **5. Contracts & formal verification:**
  - **Entrypoint / Flags:** `--check-contracts` for runtime checks; `--verify-native` or `--verify` for static proofs (optional `--opt` and `--strict-types`)
  - **Typical Latency:** `~4 to 6 ms` extract + prover
  - **Static Checking:** Mandatory static typechecking for proofs; `--verify-native` rejects `--check-contracts`
  - **Runtime & Codegen Profile:** Runtime contract guards, zero-dependency native proofs (`--verify-native`), or Lean 4 kernel-checked theorems (`--verify`)

---

## 1. Building & Test Targets (`Makefile` & `build/alien-runner`)

### Makefile Targets

If you already have a native `build/alien-compiler` (or set `BOOTSTRAP_BIN=/path/to/compiler`):

- **`make all`:**
  - Builds `build/alien-compiler` (**Stage-2 == Stage-3 fixed point**: Stage 1 via C Stage-0 VM, Stage 2 via Stage 1, Stage 3 via Stage 2; Stage 2 and Stage 3 are byte-identical).
  - Builds all 18 native tools (`build/alien*`) and incrementally re-renders changed curated showcase examples (`examples/*.aln` and `examples/tutorial/*.aln`) into [`docs/rendered/`](rendered/README.md) (pass `NO_RENDER=1` to skip rendering).
- **`make render-src` (`make render-examples`):** Incrementally re-renders the curated showcase examples
  (`examples/*.aln` and `examples/tutorial/*.aln`) into all 10 syntaxes (starting with `alien-h`) under
  [`docs/rendered/`](rendered/README.md) via
  [`./tools/scripts/render-src.aln`](../tools/scripts/render-src.aln) (`RENDER_JOBS=4`; pass
  `--all --out-dir /tmp/...` to render [`src/`](../src/), [`tools/`](../tools/), and [`lib/`](../lib/)
  locally, or override languages with `$RENDER_LANGS` / `--langs`).
- **`make compiler`:** Builds `build/alien-compiler` from `build/xa_compiler_all.aln`, verifying exact byte-for-byte **Stage-2 == Stage-3**. Uses a SHA-256-checked `.build_cache` entry when present; pass `NO_CACHE=1` to bypass the cache and re-verify the fixed point.
- **`make build/alien-compiler-selftest`:** Builds the on-demand Linux selftest compiler
  (`build/alien-compiler-selftest`) by combining `build/xa_compiler_all.aln` with the 19 compiler
  unit-selftest modules under [`tests/compiler/selftest/`](../tests/compiler/selftest/) (keeping selftest
  fixtures out of the shipped `build/alien-compiler` binary and Stage-1/2/3 bootstrap). Built automatically
  by `make test`, `make check`, Linux `make test-mt`, `alien-test`, and `tk/resolve-selftest-compiler`
  (override with `SELFTEST_COMPILER=/path/to/bin`; on macOS, selftests dispatch via
  [`tests/multi_target/platforms/apple/darwin_portable_test.aln`](../tests/multi_target/platforms/apple/darwin_portable_test.aln)).
- **`make compiler-fast`:** Incremental per-module `.xao` developer build (`build/alien-compiler-fast`) via `build/alien-link`. Uses `XAO_CACHE_DIR` (default `~/.cache/alien-xao`) and `XAO_WORKERS` (default `4`); `NO_CACHE=1` keeps linker intermediates in disposable scratch. Units compile from copies in `build/.compiler-fast` that make `def-` helpers visible across compiler modules, as in the packed compiler. Other `alien-link` programs keep `def-` private to its file.
- **`make stdlib-cache`:** Prebuilds opt-in Linux ELF64 (`x86_64-linux` / `aarch64-linux`) FD-anchored HMAC
  `XAOA` + `ALNXIS1` stdlib artifacts into `STDLIB_CACHE_DIR` (default `~/.cache/alien-stdlib`, mode `0700`)
  for use with `--stdlib-cache <dir>` / `ALIEN_STDLIB_CACHE` (`--no-stdlib-cache`,
  `ALIEN_NO_STDLIB_CACHE=1`, `--stdlib-cache-strict`, `--stdlib-cache-verify-ir`). `alien` and direct
  `alien-link --stdlib-cache` share one strict option allowlist (any other option, including
  `--acr`/`--acr-coop`, `-g`, `--verify-ir`, `-Os` and `--gc-size`, takes a typed bypass with zero cache
  I/O; ACR builds are not served from the cache). Outcomes are typed: a miss compiles and publishes;
  a tampered entry, or a memo-bound owner-only `0500` pinned compiler snapshot that was modified or cannot
  be opened (deleted, mode `000`), fails closed under `--stdlib-cache-strict` and otherwise takes the true
  raw whole-program route (`"stdlib_cache_active": false` in `--json`, never repaired); a byte-identical
  compiler at another path reuses the existing digest-named snapshot inode (published with no-clobber
  `sys-rename-noreplace`, never replaced), and a symlinked or foreign store entry is reported as that entry;
  a macro invocation at top level, inside a top-level `(progn ...)`, or in a `(module ...)` body (possible
  expansion-installed bindings) or a genuine interface-slice limitation (the compiler's leading
  `[xif-unsupported]` error class, negative-cached per closure) takes the typed raw-source bypass with
  direct `-O2` output. `alien-link` reports every bypass/fallback with the reserved exit status `3`, the
  only signal `alien` uses to take the raw route. The store and the HMAC key's directory are opened
  `O_DIRECTORY|O_NOFOLLOW` and their ancestors validated through `openat("..")` walks; the key (never inside
  the store) is read through an `fd-openat` descriptor. One cached `_runtime.xao10` per compiler snapshot
  and flags serves every program: its JIT and custom-CLI `_start` variants come from post-expansion compiled
  facts, and every parallelism-dependent alias (single-threaded locks, interner, soft constant freeze,
  futures, pool chunk entries) is selected at link time from the live units' relocations, failing closed if
  the final live set needs a family the selection did not see. The linker applies direct `-O2`'s other runtime
  diets under the same predicates -- the no-arena slab set, R1 handle scanners, ACR large allocator, closure
  arity diagnostic, and the `--` argument builder -- so a cached ELF doesn't pay for dead runtime code the
  direct one drops. The interner keeps deduping across units, and raw-struct helpers stay,
  because inline allocation leaves no relocation trace to prove them absent.
- **`make tools`:** Builds all 18 self-hosted native tools: `alien`, `alien-link`, `alien-eval`, `alien-air-eval`, `alien-opt`, `alien-test`, `alien-lean`, `alien-verify`, `alien-render`, `alien-fuzz`, `alien-ir-verify`, `alien-tv`, `alien-fmt`, `alien-run`, `alien-runner`, `alien-mvc`, `alien-pkg`, `alien-surface`.
- **`make assemble`:** Re-assembles `build/xa_compiler_all.aln` from the 280 modules in `COMPILER_MODULES` (`260` core + `20` ACR; `~14 ms`). Run after editing any compiler module.
- **`make test`:** Builds `all`, then runs all 24 phases of `alien-test` (zero Python) plus `test-lib` ([`lib/`](../lib/)), tool self-tests (`alien-opt`, `alien-render`, `alien-ir-verify`, `alien-lean`, `alien-run`, `alien-runner`, `alien-fuzz`), the Pure Alien ML runtime build hook on Linux (`test-ml-rt-aln-pure`, via [`tests/ml/run_rt_aln_pure.aln`](../tests/ml/run_rt_aln_pure.aln), skipping honestly when `cc`/`ld` are absent; the macOS ARM64 plan omits Linux-only suites), and AIR/runtime/backend self-tests via `build/alien-runner`. Auto-generates `ALIEN_NODE_COOKIE` for TCP actor suites.
  - A step that exits 0 but prints a failure line (`[FAIL]`, `FAILED:`, `ERROR:`, `LispError:` or a Valgrind summary with errors) fails. Colors do not hide one. A count of zero such as `ERRORS: 0` is none, and neither is a longer word or other text after the marker, such as `ERROR_HANDLING is enabled`, `ERROR HANDLING: all good` or `ERRORS=0`. A missing C compiler or Lean skips only the suites that need it. A step whose output is only `[SKIP]` lines counts as `[SKIP]`, and one that also ran checks as `[PASS-WITH-SKIPS]`.
  - Every suite in [`tools/xa_run_tests_suites.aln`](../tools/xa_run_tests_suites.aln) that owns a job there gets a private `TMPDIR` and a private `ALIEN_SCRIPT_CACHE` inside it (keeping run caching active without touching shared caches). The header of that file says which suites stay out, and why. The runner removes the folder afterwards, also when the job locked a folder in it:
    - It keeps the folder and its parent open from the start and works only through these descriptors. The path must still lead to the same two folders (device and inode, no symlink). If the job removed, renamed or replaced one of them, the job fails and nothing is touched.
    - A mount point in the folder, also a bind mount from the same device, or a folder on another device fails the job before anything is changed or removed. In a folder that its owner cannot open, a folder on another device without a mount point, such as a btrfs subvolume, is found only when the removal gets there. It stays, and the job fails.
    - No step follows a symlink, and only folders are unlocked, so a symlink or a hard link that a job leaves there never changes a file elsewhere.
    - A folder that is still there, or there again 20 ms after its removal, fails the job. A process that outlives its job can make the path again later, and nothing reports that. Nor is this a sandbox: a process with the same rights can undo a `chmod` or mount something while the removal runs.
  - Every job that runs a command or a script gets an empty `DEBUGINFOD_URLS`, so Valgrind never waits for a symbol server. That covers every line of `list-jobs` except `builtin:assemble-atomicity`, `builtin:dup-defs`, `builtin:fmt-check`, `builtin:stage0-map` and `builtin:stage0-vm`, which start no Valgrind. Outside the runner, `make test-dw-stream` and the suites that use [`valgrind_support`](../lib/audit_mods/valgrind_support.aln) clear it themselves. For any other suite, export an empty value.
  - `build/alien-runner list-jobs` prints the jobs that `test` would run, one `("label" (wave N width N limit N want "line") "NAME=value" ... "argv0" ...)` line each with paths relative to the checkout, and starts none of them. `width` is how many jobs of that wave run at once: 1 for the suites that check real time. `limit` is the time limit in seconds and `want` the line that a pure program must print; a job without one leaves it out. The variables are those that set a job apart, such as `TARGET=aarch64`, and `--unset=NAME` is one that the job clears. `PATH`, `XDG_CONFIG_HOME` and `ALIEN_NODE_COOKIE` differ per host or run and are left out. The dependency preflight and the build of the selftest compiler are not jobs, so they are not listed. A check inside the runner is listed as `builtin:NAME`. [`tests/tooling/runner/jobs.sexp`](../tests/tooling/runner/jobs.sexp) holds these lines for `-j 8` in byte order, and a test compares every line, so a job that is lost, doubled, renamed or given another wave, width, limit, command or `TARGET` fails. After a change on purpose, update it with the command in its header. A line does not show the code of a `builtin:` check. The file is the plan of a host without `qemu-aarch64`: with it, or with `QEMU_AARCH64` set, `alienos-target` also gets `--require-live-a64`, and the test checks both. The `--jobs` value sets the widths and the worker counts of three tools.
  - On an Apple Silicon host, `test` runs a shorter list of eight native jobs without the Stage-0 programs. `make check` runs `make stage0-smoke` there.
- **`make test-quick`:** Runs the fast, offline-safe cross-pillar suite
  ([`tests/u64/oracle_check_test.aln`](../tests/u64/oracle_check_test.aln) and
  [`tests/run_quick_tests.aln`](../tests/run_quick_tests.aln), `QUICK_TEST_JOBS=4` default) covering the Pure-Alien
  `u64` ALU exact-integer oracle, core `alien-test` phases, core `lib/` suites, the C++20 renderer regression, the full AlienDB runner, AlienDW,
  AlienBrowser, AlienWeb, AlienMVC, AlienACR, AlienFS, and AlienNet inside `--network=none` containers (loopback
  `127.0.0.1` only, zero external network or DNS calls; typical warm-build target at `QUICK_TEST_JOBS=4` is ~2 to 3
  minutes wall time and ~1.5 GiB peak process RSS). `make test-quick-without-db` leaves the
  AlienDB suites to `make test-db` and says so. It is for CI, where `check-ci-coverage` accepts it only while another
  shard runs `make test-db` once and whole.
- **`make windows-host`:** Cross-builds the native Windows x64 tools into `build/windows-host` ([host guide](multi-target.md#native-windows-x64-host-build)).
- **`make test-mt`:** Runs multi-target smoke checks (swarm selftest, seeded multi-target differential oracle, Win64 SIMD spill, and native macOS host/SDK checks on Darwin).
- **`make test-umac-batch-image`:** Runs the [Layer-A structural memo regression](../tests/compiler/macros/macro_memo_soundness_test.aln):
  verified refinement-free hits, changed-program and foreign-interface misses, pure calls, gensym freshness,
  local shadowing, module redefinition, rejected effects and exact executable bytes. Also wired into the
  Make-free native macro runner. Builds a compiler-host regression with 520 and 1100 macro-bearing definitions.
  It compares cached and ordinary expansion, gensym IDs, fuel accounting and exact ELF chunks; asserts one full JIT
  compilation per wave and zero mutation of input descriptors; checks mapping relocation and near/far-layout fallback
  against full assembly; and exercises warm sandbox fuel, memory, capability denial and forged descriptors. A second
  self-test checks that macros inside `if-some`, `when-some`, `if-match`, `when-match` and `record` patterns expand in
  one wave without a sandbox image, once per call, exactly as in the sandbox walker. A
  [parity script](../tests/compiler/perf/o2_compile_time_parity_test.aln) compares sandbox and host expansion byte for byte at
  `-O1`, `-O2` and `-Os` and bounds the compile-time cost of unused macro helpers. Also wired
  into the Make-free native runner (`tools/xa_run_tests.aln`). See the [design and pin audit](macro-image-reuse.md).
- **`make test-air-m5a`:** Runs [`tests/air/run_air_m5a_selftest.aln`](../tests/air/run_air_m5a_selftest.aln) (`air-m5a-selftest`): verifies all 79 AArch64 AIR M5A checks including the 34 offline parity fixtures under [`tests/air_m5a_parity/`](../tests/air_m5a_parity/) and NEON execution fixture under [`tests/air_m5a_neon/`](../tests/air_m5a_neon/).
- **`make test-darwin-full`:** On Apple Silicon macOS hosts, runs a cold bootstrap verifying the byte-exact Mach-O fixed point, `make render-src` and `make templates-check`, then the portable `build/alien-test` phases, P10-MT1 and P11-MT1 in parallel. The phases that wait on timers run alone at the end.
- **`make test-lib` / `test-lib-fast`:**
  - Runs the [`lib/`](../lib/) package, scripting, and cross-library suites ([`./tests/run_pkg_test.aln`](../tests/run_pkg_test.aln) `all`: full mode runs `-O1`, `-O2`, and 64 KiB heap; `test-lib-fast` runs parallel `--fast` omitting `-O1` duplicates; pass `--shard K N` with `0 <= K < N <= 64` for one of `N` shards, longest suites first; for `all`, up to six shards take nearly the same time, and with more of them the longest suites set the pace; with a small selection a shard can be left without a section, which exits 2; a section's shard depends only on its name, `N` and the measured times in `suite-seconds`), plus Lean 4 extraction of [`path`](api-reference.md#path-libpathaln).
  - Use `--list-sections` to print the resolved section names, one per line.
    Repeat `--exclude SECTION` to omit matching rows. Each exclusion must match
    at least one remaining row in the unsharded selection. The runner assigns
    sections to shards before filtering, so the remaining sections stay on
    their original shards.
  - For example, inspect the first of six shards without the DW sections.

    ```sh
    ./tests/run_pkg_test.aln --list-sections --shard 0 6 --exclude dw
    ```
  - The opt-in ML suites have their own [test runner](../tests/ml/run_ml_tests.aln).
- **`make test-web`:** Runs the AlienWeb test suite (`tests/web/run_web_tests.aln $(WEB_TEST_ARGS)`).
- **`make test-mvc` / `test-mvc-fast`:** Runs the AlienMVC core, full-stack, and `alien-mvc` CLI test suites ([`tests/mvc/run_mvc_tests.aln`](../tests/mvc/run_mvc_tests.aln); `test-mvc-fast` runs the parallel `--fast` tier).
- **`make test-surface`:** Runs the **Alien-H** (for humans) surface-syntax test suites ([`tests/surface/run_surface_tests.aln`](../tests/surface/run_surface_tests.aln)): One-Reader oracle, grammar/precedence/loop/FFI tests, full-corpus bit-exact round-trip, E2E CLI & `ALMAP1` provenance, and pure `--target wasm32` / `wasm32-web` compilation checks.
- **`make test-db` / `test-dw` / `test-dw-stream`:** Runs the parallel AlienDB suites ([`tests/db/run_all_db_tests.aln`](../tests/db/run_all_db_tests.aln)), the AlienDW warehouse suite (`tests/run_pkg_test.aln dw`), or the C11 `rt_dw_stream` host test (`test-dw-stream`).
- **`make test-touch` / `test-touch-kit` / `test-browser` / `test-ml-cpu`:** Runs the consolidated AlienTouch ([`tests/touch/run_touch_tests.aln`](../tests/touch/run_touch_tests.aln)), opt-in AlienTouch Kit ([`tests/touch_kit/run_touch_kit_tests.aln`](../tests/touch_kit/run_touch_kit_tests.aln)), AlienBrowser ([`tests/browser/run_browser_tests.aln`](../tests/browser/run_browser_tests.aln)), or parallel Alien-ML CPU fast (`tests/ml/run_ml_tests.aln --fast cpu`) regression suites.
- **`make ml-runtime`:** Builds the native Alien-ML host-device runtime (`alien-ml-rt` and `libalien_ml_rt.so`).
  - **Apple Silicon:** Metal and Vulkan shaders stay enabled. CUDA PTX generation, Hopper PTX generation and
    packing default to off. Pass `ML_GEN_PTX=1 ML_HSOC_GEN_PTX=1 ML_RT_PACK_PTX=1` to opt into all three.
    Enabling packing alone leaves an empty pool and does not satisfy `--require-packed`.
  - **PTX packing & Pure-Alien overlays:** On Linux, `make ml-runtime` emits build-time Pure-Alien PTX overlays
    (`ext/ml/build/*_ptx.h`, controlled by `ML_GEN_PTX ?= 1`, via
    [`ext/ml/kernels/emit_ml_ptx.aln`](../ext/ml/kernels/emit_ml_ptx.aln)), Pure-Alien Vulkan SPIR-V 1.0
    overlays (`ext/ml/build/rt_vulkan_spirv_gen.h` + freestanding Typed Alien-S verifier
    `ext/ml/build/vulkan_spirv_leaves.o`, controlled independently by `ML_GEN_SPIRV ?= 1`, via
    [`emit_shaders_cli.aln`](../ext/ml/kernels/emit_shaders_cli.aln) `--only vulkan-spirv`), and Pure-Alien
    Metal MSL overlays (`ext/ml/build/rt_metal_msl_gen.h`, controlled independently by `ML_GEN_MSL ?= 1`,
    via the same script with `--only metal-msl`), and runs
    [`tools/scripts/ptx/pack-ptx.aln`](../tools/scripts/ptx/pack-ptx.aln) through `build/alien-run`, compiling both
    binaries from a generated overlay (`ext/ml/build/ptx_z/`, with `MANIFEST.txt` and the `rt_ptxz_pool.h`
    blob registry) in which every large embedded PTX literal is an LZMA blob;
    [`ext/ml/rt_ptx_codec.h`](../ext/ml/rt_ptx_codec.h) (backed by freestanding Typed Alien-S
    [`ext/ml/rt_ptx_codec_leaves.aln`](../ext/ml/rt_ptx_codec_leaves.aln)) decodes a registered blob only
    when its module is loaded (about 12 ms per decoded MB, once per module) and frees it right after
    `cuModuleLoadDataEx`, so each binary is about 11 MB instead of about 47 MB. The [`ext/ml`](../ext/ml)
    sources stay unchanged; `ML_RT_PACK_PTX=0` builds unpacked sources while keeping Pure-Alien overlays
    enabled (`ML_GEN_PTX=1`, `ML_GEN_SPIRV=1`, `ML_GEN_MSL=1`, defaulting `ML_HSOC_GEN_PTX=0`;
    pass `ML_HSOC_GEN_PTX=1` to also include the Hopper `sm_90a` overlay). For a minimal unpacked build
    without generated overlays, pass `ML_RT_PACK_PTX=0 ML_GEN_PTX=0 ML_GEN_SPIRV=0 ML_GEN_MSL=0` (daemon
    auto-build counterpart: `ALIEN_ML_NO_GEN_PTX=1 ALIEN_ML_NO_GEN_SPIRV=1 ALIEN_ML_NO_GEN_MSL=1`);
    note that `make ml-runtime` still requires `build/alien` to compile the freestanding Typed Alien-S
    runtime leaf objects (`rt_hopper_soc_leaves.o` for `alien-ml-rt`, plus `rt_dlpack_leaves.o` and
    `rt_dw_stream_leaves.o` for `libalien_ml_rt.so`). Setting `ML_GEN_SPIRV=0` (or
    `ALIEN_ML_NO_GEN_SPIRV=1`) compiles without `rt_vulkan_spirv_gen.h` / `vulkan_spirv_leaves.o` and causes
    Vulkan initialization to fail closed with `RT_VULKAN_ERR_UNAVAILABLE`, and setting `ML_GEN_MSL=0` (or
    `ALIEN_ML_NO_GEN_MSL=1`) compiles without `rt_metal_msl_gen.h` (empty MSL source). Toggling any of these
    flags rebuilds both binaries.
- **`make ml-rt-pure` / `ml-lib-pure` / `ml-runtime-pure`:** Builds the Pure Alien runtime of
  [`ext/ml/rt_aln/`](../ext/ml/rt_aln/) beside the default artifacts, never in place of them. All three call the one
  builder, [`ext/ml/rt_aln/builder/runtime_build.aln`](../ext/ml/rt_aln/builder/runtime_build.aln), which stages only
  `lib/`, `ext/ml/rt_aln/` and the kernel emitters, so no legacy C source or leaf object can reach either link. The
  [design](designs/ml/ext-ml-pure-alien-rt.md) has the cutover order, and `make ml-runtime` stays the default until
  its step 3.
  - **`ml-rt-pure`** writes the daemon to `ext/ml/build/alien-ml-rt-pure`, which serves the CPU backend today and
    refuses CUDA, Vulkan and Metal. **`ml-lib-pure`** names
    `ext/ml/build/pure-lib/libalien_ml_rt.so` for the shared library, where it keeps its SONAME without touching
    the default library.
    **`ml-runtime-pure`** publishes both as one verified generation in `ext/ml/build/pure/current/`, so a late
    failure leaves the previous pair whole instead of pairing a new daemon with an old library.
  - **The library is supposed to fail for now.** The bridge doesn't define the full `93`-symbol contract the builder's version
    script and DW aliases require yet, so until the rest lands, `ml-lib-pure` fails its link closed and
    publishes nothing, and `ml-runtime-pure` leaves no pair behind either. The target says so after the builder's
    diagnostic, which names only the first missing alias it met. Don't shrink the export list to make
    either target green.
  - **Overrides can't reach the defaults, and they can't go through a link.** `ML_PURE_RT_DAEMON`,
    `ML_PURE_RT_LIB` and `ML_PURE_RT_DIR` move the three outputs, and the recipe checks a value before it touches
    the filesystem. It refuses a `..` segment outright, because a missing parent in front of one defeats every
    `lstat` after it until the builder creates that parent, and an absolute path covers an output outside the
    checkout without the hole. It also walks every prefix of the raw path and refuses a symlink in any of them,
    then compares the lexical and canonical forms against `ext/ml/build/alien-ml-rt` and
    `ext/ml/build/libalien_ml_rt.so`, so an absolute spelling and the real name of a linked build directory get
    refused too. Normalization only
    says no: the builder receives your spelling intact, since resolving it first would hide a link from the
    builder's own `lstat` and `O_NOFOLLOW` checks. An empty value is refused as well, and the checkout root can't
    be `ML_PURE_RT_DIR`, so nothing publishes `current/` at the top of the tree by accident.
  - **Warm runs:** the builder's stamp covers every staged source, the tools, the target and the link settings, so
    a current single artifact is a cache hit and `ml-rt-pure` leaves its daemon on the same inode. The pair has no
    cache of its own. `ml-runtime-pure` stages both artifacts afresh and replaces `current/`, so its inodes do
    change. The builder makes native ELF for x86-64 and AArch64 Linux only, and `ALIEN_CC`, not `CC`, selects the
    driver that links the Alien objects. `rt-pure`, `lib-pure` and `runtime-pure` in
    [`ext/ml/Makefile`](../ext/ml/Makefile) delegate here, sharing one order-only tools prerequisite so a parallel
    run builds the compiler once.
- **`make test-ml-rt-aln-pure`:** Builds and runs the runtime build hook suite,
  [`tests/ml/rt_aln/builder/p3_runtime_build_hook_test.aln`](../tests/ml/rt_aln/builder/p3_runtime_build_hook_test.aln),
  at `-O2` in a private temporary folder. The suite drives the real builder, compiler and linker on isolated
  fixtures, including a complete fixture ABI and the cache and pair publication faults, so it isn't a build of
  today's runtime. The three targets above are what answer for that. The library switch suite isn't duplicated
  here, because `make test-ml-cpu` already discovers it among the `rt_aln` suites and this target stays the one
  suite whose completion marker the recipe can require by name. That same section also discovers the build hook,
  which is why
  [`tools/ci/ci_test_allowlist.sexp`](../tools/ci/ci_test_allowlist.sexp) lists this target as a subset of it. A
  suite or compiler step that prints `[FAIL]` anywhere, or a `FAIL:` marker, and still exits `0` fails the target. So
  does a run without the exact LF-terminated `[PASS] P3_RUNTIME_BUILD_HOOK` completion marker, unless a native
  prerequisite (`strip`, `readelf`, or supported Linux arch) is genuinely absent and the suite prints paired
  LF-terminated `[SKIP]` and `[SKIP-NATIVE]` lines (a bogus `[SKIP-NATIVE]` when all native prerequisites exist fails
  even alongside the completion banner). The suite also copies the real `Makefile` into a scratch tree with a stub
  builder, so the output guard gets tested against the actual recipes. A non-Linux host, or a host missing `cc` or
  `ld`, prints `[SKIP]`.
- **`make ml-mobile-runtime`:** Builds the [on-device ML runtime](designs/ml/alien-ml-mobile-design.md)'s executor archive
  (`build/ml_mobile/libampk.a`, the `full` profile: C11 text units, the runtime core that
  [`build_run.aln`](../ext/ml_mobile/runtime/build_run.aln) builds for a target and profile
  (`ampk_run.o`, `ampk_run_static.o`, `ampk_run_hash.o` and `ampk_run_s.o`, and on Darwin also `ampk_run_no_metal.o`,
  which reports Metal as unsupported), plus freestanding Typed Alien-S
  `open_native_fits.o` and `open_native_proc.o` ([`ext/ml_mobile/open/ampk_open_layout_s.als`](../ext/ml_mobile/open/ampk_open_layout_s.als)),
  `ampk_open_s.o` ([`ext/ml_mobile/open/ampk_open_s.als`](../ext/ml_mobile/open/ampk_open_s.als), the native open sequence),
  `ampk_open_{api,host,os}_s.o` ([`build_open_host.aln`](../ext/ml_mobile/open/build_open_host.aln), the native open API, its calls
  and operating system services),
  `metal_meta_native.o` ([`ext/ml_mobile/ampk_metal_meta_s.als`](../ext/ml_mobile/ampk_metal_meta_s.als)), `metal_e3_native.o`
  ([`ext/ml_mobile/ampk_metal_e3_s.als`](../ext/ml_mobile/ampk_metal_e3_s.als)), `host_e3_native.o`
  ([`ext/ml_mobile/open/ampk_host_s.als`](../ext/ml_mobile/open/ampk_host_s.als)), `ampk_validate_plan_s.o`
  (one module: [`ampk_view_s.aln`](../ext/ml_mobile/ampk_view_s.aln), tensor storage, PLAN views and MEMPLAN;
  [`ampk_plan_s.aln`](../ext/ml_mobile/ampk_plan_s.aln), operation checks and workspace; and
  [`ampk_validate_plan_s.als`](../ext/ml_mobile/ampk_validate_plan_s.als), their C entry points, the only visible symbols),
  `ampk_run_s.o` ([`ampk_run_s.als`](../ext/ml_mobile/runtime/ampk_run_s.als), model state machines),
  `ampk_scalar_s.o` ([`ampk_scalar_s.als`](../ext/ml_mobile/ampk_scalar_s.als), A8 quantization and packed dots),
  `ampk_ops_full_attn_s.o` ([`ampk_ops_full_attn_s.als`](../ext/ml_mobile/leaves/ampk_ops_full_attn_s.als), encoder attention),
  `sample_e10_native.o` ([`ampk_sample_s.als`](../ext/ml_mobile/ampk_sample_s.als), greedy and top-k sampling),
  `ampk_ops_speech_s.o` ([`ampk_ops_speech_s.als`](../ext/ml_mobile/ampk_ops_speech_s.als), speech and VAD programs),
  `ampk_ops_vision_s.o` ([`ampk_ops_vision_s.als`](../ext/ml_mobile/ampk_ops_vision_s.als), image checks, resize and ops),
  `ampk_ops_text_s.o` ([`ampk_ops_text_s.als`](../ext/ml_mobile/text/ampk_ops_text_s.als), text operator planning and math),
  `tok_native.o` ([`ampk_tok_e9_s.als`](../ext/ml_mobile/leaves/ampk_tok_e9_s.als),
  [`ampk_tokenize_view_s.als`](../ext/ml_mobile/leaves/ampk_tokenize_view_s.als) and
  [`ampk_tok_s.als`](../ext/ml_mobile/ampk_tok_s.als), the tokenizer),
  `tok_api.o` ([`ampk_tok_api_s.als`](../ext/ml_mobile/ampk_tok_api_s.als), its C ABI, built by
  [`build_tok_api.aln`](../ext/ml_mobile/build_tok_api.aln)), and
  `ampk_whisper_s.o` ([`ampk_whisper_s.als`](../ext/ml_mobile/ampk_whisper_s.als), the Whisper META, grammar and
  `LOGIT_RULES` leaves), via [`ext/ml/kernels/build_fs_leaf_obj.aln`](../ext/ml/kernels/build_fs_leaf_obj.aln) `--visibility hidden`
  and `build/alien --alien-s --hidden -Os --verify-ir`, backed by `build/alien` + `build/alien-ir-verify --strict-unpriv`) with contraction/fast-math off and no LTO. AArch64 hosts pin
  baseline ARMv8-A for every unit and `-march=armv8.2-a+dotprod` for DotProd (`-mcpu=generic` on Apple).
  Cold C units omit asynchronous unwind tables to keep the runtime small, so sampling profilers may show
  incomplete stacks inside those units. The target also emits the public header and its modulemap from
  [`ampk_public_abi_s.als`](../ext/ml_mobile/ampk_public_abi_s.als), as `build/ml_mobile/include/ampk.h` and
  `build/ml_mobile/include/module.modulemap`, since the checkout holds neither file.
- **`make build-aln-tools`:** Builds the opt-in native [checkpoint, scorecard, and recommender CLIs and the batching model server](../tools/aln/README.md) under `build/aln/`.
- **`make test-aln-tools`:** Runs the native utilities on synthetic fixtures, runs the recommender engine's CPU self-test, and runs a live loopback CPU smoke of every model server endpoint. The engine builds require a C11 compiler, but no CUDA SDK or GPU. It also runs the [x86-64 Linux window BCE scaling check](../tools/aln/test_sbce_edge_work.aln). Valgrind Callgrind counts only the pass and its callees at two header widths; CI and strict runs require Valgrind, while local runs without it report a skip.
- **`make alien-serve`:** Builds the standalone ACR OpenAI-compatible ML serving binary (`build/alien-serve` from [`tools/ml/alien_serve.aln`](../tools/ml/alien_serve.aln)).
- **`make test-ml-serve`:** Builds and runs the AlienServe GPU-free public-ABI host suite
  ([`ext/ml/serve/Makefile`](../ext/ml/serve/Makefile) `test-host`: the production Pure-Alien
  `libalien_serve_cuda.so` linked with `CUDA_LIBS=` against the strict mock `libcuda.so.1` of
  [`tests/ml/llm/alien_serve_mock_libcuda.aln`](../tests/ml/llm/alien_serve_mock_libcuda.aln), run natively
  and under Valgrind Memcheck), the [certification gate suite](../tests/ml/serve/gate_a_test.aln) on the same library, the AlienFSM leaf suite, the cache and sampling invariant checks
  ([`tests/ml/serve/verify_invariants_test.aln`](../tests/ml/serve/verify_invariants_test.aln)), the
  [speculative decoding benchmark suite](../tests/ml/serve/bench_spec_decode_test.aln) and
  [tie-break probe suite](../tests/ml/serve/probe_spec_tiebreak_test.aln), the pure-Alien
  concurrent HTTP/SSE benchmark harness suite
  ([`tests/ml/serve/bench_harness_test.aln`](../tests/ml/serve/bench_harness_test.aln)), the AlienEmbed
  deterministic corpus generator suite
  ([`tests/ml/embed/gen_corpora_test.aln`](../tests/ml/embed/gen_corpora_test.aln)), the
  [AlienVLM and PyTorch ABBA runner suite](../tests/ml/vlm/run_a100_abba_test.aln), the
  [AlienVLM Gate N numerical parity comparator suite](../tests/ml/vlm/verify_parity_test.aln), the Pillar 3
  long-prefix and multi-turn Radix KV benchmark suite
  ([`tests/ml/serve/bench_radix_multiturn_test.aln`](../tests/ml/serve/bench_radix_multiturn_test.aln)), the AlienServe-Scale
  TP=2 `ar_cutoff_bytes` calibration suite
  ([`tests/ml/serve_scale/calibrate_ar_cutoff_test.aln`](../tests/ml/serve_scale/calibrate_ar_cutoff_test.aln)), the structured JSON
  benchmark runner against a mock server
  ([`tests/ml/serve/bench_fsm_structured_test.aln`](../tests/ml/serve/bench_fsm_structured_test.aln)), and the ACR
  HTTP / SSE E2E suite
  ([`tests/ml/llm/alien_serve_e2e_test.aln`](../tests/ml/llm/alien_serve_e2e_test.aln), which builds
  `make -C ext/ml/serve server` and drives the real server linked against `libalien_serve_cuda.a`). It also runs the
  [regression suite](../tests/ml/embed/bench_online_http_test.aln) of the online HTTP benchmark of AlienEmbed with
  stand-ins for both servers, and that of its [Gate A](../tests/ml/embed/gate_a_parity_test.aln) with stand-ins for the
  CUDA library and PyTorch.
- **`make test-ml-fsm`:** Runs the Pure-Alien AlienFSM benchmark harness verification suite
  ([`tests/ml/fsm/bench_all_test.aln`](../tests/ml/fsm/bench_all_test.aln) and `--caps none`
  [`tests/ml/fsm/bench_all_core_checks.aln`](../tests/ml/fsm/bench_all_core_checks.aln)), exercising BPE vocab
  and trace parity, live C-ABI FFI ABBA with `0x5A` poisoning, shrunk `bench/ml/fsm/bench_all.py` worker
  integration, locked cwd ancestors, `0555` preflight, atomic `0644` publication, closed stdio, and
  `RLIMIT_FSIZE` / `/proc` guards.
- **`make test-ml-serve-scale-abba`:** Runs the GPU-free suite for the pure-Alien Gate B paired ABBA
  orchestrator ([`tests/ml/serve_scale/run_abba_test.aln`](../tests/ml/serve_scale/run_abba_test.aln)
  and capability-free
  [`tests/ml/serve_scale/run_abba_core_checks.aln`](../tests/ml/serve_scale/run_abba_core_checks.aln)).
  The suite covers [`bench/ml/serve_scale/run_abba.aln`](../bench/ml/serve_scale/run_abba.aln), its pure
  core/proto/stats modules, a full mock ABBA run, fresh and complete driver work, engine death, driver
  progress and environment, path preflight, and SIGINT/SIGTERM cleanup. Reports record the model-readiness
  retry sleep (2 ms for the first second, then 50 ms), and startup rows aren't comparable with
  older reports made with a different cadence.
- **`make test-ml-train`:** Runs the GPU-free AlienTrain-GPU and pinned async DMA host verification suites ([`ext/ml/Makefile`](../ext/ml/Makefile) `test-pinned-async-lt`, [`ext/ml/train/Makefile`](../ext/ml/train/Makefile) `c11-check` and `host-whitebox`, and [`ext/ml/train/test_pure_aln.aln`](../ext/ml/train/test_pure_aln.aln)).
- **`make test-ml-diffusion-synth`:** Runs the GPU-free Pure-Alien synthetic H100/A100 diffusion A-B-B-A benchmark suite ([`tests/ml/diffusion/bench_h100_synthetic_test.aln`](../tests/ml/diffusion/bench_h100_synthetic_test.aln) and `--caps none` [`bench_h100_synthetic_core_checks.aln`](../tests/ml/diffusion/bench_h100_synthetic_core_checks.aln)), verifying exact BF16/F32/I32 safetensors headers, linear-time introselect/BFPRT median, exact MT19937 bootstrap intervals, strict `/proc/self/{limits,fdinfo}` and `RLIMIT_FSIZE` guards, closed-stdio handling, signal teardown, and atomic `0644` JSON publication.
- **`make test-ml-dw-gpu`:** Runs the GPU-free AlienDW-GPU Pure-Alien PTX 7.8/8.5 and C-ABI v1 verification suite ([`ext/ml/dw_gpu/Makefile`](../ext/ml/dw_gpu/Makefile) `line-gate`, `c11-check`, `host-test`, `aln-test`, `aln-ffi-check`, and [`tests/ml/llm/m38_dw_gpu_cuda_pure_aln_test.aln`](../tests/ml/llm/m38_dw_gpu_cuda_pure_aln_test.aln)).
- **`make ml-h100-vit-mm-check`:** Builds `$(ML_RT_BUILD)/alien-ml-rt` and runs the optional CUDA Pure-Alien dual-arch A100 (`sm_80`) and Hopper H100 (`sm_90a`) ViT-B/16 and Multimodal OSS kernel certification, nonuniform numerical accuracy, and `--trap-check` fail-closed guard harness ([`tests/ml/vlm/test_h100_vit_mm_pure_aln.aln`](../tests/ml/vlm/test_h100_vit_mm_pure_aln.aln)).
- **`make ptx-check`:** Runs the optional CUDA PTX reproducibility and SASS register-spill audit (`verify-ptx-repro.aln` and `audit-all-ptx-sass.aln --fail-on-spill`).
- **`make test-ml-vulkan`:** Runs the Alien-ML Vulkan compute and runtime tests (`m13_vulkan_ml_test.aln`, `p8_vulkan_rt_test.aln`).
- **`make test-acr`:** Runs the [strict x86-64 ACR suite](../tests/acr/run-acr-tests.aln), covering green-actor scheduling, supervision, structured parallelism, HTTP/SSE, UDP/IPv6/DNS, non-blocking I/O, distributed nodes, TLS 1.3/HTTPS, WebSockets, gRPC/H2/QUIC, QoS, hot reload, stock parity, fail-closed CLI rejections, and scale.
- **`make test-acr-a64`:** Runs the [AArch64 ACR suite](../tests/acr/run-acr-a64-tests.aln). The runner finds `qemu-aarch64` in `/usr/bin`, `/bin`, `/usr/local/bin`, then `PATH`; override with `make test-acr-a64 QEMU_AARCH64=<path>` (or `--qemu <path>`).
- **`make test-multicore`:** Runs the pure-Alien [multi-core parity and resilience suite](../tests/multicore/run_multicore_tests.aln) (about 18 seconds on 16 CPUs): six suites must return byte-identical results at 1, 2, 4, 8, and 16 threads.
  - Parity covers fork-join, `--acr` actors, a 64 KiB nursery, and AlienDW/AlienDB.
  - [Web overload](../tests/multicore/mc_web_overload_test.aln) sends loopback HTTP/1.1 connection storms with stalled readers, slowloris peers and resets. A healthy client must be served while every slowloris peer is still connected. It also checks HTTP/2 cancellation, QUIC senders that run out of stream and connection credit and then resume, and socket cleanup.
    - The live TCP storm opens 272 real loopback connections, 8 of them dropped partway. The 10,000 reset cycles in `--stress` are separate and simulated: they step the HTTP/1.1 engine in memory and open no sockets.
  - [Chaos and contention](../tests/multicore/mc_chaos_contention_test.aln) runs failing fork-join jobs under allocation pressure, real out-of-memory recovery in a child process with a 4 MiB heap cap, supervisor restart storms, contended counters, and WAL recovery after a torn header and a corrupted block.
  - Each run proves its exact thread count, and the runner checks that count again. With 16 or more CPUs all 30 runs execute (`30 passed, 0 skipped`).
  - With fewer CPUs, wider runs print `[SKIP]` and are counted in the summary. Only the actor parity suite still runs at every width.
  - Hosts without `/proc/self/task`, such as macOS, run nothing: every suite prints `[SKIP]` at every width (`0 passed, 30 skipped`), and so do the fault controls and `--scaling-check`.
  - Eight fault controls, at least one per suite, corrupt one result each, at a width that already passed, and must fail in the named check. A hung child is killed, and its last checkpoint, width, and seed are printed.
  - A timeout (240 seconds) or Ctrl-C stops every child process and removes the temporary files.
  - `MULTICORE_ARGS=--stress` runs five heavier waves (150 runs, about 2 minutes), and `MULTICORE_ARGS=--scaling-check` runs a CPU speedup check instead. `ALIEN_MC_SEED=<n>` selects other inputs. GNU `timeout` or `gtimeout` is required.
- **`make bench-acr`:** Runs the head-to-head [ACR vs. stock OS-thread benchmarks](../bench/acr/run_acr_bench.aln). Requires GNU `/usr/bin/time` and a host that can create at least 1,001 OS threads for the stock fan-out arm.
- **`make check`:** Runs the consolidated full verification gate (`test` + `examples` + `test-db-mobile` + full domain `verify` in one run, non-mutating with `UPDATE_BENCH_DOCS=0`, zero duplicate work).
- **`make fuzz`:** Runs the pure-Alien differential fuzzer (`alien-fuzz`) with the live Lean 4 oracle.
- **`make examples`:** Compiles and runs the six core showcase programs in [`examples/`](../examples/) (auto-generates `ALIEN_NODE_COOKIE` for TCP examples). The ML showcases under [`examples/ml/`](../examples/ml/) and mobile demos under [`examples/touch/`](../examples/touch/) run separately.
- **`make test-tutorial`:** Runs all 7 [Beginner Tutorial](tutorial.md) lessons in [`examples/tutorial/`](../examples/tutorial/), `--caps none` isolation, `--verify-native`, and byte-exact parity against all 63 rendered views (also invoked by `make examples`).
- **`make bench`:** Runs the 7-language head-to-head Mini-Alien benchmark suite ([`./bench/run_bench.aln`](../bench/run_bench.aln): Alien `-O1`/`-O2` vs C, Rust, Go, Node.js, Erlang, and Python) and automatically updates benchmark charts and tables (`update-bench-docs`).
- **`make test-tv`:** Runs the Translation Validation (`--verify-compile`) suites
  ([`tests/tv/tv_suite_test.aln`](../tests/tv/tv_suite_test.aln),
  [`tests/tv/tv_diff_fidelity_test.aln`](../tests/tv/tv_diff_fidelity_test.aln),
  [`tests/tv/run_tv_negatives.aln`](../tests/tv/run_tv_negatives.aln),
  [`tests/tv/run_tv_pilots.aln`](../tests/tv/run_tv_pilots.aln)) verifying unconditional Lean 4.36.0
  per-compile certificates, 58-vector exact per-vector cross-target fidelity, 51/51 Gate A + 4/4 Gate B
  negatives, live miscompile rejections, and stdlib pilots across x86-64, AArch64, and Wasm32.
- **`make verify`:**
  - Runs Workload 5 Lean 4.36.0 extraction, core suite proofs, and live compiler gates (AIR x86-64 `-O1`/`-O2` encoding proofs, optimizer certificates, `seccomp-bpf` bytecode parity, x86-64 encoder over opcodes `0..478` with `455..475` reserved).
  - Runs all subsystem Make prerequisites before [`./bench/verify/run_verify.aln`](../bench/verify/run_verify.aln): `verify-acr`, `verify-tv`, `verify-ml`, `verify-moe`, `verify-crypto`, `verify-mvc`, `verify-domains` (`verify-web-core`, `verify-wave6`, `verify-wave7`, `verify-wave75`, `verify-wave8`, `verify-db`, `verify-db-mobile`, `verify-media`, `verify-dw`, `verify-playground`, `verify-browser`, `verify-touch`, `verify-contracts` in parallel, then the extraction and fault gates of the web header and playground guards), `verify-core-bind`, `verify-browser-render`, `verify-zstd`, `verify-codec`, `verify-f32-math`, `verify-swiss-map`, `verify-wire-checked`, `verify-dns-checked`, `verify-ws-checked`, `verify-asn1-checked`, `verify-quic-checked`, `verify-tls13-checked`, `verify-http2-checked`, `verify-cbor-checked`, `verify-proto-checked`, `verify-msgpack-checked`, `verify-jwt-checked`, `verify-http1-checked`, `verify-uri-checked`, `verify-pem-checked`, `verify-x509-checked`, `verify-cose-checked`, `verify-multipart-checked`, `verify-ssh-checked`, `verify-elf-checked`, `verify-png-checked`, `verify-tar-checked`, `verify-zip-checked`, `verify-gzip-checked`, `verify-xaoa-checked`, `verify-gif-checked`, `verify-wav-checked`, `verify-bmp-checked`, `verify-webp-checked`, `verify-zstd-checked`, `verify-lz4-checked`, `verify-flac-checked`, `verify-jpeg-checked`, `verify-bzip2-checked`, `verify-xz-checked`, `verify-ttf-checked`, `verify-pe-checked`, `verify-snappy-checked`, `verify-macho-checked`, `verify-sqlite-checked`, `verify-ogg-checked`, `verify-mp4-checked`, `verify-pcap-checked`, `verify-net-pkt-checked`, `verify-rtp-rtcp-checked`, `verify-brotli-checked`, `verify-tiff-checked`, `verify-mqtt-checked`, `verify-parquet-checked`, `verify-ebml-checked`, `verify-resp-checked`, `verify-mysql-checked`, `verify-arrow-ipc-checked`, `verify-pgwire-checked`, `verify-pdf-checked`, `verify-tv-x86`, `verify-tv-validators`, `verify-fsm`, `verify-os`, `verify-os-extract`, `verify-os-unified-extract`, `verify-alien-s-extract`, `verify-os-capstone`, `verify-alienfs`, `verify-aliennet`, `verify-alienboot`, `verify-alienhal`, `verify-interlock`, `verify-os-ui`, `verify-audio-rt`, `verify-game`, `verify-ml-mobile`, `verify-diffusion`, `verify-os-whole-access`, `verify-alienvault`, `verify-otel`, `verify-train`, `verify-vlm`, `verify-dw-gpu`, `verify-typed-support`, `verify-typed-pilot`, `verify-db-mutants`, `verify-db-mobile-mutants`, `verify-media-mutants`, `verify-game-mutants`, `verify-touch-mutants`, `verify-touch-kit-mutants` (the Lean mutants of `test-db`, `test-db-mobile`, `test-media`, `test-game` and `test-touch`, which skip there without Lean), and `verify-provenance`.
  - Updates benchmark charts and docs (`update-bench-docs`, skipped when `UPDATE_BENCH_DOCS=0`). **Needs `lean` and the assembled sources (zero `python3`); fails closed (exit 1) if `lean` is missing.** On native Linux x86-64 it also needs a usable `seccomp(2)`.
  - Compares four handwritten core models with running production code. [The bounded checks](verification-and-security.md#bounded-core-model-comparisons) are not proofs about that code.
    - Elsewhere, or where `seccomp(2)` is blocked, the parts that need it print `[SKIP] core-diff: ...` and the run ends in `PASS-WITH-SKIPS`. With `CI`, `ALIEN_NO_SKIP` or `ALIEN_STRICT_TESTS` set, a skip fails the run.
    - `./bench/verify/run_verify.aln --core-diff [--lean PATH]` runs only these checks and never skips. Run `make assemble build/alien-opt build/alien-compiler build/alien` first. It honors `VERIFY_JOBS` and `VERIFY_STEP_TIMEOUT`.
    - `./bench/verify/run_verify.aln --core-diff-pins` only checks the pinned definitions, in seconds and without Lean. Run it before pushing a change to the models, optimizer, encoder, macro expander or sandbox.
  - `verify-typed-support` kernel-checks and `#print axioms`-audits the macro-free shared lemma library [`bench/verify/AlienTypedPrelude.lean`](../bench/verify/AlienTypedPrelude.lean) (`339` public theorems) and the static proof-only exact-4-macro tactic pack [`bench/verify/AlienSimp.lean`](../bench/verify/AlienSimp.lean), then runs [`tests/lean_typed/prelude_simp_test.aln`](../tests/lean_typed/prelude_simp_test.aln) (including negative security gates verifying macro containment outside `AlienSimp.lean`).
  - `verify-typed-pilot` runs
    [`bench/verify/typed_pilot/check-typed-pilot-extraction.aln`](../bench/verify/typed_pilot/check-typed-pilot-extraction.aln)
    `--check` (closed `0700` open-fd regular-file snapshot via
    [`pilot_snap.aln`](../bench/verify/typed_pilot/pilot_snap.aln), 0-drift `alien-lean --typed` freshness +
    full-envelope raw byte-offset top-level `M` equality against trusted baseline extracts) and
    [`bench/verify/typed_pilot/check-typed-pilot-parity.aln`](../bench/verify/typed_pilot/check-typed-pilot-parity.aln)
    `--verify-all` (single resolved real Lean `4.36.0` compiler binary past Elan shims passed via `--lean`
    to all 14 `--verify-acr-file` checks covering support, trusted baselines, typed extracts, and pilots on
    one closed `0700` open-fd snapshot, frozen top-`M` verification, dual-layer `O(n)` token + Lean kernel
    `Environment` namespace ownership, and kernel-elaborated `ConstantInfo.type` + transitive helper
    `defnInfo` parity across all `137/137` baseline public theorems plus positive and negative self-tests).
    See [native typed extraction](verification-and-security.md#native-typed-extraction) for the proof-size comparison.
  - `verify-provenance` runs [`bench/verify/check-lean-pins.aln`](../bench/verify/check-lean-pins.aln) `--all --require-lean`, [`bench/verify/run_verify.aln`](../bench/verify/run_verify.aln) `--provenance-audit`, and [`tests/tooling/lean_provenance_test.aln`](../tests/tooling/lean_provenance_test.aln).
  - `verify-dw-gpu` runs `make -C ext/ml/dw_gpu all` (350-line modularity gate, C11 header check, 3-way C11/Pure-Alien/Lean planner whitebox test, `test_dw_gpu_aln.aln`, Pure-Alien FFI ELF link/smoke check, and [`bench/verify/dw_gpu/verify_lean.aln`](../bench/verify/dw_gpu/verify_lean.aln) auditing exact 78/78 public theorem bijection and all elaborated Init-only Lean theorems with `0 sorry`, `0 native_decide`, and `0` custom axioms).
  - `verify-asn1-checked` and `verify-quic-checked` pin Lean 4.36.0 and verify zero-drift mechanical
    `alien-lean` extraction, Init-only proofs, and target-pinned real-production source mutant suites for
    [`lib/asn1_checked.aln`](../lib/asn1_checked.aln) (66 roots, 51 public / 116 total theorems covering
    X.690 universal tags `1..30` excluding reserved `15`, `DerValidTree` inductive container soundness,
    `Rfc3629Valid` UTF-8, strict SET ordering, and zero-alloc caller-reused stack validation via
    `asn1-validate-into` / `asn1-validate-with-stack`; 61/61 mutants killed) and
    [`lib/checked_mods/quic_checked.aln`](../lib/checked_mods/quic_checked.aln) (55 roots, 52 public / 95 total theorems covering RFC
    8999/9000/9369 version gating, RFC 9000 Section 17.2.5.2 non-empty Retry token, unconditional RFC 9000
    Section 12.4 minimal Frame Type, `Rfc3629Valid` CLOSE reason phrases, and inductive
    `QuicValidFrameStream` zero-alloc validation via `quic-validate-frames`; 55/55 mutants killed).
  - `verify-tls13-checked` and `verify-http2-checked` pin Lean 4.36.0 and verify zero-drift mechanical
    `alien-lean` extraction, Init-only proofs, and target-pinned real-production source mutant suites for
    [`lib/checked_mods/tls13_checked.aln`](../lib/checked_mods/tls13_checked.aln) (73 roots, 73 public / 147 total theorems covering
    RFC 8446 record-layer including `0x0301..0x0303` plaintext HS receiver compatibility, exact
    `-1/-2/-3/-4/-5` record and KeyUpdate error codes, and stream framing, caller-reusable 2,187-word
    `!i64-vec` scratch via `tls13-validate-handshake-into` with `0` delta allocs across Certificate entries
    and dual 65,580-bit extension + group bitsets, complete RFC 8446 Section 4.2 Table 1 extension context
    allowlist across all 22 standardized extensions and contexts `1..6` incl. HRR, Section 4.2.11
    `OfferedPsks` + `selected_identity` PSK framing, SNI single host/no trailing dot, PSK last, EE single
    ALPN, `Finished` 32/48, all 8 handshake messages, and canonical checked encoders; 123/123 source mutants killed) and [`lib/checked_net_mods/http2_checked.aln`](../lib/checked_net_mods/http2_checked.aln) (33 roots, 62 public /
    96 total theorems covering the 24-byte RFC 9113 connection preface, SETTINGS mod-6 and value ranges,
    24-bit payload length guard, odd `PUSH_PROMISE` associated stream, all 10 frame types with exact
    negative error codes proven across all 48 negative error-return sites plus exact frame/stream
    payload-error propagation in frame, settings, and stream validators, CONTINUATION lockout state machine,
    zero-alloc stream validation via `http2-validate-stream`, and 6 canonical encoders (4 `res/Result` + 2
    infallible `u8-vec`) with exact field recovery; 101/101 source mutants killed).
  - `verify-cbor-checked` and `verify-proto-checked` pin Lean 4.36.0 and verify zero-drift mechanical
    `alien-lean --typed` extraction, Init-only proofs, and target-pinned real-production source mutant
    suites for [`lib/checked_mods/cbor_checked.aln`](../lib/checked_mods/cbor_checked.aln) (108 roots, 58 public / 128 total theorems
    comprising 27 public / 97 total in `CborCheckedProof.lean` + 25 extracted `*_spec` + 6 `*_aval_bridge`
    theorems in `CborCheckedExtracted.lean`; 42/42 mutants killed) and
    [`lib/checked_net_mods/proto_checked.aln`](../lib/checked_net_mods/proto_checked.aln) (44 roots, 28 public / 41 total theorems comprising
    19 public / 32 total in `ProtoCheckedProof.lean` + 9 extracted `*_spec` + 0 `*_aval_bridge` theorems in
    `ProtoCheckedExtracted.lean`; 33/33 mutants killed).
  - `verify-msgpack-checked` and `verify-jwt-checked` pin Lean 4.36.0 and verify zero-drift mechanical
    `alien-lean` extraction, Init-only proofs, and target-pinned real-production source mutant suites for
    [`lib/checked_mods/msgpack_checked.aln`](../lib/checked_mods/msgpack_checked.aln) (68 roots, 48 public / 116 total theorems
    including 8 `*_aval_bridge` theorems,
    covering the complete 256-byte format partition, hard rejection of unused `0xc1`, canonical
    minimal-width enforcement, strict RFC 3629 UTF-8, IEEE-754 binary32/64 NaN filtering, O(1)-stack
    iterative validation with zero-alloc reusable `!i64-vec` `-into`/`-with-stack`, exact container
    child-count stack push and running nested item-budget `-5` enforcement,
    max-depth/max-items/trailing-byte exact error codes, and 11 canonical checked encoders; 77/77 mutants
    killed) and [`lib/checked_mods/jwt_checked.aln`](../lib/checked_mods/jwt_checked.aln) (65 roots, 51 public / 114 total theorems
    including 4 `*_aval_bridge` theorems,
    covering RFC 4648 Section 5 strict non-malleable unpadded Base64URL, universal `alg:none` impossibility
    across all `allowed-alg-mask` values, strict RFC 8259 streaming JSON object + strict SP/HT/LF/CR
    whitespace + all 13 JWS algorithms + RFC 3629 UTF-8, strict `flags` bounds `0..15`, 61-bit fixnum
    overflow guards, exact segment-based 16 MiB scratch sizing, and universal cap monotonicity, 3-segment
    compact framing with zero-alloc `-into` scratch hygiene, all 17 exact error codes `-1..-17`, RFC 7515
    Appendix A.1, and checked compact encoder round-trip + field recovery; 81/81 mutants killed).
  - `verify-http1-checked` and `verify-uri-checked` pin Lean 4.36.0 and verify zero-drift
    mechanical `alien-lean` extraction, Init-only proofs, and target-pinned real-production
    source mutant suites for [`lib/checked_net_mods/http1_checked.aln`](../lib/checked_net_mods/http1_checked.aln) (118 roots,
    60 public / 88 total theorems separating universal proofs for RFC 9110/9112 grammar,
    flags/meta hygiene, reused-metadata overwrite independence,
    CL+TE/duplicate-CL/obs-fold/bare-CRLF/ws-before-colon/HTTP/1.0 TE &
    duplicate-Host/forbidden-trailer anti-smuggling, RFC 9112 Section 6.1/6.3
    `1xx`/`204`/`304`/`200` response framing, streaming trailing-CR EOF, bracketed-`Host`
    gating through `host-ipv6-valid?` & ambiguous-numeric `Host` rejection, request-target `#`
    rejection, RFC 9112 Section 4 status-line rules (12-byte bare acceptance, short/non-SP
    `-5`, digit bounds), 61-bit `Content-Length` range safety, and `parse-cl` cap monotonicity
    from concrete end-to-end witness theorems for all 15 error codes `-1..-15`, RFC 9112
    Section 7.1.1 chunk extensions, truncated-version `-4` and reason-phrase CTL/DEL/obs-text
    witnesses, concrete RFC 3986 IPv6 grammar and malformed `Host`/IPv6 examples,
    nonzero-offset spans, valid messages incl. 12-byte bare status lines, and 4 canonical
    checked encoder round-trips; 111/111 mutants killed) and
    [`lib/checked_net_mods/uri_checked.aln`](../lib/checked_net_mods/uri_checked.aln) (85 roots, 62 public /
    105 total theorems separating universal proofs for dangerous-scheme impossibility over
    arbitrary trailing bytes and all `allowed-scheme-mask` values, unreserved/illegal-byte &
    backslash/CTL/SP/non-ASCII rejection, mandatory-`//` authority for network schemes,
    ambiguous numeric/hex/octal and `%`-in-`reg-name` host rejection across all schemes,
    `@`-userinfo anti-SSRF, path-traversal segment rejection, 61-bit range safety, and
    reused-metadata/nonzero-offset `-into` span bounds from concrete witness theorems for
    percent-encoding grammar, IPv4/IPv6-only/LDH/port examples, all 15 error codes `-1..-15`,
    end-to-end validation, and canonical percent + origin URI checked encoder 12-slot metadata
    round-trip recovery; 88/88 mutants killed).
  - `verify-pem-checked` and `verify-x509-checked` pin Lean 4.36.0 and verify zero-drift mechanical
    `alien-lean` extraction, Init-only proofs, and target-pinned real-production source mutant suites for
    [`lib/pem_checked.aln`](../lib/pem_checked.aln) (93 roots, 41 public / 75 total theorems including 4
    `*_aval_bridge` theorems, separating
    universal proofs for RFC 4648 Standard Base64 bijection, non-malleable zero trailing pad bits `-10`,
    `flags` `0..15` bounds, undersized-meta & reused-metadata overwrite independence, wrapper propagation,
    exact BEGIN/END label-mismatch impossibility `-7`, strict uppercase ASCII RFC 7468 Section 3 label
    profile (`A-Z`, `0-9`, single interior SP/`-`) allowlist `-8` & classifier `1..9`, 61-bit fixnum range
    safety, `max-pem`/`max-der` cap monotonicity incl. split-`-----END`, error-unchanged destination safety
    on `pem-decode-into`/`pem-encode-into`, and universal termination/fuel-independence across all 18
    recursive loops (12 extracted `*_spec` + 6 fast-path universal termination proofs) from concrete
    witnesses for all 13 error codes `-1..-13`, RFC 7468 labels/flags, multi-PEM chain stepping, streaming
    byte recovery, full encode/validate/decode round-trips, and SWAR+LUT fast-path edge cases;
    90/90 mutants killed) and [`lib/checked_mods/x509_checked.aln`](../lib/checked_mods/x509_checked.aln) (125 roots,
    57 public / 90 total theorems including 19 `*_aval_bridge` theorems, separating universal proofs for DER length, universal-tag (forbidding
    X.680 reserved `0x0F`, constructed universal primitives `0x2C`/`0x25`, and primitive `0x10`/`0x11`), &
    schema-less DER primitive content non-malleability (BOOLEAN `0x00`/`0xFF`, minimal INTEGER & ENUMERATED
    `0x0A`, BIT STRING, NULL, OID, RELATIVE-OID `0x0D`, RFC 3629 non-NUL UTF8String, NumericString `0x12`,
    X.680 PrintableString, ITU-T T.61 TeletexString `0x14` repertoire with diacritic+base pairing rejecting
    unassigned `0x23`/NUL/DEL/C1/`0xFF`, IA5/Visible strings, BMPString `0x1E` non-NUL/non-surrogate
    UTF-16BE scalars, and UniversalString `0x1C` non-NUL/non-surrogate UCS-4 scalars `<= U+10FFFF`;
    schema-dependent open-type `SET OF` order inside opaque `0x31` and fractional time syntax require schema
    knowledge and are outside schema-less checking), `flags` `0..7` bounds, undersized-meta &
    reused-metadata overwrite independence, explicit v1 `[0] 0` & `FLAG-REQUIRE-V3` gating `-6`, byte-exact
    `tbs.signature == outer.signatureAlgorithm` algorithm-substitution impossibility `-7`, strict `O(n)` DER
    `Name` RDN `SET OF` X.690 Section 11.6 non-decreasing byte ordering + strict RFC 3629 UTF-8 / Subject
    character/scalar & NUL rejection + non-empty `issuer` + empty-`subject` critical-SAN +
    `AlgorithmIdentifier` parameter validation `-5`, v1/v2 extension & unique-ID version gating `-8`, strict
    positive `<= 20`-octet DER serial numbers `-9`, RFC 5280 `Validity` calendar/leap-year &
    `notBefore <= notAfter` enforcement `-10`, `BasicConstraints` DER default & `pathLen` coherence `-12`,
    canonical X.690 Section 11.2.2 `KeyUsage` NamedBitList bits `0..8` & `keyCertSign`/`pathLen` coherence
    `-13`, fail-closed critical extensions validating only `{BasicConstraints, KeyUsage, SAN, EKU}` `-14`,
    deep DER `GeneralName` validation (rejecting constructed `0xA2`/`0xA7`, validating `directoryName` via
    `validate-name`, `otherName` OID+`[0]` with schema-less primitive checks, `ediPartyName` optional
    `[0]`+mandatory `[1]`, bounded-depth `x400Address` incl. depth-first empty constructed rejection,
    printable ASCII `rfc822Name`/`URI`, CVE-2009-2408 SAN `dNSName` NUL-byte impossibility & `{4, 16}` IP
    lengths) `-15`, 61-bit fixnum range safety, cap monotonicity, and wrapper propagation from concrete
    witnesses for all 15 error codes `-1..-15`, valid v1/v3 CA & leaf certificates across all 16 metadata
    slots, duplicate extension OIDs `-11`, and checked DER builder round-trips; 105/105 mutants killed).
  - `verify-cose-checked` and `verify-multipart-checked` pin Lean 4.36.0 and verify zero-drift mechanical
    `alien-lean` extraction, Init-only proofs, and target-pinned real-production source mutant suites for
    [`lib/checked_mods/cose_checked.aln`](../lib/checked_mods/cose_checked.aln) (107 roots, 41 public / 47 total theorems including 1
    `*_aval_bridge` theorem, separating
    universal proofs for stale-slot metadata clearing, strict `flags` `0..15` & `alg-mask` `1..1023`
    rejection, OOB span/`max-payload`/empty-input rejection, 61-bit fixnum packing bounds, algorithm bitset
    round-trip, `COSE_Sign1` vs `COSE_Mac0` algorithm-confusion impossibility, disallowed-alg `-9`
    rejection, exact per-algorithm signature/MAC length characterization, RFC 8949 canonical float16 NaN
    sign-bit rejection (`0xfe00`), unprotected `alg`/`crit` prohibition, protected `crit` gating, 16 MiB
    encoder wire-cap enforcement, and destination-unchanged error safety on
    `cose-encode-{sig,mac}-structure-into`/`cose-encode-sign1-into`/`cose-encode-mac0-into` from concrete
    witnesses for valid ES256/EdDSA `COSE_Sign1`, HMAC-256 `COSE_Mac0`, deterministic CWT claims maps,
    negative float16 NaN rejection, header-shadowing/alg-confusion/forbidden-`crit`/detached-payload CVEs,
    and canonical encoder round-trips; 89/89 mutants killed) and
    [`lib/checked_net_mods/multipart_checked.aln`](../lib/checked_net_mods/multipart_checked.aln) (110 roots, 57 public / 68 total theorems
    including 11 `*_aval_bridge` theorems,
    separating universal proofs for strict `flags` `0..15`, RFC 2046 `bchar` byte classes, boundary `1..70`
    bounds & validity, `meta-fail` stale-slot clearing, stale part-table clearing on failure & shorter
    re-index, filename path-traversal & control/separator byte rejection `-10`
    (`.`/`..`/`/`/`\`/`:`/`"`/NUL/CTL), RFC 5987 `filename*`/`name*` extension-parameter rejection, RFC 7578
    Section 4.7 `Content-Transfer-Encoding` smuggling impossibility `-13`, `obs-fold`/CTL header rejection
    `-8`, strict CRLF bare CR/LF rejection `-5`, O(1) 64-byte delimiter transport-padding cap `-5`, bounded
    part-body length cap `-12`, O(1) encoder dst-cap check before body scan `-14`, and destination-unchanged
    error safety on `mp-encode-{part,close}-into` from concrete witnesses for field/file part indexing,
    `Content-Type` boundary extraction,
    path-traversal/duplicate-CD/`obs-fold`/CTE/bare-CRLF/64-vs-65-byte-delim-LWS/preamble/epilogue/part-count/size-cap/RFC-5987
    rejections, stale table clearing, bounded body scanning, and canonical encoder round-trips &
    boundary-injection rejection `-14`; 96/96 mutants killed).
  - `verify-ssh-checked` and `verify-elf-checked` pin Lean 4.36.0 and verify zero-drift mechanical
    `alien-lean` extraction, Init-only proofs, and target-pinned real-production source mutant suites for
    [`lib/checked_mods/ssh_checked.aln`](../lib/checked_mods/ssh_checked.aln) (103 roots, 54 public / 67 total theorems separating
    universal proofs for `flags`/block-size/MAC-length bounds, 61-bit bounded addition, metadata init and
    stale-slot clearing, Terrapin (CVE-2023-48795) strict-KEX message allowlist and disallowed-message
    rejection, binary packet oversize/alignment/ETM-AEAD-alignment/padding rejection, banner truncation &
    `softwareversion` hyphen prohibition, `ssh-rsa` pubkey vs `rsa-sha2-*` signature algorithm separation &
    ECDSA empty-curve rejection, `none` cipher/MAC downgrade impossibility & namelist scanning, canonical
    non-minimal `mpint` rejection, and error-unchanged destination safety + packet alignment + string-size
    bounds on checked encoders from concrete witnesses for banner smuggling, strict-KEX, KEXINIT,
    Ed25519/ECDSA-P256 keys & signatures, weak RSA-1024/legacy `ssh-rsa` rejection, and checked encoder
    round-trips; 109/109 mutants killed) and [`lib/checked_mods/elf_checked.aln`](../lib/checked_mods/elf_checked.aln)
    (82 roots, 101 public / 201 total theorems,
    including 12 `*_aval_bridge` theorems, separating universal proofs for `flags` bounds, metadata
    stale-slot clearing, `u64` 61-bit fixnum overflow safety, exact power-of-2 alignment & `p_align`
    congruence, W^X `PT_LOAD`/`PT_GNU_STACK`/`PT_GNU_RELRO` and cross-segment page-W^X conflict
    impossibility (including 3-load page-W^X accumulation and `p_vaddr`+exact `p_memsz == table_size`
    tie-in), `ET_DYN` `PT_GNU_STACK` enforcement, pairwise-disjoint ascending `PT_LOAD` scanning soundness,
    `PT_INTERP`/`PT_TLS`/`PT_PHDR`/`PT_DYNAMIC` & section-header security, error-unchanged destination
    safety on checked ELF64 encoders, and end-to-end validator phase composition from concrete witnesses for
    all 13 exact error codes `-1..-13`, `ET_EXEC` other-phdrs & EOF, encoder-validator minimal exec
    round-trip, `aa-buf` & `shdr` encoder bounds, and rich LE/BE valid ELF64 binaries, plus the 32-bit
    `(hi, lo)` limb kernel-image profile `elf64-validate-kernel-image` (valid header, gABI
    `p_offset % p_align` and `p_paddr` page-offset congruence, no-wrap page-rounded spans, canonical 48-bit
    VA halves, low PA range, W^X, VA and `p_paddr` page disjointness, file-backed `PF_R|PF_X` entry, 61-bit
    fixnum safety of every limb intermediate, and boxed `AVal` root to typed root correspondence) with
    positive 1/2/3-load low/high-half x86-64 and AArch64 kernel witnesses; 196/196 mutants
    killed).
  - `verify-png-checked` pins Lean 4.36.0 and verifies zero-drift mechanical `alien-lean` extraction (53/53
    typed roots, `0` `AValModel`, `0` `eval*_eq`), Init-only proofs, and target-pinned real-production
    source mutants + 500,000-iteration differential/property fuzzing (`0` violations) for
    [`lib/checked_media_mods/png_checked.aln`](../lib/checked_media_mods/png_checked.aln) (53 roots, 30 public / 45 total theorems separating 19
    universal theorems + 2 extracted `*_spec` termination theorems + 8 `*_aval_bridge` theorems for IEEE 802.3 CRC-32, `flags`
    `0..31`/CRC policy, 61-bit/BE32 safety, undersized/reused meta hygiene, 8-byte PNG signature, chunk
    framing/ASCII alpha type/RFC 2083 s3.3 reserved bit/truncation, exhaustive RFC 2083
    `(color_type, bit_depth)` matrix and overflow-free non-interlaced + universal exact 7-pass RFC 2083
    Adam7 `adam7DecodedBytesSpec` decoded-bytes math, IHDR pixel/decoded-bytes bomb caps + `meta[5]`
    interlace, PLTE/tRNS/IDAT/zero-byte-IDAT/IEND/trailing-byte ordering rules, non-IDAT scanner-state step
    including 1-entry PLTE and sticky `has-trns`, unknown critical chunk and duplicate IHDR rejection,
    ancillary bomb/DoS caps and cap monotonicity, wrapper propagation, and error-unchanged encoder
    destination safety from 1 concrete end-to-end 1x1 RGBA8 `0xAA`-buffer encoder->`png-validate-into`
    witness; 103/103 mutants killed).
  - `verify-tar-checked` and `verify-zip-checked` pin Lean 4.36.0 and verify zero-drift mechanical
    `alien-lean` extraction, Init-only proofs (`0 eval*_eq`; companion `*Proof.lean` files carry `0`
    `AValModel` references while generated `*Extracted.lean` carry `variable [AValModel]` for byte-vector
    builtins), 500,000-iteration differential/property fuzzing, and target-pinned real-production source
    mutant suites for [`lib/checked_mods/tar_checked.aln`](../lib/checked_mods/tar_checked.aln) (94 roots, 63 public / 97 total
    theorems, including 13 `*_aval_bridge` theorems, separating 19 universal proof theorems + 15 extracted `*_spec` termination theorems for
    POSIX.1-1988 `ustar` + POSIX.1-2001 PAX `'x'` flags/meta hygiene, CVE-2007-4559 Tar-Slip and Windows device name path rejection,
    symlink/hardlink & device/FIFO/GNU-typeflag blocking, PAX `'x'` gating + PAX `size` desync/oversize
    `-9`, reused entry-index stale-row clearing including invalid-cap `max-entries > 65536` clearing,
    512-byte header checksum mismatch `-4`, SUID/SGID/sticky `-13`, 61-bit fixnum rounding, and encoder
    error-unchanged destination safety from 16 fixed witness theorems for all 14 error codes `-1..-14`,
    valid archives/symlinks/PAX, and canonical header/EOF encode -> validate -> index round-trips;
    opt-in `FLAG-ALLOW-TRAILING` permits bytes after the 2x512-byte EOF trailer, so callers enabling it must
    ignore or bound bytes past `meta[1]`; 159/159 mutants killed) and
    [`lib/checked_mods/zip_checked.aln`](../lib/checked_mods/zip_checked.aln) (85 roots, 57 public / 104 total theorems,
    including 13 `*_aval_bridge` theorems, separating 22
    universal proof theorems + 10 extracted `*_spec` termination theorems for PKZIP / ZIP64 flags/meta
    hygiene, 61-bit fixnum safety, CVE-2018-1002200 Zip-Slip and Windows device name path rejection, Android APK Janus
    CVE-2017-13156 preamble gating, unconditional fake ZIP64 Locator rejection when `FLAG-ALLOW-ZIP64` is
    clear, STORED `comp == uncomp` & method gating, GPBF & Unix symlink/special-mode gating, CD-vs-LFH
    cross-validation impossibility, `zbsm.zip` overlapping-LFH & overflow-free ratio/cap zip-bomb rejection,
    extra-field TLV & full `[eocd+1 .. end-4]` EOCD-tail/straddling `PK\x05\x06` rejection, IEEE CRC-32
    bounds, wrapper propagation, and encoder error-unchanged destination safety from 12 fixed witness
    theorems for all 14 error codes `-1..-14`, valid ZIP64/Janus/Data-Descriptor archives, single-entry
    inspection, and STORED archive/LFH round-trips; opt-in `FLAG-ALLOW-PREAMBLE` permits unreferenced
    prepended bytes before the first LFH / empty CD, which can allow polyglot/Janus-style payloads if
    enabled on untrusted inputs; 161/161 mutants killed).
  - `verify-gzip-checked` pins Lean 4.36.0 and verifies zero-drift mechanical `alien-lean` extraction (59
    production roots, `0` `AValModel` in companion proof file, `0` `eval*_eq`), Init-only proofs, and
    104/104 target-pinned pairwise-distinct real-production source mutants + 500,000-iteration
    decorrelated independent-oracle fuzzing (`0` violations) for bounded multi-pass `O(n)`
    [`lib/checked_mods/gzip_checked.aln`](../lib/checked_mods/gzip_checked.aln) (39 public / 53 total theorems,
    including 4 `*_aval_bridge` theorems, separating 20 universal
    theorems + 11 extracted `*_spec` termination theorems for `flags` `0..31`/word bounds, undersized/reused
    meta hygiene, invalid-args/magic/CM=8/reserved-FLG/strict-XFL enforcement, FEXTRA XLEN cap and RFC 1952
    s2.3.1.1 subfield TLV bounds incl. reserved `SI2 == 0` `-5`, FNAME control/NUL/cap and `FLAG-SAFE-FNAME`
    C1 `0x80..0x9F`/`:`/`/`/`\`/`..` `-6`, FCOMMENT cap `-7`, FHCRC and algebraic CRC-32/Adler-32 step &
    bounds properties, multi-block stored DEFLATE chain framing (`BTYPE=3`, stored `LEN+NLEN==65535`,
    trailing bytes `-9`) with exact stored Gzip CRC-32/ISIZE and Zlib Adler-32 trailer verification (`-8`),
    overflow-safe decompression-bomb ISIZE/ratio caps `-10`, Zlib CM/CINFO/FCHECK mod-31/FDICT `-11` policy,
    `valid?` positive-rc iff, optional-field and wrapper propagation, and error-unchanged destination safety
    on stored-block Gzip/Zlib encoders from 4 concrete `witness_*` theorems; for compressed Huffman streams
    (`BTYPE in {1, 2}`), the validator is a container-framing precheck (`ISIZE` is advisory modulo `2^32`,
    and exact compressed stream termination, trailing-data detection, trailer checksums, and true output
    caps MUST be enforced by `lib/compressors_mods/deflate.aln`)).
  - `verify-bmp-checked` pins Lean 4.36.0 and verifies zero-drift mechanical `alien-lean` extraction (50/50
    production roots, `0` `AValModel` in the proof module, `0` `eval*_eq`), Init-only proofs,
    500,000-iteration decorrelated fuzzing (`0` violations), and 100/100 target-pinned real-production source mutant kills for
    [`lib/checked_media_mods/bmp_checked.aln`](../lib/checked_media_mods/bmp_checked.aln) (50 roots, 36 public / 90 total theorems separating 18
    universal proof theorems + 6 extracted recursive-loop `*_spec` theorems + 8 `*_aval_bridge` theorems whose termination is checked by
    Lean's `termination_by`/`decreasing_by` for Windows/OS2 BMP + RLE4/RLE8 `bmp-flags-valid?` `0..3`
    bitmask, `0..9`-slot `meta` clearing to `-1` / `>= 10`-slot reuse clearing, `"BM"` magic / `bfSize`
    bounds, `FLAG-STRICT-RESERVED` & `biSize` DIB spoofing, INT_MIN `-2147483648` top-down height negation
    overflow, planes/bpp/compression & `BI_BITFIELDS` contiguous disjoint R/G/B + inline `biSize >= 56`
    alpha masks, palette/`bfOffBits` bounds, 61-bit stride/pixel/decoded-bytes bomb caps, `biSizeImage`
    desync & RLE scan bound, uncompressed truncation & trailing-byte smuggling without
    `FLAG-ALLOW-TRAILING`, RLE8/RLE4 OOB run/EOL/delta/absolute-mode escapes, universal inductive
    index-level active palette bounds & missing EOB, wrapper propagation, and canonical 24-bit BI_RGB
    encoder error-unchanged destination safety from 4 concrete witness theorems; uncompressed indexed
    `BI_RGB` pixel bytes are not scanned here and remain validated by `lib/image_mods/bmp.aln`, and bytes after RLE EOB
    inside `bfSize` are permitted).
  - `verify-xz-checked` pins Lean 4.36.0 and verifies zero-drift mechanical `alien-lean` extraction (61/61
    production roots, `0` `AValModel` in the proof module, `0` `eval*_eq`, `0 sorry`, `0` custom axioms),
    Init-only proofs, 500,000-iteration decorrelated fuzzing (`0` violations), and 100/100 target-pinned
    Lean 4 mutant kills for [`lib/checked_mods/xz_checked.aln`](../lib/checked_mods/xz_checked.aln) (61 roots, 43 public / 113 total
    theorems, including 5 `*_aval_bridge` theorems, separating 19 universal proof theorems + 15 extracted recursive-loop `*_spec` theorems whose
    termination is checked by Lean's `termination_by`/`decreasing_by` for XZ File Format v1.0.4
    `xz-flags-valid?` exact `0..7` bitmask (`1 = FLAG-ALLOW-TRAILING`, `2 = FLAG-REQUIRE-CHECK`,
    `4 = FLAG-FORBID-BCJ` forbidding BCJ `0x04..0x09` only while allowing Delta `0x03`), `0..9`-slot
    `clear-short-meta` clearing to `-1` & `>= 10`-slot reuse clearing, signed 61-bit Alien `i64` cap domain,
    exact IEEE CRC-32 on Stream Header/Block Header/Index/Stream Footer, 2-pass linear `O(n)` forward LZMA2
    chunk-header walk without range decoding (`ctrl`, `lc/lp/pb < 225`, uncompressed cap) + Pass-2 lockstep
    Block-vs-Index record verification, VLI non-minimal & 9-byte overflow rejection, Index/Block
    uncompressed-size & record-count bomb caps, LZMA2 dictionary-size bomb guards up to 4 GiB, BCJ
    `start_offset` alignment per XZ v1.0.4 s5.3.2, Stream Padding corruption & member-1 trailing policy,
    wrapper propagation, and canonical uncompressed-LZMA2 single-block encoder error-unchanged destination
    safety from 4 concrete `witness_*` theorems including `"123456789" -> 0xCBF43926`; ARM64 (XZ Utils
    5.4.0, `0x0A`) and RISC-V (XZ Utils 5.6.0, `0x0B`) filters are intentionally rejected under XZ File
    Format v1.0.4 (`-8`); Lean proves CRC-32 range/step/rejection + the concrete vector while executable
    bit-level CRC-32 parity is checked by `tests/stdlib/checked/xz_checked_test.aln` and `run-mutants.aln --suite xz`;
    full LZMA2 range decompression and CRC-64/SHA-256 payload verification live in
    [`lib/compress/xz.aln`](../lib/compress/xz.aln)).
  - `verify-xaoa-checked` pins Lean 4.36.0 and verifies byte-identical mechanical `alien-lean` extraction of all 30 pure roots from [`tools/xao_linker/xa_xao_checked.aln`](../tools/xao_linker/xa_xao_checked.aln) into [`bench/verify/xaoa_checked_proof.lean`](../bench/verify/xaoa_checked_proof.lean) (29 public / 34 total Init-only theorems covering the 124-byte / 28-section `XAOA` header, zeroed relocation slots 11/12 with opaque preserved slots 13..24, inductive contiguous `fspan`/`dspan`/Section-27 `xis_use` partitions with honoured alignment, `.text`-only executable targets with four-byte alignment on AArch64, and strictly half-open `XREL2` framing; `0 sorry`, 100% `#print axioms`-audited, plus a 10-mutant real-production kill gate).
  - `verify-gif-checked` pins Lean 4.36.0 and verifies zero-drift mechanical `alien-lean` extraction (45/45
    typed roots, `0 eval*_eq`; companion `*Proof.lean` carries `0` `AValModel` references while generated
    `*Extracted.lean` carries `variable [AValModel]` for byte-vector builtins), Init-only proofs,
    500,000-iteration decorrelated differential/property fuzzing (`0` violations), and 100/100 target-pinned
    real-production source mutant kills for
    [`lib/checked_media_mods/gif_checked.aln`](../lib/checked_media_mods/gif_checked.aln) (45 roots, 32 public / 43 total theorems separating 20
    universal proof theorems + 5 extracted `*_spec` termination theorems + 4 `*_aval_bridge` theorems for `flags` `0..31`, color-table
    entries, bounds/LE16/div-pos, undersized `< 10`-slot meta clearing & reused meta hygiene, invalid args,
    `GIF87a`/`GIF89a` magic header, LSD dims/bg and logical-screen canvas pixel caps `-3`/`-9` guarding
    against CVE-2021-40633 GIFLIB #157 oversized logical-screen early allocation OOM when `gif_checked` runs
    before decode, GCT/LCT truncation, unknown introducer/EOF truncation, Image Descriptor
    rect/interlace/color-table rules, dangling GCE before `0x3B`/zero-frame/trailing-bytes, LZW
    `min_code_size` framing hardening `2..8` & empty-stream/sub-block/`max-lzw-bytes` caps `-8`/`-11`,
    frame-count/total-pixels bombs, extension policy/GCE `sb-count`/App/PlainText/sub-block storm,
    `gif-valid?` wrapper equivalence, error-unchanged destination safety on `gif-encode-1x1-into` and
    `gif-encode-rect-into`, and block-scanner error propagation from 3 concrete end-to-end `witness_*`
    theorems for 1x1 encode->validate round-trip, rectangular LZW encode->validate round-trip, and valid
    GIF89a with GCE/Comment/App extensions; validates framing, `min_code_size`, sub-block bounds, and
    canvas/pixel/LZW caps while LZW decompression and decoded palette-index bounds remain the downstream
    decoder's responsibility in [`lib/image_mods/gif.aln`](../lib/image_mods/gif.aln); opt-in `FLAG-ALLOW-TRAILING` permits bytes
    past `0x3B` trailer).
  - `verify-wav-checked` pins Lean 4.36.0 and verifies zero-drift mechanical `alien-lean` extraction (41/41
    typed roots; companion `*Proof.lean` carries `0` `AValModel` and `0 eval*_eq`, while generated
    `*Extracted.lean` carries `variable [AValModel]` for byte-vector builtins), Init-only proofs,
    500,000-iteration decorrelated differential/property fuzzing (`0` violations), and 100/100 target-pinned
    real-production source mutant kills for
    [`lib/checked_media_mods/wav_checked.aln`](../lib/checked_media_mods/wav_checked.aln) (41 roots, 28 public / 75 total theorems separating 18
    universal proof theorems + 3 extracted `*_spec` termination theorems + 3 `*_aval_bridge` theorems for RIFF/WAVE header,
    `wav-flags-valid?` `0..31`, undersized `0..9`-slot clearing & dirty reused-meta hygiene, RIFF/chunk
    truncation & odd-size pad smuggling including `FLAG-ALLOW-UNPADDED-EOF` = `2` for Python `wave`-style
    unpadded odd-length EOF chunks, chunk-storm DoS caps, duplicate/missing/reordered `fmt`/`data` chunks,
    bits-per-sample & `WAVE_FORMAT_EXTENSIBLE` GUID/subformat/valid-bits validation,
    PCM/IEEE-Float/Extensible format rules, `block_align`/`byte_rate` arithmetic mismatch & frame/byte bomb
    DoS caps, strict vs opt-in auxiliary chunk skip, trailing-byte smuggling, error-slot clearing,
    `wav-valid?`, and error-unchanged PCM16 LE encoder destination safety from 4 concrete witness theorems
    for PCM16 encode -> validate round-trip, IEEE-Float32, Extensible PCM GUID, and odd-`JUNK` pad
    acceptance).
  - `verify-webp-checked` pins Lean 4.36.0 and verifies zero-drift mechanical `alien-lean` extraction (39/39
    typed roots; companion `*Proof.lean` carries `0` `AValModel` and `0 eval*_eq`, while generated
    `*Extracted.lean` carries `variable [AValModel]` for byte-vector builtins), Init-only proofs,
    500,000-iteration decorrelated differential/property fuzzing (`0` violations), and `101/101`
    target-pinned Lean 4 kills across `23/23` public theorems via
    [`webp mutants`](../bench/verify/webp_checked/mutants.sexp) for
    [`lib/checked_media_mods/webp_checked.aln`](../lib/checked_media_mods/webp_checked.aln) (39 roots, 30 public / 81 total theorems separating 19
    universal proof theorems + 3 extracted recursive-loop `*_spec` theorems + 4 `*_aval_bridge` theorems with Lean
    `termination_by`/`decreasing_by` termination checks for `webp-flags-valid?` `0..31`, undersized
    `0..9`-slot `meta` clearing & dirty reused-meta hygiene, RIFF/WEBP header including RFC 9649 s2.1
    `riff_size <= 2^32 - 10`, chunk framing/odd-size pad/unknown FourCC, chunk-storm DoS caps, `VP8 `/`VP8L`
    bitstream headers, simple container trailing/extra chunks, `VP8X`
    header/reserved-bits/`w * h <= 2^32 - 1`/policy/stricter canonical `webp_checked` immediate
    `ALPH -> VP8 ` adjacency (rejecting interleaved `EXIF`/`XMP ` with `-7`; RFC 9649 s2.7 requires relative
    reconstruction chunk order and allows metadata out of order)/alpha-flag reconciliation (rejecting nested
    `ALPH` or `VP8L(alpha_is_used=1)` when `VP8X` alpha=0 and requiring `ALPH` before still `VP8 ` when
    `VP8X` alpha=1), `ANIM`/`ALPH` (including non-empty compressed `comp == 1` payload `sz >= 2`)/`ANMF`
    canvas containment, unconditional `-8` rejection of known top-level FourCCs inside `ANMF`, & nested
    bitstream rules, overflow-free bomb caps, error-slot hygiene, `webp-valid?`, and error-unchanged
    canonical 1x1 VP8L RGBA encoder destination safety from 4 concrete `witness_*` theorems for 1x1 VP8L
    encode -> validate round-trip, simple `VP8 `, `VP8X` still `ALPH`+`VP8 `, and `VP8X` animated
    `ANIM`+`ANMF`+`VP8L`; validates container framing, headers, containment, and caps while full VP8
    boolean/DCT and VP8L Huffman/LZ77 entropy decoding remain in [`lib/webp_mods/webp.aln`](../lib/webp_mods/webp.aln)).
  - `verify-zstd-checked` pins Lean 4.36.0 and verifies zero-drift mechanical `alien-lean` extraction (46/46
    typed roots; companion `*Proof.lean` carries `0` `AValModel` and `0 eval*_eq`, while generated
    `*Extracted.lean` carries `variable [AValModel]` for byte-vector builtins), Init-only proofs,
    500,000-iteration decorrelated differential/property fuzzing (`0` violations), and catalog-ID /
    public-theorem-target / pinned Lean 4 proof kill verification (`100/100` real-production source
    mutants KILLED via [`zstd mutants`](../bench/verify/zstd_checked/mutants.sexp);
    exported-API non-equivalence and `101/101` pairwise-distinct signatures were verified via an independent
    empirical audit) for [`lib/checked_mods/zstd_checked.aln`](../lib/checked_mods/zstd_checked.aln) (46 roots, 30 public / 74 total
    theorems, including 3 `*_aval_bridge` theorems, separating 18 universal proof theorems + 5 extracted recursive-loop `*_spec` spec theorems with
    termination checked by Lean `termination_by`/`decreasing_by` for `zstd-flags-valid?` `0..15` bits
    `0..3`, undersized `0..9`-slot clearing & dirty reused 10-slot metadata overwrite hygiene,
    Zstd/skippable magic, FHD reserved bit 3 & header truncation, RFC 8878 `Window_Descriptor` formula,
    window-bomb / local reference-decoder `windowLog 31` 3.75 GiB (`4,026,531,840`) policy ceiling [RFC 8878
    s3.1.1.1.2 represents up to `3.75 TiB` at `wd = 0xFF`] & `FLAG-FORBID-DICT`, 1/2/4/8-byte FCS `+256`
    offset & 61-bit overflow/cap, block-chain
    framing/`Block_Type != 3`/`Block_Size <= min(Window_Size, 131072)`/`max-blocks` DoS/missing
    `Last_Block`, Raw/RLE decoded-byte FCS/cap including mixed Raw/RLE + Compressed `raw_rle > fcs`
    rejection & 4-byte checksum trailer & trailing-byte policy, skippable policy, `FLAG-FORBID-COMPRESSED`,
    `zstd-valid?`, and `<= 4,026,531,840`-aligned error-unchanged Raw-block encoder destination safety from
    4 concrete `witness_*` theorems; validates framing and bomb caps while full FSE/Huffman compressed-block
    entropy decoding and `xxHash64` content-checksum verification remain in
    [`lib/compressors_mods/zstd.aln`](../lib/compressors_mods/zstd.aln)).
  - `verify-lz4-checked` pins Lean 4.36.0 and verifies zero-drift mechanical `alien-lean` extraction (60/60
    typed roots; companion `Lz4CheckedProof.lean` carries `0` `AValModel`, `0 eval*_eq`, `0 sorry`, and `0`
    custom axioms, while generated `Lz4CheckedExtracted.lean` carries `variable [AValModel]` for byte-vector
    builtins), Init-only proofs, and the checked-in
    [`lz4 mutants`](../bench/verify/lz4_checked/mutants.sexp) gate (`100/100` target-pinned
    real-production source mutants KILLED across all `23` `Lz4CheckedProof.lean` public theorems on Lean
    4.36.0 + `500,000` decorrelated fuzz iterations with `0` violations) for linear `O(n)` zero-allocation
    [`lib/checked_mods/lz4_checked.aln`](../lib/checked_mods/lz4_checked.aln) (structural framing in one `O(n)` pass; second `O(n)`
    streaming pass via `xxh-uncomp-chain` when `C.Checksum` is set on uncompressed-only frames;
    linear `O(n)` `xxHash32` + copy in `lz4-encode-uncomp-into`; 60 roots, 40 public / 94 total theorems,
    including 8 `*_aval_bridge` theorems, separating 19 universal proof theorems + 9 extracted `*_spec` termination theorems checked by Lean
    `termination_by`/`decreasing_by` for `lz4-flags-valid?` `0..7` (bits `0..2`), undersized `0..9`-slot
    `clear-short-meta` clearing & dirty reused 10-slot metadata overwrite hygiene on slots `0..9`
    (`len(meta) >= 10` writes `rc < 0` to slot `0` and clears slots `1..9` to `-1`; 12-slot untouched slots
    `10..11` are regression-tested in `tests/stdlib/codec/lz4_checked_test.aln`), LZ4 Frame v1.6.4
    magic/FLG/BD/Content_Size/DictID/HC truncation and Content_Size allocation bombs over signed 61-bit
    Alien `i64` caps (`0 .. 2^60 - 1`), `xxHash32` 32-bit range bounds & header/uncompressed content
    checksum mismatch rejection (with executable `xxHash32` parity against `lib/compressors_mods/lz4.aln` and reference
    vectors in `tests/stdlib/codec/lz4_checked_test.aln`), block framing/Block_Checksum/EndMark truncation,
    exact compressed block token/literal/offset/match OOB and end-of-block rules (parses optional 4-byte
    `DictID` headers and rejects compressed back-references reaching into an external dictionary
    (`offset > in-frame decoded history`, `-7`) under default flags, while `lib/compressors_mods/lz4.aln` rejects ANY frame
    with `DictID` set; callers requiring header-level rejection of `DictID` frames matching `lib/compressors_mods/lz4.aln`
    should pass `FLAG-FORBID-DICT` (`-4`)), decoded output/block-count bomb caps (both rejection `>` and
    exact acceptance `<=` boundaries), skippable frame bounds, trailing-byte smuggling, error-slot clearing,
    `lz4-valid?`, and error-unchanged destination safety plus universal `65536` block-split / 64-bit
    `Content_Size` / `>= 16 MiB` `HC` on `lz4-encode-uncomp-into` from 4 concrete `witness_*` theorems;
    full LZ4 decompression and compressed-stream Content_Checksum verification live in
    [`lib/compressors_mods/lz4.aln`](../lib/compressors_mods/lz4.aln)).
  - `verify-flac-checked` pins Lean 4.36.0 and verifies zero-drift mechanical `alien-lean` extraction (52/52
    typed roots; companion `*Proof.lean` carries `0` `AValModel` and `0 eval*_eq`, while generated
    `*Extracted.lean` carries `variable [AValModel]` for byte-vector builtins), Init-only proofs,
    500,000-iteration decorrelated differential/property fuzzing (`0` violations), and 101/101 target-pinned
    real-production source mutants KILLED across 23 proof-module public theorems on Lean 4.36.0 via
    [`flac mutants`](../bench/verify/flac_checked/mutants.sexp) for
    [`lib/checked_media_mods/flac_checked.aln`](../lib/checked_media_mods/flac_checked.aln) (52 roots, 39 public / 95 total theorems separating 19
    universal proof theorems + 11 extracted recursive-loop `*_spec` theorems + 5 `*_aval_bridge` theorems whose termination is checked by
    Lean `termination_by`/`decreasing_by` for `flac-flags-valid?` `0..31` excluding bits `0+1` together,
    undersized `< 10`-slot `meta` clearing slots `0..len-1` to `-1` & `>= 10`-slot dirty reused-`meta`
    overwriting slots `0..9` while leaving slots `>= 10` untouched, `"fLaC"` magic & `< 42 B` truncation,
    mandatory first 34-byte & non-duplicate `STREAMINFO`, `STREAMINFO` field bounds, metadata block framing
    / zero `PADDING` / bitwise-OR `flags_seen` & storm DoS, singleton `SEEKTABLE`, singleton
    `VORBIS_COMMENT` with trailing-byte rejection, `PICTURE` with trailing-byte rejection, `CUESHEET`
    (`396`-byte header, `num_tracks >= 1`, per-track 36B + `12*nidx`B bounds without validating
    CD-DA/ISRC/index-point contents or rejecting trailing bytes after the track table) / `APPLICATION` &
    `FLAG-METADATA-ONLY`, first audio frame structural guards (`coded_num == 0`, non-zero extended sample
    rate, `frame_bs <= STREAMINFO.max_block_size`), first audio frame sync header (32-bit `bp_code == 7`
    accepted per RFC 9639 Table 17) & exact CRC-8, CRC-8/CRC-16 step & range, buffer-bounded loop fuel
    (`max-meta-blocks` up to `2^60 - 1` never overflows 61-bit fixnums), error-slot clearing, `flac-valid?`,
    and error-unchanged canonical silent encoder destination safety from 4 concrete witness theorems;
    validates framing, metadata chain & first frame sync header/CRC-8 while
    [`lib/sound_mods/flac.aln`](../lib/sound_mods/flac.aln) handles full multi-frame LPC/Rice decoding, MD5, and per-frame CRC-16;
    rejecting `sample_rate == 0` / `frame_samples == 0` are strict audio-only policies beyond RFC 9639).
  - `verify-jpeg-checked` pins Lean 4.36.0 and verifies zero-drift mechanical `alien-lean` extraction (73/73
    typed roots; companion `*Proof.lean` carries `0` `AValModel` and `0 eval*_eq`, while generated
    `*Extracted.lean` carries `variable [AValModel]` for byte-vector builtins), Init-only proofs, `500,000`
    decorrelated fuzz (`0` violations) across baseline, progressive `SOF2` (`0x10` EOBRUN + DC/AC
    refinement), and 12-bit `SOF2` seeds, and `117/117` target-pinned real-production source mutants
    KILLED across `26/26` public proof theorems on Lean 4.36.0 via
    [`jpeg mutants`](../bench/verify/jpeg_checked/mutants.sexp) for
    [`lib/checked_media_mods/jpeg_checked.aln`](../lib/checked_media_mods/jpeg_checked.aln) (73 roots, 50 public / 97 total theorems separating 14
    universal proof theorems + 12 extracted `*_spec` termination theorems + 12 `*_aval_bridge` theorems from 12 concrete end-to-end
    witness theorems). Scope: progressive DC successive-approximation bitplanes (`Ah == prev_Al`,
    `Al == Ah - 1`) are tracked per component, while progressive AC initial-before-refinement is tracked per
    component (not per individual coefficient `1..63`, keeping zero-alloc O(1) framing state).
  - `verify-bzip2-checked` pins Lean 4.36.0 and verifies zero-drift mechanical `alien-lean` extraction (42/42 typed roots; companion `*Proof.lean` carries `0` `AValModel`, `0 eval*_eq`, `0 sorry`, and `0` custom axioms, while generated `*Extracted.lean` carries `variable [AValModel]` for byte-vector builtins), Init-only proofs (`Bzip2CheckedProof.lean`: 24 public / 51 total theorems; `Bzip2CheckedExtracted.lean`: 15 public / 15 total theorems, including 9 `*_spec` termination theorems and 6 `*_aval_bridge` theorems; 39 public / 66 total combined), and the checked-in [`bzip2 mutants`](../bench/verify/bzip2_checked/mutants.sexp) gate (`100/100` target-pinned real-production source mutants KILLED across all `24/24` `Bzip2CheckedProof.lean` public theorems on Lean 4.36.0 + `500,000` decorrelated fuzz iterations with `0` violations) for pure zero-allocation [`lib/checked_mods/bzip2_checked.aln`](../lib/checked_mods/bzip2_checked.aln) (42 roots separating 19 universal proof theorems + 9 extracted `*_spec` termination theorems for `bzip2-flags-valid?` `0..7` (bits `0..2`), `bzip2-has-magic?` 3-byte `"BZh"` prefix + minimum 14-byte span (with block-size level `'1'..'9'` and `max-level` validated separately in `bzip2-validate-into` returning `-3`), exact MSB-first big-endian CRC-32 (`poly 0x04C11DB7`), undersized `0..9`-slot `clear-short-meta` clearing & dirty reused 10-slot metadata overwrite hygiene, empty-stream EOS trailer + combined CRC + trailing-byte policy, first-block BWT `origPtr < level * 100,000` + `blockRandomised` policy + Huffman symbol-map/selector/delta framing (`nSelectors <= 18002` enforces the canonical `BZ_MAX_SELECTORS` ceiling matching `lib/compress/bzip2_decode.aln`, stricter than `bzip2 1.0.8`, which tolerates `18003..32767` by clamping extra selectors) + `-9` minimum 10-byte EOS trailer headroom after the first-block header and `max-buf-bytes` cap (without scanning compressed bitstream payloads to locate EOS in non-empty streams), and error-unchanged canonical 14-byte empty-stream encoder round-trip from 5 concrete `witness_*` theorems; full Huffman/MTF/inverse-BWT/RLE decompression lives in [`lib/compress/bzip2.aln`](../lib/compress/bzip2.aln)).
  - `verify-ttf-checked` pins Lean 4.36.0 and verifies zero-drift mechanical `alien-lean` extraction (69/69
    typed roots; companion `*Proof.lean` carries `0` `AValModel`, `0` `eval*_eq`, `0 sorry`, and `0` custom
    axioms, while generated `*Extracted.lean` carries `variable [AValModel]` for byte-vector builtins),
    Init-only proofs, 500,000-iteration decorrelated differential/property fuzzing (`0` violations), and
    `100/100` target-pinned Lean 4 real-production source mutant kills across all `24/24` public proof
    theorems via [`ttf mutants`](../bench/verify/ttf_checked/mutants.sexp) for
    [`lib/checked_media_mods/ttf_checked.aln`](../lib/checked_media_mods/ttf_checked.aln) (69 roots, 42 public / 127 total theorems separating 20
    universal proof theorems + 15 extracted `*_spec` theorems + 3 `*_aval_bridge` theorems with Lean `termination_by`/`decreasing_by`
    termination checks for `ttf-flags-valid?` exact bitmask `0..31`, `0..9`-slot `clear-short-meta` &
    reused-meta hygiene, SFNT offset-table & OTTO policy, `max-cmap-subtables <= 64`, ascending unique table
    directories with `FLAG-STRICT-ALIGN` 4B-padded bounds/0x00 physical pad bytes/4B-padded overlap, missing
    core tables, exact `head.len == 54` checks, `maxp`/`hhea`/`hmtx` metric desync & glyph-count bombs,
    exact `loca.len == need` & `loca`/`glyf` out-of-bounds/non-monotonic glyph offset attacks, `cmap` Format
    0/2/4/6/8/10/12/13/14 bounds validation including Format 2 `subHeaderKeys`/subheader/`glyphIndexArray`
    bounds, Format 4 strictly non-overlapping `prev_end < startCode` segments, Format 14 UVS header/count
    spans strictly after the selector records (`>= 10 + 11 * nvsr`), `cmap-sub-seen?` shared-subtable offset
    deduplication, and cumulative non-deduplicated declared subtable byte budget `<= clen - cdir`, OpenType
    per-table & whole-font `0xB1B0AFBA` checksum verification over the full supplied span `[pos..end)`,
    trailing-byte rejection, error-slot clearing, `ttf-valid?`, binary search, and error-unchanged minimal
    7-table TrueType framing fixture encoder destination safety from 4 concrete `witness_*` theorems;
    validates table-directory, core SFNT table headers/bounds, `loca` monotonicity, `cmap` subtable bounds,
    & optional OpenType checksums while glyph outline rasterization and shaping live in
    [`lib/graphics_mods/ttf.aln`](../lib/graphics_mods/ttf.aln); `ttf-encode-minimal-into` omits the OpenType-required tables `name`,
    `post`, and `OS/2`, with `maxp.maxZones = 0`).
  - `verify-pe-checked` pins Lean 4.36.0 and verifies zero-drift mechanical `alien-lean` extraction (57/57 typed roots; companion `*Proof.lean` carries `0` `AValModel`, `0 eval*_eq`, `0 sorry`, and `0` custom axioms, while generated `*Extracted.lean` carries `variable [AValModel]` for byte-vector builtins), Init-only proofs (`PeCheckedProof.lean`: 28 public / 89 total theorems; `PeCheckedExtracted.lean`: 15 public / 15 total theorems, including 9 `*_spec` termination theorems and 6 `*_aval_bridge` theorems; 43 public / 104 total combined), and the checked-in [`pe mutants`](../bench/verify/pe_checked/mutants.sexp) gate (`100/100` target-pinned real-production source mutants KILLED across all `28/28` `PeCheckedProof.lean` public theorems on Lean 4.36.0 + `500,000` decorrelated fuzz iterations with `0` violations across `22/22` branch buckets) for pure zero-allocation [`lib/checked_mods/pe_checked.aln`](../lib/checked_mods/pe_checked.aln) (57 roots separating 22 universal proof theorems + 9 extracted `*_spec` termination theorems for `pe-flags-valid?` `0..15` (bits `0..3`: `1=FLAG-REQUIRE-PE32PLUS`, `2=FLAG-FORBID-WX`, `4=FLAG-REQUIRE-NX-ASLR`, `8=FLAG-FORBID-OVERLAY`), `pe-has-magic?` DOS `"MZ"` + `e_lfanew` + `"PE\0\0"` framing, undersized `0..9`-slot `clear-short-meta` clearing & dirty reused 10-slot metadata overwrite hygiene, COFF File Header & PE32 (`0x10B`) / PE32+ (`0x20B`) Optional Header power-of-2 alignment and image/header/entry caps, Section Table bounds (`SizeOfRawData % FileAlignment == 0`, `PointerToRawData == VirtualAddress` when `SectionAlignment < 4096`) + virtual/raw pairwise non-overlap (`-10`), Data Directory non-zero RVA bounds (`d != 4`) vs Certificate Table (`d == 4`) `align8(max_sec_raw_end)` contiguity + zero-pad + exact 8-byte-aligned `WIN_CERTIFICATE` framing (`-7`), W^X header policy including rejecting `SectionAlignment < 4096` (`-8`; note `FLAG-FORBID-WX` without `FLAG-REQUIRE-NX-ASLR` on PE32 does not enforce DEP), NX+ASLR header policy including rejecting COFF `IMAGE_FILE_RELOCS_STRIPPED` (`-9`), trailing overlay policy (`-11`), and error-unchanged canonical minimal PE32+ encoder round-trip (`-12`) from 6 concrete `witness_*` theorems; [`lib/binary_mods/pe.aln`](../lib/binary_mods/pe.aln) parses imports, exports, and COFF symbols, not relocation or resource directory payloads).
  - `verify-snappy-checked` pins Lean 4.36.0 and verifies zero-drift mechanical `alien-lean` extraction (47/47 typed roots; companion `*Proof.lean` carries `0` `AValModel`, `0` `eval*_eq`, `0 sorry`, and `0` custom axioms, while generated `*Extracted.lean` carries `variable [AValModel]` for byte-vector builtins), Init-only proofs (`SnappyCheckedProof.lean`: 25 public / 77 total theorems; `SnappyCheckedExtracted.lean`: 12 public / 12 total theorems, including 7 `*_spec` termination theorems and 5 `*_aval_bridge` theorems; 37 public / 89 total combined), and the checked-in [`snappy mutants`](../bench/verify/snappy_checked/mutants.sexp) gate (`100/100` target-pinned real-production source mutants KILLED across all `25/25` `SnappyCheckedProof.lean` public theorems on Lean 4.36.0 + `500,000` decorrelated fuzz iterations with `0` violations and `35/35` scenario buckets hit) for pure zero-allocation [`lib/checked_mods/snappy_checked.aln`](../lib/checked_mods/snappy_checked.aln) (47 roots separating 20 universal proof theorems + 7 extracted `*_spec` termination theorems for `snappy-flags-valid?` `0..15`, `sNaPpY` Stream Identifier magic, optional masked Castagnoli CRC-32C `0x82F63B78` on uncompressed chunks when `FLAG-VERIFY-UNCOMP-CRC` (`2`) is passed (default `flags = 0` performs structural validation only), 10-slot metadata clearing/hygiene, raw block u32 LEB128 varint/literal/copy bounds & exact output length, framed `0x00` (up to 24-bit wire max `16,777,211` B compressed + 4 B CRC, `<= 65536` B uncompressed) / `0x01` / `0x80..0xFE` / `0xFF` chunk policy & decompression-bomb caps, and error-unchanged canonical uncompressed framing encoder round-trips from 5 concrete `witness_*` theorems; [`lib/compress/snappy.aln`](../lib/compress/snappy.aln) is raw-block only and compressed-chunk (`0x00`) masked CRC-32C is not verified anywhere in `lib/`, so callers must bounded-decode compressed payloads with [`lib/compress/snappy.aln`](../lib/compress/snappy.aln) and compare `snappy-mask-crc32c` themselves).
  - `verify-macho-checked` pins Lean 4.36.0 and verifies zero-drift mechanical `alien-lean` extraction (60/60 typed roots; companion `MachoCheckedProof.lean` carries `0` `AValModel`, `0 eval*_eq`, `0 sorry`, and `0` custom axioms, while generated `MachoCheckedExtracted.lean` carries `variable [AValModel]` for byte-vector builtins), Init-only proofs (`MachoCheckedProof.lean`: 27 public / 110 total theorems; `MachoCheckedExtracted.lean`: 17 public / 17 total theorems, including 8 `*_spec` termination theorems and 9 `*_aval_bridge` theorems; 44 public / 127 total combined), and the checked-in [`macho mutants`](../bench/verify/macho_checked/mutants.sexp) gate (`100/100` target-pinned real-production source mutants KILLED across all `27/27` `MachoCheckedProof.lean` public theorems on Lean 4.36.0 + `500,000` decorrelated property fuzz iterations with `0` violations across `16/16` outcome buckets) for pure zero-allocation single-pass `O(ncmds)` [`lib/checked_mods/macho_checked.aln`](../lib/checked_mods/macho_checked.aln) (60 roots separating 22 universal proof theorems + 8 extracted `*_spec` termination theorems for `macho-flags-valid?` `0..15`, `macho-has-magic?`, undersized `< 10`-slot `clear-short-meta` clearing & dirty reused 10-slot error overwrite hygiene, Mach-O 64 LE/BE headers, Universal Fat 32-bit `0xCAFEBABE` arch tables, pairwise slice non-overlap, outer-vs-inner `(cputype, cpusubtype)` consistency & arch uniqueness, load command framing, `LC_SEGMENT_64` (`filesize <= vmsize`, 61-bit overflow, prot), `section_64` VM containment + file bounds exempting `S_ZEROFILL`/`S_GB_ZEROFILL`/`S_THREAD_LOCAL_ZEROFILL`, single-pass `O(ncmds)` monotonic VM & file segment non-overlap (`-10`) and direct inductive watermark-recurrence non-overlap over extracted `scan_cmds_loop_typed`, 32-bit `LC_SEGMENT` rejection (`-6`), W^X (note: standard `MH_OBJECT` `.o` files set `maxprot = 7` so they pass `flags = 13` and reject `-8` under `FLAG-FORBID-WX`) and `MH_PIE` policies, auxiliary `LC_SYMTAB`/linkedit (including `LC_DYLIB_CODE_SIGN_DRS` `0x2B`)/`LC_MAIN` (`entryoff >= 32 + sizeofcmds`)/`LC_DYLD_INFO`/`LC_UUID` commands, duplicate `LC_SYMTAB`/`LC_MAIN` & `LC_UNIXTHREAD + LC_MAIN` conflict rejection, and error-unchanged minimal canonical Mach-O 64 encoder from 5 concrete `witness_*` theorems; [`lib/binary_mods/macho.aln`](../lib/binary_mods/macho.aln) supports `FAT_MAGIC_64` tables and symbol/dylib parsing, while thin 32-bit Mach-O (`MH_MAGIC`), dyld-opcode execution, and cryptographic code-signature verification are out of scope).
  - `verify-sqlite-checked` pins Lean 4.36.0 and verifies zero-drift mechanical `alien-lean` extraction (45/45 typed roots; companion `*Proof.lean` carries `0` `AValModel`, `0` `eval*_eq`, `0 sorry`, and `0` custom axioms, while generated `*Extracted.lean` carries `variable [AValModel]` for byte-vector builtins), Init-only proofs (`SqliteCheckedProof.lean`: 24 public / 83 total theorems; `SqliteCheckedExtracted.lean`: 11 public / 11 total, including 9 `*_spec` termination theorems checked by Lean `termination_by`/`decreasing_by` and 2 `AlienNative` bridges; 35 public / 94 total combined), and the checked-in [`sqlite mutants`](../bench/verify/sqlite_checked/mutants.sexp) gate (`100/100` target-pinned real-production source mutants KILLED across all `24/24` `SqliteCheckedProof.lean` public theorems on Lean 4.36.0 + `500,000` decorrelated fuzz iterations across `27/27` scenario buckets + `8/8` page sizes with `0` violations) for pure zero-allocation [`lib/checked_mods/sqlite_checked.aln`](../lib/checked_mods/sqlite_checked.aln) (45 roots separating 23 universal proof theorems + 9 extracted `*_spec` termination theorems from 1 concrete witness theorem; validates the 100-byte SQLite3 database header, power-of-2 page sizes `512..65536`, usable size, write/read format versions, SQLite spec 1.3.4 in-header `db_size` validity rule, reserved/freelist/page-count bounds, Page-1 B-tree header with interior `rmost` in `2..pages`, Page-1 freeblock chain monotonicity/gap `>= 4`/cycle-freedom (header range validation runs first: out-of-range `first_fb` returns `-7` regardless of `cell_count`, while an in-range non-zero `first_fb` on empty Page-1 `cell_count == 0` returns `-9`), cell-pointer bounds `[ccs, usable - 4]`, and `O(usable + cells)` linear-time cell-start-offset vs freeblock-interval non-overlap using a caller-reusable 65,536-bit scratch bitmap in `meta[10..2058)` (averaging `~0.30-0.67 ms/call` on worst-case 64 KiB Page-1 validation, `> 1,500x` faster than quadratic scan, with `0 B` steady-state GC delta on reuse [does not check duplicate cell pointers, cell body overlap, or fragmented byte sum accuracy]), plus canonical 1-page empty SQLite3 encoder round-trip and destination-unchanged error safety; interior/non-root pages `2..N`, overflow page chains, SQLite WAL files, schema SQL parsing, and query execution live in [`lib/store/sqlite.aln`](../lib/store/sqlite.aln) / `lib/db/`).
  - `verify-ogg-checked` pins Lean 4.36.0 and verifies zero-drift mechanical `alien-lean --typed` extraction (47/47 typed roots; companion `*Proof.lean` carries `0` `AValModel`, `0 eval*_eq`, `0 sorry`, and `0` custom axioms, while generated `*Extracted.lean` carries `variable [AValModel]` for byte-vector builtins), Init-only proofs (`OggCheckedProof.lean`: 24 public / 74 total theorems; `OggCheckedExtracted.lean`: 15 public / 15 total theorems comprising 6 `*_spec` termination theorems checked by Lean `termination_by`/`decreasing_by` + 9 `*_aval_bridge` typed-to-`AVal` bridge theorems; 39 public / 89 total combined), and the checked-in [`test-ogg-mutants.aln`](../bench/verify/ogg_checked/test-ogg-mutants.aln) gate (`100/100` target-pinned real-production semantic mutants KILLED by a kernel refutation of the theorem statement for a concrete input across all `24/24` `OggCheckedProof.lean` public theorems on Lean 4.36.0 + `500,000` decorrelated fuzz iterations with `0` violations) for pure zero-allocation [`lib/checked_media_mods/ogg_checked.aln`](../lib/checked_media_mods/ogg_checked.aln) (47 roots separating 19 universal proof theorems + 6 extracted `*_spec` termination theorems + 9 `*_aval_bridge` theorems for `ogg-flags-valid?` `0..15` (bits `0..3`), `ogg-has-magic?` `"OggS"` + minimum 27-byte span, Ogg MSB-first unreflected CRC-32 `0x04C11DB7` with zeroed checksum bytes `22..25`, undersized `0..9`-slot `clear-short-meta` clearing & dirty reused 10-slot metadata overwrite hygiene, version 0 / header-type / truncation / page-and-body caps / CRC-32 validation, BOS/EOS/page-seqno/lacing-continuation/EOS-255/zero-segment transitions, RFC 3533 section 6 nonempty packet-less `-1` granule requirement, signed 64-bit granule-position monotonicity under single-stream mode (without `OGG-FLAG-SINGLE-STREAM`, validation enforces RFC 3533 per-page framing, Ogg CRC-32, and aggregate `bos_count`/`eos_count`; per-serial lifecycle, sequence continuity, cross-page `open_pkt` continuation consistency, and granule monotonicity apply strictly under `OGG-FLAG-SINGLE-STREAM`), trailing-byte policy, and error-unchanged canonical single-page encoder round-trip with byte-for-byte payload identity at arbitrary `src_off`/`wp` from 5 concrete `witness_*` theorems; single-logical-stream mapping-family-0 Ogg Opus mux/demux lives in [`lib/audio_rt/opus_mods/opus_ogg.aln`](../lib/audio_rt/opus_mods/opus_ogg.aln) and raw FLAC framing lives in [`lib/checked_media_mods/flac_checked.aln`](../lib/checked_media_mods/flac_checked.aln)).
  - `verify-mp4-checked` pins Lean 4.36.0 and verifies zero-drift mechanical `alien-lean --typed` extraction (75/75 typed roots; companion `*Proof.lean` carries `0` `AValModel`, `0 eval*_eq`, `0 sorry`, and `0` custom axioms, while generated `*Extracted.lean` carries `variable [AValModel]` for byte-vector builtins), Init-only proofs (`Mp4CheckedProof.lean`: 24 public / 60 total theorems; `Mp4CheckedExtracted.lean`: 25 public / 25 total theorems = 15 `*_spec` termination theorems checked by Lean `termination_by`/`decreasing_by` + 10 `*_aval_bridge` theorems; 49 public / 85 total combined), and the checked-in [`test-mp4-mutants.aln`](../bench/verify/mp4_checked/test-mp4-mutants.aln) gate (`100/100` target-pinned real-production semantic mutants KILLED by a kernel refutation of the theorem statement for a concrete input across all `24/24` `Mp4CheckedProof.lean` public theorems on Lean 4.36.0 + `500,000` decorrelated property fuzz iterations with `0` violations across `31/31` scenario buckets) for pure zero-allocation [`lib/checked_media_mods/mp4_checked.aln`](../lib/checked_media_mods/mp4_checked.aln) (75 roots validating ISO/IEC 14496-12 ISO BMFF / MP4 / MOV / fMP4 box-tree framing, flags `0..63` including `REQUIRE-FASTSTART` (`16`) and `REQUIRE-ISOM-BRAND` (`32`, accepting the 10 brands `isom`, `iso2`, `iso5`, `iso6`, `mp41`, `mp42`, `avc1`, `M4V `, `M4A `, `qt  `), 32-bit/64-bit `largesize` & `size == 0`, printable 4CCs, required `mvhd` in `moov` and required `tkhd`+`mdia` in `trak`, `mdhd`/`hdlr` checks, duplicate sample-table rejection (`-9`), `stsc` strictly ascending entry checks, `ctts`/`stz2`/`stsz`/`stts`/`stco`/`co64` bounds tied to `avail`, box count & depth caps, and minimal trackless framing fixture encoder `mp4-encode-min-into` with exact payload byte identity, `next_track_ID == 1`, round-trip, and canary safety; `mp4-valid?` returns valid iff `rc >= 0`, FullBox `version` validation applies to the decoded leaf boxes (`mvhd`, `tkhd`, `mdhd`, `hdlr`, `stco`, `co64`, `stsz`, `stz2`, `stsc`, `stts`, `ctts`) while unparsed boxes such as `tfhd`/`trun` receive box-header framing validation only and FullBox `flags` bits are tolerated/ignored, and elementary audio/video bitstreams, playable muxing, `meta`/`iloc` item tables, and CENC DRM live outside this container framing codec).
  - `verify-pcap-checked` pins Lean 4.36.0 and verifies zero-drift mechanical `alien-lean --typed` extraction (54/54 typed roots; companion `*Proof.lean` carries `0` `AValModel`, `0 eval*_eq`, `0 sorry`, and `0` custom axioms, while generated `*Extracted.lean` carries `variable [AValModel]` for byte-vector builtins), Init-only proofs (`PcapCheckedProof.lean`: 26 public / 81 total theorems; `PcapCheckedExtracted.lean`: 12 public / 12 total combining 5 `*_spec` termination theorems checked by Lean `termination_by`/`decreasing_by` + 7 `*_aval_bridge` theorems; 38 public / 93 total combined), and the checked-in [`test-pcap-mutants.aln`](../bench/verify/pcap_checked/test-pcap-mutants.aln) gate (`100/100` target-pinned real-production semantic mutants KILLED by a kernel refutation of the theorem statement for a concrete input across all `26/26` `PcapCheckedProof.lean` public theorems on Lean 4.36.0 + `500,000` decorrelated property fuzz iterations with `0` violations across `31/31` independent scenario buckets) for pure zero-allocation [`lib/checked_net_mods/pcap_checked.aln`](../lib/checked_net_mods/pcap_checked.aln) (54 roots separating 24 universal proof theorems + 12 extracted theorems -- including explicit EPB `meta[10 + iid]` & SPB `meta[10]` dispatch routing proofs -- from 2 concrete end-to-end witnesses including a 2-IDB distinct-snaplen PCAPNG witness; validator returns `>= 0` end offset or `-1..-11`, encoder preflight returns `-12`; see [Verification & Security](verification-and-security.md#complete-lean-4-verification-inventory) for the full canonical `-1..-12` return-code map and theorem inventory).
  - `verify-net-pkt-checked` pins Lean 4.36.0 and verifies zero-drift mechanical `alien-lean --typed` extraction (51/51 typed roots; companion `*Proof.lean` carries `0` `AValModel`, `0 eval*_eq`, `0 sorry`, and `0` custom axioms, while generated `*Extracted.lean` carries `variable [AValModel]` for byte-vector builtins), Init-only proofs (`NetPktCheckedProof.lean`: 27 public / 85 total theorems; `NetPktCheckedExtracted.lean`: 16 public / 16 total theorems comprising 6 `*_spec` termination theorems checked by Lean `termination_by`/`decreasing_by` + 10 `*_aval_bridge` typed-to-`AVal` bridge theorems; 43 public / 101 total combined), and the checked-in [`test-net-pkt-mutants.aln`](../bench/verify/net_pkt_checked/test-net-pkt-mutants.aln) gate (`102/102` target-pinned real-production semantic mutants KILLED by a kernel refutation of the theorem statement for a concrete input across all `27/27` `NetPktCheckedProof.lean` public theorems on Lean 4.36.0 + `500,000` decorrelated fuzz iterations across `38/38` fail-closed scenario buckets + `10,000`-iteration raw random-byte robustness sweep + independent RFC 1071 checksum oracle with `0` violations) for pure zero-allocation [`lib/checked_net_mods/net_pkt_checked.aln`](../lib/checked_net_mods/net_pkt_checked.aln) (51 roots separating 24 universal proof theorems including end-to-end `net_pkt_validate_into_payload_in_bounds_universal` + 6 extracted `*_spec` termination theorems + 10 `*_aval_bridge` theorems from 3 concrete `witness_*` theorems; validates L2 Ethernet II + up to 2 stacked 802.1Q/802.1ad VLAN tags, L3 IPv4 IHL/total_len/RFC 1071 checksum/TLV options/RFC 791 fragmentation with `MF=1` 8B alignment, header-space-reserving 16-bit reassembly overflow guard, RFC 1858 TCP `frag_off=1` rejection, and first-fragment UDP `ulen >= l4_len`, L3 IPv6 payload_len/RFC 8200 section 4.1 extension-header order and duplicate bitmask, unconditional RFC 5095 RH0 rejection, RFC 8200 section 4.5 Fragment header with immediate opaque stop on `frag_off > 0`, `M=1` 8B alignment, and single-fragment 16-bit overflow guard including the retained unfragmentable extension prefix (checking the full reassembled payload across multiple fragments requires stateful reassembly), and NoNext `59`, and L4 TCP data_offset/strict anti-smuggling flags/bounded TLV options, UDP length framing, and version-matched ICMPv4/ICMPv6 8B header, plus canonical Ethernet II + IPv4 + UDP encoder where `net-pkt-encode-eth-ipv4-udp-size` validates `pay-len` (`0..65507` -> `42 + pay-len`, else `-12`), `net-pkt-encode-eth-ipv4-udp-check` validates all remaining arguments and destination buffer span (`-12` on failure), and `net-pkt-encode-eth-ipv4-udp-into` returns the unchanged `!u8-vec` destination buffer on failure; Ethernet minimum 60 B frame padding/FCS is left to the caller/NIC, padded 60 B frames reject `-10` under `NET-FLAG-HAS-ETH + NET-FLAG-FORBID-TRAILING`, AH/ESP headers pass through as opaque payload, and L4 pseudo-header checksums, stateful IP reassembly, and L7 payloads are outside scope).
  - `verify-rtp-rtcp-checked` (checked codec #44) pins Lean 4.36.0 and verifies zero-drift mechanical `alien-lean --typed` extraction (50/50 typed roots; companion `*Proof.lean` carries `0` `AValModel`, `0 eval*_eq`, `0 sorry`, and `0` custom axioms, while generated `*Extracted.lean` carries `variable [AValModel]` for byte-vector builtins), Init-only proofs (`RtpRtcpCheckedProof.lean`: 27 public / 88 total theorems; `RtpRtcpCheckedExtracted.lean`: 18 public / 18 total combining 9 `*_spec` fuel-bound lemmas (Lean separately checks recursion via `termination_by`/`decreasing_by`) + 9 `*_aval_bridge` theorems; 45 public / 106 total combined), and the checked-in [`test-rtp-rtcp-mutants.aln`](../bench/verify/rtp_rtcp_checked/test-rtp-rtcp-mutants.aln) gate (`100/100` target-pinned non-equivalent real-production semantic mutants KILLED by a kernel refutation of the theorem statement for a concrete input across all `27/27` `RtpRtcpCheckedProof.lean` public theorems on Lean 4.36.0 + `500,000` property fuzz iterations + `10,000` raw random-byte sweep across `32/32` scenario buckets with `0` violations) for pure zero-allocation [`lib/checked_net_mods/rtp_rtcp_checked.aln`](../lib/checked_net_mods/rtp_rtcp_checked.aln) (50 roots separating 23 universal proof theorems -- including universal encoder output/payload/canary safety and universal encoder-to-validator round-trip under non-mux policy -- plus 18 extracted theorems from 4 concrete end-to-end witnesses including a PT=96 round-trip witness; `-into` validators return `!i64-vec` metadata with `meta[0]` = `1` RTP / `2` RTCP or `-1..-11`, scalar `rtp-rtcp-validate` returns `1`/`2`/`-1..-11` (never `0` on success), encoder `rtp-encode-size` (payload length only) and `rtp-encode-check` (fields, span, dst capacity) return `12 + pay-len` or `-12`, and `rtp-encode-into` returns unchanged `!u8-vec` on invalid args or short `dst`; RSI sub-reports, per-BT XR internal payloads, SRTP/SRTCP crypto, and media payload codecs live outside scope; see [Verification & Security](verification-and-security.md#complete-lean-4-verification-inventory) for the full canonical `-1..-12` return-code map, separate RTP vs RTCP metadata layouts, and theorem inventory).
  - `verify-brotli-checked` (checked codec #45) pins Lean 4.36.0 and verifies zero-drift mechanical `alien-lean --typed` extraction (43/43 typed roots; companion `*Proof.lean` carries `0` `AValModel`, `0 eval*_eq`, `0 sorry`, and `0` custom axioms, while generated `*Extracted.lean` carries `variable [AValModel]` for byte-vector builtins), Init-only proofs (`BrotliCheckedProof.lean`: 29 public / 114 total theorems; `BrotliCheckedExtracted.lean`: 12 public / 12 total combining 4 `*_spec` termination theorems checked by Lean `termination_by`/`decreasing_by` + 8 `*_aval_bridge` theorems; 41 public / 126 total combined), and the checked-in [`test-brotli-mutants.aln`](../bench/verify/brotli_checked/test-brotli-mutants.aln) gate (`100/100` target-pinned real-production semantic mutants KILLED by a kernel refutation of the theorem statement for a concrete input across all `29/29` `BrotliCheckedProof.lean` public theorems on Lean 4.36.0 + `500,000` decorrelated property fuzz iterations + `10,000` raw random-byte robustness sweep across `35/35` scenario buckets with `0` violations) for pure zero-allocation [`lib/checked_mods/brotli_checked.aln`](../lib/checked_mods/brotli_checked.aln) (43 roots separating 25 universal proof theorems + 12 extracted theorems from 4 concrete end-to-end witnesses; end-to-end uncompressed/metadata/empty-last RFC 7932 framing returning `rc = 0`, explicit prefix-only status `rc = 1` with `meta[7] = 1, meta[8] = -1, meta[9] = -1` on first compressed meta-block stop, fail-closed `brotli-valid?` (`rc == 0`) vs `brotli-prefix-valid?` (`rc >= 0`), exact WBITS 10..24 table, zero-padding & EOF verification, compressed meta-block header bounds + decompression-bomb `max-uncompressed`, bidirectional `lib/compressors_mods/brotli.aln` interop while full LZ77/Huffman symbol decoding lives downstream in `lib/compressors_mods/brotli.aln`; encoder `-size`/`-check` returns `>= 1` (`1` for empty `0x06`, `>= 5` for non-empty) or `-12` and `-into` returns unchanged `!u8-vec` on failure; see [Verification & Security](verification-and-security.md#complete-lean-4-verification-inventory) for the full canonical return-code map and theorem inventory).
  - `verify-tiff-checked` checks TIFF 6.0 and Exif framing and the baseline LE encoder (checked codec #46).
    Lean 4.36.0 checks 74 mechanically extracted typed roots and 52 public / 140 total theorems in two
    files: nine `*_spec` fuel-bound lemmas, nine bridges, 30 universal properties and four concrete
    witnesses. `make verify-tiff-checked TIFF_MUTANT_JOBS=2` runs the 100 production mutants against
    all 34 public companion theorems and fuzzes 500,000 structured and 10,000 raw inputs.
    See [verification and limits](verification-and-security.md) and the [proof suite](../bench/verify/tiff_checked/).
  - `verify-pdf-checked` checks all 115 extracted roots of [`lib/checked_mods/pdf_checked.aln`](../lib/checked_mods/pdf_checked.aln)
    against `alien-lean --typed` and runs Lean 4.36.0. The 27 fuel-bound lemmas and 8 AVal bridges
    are separate from the recursive definitions' `termination_by`/`decreasing_by` checks.
    `PdfCheckedProof.lean` adds 20 universal contracts and 6 concrete witnesses (including the minimal
    PDF 1.4 round-trip under flags `14`), for 61 public / 88 total theorems across both files.
    The [mutant gate](../bench/verify/pdf_checked/test-pdf-mutants.aln) requires direct errors in the
    pinned proof for 100 mutants covering all 26 public companion theorems and runs 500,000 property
    tests across 21 buckets. Set `PDF_MUTANT_JOBS` to control parallelism (default `2`).
- **`make verify-tv`:** Kernel-checks and `#print axioms`-audits all 8 Init-only Lean 4.36.0 Translation Validation kernel modules under [`bench/verify/tv/`](../bench/verify/tv/) (`TvSemantics`, `TvStage1`, `TvStage2`, `TvWasmDecode`, `TvStage3Wasm`, `TvElfObj`, `TvCompose`, `TvMutantsNeg`; 183 public / 513 total theorems, `0 sorry` (zero skipped proof steps inside Lean), standard axioms only; also run by `make verify` and `make check`; see [Translation Validation](translation-validation.md)).
- **`make verify-acr` / `verify-ml` / `verify-moe` / `verify-diffusion` / `verify-crypto-lean` / `verify-crypto` / `verify-mvc` / `verify-wave6`:**
  - `verify-acr` (`bench/verify/acr/*.lean`, 35 files, 1,914 public / 2,403 total theorems), `verify-ml` (`bench/verify/ml/*.lean`, 19 files, 1,030 public / 1,116 total theorems,
    including `ServingSafetyProofs.lean`, `RecSysProofs.lean`, the extracted RecSys serving,
    static and dynamic DCN-V2 launch helpers (74 public / 80 total theorems plus three generated
    bridges, 17 live training plans with 54 launches, and eight wiring faults), wide DCN-V2 geometry
    and Split-K workspace sizing (58 public / 72 total plus four generated bridges, 30 plans,
    27 scalar faults, 39 wiring faults and 8,192 native/Lean input pairs), fused DLRM training and
    inference launch geometry (84 public / 100 total plus ten generated bridges, 41 plans, 40 refused
    configurations, 45 scalar faults, 110 wiring faults, 21 rejected slices and 8,192 input pairs), FlashAttention
    Session Ranker launch geometry (75 public / 87 total plus one generated bridge, 26 plans, 18 refused
    configurations, 30 scalar faults, 71 wiring faults and 8,192 input pairs), OCP MXFP/CDNA4 contracts
    and their production-fault gates, and `PureAlnGpuProofs.lean` plus pure
    Lean+Alien `pure_aln_gpu_bridge_test.aln`), `verify-moe` (`bench/verify/moe/*.lean`, 4 Init-only Lean
    4.36.0 modules, 113 public / 113 total theorems covering AlienMoE router tie-break/NaN order,
    zero-atomic chunked dispatch bijection, OOB fault safety, and 5-step `__shfl_up_sync` 4-warp `C == 1`
    prefix-scan equivalence, tile/tight-grid/Split-K, `bf16_direct` prefill/decode storage isolation, and
    generation-tagged 2-WG Hopper mbarrier ring parity, and overflow-checked 256B workspace planner + TMA
    descriptor legality; `test-moe` and `bench-moe` build and run [`ext/ml/moe/`](../ext/ml/moe/) GPU
    suites, printing `[SKIP]` when `nvcc` is absent), `verify-diffusion`
    ([`bench/verify/diffusion/DiffusionProofs.lean`](../bench/verify/diffusion/DiffusionProofs.lean) + host
    C-ABI and Pure-Alien diffusion CPU tests; `make check-diffusion` also runs the pure-Alien checkpoint
    manifest suite [`tests/ml/diffusion/verify_manifest_test.aln`](../tests/ml/diffusion/verify_manifest_test.aln),
    the [checkpoint converter](../tests/ml/diffusion/convert_dit_safetensors_test.aln) and
    [synthetic benchmark](../tests/ml/diffusion/bench_h100_synthetic_test.aln) suites, and the Gate B A-B-B-A harness suite
    [`tests/ml/diffusion/bench_abba_test.aln`](../tests/ml/diffusion/bench_abba_test.aln)), and `verify-mvc`
    (`bench/verify/mvc/*.lean` + `bench/verify/privacy/*.lean`, with the extraction check and production fault gate
    [`check-bound-extraction.aln`](../bench/verify/bound/check-bound-extraction.aln), which `verify-dw` also runs).
  - `make verify-crypto-mutants` runs 206 live semantic-mutation controls across all 14 crypto extracted outputs in disposable snapshots (reconciling all 193 registered roots and 1,684 production exports across 24 source files against [`crypto_coverage_manifest.txt`](../bench/verify/crypto/crypto_coverage_manifest.txt)). Each must trigger extraction drift, an attributed proof error in the target theorem or verified bridge dependency, and a kernel-checked counterexample bound to the frozen target statement. The runner also accepts `--require-lean` (it never skips when Lean is missing), `--jobs N` (same as `VERIFY_JOBS=N`, clamped to 1..4) and `--lean PATH`. `--coverage-only`, given alone, only reconciles that manifest (about 3 s, no Lean); `make check-test-hygiene` runs it. An unusable `--lean` or `LEAN_BIN` fails with exit 1 instead of falling back to another Lean.
  - `verify-crypto-lean` (`bench/verify/crypto/*.lean`, 34 crypto files + 2 shared preludes = 36 files with provenance and live mutation checks); `verify-crypto` adds MIR CT-taint audits, the [crypto footgun audit](../tests/crypto/crypto_footgun_audit.aln), strict pure-crypto import checks, and a Web Live binary-size budget.
  - `verify-wave6` checks the AlienWeb + AlienMVC security models in [`bench/verify/web/AlienWebWave6Safety.lean`](../bench/verify/web/AlienWebWave6Safety.lean) (`W6-M1..W6-M7`, fail-closed headline manifest). All run automatically under `make verify`.
  - `make verify-pgwire-checked PGWIRE_MUTANT_JOBS=4` checks [PostgreSQL v3.0 framing](../lib/checked_mods/pgwire_checked.aln).
    It compares 80 typed roots against fresh extraction, audits Lean 4.36.0 proofs, runs 500,000
    structured cases and 10,000 raw inputs, then checks 188 production mutations
    against runtime assertions and all 73 public [companion theorems](../bench/verify/pgwire_checked/PgwireCheckedProof.lean).
    Run `./build/alien-run --lib-dir lib tests/run_pkg_test.aln pgwire_checked` for native,
    AArch64 and Wasm32 conformance. See [policy and scope](verification-and-security.md).
  - `make verify-mqtt-checked MQTT_MUTANT_JOBS=4` checks the [MQTT 3.1.1 and 5.0 codec](../lib/checked_net_mods/mqtt_checked.aln)
    at `-O1` and `-O2`, including steady-state allocation, then checks typed extraction, Lean 4.36.0
    contracts, 153 runtime and theorem mutations, 500,000 property cases and 10,000 raw inputs.
    Run `./build/alien-run --lib-dir lib tests/run_pkg_test.aln mqtt_checked` for the shorter
    native, AArch64 and compact Wasm32 suite. See [scope and limits](verification-and-security.md).
  - `verify-parquet-checked` checks codec 47, [`lib/checked_mods/parquet_checked.aln`](../lib/checked_mods/parquet_checked.aln),
    against ten Arrow files and a 32-column PyArrow fixture, with a fresh 154-root extraction.
    Lean 4.36.0 checks 144 public / 188 total theorems: 26 generated `*_spec` fuel bounds,
    24 generated representation bridges and 94 public companion theorems (138 with private helpers).
    The [mutation gate](../bench/verify/parquet_checked/test-parquet-mutants.aln) refutes all 94 public
    companion theorems in the kernel under 100 production edits, each for a concrete input. It also runs 500,000 property cases, 2,400 guard cases and 10,000 raw inputs. Use
    `make verify-parquet-checked PARQUET_MUTANT_JOBS=4` for the bounded four-worker run.
  - `verify-ebml-checked` checks EBML v1 and Matroska/WebM framing and the single-track encoder (checked codec #48).
    It verifies byte-identical typed extraction of 76 roots, checks the [Init-only proofs](../bench/verify/ebml_checked/)
    with Lean 4.36.0, runs 100 production mutants and 520,000 fuzz cases, and tests bidirectional VP9 and Opus
    interoperability when `ffmpeg` and `ffprobe` are available.
  - `make verify-resp-checked RESP_MUTANT_JOBS=4` verifies the [Redis and Valkey codec](../lib/checked_net_mods/resp_checked.aln)
    against 64 typed extraction roots, 53 public Lean 4.36.0 theorems, 500,000 generated pipelines,
    10,000 raw inputs and 305 runtime and theorem mutations that pin all 43 companion theorems. Each mutant
    must also prove the negation of its pinned statement. Run `./build/alien-run --lib-dir lib tests/run_pkg_test.aln resp_checked`
    for [native and cross-target fixtures](../tests/stdlib/checked/resp_checked_test.aln) without Lean.
  - `make verify-arrow-ipc-checked ARROW_IPC_MUTANT_JOBS=2` verifies [checked codec 53](../lib/checked_mods/arrow_ipc_checked.aln): Arrow IPC streams, files, tensors and the minimal UInt8 stream encoder. Lean 4.36.0 checks 146 typed roots across two files (73 public / 177 total theorems). The [mutant gate](../bench/verify/arrow_ipc_checked/test-arrow-ipc-mutants.aln) requires direct failures for 122 production mutations across all 40 public companion theorems, 22 matching runtime kills, 500,000 property iterations, 10,000 raw inputs and seeded PyArrow cases. See [Verification & Security](verification-and-security.md#complete-lean-4-verification-inventory) for the `-1..-12` error map, dictionary limits and proof scope.
  - `make verify-mysql-checked MYSQL_MUTANT_JOBS=4` verifies the [MySQL and MariaDB codec](../lib/checked_mods/mysql_checked.aln)
    against 83 typed extraction roots, 61 companion Lean 4.36.0 theorems, 500,000 generated streams, 10,000 raw
    inputs and 372 runtime and theorem mutations that pin every companion theorem. Each mutant must also prove the
    negation of its pinned statement. Run `./build/alien-run --lib-dir lib tests/run_pkg_test.aln mysql_checked`
    for [native and cross-target fixtures](../tests/stdlib/checked/mysql_checked_test.aln) without Lean.
  - `verify-tv-x86` runs [`./bench/verify/run_verify.aln`](../bench/verify/run_verify.aln)
    `--verify-acr-file` on the clean-room Lean 4.36.0 x86-64 Tier-1 108-opcode subset codec (including `cmpRM64`
    across all 7 encoding forms), `LA48` concrete hardware semantics, packed ELF64 validator (5-qword closure
    descriptor `10272#64`, derived `BTBL2`/`BTBL3` VA, Route B arity, proof-carrying `RwConstIndex`), concrete
    MIR (`HelperMachineExec`, `X64RuntimeContract_satisfiable_v1`, `X64RuntimeContract_satisfiable_stage3`),
    unconditional launch-to-bisimulation Layer-3A bridge (`startup_establishes_X64Stage3Rel`,
    `checkX64ElfStage3_sound`, `X64Stage3Rel_inhabited`, `checkRxCompleteCoverage` on `[codeOff, textEnd)`,
    exhaustive 102-constructor `stepInitNonTerm` + SysV 16B alignment + closed init allowlist, explicit
    verifier-owned `StubTier` + linear two-pointer `@LBL` relocations + Tier-1 `checkWrSlowInst`, cached
    `SymIndex.findJumpTableWithLen`, zero `CertifiedTraceCont`/`hTraceClosed`), and `65/65`
    `xm*_pos`/`xm*_neg` mutant + `cmpRM64_7forms_and_mutants_pos_neg` + audit-regression suite
    (`bench/verify/tv/x86/X64{Syntax,Decode,Encode,Sem,Elf,Mir,Bridge,MutantsNeg}.lean`; `336` public /
    `830` total theorems, `0 sorry`, `0` custom axioms), followed unconditionally by the wired `pinned-model`
    differential harness [`tests/tv/tv_x86_model_test.aln`](../tests/tv/tv_x86_model_test.aln) (also runnable
    directly via `make test-tv-x86`, which then also runs
    [`check-chaselev-layout.aln`](../bench/verify/acr/check-chaselev-layout.aln) on the ACR runtime) covering Leg 1B live compiler-vs-model differential (`xa-emit-elf-packed`,
    7 `cmpRM64` forms + `ret` + 3 byte-mutation + swapped-operand + equal + nonzero-displacement controls),
    Leg 2 (`alien-ir-verify --check-encoder` + 52 pos / 8 neg edge cases + 7/7 `objdump`), Leg 3 unmodified
    real-ELF (`get42`, `add2`, `fcall`, `loopsum`) non-circular compiler-MIR-dump `checkX64ElfStage3`
    (`rtClosure=true` + literal Tier-1/Tier-2 `.cmpRM64` decode check) + complete RX coverage (67..296 grounded stubs) + live `@LBL`
    relocations + runtime-premise checks, and Leg 4 44-vector x86-64 physical CPU silicon + 30 EFLAGS +
    `bsf`/`tzcnt` parity gate.
  - `verify-tv-validators` runs [`./bench/verify/run_verify.aln`](../bench/verify/run_verify.aln)
    `--verify-acr-file` on the standalone Rideau-Leroy register allocation validator
    ([`bench/verify/tv/TvCheckAlloc.lean`](../bench/verify/tv/TvCheckAlloc.lean),
    [`bench/verify/tv/TvCheckAllocNeg.lean`](../bench/verify/tv/TvCheckAllocNeg.lean); `166` public / `269`
    total theorems, `checkAllocMod_sound` with frame-lifetime slot resets + pinned final heap & `gcIdx` +
    `36/36` `AM` mutants + wide-`SlotTree` `M_slots = 135` kernel benchmark) and the same-IR origin-map +
    stuttering-rank CFG reshaping validator
    ([`bench/verify/tv/TvCheckReshape.lean`](../bench/verify/tv/TvCheckReshape.lean),
    [`bench/verify/tv/TvCheckReshapeNeg.lean`](../bench/verify/tv/TvCheckReshapeNeg.lean); `201` public /
    `206` total theorems, collision-free Red-Black `SymKeyTree` + `NatTrie` `O(W log N)`
    `checkReshapeMod_sound` & `checkReshapeMod_sound_air64` with exact 64-bit `BitVec` semantics, full
    two-way termination + mutual tailcall chains + fuel bounds + trace-prefix/divergence equivalence +
    `24/24` `RM` mutants + `scale_dbl{15,30,60}_pos` + `scale_seed_65521_pos`; `0 sorry`, `0` custom axioms)
    plus `./build/alien-ir-verify --validator-tests` (and `--check-alloc-pair` / `--check-reshape-pair`
    split-input CLI with witness synthesis).
  - `verify-fsm` runs [`bench/verify/fsm/verify_lean.aln`](../bench/verify/fsm/verify_lean.aln) on the 4 AlienFSM Lean 4.36.0 proof modules (`bench/verify/fsm/AlienFSM/{Spec,Bitmask,RollbackSpeculative,Audit}.lean`; 35 public / 44 total theorems, `0 sorry` (zero skipped proof steps inside Lean), `0` custom axioms), then
    [`tests/tooling/verify_lean_gate_test.aln`](../tests/tooling/verify_lean_gate_test.aln), which plants faults in scratch
    copies of the AlienFSM, AlienTrain-GPU and AlienDW-GPU proofs. All three gates share
    [`bench/verify/lean_gate.aln`](../bench/verify/lean_gate.aln).
- **`make verify-core-bind`:** Verifies 88 theorems (four of them are runs, not general claims) over scalar decisions of shipped code, extracted from
  [`lib/db/`](../lib/db/) and [`src/air/xa_air.aln`](../src/air/xa_air.aln): in-doubt transaction recovery, quorum
  replies, who may lead a replica group and what it may store, WAL frame lengths, page slot layout, point-in-time recovery targets, SSI conflict tests and the IR verifier's
  capability masks. The SSI tests belong to the library API `db.ssi`, which nothing else in the repository calls yet.
  - [`check-bound-extraction.aln`](../bench/verify/bound/check-bound-extraction.aln) checks that each extraction is
    fresh and plants 208 production faults. For each fault Lean must reject the named theorem and check a refutation of
    the committed statement, and for the DB [`commit_decisions_test.aln`](../tests/db/commit_decisions_test.aln) or
    [`replica_rule_test.aln`](../tests/db/replica_rule_test.aln) must fail too. The report says whether a caller showed the fault or only a direct call of the decision.
    [`check-bound-callers.aln`](../bench/verify/bound/check-bound-callers.aln) compares every production caller of the
    proved functions with [`live_callers.sexp`](../bench/verify/bound/live_callers.sexp), so moving a caller back to
    inline code fails. So do a wrapper whose own callers are not listed, and code that reads zone maps itself without
    being named in the proof. It compares text: that a caller acts on the answer is left to its native tests.
  - [`bound_gate_test.aln`](../tests/tooling/bound_gate_test.aln) attacks that gate with empty, unproved and out-of-limit
    refutations, proof files that rebind an extracted name, repeated faults, incomplete native results and wrong
    controls. `verify-mvc` and `verify-dw` use the same gate.
- **`make verify-domains` / `verify-web-core` / `verify-db` / `verify-db-mobile` / `verify-media` / `verify-dw` / `verify-browser` / `verify-touch` / `verify-contracts`:**
  - Parallel single-file Lean 4.36.0 domain batch (`VERIFY_JOBS=16`) or individual domain gates (all run automatically under `make verify`):
  - Web: [`bench/verify/web/AlienWebSafety.lean`](../bench/verify/web/AlienWebSafety.lean), `AlienWebWave6Safety.lean`, `AlienWebWave7Safety.lean`, `AlienWebWave75Safety.lean`, `AlienWebWave8Safety.lean`.
  - DB & DW: [`bench/verify/db/AlienDbSafety.lean`](../bench/verify/db/AlienDbSafety.lean) (356 public, frozen by `AlienDbSafetyContract.txt`) + `AlienDbExtractedProof.lean` (68 public theorems across 11 shipped `lib/db/*.aln` modules over `AlienDbExtracted.lean` with `AlienDbExtractedContract.txt`, clean-scope Lean contract re-check, extracted/prelude shadow rejection, and `run_verify.aln --check-crypto-extraction AlienDbExtracted` 0-drift gate; regenerate via `./bench/verify/run_verify.aln --db-extract`); [`bench/verify/db_mobile/DbMobileExtractedProof.lean`](../bench/verify/db_mobile/DbMobileExtractedProof.lean) (35 public / 82 total Init-only theorems directly over `alien-lean`-extracted `DbMobileExtracted.lean` from 7 shipped `lib/db_mobile/*.aln` modules with `DbMobileExtractedContract.txt`, clean-scope Lean contract re-check, extracted/prelude shadow rejection, and zero-lean `check-db-mobile-extraction.aln` 0-drift gate; regenerate via `./bench/verify/run_verify.aln --db-mobile-extract`) + [`bench/verify/db_mobile/DbMobileProofs.lean`](../bench/verify/db_mobile/DbMobileProofs.lean) (50 public / 213 total Init-only executable model theorems pinned by `DbMobileProofs.pins` + live differential harness `check-db-mobile-vectors.aln` covering obligations P1-P6, R2 `ext-bytes` bounds/owner/epoch/unmap-unlink lifecycle safety, `ADMH v1` HNSW `mmap` + CSR bounds, Wave P2-1b SIMD certifier/beam/tie-order soundness, `ADMS v2` 64 KiB block-CRC lazy reopen + single-session `VerifiedView` read domination + lazy bisect termination/bounds, `ADME v1` online DEK rotation crash/rollback safety, migration monotonicity & equi-join soundness, and full `ADMF` live-header parity: whole-row cell/row-granularity LWW join semilattice & schema-validated visibility, multi-table sync-message monotonicity & DB validity, executable bounded Merkle reconciliation pass with `children`/`keys`/`tooMany` fallback/`transfer`/`pause`/`resume`, whole-pass well-founded `passRankLt`, duplicate-free accepted prefix-request cost bound (`<= 17 * d` expanded + `<= 17 * d` `tooMany` = `<= 34 * d` total accepted prefix requests), first-transfer progress & multi-replica set-equality convergence, HLC monotonicity/invalid-stamp rejection/unconditional lenient ceiling/recovery, byte-driven read-tracing decoders matching shipped `ADML`/`ADMS` v1-v2/`ADMN`/`ADMQ`-`ADMR` (exact depth 1..8)/`ADMC` v1/`ADRS` v2/`ADMF`/`ADMH` v1 wire layouts with salted frame, CRC32C oracle bridges, and zero-copy `RowSegView` + `SearchSegView` + `VectorSegView` fail-closed bounds proofs, and concrete two-slot manifest Invariant-M engine transitions with non-sticky Section 6.8 read-only/low-storage gating, 12-log operational / 16-log ADMN limits, `activeLogSeq`-preserving checkpoints, `opSyncManifest` publication fence before commits/deletions, torn-manifest recovery proofs & exact crash-recovery replay); [`bench/verify/media/MediaProofs.lean`](../bench/verify/media/MediaProofs.lean) (128 public / 242 total theorems covering P1-P25 over `MediaExtracted.lean` from [`lib/image_mods/png_geom.aln`](../lib/image_mods/png_geom.aln), [`lib/media_mods/media_geom.aln`](../lib/media_mods/media_geom.aln), [`lib/image_mods/jpeg_enc_geom.aln`](../lib/image_mods/jpeg_enc_geom.aln), [`lib/media_mods/media_exif_geom.aln`](../lib/media_mods/media_exif_geom.aln), [`lib/webp_mods/webp_vp8_enc_geom.aln`](../lib/webp_mods/webp_vp8_enc_geom.aln), [`lib/webp_mods/webp_anim_enc_geom.aln`](../lib/webp_mods/webp_anim_enc_geom.aln), [`lib/media_mods/media_meta_geom.aln`](../lib/media_mods/media_meta_geom.aln), [`lib/media_mods/media_tile_geom.aln`](../lib/media_mods/media_tile_geom.aln), [`lib/image_mods/jpeg_thumb_geom.aln`](../lib/image_mods/jpeg_thumb_geom.aln), [`lib/image_mods/gif_geom.aln`](../lib/image_mods/gif_geom.aln), [`lib/image_mods/bmp_geom.aln`](../lib/image_mods/bmp_geom.aln), [`lib/webp_mods/webp_riff_geom.aln`](../lib/webp_mods/webp_riff_geom.aln), and [`lib/webp_mods/webp_lossless_geom.aln`](../lib/webp_mods/webp_lossless_geom.aln) with `MediaContract.txt`, clean-scope Lean contract re-check, and `check-media-extraction.aln` structural caller drift & 14-root isolation gate; regenerate via `./bench/verify/run_verify.aln --media-extract`), [`bench/verify/dw/DwOptProofs.lean`](../bench/verify/dw/DwOptProofs.lean) (150 public / 159 total) and [`DwZonePruneProofs.lean`](../bench/verify/dw/DwZonePruneProofs.lean) (17 public / 95 total over the extracted zone-map pruning code).
  - Browser, Touch & Contracts: [`bench/verify/browser/verify_sec_theorems.lean`](../bench/verify/browser/verify_sec_theorems.lean) (760 public / 781 total; 850 public / 871 total with 81 extracted from `verify_sec.aln` and 9 from `verify_sec_v18.aln`), [`lib/touch/verify_touch_theorems.lean`](../lib/touch/verify_touch_theorems.lean) (475 public / 504 total, Init-only), and [`bench/verify/contracts/contracts_demo.lean`](../bench/verify/contracts/contracts_demo.lean) (freshness diff vs `contracts_demo.aln` + 13 public).
- **`make verify-wave7`:** Kernel-checks the [AlienWeb compression and cache proof models](../bench/verify/web/AlienWebWave7Safety.lean) with Lean 4.36.0, checks the whole model prefix against its SHA-256 pin, checks the theorem manifest and vector drift, and audits axioms for every public theorem (also run by `make verify`).
- **`make verify-wave75`:** Kernel-checks the [AlienWeb range and Early Hints proof models](../bench/verify/web/AlienWebWave75Safety.lean) (`W75-M1..W75-M3`: **49 public / 50 total** theorems covering RFC 9110 `HEAD`, byte-range/`If-Range`/bounded slicing, and RFC 8297 `103 Early Hints`) with explicit `#print axioms` (also run by `make verify`).
- **`make verify-wave8`:** Kernel-checks the [AlienWeb LivePatch, auth, and Brotli proof models](../bench/verify/web/AlienWebWave8Safety.lean) (`W8-M1..W8-M5`: **294 public / 380 total** theorems) with Lean 4.36.0, enforcing canonical path, Init-only imports, whole-prefix SHA-256 pinning, non-vacuity witness mapping, vector drift (`--gen-w8-vectors --check`), and explicit `#print axioms` (also run by `make verify`).
- **`make verify-os`:** Runs the Init-only Lean 4.36.0 gate for AlienOS Layer-0 (`bench/verify/os/*.lean`, 6 modules, **215 public / 389 total** theorems, 100% `#print axioms` audited) plus `--verify-native` and `--verify` extraction of [`bench/verify/os/os_spec_extract.aln`](../bench/verify/os/os_spec_extract.aln) via [`tests/run_os_formal_test.aln`](../tests/run_os_formal_test.aln) (`--require-lean`; fails closed exit 1 without `lean`). See [AlienOS Layer-0 Formal Verification](os-formal.md).
- **`make verify-os-extract`:** Runs
  [`tests/run_os_extract_lean_test.aln`](../tests/run_os_extract_lean_test.aln) `--require-lean`:
  re-extracts [`bench/verify/os/extract/ExtractedS1.lean`](../bench/verify/os/extract/ExtractedS1.lean) from
  [`tests/alien_s_os_selftest.aln`](../tests/alien_s_os_selftest.aln) via
  [`tools/os_lean_extract.aln`](../tools/os_lean_extract.aln) `--check` (0-byte drift), scans all 3 modules,
  builds with `lean -DwarningAsError=true`, and audits `#print axioms` (see
  [AlienOS Extracted-Code & SMP Proofs](designs/os/alien-os-formal-extract.md)).
- **`make verify-os-unified-extract`:** Runs [`tests/os/run_os_unified_extract_test.aln`](../tests/os/run_os_unified_extract_test.aln) `--require-lean`: re-extracts [`bench/verify/os/extract/ExtractedUnified.lean`](../bench/verify/os/extract/ExtractedUnified.lean) directly from `examples/alien_os/unified_x64/{kernel_emit,virtio_gpu_input,capstone_leaves,capstone_net_leaves}.aln` via [`tools/os_unified_extract.aln`](../tools/os_unified_extract.aln) `--check` (0-byte drift plus tail and mid-file semantic mutation rejection), statically scans both modules, builds `ExtractedUnified.lean` and `UnifiedRefinementProofs.lean` (**53 public / 84 total** Init-only theorems covering Cap32 one-shot & unconditional ABA non-forgery, C6a `capstone_consent_mint_admit_sound`, VirtIO-GPU trusted-overlay isolation, linear moved-page IPC & `upt_*`, and D4a 8/16-bit VirtIO/IOAPIC bounds safety) with `lean -DwarningAsError=true`, and audits `#print axioms` 1-to-1 on every public theorem (see [AlienOS Extracted-Code & SMP Proofs](designs/os/alien-os-formal-extract.md)).
- **`make verify-alien-s-extract`:** Runs [`./bench/verify/run_verify.aln`](../bench/verify/run_verify.aln)
  `--alien-s-extract`: verifies byte-exact freshness (`build/alien-lean --alien-s ... --check`) across
  `bench/verify/alien_s/{AlienSModel,ExtractedA64Hal,ExtractedRuntimeLeaves,ExtractedIsrAtomics,ExtractedAlienFsS2}.lean`,
  compiles all 10 Init-only Lean 4.36.0 modules (`bench/verify/alien_s/*.lean`, **176 public / 350 total**
  theorems covering all 13 AArch64 HAL leaves, 5 `(attrs isr)` atomic spinlock/counter leaves, 4 standalone
  portable runtime leaves, all 7 AlienFS S2 data-plane leaves from
  [`bench/alien_os/alienfs_s2_leaves.aln`](../bench/alien_os/alienfs_s2_leaves.aln), and the 20 universal
  dual-body hardware-leaf contract theorems in
  [`DualBodyLeafContract.lean`](../bench/verify/alien_s/DualBodyLeafContract.lean)) under isolated
  `LEAN_PATH` with `-DwarningAsError=true`, and audits `#print axioms` plus SHA-256 statement pins 1-to-1 on
  every public theorem (also run by `make verify`; see [Typed Alien-S](alien-s.md) and
  [Dual-Body Verified Hardware Leaves](verified-hardware-leaves.md)).
- **`make verify-hw-leaves`:** Runs [`./tools/scripts/verify_hw_leaves.aln`](../tools/scripts/verify_hw_leaves.aln) `--full --with-lean`: compiles [`bench/verify/run_verify.aln`](../bench/verify/run_verify.aln) once per invocation, audits all 12 registered dual-body hardware-leaf families across `crypto`, `audio_rt`, `media_mobile`, `ml`, and `alien_s` (file existence, single-source wired live runners, live non-comment probe symbols with ISO C11 trigraph decoding and line splicing, single-pass `O(N)` lexical Lean 4 admission scan plus canonical `--scan-lean-file`), runs 57 planted-fault negative mutation self-tests plus 16 positive/skip controls (including Init-only `import Std` and weakened `isErr` definition-pin rejection on `DualBodyLeafContract.lean`, AVX2-without-FMA / partial-hit / identical-dispatch regressions, and a live mutated-binary isolated `ALIEN_NO_AVX2=1` regression), executes sanitized-environment multi-tier HW-vs-portable A/B parity across all 12 families (verifying live HW execution telemetry and host `/proc/cpuinfo` ISA flags on `crypto-aead-gcm-siv`, `media-simd-r5`, `audio-rt-dsp`, `ml-cpu-fused-quant`, and `alien-s-rt-bytes`, and checking host `/proc/cpuinfo` ISA flags with `[SKIP]` fallback on the other 7 families), and kernel-checks [`bench/verify/alien_s/DualBodyLeafContract.lean`](../bench/verify/alien_s/DualBodyLeafContract.lean) (20 public theorems + 9 core definition pins, Init-only imports, `0 sorry`, standard axioms only, using one resolved `sh/find-lean` binary; see [Dual-Body Verified Hardware Leaves](verified-hardware-leaves.md)).
- **`make verify-os-capstone`:** Runs [`tests/os/run_os_capstone_verify_test.aln`](../tests/os/run_os_capstone_verify_test.aln) `--require-lean`: checks 0-drift extraction of `ExtractedUnified.lean`, emits and verifies all 4 `C11..C13` extracted pure decision-model leaves through `build/alien-ir-verify --strict-unpriv` on both x86-64 and AArch64, verifies structural 1-to-1 `CAP_SVC_TABLE`/`CAP_POLICY_C5_SUMMARY`/`CAP_NET_GRANTS` and `kabi_kernel.aln` `OBJ_*` (`0..14` + `OBJ_DOM`) parity, scans and compiles [`bench/verify/os/OsCapstoneBridge.lean`](../bench/verify/os/OsCapstoneBridge.lean) (**100 public / 120 total** Init-only theorems covering `C1..C10` kernel-linked leaves, direct Boot Stage-1 `AOSC`/`AOSSLOT1`/Root-3/egress & `IpcDesc32` proofs, `C4b` AlienNet leaf parity, `C5` policy join + `OBJ_KEYSTORE = 14` disjointness, `C6a`/`C6b` consent & export admission with post-burn/replay and mutation witnesses, `C7` dial/export SSRF impossibility, `C8..C10` vTPM 2.0 / KeystoreCap / AOSKBLK1 CoW / C-PQ1 hybrid signature soundness, `A64-C8..C11` `AOSFLR1` pure dual-mirror selection model, extracted `a64_pte_*` three-state algebraic disjointness, sequential ASID/generation slot model, floor-advance admission predicate invariants, and `C11..C13` extracted pure decision-model leaves: `C11` `cap_v21_afs_flow_admit` modeling [`docs/designs/os/alien-fs-hw-storage-design.md`](designs/os/alien-fs-hw-storage-design.md) Section 2.2 store-fence / client-op gating in `kcapstone_afs.inc` and the [`docs/designs/os/alien-fs-proven-access-design.md`](designs/os/alien-fs-proven-access-design.md) Section 3.1 write-down / sink-confinement / reply taint-fold half (not full Rule A3(a)-(d)), `C12` `cap_aosw1_snap_admit` as an abstract whole-OS provenance decision model complementing [`tools/os_whole_audit.aln`](../tools/os_whole_audit.aln) (`os-wc-coherent-p` / `os-wc-epoch-step-ok`) and `capstone_tpm2_leaves.aln`/`capstone_tpm_leaves.aln` PCR-12 closure invariants, and `C13` `cap_a64_boot_admit` / `cap_a64_quarantine_latch` mirroring `examples/alien_os/unified_a64/{kernel_a64.c,virtio_mmio_a64.c}` Slot A/B, `AOSFLR1`, and permanent Stage-1 DMA fault-quarantine latching) with `lean -DwarningAsError=true`, and audits `#print axioms` 1-to-1 on every public theorem (also run by `make verify` and `make check`; see [AlienOS Capstone V2 Integration Design](designs/os/alien-os-capstone-design.md)).
- **`make test-os-capstone-v21`:** Runs
  [`tests/os/capstone/run_os_capstone_v21_test.aln`](../tests/os/capstone/run_os_capstone_v21_test.aln) `--require-kvm`:
  verifies the AlienOS Capstone V2.1 live KVM vTPM 2.0 CRB MMIO transport, CLI validation, 12-command wire
  builder & HMAC round-trip checks, S0->S6 provisioning & cold reboot, CRB transport spike, NEG-10a..NEG-13
  fault injection, KeystoreCap & AES-256-GCM-SIV AOSKBLK1 CoW lifecycle, real in-guest
  `CAPSTONE_PQ_STAGE1=1` ML-DSA-65 hybrid signatures (`NEG-13`), CAP-B4 timings, and
  `tools/os_capstone_pack.aln --verify-fs-region --aosk-key`.
- **`make test-os-capstone-pq`:** Runs
  [`tests/os/capstone/run_os_capstone_v21_test.aln`](../tests/os/capstone/run_os_capstone_v21_test.aln) `--pq --require-kvm`:
  builds `unified_pq.elf` (`CAPSTONE_PQ_STAGE1=1`) linked against the `--strict-unpriv`-verified
  `mldsa65-leaf.x64.S` (`20/20` leaves, `0` SSE/AVX/MMX/x87 instructions, link-time fail-closed gate without
  the PQ leaf) and executes the full live KVM `NEG-13` real-leaf matrix (positive S0->S6 + cold S6 reboot,
  PCR 13 `pq_stage1_active=1`, `bad_sig_flip`, `bad_pq_sig`, `bad_pq_ctx`, `wrong_role_only`, `dup_key_vv`,
  `dup_key_vi`, unchanged `TPM_H_CTR_SVN`, and `mixed_role`).
- **`make test-os-capstone-aosw1`:** Runs
  [`tests/os/capstone/run_os_capstone_aosw1_test.aln`](../tests/os/capstone/run_os_capstone_aosw1_test.aln) `--require-kvm`:
  builds fresh `unified.elf`, `kvm_unified`, and all 6 Ring-3 Capstone ELFs in an auto-cleaned temporary
  directory, boots live 4-vCPU Capstone KVM (`V1 --floor-file` and `V2.1 --tpm-file`), parses live
  transcript fields (`svn`, `floor`, `space3_oid`, V2.1 `eff_svn`/`tpm` provisioning, VirtIO IRQ counters,
  and live `ERR_ROLLBACK`/`ERR_TPM_TAMPERED`/downgrade markers), combines them with the verified Capstone
  policy model to emit canonical `AOSW1` and `AOSWS1` artifacts, and audits them with
  [`tools/os_whole_audit.aln`](../tools/os_whole_audit.aln) for 0-error acceptance, deterministic manifest
  generation, and fail-closed `ERR_WOS_*` rejection on rollback, TPM tamper, downgrade, containment, flow,
  device ceiling, and stale-epoch mutations.
- **`make test-os-capstone-aosw3`:** Runs [`tests/os/capstone/run_os_capstone_aosw3_test.aln`](../tests/os/capstone/run_os_capstone_aosw3_test.aln) with `--require-kvm`. It boots and cold-reboots a 4-vCPU Capstone V2.1 guest, binds a digest of the local TPM boot transcript to an `AOSW3` manifest with static V3 policy, checks deterministic certificate emission for that manifest, and verifies exact rejection codes for the negative manifests. This does not attest runtime enforcement of the V3 policy.
- **`make test-os-capstone-aosw4`:** Runs
  [`tests/os/capstone/run_os_capstone_aosw4_test.aln`](../tests/os/capstone/run_os_capstone_aosw4_test.aln) with
  `--require-kvm`. It boots and cold-reboots a 4-vCPU Capstone V2.1 guest (verifying export content replay,
  `space3_oid` 1->2, and persisted TPM state hashes), runs
  [`tools/os_whole_audit.aln`](../tools/os_whole_audit.aln) `--require-v4` with independent host pins
  (`--expect-policy-digest`, `--expect-anchor`, `--expect-boot-pair`, `--expect-step-sha256`), checks
  byte-exact certificate emission and row-deletion rejection, kernel-verifies all 3 emitted Lean 4.36.0
  theorems (`wos_v4_digest_and_anchor_pinned`, `wos_v4_boot_step_sound`, `wos_v4_domains_all_closed`), and
  verifies all 17 hostile mutation cases.
- **`make test-os-capstone-dyn-pkg`:** Runs [`tests/os/capstone/run_os_capstone_dyn_pkg_test.aln`](../tests/os/capstone/run_os_capstone_dyn_pkg_test.aln) with `--require-kvm`: verifies dynamic signed package admission, install, and execution over the live 4-vCPU Capstone V2.1 guest.
- **`make test-os-uk-web`:** Runs [the web conformance suite](../tests/os/run_os_uk_web_test.aln) with `--require-kvm`. It compares [AlienWeb on AlienOS](../bench/alien_os/uk_web/README.md) with Linux for HTTP and key-value requests, tests multi-queue and GC isolation, and checks the standalone Typed Alien-S server in poll and halt modes with offloads enabled and disabled.
- **`make test-alienfs`:** Runs [`tests/os/fs/run_alienfs_test.aln`](../tests/os/fs/run_alienfs_test.aln): verifies AlienFS golden vectors, HAL D1/D2(`i..l`), NOR crash/rollover, CoW/PolicyFloor/GC, broker sink-16 & transport handoffs, fast append-only logs, Stage-2 compaction, `FsService` coordinator, and the AlienPic T1 demo.
- **`make test-alienfs-hw-storage`:** Runs
  [`tests/run_alienfs_hw_storage_test.aln`](../tests/run_alienfs_hw_storage_test.aln). It first compiles
  both opt-in modules for real (not just `--check-only`) with `--caps none --strict-types` and runs a
  caps-free NOR lifecycle smoke. It then tests read-only `AOSEJ2` replay and `AOSW1` evidence over captured
  media and runs the simulated writable NOR/NAND lifecycle: qualified admission, authorized and restartable
  `FORMAT`, authorized genesis, permit-bound two-phase promotion, stepwise journal rotation and power-cut
  recovery. Stores that need metadata repair or encrypted Step C mount read-only as maintenance-required.
  It prints `[SKIP]` lines for the missing flash release evidence, Capstone and footprint gates and ends
  with `[PASSED-WITH-SKIPS]`; a local pass is never release acceptance.
- **`make test-alienfs-hw-storage-release`:** Runs
  [`tests/run_alienfs_hw_storage_test.aln`](../tests/run_alienfs_hw_storage_test.aln) with Layer-1
  software-certification flags `--require-flash --require-kvm --require-footprint`: verifies Lean 4.36.0
  `OsFsFlashJournalSafety.lean` (`EJ1..EJ8`, `-DwarningAsError=true`, `100% #print axioms`), deterministic
  exhaustive HAL v2.6 Section 5 BFS model check (`run_flash_journal_model_check.aln --check`, `3/3` mutants
  killed), mechanically derived transitive D2 ratification manifest (`flash_journal_d2_manifest.json`,
  externally pinned SHA-256), real native `-O2` host-native measurement-only linked peak RAM
  (`alienfs_hw_storage_ram.aln --check`), live 4-vCPU x86-64 Capstone Ring-3 AlienFS service + 24/24 strict
  MIR + `qemu-aarch64` leaf parity (`run_os_capstone_test.aln --require-kvm --afs-only`), and freestanding
  `x86_64-none` & `aarch64-none` fixture + Layer-1 `T0` 4-root leaf ELF audits
  (`run_alienfs_footprint_test.aln`). Physical SPI-NOR/NAND silicon bench qualification
  (`--require-silicon-qual`) and full 4-profile bare-metal QEMU TCG execution (`--require-baremetal-qemu`)
  remain separate fail-closed Layer-2 deployment flags; unknown flags exit `2`.
- **`make test-alienfs-modularity`:**
  - Runs [`tests/os/fs/run_os_fs_modularity_test.aln`](../tests/os/fs/run_os_fs_modularity_test.aln)
    (`--require-git-base`): verifies compiler-exact 6-profile transitive import closures (`T0`, `T1`,
    `T1-Enc`, `T2`, `T3-Wasm`, `T3-HW`) plus the Desktop FS / sync roots (`T3-Wasm-Desktop`, `T2-Sync`,
    `T3-HW-Sync`) and per-module import/LOC boundaries for `os.fs_desktop` and `os.fs_net_sync`, negative
    forbidden-import and multi-hop/dotted/unresolved probes, zero-crypto & zero-`!actors` audits (including
    git diff/status check), and linked x86-64 ELF + `wasm32-web` artifact deltas via
    [`examples/alien_os/embedded/build_embedded.aln`](../examples/alien_os/embedded/build_embedded.aln).
  - Override the comparison base via `ALIENFS_MODULARITY_BASE_REF=<ref>` (defaults to `origin/main`; requires a usable merge base in Git checkouts; source archives without `.git` skip only the Git audit unless an explicit base ref is set).
- **`make test-alienfs-extensions`:** Runs [`tests/os/fs/run_alienfs_extensions_test.aln`](../tests/os/fs/run_alienfs_extensions_test.aln): verifies the opt-in AlienFS extensions (`os.fs_crypto`, `os.fs_crypto_aosk`, `os.fs_query`, `os.fs_sync`, `os.fs_compat`).
- **`make test-alienfs-desktop-sync`:** Runs [`tests/os/fs/run_alienfs_desktop_sync_test.aln`](../tests/os/fs/run_alienfs_desktop_sync_test.aln) (runs Node >= 24 Wasm32 E2E automatically when supported Node is present, printing `[SKIP]` when Node is absent or `< 24`; pass `ALIEN_REQUIRE_NODE=1 ... --require-node` to fail closed):
  - A source-level strict-typing gate on [`lib/os/fs_mods/fs_desktop.aln`](../lib/os/fs_mods/fs_desktop.aln) and [`lib/os/fs_mods/fs_net_sync.aln`](../lib/os/fs_mods/fs_net_sync.aln) (zero explicit `any`, fully typed `def`/`def-`/`lambda`/`struct` forms, self-tested against a planted violation) plus `--caps none --check-only`. The compiler's own `--strict-types` pass stops at legacy `any` fields in imported dependencies, so it cannot certify these modules by itself.
  - Pure Desktop AlienFS lifecycle, revocation, quarantine, and media mount fixtures.
  - `AOSYNC1` codecs and the independent receiver state machines (unsolicited, pipelined, and partial-EOF frames, FINAL placement, multi-fragment manifest continuity).
  - The in-process `AOSYNC1` session over paired AlienNet brokers on `T2` and `T3` stores: supervisor-paired
    binding roles, HELLO/HELLO-ACK cross-checks, lockstep CID rounds, canonical `MSG-ERROR`, frame cap and
    per-frame deadline, Step-0 admission, in-process reconnect (fresh broker, pipe, and nonce required),
    proposal and receipt persistence callbacks, journal-reconstructed receiver gate, lost-ACK re-ACK,
    equivocation, supervisor CAS, abandonment, and peer reset. Live TLS and socket transports are out of
    scope for the fixture.
  - Node Wasm32 E2E: exact ABI signatures and memory limits, peak linear memory, kernel clock and watchdog fences, the JS delivery fence (live kernel lock and destination checks), OPFS/IDB crash recovery through mock backends with a flush durability model, degraded-slot repair, and the automatic security-fence double write.
- **`make test-os-desktop-browser`:** Builds the desktop bundle, runs the interactive Chromium journey in
  [`tests/web/desktop_e2e_test.aln`](../tests/web/desktop_e2e_test.aln) (+ shared
  [`desktop_e2e_shim.mjs`](../tests/web/desktop_e2e_shim.mjs)), then runs
  [`tests/web/desktop_fs_sync_e2e.aln`](../tests/web/desktop_fs_sync_e2e.aln)
  `--browser-only --require-browser` (strict IndexedDB CAS, write-ahead intent and reload durability,
  cross-tab Web Lock `ERR_BUSY`, and Dedicated Worker OPFS). It fails when Node, Playwright, or Chromium is
  unavailable instead of reporting a skip.
- **`make test-alienfs-footprint`:** Runs [`tests/run_alienfs_footprint_test.aln`](../tests/run_alienfs_footprint_test.aln). Checks static ELF layout, exact fixture bytes, strict MIR, the publication schema, and negative audits. It does not qualify the AlienFS tiers or execute a system image.
  - To retain local evidence, run `build/alien-run --lib-dir lib examples/alien_os/embedded/freestanding_footprint.aln --audit-fixtures DIR` with a new directory. AArch64 uses `AARCH64_CLANG` and `LLD` overrides if set; they must be safe absolute executable paths. Without clang, it assembles with `aarch64-linux-gnu-as`.
  - Pass `--base-ref REV` to the test script to check fenced compiler, crypto and workflow paths against a pinned revision, including local changes.
  - `build_embedded.aln --json --freestanding` and `alienfs_bench.aln --freestanding` refuse to publish incomplete profile inventories. `alienfs_bench.aln --check --freestanding` requires structured records in the snapshot; it does not verify system execution.
- **`make bench-alienfs`:** Runs [`bench/alien_os/alienfs_bench.aln`](../bench/alien_os/alienfs_bench.aln):
  measures Native `x86-64 -O2` and Wasm32 Node v24 latencies across ten Section 6.2 cases (two snapshot sizes). It also measures six median ratios over 15 paired runs against SQLite3
  plus `T0`/`T1`/`T1-Enc` footprint deltas and five Typed Alien-S S2 data-plane leaves
  ([`alienfs_s2_leaves.aln`](../bench/alien_os/alienfs_s2_leaves.aln)) against GCC `-O3` baselines
  ([`alienfs_c_ref.c`](../bench/alien_os/alienfs_c_ref.c); exact parity, negative and tamper probes,
  `alien-ir-verify --strict-unpriv` on x86-64 and AArch64; `--check` reruns this gate and compares each
  recorded latency and Wasm32 size that has a budget with the budgets in the bench source, failing on any miss
  and listing the open native `.text` misses), refreshing
  [`bench/alien_os/alienfs_results.json`](../bench/alien_os/alienfs_results.json) and
  `bench/alien_os/alienfs_bench_{light,dark}.svg`.
- **`make verify-alienfs`:**
  - Runs [`tests/os/fs/run_os_access_test.aln`](../tests/os/fs/run_os_access_test.aln) `--require-lean`,
    `make test-alienfs`, `make test-alienfs-extensions`,
    [`tests/os/fs/run_alienfs_wasm_test.aln`](../tests/os/fs/run_alienfs_wasm_test.aln),
    [`bench/alien_os/alienfs_bench.aln`](../bench/alien_os/alienfs_bench.aln) `--check`, **and**
    [`tests/os/fs/run_os_fs_modularity_test.aln`](../tests/os/fs/run_os_fs_modularity_test.aln) (passing `--base-ref`
    only when `ALIENFS_MODULARITY_BASE_REF` is set; see
    [AlienFS & Proven Access Specification](designs/os/alien-fs-proven-access-design.md)).
  - Verifies runtime parity for `A1..A16` / `W1..W6c`, `AOSP1`/`AOSBS1` golden digests, byte-exact freshness
    of `AlienOsAccessCert.lean`, negative mutation tests, all 4 Init-only Lean 4 modules
    (`OsAccessExtracted`, `OsAccessSafety`, `OsAccessObligations`, `AlienOsAccessCert`) via
    `run_verify.aln --verify-acr-file`, core and opt-in extension suites, T2/T3-Wasm/T3-HW deployment
    roots + Node v24 OPFS/IDB persistence E2E, benchmark SVG/JSON freshness, and all 6 modularity profiles
    (`T0`, `T1`, `T1-Enc`, `T2`, `T3-Wasm`, `T3-HW`).
- **`make test-os-whole-access` / `make verify-os-whole-access`:**
  - [`tools/os_whole_audit.aln`](../tools/os_whole_audit.aln) checks the repository tables of all five tiers (`--canonical`) or an `AOSW1`, `AOSW2`, or `AOSW3` manifest (`--manifest`). `--require-v3` rejects older manifest versions. The auditor reports `ERR_WOS_*` findings and can emit or byte-check a Lean certificate (`--emit-lean`, `--check`).
  - Options are parsed once: an unknown switch, a missing/empty or duplicated operand, or an incompatible combination (for example `--canonical` with `--manifest`, `--emit-lean` with `--check`, or an `--app` that names no app) exits `2`; `--snapshot` with a manifest runs only after the manifest passes its range checks; `--app NAME --emit-lean` writes the per-app `AlienOsWholeSystemCert_<app>` certificate with exactly that app's theorems.
  - `make test-os-whole-access` runs
    [`tests/os/run_os_whole_access_test.aln`](../tests/os/run_os_whole_access_test.aln) with `--no-lean`
    (Lean is never invoked, even when installed): kernel discipline, the allocation-free parsed AIR-L call
    graph and scalar parity, the zero-edit set, the auditor's canonical passes, negative manifests and
    snapshots, the proof driver's Lean-free structure and Appendix C inventory checks, and the
    `T0`/`T1`/`T1-Enc` 0 B modularity gate (compiler-exact import closures plus byte-identical linked builds
    with and without the composed modules).
  - `make verify-os-whole-access` adds `--require-lean`: exact Lean 4.36.0, `run_verify.aln --verify-acr-file` on the [V1](designs/os/alien-os-proven-access-composed-design.md), [V2](designs/os/alien-os-whole-access-v2-design.md), and [V3](designs/os/alien-os-whole-access-v3-design.md) modules, and zero-drift extraction of the 44 composed roots. It runs 12 proof mutations and 2 independent obligation mutations, compiles emitted certificates, and byte-checks the canonical certificate.
- **`make test-otel-compiler`:** Runs the Layer A OpenTelemetry compiler frontend, 11-bit `!trace` capability, `--otel` / `--no-otel` 0-byte elision, `CAP_SOURCE_DEP` + sparse `O(V + E)` XAO linker purity, and AIR CFG LIFO scope-token verifier suite ([`tests/otel/otel_wave1_compiler_test.aln`](../tests/otel/otel_wave1_compiler_test.aln)).
- **`make test-otel` / `make verify-otel`:** Runs the pure `--caps none --strict-types` OpenTelemetry core
  unit suite ([`tests/otel/otel_core_test.aln`](../tests/otel/otel_core_test.aln) at `-O1` and `-O2`), the
  `OTEL_RAW_V1` header boundary suite ([`raw_guard_boundary_test.aln`](../tests/otel/raw_guard_boundary_test.aln)), the
  whole-domain tests of the sampler, trace context, raw spans and protobuf
  ([`tests/otel/otel_domain_test.aln`](../tests/otel/otel_domain_test.aln)), the
  Layer B OTLP SDK, HTTP/Unix exporter, env config, and pillar-adapter suite
  ([`tests/otel/otel_wave3_sdk_test.aln`](../tests/otel/otel_wave3_sdk_test.aln)), and the OTLP/gRPC over
  HTTP/2 E2E suite ([`tests/otel/otlp_grpc_test.aln`](../tests/otel/otlp_grpc_test.aln)), and verifies the 5
  Init-only Lean proof suites under [`bench/verify/otel/`](../bench/verify/otel/)
  (`OtelContextProofs`, `OtelSamplerProofs`, `OtelProtoProofs`, `OtelRingModel`, `OtelRawGuardProofs`, 227 public / 266 total
  theorems, `0 sorry`, `#print axioms` audited; see
  [OpenTelemetry Design](designs/web/alien-otel-design.md)).
- **`make verify-train`:** Verifies the 3 Init-only Lean 4 proof suites under [`bench/verify/train/`](../bench/verify/train/) (`TrainArenaProofs`, `TrainLoraGrpoProofs`, `diff_planner_check`, 77 public / 77 total theorems, `0 sorry`, `0 native_decide`, `#print axioms` audited; see [AlienTrain-GPU Design](designs/ml/alien-train-gpu-design.md)).
- **`make test-otel-runtime`:** Runs the Layer A OpenTelemetry `--otel` runtime E2E suite across x86-64 (`-O1`/`-O2`/GC64K), `--acr --otel`, AArch64 (`qemu-aarch64`), and Wasm32 (`node`), plus the span ring against a queue ([`tests/otel/otel_ring_test.aln`](../tests/otel/otel_ring_test.aln)), checked OS clock PAL and `--lib` C-host lifecycle/Valgrind suites ([`tests/otel/otel_wave2_runtime_test.aln`](../tests/otel/otel_wave2_runtime_test.aln), [`tests/otel/clock_pal_test.aln`](../tests/otel/clock_pal_test.aln), [`tests/otel/lib_lifecycle_test.aln`](../tests/otel/lib_lifecycle_test.aln)).
- **`make test-os-vault` / `make verify-alienvault`:** Verifies the AlienKey Credential Vault & Blind Agent
  Auth v1 decision kernel ([`lib/os/vault_access.aln`](../lib/os/vault_access.aln), 18 extracted roots),
  stateful v1 kernel ([`lib/os/vault_sm.aln`](../lib/os/vault_sm.aln)), v2 decision kernel
  ([`lib/os/vault_v2_access.aln`](../lib/os/vault_v2_access.aln), 11 extracted roots), stateful v2 kernel
  ([`lib/os/vault_mods/vault_v2_sm.aln`](../lib/os/vault_mods/vault_v2_sm.aln)), v2.1 PQ hybrid decision kernel
  ([`lib/os/vault_pq_access.aln`](../lib/os/vault_pq_access.aln), 7 extracted roots `PQ-0..PQ-6`), and
  extended surfaces decision kernel ([`lib/os/vault_mods/vault_ext_access.aln`](../lib/os/vault_mods/vault_ext_access.aln), 3
  extracted roots `EXT-1..EXT-3`), canonical `AOSVLT1`/`AOSVLT2`/`AOSVP1` codecs and `VV1..VV10` validator
  (`lib/os/vault_{ui_abi,abi,profiles,store_v2}.aln`), companion-subsystem live adapters
  (`lib/os/vault_{whole,browser_v17,browser_v18,ks,wl,kvm_tpm}_bridge.aln`,
  [`lib/os/vault_mods/vault_tls13.aln`](../lib/os/vault_mods/vault_tls13.aln), [`lib/os/vault_mods/vault_ssh.aln`](../lib/os/vault_mods/vault_ssh.aln),
  standalone CLI [`tools/alienkey.aln`](../tools/alienkey.aln)), v2 import/export, COSE hardware
  unlock/`UV=1` Passkeys (`create()` + `get()`), `AOSVLTSYNC1`/`AOSRLY1` & `AOSVLTSYNC2` hybrid
  `ML-KEM-768 + ML-DSA-65` multi-device sync (`lib/os/vault_{import,hw_uv,sync,sync_relay,pq_sync}.aln`),
  70+ single-check mutants, 8-suite byte-mutation fuzzer
  ([`tests/os/vault/run_os_vault_fuzz_test.aln`](../tests/os/vault/run_os_vault_fuzz_test.aln)), independent OpenSSL
  3.5.9 interop, 0 B headless/Stage-1/Browser-Cold modularity
  ([`tests/os/vault/run_os_vault_modularity_test.aln`](../tests/os/vault/run_os_vault_modularity_test.aln)), and 15
  Init-only Lean 4.36.0 proof files under [`bench/verify/vault/`](../bench/verify/vault/)
  (`OsVaultExtracted`, `OsVaultLockDag`, `AlienOsVaultCert`, `OsVaultSafety`, `OsVaultObligations`,
  `OsVaultSmExtracted`, `OsVaultStateSafety`, `OsVaultV2Extracted`, `OsVaultV2Safety`,
  `OsVaultV2SmExtracted`, `OsVaultV2StateSafety`, `OsVaultPqExtracted`, `OsVaultPqSafety`,
  `OsVaultExtExtracted`, `OsVaultExtSafety`, `V1..V20`, `S1..S6`, `V2_1..V2_17`, `VS1..VS8`, `PQ1..PQ11`,
  `EXT1..EXT15`, 184 public / 229 total theorems, `0 sorry` (zero skipped proof steps inside Lean),
  `#print axioms` audited; see [AlienKey Vault Design](designs/os/alien-os-vault-design.md),
  [AlienKey v2 Amendment](designs/os/alien-os-vault-v2-design.md), and
  [AlienKey v2.1 PQ Hybrid Amendment](designs/os/alien-os-vault-v2-pq-design.md)).
- **`make verify-alienboot`:** needs `qemu-aarch64` for the AArch64 legs (skips without it on direct runs, fails with `--no-skip`).
  - Runs [`tests/os/run_os_boot_access_test.aln`](../tests/os/run_os_boot_access_test.aln) `--require-lean`,
    [`tests/os/boot/run_os_boot_sm_test.aln`](../tests/os/boot/run_os_boot_sm_test.aln) `--require-lean`, and
    [`tests/os/boot/run_os_boot_m5_sm_test.aln`](../tests/os/boot/run_os_boot_m5_sm_test.aln) `--require-lean`: checks
    all Appendix D witnesses against the 24 decision roots of
    [`lib/os/boot_mods/boot_access.aln`](../lib/os/boot_mods/boot_access.aln), stateful extraction of
    [`lib/os/boot_mods/boot_sm.aln`](../lib/os/boot_mods/boot_sm.aln) (`OsBootSmExtracted.lean`) backing 68 theorems across
    `OsBootCtlSafety.lean` (19), `OsBootCommitSafety.lean` (17), `OsKeystoreSafety.lean` (17), and
    `OsInitSafety.lean` (15), plus post-v1 extraction of [`lib/os/boot_mods/boot_m5_sm.aln`](../lib/os/boot_mods/boot_m5_sm.aln)
    (`OsBootM5SmExtracted.lean`) backing `OsBootM5Safety.lean` (47) (0 `sorry`, audited via
    `run_verify.aln --verify-acr-file`, column-0 targeted mutant gates, and live production caller links
    across `os.boot_ctl`, `os.boot_commit`, `os.keystore`, `os.init`, `os.keystore_user`, `os.pkg_install`,
    and `os.boot_ops_v2`).
  - Verifies `AlienOsBootCert.lean` freshness against [`lib/os/boot_mods/boot_cert.aln`](../lib/os/boot_mods/boot_cert.aln) and all 4 Init-only Lean modules (`OsBootAccessExtracted`, `OsBootAccessSafety`, `OsBootAccessObligations`, `AlienOsBootCert`; `--alienfs-extract` regenerates extracted AlienOS modules in place).
  - Runs [`tests/os/boot/run_os_bpk_codec_test.aln`](../tests/os/boot/run_os_bpk_codec_test.aln): Appendix C boot-pkg codec vectors ([`os.boot_codec`](../lib/os/boot_mods/boot_codec.aln), [`os.boot_blob`](../lib/os/boot_mods/boot_blob.aln), [`os.boot_sig`](../lib/os/boot_mods/boot_sig.aln), [`os.boot_kdf`](../lib/os/boot_mods/boot_kdf.aln), [`os.boot_policy`](../lib/os/boot_mods/boot_policy.aln)), BlobRef parity, hybrid signature/framing negatives, KDF parity, v1 fixture, and [`tools/scripts/alien-pkg.aln`](../tools/scripts/alien-pkg.aln) end to end.
  - Runs [`tests/os/boot/run_os_vboot_test.aln`](../tests/os/boot/run_os_vboot_test.aln):
    [`lib/os/boot_mods/boot_ctl.aln`](../lib/os/boot_mods/boot_ctl.aln) (Appendix C/B.7 checks, ledgers, selection table, Stage
    1 and kernel transitions, dual-mirror crash cuts, `BootBackend` over `SimMedia` NOR fault injection,
    `FloorPort`, and anchor-copy planner) plus [`lib/os/keystore_mods/keystore_be.aln`](../lib/os/keystore_mods/keystore_be.aln) and
    [`lib/os/keystore_mods/keystore_sim.aln`](../lib/os/keystore_mods/keystore_sim.aln) (Section 6.6 writer table, checked 64-bit
    unsigned counter math, freshness prepare/commit, and indeterminate freeze reconciliation).
  - Runs [`tests/os/boot/run_os_keystore_tpm_s1_test.aln`](../tests/os/boot/run_os_keystore_tpm_s1_test.aln):
    [`lib/os/keystore_mods/keystore_tpm_wire.aln`](../lib/os/keystore_mods/keystore_tpm_wire.aln) and
    [`lib/os/keystore_mods/keystore_tpm_s1.aln`](../lib/os/keystore_mods/keystore_tpm_s1.aln) (Appendix B.12 pinned NV Names for
    163/179/195-byte profiles, CS-7 `KDFa` and `ct-eq` HMAC verify, Section 6.2 (i)-(v), 10-step `PROVISION`
    crash cuts, and `Unseal` + PCR 12 close over an in-process TPM 2.0 emulator; live external `libtpms`
    certification runs in `run_os_keystore_tpm_sim_test.aln` and `run_os_bpk_m5_tpm_sim_test.aln` below).
  - Runs [`tests/os/boot/run_os_stage1_commit_test.aln`](../tests/os/boot/run_os_stage1_commit_test.aln): Appendix B.13 `BootHandoff`/secret-page codecs, Section 6.5 static `ET_EXEC` ELF64 admission, [`lib/os/boot_mods/boot_commit.aln`](../lib/os/boot_mods/boot_commit.aln) (`StoreStatusWord`, `HealthToken`, `C2..C6`/`R0`, phase-2 formatter), and [`examples/alien_os/boot_stage1/stage1.aln`](../examples/alien_os/boot_stage1/stage1.aln) end-to-end Steps 0..10.
  - Runs [`tests/os/boot/run_os_keystore_tpm_test.aln`](../tests/os/boot/run_os_keystore_tpm_test.aln) and
    [`tests/os/boot/run_os_keystore_test.aln`](../tests/os/boot/run_os_keystore_test.aln):
    [`lib/os/keystore_mods/keystore_tpm.aln`](../lib/os/keystore_mods/keystore_tpm.aln) runtime TPM 2.0 `MODE-VENDOR` sessions, pacing,
    hostile-transport freeze, and `os.hal_rot_drv` bridge, plus
    [`lib/os/keystore.aln`](../lib/os/keystore.aln) `KeystoreCap` broker, opaque `crypto_safe` key
    hierarchy, Root 21/`ONESHOT`, `BootOutcome`, and Section 8.6 `AoskAnchor`/genesis.
  - Runs [`tests/os/boot/run_os_init_test.aln`](../tests/os/boot/run_os_init_test.aln):
    [`lib/os/boot_mods/boot_policy.aln`](../lib/os/boot_mods/boot_policy.aln) +
    [`lib/os/boot_mods/boot_policy_wire.aln`](../lib/os/boot_mods/boot_policy_wire.aln) authoritative
    `AOSP1`/`AOSN1`/`AOSH1`/`AOSD1` companion decoders and cross-policy validators,
    [`lib/os/init.aln`](../lib/os/init.aln) declarative `os.init` supervisor core (Roots 8 and 16..20, Kahn
    order, health set, quarantine claims, runtime `AOSV1` chain),
    [`lib/os/init_pkg.aln`](../lib/os/init_pkg.aln) verified launch gate, `X19-M13` companion cut,
    `X19-M7`/`Z19-M3` decoder binding, resource broker, and `alien-pkg` companion/`--strict-runtime` checks.
  - Runs
    [`bench/verify/os/run_boot_protocol_model_check.aln`](../bench/verify/os/run_boot_protocol_model_check.aln)
    `--check`, [`tests/os/boot/run_os_bpk_fuzz_test.aln`](../tests/os/boot/run_os_bpk_fuzz_test.aln),
    [`tests/os/boot/run_os_bpk_tcb_mir_test.aln`](../tests/os/boot/run_os_bpk_tcb_mir_test.aln),
    [`tests/run_os_bpk_ota_tls_test.aln`](../tests/run_os_bpk_ota_tls_test.aln),
    [`tests/os/boot/run_os_bpk_real_validation_test.aln`](../tests/os/boot/run_os_bpk_real_validation_test.aln),
    [`tests/os/boot/run_os_keystore_tpm_sim_test.aln`](../tests/os/boot/run_os_keystore_tpm_sim_test.aln),
    [`tests/os/boot/run_os_bpk_m5_tpm_sim_test.aln`](../tests/os/boot/run_os_bpk_m5_tpm_sim_test.aln),
    [`tests/os/boot/run_os_bpk_kvm_test.aln`](../tests/os/boot/run_os_bpk_kvm_test.aln),
    [`tests/os/boot/run_os_bpk_spine_test.aln`](../tests/os/boot/run_os_bpk_spine_test.aln), and
    [`tests/os/boot/run_os_bpk_m5_test.aln`](../tests/os/boot/run_os_bpk_m5_test.aln): exhaustive 5-protocol BFS
    crash/power-cut model checker with mutant gates (`boot_protocol_model_evidence.json`), 12-decoder seeded
    binary fuzzer + C11 differential wire parity, core TCB `build/alien-ir-verify` MIR gate, live loopback
    TLS 1.3 `AOSUPD1` OTA-to-`BootCommitSvc` E2E, live Node v24 Wasm32 `AOSKW1` OPFS/WebCrypto (`AES-GCM`) +
    `qemu-aarch64` native & freestanding execution, live TCG `libtpms` TPM 2.0 hostile-transport (`L1..L11`)
    and shared `AOSHF-AGG1` super-root (`LM1..LM6`) certification, bare-metal `/dev/kvm` Stage-1 fixture +
    `libtpms` CRB MMIO (incl. `K8` `MODE-RECOVERY=3`, `K9` `AOSPV2`, and `K10` zero-libc
    `x86_64-none`/`aarch64-none` ELFs), live cross-subsystem spine wiring
    ([`lib/os/keystore_mods/keystore_fs_bridge.aln`](../lib/os/keystore_mods/keystore_fs_bridge.aln),
    [`lib/os/init_ui_bridge.aln`](../lib/os/init_ui_bridge.aln), 2-module Wasm32 handoff, compiled native
    `build/alien-pkg` v1 + post-v1 `inspect`/`install-verify`/`rotate-pub`/`ota-stage`/`board-qual` CLI),
    and post-v1 unit/integration suites.
  - Runs [`tests/os/boot/run_os_bpk_modularity_test.aln`](../tests/os/boot/run_os_bpk_modularity_test.aln) (accepts
    `--no-build` and `--base-ref <ref>`, rejecting invalid flags; override via
    `BPK_MODULARITY_BASE_REF=<ref>`): Section 2.1 LOC caps and `try-parse-lisp` AST direct-import
    allowlists, recursive Section 2.2/2.3 closure rules across `Stage1`/`T0`/`T1-offline`/`T1-udp`/`T2-HOST`
    (`os.net_host_loop`)/`T2-native-noTPM` (`os.net_native_loop` + `os.fs_core`)/`T2-TPM`
    (`os.net_native_loop` + `os.fs_crypto`)/`T3-Wasm`/`T3-HW` (incl. T2 desktop `os.ui_*`, `os.fs_crypto*`,
    and runtime host-tool `os.boot_cert` prohibitions), recursive plain/dotted entry-dir closure shadow
    audit + Stage 1 AST `os.sys` trap scan, 17 negative rule probes + dotted-shadow regression, 10 live
    ELF64 `-O2 -g` relocatable header (`e_ehsize=64`, `SHN_XINDEX` rejected) & full-section-extent
    `SHT_SYMTAB`/`.text` probes (including real `examples/alien_os/boot_stage1/stage1.aln` +
    `os.keystore_tpm_s1`, `T1-udp`, `T2-HOST`, `T2-native-noTPM`, `T2-TPM`, and `T3-HW`), tree-shaken Stage
    1 binary trap and module-ban audit (`0` linked `os.sys` trap symbols), strictly ascending non-empty
    Wasm32 `name`-section + full Table-limits-bounded slot-1 Element-section complement-bijection
    closure-trampoline bytecode + malformed custom-section rejection + byte-for-byte non-custom
    `--wasm-strip` parity (`name` removal verified) audit + live Node.js instantiation of `s1_tree.wasm` and
    execution of [`examples/alien_os/bpk_wasm.aln`](../examples/alien_os/bpk_wasm.aln) (P2
    auth-before-parse + Root 3 + derived-`entry_mask` Root 14 + board `aosh1` pin + zero
    `aosn1`/`aosp1`/`aosbs1`/`aosd1` + `InitPolicy` header + v1 `source_kind`/`session_scope`/1-service
    shape + empty `fs`/`net`/`ipc`/`ui` + 11 full / 25 isolated = 36 negative regressions), and `env -i`
    allowlisted `LC_ALL=C` bpk-scoped working-tree (`--ignored=matching`) + `ls-files` hidden-flag +
    qualified `refs/remotes/origin/main` NUL-delimited `CRYPTO_HITS = 0` check (pure crypto-owner diffs
    `[SKIP]` matching AlienFS) + 10 isolated scratch-git fixtures (incl. unambiguous short `main`,
    branch/tag collision, `assume-unchanged` hidden edit, git-ignored crypto addition, pure-crypto skip, and
    mixed bpk+crypto failure).
  - See [AlienOS Boot, Packages & Keystore Design](designs/os/alien-os-boot-pkg-keystore-design.md).
- **`make bench-alienboot`:** Runs, from the repository root, [`bench/alien_os/run_bpk_bench.aln`](../bench/alien_os/run_bpk_bench.aln)
  (native x86-64 `-O2` 19-metric [`bpk_bench.aln`](../bench/alien_os/bpk_bench.aln) incl. all 5 individual
  scalar roots, 64-service Kahn start plan, 16-root post-v1 SM kernel & tri-signed `AOSPR1` verify,
  `wasm32-web` benchmark [`bpk_bench_wasm.aln`](../bench/alien_os/wasm/bpk_bench_wasm.aln) on Node, live Node
  instantiation of `s1_tree.wasm`, per-image 10 ELF64 + 2 Wasm32 linked crypto-byte probes, writing
  [`bench/alien_os/bpk_results.json`](../bench/alien_os/bpk_results.json) and Light/Dark SVGs
  [`bpk_bench_light.svg`](../bench/alien_os/bpk_bench_light.svg) /
  [`bpk_bench_dark.svg`](../bench/alien_os/bpk_bench_dark.svg); invoke
  `bench/alien_os/run_bpk_bench.aln --out-dir <dir>` directly to write to a scratch directory without
  modifying tracked files).
- **`make verify-alienhal`:**
  - Runs [`tests/os/run_os_dev_access_test.aln`](../tests/os/run_os_dev_access_test.aln) `--require-lean`: verifies runtime parity of all 28 roots of [`lib/os/dev_access.aln`](../lib/os/dev_access.aln) with `H1..H27` (117 witnesses, 112,000 mutation and 136,432 exhaustive checks, Root 1 parity with `os-acc-chain-alive`), the `V1..V12` validator, `AOSH1` digests, `AlienOsDevCert.lean` freshness, and the `DevOutcome` ABI ([`lib/os/dev.aln`](../lib/os/dev.aln)).
  - Audits all 4 Init-only Lean 4 modules (`OsDevAccessExtracted`, `OsDevAccessSafety`, `OsDevAccessObligations`, `AlienOsDevCert`; regenerate via `--alienhal-extract`) and runs 12 negative mutation tests.
  - Then runs pure HW-HAL suites
    [`tests/os/hal/run_alienhal_platform_test.aln`](../tests/os/hal/run_alienhal_platform_test.aln),
    [`tests/os/hal/run_os_hal_core_test.aln`](../tests/os/hal/run_os_hal_core_test.aln),
    [`tests/os/hal/run_alienhal_rot_test.aln`](../tests/os/hal/run_alienhal_rot_test.aln),
    [`tests/os/hal/run_alienhal_bus_test.aln`](../tests/os/hal/run_alienhal_bus_test.aln),
    [`tests/os/hal/run_alienhal_brokers_test.aln`](../tests/os/hal/run_alienhal_brokers_test.aln) (model-first
    time/power brokers), [`tests/os/hal/run_alienhal_flash_test.aln`](../tests/os/hal/run_alienhal_flash_test.aln)
    (v1 read-only raw-flash reader, `boot-slot-read`, and Section 6.5 RAM `FsBackend`),
    [`tests/os/hal/run_alienhal_auth_rng_test.aln`](../tests/os/hal/run_alienhal_auth_rng_test.aln) (Roughtime
    draft-12, quorum, Root 14 X.509, `os.rng` SP 800-90B/DRBG, consented power transitions and `T3-Wasm`
    host bridge), [`tests/os/hal/run_alienhal_drivers_test.aln`](../tests/os/hal/run_alienhal_drivers_test.aln)
    (NVMe, overwritable `FsBackend`, joint NIC `LinkBackend` fault-join, xHCI, HID, `inputd`, and
    sensors/capture permits/speaker),
    [`tests/os/hal/run_alienhal_integration_test.aln`](../tests/os/hal/run_alienhal_integration_test.aln) (4-leg
    cross-subsystem integration across `os.input`/`os.consent`, `os.net_*`, `os.keystore_tpm*`, and
    `os.fs_*`), [`tests/os/hal/run_os_hal_capstone_a64_test.aln`](../tests/os/hal/run_os_hal_capstone_a64_test.aln)
    (Capstone Unified AArch64 `CAPSTONE-A64-V1` 13-leaf Typed Alien-S GICv3/VirtIO-MMIO MIR/provenance/live
    `qemu-aarch64` parity and full Tier-2 EL1 kernel link gate; pass
    `OS_HAL_A64_ARGS="--require-a64-user --require-a64-link"` to fail closed on missing optional AArch64
    tools), and
    [`tests/os/hal/run_os_hal_freestanding_t0_test.aln`](../tests/os/hal/run_os_hal_freestanding_t0_test.aln)
    (bare-metal `x86-64-none` and `aarch64-none` `T0` freestanding ELF64 builder
    [`examples/alien_os/hal/t0_freestanding_build.aln`](../examples/alien_os/hal/t0_freestanding_build.aln),
    `.text <= 24 KiB`, `.rodata+.data+.bss <= 8 KiB`, mechanical static stack `<= 4 KiB`, `0`
    undefined/forbidden/outside-allowlist symbols, live x86-64 + `qemu-aarch64` 15-root `os.dev_access`
    parity, and 9 negative self-tests; see
    [AlienOS Hardware HAL & Universal Device Brokers](designs/os/alien-os-hw-hal-design.md)).
- **`make test-os-hal`:**
  - Builds [`lib/os/hal_mods/hal_types.aln`](../lib/os/hal_mods/hal_types.aln) (`--caps none --strict-types`),
    [`lib/os/hal_mods/hal_leaf.aln`](../lib/os/hal_mods/hal_leaf.aln), [`lib/os/hal_mods/hal_core.aln`](../lib/os/hal_mods/hal_core.aln),
    `lib/os/hal_mods/hal_{uart,gpio,spi,i2c,dma,spinor,spinand,sim_bus,fdt,acpi}.aln`,
    `lib/os/hal_mods/hal_{pci,iommu,sim_plat,gic,psci}.aln`, `lib/os/hal_mods/hal_{tpm,otp,stage1,rot_drv}.aln`,
    [`lib/os/time.aln`](../lib/os/time.aln), [`lib/os/time_auth.aln`](../lib/os/time_auth.aln),
    [`lib/os/rng.aln`](../lib/os/rng.aln), [`lib/os/power.aln`](../lib/os/power.aln),
    [`lib/os/power_xn.aln`](../lib/os/power_xn.aln),
    [`lib/os/hal_mods/hal_flash_ro.aln`](../lib/os/hal_mods/hal_flash_ro.aln),
    [`lib/os/hal_mods/hal_flash.aln`](../lib/os/hal_mods/hal_flash.aln),
    [`lib/os/hal_mods/hal_sim_flash.aln`](../lib/os/hal_mods/hal_sim_flash.aln),
    [`lib/os/hal_mods/hal_nvme.aln`](../lib/os/hal_mods/hal_nvme.aln), [`lib/os/hal_mods/hal_sim_dev.aln`](../lib/os/hal_mods/hal_sim_dev.aln),
    and `lib/os/hal_mods/hal_{xhci,hid,inputd,sensor}.aln` (`--caps none`), and runs
    [`tests/os/hal/run_os_hal_core_test.aln`](../tests/os/hal/run_os_hal_core_test.aln),
    [`tests/os/hal/run_alienhal_platform_test.aln`](../tests/os/hal/run_alienhal_platform_test.aln),
    [`tests/os/hal/run_alienhal_rot_test.aln`](../tests/os/hal/run_alienhal_rot_test.aln),
    [`tests/os/hal/run_alienhal_bus_test.aln`](../tests/os/hal/run_alienhal_bus_test.aln),
    [`tests/os/hal/run_alienhal_brokers_test.aln`](../tests/os/hal/run_alienhal_brokers_test.aln) (model-first
    time/power brokers), [`tests/os/hal/run_alienhal_flash_test.aln`](../tests/os/hal/run_alienhal_flash_test.aln)
    (v1 read-only raw-flash reader, `boot-slot-read`, and Section 6.5 RAM `FsBackend`),
    [`tests/os/hal/run_alienhal_auth_rng_test.aln`](../tests/os/hal/run_alienhal_auth_rng_test.aln),
    [`tests/os/hal/run_alienhal_drivers_test.aln`](../tests/os/hal/run_alienhal_drivers_test.aln) (NVMe,
    overwritable `FsBackend`, joint NIC `LinkBackend` fault-join, xHCI, HID, `inputd`, and sensors/capture
    permits/speaker), and
    [`tests/os/hal/run_alienhal_integration_test.aln`](../tests/os/hal/run_alienhal_integration_test.aln)
    (cross-subsystem integration across desktop input/consent, networking `LinkBackend`/entropy,
    Root-of-Trust TPM/OTP/keystore, and AlienFS NVMe/RamFs storage).
  - Runs [`tests/os/hal/run_os_hal_leaf_test.aln`](../tests/os/hal/run_os_hal_leaf_test.aln) (`BusOp` codec, `HalDmaWin` packer, 15 unprivileged and 20 x86-64 / 21 AArch64 privileged Typed Alien-S leaves verified with `alien-ir-verify --strict-unpriv` / `xa-air-verify-mod-opts`, zero-safepoint AIR checks, `hal_a64_dma_sync` mutants, live x86-64 and `qemu-aarch64` MMIO/watchdog/DMA/counter/PIO/FwCall legs; `i6300ESB` refused via `EXEC-ERR-NOSYS`).
  - Runs [`tests/os/hal/run_os_hal_modularity_test.aln`](../tests/os/hal/run_os_hal_modularity_test.aln) (manifests,
    recursive import closures, forbidden imports, native ELF / `wasm32-web` probe sizes and symbol audits of
    [`examples/alien_os/hal/build_hal.aln`](../examples/alien_os/hal/build_hal.aln), and rename-aware
    zero-crypto-edit check; not part of `make verify`),
    [`tests/os/hal/run_os_hal_freestanding_t0_test.aln`](../tests/os/hal/run_os_hal_freestanding_t0_test.aln)
    (bare-metal `x86-64-none` + `aarch64-none` `T0` freestanding ELF64 footprint, stack, MIR, provenance,
    and live parity suite), and [`bench/alien_os/alienhal_bench.aln`](../bench/alien_os/alienhal_bench.aln)
    `--check` (JSON schema, Light/Dark SVGs, and live Alien vs. C11 parity). See
    [AlienOS Hardware HAL & Universal Device Brokers](designs/os/alien-os-hw-hal-design.md).
  - Runs [`tests/os/linux/test_linux_sys.aln`](../tests/os/linux/test_linux_sys.aln): verifies the `als_linux_*` system-call
    leaves for x86-64 and AArch64, compares their numbers with a table, links them with an Alien test program into static
    ELF files without C or libc, and runs these natively and in `qemu-aarch64`.
  - Runs [`tests/os/run_os_linux_a64_static_test.aln`](../tests/os/run_os_linux_a64_static_test.aln) with `--tls-only`:
    checks that the static ELF linker skips an unreferenced empty `.tbss` and rejects every other allocated TLS or compressed section.
- **`make bench-alienhal`:** Runs [`bench/alien_os/alienhal_bench.aln`](../bench/alien_os/alienhal_bench.aln) (full Section 10 HW-HAL benchmark suite: native x86-64 `-O2`, Typed Alien-S S2 `TimePage` seqlock leaf, Wasm32 `-O2`, C11 `-O3` twin, linked-delta footprints, writing [`bench/alien_os/alienhal_results.json`](../bench/alien_os/alienhal_results.json) and responsive Light/Dark SVGs).
- **`make bench-aliennet`:** Runs [`bench/os_net/run_bench.aln`](../bench/os_net/run_bench.aln) (AlienOS
  Networking v3 Section 8 comparative benchmark suite: pinned 1-core userspace TCP ring, provenance
  loopback, HTTP/1.1/2/3 codecs vs Go `net/http`, live TLS 1.3 vs OpenSSL 3 BIO, uniform `smaps_probe`
  whole-process `Rss`/`Pss`, and Wasm32 + `web_net_bridge.mjs` bundle sizes; writes
  [`bench/os_net/results.json`](../bench/os_net/results.json) and responsive Light/Dark SVGs under
  `docs/assets/bench/os/os-net-{1,2}-{light,dark}.svg`; pass `--check` to verify freshness).
- **`make test-os-unified`:**
  - Runs [`tests/os/run_os_unified_test.aln`](../tests/os/run_os_unified_test.aln): builds the AlienOS unified SMP and Ring-3 x86-64 kernel ([`examples/alien_os/unified_x64/build_unified.aln`](../examples/alien_os/unified_x64/build_unified.aln)) and enforces the `alien-ir-verify` MIR gate (`60/60` unprivileged x86-64/AArch64 `--strict-unpriv`, `6/6` x86-64 D4a dual gate, tamper/fake-verifier cases).
  - Checks pre-KVM ELF64/CLI/regular-file/`EXIT_NO_KVM` guards and runs live `/dev/kvm` checks (AC/DF/UMIP, `--nosmap`/`--noumip`, watchdog, preemption, TLB shootdown, XSAVE FPU isolation, VirtIO-Blk/Net/GPU/Input, Cap32, moved-page IPC, and 12 rogue fault modes).
- **`make test-os-capstone`:**
  - Runs [`tests/run_os_capstone_test.aln`](../tests/run_os_capstone_test.aln) `--require-kvm`: verifies the AlienOS Capstone certified-boot, `FloorPort`, two-cut quiescence reaper, `IpcDesc32` / `ReplyTicket`, and AlienFS-on-VirtIO-Blk stack.
  - Runs offline peer policy + `SIG-HYBRID-1` packer self-tests, the `43/43` x86-64/AArch64 `--strict-unpriv` MIR + differential leaf gate, live 4-vCPU `/dev/kvm` verified boot + persistence + cold-reboot controls, `NEG-1` / `NEG-2` / `NEG-3` / `NEG-7D` / `NEG-8` adversarial tests, and strict VMM CLI checks.
- **`make verify-interlock`:** Runs [`tests/os/run_interlock_verify_test.aln`](../tests/os/run_interlock_verify_test.aln) `--require-lean`: kernel-checks the Init-only hardware sensor-interlock FSM proofs in [`bench/verify/interlock/InterlockFsm.lean`](../bench/verify/interlock/InterlockFsm.lean) (**8 public / 12 total** theorems, `#print axioms` audited), compiled-vs-Lean 288-entry transition-table parity, and a one-byte tamper gate (also run by `make verify`).
- **`make verify-os-ui`:**
  - Runs [`tests/run_os_ui_access_test.aln`](../tests/run_os_ui_access_test.aln) `--require-lean`,
    [`tests/os/desktop/run_os_ui_hw_sm_test.aln`](../tests/os/desktop/run_os_ui_hw_sm_test.aln) `--require-lean`,
    [`tests/os/desktop/run_os_ui_proto_sm_test.aln`](../tests/os/desktop/run_os_ui_proto_sm_test.aln) `--require-lean`,
    [`tests/os/desktop/run_os_ui_media_comp_sm_test.aln`](../tests/os/desktop/run_os_ui_media_comp_sm_test.aln)
    `--require-lean`, [`tests/os/desktop/run_os_ui_v2_sm_test.aln`](../tests/os/desktop/run_os_ui_v2_sm_test.aln)
    `--require-lean`, and [`tests/os/desktop/run_os_ui_end2end_test.aln`](../tests/os/desktop/run_os_ui_end2end_test.aln)
    `--require-lean`: evaluates 34 Appendix D witnesses, boundary/differential/fuzz mutations of the 18
    desktop roots in [`lib/os/ui_access.aln`](../lib/os/ui_access.aln), `AOSD1` and Appendix B.2 vectors of
    [`lib/os/ui_mods/ui_profiles.aln`](../lib/os/ui_mods/ui_profiles.aln), `AlienOsDesktopCert.lean` freshness
    ([`lib/os/ui_mods/ui_cert.aln`](../lib/os/ui_mods/ui_cert.aln)), `AOSP1`/SHA-256 pins, live runtime parity for the
    wrapper ([`lib/os/ui_hw_sm.aln`](../lib/os/ui_hw_sm.aln)), protocol
    ([`lib/os/ui_proto_sm.aln`](../lib/os/ui_proto_sm.aln)), media
    ([`lib/os/media_sm.aln`](../lib/os/media_sm.aln)), compositor
    ([`lib/os/ui_comp_sm.aln`](../lib/os/ui_comp_sm.aln)), session
    ([`lib/os/ui_session_sm.aln`](../lib/os/ui_session_sm.aln)), and V2 shell
    ([`lib/os/ui_v2_sm.aln`](../lib/os/ui_v2_sm.aln)) state-machine roots.
  - Verifies all 17 Lean 4 modules (`OsUiAccess{Extracted,Safety,Obligations}`, `AlienOsDesktopCert`, `OsUiHwSm{Extracted,Safety}`, `OsUiProtoSm{Extracted,Safety}`, `OsUiMediaSm{Extracted,Safety}`, `OsUiCompositor{Extracted,Safety}`, `OsUiSessionSm{Extracted,Safety}`, `OsUiV2Sm{Extracted,Safety}`, and `AlienOsDesktopEndToEnd`, **573 public / 750 total** theorems, `0 sorry`) via `run_verify.aln --verify-acr-file`, plus gate negatives and semantic mutations (see [AlienOS Desktop Shell Specification](designs/os/alien-os-desktop-shell-design.md) and [Desktop Shell V2 Design](designs/os/alien-os-desktop-v2-design.md)).
- **`make test-os-desktop`:** Runs [`tests/run_os_ui_access_test.aln`](../tests/run_os_ui_access_test.aln)
  (Lean gate optional), [`tests/os/desktop/run_os_ui_hw_sm_test.aln`](../tests/os/desktop/run_os_ui_hw_sm_test.aln) (33-root
  wrapper state-machine parity + Lean gate optional),
  [`tests/os/desktop/run_os_ui_proto_sm_test.aln`](../tests/os/desktop/run_os_ui_proto_sm_test.aln) (19-root Section
  3.3/4.2/7.7 protocol state-machine parity + Lean gate optional),
  [`tests/os/desktop/run_os_desktop_test.aln`](../tests/os/desktop/run_os_desktop_test.aln) (`DISP`, `INPUT`, `WM`, `SHELL`,
  `LOCK`, `MOD`, `JSON-LITE`),
  [`tests/os/desktop/run_os_desktop_svc_test.aln`](../tests/os/desktop/run_os_desktop_svc_test.aln) (`CONSENT`, `PICKER`,
  `MEDIA`, `SYS`, `LOCK`, `DISP` fences, `INSPECT`, `MOD`, `HARDENING`),
  [`tests/os/desktop/run_os_desktop_hw_test.aln`](../tests/os/desktop/run_os_desktop_hw_test.aln) (`P3`, `P7`, `P6`,
  `LOCK`/`P8`/`KS`, `MOD`),
  [`tests/os/desktop/run_os_desktop_hw_kvm_test.aln`](../tests/os/desktop/run_os_desktop_hw_kvm_test.aln) (Appendix B.5
  `T3-HW` profile vector, VirtIO-GPU PPM verifier, and live `1280x800` `/dev/kvm` Ring-3 CR3 isolation,
  LAPIC preemption, TPM 2.0 CRB NV anti-rollback, and VirtIO-Input pointer confinement checks when
  `/dev/kvm` is accessible),
  [`tests/os/run_os_desktop_dsp_bench_test.aln`](../tests/os/run_os_desktop_dsp_bench_test.aln) (audio DSP
  bench report, command-line, pin and malformed-kernel failures, and planted worklet, bridge and browser bugs;
  needs Node, ignores installed Playwright packages, and
  `--live-browser` adds real Chromium),
  [`examples/alien_os/desktop/apps/test_desktop_apps.aln`](../examples/alien_os/desktop/apps/test_desktop_apps.aln),
  [`examples/alien_os/desktop/render_showcase_gif.aln`](../examples/alien_os/desktop/render_showcase_gif.aln)
  `--check`, [`tests/os/fs/run_alienfs_desktop_sync_test.aln`](../tests/os/fs/run_alienfs_desktop_sync_test.aln) (runs
  Node >= 24 E2E when available, skipping honestly otherwise; `make test-os-desktop-browser` requires Node +
  Chromium), and
  [`examples/alien_os/desktop/build_desktop.aln`](../examples/alien_os/desktop/build_desktop.aln) +
  [`tests/web/desktop_e2e_test.aln`](../tests/web/desktop_e2e_test.aln) +
  [`tests/web/desktop_media_v2_e2e.aln`](../tests/web/desktop_media_v2_e2e.aln) (via shared
  [`desktop_e2e_shim.mjs`](../tests/web/desktop_e2e_shim.mjs); 15 Node v24 groups incl.
  `publish_pages.aln` + live Headless Chromium interactive gate + 13 V2-T7(d) media groups).
- **`make test-os-wasm`:** Runs
  [`examples/alien_os/test_os_fuzz.aln`](../examples/alien_os/test_os_fuzz.aln),
  [`examples/alien_os/test_os_wasm.aln`](../examples/alien_os/test_os_wasm.aln),
  [`tests/os/boot/run_os_bpk_bench_wasm_test.aln`](../tests/os/boot/run_os_bpk_bench_wasm_test.aln) (the boot,
  package and keystore Wasm32 benchmark's own checks), builds the `/os/` Wasm32
  demo bundle via [`examples/alien_os/build_os_wasm.aln`](../examples/alien_os/build_os_wasm.aln), and runs
  [`tests/web/os_wasm_e2e_test.aln`](../tests/web/os_wasm_e2e_test.aln) (via
  [`os_wasm_ops.aln`](../tests/web/os_wasm_ops.aln) +
  [`desktop_e2e_shim.mjs`](../tests/web/desktop_e2e_shim.mjs)) (Capstone V2/V2.1 vTPM 2.0, `KeystoreCap`,
  `AOSKBLK1` CoW, `NEG-11`/`NEG-12` checks, CSP hash pins, byte-size ratchets, and optional Headless
  Chromium E2E).
- **`make verify-audio-rt`:**
  - Runs [`tests/audio_rt/run_audio_rt_tests.aln`](../tests/audio_rt/run_audio_rt_tests.aln)
    `--lean-only --require-lean`: checks byte-exact freshness of `AdspCertificates.lean`
    ([`audio_rt.cert`](../lib/audio_rt/cert.aln) + `AdspModel.lean.in` + six certified kernel sections) and
    `AdspHelpers.lean` (extracted from [`lib/audio_rt/voice_alloc.aln`](../lib/audio_rt/voice_alloc.aln);
    regenerate both with `bench/verify/audio_rt/gen_certs.aln --write`).
  - Validates source rules, required theorems (`voice_alloc_unique`, `voice_alloc_bounded`, `voice_alloc_steals_oldest`, 48 shared-model and 18 per-kernel theorems), frozen contracts (`AdspContract.txt` with 20 negatives; `AdspHelpersContract.txt` with 8 negatives), and runs `run_verify.aln --verify-acr-file` (**175 public** theorems: 151 Init-only + 5 over the native shims + 19 `AlienPrelude`, 100% axiom-audited, rejecting `sorry`/dropped axioms/broken proofs, plus emitted zero-step, `SIf`, and deep straight-line certificate compilation). Fails closed without `lean`.
- **`make verify-ml-mobile`:**
  - Runs [`bench/verify/ml_mobile/check_manifest.aln`](../bench/verify/ml_mobile/check_manifest.aln) on the
    ten `ml_mobile` Lean 4 files (five typed extracts and five companions): verifies the pinned
    Lean 4.36.0 version + commit in
    [`bench/verify/ml_mobile/theorems.txt`](../bench/verify/ml_mobile/theorems.txt) and byte-exact
    `alien-lean --typed --import-prelude` extraction freshness of
    [`verify_quant.aln`](../bench/verify/ml_mobile/verify_quant.aln),
    [`verify_layout.aln`](../bench/verify/ml_mobile/verify_layout.aln),
    [`verify_control.aln`](../bench/verify/ml_mobile/verify_control.aln),
    [`verify_plan.aln`](../bench/verify/ml_mobile/verify_plan.aln), and
    [`verify_vision.aln`](../bench/verify/ml_mobile/verify_vision.aln) on single-read private snapshots.
    Run the vector checker with `build/alien-run --lib-dir lib --lib-dir bench/verify` so the runtime
    library takes precedence over verification-only contracts. Both pin checkers use the
    [shared Lean anchors](../bench/verify/ml_anchors/verify_ml_anchors.aln) outside the runtime library.
  - Runs `run_verify.aln --verify-acr-file` with exact public-theorem counts (`0 sorry`, zero skipped proof steps
    inside Lean, standard axioms only). The gate pins the kernel-elaborated SHA-256 closures of all
    **132 public** theorems: 33 generated specifications, two generated representation bridges, 44 quantization
    and layout theorems, 19 control theorems, 22 Plan theorems and 12 Vision theorems. The **179 total** include
    47 private helpers. All five companions retain live pins. Existing manifest IDs survive module renames.
    Plan retains pinned-model evidence for its original 21 obligations and adds `scratch_alignment_agrees` over
    `MlMobilePlanTypedExtracted`. The `verify_plan.aln` projections are model-level with no direct production
    callers. Retiring the last four `debt:*` rows leaves zero under `bench/verify/ml_mobile/` in the
    [structural lock](../bench/verify/proof_value.lock); this is not a per-theorem production guarantee.
  - Replays quantization, layout and scratch vectors in both `Int` and `Int64`. Scratch checks compare the
    projection with `per-thread-scratch` and, on supported Linux hosts, with native `ampk_view_scratch` on
    three META prefixes (including an already-aligned 3,072-byte vision request). The manifest runs 18
    self-tests and requires `lean`.
  - Runs the ten file audits, the self-tests and the replay in parallel worker processes, each with its own build
    directory, and prints their output in a fixed order. The default is a quarter of the CPUs, at least 2 workers. Set
    `MLM_TEST_JOBS` or `VERIFY_JOBS` to a whole number from 1 to change it. The gate never runs more than 16 workers or
    more than there are CPUs, so one CPU gets one worker. An empty variable counts as not set. Any other setting is an
    error, even when `--jobs` or the other variable overrides it.
  - Lean elaborates no proof file that the static gate of `run_verify.aln` has not passed, since elaboration runs
    `#eval` and other commands. This also holds for the replay, the self-tests and `--print-hashes`.
  - Every audit worker must print its exact result line, and the Vision worker the result line of its native replay too.
    The gate checks these lines against the files in `theorems.txt` and counts its totals from them. It also needs the
    result lines of the vision and vector replays, once each, whatever its own list of jobs says. A skip in any worker
    turns the final `[PASS]` into `[PASS-WITH-SKIPS]`.
  - Only the worker modes (`--audit-one`, `--self-test-part` and `--replay-vectors`) accept `--prelude-dir`. The full
    gate, `--self-test` and `--print-hashes` check the tracked preludes, so they refuse it.
  - A Lean file without obligations in `theorems.txt` is an error in every mode, including `--audit-one` and
    `--print-hashes`. So are unknown or repeated options and options without their value.
  - [Control vectors](../bench/verify/ml_mobile/control_vectors.aln) compare fresh Lean results with Pure Alien
    on 154 transitions, three traces and 53 boundaries. The native probe checks Whisper, BPE and sampling,
    including byte-boundary suppression and heap ties. The self-test requires 28 native kills, one re-extracted
    sampler limit kill and a clean replay.
  - On Linux x86-64 and AArch64, Clang and `ld.lld` enable byte-exact KV writes and native control replay
    without GNU `ld`. The native bounds replay checks the Plan theorem with compiler-certified stack caps and
    a fallback charge backed by the decoded-object audit in the kernel build suite. Set `MLM_CLANG` and `LLD`
    or use Clang as `CC`.
    The checker searches `PATH` for unversioned tools and numbered drivers such as `clang-18` and `ld.lld-18`.
    Missing tools cause `[SKIP]` and `[PASS-WITH-SKIPS]` locally. To require the live checks as in
    `lean-verify` CI, run `make verify-ml-mobile MLM_REQUIRE_NATIVE=1` or pass `--require-native`
    to the vector checker. Compilation, linking and differential failures are never skips.
    The self-test must catch an off-by-one KV write and the loss of Q4_K scale bit 3.
  - On Linux x86-64, Make passes `--require-replay` to the manifest checker. The [vision replay](../bench/verify/ml_mobile/vision_replay.aln)
    links each control and mutant with the [Pure Alien ELF linker](../bench/alien_os/uk_web/uk_elf_link.aln), without GNU `ld`.
    Compile or link failures never count as kills. Without the flag, unsupported hosts report `[SKIP]` and `[PASS-WITH-SKIPS]`.
- **`make verify-aliennet`:**
  - Runs [`tests/run_os_net_access_test.aln`](../tests/run_os_net_access_test.aln) `--require-lean`,
    [`tests/os/net/run_os_net_wl_access_test.aln`](../tests/os/net/run_os_net_wl_access_test.aln)
    `--require-lean`,
    [`tests/os/net/run_aliennet_l2l3_test.aln`](../tests/os/net/run_aliennet_l2l3_test.aln),
    [`tests/os/net/run_aliennet_dns_test.aln`](../tests/os/net/run_aliennet_dns_test.aln),
    [`tests/os/net/run_aliennet_test.aln`](../tests/os/net/run_aliennet_test.aln),
    [`tests/os/net/run_aliennet_pipe_test.aln`](../tests/os/net/run_aliennet_pipe_test.aln),
    [`tests/os/net/run_aliennet_flow_test.aln`](../tests/os/net/run_aliennet_flow_test.aln),
    [`tests/os/net/run_os_net_proto_test.aln`](../tests/os/net/run_os_net_proto_test.aln),
    [`tests/os/net/run_os_net_v3_policy_test.aln`](../tests/os/net/run_os_net_v3_policy_test.aln),
    [`tests/os/net/run_os_net_tcp_srv_test.aln`](../tests/os/net/run_os_net_tcp_srv_test.aln),
    [`tests/os/net/run_os_net_dualstack_test.aln`](../tests/os/net/run_os_net_dualstack_test.aln),
    [`tests/os/net/run_os_net_modularity_test.aln`](../tests/os/net/run_os_net_modularity_test.aln),
    [`tests/os/net/run_aliennet_integration_test.aln`](../tests/os/net/run_aliennet_integration_test.aln),
    [`tests/os/net/run_aliennet_mock_test.aln`](../tests/os/net/run_aliennet_mock_test.aln),
    [`tests/os/net/run_aliennet_flow_exec_test.aln`](../tests/os/net/run_aliennet_flow_exec_test.aln),
    [`tests/os/net/run_aliennet_fuzz_test.aln`](../tests/os/net/run_aliennet_fuzz_test.aln),
    [`tests/os/net/run_os_net_tcp_test.aln`](../tests/os/net/run_os_net_tcp_test.aln),
    [`tests/os/net/run_os_net_hal_link_test.aln`](../tests/os/net/run_os_net_hal_link_test.aln),
    [`tests/os/net/run_os_net_browser_tab_test.aln`](../tests/os/net/run_os_net_browser_tab_test.aln),
    [`tests/run_os_net_tls_native_test.aln`](../tests/run_os_net_tls_native_test.aln),
    [`tests/run_os_net_tls_live_test.aln`](../tests/run_os_net_tls_live_test.aln),
    [`tests/os/net/run_os_net_quic_v1_test.aln`](../tests/os/net/run_os_net_quic_v1_test.aln), and
    [`tests/os/net/run_os_net_freestanding_test.aln`](../tests/os/net/run_os_net_freestanding_test.aln)
    `--require-lean` (44 AlienNet + 23 Wireless decision roots, dual-stack IPv6/TCPv6, bounded TCP server,
    native TLS 1.3, `AOSN1`/`AOSWL1`/`AOSWLP1` codecs & vectors, `AlienOsNetCert.lean` &
    `AlienOsWlCert.lean` freshness, L2/L3/UDP/DNS/NetBroker/FLOW/HTTP, modularity/closure checks, native
    virtio/HAL/T1/T2 integration, Wasm/browser-live/mock/chrome E2E, hosted AlienFS FLOW execution, and
    9,350-case deterministic differential/mutation fuzzing).
  - Verifies all 32 Init-only Lean 4 modules in `bench/verify/os/`
    (`OsNetAccess{Extracted,Safety,Obligations}`, `AlienOsNetCert`, `OsNetAccessBridge`,
    `OsNetTcp{Extracted,Safety}`, `OsNetIpv6{Extracted,Safety}`, `OsNetTcpSrv{Extracted,Safety}`,
    `OsNetTlsNative{Extracted,Safety}`, `OsNetQuic{Extracted,Safety}`, `OsNetH3{Extracted,Safety}`,
    `OsNetBrowserTab{Extracted,Safety}`, `OsNetHardeningSafety`,
    `OsNetWl{Extracted,Safety,Obligations,SmSafety}`, `AlienOsWlCert`,
    `OsNetWlV4{Extracted,Safety,SmSafety}`, `OsNetWlV4Comp{Extracted,Safety}`,
    `extract/ExtractedOsNetFreestanding`, `OsNetFreestandingBridge`, **815 public / 986 total** theorems)
    plus 6 Tier-1 extracted refinement modules in `bench/verify/os_net_extract/`
    (`OsNet{Hardening,WlSm,WlV4Sm}{Extracted,ExtractionProofs}`, **12 public / 26 total** theorems,
    `0 sorry`, zero skipped proof steps inside Lean) via `run_verify.aln --verify-acr-file`, plus mutation
    tests and `os.sys` ABI error-code checks. `make test-aliennet` runs the runtime suites without
    `--require-lean` plus `bench/alien_os/aliennet_bench.aln --check` (see
    [AlienOS Networking & Proven Egress Specification](designs/os/alien-os-networking-design.md) and
    [AlienOS Wireless Networking Specification](designs/os/alien-os-wireless-design.md)).
- **`make crypto-extract`:** Regenerates checked-in extracted crypto Lean 4 bridge modules (`bench/verify/crypto/*Extracted.lean`) from their `lib/` `.aln` sources via `run_verify.aln --crypto-extract`, then checks the ChaCha20/GHASH bridge with `check-chacha-ghash-extraction.aln --check`.
- **`make air-m*-selftest` / `air-m6-selfhost`:** Individual AIR milestone self-test gates (`air-m2-selftest`, `air-m3-selftest`, `air-m4b-selftest`, `air-m4b-jit-selftest`, `air-m5a-selftest`, `air-m5b-selftest`, `air-m6-selftest`, `air-m6-selfhost`).
- **`make update-bench-docs`:**
  - [`update-bench-docs.aln`](../tools/scripts/update-bench-docs.aln) checks 266 outputs in this checkout. Use `--check` to report drift without rewriting files.
    - The main pass generates 12 combined charts and 128 responsive SVGs.
    - It updates marked sections of [`README.md`](../README.md), [`docs/benchmarks.md`](benchmarks.md), [`docs/concurrency-guide.md`](concurrency-guide.md) and [`docs/ml.md`](ml.md).
    - The other generators cover 122 charts, including 88 GPU charts from [`gen-recsys-svgs.aln`](../tools/scripts/gen-recsys-svgs.aln).
  - See [the benchmark guide](benchmarks.md) for links to the input JSON files.
- **`make record-bench-history` / `make check-bench-regressions`:** Maintain and audit Alien's append-only
  longitudinal benchmark history ledgers under [`bench/history/`](../bench/history/README.md)
  (`core_compile.jsonl`, `suites_summary.jsonl`, and `perf_guard.jsonl`, Schema v1) via
  [`tools/scripts/history/bench_history.aln`](../tools/scripts/history/bench_history.aln) (pure Alien; also supports
  `--backfill` from git history and `--summary` for full trajectory and historical regression timelines).
  `make record-bench-history` (`--record`) idempotently appends changed `HEAD` snapshots from live
  working-tree benchmark JSONs. `make check-bench-regressions` (`--check`, extra flags via
  `BENCH_HISTORY_ARGS`, such as `--json`, `--strict` / `--fail-on-best-drift`, or `--report-only`) compares
  the latest snapshot against both its immediate predecessor and all-time historical best within matching
  host profiles (enforcing `#1` rival-ratio flips even across host changes) and classifies `P0` (`#1` flips
  or `>= 10%` headline/`-O0`/`-O1` compile regressions) and `P1` (`>= 5%` step slowdowns, `>= 8%` cumulative
  drift from all-time best, or `>= 3%` `-Os`/mobile/Wasm32 size or RSS growth) findings.
- **`make sync-doc-links`:** Synchronizes shifted `#L<line>` source deep links and verifies all relative Markdown links (image embeds included) and `#anchor` fragments via [`./tools/scripts/sync-doc-links.aln`](../tools/scripts/sync-doc-links.aln) (pure Alien, zero `python3`; `./tools/scripts/sync-doc-links.aln --check` is wired into `make test`).
- **`make bootstrap`:** **One-time cold Stage-0 bootstrap** on a fresh Linux x86-64 host with no prebuilt `build/alien-compiler`. Uses `$(CC)` (C11) + `libm` once to compile [`tools/bootstrap/stage0_vm.c`](../tools/bootstrap/stage0_vm.c), bootstraps Stage-1 -> Stage-2 == Stage-3, then builds `tools`.
- **`make test-sanitizers`:** Runs [`tests/tooling/run_sanitizers_test.aln`](../tests/tooling/run_sanitizers_test.aln): validates C11 sources (`stage0_vm.c`, AlienTouch core, [`ext/ml_mobile/`](../ext/ml_mobile/), [`ext/db_mobile/core/`](../ext/db_mobile/core/)) under `-Wall -Wextra -Werror` with ASan+UBSan, trapping UBSan, and Valgrind (`SAN_STRICT_FLAG=--strict` fails on missing optional tools). The self-contained Memcheck suites run under a session shim that needs `setsid` and `pkill` only when Valgrind is found (macOS has no native `setsid`); a miss exits 127 before any job starts, which [`tools/xa_run_tests.aln`](../tools/xa_run_tests.aln) logs and exits 1 itself.
- **`make test-repo-template`:** Runs [`tests/repo_template/repo_template_test.aln`](../tests/repo_template/repo_template_test.aln): provisions a fresh temporary Git repo and bare `origin` remote, copies [`tools/repo-template/`](../tools/repo-template/), installs the immutable trusted hook snapshot via `make install-hooks`, verifies valid commit/push and `make check`/`test`, and verifies fail-closed rejection on IP/privacy/email/SHA/UUID leaks, bad `alien-fmt`, missing/malformed private review tracking (never include review trailers in public commits), `> 3,000` LOC, `> 50` files/dir, em dashes/tables, unallowlisted non-`.aln` files (plus `.alien-repo.sexp` allowlisting), and snapshot tampering.
- **`make check-test-hygiene`:** Runs [`tools/scripts/check-test-hygiene.aln`](../tools/scripts/check-test-hygiene.aln) (v2, `< 1 s`): a fast static test-wiring check (zero subprocesses) across compiler/web/browser/touch/mvc/audio_rt/multi_target/multicore/`ml_mobile`, all Lean proofs across `bench/verify/**` and `lib/**`, `Makefile` `verify:` prerequisites, the pinned `test-multicore` recipe and suite manifest, byte-identical `multi-target.yml` CI copies, and every x86-64 template shard against the review pins read from `tools/tv/tv_elf_obj_arch.aln`. A template change needs the review those TV pins stand for, not just a new hash.
- **`make check-ci-coverage`:** Runs [`tools/ci/check_ci_coverage.aln`](../tools/ci/check_ci_coverage.aln) (`--self-test` + live repo audit, `< 1 s`, engine in [`tools/ci/ci_coverage.aln`](../tools/ci/ci_coverage.aln), also run from the trusted ref by `check_pre_push.aln` and live in CI `core-and-mt`): fails closed on workflow mirror drift between `.github/workflows/multi-target.yml` and [`tools/ci/multi-target.yml`](../tools/ci/multi-target.yml), any `Makefile` `test-*` target neither invoked in CI nor audited in [`tools/ci/ci_test_allowlist.sexp`](../tools/ci/ci_test_allowlist.sexp), or any `tests/<domain>/` directory with `.aln` tests not exercised by a `Makefile` `test-*` target. It then runs [`tests/tooling/apt_stall_test.aln`](../tests/tooling/apt_stall_test.aln) (about ten seconds, no network), which keeps the package steps of ten Linux jobs equal to one reviewed text and replays a stalled mirror against them.
  - All library shards must agree on exclusions. The accepted order is
    `--shard K N`, followed by `--exclude audio_rt` when media coverage rests on
    `test-lib`, and then by `--exclude dw` when CI runs DW separately.
    The checker requires the covering targets to run their full recipes from
    reachable arms of the `linux-domain-suites` shard case.
  - [`tools/ci/ci_required.aln`](../tools/ci/ci_required.aln) requires `make templates-check` in
    `core-and-mt` and `make compiler-repeat-check` in `cold-bootstrap-x64`, and pins the recipes of both.
  - [`tools/ci/check_make_test_coverage.aln`](../tools/ci/check_make_test_coverage.aln) requires `make test` to run each
    `tests/**/*_test.{aln,als}` and `test_*.{aln,als}` file, each `tests/<domain>/` folder and each section of
    [`tests/run_pkg_test.aln`](../tests/run_pkg_test.aln), or an audited entry in
    [`tools/ci/make_test_allowlist.sexp`](../tools/ci/make_test_allowlist.sexp) that lists the exact path.
    - It reads the live plan from `build/alien-runner list-jobs` and `--list-sections`, and fails when that runner is stale.
    - It credits only direct evidence: `build/alien-run` with safe flags and the test file as its last word (or the one flag
      that the runner adds where it finds qemu-aarch64), in a job of `make test` or in a recipe of a phony make target that
      it can read. It follows no runner, script or compiled program, and reads no CI workflow. So a listed file may well run.
    - A job counts only when it runs in the checkout and starts its command as it is or with a fresh temp folder behind it.
      Each Makefile conditional is unknown, and so is a variable that make expands before the file assigns it.
    - An entry says `(make ...)` when a target proves its files, `optional` when the gate cannot prove that anything runs
      them ([the list](internals/make-test-coverage.md)), or `unwired` when no target or workflow is known to start them.
    - A new uncovered test file fails closed by name, and a listed path fails as stale as soon as a job or a target proves it
      in a way that its entry does not say, or it goes away.
    - The scope is `tests/`; test files in `bench/` and `examples/` are outside it.
    - It rejects `GNUmakefile` and `makefile` in the repository root, any rule for `test` other than one unconditional
      rule that runs `build/alien-runner test`, `$(eval ...)`, computed variable names and any change of the variables that
      its proofs rely on (pinned by `make-pins`).
    - The pre-push hook runs the same gate from the trusted ref when a change can affect coverage, reading the staged
      index or the pushed tree from Git. A merged tree takes the trusted ref as its baseline, while an unrebased
      branch takes their merge-base, and every tree runs a runner from its own revision. Problems that the baseline
      already had and this change did not touch only warn, while new and touched problems fail. Editing the Makefile
      claims its entry and job-floor problems too, because one diagnostic can name only the first file a target lost.
      A local `lib/` or runner edit likewise claims inherited plan and section debt, since either can change what
      the runners emit.
      A pull request never executes a changed runner or its imports: the static checks still run, sections may carry
      a note, and isolated CI runs whatever the hook had to skip.
    - `make test` runs the gate too, through
      [`tests/tooling/runner/make_test_coverage_test.aln`](../tests/tooling/runner/make_test_coverage_test.aln).
- **`make check-perf-guard-coverage`:** Runs [`tools/scripts/check_perf_guard_coverage.aln`](../tools/scripts/check_perf_guard_coverage.aln) (also enforced from the trusted ref by `check_pre_push.aln` on `--staged` and `<base>..<head>` whenever any file is deleted or moved, or `bench/**`, shared workload sources outside `bench/`, `catalog.aln`, `perf_guard_verdict.aln`, or coverage-gate files change, with Tier-3 review required on manifest/gate edits): fails closed when a `bench/<suite>/` directory has no verified binding in [`coverage_manifest.sexp`](../bench/perf_guard/coverage_manifest.sexp). See the [coverage gate](../bench/perf_guard/README.md#benchmark-coverage-gate-make-check-perf-guard-coverage).
- **`make check-ci-perf`:** Runs
  [`tools/scripts/check_ci_perf.aln`](../tools/scripts/check_ci_perf.aln).
  It reads the workflow files in under a second. It needs `build/alien-run`,
  but no compiler run and no network:
  - The job counts cover every workflow that runs by itself: for pushes to
    main, for pull requests into main or on a schedule. A matrix counts once
    per entry. Among these workflows, those without any `push` or
    `pull_request` trigger count in `ci.workflow.nightly.total_jobs` and
    `ci.workflow.nightly.linux_jobs`, the others in `ci.workflow.total_jobs`
    and `ci.workflow.linux_jobs`. A schedule beside a push changes nothing.
  - `ci.workflow.lean_max_shard_cost` is the longest `timeout-minutes` in
    `lean-verify.yml`, and `ci.workflow.max_shard_cost` the longest in the
    other such workflows. They do not show real run times.
  - It fails when a number is above its budget or has none. It exits 2 when a
    copy in `tools/ci` differs, or when a workflow uses a YAML form that it
    does not read, such as an alias, a merge key or a quoted key,
    or a trigger filter, job key or runner label that is not in its list.
  - With `--ingest --run RUN.json --jobs JOBS.json` the script adds one
    finished run to a ledger, from the GitHub API answers. `--hosted` prints
    the `ci.hosted.*` medians of the newest five usable runs: critical path,
    runner minutes, Lean critical path and macOS time.
  - A run is usable only when it is a first attempt on main and every job of
    the workflow file succeeded, with `docs-fast` skipped. Fewer than five
    give no value.
  - Hosted times only warn in report readers. `--score-tradeoff` prices them as
    `ci_perf` once `budgets.json` holds budgets for them, and it holds none
    today. A budgeted row may be absent from both reports (fewer than five
    usable runs). Present in only one report, it is an error. A null, zero,
    negative, non-integer or too large value, a non-positive sample count and
    an unknown `ci.*` name are errors too, budgeted or not.
    A ledger line that the guard cannot read gives a warning with its number,
    and then no hosted metric has a value. `--ingest` refuses such a ledger.
    `--strict-hosted` makes slow or unbudgeted hosted values exit 1. An empty
    ledger still exits 0.
  - `--ingest` and `--hosted-baseline` both write the ledger. Run only one of
    them at a time. Keep the order of its lines, also in a merge: a baseline
    line counts only if its five runs stand before it.
  - A hosted baseline can be out of date: a faster run that is added later does
    not change an older baseline. Such rows only warn.
  - `make check-perf-guard` also measures six small parts of the CI work, such
    as `ci.phase0_quick` and `ci.lean_verify_sample`, and their geometric mean
    `ci.geomean.insns`. A sample without its tool prints `[SKIP]`, keeps its
    budget and leaves the mean without a value. `--strict-profile` fails on it.
  - `.insns` of a sample may grow 5 percent over its budget, and 2.5 percent
    in one commit. Three runs on the benchmark host differed by at most 0.074
    percent. The room is there because the samples run the whole test runners,
    which many commits a day change.
- **`make check-lean-extraction`:** Runs
  [`bench/verify/check-lean-extraction.aln`](../bench/verify/check-lean-extraction.aln) (`~5-10 s` full
  parallel across 160 deterministic checks; `< 0.2 s` targeted; **zero `lean` binary required**).
  Uses only `build/alien`, `build/alien-lean`, and `build/alien-run` to verify byte-exact freshness of all
  `alien-lean` `*Extracted.lean` / `*Contracts.lean` files, Typed Alien-S / OS extractions,
  `AlienOsWholeSystemCert.lean`, `AdspCertificates.lean`, `AlienPicPrivacyCert.lean`, browser SHA-256/caller
  pins, Web W7/W8 vectors, the per-suite rows of
  [`bench/verify/extraction_manifest.txt`](../bench/verify/extraction_manifest.txt), and the remaining
  custom `check*extraction.aln` scripts in parallel (`JOBS` / `VERIFY_JOBS`,
  extra flags via `LEAN_EXTRACT_ARGS`; the 5 runtime-profile `AlienOs{Access,Boot,Desktop,Dev,Net}Cert.lean`
  policy certificates are verified byte-exact by `make verify-alien{fs,boot,hal,net}` and
  `make verify-os-ui`). Supports `--suite <name>` (with
  `--update` to regenerate one suite), `--all --update` to regenerate every manifest suite,
  `--list` / `--list --json`, fail-closed `--check-manifest` coverage
  self-audit, `--trusted-mode` isolation, transitive `.aln` import closure, snapshot-isolated `--staged` /
  `--changed-from <rev>` and repeatable `--files` / `--files-file` targeting (enforced automatically by
  `check_pre_push.aln` with zero overhead on unrelated commits), and opt-in `--verify-affected-lean` (or
  `ALIEN_PRE_PUSH_VERIFY_LEAN=1`) to run Lean kernel proof checks on affected domains when `lean` is
  installed locally (code-changing PRs, `v*` release tags, and `main` pushes run `lean-provenance-gate` --
  SHA-256-pinned in `bench/verify/rv_provenance.aln`: PRs compare against `pull_request.base.sha`, while
  non-PR runs check every maximal green post-split ancestor across the full git DAG via `jobs?filter=all`,
  inspecting cancelled runs whose gate passed, skipping single-attempt `skipped` runs with 0 `/jobs` calls,
  and capping lookups at 200 failed / 400 non-skipped / 650 docs-only skipped / 700 total lookups, or within the <= 50-commit
  bootstrap window each parent of the earliest introduction commit, never failing open to `BEFORE`; after the
  2026-12-30 rewrite of `main`, a pinned commit stands in until a run on the new history is green (see
  [verification-and-security.md](verification-and-security.md));
  recover gaps by deleting redundant docs-only/cancelled/failed runs via `gh run delete` (do not delete the first Commit 2 workflow run on `main`) (re-running a docs-only run does not help) or re-running an existing
  `Multi-Target CI` run with `gh run rerun` on a good intermediate `main` commit -- in
  [`tools/ci/multi-target.yml`](../tools/ci/multi-target.yml) / `.github/workflows/multi-target.yml`,
  while the full 30-shard `lean-verify` workflow with `max-parallel: 6` and full `build/` warm == cold Stage-0
  provenance lives in [`tools/ci/lean-verify.yml`](../tools/ci/lean-verify.yml) /
  `.github/workflows/lean-verify.yml`, and both are gated fail-closed on the exact release SHA by
  [`.github/workflows/release.yml`](../.github/workflows/release.yml)). In `--trusted-mode`, pass a prepared snapshot with `--root`
  and target paths with `--files` or `--files-file`. The standalone Git selectors `--staged` and
  `--changed-from` exit 2 in trusted mode.
- **Lean 4 provenance & `.pins` verification
  ([`docs/designs/compiler/lean-provenance-audit.md`](designs/compiler/lean-provenance-audit.md)):** Repo
  root [`lean-toolchain`](../lean-toolchain) pins `leanprover/lean4:v4.36.0`.
  [`bench/verify/check-lean-pins.aln`](../bench/verify/check-lean-pins.aln) (`--all`, `--self-test`,
  `--root DIR`, `--expect-lean-file REL`) verifies prefix-SHA-256 and structured
  constant/struct-offset/enum-tag/diff-harness `.pins` manifests across `.aln`, `.h`, `.c`, `.cu`, `.cuh`,
  and `.lean` files. [`bench/verify/run_verify.aln`](../bench/verify/run_verify.aln) adds
  `--provenance-check FILE`, `--provenance-audit`, `--provenance-ratchet BASE [--head HEAD]`, and
  `--provenance-selftest` (implemented in
  [`bench/verify/rv_provenance.aln`](../bench/verify/rv_provenance.aln)) to enforce
  `-- @alien-proof: proof-of-extracted | proof-of-unshipped | pinned-model | design-model-only` headers and to read
  `extracted-typed` or `extracted-boxed` for generated files. `extracted` and `design-spec` are old names.
  `--statement-links SCOPE [--update]` asks Lean which public statements reach extracted code. `SCOPE` is a file, `all`,
  or `unverified` for the proofs that `make verify` does not pass to `--verify-acr-file`.
- **`make install-hooks`:** Installs immutable copies of repo-managed Git hooks
  [`.githooks/pre-commit`](../.githooks/pre-commit) and [`.githooks/pre-push`](../.githooks/pre-push), the
  full 5-binary trusted toolchain (`alien-compiler`, `alien`, `alien-run`, `alien-fmt`, `alien-lean`), and a
  trusted bootstrap `lib/`+[`tools/scripts/`](../tools/scripts/) snapshot outside the working tree under the
  absolute path `$(cd "$(git rev-parse --git-common-dir)" && pwd)/alien-trusted-hooks.d/v-*`, runs a
  standalone `--self-test` smoke check under `PATH=/usr/bin:/bin`, and configures `core.hooksPath` (using
  `--worktree` when `extensions.worktreeConfig=true`, verifying effective
  `git config --includes --get core.hooksPath` matches, and keeping snapshots immutable so concurrent
  installs and in-flight hooks never lose a live generation; old unused `v-*` directories may be removed
  manually when idle).
- **`make check-pure-aln-gpu`:** Runs
  [`tools/scripts/check-pure-aln-gpu.aln`](../tools/scripts/check-pure-aln-gpu.aln) (`< 1 s`, also wired
  into `make test-ml-cpu` and enforced from the trusted snapshot inside `check_pre_push.aln` /
  `.githooks/pre-push` / `tools/ci/pre-push-gate.yml`, or override standalone via
  `PURE_ALN_GPU_BASE_REF=<ref>`). Enforces the Pure-Alien GPU freeze against
  [`tools/scripts/ptx_retirement_manifest.sexp`](../tools/scripts/ptx_retirement_manifest.sexp): rejects new
  or grown checked-in PTX strings in `ext/ml/**`, bans ELF/fatbin/`APTXZ1`/Mach-O binary magic (including
  `nvcc` 64-bit `fatbinData` and char-literal arrays) and >4 KiB single / >8 KiB aggregate byte-weighted
  encoded/numeric smuggling across both `.aln` and C-family files, enforces strictly downward
  `.cu`/`.cuh`/`.py`/`.aln`-PTX retirement budgets, freezes existing entry `class`/`wave` fields, and fails
  closed with `[PURE-GPU-BASE-MISSING]` / `[PURE-GPU-MANIFEST-INFLATE]` if the base manifest is missing
  (unless `--allow-missing-base-manifest` is explicitly passed for initial bootstrap) or any budget/ceiling
  increases.
- **`make check-pre-push`:** Runs the Pure-Alien fail-closed pre-commit/pre-push gate
  [`tools/scripts/check_pre_push.aln`](../tools/scripts/check_pre_push.aln) (`--self-test` +
  `$(PRE_PUSH_BASE)..HEAD`, default `origin/main`; also runs
  `check-pure-aln-gpu.aln --check --base-ref "$(PRE_PUSH_BASE)"` and trusted `--trusted-mode`
  `check-lean-extraction.aln --files-file ...` whenever any `.lean`, `lib/`, `bench/verify/`, extractor, or
  certificate source changes; ready-to-copy base-controlled `pull_request_target` workflow template in
  [`tools/ci/pre-push-gate.yml`](../tools/ci/pre-push-gate.yml) pending maintainer `.github/workflows/`
  activation). Stops [directories from growing past 50 files](agents/review.md), asks the
  [OS Git audit](../tools/scripts/pre_push/check-os-audit.aln) about each commit of a push to main (see below), and validates staged
  (`--staged`) or committed blobs and outgoing history for zero binary blobs,
  zero net non-`.aln` growth per frozen top-level tree (outside narrow exemptions), zero OSS leak patterns
  in files, commit messages and author, committer and encoding headers
  (supporting optional `ALIEN_EXTRA_IP_TOKENS`, `ALIEN_BLOCKED_EMAIL_DOMAINS`, and default fail-closed
  `@users.noreply.github.com` / `noreply@github.com` allowlist on `%ae`/`%ce`, overridable via
  `ALIEN_ALLOWED_AUTHOR_EMAILS`), zero Unicode em/en dashes or Markdown/HTML tables (with
  exact-line `README-ICON-TABLE` enforcement), batched mode/blob lookup and path-preserving
  `alien-fmt --check --`, per-file LOC caps, hook-disabled env-isolated detached-worktree validators pinned
  to `--trusted-ref` (`origin/main`), `README.md` edit/delete guard, fast-forward `--require-ff`, and strict
  per-trailer git private review tracking (never include review trailers in public commits) checks (`--require-3-llm` for external PR merges and consolidations;
  regular `100644` generated benchmark result/summary/chart/README refreshes under [`bench/`](../bench/)
  outside [`bench/perf_guard/`](../bench/perf_guard/) and [`bench/verify/`](../bench/verify/) skip
  private review tracking (never include review trailers in public commits) while keeping oracles/pins/configs/proofs/source gated; pass `--verify-affected-lean` or
  `ALIEN_PRE_PUSH_VERIFY_LEAN=1` to also kernel-check affected Lean proofs locally when `lean` is
  installed).
  A standalone home path in a commit message is refused even when it is meant as a route, so reword it or write the whole URL with its scheme and host.
  The OS Git audit refuses a commit, new to main, that holds work of one domain and a protected file. ASCII letters are compared
  without case. Topics are not asked, the OS suites judge them in CI:
  - **Refused together:** OS, HAL or AlienFS work and crypto files; Whole-Access work and frozen, crypto or AlienFS files;
    AlienFS work and the compiler or the verification tools. Two commits in one push may do both.
  - **Merges:** work on one side and a protected file that the merge itself changes or settles.
  - **Way out:** the line `OS-Audit-Exempt: one commit because REASON` among the trailers, at most 240 bytes of ASCII text with a
    reason of three words or more, without forbidden public review or `Provider-Block-Fallback:` trailers (multi-family review is
    tracked privately outside git). It does not lift the third rule or any other check. The gate prints each commit that it lets
    pass, without the reason, and the HAL, AlienFS and Whole-Access suites read it too.
  - **Not work:** the D2 manifest, and its pin in `tests/run_alienfs_hw_storage_test.aln` when that is all that
    an ordinary commit changes there. A merge that settles two such updates of one compiler file has to be a rebase.
  - **Not seen by gate and suites:** A protected file that Git itself merges cleanly, whatever else the merge does, can carry an
    edit that the other side made to the same file under its old, unprotected name. The gate does not see that. None of the 1,682
    merges of main up to December 2026 did it.
    The gate rebuilds a merge with Git's ordinary text merge and does not read .gitattributes: a protected file that such a rule
    made somebody settle by hand passes when the result is byte for byte what the text merge gives.
  - **Not seen by the gate:** the crypto and AlienFS parts of `Makefile`, `run_verify.aln` and `docs/os.md`, the closure audit, and
    what only the AlienNet or the Boot suite refuses. These two suites do not read the trailer either.
  The private review tracking (never include review trailers in public commits) check takes the highest [review tier](agents/review.md) of all paths in a commit (3, 2 or 1 distinct families):
  - **Tier 1 burn-down list:** [`tools/scripts/pre_push/tier1_burndown_allowlist.txt`](../tools/scripts/pre_push/tier1_burndown_allowlist.txt) is the only list of the leaf files that one review can land, by exact path. It is Tier 3 itself and is read from `--trusted-ref`, so a new wave first lands one Tier 3 commit that adds its paths. The [review protocol](agents/review.md) has the rules.
  - **Tier 3 paths outside `lib/` and `src/` (any letter case):** `tests/crypto*`, `tests/security*`, `tests/ci/` and every `ext/` path that contains `crypt` or `security`.
- **`make deploy-oss-playground` / `make check-oss-playground-drift`:** Run the idempotent Pure-Alien OSS Playground deploy tool [`tools/scripts/deploy_oss_playground.aln`](../tools/scripts/deploy_oss_playground.aln) for `https://alienlang.github.io/alien/playground/`.
  - **Fingerprint:** a deterministic SHA-256 over Git's raw NUL-delimited `git ls-tree -r -z` traversal of
    every tracked build input (`examples/alienpic/playground/`, `examples/alienpic/assets/`,
    `examples/alien_os/os_wasm_live.aln`, `lib/`, `ext/touch/`, `src/`, the `Makefile` plus
    `tools/xa_cli.aln`, `tools/alien_cli/`, `tools/xa_run.aln`, and `tools/run/` toolchain sources, and the
    14 brand SVGs under `docs/assets/`; list all 25 with `--print-inputs`). It is compared against
    `playground/BUILD_SHA.txt` (`input_sha256=<64-hex>` and `source_main=<40-hex>` lines) on
    `origin/gh-pages` after a strict `git fetch origin gh-pages` (fetch failures fail closed unless
    `--no-fetch` is passed). Missing or malformed stamps count as drift.
  - **`make check-oss-playground-drift`** (`--check`): prints `[OK] playground up-to-date (<sha>)` and exits `0`, or `[DRIFT] playground stale (expected=<sha> deployed=<old>)` and exits `1`. `--print-sha` prints only the input SHA-256 and `--self-test` runs the pure-core checks.
  - **`make deploy-oss-playground`:** skips cleanly when the stamp already matches. Otherwise it pins the
    fetched `gh-pages` OID, refuses to roll back a newer deployment (a stamp whose `source_main` descends
    from the deployed commit, or whose ancestry is unknown because the commit is missing or the clone is
    shallow; shallow clones are deepened with `git fetch --unshallow`; `--no-fetch` never fetches or moves
    `refs/remotes/origin/main`) unless `--force`, builds the snapshot's own toolchain from its `src/` and
    `Makefile` module lists (Stage-1 `alien-compiler`, then `alien` and `alien-run`, bootstrapped by
    `build/alien-compiler`; `CLI_MODULES` / `RUN_MODULES` must each have exactly one unconditional `:=`
    assignment, failing closed on overrides, appends, conditionals, or includes), and builds a fresh bundle
    from that isolated `git archive` snapshot of the exact fingerprinted commit via
    [`build_playground.aln`](../examples/alienpic/playground/build_playground.aln), runs the 18-group
    [`alienpic_playground_e2e_test.aln`](../tests/web/alienpic_playground_e2e_test.aln) gate on it, writes
    `BUILD_SHA.txt` and `.nojekyll`, and replaces ONLY `playground/` in a detached worktree of the pinned
    commit. It refuses any staged, working-tree, or committed change outside `playground/`, re-verifies
    (both before and after creating the deploy commit, using only the exact `refs/heads/main` line of
    `git ls-remote`) that `origin/main` is still the built commit (retargeting a newer descendant tip at
    most once, else publishing nothing; `--force` skips this), commits unsigned, pushes with
    `--force-with-lease` on the pinned OID (no tags, hooks bypassed), and verifies worktree and temp-dir
    cleanup even on error. Pass `DEPLOY_PLAYGROUND_ARGS=--force` to redeploy anyway or
    `DEPLOY_PLAYGROUND_ARGS=--dry-run` to build, gate, and stage without committing or pushing.
    `--remote`, `--branch`, and `--ref` are validated (no leading `-`, safe ref charset,
    `git check-ref-format`, never `main`/`master`); `ALIEN_DEPLOY_AUTHOR_NAME` / `ALIEN_DEPLOY_AUTHOR_EMAIL`
    override the commit identity.
  - **Pre-push hook:** after a passing `--require-ff` push to `main` that touches watched inputs,
    [`check_pre_push.aln`](../tools/scripts/check_pre_push.aln) prints one non-blocking `[NOTICE]`
    suggesting `make deploy-oss-playground`. With `ALIEN_AUTO_DEPLOY_PLAYGROUND=1` on a push to the `origin`
    remote (the hook exports Git's remote name as `ALIEN_PUSH_REMOTE`, which older gates ignore;
    `--remote` overrides it; any other or missing remote only prints the notice) it prints `[PLAYGROUND]`
    and spawns a detached `deploy_oss_playground.aln --wait-for-main <sha>` run from an immutable
    `git archive` snapshot of the trusted `origin/main` `lib/` and deploy tool (log path printed), which
    polls `git ls-remote origin refs/heads/main` (default `120 s`, `ALIEN_PLAYGROUND_WAIT_TIMEOUT` /
    `--wait-timeout`) and touches `gh-pages` only once the commit reaches origin `main` (when `main` has
    already advanced to a descendant, it deploys that newer tip so Pages converges on `main`).
    Pushes to other remotes, rejected pushes, and commits already on `origin/main` never auto-deploy.
    The step never runs on `--staged`, `--skip-review-trailer` topic pushes, `gh-pages` commits, or the
    deploy tool's own pushes. `--notify-playground-deploy --base A --head B [--remote NAME]` runs just this
    step (any other flag, even an empty `--trusted-ref ''`, is rejected). Directory entries match by prefix
    and file entries (such as `Makefile`) only exactly.
  - **CI:** [`tools/ci/deploy-playground.yml`](../tools/ci/deploy-playground.yml) is a ready-to-copy
    workflow (full-history checkout, push to `main` on the watched paths plus main-only `workflow_dispatch`,
    concurrency group `deploy-oss-playground`, `contents: write` and `pages: write`) that installs
    `clang`/`lld`/`node`, runs `make deploy-oss-playground` with `--write-deployed-sha` (recording the exact
    source commit published, which may be a newer `origin/main` tip containing `GITHUB_SHA`, or on an
    idempotent skip the commit already stamped on `gh-pages`, accepted only as an ancestor with the
    identical input fingerprint), pushes with the optional `GH_PAGES_DEPLOY_TOKEN` secret (else
    `GITHUB_TOKEN`), runs `--check --ref <deployed>`, and then, regardless of token, requests a Pages build
    whenever the served `playground/BUILD_SHA.txt` does not yet carry the deployed commit's `input_sha256`,
    polling until it does. Copy it into `.github/workflows/` once a token with the `workflow` scope is
    available.
- **`make check-perf-guard` / `make check-perf-guard-quick` / `make check-perf-guard-diff` /
  `make bisect-perf-guard`:** Run Alien Perf-Guard v3.0
  ([`tools/scripts/check_perf_guard.aln`](../tools/scripts/check_perf_guard.aln) + modular
  `tools/scripts/perf_guard/{catalog,formats,measure,verdict,report,selftest}.aln`) against
  [`bench/perf_guard/budgets.json`](../bench/perf_guard/budgets.json) (`alien-perf-guard/v3`).
  Runs a 32-core dynamic per-CPU actor queue covering real-world applications and libraries across all major
  Alien pillars (AlienPic Touch/AOT/AMBC/Wasm/Swift/Kotlin, AlienBrowser Full/`_slim`, AlienDB, AlienDB
  Mobile, AlienDW, AlienWeb, AlienNet, AlienAudio DSP, AlienOS/AlienFS, AlienGames, Alien-ML Mobile, Crypto,
  Media codecs, SciComp, and Stage-2 self-compile); single-pass 4-counter hardware PMU (`instructions:u`,
  `cycles:u`, `branches:u`, `branch-misses:u`) plus quiet-core `+25%` wall-time backstops; deterministic
  Valgrind Cachegrind (`Ir` and `D1 misses` with pinned cache geometry) copy-volume checks (`copy_concat`,
  `copy_slice`, `hot_json`); live Linux `/proc/self/{status,smaps_rollup}` RSS scenarios
  (`rss_arena_stream`, `rss_lib_trim`, `rss_jpeg_12mp`, `rss_acr_churn`) and compiler peak RSS;
  multi-target binary validation and section breakdowns for ELF64
  (`.text/.rodata/.data/.bss/.rela/dirty_pages`), Mach-O64 (Darwin/iOS), COFF/PE64 (Windows x64), Wasm32
  (`.code/.data/.custom/gz9`), and AMBC; 5 isolated single-codec `--lib -Os` tree-shaking guards (`+4096 B`
  cap + `invariant.codec_shake_leaks = 0`); all 11/11 AWFY benchmarks, developer-loop
  `-O0`/warm/parallel/`alien-ir-verify`/live `AMDP v1` latency, 4-worker ACR, and zero-tolerance invariants.
  Defaults to `--strict-profile` (fail closed on missing host profile, PMU, Valgrind, or unbudgeted metrics;
  pass `PERF_GUARD_ARGS=--allow-unbudgeted` on unprofiled or hosted runners to enforce all host-independent
  size, codec, and invariant budgets). Exits `0` on pass, `1` on regression, and `2` on harness/budget error
  (always overwriting `--json-out` with `"status":"ERROR"`). `RATCHET=1` tightens beaten budgets under
  flock + SHA-256 CAS (skipped on any non-zero status). `make check-perf-guard-diff` runs
  `--check-budget-diff origin/main` to reject unapproved budget raises, deletions, floor/tolerance widening,
  or workload-hash tampering; `make bisect-perf-guard` invokes
  [`tools/scripts/bisect_perf_guard.aln`](../tools/scripts/bisect_perf_guard.aln) with staged out-of-tree
  step scripts. Details: [`bench/perf_guard/README.md`](../bench/perf_guard/README.md) and
  [`docs/designs/compiler/alien-perf-guard-v3-design.md`](designs/compiler/alien-perf-guard-v3-design.md).
- **`make stage0-smoke`:** Builds [`tools/bootstrap/stage0_vm.c`](../tools/bootstrap/stage0_vm.c) in a temp dir with `$(CC)` and runs every program in [`tests/stage0/`](../tests/stage0/run_stage0_tests.aln) on it, comparing every output byte. It needs only a C compiler, so it works in a fresh checkout (`[SKIP]` when `cc` is absent; `make test` runs the same programs through the Alien suite). It fails when `STAGE0_PROGRAMS` is empty or matches no file, and when a program states no expected output or error.
- **`make stage0-verify`:** On Linux x86-64 hosts, builds [`tools/bootstrap/stage0_vm.c`](../tools/bootstrap/stage0_vm.c) in a temp dir with `$(CC)` and runs `--verify-stage1 --bootstrap` to verify full typechecked `Stage-1 == Stage-2 == Stage-3` byte-for-byte fixed point (`[SKIP]` on non-Linux or non-x86-64 hosts).
- **`make setup-deps`:** Runs [`./tools/scripts/setup-deps.sh`](../tools/scripts/setup-deps.sh) to install optional dev/test/verify/bench host dependencies (supports rootless `~/.local`).
- **`make check-deps` / `make deps`:** Runs [`./tools/scripts/setup-deps.sh`](../tools/scripts/setup-deps.sh) `--check` or `build/alien-runner deps` dependency preflight.
- **`make setup-git-merge`:** Registers [`tools/scripts/git-merge-derived.sh`](../tools/scripts/git-merge-derived.sh) in local git config as the `merge=alien-derived` driver for generated files (`src/air/rt/x64_tmpl/xa_air_rt_x64_tmpl*.aln`, `docs/rendered/*/**`), keeping hand-written edits intact.
- **`make templates` / `make templates-check` *(aliases `air-m4b-templates*`)*:**
  - Regenerates (or checks freshness of) x86-64 runtime template shards `src/air/rt/x64_tmpl/xa_air_rt_x64_tmpl_*.aln` through the shared derived cache (`$ALIEN_DERIVED_CACHE` or `<git-common-dir>/alien-derived-cache`, bypassed with `NO_CACHE=1`; `templates-check` never consults the cache).
  - Rewrites only changed shards and runs `make assemble`; run after changing the runtime, AIR pipeline, or x86-64 backend kit.
- **`make clean` / `make clean-cache`:**
  - `clean` removes `build` and `.xao_cache`.
  - `clean-cache` removes `BUILD_CACHE_DIR`, `XAO_CACHE_DIR`, and the shared derived cache only when each is a plain directory with `.alien-cache-marker` (refusing symlinked cache paths, `/`, `$HOME`, and the working tree or its ancestors).

```bash
# Brand-new host with no prebuilt compiler (cold bootstrap, runs once)
make bootstrap
make test

# Everyday workflow once build/alien-compiler exists
make assemble     # after editing src/**/*.aln
make all
make check        # full gate: test + examples + verify
```

### Building & Testing Without `make`

`make` itself ([`Makefile`](../Makefile)) is optional. Once `build/alien-compiler` exists, build each native tool with the command its Makefile rule runs: `build/alien-compiler --call <entry> --aln-file-arg tools/<source>.aln --out-elf build/<tool>`, where `<entry>` is the packed-ELF compiler entry named in that rule (`build/alien-eval` uses its own evaluator entry).

The CLI builds `build/alien-runner` from [`tools/xa_run_tests.aln`](../tools/xa_run_tests.aln), which imports [`tools/xa_run_tests_lib.aln`](../tools/xa_run_tests_lib.aln) and [`tools/xa_run_tests_suites.aln`](../tools/xa_run_tests_suites.aln) for the suite manifests. Its step `alien-fmt --check` finds every `.aln` and `.als` file below `tests/` and `ext/db_mobile/core` itself, so a new test needs no entry in a formatter list. Names that start with a dot are skipped, and a symlink is an error. Of `lib/game` it checks only `replay.aln`. Test files that must stay unformatted are named in `xrt-fmt-exceptions`. The one file formatted with its own flags, the Lean-extracted [`lib/algorithms_mods/codec_emit.aln`](../lib/algorithms_mods/codec_emit.aln) under `--no-and --no-cond`, is named in `xrt-fmt-flagged`; reformatting it with either flattening pass would make its extracted Lean stale, so the step checks it under those flags and still requires the default formatter to refuse it, which keeps the row from outliving its need. Every gate runs through `build/alien-runner` (or [`./tools/xa_run_tests.aln`](../tools/xa_run_tests.aln) via `build/alien-run`):

```sh
# Build alien-runner (importing lib/*)
build/alien --lib-dir lib --file tools/xa_run_tests.aln --bin build/alien-runner

# Run gates without make (pure Alien, zero Python)
build/alien-runner [-j N|--jobs N] [--fast|--full] [deps|test|quick|web|examples|verify|all|fuzz|list-jobs|summary-selftest]
# Or run the source script directly via alien-run:
PATH="$PWD/build:$PATH" ./tools/xa_run_tests.aln [-j N|--jobs N] [--fast|--full] [deps|test|quick|web|examples|verify|all|fuzz|list-jobs|summary-selftest]
```

`quick` runs 21 fast checks of `test` that no other CI job runs; CI starts it as a gate of `core-and-mt`. The names stand in `xrt-quick-checks` in [`tools/xa_run_tests_lib.aln`](../tools/xa_run_tests_lib.aln). Each check may take 60 seconds. It also fails if it exits with 0 but prints a failure or a skip; only four parts that need Lean may skip. `build/alien-runner --only NAME test` runs one job of `test` by its full name.

### Regression Corpus & `alien-test`

Regression cases live in [`tests/regress/`](../tests/regress/README) (`NAME.aln` + `NAME.expected`) and run
inside `build/alien-test`. A first-line header `;; regress: modes=...` picks a subset of the modes `o1`,
`o2`, `gc64k` (the `-O1` binary on a 64 KiB heap), `eval` (`alien-eval`), and `a64`
(`--target aarch64-linux`, which mirrors the listed x86-64 modes: `-O1`, plus `-O2` when `o2` is listed and
a 64 KiB heap rerun when `gc64k` is listed); a case that names an x86-64 compiled mode also runs `a64`
unless it adds `noa64`.

A value case can also list `notc`, which rebuilds it with `--no-typecheck` (no static checking, every runtime guard kept) at `-O1` and `-O2` on x86-64 and, under `qemu-aarch64`, on AArch64; every build must print the expected line.

```bash
# Run the full 24-phase test suite (phase 6 requires ALIEN_NODE_COOKIE)
ALIEN_NODE_COOKIE="$(head -c 24 /dev/urandom | od -An -tx1 | tr -d ' \n')" \
  build/alien-test

# Run a single phase (0..23; values outside 0..23 exit with status 2)
build/alien-test --only 12

# Run specific phases with custom parallelism and regression directory
build/alien-test --phases 0,1,8,19 --jobs 8 --regress-dir tests/regress
```

- **`--dir <D>`:** Repository root directory (defaults next to `alien-test`, `build/` -> repo root, else CWD).
- **`--compiler <P>`, `--eval <P>`, `--linker <P>`, `--cli <P>`:** Override paths to `alien-compiler`, `alien-eval`, `alien-link`, `alien`.
- **`--regress-dir <D>`:** Override regression corpus directory ([`tests/regress/`](../tests/regress/README)).
- **`--only <N>`:** Run only phase `N` (`0..23`); any other value exits `2`.
- **`--phases <LIST>`:** Run a specific list of phases.
- **`--jobs <N>`:** Parallel worker count (`1..16`).
- **`--work-dir <ABS>`:** Parent for a private per-run scratch directory. The runner removes its own scratch, not this directory or existing files in it. On Windows it needs a drive (`C:\work`) or a share (`\\server\share\work`) and defaults to the current directory. There the runner starts no child processes: it runs the pure self-checks of `--only 0` and lists all other checks as skipped.

> **Actors/TCP suite (`alien-test --only 6`):** Requires `ALIEN_NODE_COOKIE` (16..256 bytes) in the environment. `make test` and `build/alien-runner` generate one automatically; invoke standalone runs with `ALIEN_NODE_COOKIE=$(head -c 24 /dev/urandom | od -An -tx1 | tr -d ' \n') build/alien-test`.
>
> **AArch64 runs:** checks that execute AArch64 binaries run natively on AArch64 hosts or under `qemu-aarch64`, and print `[SKIP]` when neither is available.

---

## 2. Dependencies & Optional Tools

### Kernel-Only Core vs. Dev Tooling & Stated Exceptions

- **Compiled Alien binaries and `alien-compiler`**: Require **only the Linux kernel** (x86-64; or AArch64 when targeting `--target aarch64-linux`). Zero `gcc`, zero `as`/`ld`, zero `libc`, zero Python.
- **Developer tooling (`alien-link --cache-dir`, `alien-test`, `alien-run`, `alien-runner`)**: Prebuilt zero-libc `build/alien*` binaries that additionally assume a POSIX shell and standard coreutils/findutils: `sh`, `find`, `stat`, `mkdir`, `touch`, `mktemp`, `timeout`, `sha256sum`, `realpath`, `id`, `getent`, plus `cat`, `grep`, `sed`, `awk`, and `sort`.
- **Two stated exceptions**:
  1. **One-time cold `make bootstrap`**: Requires a C11 compiler (`cc`) + `libm` once on a machine with no prebuilt `build/alien-compiler` to compile [`tools/bootstrap/stage0_vm.c`](../tools/bootstrap/stage0_vm.c).
  2. **`make verify` ([`./bench/verify/run_verify.aln`](../bench/verify/run_verify.aln))**: Requires **`lean`** and, for the installed-filter check, native Linux x86-64 with `seccomp(2)` (zero `python3`: the verification harness, [`bench/verify/audit_verif.aln`](../bench/verify/audit_verif.aln), and [`bench/verify/opt_law_obligations.aln`](../bench/verify/opt_law_obligations.aln) are all pure Alien) and **fails closed (exit 1)** if `lean` is missing.

### Optional Host Tools

Everything outside the core and the two exceptions above is optional and enables extra cross-checks only:

- **GNU `as` / `ld`:**
  - **What it enables when present:** Cross-checks of the direct x86-64 encoder against GNU binutils output
  - **Behavior when missing:** Checks `[SKIP]`; the direct ELF64 path is unaffected
- **`qemu-aarch64`:**
  - **What it enables when present:** Runs AArch64 binaries on x86-64 hosts (`--target aarch64-linux --run`, AArch64 `--jit-aln`, AArch64 self-tests and regressions)
  - **Behavior when missing:** AArch64 runs `[SKIP]`; cross-compilation still works
- **`objdump`:**
  - **What it enables when present:** Zero-`(bad)`-opcode disassembly checks, encoder cross-check in `alien-ir-verify`
  - **Behavior when missing:** `[SKIP]` (the `0..478` opcode size check, excluding reserved `455..475`, still runs)
- **`ldd`:**
  - **What it enables when present:** Static-binary (zero `libc`) assertions
  - **Behavior when missing:** `[SKIP]`
- **`node` / `python3`:**
  - **What it enables when present:** Purely optional: renderer output execution & syntax checks (`alien-render --self-test`), Node.js & Python benchmark arms ([`bench/mini_alien.js`](../bench/mini_alien.js), [`bench/acr/conc_bench/bench_node.js`](../bench/acr/conc_bench/bench_node.js), [`bench/mini_alien.py`](../bench/mini_alien.py))
  - **Behavior when missing:** `[SKIP]` per missing tool (never required by `make verify` or `make update-bench-docs`)
- **`cc` (C11 + `libm`):**
  - **What it enables when present:** One-time cold `make bootstrap` ([`tools/bootstrap/stage0_vm.c`](../tools/bootstrap/stage0_vm.c)) on a host without `build/alien-compiler` (stated exception)
  - **Behavior when missing:** Not needed once a compiler binary exists
- **`gcc` / `rustc` (+`cargo`) / `go` / `erlc`+`erl`:**
  - **What it enables when present:** C, Rust, Go, and Erlang/OTP baselines in `make bench`
  - **Behavior when missing:** Those arms `[SKIP]`; Alien arms still run
- **`lean` (`~/.local/lean4/bin/lean`, `~/.local/bin/lean`, `~/.elan/bin/lean`, or `PATH`):**
  - **What it enables when present:** Lean 4 kernel checks (`--verify`, `alien-lean --self-test`, `alien-fuzz --lean-oracle`, and Workload 5 `make verify` via [`./bench/verify/run_verify.aln`](../bench/verify/run_verify.aln) + [`audit_verif.aln`](../bench/verify/audit_verif.aln) + [`opt_law_obligations.aln`](../bench/verify/opt_law_obligations.aln), zero `python3`)
  - **Behavior when missing:** `[SKIP]` in `make test`/`alien-lean --self-test`; **FAIL (exit 1)** in `make verify` (stated exception)
- **`make`:**
  - **What it enables when present:** Convenience build/test targets
  - **Behavior when missing:** Use `build/alien-runner [-j N\|--jobs N] [--fast\|--full] [deps\|test\|quick\|web\|examples\|verify\|all\|fuzz\|list-jobs\|summary-selftest]` (or [`./tools/xa_run_tests.aln`](../tools/xa_run_tests.aln); pure Alien, zero Python)

### Dependency Setup Script (`tools/scripts/setup-deps.sh`)

Run with `bash` (not plain POSIX `sh`):

```bash
./tools/scripts/setup-deps.sh --check          # exit 1 only if a REQUIRED tool is missing
./tools/scripts/setup-deps.sh --check --strict # exit 1 if ANY tool of the profile is missing
./tools/scripts/setup-deps.sh --core           # check/install core + bootstrap + test deps only
./tools/scripts/setup-deps.sh --all            # check/install all deps incl. gcc/rustc (default; same as `make setup-deps`)
./tools/scripts/setup-deps.sh --allow-unpinned # permit downloads whose SHA-256 is still TODO-PIN
```

- **Rootless & non-destructive**: Uses `sudo apt-get` when available or installs rootlessly into `~/.local/{bin,opt,share}` and `~/.cargo/bin`. Pre-existing files in `~/.local/bin` and `~/.local/share/nodejs` are moved to timestamped `*.bak.<stamp>` backups rather than deleted.
- **Supply-chain pinning**: Every downloaded installer/artifact is pinned to an exact version and SHA-256 digest and verified before execution or extraction. Any digest still marked `TODO-PIN` refuses to run unless `--allow-unpinned` is passed (which prints the exact URL and actual downloaded digest first).

### `[SKIP]` Reporting Policy & `sys-exec` Path Resolution

To regenerate Lean web vector sections from the repository root with `build` on `PATH` (add `--check` to compare without rewriting; `make check` runs both drift checks without Lean):
- **`AlienWebWave7Safety.lean` vectors ([`tests/web/w7_vectors.sexp`](../tests/web/w7_vectors.sexp)):** Run [`tools/scripts/gen-w7-vectors.aln`](../tools/scripts/gen-w7-vectors.aln) or `bench/verify/run_verify.aln --gen-w7-vectors`.
- **`AlienWebWave8Safety.lean` vectors ([`tests/web/w8_vectors.sexp`](../tests/web/w8_vectors.sexp)):** Run [`tools/scripts/gen-w8-vectors.aln`](../tools/scripts/gen-w8-vectors.aln) or `bench/verify/run_verify.aln --gen-w8-vectors [--check]`.

- **Explicit skip reporting**:
  - Every gate (`make deps`, `alien-test`, tool `--self-test`s, [`./bench/run_bench.aln`](../bench/run_bench.aln), [`./bench/verify/run_verify.aln`](../bench/verify/run_verify.aln)) prints detected optional tools first.
  - Checks missing an optional tool print `[SKIP] <check>: <tool> not found`, are **never counted as `PASS`**, and are tallied (`PASS=n FAIL=m SKIP=k`; headline reads `PASSED WITH N SKIPPED CHECKS`). Only real failures exit non-zero.
- **Required pieces fail closed**: Missing `build/alien*` binaries, missing `alien-eval`, or a broken [`tests/regress`](../tests/regress/README) corpus (missing, empty, bad `modes=`, wrong exit code, or `--only` outside `0..23`) always fails; `make verify` exits non-zero if `lean` is missing.
- **`sys-exec` path trust model**:
  - [`sys-exec`](api-reference.md#os-filesystem--process-syscalls) runs `argv[0]` verbatim if it contains `/`, and resolves bare names **only** in `/usr/bin:/bin:/usr/local/bin` (never CWD or `$PATH`; failed exec exits `127`). Windows x64 ACR programs resolve bare names **only** in the system directory (`GetSystemDirectoryW`) and also treat `\` and `:` as path separators ([details](acr.md)).
  - Toolchain wrappers also probe `$HOME/.local/bin` via absolute paths only when both the file and directory are owned by the current user and not other-writable.

---

## 3. The `alien` CLI (`build/alien`)

The unified driver ([`tools/xa_cli.aln`](../tools/xa_cli.aln)) wraps compilation, JIT, sandboxing, optimization, formal verification, rendering, formatting, macro expansion, AIR emission, and the compile daemon.

### Mode Flags

- **`--file <path>`:** Input `.aln` or `.als` source file to compile, execute, verify, render, format, or extract. `.als`
  marks [Typed Alien-S](alien-s.md#source-files-aln-and-als) and implies `--alien-s` with `--out-obj`, `--out-bin` or
  `--lean`; every other mode treats the two extensions alike.
- **`--aln-manifest <path>`:** Manifest file listing `.aln` sources to compile, instead of `--file`.
- **`--batch <path>`:** Compile many programs in one bounded pool (x86-64 Linux ELF). Each line of `<path>` is
  `source.aln`, one TAB, then the output path; blank lines and lines starting with `#` are skipped.
  - **Same outputs:** every job is an ordinary single-file `alien` build with the same flags, so each binary is
    byte-identical to building it alone, at any `--jobs` value.
  - **`--jobs <N>`:** Total compiler threads across all running children, `1` to `256` (default: available CPUs, at
    most `8`). Larger sources start first and get a larger share. An inherited `ALIEN_POOL_MAX_WORKERS` only lowers it.
  - **Accepted flags:** `-O0`, `-O1`, `-O2`, `-Os`, `--lib-dir`, `--strict-types`, `--no-typecheck`, `--caps`,
    `--no-macro-cache`, `--gc-size` and `--gc-max-heap`. Any other flag is an error.
    `ALIEN_STDLIB_CACHE` is ignored, because its linker threads would not count toward `--jobs`.
  - **Checked first:** a malformed line, missing source, duplicate output, symlinked output, or output inside a
    `--lib-dir` root is rejected before anything is written. So is an output that is, by path or hard link, a source, the
    manifest, the running `alien` or its compiler.
  - **Publication:** nothing is published until every compile has finished. Each output is then compared with its state
    before the batch (inode, size, mode, modification time and SHA-256) and replaced by an atomic rename. A failed job, or
    an output that something else changed meanwhile, keeps its current file; the other jobs still publish and the exit
    status is `1`.
  - **One writer per output:** Linux cannot compare and rename in one step, so a write to an existing output that lands
    between the comparison and the rename is lost. Outputs that did not exist before the batch are never overwritten.
  - **Interruption:** if `alien` is killed, a supervisor process ends the running compiles, including any that are
    stopped or ignoring `SIGTERM`, and removes the `.alien-build.*` staging directories beside the outputs. Workers report
    only to the supervisor, which reaps each one before forwarding its result and must acknowledge the finished pool before
    anything publishes, so a killed supervisor fails the batch instead of letting it publish. A staging directory that
    cannot be removed is reported and makes the exit status `1`. The pool needs `/bin/sh`, `env`, `setsid` and `mkfifo`.
- **`--assemble [dir]`:** Writes all compiler modules from `<dir>` to `<dir>/xa_compiler_all.aln` (`dir`
  defaults to `.`), in the same order and byte format as `make assemble`. Use `make assemble` inside the
  repository root to produce `build/xa_compiler_all.aln` (do not run `build/alien --assemble src` in the
  repo root, since `src/xa_compiler_all.aln` is a forbidden tracked artifact); `--assemble <dir>` is for
  out-of-tree/scratch module directories. Standalone `--assemble` (without `--file` or `--aln-manifest`)
  rejects compile-only multi-target flags (such as `--out-obj`, `--lib`, `--wasm-*`,
  `--a64-lse`/`--no-a64-lse`, `--a64-dotprod`/`--no-a64-dotprod`, `--minos`, `--sdk-version`,
  `--android-api`, and `--link-*`).
- **`--jit-aln <path>`:** Run in-process W^X JIT directly via the native compiler (no temp ELF). Cannot be combined with `--file` or `--aln-manifest`. The compiler binary must carry the JIT capability ELF `PT_NOTE`; with `--target aarch64-linux`, pass an AArch64 compiler binary (`--compiler`), run natively or via `qemu-aarch64` (`--safe-jit` on AArch64 requires a native AArch64 host).
- **`--sandbox`:** Run `--jit-aln` in the Tier 1 hardened in-process sandbox.
- **`--safe-jit`:** Run `--jit-aln` in the Tier 2 OS-isolated `seccomp-bpf` sandbox (`--caps none`).
- **`--compile-daemon`:** Invoke native compiler `--compile-daemon` (batch stdin mode).
- **`--daemon-input <file>`:** Batch stdin file for `--compile-daemon`.
- **`--daemon-start`:** Start persistent background `AF_UNIX` compile daemon in `--daemon-dir`.
- **`--daemon-stop`:** Stop persistent background compile daemon.
- **`--daemon-status`:** Report persistent compile daemon status.
- **`--daemon-dir <dir>`:** Daemon socket/PID directory (default: private per-user mode-`0700` dir).
- **`--eval-fast <code-str>`:** Evaluate a Lisp snippet in the warm daemon sandbox (with `--run <fn>`).
- **`--reader-self-test`:** Check all toolchain source readers against the compiler reader ([`tests/tooling/reader_corpus.aln`](../tests/tooling/reader_corpus.aln)).
- **`--verify`:** Verify pure compilation + Lean 4 extraction + Lean 4 kernel (`0 sorry`, zero skipped proof steps inside Lean).
- **`--verify-native`:** Verify pure compilation + zero-dependency native certifying verifier (`alien-verify`).
- **`--native`:** Use native verifier backend with `--verify` (alias for `--verify-native`).
- **`--lean`:** Extract pure Alien `--file` to Lean 4 via `alien-lean`.
- **`--render <alien-h\|py\|js\|ts\|rust\|go\|erl\|cpp\|swift\|kotlin\|compact>`:** Render `--file` to human-readable Alien-H (`.alh`), Python, JS, TS, Rust, Go, Erlang, C++20, Swift, or Kotlin (with `;;` docblocks preserved) or compact 1-token Alien via `alien-render`.
- **`--fmt`:** Format/flatten `--file` (`let`->`let*`, `->>`, `cond`, `and`/`or`) via `alien-fmt`.
- **`--fmt-in-place`, `-i`:** Format `--file` in place (implies `--fmt`; requires a regular file).
- **`--fmt-check`:** Check if `--file` needs formatting (implies `--fmt`; exits non-zero on diff).
- **`--expand-macros`, `--macroexpand`:** Expand pure `defmacro` forms in `--file` via native sandbox (stdout or `--out <path>`).
- **`--no-macro-cache`:** Bypass both tiers of the [macro expansion cache](#macro-expansion-cache).
- **`--emit-air`:** Emit verified AIR-H IR for `--file` (stdout or `--out <path>`). With `--acr --target win64`, emit the module
  that such a build optimizes, in which each ACR runtime hook already is its runtime call.
- **`--emit-air-l`:** Emit verified AIR-L IR for `--file` (stdout or `--out <path>`).
- **`--setup-git-diff <alien-h\|py\|js\|ts\|rust\|go\|erl>`:** Configure Git `diff.alien.textconv` + `.gitattributes` atomically for `*.aln` and `*.als`.

### Target, Optimization, Verification & Output Flags

- **`--target <triple>`:** Target OS/arch (default `x86-64-linux`, or `aarch64-apple-darwin` on a [macOS Apple Silicon host](multi-target.md#native-macos-apple-silicon-host-build); see [Multi-Target Guide](multi-target.md)):
  - **Linux & Android:** `x86-64-linux`, `aarch64-linux`, `aarch64-linux-android`, `x86-64-linux-android` (aliases: `x86_64-linux`, `arm64-linux`, `aarch64`, `arm64-android`, `android-x64`)
  - **Apple & Windows:** `aarch64-apple-darwin`, `aarch64-apple-ios`, `aarch64-apple-ios-sim`, `x86-64-pc-windows-msvc` (aliases: `arm64-macos`, `arm64-ios`, `arm64-ios-sim`, `win64`)
  - **WebAssembly:** `wasm32-unknown-unknown` (`wasm32`, `wasm32-web`), `wasm32-wasi` (`wasm32-wasip1`)
  - **Freestanding bare-metal / object (Typed Alien-S):** `x86-64-none` (aliases: `x86_64-none`,
    `x86_64-unknown-none`, `x86-64-unknown-none`, `x86_64-none-elf`), `aarch64-none` (aliases: `arm64-none`,
    `aarch64-unknown-none`, `aarch64-none-elf`), `aarch64-apple-none` (aliases: `arm64-apple-none`,
    `aarch64-apple-none-macho`; Mach-O64 `.o` / flat `.bin`, zero `x18`/`x28`, `_sym` prefix), and
    `wasm32-none` (alias: `wasm32-unknown-none`; standard LLVM Wasm32 relocatable `.o` with `linking` v2 +
    `reloc.CODE` for `wasm-ld --gc-sections`)
- **`--a64-lse` / `--no-a64-lse`:**
  - Force ARMv8.1-A LSE atomics (`casal`/`ldaddal`/`swpal`) on or off (baseline ARMv8.0 LL/SC) for AArch64 targets (also `ALIEN_A64_LSE=1|0`; CLI overrides env).
  - Auto-enabled on `aarch64-apple-darwin`, `aarch64-apple-ios-sim`, and `aarch64-apple-ios` with `--minos >= 26` (Apple A12+ floor matching Apple Clang); disabled on iOS `< 26` (default `16.0` and `17.x`/`18.x`), `aarch64-linux`, and `aarch64-linux-android`.
  - Static ARMv8.0 CRC32 requires `--minos >= 17` on iOS (A10+ floor; iOS `< 17` uses software CRC32C).
- **`--a64-dotprod` / `--no-a64-dotprod`:**
  - Emit ARMv8.2-A `+dotprod` `sdot` and `udot` (`--a64-dotprod`) or their baseline ARMv8.0-A NEON widening-multiply and pairwise-add sequences (`--no-a64-dotprod`) on AArch64.
  - The compiler rejects combining these flags.
  - Neither flag affects a dot product behind `(cpu-has-a64-dotprod)` or in an `(attrs a64-dotprod)` leaf, which always uses the instruction ([guide](alien-s.md#aarch64-neon-dotprod-and-i8mm-operations)).
  - Disabled by default on every AArch64 target (including `aarch64-linux`, `aarch64-linux-android`, `aarch64-apple-darwin`, `aarch64-apple-ios-sim`, and `aarch64-apple-ios`) so default builds stay portable across ARMv8.0-A and A10/A11/A12-class devices without `FEAT_DotProd`.
- **`--a64-i8mm`:** Typed Alien-S on AArch64 only, with `--allow-fp-simd`. Emit ARMv8.6-A `SMMLA` for `v128-smmla-i8->i32` in every leaf. Off by default, so a leaf gets the baseline form unless it has a `(cpu-has-a64-i8mm)` check or an `(attrs a64-i8mm)` contract, which need no flag. It does not affect `sdot` and `udot`.
- **`--wasm-relaxed-simd`:** Typed Alien-S on `wasm32-none` only, with `--allow-fp-simd`. Permit the relaxed int8 dot products and record the `relaxed-simd` target feature. Off by default.
- **`--fp-contract=<fast\|off>`:** `off` (default) preserves separate multiply and add/subtract rounding; `fast` may fuse eligible single-use products. Explicit FMA builtins always fuse, XAO isolates `fast` cache keys, and JIT accepts `off` only.
- **`--acr`:**
  - Opt into the first-party **ACR** M:N preemptive green-actor runtime (`--runtime=acr`; zero overhead on default stock builds; see [Concurrency Guide](concurrency-guide.md) and [ACR Reference](acr.md)).
  - ELF builds honor `--caps`, `--check-contracts`, and `-g` (DWARF 4), and fail closed on `--trace` and `--profile`/`--profile-json`.
  - Apple targets (`darwin`/`ios`/`ios-sim`) require `--out-obj`/`--link-*` (Mach-O with kqueue + libSystem pthreads; iOS is always `--lib`); Android and Linux `--lib` emit pthread ELF64 objects supporting `--file`, `--lib`, `--lib-prefix`, `--emit-header`, `--emit-modulemap`, `--gc-size`, `--strict-types`, and `-O2` (`<pfx>alien_lib_shutdown()` joins all ACR threads before returning `0`; see [ACR Reference](acr.md#4-cli-flags-and-runtime-configuration-knobs)).
  - Windows x64 (`x86-64-pc-windows-msvc` / `win64`) requires `--out-obj` or `--link-exe` (`-O1`/`-O2`, COFF with Windows Fibers, Winsock2 `WSAEventSelect` + thread-pool wait, `/cetcompat`, and `synchronization.lib`). The [Windows guide](windows.md) lists the accepted flags and the calls that fail to compile; the [ACR Reference](acr.md#6-native-windows-x64-x86-64-pc-windows-msvc) covers the runtime.
- **`--runtime <stock\|acr>`, `--runtime=<stock\|acr>`:** Explicitly select the default OS-thread runtime (`stock`) or the opt-in M:N green-actor runtime (`acr`).
- **`--acr-workers <N>`, `--acr-workers=<N>`:** Set `ALIEN_ACR_WORKERS` for the driver-launched run (`1..256`). For a standalone binary, set that environment variable at launch; the flag is not embedded in the binary.
- **`--acr-coop`:** Omit preemption polls for ACR fairness ablations. Requires `--acr` and cannot be combined with `-O2`. Loops in the cleanups of a killed actor are [not bounded](acr.md#isolation-scheduling-work-stealing-pooling-and-fault-tolerance) in this mode.
- **`--acr-rt-qos`:** Opt-in soft-real-time QoS build: stamps [`lib/acr_tls_mods/acr_qos.aln`](../lib/acr_tls_mods/acr_qos.aln) enabled (requires `--acr`; runtime alternative is `ALIEN_ACR_RT_QOS=1`).
- **`--no-actor-fastpath`:** Disable [stock delegation](acr.md#1-zero-stock-cost--repository-layout) for eligible actor-free x86-64 files under `--acr`.
- **`--bin`, `--out-elf <path>`:** Output ELF64 path (or a clang-linked Mach-O on a macOS host; default: temp file cleaned up after run).
- **`--out-obj <path>`:** Emit a relocatable object (`ELF64` `.o` on Linux/Android, `Mach-O` `.o` on Apple, `COFF` `.obj` on Windows) or a final `.wasm` module (`wasm32`); zero external tools.
- **`--function-sections`:** With `--lib --out-obj`, emits per-function ELF `.text.<sym>` sections (for linker `--gc-sections`) or Mach-O subsections/atoms (for `-dead_strip`).
- **`--hidden`:** With `--out-obj` on ELF64, Mach-O64, or `wasm32-none` targets (`--lib --out-obj`,
  `--lib --freestanding --out-obj`, `--target *-none --out-obj`, and `--alien-s --out-obj`), marks every
  defined global symbol hidden (`STV_HIDDEN` on ELF64; `N_SECT | N_EXT | N_PEXT` private external on
  Mach-O64; `WASM_SYM_VISIBILITY_HIDDEN` in `linking` v2 on `wasm32-none`) while keeping internal/local
  symbols (including Typed Alien-S `def-` helpers) local (`STB_LOCAL` / non-external `N_SECT` /
  `WASM_SYM_BINDING_LOCAL`) and undefined external references default (`STB_GLOBAL + STV_DEFAULT` /
  `N_UNDF | N_EXT` / `WASM_SYM_UNDEFINED`). When combined with `--emit-header`, wraps declared prototypes in
  `#pragma GCC visibility push(hidden)` / `#pragma GCC visibility pop` under GCC/Clang (zero macro
  definitions, collision-free with any `export-c` identifier) for clean
  `-Wall -Wextra -Werror -Wreserved-identifier` C11/C++20 shared-library and `wasm-ld --export-dynamic`
  linking. Rejected fail-closed without `--out-obj`, on Windows COFF or hosted Wasm32
  (`wasm32-unknown-unknown`/`wasm32-wasi`) targets, and with `--emit-lib-rt`. A Typed Alien-S leaf can override it with
  [`(attrs (visibility default))`](alien-s.md#symbol-visibility-attrs-visibility-default).
- **`--lib`:** Library mode (valid with `--out-obj`/`--link-*`; implied and required on `aarch64-apple-ios*`). Exports `(export-c ...)` symbols plus the 6 core lifecycle exports (and 13 hosted POSIX native `ext-bytes` exports unless shaken under `-Os` when unused).
- **`--lib-prefix <ident>`:** ASCII C identifier prefix for the emitted library lifecycle exports (`<pfx>alien_*`, 6 core plus hosted POSIX native `ext-bytes` exports).
- **`--lib-tc=<gs|r15>` (`--lib-tc <gs|r15>`):**
  - Thread Context base-register mode for `x86-64-linux --lib` objects (default: `gs`).
  - `r15` emits a closed-bundle object pinning `r15` as TC with zero `%gs:`, `rdgsbase`/`wrgsbase`, or `arch_prctl` GS syscalls (compiling runtime helpers live instead of using `gs:` templates), fails closed on `!jit`, `--freestanding`, `--check-only`, XAO, and daemon modes, and isolates `--mod-cache` keys.
  - Under `r15` (and on Android x86-64, which also pins `r15`), a function that reaches no call, trap, heap allocation, write barrier, multi-value return or thread-context access may still allocate `r15` as an ordinary callee-saved register, saved and restored around its body.
  - Register-heavy call-free code such as the scalar SHA-256 block routine therefore spills no more than under `gs`, and the `-g` call-frame information records the save, so debuggers and unwinders recover the caller's thread context.
  - `--acr --lib` rejects any explicit `--lib-tc` value (`gs` or `r15`).
- **`--lib-shared-rt`:** With `--lib --out-obj`, emit only user functions, user globals, C-ABI export wrappers, and a local `xa_lib_mod_desc` descriptor with zero `rt_*` runtime bodies so multiple `--lib` modules can share one runtime object (`ELF64` Linux/Android and `Mach-O` Apple).
- **`--emit-lib-rt`:** With `--lib --out-obj <alien_rt.o>`, emit one shared Alien runtime object with hidden (`STV_HIDDEN` / `N_PEXT`) `rt_*` symbols and a thread-safe multi-module GC registry for linking `--lib-shared-rt` modules (no `--file` required).
- **`--rt-from <m1.o,m2.o,...>`:** Repeatable or comma-separated list of `--lib-shared-rt` `.o` paths passed with `--emit-lib-rt` to shake `alien_rt.o` down to the exact transitive closure of undefined `rt_*` symbols (omit for a full reusable compact-lib runtime).
- **`--strict-c-abi`:** Reject narrow 61-bit `i64`/`fixnum` Alien target parameters for C `i64` (`int64_t`)
  `export-c` and `ffi-callback` entries (requires `--out-obj` or `--link-*`; still allows `i64`/`fixnum`
  returns, C `i32`/`u32` parameters, and `0..64`-parameter `extern-c` calls), and apply fail-closed default
  `:on-error` sentinels (`-1` for `i32`/`i64`, `UINT32_MAX` for `u32`, `UINT64_MAX` for `u64`, `0`/`NULL`
  for `c-ptr`, `false` for `bool`) when `:on-error` is omitted on `export-c` (explicit
  `:on-error <const-int>` on integer/pointer returns or `:on-error t|true|nil|false` on `bool` returns still
  overrides).
- **`--win64-leaf-tier2`:** On `x86-64-pc-windows-msvc --lib`, let leaf `export-c` entries with a pre-effect
  bailout use the Tier-2 fast clone (an SEH epilogue form, recognized by the Windows unwinder, that jumps to
  the general trampoline). It is off by default, and the Win64 Tier-2 outcomes then keep the general
  trampoline. It is rejected on other targets and without `--lib`, and is live-qualified on Windows 11 23H2
  ([design](designs/compiler/alien-leaf-cabi-design.md#77-wave-4f-3-win64-tier-2-leaf-bailout-via-the-live-rtlvirtualunwind-gate-landed)).
- **`--wasm-no-eh`:** `wasm32`: emit no exception handling (no tag section, `try`, or `throw`);
  uses error-flag unwinding (zero Wasm EH opcodes) supporting catchable `xa-try` while trapping
  (`unreachable`) on uncaught errors rather than returning `export-c :on-error` sentinels (keeping
  `alien_last_error`). An uncaught Alien trap (including an uncaught `call-c-fn` null-pointer or
  out-of-range trap) or a host exception from `extern-c` / `call-c-fn` throws to the host and requires
  catching it and calling `alien_wasm_reset()` at top level before reusing the instance.
- **`--wasm-no-simd`:** `wasm32`: emit no `v128` types or `0xFD` SIMD opcodes (runtime copies scalarized to `i64` pairs; loops stay scalar; explicit vector ops fail closed).
- **`--wasm-no-tail-call`:** `wasm32`: emit `call` + `return` instead of `return_call` / `return_call_indirect` (self tail loops keep constant stack; other tail-call chains use the host stack).
- **`--wasm-compact`:** `wasm32`: 192 KiB shadow stack, 4 KiB output buffer, 64 KiB FFI arena, and 64 KiB default nursery (explicit `--gc-size` still overrides).
- **`--wasm-strip`:** `wasm32`: omit the custom `name` section.
- **`--wasm-min-pages <N>`:** `wasm32`: initial linear memory floor in 64 KiB pages, `1..65536` (default `min(128, max-pages)`; actual initial pages = `max(image pages, N)`).
- **`--wasm-max-pages <N>`:** `wasm32`: linear memory maximum in 64 KiB pages, `1..65536` (default `4096` = 256 MiB; e.g. `32768` = 2 GiB).
  - The copying GC (every profile except `--wasm-embedded`) evacuates the old generation into a second mapping when it can,
    and otherwise compacts it in place. In-place collections need no extra room, but each one passes over the whole old
    generation, and they become more frequent as the live set nears the maximum. In the default profile, 300 rounds that
    each dropped 4 MB took 17 major collections with 30% of 256 MiB retained, 22 with 70%, 39 with 86% and 220 with 94%.
  - One mapping holds at most 1 GiB, whatever the maximum, so a larger old generation is always compacted in place. One
    object is at most 512 MiB.
  - A host can grant an imported memory less than the module declares. The same rules then apply to the memory that it
    grants.
  - Running a `wasm32-wasi` program with your own loader on Node 22? Start it with `node --no-turbo-fast-api-calls`; Node
    can otherwise crash in its own `fd_write` (exit 139) after memory has grown
    ([details](multi-target.md)).
- **`--wasm-stack-size <KiB>`:** `wasm32`: shadow root stack size in KiB, `128..16384` (default `1024` KiB; `192` KiB under `--wasm-compact`; 64 KiB red zone preserved; validated against `--wasm-max-pages`).
- **`--wasm-import-memory`:** `wasm32-web` only: import non-shared `env.memory` with certified `(init-pages, max-pages)` limits and omit section 5 (no defined memory).
- **`--wasm-minimal-abi`:** `wasm32 --lib` only (requires `--wasm-no-eh` or `--wasm-embedded`): export only
  `memory` and user `(export-c ...)` functions, omitting the 15 `alien_*` ABI-v1 host helpers,
  `$g_leaf_err`, and the static overflow diagnostic string (`0` globals, `0` data segments on pure-scalar
  MCU modules) while preserving 100% 61-bit signed and 60-bit unsigned overflow trap safety (`unreachable`)
  and automatic lazy runtime initialization on heap-using modules. Fails closed when `--lib` or
  `--wasm-no-eh` is absent, when the module declares `extern-c` imports or uses `call-c-fn` indirect calls
  (needing `alien_wasm_reset()`), or when a non-WASI module uses stdout/stderr output
  (`print`/`write-stdout`, needing `alien_out_*`).
- **`--wasm-reloc`:** `wasm32-unknown-unknown --lib --wasm-embedded --out-obj <path.o>` only: emit a standard LLVM WebAssembly Object File Linking v2 relocatable `.o` (`env.__linear_memory`, `linking` v2 `WASM_SYMBOL_TABLE`, and 5-byte padded LEB128 `reloc.CODE` entries) directly linkable with C11 `.o` files via `wasm-ld` (see [`docs/multi-target.md`](multi-target.md)).
- **`--wasm-embedded`:** `wasm32`: shorthand for `--wasm-no-eh --wasm-no-simd --wasm-no-tail-call --wasm-compact --wasm-strip --wasm-min-pages 1` (needs no exception-handling, SIMD, or tail-call Wasm proposal; pure-scalar zero-GC modules compact down to a single 64 KiB page under `--wasm-max-pages 1`).
  - The exact unstripped 5-flag combination `--wasm-min-pages 1 --wasm-no-eh --wasm-no-simd --wasm-no-tail-call --wasm-compact` activates the same embedded runtime profile (16 KiB default nursery, compact TC/stack, lazy FFI arena) while keeping the custom `name` section.
  - Callers wanting standard stack or GC sizes alongside those five flags can pass explicit `--wasm-stack-size <KiB>` or `--gc-size <bytes>` (or raise `--wasm-min-pages 2`).
- **`--freestanding`:** Native ELF64 and Mach-O64 `--lib --out-obj` (`x86-64-linux`, `x86-64-linux-android`,
  `aarch64-linux`, `aarch64-linux-android`, `aarch64-apple-darwin`, `aarch64-apple-ios`,
  `aarch64-apple-ios-sim`): fail-closed zero-GC, zero-libc, `0`-undefined-symbol leaf shaking (`-nostdlib`
  linkable). Supports both pure-scalar lifecycle-guarded modules (`rt_lib_fs_guard`) and zero-lifecycle
  `c-ptr`/`u64`/`f32`/`f64`/FFI/FP16 leaf modules (`--emit-header` omits absent lifecycle declarations and
  `alien_last_error()` notes; unboxes raw 64-bit `c-ptr`/`u64` including `>= 2^60` Android TBI pointers
  across non-conflicting `c-ptr`/`u64` exports and pure FFI pointer flows, while conflicting duplicate
  export signatures, boxed-tag ops like `fixnump`, or passing a non-`c-ptr` value into a shared pointer
  helper keeps that helper's parameter boxed for all callers using a 32-slot (1,024-byte) per-call stack
  scratch area that fails closed with a trap if more than 32 distinct `>= 2^60` boxed pointers are allocated
  in one call; supports `ffi-read-{u8,u16,i32,u32,u32-be,i64-fx,f32,f64}`,
  `ffi-write-{u8,u16,i32,u32-be,i64,u64,u64-be,ptr,f32,f64}`, `ffi-ptr-null?`, `ffi-null-ptr`,
  `ffi-ptr-add`, `ffi-memcpy`, `ffi-memset`, `ffi-memeq`, `ffi-copy-at`, `ffi-find-byte`, `ffi-f64-dot-ptr`,
  `ffi-crc32`, `ffi-crc32c`, `f16-bits->f32`, `f32->f16-bits`, strict tag/range return checks, and
  `ud2`/`brk #0` trap sinks; rejects heap allocation, BigInt-returning `ffi-read-{i64,u64,u64-be,ptr}`,
  `c-str`/`c-bytes`, `extern-c` imports, `call-c-fn` indirect calls, `xa-try`, IO, mutable globals, and
  non-trivial top-level init).
- **`--emit-header <path>`:** Emit a deterministic C99/C11/C++20 header for lifecycle and `(export-c ...)`
  symbols (guarding `<stdbool.h>` to C only and checking identifiers against a built-in
  C99/C11/C23/C++20/GNU denylist covering keywords, `std`, `linux`/`unix`, C23 `unreachable`,
  standard-library functions including `<math.h>`/`<complex.h>` `f`/`l` variants, common standard-header
  macros/types such as `assert`/`EOF`/`FILE`/`INT_MAX`, and `__`; portable consumers should still use a
  module-specific export prefix or `--sym-prefix` against platform/third-party headers) or Typed Alien-S
  exports (`const uint8_t *<name>_base, int64_t <name>_len` for read-only `(slice u8)`,
  `uint8_t *<name>_base, int64_t <name>_len` for `(slice u8 mut)`, and `const T *` / `T *` for
  `(ptr T [mut])`).
- **`--header-size-t`:** Opt-in Typed Alien-S (`--alien-s` / `*-none`) modifier for `--emit-header` that
  emits `size_t <name>_len` instead of `int64_t <name>_len` for slice length parameters (with a C11/C++11+
  `sizeof(size_t) == sizeof(int64_t)` assertion and `+0 B` object-file parity) so C11 and C++20 callers
  passing `sizeof(...)` or `std::vector::size()` compile cleanly under `-Wconversion -Wsign-conversion`.
  Callers must pass lengths in `0..INT64_MAX`: values `> INT64_MAX` are reinterpreted as negative `int64_t`
  (checked element/subslice/wipe/crc accesses trap fail-closed with zero OOB reads/writes, while `(len s)`
  observes the negative value and `(< i (len s))` loops run 0 times and return normally without trapping).
  Rejected without `--emit-header` and on hosted non-Alien-S targets.
- **`--emit-struct-defs`:** Opt-in Typed Alien-S modifier for `--emit-header` that emits C99/C11/C++20 `typedef struct` definitions for module `struct-layout` declarations (`#pragma pack(push, 1)` for `:packed`, `struct <Nested>` C++20-safe nested field types, field/struct name collision rejection) together with language-guarded `sizeof` and per-field `offsetof` static assertions (`static_assert` in C++20, `_Static_assert` in C11, typedef-array fallback in C99). Rejected without `--emit-header`.
- **`--header-portable`:** Opt-in Typed Alien-S modifier for `--emit-header` that keeps target-specific
  numbers out of the header, so one header serves targets whose pointers aren't the same width. It drops the
  `<struct>_SIZEOF` and `<struct>_OFF_<field>` macros and the `sizeof`/`offsetof` assertions
  `--emit-struct-defs` would otherwise write, while a field that asked for `:align` keeps its alignment. The
  target that compiled the module still checks every layout it asserts elsewhere. Rejected without
  `--emit-header`, and `--header-size-t` can't join it, because that flag asserts a 64-bit `size_t`.
- **`--header-guard <NAME>`:** The include guard for a Typed Alien-S `--emit-header`, instead of the one the
  compiler derives from the header name. The name has to pass the same C99/C11/C23/C++20/GNU identifier
  denylist as every other header name, and it can't take a spelling the header needs for itself, such as a
  struct field or `ALIEN_S_STATIC_ASSERT`. Rejected without `--emit-header`.
- **`--emit-modulemap <path>`:** Emit a Clang/Swift `module.modulemap` for the `--emit-header` header. Typed
  Alien-S builds take it too, and there the modulemap names the header by its basename, because Clang looks
  for it beside the modulemap. The two paths therefore have to share a directory, and the comparison reads
  each directory in one normalized form, so `./sub/t.h` pairs happily with `sub//module.modulemap`, and
  a relative path pairs with the absolute spelling of the same directory because the driver reads it
  against the working directory first. When the two flags travel together, neither path may carry a `..`
  component, since cancelling one lexically would let `lnk/../t.h` hide where a symlink really leads. `/t.h`
  therefore doesn't pair with `module.modulemap`, and a paired `lnk/../t.h` is refused outright. A header
  on its own keeps the old freedom, because `--emit-header ../inc/t.h` without a modulemap has no directory
  to agree with. Both `alien` and `alien-compiler` apply the same rule, and
  a Typed Alien-S build rejects the flag without `--emit-header`.
- **`--module-name <Name>`:** The module name a Typed Alien-S `--emit-modulemap` declares, for when the
  header stem isn't the name consumers import (`--emit-header ampk.h --module-name Ampk`). Without it the
  stem decides. Rejected without `--emit-modulemap`, and a name Clang wouldn't accept is rejected too.
- **`--android-api <N>`:** Android API level (`21..99`, default `26`) for NDK linking.
- **`--minos <ver>`:** Apple `LC_BUILD_VERSION.minos` (`<major>[.<minor>[.<patch>]]`, `major` `1..999`, `minor`/`patch` `0..255`, Apple targets only).
- **`--sdk-version <ver>`:** Apple `LC_BUILD_VERSION.sdk` (`<major>[.<minor>[.<patch>]]`, `major` `1..999`, `minor`/`patch` `0..255`, Apple targets only).
- **`--link-exe <path>`:** Emit a temp `.o` and link a native executable via host `cc`. On Windows it needs `lld-link` or `link.exe` on the path, plus the SDK import libraries and `libcmt.lib` where the linker can find them, so a Linux cross-build usually wants `--out-obj` instead ([Windows guide](windows.md)).
- **`--link-shared <path>`:** Emit a temp `.o` (`--lib`) and link a shared library (`.so`/`.dylib`/`.dll`) via host `cc` (NDK clang on Android; `lld-link`/`link.exe` on Windows; unsupported on `wasm32`). A Windows `--lib` object carries its own `-export:` directives, so the DLL exports the lifecycle entries and every `export-c` symbol without a `.def` file. On Windows `--link-shared` publishes only that DLL, though, and it doesn't publish the import library the linker wrote beside its staged output. Load such a DLL dynamically with `LoadLibrary` and `GetProcAddress`. A host that links imports at build time should instead take the `--lib --out-obj` object and link it directly, for example with `link.exe /dll /noentry /out:sample.dll /implib:sample.lib lib.obj kernel32.lib ws2_32.lib bcrypt.lib` or the same flags to `lld-link`, so the import library names `sample.dll` ([Windows guide](windows.md#libraries-and-c)).
- **`--soname <name>`:**
  - ELF `DT_SONAME` for `--link-shared` on Linux/Android (`1..255` bytes of `[A-Za-z0-9._+-]`, passed as `-Xlinker -soname -Xlinker <name>`).
  - Android defaults soname to the output filename, always adds `-Wl,-z,noexecstack` and `-Wl,-z,text`, and keeps only `(export-c ...)` plus the emitted lifecycle symbols `GLOBAL` (`rt_*`/`xa_*` stay `LOCAL`).
- **`--link-staticlib <path>`:** Emit a temp `.o` (`--lib`) and archive a static library (`.a`/`.lib`) via host `ar` (`llvm-ar rcsD --format=darwin` on non-macOS Apple cross-builds).
- **`--link-lib <name>`:** Repeatable library name (`-l<name>`) forwarded to `--link-exe`/`--link-shared`.
- **`--link-dir <dir>`:** Repeatable library search directory (`-L<dir>`) forwarded to `--link-exe`/`--link-shared`.
- **`-O1`, `--O1`:** Default fast optimization tier (full AIR-H/AIR-L optimizer and register allocator).
- **`-O2`, `--O2`:** Release optimization tier (AST CSE/SRA/BCE/inlining, FBIP reuse, known-closure specialization, running GC-slot counts).
- **`-Os`, `--Os`:** Size-aware optimization tier (keeps zero-bloat `-O2` CSE/GVN/LICM/FBIP/SIMD passes
  while capping inlining, skipping loop cloning/peeling, lowering non-loop AArch64 allocations directly to
  `bl rt_alloc`, and shaking unused `--lib` `ext-bytes` runtime routines). Under `--lib -Os` without `-g`,
  unreachable `BTBL2` backtrace tables and `xen_*` function-name strings are omitted (reducing `.data` and
  `.rela.data` relocations; dynamic arity errors fall back to `function` and backtraces omit user names;
  pass `-g` to preserve full names).
- **`-g`, `--debug-info`:**
  - Add DWARF 4 debug info to x86-64 and AArch64 Linux output (static ELF, `--out-obj`, `--link-*`), Apple Silicon Mach-O 64 (`--out-obj`, `--link-staticlib`, plus macOS-host `--link-exe` / `--link-shared` emitting `<out>.dSYM` via `dsymutil`), Windows x64 PE/COFF (`x86-64-pc-windows-msvc` `--out-obj`, `--link-staticlib`), and WebAssembly (`wasm32-web`, `wasm32-wasi`, `wasm32-unknown-unknown` `--out-obj` `.wasm` custom sections; see [DEBUG-INFO.md](debug-info.md)).
  - Emits `.debug_line` (function entries plus exact per-statement lines), `.debug_info` subprograms (with
    formal parameters, `DW_TAG_variable` locals via `.debug_loc`, and nested `DW_TAG_inlined_subroutine`
    frames across ELF and Apple Mach-O 64, plus formal parameters on Win64 COFF), `.debug_frame` unwind
    rules on native targets (including x86-64 `rbx`/`r14`/`r15` and AArch64 `x19`..`x28` callee-saved
    registers), and source-named symbols for `gdb`, `lldb`, `dsymutil`, `addr2line`,
    `perf --call-graph=dwarf`, and WebAssembly DWARF consumers (`llvm-dwarfdump`, browser DevTools) while
    keeping code/data bytes identical (except under `--lib -Os`, where `-g` retains `BTBL2` and `xen_*`
    debug names as noted under `-Os`).
- **`--debug-prefix-map OLD=NEW`:** With `-g`, rewrites source paths matching `OLD` or `OLD/` to `NEW` (repeatable, first match wins; splits on first `=`, so use `.=.` when a path contains `=`; see [DEBUG-INFO.md](debug-info.md#7-paths--reproducible-builds---debug-prefix-map)).
- **`--diag-format=rich|plain` (`--diag-format <rich|plain>`):** Controls compiler error and warning formatting. `rich` (default) preserves the original error line and appends source-line caret snippets plus bounded edit-distance (`<= 2`) "did you mean" hints; `plain` (or `ALIEN_DIAG_PLAIN=1`) prints only single-line raw diagnostics.
- **`--error-format=text|json` (`--error-format <text|json>`):** Selects human-readable text diagnostics (`text`, default) or single-line RFC 8259 UTF-8 JSON envelopes (`json`) on stdout (`{"ok":true,"diagnostics":[]}` on clean `--check-only`, or `{"ok":false,"diagnostics":[{"file":...,"line":N,"col":N,"severity":"error","code":...,"message":...}]}` on compile, bundler, `.alh` surface, `-Werror`, or CLI errors). Cannot be combined with `--json` (exits 2).
- **`--warn=<unused|shadow|unreachable|non-exhaustive|implicit-any|all>` (`--warn <list>`):** Opt-in static
  source warnings (off by default; comma-separated such as `--warn=unused,non-exhaustive` or repeatable).
  `unused` reports unused imports, unused private `def-`/`defun-local` functions, and unused `let`/`let*`
  bindings (ignoring `_`-prefixed names and conservatively skipping `let`/`let*` bodies that invoke a
  locally defined `defmacro`); `shadow` reports inner `let`/`let*` bindings that shadow an outer parameter
  or local binding; `unreachable` reports `cond` arms after an unshadowed unconditional catch-all (`t`,
  `else`, `otherwise`), `match` arms after an unguarded wildcard or catch-all variable pattern (preserving
  guarded `:when` arms and literal/constructor patterns), and dead constant-condition `(if nil ...)` /
  `(if t ...)` branches present in user source; `non-exhaustive` reports `(match ...)` expressions over
  locally declared `(data ...)` ADTs that omit one or more constructors without an unguarded catch-all;
  `implicit-any` reports top-level `def`/`def-` parameters or return types that omit type annotations or use
  explicit `any` (explicit opt-in; not included in `all` so gradual-typed code stays clean under
  `--warn=all`); `all` enables `unused`, `shadow`, `unreachable`, and `non-exhaustive`. Respects
  `--diag-format=rich|plain`, `ALIEN_DIAG_PLAIN=1`, and `--json` (emitting a structured `"warnings"` array).
- **`-Werror`, `--warn-error`:** Treat any emitted `--warn` diagnostic as a compile error (exits non-zero in both text and `--json` modes, aborting before writing any output artifact).
- **`--shake` / `--no-shake`:** Whole-program dead-code elimination (tree-shaken ELF64, AArch64, ACR,
  `--out-obj`/`--lib`, and Wasm32 user/data/post-pass shaking) is on by default. In programs with entry-unit
  code or `export-c` roots, unreachable imported module exports (`mod/fn`) and their transitive helpers are
  stripped before AIR lowering; standalone `(module ...)` units with no entry-unit forms retain all module
  exports automatically. `--no-shake` disables shaking on both native and Wasm32 (retaining unreachable
  imported `mod/fn` exports for direct `--call mod/fn` invocation and unshaken closure audits such as
  `examples/alien_os/hal/build_hal.aln`, whose `[SIZE]` lines therefore report unshaken closure sizes
  rather than shipped tree-shaken sizes). An explicit `(export ...)` list still drops unexported definitions in
  every mode, `--no-shake` included, for executables and `--lib` objects alike. Dropped user definitions are
  still validated (name/arity, static types, `--strict-types`), so shaking never hides compile errors.
- **`--caps <list>`:** Restrict static capabilities: `none`, `all`, or a comma list of `io`, `fs-ro`, `fs-rw`, `fs`, `net`, `exec`, `actors`, `jit`, `try`, `ffi`, `trace` (unknown names are an error). Raw `c-ptr` foreign memory and lock-free atomic builtins (`ffi-read-*`, `ffi-write-*`, `ffi-atomic-{load-acq,store-rel,cas,xadd}-{u32,i64}`, `ffi-atomic-fence!`; see [multi-target.md](multi-target.md#foreign-memory-builtins-ffi-)) require `!ffi` / `--caps ffi` and are rejected under `--caps none`.
- **`--otel` / `--no-otel`:** Toggle OpenTelemetry tracing instrumentation (default `--no-otel`; accepted by `alien` and `alien-link`).
  - Under `--no-otel`, all 30 Layer A tracing forms are statically validated (arity, `OtelSyncOpTok` non-escape whitelist, transitive metadata purity, `--caps`, and pre-erasure static types) and then erased to zero runtime cost (preserving left-to-right operand evaluation on provider/lifecycle forms and keeping the 9 pure `otel-kv-*` constructors intact).
  - Cache keys (`+otel`/`-otel`), `XAO9` object headers (`flags` bit 5), `XIF1` feature markers (`(__xa_xif_feat "otel")`), and `--lib-shared-rt` link guards (`rt_lib_abi_v1_otel_on` / `rt_lib_abi_v1_otel_off`) isolate `--otel` and `--no-otel` builds and reject mixed links.
  - `--otel` is rejected for freestanding bare-metal targets (`--freestanding`, `x86-64-none`, `aarch64-none`) and compact-TC Wasm32 builds (`--wasm-embedded` / `--wasm-compact`).
- **`--check-contracts`:** Enable runtime `requires`/`ensures` contract checks (both targets; rejected with `--xao-cache`, `--jit-aln`, `--eval-fast`, `--compile-daemon` and the daemon controls).
- **`--verify-ir`:** Check lowered user AIR and backend invariants for x86-64 or AArch64 ELF, native objects (including `--caps ffi` `0..64`-parameter `extern-c` `call.ext` calls), XAO (isolated XAO cache keys; `--fast` runs cold), and Wasm32 (`wasm32-wasi`/`wasm32-web` user AIR verification, target-sized shadow-stack frame bounds, and independent binary section/function/code-framing/memory/data checks). Rejects other privileged AIR ops and is unsupported on JIT and ACR.
- **`--no-typecheck`:** Skip offline static type checking and type-inference rounds for fast scripting/JIT iteration (see [`--no-typecheck` Reference](#--no-typecheck-reference--compatibility)).
- **`--check-only`:**
  - Run all compile checks on `--file` / `--aln-manifest` (reader, macros, name/arity, static types, `--strict-types`, `!T`, `--caps`, codegen) into a temp directory and discard the artifact without running it.
  - Use `--check-only --lib` to validate `export-c` declarations without a program entrypoint. The driver checks the selected target's library object (including `--target wasm32-web`) and discards it.
  - Prints `Checked <file> (no errors, no artifact) in <ms> ms` (or JSON `stage: "check"`); rejected with `--bin`/`--out-elf`, `--out-obj`, `--link-*`, `--emit-header`, `--emit-modulemap`, `--run`, `--acr`, `--strict-c-abi`, `--a64-lse`/`--no-a64-lse`, `--a64-dotprod`/`--no-a64-dotprod`, `--assemble`, and non-compile modes.
- **`--strict-types`:** Require explicit type annotations on all top-level user defs and forbid implicit/explicit `any`, bare containers/generics, and unconstrained untyped lambdas (see [`--strict-types` Reference](#--strict-types-reference--compatibility)).
- **`--opt`:** Run proof-carrying E-Graph AST optimizer (`alien-opt`) before compile or verify.
- **`--opt-laws <path>`:** Custom agent rewrite laws file for `--opt` (disallowed with `--verify` / `--verify-native`).
- **`--opt-stats`:** Pass `--stats` to `alien-opt` and print OPT summary before compile.
- **`--opt-notes`:** Capture structured, deterministic per-function optimization-bailout diagnostics inline
  inside the single real compiler invocation across all eight `-O2` passes (`sroa`, `ipa`, `licm`,
  `loop_vec`, `loop_slp`, `bw`, `pwf`, `wide_simd`). Combine with `--json` for versioned single-line JSON
  (`schema_version: 1`) or `--opt-notes-out <path>` for a standalone deterministic report. Target hot
  functions with repeatable `--opt-notes-fn <spec>` (unquoted CSV or One-Reader bar-quoted `|...|`), narrow
  passes with `--opt-notes-pass <pass[,pass...]>`, or mark hot functions directly in source with
  `;; @opt-hot` immediately above `def`/`def-`/`defun`/`defun-local`.
- **`--fail-on-opt-fallback`:** Fail closed with exit code `2` (publishing zero staged build outputs while atomically writing `--opt-notes-out` if set) whenever any targeted hot function hits a witnessed `"fallback"` bailout under effective `-O2`. An `info` note such as `closure_escapes` passes the gate: it says that when the closure pass ran, another function received the closure, whether that function stores it or only calls it in a loop. A later pass may still remove the allocation, so check the emitted code or `--gc-stats` for the final result. See [Structured Optimization-Bailout Diagnostics Design](designs/compiler/alien-opt-notes-design.md) (design inspiration credit: `anthropics/rattle`, Anthropic PBC, Apache-2.0; 100% clean-room pure Alien implementation).
  ```bash
  # Human-readable text triage for one hot function
  build/alien --lib-dir lib --file app.aln -O2 --check-only --opt-notes --opt-notes-fn hot-loop
  # Machine-readable JSON (schema_version: 1) and fail-closed CI gate on ;; @opt-hot functions
  build/alien --lib-dir lib --file app.aln -O2 --check-only --opt-notes --json --fail-on-opt-fallback
  ```
- **`--opt-bin <path>`:** Override path to `alien-opt`.
- **`--out`, `--lean-out`, `--render-out <path>`:** Output path for `--lean`, `--render`, `--expand-macros`, `--emit-air`, or `--emit-air-l` (default: stdout).
- **`--module`, `--lean-module <Name>`:** Lean 4 namespace name for `--lean` (default: `AlienExtracted`).
- **`--stats`:** Print summary statistics in `--lean` or `--render` mode.
- **`--lean-bin <path>` / `--verify-bin <path>`:** Override paths to `alien-lean` / `alien-verify`.
- **`--annotate`:** Include original Alien signature comments above top-level defs in `--render` output.
- **`--render-bin <path>` / `--fmt-bin <path>`:** Override paths to `alien-render` / `alien-fmt`.
- **`--no-letstar`, `--no-thread`, `--no-cond`, `--no-and`:** Disable individual flattening passes in `--fmt` mode.
- **`--fast`:** Route compile through the warm `AF_UNIX` daemon when eligible (falls back to a cold compile).
- **`--json`:** Emit machine-readable single-line JSON output and diagnostics.
- **`--dry-run`:** Preview `--setup-git-diff` changes without writing Git config or `.gitattributes`.
- **`--profile` / `--profile-json`:** Compile an instrumented ELF64 binary and pass `--profile` / `--profile-json` on run.
- **`--pgo-profile <path>` (`--pgo-profile=<path>`):** Load a canonical `ALNPGO1` text profile or live
  `--profile-json` output (up to 4 MiB, fail closed on malformed, symlink, FIFO, or non-regular files and on
  non-PGO compilers) into an immutable out-of-band sidecar for `-O2` builds across x86-64, AArch64, and
  Wasm32 (`--bin`/`--out-elf`, `--run`, `--out-obj`, `--lib`, `--link-*`, `--emit-air-l`, `--acr`,
  `--verify-ir`). Drives AIR-H/M4b inlining priority, register-allocator spill weights, pre-Stage-3
  Pettis-Hansen function ordering (before native codegen, plus Wasm32 user-only 3-tier shake ordering), and
  separate structural block-layout heuristics (native disjoint loop-triple ordering and Wasm32 SCFG Kahn
  tie-breaking) while guaranteeing `0 B` delta when unused or inactive; rejected without `-O2` and with
  `--profile*`, `--trace`, `--freestanding`, `--xao-cache`/`--auto-xao`, `--fast`/daemon, `--check-only`,
  `--sandbox`/`--safe-jit`, `--acr-coop`, `--acr --out-obj`, `--emit-air`, and `--emit-lib-rt` (see
  [`alien-pgo-design.md`](designs/compiler/alien-pgo-design.md)).
- **`--pgo-emit-marks <out>`:** Dedicated non-compile mode that captures structural FNV-1a-32 block marks
  (`b` records with unmeasured `-` weight slots, optionally preserving flat `f`/`c` records from
  `--pgo-profile`) and publishes atomically to `<out>` (mode `0600`, refusing symlinks, devices, and aliases
  to entry, imported, or profile inputs). Requires `--pgo-anchor <x64-m4b|a64|wasm32>` and
  `--file <src.aln>`; accepts optional (repeatable) `--lib-dir`, `--pgo-profile`, `--compiler`,
  `--no-macro-cache`, and `--json`.
- **`--pgo-anchor <x64-m4b|a64|wasm32>`:** Select the production route anchor for `--pgo-emit-marks` (valid only with `--pgo-emit-marks`).
- **`--trace <fn>`:** Trace calls to function `<fn>` (or `"*"` for all functions) during compiled execution.
- **`--max-bytes <N>`:** Sandbox heap limit in bytes (defaults: `--eval-fast` `1048576`, `--sandbox`/`--safe-jit` `4194304`).
- **`--max-steps <N>`:** Sandbox fuel/step limit (default: `1000000`).
- **`--timeout-ms <N>`:** Wall-clock timeout in milliseconds for `--safe-jit` (default: `5000`).
- **`--lib-dir <dir>` or `--lib-dir=<dir>`:** Additional trusted search root for `(import ...)` modules. Repeatable; both spellings can be mixed.
  - **`--verify-compile`:** accepts only the space-separated `--lib-dir <dir>` spelling; `--lib-dir=<dir>` is rejected.
  - **Search order:** the entry file's directory first, then each `--lib-dir` root from left to right. The first match wins.
  - **Topic folders:** a root with the marker file `TOPIC-FOLDERS` (first line `alien-topic-folders 1`) may group a
    package's files. Module `a.b_c` is then found at `a/b_c.aln` or `a/b_c.als` (or, when absent there, at
    `a/<topic>_mods/b_c.aln` or `a/<topic>_mods/b_c.als`) for hosted compilation and `alien-lsp` (native `--alien-s` and
    freestanding `*-none` leaf builds remain standalone and reject `--lib-dir`).
    The folder is not part of the name. The entry directory and roots without the marker have no topic folders.
    If both `m.aln` and `m.als` exist for the same module in a directory, between an exact path and a topic folder, in
    topic folders, or across library roots, lookup fails closed and names both files. The entry directory is checked
    first by exact path before any library root (so an unambiguous entry-local file wins without checking library
    roots), while `library-files` still rejects any exact-vs-topic collision inside a library root. On case-sensitive
    filesystems (Linux), lookup matches exact lowercase `.aln`/`.als` names, while `library-files` rejects uppercase
    `.ALN`/`.ALS` and mixed-case module names to stay collision-free on macOS and Windows.
  - **Repeated roots:** the same root (ignoring trailing slashes) counts once, at its first position. Roots are compared as written, so `a` and `./a` count as two.
  - **Missing module:** the error names the entry directory and every searched root in order.
  - **Fail closed:** every root must be an existing directory with no control characters or symlinked path
    components. When a module is not in the entry directory, every root is checked, and a symlinked or
    non-regular module path under any of them is a `Security error:`, even if an earlier root also provides
    the module. With two or more distinct roots, a file or other non-directory where a package directory
    belongs under any of them is a `Security error:` too. With one root, and in the entry directory, it
    counts as not found. An unreadable path, two topic folders that hold the same module file, a linked topic folder and
    an unknown marker version stop the search under any root as well. Every tool that follows imports uses this lookup.
  - **Caches and reports:** caches key on the resolved module sources, so changing the order cannot reuse a stale artifact. With more than one distinct root, `--stdlib-cache` takes its typed raw-compile bypass. `--opt-notes` treats imports under any root as library code.
- **`--xao-cache <dir>`:** Incremental `.xao` object cache via `alien-link`.
- **`--auto-xao`:** Auto incremental `.xao` cache in `<entry_dir>/.alien_xao_cache`. Cannot be combined with `--aln-manifest`.
- **`--mod-cache [dir]`:** Opt-in all-target content-addressed module frontend and single-output artifact
  cache (auto-defaults to a private mode-`0700` directory under `$ALIEN_MOD_CACHE`,
  `$ALIEN_DERIVED_CACHE/modcache`, `$XDG_CACHE_HOME/alien-modcache`, `$HOME/.cache/alien-modcache`,
  `$HOME/.alien-modcache`, or `$XDG_RUNTIME_DIR/alien-modcache`; never falls back to shared `/tmp`, refuses
  unsafe/non-`0700`/symlinked explicit directories, and honors `NO_CACHE=1`, `ALIEN_NO_DERIVED_CACHE=1`, and
  `ALIEN_SCRIPT_NO_CACHE=1`). Caches per-module import metadata, parsed compiler input forms on `--out-obj`
  builds, and eligible single-output builds (verified on Linux ELF, Apple Silicon Mach-O `.o`, and Wasm32)
  using verified CLI/compiler fingerprints (canonical path with the full kernel stamp by default, SHA-256 digests only under `ALIEN_CACHE_PORTABLE=1`), a deny-by-default flag allowlist, key-bound SHA-256
  checksums, atomic staged output writes, and bounded pruning.
- **`--cache-dir <dir>`:** Keep the [run cache](#run-cache) of `--run` in this private directory.
- **`--no-cache`:** Bypass the run cache and the macro, module and stdlib caches. `--xao-cache` still works when you ask for it.
- **`--xao-linker <path>` / `--workers <N>`:** Override `alien-link` binary path / parallel compile workers for `--xao-cache`.
- **`--compiler`, `--native-compiler <path>`:** Native Stage-2 compiler binary (auto-probes `alien-compiler`, `xa_stage2`).
- **`--`:** End of options; arguments after `--` are rejected by `alien` (use `--args` for function arguments).

### Freestanding Typed Alien-S & `--lean --alien-s` Flags

Freestanding compilation (`--target x86-64-none`, `--target aarch64-none`, `--target aarch64-apple-none`,
`--target wasm32-none`), native hosted Typed Alien-S object compilation
(`--alien-s --target aarch64-apple-{darwin,ios,ios-sim} --out-obj`,
`--alien-s --target aarch64-linux-android --out-obj`,
`--alien-s --target {aarch64,x86-64}-linux --out-obj`), and direct Typed Alien-S Lean 4 extraction
(`--lean --alien-s`) validate against strict positive option allowlists (see [`alien-s.md`](alien-s.md) and
[`alien-s-freestanding-lean-design.md`](designs/compiler/alien-s-freestanding-lean-design.md)):

- **Freestanding / native Typed Alien-S compile flags (`--target *-none` or `--alien-s --out-obj`):**
  - **`--alien-s`:** Explicit Typed Alien-S mode (implied on freestanding `*-none` targets, and when `--file` ends in
    `.als` and `--out-obj`, `--out-bin` or `--lean` is given; enables
    zero-GC/zero-UND native `.o` emission on Apple Mach-O64 targets `aarch64-apple-{darwin,ios,ios-sim}`
    with `--minos`/`--sdk-version`, ELF64 targets `aarch64-linux-android` with `--android-api` /
    `aarch64-linux` / `x86-64-linux`, and LLVM Wasm32 relocatable `.o` on `wasm32-none`, where `--lib` and
    `--freestanding` are also accepted; rejects hosted `wasm32-unknown-unknown` and `wasm32-wasi`;
    selects the Typed Alien-S extractor under `--lean`).
  - **`--quoted-def <d1,d2,...>`:** Repeatable or comma-separated list of 0-arg quoted-def functions in `--file` providing Typed Alien-S module forms via the canonical Lisp reader (zero evaluation).
  - **`--out-bin <path>`:** Emit flat position-independent machine code bytes on `*-none` freestanding targets (combinable with `--out-obj` and, on ELF64 `*-none` targets, `--out-elf`; at least one primary output is required). Mach-O targets (`aarch64-apple-none` and hosted `--alien-s --target aarch64-apple-{darwin,ios,ios-sim}`) emit Mach-O64 `.o` via `--out-obj` and reject `--out-elf`; hosted `--alien-s` targets emit `.o` via `--out-obj` only and reject both `--out-bin` and `--out-elf`.
  - **`--emit-symmap <path>`:** Emit a deterministic manifest of leaf offsets, non-padded sizes, trap mapping, 4-tuple relocations, and per-leaf SHA-256 digests (S-expression by default; JSON when `<path>` ends in `.json`).
  - **`--emit-mir <path>`:** Emit the canonical post-RA x86-64 or AArch64 MIR dump.
  - **`--base-addr <addr>`:** Page-aligned virtual load address (`p_vaddr`, decimal or `0x`-hex) for `--out-elf`, validated across the full mapped 48-bit canonical VA span (default `0x02000000` on `x86-64-none`, `0x42000000` on `aarch64-none`).
  - **`--phys-addr <addr>`:** Page-aligned physical load address (`p_paddr`) for `--out-elf` (defaults to `--base-addr` in the low VA half; required when `--base-addr` is in the high VA half).
  - **`--rodata-addr <addr>`:** Optional page-aligned virtual load address for the read-only `.rodata` / `--embed-blob` `PT_LOAD` segment under multi-segment strict-W^X `--out-elf` (requires non-empty `.rodata` or `--embed-blob`; validated for canonical 48-bit VA half, pairwise VA/PA page disjointness, and per-site +/-2 GiB x86-64 PC32 or +/-4 GiB AArch64 ADRP displacement bounds).
  - **`--rodata-phys-addr <addr>`:** Optional page-aligned physical load address (`p_paddr`) for the `.rodata` / `--embed-blob` `PT_LOAD` segment under multi-segment `--out-elf` (defaults to `--phys-addr + (rodata_va - text_va)` when in the low canonical physical range; requires non-empty `.rodata` or `--embed-blob`).
  - **`--embed-blob <sym>=<path>`:** Repeatable flag binding `(extern-blob sym)` inside a Typed Alien-S module to a read-only `(slice u8)` backed by `.rodata` (validates non-empty regular file `<= 64 MiB`, non-reserved identifier, zero symbol collisions, and path-alias rejection against output files).
  - **`--entry <leaf>`:** Exported leaf name for `ET_EXEC` `e_entry` under `--out-elf` (default: first leaf in module order).
  - **`--section <name>`:** Executable section name for ELF64 `--out-obj` (default `.text`; rejected on Apple Mach-O64 targets, which emit `__TEXT,__text`).
  - **`--sym-prefix <pfx>`:** Optional ASCII symbol prefix prepended to emitted ELF/Mach-O, C header, and symmap leaf names (Apple Mach-O64 automatically prepends `_`). The prefixed name may not fall into a [reserved namespace](alien-s.md#multi-leaf-modules-struct-layout-and-call-leaf), such as `rt_`.
  - **`--leaf-align <1|4|16|32|64>`:** Per-leaf code alignment in bytes (default `32`, or under `-Os`: `1` on x86-64 and `4` on AArch64; `1` is rejected on AArch64 targets).
  - **`-Os`:** Optimize freestanding Typed Alien-S codegen for size (attaches `opt-size`, runs cost-gated small `def-` inlining with post-inline verification, RA spill-increase and byte-size abort guards, and dead-callee pruning, elides unnecessary frames on call-free zero-alloca zero-spill true leaves, range-gates AArch64 ELF inline OOB stub folding, elides internal 16-byte loop alignment padding on x86-64, and compacts default `--leaf-align` to `1` on x86-64 / `4` on AArch64; a subsequent `-O1` or `-O2` clears `-Os`).
  - **`--allow-bounded-recursion` / `--max-stack-bytes <B>`:** Opt-in Typed Alien-S permission for closed bounded-recursion SCCs (`def-` members with uniform `(attrs (max-depth N))`, `1 <= N <= 64`, immutable unshadowed trailing `i64`/`u64` depth parameter, exact `(+ depth 1)` intra-SCC edges, single entry initialized with `0`, and `(N + 2)` worst-case whole-entry stack budget `<= <B>` bytes, `16 <= B <= 16777216`, default `65536`; forwarded to `alien-ir-verify` under `--verify-ir`).
  - **`--a64-lse` / `--no-a64-lse`:** Force ARMv8.1-A LSE atomics (`casal`/`ldaddal`/`ldsetal`/`mvn w` + `ldclral`) vs baseline ARMv8.0 LL/SC (`ldaxr`/`stlxr`) on AArch64 Typed Alien-S targets (rejected on x86-64 targets).
  - **`--minos <ver>` / `--sdk-version <ver>`:** Apple `LC_BUILD_VERSION` minimum OS / SDK version (`<major>[.<minor>[.<patch>]]`) for `aarch64-apple-none` and `--alien-s --target aarch64-apple-{darwin,ios,ios-sim}`.
  - **`--android-api <N>`:** Android API level (`21..99`) accepted with `--alien-s --target aarch64-linux-android` / `x86-64-linux-android`.
  - **`--trap-mode <inline|extern|sym:NAME>`:** Bounds-trap (`rt_prim_oob`) lowering: `inline` appends a local `ud2`/`brk #1` stub (default); `extern` and `sym:NAME` emit direct external calls to a `noreturn` assembly panic stub (`--out-obj` only).
  - **`--allow-priv-isa`:** Opt-in permission for target-matching privileged `l.isa` intrinsics (`x64-*` on `x86-64-none`, `a64-*` on `aarch64-none`; off by default).
  - **`--allow-fp-simd`:** Opt-in permission for unboxed `f32`/`f64` scalars (up to 8 FP parameters uniformly across x86-64, AArch64, and `wasm32-none`), float literals, typed `(ptr|slice f32|f64 [mut])`, portable 128-bit x86-64 (SSE2 baseline, plus SSSE3 CPU requirement for `v128-swizzle-u8` `pshufb`), ARMv8 NEON, and Wasm32 SIMD128 `v128` SIMD locals (`f32x4`, `f64x2`, `u8x16`, `i16x8`, `i32x4`, `i64x2`; locals and computations only, not ABI parameters or returns), guarded AVX2 + FMA3 + F16C `v256` and AVX-512 `v512` locals on x86-64 ELF, scalar `f16`/`bf16` conversions, and hardware `(popcnt x)` in non-ISR leaves (off by default; `(attrs isr)` leaves always forbid FP/SIMD and require `(popcnt-swar x)`).
  - **`--allow-syscall`:** Off by default. Requires an explicit `--target` and enables the matching [Typed Alien-S syscall form](alien-s.md): `linux-syscall` on Linux and Linux Android x86-64/AArch64, `x64-syscall0` on `x86-64-none`, or `a64-svc0` on `aarch64-none`. ISR leaves and Lean extraction cannot use these forms. The result is a raw kernel return value without libc or TLS `errno`.
  - **`--allow-static-mut`:** Opt-in permission for module state: every `static-buf` (zero-fill `.bss`), `static-data` (`.data`), and `static-i64` / `static-u32` word is mutable and requires it (off by default, so stateless leaves stay fail-closed; immutable tables use `const-table` / `const-bytes`). Static storage requires `--out-obj` (see [Typed Alien-S static storage](alien-s.md#module-level-static-storage-tls-and-wasm32-linear-memory)).
  - **`--allow-tls`:** With `--allow-static-mut`, permit `:tls` static words as ELF64 Local-Exec TLS (`.tbss`/`.tdata`, `R_X86_64_TPOFF32` via a flag-preserving `lea` / `R_AARCH64_TLSLE_ADD_TPREL_HI12`+`LO12_NC`) on hosted `--alien-s --target x86_64-linux|aarch64-linux|aarch64-linux-android` only (Android requires `--android-api 29` or newer); rejected on `*-none`, Apple Mach-O64, `wasm32-none`, `(attrs isr)` leaves, and `--out-elf`/`--out-bin`. Link the object into an executable (static, non-PIE, or PIE); `-shared` links fail by design.
  - **`--tls-model <local-exec>`:** With `--allow-tls`, select the TLS access model; `local-exec` is the only accepted value and is forwarded to `alien-ir-verify`.
  - **`--allow-wasm-grow`:** On `--target wasm32-none`, permit `(wasm-memory-grow pages)` (`memory.grow 0`, `0..65535` page trap, `-1` on failure); without it `wasm32-none` keeps its zero-`memory.grow` invariant.
  - **`--allow-wasm-atomics`:** On `--target wasm32-none`, emit native WebAssembly Threads `0xFE` linear-memory atomic opcodes (`i32.atomic.load{8,16}_u`, `store{8,16}`, `rmw{8,16}.{add,xchg,cmpxchg}_u`, 32/64-bit forms, `atomic.fence`) plus `+bulk-memory` and `+atomics` target features (linking cleanly with `wasm-ld --shared-memory` without `--no-check-features`) and enable `:atomic` statics on Wasm32 (forwarded to `alien-ir-verify --verify-wasm-fs --allow-wasm-atomics`, which also permits shared linear memory with a declared maximum size). Without it, `wasm32-none` lowers slice/ptr atomics through a non-shared single-threaded fallback with zero `0xFE` opcodes.
  - **`--tsan-atomics`:** On native ELF64 and Mach-O64 `--out-obj` builds (forbidden in `(attrs isr)` leaves, `--out-elf`/`--out-bin`, `wasm32-none`, and on non-escaping stack `(local-buf ...)` slices or subslices; pass a caller-owned slice/ptr or `static-buf` instead), instrument Typed Alien-S atomics and `atomic-fence` with standard C11 ThreadSanitizer ABI hooks (`__tsan_atomic{8,16,32,64}_*` and `__tsan_atomic_thread_fence`, forwarded to `alien-ir-verify --tsan-atomics`). Verification fails closed inside bounded recursion: the external hooks have no certified stack bound. Produces bit-identical output with zero overhead when omitted.
  - **`--allow-wasm-import <MODULE.NAME:params->results,...>`:** On `--target wasm32-none` with `--verify-ir`, list the host
    functions that `(extern-leaf ... :module "MODULE")` declarations may import, with their exact Wasm types, as in
    `touch.now:i32->f64,touch.host.log:i32,i32->`. The name starts after the last dot, and the verifier compares module and
    name separately. Repeat the flag to add to the list. `alien-ir-verify --verify-wasm-fs` takes the same flag.
  - **`--allow-weak <s,...>`:** On `--target wasm32-none` with `--verify-ir`, name exactly the defined
    `(attrs weak)` leaves of the object, repeatable. Nothing in the object may call one or take its address
    through a table, element segment, constant expression or relocation, and the flag can't be combined with
    `--max-stack-bytes` or `--allow-bounded-recursion`, because another object may replace the body and its
    frame isn't known. Weak imports and reserved binding or visibility values never pass.
    `alien-ir-verify --verify-wasm-fs` takes the same flag.
  - **`--allow-extern-leaf <sym[:ngpr[:gpr|void|fp[:nfp]]][:bM],...>`:** Repeatable opt-in integrator allowlist
    authorizing cross-module `(extern-leaf ...)` symbols under `--verify-ir` (every allowlisted symbol is part
    of the TCB; rejected on hosted non-`--alien-s` targets and `wasm32-none`). `build/alien` snapshots `--file`
    once in memory (zero TOCTOU re-read), cross-checks every source `(extern-leaf ...)` declaration against
    this allowlist (failing closed on any unauthorized symbol, GPR/FP count mismatch, return-class mismatch, or
    cyclic/empty/over-budget `--quoted-def`), and forwards exact `sym:ngpr:gpr|void|fp:nfp[:bM[:pN]]` specs to
    `alien-ir-verify --strict-unpriv`. `ngpr` counts integer ABI words: a slice is two, and on Apple arm64 two `i32` or `u32`
    arguments that share a stack word are one. Bit `i` of `:bM` lets GPR argument `i` be `:borrowed`. `:pN` names those of them that are a
    `(ptr S)`. `build/alien` adds it, so only a direct `alien-ir-verify` run needs it, and only when another argument follows the
    pointer. Windows targets take `sym:win64:slots:ret:digest` instead, without a mask.
  - **`--emit-leaf-sigs`:** Opt-in flag (`--out-obj` only, rejected on `wasm32-none`) emitting zero-size hidden
    `xa_leafsig_<emit_sym>_<sha256_16>` link-time ABI companion symbols (`.bss` offset 0 size 0 `STT_NOTYPE`
    `STV_HIDDEN` on ELF64; `N_PEXT` `N_ALT_ENTRY` on Mach-O64) on public `def` leaves for cross-module
    `extern-leaf` callers in the same static link unit or DSO (automatically enabled when `--allow-extern-leaf`
    or `extern-leaf` is active; regular freestanding objects without it pay +0 bytes and +0 companion symbols;
    definers built without it produce an undefined `xa_leafsig_*` error; pass `-Wl,-z,defs` when linking ELF
    `-shared` DSOs).
  - **`--ir-verify-bin <path>`:** Override path to `alien-ir-verify` invoked by `--verify-ir` (`--target <target> --strict-unpriv [--allow-priv-isa] [--allow-fp-simd] [--allow-crc32] [--allow-syscall] [--allow-static-mut] [--allow-tls] [--tls-model local-exec] [--android-api N] [--tsan-atomics] [--obj-file <staged.o>] [--allow-extern-leaf <sym:ngpr:gpr|fp:nfp,...>] [--allow-extern-c [--extern-c-scalar <c_sym>]... [--extern-c-fp <sym>]... [--extern-c-fp-args <sym[@k]=mask[:nstack[:nreg]][:i|:n][:v]|@fn=m:r:nstack>]...]` over the staged MIR dump on native targets (`--extern-c-scalar` for `void`/`i64`/`u64`/`i32`/`u32` `extern-c` returns, `--extern-c-fp` for `f32`/`f64` `extern-c`/`extern-leaf` returns, and `--extern-c-fp-args` for order-independent 8-bit FP arg register masks, `:i`/`:n` return-kind tags, FP return bits, and exact outgoing stack-argument word counts derived from the source snapshot); on `wasm32-none`, `--target wasm32-none --strict-unpriv --verify-wasm-fs <staged.o> --wasm-kind obj [--allow-fp-simd] [--allow-static-mut] [--allow-wasm-grow] [--allow-wasm-atomics] [--allow-const-ptr-table] [--wasm-trap-import <sym>]` over the staged object, see [Freestanding Wasm32 verification](#freestanding-wasm32-verification)) prior to atomic output publication; with `--out-obj` on native targets the staged object is checked against the verified MIR before it is published.
- **Direct Lean 4 extraction passthrough (`build/alien --lean --alien-s`):**
  - Accepts `--out <path>` only (rejecting `--lean-out`, `--render-out`, `--opt`, `--no-typecheck`, `--strict-types`, and hosted `--target` triples). Passing `--target x86-64-none` or `--target aarch64-none` automatically forwards `--isa-oracle x86-64` or `--isa-oracle aarch64` (rejecting conflicting pairs).
  - **`--source <file[:d1,d2,...]>`:** Repeatable multi-source input (mutually exclusive with `--file` and `--quoted-def`).
  - **`--standalone-leaves`:** Enable standalone runtime-leaf extraction (`xa-air-rt-s-expand` quoted-def shape, relaxing the 16-word module ABI cap and `rt_*` name reservation while disallowing `struct-layout` and `call-leaf`).
  - **`--roots <a,b,...>`:** Extract only the listed root leaves, their transitive `call-leaf` callees, and referenced `struct-layout` definitions.
  - **`--slice-roots`:** With `--roots`, prune to that closure before validating, so raw pointers, constant tables and statics outside it can't block proofs about their neighbours. Declaration shapes and names are still checked in full first, the default still validates every module leaf, and unsupported code inside the closure still fails.
    - **Dropped bodies are not checked:** a leaf outside the closure gets its whole header checked (name, parameters, return type, attributes), and its body needs at least one statement, each a list that starts with a symbol. Nothing inside those statements is looked at: unknown operations, names and callees, bad field names, and array indexes that are out of range or malformed all pass.
    - A sliced extraction that succeeds therefore says nothing about whether the compiler accepts the file. Compile the file as well, or leave out `--slice-roots` to validate every leaf. The extracted leaves aren't affected.
  - **`--emit-prelude`:** Emit the complete versioned Init-only `AlienSModel.lean` prelude (`SRes`, `Flow`, `IoEnv`, checked RAM/MMIO/atomic/ISA operations, and proved `sPopcntSwar_eq_sPopcnt`).
  - **`--import-prelude` / `--prelude-module <Mod>`:** Import the shared prelude module (default `AlienSModel`; `--prelude-module` overrides the imported module name and requires `--import-prelude`).
  - **`--mmio-model <trace|ram>`:** Select MMIO semantics (`trace` default via unified stepped `IoEnv`; `ram` opt-in for RAM-backed device fixtures).
  - **`--isa-oracle <x86-64|aarch64>`:** Opt-in target-gated privileged ISA modeling via unified stepped `IoEnv` (off by default; wrong-ISA ops fail closed).
  - **`--model-unchecked-as-checked`:** Opt-in modeling of `at-unchecked` as checked byte loads with explicit provenance comments (rejected by default).
  - **`--check`:** Re-extract in memory and compare byte-for-byte against existing `--out` (exits non-zero on 1-byte drift).
  - **`--verify-lean` / `--lean-exe <path>`:** Elaborate the emitted Lean 4 file with `lean -DwarningAsError=true` in an isolated private temporary directory (`--lean-exe` forwards as `alien-lean --lean <path>`).

### Execution Flags (`--run` / `--call` / `--jit-aln`)

- **`--run`, `--call <fn>`:** Exported function to invoke on the compiled binary or JIT (entry-unit public
  `def`s, reachable imported `mod/fn` exports, or any export of a standalone `(module ...)` unit;
  pass `--no-shake` if a binary needs to `--call` an otherwise-unreachable imported `mod/fn`).
  A compiled program that exports `(def xa-cli-main () ...)` owns its argv and ignores `--call`, so
  `--run <fn>` naming another top-level function of such a `--file` is rejected instead of silently running
  `xa-cli-main` (use `--run xa-cli-main`, or `--jit-aln` to call `fn`).
- **`--args <sexp>`:** S-expression argument list for `--run`/`--call` (e.g. `'("hello" 42)'`).
- **`--file-arg <path>`:** Pass raw file contents as a string argument to `--run`/`--call`.
- **`--aln-file-arg <path>`:** Pass parsed Alien forms from file as an argument to `--run`/`--call`.
- **`--raw`:** Print raw string return value (no S-expression quoting).
- **`--format-program`:** Format returned Lisp forms as a readable program.
- **`--bench <N>`:** Run benchmark loop `N` iterations.
- **`--gc-stats`:** Print GC statistics.
- **`--gc-size <bytes>`:** Override semispace GC nursery size in bytes (`1..4294967296`, clamped to 64 KiB..1 GiB, rounded up to 4 KiB on x86-64 / 64 KiB on AArch64). Also propagates at compile time into staged `--out-elf` executables (both direct and XAO builds) and scales the old-gen VA ring reservation (`clamp(semi * 16, 4 MiB, 1 GiB)`, disabled for new rings under finite `RLIMIT_AS`/`RLIMIT_DATA`, override with `ALIEN_OLD_VA_CAP=<bytes|0>`).
- **`--gc-max-heap <bytes>`:** Bake a hard old-gen heap cap (`1..4294967296` bytes) into standalone native Linux ELF64 executables (`x86-64-linux`, `aarch64-linux`; not `--lib` libraries); override at runtime with `ALIEN_MAX_HEAP=<bytes>` (`ALIEN_MAX_HEAP=0` explicitly unlocks uncapped mode). Exceeding the cap raises a recoverable `Out of memory` error. On Wasm32 use `--wasm-max-pages`.
- **`--help`, `-h`:** Show help message.

### `--no-typecheck` Reference & Compatibility

`--no-typecheck` skips offline static typechecking and type-inference rounds to minimize compile/JIT latency during interactive development while keeping all runtime and isolation guarantees intact.

- **Supported modes**:
  - AOT `--file` and `--aln-manifest` (`-O1` and `-O2`)
  - Both targets: `x86-64-linux` and `aarch64-linux`
  - Direct and sandboxed JIT: `--jit-aln`, `--jit-aln --sandbox`, and Tier 2 `--jit-aln --safe-jit` (propagated to the isolated worker without weakening `fork`/`RLIMIT_*`/`seccomp-bpf` boundaries)
  - Warm daemon: `--fast` (per-request flag in the `compile-v2` RPC) and `--eval-fast` (per-request flag in the `eval` RPC)
  - Executable scripts: `alien-run --no-typecheck` (separates SHA-256 cache keys between typechecked and `--no-typecheck` builds, and works with `--no-cache` and `--build-only`)
  - Standalone incremental linker & CLI cache: `alien-link --no-typecheck` and `alien --xao-cache` / `--auto-xao --no-typecheck` (isolates cache keys per typecheck mode)
- **Rejected modes (fail closed)**:
  - Verification & extraction: `--verify`, `--verify-native`, `--lean`
  - Source/IR/tooling utilities: `--fmt` (`--fmt-in-place`/`--fmt-check`), `--emit-air` / `--emit-air-l`, `--expand-macros` (`--macroexpand`), `--render`, `--setup-git-diff`, `--reader-self-test`, standalone `--assemble`
  - Daemon lifecycle commands: `--daemon-start`, `--daemon-stop`, `--daemon-status` *(pass `--no-typecheck` per request on `--fast` or `--eval-fast` instead)*
- **`-O2 --no-typecheck` parity**: Conservatively disables type-assumed guard elision so runtime safety and `-O1 == -O2` guard parity remain preserved. At every tier, `--no-typecheck` also turns off closed-world `def-` guard elision and the unboxed `f64` internal calling convention, including the dual entries of exported `f64` functions.
- **Runtime safety invariant**: `--no-typecheck` **never** disables memory safety, runtime parameter/return/struct/`pvec`/`opt:*`/`tup:N`/`future` guards, `!T` uniqueness checks, `--caps` capability isolation, or W^X / `seccomp-bpf` sandbox limits.

### `--strict-types` Reference & Compatibility

`--strict-types` is the strict counterpart to `--no-typecheck` on Alien's checking continuum, turning gradual defaults into hard compile errors for user code:

- **What `--strict-types` rejects**:
  - Any unannotated parameter or missing `-> RetType` on user `def`, `def-`, `defun`, or `defun-local` definitions.
  - Explicit `any` or `t` in user signatures, `struct`/`data` fields, `(type ...)` targets, and inline `let`/`bind`/`lambda` annotations.
  - Bare unparameterized containers, function/future/actor-handle types, or generic user types (`vec`, `vector`, `list`, `map`, `pair`, `pvec`, `fn`, `function`, `future`, `tuple`, `pid`, or bare generic `struct`/`data` names like `Option`).
  - Unconstrained untyped `lambda` parameters (an untyped parameter on `lambda` is allowed only when constrained by a concrete expected `(fn (E ...) R)` context).
  - Branch joins of functions whose parameter types admit no common argument (`Strict type error: branches join function types ...`), whose gradual result would be a bare `fn`.
- **Import scope and macros**: The check covers imported runtime definitions, not just the entry point, so gradual modules (such as most `lib/*` modules) cannot be imported unchanged. User `defmacro` expansion helpers run in a scratch sandbox without `--strict-types`, and the expanded user code is then checked under `--strict-types`.
- **Conflict with `--no-typecheck`**: Combining `--strict-types` and `--no-typecheck` is always an error (`--strict-types cannot be combined with --no-typecheck`) across `alien`, `alien-run`, `alien-link`, and `alien-compiler`.
- **Supported modes**:
  - AOT `--file` and `--aln-manifest` (`-O1` and `-O2`) on Linux (`x86-64-linux` and `aarch64-linux`), and ACR `--out-obj` builds, including Apple Mach-O (`--target arm64-macos` or `--target arm64-apple-macos`)
  - Direct and sandboxed JIT: `--jit-aln`, `--jit-aln --sandbox`, and Tier 2 `--jit-aln --safe-jit`
  - Warm daemon: `--fast` (`compile-v2` RPC passing `strict` in the typecheck slot) and `--eval-fast` (`eval` RPC passing `strict` in the typecheck slot)
  - Verification & AIR emission: `--verify`, `--verify-native`, `--emit-air`, and `--emit-air-l`
  - Executable scripts: `alien-run --strict-types` (uses a distinct `strict` SHA-256 cache key separate from default `tc` and `--no-typecheck` `no-tc` builds, and works with `--no-cache` and `--build-only`)
  - Standalone incremental linker & CLI cache: `alien-link --strict-types` and `alien --xao-cache` / `--auto-xao --strict-types` (isolates cache keys per typecheck mode)
- **Rejected modes (fail closed)**:
  - `--no-typecheck` (mutually exclusive)
  - Source/tooling utilities: `--lean`, `--render`, `--fmt` (`--fmt-in-place`/`--fmt-check`), `--expand-macros` (`--macroexpand`), `--setup-git-diff`, `--reader-self-test`, standalone `--assemble`
  - Daemon lifecycle commands: `--daemon-start`, `--daemon-stop`, `--daemon-status` *(pass `--strict-types` per request on `--fast` or `--eval-fast` instead)*

### Compiler Environment Variables

- **`ALIEN_PAR_WORKERS=<N>`:** Controls parallel Wasm32 lowering/finishing worker count. `1` forces
  deterministic sequential lowering, `2..64` sets an explicit worker count with overflow-safe decimal
  parsing that clamps values above `64` to `64`, and `0`, empty, or non-digit values select automatic
  chunking. Read from `/proc/self/environ` without forking on Linux, with `/bin/sh` fallback when procfs is
  absent; on macOS/Darwin where `/proc/cpuinfo` is absent, automatic mode probes
  `/usr/sbin/sysctl -n hw.ncpu` (capped to `1..16`). Output is bit-identical across all worker counts.

### Common Recipes

```bash
# Fast scripting / JIT iteration with --no-typecheck
build/alien-run --no-typecheck my_script.aln
build/alien --jit-aln app.aln --no-typecheck --run demo
build/alien --fast --file app.aln --no-typecheck --bin build/app
build/alien --eval-fast '(def sq ((x i64)) -> i64 (* x x))' --no-typecheck --run sq --args '(9)'

# Strict static typing across AOT, script runner, and formal verification
build/alien --file app.aln --strict-types --run demo
build/alien-run --strict-types my_script.aln
build/alien --verify --strict-types --file app.aln --json
build/alien --verify-native --strict-types --file app.aln --json

# Compile, optimize, and run a pure program (-O1 default or -O2 release)
build/alien --file examples/hello_pure.aln --opt --opt-stats --run demo
build/alien --file bench/mini_alien.aln -O2 --out-elf build/mini_alien_o2

# Tree-shaken AOT binary with contract checks, strict caps, and JSON output
build/alien --file app.aln --shake --check-contracts --caps none --json --bin build/app

# Zero-temp-file W^X JIT execution (or Tier 1 / Tier 2 sandboxed JIT)
build/alien --jit-aln examples/multicore_actors.aln --run demo
build/alien --jit-aln untrusted.aln --sandbox --max-steps 500000 --run entry
build/alien --jit-aln untrusted.aln --safe-jit --timeout-ms 2000 --run entry

# One-command formal verification (Lean 4 or zero-dep native verifier)
build/alien --verify --file app.aln --opt --json
build/alien --verify-native --file app.aln --opt --json

# Trace and profile a run
build/alien --file app.aln --trace my-fn --profile-json --run main

# Run the Concurrency Guide's loopback TCP echo example (save as tcp_echo.aln)
build/alien --acr -O2 --lib-dir lib --acr-workers 4 --file tcp_echo.aln --run main
# Cross-compile the same example for Linux AArch64
build/alien --acr --target aarch64-linux -O2 --lib-dir lib --file tcp_echo.aln --out-elf build/tcp_echo_arm64
```

### `--json` Diagnostic Schema

Across all CLI modes, `--json` emits a single-line JSON object containing:

- **`ok`:** Boolean (`true` on success, `false` on error).
- **`stage`:** Pipeline stage where execution completed or failed (e.g. `cli`, `opt`, `compile`, `verify`, `eval-fast`, `fmt`).
- **`kind`:** Error or result classification.
- **`fn`:** Function name associated with a diagnostic (when applicable).
- **`error`:** Human-readable error message on failure.
- **`ms`:** Elapsed wall-clock time in milliseconds.
- **`backend`:** On build results, the path that produced the binary: `x86-64`, `aarch64`, `daemon` (warm-daemon build), or `xao` (incremental `.xao` link).

---

## 4. Runtime Flags & Telemetry of Compiled Binaries

Standalone ELF64 executables produced by Alien (for programs that do not define their own [`xa_cli_main`](../src/xa_comp_mod_mir.aln#L1296)) accept the following runtime flags directly:

- **`--call <fn>`:**
  - **Value / Range:** Exported function name
  - **Description:** Function to invoke as entry point.
- **`--args '(<sexp> ...)'`:**
  - **Value / Range:** S-expression list
  - **Description:** Argument list passed to `<fn>`.
- **`--arg <str>`:**
  - **Value / Range:** String
  - **Description:** Pass a single string argument.
- **`--int-arg <n>`:**
  - **Value / Range:** Integer
  - **Description:** Pass a single integer argument.
- **`--bench <n>`:**
  - **Value / Range:** `0..4294967295`
  - **Description:** Execute the call in a benchmark loop for `n` iterations.
- **`--gc-size <bytes>`, `--gc-thresh <bytes>`:**
  - **Value / Range:** Decimal digits only, `0..4294967296`
  - **Description:** Override semispace GC heap size/threshold in bytes; values below `65536` clamp up to the `65536`-byte minimum.
- **`--gc-stats`:**
  - **Value / Range:** *(flag)*
  - **Description:** Print GC statistics on exit.
- **`--profile`:**
  - **Value / Range:** *(flag)*
  - **Description:** Print profiling summary (requires binary compiled with `--profile`; under `--profile`, [`apply`](api-reference.md#higher-order-call-parsing-formatting-error-trapping--io-15) uses the ordinary call path).
- **`--profile-json`:**
  - **Value / Range:** *(flag)*
  - **Description:** Emit JSON profiling summary (requires binary compiled with `--profile-json`).
- **`--`:**
  - **Value / Range:** *(delimiter)*
  - **Description:** Stop runtime flag parsing; all remaining arguments are forwarded as user arguments ([`sys-argv`](api-reference.md#os-filesystem--process-syscalls)).

**Flag error behavior:** A flag missing its required value, a malformed or out-of-range numeric argument, or an unknown option prints a single-line `error: ...` message to `stderr` and exits with status **`2`**.

**Standalone ELF size budget:**
- The CLI regression suite caps a stock `hello, world` `main` at **200,000 bytes** (`x86-64 -O1`), **208,000 bytes** (`x86-64 -O2`), and **171,000 bytes** (AArch64 `-O1`/`-O2`), including the generic dispatcher, `--call`, and runtime telemetry.
- Exported `xa-cli-main` programs own argv and omit the generic dispatcher; programs referencing `xa-jit-call` without an embedded compiler retain only argument checks and the missing-compiler diagnostic across `x86-64 -O1/-O2` and AArch64 (ACR keeps its dedicated runtime layout).

### `read-file` Input Limits

- [`read-file`](api-reference.md#higher-order-call-parsing-formatting-error-trapping--io-15) supports regular files as well as pipes, devices, and `/proc` files (reading until EOF).
- **Caps:** **64 MiB** for non-regular or unsized files; **256 MiB** for regular files. Exceeding either cap raises a `LispError`.
- For immutable zero-copy-style snapshots of regular files, see [`mmap-file`](api-reference.md#10-zero-libc-linux-syscalls-file-descriptors-io_uring-mmap-file--ipc) in the [API Reference](api-reference.md) (falls back to reading to EOF on empty/`st_size=0` files such as `/proc/...`, and raises `mmap-file: not a regular file` on other non-regular files).

### Telemetry & Tracing

- **`--profile` / `--profile-json`**: Compiles an instrumented ELF64 and outputs text (`PROFILE_TOP:`) or structured JSON timing/call counts on exit (cycle counter: `rdtsc` on x86-64, `CNTVCT_EL0` on AArch64). Supported on both targets (rejected with `--xao-cache`, `--jit-aln`, `--eval-fast`, `--compile-daemon` and the daemon controls).
- **`--trace <fn|*>`**: Emits UTF-8-safe JSON call trace events to `stderr` via raw `write(2)` on both targets. Any invalid UTF-8 bytes in traced values are escaped as `\u00xx`. Rejected with `--xao-cache`, `--jit-aln`, `--eval-fast`, `--compile-daemon` and the daemon controls, which cannot instrument the code they run.
- **Environment variables**:
  - `ALIEN_GC_STATS=1`: Enables GC statistics output without changing CLI arguments.
  - `ALIEN_PROFILE_JSON=1`: Enables JSON profile output on instrumented binaries.
- **Hardware crypto dispatch switches** (read once per process by the lazy capability probes, for A/B parity tests):
  - `ALIEN_NO_HW_AEAD=1`: AES-GCM, AES-ECB and ChaCha20-Poly1305 use the portable runtime code. `ALIEN_NO_HW_AEAD=2` keeps x86-64 hardware but disables the wide leaves: AES-GCM runs the 4-block AES-NI + PCLMULQDQ loop instead of 8-block VAES + VPCLMULQDQ, and ChaCha20-Poly1305 uses AVX2 shift rotates and `mul` instead of AVX-512VL `vprold` and BMI2 `mulx`.
  - `ALIEN_NO_HW_SHA=1`: `bytes-sha512` / `bytes-sha384` use the portable compressor instead of the AArch64 `SHA512H` leaf or the x86-64 BMI2 + AVX leaf.
  - `ALIEN_NO_HW_PQC=1`: the Keccak builtins (`bytes-keccak-*`), `i64-vec-ntt` and `i64-vec-pqmul` use the portable runtime routines instead of the x86-64 scalar or AArch64 SHA3 Keccak leaf, AVX2 4-lane Keccak, and AVX2 or NEON polynomial leaves.

### Profiling Reports & Flamegraphs (`tools/scripts/alien-flamegraph.aln`)

[`tools/scripts/alien-flamegraph.aln`](../tools/scripts/alien-flamegraph.aln) is the zero-dependency front end over the pure [`devtools.prof`](../lib/devtools/prof.aln) core: it reads Alien `--profile-json`, `--profile` and `--trace` output, `--gc-stats` lines, folded stacks (`root;child;leaf 42`) or `perf script` text, prints a hotspot table (or one `--json` object) and writes a self-contained SVG.

```bash
# Build app.aln with --profile-json, run it under ALIEN_PROFILE_JSON=1 ALIEN_GC_STATS=1, write flame.svg
PATH="$PWD/build:$PATH" ./tools/scripts/alien-flamegraph.aln --run -- app.aln arg1 arg2
# Sample with perf record --call-graph fp instead and keep the symbolized folded stacks for a later --diff
PATH="$PWD/build:$PATH" ./tools/scripts/alien-flamegraph.aln --run --perf --save before.folded --out before.svg -- app.aln
# Report an existing capture, or compare two captures (red grew, green shrank)
PATH="$PWD/build:$PATH" ./tools/scripts/alien-flamegraph.aln --in before.folded --out flame.svg --top 20
PATH="$PWD/build:$PATH" ./tools/scripts/alien-flamegraph.aln --diff before.folded after.folded --normalize --out diff.svg
# Check that an SVG is well-formed XML and count its script elements, on* handlers and javascript: URLs (no python3 or xmllint)
PATH="$PWD/build:$PATH" ./tools/scripts/alien-flamegraph.aln --check flame.svg --json
```

- **Profiles**:
  - Folded stacks and `perf script` samples render as interactive flamegraphs (click to zoom, Search to highlight; `--no-js` drops JS and keeps tooltips).
  - `--profile-json`/`--profile` (inclusive cycles for the top 25 functions) and `--trace` (exact call counts) render as flat hotspot charts; `--perf` symbolizes frames via `BTBL` (`[alien-rt]` for runtime) and falls back with `[SKIP]` when `perf` / `$ALIEN_PERF` is absent.
- **Diffs**: `--diff BEFORE AFTER` subtracts self weights of two hierarchical profiles (inclusive weights otherwise) and `--normalize` scales BEFORE to the AFTER total. Two profiles whose weight units differ (`cycles`, `ns` or `samples`, for example a `--profile-json` capture against folded stacks) are refused with exit status `1`.
- **Untrusted names**:
  - Frame names are sanitized once (C0/DEL/C1 -> `?`, invalid UTF-8 -> U+FFFD, truncated at 1,024 bytes, leading BOM stripped) and XML-escaped in SVG.
  - Counters cap at `2^59`, stacks deeper than 256 fold into `[+N frames]`, and ELF symbolization bounds every table walk.
- **I/O and exit codes**:
  - `--in -` reads stdin (pipe into the binary printed by `build/alien-run --build-only tools/scripts/alien-flamegraph.aln`, since `alien-run` gives scripts empty stdin); `--out -` writes only SVG to stdout (incompatible with `--json`).
  - SVG and `--save` files write atomically and refuse symlinks. Exit codes: `0` success, `1` input/build/run error, `2` usage error.

### Proof-Safe PGO Profile Tooling (`tools/scripts/alien-pgo-profile.aln`)

[`tools/scripts/alien-pgo-profile.aln`](../tools/scripts/alien-pgo-profile.aln) is the zero-dependency pure-Alien converter, merger, strict `ALNPGO1` validator, and mark-emission wrapper for `--pgo-profile` (see [`alien-pgo-design.md`](designs/compiler/alien-pgo-design.md)).

```bash
# Convert live --profile-json (including redirected stderr) or symbolized perf script to ALNPGO1
PATH="$PWD/build:$PATH" ./tools/scripts/alien-pgo-profile.aln --in run.prof.json --out app.alnpgo
PATH="$PWD/build:$PATH" ./tools/scripts/alien-pgo-profile.aln --bin build/app --in app.perf.script --out app.alnpgo

# Merge same-unit raw runs linearly, normalize mixed units to unit=buckets, or bucket-max .alnpgo files
PATH="$PWD/build:$PATH" ./tools/scripts/alien-pgo-profile.aln --in run1.folded --in run2.folded --merge --out merged.alnpgo
PATH="$PWD/build:$PATH" ./tools/scripts/alien-pgo-profile.aln --in cyc.json --in calls.json --allow-mixed-units --out mix.alnpgo
PATH="$PWD/build:$PATH" ./tools/scripts/alien-pgo-profile.aln --in a.alnpgo --in b.alnpgo --approx-merge --out approx.alnpgo

# Emit target-anchored structural block marks and strictly validate ALNPGO1 files
PATH="$PWD/build:$PATH" ./tools/scripts/alien-pgo-profile.aln --emit-marks app.aln --target x64-m4b --lib-dir lib --out marks.alnpgo
PATH="$PWD/build:$PATH" ./tools/scripts/alien-pgo-profile.aln --validate marks.alnpgo
```

- **Supported inputs (`--in <path>`, repeatable):** Live `alien --profile-json` (including redirected stderr with `GC_COLLECTIONS=` or surrounding log lines, single document per file), `alien --profile`, `alien --trace`, folded stacks (`f` plus sampled co-occurrence `c` edges), `perf script` (symbolized via `--bin <elf>` `BTBL`/symtab), and `.alnpgo` (`--validate` and `--approx-merge`).
- **Merging modes:** `--merge` performs saturating linear summation for matching units (failing closed on unit mismatch); `--allow-mixed-units` applies overflow-safe positive-preserving peak normalization emitting `unit=buckets`; `--approx-merge` performs commutative, associative bucket-max merging over `.alnpgo` files (retaining `b`/`e` records only when anchors and structural marks match).
- **Mark emission (`--emit-marks <src.aln>`):** Delegates directly to `build/alien --pgo-emit-marks <out> --pgo-anchor <x64-m4b|a64|wasm32> --file <src.aln>` (forwarding `--lib-dir`, `--pgo-profile`, `--compiler`, and `--no-macro-cache`).
- **Fail-closed I/O & publication:** Reads every input through a single `O_NOFOLLOW | O_NONBLOCK | REGONLY` descriptor enforcing `4 MiB` (`.alnpgo`/JSON/`--validate`), `64 MiB` (raw `perf script`/folded), and `256 MiB` (`--bin` ELF) caps while rejecting symlinks, FIFOs, control bytes, and mid-read size changes. Validates output against all `ALNPGO1` caps before publishing atomically (mode `0600`) and refuses symlinks, non-regular destinations, and aliases to any input or `--bin` ELF.

---

### Run Cache

On Linux, `alien --file X --run f` keeps the finished executable. A second run of an unchanged program starts it without the compiler.
Output, exit code and executable bytes are those of a build without the cache. See the [design](designs/compiler/run-cache-design.md).

- **Key:** the content of the entry and of every imported module, each option that can change the program, and the identity of the
  compiler and of `alien`: path, device, inode, size, change times and mode. Moving or rebuilding the tools starts afresh.
- **Portable key:** `ALIEN_CACHE_PORTABLE=1` identifies the tools by their SHA-256 instead, so a copied checkout with a copied cache
  hits. The digests are kept too, so only the first run on a host reads the tools. As for the macro cache, setting it states that
  the tools do not start binaries or read configs beside them.
- **Directory:** `--cache-dir`, then `ALIEN_RUN_CACHE_DIR`, `ALIEN_CACHE_DIR`, `ALIEN_DERIVED_CACHE/run` (Makefile default),
  `XDG_CACHE_HOME/alien-run`, `$HOME/.cache/alien-run`, `$HOME/.alien-run`, and `XDG_RUNTIME_DIR/alien-run`. It must be private (mode
  `0700`). `alien` runs without the cache when the directory is unsafe or relative, or when the user
  is root. It prints a warning only if one of the first three settings named the directory. An empty `--cache-dir` is an error. A relative `--cache-dir` counts from the working directory.
- **Off switches:** `--no-cache`, `ALIEN_NO_CACHE=1`, `NO_CACHE=1`, and those of the macro expansion cache below.
- **Builds that never use it:**
  - `--verify-ir`, so the checks run every time.
  - `--bin`, `--out-obj`, `--link-*`, `--lib`, `--check-only`, `--batch` and the JIT modes.
  - `-g`, `--profile`, `--opt`, `--opt-stats`, `--opt-notes`, `--pgo-profile`, `--warn`, `--fast`, `--mod-cache`, `--stdlib-cache` and `--xao-cache`.
    The variables `ALIEN_MOD_CACHE` and `ALIEN_STDLIB_CACHE` do not turn it off: a miss may use the module cache, and the stdlib cache
    works only with `--bin`.
  - `.alh` inputs, a compiler that is a script, and any option the cache does not know.
- **Never kept:** failed builds and builds that print a diagnostic.
- **Never in the way:** when a stored executable cannot be copied out, `alien` builds the program as if there were no cache.
- **Size and log:** `ALIEN_RUN_CACHE_MAX_MB` (default `2048`) and 4096 entries bound the directory; the oldest entries go first.
  `ALIEN_RUN_CACHE_LOG=1` prints each hit, miss or reason for no cache on stderr.
- **Ship a warm cache:** set `ALIEN_CACHE_PORTABLE=1`, put `--cache-dir` inside the build tree, run the tests once, and pack both with
  file modes kept (`tar`). The receiver sets the variable too and must trust the archive as it trusts the compiler.

### Macro Expansion Cache

On Linux, `alien --file`, direct `--jit-aln`, and source-tooling modes (`--opt`, `--lean`, `--render`, `--verify`, `--expand-macros`) reuse native sandbox expansions while still applying optimization, typechecking, and capability checks (XAO and sandboxed JIT keep their own expansion paths).

1. **Imported module tier:** Caches eligible private-macro modules with no imports or macro-free transitive imports (including already-cached dependencies); the key covers only the target and those dependencies.
2. **Whole-program tier:** If macros remain, caches the full source or ordered import bundle with native SHA-256 verification and zero expansion subprocess forks on hit.

- **Key & fingerprinting:** The key covers source bytes, entry kind, runtime mode (`acr` vs `stock`), format version, and the compiler fingerprint. By default that fingerprint is local for every tool: the canonical path with the full kernel stamp (device, inode, size, mtime and ctime, and mode), so identical launcher bytes in two directories and a folder replaced in place at the same path both miss, as they should. `ALIEN_CACHE_PORTABLE=1` keys the compiler by its SHA-256 instead, which lets a cache restored beside a fresh unpack of the same bytes hit in full. Setting it is your statement that the configured tools are standalone and do not invoke binaries or configs beside them, because the CLI does not try to guess that from binary bytes. Any other value stays local, a tool the CLI cannot read returns to the local identity rather than leaving the cache unused, and the module cache follows the same rule. The CLI memoizes a portable digest in `comp_*.sha256` under the local file identity, which never enters a portable entry key. Portable hashing reads a tool into one string, so the runtime limit of 64 MiB is the real cap even though the size guard allows 256 MiB; a larger tool falls back to the local identity.
- **Permissions & eviction:** Payloads and sidecars use mode `0600` in a private mode-`0700` directory (symlinks bypassed); corrupt entries rebuild, and writes prune to ~512 entries plus stale staging files older than 24h.
- **Directory precedence & bypass:** Uses `ALIEN_MACRO_CACHE`, then `ALIEN_DERIVED_CACHE/macros` (Makefile
  default), then `XDG_CACHE_HOME/alien-macros`, then `$HOME/.cache/alien-macros` (fallback
  `$HOME/.alien-macros` / `$XDG_RUNTIME_DIR/alien-macros`; relative `ALIEN_MACRO_CACHE` /
  `ALIEN_DERIVED_CACHE` disables caching). Bypass with `--no-macro-cache`, `NO_CACHE=1`,
  `ALIEN_NO_MACRO_CACHE=1`, `ALIEN_NO_DERIVED_CACHE=1`, or `ALIEN_SCRIPT_NO_CACHE=1`. `make clean-cache`
  clears marked entries in the derived cache only.

---

## 5. Warm `AF_UNIX` Compile Daemon (`--daemon-*`, `--fast`, `--eval-fast`)

For high-frequency agent edit -> compile -> run loops, Alien includes a pure-Alien, zero-libc persistent compile daemon communicating over an [`AF_UNIX`](api-reference.md#generation-pinned-af_unix-domain-sockets-8) socket.

```bash
# Start the background daemon
build/alien --daemon-start

# Warm compile (no compiler start-up per request) supporting all compile flags
build/alien --fast --file app.aln -O2 --caps none --bin build/app

# Snippet evaluation over zero-fork W^X RPC in an isolated sandbox
build/alien --eval-fast '(def sq (x) (* x x))' --run sq --args '(9)' --json

# Check status or stop
build/alien --daemon-status
build/alien --daemon-stop
```

### Operational Details & Security

- **Speed**: Warm `--fast` compiles skip compiler start-up, and `--eval-fast` evaluates over zero-fork RPC; measured latencies are in [Benchmarks & Charts](benchmarks.md).
- **Supported compile flags**:
  - `--fast` supports `-O1`, `-O2`, `--shake`/`--no-shake`, `--caps`, `--check-contracts`, `--trace`, and per-request `--no-typecheck`/`--strict-types`, falling back to a cold compile for `--profile*`, `--gc-size`, `--xao-cache`, or `--target aarch64-linux`.
  - `--eval-fast` accepts per-request `--no-typecheck`/`--strict-types` and fails closed on build-only flags (`--check-contracts`, `--trace`, `--profile*`, `-O2`, `--target aarch64-linux`, `--shake`/`--no-shake`). Daemon lifecycle commands reject build flags and restrictive `--caps`.
- **Socket & process isolation**: Uses a private per-user mode-`0700` `--daemon-dir` and **generation-pinned bounded Unix socket FDs**. `--eval-fast` executes in a subprocess-isolated sandbox guarded with `prlimit`/`timeout`.
- **Lazy sibling resolution**: Sibling tool binaries are resolved lazily via `/proc/<pid>/exe`.
- **Source-path resolution**: `--fast` resolves relative source paths from the **invoking checkout**, not the daemon's startup directory.
- **Compiler upgrades**: `--fast` and `--eval-fast` check the daemon's compiler identity (device, inode, size, mtime) on every request. After rebuilding `build/alien-compiler`, `--fast` builds cold and `--eval-fast` fails closed until you restart (`build/alien --daemon-stop && build/alien --daemon-start`).
- **Batch stdin mode**: `--compile-daemon` with `--daemon-input <file>` uses default flags (x86-64, `-O1`, shaken, all caps) and rejects restrictive `--caps`, `--check-contracts`, `--trace`, `--profile*`, `-O2`, `--target aarch64-linux`, or `--no-shake` (`--no-typecheck`, `--strict-types`, `--gc-size`, and `--gc-stats` still apply).

---

## 6. Multi-File Incremental Builds (`alien-link` & XAO Cache)

Multi-file projects using `(module ...)` and `(import ... :as ... :only ...)` compile incrementally to authenticated `.xao` object files and link into a single static ELF64 binary via `build/alien-link` ([`tools/xa_xao_linker.aln`](../tools/xa_xao_linker.aln)).

```bash
# Direct parallel incremental link (4 OS-thread workers)
build/alien-link --manifest app.manifest --out-elf build/app \
  --compiler build/alien-compiler --cache-dir .xao_cache --workers 4

# Or automatically via the alien CLI
build/alien --file app.aln --lib-dir lib --auto-xao --workers 4 --bin build/app
build/alien --file app.aln --xao-cache .xao_cache --workers 4 --bin build/app
```

### `alien-link` Flags

- **`--manifest <file>`:** Newline-delimited list of `.aln` module files to compile and link.
- **`--out-elf <path>` / `--out <path>`:** Output static ELF64 binary path (or Apple Silicon Mach-O executable / deterministic BSD `__.SYMDEF SORTED` `.a` archive under `aarch64-apple-darwin`, `aarch64-apple-ios`, and `aarch64-apple-ios-sim`, or standard Win64 COFF `.lib` archive under `x86_64-pc-windows-msvc`).
- **`--compiler <path>`:** Path to `alien-compiler`.
- **`--cache-dir <dir>`:** Incremental `.xao`, Mach-O, or COFF object cache directory.
- **`--target <x86_64-linux\|aarch64-linux\|aarch64-apple-darwin\|aarch64-apple-ios\|aarch64-apple-ios-sim\|x86_64-pc-windows-msvc>`:**
  Target architecture of the cached objects and output artifact (default `x86_64-linux`; aliases
  `x86-64-linux`, `aarch64`, `arm64-linux`, `arm64`, `arm64-darwin`, `macos-arm64`, `arm64-ios`,
  `arm64-apple-ios`, `arm64-ios-sim`, `arm64-apple-ios-sim`, `x86-64-pc-windows-msvc`, `x86-64-windows`,
  `x86_64-windows`, `win64`; cache keys and plan/signature indices are isolated per target).
  - Under `aarch64-apple-darwin`, `alien-link` caches per-module import metadata and the topologically ordered whole-program ARM64 Mach-O `.o` object (`MH_SUBSECTIONS_VIA_SYMBOLS`; `--acr`/`--acr-coop` are rejected); on macOS it links directly with `clang -arch arm64 -Wl,-dead_strip`, and on Linux it writes a deterministic BSD `__.SYMDEF SORTED` `.a` archive plus `<out>.darwin-link.json`.
  - Under `aarch64-apple-ios` and `aarch64-apple-ios-sim`, `alien-link` caches per-module import metadata and the whole-program `--lib` ARM64 Mach-O `.o` object, emitting an 8-byte aligned BSD `__.SYMDEF SORTED` `.a` archive plus `<out>.ios-link.json` (`--acr`/`--acr-coop` are rejected).
  - Under `x86_64-pc-windows-msvc`, `alien-link` caches per-module import metadata and the whole-program Win64 COFF `.obj` object, emitting a standard COFF `.lib` archive (with `/` linker member TOC) plus `<out>.win64-link.json` (`--acr`/`--acr-coop` are rejected).
- **`--workers <0..64>`:** Parallel compile worker count.
- **`--bss-size <N>`:** Override `.bss` size.
- **`--strict-types`:** Compile user units with `--strict-types` (uses isolated cache keys; mutually exclusive with `--no-typecheck`).
- **`--no-typecheck`:** Compile user units with `--no-typecheck` (uses isolated cache keys; mutually exclusive with `--strict-types`).
- **`-O2` / `--O2`:** Compile `x86_64-linux` and `aarch64-linux` user and stdlib units with `-O2` optimizations (isolated cache key; mutually exclusive with `--acr-coop`).
- **`--a64-dotprod` / `--no-a64-dotprod`:** Opt-in ARMv8.2-A `+dotprod` `sdot` codegen for AArch64 targets (OFF by default on every AArch64 target; isolated XAO cache key; mutually exclusive with each other and rejected on non-AArch64 targets).
- **`--acr` / `--acr-coop`:** Compile and link x86-64 units with the ACR green-actor runtime (preemptive or cooperative; caches `_runtime_acr_<sha>.xao2` once per compiler; `--acr-coop` is mutually exclusive with `-O2`).
- **`-g` / `--debug-info`:** Whole-program content-addressed cached Linux ELF64 `-g` build preserving full DWARF sections across all manifest modules (`x86_64-linux` and `aarch64-linux` only; rejected with a clear error on macOS, iOS, iOS-Sim, and Windows targets). Cache keys isolate `-g`, `--debug-prefix-map`, `--bss-size` (minimum `180224`), and compiler flags; reports whole-program `-g` ELF cache hits/misses (`cache_mode: "whole_program_dbg_elf"`, `elf_hit: true|false`).
- **`--debug-prefix-map OLD=NEW`:** With `-g` on Linux ELF64 targets, rewrites source paths matching `OLD` or `OLD/` to `NEW` in DWARF compile units (repeatable; requires `-g`).
- **`--json`:** Emit single-line JSON status/diagnostics.
- **`--self-test`:** Run built-in linker verification suite.
- **`--help`:** Print usage.

### Authenticated Cache Formats & Compiler-Derived Interfaces

- **Artifact formats**:
  - Uses HMAC-SHA256-authenticated **`XSG8`**, **`XAO7`** (with `BTBL` backtrace tables and non-user code barriers on both targets; units with `&` borrows use **`XAO8`**, adding `UNIQ_BORROW` / `UNIQ_BORROW_CHECKED` tables behind a 100-byte header), **`XPL2`**, and **`XIF1`** containers with `.xpu` prelude slices, `.xme` cache keys, full SHA-256 macro keys, and an explicit target tag.
  - `--xao-cache` / `--auto-xao` compile imported files as separate units and support `--strict-types`,
    `--no-typecheck`, `-O2`, `--acr`/`--acr-coop` (x86-64), and whole-program cached `-g` /
    `--debug-prefix-map` builds across Linux ELF64 (`x86_64-linux`, `aarch64-linux`), Apple Silicon
    (`aarch64-apple-darwin`, `aarch64-apple-ios`, `aarch64-apple-ios-sim`), and Windows x64 COFF
    (`x86_64-pc-windows-msvc`) (rejecting `--shake`, `--caps`, `--check-contracts`, `--acr-rt-qos`,
    `--profile*`, `--trace`, and Android/Wasm32 targets).
- **Isolated unit parsing & exported macros**: Every module unit is parsed in isolation; only exported macros generate across units (`__xam_p<digits>_` helper aliases, separate private/public helper maps, dedicated type map). Authenticated `.xme` expansions preserve vector-literal identity without merging distinct equal literals.
- **Compiler-derived interfaces (`XIF1`)**:
  - The compiler derives each module's full interface (`struct`/`data`, `!T`, parameterized containers, `(? T)`, `(tuple ...)`, `(future T)`, `-> (values ...)`, `(def (name a b !e) ... !e)`, `(fn (A ...) R eff)`, `(type ...)` aliases, explicit typed signatures) and enforces it across `.xao2` boundaries (`UNIQ_EXPORT`/`UNIQ_CHECKED`, `UNIQ_BORROW`/`UNIQ_BORROW_CHECKED` failing with `cross-unit &borrow contract mismatch`).
  - Whole-program `data` tag bases are replayed in manifest order and pinned (`__xa_data_base`) so colliding ADT name hashes across units never share discriminants.
  - **Inferred-only types are not exported** (calls to untyped cross-unit functions receive dynamic return values); `--xao-cache` and `--auto-xao` forward `--no-typecheck` and `--strict-types` to `alien-link`.
- **Cross-module capability/effect enforcement**: Static effects are enforced at link time (`CAP_EXPORT`/`CAP_CHECKED`/`EFF_ESCAPE`/`PURE_IND_CALL`); a pure function in module A calling an `!io` function in module B is rejected at link time with `Capability error ... requires !io`.

### Cache Directory Security Requirements

`alien-link` and `--xao-cache` / `--auto-xao` enforce strict filesystem hygiene:

- The cache directory must be **user-owned** with permissions **mode `0700`** (symlinked cache paths are refused).
- The cache directory, output path, and signing key must all live beneath directories owned by **the current user or `root`**.
- Any group- or world-writable ancestor directory (such as `/tmp`) must have the **sticky bit** set.

- `alien-link` refuses any `--out-elf` path (whether existing or not yet created, including symlinks, dangling symlinks, and trailing slashes) that aliases the XAO cache key file, plan file, cache directory, or private staging directory.

---

## 7. Human Code-Review Rendering & Git Diffs (`alien-render`)

Alien keeps repositories 100% pure S-expression AST while projecting code on demand into familiar languages for human review, or into canonical 1-token Alien.

`make build/alien-render` compiles the gitignored `build/xa_render_all.aln`. The Makefile's `RENDER_MODULES` lists the [`tools/render/`](../tools/render/) shards in order: shared core, Python/JS/TS/Rust, Compact, Go, Erlang, C++, Swift, Kotlin, and self-tests. The [`tools/xa_render.aln`](../tools/xa_render.aln) CLI driver comes last so macros are defined before use.

```bash
# Render via the alien CLI
build/alien --file examples/hello_pure.aln --render alien-h
build/alien --file bench/mini_alien.aln --render py --annotate
build/alien --file examples/hello_pure.aln --render ts
build/alien --file your_app.aln --render compact --render-out app_compact.aln  # --out also works

# Standalone alien-render (10 human targets starting with alien-h + compact)
build/alien-render --file app.aln --lang alien-h --out app_review.alh
build/alien-render --file app.aln --lang rust --annotate --out app_review.rs --stats
build/alien-render --file app.aln --lang cpp --out app_review.cpp
build/alien-render --lang swift examples/touch/counter.aln
build/alien-render --lang kotlin examples/touch/counter.aln
```

### Supported Targets & Options

- **Targets (`--render` / `--lang`)**:
  - `alien-h` (`alien_h`, `alh`, `al`): Writeable, lossless **Alien-H (`.alh`)** braces syntax delegated directly to [`lib/surface/`](../lib/surface/) (`surface.alien_h/from-aln`)
  - `py` (`python`): PEP 484 typed Python
  - `js` (`javascript`): JSDoc JavaScript
  - `ts` (`typescript`): TypeScript
  - `rust` (`rs`): Rust-style view
  - `go` (`golang`): `gofmt`-clean Go with sealed-interface ADTs, generics, and multi-value returns
  - `erl` (`erlang`): Idiomatic Erlang with `-module`/`-export`/`-record`, tagged-tuple ADTs, single-assignment scoping, and native `spawn`/`!`/`receive ... after` actors
  - `cpp` (`c++`, `cxx`): C++20 with `::` namespaces, `std::variant` ADTs, `std::optional`, `std::get_if` matching, and a selective `AlVal`/`AlSym`/`AlPid` prelude
  - `swift`: Idiomatic Swift with `struct`/`enum` ADTs, `Int64`/`Double`/`String` types, `switch` matching, and `///` doc comments
  - `kotlin` (`kt`): Idiomatic Kotlin with `data class`/`sealed interface` ADTs, `Long`/`Double`/`String` types, `when` matching, and `//` doc comments
  - `compact` (`alien`): Canonical 1-token Alien (`--render compact` only canonicalizes provably identical aliases)
- **Docblock preservation**: All ten human targets automatically preserve contiguous Alien `;;` docblock comments directly above top-level and module-level declarations as native doc comments (`///` in Alien-H, Rust, C++20, and Swift, `#` in Python, `/** ... */` in JS/TS, `//` in Go and Kotlin, `%%` in Erlang), while ignoring file banners and `;;; ====` section dividers.
- **Options**: `--annotate` emits original Alien signature comments (`# Alien:` / `// Alien:` / `% Alien:` / `; Alien:`) above top-level definitions; `--stats` prints renderer statistics; `--self-test` runs Python `ast.parse`, Node `--check`, `gofmt -e`, `erlc`, `g++ -std=c++20 -fsyntax-only` (when present), structural Erlang, Swift, Kotlin, docblock, and compact round-trip checks (skipping missing optional tools with `[SKIP]`).

### Semantics-Preserving Review Helpers

Rendered Alien-H/Python/JS/TS/Rust/Go/Erlang/C++20/Swift/Kotlin (plus `compact`, all 11 targets) preserves Alien's exact evaluation semantics and full typing syntax:
- Generic `data`/`struct`, `(pvec T)`, `(!vec T)`, `(!map K V)`, nullable `(? T)` (`T | null` in TS, `Option<T>` in Rust), `(tuple T1 T2 ...)`, `(future T)`, `(values T1 T2 ...)`, and typed `bind`/`mv-let`/`lambda`.
- Function-level type/effect parameters `(def (name a b !e) ... !e)`, 3-arg `(fn (A ...) R eff)`, exact numeric types `int`/`num`, `trait` (`:super`, defaults) and concrete/parameterized `impl`, `(type ...)` aliases, inline modules, `par-let`/`future`/`pmap-vec`/`pfold`, `!caps`/`!dyn`/`!unique`, inline refinements, and contracts.

- **Safe stdlib lookup helpers**:
  - [`al_map_get_or`](../tools/render/xa_render_py_js_ts_rust_expr.aln#L439), [`al_vec_get_or`](../tools/render/xa_render_py_js_ts_rust_expr.aln#L452), and [`al_list_head_or`](../tools/render/xa_render_py_js_ts_rust_expr.aln#L459) cover all 6 pure stdlib helpers (`map-get-or`, `get-or`, `vec-get-or`, `pvec-get-or`, `list-head-or`, `try-parse-lisp`; see [API Reference](api-reference.md#safe-container-lookups--pure-parse-embedded-stdlib-6)).
  - Match Alien's strict container/index type guards, preserve `nil` map values when a key is present, and support negative vector indices.

- **Truthiness ([`al_truthy`](../tools/render/xa_render_py_js_ts_rust_expr.aln#L300) / [`alTruthy`](../tools/render/xa_render_go_forms.aln#L1253))**: Only `nil` is falsy (`0`, `""`, and empty containers are truthy).
- **Floored integer division ([`al_div`](../tools/render/xa_render_py_js_ts_rust_expr.aln#L472), [`al_mod`](../tools/render/xa_render_py_js_ts_rust_expr.aln#L481))**: `/` and `mod` match Alien's floored division semantics rather than host truncation.
- **Structural equality ([`al_equal`](../tools/render/xa_render_py_js_ts_rust_expr.aln#L390))**: Preserves structural [`equal`](api-reference.md#predicates--equality) comparisons.
- **Negative indexing**: [`at`](api-reference.md#1-1-token-type-directed-polymorphic-operations) preserves negative-index access.
- **61-bit fixnum wrap ([`al_wrap`](../tools/render/xa_render_py_js_ts_rust_expr.aln#L370))**: [`fx+`](api-reference.md#7-unchecked-61-bit-fixnum--bitwise-operations-16), `fx-`, `fx*`, and `fxshl` wrap at 61 bits.
- **Closed unions, typed actors, typed `&rest`, multi-parameter traits, and structural records**:
  - **Unions & actors:** `(or T1 T2 ...)` renders as PEP 604 `T1 | T2` (Python), JSDoc alternatives, TS union, Rust `AlienVal<(T1, T2)>`, Erlang `-type`, or `any`/`AlVal` + `/* T1 | T2 */` comment (Go/C++20). `(pid M)` renders as `Pid[M]`/`Pid<M>`/`AlPid[M]`/`AlPid<M>` (erased to `pid()` in Erlang).
  - **Variadics, traits & records:** Typed `&rest (xs (list T))` uses native variadics (`*xs: T`, `...xs`,
    `xs ...T`) or a packed tail collection (`Vec<T>`, `const std::vector<T>&`, Erlang list). Multi-parameter
    traits, `:where`, associated types `(:type Elem)` / `(Elem c)`, and return-only witness calls render
    across all 11 targets with erasure-collision detection; `(record ...)` / `(!record ...)` renders as TS
    `AlRecord<{...}>` / `ReadonlyMap<unknown, unknown>`, Python `Annotated[dict[_AlSym, Any], ...]`, Rust
    `HashMap<Val, Val>`, and Go `map[any]any`.
- **Idiomatic read-only borrow views (`&T`)**:
  - `alien-h` and `compact` preserve `&` spellings verbatim; the other 9 human targets render `&T` using native read-only views ([`tools/render/xa_render_t21.aln`](../tools/render/xa_render_t21.aln)): Rust `&[T]`/`&HashMap<K, V>`/`&Strbuf`/`&T` (with `&arg` calls, bare re-lending, and negative-index-safe `al_vec_ref`), C++20 `const T&`, TS `readonly T[]`/`ReadonlyMap<K, V>`/`Readonly<...>`, and Python `Sequence[T]`/`Mapping[K, V]` (`collections.abc`).
  - Go and Erlang keep native collection types plus a `&borrow:` comment; Swift and Kotlin keep native read-only types.
- **Collision-free identifiers**: Distinct Alien identifiers never collapse under sanitization (e.g. `foo-bar` and `foo_bar` render as `foo_bar` and `foo_bar_2`).
- **Float literals**: Preserved verbatim in `alien-h` and `compact`, and rendered as native host float literals in `py`/`js`/`ts`/`rust`/`go`/`erl`/`cpp`/`swift`/`kotlin` (with helper constants for non-finite values where required).

### Incremental `docs/rendered/` Multi-Language Views (`make render-src`)

[`./tools/scripts/render-src.aln`](../tools/scripts/render-src.aln) (executable pure-Alien script, invoked
automatically by `make all` unless `NO_RENDER=1`, or directly via `make render-src`) keeps
[`docs/rendered/`](rendered/README.md)`{alien-h,py,js,ts,rust,go,erlang,cpp,swift,kotlin}/examples/` (all 10
syntaxes starting with `alien-h` by default, overridable via `$RENDER_LANGS` or `--langs`) synchronized with
the curated showcase (`examples/*.aln` and `examples/tutorial/*.aln`, keeping Git clones lean instead of
checking in ~747 MB of generated copies; pass `--all` to render `src/`, `tools/`, and `lib/` locally on
demand):

```bash
make render-src                                            # incremental rerender (RENDER_JOBS=4, all 10 syntaxes)
PATH="$PWD/build:$PATH" ./tools/scripts/render-src.aln --force -j 8             # force all 10 syntaxes
PATH="$PWD/build:$PATH" ./tools/scripts/render-src.aln --langs "alien-h py go"   # render a subset (or set $RENDER_LANGS)
NO_RENDER=1 make all                                       # skip docs/rendered/ during build
```

Change detection hashes both the source `.aln` file and `build/alien-render` into `.build_cache/render-stamps/`, skipping unchanged files and atomically rewriting only modified ones.

### Git Human-Readable Diffs (`--setup-git-diff`)

Configure Git so `git diff` renders `.aln` and `.als` changes in Alien-H, Python, JS, TS, Rust, Go, or Erlang automatically:

```bash
build/alien --setup-git-diff alien-h --dry-run   # preview config + .gitattributes changes
build/alien --setup-git-diff alien-h             # apply atomically (also accepts py, js, ts, rust, go, erl)
```

`--setup-git-diff` updates Git `diff.alien.textconv` and `.gitattributes` atomically in one command, recording the **canonical absolute path** of `alien-render`.

---

## 8. Formatting & Automatic Macro Discovery (`alien-fmt`)

`build/alien-fmt` ([`tools/xa_fmt.aln`](../tools/xa_fmt.aln)) is a comment-preserving AST formatter, flattener, macro folder, and macro discoverer.

### Formatting & Checking

```bash
# Check formatting (exits 1 if any file needs formatting)
build/alien --file app.aln --fmt-check
build/alien-fmt --check src/**/*.aln

# Format in place (atomic rename with safety checks)
build/alien --file app.aln --fmt-in-place   # or -i
build/alien-fmt -i app.aln
```

- **Default flattening passes** (disable individually with `--no-letstar`, `--no-thread`, `--no-cond`, `--no-and`):
  - Nested `let` -> `let*`
  - Linear `let*` chains -> `->>`
  - Nested `if`/`else-if` -> `cond`
  - `then`-guard / `and` / `or` flattening
- **Structural indentation**:
  - Every mode (stdout, `-i`, `--check`) moves top-level forms/comments to column 0, top-level `(module ...)` body items/comments to module column + 2, and `def`/`def-`/`defun`/`defun-local`/`defmacro` body items/comments to definition column + 2.
  - Moved items keep their inner layout (all lines shift together), deeper forms are untouched, and multi-line strings / `|symbol|` literals never change; `--check` exits `1` exactly when `-i` would rewrite the file.
- **Typing syntax support**:
  - Preserves and formats `(type ...)` aliases, `(def (name a b !e) ... !e)`, `:where` tails (inline or one constraint per line), `(:type Elem ...)` and `(Elem c)`, N-ary/parameterized `impl` headers (never folded/macro-discovered), and `(record ...)` / `(!record ...)` (inline or one field per line with `&open [r]` last).
  - Also supports 3-arg `(fn (A ...) R eff)`, `(? T)`, `(tuple ...)`, `(future T)`, `(values ...)`, typed `lambda`/`bind`/`mv-let`/`let`/`let*`, and `(!vec T)`, `(!map K V)`, `(pvec T)`.
- **In-place safety (`-i` / `--in-place`)**: Rewrites via atomic rename and **refuses symlinks, non-regular files, read-only files, and files with more than one hard link**.

### Macro Folding & Discovery

- **`--fold-macros`**: Rewrites repeated expressions into calls of:
  - **Tier 1**: All 15 standard library macro exports from [`lib/macros.aln`](../lib/macros.aln) (`when`, `unless`, `if-let`, `when-let`, `->`, `doto`, `let-ok`, `cond-let`, `some->`, `as->`, `cond->`, `and-let*`, `let-result`, `let-some`, `do-with`); `newtype` is a compiler declaration.
  - **Tier 2**: In-file `defmacro` definitions via template anti-unification.
  - Every rewrite is **round-trip verified**: a fold is kept only if re-expanding it reproduces the original expression.
- **`--discover-macros`**: Suggests new macro definitions for repeated shapes using deterministic least-general generalization ranked by syntax nodes saved. Choose either `--discover-macros` or `--discover-higher-order`; both require an input file and cannot be combined with `-i`/`--in-place`, `--check`, `--self-test`, or formatting flags. Use `--discover-prefix <pfx>`, `--discover-min-gain <n>`, and `--discover-max <n>` only with a discovery mode.
- **`--discover-higher-order`**: Searches top-level function bodies for repeated shapes that share a `let`, `lambda`, or `bind` wrapper while parameterizing a step that references the wrapper's local variables.
  - The generated macro accepts the relevant binder names and dependent expressions as syntax so it **restores the original lexical scope** at expansion time.
  - For each shape group, it evaluates pairs from up to **5 evenly spaced source sites**.
  - A candidate requires at least **3 non-overlapping matches**.
  - **Gain metric**: Number of syntax nodes removed after accounting for the size of the new macro definition itself.
- **`--fold-discovered`**: Folds macros defined at the top of the input back into the body, checking original expressions in source order and **skipping any site where a template's free names would capture local bindings**.

### Macro Discovery Workflow

```sh
# 1. Discover candidate higher-order macro(s)
build/alien-fmt --discover-higher-order --discover-min-gain 1 --discover-max 1 input.aln > suggested.aln

# 2. Insert the suggested macro(s) before the source, but keep any shebang on line 1
{
  IFS= read -r first || :
  case "$first" in
    '#!'*) printf '%s\n' "$first"; cat suggested.aln ;;
    *) cat suggested.aln; printf '%s\n' "$first" ;;
  esac
  cat
} < input.aln > combined.aln

# 3. Fold capture-safe call sites and review the diff before adopting
build/alien-fmt --fold-discovered combined.aln > folded.aln
```

---

## 9. Standalone Toolchain Reference

All 18 native tools are written in pure-by-default Alien, compile to zero-libc static ELF64 binaries, and live in `build/`.

- **`alien`:**
  - **Source:** [`tools/xa_cli.aln`](../tools/xa_cli.aln)
  - **Purpose & Key Flags:** Unified compiler/JIT/sandbox/verify/render/fmt/daemon CLI (see [Section 3](#3-the-alien-cli-buildalien)).
- **`alien-link`:**
  - **Source:** [`tools/xa_xao_linker.aln`](../tools/xa_xao_linker.aln)
  - **Purpose & Key Flags:** Parallel HMAC-authenticated `.xao` (`XAO7`/`XSG8`/`XPL2`/`XIF1`) linker:
    `--manifest <file>`, `--out-elf <path>`, `--compiler <path>`, `--cache-dir <dir>`,
    `--target x86_64-linux\|aarch64-linux`, `--workers 0..64`, `--bss-size <N>`, `--strict-types`,
    `--no-typecheck`, `-O2`/`--O2`, `--a64-dotprod`/`--no-a64-dotprod`, `--acr`, `--acr-coop`,
    `--verify-ir`, `-g`/`--debug-info`, `--debug-prefix-map OLD=NEW`, `--fp-contract=fast\|off` (hidden;
    `fast` isolates the compiler cache key), `--json`, `--self-test`.
- **`alien-opt`:**
  - **Source:** [`tools/xa_opt.aln`](../tools/xa_opt.aln)
  - **Purpose & Key Flags:** Proof-carrying parallel E-Graph AST optimizer: `--file <in.aln>`, `--out <out.aln>`, `--lib-dir <dir>` (repeatable), `--emit-lean-proof <out.lean>`, `--laws <laws.aln>`, `--iters <N>` (default `4`), `--node-cap <N>` (default `250`), `--stats`, `--list-builtin-laws`, `--list-builtin-law-definitions`, `--self-test`.
- **`alien-lean`:**
  - **Source:** [`tools/xa_lean.aln`](../tools/xa_lean.aln)
  - **Pure Alien Extraction Flags:** Mechanized pure Alien -> Lean 4 extractor: `--file <in.aln>`,
    `--out <out.lean>`, `--module <Name>` (default `AlienExtracted`), `--roots <a,b,...>` (extract only the
    named definitions and their callees, module-qualified names optional; an unknown or ambiguous name
    fails, and only the kept code must be modelled), `--emit-prelude`, `--lean <path>`, `--jobs <1..16>`
    (default `12`, capped at 8 or 12 by CPU affinity), `--stats`, `--self-test`.
  - **`--import-prelude`:** Enables [native typed extraction](verification-and-security.md#native-typed-extraction)
    by default. For `--module M`, the output keeps the boxed `AVal` definitions in `M`, adds
    `import AlienTypedPrelude` and emits supported native definitions in `M.AlienNative` with automatic
    `*_aval_bridge` theorems where the extractor can prove agreement. Without `--import-prelude`,
    the extractor inlines the prelude and does not add `M.AlienNative`.
  - **`--typed` / `--untyped`:** Both require `--import-prelude` and are mutually exclusive.
    `--typed` explicitly selects the default and produces byte-identical output. Use `--untyped` for
    legacy `AVal`-only extraction without the native namespace or typed prelude import.
  - **`--aval-partial-vecs`:** In law-free extraction, it relaxes static bounds checks for `i64`,
    `i32` and `u8` vector make/ref/set operations and enables native `vec-take` and `vec-drop`.
    The native slices require `0 <= n <= len`. Outside those bounds, the empty array is a model
    fallback, not an Alien success. The flag adds no automatic bridges for unguarded vector
    operations. Contracts and `vecx` checks still apply. The flag has no effect with `law`,
    `bidi-law` or `verify-theorem` and is rejected with `--alien-s`, `--self-test` or `--emit-prelude`.
  - **Typed Alien-S Extraction Flags (`--alien-s`):** Direct mechanized Typed Alien-S -> Init-only Lean 4
    extractor (`AlienSModel`): `--alien-s` (implied when `--file` ends in `.als`), `--file <in.aln>` + repeatable `--quoted-def <d1,d2,...>`,
    repeatable `--source <path[:defs]>`, `--standalone-leaves`, `--roots <a,b,...>`, `--slice-roots`, `--out <out.lean>`,
    `--module <Name>` (default `AlienSExtracted`), `--emit-prelude`, `--import-prelude`,
    `--prelude-module <Mod>`, `--mmio-model <trace|ram>`, `--isa-oracle <x86-64|aarch64>`,
    `--model-unchecked-as-checked`, `--check`, `--verify-lean`, `--lean <path>` (invoked via
    `--lean-exe <path>` on `build/alien --lean --alien-s`), `--stats`.
- **`alien-verify`:**
  - **Source:** [`tools/xa_verify.aln`](../tools/xa_verify.aln)
  - **Purpose & Key Flags:** Zero-dependency native certifying formal verifier (0 Lean, 0 Python, 0 libc): `--file <path>`, `--equiv-orig <orig.aln>`, `--json`, `--stats`, `--self-test` (27 suites).
- **`alien-render`:**
  - **Source:** [`tools/xa_render.aln`](../tools/xa_render.aln)
  - **Purpose & Key Flags:** Code-review & compact Alien renderer (with `;;` docblock preservation):
    `--file <in.aln>` (or positional),
    `--lang alien-h\|alien_h\|alh\|al\|py\|python\|js\|javascript\|ts\|typescript\|rust\|rs\|go\|golang\|erl\|erlang\|cpp\|c++\|cxx\|swift\|kotlin\|kt\|compact\|alien`,
    `--out <file>`, `--annotate`, `--stats`, `--self-test` (all 10 human syntaxes starting with `alien-h`
    plus `compact`, 11 targets total, including singleton symbol types, length-variable vectors, refinement
    types, multi-parameter traits, associated types, and structural records).
- **`alien-fmt`:**
  - **Source:** [`tools/xa_fmt.aln`](../tools/xa_fmt.aln)
  - **Purpose & Key Flags:** Comment-preserving formatter, macro folder & discoverer: `-i`/`--in-place`, `--check`, `--no-letstar`, `--no-thread`, `--no-cond`, `--no-and`, `--fold-macros`, `--fold-discovered`, `--discover-macros`, `--discover-higher-order`, `--discover-prefix <pfx>`, `--discover-min-gain <n>`, `--discover-max <n>`, `--self-test` (299 cases), `--` before filenames that start with a dash.
- **`alien-eval`:**
  - **Source:** [`tools/eval/`](../tools/eval/) + [CLI driver](../tools/xa_eval_ext.aln)
  - **Purpose:** Self-hosted reference evaluator/interpreter with full parity for all 6 pure stdlib helpers,
    nestable [`xa-try`](api-reference.md#higher-order-call-parsing-formatting-error-trapping--io-15),
    parameterized containers, type/effect params, `(? T)`/`(tuple ...)`/`(future T)`/`(values ...)`,
    `(type ...)` refinement aliases, field invariants,
    [singleton symbol types](language-guide.md#singleton-symbol-types-ok--exhaustive-case),
    [length-polymorphic vectors](language-guide.md#polymorphic-length-parameters-f64-vec-n), and
    whole-program static `match`/`recv-match` validation.
  - **Key Flags:** `--eval-file <path>` (`--call <fn>`, `--args <sexp>`) or `--eval <expr>`; `--raw`, `--check-contracts`, `--gc-size <N>`, `--gc-thresh <N>`, `--gc-stats`, `--profile`, `--dist-node2`, `--self-test`. Modules must be defined in the same input (no `lib/` import resolution).
- **`alien-ir-verify`:**
  - **Source:** [`tools/xa_ir_verify.aln`](../tools/xa_ir_verify.aln)
  - **Raw syscall MIR:** `--air-file <mir> --strict-unpriv --allow-syscall --target <target>` verifies
    standalone, closed Typed Alien-S MIR for the explicit Linux/Android or ELF64 bare-metal triple. The CLI
    target selects the ABI's register kill set, not a target or capability declared by the dump. Plain
    `--strict-unpriv` rejects `syscall` and `svc`; ISR code and nonzero `svc` immediates are rejected even
    with opt-in.
  - **IR & MIR Verification:** `--file <aln>` checks `-O1` and `-O2` (flattening imports via sibling `alien
    --expand-macros` and repeatable `--lib-dir <dir>`); `--air-file <dump>` checks AIR/MIR dumps;
    `--verify-elf-mir <elf>` binds packed ELF64 executables or 1/2/3-`PT_LOAD` freestanding x86-64/AArch64
    `--out-elf` images byte-for-byte against verified MIR and `(fs-elf-manifest-v1 ...)`;
    `--strict-unpriv` enforces Tier B capability-free MIR policy (rejecting FFI, JIT, I/O, effectful closures);
    `--allow-priv-isa` (valid only with `--strict-unpriv`) permits strictly the narrow Typed Alien-S `l.isa` MIR
    lowering matrix (including x86-64 opcodes `421..439`, `(attrs hw-isr)`/`(attrs hw-isr-err)` with optional
    `--smap`, `(attrs fpu-state-transfer)`, and `aarch64-none` EL1 sysregs + local/SMP TLBIs) while retaining
    all capability-free, no-FFI, no-JIT, and no-GC checks; `--allow-static-mut`
    (valid only with `--strict-unpriv`) validates a dump's trailing `(sdata-table ...)` static-storage metadata
    (allowlisted sections, canonical non-overlapping layout), binds every `lea-rip`/`adr-lbl` static reference
    to a declared row, runs a fail-closed interprocedural provenance dataflow (canonical frame slots, relational
    and alignment refinement, Kahn-ordered summaries, and memoized context re-analysis of callees that receive
    static or frame pointers through calls, tail calls, or stack arguments) proving every static-derived access
    inside `[0, size)` with exact arithmetic and natural atomic alignment, enforces `:atomic` and transitive
    ISR/TLS exclusivity, and rejects static pointer escapes (memory, FP/SIMD registers, unknown callees, any
    caller-saved register at a return) and writable statics when omitted (`--allow-tls`, `--tls-model
    local-exec`, and `--android-api N` admit Local-Exec TLS rows on hosted Linux/Android targets; `--obj-file
    <path>` additionally decodes the staged ELF64/Mach-O64 object and binds its sections, symbols, and
    relocations to the verified rows, and with `--hidden` requires every global definition to be hidden except leaves declared
    [`(visibility default)`](alien-s.md#symbol-visibility-attrs-visibility-default)); `--allow-fp-simd` (valid only with `--strict-unpriv`) permits baseline
    SSE/SSE2/SSSE3 and ARMv8 NEON FP/SIMD (`f32`/`f64` and `v128` types `f32x4`/`f64x2`/`u8x16`/`i16x8`/`i32x4`/`i64x2`) and `popcnt` instructions in freestanding / Typed Alien-S MIR dumps (rejecting FP/SIMD MIR
    fail-closed on freestanding / Alien-S dumps when omitted, and still rejecting `.rodata` pools, crypto
    ops, AVX-512 and AVX2/FMA/F16C ops that are not dominated by a taken test of their probed CPU flag word or inside a leaf
    listed in `(cpu-req ...)` or `(cpu-pre ...)`, returns, calls and jumps out of a leaf with dirty upper YMM halves, 256-bit reads of an upper
    half that `vzeroupper` destroyed, `gs:`, `x18`, and `x28`); `--extern-c-scalar <c_sym[,c_sym...]>` (repeatable, valid only with
    `--allow-extern-c`) trusts the scalar return type that the dump declares for these `extern-c` symbols, whose
    results otherwise count as any pointer that the call was given; `--extern-c-fp <sym[,sym...]>` (repeatable, valid only with
    `--allow-extern-c`) corroborates `f32`/`f64` FP-returning `extern-c` / `extern-leaf` symbols so `xmm0`/`v0`
    counts as defined on return; `--extern-c-fp-args <entry[,entry...]>` (repeatable, valid only with
    `--allow-extern-c` on native targets) independently corroborates order-independent 8-bit `xmm0..xmm7`/`v0..v7`
    FP argument register masks, FP return bits, and exact outgoing stack-argument word counts (`0..64`):
    `sym[@k]=mask[:nstack[:nreg]][:i|:n][:v]` for `extern-c` (`nreg` counts its argument GPRs, `:i` marks an integer or pointer result, `:n` marks a function without a result, omitting both leaves the return kind unknown, `:v` marks a `:variadic` prototype, `@k` its `k`-th extra declaration; without `nreg` or `nstack`, every argument register or outgoing stack word may be an argument, also for the static-storage audit) and `@fn=m:r:nstack` for indirect `call-fn-ptr` callbacks (`r` is 0 for a pointer or any integer result, 1 for an FP one, 2 for none and 3 for an integer that is no pointer; a `+`-separated
    list declares several signatures, and every call must satisfy their fail-closed merge: all FP argument registers and stack
    words that any of them reads, an FP result only if all have one, and a scalar result only if all have one.
    `(ext-cb-sig (IDX SIG) ...)` evidence in the dump claims one declared signature per call. It can only make a check stricter,
    since nothing in the dump proves which callback a call reaches; omitted entries fail closed to `255`, non-FP return, and
    unknown stack args);
    `--allow-bounded-recursion` and `--max-stack-bytes <B>` (valid
    only with `--strict-unpriv`) independently verify cyclic SCC unsigned depth-guard dominance, `depth + 1`
    recursive edges, literal-`0` single-entry calls, and CFG-aware `(N + 2)` whole-entry stack budgets on x86-64
    and AArch64 MIR dumps. AArch64 MIR dumps use the versioned `xa-air-a64-mir-dump-v2` root with per-function
    `csp-v1` cold-safepoint evidence; `--legacy-dump` accepts a historical `-v1` root (no gate passes it), and
    `--strict-binding` rejects any `csp-v1` AIR binding the post-emission passes left inconsistent (see
    [Verification and Security](verification-and-security.md)).
  - **Constant-Time Taint (`--ct-check` / `--ct-check-all`):** Audits AIR-L and post-RA x86-64/AArch64 MIR (`--arch aarch64`, `--ct-declassify <fn>`, `--ct-level a\|b\|both`, per-field struct specs `<fn>:<i[s\|v\|n\|x\|[fields]\|r[fields]],...>`, or `;; ct-check:` docblocks) with remediation hints and `CT-CHECK SUMMARY` (see [Constant-Time Taint Verification](cryptography.md#constant-time-taint-verification---ct-check)).
  - **Machine-Code Leaf Audit, H2 Validators & Misc:** `--ct-leaf <elf>` / `--ct-leaf-hex <hex>` with
    `--leaf <sym>` audits hand-emitted crypto leaves (see
    [Machine-Code Leaf Audit](cryptography.md#machine-code-leaf-audit---ct-leaf)). `--open-paths` with them also checks
    every path of an x86-64 AEAD open leaf: one check of the whole tag decides, 1 is returned only after a
    match, and a mismatch zeroes output that was written before the check. It is an aid for the review of `rt_aead_aes256_gcm_siv_hw`
    and `rt_aead_chacha20_avx2`, beside their pins, and fails on any instruction form that they do not have. The value compared
    with the tag must depend, by data flow, on loaded data and not on the tag except through a keyed AES round; that it is
    the right tag is not checked. `--check-alloc <pair>`
    validates standalone `(tv-alloc-pair-v1 ...)` Rideau-Leroy register allocation pairs,
    `--check-reshape <pair>` validates same-IR `(tv-reshape-pair-v1 ...)` CFG reshaping pairs, and
    `--validator-tests` runs the native 36-AM + 24-RM mutant and Big-O scaling suite (also run by
    `--self-test`). Also supports `--arch x86-64\|aarch64`,
    `--target x86_64-linux\|x86-64-linux\|x86-64-linux-android\|aarch64-linux\|aarch64-linux-android\|aarch64-apple-darwin\|arm64-apple-darwin\|aarch64-apple-ios\|arm64-apple-ios\|aarch64-apple-ios-sim\|arm64-apple-ios-sim\|x86-64-none\|aarch64-none\|aarch64-apple-none`
    (hosted Apple AArch64 targets forward `--target` and optional `--minos <ver>` to the compiler and bind
    dump `(a64-target <triple> <minos>)` metadata; static ARMv8.1 CRC32 verification requires
    `aarch64-apple-darwin`, `aarch64-apple-ios-sim`, or `aarch64-apple-ios --minos >= 17.0`; freestanding
    `*-none` targets bind the dump root to the selected ISA and require `--strict-unpriv`), `--minos <ver>`,
    `--sdk-version <ver>`, `--check-encoder`, `--jobs <1..16>` (default `8`), `--compiler <path>`,
    `--verbose`/`-v`, `--self-test` (`--selftest`).
- **`alien-air-eval`:**
  - **Source:** [`tools/xa_air_eval.aln`](../tools/xa_air_eval.aln)
  - **Purpose & Key Flags:** Portable AIR-H / AIR-L reference interpreter & fact checker: `--file <path>`, `--eval '<air-mod>'`, `--call <fn>` (default `xa_main`/`main`), `--args '(<arg> ...)'`, `--check-facts`, `--fuel <N>` (default `10000000`), `--expect-trap <KIND>`, `--self-test` (122 checks).
- **`alien-fuzz`:**
  - **Source:** [`tools/xa_fuzz.aln`](../tools/xa_fuzz.aln)
  - **Core Flags:** Pure differential fuzzer + IR verifier + AIR-eval + batch JIT + Lean 4 oracle: `--seed <N>` (default `1337`), `--count <K>` (default `25`, self-test `15`), `--jit-batch <N>` (default `60`, self-test `40`, `0` disables), `--jobs <1..16>` (default `6`), `--compiler`, `--eval`, `--air-eval <path>`, `--opt`, `--ir-verifier`, `--ir-verify`/`--no-ir-verify`, `--lean`, `--lean-bin`, `--lean-oracle`, `--keep-workspace` (also `ALIEN_FUZZ_KEEP_WORK=1`), `--self-test`.
  - **Opt-in Families:** `--family t18a` (random closed/open records, record/type patterns, typed matches across `-O1`/`-O2`/GC64K/AArch64/`alien-eval`; `--parse-only` skips compilation), `--family t21c` (linear length equations across all 6 vector families with literal length oracles), and `--family a64` (32/64-bit arithmetic and sign extension, large stack frames and encoding-limit immediates, IEEE-754 floats and FMA, pair spilling with `unwind-protect` MV GC64K and write barriers, bit-fields/rotates/div-mod, and vectors/strings/LOS across `alien-eval`, x86-64 `-O1`/`-O2`/GC64K, and AArch64 `-O1`/`-O2`/`-Os` at default and GC64K heaps).
- **`alien-test`:**
  - **Source:** [`tools/xa_self_test.aln`](../tools/xa_self_test.aln)
  - **Purpose & Key Flags:** 24-phase self-test harness: `--dir <D>`, `--compiler <P>`, `--eval <P>`, `--linker <P>`, `--cli <P>`, `--regress-dir <D>`, `--only <0..23>`, `--phases <LIST>`, `--jobs <1..16>`, `--work-dir <ABS>`.
- **`alien-run`:**
  - **Source:** [`tools/xa_run.aln`](../tools/xa_run.aln)
  - **Purpose & Key Flags:** Native executable script runner (`#!/usr/bin/env alien-run`, zero-fork `~11 ms`
    warm SHA-256 cache, `ALIEN_SCRIPT_PATH` injection, `ALIEN_SCRIPT_NO_CACHE=1` bypass, verbatim arg
    forwarding): `--lib-dir <dir>` (repeatable, same order and checks as `alien`), `--compiler <path>`,
    `--cli <path>`, `--cache-dir <dir>`, `--caps <list>`, `--check-contracts`, `--fast`, `--shake`,
    `--no-typecheck`, `--strict-types`, `--build-only`, `--no-cache`, `-O2`/`--O2`/`--o2`,
    `--gc-size <N>`/`--gc-thresh <N>`, `--self-test`, `-h`/`--help`.
- **`alien-runner`:**
  - **Source:** [`tools/xa_run_tests.aln`](../tools/xa_run_tests.aln)
  - **Purpose & Key Flags:** Native parallel test, web, examples, fuzz, and verify orchestrator: `[-j N\|--jobs N] [--gc-size <N>] [--gc-thresh <N>] [--fast\|--full] [deps\|test\|quick\|web\|examples\|verify\|all\|fuzz\|list-jobs\|summary-selftest]` (`--fast`/`--full` apply to `web`). Also runnable as [`./tools/xa_run_tests.aln`](../tools/xa_run_tests.aln) via `alien-run`.
- **`alien-mvc`:**
  - **Source:** [`tools/mvc/alien_mvc.aln`](../tools/mvc/alien_mvc.aln)
  - **Purpose & Key Flags:** Native AlienMVC project, scaffold, route, and migration CLI:
    `new <app> [--template mvc\|web-api] [--prod] [--dir <parent>]`,
    `gen scaffold\|model\|touch-schema <Model> field:type ... [--table-id <N>]`,
    `gen migration <name> [--version <N>]`, `gen openapi --file <meta.aln>`,
    `gen client --lang ts\|aln --file <meta.aln>` (both accept `--routes-from <app.aln>`, `--fn <name>`, and
    `--check <path>`), `routes --file <app.aln>`, `db:status --file <app.aln>`,
    `db:migrate --file <app.aln>`, `dev --file <app.aln> [--port 8080]`.
- **`alien-tv` (and `alien --verify-compile`):**
  - **Source:** [`tools/tv/alien_tv_driver.aln`](../tools/tv/alien_tv_driver.aln) (with [`tools/tv/tv_snap_conv.aln`](../tools/tv/tv_snap_conv.aln), [`tools/tv/tv_native_bind.aln`](../tools/tv/tv_native_bind.aln), [`tools/tv/tv_wasm_validate.aln`](../tools/tv/tv_wasm_validate.aln))
  - **Purpose & Key Flags:** Per-compile Lean 4.36.0 Translation Validation driver dispatched automatically by `build/alien --verify-compile`.
    - **Flags:** `--verify-compile`, `--file <src.aln>`, `--out-elf <path>` / `--bin <path>` (native
      executables) or `--out-obj <path.wasm|path.o>` (Wasm32 modules or native ELF64 `ET_REL` C-ABI object
      libraries with `--lib`), `--target x86_64-linux|aarch64-linux|wasm32|wasm32-unknown-unknown`,
      `-O1|-O2`, `--lib-dir <dir>` (repeatable), `--caps none`, `--strict-types`, `--lib` (Wasm32 `export-c`
      and native ELF64 `--lib --out-obj` C-ABI libraries on `x86_64-linux` / `aarch64-linux`),
      `--lib-prefix <ident>`, `--wasm-compact`, `--wasm-no-eh`, `--wasm-strip`, `--wasm-max-pages <N>`,
      `--wasm-stack-size <KiB>`, `--a64-lse`, `--a64-dotprod`, `--verify-compile-fn <name>` (repeatable root
      filter), `--verify-compile-stage 1|2|3|all` (diagnostic stages `!= all` never publish output;
      stage `2` is native-only, stage `3` is Wasm32-only), `--tv-emit-cert <dir>` (mode `0700` certificate
      bundle), `--tv-lean <path>`, `--tv-lean-sha256 <hex>`, `--tv-timeout <sec>` (default `60` s per step;
      raise e.g. `--tv-timeout 180` for large 300+ function modules), `--tv-no-cache`. Standalone diagnostic
      modes: `--check-tcb-closure`, `--print-tcb-closure`, `--check-wasm-bin <p.wasm>`,
      `--check-x64-bind <elf> <rt> <img> <data> <gas> <meta> <lmod> <hmod>`,
      `--check-obj-cert <obj.o> <cert-dir> [--integrity-only]`, `--check-witness <wit.sexp>`.
    - **Exit Codes:** `0` verified and atomically published (mode `0755` ELF, `0644` Wasm/object, `0700` cert dir); `1` verification or scope rejection (no artifact published); `2` CLI allowlist, duplicate flag, stage/target mismatch, or path/symlink collision error (no artifact published); `3` infrastructure error (missing/wrong-version Lean 4.36.0, missing GNU binutils on x86-64, timeout, or unsafe permissions; no artifact published).
    - **Prerequisites & Guarantee Boundaries:** Requires Lean 4.36.0 (resolved via `--tv-lean`, `TV_LEAN`,
      or safe non-`/tmp` `PATH`) and GNU binutils (`as`, `ld`, `objdump`) for x86-64; `make test-tv` also
      requires `qemu-aarch64` and `node`. Proves unconditional `RefinesModH2Mir` (x86-64 executables with
      independent GAS/ELF + static-data binding; AArch64 executables), unconditional
      `MirRefinesAirH_ElfCommitted` (native `--lib --out-obj` ELF64 `ET_REL` `.o` C-ABI libraries on x86-64
      and AArch64), and unconditional `WasmRefinesAirH` (Wasm32 decoded bytecode, verified stub bodies,
      verified export wrappers, and full Section 11 static transcript) for the direct-only v1 subset.
      See [Translation Validation](translation-validation.md) and
      [Translation Validation Design](designs/compiler/alien-tv-design.md).

### Packed ELF-to-MIR binding

`build/alien-ir-verify --strict-unpriv --verify-elf-mir <elf> --air-file <mir>` checks one nonempty `xa-air-mir-dump` under the strict MIR policy and binds it to one closed x86-64 file. The binding mode always applies `--strict-unpriv`, even if the flag is omitted.

- The `.text` payload is the complete function list in dump order. The canonical packed encoder uses an `_start` alias at the first instruction. No separately supplied startup code, runtime, or raw data directives are allowed.
- The `.data` payload consists only of the jump-table manifests in that same function order. Each ordered slot is an absolute 64-bit little-endian relocation to a verified local target. Every function entry must have a manifest field, even if empty.
- The verifier checks both `PT_LOAD` records and compares the entire image, including code, data, headers, and padding, with the trusted native encoder's output. `--compiler` selects that trusted encoder. There is no section or symbol table to trust, and an unresolved label is an error.

**MIR lowering & dump flags:**
- `--x64-edge-table` prints the verifier's x86-64 lowering edge table (runtime calls, jumps, and addresses per AIR-L op/terminator) and fails on malformed rows; `--image <exe>` also verifies a production executable's linked layout (code end, data offset, file/memory sizes with BSS, entry point).
- `--legacy-dump` is reserved for `-v1` fixtures (unused by gates). Both x86-64 (`xa-air-mir-dump-v2`) and AArch64 (`xa-air-a64-mir-dump-v2`) emit `-v2` MIR dumps with mandatory `(ev 1 ...)` evidence elements; [`tests/compiler/w13_x64_edge_table_test.aln`](../tests/compiler/w13_x64_edge_table_test.aln) verifies every `"rt_` literal in the x86-64 selectors against the table.

The profile caps ELF images at 16 MiB and requires printable ASCII for MIR string operands and manifest names. It does not accept ordinary runtime-linked `alien --bin` output. A successful match is a statement about the bytes read, not a SIP isolation certificate or authorization to execute the file in-process. The verifier does not load or run it.

From the repository root, run [`tests/os/run_os_sip_test.aln`](../tests/os/run_os_sip_test.aln) for the binding prerequisite gate. It rebuilds the tools and runs the binding and strict MIR regressions, without attempting SIP execution.

### Freestanding Wasm32 verification

`build/alien-ir-verify [--target wasm32-none] --strict-unpriv --verify-wasm-fs <file>` independently audits a Typed Alien-S `wasm32-none` relocatable `.o` or a linked `.wasm` ([`tools/ir_verify/xa_irv_wasm_fs.aln`](../tools/ir_verify/xa_irv_wasm_fs.aln)). `alien --alien-s --target wasm32-none --out-obj <o> --verify-ir` runs it on the staged object before atomic publication, forwarding `--allow-fp-simd` and the `--trap-mode extern`/`sym:NAME` trap import.

- **Decoding:** the Lean-extracted [`lib/checked_mods/wasm_checked.aln`](../lib/checked_mods/wasm_checked.aln) envelope validator
  checks the header, section ids and order, LEB128 sizes, and custom-section names; one `O(N)` inner decoder
  then walks Type, Import, Function, Table, Memory, Global, Export, Start, Element, Code, Data, and
  DataCount, every instruction of every body (MVP, sign-extension, saturating truncation, bulk memory,
  reference types, tail calls, SIMD128 against the exact Wasm 2.0 sub-opcode allowlist with every lane
  immediate range-checked, relaxed SIMD), and the `linking` v2 symbol table, `WASM_SEGMENT_INFO`,
  `reloc.CODE`/`reloc.DATA`, and `target_features` custom sections. Immediates that could desynchronize the
  decoder fail closed before it advances: `select t` needs exactly one Wasm 2.0 valtype, and `ref.null`
  accepts only the single-byte `funcref` (`0x70`) or `externref` (`0x6f`) heap types. Modules over 64 MiB
  are refused before they are read, every section and linking-subsection entry count (types, imports,
  functions, tables, memories, globals, exports, elements, code bodies, data segments, symbols, segment
  infos, relocations, and target features) is capped at 1,000,000 before its loop runs, a module may decode
  at most 2,000,000 instructions in total (so a 16 MiB `nop` bomb is rejected in about 0.2 s), function
  types are capped at 1000 parameters and 1000 results, and each function at 50,000 locals including its
  parameters. Every import, export, symbol, segment, and custom-section name is UTF-8 validated and kept in
  an injective printable spelling (bytes below `0x20` or at or above `0x7f`, and `\` itself, become `\xNN`),
  so names compare exactly as their raw bytes do and a crafted name can never inject a newline, a forged
  verdict line, or a terminal escape into diagnostics. Each name is capped at 100,000 bytes before
  diagnostic escaping (and before `xwf-name`'s own UTF-8 scan; custom-section names also pass through the
  linear zero-allocation envelope validator first), so a long control-byte name is rejected at once
  (`is N bytes (cap 100000)`) instead of expanding into a multi-gigabyte escaped copy.
- **Policy authority:** CLI flags only; module metadata never widens what is accepted.
  `--wasm-kind obj|linked` (default: `obj` for `*.o`) fixes the expected artifact kind,
  `--target wasm32-none` (alias `wasm32-unknown-none`) is optional, and `--arch`, `--file`, `--air-file`,
  `--verify-elf-mir`, `--self-test`, and `--wasm-fs-self-test` conflict with `--verify-wasm-fs`.
  `--allow-priv-isa` and `--allow-crc32` are rejected with `--target wasm32-none`, `--verify-wasm-fs`, or
  `--wasm-fs-self-test` before any mode runs.
- **Memory and atomics:** Memory is non-shared by default. `--allow-wasm-atomics` permits the supported
  `0xFE` atomic instructions, `+atomics`, and shared 32-bit memory (imported or defined) only with
  `flags == 3` and an explicit `min <= max <= 65536` pages. `flags == 2` (shared without a maximum)
  and shared tables are always rejected. The flag does not require shared memory.
  `wasm-ld --shared-memory` can synthesize a `start` section for `__wasm_init_memory` even for
  zero-initialized BSS. `--verify-wasm-fs --allow-wasm-atomics` still rejects every `start` section.
  The verified alternative is a stateless module with caller-owned shared buffers and no static data or BSS segments.
- **Imports:** typed infrastructure imports (one `env.__linear_memory`, or `env.memory` for linked modules,
  subject to the memory limits above,
  a single mutable `i32` `env.__stack_pointer` in relocatable objects only, since a linked module must
  define its own global-0 stack pointer and importing it is rejected, and one
  `env.__indirect_function_table` `funcref` only under `--allow-extern-c` or the narrow
  `--allow-const-ptr-table` opt-in, which admits exactly the compiler-emitted const-ptr-table machinery:
  the table import, one active Element segment at offset 1 over dedicated 8-byte `.rodata.ptrs.*` slots
  whose `reloc.DATA` entries are `R_WASM_TABLE_INDEX_I32` (`leaf-addr`) or `R_WASM_MEMORY_ADDR_I32`
  (`static-addr`/`const-addr`), and a table minimum covering every item) are separate from foreign
  function imports, which must match `--allow-extern-c <[mod.]sym:params->results,...>` by module, name,
  kind, and full signature, compared structurally (e.g. `puts:i32->i32,f:()->()`; scalar `i32|i64|f32|f64`
  only, no whitespace, balanced optional parentheses per side; `none` grants the capability with an empty
  allowlist and an empty value is rejected). An undefined linking symbol with an explicit name must name its
  import exactly, and undefined data symbols are always rejected (`--allow-extern-c` allowlists function
  imports only, so it never authorizes external data). `--wasm-trap-import <sym>` admits the non-returning
  `()->()` trap handler, callable only as `call <sym>; unreachable` (after the frame restore inside a
  committed frame, matching `--trap-mode extern|sym:NAME` output) and never exported, placed in a table,
  taken by `ref.func`, or relocated as a table index. Under `--max-stack-bytes` every call of an imported
  trap handler is an opaque call edge (see the stack certificate below).
- **Body and table rules:** `call_indirect`, `return_call_indirect`, `ref.*`, `table.get`, and `table.size`
  need `--allow-extern-c`; `table.set`, `table.grow`, `table.fill`, `table.copy`, `table.init`, and
  `elem.drop` are always rejected, as are exported tables, `start` functions, `WASM_INIT_FUNCS`,
  64-bit memories, a second memory or table, and exception handling. Element segments require
  `--allow-extern-c` or `--allow-const-ptr-table`; the latter still refuses `call_indirect`,
  `return_call_indirect`, `table.get`, and `ref.*`, plus any passive/declarative or second Element segment,
  an offset other than 1, a table minimum below 1 plus the total item count (`ref.null` included), or a
  table import with no Element/`reloc.DATA` entries. A table section additionally needs a linked module
  and `--allow-extern-c` or `--allow-const-ptr-table` (objects import `env.__indirect_function_table`; a pure-Alien
  linked table keeps the single active Elem at offset 1, linked with `--no-gc-sections` so the table survives
  without a C driver). `memory.init` and `data.drop` are rejected in relocatable
  objects, since `wasm-ld` cannot relocate their data segment indices, and allowed only in linked modules,
  where the indices are final and checked against DataCount. `memory.grow` needs `--allow-wasm-grow`,
  FP/SIMD opcodes and valtypes, `i32.popcnt`, and `i64.popcnt` need `--allow-fp-simd`, relaxed SIMD also
  needs `--wasm-feature relaxed-simd`, and mutable globals, exported mutable globals, non-stack-pointer
  `global.set`, and object data segments not named `.rodata.*` need `--allow-static-mut` (which admits only
  `.data.*`, `.bss.*`, and `.alien.*` segments besides `.rodata.*`). In a linked module the global-0 stack
  pointer must start at a non-negative 16-byte-aligned `i32.const`, any other mutable `i32` global requires
  global 0 to be that stack pointer, and the stack-pointer global is never exported, even with
  `--allow-static-mut`.
- **Stack-pointer discipline:** each function may read `env.__stack_pointer` once, in its entry
  straight-line region, as a committed prologue (`SP - F` into a never-rewritten local and `global.set` of
  that same stack-pointer global, or the over-aligned `old_sp` save with `(old_sp - F) & -A`, where the mask
  must be exactly `i32.const -32` or `-64`) or a call-free leaf frame, with `F` a positive multiple of 16 so
  the `A - 16` padding charge is exact. Every other `global.set` must restore exactly that frame (`L + F` or
  `old_sp`) and leave the function at once; every `return`, every trap-handler call, every reachable
  `unreachable` (structured reachability: code after `br`, `br_table`, `return`, a tail call, `unreachable`,
  or a trap-handler call is dead until an `else` or a block end reached by fall-through or a live branch),
  and the final fall-through must follow a restore; tail calls and branches to the function label inside a
  committed frame are rejected. No relocation may rewrite a prologue or epilogue `i32.const` immediate.
  When `wasm-ld` resolves a `--trap-mode sym:NAME` import to a definition, `call f; unreachable` for a
  defined `()->()` function `f` is accepted directly after the restore of a committed frame (never without
  it) and inside an uncommitted leaf frame, which is dead once the call is entered; any other defined call,
  including a tail call, still makes an uncommitted leaf frame live across calls, and `f` stays an audited
  direct call edge whose frame `--max-stack-bytes` charges.
- **Call graph and stack certificate:** an `O(V + E)` iterative Tarjan pass rejects every direct recursion
  SCC by default (`--max-recursion-depth` remains unsupported and fails closed). With
  `--allow-bounded-recursion`, [`tools/ir_verify/xa_irv_wasm_fs_br.aln`](../tools/ir_verify/xa_irv_wasm_fs_br.aln)
  independently verifies in `O(V + E + N)` that every cyclic SCC member is non-exported (`BINDING_LOCAL`),
  never escapes via table or `ref.func`, contains no indirect or foreign-import calls, dominates every
  recursive call with an unsigned `i64` depth guard (`1 <= N <= 64`), passes exact `depth + 1` on recursive
  edges and literal `0` on single-entry external edges, unwinds `$__stack_pointer` cleanly on every return and
  trap path (`sp-unwind`), stays within worst-case activation depth `4096`, and satisfies
  `(N + 2) * max_scc_frame + downstream <= --max-stack-bytes` (default `65536`). With `--max-stack-bytes <B>`
  the worst-case linear shadow-stack use over the condensed call graph, including over-alignment padding `A - 16`,
  must fit `B`; foreign-import, indirect-call, and imported `--wasm-trap-import` handler edges are opaque and
  rejected inside that budget graph (`opaque call edge`). An imported trap handler runs on top of every caller
  frame still committed on the shadow stack and its own shadow-stack use is unknown, so any imported trap-handler
  call fails `--max-stack-bytes` closed while the same module still passes without a budget (`--trap-mode inline`
  keeps the certificate); a trap handler defined inside a linked module is an ordinary direct call edge whose
  frame is charged.
- **Relocations:** `O(R + S)` hash-indexed checks bind every relocation to a decoded 5-byte padded immediate
  of the matching kind (`R_WASM_FUNCTION_INDEX_LEB`, `R_WASM_GLOBAL_INDEX_LEB`,
  `R_WASM_MEMORY_ADDR_LEB`/`R_WASM_MEMORY_ADDR_SLEB` in code only, `R_WASM_TYPE_INDEX_LEB`,
  `R_WASM_TABLE_NUMBER_LEB`, `R_WASM_TABLE_INDEX_SLEB`) or to a 4-byte field inside a data segment
  (`R_WASM_MEMORY_ADDR_I32`, `R_WASM_TABLE_INDEX_I32`), in strictly increasing order with matching symbol
  kinds, encoded indices, and non-negative addends within the data symbol (the addend sign is checked first,
  for every data relocation); every call, global, type (including the type index of a `block`, `loop`, or
  `if` block type), and table immediate of an object must be relocated, while linked modules keep unpadded
  type indices. The one exception is the MVP `call_indirect` reserved table byte, exactly one `0x00` byte in
  an object that doesn't use `reference-types`, because older producers emit no table relocation for it. A
  padded encoding, a `+reference-types` object, the `call_indirect` type index, and every other table
  immediate still need their relocation. A `BINDING_WEAK` symbol passes only when it's a defined function
  that `--allow-weak` names exactly, nothing in the object calls it or takes its address, and no stack or
  recursion certificate applies; weak imports could resolve to null and never pass, and neither do reserved
  binding or visibility values, whatever the allowlist says. No symbol may be `WASM_SYM_EXPORTED`, defined
  data symbols must be `BINDING_LOCAL` or
  `VISIBILITY_HIDDEN`, `WASM_SEGMENT_INFO` flags must be 0 (no TLS or `WASM_SEG_FLAG_STRINGS`), and
  `WASM_SEGMENT_INFO` / `WASM_SYMBOL_TABLE` may appear only once.
- **Static-data bounds and `.rodata` writes:** an `O(N)` abstract operand-stack pass replays every
  instruction with its exact Wasm arity (calls and block types read their signatures, block parameters stay
  in place and are restored for the `else` arm, `local.tee` keeps its value, and stack-polymorphic exits cut
  to the frame base), so each `i32.const` is bound to the instruction that pops it, however the operands
  above it are computed (`i32.add`, `i64.extend_i32_u`, loads, `nop`, `local.tee`, nested blocks).
  Each tracked value carries a merged provenance: the set of relocated `i32.const` addresses it may come from
  (at most 16, failing closed beyond) and the range of every constant merged into it. An `i32.const` counts as an
  address only when `reloc.CODE` relocates it: a plain integer of `2^27` and up also takes five bytes, but any number
  of those may merge. `select` merges its
  two value operands; `br`, `br_if`, and `br_table` merge the values they carry into the target block or
  `if` result, `end` merges those with the fall-through results (and, for an `if` without `else`, the
  parameters its implicit else arm passes through), and a tracked value carried into loop parameters by a
  back-edge is rejected because loop iterations are not replayed. Merging is charged to a 4,000,000-step
  module budget. When a value is popped as the address operand of a load or store, every relocated origin
  must satisfy `addend + memarg_offset + width <= size`; when it is popped as the address of any store,
  `memory.fill`, or the destination of `memory.copy` or `memory.init`, no relocated origin may target
  `.rodata.*`, even with `--allow-static-mut`. A relocated memarg offset (`R_WASM_MEMORY_ADDR_LEB`) whose
  address operand is tracked must have no relocated origin (an access whose base and memarg offset are both
  relocated is rejected), and every constant origin `K` must satisfy `K >= 0` and
  `K + addend + width <= size` (an untracked address checks `addend + width <= size`). Provenance also
  propagates across arithmetic, bitwise, conversion, and SIMD operations (including `v128.load*_lane`),
  `local.set`/`local.tee`/`local.get`, non-SP globals (including per-global parameter summaries), per-loop
  local/global back-edge fixpoints, `memory.copy` source and destination, direct/indirect/foreign calls
  (ordered bottom-up over the direct call graph, with exact parameter sets above arity 60), and pre-collected
  `reloc.CODE` offsets for reverse-order double-relocation detection; only an address stored into untyped
  linear memory and reloaded later is outside what this abstract stack pass tracks.
- **Tests:** `alien-ir-verify --wasm-fs-self-test` (also part of `--self-test`) and [`tests/multi_target/freestanding/alien_s_wasm_verifier_test.aln`](../tests/multi_target/freestanding/alien_s_wasm_verifier_test.aln). Operand-stack typing is left to the engine's own validator (the arity pass above only tracks values, it does not type-check), and a linked module's data segments carry no names, so their static-data policy is audited on the input objects.

### Executable Alien Scripts (`build/alien-run`)

Alien's source reader skips a leading `#!` shebang on line 0, enabling directly executable scripts (`#!/usr/bin/env alien-run`) backed by a verified binary cache (`~11 ms` zero-fork warm cache hit):

```bash
# Run directly with shebang (or invoke via build/alien-run)
PATH="$PWD/build:$PATH" ./tools/scripts/render-src.aln --force -j 8
PATH="$PWD/build:$PATH" ./tools/scripts/sync-doc-links.aln --check
build/alien-run --caps none --check-contracts my_script.aln arg1 arg2

# Compile/fetch cached ELF binary path only, or bypass cache / offline typechecking
build/alien-run -O2 --shake --build-only my_script.aln
build/alien-run --no-cache --fast --no-typecheck my_script.aln --dry-run

# Built-in self-test suite
build/alien-run --self-test
```

- **Caching & environment**:
  - Hashes the script, transitively imported modules (auto-detecting `<repo>/lib`), compile flags (`-O2`, `--caps`, `--check-contracts`, `--shake`, `--fast`, `--no-typecheck`, `--strict-types`, giving distinct `tc`/`no-tc`/`strict` cache keys), and the compiler and CLI fingerprints into a mode-`0700` user-owned `--cache-dir` (`$ALIEN_SCRIPT_CACHE`, else `<repo>/.build_cache/scripts`, else `${TMPDIR:-/tmp}/alien-script-cache-<uid>`).
  - `ALIEN_SCRIPT_NO_CACHE=1` or `--no-cache` bypasses the script cache (unless `--build-only` is passed); `NO_CACHE=1` does not, since that variable only covers the Makefile and derived caches when you invoke `alien-run` directly. Warm hits reuse the ELF and inject canonical `ALIEN_SCRIPT_PATH`.
  - By default both fingerprints are local: each tool's canonical path with its full kernel stamp (device, inode, size, mtime and ctime, and mode). Identical launcher or wrapper bytes in two directories therefore stay apart, and so does a tool folder replaced in place at the same path with its mtime put back, because the inode and ctime still move. `ALIEN_CACHE_PORTABLE=1` is the opt-in for callers that own the tools, such as CI workflows that unpack known standalone Alien tools before restoring a cross-runner cache: the key then holds the compiler and CLI SHA-256 digests and nothing about where they sit, while one changed compiler, CLI or source byte still misses at once. Setting the variable states that the configured tools do not invoke binaries or configs beside them. `alien-run` never guesses that from binary bytes, and any other value stays local.
  - Local memos let a warm hit derive either key in process. A default run records a tool's full kernel stamp without reading the tool, and a portable run records its digest beside that stamp, hashing through one descriptor whose `fstat` must match the recorded inode. One stat call then verifies the tools, memos, owner sentinel and entry together, so warm hits stay at a few milliseconds instead of hashing tens of megabytes. A sentinel restored from another uid is repaired before anything is written. A tool that can't be read, such as an execute-only compiler, returns both tools to the local key, which gives one entry per script and tool state and never prunes a program `--build-only` just handed back.
- **Entrypoint & source consistency**:
  - Scripts must define an exported `(def xa-cli-main () ...)` (defining `main`, `def-`/`defun-local`, module-scoped `xa-cli-main`, or omitting it from `(export ...)` fails with exit `1`).
  - Edits during compilation trigger a re-hash/recompile, and the compiler reads a private staged snapshot of the exact hashed bytes so symlink retargets or concurrent files cannot poison a cache key.
- **Capabilities & flags**:
  - `--caps <list>` accepts `none`, `all`, `*`, or a comma list of `io,fs-ro,fs-rw,fs,net,exec,actors,jit,try`.
  - `--gc-size <N>` / `--gc-thresh <N>` before `<script.aln>` tune `alien-run` itself, while after `<script.aln>` they tune the script; all args after `<script.aln>` (or `--`) forward verbatim to [`(def xa-cli-main () ...)`](../tools/xa_run.aln#L4).
- See [`lib/SCRIPTING.md`](../lib/SCRIPTING.md) for the complete `alien-run` guide and opt-in [`lib/`](../lib/) scripting modules ([`{str,sjson,cli,sh,bench,testkit,san_probe,devtools.prof}`](api-reference.md#scripting-extensions)).
### AlienOS Release Tool (`build/alien-pkg` / `tools/scripts/alien-pkg.aln`)

`build/alien-pkg` (built by `make build/alien-pkg` or `make tools` from
[`tools/scripts/alien-pkg.aln`](../tools/scripts/alien-pkg.aln)) builds and checks AlienOS boot-pkg
artifacts ([AlienOS Boot, Packages & Keystore Design](designs/os/alien-os-boot-pkg-keystore-design.md)
Sections 4, 5 and 9.1, Appendix B) over the shared codecs, so its envelope, signature and CID checks are the
boot path's own; `verify` is codec-level slot verification and does not cover executable image admission or
the kernel's companion-policy bindings (`AOSP1`, `AOSN1`, `AOSD1`, `AOSH1`):

```bash
./build/alien-pkg anchors --epoch 1 --device-class 1 --thr 1,1,1,1 --pin <aosbs1> --key demo:1 --key demo:2 --key demo:3 --key demo:4 --out aost1.bin
./build/alien-pkg build --spec files.spec --out files.bundle
./build/alien-pkg release --spec release.spec --out slot.bin --first-release --history-out releases.txt
./build/alien-pkg release --spec next.spec --out slot2.bin --history releases.txt --history-out releases2.txt
./build/alien-pkg verify --slot slot.bin --anchors aost1.bin --partition-size 1048576 --tier 1 --stage1-version 1 --svn-bound 4294967295
./build/alien-pkg inspect slot.bin
```

- **Subcommands**:
  - `anchors` writes a validated `AOST1` set; `build` compiles a manifest spec into `SysBundle`; `sign` writes a `SIG-HYBRID-1` SigBlock; `inspect` decodes `AOST1`/`AOSU1`/`AOSA1`/`AOSI1`, slot images, bundles, and post-v1 `AOSPR1`/`AOSUPD1`/`AOSUF1`/`AOSKW1` artifacts by magic (within 1 MiB or `--partition-size`, clamped to `BPK-STR-CAP`; post-v1 helpers live in [`tools/scripts/alien_pkg_m5.aln`](../tools/scripts/alien_pkg_m5.aln)).
  - `verify` checks a slot image against anchors and device facts (partition size, tier/chunk size, Stage 1 version, svn bound, floor, epoch budget, `--lineage`, `--rotation`, `--recovery-slots`) in Section 4.4 order, including roots 3 and 10, committed rotations (`trust_pkg_digest`), tier masks, and CIDs.
  - `release` reads inputs once (pre-open `S_IFREG` check + `O_NONBLOCK`/`O_NOCTTY` open + kernel
    `AT_EMPTY_PATH` `S_IFREG` check), recomputes bundles and blobs, validates `AOSI1` and companion
    `AOSP1`/`AOSN1`/`AOSH1`/`AOSD1` policies (including `dom=2` trust, V6 trust agreement, pre-mount
    closure, `dom=17` decoder binding, and 1-to-1 FS/Net/UI projections), checks release history, runs full
    `verify` on the finished slot, and always acquires `<out>.lck` (plus ordered `<ho>.lck` when
    `--history-out` is set) so slot-only and `--history-out` invocations targeting the same `--out`
    serialize cleanly: `--history-out` stages both slot and history before linking history with no-clobber
    `ln -T` and committing the slot via `sys-rename` (reporting complete vs incomplete inode-checked
    rollback on failure; a dedicated private directory isolates from uncooperative concurrent writers, while
    process interruption strictly between `link` and `rename` or power loss without filesystem `fsync`
    across distinct filesystems can still leave history and slot diverged).
  - Optional companion and board keys: `aosp1_profile`/`aosp1_file`, `aosn1_file`, `aosh1_file`, `aosd1_file`, `ui_tier` (`0|1`), `ui_refresh_hz` (`1..1000`), `ui_takeover_credits` (`0..2`), `ui_resident_max` (`1..2^52-1`), `net_prereqs_ok` (`0|1`), `arch_abi` (`1|2`), `ram_base`, and `ram_len`.
  - `--strict-runtime` additionally enforces native ELF64 admission on `kernel` and `init` (plus exact ELF/MIR parity) and requires real companion inputs for non-zero policy digests (`aosp1_file` or `aosp1_profile` for `aosp1`, anchor-pin verification for `aosbs1`, and `aosn1_file`/`aosh1_file`/`aosd1_file` for non-zero `aosn1`/`aosh1`/`aosd1`).
  - **Post-v1 subcommands** ([Post-v1 Spec](designs/os/alien-os-boot-pkg-postv1-design.md), Sections 2-3):
    - `install-verify` verifies a dynamic `.aosa` (`--aosa`, `--store-sig`, `--anchors`, manifest-driven `--pub-sig`/`--pub-key`/`--pub-thr` required iff `sig_policy=3`, and either `--entry`/`--resource` for full payload CID+size verification or explicit `--manifest-only`) auth-before-parse through `lib/os/boot_mods/boot_sig.aln` and [`lib/os/pkg_install.aln`](../lib/os/pkg_install.aln) across full up-to-32-anchor `AOST1` sets (including >16 STORE anchors), refusing `ipc`/`ks`/`ui` requests.
    - `rotate-pub` emits and self-verifies a tri-signed `AOSPR1` publisher key-rotation bundle
      (`<out>.aospr1` + `.{old,new,store}.sig`) from `--app-id`, `--rot-seq`, `--device-class`, `--lineage`
      (non-zero), `--old-key`/`--old-thr`, `--new-key`/`--new-thr`, `--store-key`, and `--out`, refusing
      pre-existing destination paths, identity rotations, duplicate keys or component public keys,
      STORE/publisher component-key reuse, and output/key path collisions, serializing cooperating
      invocations under `<out>.lck` via exact-destination no-clobber `ln -T` (rejecting files, directories,
      and symlinks to directories with `EEXIST`) with `(st_dev, st_ino)`-checked best-effort non-recursive
      rollback (callers sharing an output directory with uncooperative concurrent writers should publish
      into a dedicated private directory, since POSIX provides no atomic compare-and-unlink syscall).
    - `ota-stage` is an offline host preflight validator for `AOSUPD1` containers (`--ota`, `--anchors`, `--device-class` bound to `AOST1`, `--tier`, `--stage1-version`, `--svn-floor`, `--rec-floor`, `--max-svn`, `--run-seq`, `--run-svn`, `--run-schema`, `--aosh1`, optional `--retained-rec-svn`) via [`lib/os/boot_mods/boot_ops_v2.aln`](../lib/os/boot_mods/boot_ops_v2.aln) (sets `net_prereqs_ok=true`; on-device AlienNet certification and retained-recovery provenance are enforced at runtime).
    - `board-qual` evaluates all 25 fields of a Section 11.1 `BoardQualReport` from `--spec <file>` (`qual_mode fixture|physical`, watchdog/memory/TPM-NV/reset/MOR/CRB/NOR/VB gates) via `lib/os/boot_mods/boot_ops_v2.aln` with zero aliased or hardcoded fields.
    - `sign` also accepts post-v1 signature kinds `4` (`APP-STORE`), `5` (`APP-PUB`), and `10` (`PUB-ROT`).
  - Unknown/repeated options (other than repeatable `--key`, `--pub-key`, `--entry`, `--resource`, `--old-key`, `--new-key`, and `--store-key`), unknown/unsupported spec keys (`net`, `ui`, `ks` in `build`), or out-of-range fields (including optional board keys) fail before reading payload files. Exit status: `0` ok, `1` refused, `2` usage.
- **Keys**: `demo:1..8` are public test seeds (never for devices): `1..4` are the Appendix C anchors and `5..8` a second set for rotations to distinct keys; otherwise a key file holds two hex lines, the Ed25519 seed and the ML-DSA-65 seed. Signatures are deterministic.
- **Device facts**:
  - Uncommitted rotations require `--lineage` (Stage 1 `lineage_id`), profiles without `--rotation` (or spec `rotation 0`) accept only the embedded epoch-1 anchors, and recovery releases carry no device-store binding.
  - History rows are `kind class schema_epoch release_seq aosu1 spaces`; `--history` requires an earlier matching row, while `--first-release` starts a new kind/class lineage.
- **Tests**: `make verify-alienboot` runs [`tests/os/boot/run_os_bpk_codec_test.aln`](../tests/os/boot/run_os_bpk_codec_test.aln) and [`tests/os/boot/run_os_init_test.aln`](../tests/os/boot/run_os_init_test.aln), which exercise the tool end to end including companion policy files and `--strict-runtime`.

### Alien-ML Serving Launcher (`tools/scripts/alien-ml-serve.aln`)

[`tools/scripts/alien-ml-serve.aln`](../tools/scripts/alien-ml-serve.aln) is a one-command OpenAI serving launcher built on [`lib/ml/serve_mods/model_detect.aln`](../lib/ml/serve_mods/model_detect.aln). It detects the architecture, quantization, shard set, weight size, TP degree and engine of a model directory, prints a startup plan with the exact launch line, and serves the 4-GPU TP4 engines (`tp4-awq`, `tp4-qwen3`) through [`lib/ml/models_mods/tp4_oai_server.aln`](../lib/ml/models_mods/tp4_oai_server.aln):

```bash
./tools/scripts/alien-ml-serve.aln --model /path/to/llama3_3_70b_awq_int4 --vram-gb 24 --plan-only
./tools/scripts/alien-ml-serve.aln --model /path/to/qwen3_235b_a22b_gptq_int4 --plan-only --json
./tools/scripts/alien-ml-serve.aln --model /path/to/llama3_3_70b_awq_int4 --vram-gb 24 --port 8080
```

- **Flags:** `--model <dir>` (required), `--vram-gb N` (per-GPU VRAM for the TP recommendation, default
  `80`), `--port P` (`1..65535`, default `8080`), `--plan-only`, `--json`, `--help`, the serving knobs
  `--max-seqs`, `--max-ctx`, `--nblocks`, `--tmax` (a supported token bucket), `--rt-bin`, `--ready-file`,
  `--stop-file`, `--alien-bin` (default `build/alien`), and the adaptive decode-headroom ITL-guard flags
  `--itl-target-ms F` (explicit ms ceiling, default `0`; when `> 0`, enforces an always-on mixed-step cap
  from step 1 whenever live requests `>= --itl-min-conc`), `--itl-ratio F` (`0` or `>= 1.0`, default `1.55`
  times pure-decode EMA calibrated at `n-dec >= --itl-min-conc` with `[0.75x, 1.25x]` outlier clamping and
  `0.25` up / `0.15` down smoothing; activates during idle-wake burst prefill-drain periods and clears as
  soon as the burst prefill backlog drains or the server returns to idle, leaving idle-to-steady and
  low-concurrency traffic unchanged while trading higher burst TTFT / lower burst prefill rate for lower
  mixed-step tail ITL while a burst backlog is draining, including overlapping arrivals or sustained
  overload; probe-up backoff with decaying probation is an O(1) adaptive heuristic rather than a hard formal
  p99 guarantee under arbitrary clustered or token-weighted step distributions), `--init-mix-budget N`
  (`0..2048`, default `64`), `--wave-thresh N` (`0..1048576`, default `2 * tmax`), `--max-wave-steps N`
  (`0..64`, default `4`), `--itl-min-conc N` (`1..256`, default `16`), and `--no-itl-guard` (disables
  adaptive control and idle-wake wave, overriding all `ALIEN_TP4_*` ITL-guard env vars including
  `ALIEN_TP4_ITL_MIN_CONC`).
- **ITL-Guard Environment Overrides & Precedence:** `ml.tp4_oai_server` also honors
  `ALIEN_TP4_ITL_TARGET_MS`, `ALIEN_TP4_ITL_RATIO`, `ALIEN_TP4_INIT_MIX_BUDGET`, `ALIEN_TP4_WAVE_THRESH`,
  `ALIEN_TP4_MAX_WAVE_STEPS`, and `ALIEN_TP4_ITL_MIN_CONC` with strict precedence: **explicit CLI flags
  (`--no-itl-guard`, `--itl-*`) > `ALIEN_TP4_*` environment variables > built-in defaults**. Setting
  `ALIEN_TP4_ITL_TARGET_MS=0 ALIEN_TP4_ITL_RATIO=0` or passing `--no-itl-guard` restores fixed `mix-budget`
  scheduling.
- **Plan:** `--plan-only` never touches a GPU or daemon. The launch line is POSIX-shell quoted and, for `tp4-*` engines, carries `ALIEN_ML_SHM=0 CUDA_VISIBLE_DEVICES=0,1,2,3`. The `235B` MoE engine defaults to `fcfs` prefill with a `192` mix budget, and AWQ to `aged-srpf` with `128`.
- **Live launch:** runs only for `tp4-*` engines and only from the repo root (`lib/`, the `alien` compiler and the script must resolve). Because the HTTP server needs the ACR runtime, the launcher compiles an ACR build of itself (`build/alien --acr -O2`) into a temp directory and re-runs it with `ALIEN_ML_SHM=0` and `CUDA_VISIBLE_DEVICES=0,1,2,3` (unless already set), streaming its output.
- **Relationship to `build/alien-serve`:** `make alien-serve` builds the separate single-GPU Llama server from [`tools/ml/alien_serve.aln`](../tools/ml/alien_serve.aln). Plans for the `llama3-serve` engine print a `make alien-serve && build/alien-serve --call main -- --ckpt-dir ...` launch line; other engines are plan only.
- **Exit status:** `0` for a printed plan, `--help`, or a server that shut down cleanly; `1` for invalid or flag-shaped arguments, any `model_detect` error, an engine without a launcher, a launch outside the repo root, or a failed ACR build.
- **Tests:** [`tests/ml/llm/multi_gpu/m15_tp4_serve_ux_preempt_test.aln`](../tests/ml/llm/multi_gpu/m15_tp4_serve_ux_preempt_test.aln) (run by `tests/ml/run_ml_tests.aln`) checks plans over mock model directories, every fail-closed path, and a live 70B launch on 4 GPUs.

### Parallel Subsystem Test Targets & Fast/Full Tiers

All major subsystem and formal-verification runners support parallel execution and fast/full optimization tiers:

- **`make test-lib` / `make test-lib-fast`:**
  - **Runner / Behavior:** `tests/run_pkg_test.aln` (144 library suites including `audio_rt`; long suites such as `deflate` are cut into `deflate_a` and `deflate_b`, and the suite name runs both; `--fast` runs `-O2` + `-O2 GC64K` and omits `-O1` & QEMU `aarch64`)
  - **Parallelism & Tier Knobs:** `PKG_TEST_JOBS=16`, `PKG_TEST_FAST=1`, `PKG_TEST_ARGS='--fast\|--full --jobs N'`
- **`make test-mvc` / `make test-mvc-fast`:**
  - **Runner / Behavior:** `tests/mvc/run_mvc_tests.aln` (parallel pure/negative/wasm32/ACR/AlienPic suites; `--fast` omits `-O1` duplicates, QEMU, and slow CLI scaffold)
  - **Parallelism & Tier Knobs:** `MVC_TEST_JOBS=16`, `MVC_TEST_ARGS='--fast\|--full --jobs N'`
- **`make test-db`:**
  - **Runner / Behavior:** `tests/db/run_all_db_tests.aln` (parallel fail-closed runner over every suite in `tests/db/` and its subject folders)
  - **Parallelism & Tier Knobs:** `DB_TEST_JOBS=16` (`--jobs N`, `--filter SUBSTR`)
- **`make test-db-mobile`:**
  - **Runner / Behavior:** [`tests/db_mobile/run_db_mobile_tests.aln`](../tests/db_mobile/run_db_mobile_tests.aln) over [`tools/scripts/suite_runner.aln`](../tools/scripts/suite_runner.aln): runs every `*_test.aln` in `tests/db_mobile/` and its folders in parallel temp dirs (`--caps none --strict-types -O2` for pure suites, `build/alien-run` for scripts), then re-runs pure suites as `wasm32-wasi` under Node `>= 20` (`[SKIP]` if Node or trusted `timeout` is absent); part of `make check`.
  - **Parallelism & Tier Knobs:** `DB_MOBILE_TEST_JOBS=8` (`1..16`), plus direct `--filter SUBSTR` and `--no-wasm` (skips wasm32 pass and Node fixtures with `[SKIP]`).
- **`make test-audio-rt`:**
  - **Runner / Behavior:** `tests/audio_rt/run_audio_rt_tests.aln` (fail-closed runner over the `audio_rt` suites listed in its manifest: pure suites run in parallel with `--caps none --strict-types -O2`, effectful toolchain audit/oracle suites run with `-O2`, plus the Lean gate of `make verify-audio-rt`, skipped with a `[SKIP]` line when `lean` is missing)
  - **Parallelism & Tier Knobs:** `AUDIO_RT_TEST_JOBS=4` (`--jobs N` in 1..16, `--filter SUBSTR`, `--lean-only`, `--require-lean`)
- **`make test-game` / `make verify-game` / `make games-site`:**
  - **Runner / Behavior:** [`tests/game/run_game_tests.aln`](../tests/game/run_game_tests.aln) runs pure
    `--caps none --strict-types -O2` AlienGames SDK, schema-hash drift, *Saucer Breaker*, *Nebula Drop*,
    *Swarm of Gliese*, *Kepler Dash*, `AGMP` live mutator, Ed25519 signed `AGMP1` remote stream, and native
    serve-loop host suites (`tests/game/*.aln`), builds the zero-server Wasm32 showcase static site
    ([`tools/scripts/build-games-site.aln`](../tools/scripts/build-games-site.aln) -> `build/games-site/`),
    and executes pure-Alien headless Wasm32 E2E tests
    ([`tests/game/test_games_wasm_e2e.aln`](../tests/game/test_games_wasm_e2e.aln)) under Node, and checks the
    [benchmark runners](../bench/games/README.md) with stand-in tools, planted faults and live runs
    ([`tests/game/test_games_bench_runner.aln`](../tests/game/test_games_bench_runner.aln),
    [`tests/game/bench_g4_test.aln`](../tests/game/bench_g4_test.aln),
    [`tests/game/bench_w4_test.aln`](../tests/game/bench_w4_test.aln));
    `make verify-game` runs
    [`bench/verify/game/check-game-extraction.aln`](../bench/verify/game/check-game-extraction.aln) (fresh
    `alien-lean` extraction check + 21 Lean 4 theorems over
    `lib/game/{core_step,agin_frame,agdl_frame,agst_frame,agmp_guard}.aln`, `0 sorry` (zero skipped proof
    steps inside Lean), standard axioms only).
  - **Parallelism & Tier Knobs:** `make games-site` builds `build/games-site/` directly for local preview or static Pages deployment; companion scripts [`tools/scripts/alien-games.aln`](../tools/scripts/alien-games.aln) and [`tools/scripts/games/emit-game-sfx.aln`](../tools/scripts/games/emit-game-sfx.aln) provide CLI packaging and Wasm SFX generation.
- **`make test-dw`:**
  - **Runner / Behavior:** `tests/run_pkg_test.aln dw` (AlienDW warehouse + loopback `dw.dist_net` suite), its seven sub-suites in parallel, then the open-format interop test
  - **Parallelism & Tier Knobs:** `DW_TEST_JOBS=4` (`1..64`; `1` runs the sub-suites serially), `PKG_TEST_FAST=1`. The target sets `PKG_TEST_SECTION_TIMEOUT=2400`, the limit in seconds for each sub-suite of a parallel run; the runner accepts `1..3600` and uses its default of `1500`, as `make test-lib` does, when the variable is unset or invalid.
- **`make test-dw-stream`:**
  - **Runner / Behavior:** [Native ALDW streaming C ABI](dw.md#live-aldw-batch-streaming): CPU validation and live CUDA parity and throughput on supported devices
  - **Parallelism & Tier Knobs:** `CC`
- **`make test-touch`:**
  - **Runner / Behavior:** `tests/touch/run_touch_tests.aln` (consolidated mobile VM/AOT/Wasm32/MVC suite) plus `make test-touch-kit`
  - **Host sources:** [`tests/touch/host_sources_test.aln`](../tests/touch/host_sources_test.aln) compiles the Swift, Kotlin and Java
    files under `ext` and `examples`, one module at a time. A new file must be added to its list. Java and Kotlin see
    `android-35/android.jar` in `$ANDROID_HOME`, or stubs without it. Compose is always a stub, Swift branches for Darwin are
    only parsed, and so are the three files that need UIKit or SwiftUI; `--apple` type-checks those on macOS.
    `--apple` then compiles the Swift that is generated for the example apps, links their ejected projects for the simulator
    and builds them as Swift packages ([`tests/touch/aot/generated_swift_test.aln`](../tests/touch/aot/generated_swift_test.aln)).
    It demands a Mac with Xcode 16 or later, its SDKs for the iOS Simulator and macOS, and `timeout` or `gtimeout`: anything
    missing is a failure. Without `--apple`, the generated Swift is compiled where these are found and is a `[SKIP]` elsewhere.
  - **Parallelism & Tier Knobs:** `ALIEN_REQUIRE_HOST_COMPILERS=1` fails on a missing `javac`, `kotlinc` or its Compose plugin,
    `swiftc`, timer or `android.jar` instead of skipping (CI), and on a Mac on what the generated Swift needs
- **`make test-touch-kit`:**
  - **Runner / Behavior:** `tests/touch_kit/run_touch_kit_tests.aln` (AlienTouch Kit opt-in UI & App Services unit, parity, zero-bloat, and Web companion adapter suite)
  - **Parallelism & Tier Knobs:** none
- **`make test-touch-native-codegen`:**
  - **Runner / Behavior:** [`tests/touch/aot/test_native_codegen_parity.aln`](../tests/touch/aot/test_native_codegen_parity.aln) (4-engine `ATOB v2` semantic parity across `AMBC v1`, `C11 AOT`, `swiftc` Swift 6, and `kotlinc`/JVM 21 Kotlin, compiled-C constant drift check, multi-unit coexistence, binary `.class` checks, and atomic eject/asset containment security tests)
  - **Parallelism & Tier Knobs:** none
- **`make bench-media`:**
  - **Runner / Behavior:** [`bench/media/run.aln`](../bench/media/run.aln) (pinned libpng, Wuffs, and libwebp arms against Alien on the 18-row baseline scored set: parity, then rotated pinned rounds into `results.json`; `--oracles` and charts per [`bench/media/README.md`](../bench/media/README.md))
  - **Parallelism & Tier Knobs:** `MEDIA_BENCH_DIR`, `MEDIA_BENCH_ROUNDS`, `MEDIA_BENCH_CPU`, `ALIEN_MEDIA_DEPS_DIR`
- **`make test-media`:**
  - **Runner / Behavior:** [`tests/media/run_media_tests.aln`](../tests/media/run_media_tests.aln) (PNG and VP8L golden vectors against the pinned libpng and libwebp decodes, 2,000-mutant presubmit fuzz tiers, `wasm32` build check; also `run_pkg_test.aln media`, which always runs the fast tier; `--oracles` adds the differential oracle job against prebuilt C arms; `MEDIA_TIER=full` runs the 100,000-mutant tier and adds -O1, -O1 GC64K, and AArch64)
  - **Parallelism & Tier Knobs:** `MEDIA_TIER=full`, `ALIEN_MEDIA_DEPS_DIR`
- **`make test-browser`:**
  - **Runner / Behavior:** `tests/browser/run_browser_tests.aln` (security, corpus, fuzz, wasm32, live loopback)
  - **Parallelism & Tier Knobs:** none
- **`make test-browser-macos`:**
  - **Runner / Behavior:** [`tests/browser/run_macos_v18_test.aln`](../tests/browser/run_macos_v18_test.aln) (suite of the V18 Mac benchmark runner with stand-ins for the Mac programs; also part of `make test-browser`)
  - **Parallelism & Tier Knobs:** none
- **`make test-pgo`:**
  - **Runner / Behavior:** `tests/pgo/run_pgo_tests.aln` (Proof-Safe PGO T1-T6 verification suite covering zero-delta inactive and neutral controls, fail-closed Class A parser and CLI rejection plus mutation fuzzing, Layer 1/2A/2B/3 independent verification, runtime exclusion, consumer and Pettis-Hansen scaling, `--pgo-emit-marks` real AIR-L opcode buckets and Tier-1/2/3 binding, and `tools/scripts/alien-pgo-profile.aln` converter/security matrix)
  - **Parallelism & Tier Knobs:** none
- **`make test-ml-w6`:** Runs the [vision benchmark CLI tests](../tests/ml/w6/w6_vl_cases_test.aln) on Linux, including the
  [pure core checks](../tests/ml/w6/w6_vl_cases_core_checks.aln), strict ELF builds, `alien-run` parity, linear
  Aho-Corasick decode scaling, `umask`-independent `0644` mode checks (`077`, `000`, `0200`, `0777`), file-size limits,
  hidden-parent `hidepid=2` and missing-procfs checks, syscall fault injection, and `SIGTERM`/`SIGHUP`/`SIGKILL` plus
  `EMFILE` staging rollback checks. Optional probes report `[SKIP]` when unavailable.
  - **Benchmark workflow:** Run `build/alien-run --strict-types --lib-dir lib --lib-dir bench/ml/w6 bench/ml/w6/w6_vl_cases.aln`.
    Use `render --model-dir DIR --out-dir DIR [--max-new N]` to prepare `cases.json` and six PNG/RGB pairs, and
    `decode --model-dir DIR --cases cases.json --results RESULTS.json` to check generated answers in linear time.
    Use a local Qwen2-VL/Qwen2.5-VL/Qwen3-VL fast tokenizer (`tokenizer.json`, plus `tokenizer_config.json` for
    `added_tokens_decoder`, special-token overrides, and optional cleanup). Copy the assets into a nonsymlink directory
    rather than pointing to a symlinked model cache. Model weights, Python and system fonts are not needed for the CLI.
    The independent Hugging Face GPU oracle is unchanged.
  - **Publication contract:** A trusted output directory and readable Linux procfs (`/proc/self/*`; an unreadable parent
    under `hidepid=2` is tolerated) are required even when stdout is a pipe. The CLI refuses symlinks during traversal
    and nonregular output leaves with explicit diagnostics. Before creating `.vl-cases.*` staging files, it starts a
    pre-registered `setsid` cleanup guard (from `/usr/bin` or `/bin`, never `PATH`) that unlinks uncommitted staging
    inodes (requiring `st_size == 0` in the pre-pin window and matching `(st_dev, st_ino)` once pinned) on `SIGTERM`,
    `SIGHUP`, `SIGKILL`, or rollback. It stages and verifies all files before the first atomic rename, publishes
    `cases.json` last, and sets mode `0644` on published files regardless of umask (`077`, `000`, `0200`, `0400`,
    `0777`) in a pre-existing writable output directory. Newly created output directories inherit the caller's umask
    from `mkdirat` (masks that strip owner `rwx` fail closed and remove the empty directory stub). Atomicity is per
    file, not across the whole batch. Do not run competing writers in the same directory.
  - **Live legacy differential:** Use `W6_VL_PYTHON` to select Python with Pillow 11.3.0 (FreeType 2.13.3 and zlib
    1.2.11), NumPy, and Transformers with fast tokenizers. The test uses the pinned DejaVu Sans and Liberation Mono
    font files from `/usr/share/fonts` or `W6_VL_FONT_DIR` and obtains the original script from Git history. The old
    renderer varied with host fonts and compression libraries; the Alien CLI pins the canonical PNG bytes.
- **`make test-ml-cpu`:**
  - **Runner / Behavior:** Runs `test-ml-w6` (unless `ML_TEST_TAIL=0`) and `tests/ml/run_ml_tests.aln --fast cpu`
    (`m0,m1a,m1b,m2b,m3a,m3b,m4,serve,train,pure_gpu`; pass `ML_TEST_ARGS=--full` for `m2a,m8` + 3-mode
    matrix; `pure_gpu` runs M31 lint fixtures, `gen_unicode_tables.aln --check`, and
    [`ext/ml/fsm`](../ext/ml/fsm/) `test test-adversarial fuzz`), then
    [`tests/ml/llm/m15_model_detect_and_size_test.aln`](../tests/ml/llm/m15_model_detect_and_size_test.aln)
    (the `lib/ml/serve_mods/model_detect.aln` model auto-detector and the size ratchet),
    `tools/scripts/check-ml-rt-size.aln --check` (per-header, embedded-PTX, and `alien-ml-rt` /
    `libalien_ml_rt.so` byte budgets: 12 MiB for packed-PTX builds, the legacy budget for unpacked ones.
    `--require-packed`, passed when `ML_RT_PACK_PTX=1`, fails an unpacked build. A missing default artifact
    is a `[SKIP]`, but a path explicitly named with `--bin PATH` or `--lib PATH` must exist under `--check`), and
    `tools/scripts/check-pure-aln-gpu.aln --check` (Pure-Alien GPU PTX retirement freeze & anti-smuggling
    lint gate; standalone `make check-pure-aln-gpu`)
  - **Number of parts:** an `ML_TEST_TAIL` that the caller sets also goes to `run_ml_tests.aln` as `--tail`. The run fails at once
    unless `1` stands with the last `cpu` part that the runner has and `0` with the others, so a workflow that starts too few
    parts cannot pass. Without it, a part runs by hand as before, with the trailing checks after it.
  - **Emitter-only size check:** Run `tools/scripts/check-ml-rt-size.aln --emitter-only` with `--bin PATH`,
    `--lib PATH`, or both. Pass already stripped `-Os` artifacts. The gate requires each named artifact to be
    a non-empty regular file of at most 12 MiB. It checks file sizes without scanning `ext/ml` or inspecting
    packed PTX, and enforces the limit even without `--check`. Do not pass `--root` or `--require-packed`.
  - **Parallelism & Tier Knobs:** `ML_TEST_JOBS=8`, `ML_DOMAIN_TEST_JOBS=4` (`1..16`, worker width for
    `make test-ml-serve`, `make test-ml-train`, and `make test-ml-vulkan` via
    `tests/ml/runners/run_ml_domain_tests.aln`), `ML_TEST_ARGS='--fast\|--full --jobs N'`,
    `ML_TEST_SUITE=cpu` (`cpu_a` .. `cpu_f` runs one of six parts of the workers, while the default runs them all; any
    other `run_ml_tests.aln` section name works too), `ML_TEST_TAIL=1` (`0` skips `test-ml-w6` and the 5 trailing checks on non-final CI
    shards so they run once)
  - **Runtime binaries:** builds `make ml-runtime` first (when a C compiler is present). Tests that need a daemon tuned
    to the host get a mode-and-source-keyed `ext/ml/build/alien-ml-rt-native-<sha256>` from `rt-build-daemon`, which
    leaves the packed `ext/ml/build/alien-ml-rt` alone
- **`make test-ml-mobile`:**
  - **Runner / Behavior:** `tests/ml_mobile/run_ml_mobile_tests.aln --full --jobs 4 SCRATCH_DIR`
    or `--suite manifest,pure,fmt,size --jobs 2` for a subset with private temporary directories.
    The full [on-device ML runtime](designs/ml/alien-ml-mobile-design.md) run covers all 19 suites in
    [`tests/ml_mobile/manifest.txt`](../tests/ml_mobile/manifest.txt) in parallel (manifest audit, strict
    pure builds, `alien-fmt --check`, size caps, bit-exact kernel vectors across GCC/Clang
    `-O0`/`-O2`/`-O3`/`-Os` for scalar/NEON/DotProd/I8MM under sanitizers, `qemu-aarch64`
    `cortex-a53`/`cortex-a76`/`max`, wasm32 under Node/Bun,
    container/plan/runtime/packer/tokenizer/mobile/Metal suites, the Whisper + Silero VAD v5 speech suite,
    the SigLIP + CLIP vision suite, and the Alien-native `Q8_0` kernel suite).
  - **Additional Audits:** Dispatch/ISA/FMA/shipped-object/FP-env/footprint audits, container/plan validators (C vs Alien parity on prefix/TENSORS/PLAN/MEMPLAN fixtures), validator mutation self-check, and faulting guard canaries.
  - **Parallelism & Tier Knobs:** `MLM_TEST_JOBS=4`, `MLM_TEST_ARGS=--full` (or `--fast` for `-O2` only), `LLD`, `WASM_LD`, `LLVM_OBJDUMP`.
- **`make test-os-hal`:**
  - **Runner / Behavior:** `tests/os/hal/run_os_hal_core_test.aln`, `tests/os/hal/run_os_hal_leaf_test.aln`,
    `tests/os/hal/run_os_hal_modularity_test.aln`, `tests/os/hal/run_alienhal_platform_test.aln`,
    `tests/os/hal/run_alienhal_rot_test.aln`, `tests/os/hal/run_alienhal_bus_test.aln`,
    `tests/os/hal/run_alienhal_brokers_test.aln`, `tests/os/hal/run_alienhal_flash_test.aln`,
    `tests/os/hal/run_alienhal_auth_rng_test.aln`, `tests/os/hal/run_alienhal_drivers_test.aln`,
    `tests/os/hal/run_alienhal_integration_test.aln`, `tests/os/hal/run_os_hal_capstone_a64_test.aln` (optional
    `OS_HAL_A64_ARGS` such as `--require-a64-user --require-a64-link`), and
    `bench/alien_os/alienhal_bench.aln --check` (HW-HAL core API, layer-1 leaves, profile closures,
    firmware-table/Arm64 platform, Root-of-Trust / `BOOT-STAGE1` TPM CRB/TIS and OTP, embedded bus/read-only
    flash, model-first time/power/auth/RNG/consented-power brokers, v1 raw-flash reader/`boot-slot-read`/RAM
    `FsBackend`, `web_hal_bridge.mjs`, NVMe / overwritable `FsBackend` / joint NIC `LinkBackend` / Ring-3
    xHCI/HID/`inputd`/sensor drivers, 4-leg cross-subsystem integration across
    desktop/networking/keystore/AlienFS, Capstone Unified AArch64 13-leaf Typed Alien-S GICv3/VirtIO-MMIO
    MIR/provenance/live parity + full Tier-2 EL1 kernel link gate, `examples/alien_os/hal/build_hal.aln`
    linked deltas, and Section 10 benchmark JSON/SVG/C11 parity check; `--no-build` skips the compile
    probes).
  - **Parallelism & Tier Knobs:** none
- **`make bench-alienhal`:**
  - **Runner / Behavior:** `bench/alien_os/alienhal_bench.aln` (full HW-HAL Section 10 benchmark suite against C11 `-O3` twin [`bench/alien_os/rivals/alienhal_c_ref.c`](../bench/alien_os/rivals/alienhal_c_ref.c), Typed Alien-S S2 seqlock leaf, Wasm32 `-O2`, linked-delta footprints, JSON + responsive Light/Dark SVGs)
  - **Parallelism & Tier Knobs:** none
- **`make test-os-unified`:**
  - **Runner / Behavior:** `tests/os/run_os_unified_test.aln` (AlienOS unified SMP and Ring-3 x86-64 kernel: D4a MIR gate, pre-KVM ELF64/CLI/file guards, and live `/dev/kvm` runs; pass `--require-kvm` when invoked directly)
  - **Parallelism & Tier Knobs:** none
- **`make test-os-capstone`:**
  - **Runner / Behavior:** `tests/run_os_capstone_test.aln --require-kvm` (AlienOS Capstone certified boot, `FloorPort`, two-cut quiescence reaper, `IpcDesc32` / `ReplyTicket`, AlienFS-on-VirtIO-Blk persistence, and `NEG-1`/`NEG-2`/`NEG-3`/`NEG-7D`/`NEG-8` live 4-vCPU `/dev/kvm` suite)
  - **Parallelism & Tier Knobs:** none
- **`make test-os-capstone-aosw1`:**
  - **Runner / Behavior:** `tests/os/capstone/run_os_capstone_aosw1_test.aln --require-kvm` (Parses live 4-vCPU Capstone V1 + V2.1 KVM transcripts (`svn`, `floor`, `oid`, V2.1 `eff_svn`/`tpm`, rollback/tamper markers) and combines them with the verified Capstone policy model into `AOSW1`/`AOSWS1` artifacts audited by `tools/os_whole_audit.aln`)
  - **Parallelism & Tier Knobs:** none
- **`make test-os-unified-a64`:**
  - **Runner / Behavior:** `tests/os/run_os_unified_a64_test.aln --require-a64-user` (AlienOS Unified AArch64 Tier-1 `--strict-unpriv` MIR verification, byte-for-byte provenance, bit-for-bit x86-64 vs `qemu-aarch64` leaf parity, Tier-2 freestanding `EM_AARCH64` compile gate, and `A64-T8` honest gating)
  - **Parallelism & Tier Knobs:** `--require-a64-user`, `--require-a64-qemu`, `--require-a64-kvm`
- **`make test-multicore`:**
  - **Runner / Behavior:** `tests/multicore/run_multicore_tests.aln` (exact multi-core parity, web overload, chaos and contention, thread-count witnesses, per-suite fault controls, and a watchdog control)
  - **Parallelism & Tier Knobs:** `MULTICORE_ARGS='--stress | --scaling-check | --jobs N'`, `ALIEN_MC_SEED=<n>`
- **`make test-sanitizers`:**
  - **Runner / Behavior:** `tests/tooling/run_sanitizers_test.aln` (`-Wall -Wextra -Werror` + ASan+UBSan, trapping UBSan, and Valgrind on `stage0_vm.c`, the AlienTouch runtime object and its harnesses, `ext/ml_mobile/`, and `ext/db_mobile/core/`)
  - **Session Shim Tools:** `setsid` and `pkill` are needed only when Valgrind is found (macOS has no native `setsid`); a miss exits 127 before any job starts, which `tools/xa_run_tests.aln` logs and exits 1 itself.
  - **Parallelism & Tier Knobs:** `SAN_STRICT_FLAG=--strict`
- **`make verify` (`verify-{acr,tv,ml,moe,crypto,mvc,domains,core-bind,browser-render,zstd,codec,f32-math,swiss-map,wire-checked,dns-checked,ws-checked,asn1-checked,quic-checked,tls13-checked,http2-checked,cbor-checked,proto-checked,msgpack-checked,jwt-checked,http1-checked,uri-checked,pem-checked,x509-checked,cose-checked,multipart-checked,ssh-checked,elf-checked,png-checked,tar-checked,zip-checked,gzip-checked,xaoa-checked,gif-checked,wav-checked,bmp-checked,webp-checked,zstd-checked,lz4-checked,flac-checked,jpeg-checked,bzip2-checked,xz-checked,ttf-checked,pe-checked,snappy-checked,macho-checked,sqlite-checked,ogg-checked,mp4-checked,pcap-checked,net-pkt-checked,rtp-rtcp-checked,brotli-checked,tiff-checked,mqtt-checked,parquet-checked,ebml-checked,resp-checked,mysql-checked,arrow-ipc-checked,pgwire-checked,pdf-checked,tv-x86,tv-validators,fsm,os,os-extract,os-unified-extract,alien-s-extract,os-capstone,alienfs,aliennet,alienboot,alienhal,os-ui,interlock,audio-rt,game,ml-mobile,diffusion,os-whole-access,alienvault,otel,train,vlm,dw-gpu,typed-support,typed-pilot,db-mutants,db-mobile-mutants,media-mutants,game-mutants,touch-mutants,touch-kit-mutants,provenance}`):**
  - **Runner / Behavior:** Lean 4 formal proof gates (`verify-acr`, `verify-ml`, `verify-domains`, and `verify-os` run in parallel)
  - **Parallelism & Tier Knobs:** `VERIFY_JOBS=16`

- **`build/alien-test`**: supports `--jobs N` (`1..64`, default `16`) and `--skip-bootstrap` (omits the `alien-test --only 2` Stage-2==Stage-3 rebuild with an explicit `[SKIP]` when `make compiler` already verified the fixed point).
- **`make check-test-hygiene`** (`tools/scripts/check-test-hygiene.aln`, v2): fast (about 5 s) audit verifying zero orphaned test suites ([`tests/compiler`](../tests/compiler) against `tools/xa_run_tests.aln`, `tests/{web,browser,touch,mvc,media,audio_rt,multi_target,multicore}`), zero unwired Lean proofs across `bench/verify/**` and `lib/**`, complete non-duplicate `Makefile` `verify:` prerequisites, identical `multi-target.yml` CI copies, and matching TV template review pins.
