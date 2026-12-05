#ifndef ALIEN_ML_RT_HSTU_OPS_H
#define ALIEN_ML_RT_HSTU_OPS_H

/* -------------------------------------------------------------------------
 * Fused Tiled Jagged Flash-HSTU Attention (ICML 2024 HSTU + FlashAttention-2)
 *
 * O(S)-memory tiled CPU implementation with AVX-512F outer-product FMA
 * microkernels and portable C11 scalar fallback. Zero [B, H, S, S] allocation.
 *
 * Forward (HSTU_ATTN_FWD):
 *   Q, K, V : [total_L, H, D] f32
 *   offsets : [B + 1] i64 or i32 (CSR sequence boundaries, 0 = off[0] <= ... <= off[B] = total_L)
 *   rel_bias: optional [bias_H, 2 * max_S - 1] f32 (bias_H in {1, H}) or NULL
 *   O       : [total_L, H, D] f32
 *
 * Backward (HSTU_ATTN_BWD):
 *   dO, Q, K, V, offsets, rel_bias -> packed f32 buffer:
 *     [dQ (n_qkv) | dK (n_qkv) | dV (n_qkv) | d_rel_bias (bias_numel)]
 * ------------------------------------------------------------------------- */

#define HSTU_BR 32
#define HSTU_BC 32
#define HSTU_DC 64
/* Fixed number of d_rel_bias partial buffers in the parallel backward (never the live thread count),
 * so the reduction order and thus every output bit is independent of scheduling and ALIEN_ML_THREADS. */
#define HSTU_BWD_BIAS_CHUNKS 16

#include <float.h>

static inline int64_t hstu_read_off(const RtSlot *offs, int64_t idx) {
    if (offs->dtype == DT_I64) return ((const int64_t *)offs->host_ptr)[idx];
    return (int64_t)((const int32_t *)offs->host_ptr)[idx];
}

static inline float hstu_norm_scale(int64_t L_b, int64_t max_S, int norm_mode) {
    if (norm_mode == 0) return (max_S > 0) ? (1.0f / (float)max_S) : 0.0f;
    if (norm_mode == 1) return (L_b > 0) ? (1.0f / (float)L_b) : 0.0f;
    return 1.0f;
}

static inline void hstu_silu_and_grad_scalar(float s, float *out_silu, float *out_dsilu) {
    uint32_t u = rt_f32_bits(s), ax = u & 0x7fffffffu;
    if (ax > 0x7f800000u) {
        *out_silu = s;
        *out_dsilu = s;
        return;
    }
    if (ax > rt_f32_abs_bits(87.0f)) {
        if (u >> 31) {
            *out_silu = 0.0f;
            *out_dsilu = 0.0f;
        } else {
            *out_silu = s;
            *out_dsilu = 1.0f;
        }
        return;
    }
    float sig, one_m_sig;
    if (!(u >> 31)) {
        float e = expf(-s);
        float inv = 1.0f / (1.0f + e);
        sig = inv;
        one_m_sig = e * inv;
    } else {
        float e = expf(s);
        float inv = 1.0f / (1.0f + e);
        sig = e * inv;
        one_m_sig = inv;
    }
    *out_silu = s * sig;
    *out_dsilu = sig * (1.0f + s * one_m_sig);
}

static inline float hstu_silu_scalar(float s) {
    uint32_t u = rt_f32_bits(s), ax = u & 0x7fffffffu;
    if (ax > 0x7f800000u) return s;
    if (ax > rt_f32_abs_bits(87.0f)) return (u >> 31) ? 0.0f : s;
    if (!(u >> 31)) {
        float e = expf(-s);
        return s / (1.0f + e);
    }
    float e = expf(s);
    return s * (e / (1.0f + e));
}

#if defined(__AVX512F__)
static inline __mmask16 hstu_mask16(int count) {
    if (count >= 16) return (__mmask16)0xFFFFu;
    if (count <= 0) return (__mmask16)0u;
    return (__mmask16)((1u << (unsigned)count) - 1u);
}

static inline __m512 hstu_silu_scaled_avx512(__m512 s, __m512 norm_scale) {
    const __m512 vzero = _mm512_setzero_ps();
    const __m512 vone  = _mm512_set1_ps(1.0f);
    const __m512i vabs_mask = _mm512_set1_epi32(0x7fffffff);
    const __m512i v87_i = _mm512_set1_epi32((int)rt_f32_abs_bits(87.0f));
    const __m512i vinf_i = _mm512_set1_epi32(0x7f800000);

    __m512i vsi = _mm512_castps_si512(s);
    __m512i abits = _mm512_and_si512(vsi, vabs_mask);
    __mmask16 bad = _mm512_cmpgt_epi32_mask(abits, v87_i);
    __mmask16 nan_m = _mm512_cmpgt_epi32_mask(abits, vinf_i);
    __mmask16 sign_m = _mm512_cmplt_epi32_mask(vsi, _mm512_setzero_si512());
    __mmask16 lt_m87 = bad & (__mmask16)~nan_m & sign_m;
    __mmask16 gt_87  = bad & (__mmask16)~nan_m & (__mmask16)~sign_m;

    __m512 sc = _mm512_mask_mov_ps(s, bad, vzero);
    __m512 ax_c = _mm512_castsi512_ps(_mm512_and_si512(_mm512_castps_si512(sc), vabs_mask));
    __m512 e = rt_avx512_exp_ps(_mm512_sub_ps(vzero, ax_c));
    __m512 inv = _mm512_div_ps(vone, _mm512_add_ps(vone, e));

    __mmask16 neg_m = _mm512_cmp_ps_mask(sc, vzero, _CMP_LT_OQ);
    __m512 sig = _mm512_mask_blend_ps(neg_m, inv, _mm512_mul_ps(e, inv));

    __m512 silu = _mm512_mul_ps(sc, sig);
    silu = _mm512_mask_blend_ps(gt_87, silu, s);
    silu = _mm512_mask_blend_ps(lt_m87, silu, vzero);
    __m512 scaled = _mm512_mul_ps(silu, norm_scale);
    return _mm512_mask_blend_ps(nan_m, scaled, s);
}

static inline void hstu_silu_and_grad_avx512(__m512 s, __m512 *out_silu, __m512 *out_dsilu) {
    const __m512 vzero = _mm512_setzero_ps();
    const __m512 vone  = _mm512_set1_ps(1.0f);
    const __m512i vabs_mask = _mm512_set1_epi32(0x7fffffff);
    const __m512i v87_i = _mm512_set1_epi32((int)rt_f32_abs_bits(87.0f));
    const __m512i vinf_i = _mm512_set1_epi32(0x7f800000);

    __m512i vsi = _mm512_castps_si512(s);
    __m512i abits = _mm512_and_si512(vsi, vabs_mask);
    __mmask16 bad = _mm512_cmpgt_epi32_mask(abits, v87_i);
    __mmask16 nan_m = _mm512_cmpgt_epi32_mask(abits, vinf_i);
    __mmask16 sign_m = _mm512_cmplt_epi32_mask(vsi, _mm512_setzero_si512());
    __mmask16 lt_m87 = bad & (__mmask16)~nan_m & sign_m;
    __mmask16 gt_87  = bad & (__mmask16)~nan_m & (__mmask16)~sign_m;

    __m512 sc = _mm512_mask_mov_ps(s, bad, vzero);
    __m512 ax_c = _mm512_castsi512_ps(_mm512_and_si512(_mm512_castps_si512(sc), vabs_mask));
    __m512 e = rt_avx512_exp_ps(_mm512_sub_ps(vzero, ax_c));
    __m512 inv = _mm512_div_ps(vone, _mm512_add_ps(vone, e));
    __m512 e_inv = _mm512_mul_ps(e, inv);

    __mmask16 neg_m = _mm512_cmp_ps_mask(sc, vzero, _CMP_LT_OQ);
    __m512 sig = _mm512_mask_blend_ps(neg_m, inv, e_inv);
    __m512 one_m_sig = _mm512_mask_blend_ps(neg_m, e_inv, inv);

    __m512 silu = _mm512_mul_ps(sc, sig);
    silu = _mm512_mask_blend_ps(gt_87, silu, s);
    silu = _mm512_mask_blend_ps(lt_m87, silu, vzero);
    silu = _mm512_mask_blend_ps(nan_m, silu, s);

    __m512 dsilu = _mm512_mul_ps(sig, _mm512_fmadd_ps(sc, one_m_sig, vone));
    dsilu = _mm512_mask_blend_ps(gt_87, dsilu, vone);
    dsilu = _mm512_mask_blend_ps(lt_m87, dsilu, vzero);
    dsilu = _mm512_mask_blend_ps(nan_m, dsilu, s);

    *out_silu = silu;
    *out_dsilu = dsilu;
}

/* Compute C_tile[m][32] = A[0..m, 0..D] @ B[0..n, 0..D]^T (m <= 32, n <= 32). */
static void hstu_qk_tile_avx512(const float *A_base, const float *B_base,
                                int64_t row_st, int m, int n, int64_t D,
                                float *C_tile) {
    _Alignas(64) float B_T[HSTU_DC * HSTU_BC];
    memset(C_tile, 0, (size_t)m * HSTU_BC * sizeof(float));

    for (int64_t d0 = 0; d0 < D; d0 += HSTU_DC) {
        int dc = (D - d0 < HSTU_DC) ? (int)(D - d0) : HSTU_DC;
        /* Pack B[0..n, d0..d0+dc] transposed into B_T[dc][32]. */
        for (int dd = 0; dd < dc; ++dd) {
            float *bt_row = B_T + dd * HSTU_BC;
            for (int j = 0; j < n; ++j) {
                bt_row[j] = B_base[(int64_t)j * row_st + d0 + dd];
            }
            for (int j = n; j < HSTU_BC; ++j) {
                bt_row[j] = 0.0f;
            }
        }

        int r = 0;
        for (; r + 8 <= m; r += 8) {
            __m512 c00 = _mm512_load_ps(C_tile + (r + 0) * HSTU_BC);
            __m512 c01 = _mm512_load_ps(C_tile + (r + 0) * HSTU_BC + 16);
            __m512 c10 = _mm512_load_ps(C_tile + (r + 1) * HSTU_BC);
            __m512 c11 = _mm512_load_ps(C_tile + (r + 1) * HSTU_BC + 16);
            __m512 c20 = _mm512_load_ps(C_tile + (r + 2) * HSTU_BC);
            __m512 c21 = _mm512_load_ps(C_tile + (r + 2) * HSTU_BC + 16);
            __m512 c30 = _mm512_load_ps(C_tile + (r + 3) * HSTU_BC);
            __m512 c31 = _mm512_load_ps(C_tile + (r + 3) * HSTU_BC + 16);
            __m512 c40 = _mm512_load_ps(C_tile + (r + 4) * HSTU_BC);
            __m512 c41 = _mm512_load_ps(C_tile + (r + 4) * HSTU_BC + 16);
            __m512 c50 = _mm512_load_ps(C_tile + (r + 5) * HSTU_BC);
            __m512 c51 = _mm512_load_ps(C_tile + (r + 5) * HSTU_BC + 16);
            __m512 c60 = _mm512_load_ps(C_tile + (r + 6) * HSTU_BC);
            __m512 c61 = _mm512_load_ps(C_tile + (r + 6) * HSTU_BC + 16);
            __m512 c70 = _mm512_load_ps(C_tile + (r + 7) * HSTU_BC);
            __m512 c71 = _mm512_load_ps(C_tile + (r + 7) * HSTU_BC + 16);

            const float *a0 = A_base + (int64_t)(r + 0) * row_st + d0;
            const float *a1 = A_base + (int64_t)(r + 1) * row_st + d0;
            const float *a2 = A_base + (int64_t)(r + 2) * row_st + d0;
            const float *a3 = A_base + (int64_t)(r + 3) * row_st + d0;
            const float *a4 = A_base + (int64_t)(r + 4) * row_st + d0;
            const float *a5 = A_base + (int64_t)(r + 5) * row_st + d0;
            const float *a6 = A_base + (int64_t)(r + 6) * row_st + d0;
            const float *a7 = A_base + (int64_t)(r + 7) * row_st + d0;

            for (int dd = 0; dd < dc; ++dd) {
                __m512 b0 = _mm512_load_ps(B_T + dd * HSTU_BC);
                __m512 b1 = _mm512_load_ps(B_T + dd * HSTU_BC + 16);
                __m512 q0 = _mm512_set1_ps(a0[dd]);
                __m512 q1 = _mm512_set1_ps(a1[dd]);
                __m512 q2 = _mm512_set1_ps(a2[dd]);
                __m512 q3 = _mm512_set1_ps(a3[dd]);
                c00 = _mm512_fmadd_ps(q0, b0, c00); c01 = _mm512_fmadd_ps(q0, b1, c01);
                c10 = _mm512_fmadd_ps(q1, b0, c10); c11 = _mm512_fmadd_ps(q1, b1, c11);
                c20 = _mm512_fmadd_ps(q2, b0, c20); c21 = _mm512_fmadd_ps(q2, b1, c21);
                c30 = _mm512_fmadd_ps(q3, b0, c30); c31 = _mm512_fmadd_ps(q3, b1, c31);
                __m512 q4 = _mm512_set1_ps(a4[dd]);
                __m512 q5 = _mm512_set1_ps(a5[dd]);
                __m512 q6 = _mm512_set1_ps(a6[dd]);
                __m512 q7 = _mm512_set1_ps(a7[dd]);
                c40 = _mm512_fmadd_ps(q4, b0, c40); c41 = _mm512_fmadd_ps(q4, b1, c41);
                c50 = _mm512_fmadd_ps(q5, b0, c50); c51 = _mm512_fmadd_ps(q5, b1, c51);
                c60 = _mm512_fmadd_ps(q6, b0, c60); c61 = _mm512_fmadd_ps(q6, b1, c61);
                c70 = _mm512_fmadd_ps(q7, b0, c70); c71 = _mm512_fmadd_ps(q7, b1, c71);
            }

            _mm512_store_ps(C_tile + (r + 0) * HSTU_BC, c00);
            _mm512_store_ps(C_tile + (r + 0) * HSTU_BC + 16, c01);
            _mm512_store_ps(C_tile + (r + 1) * HSTU_BC, c10);
            _mm512_store_ps(C_tile + (r + 1) * HSTU_BC + 16, c11);
            _mm512_store_ps(C_tile + (r + 2) * HSTU_BC, c20);
            _mm512_store_ps(C_tile + (r + 2) * HSTU_BC + 16, c21);
            _mm512_store_ps(C_tile + (r + 3) * HSTU_BC, c30);
            _mm512_store_ps(C_tile + (r + 3) * HSTU_BC + 16, c31);
            _mm512_store_ps(C_tile + (r + 4) * HSTU_BC, c40);
            _mm512_store_ps(C_tile + (r + 4) * HSTU_BC + 16, c41);
            _mm512_store_ps(C_tile + (r + 5) * HSTU_BC, c50);
            _mm512_store_ps(C_tile + (r + 5) * HSTU_BC + 16, c51);
            _mm512_store_ps(C_tile + (r + 6) * HSTU_BC, c60);
            _mm512_store_ps(C_tile + (r + 6) * HSTU_BC + 16, c61);
            _mm512_store_ps(C_tile + (r + 7) * HSTU_BC, c70);
            _mm512_store_ps(C_tile + (r + 7) * HSTU_BC + 16, c71);
        }
        for (; r < m; ++r) {
            __m512 c0 = _mm512_load_ps(C_tile + r * HSTU_BC);
            __m512 c1 = _mm512_load_ps(C_tile + r * HSTU_BC + 16);
            const float *ar = A_base + (int64_t)r * row_st + d0;
            for (int dd = 0; dd < dc; ++dd) {
                __m512 b0 = _mm512_load_ps(B_T + dd * HSTU_BC);
                __m512 b1 = _mm512_load_ps(B_T + dd * HSTU_BC + 16);
                __m512 qr = _mm512_set1_ps(ar[dd]);
                c0 = _mm512_fmadd_ps(qr, b0, c0);
                c1 = _mm512_fmadd_ps(qr, b1, c1);
            }
            _mm512_store_ps(C_tile + r * HSTU_BC, c0);
            _mm512_store_ps(C_tile + r * HSTU_BC + 16, c1);
        }
    }
}

/* Accumulate O[0..m, 0..D] (+)= W_tile[m][32] @ V[0..n, 0..D]. */
static void hstu_wv_tile_accum_avx512(const float *W_tile, const float *V_base,
                                      float *O_base, int64_t row_st,
                                      int m, int n, int64_t D, bool zero_init) {
    int64_t d0 = 0;
    for (; d0 + 32 <= D; d0 += 32) {
        int r = 0;
        for (; r + 8 <= m; r += 8) {
            __m512 o00, o01, o10, o11, o20, o21, o30, o31;
            __m512 o40, o41, o50, o51, o60, o61, o70, o71;
            if (zero_init) {
                o00 = o01 = o10 = o11 = o20 = o21 = o30 = o31 = _mm512_setzero_ps();
                o40 = o41 = o50 = o51 = o60 = o61 = o70 = o71 = _mm512_setzero_ps();
            } else {
                o00 = _mm512_loadu_ps(O_base + (int64_t)(r + 0) * row_st + d0);
                o01 = _mm512_loadu_ps(O_base + (int64_t)(r + 0) * row_st + d0 + 16);
                o10 = _mm512_loadu_ps(O_base + (int64_t)(r + 1) * row_st + d0);
                o11 = _mm512_loadu_ps(O_base + (int64_t)(r + 1) * row_st + d0 + 16);
                o20 = _mm512_loadu_ps(O_base + (int64_t)(r + 2) * row_st + d0);
                o21 = _mm512_loadu_ps(O_base + (int64_t)(r + 2) * row_st + d0 + 16);
                o30 = _mm512_loadu_ps(O_base + (int64_t)(r + 3) * row_st + d0);
                o31 = _mm512_loadu_ps(O_base + (int64_t)(r + 3) * row_st + d0 + 16);
                o40 = _mm512_loadu_ps(O_base + (int64_t)(r + 4) * row_st + d0);
                o41 = _mm512_loadu_ps(O_base + (int64_t)(r + 4) * row_st + d0 + 16);
                o50 = _mm512_loadu_ps(O_base + (int64_t)(r + 5) * row_st + d0);
                o51 = _mm512_loadu_ps(O_base + (int64_t)(r + 5) * row_st + d0 + 16);
                o60 = _mm512_loadu_ps(O_base + (int64_t)(r + 6) * row_st + d0);
                o61 = _mm512_loadu_ps(O_base + (int64_t)(r + 6) * row_st + d0 + 16);
                o70 = _mm512_loadu_ps(O_base + (int64_t)(r + 7) * row_st + d0);
                o71 = _mm512_loadu_ps(O_base + (int64_t)(r + 7) * row_st + d0 + 16);
            }
            const float *w0 = W_tile + (r + 0) * HSTU_BC;
            const float *w1 = W_tile + (r + 1) * HSTU_BC;
            const float *w2 = W_tile + (r + 2) * HSTU_BC;
            const float *w3 = W_tile + (r + 3) * HSTU_BC;
            const float *w4 = W_tile + (r + 4) * HSTU_BC;
            const float *w5 = W_tile + (r + 5) * HSTU_BC;
            const float *w6 = W_tile + (r + 6) * HSTU_BC;
            const float *w7 = W_tile + (r + 7) * HSTU_BC;
            for (int j = 0; j < n; ++j) {
                const float *vj = V_base + (int64_t)j * row_st + d0;
                __m512 v0 = _mm512_loadu_ps(vj);
                __m512 v1 = _mm512_loadu_ps(vj + 16);
                __m512 p0 = _mm512_set1_ps(w0[j]);
                __m512 p1 = _mm512_set1_ps(w1[j]);
                __m512 p2 = _mm512_set1_ps(w2[j]);
                __m512 p3 = _mm512_set1_ps(w3[j]);
                o00 = _mm512_fmadd_ps(p0, v0, o00); o01 = _mm512_fmadd_ps(p0, v1, o01);
                o10 = _mm512_fmadd_ps(p1, v0, o10); o11 = _mm512_fmadd_ps(p1, v1, o11);
                o20 = _mm512_fmadd_ps(p2, v0, o20); o21 = _mm512_fmadd_ps(p2, v1, o21);
                o30 = _mm512_fmadd_ps(p3, v0, o30); o31 = _mm512_fmadd_ps(p3, v1, o31);
                __m512 p4 = _mm512_set1_ps(w4[j]);
                __m512 p5 = _mm512_set1_ps(w5[j]);
                __m512 p6 = _mm512_set1_ps(w6[j]);
                __m512 p7 = _mm512_set1_ps(w7[j]);
                o40 = _mm512_fmadd_ps(p4, v0, o40); o41 = _mm512_fmadd_ps(p4, v1, o41);
                o50 = _mm512_fmadd_ps(p5, v0, o50); o51 = _mm512_fmadd_ps(p5, v1, o51);
                o60 = _mm512_fmadd_ps(p6, v0, o60); o61 = _mm512_fmadd_ps(p6, v1, o61);
                o70 = _mm512_fmadd_ps(p7, v0, o70); o71 = _mm512_fmadd_ps(p7, v1, o71);
            }
            _mm512_storeu_ps(O_base + (int64_t)(r + 0) * row_st + d0, o00);
            _mm512_storeu_ps(O_base + (int64_t)(r + 0) * row_st + d0 + 16, o01);
            _mm512_storeu_ps(O_base + (int64_t)(r + 1) * row_st + d0, o10);
            _mm512_storeu_ps(O_base + (int64_t)(r + 1) * row_st + d0 + 16, o11);
            _mm512_storeu_ps(O_base + (int64_t)(r + 2) * row_st + d0, o20);
            _mm512_storeu_ps(O_base + (int64_t)(r + 2) * row_st + d0 + 16, o21);
            _mm512_storeu_ps(O_base + (int64_t)(r + 3) * row_st + d0, o30);
            _mm512_storeu_ps(O_base + (int64_t)(r + 3) * row_st + d0 + 16, o31);
            _mm512_storeu_ps(O_base + (int64_t)(r + 4) * row_st + d0, o40);
            _mm512_storeu_ps(O_base + (int64_t)(r + 4) * row_st + d0 + 16, o41);
            _mm512_storeu_ps(O_base + (int64_t)(r + 5) * row_st + d0, o50);
            _mm512_storeu_ps(O_base + (int64_t)(r + 5) * row_st + d0 + 16, o51);
            _mm512_storeu_ps(O_base + (int64_t)(r + 6) * row_st + d0, o60);
            _mm512_storeu_ps(O_base + (int64_t)(r + 6) * row_st + d0 + 16, o61);
            _mm512_storeu_ps(O_base + (int64_t)(r + 7) * row_st + d0, o70);
            _mm512_storeu_ps(O_base + (int64_t)(r + 7) * row_st + d0 + 16, o71);
        }
        for (; r < m; ++r) {
            float *orow = O_base + (int64_t)r * row_st + d0;
            __m512 o0 = zero_init ? _mm512_setzero_ps() : _mm512_loadu_ps(orow);
            __m512 o1 = zero_init ? _mm512_setzero_ps() : _mm512_loadu_ps(orow + 16);
            const float *wr = W_tile + r * HSTU_BC;
            for (int j = 0; j < n; ++j) {
                const float *vj = V_base + (int64_t)j * row_st + d0;
                __m512 p = _mm512_set1_ps(wr[j]);
                o0 = _mm512_fmadd_ps(p, _mm512_loadu_ps(vj), o0);
                o1 = _mm512_fmadd_ps(p, _mm512_loadu_ps(vj + 16), o1);
            }
            _mm512_storeu_ps(orow, o0);
            _mm512_storeu_ps(orow + 16, o1);
        }
    }
    for (; d0 < D; d0 += 16) {
        int rem = (D - d0 < 16) ? (int)(D - d0) : 16;
        __mmask16 dm = hstu_mask16(rem);
        for (int r = 0; r < m; ++r) {
            float *orow = O_base + (int64_t)r * row_st + d0;
            __m512 o0 = zero_init ? _mm512_setzero_ps() : _mm512_maskz_loadu_ps(dm, orow);
            const float *wr = W_tile + r * HSTU_BC;
            for (int j = 0; j < n; ++j) {
                __m512 vj = _mm512_maskz_loadu_ps(dm, V_base + (int64_t)j * row_st + d0);
                __m512 pw = _mm512_castsi512_ps(_mm512_maskz_mov_epi32(dm, _mm512_set1_epi32((int)rt_f32_bits(wr[j]))));
                o0 = _mm512_fmadd_ps(pw, vj, o0);
            }
            _mm512_mask_storeu_ps(orow, dm, o0);
        }
    }
}
#else
static void hstu_qk_tile_scalar(const float *A_base, const float *B_base,
                                int64_t row_st, int m, int n, int64_t D,
                                float *C_tile) {
    for (int r = 0; r < m; ++r) {
        const float *ar = A_base + (int64_t)r * row_st;
        float *cr = C_tile + r * HSTU_BC;
        for (int j = 0; j < n; ++j) {
            const float *bj = B_base + (int64_t)j * row_st;
            float acc = 0.0f;
            for (int64_t d = 0; d < D; ++d) acc += ar[d] * bj[d];
            cr[j] = acc;
        }
        for (int j = n; j < HSTU_BC; ++j) cr[j] = 0.0f;
    }
}

static void hstu_wv_tile_accum_scalar(const float *W_tile, const float *V_base,
                                      float *O_base, int64_t row_st,
                                      int m, int n, int64_t D, bool zero_init) {
    for (int r = 0; r < m; ++r) {
        float *orow = O_base + (int64_t)r * row_st;
        const float *wr = W_tile + r * HSTU_BC;
        if (zero_init) {
            for (int64_t d = 0; d < D; ++d) orow[d] = 0.0f;
        }
        for (int j = 0; j < n; ++j) {
            float w = wr[j];
            const float *vj = V_base + (int64_t)j * row_st;
            for (int64_t d = 0; d < D; ++d) orow[d] += w * vj[d];
        }
    }
}
#endif

static inline void hstu_transpose_tile32(const float *src, float *dst, int rows, int cols) {
    for (int c = 0; c < cols; ++c) {
        float *drow = dst + c * HSTU_BC;
        for (int r = 0; r < rows; ++r) drow[r] = src[r * HSTU_BC + c];
        for (int r = rows; r < HSTU_BC; ++r) drow[r] = 0.0f;
    }
}

#if defined(__AVX512F__)
#define HSTU_WV_ACCUM hstu_wv_tile_accum_avx512
#else
#define HSTU_WV_ACCUM hstu_wv_tile_accum_scalar
#endif

static inline int hstu_clamp_cols(int64_t v, int n) {
    return (v <= 0) ? 0 : ((v >= (int64_t)n) ? n : (int)v);
}

#if defined(__AVX512F__)
/* Bit-scan an f32 tile block for any Inf/NaN without touching the FPU. */
static bool hstu_f32_block_nonfinite(const float *base, int64_t stride, int rows, int64_t d) {
    const __m512i vexp = _mm512_set1_epi32(0x7f800000);
    for (int r = 0; r < rows; ++r) {
        const float *row = base + (int64_t)r * stride;
        int64_t j = 0;
        for (; j + 16 <= d; j += 16) {
            __m512i bits = _mm512_loadu_si512((const void *)(row + j));
            if (_mm512_cmpeq_epi32_mask(_mm512_and_si512(bits, vexp), vexp) != 0) return true;
        }
        for (; j < d; ++j) {
            if ((rt_f32_bits(row[j]) & 0x7f800000u) == 0x7f800000u) return true;
        }
    }
    return false;
}

/* Causal QK^T / dO*V^T tile: fast path runs full tile when non-diagonal or all-finite;
 * on a diagonal tile with any non-finite entry in A or B, masks out future columns j >= diag + r
 * via masked FMA so 0 * future(+Inf) or past(+Inf) * future(0) never forms or traps. */
static void hstu_qk_tile_causal_avx512(const float *A_base, const float *B_base,
                                       int64_t row_st, int m, int n, int64_t diag,
                                       int64_t D, float *C_tile) {
    if (diag >= (int64_t)n ||
        (!hstu_f32_block_nonfinite(B_base, row_st, n, D) &&
         !hstu_f32_block_nonfinite(A_base, row_st, m, D))) {
        hstu_qk_tile_avx512(A_base, B_base, row_st, m, n, D, C_tile);
        return;
    }
    _Alignas(64) float B_T[HSTU_DC * HSTU_BC];
    memset(C_tile, 0, (size_t)m * HSTU_BC * sizeof(float));
    for (int64_t d0 = 0; d0 < D; d0 += HSTU_DC) {
        int dc = (D - d0 < HSTU_DC) ? (int)(D - d0) : HSTU_DC;
        for (int dd = 0; dd < dc; ++dd) {
            float *bt_row = B_T + dd * HSTU_BC;
            for (int j = 0; j < n; ++j) bt_row[j] = B_base[(int64_t)j * row_st + d0 + dd];
            for (int j = n; j < HSTU_BC; ++j) bt_row[j] = 0.0f;
        }
        for (int r = 0; r < m; ++r) {
            int j_valid = hstu_clamp_cols(diag + r, n);
            if (j_valid <= 0) continue;
            __mmask16 m0 = hstu_mask16(j_valid);
            __mmask16 m1 = (j_valid > 16) ? hstu_mask16(j_valid - 16) : (__mmask16)0;
            __m512 c0 = _mm512_load_ps(C_tile + r * HSTU_BC);
            __m512 c1 = _mm512_load_ps(C_tile + r * HSTU_BC + 16);
            const float *ar = A_base + (int64_t)r * row_st + d0;
            for (int dd = 0; dd < dc; ++dd) {
                __m512 qr = _mm512_set1_ps(ar[dd]);
                __m512 qr0 = _mm512_maskz_mov_ps(m0, qr);
                __m512 b0 = _mm512_maskz_load_ps(m0, B_T + dd * HSTU_BC);
                c0 = _mm512_fmadd_ps(qr0, b0, c0);
                if (m1) {
                    __m512 qr1 = _mm512_maskz_mov_ps(m1, qr);
                    __m512 b1 = _mm512_maskz_load_ps(m1, B_T + dd * HSTU_BC + 16);
                    c1 = _mm512_fmadd_ps(qr1, b1, c1);
                }
            }
            _mm512_store_ps(C_tile + r * HSTU_BC, c0);
            _mm512_store_ps(C_tile + r * HSTU_BC + 16, c1);
        }
    }
}
#else
static void hstu_qk_tile_causal_scalar(const float *A_base, const float *B_base,
                                       int64_t row_st, int m, int n, int64_t diag,
                                       int64_t D, float *C_tile) {
    if (diag >= (int64_t)n) {
        hstu_qk_tile_scalar(A_base, B_base, row_st, m, n, D, C_tile);
        return;
    }
    for (int r = 0; r < m; ++r) {
        const float *ar = A_base + (int64_t)r * row_st;
        float *cr = C_tile + r * HSTU_BC;
        int j_valid = hstu_clamp_cols(diag + r, n);
        for (int j = 0; j < j_valid; ++j) {
            const float *bj = B_base + (int64_t)j * row_st;
            float acc = 0.0f;
            for (int64_t d = 0; d < D; ++d) acc += ar[d] * bj[d];
            cr[j] = acc;
        }
        for (int j = j_valid; j < HSTU_BC; ++j) cr[j] = 0.0f;
    }
}
#endif

/* Causal (q-side) accumulation O[r] (+)= sum_{j < n_r} W[r][j] V[j] with n_r = clamp(diag + r, 0, n):
 * a masked key never enters the product, so 0 * Inf/NaN in a future V/K row cannot leak NaN into a
 * row that cannot see it. Rows go in groups of 8: the common prefix [0, n_first) uses the blocked
 * kernel, then each row adds its own tail in ascending j order (same summation order as full tiles). */
static void hstu_wv_accum_causal_rows(const float *W_tile, const float *V_base, float *O_base,
                                      int64_t row_st, int m, int n, int64_t diag, int64_t D,
                                      bool zero_init) {
    if (diag >= (int64_t)n) {
        HSTU_WV_ACCUM(W_tile, V_base, O_base, row_st, m, n, D, zero_init);
        return;
    }
    for (int r0 = 0; r0 < m; r0 += 8) {
        int g = (m - r0 < 8) ? (m - r0) : 8;
        int jmin = hstu_clamp_cols(diag + r0, n);
        HSTU_WV_ACCUM(W_tile + r0 * HSTU_BC, V_base, O_base + (int64_t)r0 * row_st, row_st,
                      g, jmin, D, zero_init);
        for (int i = 0; i < g; ++i) {
            int jr = hstu_clamp_cols(diag + r0 + i, n);
            if (jr > jmin) {
                HSTU_WV_ACCUM(W_tile + (r0 + i) * HSTU_BC + jmin, V_base + (int64_t)jmin * row_st,
                              O_base + (int64_t)(r0 + i) * row_st, row_st, 1, jr - jmin, D, false);
            }
        }
    }
}

/* Causal (key-side) accumulation for the transposed dK/dV tiles: key row c takes only query columns
 * j in [lo_c, n) with lo_c = clamp(off + c, 0, n) (queries at or after the key), again in ascending j
 * order: per-row heads first, then the blocked kernel over the group's common suffix. */
static void hstu_wv_accum_causal_keys(const float *W_tile, const float *V_base, float *O_base,
                                      int64_t row_st, int m, int n, int64_t off, int64_t D) {
    if (off + (int64_t)m - 1 <= 0) {
        HSTU_WV_ACCUM(W_tile, V_base, O_base, row_st, m, n, D, false);
        return;
    }
    for (int c0 = 0; c0 < m; c0 += 8) {
        int g = (m - c0 < 8) ? (m - c0) : 8;
        int jmax = hstu_clamp_cols(off + c0 + g - 1, n);
        for (int i = 0; i < g; ++i) {
            int lo = hstu_clamp_cols(off + c0 + i, n);
            if (jmax > lo) {
                HSTU_WV_ACCUM(W_tile + (c0 + i) * HSTU_BC + lo, V_base + (int64_t)lo * row_st,
                              O_base + (int64_t)(c0 + i) * row_st, row_st, 1, jmax - lo, D, false);
            }
        }
        if (n > jmax) {
            HSTU_WV_ACCUM(W_tile + c0 * HSTU_BC + jmax, V_base + (int64_t)jmax * row_st,
                          O_base + (int64_t)c0 * row_st, row_st, g, n - jmax, D, false);
        }
    }
}

/* Execute one forward query tile [q0, q0+br) for sequence b, head h. */
static void hstu_fwd_qtile(const float *Q, const float *K, const float *V,
                           const float *rel_bias, float *O,
                           int64_t start_b, int64_t L_b, int64_t H, int64_t D,
                           int64_t h, int64_t max_S, int64_t bias_H,
                           float scale, float norm_scale, bool causal,
                           int64_t q0) {
/* CR1-W1 begin */
    if (!rel_bias) max_S = 1; /* Bound unused bias indexing; normalization was computed by the caller. */
/* CR1-W1 end */
    int br = (L_b - q0 < HSTU_BR) ? (int)(L_b - q0) : HSTU_BR;
    int64_t row_st = H * D;
    const float *Qb = Q + (start_b * H + h) * D;
    const float *Kb = K + (start_b * H + h) * D;
    const float *Vb = V + (start_b * H + h) * D;
    float *Ob = O + (start_b * H + h) * D;
    const float *bias_row = rel_bias
        ? (rel_bias + ((bias_H == 1) ? 0 : h) * (2 * max_S - 1))
        : NULL;

    _Alignas(64) float SW_tile[HSTU_BR * HSTU_BC];
    int64_t k_limit = causal ? ((q0 + br < L_b) ? (q0 + br) : L_b) : L_b;

#if defined(__AVX512F__)
    const __m512 vscale = _mm512_set1_ps(scale);
    const __m512 vnorm  = _mm512_set1_ps(norm_scale);
    const __m512i vrev16 = _mm512_setr_epi32(15, 14, 13, 12, 11, 10, 9, 8,
                                             7, 6, 5, 4, 3, 2, 1, 0);
#endif

    for (int64_t k0 = 0; k0 < k_limit; k0 += HSTU_BC) {
        int bc = (L_b - k0 < HSTU_BC) ? (int)(L_b - k0) : HSTU_BC;
        const float *Q_q0 = Qb + q0 * row_st;
        const float *K_k0 = Kb + k0 * row_st;
        const float *V_k0 = Vb + k0 * row_st;
        float *O_q0 = Ob + q0 * row_st;

#if defined(__AVX512F__)
        hstu_qk_tile_causal_avx512(Q_q0, K_k0, row_st, br, bc,
                                   causal ? (q0 - k0 + 1) : (int64_t)bc, D, SW_tile);
        for (int r = 0; r < br; ++r) {
            int64_t qi = q0 + r;
            int j_valid = bc;
            if (causal) {
                int64_t cmax = qi - k0 + 1;
                if (cmax < j_valid) j_valid = (cmax > 0) ? (int)cmax : 0;
            }
            float *sw_row = SW_tile + r * HSTU_BC;
            if (j_valid <= 0) {
                _mm512_store_ps(sw_row, _mm512_setzero_ps());
                _mm512_store_ps(sw_row + 16, _mm512_setzero_ps());
                continue;
            }
            int64_t bias_base = bias_row ? (qi - k0 + (max_S - 1)) : 0;
            /* Chunk 0: j in [0, 16) */
            {
                __mmask16 jm = hstu_mask16(j_valid);
                __m512 s = _mm512_mul_ps(_mm512_maskz_load_ps(jm, sw_row), vscale);
                if (bias_row) {
                    if (j_valid >= 16) {
                        __m512 b = _mm512_permutexvar_ps(vrev16, _mm512_loadu_ps(bias_row + bias_base - 15));
                        s = _mm512_add_ps(s, b);
                    } else {
                        _Alignas(64) float btmp[16];
                        memset(btmp, 0, sizeof(btmp));
                        for (int j = 0; j < j_valid; ++j) btmp[j] = bias_row[bias_base - j];
                        s = _mm512_add_ps(s, _mm512_load_ps(btmp));
                    }
                }
                __m512 w = _mm512_maskz_mov_ps(jm, hstu_silu_scaled_avx512(s, vnorm));
                _mm512_store_ps(sw_row, w);
            }
            /* Chunk 1: j in [16, 32) */
            if (j_valid > 16) {
                int rem = j_valid - 16;
                __mmask16 jm = hstu_mask16(rem);
                __m512 s = _mm512_mul_ps(_mm512_maskz_load_ps(jm, sw_row + 16), vscale);
                if (bias_row) {
                    if (rem >= 16) {
                        __m512 b = _mm512_permutexvar_ps(vrev16, _mm512_loadu_ps(bias_row + bias_base - 31));
                        s = _mm512_add_ps(s, b);
                    } else {
                        _Alignas(64) float btmp[16];
                        memset(btmp, 0, sizeof(btmp));
                        for (int j = 0; j < rem; ++j) btmp[j] = bias_row[bias_base - (16 + j)];
                        s = _mm512_add_ps(s, _mm512_load_ps(btmp));
                    }
                }
                __m512 w = _mm512_maskz_mov_ps(jm, hstu_silu_scaled_avx512(s, vnorm));
                _mm512_store_ps(sw_row + 16, w);
            } else {
                _mm512_store_ps(sw_row + 16, _mm512_setzero_ps());
            }
        }
        hstu_wv_accum_causal_rows(SW_tile, V_k0, O_q0, row_st, br, bc,
                                  causal ? (q0 - k0 + 1) : (int64_t)bc, D, k0 == 0);
#else
        hstu_qk_tile_causal_scalar(Q_q0, K_k0, row_st, br, bc,
                                   causal ? (q0 - k0 + 1) : (int64_t)bc, D, SW_tile);
        for (int r = 0; r < br; ++r) {
            int64_t qi = q0 + r;
            int j_valid = bc;
            if (causal) {
                int64_t cmax = qi - k0 + 1;
                if (cmax < j_valid) j_valid = (cmax > 0) ? (int)cmax : 0;
            }
            float *sw_row = SW_tile + r * HSTU_BC;
            int64_t bias_base = bias_row ? (qi - k0 + (max_S - 1)) : 0;
            for (int j = 0; j < j_valid; ++j) {
                float s = sw_row[j] * scale;
                if (bias_row) s += bias_row[bias_base - j];
                sw_row[j] = hstu_silu_scalar(s) * norm_scale;
            }
            for (int j = j_valid; j < bc; ++j) sw_row[j] = 0.0f;
        }
        hstu_wv_accum_causal_rows(SW_tile, V_k0, O_q0, row_st, br, bc,
                                  causal ? (q0 - k0 + 1) : (int64_t)bc, D, k0 == 0);
#endif
    }
}

/* Execute full backward for one (b, h) sequence-head pair. */
static void hstu_bwd_bh(const float *dO, const float *Q, const float *K, const float *V,
                        const float *rel_bias,
                        float *dQ, float *dK, float *dV, float *dbias_local,
                        int64_t start_b, int64_t L_b, int64_t H, int64_t D,
                        int64_t h, int64_t max_S, int64_t bias_H,
                        float scale, float norm_scale, bool causal) {
    if (L_b <= 0) return;
/* CR1-W1 begin */
    if (!rel_bias) max_S = 1; /* No bias extent is needed, regardless of the caller's max_S. */
/* CR1-W1 end */
    int64_t row_st = H * D;
    const float *dOb = dO + (start_b * H + h) * D;
    const float *Qb  = Q  + (start_b * H + h) * D;
    const float *Kb  = K  + (start_b * H + h) * D;
    const float *Vb  = V  + (start_b * H + h) * D;
    float *dQb = dQ + (start_b * H + h) * D;
    float *dKb = dK + (start_b * H + h) * D;
    float *dVb = dV + (start_b * H + h) * D;
    int64_t bias_len = rel_bias ? (2 * max_S - 1) : 0;
    const float *bias_row = rel_bias ? (rel_bias + ((bias_H == 1) ? 0 : h) * bias_len) : NULL;
    float *dbias_row = dbias_local ? (dbias_local + ((bias_H == 1) ? 0 : h) * bias_len) : NULL;

    _Alignas(64) float S_tile[HSTU_BR * HSTU_BC];
    _Alignas(64) float dW_tile[HSTU_BR * HSTU_BC];
    _Alignas(64) float W_tile[HSTU_BR * HSTU_BC];
    _Alignas(64) float dS_tile[HSTU_BR * HSTU_BC];
    _Alignas(64) float W_T[HSTU_BC * HSTU_BR];
    _Alignas(64) float dS_T[HSTU_BC * HSTU_BR];

#if defined(__AVX512F__)
    const __m512 vscale = _mm512_set1_ps(scale);
    const __m512 vnorm  = _mm512_set1_ps(norm_scale);
    const __m512i vrev16 = _mm512_setr_epi32(15, 14, 13, 12, 11, 10, 9, 8,
                                             7, 6, 5, 4, 3, 2, 1, 0);
#endif

    for (int64_t k0 = 0; k0 < L_b; k0 += HSTU_BC) {
        int bc = (L_b - k0 < HSTU_BC) ? (int)(L_b - k0) : HSTU_BC;
        const float *K_k0 = Kb + k0 * row_st;
        const float *V_k0 = Vb + k0 * row_st;
        float *dK_k0 = dKb + k0 * row_st;
        float *dV_k0 = dVb + k0 * row_st;

        /* Since HSTU_BR == HSTU_BC, when causal all tiles with q0 < k0 are strictly masked out. */
        int64_t q_start = causal ? k0 : 0;
        for (int64_t q0 = q_start; q0 < L_b; q0 += HSTU_BR) {
            int br = (L_b - q0 < HSTU_BR) ? (int)(L_b - q0) : HSTU_BR;
            const float *Q_q0  = Qb + q0 * row_st;
            const float *dO_q0 = dOb + q0 * row_st;
            float *dQ_q0 = dQb + q0 * row_st;

#if defined(__AVX512F__)
            int64_t qk_diag = causal ? (q0 - k0 + 1) : (int64_t)bc;
            hstu_qk_tile_causal_avx512(Q_q0, K_k0, row_st, br, bc, qk_diag, D, S_tile);
            hstu_qk_tile_causal_avx512(dO_q0, V_k0, row_st, br, bc, qk_diag, D, dW_tile);

            for (int r = 0; r < br; ++r) {
                int64_t qi = q0 + r;
                int j_valid = bc;
                if (causal) {
                    int64_t cmax = qi - k0 + 1;
                    if (cmax < j_valid) j_valid = (cmax > 0) ? (int)cmax : 0;
                }
                const float *s_row  = S_tile + r * HSTU_BC;
                const float *dw_row = dW_tile + r * HSTU_BC;
                float *w_row  = W_tile + r * HSTU_BC;
                float *ds_row = dS_tile + r * HSTU_BC;
                if (j_valid <= 0) {
                    _mm512_store_ps(w_row, _mm512_setzero_ps());
                    _mm512_store_ps(w_row + 16, _mm512_setzero_ps());
                    _mm512_store_ps(ds_row, _mm512_setzero_ps());
                    _mm512_store_ps(ds_row + 16, _mm512_setzero_ps());
                    continue;
                }
                int64_t bias_base = bias_row ? (qi - k0 + (max_S - 1)) : 0;
                /* Chunk 0: j in [0, 16) */
                {
                    __mmask16 jm = hstu_mask16(j_valid);
                    __m512 s = _mm512_mul_ps(_mm512_maskz_load_ps(jm, s_row), vscale);
                    if (bias_row) {
                        if (j_valid >= 16) {
                            __m512 b = _mm512_permutexvar_ps(vrev16, _mm512_loadu_ps(bias_row + bias_base - 15));
                            s = _mm512_add_ps(s, b);
                        } else {
                            _Alignas(64) float btmp[16];
                            memset(btmp, 0, sizeof(btmp));
                            for (int j = 0; j < j_valid; ++j) btmp[j] = bias_row[bias_base - j];
                            s = _mm512_add_ps(s, _mm512_load_ps(btmp));
                        }
                    }
                    __m512 silu, dsilu;
                    hstu_silu_and_grad_avx512(s, &silu, &dsilu);
                    __m512 w = _mm512_maskz_mov_ps(jm, _mm512_mul_ps(silu, vnorm));
                    __m512 dw = _mm512_maskz_load_ps(jm, dw_row);
                    __m512 ds_raw = _mm512_maskz_mov_ps(jm, _mm512_mul_ps(_mm512_mul_ps(dw, vnorm), dsilu));
                    _mm512_store_ps(w_row, w);
                    _mm512_store_ps(ds_row, _mm512_mul_ps(ds_raw, vscale));
                    if (dbias_row) {
                        if (j_valid >= 16) {
                            float *dst_b = dbias_row + bias_base - 15;
                            __m512 cur = _mm512_loadu_ps(dst_b);
                            __m512 rev_ds = _mm512_permutexvar_ps(vrev16, ds_raw);
                            _mm512_storeu_ps(dst_b, _mm512_add_ps(cur, rev_ds));
                        } else {
                            _Alignas(64) float dstmp[16];
                            _mm512_store_ps(dstmp, ds_raw);
                            for (int j = 0; j < j_valid; ++j) dbias_row[bias_base - j] += dstmp[j];
                        }
                    }
                }
                /* Chunk 1: j in [16, 32) */
                if (j_valid > 16) {
                    int rem = j_valid - 16;
                    __mmask16 jm = hstu_mask16(rem);
                    __m512 s = _mm512_mul_ps(_mm512_maskz_load_ps(jm, s_row + 16), vscale);
                    if (bias_row) {
                        if (rem >= 16) {
                            __m512 b = _mm512_permutexvar_ps(vrev16, _mm512_loadu_ps(bias_row + bias_base - 31));
                            s = _mm512_add_ps(s, b);
                        } else {
                            _Alignas(64) float btmp[16];
                            memset(btmp, 0, sizeof(btmp));
                            for (int j = 0; j < rem; ++j) btmp[j] = bias_row[bias_base - (16 + j)];
                            s = _mm512_add_ps(s, _mm512_load_ps(btmp));
                        }
                    }
                    __m512 silu, dsilu;
                    hstu_silu_and_grad_avx512(s, &silu, &dsilu);
                    __m512 w = _mm512_maskz_mov_ps(jm, _mm512_mul_ps(silu, vnorm));
                    __m512 dw = _mm512_maskz_load_ps(jm, dw_row + 16);
                    __m512 ds_raw = _mm512_maskz_mov_ps(jm, _mm512_mul_ps(_mm512_mul_ps(dw, vnorm), dsilu));
                    _mm512_store_ps(w_row + 16, w);
                    _mm512_store_ps(ds_row + 16, _mm512_mul_ps(ds_raw, vscale));
                    if (dbias_row) {
                        if (rem >= 16) {
                            float *dst_b = dbias_row + bias_base - 31;
                            __m512 cur = _mm512_loadu_ps(dst_b);
                            __m512 rev_ds = _mm512_permutexvar_ps(vrev16, ds_raw);
                            _mm512_storeu_ps(dst_b, _mm512_add_ps(cur, rev_ds));
                        } else {
                            _Alignas(64) float dstmp[16];
                            _mm512_store_ps(dstmp, ds_raw);
                            for (int j = 0; j < rem; ++j) dbias_row[bias_base - (16 + j)] += dstmp[j];
                        }
                    }
                } else {
                    _mm512_store_ps(w_row + 16, _mm512_setzero_ps());
                    _mm512_store_ps(ds_row + 16, _mm512_setzero_ps());
                }
            }

            hstu_wv_accum_causal_rows(dS_tile, K_k0, dQ_q0, row_st, br, bc,
                                      causal ? (q0 - k0 + 1) : (int64_t)bc, D, false);
            hstu_transpose_tile32(dS_tile, dS_T, br, bc);
            hstu_transpose_tile32(W_tile, W_T, br, bc);
            hstu_wv_accum_causal_keys(dS_T, Q_q0, dK_k0, row_st, bc, br,
                                      causal ? (k0 - q0) : -(int64_t)bc, D);
            hstu_wv_accum_causal_keys(W_T, dO_q0, dV_k0, row_st, bc, br,
                                      causal ? (k0 - q0) : -(int64_t)bc, D);
#else
            int64_t qk_diag = causal ? (q0 - k0 + 1) : (int64_t)bc;
            hstu_qk_tile_causal_scalar(Q_q0, K_k0, row_st, br, bc, qk_diag, D, S_tile);
            hstu_qk_tile_causal_scalar(dO_q0, V_k0, row_st, br, bc, qk_diag, D, dW_tile);

            for (int r = 0; r < br; ++r) {
                int64_t qi = q0 + r;
                int j_valid = bc;
                if (causal) {
                    int64_t cmax = qi - k0 + 1;
                    if (cmax < j_valid) j_valid = (cmax > 0) ? (int)cmax : 0;
                }
                const float *s_row  = S_tile + r * HSTU_BC;
                const float *dw_row = dW_tile + r * HSTU_BC;
                float *w_row  = W_tile + r * HSTU_BC;
                float *ds_row = dS_tile + r * HSTU_BC;
                int64_t bias_base = bias_row ? (qi - k0 + (max_S - 1)) : 0;
                for (int j = 0; j < j_valid; ++j) {
                    float s = s_row[j] * scale;
                    if (bias_row) s += bias_row[bias_base - j];
                    float silu = 0.0f, dsilu = 0.0f;
                    hstu_silu_and_grad_scalar(s, &silu, &dsilu);
                    w_row[j] = silu * norm_scale;
                    float ds_raw = dw_row[j] * norm_scale * dsilu;
                    ds_row[j] = ds_raw * scale;
                    if (dbias_row) dbias_row[bias_base - j] += ds_raw;
                }
                for (int j = j_valid; j < bc; ++j) {
                    w_row[j] = 0.0f;
                    ds_row[j] = 0.0f;
                }
            }

            hstu_wv_accum_causal_rows(dS_tile, K_k0, dQ_q0, row_st, br, bc,
                                      causal ? (q0 - k0 + 1) : (int64_t)bc, D, false);
            hstu_transpose_tile32(dS_tile, dS_T, br, bc);
            hstu_transpose_tile32(W_tile, W_T, br, bc);
            hstu_wv_accum_causal_keys(dS_T, Q_q0, dK_k0, row_st, bc, br,
                                      causal ? (k0 - q0) : -(int64_t)bc, D);
            hstu_wv_accum_causal_keys(W_T, dO_q0, dV_k0, row_st, bc, br,
                                      causal ? (k0 - q0) : -(int64_t)bc, D);
#endif
        }
    }
}

/* Task descriptor for load-balanced forward parallel execution across (b, h, q_tile). */
typedef struct {
    int64_t b;
    int64_t h;
    int64_t q0;
} RtHstuFwdTask;

typedef struct {
    const float *Q;
    const float *K;
    const float *V;
    const float *rel_bias;
    float *O;
    const int64_t *offs_i64;
    const RtHstuFwdTask *tasks;
    int64_t n_tasks;
    int64_t H;
    int64_t D;
    int64_t max_S;
    int64_t bias_H;
    float scale;
    int norm_mode;
    bool causal;
    _Atomic int64_t next_idx;
} RtHstuFwdPoolCtx;

static void rt_hstu_fwd_pool_worker(void *arg, int tid, int nthreads) {
    (void)tid;
    (void)nthreads;
    RtHstuFwdPoolCtx *c = (RtHstuFwdPoolCtx *)arg;
    for (;;) {
        int64_t idx = atomic_fetch_add_explicit(&c->next_idx, 1, memory_order_relaxed);
        if (idx >= c->n_tasks) break;
        RtHstuFwdTask t = c->tasks[idx];
        int64_t s0 = c->offs_i64[t.b];
        int64_t L_b = c->offs_i64[t.b + 1] - s0;
        float nscale = hstu_norm_scale(L_b, c->max_S, c->norm_mode);
        hstu_fwd_qtile(c->Q, c->K, c->V, c->rel_bias, c->O,
                       s0, L_b, c->H, c->D, t.h, c->max_S, c->bias_H,
                       c->scale, nscale, c->causal, t.q0);
    }
}

/* CR1-W1 begin */
static void hstu_bwd_bh_bf16(const uint16_t *dO, const uint16_t *Q, const uint16_t *K, const uint16_t *V,
                             const float *rel_bias,
                             float *dQ, float *dK, float *dV, float *dbias_local,
                             int64_t start_b, int64_t L_b, int64_t H, int64_t D,
                             int64_t h, int64_t max_S, int64_t bias_H,
                             float scale, float norm_scale, bool causal);
/* CR1-W1 end */

typedef struct {
/* CR1-W1 begin */
    const void *dO;
    const void *Q;
    const void *K;
    const void *V;
    bool bf16;
/* CR1-W1 end */
    const float *rel_bias;
    float *dQ;
    float *dK;
    float *dV;
    float *chunk_dbias;   /* n_chunks partial d_rel_bias buffers, or NULL when rel_bias is none */
    int64_t bias_numel;
    int64_t n_chunks;
    const int64_t *offs_i64;
    int64_t B;
    int64_t H;
    int64_t D;
    int64_t max_S;
    int64_t bias_H;
    float scale;
    int norm_mode;
    bool causal;
    _Atomic int64_t next_bh;
} RtHstuBwdPoolCtx;

/* Runs the backward for one (b, h) pair, accumulating its d_rel_bias contribution into db (or none). */
static void rt_hstu_bwd_one_bh(const RtHstuBwdPoolCtx *c, int64_t bh, float *db) {
    int64_t b = bh / c->H;
    int64_t h = bh % c->H;
    int64_t s0 = c->offs_i64[b];
    int64_t L_b = c->offs_i64[b + 1] - s0;
    if (L_b <= 0) return;
    float nscale = hstu_norm_scale(L_b, c->max_S, c->norm_mode);
/* CR1-W1 begin */
    if (c->bf16) {
        hstu_bwd_bh_bf16(c->dO, c->Q, c->K, c->V, c->rel_bias,
                         c->dQ, c->dK, c->dV, db,
                         s0, L_b, c->H, c->D, h, c->max_S, c->bias_H,
                         c->scale, nscale, c->causal);
        return;
    }
/* CR1-W1 end */
    hstu_bwd_bh(c->dO, c->Q, c->K, c->V, c->rel_bias,
                c->dQ, c->dK, c->dV, db,
                s0, L_b, c->H, c->D, h, c->max_S, c->bias_H,
                c->scale, nscale, c->causal);
}

/* dQ/dK/dV rows of different (b, h) pairs are disjoint, so pairs are claimed dynamically. A shared
 * d_rel_bias instead goes through n_chunks fixed partials: chunk k owns pairs k, k + n_chunks, ...
 * in ascending order and is claimed whole by one thread, so each partial (and the caller's in-order
 * sum of partials) is bit-identical for any thread count or schedule. */
static void rt_hstu_bwd_pool_worker(void *arg, int tid, int nthreads) {
    (void)tid;
    (void)nthreads;
    RtHstuBwdPoolCtx *c = (RtHstuBwdPoolCtx *)arg;
    int64_t total_bh = c->B * c->H;
    if (c->chunk_dbias) {
        for (;;) {
            int64_t ch = atomic_fetch_add_explicit(&c->next_bh, 1, memory_order_relaxed);
            if (ch >= c->n_chunks) break;
            float *db = c->chunk_dbias + ch * c->bias_numel;
            for (int64_t bh = ch; bh < total_bh; bh += c->n_chunks) rt_hstu_bwd_one_bh(c, bh, db);
        }
        return;
    }
    for (;;) {
        int64_t bh = atomic_fetch_add_explicit(&c->next_bh, 1, memory_order_relaxed);
        if (bh >= total_bh) break;
        rt_hstu_bwd_one_bh(c, bh, NULL);
    }
}

/* CR1-W7 begin: dense additive attention bias mode decode */
/* Dense [Bb, Hb, max_S, max_S] bias mode (xformers/SDPA style float attn_bias indexed by within-sequence
 * positions). The wire keeps its 14/15-arg shape: bias_H < 0 selects dense mode and encodes broadcast
 * flags as code = -bias_H - 1 in [0, 3] (bit 1: Bb = B, else 1; bit 0: Hb = H, else 1). */
static inline bool hstu_dense_bias_decode(int64_t bias_H, int64_t B, int64_t H,
                                          int64_t *out_Bb, int64_t *out_Hb) {
    if (bias_H >= 0 || bias_H < -4) return false;
    int64_t code = -bias_H - 1;
    *out_Bb = (code & 2) ? B : 1;
    *out_Hb = (code & 1) ? H : 1;
    return true;
}

/* Validates a dense bias slot (f32 Q/K/V only, exact numel Bb * Hb * max_S^2) and returns its numel. */
static bool hstu_dense_bias_check(const RtSlot *Q, const RtSlot *rel_bias, int64_t B, int64_t H,
                                  int64_t max_S, int64_t bias_H, int64_t *out_numel,
                                  char *errcode, char *errbuf, size_t errsz) {
    int64_t Bb = 0, Hb = 0, ss = 0, bh = 0, n = 0;
    if (!hstu_dense_bias_decode(bias_H, B, H, &Bb, &Hb) || max_S <= 0 || B <= 0) {
        return rt_op_err(errcode, errbuf, errsz, "BAD_ARG",
                         "HSTU_ATTN dense bias requires bias code in [-4, -1], B >= 1 and max_S >= 1");
    }
    if (!Q || Q->dtype != DT_F32) {
        return rt_op_err(errcode, errbuf, errsz, "BAD_DTYPE", "HSTU_ATTN dense bias requires f32 Q/K/V");
    }
    if (__builtin_mul_overflow(max_S, max_S, &ss) || __builtin_mul_overflow(Bb, Hb, &bh) ||
        __builtin_mul_overflow(bh, ss, &n)) {
        return rt_op_err(errcode, errbuf, errsz, "BAD_ARG", "HSTU_ATTN dense bias shape overflow");
    }
    if (rel_bias->numel != n) {
        return rt_op_err(errcode, errbuf, errsz, "BAD_SHAPE",
                         "HSTU_ATTN dense bias numel must be Bb * Hb * max_S * max_S");
    }
    *out_numel = n;
    return true;
}
/* CR1-W7 end */

/* Shared validation for HSTU_ATTN_FWD and HSTU_ATTN_BWD. */
static bool rt_hstu_validate(const RtState *st,
                             const RtSlot *dO_opt,
                             const RtSlot *Q, const RtSlot *K, const RtSlot *V,
                             const RtSlot *offs, const RtSlot *rel_bias,
                             int64_t B, int64_t total_L, int64_t H, int64_t D,
                             int64_t max_S, int64_t bias_H,
                             double scale, int64_t norm_mode, int64_t causal,
                             int64_t *out_nqkv, int64_t *out_bias_numel,
                             int64_t *offs_buf, int64_t **out_offs_heap,
                             double *out_total_pairs,
                             char *errcode, char *errbuf, size_t errsz) {
    *out_offs_heap = NULL;
    if (st->is_cuda || (dO_opt && dO_opt->is_cuda) || (Q && Q->is_cuda) ||
        (K && K->is_cuda) || (V && V->is_cuda) || (offs && offs->is_cuda) ||
        (rel_bias && rel_bias->is_cuda)) {
        return rt_op_err(errcode, errbuf, errsz, "ERR_INVALID_ARG",
                         "HSTU_ATTN CPU op not supported on CUDA backend");
    }
    if (!Q || !K || !V || !offs) {
        return rt_op_err(errcode, errbuf, errsz, "BAD_ARG", "null HSTU_ATTN input slot");
    }
/* CR1-W1 begin */
    if ((Q->dtype != DT_F32 && Q->dtype != DT_BF16) ||
        K->dtype != Q->dtype || V->dtype != Q->dtype ||
        (dO_opt && dO_opt->dtype != Q->dtype)) {
        return rt_op_err(errcode, errbuf, errsz, "BAD_DTYPE",
                         "HSTU_ATTN Q/K/V/dO must have matching f32 or bf16 dtype");
    }
/* CR1-W1 end */
    if (offs->dtype != DT_I64 && offs->dtype != DT_I32) {
        return rt_op_err(errcode, errbuf, errsz, "BAD_DTYPE", "HSTU_ATTN seq_offsets must be i64 or i32");
    }
    if (rel_bias && rel_bias->dtype != DT_F32) {
        return rt_op_err(errcode, errbuf, errsz, "BAD_DTYPE", "HSTU_ATTN rel_bias must be f32");
    }
    if (B < 0 || total_L < 0 || H <= 0 || D <= 0 || max_S < 0 ||
        (norm_mode < 0 || norm_mode > 2) || (causal != 0 && causal != 1) ||
        !isfinite(scale) || fabs(scale) > (double)FLT_MAX) {
        /* The kernels use (float)scale: a finite double beyond FLT_MAX would be an undefined
         * conversion (UBSan float-cast-overflow) and an Inf scale in practice. */
        return rt_op_err(errcode, errbuf, errsz, "BAD_ARG", "invalid HSTU_ATTN dimensions or flags");
    }
    if (norm_mode == 0 && max_S <= 0) {
        return rt_op_err(errcode, errbuf, errsz, "BAD_ARG", "HSTU_ATTN norm_mode=0 requires max_S >= 1");
    }
    int64_t hd = 0, n_qkv = 0;
    if (__builtin_mul_overflow(H, D, &hd) || __builtin_mul_overflow(total_L, hd, &n_qkv)) {
        return rt_op_err(errcode, errbuf, errsz, "BAD_ARG", "HSTU_ATTN shape overflow");
    }
    if (Q->numel != n_qkv || K->numel != n_qkv || V->numel != n_qkv ||
        (dO_opt && dO_opt->numel != n_qkv)) {
        return rt_op_err(errcode, errbuf, errsz, "BAD_SHAPE", "HSTU_ATTN Q/K/V/dO numel mismatch");
    }
    /* numel >= 0, so this never forms B + 1 (signed overflow for B == INT64_MAX). */
    if (offs->numel < 1 || offs->numel - 1 != B) {
        return rt_op_err(errcode, errbuf, errsz, "BAD_SHAPE", "HSTU_ATTN seq_offsets length must be B+1");
    }
    int64_t bias_numel = 0;
    /* CR1-W7 begin */
    if (rel_bias && bias_H < 0) {
        if (!hstu_dense_bias_check(Q, rel_bias, B, H, max_S, bias_H, &bias_numel, errcode, errbuf, errsz)) {
            return false;
        }
    } else
    /* CR1-W7 end */
    if (rel_bias) {
        if ((bias_H != 1 && bias_H != H) || max_S <= 0) {
            return rt_op_err(errcode, errbuf, errsz, "BAD_ARG",
                             "HSTU_ATTN rel_bias requires bias_H in {1, H} and max_S >= 1");
        }
        int64_t two_ms = 0, blen = 0;
        if (__builtin_mul_overflow(max_S, (int64_t)2, &two_ms) ||
            __builtin_sub_overflow(two_ms, (int64_t)1, &blen) ||
            __builtin_mul_overflow(bias_H, blen, &bias_numel)) {
            return rt_op_err(errcode, errbuf, errsz, "BAD_ARG", "HSTU_ATTN rel_bias shape overflow");
        }
        if (rel_bias->numel != bias_numel) {
            return rt_op_err(errcode, errbuf, errsz, "BAD_SHAPE", "HSTU_ATTN rel_bias numel mismatch");
        }
    } else if (bias_H != 0) {
        return rt_op_err(errcode, errbuf, errsz, "BAD_ARG", "HSTU_ATTN bias_H must be 0 when rel_bias is none");
    }

    int64_t b_plus_1 = offs->numel;
    int64_t *off_arr = offs_buf;
    if (b_plus_1 > 256) {
        if ((uint64_t)b_plus_1 > SIZE_MAX / sizeof(int64_t)) {
            return rt_op_err(errcode, errbuf, errsz, "ERR_OOM", "OOM allocating offsets buffer");
        }
        off_arr = (int64_t *)malloc((size_t)b_plus_1 * sizeof(int64_t));
        if (!off_arr) return rt_op_err(errcode, errbuf, errsz, "ERR_OOM", "OOM allocating offsets buffer");
        *out_offs_heap = off_arr;
    }
    for (int64_t i = 0; i < b_plus_1; ++i) off_arr[i] = hstu_read_off(offs, i);
    if (off_arr[0] != 0 || off_arr[B] != total_L) {
        if (*out_offs_heap) { free(*out_offs_heap); *out_offs_heap = NULL; }
        return rt_op_err(errcode, errbuf, errsz, "BAD_ARG",
                         "HSTU_ATTN seq_offsets must start at 0 and end at total_L");
    }
    double pairs = 0.0;
    for (int64_t b = 0; b < B; ++b) {
        int64_t s0 = off_arr[b], s1 = off_arr[b + 1];
        if (s1 < s0 || s1 > total_L) {
            if (*out_offs_heap) { free(*out_offs_heap); *out_offs_heap = NULL; }
            return rt_op_err(errcode, errbuf, errsz, "BAD_ARG", "HSTU_ATTN seq_offsets not monotonic");
        }
        int64_t L_b = s1 - s0;
        if (rel_bias && L_b > max_S) {
            if (*out_offs_heap) { free(*out_offs_heap); *out_offs_heap = NULL; }
            return rt_op_err(errcode, errbuf, errsz, "BAD_ARG",
                             "HSTU_ATTN sequence length exceeds max_S for rel_bias");
        }
        pairs += causal ? (0.5 * (double)L_b * ((double)L_b + 1.0)) : ((double)L_b * (double)L_b);
    }
    *out_nqkv = n_qkv;
    *out_bias_numel = bias_numel;
    *out_total_pairs = pairs;
    return true;
}

/* CR1-W1 begin */
/* -------------------------------------------------------------------------
 * BF16 Flash-HSTU forward & backward (bf16 Q/K/V/dO, f32 SiLU/bias/accum,
 * bf16 forward O, f32 packed [dQ | dK | dV | d_rel_bias] backward grads).
 * W and scaled dS round to bf16 as tile-product operands; d_rel_bias uses
 * the unrounded derivative. Backward uses the straight-through derivative
 * of casts, not the derivative of quantization.
 * Uses AVX-512_BF16 vdpbf16ps tiles when available, else portable C11 fallback.
 * ------------------------------------------------------------------------- */
_Static_assert(HSTU_BR == 32 && HSTU_BC == 32, "BF16 HSTU requires 32x32 attention tiles");

/* Like the f32 causal kernel, use each group's common prefix and then the
 * per-query tails. A finite RHS can use the entire pre-masked bf16 tile. */
static void hstu_wv_accum_causal_rows_bf16(const uint16_t *w, const uint16_t *rhs, float *out,
                                            int64_t rhs_st, int64_t out_st, int m, int n,
                                            int64_t diag, int64_t d, bool zero_init) {
    if (diag >= n || !rt_hstu_bf16_rhs_nonfinite(rhs, rhs_st, n, d)) {
        rt_hstu_wv_tile_accum_bf16(w, rhs, out, rhs_st, out_st, m, n, d, zero_init);
        return;
    }
    for (int r0 = 0; r0 < m; r0 += 8) {
        int g = (m - r0 < 8) ? m - r0 : 8;
        int jmin = hstu_clamp_cols(diag + r0, n);
        rt_hstu_wv_range_bf16(w + r0 * HSTU_BC, rhs, out + r0 * out_st, rhs_st, out_st,
                              g, jmin, d, zero_init);
        for (int i = 0; i < g; ++i) {
            int jr = hstu_clamp_cols(diag + r0 + i, n);
            if (jr > jmin) {
                rt_hstu_wv_range_bf16(w + (r0 + i) * HSTU_BC + jmin, rhs + jmin * rhs_st,
                                      out + (r0 + i) * out_st, rhs_st, out_st, 1, jr - jmin, d, false);
            }
        }
    }
}

/* On the transposed dK/dV tiles, do the per-key heads first, then the common
 * suffix. Masked earlier queries never multiply a non-finite Q or dO. */
static void hstu_wv_accum_causal_keys_bf16(const uint16_t *w, const uint16_t *rhs, float *out,
                                            int64_t row_st, int m, int n, int64_t off, int64_t d) {
    if (off + m - 1 <= 0 || !rt_hstu_bf16_rhs_nonfinite(rhs, row_st, n, d)) {
        rt_hstu_wv_tile_accum_bf16(w, rhs, out, row_st, row_st, m, n, d, false);
        return;
    }
    for (int c0 = 0; c0 < m; c0 += 8) {
        int g = (m - c0 < 8) ? m - c0 : 8;
        int jmax = hstu_clamp_cols(off + c0 + g - 1, n);
        for (int i = 0; i < g; ++i) {
            int lo = hstu_clamp_cols(off + c0 + i, n);
            if (jmax > lo) {
                rt_hstu_wv_range_bf16(w + (c0 + i) * HSTU_BC + lo, rhs + lo * row_st,
                                      out + (c0 + i) * row_st, row_st, row_st, 1, jmax - lo, d, false);
            }
        }
        if (n > jmax) {
            rt_hstu_wv_range_bf16(w + c0 * HSTU_BC + jmax, rhs + jmax * row_st,
                                  out + c0 * row_st, row_st, row_st, g, n - jmax, d, false);
        }
    }
}

static bool hstu_fwd_qtile_bf16(const uint16_t *Q, const uint16_t *K, const uint16_t *V,
                                const float *rel_bias, uint16_t *O,
                                int64_t start_b, int64_t L_b, int64_t H, int64_t D,
                                int64_t h, int64_t max_S, int64_t bias_H,
                                float scale, float norm_scale, bool causal,
                                int64_t q0) {
    if (!rel_bias) max_S = 1; /* Bound unused bias indexing, as in the f32 kernel. */
    int br = (L_b - q0 < HSTU_BR) ? (int)(L_b - q0) : HSTU_BR;
    int64_t row_st = H * D;
    const uint16_t *Qb = Q + (start_b * H + h) * D;
    const uint16_t *Kb = K + (start_b * H + h) * D;
    const uint16_t *Vb = V + (start_b * H + h) * D;
    uint16_t *Ob = O + (start_b * H + h) * D;
    const float *bias_row = rel_bias
        ? (rel_bias + ((bias_H == 1) ? 0 : h) * (2 * max_S - 1))
        : NULL;

    _Alignas(64) float SW_tile[HSTU_BR * HSTU_BC];
    _Alignas(64) uint16_t W_bf16[HSTU_BR * HSTU_BC];
    _Alignas(64) float O_stack[HSTU_BR * 256];
    float *O_tile = O_stack;
    float *O_heap = NULL;
    if (D > 256) {
        size_t bytes;
        if (__builtin_mul_overflow((uint64_t)D, (size_t)br * sizeof(float), &bytes)) return false;
        O_heap = (float *)malloc(bytes);
        if (!O_heap) return false;
        O_tile = O_heap;
    }

    int64_t k_limit = causal ? q0 + br : L_b;
    const uint16_t *Q_q0 = Qb + q0 * row_st;
    uint16_t *O_q0 = Ob + q0 * row_st;

#if defined(__AVX512F__)
    const __m512 vscale = _mm512_set1_ps(scale);
    const __m512 vnorm  = _mm512_set1_ps(norm_scale);
    const __m512i vrev16 = _mm512_setr_epi32(15, 14, 13, 12, 11, 10, 9, 8,
                                             7, 6, 5, 4, 3, 2, 1, 0);
#endif

    if (k_limit <= 0) {
        for (int r = 0; r < br; ++r) {
            memset(O_q0 + (int64_t)r * row_st, 0, (size_t)D * sizeof(uint16_t));
        }
        free(O_heap);
        return true;
    }

    for (int64_t k0 = 0; k0 < k_limit; k0 += HSTU_BC) {
        int bc = (L_b - k0 < HSTU_BC) ? (int)(L_b - k0) : HSTU_BC;
        const uint16_t *K_k0 = Kb + k0 * row_st;
        const uint16_t *V_k0 = Vb + k0 * row_st;

        rt_hstu_qk_tile_causal_bf16(Q_q0, K_k0, row_st, br, bc,
                                    causal ? (q0 - k0 + 1) : (int64_t)bc, D, SW_tile);
#if defined(__AVX512F__)
        for (int r = 0; r < br; ++r) {
            int64_t qi = q0 + r;
            int j_valid = bc;
            if (causal) {
                int64_t cmax = qi - k0 + 1;
                if (cmax < j_valid) j_valid = (cmax > 0) ? (int)cmax : 0;
            }
            float *sw_row = SW_tile + r * HSTU_BC;
            if (j_valid <= 0) {
                _mm512_store_ps(sw_row, _mm512_setzero_ps());
                _mm512_store_ps(sw_row + 16, _mm512_setzero_ps());
                continue;
            }
            int64_t bias_base = qi - k0 + (max_S - 1);
            {
                __mmask16 jm = hstu_mask16(j_valid);
                __m512 s = _mm512_mul_ps(_mm512_maskz_load_ps(jm, sw_row), vscale);
                if (bias_row) {
                    if (j_valid >= 16) {
                        __m512 b = _mm512_permutexvar_ps(vrev16, _mm512_loadu_ps(bias_row + bias_base - 15));
                        s = _mm512_add_ps(s, b);
                    } else {
                        _Alignas(64) float btmp[16];
                        memset(btmp, 0, sizeof(btmp));
                        for (int j = 0; j < j_valid; ++j) btmp[j] = bias_row[bias_base - j];
                        s = _mm512_add_ps(s, _mm512_load_ps(btmp));
                    }
                }
                __m512 w = _mm512_maskz_mov_ps(jm, hstu_silu_scaled_avx512(s, vnorm));
                _mm512_store_ps(sw_row, w);
            }
            if (j_valid > 16) {
                int rem = j_valid - 16;
                __mmask16 jm = hstu_mask16(rem);
                __m512 s = _mm512_mul_ps(_mm512_maskz_load_ps(jm, sw_row + 16), vscale);
                if (bias_row) {
                    if (rem >= 16) {
                        __m512 b = _mm512_permutexvar_ps(vrev16, _mm512_loadu_ps(bias_row + bias_base - 31));
                        s = _mm512_add_ps(s, b);
                    } else {
                        _Alignas(64) float btmp[16];
                        memset(btmp, 0, sizeof(btmp));
                        for (int j = 0; j < rem; ++j) btmp[j] = bias_row[bias_base - (16 + j)];
                        s = _mm512_add_ps(s, _mm512_load_ps(btmp));
                    }
                }
                __m512 w = _mm512_maskz_mov_ps(jm, hstu_silu_scaled_avx512(s, vnorm));
                _mm512_store_ps(sw_row + 16, w);
            } else {
                _mm512_store_ps(sw_row + 16, _mm512_setzero_ps());
            }
        }
#else
        for (int r = 0; r < br; ++r) {
            int64_t qi = q0 + r;
            int j_valid = bc;
            if (causal) {
                int64_t cmax = qi - k0 + 1;
                if (cmax < j_valid) j_valid = (cmax > 0) ? (int)cmax : 0;
            }
            float *sw_row = SW_tile + r * HSTU_BC;
            int64_t bias_base = qi - k0 + (max_S - 1);
            for (int j = 0; j < j_valid; ++j) {
                float s = sw_row[j] * scale;
                if (bias_row) s += bias_row[bias_base - j];
                float silu, dsilu;
                /* Recompute the same pre-rounding W in forward and backward. */
                hstu_silu_and_grad_scalar(s, &silu, &dsilu);
                sw_row[j] = silu * norm_scale;
            }
            for (int j = j_valid; j < bc; ++j) sw_row[j] = 0.0f;
        }
#endif
        rt_hstu_f32_to_bf16_tile32(SW_tile, W_bf16, br, bc);
        hstu_wv_accum_causal_rows_bf16(W_bf16, V_k0, O_tile, row_st, D, br, bc,
                                       causal ? q0 - k0 + 1 : bc, D, k0 == 0);
    }

    for (int r = 0; r < br; ++r) {
        rt_hstu_store_f32_to_bf16_row(O_tile + (int64_t)r * D, O_q0 + (int64_t)r * row_st, D);
    }
    free(O_heap);
    return true;
}

static void hstu_bwd_bh_bf16(const uint16_t *dO, const uint16_t *Q, const uint16_t *K, const uint16_t *V,
                             const float *rel_bias,
                             float *dQ, float *dK, float *dV, float *dbias_local,
                             int64_t start_b, int64_t L_b, int64_t H, int64_t D,
                             int64_t h, int64_t max_S, int64_t bias_H,
                             float scale, float norm_scale, bool causal) {
    if (L_b <= 0) return;
    if (!rel_bias) max_S = 1; /* No bias extent is needed, as in the f32 kernel. */
    int64_t row_st = H * D;
    const uint16_t *dOb = dO + (start_b * H + h) * D;
    const uint16_t *Qb  = Q  + (start_b * H + h) * D;
    const uint16_t *Kb  = K  + (start_b * H + h) * D;
    const uint16_t *Vb  = V  + (start_b * H + h) * D;
    float *dQb = dQ + (start_b * H + h) * D;
    float *dKb = dK + (start_b * H + h) * D;
    float *dVb = dV + (start_b * H + h) * D;
    int64_t bias_len = 2 * max_S - 1;
    const float *bias_row = rel_bias ? (rel_bias + ((bias_H == 1) ? 0 : h) * bias_len) : NULL;
    float *dbias_row = dbias_local ? (dbias_local + ((bias_H == 1) ? 0 : h) * bias_len) : NULL;

    _Alignas(64) float S_tile[HSTU_BR * HSTU_BC];
    _Alignas(64) float dW_tile[HSTU_BR * HSTU_BC];
    _Alignas(64) float W_tile[HSTU_BR * HSTU_BC];
    _Alignas(64) float dS_tile[HSTU_BR * HSTU_BC];
    _Alignas(64) uint16_t W_bf16[HSTU_BR * HSTU_BC];
    _Alignas(64) uint16_t dS_bf16[HSTU_BR * HSTU_BC];
    _Alignas(64) uint16_t W_T_bf16[HSTU_BC * HSTU_BR];
    _Alignas(64) uint16_t dS_T_bf16[HSTU_BC * HSTU_BR];

#if defined(__AVX512F__)
    const __m512 vscale = _mm512_set1_ps(scale);
    const __m512 vnorm  = _mm512_set1_ps(norm_scale);
    const __m512i vrev16 = _mm512_setr_epi32(15, 14, 13, 12, 11, 10, 9, 8,
                                             7, 6, 5, 4, 3, 2, 1, 0);
#endif

    for (int64_t k0 = 0; k0 < L_b; k0 += HSTU_BC) {
        int bc = (L_b - k0 < HSTU_BC) ? (int)(L_b - k0) : HSTU_BC;
        const uint16_t *K_k0 = Kb + k0 * row_st;
        const uint16_t *V_k0 = Vb + k0 * row_st;
        float *dK_k0 = dKb + k0 * row_st;
        float *dV_k0 = dVb + k0 * row_st;

        int64_t q_start = causal ? k0 : 0;
        for (int64_t q0 = q_start; q0 < L_b; q0 += HSTU_BR) {
            int br = (L_b - q0 < HSTU_BR) ? (int)(L_b - q0) : HSTU_BR;
            const uint16_t *Q_q0  = Qb + q0 * row_st;
            const uint16_t *dO_q0 = dOb + q0 * row_st;
            float *dQ_q0 = dQb + q0 * row_st;

            int64_t qk_diag = causal ? (q0 - k0 + 1) : (int64_t)bc;
            rt_hstu_qk_tile_causal_bf16(Q_q0, K_k0, row_st, br, bc, qk_diag, D, S_tile);
            rt_hstu_qk_tile_causal_bf16(dO_q0, V_k0, row_st, br, bc, qk_diag, D, dW_tile);

#if defined(__AVX512F__)
            for (int r = 0; r < br; ++r) {
                int64_t qi = q0 + r;
                int j_valid = bc;
                if (causal) {
                    int64_t cmax = qi - k0 + 1;
                    if (cmax < j_valid) j_valid = (cmax > 0) ? (int)cmax : 0;
                }
                const float *s_row  = S_tile + r * HSTU_BC;
                const float *dw_row = dW_tile + r * HSTU_BC;
                float *w_row  = W_tile + r * HSTU_BC;
                float *ds_row = dS_tile + r * HSTU_BC;
                if (j_valid <= 0) {
                    _mm512_store_ps(w_row, _mm512_setzero_ps());
                    _mm512_store_ps(w_row + 16, _mm512_setzero_ps());
                    _mm512_store_ps(ds_row, _mm512_setzero_ps());
                    _mm512_store_ps(ds_row + 16, _mm512_setzero_ps());
                    continue;
                }
                int64_t bias_base = qi - k0 + (max_S - 1);
                {
                    __mmask16 jm = hstu_mask16(j_valid);
                    __m512 s = _mm512_mul_ps(_mm512_maskz_load_ps(jm, s_row), vscale);
                    if (bias_row) {
                        if (j_valid >= 16) {
                            __m512 b = _mm512_permutexvar_ps(vrev16, _mm512_loadu_ps(bias_row + bias_base - 15));
                            s = _mm512_add_ps(s, b);
                        } else {
                            _Alignas(64) float btmp[16];
                            memset(btmp, 0, sizeof(btmp));
                            for (int j = 0; j < j_valid; ++j) btmp[j] = bias_row[bias_base - j];
                            s = _mm512_add_ps(s, _mm512_load_ps(btmp));
                        }
                    }
                    __m512 silu, dsilu;
                    hstu_silu_and_grad_avx512(s, &silu, &dsilu);
                    __m512 w = _mm512_maskz_mov_ps(jm, _mm512_mul_ps(silu, vnorm));
                    __m512 dw = _mm512_maskz_load_ps(jm, dw_row);
                    __m512 ds_raw = _mm512_maskz_mov_ps(jm, _mm512_mul_ps(_mm512_mul_ps(dw, vnorm), dsilu));
                    _mm512_store_ps(w_row, w);
                    _mm512_store_ps(ds_row, _mm512_mul_ps(ds_raw, vscale));
                    if (dbias_row) {
                        if (j_valid >= 16) {
                            float *dst_b = dbias_row + bias_base - 15;
                            __m512 cur = _mm512_loadu_ps(dst_b);
                            __m512 rev_ds = _mm512_permutexvar_ps(vrev16, ds_raw);
                            _mm512_storeu_ps(dst_b, _mm512_add_ps(cur, rev_ds));
                        } else {
                            _Alignas(64) float dstmp[16];
                            _mm512_store_ps(dstmp, ds_raw);
                            for (int j = 0; j < j_valid; ++j) dbias_row[bias_base - j] += dstmp[j];
                        }
                    }
                }
                if (j_valid > 16) {
                    int rem = j_valid - 16;
                    __mmask16 jm = hstu_mask16(rem);
                    __m512 s = _mm512_mul_ps(_mm512_maskz_load_ps(jm, s_row + 16), vscale);
                    if (bias_row) {
                        if (rem >= 16) {
                            __m512 b = _mm512_permutexvar_ps(vrev16, _mm512_loadu_ps(bias_row + bias_base - 31));
                            s = _mm512_add_ps(s, b);
                        } else {
                            _Alignas(64) float btmp[16];
                            memset(btmp, 0, sizeof(btmp));
                            for (int j = 0; j < rem; ++j) btmp[j] = bias_row[bias_base - (16 + j)];
                            s = _mm512_add_ps(s, _mm512_load_ps(btmp));
                        }
                    }
                    __m512 silu, dsilu;
                    hstu_silu_and_grad_avx512(s, &silu, &dsilu);
                    __m512 w = _mm512_maskz_mov_ps(jm, _mm512_mul_ps(silu, vnorm));
                    __m512 dw = _mm512_maskz_load_ps(jm, dw_row + 16);
                    __m512 ds_raw = _mm512_maskz_mov_ps(jm, _mm512_mul_ps(_mm512_mul_ps(dw, vnorm), dsilu));
                    _mm512_store_ps(w_row + 16, w);
                    _mm512_store_ps(ds_row + 16, _mm512_mul_ps(ds_raw, vscale));
                    if (dbias_row) {
                        if (rem >= 16) {
                            float *dst_b = dbias_row + bias_base - 31;
                            __m512 cur = _mm512_loadu_ps(dst_b);
                            __m512 rev_ds = _mm512_permutexvar_ps(vrev16, ds_raw);
                            _mm512_storeu_ps(dst_b, _mm512_add_ps(cur, rev_ds));
                        } else {
                            _Alignas(64) float dstmp[16];
                            _mm512_store_ps(dstmp, ds_raw);
                            for (int j = 0; j < rem; ++j) dbias_row[bias_base - (16 + j)] += dstmp[j];
                        }
                    }
                } else {
                    _mm512_store_ps(w_row + 16, _mm512_setzero_ps());
                    _mm512_store_ps(ds_row + 16, _mm512_setzero_ps());
                }
            }
#else
            for (int r = 0; r < br; ++r) {
                int64_t qi = q0 + r;
                int j_valid = bc;
                if (causal) {
                    int64_t cmax = qi - k0 + 1;
                    if (cmax < j_valid) j_valid = (cmax > 0) ? (int)cmax : 0;
                }
                const float *s_row  = S_tile + r * HSTU_BC;
                const float *dw_row = dW_tile + r * HSTU_BC;
                float *w_row  = W_tile + r * HSTU_BC;
                float *ds_row = dS_tile + r * HSTU_BC;
                int64_t bias_base = qi - k0 + (max_S - 1);
                for (int j = 0; j < j_valid; ++j) {
                    float s = s_row[j] * scale;
                    if (bias_row) s += bias_row[bias_base - j];
                    float silu = 0.0f, dsilu = 0.0f;
                    hstu_silu_and_grad_scalar(s, &silu, &dsilu);
                    w_row[j] = silu * norm_scale;
                    float ds_raw = dw_row[j] * norm_scale * dsilu;
                    ds_row[j] = ds_raw * scale;
                    if (dbias_row) dbias_row[bias_base - j] += ds_raw;
                }
                for (int j = j_valid; j < bc; ++j) {
                    w_row[j] = 0.0f;
                    ds_row[j] = 0.0f;
                }
            }
#endif

            rt_hstu_f32_to_bf16_tile32(dS_tile, dS_bf16, br, bc);
            rt_hstu_f32_to_bf16_tile32(W_tile, W_bf16, br, bc);
            rt_hstu_transpose_bf16_tile32(dS_bf16, dS_T_bf16, br, bc);
            rt_hstu_transpose_bf16_tile32(W_bf16, W_T_bf16, br, bc);

            int64_t diag = causal ? q0 - k0 + 1 : bc;
            int64_t off = causal ? k0 - q0 : 1 - bc;
            hstu_wv_accum_causal_rows_bf16(dS_bf16, K_k0, dQ_q0, row_st, row_st, br, bc, diag, D, false);
            hstu_wv_accum_causal_keys_bf16(dS_T_bf16, Q_q0, dK_k0, row_st, bc, br, off, D);
            hstu_wv_accum_causal_keys_bf16(W_T_bf16, dO_q0, dV_k0, row_st, bc, br, off, D);
        }
    }
}

typedef struct {
    const uint16_t *Q;
    const uint16_t *K;
    const uint16_t *V;
    const float *rel_bias;
    uint16_t *O;
    const int64_t *offs_i64;
    const RtHstuFwdTask *tasks;
    int64_t n_tasks;
    int64_t H;
    int64_t D;
    int64_t max_S;
    int64_t bias_H;
    float scale;
    int norm_mode;
    bool causal;
    _Atomic int64_t next_idx;
    _Atomic bool oom;
} RtHstuFwdBf16PoolCtx;

static void rt_hstu_fwd_bf16_pool_worker(void *arg, int tid, int nthreads) {
    (void)tid;
    (void)nthreads;
    RtHstuFwdBf16PoolCtx *c = (RtHstuFwdBf16PoolCtx *)arg;
    for (;;) {
        int64_t idx = atomic_fetch_add_explicit(&c->next_idx, 1, memory_order_relaxed);
        if (idx >= c->n_tasks) break;
        if (atomic_load_explicit(&c->oom, memory_order_relaxed)) break;
        RtHstuFwdTask t = c->tasks[idx];
        int64_t s0 = c->offs_i64[t.b];
        int64_t L_b = c->offs_i64[t.b + 1] - s0;
        float nscale = hstu_norm_scale(L_b, c->max_S, c->norm_mode);
        if (!hstu_fwd_qtile_bf16(c->Q, c->K, c->V, c->rel_bias, c->O,
                                 s0, L_b, c->H, c->D, t.h, c->max_S, c->bias_H,
                                 c->scale, nscale, c->causal, t.q0)) {
            atomic_store_explicit(&c->oom, true, memory_order_relaxed);
            break;
        }
    }
}

/* CR1-W1 end */

/* CR1-W7 begin: dense additive attention bias kernels (f32) */
/* -------------------------------------------------------------------------
 * Dense-bias mode: w_ij = SiLU(scale * q_i . k_j + bias[b|0, h|0, i, j]) * norm_scale with (i, j) the
 * within-sequence positions, matching the padded composed path (generative-recommenders HSTU with a
 * RelativeBucketedTimeAndPositionBasedBias [B, N, N] output, SDPA float attn_mask). Backward writes
 * d_bias into the packed tail. When the bias has no broadcast dims every (b, h) pair writes its own
 * output slice directly; otherwise every pair writes a private compact scratch region holding only
 * its unmasked (i, j) entries (L_b (L_b + 1) / 2 causal, L_b^2 otherwise), and the regions are reduced
 * afterwards in fixed (b, h) order. Results are bit-identical for every thread count and scheduling
 * (no atomics on data). Scratch is bounded: pairs are processed in waves of at most
 * hstu_dense_scratch_budget() floats (or one region), and the per-element summation order is the
 * (b, h) order whatever the wave split.
 * ------------------------------------------------------------------------- */

#define HSTU_DENSE_SCRATCH_FLOATS ((int64_t)16 * 1024 * 1024)

/* Scratch wave budget in floats: HSTU_DENSE_SCRATCH_FLOATS, or ALIEN_ML_HSTU_SCRATCH_FLOATS when set
 * (clamped to [1, 2^30]; used by tests to force many waves, results are budget-invariant). */
static int64_t hstu_dense_scratch_budget(void) {
    const char *env = getenv("ALIEN_ML_HSTU_SCRATCH_FLOATS");
    if (env && env[0] != '\0') {
        long long v = strtoll(env, NULL, 10);
        if (v >= 1) return (v > ((long long)1 << 30)) ? ((int64_t)1 << 30) : (int64_t)v;
    }
    return HSTU_DENSE_SCRATCH_FLOATS;
}

/* Row offset of d_bias row i inside a (b, h) region: full [max_S, max_S] slice (mode 0), compact
 * causal triangle (mode 1), or compact [L_b, L_b] square (mode 2). */
static inline int64_t hstu_dense_row_off(int row_mode, int64_t i, int64_t L_b, int64_t max_S) {
    if (row_mode == 1) return i * (i + 1) / 2;
    if (row_mode == 2) return i * L_b;
    return i * max_S;
}

/* Number of scratch floats a (b, h) pair of length L_b needs in compact mode. */
static inline int64_t hstu_dense_region_len(int64_t L_b, bool causal) {
    return causal ? (L_b * (L_b + 1) / 2) : (L_b * L_b);
}

/* Returns the [max_S, max_S] bias slice used by sequence b, head h. */
static inline int64_t hstu_dense_slice_index(int64_t b, int64_t h, int64_t Bb, int64_t Hb) {
    return ((Bb == 1) ? 0 : b) * Hb + ((Hb == 1) ? 0 : h);
}

/* Executes one forward query tile [q0, q0 + br) for sequence b, head h with a dense bias slice. Causally
 * masked keys never enter the W * V product (hstu_wv_accum_causal_rows), so a non-finite future V row
 * cannot turn 0 * Inf into NaN in a row that cannot see it (same rule as hstu_fwd_qtile). */
static void hstu_fwd_qtile_dense(const float *Q, const float *K, const float *V,
                                 const float *bias_bh, float *O,
                                 int64_t start_b, int64_t L_b, int64_t H, int64_t D,
                                 int64_t h, int64_t max_S,
                                 float scale, float norm_scale, bool causal, int64_t q0) {
    int br = (L_b - q0 < HSTU_BR) ? (int)(L_b - q0) : HSTU_BR;
    int64_t row_st = H * D;
    const float *Qb = Q + (start_b * H + h) * D;
    const float *Kb = K + (start_b * H + h) * D;
    const float *Vb = V + (start_b * H + h) * D;
    float *Ob = O + (start_b * H + h) * D;

    _Alignas(64) float SW_tile[HSTU_BR * HSTU_BC];
    int64_t k_limit = causal ? ((q0 + br < L_b) ? (q0 + br) : L_b) : L_b;

#if defined(__AVX512F__)
    const __m512 vscale = _mm512_set1_ps(scale);
    const __m512 vnorm  = _mm512_set1_ps(norm_scale);
#endif

    for (int64_t k0 = 0; k0 < k_limit; k0 += HSTU_BC) {
        int bc = (L_b - k0 < HSTU_BC) ? (int)(L_b - k0) : HSTU_BC;
        const float *Q_q0 = Qb + q0 * row_st;
        const float *K_k0 = Kb + k0 * row_st;
        const float *V_k0 = Vb + k0 * row_st;
        float *O_q0 = Ob + q0 * row_st;

#if defined(__AVX512F__)
        hstu_qk_tile_causal_avx512(Q_q0, K_k0, row_st, br, bc,
                                   causal ? (q0 - k0 + 1) : (int64_t)bc, D, SW_tile);
        for (int r = 0; r < br; ++r) {
            int64_t qi = q0 + r;
            int j_valid = bc;
            if (causal) {
                int64_t cmax = qi - k0 + 1;
                if (cmax < j_valid) j_valid = (cmax > 0) ? (int)cmax : 0;
            }
            float *sw_row = SW_tile + r * HSTU_BC;
            if (j_valid <= 0) {
                _mm512_store_ps(sw_row, _mm512_setzero_ps());
                _mm512_store_ps(sw_row + 16, _mm512_setzero_ps());
                continue;
            }
            const float *brow = bias_bh + qi * max_S + k0;
            {
                __mmask16 jm = hstu_mask16(j_valid);
                __m512 s = _mm512_mul_ps(_mm512_maskz_load_ps(jm, sw_row), vscale);
                s = _mm512_add_ps(s, _mm512_maskz_loadu_ps(jm, brow));
                _mm512_store_ps(sw_row, _mm512_maskz_mov_ps(jm, hstu_silu_scaled_avx512(s, vnorm)));
            }
            if (j_valid > 16) {
                __mmask16 jm = hstu_mask16(j_valid - 16);
                __m512 s = _mm512_mul_ps(_mm512_maskz_load_ps(jm, sw_row + 16), vscale);
                s = _mm512_add_ps(s, _mm512_maskz_loadu_ps(jm, brow + 16));
                _mm512_store_ps(sw_row + 16, _mm512_maskz_mov_ps(jm, hstu_silu_scaled_avx512(s, vnorm)));
            } else {
                _mm512_store_ps(sw_row + 16, _mm512_setzero_ps());
            }
        }
        hstu_wv_accum_causal_rows(SW_tile, V_k0, O_q0, row_st, br, bc,
                                  causal ? (q0 - k0 + 1) : (int64_t)bc, D, k0 == 0);
#else
        hstu_qk_tile_causal_scalar(Q_q0, K_k0, row_st, br, bc,
                                   causal ? (q0 - k0 + 1) : (int64_t)bc, D, SW_tile);
        for (int r = 0; r < br; ++r) {
            int64_t qi = q0 + r;
            int j_valid = bc;
            if (causal) {
                int64_t cmax = qi - k0 + 1;
                if (cmax < j_valid) j_valid = (cmax > 0) ? (int)cmax : 0;
            }
            float *sw_row = SW_tile + r * HSTU_BC;
            const float *brow = bias_bh + qi * max_S + k0;
            for (int j = 0; j < j_valid; ++j) {
                float s = sw_row[j] * scale + brow[j];
                sw_row[j] = hstu_silu_scalar(s) * norm_scale;
            }
            for (int j = (j_valid > 0 ? j_valid : 0); j < bc; ++j) sw_row[j] = 0.0f;
        }
        hstu_wv_accum_causal_rows(SW_tile, V_k0, O_q0, row_st, br, bc,
                                  causal ? (q0 - k0 + 1) : (int64_t)bc, D, k0 == 0);
#endif
    }
}

/* Executes the full backward for one (b, h) pair with a dense bias slice. Writes (never accumulates)
 * ds_raw = dW * norm_scale * SiLU'(s) into dbias_bh[hstu_dense_row_off(row_mode, i) + j] for every
 * unmasked (i, j). dQ/dK/dV accumulate only causally visible (i, j) pairs (hstu_wv_accum_causal_rows /
 * hstu_wv_accum_causal_keys), matching hstu_bwd_bh, so masked zeros never multiply non-finite rows. */
static void hstu_bwd_bh_dense(const float *dO, const float *Q, const float *K, const float *V,
                              const float *bias_bh,
                              float *dQ, float *dK, float *dV, float *dbias_bh, int row_mode,
                              int64_t start_b, int64_t L_b, int64_t H, int64_t D,
                              int64_t h, int64_t max_S,
                              float scale, float norm_scale, bool causal) {
    if (L_b <= 0) return;
    int64_t row_st = H * D;
    const float *dOb = dO + (start_b * H + h) * D;
    const float *Qb  = Q  + (start_b * H + h) * D;
    const float *Kb  = K  + (start_b * H + h) * D;
    const float *Vb  = V  + (start_b * H + h) * D;
    float *dQb = dQ + (start_b * H + h) * D;
    float *dKb = dK + (start_b * H + h) * D;
    float *dVb = dV + (start_b * H + h) * D;

    _Alignas(64) float S_tile[HSTU_BR * HSTU_BC];
    _Alignas(64) float dW_tile[HSTU_BR * HSTU_BC];
    _Alignas(64) float W_tile[HSTU_BR * HSTU_BC];
    _Alignas(64) float dS_tile[HSTU_BR * HSTU_BC];
    _Alignas(64) float W_T[HSTU_BC * HSTU_BR];
    _Alignas(64) float dS_T[HSTU_BC * HSTU_BR];

#if defined(__AVX512F__)
    const __m512 vscale = _mm512_set1_ps(scale);
    const __m512 vnorm  = _mm512_set1_ps(norm_scale);
#endif

    for (int64_t k0 = 0; k0 < L_b; k0 += HSTU_BC) {
        int bc = (L_b - k0 < HSTU_BC) ? (int)(L_b - k0) : HSTU_BC;
        const float *K_k0 = Kb + k0 * row_st;
        const float *V_k0 = Vb + k0 * row_st;
        float *dK_k0 = dKb + k0 * row_st;
        float *dV_k0 = dVb + k0 * row_st;

        int64_t q_start = causal ? k0 : 0;
        for (int64_t q0 = q_start; q0 < L_b; q0 += HSTU_BR) {
            int br = (L_b - q0 < HSTU_BR) ? (int)(L_b - q0) : HSTU_BR;
            const float *Q_q0  = Qb + q0 * row_st;
            const float *dO_q0 = dOb + q0 * row_st;
            float *dQ_q0 = dQb + q0 * row_st;

#if defined(__AVX512F__)
            int64_t qk_diag = causal ? (q0 - k0 + 1) : (int64_t)bc;
            hstu_qk_tile_causal_avx512(Q_q0, K_k0, row_st, br, bc, qk_diag, D, S_tile);
            hstu_qk_tile_causal_avx512(dO_q0, V_k0, row_st, br, bc, qk_diag, D, dW_tile);
            for (int r = 0; r < br; ++r) {
                int64_t qi = q0 + r;
                int j_valid = bc;
                if (causal) {
                    int64_t cmax = qi - k0 + 1;
                    if (cmax < j_valid) j_valid = (cmax > 0) ? (int)cmax : 0;
                }
                const float *s_row  = S_tile + r * HSTU_BC;
                const float *dw_row = dW_tile + r * HSTU_BC;
                float *w_row  = W_tile + r * HSTU_BC;
                float *ds_row = dS_tile + r * HSTU_BC;
                if (j_valid <= 0) {
                    _mm512_store_ps(w_row, _mm512_setzero_ps());
                    _mm512_store_ps(w_row + 16, _mm512_setzero_ps());
                    _mm512_store_ps(ds_row, _mm512_setzero_ps());
                    _mm512_store_ps(ds_row + 16, _mm512_setzero_ps());
                    continue;
                }
                const float *brow = bias_bh + qi * max_S + k0;
                float *dbrow = dbias_bh + hstu_dense_row_off(row_mode, qi, L_b, max_S) + k0;
                for (int c = 0; c < 2; ++c) {
                    int cnt = j_valid - 16 * c;
                    if (cnt <= 0) {
                        _mm512_store_ps(w_row + 16 * c, _mm512_setzero_ps());
                        _mm512_store_ps(ds_row + 16 * c, _mm512_setzero_ps());
                        continue;
                    }
                    __mmask16 jm = hstu_mask16(cnt);
                    __m512 s = _mm512_mul_ps(_mm512_maskz_load_ps(jm, s_row + 16 * c), vscale);
                    s = _mm512_add_ps(s, _mm512_maskz_loadu_ps(jm, brow + 16 * c));
                    __m512 silu, dsilu;
                    hstu_silu_and_grad_avx512(s, &silu, &dsilu);
                    __m512 w = _mm512_maskz_mov_ps(jm, _mm512_mul_ps(silu, vnorm));
                    __m512 dw = _mm512_maskz_load_ps(jm, dw_row + 16 * c);
                    __m512 ds_raw = _mm512_maskz_mov_ps(jm, _mm512_mul_ps(_mm512_mul_ps(dw, vnorm), dsilu));
                    _mm512_store_ps(w_row + 16 * c, w);
                    _mm512_store_ps(ds_row + 16 * c, _mm512_mul_ps(ds_raw, vscale));
                    _mm512_mask_storeu_ps(dbrow + 16 * c, jm, ds_raw);
                }
            }
            hstu_wv_accum_causal_rows(dS_tile, K_k0, dQ_q0, row_st, br, bc,
                                      causal ? (q0 - k0 + 1) : (int64_t)bc, D, false);
            hstu_transpose_tile32(dS_tile, dS_T, br, bc);
            hstu_transpose_tile32(W_tile, W_T, br, bc);
            hstu_wv_accum_causal_keys(dS_T, Q_q0, dK_k0, row_st, bc, br,
                                      causal ? (k0 - q0) : -(int64_t)bc, D);
            hstu_wv_accum_causal_keys(W_T, dO_q0, dV_k0, row_st, bc, br,
                                      causal ? (k0 - q0) : -(int64_t)bc, D);
#else
            int64_t qk_diag = causal ? (q0 - k0 + 1) : (int64_t)bc;
            hstu_qk_tile_causal_scalar(Q_q0, K_k0, row_st, br, bc, qk_diag, D, S_tile);
            hstu_qk_tile_causal_scalar(dO_q0, V_k0, row_st, br, bc, qk_diag, D, dW_tile);
            for (int r = 0; r < br; ++r) {
                int64_t qi = q0 + r;
                int j_valid = bc;
                if (causal) {
                    int64_t cmax = qi - k0 + 1;
                    if (cmax < j_valid) j_valid = (cmax > 0) ? (int)cmax : 0;
                }
                const float *s_row  = S_tile + r * HSTU_BC;
                const float *dw_row = dW_tile + r * HSTU_BC;
                float *w_row  = W_tile + r * HSTU_BC;
                float *ds_row = dS_tile + r * HSTU_BC;
                const float *brow = bias_bh + qi * max_S + k0;
                float *dbrow = dbias_bh + hstu_dense_row_off(row_mode, qi, L_b, max_S) + k0;
                for (int j = 0; j < j_valid; ++j) {
                    float s = s_row[j] * scale + brow[j];
                    float silu = 0.0f, dsilu = 0.0f;
                    hstu_silu_and_grad_scalar(s, &silu, &dsilu);
                    w_row[j] = silu * norm_scale;
                    float ds_raw = dw_row[j] * norm_scale * dsilu;
                    ds_row[j] = ds_raw * scale;
                    dbrow[j] = ds_raw;
                }
                for (int j = (j_valid > 0 ? j_valid : 0); j < bc; ++j) {
                    w_row[j] = 0.0f;
                    ds_row[j] = 0.0f;
                }
            }
            hstu_wv_accum_causal_rows(dS_tile, K_k0, dQ_q0, row_st, br, bc,
                                      causal ? (q0 - k0 + 1) : (int64_t)bc, D, false);
            hstu_transpose_tile32(dS_tile, dS_T, br, bc);
            hstu_transpose_tile32(W_tile, W_T, br, bc);
            hstu_wv_accum_causal_keys(dS_T, Q_q0, dK_k0, row_st, bc, br,
                                      causal ? (k0 - q0) : -(int64_t)bc, D);
            hstu_wv_accum_causal_keys(W_T, dO_q0, dV_k0, row_st, bc, br,
                                      causal ? (k0 - q0) : -(int64_t)bc, D);
#endif
        }
    }
}

typedef struct {
    const float *Q;
    const float *K;
    const float *V;
    const float *bias;
    float *O;
    const int64_t *offs_i64;
    const RtHstuFwdTask *tasks;
    int64_t n_tasks;
    int64_t H;
    int64_t D;
    int64_t max_S;
    int64_t Bb;
    int64_t Hb;
    float scale;
    int norm_mode;
    bool causal;
    _Atomic int64_t next_idx;
} RtHstuDenseFwdCtx;

/* Pool worker: drains (b, h, q_tile) tasks; every task writes disjoint O rows. */
static void rt_hstu_dense_fwd_worker(void *arg, int tid, int nthreads) {
    (void)tid;
    (void)nthreads;
    RtHstuDenseFwdCtx *c = (RtHstuDenseFwdCtx *)arg;
    int64_t ss = c->max_S * c->max_S;
    for (;;) {
        int64_t idx = atomic_fetch_add_explicit(&c->next_idx, 1, memory_order_relaxed);
        if (idx >= c->n_tasks) break;
        RtHstuFwdTask t = c->tasks[idx];
        int64_t s0 = c->offs_i64[t.b];
        int64_t L_b = c->offs_i64[t.b + 1] - s0;
        float nscale = hstu_norm_scale(L_b, c->max_S, c->norm_mode);
        const float *bs = c->bias + hstu_dense_slice_index(t.b, t.h, c->Bb, c->Hb) * ss;
        hstu_fwd_qtile_dense(c->Q, c->K, c->V, bs, c->O, s0, L_b, c->H, c->D, t.h, c->max_S,
                             c->scale, nscale, c->causal, t.q0);
    }
}

typedef struct {
    const float *dO;
    const float *Q;
    const float *K;
    const float *V;
    const float *bias;
    float *dQ;
    float *dK;
    float *dV;
    float *dbias;
    float *scratch;
    const int64_t *seq_off; /* compact scratch prefix per live sequence (H regions of rl(L_b) each) */
    const int64_t *live_b;  /* increasing indices of the sequences with L_b > 0 */
    int64_t n_live;
    const int64_t *offs_i64;
    int64_t H;
    int64_t D;
    int64_t max_S;
    int64_t Bb;
    int64_t Hb;
    int64_t bh_begin;
    int64_t bh_end;
    float scale;
    int norm_mode;
    bool causal;
    _Atomic int64_t next;
} RtHstuDenseBwdCtx;

/* Absolute compact scratch offset of live pair p in [0, n_live * H] (p = n_live * H is the end). */
static inline int64_t hstu_dense_pair_off(const RtHstuDenseBwdCtx *c, int64_t p) {
    int64_t li = p / c->H;
    if (li >= c->n_live) return c->seq_off[c->n_live];
    int64_t b = c->live_b[li];
    int64_t rl = hstu_dense_region_len(c->offs_i64[b + 1] - c->offs_i64[b], c->causal);
    return c->seq_off[li] + (p % c->H) * rl;
}

/* Pool worker: drains live (b, h) pairs of the current wave into private scratch (or direct) d_bias
 * slices. Pair index p maps to b = live_b[p / H], h = p % H, so p order is (b, h) order. */
static void rt_hstu_dense_bwd_worker(void *arg, int tid, int nthreads) {
    (void)tid;
    (void)nthreads;
    RtHstuDenseBwdCtx *c = (RtHstuDenseBwdCtx *)arg;
    int64_t ss = c->max_S * c->max_S;
    for (;;) {
        int64_t bh = c->bh_begin + atomic_fetch_add_explicit(&c->next, 1, memory_order_relaxed);
        if (bh >= c->bh_end) break;
        int64_t b = c->live_b[bh / c->H];
        int64_t h = bh % c->H;
        int64_t s0 = c->offs_i64[b];
        int64_t L_b = c->offs_i64[b + 1] - s0;
        if (L_b <= 0) continue;
        float nscale = hstu_norm_scale(L_b, c->max_S, c->norm_mode);
        int64_t si = hstu_dense_slice_index(b, h, c->Bb, c->Hb);
        float *db = c->scratch ? (c->scratch + (hstu_dense_pair_off(c, bh) - hstu_dense_pair_off(c, c->bh_begin)))
                               : (c->dbias + si * ss);
        int row_mode = c->scratch ? (c->causal ? 1 : 2) : 0;
        hstu_bwd_bh_dense(c->dO, c->Q, c->K, c->V, c->bias + si * ss,
                          c->dQ, c->dK, c->dV, db, row_mode, s0, L_b, c->H, c->D, h, c->max_S,
                          c->scale, nscale, c->causal);
    }
}

/* A stripe owns its output rows across all bias slices. Walk each compact wave in (b, h)
 * order to preserve the sum for broadcast slices; visit only the rows of each live pair. */
static void hstu_dense_reduce_stripe(const RtHstuDenseBwdCtx *c, int64_t first_row,
                                     int64_t row_count, int64_t row_stride) {
    int64_t ss = c->max_S * c->max_S;
    int row_mode = c->causal ? 1 : 2;
    const float *pair_src = c->scratch;
    for (int64_t bh = c->bh_begin; bh < c->bh_end; ++bh) {
        int64_t b = c->live_b[bh / c->H];
        int64_t L_b = c->offs_i64[b + 1] - c->offs_i64[b];
        if (first_row < L_b) {
            int64_t h = bh % c->H;
            float *slice = c->dbias + hstu_dense_slice_index(b, h, c->Bb, c->Hb) * ss;
            for (int64_t i0 = first_row; i0 < L_b; i0 += row_stride) {
                int64_t i1 = i0 + row_count < L_b ? i0 + row_count : L_b;
                for (int64_t i = i0; i < i1; ++i) {
                    int64_t jlim = c->causal ? (i + 1) : L_b;
                    float *dst = slice + i * c->max_S;
                    const float *src = pair_src + hstu_dense_row_off(row_mode, i, L_b, c->max_S);
                    for (int64_t j = 0; j < jlim; ++j) dst[j] += src[j];
                }
            }
        }
        pair_src += hstu_dense_region_len(L_b, c->causal);
    }
}

/* Adjacent rows share a tile for locality. Round-robin tiles balance the causal triangle;
 * two stripes per worker allow the pool to redistribute work from a delayed worker. */
static void rt_hstu_dense_reduce_worker(void *arg, int tid, int nthreads) {
    (void)tid;
    RtHstuDenseBwdCtx *c = (RtHstuDenseBwdCtx *)arg;
    if (nthreads == 1) {
        hstu_dense_reduce_stripe(c, 0, c->max_S, c->max_S);
        return;
    }
    const int64_t rows_per_tile = 4;
    int64_t stripes = 2 * nthreads;
    int64_t stride = stripes * rows_per_tile;
    for (;;) {
        int64_t s = atomic_fetch_add_explicit(&c->next, 1, memory_order_relaxed);
        int64_t first_row = s * rows_per_tile;
        if (s >= stripes || first_row >= c->max_S) break;
        hstu_dense_reduce_stripe(c, first_row, rows_per_tile, stride);
    }
}

/* Dense-bias forward: validated by rt_hstu_validate (bias_H < 0 dense code), threaded over q tiles. */
static bool rt_op_hstu_attn_fwd_dense(RtState *st,
                                      const RtSlot *Q, const RtSlot *K, const RtSlot *V,
                                      const RtSlot *offs, const RtSlot *bias,
                                      int64_t B, int64_t total_L, int64_t H, int64_t D,
                                      int64_t max_S, int64_t bias_H,
                                      double scale, int64_t norm_mode, int64_t causal,
                                      uint64_t *out_h, char *errcode, char *errbuf, size_t errsz) {
    int64_t n_qkv = 0, bias_numel = 0;
    int64_t offs_stack[256];
    int64_t *offs_heap = NULL;
    double total_pairs = 0.0;
    if (!bias) {
        return rt_op_err(errcode, errbuf, errsz, "BAD_ARG", "HSTU_ATTN dense bias code requires a bias slot");
    }
    if (!rt_hstu_validate(st, NULL, Q, K, V, offs, bias,
                          B, total_L, H, D, max_S, bias_H, scale, norm_mode, causal,
                          &n_qkv, &bias_numel, offs_stack, &offs_heap, &total_pairs,
                          errcode, errbuf, errsz)) {
        return false;
    }
    int64_t Bb = 1, Hb = 1;
    (void)hstu_dense_bias_decode(bias_H, B, H, &Bb, &Hb);
    const int64_t *off_arr = offs_heap ? offs_heap : offs_stack;
    int oslot = rt_alloc_slot_ex(st, DT_F32, n_qkv, false, out_h, errbuf, errsz);
    if (oslot < 0) {
        free(offs_heap);
        return rt_op_err(errcode, NULL, 0, "ALLOC_FAIL", "");
    }
    if (B == 0 || total_L == 0) {
        free(offs_heap);
        return true;
    }
    const float *qp = (const float *)Q->host_ptr;
    const float *kp = (const float *)K->host_ptr;
    const float *vp = (const float *)V->host_ptr;
    const float *bp = (const float *)bias->host_ptr;
    float *op = (float *)st->slots[oslot].host_ptr;
    float fscale = (float)scale;
    int64_t ss = max_S * max_S;

    double est_flops = 4.0 * total_pairs * (double)H * (double)D;
    int64_t n_tasks = 0;
    for (int64_t b = 0; b < B; ++b) {
        int64_t L_b = off_arr[b + 1] - off_arr[b];
        if (L_b > 0) n_tasks += ((L_b + HSTU_BR - 1) / HSTU_BR) * H;
    }
    if (est_flops >= 131072.0 && n_tasks > 1) {
        RtHstuFwdTask stack_tasks[256];
        RtHstuFwdTask *tasks = stack_tasks;
        RtHstuFwdTask *tasks_heap = NULL;
        if (n_tasks > 256) {
            size_t tbytes = 0;
            tasks = NULL;
            if (!__builtin_mul_overflow((size_t)n_tasks, sizeof(RtHstuFwdTask), &tbytes)) {
                tasks_heap = (RtHstuFwdTask *)malloc(tbytes);
                tasks = tasks_heap;
            }
        }
        if (tasks) {
            int64_t ti = 0;
            for (int64_t b = 0; b < B; ++b) {
                int64_t L_b = off_arr[b + 1] - off_arr[b];
                if (L_b <= 0) continue;
                for (int64_t h = 0; h < H; ++h) {
                    for (int64_t q0 = 0; q0 < L_b; q0 += HSTU_BR) {
                        tasks[ti].b = b;
                        tasks[ti].h = h;
                        tasks[ti].q0 = q0;
                        ti++;
                    }
                }
            }
            RtHstuDenseFwdCtx ctx;
            ctx.Q = qp; ctx.K = kp; ctx.V = vp; ctx.bias = bp; ctx.O = op;
            ctx.offs_i64 = off_arr; ctx.tasks = tasks; ctx.n_tasks = n_tasks;
            ctx.H = H; ctx.D = D; ctx.max_S = max_S; ctx.Bb = Bb; ctx.Hb = Hb;
            ctx.scale = fscale; ctx.norm_mode = (int)norm_mode; ctx.causal = (causal != 0);
            atomic_init(&ctx.next_idx, 0);
            int max_t = (n_tasks < RT_POOL_MAX_THREADS) ? (int)n_tasks : RT_POOL_MAX_THREADS;
            rt_pool_run(&st->pool, max_t, rt_hstu_dense_fwd_worker, &ctx);
            free(tasks_heap);
            free(offs_heap);
            return true;
        }
    }
    for (int64_t b = 0; b < B; ++b) {
        int64_t s0 = off_arr[b];
        int64_t L_b = off_arr[b + 1] - s0;
        if (L_b <= 0) continue;
        float nscale = hstu_norm_scale(L_b, max_S, (int)norm_mode);
        for (int64_t h = 0; h < H; ++h) {
            const float *bs = bp + hstu_dense_slice_index(b, h, Bb, Hb) * ss;
            for (int64_t q0 = 0; q0 < L_b; q0 += HSTU_BR) {
                hstu_fwd_qtile_dense(qp, kp, vp, bs, op, s0, L_b, H, D, h, max_S,
                                     fscale, nscale, causal != 0, q0);
            }
        }
    }
    free(offs_heap);
    return true;
}

/* Dense-bias backward: packed [dQ | dK | dV | d_bias (Bb * Hb * max_S^2)], deterministic for any
 * thread count. Broadcast dims go through bounded per-(b, h) scratch waves reduced in (b, h) order. */
static bool rt_op_hstu_attn_bwd_dense(RtState *st,
                                      const RtSlot *dO,
                                      const RtSlot *Q, const RtSlot *K, const RtSlot *V,
                                      const RtSlot *offs, const RtSlot *bias,
                                      int64_t B, int64_t total_L, int64_t H, int64_t D,
                                      int64_t max_S, int64_t bias_H,
                                      double scale, int64_t norm_mode, int64_t causal,
                                      uint64_t *out_h, char *errcode, char *errbuf, size_t errsz) {
    int64_t n_qkv = 0, bias_numel = 0;
    int64_t offs_stack[256];
    int64_t *offs_heap = NULL;
    double total_pairs = 0.0;
    if (!bias) {
        return rt_op_err(errcode, errbuf, errsz, "BAD_ARG", "HSTU_ATTN dense bias code requires a bias slot");
    }
    if (!dO) {
        return rt_op_err(errcode, errbuf, errsz, "BAD_ARG", "null HSTU_ATTN_BWD dO slot");
    }
    if (!rt_hstu_validate(st, dO, Q, K, V, offs, bias,
                          B, total_L, H, D, max_S, bias_H, scale, norm_mode, causal,
                          &n_qkv, &bias_numel, offs_stack, &offs_heap, &total_pairs,
                          errcode, errbuf, errsz)) {
        return false;
    }
    int64_t Bb = 1, Hb = 1;
    (void)hstu_dense_bias_decode(bias_H, B, H, &Bb, &Hb);
    int64_t three_qkv = 0, total_out = 0;
    if (__builtin_mul_overflow(n_qkv, (int64_t)3, &three_qkv) ||
        __builtin_add_overflow(three_qkv, bias_numel, &total_out)) {
        free(offs_heap);
        return rt_op_err(errcode, errbuf, errsz, "BAD_ARG", "HSTU_ATTN_BWD output size overflow");
    }
    const int64_t *off_arr = offs_heap ? offs_heap : offs_stack;
    /* Only sequences with L_b > 0 do any work, so the pair loop runs over live pairs p = (live_b[p / H],
     * p % H): n_live <= total_L, hence n_pairs = n_live * H <= total_L * H <= n_qkv, a validated slot
     * size. B * H itself may be astronomically large (e.g. B = 2^28, H = 2^33 with one row) and is never
     * formed, iterated or used to size an allocation; all allocation sizes below are overflow-checked
     * and the (bounded) output slot is allocated before any O(n_pairs) work. */
    int64_t n_live = 0, n_pairs = 0;
    for (int64_t b = 0; b < B; ++b) {
        if (off_arr[b + 1] > off_arr[b]) n_live++;
    }
    if (__builtin_mul_overflow(n_live, H, &n_pairs) || n_pairs > n_qkv) {
        free(offs_heap);
        return rt_op_err(errcode, errbuf, errsz, "BAD_ARG", "HSTU_ATTN_BWD dense pair count overflow");
    }
    int oslot = rt_alloc_slot_ex(st, DT_F32, total_out, false, out_h, errbuf, errsz);
    if (oslot < 0) {
        free(offs_heap);
        return rt_op_err(errcode, NULL, 0, "ALLOC_FAIL", "");
    }
    float *outp = (float *)st->slots[oslot].host_ptr;
    if (total_out > 0) memset(outp, 0, (size_t)total_out * sizeof(float));
    if (n_pairs == 0) {
        free(offs_heap);
        return true;
    }
    /* Scratch is needed only when several (b, h) pairs share one bias slice (Bb < B or Hb < H). All
     * heads of one sequence have the same compact region length rl(L_b) (at most max_S^2, since
     * L_b <= max_S was validated and max_S^2 did not overflow), so the scratch layout is stored per live
     * sequence: seq_off[li] = sum over earlier live sequences of H * rl, overflow-checked (O(total_L)
     * memory, never O(B * H)). */
    bool need_scratch = (Bb != B || Hb != H);
    int64_t *live_b = NULL;
    int64_t *seq_off = NULL;
    float *scratch = NULL;
    const int64_t budget = hstu_dense_scratch_budget();
    const char *fail_code = NULL;
    const char *fail_msg = NULL;
    size_t lbytes = 0, obytes = 0;
    if (__builtin_mul_overflow((size_t)n_live, sizeof(int64_t), &lbytes) ||
        __builtin_mul_overflow((size_t)n_live + 1u, sizeof(int64_t), &obytes)) {
        fail_code = "BAD_ARG";
        fail_msg = "HSTU_ATTN_BWD dense scratch overflow";
    } else if (!(live_b = (int64_t *)malloc(lbytes)) ||
               (need_scratch && !(seq_off = (int64_t *)malloc(obytes)))) {
        fail_code = "ERR_OOM";
        fail_msg = "OOM allocating HSTU dense d_bias bookkeeping";
    }
    if (!fail_code) {
        int64_t li = 0;
        for (int64_t b = 0; b < B; ++b) {
            if (off_arr[b + 1] > off_arr[b]) live_b[li++] = b;
        }
    }
    if (!fail_code && need_scratch) {
        int64_t max_rl = 0;
        seq_off[0] = 0;
        for (int64_t li = 0; li < n_live; ++li) {
            int64_t b = live_b[li];
            int64_t rl = hstu_dense_region_len(off_arr[b + 1] - off_arr[b], causal != 0);
            int64_t hrl = 0;
            if (__builtin_mul_overflow(rl, H, &hrl) || __builtin_add_overflow(seq_off[li], hrl, &seq_off[li + 1])) {
                fail_code = "BAD_ARG";
                fail_msg = "HSTU_ATTN_BWD dense scratch overflow";
                break;
            }
            if (rl > max_rl) max_rl = rl;
        }
        /* Every wave below totals <= budget floats unless it is a single region larger than budget, and
         * never exceeds the grand total, so this bounds every wave (scratch is malloc'ed, not touched). */
        int64_t max_wave = (budget > max_rl) ? budget : max_rl;
        if (!fail_code && seq_off[n_live] < max_wave) max_wave = seq_off[n_live];
        size_t sbytes = 0;
        if (!fail_code && max_wave > 0) {
            if (__builtin_mul_overflow((size_t)max_wave, sizeof(float), &sbytes)) {
                fail_code = "BAD_ARG";
                fail_msg = "HSTU_ATTN_BWD dense scratch overflow";
            } else if (!(scratch = (float *)malloc(sbytes))) {
                fail_code = "ERR_OOM";
                fail_msg = "OOM allocating HSTU dense d_bias scratch";
            }
        }
        if (!fail_code && max_wave == 0) need_scratch = false;
    }
    if (fail_code) {
        free(scratch);
        free(seq_off);
        free(live_b);
        free(offs_heap);
        rt_free_slot_idx(st, oslot);
        *out_h = 0;
        return rt_op_err(errcode, errbuf, errsz, fail_code, fail_msg);
    }

    RtHstuDenseBwdCtx ctx;
    ctx.dO = (const float *)dO->host_ptr;
    ctx.Q = (const float *)Q->host_ptr;
    ctx.K = (const float *)K->host_ptr;
    ctx.V = (const float *)V->host_ptr;
    ctx.bias = (const float *)bias->host_ptr;
    ctx.dQ = outp;
    ctx.dK = outp + n_qkv;
    ctx.dV = outp + 2 * n_qkv;
    ctx.dbias = outp + 3 * n_qkv;
    ctx.scratch = need_scratch ? scratch : NULL;
    ctx.seq_off = seq_off;
    ctx.live_b = live_b;
    ctx.n_live = n_live;
    ctx.offs_i64 = off_arr;
    ctx.H = H; ctx.D = D; ctx.max_S = max_S; ctx.Bb = Bb; ctx.Hb = Hb;
    ctx.scale = (float)scale; ctx.norm_mode = (int)norm_mode; ctx.causal = (causal != 0);

    double est_flops = 10.0 * total_pairs * (double)H * (double)D;
    bool par = (est_flops >= 131072.0 && n_pairs > 1);
    int64_t w0 = 0;
    while (w0 < n_pairs) {
        /* Same greedy wave split as the sizing above (depends only on shape and offsets). */
        int64_t w1 = n_pairs;
        if (need_scratch) {
            int64_t base = hstu_dense_pair_off(&ctx, w0);
            w1 = w0 + 1;
            while (w1 < n_pairs && hstu_dense_pair_off(&ctx, w1 + 1) - base <= budget) ++w1;
        }
        ctx.bh_begin = w0;
        ctx.bh_end = w1;
        atomic_init(&ctx.next, 0);
        int64_t nbh = w1 - w0;
        int max_t = par ? ((nbh < RT_POOL_MAX_THREADS) ? (int)nbh : RT_POOL_MAX_THREADS) : 1;
        rt_pool_run(&st->pool, max_t, rt_hstu_dense_bwd_worker, &ctx);
        if (need_scratch) {
            atomic_store_explicit(&ctx.next, 0, memory_order_relaxed);
            int64_t red_work = hstu_dense_pair_off(&ctx, w1) - hstu_dense_pair_off(&ctx, w0);
            int max_r = (par && red_work >= 65536)
                ? ((max_S < RT_POOL_MAX_THREADS) ? (int)max_S : RT_POOL_MAX_THREADS)
                : 1;
            rt_pool_run(&st->pool, max_r, rt_hstu_dense_reduce_worker, &ctx);
        }
        w0 = w1;
    }
    free(seq_off);
    free(scratch);
    free(live_b);
    free(offs_heap);
    return true;
}
/* CR1-W7 end */

/* 21. Fused Tiled Jagged Flash-HSTU Forward */
static bool rt_op_hstu_attn_fwd(RtState *st,
                                const RtSlot *Q, const RtSlot *K, const RtSlot *V,
                                const RtSlot *offs, const RtSlot *rel_bias,
                                int64_t B, int64_t total_L, int64_t H, int64_t D,
                                int64_t max_S, int64_t bias_H,
                                double scale, int64_t norm_mode, int64_t causal,
                                uint64_t *out_h, char *errcode, char *errbuf, size_t errsz) {
    /* CR1-W7 begin */
    if (bias_H < 0) {
        return rt_op_hstu_attn_fwd_dense(st, Q, K, V, offs, rel_bias, B, total_L, H, D, max_S, bias_H,
                                         scale, norm_mode, causal, out_h, errcode, errbuf, errsz);
    }
    /* CR1-W7 end */
    int64_t n_qkv = 0, bias_numel = 0;
    int64_t offs_stack[256];
    int64_t *offs_heap = NULL;
    double total_pairs = 0.0;
    if (!rt_hstu_validate(st, NULL, Q, K, V, offs, rel_bias,
                          B, total_L, H, D, max_S, bias_H, scale, norm_mode, causal,
                          &n_qkv, &bias_numel, offs_stack, &offs_heap, &total_pairs,
                          errcode, errbuf, errsz)) {
        return false;
    }
    const int64_t *off_arr = offs_heap ? offs_heap : offs_stack;
/* CR1-W1 begin */
    if (Q->dtype == DT_BF16) {
        int oslot = rt_alloc_slot_ex(st, DT_BF16, n_qkv, false, out_h, errbuf, errsz);
        if (oslot < 0) {
            free(offs_heap);
            return rt_op_err(errcode, NULL, 0, "ALLOC_FAIL", "");
        }
        if (B == 0 || total_L == 0) {
            free(offs_heap);
            return true;
        }
        const uint16_t *qp = (const uint16_t *)Q->host_ptr;
        const uint16_t *kp = (const uint16_t *)K->host_ptr;
        const uint16_t *vp = (const uint16_t *)V->host_ptr;
        const float *bp = rel_bias ? (const float *)rel_bias->host_ptr : NULL;
        uint16_t *op = (uint16_t *)st->slots[oslot].host_ptr;
        float fscale = (float)scale;

        double est_flops = 4.0 * total_pairs * (double)H * (double)D;
        int64_t n_tasks = 0;
        for (int64_t b = 0; b < B; ++b) {
            int64_t L_b = off_arr[b + 1] - off_arr[b];
            if (L_b > 0) n_tasks += ((L_b + HSTU_BR - 1) / HSTU_BR) * H;
        }
        if (est_flops >= 131072.0 && n_tasks > 1) {
            RtHstuFwdTask stack_tasks[256];
            RtHstuFwdTask *tasks = stack_tasks;
            RtHstuFwdTask *tasks_heap = NULL;
            if (n_tasks > 256) {
                size_t bytes;
                if (!__builtin_mul_overflow((uint64_t)n_tasks, sizeof(*tasks), &bytes))
                    tasks_heap = (RtHstuFwdTask *)malloc(bytes);
                tasks = tasks_heap;
            }
            if (tasks) {
                int64_t ti = 0;
                for (int64_t b = 0; b < B; ++b) {
                    int64_t L_b = off_arr[b + 1] - off_arr[b];
                    for (int64_t h = 0; h < H; ++h) {
                        for (int64_t q0 = 0; q0 < L_b; q0 += HSTU_BR) {
                            tasks[ti].b = b;
                            tasks[ti].h = h;
                            tasks[ti].q0 = q0;
                            ti++;
                        }
                    }
                }
                RtHstuFwdBf16PoolCtx ctx;
                ctx.Q = qp; ctx.K = kp; ctx.V = vp; ctx.rel_bias = bp; ctx.O = op;
                ctx.offs_i64 = off_arr; ctx.tasks = tasks; ctx.n_tasks = n_tasks;
                ctx.H = H; ctx.D = D; ctx.max_S = max_S; ctx.bias_H = bias_H;
                ctx.scale = fscale; ctx.norm_mode = (int)norm_mode; ctx.causal = (causal != 0);
                atomic_init(&ctx.next_idx, 0);
                atomic_init(&ctx.oom, false);
                int max_t = (n_tasks < RT_POOL_MAX_THREADS) ? (int)n_tasks : RT_POOL_MAX_THREADS;
                rt_pool_run(&st->pool, max_t, rt_hstu_fwd_bf16_pool_worker, &ctx);
                free(tasks_heap);
                free(offs_heap);
                if (atomic_load_explicit(&ctx.oom, memory_order_relaxed)) {
                    rt_free_slot_idx(st, oslot);
                    *out_h = 0;
                    return rt_op_err(errcode, errbuf, errsz, "ERR_OOM", "OOM in BF16 HSTU_ATTN_FWD");
                }
                return true;
            }
        }
        for (int64_t b = 0; b < B; ++b) {
            int64_t s0 = off_arr[b];
            int64_t L_b = off_arr[b + 1] - s0;
            if (L_b <= 0) continue;
            float nscale = hstu_norm_scale(L_b, max_S, (int)norm_mode);
            for (int64_t h = 0; h < H; ++h) {
                for (int64_t q0 = 0; q0 < L_b; q0 += HSTU_BR) {
                    if (!hstu_fwd_qtile_bf16(qp, kp, vp, bp, op,
                                             s0, L_b, H, D, h, max_S, bias_H,
                                             fscale, nscale, causal != 0, q0)) {
                        rt_free_slot_idx(st, oslot);
                        *out_h = 0;
                        free(offs_heap);
                        return rt_op_err(errcode, errbuf, errsz, "ERR_OOM", "OOM in BF16 HSTU_ATTN_FWD");
                    }
                }
            }
        }
        free(offs_heap);
        return true;
    }
/* CR1-W1 end */
    int oslot = rt_alloc_slot_ex(st, DT_F32, n_qkv, false, out_h, errbuf, errsz);
    if (oslot < 0) {
        free(offs_heap);
        return rt_op_err(errcode, NULL, 0, "ALLOC_FAIL", "");
    }
    if (B == 0 || total_L == 0) {
        free(offs_heap);
        return true;
    }

    const float *qp = (const float *)Q->host_ptr;
    const float *kp = (const float *)K->host_ptr;
    const float *vp = (const float *)V->host_ptr;
    const float *bp = rel_bias ? (const float *)rel_bias->host_ptr : NULL;
    float *op = (float *)st->slots[oslot].host_ptr;
    float fscale = (float)scale;

    double est_flops = 4.0 * total_pairs * (double)H * (double)D;
    int64_t n_tasks = 0;
    for (int64_t b = 0; b < B; ++b) {
        int64_t L_b = off_arr[b + 1] - off_arr[b];
        if (L_b > 0) n_tasks += (((L_b - 1) / HSTU_BR) + 1) * H;
    }

    if (est_flops >= 131072.0 && n_tasks > 1) {
        RtHstuFwdTask stack_tasks[256];
        RtHstuFwdTask *tasks = stack_tasks;
        RtHstuFwdTask *tasks_heap = NULL;
        if (n_tasks > 256) {
            if ((uint64_t)n_tasks <= SIZE_MAX / sizeof(RtHstuFwdTask)) {
                tasks_heap = (RtHstuFwdTask *)malloc((size_t)n_tasks * sizeof(RtHstuFwdTask));
            }
            tasks = tasks_heap;
        }
        if (tasks) {
            int64_t ti = 0;
            for (int64_t b = 0; b < B; ++b) {
                int64_t L_b = off_arr[b + 1] - off_arr[b];
                for (int64_t h = 0; h < H; ++h) {
                    for (int64_t q0 = 0; q0 < L_b; q0 += HSTU_BR) {
                        tasks[ti].b = b;
                        tasks[ti].h = h;
                        tasks[ti].q0 = q0;
                        ti++;
                    }
                }
            }
            RtHstuFwdPoolCtx ctx;
            ctx.Q = qp; ctx.K = kp; ctx.V = vp; ctx.rel_bias = bp; ctx.O = op;
            ctx.offs_i64 = off_arr; ctx.tasks = tasks; ctx.n_tasks = n_tasks;
            ctx.H = H; ctx.D = D; ctx.max_S = max_S; ctx.bias_H = bias_H;
            ctx.scale = fscale; ctx.norm_mode = (int)norm_mode; ctx.causal = (causal != 0);
            atomic_init(&ctx.next_idx, 0);
            int max_t = (n_tasks < RT_POOL_MAX_THREADS) ? (int)n_tasks : RT_POOL_MAX_THREADS;
            rt_pool_run(&st->pool, max_t, rt_hstu_fwd_pool_worker, &ctx);
            free(tasks_heap);
            free(offs_heap);
            return true;
        }
    }

    for (int64_t b = 0; b < B; ++b) {
        int64_t s0 = off_arr[b];
        int64_t L_b = off_arr[b + 1] - s0;
        if (L_b <= 0) continue;
        float nscale = hstu_norm_scale(L_b, max_S, (int)norm_mode);
        for (int64_t h = 0; h < H; ++h) {
            for (int64_t q0 = 0; q0 < L_b; q0 += HSTU_BR) {
                hstu_fwd_qtile(qp, kp, vp, bp, op,
                               s0, L_b, H, D, h, max_S, bias_H,
                               fscale, nscale, causal != 0, q0);
            }
        }
    }
    free(offs_heap);
    return true;
}

/* 22. Fused Tiled Jagged Flash-HSTU Backward (packed [dQ | dK | dV | d_rel_bias]) */
static bool rt_op_hstu_attn_bwd(RtState *st,
                                const RtSlot *dO,
                                const RtSlot *Q, const RtSlot *K, const RtSlot *V,
                                const RtSlot *offs, const RtSlot *rel_bias,
                                int64_t B, int64_t total_L, int64_t H, int64_t D,
                                int64_t max_S, int64_t bias_H,
                                double scale, int64_t norm_mode, int64_t causal,
                                uint64_t *out_h, char *errcode, char *errbuf, size_t errsz) {
    /* CR1-W7 begin */
    if (bias_H < 0) {
        return rt_op_hstu_attn_bwd_dense(st, dO, Q, K, V, offs, rel_bias, B, total_L, H, D, max_S, bias_H,
                                         scale, norm_mode, causal, out_h, errcode, errbuf, errsz);
    }
    /* CR1-W7 end */
    int64_t n_qkv = 0, bias_numel = 0;
    int64_t offs_stack[256];
    int64_t *offs_heap = NULL;
    double total_pairs = 0.0;
    if (!dO) {
        /* rt_hstu_validate treats a NULL dO as the forward signature; the backward reads it. */
        return rt_op_err(errcode, errbuf, errsz, "BAD_ARG", "null HSTU_ATTN_BWD dO slot");
    }
    if (!rt_hstu_validate(st, dO, Q, K, V, offs, rel_bias,
                          B, total_L, H, D, max_S, bias_H, scale, norm_mode, causal,
                          &n_qkv, &bias_numel, offs_stack, &offs_heap, &total_pairs,
                          errcode, errbuf, errsz)) {
        return false;
    }
    int64_t three_qkv = 0, total_out = 0;
    if (__builtin_mul_overflow(n_qkv, (int64_t)3, &three_qkv) ||
        __builtin_add_overflow(three_qkv, bias_numel, &total_out)) {
        free(offs_heap);
        return rt_op_err(errcode, errbuf, errsz, "BAD_ARG", "HSTU_ATTN_BWD output size overflow");
    }
    const int64_t *off_arr = offs_heap ? offs_heap : offs_stack;
    int oslot = rt_alloc_slot_ex(st, DT_F32, total_out, false, out_h, errbuf, errsz);
    if (oslot < 0) {
        free(offs_heap);
        return rt_op_err(errcode, NULL, 0, "ALLOC_FAIL", "");
    }
    float *outp = (float *)st->slots[oslot].host_ptr;
    if (total_out > 0) memset(outp, 0, (size_t)total_out * sizeof(float));
    if (B == 0 || total_L == 0) {
        free(offs_heap);
        return true;
    }

/* CR1-W1 begin */
    const void *dop = dO->host_ptr;
    const void *qp  = Q->host_ptr;
    const void *kp  = K->host_ptr;
    const void *vp  = V->host_ptr;
    bool bf16 = Q->dtype == DT_BF16;
/* CR1-W1 end */
    const float *bp  = rel_bias ? (const float *)rel_bias->host_ptr : NULL;
    float *dQ = outp;
    float *dK = outp + n_qkv;
    float *dV = outp + 2 * n_qkv;
    float *d_rel_bias = rel_bias ? (outp + 3 * n_qkv) : NULL;
    float fscale = (float)scale;

/* CR1-W1 begin */
    /* Keep flattened pool indices in range, including the final out-of-work claims. */
    int64_t total_bh;
    bool pool_indices_ok = !__builtin_mul_overflow(B, H, &total_bh) &&
                           total_bh <= INT64_MAX - RT_POOL_MAX_THREADS;
/* CR1-W1 end */
    double est_flops = 10.0 * total_pairs * (double)H * (double)D;
/* CR1-W1 begin */
    if (est_flops >= 131072.0 && pool_indices_ok && total_bh > 1) {
/* CR1-W1 end */
        bool shared_bias = d_rel_bias && bias_numel > 0;
        int64_t n_chunks = (total_bh < HSTU_BWD_BIAS_CHUNKS) ? total_bh : HSTU_BWD_BIAS_CHUNKS;
        int64_t n_units = shared_bias ? n_chunks : total_bh;
        int max_t = (n_units < RT_POOL_MAX_THREADS) ? (int)n_units : RT_POOL_MAX_THREADS;
        float *chunk_dbias = NULL;
        bool can_par = true;
        if (shared_bias) {
/* CR1-W1 begin */
            size_t count;
            if (!__builtin_mul_overflow(n_chunks, bias_numel, &count)) {
                chunk_dbias = (float *)calloc(count, sizeof(float));
            }
/* CR1-W1 end */
            if (!chunk_dbias) can_par = false;
        }
        if (can_par) {
            RtHstuBwdPoolCtx ctx;
            ctx.dO = dop; ctx.Q = qp; ctx.K = kp; ctx.V = vp; ctx.rel_bias = bp;
/* CR1-W1 begin */
            ctx.bf16 = bf16;
/* CR1-W1 end */
            ctx.dQ = dQ; ctx.dK = dK; ctx.dV = dV;
            ctx.chunk_dbias = chunk_dbias; ctx.bias_numel = bias_numel; ctx.n_chunks = n_chunks;
            ctx.offs_i64 = off_arr; ctx.B = B; ctx.H = H; ctx.D = D;
            ctx.max_S = max_S; ctx.bias_H = bias_H;
            ctx.scale = fscale; ctx.norm_mode = (int)norm_mode; ctx.causal = (causal != 0);
            atomic_init(&ctx.next_bh, 0);
            rt_pool_run(&st->pool, max_t, rt_hstu_bwd_pool_worker, &ctx);
            if (chunk_dbias) {
                for (int64_t ch = 0; ch < n_chunks; ++ch) {
                    const float *src = chunk_dbias + ch * bias_numel;
                    for (int64_t i = 0; i < bias_numel; ++i) d_rel_bias[i] += src[i];
                }
                free(chunk_dbias);
            }
            free(offs_heap);
            return true;
        }
    }

    for (int64_t b = 0; b < B; ++b) {
        int64_t s0 = off_arr[b];
        int64_t L_b = off_arr[b + 1] - s0;
        if (L_b <= 0) continue;
        float nscale = hstu_norm_scale(L_b, max_S, (int)norm_mode);
        for (int64_t h = 0; h < H; ++h) {
/* CR1-W1 begin */
            if (bf16) {
                hstu_bwd_bh_bf16(dop, qp, kp, vp, bp,
                                 dQ, dK, dV, d_rel_bias,
                                 s0, L_b, H, D, h, max_S, bias_H,
                                 fscale, nscale, causal != 0);
                continue;
            }
/* CR1-W1 end */
            hstu_bwd_bh(dop, qp, kp, vp, bp,
                        dQ, dK, dV, d_rel_bias,
                        s0, L_b, H, D, h, max_S, bias_H,
                        fscale, nscale, causal != 0);
        }
    }
    free(offs_heap);
    return true;
}

#endif /* ALIEN_ML_RT_HSTU_OPS_H */
