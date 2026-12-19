/* Lightweight 1-pass Gate M racecheck harness covering 100% of SMEM kernels
 * (SigLIP direct FA2 + MAP attn + LayerNorm; Qwen ViT FA2<80> + LLM FA2<128> +
 * Paged GQA Split-KV + RMSNorm + Greedy Stage1/2 + Q18.110 Top-P Sampler). */
#include "alien_vlm_cuda.h"
#include <cuda_bf16.h>
#include <cuda_runtime.h>
#include <cstdio>
#include <cstdlib>
#include <vector>

#define CHECK_OK(x) do { int _rc = (x); if (_rc != VLM_OK) { fprintf(stderr, "FAIL %s -> %d (%s)\n", #x, _rc, err.msg); exit(1); } } while (0)

int main(int argc, char **argv) {
    if (argc < 3) { fprintf(stderr, "usage: %s <qwen_dir> <siglip_dir>\n", argv[0]); return 2; }
    VlmError err{};

    /* 1. SigLIP B=2 pass (k_vlm_flash_siglip_direct_bf16 + k_vlm_siglip_map_attn + k_vlm_layernorm) */
    {
        VlmModelConfig cfg = vlm_preset_siglip_so400m_384();
        VlmEngine *eng = nullptr;
        CHECK_OK(vlm_engine_create(0, &cfg, nullptr, &eng, &err));
        CHECK_OK(vlm_engine_load_model_dir(eng, argv[2], &err));
        std::vector<uint8_t> rgb(2 * 384 * 384 * 3, 128);
        std::vector<__nv_bfloat16> out(2 * 1152);
        VlmMediaDesc md[2] = {
            { VLM_MEDIA_IMAGE, 384, 384, 384, 384, 1, 1.0f, 0 },
            { VLM_MEDIA_IMAGE, 384, 384, 384, 384, 1, 1.0f, 0 }
        };
        VlmBufSpan sp_rgb{ rgb.data(), rgb.size(), VLM_MEM_HOST, 0 };
        VlmBufSpan sp_out{ out.data(), out.size() * sizeof(__nv_bfloat16), VLM_MEM_HOST, 0 };
        VlmEncodeRequest ereq{ 2, 0, md, &sp_rgb, &sp_out };
        VlmVisManifest man{};
        CHECK_OK(vlm_engine_encode_images(eng, &ereq, &man, &err));
        vlm_engine_destroy(eng);
        printf("[PASS] racecheck SigLIP B=2\n");
    }

    /* 2. Qwen2.5-VL-7B pass (ViT FA2<80> + LLM FA2<128> + Paged GQA + Greedy + Stochastic Top-P) */
    {
        VlmModelConfig cfg = vlm_preset_qwen25_vl_7b(VLM_PREC_BF16);
        VlmEngine *eng = nullptr;
        CHECK_OK(vlm_engine_create(0, &cfg, nullptr, &eng, &err));
        CHECK_OK(vlm_engine_load_model_dir(eng, argv[1], &err));
        std::vector<uint8_t> rgb(112 * 112 * 3, 96);
        VlmMediaDesc md{ VLM_MEDIA_IMAGE, 112, 112, 112, 112, 1, 1.0f, 0 };
        VlmBufSpan sp_rgb{ rgb.data(), rgb.size(), VLM_MEM_HOST, 0 };
        VlmEncodeRequest ereq{ 1, 0, &md, &sp_rgb, nullptr };
        VlmVisManifest man{};
        CHECK_OK(vlm_engine_encode_images(eng, &ereq, &man, &err));

        VlmSeqHandle h{};
        CHECK_OK(vlm_seq_alloc(eng, 256, 42, &h, &err));
        int32_t ids[24];
        for (int i = 0; i < 24; ++i) ids[i] = 100;
        for (int i = 0; i < 16; ++i) ids[3 + i] = 151655;
        int32_t ft = 0; uint32_t rs = 0;
        VlmPrefillRow row{ &h, 24, 0, 1, 0, &man.entries[0] };
        VlmBufSpan sp_ids{ ids, sizeof(ids), VLM_MEM_HOST, 0 }, sp_ft{ &ft, 4, VLM_MEM_HOST, 0 }, sp_rs{ &rs, 4, VLM_MEM_HOST, 0 };
        VlmPrefillRequest preq{ 1, 1, 1, 0, 0.0f, 1.0f, man.vis_epoch, nullptr, nullptr, &row, &sp_ids, &sp_ft, nullptr, &sp_rs };
        CHECK_OK(vlm_engine_prefill(eng, &preq, &err));

        int32_t dt[4] = {}; uint32_t ol = 0;
        const VlmSeqHandle *sptr[1] = { &h };
        VlmBufSpan sp_dt{ dt, sizeof(dt), VLM_MEM_HOST, 0 }, sp_ol{ &ol, 4, VLM_MEM_HOST, 0 };
        /* Step 1: Greedy (k_vlm_greedy_stage1/2 + k_vlm_paged_gqa_split) */
        VlmDecodeRequest dreq1{ 1, 1, 1, 0, 0.0f, 1.0f, sptr, &sp_dt, &sp_ol, &sp_rs };
        CHECK_OK(vlm_engine_decode(eng, &dreq1, &err));
        /* Step 2: Stochastic top-p (k_vlm_sample_step Q18.110 radix!) */
        VlmDecodeRequest dreq2{ 1, 1, 0, 0, 0.8f, 0.9f, sptr, &sp_dt, &sp_ol, &sp_rs };
        CHECK_OK(vlm_engine_decode(eng, &dreq2, &err));

        CHECK_OK(vlm_seq_free(eng, &h, &err));
        vlm_engine_destroy(eng);
        printf("[PASS] racecheck Qwen2.5-VL-7B (ViT + Prefill + Greedy + Top-P Decode)\n");
    }
    return 0;
}
