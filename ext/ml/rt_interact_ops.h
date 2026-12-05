#ifndef ALIEN_ML_RT_INTERACT_OPS_H
#define ALIEN_ML_RT_INTERACT_OPS_H

#include "rt_common.h"

#if defined(__AVX512F__)
#include <immintrin.h>
#endif

/* -------------------------------------------------------------------------
 * Fused Open-Source DLRM Dot-Interaction CPU Operations (INTERACT_DOT_FWD/BWD)
 *
 * Parallel to TorchRec InteractionArch / DLRM interaction_op="dot":
 *   Inputs : dense [B, D] f32, sparse [B, T, D] f32 (TBE output layout)
 *   Output : out   [B, D + P] f32 where P = T * (T + 1) / 2
 *            out[b, 0..D-1] = dense[b, 0..D-1]
 *            out[b, D..D+P-1] = strictly upper-triangular (r < c, offset=1)
 *                               pairwise dot products of [dense[b], sparse[b, 0..T-1]]
 *                               in row-major (r, c) order.
 *
 * Computes pairwise dots directly without materializing [B, T+1, T+1].
 * Uses non-contracted ascending-K mul+add so AVX-512F and scalar paths are
 * bit-for-bit identical in f32 and match dlrm-interaction-fwd (BMM + triu gather).
 * ------------------------------------------------------------------------- */

static inline bool rt_interact_compute_dims(int64_t B, int64_t T, int64_t D,
                                            int64_t *out_P, int64_t *out_dim,
                                            int64_t *out_dense_n, int64_t *out_sparse_n,
                                            int64_t *out_fwd_n) {
    if (B < 0 || T < 0 || D < 0) return false;
    int64_t M = 0;
    if (__builtin_add_overflow(T, 1, &M)) return false;
    int64_t half_a = (T & 1) ? T : (T >> 1);
    int64_t half_b = (T & 1) ? (M >> 1) : M;
    int64_t P = 0;
    if (__builtin_mul_overflow(half_a, half_b, &P)) return false;
    int64_t od = 0;
    if (__builtin_add_overflow(D, P, &od)) return false;
    int64_t dn = 0, bt = 0, sn = 0, fn = 0;
    if (__builtin_mul_overflow(B, D, &dn) ||
        __builtin_mul_overflow(B, T, &bt) ||
        __builtin_mul_overflow(bt, D, &sn) ||
        __builtin_mul_overflow(B, od, &fn)) {
        return false;
    }
    *out_P = P;
    *out_dim = od;
    *out_dense_n = dn;
    *out_sparse_n = sn;
    *out_fwd_n = fn;
    return true;
}

typedef struct {
    const float *dense;
    const float *sparse;
    float *out;
    int64_t B;
    int64_t T;
    int64_t D;
    int64_t P;
    int64_t out_dim;
} RtInteractFwdCtx;

static inline int rt_interact_choose_threads(RtState *st, int64_t B, int64_t out_dim, int64_t D) {
    if (B < 4) return 1;
    int64_t work = 0;
    bool large = __builtin_mul_overflow(B, out_dim, &work) ||
                 (D > 0 && __builtin_mul_overflow(work, D, &work)) ||
                 work >= 8192;
    if (!large) return 1;
    if (!st->pool.initialized) {
        rt_pool_init(&st->pool);
    }
    int nt = st->pool.nthreads;
    if (nt <= 1) return 1;
    if (nt > RT_POOL_MAX_THREADS) nt = RT_POOL_MAX_THREADS;
    if ((int64_t)nt > B) nt = (int)B;
    return nt;
}

static void rt_interact_dot_fwd_worker(void *vctx, int tid, int nthreads) {
#if defined(__clang__)
#pragma STDC FP_CONTRACT OFF
#endif
    const RtInteractFwdCtx *c = (const RtInteractFwdCtx *)vctx;
    int64_t B = c->B, T = c->T, D = c->D, P = c->P, out_dim = c->out_dim;
    int64_t M = T + 1;
    int64_t chunk = (B + nthreads - 1) / nthreads;
    int64_t b_start = (int64_t)tid * chunk;
    int64_t b_end = b_start + chunk;
    if (b_end > B) b_end = B;
    if (b_start >= b_end) return;

#if defined(__AVX512F__)
    /* Fixed 16 KiB + padding L1-resident transposed column tile vt[kb][64]. */
    _Alignas(64) float vt[64 * 64 + 16];
    memset(vt + 64 * 64, 0, 16 * sizeof(float));
#endif

    for (int64_t b = b_start; b < b_end; ++b) {
        const float *db = c->dense + b * D;
        const float *sb = c->sparse + b * T * D;
        float *ob = c->out + b * out_dim;

        if (D > 0) {
            memcpy(ob, db, (size_t)D * sizeof(float));
        }
        if (P == 0) continue;
        if (D == 0) {
            memset(ob, 0, (size_t)P * sizeof(float));
            continue;
        }

#if defined(__AVX512F__)
        for (int64_t c0 = 1; c0 < M; c0 += 64) {
            int64_t cb = (M - c0 < 64) ? (M - c0) : 64;
            int64_t r_end = c0 + cb - 1;
            int64_t cb_pad = (cb + 15) & ~(int64_t)15;
            for (int64_t k0 = 0; k0 < D; k0 += 64) {
                int64_t kb = (D - k0 < 64) ? (D - k0) : 64;
                /* Pack sparse[b, c0-1 .. c0+cb-2, k0 .. k0+kb-1] transposed into vt[kk][cc]. */
                for (int64_t cc = 0; cc < cb; ++cc) {
                    const float *src = sb + (c0 - 1 + cc) * D + k0;
                    for (int64_t kk = 0; kk < kb; ++kk) {
                        vt[kk * 64 + cc] = src[kk];
                    }
                }
                if (cb_pad > cb) {
                    for (int64_t kk = 0; kk < kb; ++kk) {
                        for (int64_t cc = cb; cc < cb_pad; ++cc) {
                            vt[kk * 64 + cc] = 0.0f;
                        }
                    }
                }

                for (int64_t r = 0; r < r_end; ++r) {
                    const float *vr = ((r == 0) ? db : (sb + (r - 1) * D)) + k0;
                    int64_t c_lo = (r + 1 > c0) ? (r + 1) : c0;
                    int64_t c_hi = c0 + cb;
                    int64_t pair_base = r * M - ((r * (r + 1)) >> 1) + (c_lo - r - 1);
                    float *op = ob + D + pair_base;
                    int64_t cc_start = c_lo - c0;
                    int64_t cnt = c_hi - c_lo;

                    int64_t j = 0;
                    for (; j + 16 <= cnt; j += 16) {
                        __m512 acc = (k0 == 0) ? _mm512_setzero_ps() : _mm512_loadu_ps(op + j);
                        const float *vt_col = vt + (cc_start + j);
                        for (int64_t kk = 0; kk < kb; ++kk) {
                            __m512 v_r = _mm512_set1_ps(vr[kk]);
                            __m512 v_c = _mm512_loadu_ps(vt_col + kk * 64);
                            acc = _mm512_add_ps(acc, _mm512_mul_ps(v_r, v_c));
                        }
                        _mm512_storeu_ps(op + j, acc);
                    }
                    if (j < cnt) {
                        int64_t rem = cnt - j;
                        _Alignas(64) float tmp[16];
                        if (k0 == 0) {
                            memset(tmp, 0, sizeof(tmp));
                        } else {
                            memset(tmp, 0, sizeof(tmp));
                            for (int64_t l = 0; l < rem; ++l) tmp[l] = op[j + l];
                        }
                        __m512 acc = _mm512_load_ps(tmp);
                        const float *vt_col = vt + (cc_start + j);
                        for (int64_t kk = 0; kk < kb; ++kk) {
                            __m512 v_r = _mm512_set1_ps(vr[kk]);
                            __m512 v_c = _mm512_loadu_ps(vt_col + kk * 64);
                            acc = _mm512_add_ps(acc, _mm512_mul_ps(v_r, v_c));
                        }
                        _mm512_store_ps(tmp, acc);
                        for (int64_t l = 0; l < rem; ++l) op[j + l] = tmp[l];
                    }
                }
            }
        }
#else
        int64_t p = 0;
        for (int64_t r = 0; r < M - 1; ++r) {
            const float *vr = (r == 0) ? db : (sb + (r - 1) * D);
            for (int64_t c_idx = r + 1; c_idx < M; ++c_idx) {
                const float *vc = sb + (c_idx - 1) * D;
                float acc = 0.0f;
                for (int64_t k = 0; k < D; ++k) {
                    acc = acc + vr[k] * vc[k];
                }
                ob[D + p++] = acc;
            }
        }
#endif
    }
}

static bool rt_op_interact_dot_fwd(RtState *st, const RtSlot *dense, const RtSlot *sparse,
                                   int64_t B, int64_t T, int64_t D,
                                   uint64_t *out_h, char *errcode, char *errbuf, size_t errsz) {
    if (st->is_cuda || (dense && dense->is_cuda) || (sparse && sparse->is_cuda)) {
        return rt_op_err(errcode, errbuf, errsz, "ERR_INVALID_ARG", "CPU INTERACT_DOT_FWD not supported on CUDA backend");
    }
    if (!dense || !sparse) {
        return rt_op_err(errcode, errbuf, errsz, "ERR_STALE_HANDLE", "stale INTERACT_DOT_FWD handle");
    }
    if (dense->dtype != DT_F32 || sparse->dtype != DT_F32) {
        return rt_op_err(errcode, errbuf, errsz, "ERR_INVALID_ARG", "INTERACT_DOT_FWD requires f32 inputs");
    }
    int64_t P = 0, out_dim = 0, dense_n = 0, sparse_n = 0, out_numel = 0;
    if (!rt_interact_compute_dims(B, T, D, &P, &out_dim, &dense_n, &sparse_n, &out_numel)) {
        return rt_op_err(errcode, errbuf, errsz, "ERR_INVALID_ARG", "INTERACT_DOT_FWD invalid or overflowing dims");
    }
    if (dense->numel < dense_n || sparse->numel < sparse_n) {
        return rt_op_err(errcode, errbuf, errsz, "ERR_RANGE", "INTERACT_DOT_FWD input tensor too small");
    }

    int slot = rt_alloc_slot_ex(st, DT_F32, out_numel, false, out_h, errbuf, errsz);
    if (slot < 0) return rt_op_err(errcode, NULL, 0, "ERR_OOM", "");
    if (out_numel == 0) return true;

    RtInteractFwdCtx ctx;
    ctx.dense = (const float *)dense->host_ptr;
    ctx.sparse = (const float *)sparse->host_ptr;
    ctx.out = (float *)st->slots[slot].host_ptr;
    ctx.B = B;
    ctx.T = T;
    ctx.D = D;
    ctx.P = P;
    ctx.out_dim = out_dim;

    int nt = rt_interact_choose_threads(st, B, out_dim, D);
    rt_pool_run(&st->pool, nt, rt_interact_dot_fwd_worker, &ctx);
    return true;
}

/* -------------------------------------------------------------------------
 * Fused DLRM Dot-Interaction Backward (INTERACT_DOT_BWD)
 *
 * Returns a single packed 1D f32 tensor [d_dense (B*D) | d_sparse (B*T*D)]
 * so both d_dense [B, D] and d_sparse [B, T, D] are contiguous slices.
 * ------------------------------------------------------------------------- */

typedef struct {
    const float *dout;
    const float *dense;
    const float *sparse;
    float *out_packed;
    int64_t B;
    int64_t T;
    int64_t D;
    int64_t P;
    int64_t out_dim;
    int64_t dense_n;
} RtInteractBwdCtx;

static void rt_interact_dot_bwd_worker(void *vctx, int tid, int nthreads) {
#if defined(__clang__)
#pragma STDC FP_CONTRACT OFF
#endif
    const RtInteractBwdCtx *c = (const RtInteractBwdCtx *)vctx;
    int64_t B = c->B, T = c->T, D = c->D, out_dim = c->out_dim;
    int64_t M = T + 1;
    int64_t chunk = (B + nthreads - 1) / nthreads;
    int64_t b_start = (int64_t)tid * chunk;
    int64_t b_end = b_start + chunk;
    if (b_end > B) b_end = B;
    if (b_start >= b_end || D == 0) return;

    float *d_dense_all = c->out_packed;
    float *d_sparse_all = c->out_packed + c->dense_n;

    for (int64_t b = b_start; b < b_end; ++b) {
        const float *dout_b = c->dout + b * out_dim;
        const float *db = c->dense + b * D;
        const float *sb = c->sparse + b * T * D;
        float *d_dense_b = d_dense_all + b * D;
        float *d_sparse_b = d_sparse_all + b * T * D;

        memcpy(d_dense_b, dout_b, (size_t)D * sizeof(float));
        if (T == 0) continue;
        memset(d_sparse_b, 0, (size_t)(T * D) * sizeof(float));

        const float *gp = dout_b + D;
        int64_t p = 0;

#if defined(__AVX512F__)
        if (D == 16 || D == 32 || D == 64 || D == 128) {
            int nvec = (int)(D >> 4);
            for (int64_t r = 0; r < M - 1; ++r) {
                const float *vr = (r == 0) ? db : (sb + (r - 1) * D);
                float *dvr = (r == 0) ? d_dense_b : (d_sparse_b + (r - 1) * D);
                __m512 v_r[8], dv_r[8];
                for (int v = 0; v < nvec; ++v) {
                    v_r[v] = _mm512_loadu_ps(vr + v * 16);
                    dv_r[v] = _mm512_loadu_ps(dvr + v * 16);
                }
                for (int64_t c_idx = r + 1; c_idx < M; ++c_idx) {
                    __m512 vg = _mm512_set1_ps(gp[p++]);
                    const float *vc = sb + (c_idx - 1) * D;
                    float *dvc = d_sparse_b + (c_idx - 1) * D;
                    for (int v = 0; v < nvec; ++v) {
                        __m512 v_c = _mm512_loadu_ps(vc + v * 16);
                        __m512 dv_c = _mm512_loadu_ps(dvc + v * 16);
                        dv_r[v] = _mm512_add_ps(dv_r[v], _mm512_mul_ps(vg, v_c));
                        dv_c = _mm512_add_ps(dv_c, _mm512_mul_ps(vg, v_r[v]));
                        _mm512_storeu_ps(dvc + v * 16, dv_c);
                    }
                }
                for (int v = 0; v < nvec; ++v) {
                    _mm512_storeu_ps(dvr + v * 16, dv_r[v]);
                }
            }
            continue;
        }
#endif

        for (int64_t r = 0; r < M - 1; ++r) {
            const float *vr = (r == 0) ? db : (sb + (r - 1) * D);
            float *dvr = (r == 0) ? d_dense_b : (d_sparse_b + (r - 1) * D);
            for (int64_t c_idx = r + 1; c_idx < M; ++c_idx) {
                float g = gp[p++];
                const float *vc = sb + (c_idx - 1) * D;
                float *dvc = d_sparse_b + (c_idx - 1) * D;
                int64_t d = 0;
#if defined(__AVX512F__)
                __m512 vg = _mm512_set1_ps(g);
                for (; d + 16 <= D; d += 16) {
                    __m512 v_r = _mm512_loadu_ps(vr + d);
                    __m512 v_c = _mm512_loadu_ps(vc + d);
                    __m512 dv_r = _mm512_loadu_ps(dvr + d);
                    __m512 dv_c = _mm512_loadu_ps(dvc + d);
                    _mm512_storeu_ps(dvr + d, _mm512_add_ps(dv_r, _mm512_mul_ps(vg, v_c)));
                    _mm512_storeu_ps(dvc + d, _mm512_add_ps(dv_c, _mm512_mul_ps(vg, v_r)));
                }
#endif
                for (; d < D; ++d) {
                    dvr[d] = dvr[d] + g * vc[d];
                    dvc[d] = dvc[d] + g * vr[d];
                }
            }
        }
    }
}

static bool rt_op_interact_dot_bwd(RtState *st, const RtSlot *dout,
                                   const RtSlot *dense, const RtSlot *sparse,
                                   int64_t B, int64_t T, int64_t D,
                                   uint64_t *out_h, char *errcode, char *errbuf, size_t errsz) {
    if (st->is_cuda || (dout && dout->is_cuda) || (dense && dense->is_cuda) || (sparse && sparse->is_cuda)) {
        return rt_op_err(errcode, errbuf, errsz, "ERR_INVALID_ARG", "CPU INTERACT_DOT_BWD not supported on CUDA backend");
    }
    if (!dout || !dense || !sparse) {
        return rt_op_err(errcode, errbuf, errsz, "ERR_STALE_HANDLE", "stale INTERACT_DOT_BWD handle");
    }
    if (dout->dtype != DT_F32 || dense->dtype != DT_F32 || sparse->dtype != DT_F32) {
        return rt_op_err(errcode, errbuf, errsz, "ERR_INVALID_ARG", "INTERACT_DOT_BWD requires f32 inputs");
    }
    int64_t P = 0, out_dim = 0, dense_n = 0, sparse_n = 0, dout_n = 0, packed_n = 0;
    if (!rt_interact_compute_dims(B, T, D, &P, &out_dim, &dense_n, &sparse_n, &dout_n) ||
        __builtin_add_overflow(dense_n, sparse_n, &packed_n)) {
        return rt_op_err(errcode, errbuf, errsz, "ERR_INVALID_ARG", "INTERACT_DOT_BWD invalid or overflowing dims");
    }
    if (dout->numel < dout_n || dense->numel < dense_n || sparse->numel < sparse_n) {
        return rt_op_err(errcode, errbuf, errsz, "ERR_RANGE", "INTERACT_DOT_BWD input tensor too small");
    }

    int slot = rt_alloc_slot_ex(st, DT_F32, packed_n, false, out_h, errbuf, errsz);
    if (slot < 0) return rt_op_err(errcode, NULL, 0, "ERR_OOM", "");
    if (packed_n == 0) return true;

    RtInteractBwdCtx ctx;
    ctx.dout = (const float *)dout->host_ptr;
    ctx.dense = (const float *)dense->host_ptr;
    ctx.sparse = (const float *)sparse->host_ptr;
    ctx.out_packed = (float *)st->slots[slot].host_ptr;
    ctx.B = B;
    ctx.T = T;
    ctx.D = D;
    ctx.P = P;
    ctx.out_dim = out_dim;
    ctx.dense_n = dense_n;

    int nt = rt_interact_choose_threads(st, B, out_dim, D);
    rt_pool_run(&st->pool, nt, rt_interact_dot_bwd_worker, &ctx);
    return true;
}

#endif /* ALIEN_ML_RT_INTERACT_OPS_H */
