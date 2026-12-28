# AlienTrain-GPU: Native Pure-Alien and Direct CUDA Transformer Pre-Training and LoRA/GRPO Post-Training Engine

Status: Approved (v9, unanimous 3-way adversarial design review, all APPROVE 0C/0H/0M/0L).

## 1. Mission, Scope, Prior Art, and Non-Goals

AlienTrain-GPU is a standalone single-binary, zero-Python GPU Transformer pre-training and LoRA/GRPO post-training engine in compiled Pure Alien (`ext/ml/train/*.aln`), linked in-process with Pure-Alien PTX 7.8/8.5 kernels (`lib/ptx_models_mods/train_ptx_*.aln`) and the Pure-Alien CUDA Driver host backend (`ext/ml/train/at_*.aln`, `ext/ml/train/alien_train_cuda.h`, reusing `ext/ml/hopper/h100_cu_driver.c` at `+0` C LOC).

- **Relationship to existing `ext/ml/` code:** `ext/ml/` headers (`rt_cuda_pretrain.h`, `rt_cuda_lora.h`, `rt_cuda_rl.h`, `rt_cuda_optim.h`, `rt_cuda_flash_bwd_v2.h`) are PTX/verb extensions of the monolithic `alien_ml_rt.c` runtime.
  - Like [`AlienServe`](../../ml/ml-serve.md) (`ext/ml/serve/`) and [`AlienEmbed`](../../ml/ml-embed.md) (`ext/ml/embed/`), AlienTrain-GPU is a self-contained engine under `ext/ml/train/` (reusing the `sm_80`/`sm_90a` FlashAttention-2 backward MMA/SMEM tiling of `rt_cuda_flash_bwd_v2.h` and `rt_cuda_flash_attn.h`, `ptxas -v` `0` spills) with zero dependency on `alien_ml_rt.c` and zero `src/` or `lib/` edits.
- **Architectures:** dense pre-norm causal Transformers (`Llama-3`, `Qwen3` dense) with `q_dim = n_h * Dh` decoupled from `H` (`q_dim == H` as in Llama-3 1B/3B/8B, `q_dim != H` as in Qwen3-0.6B/4B/32B), GQA (`n_h % n_kv == 0`), `Dh in {64, 128}`, RMSNorm, optional per-head QK-Norm (`has_qk_norm`), SwiGLU, NeoX rotate-half RoPE (standard or Llama-3.1/3.2 smooth wavelength scaling), tied or untied `W_lm` / `W_emb`.
- **Fail-Closed Source Checkpoint Schema (`train_ckpt.aln`):** before flattening a HuggingFace checkpoint, `config.json` must have `model_type in {"llama", "qwen3"}`, `hidden_act == "silu"`, `attention_bias == false`, `mlp_bias == false`, `sliding_window == null`, `use_sliding_window` absent or `false`, `layer_types` absent OR all `"full_attention"`, `num_local_experts` absent, `T <= max_position_embeddings`, `head_dim in {64, 128}`, `rope_scaling` absent/null or `rope_type == "llama3"`.
  - HF NeoX `q_proj, k_proj, v_proj` rows pack directly in row-major `[W_q; W_k; W_v]` order without reordering head halves (`[W_gate; W_up]` likewise). Any unsupported field fails closed (`AT_ERR_UNSUPPORTED`) before touching the GPU.
- **Safetensors conversion & validation:** `BF16`, `F16`, `F32` dtypes; validates header size (`<= 64 MiB`), payload origin (`8 + header_len`), non-overlapping extents, tied-embedding consistency, and pre-upload finiteness + BF16 range (`fabsf(x) <= 3.38953139e38f`) for every tensor BEFORE mutating device state. A CUDA error after mutation starts sets `eng->poisoned = 1`.
- **Training modes:**
  - `AT_MODE_PRETRAIN`: full-parameter BF16 forward/backward with uniformly FP32 gradients (`grad_slab`), FP32 master weights (`master_w`), FP32 AdamW moments (`adam_m`, `adam_v`), global L2 clipping, cosine LR warmup/decay, gradient accumulation (`K >= 1`), chunked fused Cross-Entropy + optional Z-loss.
  - `AT_MODE_LORA_SFT`: BF16 LoRA SFT (`r in {8, 16, 32, 64}`, `lora_dropout = 0`, all 7 projections `q_proj, k_proj, v_proj, o_proj, gate_proj, up_proj, down_proj`) with frozen BF16 base (`0 B` in `grad_slab`, `master_w`, `adam_m`, `adam_v` for base weights) and FP32-master / FP32-grad adapters.
  - `AT_MODE_GRPO`: BF16 GRPO step (token-level DAPO-style global valid-token mean objective, `P >= 1` prompt groups of size `G >= 2`, frozen base `pi_ref` via `lora_active = 0` bypass when `beta_kl > 0`, FP32 chunk logits + disjoint BF16 `dlogits` scratch, exact clipped PPO surrogate, `expm1`-stabilized Schulman KL). In v1, `pi_ref` is strictly the frozen base (`lora_active = 0`).
- **Explicit non-goals:** zero PyTorch runtime interop, zero `src/` or `lib/` edits, weight-only `.safetensors` checkpoints in v1 (optimizer-state resume out of scope), single-GPU v1 (multi-node and MoE deferred).

## 2. Two-Layer Architecture and Lease-Protected Pure-Alien Bulk Binary FFI

- **Layer 1: compiled Pure-Alien control plane (`ext/ml/train/`):**
  - `train_planner.aln` (pure `--caps none`): deterministic static VRAM arena planner sharing the canonical arena layouts that `ext/ml/rt_aln/engines/engine_train_arena.als` owns as Typed Alien-S struct layouts, with `ext/ml/train/at_engine.aln` calling that planner directly.
  - `train_lora_grpo.aln` (pure `--caps none`): 7-projection LoRA routing table, frozen-base classifier, cosine warmup/decay LR schedule, FP64 Welford/shifted GRPO group advantage normalizer with exact constant-group shortcut (`adv = 0.0`).
  - `train_data.aln`, `train_ckpt.aln`, `train_ffi.aln`, `alien_train.aln`: packed binary dataset reader, checked `.safetensors` loader/writer, generation-checked handle-table FFI, CLI, self-tests.
  - **Token-bound exclusive-lease bulk binary FFI:** bulk `int32`/`float32` arrays NEVER cross as `c-str` (traps on interior NUL). Each FFI handle owns one **window-sized host staging buffer** (`K * M` elements per field: `host_win_ids`, `host_win_targets`, `host_win_lp_old`, `host_win_adv`, separate from `PinnedIn[0..1]`), serialized by the owning thread and protected by a mutex-guarded monotonic 64-bit **`lease_token`**:
    1. `at_ffi_window_acquire(h) -> int64_t` returns `lease_token > 0`, failing closed with `AT_ERR_INVALID_ARG` if already leased, busy, pending probe, or poisoned; while leased, `at_ffi_destroy` and concurrent `acquire` fail closed.
    2. `at_ffi_window_buf_ptr(h, lease_token, field_id) -> c-ptr` (returns `NULL` unless `lease_token == active_lease_token`) and `at_ffi_window_buf_cap(h, field_id) -> i64`; the caller writes little-endian bytes via `ffi-write-bytes`/`ffi-memcpy` bounded by `cap`.
    3. `at_ffi_commit_window(h, lease_token, num_tokens, lr, sync_after)` (requires `lease_token == active_lease_token` and `num_tokens == K * M`) forwards `host_win_*` to `at_engine_step_*`, which drains `ev_slot_free[s]` and copies every microbatch into `PinnedIn[s]` strictly BEFORE releasing the lease; or `at_ffi_window_abort(h, lease_token)`. No `c-ptr` may be retained past commit/abort.
- **Layer 2: Pure-Alien PTX 7.8/8.5 & host driver engine (`lib/ptx_models_mods/train_ptx_*.aln`, `ext/ml/train/at_*.aln`):** Wave 3E (`P2-W9`) retired all `7` `.cu`/`.cuh` files (`-8,087` CUDA LOC; zero `nvcc`, zero `libcudart`; Section 13).
  - All `60` kernels (`42` `sm_80` PTX 7.8 + `18` `sm_90a` PTX 8.5, `102/102` `ptxas -O3` at `0` stack / `0` spills) come from `8` pure `--caps none` modules in `lib/ptx_models_mods/train_ptx_*.aln` plus `lib/ptx_models_mods/train_ptx_fa2_sm80_opt.aln` (3 optimized `sm_80` d64 FA2 kernels appended to module `m2`), driven by host modules `ext/ml/train/at_{cuda_ffi,state,gemm,step_setup,step,ops,engine}.aln` linked with `at_arena_leaves.o` and `ext/ml/hopper/h100_cu_driver.c` (`-DALIEN_H100_DRV_ONLY`, `+0` C LOC) under `at_exports.map` (`DF_1_NODELETE`, exact `32` `at_*` C-ABI v2 exports).
  - **Eager cuBLASLt autotuning tradeoff (`docs/tradeoff-framework.md`):** when `det == 0` and `slab >= 64 MiB`, eager warmup runs a symmetric 4-leg A-B-B-A cuBLASLt heuristic sweep under realistic random BF16 Tensor-Core load (followed by async slab zeroing on `ENG_S_COMP` + stream sync + RoPE/FP8 scale re-init before graph capture). This trades one-time cold-start latency (`+2 s` on A100 1B up to `+13-26 s` on H100 FP8 8B, still `2.2x-36.0x` faster than PyTorch clean cold start) for `+1%-4%` steady-state training throughput across all 15 certified workloads; `det == 1` skips autotuning completely for zero cold-start overhead and bit-exact replay.

## 3. Exact Forward and Backward Mathematical Specification

Activations and forward GEMM inputs are `BF16`. Trainable gradients (`grad_slab`), master weights (`master_w`), AdamW moments (`adam_m`, `adam_v`), RMSNorm/softmax/attention MMA accumulators, and GRPO chunk logits are `FP32` (`FP64` for global norm, window loss sums, and bias-correction powers).

- **Silicon basis for uniform FP32 gradients:** on `NVIDIA PG509-210` (A100 80GB, `cuBLASLt 12.8.4`, re-verified on `cuBLASLt 13`), `A=BF16, B=BF16, C=FP32, D=FP32, compute=32F, beta=1.0` reaches `93.3% - 100.2%` of BF16 speed (up to `285.6 TFLOPS`, `max_err = 0.00e+00`). ABI v1 uses strictly uniform FP32 `grad_slab`.

### 3.1 Dimensions, 128-Element Flat-Slab Alignment, and Weight Tying

- **Dimensions:** `B >= 1`, `T >= 1`, `M = B * T` (overflow-checked `uint64_t`), `L >= 1`, `H % 8 == 0` (`64 <= H <= 8192`), `I % 8 == 0` (`I >= 8`), `n_h >= 1`, `n_kv >= 1`, `n_h % n_kv == 0`, `g = n_h / n_kv`, `Dh in {64, 128}`, `q_dim = n_h * Dh`, `kv_dim = n_kv * Dh`, `qkv_dim = q_dim + 2 * kv_dim`, `V >= 1`, `V_pad = alignUp128(V)`.
- **128-element padding:** every trainable slice of length `numel` occupies `alignUp128(numel)` elements in ALL 5 flat slabs (`bf16_w`, `master_w`, `grad_slab`, `adam_m`, `adam_v`), zero-initialized in `[numel, alignUp128(numel))` (`256 B` BF16 / `512 B` FP32 aligned, 1-to-1 flat index `i`).
  - `[0, N_decay_padded)` holds 2D matrices (`wd = cfg.weight_decay`); `[N_decay_padded, N_train_padded)` holds 1D RMSNorm `gamma_*` (`wd = 0.0f`). Tied `W_lm == W_emb` shares ONE physical slice across all 5 slabs.
- **Pre-zeroed `beta = 1.0` invariant:** `grad_slab` is zeroed at init and inside `k_flat_adamw_commit`; every `dW` GEMM and scatter kernel uses `beta = 1.0`.

### 3.2 Complete Per-Layer Forward, Final Norm, and Backward Residual Dataflow (Closes Sol ATG-01, ATG-07)

- **Forward (layer `l = 0 .. L - 1`, input `x_in = h_l` BF16 `[M, H]`):** (1) `x_norm1, inv_rms1 = RMSNorm(x_in, gamma_1[l])`; (2) `QKV = x_norm1 @ W_qkv[l]^T` `+ LoRA_qkv(x_norm1)` (`u_qkv [M, 3r]`); (3) optional QK-Norm (`has_qk_norm == 1`): per-head RMSNorm on `Q, K`, saving `inv_rms_q, inv_rms_k, Q_raw, K_raw` in `qk_norm_scratch`; (4) in-place RoPE on `Q, K` (`V` untouched);
  - (5) causal GQA FlashAttention-2 `attn_o, fa_m, fa_logl = FA2_Fwd(Q, K, V)`; (6) `attn_proj = attn_o @ W_o[l]^T` `+ LoRA_o(attn_o)` (`u_o [M, r]`); (7) `k_add_rmsnorm_fwd`: `x_mid = bf16(float(x_in) + float(attn_proj))`, `x_norm2, inv_rms2 = RMSNorm(x_mid, gamma_2[l])`; (8) `GU = x_norm2 @ W_gu[l]^T` `+ LoRA_gu(x_norm2)` (`u_gu [M, 2r]`); (9) `act = SwiGLU(GU)` (`[M, I]`); (10) `mlp_proj = act @ W_down[l]^T` `+ LoRA_down(act)` (`u_down [M, r]`).
  - (11) `h_{l+1} = bf16(float(x_mid) + float(mlp_proj))`, written to `A_ckpt[l+1]` (or `A_persist.h_L` when `l == L - 1`) in the policy forward. In the GRPO `pi_ref` no-grad forward (`lora_active == 0`), intermediate `h_{l+1}` ping-pongs strictly between `A_persist.dx_buf_a` and `A_persist.dx_buf_b` (NEVER writing `A_ckpt`) and final `h_L` goes to `A_persist.h_L`.
- **Final norm & whole-window nonfinite rejection:** `k_rmsnorm_fwd` on `A_persist.h_L` produces `A_persist.h_final` and `A_persist.inv_rms_f`, checking `isfinite(sum_sq)` for EVERY row `0 .. M - 1`; ANY nonfinite row (valid or ignored) sets `OptimStepState.found_nonfinite = 1`.
  - If ANY row in `h_L`, any active logit/loss/KL/gradient, or any candidate AdamW state is nonfinite, `found_nonfinite = 1` triggers atomic rejection in `k_flat_adamw_commit`: ALL of `grad_slab` is cleared to `0.0f` and zero changes are committed to weights, moments, bias powers, or `step` (identically for trainable and frozen LM heads). Ignored rows also zero `dlogits_c` and `dh_final` on device, so finite ignored rows contribute exact `0.0` gradients.
  - **Final norm backward:** after all LM-head chunks write `A_persist.dh_final`, `k_rmsnorm_bwd_add(dy=A_persist.dh_final, dres=NULL, r=A_persist.h_L, inv=A_persist.inv_rms_f, gamma=gamma_f)` writes `dh_L` into `A_persist.dx_buf_a` (BF16 `[M, H]`) and accumulates deterministic `dgamma_f` into `grad_slab[gamma_f]` (skipped when frozen in LoRA/GRPO).
- **Backward (layer `l = L - 1 .. 0`, incoming `dx_out` in `A_persist.dx_buf_a`):**
  - `ckpt_mode == AT_CKPT_FULL_LAYER`: recompute steps 1-9 PLUS step 10a (`u_down = act @ A_down^T` when `lora_active`) into `A_work` (`A_persist.dx_buf_a` is strictly disjoint from `A_work`).
  - `ckpt_mode == AT_CKPT_NONE`: read saved `x_in, x_mid, inv_rms1, inv_rms2, qkv, attn_o, fa_m, fa_logl, gu` (plus `u_qkv, u_o, u_gu, u_down` in LoRA) from `A_ckpt[l]` and rebuild the three omitted elementwise activations just before use (`act = SwiGLU(saved gu)` before B1, `x_norm2 = RMSNorm(saved x_mid, saved inv_rms2, gamma_2)` before B3, `x_norm1 = RMSNorm(saved x_in, saved inv_rms1, gamma_1)` before B8; zero GEMM recomputation).
  - Order: Residual Fork 2 (`A_persist.dx_buf_a` read-only through B4) -> B1 (`W_down` bwd) -> B2 (`SwiGLU` bwd) -> B3 (`W_gu` bwd) -> B4 (`k_rmsnorm_bwd_add` -> `A_persist.dx_buf_b` + deterministic `dgamma_2[l]`) -> Residual Fork 1 (`A_persist.dx_buf_b` read-only through B9) -> B5 (`W_o` bwd) -> B6 (`FA2` bwd) -> B7 (FP32 RoPE transpose + optional FP32 QK-Norm bwd + BF16 `dQKV` pack) -> B8 (`W_qkv` bwd) -> B9 (`k_rmsnorm_bwd_add` -> `A_persist.dx_buf_a` + deterministic `dgamma_1[l]`).

### 3.3 Embedding, RMSNorm, QK-Norm, and RoPE

- **Embedding (`k_embed_fwd` / `k_embed_bwd`):** host validates `0 <= input_ids[t] < V`. In deterministic mode the host stages `O(M)` ascending-`pos` sorted token runs (`<= (3*M + 2)*4 B`) into `InputSlot[s].d_embed_runs`; a fixed persistent grid (`256` CTAs) reduces `dh_0` in ascending order in FP32 (zero atomics, static CUDA Graph).
- **RMSNorm & RoPE:** FP32 compute, BF16 I/O; `AT_RMS_BWD_CTAS = 108` fixed-order partial `dgamma` reduction; FP64 -> FP32 `cos_tbl, sin_tbl` in `A_persist` (standard NeoX or HF Llama-3 smooth scaling); exact FP32 transpose using saved `(c, s)` fed directly into FP32 QK-Norm bwd before the BF16 `dQKV` pack.

### 3.4 FlashAttention-2 BF16 Forward and Backward (Shifted `(m, log_l)` + Strictly Predicated)

- **0-spill tile table (`sm_80` and `sm_90a`):** forward (`Dh in {64, 128}`) `BM=64, BN=64`, `128` threads, 2-stage `cp.async`, XOR-swizzled SMEM, `ldmatrix.x4`, `mma.m16n8k16`; backward `Dh=64` `BN=64, BM=32`, `128` threads (`__launch_bounds__(128, 2)`), `47,360 B` SMEM (`197` regs `sm_80`, `195` regs `sm_90a`); backward `Dh=128` `BN=128, BM=64`, `256` threads (`__launch_bounds__(256, 1)`), `150,016 B` SMEM (`255` regs both); all `0` stack, `0` spills.
- **Shifted `(fa_m, fa_logl)` & register-only OOB lanes:** the empty accumulator is `(m_i = -INFINITY, l_i = 0.0f, O_i = 0.0f)` and empty key tiles advance nothing. OOB lanes (`s >= T` or `k >= T`) are register-only; all global stores are predicated on `s < T` / `k < T`.
  - Backward: `valid = (q_pos < T) && (k_pos < T) && (k_pos <= q_pos)`, `P_fp32 = valid ? expf((S_fp32 - fa_m[q]) - fa_logl[q]) : 0.0f`, `dS_fp32 = valid ? (P_fp32 * (dP_fp32 - Delta[q]) * scale) : 0.0f`, `P_bf16 = cvt.rn.bf16(P_fp32)`, `dS_bf16 = cvt.rn.bf16(dS_fp32)`. Fast mode: GQA-grouped register `dK/dV` + `red.add` `dQ`; deterministic mode: atomic-free split `k_fa2_bwd_dkv` + `k_fa2_bwd_dq`.

### 3.5 SwiGLU and Shifted Chunked Cross-Entropy + Z-Loss (Closes Sol ATG-08)

- **SwiGLU:** FP32 `silu(g) * u` -> BF16; backward writes packed `dGU [M, 2*I]`.
- **Shifted chunked CE + Z-loss (`C = 1024`, `V_pad = alignUp128(V)`):** the host computes `total_valid_tokens` over all `K` microbatches before launch; if `0`, it sets `metrics_valid = 1, step_skipped = 1, loss = 0.0, z_loss = 0.0, grad_norm = 0.0` and launches zero kernels.
  - `logp_tgt = (z_tgt - m) - log_s`, `ce = -logp_tgt`, `zl = (z_coef > 0) ? z_coef * (m + log_s)^2 : 0`, `p_v = expf(z_v - m) / s`, `d_v = inv_window_valid * ((p_v - 1_{v=tgt}) + (z_coef > 0 ? 2*z_coef*(m+log_s)*p_v : 0))`.
  - **Window-end division & publication:** each row writes `(ce, zl)` into `A_persist.row_metrics[row]`; a deterministic 1-CTA reduction sums `row = 0 .. M - 1` in fixed order into FP64 `d_window_accum[0] += sum_ce`, `d_window_accum[1] += sum_zl` across microbatches `0 .. K-1`.
    - At window end (`k_flat_grad_norm_finish`) both are divided ONCE by `(double)total_valid_tokens`: `loss = (d_window_accum[0] + d_window_accum[1]) / total_valid_tokens`, `z_loss = d_window_accum[1] / total_valid_tokens` into `OutputSlot`. Any nonfinite `ce, zl, d_v` or `fabsf(d_v) > 3.38953139e38f` sets `found_nonfinite = 1`.

### 3.6 Exact 7-Projection LoRA SFT with 4 Separate Contiguous `u_*` Blocks (Closes Sol ATG-09)

- `lora_dropout = 0`, `s = lora_alpha / float(r)`, `r in {8, 16, 32, 64}` (`r % 8 == 0`); order: base GEMM -> LoRA `beta = 1.0` add -> QK-Norm -> RoPE.
- `A_work` holds **4 separate 256B-aligned contiguous blocks** `u_qkv [M, 3r]` (`ld = 3r`), `u_o [M, r]` (`ld = r`), `u_gu [M, 2r]` (`ld = 2r`), `u_down [M, r]` (`ld = r`), plus `lora_du [M, 3r]`. Subview byte origins (all offsets and `ld * 2` are multiples of `16 B` since `r, q_dim, kv_dim, H, I % 8 == 0`):
  - `u_qkv` & `du_qkv` (in `lora_du`): `q` at byte offset `0`, `k` at `2*r`, `v` at `4*r`, `ld = 3*r`; packed `QKV` & `dQKV`: `Q` at `0`, `K` at `2*q_dim`, `V` at `2*(q_dim + kv_dim)`, `ld = qkv_dim`.
  - `u_gu` & `du_gu` (in `lora_du`): `g` at `0`, `u` at `2*r`, `ld = 2*r`; packed `GU` & `dGU`: `Gate` at `0`, `Up` at `2*I`, `ld = 2*I`. `u_o`, `u_down`, `du_o`/`du_down`: offset `0`, `ld = r`; `attn_proj`, `mlp_proj`, `dx_mid`, `dx_out`: offset `0`, `ld = H`.
- Forward `B` GEMMs: `CUDA_R_16BF`, `CUBLAS_COMPUTE_32F`, `alpha = s, beta = 1.0`. Backward `dB_p` / `dA_*`: `C = D = CUDA_R_32F, beta = 1.0`; backward `dx += du @ A`: `C = D = CUDA_R_16BF, beta = 1.0`. The startup planner verifies heuristic/fallback compatibility on EVERY exact route descriptor down to `r = 8, H = 64, I = 8`.

### 3.7 GRPO RL Post-Training (Shifted Log-Probs in Both Passes, Exact Terms & Metrics -- Closes Sol ATG-06, ATG-11, ATG-12)

- **Action shift & advantage contract:** `P >= 1`, `G >= 2`, `P * G == B`, `M = B * T`, right-padded / packed causal sequences starting at position `0` (caller contract). Validity is defined by `targets[b, t]`: the last prompt position carries the first completion token ID, EOS carries its valid ID, earlier prompt / trailing pad positions carry `ignore_index (-100)`. `lp_old[b, t]` is the rollout policy's raw unwarped `log_softmax(logits_old[b, t])[targets[b, t]]` at `(b, t)`.
  - `train_lora_grpo.aln` uses exact FP64 population variance `var_p = (1/G) * sum((r_g - mu_p)^2)` with `sqrt(var_p + 1e-8)` (`r_0 == ... == r_{G-1} -> adv = 0.0`); raw C-ABI `at_engine_step_grpo` accepts any host-validated finite `advantages[K * M]`.
- **Shifted log-prob in BOTH `pi_ref` AND `pi_theta`:** `k_chunked_logprob_only` (`pi_ref`, when `beta_kl > 0`) and `k_chunked_grpo_fwd_bwd` (`pi_theta`) compute shifted FP32 softmax over `logits_c_fp32 [512, V_pad]`: `m = max_{v < V} z_v`, `s = sum_{v < V} expf(z_v - m)`, `log_s = logf(s)`, **`lp = (z_tgt - m) - log_s`** (NEVER forming `m + log_s` first).
- **Per valid token `t`** (`A = adv[t]`, `delta = lp_theta - lp_old[t]`, `diff = lp_ref[t] - lp_theta`):
  - Surrogate `L_pg`: if `A == 0.0f`: `L_pg = 0.0f, dL_pg = 0.0f, clipped = 0`; else if `A > 0.0f && delta > logf(1 + clip_eps)`: `L_pg = -(1 + clip_eps) * A, dL_pg = 0.0f, clipped = 1`; else if `A < 0.0f && delta < logf(1 - clip_eps)`: `L_pg = -(1 - clip_eps) * A, dL_pg = 0.0f, clipped = 1`; else `r = expf(delta), L_pg = -r * A, dL_pg = -r * A, clipped = 0`.
  - Raw Schulman KL `kl_tok`: if `beta_kl == 0.0f`: `kl_tok = 0.0f, dKL = 0.0f`; else `kl_tok = (fabsf(diff) < 1e-3f) ? diff*diff*(0.5f + diff*(1.0f/6.0f + diff/24.0f)) : (expm1f(diff) - diff)`, `dKL = -beta_kl * expm1f(diff)`.
  - `L_tok = L_pg + beta_kl * kl_tok`; `w_t = inv_window_valid * (dL_pg + dKL)`; BF16 `d_v = w_t * (1_{v=tgt} - expf(z_v - m) / s)` into disjoint `dlogits_c_bf16 [512, V_pad]`.
- **Window metrics in `OutputSlot` (fixed-order FP64):** `loss = sum_{valid} L_tok / total_valid_tokens` (includes `beta_kl * kl_tok`); `kl_mean = sum_{valid} kl_tok / total_valid_tokens` (raw unscaled; `0.0` if `beta_kl == 0`); `clip_frac = sum_{valid} clipped / total_valid_tokens` (in `[0.0, 1.0]` by construction).
  - Checks `isfinite(L_tok) && isfinite(kl_tok) && isfinite(w_t) && isfinite(d_v) && fabsf(d_v) <= 3.38953139e38f` on every valid token AND `isfinite(loss) && isfinite(kl_mean)` at window end; any violation sets `found_nonfinite = 1` (atomic skip). Empty window: `loss = 0, kl_mean = 0, clip_frac = 0, step_skipped = 1, metrics_valid = 1`.

### 3.8 Atomic All-or-Nothing 4-Launch AdamW Optimizer (Closes Sol ATG-30)

- **Validated hyperparameters:** `0 <= adam_beta1 < 1`, `0 <= adam_beta2 < 1`, `adam_eps > 0`, `weight_decay >= 0`, `max_grad_norm >= 0`, `lr >= 0`, `lr * weight_decay <= 1.0f` (all `isfinite`).
- **`k_flat_grad_norm_finish` (1 CTA, FP64):** sums `norm_partials[0..255]` in fixed order -> `total_norm = sqrt(sum_sq)`; `clip_f64 = (max_grad_norm == 0.0f) ? 1.0 : fmin(1.0, (double)max_grad_norm / (total_norm + 1e-6))`, cast once to `float clip_coef = (float)clip_f64`.
  - Stages **without committing** `cand_step = step + 1`, `cand_b1_pow = b1_pow * (double)adam_beta1`, `cand_b2_pow = b2_pow * (double)adam_beta2`, `cand_bc1_f32 = (float)(1.0 - cand_b1_pow)`, `cand_inv_sqrt_bc2_f32 = (float)(1.0 / sqrt(1.0 - cand_b2_pow))`; also verifies `isfinite(loss) && isfinite(kl_mean)`.
- **`at_adamw_cand(i)`** (shared `__device__ __forceinline__` FP32 helper, identical in `k_flat_adamw_validate` and `k_flat_adamw_commit`): `wd = (i < N_decay_padded) ? weight_decay : 0.0f`; `g = grad_slab[i] * clip_coef` (FP32 product with the pre-cast `float clip_coef`);
  - `p_dec = master_w[i] * (1.0f - lr * wd)`; `m_c = adam_beta1 * adam_m[i] + (1.0f - adam_beta1) * g`; `v_c = adam_beta2 * adam_v[i] + (1.0f - adam_beta2) * g * g`; `p_c = p_dec - (lr / cand_bc1_f32) * (m_c / (sqrtf(v_c) * cand_inv_sqrt_bc2_f32 + adam_eps))`.
- `k_flat_adamw_validate` (read-only) checks `isfinite(m_c) && isfinite(v_c) && isfinite(p_c) && fabsf(p_c) <= 3.38953139e38f` for all `i`, setting `found_nonfinite = 1` on failure. `k_flat_adamw_commit` either commits all lanes + `step/b1_pow/b2_pow` + zeroes `grad_slab`, OR (if `found_nonfinite != 0`) zeroes `grad_slab` ONLY, leaving all weights, moments, powers, and `step` bit-identical.

## 4. Single-Slab Static VRAM Arena: Exact Split-FP32 & Lifetime-Packed Ledger (Closes ATG-15, ATG-16, D4-L1)

- **Static partition:** every top-level region is carved from ONE `cuMemAlloc` by `engine_train_arena.als`
  (device arena carving checked by `test_at_host_whitebox.aln`; design-model arena carving and disjointness proved
  in `TrainArenaProofs.lean`; extracted sizing-core totals cross-checked against `diff_planner_check.lean` by
  `check_extracted.aln`):
  1. `W_base` (frozen BF16 base in LoRA/GRPO, omitting 2D layer weights when `use_fp8 == 1`; `0 B` in Pretrain);
  2. `W_bf16`, `W_master_lo` (exact 2-byte/param Split-FP32 low-16 companion; host codec 2^32 round-trip bijection
     proved over fresh typed extraction in `bench/verify/train_core/TrainPlannerProof.lean`), `O_m`, `O_v`, and `G`
     (`grad_slab`) (128-element padded trainable slabs);
  3. `A_ckpt` (`full_layer`: `L * [M, H]` BF16; `none`: `L * (x_in, x_mid, inv_rms1, inv_rms2, qkv, attn_o, fa_m,
     fa_logl, gu, optional qk_norm, optional u_qkv/u_o/u_gu/u_down)`). When `K == 1` and layer-grad padding is zero,
     `G` and `A_ckpt` share one opposite-end union region sized so reverse-layer backward never collides (`K > 1`
     keeps them strictly disjoint);
  4. **`A_persist`** (whole-step persistent, strictly disjoint from `A_work`): `h_L [M,H]bf16`, `h_final [M,H]bf16`
     (temporally aliased with `dx_buf_a`), `dh_final [M,H]bf16` (temporally aliased with `dx_buf_b`),
     `inv_rms_f [M]f32`, `lp_ref [M]f32` (GRPO only), `row_metrics [M,4]f32`, `d_window_accum [8]f64`,
     `cos_tbl [T,Dh/2]f32`, `sin_tbl [T,Dh/2]f32`, `d_optim_scalars[0..1]`, `OptimStepState`, `norm_partials[256]f64`;
  5. `InputSlot[0..1]` (`d_input_ids, d_targets, d_lp_old, d_adv, d_scalars, d_embed_runs`) and `OutputSlot[0..1]`;
  6. **`A_work`** (`max(layer_work, head_work, fp8_lora_proj_stage)`):
     - **Sub-phase 1 (`layer_work`, `[op 0..24]`):** 30 active layer slots (`AT_LAYER_WORK_BUFS = 32` with aliases
       `dgu`/`d_act`) packed by a deterministic symmetric-interference interval packer (`at_as_pack_lw`), verified
       pairwise disjoint on every interfering pair.
     - **Sub-phase 2 (`head_work`, `[op 25..28]`):** overlays offset `0` of `A_work` only during LM-head chunks (after layer `L - 1` writes `A_persist.h_L`, BEFORE final-norm backward writes `A_persist.dx_buf_a`): 2 disjoint slots (`logits_c` + disjoint `dlogits_c_bf16` in GRPO).
     - **Init/load FP8 projection stage (LoRA/GRPO FP8):** `A_work` is lower-bounded by `max_proj_bf16_bytes` so 2D
       weight init/load stages directly inside budgeted `A_work` with zero unbudgeted `cuMemAlloc`.
  7. **Optional Hopper FP8 tail (`use_fp8 == 1`):** `W_fp8`, `W_fp8_t` (1 layer staged in Pretrain; `L` layers
     persistent in LoRA/GRPO), `fp8_scales`, and `fp8_work` (`2x` activation staging buffers in Pretrain; `1x` in
     LoRA/GRPO).
- **Canonical plan equality & per-launch write allowlists (`at_engine_create`, Closes Sol ATG-16, ATG-22):** `at_engine_create` computes `AtArenaPlan canonical` via `at_compute_plan(cfg, &canonical)` (overflow-checked `mul_u64`/`add_u64`, `int32_t` launch bounds) and requires **`memcmp(plan, &canonical, sizeof(AtArenaPlan)) == 0`** against any caller-supplied `plan`
  - `AT_ERR_PLAN_INVALID` on ANY deviation (including aligned in-bounds overlaps such as `off_grad == off_w_base`; Gate A has an explicit aligned-overlap negative test).
  - It also verifies BOTH **source (read) AND destination (write)** strided `[base, base + (rows-1)*ld*bpe + cols*bpe)` spans against owning region bounds and `total_slab_bytes`, lowered read-after-write / stream-event dependencies, and exact per-pass writable sub-field allowlists:
  - `pi_ref` pass: `A_work`, `A_persist.{dx_buf_a, dx_buf_b, h_L, h_final, inv_rms_f, lp_ref, OptimStepState.found_nonfinite}` ONLY (never `A_ckpt`, `W_*`, `G`, `O_*`, or committed `OptimStepState.{step, b1_pow, b2_pow}`). Policy fwd/bwd: `A_work`, `A_ckpt`, `A_persist.{h_L, h_final, dh_final, dx_buf_a, dx_buf_b, inv_rms_f, row_metrics, d_window_accum, OptimStepState.found_nonfinite}`, `G[trainable]` ONLY.
  - Optimizer launch 1 (`k_flat_grad_norm_part`): `A_persist.norm_partials[0..255]`, `OptimStepState.found_nonfinite` ONLY. Launch 2 (`k_flat_grad_norm_finish`): `OptimStepState.{clip_coef, cand_step, cand_b1_pow, cand_b2_pow, cand_bc1_f32, cand_inv_sqrt_bc2_f32, found_nonfinite}`, `OutputSlot[os].{loss, z_loss, kl_mean, clip_frac, grad_norm}` ONLY.
  - Launch 3 (`k_flat_adamw_validate`): `OptimStepState.found_nonfinite` ONLY (read-only on weights, grads, moments,
    committed step). Launch 4 (`k_flat_adamw_commit`): `W_bf16`, `W_master_lo`, `G[trainable]`, `O_m`, `O_v`,
    `OptimStepState.{step, b1_pow, b2_pow}`, `OutputSlot[os].{optim_step, found_nonfinite, step_skipped}` ONLY
    (never `W_base`).
- **Startup VRAM admission & exact integer-byte ledger (Closes ATG-15):**
  `admission_bytes = total_slab_bytes + cublaslt_workspace_bytes (33,554,432 B)` must satisfy
  `admission_bytes <= vram_budget_bytes` when `vram_budget_bytes > 0`, else (`vram_budget_bytes == 0`) `<= 95%` of
  live `cuMemGetInfo` free bytes.
  - Input slot: `alignUp256(M*4 [ids] + M*4 [targets] + (mode==GRPO ? M*8 [lp_old+adv] : 0) + (3*M+2)*4 [embed_runs] + 256 [scalars])`; output slot `256 B` each (x2). Verified presets (`OutputSlot = 256 B x 2` in all):
  - **W1 (`1B` `tie=1`, `B=4, T=2048`, `none`):** BF16 **`slab = 23,233,829,120 B (21.638 GiB)`**,
    **`admission = 23,267,383,552 B (21.669 GiB)`**; Hopper FP8 **`slab = 23,623,900,160 B (22.001 GiB)`**.
  - **W1 (`1B` `tie=1`, `B=4, T=2048`, `full`):** BF16 **`slab = 20,497,635,584 B (19.090 GiB)`**,
    **`admission = 20,531,190,016 B (19.121 GiB)`**; Hopper FP8 **`slab = 20,887,706,624 B (19.453 GiB)`**.
  - **W2 (`3B` `tie=1`, `B=2, T=2048`, `full`):** BF16 **`slab = 51,850,713,344 B (48.290 GiB)`**,
    **`admission = 51,884,267,776 B (48.321 GiB)`**; Hopper FP8 **`slab = 52,186,258,944 B (48.602 GiB)`**.
  - **W3 (`Llama-3.1-8B` LoRA SFT `r=16`, `B=4, T=2048`, `full`):** BF16 **`slab = 19,997,964,544 B (18.625 GiB)`**,
    **`admission = 20,031,518,976 B (18.656 GiB)`**; Hopper FP8 **`slab = 20,232,846,848 B (18.843 GiB)`**.
  - **W4 (`Llama-3.1-8B` GRPO `r=16`, `P=4, G=8, T=512`, `full`, `C=512`):** BF16
    **`slab = 23,425,333,504 B (21.817 GiB)`**, **`admission = 23,458,887,936 B (21.848 GiB)`**; Hopper FP8
    **`slab = 23,895,096,832 B (22.254 GiB)`**.

## 5. Race-Free 2-Slot Double-Buffered CUDA Graph Protocol (Closes Sol ATG-31)

- **Events & initial state:** `ev_h2d_done[0..1]`, `ev_slot_free[0..1]`, `ev_optim_done[0..1]` are recorded on idle streams in `at_engine_create`, so all start signaled.
- **Full-window host pre-validation & empty-window slot sync:** before ANY async CUDA call for window `w`, the host validates `num_tokens == (size_t)K * B * T` (before dereferencing any raw pointer) and ALL `K * M` tokens, targets, `lp_old`, `advantages`, and `lr`; on error zero GPU work is enqueued (`AT_ERR_BOUNDS` / `AT_ERR_INVALID_ARG`, engine NOT poisoned).
  - On a host-only empty-window skip (`total_valid_tokens == 0`), the host drains `S_compute` (`cudaStreamSynchronize(S_compute)`), reads the exact committed `OptimStepState.step` (settled after any in-flight commit or nonfinite rejection), and writes skipped `AtStepMetrics` (`window_id = w, optim_step = committed_step, step_skipped = 1, metrics_valid = 1, loss = 0`) into `PinnedOut[os]` (`os = w & 1`), so window `w + 2` sees exact committed state (Gate A tests both cases).
- **`K == 1` (window `w`, slot `s = w & 1`):** host waits `ev_slot_free[s]` (if `w >= 2`, `PinnedOut[s]` holds window `w - 2` with `metrics_valid = 1`; for `w < 2`, `metrics_valid = 0`), stages `PinnedIn[s]` (incl. `lr, inv_window_valid`), enqueues `cudaMemcpyAsync(InputSlot[s], PinnedIn[s], S_h2d)` + `ev_h2d_done[s]`. `S_compute` waits `ev_h2d_done[s]`, launches `G_step[s]` (reads `InputSlot[s].d_scalars.lr`; step + 4-launch optim + D2H into `PinnedOut[s]`), records `ev_slot_free[s]`.
- **`K > 1` (window `w`, out-slot `os = w & 1`):** (1) host waits `ev_optim_done[os]` (reclaiming `PinnedOptimScalar[os]` and `PinnedOut[os]`); (2) for EVERY microbatch `m = 0 .. K - 1` (`s = m & 1`): host `cudaEventSynchronize(ev_slot_free[s])`, stages microbatch `m` into `PinnedIn[s]`, enqueues `cudaMemcpyAsync(InputSlot[s], PinnedIn[s], S_h2d)`, records `ev_h2d_done[s]` on `S_h2d`;
  - `S_compute` does `cudaStreamWaitEvent(S_compute, ev_h2d_done[s])`, launches `G_micro_first[s]` (`m == 0`, resets `d_window_accum` and `found_nonfinite = 0`) or `G_micro_next[s]` (`m > 0`), and **unconditionally records `ev_slot_free[s]` on `S_compute`** right after `G_micro_*[s]`.
  - (3) after microbatch `K - 1`, the host writes `lr` into `PinnedOptimScalar[os]`, enqueues `cudaMemcpyAsync(d_optim_scalars[os], PinnedOptimScalar[os], S_compute)`, launches `G_optim[os]` (reads `d_optim_scalars[os]` & `d_window_accum`; 4-launch optim + D2H into `PinnedOut[os]`), and records `ev_optim_done[os]` on `S_compute`.
- **Async fault poisoning from the FIRST async call:** if ANY CUDA call fails once the first asynchronous submission (`cudaMemcpyAsync` H2D, `cudaEventRecord(ev_h2d_done[0])`, or any later stream/graph call) was attempted, the engine sets sticky `eng->poisoned = 1`, drains `S_h2d` and `S_compute` via `cudaStreamSynchronize`, and rejects all later calls with `AT_ERR_POISONED` until `at_engine_destroy`. Gate A injects failures on the first `ev_h2d_done[0]` record AND after microbatch 0 (`K = 3`).
- **Skip-sensitive LR scheduling:** pass `sync_after = 1` whenever window `w`'s `lr` depends on window `w - 1`'s `found_nonfinite`.
- **Warmup & determinism (Closes Sol ATG-20):** eager warmup runs in `at_engine_create` BEFORE weights load, then clears `grad_slab, adam_m, adam_v, OutputSlot[0..1], d_window_accum` and resets `OptimStepState` (`step = 0, b1_pow = 1, b2_pow = 1`).
  - `--deterministic`: cuBLASLt sets `CUBLASLT_MATMUL_PREF_REDUCTION_SCHEME_MASK = CUBLASLT_REDUCTION_SCHEME_NONE` and pins ONE deterministic algorithm validated against BOTH the saved (`A_ckpt`) and recomputed (`A_work`) lowered descriptors (matching effective operand alignment including subview offsets); bit-exact replay is scoped to the fixed GPU, driver, CUDA/cuBLASLt build, and math configuration.

## 6. Complete Typed Public C-ABI (`ext/ml/train/alien_train_cuda.h`)

- `AT_ABI_VERSION = 2` (v2 adds optional Hopper FP8 config and 4 static 256B-aligned FP8 slab regions, with `abi_version` and `struct_size` checks before `memcmp` in `at_engine_create`).
- **Raw C lifetime & reference-counted FFI registry (Closes Sol ATG-33, ATG-34):** raw `AtEngine*` callers MUST serialize access externally, MUST keep `AtEngine*` live during every call, and MUST wait for all in-flight calls before `at_engine_destroy(eng)` (an atomic busy check also rejects same-lifetime re-entry with `AT_ERR_INVALID_ARG`).
  - The Pure-Alien `int64_t` handle table guards each slot (`{AtEngine *eng, uint32_t gen, uint32_t refcount, uint32_t closing}`) under a **process-global registry mutex + condition variable**: every FFI call validates `(gen, closing == 0)` and increments `refcount` under the mutex, decrementing on return (signaling at `refcount == 0`).
  - `at_ffi_destroy(h)` rejects while `active_lease_token != 0`, sets `closing = 1` under the mutex, waits until `refcount == 0`, and ONLY THEN frees `AtEngine*` and advances `gen` (zero use-after-free even if an unleased call pauses after lookup; tested in Gate A).
- **Typed structs (C11 `-Wall -Wextra -Werror -pedantic` clean):**
  - `AtConfig`: `uint32_t abi_version, struct_size`; `int32_t mode, device_id, num_layers, hidden_size, intermediate_size, num_heads, num_kv_heads, head_dim, vocab_size, has_qk_norm, tie_word_embeddings, ignore_index, batch_size, seq_len, grad_accum_steps, chunk_rows, grpo_prompts, grpo_group_size, lora_rank, ckpt_mode, use_cuda_graph, deterministic, rope_scale_type, rope_orig_max_pos`;
    - `float lora_alpha, rms_eps, rope_theta, rope_factor, rope_low_freq_fac, rope_high_freq_fac, z_loss_coef, grpo_clip_eps, grpo_beta_kl, weight_decay, adam_beta1, adam_beta2, adam_eps, max_grad_norm`; `uint64_t vram_budget_bytes`.
  - `AtBufSpan`: `uint64_t off, sz`; `uint32_t buf_id, phase_id` (`0=layer`, `1=head`).
  - `AtArenaPlan`: `uint32_t abi_version, struct_size`; `uint64_t n_decay_elems, n_nodecay_elems, n_train_elems, n_base_elems`; `uint64_t off_*, sz_*` for `w_base, w_bf16, w_master, grad, adam_m, adam_v, ckpt, persist, work, in0, in1, out0, out1`; `AtBufSpan layer_bufs[32]`; `AtBufSpan head_bufs[2]`; `uint64_t total_slab_bytes`.
  - `AtStepMetrics`: `double loss, z_loss, kl_mean, clip_frac, grad_norm, step_wall_ms, gpu_event_ms, host_submit_us`; `uint64_t window_id, optim_step, valid_tokens`; `uint32_t found_nonfinite, step_skipped, metrics_valid, _pad`. `metrics_valid` is `1` on `sync_after == 1`, on host-only empty-window skips (`step_skipped == 1`), on `at_engine_get_last_metrics` after `at_engine_sync`, and on `sync_after == 0` when `w >= 2` (carrying `window_id = w - 2`); `0` on `sync_after == 0` for `w < 2`.
  - `AtVramStats`: `uint64_t static_slab_bytes, cublaslt_workspace_bytes, pinned_host_bytes, device_total_bytes, device_free_before_create, device_free_after_create, driver_delta_bytes`; `double init_total_ms, autotune_ms, graph_capture_ms`.
- **Exact prototypes:**
  - `int32_t at_compute_plan(const AtConfig *cfg, AtArenaPlan *out_plan);`
  - `int32_t at_engine_create(const AtConfig *cfg, const AtArenaPlan *plan, AtEngine **out_eng);`
  - `int32_t at_engine_destroy(AtEngine *eng);`
  - `int32_t at_engine_sync(AtEngine *eng);`
  - `int32_t at_engine_get_vram_stats(const AtEngine *eng, AtVramStats *out_stats);`
  - `int32_t at_engine_get_last_metrics(const AtEngine *eng, AtStepMetrics *out_metrics);`
  - `int32_t at_engine_init_weights(AtEngine *eng, uint64_t seed);`
  - `int32_t at_engine_load_weights_f32(AtEngine *eng, const float *flat_params, size_t num_elems);`
  - `int32_t at_engine_dump_weights_f32(AtEngine *eng, float *flat_params, size_t num_elems);`
  - `int32_t at_engine_load_base_bf16(AtEngine *eng, const uint16_t *base_bf16, size_t num_elems);`
  - `int32_t at_engine_load_lora_f32(AtEngine *eng, const float *lora_params, size_t num_elems);`
  - `int32_t at_engine_dump_lora_f32(AtEngine *eng, float *lora_params, size_t num_elems);`
  - `int32_t at_engine_dump_grads_f32(AtEngine *eng, float *flat_grads, size_t num_elems);`
  - `int32_t at_engine_step_pretrain(AtEngine *eng, const int32_t *input_ids, const int32_t *targets, size_t num_tokens, float lr, int32_t sync_after, AtStepMetrics *out_metrics);`
  - `int32_t at_engine_step_lora_sft(AtEngine *eng, const int32_t *input_ids, const int32_t *targets, size_t num_tokens, float lr, int32_t sync_after, AtStepMetrics *out_metrics);`
  - `int32_t at_engine_step_grpo(AtEngine *eng, const int32_t *input_ids, const int32_t *targets, const float *lp_old, const float *advantages, size_t num_tokens, float lr, int32_t sync_after, AtStepMetrics *out_metrics);`
  - **Split-step probe state machine (`pending_probe_window`, Closes Sol ATG-32):**
    - `int32_t at_engine_step_fwd_bwd_only(AtEngine *eng, const int32_t *input_ids, const int32_t *targets, const float *lp_old, const float *advantages, size_t num_tokens, AtStepMetrics *out_metrics);` requires `pending_probe_window == 0` and drains streams;
      - if `total_valid_tokens == 0` it publishes `step_skipped = 1, metrics_valid = 1, loss = 0, optim_step = committed_step` and leaves `pending_probe_window = 0`; otherwise it zeroes `grad_slab`, runs fwd+bwd only, and sets `pending_probe_window = 1`.
    - While `pending_probe_window == 1`, ALL mutating calls (`at_engine_step_*`, `at_engine_step_fwd_bwd_only`, `at_engine_init_weights`, `at_engine_load_*`) fail closed with `AT_ERR_INVALID_ARG`; only `dump_grads_f32`, `apply_optim_only`, `discard_grads`, and `destroy` are permitted.
    - `int32_t at_engine_apply_optim_only(AtEngine *eng, float lr, AtStepMetrics *out_metrics);` one-shot: requires `pending_probe_window == 1`, commits/skips the optimizer, zeroes `grad_slab`, resets `pending_probe_window = 0`.
    - `int32_t at_engine_discard_grads(AtEngine *eng);` requires `pending_probe_window == 1`; zeroes `grad_slab` and resets `pending_probe_window = 0` without advancing the optimizer.
  - **Pure-Alien generation-checked token-bound lease FFI:**
    - `int64_t at_ffi_create_preset(int64_t preset_id, int64_t mode, int64_t B, int64_t T, int64_t K, int64_t lora_r, int64_t ckpt_mode, int64_t use_graph, int64_t det);`
    - `int64_t at_ffi_destroy(int64_t h);`
    - `int64_t at_ffi_window_acquire(int64_t h);` (returns `lease_token > 0` or negative error)
    - `int64_t at_ffi_window_abort(int64_t h, int64_t lease_token);`
    - `void   *at_ffi_window_buf_ptr(int64_t h, int64_t lease_token, int64_t field_id);`
    - `int64_t at_ffi_window_buf_cap(int64_t h, int64_t field_id);`
    - `int64_t at_ffi_commit_window(int64_t h, int64_t lease_token, int64_t num_tokens, double lr, int64_t sync_after);`
    - `int64_t at_ffi_sync(int64_t h);` / `double at_ffi_last_metric(int64_t h, int64_t field_id);` / `int64_t at_ffi_vram_stat(int64_t h, int64_t field_id);`

## 7. Formal Verification Plan (Lean 4, `bench/verify/train/`, `0 sorry`)

Pure Lean 4 (`Init`-only, zero Mathlib, `-DwarningAsError=true`, `#print axioms` audited, `0 sorry`). Proofs cover discrete allocator/scheduling/algebraic invariants; lowered GPU byte footprints and FP tolerances are verified in `at_engine_create` + Gate A, plus a differential fuzz test of `train_planner.aln` against the executable Lean model across all presets including GRPO (`beta_kl > 0`):

- **`bench/verify/train/TrainArenaProofs.lean`:** `alignUp256`, `alignUp128` (`alignUp128_bf16_bytes_256`, `alignUp128_fp32_bytes_512`), `buildArena_sound`, `ckpt_full_liveset_le_none` (over the full corrected `none` vs `full_layer` live sets), `arena_u64_no_overflow` (intermediate alignment `n + 255 < 2^64` AND checked extent products), and `carveRegions_disjoint`.
  - `carveRegions_disjoint` proves (a) pairwise disjointness of top-level regions `W_base, W_bf16, W_master, G, O_m, O_v, A_ckpt, A_persist, InputSlot[0..1], OutputSlot[0..1], A_work`, (b) sibling disjointness + parent containment `<= sz_work` INSIDE `layer_bufs[32]` and INSIDE `head_bufs[2]`, (c) temporal exclusion across the `[op 0..24]` vs `[op 25..28]` `A_work` overlay.
- **`bench/verify/train/TrainLoraGrpoProofs.lean`:** `lora_base_frozen`, `lora_base_zero_grad_slot`, `lora_write_footprint_disjoint` (paired with C-side per-pass strided last-byte read/write allowlist checks across all 7 routes, optimizer writes, and both GRPO passes), `loraSlotId_injective`, `loraSlotId_lt`.
  - GRPO: `grpo_centered_sum_zero`, `grpo_constant_rewards_zero`, `grpo_scaled_adv_sum_zero`, `grpo_clip_bounds`, `grpo_surrogate_le`, `grpo_clip_mask_exact` (clipped branch active iff `clip(r) * A < r * A` strictly), `grpo_dLpg_zero_iff_clipped_or_zero`,
  - a KL derivative sign/zero theorem (requiring `beta_kl > 0`, bound to `L_kl = beta_kl * (exp(diff) - diff - 1)` where `dL_kl / d(lp_theta) = -beta_kl * (exp(diff) - 1)` vanishes iff `diff = 0` and shares sign with `-diff`), and `grpo_dlogits_sum_zero` (`tgt < ps.length`, `sumInt ps = S`; Gate A checks BF16 row-sum tolerance `|sum_v dlogits_v| <= 1e-2 * |w_t| * sqrt(V) + V * 2^-126`).

## 8. Strict Verification and Benchmark Protocol

### 8.1 Gate A: Numerical Parity, Determinism, and Memory Safety

- **PTX spill gate:** `0 bytes stack frame, 0 bytes spill stores, 0 bytes spill loads` on BOTH `sm_80` and `sm_90a` across all `60` Pure-Alien kernels (`102/102` `ptxas -O3` compilations).
- **Sanitizer, skew, fault-injection, and negative ABI gate:** `compute-sanitizer --tool memcheck` and `--tool racecheck` (`0` errors) across boundary shapes (`B=1, T=63/64/65/128/129`, odd `V=1003`, ignored rows, all-ignored window, LoRA `r=8/16`, GRPO); poison-after-event skew (`K = 1` and `K = 3`, C + FFI lease path, `0` corruptions); injected CUDA failures on the first `ev_h2d_done[0]` record AND after microbatch 0 (`K = 3`) confirming sticky `AT_ERR_POISONED` and clean drain;
  - split-step tests (conflicting step / `load_weights` / `init_weights` while `pending_probe == 1`, all-ignored probe leaving `pending_probe == 0`, apply without pending probe, duplicate apply, discard); all-ignored window after an in-flight commit and after an in-flight nonfinite rejection asserting exact `optim_step`; unleased FFI call paused after registry lookup racing `at_ffi_destroy` (condvar refcount drain, zero UAF);
  - negative ABI fuzzing (stale generation handles, bad/unleased `lease_token`, concurrent `acquire`/`destroy`, aligned in-bounds overlap `off_grad == off_w_base`, out-of-region subviews, misaligned plans, OOB tokens, malformed `.safetensors`, `G=1` rejected, NUL-bearing bulk FFI tokens).
- **What the parity executable checks (`bench/ml/train/gate_a_parity.aln`, run with `make -C ext/ml/train gate-a`):** the Alien program calls the C ABI and decides, while `gate_a_parity.py` holds only the PyTorch model, its passes and its optimiser. Its comparisons are over the flattened gradient buffer of each case, not tensor by tensor, and the only scalars it compares against the reference are loss and KL.
  - Arena plans against the Lean and pure-Alien planners, the negative ABI cases, and the split-step state machine.
  - Pre-training at `Dh=64/128` with QK-Norm, Llama-3 RoPE scaling, tied and untied embeddings, `ckpt_mode=none` and `full_layer`, `grad_accum=2` with unequal valid counts, and `T=512`, at cosine `> 0.9999`, relative L2 `< 2e-2` and loss relative error `< 1e-3`, plus the AdamW nonfinite rollback.
  - A 100-step trajectory at `max |loss_a - loss_pt| < 0.05` with exact deterministic replay of the first ten steps, LoRA `full_layer` against `none` and an empty window, graph against eager, and GRPO including `A = 0`, `beta_kl = 0` and `delta = +100` as both a clipped commit and an atomic skip.
  - Signed GRPO KL against a binary64 oracle on both sides of `|diff| < 0.25`, and either the non-Hopper FP8 guard or the Hopper FP8 checks: gradient cosine `> 0.99`, LoRA and GRPO rollback exactness, a 100-step trajectory within `0.15` of BF16 and of torchao when it is installed, deterministic replay, and graph against eager.
- **Wider design requirements, which that executable doesn't cover:** per-tensor parity with the near-zero `max_abs` rule, `z_loss` and `grad_norm` relative-error limits, the adaptive 100-step bound `max(5e-3, 2 * pt_bf16_vs_fp32_drift)`, frozen-base `max_abs == 0.0`, on-policy `|r-1| < 1e-4` and the `delta = -100` and enabled-KL extremes, the dense FP32 FA2 oracle, mixed ignored-row `NaN`, a candidate-overflow rollback that also compares moments and powers, and `SHA-256` replay over pre-clear gradients and moments. The sanitizer, skew and fault-injection bullets above belong to the same wider protocol and run through other suites. Treat a green `gate-a` as evidence for the first list only.

### 8.2 Gate B: Fair ABBA Interleaved Benchmarks vs Tuned `PyTorch 2.x + torch.compile`

- **Hardware & matched CUDA 13 / cuBLASLt 13:** `1x NVIDIA PG509-210` (`81920 MiB`, `330 W`, `1410 MHz` SM, `1512 MHz` Mem, `312 TFLOPS` BF16 TC peak per `nvidia-smi --query-gpu=name,power.limit,clocks.max.sm,clocks.max.mem`). AlienTrain-GPU and PyTorch `2.16.0+cu132` link the **same `libcublasLt.so.13`** (`nvidia-cublas 13.4.3.11`), verified by a same-shape GEMM parity check (`~1.000x`).
- **Measured-precision, work-matched baseline (`bench/ml/train/bench_pytorch_ref.py`, Closes Sol ATG-26):** verify operand, accumulation, and `.grad` dtypes on both arms BEFORE labeling a row precision-matched (logging any PyTorch autocast BF16 `dW` rounding vs AlienTrain-GPU direct FP32 `dW`).
  - **Primary rows:** chunked-CE PyTorch + `torch.compile` (W1, W2, W3) and chunked-GRPO PyTorch + `torch.compile` (W4), matching streaming chunked loss, clipping, skip behavior, stacked-A 7-proj LoRA, `SDPBackend.FLASH_ATTENTION`, and checkpointing. Unchunked `F.cross_entropy` + `torch.compile` and pure-BF16 PyTorch are labeled companion rows.
  - **Timed scope (both arms):** 30-step wall time includes H2D batch staging, slot-reuse event waits (`ev_slot_free`/`ev_optim_done`), forward + chunked loss + backward + global grad-clip + fused AdamW, **matched per-step non-blocking async D2H metrics** (Alien's captured `OutputSlot[os]` async D2H vs PyTorch `loss.detach().to("cpu", non_blocking=True)` + `grad_norm.to("cpu", non_blocking=True)` into pinned buffers), and the final `cudaDeviceSynchronize()`.
    - Neither arm calls blocking `.item()` in the loop.
  - For each primary row, record which PyTorch ops run inside CUDAGraph capture vs eager (e.g. fwd+loss+bwd captured + eager clip/AdamW vs full-step capture), freeze that scope with the compile mode, and report it verbatim in `bench/ml/train/results.json`.
- **Causal FLOP & MFU accounting:** `S = B * T * (T + 1) / 2`, `P_body_lin = L * (H * (q_dim + 2*kv_dim) + q_dim * H + 3 * H * I)`, `P_lm_lin = V * H`.
  - **Useful Model MFU (`FLOPs_useful / 312 TF`):** W1/W2 = `6*(P_body_lin + P_lm_lin)*M + 12*L*q_dim*S`; W3 = `4*(P_body_lin + P_lm_lin)*M + 6*P_lora*M + 12*L*q_dim*S`; W4 = `(beta_kl > 0 ? (2*(P_body_lin + P_lm_lin)*M + 4*L*q_dim*S) : 0) + FLOPs_useful(W3)`.
  - **Executed hardware utilization:** `ncu` Tensor Core counters (or exact tile-accounted executed FLOPs including body+LoRA recompute and FA2 backward score/`dP` recomputes), reported separately.
- **Statistics & telemetry:** `>= 5` balanced `ABBA`/`BAAB` blocks (`>= 10` isolated processes/arm); a process enters timing ONLY after `>= 10` warmup steps with last 3 step times `< 2%` CV (if not stable within 25 steps: abort, retry once, log failure); `30` timed steps/arm; 95% bootstrap CIs over **blocks**; per-block clocks/power/temp; wall + CUDA-event GPU + CPU submit/wait time (`us/step`); allocator allocated/reserved + `50 ms`-polled NVML peak;
  - cold start under BOTH clean caches (fresh empty `TORCHINDUCTOR_CACHE_DIR`, `TRITON_CACHE_DIR`, `CUDA_CACHE_PATH`) AND warm caches (one prior throwaway run of the same arm into a dedicated arm-local cache dir).

## 9. Wave Implementation Plan

- **Wave 0 (Design Gate):** converge `docs/designs/ml/alien-train-gpu-design.md` to unanimous 3-LLM `APPROVE (0C/0H/0M)`. **Wave 1 (Engine + Pure-Alien Control Plane):** `ext/ml/train/` (CUDA 13 + `libcublasLt.so.13`, `sm_80`/`sm_90a` `0` spills, `0` sanitizer errors, `--dump-plan` exact byte ledger).
- **Wave 2 (Gate A Parity + Gate P Lean 4 Proofs):** full Gate A, atomic rollback, `K=1`/`K=3` skew & fault-injection (C + FFI lease), deterministic pre-clear replay, Lean 4 proofs (`bench/verify/train/`, `0 sorry`, differential `.aln`-vs-Lean planner test). **Wave 3 (Gate B ABBA Benchmarks & Optimization):** `>= 5` ABBA/BAAB blocks across W1..W4 on A100-80GB, `ncu`-guided iteration until `100% #1` or a hardware-proven ceiling.
- **Wave 4 (Gate R 3-LLM Code Audit & Delivery):** unanimous 3-LLM audit (`0C/0H/0M`), Pure-OSS hygiene (`STRICT_IP_HITS=0`, zero `src/`/`lib/` edits, zero em dashes, zero tables), verified bundle.

## 10. Certified Verification & Benchmark Results

Every GPU result in this section was made with the Python version of the parity gate, before it moved to Alien. The Alien program hasn't been rerun on a GPU, and its own verification so far is the mock-library suite, whose expected output, call logs and reports came from the Python program on the same stand-ins.

All four gates passed on the sealed final binary (`ext/ml/train/alien-train-stripped`, `1.4 MiB`, static-linked against `libalien_train_cuda.a`) on `1x NVIDIA PG509-210` (A100-80GB PCIe, `330 W`, `1410 MHz` SM, `1512 MHz` Mem, CUDA 13.0 / `libcublasLt.so.13`, matched to `PyTorch 2.16.0+cu132`):

- **Gate P (`make verify-train`):** `63/63` public theorems across `bench/verify/train/{TrainArenaProofs.lean,TrainLoraGrpoProofs.lean,diff_planner_check.lean}` (`0 sorry`, `0 native_decide`, `#print axioms` allowlist `propext`/`Classical.choice`/`Quot.sound` only).
  - Proven: 256-byte slab alignment, pairwise non-overlap of all 13 top-level regions and `A_work` overlays, LoRA frozen-base/disjointness, GRPO clipping/KL/sum-zero laws, byte-exact `rfl` parity across `W1_1B_none`, `W1_1B_full`, `W2_3B_full`, `W3_8B_lora`, `W4_8B_grpo`, and boundary shapes (`78/78` control-plane checks in `ext/ml/train/test_pure_aln.aln`).
- **Gate A:** C11 `-std=c11 -Wall -Wextra -Werror -pedantic` header check PASS; `78/78` kernel-arch builds at `0` stack / `0` spills; `compute-sanitizer --tool memcheck` `0` errors (8 smoke suites, incl. `post_commit_nonzero=0` and FFI lease/generation guards), `--tool racecheck` `0` hazards; `bench/ml/train/bench_gemm_parity.py`: `same_cublaslt_file: true`, `fp32_beta1_max_err: 0.0` on all 4 shapes.
  - `bench/ml/train/gate_a_parity.py` ALL 9 checks PASS: `three_way_13_region_parity`, `negative_abi`, `pretrain_d64_untied` `cos=0.999981`, `pretrain_d128_tied_qknorm_llama3` `cos=0.999951`, `pretrain_d64_gradaccum2_unequal` `cos=0.999979`, `trajectory_100step` `max_loss_diff=0.001778` + exact replay, `lora_ckpt_and_empty_skip` `0.0` diff, `graph_vs_eager_step1` bit-exact, `grpo_full` clip commit + atomic skip.
- **Gate R:** `3/3 APPROVE (0C/0H/0M/0L)` on full-tree audit and final delta re-audit.
- **Gate B (`ABBA + BAAB`, 4 isolated processes/arm, `--warmup 5 --steps 10`, PyTorch chunked `torch.compile(mode="default")`; Alien vs PyTorch tok/s):**
  - `W1_1B_none` (`B=4, T=2048, ckpt=none`): `23,133.8` vs `23,193.4`, ratio `0.997x` (block CI95 `[0.996, 0.999]`, `0.26%` parity). `W1_1B_full` (`ckpt=full`): `19,602.0` vs `19,435.0`, **`1.009x`** (CI95 `[1.009, 1.009]`). `W2_3B_full` (`B=2, T=2048`): `6,992.2` vs `6,741.4`, **`1.037x`** (CI95 `[1.037, 1.037]`).
  - `W3_8B_lora` (`r=16, B=4, T=2048, ckpt=full`): `4,485.0` vs `4,137.6`, **`1.085x`** (CI95 `[1.083, 1.087]`). `W4_8B_grpo` (`r=16, P=4, G=8, T=512, ckpt=full`): `3,576.3` vs `3,301.2`, **`1.084x`** (CI95 `[1.083, 1.086]`).
  - Across W1-W4: `12.6x-62.8x` faster clean cold start (Alien `1.38-9.14 s` vs PyTorch `81.77-151.39 s`), `1,325x-6,856x` lower host submit, and up to `14.91 GiB` (`37.6%`) lower NVML VRAM vs chunked PyTorch (W4; `58.3%` lower vs unchunked).

## 11. Wave 2: Hopper (`sm_90a`) Native WGMMA FlashAttention-3 & Dual-Architecture Certification

Hopper (`sm_90a`) FlashAttention-3 forward/backward kernels (Pure-Alien `lib/ptx_models_mods/train_ptx_fa3_sm90.aln`) with bit-identical A100 (`sm_80`) isolation and exact 3-way Lean 4 / Pure-Alien / C slab parity:

- **Kernels (`92/92` kernel-arch builds at `0` stack / `0` spills):** six `sm_90a` entry points (`k_fa3_fwd_d64_sm90`, `k_fa3_fwd_d128_sm90`, `k_fa3_bwd_dkv_dq_d64_sm90`, `k_fa3_bwd_dkv_dq_d128_sm90`, `k_fa3_bwd_dkv_d64_sm90`, `k_fa3_bwd_dkv_d128_sm90`) plus cubin feature probe `k_fa3_sm90a_probe`, guarded by `#if defined(__CUDA_ARCH__) && (__CUDA_ARCH__ == 900) && defined(__CUDA_ARCH_FEAT_SM90_ALL)`.
  - Native `HGMMA.64x64x16.F32.BF16` (`D=64`, `2` CTA/SM) and full-width `HGMMA.64x128x16.F32.BF16` (`D=128` forward `P @ V` and backward `dV`/`dK` via `SWIZZLE_128B` half-tile `LBO`), PTX ISA 8.x `.pred` `scale-d` operands.
  - Also `fence.proxy.async.shared::cta` SMEM handoffs, warpgroup-scoped `barrier.sync 1/2, 128`, double-buffered `Q`/`dO` prefetch, back-to-back async WGMMA (`dV`/`dK` + `dQ`) on `D=64`, `red.relaxed.gpu.global.add.v2.f32` (`REDG.E.ADD.F32x2`), `__fmul_rn` score-scaling parity, `1024 B` SMEM alignment traps.
  - `cudaGraphUpload` pre-uploads graphs. The PyTorch references read logical CUDA device 0 through Torch and call
    [`gpu_specs.aln`](../../../bench/ml/train/gpu_specs.aln) for missing metadata and dense peaks. The helper needs
    `alien-run`, `alien` and `alien-compiler` in the checkout's `build/`, or all three on `PATH`. Unknown GPUs have no inferred peak.
    With `--peak-tflops`, the PyTorch training reference can use Torch metadata and the supplied BF16 peak if the helper fails.
  - Benchmark both arms with [`bench/ml/train/bench_abba.aln`](../../../bench/ml/train/bench_abba.aln), which writes the results JSON. Compile it to see progress:
    `build/alien --lib-dir lib --lib-dir bench/ml/train -O2 --file bench/ml/train/bench_abba.aln --bin bench_abba`, then `./bench_abba --help`.
  - It finds device 0 with `nvidia-smi` and shares the peak lookup in `bench_abba_core.aln` with the PyTorch references.
    On a host with several GPUs, set `CUDA_VISIBLE_DEVICES` to a GPU UUID.
  - Medians and quartiles use linear-time selection. The 95% intervals use 2,000 bootstrap resamples from SplitMix64 with a fixed seed:
    of runs for one arm, and of whole blocks for the speedup. Intervals in results from the former Python runner used another generator.
  - Format certified results with `build/alien-run --lib-dir lib --lib-dir bench/ml/train bench/ml/train/format_dual_scorecard.aln --a100 bench/ml/train/results.json --h100 bench/ml/train/results_h100_fp8.json`.
    Omit either input for a single GPU. Use `--out PATH` to replace a regular file atomically instead of printing the scorecard.
  - `--out` assumes a single writer in a trusted output directory. It writes and syncs a temporary sibling, checks that the
    sibling's name still refers to the same inode, then calls `renameat2` in the pinned directory. A substituted sibling
    is rejected and left in place. `renameat2` takes names rather than descriptors, so another process with write access to
    that directory could still swap the name between the check and the rename.
  - Every directory from the root (or the current directory for a relative path) through the output directory must be
    readable as well as searchable, and must not be a symlink. The formatter opens each one for reading because `fd-openat` has no `O_PATH` mode.
  - On Linux, `--out` fails before creating the sibling when `/proc/self/limits` is unreadable, when the soft file size limit is
    smaller than the output, or when a finite limit exceeds `9223372036854775807`.
- **Physical H100 (`sm_90a`, `132` SMs, `95.1 GiB`, `989.4 TFLOPS` BF16) gates:** memcheck `0` errors (8 suites), racecheck `0` hazards;
  - `bench/ml/train/gate_a_results_h100.json` ALL 9 checks PASS (`pretrain_d64_untied` `cos=0.999981`, `pretrain_d128_tied_qknorm_llama3` `cos=0.999956`, `pretrain_d64_gradaccum2_unequal` `cos=0.999980`, `trajectory_100step` `max_loss_diff=0.001728` + `det_replay_exact=true`, `lora_ckpt_and_empty_skip` `0.0`, `graph_vs_eager_step1` bit-exact, `grpo_full` PASS); Gate R `3/3 APPROVE (0C/0H/0M)`.
- **H100 ABBA (`bench/ml/train/results_h100.json`, same protocol, vs `PyTorch 2.17 + CUDA 13.3 + torch.compile(mode="default")`; tok/s):** `W1_1B_none` **`53,971.4`** vs `53,695.9` (**`1.006x` `#1`**, CI95 `[1.006, 1.006]`); `W1_1B_full` **`46,275.9`** vs `45,023.3` (**`1.029x` `#1`**, `[1.028, 1.030]`); `W2_3B_full` **`16,151.0`** vs `15,130.6` (**`1.067x` `#1`**, `[1.066, 1.068]`);
  - `W3_8B_lora` **`11,175.2`** vs `10,195.2` (**`1.096x` `#1`**, `[1.096, 1.097]`); `W4_8B_grpo` **`9,170.7`** vs `8,368.8` (**`1.096x` `#1`**, `[1.096, 1.096]`). Also `12.5x-85.8x` faster cold start and up to `14.44 GiB` (`36.9%`) lower VRAM (W4; Alien FP32 GRPO head logits vs PyTorch BF16 widened to FP32).

## 12. Wave 3: Hopper (`sm_90a`) Native FP8 (`E4M3` / `E5M2`) Training Certification

Native Hopper dynamic per-tensor FP8 training (`E4M3` forward, `E5M2 x E4M3` backward `dgrad`/`wgrad`; Pure-Alien `lib/ptx_models_mods/train_ptx_fp8.aln`, `AT_ABI_VERSION = 2`, `--fp8 1`) with zero A100 or BF16 regressions (`sz == 0` for all 4 FP8 regions when `use_fp8 == 0`; fail-closed `AT_ERR_UNSUPPORTED` when `sm_arch != 90`):

- **Architecture & proofs (`114/114` kernel-arch builds at `0` stack / `0` spills; `77/77` Lean 4 theorems; `105/105` Pure-Alien checks):** four monotonically carved 256B-aligned FP8 regions (`off_w_fp8`, `off_w_fp8_t`, `off_fp8_scales`, `off_fp8_work`) proven pairwise disjoint and byte-exact 3-way.
  - Parity spans Lean 4 (`bench/verify/train/TrainArenaProofs.lean`, `diff_planner_check.lean` `calcSlabFp8Tail` kernel `rfl`), Pure-Alien (`ext/ml/train/train_planner.aln`, `test_pure_aln.aln`), and live C (`bench/ml/train/gate_a_parity.aln`).
  - Dynamic per-tensor scaling: `denom = fmaxf(amax, 1e-12f)` for nonzero finite tensors, unit scale for exact zero, sticky `state->found_nonfinite` + `qNaN` `inv_scale` on nonfinite inputs; fused CTA-reduced `amax` producers (`k_fp8_rmsnorm_fwd_amax`, `k_fp8_add_rmsnorm_fwd_amax`, `k_fp8_swiglu_fwd_amax`, `k_fp8_swiglu_bwd_amax`).
  - Bounded 1D `uint64_t` grid-stride `64x64` XOR-swizzled `uint32_t sm_w[64][17]` dual-output transpose+quantizer (`k_fp8_transpose_quant`); `cuBLASLt` `TN` FP8 GEMM runner (`LtRunner::run_rowmajor_fp8_tn`, `Fp8GemmKey` 40-byte zero-padding layout).
  - Frozen LoRA/GRPO 8B base weights are quantized and transposed ONCE at init/load (`0.0 ms` per step); Pretrain refreshes FP8 weight caches once per committed optimizer step.
- **Physical H100 (`1,978.8 TFLOPS` FP8 dense) gates:** memcheck `0` errors (9 suites incl. 7 FP8 sub-cases), racecheck `0` hazards (FP8 and FA3, `--fp8-eager`); Gate R `3/3 APPROVE (0C/0H/0M)`.
  - `bench/ml/train/gate_a_results_h100.json` ALL 10 checks PASS: 17-region FP8 3-way parity across `W1..W4`; single-step FP8 grad cosine `0.994420` (`d64_none`) and `0.990108` (`d128_full_k2_qkn`); byte-exact LoRA `full vs none` pre-optim grads and weights; GRPO `K=2` sticky nonfinite rollback and byte-exact recovery;
  - 100-step FP8 convergence `6.2595 -> 0.0027` (`max_diff_vs_bf16 = 0.050052`, `max_diff_vs_torchao_fp8 = 0.027526`), `det_replay_exact = true`, `graph_vs_eager_exact = true`.
- **H100 FP8 ABBA (`bench/ml/train/results_h100_fp8.json`, vs `PyTorch 2.17 + CUDA 13.3 + torchao Float8 (tensorwise) + torch.compile(mode="default")`; tok/s):** `W1_1B_none` **`54,092.9`** vs `49,832.6` (**`1.085x` `#1`**, CI95 `[1.085, 1.086]`); `W1_1B_full` **`52,313.4`** vs `47,903.5` (**`1.092x` `#1`**, `[1.092, 1.093]`, `+13.0%` over H100 BF16); `W2_3B_full` **`18,686.0`** vs `15,793.8` (**`1.183x` `#1`**, `[1.182, 1.184]`, `+15.7%`);
  - `W3_8B_lora` **`14,468.6`** vs `12,061.5` (**`1.199x` `#1`**, `[1.199, 1.200]`, `+29.5%`); `W4_8B_grpo` **`12,571.8`** vs `10,625.6` (**`1.183x` `#1`**, `[1.182, 1.184]`, `+37.1%`). Also `18.2x-187.5x` faster cold start; Alien retains `W_base` BF16 plus a `+13.22-13.44 GiB` FP8 tail on 8B LoRA/GRPO (`13.00 GiB` `W_fp8`/`W_fp8_t` + scales/work).

## 13. Wave 3E (P2-W9): 100% Pure-Alien PTX 7.8/8.5 & Host Engine Port (Zero CUDA Files)

Retired all `7` `.cu`/`.cuh` files (`-8,087` CUDA LOC; `0` remain in `ext/ml/train/`), eliminating `nvcc` and `libcudart` while preserving the exact `32` C-ABI v2 exports (`alien_train_cuda.h`, `at_exports.map`, `DF_1_NODELETE`), `at_arena_leaves.o` 3-way slab parity, and `ext/ml/hopper/h100_cu_driver.c` at `+0` C LOC:

- **PTX modules (`lib/ptx_models_mods/train_ptx_*.aln`, `8/8` `--caps none`):** `train_ptx_core.aln` (9 kernels), `train_ptx_norm.aln` (13), `train_ptx_loss_opt.aln` (8), `train_ptx_fa2_fwd.aln` (2), `train_ptx_fa2_bwd.aln` (7), `train_ptx_fp8.aln` (11 `sm_90a` FP8), `train_ptx_fa3_sm90.aln` (7 `sm_90a` WGMMA FA3 + probe), `train_ptx_all.aln`; `96/96` `ptxas -O3` at `0` stack / `0` spills.
- **GPU-free & host verification (`tests/ml/llm/m37_train_cuda_pure_aln_test.aln`, `make test-ml-train`, `make -C ext/ml/train test-host spill-gate`):** `0` `.cu`/`.cuh`, `0` `nvcc`/`libcudart`; stock `$(CUDA_LIB)/stubs` link with empty default `CUDA_RPATH_FLAGS` (zero `DT_RPATH`/`DT_RUNPATH` on `libalien_train_cuda.so`;
  - `make smoke`/`sanitize` pass `LD_LIBRARY_PATH=$(CUDA_LIB)`; direct users on hosts where `$(CUDA_LIB)` is not in `ldconfig` set `LD_LIBRARY_PATH=<CUDA_LIB>` or build with `CUDA_RPATH_FLAGS=-Wl,-rpath,<CUDA_LIB>`).
  - `96/96` 0-stack/0-spill/0-warning (O(N) case-insensitive parser with non-digit boundary + mixed-case negative tests matching `Makefile`), exact `32` `at_*` exports, `DF_1_NODELETE`.
  - Full mock CUDA Driver + cuBLASLt coverage of all `32` exports: binary32 `lr = 10.0f, wd = 0.1f` boundary & `-1e-50` pre-narrowing rejection, `strtol`-compatible `ALIEN_TRAIN_SM90_FA3` parsing incl. `\v+0` and `\f-0`, `at_ffi_*` lease registry, forged/stale handles, 64-bit `sync_after`, 64-slot boundary, `0x80000000` generation rollover;
  - plus poisoned-engine quarantine, `--wrap=free` + `cuMemFree_v2` dual-endpoint FA3 probe DMA quarantine across deferred sync, FP8 (`CUDA_R_8F_E4M3`) & BF16 (`CUDA_R_16BF`) GEMM cache non-collision at `2^28 + 256` vs `256`, 140-layer Hopper FP8 step, non-Hopper FP8 fail-closed, pre-queued pending `pthread_cancel`.
- **Live A100 (`libalien_train_cuda.so` SHA-256 `90d1a8d52702dc2d2a7eb13ec9ce3a5ac03eeac5ad1a45bfb9d5dc87d3ab6d77`, default `make`, zero `DT_RPATH`, verbatim `bench/ml/train/gate_a_parity.py` SHA-256 `5c4a228e...`):** `test_at_smoke` `9/9`; `gate_a_parity.py` ALL PASS (AdamW nonfinite rollback at `lr=1e38, wd=0` preserving `uint32` weight bits; multi-block `T=512` FA2 parity `Dh=64/128`, `det=1/0`, `cos=0.999960..0.999982`;
  - signed GRPO KL FP64 oracle parity over `|diff| < 0.25` and `|diff| >= 0.25`: `rel=0.00118..0.00376`, `g_cos=0.997528..0.999886`; 100-step trajectory; LoRA full vs none and Graph vs Eager bit-exact; FP8 non-Hopper `-6`); all 4 `compute-sanitizer` tools clean (`memcheck=0`, `synccheck=0`, `racecheck=0 hazards`, `initcheck=0`).
- **Live H100 (`SM 9.0`, identical `libalien_train_cuda.so` `90d1a8d5...` and `gate_a_parity.py` `5c4a228e...`):** `test_at_smoke` `9/9`.
  - `cuLibraryGetKernel`/`cuLaunchKernel` dispatch counts proving every FA3 kernel ran (`k_fa3_sm90a_probe`: `16`, `k_fa3_fwd_d64_sm90`: `78`, `k_fa3_fwd_d128_sm90`: `120`, `k_fa3_bwd_dkv_dq_d64_sm90`: `42`, `k_fa3_bwd_dkv_dq_d128_sm90`: `12`, `k_fa3_bwd_dkv_d64_sm90`: `18`, `k_fa3_bwd_dkv_d128_sm90`: `46`), all `11` FP8 kernels, and `k_flat_adamw_validate` (`48`); `--fp8-eager` `7/7`.
  - `gate_a_parity.py` ALL PASS: AdamW rollback (`lr=1e38, wd=0`, `uint32` bit-exact).
    - Hopper FP8 grad cosine `> 0.99` (`fp8_pretrain_d64_none cos=0.994420`, `fp8_pretrain_d128_full_k2_qkn cos=0.990108`), 100-step FP8 convergence (`6.2595 -> 0.0027`, `max_diff_bf16=0.049625`, `det=exact`, `graph=exact`; `[SKIP] fp8_torchao_trajectory: torchao not installed` when absent), `T=512` FA3/FA2 parity (`cos=0.999960..0.999982`), GRPO KL oracle (`rel=0.00047..0.00217`, `g_cos=0.997022..0.999896`); all 4 sanitizer tools clean.
- **H100 3-block ABBA vs pinned pre-port CUDA C++ (Pure-Alien `f86e9ff4...`, same PTX & hot kernels as `90d1a8d5...`, vs `c3b92b02...`, 6+6 samples):** FP8 grad parity `d64_none cos=1.00000000 (rel=7.01e-7)`, `d128_k2_qkn cos=1.00000000 (rel=1.16e-6)`; tok/s `W1_1B_none_bf16` `63,249.8` vs `63,901.8` (`0.9898x`), `W1_1B_none_fp8` `70,018.7` vs `71,050.2` (`0.9855x`), `W1_1B_full_bf16` `53,205.7` vs `53,569.4` (`0.9932x`),
  - `W2_3B_full_bf16` `20,060.3` vs `19,997.6` (`1.0031x`), `W3_8B_lora_bf16` `11,596.2` vs `11,555.3` (`1.0035x`), `W4_8B_grpo_bf16` `9,350.5` vs `9,346.5` (`1.0004x`); cold start within `0.01 s` (`0.37-1.03 s`). Full W1-W4 ABBA JSON refresh vs PyTorch + torchao is follow-up work.
