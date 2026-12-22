/* AMPK text STEP op executor (docs/ALIEN-ML-MOBILE-DESIGN.md, Sections 5, 6.1, 6.2, 8 and 9.1).
 * 100% freestanding C11 (zero OS headers, zero libm, zero heap allocations): compiles across x86-64,
 * AArch64 (-nostdlibinc) and wasm32 (-ffreestanding), bit-identical across all tiers and thread counts. */
#include "ampk_math.h"
#include "ampk_rt_internal.h"

#if defined(__clang__)
#define AMPK_COLD_OP __attribute__((noinline, minsize))
#define AMPK_NO_UNROLL _Pragma("clang loop unroll(disable)")
#define AMPK_NO_UNROLL_VEC _Pragma("clang loop unroll(disable) vectorize(disable)")
#elif defined(__GNUC__)
#define AMPK_COLD_OP __attribute__((noinline, optimize("Os", "fp-contract=off")))
#define AMPK_NO_UNROLL
#define AMPK_NO_UNROLL_VEC
#else
#define AMPK_COLD_OP
#define AMPK_NO_UNROLL
#define AMPK_NO_UNROLL_VEC
#endif

#define view_buf_row ampk_view_buf_row
#define view_f32_row ampk_view_f32_row
#define view_ten ampk_view_ten
#define ten_ref ampk_ten_ref
#define run_par ampk_run_par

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

/* Cold outlined scalar/row helpers so cold paths share one compact code copy across all targets. */
AMPK_COLD_OP static float text_exp_scalar(float x) { return ampk_exp_f32(x); }
AMPK_COLD_OP static float text_f16_to_f32(uint16_t h) { return ampk_f16_to_f32(h); }
AMPK_COLD_OP static float text_sum_f32(const float *x, uint32_t n) { return ampk_sum_f32(x, n); }
AMPK_COLD_OP static int text_quant_a8(const ampk_model *m, const float *src, uint32_t n, uint8_t *dst, int q32) {
    return q32 ? m->tier->quant_a8_32(src, n, dst) : m->tier->quant_a8_256(src, n, dst);
}
AMPK_COLD_OP static float text_sigmoid_scalar(float x) {
    float e = text_exp_scalar(ampk_bits_f32(ampk_f32_bits(x) | 0x80000000u));
    return (x >= 0.0f ? 1.0f : e) / (1.0f + e);
}
AMPK_COLD_OP static float text_expdiff_scalar(float a, float b) {
    if (a == b) return 1.0f;
    float d = a - b;
    return (!ampk_is_finite(d) || d <= -103.972076f) ? 0.0f : text_exp_scalar(d);
}
AMPK_COLD_OP static void text_expdiff_scalar_n(float *sc, float m_t, uint32_t count) {
    for (uint32_t k = 0u; k < count; k++) sc[k] = text_expdiff_scalar(sc[k], m_t);
}

#if defined(AMPK_X64_SIMD)
#define AMPK_HOT_X64 __attribute__((noinline))
#else
#define AMPK_HOT_X64 AMPK_COLD_OP
#endif

/* Shared F16xF32 dot for Wasm32/x64 single-row paths and AArch64 1..3-row/key tails. */
#if defined(__aarch64__)
AMPK_COLD_OP
#else
__attribute__((noinline))
#endif
static float text_dot_f16_f32(const uint8_t *w_f16, const float *x, size_t n) { return ampk_dot_f16_f32(w_f16, x, n); }

#if defined(AMPK_HAVE_V4)
AMPK_HOT_X64 static ampk_v4f text_exp_f32x4_fast(ampk_v4f x) { return ampk_exp_f32x4_fast(x); }
#if defined(__wasm_simd128__)
static inline ampk_v4f text_sigmoid_f32x4_fast(ampk_v4f x) {
    ampk_v4f e = text_exp_f32x4_fast(ampk_v4u_f32(ampk_v4u_or(ampk_v4f_bits(x), ampk_v4u_splat(0x80000000u))));
    ampk_v4f one = ampk_v4f_splat(1.0f);
    return ampk_v4f_div(ampk_v4f_bsl(ampk_v4f_lt(x, ampk_v4f_splat(0.0f)), e, one), ampk_v4f_add(one, e));
}
#endif
#endif

/* Shared noinline 2x4-wide (4-wide on Wasm32 SIMD128) 0-ULP in-place expdiff(sc[j], m_t) across tlen scores
 * (inlined ampk_exp_f32x4_fast, zero FMA, two independent chains on native targets to hide latency). */
__attribute__((noinline))
void ampk_expdiff_row_f32(float *sc, float m_t, uint32_t tlen) {
    uint32_t j = 0u;
#if defined(AMPK_HAVE_V4)
    ampk_v4f vm = ampk_v4f_splat(m_t);
    ampk_v4u abs_m = ampk_v4u_splat(0x7FFFFFFFu), lim = ampk_v4u_splat(0x42AE0000u);
#if defined(__wasm_simd128__)
    for (; j + 4u <= tlen; j += 4u) {
        ampk_v4f d = ampk_v4f_sub(ampk_v4f_ld(sc + j), vm);
        if (__builtin_expect(ampk_v4u_any(ampk_v4u_ge(ampk_v4u_and(ampk_v4f_bits(d), abs_m), lim)), 0)) {
            text_expdiff_scalar_n(sc + j, m_t, 4u);
            continue;
        }
        ampk_v4f_st(sc + j, ampk_exp_f32x4_fast(d));
    }
#else
    for (; j + 8u <= tlen; j += 8u) {
        ampk_v4f d0 = ampk_v4f_sub(ampk_v4f_ld(sc + j), vm), d1 = ampk_v4f_sub(ampk_v4f_ld(sc + j + 4u), vm);
        ampk_v4u bad = ampk_v4u_or(ampk_v4u_ge(ampk_v4u_and(ampk_v4f_bits(d0), abs_m), lim),
                                   ampk_v4u_ge(ampk_v4u_and(ampk_v4f_bits(d1), abs_m), lim));
        if (__builtin_expect(ampk_v4u_any(bad), 0)) { text_expdiff_scalar_n(sc + j, m_t, 8u); continue; }
        ampk_v4f e0 = ampk_exp_f32x4_fast(d0), e1 = ampk_exp_f32x4_fast(d1);
        ampk_v4f_st(sc + j, e0); ampk_v4f_st(sc + j + 4u, e1);
    }
#endif
#endif
    if (j < tlen) text_expdiff_scalar_n(sc + j, m_t, tlen - j);
}

#include "ampk_text_gemm.h"

/* Resolve a validated tensor view `vid` (including layout-0 row slices). */
AMPK_COLD_OP
void ampk_view_ten(const ampk_model *m, uint32_t vid, ampk_ten_ref *out) {
    const uint8_t *v = ampk_plan_view(m, vid);
    uint32_t tid = ampk_le32(v + AMPK_V_TARGET) & ~AMPK_VIEW_TENSOR;
    const uint8_t *e = m->tensors_sec + AMPK_TENSORS_HEADER + 64ull * tid;
    out->dt = ampk_le16(e + 4); out->layout = ampk_le16(e + 6);
    out->d0 = ampk_le32(e + 16); out->rows = ampk_le32(v + AMPK_V_ROWS);
    uint64_t voff = (out->layout == AMPK_LAYOUT_GGUF) ? ampk_le64(v + AMPK_V_OFFSET) : 0u;
    out->q = m->weights_base + ampk_le64(e + 32) + voff;
    out->s = m->weights_base + ampk_le64(e + 48);
}

typedef struct { const uint8_t *hb, *qb; size_t hs, qs, h_rs, q_rs; uint32_t nb256; } qk_params;

/* Resolve Q4_K / Q6_K header & quant strides and base pointers for Layout 0 or Layout 3. */
AMPK_COLD_OP
static void matmul_qk_params(const ten_ref *wt, qk_params *p) {
    uint32_t nb256 = wt->d0 / 256u;
    int l3 = (wt->layout == AMPK_LAYOUT_SPLIT), is_q4 = (wt->dt == AMPK_DT_Q4_K);
    size_t hs = l3 ? (is_q4 ? AMPK_Q4_K_HDR_BYTES : AMPK_Q6_K_HDR_BYTES) : (is_q4 ? AMPK_Q4_K_BYTES : AMPK_Q6_K_BYTES);
    size_t qs = l3 ? (is_q4 ? AMPK_Q4_K_Q_BYTES : AMPK_Q6_K_Q_BYTES) : (is_q4 ? AMPK_Q4_K_BYTES : AMPK_Q6_K_BYTES);
    *p = (qk_params){l3 ? wt->s : (is_q4 ? wt->q : (wt->q + 192u)),
                     l3 ? wt->q : (is_q4 ? (wt->q + 16u) : wt->q),
                     hs, qs, (size_t)nb256 * hs, (size_t)nb256 * qs, nb256};
}

/* Dequantize one Q4_K or Q6_K row (Layout 0 or Layout 3) into dst[0..k-1] (Section 5.3). */
AMPK_COLD_OP
static void dequant_row_k(const ten_ref *t, uint32_t r, float *dst) {
    qk_params qp;
    matmul_qk_params(t, &qp);
    int is_q4 = (t->dt == AMPK_DT_Q4_K);
    for (uint32_t s = 0; s < qp.nb256; s++) {
        const uint8_t *hb = qp.hb + (uint64_t)r * qp.h_rs + (uint64_t)s * qp.hs;
        const uint8_t *qb = qp.qb + (uint64_t)r * qp.q_rs + (uint64_t)s * qp.qs;
        float *out = dst + 256u * s;
        if (is_q4) {
            float d = text_f16_to_f32(ampk_load_u16(hb)), dmin = text_f16_to_f32(ampk_load_u16(hb + 2u));
            for (uint32_t sub = 0u; sub < 8u; sub++) {
                int32_t sc, mn;
                ampk_q4_k_decode_sc_m(hb + 4u, sub, &sc, &mn);
                const uint8_t *qp_s = qb + (sub >> 1) * 32u;
                float ds = d * (float)sc, dm = dmin * (float)mn;
                uint32_t sh = (sub & 1u) * 4u;
                for (uint32_t j = 0u; j < 32u; j++) out[sub * 32u + j] = ds * (float)((qp_s[j] >> sh) & 15u) - dm;
            }
        } else {
            float d = text_f16_to_f32(ampk_load_u16(hb + 16u));
            for (uint32_t half = 0u; half < 2u; half++) {
                const uint8_t *ql = qb + half * 64u, *qh = qb + 128u + half * 32u, *sc = hb + half * 8u;
                for (uint32_t l = 0u; l < 32u; l++) {
                    for (uint32_t g = 0u; g < 4u; g++) {
                        uint8_t lb = ql[l + ((g & 1u) << 5)];
                        uint32_t lo = (g >= 2u) ? (lb >> 4) : (lb & 0x0Fu);
                        int32_t qv = (int32_t)(lo | (((qh[l] >> (g * 2u)) & 3u) << 4)) - 32;
                        out[half * 128u + l + g * 32u] = (d * (float)(int8_t)sc[(l >> 4) + g * 2u]) * (float)qv;
                    }
                }
            }
        }
    }
}

/* Dequantize a single row `r` of an embedding/weight tensor (F32, F16, Q8_0, Q4_0, Q4_K, Q6_K; layouts 0..3). */
AMPK_COLD_OP
static int dequant_row(const ten_ref *t, uint32_t r, float *dst) {
    uint32_t k = t->d0, dt = t->dt, lay = t->layout;
    if (dt == AMPK_DT_F32 || dt == AMPK_DT_F16) {
        if (lay != AMPK_LAYOUT_GGUF) return AMPK_ERR_UNSUPPORTED;
        if (dt == AMPK_DT_F32) AMPK_MEMCPY(dst, t->q + (uint64_t)r * 4u * k, (size_t)k * 4u);
        else {
            const uint8_t *p = t->q + (uint64_t)r * 2u * k;
            for (uint32_t j = 0u; j < k; j++) dst[j] = text_f16_to_f32(ampk_load_u16(p + 2u * j));
        }
        return AMPK_OK;
    }
    if (dt == AMPK_DT_Q4_K || dt == AMPK_DT_Q6_K) {
        if (lay != AMPK_LAYOUT_GGUF && lay != AMPK_LAYOUT_SPLIT) return AMPK_ERR_UNSUPPORTED;
        dequant_row_k(t, r, dst);
        return AMPK_OK;
    }
    if ((dt != AMPK_DT_Q8_0 && dt != AMPK_DT_Q4_0) ||
        (lay != AMPK_LAYOUT_GGUF && lay != AMPK_LAYOUT_I4 && lay != AMPK_LAYOUT_I8)) return AMPK_ERR_UNSUPPORTED;
    int is_q4 = (dt == AMPK_DT_Q4_0), l0 = (lay == AMPK_LAYOUT_GGUF);
    uint32_t nb = k / 32u, qb = is_q4 ? 16u : 32u;
    uint32_t rf = l0 ? 1u : ((lay == AMPK_LAYOUT_I4) ? 4u : 8u), cw = (lay == AMPK_LAYOUT_I8) ? 8u : qb;
    uint32_t rg = r / rf, lane = r % rf;
    for (uint32_t b = 0u; b < nb; b++) {
        uint64_t gblk = (uint64_t)rg * nb + b;
        const uint8_t *blk0 = t->q + gblk * (qb + 2u);
        float d = text_f16_to_f32(ampk_load_u16(l0 ? blk0 : (t->s + (gblk * rf + lane) * 2u)));
        const uint8_t *qbase = l0 ? (blk0 + 2u) : (t->q + gblk * rf * qb);
        for (uint32_t ch = 0u; ch < qb / cw; ch++) {
            const uint8_t *ql = qbase + ((uint64_t)ch * rf + lane) * cw;
            float *oc = dst + 32u * b + ch * cw;
            for (uint32_t j = 0u; j < cw; j++) {
                if (is_q4) {
                    uint8_t raw = l0 ? ql[j] : (uint8_t)(ql[j] ^ 0x88u);
                    oc[j] = d * (float)((int32_t)(raw & 15u) - 8);
                    oc[16u + j] = d * (float)((int32_t)(raw >> 4) - 8);
                } else oc[j] = d * (float)(int8_t)ql[j];
            }
        }
    }
    return AMPK_OK;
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
        int rc = dequant_row(&wt, (uint32_t)tok, view_f32_row(m, v[2], r));
        if (rc != AMPK_OK) return rc;
    }
    return AMPK_OK;
}

typedef struct {
    const ampk_model *m; uint32_t op, v_in, v_out, dim, n_heads;
    const float *w, *b; float eps; int quant32, quant256;
} norm_ctx;

/* Outlined norm-scale helper so norm_worker and norm_scale_quant_row share one compact copy. */
AMPK_COLD_OP
static void text_norm_scale_row(const float *x, const float *w, const float *b, float *dst,
                                uint32_t n, float mean, float denom, int sub_mean) {
    ampk_norm_scale_row_f32(x, w, b, dst, n, mean, denom, sub_mean);
}

/* Outlined fused-quantization helper so HEAD_RMSNORM and non-quantizing norms allocate zero tmp[256] stack. */
AMPK_COLD_OP
static int norm_scale_quant_row(const norm_ctx *c, const float *x, uint8_t *dst_u8,
                                float mean, float denom, int is_ln) {
    uint32_t bsz = c->quant32 ? 32u : 256u;
    uint32_t nb = c->dim / bsz, obytes = c->quant32 ? AMPK_A8_32_BYTES : AMPK_A8_256_BYTES;
    for (uint32_t blk = 0u; blk < nb; blk++) {
        float tmp[256];
        uint32_t off = bsz * blk;
        text_norm_scale_row(x + off, c->w + off, c->b ? (c->b + off) : NULL, tmp, bsz, mean, denom, is_ln);
        int rc = text_quant_a8(c->m, tmp, bsz, dst_u8 + (uint64_t)blk * obytes, c->quant32);
        if (rc != AMPK_OK) return rc;
    }
    return AMPK_OK;
}

/* Parallel row worker for RMSNORM, LAYERNORM, and HEAD_RMSNORM (4-wide SIMD, 0-ULP bit-exact across 1..N threads). */
AMPK_COLD_OP
static int norm_worker(void *p, uint32_t tid, uint32_t begin, uint32_t end) {
    (void)tid;
    const norm_ctx *c = (const norm_ctx *)p;
    const ampk_model *m = c->m;
    float inv_d = 1.0f / (float)c->dim;
    int is_ln = (c->op == AMPK_OP_LAYERNORM), quant = c->quant32 || c->quant256;
    for (uint32_t r = begin; r < end; r++) {
        const float *row_in = view_f32_row(m, c->v_in, r);
        uint8_t *row_out = view_buf_row(m, c->v_out, r);
        for (uint32_t h = 0u; h < c->n_heads; h++) {
            const float *x = row_in + (uint64_t)h * c->dim;
            uint8_t *dst_u8 = row_out + (uint64_t)h * c->dim * 4u;
            float mean = is_ln ? (text_sum_f32(x, c->dim) * inv_d) : 0.0f;
            float ve = (is_ln ? ampk_sum_sq_diff_f32(x, mean, c->dim) : ampk_sum_sq_f32(x, c->dim)) * inv_d + c->eps;
            if (!ampk_is_finite(ve)) return AMPK_ERR_NONFINITE;
            float denom = ampk_sqrt_f32(ve);
            if (quant) {
                int rc = norm_scale_quant_row(c, x, dst_u8, mean, denom, is_ln);
                if (rc != AMPK_OK) return rc;
            } else {
                text_norm_scale_row(x, c->w, c->b, (float *)(void *)dst_u8, c->dim, mean, denom, is_ln);
            }
        }
    }
    return AMPK_OK;
}

/* Ops 2, 3 & 4: RMSNORM, LAYERNORM (optional bias and fused A8_32/A8_256 quant), and in-place HEAD_RMSNORM. */
AMPK_COLD_OP
int ampk_op_norm(const ampk_model *m, uint32_t op, uint32_t fl, const uint32_t *v,
                 uint32_t dim, float eps, uint32_t n) {
    int is_head = (op == AMPK_OP_HEAD_RMSNORM);
    const float *b = (op == AMPK_OP_LAYERNORM && (fl & AMPK_OPF_BIAS)) ? ampk_view_ten_f32(m, v[3]) : NULL;
    norm_ctx c = {m, op, v[0], is_head ? v[0] : v[2], is_head ? ampk_meta32(&m->pi, AMPK_M_HEAD_DIM) : dim,
                  is_head ? dim : 1u, ampk_view_ten_f32(m, v[1]), b, eps,
                  !is_head && ((fl & AMPK_OPF_QUANT_A8_32) != 0u), !is_head && ((fl & AMPK_OPF_QUANT_A8_256) != 0u)};
    return run_par(m, n, norm_worker, &c);
}

typedef struct {
    const ampk_model *m; ten_ref wt; const float *bias; uint32_t v_in, v_out, n_rows;
    const uint8_t *single_in; float *single_out; int check_finite;
} matmul_ctx;

/* Conservative upper bound on batched I8MM kernel leaf + pack-helper stack frames, enforced across
 * Linux/Android/macOS/iOS in test_kernel_builds.aln via -fstack-usage (.su call-chain sum <= 8192 B,
 * all-static frames, zero "and sp," stack realignment) plus -Wframe-larger-than=3072 on ampk_ops_text.c. */
#define AMPK_BATCH_KERNEL_STACK_BOUND 8192u

/* Record worker stack depth once per batched matmul call on non-zero worker threads, adding
 * AMPK_BATCH_KERNEL_STACK_BOUND so the reported peak covers the batched I8MM leaf kernel frame. */
static inline void matmul_probe_sp(const matmul_ctx *c, uint32_t tid, const void *addr) {
#if defined(__wasm__)
    (void)c; (void)tid; (void)addr;
#else
    if (c->m->record_sp && c->m->pool && tid > 0u) {
        uintptr_t p = (uintptr_t)addr;
        uintptr_t sp = (p > AMPK_BATCH_KERNEL_STACK_BOUND) ? (p - AMPK_BATCH_KERNEL_STACK_BOUND) : 0u;
        c->m->record_sp(c->m->pool, tid, sp);
    }
#endif
}

/* Shared row-pointer gather helper for matmul workers (compact cold helper). */
AMPK_COLD_OP
static void matmul_fill_ptrs(const matmul_ctx *c, uint32_t t0, uint32_t mt,
                             const uint8_t **a_ptrs, float **out_ptrs) {
    for (uint32_t t = 0u; t < mt; t++) {
        a_ptrs[t] = c->single_in ? c->single_in : view_buf_row(c->m, c->v_in, t0 + t);
        if (out_ptrs) out_ptrs[t] = c->single_out ? c->single_out : view_f32_row(c->m, c->v_out, t0 + t);
    }
}

/* Cold fallback for matmul_store_tile_rg when check_finite is set, rg_rows is non-SIMD, or tail < rg_rows. */
AMPK_COLD_OP
static int matmul_store_tile_rg_slow(const matmul_ctx *c, float *const *out_ptrs, uint32_t mt,
                                     uint32_t r0, uint32_t n_rg, uint32_t rg_rows, uint32_t nr, const float *y) {
    const float *bias = c->bias;
    size_t rg_floats = (size_t)mt * rg_rows;
    int cf = c->check_finite;
    for (uint32_t tk = 0u; tk < mt; tk++) {
        float *out_p = out_ptrs[tk];
        const float *yt = y + (size_t)tk * rg_rows;
        for (uint32_t ri = 0u; ri < n_rg; ri++) {
            uint32_t rr = r0 + ri * rg_rows, cnt = (nr - rr < rg_rows) ? (nr - rr) : rg_rows;
            const float *ys = yt + (size_t)ri * rg_floats, *bs = bias ? (bias + rr) : NULL;
            for (uint32_t j = 0u; j < cnt; j++) {
                float v = bs ? (ys[j] + bs[j]) : ys[j];
                if (cf && !ampk_is_finite(v)) return AMPK_ERR_NONFINITE;
                out_p[rr + j] = v;
            }
        }
    }
    return AMPK_OK;
}

#if defined(AMPK_HAVE_V4)
/* Compile-time specialized 4-wide/8-wide tile store loop (zero inner-loop bias or width branches). */
static inline __attribute__((always_inline)) void
matmul_store_tile_rg_v4(float *const *out_ptrs, uint32_t mt, uint32_t r0, uint32_t n_rg,
                        uint32_t rg_rows, const float *y, const float *bias, int has_bias, int is_rg8) {
    size_t rg_floats = (size_t)mt * rg_rows;
    AMPK_NO_UNROLL_VEC for (uint32_t tk = 0u; tk < mt; tk++) {
        float *out_p = out_ptrs[tk];
        size_t yo = (size_t)tk * rg_rows;
        uint32_t rr = r0;
        AMPK_NO_UNROLL_VEC for (uint32_t ri = 0u; ri < n_rg; ri++, rr += rg_rows, yo += rg_floats) {
            ampk_v4f v0 = ampk_v4f_ld(y + yo);
            if (has_bias) v0 = ampk_v4f_add(v0, ampk_v4f_ld(bias + rr));
            ampk_v4f_st(out_p + rr, v0);
            if (is_rg8) {
                ampk_v4f v1 = ampk_v4f_ld(y + yo + 4u);
                if (has_bias) v1 = ampk_v4f_add(v1, ampk_v4f_ld(bias + rr + 4u));
                ampk_v4f_st(out_p + rr + 4u, v1);
            }
        }
    }
}
#endif

/* Batched 4-wide SIMD store of n_rg row-groups x mt tokens x rg_rows rows (tk-outer contiguous writes). */
__attribute__((noinline))
static int matmul_store_tile_rg(const matmul_ctx *c, float *const *out_ptrs, uint32_t mt,
                                uint32_t r0, uint32_t n_rg, uint32_t rg_rows, uint32_t nr, const float *y) {
#if defined(AMPK_HAVE_V4)
    if (__builtin_expect(!c->check_finite && (uint64_t)r0 + (uint64_t)n_rg * rg_rows <= nr &&
                         (rg_rows == 4u || rg_rows == 8u), 1)) {
        const float *bias = c->bias;
        if (!bias) {
            if (rg_rows == 8u) matmul_store_tile_rg_v4(out_ptrs, mt, r0, n_rg, 8u, y, NULL, 0, 1);
            else matmul_store_tile_rg_v4(out_ptrs, mt, r0, n_rg, 4u, y, NULL, 0, 0);
        } else {
            if (rg_rows == 8u) matmul_store_tile_rg_v4(out_ptrs, mt, r0, n_rg, 8u, y, bias, 1, 1);
            else matmul_store_tile_rg_v4(out_ptrs, mt, r0, n_rg, 4u, y, bias, 1, 0);
        }
        return AMPK_OK;
    }
#endif
    return matmul_store_tile_rg_slow(c, out_ptrs, mt, r0, n_rg, rg_rows, nr, y);
}

/* Single-token vectorized store wrapper. */
AMPK_COLD_OP
static int matmul_store_rows(const matmul_ctx *c, float *out_p, uint32_t r0, const float *y, uint32_t cnt) {
    float *ptrs[1] = {out_p};
    return matmul_store_tile_rg(c, ptrs, 1u, r0, 1u, cnt, r0 + cnt, y);
}

/* Cache-tiled F16 MATMUL fast path (0-ULP bit-exact, [begin, end4) multiple of 4):
 * AArch64 uses 4-row x 4-token tiles with 96-token outer blocking; Wasm32 uses 1-row x 6-token tiles. */
AMPK_COLD_OP
static int matmul_f16_4x3_worker(const matmul_ctx *c, uint32_t begin, uint32_t end4) {
    uint32_t k = c->wt.d0;
    size_t w_stride = (size_t)2u * k;
#if defined(__aarch64__)
    const float *bias = c->bias;
    int cf = c->check_finite;
    for (uint32_t tb = 0u; tb < c->n_rows; tb += 96u) {
        uint32_t tb_len = (c->n_rows - tb < 96u) ? (c->n_rows - tb) : 96u;
        const uint8_t *a_blk[96];
        float *out_blk[96];
        matmul_fill_ptrs(c, tb, tb_len, a_blk, out_blk);
        for (uint32_t r = begin; r < end4; r += 4u) {
            const uint8_t *w4 = c->wt.q + (uint64_t)r * w_stride;
            float32x4_t b4 = bias ? vld1q_f32(bias + r) : vdupq_n_f32(0.0f);
            if (r + 4u < end4) for (uint32_t p = 0u; p < 4u; p++) __builtin_prefetch(w4 + (4u + p) * w_stride, 0, 0);
            for (uint32_t t0 = 0u; t0 < tb_len; t0 += 4u) {
                uint32_t mt = (tb_len - t0 < 4u) ? (tb_len - t0) : 4u;
                const float *f_ptrs[4];
                float y16[16];
                for (uint32_t tk = 0u; tk < 4u; tk++) {
                    f_ptrs[tk] = (const float *)(const void *)a_blk[t0 + ((tk < mt) ? tk : 0u)];
                }
                dot_f16_f32_4x4_neon(w4, w_stride, f_ptrs, k, y16);
                if (__builtin_expect(!cf, 1)) {
                    float32x4_t r0 = vld1q_f32(y16), r1 = vld1q_f32(y16 + 4u);
                    float32x4_t r2 = vld1q_f32(y16 + 8u), r3 = vld1q_f32(y16 + 12u);
#define TRN32(fn, a, b) vreinterpretq_f64_f32(fn((a), (b)))
#define TRN64(fn, a, b) vreinterpretq_f32_f64(fn((a), (b)))
                    float64x2_t u0 = TRN32(vtrn1q_f32, r0, r1), u1 = TRN32(vtrn2q_f32, r0, r1);
                    float64x2_t u2 = TRN32(vtrn1q_f32, r2, r3), u3 = TRN32(vtrn2q_f32, r2, r3);
                    float32x4_t col[4] = { TRN64(vtrn1q_f64, u0, u2), TRN64(vtrn1q_f64, u1, u3),
                                           TRN64(vtrn2q_f64, u0, u2), TRN64(vtrn2q_f64, u1, u3) };
#undef TRN32
#undef TRN64
                    for (uint32_t tk = 0u; tk < mt; tk++) {
                        vst1q_f32(out_blk[t0 + tk] + r, bias ? vaddq_f32(col[tk], b4) : col[tk]);
                    }
                } else {
                    for (uint32_t tk = 0u; tk < mt; tk++) {
                        float y4[4] = {y16[tk], y16[4u + tk], y16[8u + tk], y16[12u + tk]};
                        int rc = matmul_store_rows(c, out_blk[t0 + tk], r, y4, 4u);
                        if (rc != AMPK_OK) return rc;
                    }
                }
            }
        }
    }
#elif defined(__wasm_simd128__)
    const float *bias = c->bias;
    int cf = c->check_finite;
    for (uint32_t t0 = 0u; t0 < c->n_rows; t0 += 6u) {
        uint32_t mt = (c->n_rows - t0 < 6u) ? (c->n_rows - t0) : 6u;
        const uint8_t *a_raw[6];
        float *out_ptrs[6];
        const float *f_ptrs[6];
        matmul_fill_ptrs(c, t0, mt, a_raw, out_ptrs);
        for (uint32_t tk = 0u; tk < 6u; tk++) f_ptrs[tk] = (const float *)(const void *)a_raw[(tk < mt) ? tk : 0u];
        for (uint32_t r = begin; r < end4; r++) {
            const uint8_t *wr = c->wt.q + (uint64_t)r * w_stride;
            float y6[6], br = bias ? bias[r] : 0.0f;
            if (mt >= 3u) f16_1x6_body_wasm(wr, f_ptrs, k, y6);
            else if (mt == 1u) y6[0] = text_dot_f16_f32(wr, f_ptrs[0], k);
            else ampk_dot_f16_f32_mt(wr, f_ptrs, mt, k, y6);
            for (uint32_t tk = 0u; tk < mt; tk++) {
                float v = bias ? (y6[tk] + br) : y6[tk];
                if (__builtin_expect(cf && !ampk_is_finite(v), 0)) return AMPK_ERR_NONFINITE;
                out_ptrs[tk][r] = v;
            }
        }
    }
#else
    for (uint32_t r = begin; r < end4; r += 4u) {
        const uint8_t *w4 = c->wt.q + (uint64_t)r * w_stride;
        for (uint32_t t0 = 0u; t0 < c->n_rows; t0 += 3u) {
            uint32_t mt = (c->n_rows - t0 < 3u) ? (c->n_rows - t0) : 3u;
            const uint8_t *a_raw[3];
            float *out_ptrs[3], y12[12];
            const float *f_ptrs[3];
            matmul_fill_ptrs(c, t0, mt, a_raw, out_ptrs);
            for (uint32_t tk = 0u; tk < mt; tk++) f_ptrs[tk] = (const float *)(const void *)a_raw[tk];
            if (mt == 3u) ampk_dot_f16_f32_4x3(w4, w_stride, f_ptrs, k, y12);
            else for (uint32_t ri = 0u; ri < 4u; ri++) {
                const uint8_t *wr = w4 + (uint64_t)ri * w_stride;
                if (mt == 1u) y12[ri] = text_dot_f16_f32(wr, f_ptrs[0], k);
                else ampk_dot_f16_f32_mt(wr, f_ptrs, mt, k, y12 + ri * mt);
            }
            for (uint32_t tk = 0u; tk < mt; tk++) {
                float y4[4] = {y12[tk], y12[mt + tk], y12[2u * mt + tk], y12[3u * mt + tk]};
                int rc = matmul_store_rows(c, out_ptrs[tk], r, y4, 4u);
                if (rc != AMPK_OK) return rc;
            }
        }
    }
#endif
    return AMPK_OK;
}

/* 4-row strided Q4_K / Q6_K MATMUL fast path (0-ULP bit-exact, [begin, end4) multiple of 4).
 * Batches up to 16 row-groups (64 rows) x up to 8 tokens (<= 512 floats) across decode & prefill. */
AMPK_COLD_OP
static int matmul_qk_4r_worker(const matmul_ctx *c, uint32_t tid, uint32_t begin, uint32_t end4, ampk_dot_qk_4r_fn fn) {
    qk_params qp;
    matmul_qk_params(&c->wt, &qp);
    for (uint32_t t0 = 0u; t0 < c->n_rows; t0 += 8u) {
        uint32_t step = (c->n_rows - t0 < 8u) ? (c->n_rows - t0) : 8u;
        const uint8_t *a_ptrs[8];
        float *out_ptrs[8];
        matmul_fill_ptrs(c, t0, step, a_ptrs, out_ptrs);
        for (uint32_t r = begin; r < end4; r += 64u) {
            uint32_t n_rg = ((end4 - r) < 64u) ? ((end4 - r) / 4u) : 16u;
            float y512[512];
            if (t0 == 0u && r == begin) matmul_probe_sp(c, tid, &y512[0]);
            fn(qp.hb + (uint64_t)r * qp.h_rs, qp.hs, qp.h_rs, qp.qb + (uint64_t)r * qp.q_rs, qp.qs, qp.q_rs,
               n_rg, a_ptrs, step, qp.nb256, y512);
            int rc = matmul_store_tile_rg(c, out_ptrs, step, r, n_rg, 4u, c->wt.rows, y512);
            if (rc != AMPK_OK) return rc;
        }
    }
    return AMPK_OK;
}

/* Row-outer helper for Layout 0/3 (F32, F16, Q8_0, Q4_0, Q4_K, Q6_K) keeping weight rows L1-hot. */
AMPK_COLD_OP
static int matmul_rows_worker(const matmul_ctx *c, uint32_t tid, uint32_t begin, uint32_t end) {
    const ampk_tier *tier = c->m->tier;
    uint32_t k = c->wt.d0, nb32 = k / 32u, dt = c->wt.dt, r = begin;
    if (end - begin >= 4u) {
        uint32_t end4 = begin + ((end - begin) & ~3u);
        ampk_dot_qk_4r_fn qk_fn = (dt == AMPK_DT_Q4_K) ? tier->dot_q4_k_4r :
                                  ((dt == AMPK_DT_Q6_K) ? tier->dot_q6_k_4r : NULL);
        int rc = AMPK_OK;
        if (dt == AMPK_DT_F16 && c->n_rows >= 3u) { rc = matmul_f16_4x3_worker(c, begin, end4); r = end4; }
        else if (qk_fn) { rc = matmul_qk_4r_worker(c, tid, begin, end4, qk_fn); r = end4; }
        else if ((dt == AMPK_DT_Q8_0 && tier->dot_q8_0_4r)
#if defined(__aarch64__)
                 || (dt == AMPK_DT_F16 && c->n_rows == 1u)
#endif
        ) {
            size_t w_rs = (dt == AMPK_DT_F16) ? ((size_t)2u * k) : ((size_t)nb32 * AMPK_Q8_0_BYTES);
            for (uint32_t ri = begin; ri < end4; ri += 4u) {
                const uint8_t *wr = c->wt.q + (uint64_t)ri * w_rs;
                for (uint32_t tk = 0u; tk < c->n_rows; tk++) {
                    const uint8_t *a_raw[1];
                    float *o_p[1], y4[4];
                    matmul_fill_ptrs(c, tk, 1u, a_raw, o_p);
#if defined(__aarch64__)
                    if (dt == AMPK_DT_F16) dot_f16_f32_4x1_neon(wr, w_rs, (const float *)(const void *)a_raw[0], k, y4);
                    else
#endif
                    tier->dot_q8_0_4r(wr, w_rs, a_raw[0], nb32, y4);
                    rc = matmul_store_rows(c, o_p[0], ri, y4, 4u);
                    if (rc != AMPK_OK) return rc;
                }
            }
            r = end4;
        }
        if (rc != AMPK_OK) return rc;
    }
    qk_params qp = {0};
    if (r < end && (dt == AMPK_DT_Q4_K || dt == AMPK_DT_Q6_K)) matmul_qk_params(&c->wt, &qp);
    for (; r < end; r++) {
        for (uint32_t t0 = 0u; t0 < c->n_rows; t0 += 4u) {
            uint32_t mt = (c->n_rows - t0 < 4u) ? (c->n_rows - t0) : 4u;
            const uint8_t *a_ptrs[4];
            float *out_ptrs[4], y4[4];
            const float *f_ptrs[4];
            matmul_fill_ptrs(c, t0, mt, a_ptrs, out_ptrs);
            for (uint32_t tk = 0u; tk < mt; tk++) f_ptrs[tk] = (const float *)(const void *)a_ptrs[tk];
            if (dt == AMPK_DT_F32) {
                const float *wr = (const float *)(const void *)(c->wt.q + (uint64_t)r * 4u * k);
                if (mt == 1u) y4[0] = tier->dot_f32(wr, f_ptrs[0], k);
                else ampk_dot_f32_mt(wr, f_ptrs, mt, k, y4);
            } else if (dt == AMPK_DT_F16) {
                const uint8_t *wr = c->wt.q + (uint64_t)r * 2u * k;
                if (mt == 1u) y4[0] = text_dot_f16_f32(wr, f_ptrs[0], k);
                else ampk_dot_f16_f32_mt(wr, f_ptrs, mt, k, y4);
            } else if (dt == AMPK_DT_Q4_K || dt == AMPK_DT_Q6_K) {
                ampk_dot_qk_mt_fn fn = (dt == AMPK_DT_Q4_K) ? tier->dot_q4_k_mt : tier->dot_q6_k_mt;
                fn(qp.hb + (uint64_t)r * qp.h_rs, qp.hs, qp.qb + (uint64_t)r * qp.q_rs, qp.qs,
                   a_ptrs, mt, qp.nb256, y4);
            } else if (dt == AMPK_DT_Q8_0 || dt == AMPK_DT_Q4_0) {
                int is_q8 = (dt == AMPK_DT_Q8_0);
                const uint8_t *wb = c->wt.q + (uint64_t)r * nb32 * (is_q8 ? AMPK_Q8_0_BYTES : AMPK_Q4_0_BYTES);
                ampk_dot_qa8_fn fn = is_q8 ? tier->dot_q8_0 : tier->dot_q4_0;
                for (uint32_t tk = 0u; tk < mt; tk++) y4[tk] = fn(wb, a_ptrs[tk], nb32);
            } else return AMPK_ERR_UNSUPPORTED;
            int rc = matmul_store_tile_rg(c, out_ptrs, mt, r, 1u, 1u, r + 1u, y4);
            if (rc != AMPK_OK) return rc;
        }
    }
    return AMPK_OK;
}

/* True when a matrix dispatches work items in 4-row groups (L1, F16, or 4r Q8_0/Q4_K/Q6_K). */
static inline int matmul_is_4r(const ampk_tier *tier, uint32_t layout, uint32_t dt) {
    return layout == AMPK_LAYOUT_I4 || dt == AMPK_DT_F16 ||
           (layout == AMPK_LAYOUT_GGUF && dt == AMPK_DT_Q8_0 && tier->dot_q8_0_4r) ||
           (dt == AMPK_DT_Q4_K && tier->dot_q4_k_4r) || (dt == AMPK_DT_Q6_K && tier->dot_q6_k_4r);
}

/* Compute one row-group item (1 row for layout 0/3, 4 rows for layout 1/4r, 8 rows for layout 2). */
AMPK_COLD_OP
static int matmul_worker(void *p, uint32_t tid, uint32_t begin, uint32_t end) {
    const matmul_ctx *c = (const matmul_ctx *)p;
    const ampk_tier *tier = c->m->tier;
    uint32_t k = c->wt.d0, nr = c->wt.rows, nb32 = k / 32u, lay = c->wt.layout;
    if (lay == AMPK_LAYOUT_I8 || lay == AMPK_LAYOUT_I4) {
        uint32_t rf = (lay == AMPK_LAYOUT_I8) ? 8u : 4u, t0 = 0u;
        int is_q8 = (c->wt.dt == AMPK_DT_Q8_0);
        uint64_t q_rg_bytes = (uint64_t)nb32 * rf * (is_q8 ? 32u : 16u), s_rg_bytes = (uint64_t)nb32 * rf * 2u;
        if (lay == AMPK_LAYOUT_I8 && is_q8 && tier->dot_q8_0_l2_rg && c->n_rows >= 4u) {
            float y512[512];
            const uint8_t *a_ptrs[8];
            float *out_ptrs[8];
#if defined(__wasm__)
            uint32_t tm_start = 4u;
#else
            uint32_t tm_start = 8u;
#endif
            for (uint32_t tm = tm_start; tm >= 4u; tm >>= 1) {
                uint32_t t_end = c->n_rows & ~(tm - 1u);
                if (t0 >= t_end) continue;
                uint32_t rg_step = (tm == 4u && nb32 <= 32u) ? 16u : 8u;
                for (uint32_t rg = begin; rg < end; rg += rg_step) {
                    uint32_t n_rg = (end - rg < rg_step) ? (end - rg) : rg_step;
                    const uint8_t *wqb = c->wt.q + (uint64_t)rg * q_rg_bytes;
                    const uint8_t *wsb = c->wt.s + (uint64_t)rg * s_rg_bytes;
                    for (uint32_t tk0 = t0; tk0 < t_end; tk0 += tm) {
                        matmul_fill_ptrs(c, tk0, tm, a_ptrs, out_ptrs);
                        if (rg == begin && tk0 == 0u) matmul_probe_sp(c, tid, &y512[0]);
                        tier->dot_q8_0_l2_rg(wqb, wsb, (size_t)q_rg_bytes, (size_t)s_rg_bytes,
                                             n_rg, a_ptrs, tm, nb32, y512);
                        int rc = matmul_store_tile_rg(c, out_ptrs, tm, rg * 8u, n_rg, 8u, nr, y512);
                        if (rc != AMPK_OK) return rc;
                    }
                }
                t0 = t_end;
            }
        }
        if (lay == AMPK_LAYOUT_I4) {
            for (uint32_t rg = begin; rg < end; rg++) {
                const uint8_t *wq = c->wt.q + (uint64_t)rg * q_rg_bytes, *ws = c->wt.s + (uint64_t)rg * s_rg_bytes;
                uint32_t r0 = rg * 4u, cnt = (nr - r0 < 4u) ? (nr - r0) : 4u;
                for (uint32_t tk = 0u; tk < c->n_rows; tk += 4u) {
                    uint32_t mt = (c->n_rows - tk < 4u) ? (c->n_rows - tk) : 4u;
                    const uint8_t *a_ptrs[4];
                    float *out_ptrs[4], y16[16];
                    matmul_fill_ptrs(c, tk, mt, a_ptrs, out_ptrs);
                    if (mt == 1u) (is_q8 ? tier->dot_q8_0_l1 : tier->dot_q4_0_l1)(wq, ws, a_ptrs[0], nb32, y16);
                    else (is_q8 ? tier->dot_q8_0_l1_mt : tier->dot_q4_0_l1_mt)(wq, ws, a_ptrs, mt, nb32, y16);
                    int rc = matmul_store_tile_rg(c, out_ptrs, mt, r0, 1u, 4u, r0 + cnt, y16);
                    if (rc != AMPK_OK) return rc;
                }
            }
            return AMPK_OK;
        }
        for (; t0 < c->n_rows; t0 += 16u) {
            uint32_t mt = (c->n_rows - t0 < 16u) ? (c->n_rows - t0) : 16u;
            const uint8_t *a_ptrs[16];
            float *out_ptrs[16];
            matmul_fill_ptrs(c, t0, mt, a_ptrs, out_ptrs);
            for (uint32_t rg = begin; rg < end; rg++) {
                const uint8_t *wq = c->wt.q + (uint64_t)rg * q_rg_bytes, *ws = c->wt.s + (uint64_t)rg * s_rg_bytes;
                uint32_t r0 = rg * 8u, cnt = (nr - r0 < 8u) ? (nr - r0) : 8u;
                float y128[128];
                (is_q8 ? tier->dot_q8_0_l2 : tier->dot_q4_0_l2)(wq, ws, a_ptrs, mt, nb32, y128);
                int rc = matmul_store_tile_rg(c, out_ptrs, mt, r0, 1u, 8u, r0 + cnt, y128);
                if (rc != AMPK_OK) return rc;
            }
        }
        return AMPK_OK;
    }
    uint32_t s = matmul_is_4r(tier, lay, c->wt.dt) ? 4u : 1u, r1 = end * s;
    return matmul_rows_worker(c, tid, begin * s, (r1 > nr) ? nr : r1);
}

/* Dispatch parallel work through pool (static or dynamic-tail) when multi-threaded, else inline on tid 0. */
AMPK_COLD_OP
static int run_par_impl(const ampk_model *m, uint32_t total, ampk_par_task_fn fn, void *ctx, int dyn) {
    if (total == 0u) return AMPK_OK;
#if !defined(__wasm__)
    ampk_par_run_fn pr = (dyn && m->par_run_dyn) ? m->par_run_dyn : m->par_run;
    if (pr && m->pool && m->eff_threads > 1u && total > 1u) return pr(m->pool, total, fn, ctx);
#else
    (void)m; (void)dyn;
#endif
    return fn(ctx, 0u, 0u, total);
}
AMPK_COLD_OP int ampk_run_par(const ampk_model *m, uint32_t total, ampk_par_task_fn fn, void *ctx) {
    return run_par_impl(m, total, fn, ctx, 0);
}
AMPK_COLD_OP int ampk_run_par_dyn(const ampk_model *m, uint32_t total, ampk_par_task_fn fn, void *ctx) {
    return run_par_impl(m, total, fn, ctx, 1);
}

/* Work-item count for a matrix of rows and layout (row groups of 4 for L1/F16/4r-QK, 8 for L2, else rows). */
AMPK_COLD_OP
static uint32_t matmul_items(const ampk_tier *tier, uint32_t rows, uint32_t layout, uint32_t dt) {
    if (matmul_is_4r(tier, layout, dt)) return (rows + 3u) / 4u;
    return (layout == AMPK_LAYOUT_I8) ? ((rows + 7u) / 8u) : rows;
}

/* Initialize matmul_ctx from validated op operands (shared across native and Wasm32). */
AMPK_COLD_OP
static void matmul_init_ctx(const ampk_model *m, uint32_t fl, const uint32_t *v, uint32_t n, matmul_ctx *c) {
    *c = (matmul_ctx){.m = m, .bias = (fl & AMPK_OPF_BIAS) ? ampk_view_ten_f32(m, v[3]) : NULL,
                      .v_in = v[1], .v_out = v[2], .n_rows = n};
    view_ten(m, v[0], &c->wt);
}

/* Op 6: MATMUL (supports F32, F16, Q8_0, Q4_0, Q4_K, Q6_K across layouts 0..3, optional bias). */
AMPK_COLD_OP
int ampk_op_matmul(const ampk_model *m, uint32_t fl, const uint32_t *v, uint32_t n) {
    matmul_ctx c;
    matmul_init_ctx(m, fl, v, n, &c);
    return run_par(m, matmul_items(m->tier, c.wt.rows, c.wt.layout, c.wt.dt), matmul_worker, &c);
}

#if !defined(__wasm__)
typedef struct { uint64_t base, end, voff; uint32_t bid, stride, row_bytes; } buf_view_span;

/* Resolve exact static-region byte span of a validated buffer view over `n` rows; returns 0 on ambiguity. */
AMPK_COLD_OP
static int resolve_buf_view_span(const ampk_model *m, uint32_t vid, uint32_t n, buf_view_span *out) {
    if (vid >= ampk_le32(m->plan_sec + AMPK_P_VIEWS) || n == 0u) return 0;
    const uint8_t *v = ampk_plan_view(m, vid);
    uint32_t target = ampk_le32(v + AMPK_V_TARGET), mode = ampk_le32(v + AMPK_V_MODE);
    if ((target & AMPK_VIEW_TENSOR) != 0u || target >= ampk_le16(m->memplan_sec + AMPK_MP_BUFFERS)) return 0;
    uint32_t rows = (mode == AMPK_ROWS_N) ? n : ((mode == AMPK_ROWS_ONE && n == 1u) ? 1u :
                    ((mode == AMPK_ROWS_CONST && ampk_le32(v + AMPK_V_ROWS) >= n) ? ampk_le32(v + AMPK_V_ROWS) : 0u));
    uint64_t voff = ampk_le64(v + AMPK_V_OFFSET), span = 0u, vend = 0u, base = 0u, end = 0u;
    uint32_t stride = ampk_le32(v + AMPK_V_STRIDE), rb = ampk_le32(v + AMPK_V_ROW_BYTES);
    if (rows == 0u || rb == 0u || (rows > 1u && stride == 0u)) return 0;
    const uint8_t *b = m->memplan_sec + AMPK_MEMPLAN_HEADER + 32ull * target;
    if (!ampk_add48((uint64_t)(rows - 1u) * (uint64_t)stride, rb, &span) || !ampk_add48(voff, span, &vend) ||
        vend > ampk_le64(b + AMPK_B_SIZE) || !ampk_add48(ampk_le64(b + AMPK_B_OFFSET), voff, &base) ||
        !ampk_add48(base, span, &end)) return 0;
    *out = (buf_view_span){base, end, voff, target, stride, rb};
    return 1;
}

/* Conservative byte-disjointness predicate for two buffer views in Region 2. */
AMPK_COLD_OP
static int views_disjoint(const buf_view_span *a, const buf_view_span *b) {
    if (a->end <= b->base || b->end <= a->base) return 1;
    if (a->bid == b->bid && a->stride == b->stride && a->stride != 0u) {
        uint64_t ae = a->voff + a->row_bytes, be = b->voff + b->row_bytes;
        if (ae <= (uint64_t)a->stride && be <= (uint64_t)b->stride && (ae <= b->voff || be <= a->voff)) return 1;
    }
    return 0;
}

typedef struct { matmul_ctx ops[3]; uint32_t items[3]; uint32_t count; } matmul_fused_ctx;

/* Parallel worker spanning up to 3 independent consecutive MATMUL ops sharing one read-only input. */
AMPK_COLD_OP
static int matmul_fused_worker(void *p, uint32_t tid, uint32_t begin, uint32_t end) {
    const matmul_fused_ctx *fc = (const matmul_fused_ctx *)p;
    for (uint32_t k = 0u, off = 0u; k < fc->count; off += fc->items[k++]) {
        uint32_t it = fc->items[k];
        if (end > off && begin < off + it) {
            uint32_t lo = (begin > off) ? (begin - off) : 0u, hi = (end < off + it) ? (end - off) : it;
            int rc = matmul_worker((void *)&fc->ops[k], tid, lo, hi);
            if (rc != AMPK_OK) return rc;
        }
    }
    return AMPK_OK;
}

/* Validate output buffer span for a candidate fused MATMUL op against input and prior outputs. */
AMPK_COLD_OP
static int matmul_check_out_span(const ampk_model *m, uint32_t vid, uint32_t n, uint32_t rows,
                                 const buf_view_span *in_sp, const buf_view_span *prev, uint32_t n_prev,
                                 buf_view_span *out_sp) {
    if (!resolve_buf_view_span(m, vid, n, out_sp) || (uint64_t)out_sp->row_bytes < (uint64_t)rows * 4u ||
        !views_disjoint(in_sp, out_sp)) return 0;
    for (uint32_t p = 0u; p < n_prev; p++) if (!views_disjoint(&prev[p], out_sp)) return 0;
    return 1;
}

/* Peephole-fuse up to 3 consecutive independent MATMUL ops sharing exact input view v[1] (e.g. Q+K+V,
 * Gate+Up) into a single thread-pool dispatch when multi-threaded, failing closed on any overlap ambiguity. */
AMPK_COLD_OP
static int exec_matmul_step_fused(const ampk_model *m, const uint8_t *ops_base, uint32_t *idx_io,
                                  uint32_t fl0, const uint32_t *v0, uint32_t n) {
    matmul_fused_ctx fc;
    matmul_init_ctx(m, fl0, v0, n, &fc.ops[0]);
    fc.items[0] = matmul_items(m->tier, fc.ops[0].wt.rows, fc.ops[0].wt.layout, fc.ops[0].wt.dt);
    fc.count = 1u;
    uint32_t total = fc.items[0], idx = *idx_io;
    buf_view_span in_sp, out_sp[3];
    if (m->eff_threads > 1u && m->par_run && m->pool && resolve_buf_view_span(m, v0[1], n, &in_sp) &&
        matmul_check_out_span(m, v0[2], n, fc.ops[0].wt.rows, &in_sp, NULL, 0u, &out_sp[0])) {
        for (uint32_t k = 1u; k < 3u && idx + k < m->step_op_count; k++) {
            ampk_op_rec rk;
            ampk_decode_op_rec(ops_base + 64ull * (m->step_first_op + idx + k), &rk);
            if (rk.op != AMPK_OP_MATMUL || rk.v[1] != v0[1]) break;
            matmul_ctx *ck = &fc.ops[fc.count];
            matmul_init_ctx(m, rk.fl, rk.v, n, ck);
            if (!matmul_check_out_span(m, rk.v[2], n, ck->wt.rows, &in_sp, out_sp, fc.count, &out_sp[fc.count])) break;
            uint32_t itk = matmul_items(m->tier, ck->wt.rows, ck->wt.layout, ck->wt.dt);
            if (itk > UINT32_MAX - total) break;
            fc.items[fc.count++] = itk; total += itk;
        }
    }
    if (fc.count > 1u) { *idx_io = idx + fc.count - 1u; return run_par(m, total, matmul_fused_worker, &fc); }
    return run_par(m, fc.items[0], matmul_worker, &fc.ops[0]);
}
#endif

/* Unified cold scalar fallback for GELU (kind 0=erf, 1=tanh, 2=quick) and SiLU/SwiGLU (kind 3). */
AMPK_COLD_OP
static int text_act_scalar_n(const float *x, const float *up, float *dst, uint32_t count, uint32_t kind) {
    for (uint32_t k = 0u; k < count; k++) {
        float xv = x[k];
        if (!ampk_is_finite(xv)) return AMPK_ERR_NONFINITE;
        if (kind >= 2u) {
            float arg = (kind == 2u) ? (1.702f * xv) : xv;
            if (kind == 2u && !ampk_is_finite(arg)) return AMPK_ERR_NONFINITE;
            float ys = xv * text_sigmoid_scalar(arg);
            if (up) {
                float uv = up[k];
                if (!ampk_is_finite(uv)) return AMPK_ERR_NONFINITE;
                ys = ys * uv;
            }
            dst[k] = ys;
            continue;
        }
        int is_tanh = (kind == 1u);
        float arg = is_tanh ? (0.7978845608f * (xv + 0.044715f * ((xv * xv) * xv))) : (xv * 0.7071067811865475f);
        if (!ampk_is_finite(arg)) return AMPK_ERR_NONFINITE;
        uint32_t ua = ampk_f32_bits(arg);
        float ax = ampk_bits_f32(ua & 0x7FFFFFFFu), y;
        if (ax >= (is_tanh ? 9.0109138f : 4.0f)) y = 1.0f;
        else if (is_tanh) { float e2 = text_exp_scalar(-2.0f * ax); y = (1.0f - e2) / (1.0f + e2); }
        else {
            float t = 1.0f / (1.0f + 0.3275911f * ax), p = 1.061405429f;
            p = p * t - 1.453152027f; p = p * t + 1.421413741f;
            p = p * t - 0.284496736f; p = p * t + 0.254829592f;
            y = 1.0f - (p * t) * text_exp_scalar(-(ax * ax));
        }
        dst[k] = 0.5f * xv * (1.0f + ((ua & 0x80000000u) ? -y : y));
    }
    return AMPK_OK;
}

/* Compact 4-wide SIMD 0-ULP SiLU (up==NULL, quick=0), SwiGLU (up!=NULL, quick=0), and GELU-quick (quick=1). */
#if defined(__wasm_simd128__)
AMPK_COLD_OP
#else
__attribute__((noinline))
#endif
static int exec_silu_swiglu_row(const float *gate, const float *up, float *dst, uint32_t n, int quick) {
    uint32_t j = 0u, kind = quick ? 2u : 3u;
#if defined(AMPK_HAVE_V4)
    const ampk_v4u abs_m = ampk_v4u_splat(0x7FFFFFFFu);
    const ampk_v4u lim_g = ampk_v4u_splat(0x42AE0000u), lim_u = ampk_v4u_splat(0x7F800000u);
    const ampk_v4f vsc = ampk_v4f_splat(1.702f);
    for (; j + 4u <= n; j += 4u) {
        ampk_v4f vg = ampk_v4f_ld(gate + j), vu = up ? ampk_v4f_ld(up + j) : ampk_v4f_splat(1.0f);
        ampk_v4f arg = quick ? ampk_v4f_mul(vg, vsc) : vg;
        ampk_v4u bad = ampk_v4u_ge(ampk_v4u_and(ampk_v4f_bits(arg), abs_m), lim_g);
        if (up) bad = ampk_v4u_or(bad, ampk_v4u_ge(ampk_v4u_and(ampk_v4f_bits(vu), abs_m), lim_u));
        if (__builtin_expect(ampk_v4u_any(bad), 0)) {
            int rc = text_act_scalar_n(gate + j, up ? (up + j) : NULL, dst + j, 4u, kind);
            if (rc != AMPK_OK) return rc;
            continue;
        }
#if defined(__wasm_simd128__)
        ampk_v4f ys = ampk_v4f_mul(vg, text_sigmoid_f32x4_fast(arg));
#else
        ampk_v4f ys = ampk_v4f_mul(vg, ampk_sigmoid_f32x4_fast(arg));
#endif
        if (up) ys = ampk_v4f_mul(ys, vu);
        ampk_v4f_st(dst + j, ys);
    }
#endif
    return (j < n) ? text_act_scalar_n(gate + j, up ? (up + j) : NULL, dst + j, n - j, kind) : AMPK_OK;
}

/* Compile-time specialized 4-wide SIMD 0-ULP GELU erf (is_tanh==0) / tanh (is_tanh==1) row evaluator. */
static inline __attribute__((always_inline)) int
exec_gelu_erf_tanh_row(const float *x, float *dst, uint32_t n, const int is_tanh) {
    uint32_t j = 0u, variant = is_tanh ? 1u : 0u;
#if defined(AMPK_HAVE_V4)
#define V4F(v) ampk_v4f_splat(v)
    const ampk_v4u abs_m = ampk_v4u_splat(0x7FFFFFFFu), sgn_m = ampk_v4u_splat(0x80000000u);
    const ampk_v4u inf_u = ampk_v4u_splat(0x7F800000u);
    const ampk_v4f one = V4F(1.0f), half = V4F(0.5f), zero = V4F(0.0f), sat_lim = V4F(is_tanh ? 9.0109138f : 4.0f);
    for (; j + 4u <= n; j += 4u) {
        ampk_v4f vx = ampk_v4f_ld(x + j);
        ampk_v4f arg = is_tanh
            ? ampk_v4f_mul(ampk_v4f_add(vx, ampk_v4f_mul(ampk_v4f_mul(ampk_v4f_mul(vx, vx), vx), V4F(0.044715f))),
                           V4F(0.7978845608f))
            : ampk_v4f_mul(vx, V4F(0.7071067811865475f));
        ampk_v4u ux = ampk_v4u_and(ampk_v4f_bits(vx), abs_m), ua = ampk_v4f_bits(arg), ax_u = ampk_v4u_and(ua, abs_m);
        if (__builtin_expect(ampk_v4u_any(ampk_v4u_or(ampk_v4u_ge(ux, inf_u), ampk_v4u_ge(ax_u, inf_u))), 0)) {
            int rc = text_act_scalar_n(x + j, NULL, dst + j, 4u, variant);
            if (rc != AMPK_OK) return rc;
            continue;
        }
        ampk_v4f ax_raw = ampk_v4u_f32(ax_u);
        ampk_v4u sat = ampk_v4f_ge(ax_raw, sat_lim);
        ampk_v4f ax = ampk_v4f_bsl(sat, zero, ax_raw), y;
        if (is_tanh) {
            ampk_v4f e2 = text_exp_f32x4_fast(ampk_v4f_mul(ax, V4F(-2.0f)));
            y = ampk_v4f_bsl(sat, one, ampk_v4f_div(ampk_v4f_sub(one, e2), ampk_v4f_add(one, e2)));
        } else {
            ampk_v4f t = ampk_v4f_div(one, ampk_v4f_add(one, ampk_v4f_mul(ax, V4F(0.3275911f))));
            ampk_v4f p = ampk_v4f_sub(ampk_v4f_mul(V4F(1.061405429f), t), V4F(1.453152027f));
            p = ampk_v4f_add(ampk_v4f_mul(p, t), V4F(1.421413741f));
            p = ampk_v4f_sub(ampk_v4f_mul(p, t), V4F(0.284496736f));
            p = ampk_v4f_add(ampk_v4f_mul(p, t), V4F(0.254829592f));
            ampk_v4f e = text_exp_f32x4_fast(ampk_v4f_neg(ampk_v4f_mul(ax, ax)));
            y = ampk_v4f_bsl(sat, one, ampk_v4f_sub(one, ampk_v4f_mul(ampk_v4f_mul(p, t), e)));
        }
        ampk_v4f tv = ampk_v4u_f32(ampk_v4u_xor(ampk_v4f_bits(y), ampk_v4u_and(ua, sgn_m)));
        ampk_v4f_st(dst + j, ampk_v4f_mul(ampk_v4f_mul(half, vx), ampk_v4f_add(one, tv)));
    }
#undef V4F
#endif
    return (j < n) ? text_act_scalar_n(x + j, NULL, dst + j, n - j, variant) : AMPK_OK;
}

/* Unified 4-wide SIMD 0-ULP GELU row evaluator (variant 0=erf, 1=tanh, 2=quick). */
AMPK_COLD_OP
static int exec_gelu_row(const float *x, float *dst, uint32_t n, uint32_t variant) {
    if (variant == 2u) return exec_silu_swiglu_row(x, NULL, dst, n, 1);
    return (variant == 1u) ? exec_gelu_erf_tanh_row(x, dst, n, 1) : exec_gelu_erf_tanh_row(x, dst, n, 0);
}

typedef struct { const ampk_model *m; const float *in; uint8_t *dst; uint32_t dim; int quant32; } swiglu_blk_ctx;

AMPK_COLD_OP
static int swiglu_blk_worker(void *p, uint32_t tid, uint32_t begin, uint32_t end) {
    (void)tid;
    const swiglu_blk_ctx *c = (const swiglu_blk_ctx *)p;
    uint32_t bsz = c->quant32 ? 32u : 256u, obytes = c->quant32 ? AMPK_A8_32_BYTES : AMPK_A8_256_BYTES;
    for (uint32_t blk = begin; blk < end; blk++) {
        float tmp[256];
        const float *in_b = c->in + (uint64_t)bsz * blk;
        int rc = exec_silu_swiglu_row(in_b, in_b + c->dim, tmp, bsz, 0);
        if (rc != AMPK_OK) return rc;
        rc = text_quant_a8(c->m, tmp, bsz, c->dst + (uint64_t)blk * obytes, c->quant32);
        if (rc != AMPK_OK) return rc;
    }
    return AMPK_OK;
}

/* Rotate one head vector `src` of length `hd` into `dst` (may alias `src`) using RoPE mode
 * AMPK_ROPE_NORMAL (1: interleaved pairs) or AMPK_ROPE_NEOX (2: half-split). */
AMPK_COLD_OP
static void rope_head(const float *src, float *dst, const float *cos_r, const float *sin_r,
                      uint32_t hd, uint32_t mode) {
    ampk_rope_head_f32(src, dst, cos_r, sin_r, hd, mode);
}

/* Write one KV head row `src` (length hd) into Region 3 or ENCODER_KV at `dst` in F16 or Q8_0
 * (Section 5.7 check point 4). Note on error-path partial writes: when kv_fmt == AMPK_DT_F16
 * encounters a non-finite or overflow element, ampk_store_f16_row may have written valid prefix
 * elements/4-lane blocks to the uncommitted row at `dst` before returning AMPK_ERR_NONFINITE;
 * this is unobservable because STEP poisons the model with committed_pos unchanged (Section 7.2)
 * and Whisper audio_encode invalidates encoder_kv via fail_audio_encode_reset. */
AMPK_COLD_OP
int ampk_store_kv_row(const ampk_model *m, const float *src, uint8_t *dst, uint32_t hd, uint32_t kv_fmt) {
    if (kv_fmt == AMPK_DT_F16) return ampk_store_f16_row(src, dst, hd);
    for (uint32_t j = 0; j < hd; j++) if (!ampk_is_finite(src[j])) return AMPK_ERR_NONFINITE;
    uint8_t a8[8u * AMPK_A8_32_BYTES]; /* hd <= 256 => at most 8 blocks */
    int rc = m->tier->quant_a8_32(src, hd, a8);
    if (rc != AMPK_OK) return rc;
    for (uint32_t b = 0; b < hd / 32u; b++) {
        const uint8_t *ab = a8 + (uint64_t)b * AMPK_A8_32_BYTES;
        uint8_t *qb = dst + (uint64_t)b * AMPK_Q8_0_BYTES;
        qb[0] = ab[0]; qb[1] = ab[1]; AMPK_MEMCPY(qb + 2u, ab + 4u, 32u);
    }
    return AMPK_OK;
}

typedef struct {
    const ampk_model *m; uint32_t op, fl, v0, v1, v2, i0, i1, pos; const float *t0, *t1;
} row_op_ctx;

/* Unified parallel row worker for QUANT_A8, ADD, MUL, SILU, SWIGLU, GELU, POS_EMBED, ROPE, and KV_WRITE
 * (4-wide SIMD, 0-ULP bit-exact across 1..N threads). */
AMPK_COLD_OP
static int row_op_worker(void *p, uint32_t tid, uint32_t begin, uint32_t end) {
    (void)tid;
    const row_op_ctx *c = (const row_op_ctx *)p;
    const ampk_model *m = c->m;
    uint32_t emb = (c->op == AMPK_OP_POS_EMBED) ? ampk_meta32(&m->pi, AMPK_M_EMBED) : 0u;
    uint32_t hd = (c->op == AMPK_OP_ROPE || c->op == AMPK_OP_KV_WRITE) ? ampk_meta32(&m->pi, AMPK_M_HEAD_DIM) : 0u;
    uint32_t kvh = (c->op == AMPK_OP_KV_WRITE) ? ampk_meta32(&m->pi, AMPK_M_KV_HEADS) : 0u;
    uint32_t kv_fmt = (c->op == AMPK_OP_KV_WRITE) ? ampk_meta32(&m->pi, AMPK_M_KV_FORMAT) : 0u;
    uint32_t rope_mode = (c->op == AMPK_OP_KV_WRITE) ? ampk_meta32(&m->pi, AMPK_M_ROPE_MODE) : c->i1;
    uint8_t *k_layer = (c->op == AMPK_OP_KV_WRITE) ? (m->r3_kv + (uint64_t)c->i0 * m->lay.kv_layer_stride) : NULL;
    uint8_t *v_layer = k_layer ? (k_layer + m->lay.kv_side_stride) : NULL;
    for (uint32_t r = begin; r < end; r++) {
        float *x = view_f32_row(m, c->v0, r);
        const float *cr = c->t1 ? (c->t0 + (uint64_t)(c->pos + r) * (hd / 2u)) : NULL;
        const float *sr = c->t1 ? (c->t1 + (uint64_t)(c->pos + r) * (hd / 2u)) : NULL;
        int rc = AMPK_OK;
        if (c->op == AMPK_OP_QUANT_A8) {
            rc = text_quant_a8(m, x, c->i0, view_buf_row(m, c->v1, r), (c->fl & AMPK_OPF_QUANT_A8_32) != 0u);
        } else if (c->op == AMPK_OP_ADD || c->op == AMPK_OP_POS_EMBED) {
            const float *b = (c->op == AMPK_OP_ADD) ? view_f32_row(m, c->v1, r)
                                                    : (c->t0 + (uint64_t)(c->pos + r) * emb);
            ampk_add_row_f32(x, b, view_f32_row(m, c->v2, r), (c->op == AMPK_OP_ADD) ? c->i0 : emb);
        } else if (c->op == AMPK_OP_MUL) {
            ampk_mul_row_f32(x, view_f32_row(m, c->v1, r), view_f32_row(m, c->v2, r), c->i0);
        } else if (c->op == AMPK_OP_SILU) {
            rc = exec_silu_swiglu_row(x, NULL, view_f32_row(m, c->v1, r), c->i0, 0);
        } else if (c->op == AMPK_OP_GELU) {
            rc = exec_gelu_row(x, view_f32_row(m, c->v1, r), c->i0, c->i1);
        } else if (c->op == AMPK_OP_SWIGLU) {
            int q32 = (c->fl & AMPK_OPF_QUANT_A8_32) != 0u, q256 = (c->fl & AMPK_OPF_QUANT_A8_256) != 0u;
            uint8_t *dst = view_buf_row(m, c->v1, r);
            if (!q32 && !q256) rc = exec_silu_swiglu_row(x, x + c->i0, (float *)(void *)dst, c->i0, 0);
            else {
                swiglu_blk_ctx sc = {m, x, dst, c->i0, q32};
                rc = swiglu_blk_worker(&sc, 0u, 0u, c->i0 / (q32 ? 32u : 256u));
            }
        } else if (c->op == AMPK_OP_ROPE) {
            for (uint32_t h = 0u; h < c->i0; h++) {
                float *hp = x + (uint64_t)h * hd;
                rope_head(hp, hp, cr, sr, hd, rope_mode);
            }
        } else if (c->op == AMPK_OP_KV_WRITE) {
            const float *vrow = view_f32_row(m, c->v1, r);
            for (uint32_t h = 0u; h < kvh; h++) {
                const float *kp = x + (uint64_t)h * hd;
                float krot[256];
                if (cr) { rope_head(kp, krot, cr, sr, hd, rope_mode); kp = krot; }
                uint64_t off = (uint64_t)h * m->lay.kv_head_stride + (uint64_t)(c->pos + r) * m->lay.kv_row_bytes;
                rc = ampk_store_kv_row(m, kp, k_layer + off, hd, kv_fmt);
                if (rc != AMPK_OK) return rc;
                rc = ampk_store_kv_row(m, vrow + (uint64_t)h * hd, v_layer + off, hd, kv_fmt);
                if (rc != AMPK_OK) return rc;
            }
        } else return AMPK_ERR_UNSUPPORTED;
        if (rc != AMPK_OK) return rc;
    }
    return AMPK_OK;
}

/* Op 5: QUANT_A8 (A8_32 or A8_256), parallelized across rows when n >= 2. */
AMPK_COLD_OP
int ampk_op_quant_a8(const ampk_model *m, uint32_t fl, const uint32_t *v, uint32_t dim, uint32_t n) {
    if ((fl & (AMPK_OPF_QUANT_A8_32 | AMPK_OPF_QUANT_A8_256)) == 0u) return AMPK_ERR_UNSUPPORTED;
    row_op_ctx c = {m, AMPK_OP_QUANT_A8, fl, v[0], v[1], 0u, dim, 0u, 0u, NULL, NULL};
    return run_par(m, n, row_op_worker, &c);
}

/* Ops 7..11, 17..19: ADD, MUL, SILU, SWIGLU, GELU, POS_EMBED, ROPE, and KV_WRITE (parallelized across rows,
 * or fused single-row SWIGLU quantization blocks when n == 1 and multi-threaded). */
AMPK_COLD_OP
int ampk_op_elem(const ampk_model *m, uint32_t op, uint32_t fl, const uint32_t *v,
                 uint32_t i0, uint32_t i1, uint32_t pos, uint32_t n) {
#if !defined(__wasm__)
    if (op == AMPK_OP_SWIGLU && n == 1u && m->eff_threads > 1u &&
        ((fl & (AMPK_OPF_QUANT_A8_32 | AMPK_OPF_QUANT_A8_256)) != 0u)) {
        int q32 = (fl & AMPK_OPF_QUANT_A8_32) != 0u;
        uint32_t nb = i0 / (q32 ? 32u : 256u);
        if (nb >= 2u * m->eff_threads) {
            swiglu_blk_ctx sc = {m, view_f32_row(m, v[0], 0u), view_buf_row(m, v[1], 0u), i0, q32};
            return run_par(m, nb, swiglu_blk_worker, &sc);
        }
    }
#endif
    const float *t0 = NULL, *t1 = NULL;
    if (op == AMPK_OP_POS_EMBED) t0 = ampk_view_ten_f32(m, v[1]);
    else if (op == AMPK_OP_ROPE) { t0 = ampk_view_ten_f32(m, v[1]); t1 = ampk_view_ten_f32(m, v[2]); }
    else if (op == AMPK_OP_KV_WRITE && (fl & AMPK_OPF_FUSED_ROPE)) {
        t0 = ampk_view_ten_f32(m, v[2]); t1 = ampk_view_ten_f32(m, v[3]);
    }
    row_op_ctx c = {m, op, fl, v[0], v[1], v[2], i0, i1, pos, t0, t1};
    uint32_t par_min = (op == AMPK_OP_ROPE || op == AMPK_OP_KV_WRITE) ? 4u : 2u;
    return (n >= par_min) ? run_par(m, n, row_op_worker, &c) : row_op_worker(&c, 0u, 0u, n);
}

typedef struct {
    const ampk_model *m; const uint8_t *kv_base;
    uint64_t layer_stride, side_stride, head_stride, row_bytes;
    uint32_t v_q, v_out, layer, pos, n, vis_fixed; int is_causal, by_qhead; float scale;
} attn_ctx;

/* Vectorized 0-ULP multi-head P*V accumulation for Q8_0 KV row: vd = dv * (float)q ONCE per block,
 * then ot[ci*64 + d] += ej[ci] * vd (zero FMA, zero reassociation of ej * dv). */
AMPK_COLD_OP
static void attn_acc_v_q8_0_qc(float *ot, const uint8_t *vp, const float *ej, uint32_t qc, uint32_t nb,
                               const ampk_model *probe_m, uint32_t probe_tid) {
    if (probe_m) attn_probe_leaf_sp(probe_m, probe_tid);
    for (uint32_t b = 0u; b < nb; b++) {
        const uint8_t *vb = vp + (uint64_t)b * AMPK_Q8_0_BYTES;
#if defined(__aarch64__) || defined(__wasm_simd128__)
#if defined(__aarch64__)
        ampk_v4f vdv = ampk_v4f_splat(ampk_neon_f16_to_f32(ampk_load_u16(vb)));
#else
        ampk_v4f vdv = ampk_v4f_splat(text_f16_to_f32(ampk_load_u16(vb)));
#endif
        AMPK_NO_UNROLL for (uint32_t h = 0u; h < 2u; h++) {
            const uint8_t *qp = vb + 2u + h * 16u;
            ampk_v4f vd[4];
#if defined(__aarch64__)
            int8x16_t q16 = vld1q_s8((const int8_t *)qp);
            int16x8_t lo = vmovl_s8(vget_low_s8(q16)), hi = vmovl_s8(vget_high_s8(q16));
            vd[0] = vmulq_f32(vdv, vcvtq_f32_s32(vmovl_s16(vget_low_s16(lo))));
            vd[1] = vmulq_f32(vdv, vcvtq_f32_s32(vmovl_s16(vget_high_s16(lo))));
            vd[2] = vmulq_f32(vdv, vcvtq_f32_s32(vmovl_s16(vget_low_s16(hi))));
            vd[3] = vmulq_f32(vdv, vcvtq_f32_s32(vmovl_s16(vget_high_s16(hi))));
#else
            v128_t q16 = wasm_v128_load(qp);
            v128_t lo = wasm_i16x8_extend_low_i8x16(q16), hi = wasm_i16x8_extend_high_i8x16(q16);
            vd[0] = wasm_f32x4_mul(vdv, wasm_f32x4_convert_i32x4(wasm_i32x4_extend_low_i16x8(lo)));
            vd[1] = wasm_f32x4_mul(vdv, wasm_f32x4_convert_i32x4(wasm_i32x4_extend_high_i16x8(lo)));
            vd[2] = wasm_f32x4_mul(vdv, wasm_f32x4_convert_i32x4(wasm_i32x4_extend_low_i16x8(hi)));
            vd[3] = wasm_f32x4_mul(vdv, wasm_f32x4_convert_i32x4(wasm_i32x4_extend_high_i16x8(hi)));
#endif
            AMPK_NO_UNROLL for (uint32_t ci = 0u; ci < qc; ci++) {
                float *oh = ot + (size_t)ci * 64u + 32u * b + h * 16u;
                ampk_v4f ve = ampk_v4f_splat(ej[ci]);
                for (uint32_t s = 0u; s < 4u; s++) {
                    ampk_v4f_st(oh + s * 4u, ampk_v4f_add(ampk_v4f_ld(oh + s * 4u), ampk_v4f_mul(ve, vd[s])));
                }
            }
        }
#else
        float dv = text_f16_to_f32(ampk_load_u16(vb));
        for (uint32_t k = 0u; k < 32u; k++) {
            float vd = dv * (float)(int8_t)vb[2u + k];
            for (uint32_t ci = 0u; ci < qc; ci++) {
                float *dst = ot + (size_t)ci * 64u + 32u * b + k;
                *dst = *dst + ej[ci] * vd;
            }
        }
#endif
    }
}

/* Score one attention KV tile [t0, t0+tlen) across qc query heads (4-key F16 NEON on AArch64). */
AMPK_COLD_OP
static int attn_qk_tile(const ampk_tier *tier, const uint8_t *k_t0, uint64_t row_bytes,
                        uint32_t kv_fmt, uint32_t hd, uint32_t nb, float scale,
                        const float *const *q_ptrs, const uint8_t *q_a8,
                        uint32_t qc, uint32_t tlen, float *scores, float *m_t) {
    for (uint32_t j = 0u; j < tlen; ) {
        const uint8_t *kp = k_t0 + (uint64_t)j * row_bytes;
        float dots[16];
        uint32_t nj = 1u, dstride = 1u;
#if defined(__aarch64__)
        if (kv_fmt == AMPK_DT_F16 && j + 4u <= tlen && (hd & 7u) == 0u) {
            nj = 4u;
            if (j + 7u < tlen) __builtin_prefetch(kp + 4u * row_bytes, 0, 0);
            if (qc == 1u) dot_f16_f32_4x1_neon(kp, (size_t)row_bytes, q_ptrs[0], hd, dots);
            else { dot_f16_f32_4x4_neon(kp, (size_t)row_bytes, q_ptrs, hd, dots); dstride = 4u; }
        } else
#endif
        if (kv_fmt == AMPK_DT_F16) {
            if (qc == 1u) dots[0] = text_dot_f16_f32(kp, q_ptrs[0], hd);
            else ampk_dot_f16_f32_mt(kp, q_ptrs, qc, hd, dots);
        } else for (uint32_t ci = 0u; ci < qc; ci++) {
            dots[ci] = tier->dot_q8_0(kp, q_a8 + (size_t)ci * (8u * AMPK_A8_32_BYTES), nb);
        }
        for (uint32_t r = 0u; r < nj; r++, j++) {
            for (uint32_t ci = 0u; ci < qc; ci++) {
                float sj = dots[r * dstride + ci] * scale;
                if (!ampk_is_finite(sj)) return AMPK_ERR_NONFINITE;
                scores[(size_t)ci * 64u + j] = sj;
                m_t[ci] = (j == 0u) ? sj : ampk_fmax(m_t[ci], sj);
            }
        }
    }
    return AMPK_OK;
}

/* Causal or cross-attention work items over packed F16/Q8_0 KV storage (Section 5.6):
 * item = row * kv_heads + kvh (or row * heads + qh when n * kvh < eff_threads). Hot F16 inner kernels
 * (dot_f16_f32_4x1/4x4_neon on 4-key AArch64 tiles, ampk_expdiff_row_f32, attn_pv_f16_tile) run full -O2
 * and reuse each K/V row across up to 4 GQA query heads; opt-in Q8_0 KV (attn_acc_v_q8_0_qc) and 1..3-key
 * AArch64 F16 tails run AMPK_COLD_OP. */
AMPK_COLD_OP
static int attn_worker(void *p, uint32_t tid, uint32_t begin, uint32_t end) {
    const attn_ctx *c = (const attn_ctx *)p;
    const ampk_model *m = c->m;
    const ampk_tier *tier = m->tier;
    uint32_t heads = ampk_meta32(&m->pi, AMPK_M_HEADS), kvh = ampk_meta32(&m->pi, AMPK_M_KV_HEADS);
    uint32_t hd = ampk_meta32(&m->pi, AMPK_M_HEAD_DIM), kv_fmt = ampk_meta32(&m->pi, AMPK_M_KV_FORMAT);
    uint32_t qpk = heads / kvh, nb = hd / 32u;
    float *scores = (float *)(void *)(m->r4_scratch + (uint64_t)tid * m->lay.per_thread_scratch);
    float *O_arr = scores + (uint64_t)qpk * 64u + 2u * qpk;
    const uint8_t *k_layer = c->kv_base + (uint64_t)c->layer * c->layer_stride, *v_layer = k_layer + c->side_stride;

    for (uint32_t item = begin; item < end; item++) {
#if defined(__wasm__)
        uint32_t row = item / kvh, kh = item % kvh, qi_start = 0u, qi_end = qpk;
#else
        uint32_t row = c->by_qhead ? (item / heads) : (item / kvh);
        uint32_t kh = c->by_qhead ? ((item % heads) / qpk) : (item % kvh);
        uint32_t qi_start = c->by_qhead ? (item % qpk) : 0u, qi_end = c->by_qhead ? (qi_start + 1u) : qpk;
#endif
        uint32_t vis = c->is_causal ? (c->pos + row + 1u) : c->vis_fixed;
        const float *q_row = view_f32_row(m, c->v_q, row);
        float *out_row = view_f32_row(m, c->v_out, row);
        const uint8_t *k_head = k_layer + (uint64_t)kh * c->head_stride;
        const uint8_t *v_head = v_layer + (uint64_t)kh * c->head_stride;

        for (uint32_t qi0 = qi_start; qi0 < qi_end; qi0 += 4u) {
            uint32_t qc = (qi_end - qi0 < 4u) ? (qi_end - qi0) : 4u;
            uint8_t q_a8[4u * 8u * AMPK_A8_32_BYTES]; /* 1,152 B flat bounded stack for up to 4 GQA heads */
            const float *q_ptrs[4];
            float M[4] = {0}, L[4] = {0};
            /* Within a <=4-head GQA chunk, Q8_0 query quantization (AMPK_ERR_RANGE / AMPK_ERR_NONFINITE)
             * runs for all qc heads before per-tile K/V scoring; both failure codes are permitted by
             * Section 5.7 (bit identity is a property of successful calls). */
            for (uint32_t ci = 0u; ci < qc; ci++) {
                q_ptrs[ci] = q_row + (uint64_t)(kh * qpk + qi0 + ci) * hd;
                if (kv_fmt == AMPK_DT_Q8_0) {
                    int rc = tier->quant_a8_32(q_ptrs[ci], hd, q_a8 + (size_t)ci * (8u * AMPK_A8_32_BYTES));
                    if (rc != AMPK_OK) return rc;
                }
            }
#if defined(__aarch64__)
            for (uint32_t ci = qc; ci < 4u; ci++) q_ptrs[ci] = q_ptrs[0];
#endif
            for (uint32_t t0 = 0u; t0 < vis; t0 += 64u) {
                uint32_t tlen = (vis - t0 < 64u) ? (vis - t0) : 64u;
                float m_t[4] = {0}, a_sc[4] = {0}, b_sc[4] = {0};
                int qk_rc = attn_qk_tile(tier, k_head + (uint64_t)t0 * c->row_bytes, c->row_bytes,
                                         kv_fmt, hd, nb, c->scale, q_ptrs, q_a8, qc, tlen, scores, m_t);
                if (qk_rc != AMPK_OK) return qk_rc;
                for (uint32_t ci = 0u; ci < qc; ci++) {
                    float *sc = scores + (size_t)ci * 64u;
                    ampk_expdiff_row_f32(sc, m_t[ci], tlen);
                    float l_t = text_sum_f32(sc, tlen);
                    if (t0 == 0u) { M[ci] = m_t[ci]; L[ci] = l_t; }
                    else {
                        float m_new = ampk_fmax(M[ci], m_t[ci]);
                        a_sc[ci] = text_expdiff_scalar(M[ci], m_new);
                        b_sc[ci] = text_expdiff_scalar(m_t[ci], m_new);
                        L[ci] = L[ci] * a_sc[ci] + l_t * b_sc[ci]; M[ci] = m_new;
                    }
                }
                int probe_sp = (m->record_sp && m->pool && tid > 0u && item == begin && qi0 == qi_start && t0 == 0u);
                if (kv_fmt == AMPK_DT_F16) {
                    attn_pv_f16_tile(v_head + (uint64_t)t0 * c->row_bytes, c->row_bytes,
                                     scores, tlen, qc, hd, O_arr, a_sc, b_sc, t0 == 0u, probe_sp ? m : NULL, tid);
                } else {
                    float ot[256]; /* 1,024 B bounded stack for Q8_0 P*V chunks */
                    uint32_t d_step = (qc == 1u) ? hd : 64u;
                    for (uint32_t d0 = 0u; d0 < hd; d0 += d_step) {
                        uint32_t dlen = (hd - d0 < d_step) ? (hd - d0) : d_step;
                        AMPK_MEMSET(ot, 0, (size_t)((qc == 1u) ? dlen : (qc * 64u)) * sizeof(float));
                        for (uint32_t j = 0u; j < tlen; j++) {
                            float ej4[4];
                            for (uint32_t ci = 0u; ci < qc; ci++) ej4[ci] = scores[(size_t)ci * 64u + j];
                            const uint8_t *vp = v_head + (uint64_t)(t0 + j) * c->row_bytes;
                            attn_acc_v_q8_0_qc(ot, vp + (uint64_t)(d0 / 32u) * AMPK_Q8_0_BYTES, ej4, qc,
                                               dlen / 32u, (probe_sp && d0 == 0u && j == 0u) ? m : NULL, tid);
                        }
                        for (uint32_t ci = 0u; ci < qc; ci++) {
                            float *O = O_arr + (size_t)ci * hd + d0;
                            const float *oc = ot + (size_t)ci * 64u;
                            if (t0 == 0u) AMPK_MEMCPY(O, oc, (size_t)dlen * sizeof(float));
                            else ampk_attn_rescale_f32(O, oc, a_sc[ci], b_sc[ci], dlen);
                        }
                    }
                }
            }
            for (uint32_t ci = 0u; ci < qc; ci++) {
                ampk_div_scalar_row_f32(O_arr + (size_t)ci * hd, L[ci],
                                        out_row + (uint64_t)(kh * qpk + qi0 + ci) * hd, hd);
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
    uint32_t kvh = ampk_meta32(&m->pi, AMPK_M_KV_HEADS);
#if defined(__wasm__)
    int by_qh = 0;
    uint32_t total = n * kvh;
#else
    uint32_t heads = ampk_meta32(&m->pi, AMPK_M_HEADS);
    int by_qh = (m->eff_threads > 1u && n * kvh < m->eff_threads && heads > kvh);
    uint32_t total = by_qh ? (n * heads) : (n * kvh);
#endif
    attn_ctx c = {m, kv_base, layer_stride, side_stride, head_stride, row_bytes,
                  v[0], v[1], layer, pos, n, vis_fixed, is_causal, by_qh, scale};
#if defined(__wasm__)
    return attn_worker(&c, 0u, 0u, total);
#else
    return (is_causal && n >= 4u) ? ampk_run_par_dyn(m, total, attn_worker, &c) : run_par(m, total, attn_worker, &c);
#endif
}

/* Op 21: LOGITS (projects ONLY row n - 1 into LOGITS_OUT and checks every logit finite). */
AMPK_COLD_OP
static int exec_logits(const ampk_model *m, const uint32_t *v, uint32_t n) {
    matmul_ctx c = {.m = m, .n_rows = 1u, .check_finite = 1,
                    .single_out = (float *)(void *)m->role_ptr[AMPK_ROLE_LOGITS_OUT]};
    view_ten(m, v[1], &c.wt);
    const uint8_t *last_row = view_buf_row(m, v[0], n - 1u);
    c.single_in = last_row;
    if (c.wt.dt == AMPK_DT_Q4_0 || c.wt.dt == AMPK_DT_Q8_0 || c.wt.dt == AMPK_DT_Q4_K || c.wt.dt == AMPK_DT_Q6_K) {
        int q32 = (c.wt.dt == AMPK_DT_Q4_0 || c.wt.dt == AMPK_DT_Q8_0);
        int rc = text_quant_a8(m, (const float *)(const void *)last_row, c.wt.d0, m->r4_scratch, q32);
        if (rc != AMPK_OK) return rc;
        c.single_in = m->r4_scratch;
    }
    return run_par(m, matmul_items(m->tier, c.wt.rows, c.wt.layout, c.wt.dt), matmul_worker, &c);
}

/* Execute the STEP program for `n` tokens at `pos`. When `run_terminal == 0` (non-final prefill
 * chunk, Section 7.2), terminal LOGITS / LOGIT_RULES ops are skipped. */
AMPK_COLD_OP
int ampk_exec_step(ampk_model *m, uint32_t pos, uint32_t n, int run_terminal) {
    const uint8_t *ops_base = ampk_plan_ops_base(m);
    for (uint32_t idx = 0; idx < m->step_op_count; idx++) {
        ampk_op_rec r;
        ampk_decode_op_rec(ops_base + 64ull * (m->step_first_op + idx), &r);
        int rc = AMPK_OK;
        switch (r.op) {
            case AMPK_OP_EMBED: rc = exec_embed(m, r.v, n); break;
            case AMPK_OP_RMSNORM:
            case AMPK_OP_LAYERNORM:
            case AMPK_OP_HEAD_RMSNORM: rc = ampk_op_norm(m, r.op, r.fl, r.v, r.i[0], r.f0, n); break;
            case AMPK_OP_QUANT_A8: rc = ampk_op_quant_a8(m, r.fl, r.v, r.i[0], n); break;
#if !defined(__wasm__)
            case AMPK_OP_MATMUL: rc = exec_matmul_step_fused(m, ops_base, &idx, r.fl, r.v, n); break;
#else
            case AMPK_OP_MATMUL: rc = ampk_op_matmul(m, r.fl, r.v, n); break;
#endif
            case AMPK_OP_ADD:
            case AMPK_OP_MUL:
            case AMPK_OP_SILU:
            case AMPK_OP_SWIGLU:
            case AMPK_OP_GELU:
            case AMPK_OP_POS_EMBED:
            case AMPK_OP_ROPE:
            case AMPK_OP_KV_WRITE: rc = ampk_op_elem(m, r.op, r.fl, r.v, r.i[0], r.i[1], pos, n); break;
            case AMPK_OP_ATTN:
                rc = ampk_op_kv_attn(m, r.v, m->r3_kv, m->lay.kv_layer_stride, m->lay.kv_side_stride,
                                     m->lay.kv_head_stride, m->lay.kv_row_bytes, r.i[0], r.f0, pos, n, 1, 0u);
                break;
            case AMPK_OP_CROSS_ATTN: rc = ampk_exec_cross_attn(m, r.v, r.i[0], r.f0, n); break;
            case AMPK_OP_LOGITS: rc = run_terminal ? exec_logits(m, r.v, n) : AMPK_OK; break;
            case AMPK_OP_LOGIT_RULES: rc = run_terminal ? ampk_exec_logit_rules(m, pos + n) : AMPK_OK; break;
            default: rc = AMPK_ERR_UNSUPPORTED; break;
        }
        if (rc != AMPK_OK) return rc;
    }
    return AMPK_OK;
}
