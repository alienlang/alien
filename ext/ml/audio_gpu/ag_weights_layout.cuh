/*
 * ag_weights_layout.cuh -- Byte-Exact Weight & Persistent Table Binding inside A_slab.
 */
#ifndef AG_WEIGHTS_LAYOUT_CUH
#define AG_WEIGHTS_LAYOUT_CUH

#include "ag_arena_manifest.h"
#include <cuda_fp16.h>

struct AgEncLayerWeights {
  half* ln1_w; half* ln1_b;
  half* qkv_w; half* qkv_b;
  half* out_w; half* out_b;
  half* ln2_w; half* ln2_b;
  half* fc1_w; half* fc1_b;
  half* fc2_w; half* fc2_b;
};

struct AgDecLayerWeights {
  half* ln1_w; half* ln1_b;
  half* sa_qkv_w; half* sa_qkv_b;
  half* sa_out_w; half* sa_out_b;
  half* ln2_w; half* ln2_b;
  half* xa_q_w; half* xa_q_b;
  half* xa_kv_w; half* xa_kv_b;
  half* xa_out_w; half* xa_out_b;
  half* ln3_w; half* ln3_b;
  half* fc1_w; half* fc1_b;
  half* fc2_w; half* fc2_b;
};

struct AgWeightPtrs {
  half* conv1_w; half* conv1_b;
  half* conv2_w; half* conv2_b;
  half* enc_pos_emb;
  half* enc_ln_w; half* enc_ln_b;
  half* dec_tok_emb;
  half* dec_pos_emb;
  half* dec_ln_w; half* dec_ln_b;
  AgEncLayerWeights enc[32];
  AgDecLayerWeights dec[32];
};

static inline void ag_bind_weight_ptrs(uint8_t* base, AgWeightPtrs* w) {
  auto next = [&](uint64_t elems) -> half* {
    half* p = reinterpret_cast<half*>(base);
    base += elems * 2ULL;
    return p;
  };
  w->conv1_w = next(1280ULL * 384ULL);
  w->conv1_b = next(1280ULL);
  w->conv2_w = next(1280ULL * 3840ULL);
  w->conv2_b = next(1280ULL);
  w->enc_pos_emb = next(1500ULL * 1280ULL);
  w->enc_ln_w = next(1280ULL);
  w->enc_ln_b = next(1280ULL);
  w->dec_tok_emb = next(51968ULL * 1280ULL);
  w->dec_pos_emb = next(448ULL * 1280ULL);
  w->dec_ln_w = next(1280ULL);
  w->dec_ln_b = next(1280ULL);
  for (int l = 0; l < 32; ++l) {
    auto& e = w->enc[l];
    e.ln1_w = next(1280); e.ln1_b = next(1280);
    e.qkv_w = next(3840ULL * 1280ULL); e.qkv_b = next(3840);
    e.out_w = next(1280ULL * 1280ULL); e.out_b = next(1280);
    e.ln2_w = next(1280); e.ln2_b = next(1280);
    e.fc1_w = next(5120ULL * 1280ULL); e.fc1_b = next(5120);
    e.fc2_w = next(1280ULL * 5120ULL); e.fc2_b = next(1280);
  }
  for (int l = 0; l < 32; ++l) {
    auto& d = w->dec[l];
    d.ln1_w = next(1280); d.ln1_b = next(1280);
    d.sa_qkv_w = next(3840ULL * 1280ULL); d.sa_qkv_b = next(3840);
    d.sa_out_w = next(1280ULL * 1280ULL); d.sa_out_b = next(1280);
    d.ln2_w = next(1280); d.ln2_b = next(1280);
    d.xa_q_w = next(1280ULL * 1280ULL); d.xa_q_b = next(1280);
    d.xa_kv_w = next(2560ULL * 1280ULL); d.xa_kv_b = next(2560);
    d.xa_out_w = next(1280ULL * 1280ULL); d.xa_out_b = next(1280);
    d.ln3_w = next(1280); d.ln3_b = next(1280);
    d.fc1_w = next(5120ULL * 1280ULL); d.fc1_b = next(5120);
    d.fc2_w = next(1280ULL * 5120ULL); d.fc2_b = next(1280);
  }
}

struct AgPersistPtrs {
  float* hann_win;
  float* dft_cos;
  float* dft_sin;
  float* mel_fb;
  uint32_t* suppress_mask;
  int32_t* d_item_fault;
  int32_t* d_row_live;
  int32_t* d_active_items;
  int32_t* d_cur_pos;
  int32_t* d_gen_step;
  int32_t* d_cur_tok;
  int32_t* d_out_tokens;
  int32_t* d_out_lens;
  float* d_out_scores;
  float* d_m_max_tmp;
  int32_t* beam_ancestry[2];
  int32_t* beam_tokens[2];
  float* beam_scores[2];
  int32_t* beam_ts_state[2];
  int32_t* fin_tokens;
  int32_t* fin_lens;
  float* fin_scores;
  int32_t* fin_count;
  int32_t* beam_buf_idx;
  int32_t* d_step_params; /* [8]: B_real, S_pfx, max_new, dec_flags, early_mode, max_init_ts, len_pen_bits, reserved */
  float* fp8_warmup_scales;
};

static inline void ag_bind_persist_ptrs(uint8_t* base, AgPersistPtrs* p) {
  auto alloc_bytes = [&](uint64_t bytes) -> uint8_t* {
    uint8_t* r = base;
    base += ag_align256(bytes);
    return r;
  };
  p->hann_win = reinterpret_cast<float*>(alloc_bytes(400 * 4));
  p->dft_cos = reinterpret_cast<float*>(alloc_bytes(201 * 400 * 4));
  p->dft_sin = reinterpret_cast<float*>(alloc_bytes(201 * 400 * 4));
  p->mel_fb = reinterpret_cast<float*>(alloc_bytes(128 * 201 * 4));
  p->suppress_mask = reinterpret_cast<uint32_t*>(alloc_bytes(1624 * 4));
  p->d_item_fault = reinterpret_cast<int32_t*>(alloc_bytes(32 * 4));
  p->d_row_live = reinterpret_cast<int32_t*>(alloc_bytes(160 * 4));
  p->d_active_items = reinterpret_cast<int32_t*>(alloc_bytes(16));
  p->d_cur_pos = reinterpret_cast<int32_t*>(alloc_bytes(16));
  p->d_gen_step = reinterpret_cast<int32_t*>(alloc_bytes(16));
  p->d_cur_tok = reinterpret_cast<int32_t*>(alloc_bytes(160 * 4));
  p->d_out_tokens = reinterpret_cast<int32_t*>(alloc_bytes(32 * 448 * 4));
  p->d_out_lens = reinterpret_cast<int32_t*>(alloc_bytes(32 * 4));
  p->d_out_scores = reinterpret_cast<float*>(alloc_bytes(32 * 4));
  p->d_m_max_tmp = reinterpret_cast<float*>(alloc_bytes(32 * 4));
  for (int b = 0; b < 2; ++b) {
    p->beam_ancestry[b] = reinterpret_cast<int32_t*>(alloc_bytes(32 * 8 * 448 * 4));
    p->beam_tokens[b] = reinterpret_cast<int32_t*>(alloc_bytes(32 * 8 * 448 * 4));
    p->beam_scores[b] = reinterpret_cast<float*>(alloc_bytes(32 * 8 * 4));
    p->beam_ts_state[b] = reinterpret_cast<int32_t*>(alloc_bytes(32 * 8 * 4 * 4));
  }
  p->fin_tokens = reinterpret_cast<int32_t*>(alloc_bytes(32 * 8 * 448 * 4));
  p->fin_lens = reinterpret_cast<int32_t*>(alloc_bytes(32 * 8 * 4));
  p->fin_scores = reinterpret_cast<float*>(alloc_bytes(32 * 8 * 4));
  p->fin_count = reinterpret_cast<int32_t*>(alloc_bytes(32 * 4));
  p->beam_buf_idx = reinterpret_cast<int32_t*>(alloc_bytes(16));
  p->d_step_params = reinterpret_cast<int32_t*>(alloc_bytes(32));
  p->fp8_warmup_scales = reinterpret_cast<float*>(alloc_bytes(5120 * 4));
}

#endif /* AG_WEIGHTS_LAYOUT_CUH */
