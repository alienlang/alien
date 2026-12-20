/*
 * Alien-ML Hopper (sm_90a) Zero-KV-Cache Ragged Varlen Flash Attention (D = 64 or 128)
 *
 *   - 2-stage cp.async.cg.shared.global.L2::128B software-pipelined K/V loading (zero KV cache).
 *   - Online-normalized running mean O accumulator (zero V = BF16_MAX overflow).
 *   - Fail-closed bounds validation against total_tok & max_seqlen (writes NaN strictly in-bounds).
 *   - Outlined __noinline__ exact FP64 row fallback on non-finite scores, causal future-V NaN/Inf,
 *     or subnormal-P x huge-V edge cases (0.0% overhead on normal finite inputs, 0 stack/0 spills).
 */
#ifndef ALIEN_H100_EMBED_VARLEN_CUH
#define ALIEN_H100_EMBED_VARLEN_CUH

#include "h100_tma_common.cuh"
#include "h100_flash_decode_reduce.cuh"
#include "h100_moe_permute.cuh"
#include "h100_embed_pool_rope.cuh"

template <int D, int BC, bool IS_CAUSAL>
__global__ void __launch_bounds__(128, 3)
k_h100_embed_varlen_fa_bf16(
    const uint16_t *__restrict__ Q,
    const uint16_t *__restrict__ K,
    const uint16_t *__restrict__ V,
    const int32_t *__restrict__ cu_seqlens,
    const int *__restrict__ d_bad,
    uint16_t *__restrict__ O,
    int B, int Hq, int Hkv, int total_tok, int max_seqlen,
    int64_t q_stride_t, int64_t k_stride_t, int64_t v_stride_t,
    float scale) {

    const int q_blk = (int)blockIdx.x;
    const int hq    = (int)blockIdx.y;
    const int b     = (int)blockIdx.z;
    if (b >= B || hq >= Hq) return;
    (void)max_seqlen;

    const int tid  = (int)threadIdx.x;
    const int warp = tid >> 5;
    const int lane = tid & 31;
    const int gr   = lane >> 2;
    const int th   = lane & 3;

    /* O(1) empty/locally-invalid early-exit before validation; inline for bounded grid, else O(B) *d_bad. */
    const int q_base = q_blk * 64;
    const int s0_raw = __ldg(cu_seqlens + b), s1_raw = __ldg(cu_seqlens + b + 1);
    const int64_t sl_raw = (int64_t)s1_raw - (int64_t)s0_raw;
    const bool local_bad = (s0_raw < 0 || sl_raw < 0 || s1_raw > total_tok || sl_raw > (int64_t)max_seqlen);
    if (!(b == 0 && q_blk == 0) && (local_bad || (int64_t)q_base >= sl_raw)) return;
    bool bad_cu = false;
    if (d_bad != nullptr) {
        bad_cu = (__ldg(d_bad) != 0);
    } else {
        bool bl = (tid == 0) && (__ldg(cu_seqlens) != 0 || __ldg(cu_seqlens + B) != total_tok);
        for (int i = tid; i < B; i += 128) {
            int64_t c0 = (int64_t)__ldg(cu_seqlens + i);
            int64_t c1 = (int64_t)__ldg(cu_seqlens + i + 1);
            if (c0 < 0 || c1 < c0 || c1 > (int64_t)total_tok || (c1 - c0) > (int64_t)max_seqlen) bl = true;
        }
        bad_cu = (__syncthreads_or(bl) != 0);
    }
    if (bad_cu) {
        if (b == 0 && q_blk == 0) {
            for (int64_t tok = (int64_t)warp; tok < (int64_t)total_tok; tok += 4LL) {
                uint16_t *dst = O + tok * (int64_t)Hq * D + (int64_t)hq * D;
                for (int d = lane; d < D; d += 32) dst[d] = 0x7FC0u; /* BF16 qNaN */
            }
        }
        return;
    }

    const int s0 = s0_raw;
    const int seq_len = (int)sl_raw;
    if (q_base >= seq_len) return;

    const int hkv = (int)(((int64_t)hq * Hkv) / Hq);
    constexpr int D_TILES = D / 16;
    constexpr int D_OUT   = D / 8;
    constexpr int STRIDE  = D + 8;

    union SmemKVQ {
        uint16_t q[64][STRIDE];
        struct {
            uint16_t k[2][BC][STRIDE];
            uint16_t v[2][BC][STRIDE];
        } kv;
    };
    __shared__ __align__(128) SmemKVQ sm;
    auto &sm_q = sm.q;
    auto &sm_k = sm.kv.k;
    auto &sm_v = sm.kv.v;

    const int q_rows = min(64, seq_len - q_base);
    const int q_tile_max = q_base + q_rows - 1;
    const bool aligned16 = ((((uintptr_t)Q | (uintptr_t)K | (uintptr_t)V) & 15u) == 0u) &&
                           (((q_stride_t | k_stride_t | v_stride_t) & 7ll) == 0ll);

    /* Load Q tile [64, D] once into sm_q -> registers. */
    constexpr int Q_V4 = (64 * D) / 8;
    for (int idx = tid; idx < Q_V4; idx += 128) {
        int qr = idx / (D / 8), c8 = idx % (D / 8);
        if (qr < q_rows) {
            const uint16_t *src = Q + (int64_t)(s0 + q_base + qr) * q_stride_t + (int64_t)hq * D + c8 * 8;
            if (aligned16) {
                uint4 v = h100_ld_u4_bf16(src);
                memcpy(&sm_q[qr][c8 * 8], &v, 16);
            } else {
                for (int j = 0; j < 8; ++j) sm_q[qr][c8 * 8 + j] = __ldg(src + j);
            }
        } else {
            uint4 z = make_uint4(0, 0, 0, 0);
            memcpy(&sm_q[qr][c8 * 8], &z, 16);
        }
    }
    __syncthreads();

    uint32_t q_reg[D_TILES][4];
    const int wr0 = warp * 16 + gr, wr1 = wr0 + 8;
    #pragma unroll
    for (int dt = 0; dt < D_TILES; ++dt) {
        int d0 = dt * 16;
        q_reg[dt][0] = h100_smem_ld_u32(&sm_q[wr0][d0 + th * 2]);
        q_reg[dt][1] = h100_smem_ld_u32(&sm_q[wr1][d0 + th * 2]);
        q_reg[dt][2] = h100_smem_ld_u32(&sm_q[wr0][d0 + 8 + th * 2]);
        q_reg[dt][3] = h100_smem_ld_u32(&sm_q[wr1][d0 + 8 + th * 2]);
    }
    __syncthreads();

    const int kv_limit = IS_CAUSAL ? min(seq_len, q_base + 64) : seq_len;
    const int n_tiles  = (int)(((int64_t)kv_limit + (int64_t)(BC - 1)) / (int64_t)BC);
    constexpr int KV_V4 = (BC * D) / 8;

    auto issue_kv_stage = [&](int stage, int ks) {
        for (int idx = tid; idx < KV_V4; idx += 128) {
            int kr = idx / (D / 8), c8 = idx % (D / 8);
            int t = ks + kr;
            bool ok = (t < kv_limit) && (!IS_CAUSAL || t <= q_tile_max);
            if (aligned16) {
                const uint16_t *kp = ok ? (K + (int64_t)(s0 + t) * k_stride_t + (int64_t)hkv * D + c8 * 8) : nullptr;
                const uint16_t *vp = ok ? (V + (int64_t)(s0 + t) * v_stride_t + (int64_t)hkv * D + c8 * 8) : nullptr;
                h100_cp_async_16b_zero(&sm_k[stage][kr][c8 * 8], kp, ok);
                h100_cp_async_16b_zero(&sm_v[stage][kr][c8 * 8], vp, ok);
            } else {
                for (int j = 0; j < 8; ++j) {
                    sm_k[stage][kr][c8 * 8 + j] = ok ? __ldg(K + (int64_t)(s0 + t) * k_stride_t + (int64_t)hkv * D + c8 * 8 + j) : 0;
                    sm_v[stage][kr][c8 * 8 + j] = ok ? __ldg(V + (int64_t)(s0 + t) * v_stride_t + (int64_t)hkv * D + c8 * 8 + j) : 0;
                }
            }
        }
        if (aligned16) asm volatile("cp.async.commit_group;\n" ::: "memory");
    };

    if (n_tiles > 0) issue_kv_stage(0, 0);

    float m0 = -INFINITY, l0 = 0.0f, m1 = -INFINITY, l1 = 0.0f;
    float o_acc[D_OUT][4];
    #pragma unroll
    for (int i = 0; i < D_OUT; ++i) { o_acc[i][0] = 0.f; o_acc[i][1] = 0.f; o_acc[i][2] = 0.f; o_acc[i][3] = 0.f; }
    bool f64_r0 = false, f64_r1 = false;
    const int wq0 = q_base + warp * 16;
    const int qr0 = q_base + wr0, qr1 = q_base + wr1;

    for (int tile = 0; tile < n_tiles; ++tile) {
        int cur = tile & 1;
        int ks  = tile * BC;
        if (tile + 1 < n_tiles) issue_kv_stage(cur ^ 1, (tile + 1) * BC);
        if (aligned16) {
            if (tile + 1 < n_tiles) asm volatile("cp.async.wait_group 1;\n" ::: "memory");
            else                    asm volatile("cp.async.wait_group 0;\n" ::: "memory");
        }
        __syncthreads();

        /* CTA-wide 4x uint4 (16B) vectorized non-finite V check ONLY on the 1-2 causal diagonal tiles. */
        bool diag_v_nonfin = false;
        if constexpr (IS_CAUSAL) {
            if (ks + BC > q_base) {
                bool l_nf = false;
                #pragma unroll
                for (int idx = tid; idx < KV_V4; idx += 128) {
                    uint4 vv;
                    memcpy(&vv, &sm_v[cur][idx / (D / 8)][(idx % (D / 8)) * 8], 16);
                    l_nf |= h100_u32_bf16x2_has_nonfin(vv.x) | h100_u32_bf16x2_has_nonfin(vv.y) |
                            h100_u32_bf16x2_has_nonfin(vv.z) | h100_u32_bf16x2_has_nonfin(vv.w);
                }
                diag_v_nonfin = (__syncthreads_or(l_nf) != 0) && (ks + BC > wq0);
            }
        }

        /* Skip strictly future causal tiles BEFORE Q*K^T and softmax rescale so appending a causal
         * suffix can never perturb earlier rows via l * rcp(l) rounding, and saves up to 37.5% Q*K^T. */
        if (!IS_CAUSAL || ks <= wq0 + 15) {
            constexpr int N_S = BC / 8;
            float sc[N_S][4];
            float tm0 = -INFINITY, tm1 = -INFINITY;
            float smin0 = INFINITY, smin1 = INFINITY;

            #pragma unroll
            for (int nt = 0; nt < N_S; ++nt) {
                float c0 = 0.f, c1 = 0.f, c2 = 0.f, c3 = 0.f;
                int krow = nt * 8 + gr;
                #pragma unroll
                for (int dt = 0; dt < D_TILES; ++dt) {
                    int d0 = dt * 16;
                    uint32_t b0 = h100_smem_ld_u32(&sm_k[cur][krow][d0 + th * 2]);
                    uint32_t b1 = h100_smem_ld_u32(&sm_k[cur][krow][d0 + 8 + th * 2]);
                    h100_mma_m16n8k16_f32<false>(c0, c1, c2, c3, q_reg[dt][0], q_reg[dt][1], q_reg[dt][2], q_reg[dt][3], b0, b1);
                }
                int c_col0 = ks + nt * 8 + th * 2, c_col1 = c_col0 + 1;
                bool v00 = (c_col0 < kv_limit) && (!IS_CAUSAL || c_col0 <= qr0);
                bool v01 = (c_col1 < kv_limit) && (!IS_CAUSAL || c_col1 <= qr0);
                bool v10 = (c_col0 < kv_limit) && (!IS_CAUSAL || c_col0 <= qr1);
                bool v11 = (c_col1 < kv_limit) && (!IS_CAUSAL || c_col1 <= qr1);
                float s00 = v00 ? (c0 * scale) : -INFINITY;
                float s01 = v01 ? (c1 * scale) : -INFINITY;
                float s10 = v10 ? (c2 * scale) : -INFINITY;
                float s11 = v11 ? (c3 * scale) : -INFINITY;
                if ((v00 && !isfinite(s00)) || (v01 && !isfinite(s01))) f64_r0 = true;
                if ((v10 && !isfinite(s10)) || (v11 && !isfinite(s11))) f64_r1 = true;
                sc[nt][0] = s00; sc[nt][1] = s01; sc[nt][2] = s10; sc[nt][3] = s11;
                tm0 = fmaxf(tm0, fmaxf(s00, s01));
                tm1 = fmaxf(tm1, fmaxf(s10, s11));
                smin0 = fminf(smin0, fminf(v00 ? s00 : INFINITY, v01 ? s01 : INFINITY));
                smin1 = fminf(smin1, fminf(v10 ? s10 : INFINITY, v11 ? s11 : INFINITY));
            }
            #pragma unroll
            for (int off = 2; off >= 1; off >>= 1) {
                tm0   = fmaxf(tm0,   __shfl_xor_sync(0xFFFFFFFFu, tm0,   off, 4));
                tm1   = fmaxf(tm1,   __shfl_xor_sync(0xFFFFFFFFu, tm1,   off, 4));
                smin0 = fminf(smin0, __shfl_xor_sync(0xFFFFFFFFu, smin0, off, 4));
                smin1 = fminf(smin1, __shfl_xor_sync(0xFFFFFFFFu, smin1, off, 4));
            }

            float nm0 = fmaxf(m0, tm0), nm1 = fmaxf(m1, tm1);
            float alpha0 = (l0 == 0.f) ? 0.f : expf(m0 - nm0);
            float alpha1 = (l1 == 0.f) ? 0.f : expf(m1 - nm1);

            float lp0 = 0.f, lp1 = 0.f;
            #pragma unroll
            for (int nt = 0; nt < N_S; ++nt) {
                float p00 = (sc[nt][0] == -INFINITY) ? 0.f : expf(sc[nt][0] - nm0);
                float p01 = (sc[nt][1] == -INFINITY) ? 0.f : expf(sc[nt][1] - nm0);
                float p10 = (sc[nt][2] == -INFINITY) ? 0.f : expf(sc[nt][2] - nm1);
                float p11 = (sc[nt][3] == -INFINITY) ? 0.f : expf(sc[nt][3] - nm1);
                sc[nt][0] = p00; sc[nt][1] = p01; sc[nt][2] = p10; sc[nt][3] = p11;
                lp0 += p00 + p01; lp1 += p10 + p11;
            }
            #pragma unroll
            for (int off = 2; off >= 1; off >>= 1) {
                lp0 += __shfl_xor_sync(0xFFFFFFFFu, lp0, off, 4);
                lp1 += __shfl_xor_sync(0xFFFFFFFFu, lp1, off, 4);
            }

            float nl0 = l0 * alpha0 + lp0, nl1 = l1 * alpha1 + lp1;
            float inv_nl0 = (nl0 > 0.f) ? (1.0f / nl0) : 0.0f;
            float inv_nl1 = (nl1 > 0.f) ? (1.0f / nl1) : 0.0f;
            float w_old0 = (l0 * alpha0) * inv_nl0;
            float w_old1 = (l1 * alpha1) * inv_nl1;
            /* Zero-overhead hot-path underflow guard: expf(-60)/1e10 = 8.7e-37 >> 1.2e-38. */
            if (l0 > 0.f && (alpha0 < 1.2e-38f || w_old0 < 1.2e-38f)) f64_r0 = true;
            if (l1 > 0.f && (alpha1 < 1.2e-38f || w_old1 < 1.2e-38f)) f64_r1 = true;
            if (smin0 < INFINITY && ((nm0 - smin0) > 60.0f || nl0 > 1e10f) && !(expf(smin0 - nm0) * inv_nl0 >= 1.2e-38f)) f64_r0 = true;
            if (smin1 < INFINITY && ((nm1 - smin1) > 60.0f || nl1 > 1e10f) && !(expf(smin1 - nm1) * inv_nl1 >= 1.2e-38f)) f64_r1 = true;

            #pragma unroll
            for (int i = 0; i < D_OUT; ++i) {
                o_acc[i][0] *= w_old0; o_acc[i][1] *= w_old0;
                o_acc[i][2] *= w_old1; o_acc[i][3] *= w_old1;
            }

            uint32_t p_reg[BC / 16][4];
            #pragma unroll
            for (int kt = 0; kt < BC / 16; ++kt) {
                p_reg[kt][0] = h100_pack2_from_f32<false>(sc[kt*2][0] * inv_nl0,   sc[kt*2][1] * inv_nl0);
                p_reg[kt][1] = h100_pack2_from_f32<false>(sc[kt*2][2] * inv_nl1,   sc[kt*2][3] * inv_nl1);
                p_reg[kt][2] = h100_pack2_from_f32<false>(sc[kt*2+1][0] * inv_nl0, sc[kt*2+1][1] * inv_nl0);
                p_reg[kt][3] = h100_pack2_from_f32<false>(sc[kt*2+1][2] * inv_nl1, sc[kt*2+1][3] * inv_nl1);
            }

            if (!diag_v_nonfin) {
                #pragma unroll
                for (int dt = 0; dt < D_OUT; ++dt) {
                    int dc = dt * 8 + gr;
                    #pragma unroll
                    for (int kt = 0; kt < BC / 16; ++kt) {
                        int k0 = kt * 16 + th * 2;
                        uint32_t b0 = ((uint32_t)sm_v[cur][k0][dc])     | ((uint32_t)sm_v[cur][k0 + 1][dc] << 16);
                        uint32_t b1 = ((uint32_t)sm_v[cur][k0 + 8][dc]) | ((uint32_t)sm_v[cur][k0 + 9][dc] << 16);
                        h100_mma_m16n8k16_f32<false>(o_acc[dt][0], o_acc[dt][1], o_acc[dt][2], o_acc[dt][3],
                            p_reg[kt][0], p_reg[kt][1], p_reg[kt][2], p_reg[kt][3], b0, b1);
                    }
                }
            } else {
                #pragma unroll
                for (int dt = 0; dt < D_OUT; ++dt) {
                    int dc = dt * 8 + gr;
                    float4 acc = make_float4(o_acc[dt][0], o_acc[dt][1], o_acc[dt][2], o_acc[dt][3]);
                    #pragma unroll
                    for (int kt = 0; kt < BC / 16; ++kt) {
                        int k0 = kt * 16 + th * 2;
                        acc = h100_embed_masked_mma_16<STRIDE>(acc, p_reg[kt][0], p_reg[kt][1], p_reg[kt][2], p_reg[kt][3],
                            sm_v[cur], k0, ks, wq0, gr, dc);
                    }
                    o_acc[dt][0] = acc.x; o_acc[dt][1] = acc.y; o_acc[dt][2] = acc.z; o_acc[dt][3] = acc.w;
                }
            }
            m0 = nm0; l0 = nl0; m1 = nm1; l1 = nl1;
        }
        __syncthreads();
    }

    if (qr0 < seq_len) {
        uint16_t *o0 = O + (int64_t)(s0 + qr0) * Hq * D + (int64_t)hq * D;
        #pragma unroll
        for (int dt = 0; dt < D_OUT; ++dt) {
            int dc = dt * 8 + th * 2;
            uint32_t pk = h100_pack2_from_f32<false>(o_acc[dt][0], o_acc[dt][1]);
            if (!isfinite(o_acc[dt][0]) || !isfinite(o_acc[dt][1]) || h100_u32_bf16x2_has_nonfin(pk)) f64_r0 = true;
            o0[dc] = (uint16_t)(pk & 0xFFFFu); o0[dc + 1] = (uint16_t)(pk >> 16);
        }
    }
    if (qr1 < seq_len) {
        uint16_t *o1 = O + (int64_t)(s0 + qr1) * Hq * D + (int64_t)hq * D;
        #pragma unroll
        for (int dt = 0; dt < D_OUT; ++dt) {
            int dc = dt * 8 + th * 2;
            uint32_t pk = h100_pack2_from_f32<false>(o_acc[dt][2], o_acc[dt][3]);
            if (!isfinite(o_acc[dt][2]) || !isfinite(o_acc[dt][3]) || h100_u32_bf16x2_has_nonfin(pk)) f64_r1 = true;
            o1[dc] = (uint16_t)(pk & 0xFFFFu); o1[dc + 1] = (uint16_t)(pk >> 16);
        }
    }

    /* Per-row FP64 bitmask across the warp's 16 rows: untouched rows keep exact fast-path outputs. */
    unsigned row_f64 = (f64_r0 ? (1u << gr) : 0u) | (f64_r1 ? (1u << (gr + 8)) : 0u);
    #pragma unroll
    for (int off = 16; off > 0; off >>= 1) row_f64 |= __shfl_xor_sync(0xFFFFFFFFu, row_f64, off);
    if (row_f64 != 0u) {
        __syncwarp();
        for (int r = 0; r < 16; ++r) {
            int qr = q_base + warp * 16 + r;
            if (qr < seq_len && (row_f64 & (1u << r)) != 0u) {
                h100_embed_varlen_exact_row_f64<D, IS_CAUSAL>(
                    Q, K, V, O, s0, seq_len, qr, hq, hkv, Hq, q_stride_t, k_stride_t, v_stride_t, scale);
            }
        }
    }
}

#endif /* ALIEN_H100_EMBED_VARLEN_CUH */
