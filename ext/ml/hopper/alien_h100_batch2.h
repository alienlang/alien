/*
 * Alien-ML Hopper (sm_90a) Batch 2 Fused Kernel Suite - C ABI
 *
 * Pure-OSS Hopper (NVIDIA H100, sm_90a) backend covering 4 ML suites:
 *   1. m40_moe_gate_dispatch:  Fused Softmax+TopK + 0-Atomic Parallel Scan + Permute + Combine
 *   2. embed:                  Zero-KV-Cache Ragged Varlen FA (D=64/128) + FP64 Pool+L2Norm
 *   3. w4a16_llama3_8b_oss:    Fused 128b W4A16 GEMV + 4-way K-split TC GEMM + Add+RMSNorm
 *   4. oss_frameworks:         Fused W8A16 GEMV + 4-way K-split TC GEMM + Dh=64 QKV+RoPE
 *
 * Return codes (all entrypoints except workspace size query):
 *   0   Success (kernel(s) enqueued cleanly on stream).
 *  -1   Invalid argument (null pointer, non-positive / out-of-range dimension, int32 overflow).
 *  -2   Unsupported CUDA device (requires exact Hopper sm_90a, compute capability 9.0).
 *  -3   Invalid pointer alignment or forbidden input/output pointer overlap/aliasing.
 * -10   CUDA kernel launch or runtime error (inspect via cudaGetLastError()).
 *
 * Aliasing contract: all distinct input and output buffers must be non-overlapping unless
 * explicitly marked inout (in rmsnorm/add_rmsnorm, Y == X / Y == X_inout exact in-place is
 * permitted; partial overlap or overlap with R or W is rejected with -3).
 */
#ifndef ALIEN_H100_BATCH2_H
#define ALIEN_H100_BATCH2_H

#include <stddef.h>
#include <stdint.h>

#ifdef __cplusplus
extern "C" {
#endif

/* ---- Suite B2-1: MoE Gate + Top-K + 0-Global-Atomic Parallel Scan + Permute + Combine ----
 * Constraints: 1 <= N, 1 <= E <= 256, 1 <= K <= min(8, E), (int64_t)N * K <= INT32_MAX.
 * Special-value & tie policy:
 *   - Top-K selects on raw FP32 logits (exact ties break to lowest expert index; +Inf wins
 *     raw-logit Top-K on rows without NaN, while NaN rows deterministically pick 0..K-1).
 *   - Softmax over E experts uses IEEE-754 expf: any NaN or +Inf in a row yields NaN weights
 *     (matching IEEE-754 F.softmax); all -Inf yields uniform 1.0f / K across the top-K experts.
 *   - Aux-loss reduction is 0-atomic and bit-reproducible across runs.
 *   - Stable slot_map orders tokens ascending within each expert (bit-exact with stable argsort).
 *   - offsets has length E + 1 with offsets[0] == 0 and offsets[E] == N * K (including E == 256).
 */
size_t alien_h100_moe_workspace_bytes(int N, int E, int K);

int alien_h100_moe_gate_dispatch_bf16(
    const uint16_t *logits, int N, int E, int K,
    int32_t *topk_idx, float *topk_w,
    int32_t *counts, int32_t *offsets, int32_t *slot_map,
    float *aux_loss_out, void *workspace, size_t workspace_bytes,
    void *stream);

/* Caller-supplied slot_map entries in [0, N * K) must be mutually unique across all (t, k)
 * pairs (guaranteed when produced by alien_h100_moe_gate_dispatch_bf16); duplicate in-range
 * slots cause concurrent writes to the same X_perm row and optional W_perm entry. */
int alien_h100_moe_permute_bf16(
    const uint16_t *X, const int32_t *slot_map, const float *topk_w,
    uint16_t *X_perm, float *W_perm,
    int N, int D, int K, void *stream);

int alien_h100_moe_combine_bf16(
    const uint16_t *Y_perm, const int32_t *slot_map, const float *topk_w,
    uint16_t *Y_out,
    int N, int D, int K, void *stream);

/* ---- Suite B2-2: Ragged Varlen Attention (Zero KV Cache) + FP64 Pool + L2 Norm ----
 * Constraints: 1 <= B <= 65535, 1 <= Hq <= 65535, 1 <= Hkv <= Hq (Hq % Hkv == 0),
 *   D in {64, 128}, total_tok >= 1, 1 <= max_seqlen <= INT32_MAX - 63, finite scale.
 * Bounds & isolation contract:
 *   - cu_seqlens has length B + 1 and must cover the packed buffer exactly:
 *     cu_seqlens[0] == 0, cu_seqlens[B] == total_tok, 0 <= s0 <= s1 <= total_tok, and
 *     (s1 - s0) <= max_seqlen. Calls with B <= 512 and total grid_ctas * B <= 128M validate
 *     inline (empty/locally-invalid non-poison CTAs exit in O(1)); larger/skewed calls run a
 *     single-CTA O(B) pre-pass once per call. Any invalid span fails closed by writing NaN
 *     across all [0, total_tok) output rows without OOB access.
 *   - Causal mode (is_causal != 0) guarantees bit-exact output prefix isolation even if
 *     future V rows contain NaN, +/-Inf, or large values (cooperative preload reads up to
 *     the CTA query-tile limit; masked/non-finite diagonal rows are isolated per row).
 *   - Rows whose normalized softmax weights underflow below FLT_MIN (score spread > ~87)
 *     escalate to the exact FP64 row fallback for IEEE-754 accuracy (perf cliff if triggered).
 */
int alien_h100_embed_varlen_fa_bf16(
    const uint16_t *Q, const uint16_t *K, const uint16_t *V,
    const int32_t *cu_seqlens, uint16_t *O,
    int B, int Hq, int Hkv, int D, int total_tok, int max_seqlen,
    int64_t q_stride_t, int64_t k_stride_t, int64_t v_stride_t,
    float scale, int is_causal, void *stream);

/* pool_mode: 0 = last-token, 1 = mean-pool, 2 = CLS (first token).
 * Requires exact packed cu_seqlens coverage: cu_seqlens[0] == 0, cu_seqlens[B] == total_tok,
 * and 0 <= s0 <= s1 <= total_tok (invalid spans fail closed by writing NaN across all B rows).
 * L2 normalization matches PyTorch F.normalize: x / max(||x||_2, eps) in FP64 (NaN norm
 * propagates NaN). eps must be finite and >= 0.0f; zero rows with eps == 0.0f output 0.0f. */
int alien_h100_embed_pool_l2norm_bf16(
    const uint16_t *H, const int32_t *cu_seqlens, uint16_t *Y,
    int B, int D, int total_tok, int pool_mode, float eps, void *stream);

/* ---- Suite B2-3 & B2-4: W4A16 & W8A16 GEMV/TC-GEMM + Dequant + Fused Add+RMSNorm ----
 * Unified dequantization contract (shared by GEMV, TC GEMM, and standalone dequant):
 *   - W4A16: signed q in [-8, +7], group_size = 128, w_bf16 = BF16((float)q * scale).
 *     K >= 128 and K % 128 == 0; supports arbitrary positive N (including odd N) and 2B-aligned Y.
 *     M <= 2 uses 128-bit LDG.128 GEMV; M >= 3 uses 2D-grid 4-way K-split Tensor Core GEMM.
 *   - W8A16: signed int8 q in [-128, +127], per-channel scale, w_bf16 = BF16((float)q * scale).
 *     K >= 16 and K % 16 == 0; supports arbitrary positive N (including odd N) and 2B-aligned Y.
 *     M <= 2 uses vectorized GEMV; M >= 3 uses 2D-grid 4-way K-split Tensor Core GEMM.
 */
int alien_h100_w4a16_gemv_bf16(
    const uint16_t *X, const uint32_t *W_q, const uint16_t *scales,
    uint16_t *Y, int M, int N, int K, void *stream);

int alien_h100_w4a16_dequant_bf16(
    const uint32_t *W_q, const uint16_t *scales, uint16_t *W_out,
    int N, int K, void *stream);

int alien_h100_w8a16_gemv_bf16(
    const uint16_t *X, const int8_t *W_q, const uint16_t *scales,
    uint16_t *Y, int M, int N, int K, void *stream);

int alien_h100_w8a16_dequant_bf16(
    const int8_t *W_q, const uint16_t *scales, uint16_t *W_out,
    int N, int K, void *stream);

/* Fused RoPE + Q/K/V split for head_dim = 64 (Llama-3 1B). */
int alien_h100_qkv_rope_d64_bf16(
    const uint16_t *QKV, const float *cos_tab, const float *sin_tab,
    const int32_t *pos_ids, uint16_t *Q_out, uint16_t *K_out, uint16_t *V_out,
    int n_tok, int Hq, int Hkv, int max_pos, void *stream);

/* Single-pass FP64 reduction + vectorized BF16 RMSNorm & Fused Residual Add + RMSNorm.
 * eps must be finite and >= 0.0f. Matches x * W / sqrt(mean(x^2) + eps) on +/-Inf and NaN;
 * zero rows with eps == 0.0f output 0.0f even if W is +/-Inf. Rejects overlapping R/W or partial overlap with -3. */
int alien_h100_rmsnorm_bf16(
    const uint16_t *X, const uint16_t *W, uint16_t *Y,
    int M, int D, float eps, void *stream);

int alien_h100_add_rmsnorm_bf16(
    uint16_t *X_inout, const uint16_t *R, const uint16_t *W, uint16_t *Y,
    int M, int D, float eps, void *stream);

#ifdef __cplusplus
}
#endif
#endif /* ALIEN_H100_BATCH2_H */
