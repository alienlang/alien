/* Live Pure-C11 Conformance Bridge (Lean 4 == Pure Alien == C11 vlm_arena_manifest.h).
 * Compiled and executed by `make verify-vlm` with `-std=c11 -Wall -Wextra -Werror -pedantic`. */
#include <stdio.h>
#include <stdlib.h>
#include "vlm_arena_manifest.h"

#define EXPECT_EQ(name, got, want) do { \
    uint64_t _g = (uint64_t)(got), _w = (uint64_t)(want); \
    if (_g != _w) { \
        fprintf(stderr, "[FAIL] C11 %s: got=%llu want=%llu\n", (name), \
                (unsigned long long)_g, (unsigned long long)_w); \
        return 1; \
    } \
} while (0)

static uint64_t a256(uint64_t n) {
    uint64_t o = 0;
    if (!vlm_align256_u64(n, &o)) { fprintf(stderr, "[FAIL] align256 overflow\n"); exit(1); }
    return o;
}

int main(void) {
    /* 1. Exact Qwen2.5-VL-7B BF16 / FP8-primary / FP8-dual parity with Lean & Pure Alien */
    VlmModelConfig q0 = vlm_preset_qwen25_vl_7b(VLM_PREC_BF16);
    VlmModelConfig q1 = vlm_preset_qwen25_vl_7b(VLM_PREC_FP8_E4M3);
    VlmModelConfig q2 = vlm_preset_qwen25_vl_7b(VLM_PREC_FP8_DUAL);
    VlmModelConfig sg = vlm_preset_siglip_so400m_384();
    VlmArenaPlan p0, p1, p2, ps;

    EXPECT_EQ("q0_valid", vlm_compute_arena_plan(&q0, &p0), 1);
    EXPECT_EQ("q0_w_vit", p0.bytes_w_vit, 1355603456ULL);
    EXPECT_EQ("q0_w_llm", p0.bytes_w_llm, 15231233024ULL);
    EXPECT_EQ("q0_kv",    p0.bytes_kv_cache, 1879048192ULL);
    EXPECT_EQ("q0_ap",    p0.bytes_a_persist, 46686720ULL);
    EXPECT_EQ("q0_aw",    p0.bytes_a_work, 685703168ULL);
    EXPECT_EQ("q0_slab",  p0.slab_bytes, 19198274560ULL);
    EXPECT_EQ("q0_total", p0.total_vram_bytes, 19265383424ULL);

    EXPECT_EQ("q1_valid", vlm_compute_arena_plan(&q1, &p1), 1);
    EXPECT_EQ("q1_w_vit", p1.bytes_w_vit, 2275346944ULL);
    EXPECT_EQ("q1_w_llm", p1.bytes_w_llm, 0ULL);
    EXPECT_EQ("q1_slab",  p1.slab_bytes, 12105952256ULL);
    EXPECT_EQ("q1_total", p1.total_vram_bytes, 12173061120ULL);

    EXPECT_EQ("q2_valid", vlm_compute_arena_plan(&q2, &p2), 1);
    EXPECT_EQ("q2_slab",  p2.slab_bytes, 26417441792ULL);
    EXPECT_EQ("q2_total", p2.total_vram_bytes, 26484550656ULL);

    EXPECT_EQ("sg_valid", vlm_compute_arena_plan(&sg, &ps), 1);
    EXPECT_EQ("sg_w_vit", ps.bytes_w_vit, 856463104ULL);
    EXPECT_EQ("sg_ap",    ps.bytes_a_persist, 37120ULL);
    EXPECT_EQ("sg_aw",    ps.bytes_a_work, 497906688ULL);
    EXPECT_EQ("sg_slab",  ps.slab_bytes, 1354406912ULL);
    EXPECT_EQ("sg_total", ps.total_vram_bytes, 1421515776ULL);

    /* 2. Production SigLIP unchunked MLP alias verified via shared vlm_compute_siglip_work_layout */
    {
        VlmSiglipWorkLayout lo;
        uint64_t qkv_sz = 0, need_b16 = (uint64_t)sg.max_batch * 729ULL * sg.vit_inter * 2ULL;
        EXPECT_EQ("siglip_layout_ok", vlm_compute_siglip_work_layout(&sg, &lo), 1);
        EXPECT_EQ("siglip_layout_work_eq", lo.total_work_bytes, ps.bytes_a_work);
        EXPECT_EQ("siglip_alias_cap", lo.mlp_full_cap_bytes, 120422400ULL);
        EXPECT_EQ("siglip_alias_fits_b16", need_b16 <= lo.mlp_full_cap_bytes, 1);
        qkv_sz = a256((uint64_t)sg.max_patches * 3ULL * sg.vit_hidden * 2ULL);
        EXPECT_EQ("siglip_alias_disjoint_live",
                  (lo.off_mlp_full >= lo.off_qkv + qkv_sz) &&
                  (lo.off_mlp_full + lo.mlp_full_cap_bytes <= lo.off_attn_o) &&
                  (lo.off_x < lo.off_x_norm) && (lo.off_x_norm < lo.off_qkv), 1);
        /* Verify shared layout == arena plan across B=1, 6, 15 presets too */
        const uint32_t bs[3] = {1u, 6u, 15u};
        for (int bi = 0; bi < 3; ++bi) {
            VlmModelConfig sb = sg;
            sb.max_batch = bs[bi]; sb.max_media_items = bs[bi]; sb.max_patches = bs[bi] * 729u;
            VlmArenaPlan pb; VlmSiglipWorkLayout lob;
            EXPECT_EQ("siglip_b_plan_ok", vlm_compute_arena_plan(&sb, &pb), 1);
            EXPECT_EQ("siglip_b_layout_ok", vlm_compute_siglip_work_layout(&sb, &lob), 1);
            EXPECT_EQ("siglip_b_layout_eq_plan", lob.total_work_bytes, pb.bytes_a_work);
        }
    }

    /* 3. Adversarial negative validator gates (must fail closed) */
    VlmModelConfig bad = q0; bad.vit_depth = 33u;
    EXPECT_EQ("reject_vit_depth_33", vlm_validate_config(&bad), 0);
    bad = q0; bad.llm_layers = 37u;
    EXPECT_EQ("reject_llm_layers_37", vlm_validate_config(&bad), 0);
    bad = q0; bad.vit_inter = bad.vit_inter_pad + 4u;
    EXPECT_EQ("reject_inter_gt_pad", vlm_validate_config(&bad), 0);
    bad = q0; bad.max_input_rgb_bytes = (128u << 20);
    EXPECT_EQ("reject_rgb_gt_64m", vlm_validate_config(&bad), 0);
    bad = q0; bad.llm_head_dim = 64u;
    EXPECT_EQ("reject_head_dim_64", vlm_validate_config(&bad), 0);
    bad = q0; bad.window_size = 56u;
    EXPECT_EQ("reject_window_size_56", vlm_validate_config(&bad), 0);
    bad = q0; bad.window_size = 0u;
    EXPECT_EQ("reject_window_size_0", vlm_validate_config(&bad), 0);
    bad = q0; bad.tie_word_emb = 2u;
    EXPECT_EQ("reject_tie_word_emb_2", vlm_validate_config(&bad), 0);
    {
        VlmModelConfig q3b = q0;
        VlmArenaPlan p3b;
        q3b.llm_layers = 36u; q3b.llm_heads = 16u; q3b.llm_kv_heads = 2u; q3b.llm_hidden = 2048u;
        q3b.llm_inter = 11008u; q3b.vocab_size = 151936u; q3b.tie_word_emb = 1u;
        EXPECT_EQ("accept_qwen3b_tied", vlm_compute_arena_plan(&q3b, &p3b), 1);
    }
    bad = q0; bad.min_pixels = 0u;
    EXPECT_EQ("reject_min_pixels_0", vlm_validate_config(&bad), 0);
    bad = q0; bad.min_pixels = 3136u; bad.max_pixels = 3136u;
    EXPECT_EQ("accept_qwen_eq_pixels", vlm_validate_config(&bad), 1);
    bad = q0; bad.min_pixels = 9999u; bad.max_pixels = 1u;
    EXPECT_EQ("reject_min_gt_max_pixels", vlm_validate_config(&bad), 0);
    bad = sg; bad.min_pixels = 0u;
    EXPECT_EQ("reject_siglip_min_pixels_0", vlm_validate_config(&bad), 0);
    bad = sg; bad.min_pixels = 384u * 384u + 1u; bad.max_pixels = 384u * 384u;
    EXPECT_EQ("reject_siglip_min_gt_max", vlm_validate_config(&bad), 0);
    bad = q0; bad.precision = 3u;
    EXPECT_EQ("reject_prec_3", vlm_validate_config(&bad), 0);
    {
        uint64_t o = 0ULL;
        EXPECT_EQ("align256_max_ok", vlm_align256_u64(UINT64_MAX - 255ULL, &o) == 1 && o == UINT64_MAX - 255ULL, 1);
        EXPECT_EQ("align256_max_ovf", vlm_align256_u64(UINT64_MAX - 254ULL, &o), 0);
        EXPECT_EQ("add_u64_ovf", vlm_add_u64(UINT64_MAX, 1ULL, &o), 0);
        EXPECT_EQ("mul_u64_ovf", vlm_mul_u64(1ULL << 33, 1ULL << 32, &o), 0);
        EXPECT_EQ("plan_eq_null", vlm_arena_plan_eq(&p0, NULL) == 0 && vlm_arena_plan_eq(NULL, &p0) == 0, 1);
    }

    printf("[OK] AlienVLM live C11 conformance: 56/56 checks PASSED (vlm_arena_manifest.h == Lean 4 == Pure Alien)\n");
    return 0;
}
