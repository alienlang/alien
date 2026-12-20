/*
 * ag_enc_pipeline.cuh -- Whisper-large-v3 Conv1/Conv2 + 32-Layer Encoder + Cross-KV.
 */
#ifndef AG_ENC_PIPELINE_CUH
#define AG_ENC_PIPELINE_CUH

#include "ag_cublaslt_cache.cuh"
#include "ag_mel_stft.cuh"
#include "ag_conv_ln_gelu.cuh"
#include "ag_fa2_sm80.cuh"
#include "ag_hopper_sm90a.cuh"

static inline uint32_t ag_next_mb(uint32_t rem) {
  if (rem >= 8u) return 8u;
  if (rem >= 4u) return 4u;
  if (rem >= 2u) return 2u;
  return 1u;
}

template <bool CAUSAL>
static inline int32_t ag_launch_fa2_sm80(
    AgEngine* eng, const half* Q, const half* K, const half* V, half* O,
    int32_t B, int32_t Sq, int32_t Sq_real, int32_t Skv, int32_t Skv_real,
    int64_t kv_b_stride, int64_t kv_h_stride) {
  const size_t smem = 88064u;
  eng->dma_state = AG_DMA_IN_FLIGHT;
  dim3 grid((Sq + 63) / 64, 20, B);
  ag_fa2_sm80_kernel<CAUSAL><<<grid, 128, smem, eng->stream>>>(
      Q, K, V, O, eng->p.d_item_fault, B, Sq, Sq_real, Skv, Skv_real,
      kv_b_stride, kv_h_stride);
  return (cudaPeekAtLastError() == cudaSuccess) ? AG_OK : AG_ERR_CUDA;
}

static inline int32_t ag_run_encoder_and_cross_kv(AgEngine* eng, uint32_t B_real,
                                                  uint32_t B_bucket) {
  uint8_t* wk = eng->slab + eng->plan.work_off;
  half* H0 = reinterpret_cast<half*>(eng->slab + eng->plan.work_h0_off);
  half* H1 = reinterpret_cast<half*>(eng->slab + eng->plan.work_h1_off);
  uint8_t* front_s = wk + eng->plan.work_h0_bytes + eng->plan.work_h1_bytes;
  half* col_buf = reinterpret_cast<half*>(front_s);

  for (uint32_t base = 0; base < B_real; ) {
    uint32_t rem = B_real - base;
    uint32_t mb = ag_next_mb(rem);
    int64_t n_col = (int64_t)mb * 3000LL * 384LL;
    eng->dma_state = AG_DMA_IN_FLIGHT;
    ag_im2col_conv1_kernel<<<(int)((n_col + 255) / 256), 256, 0, eng->stream>>>(
        H0, col_buf, (int32_t)base, (int32_t)mb, (int32_t)B_real);
    bool fused_b = false;
    int32_t rc = ag_lt_run_fp16(eng, col_buf, eng->w.conv1_w, eng->w.conv1_b,
                                H1 + (int64_t)base * 3000LL * 1280LL,
                                mb * 3000u, 1280u, 384u, &fused_b);
    if (rc != AG_OK) return rc;
    int64_t n_out = (int64_t)mb * 3000LL * 1280LL;
    ag_gelu_pos_kernel<<<(int)((n_out + 255) / 256), 256, 0, eng->stream>>>(
        H1 + (int64_t)base * 3000LL * 1280LL, fused_b ? nullptr : eng->w.conv1_b,
        nullptr, eng->p.d_item_fault, (int32_t)(mb * 3000u), 1280, 3000,
        (int32_t)base, (int32_t)B_real);
    base += (rem < mb ? rem : mb);
  }

  for (uint32_t base = 0; base < B_real; ) {
    uint32_t rem = B_real - base;
    uint32_t mb = ag_next_mb(rem);
    int64_t n_col = (int64_t)mb * 1500LL * 3840LL;
    eng->dma_state = AG_DMA_IN_FLIGHT;
    ag_im2col_conv2_kernel<<<(int)((n_col + 255) / 256), 256, 0, eng->stream>>>(
        H1, col_buf, (int32_t)base, (int32_t)mb, (int32_t)B_real);
    bool fused_b = false;
    int32_t rc = ag_lt_run_fp16(eng, col_buf, eng->w.conv2_w, eng->w.conv2_b,
                                H0 + (int64_t)base * 1500LL * 1280LL,
                                mb * 1500u, 1280u, 3840u, &fused_b);
    if (rc != AG_OK) return rc;
    int64_t n_out = (int64_t)mb * 1500LL * 1280LL;
    ag_gelu_pos_kernel<<<(int)((n_out + 255) / 256), 256, 0, eng->stream>>>(
        H0 + (int64_t)base * 1500LL * 1280LL, fused_b ? nullptr : eng->w.conv2_b,
        eng->w.enc_pos_emb, eng->p.d_item_fault, (int32_t)(mb * 1500u), 1280, 1500,
        (int32_t)base, (int32_t)B_real);
    base += (rem < mb ? rem : mb);
  }

  const uint64_t B = (uint64_t)eng->cfg.max_batch;
  uint8_t* enc_s = wk + eng->plan.work_h0_bytes;
  half* enc_norm = reinterpret_cast<half*>(enc_s);
  enc_s += ag_align256(B * 1500ULL * 1280ULL * 2ULL);
  half* enc_qkv_mlp = reinterpret_cast<half*>(enc_s);
  enc_s += ag_align256(B * 1500ULL * 5120ULL * 2ULL);
  half* enc_q = reinterpret_cast<half*>(enc_s);
  half* enc_k = enc_q + (int64_t)B_bucket * 20LL * 1500LL * 64LL;
  half* enc_v = enc_k + (int64_t)B_bucket * 20LL * 1500LL * 64LL;
  half* enc_o = enc_v + (int64_t)B_bucket * 20LL * 1500LL * 64LL;

  const uint32_t M_enc = B_bucket * 1500u;
  for (int l = 0; l < 32; ++l) {
    const auto& ew = eng->w.enc[l];
    bool fb = false;
    int32_t rc = AG_OK;
    ag_layernorm_kernel<<<(int)M_enc, 256, 0, eng->stream>>>(
        H0, nullptr, nullptr, ew.ln1_w, ew.ln1_b, enc_norm,
        eng->p.d_item_fault, nullptr, (int32_t)M_enc, 1500);
    if ((rc = ag_lt_run_fp16(eng, enc_norm, ew.qkv_w, ew.qkv_b, enc_qkv_mlp,
                             M_enc, 3840u, 1280u, &fb)) != AG_OK) return rc;
    int64_t n_qkv = (int64_t)M_enc * 3840LL;
    ag_qkv_split_kernel<<<(int)((n_qkv + 255) / 256), 256, 0, eng->stream>>>(
        enc_qkv_mlp, fb ? nullptr : ew.qkv_b, enc_q, enc_k, enc_v,
        eng->p.d_item_fault, (int32_t)B_bucket, 1500);
    /* Use precomputed native Hopper sm_90a TMA+WGMMA FA3 TensorMaps on H100 (zero post-READY encode calls!) */
    bool ran_fa3 = false;
    if (eng->sm_arch >= 90) {
      for (int ti = 0; ti < eng->num_fa3_tmaps; ++ti) {
        if (eng->fa3_tmaps[ti].b_bucket == B_bucket) {
          int32_t total_work = (int32_t)B_bucket * 20 * 12;
          int32_t sm_c = eng->sm_count > 0 ? eng->sm_count : 132;
          int32_t grid_x = total_work < sm_c ? total_work : sm_c;
          eng->dma_state = AG_DMA_IN_FLIGHT;
          ag_fa3_sm90a_encoder_kernel<<<grid_x, 384, 114752u, eng->stream>>>(
              eng->fa3_tmaps[ti].tq, eng->fa3_tmaps[ti].tk, eng->fa3_tmaps[ti].tv,
              enc_o, eng->p.d_item_fault, (int32_t)B_bucket, total_work);
          if (cudaGetLastError() != cudaSuccess) return AG_ERR_CUDA;
          ran_fa3 = true;
          break;
        }
      }
    }
    if (!ran_fa3) {
      if ((rc = ag_launch_fa2_sm80<false>(eng, enc_q, enc_k, enc_v, enc_o,
                                          (int32_t)B_bucket, 1500, 1500, 1500, 1500,
                                          20LL * 1500LL * 64LL, 1500LL * 64LL)) != AG_OK) return rc;
    }
    if ((rc = ag_lt_run_fp16(eng, enc_o, ew.out_w, ew.out_b, enc_qkv_mlp,
                             M_enc, 1280u, 1280u, &fb)) != AG_OK) return rc;
    ag_layernorm_kernel<true><<<(int)M_enc, 256, 0, eng->stream>>>(
        H0, enc_qkv_mlp, fb ? nullptr : ew.out_b, ew.ln2_w, ew.ln2_b, enc_norm,
        eng->p.d_item_fault, nullptr, (int32_t)M_enc, 1500);
    if ((rc = ag_lt_run_fp16(eng, enc_norm, ew.fc1_w, ew.fc1_b, enc_qkv_mlp,
                             M_enc, 5120u, 1280u, &fb)) != AG_OK) return rc;
    int64_t n_mlp = (int64_t)M_enc * 5120LL;
    ag_gelu_pos_kernel<<<(int)((n_mlp + 255) / 256), 256, 0, eng->stream>>>(
        enc_qkv_mlp, fb ? nullptr : ew.fc1_b, nullptr, eng->p.d_item_fault,
        (int32_t)M_enc, 5120, 1500, 0, (int32_t)B_real);
    if ((rc = ag_lt_run_fp16(eng, enc_qkv_mlp, ew.fc2_w, ew.fc2_b, enc_norm,
                             M_enc, 1280u, 5120u, &fb)) != AG_OK) return rc;
    ag_residual_add_kernel<true><<<(int)M_enc, 256, 0, eng->stream>>>(
        H0, enc_norm, fb ? nullptr : ew.fc2_b, eng->p.d_item_fault, nullptr,
        (int32_t)M_enc, 1500);
  }

  ag_layernorm_kernel<false><<<(int)M_enc, 256, 0, eng->stream>>>(
      H0, nullptr, nullptr, eng->w.enc_ln_w, eng->w.enc_ln_b, enc_norm,
      eng->p.d_item_fault, nullptr, (int32_t)M_enc, 1500);

  const uint64_t kvc_layer_elems = B * 2ULL * 20ULL * 1500ULL * 64ULL;
  half* kvc_base = reinterpret_cast<half*>(eng->slab + eng->plan.kv_cross_off);
  for (int l = 0; l < 32; ++l) {
    bool fb = false;
    int32_t rc = ag_lt_run_fp16(eng, enc_norm, eng->w.dec[l].xa_kv_w,
                                eng->w.dec[l].xa_kv_b, enc_qkv_mlp,
                                M_enc, 2560u, 1280u, &fb);
    if (rc != AG_OK) return rc;
    int64_t n_kv = (int64_t)M_enc * 2560LL;
    ag_cross_kv_scatter_kernel<<<(int)((n_kv + 255) / 256), 256, 0, eng->stream>>>(
        enc_qkv_mlp, fb ? nullptr : eng->w.dec[l].xa_kv_b,
        kvc_base + (uint64_t)l * kvc_layer_elems, eng->p.d_item_fault,
        (int32_t)B_bucket, (int32_t)B);
  }
  return (cudaGetLastError() == cudaSuccess) ? AG_OK : AG_ERR_CUDA;
}

#endif /* AG_ENC_PIPELINE_CUH */
