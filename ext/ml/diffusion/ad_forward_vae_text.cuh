#ifndef AD_FORWARD_VAE_TEXT_CUH
#define AD_FORWARD_VAE_TEXT_CUH

#include "ad_engine_state.cuh"

#include <algorithm>
#include <cmath>

namespace ad {

/* Deterministic 3-step Chan-merge GroupNorm(32) + optional SiLU */
static inline void launch_vae_groupnorm(
    AdEngine& eng, const __nv_bfloat16* x, const NormW& w, __nv_bfloat16* y,
    int32_t B, int32_t H, int32_t W, int32_t C, int32_t apply_silu, cudaStream_t stream) {
    const int32_t G = 32;
    const int32_t P = AD_GN_MAX_PARTIALS;
    GnPartial* partials = eng.reg<GnPartial>(AD_REG_VAE_GN_STATS);
    GnFinal* finals     = reinterpret_cast<GnFinal*>(partials + static_cast<int64_t>(B) * G * P);

    if (G == 32 && (C == 128 || C == 256 || C == 512)) {
        ad_gn_partials_coalesced32_kernel<<<B * P, 1024, 0, stream>>>(x, partials, B, H * W, C, P);
    } else {
        ad_gn_partials_kernel<<<B * G * P, 256, 0, stream>>>(x, partials, B, H * W, C, G, P);
    }
    ad_gn_finalize_kernel<<<B * G, 32, 0, stream>>>(partials, finals, B * G, P, 1e-6f);
    int64_t total = static_cast<int64_t>(B) * H * W * C;
    int blocks = static_cast<int>(std::min<int64_t>((total + 255) / 256, 65535));
    if (apply_silu) {
        ad_gn_apply_kernel<true><<<blocks, 256, 0, stream>>>(x, y, finals, w.w, w.b, B, H * W, C, G);
    } else {
        ad_gn_apply_kernel<false><<<blocks, 256, 0, stream>>>(x, y, finals, w.w, w.b, B, H * W, C, G);
    }
}

/* Strip-tiled 3x3 NHWC Conv2d (with optional fused 2x nearest upsampling, zero-alias!) */
static inline cudaError_t launch_vae_conv3x3(
    AdEngine& eng, const __nv_bfloat16* x, const LinearW& w, __nv_bfloat16* y,
    int32_t B, int32_t H_in, int32_t W_in, int32_t C_in, int32_t C_out,
    int32_t upsample_2x, float beta, cudaStream_t stream, bool capturing,
    __nv_bfloat16* custom_im2col = nullptr, int64_t custom_im2col_cap = 0) {
    const int32_t H_out = upsample_2x ? (H_in * 2) : H_in;
    const int32_t W_out = upsample_2x ? (W_in * 2) : W_in;
    const int32_t K = 9 * C_in;
    __nv_bfloat16* im2col = custom_im2col ? custom_im2col : eng.reg<__nv_bfloat16>(AD_REG_VAE_IM2COL);
    const int64_t im2col_cap = custom_im2col ? custom_im2col_cap : eng.reg_bytes(AD_REG_VAE_IM2COL);
    const int64_t row_bytes = static_cast<int64_t>(W_out) * K * sizeof(__nv_bfloat16);
    const int64_t full_img_bytes = static_cast<int64_t>(H_out) * row_bytes;
    if (B > 1 && full_img_bytes > 0 && full_img_bytes * 2 <= im2col_cap) {
        /* Batched multi-image im2col + single Tensor Core GEMM (4x fewer launches & weight HBM reads!) */
        int32_t b_chunk = static_cast<int32_t>(std::min<int64_t>(B, im2col_cap / full_img_bytes));
        for (int32_t b0 = 0; b0 < B; b0 += b_chunk) {
            int32_t bc = std::min<int32_t>(b_chunk, B - b0);
            const __nv_bfloat16* xb = x + static_cast<int64_t>(b0) * H_in * W_in * C_in;
            __nv_bfloat16* yb = y + static_cast<int64_t>(b0) * H_out * W_out * C_out;
            int64_t pix = static_cast<int64_t>(bc) * H_out * W_out;
            int64_t vecs = ((C_in & 7) == 0) ? (pix * (C_in >> 3)) : (pix * K);
            int blocks = static_cast<int>(std::min<int64_t>((vecs + 255) / 256, 65535));
            if (upsample_2x) {
                ad_nhwc_im2col_3x3_strip_kernel<true><<<blocks, 256, 0, stream>>>(
                    xb, im2col, H_in, W_in, C_in, 0, H_out, bc);
            } else {
                ad_nhwc_im2col_3x3_strip_kernel<false><<<blocks, 256, 0, stream>>>(
                    xb, im2col, H_in, W_in, C_in, 0, H_out, bc);
            }
            cudaError_t ce = eng.lt_cache.gemm_rowmajor_bf16(
                im2col, w.w, w.b, yb,
                pix, C_out, K, K, C_out,
                GemmEpilogue::BIAS, beta, stream, capturing);
            if (ce != cudaSuccess) return ce;
        }
        return cudaSuccess;
    }

    int32_t strip_h = static_cast<int32_t>(std::max<int64_t>(1, im2col_cap / std::max<int64_t>(row_bytes, 1)));
    strip_h = std::min<int32_t>(strip_h, H_out);

    for (int32_t b = 0; b < B; ++b) {
        const __nv_bfloat16* xb = x + static_cast<int64_t>(b) * H_in * W_in * C_in;
        __nv_bfloat16* yb = y + static_cast<int64_t>(b) * H_out * W_out * C_out;
        for (int32_t y0 = 0; y0 < H_out; y0 += strip_h) {
            int32_t sh = std::min<int32_t>(strip_h, H_out - y0);
            int64_t pix = static_cast<int64_t>(sh) * W_out;
            int64_t vecs = ((C_in & 7) == 0) ? (pix * (C_in >> 3)) : (pix * K);
            int blocks = static_cast<int>(std::min<int64_t>((vecs + 255) / 256, 65535));
            if (upsample_2x) {
                ad_nhwc_im2col_3x3_strip_kernel<true><<<blocks, 256, 0, stream>>>(
                    xb, im2col, H_in, W_in, C_in, y0, sh, 1);
            } else {
                ad_nhwc_im2col_3x3_strip_kernel<false><<<blocks, 256, 0, stream>>>(
                    xb, im2col, H_in, W_in, C_in, y0, sh, 1);
            }
            cudaError_t ce = eng.lt_cache.gemm_rowmajor_bf16(
                im2col, w.w, w.b, yb + static_cast<int64_t>(y0) * W_out * C_out,
                static_cast<int64_t>(sh) * W_out, C_out, K, K, C_out,
                GemmEpilogue::BIAS, beta, stream, capturing);
            if (ce != cudaSuccess) return ce;
        }
    }
    return cudaSuccess;
}

/* Fused GroupNorm(32) + SiLU + Strip-tiled 3x3 NHWC Conv2d (eliminates intermediate H*W*C write+read!) */
static inline cudaError_t launch_vae_gn_silu_conv3x3(
    AdEngine& eng, const __nv_bfloat16* x, const NormW& nw, const LinearW& w, __nv_bfloat16* y,
    int32_t B, int32_t H, int32_t W, int32_t C_in, int32_t C_out,
    float beta, cudaStream_t stream, bool capturing,
    __nv_bfloat16* custom_im2col = nullptr, int64_t custom_im2col_cap = 0) {
    const int32_t G = 32;
    const int32_t P = AD_GN_MAX_PARTIALS;
    GnPartial* partials = eng.reg<GnPartial>(AD_REG_VAE_GN_STATS);
    GnFinal* finals     = reinterpret_cast<GnFinal*>(partials + static_cast<int64_t>(B) * G * P);
    if (C_in == 128 || C_in == 256 || C_in == 512) {
        ad_gn_partials_coalesced32_kernel<<<B * P, 1024, 0, stream>>>(x, partials, B, H * W, C_in, P);
    } else {
        ad_gn_partials_kernel<<<B * G * P, 256, 0, stream>>>(x, partials, B, H * W, C_in, G, P);
    }
    ad_gn_finalize_kernel<<<B * G, 32, 0, stream>>>(partials, finals, B * G, P, 1e-6f);

    const int32_t K = 9 * C_in;
    __nv_bfloat16* im2col = custom_im2col ? custom_im2col : eng.reg<__nv_bfloat16>(AD_REG_VAE_IM2COL);
    const int64_t im2col_cap = custom_im2col ? custom_im2col_cap : eng.reg_bytes(AD_REG_VAE_IM2COL);
    const int64_t row_bytes = static_cast<int64_t>(W) * K * sizeof(__nv_bfloat16);
    int32_t strip_h = static_cast<int32_t>(std::max<int64_t>(1, im2col_cap / std::max<int64_t>(row_bytes, 1)));
    strip_h = std::min<int32_t>(strip_h, H);

    for (int32_t b = 0; b < B; ++b) {
        const __nv_bfloat16* xb = x + static_cast<int64_t>(b) * H * W * C_in;
        __nv_bfloat16* yb = y + static_cast<int64_t>(b) * H * W * C_out;
        for (int32_t y0 = 0; y0 < H; y0 += strip_h) {
            int32_t sh = std::min<int32_t>(strip_h, H - y0);
            int64_t vecs = static_cast<int64_t>(sh) * W * (C_in >> 3);
            int blocks = static_cast<int>(std::min<int64_t>((vecs + 255) / 256, 65535));
            ad_nhwc_im2col_3x3_gn_silu_strip_kernel<<<blocks, 256, 0, stream>>>(
                xb, finals + b * G, nw.w, nw.b, im2col, H, W, C_in, G, y0, sh);
            cudaError_t ce = eng.lt_cache.gemm_rowmajor_bf16(
                im2col, w.w, w.b, yb + static_cast<int64_t>(y0) * W * C_out,
                static_cast<int64_t>(sh) * W, C_out, K, K, C_out,
                GemmEpilogue::BIAS, beta, stream, capturing);
            if (ce != cudaSuccess) return ce;
        }
    }
    return cudaGetLastError();
}

static inline bool ad_range_disjoint(const void* a, int64_t ab, const void* b, int64_t bb) {
    uintptr_t a0 = reinterpret_cast<uintptr_t>(a), a1 = a0 + static_cast<uintptr_t>(ab);
    uintptr_t b0 = reinterpret_cast<uintptr_t>(b), b1 = b0 + static_cast<uintptr_t>(bb);
    return a1 <= b0 || b1 <= a0;
}

static inline cudaError_t launch_vae_resnet(
    AdEngine& eng, const VaeResnetW& r,
    __nv_bfloat16* cur, __nv_bfloat16* alt, __nv_bfloat16* res,
    __nv_bfloat16** out_ptr,
    int32_t B, int32_t H, int32_t W, cudaStream_t stream, bool capturing,
    __nv_bfloat16* custom_im2col = nullptr, int64_t custom_im2col_cap = 0) {
    launch_vae_groupnorm(eng, cur, r.norm1, alt, B, H, W, r.c_in, 1, stream);
    cudaError_t ce = launch_vae_conv3x3(eng, alt, r.conv1, res, B, H, W, r.c_in, r.c_out, 0, 0.0f, stream, capturing, custom_im2col, custom_im2col_cap);
    if (ce != cudaSuccess) return ce;
    launch_vae_groupnorm(eng, res, r.norm2, alt, B, H, W, r.c_out, 1, stream);
    const int64_t io_bytes = static_cast<int64_t>(B) * H * W * r.c_out * static_cast<int64_t>(sizeof(__nv_bfloat16));
    if (r.has_shortcut) {
        ce = eng.lt_cache.gemm_rowmajor_bf16(
            cur, r.shortcut.w, r.shortcut.b, res,
            static_cast<int64_t>(B) * H * W, r.c_out, r.c_in, r.c_in, r.c_out,
            GemmEpilogue::BIAS, 0.0f, stream, capturing);
        if (ce != cudaSuccess) return ce;
        /* cur is now idle; reuse cur as im2col only if strictly disjoint from [alt, res] and larger than IM2COL */
        __nv_bfloat16* c2_col = custom_im2col;
        int64_t c2_cap = custom_im2col_cap;
        if (!c2_col && B > 1) {
            int64_t cur_cap = (cur == eng.reg<__nv_bfloat16>(AD_REG_VAE_PING)) ? eng.reg_bytes(AD_REG_VAE_PING)
                            : ((cur == eng.reg<__nv_bfloat16>(AD_REG_VAE_PONG)) ? eng.reg_bytes(AD_REG_VAE_PONG)
                            : ((cur == eng.reg<__nv_bfloat16>(AD_REG_VAE_RES)) ? eng.reg_bytes(AD_REG_VAE_RES) : 0));
            if (cur_cap > eng.reg_bytes(AD_REG_VAE_IM2COL) &&
                ad_range_disjoint(cur, cur_cap, alt, io_bytes) &&
                ad_range_disjoint(cur, cur_cap, res, io_bytes)) {
                c2_col = cur; c2_cap = cur_cap;
            }
        }
        ce = launch_vae_conv3x3(eng, alt, r.conv2, res, B, H, W, r.c_out, r.c_out, 0, 1.0f, stream, capturing, c2_col, c2_cap);
        if (ce != cudaSuccess) return ce;
        *out_ptr = res;
    } else {
        /* res is now idle (conv2 reads alt and accumulates into cur); reuse res only if strictly disjoint */
        __nv_bfloat16* c2_col = custom_im2col;
        int64_t c2_cap = custom_im2col_cap;
        if (!c2_col && B > 1) {
            int64_t res_cap = (res == eng.reg<__nv_bfloat16>(AD_REG_VAE_PING)) ? eng.reg_bytes(AD_REG_VAE_PING)
                            : ((res == eng.reg<__nv_bfloat16>(AD_REG_VAE_PONG)) ? eng.reg_bytes(AD_REG_VAE_PONG)
                            : ((res == eng.reg<__nv_bfloat16>(AD_REG_VAE_RES)) ? eng.reg_bytes(AD_REG_VAE_RES) : 0));
            if (res_cap > eng.reg_bytes(AD_REG_VAE_IM2COL) &&
                ad_range_disjoint(res, res_cap, alt, io_bytes) &&
                ad_range_disjoint(res, res_cap, cur, io_bytes)) {
                c2_col = res; c2_cap = res_cap;
            }
        }
        ce = launch_vae_conv3x3(eng, alt, r.conv2, cur, B, H, W, r.c_out, r.c_out, 0, 1.0f, stream, capturing, c2_col, c2_cap);
        if (ce != cudaSuccess) return ce;
        *out_ptr = cur;
    }
    return cudaSuccess;
}

/* Complete AutoencoderKL VAE Decoder (16-ch FLUX & 4-ch DiT) */
static inline cudaError_t launch_vae_decode(AdEngine& eng, cudaStream_t stream, bool capturing) {
    const auto& mc = eng.mc;
    const auto& rc = eng.rc;
    const auto& vw = eng.vae_w;
    auto& lt = eng.lt_cache;

    const int32_t B = rc.batch_size;
    const int32_t H_lat = rc.height / 8;
    const int32_t W_lat = rc.width / 8;
    const int32_t C_lat = mc.vae_latent_channels;

    const float* lat_f32     = eng.reg<float>(AD_REG_LAT_F32);
    __nv_bfloat16* ping      = eng.reg<__nv_bfloat16>(AD_REG_VAE_PING);
    __nv_bfloat16* pong      = eng.reg<__nv_bfloat16>(AD_REG_VAE_PONG);
    __nv_bfloat16* res       = eng.reg<__nv_bfloat16>(AD_REG_VAE_RES);
    __nv_bfloat16* vae_out   = eng.reg<__nv_bfloat16>(AD_REG_VAE_OUT);
    uint8_t*       rgb8      = eng.reg<uint8_t>(AD_REG_RGB8_OUT);
    const float inv_scale    = 1.0f / mc.vae_scaling_factor;

    /* 1. Inverse latent transform NCHW FP32 -> NHWC BF16 into ping (both FLUX & DiT store unpacked NCHW in LAT_F32!) */
    int64_t lat_n = static_cast<int64_t>(B) * C_lat * H_lat * W_lat;
    ad_vae_inv_latent_f32_nchw_to_nhwc_kernel<<<static_cast<int>((lat_n + 255) / 256), 256, 0, stream>>>(
        lat_f32, ping, B, C_lat, H_lat, W_lat, inv_scale, mc.vae_shift_factor);

    __nv_bfloat16* cur = ping;
    if (vw.use_post_quant_conv) {
        cudaError_t ce = lt.gemm_rowmajor_bf16(
            ping, vw.post_quant_conv.w, vw.post_quant_conv.b, pong,
            static_cast<int64_t>(B) * H_lat * W_lat, C_lat, C_lat, C_lat, C_lat,
            GemmEpilogue::BIAS, 0.0f, stream, capturing);
        if (ce != cudaSuccess) return ce;
        cur = pong;
    }

    /* 2. conv_in (C_lat -> 512) into res */
    cudaError_t ce = launch_vae_conv3x3(eng, cur, vw.conv_in, res, B, H_lat, W_lat, C_lat, 512, 0, 0.0f, stream, capturing);
    if (ce != cudaSuccess) return ce;
    cur = res;

    /* 3. mid_block: resnet[0] -> streamed chunked-Q D=512 attention -> resnet[1] */
    __nv_bfloat16* next_cur = nullptr;
    ce = launch_vae_resnet(eng, vw.mid_res[0], cur, ping, pong, &next_cur, B, H_lat, W_lat, stream, capturing);
    if (ce != cudaSuccess) return ce;
    cur = next_cur;

    {
        __nv_bfloat16* alt = (cur == ping) ? pong : ping;
        const int32_t S = H_lat * W_lat;
        const int32_t D = 512;
        const int32_t Br = std::min<int32_t>(256, S);
        const float scale = 1.0f / sqrtf(static_cast<float>(D));

        launch_vae_groupnorm(eng, cur, vw.mid_attn.group_norm, alt, B, H_lat, W_lat, D, 0, stream);
        /* Partition AD_REG_VAE_ATTN_SCRATCH (Br * S * 6 bytes):
         *   [0 .. Br*S*4)           -> scores_f32
         *   [Br*S*4 .. Br*S*6)      -> probs_bf16
         * And use AD_REG_VAE_IM2COL (48 MiB, unused during mid-block attn) for qkv [B*S, 1536]
         * (for B > 1 at 1024x1024, run QKV per batch item b inside IM2COL: 1*16384*1536*2 = 48 MiB exact!) */
        uint8_t* scr          = eng.reg<uint8_t>(AD_REG_VAE_ATTN_SCRATCH);
        float* scores_f32     = reinterpret_cast<float*>(scr);
        __nv_bfloat16* p_bf16 = reinterpret_cast<__nv_bfloat16*>(scr + static_cast<uint64_t>(Br) * S * 4);
        __nv_bfloat16* qkv    = eng.reg<__nv_bfloat16>(AD_REG_VAE_IM2COL);
        __nv_bfloat16* spare  = (cur != ping && alt != ping) ? ping : ((cur != pong && alt != pong) ? pong : res);

        for (int32_t b = 0; b < B; ++b) {
            const __nv_bfloat16* alt_b = alt + static_cast<int64_t>(b) * S * D;
            __nv_bfloat16* cur_b       = cur + static_cast<int64_t>(b) * S * D;
            ce = lt.gemm_rowmajor_bf16(alt_b, vw.mid_attn.qkv.w, vw.mid_attn.qkv.b, qkv,
                                       S, 3 * D, D, D, 3 * D, GemmEpilogue::BIAS, 0.0f, stream, capturing);
            if (ce != cudaSuccess) return ce;
            __nv_bfloat16* Qb = spare;
            __nv_bfloat16* Kb = spare + static_cast<int64_t>(S) * D;
            __nv_bfloat16* Vb = spare + static_cast<int64_t>(2) * S * D;
            int64_t sd = static_cast<int64_t>(S) * D;
            ad_dit_qkv_split_bf16_kernel<<<static_cast<int>((sd + 255) / 256), 256, 0, stream>>>(
                qkv, Qb, Kb, Vb, S, D);
            __nv_bfloat16* Ob = qkv;
            for (int32_t q0 = 0; q0 < S; q0 += Br) {
                int32_t qr = std::min<int32_t>(Br, S - q0);
                ce = lt.gemm_bf16_to_f32_scores(Qb + static_cast<int64_t>(q0) * D, Kb, scores_f32, qr, S, D, scale, stream);
                if (ce != cudaSuccess) return ce;
                ad_vae_attn_softmax_f32_to_bf16_kernel<<<qr, 256, 0, stream>>>(scores_f32, p_bf16, qr, S);
                ce = lt.gemm_bf16_pv(p_bf16, Vb, Ob + static_cast<int64_t>(q0) * D, qr, S, D, stream);
                if (ce != cudaSuccess) return ce;
            }
            ce = lt.gemm_rowmajor_bf16(Ob, vw.mid_attn.to_out.w, vw.mid_attn.to_out.b, cur_b,
                                       S, D, D, D, D, GemmEpilogue::BIAS, 1.0f, stream, capturing);
            if (ce != cudaSuccess) return ce;
        }
    }

    {
        __nv_bfloat16* alt = (cur == ping) ? pong : ping;
        __nv_bfloat16* spare = (cur == res) ? pong : res;
        if (alt == spare) spare = (cur == ping) ? res : ping;
        ce = launch_vae_resnet(eng, vw.mid_res[1], cur, alt, spare, &next_cur, B, H_lat, W_lat, stream, capturing);
        if (ce != cudaSuccess) return ce;
        cur = next_cur;
    }

    /* 4. up_blocks[0..3] with zero-alias {ping, pong, res} buffer schedule */
    int32_t H = H_lat, W = W_lat;
    for (int u = 0; u < 4; ++u) {
        for (int r = 0; r < 3; ++r) {
            const auto& rw = vw.up_blocks[u].resnets[r];
            if (u == 3 && r == 0) {
                const int64_t half_hw = static_cast<int64_t>(B) * (H / 2) * W;
                const int64_t full_hw = static_cast<int64_t>(B) * H * W;
                const int32_t G = 32, P = AD_GN_MAX_PARTIALS;
                GnPartial* partials = eng.reg<GnPartial>(AD_REG_VAE_GN_STATS);
                GnFinal* finals     = reinterpret_cast<GnFinal*>(partials + static_cast<int64_t>(B) * G * P);
                if (rw.c_in == 128 || rw.c_in == 256 || rw.c_in == 512) {
                    ad_gn_partials_coalesced32_kernel<<<B * P, 1024, 0, stream>>>(cur, partials, B, H * W, rw.c_in, P);
                } else {
                    ad_gn_partials_kernel<<<B * G * P, 256, 0, stream>>>(cur, partials, B, H * W, rw.c_in, G, P);
                }
                ad_gn_finalize_kernel<<<B * G, 32, 0, stream>>>(partials, finals, B * G, P, 1e-6f);

                const int32_t K = 9 * rw.c_in;
                const bool use_pong_col = (eng.reg_bytes(AD_REG_VAE_PONG) > eng.reg_bytes(AD_REG_VAE_IM2COL));
                __nv_bfloat16* im2col = use_pong_col ? pong : eng.reg<__nv_bfloat16>(AD_REG_VAE_IM2COL);
                int64_t im2col_cap_r0 = use_pong_col ? eng.reg_bytes(AD_REG_VAE_PONG) : eng.reg_bytes(AD_REG_VAE_IM2COL);
                int32_t strip_h = static_cast<int32_t>(std::max<int64_t>(1, im2col_cap_r0 / (static_cast<int64_t>(W) * K * 2)));
                strip_h = std::min<int32_t>(strip_h, H);
                for (int32_t b = 0; b < B; ++b) {
                    const __nv_bfloat16* xb = cur + static_cast<int64_t>(b) * H * W * rw.c_in;
                    __nv_bfloat16* yb = res + static_cast<int64_t>(b) * H * W * rw.c_out;
                    for (int32_t y0 = 0; y0 < H; y0 += strip_h) {
                        int32_t sh = std::min<int32_t>(strip_h, H - y0);
                        int64_t vecs = static_cast<int64_t>(sh) * W * (rw.c_in >> 3);
                        ad_nhwc_im2col_3x3_gn_silu_strip_kernel<<<static_cast<int>(std::min<int64_t>((vecs + 255) / 256, 65535)), 256, 0, stream>>>(
                            xb, finals + b * G, rw.norm1.w, rw.norm1.b, im2col, H, W, rw.c_in, G, y0, sh);
                        ce = lt.gemm_rowmajor_bf16(im2col, rw.conv1.w, rw.conv1.b, yb + static_cast<int64_t>(y0) * W * rw.c_out,
                                                   static_cast<int64_t>(sh) * W, rw.c_out, K, K, rw.c_out, GemmEpilogue::BIAS, 0.0f, stream, capturing);
                        if (ce != cudaSuccess) return ce;
                    }
                }
                ce = lt.gemm_rowmajor_bf16(cur, rw.shortcut.w, rw.shortcut.b, pong,
                                           half_hw, rw.c_out, rw.c_in, rw.c_in, rw.c_out, GemmEpilogue::BIAS, 0.0f, stream, capturing);
                if (ce != cudaSuccess) return ce;
                ce = lt.gemm_rowmajor_bf16(cur + half_hw * rw.c_in, rw.shortcut.w, rw.shortcut.b, ping + half_hw * rw.c_out,
                                           full_hw - half_hw, rw.c_out, rw.c_in, rw.c_in, rw.c_out, GemmEpilogue::BIAS, 0.0f, stream, capturing);
                if (ce != cudaSuccess) return ce;
                ce = cudaMemcpyAsync(ping, pong, static_cast<size_t>(half_hw * rw.c_out * sizeof(__nv_bfloat16)), cudaMemcpyDeviceToDevice, stream);
                if (ce != cudaSuccess) return ce;

                /* Reuse idle disjoint AD_REG_VAE_PONG (256 MiB at 1024x1024) + separate GN+SiLU (1x expf vs 9x!) */
                __nv_bfloat16* big_col = (eng.reg_bytes(AD_REG_VAE_PONG) > eng.reg_bytes(AD_REG_VAE_IM2COL)) ? pong : nullptr;
                int64_t big_cap = big_col ? eng.reg_bytes(AD_REG_VAE_PONG) : 0;
                __nv_bfloat16* ping_hi = ping + full_hw * rw.c_out;
                launch_vae_groupnorm(eng, res, rw.norm2, ping_hi, B, H, W, rw.c_out, 1, stream);
                ce = launch_vae_conv3x3(eng, ping_hi, rw.conv2, ping, B, H, W, rw.c_out, rw.c_out, 0, 1.0f, stream, capturing, big_col, big_cap);
                if (ce != cudaSuccess) return ce;
                cur = ping;
            } else if (u == 3) {
                const int64_t full_hw = static_cast<int64_t>(B) * H * W;
                __nv_bfloat16* big_col = (eng.reg_bytes(AD_REG_VAE_PONG) > eng.reg_bytes(AD_REG_VAE_IM2COL)) ? pong : nullptr;
                int64_t big_cap = big_col ? eng.reg_bytes(AD_REG_VAE_PONG) : 0;
                __nv_bfloat16* ping_hi = ping + full_hw * rw.c_out;
                ce = launch_vae_resnet(eng, rw, cur, ping_hi, res, &next_cur, B, H, W, stream, capturing, big_col, big_cap);
                if (ce != cudaSuccess) return ce;
                cur = next_cur;
            } else {
                __nv_bfloat16* alt = (cur == ping) ? res : ping;
                __nv_bfloat16* spare = (cur == pong) ? ((alt == ping) ? res : ping) : pong;
                ce = launch_vae_resnet(eng, rw, cur, alt, spare, &next_cur, B, H, W, stream, capturing);
                if (ce != cudaSuccess) return ce;
                cur = next_cur;
            }
        }
        if (vw.up_blocks[u].has_upsample) {
            __nv_bfloat16* dst = (u == 2) ? ping : ((cur == ping) ? res : ping);
            if (u == 2 && cur == ping) {
                int64_t cur_bytes = static_cast<int64_t>(B) * H * W * vw.up_blocks[u].out_ch * sizeof(__nv_bfloat16);
                ce = cudaMemcpyAsync(pong, cur, static_cast<size_t>(cur_bytes), cudaMemcpyDeviceToDevice, stream);
                if (ce != cudaSuccess) return ce;
                cur = pong;
            }
            __nv_bfloat16* up_col = nullptr;
            int64_t up_cap = 0;
            if (u == 2) {
                __nv_bfloat16* idle = (cur == res) ? pong : res;
                int64_t idle_cap = (idle == pong) ? eng.reg_bytes(AD_REG_VAE_PONG) : eng.reg_bytes(AD_REG_VAE_RES);
                if (idle_cap > eng.reg_bytes(AD_REG_VAE_IM2COL)) { up_col = idle; up_cap = idle_cap; }
            }
            ce = launch_vae_conv3x3(eng, cur, vw.up_blocks[u].upsample_conv, dst,
                                    B, H, W, vw.up_blocks[u].out_ch, vw.up_blocks[u].out_ch, 1, 0.0f, stream, capturing, up_col, up_cap);
            if (ce != cudaSuccess) return ce;
            cur = dst;
            H *= 2;
            W *= 2;
        }
    }

    __nv_bfloat16* norm_dst = (cur == res) ? ping : res;
    launch_vae_groupnorm(eng, cur, vw.conv_norm_out, norm_dst, B, H, W, 128, 1, stream);
    /* Direct zero-im2col fused conv_out (128->3) + RGB8 writeback: eliminates 4.8 GB HBM traffic! */
    {
        int64_t total_px = static_cast<int64_t>(B) * H * W;
        int64_t blocks = (total_px + 7) / 8; /* 8 warps = 256 threads per block = 8 pixels/block */
        if (blocks > 65535) blocks = 65535;
        ad_vae_conv_out_128_to_3_rgb8_kernel<<<static_cast<int>(blocks), 256, 0, stream>>>(
            norm_dst, vw.conv_out.w, vw.conv_out.b, vae_out, rgb8, B, H, W);
    }
    return cudaGetLastError();
}

/* CLIP-L + T5-XXL Text Encoders */
static inline cudaError_t launch_text_encoders(
    AdEngine& eng, int32_t clip_len, int32_t t5_len, cudaStream_t stream) {
    const int32_t B = eng.rc.batch_size;
    auto& lt = eng.lt_cache;
    const int32_t* tok_buf  = eng.reg<int32_t>(AD_REG_TXT_TOK_IDS);
    const int32_t* clip_ids = tok_buf;
    const int32_t* t5_ids   = tok_buf + static_cast<int64_t>(B) * 77;
    __nv_bfloat16* hid      = eng.reg<__nv_bfloat16>(AD_REG_TXT_HIDDEN);
    __nv_bfloat16* qkv      = eng.reg<__nv_bfloat16>(AD_REG_TXT_QKV);
    __nv_bfloat16* attn_out = eng.reg<__nv_bfloat16>(AD_REG_TXT_ATTN_OUT);
    __nv_bfloat16* ffn_a    = eng.reg<__nv_bfloat16>(AD_REG_TXT_FFN_A);
    __nv_bfloat16* ffn_b    = eng.reg<__nv_bfloat16>(AD_REG_TXT_FFN_B);
    int8_t* bkt_lut         = eng.reg<int8_t>(AD_REG_T5_BUCKET_LUT);
    __nv_bfloat16* clip_out = eng.reg<__nv_bfloat16>(AD_REG_POOLED_EMBEDS);
    __nv_bfloat16* t5_out   = eng.reg<__nv_bfloat16>(AD_REG_PROMPT_EMBEDS);

    /* 1. CLIP-L (12 layers, S=77, D=768, H=12, Dh=64, causal=1) */
    {
        const auto& cw = eng.clip_w;
        const int32_t S = clip_len, D = 768, H = 12, Dh = 64;
        ad_clip_embed_bf16_kernel<<<(B * S * D + 255) / 256, 256, 0, stream>>>(clip_ids, cw.tok_emb, cw.pos_emb, hid, B, S, D);
        __nv_bfloat16* Q = ffn_a;
        __nv_bfloat16* K = Q + static_cast<int64_t>(B) * S * D;
        __nv_bfloat16* V = K + static_cast<int64_t>(B) * S * D;
        for (int i = 0; i < 12; ++i) {
            const auto& l = cw.layers[i];
            ad_layernorm_affine_bf16_kernel<<<B * S, 256, 0, stream>>>(hid, l.ln1.w, l.ln1.b, attn_out, B * S, D, 1e-5f);
            cudaError_t ce = lt.gemm_rowmajor_bf16(attn_out, l.qkv.w, l.qkv.b, qkv, B * S, 3 * D, D, D, 3 * D, GemmEpilogue::BIAS, 0.0f, stream, false);
            if (ce != cudaSuccess) return ce;
            ad_dit_qkv_split_bf16_kernel<<<(B * S * D + 255) / 256, 256, 0, stream>>>(qkv, Q, K, V, B * S, D);
            ce = launch_fa2_tpl<64, 64, 64, 64>(eng, Q, K, V, attn_out, B, H, S, D, 1.0f / sqrtf(static_cast<float>(Dh)), 1, nullptr, nullptr, stream);
            if (ce != cudaSuccess) return ce;
            ce = lt.gemm_rowmajor_bf16(attn_out, l.out_proj.w, l.out_proj.b, hid, B * S, D, D, D, D, GemmEpilogue::BIAS, 1.0f, stream, false);
            if (ce != cudaSuccess) return ce;

            ad_layernorm_affine_bf16_kernel<<<B * S, 256, 0, stream>>>(hid, l.ln2.w, l.ln2.b, attn_out, B * S, D, 1e-5f);
            ce = lt.gemm_rowmajor_bf16(attn_out, l.fc1.w, l.fc1.b, ffn_b, B * S, 3072, D, D, 3072, GemmEpilogue::BIAS, 0.0f, stream, false);
            if (ce != cudaSuccess) return ce;
            ad_quick_gelu_inplace_bf16_kernel<<<(B * S * 3072 + 255) / 256, 256, 0, stream>>>(ffn_b, B * S * 3072);
            ce = lt.gemm_rowmajor_bf16(ffn_b, l.fc2.w, l.fc2.b, hid, B * S, D, 3072, 3072, D, GemmEpilogue::BIAS, 1.0f, stream, false);
            if (ce != cudaSuccess) return ce;
        }
        ad_layernorm_affine_bf16_kernel<<<B * S, 256, 0, stream>>>(hid, cw.final_ln.w, cw.final_ln.b, attn_out, B * S, D, 1e-5f);
        ad_clip_pool_eos_bf16_kernel<<<(B * D + 255) / 256, 256, 0, stream>>>(attn_out, clip_ids, clip_out, B, S, D, eng.mc.clip_eos_token_id);
    }

    /* 2. T5-XXL (24 layers, S=t5_len, D=4096, H=64, Dh=64, scale=1.0f, rel_bias).
     * Force deterministic cuBLASLt plan for T5 so text conditioning always holds <= 1.25x FP32 drift ratio
     * even when --autotune is enabled for the denoising/VAE trajectory. */
    {
        const int32_t saved_det = lt.deterministic_plan;
        lt.deterministic_plan = 1;
        auto restore_det = [&]() { lt.deterministic_plan = saved_det; };
        const auto& tw = eng.t5_w;
        const int32_t S = t5_len, D = 4096, H = 64;
        /* Deterministically rebuild T5 bucket LUT on GPU on every PHASE_TEXT invocation
         * (AD_REG_T5_BUCKET_LUT shares overlay space with PHASE_XFORM/PHASE_VAE!) */
        int32_t lut_n = 2 * S - 1;
        ad_build_t5_bucket_lut_kernel<<<(lut_n + 255) / 256, 256, 0, stream>>>(bkt_lut, S, 32, 128);
        ad_t5_embed_bf16_kernel<<<static_cast<int>((static_cast<int64_t>(B) * S * D + 255) / 256), 256, 0, stream>>>(t5_ids, tw.shared, hid, B, S, D);
        __nv_bfloat16* Q = ffn_a;
        __nv_bfloat16* K = Q + static_cast<int64_t>(B) * S * D;
        __nv_bfloat16* V = ffn_b;
        for (int i = 0; i < 24; ++i) {
            const auto& l = tw.layers[i];
            ad_t5_rmsnorm_bf16_kernel<<<B * S, 256, 0, stream>>>(hid, l.attn_ln, attn_out, B * S, D, 1e-6f);
            cudaError_t ce = lt.gemm_rowmajor_bf16(attn_out, l.qkv.w, nullptr, qkv, B * S, 3 * D, D, D, 3 * D, GemmEpilogue::NONE, 0.0f, stream, false);
            if (ce != cudaSuccess) { restore_det(); return ce; }
            ad_dit_qkv_split_bf16_kernel<<<static_cast<int>((static_cast<int64_t>(B) * S * D + 255) / 256), 256, 0, stream>>>(qkv, Q, K, V, B * S, D);
            ce = launch_fa2_tpl<64, 64, 64, 64>(eng, Q, K, V, attn_out, B, H, S, D, 1.0f, 0, tw.rel_bias, bkt_lut, stream);
            if (ce != cudaSuccess) { restore_det(); return ce; }
            ce = lt.gemm_rowmajor_bf16(attn_out, l.o_proj.w, nullptr, hid, B * S, D, D, D, D, GemmEpilogue::NONE, 1.0f, stream, false);
            if (ce != cudaSuccess) { restore_det(); return ce; }

            ad_t5_rmsnorm_bf16_kernel<<<B * S, 256, 0, stream>>>(hid, l.ff_ln, attn_out, B * S, D, 1e-6f);
            ce = lt.gemm_rowmajor_bf16(attn_out, l.wi_0.w, nullptr, ffn_a, B * S, 10240, D, D, 10240, GemmEpilogue::NONE, 0.0f, stream, false);
            if (ce != cudaSuccess) { restore_det(); return ce; }
            ce = lt.gemm_rowmajor_bf16(attn_out, l.wi_1.w, nullptr, ffn_b, B * S, 10240, D, D, 10240, GemmEpilogue::NONE, 0.0f, stream, false);
            if (ce != cudaSuccess) { restore_det(); return ce; }
            ad_t5_geglu_bf16_kernel<<<static_cast<int>((static_cast<int64_t>(B) * S * 10240 + 255) / 256), 256, 0, stream>>>(
                ffn_a, ffn_b, static_cast<int64_t>(B) * S * 10240);
            ce = lt.gemm_rowmajor_bf16(ffn_a, l.wo.w, nullptr, hid, B * S, D, 10240, 10240, D, GemmEpilogue::NONE, 1.0f, stream, false);
            if (ce != cudaSuccess) { restore_det(); return ce; }
        }
        ad_t5_rmsnorm_bf16_kernel<<<B * S, 256, 0, stream>>>(hid, tw.final_ln, t5_out, B * S, D, 1e-6f);
        restore_det();
    }
    return cudaGetLastError();
}

} /* namespace ad */

#endif /* AD_FORWARD_VAE_TEXT_CUH */
