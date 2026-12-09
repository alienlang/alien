# Alien CLI & Tooling Reference

This page is the complete operational reference for building, testing, compiling across all 10 targets, optimizing, formatting, rendering, profiling, and debugging Alien programs (including the Alien-native LSP `tools/scripts/alien-lsp.aln`, flamegraph profiler `tools/scripts/alien-flamegraph.aln`, and shrinking property tester `tools/scripts/alien-prop.aln`).

> **Related docs:** [README](../README.md) · [Language Guide](language-guide.md) · [Concurrency Guide](concurrency-guide.md) · [ACR Reference](ACR.md) · [API Reference](api-reference.md) · [Verification & Security](verification-and-security.md) · [Internals & Known Issues](internals.md) · [Benchmarks & Charts](benchmarks.md) · [AIR Spec](AIR.md)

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
- **3. Default `-O1` AOT + full gradual typing:**
  - **Entrypoint / Flags:** `alien --file app.aln` *(default `-O1`)*
  - **Typical Latency:** Sub-second cold
  - **Static Checking:** Full unification typechecking: `(? T)` + flow narrowing, `(tuple ...)`, `(future T)`, `(values ...)` + typed `bind`/`lambda`, effect-polymorphic `(fn ... !e)`, parameterized containers, generic `struct`/`data`, `(def (name a b) ...)`, and `(type ...)` aliases
  - **Runtime & Codegen Profile:** Native ELF64 through the full AIR optimizer, with full runtime safety guards and zero libc
- **4. Release `-O2` & `--strict-types`:**
  - **Entrypoint / Flags:** `alien --file app.aln -O2 --strict-types`
  - **Typical Latency:** Sub-second cold
  - **Static Checking:** `--strict-types` rejects unannotated user defs, explicit `any`/`t`, bare containers/generics/`fn`/`future`, and unconstrained untyped lambdas; full static typing enables type-assumed guard elision
  - **Runtime & Codegen Profile:** `-O2` AST rewrites (CSE, SRA, BCE, inlining), FBIP in-place reuse, known-closure specialization, and running GC-slot counts *(with `-O2 --no-typecheck`, type-assumed guard elision is conservatively disabled so runtime safety and `-O1 == -O2` guard parity hold)*
- **5. Contracts & formal verification:**
  - **Entrypoint / Flags:** `--check-contracts` for runtime checks; `--verify-native` or `--verify` for static proofs (optional `--opt` and `--strict-types`)
  - **Typical Latency:** `~4–6 ms` extract + prover
  - **Static Checking:** Mandatory static typechecking for proofs; `--verify-native` rejects `--check-contracts`
  - **Runtime & Codegen Profile:** Runtime contract guards, zero-dependency native proofs (`--verify-native`), or Lean 4 kernel-checked theorems (`--verify`)

---

## 1. Building & Test Targets (`Makefile` & `build/alien-runner`)

### Makefile Targets

If you already have a native `build/alien-compiler` (or set `BOOTSTRAP_BIN=/path/to/compiler`):

- **`make all`:** Builds `build/alien-compiler` (Stage-2 == Stage-3 fixed point: the compiler compiles itself twice and both outputs are byte-identical, proving deterministic self-hosting, where Stage 1 is built by the C Stage-0 VM, Stage 2 by Stage 1, and Stage 3 by Stage 2), all 15 native tools (`build/alien*`), and incrementally re-renders any changed `.aln` source files into [`docs/rendered/`](rendered/) (pass `NO_RENDER=1` to skip rendering).
- **`make render-src`:** Incrementally re-renders changed modular `.aln` files (`src/xa_*.aln` excluding [`xa_compiler_all.aln`](../src/xa_compiler_all.aln), `tools/xa_*.aln`, `lib/*.aln`, `examples/*.aln`) into [`docs/rendered/`](rendered/)`{py,js,ts,rust,go,erlang,cpp,swift,kotlin}/` (all 9 languages) via [`./tools/scripts/render-src.aln`](../tools/scripts/render-src.aln) (`RENDER_JOBS=4` default; override languages with `$RENDER_LANGS` or `--langs`).
- **`make compiler`:** Builds `build/alien-compiler` from [`src/xa_compiler_all.aln`](../src/xa_compiler_all.aln), verifying exact byte-for-byte **Stage-2 == Stage-3**. Uses a SHA-256-checked `.build_cache` entry when present; pass `NO_CACHE=1` to bypass the cache and re-verify the fixed point.
- **`make compiler-fast`:** Incremental per-module `.xao` developer build (`build/alien-compiler-fast`) via `build/alien-link`. Uses `XAO_CACHE_DIR` (default `~/.cache/alien-xao`) and `XAO_WORKERS` (default `4`); `NO_CACHE=1` keeps linker intermediates in disposable scratch.
- **`make tools`:** Builds all 15 self-hosted native tools: `alien`, `alien-link`, `alien-eval`, `alien-air-eval`, `alien-opt`, `alien-test`, `alien-lean`, `alien-verify`, `alien-render`, `alien-fuzz`, `alien-ir-verify`, `alien-fmt`, `alien-run`, `alien-runner`, `alien-mvc`.
- **`make assemble`:** Re-assembles [`src/xa_compiler_all.aln`](../src/xa_compiler_all.aln) from the 191 modules in `COMPILER_MODULES` (`171` core + `20` ACR; `~14 ms`). Run after editing any compiler module.
- **`make test`:** Builds `all`, then runs all 24 phases of `alien-test` (zero Python) plus `test-lib` ([`lib/`](../lib/)), `alien-opt`, `alien-render`, `alien-ir-verify`, `alien-lean`, `alien-run`, `alien-runner`, `alien-fuzz`, and the AIR, runtime, and backend self-tests via `build/alien-runner`. Auto-generates a random `ALIEN_NODE_COOKIE` for TCP actor phases.
- **`make test-mt`:** Runs multi-target smoke checks (swarm selftest, seeded multi-target differential oracle, Win64 SIMD spill, and native macOS host/SDK checks on Darwin).
- **`make test-darwin-full`:** On Apple Silicon macOS hosts, runs a cold bootstrap verifying byte-exact Stage-2 == Stage-3 Mach-O objects, Phase 0, `make render-src`, and portable `build/alien-test` phases.
- **`make test-lib` / `test-lib-fast`:** Runs the [`lib/`](../lib/) package, scripting, and cross-library fast-path suites ([`./tests/run_pkg_test.aln`](../tests/run_pkg_test.aln) `all`: full mode tests `-O1`, `-O2`, and 64 KiB heap; `test-lib-fast` runs the parallel `--fast` subset omitting `-O1` duplicates), plus Lean 4 source extraction of [`path`](api-reference.md#path-libpathaln). The opt-in ML suites have their own [test runner](../tests/ml/run_ml_tests.aln).
- **`make test-web`:** Runs the AlienWeb test suite (`tests/web/run_web_tests.aln $(WEB_TEST_ARGS)`).
- **`make test-mvc` / `test-mvc-fast`:** Runs the AlienMVC core, full-stack, and `alien-mvc` CLI test suites (`tests/mvc/run_mvc_tests.aln`; `test-mvc-fast` runs the parallel `--fast` tier).
- **`make test-db` / `test-dw` / `test-dw-stream`:** Runs the parallel AlienDB suites (`tests/db/run_all_db_tests.aln`), the AlienDW warehouse suite (`tests/run_pkg_test.aln dw`), or the C11 `rt_dw_stream` host test (`test-dw-stream`).
- **`make test-touch` / `test-browser` / `test-ml-cpu`:** Runs the consolidated AlienTouch (`tests/touch/run_touch_tests.aln`), AlienBrowser (`tests/browser/run_browser_tests.aln`), or parallel Alien-ML CPU fast (`tests/ml/run_ml_tests.aln --fast cpu`) regression suites.
- **`make ml-runtime`:** Builds the native Alien-ML host-device runtime (`alien-ml-rt` and `libalien_ml_rt.so`).
- **`make ml-mobile-runtime`:** Builds the [on-device ML runtime](ALIEN-ML-MOBILE-DESIGN.md)'s C11 executor objects for the host (`build/ml_mobile/libampk.a`), with contraction and fast math off and no LTO; AArch64 hosts pin baseline ARMv8-A for every unit and `-march=armv8.2-a+dotprod` for the DotProd tier unit (`-mcpu=generic` too on Apple).
- **`make build-aln-tools`:** Builds the opt-in native [checkpoint, scorecard, and recommender CLIs and the batching model server](../tools/aln/README.md) under `build/aln/`.
- **`make test-aln-tools`:** Runs the native utilities on synthetic fixtures, runs the recommender engine's CPU self-test, and runs a live loopback CPU smoke of every model server endpoint. The engine builds require a C11 compiler, but no CUDA SDK or GPU.
- **`make alien-serve`:** Builds the standalone ACR OpenAI-compatible ML serving binary (`build/alien-serve` from `tools/ml/alien_serve.aln`).
- **`make ptx-check`:** Runs the optional CUDA PTX reproducibility and SASS register-spill audit (`verify-ptx-repro.aln` and `audit-all-ptx-sass.aln --fail-on-spill`).
- **`make test-ml-vulkan`:** Runs the Alien-ML Vulkan compute and runtime tests (`m13_vulkan_ml_test.aln`, `p8_vulkan_rt_test.aln`).
- **`make test-acr`:** Runs the [656-check strict x86-64 ACR suite](../tests/acr/run-acr-tests.aln), including green-actor scheduling, supervision, structured parallelism, HTTP/SSE, UDP/IPv6/DNS, non-blocking I/O, distributed nodes, TLS 1.3/HTTPS, WebSockets, gRPC/H2/QUIC, QoS, hot reload, stock parity, fail-closed CLI rejections, and scale.
- **`make test-acr-a64`:** Runs the [169-check AArch64 ACR suite](../tests/acr/run-acr-a64-tests.aln). The runner finds `qemu-aarch64` in `/usr/bin`, `/bin`, `/usr/local/bin`, then `PATH`; override with `make test-acr-a64 QEMU_AARCH64=<path>` (or `--qemu <path>`).
- **`make bench-acr`:** Runs the head-to-head [ACR vs. stock OS-thread benchmarks](../bench/acr/run_acr_bench.aln). Requires GNU `/usr/bin/time` and a host that can create at least 1,001 OS threads for the stock fan-out arm.
- **`make check`:** Runs the consolidated full verification gate (`test` + `examples` + `test-db-mobile` + full domain `verify` + `stage0-smoke` in one run, non-mutating with `UPDATE_BENCH_DOCS=0`, zero duplicate work).
- **`make fuzz`:** Runs the pure-Alien differential fuzzer (`alien-fuzz`) with the live Lean 4 oracle.
- **`make examples`:** Compiles and runs the six core showcase programs in [`examples/`](../examples/) (auto-generates `ALIEN_NODE_COOKIE` for TCP examples). The ML showcases under [`examples/ml/`](../examples/ml/) and mobile demos under [`examples/touch/`](../examples/touch/) run separately.
- **`make bench`:** Runs the 7-language head-to-head Mini-Alien benchmark suite ([`./bench/run_bench.aln`](../bench/run_bench.aln): Alien `-O1`/`-O2` vs C, Rust, Go, Node.js, Erlang, and Python) and automatically updates benchmark charts and tables (`update-bench-docs`).
- **`make verify`:** Runs Workload 5 Lean 4.36.0 extraction, the core suite proofs, the live compiler gates (Lean encoding proofs for AIR-emitted x86-64 code at `-O1`/`-O2`, optimizer certificates, `seccomp-bpf` bytecode parity, x86-64 encoder over opcodes `0..238`), **plus** `verify-acr`, `verify-ml`, `verify-crypto`, `verify-mvc`, `verify-domains` (`verify-web-core`, `verify-wave6`, `verify-wave7`, `verify-wave75`, `verify-wave8`, `verify-db`, `verify-media`, `verify-dw`, `verify-browser`, `verify-touch`, `verify-contracts` in parallel), `verify-os`, `verify-os-extract`, `verify-alienfs`, `verify-aliennet`, `verify-alienboot`, `verify-alienhal`, `verify-interlock`, `verify-os-ui`, and `verify-audio-rt` as Make prerequisites before [`./bench/verify/run_verify.aln`](../bench/verify/run_verify.aln), then updates benchmark charts and tables (`update-bench-docs`, skipped when `UPDATE_BENCH_DOCS=0`). **Needs only `lean` (zero `python3`); fails closed (exit 1) if `lean` is missing.**
- **`make verify-acr` / `verify-ml` / `verify-crypto-lean` / `verify-crypto` / `verify-mvc` / `verify-wave6`:** Runs the Lean 4 proof gates for `bench/verify/acr/*.lean` (17 files), `bench/verify/ml/*.lean` (3 files), `bench/verify/crypto/*.lean` (26 files, including extracted provenance checks; `verify-crypto` also runs the MIR CT-taint audits, the [repository crypto footgun audit](../tests/crypto/crypto_footgun_audit.aln), strict pure-crypto import checks, and a Web Live binary-size budget), `bench/verify/mvc/*.lean` + `bench/verify/privacy/*.lean` (extracted privacy chain), or the AlienWeb + AlienMVC Wave 6 models `bench/verify/web/AlienWebWave6Safety.lean` (W6-M1..W6-M7, with a fail-closed headline-obligation manifest). All are run automatically by `make verify`.
- **`make verify-domains` / `verify-web-core` / `verify-db` / `verify-media` / `verify-dw` / `verify-browser` / `verify-touch` / `verify-contracts`:** Runs the parallel single-file Lean 4.36.0 domain proof batch (`VERIFY_JOBS=16`) or any individual domain gate: `bench/verify/web/AlienWebSafety.lean`, `AlienWebWave6Safety.lean`, `AlienWebWave7Safety.lean`, `AlienWebWave75Safety.lean`, `AlienWebWave8Safety.lean`, `bench/verify/db/AlienDbSafety.lean` (356 public theorems) + `bench/verify/db/AlienDbExtractedProof.lean` (63 public across 11 shipped `lib/db/*.aln` modules theorems over `AlienDbExtracted.lean` with `bench/verify/db/check-db-extraction.aln` 0-drift gate), `bench/verify/media/MediaProofs.lean` (16 public / 53 total theorems over `MediaExtracted.lean` extracted from `lib/png_geom.aln` with `bench/verify/media/MediaContract.txt` frozen statement contract and `bench/verify/media/check-media-extraction.aln` 0-drift gate; regenerate with `./bench/verify/run_verify.aln --media-extract`), `bench/verify/dw/DwOptProofs.lean` (148 public theorems), `lib/browser/verify_sec_theorems.lean` (346 public theorems; 386 including 40 extracted from `verify_sec.aln`), `lib/touch/verify_touch_theorems.lean` (177 public / 185 total theorems, Init-only), and `bench/verify/contracts_demo.lean` (freshness diff vs `contracts_demo.aln` + 114 public theorems). All are run automatically by `make verify`.
- **`make verify-wave7`:** Kernel-checks the [Wave 7 web proof models](../bench/verify/web/AlienWebWave7Safety.lean) with Lean 4.36.0, checks the whole model prefix against its SHA-256 pin, checks the required theorem manifest and vector drift, and audits axioms for every public theorem. Also run by `make verify`.
- **`make verify-wave75`:** Kernel-checks the [Wave 7.5 web & storage range proof models](../bench/verify/web/AlienWebWave75Safety.lean) (W75-M1..W75-M3: 49 public / 50 total theorems covering RFC 9110 `HEAD` framing, byte-range / `If-Range` / bounded slicing, and RFC 8297 `103 Early Hints`) with Lean 4.36.0, checks the required theorem manifest, and audits explicit `#print axioms` for every public theorem. Also run by `make verify`.
- **`make verify-wave8`:** Kernel-checks the [Wave 8 web proof models](../bench/verify/web/AlienWebWave8Safety.lean) (W8-M1..W8-M5: 294 public / 379 total theorems covering AlienLive, SaaS auth/MFA/OIDC/rotation, admin disclosure, resilient client redirects/gates, and Brotli/streaming sidecars) with Lean 4.36.0, enforces canonical path, Init-only imports, whole-prefix SHA-256 pinning, non-vacuity witness mapping, vector drift (`--gen-w8-vectors --check`), and explicit `#print axioms` on every public theorem. Also run by `make verify`.
- **`make verify-os`:** Runs the Init-only Lean 4.36.0 proof gate for the AlienOS Layer-0 microkernel suite (`bench/verify/os/*.lean`, 6 modules, 215 public / 389 total theorems, 100% `#print axioms` audited) plus `--verify-native` and `--verify` extraction of `bench/verify/os/os_spec_extract.aln` via [`tests/run_os_formal_test.aln`](../tests/run_os_formal_test.aln) (`--require-lean`; fails closed exit 1 if `lean` is missing). See [AlienOS Layer-0 Formal Verification](ALIEN-OS-FORMAL.md).
- **`make verify-os-extract`:** Runs [`tests/run_os_extract_lean_test.aln`](../tests/run_os_extract_lean_test.aln) `--require-lean`: re-extracts `bench/verify/os/extract/ExtractedS1.lean` from `tests/alien_s_os_selftest.aln` with [`tools/os_lean_extract.aln`](../tools/os_lean_extract.aln) `--check` (0 bytes of drift), statically scans all 3 modules, builds them with `lean -DwarningAsError=true`, and audits `#print axioms` on every public theorem (extracted-code refinement plus x86-64 TSO / ARMv8 SMP proofs). See [AlienOS Extracted-Code & SMP Proofs](ALIEN-OS-FORMAL-EXTRACT.md).
- **`make test-alienfs`:** Runs [`tests/run_alienfs_test.aln`](../tests/run_alienfs_test.aln): verifies AlienFS golden vectors, HAL D1/D2(`i..l`), NOR crash/rollover, CoW/PolicyFloor/GC, broker sink-16 & transport handoffs, fast append-only logs, Stage-2 compaction, `FsService` coordinator, and the AlienPic T1 demo.
- **`make verify-alienfs`:** Runs [`tests/run_os_access_test.aln`](../tests/run_os_access_test.aln) `--require-lean` **and** `make test-alienfs`: verifies runtime parity for `A1..A16` / `W1..W6c`, `AOSP1`/`AOSBS1` golden digests, byte-exact freshness of `bench/verify/os/AlienOsAccessCert.lean`, all 4 Init-only Lean 4 modules (`OsAccessExtracted`, `OsAccessSafety`, `OsAccessObligations`, `AlienOsAccessCert`) via `bench/verify/run_verify.aln --verify-acr-file` (regenerate `OsAccessExtracted.lean` in place with `./bench/verify/run_verify.aln --alienfs-extract`; 0-drift re-extraction from `lib/os_access.aln`, `lean -DwarningAsError=true`, 100% `#print axioms`, plus negative mutation tests), and the full AlienFS runtime suite. See [AlienFS & Proven Access Specification](ALIEN-FS-PROVEN-ACCESS-DESIGN.md).
- **`make verify-alienboot`:** Runs [`tests/run_os_boot_access_test.aln`](../tests/run_os_boot_access_test.aln) `--require-lean`: evaluates every Appendix D witness tuple (parsed from the design document) against the 24 decision roots of [`lib/os_boot_access.aln`](../lib/os_boot_access.aln) and checks its byte-exact Lean restatement, every argument bound (`B0`), in-range bounds, argument swaps and the `B4`/`B15`/`B16`/`B22` sequences, a mutation gate (an always-false or always `-1` mutant of every root plus one targeted mutant per bracketed condition and per root 6 and root 9 branch, each required to break one of its own expected witnesses, with a manifest check that every label and branch is covered), the frozen extraction inventory, byte-exact freshness of `bench/verify/os/AlienOsBootCert.lean` against [`lib/os_boot_cert.aln`](../lib/os_boot_cert.aln) and the Appendix C digests, and all 4 Init-only Lean 4 modules (`OsBootAccessExtracted`, `OsBootAccessSafety`, `OsBootAccessObligations`, `AlienOsBootCert`) via `bench/verify/run_verify.aln --verify-acr-file` (`B0..B22`, 0-drift re-extraction; `--alienfs-extract` regenerates every extracted AlienOS module under `bench/verify/os/` in place: `OsAccessExtracted`, `OsBootAccessExtracted` and `OsDevAccessExtracted`), plus negative tests; then runs [`tests/run_os_bpk_codec_test.aln`](../tests/run_os_bpk_codec_test.aln): every Appendix C vector of the boot-pkg codecs ([`lib/os_boot_codec.aln`](../lib/os_boot_codec.aln), [`lib/os_boot_blob.aln`](../lib/os_boot_blob.aln), [`lib/os_boot_sig.aln`](../lib/os_boot_sig.aln), [`lib/os_boot_kdf.aln`](../lib/os_boot_kdf.aln), [`lib/os_boot_policy.aln`](../lib/os_boot_policy.aln)) re-derived from the public demo seeds, BlobRef parity with AlienFS, hybrid signature and framing negatives, the crypto_safe parity of the boot KDF, the admissible v1 fixture, and [`tools/scripts/alien-pkg.aln`](../tools/scripts/alien-pkg.aln) end to end; then runs [`tests/run_os_vboot_test.aln`](../tests/run_os_vboot_test.aln): [`lib/os_boot_ctl.aln`](../lib/os_boot_ctl.aln) (Appendix C items 10 and 18, the Appendix B.7 validity predicate at every bound, both publication ledgers, every row of the selection table, the Stage 1 step 7 and kernel W1/W3/C2/C5 transitions, the exact op shapes of every plan, dual-mirror crash cuts on a volatile-cache medium, `BootBackend` execution over the shared AlienFS `SimMedia` NOR fault-injection fixture, `FloorPort` floor sequencing, and the anchor-copy planner) plus [`lib/os_keystore_be.aln`](../lib/os_keystore_be.aln) and [`lib/os_keystore_sim.aln`](../lib/os_keystore_sim.aln) (Section 6.6 writer table, checked 64-bit unsigned counter math, freshness prepare/commit and indeterminate freeze reconciliation). See [AlienOS Boot, Packages & Keystore Design](ALIEN-OS-BOOT-PKG-KEYSTORE-DESIGN.md).
- **`make verify-alienhal`:** Runs [`tests/run_os_dev_access_test.aln`](../tests/run_os_dev_access_test.aln) `--require-lean`: runtime parity of all 28 roots of `lib/os_dev_access.aln` with `H1..H27` (116 witness tuples, 112,000 mutation and 136,432 exhaustive checks, Root 1 parity with AlienFS `os-acc-chain-alive`), the row-level `V1..V12` validator, the `AOSH1` demo digests, byte-exact freshness of `bench/verify/os/AlienOsDevCert.lean`, the `DevOutcome` ABI of `lib/os_dev.aln`, and all 4 Init-only Lean 4 modules (`OsDevAccessExtracted`, `OsDevAccessSafety`, `OsDevAccessObligations`, `AlienOsDevCert`) via `bench/verify/run_verify.aln --verify-acr-file` (regenerate `OsDevAccessExtracted.lean` with `./bench/verify/run_verify.aln --alienhal-extract`), plus 11 negative mutation tests. See [AlienOS Hardware HAL & Universal Device Brokers](ALIEN-OS-HW-HAL-DESIGN.md). It then runs the pure HW-HAL suites [`tests/run_alienhal_platform_test.aln`](../tests/run_alienhal_platform_test.aln), [`tests/run_os_hal_core_test.aln`](../tests/run_os_hal_core_test.aln), and [`tests/run_alienhal_brokers_test.aln`](../tests/run_alienhal_brokers_test.aln) (model-only time and power broker verification; hardware and weak-memory legs are deferred).
- **`make test-os-hal`:** Runs the HW-HAL core API, leaf, firmware-parser, and broker suites: the `--caps none --strict-types` build of `lib/os_hal_types.aln`, the `--caps none` builds of `lib/os_hal_leaf.aln`, `lib/os_hal_core.aln`, `lib/os_time.aln`, and `lib/os_power.aln`, [`tests/run_os_hal_core_test.aln`](../tests/run_os_hal_core_test.aln) (every `BusOp` and `DevEvent` width, `DevOutcome` payload validity and Root 23 projection parity with `lib/os_dev.aln`, every group-state transition, single-owner quarantine races, the acknowledged teardown and planned-fence stages, ticketed reservations and respawn, installer claims, the withheld EOI, `V4c` slot ownership, fresh and retired physical vectors, installed-authority refusals and sweeps, invalidation-ticket retirement, both NIC CPU-alias retirement orders, interface-record wiring, the `OsDriver` trap ABI and a randomized registry fuzz), [`tests/run_os_hal_leaf_test.aln`](../tests/run_os_hal_leaf_test.aln) (pure `BusOp` packet codec, `HalDmaWin` DMA window packer, 15 unprivileged MMIO/fence/BusOp/watchdog Typed Alien-S leaves verified with `alien-ir-verify --strict-unpriv` on x86-64 and AArch64, 20 privileged x86-64 and 21 privileged AArch64 leaves verified with `xa-air-verify-mod-opts` and rejected by `--strict-unpriv`, zero-safepoint AIR checks, live trace-instrumented `hal_a64_dma_sync` line-walk verification with stride and direction-swap mutants, and live x86-64 plus `qemu-aarch64` execution of exact-width MMIO, readback order, BusOp MMIO range/alignment refusals, direct-leaf alignment/bounds/value traps, the three MMIO watchdogs SBSA/SP805/BCM2835-PM with i6300ESB explicitly refused via `EXEC-ERR-NOSYS`, geometry-bound `HalDmaWin` IOVA-to-VA translation (`dmin_line` stride + `own_granule` ownership alignment via `hal_busop_exec_a64_dma`) plus non-coherent `dc cvac`/`civac`, and counter/PIO/FwCall legs), [`tests/run_os_hal_modularity_test.aln`](../tests/run_os_hal_modularity_test.aln) (profile, board and variant manifests, module rows and the pending table, recursive import closures with pending roots as `[SKIP]`, forbidden-import probes, the native ELF and `wasm32-web` probe sizes and module and symbol audits of [`examples/alien_os/hal/build_hal.aln`](../examples/alien_os/hal/build_hal.aln) with a scratch-tree audit fixture, and the rename-aware zero-crypto-edit check), [`tests/run_alienhal_platform_test.aln`](../tests/run_alienhal_platform_test.aln) (firmware-table parsers), and [`tests/run_alienhal_brokers_test.aln`](../tests/run_alienhal_brokers_test.aln) (model-only time and power broker verification; hardware and weak-memory legs are deferred). See [AlienOS Hardware HAL & Universal Device Brokers](ALIEN-OS-HW-HAL-DESIGN.md). The modularity suite carries the HW-HAL zero-crypto-edit check, so `make test-os-hal` belongs to HW-HAL branches and is not part of `make verify`.
- **`make test-os-unified`:** Runs [`tests/run_os_unified_test.aln`](../tests/run_os_unified_test.aln): builds the AlienOS unified SMP and Ring-3 x86-64 kernel ([`examples/alien_os/unified_x64/build_unified.aln`](../examples/alien_os/unified_x64/build_unified.aln)), enforces the `alien-ir-verify` MIR gate (60/60 unprivileged x86-64 and AArch64 `--strict-unpriv` plus 6/6 x86-64-only D4a ISA dual gate and tamper/fake-verifier cases), checks pre-KVM ELF64/CLI/regular-file/`EXIT_NO_KVM` guards, and executes live `/dev/kvm` runs (AC/DF/UMIP witness, `--nosmap`/`--noumip`, watchdog, preemption, TLB shootdown, XSAVE FPU isolation, VirtIO-Blk/Net/GPU/Input, Cap32, moved-page IPC, and 12 rogue fault modes).
- **`make verify-interlock`:** Runs [`tests/run_interlock_verify_test.aln`](../tests/run_interlock_verify_test.aln) `--require-lean`: kernel-checks the Init-only hardware sensor-interlock FSM proofs in [`bench/verify/interlock/InterlockFsm.lean`](../bench/verify/interlock/InterlockFsm.lean) (8 public / 12 total theorems, `#print axioms` audited) alongside compiled-vs-Lean 288-entry transition-table parity and a fail-closed one-byte tamper gate. Also run by `make verify`.
- **`make verify-os-ui`:** Runs [`tests/run_os_ui_access_test.aln`](../tests/run_os_ui_access_test.aln) `--require-lean`: evaluates the 34 Appendix D witnesses, domain boundaries, per-argument malformed-input fuzz and argument-swap mutations of the 18 desktop decision roots in [`lib/os_ui_access.aln`](../lib/os_ui_access.aln), checks the `AOSD1` golden vector and the Appendix B.2 vectors of [`lib/os_ui_profiles.aln`](../lib/os_ui_profiles.aln) (including the resident budget), byte-exact freshness of `bench/verify/os/AlienOsDesktopCert.lean` (emitted by [`lib/os_ui_cert.aln`](../lib/os_ui_cert.aln)), the AOSP1 cross-check negatives and the SHA-256 pins of the reviewed certificate and `OsAccessExtracted.lean`, then all 4 Lean 4 modules (`OsUiAccessExtracted`, `OsUiAccessSafety`, `OsUiAccessObligations`, `AlienOsDesktopCert`) via `bench/verify/run_verify.aln --verify-acr-file` (whole-module re-extraction; regenerate with `./bench/verify/run_verify.aln --alienfs-extract`), 3 gate negatives and 17 semantic mutations, each shown to change a literal counterexample and to fail proofs that compile on the unmutated kernel. See [AlienOS Desktop Shell Specification](ALIEN-OS-DESKTOP-SHELL-DESIGN.md).
- **`make test-os-desktop`:** Runs the same desktop suite without `--require-lean` (the Lean gate runs only when `lean` is installed).
- **`make verify-audio-rt`:** Runs [`tests/audio_rt/run_audio_rt_tests.aln`](../tests/audio_rt/run_audio_rt_tests.aln) `--lean-only --require-lean`: checks that `bench/verify/audio_rt/AdspCertificates.lean` equals the [`audio_rt.cert`](../lib/audio_rt/cert.aln) rendering of `bench/verify/audio_rt/AdspModel.lean.in` plus the four Wave 1 certified kernel sections (`audio_rt.cert_emit`) byte for byte, and that the delimited extracted region of `bench/verify/audio_rt/AdspHelpers.lean` equals the fresh `alien-lean` extraction of [`lib/audio_rt/voice_alloc.aln`](../lib/audio_rt/voice_alloc.aln) byte for byte (regenerate both with `bench/verify/audio_rt/gen_certs.aln --write`), after checking that both files satisfy all source rules, declare every required theorem (`voice_alloc_unique`, `voice_alloc_bounded`, `voice_alloc_steals_oldest`, plus the 48 shared-model and 12 Wave 1 per-kernel theorems), and match their frozen statement contracts `bench/verify/audio_rt/AdspContract.txt` (20 model negatives rejected, including weakened statements, a redefined definition, a hidden theorem, imports after a tab or behind a comment, an indented `variable`, a string literal that hides a comment marker, a definition declared after a tactic on the same line, a weakened theorem whose frozen statement sits in a `/--/` doc comment, `/-/- -/` comment-opener desync, glued comment openers (`//-`, `<--`), char/comment/operator/numeral token gluing, and Init-only commands) and `bench/verify/audio_rt/AdspHelpersContract.txt` (7 helper negatives rejected), then runs `run_verify.aln --verify-acr-file` on the exact checked private snapshots of both files with exact Lean 4.36.0 (161 public theorems total: 145 Init-only in `AdspCertificates.lean` + 16 importing `AlienPrelude` in `AdspHelpers.lean`, every one axiom-audited) and checks that injected `sorry`, dropped axiom reports, and broken proofs (a Lean error, not a timeout) are rejected on both files. Fails closed without `lean`.
- **`make verify-aliennet`:** Runs [`tests/run_os_net_access_test.aln`](../tests/run_os_net_access_test.aln) `--require-lean`, [`tests/run_aliennet_l2l3_test.aln`](../tests/run_aliennet_l2l3_test.aln), [`tests/run_aliennet_dns_test.aln`](../tests/run_aliennet_dns_test.aln), and [`tests/run_aliennet_test.aln`](../tests/run_aliennet_test.aln): the AlienNet decision kernel's runtime checks (all 44 roots, the 70 address-classification vectors, the redirect truth table, the witnesses), the URL grammar, the `AOSN1` encoder, decoder, and validator with its golden vectors, byte-exact freshness of `bench/verify/os/AlienOsNetCert.lean`, all 5 Init-only Lean 4 modules (`OsNetAccessExtracted`, `OsNetAccessSafety`, `OsNetAccessObligations`, `AlienOsNetCert`, `OsNetAccessBridge` proving `N17`) via `bench/verify/run_verify.aln --verify-acr-file` (regenerate `OsNetAccessExtracted.lean` with `./bench/verify/run_verify.aln --alienfs-extract`), mutation tests, ABI error-code registration against `os_sys`, L2/L3/UDP codecs and RX/TX normalization, DNS K11 validation and Section 5.4 classification, and the pure NetBroker core state machine and invariant tests; `make test-aliennet` runs all four runners without `--require-lean`. See [AlienOS Networking & Proven Egress Specification](ALIEN-OS-NETWORKING-DESIGN.md).
- **`make crypto-extract`:** Regenerates checked-in extracted crypto Lean 4 bridge modules (`bench/verify/crypto/*Extracted.lean`) from their `lib/` `.aln` sources via `run_verify.aln --crypto-extract`, then checks the ChaCha20/GHASH bridge with `check-chacha-ghash-extraction.aln --check`.
- **`make air-m*-selftest` / `air-m6-selfhost`:** Individual AIR milestone self-test gates (`air-m2-selftest`, `air-m3-selftest`, `air-m4b-selftest`, `air-m4b-jit-selftest`, `air-m5a-selftest`, `air-m5b-selftest`, `air-m6-selftest`, `air-m6-selfhost`).
- **`make update-bench-docs`:** Regenerates all 136 managed benchmark outputs (12 combined SVG charts under `docs/assets/bench-*.svg`, 120 responsive Light/Dark per-panel SVGs under `docs/assets/bench/`, plus auto-generated tables and highlights in [`README.md`](../README.md), [`docs/benchmarks.md`](benchmarks.md), [`docs/concurrency-guide.md`](concurrency-guide.md), and [`docs/ML-GUIDE.md`](ML-GUIDE.md)) from all 15 benchmark JSONs (`bench/results.json`, `bench/acr/conc_bench/results.json`, `bench/ml/results.json`, `bench/ml/results_a100_infer.json`, `bench/ml/results_a100_multigpu.json`, `bench/db/results.json`, `bench/web/results.json`, `bench/web/techempower/results.json`, `bench/web/mvc/results.json`, `bench/dw/results.json`, `bench/alien_os/{results,kvm_md_results,density_results}.json`, `bench/crypto/results.json`, and `bench/verify/verif_results.json`) via [`./tools/scripts/update-bench-docs.aln`](../tools/scripts/update-bench-docs.aln) (pure Alien, zero `python3`; run `PATH="$PWD/build:$PATH" ./tools/scripts/update-bench-docs.aln --check` to verify freshness).
- **`make sync-doc-links`:** Synchronizes shifted `#L<line>` source deep links and verifies all relative Markdown links (image embeds included) and `#anchor` fragments via [`./tools/scripts/sync-doc-links.aln`](../tools/scripts/sync-doc-links.aln) (pure Alien, zero `python3`; `./tools/scripts/sync-doc-links.aln --check` is wired into `make test`).
- **`make bootstrap`:** **One-time cold Stage-0 bootstrap** on a fresh Linux x86-64 host with no prebuilt `build/alien-compiler`. Uses `$(CC)` (C11) + `libm` once to compile [`tools/bootstrap/stage0_vm.c`](../tools/bootstrap/stage0_vm.c), bootstraps Stage-1 -> Stage-2 == Stage-3, then builds `tools`.
- **`make test-sanitizers`:** Runs [`tests/run_sanitizers_test.aln`](../tests/run_sanitizers_test.aln): compiles and validates C11 sources (`tools/bootstrap/stage0_vm.c`, AlienTouch core and the `ext/ml_mobile/` units, whose structural validator replays the container suite's fixtures) under `-Wall -Wextra -Werror` with ASan+UBSan, trapping UBSan, and Valgrind (`SAN_STRICT_FLAG=--strict` fails on missing optional tools).
- **`make check-test-hygiene`:** Runs [`tools/scripts/check-test-hygiene.aln`](../tools/scripts/check-test-hygiene.aln) (v2, `< 1 s`): audits compiler/web/browser/touch/mvc/audio_rt/multi_target execution wiring (plus the `ml_mobile` manifest), all Lean proofs across `bench/verify/**` and `lib/{browser,touch}/`, and `Makefile` `verify:` prerequisites.
- **`make stage0-smoke`:** Builds [`tools/bootstrap/stage0_vm.c`](../tools/bootstrap/stage0_vm.c) into a temporary directory with `$(CC)` and runs [`tests/stage0_t15_smoke.aln`](../tests/stage0_t15_smoke.aln) plus every `tests/stage0_t18*_parse.aln` smoke file against its expected output (prints `[SKIP] stage0-smoke: cc not found` when no C compiler is installed; wired into `make check`).
- **`make setup-deps`:** Runs [`./tools/scripts/setup-deps.sh`](../tools/scripts/setup-deps.sh) to install optional dev/test/verify/bench host dependencies (supports rootless `~/.local`).
- **`make check-deps` / `make deps`:** Runs [`./tools/scripts/setup-deps.sh`](../tools/scripts/setup-deps.sh) `--check` or `build/alien-runner deps` dependency preflight.
- **`make setup-git-merge`:** Registers [`tools/scripts/git-merge-derived.sh`](../tools/scripts/git-merge-derived.sh) in local git config as the `merge=alien-derived` driver for generated files (`src/xa_compiler_all.aln`, `src/xa_air_rt_x64_tmpl*.aln`, `docs/rendered/*/**`), resolving generated conflicts cleanly while keeping hand-written edits intact.
- **`make templates` / `make templates-check` *(aliases `air-m4b-templates*`)*:** Regenerate (or check the freshness of) the generated x86-64 runtime template shards `src/xa_air_rt_x64_tmpl_*.aln` from the live backend (through the shared content-hash derived cache, `$ALIEN_DERIVED_CACHE` or by default `<git-common-dir>/alien-derived-cache`, unless `NO_CACHE=1`; `templates-check` never consults the cache), rewriting only the shards whose bytes changed; `make templates` then runs `make assemble`. Run after changing the runtime, the AIR pipeline, or the x86-64 backend kit.
- **`make clean` / `make clean-cache`:** Removes `build` and `.xao_cache`; `clean-cache` removes `BUILD_CACHE_DIR`, `XAO_CACHE_DIR`, and the shared derived cache (`$ALIEN_DERIVED_CACHE`, else `<git-common-dir>/alien-derived-cache`) only if each is a plain directory carrying `.alien-cache-marker`. It refuses a cache path that is itself a symlink (a symlinked parent such as `~/.cache` is fine), `/`, `$HOME`, and the working tree or any directory containing it.

```bash
# Brand-new host with no prebuilt compiler (cold bootstrap, runs once)
make bootstrap
make test

# Everyday workflow once build/alien-compiler exists
make assemble     # after editing src/xa_*.aln
make all
make check        # full gate: test + examples + verify
```

### Building & Testing Without `make`

`make` itself ([`Makefile`](../Makefile)) is optional. Once `build/alien-compiler` exists, build each native tool with the command its Makefile rule runs: `build/alien-compiler --call <entry> --aln-file-arg tools/<source>.aln --out-elf build/<tool>`, where `<entry>` is the packed-ELF compiler entry named in that rule (`build/alien-eval` uses its own evaluator entry). The CLI builds `build/alien-runner` from [`tools/xa_run_tests.aln`](../tools/xa_run_tests.aln), which imports [`tools/xa_run_tests_lib.aln`](../tools/xa_run_tests_lib.aln) for the library suite manifests. Every gate runs through `build/alien-runner` (or [`./tools/xa_run_tests.aln`](../tools/xa_run_tests.aln) via `build/alien-run`):

```sh
# Build alien-runner (importing lib/*)
build/alien --lib-dir lib --file tools/xa_run_tests.aln --bin build/alien-runner

# Run gates without make (pure Alien, zero Python)
build/alien-runner [-j N|--jobs N] [--fast|--full] [deps|test|web|examples|verify|all|fuzz|summary-selftest]
# Or run the source script directly via alien-run:
PATH="$PWD/build:$PATH" ./tools/xa_run_tests.aln [-j N|--jobs N] [--fast|--full] [deps|test|web|examples|verify|all|fuzz|summary-selftest]
```

### Regression Corpus & `alien-test`

Regression cases live in [`tests/regress/`](../tests/regress/README) (`NAME.aln` + `NAME.expected`) and run inside `build/alien-test`. A first-line header `;; regress: modes=...` picks a subset of the modes `o1`, `o2`, `gc64k` (the `-O1` binary on a 64 KiB heap), `eval` (`alien-eval`), and `a64` (`--target aarch64-linux`, which mirrors the listed x86-64 modes: `-O1`, plus `-O2` when `o2` is listed and a 64 KiB heap rerun when `gc64k` is listed); a case that names an x86-64 compiled mode also runs `a64` unless it adds `noa64`.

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
- **`--work-dir <ABS>`:** Parent for a private per-run scratch directory. The runner removes its own scratch, not this directory or existing files in it.

> **Phase 6 (actors/TCP):** Requires `ALIEN_NODE_COOKIE` (16..256 bytes) in the environment. `make test` and `build/alien-runner` generate one automatically; invoke standalone runs with `ALIEN_NODE_COOKIE=$(head -c 24 /dev/urandom | od -An -tx1 | tr -d ' \n') build/alien-test`.
>
> **AArch64 runs:** checks that execute AArch64 binaries run natively on AArch64 hosts or under `qemu-aarch64`, and print `[SKIP]` when neither is available.

---

## 2. Dependencies & Optional Tools

### Kernel-Only Core vs. Dev Tooling & Stated Exceptions

- **Compiled Alien binaries and `alien-compiler`**: Require **only the Linux kernel** (x86-64; or AArch64 when targeting `--target aarch64-linux`). Zero `gcc`, zero `as`/`ld`, zero `libc`, zero Python.
- **Developer tooling (`alien-link --cache-dir`, `alien-test`, `alien-run`, `alien-runner`)**: Prebuilt zero-libc `build/alien*` binaries that additionally assume a POSIX shell and standard coreutils/findutils: `sh`, `find`, `stat`, `mkdir`, `touch`, `mktemp`, `timeout`, `sha256sum`, `realpath`, `id`, `getent`, plus `cat`, `grep`, `sed`, `awk`, and `sort`.
- **Two stated exceptions**:
  1. **One-time cold `make bootstrap`**: Requires a C11 compiler (`cc`) + `libm` once on a machine with no prebuilt `build/alien-compiler` to compile [`tools/bootstrap/stage0_vm.c`](../tools/bootstrap/stage0_vm.c).
  2. **`make verify` ([`./bench/verify/run_verify.aln`](../bench/verify/run_verify.aln))**: Requires **only `lean`** (zero `python3`: the verification harness, [`bench/verify/audit_verif.aln`](../bench/verify/audit_verif.aln), and [`bench/verify/opt_law_obligations.aln`](../bench/verify/opt_law_obligations.aln) are all pure Alien) and **fails closed (exit 1)** if `lean` is missing.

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
  - **Behavior when missing:** `[SKIP]` (the `0..238` opcode size check still runs)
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
  - **Behavior when missing:** Use `build/alien-runner [-j N\|--jobs N] [--fast\|--full] [deps\|test\|web\|examples\|verify\|all\|fuzz\|summary-selftest]` (or [`./tools/xa_run_tests.aln`](../tools/xa_run_tests.aln); pure Alien, zero Python)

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

To regenerate the Wave 7 Lean vector section from [`tests/web/w7_vectors.sexp`](../tests/web/w7_vectors.sexp), run [`tools/scripts/gen-w7-vectors.aln`](../tools/scripts/gen-w7-vectors.aln), or `bench/verify/run_verify.aln --gen-w7-vectors`, from the repository root with `build` on `PATH`. Add `--check` to compare without rewriting. Similarly, regenerate or drift-check the Wave 8 Lean vector section from [`tests/web/w8_vectors.sexp`](../tests/web/w8_vectors.sexp) via [`tools/scripts/gen-w8-vectors.aln`](../tools/scripts/gen-w8-vectors.aln) or `bench/verify/run_verify.aln --gen-w8-vectors [--check]`. `make check` runs both drift checks without requiring Lean.

- **Explicit skip reporting**: Every gate (`make deps`, `alien-test`, tool `--self-test`s, [`./bench/run_bench.aln`](../bench/run_bench.aln), [`./bench/verify/run_verify.aln`](../bench/verify/run_verify.aln)) prints detected optional tools first. A check whose optional tool is absent prints `[SKIP] <check>: <tool> not found`, is **never counted as `PASS`**, and is tallied in the summary (`alien-test` prints `PASS=n FAIL=m SKIP=k`; only real failures return a non-zero exit code). Whenever anything was skipped, the final headline reads `PASSED WITH N SKIPPED CHECKS` (never `ALL ... PASSED`).
- **Required pieces fail closed**: Missing `build/alien*` binaries, missing `alien-eval`, or a broken [`tests/regress`](../tests/regress/README) corpus (missing, empty, bad `modes=`, wrong exit code, or `--only` outside `0..23`) is always a `FAIL`. `make verify` / [`./bench/verify/run_verify.aln`](../bench/verify/run_verify.aln) exits non-zero if `lean` is missing.
- **`sys-exec` path trust model**: The builtin [`sys-exec`](api-reference.md#os-filesystem--process-syscalls) executes `argv[0]` verbatim when it contains `/`, and resolves bare program names **only** in `/usr/bin:/bin:/usr/local/bin` (never CWD or `$PATH`; failed exec exits `127` with a stderr diagnostic). Toolchain wrappers additionally probe `$HOME/.local/bin` via absolute paths, and **only** when both the file and directory are owned by the current user and not other-writable.

---

## 3. The `alien` CLI (`build/alien`)

The unified driver ([`tools/xa_cli.aln`](../tools/xa_cli.aln)) wraps compilation, JIT, sandboxing, optimization, formal verification, rendering, formatting, macro expansion, AIR emission, and the compile daemon.

### Mode Flags

- **`--file <path>`:** Input `.aln` source file to compile, execute, verify, render, format, or extract.
- **`--aln-manifest <path>`:** Manifest file listing `.aln` sources to compile, instead of `--file`.
- **`--assemble [dir]`:** Writes all compiler modules to `<dir>/xa_compiler_all.aln` (`dir` defaults to `.`), in the same order and byte format as `make assemble`. Run `build/alien --assemble src` from the repository root.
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
- **`--reader-self-test`:** Check all toolchain source readers against the compiler reader ([`tests/reader_corpus.aln`](../tests/reader_corpus.aln)).
- **`--verify`:** Verify pure compilation + Lean 4 extraction + Lean 4 kernel (`0 sorry`).
- **`--verify-native`:** Verify pure compilation + zero-dependency native certifying verifier (`alien-verify`).
- **`--native`:** Use native verifier backend with `--verify` (alias for `--verify-native`).
- **`--lean`:** Extract pure Alien `--file` to Lean 4 via `alien-lean`.
- **`--render <py\|js\|ts\|rust\|go\|erl\|cpp\|compact>`:** Render `--file` to human-readable Python/JS/TS/Rust/Go/Erlang/C++20 (with `;;` docblocks preserved) or compact 1-token Alien via `alien-render` (`swift` and `kotlin`/`kt` are available via standalone `alien-render --lang`).
- **`--fmt`:** Format/flatten `--file` (`let`->`let*`, `->>`, `cond`, `and`/`or`) via `alien-fmt`.
- **`--fmt-in-place`, `-i`:** Format `--file` in place (implies `--fmt`; requires a regular file).
- **`--fmt-check`:** Check if `--file` needs formatting (implies `--fmt`; exits non-zero on diff).
- **`--expand-macros`, `--macroexpand`:** Expand pure `defmacro` forms in `--file` via native sandbox (stdout or `--out <path>`).
- **`--no-macro-cache`:** Bypass both tiers of the [macro expansion cache](#macro-expansion-cache).
- **`--emit-air`:** Emit verified AIR-H IR for `--file` (stdout or `--out <path>`).
- **`--emit-air-l`:** Emit verified AIR-L IR for `--file` (stdout or `--out <path>`).
- **`--setup-git-diff <py\|js\|ts\|rust\|go\|erl>`:** Configure Git `diff.alien.textconv` + `.gitattributes` atomically.

### Target, Optimization, Verification & Output Flags

- **`--target <triple>`:** Target OS/arch (default `x86-64-linux`, or `aarch64-apple-darwin` on a [macOS Apple Silicon host](MULTI-TARGET.md#native-macos-apple-silicon-host-build)). All 10 canonical targets: `x86-64-linux` (`x86_64-linux`, `x86-64`), `aarch64-linux` (`arm64-linux`, `aarch64`), `aarch64-apple-darwin` (`aarch64-darwin`, `arm64-apple-darwin`, `arm64-macos`), `aarch64-apple-ios` (`arm64-ios`), `aarch64-apple-ios-sim` (`arm64-ios-sim`), `aarch64-linux-android` (`aarch64-android`, `arm64-android`, `android-arm64`), `x86-64-linux-android` (`x86_64-linux-android`, `android-x64`), `x86-64-pc-windows-msvc` (`x86_64-pc-windows-msvc`, `x86-64-windows`, `win64`), `wasm32-unknown-unknown` (`wasm32`, `wasm32-web`), and `wasm32-wasi` (`wasm32-wasip1`). See [Multi-Target Guide](MULTI-TARGET.md).
- **`--a64-lse` / `--no-a64-lse`:** Force ARMv8.1-A LSE atomics (`casal`/`ldaddal`/`swpal`) on (`--a64-lse`) or off (`--no-a64-lse`, baseline ARMv8.0 LL/SC) for any AArch64 target. Without either flag, LSE is auto-enabled on `aarch64-apple-darwin`, `aarch64-apple-ios-sim`, and `aarch64-apple-ios` with `--minos >= 16` (default `17.0`), and disabled (LL/SC) on `aarch64-apple-ios` with `--minos < 16`, `aarch64-linux`, and `aarch64-linux-android`. Also controllable via `ALIEN_A64_LSE=1` / `ALIEN_A64_LSE=0` (CLI flags override the environment variable).
- **`--fp-contract=<fast\|off>`:** `off` (default) preserves separate rounding for multiply and add or subtract. `fast` may fuse eligible single-use products with an addition or subtraction, changing the rounding of the result. Explicit FMA builtins fuse in either mode. XAO builds give `fast` its own cache key. JIT execution accepts `off` only.
- **`--acr`:** Opt into the first-party **ACR** M:N preemptive green-actor runtime (shorthand for `--runtime=acr`; default builds never invoke ACR and pay zero runtime overhead). ACR ELF builds honor `--caps`, `--check-contracts` and `-g` (statically checked capabilities, contract traps inside green actors, DWARF 4 over the unchanged image) and fail closed on `--trace` and `--profile`/`--profile-json`, which they cannot honor. On Apple targets (`aarch64-apple-darwin`, `aarch64-apple-ios`, `aarch64-apple-ios-sim`) `--acr` requires `--out-obj` (or `--link-*`) and builds a Mach-O object with the kqueue reactor and libSystem pthreads (iOS objects are always libraries); Android targets and `--lib` builds for `x86-64-linux` / `aarch64-linux` build an ELF64 object on the pthread runtime. These objects accept `--file`, `--lib`, `--lib-prefix`, `--emit-header`, `--emit-modulemap`, `--gc-size`, `--strict-types` and `-O2`. An `--acr --lib` library's `<pfx>alien_lib_shutdown()` joins every ACR thread before it returns `0` ([ACR Reference](ACR.md#4-cli-flags-and-runtime-configuration-knobs)). See [Concurrency Guide](concurrency-guide.md) and [ACR Reference](ACR.md).
- **`--runtime <stock\|acr>`, `--runtime=<stock\|acr>`:** Explicitly select the default OS-thread runtime (`stock`) or the opt-in M:N green-actor runtime (`acr`).
- **`--acr-workers <N>`, `--acr-workers=<N>`:** Set `ALIEN_ACR_WORKERS` for the driver-launched run (`1..64`). For a standalone binary, set that environment variable at launch; the flag is not embedded in the binary.
- **`--acr-coop`:** Omit preemption polls for ACR fairness ablations. Requires `--acr` and cannot be combined with `-O2`.
- **`--acr-rt-qos`:** Opt-in soft-real-time QoS build: stamps `lib/acr_qos.aln` enabled (requires `--acr`; runtime alternative is `ALIEN_ACR_RT_QOS=1`).
- **`--no-actor-fastpath`:** Disable [stock delegation](ACR.md#1-zero-stock-cost--repository-layout) for eligible actor-free x86-64 files under `--acr`.
- **`--bin`, `--out-elf <path>`:** Output ELF64 path (or a clang-linked Mach-O on a macOS host; default: temp file cleaned up after run).
- **`--out-obj <path>`:** Emit a relocatable object (`ELF64` `.o` on Linux/Android, `Mach-O` `.o` on Apple, `COFF` `.obj` on Windows) or a final `.wasm` module (`wasm32`); zero external tools.
- **`--lib`:** Library mode (valid with `--out-obj`/`--link-*`; implied and required on `aarch64-apple-ios*`). Exports `(export-c ...)` symbols plus the 5 lifecycle exports.
- **`--lib-prefix <ident>`:** ASCII C identifier prefix for the 5 library lifecycle exports (`<pfx>alien_*`).
- **`--wasm-no-eh`:** `wasm32`: emit no exception handling (no tag section, `try`, or `throw`; Alien errors trap with `unreachable` while keeping `alien_last_error`; a host exception thrown out of an `extern-c` import requires `alien_wasm_reset()` from top level before reuse).
- **`--wasm-no-simd`:** `wasm32`: emit no `v128` types or `0xFD` SIMD opcodes (runtime copies scalarized to `i64` pairs; loops stay scalar; explicit vector ops fail closed).
- **`--wasm-no-tail-call`:** `wasm32`: emit `call` + `return` instead of `return_call` / `return_call_indirect` (self tail loops keep constant stack; other tail-call chains use the host stack).
- **`--wasm-compact`:** `wasm32`: 192 KiB shadow stack, 4 KiB output buffer, 64 KiB FFI arena, and 64 KiB default nursery (explicit `--gc-size` still overrides).
- **`--wasm-strip`:** `wasm32`: omit the custom `name` section.
- **`--wasm-min-pages <N>`:** `wasm32`: initial linear memory floor in 64 KiB pages, `1..65536` (default `min(128, max-pages)`; actual initial pages = `max(image pages, N)`).
- **`--wasm-max-pages <N>`:** `wasm32`: linear memory maximum in 64 KiB pages, `1..65536` (default `4096` = 256 MiB; e.g. `32768` = 2 GiB).
- **`--wasm-import-memory`:** `wasm32-web` only: import non-shared `env.memory` with certified `(init-pages, max-pages)` limits and omit section 5 (no defined memory).
- **`--wasm-embedded`:** `wasm32`: shorthand for `--wasm-no-eh --wasm-no-simd --wasm-no-tail-call --wasm-compact --wasm-strip --wasm-min-pages 1` (needs no exception-handling, SIMD, or tail-call Wasm proposal).
- **`--emit-header <path>`:** Emit a deterministic C99/C++ header for lifecycle and `(export-c ...)` symbols.
- **`--emit-modulemap <path>`:** Emit a Clang/Swift `module.modulemap` for the `--emit-header` header.
- **`--android-api <N>`:** Android API level (`21..99`, default `26`) for NDK linking.
- **`--minos <ver>`:** Apple `LC_BUILD_VERSION.minos` (`major.minor[.patch]`, Apple targets only).
- **`--sdk-version <ver>`:** Apple `LC_BUILD_VERSION.sdk` (`major.minor[.patch]`, Apple targets only).
- **`--link-exe <path>`:** Emit a temp `.o` and link a native executable via host `cc`.
- **`--link-shared <path>`:** Emit a temp `.o` (`--lib`) and link a shared library (`.so`/`.dylib`/`.dll`) via host `cc` (NDK clang on Android; `lld-link`/`link.exe` on Windows; unsupported on `wasm32`).
- **`--soname <name>`:** ELF `DT_SONAME` for `--link-shared` (Linux and Android only; `1..255` bytes of `[A-Za-z0-9._+-]`, passed as `-Xlinker -soname -Xlinker <name>`). Android links default the soname to the `--link-shared` file name and always add `-Wl,-z,noexecstack` (non-executable `PT_GNU_STACK`) and `-Wl,-z,text` (a link error instead of `DF_TEXTREL`); only `(export-c ...)` and the 5 lifecycle symbols are `GLOBAL`, every `rt_*` / `xa_*` runtime symbol stays `LOCAL`.
- **`--link-staticlib <path>`:** Emit a temp `.o` (`--lib`) and archive a static library (`.a`/`.lib`) via host `ar` (`llvm-ar rcsD --format=darwin` on non-macOS Apple cross-builds).
- **`--link-lib <name>`:** Repeatable library name (`-l<name>`) forwarded to `--link-exe`/`--link-shared`.
- **`--link-dir <dir>`:** Repeatable library search directory (`-L<dir>`) forwarded to `--link-exe`/`--link-shared`.
- **`-O1`, `--O1`:** Default fast optimization tier (full AIR-H/AIR-L optimizer and register allocator).
- **`-O2`, `--O2`:** Release optimization tier (AST CSE/SRA/BCE/inlining, FBIP reuse, known-closure specialization, running GC-slot counts).
- **`-g`, `--debug-info`:** Add DWARF 4 debug info to x86-64 and AArch64 Linux output (static ELF, `--out-obj`, `--link-*`): `.debug_line` rows at every function entry and, on x86-64 static ELF, at every change of source line inside a function (so `gdb next`/`step` and `perf report --sort srcline` work by statement), `.debug_info` subprograms with x86-64 parameter locations (`gdb info args`), `.debug_frame` unwind rules for every Alien and runtime frame (x86-64 callee-saved registers included), and source-named symbols, so `gdb`, `addr2line` and `perf --call-graph=dwarf` work. Code and data bytes stay identical; other targets reject `-g` for now (see [DEBUG-INFO.md](DEBUG-INFO.md)).
- **`--debug-prefix-map OLD=NEW`:** With `-g`, write source paths that are `OLD` or start with `OLD/` as starting with `NEW` (repeatable; the first match wins; a relative `OLD` is taken relative to the current directory), e.g. `--debug-prefix-map "$PWD=."` or `--debug-prefix-map .=.` for builds that do not depend on the build directory (a value splits at its first `=`, so use `.=.` when the directory's path may contain `=`; see [DEBUG-INFO.md](DEBUG-INFO.md#7-paths--reproducible-builds---debug-prefix-map)).
- **`--shake` / `--no-shake`:** Dead-code elimination (tree-shaken ELF64) is on by default; `--no-shake` disables it. Dropped user definitions are still validated (compile-time name/arity checks, static types and `--strict-types` rules), so shaking never hides an error that `--no-shake` or `--jit-aln` reports.
- **`--caps <list>`:** Restrict static capabilities: `none`, `all`, or a comma list of `io`, `fs-ro`, `fs-rw`, `fs`, `net`, `exec`, `actors`, `jit`, `try`, `ffi` (unknown names are an error).
- **`--check-contracts`:** Enable runtime `requires`/`ensures` contract checks (both targets; rejected with `--xao-cache`, `--jit-aln`, `--eval-fast`, `--compile-daemon` and the daemon controls).
- **`--verify-ir`:** Check lowered user AIR and run the native backend's post-register-allocation checks for x86-64 or AArch64 ELF, native objects, and XAO. Privileged AIR is rejected, including modules that require native FFI privilege. XAO uses separate cache keys, and `--fast` uses the cold compiler. JIT, ACR, and Wasm are not supported.
- **`--no-typecheck`:** Skip offline static type checking and type-inference rounds for fast scripting/JIT iteration (see [`--no-typecheck` Reference](#--no-typecheck-reference--compatibility)).
- **`--check-only`:** Run every compile check on `--file` / `--aln-manifest` (reader, macros, name/arity, static types, `--strict-types`, `!T` uniqueness, `--caps`, code generation) into a private temporary directory, discard the artifact and never run it. Prints `Checked <file> (no errors, no artifact) in <ms> ms` (or `{"ok":true,"stage":"check",...}` with `--json`) and exits `0`, or the compiler diagnostic and a non-zero exit. Rejected with `--bin`/`--out-elf`, `--out-obj`, `--link-*`, `--run`, `--acr`, `--lib`, `--assemble` and non-compile modes.
- **`--strict-types`:** Require explicit type annotations on all top-level user defs and forbid implicit/explicit `any`, bare containers/generics, and unconstrained untyped lambdas (see [`--strict-types` Reference](#--strict-types-reference--compatibility)).
- **`--opt`:** Run proof-carrying E-Graph AST optimizer (`alien-opt`) before compile or verify.
- **`--opt-laws <path>`:** Custom agent rewrite laws file for `--opt` (disallowed with `--verify` / `--verify-native`).
- **`--opt-stats`:** Pass `--stats` to `alien-opt` and print OPT summary before compile.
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
- **`--trace <fn>`:** Trace calls to function `<fn>` (or `"*"` for all functions) during compiled execution.
- **`--max-bytes <N>`:** Sandbox heap limit in bytes (defaults: `--eval-fast` `1048576`, `--sandbox`/`--safe-jit` `4194304`).
- **`--max-steps <N>`:** Sandbox fuel/step limit (default: `1000000`).
- **`--timeout-ms <N>`:** Wall-clock timeout in milliseconds for `--safe-jit` (default: `5000`).
- **`--lib-dir <dir>`:** Additional trusted search root for `(import ...)` modules.
- **`--xao-cache <dir>`:** Incremental `.xao` object cache via `alien-link`.
- **`--auto-xao`:** Auto incremental `.xao` cache in `<entry_dir>/.alien_xao_cache`. Cannot be combined with `--aln-manifest`.
- **`--xao-linker <path>` / `--workers <N>`:** Override `alien-link` binary path / parallel compile workers for `--xao-cache`.
- **`--compiler`, `--native-compiler <path>`:** Native Stage-2 compiler binary (auto-probes `alien-compiler`, `xa_stage2`).
- **`--`:** End of options; arguments after `--` are rejected by `alien` (use `--args` for function arguments).

### Execution Flags (`--run` / `--call` / `--jit-aln`)

- **`--run`, `--call <fn>`:** Exported function to invoke on the compiled binary or JIT. A compiled program that exports `(def xa-cli-main () ...)` owns its argv and ignores `--call`, so `--run <fn>` naming another top-level function of such a `--file` is rejected instead of silently running `xa-cli-main` (use `--run xa-cli-main`, or `--jit-aln` to call `fn`).
- **`--args <sexp>`:** S-expression argument list for `--run`/`--call` (e.g. `'("hello" 42)'`).
- **`--file-arg <path>`:** Pass raw file contents as a string argument to `--run`/`--call`.
- **`--aln-file-arg <path>`:** Pass parsed Alien forms from file as an argument to `--run`/`--call`.
- **`--raw`:** Print raw string return value (no S-expression quoting).
- **`--format-program`:** Format returned Lisp forms as a readable program.
- **`--bench <N>`:** Run benchmark loop `N` iterations.
- **`--gc-stats`:** Print GC statistics.
- **`--gc-size <bytes>`:** Override semispace GC nursery size in bytes (`1..4294967296`, clamped to 64 KiB..1 GiB, rounded up to 4 KiB on x86-64 / 64 KiB on AArch64). Also propagates at compile time into staged `--out-elf` executables (both direct and XAO builds) and scales the old-gen VA ring reservation (`clamp(semi * 16, 4 MiB, 1 GiB)`, override with `ALIEN_OLD_VA_CAP=<bytes|0>`).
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

Standalone ELF64 executables produced by Alien (for programs that do not define their own [`xa_cli_main`](../src/xa_comp_mod_mir.aln#L903)) accept the following runtime flags directly:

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

**Standalone ELF size budget:** The CLI regression suite caps a stock `main` that prints `hello, world` at 200,000 bytes on x86-64 `-O1`, 208,000 bytes on x86-64 `-O2`, and 171,000 bytes at either tier on AArch64. This includes the generic dispatcher, `--call`, and runtime telemetry. An exported `xa-cli-main` owns its command line and does not need the generic dispatcher. When a standalone program mentions `xa-jit-call` but has no embedded compiler, the linker retains the usual argument checks and missing-compiler diagnostic, not the implementation for running compiled JIT units. x86-64 `-O2` retains the existing runtime layout to avoid a measured instruction-cache regression from removing those routines. The opt-in ACR linker also retains its existing layout.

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

[`tools/scripts/alien-flamegraph.aln`](../tools/scripts/alien-flamegraph.aln) is the zero-dependency front end over the pure [`prof`](../lib/prof.aln) core: it reads Alien `--profile-json`, `--profile` and `--trace` output, `--gc-stats` lines, folded stacks (`root;child;leaf 42`) or `perf script` text, prints a hotspot table (or one `--json` object) and writes a self-contained SVG.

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

- **Profiles**: folded stacks and `perf script` samples render as an interactive flamegraph (click to zoom, Search to highlight; `--no-js` drops the script and keeps the tooltips). `--profile-json` and `--profile` report inclusive cycles of the 25 hottest functions only (no call edges or self time), and `--trace` gives exact call counts, so those three render as a flat hotspot chart. `--perf` names user frames through the binary's own `BTBL` backtrace table (`[alien-rt]` marks runtime code) and falls back to instrumentation with a `[SKIP]` line when `perf` (or `$ALIEN_PERF`) is missing.
- **Diffs**: `--diff BEFORE AFTER` subtracts self weights of two hierarchical profiles (inclusive weights otherwise) and `--normalize` scales BEFORE to the AFTER total. Two profiles whose weight units differ (`cycles`, `ns` or `samples`, for example a `--profile-json` capture against folded stacks) are refused with exit status `1`.
- **Untrusted names**: each frame name is cleaned once (C0, DEL and C1 control characters become `?`, invalid UTF-8 becomes U+FFFD, names longer than 1024 bytes are cut, a leading UTF-8 byte order mark is ignored) and all SVG text is XML-escaped, so symbol names cannot inject markup or terminal escape sequences. Inputs never raise: counters are capped at 2^59, stacks deeper than 256 frames fold into one `[+N frames]` frame, and the ELF symbolizer bounds every table walk and name scan.
- **I/O and exit codes**: `--in -` reads stdin, but `alien-run` gives its scripts an empty stdin, so pipe into the binary that `build/alien-run --build-only tools/scripts/alien-flamegraph.aln` prints. With `--out -` the SVG is the only stdout output (tables and the profiled program's stdout move to stderr), so it cannot be combined with `--json`. SVG and `--save` files are written atomically and a symlinked destination is refused. Exit status is `0` on success, `1` for unreadable, malformed or mismatched input or a failed build or run, and `2` for usage errors.

---

### Macro Expansion Cache

On Linux, `alien --file` and direct `--jit-aln` can reuse native sandbox expansions. The source-tooling modes `--opt`, `--lean`, `--render`, `--verify`, and `--expand-macros` share the cache. The compiler still applies the requested optimization, type checking, and capability checks to the compiled program. XAO builds and sandboxed JIT keep their own expansion paths.

1. **Imported module tier.** The CLI caches eligible private-macro modules with no imports or whose transitive imports each resolve to a single macro-free module, including dependencies already expanded by this tier. The key includes only the target and those dependencies; the compiler returns just the expanded target, or the CLI leaves it intact for whole-program expansion.
2. **Whole-program tier.** If macros remain, the CLI caches the expansion of the complete source or ordered import bundle. A hit uses native SHA-256 verification and does not launch an expansion subprocess. The compiler or JIT still has to build the expanded program.

The cache key includes the source bytes, entry kind, runtime mode (`acr` vs `stock`), cache format version, and a compiler fingerprint. The fingerprint combines the compiler's resolved path, stat tuple, and full SHA-256 digest (cached in a private `comp_*.sha256` sidecar for large binaries). Use `--no-macro-cache`, `NO_CACHE=1`, or `ALIEN_NO_MACRO_CACHE=1` when bypassing the cache or modifying a wrapper's dependencies.

Each payload and SHA-256 sidecar uses mode `0600` inside a private mode-`0700` directory. Unsafe or symlinked paths are bypassed. Use a cache location whose ancestors you trust. Missing or corrupt entries are rebuilt, and successful writes prune the cache to about 512 entries and remove abandoned staging files older than a day.

The directory is `ALIEN_MACRO_CACHE` if set, then `ALIEN_DERIVED_CACHE/macros` (the default for Makefile recipes), then `XDG_CACHE_HOME/alien-macros`, then `$HOME/.cache/alien-macros` (falling back to `$HOME/.alien-macros` and `$XDG_RUNTIME_DIR/alien-macros` if an earlier default directory is unavailable or fails safety checks). A relative `ALIEN_MACRO_CACHE` or `ALIEN_DERIVED_CACHE` disables the cache; a relative `XDG_CACHE_HOME` is ignored. The CLI creates only the leaf, plus the immediate parent for the derived cache and `$HOME/.cache` defaults if needed. Use `--no-macro-cache`, `NO_CACHE=1`, `ALIEN_NO_MACRO_CACHE=1`, `ALIEN_NO_DERIVED_CACHE=1`, or `ALIEN_SCRIPT_NO_CACHE=1` to bypass reads and writes. Make also bypasses the macro cache whenever `NO_CACHE` is not `0`. `make clean-cache` removes marked macro entries in its shared derived cache; it does not remove a standalone override or the user-cache default.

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
- **Supported compile flags**: `--fast` supports the full daemon compile flag set (`-O1`, `-O2`, `--shake`/`--no-shake`, `--caps`, `--check-contracts`, `--trace`, and per-request `--no-typecheck` / `--strict-types`) and falls back cleanly to a cold compile when ineligible (e.g. `--profile*`, `--gc-size`, `--xao-cache`, `--target aarch64-linux`). `--eval-fast` likewise accepts per-request `--no-typecheck` or `--strict-types`, and fails closed on build-only flags it cannot apply (`--check-contracts`, `--trace`, `--profile*`, `-O2`, `--target aarch64-linux`, `--shake`/`--no-shake`). The daemon controls (`--daemon-start`, `--daemon-stop`, `--daemon-status`) build nothing, so they reject those flags and any restrictive `--caps` too: pass build flags per request on `--fast`.
- **Socket & process isolation**: Uses a private per-user mode-`0700` `--daemon-dir` and **generation-pinned bounded Unix socket FDs**. `--eval-fast` executes in a subprocess-isolated sandbox guarded with `prlimit`/`timeout`.
- **Lazy sibling resolution**: Sibling tool binaries are resolved lazily via `/proc/<pid>/exe`.
- **Source-path resolution**: `--fast` resolves relative source paths from the **invoking checkout**, not the daemon's startup directory.
- **Compiler upgrades**: `--fast` and `--eval-fast` compare the running daemon's compiler identity (device, inode, size and mtime) with the selected compiler before every request. After rebuilding or replacing `build/alien-compiler`, `--fast` builds cold and `--eval-fast` fails closed instead of evaluating with the stale build, until you stop and restart the daemon (`build/alien --daemon-stop && build/alien --daemon-start`).
- **Batch stdin mode**: `--compile-daemon` with `--daemon-input <file>` drives the native compiler's batch compile daemon over stdin. Every batch request is built with the default flags (x86-64, `-O1`, shaken, all capabilities), so a restrictive `--caps`, `--check-contracts`, `--trace`, `--profile*`, `-O2`, `--target aarch64-linux` or `--no-shake` is rejected rather than silently dropped; `--no-typecheck`, `--strict-types`, `--gc-size` and `--gc-stats` still apply.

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
- **`--out-elf <path>`:** Output static ELF64 binary path.
- **`--compiler <path>`:** Path to `alien-compiler`.
- **`--cache-dir <dir>`:** Incremental `.xao` cache directory.
- **`--target <x86_64-linux\|aarch64-linux>`:** Target architecture of the `XAO7` objects and output binary (default `x86_64-linux`).
- **`--workers <0..64>`:** Parallel compile worker count.
- **`--bss-size <N>`:** Override `.bss` size.
- **`--strict-types`:** Compile user units with `--strict-types` (uses isolated cache keys; mutually exclusive with `--no-typecheck`).
- **`--no-typecheck`:** Compile user units with `--no-typecheck` (uses isolated cache keys; mutually exclusive with `--strict-types`).
- **`-O2` / `--O2`:** Compile x86-64 user and stdlib units with `-O2` optimizations (isolated cache key; mutually exclusive with `--acr-coop`).
- **`--acr` / `--acr-coop`:** Compile and link x86-64 units with the ACR green-actor runtime (preemptive or cooperative; caches `_runtime_acr_<sha>.xao2` once per compiler; `--acr-coop` is mutually exclusive with `-O2`).
- **`--json`:** Emit single-line JSON status/diagnostics.
- **`--self-test`:** Run built-in linker verification suite.
- **`--help`:** Print usage.

### Authenticated Cache Formats & Compiler-Derived Interfaces

- **Artifact formats**: Incremental artifacts use HMAC-SHA256-authenticated **`XSG8`**, **`XAO7`** (carrying `BTBL` backtrace symbol tables and non-user code barriers on both targets; a unit with `&` borrow parameters or checked borrowing externs is written as **`XAO8`**, the same 20 sections plus the `UNIQ_BORROW` / `UNIQ_BORROW_CHECKED` mask tables behind a 100-byte header, and every other unit stays byte-identical `XAO7`), **`XPL2`**, and **`XIF1`** containers with per-unit prelude slices (`.xpu`), narrow imported-module `.xme` cache keys, full SHA-256 macro-cache keys, and an explicit target-architecture tag. `--xao-cache` / `--auto-xao` resolve imported files as separate units (no single-file bundle concatenation) and support `--strict-types`, `--no-typecheck`, and (on x86-64) `-O2` and `--acr` / `--acr-coop` (rejecting `--shake`, `--caps`, `--check-contracts`, `--acr-rt-qos`, `--profile*`, and `--trace`).
- **Isolated unit parsing & exported macros**: Every module unit is parsed in isolation. Only exported macros are generated across units; macro helper aliases use the `__xam_p<digits>_` prefix with separate private/public helper maps and a dedicated type map. The authenticated `.xme` expansion also records which vector literal occurrences share a source object, so re-reading the cache preserves that identity without merging distinct equal literals.
- **Compiler-derived interfaces (`XIF1`)**: Each module's interface (`struct`/`data` definitions, explicit affine uniqueness `!T`, parameterized containers `(vec T)`, `(list T)`, `(pvec T)`, `(map K V)`, `(pair A B)`, `(!vec T)`, `(!map K V)`, nullable `(? T)`, fixed-arity `(tuple T1 T2 ...)`, parameterized `(future T)`, multi-value `-> (values T1 T2 ...)`, explicit function-level type and effect parameters `(def (name a b !e) ... !e)`, effect-annotated `(fn (A ...) R eff)` function types, `(type ...)` aliases, and explicit typed signatures) is derived by the compiler itself and enforced across `.xao2` module boundaries. Cross-module `struct`/`data`/`match` usage, effect-polymorphic HOFs without `!dyn`, uniqueness (`UNIQ_EXPORT`/`UNIQ_CHECKED`), read-only borrows (`UNIQ_BORROW` lines publish a function's `&` parameter mask, `UNIQ_BORROW_CHECKED` lines record the masks a unit's callers relied on, and the link fails with `cross-unit &borrow contract mismatch` when a callee stopped publishing one), and static type/arity errors behave identically to a whole-program build: the linker replays the whole-program `data` tag-base allocation over every unit's interface metas in manifest order and pins (`__xa_data_base`) each unit whose isolated bases differ, re-deriving pinned interfaces from their pins alone before any sibling refinement, so colliding ADT name hashes in different units (even with mutual or chained field references) never share a discriminant range. **Inferred-only types are not exported**, so on both targets a call to an untyped function of another unit receives its return values dynamically (any `values` arity). (`--xao-cache` and `--auto-xao` forward both `--no-typecheck` and `--strict-types` to `alien-link`.)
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
build/alien --file bench/mini_alien.aln --render py --annotate
build/alien --file examples/hello_pure.aln --render ts
build/alien --file your_app.aln --render compact --render-out app_compact.aln  # --out also works

# Standalone alien-render (9 human targets + compact)
build/alien-render --file app.aln --lang rust --annotate --out app_review.rs --stats
build/alien-render --file app.aln --lang cpp --out app_review.cpp
build/alien-render --lang swift examples/touch/counter.aln
build/alien-render --lang kotlin examples/touch/counter.aln
```

### Supported Targets & Options

- **Targets (`--render` / `--lang`)**:
  - `py` (`python`): PEP 484 typed Python
  - `js` (`javascript`): JSDoc JavaScript
  - `ts` (`typescript`): TypeScript
  - `rust` (`rs`): Rust-style view
  - `go` (`golang`): `gofmt`-clean Go with sealed-interface ADTs, generics, and multi-value returns
  - `erl` (`erlang`): Idiomatic Erlang with `-module`/`-export`/`-record`, tagged-tuple ADTs, single-assignment scoping, and native `spawn`/`!`/`receive ... after` actors
  - `cpp` (`c++`, `cxx`): C++20 with `::` namespaces, `std::variant` ADTs, `std::optional`, `std::get_if` matching, and a selective `AlVal`/`AlSym`/`AlPid` prelude
  - `swift`: Idiomatic Swift with `struct`/`enum` ADTs, `Int64`/`Double`/`String` types, `switch` matching, and `///` doc comments (available via standalone `alien-render --lang swift`)
  - `kotlin` (`kt`): Idiomatic Kotlin with `data class`/`sealed interface` ADTs, `Long`/`Double`/`String` types, `when` matching, and `//` doc comments (available via standalone `alien-render --lang kotlin` / `kt`)
  - `compact` (`alien`): Canonical 1-token Alien (`--render compact` only canonicalizes provably identical aliases)
- **Docblock preservation**: All nine human targets automatically preserve contiguous Alien `;;` docblock comments directly above top-level and module-level declarations as native doc comments (`#` in Python, `/** ... */` in JS/TS, `///` in Rust, C++20, and Swift, `//` in Go and Kotlin, `%%` in Erlang), while ignoring file banners and `;;; ====` section dividers.
- **Options**: `--annotate` emits original Alien signature comments (`# Alien:` / `// Alien:` / `% Alien:` / `; Alien:`) above top-level definitions; `--stats` prints renderer statistics; `--self-test` runs Python `ast.parse`, Node `--check`, `gofmt -e`, `erlc`, `g++ -std=c++20 -fsyntax-only` (when present), structural Erlang, Swift, Kotlin, docblock, and compact round-trip checks (skipping missing optional tools with `[SKIP]`).

### Semantics-Preserving Review Helpers

Rendered Python/JS/TS/Rust/Go/Erlang/C++20/Swift/Kotlin (plus `compact`, all 10 targets) preserves Alien's exact evaluation semantics and complete typing syntax for code review, including generic `data`/`struct`, `(pvec T)`, `(!vec T)`, `(!map K V)`, nullable `(? T)` (`T | null` in TS, `Option<T>` in Rust), fixed-arity `(tuple T1 T2 ...)`, parameterized `(future T)`, multi-value `(values T1 T2 ...)` and typed `bind`/`mv-let`, typed `lambda` parameters and `-> RetType`, explicit function-level type and effect parameters `(def (name a b !e) ... !e)`, 3-arg `(fn (A ...) R eff)` function types, the exact numeric types `int` and `num`, `trait` declarations with `:super` supertraits and inherited default methods, concrete and parameterized `impl` blocks, `(type ...)` aliases, inline modules, `par-let`/`future`/`pmap-vec`/`pfold`, `!caps`/`!dyn`/`!unique`, inline refinements, and contracts:

- **Safe stdlib lookup helpers ([`al_map_get_or`](../tools/render/xa_render_py_js_ts_rust_expr.aln#L496), [`al_vec_get_or`](../tools/render/xa_render_py_js_ts_rust_expr.aln#L509), [`al_list_head_or`](../tools/render/xa_render_py_js_ts_rust_expr.aln#L516))**: Emitted for the 6 pure stdlib helpers ([`map-get-or`](api-reference.md#safe-container-lookups--pure-parse-embedded-stdlib-6), [`get-or`](api-reference.md#safe-container-lookups--pure-parse-embedded-stdlib-6), [`vec-get-or`](api-reference.md#safe-container-lookups--pure-parse-embedded-stdlib-6), [`pvec-get-or`](api-reference.md#safe-container-lookups--pure-parse-embedded-stdlib-6), [`list-head-or`](api-reference.md#safe-container-lookups--pure-parse-embedded-stdlib-6), [`try-parse-lisp`](api-reference.md#safe-container-lookups--pure-parse-embedded-stdlib-6)) with runtime container/index type guards matching Alien's strict error semantics (preserving `nil` values when a map key is present and supporting negative vector indices).

- **Truthiness ([`al_truthy`](../tools/render/xa_render_py_js_ts_rust_expr.aln#L355) / [`alTruthy`](../tools/render/xa_render_go_forms.aln#L1170))**: Only `nil` is falsy (`0`, `""`, and empty containers are truthy).
- **Floored integer division ([`al_div`](../tools/render/xa_render_py_js_ts_rust_expr.aln#L529), [`al_mod`](../tools/render/xa_render_py_js_ts_rust_expr.aln#L538))**: `/` and `mod` match Alien's floored division semantics rather than host truncation.
- **Structural equality ([`al_equal`](../tools/render/xa_render_py_js_ts_rust_expr.aln#L446))**: Preserves structural [`equal`](api-reference.md#predicates--equality) comparisons.
- **Negative indexing**: [`at`](api-reference.md#1-1-token-type-directed-polymorphic-operations) preserves negative-index access.
- **61-bit fixnum wrap ([`al_wrap`](../tools/render/xa_render_py_js_ts_rust_expr.aln#L425))**: [`fx+`](api-reference.md#7-unchecked-61-bit-fixnum--bitwise-operations-16), `fx-`, `fx*`, and `fxshl` wrap at 61 bits.
- **Closed unions, typed actors, typed `&rest`, multi-parameter traits, and structural records**: `(or T1 T2 ...)` renders as PEP 604 `T1 | T2` in Python, parenthesized JSDoc alternatives, a TypeScript union, Rust `AlienVal<(T1, T2)>`, an Erlang `-type`, and `any`/`AlVal` plus a `/* T1 | T2 */` alternatives comment in Go and C++20 (nested unions flatten, because block comments do not nest). `(pid M)` keeps its message type as `Pid[M]`/`Pid<M>`/`AlPid[M]`/`AlPid<M>` and erases to `pid()` in Erlang. A typed `&rest (xs (list T))` becomes the target's own variadic (`*xs: T`, `...xs`, `xs ...T`) and collapses into one tail argument where the target has none (`Vec<T>` in Rust, `const std::vector<T>&` in C++20, a single list in Erlang), with call sites packing the trailing arguments to match. Multi-parameter traits, `:where` constraints, associated types `(:type Elem)` / `(Elem c)`, and return-only witness calls render across all 10 targets with erasure-collision detection; structural `(record ...)` / `(!record ...)` types render with typed TypeScript accessors (closed `AlRecord<{...}>`, open `ReadonlyMap<unknown, unknown>`, absent optional reads returning `null`, presence-based `get-or`), Python `Annotated[dict[_AlSym, Any], ...]`, Rust `HashMap<Val, Val>`, and Go `map[any]any`.
- **Idiomatic read-only borrow views (`&T`)**: Non-compact targets render `&T` borrow parameters using native read-only views (`tools/render/xa_render_t21.aln`): Rust `&[T]` / `&HashMap<K, V>` / `&HashMap<Val, Val>` (for `(&record ...)`) / `&Strbuf` / `&T` with call-site `&arg`, bare re-lending, and negative-index-safe `al_vec_ref` slice indexing; C++20 `const T&`; TypeScript `readonly T[]` / `ReadonlyMap<K, V>` / `Readonly<...>`; Python `Sequence[T]` / `Mapping[K, V]` (importing from `collections.abc` when used); Go and Erlang keep their native collection types and emit a `&borrow:` comment line; Swift and Kotlin keep their native read-only types; `compact` preserves every `&` spelling verbatim.
- **Collision-free identifiers**: Distinct Alien identifiers never collapse under sanitization (e.g. `foo-bar` and `foo_bar` render as `foo_bar` and `foo_bar_2`).
- **Float literals**: Rendered as native host float literals in `py`/`js`/`ts`/`rust`/`go`/`erl`/`cpp`/`swift`/`kotlin` (with helper constants for non-finite values where required) and preserved verbatim in `compact`.

### Incremental `docs/rendered/` Multi-Language Views (`make render-src`)

[`./tools/scripts/render-src.aln`](../tools/scripts/render-src.aln) (executable pure-Alien script, invoked automatically by `make all` unless `NO_RENDER=1`, or directly via `make render-src`) keeps [`docs/rendered/`](rendered/)`{py,js,ts,rust,go,erlang,cpp,swift,kotlin}/` (all 9 languages by default, overridable via `$RENDER_LANGS` or `--langs`) synchronized with every modular `.aln` source file (`src/xa_*.aln` excluding assembled [`src/xa_compiler_all.aln`](../src/xa_compiler_all.aln), `tools/xa_*.aln`, `tools/render/xa_*.aln`, `lib/*.aln`, and `examples/*.aln`):

```bash
make render-src                                            # incremental rerender (RENDER_JOBS=4, all 9 languages)
PATH="$PWD/build:$PATH" ./tools/scripts/render-src.aln --force -j 8             # force all 9 languages
PATH="$PWD/build:$PATH" ./tools/scripts/render-src.aln --langs "py go erlang"    # render a subset (or set $RENDER_LANGS)
NO_RENDER=1 make all                                       # skip docs/rendered/ during build
```

Change detection hashes both the source `.aln` file and `build/alien-render` into `.build_cache/render-stamps/`, skipping unchanged files and atomically rewriting only modified ones.

### Git Human-Readable Diffs (`--setup-git-diff`)

Configure Git so `git diff` renders `.aln` changes in Python, JS, TS, Rust, Go, or Erlang automatically:

```bash
build/alien --setup-git-diff py --dry-run   # preview config + .gitattributes changes
build/alien --setup-git-diff py             # apply atomically (also accepts js, ts, rust, go, erl)
```

`--setup-git-diff` updates Git `diff.alien.textconv` and `.gitattributes` atomically in one command, recording the **canonical absolute path** of `alien-render`.

---

## 8. Formatting & Automatic Macro Discovery (`alien-fmt`)

`build/alien-fmt` ([`tools/xa_fmt.aln`](../tools/xa_fmt.aln)) is a comment-preserving AST formatter, flattener, macro folder, and macro discoverer.

### Formatting & Checking

```bash
# Check formatting (exits 1 if any file needs formatting)
build/alien --file app.aln --fmt-check
build/alien-fmt --check src/*.aln

# Format in place (atomic rename with safety checks)
build/alien --file app.aln --fmt-in-place   # or -i
build/alien-fmt -i app.aln
```

- **Default flattening passes** (disable individually with `--no-letstar`, `--no-thread`, `--no-cond`, `--no-and`):
  - Nested `let` -> `let*`
  - Linear `let*` chains -> `->>`
  - Nested `if`/`else-if` -> `cond`
  - `then`-guard / `and` / `or` flattening
- **Structural indentation**: every mode (stdout, `-i` and `--check`) first moves line-leading top-level forms and comments to column 0, items and comments directly in a top-level `(module ...)` body to the module column + 2, and body items and comments of top-level and module-level `def`, `def-`, `defun`, `defun-local` and `defmacro` forms (after the name, parameters, `-> T` and effect header) to the definition column + 2. A moved item keeps its inner layout (all of its lines shift together), deeper forms are not re-indented, and bytes inside multi-line string and `|symbol|` literals never change, so `--check` reports a mis-indented definition or module body and exits 1 exactly when `-i` would rewrite the file.
- **Typing syntax support**: Preserves and formats `(type ...)` aliases, explicit function-level type and effect parameters `(def (name a b !e) ... !e)`, `:where` constraint tails (kept inline when they fit, else wrapped one constraint per line under the first), `(:type Elem ...)` associated types and `(Elem c)` projections, N-ary and parameterized `impl` headers (never folded or macro-discovered), `(record ...)` / `(!record ...)` types (inline when they fit, else one field per line with `&open [r]` last), 3-arg `(fn (A ...) R eff)`, nullable `(? T)`, fixed-arity `(tuple ...)`, parameterized `(future T)`, `(values ...)`, typed `lambda` and `bind`/`mv-let` binders, and parameterized/unique container annotations `(!vec T)`, `(!map K V)`, and `(pvec T)` (including typed `let`/`let*` bindings).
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

All 15 native tools are written in pure-by-default Alien, compile to zero-libc static ELF64 binaries, and live in `build/`.

- **`alien`:**
  - **Source:** [`tools/xa_cli.aln`](../tools/xa_cli.aln)
  - **Purpose & Key Flags:** Unified compiler/JIT/sandbox/verify/render/fmt/daemon CLI (see [Section 3](#3-the-alien-cli-buildalien)).
- **`alien-link`:**
  - **Source:** [`tools/xa_xao_linker.aln`](../tools/xa_xao_linker.aln)
  - **Purpose & Key Flags:** Parallel HMAC-authenticated `.xao` (`XAO7`/`XSG8`/`XPL2`/`XIF1`) linker: `--manifest <file>`, `--out-elf <path>`, `--compiler <path>`, `--cache-dir <dir>`, `--target x86_64-linux\|aarch64-linux`, `--workers 0..64`, `--bss-size <N>`, `--strict-types`, `--no-typecheck`, `-O2`/`--O2`, `--acr`, `--acr-coop`, `--verify-ir`, `--fp-contract=fast\|off` (hidden; `fast` isolates the compiler cache key), `--json`, `--self-test`.
- **`alien-opt`:**
  - **Source:** [`tools/xa_opt.aln`](../tools/xa_opt.aln)
  - **Purpose & Key Flags:** Proof-carrying parallel E-Graph AST optimizer: `--file <in.aln>`, `--out <out.aln>`, `--lib-dir <dir>` (repeatable), `--emit-lean-proof <out.lean>`, `--laws <laws.aln>`, `--iters <N>` (default `4`), `--node-cap <N>` (default `250`), `--stats`, `--list-builtin-laws`, `--list-builtin-law-definitions`, `--self-test`.
- **`alien-lean`:**
  - **Source:** [`tools/xa_lean.aln`](../tools/xa_lean.aln)
  - **Purpose & Key Flags:** Mechanized pure Alien -> Lean 4 extractor: `--file <in.aln>`, `--out <out.lean>`, `--module <Name>` (default `AlienExtracted`), `--roots <a,b,...>` (extract only the named definitions and their callees, module-qualified names optional; an unknown or ambiguous name fails, and only the kept code must be modelled), `--lean <path>`, `--jobs <1..16>` (default `12`, capped at 8 or 12 by CPU affinity), `--stats`, `--self-test` (32 suites).
- **`alien-verify`:**
  - **Source:** [`tools/xa_verify.aln`](../tools/xa_verify.aln)
  - **Purpose & Key Flags:** Zero-dependency native certifying formal verifier (0 Lean, 0 Python, 0 libc): `--file <path>`, `--equiv-orig <orig.aln>`, `--json`, `--stats`, `--self-test` (27 suites).
- **`alien-render`:**
  - **Source:** [`tools/xa_render.aln`](../tools/xa_render.aln)
  - **Purpose & Key Flags:** Code-review & compact Alien renderer (with `;;` docblock preservation): `--file <in.aln>` (or positional), `--lang py\|python\|js\|javascript\|ts\|typescript\|rust\|rs\|go\|golang\|erl\|erlang\|cpp\|c++\|cxx\|swift\|kotlin\|kt\|compact\|alien`, `--out <file>`, `--annotate`, `--stats`, `--self-test` (all 9 human targets plus `compact`, including Wave-T12 singleton symbol types, length-variable vectors, refinement types, and Wave-T15 multi-parameter traits, associated types, and structural records).
- **`alien-fmt`:**
  - **Source:** [`tools/xa_fmt.aln`](../tools/xa_fmt.aln)
  - **Purpose & Key Flags:** Comment-preserving formatter, macro folder & discoverer: `-i`/`--in-place`, `--check`, `--no-letstar`, `--no-thread`, `--no-cond`, `--no-and`, `--fold-macros`, `--fold-discovered`, `--discover-macros`, `--discover-higher-order`, `--discover-prefix <pfx>`, `--discover-min-gain <n>`, `--discover-max <n>`, `--self-test` (299 cases), `--` before filenames that start with a dash.
- **`alien-eval`:**
  - **Source:** [`tools/eval/`](../tools/eval/) + [CLI driver](../tools/xa_eval_ext.aln)
  - **Purpose & Key Flags:** Self-hosted reference evaluator/interpreter (full parity with all 6 pure stdlib helpers, nestable [`xa-try`](api-reference.md#higher-order-call-parsing-formatting-error-trapping--io-15), parameterized containers, explicit fn type/effect params, `(? T)`/`opt:*`, `(tuple ...)`/`tup:N`, `(future T)`, `(values ...)` + typed `bind`/`lambda` runtime guards, effect-polymorphic defs, `(type ...)` aliases including [refinement aliases](language-guide.md#refinement-type-aliases-type-with-a-binder) and struct/ADT field invariants, [singleton symbol types](language-guide.md#singleton-symbol-types-ok--exhaustive-case) with exhaustive `case` checking, and [length-polymorphic vectors](language-guide.md#polymorphic-length-parameters-f64-vec-n) with entry length-equality guards, with the compiler's static `match`/`recv-match` validation run on the whole program, dead code included, before evaluation): `--eval-file <path>` (`--call <fn>`, `--args <sexp>`) or `--eval <expr>`; both accept `--raw`, `--check-contracts`, `--gc-size <N>`, `--gc-thresh <N>`, `--gc-stats`, `--profile`, and `--dist-node2`. Use `--self-test` for the built-in suite. Modules must be defined in the same input; `alien-eval` does not resolve imports from `lib/`.
- **`alien-ir-verify`:**
  - **Source:** [`tools/xa_ir_verify.aln`](../tools/xa_ir_verify.aln)
  - **Purpose & Key Flags:** AIR-H/AIR-L/MIR CFG verifier and exhaustive x86-64 encoder cross-checker: `--file <aln>` checks both optimization tiers (a source that imports a module it does not define is first flattened by the sibling `alien` CLI with `--expand-macros`, taking modules beside the source, then from `--lib-dir <dir>`, by default the `lib/` beside the tool's directory); `--air-file <dump>` checks an existing AIR module or AIR/MIR dump; `--strict-unpriv` enforces Tier B capability-free MIR policy (rejecting FFI, JIT, I/O, and effectful closures). `--ct-check <fn>:<i[s\|v\|n\|x\|[fields]\|r[fields]],...>` (repeatable, and one value may hold several comma-separated specs; field lists audit struct parameters field by field) runs the two-level constant-time taint verifier over AIR-L and post-RA x86-64 MIR (or AArch64 MIR with `--arch aarch64`, alias `--target aarch64-linux`, or an `xa-air-a64-mir-dump`) of `--file` (at `-O1` and `-O2`) or `--air-file`, with `--ct-declassify <fn>` and `--ct-level a\|b\|both`; `--ct-check-all` checks every `def` of `--file` annotated with one `;; ct-check: <i,j,...>` docblock line (an empty, duplicate or detached annotation fails closed; `;; ct-declassify` must be the whole line). Reports name the ISA, `-O` level, function and secret parameters, give each violation a class and remediation hint, and end with a `CT-CHECK SUMMARY` line; the exit code is nonzero on any violation (see [Constant-Time Taint Verification](CRYPTOGRAPHY.md#constant-time-taint-verification---ct-check)). `--ct-leaf <elf>` decodes and audits the machine code of every hand-emitted crypto leaf symbol of a `-g` x86-64 or AArch64 ELF (`--leaf <sym>`, repeatable, restricts the audit to named symbols that must exist), and `--ct-leaf-hex <hex>` audits a raw instruction stream for `--arch` (`--leaf` then selects a known leaf's policy); see [Machine-Code Leaf Audit](CRYPTOGRAPHY.md#machine-code-leaf-audit---ct-leaf). Other flags: `--arch x86-64\|aarch64` (also selects the `--file` MIR verifier target), `--target x86_64-linux\|aarch64-linux`, `--check-encoder`, `--jobs <1..16>` (default `8`), `--compiler <path>`, `--verbose`/`-v`, `--self-test` (alias `--selftest`).
- **`alien-air-eval`:**
  - **Source:** [`tools/xa_air_eval.aln`](../tools/xa_air_eval.aln)
  - **Purpose & Key Flags:** Portable AIR-H / AIR-L reference interpreter & fact checker: `--file <path>`, `--eval '<air-mod>'`, `--call <fn>` (default `xa_main`/`main`), `--args '(<arg> ...)'`, `--check-facts`, `--fuel <N>` (default `10000000`), `--expect-trap <KIND>`, `--self-test` (122 checks).
- **`alien-fuzz`:**
  - **Source:** [`tools/xa_fuzz.aln`](../tools/xa_fuzz.aln)
  - **Purpose & Key Flags:** Pure differential fuzzer + IR verifier + AIR-eval + batch JIT + Lean 4 oracle: `--seed <N>` (default `1337`), `--count <K>` (default `25`, self-test `15`), `--jit-batch <N>` (default `60`, self-test `40`, `0` disables), `--jobs <1..16>` (default `6`), `--compiler`, `--eval`, `--air-eval <path>`, `--opt`, `--ir-verifier`, `--ir-verify`/`--no-ir-verify`, `--lean`, `--lean-bin`, `--lean-oracle`, `--self-test`, and the opt-in `--family t18a` (random closed and open records, record and type patterns over random unions, typed matches with and without defaults, compared across `-O1`, `-O2`, GC64K, AArch64 and `alien-eval`; `--parse-only` validates the generated sources without compiling them). The opt-in `--family t21c` checks all six vector families and argument orders for linear length equations, also using literal length oracles.
- **`alien-test`:**
  - **Source:** [`tools/xa_self_test.aln`](../tools/xa_self_test.aln)
  - **Purpose & Key Flags:** 24-phase self-test harness: `--dir <D>`, `--compiler <P>`, `--eval <P>`, `--linker <P>`, `--cli <P>`, `--regress-dir <D>`, `--only <0..23>`, `--phases <LIST>`, `--jobs <1..16>`, `--work-dir <ABS>`.
- **`alien-run`:**
  - **Source:** [`tools/xa_run.aln`](../tools/xa_run.aln)
  - **Purpose & Key Flags:** Native executable script runner (`#!/usr/bin/env alien-run`, zero-fork `~11 ms` warm SHA-256 cache, `ALIEN_SCRIPT_PATH` injection, `ALIEN_SCRIPT_NO_CACHE=1` bypass, verbatim arg forwarding): `--lib-dir <dir>`, `--compiler <path>`, `--cli <path>`, `--cache-dir <dir>`, `--caps <list>`, `--check-contracts`, `--fast`, `--shake`, `--no-typecheck`, `--strict-types`, `--build-only`, `--no-cache`, `-O2`/`--O2`/`--o2`, `--gc-size <N>`/`--gc-thresh <N>`, `--self-test`, `-h`/`--help`.
- **`alien-runner`:**
  - **Source:** [`tools/xa_run_tests.aln`](../tools/xa_run_tests.aln)
  - **Purpose & Key Flags:** Native parallel test, web, examples, fuzz, and verify orchestrator: `[-j N\|--jobs N] [--gc-size <N>] [--gc-thresh <N>] [--fast\|--full] [deps\|test\|web\|examples\|verify\|all\|fuzz\|summary-selftest]` (`--fast`/`--full` apply to `web`). Also runnable as [`./tools/xa_run_tests.aln`](../tools/xa_run_tests.aln) via `alien-run`.
- **`alien-mvc`:**
  - **Source:** [`tools/mvc/alien_mvc.aln`](../tools/mvc/alien_mvc.aln)
  - **Purpose & Key Flags:** Native AlienMVC project, scaffold, route, and migration CLI: `new <app> [--template mvc\|web-api] [--prod] [--dir <parent>]`, `gen scaffold\|model\|migration\|touch-schema ...`, `gen openapi --file <meta.aln>`, `gen client --lang ts\|aln --file <meta.aln>` (both accept `--routes-from <app.aln>`, `--fn <name>`, and `--check <path>`), `routes --file <app.aln>`, `db:status --file <app.aln>`, `db:migrate --file <app.aln>`, `dev --file <app.aln> [--port 8080]`.

### Packed ELF-to-MIR binding

`build/alien-ir-verify --strict-unpriv --verify-elf-mir <elf> --air-file <mir>` checks one nonempty `xa-air-mir-dump` under the strict MIR policy and binds it to one closed x86-64 file. The binding mode always applies `--strict-unpriv`, even if the flag is omitted.

- The `.text` payload is the complete function list in dump order. The canonical packed encoder uses an `_start` alias at the first instruction. No separately supplied startup code, runtime, or raw data directives are allowed.
- The `.data` payload consists only of the jump-table manifests in that same function order. Each ordered slot is an absolute 64-bit little-endian relocation to a verified local target. Every function entry must have a manifest field, even if empty.
- The verifier checks both `PT_LOAD` records and compares the entire image, including code, data, headers, and padding, with the trusted native encoder's output. `--compiler` selects that trusted encoder. There is no section or symbol table to trust, and an unresolved label is an error.

Wave 13 scaffolding flags: `--x64-edge-table` prints the verifier's x86-64 lowering edge table (the runtime calls, jumps and addresses each AIR-L op or terminator adds or removes) and fails on a malformed row; with `--image <exe>` it also prints and requires the linked-image layout (code end, data offset, data file and memory sizes with BSS, entry point) of a production executable. `--legacy-dump` is reserved for historical `-v1` fixtures; no gate passes it. The x86-64 compiler emits versioned `-v2` MIR dumps, whose function entries carry a mandatory `(ev 1 ...)` evidence element; AArch64 dumps keep the `-v1` root and carry the same element, which the readers accept. `tests/compiler/w13_x64_edge_table_test.aln` checks every `"rt_` literal of the x86-64 instruction selectors against the table.

The profile caps ELF images at 16 MiB and requires printable ASCII for MIR string operands and manifest names. It does not accept ordinary runtime-linked `alien --bin` output. A successful match is a statement about the bytes read, not a SIP isolation certificate or authorization to execute the file in-process. The verifier does not load or run it.

From the repository root, run [`tests/run_os_sip_test.aln`](../tests/run_os_sip_test.aln) for the binding prerequisite gate. It rebuilds the tools and runs the binding and strict MIR regressions, without attempting SIP execution.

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

- **Caching & environment**: Hashes the script, all transitively imported modules (auto-detecting `<repo>/lib`), compile flags (`-O2`, `--caps`, `--check-contracts`, `--shake`, `--fast`, `--no-typecheck`, `--strict-types`, giving distinct `tc` / `no-tc` / `strict` cache keys), and compiler/CLI fingerprints into a mode-`0700` user-owned `--cache-dir` (default `$ALIEN_SCRIPT_CACHE`, else `<repo>/.build_cache/scripts`, else `${TMPDIR:-/tmp}/alien-script-cache-<uid>`). Setting `ALIEN_SCRIPT_NO_CACHE=1` bypasses the binary cache like `--no-cache` (unless `--build-only` is passed). Warm hits reuse the compiled ELF and inject the canonical `ALIEN_SCRIPT_PATH` into the script subprocess.
- **Entrypoint & source consistency**: A script must define an exported `(def xa-cli-main () ...)`. A script whose binary would never call it (it defines `main` instead, uses `def-`/`defun-local`, defines it only inside a `(module ...)`, omits it from a top-level `(export ...)`/`(export-c ...)` list, or has no entrypoint and no top-level expressions) fails with exit status `1` and a diagnostic instead of silently exiting `0`. A script or imported module edited while it compiles is re-hashed and recompiled rather than cached under the stale key, and the compiler reads a private snapshot of exactly the script and module bytes the cache key hashes (laid out in the cache's staging directory), so a symlinked script retargeted or a module created in the script's directory (shadowing a `--lib-dir` module) during a compile never puts the binary of other sources under that key.
- **Capabilities & flags**: `--caps <list>` accepts `none`, `all`, `*`, or a comma-separated list of `io,fs-ro,fs-rw,fs,net,exec,actors,jit,try`; `--gc-size <N>` / `--gc-thresh <N>` before `<script.aln>` tune `alien-run`'s own runtime heap (and `--self-test` children), whereas passing them after `<script.aln>` tunes the script's own heap; all arguments after `<script.aln>` (or `--`) are forwarded verbatim to [`(def xa-cli-main () ...)`](../tools/xa_run.aln#L7).
- See [`lib/SCRIPTING.md`](../lib/SCRIPTING.md) for the complete `alien-run` guide and opt-in [`lib/`](../lib/) scripting modules ([`{str,sjson,cli,sh,bench,testkit,san_probe,prof}`](api-reference.md#scripting-extensions)).
### AlienOS Release Tool (`tools/scripts/alien-pkg.aln`)

[`tools/scripts/alien-pkg.aln`](../tools/scripts/alien-pkg.aln) builds and checks AlienOS boot-pkg artifacts ([AlienOS Boot, Packages & Keystore Design](ALIEN-OS-BOOT-PKG-KEYSTORE-DESIGN.md) Sections 4, 5 and 9.1, Appendix B) over the shared codecs, so its envelope, signature and CID checks are the boot path's own; `verify` is codec-level slot verification and does not cover executable image admission or the kernel's companion-policy bindings (`AOSP1`, `AOSN1`, `AOSD1`, `AOSH1`):

```bash
PATH="$PWD/build:$PATH" ./tools/scripts/alien-pkg.aln anchors --epoch 1 --device-class 1 --thr 1,1,1,1 --pin <aosbs1> --key demo:1 --key demo:2 --key demo:3 --key demo:4 --out aost1.bin
PATH="$PWD/build:$PATH" ./tools/scripts/alien-pkg.aln build --spec files.spec --out files.bundle
PATH="$PWD/build:$PATH" ./tools/scripts/alien-pkg.aln release --spec release.spec --out slot.bin --first-release --history-out releases.txt
PATH="$PWD/build:$PATH" ./tools/scripts/alien-pkg.aln release --spec next.spec --out slot2.bin --history releases.txt --history-out releases2.txt
PATH="$PWD/build:$PATH" ./tools/scripts/alien-pkg.aln verify --slot slot.bin --anchors aost1.bin --partition-size 1048576 --tier 1 --stage1-version 1 --svn-bound 4294967295
PATH="$PWD/build:$PATH" ./tools/scripts/alien-pkg.aln inspect slot.bin
```

- **Subcommands**: `anchors` writes a validated `AOST1` set; `build` turns a manifest spec into a system bundle (`SysBundle`) after the manifest-only validator stage; `sign` writes the `SIG-HYBRID-1` SigBlock of a document; `verify` checks a slot image against an anchor set and explicit device facts (partition size, tier and its pinned chunk size, Stage 1 version, the usable svn bound, and optionally the floor, epoch budget, lineage, `--rotation` for a TPM board that rotates and `--recovery-slots`) in the Section 4.4 order, including roots 3 and 10, an already committed rotation (whose package still must match `trust_pkg_digest`), every bundle's tier mask and every CID; `release` is the release builder (every input read once, every bundle and blob recomputed, Section 9.1 policy validation and the policy join, the AlienFS projection against a named certified `AOSP1` profile, and a release history, required unless `--first-release`, that keeps `schema_epoch` constant per device class across both release kinds and the boot Spaces constant per kind and device class), and it verifies the finished slot image as `verify` does; `inspect` decodes `AOST1`, `AOSU1`, `AOSA1`, `AOSI1`, slot images and system bundles by their magic (within 1 MiB, or `--partition-size` for a slot image). An option a subcommand does not define, a value option without its value, a repeated value option (other than `--key`) or a stray operand is a usage error; a spec key that is unknown, unsupported (`net`, `ui`, `ks`), repeated (other than the `entry`, `resource`, `fs`, `ipc`, `bundle` and `key` lines) or given the wrong number of tokens is refused before any file is read. Every scalar release and manifest field is required and range-checked; the optional lines are listed in the tool's file header. Exit status: `0` ok, `1` refused, `2` usage.
- **Keys**: `demo:1..8` are public test seeds (never for devices): `1..4` are the Appendix C anchors and `5..8` a second set for rotations to distinct keys; otherwise a key file holds two hex lines, the Ed25519 seed and the ML-DSA-65 seed. Signatures are deterministic.
- **Device facts**: an uncommitted rotation needs `--lineage` (the device's `lineage_id`, a Stage 1 build constant), and a profile without `--rotation` (or spec `rotation 0`) accepts only the embedded epoch-1 anchor set; a recovery release carries no device-store binding. A history row is `kind class schema_epoch release_seq aosu1 spaces`; `--history` must hold an earlier row of the same kind and device class, and `--first-release` (alone, or with `--history` for a new kind or class, whose rows it carries forward) starts one.
- **Not yet available**: AlienNet and desktop requests (and desktop-bound releases) are refused until their certified-row codecs (`AOSN1`, `AOSD1`) exist, a non-zero `update_grant_id` is refused until the `AOSN1` update-row check exists, and the cross-policy rules the companions define (sink ceilings, HW-HAL driver roles) are not checked yet.
- **Tests**: `make verify-alienboot` runs [`tests/run_os_bpk_codec_test.aln`](../tests/run_os_bpk_codec_test.aln), which drives the tool end to end and requires byte-identical output with the codec-built fixtures.

### Parallel Subsystem Test Targets & Fast/Full Tiers

All major subsystem and formal-verification runners support parallel execution and fast/full optimization tiers:

- **`make test-lib` / `make test-lib-fast`:**
  - **Runner / Behavior:** `tests/run_pkg_test.aln` (201 library suites including `audio_rt`; `--fast` runs `-O2` + `-O2 GC64K` and omits `-O1` & QEMU `aarch64`)
  - **Parallelism & Tier Knobs:** `PKG_TEST_JOBS=16`, `PKG_TEST_FAST=1`, `PKG_TEST_ARGS='--fast\|--full --jobs N'`
- **`make test-mvc` / `make test-mvc-fast`:**
  - **Runner / Behavior:** `tests/mvc/run_mvc_tests.aln` (parallel pure/negative/wasm32/ACR/AlienPic suites; `--fast` omits `-O1` duplicates, QEMU, and slow CLI scaffold)
  - **Parallelism & Tier Knobs:** `MVC_TEST_JOBS=16`, `MVC_TEST_ARGS='--fast\|--full --jobs N'`
- **`make test-db`:**
  - **Runner / Behavior:** `tests/db/run_all_db_tests.aln` (parallel fail-closed runner over all `tests/db/*.aln` suites)
  - **Parallelism & Tier Knobs:** `DB_TEST_JOBS=16` (`--jobs N`, `--filter SUBSTR`)
- **`make test-db-mobile`:**
  - **Runner / Behavior:** `tests/db_mobile/run_db_mobile_tests.aln` over [`lib/suite_runner.aln`](../lib/suite_runner.aln) (parallel fail-closed runner over the AlienDB Mobile `tests/db_mobile/*_test.aln` suites, each in its own temporary directory: pure suites run with `--caps none --strict-types -O2`, `#!/usr/bin/env alien-run` script suites with `build/alien-run`; when the native pass succeeds, the pure suites then run again as `wasm32-wasi` programs with the shipped Web flags under Node >= 20, or skip with one `[SKIP]` line when `node` is missing or too old; without a trusted `timeout` it runs nothing and passes with one `[SKIP]` line across both passes); part of `make check` (not of `build/alien-runner all`)
  - **Parallelism & Tier Knobs:** `DB_MOBILE_TEST_JOBS=8` (one integer in 1..16); running the script directly also takes `--filter SUBSTR` and `--no-wasm` (prints a `[SKIP]` line and skips both the wasm32 pass and live Node fixtures in `suite_runner_test`)
- **`make test-audio-rt`:**
  - **Runner / Behavior:** `tests/audio_rt/run_audio_rt_tests.aln` (fail-closed runner over the `audio_rt` suites listed in its manifest: pure suites run in parallel with `--caps none --strict-types -O2`, effectful toolchain audit/oracle suites run with `-O2`, plus the Lean gate of `make verify-audio-rt`, skipped with a `[SKIP]` line when `lean` is missing)
  - **Parallelism & Tier Knobs:** `AUDIO_RT_TEST_JOBS=4` (`--jobs N` in 1..16, `--filter SUBSTR`, `--lean-only`, `--require-lean`)
- **`make test-dw`:**
  - **Runner / Behavior:** `tests/run_pkg_test.aln dw` (AlienDW warehouse + loopback `dw.dist_net` suite)
  - **Parallelism & Tier Knobs:** `PKG_TEST_FAST=1`
- **`make test-dw-stream`:**
  - **Runner / Behavior:** [Native ALDW streaming C ABI](ALIEN-DW-GUIDE.md#live-aldw-batch-streaming): CPU validation and live CUDA parity and throughput on supported devices
  - **Parallelism & Tier Knobs:** `CC`
- **`make test-touch`:**
  - **Runner / Behavior:** `tests/touch/run_touch_tests.aln` (consolidated mobile VM/AOT/Wasm32/MVC suite)
  - **Parallelism & Tier Knobs:** none
- **`make bench-media`:**
  - **Runner / Behavior:** `bench/media/run.aln` (pinned libpng, Wuffs, and libwebp arms against Alien on the 18-row W1 scored set: parity, then rotated pinned rounds into `results.json`; `--oracles` and charts per `bench/media/README.md`)
  - **Parallelism & Tier Knobs:** `MEDIA_BENCH_DIR`, `MEDIA_BENCH_ROUNDS`, `MEDIA_BENCH_CPU`, `ALIEN_MEDIA_DEPS_DIR`
- **`make test-media`:**
  - **Runner / Behavior:** `tests/media/run_media_tests.aln` (PNG and VP8L golden vectors against the pinned libpng and libwebp decodes, 2,000-mutant presubmit fuzz tiers, `wasm32` build check; also `run_pkg_test.aln media`, which always runs the fast tier; `--oracles` adds the differential oracle job against prebuilt C arms; `MEDIA_TIER=full` runs the 100,000-mutant tier and adds -O1, -O1 GC64K, and AArch64)
  - **Parallelism & Tier Knobs:** `MEDIA_TIER=full`, `ALIEN_MEDIA_DEPS_DIR`
- **`make test-browser`:**
  - **Runner / Behavior:** `tests/browser/run_browser_tests.aln` (security, corpus, fuzz, wasm32, live loopback)
  - **Parallelism & Tier Knobs:** none
- **`make test-ml-cpu`:**
  - **Runner / Behavior:** `tests/ml/run_ml_tests.aln --fast cpu` (`m0,m1a,m1b,m2b,m3a,m3b,m4`; pass `ML_TEST_ARGS=--full` for `m2a,m8` + 3-mode matrix)
  - **Parallelism & Tier Knobs:** `ML_TEST_JOBS=8`, `ML_TEST_ARGS='--fast\|--full --jobs N'`
- **`make test-ml-mobile`:**
  - **Runner / Behavior:** `tests/ml_mobile/run_ml_mobile_tests.aln --full --jobs 4` ([on-device ML runtime](ALIEN-ML-MOBILE-DESIGN.md)): runs every suite of `tests/ml_mobile/manifest.txt` in parallel (manifest audit, strict pure builds, `alien-fmt --check`, size caps, the bit-exact kernel vectors of the Alien reference with GCC and Clang at `-O0`, `-O2`, `-O3` and `-Os`, for the scalar, NEON and DotProd tiers under sanitizers, with a hostile caller FP environment, natively, on AArch64 under `qemu-aarch64` (including the `cortex-a53` and `cortex-a76` CPU models) and as wasm32 under Node and Bun, plus the dispatch test, ISA, FMA, shipped-object, wasm32, FP-environment and footprint audits, and the container and plan suites: the packer's golden package, encoders and refusals, and fixtures of exactly the parts the validators read (the prefix, TENSORS, PLAN and MEMPLAN), targeted at every rule and its limits, generated from the `META` field table and random, on which the C validators (natively at every level, under sanitizers, on AArch64 and as wasm32) and the Alien checkers must agree, with a mutation self-check in which every listed validator mutation, including tightened bounds and shared header helpers, must make some fixture's verdict differ, and guard canaries that must fault); `MLM_TEST_ARGS=--fast` builds `-O2` only, and `LLD`, `WASM_LD` and `LLVM_OBJDUMP` name `ld.lld`, `wasm-ld` and `llvm-objdump` when they are not on `PATH`
  - **Parallelism & Tier Knobs:** `MLM_TEST_JOBS=4`, `MLM_TEST_ARGS=--full` (or `--fast`), `LLD`, `WASM_LD`, `LLVM_OBJDUMP`
- **`make test-os-hal`:**
  - **Runner / Behavior:** `tests/run_os_hal_core_test.aln`, `tests/run_os_hal_leaf_test.aln`, `tests/run_os_hal_modularity_test.aln`, `tests/run_alienhal_platform_test.aln`, and `tests/run_alienhal_brokers_test.aln` (HW-HAL core API, layer-1 Typed Alien-S leaves on x86-64 and AArch64, profile closures, `examples/alien_os/hal/build_hal.aln` linked deltas, firmware-table parsers, and model-only time/power broker checks; `--no-build` skips the build when run directly on the modularity suite; hardware and weak-memory legs are deferred)
  - **Parallelism & Tier Knobs:** none
- **`make test-os-unified`:**
  - **Runner / Behavior:** `tests/run_os_unified_test.aln` (AlienOS unified SMP and Ring-3 x86-64 kernel: D4a MIR gate, pre-KVM ELF64/CLI/file guards, and live `/dev/kvm` runs; pass `--require-kvm` when invoked directly)
  - **Parallelism & Tier Knobs:** none
- **`make test-sanitizers`:**
  - **Runner / Behavior:** `tests/run_sanitizers_test.aln` (`-Wall -Wextra -Werror` + ASan+UBSan, trapping UBSan, and Valgrind on `stage0_vm.c`, AlienTouch C11 core and the `ext/ml_mobile/` units)
  - **Parallelism & Tier Knobs:** `SAN_STRICT_FLAG=--strict`
- **`make verify` (`verify-{acr,ml,crypto,mvc,domains,os,os-extract,alienfs,alienboot,alienhal,interlock,os-ui,audio-rt}`):**
  - **Runner / Behavior:** Lean 4 formal proof gates (`verify-acr`, `verify-ml`, `verify-domains`, and `verify-os` run in parallel)
  - **Parallelism & Tier Knobs:** `VERIFY_JOBS=16`

- **`build/alien-test`**: supports `--jobs N` (`1..64`, default `16`) and `--skip-bootstrap` (omits Phase 2 Stage-2==Stage-3 rebuild with an explicit `[SKIP]` when `make compiler` already verified the fixed point).
- **`make check-test-hygiene`** (`tools/scripts/check-test-hygiene.aln`, v2): fast (`< 1 s`) audit verifying zero orphaned `tests/compiler` (checked strictly against execution manifest `tools/xa_run_tests.aln`), `tests/web`, `tests/browser`, `tests/touch`, `tests/mvc`, `tests/media`, `tests/audio_rt` (against the runner's suite manifest), or `tests/multi_target` suites, zero unwired Lean proofs across `bench/verify/**` and `lib/{browser,touch}/`, and complete non-duplicate `Makefile` `verify:` prerequisites.
