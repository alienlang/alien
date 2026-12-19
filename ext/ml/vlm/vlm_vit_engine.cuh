/* AlienVLM Vision Encoder Engine (Qwen2.5-VL NaViT + SigLIP-SO400M-384, <= 350 lines). */
#ifndef ALIEN_VLM_VIT_ENGINE_CUH
#define ALIEN_VLM_VIT_ENGINE_CUH

#include <vector>
#include "vlm_internal.cuh"
#include "vlm_preprocess.cuh"
#include "vlm_rope_norm.cuh"
#include "vlm_sm90_fa3_bf16.cuh"
#include "vlm_sm90_gemm.cuh"

/* Build deterministic NaViT window_index, reverse_index, cu_seqlens, cu_window_seqlens,
 * and window-permuted 2D (h, w) patch coordinates matching transformers 5.27.1 bit-for-bit. */
static inline void vlm_build_navit_plan(uint32_t num_media, const VlmMediaDesc *media,
                                        std::vector<int32_t> &win_idx,
                                        std::vector<int32_t> &rev_idx,
                                        std::vector<int32_t> &cu_seqlens,
                                        std::vector<int32_t> &cu_win_seqlens,
                                        std::vector<int32_t> &pos_hw_win,
                                        int &max_full_seq, int &max_win_seq,
                                        VlmVisManifest &manifest) {
    win_idx.clear(); cu_seqlens.clear(); cu_win_seqlens.clear();
    cu_seqlens.push_back(0); cu_win_seqlens.push_back(0);
    max_full_seq = 0; max_win_seq = 0;
    int base_m = 0, total_patches = 0;
    manifest.num_media = num_media;
    manifest.total_vis_tokens = 0u;
    std::vector<int32_t> pos_hw_raster;
    for (uint32_t m = 0; m < num_media; ++m) {
        int t_eff = (media[m].media_kind == VLM_MEDIA_IMAGE) ? 2 : (int)(media[m].t_frames + (media[m].t_frames & 1u));
        int gt = t_eff / 2;
        int gh = (int)(media[m].h_out / 14u);
        int gw = (int)(media[m].w_out / 14u);
        int lh = gh / 2, lw = gw / 2;
        int m_cnt = gt * lh * lw;
        VlmVisMediaEntry &me = manifest.entries[m];
        me.media_kind = media[m].media_kind;
        me.grid_t = (uint32_t)gt; me.llm_h = (uint32_t)lh; me.llm_w = (uint32_t)lw;
        me.second_per_grid_t = (media[m].media_kind == VLM_MEDIA_VIDEO) ? media[m].second_per_grid_t : 1.0f;
        me.embed_offset = (uint32_t)base_m; me.embed_count = (uint32_t)m_cnt; me.reserved = 0u;
        manifest.total_vis_tokens += (uint32_t)m_cnt;

        for (int t = 0; t < gt; ++t) {
            int slice_p = gh * gw;
            total_patches += slice_p;
            cu_seqlens.push_back(total_patches);
            if (slice_p > max_full_seq) max_full_seq = slice_p;
            /* Raster 2x2 block-major (h, w) coords matching get_vision_position_ids */
            for (int mh = 0; mh < lh; ++mh) {
                for (int mw = 0; mw < lw; ++mw) {
                    for (int sh = 0; sh < 2; ++sh) {
                        for (int sw = 0; sw < 2; ++sw) {
                            pos_hw_raster.push_back(mh * 2 + sh);
                            pos_hw_raster.push_back(mw * 2 + sw);
                        }
                    }
                }
            }
            /* Partition (lh, lw) into <= 4x4 windows */
            for (int wh0 = 0; wh0 < lh; wh0 += 4) {
                int wh = (lh - wh0 < 4) ? (lh - wh0) : 4;
                for (int ww0 = 0; ww0 < lw; ww0 += 4) {
                    int ww = (lw - ww0 < 4) ? (lw - ww0) : 4;
                    int win_p = 4 * wh * ww;
                    for (int dh = 0; dh < wh; ++dh) {
                        for (int dw = 0; dw < ww; ++dw) {
                            int r_m = base_m + t * (lh * lw) + (wh0 + dh) * lw + (ww0 + dw);
                            win_idx.push_back(r_m);
                        }
                    }
                    int prev = cu_win_seqlens.back();
                    cu_win_seqlens.push_back(prev + win_p);
                    if (win_p > max_win_seq) max_win_seq = win_p;
                }
            }
        }
        base_m += m_cnt;
    }
    int M_total = (int)win_idx.size();
    rev_idx.assign((size_t)M_total, 0);
    for (int wi = 0; wi < M_total; ++wi) rev_idx[win_idx[wi]] = wi;
    pos_hw_win.resize((size_t)M_total * 4u * 2u);
    for (int wi = 0; wi < M_total; ++wi) {
        int rm = win_idx[wi];
        for (int sub = 0; sub < 4; ++sub) {
            pos_hw_win[((size_t)wi * 4u + sub) * 2u + 0u] = pos_hw_raster[((size_t)rm * 4u + sub) * 2u + 0u];
            pos_hw_win[((size_t)wi * 4u + sub) * 2u + 1u] = pos_hw_raster[((size_t)rm * 4u + sub) * 2u + 1u];
        }
    }
}

static inline int vlm_run_encode_qwen(VlmEngine *eng, const VlmEncodeRequest *req,
                                      VlmVisManifest *out_manifest, VlmError *err) {
    /* Shared pre-enqueue admission checks (Section 3.1). */
    uint64_t total_rgb = 0ULL, total_patches = 0ULL;
    for (uint32_t m = 0; m < req->num_media; ++m) {
        const VlmMediaDesc &md = req->media[m];
        if (!md.h_in || !md.w_in || !md.t_frames || md.media_kind > VLM_MEDIA_VIDEO || md.reserved != 0u) {
            vlm_set_err(err, VLM_ERR_INVALID_ARG, VLM_DMA_DRAINED, "invalid media dim/kind at %u", m);
            return VLM_ERR_INVALID_ARG;
        }
        if (md.media_kind == VLM_MEDIA_IMAGE && md.t_frames != 1u) return VLM_ERR_INVALID_ARG;
        if (md.media_kind == VLM_MEDIA_VIDEO && (!std::isfinite(md.second_per_grid_t) || md.second_per_grid_t <= 0.0f))
            return VLM_ERR_INVALID_ARG;
        if (md.h_out < 28u || md.w_out < 28u || (md.h_out % 28u) || (md.w_out % 28u)) return VLM_ERR_INVALID_ARG;
        uint64_t gh = md.h_out / 14u, gw = md.w_out / 14u;
        if (gh > eng->cfg.max_grid_side || gw > eng->cfg.max_grid_side) return VLM_ERR_BOUNDS;
        uint64_t in_b = 0, hz_b = 0, rs_b = 0;
        if (!vlm_mul_u64((uint64_t)md.t_frames * md.h_in, (uint64_t)md.w_in * 3ULL, &in_b) ||
            !vlm_add_u64(total_rgb, in_b, &total_rgb) || total_rgb > eng->cfg.max_input_rgb_bytes) {
            vlm_set_err(err, VLM_ERR_BOUNDS, VLM_DMA_DRAINED, "RGB input exceeds max_input_rgb_bytes");
            return VLM_ERR_BOUNDS;
        }
        if (md.h_in != md.h_out || md.w_in != md.w_out) {
            if (!vlm_mul_u64(md.h_in, (uint64_t)md.w_out * 3ULL, &hz_b) || hz_b > eng->cfg.max_horiz_bytes ||
                !vlm_mul_u64(md.h_out, (uint64_t)md.w_out * 3ULL, &rs_b) || rs_b > eng->cfg.max_resized_bytes) {
                vlm_set_err(err, VLM_ERR_BOUNDS, VLM_DMA_DRAINED, "resize scratch exceeded at item %u", m);
                return VLM_ERR_BOUNDS;
            }
        }
        uint64_t gt = (md.media_kind == VLM_MEDIA_IMAGE) ? 1ULL : (((uint64_t)md.t_frames + 1ULL) / 2ULL);
        uint64_t pm = 0ULL;
        if (!vlm_mul3_u64(gt, gh, gw, &pm) || !vlm_add_u64(total_patches, pm, &total_patches) ||
            total_patches > eng->cfg.max_patches) return VLM_ERR_BOUNDS;
    }
    int rc = vlm_validate_span(eng, req->rgb_in, total_rgb, 0, err);
    if (rc != VLM_OK) return rc;
    uint64_t out_vis_bytes = (total_patches / 4ULL) * (uint64_t)eng->cfg.llm_hidden * 2ULL;
    if (req->out_vis) {
        rc = vlm_validate_span(eng, req->out_vis, out_vis_bytes, 1, err);
        if (rc != VLM_OK) return rc;
        if (vlm_spans_overlap(req->rgb_in, total_rgb, req->out_vis, out_vis_bytes)) return VLM_ERR_INVALID_ARG;
    }

    /* Carve vit_work pointers monotonically (matching vlm_arena_manifest.h). */
    uint8_t *cur = eng->d_work_base;
    uint64_t Np = eng->cfg.max_patches, Hv = eng->cfg.vit_hidden, Iv = eng->cfg.vit_inter_pad;
    uint64_t Mv = eng->cfg.max_vis, Hm = 4ULL * Hv, Hl = eng->cfg.llm_hidden;
    uint8_t *d_rgb_in     = vlm_carve_ptr(&cur, eng->cfg.max_input_rgb_bytes);
    uint8_t *d_rgb_horiz  = vlm_carve_ptr(&cur, eng->cfg.max_horiz_bytes);
    uint8_t *d_rgb_res    = vlm_carve_ptr(&cur, eng->cfg.max_resized_bytes);
    auto *d_patches       = (__nv_bfloat16 *)vlm_carve_ptr(&cur, Np * 1176ULL * 2ULL);
    auto *d_x             = (__nv_bfloat16 *)vlm_carve_ptr(&cur, Np * Hv * 2ULL);
    auto *d_x_norm        = (__nv_bfloat16 *)vlm_carve_ptr(&cur, Np * Hv * 2ULL);
    auto *d_qkv           = (__nv_bfloat16 *)vlm_carve_ptr(&cur, Np * 3ULL * Hv * 2ULL);
    auto *d_split_qkv     = (__nv_bfloat16 *)vlm_carve_ptr(&cur, 3ULL * (Np + VLM_TMA_GUARD_ROWS) * Hv * 2ULL);
    auto *d_attn_o        = (__nv_bfloat16 *)vlm_carve_ptr(&cur, Np * Hv * 2ULL);
    auto *d_mlp_gu        = (__nv_bfloat16 *)vlm_carve_ptr(&cur, 4096ULL * 2ULL * Iv * 2ULL);
    auto *d_mlp_act       = (__nv_bfloat16 *)vlm_carve_ptr(&cur, 4096ULL * Iv * 2ULL);
    auto *d_merger_h      = (__nv_bfloat16 *)vlm_carve_ptr(&cur, Mv * Hm * 2ULL);
    auto *d_v_win         = (__nv_bfloat16 *)vlm_carve_ptr(&cur, Mv * Hl * 2ULL);
    __nv_bfloat16 *d_Q = d_split_qkv;
    __nv_bfloat16 *d_K = d_Q + (Np + VLM_TMA_GUARD_ROWS) * Hv;
    __nv_bfloat16 *d_V = d_K + (Np + VLM_TMA_GUARD_ROWS) * Hv;

    /* Pre-overwrite invalidation of prior vis_epoch. */
    eng->vis_manifest.vis_epoch = 0ULL;
    eng->vis_manifest.num_media = 0u;
    eng->vis_manifest.total_vis_tokens = 0u;

    /* Build NaViT plan on host and stage RGB + index tables via pinned host staging. */
    std::vector<int32_t> win_idx, rev_idx, cu_seq, cu_win, pos_hw_win;
    int max_full = 0, max_win = 0;
    VlmVisManifest next_man;
    memset(&next_man, 0, sizeof(next_man));
    vlm_build_navit_plan(req->num_media, req->media, win_idx, rev_idx, cu_seq, cu_win,
                         pos_hw_win, max_full, max_win, next_man);

    int N = (int)total_patches, M = (int)(total_patches / 4ULL);
    const uint8_t *rgb_dev = d_rgb_in;
    if (req->rgb_in->mem_domain == VLM_MEM_HOST) {
        memcpy(eng->h_stage, req->rgb_in->ptr, (size_t)total_rgb);
        if (cudaMemcpyAsync(d_rgb_in, eng->h_stage, (size_t)total_rgb, cudaMemcpyHostToDevice, eng->stream) != cudaSuccess) {
            eng->dma_quarantined = 1u; eng->poisoned = 1u;
            vlm_set_err(err, VLM_ERR_CUDA, VLM_DMA_UNPROVEN_QUARANTINE, "encode RGB H2D failed");
            return VLM_ERR_CUDA;
        }
        rc = vlm_drain_stream(eng, err, "encode_rgb_h2d");
        if (rc != VLM_OK) return rc;
    } else {
        rgb_dev = (const uint8_t *)req->rgb_in->ptr;
    }
    /* Store pos_hw_win [N, 2] (8*N bytes) in d_merger_h (2560*N bytes, unused until after all ViT blocks). */
    int32_t *d_pos_hw = (int32_t *)d_merger_h;
    auto fail_drain = [&](int frc) -> int {
        if (frc == VLM_ERR_CUDA) eng->poisoned = 1u;
        int drc = vlm_drain_stream(eng, err, "encode_qwen_abort");
        if (drc != VLM_OK) return drc;
        vlm_set_err(err, frc, VLM_DMA_DRAINED, "Qwen2.5-VL encode aborted");
        return frc;
    };
    /* Build compact tile-to-segment maps (eliminates wasted blocks on uneven packed segments). */
    std::vector<uint32_t> tiles_full, tiles_win;
    auto build_tiles = [](const std::vector<int32_t> &cu, std::vector<uint32_t> &out) {
        for (size_t s = 0; s + 1 < cu.size(); ++s) {
            int nt = (cu[s + 1] - cu[s] + 127) / 128;
            for (int t = 0; t < nt; ++t) out.push_back(((uint32_t)s << 16) | (uint32_t)t);
        }
    };
    build_tiles(cu_seq, tiles_full); build_tiles(cu_win, tiles_win);
    /* Place tile maps inside idle d_merger_h after d_pos_hw (2560*Np B >> 10*N B for all valid configs). */
    uint32_t *d_tiles_full = (uint32_t *)(d_pos_hw + (size_t)2 * (size_t)N);
    uint32_t *d_tiles_win  = d_tiles_full + tiles_full.size();
    uint8_t *st_p = (uint8_t *)eng->h_stage;
    size_t o_win = 0, b_win = win_idx.size() * 4u;
    size_t o_rev = o_win + b_win, b_rev = rev_idx.size() * 4u;
    size_t o_cus = o_rev + b_rev, b_cus = cu_seq.size() * 4u;
    size_t o_cuw = o_cus + b_cus, b_cuw = cu_win.size() * 4u;
    size_t o_pos = o_cuw + b_cuw, b_pos = pos_hw_win.size() * 4u;
    size_t o_tf  = o_pos + b_pos, b_tf  = tiles_full.size() * 4u;
    size_t o_tw  = o_tf + b_tf,   b_tw  = tiles_win.size() * 4u;
    memcpy(st_p + o_win, win_idx.data(), b_win); memcpy(st_p + o_rev, rev_idx.data(), b_rev);
    memcpy(st_p + o_cus, cu_seq.data(), b_cus);  memcpy(st_p + o_cuw, cu_win.data(), b_cuw);
    memcpy(st_p + o_pos, pos_hw_win.data(), b_pos);
    if (b_tf) memcpy(st_p + o_tf, tiles_full.data(), b_tf);
    if (b_tw) memcpy(st_p + o_tw, tiles_win.data(), b_tw);
    if (cudaMemcpyAsync(eng->d_win_idx, st_p + o_win, b_win, cudaMemcpyHostToDevice, eng->stream) != cudaSuccess ||
        cudaMemcpyAsync(eng->d_rev_idx, st_p + o_rev, b_rev, cudaMemcpyHostToDevice, eng->stream) != cudaSuccess ||
        cudaMemcpyAsync(eng->d_cu_seqlens, st_p + o_cus, b_cus, cudaMemcpyHostToDevice, eng->stream) != cudaSuccess ||
        cudaMemcpyAsync(eng->d_cu_win_seqlens, st_p + o_cuw, b_cuw, cudaMemcpyHostToDevice, eng->stream) != cudaSuccess ||
        cudaMemcpyAsync(d_pos_hw, st_p + o_pos, b_pos, cudaMemcpyHostToDevice, eng->stream) != cudaSuccess ||
        (b_tf && cudaMemcpyAsync(d_tiles_full, st_p + o_tf, b_tf, cudaMemcpyHostToDevice, eng->stream) != cudaSuccess) ||
        (b_tw && cudaMemcpyAsync(d_tiles_win, st_p + o_tw, b_tw, cudaMemcpyHostToDevice, eng->stream) != cudaSuccess) ||
        cudaMemsetAsync(&eng->d_ctrl->encode_nonfinite, 0, sizeof(uint32_t), eng->stream) != cudaSuccess)
        return fail_drain(VLM_ERR_CUDA);
    rc = vlm_drain_stream(eng, err, "encode_tables_h2d");
    if (rc != VLM_OK) return rc;

    /* Per-frame bicubic resize + direct window-ordered half-patchify. */
    size_t rgb_off = 0;
    for (uint32_t m = 0; m < req->num_media; ++m) {
        const VlmMediaDesc &md = req->media[m];
        const VlmVisMediaEntry &me = next_man.entries[m];
        int num_p_slice = (int)((md.h_out / 14u) * (md.w_out / 14u));
        size_t frame_in_bytes = (size_t)md.h_in * md.w_in * 3u;
        for (uint32_t f = 0; f < md.t_frames; ++f) {
            const uint8_t *f_ptr = rgb_dev + rgb_off;
            rgb_off += frame_in_bytes;
            const uint8_t *f_ready = f_ptr;
            if (md.h_in != md.h_out || md.w_in != md.w_out) {
                vlm_launch_bicubic_resize(f_ptr, d_rgb_horiz, d_rgb_res,
                                          (int)md.h_in, (int)md.w_in, (int)md.h_out, (int)md.w_out, eng->stream);
                f_ready = d_rgb_res;
            }
            int t_idx = (md.media_kind == VLM_MEDIA_IMAGE) ? 0 : (int)(f / 2u);
            int t_slot = (md.media_kind == VLM_MEDIA_IMAGE) ? 2 :
                         ((f + 1u == md.t_frames && (md.t_frames & 1u)) ? 2 : (int)(f & 1u));
            k_vlm_qwen_patchify_frame<<<num_p_slice, 256, 0, eng->stream>>>(
                f_ready, d_patches, eng->d_rev_idx, (int)md.h_out, (int)md.w_out,
                (int)me.embed_offset, t_idx, t_slot);
        }
    }

    /* Patch embed GEMM: [N, 1176] @ W_patch_vid [1280, 1176]^T -> d_x [N, 1280]. */
    rc = vlm_chunked_gemm_bf16(eng, d_patches, Np, eng->q_patch_vid, d_x, Np, N, (int)Hv, 1176, 4096, 1, 0);
    if (rc != VLM_OK) return fail_drain(rc);

    /* 32 NaViT ViT blocks (fullatt = {7, 15, 23, 31}). */
    for (uint32_t l = 0; l < eng->cfg.vit_depth; ++l) {
        const VlmQwenVitLayerPtrs &W = eng->q_vit[l];
        k_vlm_rmsnorm<<<N, 256, 0, eng->stream>>>(d_x, W.norm1, d_x_norm, N, (int)Hv, 1e-6f);
        rc = vlm_chunked_gemm_bf16(eng, d_x_norm, Np, W.qkv_w, d_qkv, Np, N, (int)(3 * Hv), (int)Hv, 4096, 1, 0);
        if (rc != VLM_OK) return fail_drain(rc);
        k_vlm_vit_qkv_rope2d<<<N, 256, 0, eng->stream>>>(
            d_qkv, W.qkv_b, d_pos_hw, eng->d_rope2d_cos_sin, d_Q, d_K, d_V, N, (int)eng->cfg.max_grid_side);
        if (cudaGetLastError() != cudaSuccess) return fail_drain(VLM_ERR_CUDA);
        int is_full = (l == 7u || l == 15u || l == 23u || l == 31u);
        const int32_t *cu = is_full ? eng->d_cu_seqlens : eng->d_cu_win_seqlens;
        int nseq = is_full ? ((int)cu_seq.size() - 1) : ((int)cu_win.size() - 1);
        int mseq = is_full ? max_full : max_win;
        const uint32_t *tmap = is_full ? d_tiles_full : d_tiles_win;
        int ntiles = is_full ? (int)tiles_full.size() : (int)tiles_win.size();
        rc = vlm_dispatch_varlen_attn(eng->caps, req->opt_flags, d_Q, d_K, d_V, d_attn_o,
                                      cu, nseq, mseq, 16, 16, 80, rsqrtf(80.0f), 0, eng->stream, 0, tmap, ntiles);
        if (rc != VLM_OK) return fail_drain(rc);
        rc = vlm_chunked_gemm_bf16(eng, d_attn_o, Np, W.proj_w, d_x_norm, Np, N, (int)Hv, (int)Hv, 4096, 1, 0);
        if (rc != VLM_OK) return fail_drain(rc);
        k_vlm_add_bias_res<<<N, 256, 0, eng->stream>>>(d_x, d_x_norm, W.proj_b, N, (int)Hv);
        k_vlm_rmsnorm<<<N, 256, 0, eng->stream>>>(d_x, W.norm2, d_x_norm, N, (int)Hv, 1e-6f);
        /* Chunked SwiGLU MLP (M_vit_chunk = 4096, 3420->3424 padded, operand_base=0 for scratch!) */
        for (int start = 0; start < N; start += 4096) {
            int mc = (N - start < 4096) ? (N - start) : 4096;
            int mpad = (start + mc == N) ? vlm_pick_qwen_mpad(mc) : mc;
            rc = vlm_gemm_bf16_checked(eng, d_x_norm, (uint64_t)start, Np, W.gu_w,
                                       d_mlp_gu, 0ULL, 4096ULL, mc, mpad, (int)(2 * Iv), (int)Hv, 0);
            if (rc != VLM_OK) return fail_drain(rc);
            k_vlm_swiglu<<<mc, 256, 0, eng->stream>>>(d_mlp_gu, W.gu_b, d_mlp_act, mc, (int)Iv);
            rc = vlm_gemm_bf16_checked(eng, d_mlp_act, 0ULL, 4096ULL, W.down_w,
                                       d_attn_o, (uint64_t)start, Np, mc, mpad, (int)Hv, (int)Iv, 0);
            if (rc != VLM_OK) return fail_drain(rc);
        }
        k_vlm_add_bias_res<<<N, 256, 0, eng->stream>>>(d_x, d_attn_o, W.down_b, N, (int)Hv);
    }

    /* 2x2 Spatial Patch Merger -> explicit reverse_index scatter + atomic finiteness check! */
    k_vlm_rmsnorm<<<N, 256, 0, eng->stream>>>(d_x, eng->q_m_ln, d_x_norm, N, (int)Hv, 1e-6f);
    int mpad_m = vlm_pick_qwen_mpad(M);
    rc = vlm_gemm_bf16_checked(eng, d_x_norm, 0ULL, Mv, eng->q_m_w0, d_merger_h, 0ULL, Mv, M, mpad_m, (int)Hm, (int)Hm, 0);
    if (rc != VLM_OK) return fail_drain(rc);
    k_vlm_gelu_inplace<<<M, 256, 0, eng->stream>>>(d_merger_h, eng->q_m_b0, M, (int)Hm, 0);
    rc = vlm_gemm_bf16_checked(eng, d_merger_h, 0ULL, Mv, eng->q_m_w2, d_v_win, 0ULL, Mv, M, mpad_m, (int)Hl, (int)Hm, 0);
    if (rc != VLM_OK) return fail_drain(rc);
    k_vlm_add_bias_inplace<<<M, 256, 0, eng->stream>>>(d_v_win, eng->q_m_b2, M, (int)Hl);
    k_vlm_unpermute_to_persist<<<M, 256, 0, eng->stream>>>(
        d_v_win, eng->d_rev_idx, eng->d_vis_embed_buf, &eng->d_ctrl->encode_nonfinite, M, (int)Hl);
    if (cudaGetLastError() != cudaSuccess) return fail_drain(VLM_ERR_CUDA);

    if (cudaMemcpyAsync(eng->h_stage, &eng->d_ctrl->encode_nonfinite, sizeof(uint32_t), cudaMemcpyDeviceToHost, eng->stream) != cudaSuccess)
        return fail_drain(VLM_ERR_CUDA);
    rc = vlm_drain_stream(eng, err, "encode_qwen_finish");
    if (rc != VLM_OK) return rc;
    uint32_t enc_bad = 0u;
    memcpy(&enc_bad, eng->h_stage, sizeof(uint32_t));
    if (enc_bad) {
        vlm_set_err(err, VLM_ERR_NONFINITE, VLM_DMA_DRAINED, "nonfinite visual embedding detected; publication aborted");
        return VLM_ERR_NONFINITE;
    }
    if (req->out_vis) {
        if (req->out_vis->mem_domain == VLM_MEM_DEVICE) {
            if (cudaMemcpyAsync(req->out_vis->ptr, eng->d_vis_embed_buf, (size_t)out_vis_bytes, cudaMemcpyDeviceToDevice, eng->stream) != cudaSuccess)
                return fail_drain(VLM_ERR_CUDA);
            rc = vlm_drain_stream(eng, err, "encode_export_d2d");
        } else {
            if (cudaMemcpyAsync(eng->h_stage, eng->d_vis_embed_buf, (size_t)out_vis_bytes, cudaMemcpyDeviceToHost, eng->stream) != cudaSuccess)
                return fail_drain(VLM_ERR_CUDA);
            rc = vlm_drain_stream(eng, err, "encode_export_d2h");
            if (rc == VLM_OK) memcpy(req->out_vis->ptr, eng->h_stage, (size_t)out_vis_bytes);
        }
        if (rc != VLM_OK) return rc;
    }
    next_man.model_gen = eng->model_gen;
    next_man.vis_epoch = ++eng->vis_epoch_seq;
    eng->vis_manifest = next_man;
    if (out_manifest) *out_manifest = next_man;
    return VLM_OK;
}

#include "vlm_vit_siglip.cuh"

#endif /* ALIEN_VLM_VIT_ENGINE_CUH */
