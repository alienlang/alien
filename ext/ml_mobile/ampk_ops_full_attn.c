/* Shared AMPK encoder kernels and full-mode F32 attention (docs/ALIEN-ML-MOBILE-DESIGN.md, Sections 5.6, 9.3, 9.4): op 20 mode 1
 * (Whisper/vision encoders) and SigLIP POOL probe. Shared by speech, vision and full profiles so text links
 * 0 bytes of it. 100% freestanding C11, bit-exact across all CPU tiers and thread counts. */
#include "ampk_math.h"
#include "ampk_rt_internal.h"

#define FA_META(m, k) ampk_meta32(&(m)->pi, (k))
#if defined(__aarch64__)
#define FA_MC 6u
#else
#define FA_MC 4u
#endif

typedef struct {
    const ampk_model *m; const float *q_fixed; const uint8_t *q_base, *k_base, *v_base; uint8_t *o_base;
    uint32_t q_stride, k_stride, v_stride, o_stride, rows, t_src; float scale;
} full_attn_ctx;

/* Resolve validated buffer view once into base pointer and row stride. */
AMPK_COLD_OP static uint8_t *fa_view_base(const ampk_model *m, uint32_t vid, uint32_t *out_stride) {
    const uint8_t *v = ampk_plan_view(m, vid); *out_stride = ampk_le32(v + AMPK_V_STRIDE);
    const uint8_t *b = m->memplan_sec + AMPK_MEMPLAN_HEADER + 32ull * ampk_le32(v + AMPK_V_TARGET);
    return m->r2_static + ampk_le64(b + AMPK_B_OFFSET) + ampk_le64(v + AMPK_V_OFFSET);
}

/* Vectorized 0-ULP P*V accumulation for F32 value row: ot[d] += ej * vp[d] (zero FMA). */
static inline void attn_acc_v_f32(float *ot, const float *vp, float ej, uint32_t hd) {
    uint32_t d = 0u;
#if defined(AMPK_HAVE_V4)
    for (ampk_v4f vej = ampk_v4f_splat(ej); d + 4u <= hd; d += 4u) ampk_v4f_st(ot + d, ampk_v4f_add(ampk_v4f_ld(ot + d), ampk_v4f_mul(vej, ampk_v4f_ld(vp + d))));
#endif
    for (; d < hd; d++) ot[d] = ot[d] + ej * vp[d];
}

/* Vectorized 0-ULP final attention normalization dst[d] /= lval with scalar fallback on non-finite. */
AMPK_COLD_OP static int full_attn_norm_row(float *dst, float lval, uint32_t hd) {
    uint32_t d = 0u;
#if defined(AMPK_HAVE_V4)
    for (ampk_v4f vl = ampk_v4f_splat(lval); d + 4u <= hd; d += 4u) {
        ampk_v4f ov = ampk_v4f_div(ampk_v4f_ld(dst + d), vl); if (__builtin_expect(ampk_v4u_any(ampk_v4f_nonfinite(ov)), 0)) break; ampk_v4f_st(dst + d, ov);
    }
#endif
    for (; d < hd; d++) { float ov = dst[d] / lval; if (!ampk_is_finite(ov)) return AMPK_ERR_NONFINITE; dst[d] = ov; }
    return AMPK_OK;
}

#if defined(__aarch64__) || defined(__wasm_simd128__)
#if defined(__wasm_simd128__)
AMPK_COLD_OP static void fa_store8(float *dst, ampk_v4f c0, ampk_v4f c1, float a, float b, int is_first) { ampk_v4f_store8_rescale(dst, c0, c1, a, b, is_first); }
#else
#define fa_store8 ampk_v4f_store8_rescale
#endif

/* Two-half 8-wide 2-key x FA_MC-query F32 Q*K^T tile (zero spills, Section 5.5 order, hd >= 8 && (hd & 7) == 0). */
__attribute__((noinline)) static int full_attn_qk_2xmc(const full_attn_ctx *c, const uint8_t *k_head, const float *const q_ptrs[FA_MC],
                             uint32_t hd, uint32_t t0, uint32_t tlen, float sc[FA_MC][64], float m_t[FA_MC]) {
    size_t k_stride = c->k_stride; ampk_v4f vscale = ampk_v4f_splat(c->scale); ampk_v4u sgn_m = ampk_v4u_splat(0x80000000u);
    for (uint32_t j = 0u; j + 2u <= tlen; j += 2u) {
        const uint8_t *kb = k_head + (size_t)(t0 + j) * k_stride;
#if defined(__aarch64__)
        if (t0 + j + 5u < c->t_src) { __builtin_prefetch(kb + 4u * k_stride, 0, 0); __builtin_prefetch(kb + 5u * k_stride, 0, 0); }
#endif
        const float *k0 = (const float *)(const void *)kb, *k1 = (const float *)(const void *)(kb + k_stride);
        ampk_v4f s0 = ampk_v4f_splat(0.0f), s1 = s0;
#if defined(__aarch64__)
        ampk_v4f s01_hi = s0;
#endif
        AMPK_NO_UNROLL for (uint32_t half = 0u; half < 2u; half++) {
            ampk_v4f z = ampk_v4f_splat(0.0f), c0[FA_MC], c1[FA_MC];
            for (uint32_t r = 0u; r < FA_MC; r++) { c0[r] = z; c1[r] = z; }
            uint32_t e = half * 4u;
            AMPK_NO_UNROLL do { ampk_v4f vk0 = ampk_v4f_ld(k0 + e), vk1 = ampk_v4f_ld(k1 + e);
                for (uint32_t r = 0u; r < FA_MC; r++) { ampk_v4f qv = ampk_v4f_ld(q_ptrs[r] + e); c0[r] = ampk_v4f_add(c0[r], ampk_v4f_mul(vk0, qv)); c1[r] = ampk_v4f_add(c1[r], ampk_v4f_mul(vk1, qv)); }
            } while ((e += 8u) < hd);
            ampk_v4f r0 = ampk_v4f_reduce4x4(c0[0], c0[1], c0[2], c0[3]), r1 = ampk_v4f_reduce4x4(c1[0], c1[1], c1[2], c1[3]);
            s0 = (half == 0u) ? r0 : ampk_v4f_add(s0, r0); s1 = (half == 0u) ? r1 : ampk_v4f_add(s1, r1);
#if defined(__aarch64__)
            ampk_v4f r2 = ampk_v4f_reduce4x4(c0[4], c0[5], c1[4], c1[5]); s01_hi = (half == 0u) ? r2 : ampk_v4f_add(s01_hi, r2);
#endif
        }
        s0 = ampk_v4f_mul(s0, vscale); s1 = ampk_v4f_mul(s1, vscale);
        ampk_v4u bad = ampk_v4u_or(ampk_v4f_nonfinite(s0), ampk_v4f_nonfinite(s1));
#if defined(__aarch64__)
        s01_hi = ampk_v4f_mul(s01_hi, vscale); bad = ampk_v4u_or(bad, ampk_v4f_nonfinite(s01_hi));
#endif
        if (__builtin_expect(ampk_v4u_any(bad), 0)) return AMPK_ERR_NONFINITE;
        ampk_v4f bm = ampk_v4f_fmax_finite(s0, s1, sgn_m);
        ampk_v4f_st(m_t, (j == 0u) ? bm : ampk_v4f_fmax_finite(ampk_v4f_ld(m_t), bm, sgn_m));
#if defined(__aarch64__)
        float32x4_t bm_hi = ampk_v4f_fmax_finite(s01_hi, vextq_f32(s01_hi, s01_hi, 2), sgn_m); float32x2_t mh = vld1_f32(m_t + 4u);
        vst1_f32(m_t + 4u, vget_low_f32((j == 0u) ? bm_hi : ampk_v4f_fmax_finite(vcombine_f32(mh, mh), bm_hi, sgn_m)));
        float32x4_t t0v = vtrn1q_f32(s0, s1), t1v = vtrn2q_f32(s0, s1);
        vst1_f32(sc[0] + j, vget_low_f32(t0v)); vst1_f32(sc[2] + j, vget_high_f32(t0v)); vst1_f32(sc[1] + j, vget_low_f32(t1v)); vst1_f32(sc[3] + j, vget_high_f32(t1v));
        vst1_f32(sc[4] + j, vuzp1_f32(vget_low_f32(s01_hi), vget_high_f32(s01_hi))); vst1_f32(sc[5] + j, vuzp2_f32(vget_low_f32(s01_hi), vget_high_f32(s01_hi)));
#else
        v128_t t0v = wasm_i32x4_shuffle(s0, s1, 0, 4, 1, 5), t1v = wasm_i32x4_shuffle(s0, s1, 2, 6, 3, 7);
        wasm_v128_store64_lane(sc[0] + j, t0v, 0); wasm_v128_store64_lane(sc[1] + j, t0v, 1); wasm_v128_store64_lane(sc[2] + j, t1v, 0); wasm_v128_store64_lane(sc[3] + j, t1v, 1);
#endif
    }
    return AMPK_OK;
}

/* Register-resident FA_MC-query x 8-dim outer-d P*V + fused online-softmax rescale into o_ptrs (0-ULP). */
__attribute__((noinline)) static void full_attn_pv_mc(const uint8_t *v_t0, size_t v_stride, const float sc[FA_MC][64],
                            uint32_t tlen, uint32_t hd, float *const o_ptrs[FA_MC], const float a_sc[FA_MC], const float b_sc[FA_MC], int is_first) {
    float sc_t[64][FA_MC]; uint32_t jt = 0u;
#if defined(__aarch64__)
    for (; jt + 4u <= tlen; jt += 4u) {
        float32x4_t r[6], t[6]; for (int k = 0; k < 6; k++) r[k] = vld1q_f32(sc[k] + jt);
        for (int k = 0; k < 3; k++) { t[2 * k] = vtrn1q_f32(r[2 * k], r[2 * k + 1]); t[2 * k + 1] = vtrn2q_f32(r[2 * k], r[2 * k + 1]); }
        vst1q_f32(sc_t[jt + 0u], vcombine_f32(vget_low_f32(t[0]), vget_low_f32(t[2])));   vst1_f32(sc_t[jt + 0u] + 4u, vget_low_f32(t[4]));
        vst1q_f32(sc_t[jt + 1u], vcombine_f32(vget_low_f32(t[1]), vget_low_f32(t[3])));   vst1_f32(sc_t[jt + 1u] + 4u, vget_low_f32(t[5]));
        vst1q_f32(sc_t[jt + 2u], vcombine_f32(vget_high_f32(t[0]), vget_high_f32(t[2]))); vst1_f32(sc_t[jt + 2u] + 4u, vget_high_f32(t[4]));
        vst1q_f32(sc_t[jt + 3u], vcombine_f32(vget_high_f32(t[1]), vget_high_f32(t[3]))); vst1_f32(sc_t[jt + 3u] + 4u, vget_high_f32(t[5]));
    }
#endif
    AMPK_NO_UNROLL_VEC for (; jt < tlen; jt++) { AMPK_NO_UNROLL_VEC for (uint32_t rk = 0u; rk < FA_MC; rk++) sc_t[jt][rk] = sc[rk][jt]; }
    uint32_t d = 0u;
    for (; d + 8u <= hd; d += 8u) {
        const uint8_t *vd = v_t0 + (size_t)d * sizeof(float); ampk_v4f zf = ampk_v4f_splat(0.0f), o0[FA_MC], o1[FA_MC];
        for (uint32_t rk = 0u; rk < FA_MC; rk++) { o0[rk] = zf; o1[rk] = zf; }
        AMPK_NO_UNROLL for (uint32_t jv = 0u; jv < tlen; jv++) {
#if defined(__aarch64__)
            if (jv + 4u < tlen) __builtin_prefetch(vd + (size_t)(jv + 4u) * v_stride, 0, 0);
#endif
            const float *vp = (const float *)(const void *)(vd + (size_t)jv * v_stride);
            ampk_v4f v0 = ampk_v4f_ld(vp), v1 = ampk_v4f_ld(vp + 4u), e03 = ampk_v4f_ld(sc_t[jv]);
#if defined(__aarch64__)
            float32x2_t e45 = vld1_f32(sc_t[jv] + 4u);
#define FA_PV_N(r, fn, ev, ln) do { o0[r] = vaddq_f32(o0[r], fn(v0, ev, ln)); o1[r] = vaddq_f32(o1[r], fn(v1, ev, ln)); } while (0)
            FA_PV_N(0, vmulq_laneq_f32, e03, 0); FA_PV_N(1, vmulq_laneq_f32, e03, 1); FA_PV_N(2, vmulq_laneq_f32, e03, 2);
            FA_PV_N(3, vmulq_laneq_f32, e03, 3); FA_PV_N(4, vmulq_lane_f32, e45, 0);  FA_PV_N(5, vmulq_lane_f32, e45, 1);
#undef FA_PV_N
#else
#define FA_PV_W(r) do { v128_t _e = wasm_i32x4_shuffle(e03, e03, r, r, r, r); o0[r] = ampk_v4f_add(o0[r], ampk_v4f_mul(v0, _e)); o1[r] = ampk_v4f_add(o1[r], ampk_v4f_mul(v1, _e)); } while (0)
            FA_PV_W(0); FA_PV_W(1); FA_PV_W(2); FA_PV_W(3);
#undef FA_PV_W
#endif
        }
#if defined(__aarch64__)
        for (uint32_t rk = 0u; rk < FA_MC; rk++) { if (is_first) fa_store8(o_ptrs[rk] + d, o0[rk], o1[rk], 0.0f, 0.0f, 1); else fa_store8(o_ptrs[rk] + d, o0[rk], o1[rk], a_sc[rk], b_sc[rk], 0); }
#else
        for (uint32_t rk = 0u; rk < FA_MC; rk++) fa_store8(o_ptrs[rk] + d, o0[rk], o1[rk], a_sc[rk], b_sc[rk], is_first);
#endif
    }
#if defined(__aarch64__)
    AMPK_NO_UNROLL_VEC for (; d < hd; d++) {
        const uint8_t *vd = v_t0 + (size_t)d * sizeof(float);
        AMPK_NO_UNROLL_VEC for (uint32_t rk = 0u; rk < FA_MC; rk++) {
            float acc = 0.0f; for (uint32_t jv = 0u; jv < tlen; jv++) acc = acc + sc_t[jv][rk] * (*(const float *)(const void *)(vd + (size_t)jv * v_stride));
            o_ptrs[rk][d] = is_first ? acc : (o_ptrs[rk][d] * a_sc[rk] + acc * b_sc[rk]);
        }
    }
#endif
}
#endif

/* Score mc-query x tlen KV tile into sc and row maxima m_t (0-ULP). */
#if defined(__wasm__) || defined(__aarch64__)
#define FA_QK_ATTR AMPK_COLD_OP
#else
#define FA_QK_ATTR __attribute__((noinline))
#endif
FA_QK_ATTR static int full_attn_qk_tile(const full_attn_ctx *c, const uint8_t *k_head, const float *const q_ptrs[FA_MC],
                             uint32_t mc, uint32_t hd, uint32_t t0, uint32_t tlen, float sc[FA_MC][64], float m_t[FA_MC]) {
    uint32_t j = 0u;
#if defined(__aarch64__) || defined(__wasm_simd128__)
    if (mc == FA_MC && hd >= 8u && (hd & 7u) == 0u && tlen >= 2u) { int rc = full_attn_qk_2xmc(c, k_head, q_ptrs, hd, t0, tlen, sc, m_t); if (rc != AMPK_OK) return rc; j = tlen & ~1u; }
#endif
    for (uint32_t nj; j < tlen; j += nj) {
        nj = (mc >= 2u && mc <= 4u && j + 4u <= tlen) ? 4u : 1u; float dots16[16]; const uint8_t *k0 = k_head + (uint64_t)(t0 + j) * c->k_stride;
        if (nj == 4u) { const float *kp[4]; for (uint32_t kj = 0u; kj < 4u; kj++) kp[kj] = (const float *)(const void *)(k0 + (uint64_t)kj * c->k_stride); ampk_dot_f32_4x4(kp, q_ptrs, hd, dots16); }
        else {
#if defined(__aarch64__)
            if (t0 + j + 1u < c->t_src) __builtin_prefetch(k0 + c->k_stride, 0, 0);
#endif
            const float *kp = (const float *)(const void *)k0;
            if (mc == 1u) dots16[0] = c->m->tier->dot_f32(kp, q_ptrs[0], hd); else ampk_dot_f32_mt(kp, q_ptrs, mc, hd, dots16);
        }
        AMPK_NO_UNROLL for (uint32_t kj = 0u; kj < nj; kj++) AMPK_NO_UNROLL for (uint32_t rk = 0u; rk < mc; rk++) {
            float sj = dots16[kj * 4u + rk] * c->scale; if (!ampk_is_finite(sj)) return AMPK_ERR_NONFINITE;
            sc[rk][j + kj] = sj; m_t[rk] = (j + kj == 0u) ? sj : ampk_fmax(m_t[rk], sj);
        }
    }
    return AMPK_OK;
}

/* Full-mode F32 self-attention worker (Section 5.6, 64-pos KV tiles, FA_MC-query K/V sharing). */
AMPK_COLD_OP static int full_attn_worker(void *p, uint32_t tid, uint32_t begin, uint32_t end) {
    const full_attn_ctx *c = (const full_attn_ctx *)p; const ampk_model *m = c->m;
    uint32_t heads = FA_META(m, AMPK_M_HEADS), kvh = FA_META(m, AMPK_M_KV_HEADS), hd = FA_META(m, AMPK_M_HEAD_DIM), qpk = heads / kvh;
    float sc[FA_MC][64], ot1[256];
    if (m->record_sp && m->pool && tid > 0u) m->record_sp(m->pool, tid, (uintptr_t)&ot1[0]);
    for (uint32_t item = begin; item < end; item++) {
        uint32_t r0 = (item / kvh) * FA_MC, kh = item % kvh, mc = (c->rows - r0 < FA_MC) ? (c->rows - r0) : FA_MC;
        size_t koff_b = (size_t)kh * hd * sizeof(float); const uint8_t *k_head = c->k_base + koff_b, *v_head = c->v_base + koff_b;
        for (uint32_t qi = 0u; qi < qpk; qi++) {
            size_t qoff_b = (size_t)(kh * qpk + qi) * hd * sizeof(float);
            const float *q_ptrs[FA_MC]; float *o_ptrs[FA_MC], M[FA_MC], L[FA_MC];
            for (uint32_t rk = 0u; rk < mc; rk++) {
                const uint8_t *qr = c->q_fixed ? (const uint8_t *)c->q_fixed : (c->q_base + (uint64_t)(r0 + rk) * c->q_stride);
                q_ptrs[rk] = (const float *)(const void *)(qr + qoff_b); o_ptrs[rk] = (float *)(void *)(c->o_base + (uint64_t)(r0 + rk) * c->o_stride + qoff_b);
                M[rk] = 0.0f; L[rk] = 0.0f;
            }
            for (uint32_t rk = mc; rk < FA_MC; rk++) q_ptrs[rk] = q_ptrs[0];
            for (uint32_t t0 = 0u; t0 < c->t_src; t0 += 64u) {
                uint32_t tlen = (c->t_src - t0 < 64u) ? (c->t_src - t0) : 64u;
                float m_t[FA_MC] = {0.0f}, a_sc[FA_MC], b_sc[FA_MC]; int is_first = (t0 == 0u);
                int rc = full_attn_qk_tile(c, k_head, q_ptrs, mc, hd, t0, tlen, sc, m_t); if (rc != AMPK_OK) return rc;
                for (uint32_t rk = 0u; rk < mc; rk++) {
                    ampk_expdiff_row_f32(sc[rk], m_t[rk], tlen); float lt = ampk_sum_f32(sc[rk], tlen);
                    if (is_first) { M[rk] = m_t[rk]; L[rk] = lt; a_sc[rk] = 0.0f; b_sc[rk] = 1.0f; }
                    else { float mn = ampk_fmax(M[rk], m_t[rk]), ab[2] = {M[rk], m_t[rk]}; ampk_expdiff_row_f32(ab, mn, 2u);
                           a_sc[rk] = ab[0]; b_sc[rk] = ab[1]; L[rk] = L[rk] * ab[0] + lt * ab[1]; M[rk] = mn; }
                }
                const uint8_t *v_t0 = v_head + (uint64_t)t0 * c->v_stride;
#if defined(__aarch64__)
                if (mc == FA_MC) { full_attn_pv_mc(v_t0, c->v_stride, sc, tlen, hd, o_ptrs, a_sc, b_sc, is_first); continue; }
#elif defined(__wasm_simd128__)
                if (mc == FA_MC && (hd & 7u) == 0u) { full_attn_pv_mc(v_t0, c->v_stride, sc, tlen, hd, o_ptrs, a_sc, b_sc, is_first); continue; }
#endif
                for (uint32_t rk = 0u; rk < mc; rk++) {
                    float *dst = is_first ? o_ptrs[rk] : ot1; AMPK_MEMSET(dst, 0, (size_t)hd * sizeof(float));
                    for (uint32_t jv = 0u; jv < tlen; jv++) attn_acc_v_f32(dst, (const float *)(const void *)(v_t0 + (uint64_t)jv * c->v_stride), sc[rk][jv], hd);
                    if (!is_first) ampk_attn_rescale_f32(o_ptrs[rk], ot1, a_sc[rk], b_sc[rk], hd);
                }
            }
            for (uint32_t rk = 0u; rk < mc; rk++) { int rc = full_attn_norm_row(o_ptrs[rk], L[rk], hd); if (rc != AMPK_OK) return rc; }
        }
    }
    return AMPK_OK;
}

/* Full-mode F32 attention of `rows` query rows (or fixed query q_fixed) over T_src K/V views. */
AMPK_COLD_OP int ampk_full_attn(const ampk_model *m, uint32_t v_q, const float *q_fixed, uint32_t v_k, uint32_t v_v,
                                uint32_t v_out, uint32_t rows, float scale) {
    full_attn_ctx c = {m, q_fixed, NULL, NULL, NULL, NULL, 0u, 0u, 0u, 0u, rows, FA_META(m, AMPK_M_T_SRC), scale};
    c.q_base = q_fixed ? NULL : fa_view_base(m, v_q, &c.q_stride); c.k_base = fa_view_base(m, v_k, &c.k_stride);
    c.v_base = fa_view_base(m, v_v, &c.v_stride); c.o_base = fa_view_base(m, v_out, &c.o_stride);
    return ampk_run_par(m, ((rows + FA_MC - 1u) / FA_MC) * FA_META(m, AMPK_M_KV_HEADS), full_attn_worker, &c);
}

/* Shared 4x4 weight-reusing F32 GEMM tile used by MEL_LOG, CONV1D, and PATCH_EMBED (0-ULP bit-exact). */
AMPK_INTERNAL AMPK_COLD_OP int ampk_gemm_f32_4x4_tile(const ampk_model *m, const float *w, const float *bias, const float *const *xptrs,
                                         float *const *outs, uint32_t mt, uint32_t o_begin, uint32_t o_end, uint32_t kdim, float mel_min) {
    for (uint32_t o = o_begin; o < o_end; ) {
        uint32_t nr = (mt >= 4u && o + 4u <= o_end) ? 4u : 1u;
        const float *wptrs[4];
        for (uint32_t ri = 0u; ri < nr; ri++) wptrs[ri] = w + (size_t)(o + ri) * kdim;
        for (uint32_t tk = 0u; tk < mt; ) {
            uint32_t nt = (mt - tk >= 4u) ? 4u : (mt - tk); float y16[16];
            if (nr == 4u && nt == 4u) ampk_dot_f32_4x4(wptrs, xptrs + tk, kdim, y16);
            else for (uint32_t ri = 0u; ri < nr; ri++)
                if (nt == 1u) y16[ri * nt] = m->tier->dot_f32(wptrs[ri], xptrs[tk], kdim);
                else ampk_dot_f32_mt(wptrs[ri], xptrs + tk, nt, kdim, y16 + ri * nt);
            for (uint32_t ri = 0u; ri < nr; ri++) {
                float bv = bias ? bias[o + ri] : 0.0f;
                for (uint32_t j = 0u; j < nt; j++) {
                    float acc = bias ? (y16[ri * nt + j] + bv) : y16[ri * nt + j];
                    if (!ampk_is_finite(acc)) return AMPK_ERR_NONFINITE;
                    if (mel_min > 0.0f) { acc = ampk_log10_f32(ampk_fmax(acc, mel_min)); if (!ampk_is_finite(acc)) return AMPK_ERR_NONFINITE; }
                    outs[tk + j][o + ri] = acc;
                }
            }
            tk += nt;
        }
        o += nr;
    }
    return AMPK_OK;
}
/* Dispatch ops with the same semantics in the speech and vision encoders. */
AMPK_INTERNAL AMPK_COLD_OP int ampk_exec_encoder_common_op(const ampk_model *m, const ampk_op_rec *r) {
    switch (r->op) {
        case AMPK_OP_LAYERNORM: return ampk_op_norm(m, r->op, r->fl, r->v, r->i[0], r->f0, ampk_view_rows_static(m, r->v[0]));
        case AMPK_OP_QUANT_A8: return ampk_op_quant_a8(m, r->fl, r->v, r->i[0], ampk_view_rows_static(m, r->v[0]));
        case AMPK_OP_MATMUL: return ampk_op_matmul(m, r->fl, r->v, ampk_view_rows_static(m, r->v[1]));
        case AMPK_OP_ADD: case AMPK_OP_GELU: case AMPK_OP_POS_EMBED:
            return ampk_op_elem(m, r->op, r->fl, r->v, r->i[0], r->i[1], 0u, ampk_view_rows_static(m, r->v[0]));
        case AMPK_OP_ATTN:
            return (r->i[1] == 1u) ? ampk_full_attn(m, r->v[0], NULL, r->v[1], r->v[2], r->v[3], ampk_meta32(&m->pi, AMPK_M_T_SRC), r->f0) : AMPK_ERR_UNSUPPORTED;
        default: return AMPK_ERR_UNSUPPORTED;
    }
}
