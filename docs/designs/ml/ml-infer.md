# ML-INFER (M9): Alien-ML Full-Stack Inference, Formally Verified PagedAttention, Quantized Decode, and Closed-Loop Online RLVR

- **Status**: Approved v2.2 (unanimous 3/3 APPROVE; 0 CRITICAL, 0 HIGH). Acceptance criteria describe the design, not release status.
- **Implemented surface**: `PATH="$PWD/build:$PATH" ./tests/ml/run_ml_tests.aln m9` (repo root) runs the landed RecSys, paging/proofs, quantization, sampling/speculative decoding, Round 4 and Round 5 regressions, serving, and closed-loop RLVR suites plus the `train_dlrm.aln` and `rlvr_loop_demo.aln` examples.
  - The paging/proof suite checks 35 theorems (18 in `verify_paged_kv.aln`, 17 in `verify_infer.aln`) natively and with real Lean 4.
  - The standalone `verify` JSON certificate covers **10 pure formal ML modules** (`209` extracted Lean 4 `0 sorry` theorems: the five M8 modules, `verify_paged_kv.aln`, `verify_infer.aln`, `verify_mem_plan.aln`, `verify_checkpoint.aln`, `verify_tbe_hstu.aln`), plus `391` hand-modeled theorems in `bench/verify/ml/*.lean` (**600 total, `0 sorry`**).
  - **80 built-in PTX modules / 372 0-spill kernels** verified by `tools/scripts/ptx/audit-all-ptx-sass.aln`. `bench/ml/standalone/bench_infer.aln` is the measured benchmark.
- **Target Repo**: `alienlang/alien` (strictly scoped to `lib/ml/`, `ext/ml/`, `tests/ml/`, `examples/ml/`, `bench/ml/`, `docs/`)
- **Prerequisites (Already Landed on `origin/main`)**:
  - `M0-M7` + Perf R1 (`8054a4b`..`fbf19d8`: numeric/shape substrate, Alien-S-GPU / PTX 7.x / SIMT race sim, C11/CUDA/cuBLAS/NCCL runtime `ext/ml/alien_ml_rt.c` with AVX-512F microkernels up to 233 GF/s, inline RPC, `DT_U8`; reverse-mode AD, fusion, `hf_gpt2.aln`, `hf_llama.aln`, `bpe.aln`, `lora.aln`, `pytree_uniq.aln`, `defkernel.aln`, `triton.aln` `deftile` tile GPU DSL).
  - `M8` verifiability (`a503793`, 123 Lean 4 `0 sorry` theorems, 1,066 VCs, 811 kernel certs, turnkey JSON proof certificate). Stdlib: `lib/acr_http.aln` (HTTP/1.1 + chunked SSE `acr-http-stream-start/chunk/end`), `lib/http/sse.aln` (WHATWG SSE + OpenAI stream parser), `lib/sjson.aln`, `lib/ml/gpu_mods/philox.aln` (counter RNG).

## 1. Executive Summary & Core Thesis

**Alien-ML M9 (`ml.infer`)** replaces the usual Python control plane + C++/CUDA kernels (`vLLM`/`FlashInfer`) + traced GPU compilers (`Triton`/`torch.compile`) + external weight shuttling (`Ray`/gRPC) with **one compiled, pure-by-default, formally verifiable native binary**:

1. **Native Alien-trained full-stack synergy**:
   - **Zero-serialization live train <-> serve**: trainer (`autograd`/`optim`/`lora`) and `infer_engine` share immutable root-epoch-pinned handles (`SlotId`) in `RtSession` via generation-stamped `WeightSnapshot`/`AdapterSnapshot` (no `.safetensors` round trip or HTTP/NCCL weight sync; Section 3.5.1).
   - **Multi-tenant zero-copy LoRA hot-swap**: distinct `(adapter_id, adapter_version)` overlays on one base model; atomic publish, deferred retirement once requests drain.
   - **Closed-loop online RLVR / GRPO in one process** (Section 3.6), sharing prompt KV across $G$ completions via `pager-fork-seq`.
   - **Formal verifiability**: 35 Lean 4 `0 sorry` theorems (Section 3.2) in `./tests/ml/run_ml_tests.aln verify`, plus C11 invariant checks, differential tests, and ASan/UBSan/TSan fuzzing.
2. **HuggingFace `.safetensors` drop-in** via `hf_gpt2.aln`, `hf_llama.aln`, `ckpt.aln`, `bpe.aln` and a normalization layer (Section 3.5.2; plural `eos_token_ids`). Zero Python, zero `pickle`.

### Explicit Scope Boundaries & Non-Goals for M9

- **No core compiler/VM changes**: strictly ML-scoped paths (above). Every `lib/ml/` module has `0 !dyn`, docstrings on every `def`/`def-`, zero em dashes, and passes `./build/alien-fmt --check`.
- **Execution backend scoping (updated post-M9 for M14 / GAP-1..6)**:
  - CPU verbs (`EPOCH_KEEP`, `QUANT_PACK_*`, `QGEMM`, `KV_POOL_ALLOC`, `KV_POOL_APPLY`, `PAGED_ATTN`) run natively (`RtPool` + AVX-512 BF16/VNNI/F / AVX2 / scalar): **114 / 120 matched-precision wins (`95.0%`)** (`56/56` single-request across `FP32`, `BF16`, `Q8_VNNI` W8A8; `58/64` continuous batching with 6 `B=4` losses and 1 `1.02x` noise-band cell, Active WIP).
    - **27 / 32 weight-only wins (`84.4%`)** (`Q4_G32` `16/16`, `Q8_0` `11/16` vs PyTorch W8A8 `int8` / `int8_onednn_head`, Active WIP) on 192-vCPU EPYC-Genoa Llama-3.2 `1B`/`3B` (`8T`/`16T`, [`bench/ml/results/results_scale.json`](../../../bench/ml/results/results_scale.json)).
  - A100-SXM4-80GB CUDA inference: **60 wins / 0 ties / 0 losses** (**1.05x-4.32x**, Llama-3 `1B`/`3B`/`8B`, Decode **36/0/0**, Prefill **24/0/0**, all four precisions **15/0/0**, `7/7` parity PASS, `active_handles == 0`; [`results_a100_infer.json`](../../../bench/ml/results/results_a100_infer.json)).
  - TP2/TP4 Llama-3 8B BF16 (`GAP-6`, [`bench/ml/results/results_a100_multigpu.json`](../../../bench/ml/results/results_a100_multigpu.json)): `10/10` cells on 4xA100-40GB PCIe (**1.07x-1.21x** TP2, **1.05x-3.70x** TP4) via direct P2P IPC (`W=2`) and Host-SHM DDIO (`W=4`) small-message AllReduce (`1.15x-3.19x` vs PyTorch `symm_mem`; PyTorch holds a `<4%` edge on several large NCCL sizes, `11/18` cells), plus `4/4` zero-copy DLPack host CPU offload wins (`1.07x-4.02x`).
  - `GAP-1..6` regressions: `./tests/ml/run_ml_tests.aln m14` (`m14_gap1..6` + `m14_r62_wpack_release_test`).
  - A100-80GB training ([`bench/ml/results_archive/results_a100_train.json`](../../../bench/ml/results_archive/results_a100_train.json)): 8/8 parity-verified wins, **1.053x-1.262x** (`gpt-f32` `1.053x` vs PyTorch `2.8.0+cu128` `EFFICIENT_ATTENTION`; 7 BF16 cells `1.089x-1.262x` vs PyTorch `2.15.0+cu132` FA2). Multi-node RDMA remains open.
- **Training vs quantized serving**: online RLVR/LoRA training uses **FP32 base weights + trainable FP32 LoRA adapters** (no `QGEMM` backward VJP in `autograd.aln`). Quantized serving (`q8_0`, `q8_vnni`, `q4_g32/g64/g128`) uses frozen weights with optional FP32 inference-only LoRA overlays `y = qgemm(x, W_q) + scale * ((x @ A^T) @ B^T)`.
- **Honest formal refinement boundary**:
  - Lean 4 (`verify_paged_kv.aln`, `verify_infer.aln`) proves algebraic, bounds, CoW state-machine, conservation, and cursor invariants over the pure logical model (including checked machine-integer bounds).
  - The step from pure plans (`KvApplyPlan`) to C11 pool mutations (`KV_POOL_APPLY`, `PAGED_ATTN`) is verified operationally (fail-closed C11 pre-validation, runtime `pager-check-invariants(st)`, dense-attention differential parity, sanitizer fuzzing), NOT as a mechanized Coq/CompCert refinement proof of C11.

## 2. Architectural Overview

- `examples/ml/serve_llm.aln` (`--acr`, `acr_http`; `/v1/chat/completions`, `/v1/completions`, `/v1/models`, `/v1/adapters` (gated), `/health`) -> Coordinator Actor (Submit/Cancel/Publish) -> `lib/ml/serve_mods/infer_openai.aln` codec (Section 3.5.3).
- `lib/ml/serve_mods/infer_engine.aln` (Section 3.5): revision-grouped scheduler, ragged prefill + decode, Llama/GPT-2 adapter, snapshots; fed live weights by `examples/ml/rlvr_loop_demo.aln` (Section 3.6).
- Engine dependencies: `lib/ml/serve_mods/kv_pager.aln` (Section 3.2), `lib/ml/sampling.aln` (Section 3.3), `lib/ml/serve_mods/spec_decode.aln` (Section 3.4), all over the runtime layer `lib/ml/quant.aln` + `lib/ml/triton.aln` (`deftile` Q4/Q8/paged PTX) + `ext/ml/rt_ops.h` / `alien_ml_rt` (Section 3.1).

## 3. Core Subsystem Designs

### 3.1 Runtime Wire Protocol Extensions & Memory Safety (`ext/ml/alien_ml_rt.c`, `ext/ml/rt_ops.h`, `lib/ml/runtime.aln`)

All new runtime operations preserve `alien_ml_rt.c`'s invariants:

- Zero warnings under `-Wall -Wextra -Werror`, checked `size_t`/`u64` multiplication against `RT_MAX_SLOT_BYTES` (16 GiB), `DT_U8` (in `rt_common.h`), `RtPool` read-only shared inputs + disjoint output partitions (0 TSan races).
- Strict error categories (`ERR <id> <CODE> <detail>` with codes `BAD_ARGS`, `BAD_HANDLE`, `BAD_DTYPE`, `BAD_SHAPE`, `OVERFLOW`, `NON_FINITE`, `ALIAS_ERR`, `OOM`, `UNSUPPORTED_BACKEND`, `EPOCH_ERR`, `BATCH_FORBIDDEN`).

#### 3.1.1 Root-Epoch Handle Pinning: `EPOCH_KEEP`

- **Wire**: `EPOCH_KEEP <h>` (top-level session verb, rejected inside `BATCH_RUN`/`BATCH_INLINE`) -> `OK`.
- **Semantics**: promotes valid live slot `h` to `slot->epoch = 0` (root/persistent epoch). `EPOCH_POP` only frees slots with `slot->epoch == popped_epoch` (never epoch 0); promoted slots are freed only by explicit `FREE` or `SHUTDOWN`.
- **Why**: training runs inside `with-ml-epoch` (`EPOCH_PUSH`/`EPOCH_POP`). Before publishing trained weights or registering KV pools/LoRA adapters into `InferEngine`, the caller runs `EPOCH_KEEP` on every persistent handle so `EPOCH_POP` can NEVER destroy a live weight, adapter, or KV pool.

#### 3.1.2 Quantization Packing: `QUANT_PACK_W` & `QUANT_PACK_S`

Both are pure single-output compute verbs (compatible with `BATCH_RUN` / `BATCH_INLINE` and atomic rollback) over a contiguous little-endian IEEE `f32` source `src_ref` of shape `[N, K]` (row-major, output-channel first, `N >= 1`, `K >= 1`).

- **Shared deterministic C11 helper (`rt_quant_compute_scale_f32`)**: both verbs call the same static inline scale helper, so 1-ULP scale drift between weight packing and scale extraction is impossible.
  - **Non-finite fail-closed**: every element is checked with `isfinite(x)`; any `NaN` or `+/-Inf` fails with `ERR NON_FINITE` (no UB in float-to-int casts under UBSan). `-0.0f` is canonicalized to `+0.0f`.
  - **Minimum positive scale**: if `amax` is nonzero but `amax / qmax` rounds to zero, the scale is the smallest positive f32 subnormal. Only all-zero blocks use the `1.0f` sentinel.
  - **Portable RNE**: explicit IEEE-754 integer-bit helper `rt_rne_i32(float x)` (independent of ambient `fesetround()` and of `roundf` half-away-from-zero), bit-exact with AVX-512 `_mm512_cvtps_epi32` and PTX `cvt.rni.s32.f32`.
- **Schemes & canonical `group_size`**:
  1. **`q8_0`** (per-channel symmetric INT8, canonical wire `group_size = 0`): for row `n in [0, N)`, `amax = max_k |W[n, k]|`, `scale[n] = (amax == 0.0f) ? 1.0f : (amax / 127.0f)`; `q = clamp(rt_rne_i32(W[n, k] / scale[n]), -127, 127)` stored as two's-complement `uint8_t` (reinterpreted as `int8_t`); symmetric `[-127, 127]` gives zero-point `0`.
     - `QUANT_PACK_W q8_0 <src_ref> <n> <k> 0` -> `DT_U8` slot of `N * K` bytes; `QUANT_PACK_S q8_0 <src_ref> <n> <k> 0` -> `DT_F32` slot of `N` elements.
  2. **`q4_g32` | `q4_g64` | `q4_g128`** (groupwise symmetric INT4, `G in {32, 64, 128}` encoded in the scheme name AND validated against `K % G == 0`): for row `n` and group `g in [0, K/G)`, `amax = max_{j in [0, G)} |W[n, g*G + j]|`, `scale[n, g] = (amax == 0.0f) ? 1.0f : (amax / 7.0f)`; `q = clamp(rt_rne_i32(W[n, g*G + j] / scale[n, g]), -7, 7)` stored as biased nibble `nib = (uint8_t)(q + 8)` in `[1, 15]` (dequant `(float)((int)nib - 8) * scale`).
     - Host-endianness-independent packing: for pair `(2i, 2i+1)`, **even K-index in low nibble `[3:0]`**, **odd K-index in high nibble `[7:4]`**: `byte = (lo & 0x0Fu) | ((hi & 0x0Fu) << 4)`. Nibble `0` (signed `-8`) is valid in decode (`-8 * scale`) so corrupt buffers never cause UB, though `QUANT_PACK_W` only emits `[1, 15]`.
     - `QUANT_PACK_W <q4_g32|q4_g64|q4_g128> <src_ref> <n> <k> <G>` -> `DT_U8` slot of `N * (K / 2)` bytes; `QUANT_PACK_S <q4_g32|q4_g64|q4_g128> <src_ref> <n> <k> <G>` -> `DT_F32` slot of `N * (K / G)` elements.
- **Double scan**: each verb scans `src_ref` once during offline/post-train packing (one-time cost). In `lib/ml/quant.aln`, `QuantWeight(scheme, n, k, group_size, w_handle, s_handle, source_rev)` binds the pair immutably so mismatched weight/scale handles cannot reach `QGEMM`.

#### 3.1.3 Quantized Matrix Multiply / GEMV: `QGEMM`

- **Wire**: `QGEMM <mode:q8_0|q8_vnni|q4_g32|q4_g64|q4_g128> <a_ref> <qw_ref> <s_ref> <m> <n> <k>` (pure compute verb, `BATCH_RUN`-compatible).
- **Layouts & validation**: `a_ref` contiguous `DT_F32`, exact count `M * K` (`M >= 1, N >= 1, K >= 1`, checked overflow); `qw_ref` contiguous `DT_U8`, exact count `N * K` (`q8_*`) or `N * (K / 2)` (`q4_g*`, requiring `K % G == 0`); `s_ref` contiguous `DT_F32`, exact count `N` (`q8_*`) or `N * (K / G)` (`q4_g*`). Output: new contiguous `DT_F32` `[M, N]`, `C[m, n] = sum_{k=0}^{K-1} A[m, k] * dequant(QW, S)[n, k]`.
- **Three exact modes (all under `-ffp-contract=off -fno-fast-math`)**:
  1. **`q8_0` (exact `W8A32` dequant-GEMM/GEMV)**: upcasts `int8_t` weights to `f32`, multiplies by `A[m, k]`, accumulates in `f32` per row `n`, then multiplies by `scale[n]` once per output. Non-finite results are retried with a wide dot and scale product so intermediate overflow does not hide a finite result. Tiers: AVX-512F (16-wide signed conversion, 4x4 prefill and 1x4 decode tiles), AVX2 (8-wide), portable scalar C11.
  2. **`q8_vnni` (`W8A8` AVX-512 VNNI `vpdpbusd` over the same `q8_0` packed weights)**: `_mm512_dpbusd_epi32(acc, a_u8, w_i8)` computes unsigned `u8` times signed `i8`.
     - Per activation row `m`: validate all `A[m, k]` finite (else `ERR NON_FINITE`); `a_amax = max_k |A[m, k]|`; if `a_amax == 0.0f` the row output is `0.0f`; else `a_scale = a_amax / 127.0f`, `a_i8[k] = clamp(rt_rne_i32(A[m, k] / a_scale), -127, 127)`, biased `a_u8[k] = (uint8_t)(a_i8[k] + 128)` (range `[1, 255]`).
     - Per output row `n`, `K` is processed in **overflow-safe chunks of at most `16,384` elements** (`16,384 * 255 * 127 = 530,595,840 < INT32_MAX = 2,147,483,647`; even for hostile `-128` bytes `16,384 * 255 * 128 = 534,724,608 < INT32_MAX`), so it is overflow-free for any `K`.
     - Per chunk: `raw_dot = sum_{k in chunk} (int32_t)a_u8[k] * (int32_t)w_i8[n, k]` via `_mm512_dpbusd_epi32(dot_acc, va_u8, vw_i8)` (scalar tail for `K % 64 != 0`) and `w_sum = sum_{k in chunk} (int32_t)w_i8[n, k]` via `_mm512_dpbusd_epi32(wsum_acc, ones_u8, vw_i8)` (no extra buffers); then `signed_dot = (int64_t)raw_dot - 128LL * (int64_t)w_sum`, `int64_t total_dot += signed_dot`.
     - Output: `C[m, n] = (float)((double)total_dot * (double)a_scale * (double)s_w[n])`.
     - Without `__AVX512VNNI__` (or with `ALIEN_ML_QGEMM_IMPL=scalar|avx2`) the same chunked `u8 * i8 - 128 * w_sum` integer reference loop runs, so `q8_vnni` is bit-identical across scalar/AVX2/AVX-512 VNNI.
  3. **`q4_g32 | q4_g64 | q4_g128` (`W4A32` groupwise dequant-GEMM/GEMV)**: each group unpacks `G/2` bytes into `G` signed weights (`nib - 8`). AVX-512F accumulates in `f32` in the 4x2 prefill and 1x4 decode tiles; untiled AVX-512F, AVX2, and scalar paths also use `f32`. A non-finite output is recomputed from packed weights with `f64` dot products, group scaling, and summation before rounding to `f32`.
- **Forced backend testing**: env override `ALIEN_ML_QGEMM_IMPL=auto|avx512|avx2|scalar` in `rt_ops.h` lets `m9_quant_paged_test.aln` test ALL SIMD paths on one host and verify cross-tier equivalence.

#### 3.1.4 Typed KV Pool Allocation, Atomic Transaction & Ragged `PAGED_ATTN`

1. **`KV_POOL_ALLOC <dtype:f32> <num_blocks> <n_kv_heads> <block_size> <head_dim>`** (top-level, rejected inside `BATCH_RUN`) -> `OK <handle>`.
   - Validates `num_blocks >= 1`, `n_kv_heads >= 1`, `block_size in {1, 2, 4, 8, 16, 32, 64}` (power of 2), `head_dim >= 1`, checked byte size `<= RT_MAX_SLOT_BYTES`.
   - Allocates a zero-initialized contiguous `DT_F32` slot in **root epoch 0** (`is_kv_pool = true`, immune to `EPOCH_POP`), storing immutable `KvPoolMeta(num_blocks, n_kv_heads, block_size, head_dim)` on `RtSlot`.
2. **`KV_POOL_APPLY <k_pool_h> <v_pool_h> <copy_ops_h> <num_copies> <k_new_h> <v_new_h> <slot_map_h> <num_tokens>`** (top-level atomic transaction, rejected inside `BATCH_RUN`):
   - **Layouts**: `k_pool_h`, `v_pool_h` distinct `KV_POOL_ALLOC` handles (`k_pool_h != v_pool_h`) with identical `KvPoolMeta` and CPU residence.
     - `copy_ops_h` is `h:0` if `num_copies == 0`, else contiguous `DT_I32` of `num_copies * 3` `(src_blk, dst_blk, valid_tokens)`. `k_new_h`, `v_new_h` are `h:0` if `num_tokens == 0`, else contiguous `DT_F32` ragged `[num_tokens, n_kv_heads, head_dim]` (neither may alias `k_pool_h` or `v_pool_h`).
     - `slot_map_h` is `h:0` if `num_tokens == 0`, else contiguous `DT_I32` of `num_tokens * 2` `(phys_blk, slot_off)`.
   - **Phase 1 (read-only pre-validation, zero mutations before all checks pass)**:
     - Pools are distinct valid `is_kv_pool` slots with equal `KvPoolMeta`, not aliased by `k_new_h` / `v_new_h`.
     - Every copy op `c in [0, num_copies)`: `0 <= src_blk < num_blocks`, `0 <= dst_blk < num_blocks`, `src_blk != dst_blk`, `0 <= valid_tokens <= block_size`, **all `dst_blk` mutually distinct**, AND **`dst_set` and `src_set` disjoint** (no `dst_blk` equals ANY `src_blk` in the batch; two O(`num_copies` + `num_blocks`) bitsets), so copies are order-independent and race-free.
     - Every write `t in [0, num_tokens)`: `0 <= phys_blk < num_blocks`, `0 <= slot_off < block_size`, and **all flat slot keys `phys_blk * block_size + slot_off` strictly unique** (O(num_tokens) bitset; race-free parallel writes).
     - On ANY failure: `ERR <CODE> ...` with **0 bytes modified** in `k_pool` or `v_pool`.
   - **Phase 2 (atomic commit)**: all CoW block copies (`memcpy` of `[0 .. valid_tokens)` across all `n_kv_heads`, `memset` zero of `[valid_tokens .. block_size)` for determinism), then all token scatter writes into `pool[phys_blk, h, slot_off, 0..head_dim)` across `RtPool`; return `OK`.
3. **`PAGED_ATTN <q_ref> <k_pool_ref> <v_pool_ref> <block_table_ref> <q_lens_ref> <seq_lens_ref> <batch> <n_heads> <n_kv_heads> <max_blocks_per_seq> <causal_0_or_1> <scale_f32>`** (pure compute, `BATCH_RUN`-compatible):
   - **Ordering precondition**: `KV_POOL_APPLY` MUST already have written this step's K/V tokens, and `seq_lens[b]` is the **post-write total KV length** of sequence `b`.
   - **Validation**: `k_pool_ref`, `v_pool_ref` valid `is_kv_pool` slots with matching `KvPoolMeta(num_blocks, n_kv_heads_meta, block_size, head_dim)` and `n_kv_heads == n_kv_heads_meta`; `batch >= 1`, `n_heads >= 1`, `n_kv_heads >= 1`, **`n_heads % n_kv_heads == 0`**, `max_blocks_per_seq >= 1`, `causal in {0, 1}`, finite `scale_f32 > 0.0f`.
     - `q_lens_ref` contiguous `DT_I32[batch]`, every `q_lens[b] >= 1`, `total_tokens = sum_b q_lens[b]`; `seq_lens_ref` contiguous `DT_I32[batch]`, every `seq_lens[b] >= q_lens[b] >= 1` AND `seq_lens[b] <= max_blocks_per_seq * block_size`.
     - `q_ref` contiguous `DT_F32` ragged **`[total_tokens, n_heads, head_dim]`**; `block_table_ref` contiguous `DT_I32[batch, max_blocks_per_seq]`, unused tail padded with **`-1`**; pre-validation inspects **ONLY `blk_idx in [0, ceil(seq_lens[b] / block_size))`** and enforces `0 <= block_table[b, blk_idx] < num_blocks` (never reading `-1` padding).
     - Output: new contiguous `DT_F32` **`[total_tokens, n_heads, head_dim]`**.
   - **Numerics**: scores at negative infinity have zero mass and do not read `V` in the fallback, even when masked values are non-finite; a fully masked row produces zeros; a NaN score propagates NaN to that query head.
     - The `f32` block-online softmax is the fast path (register-tiled AVX-512F kernels at `D=64` and `D=128`, fused four-query-head GQA kernels at both). Any non-finite block score, invalid normalizer, or non-finite output retries the head with `f64` scaling, normalization, and value accumulation; an overflowed `f32` dot is recomputed in `f64` before scaling.
   - **Indexing and online softmax recurrence**: `q_offsets[b] = sum_{i < b} q_lens[i]`; GQA map `kv_head = q_head / (n_heads / n_kv_heads)` (integer division). `RtPool` partitions work by `(token_idx, q_head)` or `(token_idx, kv_head)` when grouping query heads; workers read shared inputs and write disjoint outputs.
     - For sequence `b`, `q_local in [0, q_lens[b])`, `q_abs = seq_lens[b] - q_lens[b] + q_local`; key window `k_limit = causal ? (q_abs + 1) : seq_lens[b]` (`k_limit >= 1`).
     - FlashAttention-2 recurrence (`m = -inf`, `l = 0`, `acc[0..D-1] = 0`) for `k_pos = 0 .. k_limit - 1`: `phys = block_table[b, k_pos / block_size]`, `off = k_pos % block_size`, `s = dot(q[tok, q_head], k_pool[phys, kv_head, off]) * scale_f32`; skip `s == -inf`; initialize the accumulator from the first remaining score and value.
     - Later scores: `m_new = max(m, s)`, `alpha = exp(m - m_new)`, `p = exp(s - m_new)` (equal scores use weight 1, including equal positive infinities); `l = l * alpha + p`; `acc[d] = acc[d] * alpha + p * v_pool[phys, kv_head, off, d]`; `m = m_new`.
     - Final: `out[tok, q_head, d] = acc[d] / l` for nonzero `l`, or zero for a fully masked row.

### 3.2 Formally Verified PagedKV, `pager-fork-seq`, Leaf-Only Radix Cache & Formal Proofs (`kv_pager.aln`, `verify_paged_kv.aln`, `verify_infer.aln`)

**Logical state (`KvPagerState` in `lib/ml/serve_mods/kv_pager.aln`, `--caps none`, `0 !dyn`)**:

- `cfg`: `PagedKvConfig(num_blocks, block_size, max_blocks_per_seq)`; `tick`: `i64` monotonic LRU clock.
- `free_list`: `(list i64)` strictly distinct block IDs in `[0, num_blocks - 1]` with `seq_refs == 0 && radix_ref == 0`.
- `seq_refs`: `(map i64 i64)` physical block -> count of active/preempted sequence table entries referencing it (`>= 0`). `radix_ref`: `(map i64 bool)` block -> `t` iff owned by a live `RadixNode`.
  - **Ownership split**: owners of block `p` = `seq_refs[p] + (radix_ref[p] ? 1 : 0)`. `p` is writable exclusively when `seq_refs[p] == 1 && not radix_ref[p]`; `p` returns to `free_list` iff `seq_refs[p] == 0 && not radix_ref[p]`.
- `seq_tables`: `(map i64 SeqKvEntry)`; `SeqKvEntry` holds:
  - `ns`: `CacheNamespace(weight_version, adapter_id, adapter_version, quant_scheme)`; `blocks`: `(list i64)` of length `ceil(written_len / block_size)` (no pre-allocated tail; blocks are allocated lazily at a block boundary).
  - `written_len`: `i64` KV tokens written (`0 <= written_len <= len(blocks) * block_size`); `block_entry_ids`: `(list i64)` `RadixEntry.entry_id` of completed full blocks `[0 .. floor(written_len / block_size) - 1]` (`-1` if unregistered).
  - `radix_eligible`: `bool` (`t` while the namespace is active; once `nil` after namespace invalidation, `pager-commit-writes` skips Radix registration so dangling `parent_id` links cannot occur).
- `radix_nodes`: `(map str (list i64))` keyed by the **120-bit structural path hash string** (`num/hash120` over `(ns, parent_entry_id, block_tokens)`) -> **collision bucket of `entry_id`s**. Each `RadixEntry` in `radix_by_id` stores `entry_id: i64`, `parent_id: i64` (`-1` for root), `child_count: i64` (`>= 0`), `ns: CacheNamespace`, `exact_tokens: (list i64)` (verified on EVERY lookup), `phys_block: i64`, `last_tick: i64`.
- `radix_by_id`: `(map i64 RadixEntry)` for O(1) parent `child_count` updates, unambiguous ancestry matching, and leaf-only LRU eviction (`child_count == 0 && seq_refs[phys] == 0`).

**Core pure operations (all returning `(pair sym any)` = `('ok . ...) | ('err . msg)`, zero partial mutations on OOM)**:

1. `pager-match-prefix(st, ns, prompt_ids) -> (pair KvPagerState (tuple (list i64) (list i64) i64))`: walks full `block_size`-aligned chunks from `cur_parent_id = -1`, up to **`max_match_blocks = (prompt_len <= 1) ? 0 : (prompt_len - 1) / block_size`**.
   - Each step hashes `(ns, cur_parent_id, chunk_tokens)` into `radix_nodes` and picks the unique bucket entry with **`entry.parent_id == cur_parent_id` AND `equal(entry.ns, ns)` AND `equal(entry.exact_tokens, chunk_tokens)`** (no hash-collision aliasing even when two parent paths share a 120-bit hash and identical next block tokens).
   - Updates `last_tick` on matches and advances `cur_parent_id = entry.entry_id`; does NOT touch `seq_refs` (`pager-alloc-seq` increments them only after verifying enough free/evictable blocks for the uncached remainder).
   - Guarantees **`matched_tokens == k * block_size <= prompt_len - 1`** (`>= 1` prompt token stays uncached so last-token logits are always computed).
2. `pager-alloc-seq(st, seq_id, ns, prompt_ids) -> (pair sym any)`: fails `('err . "empty prompt")` if `len(prompt_ids) < 1` (matching `PAGED_ATTN` `q_lens[b] >= 1`); computes fresh blocks needed for the first write chunk, returning `('err . "OOM")` **with zero state change** if `len(free_list) + evictable_leaf_count < needed`.
   - Evicts **only leaf Radix nodes** (`child_count == 0 && seq_refs[phys] == 0`): decrements `parent.child_count`, clears `radix_ref[phys]`, pushes `phys` to `free_list` (a parent may become the next leaf).
   - Attaches matched blocks (incrementing `seq_refs`) and registers `SeqKvEntry(ns, matched_blocks, written_len = matched_tokens, matched_entry_ids)`.
3. **`pager-fork-seq(st, src_seq_id, dst_seq_id) -> (pair sym any)`** (RLVR / beam prompt sharing): clones `src`'s `SeqKvEntry` (including a partially filled tail) into `dst`, incrementing `seq_refs` on EVERY block in `src.blocks`. Zero bytes copied at fork; when either side later appends into a shared partial tail (`seq_refs[tail] > 1` or `radix_ref[tail]`), `pager-prepare-writes` triggers a CoW split (`valid_tokens = written_len % block_size`).
4. **2-phase write contract (`pager-prepare-writes` -> `KV_POOL_APPLY` -> `pager-commit-writes`)**:
   - `pager-prepare-writes(st, write_reqs)`, each req `(seq_id, num_new_tokens)`, for each slot in `written_len .. written_len + num_new_tokens - 1`: writing into an existing partial tail with `seq_refs[blk] > 1 || radix_ref[blk]` allocates an exclusive `new_blk` (`seq_refs == 1, radix_ref == 0`), decrements `seq_refs[old_blk]`, emits `CopyBlockOp(old_blk, new_blk, valid_tokens = written_len % block_size)`, and binds `new_blk`; crossing a `block_size` boundary allocates an exclusive block.
   - It returns `('ok . (pair st_prepared KvApplyPlan(copy_ops, write_slots)))` or `('err . "OOM")` with `st` untouched.
   - The runtime executes atomic `KV_POOL_APPLY(k_pool, v_pool, plan)`; ONLY on `'ok` does the engine call `pager-commit-writes(st_prepared, committed_tokens_per_seq)`.
   - Commit advances `written_len`. If `seq.radix_eligible` is `t` (and any non-root parent entry still exists in `radix_by_id`), newly completed full blocks are registered in `radix_nodes`.
   - Dedup: on an identical entry under the same `(parent_id, ns, exact_tokens)`, the sequence switches `seq.blocks[b]` to `existing.phys_block`, increments `seq_refs[existing.phys_block]`, decrements `seq_refs[dup_phys]`, and returns `dup_phys` to `free_list` (`seq_refs == 0 && not radix_ref`).
   - If `radix_eligible` is `nil` or the parent is absent, it records `-1` in `block_entry_ids` without touching `radix_nodes`.
5. `pager-truncate-seq(st, seq_id, new_len) -> (pair sym any)`: for `0 <= new_len <= seq.written_len`, `keep_blocks = ceil(new_len / block_size)`; decrements `seq_refs` on dropped tail blocks `[keep_blocks .. len(blocks) - 1]` (blocks reaching `seq_refs == 0 && not radix_ref` go to `free_list`); truncates `block_entry_ids` to `floor(new_len / block_size)`.
   - A mid-block `new_len` on a block with `radix_ref == t` or `seq_refs > 1` makes the next `pager-prepare-writes` CoW with `valid_tokens = new_len % block_size`.
6. `pager-free-seq(st, seq_id)` decrements `seq_refs` on all sequence blocks; non-radix blocks at `seq_refs == 0` return to `free_list` immediately, radix blocks stay warm evictable leaves.
   - `pager-invalidate-namespace(st, ns_pred)` removes matching Radix nodes bottom-up (clearing `radix_ref`), returns unreferenced (`seq_refs == 0`) blocks to `free_list`, keeps blocks held by active sequences (`seq_refs > 0`) until they finish, AND marks still-active matching sequences `radix_eligible = nil` with `block_entry_ids = [-1, ...]` so no dangling `parent_id` exists even if invoked before drain.
7. **Runtime invariant checker (`pager-check-invariants(st)`)**, asserted after EVERY operation in `m9_formal_infer_test.aln`, verifies: (a) `free_list` has no duplicates and all IDs in `[0, num_blocks)`; (b) no free block has `seq_refs > 0` or `radix_ref == t`; (c) `seq_refs[p]` equals total occurrences across `seq_tables` (no aliased blocks within one sequence);
   - (d) `radix_ref[p]` matches `radix_by_id` with every `entry_id` in `(0, next_entry_id)`; (e) `child_count` matches live children with acyclic `parent_id < entry_id` and valid LRU ticks; (f) `len(free_list) + unique_owned_blocks == num_blocks`;
   - (g) `len(seq.blocks) == ceil((seq.written_len + pending) / block_size)`, token history length `== written_len`, and every non-sentinel `block_entry_id` extends its predecessor (`parent_id` chain, no entry after `-1`), shares the sequence namespace, and caches exactly that block's committed tokens.

**Concrete mechanized Lean 4 `0 sorry` theorem inventory (35 new theorems)**: both modules are standalone (`--caps none`, `0 !dyn`), verified by `./build/alien --verify-native` AND `./build/alien --verify` (repo Lean 4 toolchain, `0 sorry`).

- **Module 1: `lib/ml/gpu_mods/verify_paged_kv.aln` (18 theorems)**:
  - `kv-slot-block-idx-in-bounds`: `0 <= pos < nblk * bsz => pos / bsz < nblk`; `kv-slot-offset-in-bounds`: `0 <= pos`, `bsz > 0 => 0 <= pos % bsz < bsz`; `kv-slot-reconstruct`: `0 <= pos`, `bsz > 0 => (pos / bsz) * bsz + (pos % bsz) == pos`.
  - `kv-phys-offset-in-bounds`: `0 <= p < B, 0 <= h < H, 0 <= s < S, 0 <= d < D => (((p*H + h)*S + s)*D + d) < B*H*S*D`; `kv-phys-byte-offset-checked`: valid 4-byte `f32` byte offset `off * 4 + 4 <= B*H*S*D * 4`.
  - `kv-gqa-head-in-bounds`: `0 <= qh < nh, nkv > 0, nh > 0, nh % nkv == 0 => 0 <= qh / (nh / nkv) < nkv`; `kv-ceil-blocks-nonneg`: `len >= 0, bsz > 0 => ceil_div(len, bsz) >= 0`.
  - `kv-ceil-blocks-covers`: `len >= 0, bsz > 0 => ceil_div(len, bsz) * bsz >= len`; `kv-ceil-blocks-tight`: `len > 0, bsz > 0 => (ceil_div(len, bsz) - 1) * bsz < len`.
  - `kv-prefix-match-leaves-one`: `prompt_len >= 1, bsz > 0, k <= (prompt_len - 1) / bsz => k * bsz <= prompt_len - 1`; `kv-causal-window-nonempty`: `seq_len >= q_len, q_len >= 1, 0 <= q_off < q_len => seq_len - q_len + q_off + 1 >= 1`.
  - `kv-causal-window-in-bounds`: `seq_len >= q_len, 0 <= q_off < q_len => seq_len - q_len + q_off + 1 <= seq_len`.
  - `kv-cow-exclusivity`: `seq_refs >= 1 && (seq_refs > 1 || radix_ref) => after cow_split(old_seq_refs), new_seq_refs == 1 && old_seq_refs_next == old_seq_refs - 1 >= 0`.
  - `kv-alloc-conserves-blocks`: `free > 0, free + owned == total => (free - 1) + (owned + 1) == total`; `kv-free-conserves-blocks`: `owned > 0, free + owned == total => (free + 1) + (owned - 1) == total`.
  - `kv-evict-leaf-conserves-blocks`: evicting a leaf (`child_count == 0, seq_refs == 0, radix_ref == 1`) preserves `free + owned == total` and decrements `parent_children` safely (`>= 0`).
  - `kv-truncate-blocks-monotone`: `0 <= new_len <= old_len, bsz > 0 => ceil_div(new_len, bsz) <= ceil_div(old_len, bsz)` and freed delta `>= 0`; `kv-fork-refcount-pos`: `src_refs >= 1 => after fork, src_refs + 1 >= 2` (forcing CoW on the next partial-tail write).
- **Module 2: `lib/ml/gpu_mods/verify_infer.aln` (17 theorems: 16 contracts + 1 law)**:
  - `q8-packed-index-in-bounds`: `0 <= n < N, 0 <= k < K => n * K + k < N * K`; `q4-packed-byte-in-bounds`: `0 <= n < N, 0 <= k < K, K % 2 == 0 => n * (K / 2) + (k / 2) < N * (K / 2)`.
  - `q4-group-index-in-bounds`: `0 <= n < N, 0 <= k < K, G > 0, K % G == 0 => n * (K / G) + (k / G) < N * (K / G)`; `q4-nibble-range-valid`: `-7 <= q <= 7 => 1 <= q + 8 <= 15`.
  - `q4-nibble-roundtrip`: `0 <= lo <= 15, 0 <= hi <= 15 => pack_lo(pack(lo, hi)) == lo && pack_hi(pack(lo, hi)) == hi`; `q8-clamp-symmetric`: `clamp(x, -127, 127)` satisfies `-127 <= res <= 127`.
  - `q8-vnni-chunk-no-i32-overflow`: `chunk_k <= 16384 => chunk_k * 255 * 128 <= 2147483647`; `q8-vnni-bias-identity`: `(a + 128) * w - 128 * w == a * w` (exact VNNI bias-subtraction identity).
  - `spec-accepted-bounds`: `0 <= accepted <= K => 1 <= emitted(accepted, K) <= K + 1`; `spec-kv-len-after-reject`: `N >= 0, 0 <= reject_idx < K => N + reject_idx + 1 <= N + K`.
  - `spec-kv-len-after-all-accept`: `N >= 0, K >= 1 => N + K + 1 == (N + K) + 1` (target vs draft+1 sync length); `spec-rollback-nonneg`: `0 <= reject_idx < K => (N + K + 1) - (N + reject_idx + 1) == K - reject_idx >= 1`.
  - `grammar-nonempty-mask-progress`: `0 <= witness < rem <= len(mask), grammar-mask-bit(mask, witness) == 1 => grammar-mask-bit(mask, selected_idx) == 1 && witness <= selected_idx < rem` (immediate non-deadlock progress to a grammar-allowed token).
  - `grammar-depth-bound-preserved`: `0 <= depth < max_depth => push_depth <= max_depth` and `depth > 0 => pop_depth >= 0`; `sampling-topk-effective-pos`: `vocab >= 1, top_k >= 0 => effective_k(vocab, top_k) >= 1 && effective_k <= vocab`.
  - `sampling-topp-keeps-top1`: `vocab >= 1 => surviving_count >= 1` (top-p/min-p always retain the highest-probability valid token).
  - `q8-vnni-bias-chunk-step`: `raw_dot - 128 * w_sum == signed_dot => next_raw - 128 * next_w_sum == signed_dot + term` (one VNNI chunk accumulator step preserves the bias-correction identity).

### 3.3 Pure Sampling & Bounded-Depth Cached JSON PDA (`sampling.aln`)

All logic lives in **`lib/ml/sampling.aln`** (`--caps none`, `0 !dyn`).

**Canonical 9-stage sampling pipeline (deterministic tie-breaking by lowest `token_id`)**:

1. **Input validation**: reject `vocab_size < 1`, non-finite (`NaN`/`+/-Inf`) hyperparameters, `temperature < 0.0`, `top_k < 0`, `top_p <= 0.0 || top_p > 1.0`, `min_p < 0.0 || min_p > 1.0`, `repetition_penalty < 1.0`, or any `NaN` or `+Inf` in logits (`ERR NON_FINITE`; `-Inf` is allowed as an explicit mask sentinel).
2. **Repetition / frequency / presence penalties** on raw logits via `seen_counts: (map i64 i64)`: for seen token `t` with count `c > 0`, if `rep_penalty > 1.0` then `logit = (logit > 0) ? (logit / rep_penalty) : (logit * rep_penalty)`; then `logit = logit - freq_penalty * c - pres_penalty`.
3. **Grammar mask (BEFORE top-k / top-p / min-p)**: `logits[v] = -inf` wherever `valid_mask[v] == nil`; fails `('err . "grammar mask empty")` if all logits are `-inf` (unreachable for valid PDA states).
4. **Greedy (`temperature == 0.0`)**: lowest `token_id` maximizing finite `logits[v]` (plus a probability vector with `1.0` at argmax for speculative decoding).
5. **Temperature**: `logits[v] = logits[v] / temperature` for finite entries.
6. **Top-k (`top_k > 0`)**: sort finite `(logit, -token_id)` descending, keep top `min(top_k, finite_count)` (`>= 1`).
7. **Stable softmax**: `m = max_v logits[v]`; `w[v] = exp(logits[v] - m)`; `p[v] = w[v] / sum(w)`.
8. **Min-p (`min_p > 0.0`) & top-p (`top_p < 1.0`)**: `min_p` retains token `0` (highest prob) plus any token with `p[i] >= min_p * p[0]`; `top_p` accumulates `cum_p` in descending order, always retains token `0`, and stops once `cum_p >= top_p` (keeping the crossing token).
9. **Renormalize & Philox sample**: renormalize survivors to sum `1.0`, draw `u ~ Uniform[0, 1)` from `philox.aln` with domain-separated counter `(seed, stream_id, step)`, select the first token with `cum_p > u` (fallback: last surviving token).

- **Determinism scope**: bit-exact on a given compiler build/host (`-O1`, `-O2`, `GC64K` on x86-64 with `-ffp-contract=off` and pure `math_pure` / standard `exp`).

**Bounded-depth cached JSON PDA (`GrammarSpec`)**, two pure modes:

1. **`GrammarAllowSet(allowed_token_ids)`**: exactly the given non-empty token set (enum / classification / multiple choice).
2. **`GrammarJsonObject(max_depth=4, max_fields=8, max_str_len=24, max_num_len=12)`**:
   - **Scope**: strict RFC 8259 / `sjson` objects `{ "key": val, ... }` with nested objects & arrays up to `max_depth`, strings (ASCII printable `0x20..0x7E` + `\"`, `\\`, `\n`, `\t`), JSON numbers (no leading zeros like `01`, no bare `-`, no trailing `.`), `true`/`false`, and `null`.
   - **Byte-by-byte multi-character BPE transition**: for PDA state `s` and token `tid` with decoded bytes `bytes`, `pda-step-bytes(s, bytes)` simulates EVERY byte; `tid` is valid iff all bytes transition legally within `max_depth`/`max_fields`/`max_str_len`/`max_num_len`. `eos_token_id` is valid **only** in the `ACCEPT` state.
   - **Lazy per-state mask cache & token-level reverse-BFS viability**: `grammar-json-init(vocab, eos_id, max_depth, max_fields, max_str_len, max_num_len)` builds the reachable PDA transition graph over the **actual vocabulary tokens** (`pda-step-bytes(s, vocab[t])` for every `t`, including multi-byte BPE tokens, plus `eos_id` for `ACCEPT -> DONE`) and runs **reverse BFS from `DONE`** to get the exact shortest token distance **`min_tokens_to_accept(s)`** for every reachable `s`.
     - If `min_tokens_to_accept(s_0) == +inf`, `grammar-json-init` fails closed with `('err . "grammar unreachable for supplied vocab")`.
     - At every step with `remaining_tokens >= 1`, token `t` is allowed **iff** `pda-step-bytes(s, vocab[t]) = s'` **AND** `min_tokens_to_accept(s') <= remaining_tokens - 1` (for `t != eos_id`; `s == ACCEPT` for `t == eos_id`).
     - Since the distance is exact over real token transitions (covering `-`, `1e+`, partial `tru`/`nul`, `\`, multi-byte closers like `"}}`), by induction every legal step stays within budget and reaches `ACCEPT -> EOS` within `max_tokens`: immediate non-deadlock AND completion to valid `sjson` JSON whenever `max_tokens >= min_tokens_to_accept(s_0)`.
     - Per-state transition lists are cached lazily (or computed once in `grammar-json-init`), so per-step budget-filtered mask generation is O(|valid_transitions(s)|).

### 3.4 Lossless Speculative Decoding (`spec_decode.aln`)

Decoupled from `infer_engine.aln` through the pure step-callback interface `ModelStepper`, so M9-C is implemented and verified independently, then plugged into `infer_engine.aln`.

- **Precondition**: `draft.vocab_size == target.vocab_size` (and identical tokenizer/special-token IDs), enforced on init (fail closed).
- **Shared sampling config**: draft and target use the **same `SamplingConfig`**, computing full post-pipeline distributions `q_i` and `p_i` under the **same incremental** `(seen_counts, grammar_state)`.
- **Canonical pending-token KV invariant**: at the start of round `r`, BOTH caches hold exactly `[t_0 .. t_{N-1}]` (`draft_kv_len == target_kv_len == N`) and `cur_tok = t_N` is the single **pending token** in neither cache (after prefilling `prompt[0 .. L-2]`, `cur_tok = prompt[L-1]`; for `L == 1`, `N = 0, cur_tok = prompt[0]`).
- **Step 1 -- draft proposal**: init tentative `(t_seen, t_gram) = (seen_counts, grammar_state)`, `x_0 = cur_tok`. For `j = 0 .. K-1`: 1-token draft forward on `x_j` at pos `N + j` (so after the loop `draft_kv_len == N + K`); canonical pipeline under `(t_seen, t_gram)` gives `q_{j+1}`; sample `x_{j+1}` with Philox key `(seed, r, 1, j)`; advance `(t_seen, t_gram)`. Drafting stops early on `EOS`, `grammar ACCEPT`, or `remaining_budget`.
- **Step 2 -- target batched verification** (one forward of length `d + 1`, `d <= K` drafted): target forward on `[x_0, x_1, ..., x_d]` at positions `[N .. N + d]` (`target_kv_len == N + d + 1`), returning raw logits `[L_1 .. L_{d+1}]`.
- **Step 3 -- exact rejection sampling (`i = 1 .. d`)**, replaying from committed `(seen_counts, grammar_state)`: canonical pipeline on `L_i` -> `p_i`; draw `u_i ~ Philox(seed, r, 2, i)`; accept `x_i` iff `(temp == 0.0) ? (x_i == argmax(p_i)) : (u_i <= min(1.0, p_i[x_i] / max(q_i[x_i], 1e-30)))`.
  - **ACCEPTED**: commit `x_i` to `(emitted, seen_counts, grammar_state)`; if `x_i` terminates (`EOS`, stop string, `grammar ACCEPT`, or `max_tokens`), truncate BOTH KVs to `N + i` and STOP.
  - **REJECTED**: residual `res[v] = max(0.0, p_i[v] - q_i[v])`, `Z = sum(res)`; if `Z > 1e-12 && isfinite(Z)` sample `x'_i ~ res / Z` via `Philox(seed, r, 3, i)`, else (FP-degenerate residual when `p_i == q_i` in float) sample `x'_i ~ p_i` via `Philox(seed, r, 3, i)` (documented finite-precision fallback).
  - Then commit `x'_i`, truncate BOTH KVs to `N + i` (keeping `x_0 .. x_{i-1}`), set `cur_tok = x'_i` (pending for both: **invariant restored at `N' = N + i`**), and end the round.
- **Step 4 -- all-`d` accepted bonus token + draft KV re-sync**: pipeline on `L_{d+1}` under the updated state -> `p_{d+1}`; sample bonus `x_{d+1} ~ p_{d+1}` via `Philox(seed, r, 4, 0)` and commit. Unless terminated, run **one single-token draft sync forward on `x_d` at pos `N + d`** (`draft_kv_len == target_kv_len == N + d + 1`) and set `cur_tok = x_{d+1}` (**invariant restored at `N' = N + d + 1`**).

### 3.5 Continuous Batching Engine, Live Snapshot Lifetime, HF Normalization & ACR HTTP/SSE Server (`infer_engine.aln`, `infer_openai.aln`, `examples/ml/serve_llm.aln`)

#### 3.5.1 Immutable Generation-Stamped Snapshots (`WeightSnapshot` & `AdapterSnapshot`)

- **Zero UAF / zero ABA / zero mid-stream weight tearing**: `WeightSnapshot(weight_version, arch, cfg, quant_mode, base_params, quant_params, active_reqs, retired, owns_handles)` and `AdapterSnapshot(adapter_id, adapter_version, lora_cfg, adapter_params, active_reqs, retired, owns_handles)`; all handles are promoted to root epoch 0 via `EPOCH_KEEP` at creation.
  - Every request pins `(weight_version, adapter_id, adapter_version)` at admission (`active_reqs += 1`) across prefill, decode, preemption, and recompute until completion, error, or cancel (`active_reqs -= 1`).
  - `infer-publish-weights!` / `infer-publish-lora!` validate shapes, dtypes, and non-aliasing (legal tied `embed_tokens`/`lm_head` aliases allowed), create immutable `version + 1`, and mark the old snapshot `retired = true`. `CacheNamespace` includes `(weight_version, adapter_id, adapter_version, quant_mode)`, so new requests use `version + 1` and never match old-version Radix entries.
  - Adapter tensors use the canonical `ml.lora` layout (`<weight_key>.lora_A` `[out, r]`, `<weight_key>.lora_B` `[r, in]`, `W_eff = W + (alpha / r) * (A @ B)`) or the PEFT layout (`<module>.lora_A` `[r, in]`, `<module>.lora_B` `[out, r]`, `weight_key = <module>.weight`). Every tensor must pair with its partner for a real per-layer projection matching the adapter's target suffixes; one projection may not mix layouts.
  - **Drain-ordered invalidation & teardown**: `pager-invalidate-namespace` for the retired namespace AND freeing the retired snapshot's handles (deduplicated into a unique set before `FREE`, so tied `embed_tokens`/`lm_head` aliases are never double-freed) run **immediately if `active_reqs == 0`**, else are **deferred until the last pinned request completes/cancels (`active_reqs` `1 -> 0`)**.
    - This keeps Radix ancestry intact for mid-stream requests (zero dangling `parent_id`s) and adds retired caller-owned handles to `retired_handles` once drained.
- **Revision- & adapter-grouped continuous batching**: each `sched-step` selects a revision group `(weight_version, quant_mode)` (FCFS by oldest waiting/running request; no revision starves) and packs decode sequences (`q_len = 1`) AND chunked prefill slices (`q_len = min(rem, prefill_chunk_size)`) into ONE ragged `[total_tokens, ...]` batch with `pos_ids[total_tokens]` and `q_lens[batch]`, running `KV_POOL_APPLY` -> `PAGED_ATTN` in one pass.
  - **Multi-tenant LoRA packing**: sequences are ordered by `(adapter_id, adapter_version)` so base projections run ONCE over all `total_tokens` and each active adapter runs on its contiguous slice `[start_a .. end_a]`.
- **Safe preemption & admission control**: requests with `prompt_len + 1 > max_blocks_per_seq * block_size` or exceeding total pool capacity get `400 Bad Request` at admission.
  - If `pager-prepare-writes` returns `OOM` (after leaf-only eviction), the newest non-pinned running sequence is preempted: `pager-free-seq` frees its blocks and it returns to the front of `waiting_queue` with its **full `prompt_ids ++ generated_ids_so_far`, pinned `(weight_version, adapter_version)`, `seen_counts`, `grammar_state`, `philox_step`, and `emitted_count`** (recompute restores exact KV without re-emitting streamed tokens).
  - The re-queued request keeps the cached-prefix count of its first admission (a re-admission hit on blocks it computed itself is not prefix reuse).

#### 3.5.2 HuggingFace Weight Normalization (`infer-load-hf!`)

- Parses HuggingFace `config.json` via `sjson` with architecture-specific mappings into `InferModelConfig`:
  - **Llama / Qwen (`model_type` in `{"llama", "qwen2", "qwen3"}`)**: `num_attention_heads` -> `n_heads`; `num_key_value_heads` (default `= num_attention_heads`) -> `n_kv_heads` (validated `n_heads % n_kv_heads == 0`), `hidden_size` -> `d_model`, `head_dim` (else derived `hidden_size / num_attention_heads` after validating `hidden_size % num_attention_heads == 0`).
    - `num_hidden_layers` -> `n_layers`, `intermediate_size` -> `d_ff`, `vocab_size` -> `vocab_size`, `max_position_embeddings` -> `max_seq_len`.
    - Defaults: `rms_norm_eps` `1e-5`, `rope_theta` `10000.0`, `bos_token_id` `1`, `tie_word_embeddings` `false`. **`eos_token_id`** accepts a scalar integer (e.g. `2`) OR an integer array (e.g. `[128001, 128009]` for Llama-3), normalized to `eos_ids: (list i64)`.
  - **GPT-2 (`model_type == "gpt2"`)**: `n_head` -> `n_heads` & `n_kv_heads`, `n_embd` -> `d_model`, `n_layer` -> `n_layers`, `n_positions` (fallback `n_ctx`, default `1024`) -> `max_seq_len`, `vocab_size` -> `vocab_size`, `layer_norm_epsilon` (default `1e-5`) -> `norm_eps`; derived `head_dim = n_embd / n_head` (validating `n_embd % n_head == 0`), `d_ff = n_inner` (fallback `4 * n_embd`); `bos_token_id` / `eos_token_id` (scalar or array -> `eos_ids`, default `[50256]`).
- Validates all derived dimensions and divisibility before loading any tensor; upcasts `bf16`/`f16` `.safetensors` weights to `f32` before optional quantization.
- **GPT-2 normalization**: transposes `Conv1D` weights (`c_attn`, `c_proj`, `mlp.c_fc`, `mlp.c_proj`) from `[in, out]` to `[out, in]`, splits fused `c_attn` (and bias) into `q_proj`, `k_proj`, `v_proj` (keeping additive biases), and gathers learned positions via `EMBEDDING(wpe, pos_ids)`.
- **Tied weights & quantization exclusions**: `embed_tokens`/`wte`/`wpe`, `lm_head`, and norm weights stay `f32` (never quantized). Any projection with `K % G != 0` under `q4_g*` falls back to `q8_0` (or `f32` if specified).

#### 3.5.3 OpenAI-Subset Codec (`infer_openai.aln`) & ACR Coordinator Server (`examples/ml/serve_llm.aln`)

- **`lib/ml/serve_mods/infer_openai.aln`** (`--caps none`, `0 !dyn`) supports (rejecting unsupported fields like `n > 1` or `logprobs` with a structured `400` JSON error):
  - `POST /v1/chat/completions` (`model`, `messages`, `max_tokens`, `temperature`, `top_p`, `top_k`, `min_p`, `stop`, `seed`, `stream`, `stream_options.include_usage`, `response_format: {type: "json_object"}`, optional `adapter_id`); `POST /v1/completions` (`model`, `prompt`, same sampling/stream fields); `GET /v1/models`, `GET /health`.
  - `POST /v1/adapters`: disabled by default; enabled ONLY with `--allow-adapter-api --adapter-dir <dir>`, rejecting `..` and symlink/absolute escapes outside `<dir>`, and validating all tensor shapes before publishing.
  - **Stop-string trailing byte buffer**: holds up to `max_stop_bytes - 1` trailing UTF-8 bytes (never splitting a multi-byte sequence) before emitting SSE deltas, so multi-token stop strings never leak partially; matched stop text is stripped while `completion_tokens` counts all generated tokens.
  - Emits `finish_reason` (`"stop"` | `"length"`), an optional final usage chunk when `stream_options.include_usage == true`, and terminal `data: [DONE]\n\n`, round-trip verified with `lib/http/sse.aln`'s `parse-openai-stream`.
- **`examples/ml/serve_llm.aln`** (`--acr`, `lib/acr_http.aln`) runs a real Coordinator Actor (bounded FCFS waiting queue with HTTP 429, per-token SSE through the UTF-8 stop-string buffer, acknowledged cancel on client disconnect, monitor-based cleanup of dead handler actors, live `/health` counters) over a deterministic byte-level generator. It does not wire `infer_engine` into HTTP or expose `/v1/adapters`. Intended integration (Coordinator Actor protocol):
  - Messages: `(:submit req_id params reply_pid)`, `(:cancel req_id)`, `(:publish_weights ...)`, `(:register_adapter ...)`, `(:shutdown reply_pid)`. Idle -> blocking `receive`; active -> non-blocking mailbox drain before each `sched-step`.
  - Bounded `waiting_queue` (default `max_waiting = 64`) returns HTTP `429 Too Many Requests` when full.
  - Bounded per-request token queue; the handler actor streams via `acr-http-stream-start` / `acr-http-stream-chunk` / `acr-http-stream-end`. If `acr-http-stream-chunk` returns `nil` (disconnect / TCP RST), the handler sends idempotent `(:cancel req_id)`, and the Coordinator frees KV blocks and decrements snapshot `active_reqs`. An internal error after SSE headers emits `data: {"error": ...}\n\n` and terminates the chunked stream cleanly.

### 3.6 Closed-Loop Online RLVR / GRPO Demo (`examples/ml/rlvr_loop_demo.aln`)

- **Model**: compact Alien Llama (FP32 base weights in root epoch 0) + trainable FP32 LoRA adapters (`lora.aln`, root epoch 0).
- **Exact reference policy (`pi_ref`)**: the frozen base with `adapter = nil` (no duplicate weights), computed once per rollout group under `no_grad`, caching per-token `log_p_ref[i, t]`.
- **GRPO iteration (`step = 1 .. N`)**:
  1. **Prefill once + fork**: prefill each prompt into `KvPagerState`, then `pager-fork-seq` spawns $G = 4$ rollout children sharing prompt KV (partial tail via CoW); record `fork_shared_tokens > 0`.
  2. **Batched rollout decode**: $G$ completions in one continuous batch via `infer_engine` (Philox-seeded, `temperature > 0`).
  3. **Bounded `--caps none` deterministic verifier**: grades each completion on a learnable structured-output task (exact token pattern / bounded arithmetic / valid JSON object) with shaped reward `r_i in {0.0, 0.25, 0.5, 1.0}` (bounded input length, O(len) work).
  4. **GRPO advantage & Schulman `k3` KL**: `mean_G = mean(r)`, `std_G = std(r)`; if `std_G < 1e-8`, `A_i = 0.0` and backward is skipped; else `A_i = (r_i - mean_G) / (std_G + 1e-8)`.
     - Microbatched per-trajectory teacher-forced forward with `autograd.aln` over active LoRA adapters (gradients accumulated across $i = 1..G$ to bound peak CPU memory). Per generated token `t`: `log_p_theta = log_softmax(logits_t)[y_{i,t}]`, `delta = clamp(log_p_ref_t - log_p_theta, -20.0, 20.0)` (no `exp(delta)` overflow), `kl_t = exp(delta) - delta - 1.0`; `loss_i = -(A_i * mean_t(log_p_theta)) + beta * mean_t(kl_t)` with `beta = 0.04`.
     - `optim/adamw-step` on LoRA parameters; promote BOTH new LoRA handles AND persistent AdamW `m`/`v` moment handles via `EPOCH_KEEP`; free step temps via `EPOCH_POP` (plus explicit `FREE` of superseded moments).
  5. **Zero-serialization live publish**: `infer-publish-lora!` (`weight_sync_bytes == 0`, old adapter snapshot retired & freed once `active_reqs == 0`, Radix cache invalidated for the old `adapter_version`), then evaluate held-out seeded prompts.
- **Deterministic acceptance test (`tests/ml/llm/m9_rlvr_e2e_test.aln`)**: fixed Philox seed and learnable synthetic task; asserts mean post-RLVR reward exceeds baseline by `>= +0.20`, `fork_shared_tokens > 0`, `weight_sync_bytes == 0`, net leaked runtime handles `== 0`, and `active_handles == 0` after full teardown.

## 4. Parallel Swarm Execution Plan & Frozen Interface Contracts

**3-wave launch schedule (disjoint files, zero unfrozen dependencies)**:

- **Wave 1 (3 parallel agents, zero cross-dependencies)**:
  - **M9-A (`wt-m9-rt-quant`)**: `ext/ml/rt_common.h`, `ext/ml/rt_ops.h`, `ext/ml/alien_ml_rt.c`, `lib/ml/runtime.aln`, `lib/ml/quant.aln`, `lib/ml/triton.aln` (add `tile-q4-gemv`, `tile-q8-gemv`, `tile-paged-attn-decode`), `tests/ml/cpu/m9_quant_paged_test.aln`.
  - **M9-B (`wt-m9-pager-formal`)**: `lib/ml/serve_mods/kv_pager.aln`, `lib/ml/gpu_mods/verify_paged_kv.aln` (18 Lean 4 `0 sorry` theorems), `lib/ml/gpu_mods/verify_infer.aln` (16 Lean 4 `0 sorry` theorems), `tests/ml/core/m9_formal_infer_test.aln`.
  - **M9-C (`wt-m9-sampling-spec`)**: `lib/ml/sampling.aln`, `lib/ml/serve_mods/spec_decode.aln` (decoupled `ModelStepper` callback), `tests/ml/llm/serving/m9_sampling_spec_test.aln`.
- **Wave 2 (after Wave 1 merges to `origin/main`)**: **M9-D (`wt-m9-engine-serve`)**: `lib/ml/serve_mods/infer_engine.aln`, `lib/ml/serve_mods/infer_openai.aln`, `examples/ml/serve_llm.aln`, `tests/ml/llm/serving/m9_serve_e2e_test.aln`.
- **Wave 3 (after M9-D merges to `origin/main`)**: **M9-E (`wt-m9-rlvr-bench`)**: `examples/ml/rlvr_loop_demo.aln`, `bench/ml/standalone/bench_infer.aln`, `tests/ml/llm/m9_rlvr_e2e_test.aln`, `tests/ml/run_ml_tests.aln` (wire `m9` + extend `verify` JSON cert to 7 formal modules, `>= 157` Lean 4 `0 sorry` theorems).

## 5. Verification Gates & Measurable Acceptance Criteria

1. **Formal verification (`0 sorry`, `./tests/ml/run_ml_tests.aln verify`)**: `verify_paged_kv.aln` (18) + `verify_infer.aln` (17) pass `--verify-native` AND real Lean 4 `--verify` with **0 sorry**; the turnkey run emits a valid JSON certificate covering all **10 pure modules (`209` extracted theorems, `0 sorry`; plus `391` hand-modeled theorems in `bench/verify/ml/*.lean` = `600` total)**, `status: PASS`.
2. **Runtime quantization, PagedAttention & sanitizer hardening (`m9_quant_paged_test.aln`)**:
   - Zero compiler warnings (`gcc -Wall -Wextra -Werror` across `-O3 -march=native`, `-O2`, `-mavx2`, plus `clang` ASan/UBSan & TSan).
   - **Cross-SIMD forced-backend parity** (`ALIEN_ML_QGEMM_IMPL=scalar|avx2|avx512`): `q8_0` vs `f32 @ dequant(q8)^T` max rel/abs err `< 1e-4` (bounded Gaussian `N(0,1)`, `K <= 1024`); `q8_vnni` vs the exact chunked integer `u8*i8 - 128*w_sum` reference **bit-exact** across scalar/AVX2/VNNI and `< 2.5e-2` relative L2 error vs FP32; `q4_g32/g64/g128` vs `f32 @ dequant(q4)^T` max abs err `< 1e-4`; model-level logit cosine on Llama/GPT-2: FP32 vs `q8_0` `> 0.999`, FP32 vs `q4_g32` `> 0.98`.
   - `PAGED_ATTN` vs dense causal attention (`hf_llama.aln`/`hf_gpt2.aln`): max abs err `< 1e-5` across ragged mixed prefill+decode batches, GQA (`n_heads != n_kv_heads`), long contexts, and CoW-copied blocks.
   - **Hostile ASan/UBSan fuzzing**: `>= 40` adversarial cases (OOB `block_table`, `-1` padding skip vs invalid in-range `-1`, duplicate `slot_map`, aliasing `k_pool == v_pool`, `src_blk == dst_blk`, `NaN`/`Inf` in `QUANT_PACK` & `q8_vnni`, `seq_len < q_len`, `K % G != 0`, `EPOCH_POP` on `EPOCH_KEEP` pools, `KV_POOL_APPLY` inside `BATCH_RUN`) all fail closed with 0 ASan/UBSan errors; concurrent `QGEMM` + `PAGED_ATTN` passes **TSan** with 0 races.
3. **Certifying GPU PTX kernels**: `tile-q4-gemv`, `tile-q8-gemv`, and `tile-paged-attn-decode` pass `simt_sim == ptx_interp == cpu_emit` TV AND real CUDA `ptxas -v` on `sm_80` and `sm_90` with **0 errors and 0 register spills**.
4. **PagedKV, Radix, sampling, grammar & speculative decoding (`m9_formal_infer_test.aln`, `m9_sampling_spec_test.aln`)**:
   - `pager-check-invariants` passes after EVERY step across fuzz sequences: exact-multiple prompt lengths, two distinct colliding parent paths followed by identical next block tokens, leaf-only eviction cascading to parents, `pager-fork-seq` + partial-tail CoW, rollback truncation into radix blocks, namespace invalidation with live sequences, and OOM rollback atomicity.
   - **Speculative decoding**: greedy (`temp=0`, `K=4`) is **100% token-for-token identical** to the standalone target across 10 prompts (aligned AND adversarial/random drafts), testing rejection at every index `i=1..K`, all-`K` bonus + draft sync, mid-draft `EOS`, and zero-sum residual fallback; stochastic (`temp=0.8`) Philox-seeded trials match the target marginal (TV distance `< 0.05` over 2,000 samples).
   - **Constrained JSON PDA**: 50/50 random-seeded generations parse via `sjson/decode` (multi-char BPE tokens, nested objects/arrays, budget-aware closure).
5. **End-to-end serving, concurrency & closed-loop RLVR (`m9_serve_e2e_test.aln`, `m9_rlvr_e2e_test.aln`)**:
   - Live `serve_llm.aln` (`--acr`, ephemeral port `0`) serves concurrent `/v1/chat/completions` (streaming SSE + non-streaming), `/v1/completions`, `/v1/models`, `/health`, multi-tenant LoRA isolation (distinct adapter outputs, zero cross-tenant Radix sharing), live weight/adapter hot-swap mid-stream (zero tearing, zero UAF), preemption + recompute (exact non-duplicated output), mid-stream disconnect cancellation (zero KV block leak), and hostile HTTP `400`/`429` handling.
   - All SSE streams parse via `http.sse/parse-openai-stream` and byte-match non-streaming text.
   - `rlvr_loop_demo.aln` shows deterministic reward gain `>= +0.20`, `fork_shared_tokens > 0`, `weight_sync_bytes == 0`, the `std==0` group skip test, and `active_handles == 0` after teardown.
6. **Measured inference benchmarks (`bench/ml/standalone/bench_infer.aln`)**: median + p95 TTFT (ms), TPOT (ms/tok), throughput (tok/s), and peak runtime memory across FP32 vs `q8_0` vs `q8_vnni` vs `q4_g32` vs PagedAttention+Radix vs speculative decoding on an AMD EPYC Genoa AVX-512F host, correctness-gated, verifying linear-weight footprint `q4_g32 < 0.35 * fp32` and `q8_0 < 0.40 * fp32`.

## Appendix A: Frozen Cross-Workstream Interface Contracts

### A.1 `lib/ml/runtime.aln` (M9-A -> M9-D, M9-E)

```lisp
(def rt-epoch-keep! ((sess RtSession) (h i64)) -> (pair sym any) (!io !fs !net !try))
(def rt-quant-pack-w! ((sess RtSession) (scheme sym) (src-h i64) (n i64) (k i64) (group-size i64)) -> (pair sym any) (!io !fs !net !try))
(def rt-quant-pack-s! ((sess RtSession) (scheme sym) (src-h i64) (n i64) (k i64) (group-size i64)) -> (pair sym any) (!io !fs !net !try))
(def rt-qgemm! ((sess RtSession) (mode sym) (a-h i64) (qw-h i64) (s-h i64) (m i64) (n i64) (k i64)) -> (pair sym any) (!io !fs !net !try))
(def rt-kv-pool-alloc! ((sess RtSession) (dtype sym) (num-blocks i64) (n-kv-heads i64) (block-size i64) (head-dim i64)) -> (pair sym any) (!io !fs !net !try))
(def rt-kv-pool-apply! ((sess RtSession) (k-pool-h i64) (v-pool-h i64) (copy-ops-h i64) (num-copies i64) (k-new-h i64) (v-new-h i64) (slot-map-h i64) (num-tokens i64)) -> (pair sym any) (!io !fs !net !try))
(def rt-paged-attn! ((sess RtSession) (q-h i64) (k-pool-h i64) (v-pool-h i64) (bt-h i64) (qlens-h i64) (seqlens-h i64) (batch i64) (n-heads i64) (n-kv-heads i64) (max-blocks i64) (causal-p bool) (scale f64)) -> (pair sym any) (!io !fs !net !try))
```

### A.2 `lib/ml/quant.aln` (M9-A -> M9-D, M9-E)

```lisp
(struct QuantWeight (scheme sym) (n i64) (k i64) (group-size i64) (w-handle i64) (s-handle i64) (weight-bytes i64))
(def quantize-weight! ((sess RtSession) (scheme sym) (w-handle i64) (n i64) (k i64)) -> (pair sym any) (!io !fs !net !try))
(def quant-linear! ((sess RtSession) (mode sym) (x-h i64) (m i64) (qw QuantWeight) (bias-h i64)) -> (pair sym any) (!io !fs !net !try))
(def quant-free-weight! ((sess RtSession) (qw QuantWeight)) -> (pair sym any) (!io !fs !net !try))
```

### A.3 `lib/ml/serve_mods/kv_pager.aln` (M9-B -> M9-D, M9-E)

```lisp
(struct CacheNamespace (weight-ver i64) (adapter-id str) (adapter-ver i64) (quant-mode sym))
(struct CopyBlockOp (src-blk i64) (dst-blk i64) (valid-tokens i64))
(struct WriteSlotOp (phys-blk i64) (slot-off i64))
(struct KvApplyPlan (copy-ops (list CopyBlockOp)) (write-slots (list WriteSlotOp)))
(def pager-init ((num-blocks i64) (block-size i64) (max-blocks-per-seq i64)) -> KvPagerState)
(def pager-alloc-seq ((st KvPagerState) (seq-id i64) (ns CacheNamespace) (prompt-ids (list i64))) -> (pair sym any))
(def pager-fork-seq ((st KvPagerState) (src-seq-id i64) (dst-seq-id i64)) -> (pair sym any))
(def pager-prepare-writes ((st KvPagerState) (reqs (list (pair i64 i64)))) -> (pair sym any))
(def pager-commit-writes ((st KvPagerState) (tokens-by-seq (list (pair i64 (list i64))))) -> (pair sym any))
(def pager-truncate-seq ((st KvPagerState) (seq-id i64) (new-len i64)) -> (pair sym any))
(def pager-free-seq ((st KvPagerState) (seq-id i64)) -> KvPagerState)
(def (pager-invalidate-namespace !e) ((st KvPagerState) (ns-pred (fn (CacheNamespace) bool !e))) -> KvPagerState !e)
(def pager-seq-block-table ((st KvPagerState) (seq-id i64) (max-blocks i64)) -> (list i64))
(def pager-seq-len ((st KvPagerState) (seq-id i64)) -> i64)
(def pager-check-invariants ((st KvPagerState)) -> (pair sym any))
```

### A.4 `lib/ml/sampling.aln` & `lib/ml/serve_mods/spec_decode.aln` (M9-C -> M9-D, M9-E)

```lisp
(struct SamplingConfig (temperature f64) (top-k i64) (top-p f64) (min-p f64) (rep-penalty f64) (freq-penalty f64) (pres-penalty f64) (seed i64) (eos-ids (list i64)) (stop-strings (list str)))
(struct (ModelStepperOf !e) (vocab-size i64) (state any)
  (step-fn (fn (any (list i64) (list i64)) (pair sym any) !e))  ;; (state tokens pos-ids) -> ('ok . (pair next-state (list (list f64))))
  (trunc-fn (fn (any i64) (pair sym any) !e)))                  ;; (state new-kv-len) -> ('ok . next-state)
(type ModelStepper (ModelStepperOf !pure))
(struct SpecDecodeResult (tokens (list i64)) (accepted-count i64) (drafted-count i64) (rounds i64) (finish-reason sym) (draft-state any) (target-state any))
(def sample-probs ((logits (list f64)) (cfg SamplingConfig) (seen (map i64 i64)) (valid-mask (? (list bool)))) -> (pair sym any))
(def sample-token ((logits (list f64)) (cfg SamplingConfig) (seen (map i64 i64)) (valid-mask (? (list bool))) (stream-id i64) (step i64)) -> (pair sym any))
(def grammar-json-init ((vocab (list str)) (eos-id i64) (max-depth i64) (max-fields i64) (max-str-len i64) (max-num-len i64)) -> (pair sym any))
(def grammar-valid-mask ((gs GrammarState) (remaining-tokens i64)) -> (pair GrammarState (list bool)))
(def grammar-advance ((gs GrammarState) (tok-id i64)) -> (pair sym any))
(def (spec-decode-generate !e) ((draft (ModelStepperOf !e)) (target (ModelStepperOf !e))
                                (prompt-ids (list i64)) (cfg SamplingConfig)
                                (gram (? GrammarState)) (k-draft i64) (max-new i64)) -> (pair sym any) !e)
```

### A.5 `lib/ml/serve_mods/infer_model.aln` & `lib/ml/serve_mods/infer_engine.aln` (M9-D -> M9-E)

```lisp
(struct InferModelConfig (arch sym) (n-layers i64) (n-heads i64) (n-kv-heads i64) (d-model i64) (head-dim i64) (d-ff i64) (vocab-size i64) (max-seq-len i64) (norm-eps f64) (rope-theta f64) (bos-id i64) (eos-ids (list i64)) (tie-embeddings bool))
(struct RolloutResult (prompt-ids (list i64)) (gen-ids (list i64)) (finish-reason sym) (cached-prefix-tokens i64) (fork-shared-tokens i64) (weight-ver i64) (adapter-ver i64))
(def infer-engine-init-live! ((sess RtSession) (cfg InferModelConfig) (params (map str ten/Tensor)) (quant-mode sym) (num-blocks i64) (block-size i64) (owns-handles bool)) -> (pair sym any) (!io !fs !net !try))
(def infer-load-hf! ((sess RtSession) (config-json-path str) (safetensors-path str) (quant-mode sym) (num-blocks i64) (block-size i64)) -> (pair sym any) (!io !fs !net !try))
(def infer-publish-weights! ((eng InferEngine) (new-params (map str ten/Tensor)) (owns-handles bool)) -> (pair sym any) (!io !fs !net !try))
(def infer-publish-lora! ((eng InferEngine) (adapter-id str) (lora-cfg lora/LoraConfig) (adapter-params (map str ten/Tensor)) (owns-handles bool)) -> (pair sym any) (!io !fs !net !try))
(def infer-generate-batch! ((eng InferEngine) (prompts (list (list i64))) (adapter-id str) (cfg SamplingConfig) (gram (? GrammarState)) (max-new i64)) -> (pair sym any) (!io !fs !net !try))
(def infer-fork-rollouts! ((eng InferEngine) (prompt-ids (list i64)) (group-size i64) (adapter-id str) (cfg SamplingConfig) (max-new i64)) -> (pair sym any) (!io !fs !net !try))
(def infer-step-scheduler! ((eng InferEngine)) -> (pair sym any) (!io !fs !net !try))
(def infer-submit-request! ((eng InferEngine) (prompt-ids (list i64)) (adapter-id str) (cfg SamplingConfig) (gram (? GrammarState)) (max-new i64)) -> (pair sym any) (!io !fs !net !try))
(def infer-poll-request ((eng InferEngine) (req-id i64)) -> (pair sym any))
(def infer-cancel-request! ((eng InferEngine) (req-id i64)) -> (pair sym any) (!io !fs !net !try))
(def infer-forget-request ((eng InferEngine) (req-id i64)) -> (pair sym any))   ;; drop a finished result once read
(def infer-engine-teardown! ((eng InferEngine)) -> (pair sym any) (!io !fs !net !try))
```

Daemon-resident weights and adapters: only a whole f32 buffer (an `(const)` runtime tensor at offset 0 with contiguous strides) is bound as-is, and `owns-handles` decides whether the engine frees it.

A resident view (`t-slice`, `t-transpose`, `t-reshape`), a non-f32 resident buffer (`bf16`, `i64`, ...) or a lazy op over resident inputs is copied on the daemon into a fresh f32 buffer of exactly its elements. The engine always owns and frees those copies, and the parent buffer stays with the caller.
