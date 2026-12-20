/* Alien-ML Hopper sm_90a Batch 1 Hardened C-ABI Wrapper & Non-Zero Verification Binary.
 * Every entrypoint validates pointers, alignment, dimensions, divisibility, workspace capacities,
 * and architecture invariants fail-closed before issuing any CUDA operation.
 */
#include "alien_h100_batch1.h"
#include "h100_flash_decode.cuh"
#include "h100_fp8_quant_wgmma.cuh"
#include "h100_fused_qkv_rope.cuh"
#include "h100_fused_swiglu.cuh"
#include "h100_kv_quant_decode.cuh"

#include <atomic>
#include <math.h>
#include <stdio.h>
#include <stdlib.h>

static std::atomic<uint64_t> g_wgmma_smem_configured_mask{0ULL};

extern "C" {

int64_t alien_h100_flash_decode_lse_floats(int B, int Hq, int S) {
    if (B <= 0 || B > 65535 || Hq <= 0 || Hq > 65535 || S <= 0 || S > 256) return 0;
    return 2LL * (int64_t)B * (int64_t)Hq * (int64_t)S;
}

int64_t alien_h100_qkv_rope_bwd_workspace_floats(int hq, int hkv, int D) {
    if (hq <= 0 || hkv <= 0 || (D != 128 && D != 256)) return 0;
    int64_t htot = (int64_t)hq + 2LL * (int64_t)hkv;
    if (htot <= 0 || htot > 65535) return 0;
    int stripes = h100_qkv_rope_bwd_stripes(hq, hkv);
    if (stripes <= 0) return 0;
    int64_t n_q = (int64_t)hq * stripes;
    int64_t n_k = (int64_t)hkv * stripes;
    int64_t sc_q = h100_qkv_rope_bwd_tree_scratch_rows(n_q);
    int64_t sc_k = h100_qkv_rope_bwd_tree_scratch_rows(n_k);
    int64_t sc = (sc_q > sc_k) ? sc_q : sc_k;
    return (n_q + n_k + sc) * (int64_t)D;
}

int64_t alien_h100_swiglu_bwd_workspace_floats(int M, int H) {
    if (M <= 0 || H <= 0 || (H & 7) != 0) return 0;
    int stripes = h100_swiglu_bwd_stripes(M, H);
    if (stripes <= 0) return 0;
    return (int64_t)stripes * (2LL * (int64_t)H);
}

int alien_h100_kvq_decode_pick_splits(int B, int Hkv, int max_blocks) {
    if (B <= 0 || B > 65535 || Hkv <= 0 || Hkv > 65535 || max_blocks <= 0) return 0;
    int64_t cap = (int64_t)max_blocks * 16LL;
    int tkv = (cap > 2147483647LL) ? 2147483647 : (int)cap;
    return h100_pick_kvq_splits(B, Hkv, tkv);
}

/* Suite 1: Flash-Decode (D = 128, 1 <= Hq/Hkv <= 8, 1 <= S <= 256). */
int alien_h100_flash_decode(
    const void *Q, const void *K, const void *V, const int32_t *block_table,
    void *O, float *part_o, float *part_lse,
    int B, int Hq, int Hkv, int Tkv, int S, int page_size, int max_pages, int num_pages,
    float scale, int is_fp16, int is_paged, void *stream) {
    if (!h100_is_aligned(Q, 16) || !h100_is_aligned(K, 16) || !h100_is_aligned(V, 16) ||
        !h100_is_aligned(O, 8) || !h100_is_aligned(part_o, 16) || !h100_is_aligned(part_lse, 8))
        return (int)cudaErrorInvalidValue;
    if (B <= 0 || Hq <= 0 || Hkv <= 0 || Tkv < 0 || S <= 0 || S > 256)
        return (int)cudaErrorInvalidValue;
    if (B > 65535 || Hkv > 65535 || Hq > 65535)
        return (int)cudaErrorInvalidValue;
    if ((Hq % Hkv) != 0 || (Hq / Hkv) > 8)
        return (int)cudaErrorInvalidValue;
    if (is_paged) {
        if (!h100_is_aligned(block_table, 4) || page_size < 16 || (page_size & 15) != 0 ||
            max_pages <= 0 || num_pages <= 0)
            return (int)cudaErrorInvalidValue;
        if ((int64_t)Tkv > (int64_t)max_pages * (int64_t)page_size)
            return (int)cudaErrorInvalidValue;
    }
    cudaError_t arch_err = h100_check_sm90a_device();
    if (arch_err != cudaSuccess) return (int)arch_err;
    return (int)h100_launch_flash_decode(
        Q, K, V, block_table, O, part_o, part_lse,
        B, Hq, Hkv, Tkv, S, page_size, max_pages, num_pages,
        scale, is_fp16 != 0, is_paged != 0, (cudaStream_t)stream);
}

/* Suite 2: FP8 Tensor Quantization (arbitrary n >= 0). */
int alien_h100_fp8_quant_tensor(
    const void *x, void *q, uint32_t *d_amax_bits,
    float *out_amax, float *out_scale, float *out_inv_scale,
    int64_t n, void *stream) {
    if (n < 0) return (int)cudaErrorInvalidValue;
    if (n > 0 && (!h100_is_aligned(x, 16) || !h100_is_aligned(q, 16) ||
        !h100_is_aligned(d_amax_bits, 4) || !h100_is_aligned(out_amax, 4) ||
        !h100_is_aligned(out_scale, 4) || !h100_is_aligned(out_inv_scale, 4)))
        return (int)cudaErrorInvalidValue;
    cudaError_t arch_err = h100_check_sm90a_device();
    if (arch_err != cudaSuccess) return (int)arch_err;
    if (n == 0) return (int)cudaSuccess;
    cudaStream_t st = (cudaStream_t)stream;
    cudaError_t err = cudaMemsetAsync(d_amax_bits, 0, sizeof(uint32_t), st);
    if (err != cudaSuccess) return (int)err;
    int64_t n16 = n >> 4;
    int64_t b1 = (n16 > 0) ? ((n16 - 1) / 256 + 1) : 1;
    if (b1 > (int64_t)ALIEN_H100_SM_COUNT * 8) b1 = (int64_t)ALIEN_H100_SM_COUNT * 8;
    k_h100_fp8_amax_bf16<<<(int)b1, 256, 0, st>>>((const __nv_bfloat16 *)x, d_amax_bits, n);
    err = cudaGetLastError();
    if (err != cudaSuccess) return (int)err;
    int64_t b2 = (n16 > 0) ? ((n16 - 1) / 256 + 1) : 1;
    if (b2 > (int64_t)ALIEN_H100_SM_COUNT * 32) b2 = (int64_t)ALIEN_H100_SM_COUNT * 32;
    k_h100_fp8_quant_tensor_bf16<<<(int)b2, 256, 0, st>>>(
        (const __nv_bfloat16 *)x, d_amax_bits, (__nv_fp8_e4m3 *)q,
        out_amax, out_scale, out_inv_scale, n);
    return (int)cudaGetLastError();
}

/* Suite 2: FP8 Rowwise Quantization (arbitrary M >= 0, K > 0). */
int alien_h100_fp8_quant_rowwise(
    const void *x, void *q, float *inv_scale,
    int M, int K, void *stream) {
    if (M < 0 || K <= 0) return (int)cudaErrorInvalidValue;
    if (M > 0 && (!h100_is_aligned(x, 2) || !q || !h100_is_aligned(inv_scale, 4)))
        return (int)cudaErrorInvalidValue;
    cudaError_t arch_err = h100_check_sm90a_device();
    if (arch_err != cudaSuccess) return (int)arch_err;
    if (M == 0) return (int)cudaSuccess;
    cudaStream_t st = (cudaStream_t)stream;
    bool aligned = h100_is_aligned(x, 16) && h100_is_aligned(q, 8) && ((K & 7) == 0);
    if (aligned && K <= 1024) {
        int64_t b = ((int64_t)M + 7) / 8;
        k_h100_fp8_quant_rowwise_reg_bf16<8, 32, 4><<<(unsigned)b, 256, 0, st>>>(
            (const __nv_bfloat16 *)x, (__nv_fp8_e4m3 *)q, inv_scale, M, K);
    } else if (aligned && K <= 4096) {
        k_h100_fp8_quant_rowwise_reg_bf16<1, 256, 2><<<(unsigned)M, 256, 0, st>>>(
            (const __nv_bfloat16 *)x, (__nv_fp8_e4m3 *)q, inv_scale, M, K);
    } else {
        k_h100_fp8_quant_rowwise_general_bf16<<<(unsigned)M, 256, 0, st>>>(
            (const __nv_bfloat16 *)x, (__nv_fp8_e4m3 *)q, inv_scale, M, K);
    }
    return (int)cudaGetLastError();
}

/* Suite 2: FP8 Transpose / Dual Quantization (arbitrary M >= 0, K >= 0). */
int alien_h100_fp8_quant_transpose(
    const void *x, void *q, void *qt, uint32_t *d_amax_bits,
    float *out_amax, float *out_scale, float *out_inv_scale,
    int M, int K, int write_q, void *stream) {
    if (M < 0 || K < 0) return (int)cudaErrorInvalidValue;
    if (M > 0 && K > 0) {
        if (!h100_is_aligned(x, 16) || !h100_is_aligned(qt, 16) ||
            !h100_is_aligned(d_amax_bits, 4) || !h100_is_aligned(out_amax, 4) ||
            !h100_is_aligned(out_scale, 4) || !h100_is_aligned(out_inv_scale, 4))
            return (int)cudaErrorInvalidValue;
        if (write_q && !h100_is_aligned(q, 8)) return (int)cudaErrorInvalidValue;
    }
    int64_t gx = ((int64_t)K + 63) / 64;
    int64_t gy = ((int64_t)M + 63) / 64;
    if (gx > 2147483647LL || gy > 65535LL) return (int)cudaErrorInvalidValue;
    cudaError_t arch_err = h100_check_sm90a_device();
    if (arch_err != cudaSuccess) return (int)arch_err;
    if (M == 0 || K == 0) return (int)cudaSuccess;
    cudaStream_t st = (cudaStream_t)stream;
    int64_t n = (int64_t)M * (int64_t)K;
    cudaError_t err = cudaMemsetAsync(d_amax_bits, 0, sizeof(uint32_t), st);
    if (err != cudaSuccess) return (int)err;
    int64_t n16 = n >> 4;
    int64_t b1 = (n16 > 0) ? ((n16 - 1) / 256 + 1) : 1;
    if (b1 > (int64_t)ALIEN_H100_SM_COUNT * 8) b1 = (int64_t)ALIEN_H100_SM_COUNT * 8;
    k_h100_fp8_amax_bf16<<<(int)b1, 256, 0, st>>>((const __nv_bfloat16 *)x, d_amax_bits, n);
    err = cudaGetLastError();
    if (err != cudaSuccess) return (int)err;
    dim3 grid((unsigned)gx, (unsigned)gy);
    if (write_q) {
        k_h100_fp8_quant_transpose_bf16<true><<<grid, 256, 0, st>>>(
            (const __nv_bfloat16 *)x, d_amax_bits, (__nv_fp8_e4m3 *)q, (__nv_fp8_e4m3 *)qt,
            out_amax, out_scale, out_inv_scale, M, K);
    } else {
        k_h100_fp8_quant_transpose_bf16<false><<<grid, 256, 0, st>>>(
            (const __nv_bfloat16 *)x, d_amax_bits, nullptr, (__nv_fp8_e4m3 *)qt,
            out_amax, out_scale, out_inv_scale, M, K);
    }
    return (int)cudaGetLastError();
}

/* Suite 2: FP8 Dequantization (arbitrary n >= 0). */
int alien_h100_fp8_dequant(
    const void *q, const float *inv_scale, void *out,
    int64_t n, void *stream) {
    if (n < 0) return (int)cudaErrorInvalidValue;
    if (n > 0 && (!h100_is_aligned(q, 16) || !h100_is_aligned(inv_scale, 4) || !h100_is_aligned(out, 16)))
        return (int)cudaErrorInvalidValue;
    cudaError_t arch_err = h100_check_sm90a_device();
    if (arch_err != cudaSuccess) return (int)arch_err;
    if (n == 0) return (int)cudaSuccess;
    int64_t n16 = n >> 4;
    int64_t blks = (n16 > 0) ? ((n16 - 1) / 256 + 1) : 1;
    if (blks > 65535) blks = 65535;
    k_h100_fp8_dequant_bf16<<<(int)blks, 256, 0, (cudaStream_t)stream>>>(
        (const __nv_fp8_e4m3 *)q, inv_scale, (__nv_bfloat16 *)out, n);
    return (int)cudaGetLastError();
}

/* Suite 2: Native Hopper sm_90a FP8 WGMMA + 2D TMA GEMM. */
int alien_h100_fp8_wgmma_gemm(
    void *A_fp8, void *B_fp8, void *C_bf16,
    const float *scale_a, const float *scale_b,
    int M, int N, int K, void *stream) {
    if (!h100_is_aligned(A_fp8, 16) || !h100_is_aligned(B_fp8, 16) || !h100_is_aligned(C_bf16, 16) ||
        !h100_is_aligned(scale_a, 4) || !h100_is_aligned(scale_b, 4))
        return (int)cudaErrorInvalidValue;
    if (M <= 0 || N <= 0 || K <= 0 || (M % 128) != 0 || (N % 256) != 0 || (K % 128) != 0)
        return (int)cudaErrorInvalidValue;
    int dev = 0;
    cudaError_t err = h100_check_sm90a_device(&dev);
    if (err != cudaSuccess) return (int)err;

    CUtensorMap tmap_A, tmap_B;
    if (!h100_make_tma_2d_u8(&tmap_A, A_fp8, (uint64_t)M, (uint64_t)K, 128u, 128u) ||
        !h100_make_tma_2d_u8(&tmap_B, B_fp8, (uint64_t)N, (uint64_t)K, 128u, 128u))
        return (int)cudaErrorInvalidValue;

    constexpr int SMEM_BYTES = 4 * (128 * 128 + 256 * 128) + 128;
    uint64_t bit = (dev >= 0 && dev < 64) ? (1ULL << (unsigned)dev) : 0ULL;
    bool used_cache = (bit != 0ULL) &&
                      ((g_wgmma_smem_configured_mask.load(std::memory_order_acquire) & bit) != 0ULL);
    if (!used_cache) {
        err = cudaFuncSetAttribute(k_h100_fp8_wgmma_gemm,
                                   cudaFuncAttributeMaxDynamicSharedMemorySize, SMEM_BYTES);
        if (err != cudaSuccess) return (int)err;
        if (bit) g_wgmma_smem_configured_mask.fetch_or(bit, std::memory_order_release);
    }
    int64_t total_tiles = (int64_t)(M / 128) * (int64_t)(N / 256);
    int grid_x = (total_tiles < (int64_t)ALIEN_H100_SM_COUNT) ? (int)total_tiles : ALIEN_H100_SM_COUNT;
    k_h100_fp8_wgmma_gemm<<<grid_x, 384, SMEM_BYTES, (cudaStream_t)stream>>>(
        tmap_A, tmap_B, (__nv_bfloat16 *)C_bf16, scale_a, scale_b, M, N, K);
    err = cudaGetLastError();
    if (err == cudaErrorInvalidValue && used_cache) {
        g_wgmma_smem_configured_mask.fetch_and(~bit, std::memory_order_acq_rel);
        err = cudaFuncSetAttribute(k_h100_fp8_wgmma_gemm,
                                   cudaFuncAttributeMaxDynamicSharedMemorySize, SMEM_BYTES);
        if (err != cudaSuccess) return (int)err;
        g_wgmma_smem_configured_mask.fetch_or(bit, std::memory_order_release);
        k_h100_fp8_wgmma_gemm<<<grid_x, 384, SMEM_BYTES, (cudaStream_t)stream>>>(
            tmap_A, tmap_B, (__nv_bfloat16 *)C_bf16, scale_a, scale_b, M, N, K);
        err = cudaGetLastError();
    }
    return (int)err;
}

/* Suite 3: Fused QKV + QK-RMSNorm + Half-Split RoPE Forward & Backward. */
int alien_h100_qkv_rope_fwd(
    const void *qkv, const float *cos_tab, const float *sin_tab,
    const void *wq, const void *wk,
    void *q_out, void *k_out, void *v_out, float *q_rstd, float *k_rstd,
    int n_tok, int hq, int hkv, int D, int has_qkn, int save_rstd, void *stream) {
    if (n_tok < 0 || hq <= 0 || hkv <= 0 || (D != 128 && D != 256))
        return (int)cudaErrorInvalidValue;
    if ((int64_t)hq + 2LL * (int64_t)hkv > 65535LL)
        return (int)cudaErrorInvalidValue;
    if (has_qkn != 0 && has_qkn != 1) return (int)cudaErrorInvalidValue;
    if (save_rstd != 0 && save_rstd != 1) return (int)cudaErrorInvalidValue;
    if (n_tok > 0) {
        if (!h100_is_aligned(qkv, 16) || !h100_is_aligned(cos_tab, 16) || !h100_is_aligned(sin_tab, 16) ||
            !h100_is_aligned(q_out, 16) || !h100_is_aligned(k_out, 16) || !h100_is_aligned(v_out, 16))
            return (int)cudaErrorInvalidValue;
        if (has_qkn && (!h100_is_aligned(wq, 2) || !h100_is_aligned(wk, 2)))
            return (int)cudaErrorInvalidValue;
        if (has_qkn && save_rstd && (!h100_is_aligned(q_rstd, 4) || !h100_is_aligned(k_rstd, 4)))
            return (int)cudaErrorInvalidValue;
    }
    cudaError_t arch_err = h100_check_sm90a_device();
    if (arch_err != cudaSuccess) return (int)arch_err;
    if (n_tok == 0) return (int)cudaSuccess;
    return (int)h100_launch_qkv_rope_fwd(
        (const __nv_bfloat16 *)qkv, cos_tab, sin_tab,
        (const __nv_bfloat16 *)wq, (const __nv_bfloat16 *)wk,
        (__nv_bfloat16 *)q_out, (__nv_bfloat16 *)k_out, (__nv_bfloat16 *)v_out,
        q_rstd, k_rstd, n_tok, hq, hkv, D, has_qkn != 0, save_rstd != 0, (cudaStream_t)stream);
}

int alien_h100_qkv_rope_bwd(
    const void *qkv, const float *cos_tab, const float *sin_tab,
    const void *wq, const void *wk,
    const float *q_rstd, const float *k_rstd,
    const void *dq, const void *dk, const void *dv,
    void *dqkv, void *dw_q, void *dw_k, float *dw_part, int64_t dw_part_elems,
    int n_tok, int hq, int hkv, int D, int has_qkn, void *stream) {
    if (n_tok < 0 || hq <= 0 || hkv <= 0 || (D != 128 && D != 256))
        return (int)cudaErrorInvalidValue;
    if ((int64_t)hq + 2LL * (int64_t)hkv > 65535LL)
        return (int)cudaErrorInvalidValue;
    if (has_qkn != 0 && has_qkn != 1) return (int)cudaErrorInvalidValue;
    if (has_qkn) {
        int64_t req = alien_h100_qkv_rope_bwd_workspace_floats(hq, hkv, D);
        if (req <= 0 || !h100_is_aligned(dw_q, 2) || !h100_is_aligned(dw_k, 2) ||
            !h100_is_aligned(dw_part, 4) || dw_part_elems < req)
            return (int)cudaErrorInvalidValue;
    }
    if (n_tok > 0) {
        if (!h100_is_aligned(cos_tab, 16) || !h100_is_aligned(sin_tab, 16) ||
            !h100_is_aligned(dq, 16) || !h100_is_aligned(dk, 16) || !h100_is_aligned(dv, 16) ||
            !h100_is_aligned(dqkv, 16))
            return (int)cudaErrorInvalidValue;
        if (has_qkn && (!h100_is_aligned(qkv, 16) || !h100_is_aligned(wq, 2) || !h100_is_aligned(wk, 2) ||
                        !h100_is_aligned(q_rstd, 4) || !h100_is_aligned(k_rstd, 4)))
            return (int)cudaErrorInvalidValue;
    }
    cudaError_t arch_err = h100_check_sm90a_device();
    if (arch_err != cudaSuccess) return (int)arch_err;
    return (int)h100_launch_qkv_rope_bwd(
        (const __nv_bfloat16 *)qkv, cos_tab, sin_tab,
        (const __nv_bfloat16 *)wq, (const __nv_bfloat16 *)wk,
        q_rstd, k_rstd,
        (const __nv_bfloat16 *)dq, (const __nv_bfloat16 *)dk, (const __nv_bfloat16 *)dv,
        (__nv_bfloat16 *)dqkv, (__nv_bfloat16 *)dw_q, (__nv_bfloat16 *)dw_k, dw_part,
        n_tok, hq, hkv, D, has_qkn != 0, (cudaStream_t)stream);
}

/* Suite 4: Fused SwiGLU / GEGLU / ReGLU Forward & Backward. */
int alien_h100_swiglu_fwd(
    const void *gu, const void *bias, void *y,
    int M, int H, int act, int has_bias, void *stream) {
    if (M < 0 || H <= 0 || (H & 7) != 0 || act < 0 || act > 2)
        return (int)cudaErrorInvalidValue;
    if (has_bias != 0 && has_bias != 1) return (int)cudaErrorInvalidValue;
    if (M > 0) {
        if (!h100_is_aligned(gu, 16) || !h100_is_aligned(y, 16))
            return (int)cudaErrorInvalidValue;
        if (has_bias && !h100_is_aligned(bias, 16)) return (int)cudaErrorInvalidValue;
    }
    cudaError_t arch_err = h100_check_sm90a_device();
    if (arch_err != cudaSuccess) return (int)arch_err;
    if (M == 0) return (int)cudaSuccess;
    return (int)h100_launch_swiglu_fwd(
        (const __nv_bfloat16 *)gu, (const __nv_bfloat16 *)bias, (__nv_bfloat16 *)y,
        M, H, act, has_bias != 0, (cudaStream_t)stream);
}

int alien_h100_swiglu_bwd(
    const void *gu, const void *bias, const void *dy,
    void *dgu, void *dbias, float *dbias_part, int64_t dbias_part_elems,
    int M, int H, int act, int has_bias, void *stream) {
    if (M < 0 || H <= 0 || (H & 7) != 0 || act < 0 || act > 2)
        return (int)cudaErrorInvalidValue;
    if (has_bias != 0 && has_bias != 1) return (int)cudaErrorInvalidValue;
    if (has_bias) {
        if (!h100_is_aligned(dbias, 8)) return (int)cudaErrorInvalidValue;
        if (M > 0) {
            int64_t req = alien_h100_swiglu_bwd_workspace_floats(M, H);
            if (req <= 0 || !h100_is_aligned(bias, 16) || !h100_is_aligned(dbias_part, 16) ||
                dbias_part_elems < req)
                return (int)cudaErrorInvalidValue;
        }
    }
    if (M > 0 && (!h100_is_aligned(gu, 16) || !h100_is_aligned(dy, 16) || !h100_is_aligned(dgu, 16)))
        return (int)cudaErrorInvalidValue;
    cudaError_t arch_err = h100_check_sm90a_device();
    if (arch_err != cudaSuccess) return (int)arch_err;
    return (int)h100_launch_swiglu_bwd(
        (const __nv_bfloat16 *)gu, (const __nv_bfloat16 *)bias, (const __nv_bfloat16 *)dy,
        (__nv_bfloat16 *)dgu, (__nv_bfloat16 *)dbias, dbias_part,
        M, H, act, has_bias != 0, (cudaStream_t)stream);
}

/* Suite 5: Paged INT8 & HW FP8 KV-Cache Write + Decode (D = 128, page_size = 16, FP32 scales). */
int alien_h100_kvq_write(
    const void *k_new, const void *v_new,
    void *k_cache, void *v_cache, float *k_scales, float *v_scales,
    const int32_t *slot_mapping,
    int n_tok, int Hkv, int page_size, int num_pages, int is_fp8, void *stream) {
    if (n_tok < 0 || Hkv <= 0 || page_size != 16 || num_pages <= 0)
        return (int)cudaErrorInvalidValue;
    if (n_tok > 0 && (!h100_is_aligned(k_new, 4) || !h100_is_aligned(v_new, 4) ||
        !h100_is_aligned(k_cache, 4) || !h100_is_aligned(v_cache, 4) ||
        !h100_is_aligned(k_scales, 4) || !h100_is_aligned(v_scales, 4) ||
        !h100_is_aligned(slot_mapping, 4)))
        return (int)cudaErrorInvalidValue;
    int64_t total_pairs = (int64_t)n_tok * (int64_t)Hkv;
    int64_t blks64 = (total_pairs + 7) / 8;
    if (blks64 > 2147483647LL) return (int)cudaErrorInvalidValue;
    cudaError_t arch_err = h100_check_sm90a_device();
    if (arch_err != cudaSuccess) return (int)arch_err;
    if (n_tok == 0) return (int)cudaSuccess;
    int blks = (int)blks64;
    if (is_fp8) {
        k_h100_kvq_write_paged<true><<<blks, 256, 0, (cudaStream_t)stream>>>(
            (const __nv_bfloat16 *)k_new, (const __nv_bfloat16 *)v_new,
            (uint8_t *)k_cache, (uint8_t *)v_cache, k_scales, v_scales,
            slot_mapping, n_tok, Hkv, page_size, num_pages);
    } else {
        k_h100_kvq_write_paged<false><<<blks, 256, 0, (cudaStream_t)stream>>>(
            (const __nv_bfloat16 *)k_new, (const __nv_bfloat16 *)v_new,
            (uint8_t *)k_cache, (uint8_t *)v_cache, k_scales, v_scales,
            slot_mapping, n_tok, Hkv, page_size, num_pages);
    }
    return (int)cudaGetLastError();
}

int alien_h100_kvq_decode(
    const void *Q, const void *K_cache, const void *V_cache,
    const float *K_scales, const float *V_scales,
    const int32_t *block_table, const int32_t *context_lens,
    void *O, float *part_o, float *part_lse,
    int B, int Hq, int Hkv, int max_blocks, int num_pages, int S,
    float scale, int is_fp8, void *stream) {
    if (!h100_is_aligned(Q, 16) || !h100_is_aligned(K_cache, 16) || !h100_is_aligned(V_cache, 16) ||
        !h100_is_aligned(K_scales, 4) || !h100_is_aligned(V_scales, 4) ||
        !h100_is_aligned(block_table, 4) || !h100_is_aligned(context_lens, 4) ||
        !h100_is_aligned(O, 8) || !h100_is_aligned(part_o, 16) || !h100_is_aligned(part_lse, 8))
        return (int)cudaErrorInvalidValue;
    if (B <= 0 || Hq <= 0 || Hkv <= 0 || max_blocks <= 0 || num_pages <= 0)
        return (int)cudaErrorInvalidValue;
    if (B > 65535 || Hkv > 65535 || Hq > 65535)
        return (int)cudaErrorInvalidValue;
    if ((Hq % Hkv) != 0 || (Hq / Hkv) > 8)
        return (int)cudaErrorInvalidValue;
    if (S < 0 || S > 256) return (int)cudaErrorInvalidValue;
    int use_s = (S > 0) ? S : alien_h100_kvq_decode_pick_splits(B, Hkv, max_blocks);
    if (use_s <= 0 || use_s > 256) return (int)cudaErrorInvalidValue;
    cudaError_t arch_err = h100_check_sm90a_device();
    if (arch_err != cudaSuccess) return (int)arch_err;
    return (int)h100_launch_kvq_decode(
        (const __nv_bfloat16 *)Q, (const uint8_t *)K_cache, (const uint8_t *)V_cache,
        K_scales, V_scales, block_table, context_lens,
        (__nv_bfloat16 *)O, part_o, part_lse,
        B, Hq, Hkv, max_blocks, num_pages, use_s, scale, is_fp8 != 0, (cudaStream_t)stream);
}

} /* extern "C" */

#ifdef ALIEN_H100_SANITY_MAIN
/* Non-zero comprehensive compute-sanitizer + edge-case + fail-closed test runner. */
#define CK(expr) do { \
    int _rc = (int)(expr); \
    if (_rc != 0) { fprintf(stderr, "FAIL %s:%d rc=%d (%s)\n", __FILE__, __LINE__, _rc, cudaGetErrorString((cudaError_t)_rc)); return 1; } \
} while (0)

#define EXPECT_ERR(expr) do { \
    int _rc = (int)(expr); \
    if (_rc == 0) { fprintf(stderr, "FAIL expected error at %s:%d\n", __FILE__, __LINE__); return 1; } \
} while (0)

__global__ void k_fill_bf16(uint16_t *p, int64_t n, float val) {
    int64_t i = (int64_t)blockIdx.x * blockDim.x + threadIdx.x;
    if (i < n) {
        __nv_bfloat16 b = __float2bfloat16_rn(val + 0.001f * (float)(i & 15));
        uint16_t raw = 0;
        memcpy(&raw, &b, sizeof(raw));
        p[i] = raw;
    }
}

__global__ void k_fill_f32(float *p, int64_t n, float val) {
    int64_t i = (int64_t)blockIdx.x * blockDim.x + threadIdx.x;
    if (i < n) p[i] = val;
}

__global__ void k_fill_seq_i32(int32_t *p, int n) {
    int i = blockIdx.x * blockDim.x + threadIdx.x;
    if (i < n) p[i] = i;
}

static int verify_finite_bf16(const uint16_t *d_ptr, int n, const char *label) {
    __nv_bfloat16 *h = (__nv_bfloat16 *)malloc((size_t)n * sizeof(__nv_bfloat16));
    if (!h) return 1;
    if (cudaMemcpy(h, d_ptr, (size_t)n * sizeof(__nv_bfloat16), cudaMemcpyDeviceToHost) != cudaSuccess) { free(h); return 1; }
    for (int i = 0; i < n; ++i) {
        float v = __bfloat162float(h[i]);
        if (isnan(v) || isinf(v)) {
            fprintf(stderr, "FAIL %s[%d] non-finite: %f\n", label, i, v);
            free(h);
            return 1;
        }
    }
    free(h);
    return 0;
}

int main() {
    cudaDeviceProp prop;
    CK(cudaGetDeviceProperties(&prop, 0));
    printf("Device: %s (sm_%d%d, %d SMs)\n", prop.name, prop.major, prop.minor, prop.multiProcessorCount);

    /* 1. Flash-Decode: BF16 contiguous (GQA=8) + FP16 paged (page_size=48 non-pow2, GQA=4) + NaN check */
    {
        int B = 2, Hq = 32, Hkv = 4, Tkv = 144, S = 4, D = 128;
        uint16_t *Q, *K, *V, *O;
        float *po, *pl;
        int32_t *bt;
        CK(cudaMalloc(&Q, B * Hq * D * 2));
        CK(cudaMalloc(&K, 6 * Hkv * 48 * D * 2));
        CK(cudaMalloc(&V, 6 * Hkv * 48 * D * 2));
        CK(cudaMalloc(&O, B * Hq * D * 2));
        CK(cudaMalloc(&po, B * Hq * S * D * 4));
        CK(cudaMalloc(&pl, alien_h100_flash_decode_lse_floats(B, Hq, S) * 4));
        CK(cudaMalloc(&bt, B * 3 * 4));
        k_fill_bf16<<<(B * Hq * D + 255) / 256, 256>>>(Q, B * Hq * D, 0.25f);
        k_fill_bf16<<<(6 * Hkv * 48 * D + 255) / 256, 256>>>(K, 6 * Hkv * 48 * D, 0.15f);
        k_fill_bf16<<<(6 * Hkv * 48 * D + 255) / 256, 256>>>(V, 6 * Hkv * 48 * D, 0.50f);
        k_fill_seq_i32<<<1, 16>>>(bt, B * 3);
        CK(alien_h100_flash_decode(Q, K, V, nullptr, O, po, pl, B, Hq, Hkv, Tkv, S, 0, 0, 0, 1.0f / sqrtf(128.0f), 0, 0, nullptr));
        CK(cudaDeviceSynchronize());
        if (verify_finite_bf16(O, B * Hq * D, "flash_bf16_gqa8")) return 1;
        /* FP16 paged non-pow2 page_size=48, GQA=4 + non-identity block_table forced exact-FP64 banded fallback under sanitizers! */
        CK(alien_h100_flash_decode(Q, K, V, bt, O, po, pl, B, 16, Hkv, Tkv, S, 48, 3, 6, 1.0f / sqrtf(128.0f), 1, 1, nullptr));
        CK(cudaDeviceSynchronize());
        /* Non-identity bt={2,0,1}: phys2=(K=0,V=0), phys0=(K=0.01,V=0.25), phys1=(K=0.01,V=1.0).
         * Tkv=96 uses logical pages 0->phys2 and 1->phys0 -> O==0.25; using logical page instead of phys gives O=0.625! */
        size_t pg_elems = (size_t)Hkv * 48 * D;
        int32_t h_bt_nonid[3] = { 2, 0, 1 };
        CK(cudaMemcpy(bt, h_bt_nonid, sizeof(h_bt_nonid), cudaMemcpyHostToDevice));
        CK(cudaMemset(K, 0, 3 * pg_elems * 2));
        CK(cudaMemset(V, 0, 3 * pg_elems * 2));
        k_fill_bf16<<<(pg_elems + 255) / 256, 256>>>(K, pg_elems, 0.01f);
        k_fill_bf16<<<(pg_elems + 255) / 256, 256>>>(V, pg_elems, 0.25f);
        k_fill_bf16<<<(pg_elems + 255) / 256, 256>>>(K + pg_elems, pg_elems, 0.01f);
        k_fill_bf16<<<(pg_elems + 255) / 256, 256>>>(V + pg_elems, pg_elems, 1.0f);
        CK(alien_h100_flash_decode(Q, K, V, bt, O, po, pl, 1, 16, Hkv, 96, 1, 48, 3, 6, 1.0e21f, 0, 1, nullptr));
        CK(cudaDeviceSynchronize());
        if (verify_finite_bf16(O, 16 * D, "flash_bf16_paged_f64_fb")) return 1;
        {
            __nv_bfloat16 h_o0;
            CK(cudaMemcpy(&h_o0, O, sizeof(h_o0), cudaMemcpyDeviceToHost));
            float o0 = __bfloat162float(h_o0);
            if (fabsf(o0 - 0.25f) > 0.04f) { fprintf(stderr, "FAIL flash_bf16_paged_f64_fb wrong-page o0=%f (want 0.25)\n", o0); return 1; }
        }
        /* Negative fail-closed guards */
        EXPECT_ERR(alien_h100_flash_decode(Q, K, V, nullptr, O, po, pl, B, Hq, Hkv, Tkv, 257, 0, 0, 0, 0.1f, 0, 0, nullptr));
        EXPECT_ERR(alien_h100_flash_decode(Q, K, V, nullptr, O, po, pl, B, 64, 4, Tkv, 4, 0, 0, 0, 0.1f, 0, 0, nullptr));
        EXPECT_ERR(alien_h100_flash_decode(Q, K, V, nullptr, O, po, pl, B, 10, 3, Tkv, 4, 0, 0, 0, 0.1f, 0, 0, nullptr));
        EXPECT_ERR(alien_h100_flash_decode(Q, K, V, bt, O, po, pl, B, 16, Hkv, Tkv, 4, 24, 6, 6, 0.1f, 0, 1, nullptr));
        EXPECT_ERR(alien_h100_flash_decode(Q, K, V, bt, O, po, pl, B, 16, Hkv, 200, 4, 16, 3, 6, 0.1f, 0, 1, nullptr));
        cudaFree(Q); cudaFree(K); cudaFree(V); cudaFree(O); cudaFree(po); cudaFree(pl); cudaFree(bt);
        printf("[PASS] Suite 1: Flash-Decode (BF16 GQA=8, FP16 paged page_size=48, negative guards)\n");
    }

    /* 2. FP8 Quant (odd tail, rowwise K=1024 / 4096 / 11008 / 1031, transpose odd M=17 K=65, write_q=0/1, dequant tail, WGMMA) */
    {
        int M = 256, N = 256, K = 11008;
        uint16_t *x, *out_dq, *C;
        uint8_t *q, *qt, *B_fp8;
        uint32_t *dab;
        float *oa, *os, *ois, *rs, *sc_b;
        CK(cudaMalloc(&x, (size_t)M * K * 2));
        CK(cudaMalloc(&out_dq, (size_t)M * K * 2));
        CK(cudaMalloc(&q, (size_t)M * K));
        CK(cudaMalloc(&qt, (size_t)M * K));
        CK(cudaMalloc(&B_fp8, (size_t)N * 256));
        CK(cudaMalloc(&C, (size_t)256 * 256 * 2));
        CK(cudaMalloc(&dab, 4));
        CK(cudaMalloc(&oa, 4)); CK(cudaMalloc(&os, 4)); CK(cudaMalloc(&ois, 4));
        CK(cudaMalloc(&rs, M * 4)); CK(cudaMalloc(&sc_b, 4));
        k_fill_bf16<<<((size_t)M * K + 255) / 256, 256>>>(x, (int64_t)M * K, 0.75f);
        k_fill_f32<<<1, 1>>>(sc_b, 1, 1.0f);
        CK(cudaMemset(B_fp8, 0x38, (size_t)N * 256));
        /* Odd n tensor + dequant */
        CK(alien_h100_fp8_quant_tensor(x, q, dab, oa, os, ois, 1031, nullptr));
        CK(alien_h100_fp8_dequant(q, ois, out_dq, 1031, nullptr));
        /* Rowwise K=1024 (<8,32,4>), K=4096 (<1,256,2>), K=11008 (general), K=1031 (odd) */
        CK(alien_h100_fp8_quant_rowwise(x, q, rs, 32, 1024, nullptr));
        CK(alien_h100_fp8_quant_rowwise(x, q, rs, 32, 4096, nullptr));
        CK(alien_h100_fp8_quant_rowwise(x, q, rs, 16, 11008, nullptr));
        CK(alien_h100_fp8_quant_rowwise(x, q, rs, 17, 1031, nullptr));
        /* Transpose write_q=1 (aligned) + write_q=0 (odd M=17, K=65) */
        CK(alien_h100_fp8_quant_transpose(x, q, qt, dab, oa, os, ois, 128, 256, 1, nullptr));
        CK(alien_h100_fp8_quant_transpose(x, nullptr, qt, dab, oa, os, ois, 17, 65, 0, nullptr));
        /* WGMMA 256x256x256 + negative guards */
        CK(alien_h100_fp8_wgmma_gemm(q, B_fp8, C, ois, sc_b, 256, 256, 256, nullptr));
        CK(cudaDeviceSynchronize());
        if (verify_finite_bf16(C, 256 * 256, "wgmma_c")) return 1;
        EXPECT_ERR(alien_h100_fp8_wgmma_gemm(q, B_fp8, C, ois, sc_b, 128, 256, 64, nullptr));
        EXPECT_ERR(alien_h100_fp8_wgmma_gemm(q, B_fp8, C, ois, sc_b, 129, 256, 128, nullptr));
        /* Misaligned scalar pointer rejection (H4) */
        EXPECT_ERR(alien_h100_fp8_quant_tensor(x, q, (uint32_t *)((char *)dab + 1), oa, os, ois, 1024, nullptr));
        EXPECT_ERR(alien_h100_fp8_dequant(q, (const float *)((char *)ois + 2), out_dq, 1024, nullptr));
        /* 64-bit workspace overflow guard (H3) */
        if (alien_h100_swiglu_bwd_workspace_floats(1, 1 << 30) <= 0) {
            fprintf(stderr, "FAIL swiglu workspace overflowed signed 32-bit\n"); return 1;
        }
        cudaFree(x); cudaFree(out_dq); cudaFree(q); cudaFree(qt); cudaFree(B_fp8);
        cudaFree(C); cudaFree(dab); cudaFree(oa); cudaFree(os); cudaFree(ois); cudaFree(rs); cudaFree(sc_b);
        printf("[PASS] Suite 2: FP8 Quant/Rowwise(1024/4096/11008/1031)/Transpose(odd)/Dequant/WGMMA\n");
    }

    /* 3. Fused QKV + RoPE: D=128 (qkn=1 & qkn=0) + D=256 (qkn=1) + negative guards */
    {
        int T = 65, hq = 8, hkv = 2, D = 256;
        uint16_t *qkv, *wq, *wk, *qo, *ko, *vo, *dqkv, *dwq, *dwk;
        float *cs, *sn, *qr, *kr, *dwp;
        int64_t ws_elems = alien_h100_qkv_rope_bwd_workspace_floats(hq, hkv, D);
        CK(cudaMalloc(&qkv, (size_t)T * (hq + 2 * hkv) * D * 2));
        CK(cudaMalloc(&dqkv, (size_t)T * (hq + 2 * hkv) * D * 2));
        CK(cudaMalloc(&wq, D * 2)); CK(cudaMalloc(&wk, D * 2));
        CK(cudaMalloc(&dwq, D * 2)); CK(cudaMalloc(&dwk, D * 2));
        CK(cudaMalloc(&qo, (size_t)hq * T * D * 2));
        CK(cudaMalloc(&ko, (size_t)hkv * T * D * 2));
        CK(cudaMalloc(&vo, (size_t)hkv * T * D * 2));
        CK(cudaMalloc(&cs, (size_t)T * (D / 2) * 4));
        CK(cudaMalloc(&sn, (size_t)T * (D / 2) * 4));
        CK(cudaMalloc(&qr, (size_t)hq * T * 4));
        CK(cudaMalloc(&kr, (size_t)hkv * T * 4));
        CK(cudaMalloc(&dwp, (size_t)ws_elems * 4));
        k_fill_bf16<<<((size_t)T * (hq + 2 * hkv) * D + 255) / 256, 256>>>(qkv, (int64_t)T * (hq + 2 * hkv) * D, 0.3f);
        k_fill_bf16<<<1, 256>>>(wq, D, 1.0f); k_fill_bf16<<<1, 256>>>(wk, D, 1.0f);
        k_fill_f32<<<((size_t)T * (D / 2) + 255) / 256, 256>>>(cs, (int64_t)T * (D / 2), 0.8f);
        k_fill_f32<<<((size_t)T * (D / 2) + 255) / 256, 256>>>(sn, (int64_t)T * (D / 2), 0.6f);
        CK(alien_h100_qkv_rope_fwd(qkv, cs, sn, wq, wk, qo, ko, vo, qr, kr, T, hq, hkv, 128, 1, 1, nullptr));
        CK(alien_h100_qkv_rope_bwd(qkv, cs, sn, wq, wk, qr, kr, qo, ko, vo, dqkv, dwq, dwk, dwp, ws_elems, T, hq, hkv, 128, 1, nullptr));
        CK(alien_h100_qkv_rope_fwd(qkv, cs, sn, nullptr, nullptr, qo, ko, vo, nullptr, nullptr, T, hq, hkv, 128, 0, 0, nullptr));
        CK(alien_h100_qkv_rope_bwd(qkv, cs, sn, nullptr, nullptr, nullptr, nullptr, qo, ko, vo, dqkv, nullptr, nullptr, nullptr, 0, T, hq, hkv, 128, 0, nullptr));
        CK(alien_h100_qkv_rope_fwd(qkv, cs, sn, wq, wk, qo, ko, vo, qr, kr, T, hq, hkv, 256, 1, 1, nullptr));
        CK(alien_h100_qkv_rope_bwd(qkv, cs, sn, wq, wk, qr, kr, qo, ko, vo, dqkv, dwq, dwk, dwp, ws_elems, T, hq, hkv, 256, 1, nullptr));
        CK(cudaDeviceSynchronize());
        if (verify_finite_bf16(dqkv, T * (hq + 2 * hkv) * D, "qkv_dqkv")) return 1;
        /* Partial tail warp (n_tok=5: all active Q-grad tokens extreme + inactive lanes 5..7) under synccheck! */
        CK(alien_h100_qkv_rope_fwd(qkv, cs, sn, wq, wk, qo, ko, vo, qr, kr, 5, hq, hkv, 128, 1, 1, nullptr));
        k_fill_bf16<<<(5 * hq * 128 + 255) / 256, 256>>>(qo, 5 * hq * 128, 1.0e25f);
        CK(alien_h100_qkv_rope_bwd(qkv, cs, sn, wq, wk, qr, kr, qo, ko, vo, dqkv, dwq, dwk, dwp, ws_elems, 5, hq, hkv, 128, 1, nullptr));
        CK(cudaDeviceSynchronize());
        if (verify_finite_bf16(dqkv, 5 * (hq + 2 * hkv) * 128, "qkv_mixed_warp_dqkv")) return 1;
        EXPECT_ERR(alien_h100_qkv_rope_fwd(qkv, cs, sn, wq, wk, qo, ko, vo, qr, kr, T, hq, hkv, 64, 1, 1, nullptr));
        EXPECT_ERR(alien_h100_qkv_rope_bwd(qkv, cs, sn, wq, wk, qr, kr, qo, ko, vo, dqkv, dwq, dwk, dwp, 10, T, hq, hkv, 256, 1, nullptr));
        cudaFree(qkv); cudaFree(dqkv); cudaFree(wq); cudaFree(wk); cudaFree(dwq); cudaFree(dwk);
        cudaFree(qo); cudaFree(ko); cudaFree(vo); cudaFree(cs); cudaFree(sn); cudaFree(qr); cudaFree(kr); cudaFree(dwp);
        printf("[PASS] Suite 3: Fused QKV+RoPE (D=128/256, qkn=0/1, odd T=65, negative guards)\n");
    }

    /* 4. Fused SwiGLU / GEGLU / ReGLU (bias=0/1 + GEGLU |g|=1e20 NaN-freedom + negative guards) */
    {
        int M = 128, H = 512;
        uint16_t *gu, *bias, *y, *dgu, *db;
        float *dbp;
        int64_t ws_elems = alien_h100_swiglu_bwd_workspace_floats(M, H);
        CK(cudaMalloc(&gu, (size_t)M * 2 * H * 2));
        CK(cudaMalloc(&dgu, (size_t)M * 2 * H * 2));
        CK(cudaMalloc(&bias, (size_t)2 * H * 2));
        CK(cudaMalloc(&db, (size_t)2 * H * 2));
        CK(cudaMalloc(&y, (size_t)M * H * 2));
        CK(cudaMalloc(&dbp, (size_t)ws_elems * 4));
        k_fill_bf16<<<((size_t)M * 2 * H + 255) / 256, 256>>>(gu, (int64_t)M * 2 * H, 1.0e20f);
        k_fill_bf16<<<(2 * H + 255) / 256, 256>>>(bias, 2 * H, 0.1f);
        for (int act = 0; act <= 2; ++act) {
            for (int hb = 0; hb <= 1; ++hb) {
                CK(alien_h100_swiglu_fwd(gu, hb ? bias : nullptr, y, M, H, act, hb, nullptr));
                CK(alien_h100_swiglu_bwd(gu, hb ? bias : nullptr, y, dgu, hb ? db : nullptr, hb ? dbp : nullptr, hb ? ws_elems : 0, M, H, act, hb, nullptr));
            }
        }
        CK(cudaDeviceSynchronize());
        /* GEGLU with g=1e20 must stay finite (no 0*Inf NaN!) */
        k_fill_bf16<<<((size_t)M * H + 255) / 256, 256>>>(y, (int64_t)M * H, 1.0f);
        CK(alien_h100_swiglu_bwd(gu, bias, y, dgu, db, dbp, ws_elems, M, H, 1, 1, nullptr));
        CK(cudaDeviceSynchronize());
        if (verify_finite_bf16(dgu, M * 2 * H, "geglu_large_g_dgu")) return 1;
        EXPECT_ERR(alien_h100_swiglu_fwd(gu, bias, y, M, 9, 0, 1, nullptr));
        EXPECT_ERR(alien_h100_swiglu_bwd(gu, bias, y, dgu, db, dbp, ws_elems, M, 4, 0, 1, nullptr));
        EXPECT_ERR(alien_h100_swiglu_fwd(gu, bias, y, M, H, 3, 1, nullptr));
        cudaFree(gu); cudaFree(dgu); cudaFree(bias); cudaFree(db); cudaFree(y); cudaFree(dbp);
        printf("[PASS] Suite 4: Fused SwiGLU/GEGLU/ReGLU (bias=0/1, GEGLU g=1e20 finite, negative guards)\n");
    }

    /* 5. KV-Quant INT8 & FP8: Tkv=0 empty, Tkv=7 partial, |Q|=1e5 overflow guard, negative guards */
    {
        int B = 2, Hq = 16, Hkv = 4, D = 128, np = 16, mb = 8, S = 4;
        uint16_t *Q, *kn, *vn, *O;
        uint8_t *kc, *vc;
        float *ks, *vs, *po, *pl;
        int32_t *sm, *bt, *cl;
        CK(cudaMalloc(&Q, B * Hq * D * 2));
        CK(cudaMalloc(&kn, 64 * Hkv * D * 2));
        CK(cudaMalloc(&vn, 64 * Hkv * D * 2));
        CK(cudaMalloc(&O, B * Hq * D * 2));
        CK(cudaMalloc(&kc, np * Hkv * 16 * D));
        CK(cudaMalloc(&vc, np * Hkv * 16 * D));
        CK(cudaMalloc(&ks, np * Hkv * 16 * 4));
        CK(cudaMalloc(&vs, np * Hkv * 16 * 4));
        CK(cudaMalloc(&sm, 64 * 4));
        CK(cudaMalloc(&bt, B * mb * 4));
        CK(cudaMalloc(&cl, B * 4));
        CK(cudaMalloc(&po, B * Hq * S * D * 4));
        CK(cudaMalloc(&pl, alien_h100_flash_decode_lse_floats(B, Hq, S) * 4));
        k_fill_bf16<<<(B * Hq * D + 255) / 256, 256>>>(Q, B * Hq * D, 1.0e5f);
        /* Populate slots 0..63 (pages 0..3) AND slots 128..135 (page 8, used by batch 1's 7 tokens). */
        int32_t h_sm[72];
        for (int i = 0; i < 64; ++i) h_sm[i] = i;
        for (int i = 0; i < 8; ++i)  h_sm[64 + i] = 8 * 16 + i;
        CK(cudaFree(kn)); CK(cudaFree(vn)); CK(cudaFree(sm));
        CK(cudaMalloc(&kn, 72 * Hkv * D * 2));
        CK(cudaMalloc(&vn, 72 * Hkv * D * 2));
        CK(cudaMalloc(&sm, 72 * 4));
        k_fill_bf16<<<(72 * Hkv * D + 255) / 256, 256>>>(kn, 72 * Hkv * D, 0.2f);
        k_fill_bf16<<<(72 * Hkv * D + 255) / 256, 256>>>(vn, 72 * Hkv * D, 1.0e-5f);
        CK(cudaMemcpy(sm, h_sm, sizeof(h_sm), cudaMemcpyHostToDevice));
        k_fill_seq_i32<<<1, 32>>>(bt, B * mb);
        int32_t h_cl[2] = { 0, 7 }, h_cl_mp[2] = { 32, 7 };
        for (int is_fp8 = 0; is_fp8 <= 1; ++is_fp8) {
            k_fill_bf16<<<(72 * Hkv * D + 255) / 256, 256>>>(kn, 72 * Hkv * D, 0.2f);
            k_fill_bf16<<<(72 * Hkv * D + 255) / 256, 256>>>(vn, 72 * Hkv * D, 1.0e-5f);
            CK(cudaMemcpy(cl, h_cl, sizeof(h_cl), cudaMemcpyHostToDevice));
            CK(alien_h100_kvq_write(kn, vn, kc, vc, ks, vs, sm, 72, Hkv, 16, np, is_fp8, nullptr));
            CK(alien_h100_kvq_decode(Q, kc, vc, ks, vs, bt, cl, O, po, pl, B, Hq, Hkv, mb, np, S, 1.0f / sqrtf(128.0f), is_fp8, nullptr));
            CK(cudaDeviceSynchronize());
            if (verify_finite_bf16(O, B * Hq * D, is_fp8 ? "kvq_fp8_extreme" : "kvq_i8_extreme")) return 1;
            /* Distinct multi-page (Tkv=32: page 0 K=0.2,V=1.0 vs literal-zero page 1 via cudaMemset) forced exact-FP64 fallback:
             * reading prefetched pb_cur (page 1, literal 0 codes) instead of saved pb_tile (page 0) yields O=0.5 instead of 1.0! */
            size_t p_el = (size_t)16 * Hkv * D;
            k_fill_bf16<<<(p_el + 255) / 256, 256>>>(kn, p_el, 0.2f);
            k_fill_bf16<<<(p_el + 255) / 256, 256>>>(vn, p_el, 1.0f);
            CK(cudaMemset(kn + p_el, 0, p_el * 2));
            CK(cudaMemset(vn + p_el, 0, p_el * 2));
            CK(alien_h100_kvq_write(kn, vn, kc, vc, ks, vs, sm, 72, Hkv, 16, np, is_fp8, nullptr));
            CK(cudaMemcpy(cl, h_cl_mp, sizeof(h_cl_mp), cudaMemcpyHostToDevice));
            CK(alien_h100_kvq_decode(Q, kc, vc, ks, vs, bt, cl, O, po, pl, B, Hq, Hkv, mb, np, 1, 1.0e21f, is_fp8, nullptr));
            CK(cudaDeviceSynchronize());
            if (verify_finite_bf16(O, B * Hq * D, is_fp8 ? "kvq_fp8_mp_f64_fb" : "kvq_i8_mp_f64_fb")) return 1;
            __nv_bfloat16 h_o0;
            CK(cudaMemcpy(&h_o0, O, sizeof(h_o0), cudaMemcpyDeviceToHost));
            float o0 = __bfloat162float(h_o0);
            if (fabsf(o0 - 1.0f) > 0.05f) { fprintf(stderr, "FAIL %s wrong-page o0=%f (want 1.0)\n", is_fp8 ? "kvq_fp8_mp_f64_fb" : "kvq_i8_mp_f64_fb", o0); return 1; }
        }
        EXPECT_ERR(alien_h100_kvq_write(kn, vn, kc, vc, ks, vs, sm, 64, Hkv, 32, np, 1, nullptr));
        EXPECT_ERR(alien_h100_kvq_decode(Q, kc, vc, ks, vs, bt, cl, O, po, pl, B, Hq, Hkv, mb, np, 257, 0.1f, 1, nullptr));
        cudaFree(Q); cudaFree(kn); cudaFree(vn); cudaFree(O); cudaFree(kc); cudaFree(vc);
        cudaFree(ks); cudaFree(vs); cudaFree(sm); cudaFree(bt); cudaFree(cl); cudaFree(po); cudaFree(pl);
        printf("[PASS] Suite 5: KV-Quant INT8/FP8 (Tkv=0/7, |Q|=1e5, V=1e-5, negative guards)\n");
    }

    printf("ALL 5 BATCH-1 SUITES HARDENED VERIFICATION PASSED!\n");
    return 0;
}
#endif
