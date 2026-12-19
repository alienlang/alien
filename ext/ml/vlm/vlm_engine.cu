/* AlienVLM Core C11/CUDA Engine Entrypoints (`ext/ml/vlm/vlm_engine.cu`). */
#include <atomic>
#include <cmath>
#include <cstdio>
#include <cstring>
#include <dirent.h>
#include <fcntl.h>
#include <sys/stat.h>
#include <unistd.h>
#include <string>
#include <unordered_map>
#include <vector>

#include "vlm_internal.cuh"
#include "vlm_engine_slab.cuh"
#include "vlm_safetensors.cuh"
#include "vlm_vit_engine.cuh"
#include "vlm_llm_engine.cuh"

static std::atomic<uint64_t> g_vlm_engine_id_seq{1ULL};

extern "C" int vlm_smart_resize(uint32_t h_in, uint32_t w_in, uint32_t min_pixels, uint32_t max_pixels,
                                uint32_t *h_out, uint32_t *w_out) {
    if (!h_out || !w_out || !h_in || !w_in || min_pixels == 0u || max_pixels < min_pixels) return VLM_ERR_INVALID_ARG;
    uint64_t mn = (h_in < w_in) ? h_in : w_in, mx = (h_in > w_in) ? h_in : w_in;
    if (mx > 200ULL * mn) return VLM_ERR_INVALID_ARG;
    const uint64_t fac = 28ULL;
    uint64_t hb = vlm_round_half_even_div(h_in, fac) * fac;
    uint64_t wb = vlm_round_half_even_div(w_in, fac) * fac;
    uint64_t area = hb * wb;
    double hf = (double)h_in, wf = (double)w_in;
    if (area > (uint64_t)max_pixels) {
        double beta = sqrt((hf * wf) / (double)max_pixels);
        hb = (uint64_t)floor((hf / beta) / 28.0) * fac; if (hb < fac) hb = fac;
        wb = (uint64_t)floor((wf / beta) / 28.0) * fac; if (wb < fac) wb = fac;
    } else if (area < (uint64_t)min_pixels) {
        double beta = sqrt((double)min_pixels / (hf * wf));
        hb = (uint64_t)ceil((hf * beta) / 28.0) * fac;
        wb = (uint64_t)ceil((wf * beta) / 28.0) * fac;
    }
    *h_out = (uint32_t)hb; *w_out = (uint32_t)wb;
    return VLM_OK;
}

extern "C" int vlm_query_device_caps(int32_t device_id, VlmDeviceCaps *out_caps, VlmError *err) {
    if (err) memset(err, 0, sizeof(*err));
    if (!out_caps) { vlm_set_err(err, VLM_ERR_INVALID_ARG, VLM_DMA_DRAINED, "null out_caps"); return VLM_ERR_INVALID_ARG; }
    cudaDeviceProp prop;
    if (cudaGetDeviceProperties(&prop, device_id) != cudaSuccess) {
        vlm_set_err(err, VLM_ERR_INVALID_ARG, VLM_DMA_DRAINED, "invalid CUDA device %d", device_id);
        return VLM_ERR_INVALID_ARG;
    }
    memset(out_caps, 0, sizeof(*out_caps));
    out_caps->device_id = device_id;
    out_caps->cc_major = prop.major; out_caps->cc_minor = prop.minor;
    out_caps->sm_count = prop.multiProcessorCount;
    out_caps->optin_smem_bytes = (uint64_t)prop.sharedMemPerBlockOptin;
    out_caps->total_vram_bytes = (uint64_t)prop.totalGlobalMem;
    out_caps->cublaslt_version = (int32_t)cublasLtGetVersion();
    out_caps->fa3_supported = (prop.major == 9 && prop.minor == 0) ? 1 : 0;
    out_caps->fp8_outer_vec_supported = (prop.major == 9 && prop.minor == 0 && out_caps->cublaslt_version >= 120900) ? 1 : 0;
    return VLM_OK;
}

extern "C" int vlm_engine_create(int32_t device_id, const VlmModelConfig *cfg,
                                 const VlmArenaPlan *expected_plan, VlmEngine **out_eng, VlmError *err) {
    if (err) memset(err, 0, sizeof(*err));
    if (!cfg || !out_eng) {
        vlm_set_err(err, VLM_ERR_INVALID_ARG, VLM_DMA_DRAINED, "null cfg or out_eng");
        return VLM_ERR_INVALID_ARG;
    }
    *out_eng = nullptr;
    if (cfg->struct_size == (uint32_t)sizeof(VlmModelConfig) && cfg->abi_version == VLM_ARENA_ABI_VERSION &&
        cfg->precision != VLM_PREC_BF16 && cfg->precision <= VLM_PREC_FP8_DUAL) {
        vlm_set_err(err, VLM_ERR_UNSUPPORTED, VLM_DMA_DRAINED,
                    "end-to-end engine currently supports BF16 only; Hopper FP8 GEMV is exposed via vlm_sm90_fp8.cuh");
        return VLM_ERR_UNSUPPORTED;
    }
    VlmArenaPlan plan;
    if (!vlm_compute_arena_plan(cfg, &plan)) {
        vlm_set_err(err, VLM_ERR_INVALID_ARG, VLM_DMA_DRAINED, "vlm_validate_config failed");
        return VLM_ERR_INVALID_ARG;
    }
    if (expected_plan && !vlm_arena_plan_eq(&plan, expected_plan)) {
        vlm_set_err(err, VLM_ERR_INVALID_ARG, VLM_DMA_DRAINED, "expected VlmArenaPlan mismatch");
        return VLM_ERR_INVALID_ARG;
    }
    VlmDeviceCaps caps;
    int rc = vlm_query_device_caps(device_id, &caps, err);
    if (rc != VLM_OK) return rc;
    if ((caps.cc_major != 8 || caps.cc_minor != 0) && (caps.cc_major != 9 || caps.cc_minor != 0)) {
        vlm_set_err(err, VLM_ERR_UNSUPPORTED, VLM_DMA_DRAINED, "unsupported SM %d.%d", caps.cc_major, caps.cc_minor);
        return VLM_ERR_UNSUPPORTED;
    }

    /* Preserve caller thread CUDA context across engine creation. */
    CUcontext prev_ctx = nullptr;
    (void)cuCtxGetCurrent(&prev_ctx);
    auto restore_ctx = [&]() { (void)cuCtxSetCurrent(prev_ctx); };

    if (cudaSetDevice(device_id) != cudaSuccess) {
        restore_ctx();
        vlm_set_err(err, VLM_ERR_CUDA, VLM_DMA_DRAINED, "cudaSetDevice(%d) failed", device_id);
        return VLM_ERR_CUDA;
    }
    (void)cudaFree(0); /* ensure primary context exists */
    CUcontext ctx = nullptr;
    if (cuCtxGetCurrent(&ctx) != CUDA_SUCCESS || !ctx) {
        restore_ctx();
        vlm_set_err(err, VLM_ERR_CUDA, VLM_DMA_DRAINED, "cuCtxGetCurrent failed");
        return VLM_ERR_CUDA;
    }

    VlmEngine *e = new VlmEngine{};
    e->engine_id = g_vlm_engine_id_seq.fetch_add(1ULL, std::memory_order_relaxed);
    e->device_id = device_id; e->cu_ctx = ctx; e->caps = caps; e->cfg = *cfg; e->plan = plan;
    if (cfg->family == VLM_FAMILY_QWEN25_VL) {
        e->free_pages = cfg->max_pages;
        for (uint32_t i = 0; i < cfg->max_pages && i < VLM_QWEN_MAX_PAGES_CAP; ++i)
            e->free_page_stack[i] = cfg->max_pages - 1u - i;
    }
    e->image_token_id = 151655; e->video_token_id = 151656;

    if (cudaStreamCreateWithFlags(&e->stream, cudaStreamNonBlocking) != cudaSuccess ||
        cublasLtCreate(&e->lt_handle) != CUBLAS_STATUS_SUCCESS ||
        cublasLtMatmulDescCreate(&e->lt_desc_tn, CUBLAS_COMPUTE_32F, CUDA_R_32F) != CUBLAS_STATUS_SUCCESS ||
        cublasLtMatmulDescCreate(&e->lt_desc_tn_bias, CUBLAS_COMPUTE_32F, CUDA_R_32F) != CUBLAS_STATUS_SUCCESS ||
        cublasLtMatmulDescCreate(&e->lt_desc_tn_gelu_bias, CUBLAS_COMPUTE_32F, CUDA_R_32F) != CUBLAS_STATUS_SUCCESS ||
        cudaMalloc(&e->d_slab, (size_t)plan.slab_bytes) != cudaSuccess ||
        cudaMalloc(&e->d_workspace, (size_t)plan.workspace_bytes) != cudaSuccess ||
        cudaHostAlloc(&e->h_stage, (size_t)plan.host_stage_bytes, cudaHostAllocDefault) != cudaSuccess) {
        vlm_engine_destroy(e);
        restore_ctx();
        vlm_set_err(err, VLM_ERR_CUDA, VLM_DMA_DRAINED, "VRAM slab or host staging allocation failed");
        return VLM_ERR_CUDA;
    }
    {
        cublasOperation_t tT = CUBLAS_OP_T, tN = CUBLAS_OP_N;
        cudaDataType_t bf16 = CUDA_R_16BF;
        cublasLtEpilogue_t epi_b = CUBLASLT_EPILOGUE_BIAS, epi_gb = CUBLASLT_EPILOGUE_GELU_BIAS;
        cublasLtMatmulDesc_t descs[3] = { e->lt_desc_tn, e->lt_desc_tn_bias, e->lt_desc_tn_gelu_bias };
        for (int i = 0; i < 3; ++i) {
            cublasLtMatmulDescSetAttribute(descs[i], CUBLASLT_MATMUL_DESC_TRANSA, &tT, sizeof(tT));
            cublasLtMatmulDescSetAttribute(descs[i], CUBLASLT_MATMUL_DESC_TRANSB, &tN, sizeof(tN));
        }
        cublasLtMatmulDescSetAttribute(e->lt_desc_tn_bias, CUBLASLT_MATMUL_DESC_EPILOGUE, &epi_b, sizeof(epi_b));
        cublasLtMatmulDescSetAttribute(e->lt_desc_tn_bias, CUBLASLT_MATMUL_DESC_BIAS_DATA_TYPE, &bf16, sizeof(bf16));
        cublasLtMatmulDescSetAttribute(e->lt_desc_tn_gelu_bias, CUBLASLT_MATMUL_DESC_EPILOGUE, &epi_gb, sizeof(epi_gb));
        cublasLtMatmulDescSetAttribute(e->lt_desc_tn_gelu_bias, CUBLASLT_MATMUL_DESC_BIAS_DATA_TYPE, &bf16, sizeof(bf16));
    }
    if (cudaMemsetAsync(e->d_slab, 0, (size_t)plan.slab_bytes, e->stream) != cudaSuccess) {
        int drc = vlm_drain_stream(e, err, "init_slab_memset_abort");
        vlm_engine_destroy(e); restore_ctx();
        if (drc != VLM_OK) return drc;
        vlm_set_err(err, VLM_ERR_CUDA, VLM_DMA_DRAINED, "cudaMemsetAsync(d_slab) failed");
        return VLM_ERR_CUDA;
    }
    vlm_carve_engine_slab(e);
    int rrc = vlm_init_rope_tables(e, err);
    if (rrc != VLM_OK) {
        vlm_engine_destroy(e); restore_ctx();
        return rrc;
    }
    if (cfg->family == VLM_FAMILY_QWEN25_VL) {
        const uint32_t base_buckets[4] = { 1u, 2u, 4u, 8u };
        for (int i = 0; i < 4; ++i) {
            uint32_t bsz = (base_buckets[i] > cfg->max_batch) ? cfg->max_batch : base_buckets[i];
            e->decode_bucket_sizes[i] = bsz;
            if (vlm_capture_decode_graph(e, i, (int)bsz) != VLM_OK) {
                int drc = vlm_drain_stream(e, err, "decode_graph_capture_abort");
                vlm_engine_destroy(e); restore_ctx();
                if (drc != VLM_OK) return drc;
                vlm_set_err(err, VLM_ERR_CUDA, VLM_DMA_DRAINED, "decode CUDA graph capture failed");
                return VLM_ERR_CUDA;
            }
        }
        e->graphs_ready = 1u;
    }
    restore_ctx();
    *out_eng = e;
    return VLM_OK;
}

/* Logical destroy separated from physical reclamation when dma_quarantined != 0. */
extern "C" void vlm_engine_destroy(VlmEngine *e) {
    if (!e) return;
    if (!e->context_lost && !e->dma_quarantined) {
        VlmCtxGuard cg(e->cu_ctx);
        if (cg.ok) {
            for (int i = 0; i < 4; ++i) if (e->decode_graphs[i]) cudaGraphExecDestroy(e->decode_graphs[i]);
            if (e->lt_desc_tn_gelu_bias) cublasLtMatmulDescDestroy(e->lt_desc_tn_gelu_bias);
            if (e->lt_desc_tn_bias) cublasLtMatmulDescDestroy(e->lt_desc_tn_bias);
            if (e->lt_desc_tn) cublasLtMatmulDescDestroy(e->lt_desc_tn);
            if (e->lt_handle) cublasLtDestroy(e->lt_handle);
            if (e->stream) cudaStreamDestroy(e->stream);
            if (e->d_workspace) cudaFree(e->d_workspace);
            if (e->d_slab) cudaFree(e->d_slab);
            if (e->h_stage) cudaFreeHost(e->h_stage);
        }
    }
    delete e;
}

static int vlm_load_shards_locked(VlmEngine *e, const std::vector<std::string> &shard_paths,
                                  const VlmWeightManifest *manifest, VlmError *err) {
    std::unordered_map<std::string, int> fds;
    std::unordered_map<std::string, VlmStEntry> entries;
    int rc = VLM_OK;
    for (const auto &sp : shard_paths) {
        if (fds.count(sp)) {
            vlm_set_err(err, VLM_ERR_INVALID_ARG, VLM_DMA_DRAINED, "duplicate shard path %s", sp.c_str());
            rc = VLM_ERR_INVALID_ARG; break;
        }
        int fd = open(sp.c_str(), O_RDONLY | O_NONBLOCK);
        if (fd < 0) { vlm_set_err(err, VLM_ERR_IO, VLM_DMA_DRAINED, "cannot open shard %s", sp.c_str()); rc = VLM_ERR_IO; break; }
        struct stat st;
        if (fstat(fd, &st) != 0 || !S_ISREG(st.st_mode) || st.st_size < 0) {
            close(fd); vlm_set_err(err, VLM_ERR_IO, VLM_DMA_DRAINED, "non-regular shard %s", sp.c_str()); rc = VLM_ERR_IO; break;
        }
        fds[sp] = fd;
        rc = vlm_parse_safetensors_hdr(sp, fd, (uint64_t)st.st_size, entries, err);
        if (rc != VLM_OK) break;
    }
    if (rc == VLM_OK && manifest && manifest->num_tensors > 0u) {
        if (!manifest->tensors) {
            vlm_set_err(err, VLM_ERR_INVALID_ARG, VLM_DMA_DRAINED, "null manifest tensors");
            rc = VLM_ERR_INVALID_ARG;
        }
        for (uint32_t ti = 0; rc == VLM_OK && ti < manifest->num_tensors; ++ti) {
            const VlmTensorSpec &ts = manifest->tensors[ti];
            if (!ts.name || ts.shard_idx >= shard_paths.size() || ts.ndim == 0u || ts.ndim > 5u) {
                vlm_set_err(err, VLM_ERR_INVALID_ARG, VLM_DMA_DRAINED, "invalid manifest tensor spec %u", ti);
                rc = VLM_ERR_INVALID_ARG; break;
            }
            auto it = entries.find(ts.name);
            if (it == entries.end() || it->second.shard_path != shard_paths[ts.shard_idx] ||
                it->second.dtype != ts.dtype || it->second.shape.size() != ts.ndim ||
                it->second.byte_len != ts.byte_len || it->second.data_off != ts.file_offset) {
                vlm_set_err(err, VLM_ERR_INVALID_ARG, VLM_DMA_DRAINED, "manifest spec mismatch for %s", ts.name);
                rc = VLM_ERR_INVALID_ARG; break;
            }
            for (uint32_t d = 0; d < ts.ndim; ++d) {
                if (it->second.shape[d] != ts.shape[d]) {
                    vlm_set_err(err, VLM_ERR_INVALID_ARG, VLM_DMA_DRAINED, "manifest shape mismatch for %s", ts.name);
                    rc = VLM_ERR_INVALID_ARG; break;
                }
            }
        }
    }
    auto upload = [&](const std::string &name, __nv_bfloat16 *dst, std::initializer_list<uint64_t> shp) -> int {
        auto it = entries.find(name);
        if (it == entries.end()) { vlm_set_err(err, VLM_ERR_INVALID_ARG, VLM_DMA_DRAINED, "missing tensor %s", name.c_str()); return VLM_ERR_INVALID_ARG; }
        return vlm_upload_tensor_bf16(e, fds[it->second.shard_path], it->second, dst, shp, err);
    };
    auto upload_pad = [&](const std::string &name, __nv_bfloat16 *dst, uint64_t r, uint64_t sc, uint64_t dc,
                          std::initializer_list<uint64_t> shp) -> int {
        auto it = entries.find(name);
        if (it == entries.end()) { vlm_set_err(err, VLM_ERR_INVALID_ARG, VLM_DMA_DRAINED, "missing tensor %s", name.c_str()); return VLM_ERR_INVALID_ARG; }
        return vlm_upload_padded_2d(e, fds[it->second.shard_path], it->second, dst, r, sc, dc, shp, err);
    };

    if (rc == VLM_OK && e->cfg.family == VLM_FAMILY_QWEN25_VL) {
        uint64_t Hv = e->cfg.vit_hidden, Iv = e->cfg.vit_inter, Ivp = e->cfg.vit_inter_pad;
        uint64_t Hl = e->cfg.llm_hidden, Il = e->cfg.llm_inter, Kvl = (uint64_t)e->cfg.llm_kv_heads * e->cfg.llm_head_dim;
        uint64_t Hm = 4ULL * Hv, V = e->cfg.vocab_size;
        if (rc == VLM_OK) rc = upload("visual.patch_embed.proj.weight", e->q_patch_vid, {Hv, 3ULL, 2ULL, 14ULL, 14ULL});
        if (rc == VLM_OK) rc = upload("visual.merger.ln_q.weight", e->q_m_ln, {Hv});
        if (rc == VLM_OK) rc = upload("visual.merger.mlp.0.weight", e->q_m_w0, {Hm, Hm});
        if (rc == VLM_OK) rc = upload("visual.merger.mlp.0.bias", e->q_m_b0, {Hm});
        if (rc == VLM_OK) rc = upload("visual.merger.mlp.2.weight", e->q_m_w2, {Hl, Hm});
        if (rc == VLM_OK) rc = upload("visual.merger.mlp.2.bias", e->q_m_b2, {Hl});
        for (uint32_t l = 0; l < e->cfg.vit_depth && rc == VLM_OK; ++l) {
            std::string p = "visual.blocks." + std::to_string(l) + ".";
            VlmQwenVitLayerPtrs &w = e->q_vit[l];
            if (rc == VLM_OK) rc = upload(p + "norm1.weight", w.norm1, {Hv});
            if (rc == VLM_OK) rc = upload(p + "attn.qkv.weight", w.qkv_w, {3ULL * Hv, Hv});
            if (rc == VLM_OK) rc = upload(p + "attn.qkv.bias", w.qkv_b, {3ULL * Hv});
            if (rc == VLM_OK) rc = upload(p + "attn.proj.weight", w.proj_w, {Hv, Hv});
            if (rc == VLM_OK) rc = upload(p + "attn.proj.bias", w.proj_b, {Hv});
            if (rc == VLM_OK) rc = upload(p + "norm2.weight", w.norm2, {Hv});
            /* Pack gate_proj [3420, 1280] & up_proj [3420, 1280] into zero-padded [2*3424, 1280] */
            if (rc == VLM_OK) {
                if (cudaMemsetAsync(w.gu_w, 0, (size_t)(2 * Ivp * Hv * 2), e->stream) != cudaSuccess ||
                    cudaMemsetAsync(w.gu_b, 0, (size_t)(2 * Ivp * 2), e->stream) != cudaSuccess) {
                    e->poisoned = 1u;
                    int drc = vlm_drain_stream(e, err, "gu_zero_pad_abort");
                    if (drc != VLM_OK) rc = drc;
                    else { vlm_set_err(err, VLM_ERR_CUDA, VLM_DMA_DRAINED, "gu_w/gu_b zero-pad memset failed"); rc = VLM_ERR_CUDA; }
                } else {
                    rc = vlm_drain_stream(e, err, "gu_zero_pad");
                }
            }
            if (rc == VLM_OK) rc = upload(p + "mlp.gate_proj.weight", w.gu_w, {Iv, Hv});
            if (rc == VLM_OK) rc = upload(p + "mlp.up_proj.weight", w.gu_w + Ivp * Hv, {Iv, Hv});
            if (rc == VLM_OK) rc = upload(p + "mlp.gate_proj.bias", w.gu_b, {Iv});
            if (rc == VLM_OK) rc = upload(p + "mlp.up_proj.bias", w.gu_b + Ivp, {Iv});
            if (rc == VLM_OK) rc = upload_pad(p + "mlp.down_proj.weight", w.down_w, Hv, Iv, Ivp, {Hv, Iv});
            if (rc == VLM_OK) rc = upload(p + "mlp.down_proj.bias", w.down_b, {Hv});
        }
        if (rc == VLM_OK) rc = upload("model.embed_tokens.weight", e->q_embed, {V, Hl});
        if (rc == VLM_OK) rc = upload("model.norm.weight", e->q_final_norm, {Hl});
        if (rc == VLM_OK && !e->cfg.tie_word_emb) rc = upload("lm_head.weight", e->q_lm_head, {V, Hl});
        for (uint32_t l = 0; l < e->cfg.llm_layers && rc == VLM_OK; ++l) {
            std::string p = "model.layers." + std::to_string(l) + ".";
            VlmQwenLlmLayerPtrs &w = e->q_llm[l];
            if (rc == VLM_OK) rc = upload(p + "input_layernorm.weight", w.in_norm, {Hl});
            if (rc == VLM_OK) rc = upload(p + "self_attn.q_proj.weight", w.qkv_w, {Hl, Hl});
            if (rc == VLM_OK) rc = upload(p + "self_attn.k_proj.weight", w.qkv_w + Hl * Hl, {Kvl, Hl});
            if (rc == VLM_OK) rc = upload(p + "self_attn.v_proj.weight", w.qkv_w + (Hl + Kvl) * Hl, {Kvl, Hl});
            if (rc == VLM_OK) rc = upload(p + "self_attn.q_proj.bias", w.qkv_b, {Hl});
            if (rc == VLM_OK) rc = upload(p + "self_attn.k_proj.bias", w.qkv_b + Hl, {Kvl});
            if (rc == VLM_OK) rc = upload(p + "self_attn.v_proj.bias", w.qkv_b + Hl + Kvl, {Kvl});
            if (rc == VLM_OK) rc = upload(p + "self_attn.o_proj.weight", w.o_w, {Hl, Hl});
            if (rc == VLM_OK) rc = upload(p + "post_attention_layernorm.weight", w.post_norm, {Hl});
            if (rc == VLM_OK) rc = upload(p + "mlp.gate_proj.weight", w.gu_w, {Il, Hl});
            if (rc == VLM_OK) rc = upload(p + "mlp.up_proj.weight", w.gu_w + Il * Hl, {Il, Hl});
            if (rc == VLM_OK) rc = upload(p + "mlp.down_proj.weight", w.down_w, {Hl, Il});
        }
    } else if (rc == VLM_OK && e->cfg.family == VLM_FAMILY_SIGLIP) {
        uint64_t H = 1152ULL, I = 4304ULL;
        if (rc == VLM_OK) rc = upload_pad("vision_model.embeddings.patch_embedding.weight", e->s_patch_w, H, 588, 592, {H, 3ULL, 14ULL, 14ULL});
        if (rc == VLM_OK) rc = upload("vision_model.embeddings.patch_embedding.bias", e->s_patch_b, {H});
        if (rc == VLM_OK) rc = upload("vision_model.embeddings.position_embedding.weight", e->s_pos_emb, {729ULL, H});
        if (rc == VLM_OK) rc = upload("vision_model.post_layernorm.weight", e->s_post_ln_w, {H});
        if (rc == VLM_OK) rc = upload("vision_model.post_layernorm.bias", e->s_post_ln_b, {H});
        if (rc == VLM_OK) rc = upload("vision_model.head.probe", e->s_probe, {1ULL, 1ULL, H});
        if (rc == VLM_OK) rc = upload("vision_model.head.attention.in_proj_weight", e->s_head_in_w, {3ULL * H, H});
        if (rc == VLM_OK) rc = upload("vision_model.head.attention.in_proj_bias", e->s_head_in_b, {3ULL * H});
        if (rc == VLM_OK) rc = upload("vision_model.head.attention.out_proj.weight", e->s_head_o_w, {H, H});
        if (rc == VLM_OK) rc = upload("vision_model.head.attention.out_proj.bias", e->s_head_o_b, {H});
        if (rc == VLM_OK) rc = upload("vision_model.head.layernorm.weight", e->s_head_ln_w, {H});
        if (rc == VLM_OK) rc = upload("vision_model.head.layernorm.bias", e->s_head_ln_b, {H});
        if (rc == VLM_OK) rc = upload("vision_model.head.mlp.fc1.weight", e->s_head_fc1_w, {I, H});
        if (rc == VLM_OK) rc = upload("vision_model.head.mlp.fc1.bias", e->s_head_fc1_b, {I});
        if (rc == VLM_OK) rc = upload("vision_model.head.mlp.fc2.weight", e->s_head_fc2_w, {H, I});
        if (rc == VLM_OK) rc = upload("vision_model.head.mlp.fc2.bias", e->s_head_fc2_b, {H});
        for (int l = 0; l < 27 && rc == VLM_OK; ++l) {
            std::string p = "vision_model.encoder.layers." + std::to_string(l) + ".";
            VlmSiglipLayerPtrs &w = e->s_layers[l];
            if (rc == VLM_OK) rc = upload(p + "layer_norm1.weight", w.ln1_w, {H});
            if (rc == VLM_OK) rc = upload(p + "layer_norm1.bias", w.ln1_b, {H});
            if (rc == VLM_OK) rc = upload(p + "self_attn.q_proj.weight", w.qkv_w, {H, H});
            if (rc == VLM_OK) rc = upload(p + "self_attn.k_proj.weight", w.qkv_w + H * H, {H, H});
            if (rc == VLM_OK) rc = upload(p + "self_attn.v_proj.weight", w.qkv_w + 2 * H * H, {H, H});
            if (rc == VLM_OK) rc = upload(p + "self_attn.q_proj.bias", w.qkv_b, {H});
            if (rc == VLM_OK) rc = upload(p + "self_attn.k_proj.bias", w.qkv_b + H, {H});
            if (rc == VLM_OK) rc = upload(p + "self_attn.v_proj.bias", w.qkv_b + 2 * H, {H});
            if (rc == VLM_OK) rc = upload(p + "self_attn.out_proj.weight", w.o_w, {H, H});
            if (rc == VLM_OK) rc = upload(p + "self_attn.out_proj.bias", w.o_b, {H});
            if (rc == VLM_OK) rc = upload(p + "layer_norm2.weight", w.ln2_w, {H});
            if (rc == VLM_OK) rc = upload(p + "layer_norm2.bias", w.ln2_b, {H});
            if (rc == VLM_OK) rc = upload(p + "mlp.fc1.weight", w.fc1_w, {I, H});
            if (rc == VLM_OK) rc = upload(p + "mlp.fc1.bias", w.fc1_b, {I});
            if (rc == VLM_OK) rc = upload(p + "mlp.fc2.weight", w.fc2_w, {H, I});
            if (rc == VLM_OK) rc = upload(p + "mlp.fc2.bias", w.fc2_b, {H});
        }
    }
    for (auto &kvp : fds) close(kvp.second);
    if (rc == VLM_OK) e->weights_loaded = 1u;
    return rc;
}

static inline uint32_t vlm_dma_state(const VlmEngine *e) {
    return (e && e->dma_quarantined) ? VLM_DMA_UNPROVEN_QUARANTINE : VLM_DMA_DRAINED;
}

static inline int vlm_finalize_call(VlmEngine *e, int rc, VlmError *err, const char *op) {
    if (rc == VLM_ERR_CUDA && e) e->poisoned = 1u;
    if (rc != VLM_OK && err) {
        uint32_t dma = vlm_dma_state(e);
        if (err->code != rc) {
            vlm_set_err(err, rc, dma, "%s failed (rc=%d)", op, rc);
        } else if (dma == VLM_DMA_UNPROVEN_QUARANTINE) {
            err->dma_state = VLM_DMA_UNPROVEN_QUARANTINE;
        }
    }
    return rc;
}

static inline int vlm_check_engine_ready(VlmEngine *e, int need_weights, VlmError *err) {
    uint32_t dma = e->dma_quarantined ? VLM_DMA_UNPROVEN_QUARANTINE : VLM_DMA_DRAINED;
    if (e->context_lost) { vlm_set_err(err, VLM_ERR_CONTEXT_LOST, dma, "engine context lost"); return VLM_ERR_CONTEXT_LOST; }
    if (e->poisoned)     { vlm_set_err(err, VLM_ERR_POISONED, dma, "engine poisoned"); return VLM_ERR_POISONED; }
    if (need_weights && !e->weights_loaded) { vlm_set_err(err, VLM_ERR_NOT_LOADED, dma, "weights not loaded"); return VLM_ERR_NOT_LOADED; }
    return VLM_OK;
}

extern "C" int vlm_engine_load_model_dir(VlmEngine *e, const char *model_dir, VlmError *err) {
    if (err) memset(err, 0, sizeof(*err));
    if (!e || !model_dir) { vlm_set_err(err, VLM_ERR_INVALID_ARG, vlm_dma_state(e), "null arg"); return VLM_ERR_INVALID_ARG; }
    int rdy = vlm_check_engine_ready(e, 0, err);
    if (rdy != VLM_OK) return rdy;
    VlmInFlightGuard fg(&e->in_flight);
    if (!fg.acquired) { vlm_set_err(err, VLM_ERR_BUSY, vlm_dma_state(e), "engine busy"); return VLM_ERR_BUSY; }
    VlmCtxGuard cg(e->cu_ctx);
    if (!cg.ok) { e->poisoned = 1u; vlm_set_err(err, VLM_ERR_CUDA, vlm_dma_state(e), "CUDA context bind failed"); return VLM_ERR_CUDA; }
    for (uint32_t i = 0; i < VLM_MAX_SEQS; ++i)
        if (e->seq_registry[i].live) { vlm_set_err(err, VLM_ERR_BUSY, vlm_dma_state(e), "active sequences exist"); return VLM_ERR_BUSY; }

    e->model_gen += 1ULL;
    e->vis_manifest.vis_epoch = 0ULL;
    e->weights_loaded = 0u;
    e->image_token_id = 151655; e->video_token_id = 151656;
    e->num_eos_ids = 0u; e->pad_id = -1;

    std::string dir(model_dir);
    if (e->cfg.family == VLM_FAMILY_QWEN25_VL) {
        int rc = vlm_parse_generation_config(dir, e, err);
        if (rc != VLM_OK) return rc;
    }
    DIR *dp = opendir(model_dir);
    if (!dp) { vlm_set_err(err, VLM_ERR_IO, vlm_dma_state(e), "cannot open %s", model_dir); return VLM_ERR_IO; }
    std::vector<std::string> shard_paths;
    struct dirent *de;
    while ((de = readdir(dp)) != nullptr) {
        std::string nm(de->d_name);
        if (nm.size() > 12 && nm.substr(nm.size() - 12) == ".safetensors")
            shard_paths.push_back(dir + "/" + nm);
    }
    closedir(dp);
    std::sort(shard_paths.begin(), shard_paths.end());
    if (shard_paths.empty()) { vlm_set_err(err, VLM_ERR_IO, vlm_dma_state(e), "no .safetensors shards in %s", model_dir); return VLM_ERR_IO; }
    return vlm_finalize_call(e, vlm_load_shards_locked(e, shard_paths, nullptr, err), err, "load_model_dir");
}

extern "C" int vlm_engine_load_safetensors(VlmEngine *e, const VlmWeightManifest *manifest, VlmError *err) {
    if (err) memset(err, 0, sizeof(*err));
    if (!e || !manifest || manifest->struct_size != sizeof(VlmWeightManifest) ||
        manifest->abi_version != VLM_ARENA_ABI_VERSION || manifest->reserved != 0u ||
        !manifest->num_shards || !manifest->shard_paths) {
        vlm_set_err(err, VLM_ERR_INVALID_ARG, vlm_dma_state(e), "invalid VlmWeightManifest");
        return VLM_ERR_INVALID_ARG;
    }
    int rdy = vlm_check_engine_ready(e, 0, err);
    if (rdy != VLM_OK) return rdy;
    VlmInFlightGuard fg(&e->in_flight);
    if (!fg.acquired) { vlm_set_err(err, VLM_ERR_BUSY, vlm_dma_state(e), "engine busy"); return VLM_ERR_BUSY; }
    VlmCtxGuard cg(e->cu_ctx);
    if (!cg.ok) { e->poisoned = 1u; vlm_set_err(err, VLM_ERR_CUDA, vlm_dma_state(e), "CUDA context bind failed"); return VLM_ERR_CUDA; }
    for (uint32_t i = 0; i < VLM_MAX_SEQS; ++i)
        if (e->seq_registry[i].live) { vlm_set_err(err, VLM_ERR_BUSY, vlm_dma_state(e), "active sequences exist"); return VLM_ERR_BUSY; }

    std::vector<std::string> shard_paths;
    shard_paths.reserve(manifest->num_shards);
    for (uint32_t i = 0; i < manifest->num_shards; ++i) {
        if (!manifest->shard_paths[i] || manifest->shard_paths[i][0] == '\0') {
            vlm_set_err(err, VLM_ERR_INVALID_ARG, vlm_dma_state(e), "null/empty shard_paths[%u]", i);
            return VLM_ERR_INVALID_ARG;
        }
        shard_paths.emplace_back(manifest->shard_paths[i]);
    }
    e->model_gen += 1ULL;
    e->vis_manifest.vis_epoch = 0ULL;
    e->weights_loaded = 0u;
    if (e->cfg.family == VLM_FAMILY_QWEN25_VL) {
        if (manifest->num_eos_ids == 0u || manifest->num_eos_ids > 8u ||
            manifest->pad_id < 0 || (uint64_t)manifest->pad_id >= e->cfg.vocab_size) {
            vlm_set_err(err, VLM_ERR_INVALID_ARG, vlm_dma_state(e), "invalid manifest eos/pad token ids");
            return VLM_ERR_INVALID_ARG;
        }
        for (uint32_t i = 0; i < manifest->num_eos_ids; ++i) {
            if (manifest->eos_ids[i] < 0 || (uint64_t)manifest->eos_ids[i] >= e->cfg.vocab_size) {
                vlm_set_err(err, VLM_ERR_INVALID_ARG, vlm_dma_state(e), "invalid manifest eos_ids[%u]", i);
                return VLM_ERR_INVALID_ARG;
            }
            e->eos_ids[i] = manifest->eos_ids[i];
        }
        e->num_eos_ids = manifest->num_eos_ids;
        e->pad_id = manifest->pad_id;
        if (manifest->image_token_id < 0 || (uint64_t)manifest->image_token_id >= e->cfg.vocab_size ||
            manifest->video_token_id < 0 || (uint64_t)manifest->video_token_id >= e->cfg.vocab_size ||
            manifest->image_token_id == manifest->video_token_id) {
            vlm_set_err(err, VLM_ERR_INVALID_ARG, vlm_dma_state(e), "invalid manifest image/video token id");
            return VLM_ERR_INVALID_ARG;
        }
        e->image_token_id = manifest->image_token_id;
        e->video_token_id = manifest->video_token_id;
    }
    return vlm_finalize_call(e, vlm_load_shards_locked(e, shard_paths, manifest, err), err, "load_safetensors");
}

extern "C" int vlm_seq_alloc(VlmEngine *e, uint32_t max_slots, uint64_t rng_seed,
                             VlmSeqHandle *out_handle, VlmError *err) {
    if (err) memset(err, 0, sizeof(*err));
    if (!e || !out_handle || !max_slots || e->cfg.family != VLM_FAMILY_QWEN25_VL) {
        vlm_set_err(err, VLM_ERR_INVALID_ARG, vlm_dma_state(e), "invalid vlm_seq_alloc args");
        return VLM_ERR_INVALID_ARG;
    }
    int rdy = vlm_check_engine_ready(e, 0, err);
    if (rdy != VLM_OK) return rdy;
    VlmInFlightGuard fg(&e->in_flight);
    if (!fg.acquired) { vlm_set_err(err, VLM_ERR_BUSY, vlm_dma_state(e), "engine busy"); return VLM_ERR_BUSY; }
    if (max_slots > e->cfg.max_rope_pos) {
        vlm_set_err(err, VLM_ERR_BOUNDS, vlm_dma_state(e), "max_slots exceeds max_rope_pos");
        return VLM_ERR_BOUNDS;
    }
    uint64_t need64 = ((uint64_t)max_slots + 15ULL) / 16ULL;
    if (need64 == 0ULL || need64 > (uint64_t)e->free_pages) {
        vlm_set_err(err, VLM_ERR_OOM_KV, vlm_dma_state(e), "OOM KV pages");
        return VLM_ERR_OOM_KV;
    }
    uint32_t need = (uint32_t)need64;
    int slot_idx = -1;
    for (uint32_t i = 0; i < VLM_MAX_SEQS; ++i) if (!e->seq_registry[i].live) { slot_idx = (int)i; break; }
    if (slot_idx < 0) { vlm_set_err(err, VLM_ERR_OOM_KV, vlm_dma_state(e), "max sequences reached"); return VLM_ERR_OOM_KV; }
    VlmSeqSlot &s = e->seq_registry[slot_idx];
    memset(&s, 0, sizeof(s));
    for (uint32_t i = 0; i < need; ++i) s.page_ids[i] = e->free_page_stack[--e->free_pages];
    s.live = 1u; s.seq_gen = ++e->seq_gen_counter; s.model_gen = e->model_gen;
    s.max_slots = max_slots; s.num_pages = need; s.rng_seed = rng_seed;
    out_handle->engine_id = e->engine_id; out_handle->seq_gen = s.seq_gen;
    out_handle->slot_idx = (uint32_t)slot_idx; out_handle->reserved = 0u;
    return VLM_OK;
}

extern "C" int vlm_seq_free(VlmEngine *e, const VlmSeqHandle *handle, VlmError *err) {
    if (err) memset(err, 0, sizeof(*err));
    uint32_t dma = vlm_dma_state(e);
    if (!e || !handle) { vlm_set_err(err, VLM_ERR_INVALID_ARG, dma, "null arg"); return VLM_ERR_INVALID_ARG; }
    VlmInFlightGuard fg(&e->in_flight);
    if (!fg.acquired) { vlm_set_err(err, VLM_ERR_BUSY, dma, "engine busy"); return VLM_ERR_BUSY; }
    VlmSeqSlot *s = vlm_lookup_seq(e, handle, 1);
    if (!s) { vlm_set_err(err, VLM_ERR_INVALID_ARG, dma, "invalid/foreign seq handle"); return VLM_ERR_INVALID_ARG; }
    for (uint32_t i = 0; i < s->num_pages; ++i) e->free_page_stack[e->free_pages++] = s->page_ids[i];
    s->live = 0u; s->faulted = 0u; s->num_pages = 0u;
    return VLM_OK;
}

extern "C" int vlm_engine_required_encode_bytes(const VlmEngine *e, uint32_t num_media,
                                                const VlmMediaDesc *media, uint64_t *out_bytes, VlmError *err) {
    if (err) memset(err, 0, sizeof(*err));
    uint32_t dma = vlm_dma_state(e);
    if (!e || !media || !out_bytes || !num_media || num_media > e->cfg.max_media_items) {
        vlm_set_err(err, VLM_ERR_INVALID_ARG, dma, "invalid required_encode_bytes argument");
        return VLM_ERR_INVALID_ARG;
    }
    if (e->cfg.family == VLM_FAMILY_SIGLIP) {
        if (num_media > e->cfg.max_batch) {
            vlm_set_err(err, VLM_ERR_BOUNDS, dma, "SigLIP num_media exceeds max_batch");
            return VLM_ERR_BOUNDS;
        }
        for (uint32_t m = 0; m < num_media; ++m) {
            const VlmMediaDesc &md = media[m];
            if (md.media_kind != VLM_MEDIA_IMAGE || md.t_frames != 1u || !md.h_in || !md.w_in ||
                md.h_out != 384u || md.w_out != 384u || md.reserved != 0u) {
                vlm_set_err(err, VLM_ERR_INVALID_ARG, dma, "invalid SigLIP media desc at %u", m);
                return VLM_ERR_INVALID_ARG;
            }
        }
        *out_bytes = (uint64_t)num_media * 1152ULL * 2ULL;
        return VLM_OK;
    }
    uint64_t tot_p = 0;
    for (uint32_t m = 0; m < num_media; ++m) {
        const VlmMediaDesc &md = media[m];
        if (md.media_kind > VLM_MEDIA_VIDEO || md.reserved != 0u || !md.h_in || !md.w_in ||
            !md.h_out || !md.w_out || (md.h_out % 28u) != 0u || (md.w_out % 28u) != 0u) {
            vlm_set_err(err, VLM_ERR_INVALID_ARG, dma, "invalid media geometry at %u", m);
            return VLM_ERR_INVALID_ARG;
        }
        uint64_t gh = md.h_out / 14u, gw = md.w_out / 14u;
        if (gh > e->cfg.max_grid_side || gw > e->cfg.max_grid_side) {
            vlm_set_err(err, VLM_ERR_BOUNDS, dma, "grid exceeds max_grid_side at %u", m);
            return VLM_ERR_BOUNDS;
        }
        uint64_t gt = 1ULL;
        if (md.media_kind == VLM_MEDIA_IMAGE) {
            if (md.t_frames != 1u) {
                vlm_set_err(err, VLM_ERR_INVALID_ARG, dma, "image t_frames must be 1 at %u", m);
                return VLM_ERR_INVALID_ARG;
            }
        } else {
            if (!md.t_frames || md.t_frames > 8192u || !std::isfinite(md.second_per_grid_t) || md.second_per_grid_t <= 0.0f) {
                vlm_set_err(err, VLM_ERR_INVALID_ARG, dma, "invalid video desc at %u", m);
                return VLM_ERR_INVALID_ARG;
            }
            gt = ((uint64_t)md.t_frames + 1ULL) / 2ULL;
        }
        uint64_t pm = 0ULL;
        if (!vlm_mul3_u64(gt, gh, gw, &pm) ||
            !vlm_add_u64(tot_p, pm, &tot_p) || tot_p > e->cfg.max_patches) {
            vlm_set_err(err, VLM_ERR_BOUNDS, dma, "patches > max");
            return VLM_ERR_BOUNDS;
        }
    }
    *out_bytes = (tot_p / 4ULL) * (uint64_t)e->cfg.llm_hidden * 2ULL;
    return VLM_OK;
}

extern "C" int vlm_engine_encode_images(VlmEngine *e, const VlmEncodeRequest *req,
                                        VlmVisManifest *out_manifest, VlmError *err) {
    if (err) memset(err, 0, sizeof(*err));
    if (!e || !req || !req->media || !req->num_media || req->num_media > e->cfg.max_media_items) {
        vlm_set_err(err, VLM_ERR_INVALID_ARG, vlm_dma_state(e), "invalid encode_images argument");
        return VLM_ERR_INVALID_ARG;
    }
    int rdy = vlm_check_engine_ready(e, 1, err);
    if (rdy != VLM_OK) return rdy;
    VlmInFlightGuard fg(&e->in_flight);
    if (!fg.acquired) { vlm_set_err(err, VLM_ERR_BUSY, vlm_dma_state(e), "engine busy"); return VLM_ERR_BUSY; }
    VlmCtxGuard cg(e->cu_ctx);
    if (!cg.ok) { e->poisoned = 1u; vlm_set_err(err, VLM_ERR_CUDA, vlm_dma_state(e), "CUDA context bind failed"); return VLM_ERR_CUDA; }
    int rc = (e->cfg.family == VLM_FAMILY_QWEN25_VL)
           ? vlm_run_encode_qwen(e, req, out_manifest, err)
           : vlm_run_encode_siglip(e, req, out_manifest, err);
    return vlm_finalize_call(e, rc, err, "encode_images");
}

extern "C" int vlm_engine_prefill(VlmEngine *e, const VlmPrefillRequest *req, VlmError *err) {
    if (err) memset(err, 0, sizeof(*err));
    if (!e || !req || e->cfg.family != VLM_FAMILY_QWEN25_VL) {
        vlm_set_err(err, VLM_ERR_INVALID_ARG, vlm_dma_state(e), "invalid prefill argument");
        return VLM_ERR_INVALID_ARG;
    }
    int rdy = vlm_check_engine_ready(e, 1, err);
    if (rdy != VLM_OK) return rdy;
    VlmInFlightGuard fg(&e->in_flight);
    if (!fg.acquired) { vlm_set_err(err, VLM_ERR_BUSY, vlm_dma_state(e), "engine busy"); return VLM_ERR_BUSY; }
    VlmCtxGuard cg(e->cu_ctx);
    if (!cg.ok) { e->poisoned = 1u; vlm_set_err(err, VLM_ERR_CUDA, vlm_dma_state(e), "CUDA context bind failed"); return VLM_ERR_CUDA; }
    return vlm_finalize_call(e, vlm_run_prefill(e, req, err), err, "prefill");
}

extern "C" int vlm_engine_decode(VlmEngine *e, const VlmDecodeRequest *req, VlmError *err) {
    if (err) memset(err, 0, sizeof(*err));
    if (!e || !req || e->cfg.family != VLM_FAMILY_QWEN25_VL) {
        vlm_set_err(err, VLM_ERR_INVALID_ARG, vlm_dma_state(e), "invalid decode argument");
        return VLM_ERR_INVALID_ARG;
    }
    int rdy = vlm_check_engine_ready(e, 1, err);
    if (rdy != VLM_OK) return rdy;
    VlmInFlightGuard fg(&e->in_flight);
    if (!fg.acquired) { vlm_set_err(err, VLM_ERR_BUSY, vlm_dma_state(e), "engine busy"); return VLM_ERR_BUSY; }
    VlmCtxGuard cg(e->cu_ctx);
    if (!cg.ok) { e->poisoned = 1u; vlm_set_err(err, VLM_ERR_CUDA, vlm_dma_state(e), "CUDA context bind failed"); return VLM_ERR_CUDA; }
    return vlm_finalize_call(e, vlm_run_decode(e, req, err), err, "decode");
}
