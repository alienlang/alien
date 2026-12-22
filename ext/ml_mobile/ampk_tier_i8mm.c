/* AMPK I8MM tier: ARMv8.2-A register-resident packed-A smmla GEMM (8x8 & 8x4 Q8_0 across up to 8 row-groups,
 * 4x8 Q4_K & Q6_K across up to 16 row-groups) + zero-waste sdot 8x1 Q8_0 decode (docs/ALIEN-ML-MOBILE-DESIGN.md,
 * Sections 4.3, 7.1, 8.1 and 8.2). Built with -march=armv8.2-a+dotprod+i8mm. */
#include "ampk_kernels.h"

#if defined(__aarch64__)
#if !defined(__ARM_FEATURE_DOTPROD) || !defined(__ARM_FEATURE_MATMUL_INT8)
#error "ampk_tier_i8mm.c needs -march=armv8.2-a+dotprod+i8mm"
#endif

#define AMPK_NEON_HELPERS_ONLY 1
#include "ampk_neon_impl.h"

/* Zip two 16B signed vectors into two 2x8 I8MM matrices: lo=[a[0..7],b[0..7]], hi=[a[8..15],b[8..15]]. */
AMPK_NEON_INLINE void i8mm_zip_2x8(int8x16_t a, int8x16_t b, int8x16_t *lo, int8x16_t *hi) {
    int64x2_t a64 = vreinterpretq_s64_s8(a), b64 = vreinterpretq_s64_s8(b);
    *lo = vreinterpretq_s8_s64(vzip1q_s64(a64, b64));
    *hi = vreinterpretq_s8_s64(vzip2q_s64(a64, b64));
}

/* Transpose 4 rows of 8 bytes (r0..r3) into 8 columns of 4 bytes packed across (lo, hi). */
AMPK_NEON_INLINE void i8mm_tr_4x8_u8(uint8x8_t r0, uint8x8_t r1, uint8x8_t r2, uint8x8_t r3,
                                     uint8x16_t *lo, uint8x16_t *hi) {
    uint16x4_t a0 = vreinterpret_u16_u8(vzip1_u8(r0, r1)), a1 = vreinterpret_u16_u8(vzip1_u8(r2, r3));
    uint16x4_t b0 = vreinterpret_u16_u8(vzip2_u8(r0, r1)), b1 = vreinterpret_u16_u8(vzip2_u8(r2, r3));
    *lo = vreinterpretq_u8_u16(vcombine_u16(vzip1_u16(a0, a1), vzip2_u16(a0, a1)));
    *hi = vreinterpretq_u8_u16(vcombine_u16(vzip1_u16(b0, b1), vzip2_u16(b0, b1)));
}

/* Pack m (4 or 8) tokens' K_TILE <= 16 blocks into flat contiguous 2x8 I8MM slices ap[16*256] + da[16*8]. */
AMPK_NEON_NOINLINE static void i8mm_q8_rg_pack_a(const uint8_t *const *a_ptrs, size_t m, size_t b0,
                                                 size_t kb, int8_t *ap, float *da) {
    size_t ao = b0 * AMPK_A8_32_BYTES;
    AMPK_NEON_NOUNROLL for (unsigned h = 0u; h < (unsigned)(m >> 2); h++) {
        const uint8_t *x0 = a_ptrs[h * 4u + 0u] + ao, *x1 = a_ptrs[h * 4u + 1u] + ao;
        const uint8_t *x2 = a_ptrs[h * 4u + 2u] + ao, *x3 = a_ptrs[h * 4u + 3u] + ao;
        size_t ap_o = (size_t)h * 32u, da_o = (size_t)h * 4u;
        AMPK_NEON_NOUNROLL for (size_t b = 0u; b < kb; b++) {
            int8_t *ap_b = ap + b * 256u + ap_o;
            vst1q_f32(da + b * 8u + da_o, ampk_neon_f16x4_ptrs(x0, x1, x2, x3));
            AMPK_NEON_UNROLL_FULL for (unsigned qh = 0u; qh < 2u; qh++) {
                size_t xo = 4u + (size_t)qh * 16u, bo = (size_t)qh * 128u;
                int8x16_t l0, h0, l1, h1;
                i8mm_zip_2x8(ampk_neon_ld_s8(x0 + xo), ampk_neon_ld_s8(x1 + xo), &l0, &h0);
                i8mm_zip_2x8(ampk_neon_ld_s8(x2 + xo), ampk_neon_ld_s8(x3 + xo), &l1, &h1);
                vst1q_s8(ap_b + bo + 0u,  l0); vst1q_s8(ap_b + bo + 16u, l1);
                vst1q_s8(ap_b + bo + 64u, h0); vst1q_s8(ap_b + bo + 80u, h1);
            }
            x0 += AMPK_A8_32_BYTES; x1 += AMPK_A8_32_BYTES;
            x2 += AMPK_A8_32_BYTES; x3 += AMPK_A8_32_BYTES;
        }
    }
}

/* Single contiguous pass over kb blocks for one 4-row half of m=4 or m=8 Layout-2 Q8_0 (parity-split, 0 spills). */
AMPK_NEON_INLINE void i8mm_q8_rg_half(unsigned m_tok, const uint8_t *wqb, const uint8_t *wsb,
                                      unsigned half, size_t kb, int is_first, int is_last,
                                      const int8_t *ap, const float *da, float *dh, float acc_h[8][4]) {
    float32x4_t zf = vdupq_n_f32(0.0f);
    const uint8_t *wh = wqb + half * 32u, *sh = wsb + half * 8u;
    AMPK_NEON_NOUNROLL for (unsigned par = 0u; par < 2u; par++) {
        float32x4_t r[8];
        AMPK_NEON_UNROLL_FULL for (unsigned k = 0u; k < m_tok; k++)
            r[k] = is_first ? zf : (par == 0u ? vld1q_f32(dh + k * 8u) : vld1q_f32(acc_h[k]));
        AMPK_NEON_NOUNROLL for (size_t b = par; b < kb; b += 2u) {
            if (m_tok == 8u && half == 0u && b + 2u < kb) {
                const uint8_t *pf = wqb + (b + 2u) * 256u;
                __builtin_prefetch(pf, 0, 0); __builtin_prefetch(pf + 128u, 0, 0);
                __builtin_prefetch(wsb + (b + 2u) * 16u, 0, 0);
            }
            int32x4_t z = vdupq_n_s32(0), a0[4] = {z, z, z, z}, a1[4] = {z, z, z, z};
            const uint8_t *wb = wh + b * 256u;
            const int8_t *ap_b = ap + b * 256u;
            for (unsigned c = 0u; c < 4u; c++) {
                const int8_t *wc = (const int8_t *)(wb + c * 64u), *ac = ap_b + c * 64u;
                int8x16_t w0 = vld1q_s8(wc), w1 = vld1q_s8(wc + 16u);
                AMPK_NEON_UNROLL_FULL for (unsigned p = 0u; p < (m_tok >> 1); p++) {
                    int8x16_t av = vld1q_s8(ac + p * 16u);
                    a0[p] = vmmlaq_s32(a0[p], w0, av);
                    a1[p] = vmmlaq_s32(a1[p], w1, av);
                }
            }
            float32x4_t dw = ampk_neon_f16x4_to_f32x4(sh + b * 16u);
            const float *da_b = da + b * 8u;
#define I8MM_ACC_PAIR(K_, P_, L0_, L1_) do { \
    r[(K_)] = vaddq_f32(r[(K_)], vmulq_f32(vcvtq_f32_s32(vuzp1q_s32(a0[(P_)], a1[(P_)])), vmulq_laneq_f32(dw, vda, L0_))); \
    r[(K_) + 1u] = vaddq_f32(r[(K_) + 1u], vmulq_f32(vcvtq_f32_s32(vuzp2q_s32(a0[(P_)], a1[(P_)])), vmulq_laneq_f32(dw, vda, L1_))); \
} while (0)
            AMPK_NEON_UNROLL_FULL for (unsigned g = 0u; g < (m_tok >> 2); g++) {
                float32x4_t vda = vld1q_f32(da_b + g * 4u);
                I8MM_ACC_PAIR(g * 4u, g * 2u, 0, 1);
                I8MM_ACC_PAIR(g * 4u + 2u, g * 2u + 1u, 2, 3);
            }
#undef I8MM_ACC_PAIR
        }
        AMPK_NEON_UNROLL_FULL for (unsigned k = 0u; k < m_tok; k++) {
            if (par == 0u) vst1q_f32(dh + k * 8u, r[k]);
            else if (is_last) vst1q_f32(dh + k * 8u, vaddq_f32(vld1q_f32(dh + k * 8u), r[k]));
            else vst1q_f32(acc_h[k], r[k]);
        }
    }
}

/* Static register-resident single-sweep Layout-2 Q8_0 core (requires m in {4, 8}, 1 <= n_rg <= 8, nb > 0). */
AMPK_NEON_NOINLINE static void i8mm_dot_q8_0_l2_rg_core(const uint8_t *wq, const uint8_t *ws,
    size_t q_rg_bytes, size_t s_rg_bytes, size_t n_rg, const uint8_t *const *a_ptrs,
    size_t m, size_t nb, float *out) {
    int8_t ap[16u * 256u];
    float da[16u * 8u], acc_o[8][2][8][4];
    for (size_t b0 = 0u; b0 < nb; b0 += 16u) {
        size_t kb = (nb - b0 < 16u) ? (nb - b0) : 16u;
        int is_first = (b0 == 0u), is_last = (b0 + kb == nb);
        i8mm_q8_rg_pack_a(a_ptrs, m, b0, kb, ap, da);
        const uint8_t *wqb = wq + b0 * 256u, *wsb = ws + b0 * 16u;
        for (size_t rg = 0u; rg < n_rg; rg++) {
            float *dst = out + rg * (m * 8u);
            if (rg + 1u < n_rg) { __builtin_prefetch(wqb + q_rg_bytes, 0, 0); __builtin_prefetch(wsb + s_rg_bytes, 0, 0); }
            AMPK_NEON_NOUNROLL for (unsigned half = 0u; half < 2u; half++) {
                if (m == 8u) i8mm_q8_rg_half(8u, wqb, wsb, half, kb, is_first, is_last, ap, da, dst + half * 4u, acc_o[rg][half]);
                else         i8mm_q8_rg_half(4u, wqb, wsb, half, kb, is_first, is_last, ap, da, dst + half * 4u, acc_o[rg][half]);
            }
            if (rg + 1u < n_rg) { wqb += q_rg_bytes; wsb += s_rg_bytes; }
        }
    }
}

AMPK_NEON_COLD_NOINLINE static void i8mm_dot_q8_0_l2_single(const uint8_t *wq, const uint8_t *ws,
    const uint8_t *const *a_ptrs, size_t m, size_t nb, float *out) {
    if (m == 0u) return;
    if (nb == 0u) { ampk_neon_zero_f32(out, m * 8u); return; }
    size_t t0 = 0u;
    while (t0 + 4u <= m) {
        size_t mt = (t0 + 8u <= m) ? 8u : 4u;
        i8mm_dot_q8_0_l2_rg_core(wq, ws, 0u, 0u, 1u, a_ptrs + t0, mt, nb, out + t0 * 8u);
        t0 += mt;
    }
    if (t0 < m) ampk_dot_q8_0_l2_a8_32_dotprod(wq, ws, a_ptrs + t0, m - t0, nb, out + t0 * 8u);
}

AMPK_NEON_COLD void ampk_dot_q8_0_l2_rg_a8_32_i8mm(const uint8_t *wq, const uint8_t *ws,
    size_t q_rg_bytes, size_t s_rg_bytes, size_t n_rg, const uint8_t *const *a_ptrs,
    size_t m, size_t nb, float *out) {
    if (n_rg == 0u || m == 0u) return;
    if (nb == 0u) { ampk_neon_zero_f32(out, n_rg * m * 8u); return; }
    if (m == 8u || m == 4u) {
        for (size_t rg0 = 0u; rg0 < n_rg; rg0 += 8u) {
            size_t chunk = (n_rg - rg0 < 8u) ? (n_rg - rg0) : 8u;
            i8mm_dot_q8_0_l2_rg_core(wq + rg0 * q_rg_bytes, ws + rg0 * s_rg_bytes,
                                     q_rg_bytes, s_rg_bytes, chunk, a_ptrs, m, nb, out + rg0 * (m * 8u));
        }
        return;
    }
    for (size_t rg = 0u; rg < n_rg; rg++)
        i8mm_dot_q8_0_l2_single(wq + rg * q_rg_bytes, ws + rg * s_rg_bytes, a_ptrs, m, nb, out + rg * m * 8u);
}

AMPK_NEON_COLD void ampk_dot_q8_0_l2_a8_32_i8mm(const uint8_t *wq, const uint8_t *ws,
    const uint8_t *const *a_ptrs, size_t m, size_t nb, float *out) {
    i8mm_dot_q8_0_l2_single(wq, ws, a_ptrs, m, nb, out);
}

AMPK_NEON_INLINE int32x4_t i8mm_q4_mmla(int32x4_t acc, uint8x16_t p, int8x16_t al, int8x16_t ah, uint8x16_t hi_mask) {
    return vmmlaq_s32(vmmlaq_s32(acc, vreinterpretq_s8_u8(vshlq_n_u8(p, 4)), al),
                      vreinterpretq_s8_u8(vandq_u8(p, hi_mask)), ah);
}

AMPK_NEON_COLD void ampk_dot_q4_0_l2_a8_32_i8mm(const uint8_t *wq, const uint8_t *ws,
    const uint8_t *const *a_ptrs, size_t m, size_t nb, float *out) {
    if (m == 0u) return;
    if (nb == 0u) { ampk_dot_q4_0_l2_a8_32_dotprod(wq, ws, a_ptrs, m, 0u, out); return; }
    size_t t0 = 0u;
    const uint8x16_t hi_mask = vdupq_n_u8(0xF0u);
    for (; t0 + 2u <= m; t0 += 2u) {
        const uint8_t *a0 = a_ptrs[t0], *a1 = a_ptrs[t0 + 1u];
        float *dst = out + t0 * 8u;
        AMPK_NEON_NOUNROLL for (unsigned h = 0u; h < 2u; h++) {
            float32x4_t zf = vdupq_n_f32(0.0f), e0 = zf, e1 = zf, o0 = zf, o1 = zf;
            AMPK_NEON_NOUNROLL for (size_t b = 0u; b < nb; b++) {
                const uint8_t *wb = wq + b * 128u + h * 32u;
                size_t ao = b * AMPK_A8_32_BYTES;
                int8x16_t al0, al1, ah0, ah1;
                i8mm_zip_2x8(ampk_neon_ld_s8(a0 + ao + 4u),  ampk_neon_ld_s8(a1 + ao + 4u),  &al0, &al1);
                i8mm_zip_2x8(ampk_neon_ld_s8(a0 + ao + 20u), ampk_neon_ld_s8(a1 + ao + 20u), &ah0, &ah1);
                int32x4_t z = vdupq_n_s32(0), s0 = z, s1 = z;
                AMPK_NEON_NOUNROLL for (unsigned c = 0u; c < 2u; c++) {
                    int8x16_t al = (c == 0u) ? al0 : al1, ah = (c == 0u) ? ah0 : ah1;
                    s0 = i8mm_q4_mmla(s0, vld1q_u8(wb + c * 64u), al, ah, hi_mask);
                    s1 = i8mm_q4_mmla(s1, vld1q_u8(wb + c * 64u + 16u), al, ah, hi_mask);
                }
                float32x4_t dw = ampk_neon_f16x4_to_f32x4(ws + b * 16u + h * 8u);
                float da0 = ampk_neon_f16_to_f32(ampk_load_u16(a0 + ao));
                float da1 = ampk_neon_f16_to_f32(ampk_load_u16(a1 + ao));
                float32x4_t t0v = vmulq_f32(vcvtq_f32_s32(vshrq_n_s32(vuzp1q_s32(s0, s1), 4)), vmulq_n_f32(dw, da0));
                float32x4_t t1v = vmulq_f32(vcvtq_f32_s32(vshrq_n_s32(vuzp2q_s32(s0, s1), 4)), vmulq_n_f32(dw, da1));
                if (b & 1u) { o0 = vaddq_f32(o0, t0v); o1 = vaddq_f32(o1, t1v); }
                else        { e0 = vaddq_f32(e0, t0v); e1 = vaddq_f32(e1, t1v); }
            }
            vst1q_f32(dst + h * 4u, vaddq_f32(e0, o0));
            vst1q_f32(dst + h * 4u + 8u, vaddq_f32(e1, o1));
        }
    }
    if (t0 < m) ampk_dot_q4_0_l2_a8_32_dotprod(wq, ws, a_ptrs + t0, m - t0, nb, out + t0 * 8u);
}

/* Register-only 64-bit unpack of Q4_K 8 scales (is_mn=0) or 8 mins (is_mn=1) and 4-row transpose. */
AMPK_NEON_INLINE uint64_t i8mm_q4k_unpack(int is_mn, const uint8_t *sc12) {
    uint32_t u = ampk_load_u32(sc12 + (is_mn ? 4u : 0u)), u2 = ampk_load_u32(sc12 + 8u);
    uint32_t hi = (is_mn ? (u2 >> 4) : u2) & 0x0F0F0F0Fu;
    return (uint64_t)(u & 0x3F3F3F3Fu) | ((uint64_t)(hi | ((u >> 2) & 0x30303030u)) << 32);
}

AMPK_NEON_INLINE void i8mm_q4k_tr4(int is_mn, const uint8_t *h0, const uint8_t *h1,
                                   const uint8_t *h2, const uint8_t *h3, uint8x16_t *o0, uint8x16_t *o1) {
    i8mm_tr_4x8_u8(vcreate_u8(i8mm_q4k_unpack(is_mn, h0 + 4u)), vcreate_u8(i8mm_q4k_unpack(is_mn, h1 + 4u)),
                   vcreate_u8(i8mm_q4k_unpack(is_mn, h2 + 4u)), vcreate_u8(i8mm_q4k_unpack(is_mn, h3 + 4u)), o0, o1);
}

AMPK_NEON_INLINE int32x4_t i8mm_load_sc4(const uint8_t *p) {
    return vreinterpretq_s32_u32(vmovl_u16(vget_low_u16(vmovl_u8(vreinterpret_u8_u32(vdup_n_u32(ampk_load_u32(p)))))));
}

/* Pack 8 tokens' one A8_256 superblock at byte offset ao into ap[16][128] + da[8] + optional bs / b32. */
AMPK_NEON_NOINLINE static void i8mm_pack_a8_256_8t(const uint8_t *const a_ptrs[8], size_t ao, int16_t *bs_out,
    int8_t ap[16][128], float da[8], int32_t b32[16][8]) {
    AMPK_NEON_NOUNROLL for (unsigned tk = 0u; tk < 8u; tk++) {
        const uint8_t *ab = a_ptrs[tk] + ao;
        da[tk] = ampk_bits_f32(ampk_load_u32(ab));
        if (bs_out) vst1q_s16(bs_out + tk * 8u, vreinterpretq_s16_u8(vld1q_u8(ab + 4u)));
    }
    AMPK_NEON_NOUNROLL for (unsigned h = 0u; h < 2u; h++) {
        const uint8_t *p0 = a_ptrs[h * 4u + 0u] + ao + 20u, *p1 = a_ptrs[h * 4u + 1u] + ao + 20u;
        const uint8_t *p2 = a_ptrs[h * 4u + 2u] + ao + 20u, *p3 = a_ptrs[h * 4u + 3u] + ao + 20u;
        unsigned ap_o = h * 64u, b_o = h * 4u;
        AMPK_NEON_NOUNROLL for (unsigned sl = 0u; sl < 16u; sl++) {
            unsigned qo = sl * 16u;
            int8x16_t x0 = ampk_neon_ld_s8(p0 + qo), x1 = ampk_neon_ld_s8(p1 + qo);
            int8x16_t x2 = ampk_neon_ld_s8(p2 + qo), x3 = ampk_neon_ld_s8(p3 + qo);
            if (b32) vst1q_s32(b32[sl] + b_o, vshlq_n_s32(ampk_neon_sum4_s8x16(x0, x1, x2, x3), 5));
            int8x16_t lo, hi;
            i8mm_zip_2x8(x0, x1, &lo, &hi); vst1q_s8(ap[sl] + ap_o + 0u,  lo); vst1q_s8(ap[sl] + ap_o + 16u, hi);
            i8mm_zip_2x8(x2, x3, &lo, &hi); vst1q_s8(ap[sl] + ap_o + 32u, lo); vst1q_s8(ap[sl] + ap_o + 48u, hi);
        }
    }
}

AMPK_NEON_INLINE int8x16_t i8mm_nib4(int8x16_t v, int hi_nib, uint8x16_t low_mask) {
    uint8x16_t u = vreinterpretq_u8_s8(v);
    return vreinterpretq_s8_u8(hi_nib ? vshrq_n_u8(u, 4) : vandq_u8(u, low_mask));
}

/* Streaming 32-byte (2x16B) 4-row x 8-token packed-A Q4_K smmla + scale-MLA. */
AMPK_NEON_INLINE void i8mm_4x8_zpk32_mla(int32x4_t vss[8],
    int8x16_t z01a, int8x16_t z01b, int8x16_t z23a, int8x16_t z23b,
    int8x16_t z01c, int8x16_t z01d, int8x16_t z23c, int8x16_t z23d,
    int hi_nib, uint8x16_t low_mask, const int8_t *p0, const int8_t *p1, int32x4_t vsc, int32x4_t z) {
    int8x16_t w01a = i8mm_nib4(z01a, hi_nib, low_mask), w01b = i8mm_nib4(z01b, hi_nib, low_mask);
    int8x16_t w23a = i8mm_nib4(z23a, hi_nib, low_mask), w23b = i8mm_nib4(z23b, hi_nib, low_mask);
    int32x4_t m01[4], m23[4];
    AMPK_NEON_UNROLL_FULL for (unsigned g = 0u; g < 4u; g++) {
        int8x16_t a0 = vld1q_s8(p0 + g * 32u), a1 = vld1q_s8(p0 + g * 32u + 16u);
        m01[g] = vmmlaq_s32(vmmlaq_s32(z, w01a, a0), w01b, a1);
        m23[g] = vmmlaq_s32(vmmlaq_s32(z, w23a, a0), w23b, a1);
    }
    w01a = i8mm_nib4(z01c, hi_nib, low_mask); w01b = i8mm_nib4(z01d, hi_nib, low_mask);
    w23a = i8mm_nib4(z23c, hi_nib, low_mask); w23b = i8mm_nib4(z23d, hi_nib, low_mask);
    AMPK_NEON_UNROLL_FULL for (unsigned g = 0u; g < 4u; g++) {
        int8x16_t a0 = vld1q_s8(p1 + g * 32u), a1 = vld1q_s8(p1 + g * 32u + 16u);
        m01[g] = vmmlaq_s32(vmmlaq_s32(m01[g], w01a, a0), w01b, a1);
        m23[g] = vmmlaq_s32(vmmlaq_s32(m23[g], w23a, a0), w23b, a1);
        vss[2u * g + 0u] = vmlaq_s32(vss[2u * g + 0u], vuzp1q_s32(m01[g], m23[g]), vsc);
        vss[2u * g + 1u] = vmlaq_s32(vss[2u * g + 1u], vuzp2q_s32(m01[g], m23[g]), vsc);
    }
}

/* Streaming 16-byte 4-row x 8-token packed-A Q6_K smmla + bias-sub + scale-MLA. */
AMPK_NEON_INLINE void i8mm_4x8_pk_mla_sub(int32x4_t vss[8], int8x16_t w0, int8x16_t w1, int8x16_t w2, int8x16_t w3,
    const int8_t *p, int32x4_t vsc, const int32_t *b32, int32x4_t z) {
    int8x16_t w01a, w01b, w23a, w23b;
    i8mm_zip_2x8(w0, w1, &w01a, &w01b); i8mm_zip_2x8(w2, w3, &w23a, &w23b);
#define I8MM_PK_SUB_PAIR(OFF_, K_, L0_, L1_) do { \
    int8x16_t a0_ = vld1q_s8(ph + (OFF_)), a1_ = vld1q_s8(ph + (OFF_) + 16u); \
    int32x4_t m01_ = vmmlaq_s32(vmmlaq_s32(z, w01a, a0_), w01b, a1_); \
    int32x4_t m23_ = vmmlaq_s32(vmmlaq_s32(z, w23a, a0_), w23b, a1_); \
    vss[(K_)]      = vmlaq_s32(vss[(K_)],      vsubq_s32(vuzp1q_s32(m01_, m23_), vdupq_laneq_s32(bv, L0_)), vsc); \
    vss[(K_) + 1u] = vmlaq_s32(vss[(K_) + 1u], vsubq_s32(vuzp2q_s32(m01_, m23_), vdupq_laneq_s32(bv, L1_)), vsc); \
} while (0)
    AMPK_NEON_UNROLL_FULL for (unsigned h = 0u; h < 2u; h++) {
        int32x4_t bv = vld1q_s32(b32 + h * 4u);
        const int8_t *ph = p + h * 64u;
        I8MM_PK_SUB_PAIR(0u, h * 4u, 0, 1);
        I8MM_PK_SUB_PAIR(32u, h * 4u + 2u, 2, 3);
    }
#undef I8MM_PK_SUB_PAIR
}

AMPK_NEON_INLINE void i8mm_qk_acc_parity(float *base, unsigned tk, int first, float32x4_t zf, float32x4_t vt) {
    float *dt = base + tk * 4u;
    vst1q_f32(dt, vaddq_f32(first ? zf : vld1q_f32(dt), vt));
}

AMPK_NEON_INLINE void i8mm_pf_qk_rg(const uint8_t *q3, size_t q_row_stride, size_t q_off2,
                                    const uint8_t *h3, size_t h_row_stride) {
    ampk_neon_pf4(q3 + q_row_stride, q_row_stride, q_off2);
    ampk_neon_pf4(h3 + h_row_stride, h_row_stride, 0u);
}

AMPK_NEON_INLINE int32x4_t i8mm_mlal_4c(int32x4_t acc, int16x8_t m01, int16x8_t m23, int16x4_t b, int init) {
    int32x4_t r = init ? vmull_lane_s16(vget_low_s16(m01), b, 0) : vmlal_lane_s16(acc, vget_low_s16(m01), b, 0);
    r = vmlal_lane_s16(r, vget_high_s16(m01), b, 1);
    r = vmlal_lane_s16(r, vget_low_s16(m23), b, 2);
    return vmlal_lane_s16(r, vget_high_s16(m23), b, 3);
}

/* Compute all 8 tokens' 4-row Q4_K float32x4 terms via transposed mn columns + lane smlal (zero addp). */
AMPK_NEON_NOINLINE static void i8mm_q4k_term(uint8x16_t mn_01, uint8x16_t mn_23,
    float32x4_t vdw, float32x4_t vdm, const int32x4_t vss[8], const int16_t *bs,
    const float *da, float *out_rg, float *eo_o_rg, size_t s) {
    int16x8_t m01 = vreinterpretq_s16_u16(vmovl_u8(vget_low_u8(mn_01)));
    int16x8_t m23 = vreinterpretq_s16_u16(vmovl_u8(vget_high_u8(mn_01)));
    int16x8_t m45 = vreinterpretq_s16_u16(vmovl_u8(vget_low_u8(mn_23)));
    int16x8_t m67 = vreinterpretq_s16_u16(vmovl_u8(vget_high_u8(mn_23)));
    float *base = (s & 1u) ? eo_o_rg : out_rg;
    float32x4_t zf = vdupq_n_f32(0.0f), vda0 = vld1q_f32(da), vda1 = vld1q_f32(da + 4u);
    int first = (s < 2u);
    for (unsigned tk = 0u; tk < 8u; tk++) {
        int16x8_t b = vld1q_s16(bs + tk * 8u);
        int32x4_t vsm = i8mm_mlal_4c(i8mm_mlal_4c(vdupq_n_s32(0), m01, m23, vget_low_s16(b), 1),
                                     m45, m67, vget_high_s16(b), 0);
        float32x4_t vt = vsubq_f32(vmulq_f32(vcvtq_f32_s32(vss[tk]), vmulq_laneq_f32(vdw, vda0, 0)),
                                   vmulq_f32(vcvtq_f32_s32(vsm), vmulq_laneq_f32(vdm, vda0, 0)));
        vda0 = vextq_f32(vda0, vda1, 1); vda1 = vextq_f32(vda1, vda1, 1);
        i8mm_qk_acc_parity(base, tk, first, zf, vt);
    }
}

AMPK_NEON_COLD_NOINLINE static void i8mm_qk_eo_store(const float *eo_o, size_t n_rg, float *out) {
    for (size_t rg = 0u; rg < n_rg; rg++) {
        float *dst = out + rg * 32u;
        const float *src = eo_o + rg * 32u;
        for (unsigned tk = 0u; tk < 8u; tk++)
            vst1q_f32(dst + tk * 4u, vaddq_f32(vld1q_f32(dst + tk * 4u), vld1q_f32(src + tk * 4u)));
    }
}

/* Register-resident batched 4-row x 8-token Q4_K I8MM core (requires m == 8, 1 <= n_rg <= 16, nb > 0). */
AMPK_NEON_NOINLINE static void i8mm_dot_q4_k_4r_core(const uint8_t *hdr, size_t h_stride, size_t h_row_stride,
    const uint8_t *qs, size_t q_stride, size_t q_row_stride, size_t n_rg,
    const uint8_t *const *a_ptrs, size_t nb, float *out) {
    const uint8x16_t low_mask = vdupq_n_u8(0x0Fu);
    const int32x4_t z = vdupq_n_s32(0);
    int8_t ap[16][128];
    int16_t bs[8u * 8u];
    float da[8], eo_o[16u * 32u];
    for (size_t s = 0u; s < nb; s++) {
        i8mm_pack_a8_256_8t(a_ptrs, s * AMPK_A8_256_BYTES, bs, ap, da, NULL);
        const uint8_t *h0 = hdr + s * h_stride, *q0 = qs + s * q_stride;
        for (size_t rg = 0u; rg < n_rg; rg++) {
            const uint8_t *h1 = h0 + h_row_stride, *h2 = h1 + h_row_stride, *h3 = h2 + h_row_stride;
            const uint8_t *q1 = q0 + q_row_stride, *q2 = q1 + q_row_stride, *q3 = q2 + q_row_stride;
            if (rg + 1u < n_rg) i8mm_pf_qk_rg(q3, q_row_stride, 64u, h3, h_row_stride);
            uint8x16_t sc_01, sc_23, mn_01, mn_23;
            uint8_t sc_t[32];
            i8mm_q4k_tr4(0, h0, h1, h2, h3, &sc_01, &sc_23);
            vst1q_u8(sc_t, sc_01); vst1q_u8(sc_t + 16u, sc_23);
            int32x4_t vss[8] = {z, z, z, z, z, z, z, z};
            AMPK_NEON_NOUNROLL for (unsigned p = 0u; p < 4u; p++) {
                unsigned qo = p * 32u, sl = p * 4u;
                int8x16_t z01a, z01b, z23a, z23b, z01c, z01d, z23c, z23d;
                i8mm_zip_2x8(ampk_neon_ld_s8(q0 + qo),       ampk_neon_ld_s8(q1 + qo),       &z01a, &z01b);
                i8mm_zip_2x8(ampk_neon_ld_s8(q2 + qo),       ampk_neon_ld_s8(q3 + qo),       &z23a, &z23b);
                i8mm_zip_2x8(ampk_neon_ld_s8(q0 + qo + 16u), ampk_neon_ld_s8(q1 + qo + 16u), &z01c, &z01d);
                i8mm_zip_2x8(ampk_neon_ld_s8(q2 + qo + 16u), ampk_neon_ld_s8(q3 + qo + 16u), &z23c, &z23d);
                i8mm_4x8_zpk32_mla(vss, z01a, z01b, z23a, z23b, z01c, z01d, z23c, z23d,
                                   0, low_mask, ap[sl], ap[sl + 1u], i8mm_load_sc4(sc_t + p * 8u), z);
                i8mm_4x8_zpk32_mla(vss, z01a, z01b, z23a, z23b, z01c, z01d, z23c, z23d,
                                   1, low_mask, ap[sl + 2u], ap[sl + 3u], i8mm_load_sc4(sc_t + p * 8u + 4u), z);
            }
            float32x4_t vdw, vdm;
            ampk_neon_q4k_load_dm(h0, h1, h2, h3, &vdw, &vdm);
            i8mm_q4k_tr4(1, h0, h1, h2, h3, &mn_01, &mn_23);
            i8mm_q4k_term(mn_01, mn_23, vdw, vdm, vss, bs, da, out + rg * 32u, eo_o + rg * 32u, s);
            if (rg + 1u < n_rg) { h0 = h3 + h_row_stride; q0 = q3 + q_row_stride; }
        }
    }
    if (nb > 1u) i8mm_qk_eo_store(eo_o, n_rg, out);
}

AMPK_NEON_INLINE int8x16_t i8mm_q6k_pack_sc(uint8x16_t t) {
    int32x2_t lo = vget_low_s32(vreinterpretq_s32_u8(t)), hi = vget_high_s32(vreinterpretq_s32_u8(t));
    return vreinterpretq_s8_s32(vcombine_s32(vzip1_s32(lo, hi), vzip2_s32(lo, hi)));
}

AMPK_NEON_INLINE int8x16_t i8mm_q6_w0(const uint8_t *q, uint8x16_t qh, uint8x16_t m3f) {
    return vreinterpretq_s8_u8(vandq_u8(vsliq_n_u8(vld1q_u8(q), qh, 4), m3f));
}
AMPK_NEON_INLINE int8x16_t i8mm_q6_w1(const uint8_t *q, uint8x16_t qh, uint8x16_t m30) {
    return vreinterpretq_s8_u8(vsraq_n_u8(vandq_u8(qh, m30), vld1q_u8(q), 4));
}

/* Register-resident batched 4-row x 8-token Q6_K I8MM core (requires m == 8, 1 <= n_rg <= 16, nb > 0). */
AMPK_NEON_NOINLINE
static void i8mm_dot_q6_k_4r_core(const uint8_t *hdr, size_t h_stride, size_t h_row_stride,
                                  const uint8_t *qs, size_t q_stride, size_t q_row_stride, size_t n_rg,
                                  const uint8_t *const *a_ptrs, size_t nb, float *out) {
    const uint8x16_t m3f = vdupq_n_u8(0x3Fu), m30 = vdupq_n_u8(0x30u);
    const int32x4_t z = vdupq_n_s32(0);
    const float32x4_t zf = vdupq_n_f32(0.0f);
    int8_t ap[16][128];
    int32_t b32[16][8];
    float da[8], eo_o[16u * 32u];
    for (size_t s = 0u; s < nb; s++) {
        i8mm_pack_a8_256_8t(a_ptrs, s * AMPK_A8_256_BYTES, NULL, ap, da, b32);
        const uint8_t *h0 = hdr + s * h_stride, *q0 = qs + s * q_stride;
        for (size_t rg = 0u; rg < n_rg; rg++) {
            const uint8_t *h1 = h0 + h_row_stride, *h2 = h1 + h_row_stride, *h3 = h2 + h_row_stride;
            const uint8_t *q1 = q0 + q_row_stride, *q2 = q1 + q_row_stride, *q3 = q2 + q_row_stride;
            if (rg + 1u < n_rg) i8mm_pf_qk_rg(q3, q_row_stride, 128u, h3, h_row_stride);
            int32x4_t vss[8] = {z, z, z, z, z, z, z, z};
            AMPK_NEON_NOUNROLL for (unsigned half = 0u; half < 2u; half++) {
                uint8x16_t ta, tb;
                i8mm_tr_4x8_u8(vld1_u8(h0 + half * 8u), vld1_u8(h1 + half * 8u),
                               vld1_u8(h2 + half * 8u), vld1_u8(h3 + half * 8u), &ta, &tb);
                int8x16_t sc_a = i8mm_q6k_pack_sc(ta), sc_b = i8mm_q6k_pack_sc(tb);
                AMPK_NEON_NOUNROLL for (unsigned is = 0u; is < 2u; is++) {
                    unsigned ql_base = half * 64u + is * 16u, qh_off = 128u + half * 32u + is * 16u;
                    unsigned sl_base = half * 8u + is;
                    uint8x16_t qh0 = vld1q_u8(q0 + qh_off), qh1 = vld1q_u8(q1 + qh_off);
                    uint8x16_t qh2 = vld1q_u8(q2 + qh_off), qh3 = vld1q_u8(q3 + qh_off);
                    AMPK_NEON_NOUNROLL for (unsigned j = 0u; j < 4u; j++) {
                        unsigned p2 = j >> 1, ab = j & 1u, qo = ql_base + p2 * 32u;
                        unsigned sl = sl_base + p2 * 2u + ab * 4u;
                        int8x16_t w0, w1, w2, w3;
                        int32x4_t vsc;
                        if (ab == 0u) {
                            w0 = i8mm_q6_w0(q0 + qo, qh0, m3f); w1 = i8mm_q6_w0(q1 + qo, qh1, m3f);
                            w2 = i8mm_q6_w0(q2 + qo, qh2, m3f); w3 = i8mm_q6_w0(q3 + qo, qh3, m3f);
                            vsc = vmovl_s16(vget_low_s16(vmovl_s8(vget_low_s8(sc_a))));
                            sc_a = vextq_s8(sc_a, sc_a, 4);
                        } else {
                            w0 = i8mm_q6_w1(q0 + qo, qh0, m30); w1 = i8mm_q6_w1(q1 + qo, qh1, m30);
                            w2 = i8mm_q6_w1(q2 + qo, qh2, m30); w3 = i8mm_q6_w1(q3 + qo, qh3, m30);
                            vsc = vmovl_s16(vget_low_s16(vmovl_s8(vget_low_s8(sc_b))));
                            sc_b = vextq_s8(sc_b, sc_b, 4);
                            qh0 = vshrq_n_u8(qh0, 2); qh1 = vshrq_n_u8(qh1, 2);
                            qh2 = vshrq_n_u8(qh2, 2); qh3 = vshrq_n_u8(qh3, 2);
                        }
                        i8mm_4x8_pk_mla_sub(vss, w0, w1, w2, w3, ap[sl], vsc, b32[sl], z);
                    }
                }
            }
            float32x4_t vdw = ampk_neon_f16x4_ptrs(h0 + 16u, h1 + 16u, h2 + 16u, h3 + 16u);
            float32x4_t vda0 = vld1q_f32(da), vda1 = vld1q_f32(da + 4u);
            float *base = (s & 1u) ? (eo_o + rg * 32u) : (out + rg * 32u);
            int first = (s < 2u);
            AMPK_NEON_NOUNROLL for (unsigned tk = 0u; tk < 8u; tk++) {
                float32x4_t vt = vmulq_f32(vcvtq_f32_s32(vss[tk]), vmulq_laneq_f32(vdw, vda0, 0));
                vda0 = vextq_f32(vda0, vda1, 1); vda1 = vextq_f32(vda1, vda1, 1);
                i8mm_qk_acc_parity(base, tk, first, zf, vt);
            }
            if (rg + 1u < n_rg) { h0 = h3 + h_row_stride; q0 = q3 + q_row_stride; }
        }
    }
    if (nb > 1u) i8mm_qk_eo_store(eo_o, n_rg, out);
}

AMPK_NEON_COLD AMPK_NEON_INLINE void i8mm_qk_4r_dispatch(int is_q6, const uint8_t *hdr, size_t h_stride,
    size_t h_row_stride, const uint8_t *qs, size_t q_stride, size_t q_row_stride, size_t n_rg,
    const uint8_t *const *a_ptrs, size_t m, size_t nb, float *out) {
    if (n_rg == 0u || m == 0u) return;
    if (nb == 0u) { ampk_neon_zero_f32(out, n_rg * m * 4u); return; }
    if (m == 8u && n_rg <= 16u) {
        if (is_q6) i8mm_dot_q6_k_4r_core(hdr, h_stride, h_row_stride, qs, q_stride, q_row_stride, n_rg, a_ptrs, nb, out);
        else       i8mm_dot_q4_k_4r_core(hdr, h_stride, h_row_stride, qs, q_stride, q_row_stride, n_rg, a_ptrs, nb, out);
        return;
    }
    if (is_q6) ampk_dot_q6_k_4r_a8_256_dotprod(hdr, h_stride, h_row_stride, qs, q_stride, q_row_stride, n_rg, a_ptrs, m, nb, out);
    else       ampk_dot_q4_k_4r_a8_256_dotprod(hdr, h_stride, h_row_stride, qs, q_stride, q_row_stride, n_rg, a_ptrs, m, nb, out);
}

AMPK_NEON_COLD void ampk_dot_q4_k_4r_a8_256_i8mm(const uint8_t *hdr, size_t hs, size_t hrs, const uint8_t *qs,
    size_t qst, size_t qrs, size_t n_rg, const uint8_t *const *a, size_t m, size_t nb, float *out) {
    i8mm_qk_4r_dispatch(0, hdr, hs, hrs, qs, qst, qrs, n_rg, a, m, nb, out);
}

AMPK_NEON_COLD void ampk_dot_q6_k_4r_a8_256_i8mm(const uint8_t *hdr, size_t hs, size_t hrs, const uint8_t *qs,
    size_t qst, size_t qrs, size_t n_rg, const uint8_t *const *a, size_t m, size_t nb, float *out) {
    i8mm_qk_4r_dispatch(1, hdr, hs, hrs, qs, qst, qrs, n_rg, a, m, nb, out);
}

const ampk_tier ampk_tier_i8mm = {
    "i8mm", ampk_quant_a8_32_neon, ampk_quant_a8_256_neon,
    ampk_dot_q8_0_a8_32_dotprod, ampk_dot_q8_0_4r_a8_32_dotprod, ampk_dot_q4_0_a8_32_dotprod,
    ampk_dot_q8_0_l1_a8_32_dotprod, ampk_dot_q8_0_l1_mt_a8_32_dotprod,
    ampk_dot_q4_0_l1_a8_32_dotprod, ampk_dot_q4_0_l1_mt_a8_32_dotprod,
    ampk_dot_q8_0_l2_a8_32_i8mm, ampk_dot_q8_0_l2_rg_a8_32_i8mm, ampk_dot_q4_0_l2_a8_32_i8mm,
    ampk_dot_q4_k_a8_256_dotprod, ampk_dot_q4_k_l3_a8_256_dotprod, ampk_dot_q4_k_mt_a8_256_dotprod,
    ampk_dot_q6_k_a8_256_dotprod, ampk_dot_q6_k_l3_a8_256_dotprod, ampk_dot_q6_k_mt_a8_256_dotprod,
    ampk_dot_q4_k_4r_a8_256_i8mm, ampk_dot_q6_k_4r_a8_256_i8mm, ampk_dot_f32_neon,
};
#else
typedef int ampk_tier_i8mm_absent;
#endif
