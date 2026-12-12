/* AMPK text STEP op executor (docs/ALIEN-ML-MOBILE-DESIGN.md, Sections 5, 6.1, 6.2, 8 and 9.1).
 * 100% freestanding C11 (zero OS headers, zero libm, zero heap allocations): compiles across x86-64,
 * AArch64 (-nostdlibinc) and wasm32 (-ffreestanding), bit-identical across all tiers and thread counts. */
#include "ampk_math.h"
#include "ampk_rt_internal.h"

#if defined(__clang__)
#define AMPK_COLD_OP __attribute__((noinline, minsize))
#elif defined(__GNUC__)
#define AMPK_COLD_OP __attribute__((noinline, optimize("Os", "fp-contract=off")))
#else
#define AMPK_COLD_OP
#endif

#if defined(AMPK_X64_SIMD) || defined(__wasm_simd128__)
/* Shared pairwise 8-partial reduction for multi-token dot products. */
AMPK_COLD_OP
static void dot_mt_reduce(float p[][8], size_t mt, float *out) {
    for (size_t tk = 0; tk < mt; tk++) {
        out[tk] = ((p[tk][0] + p[tk][1]) + (p[tk][2] + p[tk][3])) +
                  ((p[tk][4] + p[tk][5]) + (p[tk][6] + p[tk][7]));
    }
}
#endif

/* Cold scalar exp + expdiff helpers so cold scalar fallbacks never duplicate exp 5x. */
AMPK_COLD_OP
static float text_exp_scalar(float x) { return ampk_exp_f32(x); }

AMPK_COLD_OP
static float text_expdiff_scalar(float a, float b) {
    if (a == b) return 1.0f;
    float d = a - b;
    if (!ampk_is_finite(d) || d <= -103.972076f) return 0.0f;
    return text_exp_scalar(d);
}

/* Single shared hot F16xF32 dot so attn_worker, matmul_rows_worker, and mt tail share one copy. */
__attribute__((noinline))
static float text_dot_f16_f32(const uint8_t *w_f16, const float *x, size_t n) {
    return ampk_dot_f16_f32(w_f16, x, n);
}

#if defined(__aarch64__)
__attribute__((noinline))
static float32x4_t text_exp_f32x4_fast(float32x4_t x) { return ampk_exp_f32x4_fast(x); }
static inline float32x4_t text_sigmoid_f32x4_fast(float32x4_t x) {
    float32x4_t neg_ax = vreinterpretq_f32_u32(vorrq_u32(vreinterpretq_u32_f32(x), vdupq_n_u32(0x80000000u)));
    float32x4_t e = text_exp_f32x4_fast(neg_ax);
    float32x4_t one = vdupq_n_f32(1.0f);
    return vdivq_f32(vbslq_f32(vcltq_f32(x, vdupq_n_f32(0.0f)), e, one), vaddq_f32(one, e));
}
#elif defined(__wasm_simd128__)
__attribute__((noinline))
static v128_t text_exp_f32x4_fast(v128_t x) { return ampk_exp_f32x4_fast(x); }
static inline v128_t text_sigmoid_f32x4_fast(v128_t x) {
    v128_t neg_ax = wasm_v128_or(x, wasm_i32x4_splat((int32_t)0x80000000u));
    v128_t e = text_exp_f32x4_fast(neg_ax);
    v128_t one = wasm_f32x4_splat(1.0f);
    return wasm_f32x4_div(wasm_v128_bitselect(e, one, wasm_f32x4_lt(x, wasm_f32x4_splat(0.0f))), wasm_f32x4_add(one, e));
}
#elif defined(AMPK_X64_SIMD)
__attribute__((noinline))
static ampk_vf32x4 text_exp_f32x4_fast(ampk_vf32x4 x) { return ampk_exp_f32x4_fast(x); }
static inline ampk_vf32x4 text_sigmoid_f32x4_fast(ampk_vf32x4 x) {
    ampk_vf32x4 neg_ax = ampk_x64_u2f(ampk_x64_f2u(x) | ampk_x64_splat_u32(0x80000000u));
    ampk_vf32x4 e = text_exp_f32x4_fast(neg_ax);
    ampk_vf32x4 one = ampk_x64_splat(1.0f);
    return ampk_x64_bsl((ampk_vu32x4)(x < ampk_x64_splat(0.0f)), e, one) / (one + e);
}
#endif

/* Shared noinline 4-wide 0-ULP in-place expdiff(sc[j], m_t) across tlen scores (zero FMA). */
__attribute__((noinline))
void ampk_expdiff_row_f32(float *sc, float m_t, uint32_t tlen) {
    uint32_t j = 0u;
#if defined(__aarch64__)
    float32x4_t vm = vdupq_n_f32(m_t);
    uint32x4_t abs_m = vdupq_n_u32(0x7FFFFFFFu), lim = vdupq_n_u32(0x42AE0000u);
    for (; j + 4u <= tlen; j += 4u) {
        float32x4_t d = vsubq_f32(vld1q_f32(sc + j), vm);
        if (__builtin_expect(vmaxvq_u32(vcgeq_u32(vandq_u32(vreinterpretq_u32_f32(d), abs_m), lim)) != 0u, 0)) {
            for (uint32_t k = 0u; k < 4u; k++) sc[j + k] = text_expdiff_scalar(sc[j + k], m_t);
            continue;
        }
        vst1q_f32(sc + j, text_exp_f32x4_fast(d));
    }
#elif defined(__wasm_simd128__)
    v128_t vm = wasm_f32x4_splat(m_t);
    v128_t abs_m = wasm_i32x4_splat(0x7FFFFFFF), lim = wasm_i32x4_splat(0x42AE0000);
    for (; j + 4u <= tlen; j += 4u) {
        v128_t d = wasm_f32x4_sub(wasm_v128_load(sc + j), vm);
        if (__builtin_expect(wasm_v128_any_true(wasm_u32x4_ge(wasm_v128_and(d, abs_m), lim)), 0)) {
            for (uint32_t k = 0u; k < 4u; k++) sc[j + k] = text_expdiff_scalar(sc[j + k], m_t);
            continue;
        }
        wasm_v128_store(sc + j, text_exp_f32x4_fast(d));
    }
#elif defined(AMPK_X64_SIMD)
    ampk_vf32x4 vm = ampk_x64_splat(m_t);
    ampk_vu32x4 abs_m = ampk_x64_splat_u32(0x7FFFFFFFu), lim = ampk_x64_splat_u32(0x42AE0000u);
    for (; j + 4u <= tlen; j += 4u) {
        ampk_vf32x4 d = ampk_x64_ld4(sc + j) - vm;
        if (__builtin_expect(ampk_x64_any_u4((ampk_vu32x4)((ampk_x64_f2u(d) & abs_m) >= lim)) != 0u, 0)) {
            for (uint32_t k = 0u; k < 4u; k++) sc[j + k] = text_expdiff_scalar(sc[j + k], m_t);
            continue;
        }
        ampk_x64_st4(sc + j, text_exp_f32x4_fast(d));
    }
#endif
    for (; j < tlen; j++) sc[j] = text_expdiff_scalar(sc[j], m_t);
}

/* Outlined 4-wide row helpers so norm/elem/head_norm/pos_embed share one compact copy. */
AMPK_COLD_OP
static void text_add_row(const float *a, const float *b, float *d, uint32_t n) { ampk_add_row_f32(a, b, d, n); }

AMPK_COLD_OP
static void text_mul_row(const float *a, const float *b, float *d, uint32_t n) { ampk_mul_row_f32(a, b, d, n); }

AMPK_COLD_OP
static void text_norm_scale_row(const float *x, const float *w, const float *b, float *dst,
                                uint32_t n, float mean, float denom, int sub_mean) {
    ampk_norm_scale_row_f32(x, w, b, dst, n, mean, denom, sub_mean);
}

/* Shared outlined 4-token 0-ULP F16xF32 dot product (tail on AArch64; 4-token SIMD on x64). */
AMPK_COLD_OP
void ampk_dot_f16_f32_mt(const uint8_t *w_f16, const float *const *x_ptrs, size_t m, size_t n, float *out) {
    if (n == 0u) { for (size_t i = 0; i < m; i++) out[i] = 0.0f; return; }
    size_t t0 = 0;
#if defined(AMPK_X64_SIMD)
    for (; t0 + 4u <= m; t0 += 4u) {
        const float *x0 = x_ptrs[t0], *x1 = x_ptrs[t0 + 1u], *x2 = x_ptrs[t0 + 2u], *x3 = x_ptrs[t0 + 3u];
        ampk_vf32x4 z = ampk_x64_splat(0.0f);
        ampk_vf32x4 a0 = z, b0 = z, a1 = z, b1 = z, a2 = z, b2 = z, a3 = z, b3 = z;
        size_t e = 0;
        for (; e + 8u <= n; e += 8u) {
            ampk_vf32x4 w0 = ampk_x64_f16x4_to_f32x4(w_f16 + 2u * e);
            ampk_vf32x4 w1 = ampk_x64_f16x4_to_f32x4(w_f16 + 2u * (e + 4u));
            a0 = a0 + w0 * ampk_x64_ld4(x0 + e); b0 = b0 + w1 * ampk_x64_ld4(x0 + e + 4u);
            a1 = a1 + w0 * ampk_x64_ld4(x1 + e); b1 = b1 + w1 * ampk_x64_ld4(x1 + e + 4u);
            a2 = a2 + w0 * ampk_x64_ld4(x2 + e); b2 = b2 + w1 * ampk_x64_ld4(x2 + e + 4u);
            a3 = a3 + w0 * ampk_x64_ld4(x3 + e); b3 = b3 + w1 * ampk_x64_ld4(x3 + e + 4u);
        }
        float p[4][8];
        ampk_x64_st4(p[0], a0); ampk_x64_st4(p[0] + 4, b0); ampk_x64_st4(p[1], a1); ampk_x64_st4(p[1] + 4, b1);
        ampk_x64_st4(p[2], a2); ampk_x64_st4(p[2] + 4, b2); ampk_x64_st4(p[3], a3); ampk_x64_st4(p[3] + 4, b3);
        for (; e < n; e++) {
            float wv = ampk_f16_to_f32(ampk_load_u16(w_f16 + 2u * e));
            p[0][e & 7u] += wv * x0[e]; p[1][e & 7u] += wv * x1[e];
            p[2][e & 7u] += wv * x2[e]; p[3][e & 7u] += wv * x3[e];
        }
        dot_mt_reduce(p, 4u, out + t0);
    }
#endif
    for (; t0 < m; t0++) out[t0] = text_dot_f16_f32(w_f16, x_ptrs[t0], n);
}

#if defined(__aarch64__)
/* Exact 8-partial pairwise reduction: ((p0+p1)+(p2+p3)) + ((p4+p5)+(p6+p7)) (Section 5.5). */
static inline float neon_reduce8(float32x4_t p03, float32x4_t p47) {
    float32x4_t a = vpaddq_f32(p03, p47), b = vpaddq_f32(a, a);
    return vgetq_lane_f32(b, 0) + vgetq_lane_f32(b, 1);
}

/* Zero-spill 4x6 NEON F16xF32 half-slice accumulator (24 register accumulators, zero FMA;
 * init_zero skips initial loads on kb==0). */
__attribute__((noinline))
static void f16_4x6_half_neon(const uint8_t *w0, const uint8_t *w1, const uint8_t *w2, const uint8_t *w3,
                              const float *const x[6], size_t e0, size_t e_end, float acc[24][4], int init_zero) {
    float32x4_t zf = vdupq_n_f32(0.0f);
    float32x4_t c00 = init_zero ? zf : vld1q_f32(acc[0]),  c01 = init_zero ? zf : vld1q_f32(acc[1]),  c02 = init_zero ? zf : vld1q_f32(acc[2]);
    float32x4_t c03 = init_zero ? zf : vld1q_f32(acc[3]),  c04 = init_zero ? zf : vld1q_f32(acc[4]),  c05 = init_zero ? zf : vld1q_f32(acc[5]);
    float32x4_t c10 = init_zero ? zf : vld1q_f32(acc[6]),  c11 = init_zero ? zf : vld1q_f32(acc[7]),  c12 = init_zero ? zf : vld1q_f32(acc[8]);
    float32x4_t c13 = init_zero ? zf : vld1q_f32(acc[9]),  c14 = init_zero ? zf : vld1q_f32(acc[10]), c15 = init_zero ? zf : vld1q_f32(acc[11]);
    float32x4_t c20 = init_zero ? zf : vld1q_f32(acc[12]), c21 = init_zero ? zf : vld1q_f32(acc[13]), c22 = init_zero ? zf : vld1q_f32(acc[14]);
    float32x4_t c23 = init_zero ? zf : vld1q_f32(acc[15]), c24 = init_zero ? zf : vld1q_f32(acc[16]), c25 = init_zero ? zf : vld1q_f32(acc[17]);
    float32x4_t c30 = init_zero ? zf : vld1q_f32(acc[18]), c31 = init_zero ? zf : vld1q_f32(acc[19]), c32 = init_zero ? zf : vld1q_f32(acc[20]);
    float32x4_t c33 = init_zero ? zf : vld1q_f32(acc[21]), c34 = init_zero ? zf : vld1q_f32(acc[22]), c35 = init_zero ? zf : vld1q_f32(acc[23]);
    const float *x0 = x[0], *x1 = x[1], *x2 = x[2], *x3 = x[3], *x4 = x[4], *x5 = x[5];
#if defined(__clang__)
#pragma clang loop unroll(disable)
#endif
    for (size_t e = e0; e < e_end; e += 8u) {
        float32x4_t vw0 = ampk_neon_f16x4_to_f32x4(w0 + 2u * e), vw1 = ampk_neon_f16x4_to_f32x4(w1 + 2u * e);
        float32x4_t vw2 = ampk_neon_f16x4_to_f32x4(w2 + 2u * e), vw3 = ampk_neon_f16x4_to_f32x4(w3 + 2u * e);
        float32x4_t vx = vld1q_f32(x0 + e);
        c00 = vaddq_f32(c00, vmulq_f32(vw0, vx)); c10 = vaddq_f32(c10, vmulq_f32(vw1, vx)); c20 = vaddq_f32(c20, vmulq_f32(vw2, vx)); c30 = vaddq_f32(c30, vmulq_f32(vw3, vx));
        vx = vld1q_f32(x1 + e);
        c01 = vaddq_f32(c01, vmulq_f32(vw0, vx)); c11 = vaddq_f32(c11, vmulq_f32(vw1, vx)); c21 = vaddq_f32(c21, vmulq_f32(vw2, vx)); c31 = vaddq_f32(c31, vmulq_f32(vw3, vx));
        vx = vld1q_f32(x2 + e);
        c02 = vaddq_f32(c02, vmulq_f32(vw0, vx)); c12 = vaddq_f32(c12, vmulq_f32(vw1, vx)); c22 = vaddq_f32(c22, vmulq_f32(vw2, vx)); c32 = vaddq_f32(c32, vmulq_f32(vw3, vx));
        vx = vld1q_f32(x3 + e);
        c03 = vaddq_f32(c03, vmulq_f32(vw0, vx)); c13 = vaddq_f32(c13, vmulq_f32(vw1, vx)); c23 = vaddq_f32(c23, vmulq_f32(vw2, vx)); c33 = vaddq_f32(c33, vmulq_f32(vw3, vx));
        vx = vld1q_f32(x4 + e);
        c04 = vaddq_f32(c04, vmulq_f32(vw0, vx)); c14 = vaddq_f32(c14, vmulq_f32(vw1, vx)); c24 = vaddq_f32(c24, vmulq_f32(vw2, vx)); c34 = vaddq_f32(c34, vmulq_f32(vw3, vx));
        vx = vld1q_f32(x5 + e);
        c05 = vaddq_f32(c05, vmulq_f32(vw0, vx)); c15 = vaddq_f32(c15, vmulq_f32(vw1, vx)); c25 = vaddq_f32(c25, vmulq_f32(vw2, vx)); c35 = vaddq_f32(c35, vmulq_f32(vw3, vx));
    }
    vst1q_f32(acc[0],  c00); vst1q_f32(acc[1],  c01); vst1q_f32(acc[2],  c02); vst1q_f32(acc[3],  c03); vst1q_f32(acc[4],  c04); vst1q_f32(acc[5],  c05);
    vst1q_f32(acc[6],  c10); vst1q_f32(acc[7],  c11); vst1q_f32(acc[8],  c12); vst1q_f32(acc[9],  c13); vst1q_f32(acc[10], c14); vst1q_f32(acc[11], c15);
    vst1q_f32(acc[12], c20); vst1q_f32(acc[13], c21); vst1q_f32(acc[14], c22); vst1q_f32(acc[15], c23); vst1q_f32(acc[16], c24); vst1q_f32(acc[17], c25);
    vst1q_f32(acc[18], c30); vst1q_f32(acc[19], c31); vst1q_f32(acc[20], c32); vst1q_f32(acc[21], c33); vst1q_f32(acc[22], c34); vst1q_f32(acc[23], c35);
}

/* 0-ULP bit-exact 4-row x 6-token F16xF32 GEMM tile (writes out[r * 6 + t], K-tiled at 256). */
AMPK_COLD_OP
static void dot_f16_f32_4x6_neon(const uint8_t *w_base, size_t w_stride, const float *const x_ptrs[6],
                                 size_t n, float out[24]) {
    if (n == 0u) { for (int i = 0; i < 24; i++) out[i] = 0.0f; return; }
    const uint8_t *w0 = w_base, *w1 = w_base + w_stride, *w2 = w1 + w_stride, *w3 = w2 + w_stride;
    float pa[24][4], pb[24][4];
    size_t n_vec = n & ~(size_t)7u;
    if (n_vec == 0u) { AMPK_MEMSET(pa, 0, sizeof(pa)); AMPK_MEMSET(pb, 0, sizeof(pb)); }
    for (size_t kb = 0u; kb < n_vec; kb += 256u) {
        size_t ke = (n_vec - kb < 256u) ? n_vec : (kb + 256u);
        f16_4x6_half_neon(w0, w1, w2, w3, x_ptrs, kb, ke, pa, kb == 0u);
        f16_4x6_half_neon(w0, w1, w2, w3, x_ptrs, kb + 4u, ke, pb, kb == 0u);
    }
    if (__builtin_expect(n_vec < n, 0)) {
        const uint8_t *ws[4] = {w0, w1, w2, w3};
        for (size_t e = n_vec; e < n; e++) {
            size_t lane = e & 7u;
            for (int r = 0; r < 4; r++) {
                float wv = ampk_neon_f16_to_f32(ampk_load_u16(ws[r] + 2u * e));
                for (int tk = 0; tk < 6; tk++) {
                    if (lane < 4u) pa[r * 6 + tk][lane] += wv * x_ptrs[tk][e];
                    else pb[r * 6 + tk][lane - 4u] += wv * x_ptrs[tk][e];
                }
            }
        }
    }
#if defined(__clang__)
#pragma clang loop unroll(disable)
#endif
    for (int i = 0; i < 24; i++) out[i] = neon_reduce8(vld1q_f32(pa[i]), vld1q_f32(pb[i]));
}

/* Zero-spill 4x4 NEON F32 half-slice accumulator (16 register accumulators, zero FMA;
 * init_zero skips initial loads on kb==0). */
__attribute__((noinline))
static void f32_4x4_half_neon(const float *w0, const float *w1, const float *w2, const float *w3,
                              const float *x0, const float *x1, const float *x2, const float *x3,
                              size_t e0, size_t e_end, float acc[16][4], int init_zero) {
    float32x4_t zf = vdupq_n_f32(0.0f);
    float32x4_t c00 = init_zero ? zf : vld1q_f32(acc[0]),  c01 = init_zero ? zf : vld1q_f32(acc[1]),  c02 = init_zero ? zf : vld1q_f32(acc[2]),  c03 = init_zero ? zf : vld1q_f32(acc[3]);
    float32x4_t c10 = init_zero ? zf : vld1q_f32(acc[4]),  c11 = init_zero ? zf : vld1q_f32(acc[5]),  c12 = init_zero ? zf : vld1q_f32(acc[6]),  c13 = init_zero ? zf : vld1q_f32(acc[7]);
    float32x4_t c20 = init_zero ? zf : vld1q_f32(acc[8]),  c21 = init_zero ? zf : vld1q_f32(acc[9]),  c22 = init_zero ? zf : vld1q_f32(acc[10]), c23 = init_zero ? zf : vld1q_f32(acc[11]);
    float32x4_t c30 = init_zero ? zf : vld1q_f32(acc[12]), c31 = init_zero ? zf : vld1q_f32(acc[13]), c32 = init_zero ? zf : vld1q_f32(acc[14]), c33 = init_zero ? zf : vld1q_f32(acc[15]);
#if defined(__clang__)
#pragma clang loop unroll(disable)
#endif
    for (size_t e = e0; e < e_end; e += 8u) {
        float32x4_t vx0 = vld1q_f32(x0 + e), vx1 = vld1q_f32(x1 + e), vx2 = vld1q_f32(x2 + e), vx3 = vld1q_f32(x3 + e);
        float32x4_t vw0 = vld1q_f32(w0 + e), vw1 = vld1q_f32(w1 + e), vw2 = vld1q_f32(w2 + e), vw3 = vld1q_f32(w3 + e);
        c00 = vaddq_f32(c00, vmulq_f32(vw0, vx0)); c01 = vaddq_f32(c01, vmulq_f32(vw0, vx1)); c02 = vaddq_f32(c02, vmulq_f32(vw0, vx2)); c03 = vaddq_f32(c03, vmulq_f32(vw0, vx3));
        c10 = vaddq_f32(c10, vmulq_f32(vw1, vx0)); c11 = vaddq_f32(c11, vmulq_f32(vw1, vx1)); c12 = vaddq_f32(c12, vmulq_f32(vw1, vx2)); c13 = vaddq_f32(c13, vmulq_f32(vw1, vx3));
        c20 = vaddq_f32(c20, vmulq_f32(vw2, vx0)); c21 = vaddq_f32(c21, vmulq_f32(vw2, vx1)); c22 = vaddq_f32(c22, vmulq_f32(vw2, vx2)); c23 = vaddq_f32(c23, vmulq_f32(vw2, vx3));
        c30 = vaddq_f32(c30, vmulq_f32(vw3, vx0)); c31 = vaddq_f32(c31, vmulq_f32(vw3, vx1)); c32 = vaddq_f32(c32, vmulq_f32(vw3, vx2)); c33 = vaddq_f32(c33, vmulq_f32(vw3, vx3));
    }
    vst1q_f32(acc[0],  c00); vst1q_f32(acc[1],  c01); vst1q_f32(acc[2],  c02); vst1q_f32(acc[3],  c03);
    vst1q_f32(acc[4],  c10); vst1q_f32(acc[5],  c11); vst1q_f32(acc[6],  c12); vst1q_f32(acc[7],  c13);
    vst1q_f32(acc[8],  c20); vst1q_f32(acc[9],  c21); vst1q_f32(acc[10], c22); vst1q_f32(acc[11], c23);
    vst1q_f32(acc[12], c30); vst1q_f32(acc[13], c31); vst1q_f32(acc[14], c32); vst1q_f32(acc[15], c33);
}
#elif defined(AMPK_X64_SIMD)
/* Zero-spill 2x3 x86-64 half-slice accumulator (6 XMM accumulators + 3 acts + 2 weights <= 16 XMM). */
__attribute__((noinline))
static void f16_2x3_half_x64(const uint8_t *w0, const uint8_t *w1,
                             const float *x0, const float *x1, const float *x2,
                             size_t e0, size_t e_end, float acc[6][4]) {
    ampk_vf32x4 c00 = ampk_x64_ld4(acc[0]), c01 = ampk_x64_ld4(acc[1]), c02 = ampk_x64_ld4(acc[2]);
    ampk_vf32x4 c10 = ampk_x64_ld4(acc[3]), c11 = ampk_x64_ld4(acc[4]), c12 = ampk_x64_ld4(acc[5]);
#if defined(__clang__)
#pragma clang loop unroll(disable)
#endif
    for (size_t e = e0; e < e_end; e += 8u) {
        ampk_vf32x4 vx0 = ampk_x64_ld4(x0 + e), vx1 = ampk_x64_ld4(x1 + e), vx2 = ampk_x64_ld4(x2 + e);
        ampk_vf32x4 vw0 = ampk_x64_f16x4_to_f32x4(w0 + 2u * e);
        c00 = c00 + vw0 * vx0; c01 = c01 + vw0 * vx1; c02 = c02 + vw0 * vx2;
        ampk_vf32x4 vw1 = ampk_x64_f16x4_to_f32x4(w1 + 2u * e);
        c10 = c10 + vw1 * vx0; c11 = c11 + vw1 * vx1; c12 = c12 + vw1 * vx2;
    }
    ampk_x64_st4(acc[0], c00); ampk_x64_st4(acc[1], c01); ampk_x64_st4(acc[2], c02);
    ampk_x64_st4(acc[3], c10); ampk_x64_st4(acc[4], c11); ampk_x64_st4(acc[5], c12);
}
#elif defined(__wasm_simd128__)
/* 4x3 Wasm32 SIMD128 F16xF32 accumulator (1 f16x8 check per 8 weights, 3x weight & 4x act reuse). */
__attribute__((noinline))
static void f16_4x3_body_wasm(const uint8_t *w0, const uint8_t *w1, const uint8_t *w2, const uint8_t *w3,
                              const float *x0, const float *x1, const float *x2,
                              size_t n_vec, float pa[12][4], float pb[12][4]) {
    v128_t z = wasm_f32x4_splat(0.0f);
    v128_t a00 = z, b00 = z, a01 = z, b01 = z, a02 = z, b02 = z;
    v128_t a10 = z, b10 = z, a11 = z, b11 = z, a12 = z, b12 = z;
    v128_t a20 = z, b20 = z, a21 = z, b21 = z, a22 = z, b22 = z;
    v128_t a30 = z, b30 = z, a31 = z, b31 = z, a32 = z, b32 = z;
    for (size_t e = 0u; e < n_vec; e += 8u) {
        v128_t x0a = wasm_v128_load(x0 + e), x0b = wasm_v128_load(x0 + e + 4u);
        v128_t x1a = wasm_v128_load(x1 + e), x1b = wasm_v128_load(x1 + e + 4u);
        v128_t x2a = wasm_v128_load(x2 + e), x2b = wasm_v128_load(x2 + e + 4u);
        v128_t wa, wb;
        ampk_wasm_f16x8_to_f32x4x2(w0 + 2u * e, &wa, &wb);
        a00 = wasm_f32x4_add(a00, wasm_f32x4_mul(wa, x0a)); b00 = wasm_f32x4_add(b00, wasm_f32x4_mul(wb, x0b));
        a01 = wasm_f32x4_add(a01, wasm_f32x4_mul(wa, x1a)); b01 = wasm_f32x4_add(b01, wasm_f32x4_mul(wb, x1b));
        a02 = wasm_f32x4_add(a02, wasm_f32x4_mul(wa, x2a)); b02 = wasm_f32x4_add(b02, wasm_f32x4_mul(wb, x2b));
        ampk_wasm_f16x8_to_f32x4x2(w1 + 2u * e, &wa, &wb);
        a10 = wasm_f32x4_add(a10, wasm_f32x4_mul(wa, x0a)); b10 = wasm_f32x4_add(b10, wasm_f32x4_mul(wb, x0b));
        a11 = wasm_f32x4_add(a11, wasm_f32x4_mul(wa, x1a)); b11 = wasm_f32x4_add(b11, wasm_f32x4_mul(wb, x1b));
        a12 = wasm_f32x4_add(a12, wasm_f32x4_mul(wa, x2a)); b12 = wasm_f32x4_add(b12, wasm_f32x4_mul(wb, x2b));
        ampk_wasm_f16x8_to_f32x4x2(w2 + 2u * e, &wa, &wb);
        a20 = wasm_f32x4_add(a20, wasm_f32x4_mul(wa, x0a)); b20 = wasm_f32x4_add(b20, wasm_f32x4_mul(wb, x0b));
        a21 = wasm_f32x4_add(a21, wasm_f32x4_mul(wa, x1a)); b21 = wasm_f32x4_add(b21, wasm_f32x4_mul(wb, x1b));
        a22 = wasm_f32x4_add(a22, wasm_f32x4_mul(wa, x2a)); b22 = wasm_f32x4_add(b22, wasm_f32x4_mul(wb, x2b));
        ampk_wasm_f16x8_to_f32x4x2(w3 + 2u * e, &wa, &wb);
        a30 = wasm_f32x4_add(a30, wasm_f32x4_mul(wa, x0a)); b30 = wasm_f32x4_add(b30, wasm_f32x4_mul(wb, x0b));
        a31 = wasm_f32x4_add(a31, wasm_f32x4_mul(wa, x1a)); b31 = wasm_f32x4_add(b31, wasm_f32x4_mul(wb, x1b));
        a32 = wasm_f32x4_add(a32, wasm_f32x4_mul(wa, x2a)); b32 = wasm_f32x4_add(b32, wasm_f32x4_mul(wb, x2b));
    }
    wasm_v128_store(pa[0], a00); wasm_v128_store(pb[0], b00); wasm_v128_store(pa[1], a01); wasm_v128_store(pb[1], b01);
    wasm_v128_store(pa[2], a02); wasm_v128_store(pb[2], b02); wasm_v128_store(pa[3], a10); wasm_v128_store(pb[3], b10);
    wasm_v128_store(pa[4], a11); wasm_v128_store(pb[4], b11); wasm_v128_store(pa[5], a12); wasm_v128_store(pb[5], b12);
    wasm_v128_store(pa[6], a20); wasm_v128_store(pb[6], b20); wasm_v128_store(pa[7], a21); wasm_v128_store(pb[7], b21);
    wasm_v128_store(pa[8], a22); wasm_v128_store(pb[8], b22); wasm_v128_store(pa[9], a30); wasm_v128_store(pb[9], b30);
    wasm_v128_store(pa[10], a31); wasm_v128_store(pb[10], b31); wasm_v128_store(pa[11], a32); wasm_v128_store(pb[11], b32);
}
#endif

/* 0-ULP bit-exact 4-row x 3-token F16xF32 GEMM tile (Section 5.5 8-partial order, zero FMA). */
AMPK_COLD_OP
void ampk_dot_f16_f32_4x3(const uint8_t *w_base, size_t w_stride, const float *const x_ptrs[3], size_t n, float out[12]) {
    if (n == 0u) { for (int i = 0; i < 12; i++) out[i] = 0.0f; return; }
#if defined(__aarch64__)
    const float *x6[6] = {x_ptrs[0], x_ptrs[1], x_ptrs[2], x_ptrs[0], x_ptrs[1], x_ptrs[2]};
    float y24[24];
    dot_f16_f32_4x6_neon(w_base, w_stride, x6, n, y24);
    for (int r = 0; r < 4; r++) { out[r * 3] = y24[r * 6]; out[r * 3 + 1] = y24[r * 6 + 1]; out[r * 3 + 2] = y24[r * 6 + 2]; }
#elif defined(AMPK_X64_SIMD) || defined(__wasm_simd128__)
    const uint8_t *w0 = w_base, *w1 = w_base + w_stride, *w2 = w1 + w_stride, *w3 = w2 + w_stride;
    const float *x0 = x_ptrs[0], *x1 = x_ptrs[1], *x2 = x_ptrs[2];
    float pa[12][4], pb[12][4];
    AMPK_MEMSET(pa, 0, sizeof(pa)); AMPK_MEMSET(pb, 0, sizeof(pb));
    size_t n_vec = n & ~(size_t)7u;
#if defined(AMPK_X64_SIMD)
    for (size_t kb = 0u; kb < n_vec; kb += 256u) {
        size_t ke = (n_vec - kb < 256u) ? n_vec : (kb + 256u);
        f16_2x3_half_x64(w0, w1, x0, x1, x2, kb, ke, pa);
        f16_2x3_half_x64(w0, w1, x0, x1, x2, kb + 4u, ke, pb);
        f16_2x3_half_x64(w2, w3, x0, x1, x2, kb, ke, pa + 6);
        f16_2x3_half_x64(w2, w3, x0, x1, x2, kb + 4u, ke, pb + 6);
    }
#else
    f16_4x3_body_wasm(w0, w1, w2, w3, x0, x1, x2, n_vec, pa, pb);
#endif
    float p[12][8];
    for (int i = 0; i < 12; i++) { AMPK_MEMCPY(p[i], pa[i], 16); AMPK_MEMCPY(p[i] + 4, pb[i], 16); }
    if (n_vec < n) {
        const uint8_t *ws[4] = {w0, w1, w2, w3};
        for (size_t e = n_vec; e < n; e++) {
            size_t lane = e & 7u;
            for (int r = 0; r < 4; r++) {
                float wv = ampk_f16_to_f32(ampk_load_u16(ws[r] + 2u * e));
                p[r * 3 + 0][lane] += wv * x0[e]; p[r * 3 + 1][lane] += wv * x1[e]; p[r * 3 + 2][lane] += wv * x2[e];
            }
        }
    }
    dot_mt_reduce(p, 12u, out);
#else
    for (int r = 0; r < 4; r++) {
        for (int t = 0; t < 3; t++) out[r * 3 + t] = ampk_dot_f16_f32(w_base + (size_t)r * w_stride, x_ptrs[t], n);
    }
#endif
}

/* Shared outlined 4-token 0-ULP F32xF32 dot product: tail path (hot 4x4 runs via ampk_dot_f32_4x4). */
AMPK_COLD_OP
void ampk_dot_f32_mt(const float *w, const float *const *x_ptrs, size_t m, size_t n, float *out) {
    if (n == 0u) { for (size_t i = 0; i < m; i++) out[i] = 0.0f; return; }
    size_t t0 = 0;
#if defined(AMPK_X64_SIMD)
    for (; t0 + 4u <= m; t0 += 4u) {
        const float *x0 = x_ptrs[t0], *x1 = x_ptrs[t0 + 1u], *x2 = x_ptrs[t0 + 2u], *x3 = x_ptrs[t0 + 3u];
        ampk_vf32x4 z = ampk_x64_splat(0.0f);
        ampk_vf32x4 a0 = z, b0 = z, a1 = z, b1 = z, a2 = z, b2 = z, a3 = z, b3 = z;
        size_t e = 0;
        for (; e + 8u <= n; e += 8u) {
            ampk_vf32x4 w0 = ampk_x64_ld4(w + e), w1 = ampk_x64_ld4(w + e + 4u);
            a0 = a0 + w0 * ampk_x64_ld4(x0 + e); b0 = b0 + w1 * ampk_x64_ld4(x0 + e + 4u);
            a1 = a1 + w0 * ampk_x64_ld4(x1 + e); b1 = b1 + w1 * ampk_x64_ld4(x1 + e + 4u);
            a2 = a2 + w0 * ampk_x64_ld4(x2 + e); b2 = b2 + w1 * ampk_x64_ld4(x2 + e + 4u);
            a3 = a3 + w0 * ampk_x64_ld4(x3 + e); b3 = b3 + w1 * ampk_x64_ld4(x3 + e + 4u);
        }
        float p[4][8];
        ampk_x64_st4(p[0], a0); ampk_x64_st4(p[0] + 4, b0); ampk_x64_st4(p[1], a1); ampk_x64_st4(p[1] + 4, b1);
        ampk_x64_st4(p[2], a2); ampk_x64_st4(p[2] + 4, b2); ampk_x64_st4(p[3], a3); ampk_x64_st4(p[3] + 4, b3);
        for (; e < n; e++) {
            float wv = w[e];
            p[0][e & 7u] += wv * x0[e]; p[1][e & 7u] += wv * x1[e];
            p[2][e & 7u] += wv * x2[e]; p[3][e & 7u] += wv * x3[e];
        }
        dot_mt_reduce(p, 4u, out + t0);
    }
#endif
    for (; t0 < m; t0++) {
#if defined(__aarch64__)
        out[t0] = ampk_dot_f32_neon(w, x_ptrs[t0], n);
#else
        float p[8] = {0.0f, 0.0f, 0.0f, 0.0f, 0.0f, 0.0f, 0.0f, 0.0f};
        const float *xt = x_ptrs[t0];
        for (size_t e = 0; e < n; e++) p[e & 7u] += w[e] * xt[e];
        out[t0] = ((p[0] + p[1]) + (p[2] + p[3])) + ((p[4] + p[5]) + (p[6] + p[7]));
#endif
    }
}

/* 0-ULP bit-exact 4-row x 4-token F32xF32 GEMM tile (Section 5.5 8-partial order, zero FMA).
 * Writes out[r * 4 + t] for r in 0..3, t in 0..3; shared by FULL_ATTN Q*K^T and CONV1D. */
AMPK_COLD_OP
void ampk_dot_f32_4x4(const float *const w_ptrs[4], const float *const x_ptrs[4], size_t n, float out[16]) {
    if (n == 0u) { for (int i = 0; i < 16; i++) out[i] = 0.0f; return; }
#if defined(__aarch64__)
    const float *w0 = w_ptrs[0], *w1 = w_ptrs[1], *w2 = w_ptrs[2], *w3 = w_ptrs[3];
    const float *x0 = x_ptrs[0], *x1 = x_ptrs[1], *x2 = x_ptrs[2], *x3 = x_ptrs[3];
    float pa[16][4], pb[16][4];
    size_t n_vec = n & ~(size_t)7u;
    if (n_vec == 0u) { AMPK_MEMSET(pa, 0, sizeof(pa)); AMPK_MEMSET(pb, 0, sizeof(pb)); }
    for (size_t kb = 0u; kb < n_vec; kb += 256u) {
        size_t ke = (n_vec - kb < 256u) ? n_vec : (kb + 256u);
        f32_4x4_half_neon(w0, w1, w2, w3, x0, x1, x2, x3, kb, ke, pa, kb == 0u);
        f32_4x4_half_neon(w0, w1, w2, w3, x0, x1, x2, x3, kb + 4u, ke, pb, kb == 0u);
    }
    if (__builtin_expect(n_vec < n, 0)) {
        for (size_t e = n_vec; e < n; e++) {
            size_t lane = e & 7u;
            for (int r = 0; r < 4; r++) {
                float wv = w_ptrs[r][e];
                for (int tk = 0; tk < 4; tk++) {
                    if (lane < 4u) pa[r * 4 + tk][lane] += wv * x_ptrs[tk][e];
                    else pb[r * 4 + tk][lane - 4u] += wv * x_ptrs[tk][e];
                }
            }
        }
    }
#if defined(__clang__)
#pragma clang loop unroll(disable)
#endif
    for (int i = 0; i < 16; i++) out[i] = neon_reduce8(vld1q_f32(pa[i]), vld1q_f32(pb[i]));
#else
    for (int r = 0; r < 4; r++) ampk_dot_f32_mt(w_ptrs[r], x_ptrs, 4u, n, out + r * 4);
#endif
}

/* Resolve a validated tensor view `vid` (including layout-0 row slices). */
AMPK_COLD_OP
void ampk_view_ten(const ampk_model *m, uint32_t vid, ampk_ten_ref *out) {
    uint32_t np = ampk_le32(m->plan_sec + AMPK_P_PROGRAMS);
    const uint8_t *v = m->plan_sec + AMPK_PLAN_HEADER + 16ull * np + 32ull * vid;
    uint32_t tid = ampk_le32(v + AMPK_V_TARGET) & ~AMPK_VIEW_TENSOR;
    const uint8_t *e = m->tensors_sec + AMPK_TENSORS_HEADER + 64ull * tid;
    out->dt = ampk_le16(e + 4);
    out->layout = ampk_le16(e + 6);
    out->d0 = ampk_le32(e + 16);
    out->rows = ampk_le32(v + AMPK_V_ROWS);
    uint64_t qoff = ampk_le64(e + 32);
    uint64_t soff = ampk_le64(e + 48);
    uint64_t voff = (out->layout == AMPK_LAYOUT_GGUF) ? ampk_le64(v + AMPK_V_OFFSET) : 0u;
    out->q = m->weights_base + qoff + voff;
    out->s = m->weights_base + soff;
}

#define view_buf_row ampk_view_buf_row
#define view_ten ampk_view_ten
#define ten_ref ampk_ten_ref

/* Dequantize one Q4_K or Q6_K row (Layout 0 or Layout 3) into dst[0..k-1] (Section 5.3). */
AMPK_COLD_OP
static void dequant_row_k(const ten_ref *t, uint32_t r, float *dst) {
    uint32_t nb = t->d0 / 256u;
    int l3 = (t->layout == AMPK_LAYOUT_SPLIT);
    for (uint32_t s = 0; s < nb; s++) {
        uint64_t sb = (uint64_t)r * nb + s;
        float *out = dst + 256u * s;
        if (t->dt == AMPK_DT_Q4_K) {
            const uint8_t *hb = l3 ? (t->s + sb * AMPK_Q4_K_HDR_BYTES) : (t->q + sb * AMPK_Q4_K_BYTES);
            const uint8_t *qb = l3 ? (t->q + sb * AMPK_Q4_K_Q_BYTES) : (hb + 16u);
            float d = ampk_f16_to_f32(ampk_load_u16(hb));
            float dmin = ampk_f16_to_f32(ampk_load_u16(hb + 2u));
            for (unsigned p = 0; p < 4u; p++) {
                int32_t sc0, m0, sc1, m1;
                ampk_q4_k_decode_sc_m(hb + 4u, 2u * p, &sc0, &m0);
                ampk_q4_k_decode_sc_m(hb + 4u, 2u * p + 1u, &sc1, &m1);
                float d0 = d * (float)sc0, mn0 = dmin * (float)m0;
                float d1 = d * (float)sc1, mn1 = dmin * (float)m1;
                const uint8_t *qp = qb + p * 32u;
                for (uint32_t j = 0; j < 32u; j++) {
                    out[64u * p + j] = d0 * (float)(qp[j] & 15u) - mn0;
                    out[64u * p + 32u + j] = d1 * (float)(qp[j] >> 4) - mn1;
                }
            }
        } else {
            const uint8_t *qb = l3 ? (t->q + sb * AMPK_Q6_K_Q_BYTES) : (t->q + sb * AMPK_Q6_K_BYTES);
            const uint8_t *hb = l3 ? (t->s + sb * AMPK_Q6_K_HDR_BYTES) : (qb + 192u);
            float d = ampk_f16_to_f32(ampk_load_u16(hb + 16u));
            for (unsigned half = 0; half < 2u; half++) {
                const uint8_t *ql = qb + half * 64u, *qh = qb + 128u + half * 32u, *sc = hb + half * 8u;
                float *oh = out + half * 128u;
                for (uint32_t l = 0; l < 32u; l++) {
                    uint32_t is = l >> 4;
                    for (uint32_t g = 0u; g < 4u; g++) {
                        uint8_t lb = ql[l + ((g & 1u) << 5)];
                        uint32_t lo = (g >= 2u) ? (lb >> 4) : (lb & 0x0Fu);
                        int32_t qv = (int32_t)(lo | (((qh[l] >> (g * 2u)) & 3u) << 4)) - 32;
                        oh[l + g * 32u] = (d * (float)(int8_t)sc[is + g * 2u]) * (float)qv;
                    }
                }
            }
        }
    }
}

/* Dequantize a single row `r` of an embedding/weight tensor (F32, F16, Q8_0, Q4_0, Q4_K, Q6_K; layouts 0..3). */
AMPK_COLD_OP
static int dequant_row(const ten_ref *t, uint32_t r, float *dst) {
    uint32_t k = t->d0;
    if (t->dt == AMPK_DT_F32) {
        if (t->layout != AMPK_LAYOUT_GGUF) return AMPK_ERR_UNSUPPORTED;
        AMPK_MEMCPY(dst, t->q + (uint64_t)r * 4u * k, (size_t)k * 4u);
        return AMPK_OK;
    }
    if (t->dt == AMPK_DT_F16) {
        if (t->layout != AMPK_LAYOUT_GGUF) return AMPK_ERR_UNSUPPORTED;
        const uint8_t *p = t->q + (uint64_t)r * 2u * k;
        for (uint32_t j = 0; j < k; j++) dst[j] = ampk_f16_to_f32(ampk_load_u16(p + 2u * j));
        return AMPK_OK;
    }
    if (t->dt == AMPK_DT_Q4_K || t->dt == AMPK_DT_Q6_K) {
        if (t->layout != AMPK_LAYOUT_GGUF && t->layout != AMPK_LAYOUT_SPLIT) return AMPK_ERR_UNSUPPORTED;
        dequant_row_k(t, r, dst);
        return AMPK_OK;
    }
    uint32_t nb = k / 32u;
    if (t->dt == AMPK_DT_Q8_0 || t->dt == AMPK_DT_Q4_0) {
        if (t->layout != AMPK_LAYOUT_GGUF && t->layout != AMPK_LAYOUT_I4 && t->layout != AMPK_LAYOUT_I8) {
            return AMPK_ERR_UNSUPPORTED;
        }
        int is_q4 = (t->dt == AMPK_DT_Q4_0), l0 = (t->layout == AMPK_LAYOUT_GGUF);
        uint32_t qb = is_q4 ? 16u : 32u;
        uint32_t rf = l0 ? 1u : ((t->layout == AMPK_LAYOUT_I4) ? 4u : 8u);
        uint32_t cw = (t->layout == AMPK_LAYOUT_I8) ? 8u : qb;
        uint32_t rg = r / rf, lane = r % rf;
        for (uint32_t b = 0; b < nb; b++) {
            uint64_t gblk = (uint64_t)rg * nb + b;
            const uint8_t *blk0 = t->q + gblk * (qb + 2u);
            float d = ampk_f16_to_f32(ampk_load_u16(l0 ? blk0 : (t->s + (gblk * rf + lane) * 2u)));
            const uint8_t *qbase = l0 ? (blk0 + 2u) : (t->q + gblk * rf * qb);
            for (uint32_t ch = 0; ch < qb / cw; ch++) {
                const uint8_t *ql = qbase + ((uint64_t)ch * rf + lane) * cw;
                for (uint32_t j = 0; j < cw; j++) {
                    if (is_q4) {
                        uint8_t raw = l0 ? ql[j] : (uint8_t)(ql[j] ^ 0x88u);
                        dst[32u * b + ch * cw + j] = d * (float)((int32_t)(raw & 15u) - 8);
                        dst[32u * b + 16u + ch * cw + j] = d * (float)((int32_t)(raw >> 4) - 8);
                    } else {
                        dst[32u * b + ch * cw + j] = d * (float)(int8_t)ql[j];
                    }
                }
            }
        }
        return AMPK_OK;
    }
    return AMPK_ERR_UNSUPPORTED;
}

/* Op 1: EMBED. Checks every token id against vocab before gathering. */
AMPK_COLD_OP
static int exec_embed(const ampk_model *m, const uint32_t *v, uint32_t n) {
    ten_ref wt;
    view_ten(m, v[0], &wt);
    for (uint32_t r = 0; r < n; r++) {
        int32_t tok;
        AMPK_MEMCPY(&tok, view_buf_row(m, v[1], r), 4);
        if (tok < 0 || (uint32_t)tok >= wt.rows) return AMPK_ERR_ARG;
        int rc = dequant_row(&wt, (uint32_t)tok, (float *)(void *)view_buf_row(m, v[2], r));
        if (rc != AMPK_OK) return rc;
    }
    return AMPK_OK;
}

typedef struct { const ampk_model *m; uint32_t op, v_in, v_out; const float *w, *b; uint32_t dim; float eps; int quant32, quant256; } norm_ctx;

/* Parallel row worker for RMSNORM and LAYERNORM (4-wide SIMD, 0-ULP bit-exact across 1..N threads). */
AMPK_COLD_OP
static int norm_worker(void *p, uint32_t tid, uint32_t begin, uint32_t end) {
    (void)tid;
    const norm_ctx *c = (const norm_ctx *)p;
    const ampk_model *m = c->m;
    float inv_d = 1.0f / (float)c->dim;
    int is_ln = (c->op == AMPK_OP_LAYERNORM);
    for (uint32_t r = begin; r < end; r++) {
        const float *x = (const float *)(const void *)view_buf_row(m, c->v_in, r);
        uint8_t *dst_u8 = view_buf_row(m, c->v_out, r);
        float mean = 0.0f;
        float var = 0.0f;
        if (is_ln) {
            mean = ampk_sum_f32(x, c->dim) * inv_d;
            var = ampk_sum_sq_diff_f32(x, mean, c->dim) * inv_d;
        } else {
            var = ampk_sum_sq_f32(x, c->dim) * inv_d;
        }
        float ve = var + c->eps;
        if (!ampk_is_finite(ve)) return AMPK_ERR_NONFINITE;
        float denom = ampk_sqrt_f32(ve);
        if (!c->quant32 && !c->quant256) {
            text_norm_scale_row(x, c->w, c->b, (float *)(void *)dst_u8, c->dim, mean, denom, is_ln);
        } else {
            uint32_t bsz = c->quant32 ? 32u : 256u;
            uint32_t obytes = c->quant32 ? AMPK_A8_32_BYTES : AMPK_A8_256_BYTES;
            uint32_t nb = c->dim / bsz;
            for (uint32_t blk = 0; blk < nb; blk++) {
                float tmp[256];
                uint32_t off = bsz * blk;
                text_norm_scale_row(x + off, c->w + off, c->b ? (c->b + off) : NULL, tmp, bsz, mean, denom, is_ln);
                uint8_t *out_p = dst_u8 + (uint64_t)blk * obytes;
                int rc = c->quant32 ? m->tier->quant_a8_32(tmp, 32u, out_p)
                                    : m->tier->quant_a8_256(tmp, 256u, out_p);
                if (rc != AMPK_OK) return rc;
            }
        }
    }
    return AMPK_OK;
}

/* Ops 2 & 3: RMSNORM and LAYERNORM (with optional bias and optional fused A8_32 / A8_256 quantization). */
AMPK_COLD_OP
int ampk_op_norm(const ampk_model *m, uint32_t op, uint32_t fl, const uint32_t *v,
                 uint32_t dim, float eps, uint32_t n) {
    ten_ref wt, bt;
    view_ten(m, v[1], &wt);
    const float *b = NULL;
    if (op == AMPK_OP_LAYERNORM && (fl & AMPK_OPF_BIAS)) {
        view_ten(m, v[3], &bt);
        b = (const float *)(const void *)bt.q;
    }
    norm_ctx c = {m, op, v[0], v[2], (const float *)(const void *)wt.q, b, dim, eps,
                  (fl & AMPK_OPF_QUANT_A8_32) != 0u, (fl & AMPK_OPF_QUANT_A8_256) != 0u};
    return (n >= 2u) ? ampk_run_par(m, n, norm_worker, &c) : norm_worker(&c, 0u, 0u, n);
}

typedef struct { const ampk_model *m; uint32_t v0; const float *w; uint32_t n_heads, hd; float eps; } head_norm_ctx;

AMPK_COLD_OP
static int head_rmsnorm_worker(void *p, uint32_t tid, uint32_t begin, uint32_t end) {
    (void)tid;
    const head_norm_ctx *c = (const head_norm_ctx *)p;
    float inv_hd = 1.0f / (float)c->hd;
    for (uint32_t r = begin; r < end; r++) {
        float *row = (float *)(void *)view_buf_row(c->m, c->v0, r);
        for (uint32_t h = 0; h < c->n_heads; h++) {
            float *x = row + (uint64_t)h * c->hd;
            float ve = ampk_sum_sq_f32(x, c->hd) * inv_hd + c->eps;
            if (!ampk_is_finite(ve)) return AMPK_ERR_NONFINITE;
            float rms = ampk_sqrt_f32(ve);
            text_norm_scale_row(x, c->w, NULL, x, c->hd, 0.0f, rms, 0);
        }
    }
    return AMPK_OK;
}

/* Op 4: HEAD_RMSNORM (in-place per-head RMSNorm over n_heads heads of head_dim, parallel when n >= 2). */
AMPK_COLD_OP
static int exec_head_rmsnorm(const ampk_model *m, const uint32_t *v, uint32_t n_heads, float eps, uint32_t n) {
    uint32_t hd = ampk_meta32(&m->pi, AMPK_M_HEAD_DIM);
    ten_ref wt;
    view_ten(m, v[1], &wt);
    head_norm_ctx c = {m, v[0], (const float *)(const void *)wt.q, n_heads, hd, eps};
    return (n >= 2u) ? ampk_run_par(m, n, head_rmsnorm_worker, &c) : head_rmsnorm_worker(&c, 0u, 0u, n);
}

typedef struct { const ampk_model *m; uint32_t v_in, v_out, dim; int q32; } quant_a8_ctx;

AMPK_COLD_OP
static int quant_a8_worker(void *p, uint32_t tid, uint32_t begin, uint32_t end) {
    (void)tid;
    const quant_a8_ctx *c = (const quant_a8_ctx *)p;
    for (uint32_t r = begin; r < end; r++) {
        const float *x = (const float *)(const void *)view_buf_row(c->m, c->v_in, r);
        uint8_t *dst = view_buf_row(c->m, c->v_out, r);
        int rc = c->q32 ? c->m->tier->quant_a8_32(x, c->dim, dst) : c->m->tier->quant_a8_256(x, c->dim, dst);
        if (rc != AMPK_OK) return rc;
    }
    return AMPK_OK;
}

/* Op 5: QUANT_A8 (A8_32 or A8_256), parallelized across rows when n >= 2. */
AMPK_COLD_OP
int ampk_op_quant_a8(const ampk_model *m, uint32_t fl, const uint32_t *v, uint32_t dim, uint32_t n) {
    int q32 = (fl & AMPK_OPF_QUANT_A8_32) != 0u;
    int q256 = (fl & AMPK_OPF_QUANT_A8_256) != 0u;
    if (!q32 && !q256) return AMPK_ERR_UNSUPPORTED;
    quant_a8_ctx c = {m, v[0], v[1], dim, q32};
    return (n >= 2u) ? ampk_run_par(m, n, quant_a8_worker, &c) : quant_a8_worker(&c, 0u, 0u, n);
}

typedef struct { const ampk_model *m; ten_ref wt; const float *bias; uint32_t v_in, v_out, n_rows; const uint8_t *single_in; float *single_out; int check_finite; } matmul_ctx;

/* Conservative upper bound on batched I8MM kernel leaf + pack-helper stack frames, enforced across
 * Linux/Android/macOS/iOS in test_kernel_builds.aln via -fstack-usage (.su call-chain sum <= 8192 B,
 * all-static frames, zero "and sp," stack realignment) plus -Wframe-larger-than=3072 on ampk_ops_text.c. */
#define AMPK_BATCH_KERNEL_STACK_BOUND 8192u

/* Record worker stack depth once per batched matmul call on non-zero worker threads, adding
 * AMPK_BATCH_KERNEL_STACK_BOUND so the reported peak covers the batched I8MM leaf kernel frame. */
static inline void matmul_probe_sp(const matmul_ctx *c, uint32_t tid, const void *addr) {
    if (c->m->record_sp && c->m->pool && tid > 0u) {
        uintptr_t p = (uintptr_t)addr;
        c->m->record_sp(c->m->pool, tid, (p > AMPK_BATCH_KERNEL_STACK_BOUND) ? (p - AMPK_BATCH_KERNEL_STACK_BOUND) : 0u);
    }
}

/* Shared row-pointer gather helper for matmul workers (compact cold helper). */
#if defined(__clang__)
__attribute__((noinline, minsize))
#else
__attribute__((noinline))
#endif
static void matmul_fill_ptrs(const matmul_ctx *c, uint32_t t0, uint32_t mt,
                             const uint8_t **a_ptrs, float **out_ptrs) {
    for (uint32_t t = 0u; t < mt; t++) {
        a_ptrs[t] = c->single_in ? c->single_in : view_buf_row(c->m, c->v_in, t0 + t);
        if (out_ptrs) out_ptrs[t] = c->single_out ? c->single_out : (float *)(void *)view_buf_row(c->m, c->v_out, t0 + t);
    }
}

/* Shared bias + check_finite output store for matmul workers (compact cold helper). */
#if defined(__clang__)
__attribute__((noinline, minsize))
#else
__attribute__((noinline))
#endif
static int matmul_store_rows(const matmul_ctx *c, float *out_p, uint32_t r0, const float *y, uint32_t cnt) {
    for (uint32_t i = 0u; i < cnt; i++) {
        float v = c->bias ? (y[i] + c->bias[r0 + i]) : y[i];
        if (c->check_finite && !ampk_is_finite(v)) return AMPK_ERR_NONFINITE;
        out_p[r0 + i] = v;
    }
    return AMPK_OK;
}

/* 4-row x 6/3-token tiled F16 MATMUL fast path (0-ULP bit-exact, [begin, end4) multiple of 4). */
AMPK_COLD_OP
static int matmul_f16_4x3_worker(const matmul_ctx *c, uint32_t begin, uint32_t end4) {
    uint32_t k = c->wt.d0;
    size_t w_stride = (size_t)2u * k;
    for (uint32_t r = begin; r < end4; r += 4u) {
        const uint8_t *w4 = c->wt.q + (uint64_t)r * w_stride;
        uint32_t t0 = 0u;
#if defined(__aarch64__)
        for (; t0 + 3u <= c->n_rows; t0 += 6u) {
            uint32_t mt = (c->n_rows - t0 < 6u) ? (c->n_rows - t0) : 6u;
            const uint8_t *a_raw[6];
            float *out_ptrs[6];
            const float *f_ptrs[6];
            float y24[24];
            matmul_fill_ptrs(c, t0, mt, a_raw, out_ptrs);
            for (uint32_t tk = 0u; tk < 6u; tk++) f_ptrs[tk] = (const float *)(const void *)a_raw[(tk < mt) ? tk : 0u];
            dot_f16_f32_4x6_neon(w4, w_stride, f_ptrs, k, y24);
            for (uint32_t tk = 0u; tk < mt; tk++) {
                float y4[4] = {y24[0u * 6u + tk], y24[1u * 6u + tk], y24[2u * 6u + tk], y24[3u * 6u + tk]};
                int rc = matmul_store_rows(c, out_ptrs[tk], r, y4, 4u);
                if (rc != AMPK_OK) return rc;
            }
            if (mt < 6u) { t0 += mt; break; }
        }
#else
        for (; t0 + 3u <= c->n_rows; t0 += 3u) {
            const float *f_ptrs[3];
            float y12[12];
            for (uint32_t tk = 0u; tk < 3u; tk++) {
                f_ptrs[tk] = (const float *)(const void *)(c->single_in ? c->single_in : view_buf_row(c->m, c->v_in, t0 + tk));
            }
            ampk_dot_f16_f32_4x3(w4, w_stride, f_ptrs, k, y12);
            for (uint32_t tk = 0u; tk < 3u; tk++) {
                float *out_p = c->single_out ? c->single_out : (float *)(void *)view_buf_row(c->m, c->v_out, t0 + tk);
                float y4[4] = {y12[0u * 3u + tk], y12[1u * 3u + tk], y12[2u * 3u + tk], y12[3u * 3u + tk]};
                int rc = matmul_store_rows(c, out_p, r, y4, 4u);
                if (rc != AMPK_OK) return rc;
            }
        }
#endif
        for (; t0 < c->n_rows; t0++) {
            const float *xp = (const float *)(const void *)(c->single_in ? c->single_in : view_buf_row(c->m, c->v_in, t0));
            float *out_p = c->single_out ? c->single_out : (float *)(void *)view_buf_row(c->m, c->v_out, t0);
            float y4[4];
            for (uint32_t ri = 0u; ri < 4u; ri++) y4[ri] = text_dot_f16_f32(w4 + (uint64_t)ri * w_stride, xp, k);
            int rc = matmul_store_rows(c, out_p, r, y4, 4u);
            if (rc != AMPK_OK) return rc;
        }
    }
    return AMPK_OK;
}

/* 4-row strided Q4_K / Q6_K MATMUL fast path (0-ULP bit-exact, [begin, end4) multiple of 4).
 * When n_rows >= 8, processes up to 16 row-groups (64 rows) x 8 tokens over shared pre-packed A8_256. */
AMPK_COLD_OP
static int matmul_qk_4r_worker(const matmul_ctx *c, uint32_t tid, uint32_t begin, uint32_t end4, ampk_dot_qk_4r_fn fn) {
    uint32_t k = c->wt.d0, nb256 = k / 256u;
    int l3 = (c->wt.layout == AMPK_LAYOUT_SPLIT), is_q4 = (c->wt.dt == AMPK_DT_Q4_K);
    size_t hs = l3 ? (is_q4 ? AMPK_Q4_K_HDR_BYTES : AMPK_Q6_K_HDR_BYTES) : (is_q4 ? AMPK_Q4_K_BYTES : AMPK_Q6_K_BYTES);
    size_t qs = l3 ? (is_q4 ? AMPK_Q4_K_Q_BYTES : AMPK_Q6_K_Q_BYTES) : (is_q4 ? AMPK_Q4_K_BYTES : AMPK_Q6_K_BYTES);
    size_t h_rs = (size_t)nb256 * hs, q_rs = (size_t)nb256 * qs;
    const uint8_t *h_base = l3 ? c->wt.s : (is_q4 ? c->wt.q : (c->wt.q + 192u));
    const uint8_t *q_base = l3 ? c->wt.q : (is_q4 ? (c->wt.q + 16u) : c->wt.q);
    uint32_t t0_start = 0u;
    if (c->n_rows >= 8u) {
        for (; t0_start + 8u <= c->n_rows; t0_start += 8u) {
            const uint8_t *a_ptrs[8];
            float *out_ptrs[8];
            matmul_fill_ptrs(c, t0_start, 8u, a_ptrs, out_ptrs);
            for (uint32_t r = begin; r < end4; r += 64u) {
                uint32_t n_rg = ((end4 - r) < 64u) ? ((end4 - r) / 4u) : 16u;
                float y512[512];
                if (t0_start == 0u && r == begin) matmul_probe_sp(c, tid, &y512[0]);
                fn(h_base + (uint64_t)r * h_rs, hs, h_rs, q_base + (uint64_t)r * q_rs, qs, q_rs,
                   n_rg, a_ptrs, 8u, nb256, y512);
                for (uint32_t gi = 0u; gi < n_rg; gi++) {
                    for (uint32_t tk = 0u; tk < 8u; tk++) {
                        int rc = matmul_store_rows(c, out_ptrs[tk], r + gi * 4u, y512 + (size_t)gi * 32u + tk * 4u, 4u);
                        if (rc != AMPK_OK) return rc;
                    }
                }
            }
        }
        if (t0_start == c->n_rows) return AMPK_OK;
    }
    for (uint32_t r = begin; r < end4; r += 4u) {
        const uint8_t *hr = h_base + (uint64_t)r * h_rs;
        const uint8_t *qr = q_base + (uint64_t)r * q_rs;
#if defined(__GNUC__) || defined(__clang__)
        if (r + 4u < end4) {
            __builtin_prefetch(qr + 4u * q_rs, 0, 0); __builtin_prefetch(qr + 5u * q_rs, 0, 0);
            __builtin_prefetch(qr + 6u * q_rs, 0, 0); __builtin_prefetch(qr + 7u * q_rs, 0, 0);
            __builtin_prefetch(hr + 4u * h_rs, 0, 0); __builtin_prefetch(hr + 6u * h_rs, 0, 0);
        }
#endif
        for (uint32_t t0 = t0_start; t0 < c->n_rows; t0 += 16u) {
            uint32_t mt = (c->n_rows - t0 < 16u) ? (c->n_rows - t0) : 16u;
            const uint8_t *a_ptrs[16];
            float *out_ptrs[16];
            float y64[64];
            matmul_fill_ptrs(c, t0, mt, a_ptrs, out_ptrs);
            fn(hr, hs, h_rs, qr, qs, q_rs, 1u, a_ptrs, mt, nb256, y64);
            for (uint32_t tk = 0u; tk < mt; tk++) {
                int rc = matmul_store_rows(c, out_ptrs[tk], r, y64 + tk * 4u, 4u);
                if (rc != AMPK_OK) return rc;
            }
        }
    }
    return AMPK_OK;
}

/* Row-outer helper for Layout 0/3 (F32, F16, Q8_0, Q4_0, Q4_K, Q6_K) keeping weight rows L1-hot. */
AMPK_COLD_OP
static int matmul_rows_worker(const matmul_ctx *c, uint32_t tid, uint32_t begin, uint32_t end) {
    const ampk_tier *tier = c->m->tier;
    uint32_t k = c->wt.d0, nb32 = k / 32u, nb256 = k / 256u;
    int l3 = (c->wt.layout == AMPK_LAYOUT_SPLIT);
    uint32_t r = begin;
    if (c->wt.dt == AMPK_DT_F16 && c->n_rows >= 3u && end - begin >= 4u) {
        uint32_t end4 = begin + ((end - begin) & ~3u);
        int rc = matmul_f16_4x3_worker(c, begin, end4);
        if (rc != AMPK_OK) return rc;
        r = end4;
    } else if (c->wt.dt == AMPK_DT_Q4_K && tier->dot_q4_k_4r && end - begin >= 4u) {
        uint32_t end4 = begin + ((end - begin) & ~3u);
        int rc = matmul_qk_4r_worker(c, tid, begin, end4, tier->dot_q4_k_4r);
        if (rc != AMPK_OK) return rc;
        r = end4;
    } else if (c->wt.dt == AMPK_DT_Q6_K && tier->dot_q6_k_4r && end - begin >= 4u) {
        uint32_t end4 = begin + ((end - begin) & ~3u);
        int rc = matmul_qk_4r_worker(c, tid, begin, end4, tier->dot_q6_k_4r);
        if (rc != AMPK_OK) return rc;
        r = end4;
    }
    for (; r < end; r++) {
        for (uint32_t t0 = 0u; t0 < c->n_rows; t0 += 4u) {
            uint32_t mt = (c->n_rows - t0 < 4u) ? (c->n_rows - t0) : 4u;
            const uint8_t *a_ptrs[4];
            float *out_ptrs[4];
            const float *f_ptrs[4];
            float y4[4];
            matmul_fill_ptrs(c, t0, mt, a_ptrs, out_ptrs);
            for (uint32_t tk = 0u; tk < mt; tk++) f_ptrs[tk] = (const float *)(const void *)a_ptrs[tk];
            if (c->wt.dt == AMPK_DT_F32) {
                const float *wr = (const float *)(const void *)(c->wt.q + (uint64_t)r * 4u * k);
                if (mt == 1u) y4[0] = tier->dot_f32(wr, f_ptrs[0], k);
                else ampk_dot_f32_mt(wr, f_ptrs, mt, k, y4);
            } else if (c->wt.dt == AMPK_DT_F16) {
                const uint8_t *wr = c->wt.q + (uint64_t)r * 2u * k;
                if (mt == 1u) y4[0] = text_dot_f16_f32(wr, f_ptrs[0], k);
                else ampk_dot_f16_f32_mt(wr, f_ptrs, mt, k, y4);
            } else if (c->wt.dt == AMPK_DT_Q4_K || c->wt.dt == AMPK_DT_Q6_K) {
                int is_q4 = (c->wt.dt == AMPK_DT_Q4_K);
                size_t hs = l3 ? (is_q4 ? AMPK_Q4_K_HDR_BYTES : AMPK_Q6_K_HDR_BYTES) : (is_q4 ? AMPK_Q4_K_BYTES : AMPK_Q6_K_BYTES);
                size_t qs = l3 ? (is_q4 ? AMPK_Q4_K_Q_BYTES : AMPK_Q6_K_Q_BYTES) : (is_q4 ? AMPK_Q4_K_BYTES : AMPK_Q6_K_BYTES);
                const uint8_t *hb = (l3 ? c->wt.s : (is_q4 ? c->wt.q : (c->wt.q + 192u))) + (uint64_t)r * nb256 * hs;
                const uint8_t *qb = (l3 ? c->wt.q : (is_q4 ? (c->wt.q + 16u) : c->wt.q)) + (uint64_t)r * nb256 * qs;
                (is_q4 ? tier->dot_q4_k_mt : tier->dot_q6_k_mt)(hb, hs, qb, qs, a_ptrs, mt, nb256, y4);
            } else if (c->wt.dt == AMPK_DT_Q8_0) {
                const uint8_t *wb = c->wt.q + (uint64_t)r * nb32 * AMPK_Q8_0_BYTES;
                for (uint32_t tk = 0u; tk < mt; tk++) y4[tk] = tier->dot_q8_0(wb, a_ptrs[tk], nb32);
            } else if (c->wt.dt == AMPK_DT_Q4_0) {
                const uint8_t *wb = c->wt.q + (uint64_t)r * nb32 * AMPK_Q4_0_BYTES;
                for (uint32_t tk = 0u; tk < mt; tk++) y4[tk] = tier->dot_q4_0(wb, a_ptrs[tk], nb32);
            } else {
                return AMPK_ERR_UNSUPPORTED;
            }
            for (uint32_t tk = 0u; tk < mt; tk++) {
                int rc = matmul_store_rows(c, out_ptrs[tk], r, &y4[tk], 1u);
                if (rc != AMPK_OK) return rc;
            }
        }
    }
    return AMPK_OK;
}

/* Compute one row-group item (1 row for layout 0/3, 4 rows for layout 1, 8 rows for layout 2). */
AMPK_COLD_OP
static int matmul_worker(void *p, uint32_t tid, uint32_t begin, uint32_t end) {
    const matmul_ctx *c = (const matmul_ctx *)p;
    const ampk_tier *tier = c->m->tier;
    uint32_t k = c->wt.d0, nr = c->wt.rows, nb32 = k / 32u;
    if (c->wt.layout == AMPK_LAYOUT_I8) {
        uint64_t q_rg_bytes = (uint64_t)nb32 * 8u * (c->wt.dt == AMPK_DT_Q4_0 ? 16u : 32u);
        uint64_t s_rg_bytes = (uint64_t)nb32 * 8u * 2u;
        uint32_t t0 = 0u;
        if (c->wt.dt == AMPK_DT_Q8_0 && tier->dot_q8_0_l2_rg && c->n_rows >= 4u) {
            uint32_t t0_end = c->n_rows & ~3u;
            uint32_t rg_step = (nb32 <= 32u) ? 16u : 8u;
            for (uint32_t rg = begin; rg < end; rg += rg_step) {
                uint32_t n_rg = (end - rg < rg_step) ? (end - rg) : rg_step;
                const uint8_t *wqb = c->wt.q + (uint64_t)rg * q_rg_bytes;
                const uint8_t *wsb = c->wt.s + (uint64_t)rg * s_rg_bytes;
                for (uint32_t tk0 = 0u; tk0 < t0_end; tk0 += 4u) {
                    const uint8_t *a_ptrs[4];
                    float *out_ptrs[4];
                    matmul_fill_ptrs(c, tk0, 4u, a_ptrs, out_ptrs);
                    float y512[512];
                    if (rg == begin && tk0 == 0u) matmul_probe_sp(c, tid, &y512[0]);
                    tier->dot_q8_0_l2_rg(wqb, wsb, (size_t)q_rg_bytes, (size_t)s_rg_bytes, n_rg, a_ptrs, 4u, nb32, y512);
                    for (uint32_t ri = 0u; ri < n_rg; ri++) {
                        uint32_t r0 = (rg + ri) * 8u, cnt = (nr - r0 < 8u) ? (nr - r0) : 8u;
                        for (uint32_t t = 0u; t < 4u; t++) {
                            int rc = matmul_store_rows(c, out_ptrs[t], r0, y512 + (size_t)ri * 32u + t * 8u, cnt);
                            if (rc != AMPK_OK) return rc;
                        }
                    }
                }
            }
            t0 = t0_end;
        }
        for (; t0 < c->n_rows; t0 += 16u) {
            uint32_t mt = (c->n_rows - t0 < 16u) ? (c->n_rows - t0) : 16u;
            const uint8_t *a_ptrs[16];
            float *out_ptrs[16];
            matmul_fill_ptrs(c, t0, mt, a_ptrs, out_ptrs);
            for (uint32_t rg = begin; rg < end; rg++) {
                const uint8_t *wq = c->wt.q + (uint64_t)rg * q_rg_bytes;
                const uint8_t *ws = c->wt.s + (uint64_t)rg * s_rg_bytes;
                uint32_t r0 = rg * 8u, cnt = (nr - r0 < 8u) ? (nr - r0) : 8u;
                float y128[128];
                if (c->wt.dt == AMPK_DT_Q4_0) tier->dot_q4_0_l2(wq, ws, a_ptrs, mt, nb32, y128);
                else tier->dot_q8_0_l2(wq, ws, a_ptrs, mt, nb32, y128);
                for (uint32_t t = 0; t < mt; t++) {
                    int rc = matmul_store_rows(c, out_ptrs[t], r0, y128 + t * 8u, cnt);
                    if (rc != AMPK_OK) return rc;
                }
            }
        }
        return AMPK_OK;
    }
    if (c->wt.layout == AMPK_LAYOUT_I4) {
        uint64_t q_rg_bytes = (uint64_t)nb32 * 4u * (c->wt.dt == AMPK_DT_Q4_0 ? 16u : 32u);
        uint64_t s_rg_bytes = (uint64_t)nb32 * 4u * 2u;
        for (uint32_t rg = begin; rg < end; rg++) {
            const uint8_t *wq = c->wt.q + (uint64_t)rg * q_rg_bytes;
            const uint8_t *ws = c->wt.s + (uint64_t)rg * s_rg_bytes;
            uint32_t r0 = rg * 4u;
            if (c->n_rows == 1u) {
                const uint8_t *in_p = c->single_in ? c->single_in : view_buf_row(c->m, c->v_in, 0u);
                float *out_p = c->single_out ? c->single_out : (float *)(void *)view_buf_row(c->m, c->v_out, 0u);
                float y4[4];
                if (c->wt.dt == AMPK_DT_Q4_0) tier->dot_q4_0_l1(wq, ws, in_p, nb32, y4);
                else tier->dot_q8_0_l1(wq, ws, in_p, nb32, y4);
                int rc = matmul_store_rows(c, out_p, r0, y4, (nr - r0 < 4u) ? (nr - r0) : 4u);
                if (rc != AMPK_OK) return rc;
            } else {
                for (uint32_t t0 = 0u; t0 < c->n_rows; t0 += 4u) {
                    uint32_t mt = (c->n_rows - t0 < 4u) ? (c->n_rows - t0) : 4u;
                    const uint8_t *a_ptrs[4];
                    float *out_ptrs[4];
                    float y16[16];
                    matmul_fill_ptrs(c, t0, mt, a_ptrs, out_ptrs);
                    if (c->wt.dt == AMPK_DT_Q8_0) {
                        tier->dot_q8_0_l1_mt(wq, ws, a_ptrs, mt, nb32, y16);
                    } else {
                        tier->dot_q4_0_l1_mt(wq, ws, a_ptrs, mt, nb32, y16);
                    }
                    uint32_t cnt = (nr - r0 < 4u) ? (nr - r0) : 4u;
                    for (uint32_t tk = 0u; tk < mt; tk++) {
                        int rc = matmul_store_rows(c, out_ptrs[tk], r0, y16 + tk * 4u, cnt);
                        if (rc != AMPK_OK) return rc;
                    }
                }
            }
        }
        return AMPK_OK;
    }
    if ((c->wt.dt == AMPK_DT_F16 && c->n_rows >= 3u) ||
        (c->wt.dt == AMPK_DT_Q4_K && tier->dot_q4_k_4r) ||
        (c->wt.dt == AMPK_DT_Q6_K && tier->dot_q6_k_4r)) {
        uint32_t r0 = begin * 4u, r1 = end * 4u;
        if (r1 > nr) r1 = nr;
        return matmul_rows_worker(c, tid, r0, r1);
    }
    return matmul_rows_worker(c, tid, begin, end);
}

/* Dispatch parallel work through pool if multi-threaded, or directly inline on thread 0. */
int ampk_run_par(const ampk_model *m, uint32_t total, ampk_par_task_fn fn, void *ctx) {
    if (total == 0u) return AMPK_OK;
    if (m->par_run && m->pool && m->eff_threads > 1u && total > 1u) return m->par_run(m->pool, total, fn, ctx);
    return fn(ctx, 0u, 0u, total);
}

/* Dynamic-tail parallel dispatch for skewed workloads (multi-row causal attention). */
int ampk_run_par_dyn(const ampk_model *m, uint32_t total, ampk_par_task_fn fn, void *ctx) {
    if (total == 0u) return AMPK_OK;
    if (m->par_run_dyn && m->pool && m->eff_threads > 1u && total > 1u) return m->par_run_dyn(m->pool, total, fn, ctx);
    return ampk_run_par(m, total, fn, ctx);
}

#define run_par ampk_run_par

/* Work-item count for a matrix of rows and layout (row groups of 4 for L1/F16-MT/4r-QK, 8 for L2, else rows). */
static inline uint32_t matmul_items(const ampk_tier *tier, uint32_t rows, uint32_t layout, uint32_t dt, uint32_t n_rows) {
    if (layout == AMPK_LAYOUT_I4 || (dt == AMPK_DT_F16 && n_rows >= 3u) ||
        (dt == AMPK_DT_Q4_K && tier->dot_q4_k_4r) || (dt == AMPK_DT_Q6_K && tier->dot_q6_k_4r)) {
        return (rows + 3u) / 4u;
    }
    if (layout == AMPK_LAYOUT_I8) return (rows + 7u) / 8u;
    return rows;
}

/* Op 6: MATMUL (supports F32, F16, Q8_0, Q4_0, Q4_K, Q6_K across layouts 0..3, optional bias). */
AMPK_COLD_OP
int ampk_op_matmul(const ampk_model *m, uint32_t fl, const uint32_t *v, uint32_t n) {
    matmul_ctx c;
    c.m = m;
    view_ten(m, v[0], &c.wt);
    c.bias = NULL;
    if ((fl & AMPK_OPF_BIAS) != 0u) {
        ten_ref bt;
        view_ten(m, v[3], &bt);
        c.bias = (const float *)(const void *)bt.q;
    }
    c.v_in = v[1];
    c.v_out = v[2];
    c.n_rows = n;
    c.single_in = NULL;
    c.single_out = NULL;
    c.check_finite = 0;
    return run_par(m, matmul_items(m->tier, c.wt.rows, c.wt.layout, c.wt.dt, n), matmul_worker, &c);
}

/* Cold scalar SiLU/SwiGLU fallback sharing text_exp_scalar. */
AMPK_COLD_OP
static int text_silu_swiglu_scalar_n(const float *gate, const float *up, float *dst, uint32_t count) {
    for (uint32_t k = 0u; k < count; k++) {
        float gv = gate[k];
        if (!ampk_is_finite(gv)) return AMPK_ERR_NONFINITE;
        float e = text_exp_scalar(ampk_bits_f32(ampk_f32_bits(gv) | 0x80000000u));
        float ys = gv * ((gv >= 0.0f ? 1.0f : e) / (1.0f + e));
        if (up) {
            float uv = up[k];
            if (!ampk_is_finite(uv)) return AMPK_ERR_NONFINITE;
            dst[k] = ys * uv;
        } else {
            dst[k] = ys;
        }
    }
    return AMPK_OK;
}

/* Compact hot helper for 4-wide 0-ULP SiLU (up == NULL) and SwiGLU (up != NULL) rows. */
__attribute__((noinline))
static int exec_silu_swiglu_row(const float *gate, const float *up, float *dst, uint32_t n) {
    uint32_t j = 0u;
#if defined(__aarch64__)
    const uint32x4_t abs_m = vdupq_n_u32(0x7FFFFFFFu);
    const uint32x4_t lim_g = vdupq_n_u32(0x42AE0000u), lim_u = vdupq_n_u32(0x7F800000u);
    for (; j + 4u <= n; j += 4u) {
        float32x4_t vg = vld1q_f32(gate + j);
        float32x4_t vu = up ? vld1q_f32(up + j) : vdupq_n_f32(1.0f);
        uint32x4_t bad = vcgeq_u32(vandq_u32(vreinterpretq_u32_f32(vg), abs_m), lim_g);
        if (up) bad = vorrq_u32(bad, vcgeq_u32(vandq_u32(vreinterpretq_u32_f32(vu), abs_m), lim_u));
        if (__builtin_expect(vmaxvq_u32(bad) != 0u, 0)) {
            int rc = text_silu_swiglu_scalar_n(gate + j, up ? (up + j) : NULL, dst + j, 4u);
            if (rc != AMPK_OK) return rc;
            continue;
        }
        float32x4_t ys = vmulq_f32(vg, text_sigmoid_f32x4_fast(vg));
        if (up) ys = vmulq_f32(ys, vu);
        vst1q_f32(dst + j, ys);
    }
#elif defined(__wasm_simd128__)
    const v128_t abs_m = wasm_i32x4_splat(0x7FFFFFFF);
    const v128_t lim_g = wasm_i32x4_splat(0x42AE0000), lim_u = wasm_i32x4_splat(0x7F800000);
    for (; j + 4u <= n; j += 4u) {
        v128_t vg = wasm_v128_load(gate + j);
        v128_t vu = up ? wasm_v128_load(up + j) : wasm_f32x4_splat(1.0f);
        v128_t bad = wasm_u32x4_ge(wasm_v128_and(vg, abs_m), lim_g);
        if (up) bad = wasm_v128_or(bad, wasm_u32x4_ge(wasm_v128_and(vu, abs_m), lim_u));
        if (__builtin_expect(wasm_v128_any_true(bad), 0)) {
            int rc = text_silu_swiglu_scalar_n(gate + j, up ? (up + j) : NULL, dst + j, 4u);
            if (rc != AMPK_OK) return rc;
            continue;
        }
        v128_t ys = wasm_f32x4_mul(vg, text_sigmoid_f32x4_fast(vg));
        if (up) ys = wasm_f32x4_mul(ys, vu);
        wasm_v128_store(dst + j, ys);
    }
#elif defined(AMPK_X64_SIMD)
    const ampk_vu32x4 abs_m = ampk_x64_splat_u32(0x7FFFFFFFu);
    const ampk_vu32x4 lim_g = ampk_x64_splat_u32(0x42AE0000u), lim_u = ampk_x64_splat_u32(0x7F800000u);
    for (; j + 4u <= n; j += 4u) {
        ampk_vf32x4 vg = ampk_x64_ld4(gate + j);
        ampk_vf32x4 vu = up ? ampk_x64_ld4(up + j) : ampk_x64_splat(1.0f);
        ampk_vu32x4 bad = (ampk_vu32x4)((ampk_x64_f2u(vg) & abs_m) >= lim_g);
        if (up) bad = bad | (ampk_vu32x4)((ampk_x64_f2u(vu) & abs_m) >= lim_u);
        if (__builtin_expect(ampk_x64_any_u4(bad) != 0u, 0)) {
            int rc = text_silu_swiglu_scalar_n(gate + j, up ? (up + j) : NULL, dst + j, 4u);
            if (rc != AMPK_OK) return rc;
            continue;
        }
        ampk_vf32x4 ys = vg * text_sigmoid_f32x4_fast(vg);
        if (up) ys = ys * vu;
        ampk_x64_st4(dst + j, ys);
    }
#endif
    if (j < n) return text_silu_swiglu_scalar_n(gate + j, up ? (up + j) : NULL, dst + j, n - j);
    return AMPK_OK;
}

/* Cold scalar GELU helper (variants 0=erf, 1=tanh, 2=quick) sharing one text_exp_scalar body. */
AMPK_COLD_OP
static int gelu_scalar_n(const float *x, float *dst, uint32_t count, uint32_t variant) {
    for (uint32_t k = 0u; k < count; k++) {
        float xv = x[k];
        if (!ampk_is_finite(xv)) return AMPK_ERR_NONFINITE;
        if (variant == 1u) {
            float inner = 0.7978845608f * (xv + 0.044715f * ((xv * xv) * xv));
            if (!ampk_is_finite(inner)) return AMPK_ERR_NONFINITE;
            uint32_t ui = ampk_f32_bits(inner);
            float ax = ampk_bits_f32(ui & 0x7FFFFFFFu), tv;
            if (ax >= 9.0109138f) tv = (ui & 0x80000000u) ? -1.0f : 1.0f;
            else if (ax == 0.0f) tv = inner;
            else {
                float e2 = text_exp_scalar(-2.0f * ax);
                float r = (1.0f - e2) / (1.0f + e2);
                tv = (ui & 0x80000000u) ? -r : r;
            }
            dst[k] = 0.5f * xv * (1.0f + tv);
        } else if (variant == 2u) {
            float arg = 1.702f * xv;
            if (!ampk_is_finite(arg)) return AMPK_ERR_NONFINITE;
            float e = text_exp_scalar(ampk_bits_f32(ampk_f32_bits(arg) | 0x80000000u));
            dst[k] = xv * ((arg >= 0.0f ? 1.0f : e) / (1.0f + e));
        } else {
            float arg = xv * 0.7071067811865475f;
            if (!ampk_is_finite(arg)) return AMPK_ERR_NONFINITE;
            uint32_t ua = ampk_f32_bits(arg);
            float ax = ampk_bits_f32(ua & 0x7FFFFFFFu), ev;
            if (ax >= 4.0f) {
                ev = (ua & 0x80000000u) ? -1.0f : 1.0f;
            } else {
                float t = 1.0f / (1.0f + 0.3275911f * ax);
                float p = 1.061405429f;
                p = p * t - 1.453152027f; p = p * t + 1.421413741f;
                p = p * t - 0.284496736f; p = p * t + 0.254829592f;
                float y = 1.0f - (p * t) * text_exp_scalar(-(ax * ax));
                ev = (ua & 0x80000000u) ? -y : y;
            }
            dst[k] = 0.5f * xv * (1.0f + ev);
        }
    }
    return AMPK_OK;
}

/* 4-wide 0-ULP GELU variant 0 (erf, Whisper). */
AMPK_COLD_OP
static int exec_gelu_erf_row(const float *x, float *dst, uint32_t n) {
    uint32_t j = 0u;
#if defined(__aarch64__)
    const uint32x4_t abs_m = vdupq_n_u32(0x7FFFFFFFu), sgn_m = vdupq_n_u32(0x80000000u);
    const uint32x4_t lim = vdupq_n_u32(0x40800000u);
    const float32x4_t one = vdupq_n_f32(1.0f), half = vdupq_n_f32(0.5f);
    for (; j + 4u <= n; j += 4u) {
        float32x4_t vx = vld1q_f32(x + j);
        float32x4_t arg = vmulq_n_f32(vx, 0.7071067811865475f);
        uint32x4_t ua = vreinterpretq_u32_f32(arg), ax_u = vandq_u32(ua, abs_m);
        if (__builtin_expect(vmaxvq_u32(vcgeq_u32(ax_u, lim)) != 0u, 0)) {
            int rc = gelu_scalar_n(x + j, dst + j, 4u, 0u);
            if (rc != AMPK_OK) return rc;
            continue;
        }
        float32x4_t ax = vreinterpretq_f32_u32(ax_u);
        float32x4_t t = vdivq_f32(one, vaddq_f32(one, vmulq_n_f32(ax, 0.3275911f)));
        float32x4_t p = vsubq_f32(vmulq_f32(vdupq_n_f32(1.061405429f), t), vdupq_n_f32(1.453152027f));
        p = vaddq_f32(vmulq_f32(p, t), vdupq_n_f32(1.421413741f));
        p = vsubq_f32(vmulq_f32(p, t), vdupq_n_f32(0.284496736f));
        p = vaddq_f32(vmulq_f32(p, t), vdupq_n_f32(0.254829592f));
        float32x4_t e = text_exp_f32x4_fast(vnegq_f32(vmulq_f32(ax, ax)));
        float32x4_t y = vsubq_f32(one, vmulq_f32(vmulq_f32(p, t), e));
        float32x4_t erf_v = vreinterpretq_f32_u32(veorq_u32(vreinterpretq_u32_f32(y), vandq_u32(ua, sgn_m)));
        vst1q_f32(dst + j, vmulq_f32(vmulq_f32(half, vx), vaddq_f32(one, erf_v)));
    }
#elif defined(__wasm_simd128__)
    const v128_t abs_m = wasm_i32x4_splat(0x7FFFFFFF), sgn_m = wasm_i32x4_splat((int32_t)0x80000000u);
    const v128_t lim = wasm_i32x4_splat(0x40800000);
    const v128_t one = wasm_f32x4_splat(1.0f), half = wasm_f32x4_splat(0.5f);
    for (; j + 4u <= n; j += 4u) {
        v128_t vx = wasm_v128_load(x + j);
        v128_t arg = wasm_f32x4_mul(vx, wasm_f32x4_splat(0.7071067811865475f));
        v128_t ax = wasm_v128_and(arg, abs_m);
        if (__builtin_expect(wasm_v128_any_true(wasm_u32x4_ge(ax, lim)), 0)) {
            int rc = gelu_scalar_n(x + j, dst + j, 4u, 0u);
            if (rc != AMPK_OK) return rc;
            continue;
        }
        v128_t t = wasm_f32x4_div(one, wasm_f32x4_add(one, wasm_f32x4_mul(ax, wasm_f32x4_splat(0.3275911f))));
        v128_t p = wasm_f32x4_sub(wasm_f32x4_mul(wasm_f32x4_splat(1.061405429f), t), wasm_f32x4_splat(1.453152027f));
        p = wasm_f32x4_add(wasm_f32x4_mul(p, t), wasm_f32x4_splat(1.421413741f));
        p = wasm_f32x4_sub(wasm_f32x4_mul(p, t), wasm_f32x4_splat(0.284496736f));
        p = wasm_f32x4_add(wasm_f32x4_mul(p, t), wasm_f32x4_splat(0.254829592f));
        v128_t e = text_exp_f32x4_fast(wasm_f32x4_neg(wasm_f32x4_mul(ax, ax)));
        v128_t y = wasm_f32x4_sub(one, wasm_f32x4_mul(wasm_f32x4_mul(p, t), e));
        v128_t erf_v = wasm_v128_xor(y, wasm_v128_and(arg, sgn_m));
        wasm_v128_store(dst + j, wasm_f32x4_mul(wasm_f32x4_mul(half, vx), wasm_f32x4_add(one, erf_v)));
    }
#elif defined(AMPK_X64_SIMD)
    const ampk_vu32x4 abs_m = ampk_x64_splat_u32(0x7FFFFFFFu), sgn_m = ampk_x64_splat_u32(0x80000000u);
    const ampk_vu32x4 lim = ampk_x64_splat_u32(0x40800000u);
    const ampk_vf32x4 one = ampk_x64_splat(1.0f), half = ampk_x64_splat(0.5f);
    for (; j + 4u <= n; j += 4u) {
        ampk_vf32x4 vx = ampk_x64_ld4(x + j);
        ampk_vf32x4 arg = vx * ampk_x64_splat(0.7071067811865475f);
        ampk_vu32x4 ua = ampk_x64_f2u(arg), ax_u = ua & abs_m;
        if (__builtin_expect(ampk_x64_any_u4((ampk_vu32x4)(ax_u >= lim)) != 0u, 0)) {
            int rc = gelu_scalar_n(x + j, dst + j, 4u, 0u);
            if (rc != AMPK_OK) return rc;
            continue;
        }
        ampk_vf32x4 ax = ampk_x64_u2f(ax_u);
        ampk_vf32x4 t = one / (one + ax * ampk_x64_splat(0.3275911f));
        ampk_vf32x4 p = ampk_x64_splat(1.061405429f) * t - ampk_x64_splat(1.453152027f);
        p = p * t + ampk_x64_splat(1.421413741f);
        p = p * t - ampk_x64_splat(0.284496736f);
        p = p * t + ampk_x64_splat(0.254829592f);
        ampk_vf32x4 e = text_exp_f32x4_fast(-(ax * ax));
        ampk_vf32x4 y = one - (p * t) * e;
        ampk_vf32x4 erf_v = ampk_x64_u2f(ampk_x64_f2u(y) ^ (ua & sgn_m));
        ampk_x64_st4(dst + j, (half * vx) * (one + erf_v));
    }
#endif
    if (j < n) return gelu_scalar_n(x + j, dst + j, n - j, 0u);
    return AMPK_OK;
}

/* 4-wide 0-ULP GELU variant 1 (tanh, SigLIP): handles saturated |inner| >= 9.0109138f inline. */
AMPK_COLD_OP
static int exec_gelu_tanh_row(const float *x, float *dst, uint32_t n) {
    uint32_t j = 0u;
#if defined(__aarch64__)
    const uint32x4_t abs_m = vdupq_n_u32(0x7FFFFFFFu), sgn_m = vdupq_n_u32(0x80000000u);
    const uint32x4_t inf_u = vdupq_n_u32(0x7F800000u);
    const float32x4_t one = vdupq_n_f32(1.0f), half = vdupq_n_f32(0.5f), zero = vdupq_n_f32(0.0f);
    const float32x4_t sat_lim = vdupq_n_f32(9.0109138f);
    for (; j + 4u <= n; j += 4u) {
        float32x4_t vx = vld1q_f32(x + j);
        float32x4_t x3 = vmulq_f32(vmulq_f32(vx, vx), vx);
        float32x4_t inner = vmulq_n_f32(vaddq_f32(vx, vmulq_n_f32(x3, 0.044715f)), 0.7978845608f);
        uint32x4_t ux = vandq_u32(vreinterpretq_u32_f32(vx), abs_m);
        uint32x4_t ui = vreinterpretq_u32_f32(inner), ax_u = vandq_u32(ui, abs_m);
        if (__builtin_expect(vmaxvq_u32(vorrq_u32(vcgeq_u32(ux, inf_u), vcgeq_u32(ax_u, inf_u))) != 0u, 0)) {
            int rc = gelu_scalar_n(x + j, dst + j, 4u, 1u);
            if (rc != AMPK_OK) return rc;
            continue;
        }
        float32x4_t ax = vreinterpretq_f32_u32(ax_u);
        uint32x4_t sat = vcgeq_f32(ax, sat_lim);
        float32x4_t e2 = text_exp_f32x4_fast(vmulq_n_f32(vbslq_f32(sat, zero, ax), -2.0f));
        float32x4_t r = vbslq_f32(sat, one, vdivq_f32(vsubq_f32(one, e2), vaddq_f32(one, e2)));
        float32x4_t tv = vreinterpretq_f32_u32(veorq_u32(vreinterpretq_u32_f32(r), vandq_u32(ui, sgn_m)));
        vst1q_f32(dst + j, vmulq_f32(vmulq_f32(half, vx), vaddq_f32(one, tv)));
    }
#elif defined(__wasm_simd128__)
    const v128_t abs_m = wasm_i32x4_splat(0x7FFFFFFF), sgn_m = wasm_i32x4_splat((int32_t)0x80000000u);
    const v128_t inf_u = wasm_i32x4_splat(0x7F800000);
    const v128_t one = wasm_f32x4_splat(1.0f), half = wasm_f32x4_splat(0.5f), zero = wasm_f32x4_splat(0.0f);
    const v128_t sat_lim = wasm_f32x4_splat(9.0109138f);
    for (; j + 4u <= n; j += 4u) {
        v128_t vx = wasm_v128_load(x + j);
        v128_t x3 = wasm_f32x4_mul(wasm_f32x4_mul(vx, vx), vx);
        v128_t inner = wasm_f32x4_mul(wasm_f32x4_add(vx, wasm_f32x4_mul(x3, wasm_f32x4_splat(0.044715f))),
                                      wasm_f32x4_splat(0.7978845608f));
        v128_t ux = wasm_v128_and(vx, abs_m), ax = wasm_v128_and(inner, abs_m);
        if (__builtin_expect(wasm_v128_any_true(wasm_v128_or(wasm_u32x4_ge(ux, inf_u), wasm_u32x4_ge(ax, inf_u))), 0)) {
            int rc = gelu_scalar_n(x + j, dst + j, 4u, 1u);
            if (rc != AMPK_OK) return rc;
            continue;
        }
        v128_t sat = wasm_f32x4_ge(ax, sat_lim);
        v128_t e2 = text_exp_f32x4_fast(wasm_f32x4_mul(wasm_v128_bitselect(zero, ax, sat), wasm_f32x4_splat(-2.0f)));
        v128_t r = wasm_v128_bitselect(one, wasm_f32x4_div(wasm_f32x4_sub(one, e2), wasm_f32x4_add(one, e2)), sat);
        v128_t tv = wasm_v128_xor(r, wasm_v128_and(inner, sgn_m));
        wasm_v128_store(dst + j, wasm_f32x4_mul(wasm_f32x4_mul(half, vx), wasm_f32x4_add(one, tv)));
    }
#elif defined(AMPK_X64_SIMD)
    const ampk_vu32x4 abs_m = ampk_x64_splat_u32(0x7FFFFFFFu), sgn_m = ampk_x64_splat_u32(0x80000000u);
    const ampk_vu32x4 inf_u = ampk_x64_splat_u32(0x7F800000u);
    const ampk_vf32x4 one = ampk_x64_splat(1.0f), half = ampk_x64_splat(0.5f), zero = ampk_x64_splat(0.0f);
    const ampk_vf32x4 sat_lim = ampk_x64_splat(9.0109138f);
    for (; j + 4u <= n; j += 4u) {
        ampk_vf32x4 vx = ampk_x64_ld4(x + j);
        ampk_vf32x4 x3 = (vx * vx) * vx;
        ampk_vf32x4 inner = ampk_x64_splat(0.7978845608f) * (vx + ampk_x64_splat(0.044715f) * x3);
        ampk_vu32x4 ux = ampk_x64_f2u(vx) & abs_m;
        ampk_vu32x4 ui = ampk_x64_f2u(inner), ax_u = ui & abs_m;
        if (__builtin_expect(ampk_x64_any_u4((ampk_vu32x4)(ux >= inf_u) | (ampk_vu32x4)(ax_u >= inf_u)) != 0u, 0)) {
            int rc = gelu_scalar_n(x + j, dst + j, 4u, 1u);
            if (rc != AMPK_OK) return rc;
            continue;
        }
        ampk_vf32x4 ax = ampk_x64_u2f(ax_u);
        ampk_vu32x4 sat = (ampk_vu32x4)(ax >= sat_lim);
        ampk_vf32x4 e2 = text_exp_f32x4_fast(ampk_x64_bsl(sat, zero, ax) * ampk_x64_splat(-2.0f));
        ampk_vf32x4 r = ampk_x64_bsl(sat, one, (one - e2) / (one + e2));
        ampk_vf32x4 tv = ampk_x64_u2f(ampk_x64_f2u(r) ^ (ui & sgn_m));
        ampk_x64_st4(dst + j, (half * vx) * (one + tv));
    }
#endif
    if (j < n) return gelu_scalar_n(x + j, dst + j, n - j, 1u);
    return AMPK_OK;
}

/* 4-wide 0-ULP GELU variant 2 (quick, CLIP). */
AMPK_COLD_OP
static int exec_gelu_quick_row(const float *x, float *dst, uint32_t n) {
    uint32_t j = 0u;
#if defined(__aarch64__)
    const uint32x4_t abs_m = vdupq_n_u32(0x7FFFFFFFu), lim = vdupq_n_u32(0x42AE0000u);
    for (; j + 4u <= n; j += 4u) {
        float32x4_t vx = vld1q_f32(x + j);
        float32x4_t arg = vmulq_n_f32(vx, 1.702f);
        if (__builtin_expect(vmaxvq_u32(vcgeq_u32(vandq_u32(vreinterpretq_u32_f32(arg), abs_m), lim)) != 0u, 0)) {
            int rc = gelu_scalar_n(x + j, dst + j, 4u, 2u);
            if (rc != AMPK_OK) return rc;
            continue;
        }
        vst1q_f32(dst + j, vmulq_f32(vx, text_sigmoid_f32x4_fast(arg)));
    }
#elif defined(__wasm_simd128__)
    const v128_t abs_m = wasm_i32x4_splat(0x7FFFFFFF), lim = wasm_i32x4_splat(0x42AE0000);
    for (; j + 4u <= n; j += 4u) {
        v128_t vx = wasm_v128_load(x + j);
        v128_t arg = wasm_f32x4_mul(vx, wasm_f32x4_splat(1.702f));
        if (__builtin_expect(wasm_v128_any_true(wasm_u32x4_ge(wasm_v128_and(arg, abs_m), lim)), 0)) {
            int rc = gelu_scalar_n(x + j, dst + j, 4u, 2u);
            if (rc != AMPK_OK) return rc;
            continue;
        }
        wasm_v128_store(dst + j, wasm_f32x4_mul(vx, text_sigmoid_f32x4_fast(arg)));
    }
#elif defined(AMPK_X64_SIMD)
    const ampk_vu32x4 abs_m = ampk_x64_splat_u32(0x7FFFFFFFu), lim = ampk_x64_splat_u32(0x42AE0000u);
    for (; j + 4u <= n; j += 4u) {
        ampk_vf32x4 vx = ampk_x64_ld4(x + j);
        ampk_vf32x4 arg = vx * ampk_x64_splat(1.702f);
        if (__builtin_expect(ampk_x64_any_u4((ampk_vu32x4)((ampk_x64_f2u(arg) & abs_m) >= lim)) != 0u, 0)) {
            int rc = gelu_scalar_n(x + j, dst + j, 4u, 2u);
            if (rc != AMPK_OK) return rc;
            continue;
        }
        ampk_x64_st4(dst + j, vx * text_sigmoid_f32x4_fast(arg));
    }
#endif
    if (j < n) return gelu_scalar_n(x + j, dst + j, n - j, 2u);
    return AMPK_OK;
}

/* Dispatch 4-wide 0-ULP GELU row evaluator across all three variants (0=erf, 1=tanh, 2=quick). */
static int exec_gelu_row(const float *x, float *dst, uint32_t n, uint32_t variant) {
    if (variant == 1u) return exec_gelu_tanh_row(x, dst, n);
    if (variant == 2u) return exec_gelu_quick_row(x, dst, n);
    return exec_gelu_erf_row(x, dst, n);
}

typedef struct { const ampk_model *m; uint32_t op, fl, v0, v1, v2, i0, i1, pos; const uint8_t *pe_q; uint32_t emb; } elem_ctx;

/* Parallel row worker for ADD, MUL, SILU, SWIGLU, GELU, and POS_EMBED (4-wide SIMD, 0-ULP bit-exact). */
AMPK_COLD_OP
static int elem_worker(void *p, uint32_t tid, uint32_t begin, uint32_t end) {
    (void)tid;
    const elem_ctx *c = (const elem_ctx *)p;
    const ampk_model *m = c->m;
    if (c->op == AMPK_OP_ADD || c->op == AMPK_OP_MUL) {
        for (uint32_t r = begin; r < end; r++) {
            const float *a = (const float *)(const void *)view_buf_row(m, c->v0, r);
            const float *b = (const float *)(const void *)view_buf_row(m, c->v1, r);
            float *d = (float *)(void *)view_buf_row(m, c->v2, r);
            if (c->op == AMPK_OP_ADD) text_add_row(a, b, d, c->i0);
            else text_mul_row(a, b, d, c->i0);
        }
        return AMPK_OK;
    }
    if (c->op == AMPK_OP_SILU) {
        for (uint32_t r = begin; r < end; r++) {
            int rc = exec_silu_swiglu_row((const float *)(const void *)view_buf_row(m, c->v0, r), NULL,
                                          (float *)(void *)view_buf_row(m, c->v1, r), c->i0);
            if (rc != AMPK_OK) return rc;
        }
        return AMPK_OK;
    }
    if (c->op == AMPK_OP_GELU) {
        for (uint32_t r = begin; r < end; r++) {
            int rc = exec_gelu_row((const float *)(const void *)view_buf_row(m, c->v0, r),
                                   (float *)(void *)view_buf_row(m, c->v1, r), c->i0, c->i1);
            if (rc != AMPK_OK) return rc;
        }
        return AMPK_OK;
    }
    if (c->op == AMPK_OP_SWIGLU) {
        int quant32 = (c->fl & AMPK_OPF_QUANT_A8_32) != 0u;
        int quant256 = (c->fl & AMPK_OPF_QUANT_A8_256) != 0u;
        for (uint32_t r = begin; r < end; r++) {
            const float *in = (const float *)(const void *)view_buf_row(m, c->v0, r);
            uint8_t *dst = view_buf_row(m, c->v1, r);
            if (!quant32 && !quant256) {
                int rc = exec_silu_swiglu_row(in, in + c->i0, (float *)(void *)dst, c->i0);
                if (rc != AMPK_OK) return rc;
            } else {
                uint32_t bsz = quant32 ? 32u : 256u;
                uint32_t obytes = quant32 ? AMPK_A8_32_BYTES : AMPK_A8_256_BYTES;
                uint32_t nb = c->i0 / bsz;
                for (uint32_t blk = 0; blk < nb; blk++) {
                    float tmp[256];
                    int rc = exec_silu_swiglu_row(in + bsz * blk, in + c->i0 + bsz * blk, tmp, bsz);
                    if (rc != AMPK_OK) return rc;
                    uint8_t *out_p = dst + (uint64_t)blk * obytes;
                    rc = quant32 ? m->tier->quant_a8_32(tmp, 32u, out_p) : m->tier->quant_a8_256(tmp, 256u, out_p);
                    if (rc != AMPK_OK) return rc;
                }
            }
        }
        return AMPK_OK;
    }
    if (c->op == AMPK_OP_POS_EMBED) {
        for (uint32_t r = begin; r < end; r++) {
            const float *x = (const float *)(const void *)view_buf_row(m, c->v0, r);
            const float *pe = (const float *)(const void *)(c->pe_q + (uint64_t)(c->pos + r) * 4u * c->emb);
            float *d = (float *)(void *)view_buf_row(m, c->v2, r);
            text_add_row(x, pe, d, c->emb);
        }
        return AMPK_OK;
    }
    return AMPK_ERR_UNSUPPORTED;
}

typedef struct { const ampk_model *m; const float *in; uint8_t *dst; uint32_t dim; int quant32; } swiglu_blk_ctx;

AMPK_COLD_OP
static int swiglu_blk_worker(void *p, uint32_t tid, uint32_t begin, uint32_t end) {
    (void)tid;
    const swiglu_blk_ctx *c = (const swiglu_blk_ctx *)p;
    uint32_t bsz = c->quant32 ? 32u : 256u;
    uint32_t obytes = c->quant32 ? AMPK_A8_32_BYTES : AMPK_A8_256_BYTES;
    for (uint32_t blk = begin; blk < end; blk++) {
        float tmp[256];
        int rc = exec_silu_swiglu_row(c->in + (uint64_t)bsz * blk, c->in + c->dim + (uint64_t)bsz * blk, tmp, bsz);
        if (rc != AMPK_OK) return rc;
        uint8_t *out_p = c->dst + (uint64_t)blk * obytes;
        rc = c->quant32 ? c->m->tier->quant_a8_32(tmp, 32u, out_p) : c->m->tier->quant_a8_256(tmp, 256u, out_p);
        if (rc != AMPK_OK) return rc;
    }
    return AMPK_OK;
}

/* Ops 7, 8, 9, 10, 11, 17: ADD, MUL, SILU, SWIGLU, GELU, POS_EMBED (parallelized across rows or
 * fused single-row SWIGLU quantization blocks when n == 1 and multi-threaded). */
AMPK_COLD_OP
int ampk_op_elem(const ampk_model *m, uint32_t op, uint32_t fl, const uint32_t *v,
                 uint32_t i0, uint32_t i1, uint32_t pos, uint32_t n) {
    if (op == AMPK_OP_SWIGLU && n == 1u && m->eff_threads > 1u &&
        ((fl & (AMPK_OPF_QUANT_A8_32 | AMPK_OPF_QUANT_A8_256)) != 0u)) {
        int quant32 = (fl & AMPK_OPF_QUANT_A8_32) != 0u;
        uint32_t nb = i0 / (quant32 ? 32u : 256u);
        if (nb >= 2u * m->eff_threads) {
            swiglu_blk_ctx sc = {m, (const float *)(const void *)view_buf_row(m, v[0], 0u),
                                 view_buf_row(m, v[1], 0u), i0, quant32};
            return ampk_run_par(m, nb, swiglu_blk_worker, &sc);
        }
    }
    const uint8_t *pe_q = NULL;
    uint32_t emb = 0u;
    if (op == AMPK_OP_POS_EMBED) {
        ten_ref pt;
        view_ten(m, v[1], &pt);
        pe_q = pt.q;
        emb = ampk_meta32(&m->pi, AMPK_M_EMBED);
    }
    elem_ctx c = {m, op, fl, v[0], v[1], v[2], i0, i1, pos, pe_q, emb};
    return (n >= 2u) ? ampk_run_par(m, n, elem_worker, &c) : elem_worker(&c, 0u, 0u, n);
}

/* Rotate one head vector `src` of length `hd` into `dst` (may alias `src`) using RoPE mode
 * AMPK_ROPE_NORMAL (1: interleaved pairs) or AMPK_ROPE_NEOX (2: half-split). */
AMPK_COLD_OP
static void rope_head(const float *src, float *dst, const float *cos_r, const float *sin_r,
                      uint32_t hd, uint32_t mode) {
    ampk_rope_head_f32(src, dst, cos_r, sin_r, hd, mode);
}

typedef struct { const ampk_model *m; uint32_t v0; const uint8_t *ct_q, *st_q; uint32_t n_heads, hd, mode, pos; } rope_ctx;

AMPK_COLD_OP
static int rope_worker(void *p, uint32_t tid, uint32_t begin, uint32_t end) {
    (void)tid;
    const rope_ctx *c = (const rope_ctx *)p;
    uint32_t half = c->hd / 2u;
    for (uint32_t r = begin; r < end; r++) {
        float *row = (float *)(void *)view_buf_row(c->m, c->v0, r);
        const float *cr = (const float *)(const void *)(c->ct_q + (uint64_t)(c->pos + r) * 4u * half);
        const float *sr = (const float *)(const void *)(c->st_q + (uint64_t)(c->pos + r) * 4u * half);
        for (uint32_t h = 0; h < c->n_heads; h++) {
            rope_head(row + (uint64_t)h * c->hd, row + (uint64_t)h * c->hd, cr, sr, c->hd, c->mode);
        }
    }
    return AMPK_OK;
}

/* Op 18: ROPE (in-place over n_heads heads of head_dim, parallelized when n >= 4). */
AMPK_COLD_OP
static int exec_rope(const ampk_model *m, const uint32_t *v, uint32_t n_heads, uint32_t mode,
                     uint32_t pos, uint32_t n) {
    ten_ref ct, st;
    view_ten(m, v[1], &ct);
    view_ten(m, v[2], &st);
    rope_ctx c = {m, v[0], ct.q, st.q, n_heads, ampk_meta32(&m->pi, AMPK_M_HEAD_DIM), mode, pos};
    return (n >= 4u) ? ampk_run_par(m, n, rope_worker, &c) : rope_worker(&c, 0u, 0u, n);
}

/* Write one KV head row `src` (length hd) into Region 3 or ENCODER_KV at `dst` in F16 or Q8_0
 * (Section 5.7 check point 4). Note on error-path partial writes: when kv_fmt == AMPK_DT_F16
 * encounters a non-finite or overflow element, ampk_store_f16_row may have written valid prefix
 * elements/4-lane blocks to the uncommitted row at `dst` before returning AMPK_ERR_NONFINITE;
 * this is unobservable because STEP poisons the model with committed_pos unchanged (Section 7.2)
 * and Whisper audio_encode invalidates encoder_kv via fail_audio_encode_reset. */
AMPK_COLD_OP
int ampk_store_kv_row(const ampk_model *m, const float *src, uint8_t *dst, uint32_t hd, uint32_t kv_fmt) {
    if (kv_fmt == AMPK_DT_F16) {
        return ampk_store_f16_row(src, dst, hd);
    }
    for (uint32_t j = 0; j < hd; j++) {
        if (!ampk_is_finite(src[j])) return AMPK_ERR_NONFINITE;
    }
    uint8_t a8[8u * AMPK_A8_32_BYTES]; /* hd <= 256 => at most 8 blocks */
    int rc = m->tier->quant_a8_32(src, hd, a8);
    if (rc != AMPK_OK) return rc;
    uint32_t nb = hd / 32u;
    for (uint32_t b = 0; b < nb; b++) {
        const uint8_t *ab = a8 + (uint64_t)b * AMPK_A8_32_BYTES;
        uint8_t *qb = dst + (uint64_t)b * AMPK_Q8_0_BYTES;
        qb[0] = ab[0];
        qb[1] = ab[1];
        AMPK_MEMCPY(qb + 2u, ab + 4u, 32u);
    }
    return AMPK_OK;
}

typedef struct { const ampk_model *m; uint32_t v0, v1; const uint8_t *ct_q, *st_q; uint8_t *k_layer, *v_layer; uint32_t kvh, hd, kv_fmt; int fused; uint32_t rope_mode, pos; } kv_write_ctx;

AMPK_COLD_OP
static int kv_write_worker(void *p, uint32_t tid, uint32_t begin, uint32_t end) {
    (void)tid;
    const kv_write_ctx *c = (const kv_write_ctx *)p;
    const ampk_model *m = c->m;
    for (uint32_t r = begin; r < end; r++) {
        const float *krow = (const float *)(const void *)view_buf_row(m, c->v0, r);
        const float *vrow = (const float *)(const void *)view_buf_row(m, c->v1, r);
        const float *cr = c->fused ? (const float *)(const void *)(c->ct_q + (uint64_t)(c->pos + r) * 4u * (c->hd / 2u)) : NULL;
        const float *sr = c->fused ? (const float *)(const void *)(c->st_q + (uint64_t)(c->pos + r) * 4u * (c->hd / 2u)) : NULL;
        for (uint32_t h = 0; h < c->kvh; h++) {
            const float *kp = krow + (uint64_t)h * c->hd;
            float krot[256];
            if (c->fused) {
                rope_head(kp, krot, cr, sr, c->hd, c->rope_mode);
                kp = krot;
            }
            uint64_t off = (uint64_t)h * m->lay.kv_head_stride + (uint64_t)(c->pos + r) * m->lay.kv_row_bytes;
            int rc = ampk_store_kv_row(m, kp, c->k_layer + off, c->hd, c->kv_fmt);
            if (rc != AMPK_OK) return rc;
            rc = ampk_store_kv_row(m, vrow + (uint64_t)h * c->hd, c->v_layer + off, c->hd, c->kv_fmt);
            if (rc != AMPK_OK) return rc;
        }
    }
    return AMPK_OK;
}

/* Op 19: KV_WRITE into Region 3 at (layer, K/V, kv_head, pos + r), with optional fused RoPE on K. */
AMPK_COLD_OP
static int exec_kv_write(const ampk_model *m, uint32_t fl, const uint32_t *v, uint32_t layer,
                         uint32_t pos, uint32_t n) {
    int fused = (fl & AMPK_OPF_FUSED_ROPE) != 0u;
    ten_ref ct = {0, 0, 0, 0, NULL, NULL}, st = {0, 0, 0, 0, NULL, NULL};
    if (fused) {
        view_ten(m, v[2], &ct);
        view_ten(m, v[3], &st);
    }
    uint8_t *k_layer = m->r3_kv + (uint64_t)layer * m->lay.kv_layer_stride;
    kv_write_ctx c = {m, v[0], v[1], ct.q, st.q, k_layer, k_layer + m->lay.kv_side_stride,
                      ampk_meta32(&m->pi, AMPK_M_KV_HEADS), ampk_meta32(&m->pi, AMPK_M_HEAD_DIM),
                      ampk_meta32(&m->pi, AMPK_M_KV_FORMAT), fused, ampk_meta32(&m->pi, AMPK_M_ROPE_MODE), pos};
    return (n >= 4u) ? ampk_run_par(m, n, kv_write_worker, &c) : kv_write_worker(&c, 0u, 0u, n);
}

typedef struct { const ampk_model *m; const uint8_t *kv_base; uint64_t layer_stride, side_stride, head_stride, row_bytes; uint32_t v_q, v_out, layer, pos, n; int is_causal, by_qhead; uint32_t vis_fixed; float scale; } attn_ctx;

/* Vectorized 0-ULP P*V accumulation for F16 KV row: ot[d] += ej * f32(vp[d]) (zero FMA). */
__attribute__((noinline))
static void attn_acc_v_f16(float *ot, const uint8_t *vp, float ej, uint32_t hd) {
#if defined(__aarch64__)
    uint32_t d = 0u;
    for (; d + 8u <= hd; d += 8u) {
        uint16_t tmp[8];
        AMPK_MEMCPY(tmp, vp + 2u * d, 16);
        uint16x8_t h8 = vld1q_u16(tmp);
        float32x4_t v0 = vcvt_f32_f16(vreinterpret_f16_u16(vget_low_u16(h8)));
        float32x4_t v1 = vcvt_high_f32_f16(vreinterpretq_f16_u16(h8));
        vst1q_f32(ot + d, vaddq_f32(vld1q_f32(ot + d), vmulq_n_f32(v0, ej)));
        vst1q_f32(ot + d + 4u, vaddq_f32(vld1q_f32(ot + d + 4u), vmulq_n_f32(v1, ej)));
    }
    for (; d < hd; d++) {
        float vd = ampk_neon_f16_to_f32(ampk_load_u16(vp + 2u * d));
        ot[d] = ot[d] + ej * vd;
    }
#elif defined(__wasm_simd128__)
    v128_t vej = wasm_f32x4_splat(ej);
    uint32_t d = 0u;
    for (; d + 8u <= hd; d += 8u) {
        v128_t v0, v1;
        ampk_wasm_f16x8_to_f32x4x2(vp + 2u * d, &v0, &v1);
        wasm_v128_store(ot + d, wasm_f32x4_add(wasm_v128_load(ot + d), wasm_f32x4_mul(vej, v0)));
        wasm_v128_store(ot + d + 4u, wasm_f32x4_add(wasm_v128_load(ot + d + 4u), wasm_f32x4_mul(vej, v1)));
    }
    for (; d < hd; d++) {
        float vd = ampk_f16_to_f32(ampk_load_u16(vp + 2u * d));
        ot[d] = ot[d] + ej * vd;
    }
#elif defined(AMPK_X64_SIMD)
    ampk_vf32x4 vej = ampk_x64_splat(ej);
    uint32_t d = 0u;
    for (; d + 8u <= hd; d += 8u) {
        ampk_x64_st4(ot + d, ampk_x64_ld4(ot + d) + vej * ampk_x64_f16x4_to_f32x4(vp + 2u * d));
        ampk_x64_st4(ot + d + 4u, ampk_x64_ld4(ot + d + 4u) + vej * ampk_x64_f16x4_to_f32x4(vp + 2u * (d + 4u)));
    }
    for (; d < hd; d++) {
        float vd = ampk_f16_to_f32(ampk_load_u16(vp + 2u * d));
        ot[d] = ot[d] + ej * vd;
    }
#else
    for (uint32_t d = 0u; d < hd; d++) {
        float vd = ampk_f16_to_f32(ampk_load_u16(vp + 2u * d));
        ot[d] = ot[d] + ej * vd;
    }
#endif
}

#if defined(__aarch64__)
/* Accumulate 16 signed int8 values scaled by dv then ej into oh[0..15] (0-ULP, zero FMA). */
static inline void attn_acc_v_q8_16_neon(float *oh, const uint8_t *qp, float dv, float ej) {
    int8x16_t q16 = vld1q_s8((const int8_t *)qp);
    int16x8_t lo16 = vmovl_s8(vget_low_s8(q16));
    int16x8_t hi16 = vmovl_s8(vget_high_s8(q16));
    float32x4_t q0 = vcvtq_f32_s32(vmovl_s16(vget_low_s16(lo16)));
    float32x4_t q1 = vcvtq_f32_s32(vmovl_s16(vget_high_s16(lo16)));
    float32x4_t q2 = vcvtq_f32_s32(vmovl_s16(vget_low_s16(hi16)));
    float32x4_t q3 = vcvtq_f32_s32(vmovl_s16(vget_high_s16(hi16)));
    vst1q_f32(oh + 0u,  vaddq_f32(vld1q_f32(oh + 0u),  vmulq_n_f32(vmulq_n_f32(q0, dv), ej)));
    vst1q_f32(oh + 4u,  vaddq_f32(vld1q_f32(oh + 4u),  vmulq_n_f32(vmulq_n_f32(q1, dv), ej)));
    vst1q_f32(oh + 8u,  vaddq_f32(vld1q_f32(oh + 8u),  vmulq_n_f32(vmulq_n_f32(q2, dv), ej)));
    vst1q_f32(oh + 12u, vaddq_f32(vld1q_f32(oh + 12u), vmulq_n_f32(vmulq_n_f32(q3, dv), ej)));
}
#elif defined(__wasm_simd128__)
/* Accumulate 16 signed int8 values scaled by vdv then vej into oh[0..15] (0-ULP, zero FMA). */
static inline void attn_acc_v_q8_16_wasm(float *oh, const uint8_t *qp, v128_t vdv, v128_t vej) {
    v128_t q16 = wasm_v128_load(qp);
    v128_t lo16 = wasm_i16x8_extend_low_i8x16(q16);
    v128_t hi16 = wasm_i16x8_extend_high_i8x16(q16);
    v128_t q0 = wasm_f32x4_convert_i32x4(wasm_i32x4_extend_low_i16x8(lo16));
    v128_t q1 = wasm_f32x4_convert_i32x4(wasm_i32x4_extend_high_i16x8(lo16));
    v128_t q2 = wasm_f32x4_convert_i32x4(wasm_i32x4_extend_low_i16x8(hi16));
    v128_t q3 = wasm_f32x4_convert_i32x4(wasm_i32x4_extend_high_i16x8(hi16));
    wasm_v128_store(oh + 0u,  wasm_f32x4_add(wasm_v128_load(oh + 0u),  wasm_f32x4_mul(vej, wasm_f32x4_mul(vdv, q0))));
    wasm_v128_store(oh + 4u,  wasm_f32x4_add(wasm_v128_load(oh + 4u),  wasm_f32x4_mul(vej, wasm_f32x4_mul(vdv, q1))));
    wasm_v128_store(oh + 8u,  wasm_f32x4_add(wasm_v128_load(oh + 8u),  wasm_f32x4_mul(vej, wasm_f32x4_mul(vdv, q2))));
    wasm_v128_store(oh + 12u, wasm_f32x4_add(wasm_v128_load(oh + 12u), wasm_f32x4_mul(vej, wasm_f32x4_mul(vdv, q3))));
}
#endif

/* Vectorized 0-ULP P*V accumulation for Q8_0 KV row: vd = dv * (float)q, then ot += ej * vd (zero FMA,
 * zero reassociation of ej * dv so subnormal/overflow rounding matches scalar bit-for-bit). */
__attribute__((noinline))
static void attn_acc_v_q8_0(float *ot, const uint8_t *vp, float ej, uint32_t nb) {
#if defined(__aarch64__)
    for (uint32_t b = 0u; b < nb; b++) {
        const uint8_t *vb = vp + (uint64_t)b * AMPK_Q8_0_BYTES;
        float dv = ampk_neon_f16_to_f32(ampk_load_u16(vb));
#if defined(__clang__)
#pragma clang loop unroll(disable)
#endif
        for (uint32_t h = 0u; h < 2u; h++) attn_acc_v_q8_16_neon(ot + 32u * b + h * 16u, vb + 2u + h * 16u, dv, ej);
    }
#elif defined(__wasm_simd128__)
    v128_t vej = wasm_f32x4_splat(ej);
    for (uint32_t b = 0u; b < nb; b++) {
        const uint8_t *vb = vp + (uint64_t)b * AMPK_Q8_0_BYTES;
        v128_t vdv = wasm_f32x4_splat(ampk_f16_to_f32(ampk_load_u16(vb)));
        float *ob = ot + 32u * b;
        attn_acc_v_q8_16_wasm(ob, vb + 2u, vdv, vej);
        attn_acc_v_q8_16_wasm(ob + 16u, vb + 18u, vdv, vej);
    }
#else
    for (uint32_t b = 0u; b < nb; b++) {
        const uint8_t *vb = vp + (uint64_t)b * AMPK_Q8_0_BYTES;
        float dv = ampk_f16_to_f32(ampk_load_u16(vb));
        for (uint32_t k = 0u; k < 32u; k++) {
            float vd = dv * (float)(int8_t)vb[2u + k];
            ot[32u * b + k] = ot[32u * b + k] + ej * vd;
        }
    }
#endif
}

/* Causal or cross-attention work items over packed F16/Q8_0 KV storage (Section 5.6):
 * item = row * kv_heads + kvh (or row * heads + qh when n * kvh < eff_threads). Hot inner kernels
 * (text_dot_f16_f32, ampk_expdiff_row_f32, attn_acc_v_f16, attn_acc_v_q8_0) run full -O2. */
AMPK_COLD_OP
static int attn_worker(void *p, uint32_t tid, uint32_t begin, uint32_t end) {
    const attn_ctx *c = (const attn_ctx *)p;
    const ampk_model *m = c->m;
    const ampk_tier *tier = m->tier;
    uint32_t heads = ampk_meta32(&m->pi, AMPK_M_HEADS);
    uint32_t kvh = ampk_meta32(&m->pi, AMPK_M_KV_HEADS);
    uint32_t hd = ampk_meta32(&m->pi, AMPK_M_HEAD_DIM);
    uint32_t kv_fmt = ampk_meta32(&m->pi, AMPK_M_KV_FORMAT);
    uint32_t qpk = heads / kvh;
    uint32_t nb = hd / 32u;
    uint8_t *scr = m->r4_scratch + (uint64_t)tid * m->lay.per_thread_scratch;
    float *scores = (float *)(void *)scr;                           /* qpk * 64 floats */
    float *M_arr = scores + (uint64_t)qpk * 64u;                    /* qpk floats */
    float *L_arr = M_arr + qpk;                                     /* qpk floats */
    float *O_arr = L_arr + qpk;                                     /* qpk * hd floats */
    const uint8_t *k_layer = c->kv_base + (uint64_t)c->layer * c->layer_stride;
    const uint8_t *v_layer = k_layer + c->side_stride;

    for (uint32_t item = begin; item < end; item++) {
        uint32_t row = c->by_qhead ? (item / heads) : (item / kvh);
        uint32_t kh = c->by_qhead ? ((item % heads) / qpk) : (item % kvh);
        uint32_t qi_start = c->by_qhead ? (item % qpk) : 0u;
        uint32_t qi_end = c->by_qhead ? (qi_start + 1u) : qpk;
        uint32_t vis = c->is_causal ? (c->pos + row + 1u) : c->vis_fixed;
        const float *q_row = (const float *)(const void *)view_buf_row(m, c->v_q, row);
        float *out_row = (float *)(void *)view_buf_row(m, c->v_out, row);
        const uint8_t *k_head = k_layer + (uint64_t)kh * c->head_stride;
        const uint8_t *v_head = v_layer + (uint64_t)kh * c->head_stride;

        for (uint32_t qi0 = qi_start; qi0 < qi_end; qi0 += 4u) {
            uint32_t qc = (qi_end - qi0 < 4u) ? (qi_end - qi0) : 4u;
            uint8_t q_a8[4u][8u * AMPK_A8_32_BYTES]; /* 1,152 B bounded stack for up to 4 GQA heads */
            /* Within a <=4-head GQA chunk, Q8_0 query quantization (AMPK_ERR_RANGE / AMPK_ERR_NONFINITE)
             * runs for all qc heads before per-tile K/V scoring; both failure codes are permitted by
             * Section 5.7 (bit identity is a property of successful calls). */
            for (uint32_t ci = 0u; ci < qc; ci++) {
                uint32_t qi = qi0 + ci;
                if (kv_fmt == AMPK_DT_Q8_0) {
                    int rc = tier->quant_a8_32(q_row + (uint64_t)(kh * qpk + qi) * hd, hd, q_a8[ci]);
                    if (rc != AMPK_OK) return rc;
                }
                M_arr[qi] = 0.0f;
                L_arr[qi] = 0.0f;
            }
            for (uint32_t t0 = 0u; t0 < vis; t0 += 64u) {
                uint32_t tlen = (vis - t0 < 64u) ? (vis - t0) : 64u;
                for (uint32_t ci = 0u; ci < qc; ci++) {
                    uint32_t qi = qi0 + ci;
                    uint32_t qh = kh * qpk + qi;
                    const float *qp = q_row + (uint64_t)qh * hd;
                    float *sc = scores + (uint64_t)qi * 64u;
                    float *O = O_arr + (uint64_t)qi * hd;
                    float m_t = 0.0f;
                    for (uint32_t j = 0u; j < tlen; j++) {
                        const uint8_t *kp = k_head + (uint64_t)(t0 + j) * c->row_bytes;
                        float dot = (kv_fmt == AMPK_DT_F16) ? text_dot_f16_f32(kp, qp, hd)
                                                            : tier->dot_q8_0(kp, q_a8[ci], nb);
                        float sj = dot * c->scale;
                        if (!ampk_is_finite(sj)) return AMPK_ERR_NONFINITE;
                        sc[j] = sj;
                        m_t = (j == 0u) ? sj : ampk_fmax(m_t, sj);
                    }
                    float ot[256];
                    if (m->record_sp && m->pool && tid > 0u && item == begin && qi == qi_start && t0 == 0u) {
                        m->record_sp(m->pool, tid, (uintptr_t)&ot[0]);
                    }
                    ampk_expdiff_row_f32(sc, m_t, tlen);
                    float l_t = ampk_sum_f32(sc, tlen);
                    for (uint32_t d = 0u; d < hd; d++) ot[d] = 0.0f;
                    for (uint32_t j = 0u; j < tlen; j++) {
                        float ej = sc[j];
                        const uint8_t *vp = v_head + (uint64_t)(t0 + j) * c->row_bytes;
                        if (kv_fmt == AMPK_DT_F16) attn_acc_v_f16(ot, vp, ej, hd);
                        else attn_acc_v_q8_0(ot, vp, ej, nb);
                    }
                    if (t0 == 0u) {
                        M_arr[qi] = m_t;
                        L_arr[qi] = l_t;
                        for (uint32_t d = 0u; d < hd; d++) O[d] = ot[d];
                    } else {
                        float m_new = ampk_fmax(M_arr[qi], m_t);
                        float a = text_expdiff_scalar(M_arr[qi], m_new);
                        float b = text_expdiff_scalar(m_t, m_new);
                        L_arr[qi] = L_arr[qi] * a + l_t * b;
                        ampk_attn_rescale_f32(O, ot, a, b, hd);
                        M_arr[qi] = m_new;
                    }
                }
            }
            for (uint32_t ci = 0u; ci < qc; ci++) {
                uint32_t qi = qi0 + ci;
                uint32_t qh = kh * qpk + qi;
                ampk_div_scalar_row_f32(O_arr + (uint64_t)qi * hd, L_arr[qi], out_row + (uint64_t)qh * hd, hd);
            }
        }
    }
    return AMPK_OK;
}

/* Shared KV-backed attention dispatcher for causal ATTN (Region 3) and CROSS_ATTN (ENCODER_KV). */
AMPK_COLD_OP
int ampk_op_kv_attn(const ampk_model *m, const uint32_t *v, const uint8_t *kv_base,
                    uint64_t layer_stride, uint64_t side_stride, uint64_t head_stride, uint64_t row_bytes,
                    uint32_t layer, float scale, uint32_t pos, uint32_t n, int is_causal, uint32_t vis_fixed) {
    attn_ctx c;
    c.m = m;
    c.kv_base = kv_base;
    c.layer_stride = layer_stride;
    c.side_stride = side_stride;
    c.head_stride = head_stride;
    c.row_bytes = row_bytes;
    c.v_q = v[0];
    c.v_out = v[1];
    c.layer = layer;
    c.pos = pos;
    c.n = n;
    c.is_causal = is_causal;
    c.vis_fixed = vis_fixed;
    c.scale = scale;
    uint32_t kvh = ampk_meta32(&m->pi, AMPK_M_KV_HEADS);
    uint32_t heads = ampk_meta32(&m->pi, AMPK_M_HEADS);
    int by_qh = (m->eff_threads > 1u && n * kvh < m->eff_threads && heads > kvh);
    c.by_qhead = by_qh;
    uint32_t total = by_qh ? (n * heads) : (n * kvh);
    return (is_causal && n >= 4u) ? ampk_run_par_dyn(m, total, attn_worker, &c)
                                  : run_par(m, total, attn_worker, &c);
}

/* Op 20: causal ATTN over Region 3. */
static int exec_attn(const ampk_model *m, const uint32_t *v, uint32_t layer, float scale, uint32_t pos, uint32_t n) {
    return ampk_op_kv_attn(m, v, m->r3_kv, m->lay.kv_layer_stride, m->lay.kv_side_stride,
                           m->lay.kv_head_stride, m->lay.kv_row_bytes, layer, scale, pos, n, 1, 0u);
}

/* Op 21: LOGITS (projects ONLY row n - 1 into LOGITS_OUT and checks every logit finite). */
AMPK_COLD_OP
static int exec_logits(const ampk_model *m, const uint32_t *v, uint32_t n) {
    matmul_ctx c;
    c.m = m;
    view_ten(m, v[1], &c.wt);
    const uint8_t *last_row = view_buf_row(m, v[0], n - 1u);
    const uint8_t *in_p = last_row;
    if (c.wt.dt == AMPK_DT_Q4_0 || c.wt.dt == AMPK_DT_Q8_0) {
        int rc = m->tier->quant_a8_32((const float *)(const void *)last_row, c.wt.d0, m->r4_scratch);
        if (rc != AMPK_OK) return rc;
        in_p = m->r4_scratch;
    } else if (c.wt.dt == AMPK_DT_Q4_K || c.wt.dt == AMPK_DT_Q6_K) {
        int rc = m->tier->quant_a8_256((const float *)(const void *)last_row, c.wt.d0, m->r4_scratch);
        if (rc != AMPK_OK) return rc;
        in_p = m->r4_scratch;
    }
    c.bias = NULL;
    c.v_in = 0u;
    c.v_out = 0u;
    c.n_rows = 1u;
    c.single_in = in_p;
    c.single_out = (float *)(void *)m->role_ptr[AMPK_ROLE_LOGITS_OUT];
    c.check_finite = 1;
    return run_par(m, matmul_items(m->tier, c.wt.rows, c.wt.layout, c.wt.dt, 1u), matmul_worker, &c);
}

/* Execute the STEP program for `n` tokens at `pos`. When `run_terminal == 0` (non-final prefill
 * chunk, Section 7.2), terminal LOGITS / LOGIT_RULES ops are skipped. */
AMPK_COLD_OP
int ampk_exec_step(ampk_model *m, uint32_t pos, uint32_t n, int run_terminal) {
    uint32_t np = ampk_le32(m->plan_sec + AMPK_P_PROGRAMS);
    uint32_t nv = ampk_le32(m->plan_sec + AMPK_P_VIEWS);
    const uint8_t *ops_base = m->plan_sec + AMPK_PLAN_HEADER + 16ull * np + 32ull * nv;
    for (uint32_t idx = 0; idx < m->step_op_count; idx++) {
        const uint8_t *o = ops_base + 64ull * (m->step_first_op + idx);
        uint32_t op = ampk_le16(o + AMPK_O_OPCODE);
        uint32_t fl = ampk_le16(o + AMPK_O_FLAGS);
        uint32_t v[6];
        for (uint32_t k = 0; k < 6u; k++) v[k] = ampk_le32(o + AMPK_O_VIEWS + 4u * k);
        uint32_t i0 = ampk_le32(o + AMPK_O_INTS);
        uint32_t i1 = ampk_le32(o + AMPK_O_INTS + 4u);
        float f0 = ampk_bits_f32(ampk_le32(o + AMPK_O_F32));
        int rc = AMPK_OK;
        switch (op) {
            case AMPK_OP_EMBED: rc = exec_embed(m, v, n); break;
            case AMPK_OP_RMSNORM:
            case AMPK_OP_LAYERNORM: rc = ampk_op_norm(m, op, fl, v, i0, f0, n); break;
            case AMPK_OP_HEAD_RMSNORM: rc = exec_head_rmsnorm(m, v, i0, f0, n); break;
            case AMPK_OP_QUANT_A8: rc = ampk_op_quant_a8(m, fl, v, i0, n); break;
            case AMPK_OP_MATMUL: rc = ampk_op_matmul(m, fl, v, n); break;
            case AMPK_OP_ADD:
            case AMPK_OP_MUL:
            case AMPK_OP_SILU:
            case AMPK_OP_SWIGLU:
            case AMPK_OP_GELU:
            case AMPK_OP_POS_EMBED: rc = ampk_op_elem(m, op, fl, v, i0, i1, pos, n); break;
            case AMPK_OP_ROPE: rc = exec_rope(m, v, i0, i1, pos, n); break;
            case AMPK_OP_KV_WRITE: rc = exec_kv_write(m, fl, v, i0, pos, n); break;
            case AMPK_OP_ATTN: rc = exec_attn(m, v, i0, f0, pos, n); break;
            case AMPK_OP_CROSS_ATTN: rc = ampk_exec_cross_attn(m, v, i0, f0, n); break;
            case AMPK_OP_LOGITS: rc = run_terminal ? exec_logits(m, v, n) : AMPK_OK; break;
            case AMPK_OP_LOGIT_RULES: rc = run_terminal ? ampk_exec_logit_rules(m, pos + n) : AMPK_OK; break;
            default: rc = AMPK_ERR_UNSUPPORTED; break;
        }
        if (rc != AMPK_OK) return rc;
    }
    return AMPK_OK;
}
