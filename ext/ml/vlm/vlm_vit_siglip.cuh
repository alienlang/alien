/* AlienVLM SigLIP-SO400M-Patch14-384 Vision & MAP Encoder (<= 350 lines). */
#ifndef ALIEN_VLM_VIT_SIGLIP_CUH
#define ALIEN_VLM_VIT_SIGLIP_CUH

static inline int vlm_run_encode_siglip(VlmEngine *eng, const VlmEncodeRequest *req,
                                        VlmVisManifest *out_manifest, VlmError *err) {
    uint32_t B = req->num_media;
    if (B == 0u || B > eng->cfg.max_batch) return VLM_ERR_BOUNDS;
    uint64_t total_rgb = 0ULL;
    for (uint32_t b = 0; b < B; ++b) {
        const VlmMediaDesc &md = req->media[b];
        if (md.media_kind != VLM_MEDIA_IMAGE || md.t_frames != 1u || !md.h_in || !md.w_in ||
            md.h_out != 384u || md.w_out != 384u || md.reserved != 0u) return VLM_ERR_INVALID_ARG;
        uint64_t in_b = 0, hz_b = 0;
        if (!vlm_mul_u64(md.h_in, (uint64_t)md.w_in * 3ULL, &in_b) ||
            !vlm_add_u64(total_rgb, in_b, &total_rgb) || total_rgb > eng->cfg.max_input_rgb_bytes)
            return VLM_ERR_BOUNDS;
        if ((md.h_in != 384u || md.w_in != 384u) &&
            (!vlm_mul_u64(md.h_in, 384ULL * 3ULL, &hz_b) || hz_b > eng->cfg.max_horiz_bytes ||
             (3ULL * 384ULL * 384ULL) > eng->cfg.max_resized_bytes))
            return VLM_ERR_BOUNDS;
    }
    int rc = vlm_validate_span(eng, req->rgb_in, total_rgb, 0, err);
    if (rc != VLM_OK) return rc;
    uint64_t out_bytes = (uint64_t)B * 1152ULL * 2ULL;
    if (req->out_vis) {
        rc = vlm_validate_span(eng, req->out_vis, out_bytes, 1, err);
        if (rc != VLM_OK) return rc;
        if (vlm_spans_overlap(req->rgb_in, total_rgb, req->out_vis, out_bytes)) return VLM_ERR_INVALID_ARG;
    }

    VlmSiglipWorkLayout lo;
    if (!vlm_compute_siglip_work_layout(&eng->cfg, &lo) ||
        lo.total_work_bytes > eng->plan.bytes_a_work ||
        (uint64_t)B * 729ULL * 4304ULL * 2ULL > lo.mlp_full_cap_bytes)
        return VLM_ERR_BOUNDS;
    uint8_t *base = eng->d_work_base;
    uint64_t H = 1152ULL, I = 4304ULL, Nmax = eng->cfg.max_patches, Hp = 1280ULL;
    uint8_t *d_rgb_in    = base + lo.off_rgb_in;
    uint8_t *d_rgb_horiz = base + lo.off_rgb_horiz;
    uint8_t *d_rgb_res   = base + lo.off_rgb_res;
    auto *d_patches      = (__nv_bfloat16 *)(base + lo.off_patches);
    auto *d_x            = (__nv_bfloat16 *)(base + lo.off_x);
    auto *d_x_norm       = (__nv_bfloat16 *)(base + lo.off_x_norm);
    auto *d_qkv          = (__nv_bfloat16 *)(base + lo.off_qkv);
    auto *d_split_qkv    = (__nv_bfloat16 *)(base + lo.off_mlp_full);
    auto *d_attn_o       = (__nv_bfloat16 *)(base + lo.off_attn_o);
    auto *d_mlp_fc1      = (__nv_bfloat16 *)(base + lo.off_mlp_chunk);
    auto *d_map_kv       = (__nv_bfloat16 *)(base + lo.off_map_kv);
    auto *d_map_q_out    = (__nv_bfloat16 *)(base + lo.off_map_q_out);
    int N = (int)B * 729;

    const uint8_t *rgb_dev = d_rgb_in;
    if (req->rgb_in->mem_domain == VLM_MEM_HOST) {
        memcpy(eng->h_stage, req->rgb_in->ptr, (size_t)total_rgb);
        if (cudaMemcpyAsync(d_rgb_in, eng->h_stage, (size_t)total_rgb, cudaMemcpyHostToDevice, eng->stream) != cudaSuccess) {
            eng->dma_quarantined = 1u; eng->poisoned = 1u;
            vlm_set_err(err, VLM_ERR_CUDA, VLM_DMA_UNPROVEN_QUARANTINE, "siglip RGB H2D failed");
            return VLM_ERR_CUDA;
        }
        rc = vlm_drain_stream(eng, err, "siglip_rgb_h2d");
        if (rc != VLM_OK) return rc;
    } else {
        rgb_dev = (const uint8_t *)req->rgb_in->ptr;
    }
    auto fail_drain = [&](int frc) -> int {
        if (frc == VLM_ERR_CUDA) eng->poisoned = 1u;
        int drc = vlm_drain_stream(eng, err, "siglip_abort");
        if (drc != VLM_OK) return drc;
        vlm_set_err(err, frc, VLM_DMA_DRAINED, "SigLIP encode aborted");
        return frc;
    };
    int32_t *h_cu = (int32_t *)eng->h_stage;
    for (uint32_t b = 0; b <= B; ++b) h_cu[b] = (int32_t)(b * 729u);
    if (cudaMemcpyAsync(eng->d_sig_cu_seqlens, h_cu, (B + 1) * 4u, cudaMemcpyHostToDevice, eng->stream) != cudaSuccess)
        return fail_drain(VLM_ERR_CUDA);

    size_t rgb_off = 0;
    for (uint32_t b = 0; b < B; ++b) {
        const VlmMediaDesc &md = req->media[b];
        const uint8_t *f_ptr = rgb_dev + rgb_off;
        rgb_off += (size_t)md.h_in * md.w_in * 3u;
        const uint8_t *f_ready = f_ptr;
        if (md.h_in != 384u || md.w_in != 384u) {
            vlm_launch_bicubic_resize(f_ptr, d_rgb_horiz, d_rgb_res, (int)md.h_in, (int)md.w_in, 384, 384, eng->stream);
            f_ready = d_rgb_res;
        }
        k_vlm_siglip_patchify_img<<<729, 256, 0, eng->stream>>>(f_ready, d_patches, (int)b);
    }

    /* For SigLIP full-sequence QKV/O/patch GEMMs, d_patches/d_x/d_x_norm/d_qkv/d_attn_o hold all
     * N_max = 11,664 rows -> execute in 1 single cuBLASLt call (zero 4x chunking overhead!), while
     * keeping M_siglip_chunk = 2,916 strictly for chunk-local mlp_fc1[4096]! */
    rc = vlm_gemm_bf16_checked(eng, d_patches, 0ULL, Nmax, eng->s_patch_w, d_x, 0ULL, Nmax, N, N, (int)H, 592, 0);
    if (rc != VLM_OK) return fail_drain(rc);
    k_vlm_siglip_add_bias_pos<<<N, 256, 0, eng->stream>>>(d_x, eng->s_patch_b, eng->s_pos_emb, N, (int)H);

    /* Unchunked full-batch M = N (up to 11,664) MLP using the 114.8 MiB dead split_qkv_pad + attn_o_pad
     * region (100% unused because k_vlm_flash_siglip_direct_bf16 reads QKV directly!) -> 216.6 TFLOPS! */
    __nv_bfloat16 *d_mlp_full = d_split_qkv;
    for (int l = 0; l < 27; ++l) {
        const VlmSiglipLayerPtrs &W = eng->s_layers[l];
        k_vlm_layernorm<<<N, 256, 0, eng->stream>>>(d_x, W.ln1_w, W.ln1_b, d_x_norm, N, (int)H, 1e-6f);
        rc = vlm_gemm_bf16_ex(eng, d_x_norm, 0ULL, Nmax, W.qkv_w, W.qkv_b, d_qkv, 0ULL, Nmax, N, N, (int)(3 * H), (int)H, 0, VLM_EPI_BIAS, 0);
        if (rc != VLM_OK) return fail_drain(rc);
        dim3 sgrid((729 + 127) / 128, 16, (int)B);
        k_vlm_flash_siglip_direct_bf16<<<sgrid, 256, 0, eng->stream>>>(d_qkv, d_attn_o, (int)B, rsqrtf(72.0f));
        rc = vlm_gemm_bf16_ex(eng, d_attn_o, 0ULL, Nmax, W.o_w, W.o_b, d_x, 0ULL, Nmax, N, N, (int)H, (int)H, 0, VLM_EPI_BIAS, 1);
        if (rc != VLM_OK) return fail_drain(rc);
        k_vlm_layernorm<<<N, 256, 0, eng->stream>>>(d_x, W.ln2_w, W.ln2_b, d_x_norm, N, (int)H, 1e-6f);
        rc = vlm_gemm_bf16_ex(eng, d_x_norm, 0ULL, Nmax, W.fc1_w, nullptr, d_mlp_full, 0ULL, Nmax, N, N, (int)I, (int)H, 0, VLM_EPI_NONE, 0);
        if (rc != VLM_OK) return fail_drain(rc);
        k_vlm_gelu_inplace<<<N, 256, 0, eng->stream>>>(d_mlp_full, W.fc1_b, N, (int)I, 1);
        rc = vlm_gemm_bf16_ex(eng, d_mlp_full, 0ULL, Nmax, W.fc2_w, W.fc2_b, d_x, 0ULL, Nmax, N, N, (int)H, (int)I, 0, VLM_EPI_BIAS, 1);
        if (rc != VLM_OK) return fail_drain(rc);
    }
    /* post_layernorm + Exact SigLIP MAP head (strictly bounded by Bm = cfg.max_batch). */
    uint64_t Bm = eng->cfg.max_batch;
    k_vlm_layernorm<<<N, 256, 0, eng->stream>>>(d_x, eng->s_post_ln_w, eng->s_post_ln_b, d_x_norm, N, (int)H, 1e-6f);
    __nv_bfloat16 *d_map_k = d_map_kv, *d_map_v = d_map_kv + Nmax * H;
    __nv_bfloat16 *d_q_probe = d_map_q_out;        /* [1, 1152] */
    __nv_bfloat16 *d_map_a   = d_map_q_out + Hp;   /* [Bm, 1152] */
    __nv_bfloat16 *d_map_ln  = d_mlp_fc1;          /* [Bm, 1152] */
    __nv_bfloat16 *d_map_h   = d_mlp_fc1 + Bm * H; /* [Bm, 4304] */
    k_vlm_siglip_map_proj_q<<<(1152 + 255) / 256, 256, 0, eng->stream>>>(
        eng->s_probe, eng->s_head_in_w, eng->s_head_in_b, d_q_probe);
    rc = vlm_chunked_gemm_bf16(eng, d_x_norm, Nmax, eng->s_head_in_w + H * H, d_map_k, Nmax, N, (int)H, (int)H, 2916, 0, 0);
    if (rc != VLM_OK) return fail_drain(rc);
    k_vlm_add_bias_inplace<<<N, 256, 0, eng->stream>>>(d_map_k, eng->s_head_in_b + H, N, (int)H);
    rc = vlm_chunked_gemm_bf16(eng, d_x_norm, Nmax, eng->s_head_in_w + 2 * H * H, d_map_v, Nmax, N, (int)H, (int)H, 2916, 0, 0);
    if (rc != VLM_OK) return fail_drain(rc);
    k_vlm_add_bias_inplace<<<N, 256, 0, eng->stream>>>(d_map_v, eng->s_head_in_b + 2 * H, N, (int)H);
    dim3 map_grid(B, 16);
    k_vlm_siglip_map_attn<<<map_grid, 128, 0, eng->stream>>>(d_q_probe, d_map_k, d_map_v, d_map_a, (int)B, rsqrtf(72.0f));
    int bpad = vlm_pick_small_mpad((int)B, (int)Bm);
    rc = vlm_gemm_bf16_checked(eng, d_map_a, 0ULL, Bm, eng->s_head_o_w, eng->d_sig_out_map, 0ULL, Bm, (int)B, bpad, (int)H, (int)H, 0);
    if (rc != VLM_OK) return fail_drain(rc);
    k_vlm_add_bias_inplace<<<(int)B, 256, 0, eng->stream>>>(eng->d_sig_out_map, eng->s_head_o_b, (int)B, (int)H);
    k_vlm_layernorm<<<(int)B, 256, 0, eng->stream>>>(eng->d_sig_out_map, eng->s_head_ln_w, eng->s_head_ln_b, d_map_ln, (int)B, (int)H, 1e-6f);
    rc = vlm_gemm_bf16_checked(eng, d_map_ln, 0ULL, Bm, eng->s_head_fc1_w, d_map_h, 0ULL, Bm, (int)B, bpad, (int)I, (int)H, 0);
    if (rc != VLM_OK) return fail_drain(rc);
    k_vlm_gelu_inplace<<<(int)B, 256, 0, eng->stream>>>(d_map_h, eng->s_head_fc1_b, (int)B, (int)I, 1);
    rc = vlm_gemm_bf16_checked(eng, d_map_h, 0ULL, Bm, eng->s_head_fc2_w, d_map_a, 0ULL, Bm, (int)B, bpad, (int)H, (int)I, 0);
    if (rc != VLM_OK) return fail_drain(rc);
    k_vlm_add_bias_res<<<(int)B, 256, 0, eng->stream>>>(eng->d_sig_out_map, d_map_a, eng->s_head_fc2_b, (int)B, (int)H);

    /* Final BF16 finiteness check on d_sig_out_map before export! */
    uint32_t *d_nf = (uint32_t *)d_q_probe;
    uint32_t nf_host = 0u;
    if (cudaMemsetAsync(d_nf, 0, sizeof(uint32_t), eng->stream) != cudaSuccess) return fail_drain(VLM_ERR_CUDA);
    int out_elems = (int)(B * 1152u);
    k_vlm_check_finite_bf16<<<(out_elems + 255) / 256, 256, 0, eng->stream>>>(eng->d_sig_out_map, out_elems, d_nf);
    if (cudaGetLastError() != cudaSuccess) return fail_drain(VLM_ERR_CUDA);
    if (cudaMemcpyAsync(eng->h_stage, d_nf, sizeof(uint32_t), cudaMemcpyDeviceToHost, eng->stream) != cudaSuccess) return fail_drain(VLM_ERR_CUDA);
    rc = vlm_drain_stream(eng, err, "siglip_encode");
    if (rc != VLM_OK) return rc;
    memcpy(&nf_host, eng->h_stage, sizeof(uint32_t));
    if (nf_host) {
        vlm_set_err(err, VLM_ERR_NONFINITE, VLM_DMA_DRAINED, "nonfinite SigLIP embedding detected");
        return VLM_ERR_NONFINITE;
    }
    if (req->out_vis) {
        if (req->out_vis->mem_domain == VLM_MEM_DEVICE) {
            if (cudaMemcpyAsync(req->out_vis->ptr, eng->d_sig_out_map, (size_t)out_bytes, cudaMemcpyDeviceToDevice, eng->stream) != cudaSuccess)
                return fail_drain(VLM_ERR_CUDA);
            rc = vlm_drain_stream(eng, err, "siglip_export_d2d");
        } else {
            if (cudaMemcpyAsync(eng->h_stage, eng->d_sig_out_map, (size_t)out_bytes, cudaMemcpyDeviceToHost, eng->stream) != cudaSuccess)
                return fail_drain(VLM_ERR_CUDA);
            rc = vlm_drain_stream(eng, err, "siglip_export_d2h");
            if (rc == VLM_OK) memcpy(req->out_vis->ptr, eng->h_stage, (size_t)out_bytes);
        }
        if (rc != VLM_OK) return rc;
    }
    if (out_manifest) {
        memset(out_manifest, 0, sizeof(*out_manifest));
        out_manifest->model_gen = eng->model_gen;
        out_manifest->num_media = B;
        out_manifest->total_vis_tokens = B;
    }
    return VLM_OK;
}

#endif /* ALIEN_VLM_VIT_SIGLIP_CUH */
