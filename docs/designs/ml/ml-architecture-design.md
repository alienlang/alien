# Alien-ML: Full-Stack Machine Learning Extension (`ml`)

Status: **Design v3.1 (Converged: Unanimous APPROVE from Opus, Codex, Neon; Milestones M0-M14 Landed on `main`)**
Scope: **Opt-in Extension** ([`lib/ml/`](../../../lib/ml/), [`ext/ml/`](../../../ext/ml/), [`tests/ml/`](../../../tests/ml/), `examples/ml/`)
Core Alien Impact: **Zero bytes added to core compiler (`src/xa_*.aln`), embedded stdlib, or default static ELF64 binaries**

---

## 1. Vision, Honest Scope & Core Invariants

Alien-ML spans distributed training, model authoring, pure reverse-mode autodiff, static graph capture/fusion, and SIMT GPU kernel codegen in one S-expression language:

1. **Pure-by-default DAG construction:** Tensor ops build immutable graphs (`--caps none`); one effectful boundary (`ml-run!`) executes and realizes outputs.
2. **Uniform AST & readable rendering:** Model code, graph transforms, and GPU kernels share one AST with `--render py` / `--render rs` support.
3. **Alien-S-GPU dialect:** Structured SSA GPU-IR lowering to NVIDIA PTX (checked by `ptxas` + `ptx_interp.aln`, executed via `libcuda.so.1`), deterministic race-detecting CPU SIMT simulator (`simt_sim.aln`), and compiled C11 CPU backend (`cpu_emit.aln`).
4. **Honest hardware certification boundary:** `ptxas`, `ptx_interp`, and `mock_libcuda` certify syntax/semantics on CPU hosts; physical `sm_80+` / `sm_90a` / `sm_100` silicon runs are gated separately.

### 1.1 Opt-in Extension & Dependency Policy

- **Zero core bloat:** All Alien modules live under `lib/ml/*.aln` (`(import ml.tensor)` -> [`lib/ml/tensor.aln`](../../../lib/ml/tensor.aln)); zero `src/` edits.
- **Permitted extension dependencies:** C11 compiler (`-lm -ldl -pthread`) for `alien-ml-rt` / CPU kernels; runtime `dlopen` of `libcuda.so.1`, `libcublas.so.{13,12}`, `libnccl.so.2` (zero compile-time SDK dependency); NVIDIA `ptxas`/`nvdisasm`; Python/PyTorch/mpmath strictly for offline test fixture generation. Missing optional tools print `[SKIP]`.

### 1.2 Live CUDA Execution (M6)

- `(rt/rt-start rt-bin "cuda")` selects `ALIEN_ML_DEVICE_ID` (default `0`); `(rt/rt-start-device rt-bin "cuda" id)` selects explicitly; `(rt/rt-info sess)` returns `(ok . fields)` (`backend`, `device_id`, `sm_arch`, `cublas_calls`). See [GPU runbook](../../ml.md#turnkey-nvidia-gpu-runbook-sm_80).

### 1.3 AlienTrain-GPU Dual-Arch BF16 (`sm_80`/`sm_90a`) & Native Hopper FP8 (`E4M3`/`E5M2`)

See [`docs/designs/ml/alien-train-gpu-design.md`](alien-train-gpu-design.md) (`77/77` Lean 4 proofs via `make verify-train`, `102/102` zero-spill PTX builds across `60` kernels) and [`docs/ml.md`](../../ml.md#alientrain-gpu-dual-arch-h100-sm_90a--a100-sm_80-training-lora--grpo).

- **H100 Native FP8 ([`results_h100_fp8.json`](../../../bench/ml/train/results_h100_fp8.json)):** `5/5 #1` vs PyTorch + torchao Float8 + `torch.compile` (**1.104x-1.222x** throughput, **1.08x-1.26x** less VRAM than allocated, **1.27x-1.80x** less than reserved).
- **H100 & A100 BF16 ([`results_h100.json`](../../../bench/ml/train/results_h100.json), [`results.json`](../../../bench/ml/train/results.json)):** `5/5 #1` on H100 (**1.019x-1.114x**) and `5/5 #1` on A100 (**1.006x-1.089x**), beating PyTorch allocated (`1.08x-1.38x` less) and reserved (`1.12x-1.82x` less) VRAM across all workloads (measured on `driver_delta_gib`).

## 2. Architecture Overview

- **Tier 4 (`lib/ml/dist.aln`):** Orthogonal `DP x TP` process groups, effect-ordered collectives, DDP (global valid-token scaling), ZeRO-1, FSDP (`fsdp-apply` with re-all-gather VJP), 1D TP (`Col/RowParallelLinear` with post-allreduce bias), over daemon TCP ring, `libnccl.so.2`, or pure `!actors`.
- **Tier 3 (`nn.aln`, `optim.aln`, `ckpt.aln`):** Canonical PyTrees, pure layers, SGD/AdamW, strict `.safetensors` & resumable checkpoints.
- **Tier 2 (`shape.aln`, `tensor.aln`, `ops.aln`, `autograd.aln`, `graph.aln`, `fuse.aln`):** 120-bit node-ID lazy strided tensors, `TagLeaf` higher-order reverse-mode AD, static capture & sound kernel fusion, compiled CUDA-Graph RecSys/Transformer plans.
- **Tier 1 (`ext/ml/alien_ml_rt.c`, `alien_ml_rt_lib.c`, `lib/ml/runtime*.aln`):** User-owned `0700` flock-guarded local worker (`0600` `AF_UNIX` + blob plane) and in-process FFI library (`libalien_ml_rt.so`).
- **Tier 0 (`gpu_ir`, `gpu_fe`, `gpu_verify`, `ptx_emit`, `ptx_interp`, `simt_sim`, `cpu_emit`):** Verified Alien-S-GPU kernel DSL with three backends.
- **Substrate (`num`, `math_pure`, `bin_codec`, `philox`):** Acyclic pure numeric layer (`--caps none`).

## 3. Milestone M0: Pure Numeric Substrate (`num`, `math_pure`, `bin_codec`, `philox`)

- **Integer limbs & single-rounded `f32-fma` ([`lib/ml/num.aln`](../../../lib/ml/num.aln)):** Wrapping `u32`/`i32`/`u64`/`i64` via 16-bit limb `32x32->64` mul (staying inside 61-bit fixnums); `f32-round` via 1-element `f32-vec`; Boldo-Melquiond round-to-odd `f32-fma` (`two-sum(a*b, c)` in `f64` -> step even LSB by 1 ULP toward `sign(e)` -> `f32-round`, matching C `fmaf` bit-for-bit).
- **Pure software libm ([`lib/ml/math_pure.aln`](../../../lib/ml/math_pure.aln)):** `--caps none` `exp2`/`exp`/`log2`/`log`/`sigmoid` (`<= 0.51 ULP`), `tanh` (`<= 0.54 ULP`), `erf` (`<= 0.84 ULP`), `sin`/`cos` (`<= 0.77 ULP`, Cody-Waite + Payne-Hanek), `pow` (double-double `log`), `rsqrt` (`<= 1 ULP`), `silu`/`gelu-tanh` (`<= 1.5 ULP`), `gelu-exact` (`<= 7 ULP`), validated against 50-digit `decimal`/`mpmath` fixtures.
- **IEEE-754 codec ([`lib/ml/bin_codec.aln`](../../../lib/ml/bin_codec.aln)) & PRNG ([`lib/ml/gpu_mods/philox.aln`](../../../lib/ml/gpu_mods/philox.aln)):** Exact LE `f32`/`f64`/`f16`/`bf16` with canonical quiet NaNs (`0x7fc00000`/`0x7e00`/`0x7fc0`); 16-bit-limb Philox-4x32-10 (`0xD2511F53`/`0xCD9E8D57`, `0x9E3779B9`/`0xBB67AE85`) with safe Box-Muller.
- **Cross-backend numeric contract:** Storage dtypes `f32` /`f64`/`bf16`/`f16`/`i32`/`i64`/`u8`/`bool`. Explicit `.rn` PTX rounding, `-ffp-contract=off -fno-fast-math` C11, `CUBLAS_PEDANTIC_MATH` default, NaN-propagating `max.NaN.f32` /`min.NaN.f32`, separate `*-approx` GPU intrinsics (`<= 2 ULP`). Four distinct gates: emitter faithfulness (`ptx_interp == simt_sim`), single-op `f64` oracle, multi-step `f32` PyTorch trajectory parity,
  and physical silicon conformance.

## 4. Tier 0: Alien-S-GPU Dialect, Verifier & Three Backends

- **Closed memory-safe kernel DSL:** Plain S-expressions (zero `ptx-raw` in v1); scalars `f32`/`f64`/`i32`/`u32`/`i64`/`u64`/`bool` (storage `f16`/`bf16`); global slices `(slice T global [mut])` passed as `(ptr u64, len i64)` with strict non-overlap unless `:alias ((ro mut) ...)` (restricted to same-index RMW, non-uniform); block `.shared` `:smem`.
- **Portable arithmetic & checked faults:** Two's-complement wrapping `+`/`-`/`*`/`neg`/`abs`; checked `/`, `%`, `div-ceil`, OOB `at`/`put!`/`atomic-add`, and float-to-int saturation set `_err_flag` atomically without PTX `trap;` so all lanes reach barriers cleanly (`simt_sim` caps block steps at `10^6`). Full-warp `warp-shfl-down`/`xor` use mask `0xffffffff` and clamp `0x1f` (`block_size % 32 == 0`).
- **Structured GPU-IR & verifier (`gpu_ir.aln`, `gpu_verify.aln`):** Uniform/divergent control regions (`seq`, `if-*`, `while-*`); static rejection of divergent `sync-threads`/`warp-shfl-*`, `i32` global indices, RO writes, `SMEM > 49,152 B`, `block > 1024`, `bz > 64`.
- **Three backends:**
  1. `ptx_emit.aln` + `ptx_interp.aln`: `.version 7.0` (`sm_80`) / `7.8` (`sm_90`), tested on CUDA 12.0 & 13.3 `ptxas`/`nvdisasm`, gated by `ptx_interp(ptx_emit(ir)) == simt_sim(ir)`.
  2. `simt_sim.aln`: Per-element barrier-epoch tracker catching RAW/WAR/WAW & uninitialized reads on `.shared` and global memory.
  3. `cpu_emit.aln`: Structured uniform-region work-item coalescing splitting at barriers/shuffles, L1 stack scalar expansion `T _vK[BDIM]`, C11 `_Atomic uint32_t` CAS for `f32` atomics, fixed pthread pool over grid blocks (`-Werror`, ASan/UBSan).

## 5. Tier 1: Host-Device Runtime Bridge (`ext/ml/alien_ml_rt.c` + `runtime.aln`)

- **Trust & lifecycle:** Same-UID `0600` `AF_UNIX` socket inside `0700` `flock`-locked `/dev/shm/.alien-ml-<uid>-*` dir; `proc-spawn` (no shell), `PR_SET_PDEATHSIG` + `getppid()` race check; `0600` blobs; hardcoded C11 compiler argv into SHA-256-keyed `0700` cache; `dlopen` primary CUDA context (`cuDevicePrimaryCtxRetain`), cuBLAS, NCCL (`ALIEN_ML_ALLOW_MOCK=1` only for mock libs).

### 5.2 Complete Frozen V1 Wire Protocol (ASCII-Line Control + Private Blob Data Plane)

Single-line ASCII frames (`<= 8 MiB`): `V1 <req-id> <verb> <args...>\n` -> `OK <req-id> <payload...>\n` or `ERR <req-id> <op-idx> <code> <msg>\n`.

- **Session, blobs & batches:** `PING`, `EPOCH_PUSH`/`POP`, `FREE`, `SYNC`, `BLOB_ALLOC`/`ACK`, `UPLOAD`, `DOWNLOAD`, `CKPT_SAVE`/`LOAD` (`.safetensors`), `BATCH_RUN <blob-id>` (strided descriptors + donations).
- **Compute & kernels:** `COPY_STRIDED`, `GEMM`, `BMM`, `BMM_EX` (`ml.runtime_ffi/rtf-bmm-ex`), `EW_{UNARY,BINARY,TERNARY}`, reductions, `GATHER`, `SCATTER_ADD`; `KERNEL_LOAD` (with PTX `DYN_SMEM=<bytes>`) & `KERNEL_LAUNCH` (`smem=<bytes>`).
- **In-process sync I/O & `i32` TBE CSR:**
  - `alien_ml_ffi_plan_sync_io` ([`ext/ml/alien_ml_rt_lib.c`](../../../ext/ml/alien_ml_rt_lib.c), [`m13_cr14_smem_syncio_test.aln`](../../../tests/ml/recsys_perf/host_io/m13_cr14_smem_syncio_test.aln)).
  - Native `i32`/`i64` TBE CSR across [`rt_cuda_plan_ops.h`](../../../ext/ml/rt_cuda_plan_ops.h), [`rt_cuda_tbe_fast.h`](../../../ext/ml/rt_cuda_tbe_fast.h), [`rt_tbe_ops.h`](../../../ext/ml/rt_tbe_ops.h), and [`runtime_bulk.aln`](../../../lib/ml/runtime_bulk.aln) ([`m13_cr15_tbe_i32_lt_nostall_test.aln`](../../../tests/ml/recsys_perf/embedding_tables/m13_cr15_tbe_i32_lt_nostall_test.aln)).
- **Distributed & NCCL comm stream ([`ext/ml/rt_nccl_p2p.h`](../../../ext/ml/rt_nccl_p2p.h)):** `DIST_{INIT,ALLREDUCE,ALLGATHER,REDUCESCATTER,BROADCAST,BARRIER}`; `DIST_COMM_STREAM_INIT`, `DIST_{ALLTOALL,ALLREDUCE}_ASYNC` (`f32|native|bf16`, event slots `0..7`), `DIST_COMM_WAIT` (GPU-side wait), `DIST_COMM_SYNC` (bounded timeout).
- **Bulk transfers, SHM `0x03`, & async fused lanes (CR9):**
  - `MLB1` binary frames (`UPLOAD_MULTI*`, `DOWNLOAD_MULTI*`, `UlBuf` pinned arenas), SHM frame `0x03` ([`ext/ml/rt_shm.h`](../../../ext/ml/rt_shm.h)), and [`lib/ml/serve_mods/serve_gpu.aln`](../../../lib/ml/serve_mods/serve_gpu.aln) / [`lib/ml/serve_mods/serve_gpu_pack.aln`](../../../lib/ml/serve_mods/serve_gpu_pack.aln).
  - Non-blocking `PLAN_RUN ... ASYNC`, `CGRAPH_RUN`, `UL_RUN_DL sync|pipe|drain` ([`ext/ml/rt_plan.h`](../../../ext/ml/rt_plan.h), [`ext/ml/rt_bulk_io.h`](../../../ext/ml/rt_bulk_io.h), [`m13_cr9_async_plan_tbeio_test.aln`](../../../tests/ml/recsys_perf/embedding_tables/m13_cr9_async_plan_tbeio_test.aln), [`bench_cr9_async_plan_tbeio.aln`](../../../bench/ml/cr/bench_cr9_async_plan_tbeio.aln)).
- **Fused Transformer, Optimizer, ViT & GEMM packs (`sm_80+`, graph-capturable):**
  - FlashAttention-2 ([`ext/ml/rt_cuda_flash_attn.h`](../../../ext/ml/rt_cuda_flash_attn.h)): `FLASH_ATTN_{FWD,IEEE_FWD,IEEE_BWD,TRAIN_FWD,TRAIN_BWD}` (BHSD & native BSHD, `D in {64, 128}`).
  - Span optimizer & row-sparse embedding ([`ext/ml/rt_cuda_optim.h`](../../../ext/ml/rt_cuda_optim.h)): `OPTIM_TRAIN_SPANS_{NEW,PACK,FREE}`, `OPTIM_TRAIN_SPAN_{SUMSQ,ADAMW}`, `OPTIM_TRAIN_EMBED_{BWD,SUMSQ}`, `OPTIM_TRAIN_SPLITK_REDUCE`.
  - ViT-B/16 pack ([`ext/ml/rt_cuda_vit_fused.h`](../../../ext/ml/rt_cuda_vit_fused.h)): `VIT_{PREPARE,PATCHIFY,LN,ATTN_FWD,ATTN_BWD,LN_BWD,COLSUM,EMBED_BWD,TRANSPOSE,ADAMW,BIAS_GELU,DGELU_BGRAD,GEMM}`.
  - cuBLASLt & static weights (`rt_cuda_skinny_gemm.h`, `rt_cublaslt*.h`, `rt_cublas.h`, [`cuda_cublaslt.aln`](../../../lib/ml/cuda_ops_mods/cuda_cublaslt.aln)): `LT_GEMM`/`LT_GEMM_ACC`/`bgradb`/`drelu_bgrad`, `ALIEN_ML_FUSED_SILU_GEMM`, `ALIEN_ML_LT_TUNE_*`, `ALIEN_ML_LT_COLD_BUCKETS`, `ALIEN_ML_GEMM_FP32_REDUCTION`.
  - Zero-stall symbolic GEMM ([`rt_cuda_gemm_sym.h`](../../../ext/ml/rt_cuda_gemm_sym.h), [`cuda_gemm_sym.aln`](../../../lib/ml/cuda_ops_mods/cuda_gemm_sym.aln), [`emit_ml_ptx.aln`](../../../ext/ml/kernels/emit_ml_ptx.aln)): `ALIEN_ML_SYM_GEMM`, `ALIEN_ML_LT_NO_STALL_CACHE`; verified by `m13_cr10_plan_lt_gemm_test.aln` & `m13_cr11_sym_gemm_test.aln` (`bench/ml/cr/bench_cr{9,10,11}_*.aln`).
  - Compiled plan fusion ([`plan_lt_fuse.aln`](../../../lib/ml/plan_mods/plan_lt_fuse.aln), [`plan_dcn_fuse.aln`](../../../lib/ml/plan_mods/plan_dcn_fuse.aln), [`exec_rt.aln`](../../../lib/ml/exec_rt.aln)) and TensorCore DCN-V2 (`lib/ml/cuda_rank_mods/cuda_dcn_tc_{wide,dyn,bwd,gemm}.aln`), verified by `tests/ml/recsys_perf/dcn_dlrm/m13_cr{13,14,15,16,19}_dcn*.aln`.
- **Ownership, epochs & failure:** Generation-tagged `(session, slot, gen)` handles; `with-ml-epoch` RAII; whole-graph `:donate` last-use liveness bumping `gen` (`ERR_STALE_HANDLE`); post-donation or async CUDA error poisons the session (`ERR_SESSION_POISONED`).

## 6. Tier 2: Pure Tensor Graph, Autodiff & Compiler Fusion

- **Pure lazy `Tensor` (`shape.aln`, `tensor.aln`, `ops.aln`):** Immutable 120-bit node ID `(id-lo, id-hi)` in `[0, 2^60 - 1]`, dtype, shape, element strides; read-only zero-copy views (`reshape`, `transpose`, `permute`, `slice`, `expand`); contract-verified `shape.aln`.
- **Reverse-mode AD (`autograd.aln`):** `value-and-grad[-tagged]` wraps parameter leaves in `TagLeaf(primal, canonical-path, trace-tag)` with `leaf-id = hash120("leaf", trace-tag, path, primal.id)` -- cleanly handling equal-valued distinct leaves, tied weights, nested perturbation confusion, sibling traces, and higher-order `grad(grad(f))`. Shallow-checked 120-bit interior interning; `Collective` nodes excluded from CSE/pruning;
  deterministic `O(V + E)` backward pass.

### 6.3 Static Graph Capture & Sound Kernel Fusion (`graph.aln`, `fuse.aln`)

- **Capture & sound rewrites:** `ml-capture` / `ml-compile-plan` reject unregistered realized captures and symbolic `if` (use `ops/t-where`). IEEE-sound CSE/algebraic rewrites preserve `-0.0`, `NaN`, and all `Collective` token barriers.
- **Fusion rules:** (1) maximal pointwise + broadcast chains, (2) 1-/2-pass innermost-row reductions (`RMSNorm`/`LayerNorm`/`Softmax`/`CrossEntropy`) for arbitrary width, (3) GEMM/cuBLASLt epilogue boundary, (4) strict collective barrier.
- **Pure-`.aln` CUDA RecSys & sequence kernel suite (`--caps none`, zero stack/spill, `719` fail-closed guards):**
  - Vectorized DAG & 128-bit 16-bit sequence ops: `lib/ml/{cuda_fuse_vec,plan_recsys_wire,cuda_split_row_vec8,cuda_ln_warp,cuda_ln_bwd_warp}.aln`, verified by `tests/ml/recsys_perf/m13_cr12_plan_wire_test.aln` and `tests/ml/recsys_perf/sequence/m13_cr{15_seq_vec8_wire,16_seq_vec8_sweep,17_seq_sweep2}_test.aln`.
  - Fused MTML MMoE, guarded optimizer & DLRM infer/train: `lib/ml/{cuda_mmoe_fused,mixed_precision,cuda_optim_guard_fused,optim_guard,cuda_dlrm_fused,cuda_dlrm_train_fused,cuda_dlrm_train_kernels}.aln`, verified by `m13_cr{13_mmoe_fused,14_optim_guard_fused,14_dlrm_fused,15_dlrm_train_fused,17_dlrm_train_sweep}_test.aln`.
  - Jagged BMM/HSTU, prefix-cached Flash-HSTU, 2-tier DRAM/HBM embedding cache & sharded 4-GPU engines: `lib/ml/{plan_jagged_wire,cuda_jagged_plan,cuda_jagged_hstu_attn,cuda_hstu_prefix_cache,recsys_emb_cache,recsys_sharded_4gpu,recsys_sharded_hstu_4gpu}.aln`, verified by `m13_cr{16_jagged_plan,17_jagged_hstu_perf,19_hstu_prefix,19_emb_cache,16_sharded_upgrade}_test.aln`.
  - **A100 RecSys benchmark ([`results_a100_recsys.json`](../../../bench/ml/results/results_a100_recsys.json), 43 cells):** **39 wins, 4 timing ties, 0 PyTorch wins** (up to **13.37x**; `43/43` live parity PASS): DLRM **1.23x-2.97x**, DCN-V2 **1.08x-1.27x**, MMoE **1.04x-1.13x**, Jagged HSTU **1.04x-1.24x**, Sparse MoE v2 **1.23x-1.35x**, 16-bit sequence ops up to **1.50x** (`ALLOC ZERO_ONCE` removes 3.64% colsum memset overhead).

## 7. Tier 3: Model Development Layer (`nn`, `optim`, `ckpt`)

- **Canonical PyTrees ([`lib/ml/autograd.aln`](../../../lib/ml/autograd.aln), [`lib/ml/plan_mods/pytree_uniq.aln`](../../../lib/ml/plan_mods/pytree_uniq.aln)):** Lexicographic traversal (`tree-map`, `tree-map-with-path`, `tree-map2`, `tree-fold`, `tree-leaves`, `tree-count-params`).
- **Layers & optimizers ([`lib/ml/nn.aln`](../../../lib/ml/nn.aln), [`lib/ml/optim.aln`](../../../lib/ml/optim.aln)):** Pure `Linear`, `Embedding`, `RMSNorm`, `LayerNorm`, `SwiGLU`, `RoPE`, `CausalSDPA`/`MultiHeadAttention`; `SGD`, `AdamW`, cosine warmup, distributed-aware `clip-grad-norm`; realized via `(xrt/ml-run! sess outputs donated)`.
- **Strict checkpointing ([`lib/ml/train_mods/ckpt.aln`](../../../lib/ml/train_mods/ckpt.aln)):** Duplicate-key-rejecting `.safetensors` parser (`<= 64 MiB` header, `fsync` + atomic `rename`); resumable `ckpt-<step>/` (`weights.safetensors`, `optim.safetensors`, `meta.json`, `latest.manifest`).

## 8. Tier 4: Distributed Training (`lib/ml/dist.aln`)

- **Effect-ordered API (`ml.dist`):** `dist-init!`, `dist-barrier!`, `dist-all-reduce!`, `dist-all-gather!` (axis 0), `dist-reduce-scatter!`, `dist-broadcast!`, `dist-destroy!`. Explicit causal `dist-token`, `:phase`, `(pg-id, seq-num)`, and preflight schedule-digest agreement across 3 transports (`nccl`, `daemon-tcp`, `alien-actors`) with exact non-divisible chunking and fail-closed `ERR_DIST_GROUP_ABORTED`.
- **Blackwell FA4 & CP4 8-GPU training:**
  - `ALIEN_ML_FA4_CG2` ([`rt_cuda_flash_fa4_cg2_sm100.h`](../../../ext/ml/rt_cuda_flash_fa4_cg2_sm100.h), `tcgen05.mma.cta_group::2`, BF16 & E4M3 FP8 `D=128`, 0 stack/spill) and `ALIEN_ML_FA4_BWD` ([`rt_cuda_flash_fa4_sm100.h`](../../../ext/ml/rt_cuda_flash_fa4_sm100.h), 320-thread SS-dK 5-MMA); bypassed cleanly under `SET_DETERMINISTIC 1`.
  - CP4 budgeted activation retention, 2-phase cross-rank consensus (`seq=4999`/`4998`), unconditional quiescence gate, and LIFO rollback ([`cp_train_8gpu.aln`](../../../lib/ml/train_mods/cp_train_8gpu.aln), `ring_attn_8gpu.aln`); overlapped async all-reduce via `nccl_pg_mask` and pipelined `ALIEN_ML_DIST_ONESHOT_BATCH_WAIT`.
- **Parallelism strategies:** DDP (lexicographic buckets, global valid-token scaling), ZeRO-1 (sharded optimizer), FSDP (`fsdp-apply` with `:phase 'fwd`/`'bwd` re-all-gather VJP reducing peak VRAM), and 1D TP (`col/row-parallel-linear` with post-allreduce bias + orthogonal `DP x TP`).

## 9. Phased Milestones & Hard Progression Gates

All core milestones M0 through M14 have landed on `main` with hard functional, numerical, `ptxas`, ASan/UBSan, and 3-LLM adversarial gates:

- **M0-M5 (Foundation through Distributed Showcase):**
  - M0 (`num`/`math_pure`/`bin_codec`/`philox`, [`run_ml_tests.aln`](../../../tests/ml/run_ml_tests.aln), [`m0_num_test.aln`](../../../tests/ml/core/m0_num_test.aln)); M1a/M1b (7 reference kernels, `simt_sim`, `ptx_emit`/`ptx_interp`, CUDA 12/13 `ptxas` 0-spill, [`m1a_gpu_sim_test.aln`](../../../tests/ml/gpu/m1a_gpu_sim_test.aln), [`m1b_ptx_test.aln`](../../../tests/ml/gpu/m1b_ptx_test.aln)).
  - M2a/M2b (`alien-ml-rt` ASan/UBSan, `cpu_emit`, `mock_libcuda`, strided tensors, [`m2a_rt_test.aln`](../../../tests/ml/core/m2a_rt_test.aln), [`m2b_tensor_ops_test.aln`](../../../tests/ml/core/m2b_tensor_ops_test.aln)); M3a/M3b (`autograd` gradcheck + `graph`/`fuse`, [`m3a_autograd_test.aln`](../../../tests/ml/core/m3a_autograd_test.aln), [`m3b_fuse_test.aln`](../../../tests/ml/core/m3b_fuse_test.aln)).
  - M4 (`MiniGPT` 5-step `f32` PyTorch parity, [`m4_model_train_test.aln`](../../../tests/ml/llm/m4_model_train_test.aln)); M5 (2/4-rank DDP, ZeRO-1, FSDP, 1D TP, [`mock_libnccl_dso.aln`](../../../ext/ml/rt_aln/ffi/mock_libnccl_dso.aln), [`m5_dist_test.aln`](../../../tests/ml/core/m5_dist_test.aln)).
- **M8 (Formal Verification):** Pure contract models [`shape.aln`](../../../lib/ml/shape.aln) and `verify_{num,pytree,gpu,fusion_laws}.aln`, backed by [`m8_formal_proofs_test.aln`](../../../tests/ml/core/m8_formal_proofs_test.aln) and `m8_{diff_verify,rt_hardening}_test.aln`.
- **M14 (Physical A100/H100 Silicon, Genoa CPU & Pure-`.aln` RecSys Engines):**
  - A100-80GB Llama-3 inference ([`results_a100_infer.json`](../../../bench/ml/results/results_a100_infer.json)): **60/60 wins** vs PyTorch across BF16/W8A16/W4A16/FP32 (`7/7` parity PASS, `0` leaked handles).
  - A100-80GB cross-framework inference ([`results_a100_oss_frameworks.json`](../../../bench/ml/results_a100_oss_frameworks.json)): **111/111 wins** (**1.034x-5.586x**): JAX **1.171x** (30/30), ONNX Runtime **1.202x** (21/21), `llama.cpp` **2.064x** (45/45), vLLM **1.548x** (15/15).
  - 192-vCPU Genoa CPU ([`results_scale.json`](../../../bench/ml/results/results_scale.json)): **114/120** matched-precision wins; 4xA100 PCIe multi-GPU ([`results_a100_multigpu.json`](../../../bench/ml/results/results_a100_multigpu.json)); A100-80GB LLM training ([`results_a100_train.json`](../../../bench/ml/results_archive/results_a100_train.json)): **8/8 wins** (**1.053x-1.262x**).
  - Pure-`.aln` PTX RecSys engines (`--caps none`, 0 stack/spill, `719` guards):
    - Routing/tabular/multi-task: Sparse MoE (`cuda_moe_{route_fused,gateup,v2,v2_tc,v2_f32}.aln`), Oblivious Trees (`cuda_node_{tree,flash}.aln`), PLE (`cuda_ple*.aln`), Wukong-FM (`cuda_wukong_fm_fused.aln`), MMoE/PLE (`cuda_mmoe_ple_{fused,packed}.aln`), Auto-Lower (`recsys_auto_{lower,graph,exec}.aln`).
    - Hopper `sm_90a`, graph pool & quantized serving: WGMMA/SW128/mbarrier (`cuda_recsys_sm90a*.aln`, `cuda_hstu_sm90a.aln`, `bench_h100_recsys.aln`), Dynamic Graph Pool (`graph_bucket.aln`, `cuda_graph_pool.aln`), Quantized TBE/MLP/DLRM/DCN (`cuda_{tbe,dcn}_quant.aln`, `cuda_quant_mlp.aln`, `recsys_quant_serve.aln`).
    - Ranking, overlap & trainer: Listwise/LambdaRank (`cuda_listwise_rank_loss.aln`), InfoNCE (`cuda_retrieval_infonce.aln`), Multi-GPU Overlap & E2E Trainer/Serve Pool (`recsys_{overlap_sched,sharded_overlap,metrics,dataloader,trainer,serve_pool}.aln`).

## 10. Post-M5 Status, Pure-OSS Inference Engines & Remaining Work

- **Landed since M5:** Certifying block-tile DSL ([`lib/ml/triton.aln`](../../../lib/ml/triton.aln) `deftile` + `mma.sync`), BF16/FP16/FP8 Tensor Core stack, Hopper `sm_90a` WGMMA+TMA, Blackwell `sm_100`/`sm_103` `tcgen05` FA4 + `multimem`:
  - **[`AlienServe`](../../ml/ml-serve.md) ([`ext/ml/serve/`](../../../ext/ml/serve/), [`bench/ml/serve/`](../../../bench/ml/serve/)):** `3.5 MiB` zero-Python binary (`108/108` 0-spill kernels on `sm_80`/`sm_90a`, **1.01x-2.35x** vs vLLM/SGLang).
  - **[`AlienEmbed`](../../ml/ml-embed.md) ([`ext/ml/embed/`](../../../ext/ml/embed/), [`results.json`](../../../bench/ml/embed/results.json)):** Zero-Python embedding server (`32/32` 0-spill kernels, ACR HTTP/1.1, parallel BPE).
  - **[`AlienFSM`](../../ml/ml-fsm.md) ([`ext/ml/fsm/`](../../../ext/ml/fsm/), [`results.json`](../../../bench/ml/fsm/results.json), [`bench/verify/fsm/`](../../../bench/verify/fsm/)):** Lean-verified (`0 sorry`, `make verify-fsm`) `VocabTrie` constrained decoding (`1.74-1.80 us` mask fill).
- **Remaining / Active WIP:** `AlienServe` secondary Pillar 2/3/4 rows (`Llama-3.1` FSM `B=16`, MultiTurn TTFT, n-gram spec `code_edit`); multi-node InfiniBand RDMA & opt-in `:unsafe-ptx`; optional core `!ffi`/`shm` graduation hook.
