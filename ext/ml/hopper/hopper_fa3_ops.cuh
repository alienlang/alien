/* Hopper sm_90a FA3 WGMMA RS/SS, 3D TMA Store, Scheduler & Fused Dual-Issue Softmax (<= 350 lines). */
#ifndef ALIEN_ML_HOPPER_FA3_OPS_CUH
#define ALIEN_ML_HOPPER_FA3_OPS_CUH

#include "hopper_tma_wgmma.cuh"

namespace alien_hopper {

#if defined(__CUDA_ARCH__) && defined(__CUDA_ARCH_FEAT_SM90_ALL)

__device__ __forceinline__ uint64_t make_desc_v_bf16(uint32_t smem_addr, uint32_t slab_bytes) {
    uint64_t lbo = (uint64_t)(slab_bytes >> 4);
    return (1ULL << 62) | (64ULL << 32) | (lbo << 16) | (uint64_t)((smem_addr >> 4) & 0x3FFFU);
}

__device__ __forceinline__ void tma_store_3d(const CUtensorMap *tmap, const void *src,
                                             int32_t c0, int32_t c1, int32_t c2) {
    asm volatile(
        "cp.async.bulk.tensor.3d.global.shared::cta.bulk_group"
        " [%0, {%1, %2, %3}], [%4];\n"
        :: "l"(tmap), "r"(c0), "r"(c1), "r"(c2), "r"(smem_u32(src)) : "memory");
}

__device__ __forceinline__ float fast_exp2f(float x) {
    float r;
    asm volatile("ex2.approx.ftz.f32 %0, %1;\n" : "=f"(r) : "f"(x));
    return r;
}

template <int SCALE_D>
__device__ __forceinline__ void wgmma_m64n128k16_bf16_rs_tb1(
    float d[64], uint32_t a0, uint32_t a1, uint32_t a2, uint32_t a3, uint64_t desc_b) {
    if constexpr (SCALE_D == 0) {
        asm volatile("wgmma.mma_async.sync.aligned.m64n128k16.f32.bf16.bf16 {" ALIEN_WGMMA_R64_STR "}, {%64,%65,%66,%67}, %68, 0, 1, 1, 1;\n"
                     : ALIEN_WGMMA_D64("=f", d) : "r"(a0), "r"(a1), "r"(a2), "r"(a3), "l"(desc_b));
    } else {
        asm volatile("wgmma.mma_async.sync.aligned.m64n128k16.f32.bf16.bf16 {" ALIEN_WGMMA_R64_STR "}, {%64,%65,%66,%67}, %68, 1, 1, 1, 1;\n"
                     : ALIEN_WGMMA_D64("+f", d) : "r"(a0), "r"(a1), "r"(a2), "r"(a3), "l"(desc_b));
    }
}

template <int SCALE_D>
__device__ __forceinline__ void wgmma_m64n128k32_e4m3_rs(
    float d[64], uint32_t a0, uint32_t a1, uint32_t a2, uint32_t a3, uint64_t desc_b) {
    if constexpr (SCALE_D == 0) {
        asm volatile("wgmma.mma_async.sync.aligned.m64n128k32.f32.e4m3.e4m3 {" ALIEN_WGMMA_R64_STR "}, {%64,%65,%66,%67}, %68, 0, 1, 1;\n"
                     : ALIEN_WGMMA_D64("=f", d) : "r"(a0), "r"(a1), "r"(a2), "r"(a3), "l"(desc_b));
    } else {
        asm volatile("wgmma.mma_async.sync.aligned.m64n128k32.f32.e4m3.e4m3 {" ALIEN_WGMMA_R64_STR "}, {%64,%65,%66,%67}, %68, 1, 1, 1;\n"
                     : ALIEN_WGMMA_D64("+f", d) : "r"(a0), "r"(a1), "r"(a2), "r"(a3), "l"(desc_b));
    }
}

__device__ __forceinline__ void fa3_decode_work(
    int widx, int nwork, int grid, int B, int H, int H_kv, int G, int nqt, bool causal,
    int &out_b, int &out_h, int &out_hkv, int &out_qt
) {
    int ew = widx;
    if (causal) {
        int wave = widx / grid;
        if (wave & 1) {
            int wbase = wave * grid;
            int wlen = nwork - wbase;
            if (wlen > grid) wlen = grid;
            ew = wbase + (wlen - 1 - (widx - wbase));
        }
        int bh = B * H;
        int qt_rev = ew / bh;
        int rem = ew - qt_rev * bh;
        out_qt = nqt - 1 - qt_rev;
        out_b = rem / H;
        out_h = rem - out_b * H;
        out_hkv = out_h / G;
    } else {
        int per_kv = G * nqt;
        int kv_idx = ew / per_kv;
        int rem = ew - kv_idx * per_kv;
        out_b = kv_idx / H_kv;
        out_hkv = kv_idx - out_b * H_kv;
        out_qt = rem / G;
        int gh = rem - out_qt * G;
        out_h = out_hkv * G + gh;
    }
}

/* Fused dual-issue Softmax + Pack into p_dst (runs 100% overlapped with P@V(p_src) on Tensor Cores).
 * Requires scl2e > 0 (host routes nonpositive eff_scale to general path).
 * PACK_FP8 scales probabilities by 256 (2^8) in log2 space before E4M3 conversion so small
 * tail probabilities (e.g. exp(-8)) remain well inside normal E4M3 range; l0/l1 carry the
 * matching 256x factor so (P@V)/l cancels 256x automatically and LSE subtracts 8*ln(2). */
template <bool USE_FMA>
__device__ __forceinline__ void fa3_pack_bf16_body(
    const float s[64], float scl2e, float cm0, float cm1, float neg_ms0, float neg_ms1,
    uint32_t p_dst[32], float &rs0, float &rs1
) {
    #pragma unroll
    for (int ks = 0; ks < 8; ++ks) {
        int ta = ks * 2, tb = ks * 2 + 1;
        float e0 = USE_FMA ? fast_exp2f(fmaf(s[4 * ta + 0], scl2e, neg_ms0)) : fast_exp2f(fminf((s[4 * ta + 0] - cm0) * scl2e, 0.0f));
        float e1 = USE_FMA ? fast_exp2f(fmaf(s[4 * ta + 1], scl2e, neg_ms0)) : fast_exp2f(fminf((s[4 * ta + 1] - cm0) * scl2e, 0.0f));
        __nv_bfloat162 b0 = __float22bfloat162_rn(make_float2(e0, e1));
        float e2 = USE_FMA ? fast_exp2f(fmaf(s[4 * ta + 2], scl2e, neg_ms1)) : fast_exp2f(fminf((s[4 * ta + 2] - cm1) * scl2e, 0.0f));
        float e3 = USE_FMA ? fast_exp2f(fmaf(s[4 * ta + 3], scl2e, neg_ms1)) : fast_exp2f(fminf((s[4 * ta + 3] - cm1) * scl2e, 0.0f));
        __nv_bfloat162 b1 = __float22bfloat162_rn(make_float2(e2, e3));
        float e4 = USE_FMA ? fast_exp2f(fmaf(s[4 * tb + 0], scl2e, neg_ms0)) : fast_exp2f(fminf((s[4 * tb + 0] - cm0) * scl2e, 0.0f));
        float e5 = USE_FMA ? fast_exp2f(fmaf(s[4 * tb + 1], scl2e, neg_ms0)) : fast_exp2f(fminf((s[4 * tb + 1] - cm0) * scl2e, 0.0f));
        __nv_bfloat162 b2 = __float22bfloat162_rn(make_float2(e4, e5));
        float e6 = USE_FMA ? fast_exp2f(fmaf(s[4 * tb + 2], scl2e, neg_ms1)) : fast_exp2f(fminf((s[4 * tb + 2] - cm1) * scl2e, 0.0f));
        float e7 = USE_FMA ? fast_exp2f(fmaf(s[4 * tb + 3], scl2e, neg_ms1)) : fast_exp2f(fminf((s[4 * tb + 3] - cm1) * scl2e, 0.0f));
        __nv_bfloat162 b3 = __float22bfloat162_rn(make_float2(e6, e7));
        p_dst[ks * 4 + 0] = *reinterpret_cast<uint32_t *>(&b0);
        p_dst[ks * 4 + 1] = *reinterpret_cast<uint32_t *>(&b1);
        p_dst[ks * 4 + 2] = *reinterpret_cast<uint32_t *>(&b2);
        p_dst[ks * 4 + 3] = *reinterpret_cast<uint32_t *>(&b3);
        rs0 += (e0 + e1) + (e4 + e5);
        rs1 += (e2 + e3) + (e6 + e7);
    }
}

template <bool USE_FMA>
__device__ __forceinline__ void fa3_pack_fp8_body(
    const float s[64], float scl2e, float cm0, float cm1, float neg_ms0, float neg_ms1,
    uint32_t p_dst[16], float &rs0, float &rs1
) {
    #pragma unroll
    for (int ks = 0; ks < 4; ++ks) {
        int bnt = ks * 4;
        #pragma unroll
        for (int pair = 0; pair < 2; ++pair) {
            int ta = bnt + pair * 2, tb = ta + 1;
            float a0 = fast_exp2f(fminf(USE_FMA ? fmaf(s[4 * ta + 0], scl2e, neg_ms0) : ((s[4 * ta + 0] - cm0) * scl2e), 0.0f)) * 256.0f;
            float a1 = fast_exp2f(fminf(USE_FMA ? fmaf(s[4 * ta + 1], scl2e, neg_ms0) : ((s[4 * ta + 1] - cm0) * scl2e), 0.0f)) * 256.0f;
            float b0 = fast_exp2f(fminf(USE_FMA ? fmaf(s[4 * tb + 0], scl2e, neg_ms0) : ((s[4 * tb + 0] - cm0) * scl2e), 0.0f)) * 256.0f;
            float b1 = fast_exp2f(fminf(USE_FMA ? fmaf(s[4 * tb + 1], scl2e, neg_ms0) : ((s[4 * tb + 1] - cm0) * scl2e), 0.0f)) * 256.0f;
            uint16_t h0, h1;
            asm volatile("cvt.rn.satfinite.e4m3x2.f32 %0, %1, %2;\n" : "=h"(h0) : "f"(a1), "f"(a0));
            asm volatile("cvt.rn.satfinite.e4m3x2.f32 %0, %1, %2;\n" : "=h"(h1) : "f"(b1), "f"(b0));
            p_dst[ks * 4 + pair * 2 + 0] = (uint32_t)h0 | ((uint32_t)h1 << 16);
            rs0 += (a0 + a1) + (b0 + b1);

            float a2 = fast_exp2f(fminf(USE_FMA ? fmaf(s[4 * ta + 2], scl2e, neg_ms1) : ((s[4 * ta + 2] - cm1) * scl2e), 0.0f)) * 256.0f;
            float a3 = fast_exp2f(fminf(USE_FMA ? fmaf(s[4 * ta + 3], scl2e, neg_ms1) : ((s[4 * ta + 3] - cm1) * scl2e), 0.0f)) * 256.0f;
            float b2 = fast_exp2f(fminf(USE_FMA ? fmaf(s[4 * tb + 2], scl2e, neg_ms1) : ((s[4 * tb + 2] - cm1) * scl2e), 0.0f)) * 256.0f;
            float b3 = fast_exp2f(fminf(USE_FMA ? fmaf(s[4 * tb + 3], scl2e, neg_ms1) : ((s[4 * tb + 3] - cm1) * scl2e), 0.0f)) * 256.0f;
            uint16_t h2, h3;
            asm volatile("cvt.rn.satfinite.e4m3x2.f32 %0, %1, %2;\n" : "=h"(h2) : "f"(a3), "f"(a2));
            asm volatile("cvt.rn.satfinite.e4m3x2.f32 %0, %1, %2;\n" : "=h"(h3) : "f"(b3), "f"(b2));
            p_dst[ks * 4 + pair * 2 + 1] = (uint32_t)h2 | ((uint32_t)h3 << 16);
            rs1 += (a2 + a3) + (b2 + b3);
        }
    }
}

template <bool PACK_FP8>
__device__ __forceinline__ void fa3_softmax_and_pack_128(
    float s[64], float &m0, float &m1, float &l0, float &l1,
    float &al0, float &al1, float scl2e, int k0, int S_k,
    int elim0, int elim1, int c_sub, bool causal, bool is_first, uint32_t *p_dst
) {
    const bool fast_unmasked = (!causal || (k0 + 128 <= elim0)) && (k0 + 128 <= S_k);
    float rm0 = -INFINITY, rm1 = -INFINITY;
    if (fast_unmasked) {
        #pragma unroll
        for (int nt = 0; nt < 16; ++nt) {
            rm0 = fmaxf(rm0, fmaxf(s[4 * nt],     s[4 * nt + 1]));
            rm1 = fmaxf(rm1, fmaxf(s[4 * nt + 2], s[4 * nt + 3]));
        }
    } else {
        #pragma unroll
        for (int nt = 0; nt < 16; ++nt) {
            int col0 = k0 + nt * 8 + c_sub;
            int col1 = col0 + 1;
            if (col0 >= elim0) s[4 * nt]     = -INFINITY;
            if (col1 >= elim0) s[4 * nt + 1] = -INFINITY;
            if (col0 >= elim1) s[4 * nt + 2] = -INFINITY;
            if (col1 >= elim1) s[4 * nt + 3] = -INFINITY;
            rm0 = fmaxf(rm0, fmaxf(s[4 * nt],     s[4 * nt + 1]));
            rm1 = fmaxf(rm1, fmaxf(s[4 * nt + 2], s[4 * nt + 3]));
        }
    }
    rm0 = fmaxf(rm0, __shfl_xor_sync(0xffffffffu, rm0, 1));
    rm0 = fmaxf(rm0, __shfl_xor_sync(0xffffffffu, rm0, 2));
    rm1 = fmaxf(rm1, __shfl_xor_sync(0xffffffffu, rm1, 1));
    rm1 = fmaxf(rm1, __shfl_xor_sync(0xffffffffu, rm1, 2));

    float nm0 = fmaxf(m0, rm0);
    float nm1 = fmaxf(m1, rm1);
    if (!is_first) {
        al0 = isfinite(nm0) ? fast_exp2f(fminf((m0 - nm0) * scl2e, 0.0f)) : 0.0f;
        al1 = isfinite(nm1) ? fast_exp2f(fminf((m1 - nm1) * scl2e, 0.0f)) : 0.0f;
        l0 *= al0; l1 *= al1;
    } else {
        al0 = 1.0f; al1 = 1.0f;
    }
    m0 = nm0; m1 = nm1;

    float rs0 = 0.0f, rs1 = 0.0f;
    const float cm0 = isfinite(m0) ? m0 : 0.0f;
    const float cm1 = isfinite(m1) ? m1 : 0.0f;
    const float neg_ms0 = isfinite(m0) ? -(m0 * scl2e) : INFINITY;
    const float neg_ms1 = isfinite(m1) ? -(m1 * scl2e) : INFINITY;
    /* Bound |m * scl2e| <= 1024 so FMA rounding error (<= 0.5 ULP <= 6.1e-5) cannot cause
     * catastrophic cancellation or zeroing at s == m on large-logit/large-scale inputs. */
    const bool use_fma = (fabsf(neg_ms0) <= 1024.0f) && (fabsf(neg_ms1) <= 1024.0f);
    if constexpr (!PACK_FP8) {
        if (use_fma) fa3_pack_bf16_body<true>(s, scl2e, cm0, cm1, neg_ms0, neg_ms1, p_dst, rs0, rs1);
        else         fa3_pack_bf16_body<false>(s, scl2e, cm0, cm1, neg_ms0, neg_ms1, p_dst, rs0, rs1);
    } else {
        if (use_fma) fa3_pack_fp8_body<true>(s, scl2e, cm0, cm1, neg_ms0, neg_ms1, p_dst, rs0, rs1);
        else         fa3_pack_fp8_body<false>(s, scl2e, cm0, cm1, neg_ms0, neg_ms1, p_dst, rs0, rs1);
    }
    rs0 += __shfl_xor_sync(0xffffffffu, rs0, 1);
    rs0 += __shfl_xor_sync(0xffffffffu, rs0, 2);
    rs1 += __shfl_xor_sync(0xffffffffu, rs1, 1);
    rs1 += __shfl_xor_sync(0xffffffffu, rs1, 2);
    l0 += rs0; l1 += rs1;
}

__device__ __forceinline__ void fa3_rescale_o(float o[64], float al0, float al1) {
    #pragma unroll
    for (int nt = 0; nt < 16; ++nt) {
        o[4 * nt]     *= al0; o[4 * nt + 1] *= al0;
        o[4 * nt + 2] *= al1; o[4 * nt + 3] *= al1;
    }
}

__device__ __forceinline__ void fa3_store_o_tma(
    const CUtensorMap *tmap_o, uint8_t *ebuf,
    float o[64], float m0, float m1, float l0, float l1,
    float *lse_ptr, float *norm_ptr, __nv_bfloat16 *o_ptr,
    int b, int h, int B, int H, int S_q, int q_wg,
    int wgt, int r0, int r1, int c_sub,
    uint32_t wg_bar_id, int &epi_issued, bool use_tma_o,
    float eff_scale, bool lse_hb = false, float out_scale = 1.0f, bool fp8_p_scaled = false
) {
    float raw_inv0 = (l0 > 0.0f) ? (1.0f / l0) : 0.0f;
    float raw_inv1 = (l1 > 0.0f) ? (1.0f / l1) : 0.0f;
    float sc0 = raw_inv0 * out_scale;
    float sc1 = raw_inv1 * out_scale;
    float lse_bias_ln2 = fp8_p_scaled ? (8.0f * 0.69314718056f) : 0.0f;
    int ql0 = q_wg + r0, ql1 = q_wg + r1;
    int qr0 = b * S_q + ql0, qr1 = b * S_q + ql1;
    int lane = wgt & 31;
    if ((lane & 3) == 0) {
        if (lse_ptr) {
            size_t lb = lse_hb ? ((size_t)h * (size_t)(B * S_q) + (size_t)(b * S_q)) : ((size_t)(b * H + h) * (size_t)S_q);
            if (ql0 < S_q) lse_ptr[lb + (size_t)ql0] = (l0 > 0.0f) ? ((m0 * eff_scale) + (logf(l0) - lse_bias_ln2)) : -INFINITY;
            if (ql1 < S_q) lse_ptr[lb + (size_t)ql1] = (l1 > 0.0f) ? ((m1 * eff_scale) + (logf(l1) - lse_bias_ln2)) : -INFINITY;
        }
        if (norm_ptr) {
            if (ql0 < S_q) {
                size_t ni = ((size_t)(b * H + h) * (size_t)S_q + (size_t)ql0) * 2u;
                norm_ptr[ni] = (l0 > 0.0f) ? (m0 * eff_scale) : -INFINITY;
                norm_ptr[ni + 1] = raw_inv0;
            }
            if (ql1 < S_q) {
                size_t ni = ((size_t)(b * H + h) * (size_t)S_q + (size_t)ql1) * 2u;
                norm_ptr[ni] = (l1 > 0.0f) ? (m1 * eff_scale) : -INFINITY;
                norm_ptr[ni + 1] = raw_inv1;
            }
        }
    }

    if (use_tma_o && q_wg + 64 <= S_q) {
        if (epi_issued > 0) {
            if (wgt == 0) tma_store_wait<0>();
            bar_sync_id(wg_bar_id, 128u);
        }
        const int sw0 = r0 & 7, sw1 = r1 & 7;
        #pragma unroll
        for (int sl = 0; sl < 2; ++sl) {
            uint8_t *sb = ebuf + sl * 8192;
            #pragma unroll
            for (int nt_loc = 0; nt_loc < 8; ++nt_loc) {
                int nt = sl * 8 + nt_loc;
                int cb = nt_loc * 16 + c_sub * 2;
                int off0 = r0 * 128 + (((cb >> 4) ^ sw0) << 4) + (cb & 15);
                int off1 = r1 * 128 + (((cb >> 4) ^ sw1) << 4) + (cb & 15);
                __nv_bfloat162 b0 = __float22bfloat162_rn(make_float2(o[4 * nt] * sc0, o[4 * nt + 1] * sc0));
                __nv_bfloat162 b1 = __float22bfloat162_rn(make_float2(o[4 * nt + 2] * sc1, o[4 * nt + 3] * sc1));
                *(uint32_t *)(sb + off0) = *reinterpret_cast<uint32_t *>(&b0);
                *(uint32_t *)(sb + off1) = *reinterpret_cast<uint32_t *>(&b1);
            }
        }
        fence_proxy_async();
        bar_sync_id(wg_bar_id, 128u);
        if (wgt == 0) {
            tma_store_3d(tmap_o, ebuf,        0,  h, b * S_q + q_wg);
            tma_store_3d(tmap_o, ebuf + 8192, 64, h, b * S_q + q_wg);
            tma_store_commit();
        }
        ++epi_issued;
    } else {
        const bool o_aligned4 = ((((uintptr_t)o_ptr) & 3u) == 0u);
        #pragma unroll
        for (int nt = 0; nt < 16; ++nt) {
            int col = nt * 8 + c_sub;
            if (ql0 < S_q) {
                __nv_bfloat16 *dst0 = o_ptr + ((size_t)qr0 * (size_t)H + (size_t)h) * 128u + (size_t)col;
                float v0 = o[4 * nt] * sc0, v1 = o[4 * nt + 1] * sc0;
                if (o_aligned4) {
                    __nv_bfloat162 b0 = __float22bfloat162_rn(make_float2(v0, v1));
                    *(uint32_t *)dst0 = *reinterpret_cast<uint32_t *>(&b0);
                } else {
                    dst0[0] = __float2bfloat16(v0);
                    dst0[1] = __float2bfloat16(v1);
                }
            }
            if (ql1 < S_q) {
                __nv_bfloat16 *dst1 = o_ptr + ((size_t)qr1 * (size_t)H + (size_t)h) * 128u + (size_t)col;
                float v2 = o[4 * nt + 2] * sc1, v3 = o[4 * nt + 3] * sc1;
                if (o_aligned4) {
                    __nv_bfloat162 b1 = __float22bfloat162_rn(make_float2(v2, v3));
                    *(uint32_t *)dst1 = *reinterpret_cast<uint32_t *>(&b1);
                } else {
                    dst1[0] = __float2bfloat16(v2);
                    dst1[1] = __float2bfloat16(v3);
                }
            }
        }
    }
}

#endif /* __CUDA_ARCH_FEAT_SM90_ALL */

} // namespace alien_hopper
#endif /* ALIEN_ML_HOPPER_FA3_OPS_CUH */
