/* AlienVLM Static VRAM Arena Manifest & Create-Time Config Validator (Pure C11).
 * Closed-form 256-byte aligned slab carving matching Lean 4 `VlmArenaProofs.lean`
 * and Pure-Alien `ext/ml/vlm/vlm_planner.aln`. Zero dynamic allocation.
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

#if defined(__STDC_VERSION__) && __STDC_VERSION__ >= 201112L
_Static_assert(sizeof(VlmArenaPlan) == 18u * sizeof(uint64_t), "VlmArenaPlan zero padding");
_Static_assert(sizeof(VlmModelConfig) == 40u * sizeof(uint32_t), "VlmModelConfig zero padding");
#endif

static inline int vlm_add_u64(uint64_t a, uint64_t b, uint64_t *o) {
    if (a > UINT64_MAX - b) return 0;
    *o = a + b;
    return 1;
}
static inline int vlm_mul_u64(uint64_t a, uint64_t b, uint64_t *o) {
    if (a != 0ULL && b > UINT64_MAX / a) return 0;
    *o = a * b;
    return 1;
}
static inline int vlm_align256_u64(uint64_t n, uint64_t *o) {
    uint64_t t = 0ULL;
    if (!vlm_add_u64(n, 255ULL, &t)) return 0;
    *o = (t / 256ULL) * 256ULL;
    return 1;
}
static inline int vlm_add_aligned(uint64_t *acc, uint64_t raw) {
    uint64_t a = 0ULL, nx = 0ULL;
    if (!vlm_align256_u64(raw, &a) || !vlm_add_u64(*acc, a, &nx)) return 0;
    *acc = nx;
    return 1;
}

static inline VlmModelConfig vlm_preset_qwen25_vl_7b(uint32_t prec) {
    VlmModelConfig c = {
        (uint32_t)sizeof(VlmModelConfig), VLM_ARENA_ABI_VERSION, VLM_FAMILY_QWEN25_VL, prec,
        32u, 1280u, 16u, 80u, 3420u, 3424u, 14u, 2u, 2u, 112u,
        28u, 3584u, 18944u, 28u, 4u, 128u, 152064u, 0u, 2048u, 16u, 32768u, 512u,
        16384u, 4096u, 8192u, 8u, 4096u, 64u, 4096u, 2048u,
        64u * 1024u * 1024u, 24u * 1024u * 1024u, 20u * 1024u * 1024u,
        3136u, 12845056u, 0u
    };
    return c;
}

static inline VlmModelConfig vlm_preset_siglip_so400m_384(void) {
    VlmModelConfig c = {
        (uint32_t)sizeof(VlmModelConfig), VLM_ARENA_ABI_VERSION, VLM_FAMILY_SIGLIP, VLM_PREC_BF16,
        27u, 1152u, 16u, 72u, 4304u, 4304u, 14u, 1u, 1u, 384u,
        0u, 0u, 0u, 0u, 0u, 0u, 0u, 0u, 0u, 0u, 0u, 27u,
        16u * 729u, 16u, 0u, 16u, 0u, 16u, 4096u, 0u,
        64u * 1024u * 1024u, 24u * 1024u * 1024u, 20u * 1024u * 1024u,
        384u * 384u, 384u * 384u, 0u
    };
    return c;
}

static inline int vlm_validate_config(const VlmModelConfig *c) {
    if (!c || c->struct_size != (uint32_t)sizeof(VlmModelConfig)) return 0;
    if (c->abi_version != VLM_ARENA_ABI_VERSION || c->reserved0 != 0u || c->precision > VLM_PREC_FP8_DUAL) return 0;
    if (!c->max_input_rgb_bytes || c->max_input_rgb_bytes > VLM_HOST_STAGE_BYTES) return 0;
    if (!c->max_horiz_bytes || c->max_horiz_bytes > VLM_HOST_STAGE_BYTES) return 0;
    if (!c->max_resized_bytes || c->max_resized_bytes > VLM_HOST_STAGE_BYTES) return 0;
    if (c->family == VLM_FAMILY_QWEN25_VL) {
        if (!c->vit_depth || c->vit_depth > 32u || !c->llm_layers || c->llm_layers > 36u) return 0;
        if (c->vit_hidden != 1280u || c->vit_heads != 16u || c->vit_head_dim != 80u) return 0;
        if (c->patch_size != 14u || c->spatial_merge != 2u || c->temporal_patch != 2u || c->window_size != 112u) return 0;
        if (c->vit_inter < 8u || c->vit_inter > c->vit_inter_pad || (c->vit_inter_pad & 7u) != 0u || c->vit_inter_pad > 16384u) return 0;
        if (c->llm_head_dim != 128u || !c->llm_kv_heads || c->llm_kv_heads > 16u) return 0;
        if (!c->llm_heads || c->llm_heads > 64u || (c->llm_heads % c->llm_kv_heads) != 0u) return 0;
        if ((c->llm_heads / c->llm_kv_heads) > 8u) return 0;
        if (c->llm_hidden != c->llm_heads * 128u) return 0;
        if (c->llm_inter < 8u || (c->llm_inter & 7u) != 0u || c->llm_inter > 65536u) return 0;
        if (c->vocab_size < 16u || (c->vocab_size & 7u) != 0u || c->vocab_size > 262136u || c->tie_word_emb > 1u) return 0;
        if (c->page_size != 16u || !c->max_pages || c->max_pages > VLM_QWEN_MAX_PAGES_CAP) return 0;
        if (!c->max_batch || c->max_batch > VLM_QWEN_MAX_BATCH_CAP) return 0;
        if (!c->max_media_items || c->max_media_items > VLM_QWEN_MAX_MEDIA_CAP) return 0;
        if (!c->max_patches || c->max_patches > VLM_QWEN_MAX_PATCHES_CAP || (c->max_patches % 4u)) return 0;
        if (c->max_vis != c->max_patches / 4u || c->max_vis > VLM_QWEN_MAX_VIS_CAP) return 0;
        if (!c->max_prefill || c->max_prefill > VLM_QWEN_MAX_PREFILL_CAP) return 0;
        if (!c->max_gen || c->max_gen > VLM_QWEN_MAX_GEN_CAP) return 0;
        if (!c->max_rope_pos || c->max_rope_pos > VLM_QWEN_MAX_ROPE_CAP) return 0;
        if (!c->max_grid_side || c->max_grid_side > VLM_QWEN_MAX_GRID_CAP) return 0;
        if (!c->min_pixels || c->max_pixels < c->min_pixels) return 0;
        return (c->vit_mlp_chunk == 4096u && c->llm_mlp_chunk == 2048u);
    }
    if (c->family == VLM_FAMILY_SIGLIP) {
        return c->precision == VLM_PREC_BF16 && c->vit_depth == 27u && c->vit_hidden == 1152u &&
               c->vit_heads == 16u && c->vit_head_dim == 72u && c->patch_size == 14u &&
               c->vit_inter == 4304u && c->vit_inter_pad == 4304u && c->max_pages == 0u &&
               c->max_batch >= 1u && c->max_batch <= VLM_SIGLIP_MAX_BATCH_CAP &&
               c->max_media_items >= 1u && c->max_media_items <= c->max_batch &&
               c->max_patches == c->max_batch * VLM_SIGLIP_PATCHES_IMG &&
               c->min_pixels >= 1u && c->max_pixels >= c->min_pixels &&
               c->max_horiz_bytes >= 3u * 384u && c->max_resized_bytes >= 3u * 384u * 384u * c->max_batch;
    }
    return 0;
}

static inline int vlm_mul3_u64(uint64_t a, uint64_t b, uint64_t c, uint64_t *out) {
    uint64_t t = 0ULL;
    return vlm_mul_u64(a, b, &t) && vlm_mul_u64(t, c, out);
}

typedef struct {
    uint64_t off_rgb_in, off_rgb_horiz, off_rgb_res, off_patches;
    uint64_t off_x, off_x_norm, off_qkv, off_mlp_full;
    uint64_t off_attn_o, off_mlp_chunk, off_map_kv, off_map_q_out;
    uint64_t mlp_full_cap_bytes, total_work_bytes;
} VlmSiglipWorkLayout;

/* Single source of truth for SigLIP scratch layout (shared by arena plan, runtime, & Gate P). */
static inline int vlm_compute_siglip_work_layout(const VlmModelConfig *c, VlmSiglipWorkLayout *lo) {
    if (!c || !lo || c->family != VLM_FAMILY_SIGLIP || !vlm_validate_config(c)) return 0;
    uint64_t H = c->vit_hidden, I = c->vit_inter, N = c->max_patches, Hp = 1280ULL, cur = 0ULL;
    lo->off_rgb_in = cur;    if (!vlm_add_aligned(&cur, c->max_input_rgb_bytes)) return 0;
    lo->off_rgb_horiz = cur; if (!vlm_add_aligned(&cur, c->max_horiz_bytes)) return 0;
    lo->off_rgb_res = cur;   if (!vlm_add_aligned(&cur, c->max_resized_bytes)) return 0;
    lo->off_patches = cur;   if (!vlm_add_aligned(&cur, N * 592ULL * 2ULL)) return 0;
    lo->off_x = cur;         if (!vlm_add_aligned(&cur, N * H * 2ULL)) return 0;
    lo->off_x_norm = cur;    if (!vlm_add_aligned(&cur, N * H * 2ULL)) return 0;
    lo->off_qkv = cur;       if (!vlm_add_aligned(&cur, N * 3ULL * H * 2ULL)) return 0;
    lo->off_mlp_full = cur;
    if (!vlm_add_aligned(&cur, 3ULL * (N + VLM_TMA_GUARD_ROWS) * Hp * 2ULL)) return 0;
    if (!vlm_add_aligned(&cur, N * Hp * 2ULL)) return 0;
    lo->mlp_full_cap_bytes = cur - lo->off_mlp_full;
    lo->off_attn_o = cur;    if (!vlm_add_aligned(&cur, N * H * 2ULL)) return 0;
    lo->off_mlp_chunk = cur; if (!vlm_add_aligned(&cur, 4096ULL * I * 2ULL)) return 0;
    lo->off_map_kv = cur;    if (!vlm_add_aligned(&cur, 2ULL * N * H * 2ULL)) return 0;
    lo->off_map_q_out = cur; if (!vlm_add_aligned(&cur, (uint64_t)c->max_batch * (Hp + I) * 2ULL)) return 0;
    lo->total_work_bytes = cur;
    return 1;
}

static inline int vlm_compute_arena_plan(const VlmModelConfig *c, VlmArenaPlan *p) {
    if (!vlm_validate_config(c) || !p) return 0;
    uint64_t w_vit = 0ULL, w_llm = 0ULL, kv = 0ULL, a_p = 0ULL;
    uint64_t vit_w = 0ULL, pre_w = 0ULL, dec_w = 0ULL, fp8_ex = 0ULL;
    if (c->family == VLM_FAMILY_QWEN25_VL) {
        uint64_t Hv = c->vit_hidden, Iv = c->vit_inter_pad, Hl = c->llm_hidden, Il = c->llm_inter;
        uint64_t Kvl = (uint64_t)c->llm_kv_heads * (uint64_t)c->llm_head_dim, Hm = 4ULL * Hv;
        uint64_t Np = c->max_patches, Mv = c->max_vis, Sp = c->max_prefill, Bm = c->max_batch, V = c->vocab_size;
        uint64_t vb = 0ULL, lb = 0ULL, t = 0ULL;
        const uint64_t vb_arr[] = { Hv*2, 3*Hv*Hv*2, 3*Hv*2, Hv*Hv*2, Hv*2, Hv*2, 2*Iv*Hv*2, 2*Iv*2, Hv*Iv*2, Hv*2 };
        const uint64_t lb_arr[] = { Hl*2, (Hl+2*Kvl)*Hl*2, (Hl+2*Kvl)*2, Hl*Hl*2, Hl*2, 2*Il*Hl*2, Hl*Il*2 };
        for (size_t i = 0; i < 10; ++i) if (!vlm_add_aligned(&vb, vb_arr[i])) return 0;
        for (size_t i = 0; i < 7;  ++i) if (!vlm_add_aligned(&lb, lb_arr[i])) return 0;
        const uint64_t wv_top[] = { Hv*1176*2, Hv*592*2, Hv*2, Hm*Hm*2, Hm*2, Hl*Hm*2, Hl*2 };
        for (size_t i = 0; i < 7; ++i) if (!vlm_add_aligned(&w_vit, wv_top[i])) return 0;
        if (!vlm_mul_u64((uint64_t)c->vit_depth, vb, &t) || !vlm_add_u64(w_vit, t, &w_vit)) return 0;
        if (!vlm_mul3_u64(V, Hl, 2ULL, &t) || !vlm_add_aligned(&w_llm, t) || !vlm_add_aligned(&w_llm, Hl * 2ULL)) return 0;
        if (!c->tie_word_emb && !vlm_add_aligned(&w_llm, t)) return 0;
        if (!vlm_mul_u64((uint64_t)c->llm_layers, lb, &t) || !vlm_add_u64(w_llm, t, &w_llm)) return 0;
        if (!vlm_mul3_u64((uint64_t)c->llm_layers * 2ULL, (uint64_t)c->max_pages * (uint64_t)c->page_size, Kvl * 2ULL, &t) ||
            !vlm_add_aligned(&kv, t)) return 0;
        const uint64_t ap_arr[] = {
            Mv*Hl*2, 2ULL*c->max_rope_pos*(c->llm_head_dim/2ULL)*4, 2ULL*c->max_grid_side*(c->vit_head_dim/4ULL)*4,
            Mv*4, Mv*4, (Np/4+1)*4, (Np/4+1)*4, Sp*4, 3*Sp*4, Sp*8, Bm*c->max_pages*4, Bm*c->max_gen*4, 8192ULL
        };
        for (size_t i = 0; i < 13; ++i) if (!vlm_add_aligned(&a_p, ap_arr[i])) return 0;
        const uint64_t vw_arr[] = {
            c->max_input_rgb_bytes, c->max_horiz_bytes, c->max_resized_bytes, Np*1176*2, Np*Hv*2, Np*Hv*2,
            Np*3*Hv*2, 3*(Np+VLM_TMA_GUARD_ROWS)*Hv*2, Np*Hv*2, (uint64_t)c->vit_mlp_chunk*2*Iv*2,
            (uint64_t)c->vit_mlp_chunk*Iv*2, Mv*Hm*2, Mv*Hl*2
        };
        for (size_t i = 0; i < 13; ++i) if (!vlm_add_aligned(&vit_w, vw_arr[i])) return 0;
        const uint64_t pw_arr[] = {
            Sp*Hl*2, Sp*Hl*2, Sp*(Hl+2*Kvl)*2, (Sp+VLM_TMA_GUARD_ROWS)*Hl*2, (Sp+VLM_TMA_GUARD_ROWS)*Kvl*2,
            (Sp+VLM_TMA_GUARD_ROWS)*Kvl*2, Sp*Hl*2, (uint64_t)c->llm_mlp_chunk*2*Il*2,
            (uint64_t)c->llm_mlp_chunk*Il*2, Bm*V*4, 32768ULL
        };
        for (size_t i = 0; i < 11; ++i) if (!vlm_add_aligned(&pre_w, pw_arr[i])) return 0;
        const uint64_t dw_arr[] = {
            Bm*Hl*2, Bm*Hl*2, Bm*(Hl+2*Kvl)*2, Bm*c->llm_heads*32ULL*c->llm_head_dim*4,
            Bm*c->llm_heads*32ULL*4, Bm*Hl*2, Bm*2*Il*2, Bm*Il*2, Bm*V*4, 32768ULL
        };
        for (size_t i = 0; i < 10; ++i) if (!vlm_add_aligned(&dec_w, dw_arr[i])) return 0;
        if (c->precision != VLM_PREC_BF16) {
            uint64_t llm_lin = 0ULL, vit_lin = 0ULL, sc = 0ULL, sum_w = 0ULL;
            if (!vlm_mul_u64((uint64_t)c->llm_layers, (Hl + 2ULL * Kvl) * Hl + Hl * Hl + 3ULL * Il * Hl, &llm_lin)) return 0;
            if (!vlm_mul_u64((uint64_t)c->vit_depth, 3ULL * Hv * Hv + Hv * Hv + 3ULL * Iv * Hv, &vit_lin)) return 0;
            sc = ((uint64_t)c->llm_layers * ((Hl + 2ULL * Kvl) + 2ULL * Hl + 2ULL * Il) +
                  (uint64_t)c->vit_depth * (3ULL * Hv + 2ULL * Hv + 2ULL * Iv)) * 4ULL;
            if (!vlm_add_u64(llm_lin, vit_lin, &fp8_ex) || !vlm_add_u64(fp8_ex, sc, &fp8_ex) ||
                !vlm_add_u64(fp8_ex, 56164352ULL, &fp8_ex)) return 0;
            if (c->precision == VLM_PREC_FP8_E4M3) {
                uint64_t bf16_lin = 0ULL;
                if (!vlm_add_u64(llm_lin, vit_lin, &t) || !vlm_mul_u64(2ULL, t, &bf16_lin)) return 0;
                if (!vlm_add_u64(w_vit, w_llm, &sum_w) || sum_w < bf16_lin) return 0;
                w_vit = sum_w - bf16_lin; w_llm = 0ULL;
            }
        }
    } else {
        uint64_t H = c->vit_hidden, I = c->vit_inter, sb = 0ULL;
        const uint64_t sb_arr[] = { H*2, H*2, 3*H*H*2, 3*H*2, H*H*2, H*2, H*2, H*2, I*H*2, I*2, H*I*2, H*2 };
        for (size_t i = 0; i < 12; ++i) if (!vlm_add_aligned(&sb, sb_arr[i])) return 0;
        const uint64_t sw_top[] = { H*592*2, H*2, 729*H*2, H*2, H*2, H*2, 3*H*H*2, 3*H*2, H*H*2, H*2, H*2, H*2, I*H*2, I*2, H*I*2, H*2 };
        for (size_t i = 0; i < 16; ++i) if (!vlm_add_aligned(&w_vit, sw_top[i])) return 0;
        if (!vlm_add_u64(w_vit, (uint64_t)c->vit_depth * sb, &w_vit)) return 0;
        if (!vlm_add_aligned(&a_p, (uint64_t)c->max_batch * H * 2ULL)) return 0;
        if (!vlm_add_aligned(&a_p, ((uint64_t)c->max_batch + 1ULL) * 4ULL)) return 0;
        VlmSiglipWorkLayout slo;
        if (!vlm_compute_siglip_work_layout(c, &slo)) return 0;
        vit_w = slo.total_work_bytes;
    }
    uint64_t a_work = vit_w > pre_w ? vit_w : pre_w;
    if (dec_w > a_work) a_work = dec_w;
    uint64_t off = 0ULL;
    p->off_w_vit = off; p->bytes_w_vit = w_vit; if (!vlm_add_u64(off, w_vit, &off)) return 0;
    p->off_w_llm = off; p->bytes_w_llm = w_llm; if (!vlm_add_u64(off, w_llm, &off)) return 0;
    p->off_kv_cache = off; p->bytes_kv_cache = kv; if (!vlm_add_u64(off, kv, &off)) return 0;
    p->off_a_persist = off; p->bytes_a_persist = a_p; if (!vlm_add_u64(off, a_p, &off)) return 0;
    p->off_a_work = off; p->bytes_a_work = a_work; if (!vlm_add_u64(off, a_work, &off)) return 0;
    p->bytes_vit_work = vit_w; p->bytes_prefill_work = pre_w; p->bytes_decode_work = dec_w;
    p->bytes_fp8_extra = fp8_ex;
    if (!vlm_add_u64(off, fp8_ex, &off)) return 0;
    p->slab_bytes = off; p->workspace_bytes = VLM_CUBLASLT_WS_BYTES;
    if (!vlm_add_u64(off, p->workspace_bytes, &p->total_vram_bytes)) return 0;
    p->host_stage_bytes = VLM_HOST_STAGE_BYTES;
    return 1;
}

static inline int vlm_arena_plan_eq(const VlmArenaPlan *a, const VlmArenaPlan *b) {
    if (!a || !b) return 0;
    return a->off_w_vit == b->off_w_vit && a->bytes_w_vit == b->bytes_w_vit &&
           a->off_w_llm == b->off_w_llm && a->bytes_w_llm == b->bytes_w_llm &&
           a->off_kv_cache == b->off_kv_cache && a->bytes_kv_cache == b->bytes_kv_cache &&
           a->off_a_persist == b->off_a_persist && a->bytes_a_persist == b->bytes_a_persist &&
           a->off_a_work == b->off_a_work && a->bytes_a_work == b->bytes_a_work &&
           a->bytes_vit_work == b->bytes_vit_work && a->bytes_prefill_work == b->bytes_prefill_work &&
           a->bytes_decode_work == b->bytes_decode_work && a->bytes_fp8_extra == b->bytes_fp8_extra &&
           a->slab_bytes == b->slab_bytes && a->workspace_bytes == b->workspace_bytes &&
           a->total_vram_bytes == b->total_vram_bytes && a->host_stage_bytes == b->host_stage_bytes;
}

#ifdef __cplusplus
}
#endif
#endif /* ALIEN_VLM_ARENA_MANIFEST_H */
