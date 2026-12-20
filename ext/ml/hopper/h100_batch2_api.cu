/*
 * Alien-ML Hopper (sm_90a) Batch 2 C ABI Entrypoints & Hardened Sanitizer Main
 */
#include "alien_h100_batch2.h"
#include "h100_moe_gate_dispatch.cuh"
#include "h100_moe_permute.cuh"
#include "h100_embed_varlen.cuh"
#include "h100_embed_pool_rope.cuh"
#include "h100_w4a16_gemv.cuh"
#include "h100_w8a16_rmsnorm.cuh"

#include <cuda_runtime.h>
#include <limits.h>
#include <math.h>
#include <stdio.h>
#include <stdlib.h>

static int h100_b2_check_sm90a_device(void) {
    int dev = 0;
    if (cudaGetDevice(&dev) != cudaSuccess) return -2;
    int major = 0, minor = 0;
    if (cudaDeviceGetAttribute(&major, cudaDevAttrComputeCapabilityMajor, dev) != cudaSuccess) return -2;
    if (cudaDeviceGetAttribute(&minor, cudaDevAttrComputeCapabilityMinor, dev) != cudaSuccess) return -2;
    return (major == 9 && minor == 0) ? 0 : -2;
}

static size_t h100_align16(size_t x) { return (x + 15u) & ~((size_t)15u); }

struct B2Range { const void *ptr; size_t bytes; };

static bool b2_ranges_overlap(const void *a, size_t na, const void *b, size_t nb) {
    if (!a || !b || na == 0 || nb == 0) return false;
    uintptr_t a0 = (uintptr_t)a, b0 = (uintptr_t)b;
    uintptr_t a1 = a0 + na, b1 = b0 + nb;
    return (a0 < b1) && (b0 < a1);
}

/* Returns true if any output in outs[0..n_out) overlaps another output or any input in ins[0..n_in). */
static bool b2_outputs_overlap(const B2Range *outs, int n_out, const B2Range *ins, int n_in) {
    for (int i = 0; i < n_out; ++i) {
        if (!outs[i].ptr || outs[i].bytes == 0) continue;
        for (int j = i + 1; j < n_out; ++j)
            if (b2_ranges_overlap(outs[i].ptr, outs[i].bytes, outs[j].ptr, outs[j].bytes)) return true;
        for (int j = 0; j < n_in; ++j)
            if (b2_ranges_overlap(outs[i].ptr, outs[i].bytes, ins[j].ptr, ins[j].bytes)) return true;
    }
    return false;
}

static bool b2_checked_mul_bytes(int64_t a, int64_t b, size_t elem_sz, size_t *out_bytes) {
    if (a <= 0 || b <= 0 || elem_sz == 0) return false;
    int64_t max_elems = (int64_t)(INT64_MAX / (int64_t)elem_sz);
    if (a > max_elems / b) return false;
    *out_bytes = (size_t)(a * b) * elem_sz;
    return true;
}

static bool b2_checked_stride_bytes(int total_tok, int64_t stride, int64_t tail, size_t elem_sz, size_t *out_bytes) {
    if (total_tok <= 0 || stride < tail || tail <= 0) return false;
    int64_t max_elems = (int64_t)(INT64_MAX / (int64_t)elem_sz);
    if (tail > max_elems) return false;
    if (total_tok > 1 && (int64_t)(total_tok - 1) > (max_elems - tail) / stride) return false;
    int64_t elems = (int64_t)(total_tok - 1) * stride + tail;
    *out_bytes = (size_t)elems * elem_sz;
    return true;
}

extern "C" {

size_t alien_h100_moe_workspace_bytes(int N, int E, int K) {
    if (N <= 0 || E <= 0 || E > 256 || K <= 0 || K > 8 || K > E) return 0;
    int64_t NK = (int64_t)N * (int64_t)K;
    if (NK > (int64_t)INT32_MAX) return 0;
    int64_t G_hist = (NK + 255) / 256;
    int64_t G_lvl2 = (G_hist > 256) ? ((G_hist + 255) / 256) : 0;
    int64_t G_tok  = ((int64_t)N + 7) / 8;
    size_t b_tc  = h100_align16((size_t)G_hist * (size_t)E * sizeof(int32_t));
    size_t b_to  = h100_align16((size_t)G_hist * (size_t)E * sizeof(int32_t));
    size_t b_bs  = (G_lvl2 > 0) ? h100_align16((size_t)G_lvl2 * (size_t)E * sizeof(int32_t)) : 0;
    size_t b_bo  = (G_lvl2 > 0) ? h100_align16((size_t)G_lvl2 * (size_t)E * sizeof(int32_t)) : 0;
    size_t b_ps  = h100_align16((size_t)G_tok  * (size_t)E * sizeof(double));
    size_t b_ep  = h100_align16((size_t)E * sizeof(double));
    return b_tc + b_to + b_bs + b_bo + b_ps + b_ep;
}

int alien_h100_moe_gate_dispatch_bf16(
    const uint16_t *logits, int N, int E, int K,
    int32_t *topk_idx, float *topk_w,
    int32_t *counts, int32_t *offsets, int32_t *slot_map,
    float *aux_loss_out, void *workspace, size_t workspace_bytes,
    void *stream) {

    if (h100_b2_check_sm90a_device() != 0) return -2;
    if (!logits || !topk_idx || !topk_w || !counts || !offsets || !slot_map || !workspace) return -1;
    if (N <= 0 || E <= 0 || E > 256 || K <= 0 || K > 8 || K > E) return -1;
    int64_t NK = (int64_t)N * (int64_t)K;
    if (NK > (int64_t)INT32_MAX) return -1;
    if (!h100_is_aligned(logits, 2) || !h100_is_aligned(topk_idx, 4) || !h100_is_aligned(topk_w, 4) ||
        !h100_is_aligned(counts, 4) || !h100_is_aligned(offsets, 4) || !h100_is_aligned(slot_map, 4) ||
        !h100_is_aligned(workspace, 8) || (aux_loss_out && !h100_is_aligned(aux_loss_out, 4))) return -3;

    size_t need = alien_h100_moe_workspace_bytes(N, E, K);
    if (need == 0 || workspace_bytes < need) return -1;
    B2Range ins[1]  = {{logits, (size_t)N * (size_t)E * 2u}};
    B2Range outs[7] = {
        {topk_idx, (size_t)NK * 4u}, {topk_w, (size_t)NK * 4u},
        {counts, (size_t)E * 4u}, {offsets, (size_t)(E + 1) * 4u},
        {slot_map, (size_t)NK * 4u}, {aux_loss_out, aux_loss_out ? 4u : 0u},
        {workspace, need}};
    if (b2_outputs_overlap(outs, 7, ins, 1)) return -3;

    int64_t G_hist = (NK + 255) / 256;
    int64_t G_lvl2 = (G_hist > 256) ? ((G_hist + 255) / 256) : 0;
    int64_t G_tok  = ((int64_t)N + 7) / 8;
    if (G_hist > (int64_t)INT32_MAX || G_tok > (int64_t)INT32_MAX) return -1;

    uint8_t *wp = reinterpret_cast<uint8_t *>(workspace);
    size_t b_tc = h100_align16((size_t)G_hist * (size_t)E * sizeof(int32_t));
    size_t b_to = h100_align16((size_t)G_hist * (size_t)E * sizeof(int32_t));
    size_t b_bs = (G_lvl2 > 0) ? h100_align16((size_t)G_lvl2 * (size_t)E * sizeof(int32_t)) : 0;
    size_t b_bo = (G_lvl2 > 0) ? h100_align16((size_t)G_lvl2 * (size_t)E * sizeof(int32_t)) : 0;
    size_t b_ps = h100_align16((size_t)G_tok  * (size_t)E * sizeof(double));
    int32_t *tile_counts  = reinterpret_cast<int32_t *>(wp);
    int32_t *tile_offsets = reinterpret_cast<int32_t *>(wp + b_tc);
    int32_t *blk_sums     = reinterpret_cast<int32_t *>(wp + b_tc + b_to);
    int32_t *blk_offsets  = reinterpret_cast<int32_t *>(wp + b_tc + b_to + b_bs);
    double  *block_p_sum  = reinterpret_cast<double  *>(wp + b_tc + b_to + b_bs + b_bo);
    double  *expert_p_sum = reinterpret_cast<double  *>(wp + b_tc + b_to + b_bs + b_bo + b_ps);

    cudaStream_t st = reinterpret_cast<cudaStream_t>(stream);
    int do_aux = (aux_loss_out != nullptr) ? 1 : 0;

    k_h100_moe_topk_softmax_bf16<<<(unsigned)G_tok, 256, 0, st>>>(
        logits, topk_idx, topk_w, block_p_sum, N, E, K, (int)G_tok, do_aux);
    k_h100_moe_hist_tiles<<<(unsigned)G_hist, 256, 0, st>>>(
        topk_idx, tile_counts, NK, E);
    if (G_lvl2 == 0) {
        k_h100_moe_tile_scan<<<(unsigned)E, 256, 0, st>>>(
            tile_counts, tile_offsets, counts, (int)G_hist, E);
    } else {
        dim3 g_l1((unsigned)G_lvl2, (unsigned)E);
        k_h100_moe_tile_scan_lvl1<<<g_l1, 256, 0, st>>>(
            tile_counts, tile_offsets, blk_sums, (int)G_hist, E);
        k_h100_moe_tile_scan<<<(unsigned)E, 256, 0, st>>>(
            blk_sums, blk_offsets, counts, (int)G_lvl2, E);
        k_h100_moe_tile_scan_add<<<g_l1, 256, 0, st>>>(
            tile_offsets, blk_offsets, (int)G_hist, E);
    }
    k_h100_moe_expert_scan<<<1, 256, 0, st>>>(counts, offsets, E);
    k_h100_moe_scatter_slots<<<(unsigned)G_hist, 256, 0, st>>>(
        topk_idx, tile_offsets, offsets, slot_map, NK, E);
    if (do_aux) {
        k_h100_moe_aux_loss_reduce<<<(unsigned)E, 256, 0, st>>>(
            block_p_sum, expert_p_sum, (int)G_tok, E);
        k_h100_moe_aux_loss_finalize<<<1, 256, 0, st>>>(
            expert_p_sum, counts, aux_loss_out, N, E, K);
    }
    return (cudaGetLastError() == cudaSuccess) ? 0 : -10;
}

int alien_h100_moe_permute_bf16(
    const uint16_t *X, const int32_t *slot_map, const float *topk_w,
    uint16_t *X_perm, float *W_perm,
    int N, int D, int K, void *stream) {

    if (h100_b2_check_sm90a_device() != 0) return -2;
    if (!X || !slot_map || !topk_w || !X_perm) return -1;
    if (N <= 0 || D <= 0 || K <= 0 || K > 8) return -1;
    if ((int64_t)N * K > (int64_t)INT32_MAX) return -1;
    if (!h100_is_aligned(X, 2) || !h100_is_aligned(X_perm, 2) ||
        !h100_is_aligned(slot_map, 4) || !h100_is_aligned(topk_w, 4) ||
        (W_perm && !h100_is_aligned(W_perm, 4))) return -3;
    int64_t NK = (int64_t)N * K;
    size_t b_x = 0, b_xp = 0, b_nk4 = 0;
    if (!b2_checked_mul_bytes((int64_t)N, (int64_t)D, 2u, &b_x) ||
        !b2_checked_mul_bytes(NK, (int64_t)D, 2u, &b_xp) ||
        !b2_checked_mul_bytes(NK, 1ll, 4u, &b_nk4)) return -1;
    B2Range ins[3]  = {{X, b_x}, {slot_map, b_nk4}, {topk_w, b_nk4}};
    B2Range outs[2] = {{X_perm, b_xp}, {W_perm, W_perm ? b_nk4 : 0u}};
    if (b2_outputs_overlap(outs, 2, ins, 3)) return -3;

    cudaStream_t st = reinterpret_cast<cudaStream_t>(stream);
    k_h100_moe_permute_bf16<<<(unsigned)N, 256, 0, st>>>(X, slot_map, topk_w, X_perm, W_perm, N, D, K);
    return (cudaGetLastError() == cudaSuccess) ? 0 : -10;
}

int alien_h100_moe_combine_bf16(
    const uint16_t *Y_perm, const int32_t *slot_map, const float *topk_w,
    uint16_t *Y_out, int N, int D, int K, void *stream) {

    if (h100_b2_check_sm90a_device() != 0) return -2;
    if (!Y_perm || !slot_map || !topk_w || !Y_out) return -1;
    if (N <= 0 || D <= 0 || K <= 0 || K > 8) return -1;
    if ((int64_t)N * K > (int64_t)INT32_MAX) return -1;
    if (!h100_is_aligned(Y_perm, 2) || !h100_is_aligned(Y_out, 2) ||
        !h100_is_aligned(slot_map, 4) || !h100_is_aligned(topk_w, 4)) return -3;
    int64_t NK = (int64_t)N * K;
    size_t b_yp = 0, b_yo = 0, b_nk4 = 0;
    if (!b2_checked_mul_bytes(NK, (int64_t)D, 2u, &b_yp) ||
        !b2_checked_mul_bytes((int64_t)N, (int64_t)D, 2u, &b_yo) ||
        !b2_checked_mul_bytes(NK, 1ll, 4u, &b_nk4)) return -1;
    B2Range ins[3]  = {{Y_perm, b_yp}, {slot_map, b_nk4}, {topk_w, b_nk4}};
    B2Range outs[1] = {{Y_out, b_yo}};
    if (b2_outputs_overlap(outs, 1, ins, 3)) return -3;

    cudaStream_t st = reinterpret_cast<cudaStream_t>(stream);
    k_h100_moe_combine_bf16<<<(unsigned)N, 256, 0, st>>>(Y_perm, slot_map, topk_w, Y_out, N, D, K);
    return (cudaGetLastError() == cudaSuccess) ? 0 : -10;
}

int alien_h100_embed_varlen_fa_bf16(
    const uint16_t *Q, const uint16_t *K, const uint16_t *V,
    const int32_t *cu_seqlens, uint16_t *O,
    int B, int Hq, int Hkv, int D, int total_tok, int max_seqlen,
    int64_t q_stride_t, int64_t k_stride_t, int64_t v_stride_t,
    float scale, int is_causal, void *stream) {

    if (h100_b2_check_sm90a_device() != 0) return -2;
    if (!Q || !K || !V || !cu_seqlens || !O) return -1;
    if (B <= 0 || B > 65535 || Hq <= 0 || Hq > 65535 || Hkv <= 0 || Hkv > Hq || (Hq % Hkv) != 0) return -1;
    if (D != 64 && D != 128) return -1;
    if (total_tok <= 0 || max_seqlen <= 0 || max_seqlen > INT32_MAX - 63) return -1;
    if (!isfinite(scale)) return -1;
    if (!h100_is_aligned(Q, 2) || !h100_is_aligned(K, 2) || !h100_is_aligned(V, 2) ||
        !h100_is_aligned(O, 2) || !h100_is_aligned(cu_seqlens, 4)) return -3;

    if (q_stride_t < 0 || k_stride_t < 0 || v_stride_t < 0) return -1;
    int64_t min_qst = (int64_t)Hq * D, min_kvst = (int64_t)Hkv * D;
    if ((q_stride_t > 0 && q_stride_t < min_qst) ||
        (k_stride_t > 0 && k_stride_t < min_kvst) ||
        (v_stride_t > 0 && v_stride_t < min_kvst)) return -1;
    int64_t qst = (q_stride_t > 0) ? q_stride_t : min_qst;
    int64_t kst = (k_stride_t > 0) ? k_stride_t : min_kvst;
    int64_t vst = (v_stride_t > 0) ? v_stride_t : min_kvst;
    size_t b_q = 0, b_k = 0, b_v = 0, b_o = 0;
    if (!b2_checked_stride_bytes(total_tok, qst, min_qst, 2u, &b_q) ||
        !b2_checked_stride_bytes(total_tok, kst, min_kvst, 2u, &b_k) ||
        !b2_checked_stride_bytes(total_tok, vst, min_kvst, 2u, &b_v) ||
        !b2_checked_stride_bytes(total_tok, min_qst, min_qst, 2u, &b_o)) return -1;
    B2Range ins[4]  = {{Q, b_q}, {K, b_k}, {V, b_v}, {cu_seqlens, (size_t)(B + 1) * 4u}};
    B2Range outs[1] = {{O, b_o}};
    if (b2_outputs_overlap(outs, 1, ins, 4)) return -3;

    cudaStream_t st = reinterpret_cast<cudaStream_t>(stream);
    int *d_bad = nullptr;
    /* Unconditional data-independent work cap: inline CTA validation only when B <= 512 and
     * total grid_ctas * B <= 128M (even under adversarial cu_seqlens); larger grids use O(B) pre-pass. */
    int64_t grid_x = ((int64_t)max_seqlen + 63LL) / 64LL;
    int64_t grid_ctas = grid_x * (int64_t)Hq * (int64_t)B;
    bool use_prepass = (B > 512) || (grid_ctas > (134217728LL / (int64_t)B));
    if (use_prepass) {
        if (cudaMallocAsync(&d_bad, sizeof(int), st) != cudaSuccess) return -10;
        k_h100_embed_validate_cu<<<1, 256, 0, st>>>(cu_seqlens, B, total_tok, max_seqlen, d_bad);
    }
    dim3 grid((unsigned)grid_x, (unsigned)Hq, (unsigned)B);

    if (D == 128) {
        if (is_causal) k_h100_embed_varlen_fa_bf16<128, 32, true><<<grid, 128, 0, st>>>(Q, K, V, cu_seqlens, d_bad, O, B, Hq, Hkv, total_tok, max_seqlen, qst, kst, vst, scale);
        else           k_h100_embed_varlen_fa_bf16<128, 32, false><<<grid, 128, 0, st>>>(Q, K, V, cu_seqlens, d_bad, O, B, Hq, Hkv, total_tok, max_seqlen, qst, kst, vst, scale);
    } else {
        if (is_causal) k_h100_embed_varlen_fa_bf16<64, 64, true><<<grid, 128, 0, st>>>(Q, K, V, cu_seqlens, d_bad, O, B, Hq, Hkv, total_tok, max_seqlen, qst, kst, vst, scale);
        else           k_h100_embed_varlen_fa_bf16<64, 64, false><<<grid, 128, 0, st>>>(Q, K, V, cu_seqlens, d_bad, O, B, Hq, Hkv, total_tok, max_seqlen, qst, kst, vst, scale);
    }
    cudaError_t ke = cudaGetLastError();
    cudaError_t fe = d_bad ? cudaFreeAsync(d_bad, st) : cudaSuccess;
    return (ke == cudaSuccess && fe == cudaSuccess) ? 0 : -10;
}

int alien_h100_embed_pool_l2norm_bf16(
    const uint16_t *H, const int32_t *cu_seqlens, uint16_t *Y,
    int B, int D, int total_tok, int pool_mode, float eps, void *stream) {

    if (h100_b2_check_sm90a_device() != 0) return -2;
    if (!H || !cu_seqlens || !Y) return -1;
    if (B <= 0 || B > INT32_MAX - 1 || D <= 0 || total_tok <= 0 || pool_mode < 0 || pool_mode > 2) return -1;
    if (!isfinite(eps) || eps < 0.0f) return -1;
    if (!h100_is_aligned(H, 2) || !h100_is_aligned(Y, 2) || !h100_is_aligned(cu_seqlens, 4)) return -3;
    size_t b_h = 0, b_cu = 0, b_y = 0;
    if (!b2_checked_mul_bytes((int64_t)total_tok, (int64_t)D, 2u, &b_h) ||
        !b2_checked_mul_bytes((int64_t)B + 1ll, 1ll, 4u, &b_cu) ||
        !b2_checked_mul_bytes((int64_t)B, (int64_t)D, 2u, &b_y)) return -1;
    B2Range ins[2]  = {{H, b_h}, {cu_seqlens, b_cu}};
    B2Range outs[1] = {{Y, b_y}};
    if (b2_outputs_overlap(outs, 1, ins, 2)) return -3;

    cudaStream_t st = reinterpret_cast<cudaStream_t>(stream);
    int *d_bad = nullptr;
    if (B > 512) {
        if (cudaMallocAsync(&d_bad, sizeof(int), st) != cudaSuccess) return -10;
        k_h100_embed_validate_cu<<<1, 256, 0, st>>>(cu_seqlens, B, total_tok, 0, d_bad);
    }
    k_h100_embed_pool_l2norm_bf16<<<(unsigned)B, 256, 0, st>>>(H, cu_seqlens, d_bad, Y, B, D, total_tok, pool_mode, eps);
    cudaError_t ke = cudaGetLastError();
    cudaError_t fe = d_bad ? cudaFreeAsync(d_bad, st) : cudaSuccess;
    return (ke == cudaSuccess && fe == cudaSuccess) ? 0 : -10;
}

int alien_h100_w4a16_gemv_bf16(
    const uint16_t *X, const uint32_t *W_q, const uint16_t *scales,
    uint16_t *Y, int M, int N, int K, void *stream) {

    if (h100_b2_check_sm90a_device() != 0) return -2;
    if (!X || !W_q || !scales || !Y) return -1;
    if (M <= 0 || N <= 0 || K < 128 || (K & 127) != 0) return -1;
    if (!h100_is_aligned(X, 2) || !h100_is_aligned(Y, 2) || !h100_is_aligned(scales, 2) ||
        !h100_is_aligned(W_q, 16)) return -3;
    B2Range ins[3]  = {
        {X, (size_t)M * (size_t)K * 2u},
        {W_q, (size_t)N * (size_t)(K >> 3) * 4u},
        {scales, (size_t)N * (size_t)(K >> 7) * 2u}};
    B2Range outs[1] = {{Y, (size_t)M * (size_t)N * 2u}};
    if (b2_outputs_overlap(outs, 1, ins, 3)) return -3;

    cudaStream_t st = reinterpret_cast<cudaStream_t>(stream);
    if (M <= 2) {
        int64_t grid_n = ((int64_t)N + 3) / 4;
        if (grid_n > (int64_t)INT32_MAX) return -1;
        if (M == 1) k_h100_w4a16_gemv_128b_bf16<1><<<(unsigned)grid_n, 128, 0, st>>>(X, W_q, scales, Y, M, N, K);
        else        k_h100_w4a16_gemv_128b_bf16<2><<<(unsigned)grid_n, 128, 0, st>>>(X, W_q, scales, Y, M, N, K);
    } else {
        int64_t grid_n = ((int64_t)N + 15) / 16;
        if (grid_n > (int64_t)INT32_MAX) return -1;
        if (M <= 16) {
            dim3 grid((unsigned)grid_n, 1u);
            k_h100_w4a16_tc_gemm_bf16<1><<<grid, 128, 0, st>>>(X, W_q, scales, Y, M, N, K);
        } else {
            int64_t grid_m = ((int64_t)M + 31) / 32;
            if (grid_m > 65535) return -1;
            dim3 grid((unsigned)grid_n, (unsigned)grid_m);
            k_h100_w4a16_tc_gemm_bf16<2><<<grid, 128, 0, st>>>(X, W_q, scales, Y, M, N, K);
        }
    }
    return (cudaGetLastError() == cudaSuccess) ? 0 : -10;
}

int alien_h100_w4a16_dequant_bf16(
    const uint32_t *W_q, const uint16_t *scales, uint16_t *W_out,
    int N, int K, void *stream) {

    if (h100_b2_check_sm90a_device() != 0) return -2;
    if (!W_q || !scales || !W_out) return -1;
    if (N <= 0 || K < 128 || (K & 127) != 0) return -1;
    if (!h100_is_aligned(W_q, 4) || !h100_is_aligned(scales, 2) || !h100_is_aligned(W_out, 16)) return -3;
    B2Range ins[2]  = {{W_q, (size_t)N * (size_t)(K >> 3) * 4u}, {scales, (size_t)N * (size_t)(K >> 7) * 2u}};
    B2Range outs[1] = {{W_out, (size_t)N * (size_t)K * 2u}};
    if (b2_outputs_overlap(outs, 1, ins, 2)) return -3;

    int64_t tot = (int64_t)N * (K >> 3);
    int64_t grid = (tot + 255) / 256;
    if (grid > (int64_t)INT32_MAX) return -1;
    cudaStream_t st = reinterpret_cast<cudaStream_t>(stream);
    k_h100_w4a16_dequant_bf16<<<(unsigned)grid, 256, 0, st>>>(W_q, scales, W_out, N, K);
    return (cudaGetLastError() == cudaSuccess) ? 0 : -10;
}

int alien_h100_w8a16_gemv_bf16(
    const uint16_t *X, const int8_t *W_q, const uint16_t *scales,
    uint16_t *Y, int M, int N, int K, void *stream) {

    if (h100_b2_check_sm90a_device() != 0) return -2;
    if (!X || !W_q || !scales || !Y) return -1;
    if (M <= 0 || N <= 0 || K < 16 || (K & 15) != 0) return -1;
    if (!h100_is_aligned(X, 2) || !h100_is_aligned(Y, 2) || !h100_is_aligned(scales, 2) ||
        !h100_is_aligned(W_q, 16)) return -3;
    B2Range ins[3]  = {
        {X, (size_t)M * (size_t)K * 2u},
        {W_q, (size_t)N * (size_t)K},
        {scales, (size_t)N * 2u}};
    B2Range outs[1] = {{Y, (size_t)M * (size_t)N * 2u}};
    if (b2_outputs_overlap(outs, 1, ins, 3)) return -3;

    cudaStream_t st = reinterpret_cast<cudaStream_t>(stream);
    if (M <= 2) {
        int64_t grid_n = ((int64_t)N + 3) / 4;
        if (grid_n > (int64_t)INT32_MAX) return -1;
        if (M == 1) k_h100_w8a16_gemv_smallm_bf16<1><<<(unsigned)grid_n, 128, 0, st>>>(X, W_q, scales, Y, M, N, K);
        else        k_h100_w8a16_gemv_smallm_bf16<2><<<(unsigned)grid_n, 128, 0, st>>>(X, W_q, scales, Y, M, N, K);
    } else {
        int64_t grid_n = ((int64_t)N + 15) / 16;
        if (grid_n > (int64_t)INT32_MAX) return -1;
        if (M <= 16) {
            dim3 grid((unsigned)grid_n, 1u);
            k_h100_w8a16_tc_gemm_bf16<1><<<grid, 128, 0, st>>>(X, W_q, scales, Y, M, N, K);
        } else {
            int64_t grid_m = ((int64_t)M + 31) / 32;
            if (grid_m > 65535) return -1;
            dim3 grid((unsigned)grid_n, (unsigned)grid_m);
            k_h100_w8a16_tc_gemm_bf16<2><<<grid, 128, 0, st>>>(X, W_q, scales, Y, M, N, K);
        }
    }
    return (cudaGetLastError() == cudaSuccess) ? 0 : -10;
}

int alien_h100_w8a16_dequant_bf16(
    const int8_t *W_q, const uint16_t *scales, uint16_t *W_out,
    int N, int K, void *stream) {

    if (h100_b2_check_sm90a_device() != 0) return -2;
    if (!W_q || !scales || !W_out) return -1;
    if (N <= 0 || K < 16 || (K & 15) != 0) return -1;
    if (!h100_is_aligned(W_q, 8) || !h100_is_aligned(scales, 2) || !h100_is_aligned(W_out, 16)) return -3;
    B2Range ins[2]  = {{W_q, (size_t)N * (size_t)K}, {scales, (size_t)N * 2u}};
    B2Range outs[1] = {{W_out, (size_t)N * (size_t)K * 2u}};
    if (b2_outputs_overlap(outs, 1, ins, 2)) return -3;

    int64_t tot = (int64_t)N * (K >> 3);
    int64_t grid = (tot + 255) / 256;
    if (grid > (int64_t)INT32_MAX) return -1;
    cudaStream_t st = reinterpret_cast<cudaStream_t>(stream);
    k_h100_w8a16_dequant_bf16<<<(unsigned)grid, 256, 0, st>>>(W_q, scales, W_out, N, K);
    return (cudaGetLastError() == cudaSuccess) ? 0 : -10;
}

int alien_h100_rmsnorm_bf16(
    const uint16_t *X, const uint16_t *W, uint16_t *Y,
    int M, int D, float eps, void *stream) {

    if (h100_b2_check_sm90a_device() != 0) return -2;
    if (!X || !W || !Y) return -1;
    if (M <= 0 || D <= 0 || (D & 7) != 0 || !isfinite(eps) || eps < 0.0f) return -1;
    if (!h100_is_aligned(X, 16) || !h100_is_aligned(W, 16) || !h100_is_aligned(Y, 16)) return -3;
    size_t b_md = (size_t)M * (size_t)D * 2u, b_d = (size_t)D * 2u;
    if (b2_ranges_overlap(Y, b_md, W, b_d)) return -3;
    if (Y != X && b2_ranges_overlap(Y, b_md, X, b_md)) return -3;

    cudaStream_t st = reinterpret_cast<cudaStream_t>(stream);
    k_h100_rmsnorm_bf16<false><<<(unsigned)M, 256, 0, st>>>(const_cast<uint16_t *>(X), nullptr, W, Y, M, D, eps);
    return (cudaGetLastError() == cudaSuccess) ? 0 : -10;
}

int alien_h100_qkv_rope_d64_bf16(
    const uint16_t *QKV, const float *cos_tab, const float *sin_tab,
    const int32_t *pos_ids, uint16_t *Q_out, uint16_t *K_out, uint16_t *V_out,
    int n_tok, int Hq, int Hkv, int max_pos, void *stream) {

    if (h100_b2_check_sm90a_device() != 0) return -2;
    if (!QKV || !cos_tab || !sin_tab || !pos_ids || !Q_out || !K_out || !V_out) return -1;
    if (n_tok <= 0 || Hq <= 0 || Hkv <= 0 || max_pos <= 0) return -1;
    if (!h100_is_aligned(QKV, 2) || !h100_is_aligned(Q_out, 2) || !h100_is_aligned(K_out, 2) ||
        !h100_is_aligned(V_out, 2) || !h100_is_aligned(cos_tab, 4) || !h100_is_aligned(sin_tab, 4) ||
        !h100_is_aligned(pos_ids, 4)) return -3;
    int64_t tot_h = (int64_t)Hq + 2ll * (int64_t)Hkv;
    size_t b_qkv = 0, b_cs = 0, b_pos = 0, b_qo = 0, b_ko = 0;
    if (!b2_checked_mul_bytes((int64_t)n_tok, tot_h, 128u, &b_qkv) ||
        !b2_checked_mul_bytes((int64_t)max_pos, 1ll, 128u, &b_cs) ||
        !b2_checked_mul_bytes((int64_t)n_tok, 1ll, 4u, &b_pos) ||
        !b2_checked_mul_bytes((int64_t)n_tok, (int64_t)Hq, 128u, &b_qo) ||
        !b2_checked_mul_bytes((int64_t)n_tok, (int64_t)Hkv, 128u, &b_ko)) return -1;
    B2Range ins[4] = {{QKV, b_qkv}, {cos_tab, b_cs}, {sin_tab, b_cs}, {pos_ids, b_pos}};
    B2Range outs[3] = {{Q_out, b_qo}, {K_out, b_ko}, {V_out, b_ko}};
    if (b2_outputs_overlap(outs, 3, ins, 4)) return -3;

    cudaStream_t st = reinterpret_cast<cudaStream_t>(stream);
    k_h100_qkv_rope_d64_bf16<<<(unsigned)n_tok, 256, 0, st>>>(
        QKV, cos_tab, sin_tab, pos_ids, Q_out, K_out, V_out, n_tok, Hq, Hkv, max_pos);
    return (cudaGetLastError() == cudaSuccess) ? 0 : -10;
}

int alien_h100_add_rmsnorm_bf16(
    uint16_t *X_inout, const uint16_t *R, const uint16_t *W, uint16_t *Y,
    int M, int D, float eps, void *stream) {

    if (h100_b2_check_sm90a_device() != 0) return -2;
    if (!X_inout || !R || !W || !Y) return -1;
    if (M <= 0 || D <= 0 || (D & 7) != 0 || !isfinite(eps) || eps < 0.0f) return -1;
    if (!h100_is_aligned(X_inout, 16) || !h100_is_aligned(R, 16) || !h100_is_aligned(W, 16) || !h100_is_aligned(Y, 16)) return -3;
    size_t b_md = (size_t)M * (size_t)D * 2u, b_d = (size_t)D * 2u;
    if (b2_ranges_overlap(X_inout, b_md, R, b_md) || b2_ranges_overlap(X_inout, b_md, W, b_d) ||
        b2_ranges_overlap(Y, b_md, W, b_d) || b2_ranges_overlap(Y, b_md, R, b_md)) return -3;
    if (Y != X_inout && b2_ranges_overlap(Y, b_md, X_inout, b_md)) return -3;

    cudaStream_t st = reinterpret_cast<cudaStream_t>(stream);
    k_h100_rmsnorm_bf16<true><<<(unsigned)M, 256, 0, st>>>(X_inout, R, W, Y, M, D, eps);
    return (cudaGetLastError() == cudaSuccess) ? 0 : -10;
}

} /* extern "C" */

#ifdef ALIEN_H100_BATCH2_SANITY_MAIN
#define CK(x) do { int _rc = (x); if (_rc != 0) { fprintf(stderr, "FAIL %s rc=%d\n", #x, _rc); return 1; } } while (0)
#define CKCU(x) do { cudaError_t _e = (x); if (_e != cudaSuccess) { fprintf(stderr, "CUDA FAIL %s: %s\n", #x, cudaGetErrorString(_e)); return 1; } } while (0)

__global__ static void k_b2_fill_bf16(uint16_t *p, int64_t n, float v) {
    int64_t i = (int64_t)blockIdx.x * blockDim.x + threadIdx.x;
    if (i < n) {
        __nv_bfloat16 b = __float2bfloat16_rn(v + 0.001f * (float)(i % 13 - 6));
        uint16_t raw = 0; memcpy(&raw, &b, 2); p[i] = raw;
    }
}

__global__ static void k_b2_fill_u16(uint16_t *p, int64_t n, uint16_t val) {
    int64_t i = (int64_t)blockIdx.x * blockDim.x + threadIdx.x;
    if (i < n) p[i] = val;
}

static int b2_verify_finite_bf16(const uint16_t *d_ptr, int64_t n, const char *tag) {
    __nv_bfloat16 *h = (__nv_bfloat16 *)malloc((size_t)n * sizeof(__nv_bfloat16));
    if (!h) return 1;
    if (cudaMemcpy(h, d_ptr, (size_t)n * sizeof(__nv_bfloat16), cudaMemcpyDeviceToHost) != cudaSuccess) { free(h); return 1; }
    for (int64_t i = 0; i < n; ++i) {
        float v = __bfloat162float(h[i]);
        if (!isfinite(v)) { fprintf(stderr, "NON-FINITE %s[%lld]=%g\n", tag, (long long)i, v); free(h); return 1; }
    }
    free(h);
    return 0;
}

int main(void) {
    /* 1. MoE E=256 (terminal offsets[256] check!) + E=37 K=8 + G>256 hierarchical scan (N=10000 K=8) */
    {
        const int cases[3][4] = {{257, 256, 4, 128}, {257, 37, 8, 128}, {10000, 16, 8, 64}};
        for (int ci = 0; ci < 3; ++ci) {
            int N = cases[ci][0], E = cases[ci][1], K = cases[ci][2], D = cases[ci][3];
            uint16_t *logits, *X, *Xp, *Yo;
            int32_t *tidx, *cnt, *off, *smap;
            float *tw, *wp, *aux;
            void *ws;
            size_t ws_b = alien_h100_moe_workspace_bytes(N, E, K);
            CKCU(cudaMalloc(&logits, (size_t)N * E * 2));
            CKCU(cudaMalloc(&X, (size_t)N * D * 2));
            CKCU(cudaMalloc(&Xp, (size_t)N * K * D * 2));
            CKCU(cudaMalloc(&Yo, (size_t)N * D * 2));
            CKCU(cudaMalloc(&tidx, (size_t)N * K * 4));
            CKCU(cudaMalloc(&tw, (size_t)N * K * 4));
            CKCU(cudaMalloc(&wp, (size_t)N * K * 4));
            CKCU(cudaMalloc(&cnt, (size_t)E * 4));
            CKCU(cudaMalloc(&off, (size_t)(E + 1) * 4));
            CKCU(cudaMalloc(&smap, (size_t)N * K * 4));
            CKCU(cudaMalloc(&aux, 4));
            CKCU(cudaMalloc(&ws, ws_b));
            CKCU(cudaMemset(off, 0xFF, (size_t)(E + 1) * 4)); /* sentinel -1 */
            k_b2_fill_bf16<<<(N * E + 255) / 256, 256>>>(logits, (int64_t)N * E, 0.25f);
            k_b2_fill_bf16<<<(N * D + 255) / 256, 256>>>(X, (int64_t)N * D, 0.5f);
            k_b2_fill_u16<<<(N * D + 255) / 256, 256>>>(Yo, (int64_t)N * D, 0x7FC0u);
            CK(alien_h100_moe_gate_dispatch_bf16(logits, N, E, K, tidx, tw, cnt, off, smap, aux, ws, ws_b, nullptr));
            CK(alien_h100_moe_permute_bf16(X, smap, tw, Xp, wp, N, D, K, nullptr));
            CK(alien_h100_moe_combine_bf16(Xp, smap, tw, Yo, N, D, K, nullptr));
            CKCU(cudaDeviceSynchronize());
            int32_t h_off_end = -1;
            CKCU(cudaMemcpy(&h_off_end, off + E, 4, cudaMemcpyDeviceToHost));
            if (h_off_end != N * K) { fprintf(stderr, "FAIL MoE offsets[%d]=%d != %d\n", E, h_off_end, N * K); return 1; }
            if (b2_verify_finite_bf16(Yo, (int64_t)N * D, "moe_Yo")) return 1;
            cudaFree(logits); cudaFree(X); cudaFree(Xp); cudaFree(Yo);
            cudaFree(tidx); cudaFree(tw); cudaFree(wp); cudaFree(cnt);
            cudaFree(off); cudaFree(smap); cudaFree(aux); cudaFree(ws);
        }
        printf("[PASS] B2-1 MoE Gate+ParallelScan+Permute+Combine (E=256 offsets[256] & E=37 K=8)\n");
    }
    /* 2. Embed Varlen FA (separate D=128 causal & D=64 bidir buffers + invalid cu_seqlens + Pool eps=0 + D64 RoPE) */
    {
        int B = 3, Hq = 4, Hkv = 2, D128 = 128, D64 = 64;
        int h_cu[4] = {0, 17, 90, 160};
        int T = 160;
        uint16_t *Q128, *K128, *V128, *O128, *Q64, *K64, *V64, *O64, *Ypool, *QKV, *Qr, *Kr, *Vr;
        int32_t *cu, *cu_bad, *pos;
        float *ctab, *stab;
        CKCU(cudaMalloc(&Q128, (size_t)T * Hq * D128 * 2));
        CKCU(cudaMalloc(&K128, (size_t)T * Hkv * D128 * 2));
        CKCU(cudaMalloc(&V128, (size_t)T * Hkv * D128 * 2));
        CKCU(cudaMalloc(&O128, (size_t)T * Hq * D128 * 2));
        CKCU(cudaMalloc(&Q64,  (size_t)T * Hq * D64 * 2));
        CKCU(cudaMalloc(&K64,  (size_t)T * Hkv * D64 * 2));
        CKCU(cudaMalloc(&V64,  (size_t)T * Hkv * D64 * 2));
        CKCU(cudaMalloc(&O64,  (size_t)T * Hq * D64 * 2));
        CKCU(cudaMalloc(&Ypool, (size_t)B * D128 * 2));
        CKCU(cudaMalloc(&cu, 16));
        CKCU(cudaMalloc(&cu_bad, 16));
        CKCU(cudaMemcpy(cu, h_cu, 16, cudaMemcpyHostToDevice));
        int h_cu_bad[4] = {0, 17, 90, 200}; /* > T = 160 -> must fail closed without OOB! */
        CKCU(cudaMemcpy(cu_bad, h_cu_bad, 16, cudaMemcpyHostToDevice));
        k_b2_fill_bf16<<<(T * Hq * D128 + 255) / 256, 256>>>(Q128, (int64_t)T * Hq * D128, 0.2f);
        k_b2_fill_bf16<<<(T * Hkv * D128 + 255) / 256, 256>>>(K128, (int64_t)T * Hkv * D128, 0.1f);
        k_b2_fill_bf16<<<(T * Hkv * D128 + 255) / 256, 256>>>(V128, (int64_t)T * Hkv * D128, 0.3f);
        k_b2_fill_u16<<<(T * Hq * D128 + 255) / 256, 256>>>(O128, (int64_t)T * Hq * D128, 0x7FC0u);
        k_b2_fill_bf16<<<(T * Hq * D64 + 255) / 256, 256>>>(Q64, (int64_t)T * Hq * D64, 0.2f);
        k_b2_fill_bf16<<<(T * Hkv * D64 + 255) / 256, 256>>>(K64, (int64_t)T * Hkv * D64, 0.1f);
        k_b2_fill_bf16<<<(T * Hkv * D64 + 255) / 256, 256>>>(V64, (int64_t)T * Hkv * D64, 0.3f);
        k_b2_fill_u16<<<(T * Hq * D64 + 255) / 256, 256>>>(O64, (int64_t)T * Hq * D64, 0x7FC0u);
        CK(alien_h100_embed_varlen_fa_bf16(Q128, K128, V128, cu, O128, B, Hq, Hkv, 128, T, 73, 0, 0, 0, 1.0f / sqrtf(128.0f), 1, nullptr));
        CK(alien_h100_embed_varlen_fa_bf16(Q64, K64, V64, cu, O64, B, Hq, Hkv, 64, T, 73, 0, 0, 0, 1.0f / sqrtf(64.0f), 0, nullptr));
        CK(alien_h100_embed_pool_l2norm_bf16(Q128, cu, Ypool, B, D128, T, 1, 0.0f, nullptr));
        CKCU(cudaDeviceSynchronize());
        if (b2_verify_finite_bf16(O128, (int64_t)T * Hq * D128, "fa_d128")) return 1;
        if (b2_verify_finite_bf16(O64,  (int64_t)T * Hq * D64,  "fa_d64"))  return 1;
        if (b2_verify_finite_bf16(Ypool, (int64_t)B * D128, "pool_l2")) return 1;
        /* Invalid cu_seqlens must NOT touch memory past T under memcheck! */
        CK(alien_h100_embed_varlen_fa_bf16(Q64, K64, V64, cu_bad, O64, B, Hq, Hkv, 64, T, 73, 0, 0, 0, 1.0f / 8.0f, 1, nullptr));
        CK(alien_h100_embed_pool_l2norm_bf16(Q128, cu_bad, Ypool, B, D128, T, 0, 1e-6f, nullptr));
        /* Fused D=64 QKV+RoPE sanitizer check */
        int tot_h = Hq + 2 * Hkv;
        CKCU(cudaMalloc(&QKV, (size_t)T * tot_h * 64 * 2));
        CKCU(cudaMalloc(&Qr, (size_t)T * Hq * 64 * 2));
        CKCU(cudaMalloc(&Kr, (size_t)T * Hkv * 64 * 2));
        CKCU(cudaMalloc(&Vr, (size_t)T * Hkv * 64 * 2));
        CKCU(cudaMalloc(&ctab, (size_t)T * 32 * 4));
        CKCU(cudaMalloc(&stab, (size_t)T * 32 * 4));
        CKCU(cudaMalloc(&pos, (size_t)T * 4));
        k_b2_fill_bf16<<<(T * tot_h * 64 + 255) / 256, 256>>>(QKV, (int64_t)T * tot_h * 64, 0.3f);
        CKCU(cudaMemset(ctab, 0, (size_t)T * 32 * 4));
        CKCU(cudaMemset(stab, 0, (size_t)T * 32 * 4));
        CKCU(cudaMemset(pos, 0, (size_t)T * 4));
        k_b2_fill_u16<<<(T * Hq * 64 + 255) / 256, 256>>>(Qr, (int64_t)T * Hq * 64, 0x7FC0u);
        /* Verify -3 overlap rejection on RoPE, FA, Pool, and extent/stride overflow -1 */
        if (alien_h100_qkv_rope_d64_bf16(QKV, ctab, stab, pos, Qr, Qr, Vr, T, Hq, Hkv, T, nullptr) != -3) return 1;
        if (alien_h100_qkv_rope_d64_bf16(QKV, ctab, stab, pos, Qr, Kr, Vr, 1 << 30, 1 << 27, 1 << 27, T, nullptr) != -1) return 1;
        if (alien_h100_embed_varlen_fa_bf16(Q64, K64, V64, cu, Q64, B, Hq, Hkv, 64, T, 73, 0, 0, 0, 0.125f, 1, nullptr) != -3) return 1;
        if (alien_h100_embed_varlen_fa_bf16(Q64, K64, V64, cu, O64, B, Hq, Hkv, 64, T, 73, INT64_MAX, 0, 0, 0.125f, 1, nullptr) != -1) return 1;
        if (alien_h100_embed_pool_l2norm_bf16(Q128, cu, Q128, B, D128, T, 0, 1e-6f, nullptr) != -3) return 1;
        if (alien_h100_embed_pool_l2norm_bf16(Q128, cu, Ypool, INT32_MAX, 1, 1, 0, 1e-6f, nullptr) != -1) return 1;
        CK(alien_h100_qkv_rope_d64_bf16(QKV, ctab, stab, pos, Qr, Kr, Vr, T, Hq, Hkv, T, nullptr));
        CKCU(cudaDeviceSynchronize());
        if (b2_verify_finite_bf16(Qr, (int64_t)T * Hq * 64, "rope_d64_Q")) return 1;
        cudaFree(Q128); cudaFree(K128); cudaFree(V128); cudaFree(O128);
        cudaFree(Q64); cudaFree(K64); cudaFree(V64); cudaFree(O64);
        cudaFree(Ypool); cudaFree(cu); cudaFree(cu_bad);
        cudaFree(QKV); cudaFree(Qr); cudaFree(Kr); cudaFree(Vr); cudaFree(ctab); cudaFree(stab); cudaFree(pos);
        printf("[PASS] B2-2 Embed Varlen FA (D=128/64 + fail-closed OOB) + Pool L2Norm + Dh=64 RoPE\n");
    }
    /* 3. W4A16 & W8A16 (M=1,2,3,9,35 + ODD N=33 + 2B-only aligned X/Y + K=16/384) + RMSNorm + overlap checks */
    {
        const int ms[5] = {1, 2, 3, 9, 35};
        const int ns[2] = {33, 128};
        for (int ni = 0; ni < 2; ++ni) {
            int N = ns[ni], K4 = 384, K8 = 16; /* odd K128=3 for W4, K=16 edge for W8! */
            uint16_t *X, *Y, *sc, *Wbf, *R, *Wn;
            uint32_t *Wq4; int8_t *Wq8;
            CKCU(cudaMalloc(&X, (size_t)(35 * K4 + 16) * 2));
            CKCU(cudaMalloc(&R, (size_t)(35 * K4 + 16) * 2));
            CKCU(cudaMalloc(&Wn, (size_t)K4 * 2));
            CKCU(cudaMalloc(&Y, (size_t)(35 * K4 + 16) * 2));
            CKCU(cudaMalloc(&Wq4, (size_t)N * (K4 / 8) * 4));
            CKCU(cudaMalloc(&Wq8, (size_t)N * K4));
            CKCU(cudaMalloc(&sc, (size_t)N * (K4 / 128) * 2));
            CKCU(cudaMalloc(&Wbf, (size_t)N * K4 * 2));
            k_b2_fill_bf16<<<(35 * K4 + 271) / 256, 256>>>(X, (int64_t)35 * K4 + 16, 0.4f);
            k_b2_fill_bf16<<<(35 * K4 + 271) / 256, 256>>>(R, (int64_t)35 * K4 + 16, -0.2f);
            k_b2_fill_bf16<<<(K4 + 255) / 256, 256>>>(Wn, K4, 1.0f);
            k_b2_fill_bf16<<<(N * (K4 / 128) + 255) / 256, 256>>>(sc, (int64_t)N * (K4 / 128), 0.05f);
            CKCU(cudaMemset(Wq4, 0x99, (size_t)N * (K4 / 8) * 4));
            CKCU(cudaMemset(Wq8, 7, (size_t)N * K4));
            for (int mi = 0; mi < 5; ++mi) {
                int M = ms[mi];
                /* Deliberately test 2B-only aligned X+1 & Y+1 on odd N=33! */
                uint16_t *Xp = (ni == 0) ? (X + 1) : X;
                uint16_t *Yp = (ni == 0) ? (Y + 1) : Y;
                k_b2_fill_u16<<<(M * N + 255) / 256, 256>>>(Yp, (int64_t)M * N, 0x7FC0u);
                CK(alien_h100_w4a16_gemv_bf16(Xp, Wq4, sc, Yp, M, N, K4, nullptr));
                CKCU(cudaDeviceSynchronize());
                if (b2_verify_finite_bf16(Yp, (int64_t)M * N, "w4a16_Y")) return 1;
                k_b2_fill_u16<<<(M * N + 255) / 256, 256>>>(Yp, (int64_t)M * N, 0x7FC0u);
                CK(alien_h100_w8a16_gemv_bf16(Xp, Wq8, sc, Yp, M, N, K8, nullptr));
                CKCU(cudaDeviceSynchronize());
                if (b2_verify_finite_bf16(Yp, (int64_t)M * N, "w8a16_K16_Y")) return 1;
                k_b2_fill_u16<<<(M * N + 255) / 256, 256>>>(Yp, (int64_t)M * N, 0x7FC0u);
                CK(alien_h100_w8a16_gemv_bf16(Xp, Wq8, sc, Yp, M, N, K4, nullptr));
                CKCU(cudaDeviceSynchronize());
                if (b2_verify_finite_bf16(Yp, (int64_t)M * N, "w8a16_K384_Y")) return 1;
            }
            CK(alien_h100_w4a16_dequant_bf16(Wq4, sc, Wbf, N, K4, nullptr));
            CK(alien_h100_w8a16_dequant_bf16(Wq8, sc, Wbf, N, K4, nullptr));
            CK(alien_h100_rmsnorm_bf16(X, Wn, Y, 9, K4, 0.0f, nullptr));
            CK(alien_h100_add_rmsnorm_bf16(X, R, Wn, Y, 9, K4, 1e-5f, nullptr));
            if (alien_h100_add_rmsnorm_bf16(X, X + 8, Wn, Y, 9, K4, 1e-5f, nullptr) != -3) return 1;
            if (alien_h100_rmsnorm_bf16(X, Wn, Wn, 9, K4, 1e-5f, nullptr) != -3) return 1;
            CKCU(cudaDeviceSynchronize());
            if (b2_verify_finite_bf16(Y, (int64_t)9 * K4, "rmsnorm_Y")) return 1;
            cudaFree(X); cudaFree(R); cudaFree(Wn); cudaFree(Y);
            cudaFree(Wq4); cudaFree(Wq8); cudaFree(sc); cudaFree(Wbf);
        }
        printf("[PASS] B2-3/B2-4 W4A16 & W8A16 (M=1,2,3,9,35; odd N=33 2B-aligned; K=16/384) + RMSNorm\n");
    }
    return 0;
}
#endif
