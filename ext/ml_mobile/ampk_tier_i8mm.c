/* AMPK I8MM tier: ARMv8.2-A register-resident packed-A smmla GEMM (8x8 & 8x4 Q8_0 across up to 8 row-groups,
 * 4x8 Q4_K & Q6_K across up to 16 row-groups) + zero-waste sdot 8x1 Q8_0 decode (docs/ALIEN-ML-MOBILE-DESIGN.md,
 * Sections 4.3, 7.1, 8.1 and 8.2). Built with -march=armv8.2-a+dotprod+i8mm; dispatch selects it only
 * when the CPU reports BOTH DotProd and I8MM. */
#include "ampk_kernels.h"

#if defined(__aarch64__)
#if !defined(__ARM_FEATURE_DOTPROD) || !defined(__ARM_FEATURE_MATMUL_INT8)
#error "ampk_tier_i8mm.c needs -march=armv8.2-a+dotprod+i8mm"
#endif

#define AMPK_NEON_HELPERS_ONLY 1
#include "ampk_neon_impl.h"

/* Zip two 16-byte signed vectors into two 2x8 I8MM matrices: lo=[a[0..7],b[0..7]], hi=[a[8..15],b[8..15]]. */
AMPK_NEON_INLINE void i8mm_zip_2x8(int8x16_t a, int8x16_t b, int8x16_t *lo, int8x16_t *hi) {
    int64x2_t a64 = vreinterpretq_s64_s8(a), b64 = vreinterpretq_s64_s8(b);
    *lo = vreinterpretq_s8_s64(vzip1q_s64(a64, b64));
    *hi = vreinterpretq_s8_s64(vzip2q_s64(a64, b64));
}

/* Transpose 4 rows of 8 bytes (r0..r3) into 8 columns of 4 bytes packed across (lo, hi). */
AMPK_NEON_INLINE void i8mm_tr_4x8_u8(uint8x8_t r0, uint8x8_t r1, uint8x8_t r2, uint8x8_t r3,
                                     uint8x16_t *lo, uint8x16_t *hi) {
    uint8x8_t z01a = vzip1_u8(r0, r1), z01b = vzip2_u8(r0, r1);
    uint8x8_t z23a = vzip1_u8(r2, r3), z23b = vzip2_u8(r2, r3);
    *lo = vreinterpretq_u8_u16(vcombine_u16(
        vzip1_u16(vreinterpret_u16_u8(z01a), vreinterpret_u16_u8(z23a)),
        vzip2_u16(vreinterpret_u16_u8(z01a), vreinterpret_u16_u8(z23a))));
    *hi = vreinterpretq_u8_u16(vcombine_u16(
        vzip1_u16(vreinterpret_u16_u8(z01b), vreinterpret_u16_u8(z23b)),
        vzip2_u16(vreinterpret_u16_u8(z01b), vreinterpret_u16_u8(z23b))));
}

/* Pack m (4 or 8) tokens' K_TILE <= 16 blocks into flat contiguous 2x8 I8MM slices ap[16*256] + da[16*8]. */
AMPK_NEON_NOINLINE
static void i8mm_q8_rg_pack_a(const uint8_t *const *a_ptrs, size_t m, size_t b0, size_t kb,
                              int8_t *ap, float *da) {
    size_t ao = b0 * AMPK_A8_32_BYTES;
    unsigned n_h = (unsigned)(m >> 2);
    AMPK_NEON_NOUNROLL
    for (unsigned h = 0u; h < n_h; h++) {
        const uint8_t *x0 = a_ptrs[h * 4u + 0u] + ao, *x1 = a_ptrs[h * 4u + 1u] + ao;
        const uint8_t *x2 = a_ptrs[h * 4u + 2u] + ao, *x3 = a_ptrs[h * 4u + 3u] + ao;
        size_t ap_o = (size_t)h * 32u, da_o = (size_t)h * 4u;
        AMPK_NEON_NOUNROLL
        for (size_t b = 0u; b < kb; b++) {
            int8_t *ap_b = ap + b * 256u + ap_o;
            vst1q_f32(da + b * 8u + da_o, ampk_neon_f16x4_ptrs(x0, x1, x2, x3));
            AMPK_NEON_UNROLL_FULL
            for (unsigned qh = 0u; qh < 2u; qh++) {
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

/* Single contiguous pass over kb blocks for one 4-row half of m=4 or m=8 Layout-2 Q8_0 (parity-split, 0 spills).
 * Always-inlined with compile-time constant m_tok (4 or 8) so r[0..m_tok-1] stays 100% register-resident. */
AMPK_NEON_INLINE void i8mm_q8_rg_half(unsigned m_tok, const uint8_t *wqb, const uint8_t *wsb,
                                      unsigned half, size_t kb, int is_first, int is_last,
                                      const int8_t *ap, const float *da, float *dh, float acc_h[8][4]) {
    float32x4_t zf = vdupq_n_f32(0.0f);
    const uint8_t *wh = wqb + half * 32u, *sh = wsb + half * 8u;
    AMPK_NEON_NOUNROLL
    for (unsigned par = 0u; par < 2u; par++) {
        float32x4_t r[8];
        AMPK_NEON_UNROLL_FULL
        for (unsigned k = 0u; k < m_tok; k++) {
            r[k] = is_first ? zf : (par == 0u ? vld1q_f32(dh + k * 8u) : vld1q_f32(acc_h[k]));
        }
        AMPK_NEON_NOUNROLL
        for (size_t b = par; b < kb; b += 2u) {
            if (m_tok == 8u && half == 0u && b + 2u < kb) {
                const uint8_t *pf = wqb + (b + 2u) * 256u;
                __builtin_prefetch(pf + 0u, 0, 0);
                __builtin_prefetch(pf + 128u, 0, 0);
                __builtin_prefetch(wsb + (b + 2u) * 16u, 0, 0);
            }
            int32x4_t z = vdupq_n_s32(0), a0[4] = {z, z, z, z}, a1[4] = {z, z, z, z};
            const uint8_t *wb = wh + b * 256u;
            const int8_t *ap_b = ap + b * 256u;
            for (unsigned c = 0u; c < 4u; c++) {
                const int8_t *wc = (const int8_t *)(wb + c * 64u), *ac = ap_b + c * 64u;
                int8x16_t w0 = vld1q_s8(wc), w1 = vld1q_s8(wc + 16u);
                AMPK_NEON_UNROLL_FULL
                for (unsigned p = 0u; p < (m_tok >> 1); p++) {
                    int8x16_t av = vld1q_s8(ac + p * 16u);
                    a0[p] = vmmlaq_s32(a0[p], w0, av);
                    a1[p] = vmmlaq_s32(a1[p], w1, av);
                }
            }
            float32x4_t dw = ampk_neon_f16x4_to_f32x4(sh + b * 16u);
            const float *da_b = da + b * 8u;
            AMPK_NEON_UNROLL_FULL
            for (unsigned g = 0u; g < (m_tok >> 2); g++) {
                float32x4_t vda = vld1q_f32(da_b + g * 4u);
                unsigned p0 = g * 2u, p1 = p0 + 1u, k0 = g * 4u;
                r[k0 + 0u] = vaddq_f32(r[k0 + 0u], vmulq_f32(vcvtq_f32_s32(vuzp1q_s32(a0[p0], a1[p0])),
                                                             vmulq_laneq_f32(dw, vda, 0)));
                r[k0 + 1u] = vaddq_f32(r[k0 + 1u], vmulq_f32(vcvtq_f32_s32(vuzp2q_s32(a0[p0], a1[p0])),
                                                             vmulq_laneq_f32(dw, vda, 1)));
                r[k0 + 2u] = vaddq_f32(r[k0 + 2u], vmulq_f32(vcvtq_f32_s32(vuzp1q_s32(a0[p1], a1[p1])),
                                                             vmulq_laneq_f32(dw, vda, 2)));
                r[k0 + 3u] = vaddq_f32(r[k0 + 3u], vmulq_f32(vcvtq_f32_s32(vuzp2q_s32(a0[p1], a1[p1])),
                                                             vmulq_laneq_f32(dw, vda, 3)));
            }
        }
        AMPK_NEON_UNROLL_FULL
        for (unsigned k = 0u; k < m_tok; k++) {
            if (par == 0u) vst1q_f32(dh + k * 8u, r[k]);
            else if (is_last) vst1q_f32(dh + k * 8u, vaddq_f32(vld1q_f32(dh + k * 8u), r[k]));
            else vst1q_f32(acc_h[k], r[k]);
        }
    }
}

/* Static register-resident single-sweep Layout-2 Q8_0 core (requires m in {4, 8}, 1 <= n_rg <= 8, nb > 0). */
AMPK_NEON_NOINLINE
static void i8mm_dot_q8_0_l2_rg_core(const uint8_t *wq, const uint8_t *ws,
                                     size_t q_rg_bytes, size_t s_rg_bytes, size_t n_rg,
                                     const uint8_t *const *a_ptrs, size_t m, size_t nb, float *out) {
    int8_t ap[16u * 256u];
    float da[16u * 8u];
    float acc_o[8][2][8][4];
    for (size_t b0 = 0u; b0 < nb; b0 += 16u) {
        size_t kb = (nb - b0 < 16u) ? (nb - b0) : 16u;
        int is_first = (b0 == 0u), is_last = (b0 + kb == nb);
        i8mm_q8_rg_pack_a(a_ptrs, m, b0, kb, ap, da);
        const uint8_t *wqb = wq + b0 * 256u, *wsb = ws + b0 * 16u;
        for (size_t rg = 0u; rg < n_rg; rg++) {
            float *dst = out + rg * (m * 8u);
            if (rg + 1u < n_rg) {
                __builtin_prefetch(wqb + q_rg_bytes, 0, 0);
                __builtin_prefetch(wsb + s_rg_bytes, 0, 0);
            }
            AMPK_NEON_NOUNROLL
            for (unsigned half = 0u; half < 2u; half++) {
                if (m == 8u) {
                    i8mm_q8_rg_half(8u, wqb, wsb, half, kb, is_first, is_last, ap, da,
                                    dst + half * 4u, acc_o[rg][half]);
                } else {
                    i8mm_q8_rg_half(4u, wqb, wsb, half, kb, is_first, is_last, ap, da,
                                    dst + half * 4u, acc_o[rg][half]);
                }
            }
            if (rg + 1u < n_rg) { wqb += q_rg_bytes; wsb += s_rg_bytes; }
        }
    }
}

AMPK_NEON_COLD_NOINLINE
static void i8mm_dot_q8_0_l2_single(const uint8_t *wq, const uint8_t *ws, const uint8_t *const *a_ptrs,
                                    size_t m, size_t nb, float *out) {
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

AMPK_NEON_COLD
void ampk_dot_q8_0_l2_rg_a8_32_i8mm(const uint8_t *wq, const uint8_t *ws,
                                    size_t q_rg_bytes, size_t s_rg_bytes, size_t n_rg,
                                    const uint8_t *const *a_ptrs, size_t m, size_t nb, float *out) {
    if (n_rg == 0u || m == 0u) return;
    if (nb == 0u) { ampk_neon_zero_f32(out, n_rg * m * 8u); return; }
    if (m == 8u || m == 4u) {
        size_t rg_floats = m * 8u;
        for (size_t rg0 = 0u; rg0 < n_rg; rg0 += 8u) {
            size_t chunk = (n_rg - rg0 < 8u) ? (n_rg - rg0) : 8u;
            i8mm_dot_q8_0_l2_rg_core(wq + rg0 * q_rg_bytes, ws + rg0 * s_rg_bytes,
                                     q_rg_bytes, s_rg_bytes, chunk, a_ptrs, m, nb, out + rg0 * rg_floats);
        }
        return;
    }
    for (size_t rg = 0u; rg < n_rg; rg++) {
        i8mm_dot_q8_0_l2_single(wq + rg * q_rg_bytes, ws + rg * s_rg_bytes, a_ptrs, m, nb, out + rg * m * 8u);
    }
}

AMPK_NEON_COLD
void ampk_dot_q8_0_l2_a8_32_i8mm(const uint8_t *wq, const uint8_t *ws, const uint8_t *const *a_ptrs,
                                 size_t m, size_t nb, float *out) {
    i8mm_dot_q8_0_l2_single(wq, ws, a_ptrs, m, nb, out);
}

AMPK_NEON_COLD
void ampk_dot_q4_0_l2_a8_32_i8mm(const uint8_t *wq, const uint8_t *ws, const uint8_t *const *a_ptrs,
                                 size_t m, size_t nb, float *out) {
    if (m == 0u) return;
    if (nb == 0u) { ampk_dot_q4_0_l2_a8_32_dotprod(wq, ws, a_ptrs, m, 0u, out); return; }
    size_t t0 = 0u;
    const uint8x16_t hi_mask = vdupq_n_u8(0xF0u);
    for (; t0 + 2u <= m; t0 += 2u) {
        const uint8_t *a0 = a_ptrs[t0], *a1 = a_ptrs[t0 + 1u];
        float *dst = out + t0 * 8u;
        AMPK_NEON_NOUNROLL
        for (unsigned h = 0u; h < 2u; h++) {
            float32x4_t zf = vdupq_n_f32(0.0f), e0 = zf, e1 = zf, o0 = zf, o1 = zf;
            AMPK_NEON_NOUNROLL
            for (size_t b = 0u; b < nb; b++) {
                const uint8_t *wb = wq + b * 128u + h * 32u;
                size_t ao = b * AMPK_A8_32_BYTES;
                int8x16_t al0, al1, ah0, ah1;
                i8mm_zip_2x8(ampk_neon_ld_s8(a0 + ao + 4u),  ampk_neon_ld_s8(a1 + ao + 4u),  &al0, &al1);
                i8mm_zip_2x8(ampk_neon_ld_s8(a0 + ao + 20u), ampk_neon_ld_s8(a1 + ao + 20u), &ah0, &ah1);
                int32x4_t z = vdupq_n_s32(0), s0 = z, s1 = z;
                AMPK_NEON_NOUNROLL
                for (unsigned c = 0u; c < 2u; c++) {
                    int8x16_t al = (c == 0u) ? al0 : al1, ah = (c == 0u) ? ah0 : ah1;
                    uint8x16_t p0 = vld1q_u8(wb + c * 64u), p1 = vld1q_u8(wb + c * 64u + 16u);
                    s0 = vmmlaq_s32(vmmlaq_s32(s0, vreinterpretq_s8_u8(vshlq_n_u8(p0, 4)), al),
                                    vreinterpretq_s8_u8(vandq_u8(p0, hi_mask)), ah);
                    s1 = vmmlaq_s32(vmmlaq_s32(s1, vreinterpretq_s8_u8(vshlq_n_u8(p1, 4)), al),
                                    vreinterpretq_s8_u8(vandq_u8(p1, hi_mask)), ah);
                }
                float32x4_t dw = ampk_neon_f16x4_to_f32x4(ws + b * 16u + h * 8u);
                float da0 = ampk_neon_f16_to_f32(ampk_load_u16(a0 + ao));
                float da1 = ampk_neon_f16_to_f32(ampk_load_u16(a1 + ao));
                float32x4_t t0v = vmulq_f32(vcvtq_f32_s32(vshrq_n_s32(vuzp1q_s32(s0, s1), 4)), vmulq_n_f32(dw, da0));
                float32x4_t t1v = vmulq_f32(vcvtq_f32_s32(vshrq_n_s32(vuzp2q_s32(s0, s1), 4)), vmulq_n_f32(dw, da1));
                if (b & 1u) { o0 = vaddq_f32(o0, t0v); o1 = vaddq_f32(o1, t1v); }
                else        { e0 = vaddq_f32(e0, t0v); e1 = vaddq_f32(e1, t1v); }
            }
            vst1q_f32(dst + h * 4u,      vaddq_f32(e0, o0));
            vst1q_f32(dst + h * 4u + 8u, vaddq_f32(e1, o1));
        }
    }
    if (t0 < m) ampk_dot_q4_0_l2_a8_32_dotprod(wq, ws, a_ptrs + t0, m - t0, nb, out + t0 * 8u);
}

/* Register-only 64-bit unpack of Q4_K 8 scales or 8 mins (split to avoid spilling mins across smmla loop). */
AMPK_NEON_INLINE uint64_t i8mm_q4k_unpack_sc(const uint8_t *sc12) {
    uint32_t u0 = ampk_load_u32(sc12), u2 = ampk_load_u32(sc12 + 8u);
    return (uint64_t)(u0 & 0x3F3F3F3Fu) | ((uint64_t)((u2 & 0x0F0F0F0Fu) | ((u0 >> 2) & 0x30303030u)) << 32);
}

AMPK_NEON_INLINE uint64_t i8mm_q4k_unpack_mn(const uint8_t *sc12) {
    uint32_t u1 = ampk_load_u32(sc12 + 4u), u2 = ampk_load_u32(sc12 + 8u);
    return (uint64_t)(u1 & 0x3F3F3F3Fu) | ((uint64_t)(((u2 >> 4) & 0x0F0F0F0Fu) | ((u1 >> 2) & 0x30303030u)) << 32);
}

/* Pack 8 tokens' one A8_256 superblock at byte offset ao into ap[16][128] + da[8] + optional bs / b32. */
AMPK_NEON_NOINLINE
static void i8mm_pack_a8_256_8t(const uint8_t *const a_ptrs[8], size_t ao, int16_t *bs_out,
                                int8_t ap[16][128], float da[8], int32_t b32[16][8]) {
    AMPK_NEON_NOUNROLL
    for (unsigned tk = 0u; tk < 8u; tk++) {
        const uint8_t *ab = a_ptrs[tk] + ao;
        da[tk] = ampk_bits_f32(ampk_load_u32(ab));
        if (bs_out) vst1q_s16(bs_out + tk * 8u, vreinterpretq_s16_u8(vld1q_u8(ab + 4u)));
    }
    AMPK_NEON_NOUNROLL
    for (unsigned h = 0u; h < 2u; h++) {
        const uint8_t *p0 = a_ptrs[h * 4u + 0u] + ao + 20u, *p1 = a_ptrs[h * 4u + 1u] + ao + 20u;
        const uint8_t *p2 = a_ptrs[h * 4u + 2u] + ao + 20u, *p3 = a_ptrs[h * 4u + 3u] + ao + 20u;
        unsigned ap_o = h * 64u, b_o = h * 4u;
        AMPK_NEON_NOUNROLL
        for (unsigned sl = 0u; sl < 16u; sl++) {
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

/* Extract low (hi_nib=0) or high (hi_nib=1) 4-bit nibbles as unsigned-in-s8 [0, 15] for smmla. */
AMPK_NEON_INLINE int8x16_t i8mm_nib4(int8x16_t v, int hi_nib, uint8x16_t low_mask) {
    uint8x16_t u = vreinterpretq_u8_s8(v);
    return vreinterpretq_s8_u8(hi_nib ? vshrq_n_u8(u, 4) : vandq_u8(u, low_mask));
}

/* Streaming 32-byte (2x16B) 4-row x 8-token packed-A Q4_K smmla + scale-MLA (32 smmla, 4 uzp/mla pairs). */
AMPK_NEON_INLINE void i8mm_4x8_zpk32_mla(int32x4_t vss[8],
                                         int8x16_t z01a, int8x16_t z01b, int8x16_t z23a, int8x16_t z23b,
                                         int8x16_t z01c, int8x16_t z01d, int8x16_t z23c, int8x16_t z23d,
                                         int hi_nib, uint8x16_t low_mask,
                                         const int8_t *p0, const int8_t *p1, int32x4_t vsc, int32x4_t z) {
    int8x16_t w01a = i8mm_nib4(z01a, hi_nib, low_mask), w01b = i8mm_nib4(z01b, hi_nib, low_mask);
    int8x16_t w23a = i8mm_nib4(z23a, hi_nib, low_mask), w23b = i8mm_nib4(z23b, hi_nib, low_mask);
    int32x4_t m01[4], m23[4];
    AMPK_NEON_UNROLL_FULL
    for (unsigned g = 0u; g < 4u; g++) {
        int8x16_t a0 = vld1q_s8(p0 + g * 32u), a1 = vld1q_s8(p0 + g * 32u + 16u);
        m01[g] = vmmlaq_s32(vmmlaq_s32(z, w01a, a0), w01b, a1);
        m23[g] = vmmlaq_s32(vmmlaq_s32(z, w23a, a0), w23b, a1);
    }
    w01a = i8mm_nib4(z01c, hi_nib, low_mask); w01b = i8mm_nib4(z01d, hi_nib, low_mask);
    w23a = i8mm_nib4(z23c, hi_nib, low_mask); w23b = i8mm_nib4(z23d, hi_nib, low_mask);
    AMPK_NEON_UNROLL_FULL
    for (unsigned g = 0u; g < 4u; g++) {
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
    i8mm_zip_2x8(w0, w1, &w01a, &w01b);
    i8mm_zip_2x8(w2, w3, &w23a, &w23b);
    AMPK_NEON_UNROLL_FULL
    for (unsigned h = 0u; h < 2u; h++) {
        int32x4_t bv = vld1q_s32(b32 + h * 4u);
        const int8_t *ph = p + h * 64u;
        int8x16_t a0 = vld1q_s8(ph + 0u), a1 = vld1q_s8(ph + 16u);
        int32x4_t m01 = vmmlaq_s32(vmmlaq_s32(z, w01a, a0), w01b, a1);
        int32x4_t m23 = vmmlaq_s32(vmmlaq_s32(z, w23a, a0), w23b, a1);
        vss[h * 4u + 0u] = vmlaq_s32(vss[h * 4u + 0u], vsubq_s32(vuzp1q_s32(m01, m23), vdupq_laneq_s32(bv, 0)), vsc);
        vss[h * 4u + 1u] = vmlaq_s32(vss[h * 4u + 1u], vsubq_s32(vuzp2q_s32(m01, m23), vdupq_laneq_s32(bv, 1)), vsc);
        a0 = vld1q_s8(ph + 32u); a1 = vld1q_s8(ph + 48u);
        m01 = vmmlaq_s32(vmmlaq_s32(z, w01a, a0), w01b, a1);
        m23 = vmmlaq_s32(vmmlaq_s32(z, w23a, a0), w23b, a1);
        vss[h * 4u + 2u] = vmlaq_s32(vss[h * 4u + 2u], vsubq_s32(vuzp1q_s32(m01, m23), vdupq_laneq_s32(bv, 2)), vsc);
        vss[h * 4u + 3u] = vmlaq_s32(vss[h * 4u + 3u], vsubq_s32(vuzp2q_s32(m01, m23), vdupq_laneq_s32(bv, 3)), vsc);
    }
}

/* Fold one superblock's 4-row float term into even (out_rg) or odd (eo_o_rg) parity accumulator (+0.0f on s<2). */
AMPK_NEON_INLINE void i8mm_qk_acc_parity(float *base, unsigned tk, int first, float32x4_t zf, float32x4_t vt) {
    float *dt = base + tk * 4u;
    /* Add +0.0f on s < 2 so vt == -0.0f normalizes to +0.0f, matching scalar/DotProd bit-for-bit. */
    vst1q_f32(dt, vaddq_f32(first ? zf : vld1q_f32(dt), vt));
}

/* Prefetch next 4-row group's quants and headers for batched Q4_K / Q6_K I8MM cores. */
AMPK_NEON_INLINE void i8mm_pf_qk_rg(const uint8_t *q3, size_t q_row_stride, size_t q_off2,
                                    const uint8_t *h3, size_t h_row_stride) {
    ampk_neon_pf4(q3 + q_row_stride, q_row_stride, q_off2);
    ampk_neon_pf4(h3 + h_row_stride, h_row_stride, 0u);
}

/* Compute all 8 tokens' 4-row Q4_K float32x4 terms via transposed mn columns + lane smlal (zero addp!). */
AMPK_NEON_NOINLINE
static void i8mm_q4k_term(uint8x16_t mn_01, uint8x16_t mn_23,
                          float32x4_t vdw, float32x4_t vdm, const int32x4_t vss[8],
                          const int16_t *bs, const float *da, float *out_rg, float *eo_o_rg, size_t s) {
    uint16x8_t m01 = vmovl_u8(vget_low_u8(mn_01)), m23 = vmovl_u8(vget_high_u8(mn_01));
    uint16x8_t m45 = vmovl_u8(vget_low_u8(mn_23)), m67 = vmovl_u8(vget_high_u8(mn_23));
    int16x4_t c0 = vreinterpret_s16_u16(vget_low_u16(m01)), c1 = vreinterpret_s16_u16(vget_high_u16(m01));
    int16x4_t c2 = vreinterpret_s16_u16(vget_low_u16(m23)), c3 = vreinterpret_s16_u16(vget_high_u16(m23));
    int16x4_t c4 = vreinterpret_s16_u16(vget_low_u16(m45)), c5 = vreinterpret_s16_u16(vget_high_u16(m45));
    int16x4_t c6 = vreinterpret_s16_u16(vget_low_u16(m67)), c7 = vreinterpret_s16_u16(vget_high_u16(m67));
    float *base = (s & 1u) ? eo_o_rg : out_rg;
    float32x4_t zf = vdupq_n_f32(0.0f), vda0 = vld1q_f32(da), vda1 = vld1q_f32(da + 4u);
    int first = (s < 2u);
    for (unsigned tk = 0u; tk < 8u; tk++) {
        int16x8_t b = vld1q_s16(bs + tk * 8u);
        int16x4_t bl = vget_low_s16(b), bh = vget_high_s16(b);
        int32x4_t vsm = vmlal_lane_s16(vmlal_lane_s16(vmlal_lane_s16(vmull_lane_s16(c0, bl, 0),
                                                                     c1, bl, 1), c2, bl, 2), c3, bl, 3);
        vsm = vmlal_lane_s16(vmlal_lane_s16(vmlal_lane_s16(vmlal_lane_s16(vsm, c4, bh, 0),
                                                           c5, bh, 1), c6, bh, 2), c7, bh, 3);
        float32x4_t vt = vsubq_f32(vmulq_f32(vcvtq_f32_s32(vss[tk]), vmulq_laneq_f32(vdw, vda0, 0)),
                                   vmulq_f32(vcvtq_f32_s32(vsm), vmulq_laneq_f32(vdm, vda0, 0)));
        vda0 = vextq_f32(vda0, vda1, 1);
        vda1 = vextq_f32(vda1, vda1, 1);
        i8mm_qk_acc_parity(base, tk, first, zf, vt);
    }
}

/* Shared compact even+odd epilogue for batched Q4_K / Q6_K I8MM kernels (adds eo_o into out, 0-ULP). */
AMPK_NEON_COLD_NOINLINE
static void i8mm_qk_eo_store(const float *eo_o, size_t n_rg, float *out) {
    for (size_t rg = 0u; rg < n_rg; rg++) {
        float *dst = out + rg * 32u;
        const float *src = eo_o + rg * 32u;
        for (unsigned tk = 0u; tk < 8u; tk++) {
            vst1q_f32(dst + tk * 4u, vaddq_f32(vld1q_f32(dst + tk * 4u), vld1q_f32(src + tk * 4u)));
        }
    }
}

/* Register-resident batched 4-row x 8-token Q4_K I8MM core (requires m == 8, 1 <= n_rg <= 16, nb > 0). */
AMPK_NEON_NOINLINE
static void i8mm_dot_q4_k_4r_core(const uint8_t *hdr, size_t h_stride, size_t h_row_stride,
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
            uint8x16_t sc_01, sc_23;
            i8mm_tr_4x8_u8(vcreate_u8(i8mm_q4k_unpack_sc(h0 + 4u)), vcreate_u8(i8mm_q4k_unpack_sc(h1 + 4u)),
                           vcreate_u8(i8mm_q4k_unpack_sc(h2 + 4u)), vcreate_u8(i8mm_q4k_unpack_sc(h3 + 4u)),
                           &sc_01, &sc_23);
            uint8_t sc_t[32];
            vst1q_u8(sc_t, sc_01);
            vst1q_u8(sc_t + 16u, sc_23);
            int32x4_t vss[8] = {z, z, z, z, z, z, z, z};
            AMPK_NEON_NOUNROLL
            for (unsigned p = 0u; p < 4u; p++) {
                unsigned qo = p * 32u, sl = p * 4u;
                int8x16_t z01a, z01b, z23a, z23b, z01c, z01d, z23c, z23d;
                i8mm_zip_2x8(ampk_neon_ld_s8(q0 + qo),       ampk_neon_ld_s8(q1 + qo),       &z01a, &z01b);
                i8mm_zip_2x8(ampk_neon_ld_s8(q2 + qo),       ampk_neon_ld_s8(q3 + qo),       &z23a, &z23b);
                i8mm_zip_2x8(ampk_neon_ld_s8(q0 + qo + 16u), ampk_neon_ld_s8(q1 + qo + 16u), &z01c, &z01d);
                i8mm_zip_2x8(ampk_neon_ld_s8(q2 + qo + 16u), ampk_neon_ld_s8(q3 + qo + 16u), &z23c, &z23d);
                uint8x8_t sc0_u8 = vreinterpret_u8_u32(vdup_n_u32(ampk_load_u32(sc_t + p * 8u)));
                int32x4_t vsc0 = vreinterpretq_s32_u32(vmovl_u16(vget_low_u16(vmovl_u8(sc0_u8))));
                i8mm_4x8_zpk32_mla(vss, z01a, z01b, z23a, z23b, z01c, z01d, z23c, z23d,
                                   0, low_mask, ap[sl], ap[sl + 1u], vsc0, z);
                uint8x8_t sc1_u8 = vreinterpret_u8_u32(vdup_n_u32(ampk_load_u32(sc_t + p * 8u + 4u)));
                int32x4_t vsc1 = vreinterpretq_s32_u32(vmovl_u16(vget_low_u16(vmovl_u8(sc1_u8))));
                i8mm_4x8_zpk32_mla(vss, z01a, z01b, z23a, z23b, z01c, z01d, z23c, z23d,
                                   1, low_mask, ap[sl + 2u], ap[sl + 3u], vsc1, z);
            }
            float32x4_t vdw, vdm;
            ampk_neon_q4k_load_dm(h0, h1, h2, h3, &vdw, &vdm);
            uint8x16_t mn_01, mn_23;
            i8mm_tr_4x8_u8(vcreate_u8(i8mm_q4k_unpack_mn(h0 + 4u)), vcreate_u8(i8mm_q4k_unpack_mn(h1 + 4u)),
                           vcreate_u8(i8mm_q4k_unpack_mn(h2 + 4u)), vcreate_u8(i8mm_q4k_unpack_mn(h3 + 4u)),
                           &mn_01, &mn_23);
            i8mm_q4k_term(mn_01, mn_23, vdw, vdm, vss, bs, da, out + rg * 32u, eo_o + rg * 32u, s);
            if (rg + 1u < n_rg) { h0 = h3 + h_row_stride; q0 = q3 + q_row_stride; }
        }
    }
    if (nb > 1u) i8mm_qk_eo_store(eo_o, n_rg, out);
}

/* Register-resident batched 4-row x 8-token Q6_K I8MM core (requires m == 8, 1 <= n_rg <= 16, nb > 0). */
AMPK_NEON_NOINLINE
static void i8mm_dot_q6_k_4r_core(const uint8_t *hdr, size_t h_stride, size_t h_row_stride,
                                  const uint8_t *qs, size_t q_stride, size_t q_row_stride, size_t n_rg,
                                  const uint8_t *const *a_ptrs, size_t nb, float *out) {
    const uint8x16_t m3f = vdupq_n_u8(0x3Fu), m30 = vdupq_n_u8(0x30u);
    const int32x4_t z = vdupq_n_s32(0);
    int8_t ap[16][128];
    int32_t b32[16][8];
    float da[8], eo_o[16u * 32u];
    float32x4_t zf = vdupq_n_f32(0.0f);
    for (size_t s = 0u; s < nb; s++) {
        i8mm_pack_a8_256_8t(a_ptrs, s * AMPK_A8_256_BYTES, NULL, ap, da, b32);
        const uint8_t *h0 = hdr + s * h_stride, *q0 = qs + s * q_stride;
        for (size_t rg = 0u; rg < n_rg; rg++) {
            const uint8_t *h1 = h0 + h_row_stride, *h2 = h1 + h_row_stride, *h3 = h2 + h_row_stride;
            const uint8_t *q1 = q0 + q_row_stride, *q2 = q1 + q_row_stride, *q3 = q2 + q_row_stride;
            if (rg + 1u < n_rg) i8mm_pf_qk_rg(q3, q_row_stride, 128u, h3, h_row_stride);
            int32x4_t vss[8] = {z, z, z, z, z, z, z, z};
            AMPK_NEON_NOUNROLL
            for (unsigned half = 0u; half < 2u; half++) {
                uint8x16_t ta, tb;
                i8mm_tr_4x8_u8(vld1_u8(h0 + half * 8u), vld1_u8(h1 + half * 8u),
                               vld1_u8(h2 + half * 8u), vld1_u8(h3 + half * 8u), &ta, &tb);
                int32x2_t t01 = vget_low_s32(vreinterpretq_s32_u8(ta)), t23 = vget_high_s32(vreinterpretq_s32_u8(ta));
                int32x2_t t45 = vget_low_s32(vreinterpretq_s32_u8(tb)), t67 = vget_high_s32(vreinterpretq_s32_u8(tb));
                int8x16_t sc_a = vreinterpretq_s8_s32(vcombine_s32(vzip1_s32(t01, t23), vzip2_s32(t01, t23)));
                int8x16_t sc_b = vreinterpretq_s8_s32(vcombine_s32(vzip1_s32(t45, t67), vzip2_s32(t45, t67)));
                AMPK_NEON_NOUNROLL
                for (unsigned is = 0u; is < 2u; is++) {
                    unsigned ql_base = half * 64u + is * 16u, qh_off = 128u + half * 32u + is * 16u;
                    unsigned sl_base = half * 8u + is;
                    uint8x16_t qh0 = vld1q_u8(q0 + qh_off), qh1 = vld1q_u8(q1 + qh_off);
                    uint8x16_t qh2 = vld1q_u8(q2 + qh_off), qh3 = vld1q_u8(q3 + qh_off);
                    AMPK_NEON_NOUNROLL
                    for (unsigned j = 0u; j < 4u; j++) {
                        unsigned p2 = j >> 1, ab = j & 1u;
                        unsigned ql_off = ql_base + p2 * 32u, sl = sl_base + p2 * 2u + ab * 4u;
                        int8x16_t w0, w1, w2, w3;
                        int32x4_t vsc;
                        if (ab == 0u) {
                            w0 = vreinterpretq_s8_u8(vandq_u8(vsliq_n_u8(vld1q_u8(q0 + ql_off), qh0, 4), m3f));
                            w1 = vreinterpretq_s8_u8(vandq_u8(vsliq_n_u8(vld1q_u8(q1 + ql_off), qh1, 4), m3f));
                            w2 = vreinterpretq_s8_u8(vandq_u8(vsliq_n_u8(vld1q_u8(q2 + ql_off), qh2, 4), m3f));
                            w3 = vreinterpretq_s8_u8(vandq_u8(vsliq_n_u8(vld1q_u8(q3 + ql_off), qh3, 4), m3f));
                            vsc = vmovl_s16(vget_low_s16(vmovl_s8(vget_low_s8(sc_a))));
                            sc_a = vextq_s8(sc_a, sc_a, 4);
                        } else {
                            w0 = vreinterpretq_s8_u8(vsraq_n_u8(vandq_u8(qh0, m30), vld1q_u8(q0 + ql_off), 4));
                            w1 = vreinterpretq_s8_u8(vsraq_n_u8(vandq_u8(qh1, m30), vld1q_u8(q1 + ql_off), 4));
                            w2 = vreinterpretq_s8_u8(vsraq_n_u8(vandq_u8(qh2, m30), vld1q_u8(q2 + ql_off), 4));
                            w3 = vreinterpretq_s8_u8(vsraq_n_u8(vandq_u8(qh3, m30), vld1q_u8(q3 + ql_off), 4));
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
            AMPK_NEON_NOUNROLL
            for (unsigned tk = 0u; tk < 8u; tk++) {
                float32x4_t vt = vmulq_f32(vcvtq_f32_s32(vss[tk]), vmulq_laneq_f32(vdw, vda0, 0));
                vda0 = vextq_f32(vda0, vda1, 1);
                vda1 = vextq_f32(vda1, vda1, 1);
                i8mm_qk_acc_parity(base, tk, first, zf, vt);
            }
            if (rg + 1u < n_rg) { h0 = h3 + h_row_stride; q0 = q3 + q_row_stride; }
        }
    }
    if (nb > 1u) i8mm_qk_eo_store(eo_o, n_rg, out);
}

/* Shared dispatch for batched 4-row Q4_K (is_q6=0) and Q6_K (is_q6=1) I8MM GEMM kernels (inline for tail calls). */
AMPK_NEON_COLD AMPK_NEON_INLINE void i8mm_qk_4r_dispatch(int is_q6, const uint8_t *hdr, size_t h_stride,
    size_t h_row_stride, const uint8_t *qs, size_t q_stride, size_t q_row_stride, size_t n_rg,
    const uint8_t *const *a_ptrs, size_t m, size_t nb, float *out) {
    if (n_rg == 0u || m == 0u) return;
    if (nb == 0u) { ampk_neon_zero_f32(out, n_rg * m * 4u); return; }
    if (m == 8u && n_rg <= 16u) {
        if (is_q6) i8mm_dot_q6_k_4r_core(hdr, h_stride, h_row_stride, qs, q_stride, q_row_stride,
                                         n_rg, a_ptrs, nb, out);
        else       i8mm_dot_q4_k_4r_core(hdr, h_stride, h_row_stride, qs, q_stride, q_row_stride,
                                         n_rg, a_ptrs, nb, out);
        return;
    }
    if (is_q6) ampk_dot_q6_k_4r_a8_256_dotprod(hdr, h_stride, h_row_stride, qs, q_stride, q_row_stride,
                                               n_rg, a_ptrs, m, nb, out);
    else       ampk_dot_q4_k_4r_a8_256_dotprod(hdr, h_stride, h_row_stride, qs, q_stride, q_row_stride,
                                               n_rg, a_ptrs, m, nb, out);
}

AMPK_NEON_COLD void ampk_dot_q4_k_4r_a8_256_i8mm(const uint8_t *hdr, size_t h_stride, size_t h_row_stride,
    const uint8_t *qs, size_t q_stride, size_t q_row_stride, size_t n_rg,
    const uint8_t *const *a_ptrs, size_t m, size_t nb, float *out) {
    i8mm_qk_4r_dispatch(0, hdr, h_stride, h_row_stride, qs, q_stride, q_row_stride, n_rg, a_ptrs, m, nb, out);
}

AMPK_NEON_COLD void ampk_dot_q6_k_4r_a8_256_i8mm(const uint8_t *hdr, size_t h_stride, size_t h_row_stride,
    const uint8_t *qs, size_t q_stride, size_t q_row_stride, size_t n_rg,
    const uint8_t *const *a_ptrs, size_t m, size_t nb, float *out) {
    i8mm_qk_4r_dispatch(1, hdr, h_stride, h_row_stride, qs, q_stride, q_row_stride, n_rg, a_ptrs, m, nb, out);
}

const ampk_tier ampk_tier_i8mm = {
    "i8mm",
    ampk_quant_a8_32_neon, ampk_quant_a8_256_neon,
    ampk_dot_q8_0_a8_32_dotprod, ampk_dot_q8_0_4r_a8_32_dotprod, ampk_dot_q4_0_a8_32_dotprod,
    ampk_dot_q8_0_l1_a8_32_dotprod, ampk_dot_q8_0_l1_mt_a8_32_dotprod,
    ampk_dot_q4_0_l1_a8_32_dotprod, ampk_dot_q4_0_l1_mt_a8_32_dotprod,
    ampk_dot_q8_0_l2_a8_32_i8mm, ampk_dot_q8_0_l2_rg_a8_32_i8mm, ampk_dot_q4_0_l2_a8_32_i8mm,
    ampk_dot_q4_k_a8_256_dotprod, ampk_dot_q4_k_l3_a8_256_dotprod, ampk_dot_q4_k_mt_a8_256_dotprod,
    ampk_dot_q6_k_a8_256_dotprod, ampk_dot_q6_k_l3_a8_256_dotprod, ampk_dot_q6_k_mt_a8_256_dotprod,
    ampk_dot_q4_k_4r_a8_256_i8mm, ampk_dot_q6_k_4r_a8_256_i8mm,
    ampk_dot_f32_neon,
};
#else
/* Other targets compile this unit to nothing. */
typedef int ampk_tier_i8mm_absent;
#endif
