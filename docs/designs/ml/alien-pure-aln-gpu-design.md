# Alien Pure-`.aln` GPU Stack Design: Eliminating Checked-In PTX Dumps, Shrinking Host C Glue, and Upgrading Native `.aln -> PTX` (`sm_80`/`sm_89`/`sm_90a`)

**Status:** Approved (v16; converged across 15 rounds of 3-way adversarial review with all Round-15 fixes folded in under [`DESIGN-REVIEW.md`](../../design-review.md) Section 2; `OPUS-R15-04` tracked in Section 8 Spike #1 and Wave `P2-W4`).
**Scope:** `ext/ml/`, `lib/ml/`, `tools/`, `tests/ml/`, `bench/verify/ml/` (excluding `ext/ml_mobile/` and `tests/ml_mobile/`).
**Baseline Commit:** `d26c234d09` (`2026-12-19`).
**Companion Docs:** [ALIEN-FAST-GPU-INFER-DESIGN.md](alien-fast-gpu-infer-design.md), [ML-INTERNALS.md](../../internals/ml-internals.md), [ALIEN-ML-MOBILE-DESIGN.md](alien-ml-mobile-design.md), [DESIGN-REVIEW.md](../../design-review.md).

---

## Executive Summary

Alien ships an opt-in Pure-`.aln` GPU compiler stack in `lib/ml/` (`11` core modules `10,862` LOC, `4` Triton-style tiled modules `3,692` LOC, `108` `cuda_*.aln` modules `64,903` LOC), while `ext/ml/` accumulated `1,527,505` LOC across `437` files including `102` production PTX payload files (`1,282,517` LOC), `144` `.cu` /`.cuh` files (`66,840` LOC across `9` engines), and legacy Python generators in `tools/`. This design enforces the
repository-wide **Pure-Alien GPU Dogfooding Rule** in two dependency-ordered phases with `+0 B` core compiler `.text` / `+0` `src/` LOC, `<= 1%` wave migration non-inferiority, and simultaneous-CI `#1` certification on A100 (`sm_80`) and H100 (`sm_90a`):

1. **Phase 1 (Enforcement, 5-Class Provenance, Python/Class A-B Retirement, Layer 0A/0B Staging, Test Conversion):**
   - Land `tools/scripts/check-pure-aln-gpu.aln`, `check_pre_push.aln`, and `ptx_retirement_manifest.sexp` freezing all `102` PTX payloads; retire Class A (`5,720` lit LOC) and Class B (`158,930` lit LOC) headers via Pure-`.aln` emitters under `ext/ml/kernels/`; retire dead PyTorch/FX/PTX Python generators (`export_fx_graph.py`, `tools/py/alien_torch_backend/`, `ext/ml/**/*.py`), including both M15 benchmark providers.
   - Stage stateless Layer 0A (`ext/ml/drv/`, `<= 1,500` LOC) + `rt_gpu_cache.c` (`<= 350` LOC), land lock-free first-entry `g_owner_pid` `fork()` guard + once-per-process `RTLD_NODELETE` pin + transitive `runtime_build.aln` caching, relocate `mock_lib*.c` (`-3,315`) to `tests/ml/mocks/`, and convert `12` root `ext/ml/test_rt_*.c` (`-9,255`).
2. **Phase 2 (Native `.aln -> PTX` `sm_80`/`sm_89`/`sm_90a` Compiler, Lean 4 Proofs, Host Cutover, All 9 Engines, Blackwell `sm_100f`):**
   - Upgrade `lib/ml/{gpu_ir,ptx_emit*,gpu_math,ptx_opt,gpu_verify,gpu_bank_check}.aln` and land `bench/verify/ml/PureAlnGpuProofs.lean` (`42` public theorems in `P2-W1`, `56 >= 54` in `P2-W2`, `0 sorry`; pure Lean+Alien `make verify-ml` with `0` C11/`ptxas`/CUDA dependencies).
   - Retire Hopper PTX `.c` (`P2-W2b`, `-56,277` ), all `38` Class C + `56` Class D root `.h` (`P2-W3`, `-898,258` lit) + `pack-ptx.aln`, execute atomic single-owner host cutover (`P2-W4`: `rt_ffi_shell.c <= 1,600` LOC owning all `90` `RT_FFI_API` exports + stateless `lib/ml/gpu_rt/*.aln` + single-runtime `daemon.aln` + ledger-exact Class E Blackwell rule), retire all `9` `.cu` /`.cuh` engines (`P2-W5..P2-W13`,
     `size.ext_ml_cu.loc == 0` ), and land native `.aln -> PTX 9.0 sm_100f` (`P2-W14`).

---

## 1. Ground-Truth Baseline Audit (`origin/main` @ `d26c234d09`)

- **`ext/ml/` exact inventory (`437` files, `1,527,505` LOC):**
  - `.h` (`size.ext_ml_h.loc = 1,329,800`, `187` files): `101` PTX-embedding root `.h` (`1,226,438` LOC, `1,074,791` lit + `151,647` non-lit, `1,285` `.visible .entry`; `5` legacy headers with `.local`), `67` non-PTX root `.h` (`97,284` LOC incl. permanent `rt_ffi_api.h` `839`, `rt_dlpack.h` `151`, `rt_dw_stream.h` `153`), and `19` engine-subdir `.h` (`6,078` LOC).
  - `.c` /`.cpp` (`size.ext_ml_c.loc = 103,620`, `36` files): `rt_cuda_hopper_soc_ptx.c` (`56,079`), `6` core runtime files (`29,792`: `alien_ml_rt_lib.c` `19,820`, `alien_ml_rt.c` `6,857`, `alien_ml_dlpack.c` `1,786`, `rt_dw_stream.c` `662`, the RecSys E2E C entry `469` (since deleted for `engine_recsys_e2e_main.aln`), `rt_cuda_hopper_soc.c` `198` ), `13` `test_rt_*.c` (`9,538`), `3` `mock_lib*.c` (`3,315`), `2` Vulkan `.c` (`1,169`), `11` engine `.c` /`.cpp` (`3,727`).
    (Post-Wave-C5 verified delta on 2026-12-22 retired `-1,395` C/C++ and `-114` H LOC.)
  - `.cu`/`.cuh` (`size.ext_ml_cu.loc = 66,840`, `144` files across `9` engines): `serve/` `14,997`, `diffusion/` `10,967`, `train/` `8,087`, `hopper/` `7,902`, `dw_gpu/` `7,251`, `moe/` `6,035`, `embed/` `5,520`, `vlm/` `5,347`, `fsm/` `734`.
  - Remaining `70` files (`27,245` LOC): `52` `.aln` (`22,494`), `3` `.py` (`1,922`), `1` `.m` (`rt_metal_ops.m` `1,425`), `10` Makefiles (`1,247`), `1` `.lean` (`98`), `3` misc.
- **5-class provenance of all `102` production PTX payloads (`1,282,517` LOC, `1,291` `.visible .entry`, frozen in `tools/scripts/ptx_retirement_manifest.sexp`):**
  - Class A `aln_gen` (`2` `.h`, `5,720` lit): `rt_cuda_gemm_sym.h`, `rt_cublaslt_fp8.h` (`P1-W2`).
  - Class B `python_gen` (`3` `.h`, `158,930` lit): `rt_cuda_swish_ln.h` (`P1-W2`), `rt_cuda_{sm90a_wgmma,jagged_bmm_attn}.h` (`P1-W3`).
  - Class C `handwritten_c_ptx` (`38` `.h`, `21,150` lit, incl. `sm_50 -> sm_80` upgrade): `P2-W3`.
  - Class D `nvcc_nvrtc` (`56` `.h` `877,108` lit + `rt_cuda_hopper_soc_ptx.c` `56,079`): `P2-W2b` (Hopper) & `P2-W3` (root `.h`).
  - Class E `blackwell_sm100f` (`2` `.h`, `11,883` lit): `rt_cuda_flash_fa4{,_cg2}_sm100.h` (`P2-W14`).
- **Existing assets:** `tools/` non-`.aln` `38,696` LOC (`38,002` post `test_aln_tools.sh`), `tests/ml/` `87` non-`.aln` files (`41,210` LOC), `lib/ml/` `328` `.aln` files (`240,245` LOC), and `bench/verify/ml/` (`416/416` existing Lean 4 proofs).

---

## 2. Target Architecture & Public ABI / Concurrency Contract

- **Layer 0A (`ext/ml/drv/`, `<= 1,500` LOC, `libalien_gpu_drv.so`):** Stateless `dlopen`/`dlsym` FFI across `alien_gpu_drv.h` (`<= 300`), `_cuda.c` (`<= 700`), `_hip.c` (`<= 250`, portable `CORE_REQUIRED`+`GRAPH` only), and `_vendor.c` (`<= 250`, cuBLAS/cuBLASLt/NCCL/cuFFT/cudart).
  - Audited 64-bit `_v2` CUDA groups: `CORE_REQUIRED` (matched primary-ctx retain/release, `dladdr` DSO path), `CORE_OPTIONAL` (`cuStreamGetId`, `cuThreadExchangeStreamCaptureMode`, `cuEventQuery`, `cuMemcpyBatchAsync_v2`), `GRAPH`, `HOPPER_TMA`/`LAUNCH_EX`, `VMM_IPC_MULTICAST`, `VENDOR_OPT`.
  - Two-step route & binary admission (`FastInfer` `FGI-4`): Step 1 authoritative `alien_gpu_drv_route_may_use(caps, request_route_meta)` (enforcing `ROUTE_FLASH_B128`, `ROUTE_SM90A_WGMMA`, `ROUTE_FA4_SM100` & kill switches) BEFORE Step 2a `ptx_may_load` / Step 2b `cubin_may_load` / Step 2c `vendor_may_use`, plus wave-scoped runtime `CU_FUNC_ATTRIBUTE_LOCAL_SIZE_BYTES == 0` check and 4-outcome unlocked sync fence.
  - Self-contained platform shims (`P2-W4`): `rt_metal_ops.m <= 800` LOC, `rt_vulkan_*.{c,h} <= 400` LOC.
- **Layer 0B (`ext/ml/rt_ffi_shell.c`, `<= 1,600` LOC, `[PURE-GPU-STATELESS-ALN]`):**
  - Compiled Pure-`.aln` runtime modules (`lib/ml/gpu_rt/*.aln`, `ptx_registry.aln`) are 100% stateless; C11 owns `g_ffi_mu`, `g_coord_cv`, `g_stream_excl`, per-session contexts (`RT_FFI_MAX_CONTEXTS = 64`), and `SIGBUS` leaf.
  - Zero-gap ownership: `alien_ml_rt_lib.c` owns all `90` `RT_FFI_API` exports through `P2-W3`; `P2-W4` atomically promotes `rt_ffi_shell.c` (66 `rt_ffi_api.h` + 13 `rt_dlpack.h` + 11 `rt_dw_stream.h`) and replaces `alien-ml-rt` with a single-runtime `--out-obj` `daemon.aln`.
  - Lock-free first-entry `_Atomic pid_t g_owner_pid` + `pthread_atfork` post-init `fork()` guard checked first in all `90` exports and all escaped DLPack/`BACKING_FOREIGN_DLPACK` deleters (`fork_policy=post_init_exec_required`); once-per-process `dladdr`-gated `RTLD_NODELETE` pin on unloadable DSOs.
  - Shared `RtBackingOwner` with `O(log N + k)` per-device interval index, standalone refcounted `RtCePool` (`refcount == |holders| + stack_pins`), single-authority `CE_SYNCING` 4-outcome `RELAXED` completion helper, unified 3-way `UNK_FENCE_FAULT` quiescence (permanently quarantining `UNK_CAPTURE_UNKNOWN` ), trigger-container-only `<= max(P, 16 + C)` sweep, zero-unlocked-gap enqueue + stream-exclusion post-enqueue finalization, fair
    access-preferring DLPack export turnstile, and decoupled 2-role lazy C-only retirement reaper.
  - `--strict-c-abi` inbound `u32`/`i32` limb scalar crossing + 4-part zero-allocation verification (linked call-graph oracle, `--out-elf --gc-stats`, fresh non-first-thread `/proc/self/maps` + `SYS_mmap` observation, and 2 live-only alloc mutants).
- **Layer 1 (`lib/ml/ptx_registry.aln` + `lib/ml/gpu_rt/*.aln`):**
  - L1 off-heap C cache keyed by `(CUcontext, ctx_gen, kernel_id, spec_hash, request_route_meta)` with full-key `memcmp`; L2 dirfd-relative `0700` content-addressed cache (`"ALNGPU1\0"` exact-EOF framing verifying `key_sha256`, `image_kind`, `route_meta`, and payload SHA-256).
  - Stream-ID-keyed (`cuStreamGetId`, `S = 16` LRU slots) `O(1)` lazy generation-tagged continuous-pin arena (`capture_pin -> graph_pin -> graph_exec_pin -> inflight_pin`), 3-way foreign-capture gate, and pre-staging `last_replay_ce` dependency.
  - Coexists cleanly with [`alien-fast-gpu-infer-design.md`](alien-fast-gpu-infer-design.md) v16 (zero duplicate C TUs or PTX `.h` files).

---

## 3. Phase 1 Detailed Plan: Provenance-Driven Diet, Python Replacement, & Harness Conversion

- **Reuse & Python retirement:** Wire Class A to `lib/ml/cuda_ops_mods/cuda_gemm_sym.aln` and `ext/ml/kernels/emit_core_mods/emit_cublaslt_fp8_ptx.aln`; port Class B generators into `ext/ml/kernels/`; retire `export_fx_graph.py` (replaced by 14 native E2E bundles in `m13_fx_import_test.aln` ), `tools/py/alien_torch_backend/` (preserving FP8-Lt & SwishLN tests natively), and all 3 `ext/ml/**/*.py` scripts (reusing `lib/unicode_mods/unicode.aln` ); use `ext/ml/kernels/wgmma_cli.aln` for the three direct driver launches in `bench/ml/msl/bench_msl_2xh100_sm90a_oss.py`. The runtime still uses its hardened GIR bundles. The standalone path preserves the benchmark's exact register allocation and instruction order, and requires monotone GEMM offsets. The archived JSON retains its original driver hash until a fresh 2x H100 run.
- **Provenance-ordered PTX stripping & consumer manifests:** Every deletion wave passes a generated full-repo `git grep` consumer manifest (`0` stale non-doc refs): `P1-W2` (Class A + `rt_cuda_swish_ln.h` + mock relocation + fork/pin/cache), `P1-W3` (remaining Class B), `P1-W4` (`12` `test_rt_*.c` ), `P2-W2b` (Hopper `.c` + `Makefile` `ptx-gen` ), `P2-W3` (Class C+D + `pack-ptx.aln` + `rt_ptx_codec.h` + `test_rt_ptx_codec.c` ), `P2-W4`
  (atomic host cutover + Class E ledger-exact split: `fa4_sm100_host.aln` + `rt_fa4_sm100_fallback.c <= 50` LOC holding the `2` raw PTX arrays, labeled `BLACKWELL_LEGACY_PARITY_OK` on live CUDA 13.0+ Blackwell or `env_disable_fa4 = 1` / `BLACKWELL_PENDING_SILICON` ).

---

## 4. Phase 2 Detailed Plan: Native `.aln -> PTX` (`sm_80`/`sm_89`/`sm_90a`) Compiler, Formal Safety, & Engine Migrations

- **Opt-in compiler modules (`+0` `src/` LOC):** `lib/ml/{gpu_ir,ptx_emit*,gpu_math,ptx_opt,gpu_verify,gpu_bank_check}.aln` + `ext/ml/kernels/*.aln`.
- **GIR v2 ISA matrix, MPFR math oracle & `O(I + V)` `ptx_opt`:**
  - `sm_80` (`.version 7.0/7.8`: `mma.sync`, `ldmatrix`, `cp.async`, `shfl`/`vote`/`redux`), `sm_89` (`.version 7.8` FP8 `cvt`, `.version 8.4` FP8 `mma`), `sm_90`/`sm_90a` (`.version 8.0/8.5`: WGMMA `SS`/`RS`, TMA 1D-5D, `mbarrier`, `fence.proxy.async`, cluster DSM), system-scope atomics + ordered-pair P2P probes.
  - `gpu_math.aln`: `:fast` & `:ieee`, verified exhaustively (`2^32` unary) against versioned MPFR `>= 4.1` target-format `binary32` oracle (`<= 1-2 ULP`, zero double rounding).
  - `ptx_opt.aln`: bounded unrolling (`<= 8,192` insns), CSE/LICM, true `O(I + V)` loop-tree sparse liveness.
- **Soundness invariants (`PAG-1..PAG-7`) & split gates:**
  - `PAG-1`: `0` `.local` + suffix-aware offline `ptxas -arch` matrix over `CERTIFIED_PTXAS_TARGETS` (`sm_90a` only on `-arch=sm_90a`; `sm_100f` only on `-arch=sm_100a`/`sm_103a`, CUDA 12.9+/13.0+ floors).
  - `PAG-2`: No `.maxnreg` on `setmaxnreg` kernels; 4-subpartition `16,384`-reg 4-inequality load-time residency check + stepwise pool ledger + non-aligned cross-role barriers.
  - `PAG-3`: WGMMA read+write `wgmma.fence.sync.aligned`, paired producer-side `st.shared -> fence.proxy.async -> release` + consumer `acquire -> async read`, input/accumulator ownership, TMA `expect_tx` conservation, destination-completed cluster DSM.
  - `PAG-4`/`PAG-5`: Opt-in SMEM & bank-conflict verification; authoritative request `route_may_use` before cache/load.
  - `PAG-6`/`PAG-7`: Unambiguous 5-tier V1 route precedence (retiring raw-pointer `RT_PLAN_BIND_STREAK`), provenance-gated canonical physical-address disjointness/exact-`:in-place-safe` check (`DOMAIN_NON_VMM` vs `DOMAIN_VMM_PHYS_HANDLE`), cancellation-safe numerics, and fork/reclamation lifecycle.
  - **Cleanly split gates:** Pure Lean+Alien `make verify-ml` (`PureAlnGpuProofs.lean`: `42` -> `56 >= 54` public theorems, `0 sorry`, `14` -> `30` IR/ISA/lowered-PTX mutants, `0` C11/`ptxas`/CUDA); native C11 `make check-ml-sanitizers` (ASan/UBSan/TSan + live host trace & scaling tests); GPU `make check-pure-aln-gpu-hw`.
- **Engine migration (`P2-W5..P2-W14`):** `fsm` -> `hopper` -> `dw_gpu` -> `moe` -> `embed` -> `vlm` -> `train` -> `diffusion` -> `serve` (`size.ext_ml_cu.loc == 0`; incoming `audio_gpu/` lands Pure `.aln -> PTX` directly), then native `sm_100f` (`tcgen05`, PTX 9.0) retiring the final Class E fallback in `P2-W14`.

---

## 5. Mechanical Enforcement: Exact Perf-Guard Ledger & Anti-Bypass Lint Gate

- **Exact wave-by-wave tracked-file budgets (`perf_guard/bloat.aln` + `RATCHET=1`):**
  - `size.ext_ml_h.loc`: `1,329,800` -> `<= 1,303,198` (`P1-W2`) -> `<= 1,165,450` (`P1-W3`) -> `<= 266,715` (`P2-W3`) -> `<= 19,451` (`P2-W4`) -> `<= 13,373` (`P2-W13`) -> **`<= 1,490` (`-99.89%`, `P2-W14`)**.
  - `size.ext_ml_c.loc`: `103,620` -> `<= 102,305` (`P1-W2`) -> `<= 93,050` (`P1-W4`) -> `<= 36,773` (`P2-W2b`) -> `<= 36,490` (`P2-W3`) -> `<= 6,927` (`P2-W4`) -> `<= 3,200` (`P2-W13`) -> **`<= 3,150` (`-96.96%`, `P2-W14`)**.
  - `size.ext_ml_cu.loc`: `66,840` -> **`0` (`-100%`, `P2-W13`)**.
  - `size.ext_ml.tu_bytes`: `60,275,631 B` -> **`<= 280,000 B` (`-99.54%`, `P2-W4`)**; `size.ext_ml_fallback.tu_bytes <= 2,200,000 B` (`P2-W4..W13`) -> **`0 B` (`P2-W14`)**; `size.tools_non_aln.loc`: `38,696` -> `<= 18,780` (`W1C`) -> `<= 14,545` (post 2x H100).
- **Anti-bypass lints (`tools/scripts/check-pure-aln-gpu.aln`):** `[PURE-GPU-NO-PTX-DUMP]`, `[PURE-GPU-NO-NEW-CU]`, `[PURE-GPU-DRV-CAP]`, `[PURE-GPU-NO-PY-GEN]`, `[PURE-GPU-FALLBACK-EXPIRY]`.

---

## 6. Dual-Arch A100 (`sm_80`) + H100 (`sm_90a`) Verification & Statistical Benchmark Protocol

1. Wave-scoped suffix-aware `ptxas -O3 --verbose` zero-spill SASS gate across `CERTIFIED_PTXAS_TARGETS` (all `1,291` manifest entries).
2. 4-tool `compute-sanitizer` (`memcheck`/`racecheck`/`initcheck`/`synccheck` = `0/0/0/0`) + `make check-ml-sanitizers` (ASan/UBSan/TSan + live host trace tests).
3. Matched cold/warm startup latency (`< 1 ms` warm L2 hit) & `--lib -Os` binary size gate.
4. Exact MPFR `>= 4.1` unary/binary numerical parity + cancellation-safe GEMM/reduction bounds.
5. **Two-part A-B-B-A statistical gate:** Part A pre-retirement wave non-inferiority (`CI_lo >= 0.990`, 2-look Student-t `alpha <= 0.05` + empirical outlier/sign-test robustness); Part B public `#1` certification via ONE simultaneous CI procedure controlling joint FWER `<= 0.05` across all `R` rivals (`WIN`: `min L_r > 1.010`; `EQUIV_PARITY`: `min L_r >= 0.990 && max U_r <= 1.010`; `NON_INFERIOR` / `FAIL` never claim `#1`).
6. Pure `make verify-ml` + `make check-pure-aln-gpu` + `make check-perf-guard` + `make check-pre-push` + `STRICT_IP_HITS=0`.

---

## 7. Dependency-Ordered Wave Execution Schedule

- `P1-W1`: Lint, 5-class manifest, `check-pre-push`, Perf-Guard prep, Python retirements & Class B Pure-`.aln` emitters.
- `P1-W2`: Layer 0A (`ext/ml/drv/`), `rt_gpu_cache.c`, fork/pin/transitive-builder, `check-ml-sanitizers`, Class A + `rt_cuda_swish_ln.h` strip, mock relocation.
- `P1-W3`: Remaining Class B strip (`-137,748` lit). `P1-W4`: Root `test_rt_*.c` (`-9,255`) + convertible `tests/ml/`.
- `P2-W1`: `gpu_ir` v2, `ptx_emit_sm80`, MPFR `gpu_math`, `O(I+V)` `ptx_opt`, `PureAlnGpuProofs.lean` (`42` public theorems).
- `P2-W2`: `ptx_emit_sm90a` + Hopper proofs (`56 >= 54` public theorems, `30` mutants). `P2-W2b`: Hopper `.c` retirement (`-56,277`).
- `P2-W3`: Class C (`38`) + Class D (`56`) strip (`-898,258` lit) + `pack-ptx.aln` retirement.
- `P2-W4`: Atomic single-owner host cutover (`rt_ffi_shell.c` + `lib/ml/gpu_rt/*.aln` + `daemon.aln` + Class E Blackwell rule).
- `P2-W5..P2-W13`: All `9` `.cu`/`.cuh` engines retired (`size.ext_ml_cu.loc == 0`).
- `P2-W14`: Native Blackwell `sm_100f` (`tcgen05`, PTX 9.0) + live qualification + delete final Class E fallback.

---

## 8. Integration Spikes & Scoped Deferrals

1. **CUDA Driver ABI Spike (`P1-W2`/`P2-W2`):** Validate TMA, `cuLaunchKernelEx`, `cuStreamGetId`, provenance queries, and concurrent `RELAXED` capture (incl. `cuMemFree_v2`, `OPUS-R15-04`).
2. **Cache/ABI/Daemon Spike (`P1-W2`):** Validate dirfd L2 swap-race, `--strict-c-abi` `u32`/`i32` limb compile, `--lib -Os` size, and `--out-obj` `daemon.aln` (`<= 150` LOC fallback `main()` if needed).
3. **ROCm/HIP Spike (`P1-W2`):** Verify `alien_gpu_drv_hip.c` portable `CORE_REQUIRED` + `GRAPH` prototypes.
4. **Metal & Vulkan Self-Contained Build Checks (`P2-W4`):** Validate `rt_metal_ops.m <= 800` and `rt_vulkan_*.{c,h} <= 400`.
5. **Blackwell `sm_100f` Native Qualification (`P2-W14`):** Deferred to `P2-W14` under the exact Blackwell `P2-W4` rule of Section 3 (provenance-ordered PTX stripping).
