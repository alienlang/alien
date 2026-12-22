/* AMPK full-mode F32 attention (docs/ALIEN-ML-MOBILE-DESIGN.md, Sections 5.6, 9.3 and 9.4): op 20 mode 1 of the
 * Whisper and vision encoders and the single-query POOL attention probe of SigLIP. One small unit shared by the
 * speech, vision and full profiles, so the text profile links 0 bytes of it and a vision-only build needs none of
 * the speech front end (STFT, MEL_LOG, CONV1D, LSTM). ampk_run.c carries no weak fallback: a build linking
 * ampk_ops_speech.c or ampk_ops_vision.c without this unit fails at link time instead of reporting
 * AMPK_ERR_UNSUPPORTED at run time.
 * 100% freestanding C11: zero OS headers, zero libm, zero heap allocations, bit-exact across all CPU tiers and
 * thread counts. */
#include "ampk_math.h"
#include "ampk_rt_internal.h"

#if defined(__clang__)
#define AMPK_FA_COLD __attribute__((noinline, minsize))
#define AMPK_FA_NO_UNROLL _Pragma("clang loop unroll(disable)")
#define AMPK_FA_SCALAR_LOOP _Pragma("clang loop unroll(disable) vectorize(disable)")
#elif defined(__GNUC__)
#define AMPK_FA_COLD __attribute__((noinline, optimize("Os", "fp-contract=off")))
#define AMPK_FA_NO_UNROLL
#define AMPK_FA_SCALAR_LOOP
#else
#define AMPK_FA_COLD
#define AMPK_FA_NO_UNROLL
#define AMPK_FA_SCALAR_LOOP
#endif

/* Resolve a validated buffer view once into its base pointer and row stride. */
AMPK_FA_COLD static uint8_t *fa_view_base(const ampk_model *m, uint32_t vid, uint32_t *out_stride) {
    const uint8_t *v = ampk_plan_view(m, vid);
    uint32_t bid = ampk_le32(v + AMPK_V_TARGET);
    *out_stride = ampk_le32(v + AMPK_V_STRIDE);
    const uint8_t *b = m->memplan_sec + AMPK_MEMPLAN_HEADER + 32ull * bid;
    return m->r2_static + ampk_le64(b + AMPK_B_OFFSET) + ampk_le64(v + AMPK_V_OFFSET);
}

typedef struct {
    const ampk_model *m;
    const float *q_fixed; /* non-NULL: the single query row of a POOL attention probe (vision) */
    const uint8_t *q_base, *k_base, *v_base;
    uint8_t *o_base;
    uint32_t q_stride, k_stride, v_stride, o_stride, rows, t_src;
    float scale;
} full_attn_ctx;

/* Vectorized 0-ULP P*V accumulation for F32 value row: ot[d] += ej * vp[d] (zero FMA). */
static inline void attn_acc_v_f32(float *ot, const float *vp, float ej, uint32_t hd) {
    uint32_t d = 0u;
#if defined(AMPK_HAVE_V4)
    ampk_v4f vej = ampk_v4f_splat(ej);
    for (; d + 4u <= hd; d += 4u) {
        ampk_v4f_st(ot + d, ampk_v4f_add(ampk_v4f_ld(ot + d), ampk_v4f_mul(vej, ampk_v4f_ld(vp + d))));
    }
#endif
    for (; d < hd; d++) ot[d] = ot[d] + ej * vp[d];
}

/* Vectorized 0-ULP final attention normalization dst[d] /= lval with exact scalar fallback on non-finite. */
AMPK_FA_COLD static int full_attn_norm_row(float *dst, float lval, uint32_t hd) {
    uint32_t d = 0u;
#if defined(AMPK_HAVE_V4)
    ampk_v4f vl = ampk_v4f_splat(lval);
    ampk_v4u exp_m = ampk_v4u_splat(0x7F800000u);
    for (; d + 4u <= hd; d += 4u) {
        ampk_v4f ov = ampk_v4f_div(ampk_v4f_ld(dst + d), vl);
        if (__builtin_expect(ampk_v4u_any(ampk_v4u_eq(ampk_v4u_and(ampk_v4f_bits(ov), exp_m), exp_m)), 0)) break;
        ampk_v4f_st(dst + d, ov);
    }
#endif
    for (; d < hd; d++) {
        float ov = dst[d] / lval;
        if (!ampk_is_finite(ov)) return AMPK_ERR_NONFINITE;
        dst[d] = ov;
    }
    return AMPK_OK;
}

#if defined(__aarch64__)
#define FA_MC 6u
#else
#define FA_MC 4u
#endif

#if defined(__aarch64__) || defined(__wasm_simd128__)
/* 4-wide 0-ULP bit-exact ampk_fmax for finite lanes (+0.0f on any pair of zeros, exact -0.0f otherwise). */
static inline ampk_v4f fa_fmax4_fin(ampk_v4f a, ampk_v4f b) {
    ampk_v4u zm = ampk_v4u_eq(ampk_v4u_or(ampk_v4f_bits(a), ampk_v4f_bits(b)), ampk_v4u_splat(0x80000000u));
#if defined(__aarch64__)
    return ampk_v4u_f32(ampk_v4u_andnot(ampk_v4f_bits(vmaxq_f32(a, b)), zm));
#else
    return ampk_v4u_f32(ampk_v4u_andnot(ampk_v4f_bits(wasm_f32x4_max(a, b)), zm));
#endif
}

/* Exact 4-partial pairwise reduction of 4 dots into one ampk_v4f (half of Section 5.5 tree). */
static inline ampk_v4f fa_reduce4x4(ampk_v4f c0, ampk_v4f c1, ampk_v4f c2, ampk_v4f c3) {
#if defined(__aarch64__)
    return vpaddq_f32(vpaddq_f32(c0, c1), vpaddq_f32(c2, c3));
#else
    v128_t s01 = wasm_f32x4_add(wasm_i32x4_shuffle(c0, c1, 0, 2, 4, 6), wasm_i32x4_shuffle(c0, c1, 1, 3, 5, 7));
    v128_t s23 = wasm_f32x4_add(wasm_i32x4_shuffle(c2, c3, 0, 2, 4, 6), wasm_i32x4_shuffle(c2, c3, 1, 3, 5, 7));
    return wasm_f32x4_add(wasm_i32x4_shuffle(s01, s23, 0, 2, 4, 6), wasm_i32x4_shuffle(s01, s23, 1, 3, 5, 7));
#endif
}

/* Shared 8-dim online-softmax store or fused rescale dst[0..7] = dst*a + c*b (0-ULP, zero FMA). */
#if defined(__wasm_simd128__)
AMPK_FA_COLD static void
#else
static inline __attribute__((always_inline)) void
#endif
fa_store8(float *dst, ampk_v4f c0, ampk_v4f c1, float a, float b, int is_first) {
    if (!is_first) {
        ampk_v4f va = ampk_v4f_splat(a), vb = ampk_v4f_splat(b);
        c0 = ampk_v4f_add(ampk_v4f_mul(ampk_v4f_ld(dst),      va), ampk_v4f_mul(c0, vb));
        c1 = ampk_v4f_add(ampk_v4f_mul(ampk_v4f_ld(dst + 4u), va), ampk_v4f_mul(c1, vb));
    }
    ampk_v4f_st(dst, c0);
    ampk_v4f_st(dst + 4u, c1);
}

/* Two-half 8-wide 2-key x FA_MC-query F32 Q*K^T tile (6-query on AArch64 NEON, 4-query on Wasm32 SIMD128;
 * zero inner-loop spills, 0-ULP Section 5.5 order, zero FMA). Caller guarantees hd >= 8 && (hd & 7) == 0. */
__attribute__((noinline))
static int full_attn_qk_2xmc(const full_attn_ctx *c, const uint8_t *k_head,
                             const float *const q_ptrs[FA_MC], uint32_t hd,
                             uint32_t t0, uint32_t tlen, float sc[FA_MC][64], float m_t[FA_MC]) {
    size_t k_stride = c->k_stride;
    ampk_v4f vscale = ampk_v4f_splat(c->scale);
    ampk_v4u exp_m = ampk_v4u_splat(0x7F800000u);
    for (uint32_t j = 0u; j + 2u <= tlen; j += 2u) {
        const uint8_t *kb = k_head + (size_t)(t0 + j) * k_stride;
#if defined(__aarch64__)
        if (t0 + j + 5u < c->t_src) {
            const uint8_t *nk = kb + 4u * k_stride;
            __builtin_prefetch(nk, 0, 0);
            __builtin_prefetch(nk + k_stride, 0, 0);
        }
#endif
        const float *k0 = (const float *)(const void *)kb;
        const float *k1 = (const float *)(const void *)(kb + k_stride);
        ampk_v4f s0 = ampk_v4f_splat(0.0f), s1 = s0;
#if defined(__aarch64__)
        ampk_v4f s01_hi = s0;
#endif
        AMPK_FA_NO_UNROLL
        for (uint32_t half = 0u; half < 2u; half++) {
            ampk_v4f z = ampk_v4f_splat(0.0f), c0[FA_MC], c1[FA_MC];
            for (uint32_t r = 0u; r < FA_MC; r++) { c0[r] = z; c1[r] = z; }
            uint32_t e = half * 4u;
            AMPK_FA_NO_UNROLL
            do {
                ampk_v4f vk0 = ampk_v4f_ld(k0 + e), vk1 = ampk_v4f_ld(k1 + e);
                for (uint32_t r = 0u; r < FA_MC; r++) {
                    ampk_v4f qv = ampk_v4f_ld(q_ptrs[r] + e);
                    c0[r] = ampk_v4f_add(c0[r], ampk_v4f_mul(vk0, qv));
                    c1[r] = ampk_v4f_add(c1[r], ampk_v4f_mul(vk1, qv));
                }
                e += 8u;
            } while (e < hd);
            ampk_v4f r0 = fa_reduce4x4(c0[0], c0[1], c0[2], c0[3]);
            ampk_v4f r1 = fa_reduce4x4(c1[0], c1[1], c1[2], c1[3]);
            s0 = (half == 0u) ? r0 : ampk_v4f_add(s0, r0);
            s1 = (half == 0u) ? r1 : ampk_v4f_add(s1, r1);
#if defined(__aarch64__)
            ampk_v4f r2 = fa_reduce4x4(c0[4], c0[5], c1[4], c1[5]);
            s01_hi = (half == 0u) ? r2 : ampk_v4f_add(s01_hi, r2);
#endif
        }
        s0 = ampk_v4f_mul(s0, vscale);
        s1 = ampk_v4f_mul(s1, vscale);
        ampk_v4u bad = ampk_v4u_or(ampk_v4u_eq(ampk_v4u_and(ampk_v4f_bits(s0), exp_m), exp_m),
                                   ampk_v4u_eq(ampk_v4u_and(ampk_v4f_bits(s1), exp_m), exp_m));
#if defined(__aarch64__)
        s01_hi = ampk_v4f_mul(s01_hi, vscale);
        bad = ampk_v4u_or(bad, ampk_v4u_eq(ampk_v4u_and(ampk_v4f_bits(s01_hi), exp_m), exp_m));
#endif
        if (__builtin_expect(ampk_v4u_any(bad), 0)) return AMPK_ERR_NONFINITE;
        ampk_v4f bm = fa_fmax4_fin(s0, s1);
        ampk_v4f_st(m_t, (j == 0u) ? bm : fa_fmax4_fin(ampk_v4f_ld(m_t), bm));
#if defined(__aarch64__)
        float32x4_t bm_hi = fa_fmax4_fin(s01_hi, vextq_f32(s01_hi, s01_hi, 2));
        float32x2_t mh = vld1_f32(m_t + 4u);
        vst1_f32(m_t + 4u, vget_low_f32((j == 0u) ? bm_hi : fa_fmax4_fin(vcombine_f32(mh, mh), bm_hi)));
        float32x4_t t0v = vtrn1q_f32(s0, s1), t1v = vtrn2q_f32(s0, s1);
        vst1_f32(sc[0] + j, vget_low_f32(t0v)); vst1_f32(sc[2] + j, vget_high_f32(t0v));
        vst1_f32(sc[1] + j, vget_low_f32(t1v)); vst1_f32(sc[3] + j, vget_high_f32(t1v));
        vst1_f32(sc[4] + j, vuzp1_f32(vget_low_f32(s01_hi), vget_high_f32(s01_hi)));
        vst1_f32(sc[5] + j, vuzp2_f32(vget_low_f32(s01_hi), vget_high_f32(s01_hi)));
#else
        v128_t t0v = wasm_i32x4_shuffle(s0, s1, 0, 4, 1, 5);
        v128_t t1v = wasm_i32x4_shuffle(s0, s1, 2, 6, 3, 7);
        wasm_v128_store64_lane(sc[0] + j, t0v, 0); wasm_v128_store64_lane(sc[1] + j, t0v, 1);
        wasm_v128_store64_lane(sc[2] + j, t1v, 0); wasm_v128_store64_lane(sc[3] + j, t1v, 1);
#endif
    }
    return AMPK_OK;
}

/* Register-resident FA_MC-query x 8-dim outer-d P*V accumulation + fused online-softmax rescale
 * directly into o_ptrs[0..FA_MC-1] (zero inner-loop spills, zero ot stack, 0-ULP, zero FMA). */
__attribute__((noinline))
static void full_attn_pv_mc(const uint8_t *v_t0, size_t v_stride, const float sc[FA_MC][64],
                            uint32_t tlen, uint32_t hd, float *const o_ptrs[FA_MC],
                            const float a_sc[FA_MC], const float b_sc[FA_MC], int is_first) {
    float sc_t[64][FA_MC];
    uint32_t jt = 0u;
#if defined(__aarch64__)
    for (; jt + 4u <= tlen; jt += 4u) {
        float32x4_t r0 = vld1q_f32(sc[0] + jt), r1 = vld1q_f32(sc[1] + jt);
        float32x4_t r2 = vld1q_f32(sc[2] + jt), r3 = vld1q_f32(sc[3] + jt);
        float32x4_t r4 = vld1q_f32(sc[4] + jt), r5 = vld1q_f32(sc[5] + jt);
        float32x4_t t0 = vtrn1q_f32(r0, r1), t1 = vtrn2q_f32(r0, r1);
        float32x4_t t2 = vtrn1q_f32(r2, r3), t3 = vtrn2q_f32(r2, r3);
        float32x4_t t4 = vtrn1q_f32(r4, r5), t5 = vtrn2q_f32(r4, r5);
        vst1q_f32(sc_t[jt + 0u], vcombine_f32(vget_low_f32(t0), vget_low_f32(t2)));
        vst1_f32(sc_t[jt + 0u] + 4u, vget_low_f32(t4));
        vst1q_f32(sc_t[jt + 1u], vcombine_f32(vget_low_f32(t1), vget_low_f32(t3)));
        vst1_f32(sc_t[jt + 1u] + 4u, vget_low_f32(t5));
        vst1q_f32(sc_t[jt + 2u], vcombine_f32(vget_high_f32(t0), vget_high_f32(t2)));
        vst1_f32(sc_t[jt + 2u] + 4u, vget_high_f32(t4));
        vst1q_f32(sc_t[jt + 3u], vcombine_f32(vget_high_f32(t1), vget_high_f32(t3)));
        vst1_f32(sc_t[jt + 3u] + 4u, vget_high_f32(t5));
    }
#endif
    AMPK_FA_SCALAR_LOOP
    for (; jt < tlen; jt++) {
        AMPK_FA_SCALAR_LOOP
        for (uint32_t rk = 0u; rk < FA_MC; rk++) sc_t[jt][rk] = sc[rk][jt];
    }
    uint32_t d = 0u;
    for (; d + 8u <= hd; d += 8u) {
        const uint8_t *vd = v_t0 + (size_t)d * sizeof(float);
        ampk_v4f zf = ampk_v4f_splat(0.0f), o0[FA_MC], o1[FA_MC];
        for (uint32_t rk = 0u; rk < FA_MC; rk++) { o0[rk] = zf; o1[rk] = zf; }
        AMPK_FA_NO_UNROLL
        for (uint32_t jv = 0u; jv < tlen; jv++) {
#if defined(__aarch64__)
            if (jv + 4u < tlen) __builtin_prefetch(vd + (size_t)(jv + 4u) * v_stride, 0, 0);
#endif
            const float *vp = (const float *)(const void *)(vd + (size_t)jv * v_stride);
            ampk_v4f v0 = ampk_v4f_ld(vp), v1 = ampk_v4f_ld(vp + 4u);
            ampk_v4f e03 = ampk_v4f_ld(sc_t[jv]);
#if defined(__aarch64__)
            float32x2_t e45 = vld1_f32(sc_t[jv] + 4u);
#define FA_PV_N(r, fn, ev, ln) do { o0[r] = vaddq_f32(o0[r], fn(v0, ev, ln)); \
                                    o1[r] = vaddq_f32(o1[r], fn(v1, ev, ln)); } while (0)
            FA_PV_N(0, vmulq_laneq_f32, e03, 0); FA_PV_N(1, vmulq_laneq_f32, e03, 1);
            FA_PV_N(2, vmulq_laneq_f32, e03, 2); FA_PV_N(3, vmulq_laneq_f32, e03, 3);
            FA_PV_N(4, vmulq_lane_f32,  e45, 0); FA_PV_N(5, vmulq_lane_f32,  e45, 1);
#undef FA_PV_N
#else
#define FA_PV_W(r) do { v128_t _e = wasm_i32x4_shuffle(e03, e03, r, r, r, r); \
                        o0[r] = ampk_v4f_add(o0[r], ampk_v4f_mul(v0, _e)); \
                        o1[r] = ampk_v4f_add(o1[r], ampk_v4f_mul(v1, _e)); } while (0)
            FA_PV_W(0); FA_PV_W(1); FA_PV_W(2); FA_PV_W(3);
#undef FA_PV_W
#endif
        }
#if defined(__aarch64__)
        if (is_first) {
            for (uint32_t rk = 0u; rk < FA_MC; rk++) fa_store8(o_ptrs[rk] + d, o0[rk], o1[rk], 0.0f, 0.0f, 1);
        } else {
            for (uint32_t rk = 0u; rk < FA_MC; rk++) fa_store8(o_ptrs[rk] + d, o0[rk], o1[rk], a_sc[rk], b_sc[rk], 0);
        }
#else
        for (uint32_t rk = 0u; rk < FA_MC; rk++) {
            fa_store8(o_ptrs[rk] + d, o0[rk], o1[rk], a_sc[rk], b_sc[rk], is_first);
        }
#endif
    }
#if defined(__aarch64__)
    AMPK_FA_SCALAR_LOOP
    for (; d < hd; d++) {
        const uint8_t *vd = v_t0 + (size_t)d * sizeof(float);
        AMPK_FA_SCALAR_LOOP
        for (uint32_t rk = 0u; rk < FA_MC; rk++) {
            float acc = 0.0f;
            for (uint32_t jv = 0u; jv < tlen; jv++) {
                acc = acc + sc_t[jv][rk] * (*(const float *)(const void *)(vd + (size_t)jv * v_stride));
            }
            o_ptrs[rk][d] = is_first ? acc : (o_ptrs[rk][d] * a_sc[rk] + acc * b_sc[rk]);
        }
    }
#endif
}
#endif

/* Score mc-query x tlen KV tile into sc[0..mc-1][0..tlen-1] and row maxima m_t[0..mc-1] (0-ULP). */
#if defined(__wasm__) || defined(__aarch64__)
AMPK_FA_COLD
#else
__attribute__((noinline))
#endif
static int full_attn_qk_tile(const full_attn_ctx *c, const uint8_t *k_head, const float *const q_ptrs[FA_MC],
                             uint32_t mc, uint32_t hd, uint32_t t0, uint32_t tlen,
                             float sc[FA_MC][64], float m_t[FA_MC]) {
    uint32_t j = 0u;
#if defined(__aarch64__) || defined(__wasm_simd128__)
    if (mc == FA_MC && hd >= 8u && (hd & 7u) == 0u && tlen >= 2u) {
        int rc = full_attn_qk_2xmc(c, k_head, q_ptrs, hd, t0, tlen, sc, m_t);
        if (rc != AMPK_OK) return rc;
        j = tlen & ~1u;
    }
#endif
    for (uint32_t nj; j < tlen; j += nj) {
        nj = (mc >= 2u && mc <= 4u && j + 4u <= tlen) ? 4u : 1u;
        float dots16[16];
        const uint8_t *k0 = k_head + (uint64_t)(t0 + j) * c->k_stride;
        if (nj == 4u) {
            const float *k_ptrs[4];
            for (uint32_t kj = 0u; kj < 4u; kj++) {
                k_ptrs[kj] = (const float *)(const void *)(k0 + (uint64_t)kj * c->k_stride);
            }
            ampk_dot_f32_4x4(k_ptrs, q_ptrs, hd, dots16);
        } else {
#if defined(__aarch64__)
            if (t0 + j + 1u < c->t_src) __builtin_prefetch(k0 + c->k_stride, 0, 0);
#endif
            const float *kp = (const float *)(const void *)k0;
            if (mc == 1u) dots16[0] = c->m->tier->dot_f32(kp, q_ptrs[0], hd);
            else ampk_dot_f32_mt(kp, q_ptrs, mc, hd, dots16);
        }
        AMPK_FA_NO_UNROLL
        for (uint32_t kj = 0u; kj < nj; kj++) {
            AMPK_FA_NO_UNROLL
            for (uint32_t rk = 0u; rk < mc; rk++) {
                float sj = dots16[kj * 4u + rk] * c->scale;
                if (!ampk_is_finite(sj)) return AMPK_ERR_NONFINITE;
                sc[rk][j + kj] = sj;
                m_t[rk] = (j + kj == 0u) ? sj : ampk_fmax(m_t[rk], sj);
            }
        }
    }
    return AMPK_OK;
}

/* Full-mode F32 self-attention worker (Section 5.6, 64-pos KV tiles, 6-query K/V sharing on AArch64,
 * 4-query on Wasm32/x64): fuses online-softmax rescale directly into o_ptrs so no ot[FA_MC][256] array
 * is needed and stack stays ~4.5 KiB incl. pv callee (well below 16 KiB AMPK_STACK_TOUCH_BYTES). */
AMPK_FA_COLD static int full_attn_worker(void *p, uint32_t tid, uint32_t begin, uint32_t end) {
    const full_attn_ctx *c = (const full_attn_ctx *)p;
    const ampk_model *m = c->m;
    uint32_t heads = ampk_meta32(&m->pi, AMPK_M_HEADS), kvh = ampk_meta32(&m->pi, AMPK_M_KV_HEADS);
    uint32_t hd = ampk_meta32(&m->pi, AMPK_M_HEAD_DIM), qpk = heads / kvh;
    float sc[FA_MC][64], ot1[256];
    if (m->record_sp && m->pool && tid > 0u) m->record_sp(m->pool, tid, (uintptr_t)&ot1[0]);

    for (uint32_t item = begin; item < end; item++) {
        uint32_t r0 = (item / kvh) * FA_MC, kh = item % kvh;
        uint32_t mc = (c->rows - r0 < FA_MC) ? (c->rows - r0) : FA_MC;
        size_t koff_b = (size_t)kh * hd * sizeof(float);
        const uint8_t *k_head = c->k_base + koff_b, *v_head = c->v_base + koff_b;
        for (uint32_t qi = 0u; qi < qpk; qi++) {
            size_t qoff_b = (size_t)(kh * qpk + qi) * hd * sizeof(float);
            const float *q_ptrs[FA_MC];
            float *o_ptrs[FA_MC], M[FA_MC], L[FA_MC];
            for (uint32_t rk = 0u; rk < mc; rk++) {
                const uint8_t *qr = c->q_fixed ? (const uint8_t *)c->q_fixed
                                               : (c->q_base + (uint64_t)(r0 + rk) * c->q_stride);
                q_ptrs[rk] = (const float *)(const void *)(qr + qoff_b);
                o_ptrs[rk] = (float *)(void *)(c->o_base + (uint64_t)(r0 + rk) * c->o_stride + qoff_b);
                M[rk] = 0.0f; L[rk] = 0.0f;
            }
            for (uint32_t rk = mc; rk < FA_MC; rk++) q_ptrs[rk] = q_ptrs[0];
            for (uint32_t t0 = 0u; t0 < c->t_src; t0 += 64u) {
                uint32_t tlen = (c->t_src - t0 < 64u) ? (c->t_src - t0) : 64u;
                float m_t[FA_MC] = {0.0f}, a_sc[FA_MC], b_sc[FA_MC];
                int rc = full_attn_qk_tile(c, k_head, q_ptrs, mc, hd, t0, tlen, sc, m_t);
                if (rc != AMPK_OK) return rc;
                int is_first = (t0 == 0u);
                for (uint32_t rk = 0u; rk < mc; rk++) {
                    ampk_expdiff_row_f32(sc[rk], m_t[rk], tlen);
                    float lt = ampk_sum_f32(sc[rk], tlen);
                    if (is_first) {
                        M[rk] = m_t[rk]; L[rk] = lt; a_sc[rk] = 0.0f; b_sc[rk] = 1.0f;
                    } else {
                        float m_new = ampk_fmax(M[rk], m_t[rk]);
                        float ab[2] = {M[rk], m_t[rk]};
                        ampk_expdiff_row_f32(ab, m_new, 2u);
                        a_sc[rk] = ab[0]; b_sc[rk] = ab[1];
                        L[rk] = L[rk] * ab[0] + lt * ab[1];
                        M[rk] = m_new;
                    }
                }
                const uint8_t *v_t0 = v_head + (uint64_t)t0 * c->v_stride;
#if defined(__aarch64__)
                if (mc == FA_MC) {
                    full_attn_pv_mc(v_t0, c->v_stride, sc, tlen, hd, o_ptrs, a_sc, b_sc, is_first);
                } else
#elif defined(__wasm_simd128__)
                if (mc == FA_MC && (hd & 7u) == 0u) {
                    full_attn_pv_mc(v_t0, c->v_stride, sc, tlen, hd, o_ptrs, a_sc, b_sc, is_first);
                } else
#endif
                {
                    for (uint32_t rk = 0u; rk < mc; rk++) {
                        float *dst = is_first ? o_ptrs[rk] : ot1;
                        AMPK_MEMSET(dst, 0, (size_t)hd * sizeof(float));
                        for (uint32_t jv = 0u; jv < tlen; jv++) {
                            const float *vp = (const float *)(const void *)(v_t0 + (uint64_t)jv * c->v_stride);
                            attn_acc_v_f32(dst, vp, sc[rk][jv], hd);
                        }
                        if (!is_first) ampk_attn_rescale_f32(o_ptrs[rk], ot1, a_sc[rk], b_sc[rk], hd);
                    }
                }
            }
            for (uint32_t rk = 0u; rk < mc; rk++) {
                int rc = full_attn_norm_row(o_ptrs[rk], L[rk], hd);
                if (rc != AMPK_OK) return rc;
            }
        }
    }
    return AMPK_OK;
}

/* Full-mode F32 attention of `rows` query rows (or one fixed query row, q_fixed) over the T_src key and value
 * rows of buffer views: op 20 mode 1 (Whisper and vision encoders) and the vision POOL attention probe. */
AMPK_FA_COLD int ampk_full_attn(const ampk_model *m, uint32_t v_q, const float *q_fixed, uint32_t v_k, uint32_t v_v,
                                uint32_t v_out, uint32_t rows, float scale) {
    full_attn_ctx c = {m, q_fixed, NULL, NULL, NULL, NULL, 0u, 0u, 0u, 0u, rows,
                       ampk_meta32(&m->pi, AMPK_M_T_SRC), scale};
    c.q_base = q_fixed ? NULL : fa_view_base(m, v_q, &c.q_stride);
    c.k_base = fa_view_base(m, v_k, &c.k_stride);
    c.v_base = fa_view_base(m, v_v, &c.v_stride);
    c.o_base = fa_view_base(m, v_out, &c.o_stride);
    uint32_t rgrps = (rows + FA_MC - 1u) / FA_MC;
    return ampk_run_par(m, rgrps * ampk_meta32(&m->pi, AMPK_M_KV_HEADS), full_attn_worker, &c);
}
