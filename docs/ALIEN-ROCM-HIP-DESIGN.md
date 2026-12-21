# Alien Pure-Alien AMD ROCm 7.0 / HIP Backend Design (`ext/ml/rocm`)

This document specifies the standalone, **100% Pure-Alien (`.aln`) + Freestanding Typed Alien-S** AMD ROCm 7.0 / HIP backend under `ext/ml/rocm/`. It brings AMD CDNA3 (`gfx942`) and CDNA4 (`gfx950`) GPU execution to Alien's ML stack (Tier-1 ops, `AlienFSM`, `AlienEmbed`, and `AlienServe`) with **+0 lines of C, C++, CUDA, HIP, or Python source files** and **zero `DT_NEEDED` impact** on the core `alien` binary or `libalien_ml_rt.so`.

## 1. Design Principles & Isolation Boundaries

- **100% Pure-Alien & Typed Alien-S (`+0` Non-`.aln` Source LOC):** Every ABI definition, FP8/BF16 codec, interval loan registry, `hipBLASLt` cache, 256-byte VRAM pool, Wave64 `hipRTC` kernel generator, driver FFI wrapper, checked C-ABI export, and benchmark CLI is authored in compiled Alien (`.aln`) or freestanding zero-GC [Typed Alien-S](ALIEN-S.md). Zero `.c`, `.h`, `.cu`, `.cuh`, `.cpp`, or `.py` files exist under `ext/ml/rocm/`.
- **Strict Capability Separation:** Five core logic modules compile cleanly under `--caps none` with zero capability tokens and zero `extern-c` declarations. All dynamic library FFI (`libamdhip64`, `libhiprtc`, `libhipblaslt`) is isolated to three thin outer modules (`rocm_drv.aln`, `rocm_c_abi.aln`, `rocm_bench_cli.aln`).
- **Zero Impact on Core Binaries:** ROCm/HIP shared libraries are linked strictly into opt-in artifacts (`build/rocm/libalien_rocm_rt.so` and `build/rocm/alien_rocm_bench`). Core `build/alien`, all 17 native tools, and `libalien_ml_rt.so` carry zero ROCm `DT_NEEDED` dependencies.
- **Alignment with Pure-`.aln` GPU Policy:** Follows the architecture of the [Alien Pure-`.aln` GPU Stack Design](ALIEN-PURE-ALN-GPU-DESIGN.md), avoiding hand-written `.cu`/`.cuh` files and checked-in binary/assembly dumps.

## 2. File Inventory (10 Files Under `ext/ml/rocm/`: 9 `.aln` Files + `Makefile`)

- **Pure `--caps none` Modules (5 files):**
  - `ext/ml/rocm/rocm_abi.aln` (851 LOC): ROCm 7.0.x ABI constants, unified disjoint error codes (`0..-16`), version/architecture admission validators, and the 96-verb lexicographically sorted default-deny wire manifest with zero-allocation `O(log V)` static balanced binary decision trees.
  - `ext/ml/rocm/rocm_fp8.aln` (122 LOC): Bit-exact 8-bit OCP <-> CDNA3 FNUZ FP8 codecs (`E4M3` and `E5M2`), IEEE F32 <-> BF16 RNE conversion with canonical `0x7FFF` NaN, IEEE `-Inf` constants, and the FP8 GEMM admission validator.
  - `ext/ml/rocm/rocm_loans.aln` (957 LOC): Pure immutable 3-tree augmented AVL interval loan registry (`blocker_tree`, `async_raw_tree`, `borrowed_tree`).
  - `ext/ml/rocm/rocm_lt_cache.aln` (861 LOC): `O(1)` 256-entry `hipBLASLt` heuristic LRU cache, 16-stream workspace LRU with pinned capture-stream workspace, and 256-byte size-bucketed `HipPool` with live tracking, monotonic handle IDs, and detached zombie queue.
  - `ext/ml/rocm/rocm_kernels.aln` (684 LOC): Programmatic zero-header Wave64 HIP kernel source generators (19 kernels across 4 modules) and strict IEEE `hipRTC` flag builder.
- **Freestanding Typed Alien-S Leaf Module (1 file):**
  - `ext/ml/rocm/rocm_leaves.aln` (131 LOC): 14 zero-GC, zero-relocation Typed Alien-S leaves (`rocm_s_*`) compiled via `ext/ml/kernels/build_fs_leaf_obj.aln` under `--strict-unpriv` and linked into `libalien_rocm_rt.so` (via `librocm_leaves.a` with `-Wl,--exclude-libs`) and `alien_rocm_bench`.
- **Direct FFI, Checked C-ABI & Benchmark CLI Modules (3 files):**
  - `ext/ml/rocm/rocm_drv.aln` (1,617 LOC): Direct `(extern-c ...)` bindings for `libamdhip64`, `libhiprtc`, and minimal `libhipblaslt` version probe, certified 2-tier race-free fork-safe `O(1)` warm-path singleton, sticky fatal HIP taint latch, ROCm 7.0.x version + `gfx942`/`gfx950` Wave64 admission, HSACO compilation with mandatory `localSizeBytes == 0` spill check, and zero-alloc pre-mapped `gs` scratch `kparam` launch path.
  - `ext/ml/rocm/rocm_c_abi.aln` (603 LOC): 16 checked neutral C-ABI exports (`(export-c ...)`) for `libalien_rocm_rt.so`, linked against `rocm_leaves.o` span/overlap/FSM validators with explicit `i64` element-capacity and HIP 32-bit grid-dimension checks.
  - `ext/ml/rocm/rocm_bench_cli.aln` (1,022 LOC): Gate B hardware poisoned-output full-element parity, `hipGraph` replay, and `hipEventElapsedTime` benchmark CLI (`build/rocm/alien_rocm_bench`).
- **Build Manifest (1 file):**
  - `ext/ml/rocm/Makefile` (95 LOC): Targets `lib`, `cli`, `leaves`, `check`, and `clean`.

## 3. ROCm 7.0 ABI Tuple & Hardware Admission

`rocm_abi.aln` pins the exact ROCm 7.0.x ABI constants and fails closed outside the admitted version and architecture window. `rocm_drv.aln` enforces both ROCm 7.0.x version admission (`hipRuntimeGetVersion` and `hiprtcVersion`) and `gfx942`/`gfx950` Wave64 admission at `rocm-init-device!`:

- **Neutral Backend & Device Tags:** `ROCM-DEVICE-TYPE = 10` (DLPack `kDLROCM`), `ROCM-BACKEND-ROCM = 2` (alongside CPU `0`, CUDA `1`, Metal `3`, Vulkan `4`).
- **Data Types (`hipDataType`):** `HIP_R_32F = 0`, `HIP_R_64F = 1`, `HIP_R_16F = 2`, `HIP_R_8I = 3`, `HIP_R_16BF = 14`, OCP `HIP_R_8F_E4M3 = 28`, OCP `HIP_R_8F_E5M2 = 29`, CDNA3 FNUZ `HIP_R_8F_E4M3_FNUZ = 1000`, CDNA3 FNUZ `HIP_R_8F_E5M2_FNUZ = 1001`.
- **BLAS & Epilogue Enums:** `HIPBLAS_OP_{N,T,C} = 111/112/113`, `HIPBLAS_COMPUTE_{16F,32F,32F_FAST_16F,32F_FAST_16BF,32F_FAST_TF32,64F,32I} = 0/2/4/5/6/7/9`, `HIPBLAS_GEMM_DEFAULT = 160`, `HIPBLASLT_EPILOGUE_{DEFAULT,RELU,BIAS,RELU_BIAS,GELU,GELU_BIAS} = 1/2/4/6/32/36`.
- **Probed Struct Layouts:** `hipDeviceProp_tR0600` minimum size `1472 B` (`warpSize` at offset `308`, `gcnArchName` at offset `1160`), `hipblasLtMatmulAlgo_t` exact size `24 B`, `hipblasLtMatmulHeuristicResult_t` exact size `56 B`.
- **ROCm 7.0.x Version Admission Window (Enforced in Wave 1 Runtime):**
  - HIP runtime version in `[70000000, 70099999]` (`ROCM-MIN-HIP-VER` .. `ROCM-MAX-HIP-VER`, e.g., `70051831`; rejects HIP 6.x and HIP 7.1+ such as `70100000`), enforced at `rocm-init-device!`.
  - `hipRTC` version exactly `(7, 0)` (`rocm-hiprtc-ver-ok?`), enforced at `rocm-init-device!`.
  - `hipBLASLt` version in `[100000, 199999]` (e.g., `100200`), probed in `alien_rocm_bench`.
- **Future Wave 2 Compatibility Validators (`rocm_abi.aln` Pure Checks Only; Not Loaded or Linked in Wave 1):**
  - `rocBLAS` version string starting with `"5.0."`.
  - `RCCL` version in `[22600, 22699]` (e.g., `22606`).
- **Architecture & Wavefront Admission:** Admits `gfx942` (CDNA3, `rocm-arch-uses-fnuz?` = `t`) and `gfx950` (CDNA4, `rocm-arch-uses-fnuz?` = `nil`) with optional `:feature` suffixes only when `warpSize == 64` (`ROCM-WAVE-SIZE`). Rejects Wave32 (`warpSize == 32`), RDNA (`gfx1100`), and malformed prefixes (`gfx9420`).
- **Unified Disjoint Error Codes (`0..-16`):** Single authoritative range defined in `rocm_abi.aln` and re-exported by `rocm_drv.aln`:
  - `ROCM-OK = 0`, `ROCM-ERR-INVALID = -1`, `ROCM-ERR-HIP = -2`, `ROCM-ERR-OOM = -3`, `ROCM-ERR-BUSY = -4`, `ROCM-ERR-OVERLAP = -5`, `ROCM-ERR-UNSUPPORTED = -6`, `ROCM-ERR-INIT = -7`, `ROCM-ERR-DTYPE = -8`, `ROCM-ERR-POISONED = -9`, `ROCM-ERR-CAPTURE-UNPREPARED = -10`, `ROCM-ERR-FORKED = -11`, `ROCM-ERR-TAINTED = -12`, `ROCM-ERR-SPILL = -13`, `ROCM-ERR-CAPTURING = -14`, `ROCM-ERR-OOB = -15`, `ROCM-ERR-ALIGN = -16`.

## 4. 96-Verb Sorted Default-Deny Wire Manifest & Wave 1 vs Wave 2 Scoping

`rocm_abi.aln` embeds a lexicographically sorted 96-verb manifest queried via zero-allocation static balanced binary decision trees of depth `<= 7` (`O(log V)`, `0` `rt_vec_alloc` heap allocations across all 4 manifest lookups: `rocm-verb-lookup` / internal `verb-idx`, `rocm-verb-name-at`, `rocm-verb-disp-at`, and `rocm-verb-wired-at`, plus `rocm-verb-wired?` and `rocm-manifest-sorted?`). Any verb absent from the manifest (including empty strings, unknown verbs, and removed legacy verbs such as `STREAM_CAP_SET`) resolves to `ROCM-DISP-DENY (0)` and is rejected unconditionally.

- **Disposition Classes:**
  - `ROCM-DISP-DENY (0)`: Absent from manifest; refused in both eager and capture modes.
  - `ROCM-DISP-CAPTURE (1)`: Allowed both eagerly and inside active `hipGraph` stream capture (e.g., `ALLOC`, `GEMM`, `BMM`, `FP8_LT_GEMM`, `FLASH_ATTN_FWD`, `PING`).
  - `ROCM-DISP-EAGER (2)`: Eager-only; refused during active stream capture (e.g., `UPLOAD`, `DOWNLOAD`, `FREE`, `SYNC`, `FP8_LT_PREPARE`, `CU_POOL_TRIM`).
  - `ROCM-DISP-CONTROL (3)`: Capture lifecycle control (`CGRAPH_BEGIN`, `CGRAPH_END`).
  - `ROCM-DISP-CONTAINER (4)`: Batch/plan container verbs (`BATCH_INLINE`, `BATCH_RUN`, `PLAN_CREATE`, `PLAN_CREATE_INLINE`, `PLAN_RUN`, `EXT_MULTI`).
- **Wave 1 vs Wave 2 Scoping:**
  - **Wave 1 (Implementation Target):** Pure `--caps none` ABI/FP8/AVL-loan/`LtCache`/`HipPool` state-machine contracts (`rocm_abi`, `rocm_fp8`, `rocm_loans`, `rocm_lt_cache`), freestanding `rocm_leaves.o` linked into `libalien_rocm_rt.so` and `alien_rocm_bench`, and the direct HIP/`hipRTC` C-ABI driver (`rocm_drv`, `rocm_c_abi`, `rocm_bench_cli`) plus all 19 Wave64 kernels (`rocm_kernels`).
  - **Wave 2 (Follow-On Integration):** Wiring the full 96-verb server dispatcher, loan registry, and `LtCache`/`HipPool` into the ML RPC runtime. The parallel 96-verb `rocm-verb-wired?` decision tree reports Wave 1 manifest-planned live-vs-deferred status without loosening default-deny validation (server RPC wiring is Wave 2).

## 5. FP8 OCP <-> CDNA3 FNUZ & BF16 Codecs

`rocm_fp8.aln` (mirrored in freestanding `rocm_leaves.aln`) provides bit-exact scalar and slice codecs:

- **OCP E4M3FN <-> CDNA3 E4M3FNUZ:** Maps `+/-0.0` (`0x00`, `0x80`) to `0x00` and `+/-NaN` (`0x7F`, `0xFF`) to FNUZ NaN `0x80`; preserves all other bit patterns with a `0.5x` exponent bias shift per transcoded operand, compensated by `2.0x` GEMM `alpha` per transcoded operand (`4.0x` when both `A` and `B` are transcoded from OCP to FNUZ). Reverse mapping converts `0x80` -> `0x7F` and saturates FNUZ max (`+/-0x7F`) to `+/-0x7E`.
- **OCP E5M2 <-> CDNA3 E5M2FNUZ:** Maps `+/-0.0` to `0x00` and all `exp == 31` (`Inf`/`NaN`) bytes to `0x80`; reverse mapping converts `0x80` -> `0x7F` and saturates `exp == 31` finite values to `+/-0x7B`.
- **IEEE F32 <-> BF16 RNE:** Round-to-nearest-even rounding with canonical quiet NaN `0x7FFF` on all binary32 NaNs, exact `+/-0.0` and `+/-Inf` preservation, and zero-low-16 widening back to binary32.
- **FP8 GEMM Admission (`rocm-fp8-gemm-valid?`):** Requires homogeneous FP8 family (`OCP x OCP` or `FNUZ x FNUZ`), rejects `E5M2 x E5M2`, rejects FP8 bias dtypes, admits epilogue codes `0..5` (rejecting unsupported `SILU` codes `6`/`7`), rejects NaN `alpha`, and caps `|alpha| <= FLT_MAX / 4` when OCP -> FNUZ transcode scaling is active.

## 6. Three-Tree Augmented AVL Loan Registry

`rocm_loans.aln` enforces device-pointer memory safety across asynchronous streams and borrowed DLPack spans in strict `O(log n)` / `O((1 + k) log n)` time with zero mutation on read-only queries:

- **`blocker_tree` (Owned, Retiring-Tombstone, Quarantined Spans):** Augmented with `max-end` and `q-max-end` (quarantined-only maximum endpoint). Quarantine queries (`loan-reg-has-quarantined?`, `loan-reg-has-quarantined-counted`) prune entire non-quarantined subtrees in `O(log n)` node visits (`<= 20` visits on 520 intervals).
- **`async_raw_tree` (In-Flight Async Raw-Pointer Spans):** Augmented with `max-end`, `e-max-output`, top-2 distinct `(session-id, stream-id)` queue keys (`qkey1`/`max1`, `qkey2`/`max2`), and top-2 distinct session IDs (`sid1`/`smax1`, `sid2`/`smax2`).
  - Handles `(0, 0)` queue keys safely without sentinel aliasing.
  - Enforces hard per-queue backpressure (`ROCM-MAX-PENDING-ASYNC-RAW = 64`), returning `(err busy)` before GPU enqueue on overflow.
  - Reclaims empty per-queue count map entries immediately when pending count reaches `0`.
- **`borrowed_tree` (External Borrowed Handles):** Rejects zero-length spans (`(err zero-length)`), negative spans (`(err invalid-span)`), and unsigned 64-bit `lo + nbytes` wrap (`(err overflow)`), and supports read-only `O((1 + k) log n)` overlap collection (`loan-reg-collect-borrowed`).

## 7. `hipBLASLt` Heuristic Cache, Workspace LRU & 256B `HipPool`

`rocm_lt_cache.aln` provides `O(1)` lookup, `O(1)` eviction, and capture-safe workspace management:

- **Heuristic Cache (`LtCache`):** Indexed by an 18-field `LtKey` (dimensions, transposes, dtypes, compute type, epilogue, batch count, leading dimensions, arch ID) over a doubly-linked HAMT LRU capped at `ROCM-LT-CACHE-CAP = 256` entries (`512` hash buckets). During active `hipGraph` capture, cache misses fail closed with `(err capture-unprepared)`.
- **Per-Stream Workspace LRU & Pinned Capture Workspace:** Tracks up to `ROCM-LT-MAX-STREAMS = 16` normal streams (minimum `32 MiB` default workspace). The designated capture stream workspace (`lt-cache-prepare-capture-ws`) is stored in a dedicated `CapWs` slot outside the normal stream LRU so normal stream churn can never evict an active capture workspace.
- **256-Byte Size-Bucketed `HipPool`:** Rounds allocations up to `256 B` multiples (rejecting `<= 0` and u64 wrap), provides `O(1)` bucket reuse on clean frees while issuing strictly monotonic handle IDs on every allocation (including reuse, preventing stale-free aliasing against a recycled buffer), prevents quarantined buffers from ever re-entering free lists, supports soft-cap LRU trim (`pool-set-cap`, `pool-trim`) and watermark reset (`pool-reset-peak`), and enforces an explicit `live -> detached -> zombie -> drained` lifecycle state machine (`pool-free` with `exported? = t` transitions `live -> detached` returning `'deferred` while retaining active bytes and rejecting duplicate frees, `pool-enqueue-zombie` moves detached or live buffers onto the zombie queue and releases active bytes, and `pool-drain-zombies` drains all queued zombies in `O(k)` time while rejecting subsequent re-enqueue attempts with `(err invalid-zombie)`).

## 8. 19 Programmatic Wave64 `hipRTC` Kernels

`rocm_kernels.aln` emits self-contained, zero-header HIP C++ kernel source strings compiled at runtime via `hipRTC` with strict IEEE flags `("-fno-fast-math" "-ffp-contract=off" "--offload-arch=<arch>" "-O3")`:

- **Shared Wave64 Invariants:** Every module embeds the compile-time Wave64 architecture guard `#if !defined(__gfx942__) && !defined(__gfx950__)` (`0` warnings under `-Wall -Wextra`, zero deprecated `__AMDGCN_WAVEFRONT_SIZE` usage), canonical `0x7FFFu` BF16 NaN rounding, strict-aliasing-safe `__builtin_memcpy` 128-bit `alien_u32x4` vector helpers (`alien_ld_u32x4` / `alien_st_u32x4`, zero `reinterpret_cast`, lowering to `global_load_dwordx4` / `global_store_dwordx4` verified on both `gfx942` and `gfx950`), Wave64 `__shfl_xor(..., 64)` and subwarp-16 reductions, and runtime verification in `rocm_drv.aln` rejecting any kernel with `localSizeBytes > 0` (`ROCM-ERR-SPILL`).
- **Tier-1 Module (`rocm-tier1-hip-src`, 8 kernels):** `alien_rmsnorm_f32`, `alien_softmax_f32` (with explicit anti-WAR `__syncthreads()` between max read and sum write on shared `s_part[4]`), `alien_swiglu_f32`, `alien_rope_f32` (per-row `[rows, half]` table indexing via `cos_t[cidx]` and `sin_t[cidx]`), `alien_cast_f32_bf16`, `alien_cast_bf16_f32`, `alien_fp8_ocp_e4m3_to_fnuz_u8`, `alien_fp8_ocp_e5m2_to_fnuz_u8`.
- **AlienFSM Module (`rocm-fsm-hip-src`, 4 kernels):** `alien_fsm_apply_mask_fp32` (`0xFF800000u`), `alien_fsm_apply_mask_fp16` (`0xFC00u`), `alien_fsm_apply_mask_bf16` (`0xFF80u`), all using 64-bit `alien_i64 base_idx` indexing, plus `alien_fsm_argmax_fp16` (lowest-index tie-breaking).
- **AlienEmbed Module (`rocm-embed-hip-src`, 3 kernels):** `alien_embed_hip_rmsnorm_bf16`, `alien_embed_hip_flash_varlen_bf16` (online-softmax ragged FlashAttention, `D <= 128`, validating `s0 < 0 || s1 < s0 || s1 > total_tokens` before computing `seqlen = s1 - s0`), `alien_embed_hip_pool_bf16` (mean/last/cls with optional L2 norm and `total_tokens` OOB bounds validation `s1 <= total_tokens`).
- **AlienServe Module (`rocm-serve-hip-src`, 4 kernels):** `alien_serve_hip_embed_lookup` (bounds-checked 128-bit vectorized lookup), `alien_serve_hip_rmsnorm`, `alien_serve_hip_gemv_bf16` (Wave64 vectorized BF16 GEMV), `alien_serve_hip_decode_attn_bf16` (GQA online-softmax flash-decode).

## 9. Freestanding Typed Alien-S Leaves, 2-Tier Singleton & Checked C-ABI

- **Freestanding Leaves (`rocm_leaves.aln`):** 14 leaves (`rocm_s_align256`, `rocm_s_pool_bucket`, `rocm_s_span_valid`, `rocm_s_span_overlaps`, `rocm_s_span_contained`, 4 scalar FP8 codecs, 2 bulk slice FP8 transcoders, `rocm_s_f32_bits_to_bf16_u16`, `rocm_s_fsm_validate_dims`, `rocm_s_fsm_validate_ptrs`) compiled to `ET_REL` ELF64 `.o` via `ext/ml/kernels/build_fs_leaf_obj.aln`, gated by `build/alien-ir-verify --strict-unpriv` with zero relocations, zero undefined symbols, and zero `.data`/`.rodata`/`.bss`. `rocm_leaves.o` is archived into `librocm_leaves.a` and linked into `libalien_rocm_rt.so` with `-Wl,--exclude-libs,librocm_leaves.a` so internal `rocm_s_*` symbols stay hidden from the shared-library dynamic symbol table, and is also linked into `alien_rocm_bench`. Its span/overlap/FSM validators enforce bounds, alignment, and disjointness across the 11 kernel-launch C-ABI exports.
- **Certified 2-Tier Race-Free, Fork-Safe `O(1)` Warm-Path Singleton (`rocm_drv.aln`):**
  - **Warm Path (`O(1)`, zero `/proc` open, zero string/GC/libc `malloc` allocations):** Uses pure 60-bit integer mixing (`AT_RANDOM` -> `gs-va`, `h1`) with zero string, GC, or libc `malloc` allocations on the warm fast path (SHA-256 VMA names are computed on cold miss only). Probes deterministic `gs_va` with `access(gs_va, 0)` across pages `0`, `1`, and `2`, requiring `EFAULT` on page `2` as the publication sentinel (after the 3-page `memfd` is published via `munmap(gs + 2*ps, ps)`) plus `magic`, 60-bit `AT_RANDOM` tag `h1`, and `ready == 1`.
  - **PID-Free VMA, Cold-Init Lock PID Tagging & Instant Fork Detection:** Maps the singleton under the PID-free `memfd` name `alien_rocm_gs_<h0>` while storing `creator_pid` at offset `+16`; any forked child sees the inherited VMA immediately and fails closed with `ROCM-ERR-FORKED` (`-11`) whenever `creator_pid != getpid()`. The cold-init lock VMA (`alien_rocm_lk_<h0>`) is mapped `PROT_READ | PROT_WRITE` (`MAP_SHARED | MAP_FIXED_NOREPLACE`) and stores `creator_pid` at offset `+0` so a child forked mid-cold-init still fails closed immediately with `ROCM-ERR-FORKED` (`-11`) rather than deadlocking on an inherited lock.
  - **Cold Path Serialization:** Uses that `MAP_SHARED | MAP_FIXED_NOREPLACE` lock VMA with Dekker confirmation across `/proc/thread-self/maps` so concurrent first-entry threads never race on mutex initialization or publication.
- **Zero-Alloc Launch Path, Uniform Fork/Taint Gating & Checked C-ABI (`rocm_drv.aln` + `rocm_c_abi.aln`):**
  - `libalien_rocm_rt.so` exports 16 neutral C-ABI symbols split into 5 metadata/control exports (`alien_rocm_backend_id`, `alien_rocm_device_type`, `alien_rocm_init_device`, `alien_rocm_thread_is_capturing`, `alien_fsm_gpu_backend_id`) and 11 kernel-launch exports (4 `alien_fsm_gpu_*` ops, 3 `alien_embed_hip_*` ops, 4 `alien_serve_hip_*` ops).
  - The 2 pure identity queries (`alien_rocm_backend_id`, `alien_fsm_gpu_backend_id`) and `alien_rocm_device_type` return static constants; `alien_rocm_init_device` enforces fork/taint checks plus ROCm `7.0.x` + `gfx942`/`gfx950` Wave64 admission; `alien_rocm_thread_is_capturing` enforces fork/taint checks and queries `hipStreamIsCapturing`.
  - All 11 kernel-launch exports validate device pointer spans (alignment, u64 wrap via `rocm_s_span_valid`, output disjointness via `rocm_s_span_overlaps`), explicit `i64` element-capacity parameters (`INT64_MAX`-safe; FSM `logits_cap`/`bitmask_cap`/`out_cap` via `rocm_s_fsm_validate_dims`, Embed/Serve per-buffer `*_cap`), and HIP hardware grid bounds (`gridDim.x * blockDim.x < 2^32`, i.e., `gx <= 16777215` for `bx = 256`; `gy <= 65535`; `gz <= 65535`), then stage kernel parameters via `rocm-launch-begin!`, `rocm-kp-u64!`, `rocm-kp-u32!`, `rocm-launch-commit!`, and `rocm-launch-abort!` using pre-mapped `gs` scratch memory (`+4096..8191`) under `rocm-lock!` with zero heap allocations on the hot path.
  - Uniform fork+taint gating and sticky-fatal taint latching (HIP error codes `700`, `709`, `710`, `716`, `717`, `718`, `719`) are enforced across all 22 HIP/`hipBLASLt` wrappers and kernel launches, latching the process-wide `tainted` flag under `rocm-lock!` so all subsequent calls fail closed with `ROCM-ERR-TAINTED` (`-12`). Partial module load failures clean up stale `fn[]` slots before returning an error.
  - Active and invalidated stream captures are checked before device init or module compilation, returning `ROCM-ERR-CAPTURING` (`-14`) on invalidated captures and `ROCM-ERR-CAPTURE-UNPREPARED` (`-10`) on unprepared device/module launches during active capture.

## 10. Gate A & Gate B Acceptance Criteria

The following acceptance criteria govern the Wave 1 implementation commit (this standalone design commit defines the specification ahead of implementation):

- **Gate A Acceptance Criterion (CPU-Only, Mandatory in CI & `tests/ml/run_ml_tests.aln` `pure_gpu`/`cpu`/`all`):**
  - `./build/alien-run --lib-dir lib --lib-dir ext/ml/rocm tests/ml/m35_rocm_pure_aln_test.aln` must exit `0` and print `M35_ROCM_PURE_ALN_OK`.
  - Must verify `--caps none` compilation and source purity on all 5 pure modules, optional-tool `[SKIP]`-safe `make -C ext/ml/rocm check`, zero non-`.aln` source files under `ext/ml/rocm/`, all 17 disjoint `rocm_abi` error codes (`0..-16`), ROCm `7.0.x` version validators, `gfx942`/`gfx950` Wave64 admission, exhaustive 96-verb manifest consistency, 256-code `rocm_fp8` codecs and GEMM matrix, 520-interval `rocm_loans` `O(log n)` pruning + `(0, 0)`/`cap = 64`/`qkey`-mismatch/borrowed checks, `rocm_lt_cache` LRU + `CapWs` replacement + capture-unprepared fail-closed + `HipPool` monotonic handle ID reuse, stale-free rejection, `live -> detached -> zombie -> drained` lifecycle, and double-free/unknown/size-mismatch/zombie guards, all 19 Wave64 kernel declarations and structural invariants (`__builtin_memcpy`, zero `reinterpret_cast`, `#if !defined(__gfx942__) && !defined(__gfx950__)`, `total_tokens`, `s0 < 0 || s1 < s0 || s1 > total_tokens` before `seqlen = s1 - s0` in `alien_embed_hip_flash_varlen_bf16`, FSM `alien_i64 base_idx`, per-row RoPE), and freestanding `rocm_leaves.aln` ELF64 `.o` generation under `--strict-unpriv`.
- **Offline ROCm 7.0 LLVM Code-Object v5 Audit (Manual / ROCm Toolchain, Distinct from Live Hardware Gate B):**
  - Compiling all 4 emitted modules (`19` kernels) offline with ROCm 7.0 LLVM (`-fno-fast-math -ffp-contract=off -O3 -Wall -Wextra`) for both `--offload-arch=gfx942` (MI300X) and `--offload-arch=gfx950` (MI350X) must produce `38/38` `0`-warning, `0`-spill ELF64 HSACO kernels (`wavefront_size = 64`, `private_segment_fixed_size = 0`, `vgpr_spill_count = 0`, `sgpr_spill_count = 0`, lowering 128-bit accesses to `global_load_dwordx4`/`global_store_dwordx4`); `rocm_bench_cli.o` and `libalien_rocm_rt.so` must link cleanly against `librocm_leaves.a` (`-Wl,--exclude-libs`) and ROCm 7.0 `libamdhip64`, `libhiprtc`, and `libhipblaslt` with zero unresolved symbols.
- **Gate B Acceptance Criterion (Live AMD CDNA3/CDNA4 ROCm 7.0 Hardware):**
  - On a live MI300X (`gfx942`) or MI350X (`gfx950`) ROCm 7.0 host, `make -C ext/ml/rocm all` against `/opt/rocm/lib` (`libamdhip64`, `libhiprtc`, `libhipblaslt`) and `build/rocm/alien_rocm_bench` must verify live `gfx942`/`gfx950` + `warpSize == 64` admission, `hipRTC` HSACO compilation with `localSizeBytes == 0` across all 19 Wave64 kernels, `[GATE_B]` poisoned-output (`0xAA`) full-element GPU-vs-CPU numerical parity via the shipped checked C-ABI over non-constant ramp inputs across Tier-1 (including both E4M3 and E5M2 256-code FP8 checks), `AlienFSM`, `AlienEmbed`, and `AlienServe`, checked `hipBLASLt` and cleanup return codes, `hipGraph` capture and replay, and deterministically initialized `[BENCH]` `hipEventElapsedTime` GPU latency timings.
