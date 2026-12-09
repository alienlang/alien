# Alien-ML: Full-Stack Machine Learning Extension (`ml`)

Status: **Design v3.1 (Converged: Unanimous APPROVE from Opus, Codex, Neon; Milestones M0-M14 Landed on `main`)** (2026-12-03, updated 2026-12-06)
Scope: **Opt-in Extension** (`lib/ml/`, `ext/ml/`, `tests/ml/`, `examples/ml/`)
Core Alien Impact: **Zero bytes added to core compiler (`src/xa_*.aln`), embedded stdlib, or default static ELF64 binaries**

---

## 1. Vision, Honest Scope & Core Invariants

Modern ML stacks are split across Python (model authoring and orchestration), C++ (tensor runtime and memory management), CUDA C++ / Triton (GPU kernels), and C++/NCCL/Ray (distributed training). This split causes graph-capture fragility around Python mutation, slow C++/CUDA rebuilds, duplicated shape/type invariants, and high token overhead for AI agents.

**Alien-ML** tests whether a single S-expression language can span the full stack cleanly, from distributed training and model authoring down through autodiff, graph fusion, and GPU kernel compilation to NVIDIA PTX:

1. **Pure-by-default graph construction**: Tensor operations build immutable computation DAGs with zero I/O or hidden state. One explicit effectful boundary (`ml-run!`) executes and realizes graphs, keeping autodiff, fusion, and distributed collective graphs pure and sound.
2. **Staged macros, uniform ASTs, and fast compilation**: Model code, graph transforms, and GPU kernels live in one S-expression AST with human-readable `--render py` / `--render rust` views.
3. **Alien-S-GPU kernel dialect**: Extends Typed Alien-S's no-GC, unboxed, typed discipline to SIMT execution, lowering through a verified structured SSA GPU-IR to:
   - **NVIDIA PTX** (checked statically by real NVIDIA `ptxas`, checked for emitter faithfulness by a dedicated **PTX subset interpreter** `ptx_interp.aln`, and executed on GPU hosts via `libcuda.so.1`),
   - **Deterministic CPU SIMT simulator** (`simt_sim.aln`, catching OOB accesses and RAW/WAW/WAR shared and global races), and
   - **Compiled C11 CPU backend** (`cpu_emit.aln`, using structured uniform-region work-item coalescing).
4. **Honest hardware certification boundary**: On GPU-less x86-64 hosts, `ptxas` + `ptx_interp` + `mock_libcuda` verify PTX syntax/resources, emitted-PTX semantics relative to GPU-IR, and CUDA Driver ABI call sequences. They do **not** certify physical silicon accuracy or driver compatibility. **Production CUDA execution support is only claimed after running the suite on a physical NVIDIA GPU (`sm_80+`).**

### 1.1 Opt-in Extension & Dependency Policy

- **Zero Core Bloat**: All Alien code lives under `lib/ml/*.aln` (resolved via existing `--lib-dir lib` module lookup, e.g. `(import ml.tensor)` -> `lib/ml/tensor.aln`). Core `src/xa_*.aln`, `tools/*`, embedded stdlib, Stage-2 == Stage-3 fixed point, and `0 sorry` Lean 4 proofs are untouched. Extension modules do not need Stage-0 compliance.
- **Permitted Extension Dependencies**:
  - `cc` (C11 compiler with `-lm -ldl -pthread`) to build `ext/ml/alien-ml-rt` and compiled CPU kernels.
  - Runtime `dlopen` (zero compile-time CUDA/NCCL SDK dependency) of `libcuda.so.1`, optional `libcublas.so.13`/`.12`, and optional `libnccl.so.2` on GPU hosts.
  - NVIDIA `ptxas` / `nvdisasm` for PTX-to-SASS verification gates.
  - Python 3 + PyTorch 2.5.1 + NumPy + `decimal`/`mpmath` strictly for generating and checking differential golden fixtures in `tests/ml/` (never required at runtime).
- **Skip vs Mandatory Gate Rule**: On minimal developer hosts lacking an optional tool (e.g. `ptxas` or ASan), the standalone ML runner prints `[SKIP] <check>: <tool> not found`. A `[SKIP]` is **never** counted as passing a mandatory release/progression gate: advancing past M1b requires `ptxas` to actually run and pass (when CUDA toolkit is installed), advancing past M2a requires ASan/UBSan to actually run and pass, and claiming physical CUDA certification requires a real GPU run.
- **Honest Graduation Caveat**: Today's `ext/ml/` daemon preserves core Alien's static zero-libc ELF64 invariant. Any future in-process `!ffi` / `dlopen` core hook would deliberately opt out of static zero-libc ELF64 for binaries that enable it.

### 1.2 Live CUDA Execution (M6)

M6 adds CUDA execution for supported tensor operations, device selection, a per-session CUDA stream, and a cuBLAS fast path for `f32`/`f64` matmul. Supported tensor matmul falls back to generated PTX when cuBLAS is unavailable. The runtime loads CUDA libraries dynamically; building the Alien compiler or the CPU daemon does not require the CUDA SDK.

- In Alien, `(rt/rt-start rt-bin "cuda")` uses the daemon's default device (`ALIEN_ML_DEVICE_ID`, then ordinal `0`), and `(rt/rt-start-device rt-bin "cuda" 1)` explicitly selects visible ordinal `1`. Both return `(ok . session)` or `(err . message)`. Use `"auto"` when CPU fallback is acceptable, or `"cuda"` when you need startup to fail if CUDA is unavailable.
- `(rt/rt-info sess)` returns `(ok . fields)` with string keys and values such as `backend`, `device_id`, `sm_arch`, and `cublas_calls`, or `(err . message)` on RPC failure. See the [GPU runbook](ML-GUIDE.md#turnkey-nvidia-gpu-runbook-sm_80) for the training flags and telemetry.
- The `m6` test section exercises simulation, PTX interpretation, and mocked driver/BLAS behavior. The `cuda` section is a separate fail-closed certification gate and requires physical hardware.

---

## 2. Architecture Overview

```text
+-----------------------------------------------------------------------------+
| Tier 4: Distributed Training (lib/ml/dist.aln)                          |
|   - Process groups (orthogonal DP x TP), effect-ordered collective nodes    |
|   - DDP (global valid-token scaling), ZeRO-1, FSDP (layer-level fsdp-apply  |
|     with re-all-gather VJP), 1D TP (Col/RowParallelLinear, post-AR bias)    |
|   - Transport: daemon TCP ring (auth token) | libnccl.so.2 | actors (pure)  |
+-----------------------------------------------------------------------------+
| Tier 3: Model Development (lib/ml/{nn,optim,ckpt}.aln)                  |
|   - Pure functional PyTrees (lex-sorted keys), Linear, Embedding, RMSNorm,  |
|     LayerNorm, SwiGLU, RoPE, CausalSDPA, TransformerBlock, MiniGPT          |
|   - SGD, AdamW, cosine warmup LR, sharded grad-norm clip, Safetensors I/O   |
+-----------------------------------------------------------------------------+
| Tier 2: Pure Tensor Graph, Autodiff & Fusion                                |
|   (lib/ml/{shape,tensor,ops,autograd,graph,fuse}.aln)                   |
|   - Pure graph-building Tensor ops (zero I/O); one effectful ml-run!        |
|   - Pure reverse-mode AD: invocation-scoped TagLeaf(primal, path, tag) +    |
|     120-bit content-addressed interior IDs (higher-order & sibling safe)    |
|   - Static-shape ml-compile capture, IEEE-sound rewrites, pointwise &       |
|     1-/2-pass innermost-row reduction fusion -> Alien-S-GPU synthesis       |
+-----------------------------------------------------------------------------+
| Tier 1: Host-Device Runtime Bridge                                          |
|   (lib/ml/runtime.aln + ext/ml/alien_ml_rt.c)                           |
|   - User-owned trusted local daemon over 0600 AF_UNIX (ASCII-line RPC)      |
|   - Private 0700 session dir (flock-guarded) for 0600 /dev/shm blobs        |
|   - Per-session/epoch gen-tagged storage, transactional :donate liveness    |
|   - Runtime dlopen: libcuda.so.1 (PrimaryCtx), libcublas, libnccl.so.2      |
|   - Compiled C11 CPU backend + pure-Alien cpu-pure (--caps none) executor   |
+-----------------------------------------------------------------------------+
| Tier 0: Alien-S-GPU Dialect, Verifier & Backends + M0 Numeric Substrate     |
|   (lib/ml/{num,math_pure,bin_codec,philox}.aln)                         |
|   (lib/ml/{gpu_ir,gpu_fe,gpu_verify,ptx_emit,ptx_interp,                |
|                simt_sim,cpu_emit}.aln)                                      |
|   - No-GC typed kernel DSL, i64 global indexing, portable arithmetic/faults |
|   - Control-dependence uniformity verifier + explicit aliasing contract     |
|   - SSA GPU-IR -> PTX (ptxas + ptx_interp verified) + SIMT sim + C11 CPU    |
+-----------------------------------------------------------------------------+
```

---

## 3. Milestone M0: Pure Numeric Substrate (`num`, `math_pure`, `bin_codec`, `philox`)

Core Alien provides `f64` scalar floats (no scalar `f32`, no `exp`/`log`/`sin`/`cos`, no float bitcast builtin) and 61-bit signed fixnums (`fx*`). M0 establishes and empirically probes the exact numeric foundation before Tier 0 begins:

1. **Runtime Probes & Exact Integer Limbs (`lib/ml/num.aln`)**:
   - Empirically probe on the live compiler: (a) `f64` division-by-zero (`1.0 / 0.0`, `0.0 / 0.0`, `-0.0`), (b) `f32-vec` store rounding (round-to-nearest-even, subnormals, overflow to `±inf`), and (c) `fx*` overflow semantics. **Fallbacks if probes fail**: if `1.0 / 0.0` traps, construct `±inf`/`NaN` via `f64` literals (`(f64 "inf")`, `(f64 "nan")`) and detect `-0.0` via `(f64->str x)` (`"-0.0"`) or `bin_codec`; if `f32-vec` store is not RNE, implement software RNE `f32-round` inside `bin_codec`.
   - Module layering stays strictly acyclic: `num.aln` provides integer limbs (`u32`/`i32`/`u64`/`i64`, 16-bit-limb 32x32->64 mul) and `f64` predicates; `bin_codec.aln` depends on `num.aln` and provides IEEE bit packing/unpacking plus Boldo-Melquiond round-to-odd `f32-fma` (or `fma_f32` in `math_pure.aln` importing both `num` and `bin_codec`).
   - Exact wrapping `u32`/`i32` arithmetic using **16-bit limb decomposition for 32x32->64 products** (since `2^64` exceeds Alien's 61-bit signed fixnums!) and exact `u64`/`i64` arithmetic via `(lo32 . hi32)` limb pairs. DAG node IDs use **120-bit** `(pair id-lo id-hi)` pairs where each limb holds 60 non-negative bits `[0, 2^60 - 1]`.
   - `f32-round` via a 1-element `f32-vec` round-trip (benchmarked in M0).
   - **Correctly single-rounded `f32-fma` via Boldo-Melquiond round-to-odd**:
     - For `f32` inputs `a, b`, the product `p = a * b` is **exact** in `f64` (`24 + 24 = 48 <= 53` significand bits).
     - Compute error-free `(s, e) = two-sum(p, c)` in `f64`.
     - If `s` is finite and `e != 0`: decode `s`'s 64-bit IEEE representation (via `bin_codec` or exact significand parity), and if `s`'s significand LSB is `0` (even), step `s` by 1 `f64` ULP toward the sign of `e` (handling subnormal boundary and signed zero `fma(-0.0, 0.0, -0.0) = -0.0` and `fma(0.0, 0.0, -0.0) = +0.0` explicitly).
     - Apply `f32-round` to the odd-rounded `f64` value. Because odd-rounding eliminates double-rounding for all `f32` midpoints (including `a = b = 4097.0f, c = 2^-60 -> 16785410.0f`), this matches C `fmaf` bit-for-bit across ties, subnormals, overflow, and signed zeros!
2. **Pure Software libm (`lib/ml/math_pure.aln`)**:
   - Pure `--caps none` implementations of `exp2`, `exp`, `log2`, `log`, `sin`, `cos`, `tanh`, `rsqrt`, `pow`, `erf` and the `sigmoid`, `silu`, `gelu-exact` and `gelu-tanh` activations, allocation-free inside every kernel: exponent and mantissa fields travel through the fixnum window of `f64->bits` / `bits->f64`, and the 128-entry `exp` and `log` tables are byte-string literals read by `bytes-f64-at`.
   - **Published domains & ULP contracts** (verified against independent 50-digit high-precision `decimal` / `mpmath` golden fixtures, NOT Python `math` alone; worst errors measured over 1M-point audits per function against a 113-bit reference):
     - `exp2`, `exp`, `log2`, `log`, `sigmoid`: full IEEE `f64` range, `<= 0.51 ULP` in `f64` (`log` and `log2` are correctly rounded in all but about one case per million), `pow` `<= 0.53 ULP` (near-1 bases with `|y ln x|` up to 709 included), exact `±0.0`, `±inf`, `NaN`, overflow/underflow saturation and singly rounded subnormal results.
     - `tanh` `<= 0.54 ULP`, `erf` `<= 0.84 ULP`, `silu` and `gelu-tanh` `<= 1.5 ULP` down to their subnormal tails (`x e^x` and `x e^v` rounded once; `gelu-tanh` uses the exact constants `2 sqrt(2/pi)` and decimal `0.044715`), `gelu-exact` `<= 7 ULP` (bounded by the erfcx rational on `[0.5, 4)`), `rsqrt` = `1/sqrt(x)` (`<= 1.5 ULP`); all `<= 1 ULP` after `f32-round`. Signaling NaN arguments return quieted, and `pow` follows glibc for them (`pow(sNaN, 0)` and `pow(1, sNaN)` are NaN).
     - `sin`, `cos`: `<= 0.77 ULP` in `f64` for every finite `x`: a 2-part Cody-Waite reduction (4-part when the reduced argument is tiny) below `|x| = 2^20` and an exact Payne-Hanek reduction against 2/pi in 24-bit fixnum limbs above.
     - `pow(x, y)`: a double-double `log(x)` (about `2^-66` relative) times `y` feeds the `exp` kernel with a tail, with exact IEEE special cases (`pow(x, 0) = 1`, negative base + integer exponent).
3. **Pure IEEE-754 Binary Codec (`lib/ml/bin_codec.aln`)**:
   - Pure Alien encode/decode between `f32`/`f64`/`f16`/`bf16` and little-endian byte strings / `u8-vec`, handling subnormals, `-0.0`, `±inf`, and canonical quiet `NaN` (`0x7fc00000` for `f32`, `0x7e00` for `f16`, `0x7fc0` for `bf16`; non-canonical NaN inputs decode to `NaN` and re-encode to canonical quiet NaN, explicitly tested as a separate equivalence class in the exhaustive 65,536-pattern `f16`/`bf16` test!).
   - Used for `cpu-pure` tests, `f32-fma` odd-rounding, and small host fixtures; bulk `.safetensors` checkpoints run directly in `alien-ml-rt`.
4. **Stateless Philox-4x32-10 PRNG (`lib/ml/philox.aln`)**:
   - Exact 16-bit-limb implementation of Philox-4x32-10 (`key = (k0, k1)` 2x`u32`, `counter = (c0, c1, c2, c3)` 4x`u32`, standard Philox multipliers `0xD2511F53`/`0xCD9E8D57` and Weyl constants `0x9E3779B9`/`0xBB67AE85`).
   - Uniform `f32` maps `(u32 >> 8) * 2^-24` strictly into `[0.0, 1.0)`; normal `f32` uses Box-Muller with `(1.0 - u)` in `(0.0, 1.0]` and `math_pure.aln` (zero `log(0)` hazard). Verified bit-exact against reference Philox vectors. Weight init runs on host and uploads to device.

### 3.1 Cross-Backend Numeric, Precision & Oracle Contract

- **Storage vs Compute Dtypes**:
  - Kernel scalar types: M1 supports `f32`, `i32`, `u32`, `i64`, `u64`, `bool` (`f64` added in M2; `f16`/`bf16` storage-only with explicit `cast` to/from `f32` compute in M4).
  - Tensor & `.safetensors` storage dtypes: `f32` (`F32`), `f64` (`F64`), `bf16` (`BF16`), `f16` (`F16`), `i32` (`I32`), `i64` (`I64`), `u8` (`U8`), `bool` (`BOOL`). (`u32`/`u64` are kernel index/bitwise scalar types, not v1 Tensor storage dtypes.)
- **Exact PTX & C11 Rounding Consistency**:
  - PTX emits explicit `.rn` rounding on **ALL** float arithmetic (`add.rn.f32`, `sub.rn.f32`, `mul.rn.f32`, `div.rn.f32`, `sqrt.rn.f32`, `fma.rn.f32`) so `ptxas` never silently contracts `mul+add` into `fma`.
  - C11 compiles with `-std=c11 -O3 -ffp-contract=off -fno-fast-math` and uses explicit `fmaf`/`fma` only for `fma` ops.
  - `cuBLAS` sets `cublasSetMathMode(handle, CUBLAS_PEDANTIC_MATH)` explicitly (preventing silent TF32 contraction on `sm_80`) and documents row-major <-> column-major operand swapping (`C = A @ B` in row-major is `C^T = B^T @ A^T` in col-major).
  - In `cpu-pure`, Alien's builtin `f32-vec-sum`/`f32-vec-dot` accumulate in `f64` (documented explicitly); `cpu-pure` reductions are tested against `f64` oracles while `cpu-rt`/kernel reductions accumulate in `f32`.
- **Special Value Rules**:
  - `maximum`/`minimum`: **propagate NaN** everywhere (`max.NaN.f32`/`min.NaN.f32` on `sm_80+`; for `f64` in M2 where PTX 7.0/7.8 lacks `max.NaN.f64`, emit `setp.nan.f64` + `selp`).
  - Fully-masked softmax row (`-inf` everywhere): returns `NaN` (matching PyTorch `softmax`).
  - Empty reductions: `sum([]) = 0.0`, `mean([]) = NaN`, `max([]) = error`.
  - Explicit separation of IEEE-rounded ops (`div`, `sqrt`, `fma`) from approximate GPU intrinsics (`exp2-approx`, `log2-approx`, `rsqrt-approx`, `f32` only, `<= 2 ULP`).
- **Four Distinct Verification Claims (Never Conflated)**:
  1. **Emitter faithfulness**: `ptx_interp(ptx_emit(ir)) == simt_sim(ir)` bit-for-bit on deterministic non-atomic ops (verifies exact NaN/signed-zero/rounding agreement between emitted PTX and GPU-IR; uses identical deterministic block/lane order for `atomic-add` parity).
  2. **Single-op numerical accuracy**: Well-conditioned committed golden fixtures generated from `f64` single-threaded deterministic PyTorch (`torch.set_num_threads(1)`, `torch.use_deterministic_algorithms(True)`) plus `decimal`/`mpmath` fixtures for M0 libm. Tolerances: exact elementwise `rtol=1e-6, atol=1e-7`; approx elementwise `rtol=1e-5, atol=1e-6`; reductions/GEMM of length `K` on well-conditioned inputs (bounded condition number, separate from catastrophic-cancellation tests) `rtol=1e-5 * sqrt(K), atol=1e-5`; atomic kernels compared under tolerance.
  3. **Multi-step training trajectory parity (M4/M5)**: Compared against **single-threaded deterministic PyTorch `f32`** (not `f64`, preventing chaotic divergence on near-zero `m/sqrt(v)` AdamW updates!) with per-step loss/logit tolerance `rtol=1e-4, atol=1e-4` and weight-delta tolerance relative to `lr`.
  4. **Physical hardware conformance**: Explicitly tracked as a separate real-GPU (`sm_80+`) certification gate, never conflated with `ptx_interp` or `mock_libcuda`.

---

## 4. Tier 0: Alien-S-GPU Dialect, Verifier & Three Backends

### 4.1 Closed, Memory-Safe Verified Kernel DSL (Parsed as Alien Data)

Alien-S-GPU kernels are plain S-expressions parsed by Alien's reader (not macros, respecting Alien's 10,000-node macro sandbox cap). **No `ptx-raw` inline assembly is permitted in the verified portable profile** (deferred to post-M5 opt-in `:unsafe-ptx`).

#### Types, Address Spaces & Aliasing Annotations
- Scalars: `f32`, `i32`, `u32`, `i64`, `u64`, `bool` (M2 adds `f64`; M4 adds storage-only `f16`/`bf16`).
- Global views: `(slice T global)` (read-only) and `(slice T global mut)` (read-write). Expand at launch ABI to `(ptr u64, len i64)` element count.
- **Explicit Aliasing Contract**:
  - By default, **all mutable slices are strictly non-overlapping** with every other slice (RO or mut) passed to the same launch, enforced at `KERNEL_LAUNCH` by comparing backing `(storage_slot, byte_start, byte_end)` intervals!
  - Kernels intending in-place updates (e.g. fused AdamW) MUST declare `:alias ((ro-param mut-param) ...)` in kernel metadata.
  - Declared-aliased RO slices are **NOT uniform sources** in `gpu_verify` and are statically restricted to same-index read-modify-write access: every load from `ro-param` and store to `mut-param` within the kernel must use the identical SSA index value (no barrier-less cross-lane indexing into an aliased mutable slice).
- Block shared memory: `:smem ((name T N) ...)` in `.shared` space (32-bit byte offsets, natural alignment).

#### Portable Arithmetic, Fault & Control-Flow Semantics
- **Structured control flow**: `let`, `let*`, `set!` (converted to SSA block parameters by `gpu_fe.aln`), `if` (statement or value expression), `while`, `progn`, `return` (permitted only at uniform top-level exit; early divergent `return`/`break`/`continue` before any barrier or warp op is statically rejected).
- **Short-circuit booleans & non-speculative `if`**: `and`/`or`/`not` strictly short-circuit. A value-`if` containing loads, stores, divisions, or traps **always lowers to branches or predicated `@p ld`, never eager `selp`**.
- **Complete Portable Integer & Float Semantics (Identical Across PTX, SIMT, and C11)**:
  - `+`, `-`, `*`, `neg`, `abs`: two's-complement wrapping for `i32`/`u32`/`i64`/`u64` (including `abs(INT_MIN) == INT_MIN`, lowered via `uint32_t`/`uint64_t` in C11 so zero signed-overflow UB!).
  - `/`, `%`: signed truncating toward zero; in checked mode, `d == 0` OR `(INT_MIN / -1)` / `(INT_MIN % -1)` **sets `_err_flag` atomically and returns `0`** (NEVER emits PTX `trap;`, which permanently poisons the CUDA primary context!).
  - `div-ceil(k, d)`: overflow-safe `(if (<= d 0) (fault 0) (if (< k 0) (fault 0) (if (= k 0) 0 (+ (/ (- k 1) d) 1))))`.
  - `shl`, `shr` (logical for unsigned, arithmetic for signed via explicit portable C11 sign-extension helper): shift count masked modulo bit-width (`& 31` or `& 63`).
  - `cast` float-to-int: IEEE `NaN` -> `0`; values outside target int range saturate to `[INT_MIN, INT_MAX]` / `[0, UINT_MAX]` and set `_err_flag` in checked mode (explicit range checks emitted in C11 to avoid C float-to-int UB!).
  - Literals: `0.0` (Alien `f64`) explicitly narrows in typed `f32` contexts; non-finite or overflowing literals are compile errors.
- **Checked Memory & Fault Model**:
  - Global index `idx` in `(at slice idx)`, `(put! mut-slice idx val)`, and `(atomic-add mut-slice idx val)` **must have type `i64`** (preventing 32-bit overflow on large matrices/embeddings).
  - In checked mode (default):
    - OOB `at` sets `_err_flag = 1` (atomic OR) and returns `0` / `0.0`.
    - OOB `put!` and OOB `atomic-add` set `_err_flag = 1`, suppress the write/atomic completely, and return `0`.
    - All lanes **continue executing to subsequent `sync-threads` and warp ops** without skipping barriers (preventing GPU deadlock on lane fault!).
    - `simt_sim.aln` enforces a hard per-block step budget (`default 10^6` steps) so a faulted `0` driving a loop terminates cleanly with `ERR_SIM_STEP_LIMIT` (on GPU, documented as subject to kernel watchdog / `_err_flag` check after sync).
  - Shared memory: `(shared-at arr idx)` and `(shared-put! arr idx val)` check `0 <= idx < N` identically.
- **SIMT & Warp Intrinsics**:
  - `(tid-x/y/z)`, `(bid-x/y/z)`, `(bdim-x/y/z)`, `(gdim-x/y/z)`, `(lane-id)`, `(warp-id)` (all `i32`).
  - `(sync-threads)` (`bar.sync 0`).
  - `(warp-shfl-down val delta)` and `(warp-shfl-xor val lane-mask)`: full warp active mask `0xffffffff`, PTX clamp `0x1f` (meaning out-of-range `lane + delta >= 32` returns the calling lane's own `val`, matched identically across `ptx_emit`, `ptx_interp`, `simt_sim`, and `cpu_emit`; `f32` transferred via `mov.b32`), statically requiring `block_size % 32 == 0` and uniform control region!

### 4.2 Structured GPU-IR (`gpu_ir.aln`) & Verification Boundary (`gpu_verify.aln`)

GPU-IR preserves structured uniform/divergent regions (`seq`, `if-uniform`, `if-divergent`, `while-uniform`, `while-divergent`) alongside typed SSA values and explicit parallel-copy block parameters (irreducible CFGs with barriers are rejected by construction).

- **Control-Dependence Uniformity Analysis (`gpu_verify.aln`)**:
  - **Uniform sources**: scalar/slice params, `bid-*`, `bdim-*`, `gdim-*`, constants, ops on uniform operands inside uniform control regions, loads from uniform addresses of **non-aliased** read-only `(slice T global)` params, and `shared-at` at a uniform index *after* a `sync-threads` when no lane writes that index before the next barrier (supporting block-wide broadcast of reduced scalars).
  - **Divergent sources**: `tid-*`, `lane-id`, `warp-id`, `atomic-add` return values, loads from any mutable or `:alias`-declared slice, values merged across branches of a divergent `if`/`while` (including uniform constants merged on divergent edges!), or loops with lane-dependent exit/continue.
  - **Hard Static Rejections**: `sync-threads` or `warp-shfl-*` inside any divergent control region or after any divergent early exit; `warp-shfl-*` with `bx*by*bz % 32 != 0`; static `.shared > 49152 B`; `bx*by*bz > 1024` or `bz > 64` or `<= 0`; RO writes; addr-space mismatch; non-`i64` global index; SSA dominance/type errors.
- **Explicit Verification Responsibility Matrix**:
  - **Statically verified (`gpu_verify`)**: types, address spaces, `i64` global index, RO immutability, control-dependence barrier/warp uniformity, static SMEM & block-dim limits, SSA dominance.
  - **Launch-checked (`alien_ml_rt`)**: `(session, slot, gen)` validity, slice `len` vs true allocation byte range, dtype & alignment, strict non-overlap of RO/mut slices unless `:alias` declared, exact `:block` dim match, launch ABI arity (the argument count must match the C11 kernel's exported `alien_kernel_nparams`, or the PTX `.entry` parameter list counting two `.param`s per slice plus `p__err_flag` in checked mode), `_err_flag` inspection on completion.
  - **Simulator-checked (`simt_sim`)**: intra-block RAW/WAR/WAW shared-memory races across barrier epochs, uninitialized SMEM reads, intra-block & cross-block global RAW/WAR/WAW and mixed atomic/non-atomic races on backing byte ranges, dynamic barrier divergence, step budget.
  - **PTX-checked (`ptxas` + `ptx_interp`)**: PTX ISA syntax, 0-spill check (`ptxas --verbose`), SASS inspection (`nvdisasm`), and `ptx_interp == simt_sim` emitter faithfulness.
  - **Hardware-conformance (post-M5 physical GPU)**: real NVIDIA driver JIT & silicon execution.

### 4.3 Three Backends from One GPU-IR

1. **PTX Emitter (`ptx_emit.aln`) + PTX Subset Interpreter (`ptx_interp.aln`)**:
   - Emits target-minimum PTX ISA: `.version 7.0` for `sm_80` (Ampere), `.version 7.8` for `sm_90` (Hopper), tested against BOTH CUDA 12.0 and CUDA 13.3 `ptxas`.
   - Frozen launch ABI: `.param .u64 p_<name>_ptr`, `.param .u64 p_<name>_len` (`ld.param.u64` + `cvta.to.global.u64`), naturally aligned scalar `.param`s, trailing `.param .u64 p__err_flag` in checked mode. Explicit hex float literals (`0fXXXXXXXX`). Parallel-copy resolver breaks SSA block-parameter swap cycles via a scratch virtual register.
   - `ptx_interp.aln` parses and executes the exact emitted PTX text and gates **`ptx_interp(ptx_emit(ir)) == simt_sim(ir)`** on all kernels (using identical deterministic block/lane order for atomics; atomic kernels also checked under tolerance on multi-threaded `cpu_emit`).
2. **Deterministic Race-Detecting SIMT Simulator (`simt_sim.aln`)**:
   - Uses M0 `num`/`math_pure` (`f32-round`, Boldo-Melquiond `f32-fma`, exact `i32`/`u32`/`i64`/`u64`).
   - Tracks per-byte/element `(write_epoch, writer, read_epoch, readers, atomic_used)` across barrier epochs for **both** `.shared` and global backing buffers to detect RAW, WAR, WAW, and mixed atomic/non-atomic races!
3. **Compiled C11 CPU Backend (`cpu_emit.aln`): Structured Uniform-Region Work-Item Coalescing**:
   - Keeps uniform `if`/`while` outside work-item loops (condition evaluated once by lane 0; debug assertion verifies all lanes agree).
   - Splits at every `sync-threads` AND every `warp-shfl-*` into inner `for (uint32_t _tid = 0; _tid < BDIM; ++_tid)` loops.
   - Scalar-expands varying SSA values live across split points into per-block stack arrays `T _vK[BDIM]` (L1-resident for `BDIM <= 1024`).
   - Snapshots warp-collective inputs into `_shfl_tmp[BDIM]` before reading across lanes with exact `0x1f` clamp semantics.
   - Lowers `atomic-add` on `f32` via a C11 `_Atomic uint32_t` CAS loop (`memcpy` bit-transfer, zero strict-aliasing UB!).
   - Partitions grid blocks (`bid`) across a fixed pthread pool (zero oversubscription, zero pthread barriers inside kernels).
   - Compiled with hardcoded `-std=c11 -O3 -ffp-contract=off -fno-fast-math -Wall -Wextra -Werror` and tested under `-fsanitize=address,undefined`! Note: C11's serial lane order is **never** used to certify race freedom (`simt_sim` is the race oracle!).

---

## 5. Tier 1: Host-Device Runtime Bridge (`ext/ml/alien_ml_rt.c` + `runtime.aln`)

### 5.1 Honest Trust Model, Lifecycle & Security

- **Trust Model**: `alien-ml-rt` is a **user-owned, trusted-client local worker** communicating over a `0600` `AF_UNIX` socket inside a daemon-created `0700` directory. Alien's `--caps` does not sandbox C code or the GPU.
- **Process Supervision & Race-Free Cleanup**:
  - Alien spawns `alien-ml-rt` directly via `proc-spawn` (NEVER through an intermediate shell!) and keeps the control pipe/socket open.
  - `alien-ml-rt` records initial `orig_ppid = getppid()`, installs `prctl(PR_SET_PDEATHSIG, SIGTERM)`, and **immediately rechecks `getppid() != orig_ppid`** to close the startup race! Exits cleanly on `SIGTERM`/`SIGINT` or control-socket EOF.
  - Startup protocol for session directories: creates a temp dir `mkdtemp("/dev/shm/.alien-ml-init-<uid>-XXXXXX")` (`0700`), creates and acquires `flock(LOCK_EX | LOCK_NB)` on `.lock` **before** atomically renaming it to `/dev/shm/alien-ml-<uid>-<nonce>` (falling back to `$TMPDIR` if `/dev/shm` free space `< 64 MiB`). Startup sweep inspects only `alien-ml-<uid>-*` entries via `lstat` (`S_ISDIR && st_uid == getuid() && (st_mode & 077) == 0`) using `openat(..., O_NOFOLLOW)`, and unlinks only dirs whose `.lock` yields `LOCK_EX | LOCK_NB` (cannot race creation or suffer PID reuse!).
  - The daemon exclusively creates `BLOB_ALLOC`, single-download and bulk-download blobs as `0600` files and removes them on acknowledgement or session teardown. The legacy bulk upload is the exception: the trusted client publishes `bulk-in.bin` in the private directory, and the daemon opens it with `O_NOFOLLOW`, checks its type and size, and consumes it once. The reusable Linux bulk arenas use sealed memfds exposed under the same directory; neither peer can resize them.
- **Honest Compiled CPU Kernel Cache (`KERNEL_LOAD`)**:
  - `alien-ml-rt` accepts `cpu_emit.aln`-emitted C11 (and `ptx_emit.aln`-emitted PTX) from its same-UID trusted client over the `0600` socket (we do NOT claim a C schema parser in `alien_ml_rt.c`).
  - Hard security controls: `alien-ml-rt` **never** accepts compiler flags, compiler paths, or `.so` paths over RPC; hardcodes `cc` argv (`-std=c11 -O3 -ffp-contract=off -fno-fast-math -fPIC -shared`) via `fork`+`execvp` (never `system()`); rejects `#include` / `__asm__` / `asm(` lines outside its own fixed prologue as defense-in-depth; stores compiled `.so`s in a UID/mode-verified `0700` `$XDG_CACHE_HOME/alien-ml` directory; keys cache strictly by `sha256(compiler-version + flags + cpu-arch + exact-c11-bytes)` (binding cache entry directly to the exact compiled bytes!); publishes atomically via temp+`rename`; and verifies SHA-256 of the `.so` manifest before `dlopen`.
- **CUDA / cuBLAS / NCCL Loading**:
  - `dlopen("libcuda.so.1")` using **`cuDevicePrimaryCtxRetain` / `cuCtxSetCurrent` / `cuDevicePrimaryCtxRelease`**.
  - `dlopen("libcublas.so.13")` with fallback `libcublas.so.12` / `libcublas.so`, pinned to `CUBLAS_PEDANTIC_MATH`.
  - `dlopen("libnccl.so.2")` with fallback `libnccl.so`.
  - Test overrides `ALIEN_ML_CUDA_LIB` / `ALIEN_ML_NCCL_LIB` are honored **only** when `ALIEN_ML_ALLOW_MOCK=1` is set (logged loudly on stderr).

### 5.2 Complete Frozen V1 Wire Protocol (ASCII-Line Control + Private Blob Data Plane)

Every control frame is a single newline-terminated ASCII line (no `\r`/`\n`, bounded `<= 8 MiB` safely below Alien's 16 MiB `unix-read-line-bounded` cap):
- **Request**: `V1 <req-id> <verb> <args...>\n`
- **Response**: `OK <req-id> <payload...>\n` or `ERR <req-id> <op-idx> <code> <msg>\n`

**Complete Frozen V1 Verb Set (grouped by family)**:
1. **Session & Epoch**: `PING`, `EPOCH_PUSH`, `EPOCH_POP <keep-handle...>`, `FREE <handle...>`, `SYNC`
2. **Blob Data Plane & Checkpoints**:
   - `BLOB_ALLOC <nbytes>` -> `OK <req-id> <blob-id> <path>` (daemon creates `0600` file)
   - `UPLOAD <blob-id> <dtype> <numel>` -> `OK <req-id> <handle>` (daemon consumes the blob and creates a contiguous tensor). Large pinned CUDA uploads complete on the selected stream before replying, so they also wait for earlier work on that stream.
   - `DOWNLOAD <handle>` -> `OK <req-id> <blob-id> <path> <nbytes>` (daemon writes `0600` blob)
   - `BLOB_ACK <blob-id>` -> `OK <req-id>` (daemon unlinks blob after Alien `mmap-file` completes)
   - `CKPT_SAVE <dir-or-path> <manifest-blob-id>` / `CKPT_LOAD <path>` (daemon reads/writes `.safetensors` directly without GC heap copies)
3. **Batch Execution**:
   - The shipped wire call is `BATCH_RUN <blob-id>` -> `OK <req-id> <out-handle...>`. The client encodes the batch, donation list and output registers in that blob. Use `xrt/ml-run!` rather than assembling its wire payload by hand.
   - Strided descriptors inside `BATCH_RUN` explicitly carry `(handle dtype offset (shape...) (strides...))` so views never rely on `(ptr, len)` alone.
4. **Core Compute Ops (callable inside `BATCH_RUN` or standalone)**:
   - `COPY_STRIDED` (supports source AND destination offsets/strides for views, slices, concat, padding), `GEMM`, `BMM`, `EW_UNARY`, `EW_BINARY` (incl. comparisons), `EW_TERNARY` (`where`), `CAST`, `FILL`, `ARANGE`, `REDUCE_AXIS` (`sum`/`max`), `GATHER`, `SCATTER_ADD`
   - `BMM_EX <a> <b> <batch> <m> <n> <k> [<ta> <tb>] <dtype> [<alpha>]` returns a new `batch x m x n` tensor. Each input independently uses `bf16` or `f16`; `dtype` selects `f32`, `bf16`, or `f16` output. Transpose flags are `0` or `1` (both default to `0`), and `alpha` is a finite FP32 multiplier (default `1`). Batches are densely packed in row-major order. Their strides in elements are `m*k`, `k*n`, and `m*n`, respectively. Compiled plans use the same argument order with plan references in place of handles.
   - Call `ml.runtime_ffi/rtf-bmm-ex` with both transpose flags and `alpha` for in-process use. CUDA uses `cublasGemmStridedBatchedEx`; differing input formats widen to FP32, and an unsupported half-precision output combination casts once after FP32 computation. The CPU uses a reference FP32 accumulator. Run `make -C ext/ml test-bmm-ex` on Linux for CPU and mock CUDA numerical and plan replay tests.
   - Note on CUDA without `nvcc`: on CUDA, `GEMM`/`BMM` call `cuBLAS`, and all non-GEMM compute ops execute via pre-compiled `ptx_emit` Alien-S-GPU PTX kernels loaded through `KERNEL_LOAD`!
5. **Programmable Kernels**:
   - `KERNEL_LOAD <kind:ptx|c11> <name> <block-x> <block-y> <block-z> <smem-bytes> <alias-pairs> <code-blob-id>` -> `OK <req-id> <kernel-id>`
   - `KERNEL_LAUNCH <kernel-id> <gx> <gy> <gz> <bx> <by> <bz> <checked> <nargs> <args...> [smem=<bytes>]`: a launch whose arguments do not match the kernel's declared parameters (including a checked launch of an unchecked PTX build or vice versa) fails with `ERR_INVALID_ARG` before anything is submitted. The optional trailing `smem=<bytes>` token (default `0`, supported in eager RPC, `BATCH_RUN`, and compiled plans) passes dynamic shared memory to `cuLaunchKernel` up to the device's opt-in limit (for example 164 KiB on A100 via `cuFuncSetAttribute` configured before CUDA Graph capture). Requests exceeding `device_max_optin - static_smem` (or non-PTX launches with `smem > 0`) fail closed with `ERR_BAD_ARG` / `ERR_UNSUPPORTED` without poisoning the session.
   - **In-Process Pinned Sync I/O (`alien_ml_ffi_plan_sync_io`, `ext/ml/alien_ml_rt_lib.c`)**: executes single-pass pre-validation, async pinned H2D, zero-copy `CG_PATCH` CUDA Graph replay (including `TBE_FWD` and `TBE_QUANT_FWD`), async pinned D2H, and a single stream synchronization (`tests/ml/m13_cr14_smem_syncio_test.aln`).
   - **Native `i32` TBE CSR Indices & Offsets (`ext/ml/rt_cuda_plan_ops.h`, `ext/ml/rt_cuda_tbe_fast.h`, `ext/ml/rt_tbe_ops.h`, `lib/ml/runtime_bulk.aln`)**: `TBE_FWD`, `TBE_QUANT_FWD`, and `TBE_BWD_ADAGRAD` accept either `DT_I64` or `DT_I32` (and mixed widths across `table_row_offsets`, `indices`, `bag_offsets`) across CPU, CUDA eager, CUDA Graph `PLAN_RUN`, `CG_PATCH` (including `i64 <-> i32` switches), `alien_ml_ffi_plan_sync_io`, and daemon `UL_RUN_DL` / fused pipelines (`rt-ul-buf-stage-i32-vec!`), cutting CSR H2D payload bytes in half with bit-identical outputs (`tests/ml/m13_cr15_tbe_i32_lt_nostall_test.aln`). Unsupported index/offset dtypes and mis-sized `plan_sync_io` writes fail closed.
6. **Distributed Collectives (M5)**:
   - `DIST_INIT <pg-id> <rank> <world-size> <backend> <master-host> <master-port> <auth-token-hex> <timeout-ms>`
   - `DIST_ALLREDUCE`, `DIST_ALLGATHER`, `DIST_REDUCESCATTER`, `DIST_BROADCAST`, `DIST_BARRIER` (with explicit `<pg-id>` and `<seq-num>`).
   - **Dedicated NCCL Comm Stream & BF16 Wire Compression (`ext/ml/rt_nccl_p2p.h`, CUDA NCCL)**:
     - `DIST_COMM_STREAM_INIT <pg-id>`: initializes the per-PG high-priority non-blocking `nccl_comm_stream`, lightweight GPU handoff events (`0..7`), and BF16 cast PTX module.
     - `DIST_ALLTOALL_ASYNC <pg-id> <in-h> <out-h> [f32|native|bf16] [ev-slot]` and `DIST_ALLREDUCE_ASYNC <pg-id> <sum|mean|avg|max> <in-h> <out-h> [f32|native|bf16] [ev-slot]`: enqueue non-blocking collectives on `nccl_comm_stream` with zero host sync and optional FP32-to-BF16 wire compression, recording completion event `ev-slot` (`0..7`).
     - `DIST_COMM_WAIT <pg-id> [ev-slot]`: inserts a GPU-side `cuStreamWaitEvent` on the compute stream for `ev-slot` (zero host stall).
     - `DIST_COMM_SYNC <pg-id>`: bounded host drain of `nccl_comm_stream` honoring `pg->timeout_ms` (aborts the communicator on timeout with `ERR_DIST_TIMEOUT`).
7. **Bulk tensor transfers (CPU and CUDA daemon only)**:
   - `UPLOAD_MULTI <size>` / `UPLOAD_MULTI_INTO <size>` read `bulk-in.bin` and return handles in frame order. `INTO` validates every target before changing any tensor, rejects duplicate targets, and retires affected CPU weight packs.
   - `UPLOAD_MULTI_RING <size> <ticket>` and `UPLOAD_MULTI_INTO_RING <size> <ticket>` read the frame at the tail of the active SHM request buffer (at most 256 KiB). `UPLOAD_MULTI_RESERVE in|out|ulbuf [cap]` initializes a sealed 66 MiB (2 MiB-aligned) arena for that direction (or allocates an independent per-`UlBuf` sealed memfd returning `<ulbuf-id>`, cached up to 8 pinned registrations on CUDA). On CUDA daemons, arenas pre-allocate 2 MiB tmpfs THP hugepages via `fallocate` + `MADV_HUGEPAGE` using the optional `[cap]` byte hint (bounded by 64 MiB; set `ALIEN_ML_BULK_PREALLOC=0` to disable pre-allocation). `UPLOAD_MULTI_ARENA <size> <ticket> [@<ulbuf-id>]`, `UPLOAD_MULTI_INTO_ARENA <size> <ticket> [@<ulbuf-id>]`, and `UPLOAD_MULTI_INTO_ARENA_OVERLAP <size> <ticket> [@<ulbuf-id>]` read the legacy input arena or the named `UlBuf` arena. `OVERLAP` runs large pinned CUDA uploads on a dedicated `h2d_stream`, fencing against in-flight compute/D2H whenever a target slot is still active and overlapping freely on idle double-buffered slots. The frame is preceded by an eight-byte, monotonically increasing upload ticket in each shared lane. CUDA uses one packed DMA and a scatter kernel for small multi-tensor uploads.
   - `DOWNLOAD_MULTI <h...>` publishes `bulk-out.bin`; `DOWNLOAD_MULTI_ARENA <h...>` writes the output arena at offset eight and returns the byte length of the frame after the copies complete. `DOWNLOAD_MULTI_ARENA_ASYNC <h...>` enqueues the download on a dedicated `d2h_stream`, orders subsequent compute-stream work behind `d2h_done_ev` to prevent torn reads, and immediately replies `<size> <token>`; `DOWNLOAD_MULTI_ARENA_WAIT [token]` joins `d2h_done_ev` and validates the monotonic token. Duplicate download handles are allowed. CUDA registers arena pages on demand and DMAs directly between them and the device (`ALIEN_ML_BULK_PIN_ARENA=0` disables both upload and download registration and falls back to a 2x512 KiB staged pipeline).
   - `MLB1` is little-endian: `"MLB1"`, `u32 count` (1–256), then `count` descriptors of `(u32 dtype, u32 reserved=0, u64 numel, u32 offset, u32 length, u64 handle)`. Payloads follow in descriptor order on eight-byte boundaries, with no trailing bytes. New uploads use handle zero; updates and downloads carry the target/source handles. A frame is capped at 64 MiB. The daemon validates a private snapshot of the metadata before copying shared payloads.
   - SHM binary frame `0x03` (no V1 verb; `ext/ml/rt_shm.h`): `[0x03, flags, 0, 0 | u32 frame_len | u32 0]`, an in-place `MLB1` update of at most 256 KiB read straight from the request buffer (`frame_len` 0 means no update), then an optional V1 request line that runs only after the update succeeded. The reply is that line's reply (or the update's `OK <h...>` / `ERR 0 0 ...` line). With flag `1` a successful `OK <id> <h> ...` reply is followed by the raw bytes of tensor `h` (at most 32 KiB); a CUDA Graph `PLAN_RUN` replay queues that D2H before its own join. `ml.serve_gpu` serves resident engines with it: one ring round trip for updates up to 16 KiB (covering `c=64` dense batches; update, run and read in one shot), two for larger updates, and transparent `ERR_PARSE` fallback to the caller's writer on pre-`0x03` daemons.
   - `ml.serve_gpu` serving APIs (`lib/ml/serve_gpu.aln`, pure packing in `lib/ml/serve_gpu_pack.aln`): `serve-gpu-buckets` defaults to `(1 4 12 16 32 64 128 256)` for zero-pad `c=16`/`c=64` CUDA Graph replay; `sg-predict-batch-fast!` and `sg-predict-wave!` pre-validate requests before chunk 0, pack dense inputs straight into frame `0x03`, and slice checked outputs in-place into linear `(!vec any)` with zero leaked handles on partial failure; `sg-engine-loop` / `sg-engine-loop-us` run the serialized engine actor supporting single-request `sg-submit!` and single-message wave submission via `sg-submit-batch!`.
   - Serialize the full exchange, including writes before the RPC and reads after it. Stop the session if the transport times out. Bulk transfers and arena setup are refused during graph capture. `UPLOAD_MULTI_PROFILE [reset]` enables or reads optional benchmark timing counters.
   - **Non-blocking runs and fused single-roundtrip lanes (CR9, `ext/ml/rt_plan.h`, `ext/ml/rt_bulk_io.h`)**:
     - `PLAN_RUN <plan> <ni> <in...> <nd> <don...> ASYNC` (`PLAN_RUN_ASYNC`, `rt-plan-run-async!`): a CUDA Graph replay (`ALIEN_ML_PLAN_CGRAPH=1`) is queued on the session stream and replies with its output handles without joining, like a kernel launch. The run's inputs, plan references and outputs carry the open compute epoch, which the reply closes, so `UPLOAD_MULTI_INTO_ARENA_OVERLAP` fences on them, `DOWNLOAD_MULTI_ARENA_ASYNC`, downloads and `SYNC` order behind the run, and `FREE` recycles blocks stream-ordered. A plan that updates caller tensors in place fences every overlapped upload. Capture, eager and CPU runs still join; a device fault surfaces at the next join. The in-process library ignores the token, and so does a session with user streams or a non-default stream selected. The first `STREAM_CREATE`, or the first `STREAM_SET` to a non-default stream (including the comm stream, `STREAM_SET -1`), joins unjoined replays and turns the session into a user-stream session for good, a later run of the plan on another stream joins the stream its replay was queued on before staging, and `PLAN_FREE` (or a recapture) does the same before freeing the graph; if that join fails the plan's device memory is quarantined and `PLAN_FREE` replies `ERR_SESSION_POISONED`.
     - `CGRAPH_RUN <gid> 0 [repeat]` (`CGRAPH_RUN_ASYNC`, `cg-run-async!`): queues the replays without a join under the same fencing rules.
     - `UL_RUN_DL sync <size> <ticket> @<ulbuf> <plan> <ni> <in...>` (`BULK_RUN_UL_DL`, `rt-bulk-run-ul-dl!`): one request performs the in-place `UlBuf` update (descriptor handles are the targets), `PLAN_RUN ASYNC`, the pinned D2H of every plan output into the download arena and a single join, then releases the outputs. When the plan already has a matching live CUDA Graph (disable with `ALIEN_ML_BULK_DIRECT_CG=0`), `UL_RUN_DL sync` takes a zero-copy direct replay path that DMAs straight from the graph's output buffers into the pinned download arena without allocating or freeing output slots; in that direct path the reply carries positive, distinct synthetic output handles (slot 0) that are always stale (`ERR_STALE_HANDLE` if passed back). It replies `<size> <stamp> <n> <h...>`: the frame size, the arena stamp and the output handles named by the frame's descriptors.
     - `UL_RUN_DL pipe ...` (`rt-bulk-pipeline-step-async!`): one step of a three-stage pipeline. It queues D2H of the previous step's outputs on `d2h_stream` behind that step's compute event, uploads this step (large frames on `h2d_stream` with the `OVERLAP` fences and a deferred `h2d_ev` join that runs after the plan is launched on the compute stream, small frames in order on the session stream), launches this step's plan and joins the deferred upload event and the previous download. H2D(i), compute(i) and D2H(i - 1) therefore overlap, and the reply carries step i - 1 (`0 0 0` on the first step) while step i still runs. `UL_RUN_DL drain` (`rt-bulk-pipeline-drain!`) downloads the pending step. Pending outputs belong to the daemon: they survive `EPOCH_POP`, cannot be upload targets, and are released once their bytes are in the arena. A step rejected before it commits (malformed request, unreserved download arena, bad ticket, `UlBuf` or `MLB1` frame, or an upload target that is a pending output) changes nothing: the previous step stays pending and `UL_RUN_DL drain` still returns it. Once the step commits, any failure (the previous step's download, this step's upload, or its plan run, including plan input handle checks) releases the previous step's outputs and leaves nothing pending.
     - `tests/ml/m13_cr9_async_plan_tbeio_test.aln` covers bit-exactness and the WAR, WAW and C1 races. `bench/ml/bench_cr9_async_plan_tbeio.aln` measures TBE26 (B=256, 2048) and small-MLP (B=1, 32) single-request and pipelined end-to-end latency against the CR8 lanes.
8. **FlashAttention Training & Token-Major BSHD Layout (`ext/ml/rt_cuda_flash_attn.h`, `sm_80+` CUDA, graph-capturable)**:
   - `FLASH_ATTN_FWD <q> <k> <v> <o> <lse> <norm|0> <B> <Hq> <Hkv> <Sq> <Sk> <D> <scale> <causal> [bshd|layout=bshd]`: inference/forward FlashAttention-2 with optional trailing `bshd` (or `layout=bshd`) for token-major `[B, S, H, D]` tensors instead of `[B, H, S, D]`.
   - `FLASH_ATTN_IEEE_FWD` / `FLASH_ATTN_IEEE_BWD`: strict IEEE FP32 training forward and backward (FFMA dot products, `D = 64`, BHSD only, `<norm>` required, `Sq == Sk` when `causal = 1`, at most `65535 * 64` rows).
   - `FLASH_ATTN_TRAIN_FWD <q> <k> <v> <o> <lse> <norm> <B> <Hq> <Hkv> <Sq> <Sk> <D> <scale> <causal> [bshd|layout=bshd]`: BF16 training FlashAttention-2 forward (`D in {64, 128}`, `<norm>` required, `Sq == Sk` when `causal = 1`, at most `65535 * 64` rows), accepting an optional trailing `bshd` (or `layout=bshd`) token for native `[B, S, H, D]` layout.
   - `FLASH_ATTN_TRAIN_BWD <q> <k> <v> <o> <do> <norm> <delta> <dq> <dk> <dv> <B> <Hq> <Hkv> <Sq> <Sk> <D> <scale> <causal> [bshd|layout=bshd]`: BF16 fused training backward with prologue (`D in {64, 128}`, `<norm>` required, `Sq == Sk` when `causal = 1`, at most `65535 * 64` rows), accepting the optional trailing `bshd` (or `layout=bshd`) layout token.
9. **Training-Step Span Optimizer & Row-Sparse Embedding Verbs (`ext/ml/rt_cuda_optim.h`, `sm_80+` physical CUDA)**:
   - `OPTIM_TRAIN_SPANS_NEW <n>` -> `OK <req-id> <id>`: mints an empty span list of `n` (`1..4096`) spans in a private registry (its device table is allocated outside slot accounting; outside capture).
   - `OPTIM_TRAIN_SPANS <id> <first> <k> {<p> <g> <m> <v> <shadow|0> <count> <gkind> <mask|0> <rowlen>}*k`: populates spans `[first, first + k)` (at most `27` spans per command; unpacks the list). Requires `count % 4 == 0` and 16-byte aligned `f32` `p`/`m`/`v`; `gkind` is `0` (`f32` grads), `1` (`bf16` grads), or `2` (row-sparse `f32` embedding grads read only when the row's bit is set in `i32` `mask`, with rows of `rowlen` elements); `shadow` is an optional `bf16` copy of the updated weights.
   - `OPTIM_TRAIN_SPANS_PACK <id>`: verifies every span is set and live and that no written range (`p`, `m`, `v`, `shadow`) overlaps any other operand of the list, synchronizes the stream, and uploads the device table (outside capture).
   - `OPTIM_TRAIN_SPANS_FREE <id>`: releases span list `<id>` outside capture (parking any table still referenced by a live CUDA Graph until graph teardown).
   - `OPTIM_TRAIN_SPAN_SUMSQ <id> <state>`: accumulates `sum(g^2)` over all `gkind` `0` and `1` spans into `state[1]` (the `f32[8]` state slot initialized by `XFORM_OPT_BEGIN`).
   - `OPTIM_TRAIN_SPAN_ADAMW <id> <state> <lr> <b1> <b2> <eps> <wd> <max_norm>`: executes `XFORM_ADAMW`-identical element arithmetic over every span using `clip_coef = min(1, max_norm / (sqrt(state[1]) + 1e-6))`, step size `state[2]`, and sqrt bias correction `state[3]`. Both `OPTIM_TRAIN_SPAN_*` ops require a packed, live list disjoint from `state`; under CUDA Graph capture they register every operand for replay validation and park the device table while the graph lives.
   - `OPTIM_TRAIN_EMBED_BWD <dout> <ids> <prev> <grad> <mask> <m> <d> <v>`: row-sparse embedding backward without a full zero-fill. Zeroes the `grad` rows and `mask` bits from the previous step's `prev` (`i64[m]`), accumulates `dout[m, d]` into `grad[v, d]` with FP32 atomics (skipping ids outside `[0, v)`), sets touched bits in `i32`/`u32` `mask[ceil(v / 32)]`, and copies `ids` into `prev` (`d >= 4`, `d % 4 == 0`, 16-byte aligned `grad`, distinct written slots).
   - `OPTIM_TRAIN_EMBED_SUMSQ <grad> <ids> <m> <d> <v> <state>`: adds `sum(grad[r]^2)` over distinct touched rows `r` in `ids` into `state[1]`.
   - `OPTIM_TRAIN_SPLITK_REDUCE <parts> <nsplit> <n> <out>`: reduces `nsplit` (`1..64`) FP32 split-K partials (`n % 4 == 0`, 16-byte aligned) into a distinct aligned `f32` or `bf16` output slot.
10. **Vision Transformer (`ViT-B/16`) Fused Kernel Pack (`ext/ml/rt_cuda_vit_fused.h`, `sm_80+` CUDA, graph-capturable)**:
    - Fixed `ViT-B/16` geometry (`197` tokens = `196` patches + CLS, `12` heads of `64`, hidden `768`, `16x16x3` patches of `224x224` images). Tensor operands accept a slot handle, `<handle>+<element-offset>`, or `0` when optional/absent:
    - `VIT_PREPARE`: loads the `RT_CUDA_VIT_PTX` module (must run outside CUDA Graph capture).
    - `VIT_PATCHIFY <img> <out> <B>`: extracts `[B, 3, 224, 224]` into `[B*196, 768]` patch rows (both `f32` or both `bf16`).
    - `VIT_LN <a> <res> <rbias> <cls> <pos> <w> <beta> <xout> <y> <stats> <M> <eps> <embed>`: fused residual (`embed=0`: `xs = a + res + rbias`) or CLS/position embedding (`embed=1`: `xs = (token 0 ? cls : a[patch]) + pos[token]`) plus LayerNorm (`xout = xs`, `y = LN(xs) * w + beta`, `stats = (mean, rstd)` per row).
    - `VIT_ATTN_FWD <qkv> <out> <lse> <B> [work]`: bidirectional `softmax(q k^T / 8) v` per image and head over packed `[B*197, 2304]` rows (BF16 tensor cores or strict FP32 FFMA; optional `lse` `f32[B*12*197]`; optional `work` splits keys 3-way for FP32 `B <= 2`).
    - `VIT_ATTN_BWD <qkv> <o> <do> <lse> <dqkv> <work> <B>`: FlashAttention-2 style backward into packed `dqkv[B*197, 2304]` using caller-owned `f32` scratch `work`.
    - `VIT_LN_BWD <dy> <x> <stats> <w> <dres> <dx> <dx2> <dw> <db> <dbias> <work> <M>`: LayerNorm backward plus residual gradient (`dx`), optional `dy`-dtype copy (`dx2`), and optional `f32[768]` weight/bias gradients (`dw`, `db`, `dbias`) with `f32` scratch `work` (`ceil(M/64) * 3 * 768`).
    - `VIT_COLSUM <x> <out> <M> <N> <ld> <work>`: deterministic column sums `out[c] = sum_r x[r * ld + c]` (`f32`/`bf16` input, even `N`, `f32[N]` output, `ceil(M/64) * N` `f32` scratch).
    - `VIT_EMBED_BWD <dx0> <dpos> <dcls> <dpe> <B>`: computes `dpos[197*768]`, `dcls[768]`, and patch-row gradients `dpe[B*196, 768]`.
    - `VIT_TRANSPOSE <src> <dst> <rows> <cols>`: 2-D matrix transpose (`f32` or `bf16`, `rows <= 65535 * 32`).
    - `VIT_ADAMW <state> <lr> <b1> <b2> <eps> <wd> <K> (<p> <g> <m> <v> <shadow|0> <n>) x K`: single-launch multi-tensor AdamW (PyTorch op order) over `K <= 32` 16-byte aligned `f32` tensors (`n % 4 == 0`, optional `bf16` shadow copy, `XFORM_OPT_BEGIN` `state`).
    - `VIT_GEMM <a> <b> <d> <bias> <aux> <ws> <M> <N> <K> <ta> <tb> <epilogue>`: shape-tuned cuBLASLt GEMM (`D[M,N] = op(A) op(B)`) with epilogues `none`, `bias`, `gelu_bias`, `gelu_aux_bias`, or `dgelu_bgrad` (256-byte aligned `f32` or `bf16` tensors; caller-owned workspace `ws`).
11. **Static-Weight Inference Tuning (`ALIEN_ML_STATIC_WEIGHTS=1`, `ext/ml/rt_cuda_skinny_gemm.h`)**:
    - Setting `ALIEN_ML_STATIC_WEIGHTS=1` opts in to declaring that every FP32 `[N, K]` `B` weight operand of a packed `XFORM_GEMM` (`M > 8`) is immutable after its first use. The prefill tuner may then cache a transposed K-major copy `wt[K, N]` (`N * K * 4` bytes of device memory outside slot accounting, keyed by `(slot, gen, dev_ptr)`) and benchmark/dispatch an NN cuBLASLt GEMM alongside TN and NT candidates. Freed or reallocated slots never reuse a stale copy, and retired copies are freed on the next eager call once no CUDA Graph is live.
12. **Fused BF16/FP16 GEMM + Bias + SiLU (`ALIEN_ML_FUSED_SILU_GEMM`, `ext/ml/rt_cublaslt.h`)**:
    - Controls dispatch of the 12 single-pass `sm_80` `mma.sync.m16n8k16` kernels (`32x64`, `64x64`, and `128x128` tiles across `bf16`/`f16` and `NN`/`NT`) for `LT_GEMM silu_bias` (`ta=0`, `K % 16 == 0`, `N % 8 == 0`, `grid_x <= 2^31-1`, `grid_y <= 65535`):
      - `ALIEN_ML_FUSED_SILU_GEMM=0`: disables the fused kernel and always uses cuBLASLt + in-place SiLU.
      - `ALIEN_ML_FUSED_SILU_GEMM=1` (or unset): default heuristic; uses the fused kernel for small launch-bound MLPs (`M <= 512 && K <= 512 && M * N <= 524,288`) and large shallow-K outputs (`M * N > 8,388,608 && K <= 256`), falling back to cuBLASLt + SiLU for wide-N, medium L2-resident, or deep-K compute-bound shapes and any shape whose grid exceeds CUDA limits.
      - `ALIEN_ML_FUSED_SILU_GEMM=2`: forces the fused kernel for every eligible shape whose grid fits within CUDA limits (`grid_x <= 2^31-1`, `grid_y <= 65535`); shapes exceeding those limits or ineligible (`ta=1`, `K % 16 != 0`, `N % 8 != 0`, `f32`) fall back to cuBLASLt + SiLU.
    - `LT_GEMM` also accepts the bias-free epilogues `relu`, `gelu` (cuBLASLt RELU / GELU) and `silu` (cuBLASLt + in-place SiLU) with a `0` bias handle.
13. **Compiled-Plan `LT_GEMM` & `LT_GEMM_ACC` Ops (`POP_LT_GEMM`, `ext/ml/rt_plan.h`, `ext/ml/rt_cuda_plan_ops.h`, `ext/ml/rt_cublaslt.h`)**:
    - Plan lines inside `PLAN_CREATE`:
      - `LT_GEMM <ep> <A> <B> <bias|none> <M> <N> <K> <ta> <tb> [<odt>]`: `D = cast_odt(act(op(A) @ op(B) (+ bias[col])))` with `ep` one of `none`, `bias`, `relu`, `relu_bias`, `gelu`, `gelu_bias`, `silu`, `silu_bias` (optionally `_tf32` for `f32`), matching `f32` / `bf16` / `f16` `A` and `B`, an `f32` / `bf16` / `f16` bias of any of those dtypes, and an optional `f32` / `bf16` / `f16` result dtype (default `A`'s). `GELU` is the tanh form on every backend, like cuBLASLt.
      - `LT_GEMM_ACC <ep> <A> <B> <bias|none> <C_in> <M> <N> <K> <ta> <tb> [<odt>]`: same forward epilogues with `beta = 1.0`, adding residual `C_in` (`f32` / `bf16` / `f16`) in `f32` before the activation. On CUDA, any mixed-dtype `C_in` (`c_in->dtype != a->dtype`) routes to the classic `f32` epilogue so `C_in` widens to `f32` without intermediate narrowing, matching CPU parity.
      - `LT_GEMM bgradb <A> <B> <dbias> <M> <N> <K> <ta> <tb> [<odt>]` and `LT_GEMM drelu_bgrad <A> <B> <dbias> <aux> <M> <N> <K> <ta> <tb> [<odt>]`: fused backward GEMM plus in-place bias gradient (`dbias` must be a resident handle `h:` or register `r:`, never a plan input `p:`; `drelu_bgrad` also takes the `u8` ReLU bitmask `aux`). The remaining aux and gradient epilogues (`relu_aux`, `relu_aux_bias`, `gelu_aux`, `gelu_aux_bias`, `dgelu_bgrad`) stay top-level `LT_GEMM` verbs.
    - **cuBLASLt Autotune Budget, Hot-Hit Threshold & Telemetry**: `ALIEN_ML_LT_TUNE_BUDGET_MS` (default `200` ms, valid range `1..5000`) caps the per-shape empirical algorithm search wall-clock budget in `rt_lt_select_algo`. `ALIEN_ML_LT_TUNE_MIN_HITS` (default `2`, valid range `1..1000000`, strict ASCII digits `'1'..'9'` followed by `'0'..'9'`, rejecting whitespace or signs and falling back to `2`; cached per `RtState` alongside `ALIEN_ML_LT_NO_STALL_CACHE`) controls how many nearby calls within the 32-call recency window (`RT_LT_HOT_WINDOW`) an unseen epilogue shape takes before empirical autotuning runs: cold shapes use heuristic #0 immediately with zero tuning stalls, recurring dynamic-M sweeps wider than 32 distinct shapes stay stall-free across all sweeps, and genuinely hot shapes promote once `hits >= ALIEN_ML_LT_TUNE_MIN_HITS` within the window (or immediately on `LT_GEMM_PREPARE`, `PLAN_RUN` CUDA Graph warmup, `CGRAPH_BEGIN` pre-capture promotion for recently-hit untuned forward shapes using bounded `<= 128 MiB` zeroed scratch, or `ALIEN_ML_LT_TUNE_MIN_HITS=1`). When a tuned shape's output exceeds the cuBLASLt workspace tail or `CGRAPH_BEGIN` allocates temporary input/bias tuning scratch (each capped at `128 MiB`), the runtime increments the `INFO` counter `lt_tune_scratch_allocs`.
    - **CUDA**: the cuBLASLt epilogue route (and the fused `sm_80` SiLU `mma.sync` kernels above for `silu_bias`), or the cuBLAS + `f32` epilogue-kernel route on mock CUDA, without cuBLASLt, for shapes or alignments cuBLASLt refuses, or with `ALIEN_ML_PLAN_LT_GEMM_NO_LT` set to any non-empty value other than `0`. Bias / result dtype conversions use the CR9 `CAST` kernels, or the legacy half-module kernels under `ALIEN_ML_CUDA_CAST=0`. An eager run chooses the route and seeds the algorithm cache with heuristic #0 on the first call (empirical autotuning runs on hot promotion within the 32-call recency window, on `PLAN_RUN` pre-capture warmup, on `CGRAPH_BEGIN` pre-capture promotion for recently-hit untuned forward shapes, or on explicit `LT_GEMM_PREPARE`), while warming the graph workspace, kernel modules and plan-owned scratch (bias / result dtype conversions), so `ALIEN_ML_PLAN_CGRAPH=1` captures the tuned plan on its first run and a capture never loads a module, tunes or allocates; the scratch is released by `PLAN_FREE`.
    - **CPU**: an exact reference, the `GEMM` verb's product followed by one `f32` bias add, the eager lane-wise activation and one rounding to the result dtype, so it equals `GEMM -> [CAST f32] -> ADD bias -> act -> [CAST]` bit for bit.
    - **Plan epilogue fusion (`lib/ml/plan_lt_fuse.aln`, pure, `--caps none`)**: on `--backend cuda`, `ml-plan-compile!` lowers each `matmul -> [cast f32] -> [add broadcast bias] -> [relu | silu] -> [cast]` chain whose intermediates have one consumer and are not outputs as one `LT_GEMM` (including the `autocast-linear` mixed-precision form; `f32` GEMMs only below `2^27` multiply-adds, where they are launch-bound: larger strict-`f32` cuBLASLt epilogue GEMMs are slower than the `GEMM` verb plus a fused kernel on A100), then `fuse-plan-lines` rewrites explicit `GEMM -> [CAST f32] -> [COPY_STRIDED bias broadcast + EW_BINARY add] -> [EW_UNARY relu | silu] -> [CAST]` lines. `ALIEN_ML_PLAN_LT_FUSE=0` (or `ml-plan-compile-opts!` with `lt` = `nil`) turns it off. `fuse-plan-lines` also folds `GEMM -> FILL -> KERNEL_LAUNCH` when the caller declares that kernel's epilogue (`(kernel-id . "silu_bias")` hints, `f32` / `bf16` / `f16` `FILL` only). A line fusion is refused when any line between the first and last line it touches may update memory in place (a `KERNEL_LAUNCH` `w:` arg or any verb outside the pure allowlist, such as `TBE_BWD_ADAGRAD`, `ROWWISE_ADAGRAD_*`, `PAGED_ATTN_APPEND` or `TOPK_F32`). Erf `gelu` never fuses (the cuBLASLt epilogue is the tanh form).
    - On an A100 (`bench/ml/bench_cr10_plan_lt_gemm.aln`, one CUDA Graph per plan) the Flagship-shaped BF16 infer stack drops from 10 ops (about 880 us per `PLAN_RUN`) to 8 (about 620 us), and a 4-layer BF16 autocast MLP (`M 8192`, width 1024) from 16 ops to 4 (ReLU about 800 us to 440 us, SiLU about 935 us to 590 us). Through `bench/ml/bench_cr9_bf16_fullmodel.aln` the BF16 DLRM infer step goes from about 945 us to 700 us and the BF16 MTML infer step from about 2.1 ms to 1.9 ms.
    - **DCN-V2 cross, `LT_GEMM_ACC` and bgradb plan fusion (`lib/ml/plan_dcn_fuse.aln`, pure, `--caps none`)**: on `--backend cuda`, with `ALIEN_ML_FUSE` and `ALIEN_ML_PLAN_LT_FUSE` on, `ml-plan-compile!` applies three independent default-on passes, each disabled by `0` / `off` / `false` / `no`:
      - `ALIEN_ML_PLAN_DCN_FUSE`: each DCN-V2 cross layer `x' = x0 * (x W^T + b) + x` (strict `f32`, or the 16-bit form computed in `f32`) becomes `LT_GEMM none` in the operand dtype plus one fused cross kernel.
      - `ALIEN_ML_PLAN_ACC_FUSE`: `matmul + residual` becomes one `LT_GEMM_ACC` (`beta = 1`); a 16-bit residual sum, which then rounds once instead of twice, fuses only with `ALIEN_ML_PLAN_ACC_FUSE=all`.
      - `ALIEN_ML_PLAN_BGRAD_FUSE`: `matmul(A, B)` paired with `sum(B, 0)` becomes `ALLOC` plus one `LT_GEMM bgradb`. bgradb has no classic route, so `ALIEN_ML_PLAN_LT_GEMM_NO_LT` (non-empty, not `0`) also disables this pass.
      - `dcn-fused-plan-compile!` (`lib/ml/exec_rt.aln`) builds a whole DCN-V2 stack from a `DcnCfg` as one CUDA plan: inference logits, or the loss and every gradient for training. `dcn-prepack-weights!` makes contiguous `[k, n]` copies of `f32` `[n, k]` weights once for `DcnCfg` `w-kn` inference (the caller frees them and recompiles after a weight update). Both require `--backend cuda`; `tests/ml/m13_cr13_dcn_bgrad_wire_test.aln` covers them against a float64 reference.
      - **Dynamic-SMEM multi-stage `sm_80` TensorCore DCN-V2 Cross-GEMM (`lib/ml/cuda_dcn_tc_dyn.aln`, pure, `--caps none`)**: dynamic-SMEM multi-stage successor to the 48 KiB static-SMEM baseline `lib/ml/cuda_dcn_tc_gemm.aln`. `dcn-tc-dyn-plan-compile!` compiles L-layer `bf16`/`f16` DCN-V2 infer and train stacks into a CUDA-Graph-capturable `PLAN_CREATE` emitting `KERNEL_LAUNCH ... smem=65536` (4-stage 64 KiB `.align 128 extern .shared`, `128x128x32` CTA tile, 128 threads = 2x2 warps with `64x64` warp tile, `cp.async.wait_group 2`, `cp.async.cg.shared.global.L2::256B` prefetch across `L_kfast` + `L_ktail` with next-stage uninit-SMEM guards, serpentine `GROUP_M=16` swizzle, 2-pass SMEM epilogue using 3 `bar.sync` barriers and `.cs` stores for `yb`, 128-bit `vec8` / `vec2` / scalar backward prep, arbitrary-shape row-strided fallback for unaligned `D`, in-kernel scalar fallbacks for element-aligned DLPack slices or unaligned `N`/`K`, and fail-closed `trap` guards on `%ntid.x`, `%dynamic_smem_size`, grid dimensions, `[1, 2^30 - 1]` bounds, 64-bit `p_*_len` bounds, and sub-element alignment across all 60 kernels; backward `dw` uses `LT_GEMM`). Under `ptxas -v` (0 stack, 0 spills, 0 warnings): fast TC kernels use `223-224` regs on `sm_80` (2 CTAs/SM, 128 KiB <= 164 KiB SMEM), `222-223` regs on `sm_86` and `sm_89` (1 CTA/SM, 64 KiB <= 100 KiB SMEM), `224` regs on `sm_90` (2 CTAs/SM, 128 KiB <= 228 KiB SMEM), `228` regs on `sm_100` (2 CTAs/SM), and `212-214` regs on `sm_120`. Verified by `tests/ml/m13_cr15_dcn_tc_dyn_test.aln` (CPU semantic PTX guard/loop/SMEM-safety audit across all 60 kernels, 60-kernel x 6-arch `ptxas` matrix, actual `dcn-tc-dyn-plan-compile!` plans on live GPU, FP64 parity across odd/partial tiles and interior steady-state `L_kfast` + partial-tail tiles, odd/even `D`, 16-bit bias, and A/B/A replay re-zeroing, fail-closed trap tests, and `compute-sanitizer` memcheck + racecheck + initcheck 0 errors/hazards).
      - `dcn-fused-plan-compile!` (`lib/ml/exec_rt.aln`) builds a whole DCN-V2 stack from a `DcnCfg` as one CUDA plan: inference logits, or the loss and every gradient for training. `dcn-prepack-weights!` makes contiguous `[k, n]` copies of `f32` `[n, k]` weights once for `DcnCfg` `w-kn` inference (the caller frees them and recompiles after a weight update). Both require `--backend cuda`; `tests/ml/m13_cr13_dcn_bgrad_wire_test.aln` covers them against a float64 reference. For strict `f32` (`ALIEN_ML_TF32=0`), `dcn-f32-nn-p` restricts in-plan weight transposes to `cols < 1024` (on A100 16-layer `M=2048`, NN beats NT by ~23% at `cols=512`, while at `cols=1024` NN/NT are within 1% and at `cols=2048` direct NT beats NN and skips all transposes), forward and `dW` emit `GEMM` (routing through `rt_cublas_gemm`: skinny-M kernel for `M <= 64, ta=0` -> symbolic GEMM if enabled -> cuBLASLt -> classic cuBLAS fallback with graph-capture workspace), `dcn_cross_fwd_f32` dispatches a 1D flat 4-per-thread kernel for narrow `cols < 128` (`_flat`) and a 2D 8-warp bias-hoisted zero-modulo kernel with batched loads for `cols >= 128` (`_2d`), and `pdf_dcn_dy_f32` hoists bounds checks with 2x row unrolling and batched loads (`ptxas -v` 0 stack, 0 spills, 0 warnings, 0 `bra.uni` across `sm_80/86/90/100` with native `sm_80` and `sm_90` PTX; verified by `tests/ml/m13_cr16_dcn_f32_train_test.aln`).
      - **Dynamic-SMEM multi-stage `sm_80` TensorCore DCN-V2 Cross-GEMM (`lib/ml/cuda_dcn_tc_dyn.aln`, pure, `--caps none`)**: dynamic-SMEM multi-stage successor to the 48 KiB static-SMEM baseline `lib/ml/cuda_dcn_tc_gemm.aln`. `dcn-tc-dyn-plan-compile!` compiles L-layer `bf16`/`f16` DCN-V2 infer and train stacks into a CUDA-Graph-capturable `PLAN_CREATE` emitting `KERNEL_LAUNCH ... smem=65536` (4-stage 64 KiB `.align 128 extern .shared`, `128x128x32` CTA tile, 128 threads = 2x2 warps with `64x64` warp tile, `cp.async.wait_group 2`, `cp.async.cg.shared.global.L2::256B` prefetch across `L_kfast` + `L_ktail`, serpentine `GROUP_M=16` swizzle, 2-pass SMEM epilogue using 3 `bar.sync` barriers and `.cs` stores for `yb`, 128-bit `vec8` / `vec2` / scalar backward prep, arbitrary-shape fallback for unaligned `D`, and fail-closed `trap` guards on `%ntid.x`, `%dynamic_smem_size`, 64-bit `p_*_len` bounds, and alignment across all kernels; backward `dw` uses `LT_GEMM`). Under `ptxas -v` (0 stack, 0 spills, 0 warnings): fast TC kernels use `219-232` regs on `sm_80` (2 CTAs/SM, 128 KiB <= 164 KiB SMEM), `218-231` regs on `sm_86` (1 CTA/SM, 64 KiB <= 100 KiB SMEM), `222-236` regs on `sm_90` (2 CTAs/SM, 128 KiB <= 228 KiB SMEM), and `226-227` regs on `sm_100` (2 CTAs/SM). Verified by `tests/ml/m13_cr15_dcn_tc_dyn_test.aln` (actual `dcn-tc-dyn-plan-compile!` plans on live GPU, FP64 parity across odd/partial tiles and interior steady-state `L_kfast` + partial-tail tiles, odd/even `D`, 16-bit bias, and A/B/A replay re-zeroing, fail-closed trap tests, and `compute-sanitizer` memcheck + racecheck 0 errors/hazards).
14. **Zero-Stall Dynamic-Shape GEMM (`ALIEN_ML_SYM_GEMM`, `ALIEN_ML_LT_NO_STALL_CACHE`, `ext/ml/rt_cuda_gemm_sym.h`, `lib/ml/cuda_gemm_sym.aln`)**:
    - **Why**: under the legacy per-shape cold baseline (`ALIEN_ML_LT_COLD_BUCKETS=0`), a cold cuBLASLt shape runs a synchronous heuristic query (and lazy kernel load) on the dispatch path, so every never-seen `M` of a variable-batch or variable-sequence workload is a potential straggler step (on an A100 the slowest cold steps of the CR11 sweep take 3.4 to 23 ms, against 0.1 to 0.5 ms for the same GEMMs warm). By default (`ALIEN_ML_LT_COLD_BUCKETS=1`), cuBLASLt warms power-of-two `M` bucket representatives upfront per family so subsequent unseen `M` values stay stall-free.
    - **Symbolic kernels**: `lib/ml/cuda_gemm_sym.aln` (pure, `--caps none`) generates one PTX module with three fixed-configuration kernels whose `M`, `N`, `K`, operand strides (so `ta` / `tb`), output row stride and epilogue flags are launch arguments: `alien_sym_gemm_tc_bf16` / `alien_sym_gemm_tc_f16` (`mma.sync.m16n8k16` with FP32 accumulation, 64x64x32 CTA tile, double-buffered shared tiles read by `ldmatrix` / `ldmatrix.trans`, 16-byte loads when the contiguous extent and stride are multiples of 8) and `alien_sym_gemm_f32` (strict `fma.rn` FP32, every output accumulated in `k` order). Every global access is bounds-predicated, so any unaligned shape is safe; the epilogue adds `bias[col]` in FP32, applies ReLU (`max.NaN.f32`, so a NaN propagates exactly as in cuBLASLt, `POP_LT_GEMM` and `GEMM_EPI`) or SiLU (`none`, `bias`, `relu`, `silu`, `relu_bias`, `silu_bias`) and rounds once. `ext/ml/rt_cuda_gemm_sym.h` embeds the module between `BEGIN GENERATED` / `END GENERATED` markers (`sym-gemm-c-block`; the CR11 test checks the bytes) and loads it once at cuBLASLt initialization when a mode is set, so no dispatch ever loads a module, sets a kernel attribute, queries a heuristic or tunes, and a launch is legal inside CUDA Graph capture.
    - **`ALIEN_ML_SYM_GEMM`**: unset / `0` keeps cuBLASLt; `1` runs every eligible `LT_GEMM`, `POP_LT_GEMM`, `GEMM_EPI` (bias / relu+bias) and plain `GEMM` (`f32` / `bf16` / `f16`, no `_tf32`, no GELU or aux / bias-gradient epilogue, `ceil(M / 64) <= 65535`) on the symbolic kernels; `auto` keeps shapes cuBLASLt has already prepared (`LT_GEMM_PREPARE`, a plain-cache hit, the fused SiLU kernels once loaded, or a no-stall bucket sibling) on cuBLASLt and sends every cold shape to the symbolic kernels.
    - **`ALIEN_ML_LT_NO_STALL_CACHE=1`**: a cold forward-epilogue `LT_GEMM` reuses the algorithm of a prepared entry with the same `N`, `K`, transposes, dtype and epilogue in the nearest power-of-two `M` bucket, validated by `cublasLtMatmulAlgoCheck` (host-only descriptors, no heuristic, no tuning, no new kernel); without a sibling the cold preparation of an `LT_GEMM`, `POP_LT_GEMM` or `GEMM_EPI` is heuristic-only (no timed search). Prepare one representative per bucket at startup (`LT_GEMM_PREPARE` with `M = 128, 256, ...`) to serve every later `M` at cuBLASLt speed; combined with `ALIEN_ML_SYM_GEMM=auto`, shapes without a sibling take the symbolic kernels.
    - **Default-On Cold Dynamic-M Bucket Representatives (`ALIEN_ML_LT_COLD_BUCKETS`, `ext/ml/rt_cublaslt.h`)**: enabled by default (`unset` / `1`; set `0`, `false`, or `off`, case-insensitive, to restore the legacy per-shape synchronous heuristic baseline). On the first eager forward shape of a `(N, K, ta, tb, ldb, ldc, dtype, epilogue, tf32, acc)` family outside CUDA Graph capture, `RtLtFamily` queries heuristic #0 for `M = 2^b` (`b = 0..16`) with temporary host-only descriptors and first-launches distinct representatives (bounded by `RT_LT_FAM_WARM_MAX_FMA`; when the first call exceeds that FMA budget, temporary descriptors sized to `M_warm = min(M, max(1, MAX_FMA / (N * K)))` rows of the same buffers still warm every representative safely) so lazy cuBLASLt kernel loading completes once upfront. This incurs a one-time ~9-25 ms first-touch warm cost per family, after which every later unseen `M` in that family derives its cache entry host-only via `cublasLtMatmulAlgoCheck` (counted as a bucket hit, still eligible for `RT_LT_HOT_WINDOW` autotuning if it turns hot), eliminating residual first-touch spikes (`0/64` steps `> 1 ms` across `bf16_relu_bias_n2048_k1024`, `f16_silu_bias_n4096_k4096`, and `f32_bias_n1024_k1024`, verified in `tests/ml/m13_cr15_tbe_i32_lt_nostall_test.aln`).
    - **Telemetry**: `LT_SYM_STATS <h> [1]` writes 9 `i64` values into the existing `i64` tensor `h` (CPU or CUDA, outside capture; `1` zeroes the counters afterwards): mode, module state (`1` loaded), `sym_gemm_hits`, plain-GEMM symbolic hits, `lt_cache_misses` (cold dispatches, resolved or not), `lt_first_use_stalls` (synchronous cold cuBLASLt preparations on a dispatch path), bucket hits, the slowest such preparation (us) and the module load time (us). `LT_SYM_PREPARE` loads the module now. Symbolic launches also count in `INFO` `cuda_launches`, cuBLASLt calls in `cublas_calls`.
    - **Verification** (`tests/ml/m13_cr11_sym_gemm_test.aln`): `ptxas -v` 0 stack / 0 spill / 0 warnings for all 3 entries on `sm_80`, `sm_86`, `sm_90`, `sm_100`; 26 odd / prime shapes over every dtype, `(ta, tb)` and epilogue against an f64 reference, the CPU daemon and cuBLASLt; a 64-step unseen-`M` sweep with zero first-use stalls; `compute-sanitizer --tool memcheck` 0 errors for `M` in `{1, 7, 17, ..., 2049}`; public `CGRAPH` capture of cold-`M` `LT_GEMM` / `GEMM_INTO` and an `ALIEN_ML_PLAN_CGRAPH=1` plan replaying bit-identically.
    - On an A100 (`bench/ml/bench_cr11_sym_gemm.aln`, 64 never-seen `M` per workload, `LT_GEMM` + `SYNC` per step) the slowest step drops from 3.4 ms to 0.33 ms (`auto`) or 0.14 ms (no-stall buckets) for BF16 `N 2048, K 1024` relu_bias, from 13.7 ms to 1.8 ms / 1.0 ms for FP16 `N 4096, K 4096` silu_bias and from 23.1 ms to 1.6 ms / 0.55 ms for FP32 bias, with zero first-use stalls. Steady state (one-GEMM CUDA Graph replays) the symbolic kernels reach 0.3x to 0.57x of warm cuBLASLt on the 16-bit workloads (up to 91 TFLOP/s FP16) and 0.26x to 0.75x on FP32, so `auto` plus bucket representatives is the recommended setting for variable-`M` serving and training.
15. **BF16 / FP16 Split-K Reductions (`ALIEN_ML_GEMM_FP32_REDUCTION`, `ext/ml/rt_cublaslt.h`, `ext/ml/rt_cublas.h`)**:
    - **Why**: huge-K weight-gradient GEMMs (`dW = X^T @ dY` with `K` in the hundreds of thousands to millions and small `M`, `N`) and unaligned (`align1` / `align2`, `N % 8 != 0`) shapes only reach Tensor Core speed through split-K. With cuBLASLt heuristics restricted to `COMPUTE_TYPE` split-K, an A100 picked 16x16-tile kernels: BF16 `96 x 6270 x 1966080` (`ta=1`) took 764 ms and `160 x 6400 x 1966080` 70 ms.
    - **Default (PyTorch-equivalent)**: `bf16` / `f16` cuBLASLt heuristics allow every reduction scheme (`NONE`, `INPLACE`, `COMPUTE_TYPE`, `OUTPUT_TYPE`, all deterministic; `INPLACE` serializes its partial sums with workspace counters), followed by the distinct `COMPUTE_TYPE`-only candidates so empirical tuning compares both; epilogue prepares time 16 candidates. Classic `cublasGemmEx` / `cublasGemmStridedBatchedEx` 16-bit calls run under `CUBLAS_DEFAULT_MATH`, and the handle returns to `CUBLAS_PEDANTIC_MATH` afterwards. `f32` keeps `COMPUTE_TYPE`-only split-K and pedantic math: strict IEEE FP32, no TF32.
    - **`ALIEN_ML_GEMM_FP32_REDUCTION=1`**: keeps every 16-bit split-K partial sum in FP32. cuBLASLt `INPLACE` / `OUTPUT_TYPE` candidates are rewritten to `COMPUTE_TYPE` (split count lowered until the FP32 partials fit the 32 MiB workspace, validated by `cublasLtMatmulAlgoCheck`) or dropped, and classic cuBLAS adds `CUBLAS_MATH_DISALLOW_REDUCED_PRECISION_REDUCTION`. Accuracy then matches a single rounding of the FP32 result (normalized error about `0.35%` instead of about `1.1%` on `K = 131072`), at up to about 35% more time on `align1` shapes.
    - On an A100 (same session, constant-filled operands) BF16 `96 x 6270 x 1966080` takes 23.3 ms (PyTorch `torch.mm` 23.6 ms), `160 x 6400 x 1966080` 22.7 ms (22.7 ms) and FP16 `96 x 6270 x 1966080` 22.6 ms (22.6 ms). With random operands BF16 `96 x 6270 x 131072` drops from 19.3 ms to 1.6 ms (PyTorch 1.8 ms), `align1` `95 x 6271 x 131072` from 11.3 ms to 2.7 ms (3.1 ms) and `160 x 6400 x 262144` from 7.0 ms to 3.9 ms (3.5 ms); standard and `f32` shapes are unchanged.
    - **Verification** (`tests/ml/m13_cr10_plan_lt_gemm_test.aln`, live CUDA gate): huge-K `align2` / `align1` `bf16` / `f16` `GEMM` and `LT_GEMM` against the strict `f32` GEMM of the same rounded operands, bit-identical repeats, BF16 at least 2x faster than `f32` on `96 x 6270 x 131072`, the `ALIEN_ML_GEMM_FP32_REDUCTION=1` daemon within `6e-3`, and strict `f32` against `f64` on both daemons.

### 5.3 Storage Ownership, Epochs, Donation Liveness & Failure Semantics

- **Opaque Generation-Tagged Handles**: `(session-id, slot-id, gen)`. Every RPC validates all three plus dtype, bounds, alignment, and write permissions.
- **Explicit Session & Epoch Lifetimes (`with-ml-session`, `with-ml-epoch`)**:
  - Per-connection session & epoch stack (safe under concurrent `!actors`).
  - `with-ml-epoch` wraps body in `xa-try` (documenting Alien's `catch-return` barrier) and requires the export function to return **realized handles** (any lazy exported tensor must be realized via `ml-run!` before epoch exit, or its transitive realized-handle inputs must be explicitly listed!). All non-exported handles in the epoch are logically retired (bumping `gen` -> deterministic `ERR_STALE_HANDLE` on any escaped/closure-captured reference). Physical CUDA block reuse waits on the block's last stream event.
- **Transactional Batch Writes & Whole-Graph `:donate` Liveness**:
  - Inside `BATCH_RUN`, **every op writes exclusively to fresh provisional allocations OR explicitly `:donate`-d inputs** (no un-donated in-place writes to pre-existing handles inside a batch!).
  - Pre-dispatch validation computes exact **per-`(slot, gen)` last-use liveness** across all batch ops and strided views, rejects duplicate handles in `:donate`, validates all kernel slice non-overlap rules, recycles **provisional** allocations immediately after `op_idx > last_use(slot)` (critical for releasing FSDP layer-level `W_full` buffers mid-batch!), and permits physical storage reuse of a donated slot **only** at `op_idx > last_use(slot)` (or `op_idx == last_use(slot)` for layout-identical same-index elementwise ops).
  - External aliases: donation always bumps `gen` (`(slot, gen) -> (slot, gen+1)`), consuming all external references fail-closed with `ERR_STALE_HANDLE`.
  - Cross-epoch donation: donating a handle owned by parent epoch `E0` inside child epoch `E1` transfers ownership out of `E0` to `E1` (promoted back to `E0` only via `EPOCH_POP` export), preventing double-free or dangling `E0` references.
- **Exact Failure & Poisoning Contract**:
  - Pre-dispatch validation error: zero writes occurred; all state unchanged.
  - Runtime error before any donated buffer is overwritten: all provisional outputs freed cleanly; session stays healthy.
  - Runtime error *after* a donated buffer is overwritten, any asynchronous CUDA error (`cuStreamSynchronize` / `_err_flag`), or any ambiguous I/O timeout: output handles are not published and the session is marked **poisoned** (`ERR_SESSION_POISONED`), preventing blind retry of an optimizer step. The response to the request whose stream synchronization failed already carries `ERR_SESSION_POISONED` (never `OK`, `ERR_OOM`, or `ERR_CUDA`), including synchronizations triggered internally by a full free pool (`FREE`, `EPOCH_POP`, donated frees) or by draining the pool to retry an allocation.
  - Checkpoints (`CKPT_SAVE`) and distributed collectives (`DIST_*`) are external side effects outside local buffer rollback (see Section 8.1 for distributed failure recovery).

---

## 6. Tier 2: Pure Tensor Graph, Autodiff & Compiler Fusion

### 6.1 Pure Lazy `Tensor` & Strided Views (`shape.aln`, `tensor.aln`, `ops.aln`)

```lisp
(struct Tensor
  (id-lo i64)           ; lower 60 bits (non-negative, [0, 2^60 - 1]) of 120-bit immutable DAG node ID
  (id-hi i64)           ; upper 60 bits (non-negative, [0, 2^60 - 1]) of 120-bit immutable DAG node ID
  (dtype sym)           ; 'f32 | 'f64 | 'bf16 | 'f16 | 'i32 | 'i64 | 'u8 | 'bool
  (shape (list i64))    ; '() for rank-0 scalar
  (strides (list i64))  ; element strides
  (offset i64)          ; element offset
  (storage any)         ; nil (lazy), (PureBuf ...), or (RtHandle session slot gen)
  (node any))           ; immutable TraceNode ADT (TagLeaf | Op | Const | Collective)
```

- Every tensor op (`add`, `matmul`, `bmm`, `reshape`, `transpose`, `permute`, `slice`, `expand`, `softmax`, `rmsnorm`, `layernorm`, `gelu`, `silu`, `embedding`, `cross-entropy`, `rope`, `causal-sdpa`, etc.) is **100% pure (`--caps none`)**.
- Zero-copy views (`reshape`, `transpose`, `permute`, `slice`, `expand`) are **read-only in v1** (rejecting writes to zero-stride or overlapping views); ops requiring contiguity insert explicit `copy-strided` nodes.
- Pure integer shape/stride/broadcast/matmul-dim/bounds functions in `shape.aln` carry inline contracts verified via `alien --verify-native` (and `--lean` when available), alongside runtime checks.

### 6.2 Pure Reverse-Mode Autodiff (`autograd.aln`): Normative Identity Spec

Every HAMT map in `autograd.aln` and `graph.aln` is keyed **strictly** by the 120-bit node ID `(pair id-lo id-hi)` (never hashing `Tensor`/`TraceNode` values, never using heap `eq`):

1. **Invocation-Scoped `TagLeaf` Identity (Zero Globals, Higher-Order & Sibling Safe)**:
   - `(ag/value-and-grad loss-fn params)` uses the default tag; `(ag/value-and-grad-tagged loss-fn params tag-string)` uses an explicit tag. Both return `(loss . grad-tree)`. Each call computes a deterministic invocation tag:
     `trace-tag = hash120("vag", opt-tag-or-default, canonical-primal-leaf-ids...)`
     (combining the IDs of all explicit primal leaves in `params`, plus any user-supplied `:tag`).
   - Each parameter leaf is wrapped in a transparent **`TagLeaf(primal, canonical-path, trace-tag)`** node with:
     `leaf-id = hash120("leaf", trace-tag, canonical-path, primal.id)`.
   - **Why this solves all three classic AD traps cleanly**:
     - *Equal-valued distinct parameters* (zero biases, ones RMSNorm weights): distinct `canonical-path` -> distinct `leaf-id` -> independent gradients.
     - *Explicitly tied weights*: one `TagLeaf` referenced at multiple sites carries the same `leaf-id` -> gradients accumulate cleanly.
     - *Siskind-Pearlmutter perturbation confusion* (`d/dx [x * d/dy(x*y)]`): when inner `y` has a distinct primal or explicit `:tag` (explicit `:tag` is **mandatory** for nested independent traces whose primal-leaf ID sets are identical to an enclosing trace!), outer `x` and inner `y` have distinct `trace-tag`s, so inner `backward(trace-tag_inner)` differentiates ONLY through nodes reachable from `trace-tag_inner` leaves and treats outer `x` as a constant. In addition, `backward(trace-tag_inner)` fails closed if it encounters any unexpected `TagLeaf` sharing `trace-tag_inner` whose `leaf-id` is not in the current invocation's active leaf set.
     - *Sibling traces & unrolled 2-step training capture*: `primal.id` is hashed inside `leaf-id`, so step-1 `w` (`primal = w0`) and step-2 `w` (`primal = w1`), or sibling traces at `z = 2` vs `z = 3`, ALWAYS receive distinct `leaf-id`s and NEVER conflate under CSE!
     - *Higher-order AD (`grad(grad(f))`)*: when outer `backward(trace-tag_outer)` traverses backward through the inner derivative graph and hits an inner `TagLeaf(primal, path, tag_inner)` with `tag_inner != trace-tag_outer`, it treats it as a **transparent identity op** (`d(primal) += d(out)`), flowing gradients smoothly back to `x` at `trace-tag_outer`!
2. **Interior Node Identity & Interning Check**:
   - Every pure op computes `id = hash120(op-tag, input-ids..., canonical-static-attrs, prng-key-if-any)` in O(1) from child IDs (never hashing tensor contents or ancestor DAGs!).
   - At **every** interning/CSE boundary (in both `autograd` and `graph`), `id -> node` lookup shallow-verifies `(op-tag, input-ids, attrs)` and raises a hard error on any 120-bit hash collision.
   - `Collective` nodes include an explicit `(pg-id, seq-num, dist-token-id, phase)` in their identity and are **excluded** from value CSE and dead-node pruning (Section 8.1)!
3. **Deterministic O(V+E) Backward Pass**:
   - Topological sort uses `id`-keyed visited sets in deterministic canonical order, accumulating cotangents per `id` (handling fan-out, repeated edges `mul(x, x)`, broadcast un-reduction, view adjoints, repeated gather indices via `scatter-add`, and non-differentiable integer inputs marked `no-grad`).

### 6.3 Static Graph Capture & Sound Kernel Fusion (`graph.aln`, `fuse.aln`)

- **Explicit Capture & Cache Contract (`ml-capture`, `ml-compile-plan`)**:
  - `(gr/ml-capture "graph-id" version fn input-specs nil)` calls `fn` with a list of symbolic tensors and returns `(ok . graph)` or `(err . message)` for graph validation failures. Each input spec is a list of name string, dtype symbol, and shape list. `(fuse-rt/ml-compile-plan sess "graph-id" version fn input-specs nil)` also plans fusion and loads the kernels for `sess`. Set the final argument to `t` only to opt in to fast math.
  - **No hidden stale captures**: Pass tensors and changing scalars (as scalar tensors) through explicit graph inputs. Capturing an unregistered realized tensor returns `(err . "ml-compile: captured realized handle must be passed as explicit input")`.
  - The capture key includes the graph name, version, input specifications, and fast-math setting. Change the version when closed-over constants or function semantics change.
  - **Control flow**: `ml-eval-pure` cannot evaluate a symbolic tensor. Raw Alien `(if tensor ...)` tests the struct as truthy, not its data; use `(ops/t-where condition yes no)` for elementwise tensor conditionals.
- **Observable Trap & IEEE-Sound Rewrites (`graph.aln`)**:
  - Only traps on nodes **reachable from realized outputs** are guaranteed observable; unreachable dead ops may be pruned (except `Collective` nodes, which are never pruned!).
  - CSE via 120-bit IDs (excluding `Collective` nodes); algebraic identities preserve IEEE-754 signed zeros and NaNs by default (`transpose(transpose(x, p1), p2) -> x` only when `p2 == inv(p1)`, contiguous `reshape` collapse; `x + 0.0 -> x` / `x * 1.0 -> x` only under explicit `:fast-math t`).
- **v1 Fusion Rules (`fuse.aln`)**:
  1. **Maximal Pointwise + Broadcast Chains**: Fuses compatible iteration-domain elementwise/broadcast/cast chains into one 1D Alien-S-GPU kernel (preserving rounding points, materializing multi-consumer fan-out when recomputation exceeds threshold).
  2. **1-Pass & 2-Pass Innermost-Row Reductions + Prologue/Epilogue**: Supports arbitrary row widths (`D < 32` AND `D > block_size` via strided per-thread accumulation loops with `block_size % 32 == 0`), synthesizing single shared-memory/warp-shuffle Alien-S-GPU kernels for `RMSNorm`, `LayerNorm`, `Softmax`, and `CrossEntropy`!
  3. **GEMM Boundary**: Dispatches `matmul`/`bmm` to `GEMM`/`BMM` (`cuBLAS` on CUDA, blocked C11 on CPU, or Alien-S-GPU tiled GEMM), fusing trailing pointwise ops into the subsequent fused kernel (honestly counted as separate launches). Compiled CUDA plans instead fold a trailing broadcast bias + ReLU / SiLU (and casts) into one `LT_GEMM` plan op (Section 5.2, item 13).
  4. **Collective Token Barrier**: `fuse.aln` NEVER reorders or fuses across effect-ordered `Collective` token edges!
- **CUDA DAG lowering kernels (`ml-run!` / `ml-plan-compile!`, `lib/ml/cuda_fuse_vec.aln`, `lib/ml/plan_recsys_wire.aln`, both pure)**:
  - **Quad elementwise kernels**: every fused elementwise group over `f32` / `bf16` / `f16` buffers, at least one of them 16-bit, whose element count and innermost dim are multiples of 4 runs as a quad kernel (all-`f32` groups keep the one-element-per-thread kernel, whose scalar loads coalesce better). Each thread owns 1 or 4 groups of 4 adjacent elements, reads a contiguous (or 4-aligned unit-stride) 16-bit leaf as one `u64` word per quad, writes a 16-bit output as one packed `u64` word, and issues every load before its first store or activation branch. Broadcast leaves load once per quad, other strided leaves load per lane. SiLU / sigmoid select their `exp2` operand instead of branching, with the same rounding steps, so results stay bit-identical to op-by-op lowering. Fused kernels of every dtype use the branch-free SiLU / sigmoid, and a lone op of at least 65536 elements also takes a fused kernel instead of the generic broadcasting `cuda_ops` kernel.
    - On an A100 40GB (`[65536, 384]` `bf16`, reused output): `silu(a + b) * c` 147.7 us to 146.8 us, `silu(x + bias) + res` 204.4 us to 117.7 us.
  - **Concat**: a `concat` of 2 to 16 `f32` / `bf16` / `f16` inputs along any axis is one `ml.cuda_split_cat_fused` chunk-cat launch (dual-`u64` words when every chunk is 128-bit aligned), instead of one `copy_strided` per input and an `f32` round trip for 16-bit inputs.
  - **Output splits**: 2 to 16 graph outputs that are slices (optionally behind reshape views) tiling one tensor along one axis, such as the MMoE expert and tower weight gradients of a concat, are written by one fused split launch.
  - **LayerNorm**: an `f32` `layer-norm` op, and the `f32` decomposition `sum * 1/D -> sub -> square -> sum * 1/D -> + eps -> rsqrt -> * w + b` whose intermediates have no other consumer (the decomposition needs fusion on), run as one `ml.cuda_ln_warp` row kernel with `f64` statistics. That matches the decomposition to `f32` rounding of the statistics, not bit for bit.
  - **128-bit 16-bit sequence kernels (`lib/ml/cuda_split_row_vec8.aln`, `lib/ml/cuda_ln_warp.aln`, auto-wired by `lib/ml/plan_recsys_wire.aln` + `lib/ml/exec_rt.aln`)**: hand-scheduled PTX for `bf16` / `f16` rows with `cols % 8 == 0`, loading and storing 8 halves per `v4.u32` access with `f32` math and one rounding per output. Standard `ml.ops` DAGs for `silu(a + b) * c`, `act(x + bias) + res` (`silu` / `relu` / `none`), `sum(cast(x, f32), axis=0)` / `sum(x, axis=0)` (two-stage split-row column sum), paired LayerNorm `dw` / `db` reductions (fixed-order folds, zero atomics, bitwise deterministic), and biased `ops/t-layernorm` forward (`D <= 1024`) automatically lower through `ml-plan-compile!` and `ml-run!`: `f32`-output `colsum` / `ln_dwdb` and aligned 16-bit `ln_fwd` / `ams` / `bar` emit zero `CAST` ops, while a 16-bit-output `sum(x, axis=0)` emits one output `CAST` (falling back cleanly when fusion is disabled or shapes are unaligned).
    - Device-side launch guards trap on short slices, misaligned vectors, `cols == 0`, 32-bit index or row-cursor overflow, a wrong `blockDim` and a grid that does not cover every column; branches are plain `bra` (no divergent `bra.uni`).
    - On an A100 (`[65536, 384]` `bf16`, CUDA Graph device time): column sum 42.3 us, LayerNorm `dw` / `db` 77.0 us, LayerNorm forward 78.0 us, `act(x + bias) + res` 112.3 us, `silu(a + b) * c` 148.0 us.
  - Concat and split move bits exactly. A wired kernel that cannot be built or loaded falls back to the previous lowering.
  - `ALIEN_ML_PLAN_DUMP=<path>` writes the plan lines of the last `ml-plan-compile!` and `ALIEN_ML_FUSE_STATS=<path>` also appends its launch histogram. `ALIEN_ML_PLAN_LT_F32=all` lets every strict-`f32` GEMM epilogue chain become an `LT_GEMM`, bypassing the `2^27` multiply-add threshold (on an A100, cuBLASLt serves `4096 x 1024 x 1024` `relu_bias` with split-K plus a separate epilogue kernel, 675 us against 301 us for the `GEMM` verb).
  - Through `ml-plan-compile!` on an A100 (CR11 full-model shapes, CUDA Graph replay, median `PLAN_RUN` wall time):
    - Session Ranker `bf16` infer 1451 us to 1046 us (47 to 34 ops), strict-`f32` infer 3660 us to 2410 us (69 to 38 ops), strict-`f32` train 11809 us to 10493 us.
    - MTML MMoE `B=4096` `bf16` train 3447 us to 3128 us (348 to 290 ops), strict-`f32` infer 4596 us to 4246 us.
    - DLRM and DCN-16L within run-to-run noise: their time is in GEMMs, weight casts and `f32` gradient kernels.
  - Verification: `tests/ml/m13_cr12_plan_wire_test.aln` (`--caps none` purity, `ptxas -v` 0 stack / 0 spill / 0 warnings on `sm_80` / `sm_86` / `sm_90` / `sm_100`, bit-exactness against op-by-op lowering including NaN / Inf / `-0.0` and partial blocks, concat / split / LayerNorm against host references, `compute-sanitizer --tool memcheck` 0 errors, optional full MTML and DCN-16L parity with `ALIEN_ML_CR12_MODELS=1`).
- **Fused MTML MMoE PTX kernels & CUDA-Graph plan compiler (`lib/ml/cuda_mmoe_fused.aln`, pure `--caps none`, zero `!dyn`)**:
  - Emits 0-stack / 0-spill `sm_80+` PTX kernels (`bf16`, `f16`, strict `f32`) for fused multi-task gate-softmax + weighted expert combine forward/backward (`dE` with optional fused ReLU mask + `d_b_exp`, `dG` with optional `d_b_gate`), single-launch multi-task BCE-with-logits fwd+bwd, 3D bias+ReLU, fused tower-1 GEMV fwd/bwd (eliminating `N=1`/`M=1` BMMs), and 2D dReLU+colsum.
  - `mtml-fused-plan-compile!` compiles complete CUDA-Graph-capturable inference and training plans (`PLAN_CREATE` lines) combining stacked weights, `LT_GEMM` / `LT_GEMM_ACC`, `BMM`, and the fused MMoE kernels; `mtml-pack-params` re-packs whenever per-expert/gate/tower keys are present (preventing stale packed weights) and reuses pre-stacked keys only when per-component keys are absent; `mtml-pack-params-dt` packs and casts weight matrices to the target dtype while keeping biases in `f32`.
  - **16-bit inference input contract & training precision**: for 16-bit inference (`'bf16` / `'f16`, `train = nil`), callers pass pre-cast 16-bit weight matrices, `a.x`, and `LT_GEMM` biases (`bottom.{0,1}.b`, `experts.b`, `gates.b`) together with `f32` tower biases (`towers.0.b`, `towers.1.b`). For training (`train = t`), callers pass `f32` master weights, biases, `a.x`, and `a.y`; the plan casts weights and `a.x` once in the forward prologue and outputs `f32` loss and `f32` master gradients (intermediate activation gradients stay in the active precision, so unscaled `f16` gradients below `~6.1e-5` require dynamic loss scaling via `lib/ml/mixed_precision.aln`, and bias / `d_w_t1` `atom.global.add.f32` reductions have non-deterministic `f32` rounding order).
  - **Launch safety**: every kernel loads each slice's element count and traps fail-closed before touching global memory unless `blockDim.x == 256`, every slice holds the elements its `u32` scalars imply (each count below `2^32`) and, for the gate kernels, `T * E <= 1024`; vector paths run only on vector-aligned bases, so element-aligned (DLPack) buffers take the scalar path with the same coverage.
  - Verification: `tests/ml/m13_cr13_mmoe_fused_test.aln` (`--caps none`, `ptxas -v` across 44 kernels on `sm_80` / `sm_86` / `sm_90` / `sm_100`, launch-guard and alignment-fallback checks of every kernel, FP64 standalone parity across all 8 kernels with canaries, full MTML infer/train parity vs `f32` and CR10 16-bit autograd, odd-shape `f32` runtime-input `A/B/A` CUDA Graph sweep, and `compute-sanitizer` memcheck + racecheck).
- **Fused guarded optimizer step PTX kernels (`lib/ml/cuda_optim_guard_fused.aln`, pure `--caps none`, zero `!dyn`)**:
  - Collapses the device-side NaN/Inf guarded step of `lib/ml/optim_guard.aln` into two 0-stack / 0-spill `sm_80+` launches: one multi-tensor finite check (up to 4 gradients, optional fused `bf16` / `f16` overflow check, the last block publishes the verdict and advances the AdamW step state) and one launch running guarded dense AdamW and guarded sparse rowwise Adagrad together (`f32` or `bf16` parameters, 128-bit accesses, scalar tails).
  - `optim-guard-fused-step-spec`, `optim-guard-fused-kernels`, `optim-guard-fused-step-lines`, `optim-guard-fused-plan-cmd` and `optim-guard-fused-schedule` build CUDA-Graph plan variants with zero pointer patching. The spec fails closed on non-canonical handle or register refs (`h:N` with no leading zero), aliased tensors, bad dtypes or shapes, and out-of-range hyperparameters.
  - **Launch safety**: both kernels trap before touching global memory unless `blockDim.x == 256`, `gridDim.y == 1`, and `gridDim.z == 1` (the per-warp verdict slots and one Adagrad row per warp assume 8 warps, and the ticket counters count `gridDim.x` blocks only), and the finite check reads a 2-byte-aligned `bf16` / `f16` gradient (an element-aligned view) by checking its first element separately instead of reporting it non-finite and skipping the step.
  - Verification: `tests/ml/m13_cr14_optim_guard_fused_test.aln` (`ptxas -v` on `sm_80` / `sm_86` / `sm_89` / `sm_90` / `sm_100` / `sm_120`, launch-guard and 16-bit peel checks of every kernel, 100-step parity against a float64 reference and the CR11 guard kernels, and `compute-sanitizer` memcheck + racecheck with `ALIEN_CR14_SANITIZE=1`).
- **Fused DLRM strict-FP32 & 16-bit PTX kernels & CUDA-Graph plan compiler (`lib/ml/cuda_dlrm_fused.aln`, pure `--caps none`, zero `!dyn`)**:
  - Emits 0-stack / 0-spill / 0-warning `sm_80+` PTX kernels (`f32`, `bf16`, `f16`, zero `bra.uni`) for fused `dlrm-dot-interact-concat-ptx` (2x2 register-tiled 128-pair outer products over bank-conflict-free 16 KiB shared memory with automatic global-memory fallback, mixed `(dense-dt, sparse-dt, out-dt)` support, and optional alignment zero-padding), `dlrm-bias-relu-inplace-ptx` (2D grid with zero div/rem, 128-bit `v4.f32` / 64-bit `v2.u32` vectorized in-place updates, and multi-row CTA packing for `N in {128, 256, 512}`), and `dlrm-skinny-out-ptx` (warp-per-row fused `[B, K] x [K, 1] + bias[0]` output head).
  - `dlrm-fused-plan-compile!` emits CUDA-Graph-capturable `PLAN_CREATE` plans combining `TBE_FWD`, per-shape optimal `GEMM` / `LT_GEMM` layout (`dlrm-layer-tb`, `dlrm-layer-use-lt`), and the fused DLRM PTX kernels, with host-side launch-args validators (`dlrm-dot-interact-concat-args-ok-p`, `dlrm-bias-relu-inplace-args-ok-p`, `dlrm-skinny-out-args-ok-p`).
  - **Caller input & weight-layout contract (`dlrm-fused-pack-params`)**: dynamic inputs `a.w` (flat TBE table) and `a.x` (`[B, dense_in]`) are uploaded in active precision `dt` (`f32` / `bf16` / `f16`), with `i64` TBE indices (`a.ro`, `a.idx`, `a.bo`). Callers pass raw row-major `[N, K]` `f32` MLP weights and `[N]` `f32` biases to `dlrm-fused-pack-params`, which zero-pads `over_arch.0.w` to `[N, dlrmplan-inter-stride]`, pre-transposes hidden weights to `[K, N]` whenever `prepack-nn` is set and `dlrm-layer-tb` returns `nil`, keeps the skinny output head weight (`N=1`) untransposed with an `f32` bias, and tags hidden biases with the active precision `dt` so callers upload each `DlrmPackedParam` in its reported target dtype.
  - **Launch safety**: every kernel loads each slice's element count and traps fail-closed before touching global memory unless `blockDim.x == 256`, every slice holds the elements its `u32` scalars imply (each count below `2^32`), and the host launch bounds hold (`M`, `N`, `B`, `K` below `2^31`; `T`, `D <= 4096` and `D + T * (T + 1) / 2 <= out_stride < 2^31`); vector paths run only on vector-aligned bases, so element-aligned (DLPack) biases, weights and activations take a scalar path with the same coverage, and an oversized grid never repeats the in-place bias + ReLU, whose ReLU keeps NaN (`max.NaN.f32`, like `rt_relu_f32`).
  - Verification: `tests/ml/m13_cr14_dlrm_fused_test.aln` (`--caps none`, `ptxas -v` across all 39 kernel variants on `sm_80` / `sm_86` / `sm_90` / `sm_100`, FP64 standalone parity `<= 1e-6` for `f32` with 7.0 canaries and `A/B/A` CUDA Graph replays, full DLRM `B=4096` 8-table and 26-table strict-`f32` (`<= 1e-5` vs strict-`f32` baseline, zero TF32) / `bf16` / `f16` parity and timing, and `compute-sanitizer` memcheck + racecheck + initcheck with `ALIEN_ML_PLAN_CGRAPH=1`).
- **Fused TensorCore DCN-V2 Cross-Layer GEMM PTX & Plan Builder (`lib/ml/cuda_dcn_tc_gemm.aln`, pure `--caps none`, zero `!dyn`)**:
  - Emits `sm_80` `mma.sync.m16n8k16` + 3-stage `cp.async.cg` + XOR-swizzled 48 KiB static shared memory + `ldmatrix` 128x128x32 TensorCore GEMMs with fused DCN-V2 cross-layer epilogues (`dcn-tc-cross-fwd-ptx`, `dcn-tc-cross-fwd-train-ptx`, `dcn-tc-cross-bwd-dx-ptx`) supporting `bf16` and `f16` (FP32 accumulation), `W_nk` and `W_kn` layouts, and `f32` or 16-bit bias, alongside a single-pass coalesced backward prep kernel (`dcn-tc-bwd-prep-ptx`) and arbitrary odd-shape scalar fallback kernels (`dcn-tc-general-fwd-ptx`, `dcn-tc-general-bwd-dx-ptx`).
  - `dcn-tc-plan-compile!` compiles standalone CUDA-Graph-capturable `PLAN_CREATE` bodies for L-layer DCN-V2 inference and training, selecting the fast TensorCore path when `dcn-tc-fast-p` holds (`N % 8 == 0 && K % 8 == 0` with 32-bit index headroom) and falling back automatically to the general scalar kernels when `D % 8 != 0`.
  - **Launch safety**: every kernel loads each slice's element count and traps fail-closed before touching global memory unless `blockDim.x` matches (128 fast, 256 otherwise), `M`, `N`, `K < 2^30` and every slice holds its documented element count; a fast kernel runs its `cp.async` / `ldmatrix` / `mma.sync` tile only when `N % 8 == 0`, `K % 8 == 0` and every base is 16-byte aligned, otherwise each CTA computes its tile with scalar loads, the vec2 backward prep falls back to scalar column pairs for odd `N` or bases that are not 4-byte aligned, and the general kernels stride row tiles by `nctaid.y` so their grid-y stays within 65535 for any batch.
  - Verification: `tests/ml/m13_cr14_dcn_tc_gemm_test.aln` (`--caps none`, `ptxas -v` 0 stack / 0 spill / 0 warnings / 0 `bra.uni` across `sm_80` / `sm_86` / `sm_90` / `sm_100`, standalone and L-layer forward/backward FP64 parity across aligned, odd, and adversarial shapes plus `bwd-prep`, alternating `A/B/A` CUDA Graph replays, and `compute-sanitizer` memcheck + racecheck).
- **Compiled Jagged BMM & Multi-Layer Jagged HSTU CUDA-Graph Plan Compiler (`lib/ml/plan_jagged_wire.aln` pure `--caps none` + `lib/ml/cuda_jagged_plan.aln`)**:
  - `lib/ml/plan_jagged_wire.aln` (100% pure `--caps none`, zero `!dyn`) validates static configs and builds `PLAN_CREATE` op lines, kernel cache keys, launch grids, and option lists for packed-CSR `jagged-dense-bmm-broadcast-add`, `jagged-jagged-bmm-reduce-sum` (`ml.cuda_jagged_bmm`: `f32`/`bf16`/`f16`, `i32`/`i64` offsets, aligned and odd widths), and variable-length multi-layer Jagged HSTU stacks (`f32`/`bf16`, `D in {64, 128}`).
  - `lib/ml/cuda_jagged_plan.aln` compiles deduplicated replayable Jagged BMM plans (`jagged-dense-bmm-plan-compile!`, `jagged-jagged-bmm-plan-compile!`, plus single-RPC `jagged-bmm-cgraph-compile!` / `jagged-bmm-cgraph-run!`) and captures full L-layer Jagged HSTU stacks (`jagged-hstu-stack-compile!` / `jagged-hstu-stack-run!`: QKVU `LT_GEMM`, 128-bit dual-`u64` fused 4-way split, `HSTU_ATTN_FWD` with optional relative position bias and fused `LayerNorm * SiLU(u)` gate, and `LT_GEMM_ACC` residual O-projection) as well as `HSTU_ATTN_BWD` (`jagged-hstu-bwd-compile!`) into single captured CUDA Graphs with in-place `cu_seqlens` replay (`ja-update-cu!`) and fail-closed rollback on errors.
  - Verification: `tests/ml/m13_cr16_jagged_plan_test.aln` (`--caps none`, `ptxas -v` 0 stack / 0 spill / 0 warnings across `sm_80` / `sm_86` / `sm_90` / `sm_100`, FP64 parity for Jagged-Dense and Jagged-Jagged BMM across `f32`/`bf16`/`f16`, `i32`/`i64`, aligned + odd widths, empty and Zipfian batches, multi-layer Jagged HSTU forward + dynamic `cu_seqlens` + backward CUDA-Graph parity, zero handle leaks, and `compute-sanitizer` memcheck + racecheck).

---

## 7. Tier 3: Model Development Layer (`nn`, `optim`, `ckpt`)

- **Canonical PyTrees ([`lib/ml/autograd.aln`](../lib/ml/autograd.aln))**:
  - Nested Alien maps, lists, vectors, pairs, and structs with Tensor leaves. String map keys are traversed lexicographically; distinct compound keys that print alike get separate paths in canonical map-key order.
  - Combinators: `tree-map`, `tree-map-with-path`, `tree-map2`, `tree-fold`, `tree-leaves`, `tree-count-params`. Flattening and unflattening are in [`lib/ml/pytree_uniq.aln`](../lib/ml/pytree_uniq.aln).
- **Layers ([`lib/ml/nn.aln`](../lib/ml/nn.aln))**: Pure `--caps none` layers: `Linear`, `Embedding`, `RMSNorm`, `LayerNorm`, `SwiGLU`, `RoPE`, `CausalSDPA` / `MultiHeadAttention`, `TransformerBlock`, `MiniGPT` (verified human-readable via `alien --render py`).
- **Optimizers (`lib/ml/optim.aln`)**:
  - `SGD` (momentum + weight decay), `AdamW` (decoupled weight decay, bias correction, `step` in immutable `AdamState`), cosine warmup LR, and distributed-aware `clip-grad-norm` (sums replicated parameter norms once + `all-reduce`s sharded parameter norms across `tp-pg`/`fsdp-pg`, never double-counting replicated params!).
  - Realize outputs with `(xrt/ml-run! sess outputs donated)`, where `outputs` and `donated` are flat lists of tensors (or `nil` for no donations). Returns `(ok . realized-tensors)` in output order or `(err . message)`. Flatten optimizer and parameter PyTrees explicitly, as in the [MiniGPT guide example](../examples/ml/guide/guide_01_minigpt.aln).
- **Strict Checkpointing (`lib/ml/ckpt.aln`)**:
  - **Weight Interchange (`.safetensors`)**: Custom duplicate-key-rejecting JSON header parser (never relying on `json`'s silent overwrite!), permits optional `"__metadata__"` string-to-string map (also duplicate-key checked), caps header size (`<= 64 MiB`), rank (`<= 8`), and tensor count, validates dtype strings (`F32`, `F64`, `BF16`, `F16`, `I32`, `I64`), checked shape products, non-overlapping exact byte offsets covering the data region, handles unaligned byte offsets safely via `memcpy`, and publishes atomically via temp file + `fsync` + `rename`. Executed directly in `alien-ml-rt` for large models.
  - **Resumable Training Checkpoints**: Writes immutable generation directory `ckpt-<step>/` containing `weights.safetensors`, `optim.safetensors`, and `meta.json` (`step`, `rng-key`, `data-offset`, schema version), `fsync`s all files and the directory, then atomically updates `latest.manifest` via temp + `fsync` + `rename` (distinguishing atomic reader visibility from crash durability).

---

## 8. Tier 4: Distributed Training (`lib/ml/dist.aln`)

### 8.1 Effect-Ordered Collectives, Auth & Failure Model

The shipped [`ml.dist`](../lib/ml/dist.aln) API runs collectives explicitly against a runtime session. The [two-rank guide example](../examples/ml/guide/guide_05_distributed.aln) builds its own CPU daemon and runs the TCP path; see the [GPU runbook](ML-GUIDE.md#turnkey-nvidia-gpu-runbook-sm_80) for the NCCL path.

| Alien call (after `(import ml.dist :as dist)`) | Success payload (`cdr` of the result) |
| :--- | :--- |
| `(dist/dist-init! sess pg-id rank world-size "tcp" host port auth-token timeout-ms)` | `DistGroup` (`"nccl"` selects NCCL) |
| `(dist/dist-barrier! pg seq)` | `next-seq` |
| `(dist/dist-all-reduce! pg seq tensor 'sum)` | `(out-tensor . next-seq)` |
| `(dist/dist-all-gather! pg seq tensor 0)` | `(out-tensor . next-seq)`; only axis `0` is supported |
| `(dist/dist-reduce-scatter! pg seq tensor 'sum)` | `(out-tensor . next-seq)`; a flat local shard |
| `(dist/dist-broadcast! pg seq tensor src-rank)` | `(out-tensor . next-seq)` |
| `(dist/dist-destroy! pg)` | Daemon acknowledgement |

These functions return `(ok . payload)` or `(err . message)`. Thread the returned sequence number, rather than assuming each call advances it by one: `dist-all-gather!` issues a size all-reduce before the gather. The token and phase notation below describes the design, not keyword arguments accepted by these functions.

- **Effect-Token Ordering (No CSE / Pruning / Reordering Bugs)**:
  - Every collective takes and returns an explicit causal `dist-token` per `pg-id` plus a `:phase` tag (`'fwd` / `'bwd`) and monotonic `(pg-id, seq-num)` independent of local storage handles.
  - Collectives are **never** value-CSE'd across distinct tokens/phases and **never** dead-node pruned. Both `fuse.aln` and `BATCH_RUN` preserve token order strictly.
  - **Preflight Schedule Agreement**: Before executing collective data transfers in a batch, ranks exchange a compact schedule digest `(pg-id, seq-num, op, shape, dtype)` on the control ring; any mismatch aborts cleanly before deadlock!
- **Three Data-Plane Transports**:
  1. **`nccl` (`libnccl.so.2`)**: Rank 0 generates `ncclUniqueId`, hex-encodes it over rendezvous, and executes GPU VRAM collectives with bounded watchdogs; non-divisible `AllGather`/`ReduceScatter` pads/strips per-rank chunks (`ceil(N/W)` per rank).
  2. **`daemon-tcp` (`cpu-rt` default)**: Alien coordinates rendezvous (`127.0.0.1` default; opt-in non-loopback on trusted networks), while **`alien-ml-rt` owns the binary TCP ring directly** with bounded `poll()` deadlines and verifies `(pg-id, rank, auth-token)` on every peer connection (preventing local-user injection on shared multi-user hosts!).
  3. **`alien-actors` (`cpu-pure` / small tests)**: Native Alien `!actors` ring (loopback / trusted-network only; chunked transfers with `:after timeout-ms`).
- **Exact Non-Divisible Ring Chunking**: `chunk_i = [floor(i*N/W), floor((i+1)*N/W))`, handling empty chunks (`N < W`) cleanly. `'mean` divides once after summing.
- **Conservative v1 Distributed Failure Rule**: If any rank fails preflight, drops out, times out (`ERR_DIST_TIMEOUT` / `ERR_DIST_PEER_CLOSED`), or fails after collective dispatch, the **entire process group is invalidated** (`ERR_DIST_GROUP_ABORTED`) and training recovers by restarting from the last common checkpoint (never blindly retrying one rank locally!). A local failure after preflight (host staging allocation, device-to-host copy, output allocation) also closes the rank's ring sockets, so peers fail fast with `ERR_DIST_GROUP_ABORTED` instead of reading the next collective's frames as data.

### 8.2 Parallelism Strategies

1. **DDP (M5a)**:
   - Replicated parameters; canonical lexicographic PyTree-path gradient buckets (unused parameters contribute deterministic zero tensors so all ranks share identical collective schedules).
   - Sums local gradients AND local valid-token count across ranks; divides summed gradients by the **global valid-token count** (if `global_valid_tokens == 0`, skips divide and emits zero gradients cleanly!).
2. **ZeRO-1 & FSDP / ZeRO-3 (M5b)**:
   - **ZeRO-1**: Sharded optimizer state (`1/W` per rank); `dist-reduce-scatter` gradients -> local shard `AdamW` step -> `dist-all-gather` updated parameters.
   - **FSDP (ZeRO-3) via Layer-Level `fsdp-apply`**:
     - `(fsdp-apply pg-id token shard-params layer-fn x)` gathers `W_full` (`:phase 'fwd`), executes `layer-fn(W_full, x)`, discards `W_full` immediately after the layer's forward, and saves ONLY `(shard-params, x)` for backward.
     - Its custom backward VJP re-gathers `W_full` (`:phase 'bwd`, never CSE'd with `:phase 'fwd`!), computes `(dW_full, dx)` locally, discards `W_full` immediately (event-safe release), and `dist-reduce-scatter`s `dW_full` to accumulate each rank's shard gradient!
     - Gate M5b explicitly asserts **peak resident memory reduction** under FSDP vs replicated DDP!
3. **1D Tensor Parallel (M5b)**:
   - Explicit layout types (`'replicated`, `'sharded-col`, `'sharded-row`, `'partial`) under the **single logical replicated cotangent convention** (so identity backward through `row-parallel-linear`'s forward `all-reduce` is mathematically exact!).
   - `col-parallel-linear`: identity forward (`'replicated -> 'sharded-col`), `dist-all-reduce` backward on `dx`.
   - `row-parallel-linear`: `dist-all-reduce` forward (`'partial -> 'replicated`), identity backward; **bias is added strictly AFTER `dist-all-reduce`** (never multiplied by `W`!).
   - Composes with DDP via orthogonal `dp-pg` and `tp-pg` process groups (`2x2` DP×TP tested!).

---

## 9. Phased Milestones & Hard Progression Gates

**Hard Rule**: Never begin Milestone `k+1` until Milestone `k` passes **100% of its functional, numerical, tool (`ptxas`/ASan), Alien hygiene (`alien-fmt --check`, docblocks, zero core regression), and independent read-only adversarial-review gates**.

### Milestone M0: Numeric Substrate & ML Test Runner (**Landed**)
- **Deliverables**: `lib/ml/{num,math_pure,bin_codec,philox}.aln`, `tests/ml/run_ml_tests.aln`, `tests/ml/m0_num_test.aln`, `tests/ml/fixtures/m0_golden.json`
- **Hard Gate M0**:
  - [x] Live compiler probes pass for `f64` div-by-zero/NaN/`-0.0`, `f32-vec` RNE/subnormal/inf rounding, and `fx*` overflow.
  - [x] Wrapping `u32`/`i32` (16-bit-limb 32x32->64 mul), `u64`/`i64`, `f32-round`, and Boldo-Melquiond round-to-odd `f32-fma` match C `fmaf` bit-for-bit across midpoints (`4097.0f * 4097.0f + 2^-60`), subnormals, overflow, and signed zeros.
  - [x] `math_pure.aln` matches 50-digit high-precision `decimal`/`mpmath` golden fixtures within Section 3's published ULP bounds & domains (`<= 2 ULP` `f64` for `exp2`/`exp`/`log2`/`log`/`sin`/`cos`/`tanh`/`rsqrt`, `<= 4 ULP` `f64` for `pow`, and `<= 1 ULP` `f32` after `f32-round`, including `±0.0`, `±inf`, `NaN`).
  - [x] `bin_codec.aln` passes exhaustive all-65,536 bit-pattern tests for `f16`/`bf16` (with canonical quiet NaN rule) + corner/random `f32`/`f64`; `philox.aln` matches reference Philox-4x32-10 bit-exact.
  - [x] Pure `--caps none` compilation + `alien-fmt --check` + docblocks + independent adversarial review passed.

### Milestone M1a: Alien-S-GPU Frontend, GPU-IR, Uniformity Verifier & SIMT Race Simulator (**Landed**)
- **Deliverables**: `lib/ml/{gpu_ir,gpu_fe,gpu_verify,simt_sim,kernels}.aln`, `tests/ml/m1a_gpu_sim_test.aln`
- **7 Reference Kernels**: `vec_add_f32`, `axpy_f32`, `relu_f32`, `silu_f32`, `reduce_sum_f32` (warp-shfl + SMEM), `softmax_row_f32` (3-pass stable), `tiled_matmul_f32` (16x16 SMEM tiled, `i64` global indexing, non-multiple `M, N, K`).
- **Hard Gate M1a**:
  - [x] All 7 kernels execute in `simt_sim.aln` across edge & non-multiple shapes (`1`, `17x23x19`, `33`, `64x48x35`) and match deterministic `f64` PyTorch golden fixtures within Section 3.1 `allclose` tolerances.
  - [x] Portable arithmetic & fault tests pass against independent expected values (`INT_MIN / -1`, `abs(INT_MIN)`, `div-ceil`, NaN `max`, OOB load returning `0` + setting `_err_flag` while still reaching barriers, step-limit termination).
  - [x] Negative suite (`>= 20` cases) confirms static rejection of type mismatch, `i32` global indexing, RO write, aliased RO used as uniform source, divergent `sync-threads` (divergent `if`, divergent loop exit, merged uniform constants), divergent/non-32-multiple `warp-shfl`, SMEM/block-dim overflow, AND simulator detection of OOB + intra/cross-block RAW, WAR, WAW, and mixed atomic/non-atomic races (including dropping either `sync-threads` in `tiled_matmul_f32`).
  - [x] Independent adversarial review passed.

### Milestone M1b: PTX Emitter, PTX Semantic Interpreter & Real `ptxas`/`nvdisasm` Gate (**Landed**)
- **Deliverables**: `lib/ml/{ptx_emit,ptx_interp}.aln`, `tests/ml/m1b_ptx_test.aln`
- **Hard Gate M1b**:
  - [x] **`ptx_interp(ptx_emit(ir)) == simt_sim(ir)`** bit-for-bit on all 7 deterministic reference kernels + portable arithmetic/fault/clamp edge cases (and deterministic-order atomic parity).
  - [x] Real NVIDIA `ptxas` passes on BOTH CUDA 12.0 and CUDA 13.3 for BOTH `--gpu-name=sm_80` (`.version 7.0`) and `--gpu-name=sm_90` (`.version 7.8`), with `0` errors and `0 bytes spill stores/loads`; `nvdisasm` confirms valid SASS (`FFMA`/`LDG`/`LDS`/`BAR`/`SHFL`).
  - [x] Independent adversarial review passed.

### Milestone M2a: Host-Device Runtime Daemon (`alien_ml_rt.c`), C11 Lowering & Mock `libcuda` (**Landed**)
- **Deliverables**: `ext/ml/{alien_ml_rt.c,mock_libcuda.c}`, `lib/ml/{cpu_emit,runtime}.aln`, `tests/ml/m2a_rt_test.aln`
- **Hard Gate M2a**:
  - [x] `alien-ml-rt` builds with `cc -std=c11 -O2 -Wall -Wextra -Werror -pthread -ldl -lm` AND passes full suite under `-fsanitize=address,undefined` with zero leaks/UB.
  - [x] Security, lifecycle & protocol tests: `0700` flock-guarded session dir + `0600` blobs + `0700` SHA-256-verified `.so` cache; `PR_SET_PDEATHSIG` + `getppid()` race guard cleans up on parent `SIGKILL`; protocol fuzzer passes malformed lines, oversized lengths, stale/donated gen tags, cross-epoch donation ownership transfer, aliased `KERNEL_LAUNCH` rejection, pre-overwrite rollback, and post-overwrite session poisoning.
  - [x] `cpu_emit.aln` compiles & executes all 7 M1 Alien-S-GPU kernels natively via `alien-ml-rt` (`-ffp-contract=off`), matching `simt_sim` and golden fixtures (plus atomic CAS test).
  - [x] `mock_libcuda.so` (`ALIEN_ML_ALLOW_MOCK=1`) verifies exact `cuInit` -> `cuDevicePrimaryCtxRetain` -> `cuCtxSetCurrent` -> `cuMemAlloc` -> `cuModuleLoadDataEx` -> `cuLaunchKernel` -> `cuStreamSynchronize` -> `cuMemFree` ABI sequence + pool reuse.
  - [x] 1,000-iteration `with-ml-epoch` stress test proves bounded RSS and zero leaked handles/blobs + independent adversarial review passed.

### Milestone M2b: Pure Graph-Building Strided Tensors & Ops (`cpu-pure` + `cpu-rt`) (**Landed**)
- **Deliverables**: `lib/ml/{shape,tensor,ops}.aln`, `tests/ml/m2b_tensor_ops_test.aln`
- **Hard Gate M2b**:
  - [x] `shape.aln` integer shape/stride/broadcast contracts verify cleanly via `alien --verify-native` (and `--lean` when available).
  - [x] All core ops (`matmul`, `bmm`, broadcast unary/binary/`where`, `sum`/`mean`/`max`, `softmax`, `log-softmax`, `rmsnorm`, `layernorm`, `relu`/`silu`/`gelu`, `embedding`, `cross-entropy`, `rope`, `causal-sdpa`, zero-copy read-only views) match deterministic `f64` PyTorch golden fixtures on BOTH `cpu-pure` (`--caps none`) and `cpu-rt` (`ml-run!`) within Section 3.1 `allclose` tolerances.
  - [x] Independent adversarial review passed.

### Milestone M3a: Pure Reverse-Mode Autodiff (`autograd.aln`) (**Landed**)
- **Deliverables**: `lib/ml/autograd.aln`, `tests/ml/m3a_autograd_test.aln`
- **Hard Gate M3a**:
  - [x] `value-and-grad` passes finite-difference gradcheck AND differential parity against `torch.autograd` across every M2b op on both `cpu-pure` and `cpu-rt`.
  - [x] Dedicated soundness tests pass for: equal-valued independent leaves, explicitly tied leaves, repeated edges (`mul(x, x)`), diamond DAGs, broadcast un-reduction, repeated gather indices, non-differentiable integer inputs, **Siskind-Pearlmutter `d/dx [x * d/dy(x*y)]` (both distinct `:tag` success and shared-tag foreign-leaf fail-closed check)**, **sibling traces (`z=2` & `z=3` combined in one graph)**, **unrolled 2-step training capture**, mixed partials, and second-order `grad(grad(f))`!
  - [x] Independent adversarial review passed.

### Milestone M3b: Static Graph Capture & Automatic Alien-S-GPU Kernel Fusion (`graph.aln`, `fuse.aln`) (**Landed**)
- **Deliverables**: `lib/ml/{graph,fuse}.aln`, `tests/ml/m3b_fuse_test.aln`
- **Hard Gate M3b**:
  - [x] `ml-compile` captures forward+backward graphs cleanly, rejects scalar extraction on `SymbolTensor` and unregistered realized handle captures, and passes IEEE/trap-sound CSE & rewrite tests (`-0.0`, `NaN`, non-inverse transpose, reachable trap preservation).
  - [x] Auto-fused Alien-S-GPU kernels (fused `bias + gelu + residual`, fused `RMSNorm`, 2-pass fused `Softmax` across `D < 32` and `D > block_size`, in-place `:alias` fused `AdamW` step) pass `ptxas` (`sm_80`/`sm_90`), `ptx_interp == simt_sim`, and `cpu_emit`, match unfused outputs & gradients within tolerance, AND demonstrate measured reduction in BOTH kernel launch count (`>= 3x`) AND wall-clock execution time (`>= 1.3x`) on `cpu-rt`.
  - [x] Independent adversarial review passed.

### Milestone M4: Model Layer (`nn`, `optim`, `ckpt`) & End-to-End `MiniGPT` Training (**Landed**)
- **Deliverables**: `lib/ml/{nn,optim,ckpt}.aln`, `examples/ml/train_minigpt.aln`, `tests/ml/m4_model_train_test.aln`
- **Hard Gate M4**:
  - [x] 2-layer `MiniGPT` loaded from shared initial `.safetensors` weights matches single-threaded deterministic PyTorch **`f32`** step-for-step across 5 `AdamW` steps (loss, logits, grads, weight deltas within Section 3.1 tolerances).
  - [x] `examples/ml/train_minigpt.aln` converges cleanly using whole-graph `:donate` (flat memory across 50+ steps), saves & reloads strict `.safetensors` (incl. `"__metadata__"` and negative tests for duplicate keys, bad offsets, truncation, overlap) + resumable checkpoint verified by Python, renders cleanly via `alien --render py`, and validates fused kernels via `ptxas`.
  - [x] Independent adversarial review passed.

### Milestone M5: Distributed Training (`dist.aln`: M5a DDP, M5b ZeRO-1 / FSDP / 1D TP) & Whole-Stack Showcase (**Landed**)
- **Deliverables**: `lib/ml/dist.aln`, `ext/ml/mock_libnccl.c`, `examples/ml/train_ddp_minigpt.aln`, `tests/ml/m5_dist_test.aln`
- **Hard Gate M5a (DDP)**:
  - [x] Real multi-process 2-rank and 4-rank DDP `MiniGPT` training over auth-token daemon TCP ring achieves **bit-identical weights across ranks** after every step and matches single-rank gradient-accumulated training within tolerance (including unequal valid tokens per rank, zero valid tokens edge case, unused parameters, and deliberately distinct per-rank data proving rank-invariant bucket order).
  - [x] Non-divisible ring sizes (`N < W`, `N % W != 0`), repeated identical collectives, unused barriers, preflight schedule mismatch, rank-drop timeout (clean `ERR_DIST_GROUP_ABORTED` with zero hangs), and `mock_libnccl.so` ABI test pass.
- **Hard Gate M5b (ZeRO-1, FSDP & 1D TP)**:
  - [x] Real multi-process 2-rank ZeRO-1 and FSDP (`fsdp-apply` with `:phase 'fwd`/`'bwd` re-all-gather VJP) match single-rank reference trajectories within tolerance, AND FSDP measurably reduces peak resident parameter memory vs replicated DDP!
  - [x] Real multi-process 2-rank 1D Tensor Parallel (`ColParallelLinear -> Activation -> RowParallelLinear` with post-allreduce bias + replicated cotangent gradients + sharded `clip-grad-norm`) matches single-rank reference; 2×2 DP×TP orthogonal process-group test passes.
  - [x] Whole-stack showcase runs distributed `MiniGPT` training -> pure AD -> fused Alien-S-GPU kernels -> `ptxas`-verified PTX SASS + final cross-milestone adversarial review + full Alien repo gate (`make test` + `alien-fmt --check` + zero core regressions) passed.

### Milestone M8: Full-Stack Verification

- **Formal models**: [`shape.aln`](../lib/ml/shape.aln) checks shape/index arithmetic; [`verify_num.aln`](../lib/ml/verify_num.aln) covers bit fields, little-endian packing, Philox counter arithmetic, and integer scaling; [`verify_pytree.aln`](../lib/ml/verify_pytree.aln) models ownership transitions and donation plans; [`verify_gpu.aln`](../lib/ml/verify_gpu.aln) models barrier depth, async-copy bookkeeping, and shared-memory bounds and bank indices. [`verify_fusion_laws.aln`](../lib/ml/verify_fusion_laws.aln) is a standalone exact-integer rewrite specification, not an importable tensor API or a proof that floating-point reassociation is safe.
- **Executable checks**: [`m8_formal_proofs_test.aln`](../tests/ml/m8_formal_proofs_test.aln) exercises the bank analyzer and C11 low-precision parity. [`m8_diff_verify_test.aln`](../tests/ml/m8_diff_verify_test.aln) checks simulated and C11 execution, optional PTX assembly, sampled fused/eager DAGs, selected exact rewrite pairs, and finite-difference gradients. [`m8_rt_hardening_test.aln`](../tests/ml/m8_rt_hardening_test.aln) exercises sanitizer builds, invalid inputs, and local distributed fault injection.
- **Evidence boundary**: Formal contracts describe the models and their stated preconditions. Runtime suites check the actual implementation on specific inputs. PTX assembly verifies that the generated code assembles, not that it runs on physical GPUs. See [reproduction commands](ML-GUIDE.md#m8-full-stack-verification).

### Milestone M14: Physical A100 Silicon & Genoa CPU Certification (`GAP-1..6`)

- **A100-80GB 60-cell Llama-3 inference (`bench/ml/results_a100_infer.json`, commit `0b7d1a09`)**: **53 Alien wins / 7 ties / 0 PyTorch wins** against PyTorch `2.17.0a0` `gpt-fast` (`torch.compile` + CUDA Graphs + Triton `3.8.0` + FlashAttn-2 + cuBLAS `13.5.1`; Decode **35/1/0**, Prefill **18/6/0**; `W8A16` **15/0/0**, `W4A16` **15/0/0**, `BF16` **13/2/0**, strict IEEE `FP32` **10/5/0**; **7/7** parity PASS, `active_handles == 0`). Covers `GAP-1` (W8A16/W4A16 tensor-core MMA GEMM + W4T GEMV), `GAP-2`/`GAP-2b` (native-BSHD `FLASH_ATTN_FWD`, stream-drained bounded cached cuBLASLt, 64-row CTA FP32 FlashAttention), and `GAP-3` (fused `ROPE_PAGED_KV_WRITE`, 128-bit BF16 GEMV, fused residual RMSNorm + SwiGLU).
- **192-vCPU AMD EPYC-Genoa scale CPU (`bench/ml/results_scale.json`, `GAP-4`/`GAP-4b`)**: **140 / 144 Alien wins (`97.2%`)** across Llama-3.2 `1B`/`3B` at `8T`/`16T` vs PyTorch oneDNN and `torch.compile`, with **100% clean sweeps** on `BF16`, `Q8_VNNI`, `Q4_G32`, and `B=4` continuous batching (4 remaining losses: `3B 8T q8_0` FP32-act TTFT where `Q8_VNNI` wins `2.18x`, and 3 `FP32` `B=1` decode cells within `2.5%-12.8%`).
- **4xA100-40GB PCIe multi-GPU & zero-copy DLPack CPU offload (`bench/ml/results_a100_multigpu.json`, `GAP-6`)**: Direct P2P IPC (`W=2`, `4 KB-256 KB`: `1.16x-1.36x` vs `symm_mem`) and Host-SHM DDIO (`W=4`, `4 KB-16 KB`: `1.15x-3.19x` vs `symm_mem`; `64 KB-256 KB` NCCL-only) beat NCCL across `4 KB-256 KB` BF16 AllReduce (`1.36x-8.59x`), while PyTorch holds a `<4%` edge on several large NCCL sizes (`11/18` cells; Alien leads 5, ties 2). `TP2`/`TP4` Llama-3 8B sweep `10/10` cells (`1.05x-3.70x`), 16-layer `DP4` FSDP matches PyTorch with full-math parity (`1.005x`), and zero-copy DLPack CPU offload wins `4/4` workloads (`1.07x-4.02x` vs matched/strongest PyTorch arms, `0` copies, `active_handles == 0`).
- **Single-GPU A100 training (`bench/ml/results_a100_train.json`)**: Optimization and BF16 parity remain in progress: PyTorch `torch.compile(mode="max-autotune-no-cudagraphs")` currently leads 4/8 cells (`gpt-f32` `0.94x`, `gpt-bf16` `0.87x`, `350m-b4` `0.89x`, `350m-b8` `0.85x`), and no single-GPU A100 training wins are claimed.
- **Regression suite (`./tests/ml/run_ml_tests.aln m14`)**: Exercises `m14_gap1_quant_mma_test`, `m14_gap2_prefill_bshd_cublaslt_test`, `m14_gap3_decode_gemv_fused_test`, `m14_gap4_cpu_bf16_prefill_test`, `m14_gap5_a100_train_parity_test`, `m14_gap6_multigpu_dlpack_test`, `m14_r62_wpack_release_test`, `m14_vit_parity_test`, `m14_oss_frameworks_parity_test`, `m14_oss_cpu_frameworks_parity_test`, `m14_w34_safety_safetensors_test`, `m14_w5_tbe_vec4_test`, and the GGUF `Q8_0`/`Q4_0` decode suites (`./tests/ml/run_ml_tests.aln cuda` and `multigpu` run the live physical single-GPU and multi-GPU silicon gates).

---

## 10. Post-M5 Status & Remaining Deferred Work

Landed since the M5 design baseline: certifying block-tile GPU DSL (`lib/ml/triton.aln` `deftile` + `mma.sync`), native `bf16`/`f16` Tensor Core compute (`cublasGemmEx`/`cuBLASLt` + W8A16/W4A16 MMA), CUDA Graph capture/replay, activation checkpointing (`lib/ml/cuda_checkpoint.aln`), and physical `sm_80` NVIDIA A100 single-GPU and 4-GPU inference/collective certification (Milestone M14 above).

Still deferred / in progress:
- Single-GPU A100 training optimization and BF16 parity against `torch.compile(mode="max-autotune-no-cudagraphs")` (`bench/ml/results_a100_train.json`).
- Hopper/Blackwell arch-specific PTX (`sm_90a` `wgmma`/TMA, `sm_100a` `tcgen05`/FP8/FP4), multi-node InfiniBand RDMA, and opt-in `:unsafe-ptx`.
- Optional core Alien `!ffi` / mutable-`shm` graduation hook.
