/* Wave 1 A100 Benchmark Driver for AlienVLM (W1..W6, GPU 0 only). */
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <cmath>
#include <algorithm>
#include <chrono>
#include <vector>
#include <cuda_bf16.h>
#include <cuda_runtime.h>
#include "alien_vlm_cuda.h"

static double now_ms() {
    using clk = std::chrono::steady_clock;
    return std::chrono::duration<double, std::milli>(clk::now().time_since_epoch()).count();
}
static double median(std::vector<double> v) {
    std::sort(v.begin(), v.end());
    size_t n = v.size();
    return (n & 1) ? v[n / 2] : 0.5 * (v[n / 2 - 1] + v[n / 2]);
}

static void bench_qwen_row(VlmEngine *eng, const char *label, int num_imgs, int H_in, int W_in, int H_out, int W_out, int iters) {
    VlmError err{};
    std::vector<VlmMediaDesc> md(num_imgs);
    size_t total_rgb = 0;
    uint32_t total_vis = 0;
    for (int i = 0; i < num_imgs; ++i) {
        md[i] = { VLM_MEDIA_IMAGE, (uint32_t)H_in, (uint32_t)W_in, (uint32_t)H_out, (uint32_t)W_out, 1, 1.0f, 0 };
        total_rgb += (size_t)H_in * W_in * 3;
        total_vis += (uint32_t)((H_out / 28) * (W_out / 28));
    }
    std::vector<uint8_t> rgb(total_rgb, 127);
    /* Build prompt: 10 text prefix + [img_pad * vis_m, sep] * num_imgs + 16 text suffix */
    std::vector<int32_t> ids;
    for (int i = 0; i < 10; ++i) ids.push_back(100 + i);
    for (int m = 0; m < num_imgs; ++m) {
        uint32_t vm = (uint32_t)((H_out / 28) * (W_out / 28));
        ids.push_back(151652);
        for (uint32_t k = 0; k < vm; ++k) ids.push_back(151655);
        ids.push_back(151653);
    }
    for (int i = 0; i < 16; ++i) ids.push_back(200 + i);

    VlmBufSpan sp_rgb{ rgb.data(), rgb.size(), VLM_MEM_HOST, 0 };
    VlmEncodeRequest ereq{ (uint32_t)num_imgs, VLM_OPT_NONE, md.data(), &sp_rgb, nullptr };
    VlmVisManifest man{};

    std::vector<double> t_vit, t_ttft, t_dec, t_e2e;
    for (int it = -3; it < iters; ++it) {
        /* Vary 1 pixel per iteration to match fresh-image rule */
        rgb[0] = (uint8_t)((it + 10) & 255);
        double t0 = now_ms();
        int rc = vlm_engine_encode_images(eng, &ereq, &man, &err);
        if (rc != VLM_OK) { fprintf(stderr, "%s enc err %d: %s\n", label, rc, err.msg); exit(1); }
        double t1 = now_ms();

        VlmSeqHandle seq{};
        if (vlm_seq_alloc(eng, (uint32_t)(ids.size() + 128), 42ULL, &seq, &err) != VLM_OK) exit(1);
        VlmPrefillRow row{ &seq, (uint32_t)ids.size(), 0, (uint32_t)num_imgs, 0, man.entries };
        int32_t ftok = 0; uint32_t rst = 0;
        VlmBufSpan sp_ids{ ids.data(), ids.size() * 4, VLM_MEM_HOST, 0 };
        VlmBufSpan sp_ft{ &ftok, 4, VLM_MEM_HOST, 0 };
        VlmBufSpan sp_rs{ &rst, 4, VLM_MEM_HOST, 0 };
        VlmPrefillRequest preq{ 1, 1, 1, VLM_OPT_NONE, 0.0f, 1.0f, man.vis_epoch, nullptr, nullptr, &row, &sp_ids, &sp_ft, nullptr, &sp_rs };
        if (vlm_engine_prefill(eng, &preq, &err) != VLM_OK) { fprintf(stderr, "%s pre err: %s\n", label, err.msg); exit(1); }
        double t2 = now_ms();

        int32_t dtoks[63]; uint32_t olen = 0;
        const VlmSeqHandle *seqs[1] = { &seq };
        VlmBufSpan sp_dt{ dtoks, sizeof(dtoks), VLM_MEM_HOST, 0 };
        VlmBufSpan sp_ol{ &olen, 4, VLM_MEM_HOST, 0 };
        VlmDecodeRequest dreq{ 1, 63, 1, VLM_OPT_NONE, 0.0f, 1.0f, seqs, &sp_dt, &sp_ol, &sp_rs };
        if (vlm_engine_decode(eng, &dreq, &err) != VLM_OK) { fprintf(stderr, "%s dec err: %s\n", label, err.msg); exit(1); }
        double t3 = now_ms();
        vlm_seq_free(eng, &seq, &err);
        if (olen != 63 || rst != VLM_ROW_OK) { fprintf(stderr, "%s bad olen=%u rst=%u\n", label, olen, rst); exit(1); }
        if (it >= 0) {
            t_vit.push_back(t1 - t0);
            t_ttft.push_back(t2 - t0);
            t_dec.push_back(t3 - t2);
            t_e2e.push_back(t3 - t0);
        }
    }
    double m_vit = median(t_vit), m_ttft = median(t_ttft), m_dec = median(t_dec), m_e2e = median(t_e2e);
    printf("%-14s | ViT=%6.2f ms | TTFT=%6.2f ms | Dec63=%6.2f ms (%6.1f tok/s) | E2E=%7.2f ms\n",
           label, m_vit, m_ttft, m_dec, 63000.0 / m_dec, m_e2e);
}

int main(int argc, char **argv) {
    const char *qdir = (argc > 1) ? argv[1] : "./models/Qwen2.5-VL-7B-Instruct";
    const char *sdir = (argc > 2) ? argv[2] : "./models/siglip-so400m-patch14-384";
    VlmError err{};
    /* Qwen2.5-VL-7B W1..W5 */
    {
        VlmModelConfig cfg = vlm_preset_qwen25_vl_7b(VLM_PREC_BF16);
        VlmEngine *eng = nullptr;
        if (vlm_engine_create(0, &cfg, nullptr, &eng, &err) != VLM_OK) { fprintf(stderr, "q create: %s\n", err.msg); return 1; }
        if (vlm_engine_load_model_dir(eng, qdir, &err) != VLM_OK) { fprintf(stderr, "q load: %s\n", err.msg); return 1; }
        bench_qwen_row(eng, "W1 448x448",   1,  448,  448,  448,  448, 10);
        bench_qwen_row(eng, "W2 1024x1024", 1, 1024, 1024, 1036, 1036, 10);
        bench_qwen_row(eng, "W3 1024x1536", 1, 1024, 1536, 1036, 1540, 10);
        bench_qwen_row(eng, "W4 4x448",     4,  448,  448,  448,  448, 10);
        /* W5: Batched B=8 Qwen ViT 448x448 */
        std::vector<VlmMediaDesc> md8(8, VlmMediaDesc{ VLM_MEDIA_IMAGE, 448, 448, 448, 448, 1, 1.0f, 0 });
        std::vector<uint8_t> rgb8(8ULL * 448 * 448 * 3, 127);
        VlmBufSpan sp8{ rgb8.data(), rgb8.size(), VLM_MEM_HOST, 0 };
        VlmEncodeRequest r8{ 8, VLM_OPT_NONE, md8.data(), &sp8, nullptr };
        VlmVisManifest m8{};
        std::vector<double> t5;
        for (int it = -3; it < 15; ++it) {
            rgb8[0] = (uint8_t)(it + 10);
            double t0 = now_ms();
            if (vlm_engine_encode_images(eng, &r8, &m8, &err) != VLM_OK) exit(1);
            double t1 = now_ms();
            if (it >= 0) t5.push_back(t1 - t0);
        }
        double m5 = median(t5);
        printf("%-14s | B=8 ViT=%6.2f ms (%6.1f img/s)\n", "W5 Qwen B=8", m5, 8000.0 / m5);
        vlm_engine_destroy(eng);
    }
    /* SigLIP-SO400M W6 (B=1 & B=16) */
    {
        VlmModelConfig cfg = vlm_preset_siglip_so400m_384();
        VlmEngine *eng = nullptr;
        if (vlm_engine_create(0, &cfg, nullptr, &eng, &err) != VLM_OK) { fprintf(stderr, "s create: %s\n", err.msg); return 1; }
        if (vlm_engine_load_model_dir(eng, sdir, &err) != VLM_OK) { fprintf(stderr, "s load: %s\n", err.msg); return 1; }
        for (int B : {1, 16}) {
            std::vector<VlmMediaDesc> md(B, VlmMediaDesc{ VLM_MEDIA_IMAGE, 384, 384, 384, 384, 1, 1.0f, 0 });
            std::vector<uint8_t> rgb((size_t)B * 384 * 384 * 3, 127);
            std::vector<__nv_bfloat16> out((size_t)B * 1152);
            VlmBufSpan si{ rgb.data(), rgb.size(), VLM_MEM_HOST, 0 };
            VlmBufSpan so{ out.data(), out.size() * 2, VLM_MEM_HOST, 0 };
            VlmEncodeRequest r{ (uint32_t)B, VLM_OPT_NONE, md.data(), &si, &so };
            VlmVisManifest m{};
            std::vector<double> ts;
            for (int it = -3; it < 15; ++it) {
                rgb[0] = (uint8_t)(it + 10);
                double t0 = now_ms();
                if (vlm_engine_encode_images(eng, &r, &m, &err) != VLM_OK) exit(1);
                double t1 = now_ms();
                if (it >= 0) ts.push_back(t1 - t0);
            }
            double ms = median(ts);
            printf("W6 SigLIP B=%-2d | Lat=%6.2f ms (%6.1f img/s)\n", B, ms, (double)B * 1000.0 / ms);
        }
        vlm_engine_destroy(eng);
    }
    return 0;
}
