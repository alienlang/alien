/*
 * Alien-ML Tier P1-A Batch 1: Hopper H100 (sm_90a) Native C-ABI Contract
 *
 * Host-visible parameter validation:
 *   Every entrypoint checks target GPU architecture (compute capability 9.0, sm_90a),
 *   pointer non-nullness and required alignments, dimension bounds, divisibility,
 *   and explicit workspace capacities fail-closed BEFORE enqueuing any GPU memset
 *   or kernel launch, returning cudaError_t (0 == cudaSuccess).
 *   Note: Pure-Alien PTX 8.5 kernels keep IEEE-754 arithmetic (<=1 ULP Cody-Waite
 *   expf; GEGLU uses tanh.approx.f32); shim needs CUDA>=12.5, binds stream/dev-0
 *   ctx, links -z nodelete, deferred cancel only, logs stderr unless ALIEN_H100_QUIET=1.
 *
 * Caller memory contract (not observable from raw C pointers):
 *   - All input/output/workspace buffers must be disjoint and sized to at least
 *     the documented element counts below, remaining valid until `stream` drains.
 *   - Required alignments:
 *       * Vectorized BF16/FP16 tensor buffers: 16 B (decode O: 8 B; rowwise x,
 *         QKV norm weights/dw: 2 B; kvq_write k/v_new & caches: 4 B).
 *       * FP8 E4M3 buffers: 16 B for tensor quant/dequant/transpose qt/WGMMA,
 *         8 B for transpose dual q, 1 B for rowwise q.
 *       * Scalar float / int32_t / uint32_t buffers: 4 B (part_o: 16 B;
 *         part_lse: 8 B for float2 (m, l) pairs; SwiGLU dbias_part: 16 B).
 *   - Device-side metadata:
 *       * Out-of-range physical page IDs (<0 or >=num_pages) mask to -INFINITY;
 *         context_lens outside [0, max_blocks*16] write NaN; kvq slots >=0 unique.
 */
#ifndef ALIEN_H100_BATCH1_H
#define ALIEN_H100_BATCH1_H

#include <stdint.h>

#ifdef __cplusplus
extern "C" {
#endif

/* Workspace & Split-K sizing helpers (return 0 on invalid/overflowing dims) */
int64_t alien_h100_flash_decode_lse_floats(int B, int Hq, int S);
int64_t alien_h100_qkv_rope_bwd_workspace_floats(int hq, int hkv, int D);
int64_t alien_h100_swiglu_bwd_workspace_floats(int M, int H);
int alien_h100_kvq_decode_pick_splits(int B, int Hkv, int max_blocks);

/* Suite 1: Flash-Decode (D=128, BF16/FP16, dense or paged, 1 <= S <= 256)
 * Extents: Q,O:[B,Hq,128]; K,V:dense[B,Hkv,Tkv,128] or paged[num_pages,Hkv,page_size,128];
 *          part_o:[B,Hq,S,128] float; part_lse:[B,Hq,S,2] float (m, l pairs). */
int alien_h100_flash_decode(
    const void *Q, const void *K, const void *V, const int32_t *block_table,
    void *O, float *part_o, float *part_lse,
    int B, int Hq, int Hkv, int Tkv, int S, int page_size, int max_pages, int num_pages,
    float scale, int is_fp16, int is_paged, void *stream);

/* Suite 2: Native FP8 Quant / Rowwise / Transpose / Dequant / WGMMA GEMM */
int alien_h100_fp8_quant_tensor(
    const void *x, void *q, uint32_t *d_amax_bits,
    float *out_amax, float *out_scale, float *out_inv_scale,
    int64_t n, void *stream);

int alien_h100_fp8_quant_rowwise(
    const void *x, void *q, float *inv_scale,
    int M, int K, void *stream);

int alien_h100_fp8_quant_transpose(
    const void *x, void *q, void *qt, uint32_t *d_amax_bits,
    float *out_amax, float *out_scale, float *out_inv_scale,
    int M, int K, int write_q, void *stream);

int alien_h100_fp8_dequant(
    const void *q, const float *inv_scale, void *out,
    int64_t n, void *stream);

int alien_h100_fp8_wgmma_gemm(
    void *A_fp8, void *B_fp8, void *C_bf16,
    const float *scale_a, const float *scale_b,
    int M, int N, int K, void *stream);

/* Suite 3: Fused QKV + QK-RMSNorm + Half-Split RoPE (BF16, D in {128, 256}) */
int alien_h100_qkv_rope_fwd(
    const void *qkv, const float *cos_tab, const float *sin_tab,
    const void *wq, const void *wk,
    void *q_out, void *k_out, void *v_out, float *q_rstd, float *k_rstd,
    int n_tok, int hq, int hkv, int D, int has_qkn, int save_rstd, void *stream);

int alien_h100_qkv_rope_bwd(
    const void *qkv, const float *cos_tab, const float *sin_tab,
    const void *wq, const void *wk,
    const float *q_rstd, const float *k_rstd,
    const void *dq, const void *dk, const void *dv,
    void *dqkv, void *dw_q, void *dw_k, float *dw_part, int64_t dw_part_elems,
    int n_tok, int hq, int hkv, int D, int has_qkn, void *stream);

/* Suite 4: Fused SwiGLU / GEGLU / ReGLU (BF16, act in {0,1,2}, H%8==0) */
int alien_h100_swiglu_fwd(
    const void *gu, const void *bias, void *y,
    int M, int H, int act, int has_bias, void *stream);

int alien_h100_swiglu_bwd(
    const void *gu, const void *bias, const void *dy,
    void *dgu, void *dbias, float *dbias_part, int64_t dbias_part_elems,
    int M, int H, int act, int has_bias, void *stream);

/* Suite 5: Paged INT8 & HW FP8 KV-Cache Write + Decode (D=128, page_size=16)
 * Extents: part_o:[B,Hq,S,128] float; part_lse:[B,Hq,S,2] float (m, l pairs). */
int alien_h100_kvq_write(
    const void *k_new, const void *v_new,
    void *k_cache, void *v_cache, float *k_scales, float *v_scales,
    const int32_t *slot_mapping,
    int n_tok, int Hkv, int page_size, int num_pages, int is_fp8, void *stream);

int alien_h100_kvq_decode(
    const void *Q, const void *K_cache, const void *V_cache,
    const float *K_scales, const float *V_scales,
    const int32_t *block_table, const int32_t *context_lens,
    void *O, float *part_o, float *part_lse,
    int B, int Hq, int Hkv, int max_blocks, int num_pages, int S,
    float scale, int is_fp8, void *stream);

#ifdef __cplusplus
}
#endif

#endif /* ALIEN_H100_BATCH1_H */
