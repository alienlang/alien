#ifndef ALIEN_TRAIN_ARENA_MANIFEST_H
#define ALIEN_TRAIN_ARENA_MANIFEST_H

#include "alien_train_cuda.h"

#include <stddef.h>
#include <stdint.h>
#include <string.h>

#ifdef __cplusplus
extern "C" {
#endif

/* Freestanding Typed Alien-S arena planner leaves (ext/ml/train/at_arena_leaves.aln).
 * Compiled with --target x86-64-none / aarch64-none --verify-ir and --strict-unpriv MIR gated. */
extern int64_t at_as_add_u64(int64_t a, int64_t b, uint8_t *out_base, int64_t out_len);
extern int64_t at_as_mul_u64(int64_t a, int64_t b, uint8_t *out_base, int64_t out_len);
extern int64_t at_as_align_up_u64(int64_t n, int64_t align, uint8_t *out_base, int64_t out_len);
extern int64_t at_as_carve_u64(uint8_t *io3_base, int64_t io3_len, int64_t raw_sz);
extern int64_t at_as_validate_config(const uint8_t *cfg_base, int64_t cfg_len);
extern int64_t at_as_compute_sublayouts(const uint8_t *cfg_base, int64_t cfg_len,
                                        uint8_t *out_base, int64_t out_len);
extern int64_t at_as_compute_plan(const uint8_t *cfg_base, int64_t cfg_len,
                                  uint8_t *sub_base, int64_t sub_len,
                                  uint8_t *plan_base, int64_t plan_len);

/* Per-tensor flat element offsets (each 128-elem aligned; lm_off==emb_off when tied).
 * LoRA shapes: aqkv[3r,H], bq[q_dim,r], bk/bv[kv_dim,r], ao[r,q_dim], bo[H,r], agu[2r,H], bg/bu[I,r], adown[r,I], bdown[H,r]. */
typedef struct AtModelOffsets {
    uint64_t emb_off, lm_off, layer_qkv_off, layer_o_off, layer_gu_off, layer_down_off;
    uint64_t layer_decay_stride, layers_decay_base, nodecay_base;
    uint64_t layer_g1_off, layer_g2_off, layer_qn_off, layer_kn_off, layer_nodecay_stride, gamma_f_off;
    uint64_t lora_layer_stride, lora_aqkv_off, lora_bq_off, lora_bk_off, lora_bv_off;
    uint64_t lora_ao_off, lora_bo_off, lora_agu_off, lora_bg_off, lora_bu_off;
    uint64_t lora_adown_off, lora_bdown_off;
    uint64_t M, q_dim, kv_dim, qkv_dim, v_pad, chunk_rows;
    uint64_t fp8_qkv_off, fp8_o_off, fp8_gu_off, fp8_down_off, fp8_layer_stride, fp8_act_buf_bytes;
} AtModelOffsets;

/* Sub-layout inside A_persist (byte offsets relative to plan->off_persist) */
typedef struct AtPersistLayout {
    uint64_t off_h_L, off_h_final, off_dh_final, off_dx_buf_a, off_dx_buf_b;
    uint64_t off_inv_rms_f, off_lp_ref, off_row_metrics, off_cos_tbl, off_sin_tbl;
    uint64_t off_window_accum, off_optim_sc0, off_optim_sc1, off_optim_state, off_norm_partials, total_bytes;
} AtPersistLayout;

/* Sub-layout inside one A_ckpt layer entry (byte offsets relative to layer start) */
typedef struct AtCkptLayerLayout {
    uint64_t off_x_in, off_x_mid, off_inv_rms1, off_inv_rms2, off_qkv, off_attn_o;
    uint64_t off_fa_m, off_fa_logl, off_gu, off_q_raw, off_k_raw, off_inv_q, off_inv_k;
    uint64_t off_u_qkv, off_u_o, off_u_gu, off_u_down, layer_bytes;
} AtCkptLayerLayout;

/* Sub-layout inside one InputSlot (byte offsets relative to slot start) */
typedef struct AtInputSlotLayout {
    uint64_t off_input_ids, off_targets, off_lp_old, off_adv, off_embed_runs, off_scalars, total_bytes;
} AtInputSlotLayout;

typedef struct AtSublayoutsBundle {
    AtModelOffsets mo;
    AtPersistLayout pl;
    AtCkptLayerLayout cl;
    AtInputSlotLayout il;
    uint64_t counts[4];
} AtSublayoutsBundle;

#if defined(__STDC_VERSION__) && __STDC_VERSION__ >= 201112L
_Static_assert(sizeof(AtConfig) == 176u && offsetof(AtConfig, mode) == 8u && offsetof(AtConfig, rope_orig_max_pos) == 104u &&
               offsetof(AtConfig, lora_alpha) == 108u && offsetof(AtConfig, vram_budget_bytes) == 168u, "AtConfig ABI pin");
_Static_assert(sizeof(AtArenaPlan) == 1136u && offsetof(AtArenaPlan, n_decay_elems) == 8u && offsetof(AtArenaPlan, off_w_base) == 40u &&
               offsetof(AtArenaPlan, off_work) == 232u && offsetof(AtArenaPlan, layer_bufs) == 248u &&
               offsetof(AtArenaPlan, head_bufs) == 1016u && offsetof(AtArenaPlan, off_w_fp8) == 1064u &&
               offsetof(AtArenaPlan, total_slab_bytes) == 1128u, "AtArenaPlan ABI pin");
_Static_assert(sizeof(AtModelOffsets) == 312u && offsetof(AtModelOffsets, nodecay_base) == 64u &&
               offsetof(AtModelOffsets, lora_layer_stride) == 120u && offsetof(AtModelOffsets, M) == 216u &&
               offsetof(AtModelOffsets, fp8_act_buf_bytes) == 304u, "AtModelOffsets ABI pin");
_Static_assert(sizeof(AtPersistLayout) == 128u && sizeof(AtCkptLayerLayout) == 144u && sizeof(AtInputSlotLayout) == 56u &&
               sizeof(AtSublayoutsBundle) == 672u && offsetof(AtSublayoutsBundle, pl) == 312u &&
               offsetof(AtSublayoutsBundle, cl) == 440u && offsetof(AtSublayoutsBundle, il) == 584u &&
               offsetof(AtSublayoutsBundle, counts) == 640u, "AtSublayoutsBundle ABI pin");
#endif

static inline int at_add_u64(uint64_t a, uint64_t b, uint64_t *out) {
    return (int)at_as_add_u64((int64_t)a, (int64_t)b, (uint8_t *)out, (int64_t)sizeof(*out));
}

static inline int at_mul_u64(uint64_t a, uint64_t b, uint64_t *out) {
    return (int)at_as_mul_u64((int64_t)a, (int64_t)b, (uint8_t *)out, (int64_t)sizeof(*out));
}

static inline int at_align_up_u64(uint64_t n, uint64_t align, uint64_t *out) {
    return (int)at_as_align_up_u64((int64_t)n, (int64_t)align, (uint8_t *)out, (int64_t)sizeof(*out));
}

static inline int at_align128_u64(uint64_t n, uint64_t *out) {
    return at_align_up_u64(n, (uint64_t)AT_ALIGN_ELEMS, out);
}

static inline int at_align256_u64(uint64_t n, uint64_t *out) {
    return at_align_up_u64(n, (uint64_t)AT_ALIGN_BYTES, out);
}

static inline int at_carve_u64(uint64_t *cursor, uint64_t raw_sz, uint64_t *out_off, uint64_t *out_sz) {
    uint64_t io3[3] = { *cursor, 0u, 0u };
    if (!at_as_carve_u64((uint8_t *)io3, (int64_t)sizeof(io3), (int64_t)raw_sz)) return 0;
    *out_off = io3[1];
    *out_sz = io3[2];
    *cursor = io3[0];
    return 1;
}

static inline int32_t at_validate_config(const AtConfig *cfg) {
    if (!cfg) return AT_ERR_INVALID_ARG;
    return (int32_t)at_as_validate_config((const uint8_t *)cfg, (int64_t)sizeof(*cfg));
}

static inline int32_t at_compute_sublayouts(
    const AtConfig *cfg, AtModelOffsets *mo, AtPersistLayout *pl,
    AtCkptLayerLayout *cl, AtInputSlotLayout *il,
    uint64_t *out_n_decay, uint64_t *out_n_nodecay, uint64_t *out_n_train, uint64_t *out_n_base
) {
    if (!cfg || !mo || !pl || !cl || !il || !out_n_decay || !out_n_nodecay || !out_n_train || !out_n_base)
        return AT_ERR_INVALID_ARG;
    AtSublayoutsBundle b;
    int32_t rc = (int32_t)at_as_compute_sublayouts((const uint8_t *)cfg, (int64_t)sizeof(*cfg),
                                                   (uint8_t *)&b, (int64_t)sizeof(b));
    if (rc != AT_OK) return rc;
    *mo = b.mo; *pl = b.pl; *cl = b.cl; *il = b.il;
    *out_n_decay = b.counts[0]; *out_n_nodecay = b.counts[1];
    *out_n_train = b.counts[2]; *out_n_base = b.counts[3];
    return AT_OK;
}

static inline int32_t at_compute_plan_impl(const AtConfig *cfg, AtArenaPlan *out_plan) {
    if (!cfg || !out_plan) return AT_ERR_INVALID_ARG;
    AtSublayoutsBundle sub;
    return (int32_t)at_as_compute_plan((const uint8_t *)cfg, (int64_t)sizeof(*cfg),
                                       (uint8_t *)&sub, (int64_t)sizeof(sub),
                                       (uint8_t *)out_plan, (int64_t)sizeof(*out_plan));
}

#ifdef __cplusplus
}
#endif

#endif /* ALIEN_TRAIN_ARENA_MANIFEST_H */
