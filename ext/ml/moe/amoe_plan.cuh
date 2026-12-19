/* AlienMoE -- Overflow-checked config/weight/span validator, exact 256B-aligned
 * workspace ledger, TMA descriptor legality checker, and graph-safe host selectors.
 */
#ifndef AMOE_PLAN_CUH
#define AMOE_PLAN_CUH

#include "alien_moe_cuda.h"
#include <math.h>
#include <stddef.h>
#include <stdint.h>

#define AMOE_ALIGN_BYTES 256ull
#define AMOE_MAX_TM 64
#define AMOE_MIN_TM 16
#define AMOE_MAX_SPLIT_K 16

struct AmoeSpan {
    uintptr_t base;
    size_t    bytes;
};

struct AmoeWorkspacePlan {
    size_t total_bytes;
    size_t main_end_bytes;
    size_t shared_begin_bytes;
    size_t shared_end_bytes;

    size_t off_x_perm, sz_x_perm;
    size_t off_x_fp8_tok, sz_x_fp8_tok;
    size_t off_inter, sz_inter;
    size_t off_inter_fp8, sz_inter_fp8;
    size_t off_y_perm, sz_y_perm;
    size_t off_split_k, sz_split_k;

    size_t off_topk_idx, off_topk_w;
    size_t off_chunk_hist, off_chunk_base, off_scan_blk_sums, off_chunk_fault;
    size_t off_counts, off_offsets, off_padded_offsets, off_tile_offsets;
    size_t off_tile_map, off_slot_map, off_padded_slot_map, off_inv_padded_tok, off_slot_exp;
    size_t off_aux_part_p, off_fault_flag;

    size_t off_s_x, sz_s_x;
    size_t off_s_x_tok, sz_s_x_tok;
    size_t off_s_inter, sz_s_inter;

    size_t off_shared_out, sz_shared_out;
    size_t off_shared_inter, sz_shared_inter;
    size_t off_shared_inter_fp8, sz_shared_inter_fp8;
    size_t off_shared_x_fp8, sz_shared_x_fp8;
    size_t off_shared_s_x, sz_shared_s_x;
    size_t off_shared_s_inter, sz_shared_s_inter;

    int32_t max_padded_rows;
    int32_t chunk_tokens;
    int32_t max_chunks;
    int32_t max_scan_blocks;
    int32_t max_tiles;
};

static inline int amoe_add_u64_checked(uint64_t a, uint64_t b, uint64_t *out) {
    if (a > UINT64_MAX - b) return 0;
    *out = a + b;
    return 1;
}

static inline int amoe_mul_u64_checked(uint64_t a, uint64_t b, uint64_t *out) {
    if (a != 0 && b > UINT64_MAX / a) return 0;
    *out = a * b;
    return 1;
}

static inline int amoe_a256_checked(uint64_t x, size_t *out) {
    if (x == 0) {
        *out = 0;
        return 1;
    }
    uint64_t tmp = 0;
    if (!amoe_add_u64_checked(x, AMOE_ALIGN_BYTES - 1ull, &tmp)) return 0;
    tmp &= ~(AMOE_ALIGN_BYTES - 1ull);
    if (tmp > (uint64_t)SIZE_MAX) return 0;
    *out = (size_t)tmp;
    return 1;
}

static inline int amoe_bump(size_t *cursor, uint64_t raw_bytes, size_t *out_off, size_t *out_sz) {
    size_t aligned = 0;
    if (!amoe_a256_checked(raw_bytes, &aligned)) return 0;
    if (aligned == 0) {
        if (out_off) *out_off = *cursor;
        if (out_sz) *out_sz = 0;
        return 1;
    }
    if (*cursor > SIZE_MAX - aligned) return 0;
    if (out_off) *out_off = *cursor;
    if (out_sz) *out_sz = aligned;
    *cursor += aligned;
    return 1;
}

static inline int32_t amoe_validate_w4_dims(int32_t E, int32_t N, int32_t K) {
    if (E < 1 || E > 512) return AMOE_ERR_INVALID_ARG;
    if (N < 1 || N > 131072) return AMOE_ERR_INVALID_ARG;
    if (K < 128 || K > 65536 || (K % 128) != 0) return AMOE_ERR_INVALID_ARG;
    return AMOE_OK;
}

static inline int32_t amoe_validate_config(const AlienMoeConfig *c) {
    if (!c) return AMOE_ERR_INVALID_ARG;
    if (c->struct_size != (uint32_t)sizeof(AlienMoeConfig)) return AMOE_ERR_INVALID_ARG;
    if (c->abi_version != ALIEN_MOE_ABI_VERSION) return AMOE_ERR_INVALID_ARG;
    if (c->device_id < 0) return AMOE_ERR_INVALID_ARG;
    if (c->max_tokens < 1 || c->max_tokens > 16384) return AMOE_ERR_INVALID_ARG;
    if (c->num_experts < 1 || c->num_experts > 512) return AMOE_ERR_INVALID_ARG;
    if (c->top_k < 1 || c->top_k > 16 || c->top_k > c->num_experts) return AMOE_ERR_INVALID_ARG;
    if (c->hidden_dim < 128 || c->hidden_dim > 16384 || (c->hidden_dim % 128) != 0)
        return AMOE_ERR_INVALID_ARG;
    if (c->dispatch_only != 0 && c->dispatch_only != 1) return AMOE_ERR_INVALID_ARG;
    if (c->dispatch_only == 0) {
        if (c->moe_inter_dim < 128 || c->moe_inter_dim > 16384 || (c->moe_inter_dim % 128) != 0)
            return AMOE_ERR_INVALID_ARG;
        if (c->shared_inter_dim != 0 &&
            (c->shared_inter_dim < 128 || c->shared_inter_dim > 16384 || (c->shared_inter_dim % 128) != 0))
            return AMOE_ERR_INVALID_ARG;
    } else {
        if (c->moe_inter_dim != 0 &&
            (c->moe_inter_dim < 128 || c->moe_inter_dim > 16384 || (c->moe_inter_dim % 128) != 0))
            return AMOE_ERR_INVALID_ARG;
        if (c->shared_inter_dim != 0 &&
            (c->shared_inter_dim < 128 || c->shared_inter_dim > 16384 || (c->shared_inter_dim % 128) != 0))
            return AMOE_ERR_INVALID_ARG;
    }
    if (c->dtype < AMOE_DTYPE_BF16 || c->dtype > AMOE_DTYPE_W4A16) return AMOE_ERR_INVALID_ARG;
    if (c->router_mode != AMOE_ROUTER_SOFTMAX && c->router_mode != AMOE_ROUTER_SIGMOID_GROUP)
        return AMOE_ERR_INVALID_ARG;
    if (c->dtype == AMOE_DTYPE_FP8_E4M3 || c->dtype == AMOE_DTYPE_FP8_W8A16) {
        if (c->fp8_scale_mode != AMOE_FP8_SCALE_PER_CHANNEL &&
            c->fp8_scale_mode != AMOE_FP8_SCALE_BLOCK_128)
            return AMOE_ERR_INVALID_ARG;
    } else {
        if (c->fp8_scale_mode != 0) return AMOE_ERR_INVALID_ARG;
    }
    if (c->renorm != 0 && c->renorm != 1) return AMOE_ERR_INVALID_ARG;
    if (c->router_mode == AMOE_ROUTER_SOFTMAX) {
        if (c->n_group != 0 || c->topk_group != 0) return AMOE_ERR_INVALID_ARG;
    } else {
        int ungrouped = (c->n_group == 0 && c->topk_group == 0) ||
                        (c->n_group == 1 && c->topk_group == 1);
        if (!ungrouped) {
            if (c->n_group < 2 || c->n_group > 16) return AMOE_ERR_INVALID_ARG;
            if ((c->num_experts % c->n_group) != 0) return AMOE_ERR_INVALID_ARG;
            int32_t gsz = c->num_experts / c->n_group;
            if (gsz < 2) return AMOE_ERR_INVALID_ARG;
            if (c->topk_group < 1 || c->topk_group > c->n_group) return AMOE_ERR_INVALID_ARG;
            if ((int64_t)c->topk_group * (int64_t)gsz < (int64_t)c->top_k) return AMOE_ERR_INVALID_ARG;
        }
    }
    if (!isfinite(c->routed_scaling_factor)) return AMOE_ERR_INVALID_ARG;
    if (!isfinite(c->norm_eps) || c->norm_eps <= 0.0f) return AMOE_ERR_INVALID_ARG;
    return AMOE_OK;
}

static inline int32_t amoe_plan_workspace(const AlienMoeConfig *c, AmoeWorkspacePlan *p) {
    int32_t st = amoe_validate_config(c);
    if (st != AMOE_OK) return st;
    if (!p) return AMOE_ERR_INVALID_ARG;

    uint64_t Bmax = (uint64_t)c->max_tokens;
    uint64_t E = (uint64_t)c->num_experts;
    uint64_t K = (uint64_t)c->top_k;
    uint64_t D = (uint64_t)c->hidden_dim;
    uint64_t I = (uint64_t)c->moe_inter_dim;
    uint64_t Is = (uint64_t)c->shared_inter_dim;
    uint64_t M = Bmax * K;
    uint64_t Bdec = (Bmax < 32ull) ? Bmax : 32ull;
    uint64_t Mdec = Bdec * K;
    uint64_t P = M + E * 63ull;
    uint64_t CT = 512ull / K;
    uint64_t C = (Bmax + CT - 1ull) / CT;
    uint64_t Cblk = (C + 63ull) / 64ull;
    uint64_t max_tiles = (M / 16ull) + E;
    uint64_t aux_blks = (Bmax + 31ull) / 32ull;

    int is_w8a8 = (c->dtype == AMOE_DTYPE_FP8_E4M3);
    int is_blk128 = is_w8a8 && (c->fp8_scale_mode == AMOE_FP8_SCALE_BLOCK_128);
    int need_gemm = (c->dispatch_only == 0);

    size_t cur = 0;
    *p = AmoeWorkspacePlan{};
    p->max_padded_rows = (int32_t)P;
    p->chunk_tokens = (int32_t)CT;
    p->max_chunks = (int32_t)C;
    p->max_scan_blocks = (int32_t)Cblk;
    p->max_tiles = (int32_t)max_tiles;

    uint64_t x_perm_b = (need_gemm && Bmax > 32ull) ? (P * D * (is_w8a8 ? 1ull : 2ull)) : 0ull;
    uint64_t x_fp8_tok_b = (need_gemm && is_w8a8) ? (Bdec * D) : 0ull;
    uint64_t inter_b = (need_gemm && !is_blk128) ? (P * I * 2ull) : 0ull;
    uint64_t inter_fp8_b = (need_gemm && is_w8a8) ? (P * I) : 0ull;
    uint64_t y_perm_b = need_gemm ? (M * D * 2ull) : 0ull;
    uint64_t sk_dim = (2ull * I > D) ? (2ull * I) : D;
    uint64_t sk_b = need_gemm ? (16ull * Mdec * sk_dim * 4ull) : 0ull;

    if (!amoe_bump(&cur, x_perm_b, &p->off_x_perm, &p->sz_x_perm)) return AMOE_ERR_OOM;
    if (!amoe_bump(&cur, x_fp8_tok_b, &p->off_x_fp8_tok, &p->sz_x_fp8_tok)) return AMOE_ERR_OOM;
    if (!amoe_bump(&cur, inter_b, &p->off_inter, &p->sz_inter)) return AMOE_ERR_OOM;
    if (!amoe_bump(&cur, inter_fp8_b, &p->off_inter_fp8, &p->sz_inter_fp8)) return AMOE_ERR_OOM;
    if (!amoe_bump(&cur, y_perm_b, &p->off_y_perm, &p->sz_y_perm)) return AMOE_ERR_OOM;
    if (!amoe_bump(&cur, sk_b, &p->off_split_k, &p->sz_split_k)) return AMOE_ERR_OOM;

    if (!amoe_bump(&cur, M * 4ull, &p->off_topk_idx, nullptr)) return AMOE_ERR_OOM;
    if (!amoe_bump(&cur, M * 4ull, &p->off_topk_w, nullptr)) return AMOE_ERR_OOM;
    if (!amoe_bump(&cur, C * E * 2ull, &p->off_chunk_hist, nullptr)) return AMOE_ERR_OOM;
    if (!amoe_bump(&cur, C * E * 4ull, &p->off_chunk_base, nullptr)) return AMOE_ERR_OOM;
    if (!amoe_bump(&cur, Cblk * E * 4ull, &p->off_scan_blk_sums, nullptr)) return AMOE_ERR_OOM;
    if (!amoe_bump(&cur, C * 4ull, &p->off_chunk_fault, nullptr)) return AMOE_ERR_OOM;
    if (!amoe_bump(&cur, E * 4ull, &p->off_counts, nullptr)) return AMOE_ERR_OOM;
    if (!amoe_bump(&cur, (E + 1ull) * 4ull, &p->off_offsets, nullptr)) return AMOE_ERR_OOM;
    if (!amoe_bump(&cur, (E + 1ull) * 4ull, &p->off_padded_offsets, nullptr)) return AMOE_ERR_OOM;
    if (!amoe_bump(&cur, (E + 1ull) * 4ull, &p->off_tile_offsets, nullptr)) return AMOE_ERR_OOM;
    if (!amoe_bump(&cur, max_tiles * 8ull, &p->off_tile_map, nullptr)) return AMOE_ERR_OOM;
    if (!amoe_bump(&cur, M * 4ull, &p->off_slot_map, nullptr)) return AMOE_ERR_OOM;
    if (!amoe_bump(&cur, M * 4ull, &p->off_padded_slot_map, nullptr)) return AMOE_ERR_OOM;
    if (!amoe_bump(&cur, P * 4ull, &p->off_inv_padded_tok, nullptr)) return AMOE_ERR_OOM;
    if (!amoe_bump(&cur, M * 4ull, &p->off_slot_exp, nullptr)) return AMOE_ERR_OOM;
    if (!amoe_bump(&cur, aux_blks * E * 8ull, &p->off_aux_part_p, nullptr)) return AMOE_ERR_OOM;
    if (!amoe_bump(&cur, 4ull, &p->off_fault_flag, nullptr)) return AMOE_ERR_OOM;

    uint64_t sx_cols = is_blk128 ? (D / 128ull) : 1ull;
    uint64_t si_cols = is_blk128 ? (I / 128ull) : 1ull;
    uint64_t sx_b = (need_gemm && is_w8a8 && Bmax > 32ull) ? (P * sx_cols * 4ull) : 0ull;
    uint64_t sxt_b = (need_gemm && is_w8a8) ? (Bdec * sx_cols * 4ull) : 0ull;
    uint64_t si_b = (need_gemm && is_w8a8) ? (P * si_cols * 4ull) : 0ull;

    if (!amoe_bump(&cur, sx_b, &p->off_s_x, &p->sz_s_x)) return AMOE_ERR_OOM;
    if (!amoe_bump(&cur, sxt_b, &p->off_s_x_tok, &p->sz_s_x_tok)) return AMOE_ERR_OOM;
    if (!amoe_bump(&cur, si_b, &p->off_s_inter, &p->sz_s_inter)) return AMOE_ERR_OOM;
    p->main_end_bytes = cur;
    p->shared_begin_bytes = cur;

    if (need_gemm && Is > 0ull) {
        uint64_t s_out_b = Bmax * D * 2ull;
        uint64_t s_inter_b = is_blk128 ? 0ull : (Bmax * Is * 2ull);
        uint64_t s_inter_fp8_b = is_w8a8 ? (Bmax * Is) : 0ull;
        uint64_t s_xfp8_b = is_w8a8 ? (Bmax * D) : 0ull;
        uint64_t s_sx_b = is_w8a8 ? (Bmax * sx_cols * 4ull) : 0ull;
        uint64_t s_si_cols = is_blk128 ? (Is / 128ull) : 1ull;
        uint64_t s_si_b = is_w8a8 ? (Bmax * s_si_cols * 4ull) : 0ull;

        if (!amoe_bump(&cur, s_out_b, &p->off_shared_out, &p->sz_shared_out)) return AMOE_ERR_OOM;
        if (!amoe_bump(&cur, s_inter_b, &p->off_shared_inter, &p->sz_shared_inter)) return AMOE_ERR_OOM;
        if (!amoe_bump(&cur, s_inter_fp8_b, &p->off_shared_inter_fp8, &p->sz_shared_inter_fp8)) return AMOE_ERR_OOM;
        if (!amoe_bump(&cur, s_xfp8_b, &p->off_shared_x_fp8, &p->sz_shared_x_fp8)) return AMOE_ERR_OOM;
        if (!amoe_bump(&cur, s_sx_b, &p->off_shared_s_x, &p->sz_shared_s_x)) return AMOE_ERR_OOM;
        if (!amoe_bump(&cur, s_si_b, &p->off_shared_s_inter, &p->sz_shared_s_inter)) return AMOE_ERR_OOM;
    }
    p->shared_end_bytes = cur;
    p->total_bytes = cur;
    return AMOE_OK;
}

static inline int32_t amoe_select_tm(int32_t B, int32_t K, int32_t E, int is_sm90, int32_t dtype = 0) {
    if (B <= 32) return 16;
    uint64_t M = (uint64_t)B * (uint64_t)K;
    uint64_t thresh = 16ull * (uint64_t)E;
    (void)is_sm90; (void)dtype;
    return (M < thresh) ? 16 : 64;
}

static inline int32_t amoe_select_split_k(int32_t B, int32_t K, int32_t E,
                                          int32_t N, int32_t BN, int32_t K_dim, int32_t num_sms) {
    if (B > 32) return 1;
    int32_t num_k_groups = K_dim / 128;
    int32_t est_tiles = (B * K < E) ? (B * K) : E;
    if (est_tiles < 1) est_tiles = 1;
    int32_t n_tiles = (N + BN - 1) / BN;
    if (n_tiles < 1) n_tiles = 1;
    int32_t denom = est_tiles * n_tiles;
    int32_t sk = num_sms / denom;
    int32_t cap = (num_k_groups < AMOE_MAX_SPLIT_K) ? num_k_groups : AMOE_MAX_SPLIT_K;
    if (sk < 1) sk = 1;
    if (sk > cap) sk = cap;
    return sk;
}

static inline int amoe_span_valid(const void *ptr, size_t bytes, size_t req_bytes,
                                  size_t align, AmoeSpan *out) {
    if (req_bytes == 0 && bytes == 0) {
        if (out) { out->base = 0; out->bytes = 0; }
        return 1;
    }
    if (!ptr || bytes < req_bytes) return 0;
    uintptr_t p = (uintptr_t)ptr;
    if (align > 1 && (p % align) != 0) return -1;
    if (p > UINTPTR_MAX - bytes) return 0;
    if (out) { out->base = p; out->bytes = bytes; }
    return 1;
}

static inline int amoe_spans_overlap(AmoeSpan a, AmoeSpan b) {
    if (a.bytes == 0 || b.bytes == 0) return 0;
    uintptr_t ae = a.base + a.bytes;
    uintptr_t be = b.base + b.bytes;
    return (a.base < be) && (b.base < ae);
}

static inline int amoe_tma_desc_legal(uintptr_t addr, int rank,
                                      const uint64_t *gdim, const uint64_t *gstride,
                                      const uint32_t *bdim, uint32_t elem_bytes,
                                      int swizzle_128b) {
    if ((addr & 15ull) != 0) return 0;
    for (int i = 0; i < rank; ++i) {
        if (gdim[i] < 1ull || gdim[i] > 0xFFFFFFFFull) return 0;
        if (bdim[i] < 1u || bdim[i] > 256u) return 0;
    }
    if (swizzle_128b && (bdim[0] * elem_bytes != 128u)) return 0;
    for (int i = 0; i < rank - 1; ++i) {
        if (gstride[i] == 0ull || (gstride[i] & 15ull) != 0ull) return 0;
        if (gstride[i] >= (1ull << 40)) return 0;
    }
    return 1;
}

#endif /* AMOE_PLAN_CUH */
