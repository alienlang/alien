/* AMPK 0-ULP bit-exact F16xF32 and F32xF32 multi-token & GEMM tile helpers, included solely by
 * ext/ml_mobile/ampk_ops_text.c (Section 5.5 8-partial reduction order, zero FMA). */
#ifndef AMPK_TEXT_GEMM_H
#define AMPK_TEXT_GEMM_H

#if defined(__aarch64__)
/* Exact 8-partial pairwise reduction: ((p0+p1)+(p2+p3)) + ((p4+p5)+(p6+p7)) (Section 5.5). */
static inline float neon_reduce8(float32x4_t p03, float32x4_t p47) {
    float32x4_t a = vpaddq_f32(p03, p47), b = vpaddq_f32(a, a);
    return vgetq_lane_f32(b, 0) + vgetq_lane_f32(b, 1);
}
#elif defined(__wasm_simd128__)
/* Pairwise adjacent f32x4 add: [a0+a1, a2+a3, b0+b1, b2+b3]. */
static inline __attribute__((always_inline)) v128_t wasm_padd_f32x4(v128_t a, v128_t b) {
    return wasm_f32x4_add(wasm_i32x4_shuffle(a, b, 0, 2, 4, 6), wasm_i32x4_shuffle(a, b, 1, 3, 5, 7));
}

/* Exact 8-partial pairwise reduction (Section 5.5); outlined for post-loop f16_1x6_body_wasm. */
AMPK_COLD_OP
static float wasm_reduce8(v128_t p03, v128_t p47) {
    v128_t s0 = wasm_padd_f32x4(p03, p47);
    v128_t s1 = wasm_f32x4_add(s0, wasm_i32x4_shuffle(s0, s0, 1, 0, 3, 2));
    return wasm_f32x4_extract_lane(s1, 0) + wasm_f32x4_extract_lane(s1, 2);
}

/* Exact 4-way 8-partial pairwise reduction returning [red(a0,b0), red(a1,b1), red(a2,b2), red(a3,b3)]. */
AMPK_COLD_OP
static v128_t wasm_reduce8_x4(v128_t a0, v128_t b0, v128_t a1, v128_t b1,
                              v128_t a2, v128_t b2, v128_t a3, v128_t b3) {
    return wasm_f32x4_add(wasm_padd_f32x4(wasm_padd_f32x4(a0, a1), wasm_padd_f32x4(a2, a3)),
                          wasm_padd_f32x4(wasm_padd_f32x4(b0, b1), wasm_padd_f32x4(b2, b3)));
}
#endif

#if defined(AMPK_HAVE_V4)
/* Target-optimal F16x8 -> F32x4x2 widen shared by dot_mt_core, dot_f16_f32_4x1_neon, and attn_pv_f16_tile. */
static inline void v4_f16x8_ld(const uint8_t *p, ampk_v4f *v0, ampk_v4f *v1) {
#if defined(__aarch64__)
    float16x8_t h = vreinterpretq_f16_u8(vld1q_u8(p));
    *v0 = vcvt_f32_f16(vget_low_f16(h));
    *v1 = vcvt_high_f32_f16(h);
#elif defined(__wasm_simd128__)
    ampk_wasm_f16x8_to_f32x4x2_compact(p, v0, v1);
#else
    ampk_v4f_f16x8_arith(p, v0, v1);
#endif
}

/* Load 8 F16 or F32 weight elements at index e into two 4-wide vectors. */
static inline void v4_w8_ld(const uint8_t *w16, const float *w32, int is_f16, size_t e, ampk_v4f *w0, ampk_v4f *w1) {
    if (is_f16) v4_f16x8_ld(w16 + 2u * e, w0, w1);
    else { *w0 = ampk_v4f_ld(w32 + e); *w1 = ampk_v4f_ld(w32 + e + 4u); }
}
#endif

/* Single-token 0-ULP F32xF32 dot product dispatching to the active tier's baseline kernel. */
static inline float text_dot_f32_1(const float *w, const float *x, size_t n) {
#if defined(__aarch64__)
    return ampk_dot_f32_neon(w, x, n);
#elif defined(__wasm_simd128__)
    return ampk_dot_f32_wasm(w, x, n);
#else
    return ampk_dot_f32_scalar(w, x, n);
#endif
}

/* Shared 0-ULP multi-token dot product for F16 (is_f16=1) and F32 (is_f16=0) weights:
 * Wasm32 uses compact outlined stack-accum loop; x86-64 inlines 4-token register-resident SIMD
 * with compile-time constant is_f16; AArch64/scalar dispatch to 1-token kernels for cold tails. */
#if defined(__wasm_simd128__)
AMPK_COLD_OP static
#else
static inline
#endif
void dot_mt_core(const void *w, int is_f16, const float *const *x_ptrs, size_t m, size_t n, float *out) {
    const uint8_t *w16 = (const uint8_t *)w;
    const float *w32 = is_f16 ? NULL : (const float *)w;
    size_t t0 = 0;
#if defined(__wasm_simd128__) || defined(AMPK_X64_SIMD)
    for (; t0 + 2u <= m; t0 += 4u) {
        size_t mt = (m - t0 < 4u) ? (m - t0) : 4u, e = 0;
        float p[4][8];
        ampk_v4f z = ampk_v4f_splat(0.0f);
#if defined(__wasm_simd128__)
        for (size_t tk = 0u; tk < mt; tk++) { ampk_v4f_st(p[tk], z); ampk_v4f_st(p[tk] + 4, z); }
        for (; e + 8u <= n; e += 8u) {
            ampk_v4f w0, w1;
            v4_w8_ld(w16, w32, is_f16, e, &w0, &w1);
            AMPK_NO_UNROLL for (size_t tk = 0u; tk < mt; tk++) {
                const float *xt = x_ptrs[t0 + tk] + e;
                ampk_v4f_st(p[tk],     ampk_v4f_add(ampk_v4f_ld(p[tk]),     ampk_v4f_mul(w0, ampk_v4f_ld(xt))));
                ampk_v4f_st(p[tk] + 4, ampk_v4f_add(ampk_v4f_ld(p[tk] + 4), ampk_v4f_mul(w1, ampk_v4f_ld(xt + 4u))));
            }
        }
#else
        const float *x0 = x_ptrs[t0], *x1 = x_ptrs[t0 + 1u];
        const float *x2 = (mt > 2u) ? x_ptrs[t0 + 2u] : x0, *x3 = (mt > 3u) ? x_ptrs[t0 + 3u] : x0;
        ampk_v4f a0 = z, b0 = z, a1 = z, b1 = z, a2 = z, b2 = z, a3 = z, b3 = z;
        for (; e + 8u <= n; e += 8u) {
            ampk_v4f w0, w1;
            v4_w8_ld(w16, w32, is_f16, e, &w0, &w1);
            a0 = a0 + w0 * ampk_v4f_ld(x0 + e); b0 = b0 + w1 * ampk_v4f_ld(x0 + e + 4u);
            a1 = a1 + w0 * ampk_v4f_ld(x1 + e); b1 = b1 + w1 * ampk_v4f_ld(x1 + e + 4u);
            a2 = a2 + w0 * ampk_v4f_ld(x2 + e); b2 = b2 + w1 * ampk_v4f_ld(x2 + e + 4u);
            a3 = a3 + w0 * ampk_v4f_ld(x3 + e); b3 = b3 + w1 * ampk_v4f_ld(x3 + e + 4u);
        }
        ampk_v4f_st(p[0], a0); ampk_v4f_st(p[0] + 4, b0); ampk_v4f_st(p[1], a1); ampk_v4f_st(p[1] + 4, b1);
        ampk_v4f_st(p[2], a2); ampk_v4f_st(p[2] + 4, b2); ampk_v4f_st(p[3], a3); ampk_v4f_st(p[3] + 4, b3);
#endif
        AMPK_NO_UNROLL for (; e < n; e++) {
            float wv = is_f16 ? text_f16_to_f32(ampk_load_u16(w16 + 2u * e)) : w32[e];
            for (size_t tk = 0u; tk < mt; tk++) p[tk][e & 7u] += wv * x_ptrs[t0 + tk][e];
        }
        dot_mt_reduce(p, mt, out + t0);
    }
#endif
    for (; t0 < m; t0++) out[t0] = is_f16 ? text_dot_f16_f32(w16, x_ptrs[t0], n) : text_dot_f32_1(w32, x_ptrs[t0], n);
}

/* Shared outlined multi-token 0-ULP F16xF32 & F32xF32 dot products (AArch64 hot paths use 4x4/4x1 NEON). */
AMPK_HOT_X64 void ampk_dot_f16_f32_mt(const uint8_t *w_f16, const float *const *x_ptrs,
                                      size_t m, size_t n, float *out) {
    dot_mt_core(w_f16, 1, x_ptrs, m, n, out);
}
AMPK_COLD_OP void ampk_dot_f32_mt(const float *w, const float *const *x_ptrs, size_t m, size_t n, float *out) {
    dot_mt_core(w, 0, x_ptrs, m, n, out);
}

#if defined(__aarch64__)
/* Widen 4 unaligned little-endian binary16 weights to float32x4 via baseline ARMv8-A fcvtl. */
static inline float32x4_t neon_ld_f16x4(const uint8_t *p) {
    return vcvt_f32_f16(vreinterpret_f16_u8(vld1_u8(p)));
}

/* Cold fallback for dot_f16_f32_4x4_neon when n % 8 != 0 (still full 8-wide NEON via ampk_dot_f16_f32_mt). */
AMPK_COLD_OP
static void dot_f16_f32_4x4_odd_neon(const uint8_t *wb, size_t ws, const float *const xp[4], size_t n, float out[16]) {
    for (int r = 0; r < 4; r++) ampk_dot_f16_f32_mt(wb + (size_t)r * ws, xp, 4u, n, out + r * 4);
}

/* Zero-spill leaf 0-ULP split-half 4-row x 4-token F16xF32 GEMM tile (16 accs + 4 weight vecs +
 * 2 streaming vecs = 22 <= 32 NEON regs, strictly zero inner-loop spills, 4x weight & 4x activation
 * reuse [-50% act loads vs 2x4], exact Section 5.5 8-partial pairwise reduction, zero FMA; out[r*4+t]). */
__attribute__((noinline))
static void dot_f16_f32_4x4_neon(const uint8_t *w_base, size_t w_stride, const float *const x_ptrs[4],
                                 size_t n, float out[16]) {
    if (__builtin_expect(n == 0u || (n & 7u) != 0u, 0)) {
        if (n == 0u) { for (int i = 0; i < 16; i++) out[i] = 0.0f; return; }
        dot_f16_f32_4x4_odd_neon(w_base, w_stride, x_ptrs, n, out);
        return;
    }
    const uint8_t *w0 = w_base, *w1 = w0 + w_stride, *w2 = w1 + w_stride, *w3 = w2 + w_stride;
    const float *x0 = x_ptrs[0], *x1 = x_ptrs[1], *x2 = x_ptrs[2], *x3 = x_ptrs[3];
#define N4_MAC(c0, c1, c2, c3, xp) do { \
    float32x4_t _xv = vld1q_f32((xp) + e); \
    c0 = vaddq_f32(c0, vmulq_f32(vw0, _xv)); c1 = vaddq_f32(c1, vmulq_f32(vw1, _xv)); \
    c2 = vaddq_f32(c2, vmulq_f32(vw2, _xv)); c3 = vaddq_f32(c3, vmulq_f32(vw3, _xv)); \
} while (0)
#define N4_PADD(a, b, c, d) vpaddq_f32(vpaddq_f32((a), (b)), vpaddq_f32((c), (d)))
    AMPK_NO_UNROLL for (unsigned half = 0u; half < 2u; half++) {
        float32x4_t z = vdupq_n_f32(0.0f);
        float32x4_t c00 = z, c01 = z, c02 = z, c03 = z, c10 = z, c11 = z, c12 = z, c13 = z;
        float32x4_t c20 = z, c21 = z, c22 = z, c23 = z, c30 = z, c31 = z, c32 = z, c33 = z;
        AMPK_NO_UNROLL for (size_t e = (size_t)half * 4u; e < n; e += 8u) {
            size_t we = 2u * e;
            float32x4_t vw0 = neon_ld_f16x4(w0 + we), vw1 = neon_ld_f16x4(w1 + we);
            float32x4_t vw2 = neon_ld_f16x4(w2 + we), vw3 = neon_ld_f16x4(w3 + we);
            N4_MAC(c00, c10, c20, c30, x0); N4_MAC(c01, c11, c21, c31, x1);
            N4_MAC(c02, c12, c22, c32, x2); N4_MAC(c03, c13, c23, c33, x3);
        }
        float32x4_t s[4] = { N4_PADD(c00, c01, c02, c03), N4_PADD(c10, c11, c12, c13),
                             N4_PADD(c20, c21, c22, c23), N4_PADD(c30, c31, c32, c33) };
        for (int r = 0; r < 4; r++) {
            vst1q_f32(out + r * 4, half ? vaddq_f32(vld1q_f32(out + r * 4), s[r]) : s[r]);
        }
    }
#undef N4_MAC
#undef N4_PADD
}

/* Zero-spill leaf 0-ULP 4-row x 1-token F16xF32 decode kernel (8 accs + 2 act + 4 weight = 14 <= 32 NEON regs,
 * 4x activation reuse, 128-bit vld1q_u8 + fcvtl/fcvtl2, Section 5.5 neon_reduce8, zero FMA). */
__attribute__((noinline))
static void dot_f16_f32_4x1_neon(const uint8_t *w_base, size_t w_stride, const float *x, size_t n, float out[4]) {
    if (__builtin_expect((n & 7u) != 0u, 0)) {
        for (int r = 0; r < 4; r++) out[r] = text_dot_f16_f32(w_base + (size_t)r * w_stride, x, n);
        return;
    }
    const uint8_t *w0 = w_base, *w1 = w0 + w_stride, *w2 = w1 + w_stride, *w3 = w2 + w_stride;
    float32x4_t z = vdupq_n_f32(0.0f), a0 = z, b0 = z, a1 = z, b1 = z, a2 = z, b2 = z, a3 = z, b3 = z;
#define N41_MAC(wp, a, b) do { \
    float32x4_t _va, _vb; v4_f16x8_ld((wp) + 2u * e, &_va, &_vb); \
    a = vaddq_f32(a, vmulq_f32(_va, xa)); b = vaddq_f32(b, vmulq_f32(_vb, xb)); \
} while (0)
    AMPK_NO_UNROLL for (size_t e = 0u; e < n; e += 8u) {
        float32x4_t xa = vld1q_f32(x + e), xb = vld1q_f32(x + e + 4u);
        N41_MAC(w0, a0, b0); N41_MAC(w1, a1, b1); N41_MAC(w2, a2, b2); N41_MAC(w3, a3, b3);
    }
#undef N41_MAC
    out[0] = neon_reduce8(a0, b0); out[1] = neon_reduce8(a1, b1);
    out[2] = neon_reduce8(a2, b2); out[3] = neon_reduce8(a3, b3);
}

/* Cold fallback for ampk_dot_f32_4x4 when n % 8 != 0 (still full 8-wide NEON via ampk_dot_f32_neon). */
AMPK_COLD_OP
static void dot_f32_4x4_odd_neon(const float *const wp[4], const float *const xp[4], size_t n, float out[16]) {
    for (int r = 0; r < 4; r++) for (int t = 0; t < 4; t++) out[r * 4 + t] = ampk_dot_f32_neon(wp[r], xp[t], n);
}
#elif defined(AMPK_X64_SIMD)
/* Zero-spill 2x3 x86-64 half-slice accumulator (6 XMM accumulators + 3 acts + 2 weights <= 16 XMM). */
__attribute__((noinline))
static void f16_2x3_half_x64(const uint8_t *w0, const uint8_t *w1, const float *x0, const float *x1,
                             const float *x2, size_t e0, size_t e_end, float acc[6][4]) {
    ampk_vf32x4 c00 = ampk_x64_ld4(acc[0]), c01 = ampk_x64_ld4(acc[1]), c02 = ampk_x64_ld4(acc[2]);
    ampk_vf32x4 c10 = ampk_x64_ld4(acc[3]), c11 = ampk_x64_ld4(acc[4]), c12 = ampk_x64_ld4(acc[5]);
    AMPK_NO_UNROLL for (size_t e = e0; e < e_end; e += 8u) {
        ampk_vf32x4 vx0 = ampk_x64_ld4(x0 + e), vx1 = ampk_x64_ld4(x1 + e), vx2 = ampk_x64_ld4(x2 + e);
        ampk_vf32x4 vw0 = ampk_x64_f16x4_to_f32x4(w0 + 2u * e), vw1 = ampk_x64_f16x4_to_f32x4(w1 + 2u * e);
        c00 = c00 + vw0 * vx0; c01 = c01 + vw0 * vx1; c02 = c02 + vw0 * vx2;
        c10 = c10 + vw1 * vx0; c11 = c11 + vw1 * vx1; c12 = c12 + vw1 * vx2;
    }
    ampk_x64_st4(acc[0], c00); ampk_x64_st4(acc[1], c01); ampk_x64_st4(acc[2], c02);
    ampk_x64_st4(acc[3], c10); ampk_x64_st4(acc[4], c11); ampk_x64_st4(acc[5], c12);
}
#elif defined(__wasm_simd128__)
/* Zero-spill 1-row x 6-token Wasm32 SIMD128 F16xF32 dot product (12 accs + 2 weight vecs + 2 streaming
 * act vecs = 16 XMM regs, 6x F16 decode reuse, 100% leaf inline F16x8 widen, Section 5.5 order). */
__attribute__((noinline))
static void f16_1x6_body_wasm(const uint8_t *w, const float *const x_ptrs[6], size_t n, float out[6]) {
    if (__builtin_expect((n & 7u) != 0u, 0)) { ampk_dot_f16_f32_mt(w, x_ptrs, 6u, n, out); return; }
    const float *x0 = x_ptrs[0], *x1 = x_ptrs[1], *x2 = x_ptrs[2];
    const float *x3 = x_ptrs[3], *x4 = x_ptrs[4], *x5 = x_ptrs[5];
    v128_t z = wasm_f32x4_splat(0.0f);
    v128_t a0 = z, b0 = z, a1 = z, b1 = z, a2 = z, b2 = z, a3 = z, b3 = z, a4 = z, b4 = z, a5 = z, b5 = z;
#define W16_MAC(a, b, xp) do { \
    a = wasm_f32x4_add(a, wasm_f32x4_mul(wa, wasm_v128_load(xp))); \
    b = wasm_f32x4_add(b, wasm_f32x4_mul(wb, wasm_v128_load((xp) + 4u))); (xp) += 8u; \
} while (0)
    for (size_t e = n; e != 0u; e -= 8u) {
        v128_t wa, wb;
        ampk_wasm_f16x8_from_v128(wasm_v128_load(w), &wa, &wb);
        w += 16u;
        W16_MAC(a0, b0, x0); W16_MAC(a1, b1, x1); W16_MAC(a2, b2, x2);
        W16_MAC(a3, b3, x3); W16_MAC(a4, b4, x4); W16_MAC(a5, b5, x5);
    }
#undef W16_MAC
    out[0] = wasm_reduce8(a0, b0); out[1] = wasm_reduce8(a1, b1); out[2] = wasm_reduce8(a2, b2);
    out[3] = wasm_reduce8(a3, b3); out[4] = wasm_reduce8(a4, b4); out[5] = wasm_reduce8(a5, b5);
}
#endif

/* 0-ULP bit-exact 4-row x 3-token F16xF32 GEMM tile (Section 5.5 8-partial order, zero FMA). */
AMPK_COLD_OP
void ampk_dot_f16_f32_4x3(const uint8_t *w_base, size_t w_stride,
                          const float *const x_ptrs[3], size_t n, float out[12]) {
#if defined(__aarch64__)
    const float *x4[4] = {x_ptrs[0], x_ptrs[1], x_ptrs[2], x_ptrs[0]};
    float y16[16];
    dot_f16_f32_4x4_neon(w_base, w_stride, x4, n, y16);
    for (int r = 0; r < 4; r++) {
        out[r * 3] = y16[r * 4]; out[r * 3 + 1] = y16[r * 4 + 1]; out[r * 3 + 2] = y16[r * 4 + 2];
    }
#elif defined(AMPK_X64_SIMD)
    const uint8_t *w0 = w_base, *w1 = w0 + w_stride, *w2 = w1 + w_stride, *w3 = w2 + w_stride;
    const float *x0 = x_ptrs[0], *x1 = x_ptrs[1], *x2 = x_ptrs[2];
    size_t n_vec = n & ~(size_t)7u;
    float p[12][8], pa[12][4], pb[12][4];
    AMPK_MEMSET(pa, 0, sizeof(pa)); AMPK_MEMSET(pb, 0, sizeof(pb));
    for (size_t kb = 0u; kb < n_vec; kb += 256u) {
        size_t ke = (n_vec - kb < 256u) ? n_vec : (kb + 256u);
        f16_2x3_half_x64(w0, w1, x0, x1, x2, kb, ke, pa); f16_2x3_half_x64(w0, w1, x0, x1, x2, kb + 4u, ke, pb);
        f16_2x3_half_x64(w2, w3, x0, x1, x2, kb, ke, pa + 6); f16_2x3_half_x64(w2, w3, x0, x1, x2, kb + 4u, ke, pb + 6);
    }
    for (int i = 0; i < 12; i++) { AMPK_MEMCPY(p[i], pa[i], 16); AMPK_MEMCPY(p[i] + 4, pb[i], 16); }
    for (size_t e = n_vec; e < n; e++) {
        const uint8_t *ws[4] = {w0, w1, w2, w3};
        size_t l = e & 7u;
        for (int r = 0; r < 4; r++) {
            float wv = text_f16_to_f32(ampk_load_u16(ws[r] + 2u * e));
            p[r * 3][l] += wv * x0[e]; p[r * 3 + 1][l] += wv * x1[e]; p[r * 3 + 2][l] += wv * x2[e];
        }
    }
    dot_mt_reduce(p, 12u, out);
#else
    for (int r = 0; r < 4; r++) ampk_dot_f16_f32_mt(w_base + (size_t)r * w_stride, x_ptrs, 3u, n, out + r * 3);
#endif
}

/* 0-ULP bit-exact 4-row x 4-token F32xF32 GEMM tile (Section 5.5 8-partial order, zero FMA).
 * Writes out[r * 4 + t] for r in 0..3, t in 0..3; shared by FULL_ATTN Q*K^T, CONV1D, MEL_LOG, PATCH_EMBED. */
__attribute__((noinline))
void ampk_dot_f32_4x4(const float *const w_ptrs[4], const float *const x_ptrs[4], size_t n, float out[16]) {
#if defined(__aarch64__)
    if (__builtin_expect(n == 0u || (n & 7u) != 0u, 0)) { dot_f32_4x4_odd_neon(w_ptrs, x_ptrs, n, out); return; }
    const float *x0 = x_ptrs[0], *x1 = x_ptrs[1], *x2 = x_ptrs[2], *x3 = x_ptrs[3];
#define N24_MAC(a0, b0, a1, b1, xp) do { \
    float32x4_t _xa = vld1q_f32((xp) + e), _xb = vld1q_f32((xp) + e + 4u); \
    a0 = vaddq_f32(a0, vmulq_f32(w0a, _xa)); b0 = vaddq_f32(b0, vmulq_f32(w0b, _xb)); \
    a1 = vaddq_f32(a1, vmulq_f32(w1a, _xa)); b1 = vaddq_f32(b1, vmulq_f32(w1b, _xb)); \
} while (0)
    AMPK_NO_UNROLL for (int r0 = 0; r0 < 4; r0 += 2) {
        const float *w0 = w_ptrs[r0], *w1 = w_ptrs[r0 + 1];
        float32x4_t z = vdupq_n_f32(0.0f);
        float32x4_t a00 = z, b00 = z, a01 = z, b01 = z, a02 = z, b02 = z, a03 = z, b03 = z;
        float32x4_t a10 = z, b10 = z, a11 = z, b11 = z, a12 = z, b12 = z, a13 = z, b13 = z;
        AMPK_NO_UNROLL for (size_t e = 0u; e < n; e += 8u) {
            float32x4_t w0a = vld1q_f32(w0 + e), w0b = vld1q_f32(w0 + e + 4u);
            float32x4_t w1a = vld1q_f32(w1 + e), w1b = vld1q_f32(w1 + e + 4u);
            N24_MAC(a00, b00, a10, b10, x0); N24_MAC(a01, b01, a11, b11, x1);
            N24_MAC(a02, b02, a12, b12, x2); N24_MAC(a03, b03, a13, b13, x3);
        }
        out[r0 * 4] = neon_reduce8(a00, b00); out[r0 * 4 + 1] = neon_reduce8(a01, b01);
        out[r0 * 4 + 2] = neon_reduce8(a02, b02); out[r0 * 4 + 3] = neon_reduce8(a03, b03);
        out[(r0 + 1) * 4] = neon_reduce8(a10, b10); out[(r0 + 1) * 4 + 1] = neon_reduce8(a11, b11);
        out[(r0 + 1) * 4 + 2] = neon_reduce8(a12, b12); out[(r0 + 1) * 4 + 3] = neon_reduce8(a13, b13);
    }
#undef N24_MAC
#elif defined(__wasm_simd128__)
    if (__builtin_expect((n & 7u) != 0u, 0)) {
        for (int r = 0; r < 4; r++) ampk_dot_f32_mt(w_ptrs[r], x_ptrs, 4u, n, out + r * 4);
        return;
    }
#define W22_HALF(off, c00, c01, c10, c11) do { \
    v128_t _w0 = wasm_v128_load(w0 + e + (off)), _w1 = wasm_v128_load(w1 + e + (off)); \
    v128_t _x = wasm_v128_load(x0 + e + (off)); \
    c00 = wasm_f32x4_add(c00, wasm_f32x4_mul(_w0, _x)); c10 = wasm_f32x4_add(c10, wasm_f32x4_mul(_w1, _x)); \
    _x = wasm_v128_load(x1 + e + (off)); \
    c01 = wasm_f32x4_add(c01, wasm_f32x4_mul(_w0, _x)); c11 = wasm_f32x4_add(c11, wasm_f32x4_mul(_w1, _x)); \
} while (0)
    AMPK_NO_UNROLL for (int r0 = 0; r0 < 4; r0 += 2) {
        const float *w0 = w_ptrs[r0], *w1 = w_ptrs[r0 + 1];
        AMPK_NO_UNROLL for (int t0 = 0; t0 < 4; t0 += 2) {
            const float *x0 = x_ptrs[t0], *x1 = x_ptrs[t0 + 1];
            v128_t z = wasm_f32x4_splat(0.0f);
            v128_t a00 = z, b00 = z, a01 = z, b01 = z, a10 = z, b10 = z, a11 = z, b11 = z;
            for (size_t e = 0u; e < n; e += 8u) { W22_HALF(0u, a00, a01, a10, a11); W22_HALF(4u, b00, b01, b10, b11); }
            v128_t res = wasm_reduce8_x4(a00, b00, a01, b01, a10, b10, a11, b11);
            wasm_v128_store64_lane(out + r0 * 4 + t0, res, 0);
            wasm_v128_store64_lane(out + (r0 + 1) * 4 + t0, res, 1);
        }
    }
#undef W22_HALF
#else
    for (int r = 0; r < 4; r++) ampk_dot_f32_mt(w_ptrs[r], x_ptrs, 4u, n, out + r * 4);
#endif
}

/* Out-of-line stack-depth probe: called from leaf P*V frames so &mark lies strictly below caller SP. */
#if !defined(__wasm__)
AMPK_COLD_OP
static void attn_probe_leaf_sp(const ampk_model *probe_m, uint32_t probe_tid) {
    volatile uint8_t mark = 0u;
    probe_m->record_sp(probe_m->pool, probe_tid, (uintptr_t)&mark);
}
#else
static inline void attn_probe_leaf_sp(const ampk_model *probe_m, uint32_t probe_tid) {
    (void)probe_m; (void)probe_tid;
}
#endif

#if defined(__aarch64__)
/* Outer-d register-resident 0-ULP F16 P*V tile for qc == 1 (16-dim NEON accumulators, zero FMA). */
static inline __attribute__((always_inline))
void attn_pv_f16_qc1_neon(const uint8_t *v_t0, size_t row_step, const float *scores,
                          uint32_t tlen, uint32_t hd, float *O_arr, float a, float b, int is_first) {
    size_t pf_off = 2u * row_step;
    for (uint32_t d = 0u; d < hd; d += 16u) {
        const uint8_t *vd = v_t0 + 2u * d;
        float32x4_t z = vdupq_n_f32(0.0f), o[4] = {z, z, z, z};
        size_t off = 0u;
        uint32_t j = 0u;
        AMPK_NO_UNROLL do {
            if (j + 2u < tlen) __builtin_prefetch(vd + off + pf_off, 0, 0);
            float32x4_t v[4];
            v4_f16x8_ld(vd + off, &v[0], &v[1]); v4_f16x8_ld(vd + off + 16u, &v[2], &v[3]);
            float e = scores[j];
            for (int k = 0; k < 4; k++) o[k] = vaddq_f32(o[k], vmulq_n_f32(v[k], e));
            off += row_step;
        } while (++j < tlen);
        for (uint32_t k = 0u; k < 4u; k++) {
            float *O = O_arr + d + k * 4u;
            vst1q_f32(O, is_first ? o[k] : vaddq_f32(vmulq_n_f32(vld1q_f32(O), a), vmulq_n_f32(o[k], b)));
        }
    }
}
#endif

/* Outer-d register-resident 0-ULP F16 P*V tile with fused online-softmax rescale directly into O_arr
 * (eliminates ot[256] zero/copy/reload and per-row P*V call overhead; exact Section 5.6 order, zero FMA).
 * Caller guarantees hd is a validated AMPK_M_HEAD_DIM (multiple of 16 in [32, 256]). */
__attribute__((noinline))
static void attn_pv_f16_tile(const uint8_t *v_t0, uint64_t row_bytes, const float *scores,
                             uint32_t tlen, uint32_t qc, uint32_t hd, float *O_arr,
                             const float *a_sc, const float *b_sc, int is_first,
                             const ampk_model *probe_m, uint32_t probe_tid) {
    if (tlen == 0u || hd == 0u || qc == 0u) return;
    if (probe_m) attn_probe_leaf_sp(probe_m, probe_tid);
    size_t row_step = (size_t)row_bytes;
#if defined(__aarch64__)
    if (qc == 1u) {
        attn_pv_f16_qc1_neon(v_t0, row_step, scores, tlen, hd, O_arr,
                             is_first ? 0.0f : a_sc[0], is_first ? 0.0f : b_sc[0], is_first);
        return;
    }
#endif
#if defined(AMPK_HAVE_V4)
#if defined(__aarch64__)
    size_t pf_off = 2u * row_step;
    const float *s0 = scores, *s1 = scores + 64u;
    const float *s2 = (qc > 2u) ? (scores + 128u) : s0, *s3 = (qc > 3u) ? (scores + 192u) : s0;
#endif
#define PV_ACC(oa, ob, ev) do { \
    ampk_v4f _e = ampk_v4f_splat(ev); \
    oa = ampk_v4f_add(oa, ampk_v4f_mul(_e, v0)); ob = ampk_v4f_add(ob, ampk_v4f_mul(_e, v1)); \
} while (0)
    for (uint32_t d = 0u; d < hd; d += 8u) {
        const uint8_t *vd = v_t0 + 2u * d;
        ampk_v4f z = ampk_v4f_splat(0.0f), o0a = z, o0b = z, o1a = z, o1b = z, o2a = z, o2b = z, o3a = z, o3b = z;
        size_t off = 0u;
        uint32_t j = 0u;
        AMPK_NO_UNROLL do {
#if defined(__aarch64__)
            if (j + 2u < tlen) __builtin_prefetch(vd + off + pf_off, 0, 0);
#endif
            ampk_v4f v0, v1;
            v4_f16x8_ld(vd + off, &v0, &v1);
#if defined(__aarch64__)
            PV_ACC(o0a, o0b, s0[j]); PV_ACC(o1a, o1b, s1[j]); PV_ACC(o2a, o2b, s2[j]); PV_ACC(o3a, o3b, s3[j]);
#else
            PV_ACC(o0a, o0b, scores[j]);
            if (qc > 1u) PV_ACC(o1a, o1b, scores[64u + j]);
            if (qc > 2u) PV_ACC(o2a, o2b, scores[128u + j]);
            if (qc > 3u) PV_ACC(o3a, o3b, scores[192u + j]);
#endif
            off += row_step;
        } while (++j < tlen);
        float ot[4][8];
        ampk_v4f_st(ot[0], o0a); ampk_v4f_st(ot[0] + 4u, o0b); ampk_v4f_st(ot[1], o1a); ampk_v4f_st(ot[1] + 4u, o1b);
        ampk_v4f_st(ot[2], o2a); ampk_v4f_st(ot[2] + 4u, o2b); ampk_v4f_st(ot[3], o3a); ampk_v4f_st(ot[3] + 4u, o3b);
        AMPK_NO_UNROLL for (uint32_t ci = 0u; ci < qc; ci++) {
            float *O = O_arr + (size_t)ci * hd + d;
            ampk_v4f c0 = ampk_v4f_ld(ot[ci]), c1 = ampk_v4f_ld(ot[ci] + 4u);
            if (!is_first) {
                ampk_v4f va = ampk_v4f_splat(a_sc[ci]), vb = ampk_v4f_splat(b_sc[ci]);
                c0 = ampk_v4f_add(ampk_v4f_mul(ampk_v4f_ld(O),      va), ampk_v4f_mul(c0, vb));
                c1 = ampk_v4f_add(ampk_v4f_mul(ampk_v4f_ld(O + 4u), va), ampk_v4f_mul(c1, vb));
            }
            ampk_v4f_st(O, c0); ampk_v4f_st(O + 4u, c1);
        }
    }
#undef PV_ACC
#else
    for (uint32_t d = 0u; d < hd; d++) {
        float acc[4] = {0};
        size_t off = 0u;
        for (uint32_t j = 0u; j < tlen; j++, off += row_step) {
            float vd = text_f16_to_f32(ampk_load_u16(v_t0 + off + 2u * d));
            for (uint32_t ci = 0u; ci < qc; ci++) acc[ci] = acc[ci] + scores[(size_t)ci * 64u + j] * vd;
        }
        for (uint32_t ci = 0u; ci < qc; ci++) {
            float *dst = O_arr + (size_t)ci * hd + d;
            *dst = is_first ? acc[ci] : (*dst * a_sc[ci] + acc[ci] * b_sc[ci]);
        }
    }
#endif
}

#endif /* AMPK_TEXT_GEMM_H */
