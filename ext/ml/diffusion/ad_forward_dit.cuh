#ifndef AD_FORWARD_DIT_CUH
#define AD_FORWARD_DIT_CUH

#include "ad_engine_state.cuh"

namespace ad {

/* FLUX MMDiT one denoising step (or single-step oracle) */
static inline cudaError_t launch_flux_step(
    AdEngine& eng, int32_t fixed_step, const int32_t* d_step_ptr,
    int32_t apply_sched, cudaStream_t stream, bool capturing) {
    const auto& mc = eng.mc;
    const auto& rc = eng.rc;
    const auto& fw = eng.flux_w;
    auto& lt = eng.lt_cache;

    const int32_t B = rc.batch_size;
    const int32_t H_lat = rc.height / 8;
    const int32_t W_lat = rc.width / 8;
    const int32_t S_txt = rc.txt_len;
    const int32_t S_img = (H_lat / 2) * (W_lat / 2);
    const int32_t S_tot = S_txt + S_img;
    const int32_t D = mc.hidden_dim;       /* 3072 */
    const int32_t H = mc.num_heads;        /* 24 */
    const int32_t Dh = mc.head_dim;        /* 128 */
    const float eps = mc.norm_eps;         /* 1e-6f */
    const int64_t lat_elems = static_cast<int64_t>(B) * 16 * H_lat * W_lat;

    const AdScheduleTables* d_sched = eng.reg<AdScheduleTables>(AD_REG_SCHED_TABLES);
    const float* d_rope_cos = eng.reg<float>(AD_REG_ROPE_COS);
    const float* d_rope_sin = eng.reg<float>(AD_REG_ROPE_SIN);

    __nv_bfloat16* x_img   = eng.reg<__nv_bfloat16>(AD_REG_IMG_STREAM);
    __nv_bfloat16* x_txt   = eng.reg<__nv_bfloat16>(AD_REG_TXT_STREAM);
    __nv_bfloat16* x_jnt   = eng.reg<__nv_bfloat16>(AD_REG_JOINT_HIDDEN);
    __nv_bfloat16* norm_t  = eng.reg<__nv_bfloat16>(AD_REG_NORM_TMP);
    __nv_bfloat16* qkv_buf = eng.reg<__nv_bfloat16>(AD_REG_QKV_BUF);
    __nv_bfloat16* Q_pack  = eng.reg<__nv_bfloat16>(AD_REG_Q_PACK);
    __nv_bfloat16* K_pack  = eng.reg<__nv_bfloat16>(AD_REG_K_PACK);
    __nv_bfloat16* V_pack  = eng.reg<__nv_bfloat16>(AD_REG_V_PACK);
    __nv_bfloat16* cat_buf = eng.reg<__nv_bfloat16>(AD_REG_ATTN_MLP_CAT);
    __nv_bfloat16* ff_buf  = eng.reg<__nv_bfloat16>(AD_REG_FF_HIDDEN);
    __nv_bfloat16* mod_buf = eng.reg<__nv_bfloat16>(AD_REG_MOD_PARAMS);
    __nv_bfloat16* temb    = eng.reg<__nv_bfloat16>(AD_REG_TEMB);
    __nv_bfloat16* temb_s  = ff_buf;
    __nv_bfloat16* temb_t  = ff_buf + static_cast<int64_t>(B) * D;
    __nv_bfloat16* t5_in   = eng.reg<__nv_bfloat16>(AD_REG_PROMPT_EMBEDS);
    __nv_bfloat16* clip_in = eng.reg<__nv_bfloat16>(AD_REG_POOLED_EMBEDS);
    __nv_bfloat16* lat_bf  = eng.reg<__nv_bfloat16>(AD_REG_LAT_BF16);
    float*         lat_f32 = eng.reg<float>(AD_REG_LAT_F32);
    float*         raw_f32 = eng.reg<float>(AD_REG_RAW_MODEL_OUT);

    /* Sub-slices inside NORM_TMP ([B, S_tot, D]) for disjoint img / txt norm outputs */
    __nv_bfloat16* x_tnorm = norm_t;
    __nv_bfloat16* x_norm  = norm_t + static_cast<int64_t>(B) * S_txt * D;
    __nv_bfloat16* mod_img = mod_buf;
    __nv_bfloat16* mod_txt = mod_buf + static_cast<int64_t>(B) * 6 * D;

    /* 1. Pack latent [B, 16, H_lat, W_lat] BF16 -> [B, S_img, 64] BF16 into qkv_buf */
    ad_flux_pack_latents_bf16_kernel<<<static_cast<int>((lat_elems + 255) / 256), 256, 0, stream>>>(
        lat_bf, qkv_buf, B, H_lat, W_lat);

    /* 2. Timestep + Guidance + Pooled text embedding -> temb [B, 3072], temb_s = silu(temb) */
    ad_sinusoidal_embed_bf16_kernel<<<1, 128, 0, stream>>>(
        d_sched->timesteps, d_step_ptr, fixed_step, 0, 0.0f, norm_t, B, 256, 0.0f);
    cudaError_t ce = lt.gemm_rowmajor_bf16(norm_t, fw.time_lin1.w, fw.time_lin1.b, temb_s, B, D, 256, 256, D, GemmEpilogue::BIAS, 0.0f, stream, capturing);
    if (ce != cudaSuccess) return ce;
    ad_silu_inplace_bf16_kernel<<<(B * D + 255) / 256, 256, 0, stream>>>(temb_s, B * D);
    ce = lt.gemm_rowmajor_bf16(temb_s, fw.time_lin2.w, fw.time_lin2.b, temb, B, D, D, D, D, GemmEpilogue::BIAS, 0.0f, stream, capturing);
    if (ce != cudaSuccess) return ce;

    if (mc.guidance_embeds) {
        ad_sinusoidal_embed_bf16_kernel<<<1, 128, 0, stream>>>(
            nullptr, nullptr, 0, 1, eng.sched.guidance_scalar, norm_t, B, 256, 0.0f);
        ce = lt.gemm_rowmajor_bf16(norm_t, fw.guid_lin1.w, fw.guid_lin1.b, temb_s, B, D, 256, 256, D, GemmEpilogue::BIAS, 0.0f, stream, capturing);
        if (ce != cudaSuccess) return ce;
        ad_silu_inplace_bf16_kernel<<<(B * D + 255) / 256, 256, 0, stream>>>(temb_s, B * D);
        ce = lt.gemm_rowmajor_bf16(temb_s, fw.guid_lin2.w, fw.guid_lin2.b, temb_t, B, D, D, D, D, GemmEpilogue::BIAS, 0.0f, stream, capturing);
        if (ce != cudaSuccess) return ce;
        ad_add_inplace_bf16_kernel<<<(B * D + 255) / 256, 256, 0, stream>>>(temb, temb_t, B * D);
    }

    ce = lt.gemm_rowmajor_bf16(clip_in, fw.text_lin1.w, fw.text_lin1.b, temb_s, B, D, 768, 768, D, GemmEpilogue::BIAS, 0.0f, stream, capturing);
    if (ce != cudaSuccess) return ce;
    ad_silu_inplace_bf16_kernel<<<(B * D + 255) / 256, 256, 0, stream>>>(temb_s, B * D);
    ce = lt.gemm_rowmajor_bf16(temb_s, fw.text_lin2.w, fw.text_lin2.b, temb_t, B, D, D, D, D, GemmEpilogue::BIAS, 0.0f, stream, capturing);
    if (ce != cudaSuccess) return ce;
    ad_add_inplace_bf16_kernel<<<(B * D + 255) / 256, 256, 0, stream>>>(temb, temb_t, B * D);
    /* Every FLUX block consumes silu(temb) directly -> apply in-place in AD_REG_TEMB! */
    ad_silu_inplace_bf16_kernel<<<(B * D + 255) / 256, 256, 0, stream>>>(temb, B * D);
    temb_s = temb;

    /* 3. Input projections: x_embedder (64->3072) and context_embedder (4096->3072) */
    ce = lt.gemm_rowmajor_bf16(qkv_buf, fw.x_emb.w, fw.x_emb.b, x_img, B * S_img, D, 64, 64, D, GemmEpilogue::BIAS, 0.0f, stream, capturing);
    if (ce != cudaSuccess) return ce;
    ce = lt.gemm_rowmajor_bf16(t5_in, fw.ctx_emb.w, fw.ctx_emb.b, x_txt, B * S_txt, D, 4096, 4096, D, GemmEpilogue::BIAS, 0.0f, stream, capturing);
    if (ce != cudaSuccess) return ce;

    /* Helper: M=1 custom HBM-saturating GEMV for B==1 AdaLN modulations (pure CUDA kernel, zero ws_ptr!), else cuBLASLt */
    auto run_mod_lin = [&](const __nv_bfloat16* x_in, const LinearW& lw, __nv_bfloat16* y_out, int32_t out_n, cudaStream_t s) -> cudaError_t {
        if (B == 1 && (D & 7) == 0 && D <= 4096) {
            ad_gemv_bf16_bias_kernel<<<(out_n + 7) / 8, 256, static_cast<size_t>(D) * sizeof(float), s>>>(
                x_in, lw.w, lw.b, y_out, out_n, D);
            return cudaGetLastError();
        }
        return lt.gemm_rowmajor_bf16(x_in, lw.w, lw.b, y_out, B, out_n, D, D, out_n, GemmEpilogue::BIAS, 0.0f, s, capturing);
    };

    /* 4. Double-Stream Blocks (zero-copy B==1 joint split + stream2 QK-norm/RoPE & FA2||norm_lin overlap!) */
    const int64_t mod6 = 6LL * D;
    if (mc.num_layers > 0) {
        ce = run_mod_lin(temb_s, fw.dbl[0].norm1_lin, mod_img, 6 * D, stream); if (ce != cudaSuccess) return ce;
        ce = run_mod_lin(temb_s, fw.dbl[0].norm1_ctx_lin, mod_txt, 6 * D, stream); if (ce != cudaSuccess) return ce;
        ad_adaln_layernorm_bf16_kernel<<<B * S_img, 256, 0, stream>>>(
            x_img, mod_img, mod_img + D, x_norm, B * S_img, S_img, D, mod6, eps);
        ad_adaln_layernorm_bf16_kernel<<<B * S_txt, 256, 0, stream>>>(
            x_txt, mod_txt, mod_txt + D, x_tnorm, B * S_txt, S_txt, D, mod6, eps);
    }
    for (int32_t l = 0; l < mc.num_layers; ++l) {
        const auto& b = fw.dbl[l];
        __nv_bfloat16* qkv_txt = qkv_buf;
        __nv_bfloat16* qkv_img = qkv_buf + static_cast<int64_t>(B) * S_txt * 3 * D;

        /* Stream 1: txt QKV GEMM -> fork txt QK-norm+RoPE onto stream2 while stream1 runs img QKV GEMM! */
        ce = lt.gemm_rowmajor_bf16(x_tnorm, b.qkv_txt.w, b.qkv_txt.b, qkv_txt, B * S_txt, 3 * D, D, D, 3 * D, GemmEpilogue::BIAS, 0.0f, stream, capturing);
        if (ce != cudaSuccess) return ce;
        cudaStream_t st2 = eng.stream2;
        ce = cudaEventRecord(eng.ev_fork, stream); if (ce != cudaSuccess) return ce;
        ce = cudaStreamWaitEvent(st2, eng.ev_fork, 0); if (ce != cudaSuccess) return ce;
        ad_qkv_qknorm_rope_pack_bf16_kernel<<<static_cast<int>((static_cast<int64_t>(B) * S_txt * H + 3) / 4), 128, 0, st2>>>(
            qkv_txt, b.norm_added_q, b.norm_added_k, d_rope_cos, d_rope_sin,
            Q_pack, K_pack, V_pack, B, S_txt, S_tot, 0, H, 3 * D, eps);
        ce = cudaEventRecord(eng.ev_join, st2); if (ce != cudaSuccess) return ce;

        ce = lt.gemm_rowmajor_bf16(x_norm, b.qkv_img.w, b.qkv_img.b, qkv_img, B * S_img, 3 * D, D, D, 3 * D, GemmEpilogue::BIAS, 0.0f, stream, capturing);
        if (ce != cudaSuccess) return ce;
        ad_qkv_qknorm_rope_pack_bf16_kernel<<<static_cast<int>((static_cast<int64_t>(B) * S_img * H + 3) / 4), 128, 0, stream>>>(
            qkv_img, b.norm_q, b.norm_k, d_rope_cos, d_rope_sin,
            Q_pack, K_pack, V_pack, B, S_img, S_tot, S_txt, H, 3 * D, eps);
        ce = cudaStreamWaitEvent(stream, eng.ev_join, 0); if (ce != cudaSuccess) return ce;

        /* Overlap 100% HBM-bound next-block norm1_lin GEMV (st2 -> idle cat_buf) with 100% compute-bound FA2 (stream)! */
        __nv_bfloat16* nxt_img = cat_buf;
        __nv_bfloat16* nxt_txt = cat_buf + static_cast<int64_t>(B) * 6 * D;
        bool async_nxt_mod = (l + 1 < mc.num_layers && B == 1 && (D & 7) == 0 && D <= 4096);
        if (async_nxt_mod) {
            ce = run_mod_lin(temb_s, fw.dbl[l + 1].norm1_lin, nxt_img, 6 * D, st2); if (ce != cudaSuccess) return ce;
            ce = run_mod_lin(temb_s, fw.dbl[l + 1].norm1_ctx_lin, nxt_txt, 6 * D, st2); if (ce != cudaSuccess) return ce;
            ce = cudaEventRecord(eng.ev_mod, st2); if (ce != cudaSuccess) return ce;
        }

        /* Joint FA2 -> x_jnt [B, S_tot, D] */
        ce = launch_fa2_d128_flux(eng, Q_pack, K_pack, V_pack, x_jnt, B, H, S_tot, D,
                                  1.0f / sqrtf(static_cast<float>(Dh)), stream);
        if (ce != cudaSuccess) return ce;

        /* Zero-copy split for B == 1 (x_jnt is already [S_txt, D] followed contiguously by [S_img, D]!) */
        const __nv_bfloat16* attn_txt = x_jnt;
        const __nv_bfloat16* attn_img = x_jnt + static_cast<int64_t>(S_txt) * D;
        if (B > 1) {
            int64_t j_elems = static_cast<int64_t>(B) * S_tot * D;
            ad_split_joint_stream_bf16_kernel<<<static_cast<int>(std::min<int64_t>((j_elems + 255) / 256, 65535)), 256, 0, stream>>>(
                x_jnt, x_tnorm, x_norm, B, S_txt, S_img, D);
            attn_txt = x_tnorm;
            attn_img = x_norm;
        }

        ce = lt.gemm_rowmajor_bf16(attn_img, b.to_out.w, b.to_out.b, qkv_img, B * S_img, D, D, D, D, GemmEpilogue::BIAS, 0.0f, stream, capturing);
        if (ce != cudaSuccess) return ce;
        ce = lt.gemm_rowmajor_bf16(attn_txt, b.to_add_out.w, b.to_add_out.b, qkv_txt, B * S_txt, D, D, D, D, GemmEpilogue::BIAS, 0.0f, stream, capturing);
        if (ce != cudaSuccess) return ce;

        ad_gated_residual_adaln_bf16_kernel<<<B * S_img, 256, 0, stream>>>(
            x_img, qkv_img, mod_img + 2 * D, mod_img + 3 * D, mod_img + 4 * D, x_norm, B * S_img, S_img, D, mod6, eps);
        ad_gated_residual_adaln_bf16_kernel<<<B * S_txt, 256, 0, stream>>>(
            x_txt, qkv_txt, mod_txt + 2 * D, mod_txt + 3 * D, mod_txt + 4 * D, x_tnorm, B * S_txt, S_txt, D, mod6, eps);

        ce = lt.gemm_rowmajor_bf16(x_norm, b.ff0.w, b.ff0.b, ff_buf, B * S_img, 4 * D, D, D, 4 * D, GemmEpilogue::GELU_BIAS, 0.0f, stream, capturing);
        if (ce != cudaSuccess) return ce;
        ce = lt.gemm_rowmajor_bf16(ff_buf, b.ff2.w, b.ff2.b, qkv_img, B * S_img, D, 4 * D, 4 * D, D, GemmEpilogue::BIAS, 0.0f, stream, capturing);
        if (ce != cudaSuccess) return ce;

        ce = lt.gemm_rowmajor_bf16(x_tnorm, b.ff_ctx0.w, b.ff_ctx0.b, ff_buf, B * S_txt, 4 * D, D, D, 4 * D, GemmEpilogue::GELU_BIAS, 0.0f, stream, capturing);
        if (ce != cudaSuccess) return ce;
        ce = lt.gemm_rowmajor_bf16(ff_buf, b.ff_ctx2.w, b.ff_ctx2.b, qkv_txt, B * S_txt, D, 4 * D, 4 * D, D, GemmEpilogue::BIAS, 0.0f, stream, capturing);
        if (ce != cudaSuccess) return ce;

        if (l + 1 < mc.num_layers) {
            if (async_nxt_mod) {
                ce = cudaStreamWaitEvent(stream, eng.ev_mod, 0); if (ce != cudaSuccess) return ce;
            } else {
                ce = run_mod_lin(temb_s, fw.dbl[l + 1].norm1_lin, nxt_img, 6 * D, stream); if (ce != cudaSuccess) return ce;
                ce = run_mod_lin(temb_s, fw.dbl[l + 1].norm1_ctx_lin, nxt_txt, 6 * D, stream); if (ce != cudaSuccess) return ce;
            }
            ad_gated_residual_adaln_bf16_kernel<<<B * S_img, 256, 0, stream>>>(
                x_img, qkv_img, mod_img + 5 * D, nxt_img, nxt_img + D, x_norm, B * S_img, S_img, D, mod6, eps);
            ad_gated_residual_adaln_bf16_kernel<<<B * S_txt, 256, 0, stream>>>(
                x_txt, qkv_txt, mod_txt + 5 * D, nxt_txt, nxt_txt + D, x_tnorm, B * S_txt, S_txt, D, mod6, eps);
            ce = cudaMemcpyAsync(mod_img, nxt_img, static_cast<size_t>(B) * 12 * D * sizeof(__nv_bfloat16), cudaMemcpyDeviceToDevice, stream);
            if (ce != cudaSuccess) return ce;
        } else {
            int64_t img_el = static_cast<int64_t>(B) * S_img * D;
            ad_gated_residual_bf16_kernel<<<static_cast<int>(std::min<int64_t>((img_el + 255) / 256, 65535)), 256, 0, stream>>>(
                x_img, qkv_img, mod_img + 5 * D, img_el, S_img, D, mod6);
            int64_t txt_el = static_cast<int64_t>(B) * S_txt * D;
            ad_gated_residual_bf16_kernel<<<static_cast<int>(std::min<int64_t>((txt_el + 255) / 256, 65535)), 256, 0, stream>>>(
                x_txt, qkv_txt, mod_txt + 5 * D, txt_el, S_txt, D, mod6);
        }
    }

    /* 5. Pack [txt, img] -> x_jnt [B, S_tot, D] and run Single-Stream Blocks */
    {
        int64_t j_elems = static_cast<int64_t>(B) * S_tot * D;
        ad_pack_joint_stream_bf16_kernel<<<static_cast<int>(std::min<int64_t>((j_elems + 255) / 256, 65535)), 256, 0, stream>>>(
            x_txt, x_img, x_jnt, B, S_txt, S_img, D);
    }
    const int64_t mod3 = 3LL * D;
    if (mc.num_single_layers > 0) {
        ce = run_mod_lin(temb_s, fw.sgl[0].norm_lin, mod_img, 3 * D, stream); if (ce != cudaSuccess) return ce;
        ad_adaln_layernorm_bf16_kernel<<<B * S_tot, 256, 0, stream>>>(
            x_jnt, mod_img, mod_img + D, norm_t, B * S_tot, S_tot, D, mod3, eps);
    }
    for (int32_t l = 0; l < mc.num_single_layers; ++l) {
        const auto& b = fw.sgl[l];
        __nv_bfloat16* mod_cur = ((l & 1) == 0) ? mod_img : mod_txt;
        __nv_bfloat16* mod_nxt = ((l & 1) == 0) ? mod_txt : mod_img;

        /* Native CUDA Graph fork/join overlap (zero extra memory, zero ws_ptr conflict!):
         *   Overlap 1: stream2 runs qknorm+RoPE while stream1 runs mlp_4D_gelu GEMM!
         *   Overlap 2: stream2 runs next block's HBM-bound M=1 norm_lin GEMV while stream1 runs compute-bound FA2! */
        ce = lt.gemm_rowmajor_bf16(norm_t, b.qkv_mlp.w, b.qkv_mlp.b, qkv_buf,
                                   B * S_tot, 3 * D, D, D, 3 * D, GemmEpilogue::BIAS, 0.0f, stream, capturing);
        if (ce != cudaSuccess) return ce;

        cudaStream_t st2 = eng.stream2;
        ce = cudaEventRecord(eng.ev_fork, stream);
        if (ce != cudaSuccess) return ce;
        ce = cudaStreamWaitEvent(st2, eng.ev_fork, 0);
        if (ce != cudaSuccess) return ce;

        /* Stream 2: QK-norm + RoPE pack (pure CUDA cores, zero ws_ptr!) */
        ad_qkv_qknorm_rope_pack_bf16_kernel<<<static_cast<int>((static_cast<int64_t>(B) * S_tot * H + 3) / 4), 128, 0, st2>>>(
            qkv_buf, b.norm_q, b.norm_k, d_rope_cos, d_rope_sin,
            Q_pack, K_pack, V_pack, B, S_tot, S_tot, 0, H, 3 * D, eps);
        ce = cudaEventRecord(eng.ev_join, st2);
        if (ce != cudaSuccess) return ce;

        /* Stream 1: Contiguous MLP 4*D GELU_BIAS into ff_buf (ldy=4*D, overlaps 100% with stream2 RoPE!) */
        ce = lt.gemm_rowmajor_bf16(norm_t, b.qkv_mlp.w + static_cast<int64_t>(3 * D) * D,
                                   b.qkv_mlp.b + 3 * D, ff_buf,
                                   B * S_tot, 4 * D, D, D, 4 * D, GemmEpilogue::GELU_BIAS, 0.0f, stream, capturing);
        if (ce != cudaSuccess) return ce;

        /* Join RoPE before FA2; launch next block's M=1 norm_lin GEMV on st2 in parallel with FA2! */
        ce = cudaStreamWaitEvent(stream, eng.ev_join, 0);
        if (ce != cudaSuccess) return ce;
        bool async_sgl_mod = (l + 1 < mc.num_single_layers && B == 1 && (D & 7) == 0 && D <= 4096);
        if (async_sgl_mod) {
            ce = run_mod_lin(temb_s, fw.sgl[l + 1].norm_lin, mod_nxt, 3 * D, st2); if (ce != cudaSuccess) return ce;
            ce = cudaEventRecord(eng.ev_mod, st2); if (ce != cudaSuccess) return ce;
        }
        ce = launch_fa2_d128_flux(eng, Q_pack, K_pack, V_pack, cat_buf, B, H, S_tot, D,
                                  1.0f / sqrtf(static_cast<float>(Dh)), stream);
        if (ce != cudaSuccess) return ce;

        if (l + 1 < mc.num_single_layers && !async_sgl_mod) {
            ce = run_mod_lin(temb_s, fw.sgl[l + 1].norm_lin, mod_nxt, 3 * D, stream); if (ce != cudaSuccess) return ce;
        }

        /* Contiguous split proj_out with exact FP32 accumulation (single BF16 round of attn + mlp + bias!):
         * proj_f32 occupies cat_buf + B*S_tot*D [B*S_tot, D] FP32 (inside AD_REG_ATTN_MLP_CAT = 3*D BF16). */
        float* proj_f32 = reinterpret_cast<float*>(cat_buf + static_cast<int64_t>(B) * S_tot * D);
        ce = lt.gemm_rowmajor_bf16_to_f32(cat_buf, b.proj_out_attn.w, proj_f32,
                                          B * S_tot, D, D, D, D, 0.0f, stream, capturing);
        if (ce != cudaSuccess) return ce;
        ce = lt.gemm_rowmajor_bf16_to_f32(ff_buf, b.proj_out_mlp.w, proj_f32,
                                          B * S_tot, D, 4 * D, 4 * D, D, 1.0f, stream, capturing);
        if (ce != cudaSuccess) return ce;

        if (l + 1 < mc.num_single_layers) {
            if (async_sgl_mod) {
                ce = cudaStreamWaitEvent(stream, eng.ev_mod, 0); if (ce != cudaSuccess) return ce;
            }
            ad_gated_residual_adaln_f32_bias_bf16_kernel<<<B * S_tot, 256, 0, stream>>>(
                x_jnt, proj_f32, b.proj_out_attn.b, mod_cur + 2 * D, mod_nxt, mod_nxt + D, norm_t,
                B * S_tot, S_tot, D, mod3, eps);
        } else {
            int64_t j_el = static_cast<int64_t>(B) * S_tot * D;
            ad_gated_residual_f32_bias_bf16_kernel<<<static_cast<int>(std::min<int64_t>((j_el + 255) / 256, 65535)), 256, 0, stream>>>(
                x_jnt, proj_f32, b.proj_out_attn.b, mod_cur + 2 * D, j_el, S_tot, D, mod3);
        }
    }

    /* 6. Slice image stream, AdaLayerNormContinuous (scale FIRST [0], shift SECOND [D]!), proj_out, unpack -> raw_f32 */
    {
        int64_t img_el = static_cast<int64_t>(B) * S_img * D;
        ad_slice_img_stream_bf16_kernel<<<static_cast<int>(std::min<int64_t>((img_el + 255) / 256, 65535)), 256, 0, stream>>>(
            x_jnt, x_img, B, S_txt, S_img, D);
    }
    ce = run_mod_lin(temb_s, fw.norm_out_lin, mod_img, 2 * D, stream); if (ce != cudaSuccess) return ce;
    ad_adaln_layernorm_bf16_kernel<<<B * S_img, 256, 0, stream>>>(
        x_img, mod_img + D, mod_img, x_norm, B * S_img, S_img, D, 2 * D, eps);
    ce = lt.gemm_rowmajor_bf16(x_norm, fw.proj_out.w, fw.proj_out.b, qkv_buf, B * S_img, 64, D, D, 64, GemmEpilogue::BIAS, 0.0f, stream, capturing);
    if (ce != cudaSuccess) return ce;
    ad_flux_unpack_to_f32_kernel<<<static_cast<int>((lat_elems + 255) / 256), 256, 0, stream>>>(
        qkv_buf, raw_f32, B, H_lat, W_lat);

    /* 7. Optional FlowMatchEuler scheduler update */
    if (apply_sched) {
        ad_step_flow_euler_kernel<<<static_cast<int>((lat_elems + 255) / 256), 256, 0, stream>>>(
            raw_f32, d_sched->sigmas, d_step_ptr, fixed_step, lat_bf, lat_f32, lat_elems, rc.state_dtype);
    }
    return cudaSuccess;
}

/* DiT-XL/2 one CFG denoising step (or single-step oracle) */
static inline cudaError_t launch_dit_step(
    AdEngine& eng, int32_t fixed_step, const int32_t* d_step_ptr,
    int32_t apply_sched, bool write_debug_eps, cudaStream_t stream, bool capturing) {
    const auto& mc = eng.mc;
    const auto& rc = eng.rc;
    const auto& dw = eng.dit_w;
    auto& lt = eng.lt_cache;

    const int32_t B = rc.batch_size;
    const int32_t B2 = 2 * B;
    const int32_t S = 256;
    const int32_t D = mc.hidden_dim;       /* 1152 */
    const int32_t H = mc.num_heads;        /* 16 */
    const int32_t Dh = mc.head_dim;        /* 72 */
    const float eps = 1e-6f;               /* AdaLayerNormZero (norm1) & final norm_out strictly use 1e-6f; norm3 uses mc.norm_eps (1e-5f) */

    const AdScheduleTables* d_sched = eng.reg<AdScheduleTables>(AD_REG_SCHED_TABLES);
    const int32_t* d_cls    = eng.reg<int32_t>(AD_REG_CLASS_IDS);
    const __nv_bfloat16* d_pos = eng.reg<__nv_bfloat16>(AD_REG_POS_EMB);

    __nv_bfloat16* lat_bf  = eng.reg<__nv_bfloat16>(AD_REG_LAT_BF16);
    float*         lat_f32 = eng.reg<float>(AD_REG_LAT_F32);
    float*         prev_x0 = eng.reg<float>(AD_REG_DPM_PREV_X0);
    float*         raw_f32 = eng.reg<float>(AD_REG_RAW_MODEL_OUT);
    float*         cfg_eps = eng.reg<float>(AD_REG_CFG_EPS);
    __nv_bfloat16* x_img   = eng.reg<__nv_bfloat16>(AD_REG_IMG_STREAM);
    __nv_bfloat16* norm_t  = eng.reg<__nv_bfloat16>(AD_REG_NORM_TMP);
    __nv_bfloat16* qkv_buf = eng.reg<__nv_bfloat16>(AD_REG_QKV_BUF);
    __nv_bfloat16* O_buf   = eng.reg<__nv_bfloat16>(AD_REG_JOINT_HIDDEN);
    __nv_bfloat16* ff_buf  = eng.reg<__nv_bfloat16>(AD_REG_FF_HIDDEN);
    __nv_bfloat16* mod_ping = eng.reg<__nv_bfloat16>(AD_REG_MOD_PARAMS);
    __nv_bfloat16* temb_b0  = eng.reg<__nv_bfloat16>(AD_REG_TEMB);
    /* Disjoint aux sub-slices inside idle AD_REG_ATTN_MLP_CAT ([B2*256*D] BF16 >= 1.125 MiB):
     *   mod_pong [B2, 6*D], temb_s [B2, D], ts_sin [256], t1_vec [D] (total <= 155 KiB for B2<=8) */
    const int64_t aux_need_bytes = (static_cast<int64_t>(B2) * 7 * D + 256 + D) * static_cast<int64_t>(sizeof(__nv_bfloat16));
    if (aux_need_bytes > eng.reg_bytes(AD_REG_ATTN_MLP_CAT)) return cudaErrorInvalidValue;
    __nv_bfloat16* dit_aux  = eng.reg<__nv_bfloat16>(AD_REG_ATTN_MLP_CAT);
    __nv_bfloat16* mod_pong = dit_aux;
    __nv_bfloat16* temb_s   = mod_pong + static_cast<int64_t>(B2) * 6 * D;
    __nv_bfloat16* ts_sin   = temb_s   + static_cast<int64_t>(B2) * D;
    __nv_bfloat16* t1_vec   = ts_sin   + 256;

    /* 1. Patchify [B, 4, 32, 32] BF16 -> CFG-duplicated [2*B, 256, 16] BF16 -> pos_embed.proj + 2D sincos */
    int64_t patch_el = static_cast<int64_t>(B2) * S * 16;
    ad_dit_patchify_cfg_bf16_kernel<<<static_cast<int>((patch_el + 255) / 256), 256, 0, stream>>>(lat_bf, norm_t, B);
    cudaError_t ce = lt.gemm_rowmajor_bf16(norm_t, dw.pos_emb_proj.w, dw.pos_emb_proj.b, x_img, B2 * S, D, 16, 16, D, GemmEpilogue::BIAS, 0.0f, stream, capturing);
    if (ce != cudaSuccess) return ce;
    ad_add_pos_emb_bf16_kernel<<<static_cast<int>((static_cast<int64_t>(B2) * S * D + 255) / 256), 256, 0, stream>>>(x_img, d_pos, B2, S, D);

    /* 2. Single M=1 sinusoidal timestep [1, 256] (downscale_freq_shift = 1.0f; identical across all B2 rows!) */
    ad_sinusoidal_embed_bf16_kernel<<<1, 128, 0, stream>>>(
        d_sched->timesteps, d_step_ptr, fixed_step, 0, 0.0f, ts_sin, 1, 256, 1.0f);

    /* Small-M modulation chain:
     *   - time_lin1(M=1)+SiLU -> fused time_lin2(M=1)+broadcast+class_emb+SiLU (eliminates 8x redundant compute!)
     *   - B2 <= 2 (B=1): pure-CUDA small_m<2> on stream2 overlaps 100% behind FA2/MLP (+23% vs torch.compile!)
     *   - B2 >  2 (B>=2): cuBLASLt Tensor Core GEMM (5.2 us vs 15 us, 3x faster!) on stream1 with 0 event overhead! */
    const bool use_async_mod = (B2 <= 2 && (D & 7) == 0 && D <= 4096);
    const int adaln_threads = (D <= 2048) ? 128 : 256;
    auto run_small_m_lin = [&](const __nv_bfloat16* x_in, const LinearW& lw, __nv_bfloat16* y_out, int32_t out_n, cudaStream_t s) -> cudaError_t {
        size_t smem_b = static_cast<size_t>(B2) * D * sizeof(__nv_bfloat16);
        ad_small_m_gemm_bf16_bias_kernel<2><<<(out_n + 7) / 8, 256, smem_b, s>>>(x_in, lw.w, lw.b, y_out, B2, out_n, D);
        return cudaGetLastError();
    };
    auto run_dit_block_mod = [&](int32_t blk_idx, __nv_bfloat16* mod_dst, __nv_bfloat16* emb_dst, cudaStream_t s) -> cudaError_t {
        const auto& bk = dw.blocks[blk_idx];
        ad_gemv_bf16_bias_silu_kernel<<<(D + 7) / 8, 256, 256 * sizeof(float), s>>>(
            ts_sin, bk.time_lin1.w, bk.time_lin1.b, t1_vec, D, 256);
        ad_dit_time_lin2_add_class_silu_kernel<<<(D + 7) / 8, 256, static_cast<size_t>(D) * sizeof(float), s>>>(
            t1_vec, bk.time_lin2.w, bk.time_lin2.b, bk.class_emb, d_cls, emb_dst, B2, D);
        if (use_async_mod) {
            return run_small_m_lin(emb_dst, bk.norm1_lin, mod_dst, 6 * D, s);
        }
        return lt.gemm_rowmajor_bf16(emb_dst, bk.norm1_lin.w, bk.norm1_lin.b, mod_dst, B2, 6 * D, D, D, 6 * D, GemmEpilogue::BIAS, 0.0f, s, capturing);
    };

    /* 3. 28 DiT Blocks:
     *   - Zero-copy strided qkv_buf FA2/FA3 (row_stride_qkv = 3*D, eliminates ad_dit_qkv_split + 19.8 GB HBM!)
     *   - Fused end-of-block gated residual + next-block AdaLN-Zero (128t for D<=2048 -> 0 idle warps!)
     *   - Block 0's class+time embedding saved in temb_b0 and reused for final proj_out_1 (zero recompute!) */
    const int64_t mod6 = 6LL * D;
    if (mc.num_layers > 0) {
        ce = run_dit_block_mod(0, mod_ping, temb_b0, stream);
        if (ce != cudaSuccess) return ce;
        ad_adaln_layernorm_bf16_kernel<<<B2 * S, adaln_threads, 0, stream>>>(
            x_img, mod_ping, mod_ping + D, norm_t, B2 * S, S, D, mod6, eps);
    }
    for (int32_t l = 0; l < mc.num_layers; ++l) {
        const auto& b = dw.blocks[l];
        __nv_bfloat16* mod_cur = ((l & 1) == 0) ? mod_ping : mod_pong;
        __nv_bfloat16* mod_nxt = ((l & 1) == 0) ? mod_pong : mod_ping;

        /* Fork next block's (or final proj_out_1's) modulation onto stream2 when use_async_mod (B=1) */
        if (use_async_mod) {
            cudaStream_t st2 = eng.stream2;
            if (l == 0) {
                ce = cudaEventRecord(eng.ev_fork, stream); if (ce != cudaSuccess) return ce;
                ce = cudaStreamWaitEvent(st2, eng.ev_fork, 0); if (ce != cudaSuccess) return ce;
            }
            if (l + 1 < mc.num_layers) {
                ce = run_dit_block_mod(l + 1, mod_nxt, temb_s, st2); if (ce != cudaSuccess) return ce;
            } else {
                ce = run_small_m_lin(temb_b0, dw.proj_out_1, mod_nxt, 2 * D, st2); if (ce != cudaSuccess) return ce;
            }
            ce = cudaEventRecord(eng.ev_mod, st2); if (ce != cudaSuccess) return ce;
        }

        ce = lt.gemm_rowmajor_bf16(norm_t, b.qkv.w, b.qkv.b, qkv_buf, B2 * S, 3 * D, D, D, 3 * D, GemmEpilogue::BIAS, 0.0f, stream, capturing);
        if (ce != cudaSuccess) return ce;
        /* Zero-copy strided FA2/FA3 directly on qkv_buf [B2*S, 3*D]: Q=+0, K=+D, V=+2*D (16B aligned per head!) */
        ce = launch_fa2_tpl<72, 80, 64, 64>(eng, qkv_buf, qkv_buf + D, qkv_buf + 2 * D, O_buf, B2, H, S, D,
                                            1.0f / sqrtf(static_cast<float>(Dh)), 0, nullptr, nullptr, stream, 3 * D);
        if (ce != cudaSuccess) return ce;

        ce = lt.gemm_rowmajor_bf16(O_buf, b.to_out.w, b.to_out.b, qkv_buf, B2 * S, D, D, D, D, GemmEpilogue::BIAS, 0.0f, stream, capturing);
        if (ce != cudaSuccess) return ce;
        /* DiT pre-MLP norm3 uses transformer config norm_eps (default 1e-5f), while AdaLayerNormZero uses 1e-6f */
        ad_gated_residual_adaln_bf16_kernel<<<B2 * S, adaln_threads, 0, stream>>>(
            x_img, qkv_buf, mod_cur + 2 * D, mod_cur + 3 * D, mod_cur + 4 * D, norm_t, B2 * S, S, D, mod6, eng.mc.norm_eps);

        ce = lt.gemm_rowmajor_bf16(norm_t, b.ff0.w, b.ff0.b, ff_buf, B2 * S, 4 * D, D, D, 4 * D, GemmEpilogue::GELU_BIAS, 0.0f, stream, capturing);
        if (ce != cudaSuccess) return ce;
        ce = lt.gemm_rowmajor_bf16(ff_buf, b.ff2.w, b.ff2.b, qkv_buf, B2 * S, D, 4 * D, 4 * D, D, GemmEpilogue::BIAS, 0.0f, stream, capturing);
        if (ce != cudaSuccess) return ce;

        if (use_async_mod) {
            ce = cudaStreamWaitEvent(stream, eng.ev_mod, 0); if (ce != cudaSuccess) return ce;
        } else if (l + 1 < mc.num_layers) {
            ce = run_dit_block_mod(l + 1, mod_nxt, temb_s, stream); if (ce != cudaSuccess) return ce;
        } else {
            ce = lt.gemm_rowmajor_bf16(temb_b0, dw.proj_out_1.w, dw.proj_out_1.b, mod_nxt, B2, 2 * D, D, D, 2 * D, GemmEpilogue::BIAS, 0.0f, stream, capturing);
            if (ce != cudaSuccess) return ce;
        }
        /* Fuse block l residual + block l+1 AdaLN-Zero (6*D) OR final block 27 residual + norm_out AdaLN (2*D)! */
        int64_t next_stride = (l + 1 < mc.num_layers) ? mod6 : (2LL * D);
        ad_gated_residual_adaln_bf16_kernel<<<B2 * S, adaln_threads, 0, stream>>>(
            x_img, qkv_buf, mod_cur + 5 * D, mod_nxt, mod_nxt + D, norm_t, B2 * S, S, D, mod6, eps, next_stride);
        if (use_async_mod && l + 1 < mc.num_layers) {
            /* Signal stream2 that mod_cur is now free to be overwritten by block l+2's modulation! */
            ce = cudaEventRecord(eng.ev_fork, stream); if (ce != cudaSuccess) return ce;
            ce = cudaStreamWaitEvent(eng.stream2, eng.ev_fork, 0); if (ce != cudaSuccess) return ce;
        }
    }

    /* 4. Final proj_out_2 -> unpatchify (norm_t already computed by fused final block residual+norm_out!) */
    ce = lt.gemm_rowmajor_bf16(norm_t, dw.proj_out_2.w, dw.proj_out_2.b, qkv_buf, B2 * S, 32, D, D, 32, GemmEpilogue::BIAS, 0.0f, stream, capturing);
    if (ce != cudaSuccess) return ce;
    ad_dit_unpatchify_to_f32_kernel<<<static_cast<int>((static_cast<int64_t>(B2) * 8 * 32 * 32 + 255) / 256), 256, 0, stream>>>(
        qkv_buf, raw_f32, B2);

    /* 5. Optional CFG + DDIM / DPM-Solver++ 2M step (separate prev_x0_in / prev_x0_out operands!) */
    if (apply_sched) {
        int64_t n = static_cast<int64_t>(B) * 4 * 32 * 32;
        int blks = static_cast<int>((n + 255) / 256);
        if (eng.sched.sched_kind == AD_SCHED_DDIM) {
            if (write_debug_eps) {
                ad_step_cfg_ddim_kernel<true><<<blks, 256, 0, stream>>>(
                    raw_f32, d_sched, d_step_ptr, fixed_step, rc.cfg_scale, lat_bf, lat_f32, cfg_eps, B, rc.state_dtype);
            } else {
                ad_step_cfg_ddim_kernel<false><<<blks, 256, 0, stream>>>(
                    raw_f32, d_sched, d_step_ptr, fixed_step, rc.cfg_scale, lat_bf, lat_f32, nullptr, B, rc.state_dtype);
            }
        } else {
            /* Static fixed_step path passes exact nullptr on order-1 (read) / terminal (write) steps (R13-S1)! */
            const float* p_in  = (d_step_ptr == nullptr && eng.sched.step_order[fixed_step] == 1) ? nullptr : prev_x0;
            float*       p_out = (d_step_ptr == nullptr && fixed_step == eng.sched.num_steps - 1) ? nullptr : prev_x0;
            if (write_debug_eps) {
                ad_step_cfg_dpm2m_kernel<true><<<blks, 256, 0, stream>>>(
                    raw_f32, d_sched, d_step_ptr, fixed_step, rc.cfg_scale, lat_bf, lat_f32, p_in, p_out, cfg_eps, B, rc.state_dtype);
            } else {
                ad_step_cfg_dpm2m_kernel<false><<<blks, 256, 0, stream>>>(
                    raw_f32, d_sched, d_step_ptr, fixed_step, rc.cfg_scale, lat_bf, lat_f32, p_in, p_out, nullptr, B, rc.state_dtype);
            }
        }
    }
    return cudaSuccess;
}

} /* namespace ad */

#endif /* AD_FORWARD_DIT_CUH */
