/* AlienMoE -- Internal typed arena accessors, dispatch/GEMM/shared launch
 * orchestration, and eager pre-join shared_stream drain / poison recovery.
 */
#ifndef AMOE_LAUNCH_CUH
#define AMOE_LAUNCH_CUH

#include "amoe_launch_aux.cuh"
#include "amoe_gemm_sm80_bf16.cuh"
#include "amoe_gemm_sm80_bf16_prefill.cuh"
#include "amoe_gemm_sm80_quant_down.cuh"
#include "amoe_gemm_sm90_bf16.cuh"
#include "amoe_gemm_sm90_fp8_down.cuh"
#include "amoe_sm80_gemv_b1.cuh"

static inline cudaError_t amoe_launch_routed_gemms(
    AlienMoeEngine *eng, const uint16_t *x_bf16, int32_t B, int32_t TM,
    int pre_routed, cudaStream_t stream) {
    const AlienMoeConfig &c = eng->cfg;
    const AmoeWorkspacePlan &p = eng->plan;
    int32_t M = B * c.top_k;
    int is_decode = (B <= 32);
    int is_w8a8 = (c.dtype == AMOE_DTYPE_FP8_E4M3);
    int is_blk128 = is_w8a8 && (c.fp8_scale_mode == AMOE_FP8_SCALE_BLOCK_128);
    int32_t grid_ctas = eng->num_sms * 3;
    if (c.shared_inter_dim > 0 && !is_decode && grid_ctas > 32) grid_ctas -= 16;

    int32_t *counts = amoe_ptr<int32_t>(eng, p.off_counts);
    int32_t *offsets = amoe_ptr<int32_t>(eng, p.off_offsets);
    int32_t *poff = amoe_ptr<int32_t>(eng, p.off_padded_offsets);
    int32_t *toff = amoe_ptr<int32_t>(eng, p.off_tile_offsets);
    uint64_t *tmap = amoe_ptr<uint64_t>(eng, p.off_tile_map);
    int32_t *inv = amoe_ptr<int32_t>(eng, p.off_inv_padded_tok);
    uint16_t *inter_bf16 = is_blk128 ? nullptr : amoe_ptr<uint16_t>(eng, p.off_inter);
    uint8_t  *inter_fp8  = is_w8a8 ? amoe_ptr<uint8_t>(eng, p.off_inter_fp8) : nullptr;
    float    *s_inter    = is_w8a8 ? amoe_ptr<float>(eng, p.off_s_inter) : nullptr;
    uint16_t *y_perm     = amoe_ptr<uint16_t>(eng, p.off_y_perm);
    float    *sk_buf     = amoe_ptr<float>(eng, p.off_split_k);

    const void *x_for_gu = nullptr;
    const float *sx_for_gu = nullptr;
    cudaError_t err = cudaSuccess;

    int bf16_direct = (c.dtype == AMOE_DTYPE_BF16 && TM == 16);
    if (is_decode || bf16_direct) {
        if (is_w8a8) {
            uint8_t *xf = amoe_ptr<uint8_t>(eng, p.off_x_fp8_tok);
            float *sxf = amoe_ptr<float>(eng, p.off_s_x_tok);
            amoe_quant_dense_bf16_to_fp8_kernel<<<(B + 3) / 4, 128, 0, stream>>>(
                x_bf16, xf, sxf, B, c.hidden_dim, is_blk128);
            if ((err = cudaGetLastError()) != cudaSuccess) return err;
            x_for_gu = xf;
            sx_for_gu = sxf;
        } else {
            x_for_gu = x_bf16;
        }
    } else {
        void *xp = amoe_ptr<void>(eng, p.off_x_perm);
        float *sxp = is_w8a8 ? amoe_ptr<float>(eng, p.off_s_x) : nullptr;
        amoe_permute_prefill_kernel<<<eng->num_sms * 8, 256, 0, stream>>>(
            x_bf16, inv, poff, xp, sxp, c.num_experts, c.hidden_dim, is_w8a8, is_blk128);
        if ((err = cudaGetLastError()) != cudaSuccess) return err;
        x_for_gu = xp;
        sx_for_gu = sxp;
    }

    int32_t bn_gu = (c.dtype == AMOE_DTYPE_BF16) ? 64 : 128;
    int32_t bn_dn = (c.dtype == AMOE_DTYPE_BF16) ? 128 : 64;
    int32_t sk_gu = amoe_select_split_k(B, c.top_k, c.num_experts, c.moe_inter_dim, bn_gu, c.hidden_dim, eng->num_sms);
    int32_t sk_dn = amoe_select_split_k(B, c.top_k, c.num_experts, c.hidden_dim, bn_dn, c.moe_inter_dim, eng->num_sms);
    int use_b1_gemv = (B == 1 && !pre_routed && c.hidden_dim <= 16384 && c.moe_inter_dim <= 16384);
    eng->last_dispatch_flags = 0u;

    if (use_b1_gemv && !(is_blk128 && sk_gu == 1)) {
        int32_t n_blks_gu = c.moe_inter_dim >> 2;
        if (n_blks_gu * c.top_k < eng->num_sms * 2 && (c.hidden_dim >> 7) >= 2 && sk_gu < 4)
            sk_gu = ((c.hidden_dim >> 7) < 4) ? (c.hidden_dim >> 7) : 4;
        dim3 g_b1((uint32_t)n_blks_gu, (uint32_t)c.top_k, (uint32_t)sk_gu);
        amoe_sm80_gemv_b1_gate_up_kernel<<<g_b1, 128, (size_t)c.hidden_dim * 2u, stream>>>(
            x_for_gu, sx_for_gu, eng->w.w_gate_up, static_cast<const float *>(eng->w.s_gate_up),
            counts, offsets, poff, toff, tmap, inter_bf16, inter_fp8, s_inter, sk_buf,
            c.num_experts, c.hidden_dim, c.moe_inter_dim, sk_gu, M, c.dtype, c.fp8_scale_mode);
    } else if (c.dtype == AMOE_DTYPE_BF16) {
        size_t sm16 = 3u * (16u + 128u) * 64u * 2u;  /* 55,296 B -> 2 CTAs/SM * 256 th = 16 warps/SM */
        int32_t mt16 = (M + c.num_experts * 15) / 16;
        if (M < mt16) mt16 = M;
        int32_t g16_gu = mt16 * (c.moe_inter_dim >> 6) * (is_decode ? sk_gu : 1);
        if (is_decode || TM == 16) {
            amoe_sm80_bf16_gate_up_kernel<16, 1><<<g16_gu, 256, sm16, stream>>>(
                static_cast<const uint16_t *>(x_for_gu), static_cast<const uint16_t *>(eng->w.w_gate_up),
                counts, offsets, poff, toff, tmap, inv, inter_bf16, sk_buf,
                c.num_experts, c.hidden_dim, c.moe_inter_dim, is_decode ? sk_gu : 1, M);
        } else if (eng->arch_major >= 9 && eng->tma_act_ready && eng->tma_w_ready) {
            eng->last_dispatch_flags |= AMOE_DISPATCH_SM90_GU;
            size_t sm90 = 1024u + 4u * 40960u; /* 164,864 B <= 227 KB (4-stage, 2 CWG, BN=128) */
            int32_t max_tiles = (M + c.num_experts * 63) / 64;
            int32_t max_tasks = max_tiles * (c.moe_inter_dim >> 7);
            int32_t g90 = (max_tasks > 512) ? max_tasks : eng->num_sms;
            amoe_sm90_bf16_gate_up_prefill64_kernel<<<g90, 384, sm90, stream>>>(
                eng->tmap_x64, eng->tmap_wgu, counts, poff, toff, tmap,
                inter_bf16, c.num_experts, c.hidden_dim, c.moe_inter_dim);
        } else {
            size_t sm_pf = 3u * 192u * 64u * 2u; /* 73,728 B -> 2 CTAs/SM on A100 */
            int32_t max_tiles = (M + c.num_experts * 63) / 64;
            int32_t pf_grid = max_tiles * (c.moe_inter_dim >> 6);
            amoe_sm80_bf16_gate_up_prefill64_kernel<<<pf_grid, 256, sm_pf, stream>>>(
                static_cast<const uint16_t *>(x_for_gu), static_cast<const uint16_t *>(eng->w.w_gate_up),
                counts, poff, toff, tmap, inter_bf16, c.num_experts, c.hidden_dim, c.moe_inter_dim);
        }
    } else {
        const float *s_gu = static_cast<const float *>(eng->w.s_gate_up);
        size_t q_dyn = (is_w8a8 && is_blk128) ? ((size_t)TM * 128u * 4u) : 0u;
        if (c.dtype == AMOE_DTYPE_W4A16)
            amoe_dispatch_q_gu<AMOE_DTYPE_W4A16, 0>(is_decode, TM, grid_ctas, 0, stream,
                x_for_gu, sx_for_gu, eng->w.w_gate_up, s_gu, counts, offsets, poff, toff, tmap, inv,
                inter_bf16, inter_fp8, s_inter, sk_buf, c.num_experts, c.hidden_dim, c.moe_inter_dim, sk_gu, M, c.fp8_scale_mode);
        else if (c.dtype == AMOE_DTYPE_FP8_W8A16)
            amoe_dispatch_q_gu<AMOE_DTYPE_FP8_W8A16, 0>(is_decode, TM, grid_ctas, 0, stream,
                x_for_gu, sx_for_gu, eng->w.w_gate_up, s_gu, counts, offsets, poff, toff, tmap, inv,
                inter_bf16, inter_fp8, s_inter, sk_buf, c.num_experts, c.hidden_dim, c.moe_inter_dim, sk_gu, M, c.fp8_scale_mode);
        else if (is_w8a8 && !is_decode && TM == 64 && eng->arch_major >= 9 && eng->tma_act_ready && eng->tma_w_ready) {
            eng->last_dispatch_flags |= AMOE_DISPATCH_SM90_GU;
            size_t sm90 = 1024u + 4u * 40960u; /* 164,864 B <= 227 KB */
            int32_t g90 = eng->num_sms;
            if (is_blk128)
                amoe_sm90_fp8_gate_up_prefill64_kernel<1><<<g90, 384, sm90, stream>>>(
                    eng->tmap_x64, eng->tmap_wgu, sx_for_gu, s_gu, counts, poff, toff, tmap,
                    inter_bf16, inter_fp8, s_inter, c.num_experts, c.hidden_dim, c.moe_inter_dim);
            else
                amoe_sm90_fp8_gate_up_prefill64_kernel<0><<<g90, 384, sm90, stream>>>(
                    eng->tmap_x64, eng->tmap_wgu, sx_for_gu, s_gu, counts, poff, toff, tmap,
                    inter_bf16, inter_fp8, s_inter, c.num_experts, c.hidden_dim, c.moe_inter_dim);
        } else if (is_blk128)
            amoe_dispatch_q_gu<AMOE_DTYPE_FP8_E4M3, 1>(is_decode, TM, grid_ctas, q_dyn, stream,
                x_for_gu, sx_for_gu, eng->w.w_gate_up, s_gu, counts, offsets, poff, toff, tmap, inv,
                inter_bf16, inter_fp8, s_inter, sk_buf, c.num_experts, c.hidden_dim, c.moe_inter_dim, sk_gu, M, c.fp8_scale_mode);
        else
            amoe_dispatch_q_gu<AMOE_DTYPE_FP8_E4M3, 0>(is_decode, TM, grid_ctas, 0, stream,
                x_for_gu, sx_for_gu, eng->w.w_gate_up, s_gu, counts, offsets, poff, toff, tmap, inv,
                inter_bf16, inter_fp8, s_inter, sk_buf, c.num_experts, c.hidden_dim, c.moe_inter_dim, sk_gu, M, c.fp8_scale_mode);
    }
    if ((err = cudaGetLastError()) != cudaSuccess) return err;

    if (sk_gu > 1) {
        int32_t r_bound1 = M * TM;
        int32_t r_bound2 = M + c.num_experts * (TM - 1);
        int32_t max_rows_est = (r_bound1 < r_bound2) ? r_bound1 : r_bound2;
        dim3 g_red((uint32_t)(c.moe_inter_dim / 128), (uint32_t)max_rows_est);
        amoe_splitk_reduce_swiglu_kernel<<<g_red, 128, 0, stream>>>(
            sk_buf, sx_for_gu, static_cast<const float *>(eng->w.s_gate_up),
            counts, offsets, poff, toff, tmap, inv, inter_bf16, inter_fp8, s_inter,
            c.num_experts, c.moe_inter_dim, TM, sk_gu, M, c.dtype, c.fp8_scale_mode);
        if ((err = cudaGetLastError()) != cudaSuccess) return err;
    }

    if (is_w8a8 && !is_blk128) {
        amoe_quant_fp8_per_token_kernel<<<eng->num_sms * 2, 128, 0, stream>>>(
            inter_bf16, counts, poff, tmap, toff, inter_fp8, s_inter,
            c.num_experts, c.moe_inter_dim, TM);
        if ((err = cudaGetLastError()) != cudaSuccess) return err;
    }

    const void *inter_for_down = is_w8a8 ? (const void *)inter_fp8 : (const void *)inter_bf16;
    if (use_b1_gemv) {
        int32_t d_blks = c.hidden_dim >> 2;
        if (d_blks * c.top_k < eng->num_sms * 2 && (c.moe_inter_dim >> 7) >= 2 && sk_dn < 4)
            sk_dn = ((c.moe_inter_dim >> 7) < 4) ? (c.moe_inter_dim >> 7) : 4;
        dim3 g_dn1((uint32_t)d_blks, (uint32_t)c.top_k, (uint32_t)sk_dn);
        amoe_sm80_gemv_b1_down_kernel<<<g_dn1, 128, (size_t)c.moe_inter_dim * 2u, stream>>>(
            inter_for_down, s_inter, eng->w.w_down, static_cast<const float *>(eng->w.s_down),
            counts, offsets, poff, toff, tmap, y_perm, sk_buf,
            c.num_experts, c.hidden_dim, c.moe_inter_dim, sk_dn, M, c.dtype, c.fp8_scale_mode);
    } else if (c.dtype == AMOE_DTYPE_BF16) {
        size_t sm16 = 3u * (16u + 128u) * 64u * 2u;  /* 55,296 B -> 2 CTAs/SM on A100 */
        int32_t mt16 = (M + c.num_experts * 15) / 16;
        if (M < mt16) mt16 = M;
        int32_t g16_dn = mt16 * (c.hidden_dim >> 7) * (is_decode ? sk_dn : 1);
        if (is_decode) {
            amoe_sm80_bf16_down_kernel<16, 1><<<g16_dn, 256, sm16, stream>>>(
                inter_bf16, static_cast<const uint16_t *>(eng->w.w_down),
                counts, offsets, poff, toff, tmap, y_perm, sk_buf,
                c.num_experts, c.hidden_dim, c.moe_inter_dim, sk_dn, M);
        } else if (TM == 16) {
            amoe_sm80_bf16_down_kernel<16, 0><<<g16_dn, 256, sm16, stream>>>(
                inter_bf16, static_cast<const uint16_t *>(eng->w.w_down),
                counts, offsets, poff, toff, tmap, y_perm, sk_buf,
                c.num_experts, c.hidden_dim, c.moe_inter_dim, 1, M);
        } else if (eng->arch_major >= 9 && eng->tma_act_ready && eng->tma_w_ready) {
            eng->last_dispatch_flags |= AMOE_DISPATCH_SM90_DOWN;
            int32_t max_tiles = (M + c.num_experts * 63) / 64;
            if ((c.hidden_dim & 255) == 0) {
                eng->last_dispatch_flags |= AMOE_DISPATCH_SM90_DOWN_2WG;
                int32_t max_tasks = max_tiles * (c.hidden_dim >> 8);
                int32_t g90 = (max_tasks > 512) ? max_tasks : eng->num_sms;
                size_t sm90 = 1024u + 4u * 40960u; /* 164,864 B <= 227 KB (4-stage, 2-WG BN=256) */
                amoe_sm90_bf16_down_prefill64_kernel<2><<<g90, 384, sm90, stream>>>(
                    eng->tmap_inter64, eng->tmap_wd, counts, offsets, poff, toff, tmap,
                    y_perm, c.num_experts, c.hidden_dim, c.moe_inter_dim);
            } else {
                int32_t max_tasks = max_tiles * (c.hidden_dim >> 7);
                int32_t g90 = (max_tasks > 512) ? max_tasks : eng->num_sms;
                size_t sm90 = 1024u + 4u * 24576u; /* 99,328 B <= 227 KB (4-stage, 1-WG BN=128) */
                amoe_sm90_bf16_down_prefill64_kernel<1><<<g90, 256, sm90, stream>>>(
                    eng->tmap_inter64, eng->tmap_wd, counts, offsets, poff, toff, tmap,
                    y_perm, c.num_experts, c.hidden_dim, c.moe_inter_dim);
            }
        } else {
            size_t sm_pf = 3u * 192u * 64u * 2u; /* 73,728 B -> 2 CTAs/SM on A100 */
            int32_t max_tiles = (M + c.num_experts * 63) / 64;
            int32_t pf_grid = max_tiles * (c.hidden_dim >> 7);
            amoe_sm80_bf16_down_prefill64_kernel<<<pf_grid, 256, sm_pf, stream>>>(
                inter_bf16, static_cast<const uint16_t *>(eng->w.w_down),
                counts, offsets, poff, toff, tmap, y_perm, c.num_experts, c.hidden_dim, c.moe_inter_dim);
        }
    } else {
        const float *s_dn = static_cast<const float *>(eng->w.s_down);
        if (c.dtype == AMOE_DTYPE_W4A16)
            amoe_dispatch_q_dn<AMOE_DTYPE_W4A16>(is_decode, TM, grid_ctas, stream,
                inter_for_down, s_inter, eng->w.w_down, s_dn, counts, offsets, poff, toff, tmap,
                y_perm, sk_buf, c.num_experts, c.hidden_dim, c.moe_inter_dim, sk_dn, M, c.fp8_scale_mode);
        else if (c.dtype == AMOE_DTYPE_FP8_W8A16)
            amoe_dispatch_q_dn<AMOE_DTYPE_FP8_W8A16>(is_decode, TM, grid_ctas, stream,
                inter_for_down, s_inter, eng->w.w_down, s_dn, counts, offsets, poff, toff, tmap,
                y_perm, sk_buf, c.num_experts, c.hidden_dim, c.moe_inter_dim, sk_dn, M, c.fp8_scale_mode);
        else if (is_w8a8 && !is_decode && TM == 64 && eng->arch_major >= 9 && eng->tma_act_ready && eng->tma_w_ready) {
            eng->last_dispatch_flags |= AMOE_DISPATCH_SM90_DOWN;
            int32_t g90 = eng->num_sms;
            if ((c.hidden_dim & 255) == 0) {
                eng->last_dispatch_flags |= AMOE_DISPATCH_SM90_DOWN_2WG;
                size_t sm90 = 1024u + 4u * 40960u; /* 164,864 B <= 227 KB (2-WG BN=256) */
                if (is_blk128)
                    amoe_sm90_fp8_down_prefill64_2wg_kernel<1><<<g90, 384, sm90, stream>>>(
                        eng->tmap_inter64, eng->tmap_wd, s_inter, s_dn, counts, offsets, poff, toff, tmap,
                        y_perm, c.num_experts, c.hidden_dim, c.moe_inter_dim);
                else
                    amoe_sm90_fp8_down_prefill64_2wg_kernel<0><<<g90, 384, sm90, stream>>>(
                        eng->tmap_inter64, eng->tmap_wd, s_inter, s_dn, counts, offsets, poff, toff, tmap,
                        y_perm, c.num_experts, c.hidden_dim, c.moe_inter_dim);
            } else {
                size_t sm90 = 1024u + 4u * 24576u;
                if (is_blk128)
                    amoe_sm90_fp8_down_prefill64_kernel<1><<<g90, 256, sm90, stream>>>(
                        eng->tmap_inter64, eng->tmap_wd, s_inter, s_dn, counts, offsets, poff, toff, tmap,
                        y_perm, c.num_experts, c.hidden_dim, c.moe_inter_dim);
                else
                    amoe_sm90_fp8_down_prefill64_kernel<0><<<g90, 256, sm90, stream>>>(
                        eng->tmap_inter64, eng->tmap_wd, s_inter, s_dn, counts, offsets, poff, toff, tmap,
                        y_perm, c.num_experts, c.hidden_dim, c.moe_inter_dim);
            }
        } else
            amoe_dispatch_q_dn<AMOE_DTYPE_FP8_E4M3>(is_decode, TM, grid_ctas, stream,
                inter_for_down, s_inter, eng->w.w_down, s_dn, counts, offsets, poff, toff, tmap,
                y_perm, sk_buf, c.num_experts, c.hidden_dim, c.moe_inter_dim, sk_dn, M, c.fp8_scale_mode);
    }
    if ((err = cudaGetLastError()) != cudaSuccess) return err;

    if (sk_dn > 1) {
        dim3 g_rd((uint32_t)(c.hidden_dim / 128), (uint32_t)M);
        amoe_splitk_reduce_down_kernel<<<g_rd, 128, 0, stream>>>(
            sk_buf, s_inter, static_cast<const float *>(eng->w.s_down),
            offsets, poff, amoe_ptr<int32_t>(eng, p.off_slot_exp), y_perm,
            c.num_experts, c.hidden_dim, sk_dn, M, c.dtype, c.fp8_scale_mode);
        if ((err = cudaGetLastError()) != cudaSuccess) return err;
    }
    return cudaSuccess;
}

#endif /* AMOE_LAUNCH_CUH */
