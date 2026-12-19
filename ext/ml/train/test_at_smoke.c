#include "alien_train_cuda.h"
#include "at_arena_manifest.h"

#include <math.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

static void fill_tiny_cfg(AtConfig *c, int mode, int B, int T, int K, int r, int ckpt, int graph, int det, int dh, int qkn, int tie, int V) {
    memset(c, 0, sizeof(*c));
    c->abi_version = AT_ABI_VERSION;
    c->struct_size = (uint32_t)sizeof(AtConfig);
    c->mode = mode;
    c->device_id = 0;
    c->num_layers = 2;
    c->hidden_size = (dh == 128) ? 256 : 128;
    c->intermediate_size = (dh == 128) ? 512 : 256;
    c->num_heads = 2;
    c->num_kv_heads = 1;
    c->head_dim = dh;
    c->vocab_size = V;
    c->has_qk_norm = qkn;
    c->tie_word_embeddings = tie;
    c->ignore_index = -100;
    c->batch_size = B;
    c->seq_len = T;
    c->grad_accum_steps = K;
    c->chunk_rows = (mode == AT_MODE_GRPO) ? 32 : 64;
    c->grpo_prompts = (mode == AT_MODE_GRPO) ? (B / 2) : 0;
    c->grpo_group_size = (mode == AT_MODE_GRPO) ? 2 : 0;
    c->lora_rank = r;
    c->lora_alpha = (r > 0) ? 16.0f : 0.0f;
    c->ckpt_mode = ckpt;
    c->use_cuda_graph = graph;
    c->deterministic = det;
    c->rope_scale_type = AT_ROPE_NEOX;
    c->rope_orig_max_pos = 8192;
    c->rms_eps = 1e-5f;
    c->rope_theta = 500000.0f;
    c->rope_factor = 8.0f;
    c->rope_low_freq_fac = 1.0f;
    c->rope_high_freq_fac = 4.0f;
    c->z_loss_coef = 1e-4f;
    c->grpo_clip_eps = 0.2f;
    c->grpo_beta_kl = 0.04f;
    c->weight_decay = 0.1f;
    c->adam_beta1 = 0.9f;
    c->adam_beta2 = 0.95f;
    c->adam_eps = 1e-8f;
    c->max_grad_norm = 1.0f;
    c->vram_budget_bytes = 0ULL;
}

static int run_case(const char *name, int mode, int B, int T, int K, int r, int ckpt, int graph, int det, int dh, int qkn, int tie, int V) {
    AtConfig cfg;
    AtArenaPlan plan;
    AtEngine *eng = NULL;
    fill_tiny_cfg(&cfg, mode, B, T, K, r, ckpt, graph, det, dh, qkn, tie, V);
    int32_t rc = at_compute_plan(&cfg, &plan);
    if (rc != AT_OK) { fprintf(stderr, "[FAIL] %s compute_plan rc=%d\n", name, rc); return 1; }
    rc = at_engine_create(&cfg, &plan, &eng);
    if (rc != AT_OK) { fprintf(stderr, "[FAIL] %s create rc=%d\n", name, rc); return 1; }
    rc = at_engine_init_weights(eng, 42ULL);
    if (rc != AT_OK) { fprintf(stderr, "[FAIL] %s init rc=%d\n", name, rc); at_engine_destroy(eng); return 1; }

    size_t N = (size_t)K * (size_t)B * (size_t)T;
    int32_t *ids = (int32_t *)malloc(N * sizeof(int32_t));
    int32_t *tgts = (int32_t *)malloc(N * sizeof(int32_t));
    float *lpo = (float *)malloc(N * sizeof(float));
    float *adv = (float *)malloc(N * sizeof(float));
    for (size_t i = 0; i < N; ++i) {
        ids[i] = (int32_t)((i * 13u + 3u) % (size_t)V);
        tgts[i] = ((i % 7u) == 0u) ? -100 : (int32_t)((i * 17u + 5u) % (size_t)V);
        lpo[i] = -6.0f;
        adv[i] = ((i & 1u) == 0u) ? 0.5f : -0.5f;
    }

    AtStepMetrics m;
    memset(&m, 0, sizeof(m));
    for (int step = 0; step < 3; ++step) {
        if (mode == AT_MODE_PRETRAIN) {
            rc = at_engine_step_pretrain(eng, ids, tgts, N, 1e-3f, (step == 2) ? 1 : 0, &m);
        } else if (mode == AT_MODE_LORA_SFT) {
            rc = at_engine_step_lora_sft(eng, ids, tgts, N, 1e-3f, (step == 2) ? 1 : 0, &m);
        } else {
            rc = at_engine_step_grpo(eng, ids, tgts, lpo, adv, N, 1e-3f, (step == 2) ? 1 : 0, &m);
        }
        if (rc != AT_OK) {
            fprintf(stderr, "[FAIL] %s step %d rc=%d\n", name, step, rc);
            free(ids); free(tgts); free(lpo); free(adv); at_engine_destroy(eng);
            return 1;
        }
    }
    if (!isfinite(m.loss) || !isfinite(m.grad_norm) || m.optim_step != 3ULL || m.step_skipped != 0u) {
        fprintf(stderr, "[FAIL] %s bad metrics loss=%f gnorm=%f step=%llu skip=%u\n",
                name, m.loss, m.grad_norm, (unsigned long long)m.optim_step, m.step_skipped);
        free(ids); free(tgts); free(lpo); free(adv); at_engine_destroy(eng);
        return 1;
    }

    /* Empty all-ignored window skip after nonzero history */
    for (size_t i = 0; i < N; ++i) tgts[i] = -100;
    AtStepMetrics m_skip;
    memset(&m_skip, 0, sizeof(m_skip));
    if (mode == AT_MODE_PRETRAIN) rc = at_engine_step_pretrain(eng, ids, tgts, N, 1e-3f, 1, &m_skip);
    else if (mode == AT_MODE_LORA_SFT) rc = at_engine_step_lora_sft(eng, ids, tgts, N, 1e-3f, 1, &m_skip);
    else rc = at_engine_step_grpo(eng, ids, tgts, lpo, adv, N, 1e-3f, 1, &m_skip);
    if (rc != AT_OK || m_skip.step_skipped != 1u || m_skip.optim_step != 3ULL || m_skip.loss != 0.0) {
        fprintf(stderr, "[FAIL] %s empty skip rc=%d skip=%u step=%llu\n",
                name, rc, m_skip.step_skipped, (unsigned long long)m_skip.optim_step);
        free(ids); free(tgts); free(lpo); free(adv); at_engine_destroy(eng);
        return 1;
    }

    printf("[PASS] %-28s loss=%.5f gnorm=%.4f kl=%.5f clip=%.3f step=%llu slab=%.2f MiB\n",
           name, m.loss, m.grad_norm, m.kl_mean, m.clip_frac,
           (unsigned long long)m.optim_step, (double)plan.total_slab_bytes / (1024.0 * 1024.0));

    free(ids); free(tgts); free(lpo); free(adv);
    at_engine_destroy(eng);
    return 0;
}

static int run_ffi_smoke(void) {
    int64_t h = at_ffi_create_preset(AT_PRESET_TINY_TEST, AT_MODE_PRETRAIN, 1, 64, 1, 0, AT_CKPT_NONE, 1, 1);
    if (h <= 0) { fprintf(stderr, "[FAIL] ffi create h=%lld\n", (long long)h); return 1; }
    if (at_ffi_init_weights(h, 99) != AT_OK) return 1;
    /* Forged handle with non-zero high 16 bits MUST fail (no slot aliasing) */
    int64_t forged_h = h | ((int64_t)1 << 48);
    if (at_ffi_window_acquire(forged_h) >= 0) return 1;
    if (at_ffi_destroy(forged_h) == AT_OK) return 1;
    /* Tiny negative double lr MUST fail closed before float underflow to -0.0f */
    if (at_ffi_step_synthetic(h, 0, -1e-50, 1) == AT_OK) return 1;
    int64_t tok = at_ffi_window_acquire(h);
    if (tok <= 0) return 1;
    /* Concurrent acquire and destroy while leased MUST fail */
    if (at_ffi_window_acquire(h) >= 0) return 1;
    if (at_ffi_destroy(h) == AT_OK) return 1;
    int32_t *ids = (int32_t *)at_ffi_window_buf_ptr(h, tok, AT_FFI_BUF_INPUT_IDS);
    int32_t *tgts = (int32_t *)at_ffi_window_buf_ptr(h, tok, AT_FFI_BUF_TARGETS);
    if (!ids || !tgts) return 1;
    if (at_ffi_window_buf_ptr(h, tok + 1, AT_FFI_BUF_INPUT_IDS) != NULL) return 1;
    if (at_ffi_window_buf_ptr(forged_h, tok, AT_FFI_BUF_INPUT_IDS) != NULL) return 1;
    for (int i = 0; i < 64; ++i) { ids[i] = i % 1024; tgts[i] = (i + 1) % 1024; }
    /* Non-zero 64-bit sync_after with low 32 bits == 0 MUST still synchronize */
    if (at_ffi_commit_window(h, tok, 64, 1e-3, ((int64_t)1 << 32)) != AT_OK) return 1;
    double loss = at_ffi_last_metric(h, AT_FFI_METRIC_LOSS);
    if (!isfinite(loss) || loss <= 0.0) return 1;
    if (at_ffi_destroy(h) != AT_OK) return 1;
    /* Stale generation handle MUST fail */
    if (at_ffi_window_acquire(h) >= 0) return 1;
    printf("[PASS] %-28s loss=%.5f\n", "ffi_lease_and_gen_guard", loss);
    return 0;
}

static int run_boundary_h64_dh128_qkn_m1(void) {
    AtConfig cfg;
    AtArenaPlan plan;
    AtEngine *eng = NULL;
    fill_tiny_cfg(&cfg, AT_MODE_PRETRAIN, 1, 1, 1, 0, AT_CKPT_NONE, 0, 1, 128, 1, 1, 256);
    cfg.num_layers = 1;
    cfg.hidden_size = 64;
    cfg.intermediate_size = 128;
    cfg.num_heads = 1;
    cfg.num_kv_heads = 1;
    cfg.head_dim = 128;
    cfg.chunk_rows = 1;
    int32_t rc = at_compute_plan(&cfg, &plan);
    if (rc != AT_OK) { fprintf(stderr, "[FAIL] h64_dh128_qkn_m1 plan rc=%d\n", rc); return 1; }
    rc = at_engine_create(&cfg, &plan, &eng);
    if (rc != AT_OK) { fprintf(stderr, "[FAIL] h64_dh128_qkn_m1 create rc=%d\n", rc); return 1; }
    rc = at_engine_init_weights(eng, 77ULL);
    if (rc != AT_OK) { at_engine_destroy(eng); return 1; }
    int32_t id = 7, tg = 11;
    AtStepMetrics m;
    memset(&m, 0, sizeof(m));
    rc = at_engine_step_pretrain(eng, &id, &tg, 1, 1e-3f, 1, &m);
    if (rc != AT_OK || !isfinite(m.loss) || !isfinite(m.grad_norm) || m.optim_step != 1ULL) {
        fprintf(stderr, "[FAIL] h64_dh128_qkn_m1 step rc=%d loss=%f step=%llu\n", rc, m.loss, (unsigned long long)m.optim_step);
        at_engine_destroy(eng);
        return 1;
    }
    /* Verify grad_slab is strictly zeroed after commit (catches NaN via !(g == 0.0f)) */
    size_t n_logical = 256 * 64 + (3 * 128 * 64 + 64 * 128 + 2 * 128 * 64 + 64 * 128) + (64 + 64 + 128 + 128) + 64;
    float *g = (float *)malloc(n_logical * sizeof(float));
    rc = at_engine_dump_grads_f32(eng, g, n_logical);
    if (rc != AT_OK) { fprintf(stderr, "[FAIL] dump_grads rc=%d\n", rc); free(g); at_engine_destroy(eng); return 1; }
    size_t nonzero_cnt = 0;
    for (size_t i = 0; i < n_logical; ++i) {
        if (!(g[i] == 0.0f)) {
            nonzero_cnt++;
        }
    }
    free(g);
    at_engine_destroy(eng);
    if (nonzero_cnt != 0) {
        fprintf(stderr, "[FAIL] h64_dh128_qkn_m1 post-commit nonzero/nan grad elems=%zu\n", nonzero_cnt);
        return 1;
    }
    printf("[PASS] %-28s loss=%.5f gnorm=%.4f post_commit_nonzero=0\n", "h64_dh128_qkn_m1_zero_grad", m.loss, m.grad_norm);
    return 0;
}

static int run_fp8_suite(int force_eager) {
    /* Probe whether this GPU supports Hopper FP8 (sm_90+):
     * On sm_80, at_engine_create(use_fp8=1) MUST fail closed with AT_ERR_UNSUPPORTED.
     * On sm_90+, verify Pretrain (none & full+K2+det replay), LoRA SFT, and GRPO. */
    AtConfig cfg;
    AtArenaPlan plan;
    AtEngine *eng = NULL;
    fill_tiny_cfg(&cfg, AT_MODE_PRETRAIN, 2, 64, 1, 0, AT_CKPT_NONE, force_eager ? 0 : 1, 0, 64, 0, 1, 512);
    cfg.use_fp8 = 1;
    int32_t rc = at_compute_plan(&cfg, &plan);
    if (rc != AT_OK) { fprintf(stderr, "[FAIL] fp8 plan rc=%d\n", rc); return 1; }
    rc = at_engine_create(&cfg, &plan, &eng);
    if (rc == AT_ERR_UNSUPPORTED) {
        printf("[PASS] %-28s fail-closed AT_ERR_UNSUPPORTED on sm<90\n", "fp8_non_hopper_guard");
        return 0;
    }
    if (rc != AT_OK) { fprintf(stderr, "[FAIL] fp8 create rc=%d\n", rc); return 1; }
    at_engine_destroy(eng);

    struct {
        const char *name;
        int mode, B, T, K, r, ckpt, graph, det, dh, qkn, tie;
    } cases[7] = {
        {"fp8_pretrain_d64_none_g1",    AT_MODE_PRETRAIN, 2, 64, 1,  0, AT_CKPT_NONE,       1, 0,  64, 0, 1},
        {"fp8_pretrain_d64_none_k2",    AT_MODE_PRETRAIN, 2, 64, 2,  0, AT_CKPT_NONE,       1, 1,  64, 1, 0},
        {"fp8_pretrain_d128_full_k2_d", AT_MODE_PRETRAIN, 2, 64, 2,  0, AT_CKPT_FULL_LAYER, 1, 1, 128, 1, 0},
        {"fp8_lora_d128_r16_full_g1",   AT_MODE_LORA_SFT, 2, 64, 1, 16, AT_CKPT_FULL_LAYER, 1, 0, 128, 0, 0},
        {"fp8_lora_d64_r8_none_g1",     AT_MODE_LORA_SFT, 2, 64, 1,  8, AT_CKPT_NONE,       1, 0,  64, 0, 1},
        {"fp8_grpo_d128_r16_full_g1",   AT_MODE_GRPO,     4, 64, 1, 16, AT_CKPT_FULL_LAYER, 1, 0, 128, 0, 0},
        {"fp8_grpo_d64_r8_none_g1",     AT_MODE_GRPO,     4, 64, 1,  8, AT_CKPT_NONE,       1, 0,  64, 0, 0},
    };
    for (int ci = 0; ci < 7; ++ci) {
        fill_tiny_cfg(&cfg, cases[ci].mode, cases[ci].B, cases[ci].T, cases[ci].K, cases[ci].r,
                      cases[ci].ckpt, force_eager ? 0 : cases[ci].graph, cases[ci].det, cases[ci].dh, cases[ci].qkn, cases[ci].tie, 512);
        cfg.use_fp8 = 1;
        rc = at_compute_plan(&cfg, &plan);
        if (rc != AT_OK) { fprintf(stderr, "[FAIL] %s plan rc=%d\n", cases[ci].name, rc); return 1; }
        rc = at_engine_create(&cfg, &plan, &eng);
        if (rc != AT_OK) { fprintf(stderr, "[FAIL] %s create rc=%d\n", cases[ci].name, rc); return 1; }
        rc = at_engine_init_weights(eng, 42ULL);
        if (rc != AT_OK) { fprintf(stderr, "[FAIL] %s init rc=%d\n", cases[ci].name, rc); at_engine_destroy(eng); return 1; }
        size_t N = (size_t)cases[ci].K * (size_t)cases[ci].B * (size_t)cases[ci].T;
        int32_t *ids = (int32_t *)malloc(N * sizeof(int32_t));
        int32_t *tgts = (int32_t *)malloc(N * sizeof(int32_t));
        float *lpo = (float *)malloc(N * sizeof(float));
        float *adv = (float *)malloc(N * sizeof(float));
        for (size_t i = 0; i < N; ++i) {
            ids[i] = (int32_t)((i * 13u + 3u) % 512u);
            tgts[i] = ((i % 7u) == 0u) ? -100 : (int32_t)((i * 17u + 5u) % 512u);
            lpo[i] = -6.0f;
            adv[i] = ((i & 1u) == 0u) ? 0.5f : -0.5f;
        }
        AtStepMetrics m;
        memset(&m, 0, sizeof(m));
        for (int s = 0; s < 3; ++s) {
            if (cases[ci].mode == AT_MODE_PRETRAIN)
                rc = at_engine_step_pretrain(eng, ids, tgts, N, 1e-3f, (s == 2) ? 1 : 0, &m);
            else if (cases[ci].mode == AT_MODE_LORA_SFT)
                rc = at_engine_step_lora_sft(eng, ids, tgts, N, 1e-3f, (s == 2) ? 1 : 0, &m);
            else
                rc = at_engine_step_grpo(eng, ids, tgts, lpo, adv, N, 1e-3f, (s == 2) ? 1 : 0, &m);
            if (rc != AT_OK) {
                fprintf(stderr, "[FAIL] %s step %d rc=%d\n", cases[ci].name, s, rc);
                free(ids); free(tgts); free(lpo); free(adv); at_engine_destroy(eng); return 1;
            }
        }
        if (!isfinite(m.loss) || !isfinite(m.grad_norm) || m.optim_step != 3ULL || m.step_skipped != 0u) {
            fprintf(stderr, "[FAIL] %s bad metrics loss=%f gnorm=%f step=%llu skip=%u\n",
                    cases[ci].name, m.loss, m.grad_norm, (unsigned long long)m.optim_step, m.step_skipped);
            free(ids); free(tgts); free(lpo); free(adv); at_engine_destroy(eng); return 1;
        }
        if (cases[ci].det) {
            double loss_a = m.loss, gnorm_a = m.grad_norm;
            rc = at_engine_init_weights(eng, 42ULL);
            if (rc != AT_OK) { free(ids); free(tgts); free(lpo); free(adv); at_engine_destroy(eng); return 1; }
            for (int s = 0; s < 3; ++s) {
                rc = at_engine_step_pretrain(eng, ids, tgts, N, 1e-3f, (s == 2) ? 1 : 0, &m);
                if (rc != AT_OK) { free(ids); free(tgts); free(lpo); free(adv); at_engine_destroy(eng); return 1; }
            }
            if (m.loss != loss_a || m.grad_norm != gnorm_a) {
                fprintf(stderr, "[FAIL] %s det replay mismatch: %.9f vs %.9f\n", cases[ci].name, m.loss, loss_a);
                free(ids); free(tgts); free(lpo); free(adv); at_engine_destroy(eng); return 1;
            }
        }
        printf("[PASS] %-28s loss=%.5f gnorm=%.4f step=%llu slab=%.2f MiB\n",
               cases[ci].name, m.loss, m.grad_norm, (unsigned long long)m.optim_step,
               (double)plan.total_slab_bytes / (1024.0 * 1024.0));
        free(ids); free(tgts); free(lpo); free(adv);
        at_engine_destroy(eng);
    }
    return 0;
}

int main(int argc, char **argv) {
    int fails = 0;
    if (argc > 1 && strcmp(argv[1], "--fp8-eager") == 0) {
        fails += run_fp8_suite(1);
        if (fails == 0) printf("[SMOKE] FP8 EAGER SUITE PASSED\n");
        return fails ? 1 : 0;
    }
    fails += run_case("pretrain_d64_none_graph_K1",   AT_MODE_PRETRAIN, 2, 65, 1, 0, AT_CKPT_NONE,       1, 0, 64,  0, 1, 1003);
    fails += run_case("pretrain_d128_full_det_qkn_K2", AT_MODE_PRETRAIN, 2, 63, 2, 0, AT_CKPT_FULL_LAYER, 1, 1, 128, 1, 0, 512);
    fails += run_case("lora_d64_r8_none_graph_K1",    AT_MODE_LORA_SFT, 2, 64, 1, 8, AT_CKPT_NONE,       1, 0, 64,  0, 1, 512);
    fails += run_case("lora_d128_r16_full_det_K2",    AT_MODE_LORA_SFT, 2, 65, 2, 16, AT_CKPT_FULL_LAYER, 1, 1, 128, 0, 0, 512);
    fails += run_case("grpo_d64_r8_full_graph_K1",    AT_MODE_GRPO,     4, 64, 1, 8, AT_CKPT_FULL_LAYER, 1, 0, 64,  0, 0, 512);
    fails += run_case("grpo_d128_r16_none_det_K1",    AT_MODE_GRPO,     4, 65, 1, 16, AT_CKPT_NONE,      0, 1, 128, 1, 0, 512);
    fails += run_boundary_h64_dh128_qkn_m1();
    fails += run_ffi_smoke();
    fails += run_fp8_suite(0);
    if (fails == 0) printf("[SMOKE] ALL 9 SUITES PASSED\n");
    return fails ? 1 : 0;
}
