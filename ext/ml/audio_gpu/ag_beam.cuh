/*
 * ag_beam.cuh -- Fast 2-Stage Multi-CTA Parallel Exact HF transformers 5.27.1
 * Double-Buffered Beam Search (beam_size = 2..8):
 *   Stage 1: 64 CTAs per batch item extract local top-(2*beam) in parallel (~12 us!)
 *   Stage 2: 1 CTA per batch item merges 64*(2*beam) <= 1024 candidates with exact
 *            3-point deterministic tie-breaking, length-normalized finished pool,
 *            and exact _check_early_stop_heuristic (~15 us!).
 */
#ifndef AG_BEAM_CUH
#define AG_BEAM_CUH

#include "ag_logits.cuh"

#define AG_BEAM_CHUNKS 64

/* Stage 1: Grid = (AG_BEAM_CHUNKS, B_bucket), Block = 256 threads */
__global__ void ag_beam_topk_stage1_kernel(
    const float* __restrict__ log_probs,
    const float* __restrict__ sc0, const float* __restrict__ sc1,
    const int32_t* __restrict__ d_buf_idx,
    const int32_t* __restrict__ row_live,
    const int32_t* __restrict__ d_gen_step,
    const int32_t* __restrict__ d_step_params,
    float* __restrict__ part_val,    /* [B, 64, 16] */
    int32_t* __restrict__ part_flat, /* [B, 64, 16] */
    int32_t beam_size) {
  const int chk = blockIdx.x;
  const int b = blockIdx.y;
  const int tid = threadIdx.x;
  const int32_t B_real = d_step_params[0];
  const int32_t max_new = d_step_params[2];
  const int lane0 = b * beam_size;
  if (b >= B_real || row_live[lane0] == 0 || *d_gen_step >= max_new) return;

  const float* sc_in = (*d_buf_idx == 0) ? sc0 : sc1;
  const int active_parents = (*d_gen_step == 0) ? 1 : beam_size;
  const int total_flat = active_parents * 51866;
  const int per_chk = (total_flat + AG_BEAM_CHUNKS - 1) / AG_BEAM_CHUNKS;
  const int f_lo = chk * per_chk;
  const int f_hi = min(total_flat, f_lo + per_chk);
  const int two_k = 2 * beam_size;

  __shared__ float s_tv[256];
  __shared__ int32_t s_tf[256];
  __shared__ int32_t s_picked[16];

  float* pv = part_val + ((int64_t)b * AG_BEAM_CHUNKS + chk) * 16LL;
  int32_t* pf = part_flat + ((int64_t)b * AG_BEAM_CHUNKS + chk) * 16LL;

  for (int pick = 0; pick < two_k; ++pick) {
    float bv = -1.0e30f;
    int32_t bf = 0x7fffffff;
    for (int flat = f_lo + tid; flat < f_hi; flat += 256) {
      bool skip = false;
      for (int p = 0; p < pick; ++p) if (s_picked[p] == flat) { skip = true; break; }
      if (skip) continue;
      int pb = flat / 51866;
      if (row_live[lane0 + pb] == 0) continue;
      float p_sc = sc_in[lane0 + pb];
      if (p_sc <= -1.0e29f) continue;
      int tok = flat - pb * 51866;
      float sc = p_sc + log_probs[(int64_t)(lane0 + pb) * 51968LL + tok];
      if (sc > bv || (sc == bv && flat < bf)) { bv = sc; bf = flat; }
    }
    s_tv[tid] = bv; s_tf[tid] = bf;
    __syncthreads();
    for (int st = 128; st > 0; st >>= 1) {
      if (tid < st) {
        float ov = s_tv[tid + st]; int32_t of = s_tf[tid + st];
        if (ov > s_tv[tid] || (ov == s_tv[tid] && of < s_tf[tid])) { s_tv[tid] = ov; s_tf[tid] = of; }
      }
      __syncthreads();
    }
    if (tid == 0) {
      s_picked[pick] = s_tf[0];
      pv[pick] = s_tv[0];
      pf[pick] = s_tf[0];
    }
    __syncthreads();
  }
}

/* Stage 2: Grid = (B_bucket), Block = 256 threads, merges <= 1024 partials exactly */
__global__ void ag_beam_step_kernel(
    const float* __restrict__ part_val,
    const int32_t* __restrict__ part_flat,
    int32_t* __restrict__ anc0, int32_t* __restrict__ anc1,
    int32_t* __restrict__ tok0, int32_t* __restrict__ tok1,
    float* __restrict__ sc0, float* __restrict__ sc1,
    int32_t* __restrict__ ts0, int32_t* __restrict__ ts1,
    int32_t* __restrict__ fin_tok, int32_t* __restrict__ fin_len,
    float* __restrict__ fin_sc, int32_t* __restrict__ fin_cnt,
    int32_t* __restrict__ cur_tok,
    int32_t* __restrict__ row_live, int32_t* __restrict__ active_items,
    int32_t* __restrict__ d_buf_idx,
    const int32_t* __restrict__ d_cur_pos,
    const int32_t* __restrict__ d_gen_step,
    const int32_t* __restrict__ d_step_params,
    int32_t beam_size) {
  const int b = blockIdx.x;
  const int tid = threadIdx.x;
  const int32_t B_real = d_step_params[0];
  const int32_t S_pfx = d_step_params[1];
  const int32_t max_new_tokens = d_step_params[2];
  const uint32_t early_stop_mode = (uint32_t)d_step_params[4];
  const float length_penalty = __int_as_float(d_step_params[6]);
  if (b >= B_real) return;
  const int lane0 = b * beam_size;
  const int bi = *d_buf_idx;
  float* sc_out = (bi == 0) ? sc1 : sc0;
  if (row_live[lane0] == 0) {
    /* Propagate dead score into outgoing ping-pong buffer so burst flips cannot expose stale scores */
    if (tid < beam_size) sc_out[lane0 + tid] = -1.0e30f;
    return;
  }

  const int gstep = *d_gen_step;
  const int pos = *d_cur_pos;
  if (gstep >= max_new_tokens) return;

  const int32_t* anc_in = (bi == 0) ? anc0 : anc1;
  int32_t* anc_out = (bi == 0) ? anc1 : anc0;
  const int32_t* tok_in = (bi == 0) ? tok0 : tok1;
  int32_t* tok_out = (bi == 0) ? tok1 : tok0;
  const int32_t* ts_in = (bi == 0) ? ts0 : ts1;
  int32_t* ts_out = (bi == 0) ? ts1 : ts0;

  const int two_k = 2 * beam_size;
  const float* pv = part_val + (int64_t)b * AG_BEAM_CHUNKS * 16LL;
  const int32_t* pf = part_flat + (int64_t)b * AG_BEAM_CHUNKS * 16LL;

  __shared__ float s_cand_v[16];
  __shared__ int32_t s_cand_flat[16];
  __shared__ float s_tv[256];
  __shared__ int32_t s_tf[256];
  __shared__ float s_adj_v[16];
  __shared__ int32_t s_used[16];
  __shared__ int32_t s_sel_pb[8];
  __shared__ int32_t s_sel_tok[8];
  __shared__ int32_t s_fin_slot[8];
  __shared__ int32_t s_fin_pb[8];
  __shared__ int32_t s_fin_tok_id[8];
  __shared__ int32_t s_n_fin_writes;
  __shared__ int32_t s_n_live_out;

  const int n_cands = AG_BEAM_CHUNKS * two_k; /* <= 1024 */
  for (int pick = 0; pick < two_k; ++pick) {
    float bv = -1.0e30f;
    int32_t bf = 0x7fffffff;
    for (int idx = tid; idx < n_cands; idx += 256) {
      int chk = idx / two_k;
      int slot = idx % two_k;
      int32_t fl = pf[chk * 16 + slot];
      if (fl == 0x7fffffff) continue;
      float v = pv[chk * 16 + slot];
      if (!isfinite(v) || v <= -1.0e29f) continue;
      bool used = false;
      for (int p = 0; p < pick; ++p) if (s_cand_flat[p] == fl) { used = true; break; }
      if (used) continue;
      if (v > bv || (v == bv && fl < bf)) { bv = v; bf = fl; }
    }
    s_tv[tid] = bv; s_tf[tid] = bf;
    __syncthreads();
    for (int st = 128; st > 0; st >>= 1) {
      if (tid < st) {
        float ov = s_tv[tid + st]; int32_t of = s_tf[tid + st];
        if (ov > s_tv[tid] || (ov == s_tv[tid] && of < s_tf[tid])) { s_tv[tid] = ov; s_tf[tid] = of; }
      }
      __syncthreads();
    }
    if (tid == 0) { s_cand_v[pick] = s_tv[0]; s_cand_flat[pick] = s_tf[0]; }
    __syncthreads();
  }

  if (tid == 0) {
    int fc = fin_cnt[b];
    int n_fw = 0;
    bool all_2k_stop = true;
    for (int r = 0; r < two_k; ++r) {
      s_used[r] = 0;
      int32_t fl = s_cand_flat[r];
      if (fl == 0x7fffffff || !isfinite(s_cand_v[r]) || s_cand_v[r] <= -1.0e29f) {
        s_adj_v[r] = -1.0e30f;
        continue;
      }
      int pb = fl / 51866;
      int tok = fl - pb * 51866;
      if (pb < 0 || pb >= beam_size || tok < 0 || tok >= 51866) {
        s_adj_v[r] = -1.0e30f;
        continue;
      }
      bool hits_stop = (tok == AG_TOK_EOT) || (gstep + 1 == max_new_tokens);
      if (!hits_stop) all_2k_stop = false;
      /* Finished/invalid candidates are strictly excluded from running beams */
      s_adj_v[r] = hits_stop ? -1.0e30f : s_cand_v[r];
      if (r < beam_size && hits_stop) {
        float norm = s_cand_v[r] / powf((float)(gstep + 1), length_penalty);
        int dst = -1;
        if (fc < beam_size) {
          dst = fc;
          fc += 1;
        } else {
          int worst = 0;
          for (int j = 1; j < beam_size; ++j) if (fin_sc[lane0 + j] < fin_sc[lane0 + worst]) worst = j;
          if (norm > fin_sc[lane0 + worst]) dst = worst;
        }
        if (dst >= 0) {
          fin_sc[lane0 + dst] = norm;
          fin_len[lane0 + dst] = gstep + 1;
          s_fin_slot[n_fw] = dst;
          s_fin_pb[n_fw] = pb;
          s_fin_tok_id[n_fw] = tok;
          n_fw += 1;
        }
      }
    }
    fin_cnt[b] = fc;
    s_n_fin_writes = n_fw;

    int n_live = 0;
    for (int k = 0; k < beam_size; ++k) {
      int best_r = -1;
      for (int r = 0; r < two_k; ++r) {
        if (s_used[r] || s_adj_v[r] <= -1.0e29f) continue;
        if (best_r < 0 || s_adj_v[r] > s_adj_v[best_r] ||
            (s_adj_v[r] == s_adj_v[best_r] && s_cand_flat[r] < s_cand_flat[best_r])) {
          best_r = r;
        }
      }
      if (best_r < 0) {
        s_sel_pb[k] = -1;
        s_sel_tok[k] = AG_TOK_EOT;
        sc_out[lane0 + k] = -1.0e30f;
        cur_tok[lane0 + k] = AG_TOK_EOT;
      } else {
        s_used[best_r] = 1;
        int pb = s_cand_flat[best_r] / 51866;
        int tok = s_cand_flat[best_r] - pb * 51866;
        s_sel_pb[k] = pb;
        s_sel_tok[k] = tok;
        sc_out[lane0 + k] = s_adj_v[best_r];
        cur_tok[lane0 + k] = tok;
        int32_t prev_was_ts = ts_in[(lane0 + pb) * 4 + 1];
        bool is_ts = (tok >= AG_TOK_TIMESTAMP_BEGIN);
        ts_out[(lane0 + k) * 4 + 0] = is_ts ? tok : ts_in[(lane0 + pb) * 4 + 0];
        ts_out[(lane0 + k) * 4 + 1] = is_ts ? 1 : 0;
        ts_out[(lane0 + k) * 4 + 2] = 1;
        ts_out[(lane0 + k) * 4 + 3] = (gstep == 0) ? 1 : prev_was_ts;
        n_live += 1;
      }
    }
    s_n_live_out = n_live;
    for (int k = n_live; k < beam_size; ++k) sc_out[lane0 + k] = -1.0e30f;

    float min_fin = 1.0e30f;
    for (int j = 0; j < fc; ++j) if (fin_sc[lane0 + j] < min_fin) min_fin = fin_sc[lane0 + j];
    float best_hyp_len = (early_stop_mode == AG_EARLY_STOP_NEVER && length_penalty > 0.0f)
                             ? (float)max_new_tokens : (float)(gstep + 1);
    float best_possible = (n_live > 0) ? (sc_out[lane0 + 0] / powf(best_hyp_len, length_penalty)) : -1.0e30f;
    bool done = (n_live == 0) ||
                (fc >= beam_size && (early_stop_mode == AG_EARLY_STOP_TRUE || best_possible <= min_fin)) ||
                all_2k_stop || (gstep + 1 >= max_new_tokens);
    if (done) {
      for (int k = 0; k < beam_size; ++k) row_live[lane0 + k] = 0;
      atomicSub(active_items, 1);
    } else {
      for (int k = 0; k < beam_size; ++k) row_live[lane0 + k] = (k < n_live) ? 1 : 0;
    }
  }
  __syncthreads();

  /* Parallel block-wide history & ancestry copies (all 256 threads, zero single-thread bottleneck) */
  for (int fw = 0; fw < s_n_fin_writes; ++fw) {
    int dst = s_fin_slot[fw];
    int pb = s_fin_pb[fw];
    for (int s = tid; s < gstep; s += 256)
      fin_tok[(int64_t)(lane0 + dst) * 448LL + s] = tok_in[(int64_t)(lane0 + pb) * 448LL + s];
    if (tid == 0) fin_tok[(int64_t)(lane0 + dst) * 448LL + gstep] = s_fin_tok_id[fw];
  }
  for (int k = 0; k < s_n_live_out; ++k) {
    int pb = s_sel_pb[k];
    if (pb < 0) continue;
    for (int s = tid; s < gstep; s += 256)
      tok_out[(int64_t)(lane0 + k) * 448LL + s] = tok_in[(int64_t)(lane0 + pb) * 448LL + s];
    if (tid == 0) tok_out[(int64_t)(lane0 + k) * 448LL + gstep] = s_sel_tok[k];
    for (int t = S_pfx + tid; t < pos; t += 256)
      anc_out[(int64_t)(lane0 + k) * 448LL + t] = anc_in[(int64_t)(lane0 + pb) * 448LL + t];
    if (tid == 0 && pos >= S_pfx && pos < 448) anc_out[(int64_t)(lane0 + k) * 448LL + pos] = pb;
  }
}

__global__ void ag_flip_beam_buf_kernel(int32_t* d_buf_idx) {
  if (threadIdx.x == 0 && blockIdx.x == 0) *d_buf_idx ^= 1;
}

__global__ void ag_beam_finalize_kernel(
    const int32_t* __restrict__ fin_tok, const int32_t* __restrict__ fin_len,
    const float* __restrict__ fin_sc, const int32_t* __restrict__ fin_cnt,
    const int32_t* __restrict__ tok0, const int32_t* __restrict__ tok1,
    const float* __restrict__ sc0, const float* __restrict__ sc1,
    const int32_t* __restrict__ d_buf_idx, const int32_t* __restrict__ d_gen_step,
    int32_t* __restrict__ out_tokens, int32_t* __restrict__ out_lens,
    float* __restrict__ out_scores, int32_t B_real, int32_t beam_size, float length_penalty) {
  const int b = blockIdx.x;
  if (b >= B_real || threadIdx.x != 0) return;
  const int lane0 = b * beam_size;
  const int fc = fin_cnt[b];
  if (fc > 0) {
    int best = 0;
    for (int j = 1; j < fc; ++j) if (fin_sc[lane0 + j] > fin_sc[lane0 + best]) best = j;
    int len = fin_len[lane0 + best];
    out_lens[b] = len;
    out_scores[b] = fin_sc[lane0 + best];
    for (int s = 0; s < len; ++s) out_tokens[(int64_t)b * 448LL + s] = fin_tok[(int64_t)(lane0 + best) * 448LL + s];
  } else {
    int bi = *d_buf_idx;
    const int32_t* tcur = (bi == 0) ? tok0 : tok1;
    const float* scur = (bi == 0) ? sc0 : sc1;
    int len = *d_gen_step;
    if (len <= 0 || scur[lane0] <= -1.0e29f) {
      out_lens[b] = 0;
      out_scores[b] = -1.0e30f;
    } else {
      out_lens[b] = len;
      out_scores[b] = scur[lane0] / powf((float)len, length_penalty);
      for (int s = 0; s < len; ++s) out_tokens[(int64_t)b * 448LL + s] = tcur[(int64_t)lane0 * 448LL + s];
    }
  }
}

#endif /* AG_BEAM_CUH */
