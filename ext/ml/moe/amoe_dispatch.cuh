/* AlienMoE -- Strictly O(B * K + E) zero-atomic deterministic chunked dispatch,
 * universal pre-routed fault validation, prefill/m40 permute, and combine.
 */
#ifndef AMOE_DISPATCH_CUH
#define AMOE_DISPATCH_CUH

#include "amoe_common.cuh"

/* C == 1 fused 4-warp fastpath (1 <= M <= CS <= 512, zero atomics). */
__global__ void amoe_dispatch_c1_kernel(
    const int32_t *__restrict__ topk_idx, int32_t *__restrict__ counts,
    int32_t *__restrict__ offsets, int32_t *__restrict__ padded_offsets,
    int32_t *__restrict__ tile_offsets, uint64_t *__restrict__ tile_map,
    int32_t *__restrict__ slot_map, int32_t *__restrict__ padded_slot_map,
    int32_t *__restrict__ inv_padded_tok, int32_t *__restrict__ slot_exp,
    uint32_t *__restrict__ fault_flag, int32_t M, int32_t E, int32_t K, int32_t TM) {

    __shared__ uint16_t s_h[512], s_run[512];
    __shared__ int32_t s_off[513], s_poff[513], s_toff[513], s_w_off[4], s_w_toff[4];
    int32_t tid = (int32_t)threadIdx.x, warp = tid >> 5, lane = tid & 31;
    for (int32_t i = tid; i < E; i += 128) { s_h[i] = 0u; s_run[i] = 0u; }
    __syncthreads();

    if (warp == 0) {
        uint32_t chunk_fault = 0u;
        int32_t steps = (M + 31) >> 5;
        for (int32_t st = 0; st < steps; ++st) {
            int32_t idx = (st << 5) + lane;
            int in_b = (idx < M);
            int32_t e = in_b ? topk_idx[idx] : -1;
            int is_ok = in_b && ((uint32_t)e < (uint32_t)E);
            int is_bad = in_b && !is_ok;
            uint32_t valid = __ballot_sync(0xffffffffu, is_ok);
            uint32_t bad = __ballot_sync(0xffffffffu, is_bad);
            chunk_fault |= bad;
            if (is_ok) {
                uint32_t peers = __match_any_sync(valid, e);
                int leader = 31 - __clz(peers);
                if (lane == leader) s_h[e] = (uint16_t)(s_h[e] + (uint16_t)__popc(peers));
            }
            __syncwarp(0xffffffffu);
        }
        if (lane == 0 && chunk_fault != 0u) *fault_flag = 1u;
    }
    __syncthreads();

    /* 4-warp parallel prefix scan over E <= 512 (4 experts/thread -> coalesced writes). */
    int32_t e_base = tid << 2;
    int32_t c_loc[4], t_loc[4], oc = 0, ot = 0;
    #pragma unroll
    for (int j = 0; j < 4; ++j) {
        int32_t e = e_base + j;
        int32_t cv = (e < E) ? (int32_t)s_h[e] : 0;
        int32_t tv = (cv + TM - 1) / TM;
        c_loc[j] = cv; t_loc[j] = tv;
        oc += cv; ot += tv;
    }
    int32_t w_oc = oc, w_ot = ot;
    #pragma unroll
    for (int d = 1; d < 32; d <<= 1) {
        int32_t po = __shfl_up_sync(0xffffffffu, w_oc, d);
        int32_t pt = __shfl_up_sync(0xffffffffu, w_ot, d);
        if (lane >= d) { w_oc += po; w_ot += pt; }
    }
    if (lane == 31) { s_w_off[warp] = w_oc; s_w_toff[warp] = w_ot; }
    __syncthreads();
    int32_t blk_oc = 0, blk_ot = 0;
    for (int w = 0; w < warp; ++w) { blk_oc += s_w_off[w]; blk_ot += s_w_toff[w]; }
    int32_t cur_o = blk_oc + (w_oc - oc);
    int32_t cur_t = blk_ot + (w_ot - ot);
    #pragma unroll
    for (int j = 0; j < 4; ++j) {
        int32_t e = e_base + j;
        if (e < E) {
            counts[e] = c_loc[j];
            s_off[e] = cur_o;        offsets[e] = cur_o;
            s_poff[e] = cur_t * TM;  padded_offsets[e] = cur_t * TM;
            s_toff[e] = cur_t;       tile_offsets[e] = cur_t;
            cur_o += c_loc[j];
            cur_t += t_loc[j];
        }
    }
    if (tid == 127) {
        int32_t tot_o = blk_oc + w_oc, tot_t = blk_ot + w_ot;
        s_off[E] = tot_o;        offsets[E] = tot_o;
        s_poff[E] = tot_t * TM;  padded_offsets[E] = tot_t * TM;
        s_toff[E] = tot_t;       tile_offsets[E] = tot_t;
    }
    __syncthreads();

    for (int32_t e = tid; e < E; e += 128) {
        int32_t cnt = (int32_t)s_h[e];
        int32_t t0 = s_toff[e], t1 = s_toff[e + 1];
        for (int32_t t = t0; t < t1; ++t) {
            tile_map[t] = ((uint64_t)(uint32_t)e << 32) | (uint64_t)(uint32_t)(t - t0);
        }
        int32_t p0 = s_poff[e], p1 = s_poff[e + 1];
        for (int32_t r = cnt; r < (p1 - p0); ++r) inv_padded_tok[p0 + r] = -1;
    }
    __syncthreads();

    if (warp == 0) {
        int32_t steps = (M + 31) >> 5;
        for (int32_t st = 0; st < steps; ++st) {
            int32_t idx = (st << 5) + lane;
            int in_b = (idx < M);
            int32_t e = in_b ? topk_idx[idx] : -1;
            int is_ok = in_b && ((uint32_t)e < (uint32_t)E);
            uint32_t valid = __ballot_sync(0xffffffffu, is_ok);
            uint16_t base_r = 0u;
            uint32_t w_rank = 0u, w_cnt = 0u;
            int leader = -1;
            if (is_ok) {
                uint32_t peers = __match_any_sync(valid, e);
                leader = 31 - __clz(peers);
                w_cnt = (uint32_t)__popc(peers);
                w_rank = (uint32_t)__popc(peers & ((1u << lane) - 1u));
                base_r = s_run[e];
            } else if (in_b) {
                slot_map[idx] = -1;
                padded_slot_map[idx] = -1;
            }
            __syncwarp(0xffffffffu);
            if (is_ok && lane == leader) s_run[e] = (uint16_t)(base_r + w_cnt);
            __syncwarp(0xffffffffu);
            if (is_ok) {
                int32_t r = (int32_t)base_r + (int32_t)w_rank;
                int32_t slot = s_off[e] + r;
                int32_t ps = s_poff[e] + r;
                slot_map[idx] = slot;
                padded_slot_map[idx] = ps;
                inv_padded_tok[ps] = idx / K;
                slot_exp[slot] = e;
            }
        }
    }
}

/* Stage 1 (C > 1): 1 warp per chunk -> chunk_hist[c, e] + chunk_fault_arr[c]. */
__global__ void amoe_dispatch_s1_hist_kernel(
    const int32_t *__restrict__ topk_idx, uint16_t *__restrict__ chunk_hist,
    uint32_t *__restrict__ chunk_fault_arr, int32_t M, int32_t E, int32_t CS, int32_t C) {
    __shared__ uint16_t s_h[512];
    int32_t lane = (int32_t)(threadIdx.x & 31), c = (int32_t)blockIdx.x;
    if (c >= C) return;
    uint16_t *h = s_h;
    for (int32_t i = lane; i < E; i += 32) h[i] = 0u;
    __syncwarp(0xffffffffu);

    int32_t start = c * CS;
    int32_t end = (start + CS < M) ? (start + CS) : M;
    int32_t steps = (end - start + 31) >> 5;
    uint32_t chunk_fault = 0u;

    for (int32_t st = 0; st < steps; ++st) {
        int32_t idx = start + (st << 5) + lane;
        int in_b = (idx < end);
        int32_t e = in_b ? topk_idx[idx] : -1;
        int is_ok = in_b && ((uint32_t)e < (uint32_t)E);
        int is_bad = in_b && !is_ok;
        uint32_t valid = __ballot_sync(0xffffffffu, is_ok);
        uint32_t bad = __ballot_sync(0xffffffffu, is_bad);
        chunk_fault |= bad;
        if (is_ok) {
            uint32_t peers = __match_any_sync(valid, e);
            int leader = 31 - __clz(peers);
            if (lane == leader) h[e] = (uint16_t)(h[e] + (uint16_t)__popc(peers));
        }
        __syncwarp(0xffffffffu);
    }

    uint16_t *dst = chunk_hist + (size_t)c * E;
    for (int32_t i = lane; i < E; i += 32) dst[i] = h[i];
    if (lane == 0) chunk_fault_arr[c] = (chunk_fault != 0u) ? 1u : 0u;
}

/* Stage 2a: per-(expert, 64-chunk block) exclusive scan -> chunk_base + scan_block_sums. */
__global__ void amoe_dispatch_s2a_scan_kernel(
    const uint16_t *__restrict__ chunk_hist,
    uint32_t *__restrict__ chunk_base,
    uint32_t *__restrict__ scan_block_sums,
    int32_t *__restrict__ counts,
    int32_t E, int32_t C, int32_t C_blk) {
    __shared__ uint32_t sm[64];
    int32_t e = (int32_t)blockIdx.x;
    int32_t blk = (int32_t)blockIdx.y;
    int32_t tid = (int32_t)threadIdx.x;
    int32_t c = blk * 64 + tid;
    uint32_t v = (c < C) ? (uint32_t)chunk_hist[(size_t)c * E + e] : 0u;
    sm[tid] = v;
    __syncthreads();
    for (int off = 1; off < 64; off <<= 1) {
        uint32_t add = (tid >= off) ? sm[tid - off] : 0u;
        __syncthreads();
        sm[tid] += add;
        __syncthreads();
    }
    uint32_t excl = sm[tid] - v;
    if (c < C) chunk_base[(size_t)c * E + e] = excl;
    if (tid == 63) {
        scan_block_sums[(size_t)blk * E + e] = sm[63];
        if (C_blk == 1) counts[e] = (int32_t)sm[63];
    }
}

/* Stage 2b (when C_blk > 1): scan block sums + add into chunk_base, write counts[e]. */
__global__ void amoe_dispatch_s2b_merge_kernel(
    uint32_t *__restrict__ chunk_base,
    const uint32_t *__restrict__ scan_block_sums,
    int32_t *__restrict__ counts,
    int32_t E, int32_t C, int32_t C_blk) {
    __shared__ uint32_t b_excl[64];
    int32_t e = (int32_t)blockIdx.x;
    int32_t tid = (int32_t)threadIdx.x;
    uint32_t v = (tid < C_blk) ? scan_block_sums[(size_t)tid * E + e] : 0u;
    b_excl[tid] = v;
    __syncthreads();
    for (int off = 1; off < 64; off <<= 1) {
        uint32_t add = (tid >= off) ? b_excl[tid - off] : 0u;
        __syncthreads();
        b_excl[tid] += add;
        __syncthreads();
    }
    if (tid == 63) counts[e] = (int32_t)b_excl[63];
    __syncthreads();
    for (int32_t blk = 1; blk < C_blk; ++blk) {
        int32_t c = blk * 64 + tid;
        if (c < C) chunk_base[(size_t)c * E + e] += b_excl[blk] - scan_block_sums[(size_t)blk * E + e];
    }
}

/* Stage 2c: expert prefix offsets + fault_flag aggregation + tile_map/sentinels. */
__global__ void amoe_dispatch_s2c_offsets_kernel(
    const int32_t *__restrict__ counts, const uint32_t *__restrict__ chunk_fault_arr,
    int32_t *__restrict__ offsets, int32_t *__restrict__ padded_offsets,
    int32_t *__restrict__ tile_offsets, uint32_t *__restrict__ fault_flag,
    int32_t E, int32_t C, int32_t TM) {
    __shared__ uint32_t s_f[128];
    int32_t tid = (int32_t)threadIdx.x;
    uint32_t f = 0u;
    for (int32_t c = tid; c < C; c += 128) f |= chunk_fault_arr[c];
    s_f[tid] = f;
    __syncthreads();
    for (int s = 64; s >= 1; s >>= 1) {
        if (tid < s) s_f[tid] |= s_f[tid + s];
        __syncthreads();
    }
    if (tid == 0) {
        if (s_f[0] != 0u) *fault_flag = 1u;
        int32_t off = 0, poff = 0, toff = 0;
        for (int32_t e = 0; e < E; ++e) {
            int32_t cnt = counts[e];
            int32_t tiles = (cnt + TM - 1) / TM;
            offsets[e] = off;
            padded_offsets[e] = poff;
            tile_offsets[e] = toff;
            off += cnt;
            poff += tiles * TM;
            toff += tiles;
        }
        offsets[E] = off;
        padded_offsets[E] = poff;
        tile_offsets[E] = toff;
    }
}

__global__ void amoe_dispatch_s2d_tilemap_kernel(
    const int32_t *__restrict__ counts,
    const int32_t *__restrict__ padded_offsets,
    const int32_t *__restrict__ tile_offsets,
    uint64_t *__restrict__ tile_map,
    int32_t *__restrict__ inv_padded_tok,
    int32_t E) {
    int32_t e = (int32_t)blockIdx.x;
    if (e >= E) return;
    int32_t t0 = tile_offsets[e], t1 = tile_offsets[e + 1];
    for (int32_t t = t0 + (int32_t)threadIdx.x; t < t1; t += (int32_t)blockDim.x) {
        tile_map[t] = ((uint64_t)(uint32_t)e << 32) | (uint64_t)(uint32_t)(t - t0);
    }
    int32_t p0 = padded_offsets[e], p1 = padded_offsets[e + 1];
    int32_t cnt = counts[e];
    for (int32_t r = cnt + (int32_t)threadIdx.x; r < (p1 - p0); r += (int32_t)blockDim.x) {
        inv_padded_tok[p0 + r] = -1;
    }
}

/* Stage 3 (C > 1): 1 warp per chunk two-barrier ranking -> slot maps & inv_padded_tok. */
__global__ void amoe_dispatch_s3_rank_kernel(
    const int32_t *__restrict__ topk_idx, const uint32_t *__restrict__ chunk_base,
    const int32_t *__restrict__ offsets, const int32_t *__restrict__ padded_offsets,
    int32_t *__restrict__ slot_map, int32_t *__restrict__ padded_slot_map,
    int32_t *__restrict__ inv_padded_tok, int32_t *__restrict__ slot_exp,
    int32_t M, int32_t E, int32_t K, int32_t CS, int32_t C) {
    __shared__ uint16_t s_run[512];
    int32_t lane = (int32_t)(threadIdx.x & 31);
    int32_t c = (int32_t)blockIdx.x;
    if (c >= C) return;

    uint16_t *run = s_run;
    for (int32_t i = lane; i < E; i += 32) run[i] = 0u;
    __syncwarp(0xffffffffu);

    int32_t start = c * CS;
    int32_t end = (start + CS < M) ? (start + CS) : M;
    int32_t steps = (end - start + 31) >> 5;
    const uint32_t *cbase = chunk_base + (size_t)c * E;

    for (int32_t st = 0; st < steps; ++st) {
        int32_t idx = start + (st << 5) + lane;
        int in_b = (idx < end);
        int32_t e = in_b ? topk_idx[idx] : -1;
        int is_ok = in_b && ((uint32_t)e < (uint32_t)E);
        uint32_t valid = __ballot_sync(0xffffffffu, is_ok);
        uint16_t base_r = 0u;
        uint32_t w_rank = 0u, w_cnt = 0u;
        int leader = -1;
        if (is_ok) {
            uint32_t peers = __match_any_sync(valid, e);
            leader = 31 - __clz(peers);
            w_cnt = (uint32_t)__popc(peers);
            w_rank = (uint32_t)__popc(peers & ((1u << lane) - 1u));
            base_r = run[e];
        } else if (in_b) {
            slot_map[idx] = -1;
            padded_slot_map[idx] = -1;
        }
        __syncwarp(0xffffffffu);
        if (is_ok && lane == leader) run[e] = (uint16_t)(base_r + w_cnt);
        __syncwarp(0xffffffffu);
        if (is_ok) {
            int32_t r = (int32_t)cbase[e] + (int32_t)base_r + (int32_t)w_rank;
            int32_t slot = offsets[e] + r;
            int32_t ps = padded_offsets[e] + r;
            slot_map[idx] = slot;
            padded_slot_map[idx] = ps;
            inv_padded_tok[ps] = idx / K;
            slot_exp[slot] = e;
        }
    }
}

#endif /* AMOE_DISPATCH_CUH */
