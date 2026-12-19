/* Live Numerical Parity & Correctness Harness for AlienVLM (GPU 0 only).
 * Compares AlienVLM visual embeddings, prefill logits, & greedy decode trajectory
 * against binary golden tensors dumped from pinned HuggingFace Transformers.
 */
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <cmath>
#include <vector>
#include <cuda_bf16.h>
#include <cuda_runtime.h>
#include "alien_vlm_cuda.h"

static void dump_f32(const char *path, const float *p, size_t n) {
    FILE *f = fopen(path, "wb");
    if (!f) { perror(path); exit(1); }
    if (fwrite(p, sizeof(float), n, f) != n) { fprintf(stderr, "short write %s\n", path); exit(1); }
    fclose(f);
}
static void dump_i32(const char *path, const int32_t *p, size_t n) {
    FILE *f = fopen(path, "wb");
    if (!f) { perror(path); exit(1); }
    if (fwrite(p, sizeof(int32_t), n, f) != n) { fprintf(stderr, "short write %s\n", path); exit(1); }
    fclose(f);
}
static std::vector<uint8_t> load_u8(const char *path) {
    FILE *f = fopen(path, "rb");
    if (!f) { perror(path); exit(1); }
    if (fseek(f, 0, SEEK_END) != 0) exit(1);
    long sz = ftell(f);
    if (sz < 0) exit(1);
    if (fseek(f, 0, SEEK_SET) != 0) exit(1);
    std::vector<uint8_t> v((size_t)sz);
    if (sz > 0 && fread(v.data(), 1, (size_t)sz, f) != (size_t)sz) { fprintf(stderr, "short read %s\n", path); exit(1); }
    fclose(f); return v;
}
static std::vector<int32_t> load_i32(const char *path) {
    auto b = load_u8(path);
    if (b.empty() || (b.size() % 4u) != 0u) { fprintf(stderr, "invalid i32 fixture %s (%zu B)\n", path, b.size()); exit(1); }
    std::vector<int32_t> v(b.size() / 4u);
    memcpy(v.data(), b.data(), b.size());
    return v;
}

int main(int argc, char **argv) {
    if (argc < 4) { fprintf(stderr, "Usage: %s siglip|qwen <model_dir> <work_dir>\n", argv[0]); return 2; }
    const char *mode = argv[1], *mdir = argv[2], *wdir = argv[3];
    VlmError err{};
    if (strcmp(mode, "siglip") == 0) {
        VlmModelConfig cfg = vlm_preset_siglip_so400m_384();
        VlmEngine *eng = nullptr;
        if (vlm_engine_create(0, &cfg, nullptr, &eng, &err) != VLM_OK) { fprintf(stderr, "create: %s\n", err.msg); return 1; }
        if (vlm_engine_load_model_dir(eng, mdir, &err) != VLM_OK) { fprintf(stderr, "load: %s\n", err.msg); return 1; }
        char p[512]; snprintf(p, sizeof(p), "%s/siglip_rgb_b16.bin", wdir);
        auto rgb = load_u8(p);
        const size_t full_need = (size_t)16 * 384 * 384 * 3;
        if (rgb.size() != full_need) {
            fprintf(stderr, "siglip fixture length mismatch: got=%zu want=%zu\n", rgb.size(), full_need);
            return 1;
        }
        for (int B : {1, 16}) {
            std::vector<VlmMediaDesc> md(B);
            for (int i = 0; i < B; ++i) md[i] = { VLM_MEDIA_IMAGE, 384, 384, 384, 384, 1, 1.0f, 0 };
            size_t need = (size_t)B * 384 * 384 * 3;
            std::vector<__nv_bfloat16> out_bf16((size_t)B * 1152);
            VlmBufSpan in_sp{ rgb.data(), need, VLM_MEM_HOST, 0 };
            VlmBufSpan out_sp{ out_bf16.data(), out_bf16.size() * 2, VLM_MEM_HOST, 0 };
            VlmEncodeRequest req{ (uint32_t)B, VLM_OPT_NONE, md.data(), &in_sp, &out_sp };
            VlmVisManifest man{};
            int rc = vlm_engine_encode_images(eng, &req, &man, &err);
            if (rc != VLM_OK) { fprintf(stderr, "siglip B=%d err %d: %s\n", B, rc, err.msg); return 1; }
            std::vector<float> out_f32((size_t)B * 1152);
            for (size_t i = 0; i < out_f32.size(); ++i) out_f32[i] = __bfloat162float(out_bf16[i]);
            snprintf(p, sizeof(p), "%s/alien_siglip_b%d.bin", wdir, B);
            dump_f32(p, out_f32.data(), out_f32.size());
            printf("[OK] AlienVLM SigLIP B=%d encoded (%zu floats)\n", B, out_f32.size());
        }
        vlm_engine_destroy(eng);
        return 0;
    }
    if (strcmp(mode, "qwen") == 0) {
        VlmModelConfig cfg = vlm_preset_qwen25_vl_7b(VLM_PREC_BF16);
        VlmEngine *eng = nullptr;
        if (vlm_engine_create(0, &cfg, nullptr, &eng, &err) != VLM_OK) { fprintf(stderr, "create: %s\n", err.msg); return 1; }
        if (vlm_engine_load_model_dir(eng, mdir, &err) != VLM_OK) { fprintf(stderr, "load: %s\n", err.msg); return 1; }
        /* Case 1: 448x448 still image full E2E (ViT + prefill logits + greedy decode with matched EOS) */
        char p[512];
        snprintf(p, sizeof(p), "%s/qwen_img448_rgb.bin", wdir); auto rgb448 = load_u8(p);
        snprintf(p, sizeof(p), "%s/qwen_img448_ids.bin", wdir); auto ids448 = load_i32(p);
        if (rgb448.size() != (size_t)448 * 448 * 3) { fprintf(stderr, "bad rgb448 size %zu\n", rgb448.size()); return 1; }
        VlmMediaDesc md448{ VLM_MEDIA_IMAGE, 448, 448, 448, 448, 1, 1.0f, 0 };
        std::vector<__nv_bfloat16> vis448(256 * 3584);
        VlmBufSpan sp_rgb{ rgb448.data(), rgb448.size(), VLM_MEM_HOST, 0 };
        VlmBufSpan sp_vis{ vis448.data(), vis448.size() * 2, VLM_MEM_HOST, 0 };
        VlmEncodeRequest ereq{ 1, VLM_OPT_NONE, &md448, &sp_rgb, &sp_vis };
        VlmVisManifest man{};
        if (vlm_engine_encode_images(eng, &ereq, &man, &err) != VLM_OK) { fprintf(stderr, "enc448: %s\n", err.msg); return 1; }
        std::vector<float> vis_f32(vis448.size());
        for (size_t i = 0; i < vis448.size(); ++i) vis_f32[i] = __bfloat162float(vis448[i]);
        snprintf(p, sizeof(p), "%s/alien_qwen448_vis.bin", wdir); dump_f32(p, vis_f32.data(), vis_f32.size());

        VlmSeqHandle seq{};
        if (vlm_seq_alloc(eng, 1024, 42ULL, &seq, &err) != VLM_OK) { fprintf(stderr, "alloc: %s\n", err.msg); return 1; }
        VlmPrefillRow row{ &seq, (uint32_t)ids448.size(), 0, 1, 0, &man.entries[0] };
        int32_t first_tok = -1; uint32_t row_st = 99;
        std::vector<float> logits(cfg.vocab_size);
        VlmBufSpan sp_ids{ ids448.data(), ids448.size() * 4, VLM_MEM_HOST, 0 };
        VlmBufSpan sp_ft{ &first_tok, 4, VLM_MEM_HOST, 0 };
        VlmBufSpan sp_lg{ logits.data(), logits.size() * 4, VLM_MEM_HOST, 0 };
        VlmBufSpan sp_rs{ &row_st, 4, VLM_MEM_HOST, 0 };
        /* ignore_eos = 0 matches HF greedy generate(do_sample=False, max_new_tokens=64). */
        VlmPrefillRequest preq{ 1, 1, 0, VLM_OPT_NONE, 0.0f, 1.0f, man.vis_epoch, nullptr, nullptr, &row, &sp_ids, &sp_ft, &sp_lg, &sp_rs };
        if (vlm_engine_prefill(eng, &preq, &err) != VLM_OK || (row_st != VLM_ROW_OK && row_st != VLM_ROW_EOS)) {
            fprintf(stderr, "prefill failed (row_st=%u): %s\n", row_st, err.msg); return 1;
        }
        snprintf(p, sizeof(p), "%s/alien_qwen448_logits.bin", wdir); dump_f32(p, logits.data(), logits.size());

        std::vector<int32_t> all_toks;
        all_toks.push_back(first_tok);
        if (row_st == VLM_ROW_OK) {
            std::vector<int32_t> dec_toks(63, -1); uint32_t out_len = 0;
            const VlmSeqHandle *seqs[1] = { &seq };
            VlmBufSpan sp_dt{ dec_toks.data(), dec_toks.size() * 4, VLM_MEM_HOST, 0 };
            VlmBufSpan sp_ol{ &out_len, 4, VLM_MEM_HOST, 0 };
            VlmDecodeRequest dreq{ 1, 63, 0, VLM_OPT_NONE, 0.0f, 1.0f, seqs, &sp_dt, &sp_ol, &sp_rs };
            if (vlm_engine_decode(eng, &dreq, &err) != VLM_OK || (row_st != VLM_ROW_OK && row_st != VLM_ROW_EOS)) {
                fprintf(stderr, "decode failed (row_st=%u out_len=%u): %s\n", row_st, out_len, err.msg); return 1;
            }
            if (out_len == 0u || out_len > 63u) {
                fprintf(stderr, "invalid decode out_len=%u (expected 1..63)\n", out_len); return 1;
            }
            if (out_len < 63u && row_st != VLM_ROW_EOS) {
                fprintf(stderr, "short decode out_len=%u without EOS (row_st=%u)\n", out_len, row_st); return 1;
            }
            for (uint32_t i = 0; i < out_len; ++i) all_toks.push_back(dec_toks[i]);
        }
        snprintf(p, sizeof(p), "%s/alien_qwen448_toks64.bin", wdir); dump_i32(p, all_toks.data(), all_toks.size());
        printf("[OK] AlienVLM Qwen2.5-VL-7B 448x448: first_tok=%d gen_len=%zu row_st=%u\n", first_tok, all_toks.size(), row_st);
        vlm_seq_free(eng, &seq, &err);

        /* Case 2: Asymmetric multi-window 224x448 (8x16 merged raster -> 128 tokens) verifying reverse_index! */
        snprintf(p, sizeof(p), "%s/qwen_img224x448_rgb.bin", wdir); auto rgb_asym = load_u8(p);
        if (rgb_asym.size() != (size_t)224 * 448 * 3) { fprintf(stderr, "bad rgb_asym size %zu\n", rgb_asym.size()); return 1; }
        VlmMediaDesc md_asym{ VLM_MEDIA_IMAGE, 224, 448, 224, 448, 1, 1.0f, 0 };
        std::vector<__nv_bfloat16> vis_asym(128 * 3584);
        VlmBufSpan sp_ra{ rgb_asym.data(), rgb_asym.size(), VLM_MEM_HOST, 0 };
        VlmBufSpan sp_va{ vis_asym.data(), vis_asym.size() * 2, VLM_MEM_HOST, 0 };
        VlmEncodeRequest ereq_a{ 1, VLM_OPT_NONE, &md_asym, &sp_ra, &sp_va };
        if (vlm_engine_encode_images(eng, &ereq_a, &man, &err) != VLM_OK) { fprintf(stderr, "enc_asym: %s\n", err.msg); return 1; }
        std::vector<float> va_f32(vis_asym.size());
        for (size_t i = 0; i < vis_asym.size(); ++i) va_f32[i] = __bfloat162float(vis_asym[i]);
        snprintf(p, sizeof(p), "%s/alien_qwen224x448_vis.bin", wdir); dump_f32(p, va_f32.data(), va_f32.size());
        printf("[OK] AlienVLM Qwen2.5-VL-7B 224x448 asymmetric reverse_index encoded\n");
        vlm_engine_destroy(eng);
        return 0;
    }
    return 2;
}
