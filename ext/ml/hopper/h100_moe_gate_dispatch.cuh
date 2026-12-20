/*
 * Alien-ML Hopper (sm_90a) MoE Gate + Top-K + 0-Global-Atomic Parallel Scan (m40_moe_gate_dispatch)
 *
 * Kernels:
 *   1. k_h100_moe_topk_softmax_bf16:  Raw-logit deterministic Top-K (ties -> lowest index, +Inf wins
 *      on raw logits with NaN softmax weight; NaN -> 0..K-1) + IEEE-754 expf FP32 softmax +
 *      0-atomic deterministic per-warp FP64 aux-loss accumulation.
 *   2. k_h100_moe_hist_tiles:         0-global-atomic per-block expert histogram [G_hist, E].
 *   3. k_h100_moe_tile_scan (+ lvl1/add): Hierarchical O(log G) parallel E-CTA tile prefix scan.
 *   4. k_h100_moe_expert_scan:        Parallel 256-thread O(log 256) scan -> offsets[0..E] (incl. E=256).
 *   5. k_h100_moe_scatter_slots:      0-atomic O(1)-per-slot deterministic stable scatter (all E <= 256).
 *   6. k_h100_moe_aux_loss_reduce + finalize: Parallel E-CTA FP64 aux-loss reduction.
 */
#ifndef ALIEN_H100_MOE_GATE_DISPATCH_CUH
#define ALIEN_H100_MOE_GATE_DISPATCH_CUH

#include "h100_tma_common.cuh"

/* Parallel 256-thread exclusive prefix scan of val across CTA; returns exclusive prefix and sets *cta_total. */
__device__ __forceinline__ int h100_cta_excl_scan_256(int val, int *sm_warp, int *cta_total) {
    int lane = threadIdx.x & 31;
    int warp = threadIdx.x >> 5;
    int inc = val;
    #pragma unroll
    for (int off = 1; off < 32; off <<= 1) {
        int up = __shfl_up_sync(0xFFFFFFFFu, inc, off);
        if (lane >= off) inc += up;
    }
    int excl = inc - val;
    if (lane == 31) sm_warp[warp] = inc;
    __syncthreads();
    if (warp == 0) {
        int wv = (lane < 8) ? sm_warp[lane] : 0;
        int wi = wv;
        #pragma unroll
        for (int off = 1; off < 8; off <<= 1) {
            int up = __shfl_up_sync(0xFFFFFFFFu, wi, off);
            if (lane >= off) wi += up;
        }
        if (lane < 8) sm_warp[lane] = wi - wv;
        if (lane == 7) sm_warp[8] = wi;
    }
    __syncthreads();
    *cta_total = sm_warp[8];
    return excl + sm_warp[warp];
}

/* Kernel 1: Fused Raw-Logit Top-K + IEEE-754 Softmax + Renorm + Per-Block P_e Sum. */
__global__ void __launch_bounds__(256, 2)
k_h100_moe_topk_softmax_bf16(
    const uint16_t *__restrict__ logits,
    int32_t *__restrict__ topk_idx,
    float *__restrict__ topk_w,
    double *__restrict__ block_p_sum,
    int N, int E, int K, int G_tok, int do_aux) {

    const int warp = threadIdx.x >> 5;
    const int lane = threadIdx.x & 31;
    const int tok  = (int)blockIdx.x * 8 + warp;

    __shared__ double sm_p[8][256];
    if (do_aux) {
        #pragma unroll
        for (int c = 0; c < 8; ++c) {
            int e = lane + c * 32;
            if (e < E) sm_p[warp][e] = 0.0;
        }
    }

    float r_logit[8];
    float r_prob[8];
    #pragma unroll
    for (int c = 0; c < 8; ++c) { r_logit[c] = -INFINITY; r_prob[c] = 0.0f; }

    if (tok < N) {
        const uint16_t *row = logits + (int64_t)tok * E;
        float rmax = -INFINITY;
        bool has_nan = false;
        bool has_pinf = false;

        #pragma unroll
        for (int c = 0; c < 8; ++c) {
            int e = lane + c * 32;
            if (e < E) {
                __nv_bfloat16 bv;
                uint16_t raw = __ldg(row + e);
                memcpy(&bv, &raw, 2);
                float v = __bfloat162float(bv);
                r_logit[c] = v;
                if (isnan(v)) has_nan = true;
                else if (isinf(v) && v > 0.0f) has_pinf = true;
                else if (v > rmax) rmax = v;
            }
        }
        #pragma unroll
        for (int off = 16; off > 0; off >>= 1) {
            float o = __shfl_xor_sync(0xFFFFFFFFu, rmax, off);
            if (o > rmax) rmax = o;
        }
        has_nan  = (__any_sync(0xFFFFFFFFu, has_nan) != 0);
        has_pinf = (__any_sync(0xFFFFFFFFu, has_pinf) != 0);

        bool all_neg_inf = (!has_nan && !has_pinf && isinf(rmax) && rmax < 0.0f);
        bool row_nan     = (has_nan || has_pinf);

        float sum_e = 0.0f;
        if (!row_nan && !all_neg_inf) {
            #pragma unroll
            for (int c = 0; c < 8; ++c) {
                int e = lane + c * 32;
                if (e < E) {
                    float ev = expf(r_logit[c] - rmax);
                    r_prob[c] = ev;
                    sum_e += ev;
                }
            }
            #pragma unroll
            for (int off = 16; off > 0; off >>= 1)
                sum_e += __shfl_xor_sync(0xFFFFFFFFu, sum_e, off);
        }
        float inv_sum = (!row_nan && !all_neg_inf && sum_e > 0.0f) ? (1.0f / sum_e) : 0.0f;

        #pragma unroll
        for (int c = 0; c < 8; ++c) {
            int e = lane + c * 32;
            if (e < E) {
                if (row_nan)          r_prob[c] = NAN;
                else if (all_neg_inf) r_prob[c] = 1.0f / (float)E;
                else                  r_prob[c] *= inv_sum;
            }
        }

        if (do_aux) {
            #pragma unroll
            for (int c = 0; c < 8; ++c) {
                int e = lane + c * 32;
                if (e < E) sm_p[warp][e] = (double)r_prob[c];
            }
        }

        /* Deterministic Top-K on raw FP32 logits (exact ties break to lowest expert index).
         * On +Inf rows without NaN, +Inf wins raw-logit Top-K while softmax weights remain NaN.
         * On NaN rows, select experts 0..K-1 deterministically with NaN weights. */
        int chosen_e[8];
        float chosen_p[8];
        uint8_t used_mask = 0u;
        float top_sum = 0.0f;

        #pragma unroll
        for (int k = 0; k < 8; ++k) {
            if (k >= K) break;
            float best_l = -INFINITY;
            float best_p = row_nan ? NAN : 0.0f;
            int   best_e = E;
            if (has_nan) {
                best_e = k;
                best_p = NAN;
            } else {
                #pragma unroll
                for (int c = 0; c < 8; ++c) {
                    int e = lane + c * 32;
                    if (e < E && !(used_mask & (1u << c))) {
                        float lv = r_logit[c];
                        if (best_e == E || lv > best_l || (lv == best_l && e < best_e)) {
                            best_l = lv;
                            best_p = r_prob[c];
                            best_e = e;
                        }
                    }
                }
                #pragma unroll
                for (int off = 16; off > 0; off >>= 1) {
                    float ol = __shfl_xor_sync(0xFFFFFFFFu, best_l, off);
                    float op = __shfl_xor_sync(0xFFFFFFFFu, best_p, off);
                    int   oe = __shfl_xor_sync(0xFFFFFFFFu, best_e, off);
                    if (oe < E && (best_e == E || ol > best_l || (ol == best_l && oe < best_e))) {
                        best_l = ol; best_p = op; best_e = oe;
                    }
                }
                if (best_e < E) {
                    int bc = best_e >> 5;
                    if ((best_e & 31) == lane) used_mask |= (uint8_t)(1u << bc);
                }
            }
            chosen_e[k] = best_e;
            chosen_p[k] = row_nan ? NAN : best_p;
            if (!row_nan) top_sum += best_p;
        }

        if (lane == 0) {
            int64_t out_base = (int64_t)tok * K;
            float inv_top = (!row_nan && !all_neg_inf && top_sum > 0.0f) ? (1.0f / top_sum) : 0.0f;
            for (int k = 0; k < K; ++k) {
                topk_idx[out_base + k] = chosen_e[k];
                if (row_nan) topk_w[out_base + k] = NAN;
                else if (all_neg_inf || top_sum == 0.0f) topk_w[out_base + k] = 1.0f / (float)K;
                else topk_w[out_base + k] = chosen_p[k] * inv_top;
            }
        }
    }

    if (do_aux) {
        __syncthreads();
        if (threadIdx.x < (unsigned)E && (int)blockIdx.x < G_tok) {
            double s = 0.0;
            #pragma unroll
            for (int w = 0; w < 8; ++w) s += sm_p[w][threadIdx.x];
            block_p_sum[(int64_t)blockIdx.x * E + threadIdx.x] = s;
        }
    }
}

/* Kernel 2: 0-Global-Atomic Per-Block Expert Histogram (grid = G_hist = ceil(NK / 256), block = 256). */
__global__ void __launch_bounds__(256, 4)
k_h100_moe_hist_tiles(
    const int32_t *__restrict__ topk_idx,
    int32_t *__restrict__ tile_counts,
    int64_t NK, int E) {

    const int tid = (int)threadIdx.x;
    __shared__ int sm_cnt[256];
    if (tid < E) sm_cnt[tid] = 0;
    __syncthreads();

    int64_t idx = (int64_t)blockIdx.x * 256 + tid;
    if (idx < NK) {
        int e = __ldg(topk_idx + idx);
        if ((unsigned)e < (unsigned)E) atomicAdd(&sm_cnt[e], 1);
    }
    __syncthreads();
    if (tid < E) tile_counts[(int64_t)blockIdx.x * E + tid] = sm_cnt[tid];
}

/* Kernel 3a: Parallel E-CTA 256-Thread Tile Prefix Scan (single-pass for G <= 256; safe __syncthreads loop). */
__global__ void __launch_bounds__(256, 4)
k_h100_moe_tile_scan(
    const int32_t *__restrict__ tile_counts,
    int32_t *__restrict__ tile_offsets,
    int32_t *__restrict__ counts,
    int G, int E) {

    const int e   = (int)blockIdx.x;
    const int tid = (int)threadIdx.x;
    if (e >= E) return;

    __shared__ int sm_warp[16];
    int running = 0;
    for (int base = 0; base < G; base += 256) {
        int g = base + tid;
        int c = (g < G) ? __ldg(tile_counts + (int64_t)g * E + e) : 0;
        int chunk_tot = 0;
        int excl = h100_cta_excl_scan_256(c, sm_warp, &chunk_tot);
        if (g < G) tile_offsets[(int64_t)g * E + e] = running + excl;
        running += chunk_tot;
        __syncthreads();
    }
    if (tid == 0) counts[e] = running;
}

/* Kernel 3a-lvl1: Hierarchical Parallel Tile Scan Pass 1 (grid = (ceil(G/256), E)) for G > 256. */
__global__ void __launch_bounds__(256, 4)
k_h100_moe_tile_scan_lvl1(const int32_t *__restrict__ tile_counts, int32_t *__restrict__ tile_offsets,
                          int32_t *__restrict__ blk_sums, int G, int E) {
    const int blk = (int)blockIdx.x, e = (int)blockIdx.y, tid = (int)threadIdx.x;
    if (e >= E) return;
    __shared__ int sm_warp[16];
    int g = blk * 256 + tid;
    int c = (g < G) ? __ldg(tile_counts + (int64_t)g * E + e) : 0;
    int tot = 0, excl = h100_cta_excl_scan_256(c, sm_warp, &tot);
    if (g < G) tile_offsets[(int64_t)g * E + e] = excl;
    if (tid == 0) blk_sums[(int64_t)blk * E + e] = tot;
}

/* Kernel 3a-add: Hierarchical Parallel Tile Scan Pass 3 (adds scanned blk_offsets to tile_offsets). */
__global__ void __launch_bounds__(256, 4)
k_h100_moe_tile_scan_add(int32_t *__restrict__ tile_offsets, const int32_t *__restrict__ blk_offsets,
                         int G, int E) {
    const int blk = (int)blockIdx.x, e = (int)blockIdx.y, tid = (int)threadIdx.x;
    int g = blk * 256 + tid;
    if (e < E && g < G) tile_offsets[(int64_t)g * E + e] += __ldg(blk_offsets + (int64_t)blk * E + e);
}

/* Kernel 3b: Parallel 256-Thread O(log 256) Expert Prefix Scan -> offsets[0..E] (incl. E == 256!). */
__global__ void __launch_bounds__(256, 1)
k_h100_moe_expert_scan(const int32_t *__restrict__ counts, int32_t *__restrict__ offsets, int E) {
    const int tid = (int)threadIdx.x;
    __shared__ int sm_warp[16];
    int c = (tid < E) ? __ldg(counts + tid) : 0, total = 0;
    int excl = h100_cta_excl_scan_256(c, sm_warp, &total);
    if (tid < E) offsets[tid] = excl;
    if (tid == 0) offsets[E] = total;
}

/* Kernel 4: 0-Atomic O(1)-per-Slot Deterministic Stable Scatter (all E <= 256, bit-exact argsort). */
__global__ void __launch_bounds__(256, 4)
k_h100_moe_scatter_slots(
    const int32_t *__restrict__ topk_idx,
    const int32_t *__restrict__ tile_offsets,
    const int32_t *__restrict__ expert_offsets,
    int32_t *__restrict__ slot_map,
    int64_t NK, int E) {

    const int tid = (int)threadIdx.x;
    const int warp = tid >> 5;
    const int lane = tid & 31;
    __shared__ int sm_base[256];
    __shared__ uint16_t sm_warp_cnt[8][256];

    if (tid < E) {
        sm_base[tid] = __ldg(expert_offsets + tid)
                     + __ldg(tile_offsets + (int64_t)blockIdx.x * E + tid);
    }
    #pragma unroll
    for (int w = 0; w < 8; ++w) {
        if (tid < E) sm_warp_cnt[w][tid] = 0;
    }

    int64_t idx = (int64_t)blockIdx.x * 256 + tid;
    int my_e = (idx < NK) ? __ldg(topk_idx + idx) : -1;
    bool valid = (my_e >= 0 && my_e < E);
    __syncthreads();

    unsigned active = __ballot_sync(0xFFFFFFFFu, valid);
    int my_rank = 0;
    if (valid) {
        unsigned match = __match_any_sync(active, my_e);
        my_rank = __popc(match & ((1u << lane) - 1u));
        if (lane == 31 - __clz(match)) sm_warp_cnt[warp][my_e] = (uint16_t)__popc(match);
    }
    __syncthreads();

    if (valid) {
        int pre = 0;
        #pragma unroll
        for (int w = 0; w < 8; ++w) if (w < warp) pre += (int)sm_warp_cnt[w][my_e];
        slot_map[idx] = sm_base[my_e] + pre + my_rank;
    }
}

#endif /* ALIEN_H100_MOE_GATE_DISPATCH_CUH */
