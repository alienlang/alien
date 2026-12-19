/* AlienVLM Native Hopper sm_90a WGMMA + Split-Box 128B-Swizzled TMA FA3 (<= 350 lines). */
#ifndef ALIEN_VLM_SM90_FA3_BF16_CUH
#define ALIEN_VLM_SM90_FA3_BF16_CUH

#include "vlm_sm90_tma.cuh"
#include "vlm_flash_varlen.cuh"

#if defined(__CUDA_ARCH__) && defined(__CUDA_ARCH_FEAT_SM90_ALL)
__device__ __forceinline__ uint64_t vlm_sm90_make_desc_sw128(const void *smem_ptr) {
    uint32_t addr = (uint32_t)__cvta_generic_to_shared(smem_ptr);
    return (uint64_t)((addr >> 4) & 0x3FFFU) | (64ULL << 32) | (1ULL << 62);
}

__device__ __forceinline__ void vlm_wgmma_m64n64k16_rs(
    float d[32], uint32_t a0, uint32_t a1, uint32_t a2, uint32_t a3, uint64_t desc_b, int trans_b) {
    if (trans_b == 0) {
        asm volatile(
            "wgmma.mma_async.sync.aligned.m64n64k16.f32.bf16.bf16 "
            "{%0,%1,%2,%3,%4,%5,%6,%7,%8,%9,%10,%11,%12,%13,%14,%15,"
            "%16,%17,%18,%19,%20,%21,%22,%23,%24,%25,%26,%27,%28,%29,%30,%31}, "
            "{%32,%33,%34,%35}, %36, 1, 1, 1, 0;\n"
            : "+f"(d[0]),"+f"(d[1]),"+f"(d[2]),"+f"(d[3]),"+f"(d[4]),"+f"(d[5]),"+f"(d[6]),"+f"(d[7]),
              "+f"(d[8]),"+f"(d[9]),"+f"(d[10]),"+f"(d[11]),"+f"(d[12]),"+f"(d[13]),"+f"(d[14]),"+f"(d[15]),
              "+f"(d[16]),"+f"(d[17]),"+f"(d[18]),"+f"(d[19]),"+f"(d[20]),"+f"(d[21]),"+f"(d[22]),"+f"(d[23]),
              "+f"(d[24]),"+f"(d[25]),"+f"(d[26]),"+f"(d[27]),"+f"(d[28]),"+f"(d[29]),"+f"(d[30]),"+f"(d[31])
            : "r"(a0), "r"(a1), "r"(a2), "r"(a3), "l"(desc_b));
    } else {
        asm volatile(
            "wgmma.mma_async.sync.aligned.m64n64k16.f32.bf16.bf16 "
            "{%0,%1,%2,%3,%4,%5,%6,%7,%8,%9,%10,%11,%12,%13,%14,%15,"
            "%16,%17,%18,%19,%20,%21,%22,%23,%24,%25,%26,%27,%28,%29,%30,%31}, "
            "{%32,%33,%34,%35}, %36, 1, 1, 1, 1;\n"
            : "+f"(d[0]),"+f"(d[1]),"+f"(d[2]),"+f"(d[3]),"+f"(d[4]),"+f"(d[5]),"+f"(d[6]),"+f"(d[7]),
              "+f"(d[8]),"+f"(d[9]),"+f"(d[10]),"+f"(d[11]),"+f"(d[12]),"+f"(d[13]),"+f"(d[14]),"+f"(d[15]),
              "+f"(d[16]),"+f"(d[17]),"+f"(d[18]),"+f"(d[19]),"+f"(d[20]),"+f"(d[21]),"+f"(d[22]),"+f"(d[23]),
              "+f"(d[24]),"+f"(d[25]),"+f"(d[26]),"+f"(d[27]),"+f"(d[28]),"+f"(d[29]),"+f"(d[30]),"+f"(d[31])
            : "r"(a0), "r"(a1), "r"(a2), "r"(a3), "l"(desc_b));
    }
}
#endif

/* Native Hopper sm_90a 3-Warpgroup (Br=128: 2 Consumer WGs + 1 Producer WG + setmaxnreg)
 * Split-Box 128B-Swizzled TMA + Mbarrier + WGMMA FA3 (Dh=128, 2x TMA K/V reuse, 2x WGMMA throughput!). */
template <int DH>
__global__ void __launch_bounds__(384, 1)
k_vlm_sm90_fa3_varlen_bf16(const __grid_constant__ CUtensorMap tmap_K,
                           const __grid_constant__ CUtensorMap tmap_V,
                           const __nv_bfloat16 *__restrict__ Q,
                           const __nv_bfloat16 *__restrict__ V_raw,
                           __nv_bfloat16 *__restrict__ O,
                           const int32_t *__restrict__ cu_seqlens,
                           int num_seqs, int n_h, int n_kv, float scale, int causal) {
#if defined(__CUDA_ARCH__) && defined(__CUDA_ARCH_FEAT_SM90_ALL)
    constexpr int BR = 128, BC = 64;
    constexpr int BOX_ELEMS = 64 * 64;
    constexpr int K_TILES = DH / 16;

    int seq_id = blockIdx.z, head = blockIdx.y;
    if (seq_id >= num_seqs || head >= n_h) return;
    int seq_start = cu_seqlens[seq_id], seq_end = cu_seqlens[seq_id + 1];
    int q_tile_start = seq_start + (int)blockIdx.x * BR;
    if (q_tile_start >= seq_end) return;

    int kv_head = head / (n_h / n_kv);
    int q_stride = n_h * DH;

    extern __shared__ __align__(128) uint8_t smem_raw[];
    __nv_bfloat16 *sb0 = (__nv_bfloat16 *)smem_raw;
    __nv_bfloat16 *sb1 = (__nv_bfloat16 *)(smem_raw + 4 * BOX_ELEMS * sizeof(__nv_bfloat16));
    uint64_t *full_bar  = (uint64_t *)(smem_raw + 8 * BOX_ELEMS * sizeof(__nv_bfloat16));
    uint64_t *empty_bar = full_bar + 2;
    uint32_t *s_vnan    = (uint32_t *)(empty_bar + 2);

    int tid = threadIdx.x;
    if (tid == 0) {
        vlm_mbar_init(&full_bar[0], 1u);  vlm_mbar_init(&full_bar[1], 1u);
        vlm_mbar_init(&empty_bar[0], 2u); vlm_mbar_init(&empty_bar[1], 2u); /* 2 consumer WGs */
        asm volatile("fence.mbarrier_init.release.cluster;\n" ::: "memory");
        vlm_fence_proxy_async_shared(); /* Publish mbarrier init to async TMA proxy before first TMA load */
    }
    __syncthreads();

    int kv_limit = causal ? min(seq_end, q_tile_start + BR) : seq_end;
    int num_kv_tiles = (kv_limit - seq_start + BC - 1) / BC;
    if (num_kv_tiles <= 0) return;

    /* ---------------- Producer Warpgroup (WG2: threads 256..383, setmaxnreg.dec 40) ---------------- */
    if (tid >= 256) {
        asm volatile("setmaxnreg.dec.sync.aligned.u32 40;\n" ::);
        if (tid == 256) {
            uint32_t ep0 = 0u, ep1 = 0u;
            constexpr uint32_t tx_bytes = (uint32_t)(4 * BOX_ELEMS * sizeof(__nv_bfloat16));
            for (int t = 0; t < num_kv_tiles; ++t) {
                int st = t & 1;
                if (t >= 2) {
                    if (st == 0) { vlm_mbar_wait(&empty_bar[0], ep0); ep0 ^= 1u; }
                    else         { vlm_mbar_wait(&empty_bar[1], ep1); ep1 ^= 1u; }
                }
                __nv_bfloat16 *sb = (st == 0) ? sb0 : sb1;
                uint64_t *fb = (st == 0) ? &full_bar[0] : &full_bar[1];
                int k_row = seq_start + t * BC;
                int c0 = kv_head * DH;
                vlm_mbar_arrive_expect_tx(fb, tx_bytes);
                vlm_tma_load_2d(&tmap_K, sb + 0 * BOX_ELEMS, fb, c0,      k_row);
                vlm_tma_load_2d(&tmap_K, sb + 1 * BOX_ELEMS, fb, c0 + 64, k_row);
                vlm_tma_load_2d(&tmap_V, sb + 2 * BOX_ELEMS, fb, c0,      k_row);
                vlm_tma_load_2d(&tmap_V, sb + 3 * BOX_ELEMS, fb, c0 + 64, k_row);
            }
        }
        return;
    }

    /* ---------------- 2 Consumer Warpgroups (WG0: 0..127, WG1: 128..255, setmaxnreg.inc 192) ---------------- */
    asm volatile("setmaxnreg.inc.sync.aligned.u32 192;\n" ::);
    int wg_id = tid >> 7;        /* 0 or 1 */
    int ltid  = tid & 127;       /* 0..127 within consumer WG */
    int wid   = ltid >> 5;       /* 0..3 */
    int lane  = ltid & 31;
    int g_row = lane >> 2, g_col = (lane & 3) * 2;
    int q0_pos = q_tile_start + wg_id * 64 + wid * 16 + g_row, q1_pos = q0_pos + 8;

    uint32_t q_reg[K_TILES][4];
    #pragma unroll
    for (int kt = 0; kt < K_TILES; ++kt) {
        int k0 = kt * 16;
        if (q0_pos < seq_end) {
            const __nv_bfloat16 *p0 = Q + (size_t)q0_pos * q_stride + head * DH + k0;
            q_reg[kt][0] = *(const uint32_t *)(p0 + g_col);
            q_reg[kt][2] = *(const uint32_t *)(p0 + g_col + 8);
        } else { q_reg[kt][0] = 0u; q_reg[kt][2] = 0u; }
        if (q1_pos < seq_end) {
            const __nv_bfloat16 *p1 = Q + (size_t)q1_pos * q_stride + head * DH + k0;
            q_reg[kt][1] = *(const uint32_t *)(p1 + g_col);
            q_reg[kt][3] = *(const uint32_t *)(p1 + g_col + 8);
        } else { q_reg[kt][1] = 0u; q_reg[kt][3] = 0u; }
    }

    float o_acc0[32], o_acc1[32];
    #pragma unroll
    for (int r = 0; r < 32; ++r) { o_acc0[r] = 0.0f; o_acc1[r] = 0.0f; }
    float m_row0 = -INFINITY, m_row1 = -INFINITY, l_row0 = 0.0f, l_row1 = 0.0f;
    const float scale_log2e = scale * 1.4426950408889634f;
    uint32_t fp0 = 0u, fp1 = 0u;

    for (int t = 0; t < num_kv_tiles; ++t) {
        int st = t & 1;
        int k_tile = seq_start + t * BC;
        if (st == 0) { vlm_mbar_wait(&full_bar[0], fp0); fp0 ^= 1u; }
        else         { vlm_mbar_wait(&full_bar[1], fp1); fp1 ^= 1u; }

        __nv_bfloat16 *sb   = (st == 0) ? sb0 : sb1;
        __nv_bfloat16 *sKlo = sb + 0 * BOX_ELEMS;
        __nv_bfloat16 *sKhi = sb + 1 * BOX_ELEMS;
        __nv_bfloat16 *sVlo = sb + 2 * BOX_ELEMS;
        __nv_bfloat16 *sVhi = sb + 3 * BOX_ELEMS;

        /* Generic-proxy SMEM V row zeroing + diagonal causal nonfinite-V detection */
        bool is_diag = causal && (k_tile + BC > q_tile_start);
        if (k_tile + BC > seq_end) {
            int valid_rows = seq_end - k_tile;
            for (int r = valid_rows; r < BC; ++r) {
                for (int d = tid; d < 64; d += 256) {
                    sVlo[r * 64 + d] = __float2bfloat16_rn(0.0f);
                    sVhi[r * 64 + d] = __float2bfloat16_rn(0.0f);
                }
            }
            vlm_fence_proxy_async_shared();
            asm volatile("bar.sync 1, 256;\n" ::: "memory");
        }
        if (is_diag) {
            if (tid == 0) s_vnan[st] = 0u;
            asm volatile("bar.sync 1, 256;\n" ::: "memory");
            int lnan = 0;
            for (int i = tid; i < BOX_ELEMS; i += 256) {
                uint16_t a = *(const uint16_t *)(sVlo + i), b = *(const uint16_t *)(sVhi + i);
                if ((a & 0x7F80u) == 0x7F80u || (b & 0x7F80u) == 0x7F80u) lnan = 1;
            }
            if (__any_sync(0xFFFFFFFFu, lnan) && lane == 0) atomicExch(&s_vnan[st], 1u);
            asm volatile("bar.sync 1, 256;\n" ::: "memory");
        }

        /* 1. S = Q[64, 128] @ K[64, 128]^T using 128B-swizzled K_lo (kt=0..3) & K_hi (kt=4..7)! */
        float s_acc[32];
        #pragma unroll
        for (int r = 0; r < 32; ++r) s_acc[r] = 0.0f;
        uint64_t dk_lo = vlm_sm90_make_desc_sw128(sKlo);
        uint64_t dk_hi = vlm_sm90_make_desc_sw128(sKhi);
        vlm_wgmma_fence();
        #pragma unroll
        for (int kt = 0; kt < 4; ++kt) {
            /* Each k-step of 16 BF16 = 32 B -> offset = (kt * 32) >> 4 = kt * 2 in addr field! */
            vlm_wgmma_m64n64k16_rs(s_acc, q_reg[kt][0], q_reg[kt][1], q_reg[kt][2], q_reg[kt][3], dk_lo + (uint64_t)(kt * 2), 0);
        }
        #pragma unroll
        for (int kt = 0; kt < 4; ++kt) {
            vlm_wgmma_m64n64k16_rs(s_acc, q_reg[kt+4][0], q_reg[kt+4][1], q_reg[kt+4][2], q_reg[kt+4][3], dk_hi + (uint64_t)(kt * 2), 0);
        }
        vlm_wgmma_commit();
        vlm_wgmma_wait0();

        /* 2. Online fast exp2f softmax with explicit row-local causal/segment mask & NaN propagation */
        float m0_t = -INFINITY, m1_t = -INFINITY;
        auto nan_max = [](float a, float b) -> float { return (isnan(a) || isnan(b)) ? NAN : fmaxf(a, b); };
        #pragma unroll
        for (int j = 0; j < 8; ++j) {
            int k_c0 = k_tile + j * 8 + g_col, k_c1 = k_c0 + 1;
            bool ok00 = (q0_pos < seq_end) && (k_c0 < seq_end) && (!causal || k_c0 <= q0_pos);
            bool ok01 = (q0_pos < seq_end) && (k_c1 < seq_end) && (!causal || k_c1 <= q0_pos);
            bool ok10 = (q1_pos < seq_end) && (k_c0 < seq_end) && (!causal || k_c0 <= q1_pos);
            bool ok11 = (q1_pos < seq_end) && (k_c1 < seq_end) && (!causal || k_c1 <= q1_pos);
            s_acc[j*4+0] = ok00 ? (s_acc[j*4+0] * scale_log2e) : -INFINITY;
            s_acc[j*4+1] = ok01 ? (s_acc[j*4+1] * scale_log2e) : -INFINITY;
            s_acc[j*4+2] = ok10 ? (s_acc[j*4+2] * scale_log2e) : -INFINITY;
            s_acc[j*4+3] = ok11 ? (s_acc[j*4+3] * scale_log2e) : -INFINITY;
            m0_t = nan_max(m0_t, nan_max(s_acc[j*4+0], s_acc[j*4+1]));
            m1_t = nan_max(m1_t, nan_max(s_acc[j*4+2], s_acc[j*4+3]));
        }
        m0_t = nan_max(m0_t, __shfl_xor_sync(0xFFFFFFFFu, m0_t, 1)); m0_t = nan_max(m0_t, __shfl_xor_sync(0xFFFFFFFFu, m0_t, 2));
        m1_t = nan_max(m1_t, __shfl_xor_sync(0xFFFFFFFFu, m1_t, 1)); m1_t = nan_max(m1_t, __shfl_xor_sync(0xFFFFFFFFu, m1_t, 2));

        float m0_new = nan_max(m_row0, m0_t), m1_new = nan_max(m_row1, m1_t);
        float a0_sc  = (m_row0 == -INFINITY) ? (isnan(m0_new) ? NAN : 0.0f) : exp2f(m_row0 - m0_new);
        float a1_sc  = (m_row1 == -INFINITY) ? (isnan(m1_new) ? NAN : 0.0f) : exp2f(m_row1 - m1_new);
        #pragma unroll
        for (int j = 0; j < 8; ++j) {
            o_acc0[j*4+0] *= a0_sc; o_acc0[j*4+1] *= a0_sc; o_acc0[j*4+2] *= a1_sc; o_acc0[j*4+3] *= a1_sc;
            o_acc1[j*4+0] *= a0_sc; o_acc1[j*4+1] *= a0_sc; o_acc1[j*4+2] *= a1_sc; o_acc1[j*4+3] *= a1_sc;
        }
        float l0_t = 0.0f, l1_t = 0.0f;
        uint32_t p_reg[4][4];
        #pragma unroll
        for (int j = 0; j < 8; ++j) {
            int k_c0 = k_tile + j * 8 + g_col, k_c1 = k_c0 + 1;
            bool ok00 = (q0_pos < seq_end) && (k_c0 < seq_end) && (!causal || k_c0 <= q0_pos);
            bool ok01 = (q0_pos < seq_end) && (k_c1 < seq_end) && (!causal || k_c1 <= q0_pos);
            bool ok10 = (q1_pos < seq_end) && (k_c0 < seq_end) && (!causal || k_c0 <= q1_pos);
            bool ok11 = (q1_pos < seq_end) && (k_c1 < seq_end) && (!causal || k_c1 <= q1_pos);
            float p00 = ok00 ? exp2f(s_acc[j*4+0] - m0_new) : 0.0f;
            float p01 = ok01 ? exp2f(s_acc[j*4+1] - m0_new) : 0.0f;
            float p10 = ok10 ? exp2f(s_acc[j*4+2] - m1_new) : 0.0f;
            float p11 = ok11 ? exp2f(s_acc[j*4+3] - m1_new) : 0.0f;
            l0_t += p00 + p01; l1_t += p10 + p11;
            int kb = j >> 1, kh = (j & 1) * 2;
            p_reg[kb][kh + 0] = vlm_pack_bf16x2(p00, p01);
            p_reg[kb][kh + 1] = vlm_pack_bf16x2(p10, p11);
        }
        l0_t += __shfl_xor_sync(0xFFFFFFFFu, l0_t, 1); l0_t += __shfl_xor_sync(0xFFFFFFFFu, l0_t, 2);
        l1_t += __shfl_xor_sync(0xFFFFFFFFu, l1_t, 1); l1_t += __shfl_xor_sync(0xFFFFFFFFu, l1_t, 2);
        l_row0 = l_row0 * a0_sc + l0_t; l_row1 = l_row1 * a1_sc + l1_t;
        m_row0 = m0_new; m_row1 = m1_new;

        if (!(is_diag && s_vnan[st])) {
            uint64_t dv_lo = vlm_sm90_make_desc_sw128(sVlo), dv_hi = vlm_sm90_make_desc_sw128(sVhi);
            vlm_wgmma_fence();
            #pragma unroll
            for (int kb = 0; kb < 4; ++kb) {
                vlm_wgmma_m64n64k16_rs(o_acc0, p_reg[kb][0], p_reg[kb][1], p_reg[kb][2], p_reg[kb][3], dv_lo + (uint64_t)(kb * 128), 1);
                vlm_wgmma_m64n64k16_rs(o_acc1, p_reg[kb][0], p_reg[kb][1], p_reg[kb][2], p_reg[kb][3], dv_hi + (uint64_t)(kb * 128), 1);
            }
            vlm_wgmma_commit();
            vlm_wgmma_wait0();
        } else {
            int qbase = lane & ~3, kv_s = n_kv * DH;
            for (int j = 0; j < 8; ++j) {
                int kb = j >> 1, kh = (j & 1) * 2;
                for (int q = 0; q < 4; ++q) {
                    uint32_t pr0 = __shfl_sync(0xFFFFFFFFu, p_reg[kb][kh], qbase + q);
                    uint32_t pr1 = __shfl_sync(0xFFFFFFFFu, p_reg[kb][kh + 1], qbase + q);
                    float2 pf0 = __bfloat1622float2(*(const __nv_bfloat162 *)&pr0), pf1 = __bfloat1622float2(*(const __nv_bfloat162 *)&pr1);
                    float p0[2] = { pf0.x, pf0.y }, p1[2] = { pf1.x, pf1.y };
                    for (int t2 = 0; t2 < 2; ++t2) {
                        int kp = k_tile + j * 8 + q * 2 + t2;
                        if (kp >= seq_end) continue;
                        const __nv_bfloat16 *vr = V_raw + (size_t)kp * kv_s + kv_head * DH;
                        for (int n = 0; n < 8; ++n) {
                            int d0 = n * 8 + g_col;
                            if (q0_pos < seq_end && kp <= q0_pos) { o_acc0[n*4] += p0[t2]*__bfloat162float(vr[d0]); o_acc0[n*4+1] += p0[t2]*__bfloat162float(vr[d0+1]); o_acc1[n*4] += p0[t2]*__bfloat162float(vr[d0+64]); o_acc1[n*4+1] += p0[t2]*__bfloat162float(vr[d0+65]); }
                            if (q1_pos < seq_end && kp <= q1_pos) { o_acc0[n*4+2] += p1[t2]*__bfloat162float(vr[d0]); o_acc0[n*4+3] += p1[t2]*__bfloat162float(vr[d0+1]); o_acc1[n*4+2] += p1[t2]*__bfloat162float(vr[d0+64]); o_acc1[n*4+3] += p1[t2]*__bfloat162float(vr[d0+65]); }
                        }
                    }
                }
            }
        }
        if (wg_id == 0) asm volatile("bar.sync 2, 128;\n" ::: "memory");
        else            asm volatile("bar.sync 3, 128;\n" ::: "memory");
        if (ltid == 0) vlm_mbar_arrive(&empty_bar[st]);
    }

    float inv0 = (l_row0 > 0.0f && isfinite(l_row0)) ? (1.0f / l_row0) : NAN;
    float inv1 = (l_row1 > 0.0f && isfinite(l_row1)) ? (1.0f / l_row1) : NAN;
    #pragma unroll
    for (int j = 0; j < 8; ++j) {
        int d0 = j * 8 + g_col;
        if (q0_pos < seq_end) {
            __nv_bfloat162 v0 = __floats2bfloat162_rn(o_acc0[j*4+0] * inv0, o_acc0[j*4+1] * inv0);
            __nv_bfloat162 v1 = __floats2bfloat162_rn(o_acc1[j*4+0] * inv0, o_acc1[j*4+1] * inv0);
            *(uint32_t *)(O + (size_t)q0_pos * q_stride + head * DH + d0)      = *(const uint32_t *)&v0;
            *(uint32_t *)(O + (size_t)q0_pos * q_stride + head * DH + d0 + 64) = *(const uint32_t *)&v1;
        }
        if (q1_pos < seq_end) {
            __nv_bfloat162 v0 = __floats2bfloat162_rn(o_acc0[j*4+2] * inv1, o_acc0[j*4+3] * inv1);
            __nv_bfloat162 v1 = __floats2bfloat162_rn(o_acc1[j*4+2] * inv1, o_acc1[j*4+3] * inv1);
            *(uint32_t *)(O + (size_t)q1_pos * q_stride + head * DH + d0)      = *(const uint32_t *)&v0;
            *(uint32_t *)(O + (size_t)q1_pos * q_stride + head * DH + d0 + 64) = *(const uint32_t *)&v1;
        }
    }
#else
    (void)tmap_K; (void)tmap_V; (void)Q; (void)V_raw; (void)O; (void)cu_seqlens;
    (void)num_seqs; (void)n_h; (void)n_kv; (void)scale; (void)causal;
#endif
}

static inline int vlm_launch_sm90_fa3_bf16_strict(const __nv_bfloat16 *Q, const __nv_bfloat16 *K,
                                                  const __nv_bfloat16 *V, __nv_bfloat16 *O,
                                                  const int32_t *cu_seqlens, int num_seqs, int max_seqlen,
                                                  int N_total_live, int n_h, int n_kv, int Dh,
                                                  float scale, int causal, cudaStream_t stream) {
    if (N_total_live <= 0 || Dh != 128) return 0;
    CUtensorMap tmK{}, tmV{};
    uint64_t kv_cols = (uint64_t)n_kv * (uint64_t)Dh;
    if (!vlm_sm90_make_tma_2d(&tmK, const_cast<__nv_bfloat16 *>(K), (uint64_t)N_total_live, kv_cols, 64u, 64u, CU_TENSOR_MAP_SWIZZLE_128B) ||
        !vlm_sm90_make_tma_2d(&tmV, const_cast<__nv_bfloat16 *>(V), (uint64_t)N_total_live, kv_cols, 64u, 64u, CU_TENSOR_MAP_SWIZZLE_128B))
        return 0;
    size_t smem = 8ULL * 64ULL * 64ULL * sizeof(__nv_bfloat16) + 64ULL;
    if (cudaFuncSetAttribute(k_vlm_sm90_fa3_varlen_bf16<128>, cudaFuncAttributeMaxDynamicSharedMemorySize, (int)smem) != cudaSuccess) {
        (void)cudaGetLastError();
        return 0;
    }
    dim3 grid((max_seqlen + 127) / 128, n_h, num_seqs);
    k_vlm_sm90_fa3_varlen_bf16<128><<<grid, 384, smem, stream>>>(
        tmK, tmV, Q, V, O, cu_seqlens, num_seqs, n_h, n_kv, scale, causal);
    return (cudaGetLastError() == cudaSuccess) ? 1 : -1;
}

static inline int vlm_dispatch_varlen_attn(const VlmDeviceCaps &caps, uint32_t opt_flags,
                                           const __nv_bfloat16 *Q, const __nv_bfloat16 *K,
                                           const __nv_bfloat16 *V, __nv_bfloat16 *O,
                                           const int32_t *cu_seqlens, int num_seqs, int max_seqlen,
                                           int n_h, int n_kv, int Dh, float scale, int causal,
                                           cudaStream_t stream, int N_total_live = 0, const uint32_t *tile_map = nullptr, int num_tiles = 0) {
    if (caps.fa3_supported && !(opt_flags & VLM_OPT_FORCE_FA2)) {
        int fr = vlm_launch_sm90_fa3_bf16_strict(Q, K, V, O, cu_seqlens, num_seqs, max_seqlen, N_total_live, n_h, n_kv, Dh, scale, causal, stream);
        if (fr == 1) return VLM_OK;
        if (fr < 0) return VLM_ERR_CUDA;
    }
    vlm_launch_flash_varlen(Q, K, V, O, cu_seqlens, num_seqs, max_seqlen, n_h, n_kv, Dh, scale, causal, stream, tile_map, num_tiles);
    return (cudaGetLastError() == cudaSuccess) ? VLM_OK : VLM_ERR_CUDA;
}

#endif /* ALIEN_VLM_SM90_FA3_BF16_CUH */
