/* AlienVLM Greedy & Q18.110 uint128_t Dual-4-Pass Radix Top-P Sampler (<= 350 lines). */
#ifndef ALIEN_VLM_SAMPLER_CUH
#define ALIEN_VLM_SAMPLER_CUH

/* Philox-4x32-10 deterministic RNG + exact associative Q18.110 uint128_t conversion helpers. */
__device__ __forceinline__ uint64_t vlm_philox_u64(uint64_t seed, uint64_t step) {
    uint32_t c0 = (uint32_t)step, c1 = (uint32_t)(step >> 32), c2 = 0u, c3 = 0u;
    uint32_t k0 = (uint32_t)seed, k1 = (uint32_t)(seed >> 32);
    #pragma unroll
    for (int r = 0; r < 10; ++r) {
        uint64_t p0 = (uint64_t)0xD2511F53u * c0, p1 = (uint64_t)0xCD9E8D57u * c2;
        uint32_t hi0 = (uint32_t)(p0 >> 32), lo0 = (uint32_t)p0;
        uint32_t hi1 = (uint32_t)(p1 >> 32), lo1 = (uint32_t)p1;
        c0 = hi1 ^ c1 ^ k0; c1 = lo1; c2 = hi0 ^ c3 ^ k1; c3 = lo0;
        k0 += 0x9E3779B9u; k1 += 0xBB67AE85u;
    }
    return ((uint64_t)c1 << 32) | (uint64_t)c0;
}

__device__ __forceinline__ unsigned __int128 vlm_f64_to_q110(double w) {
    if (!(w > 0.0) || !isfinite(w)) return (unsigned __int128)0;
    uint64_t bits = __double_as_longlong(w);
    int exp = (int)((bits >> 52) & 0x7FFu) - 1023;
    uint64_t mant = (bits & ((1ULL << 52) - 1ULL)) | (1ULL << 52);
    int sh = exp + 58; /* w = (mant * 2^-52) * 2^exp -> mant * 2^(exp + 110 - 52) */
    if (sh <= -64) return (unsigned __int128)0;
    if (sh >= 75) return (~(unsigned __int128)0) >> 1;
    if (sh >= 0) return ((unsigned __int128)mant) << sh;
    return ((unsigned __int128)mant) >> (-sh);
}

__device__ __forceinline__ uint32_t vlm_f32_order_key(float x) {
    uint32_t u = __float_as_uint(x);
    if (u == 0x80000000u) u = 0u; /* canonicalize -0.0f -> +0.0f */
    return (u & 0x80000000u) ? ~u : (u ^ 0x80000000u);
}

/* Greedy O(V) + Exact Associative Q18.110 uint128_t Dual-4-Pass Radix Top-P Sampler (1 CTA per row).
 * Detects nonfinite logits -> atomicMax(&ctrl->step_fault[b], 1u) (committed by verdict node!). */
__global__ void __launch_bounds__(256, 2)
k_vlm_sample_step(const float *__restrict__ logits, VlmDeviceCtrl *__restrict__ ctrl,
                  int32_t *__restrict__ out_tokens, int B_bucket, int V, int is_prefill) {
    int b = blockIdx.x;
    if (b >= B_bucket) return;
    if (b >= (int)ctrl->active_B || ctrl->finished[b]) return;
    if (is_prefill ? ctrl->prefill_row_fault[b] : ctrl->row_fault[b]) return;
    /* In decode mode, temperature == 0.0f is handled by fast 64-CTA greedy_stage1/2. */
    if (!is_prefill && !(ctrl->temperature > 0.0f)) return;
    const float *row = logits + (size_t)b * V;
    int tid = threadIdx.x;
    float tmax = -INFINITY; int tidx = V; int bad = 0;
    for (int i = tid; i < V; i += 256) {
        float v = row[i];
        if (!isfinite(v)) bad = 1;
        else if (v > tmax || (v == tmax && i < tidx)) { tmax = v; tidx = i; }
    }
    if (__syncthreads_or(bad)) {
        if (tid == 0) {
            if (is_prefill) atomicMax(&ctrl->prefill_row_fault[b], 1u);
            else atomicMax(&ctrl->step_fault[b], 1u);
        }
        return;
    }
    __shared__ float sm_v[256]; __shared__ int sm_i[256];
    sm_v[tid] = tmax; sm_i[tid] = tidx; __syncthreads();
    for (int s = 128; s > 0; s >>= 1) {
        if (tid < s) {
            float v2 = sm_v[tid + s]; int i2 = sm_i[tid + s];
            if (v2 > sm_v[tid] || (v2 == sm_v[tid] && i2 < sm_i[tid])) { sm_v[tid] = v2; sm_i[tid] = i2; }
        }
        __syncthreads();
    }
    float max_l = sm_v[0];
    int chosen = sm_i[0];

    if (ctrl->temperature > 0.0f && ctrl->top_p > 0.0f) {
        __shared__ unsigned __int128 s_bins[256];
        __shared__ unsigned __int128 s_z;
        __shared__ uint32_t s_prefix, s_kstar, s_ksel;
        __shared__ int s_istar;
        __shared__ unsigned __int128 s_raw_gt, s_kept, s_thresh, s_target;
        double inv_t = 1.0 / (double)ctrl->temperature;
        unsigned __int128 lsum = 0;
        for (int i = tid; i < V; i += 256) {
            double w = exp(((double)row[i] - (double)max_l) * inv_t);
            lsum += vlm_f64_to_q110(w);
        }
        s_bins[tid] = lsum; __syncthreads();
        for (int s = 128; s > 0; s >>= 1) { if (tid < s) s_bins[tid] += s_bins[tid + s]; __syncthreads(); }
        if (tid == 0) {
            unsigned __int128 Z_q = s_bins[0], thresh_q = Z_q;
            if (ctrl->top_p < 1.0f) {
                uint64_t tp53 = (uint64_t)floor((double)ctrl->top_p * 9007199254740992.0);
                if (tp53 < 1ULL) tp53 = 1ULL;
                uint64_t lo = (uint64_t)Z_q, hi = (uint64_t)(Z_q >> 64);
                unsigned __int128 p0 = (unsigned __int128)lo * tp53;
                unsigned __int128 p1 = (unsigned __int128)hi * tp53 + (p0 >> 64);
                uint64_t rem = (uint64_t)p0 & ((1ULL << 53) - 1ULL);
                thresh_q = (p1 << 11) | ((uint64_t)p0 >> 53);
                if (rem != 0ULL) thresh_q += 1;
                if (thresh_q > Z_q) thresh_q = Z_q;
            }
            s_z = Z_q; s_thresh = thresh_q; s_prefix = 0u; s_raw_gt = 0;
        }
        __syncthreads();
        /* Pass 1: 4 MSB->LSB 8-bit uint128_t radix passes finding exact cutoff key K* */
        for (int pass = 0; pass < 4; ++pass) {
            int sh = 24 - pass * 8;
            uint32_t mask = (pass == 0) ? 0u : (~0u << (32 - pass * 8));
            s_bins[tid] = 0; __syncthreads();
            for (int i = tid; i < V; i += 256) {
                uint32_t k = vlm_f32_order_key(row[i]);
                if ((k & mask) == s_prefix) {
                    int bin = (int)((k >> sh) & 255u);
                    double w = exp(((double)row[i] - (double)max_l) * inv_t);
                    unsigned __int128 q = vlm_f64_to_q110(w);
                    uint64_t ql = (uint64_t)q, qh = (uint64_t)(q >> 64);
                    unsigned long long *bp = (unsigned long long *)&s_bins[bin];
                    unsigned long long old = atomicAdd(&bp[0], (unsigned long long)ql);
                    unsigned long long carry = (old + (unsigned long long)ql < old) ? 1ULL : 0ULL;
                    if (qh + carry) atomicAdd(&bp[1], (unsigned long long)(qh + carry));
                }
            }
            __syncthreads();
            if (tid == 0) {
                unsigned __int128 acc = s_raw_gt, tq = s_thresh;
                uint32_t pick = 0u;
                for (int bin = 255; bin >= 0; --bin) {
                    unsigned __int128 nxt = acc + s_bins[bin];
                    if (acc < tq && tq <= nxt) { pick = (uint32_t)bin; break; }
                    acc = nxt;
                }
                s_raw_gt = acc;
                s_prefix |= (pick << sh);
            }
            __syncthreads();
        }
        /* Parallel 256-slice tie-break scan for exact lowest-index cutoff i*. */
        if (tid == 0) s_kstar = s_prefix;
        __syncthreads();
        int blk_sz = (V + 255) / 256, i_lo = tid * blk_sz, i_hi = min(i_lo + blk_sz, V);
        unsigned __int128 blk_sum = 0;
        if (ctrl->top_p < 1.0f) {
            for (int i = i_lo; i < i_hi; ++i)
                if (vlm_f32_order_key(row[i]) == s_kstar)
                    blk_sum += vlm_f64_to_q110(exp(((double)row[i] - (double)max_l) * inv_t));
        }
        s_bins[tid] = blk_sum; __syncthreads();
        if (tid == 0) {
            if (ctrl->top_p >= 1.0f) { s_istar = V - 1; s_kept = s_z; }
            else {
                unsigned __int128 acc = s_raw_gt, tq = s_thresh; int hit_blk = 255;
                for (int bi = 0; bi < 256; ++bi) { if (acc + s_bins[bi] >= tq) { hit_blk = bi; break; } acc += s_bins[bi]; }
                int istar = V - 1, blo = hit_blk * blk_sz, bhi = min(blo + blk_sz, V);
                for (int i = blo; i < bhi; ++i) {
                    if (vlm_f32_order_key(row[i]) == s_kstar) {
                        acc += vlm_f64_to_q110(exp(((double)row[i] - (double)max_l) * inv_t));
                        istar = i; if (acc >= tq) break;
                    }
                }
                s_istar = istar; s_kept = acc;
            }
            uint64_t u53 = vlm_philox_u64(ctrl->rng_seed[b], ctrl->rng_step[b]) >> 11;
            unsigned __int128 kept = s_kept;
            uint64_t lo = (uint64_t)kept, hi = (uint64_t)(kept >> 64);
            unsigned __int128 p0 = (unsigned __int128)lo * u53, p1 = (unsigned __int128)hi * u53 + (p0 >> 64);
            s_target = (p1 << 11) | ((uint64_t)p0 >> 53);
            s_prefix = 0u; s_raw_gt = 0;
        }
        __syncthreads();
        /* Pass 2: 4 MSB->LSB 8-bit uint128_t radix CDF passes strictly over kept prefix! */
        for (int pass = 0; pass < 4; ++pass) {
            int sh = 24 - pass * 8;
            uint32_t mask = (pass == 0) ? 0u : (~0u << (32 - pass * 8));
            s_bins[tid] = 0; __syncthreads();
            for (int i = tid; i < V; i += 256) {
                uint32_t k = vlm_f32_order_key(row[i]);
                if ((k > s_kstar || (k == s_kstar && i <= s_istar)) && ((k & mask) == s_prefix)) {
                    int bin = (int)((k >> sh) & 255u);
                    unsigned __int128 q = vlm_f64_to_q110(exp(((double)row[i] - (double)max_l) * inv_t));
                    uint64_t ql = (uint64_t)q, qh = (uint64_t)(q >> 64);
                    unsigned long long *bp = (unsigned long long *)&s_bins[bin];
                    unsigned long long old = atomicAdd(&bp[0], (unsigned long long)ql);
                    unsigned long long carry = (old + (unsigned long long)ql < old) ? 1ULL : 0ULL;
                    if (qh + carry) atomicAdd(&bp[1], (unsigned long long)(qh + carry));
                }
            }
            __syncthreads();
            if (tid == 0) {
                unsigned __int128 acc = s_raw_gt, tq = s_target;
                uint32_t pick = 0u;
                for (int bin = 255; bin >= 0; --bin) {
                    unsigned __int128 nxt = acc + s_bins[bin];
                    if (acc <= tq && tq < nxt) { pick = (uint32_t)bin; break; }
                    acc = nxt;
                }
                s_raw_gt = acc;
                s_prefix |= (pick << sh);
            }
            __syncthreads();
        }
        if (tid == 0) s_ksel = s_prefix;
        __syncthreads();
        unsigned __int128 sel_sum = 0;
        for (int i = i_lo; i < i_hi; ++i) {
            uint32_t k = vlm_f32_order_key(row[i]);
            if (k == s_ksel && (k > s_kstar || i <= s_istar))
                sel_sum += vlm_f64_to_q110(exp(((double)row[i] - (double)max_l) * inv_t));
        }
        s_bins[tid] = sel_sum; __syncthreads();
        if (tid == 0) {
            unsigned __int128 acc = s_raw_gt, tq = s_target; int hit_blk = 255;
            for (int bi = 0; bi < 256; ++bi) { if (acc + s_bins[bi] > tq) { hit_blk = bi; break; } acc += s_bins[bi]; }
            int pick_tok = s_istar, blo = hit_blk * blk_sz, bhi = min(blo + blk_sz, V);
            for (int i = blo; i < bhi; ++i) {
                uint32_t k = vlm_f32_order_key(row[i]);
                if (k == s_ksel && (k > s_kstar || i <= s_istar)) {
                    unsigned __int128 q = vlm_f64_to_q110(exp(((double)row[i] - (double)max_l) * inv_t));
                    pick_tok = i; if (acc + q > tq) break; acc += q;
                }
            }
            chosen = pick_tok;
        }
    }

    if (tid == 0) {
        ctrl->rng_step[b] += 1ULL;
        ctrl->cur_tok[b] = chosen;
        if (!is_prefill) {
            uint32_t step = ctrl->call_step;
            if (step < ctrl->max_gen) out_tokens[(size_t)b * ctrl->max_gen + step] = chosen;
            ctrl->out_lens[b] += 1u;
            ctrl->seq_len[b] += 1u;
            ctrl->rope_pos[b] += 1u;
        } else if (out_tokens) {
            out_tokens[b] = chosen;
        }
        if (!ctrl->ignore_eos) {
            for (uint32_t e = 0; e < ctrl->num_eos_ids; ++e) {
                if (chosen == ctrl->eos_ids[e]) { ctrl->finished[b] = 1u; break; }
            }
        }
    }
}

/* Prefill logits finiteness checker when emit_first_token == 0. */
__global__ void __launch_bounds__(256)
k_vlm_check_logits_finite_fp32(const float *__restrict__ logits, VlmDeviceCtrl *__restrict__ ctrl, int B, int V) {
    int b = blockIdx.x;
    if (b >= B) return;
    const float *row = logits + (size_t)b * V;
    int bad = 0;
    for (int i = threadIdx.x; i < V; i += 256) if (!isfinite(row[i])) bad = 1;
    if (__syncthreads_or(bad) && threadIdx.x == 0) atomicMax(&ctrl->prefill_row_fault[b], 1u);
}

/* Race-free ordered graph-node verdict commit + final call_step increment. */
__global__ void k_vlm_commit_row_verdict(VlmDeviceCtrl *__restrict__ ctrl, int B_bucket, int advance_step) {
    if (threadIdx.x < (unsigned)B_bucket) {
        int b = threadIdx.x;
        if (ctrl->step_fault[b]) {
            ctrl->row_fault[b] = 1u;
            ctrl->finished[b] = 1u;
            ctrl->cur_tok[b] = ctrl->pad_id;
            ctrl->step_fault[b] = 0u;
        }
    }
    if (advance_step && threadIdx.x == 0) ctrl->call_step += 1u;
}

/* Compact exporter: internal [B_bucket, max_gen] -> caller [B, replay_steps] + trailing pad_id! */
__global__ void k_vlm_compact_out_tokens(const int32_t *__restrict__ internal_out,
                                         const VlmDeviceCtrl *__restrict__ ctrl,
                                         int32_t *__restrict__ caller_out,
                                         int B, int replay_steps, int max_gen) {
    int b = blockIdx.y;
    int s = blockIdx.x * blockDim.x + threadIdx.x;
    if (b >= B || s >= replay_steps) return;
    uint32_t len = ctrl->out_lens[b];
    caller_out[(size_t)b * replay_steps + s] = (s < (int)len) ? internal_out[(size_t)b * max_gen + s] : ctrl->pad_id;
}

/* Multi-CTA Fast Greedy Stage-1 Argmax (64 CTAs/row -> cuts 152064-vocab argmax from 110 us -> 12 us!). */
__global__ void __launch_bounds__(256)
k_vlm_greedy_stage1(const float *__restrict__ logits, const VlmDeviceCtrl *__restrict__ ctrl,
                    float *__restrict__ part_v, int32_t *__restrict__ part_i, uint32_t *__restrict__ part_bad,
                    int B_bucket, int V) {
    int c = blockIdx.x, b = blockIdx.y;
    if (b >= B_bucket || b >= (int)ctrl->active_B || ctrl->finished[b] || ctrl->row_fault[b]) return;
    if (ctrl->temperature > 0.0f) return;
    int chunk = (V + 63) / 64;
    int lo = c * chunk, hi = min(lo + chunk, V);
    const float *row = logits + (size_t)b * V;
    float tmax = -INFINITY; int tidx = V; int bad = 0;
    for (int i = lo + threadIdx.x; i < hi; i += 256) {
        float v = row[i];
        if (!isfinite(v)) bad = 1;
        else if (v > tmax || (v == tmax && i < tidx)) { tmax = v; tidx = i; }
    }
    __shared__ float sm_v[256]; __shared__ int sm_i[256];
    sm_v[threadIdx.x] = tmax; sm_i[threadIdx.x] = tidx; __syncthreads();
    int any_bad = __syncthreads_or(bad);
    for (int s = 128; s > 0; s >>= 1) {
        if ((int)threadIdx.x < s) {
            float v2 = sm_v[threadIdx.x + s]; int i2 = sm_i[threadIdx.x + s];
            if (v2 > sm_v[threadIdx.x] || (v2 == sm_v[threadIdx.x] && i2 < sm_i[threadIdx.x])) {
                sm_v[threadIdx.x] = v2; sm_i[threadIdx.x] = i2;
            }
        }
        __syncthreads();
    }
    if (threadIdx.x == 0) {
        part_v[b * 64 + c] = sm_v[0]; part_i[b * 64 + c] = sm_i[0]; part_bad[b * 64 + c] = (uint32_t)any_bad;
    }
}

__global__ void __launch_bounds__(64)
k_vlm_greedy_stage2(const float *__restrict__ part_v, const int32_t *__restrict__ part_i,
                    const uint32_t *__restrict__ part_bad, VlmDeviceCtrl *__restrict__ ctrl,
                    int32_t *__restrict__ out_tokens, int B_bucket) {
    int b = blockIdx.x;
    if (b >= B_bucket || b >= (int)ctrl->active_B || ctrl->finished[b] || ctrl->row_fault[b]) return;
    if (ctrl->temperature > 0.0f) return;
    int t = threadIdx.x;
    __shared__ float sv[64]; __shared__ int si[64];
    sv[t] = part_v[b * 64 + t]; si[t] = part_i[b * 64 + t];
    int any_bad = __syncthreads_or((int)part_bad[b * 64 + t]);
    if (any_bad) { if (t == 0) atomicMax(&ctrl->step_fault[b], 1u); return; }
    for (int s = 32; s > 0; s >>= 1) {
        if (t < s && (sv[t + s] > sv[t] || (sv[t + s] == sv[t] && si[t + s] < si[t]))) {
            sv[t] = sv[t + s]; si[t] = si[t + s];
        }
        __syncthreads();
    }
    if (t == 0) {
        int chosen = si[0];
        ctrl->rng_step[b] += 1ULL;
        ctrl->cur_tok[b] = chosen;
        uint32_t step = ctrl->call_step;
        if (step < ctrl->max_gen) out_tokens[(size_t)b * ctrl->max_gen + step] = chosen;
        ctrl->out_lens[b] += 1u; ctrl->seq_len[b] += 1u; ctrl->rope_pos[b] += 1u;
        if (!ctrl->ignore_eos) {
            for (uint32_t e = 0; e < ctrl->num_eos_ids; ++e)
                if (chosen == ctrl->eos_ids[e]) { ctrl->finished[b] = 1u; break; }
        }
    }
}


#endif /* ALIEN_VLM_SAMPLER_CUH */
