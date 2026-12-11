/* AMPK text STEP op executor (docs/ALIEN-ML-MOBILE-DESIGN.md, Sections 5, 6.1, 6.2, 8 and 9.1).
 * 100% freestanding C11 (zero OS headers, zero libm, zero heap allocations): compiles across x86-64,
 * AArch64 (-nostdlibinc) and wasm32 (-ffreestanding), bit-identical across all tiers and thread counts. */
#include "ampk_math.h"
#include "ampk_rt_internal.h"

/* Resolve a validated tensor view `vid` (including layout-0 row slices). */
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

#if defined(__clang__)
#define AMPK_COLD_OP __attribute__((noinline, minsize))
#elif defined(__GNUC__)
#define AMPK_COLD_OP __attribute__((noinline, optimize("Os", "fp-contract=off")))
#else
#define AMPK_COLD_OP
#endif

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
                const uint8_t *ql = qb + half * 64u;
                const uint8_t *qh = qb + 128u + half * 32u;
                const uint8_t *sc = hb + half * 8u;
                float *oh = out + half * 128u;
                for (uint32_t l = 0; l < 32u; l++) {
                    uint32_t is = l >> 4;
                    int32_t q1 = (int32_t)((ql[l] & 0x0Fu) | (((qh[l] >> 0) & 3u) << 4)) - 32;
                    int32_t q2 = (int32_t)((ql[l + 32u] & 0x0Fu) | (((qh[l] >> 2) & 3u) << 4)) - 32;
                    int32_t q3 = (int32_t)((ql[l] >> 4) | (((qh[l] >> 4) & 3u) << 4)) - 32;
                    int32_t q4 = (int32_t)((ql[l + 32u] >> 4) | (((qh[l] >> 6) & 3u) << 4)) - 32;
                    oh[l] = (d * (float)(int8_t)sc[is]) * (float)q1;
                    oh[l + 32u] = (d * (float)(int8_t)sc[is + 2u]) * (float)q2;
                    oh[l + 64u] = (d * (float)(int8_t)sc[is + 4u]) * (float)q3;
                    oh[l + 96u] = (d * (float)(int8_t)sc[is + 6u]) * (float)q4;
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
    if (t->dt == AMPK_DT_Q8_0) {
        if (t->layout == AMPK_LAYOUT_GGUF) {
            const uint8_t *row = t->q + (uint64_t)r * nb * AMPK_Q8_0_BYTES;
            for (uint32_t b = 0; b < nb; b++) {
                const uint8_t *blk = row + (uint64_t)b * AMPK_Q8_0_BYTES;
                float d = ampk_f16_to_f32(ampk_load_u16(blk));
                for (uint32_t j = 0; j < 32u; j++) dst[32u * b + j] = d * (float)(int8_t)blk[2u + j];
            }
            return AMPK_OK;
        }
        if (t->layout == AMPK_LAYOUT_I4 || t->layout == AMPK_LAYOUT_I8) {
            uint32_t rf = (t->layout == AMPK_LAYOUT_I4) ? 4u : 8u;
            uint32_t cw = (t->layout == AMPK_LAYOUT_I4) ? 32u : 8u;
            uint32_t rg = r / rf, lane = r % rf;
            for (uint32_t b = 0; b < nb; b++) {
                uint64_t sidx = ((uint64_t)rg * nb + b) * rf + lane;
                float d = ampk_f16_to_f32(ampk_load_u16(t->s + sidx * 2u));
                uint64_t qbase = ((uint64_t)rg * nb + b) * rf * 32u;
                for (uint32_t ch = 0; ch < 32u / cw; ch++) {
                    const uint8_t *ql = t->q + qbase + ((uint64_t)ch * rf + lane) * cw;
                    for (uint32_t j = 0; j < cw; j++) dst[32u * b + ch * cw + j] = d * (float)(int8_t)ql[j];
                }
            }
            return AMPK_OK;
        }
        return AMPK_ERR_UNSUPPORTED;
    }
    if (t->dt == AMPK_DT_Q4_0) {
        if (t->layout == AMPK_LAYOUT_GGUF) {
            const uint8_t *row = t->q + (uint64_t)r * nb * AMPK_Q4_0_BYTES;
            for (uint32_t b = 0; b < nb; b++) {
                const uint8_t *blk = row + (uint64_t)b * AMPK_Q4_0_BYTES;
                float d = ampk_f16_to_f32(ampk_load_u16(blk));
                for (uint32_t j = 0; j < 16u; j++) {
                    dst[32u * b + j] = d * (float)((int32_t)(blk[2u + j] & 15u) - 8);
                    dst[32u * b + 16u + j] = d * (float)((int32_t)(blk[2u + j] >> 4) - 8);
                }
            }
            return AMPK_OK;
        }
        if (t->layout == AMPK_LAYOUT_I4 || t->layout == AMPK_LAYOUT_I8) {
            uint32_t rf = (t->layout == AMPK_LAYOUT_I4) ? 4u : 8u;
            uint32_t cw = (t->layout == AMPK_LAYOUT_I4) ? 16u : 8u;
            uint32_t rg = r / rf, lane = r % rf;
            for (uint32_t b = 0; b < nb; b++) {
                uint64_t sidx = ((uint64_t)rg * nb + b) * rf + lane;
                float d = ampk_f16_to_f32(ampk_load_u16(t->s + sidx * 2u));
                uint64_t qbase = ((uint64_t)rg * nb + b) * rf * 16u;
                for (uint32_t ch = 0; ch < 16u / cw; ch++) {
                    const uint8_t *ql = t->q + qbase + ((uint64_t)ch * rf + lane) * cw;
                    for (uint32_t j = 0; j < cw; j++) {
                        uint8_t raw = (uint8_t)(ql[j] ^ 0x88u);
                        dst[32u * b + ch * cw + j] = d * (float)((int32_t)(raw & 15u) - 8);
                        dst[32u * b + 16u + ch * cw + j] = d * (float)((int32_t)(raw >> 4) - 8);
                    }
                }
            }
            return AMPK_OK;
        }
    }
    return AMPK_ERR_UNSUPPORTED;
}

/* Op 1: EMBED. Checks every token id against vocab before gathering. */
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

/* Ops 2 & 3: RMSNORM and LAYERNORM (with optional bias and optional fused A8_32 / A8_256 quantization). */
AMPK_COLD_OP
int ampk_op_norm(const ampk_model *m, uint32_t op, uint32_t fl, const uint32_t *v,
                 uint32_t dim, float eps, uint32_t n) {
    ten_ref wt, bt;
    view_ten(m, v[1], &wt);
    const float *w = (const float *)(const void *)wt.q;
    const float *b = NULL;
    if (op == AMPK_OP_LAYERNORM && (fl & AMPK_OPF_BIAS)) {
        view_ten(m, v[3], &bt);
        b = (const float *)(const void *)bt.q;
    }
    int quant32 = (fl & AMPK_OPF_QUANT_A8_32) != 0u;
    int quant256 = (fl & AMPK_OPF_QUANT_A8_256) != 0u;
    float inv_d = 1.0f / (float)dim;
    for (uint32_t r = 0; r < n; r++) {
        const float *x = (const float *)(const void *)view_buf_row(m, v[0], r);
        uint8_t *dst_u8 = view_buf_row(m, v[2], r);
        float mean = 0.0f;
        float var = 0.0f;
        if (op == AMPK_OP_LAYERNORM) {
            mean = ampk_sum_f32(x, dim) * inv_d;
            var = ampk_sum_sq_diff_f32(x, mean, dim) * inv_d;
        } else {
            var = ampk_sum_sq_f32(x, dim) * inv_d;
        }
        float ve = var + eps;
        if (!ampk_is_finite(ve)) return AMPK_ERR_NONFINITE;
        float denom = ampk_sqrt_f32(ve);
        if (!quant32 && !quant256) {
            float *y = (float *)(void *)dst_u8;
            for (uint32_t j = 0; j < dim; j++) {
                float val = ((x[j] - mean) / denom) * w[j];
                y[j] = b ? (val + b[j]) : val;
            }
        } else {
            uint32_t bsz = quant32 ? 32u : 256u;
            uint32_t obytes = quant32 ? AMPK_A8_32_BYTES : AMPK_A8_256_BYTES;
            uint32_t nb = dim / bsz;
            for (uint32_t blk = 0; blk < nb; blk++) {
                float tmp[256];
                for (uint32_t j = 0; j < bsz; j++) {
                    uint32_t idx = bsz * blk + j;
                    float val = ((x[idx] - mean) / denom) * w[idx];
                    tmp[j] = b ? (val + b[idx]) : val;
                }
                uint8_t *out_p = dst_u8 + (uint64_t)blk * obytes;
                int rc = quant32 ? m->tier->quant_a8_32(tmp, 32u, out_p) : m->tier->quant_a8_256(tmp, 256u, out_p);
                if (rc != AMPK_OK) return rc;
            }
        }
    }
    return AMPK_OK;
}

/* Op 4: HEAD_RMSNORM (in-place per-head RMSNorm over n_heads heads of head_dim). */
AMPK_COLD_OP
static int exec_head_rmsnorm(const ampk_model *m, const uint32_t *v, uint32_t n_heads, float eps, uint32_t n) {
    uint32_t hd = ampk_meta32(&m->pi, AMPK_M_HEAD_DIM);
    ten_ref wt;
    view_ten(m, v[1], &wt);
    const float *w = (const float *)(const void *)wt.q;
    float inv_hd = 1.0f / (float)hd;
    for (uint32_t r = 0; r < n; r++) {
        float *row = (float *)(void *)view_buf_row(m, v[0], r);
        for (uint32_t h = 0; h < n_heads; h++) {
            float *x = row + (uint64_t)h * hd;
            float ve = ampk_sum_sq_f32(x, hd) * inv_hd + eps;
            if (!ampk_is_finite(ve)) return AMPK_ERR_NONFINITE;
            float rms = ampk_sqrt_f32(ve);
            for (uint32_t j = 0; j < hd; j++) x[j] = (x[j] / rms) * w[j];
        }
    }
    return AMPK_OK;
}

/* Op 5: QUANT_A8 (A8_32 or A8_256). */
int ampk_op_quant_a8(const ampk_model *m, uint32_t fl, const uint32_t *v, uint32_t dim, uint32_t n) {
    int q32 = (fl & AMPK_OPF_QUANT_A8_32) != 0u;
    int q256 = (fl & AMPK_OPF_QUANT_A8_256) != 0u;
    if (!q32 && !q256) return AMPK_ERR_UNSUPPORTED;
    for (uint32_t r = 0; r < n; r++) {
        const float *x = (const float *)(const void *)view_buf_row(m, v[0], r);
        uint8_t *dst = view_buf_row(m, v[1], r);
        int rc = q32 ? m->tier->quant_a8_32(x, dim, dst) : m->tier->quant_a8_256(x, dim, dst);
        if (rc != AMPK_OK) return rc;
    }
    return AMPK_OK;
}

typedef struct {
    const ampk_model *m;
    ten_ref wt;
    const float *bias;
    uint32_t v_in;
    uint32_t v_out;
    uint32_t n_rows;
    const uint8_t *single_in; /* non-NULL for LOGITS (single row -> direct dst) */
    float *single_out;
    int check_finite;
} matmul_ctx;

/* Compute one row-group item (1 row for layout 0/3, 4 rows for layout 1, 8 rows for layout 2). */
static int matmul_worker(void *p, uint32_t tid, uint32_t begin, uint32_t end) {
    (void)tid;
    const matmul_ctx *c = (const matmul_ctx *)p;
    const ampk_tier *tier = c->m->tier;
    uint32_t k = c->wt.d0, nr = c->wt.rows;
    uint32_t nb32 = k / 32u, nb256 = k / 256u;
    if (c->wt.layout == AMPK_LAYOUT_I8) {
        uint64_t q_rg_bytes = (uint64_t)nb32 * 8u * (c->wt.dt == AMPK_DT_Q4_0 ? 16u : 32u);
        uint64_t s_rg_bytes = (uint64_t)nb32 * 8u * 2u;
        for (uint32_t rg = begin; rg < end; rg++) {
            const uint8_t *wq = c->wt.q + (uint64_t)rg * q_rg_bytes;
            const uint8_t *ws = c->wt.s + (uint64_t)rg * s_rg_bytes;
            uint32_t r0 = rg * 8u;
            for (uint32_t t0 = 0; t0 < c->n_rows; t0 += 8u) {
                uint32_t mt = (c->n_rows - t0 < 8u) ? (c->n_rows - t0) : 8u;
                const uint8_t *a_ptrs[8];
                float y64[64];
                for (uint32_t t = 0; t < mt; t++) {
                    a_ptrs[t] = c->single_in ? c->single_in : view_buf_row(c->m, c->v_in, t0 + t);
                }
                if (c->wt.dt == AMPK_DT_Q4_0) tier->dot_q4_0_l2(wq, ws, a_ptrs, mt, nb32, y64);
                else tier->dot_q8_0_l2(wq, ws, a_ptrs, mt, nb32, y64);
                for (uint32_t t = 0; t < mt; t++) {
                    float *out_p = c->single_out ? c->single_out : (float *)(void *)view_buf_row(c->m, c->v_out, t0 + t);
                    for (uint32_t l = 0; l < 8u && r0 + l < nr; l++) {
                        float y = c->bias ? (y64[t * 8u + l] + c->bias[r0 + l]) : y64[t * 8u + l];
                        if (c->check_finite && !ampk_is_finite(y)) return AMPK_ERR_NONFINITE;
                        out_p[r0 + l] = y;
                    }
                }
            }
        }
        return AMPK_OK;
    }
    int l1 = (c->wt.layout == AMPK_LAYOUT_I4);
    int l3 = (c->wt.layout == AMPK_LAYOUT_SPLIT);
    for (uint32_t t = 0; t < c->n_rows; t++) {
        const uint8_t *in_p = c->single_in ? c->single_in : view_buf_row(c->m, c->v_in, t);
        float *out_p = c->single_out ? c->single_out : (float *)(void *)view_buf_row(c->m, c->v_out, t);
        if (l1) {
            uint64_t q_rg_bytes = (uint64_t)nb32 * 4u * (c->wt.dt == AMPK_DT_Q4_0 ? 16u : 32u);
            uint64_t s_rg_bytes = (uint64_t)nb32 * 4u * 2u;
            for (uint32_t rg = begin; rg < end; rg++) {
                float y4[4];
                const uint8_t *wq = c->wt.q + (uint64_t)rg * q_rg_bytes;
                const uint8_t *ws = c->wt.s + (uint64_t)rg * s_rg_bytes;
                if (c->wt.dt == AMPK_DT_Q4_0) tier->dot_q4_0_l1(wq, ws, in_p, nb32, y4);
                else tier->dot_q8_0_l1(wq, ws, in_p, nb32, y4);
                uint32_t r0 = rg * 4u;
                for (uint32_t l = 0; l < 4u && r0 + l < nr; l++) {
                    float y = c->bias ? (y4[l] + c->bias[r0 + l]) : y4[l];
                    if (c->check_finite && !ampk_is_finite(y)) return AMPK_ERR_NONFINITE;
                    out_p[r0 + l] = y;
                }
            }
        } else {
            for (uint32_t r = begin; r < end; r++) {
                float y = 0.0f;
                if (c->wt.dt == AMPK_DT_F32) {
                    y = tier->dot_f32((const float *)(const void *)(c->wt.q + (uint64_t)r * 4u * k),
                                      (const float *)(const void *)in_p, k);
                } else if (c->wt.dt == AMPK_DT_F16) {
                    y = ampk_dot_f16_f32(c->wt.q + (uint64_t)r * 2u * k, (const float *)(const void *)in_p, k);
                } else if (c->wt.dt == AMPK_DT_Q8_0) {
                    y = tier->dot_q8_0(c->wt.q + (uint64_t)r * nb32 * AMPK_Q8_0_BYTES, in_p, nb32);
                } else if (c->wt.dt == AMPK_DT_Q4_0) {
                    y = tier->dot_q4_0(c->wt.q + (uint64_t)r * nb32 * AMPK_Q4_0_BYTES, in_p, nb32);
                } else if (c->wt.dt == AMPK_DT_Q4_K) {
                    y = l3 ? tier->dot_q4_k_l3(c->wt.q + (uint64_t)r * nb256 * AMPK_Q4_K_Q_BYTES,
                                               c->wt.s + (uint64_t)r * nb256 * AMPK_Q4_K_HDR_BYTES, in_p, nb256)
                           : tier->dot_q4_k(c->wt.q + (uint64_t)r * nb256 * AMPK_Q4_K_BYTES, in_p, nb256);
                } else if (c->wt.dt == AMPK_DT_Q6_K) {
                    y = l3 ? tier->dot_q6_k_l3(c->wt.q + (uint64_t)r * nb256 * AMPK_Q6_K_Q_BYTES,
                                               c->wt.s + (uint64_t)r * nb256 * AMPK_Q6_K_HDR_BYTES, in_p, nb256)
                           : tier->dot_q6_k(c->wt.q + (uint64_t)r * nb256 * AMPK_Q6_K_BYTES, in_p, nb256);
                } else {
                    return AMPK_ERR_UNSUPPORTED;
                }
                if (c->bias) y = y + c->bias[r];
                if (c->check_finite && !ampk_is_finite(y)) return AMPK_ERR_NONFINITE;
                out_p[r] = y;
            }
        }
    }
    return AMPK_OK;
}

/* Dispatch parallel work through pool if multi-threaded, or directly inline on thread 0. */
int ampk_run_par(const ampk_model *m, uint32_t total, ampk_par_task_fn fn, void *ctx) {
    if (total == 0u) return AMPK_OK;
    if (m->par_run && m->pool && m->eff_threads > 1u && total > 1u) {
        return m->par_run(m->pool, total, fn, ctx);
    }
    return fn(ctx, 0u, 0u, total);
}

#define run_par ampk_run_par

/* Work-item count for a matrix of rows and layout (row groups of 4 for L1, 8 for L2, else rows). */
static inline uint32_t matmul_items(uint32_t rows, uint32_t layout) {
    if (layout == AMPK_LAYOUT_I4) return (rows + 3u) / 4u;
    if (layout == AMPK_LAYOUT_I8) return (rows + 7u) / 8u;
    return rows;
}

/* Op 6: MATMUL (supports F32, F16, Q8_0, Q4_0, Q4_K, Q6_K across layouts 0..3, optional bias). */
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
    return run_par(m, matmul_items(c.wt.rows, c.wt.layout), matmul_worker, &c);
}

/* Ops 7, 8, 9, 10, 11, 17: ADD, MUL, SILU, SWIGLU, GELU, POS_EMBED. */
AMPK_COLD_OP
int ampk_op_elem(const ampk_model *m, uint32_t op, uint32_t fl, const uint32_t *v,
                 uint32_t i0, uint32_t i1, uint32_t pos, uint32_t n) {
    if (op == AMPK_OP_ADD || op == AMPK_OP_MUL) {
        for (uint32_t r = 0; r < n; r++) {
            const float *a = (const float *)(const void *)view_buf_row(m, v[0], r);
            const float *b = (const float *)(const void *)view_buf_row(m, v[1], r);
            float *d = (float *)(void *)view_buf_row(m, v[2], r);
            if (op == AMPK_OP_ADD) {
                for (uint32_t j = 0; j < i0; j++) d[j] = a[j] + b[j];
            } else {
                for (uint32_t j = 0; j < i0; j++) d[j] = a[j] * b[j];
            }
        }
        return AMPK_OK;
    }
    if (op == AMPK_OP_SILU || op == AMPK_OP_GELU) {
        for (uint32_t r = 0; r < n; r++) {
            const float *x = (const float *)(const void *)view_buf_row(m, v[0], r);
            float *d = (float *)(void *)view_buf_row(m, v[1], r);
            for (uint32_t j = 0; j < i0; j++) {
                float xv = x[j];
                if (!ampk_is_finite(xv)) return AMPK_ERR_NONFINITE;
                if (op == AMPK_OP_SILU) {
                    d[j] = ampk_silu_f32(xv);
                } else if (i1 == 1u) {
                    float inner = 0.7978845608f * (xv + 0.044715f * ((xv * xv) * xv));
                    if (!ampk_is_finite(inner)) return AMPK_ERR_NONFINITE;
                    d[j] = 0.5f * xv * (1.0f + ampk_tanh_f32(inner));
                } else if (i1 == 2u) {
                    float arg = 1.702f * xv;
                    if (!ampk_is_finite(arg)) return AMPK_ERR_NONFINITE;
                    d[j] = xv * ampk_sigmoid_f32(arg);
                } else {
                    float arg = xv * 0.7071067811865475f;
                    if (!ampk_is_finite(arg)) return AMPK_ERR_NONFINITE;
                    d[j] = 0.5f * xv * (1.0f + ampk_erf_f32(arg));
                }
            }
        }
        return AMPK_OK;
    }
    if (op == AMPK_OP_SWIGLU) {
        int quant32 = (fl & AMPK_OPF_QUANT_A8_32) != 0u;
        int quant256 = (fl & AMPK_OPF_QUANT_A8_256) != 0u;
        for (uint32_t r = 0; r < n; r++) {
            const float *in = (const float *)(const void *)view_buf_row(m, v[0], r);
            const float *gate = in;
            const float *up = in + i0;
            uint8_t *dst = view_buf_row(m, v[1], r);
            if (!quant32 && !quant256) {
                float *y = (float *)(void *)dst;
                for (uint32_t j = 0; j < i0; j++) {
                    if (!ampk_is_finite(gate[j]) || !ampk_is_finite(up[j])) return AMPK_ERR_NONFINITE;
                    y[j] = ampk_silu_f32(gate[j]) * up[j];
                }
            } else {
                uint32_t bsz = quant32 ? 32u : 256u;
                uint32_t obytes = quant32 ? AMPK_A8_32_BYTES : AMPK_A8_256_BYTES;
                uint32_t nb = i0 / bsz;
                for (uint32_t blk = 0; blk < nb; blk++) {
                    float tmp[256];
                    for (uint32_t j = 0; j < bsz; j++) {
                        uint32_t idx = bsz * blk + j;
                        if (!ampk_is_finite(gate[idx]) || !ampk_is_finite(up[idx])) return AMPK_ERR_NONFINITE;
                        tmp[j] = ampk_silu_f32(gate[idx]) * up[idx];
                    }
                    uint8_t *out_p = dst + (uint64_t)blk * obytes;
                    int rc = quant32 ? m->tier->quant_a8_32(tmp, 32u, out_p) : m->tier->quant_a8_256(tmp, 256u, out_p);
                    if (rc != AMPK_OK) return rc;
                }
            }
        }
        return AMPK_OK;
    }
    if (op == AMPK_OP_POS_EMBED) {
        ten_ref pt;
        view_ten(m, v[1], &pt);
        uint32_t emb = ampk_meta32(&m->pi, AMPK_M_EMBED);
        for (uint32_t r = 0; r < n; r++) {
            const float *x = (const float *)(const void *)view_buf_row(m, v[0], r);
            const float *pe = (const float *)(const void *)(pt.q + (uint64_t)(pos + r) * 4u * emb);
            float *d = (float *)(void *)view_buf_row(m, v[2], r);
            for (uint32_t j = 0; j < emb; j++) d[j] = x[j] + pe[j];
        }
        return AMPK_OK;
    }
    return AMPK_ERR_UNSUPPORTED;
}

/* Rotate one head vector `src` of length `hd` into `dst` (may alias `src`) using RoPE mode
 * AMPK_ROPE_NORMAL (1: interleaved pairs) or AMPK_ROPE_NEOX (2: half-split). */
static void rope_head(const float *src, float *dst, const float *cos_r, const float *sin_r,
                      uint32_t hd, uint32_t mode) {
    uint32_t half = hd / 2u;
    if (mode == AMPK_ROPE_NORMAL) {
        for (uint32_t j = 0; j < half; j++) {
            float x0 = src[2u * j], x1 = src[2u * j + 1u];
            float c = cos_r[j], s = sin_r[j];
            dst[2u * j] = x0 * c - x1 * s;
            dst[2u * j + 1u] = x0 * s + x1 * c;
        }
    } else {
        for (uint32_t j = 0; j < half; j++) {
            float x0 = src[j], x1 = src[j + half];
            float c = cos_r[j], s = sin_r[j];
            dst[j] = x0 * c - x1 * s;
            dst[j + half] = x0 * s + x1 * c;
        }
    }
}

/* Op 18: ROPE (in-place over n_heads heads of head_dim). */
AMPK_COLD_OP
static int exec_rope(const ampk_model *m, const uint32_t *v, uint32_t n_heads, uint32_t mode,
                     uint32_t pos, uint32_t n) {
    uint32_t hd = ampk_meta32(&m->pi, AMPK_M_HEAD_DIM);
    uint32_t half = hd / 2u;
    ten_ref ct, st;
    view_ten(m, v[1], &ct);
    view_ten(m, v[2], &st);
    for (uint32_t r = 0; r < n; r++) {
        float *row = (float *)(void *)view_buf_row(m, v[0], r);
        const float *cr = (const float *)(const void *)(ct.q + (uint64_t)(pos + r) * 4u * half);
        const float *sr = (const float *)(const void *)(st.q + (uint64_t)(pos + r) * 4u * half);
        for (uint32_t h = 0; h < n_heads; h++) rope_head(row + (uint64_t)h * hd, row + (uint64_t)h * hd, cr, sr, hd, mode);
    }
    return AMPK_OK;
}

/* Write one KV head row `src` (length hd) into Region 3 or ENCODER_KV at `dst` in F16 or Q8_0
 * (Section 5.7 check point 4). */
int ampk_store_kv_row(const ampk_model *m, const float *src, uint8_t *dst, uint32_t hd, uint32_t kv_fmt) {
    for (uint32_t j = 0; j < hd; j++) {
        if (!ampk_is_finite(src[j])) return AMPK_ERR_NONFINITE;
    }
    if (kv_fmt == AMPK_DT_F16) {
        for (uint32_t j = 0; j < hd; j++) {
            uint16_t h = ampk_f32_to_f16(src[j]);
            if ((h & 0x7C00u) == 0x7C00u) return AMPK_ERR_NONFINITE;
            ampk_store_u16(dst + 2u * j, h);
        }
        return AMPK_OK;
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

/* Op 19: KV_WRITE into Region 3 at (layer, K/V, kv_head, pos + r), with optional fused RoPE on K. */
AMPK_COLD_OP
static int exec_kv_write(const ampk_model *m, uint32_t fl, const uint32_t *v, uint32_t layer,
                         uint32_t pos, uint32_t n) {
    uint32_t kvh = ampk_meta32(&m->pi, AMPK_M_KV_HEADS);
    uint32_t hd = ampk_meta32(&m->pi, AMPK_M_HEAD_DIM);
    uint32_t kv_fmt = ampk_meta32(&m->pi, AMPK_M_KV_FORMAT);
    int fused = (fl & AMPK_OPF_FUSED_ROPE) != 0u;
    uint32_t rope_mode = ampk_meta32(&m->pi, AMPK_M_ROPE_MODE);
    ten_ref ct, st;
    if (fused) {
        view_ten(m, v[2], &ct);
        view_ten(m, v[3], &st);
    }
    uint8_t *k_layer = m->r3_kv + (uint64_t)layer * m->lay.kv_layer_stride;
    uint8_t *v_layer = k_layer + m->lay.kv_side_stride;
    for (uint32_t r = 0; r < n; r++) {
        const float *krow = (const float *)(const void *)view_buf_row(m, v[0], r);
        const float *vrow = (const float *)(const void *)view_buf_row(m, v[1], r);
        const float *cr = fused ? (const float *)(const void *)(ct.q + (uint64_t)(pos + r) * 4u * (hd / 2u)) : NULL;
        const float *sr = fused ? (const float *)(const void *)(st.q + (uint64_t)(pos + r) * 4u * (hd / 2u)) : NULL;
        for (uint32_t h = 0; h < kvh; h++) {
            const float *kp = krow + (uint64_t)h * hd;
            float krot[256];
            if (fused) {
                rope_head(kp, krot, cr, sr, hd, rope_mode);
                kp = krot;
            }
            uint64_t off = (uint64_t)h * m->lay.kv_head_stride + (uint64_t)(pos + r) * m->lay.kv_row_bytes;
            int rc = ampk_store_kv_row(m, kp, k_layer + off, hd, kv_fmt);
            if (rc != AMPK_OK) return rc;
            rc = ampk_store_kv_row(m, vrow + (uint64_t)h * hd, v_layer + off, hd, kv_fmt);
            if (rc != AMPK_OK) return rc;
        }
    }
    return AMPK_OK;
}

typedef struct {
    const ampk_model *m;
    const uint8_t *kv_base;
    uint64_t layer_stride;
    uint64_t side_stride;
    uint64_t head_stride;
    uint64_t row_bytes;
    uint32_t v_q;
    uint32_t v_out;
    uint32_t layer;
    uint32_t pos;
    uint32_t n;
    int is_causal;
    uint32_t vis_fixed;
    float scale;
} attn_ctx;

/* Vectorized 0-ULP P*V accumulation for F16 KV row: ot[d] += ej * f32(vp[d]) (zero FMA). */
static inline void attn_acc_v_f16(float *ot, const uint8_t *vp, float ej, uint32_t hd) {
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
static inline void attn_acc_v_q8_0(float *ot, const uint8_t *vp, float ej, uint32_t nb) {
#if defined(__aarch64__)
    for (uint32_t b = 0u; b < nb; b++) {
        const uint8_t *vb = vp + (uint64_t)b * AMPK_Q8_0_BYTES;
        float dv = ampk_neon_f16_to_f32(ampk_load_u16(vb));
        float *ob = ot + 32u * b;
        attn_acc_v_q8_16_neon(ob, vb + 2u, dv, ej);
        attn_acc_v_q8_16_neon(ob + 16u, vb + 18u, dv, ej);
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
 * item = row * kv_heads + kvh. Processes up to 4 GQA query heads per 64-pos KV tile so each KV tile
 * stays L1-resident across shared query heads while preserving exact per-head FP operation order. */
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
        uint32_t row = item / kvh;
        uint32_t kh = item % kvh;
        uint32_t vis = c->is_causal ? (c->pos + row + 1u) : c->vis_fixed;
        const float *q_row = (const float *)(const void *)view_buf_row(m, c->v_q, row);
        float *out_row = (float *)(void *)view_buf_row(m, c->v_out, row);
        const uint8_t *k_head = k_layer + (uint64_t)kh * c->head_stride;
        const uint8_t *v_head = v_layer + (uint64_t)kh * c->head_stride;

        for (uint32_t qi0 = 0u; qi0 < qpk; qi0 += 4u) {
            uint32_t qc = (qpk - qi0 < 4u) ? (qpk - qi0) : 4u;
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
                        float dot = (kv_fmt == AMPK_DT_F16) ? ampk_dot_f16_f32(kp, qp, hd)
                                                            : tier->dot_q8_0(kp, q_a8[ci], nb);
                        float sj = dot * c->scale;
                        if (!ampk_is_finite(sj)) return AMPK_ERR_NONFINITE;
                        sc[j] = sj;
                        m_t = (j == 0u) ? sj : ampk_fmax(m_t, sj);
                    }
                    float ep[8] = {0.0f, 0.0f, 0.0f, 0.0f, 0.0f, 0.0f, 0.0f, 0.0f};
                    float ot[256];
                    if (m->record_sp && m->pool && tid > 0u && item == begin && qi == 0u && t0 == 0u) {
                        m->record_sp(m->pool, tid, (uintptr_t)&ot[0]);
                    }
                    for (uint32_t d = 0u; d < hd; d++) ot[d] = 0.0f;
                    for (uint32_t j = 0u; j < tlen; j++) {
                        float ej = ampk_expdiff_f32(sc[j], m_t);
                        ep[j & 7u] += ej;
                        const uint8_t *vp = v_head + (uint64_t)(t0 + j) * c->row_bytes;
                        if (kv_fmt == AMPK_DT_F16) attn_acc_v_f16(ot, vp, ej, hd);
                        else attn_acc_v_q8_0(ot, vp, ej, nb);
                    }
                    float l_t = ((ep[0] + ep[1]) + (ep[2] + ep[3])) + ((ep[4] + ep[5]) + (ep[6] + ep[7]));
                    if (t0 == 0u) {
                        M_arr[qi] = m_t;
                        L_arr[qi] = l_t;
                        for (uint32_t d = 0u; d < hd; d++) O[d] = ot[d];
                    } else {
                        float m_new = ampk_fmax(M_arr[qi], m_t);
                        float a = ampk_expdiff_f32(M_arr[qi], m_new);
                        float b = ampk_expdiff_f32(m_t, m_new);
                        L_arr[qi] = L_arr[qi] * a + l_t * b;
                        ampk_attn_rescale_f32(O, ot, a, b, hd);
                        M_arr[qi] = m_new;
                    }
                }
            }
            for (uint32_t ci = 0u; ci < qc; ci++) {
                uint32_t qi = qi0 + ci;
                uint32_t qh = kh * qpk + qi;
                const float *O = O_arr + (uint64_t)qi * hd;
                float L = L_arr[qi];
                float *dst = out_row + (uint64_t)qh * hd;
                for (uint32_t d = 0u; d < hd; d++) dst[d] = O[d] / L;
            }
        }
    }
    return AMPK_OK;
}

/* Shared KV-backed attention dispatcher for causal ATTN (Region 3) and CROSS_ATTN (ENCODER_KV). */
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
    return run_par(m, n * kvh, attn_worker, &c);
}

/* Op 20: causal ATTN over Region 3. */
static int exec_attn(const ampk_model *m, const uint32_t *v, uint32_t layer, float scale, uint32_t pos, uint32_t n) {
    return ampk_op_kv_attn(m, v, m->r3_kv, m->lay.kv_layer_stride, m->lay.kv_side_stride,
                           m->lay.kv_head_stride, m->lay.kv_row_bytes, layer, scale, pos, n, 1, 0u);
}

/* Op 21: LOGITS (projects ONLY row n - 1 into LOGITS_OUT and checks every logit finite). */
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
    return run_par(m, matmul_items(c.wt.rows, c.wt.layout), matmul_worker, &c);
}

/* Execute the STEP program for `n` tokens at `pos`. When `run_terminal == 0` (non-final prefill
 * chunk, Section 7.2), terminal LOGITS / LOGIT_RULES ops are skipped. */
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
