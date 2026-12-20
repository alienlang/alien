/* AlienVLM Static VRAM Arena Manifest & Create-Time Config Validator (Typed Alien-S C ABI).
 * Closed-form 256-byte aligned slab carving implemented in freestanding Typed Alien-S
 * (`ext/ml/vlm/vlm_arena_leaves.aln`, --strict-unpriv verified), matching Lean 4
 * `VlmArenaProofs.lean` and Pure-Alien `ext/ml/vlm/vlm_planner.aln`. Zero dynamic allocation.
 */
#ifndef ALIEN_VLM_ARENA_MANIFEST_H
#define ALIEN_VLM_ARENA_MANIFEST_H

#include <stddef.h>
#include <stdint.h>

#ifdef __cplusplus
extern "C" {
#endif

#define VLM_ARENA_ABI_VERSION 1u
#define VLM_ALIGN_BYTES       256ULL
#define VLM_TMA_GUARD_ROWS    128ULL
#define VLM_CUBLASLT_WS_BYTES (64ULL * 1024ULL * 1024ULL)
#define VLM_HOST_STAGE_BYTES  (64ULL * 1024ULL * 1024ULL)

#define VLM_QWEN_MAX_MEDIA_CAP   64u
#define VLM_QWEN_MAX_BATCH_CAP   8u
#define VLM_QWEN_MAX_PAGES_CAP   2048u
#define VLM_QWEN_MAX_PREFILL_CAP 8192u
#define VLM_QWEN_MAX_PATCHES_CAP 16384u
#define VLM_QWEN_MAX_VIS_CAP     4096u
#define VLM_QWEN_MAX_GEN_CAP     4096u
#define VLM_QWEN_MAX_ROPE_CAP    32768u
#define VLM_QWEN_MAX_GRID_CAP    512u
#define VLM_SIGLIP_MAX_BATCH_CAP 16u
#define VLM_SIGLIP_PATCHES_IMG   729u

enum VlmModelFamily   { VLM_FAMILY_QWEN25_VL = 0, VLM_FAMILY_SIGLIP = 1 };
enum VlmPrecisionMode { VLM_PREC_BF16 = 0, VLM_PREC_FP8_E4M3 = 1, VLM_PREC_FP8_DUAL = 2 };

typedef struct VlmModelConfig {
    uint32_t struct_size, abi_version, family, precision;
    uint32_t vit_depth, vit_hidden, vit_heads, vit_head_dim, vit_inter, vit_inter_pad;
    uint32_t patch_size, temporal_patch, spatial_merge, window_size;
    uint32_t llm_layers, llm_hidden, llm_inter, llm_heads, llm_kv_heads, llm_head_dim;
    uint32_t vocab_size, tie_word_emb, max_pages, page_size, max_rope_pos, max_grid_side;
    uint32_t max_patches, max_vis, max_prefill, max_batch, max_gen, max_media_items;
    uint32_t vit_mlp_chunk, llm_mlp_chunk, max_input_rgb_bytes, max_horiz_bytes;
    uint32_t max_resized_bytes, min_pixels, max_pixels, reserved0;
} VlmModelConfig;

typedef struct VlmArenaPlan {
    uint64_t off_w_vit, bytes_w_vit, off_w_llm, bytes_w_llm;
    uint64_t off_kv_cache, bytes_kv_cache, off_a_persist, bytes_a_persist;
    uint64_t off_a_work, bytes_a_work, bytes_vit_work, bytes_prefill_work;
    uint64_t bytes_decode_work, bytes_fp8_extra, slab_bytes, workspace_bytes;
    uint64_t total_vram_bytes, host_stage_bytes;
} VlmArenaPlan;

typedef struct {
    uint64_t off_rgb_in, off_rgb_horiz, off_rgb_res, off_patches;
    uint64_t off_x, off_x_norm, off_qkv, off_mlp_full;
    uint64_t off_attn_o, off_mlp_chunk, off_map_kv, off_map_q_out;
    uint64_t mlp_full_cap_bytes, total_work_bytes;
} VlmSiglipWorkLayout;

#if defined(__STDC_VERSION__) && __STDC_VERSION__ >= 201112L
_Static_assert(sizeof(VlmArenaPlan) == 18u * sizeof(uint64_t) && offsetof(VlmArenaPlan, off_a_work) == 64u &&
               offsetof(VlmArenaPlan, total_vram_bytes) == 128u && offsetof(VlmArenaPlan, host_stage_bytes) == 136u, "VlmArenaPlan ABI pin");
_Static_assert(sizeof(VlmModelConfig) == 40u * sizeof(uint32_t) && offsetof(VlmModelConfig, vit_depth) == 16u &&
               offsetof(VlmModelConfig, llm_layers) == 56u && offsetof(VlmModelConfig, max_patches) == 104u &&
               offsetof(VlmModelConfig, reserved0) == 156u, "VlmModelConfig ABI pin");
_Static_assert(sizeof(VlmSiglipWorkLayout) == 14u * sizeof(uint64_t) && offsetof(VlmSiglipWorkLayout, off_x) == 32u &&
               offsetof(VlmSiglipWorkLayout, total_work_bytes) == 104u, "VlmSiglipWorkLayout ABI pin");
#endif

extern int64_t vlm_as_add_u64(int64_t a, int64_t b, uint8_t *out_base, int64_t out_len);
extern int64_t vlm_as_mul_u64(int64_t a, int64_t b, uint8_t *out_base, int64_t out_len);
extern int64_t vlm_as_align256_u64(int64_t n, uint8_t *out_base, int64_t out_len);
extern int64_t vlm_as_validate_config(const uint8_t *c_base, int64_t c_len);
extern int64_t vlm_as_compute_siglip_work_layout(const uint8_t *c_base, int64_t c_len, uint8_t *lo_base, int64_t lo_len);
extern int64_t vlm_as_compute_arena_plan(const uint8_t *c_base, int64_t c_len, uint8_t *slo_base, int64_t slo_len,
                                         uint8_t *p_base, int64_t p_len);
extern int64_t vlm_as_arena_plan_eq(const uint8_t *a_base, int64_t a_len, const uint8_t *b_base, int64_t b_len);
extern int64_t vlm_as_preset_qwen25(int64_t prec, uint8_t *out, int64_t olen);
extern int64_t vlm_as_preset_siglip(uint8_t *out, int64_t olen);

static inline int vlm_add_u64(uint64_t a, uint64_t b, uint64_t *o) {
    return (int)vlm_as_add_u64((int64_t)a, (int64_t)b, (uint8_t *)o, (int64_t)sizeof(*o));
}
static inline int vlm_mul_u64(uint64_t a, uint64_t b, uint64_t *o) {
    return (int)vlm_as_mul_u64((int64_t)a, (int64_t)b, (uint8_t *)o, (int64_t)sizeof(*o));
}
static inline int vlm_align256_u64(uint64_t n, uint64_t *o) {
    return (int)vlm_as_align256_u64((int64_t)n, (uint8_t *)o, (int64_t)sizeof(*o));
}
static inline int vlm_add_aligned(uint64_t *acc, uint64_t raw) {
    uint64_t a = 0ULL, nx = 0ULL;
    if (!vlm_align256_u64(raw, &a) || !vlm_add_u64(*acc, a, &nx)) return 0;
    *acc = nx; return 1;
}
static inline int vlm_mul3_u64(uint64_t a, uint64_t b, uint64_t c, uint64_t *out) {
    uint64_t t = 0ULL;
    return vlm_mul_u64(a, b, &t) && vlm_mul_u64(t, c, out);
}
static inline VlmModelConfig vlm_preset_qwen25_vl_7b(uint32_t prec) {
    VlmModelConfig c; vlm_as_preset_qwen25((int64_t)prec, (uint8_t *)&c, (int64_t)sizeof(c)); return c;
}
static inline VlmModelConfig vlm_preset_siglip_so400m_384(void) {
    VlmModelConfig c; vlm_as_preset_siglip((uint8_t *)&c, (int64_t)sizeof(c)); return c;
}
static inline int vlm_validate_config(const VlmModelConfig *c) {
    if (!c) return 0;
    return (int)vlm_as_validate_config((const uint8_t *)c, (int64_t)sizeof(*c));
}
static inline int vlm_compute_siglip_work_layout(const VlmModelConfig *c, VlmSiglipWorkLayout *lo) {
    if (!c || !lo) return 0;
    return (int)vlm_as_compute_siglip_work_layout((const uint8_t *)c, (int64_t)sizeof(*c), (uint8_t *)lo, (int64_t)sizeof(*lo));
}
static inline int vlm_compute_arena_plan(const VlmModelConfig *c, VlmArenaPlan *p) {
    if (!c || !p) return 0;
    VlmSiglipWorkLayout slo;
    return (int)vlm_as_compute_arena_plan((const uint8_t *)c, (int64_t)sizeof(*c), (uint8_t *)&slo, (int64_t)sizeof(slo),
                                          (uint8_t *)p, (int64_t)sizeof(*p));
}
static inline int vlm_arena_plan_eq(const VlmArenaPlan *a, const VlmArenaPlan *b) {
    if (!a || !b) return 0;
    return (int)vlm_as_arena_plan_eq((const uint8_t *)a, (int64_t)sizeof(*a), (const uint8_t *)b, (int64_t)sizeof(*b));
}

#ifdef __cplusplus
}
#endif
#endif /* ALIEN_VLM_ARENA_MANIFEST_H */
