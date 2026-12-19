/* Gate Z Driver: Independent 8-Hook Positive Control + Zero-Alloc Steady-State (GPU 0 only). */
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <dlfcn.h>
#include <vector>
#include <cuda.h>
#include <cuda_bf16.h>
#include <cuda_runtime.h>
#include "alien_vlm_cuda.h"

typedef void (*arm_fn)(int);
typedef uint64_t (*cnt_fn)(uint64_t *, uint64_t *, uint64_t *);
typedef void (*hook_fn)(uint64_t[8]);

static int verify_single_hook(arm_fn arm, hook_fn hfn, int idx, const char *name, const uint64_t h[8]) {
    (void)arm; (void)hfn;
    if (h[idx] < 1u) {
        fprintf(stderr, "[FAIL] Gate Z hook[%d] (%s) did not fire (count=%llu)\n",
                idx, name, (unsigned long long)h[idx]);
        return 1;
    }
    return 0;
}

int main(int argc, char **argv) {
    const char *qdir = (argc > 1) ? argv[1] : "./models/Qwen2.5-VL-7B-Instruct";
    const char *sdir = (argc > 2) ? argv[2] : "./models/siglip-so400m-patch14-384";
    arm_fn arm = (arm_fn)dlsym(RTLD_DEFAULT, "vlm_gate_z_arm");
    cnt_fn cnt = (cnt_fn)dlsym(RTLD_DEFAULT, "vlm_gate_z_counts");
    hook_fn hfn = (hook_fn)dlsym(RTLD_DEFAULT, "vlm_gate_z_hook_counts");
    if (!arm || !cnt || !hfn) { fprintf(stderr, "gate_z_preload.so not loaded!\n"); return 2; }

    /* Initialize primary CUDA context before arming so driver VMM handles exist. */
    if (cudaFree(nullptr) != cudaSuccess) { fprintf(stderr, "CUDA init failed\n"); return 1; }

    /* 1. Independent positive control for ALL 8 interposed allocation hooks! */
    const char *hnames[8] = {
        "cudaMalloc", "cudaMallocAsync", "cudaMallocManaged",
        "cudaHostAlloc", "cudaMallocHost",
        "cuMemAlloc_v2", "cuMemCreate", "cuMemMap"
    };
    uint64_t hc[8] = {0};

    /* [0] cudaMalloc */
    { void *p = nullptr; arm(1); if (cudaMalloc(&p, 256) != cudaSuccess) return 1; arm(0); hfn(hc); (void)cudaFree(p); if (verify_single_hook(arm, hfn, 0, hnames[0], hc)) return 1; }
    /* [1] cudaMallocAsync */
    { void *p = nullptr; arm(1); if (cudaMallocAsync(&p, 256, 0) != cudaSuccess) return 1; arm(0); hfn(hc); (void)cudaFreeAsync(p, 0); (void)cudaStreamSynchronize(0); if (verify_single_hook(arm, hfn, 1, hnames[1], hc)) return 1; }
    /* [2] cudaMallocManaged */
    { void *p = nullptr; arm(1); if (cudaMallocManaged(&p, 256, cudaMemAttachGlobal) != cudaSuccess) return 1; arm(0); hfn(hc); (void)cudaFree(p); if (verify_single_hook(arm, hfn, 2, hnames[2], hc)) return 1; }
    /* [3] cudaHostAlloc */
    { void *p = nullptr; arm(1); if (cudaHostAlloc(&p, 256, 0) != cudaSuccess) return 1; arm(0); hfn(hc); (void)cudaFreeHost(p); if (verify_single_hook(arm, hfn, 3, hnames[3], hc)) return 1; }
    /* [4] cudaMallocHost */
    { void *p = nullptr; arm(1); if (cudaMallocHost(&p, 256) != cudaSuccess) return 1; arm(0); hfn(hc); (void)cudaFreeHost(p); if (verify_single_hook(arm, hfn, 4, hnames[4], hc)) return 1; }
    /* [5] cuMemAlloc_v2 */
    { CUdeviceptr p = 0; arm(1); if (cuMemAlloc(&p, 256) != CUDA_SUCCESS) return 1; arm(0); hfn(hc); (void)cuMemFree(p); if (verify_single_hook(arm, hfn, 5, hnames[5], hc)) return 1; }
    /* [6] cuMemCreate & [7] cuMemMap (verified individually via VMM API) */
    {
        CUmemAllocationProp prop{};
        prop.type = CU_MEM_ALLOCATION_TYPE_PINNED;
        prop.location.type = CU_MEM_LOCATION_TYPE_DEVICE;
        prop.location.id = 0;
        size_t gran = 0;
        if (cuMemGetAllocationGranularity(&gran, &prop, CU_MEM_ALLOC_GRANULARITY_MINIMUM) != CUDA_SUCCESS || gran == 0) {
            fprintf(stderr, "[FAIL] Gate Z VMM granularity query failed\n"); return 1;
        }
        CUmemGenericAllocationHandle hdl = 0;
        CUdeviceptr va = 0;
        if (cuMemAddressReserve(&va, gran, 0, 0, 0) != CUDA_SUCCESS) return 1;
        arm(1);
        CUresult r_cr = cuMemCreate(&hdl, gran, &prop, 0);
        arm(0);
        hfn(hc);
        if (r_cr != CUDA_SUCCESS || verify_single_hook(arm, hfn, 6, hnames[6], hc)) { (void)cuMemAddressFree(va, gran); return 1; }
        arm(1);
        CUresult r_mp = cuMemMap(va, gran, 0, hdl, 0);
        arm(0);
        hfn(hc);
        if (r_mp == CUDA_SUCCESS) (void)cuMemUnmap(va, gran);
        (void)cuMemRelease(hdl);
        (void)cuMemAddressFree(va, gran);
        if (r_mp != CUDA_SUCCESS || verify_single_hook(arm, hfn, 7, hnames[7], hc)) return 1;
    }
    printf("[PASS] Gate Z positive control: all 8/8 hooks verified independently\n");

    VlmError err{};
    uint64_t d = 0, h = 0, dr = 0;
    /* 2. Qwen2.5-VL-7B steady-state zero-alloc across unseen shape + B=3 + stochastic B=8 */
    {
        VlmModelConfig cfg = vlm_preset_qwen25_vl_7b(VLM_PREC_BF16);
        VlmEngine *eng = nullptr;
        if (vlm_engine_create(0, &cfg, nullptr, &eng, &err) != VLM_OK) return 1;
        if (vlm_engine_load_model_dir(eng, qdir, &err) != VLM_OK) return 1;
        std::vector<uint8_t> rgb(448 * 448 * 3, 100);
        VlmMediaDesc md{ VLM_MEDIA_IMAGE, 448, 448, 448, 448, 1, 1.0f, 0 };
        VlmBufSpan sp_rgb{ rgb.data(), rgb.size(), VLM_MEM_HOST, 0 };
        VlmEncodeRequest ereq{ 1, 0, &md, &sp_rgb, nullptr };
        VlmVisManifest man{};
        if (vlm_engine_encode_images(eng, &ereq, &man, &err) != VLM_OK) return 1;
        VlmSeqHandle seqs[8];
        for (int b = 0; b < 8; ++b) if (vlm_seq_alloc(eng, 512, 100 + b, &seqs[b], &err) != VLM_OK) return 1;
        std::vector<int32_t> ids(280, 100);
        for (int i = 0; i < 256; ++i) ids[10 + i] = 151655;
        int32_t ft = 0; uint32_t rs = 0;
        VlmPrefillRow row{ &seqs[0], 280, 0, 1, 0, &man.entries[0] };
        VlmBufSpan sp_ids{ ids.data(), ids.size() * 4, VLM_MEM_HOST, 0 }, sp_ft{ &ft, 4, VLM_MEM_HOST, 0 }, sp_rs{ &rs, 4, VLM_MEM_HOST, 0 };
        VlmPrefillRequest preq{ 1, 1, 1, 0, 0.0f, 1.0f, man.vis_epoch, nullptr, nullptr, &row, &sp_ids, &sp_ft, nullptr, &sp_rs };
        if (vlm_engine_prefill(eng, &preq, &err) != VLM_OK) return 1;
        int32_t dt[64]; uint32_t ol = 0;
        const VlmSeqHandle *sptr[1] = { &seqs[0] };
        VlmBufSpan sp_dt{ dt, sizeof(dt), VLM_MEM_HOST, 0 }, sp_ol{ &ol, 4, VLM_MEM_HOST, 0 };
        VlmDecodeRequest dreq{ 1, 8, 1, 0, 0.0f, 1.0f, sptr, &sp_dt, &sp_ol, &sp_rs };
        if (vlm_engine_decode(eng, &dreq, &err) != VLM_OK) return 1;

        arm(1);
        VlmMediaDesc md_new{ VLM_MEDIA_IMAGE, 336, 336, 336, 336, 1, 1.0f, 0 };
        VlmBufSpan sp_r2{ rgb.data(), 336 * 336 * 3, VLM_MEM_HOST, 0 };
        VlmEncodeRequest ereq2{ 1, 0, &md_new, &sp_r2, nullptr };
        if (vlm_engine_encode_images(eng, &ereq2, &man, &err) != VLM_OK) return 1;
        int32_t ids3[3 * 37]; for (int i = 0; i < 3 * 37; ++i) ids3[i] = 100 + (i % 50);
        int32_t ft3[3]; uint32_t rs3[3]; uint32_t ol3[3]; int32_t dt3[3 * 8];
        VlmPrefillRow rows3[3] = { {&seqs[1], 37, 0, 0, 0, nullptr}, {&seqs[2], 37, 0, 0, 0, nullptr}, {&seqs[3], 37, 0, 0, 0, nullptr} };
        VlmBufSpan si3{ ids3, sizeof(ids3), VLM_MEM_HOST, 0 }, sft3{ ft3, sizeof(ft3), VLM_MEM_HOST, 0 }, srs3{ rs3, sizeof(rs3), VLM_MEM_HOST, 0 };
        VlmPrefillRequest p3{ 3, 1, 1, 0, 0.0f, 1.0f, 0, nullptr, nullptr, rows3, &si3, &sft3, nullptr, &srs3 };
        if (vlm_engine_prefill(eng, &p3, &err) != VLM_OK) return 1;
        const VlmSeqHandle *sp3[3] = { &seqs[1], &seqs[2], &seqs[3] };
        VlmBufSpan sdt3{ dt3, sizeof(dt3), VLM_MEM_HOST, 0 }, sol3{ ol3, sizeof(ol3), VLM_MEM_HOST, 0 };
        VlmDecodeRequest d3{ 3, 8, 1, 0, 0.8f, 0.9f, sp3, &sdt3, &sol3, &srs3 };
        if (vlm_engine_decode(eng, &d3, &err) != VLM_OK) return 1;
        arm(0);
        uint64_t tot = cnt(&d, &h, &dr);
        printf("[%s] Gate Z Qwen2.5-VL-7B (unseen 336x336 + B=3 tail + stochastic): dev=%llu pin=%llu drv=%llu\n",
               tot == 0 ? "PASS" : "FAIL", (unsigned long long)d, (unsigned long long)h, (unsigned long long)dr);
        if (tot != 0) return 1;
        for (int b = 0; b < 8; ++b) vlm_seq_free(eng, &seqs[b], &err);
        vlm_engine_destroy(eng);
    }
    /* 3. SigLIP B=16 steady-state zero-alloc */
    {
        VlmModelConfig scfg = vlm_preset_siglip_so400m_384();
        VlmEngine *seng = nullptr;
        if (vlm_engine_create(0, &scfg, nullptr, &seng, &err) != VLM_OK) return 1;
        if (vlm_engine_load_model_dir(seng, sdir, &err) != VLM_OK) return 1;
        std::vector<uint8_t> rgb16(16 * 384 * 384 * 3, 99);
        std::vector<__nv_bfloat16> out16(16 * 1152);
        std::vector<VlmMediaDesc> md16(16, VlmMediaDesc{ VLM_MEDIA_IMAGE, 384, 384, 384, 384, 1, 1.0f, 0 });
        VlmBufSpan si{ rgb16.data(), rgb16.size(), VLM_MEM_HOST, 0 }, so{ out16.data(), out16.size() * 2, VLM_MEM_HOST, 0 };
        VlmEncodeRequest r16{ 16, 0, md16.data(), &si, &so };
        if (vlm_engine_encode_images(seng, &r16, nullptr, &err) != VLM_OK) return 1;
        arm(1);
        if (vlm_engine_encode_images(seng, &r16, nullptr, &err) != VLM_OK) return 1;
        arm(0);
        uint64_t tot = cnt(&d, &h, &dr);
        printf("[%s] Gate Z SigLIP B=16 steady-state: dev=%llu pin=%llu drv=%llu\n",
               tot == 0 ? "PASS" : "FAIL", (unsigned long long)d, (unsigned long long)h, (unsigned long long)dr);
        if (tot != 0) return 1;
        vlm_engine_destroy(seng);
    }
    return 0;
}
