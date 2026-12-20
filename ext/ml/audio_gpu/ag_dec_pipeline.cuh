/*
 * ag_dec_pipeline.cuh -- Whisper-large-v3 Decoder Prefill & Fused Graph-Capturable
 * Single-Step Orchestration (using bandwidth-saturated uint4 GEMV for R_phys <= 8
 * and 2-stage multi-CTA parallel beam top-K).
 */
#ifndef AG_DEC_PIPELINE_CUH
#define AG_DEC_PIPELINE_CUH

#include "ag_enc_pipeline.cuh"
#include "ag_decode_gemv.cuh"
#include "ag_flash_decode.cuh"
#include "ag_beam.cuh"

static inline void ag_launch_beam_2stage(
    AgEngine* eng, const float* dec_logits, float* part_val, int32_t* part_flat,
    uint32_t B_bucket, uint32_t beam_size) {
  dim3 g_s1(AG_BEAM_CHUNKS, (int)B_bucket);
  ag_beam_topk_stage1_kernel<<<g_s1, 256, 0, eng->stream>>>(
      dec_logits, eng->p.beam_scores[0], eng->p.beam_scores[1],
      eng->p.beam_buf_idx, eng->p.d_row_live, eng->p.d_gen_step,
      eng->p.d_step_params, part_val, part_flat, (int32_t)beam_size);
  ag_beam_step_kernel<<<(int)B_bucket, 256, 0, eng->stream>>>(
      part_val, part_flat, eng->p.beam_ancestry[0], eng->p.beam_ancestry[1],
      eng->p.beam_tokens[0], eng->p.beam_tokens[1],
      eng->p.beam_scores[0], eng->p.beam_scores[1],
      eng->p.beam_ts_state[0], eng->p.beam_ts_state[1],
      eng->p.fin_tokens, eng->p.fin_lens, eng->p.fin_scores, eng->p.fin_count,
      eng->p.d_cur_tok, eng->p.d_row_live, eng->p.d_active_items,
      eng->p.beam_buf_idx, eng->p.d_cur_pos, eng->p.d_gen_step, eng->p.d_step_params,
      (int32_t)beam_size);
  ag_flip_beam_buf_kernel<<<1, 1, 0, eng->stream>>>(eng->p.beam_buf_idx);
}

/* Phase 5: Decoder Prefill -> Self-KV lane b*beam+0 + decision 0 */
static inline int32_t ag_run_decoder_prefill(
    AgEngine* eng, const int32_t* d_prompts, uint32_t B_real, uint32_t B_bucket,
    uint32_t beam_size, uint32_t S_real, uint32_t S_bucket) {
  const uint64_t B = (uint64_t)eng->cfg.max_batch;
  const uint64_t R_max = B * (uint64_t)eng->cfg.max_beams;
  uint8_t* ps = eng->slab + eng->plan.work_off;
  half* pfx_h = reinterpret_cast<half*>(ps);
  half* pfx_norm = pfx_h + (int64_t)B * 224LL * 1280LL;
  ps += ag_align256(2ULL * B * 224ULL * 1280ULL * 2ULL);
  half* pfx_qkv_mlp = reinterpret_cast<half*>(ps);
  ps += ag_align256(B * 224ULL * 5120ULL * 2ULL);
  half* pfx_q = reinterpret_cast<half*>(ps);
  half* pfx_k = pfx_q + (int64_t)B_bucket * 20LL * S_bucket * 64LL;
  half* pfx_v = pfx_k + (int64_t)B_bucket * 20LL * S_bucket * 64LL;
  half* pfx_o = pfx_v + (int64_t)B_bucket * 20LL * S_bucket * 64LL;
  ps += ag_align256(4ULL * B * 20ULL * 224ULL * 64ULL * 2ULL);
  float* pfx_logits = reinterpret_cast<float*>(ps);

  const uint32_t M_pfx = B_bucket * S_bucket;
  eng->dma_state = AG_DMA_IN_FLIGHT;
  ag_embed_tokens_pos_kernel<<<(int)M_pfx, 256, 0, eng->stream>>>(
      d_prompts, eng->w.dec_tok_emb, eng->w.dec_pos_emb, pfx_h, nullptr, nullptr,
      (int32_t)B_bucket, (int32_t)B_real, (int32_t)S_bucket, (int32_t)S_real);

  half* kvc_base = reinterpret_cast<half*>(eng->slab + eng->plan.kv_cross_off);
  half* kvs_base = reinterpret_cast<half*>(eng->slab + eng->plan.kv_self_off);
  const uint64_t kvc_layer = B * 2ULL * 20ULL * 1500ULL * 64ULL;
  const uint64_t kvs_layer = R_max * 2ULL * 20ULL * 448ULL * 64ULL;

  for (int l = 0; l < 32; ++l) {
    const auto& dw = eng->w.dec[l];
    bool fb = false;
    int32_t rc = AG_OK;
    ag_layernorm_kernel<<<(int)M_pfx, 256, 0, eng->stream>>>(
        pfx_h, nullptr, nullptr, dw.ln1_w, dw.ln1_b, pfx_norm,
        eng->p.d_item_fault, nullptr, (int32_t)M_pfx, (int32_t)S_bucket);
    if ((rc = ag_lt_run_fp16(eng, pfx_norm, dw.sa_qkv_w, dw.sa_qkv_b, pfx_qkv_mlp,
                             M_pfx, 3840u, 1280u, &fb)) != AG_OK) return rc;
    int64_t n_qkv = (int64_t)M_pfx * 3840LL;
    ag_qkv_split_kernel<<<(int)((n_qkv + 255) / 256), 256, 0, eng->stream>>>(
        pfx_qkv_mlp, fb ? nullptr : dw.sa_qkv_b, pfx_q, pfx_k, pfx_v,
        eng->p.d_item_fault, (int32_t)B_bucket, (int32_t)S_bucket);
    int64_t n_kv = (int64_t)B_bucket * 20LL * S_real * 64LL;
    ag_prefill_kv_scatter_kernel<<<(int)((n_kv + 255) / 256), 256, 0, eng->stream>>>(
        pfx_k, pfx_v, kvs_base + (uint64_t)l * kvs_layer, (int32_t)B_bucket,
        (int32_t)beam_size, (int32_t)S_bucket, (int32_t)S_real);
    if ((rc = ag_launch_fa2_sm80<true>(eng, pfx_q, pfx_k, pfx_v, pfx_o,
                                       (int32_t)B_bucket, (int32_t)S_bucket, (int32_t)S_real,
                                       (int32_t)S_bucket, (int32_t)S_real,
                                       20LL * S_bucket * 64LL, (int64_t)S_bucket * 64LL)) != AG_OK) return rc;
    if ((rc = ag_lt_run_fp16(eng, pfx_o, dw.sa_out_w, dw.sa_out_b, pfx_qkv_mlp,
                             M_pfx, 1280u, 1280u, &fb)) != AG_OK) return rc;
    ag_layernorm_kernel<<<(int)M_pfx, 256, 0, eng->stream>>>(
        pfx_h, pfx_qkv_mlp, fb ? nullptr : dw.sa_out_b, dw.ln2_w, dw.ln2_b, pfx_norm,
        eng->p.d_item_fault, nullptr, (int32_t)M_pfx, (int32_t)S_bucket);
    if ((rc = ag_lt_run_fp16(eng, pfx_norm, dw.xa_q_w, dw.xa_q_b, pfx_qkv_mlp,
                             M_pfx, 1280u, 1280u, &fb)) != AG_OK) return rc;
    ag_q_transpose_kernel<<<(int)(((int64_t)M_pfx * 1280LL + 255) / 256), 256, 0, eng->stream>>>(
        pfx_qkv_mlp, fb ? nullptr : dw.xa_q_b, pfx_q,
        eng->p.d_item_fault, (int32_t)B_bucket, (int32_t)S_bucket);
    half* k_x = kvc_base + (uint64_t)l * kvc_layer;
    half* v_x = k_x + 20LL * 1500LL * 64LL;
    if ((rc = ag_launch_fa2_sm80<false>(eng, pfx_q, k_x, v_x, pfx_o,
                                        (int32_t)B_bucket, (int32_t)S_bucket, (int32_t)S_real,
                                        1500, 1500, 2LL * 20LL * 1500LL * 64LL, 1500LL * 64LL)) != AG_OK) return rc;
    if ((rc = ag_lt_run_fp16(eng, pfx_o, dw.xa_out_w, dw.xa_out_b, pfx_qkv_mlp,
                             M_pfx, 1280u, 1280u, &fb)) != AG_OK) return rc;
    ag_layernorm_kernel<<<(int)M_pfx, 256, 0, eng->stream>>>(
        pfx_h, pfx_qkv_mlp, fb ? nullptr : dw.xa_out_b, dw.ln3_w, dw.ln3_b, pfx_norm,
        eng->p.d_item_fault, nullptr, (int32_t)M_pfx, (int32_t)S_bucket);
    if ((rc = ag_lt_run_fp16(eng, pfx_norm, dw.fc1_w, dw.fc1_b, pfx_qkv_mlp,
                             M_pfx, 5120u, 1280u, &fb)) != AG_OK) return rc;
    int64_t n_mlp = (int64_t)M_pfx * 5120LL;
    ag_gelu_pos_kernel<<<(int)((n_mlp + 255) / 256), 256, 0, eng->stream>>>(
        pfx_qkv_mlp, fb ? nullptr : dw.fc1_b, nullptr, eng->p.d_item_fault,
        (int32_t)M_pfx, 5120, (int32_t)S_bucket, 0, (int32_t)B_real);
    if ((rc = ag_lt_run_fp16(eng, pfx_qkv_mlp, dw.fc2_w, dw.fc2_b, pfx_norm,
                             M_pfx, 1280u, 5120u, &fb)) != AG_OK) return rc;
    ag_residual_add_kernel<<<(int)M_pfx, 256, 0, eng->stream>>>(
        pfx_h, pfx_norm, fb ? nullptr : dw.fc2_b, eng->p.d_item_fault, nullptr,
        (int32_t)M_pfx, (int32_t)S_bucket);
  }

  for (uint32_t b = 0; b < B_real; ++b) {
    cudaMemcpyAsync(pfx_q + (int64_t)b * 1280LL,
                    pfx_h + ((int64_t)b * S_bucket + (S_real - 1u)) * 1280LL,
                    1280 * 2, cudaMemcpyDeviceToDevice, eng->stream);
  }
  ag_layernorm_kernel<<<(int)B_real, 256, 0, eng->stream>>>(
      pfx_q, nullptr, nullptr, eng->w.dec_ln_w, eng->w.dec_ln_b, pfx_norm,
      eng->p.d_item_fault, nullptr, (int32_t)B_real, 1);

  dim3 lm_grid(51968 / 8, (int)B_real);
  ag_lm_head_gemv_kernel<<<lm_grid, 256, 0, eng->stream>>>(
      pfx_norm, eng->w.dec_tok_emb, pfx_logits, nullptr, (int32_t)B_real);

  uint8_t* dec_base = eng->slab + eng->plan.work_off;
  uint64_t logits_off = ag_align256(2ULL * R_max * 1280ULL * 2ULL) + ag_align256(R_max * 5120ULL * 2ULL);
  float* dec_logits = reinterpret_cast<float*>(dec_base + logits_off);
  if (beam_size > 1) {
    for (uint32_t b = 0; b < B_real; ++b) {
      cudaMemcpyAsync(dec_logits + (int64_t)(b * beam_size) * 51968LL,
                      pfx_logits + (int64_t)b * 51968LL, 51968 * 4,
                      cudaMemcpyDeviceToDevice, eng->stream);
    }
  } else {
    cudaMemcpyAsync(dec_logits, pfx_logits, (size_t)B_real * 51968 * 4,
                    cudaMemcpyDeviceToDevice, eng->stream);
  }

  uint32_t R_phys = B_bucket * beam_size;
  ag_whisper_logit_proc_logsoftmax_kernel<<<(int)R_phys, 256, 0, eng->stream>>>(
      dec_logits, eng->p.suppress_mask, eng->p.beam_ts_state[0], eng->p.beam_ts_state[1],
      eng->p.beam_buf_idx, eng->p.d_row_live, eng->p.d_gen_step, eng->p.d_step_params,
      eng->p.d_item_fault, (int32_t)R_phys, (int32_t)beam_size);
  if (beam_size == 1u) {
    ag_greedy_step_kernel<<<(int)B_bucket, 256, 0, eng->stream>>>(
        dec_logits, eng->p.d_cur_tok, eng->p.d_out_tokens, eng->p.d_out_lens,
        eng->p.d_out_scores, eng->p.beam_ts_state[0], eng->p.d_row_live,
        eng->p.d_active_items, eng->p.d_cur_pos, eng->p.d_gen_step, eng->p.d_step_params);
  } else {
    uint8_t* beam_s = dec_base + logits_off + ag_align256(R_max * 51968ULL * 4ULL) +
        ag_align256(R_max * 20ULL * 32ULL * 64ULL * 4ULL) +
        ag_align256(R_max * 20ULL * 32ULL * 2ULL * 4ULL) + ag_align256(R_max * 128ULL * 32ULL);
    float* pv = reinterpret_cast<float*>(beam_s);
    int32_t* pf = reinterpret_cast<int32_t*>(beam_s + (uint64_t)B * AG_BEAM_CHUNKS * 16ULL * 4ULL);
    ag_launch_beam_2stage(eng, dec_logits, pv, pf, B_bucket, beam_size);
  }
  ag_advance_step_counters_kernel<<<1, 1, 0, eng->stream>>>(
      eng->p.d_cur_pos, eng->p.d_gen_step, eng->p.d_step_params);
  return (cudaGetLastError() == cudaSuccess) ? AG_OK : AG_ERR_CUDA;
}

/* Phase 6: Single-Step Decoder (CUDA-Graph Capturable) */
static inline int32_t ag_run_decoder_single_step(
    AgEngine* eng, uint32_t B_bucket, uint32_t beam_size) {
  const uint64_t B = (uint64_t)eng->cfg.max_batch;
  const uint64_t R_max = B * (uint64_t)eng->cfg.max_beams;
  const uint32_t R_phys = B_bucket * beam_size;
  uint8_t* ds = eng->slab + eng->plan.work_off;
  half* dec_h = reinterpret_cast<half*>(ds);
  half* dec_norm = dec_h + (int64_t)R_max * 1280LL;
  ds += ag_align256(2ULL * R_max * 1280ULL * 2ULL);
  half* dec_qkv_mlp = reinterpret_cast<half*>(ds);
  ds += ag_align256(R_max * 5120ULL * 2ULL);
  float* dec_logits = reinterpret_cast<float*>(ds);
  ds += ag_align256(R_max * 51968ULL * 4ULL);
  float* split_o = reinterpret_cast<float*>(ds);
  ds += ag_align256(R_max * 20ULL * 32ULL * 64ULL * 4ULL);
  float* split_ml = reinterpret_cast<float*>(ds);
  ds += ag_align256(R_max * 20ULL * 32ULL * 2ULL * 4ULL) + ag_align256(R_max * 128ULL * 32ULL);
  float* part_val = reinterpret_cast<float*>(ds);
  int32_t* part_flat = reinterpret_cast<int32_t*>(ds + (uint64_t)B * AG_BEAM_CHUNKS * 16ULL * 4ULL);

  eng->dma_state = AG_DMA_IN_FLIGHT;
  ag_embed_tokens_pos_kernel<<<(int)R_phys, 256, 0, eng->stream>>>(
      eng->p.d_cur_tok, eng->w.dec_tok_emb, eng->w.dec_pos_emb, dec_h,
      eng->p.d_cur_pos, eng->p.d_row_live, (int32_t)R_phys, (int32_t)R_phys, 1, 1);

  half* kvc_base = reinterpret_cast<half*>(eng->slab + eng->plan.kv_cross_off);
  half* kvs_base = reinterpret_cast<half*>(eng->slab + eng->plan.kv_self_off);
  const uint64_t kvc_layer = B * 2ULL * 20ULL * 1500ULL * 64ULL;
  const uint64_t kvs_layer = R_max * 2ULL * 20ULL * 448ULL * 64ULL;
  const int32_t sk_self = 4;
  const int32_t sk_cross = 32;
  const bool use_gemv = ag_dec_has_mr_gemv(R_phys);

  for (int l = 0; l < 32; ++l) {
    const auto& dw = eng->w.dec[l];
    bool fb = true;
    int32_t rc = AG_OK;
    dim3 g_sa(sk_self, 20, (int)R_phys);
    dim3 g_xa(sk_cross, 20, (int)R_phys);
    dim3 g_mg(20, (int)R_phys);
    if (use_gemv) {
      /* ULTRA-FUSED 9-KERNEL LAYER (down from 14 -> saves 160 grid barriers/step!):
       * 1. LN1+sa_qkv+SelfKV-append -> 2. SelfAttn-SplitK -> 3. Merge -> 4. sa_out+Res
       * -> 5. LN2+xa_q -> 6. CrossAttn-SplitK -> 7. Merge -> 8. xa_out+Res
       * -> 9. LN3+fc1+GELU -> 10. fc2+Res (10 kernels/layer!) */
      ag_launch_ln_mr<3>(eng, dec_h, dw.ln1_w, dw.ln1_b, dw.sa_qkv_w, dw.sa_qkv_b,
                         dec_qkv_mlp, kvs_base + (uint64_t)l * kvs_layer, R_phys, 3840u, beam_size);
      ag_dec_self_attn_splitk_kernel<<<g_sa, 32, 0, eng->stream>>>(
          dec_qkv_mlp, nullptr, kvs_base + (uint64_t)l * kvs_layer,
          eng->p.beam_ancestry[0], eng->p.beam_ancestry[1], eng->p.beam_buf_idx,
          eng->p.d_row_live, eng->p.d_cur_pos, eng->p.d_step_params, split_o, split_ml,
          (int32_t)R_phys, (int32_t)beam_size, sk_self);
      ag_dec_splitk_merge_kernel<<<g_mg, 32, 0, eng->stream>>>(
          split_o, split_ml, dec_norm, eng->p.d_item_fault, eng->p.d_row_live,
          (int32_t)R_phys, (int32_t)beam_size, sk_self);
      ag_launch_res_mr(eng, dec_norm, dw.sa_out_w, dw.sa_out_b, dec_h, R_phys, 1280u, beam_size);
      ag_launch_ln_mr<0>(eng, dec_h, dw.ln2_w, dw.ln2_b, dw.xa_q_w, dw.xa_q_b,
                         dec_qkv_mlp, nullptr, R_phys, 1280u, beam_size);
      ag_dec_cross_attn_splitk_kernel<<<g_xa, 32, 0, eng->stream>>>(
          dec_qkv_mlp, nullptr, kvc_base + (uint64_t)l * kvc_layer,
          eng->p.d_row_live, split_o, split_ml, (int32_t)R_phys, (int32_t)beam_size, sk_cross);
      ag_dec_splitk_merge_kernel<<<g_mg, 32, 0, eng->stream>>>(
          split_o, split_ml, dec_norm, eng->p.d_item_fault, eng->p.d_row_live,
          (int32_t)R_phys, (int32_t)beam_size, sk_cross);
      ag_launch_res_mr(eng, dec_norm, dw.xa_out_w, dw.xa_out_b, dec_h, R_phys, 1280u, beam_size);
      ag_launch_ln_mr<1>(eng, dec_h, dw.ln3_w, dw.ln3_b, dw.fc1_w, dw.fc1_b,
                         dec_qkv_mlp, nullptr, R_phys, 5120u, beam_size);
      ag_launch_res_mr(eng, dec_qkv_mlp, dw.fc2_w, dw.fc2_b, dec_h, R_phys, 5120u, beam_size);
    } else {
      ag_layernorm_kernel<<<(int)R_phys, 256, 0, eng->stream>>>(
          dec_h, nullptr, nullptr, dw.ln1_w, dw.ln1_b, dec_norm,
          eng->p.d_item_fault, eng->p.d_row_live, (int32_t)R_phys, (int32_t)beam_size);
      if ((rc = ag_lt_run_fp16(eng, dec_norm, dw.sa_qkv_w, dw.sa_qkv_b, dec_qkv_mlp, R_phys, 3840u, 1280u, &fb)) != AG_OK) return rc;
      int64_t n_kv = (int64_t)R_phys * 2560LL;
      ag_dec_self_kv_append_kernel<<<(int)((n_kv + 255) / 256), 256, 0, eng->stream>>>(
          dec_qkv_mlp, fb ? nullptr : dw.sa_qkv_b, kvs_base + (uint64_t)l * kvs_layer,
          eng->p.d_item_fault, eng->p.d_row_live, eng->p.d_cur_pos, (int32_t)R_phys, (int32_t)beam_size);
      ag_dec_self_attn_splitk_kernel<<<g_sa, 32, 0, eng->stream>>>(
          dec_qkv_mlp, fb ? nullptr : dw.sa_qkv_b, kvs_base + (uint64_t)l * kvs_layer,
          eng->p.beam_ancestry[0], eng->p.beam_ancestry[1], eng->p.beam_buf_idx,
          eng->p.d_row_live, eng->p.d_cur_pos, eng->p.d_step_params, split_o, split_ml,
          (int32_t)R_phys, (int32_t)beam_size, sk_self);
      ag_dec_splitk_merge_kernel<<<g_mg, 32, 0, eng->stream>>>(
          split_o, split_ml, dec_norm, eng->p.d_item_fault, eng->p.d_row_live,
          (int32_t)R_phys, (int32_t)beam_size, sk_self);
      if ((rc = ag_lt_run_fp16(eng, dec_norm, dw.sa_out_w, dw.sa_out_b, dec_qkv_mlp, R_phys, 1280u, 1280u, &fb)) != AG_OK) return rc;
      ag_layernorm_kernel<<<(int)R_phys, 256, 0, eng->stream>>>(
          dec_h, dec_qkv_mlp, fb ? nullptr : dw.sa_out_b, dw.ln2_w, dw.ln2_b, dec_norm,
          eng->p.d_item_fault, eng->p.d_row_live, (int32_t)R_phys, (int32_t)beam_size);
      if ((rc = ag_lt_run_fp16(eng, dec_norm, dw.xa_q_w, dw.xa_q_b, dec_qkv_mlp, R_phys, 1280u, 1280u, &fb)) != AG_OK) return rc;
      ag_dec_cross_attn_splitk_kernel<<<g_xa, 32, 0, eng->stream>>>(
          dec_qkv_mlp, fb ? nullptr : dw.xa_q_b, kvc_base + (uint64_t)l * kvc_layer,
          eng->p.d_row_live, split_o, split_ml, (int32_t)R_phys, (int32_t)beam_size, sk_cross);
      ag_dec_splitk_merge_kernel<<<g_mg, 32, 0, eng->stream>>>(
          split_o, split_ml, dec_norm, eng->p.d_item_fault, eng->p.d_row_live,
          (int32_t)R_phys, (int32_t)beam_size, sk_cross);
      if ((rc = ag_lt_run_fp16(eng, dec_norm, dw.xa_out_w, dw.xa_out_b, dec_qkv_mlp, R_phys, 1280u, 1280u, &fb)) != AG_OK) return rc;
      ag_layernorm_kernel<<<(int)R_phys, 256, 0, eng->stream>>>(
          dec_h, dec_qkv_mlp, fb ? nullptr : dw.xa_out_b, dw.ln3_w, dw.ln3_b, dec_norm,
          eng->p.d_item_fault, eng->p.d_row_live, (int32_t)R_phys, (int32_t)beam_size);
      if ((rc = ag_lt_run_fp16(eng, dec_norm, dw.fc1_w, dw.fc1_b, dec_qkv_mlp, R_phys, 5120u, 1280u, &fb)) != AG_OK) return rc;
      int64_t n_mlp = (int64_t)R_phys * 5120LL;
      ag_gelu_pos_kernel<<<(int)((n_mlp + 255) / 256), 256, 0, eng->stream>>>(
          dec_qkv_mlp, fb ? nullptr : dw.fc1_b, nullptr, eng->p.d_item_fault,
          (int32_t)R_phys, 5120, (int32_t)beam_size, 0, (int32_t)B_bucket);
      if ((rc = ag_lt_run_fp16(eng, dec_qkv_mlp, dw.fc2_w, dw.fc2_b, dec_norm, R_phys, 1280u, 5120u, &fb)) != AG_OK) return rc;
      ag_residual_add_kernel<<<(int)R_phys, 256, 0, eng->stream>>>(
          dec_h, dec_norm, fb ? nullptr : dw.fc2_b, eng->p.d_item_fault,
          eng->p.d_row_live, (int32_t)R_phys, (int32_t)beam_size);
    }
  }

  ag_layernorm_kernel<<<(int)R_phys, 256, 0, eng->stream>>>(
      dec_h, nullptr, nullptr, eng->w.dec_ln_w, eng->w.dec_ln_b, dec_norm,
      eng->p.d_item_fault, eng->p.d_row_live, (int32_t)R_phys, (int32_t)beam_size);
  if (use_gemv) {
    ag_launch_lm_head_mr(eng, dec_norm, dec_logits, R_phys);
  } else {
    /* Strictly disjoint scratch: split_o is dead after layer 31 merge (>= R_max * 163840 B) */
    half* tmp_f16 = reinterpret_cast<half*>(split_o);
    int32_t rc = ag_lt_run_fp16(eng, dec_norm, eng->w.dec_tok_emb, nullptr,
                                tmp_f16, R_phys, 51968u, 1280u, nullptr);
    if (rc != AG_OK) return rc;
    int64_t n_lg = (int64_t)R_phys * 51968LL;
    ag_f16_to_f32_logits_kernel<<<(int)((n_lg + 255) / 256), 256, 0, eng->stream>>>(
        tmp_f16, dec_logits, (int32_t)R_phys);
  }

  ag_whisper_logit_proc_logsoftmax_kernel<<<(int)R_phys, 256, 0, eng->stream>>>(
      dec_logits, eng->p.suppress_mask, eng->p.beam_ts_state[0], eng->p.beam_ts_state[1],
      eng->p.beam_buf_idx, eng->p.d_row_live, eng->p.d_gen_step, eng->p.d_step_params,
      eng->p.d_item_fault, (int32_t)R_phys, (int32_t)beam_size);
  if (beam_size == 1u) {
    ag_greedy_step_kernel<<<(int)B_bucket, 256, 0, eng->stream>>>(
        dec_logits, eng->p.d_cur_tok, eng->p.d_out_tokens, eng->p.d_out_lens,
        eng->p.d_out_scores, eng->p.beam_ts_state[0], eng->p.d_row_live,
        eng->p.d_active_items, eng->p.d_cur_pos, eng->p.d_gen_step, eng->p.d_step_params);
  } else {
    ag_launch_beam_2stage(eng, dec_logits, part_val, part_flat, B_bucket, beam_size);
  }
  ag_advance_step_counters_kernel<<<1, 1, 0, eng->stream>>>(
      eng->p.d_cur_pos, eng->p.d_gen_step, eng->p.d_step_params);
  return (cudaGetLastError() == cudaSuccess) ? AG_OK : AG_ERR_CUDA;
}

#endif /* AG_DEC_PIPELINE_CUH */
