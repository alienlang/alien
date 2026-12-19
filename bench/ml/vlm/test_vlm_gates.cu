/* Gate C & Edge-Case Native CUDA Verification Suite (GPU 0 only).
 * Covers:
 *  - SigLIP native CUDA suite: smart_resize (19x19->84x84, 1x100->28x560), create-time
 *    config validation rejection (max_media_items=65, max_batch=9, tie_word_emb=2, min_pixels=0),
 *    zero-H/W, SigLIP required_encode_bytes H_in=0, & 16x4096x4096 rejection,
 *    cudaMalloc pointer mis-tagged VLM_MEM_HOST rejection, live cudaMalloc & cudaMallocAsync pool
 *    H2D/D2H encode, 2-mapping read-only VMM input, writable VMM rejection (VLM_ERR_UNSUPPORTED),
 *    denied second VMM mapping & denied interior VMM subspan at seg_base+16, second-thread
 *    foreign CUDA context push/pop restoration, and B=2 image-A perturbation invariance (max_diff=0.0).
 *  - Qwen2.5-VL-7B edge suite: missing generation_config.json fail-closed rejection, eager
 *    vlm_seq_alloc KV page exhaustion, foreign-engine sequence handle rejection, token-ID -1/V
 *    rejection on HOST & DEVICE, exact 4B denied interior VMM subspan (1-token input_ids at qva+16),
 *    prefill {s0,s1} -> reordered {s1,s0} exact-8B [B=2,R=1] decode,
 *    stochastic Q18.110 uint128 radix top-p valid vocab IDs & deterministic seed repeatability,
 *    zero-replay early return on BOTH HOST & DEVICE metadata spans (verifying out_len==0 and
 *    row_status==VLM_ROW_OK), and replay_steps=max_gen+1 & UINT32_MAX rejection.
 */
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <cmath>
#include <thread>
#include <vector>
#include <cuda.h>
#include <cuda_bf16.h>
#include <cuda_runtime.h>
#include "alien_vlm_cuda.h"

#define CHECK(cond, msg) do { if (!(cond)) { fprintf(stderr, "[FAIL] %s (line %d)\n", msg, __LINE__); return 1; } } while (0)

int main(int argc, char **argv) {
    const char *qdir = (argc > 1) ? argv[1] : "./models/Qwen2.5-VL-7B-Instruct";
    const char *sdir = (argc > 2) ? argv[2] : "./models/siglip-so400m-patch14-384";
    VlmError err{};

    /* 1. smart_resize exact binary64 witnesses */
    uint32_t ho = 0, wo = 0;
    CHECK(vlm_smart_resize(19, 19, 3136, 12845056, &ho, &wo) == VLM_OK && ho == 84 && wo == 84, "smart_resize 19x19 -> 84x84");
    CHECK(vlm_smart_resize(1, 100, 3136, 12845056, &ho, &wo) == VLM_OK && ho == 28 && wo == 560, "smart_resize 1x100 -> 28x560");
    CHECK(vlm_smart_resize(1024, 1536, 3136, 12845056, &ho, &wo) == VLM_OK && ho == 1036 && wo == 1540, "smart_resize 1024x1536");
    CHECK(vlm_smart_resize(0, 100, 3136, 12845056, &ho, &wo) == VLM_ERR_INVALID_ARG, "smart_resize h=0 rejected");

    /* 2. Create-time vlm_validate_config rejection (caps, tie_word_emb, min_pixels) */
    {
        VlmModelConfig bad = vlm_preset_qwen25_vl_7b(VLM_PREC_BF16);
        bad.max_media_items = 65u;
        VlmEngine *e = nullptr;
        CHECK(!vlm_validate_config(&bad) &&
              vlm_engine_create(0, &bad, nullptr, &e, &err) == VLM_ERR_INVALID_ARG &&
              !e && strstr(err.msg, "vlm_validate_config") != nullptr, "max_media_items=65 rejected");
        bad = vlm_preset_qwen25_vl_7b(VLM_PREC_BF16); bad.max_batch = 9u;
        CHECK(!vlm_validate_config(&bad) &&
              vlm_engine_create(0, &bad, nullptr, &e, &err) == VLM_ERR_INVALID_ARG &&
              !e && strstr(err.msg, "vlm_validate_config") != nullptr, "max_batch=9 rejected");
        bad = vlm_preset_qwen25_vl_7b(VLM_PREC_BF16); bad.tie_word_emb = 2u;
        CHECK(!vlm_validate_config(&bad) &&
              vlm_engine_create(0, &bad, nullptr, &e, &err) == VLM_ERR_INVALID_ARG &&
              !e && strstr(err.msg, "vlm_validate_config") != nullptr, "tie_word_emb=2 rejected");
        bad = vlm_preset_qwen25_vl_7b(VLM_PREC_BF16); bad.min_pixels = 0u;
        CHECK(!vlm_validate_config(&bad) &&
              vlm_engine_create(0, &bad, nullptr, &e, &err) == VLM_ERR_INVALID_ARG &&
              !e && strstr(err.msg, "vlm_validate_config") != nullptr, "min_pixels=0 rejected");
    }

    /* 3. SigLIP engine: native CUDA pool, VMM read-only input, denied 4B interior subspan, writable VMM rejection,
     *    device-ptr-tagged-host rejection, zero-H/W rejection, 16x4096x4096 rejection, image-B perturbation invariance! */
    {
        VlmModelConfig scfg = vlm_preset_siglip_so400m_384();
        VlmEngine *seng = nullptr;
        CHECK(vlm_engine_create(0, &scfg, nullptr, &seng, &err) == VLM_OK, "siglip create");
        CHECK(vlm_engine_load_model_dir(seng, sdir, &err) == VLM_OK, "siglip load");

        /* Zero-H / Zero-W rejection */
        uint8_t dummy_h[64] = {0}; __nv_bfloat16 dummy_o[1152];
        VlmMediaDesc zmd{ VLM_MEDIA_IMAGE, 0, 384, 384, 384, 1, 1.0f, 0 };
        VlmBufSpan si{ dummy_h, sizeof(dummy_h), VLM_MEM_HOST, 0 }, so{ dummy_o, sizeof(dummy_o), VLM_MEM_HOST, 0 };
        VlmEncodeRequest zreq{ 1, 0, &zmd, &si, &so };
        CHECK(vlm_engine_encode_images(seng, &zreq, nullptr, &err) == VLM_ERR_INVALID_ARG, "siglip H_in=0 rejected");
        VlmMediaDesc zmd_w{ VLM_MEDIA_IMAGE, 384, 0, 384, 384, 1, 1.0f, 0 };
        VlmEncodeRequest zreq_w{ 1, 0, &zmd_w, &si, &so };
        CHECK(vlm_engine_encode_images(seng, &zreq_w, nullptr, &err) == VLM_ERR_INVALID_ARG, "siglip W_in=0 rejected");
        uint64_t req_b = 0ULL;
        CHECK(vlm_engine_required_encode_bytes(seng, 1, &zmd, &req_b, &err) == VLM_ERR_INVALID_ARG, "siglip required_encode_bytes rejects H_in=0");

        /* 16 x 4096x4096 rejection */
        std::vector<VlmMediaDesc> big16(16, VlmMediaDesc{ VLM_MEDIA_IMAGE, 4096, 4096, 384, 384, 1, 1.0f, 0 });
        VlmEncodeRequest breq{ 16, 0, big16.data(), &si, &so };
        CHECK(vlm_engine_encode_images(seng, &breq, nullptr, &err) == VLM_ERR_BOUNDS, "siglip 16x4096x4096 rejected");

        /* cudaMalloc pointer mis-tagged VLM_MEM_HOST rejected! */
        size_t img_bytes = 384u * 384u * 3u;
        void *d_rgb = nullptr, *d_out = nullptr;
        CHECK(cudaMalloc(&d_rgb, img_bytes) == cudaSuccess && cudaMalloc(&d_out, 1152u * 2u) == cudaSuccess, "cudaMalloc");
        CHECK(cudaMemset(d_rgb, 42, img_bytes) == cudaSuccess && cudaDeviceSynchronize() == cudaSuccess, "cudaMemset d_rgb");
        VlmMediaDesc md1{ VLM_MEDIA_IMAGE, 384, 384, 384, 384, 1, 1.0f, 0 };
        VlmBufSpan bad_host{ d_rgb, img_bytes, VLM_MEM_HOST, 0 };
        VlmBufSpan good_dev_out{ d_out, 1152u * 2u, VLM_MEM_DEVICE, 0 };
        VlmEncodeRequest r_bad{ 1, 0, &md1, &bad_host, &good_dev_out };
        CHECK(vlm_engine_encode_images(seng, &r_bad, nullptr, &err) == VLM_ERR_INVALID_ARG, "device ptr tagged HOST rejected");

        /* Positive cudaMalloc writable output & cudaMallocAsync pool H2D/D2H test */
        VlmBufSpan good_dev_in{ d_rgb, img_bytes, VLM_MEM_DEVICE, 0 };
        VlmEncodeRequest r_ok{ 1, 0, &md1, &good_dev_in, &good_dev_out };
        CHECK(vlm_engine_encode_images(seng, &r_ok, nullptr, &err) == VLM_OK, "cudaMalloc device encode ok");

        void *d_pool_in = nullptr, *d_pool_out = nullptr;
        CHECK(cudaMallocAsync(&d_pool_in, img_bytes, 0) == cudaSuccess &&
              cudaMallocAsync(&d_pool_out, 1152u * 2u, 0) == cudaSuccess, "cudaMallocAsync");
        cudaMemsetAsync(d_pool_in, 77, img_bytes, 0); cudaStreamSynchronize(0);
        VlmBufSpan sp_pi{ d_pool_in, img_bytes, VLM_MEM_DEVICE, 0 }, sp_po{ d_pool_out, 1152u * 2u, VLM_MEM_DEVICE, 0 };
        VlmEncodeRequest r_pool{ 1, 0, &md1, &sp_pi, &sp_po };
        CHECK(vlm_engine_encode_images(seng, &r_pool, nullptr, &err) == VLM_OK, "cudaMallocAsync pool encode ok");
        cudaFreeAsync(d_pool_in, 0); cudaFreeAsync(d_pool_out, 0); cudaStreamSynchronize(0);

        /* Native CUDA VMM tests: read-only 2-mapping input ok, denied 4B interior subspan rejected, writable VMM rejected! */
        CUmemAllocationProp prop{}; prop.type = CU_MEM_ALLOCATION_TYPE_PINNED;
        prop.location.type = CU_MEM_LOCATION_TYPE_DEVICE; prop.location.id = 0;
        size_t gran = 0;
        CHECK(cuMemGetAllocationGranularity(&gran, &prop, CU_MEM_ALLOC_GRANULARITY_MINIMUM) == CUDA_SUCCESS && gran > 0, "vmm gran");
        CUmemGenericAllocationHandle h0 = 0, h1 = 0;
        CHECK(cuMemCreate(&h0, gran, &prop, 0) == CUDA_SUCCESS && cuMemCreate(&h1, gran, &prop, 0) == CUDA_SUCCESS, "cuMemCreate");
        CUdeviceptr va = 0;
        CHECK(cuMemAddressReserve(&va, 2 * gran, gran, 0, 0) == CUDA_SUCCESS, "cuMemAddressReserve");
        CHECK(cuMemMap(va, gran, 0, h0, 0) == CUDA_SUCCESS && cuMemMap(va + gran, gran, 0, h1, 0) == CUDA_SUCCESS, "cuMemMap");
        CUmemAccessDesc ad{}; ad.location = prop.location; ad.flags = CU_MEM_ACCESS_FLAGS_PROT_READWRITE;
        CHECK(cuMemSetAccess(va, 2 * gran, &ad, 1) == CUDA_SUCCESS, "cuMemSetAccess rw");
        /* Cross-boundary read-only VMM input starting 256B before granule boundary! */
        CUdeviceptr cross_ptr = va + gran - 256;
        CHECK(cudaMemset((void *)cross_ptr, 55, img_bytes) == cudaSuccess && cudaDeviceSynchronize() == cudaSuccess, "cudaMemset vmm");
        VlmBufSpan sp_vmm_in{ (void *)cross_ptr, img_bytes, VLM_MEM_DEVICE, 0 };
        VlmEncodeRequest r_vmm_ok{ 1, 0, &md1, &sp_vmm_in, &good_dev_out };
        CHECK(vlm_engine_encode_images(seng, &r_vmm_ok, nullptr, &err) == VLM_OK, "VMM 2-mapping read-only input ok");
        /* Writable VMM output rejected fail-closed with VLM_ERR_UNSUPPORTED */
        VlmBufSpan sp_vmm_out{ (void *)va, 1152u * 2u, VLM_MEM_DEVICE, 0 };
        VlmEncodeRequest r_vmm_w{ 1, 0, &md1, &good_dev_in, &sp_vmm_out };
        CHECK(vlm_engine_encode_images(seng, &r_vmm_w, nullptr, &err) == VLM_ERR_UNSUPPORTED, "writable VMM rejected UNSUPPORTED");
        /* Deny access on second mapping -> cross-boundary input rejected! */
        ad.flags = CU_MEM_ACCESS_FLAGS_PROT_NONE;
        CHECK(cuMemSetAccess(va + gran, gran, &ad, 1) == CUDA_SUCCESS, "deny seg 1");
        CHECK(vlm_engine_encode_images(seng, &r_vmm_ok, nullptr, &err) == VLM_ERR_INVALID_ARG, "VMM denied seg 1 rejected");
        /* Denied interior VMM subspan at seg_base + 16 rejected */
        VlmBufSpan sp_int{ (void *)(va + gran + 16), img_bytes, VLM_MEM_DEVICE, 0 };
        VlmEncodeRequest r_vmm_int{ 1, 0, &md1, &sp_int, &good_dev_out };
        CHECK(vlm_engine_encode_images(seng, &r_vmm_int, nullptr, &err) == VLM_ERR_INVALID_ARG, "VMM denied interior subspan rejected");
        cuMemUnmap(va, 2 * gran); cuMemAddressFree(va, 2 * gran); cuMemRelease(h0); cuMemRelease(h1);

        /* Second host thread with foreign CUDA context B */
        int thr_rc = 0;
        std::thread t2([&]() {
            CUcontext ctxB = nullptr;
            CUdevice dev = 0; cuDeviceGet(&dev, 0);
            if (cuCtxCreate(&ctxB, 0, dev) != CUDA_SUCCESS) { thr_rc = 1; return; }
            VlmEncodeRequest r_t{ 1, 0, &md1, &good_dev_in, &good_dev_out };
            if (vlm_engine_encode_images(seng, &r_t, nullptr, &err) != VLM_OK) thr_rc = 2;
            CUcontext after = nullptr; cuCtxGetCurrent(&after);
            if (after != ctxB) thr_rc = 3;
            cuCtxDestroy(ctxB);
        });
        t2.join();
        CHECK(thr_rc == 0, "second-thread foreign CUDA context push/pop restoration");

        /* Image-B perturbation invariance on SigLIP B=2 */
        std::vector<uint8_t> rgb2(2 * img_bytes, 100), rgb2_p(2 * img_bytes, 100);
        for (size_t i = img_bytes; i < 2 * img_bytes; ++i) rgb2_p[i] = (uint8_t)((i * 37) & 255);
        VlmMediaDesc md2[2] = { md1, md1 };
        std::vector<__nv_bfloat16> oA(2 * 1152), oB(2 * 1152);
        VlmBufSpan siA{ rgb2.data(), rgb2.size(), VLM_MEM_HOST, 0 }, soA{ oA.data(), oA.size() * 2, VLM_MEM_HOST, 0 };
        VlmBufSpan siB{ rgb2_p.data(), rgb2_p.size(), VLM_MEM_HOST, 0 }, soB{ oB.data(), oB.size() * 2, VLM_MEM_HOST, 0 };
        VlmEncodeRequest rA{ 2, 0, md2, &siA, &soA }, rB{ 2, 0, md2, &siB, &soB };
        CHECK(vlm_engine_encode_images(seng, &rA, nullptr, &err) == VLM_OK &&
              vlm_engine_encode_images(seng, &rB, nullptr, &err) == VLM_OK, "siglip B=2 encode");
        float max_diff_a = 0.0f;
        for (int i = 0; i < 1152; ++i) max_diff_a = fmaxf(max_diff_a, fabsf(__bfloat162float(oA[i]) - __bfloat162float(oB[i])));
        CHECK(max_diff_a == 0.0f, "SigLIP image-A bit-exact invariant to image-B perturbation");

        cudaFree(d_rgb); cudaFree(d_out);
        vlm_engine_destroy(seng);
        printf("[PASS] Gate C/N SigLIP native CUDA suite (pool, VMM, foreign ctx, perturbation invariance)\n");
    }

    /* 4. Qwen2.5-VL-7B Gate C/N edge suite: missing generation_config, foreign handle rejection,
     *    eager page exhaustion, token-ID -1/V, 4B denied VMM subspan, reorder {s0,s1}->{s1,s0},
     *    exact 8B output span, zero-replay early return (HOST & DEVICE), stochastic top-p repeatability! */
    {
        VlmModelConfig qcfg = vlm_preset_qwen25_vl_7b(VLM_PREC_BF16);
        VlmEngine *qeng = nullptr;
        CHECK(vlm_engine_create(0, &qcfg, nullptr, &qeng, &err) == VLM_OK, "qwen create");
        /* Missing generation_config.json rejected fail-closed */
        CHECK(vlm_engine_load_model_dir(qeng, sdir, &err) == VLM_ERR_INVALID_ARG, "missing generation_config rejected");
        CHECK(vlm_engine_load_model_dir(qeng, qdir, &err) == VLM_OK, "qwen load");

        /* Eager page exhaustion preserves live handles & free pages */
        VlmSeqHandle s0{}, s1{}, s_oom{};
        CHECK(vlm_seq_alloc(qeng, 16000, 1ULL, &s0, &err) == VLM_OK, "alloc 1000 pages");
        CHECK(vlm_seq_alloc(qeng, 16000, 2ULL, &s1, &err) == VLM_OK, "alloc 1000 pages");
        CHECK(vlm_seq_alloc(qeng, 16000, 3ULL, &s_oom, &err) == VLM_ERR_OOM_KV, "exhaustion rejected OOM_KV");
        CHECK(vlm_seq_free(qeng, &s0, &err) == VLM_OK && vlm_seq_free(qeng, &s1, &err) == VLM_OK, "free pages");

        /* Foreign-engine handle rejection */
        CHECK(vlm_seq_alloc(qeng, 512, 11ULL, &s0, &err) == VLM_OK, "alloc s0");
        VlmSeqHandle foreign = s0; foreign.engine_id += 999ULL;
        CHECK(vlm_seq_free(qeng, &foreign, &err) == VLM_ERR_INVALID_ARG, "foreign handle free rejected");

        /* Token-ID -1 and V rejection on HOST and DEVICE */
        int32_t bad_ids[4] = { 10, -1, 20, 30 };
        uint32_t rst = 99;
        VlmPrefillRow pr{ &s0, 4, 0, 0, 0, nullptr };
        VlmBufSpan sp_bi{ bad_ids, sizeof(bad_ids), VLM_MEM_HOST, 0 }, sp_rs{ &rst, 4, VLM_MEM_HOST, 0 };
        VlmPrefillRequest preq{ 1, 1, 1, 0, 0.0f, 1.0f, 0, nullptr, nullptr, &pr, &sp_bi, nullptr, nullptr, &sp_rs };
        CHECK(vlm_engine_prefill(qeng, &preq, &err) == VLM_ERR_INVALID_ARG, "host token -1 rejected");
        bad_ids[1] = (int32_t)qcfg.vocab_size;
        void *d_bi = nullptr; CHECK(cudaMalloc(&d_bi, sizeof(bad_ids)) == cudaSuccess, "malloc d_bi");
        cudaMemcpy(d_bi, bad_ids, sizeof(bad_ids), cudaMemcpyHostToDevice);
        VlmBufSpan sp_dbi{ d_bi, sizeof(bad_ids), VLM_MEM_DEVICE, 0 };
        preq.input_ids = &sp_dbi;
        CHECK(vlm_engine_prefill(qeng, &preq, &err) == VLM_ERR_INVALID_ARG, "device token V rejected");
        cudaFree(d_bi);

        /* Exact 4-byte denied interior VMM subspan at seg_base + 16 (need_bytes == 4 for 1-token input_ids!) */
        {
            CUmemAllocationProp qprop{}; qprop.type = CU_MEM_ALLOCATION_TYPE_PINNED;
            qprop.location.type = CU_MEM_LOCATION_TYPE_DEVICE; qprop.location.id = 0;
            size_t qgran = 0; CUmemGenericAllocationHandle qh = 0; CUdeviceptr qva = 0;
            CHECK(cuMemGetAllocationGranularity(&qgran, &qprop, CU_MEM_ALLOC_GRANULARITY_MINIMUM) == CUDA_SUCCESS, "q vmm gran");
            CHECK(cuMemCreate(&qh, qgran, &qprop, 0) == CUDA_SUCCESS &&
                  cuMemAddressReserve(&qva, qgran, qgran, 0, 0) == CUDA_SUCCESS &&
                  cuMemMap(qva, qgran, 0, qh, 0) == CUDA_SUCCESS, "q vmm map");
            CUmemAccessDesc qad{}; qad.location = qprop.location; qad.flags = CU_MEM_ACCESS_FLAGS_PROT_NONE;
            CHECK(cuMemSetAccess(qva, qgran, &qad, 1) == CUDA_SUCCESS, "q vmm deny");
            VlmPrefillRow pr1{ &s0, 1, 0, 0, 0, nullptr };
            VlmBufSpan sp_4b{ (void *)(qva + 16), 4, VLM_MEM_DEVICE, 0 };
            VlmPrefillRequest preq4{ 1, 1, 1, 0, 0.0f, 1.0f, 0, nullptr, nullptr, &pr1, &sp_4b, nullptr, nullptr, &sp_rs };
            CHECK(vlm_engine_prefill(qeng, &preq4, &err) == VLM_ERR_INVALID_ARG, "VMM denied 4B interior subspan rejected");
            cuMemUnmap(qva, qgran); cuMemAddressFree(qva, qgran); cuMemRelease(qh);
        }

        /* Prefill {s0, s1} -> Decode {s1, s0} reordered + exact 8B span [B=2, R=1] + back-to-back decode + stochastic top-p! */
        CHECK(vlm_seq_alloc(qeng, 512, 22ULL, &s1, &err) == VLM_OK, "alloc s1");
        int32_t ok_ids[6] = { 100, 101, 102, 200, 201, 202 };
        int32_t ft2[2] = {0, 0}; uint32_t rs2[2] = {99, 99};
        VlmPrefillRow rows2[2] = { { &s0, 3, 0, 0, 0, nullptr }, { &s1, 3, 0, 0, 0, nullptr } };
        VlmBufSpan sp_ok{ ok_ids, sizeof(ok_ids), VLM_MEM_HOST, 0 }, sp_ft2{ ft2, sizeof(ft2), VLM_MEM_HOST, 0 };
        VlmBufSpan sp_rs2{ rs2, sizeof(rs2), VLM_MEM_HOST, 0 };
        VlmPrefillRequest p2{ 2, 1, 1, 0, 0.0f, 1.0f, 0, nullptr, nullptr, rows2, &sp_ok, &sp_ft2, nullptr, &sp_rs2 };
        CHECK(vlm_engine_prefill(qeng, &p2, &err) == VLM_OK && rs2[0] == VLM_ROW_OK && rs2[1] == VLM_ROW_OK, "prefill {s0,s1}");

        /* Decode reordered {s1, s0} with exact 8-byte [B=2, R=1] span! */
        const VlmSeqHandle *reord[2] = { &s1, &s0 };
        int32_t dt2[2] = {-1, -1}; uint32_t ol2[2] = {99, 99};
        VlmBufSpan sp_dt2{ dt2, 8, VLM_MEM_HOST, 0 }, sp_ol2{ ol2, 8, VLM_MEM_HOST, 0 };
        VlmDecodeRequest d_r1{ 2, 1, 1, 0, 0.0f, 1.0f, reord, &sp_dt2, &sp_ol2, &sp_rs2 };
        CHECK(vlm_engine_decode(qeng, &d_r1, &err) == VLM_OK && ol2[0] == 1 && ol2[1] == 1, "reordered decode 8B span");

        /* Back-to-back stochastic top-p decode: verify valid vocab IDs & deterministic seed repeatability */
        VlmDecodeRequest d_topp{ 2, 4, 1, 0, 0.8f, 0.9f, reord, nullptr, &sp_ol2, &sp_rs2 };
        int32_t dt8[8] = {0}; VlmBufSpan sp_dt8{ dt8, sizeof(dt8), VLM_MEM_HOST, 0 };
        d_topp.out_tokens = &sp_dt8;
        CHECK(vlm_engine_decode(qeng, &d_topp, &err) == VLM_OK && ol2[0] == 4 && ol2[1] == 4 &&
              rs2[0] == VLM_ROW_OK && rs2[1] == VLM_ROW_OK, "back-to-back radix top-p");
        for (int k = 0; k < 8; ++k) CHECK(dt8[k] >= 0 && dt8[k] < (int32_t)qcfg.vocab_size, "top-p valid vocab id");

        /* Deterministic RNG-seed repeatability witness (two fresh seqs with identical seed & prompt -> identical top-p tokens) */
        VlmSeqHandle sa{}, sb{};
        CHECK(vlm_seq_alloc(qeng, 64, 777ULL, &sa, &err) == VLM_OK &&
              vlm_seq_alloc(qeng, 64, 777ULL, &sb, &err) == VLM_OK, "alloc sa/sb");
        int32_t p3[6] = { 100, 101, 102, 100, 101, 102 };
        int32_t ft_ab[2] = {0, 0}; uint32_t rs_ab[2] = {99, 99};
        VlmPrefillRow rows_ab[2] = { { &sa, 3, 0, 0, 0, nullptr }, { &sb, 3, 0, 0, 0, nullptr } };
        VlmBufSpan sp_p3{ p3, sizeof(p3), VLM_MEM_HOST, 0 }, sp_ftab{ ft_ab, sizeof(ft_ab), VLM_MEM_HOST, 0 };
        VlmBufSpan sp_rsab{ rs_ab, sizeof(rs_ab), VLM_MEM_HOST, 0 };
        VlmPrefillRequest p_ab{ 2, 1, 1, 0, 0.0f, 1.0f, 0, nullptr, nullptr, rows_ab, &sp_p3, &sp_ftab, nullptr, &sp_rsab };
        CHECK(vlm_engine_prefill(qeng, &p_ab, &err) == VLM_OK && ft_ab[0] == ft_ab[1], "identical prefill sa/sb");
        const VlmSeqHandle *pair_ab[2] = { &sa, &sb };
        int32_t dt_ab[8] = {0}; uint32_t ol_ab[2] = {99, 99};
        VlmBufSpan sp_dtab{ dt_ab, sizeof(dt_ab), VLM_MEM_HOST, 0 }, sp_olab{ ol_ab, sizeof(ol_ab), VLM_MEM_HOST, 0 };
        VlmDecodeRequest d_rep{ 2, 4, 1, 0, 0.8f, 0.9f, pair_ab, &sp_dtab, &sp_olab, &sp_rsab };
        CHECK(vlm_engine_decode(qeng, &d_rep, &err) == VLM_OK && ol_ab[0] == 4 && ol_ab[1] == 4, "seed-repeat top-p");
        for (int k = 0; k < 4; ++k) CHECK(dt_ab[k] == dt_ab[4 + k], "identical RNG seed -> identical top-p tokens");
        vlm_seq_free(qeng, &sa, &err); vlm_seq_free(qeng, &sb, &err);

        /* Zero-replay early return on BOTH HOST and DEVICE metadata spans (verifying out_len == 0 AND row_status == VLM_ROW_OK) */
        ol2[0] = 99; ol2[1] = 99; rs2[0] = 99; rs2[1] = 99;
        VlmDecodeRequest d_zhost{ 2, 0, 1, 0, 0.0f, 1.0f, reord, &sp_dt2, &sp_ol2, &sp_rs2 };
        CHECK(vlm_engine_decode(qeng, &d_zhost, &err) == VLM_OK &&
              ol2[0] == 0 && ol2[1] == 0 && rs2[0] == VLM_ROW_OK && rs2[1] == VLM_ROW_OK,
              "zero-replay early return on HOST spans");
        void *d_ol = nullptr, *d_rs = nullptr;
        CHECK(cudaMalloc(&d_ol, 8) == cudaSuccess && cudaMalloc(&d_rs, 8) == cudaSuccess, "malloc meta");
        CHECK(cudaMemset(d_ol, 0x55, 8) == cudaSuccess && cudaMemset(d_rs, 0x55, 8) == cudaSuccess &&
              cudaDeviceSynchronize() == cudaSuccess, "init device meta");
        VlmBufSpan sp_dol{ d_ol, 8, VLM_MEM_DEVICE, 0 }, sp_drs{ d_rs, 8, VLM_MEM_DEVICE, 0 };
        VlmDecodeRequest d_zero{ 2, 0, 1, 0, 0.0f, 1.0f, reord, &sp_dt2, &sp_dol, &sp_drs };
        CHECK(vlm_engine_decode(qeng, &d_zero, &err) == VLM_OK, "zero-replay early return on DEVICE spans");
        uint32_t h_ol[2] = {99, 99}, h_rs[2] = {99, 99};
        CHECK(cudaMemcpy(h_ol, d_ol, 8, cudaMemcpyDeviceToHost) == cudaSuccess &&
              cudaMemcpy(h_rs, d_rs, 8, cudaMemcpyDeviceToHost) == cudaSuccess, "readback device meta");
        CHECK(h_ol[0] == 0 && h_ol[1] == 0 && h_rs[0] == VLM_ROW_OK && h_rs[1] == VLM_ROW_OK,
              "zero-replay wrote 0 lens & VLM_ROW_OK status on DEVICE");
        cudaFree(d_ol); cudaFree(d_rs);

        /* replay_steps = max_gen + 1 and UINT32_MAX rejected! */
        VlmDecodeRequest d_over{ 2, qcfg.max_gen + 1u, 1, 0, 0.0f, 1.0f, reord, &sp_dt8, &sp_ol2, &sp_rs2 };
        CHECK(vlm_engine_decode(qeng, &d_over, &err) == VLM_ERR_BOUNDS, "max_gen+1 rejected");
        d_over.replay_steps = UINT32_MAX;
        CHECK(vlm_engine_decode(qeng, &d_over, &err) == VLM_ERR_BOUNDS, "UINT32_MAX rejected");

        vlm_seq_free(qeng, &s0, &err); vlm_seq_free(qeng, &s1, &err);
        vlm_engine_destroy(qeng);
        printf("[PASS] Gate C/N Qwen2.5-VL-7B edge suite (OOM, foreign handle, tok -1/V, reordered/top-p, 8B span, early return)\n");
    }
    return 0;
}
