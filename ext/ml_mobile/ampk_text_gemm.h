/* AMPK 0-ULP bit-exact F16xF32 and F32xF32 multi-token & GEMM tile helpers, included solely by
 * ext/ml_mobile/ampk_ops_text.c (Section 5.5 8-partial reduction order, zero FMA). */
#ifndef AMPK_TEXT_GEMM_H
#define AMPK_TEXT_GEMM_H

#if defined(__aarch64__)
static inline float neon_reduce8(float32x4_t p03, float32x4_t p47) {
    float32x4_t a = ampk_v4f_padd(p03, p47), b = ampk_v4f_padd(a, a);
    return vgetq_lane_f32(b, 0) + vgetq_lane_f32(b, 1);
}
#elif defined(__wasm_simd128__)
AMPK_COLD_OP static float wasm_reduce8(v128_t p03, v128_t p47) {
    v128_t s0 = ampk_v4f_padd(p03, p47), s1 = wasm_f32x4_add(s0, wasm_i32x4_shuffle(s0, s0, 1, 0, 3, 2));
    return wasm_f32x4_extract_lane(s1, 0) + wasm_f32x4_extract_lane(s1, 2);
}
AMPK_COLD_OP static v128_t wasm_reduce8_x4(v128_t a0, v128_t b0, v128_t a1, v128_t b1,
                                           v128_t a2, v128_t b2, v128_t a3, v128_t b3) {
    return wasm_f32x4_add(ampk_v4f_reduce4x4(a0, a1, a2, a3), ampk_v4f_reduce4x4(b0, b1, b2, b3));
}
#endif

#if defined(AMPK_HAVE_V4)
#if defined(__wasm_simd128__)
#define v4_f16x8_ld ampk_wasm_f16x8_to_f32x4x2_compact
#else
#define v4_f16x8_ld ampk_v4f_f16x8_arith
#endif
static inline void v4_w8_ld(const uint8_t *w16, const float *w32, int is_f16, size_t e, ampk_v4f *w0, ampk_v4f *w1) {
    if (is_f16) v4_f16x8_ld(w16 + 2u * e, w0, w1); else { *w0 = ampk_v4f_ld(w32 + e); *w1 = ampk_v4f_ld(w32 + e + 4u); }
}
#endif
#if defined(__aarch64__)
#define text_dot_f32_1 ampk_dot_f32_neon
#elif defined(__wasm_simd128__)
#define text_dot_f32_1 ampk_dot_f32_wasm
#else
#define text_dot_f32_1 ampk_dot_f32_scalar
#endif

/* Shared 0-ULP multi-token dot product for F16 (is_f16=1) and F32 (is_f16=0) weights. */
#if defined(__wasm_simd128__)
AMPK_COLD_OP static
#else
static inline
#endif
void dot_mt_core(const void *w, int is_f16, const float *const *x_ptrs, size_t m, size_t n, float *out) {
    const uint8_t *w16 = (const uint8_t *)w; const float *w32 = is_f16 ? NULL : (const float *)w;
    size_t t0 = 0;
#if defined(__wasm_simd128__) || defined(AMPK_X64_SIMD)
    for (; t0 + 2u <= m; t0 += 4u) {
        size_t mt = (m - t0 < 4u) ? (m - t0) : 4u, e = 0;
        float p[4][8]; ampk_v4f z = ampk_v4f_splat(0.0f);
#if defined(__wasm_simd128__)
        for (size_t tk = 0u; tk < mt; tk++) { ampk_v4f_st(p[tk], z); ampk_v4f_st(p[tk] + 4, z); }
        for (; e + 8u <= n; e += 8u) {
            ampk_v4f w0, w1; v4_w8_ld(w16, w32, is_f16, e, &w0, &w1);
            AMPK_NO_UNROLL for (size_t tk = 0u; tk < mt; tk++) {
                const float *xt = x_ptrs[t0 + tk] + e;
                ampk_v4f_st(p[tk], ampk_v4f_add(ampk_v4f_ld(p[tk]), ampk_v4f_mul(w0, ampk_v4f_ld(xt))));
                ampk_v4f_st(p[tk] + 4, ampk_v4f_add(ampk_v4f_ld(p[tk] + 4), ampk_v4f_mul(w1, ampk_v4f_ld(xt + 4u))));
            }
        }
#else
        const float *xp[4] = {x_ptrs[t0], x_ptrs[t0 + 1u], (mt > 2u) ? x_ptrs[t0 + 2u] : x_ptrs[t0], (mt > 3u) ? x_ptrs[t0 + 3u] : x_ptrs[t0]};
        ampk_v4f a[4] = {z, z, z, z}, b[4] = {z, z, z, z};
        for (; e + 8u <= n; e += 8u) {
            ampk_v4f w0, w1; v4_w8_ld(w16, w32, is_f16, e, &w0, &w1);
            for (int tk = 0; tk < 4; tk++) { a[tk] = a[tk] + w0 * ampk_v4f_ld(xp[tk] + e); b[tk] = b[tk] + w1 * ampk_v4f_ld(xp[tk] + e + 4u); }
        }
        for (int tk = 0; tk < 4; tk++) { ampk_v4f_st(p[tk], a[tk]); ampk_v4f_st(p[tk] + 4, b[tk]); }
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

AMPK_HOT_X64 void ampk_dot_f16_f32_mt(const uint8_t *w_f16, const float *const *x_ptrs, size_t m, size_t n, float *out) { dot_mt_core(w_f16, 1, x_ptrs, m, n, out); }
AMPK_COLD_OP void ampk_dot_f32_mt(const float *w, const float *const *x_ptrs, size_t m, size_t n, float *out) { dot_mt_core(w, 0, x_ptrs, m, n, out); }

#if defined(__aarch64__)
static inline float32x4_t neon_ld_f16x4(const uint8_t *p) { return vcvt_f32_f16(vreinterpret_f16_u8(vld1_u8(p))); }
AMPK_COLD_OP static void dot_f16_f32_4x4_odd_neon(const uint8_t *wb, size_t ws, const float *const xp[4], size_t n, float out[16]) { for (int r = 0; r < 4; r++) ampk_dot_f16_f32_mt(wb + (size_t)r * ws, xp, 4u, n, out + r * 4); }
__attribute__((noinline)) static void dot_f16_f32_4x4_neon(const uint8_t *w_base, size_t w_stride, const float *const x_ptrs[4], size_t n, float out[16]) {
    if (__builtin_expect(n == 0u || (n & 7u) != 0u, 0)) {
        if (n == 0u) AMPK_MEMSET(out, 0, 64); else dot_f16_f32_4x4_odd_neon(w_base, w_stride, x_ptrs, n, out);
        return;
    }
    const uint8_t *wp[4] = {w_base, w_base + w_stride, w_base + 2u * w_stride, w_base + 3u * w_stride};
    AMPK_NO_UNROLL for (unsigned half = 0u; half < 2u; half++) {
        float32x4_t z = vdupq_n_f32(0.0f), c[4][4];
        for (int r = 0; r < 4; r++) for (int t = 0; t < 4; t++) c[r][t] = z;
        AMPK_NO_UNROLL for (size_t e = (size_t)half * 4u; e < n; e += 8u) {
            float32x4_t vw[4]; for (int r = 0; r < 4; r++) vw[r] = neon_ld_f16x4(wp[r] + 2u * e);
            for (int t = 0; t < 4; t++) { float32x4_t xv = vld1q_f32(x_ptrs[t] + e); for (int r = 0; r < 4; r++) c[r][t] = vaddq_f32(c[r][t], vmulq_f32(vw[r], xv)); }
        }
        for (int r = 0; r < 4; r++) {
            float32x4_t s = ampk_v4f_reduce4x4(c[r][0], c[r][1], c[r][2], c[r][3]);
            vst1q_f32(out + r * 4, half ? vaddq_f32(vld1q_f32(out + r * 4), s) : s);
        }
    }
}
__attribute__((noinline)) static void dot_f16_f32_4x1_neon(const uint8_t *w_base, size_t w_stride, const float *x, size_t n, float out[4]) {
    if (__builtin_expect((n & 7u) != 0u, 0)) { for (int r = 0; r < 4; r++) out[r] = text_dot_f16_f32(w_base + (size_t)r * w_stride, x, n); return; }
    const uint8_t *wp[4] = {w_base, w_base + w_stride, w_base + 2u * w_stride, w_base + 3u * w_stride};
    float32x4_t z = vdupq_n_f32(0.0f), a[4] = {z, z, z, z}, b[4] = {z, z, z, z};
    AMPK_NO_UNROLL for (size_t e = 0u; e < n; e += 8u) {
        float32x4_t xa = vld1q_f32(x + e), xb = vld1q_f32(x + e + 4u);
        for (int r = 0; r < 4; r++) { float32x4_t va, vb; v4_f16x8_ld(wp[r] + 2u * e, &va, &vb); a[r] = vaddq_f32(a[r], vmulq_f32(va, xa)); b[r] = vaddq_f32(b[r], vmulq_f32(vb, xb)); }
    }
    for (int r = 0; r < 4; r++) out[r] = neon_reduce8(a[r], b[r]);
}
AMPK_COLD_OP static void dot_f32_4x4_odd_neon(const float *const wp[4], const float *const xp[4], size_t n, float out[16]) { for (int r = 0; r < 4; r++) for (int t = 0; t < 4; t++) out[r * 4 + t] = ampk_dot_f32_neon(wp[r], xp[t], n); }
#elif defined(AMPK_X64_SIMD)
__attribute__((noinline)) static void f16_2x3_half_x64(const uint8_t *w0, const uint8_t *w1, const float *const xp[3], size_t e0, size_t e_end, float acc[6][4]) {
    ampk_v4f c[6]; for (int i = 0; i < 6; i++) c[i] = ampk_v4f_ld(acc[i]);
    AMPK_NO_UNROLL for (size_t e = e0; e < e_end; e += 8u) {
        ampk_v4f vx0 = ampk_v4f_ld(xp[0] + e), vx1 = ampk_v4f_ld(xp[1] + e), vx2 = ampk_v4f_ld(xp[2] + e);
        ampk_v4f vw0 = ampk_x64_f16x4_to_f32x4(w0 + 2u * e), vw1 = ampk_x64_f16x4_to_f32x4(w1 + 2u * e);
        c[0] = c[0] + vw0 * vx0; c[1] = c[1] + vw0 * vx1; c[2] = c[2] + vw0 * vx2;
        c[3] = c[3] + vw1 * vx0; c[4] = c[4] + vw1 * vx1; c[5] = c[5] + vw1 * vx2;
    }
    for (int i = 0; i < 6; i++) ampk_v4f_st(acc[i], c[i]);
}
#elif defined(__wasm_simd128__)
__attribute__((noinline)) static void f16_1x6_body_wasm(const uint8_t *w, const float *const x_ptrs[6], size_t n, float out[6]) {
    if (__builtin_expect((n & 7u) != 0u, 0)) { ampk_dot_f16_f32_mt(w, x_ptrs, 6u, n, out); return; }
    const float *xp[6] = {x_ptrs[0], x_ptrs[1], x_ptrs[2], x_ptrs[3], x_ptrs[4], x_ptrs[5]};
    v128_t z = wasm_f32x4_splat(0.0f), a[6] = {z, z, z, z, z, z}, b[6] = {z, z, z, z, z, z};
    for (size_t e = n; e != 0u; e -= 8u) {
        v128_t wa, wb; ampk_wasm_f16x8_from_v128(wasm_v128_load(w), &wa, &wb); w += 16u;
        for (int t = 0; t < 6; t++) { a[t] = wasm_f32x4_add(a[t], wasm_f32x4_mul(wa, wasm_v128_load(xp[t]))); b[t] = wasm_f32x4_add(b[t], wasm_f32x4_mul(wb, wasm_v128_load(xp[t] + 4u))); xp[t] += 8u; }
    }
    for (int t = 0; t < 6; t++) out[t] = wasm_reduce8(a[t], b[t]);
}
#endif

/* 0-ULP bit-exact 4-row x 3-token F16xF32 GEMM tile (Section 5.5 8-partial order, zero FMA). */
AMPK_COLD_OP void ampk_dot_f16_f32_4x3(const uint8_t *w_base, size_t w_stride, const float *const x_ptrs[3], size_t n, float out[12]) {
#if defined(__aarch64__)
    const float *x4[4] = {x_ptrs[0], x_ptrs[1], x_ptrs[2], x_ptrs[0]}; float y16[16];
    dot_f16_f32_4x4_neon(w_base, w_stride, x4, n, y16);
    for (int r = 0; r < 4; r++) AMPK_MEMCPY(out + r * 3, y16 + r * 4, 12);
#elif defined(AMPK_X64_SIMD)
    const uint8_t *ws[4] = {w_base, w_base + w_stride, w_base + 2u * w_stride, w_base + 3u * w_stride};
    size_t n_vec = n & ~(size_t)7u; float p[12][8], pa[12][4], pb[12][4];
    AMPK_MEMSET(pa, 0, sizeof(pa)); AMPK_MEMSET(pb, 0, sizeof(pb));
    for (size_t kb = 0u; kb < n_vec; kb += 256u) {
        size_t ke = (n_vec - kb < 256u) ? n_vec : (kb + 256u);
        for (int pair = 0; pair < 2; pair++) {
            f16_2x3_half_x64(ws[pair * 2], ws[pair * 2 + 1], x_ptrs, kb, ke, pa + pair * 6);
            f16_2x3_half_x64(ws[pair * 2], ws[pair * 2 + 1], x_ptrs, kb + 4u, ke, pb + pair * 6);
        }
    }
    for (int i = 0; i < 12; i++) { AMPK_MEMCPY(p[i], pa[i], 16); AMPK_MEMCPY(p[i] + 4, pb[i], 16); }
    for (size_t e = n_vec; e < n; e++) for (int r = 0; r < 4; r++) {
        float wv = text_f16_to_f32(ampk_load_u16(ws[r] + 2u * e));
        for (int t = 0; t < 3; t++) p[r * 3 + t][e & 7u] += wv * x_ptrs[t][e];
    }
    dot_mt_reduce(p, 12u, out);
#else
    for (int r = 0; r < 4; r++) ampk_dot_f16_f32_mt(w_base + (size_t)r * w_stride, x_ptrs, 3u, n, out + r * 3);
#endif
}

/* 0-ULP bit-exact 4-row x 4-token F32xF32 GEMM tile (out[r*4+t]; shared by FULL_ATTN, CONV1D, MEL_LOG, PATCH_EMBED). */
__attribute__((noinline))
void ampk_dot_f32_4x4(const float *const w_ptrs[4], const float *const x_ptrs[4], size_t n, float out[16]) {
#if defined(__aarch64__)
    if (__builtin_expect(n == 0u || (n & 7u) != 0u, 0)) { dot_f32_4x4_odd_neon(w_ptrs, x_ptrs, n, out); return; }
    AMPK_NO_UNROLL for (int r0 = 0; r0 < 4; r0 += 2) {
        const float *w0 = w_ptrs[r0], *w1 = w_ptrs[r0 + 1];
        float32x4_t z = vdupq_n_f32(0.0f), a[2][4], b[2][4];
        for (int r = 0; r < 2; r++) for (int t = 0; t < 4; t++) { a[r][t] = z; b[r][t] = z; }
        AMPK_NO_UNROLL for (size_t e = 0u; e < n; e += 8u) {
            float32x4_t w0a = vld1q_f32(w0 + e), w0b = vld1q_f32(w0 + e + 4u), w1a = vld1q_f32(w1 + e), w1b = vld1q_f32(w1 + e + 4u);
            for (int t = 0; t < 4; t++) {
                float32x4_t xa = vld1q_f32(x_ptrs[t] + e), xb = vld1q_f32(x_ptrs[t] + e + 4u);
                a[0][t] = vaddq_f32(a[0][t], vmulq_f32(w0a, xa)); b[0][t] = vaddq_f32(b[0][t], vmulq_f32(w0b, xb));
                a[1][t] = vaddq_f32(a[1][t], vmulq_f32(w1a, xa)); b[1][t] = vaddq_f32(b[1][t], vmulq_f32(w1b, xb));
            }
        }
        for (int r = 0; r < 2; r++) for (int t = 0; t < 4; t++) out[(r0 + r) * 4 + t] = neon_reduce8(a[r][t], b[r][t]);
    }
#elif defined(__wasm_simd128__)
    if (__builtin_expect((n & 7u) != 0u, 0)) { for (int r = 0; r < 4; r++) ampk_dot_f32_mt(w_ptrs[r], x_ptrs, 4u, n, out + r * 4); return; }
#define W22_HALF(off, c00, c01, c10, c11) do { \
    v128_t _w0 = wasm_v128_load(w0 + e + (off)), _w1 = wasm_v128_load(w1 + e + (off)), _x = wasm_v128_load(x0 + e + (off)); \
    c00 = wasm_f32x4_add(c00, wasm_f32x4_mul(_w0, _x)); c10 = wasm_f32x4_add(c10, wasm_f32x4_mul(_w1, _x)); \
    _x = wasm_v128_load(x1 + e + (off)); \
    c01 = wasm_f32x4_add(c01, wasm_f32x4_mul(_w0, _x)); c11 = wasm_f32x4_add(c11, wasm_f32x4_mul(_w1, _x)); } while (0)
    AMPK_NO_UNROLL for (int r0 = 0; r0 < 4; r0 += 2) {
        const float *w0 = w_ptrs[r0], *w1 = w_ptrs[r0 + 1];
        AMPK_NO_UNROLL for (int t0 = 0; t0 < 4; t0 += 2) {
            const float *x0 = x_ptrs[t0], *x1 = x_ptrs[t0 + 1];
            v128_t z = wasm_f32x4_splat(0.0f), a00 = z, b00 = z, a01 = z, b01 = z, a10 = z, b10 = z, a11 = z, b11 = z;
            for (size_t e = 0u; e < n; e += 8u) { W22_HALF(0u, a00, a01, a10, a11); W22_HALF(4u, b00, b01, b10, b11); }
            v128_t res = wasm_reduce8_x4(a00, b00, a01, b01, a10, b10, a11, b11);
            wasm_v128_store64_lane(out + r0 * 4 + t0, res, 0); wasm_v128_store64_lane(out + (r0 + 1) * 4 + t0, res, 1);
        }
    }
#undef W22_HALF
#else
    for (int r = 0; r < 4; r++) ampk_dot_f32_mt(w_ptrs[r], x_ptrs, 4u, n, out + r * 4);
#endif
}

/* Out-of-line stack-depth probe: called from leaf P*V frames so &mark lies strictly below caller SP. */
#if !defined(__wasm__)
AMPK_COLD_OP static void attn_probe_leaf_sp(const ampk_model *pm, uint32_t tid) { volatile uint8_t mark = 0u; pm->record_sp(pm->pool, tid, (uintptr_t)&mark); }
#else
static inline void attn_probe_leaf_sp(const ampk_model *pm, uint32_t tid) { (void)pm; (void)tid; }
#endif

#if defined(__aarch64__)
static inline __attribute__((always_inline)) void attn_pv_f16_qc1_neon(const uint8_t *v_t0, size_t row_step, const float *scores, uint32_t tlen, uint32_t hd, float *O_arr, float a, float b, int is_first) {
    for (uint32_t d = 0u; d < hd; d += 16u) {
        const uint8_t *vd = v_t0 + 2u * d; float32x4_t z = vdupq_n_f32(0.0f), o[4] = {z, z, z, z};
        size_t off = 0u; uint32_t j = 0u;
        AMPK_NO_UNROLL do {
            if (j + 2u < tlen) __builtin_prefetch(vd + off + 2u * row_step, 0, 0);
            float32x4_t v[4]; v4_f16x8_ld(vd + off, &v[0], &v[1]); v4_f16x8_ld(vd + off + 16u, &v[2], &v[3]);
            float e = scores[j]; for (int k = 0; k < 4; k++) o[k] = vaddq_f32(o[k], vmulq_n_f32(v[k], e));
            off += row_step;
        } while (++j < tlen);
        ampk_v4f_store8_rescale(O_arr + d, o[0], o[1], a, b, is_first); ampk_v4f_store8_rescale(O_arr + d + 8u, o[2], o[3], a, b, is_first);
    }
}
#endif

/* Outer-d register-resident 0-ULP F16 P*V tile with fused online-softmax rescale directly into O_arr. */
__attribute__((noinline)) static void attn_pv_f16_tile(const uint8_t *v_t0, uint64_t row_bytes, const float *scores, uint32_t tlen, uint32_t qc,
                             uint32_t hd, float *O_arr, const float *a_sc, const float *b_sc, int is_first, const ampk_model *probe_m, uint32_t probe_tid) {
    if (tlen == 0u || hd == 0u || qc == 0u) return;
    if (probe_m) attn_probe_leaf_sp(probe_m, probe_tid);
    size_t row_step = (size_t)row_bytes;
#if defined(__aarch64__)
    if (qc == 1u) { attn_pv_f16_qc1_neon(v_t0, row_step, scores, tlen, hd, O_arr, is_first ? 0.0f : a_sc[0], is_first ? 0.0f : b_sc[0], is_first); return; }
#endif
#if defined(AMPK_HAVE_V4)
    const float *sp[4] = {scores, (qc > 1u) ? (scores + 64u) : scores, (qc > 2u) ? (scores + 128u) : scores, (qc > 3u) ? (scores + 192u) : scores};
    for (uint32_t d = 0u; d < hd; d += 8u) {
        const uint8_t *vd = v_t0 + 2u * d; ampk_v4f z = ampk_v4f_splat(0.0f), oa[4] = {z, z, z, z}, ob[4] = {z, z, z, z};
        size_t off = 0u; uint32_t j = 0u;
        AMPK_NO_UNROLL do {
#if defined(__aarch64__)
            if (j + 2u < tlen) __builtin_prefetch(vd + off + 2u * row_step, 0, 0);
#endif
            ampk_v4f v0, v1; v4_f16x8_ld(vd + off, &v0, &v1);
            for (uint32_t ci = 0u; ci < 4u; ci++) {
                ampk_v4f ev = ampk_v4f_splat(sp[ci][j]);
                oa[ci] = ampk_v4f_add(oa[ci], ampk_v4f_mul(ev, v0)); ob[ci] = ampk_v4f_add(ob[ci], ampk_v4f_mul(ev, v1));
            }
            off += row_step;
        } while (++j < tlen);
        AMPK_NO_UNROLL for (uint32_t ci = 0u; ci < qc; ci++)
            ampk_v4f_store8_rescale(O_arr + (size_t)ci * hd + d, oa[ci], ob[ci], is_first ? 0.0f : a_sc[ci], is_first ? 0.0f : b_sc[ci], is_first);
    }
#else
    for (uint32_t d = 0u; d < hd; d++) {
        float acc[4] = {0}; size_t off = 0u;
        for (uint32_t j = 0u; j < tlen; j++, off += row_step) {
            float vd = text_f16_to_f32(ampk_load_u16(v_t0 + off + 2u * d));
            for (uint32_t ci = 0u; ci < qc; ci++) acc[ci] = acc[ci] + scores[(size_t)ci * 64u + j] * vd;
        }
        for (uint32_t ci = 0u; ci < qc; ci++) { float *dst = O_arr + (size_t)ci * hd + d; *dst = is_first ? acc[ci] : (*dst * a_sc[ci] + acc[ci] * b_sc[ci]); }
    }
#endif
}

#endif /* AMPK_TEXT_GEMM_H */
