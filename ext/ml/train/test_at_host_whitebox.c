#include "alien_train_cuda.h"
#include "at_arena_manifest.h"
#include "at_train_guards.h"

#include <limits.h>
#include <math.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

static int g_fails = 0;

static void check(int cond, const char *msg) {
    if (!cond) {
        fprintf(stderr, "[FAIL] %s\n", msg);
        g_fails++;
    } else {
        printf("[PASS] %s\n", msg);
    }
}

/* Exercises the REAL production online-softmax row state machine from at_train_guards.h
 * (the exact inline helpers called by fa2_fwd_impl and fa3_fwd_sm90_impl in at_flash_attn.cuh). */
static void run_prod_fa_2tiles(const float tile0[2], const float tile1[2],
                               float *out_o, float *out_m, float *out_logl) {
    float m_lo = -INFINITY;
    float l_lo = 0.0f;
    float acc = 0.0f;
    const float *tiles[2] = {tile0, tile1};
    const float v[2] = {1.0f, 2.0f};
    for (int t = 0; t < 2; ++t) {
        float tile_m = -INFINITY;
        tile_m = at_fa_fmax_nan(tile_m, at_fa_fmax_nan(tiles[t][0], tiles[t][1]));
        int has_lo = 0;
        float alpha = at_fa_tile_advance(tile_m, &m_lo, &has_lo);
        l_lo *= alpha;
        acc *= alpha;
        float p0 = at_fa_score_prob(has_lo, tiles[t][0], m_lo);
        float p1 = at_fa_score_prob(has_lo, tiles[t][1], m_lo);
        l_lo += p0 + p1;
        acc += p0 * v[0] + p1 * v[1];
    }
    float inv_l = at_fa_inv_l(l_lo);
    *out_o = acc * inv_l;
    *out_m = m_lo;
    *out_logl = at_fa_log_l(l_lo);
}

static AtConfig base_cfg(int mode, int L, int H, int I, int nh, int nkv, int Dh, int V,
                         int tie, int B, int T, int r, int ckpt, int qkn, int use_fp8) {
    AtConfig c;
    memset(&c, 0, sizeof(c));
    c.abi_version = AT_ABI_VERSION;
    c.struct_size = (uint32_t)sizeof(AtConfig);
    c.mode = mode;
    c.device_id = 0;
    c.num_layers = L;
    c.hidden_size = H;
    c.intermediate_size = I;
    c.num_heads = nh;
    c.num_kv_heads = nkv;
    c.head_dim = Dh;
    c.vocab_size = V;
    c.has_qk_norm = qkn;
    c.tie_word_embeddings = tie;
    c.ignore_index = -100;
    c.batch_size = B;
    c.seq_len = T;
    c.grad_accum_steps = 1;
    c.chunk_rows = (mode == AT_MODE_GRPO) ? 512 : 1024;
    if (c.chunk_rows > B * T) c.chunk_rows = B * T;
    c.grpo_prompts = (mode == AT_MODE_GRPO) ? (B / 2) : 0;
    c.grpo_group_size = (mode == AT_MODE_GRPO) ? 2 : 0;
    c.lora_rank = r;
    c.lora_alpha = (r > 0) ? (float)(2 * r) : 0.0f;
    c.ckpt_mode = ckpt;
    c.use_cuda_graph = 0;
    c.deterministic = 1;
    c.use_fp8 = use_fp8;
    c.rope_scale_type = AT_ROPE_NEOX;
    c.rope_orig_max_pos = 8192;
    c.rms_eps = 1e-5f;
    c.rope_theta = 500000.0f;
    c.rope_factor = 8.0f;
    c.rope_low_freq_fac = 1.0f;
    c.rope_high_freq_fac = 4.0f;
    c.z_loss_coef = 0.0f;
    c.grpo_clip_eps = 0.2f;
    c.grpo_beta_kl = 0.04f;
    c.weight_decay = 0.1f;
    c.adam_beta1 = 0.9f;
    c.adam_beta2 = 0.95f;
    c.adam_eps = 1e-8f;
    c.max_grad_norm = 1.0f;
    c.vram_budget_bytes = 0ULL;
    return c;
}

static void verify_plan_invariants(const AtArenaPlan *p, const char *name) {
    const uint64_t offs[17] = {
        p->off_w_base, p->off_w_bf16, p->off_w_master, p->off_grad, p->off_adam_m, p->off_adam_v,
        p->off_ckpt, p->off_persist, p->off_in0, p->off_in1, p->off_out0, p->off_out1, p->off_work,
        p->off_w_fp8, p->off_w_fp8_t, p->off_fp8_scales, p->off_fp8_work
    };
    const uint64_t szs[17] = {
        p->sz_w_base, p->sz_w_bf16, p->sz_w_master, p->sz_grad, p->sz_adam_m, p->sz_adam_v,
        p->sz_ckpt, p->sz_persist, p->sz_in0, p->sz_in1, p->sz_out0, p->sz_out1, p->sz_work,
        p->sz_w_fp8, p->sz_w_fp8_t, p->sz_fp8_scales, p->sz_fp8_work
    };
    int ok = 1;
    uint64_t prev_end = 0;
    for (int i = 0; i < 17; ++i) {
        if ((offs[i] % AT_ALIGN_BYTES) != 0 || (szs[i] % AT_ALIGN_BYTES) != 0 ||
            offs[i] < prev_end || offs[i] > p->total_slab_bytes || szs[i] > p->total_slab_bytes - offs[i]) {
            ok = 0;
        }
        prev_end = offs[i] + szs[i];
    }
    if (prev_end != p->total_slab_bytes) ok = 0;
    prev_end = 0;
    for (uint32_t i = 0; i < AT_LAYER_WORK_BUFS; ++i) {
        if ((p->layer_bufs[i].off % AT_ALIGN_BYTES) != 0 || (p->layer_bufs[i].sz % AT_ALIGN_BYTES) != 0 ||
            p->layer_bufs[i].off < prev_end || p->layer_bufs[i].off > p->sz_work ||
            p->layer_bufs[i].sz > p->sz_work - p->layer_bufs[i].off) {
            ok = 0;
        }
        prev_end = p->layer_bufs[i].off + p->layer_bufs[i].sz;
    }
    prev_end = 0;
    for (uint32_t i = 0; i < AT_HEAD_WORK_BUFS; ++i) {
        if ((p->head_bufs[i].off % AT_ALIGN_BYTES) != 0 || (p->head_bufs[i].sz % AT_ALIGN_BYTES) != 0 ||
            p->head_bufs[i].off < prev_end || p->head_bufs[i].off > p->sz_work ||
            p->head_bufs[i].sz > p->sz_work - p->head_bufs[i].off) {
            ok = 0;
        }
        prev_end = p->head_bufs[i].off + p->head_bufs[i].sz;
    }
    check(ok, name);
}

int main(void) {
    /* 1. Overflow-checked u64 arithmetic primitives (at_arena_manifest.h) */
    uint64_t out = 0;
    check(at_add_u64(UINT64_MAX, 1ULL, &out) == 0, "at_add_u64 rejects wraparound");
    check(at_mul_u64(UINT64_MAX / 2ULL + 1ULL, 2ULL, &out) == 0, "at_mul_u64 rejects wraparound");
    check(at_align256_u64(UINT64_MAX - 10ULL, &out) == 0, "at_align256_u64 rejects wraparound");
    check(at_align128_u64(UINT64_MAX - 10ULL, &out) == 0, "at_align128_u64 rejects wraparound");
    uint64_t cur = UINT64_MAX - 128ULL, o = 0, s = 0;
    check(at_carve_u64(&cur, 256ULL, &o, &s) == 0, "at_carve_u64 rejects cursor overflow");

    /* 2. Exact byte parity across W1..W4 BF16 and Hopper FP8 presets + disjointness/alignment */
    struct {
        const char *name;
        int mode, L, H, I, nh, nkv, Dh, V, tie, B, T, r, ckpt, qkn, fp8;
        uint64_t exp_slab;
    } presets[] = {
        {"W1_1B_none_bf16", 0, 16, 2048,  8192, 32, 8,  64, 128256, 1,  4, 2048,  0, 0, 0, 0, 30438107392ULL},
        {"W1_1B_full_bf16", 0, 16, 2048,  8192, 32, 8,  64, 128256, 1,  4, 2048,  0, 1, 0, 0, 24229488896ULL},
        {"W2_3B_full_bf16", 0, 28, 3072,  8192, 24, 8, 128, 128256, 1,  2, 2048,  0, 1, 0, 0, 59435561216ULL},
        {"W3_8B_lora_bf16", 1, 32, 4096, 14336, 32, 8, 128, 128256, 0,  4, 2048, 16, 1, 0, 0, 21656484096ULL},
        {"W4_8B_grpo_bf16", 2, 32, 4096, 14336, 32, 8, 128, 128256, 0, 32,  512, 16, 1, 0, 0, 26494187776ULL},
        {"W1_1B_none_fp8",  0, 16, 2048,  8192, 32, 8,  64, 128256, 1,  4, 2048,  0, 0, 0, 1, 32786918400ULL},
        {"W1_1B_full_fp8",  0, 16, 2048,  8192, 32, 8,  64, 128256, 1,  4, 2048,  0, 1, 0, 1, 26578299904ULL},
        {"W2_3B_full_fp8",  0, 28, 3072,  8192, 24, 8, 128, 128256, 1,  2, 2048,  0, 1, 0, 1, 65274033664ULL},
        {"W3_8B_lora_fp8",  1, 32, 4096, 14336, 32, 8, 128, 128256, 0,  4, 2048, 16, 1, 0, 1, 35850010112ULL},
        {"W4_8B_grpo_fp8",  2, 32, 4096, 14336, 32, 8, 128, 128256, 0, 32,  512, 16, 1, 0, 1, 40922594816ULL},
        {"edge_lora_t3",    1,  1,  128,   256,  2, 2,  64,    256, 0,  1,    3,  8, 0, 1, 0,      881408ULL},
        {"edge_h64_dh128",  0,  1,   64,   128,  1, 1, 128,    128, 0,  1,    1,  0, 0, 1, 0,     1415680ULL},
    };
    for (size_t i = 0; i < sizeof(presets) / sizeof(presets[0]); ++i) {
        AtConfig cfg = base_cfg(presets[i].mode, presets[i].L, presets[i].H, presets[i].I,
                                presets[i].nh, presets[i].nkv, presets[i].Dh, presets[i].V,
                                presets[i].tie, presets[i].B, presets[i].T, presets[i].r,
                                presets[i].ckpt, presets[i].qkn, presets[i].fp8);
        AtArenaPlan plan;
        int32_t rc = at_compute_plan_impl(&cfg, &plan);
        check(rc == AT_OK && plan.total_slab_bytes == presets[i].exp_slab, presets[i].name);
        verify_plan_invariants(&plan, presets[i].name);
    }

    /* 3. Adversarial at_validate_config rejections */
    {
        AtConfig c = base_cfg(0, 2, 128, 256, 2, 2, 64, 256, 1, 2, 16, 0, 0, 0, 1);
        AtArenaPlan p;
        check(at_compute_plan_impl(&c, &p) == AT_OK, "valid FP8 tiny config passes");

        AtConfig bad = c; bad.seq_len = 15; bad.batch_size = 1;
        check(at_compute_plan_impl(&bad, &p) == AT_ERR_UNSUPPORTED, "FP8 rejects B*T not multiple of 16");
        bad = c; bad.hidden_size = 72;
        check(at_compute_plan_impl(&bad, &p) == AT_ERR_UNSUPPORTED, "FP8 rejects H not multiple of 16");
        bad = c; bad.adam_eps = 0.0f;
        check(at_compute_plan_impl(&bad, &p) == AT_ERR_INVALID_ARG, "rejects adam_eps == 0");
        bad = c; bad.adam_eps = NAN;
        check(at_compute_plan_impl(&bad, &p) == AT_ERR_INVALID_ARG, "rejects adam_eps == NaN");
        bad = c; bad.rms_eps = 0.0f;
        check(at_compute_plan_impl(&bad, &p) == AT_ERR_INVALID_ARG, "rejects rms_eps == 0");
        bad = c; bad.ckpt_mode = 2;
        check(at_compute_plan_impl(&bad, &p) == AT_ERR_INVALID_ARG, "rejects ckpt_mode == 2");
        bad = c; bad.abi_version = 999u;
        check(at_compute_plan_impl(&bad, &p) == AT_ERR_ABI_MISMATCH, "rejects bad abi_version");
        bad = c; bad.batch_size = INT32_MAX; bad.seq_len = 2;
        check(at_compute_plan_impl(&bad, &p) == AT_ERR_BOUNDS, "rejects B*T > INT32_MAX");
        bad = c; bad.adam_beta1 = 1.0f;
        check(at_compute_plan_impl(&bad, &p) == AT_ERR_INVALID_ARG, "rejects adam_beta1 == 1.0");
    }

    /* 4. Real production FFI handle decode, 64-bit sync_after, and double lr guards (at_train_guards.h) */
    {
        int64_t real_h = at_ffi_encode_handle(3, 7u);
        int idx = -1;
        uint32_t gen = 0;
        check(at_ffi_decode_handle(real_h, &idx, &gen) == 1 && idx == 3 && gen == 7u,
              "prod at_ffi_decode_handle decodes valid handle");
        int64_t forged = real_h | ((int64_t)1 << 48);
        check(at_ffi_decode_handle(forged, &idx, &gen) == 0,
              "prod at_ffi_decode_handle rejects forged handle with bit 48 set");
        int64_t forged2 = real_h | ((int64_t)0x7fff << 48);
        check(at_ffi_decode_handle(forged2, &idx, &gen) == 0,
              "prod at_ffi_decode_handle rejects forged handle with top 15 bits set");
        check(at_ffi_decode_handle(0, &idx, &gen) == 0 && at_ffi_decode_handle(-1, &idx, &gen) == 0,
              "prod at_ffi_decode_handle rejects zero and negative handles");
        check(at_ffi_decode_handle(at_ffi_encode_handle(AT_FFI_MAX_HANDLES, 1u), &idx, &gen) == 0,
              "prod at_ffi_decode_handle rejects idx == AT_FFI_MAX_HANDLES");
        check(at_ffi_decode_handle(at_ffi_encode_handle(0, 0u), &idx, &gen) == 0,
              "prod at_ffi_decode_handle rejects gen == 0 (idx == 0)");
        check(at_ffi_decode_handle(at_ffi_encode_handle(3, 0u), &idx, &gen) == 0,
              "prod at_ffi_decode_handle rejects gen == 0 with non-zero idx");

        check(at_ffi_norm_sync_after(0) == 0 && at_ffi_norm_sync_after(1) == 1 &&
                  at_ffi_norm_sync_after((int64_t)1 << 32) == 1 && at_ffi_norm_sync_after(-1) == 1,
              "prod at_ffi_norm_sync_after preserves non-zero high 32 bits");

        check(at_ffi_valid_lr_f64(0.0) == 1 && at_ffi_valid_lr_f64(1e-3) == 1 &&
                  at_ffi_valid_lr_f64(-1e-50) == 0 && at_ffi_valid_lr_f64(-1.0) == 0 &&
                  at_ffi_valid_lr_f64((double)NAN) == 0 && at_ffi_valid_lr_f64((double)INFINITY) == 0 &&
                  at_ffi_valid_lr_f64(-(double)INFINITY) == 0,
              "prod at_ffi_valid_lr_f64 rejects tiny negative (-1e-50), NaN, and +/-Inf");
    }

    /* 5. Real production FA2/FA3 online softmax helpers (at_train_guards.h) */
    {
        float o = 0.0f, m = 0.0f, ll = 0.0f;
        const float fin_t0[2] = {1.0f, 2.0f};
        const float mask_t[2] = {-INFINITY, -INFINITY};
        const float nan_mix[2] = {NAN, 1.0f};
        const float nan_rev[2] = {1.0f, NAN};
        const float nan_all[2] = {NAN, NAN};
        const float inf_mix[2] = {INFINITY, 1.0f};
        const float inf_all[2] = {INFINITY, INFINITY};

        check(isnan(at_fa_fmax_nan(NAN, 1.0f)) && isnan(at_fa_fmax_nan(1.0f, NAN)) &&
                  isnan(at_fa_fmax_nan(-INFINITY, NAN)) && isnan(at_fa_fmax_nan(NAN, -INFINITY)) &&
                  at_fa_fmax_nan(2.0f, 1.0f) == 2.0f && at_fa_fmax_nan(1.0f, 2.0f) == 2.0f,
              "prod at_fa_fmax_nan propagates NaN in either operand");

        /* Direct tile_advance checks when prior row max is already NaN or +Inf (alpha must stay NaN, never 0.0f). */
        {
            float m_nan = NAN, m_inf = INFINITY;
            int has_t = 0;
            float a_nan = at_fa_tile_advance(2.0f, &m_nan, &has_t);
            check(has_t == 1 && isnan(m_nan) && isnan(a_nan),
                  "prod at_fa_tile_advance keeps alpha NaN when prior row max is NaN");
            float a_inf = at_fa_tile_advance(2.0f, &m_inf, &has_t);
            check(has_t == 1 && isinf(m_inf) && isnan(a_inf),
                  "prod at_fa_tile_advance keeps alpha NaN when prior row max is +Inf");
        }

        run_prod_fa_2tiles(fin_t0, mask_t, &o, &m, &ll);
        check(isfinite(o) && o > 1.7f && o < 1.8f && isfinite(ll),
              "prod FA softmax finite + masked tile exact");

        run_prod_fa_2tiles(mask_t, mask_t, &o, &m, &ll);
        check(o == 0.0f && ll == 0.0f && m == -INFINITY,
              "prod FA softmax all-masked tiles stay zero with -Inf max");

        run_prod_fa_2tiles(nan_mix, mask_t, &o, &m, &ll);
        check(isnan(o) && isnan(ll), "prod FA softmax propagates (NaN, 1.0) to NaN");

        run_prod_fa_2tiles(nan_rev, mask_t, &o, &m, &ll);
        check(isnan(o) && isnan(ll), "prod FA softmax propagates (1.0, NaN) to NaN");

        run_prod_fa_2tiles(nan_all, mask_t, &o, &m, &ll);
        check(isnan(o) && isnan(ll), "prod FA softmax propagates all-NaN (NaN, NaN) to NaN");

        run_prod_fa_2tiles(inf_mix, mask_t, &o, &m, &ll);
        check(isnan(o) && isnan(ll), "prod FA softmax propagates (+Inf, 1.0) to NaN");

        run_prod_fa_2tiles(inf_all, mask_t, &o, &m, &ll);
        check(isnan(o) && isnan(ll), "prod FA softmax propagates (+Inf, +Inf) to NaN");

        run_prod_fa_2tiles(fin_t0, nan_all, &o, &m, &ll);
        check(isnan(o) && isnan(ll), "prod FA softmax propagates late-tile (NaN, NaN) after finite tile");

        run_prod_fa_2tiles(fin_t0, inf_all, &o, &m, &ll);
        check(isnan(o) && isnan(ll), "prod FA softmax propagates late-tile (+Inf, +Inf) after finite tile");

        check(isnan(at_fa_inv_l(NAN)) && isnan(at_fa_inv_l(INFINITY)) &&
                  at_fa_inv_l(0.0f) == 0.0f && at_fa_inv_l(2.0f) == 0.5f,
              "prod at_fa_inv_l maps non-finite l to qNaN and preserves finite values");

        check(isnan(at_fa_log_l(NAN)) && isnan(at_fa_log_l(INFINITY)) &&
                  at_fa_log_l(0.0f) == 0.0f && at_fa_log_l(1.0f) == 0.0f,
              "prod at_fa_log_l maps non-finite l to qNaN and preserves finite values");

        /* Overflow-safe 64-bit backward preprocess grid math (B*n_h*T > UINT32_MAX). */
        check(at_fa2_bwd_prep_grid(1024, 64, 65537, 64) == 268439552u &&
                  at_fa2_bwd_prep_grid(1024, 64, 65537, 128) == 536879104u,
              "prod at_fa2_bwd_prep_grid avoids 32-bit overflow for >2^32 rows");
    }

    /* 6. Real production at_engine_destroy quarantine decision guard (at_train_guards.h) */
    {
        check(at_engine_destroy_sync_ok(1, 0, 1, 1) == 1,
              "prod at_engine_destroy_sync_ok allows free iff dev_ok && !poisoned && both syncs ok");
        check(at_engine_destroy_sync_ok(0, 0, 1, 1) == 0,
              "prod at_engine_destroy_sync_ok quarantines on DeviceGuard failure");
        check(at_engine_destroy_sync_ok(1, 1, 1, 1) == 0,
              "prod at_engine_destroy_sync_ok quarantines on poisoned engine");
        check(at_engine_destroy_sync_ok(1, 0, 0, 1) == 0,
              "prod at_engine_destroy_sync_ok quarantines when s_h2d sync fails");
        check(at_engine_destroy_sync_ok(1, 0, 1, 0) == 0,
              "prod at_engine_destroy_sync_ok quarantines when s_compute sync fails");
    }

    if (g_fails != 0) {
        fprintf(stderr, "[FAILED] %d host whitebox checks failed\n", g_fails);
        return 1;
    }
    printf("[ALL PASS] AlienTrain-GPU host whitebox checks passed.\n");
    return 0;
}
