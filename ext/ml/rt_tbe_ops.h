#ifndef ALIEN_ML_RT_TBE_OPS_H
#define ALIEN_ML_RT_TBE_OPS_H

#include "rt_common.h"

#if defined(__AVX512F__)
#include <immintrin.h>
#endif

/* -------------------------------------------------------------------------
 * Open-Source Table-Batched Embedding (TBE) CPU Operations
 *
 * Implements standard SplitTableBatchedEmbeddingBags primitives on CPU with
 * bit-identical AVX-512F and portable C11 scalar inner loops:
 *   1. rt_op_tbe_fwd          : Fused T-table x B-bag f32 forward (SUM/MEAN/weighted)
 *   2. rt_op_tbe_bwd_adagrad  : O(nnz) active-row dedup + parallel sparse RowWiseAdagrad
 *   3. rt_op_tbe_quant_pack   : Row-wise affine INT8 (4x) & INT4 (8x) table packing
 *   4. rt_op_tbe_quant_fwd    : Fused in-register INT8/INT4 dequant + bag reduction
 * ------------------------------------------------------------------------- */

static inline bool rt_tbe_is_idx_dtype(RtDtype dt) {
    return dt == DT_I64 || dt == DT_I32;
}

/* Lazily initializes st->pool before querying thread count so fresh sessions
 * immediately use multicore workers once work exceeds the minimum thresholds. */
static inline int rt_tbe_choose_threads(RtState *st, int64_t work_elems, int64_t work_items,
                                        int64_t min_elems, int64_t min_items) {
    if (work_elems < min_elems || work_items < min_items) return 1;
    if (!st->pool.initialized) {
        rt_pool_init(&st->pool);
    }
    int nt = st->pool.nthreads;
    if (nt <= 1) return 1;
    if (nt > RT_POOL_MAX_THREADS) nt = RT_POOL_MAX_THREADS;
    if ((int64_t)nt > work_items) nt = (int)work_items;
    return nt;
}

/* Validates table_row_offsets[T+1], bag_offsets[T*B+1], and every index in [0, V_t).
 * Sets *out_total_rows = table_row_offsets[T] and *out_active_nnz = bag_offsets[T*B] - bag_offsets[0]. */
static bool rt_tbe_validate_csr(const RtSlot *row_offs, const RtSlot *indices,
                                const RtSlot *bag_offs, const RtSlot *psw,
                                int64_t B, int64_t T,
                                int64_t *out_total_rows, int64_t *out_active_nnz,
                                char *errcode, char *errbuf, size_t errsz) {
    if (!row_offs || !indices || !bag_offs) {
        return rt_op_err(errcode, errbuf, errsz, "ERR_STALE_HANDLE", "stale TBE CSR handle");
    }
    if (row_offs->is_cuda || indices->is_cuda || bag_offs->is_cuda || (psw && psw->is_cuda)) {
        return rt_op_err(errcode, errbuf, errsz, "ERR_INVALID_ARG", "CPU TBE op not supported on CUDA backend");
    }
    if (!rt_tbe_is_idx_dtype(row_offs->dtype) || !rt_tbe_is_idx_dtype(indices->dtype) ||
        !rt_tbe_is_idx_dtype(bag_offs->dtype)) {
        return rt_op_err(errcode, errbuf, errsz, "ERR_INVALID_ARG", "TBE index/offset tensors must be i64 or i32");
    }
    if (psw && (psw->dtype != DT_F32 || psw->numel < indices->numel)) {
        return rt_op_err(errcode, errbuf, errsz, "ERR_INVALID_ARG", "TBE per_sample_weights must be f32 with numel >= indices.numel");
    }
    int64_t t1 = 0, tb = 0, tb1 = 0;
    if (B < 0 || T < 0 || __builtin_add_overflow(T, 1, &t1) ||
        __builtin_mul_overflow(T, B, &tb) || __builtin_add_overflow(tb, 1, &tb1)) {
        return rt_op_err(errcode, errbuf, errsz, "ERR_INVALID_ARG", "TBE invalid B/T dimensions");
    }
    if (row_offs->numel < t1) {
        return rt_op_err(errcode, errbuf, errsz, "ERR_RANGE", "TBE table_row_offsets shorter than T+1");
    }
    if (bag_offs->numel < tb1) {
        return rt_op_err(errcode, errbuf, errsz, "ERR_RANGE", "TBE bag_offsets shorter than T*B+1");
    }

    int64_t r0 = rt_read_idx_elem(row_offs, 0);
    if (r0 != 0) {
        return rt_op_err(errcode, errbuf, errsz, "ERR_RANGE", "TBE table_row_offsets[0] must be 0");
    }
    int64_t prev_r = r0;
    for (int64_t t = 1; t <= T; ++t) {
        int64_t cur_r = rt_read_idx_elem(row_offs, t);
        if (cur_r < prev_r) {
            return rt_op_err(errcode, errbuf, errsz, "ERR_RANGE", "TBE table_row_offsets not monotonic");
        }
        prev_r = cur_r;
    }

    int64_t L = indices->numel;
    int64_t b0 = rt_read_idx_elem(bag_offs, 0);
    if (b0 < 0 || b0 > L) {
        return rt_op_err(errcode, errbuf, errsz, "ERR_RANGE", "TBE bag_offsets[0] out of range");
    }
    int64_t prev_b = b0;
    for (int64_t i = 1; i <= tb; ++i) {
        int64_t cur_b = rt_read_idx_elem(bag_offs, i);
        if (cur_b < prev_b || cur_b > L) {
            return rt_op_err(errcode, errbuf, errsz, "ERR_RANGE", "TBE bag_offsets non-monotonic or out of range");
        }
        prev_b = cur_b;
    }

    /* Pre-validate every index against its table's local row count [0, V_t). */
    for (int64_t t = 0; t < T; ++t) {
        int64_t t_start = rt_read_idx_elem(row_offs, t);
        int64_t t_end = rt_read_idx_elem(row_offs, t + 1);
        int64_t local_v = t_end - t_start;
        int64_t seg_start = rt_read_idx_elem(bag_offs, t * B);
        int64_t seg_end = rt_read_idx_elem(bag_offs, (t + 1) * B);
        for (int64_t k = seg_start; k < seg_end; ++k) {
            int64_t idx = rt_read_idx_elem(indices, k);
            if (idx < 0 || idx >= local_v) {
                return rt_op_err(errcode, errbuf, errsz, "ERR_RANGE", "TBE index out of table bounds");
            }
        }
    }

    *out_total_rows = prev_r;
    *out_active_nnz = prev_b - b0;
    return true;
}

/* -------------------------------------------------------------------------
 * 1. Fused Multi-Table Batched Embedding Forward (TBE_FWD)
 * ------------------------------------------------------------------------- */

typedef struct {
    const float *weights;
    const RtSlot *row_offs;
    const RtSlot *indices;
    const RtSlot *bag_offs;
    const float *psw;
    float *out;
    int64_t B;
    int64_t T;
    int64_t D;
    int mode;
} RtTbeFwdCtx;

static void rt_tbe_fwd_worker(void *vctx, int tid, int nthreads) {
#if defined(__clang__)
#pragma STDC FP_CONTRACT OFF
#endif
    const RtTbeFwdCtx *c = (const RtTbeFwdCtx *)vctx;
    int64_t B = c->B, T = c->T, D = c->D;
    if (B >= (int64_t)nthreads) {
        int64_t qb = B / nthreads;
        int64_t remb = B % nthreads;
        int64_t b_start = (int64_t)tid * qb + ((int64_t)tid < remb ? (int64_t)tid : remb);
        int64_t b_end = b_start + qb + ((int64_t)tid < remb ? 1 : 0);
        if (b_end > b_start && T > 0 && D > 0) {
            memset(c->out + b_start * T * D, 0,
                   (size_t)(b_end - b_start) * (size_t)T * (size_t)D * sizeof(float));
        }
        for (int64_t t = 0; t < T; ++t) {
            int64_t row_base = rt_read_idx_elem(c->row_offs, t);
            int64_t tb_base = t * B;
            for (int64_t b = b_start; b < b_end; ++b) {
                int64_t tb_idx = tb_base + b;
                int64_t s0 = rt_read_idx_elem(c->bag_offs, tb_idx);
                int64_t s1 = rt_read_idx_elem(c->bag_offs, tb_idx + 1);
                if (s0 >= s1) continue;
                float *dst = c->out + (b * T + t) * D;
                if (!c->psw) {
                    for (int64_t k = s0; k < s1; ++k) {
                        int64_t row = row_base + rt_read_idx_elem(c->indices, k);
                        const float *src = c->weights + row * D;
                        int64_t d = 0;
#if defined(__AVX512F__)
                        for (; d + 16 <= D; d += 16) {
                            __m512 acc = _mm512_loadu_ps(dst + d);
                            __m512 vr = _mm512_loadu_ps(src + d);
                            _mm512_storeu_ps(dst + d, _mm512_add_ps(acc, vr));
                        }
#endif
                        for (; d < D; ++d) dst[d] += src[d];
                    }
                } else {
                    for (int64_t k = s0; k < s1; ++k) {
                        int64_t row = row_base + rt_read_idx_elem(c->indices, k);
                        const float *src = c->weights + row * D;
                        float w = c->psw[k];
                        int64_t d = 0;
#if defined(__AVX512F__)
                        __m512 vw = _mm512_set1_ps(w);
                        for (; d + 16 <= D; d += 16) {
                            __m512 acc = _mm512_loadu_ps(dst + d);
                            __m512 vr = _mm512_loadu_ps(src + d);
                            _mm512_storeu_ps(dst + d, _mm512_add_ps(acc, _mm512_mul_ps(vr, vw)));
                        }
#endif
                        for (; d < D; ++d) dst[d] += src[d] * w;
                    }
                }
                if (c->mode == 1 && (s1 - s0) > 1) {
                    float inv = 1.0f / (float)(s1 - s0);
                    int64_t d = 0;
#if defined(__AVX512F__)
                    __m512 vi = _mm512_set1_ps(inv);
                    for (; d + 16 <= D; d += 16) {
                        _mm512_storeu_ps(dst + d, _mm512_mul_ps(_mm512_loadu_ps(dst + d), vi));
                    }
#endif
                    for (; d < D; ++d) dst[d] *= inv;
                }
            }
        }
        return;
    }

    int64_t total_bags = T * B;
    int64_t q = total_bags / nthreads;
    int64_t rem = total_bags % nthreads;
    int64_t start = (int64_t)tid * q + ((int64_t)tid < rem ? (int64_t)tid : rem);
    int64_t end = start + q + ((int64_t)tid < rem ? 1 : 0);

    if (end > start && D > 0) {
        memset(c->out + start * D, 0, (size_t)(end - start) * (size_t)D * sizeof(float));
    }

    for (int64_t out_idx = start; out_idx < end; ++out_idx) {
        int64_t b = out_idx / T;
        int64_t t = out_idx % T;
        int64_t tb_idx = t * B + b;
        int64_t s0 = rt_read_idx_elem(c->bag_offs, tb_idx);
        int64_t s1 = rt_read_idx_elem(c->bag_offs, tb_idx + 1);
        float *dst = c->out + out_idx * D;
        if (s0 >= s1) continue; /* Output slice is already zeroed above. */

        int64_t row_base = rt_read_idx_elem(c->row_offs, t);
        if (!c->psw) {
            for (int64_t k = s0; k < s1; ++k) {
                int64_t row = row_base + rt_read_idx_elem(c->indices, k);
                const float *src = c->weights + row * D;
                int64_t d = 0;
#if defined(__AVX512F__)
                for (; d + 16 <= D; d += 16) {
                    __m512 acc = _mm512_loadu_ps(dst + d);
                    __m512 vr = _mm512_loadu_ps(src + d);
                    _mm512_storeu_ps(dst + d, _mm512_add_ps(acc, vr));
                }
#endif
                for (; d < D; ++d) dst[d] += src[d];
            }
        } else {
            for (int64_t k = s0; k < s1; ++k) {
                int64_t row = row_base + rt_read_idx_elem(c->indices, k);
                const float *src = c->weights + row * D;
                float w = c->psw[k];
                int64_t d = 0;
#if defined(__AVX512F__)
                __m512 vw = _mm512_set1_ps(w);
                for (; d + 16 <= D; d += 16) {
                    __m512 acc = _mm512_loadu_ps(dst + d);
                    __m512 vr = _mm512_loadu_ps(src + d);
                    _mm512_storeu_ps(dst + d, _mm512_add_ps(acc, _mm512_mul_ps(vr, vw)));
                }
#endif
                for (; d < D; ++d) dst[d] += src[d] * w;
            }
        }

        if (c->mode == 1 && (s1 - s0) > 1) {
            float inv = 1.0f / (float)(s1 - s0);
            int64_t d = 0;
#if defined(__AVX512F__)
            __m512 vi = _mm512_set1_ps(inv);
            for (; d + 16 <= D; d += 16) {
                _mm512_storeu_ps(dst + d, _mm512_mul_ps(_mm512_loadu_ps(dst + d), vi));
            }
#endif
            for (; d < D; ++d) dst[d] *= inv;
        }
    }
}

static bool rt_op_tbe_fwd(RtState *st, const RtSlot *weights, const RtSlot *row_offs,
                          const RtSlot *indices, const RtSlot *bag_offs, const RtSlot *psw,
                          int64_t B, int64_t T, int64_t D, int mode,
                          uint64_t *out_h, char *errcode, char *errbuf, size_t errsz) {
    if (st->is_cuda || (weights && weights->is_cuda)) {
        return rt_op_err(errcode, errbuf, errsz, "ERR_INVALID_ARG", "CPU TBE_FWD not supported on CUDA backend");
    }
    if (!weights || weights->dtype != DT_F32 || D < 0 || (mode != 0 && mode != 1)) {
        return rt_op_err(errcode, errbuf, errsz, "ERR_INVALID_ARG", "invalid TBE_FWD args");
    }
    int64_t total_rows = 0, active_nnz = 0;
    if (!rt_tbe_validate_csr(row_offs, indices, bag_offs, psw, B, T,
                             &total_rows, &active_nnz, errcode, errbuf, errsz)) {
        return false;
    }
    int64_t w_needed = 0, tb = 0, out_numel = 0;
    if (__builtin_mul_overflow(total_rows, D, &w_needed) ||
        weights->numel < w_needed ||
        __builtin_mul_overflow(B, T, &tb) ||
        __builtin_mul_overflow(tb, D, &out_numel)) {
        return rt_op_err(errcode, errbuf, errsz, "ERR_RANGE", "TBE_FWD weights/output shape overflow or underflow");
    }

    bool need_zero = (out_numel == 0 || active_nnz == 0);
    int slot = rt_alloc_slot_ex(st, DT_F32, out_numel, need_zero, out_h, errbuf, errsz);
    if (slot < 0) return rt_op_err(errcode, NULL, 0, "ERR_OOM", "");
    if (need_zero) return true;

    RtTbeFwdCtx ctx;
    ctx.weights = (const float *)weights->host_ptr;
    ctx.row_offs = row_offs;
    ctx.indices = indices;
    ctx.bag_offs = bag_offs;
    ctx.psw = psw ? (const float *)psw->host_ptr : NULL;
    ctx.out = (float *)st->slots[slot].host_ptr;
    ctx.B = B;
    ctx.T = T;
    ctx.D = D;
    ctx.mode = mode;

    int64_t work_elems = out_numel, nnz_d = 0;
    if (!__builtin_mul_overflow(active_nnz, D, &nnz_d) && nnz_d > work_elems) {
        work_elems = nnz_d;
    }
    int nt = rt_tbe_choose_threads(st, work_elems, tb, 8192, 4);
    rt_pool_run(&st->pool, nt, rt_tbe_fwd_worker, &ctx);
    return true;
}

/* -------------------------------------------------------------------------
 * 2. Sparse Active-Row-Only TBE Backward + RowWiseAdagrad (TBE_BWD_ADAGRAD)
 * ------------------------------------------------------------------------- */

static inline uint64_t rt_tbe_hash_row(int64_t row) {
    uint64_t x = (uint64_t)row;
    x ^= x >> 33;
    x *= UINT64_C(0xff51afd7ed558ccd);
    x ^= x >> 33;
    x *= UINT64_C(0xc4ceb9fe1a85ec53);
    x ^= x >> 33;
    return x;
}

static inline void rt_tbe_accum_grad(float *gdst, const float *gsrc, int64_t D, float scale) {
#if defined(__clang__)
#pragma STDC FP_CONTRACT OFF
#endif
    int64_t d = 0;
    if (scale == 1.0f) {
#if defined(__AVX512F__)
        for (; d + 16 <= D; d += 16) {
            __m512 vg = _mm512_loadu_ps(gdst + d);
            __m512 vs = _mm512_loadu_ps(gsrc + d);
            _mm512_storeu_ps(gdst + d, _mm512_add_ps(vg, vs));
        }
#endif
        for (; d < D; ++d) gdst[d] += gsrc[d];
    } else {
#if defined(__AVX512F__)
        __m512 vsc = _mm512_set1_ps(scale);
        for (; d + 16 <= D; d += 16) {
            __m512 vg = _mm512_loadu_ps(gdst + d);
            __m512 vs = _mm512_loadu_ps(gsrc + d);
            _mm512_storeu_ps(gdst + d, _mm512_add_ps(vg, _mm512_mul_ps(vs, vsc)));
        }
#endif
        for (; d < D; ++d) gdst[d] += gsrc[d] * scale;
    }
}

/* Applies one RowWiseAdagrad row update with identical 16-lane reduction order
 * and non-FMA arithmetic across AVX-512F and scalar builds. */
static inline void rt_tbe_adagrad_update_row(float *wr, float *acc_slot, const float *gr,
                                             int64_t D, float lrf, float epsf,
                                             float wdf, float inv_d) {
#if defined(__clang__)
#pragma STDC FP_CONTRACT OFF
#endif
    float sum_sq = 0.0f;
    int64_t d = 0;
    if (wdf == 0.0f) {
        if (D >= 16) {
            float lanes[16];
#if defined(__AVX512F__)
            __m512 vacc = _mm512_setzero_ps();
            for (; d + 16 <= D; d += 16) {
                __m512 vg = _mm512_loadu_ps(gr + d);
                vacc = _mm512_add_ps(vacc, _mm512_mul_ps(vg, vg));
            }
            _mm512_storeu_ps(lanes, vacc);
#else
            for (int k = 0; k < 16; ++k) lanes[k] = 0.0f;
            for (; d + 16 <= D; d += 16) {
                for (int k = 0; k < 16; ++k) {
                    float g = gr[d + k];
                    lanes[k] += g * g;
                }
            }
#endif
            for (int k = 0; k < 16; ++k) sum_sq += lanes[k];
        }
        for (; d < D; ++d) sum_sq += gr[d] * gr[d];
    } else {
        if (D >= 16) {
            float lanes[16];
#if defined(__AVX512F__)
            __m512 vacc = _mm512_setzero_ps();
            __m512 vwd = _mm512_set1_ps(wdf);
            for (; d + 16 <= D; d += 16) {
                __m512 vg = _mm512_loadu_ps(gr + d);
                __m512 vw = _mm512_loadu_ps(wr + d);
                __m512 vge = _mm512_add_ps(vg, _mm512_mul_ps(vwd, vw));
                vacc = _mm512_add_ps(vacc, _mm512_mul_ps(vge, vge));
            }
            _mm512_storeu_ps(lanes, vacc);
#else
            for (int k = 0; k < 16; ++k) lanes[k] = 0.0f;
            for (; d + 16 <= D; d += 16) {
                for (int k = 0; k < 16; ++k) {
                    float ge = gr[d + k] + wdf * wr[d + k];
                    lanes[k] += ge * ge;
                }
            }
#endif
            for (int k = 0; k < 16; ++k) sum_sq += lanes[k];
        }
        for (; d < D; ++d) {
            float ge = gr[d] + wdf * wr[d];
            sum_sq += ge * ge;
        }
    }

    float new_acc = (sum_sq == 0.0f) ? *acc_slot : (*acc_slot + sum_sq * inv_d);
    *acc_slot = new_acc;

    if (sum_sq != 0.0f || wdf != 0.0f) {
        float step = lrf / (sqrtf(new_acc) + epsf);
        d = 0;
        if (wdf == 0.0f) {
#if defined(__AVX512F__)
            __m512 vstep = _mm512_set1_ps(step);
            for (; d + 16 <= D; d += 16) {
                __m512 vw = _mm512_loadu_ps(wr + d);
                __m512 vg = _mm512_loadu_ps(gr + d);
                _mm512_storeu_ps(wr + d, _mm512_sub_ps(vw, _mm512_mul_ps(vg, vstep)));
            }
#endif
            for (; d < D; ++d) wr[d] -= gr[d] * step;
        } else {
#if defined(__AVX512F__)
            __m512 vstep = _mm512_set1_ps(step);
            __m512 vwd = _mm512_set1_ps(wdf);
            for (; d + 16 <= D; d += 16) {
                __m512 vw = _mm512_loadu_ps(wr + d);
                __m512 vg = _mm512_loadu_ps(gr + d);
                __m512 vge = _mm512_add_ps(vg, _mm512_mul_ps(vwd, vw));
                _mm512_storeu_ps(wr + d, _mm512_sub_ps(vw, _mm512_mul_ps(vge, vstep)));
            }
#endif
            for (; d < D; ++d) {
                float ge = gr[d] + wdf * wr[d];
                wr[d] -= ge * step;
            }
        }
    }
}

typedef struct {
    int64_t *ht_keys;
    int64_t *ht_vals;
    int64_t *active_rows;
    float *active_grads;
} RtTbeBwdThreadScratch;

typedef struct {
    const RtSlot *row_offs;
    const RtSlot *indices;
    const RtSlot *bag_offs;
    const float *dout_p;
    const float *psw_p;
    float *w_out;
    float *acc_out;
    const int64_t *thr_tables;
    int64_t thr_tbl_off[RT_POOL_MAX_THREADS + 1];
    RtTbeBwdThreadScratch scratch[RT_POOL_MAX_THREADS];
    int64_t thr_active[RT_POOL_MAX_THREADS];
    int64_t B;
    int64_t T;
    int64_t D;
    float lrf;
    float epsf;
    float wdf;
    float inv_d;
    int mode;
} RtTbeBwdTableCtx;

/* Processes each thread's strictly disjoint table set through fused dedup+grad
 * accumulation and sparse RowWiseAdagrad with zero shared writes. */
static void rt_tbe_bwd_table_worker(void *vctx, int tid, int nthreads) {
    (void)nthreads;
    RtTbeBwdTableCtx *c = (RtTbeBwdTableCtx *)vctx;
    RtTbeBwdThreadScratch *sc = &c->scratch[tid];
    int64_t B = c->B, T = c->T, D = c->D;
    int64_t t_beg = c->thr_tbl_off[tid];
    int64_t t_end = c->thr_tbl_off[tid + 1];
    int64_t local_total_active = 0;

    for (int64_t ti = t_beg; ti < t_end; ++ti) {
        int64_t t = c->thr_tables[ti];
        int64_t row_base = rt_read_idx_elem(c->row_offs, t);
        int64_t local_v = rt_read_idx_elem(c->row_offs, t + 1) - row_base;
        int64_t seg_start = rt_read_idx_elem(c->bag_offs, t * B);
        int64_t seg_end = rt_read_idx_elem(c->bag_offs, (t + 1) * B);
        int64_t nnz_t = seg_end - seg_start;
        if (nnz_t <= 0) continue;

        int64_t cap_t = (nnz_t < local_v) ? nnz_t : local_v;
        size_t ht_cap = 16;
        size_t min_cap = (size_t)cap_t * (size_t)2;
        while (ht_cap < min_cap) ht_cap <<= 1;
        size_t ht_mask = ht_cap - 1;

        int64_t *ht_keys = sc->ht_keys;
        int64_t *ht_vals = sc->ht_vals;
        int64_t *active_rows = sc->active_rows;
        float *active_grads = sc->active_grads;
        for (size_t i = 0; i < ht_cap; ++i) ht_keys[i] = -1;

        /* Fused Pass 1 + 2: Deduplicate global row IDs and accumulate gradients in exact bag order. */
        int64_t n_act = 0;
        for (int64_t b = 0; b < B; ++b) {
            int64_t tb_idx = t * B + b;
            int64_t s0 = rt_read_idx_elem(c->bag_offs, tb_idx);
            int64_t s1 = rt_read_idx_elem(c->bag_offs, tb_idx + 1);
            if (s0 >= s1) continue;
            const float *gsrc = c->dout_p + (b * T + t) * D;
            float inv_cnt = (c->mode == 1) ? (1.0f / (float)(s1 - s0)) : 1.0f;
            for (int64_t k = s0; k < s1; ++k) {
                int64_t grow = row_base + rt_read_idx_elem(c->indices, k);
                size_t h = (size_t)rt_tbe_hash_row(grow) & ht_mask;
                int64_t slot_id = -1;
                for (;;) {
                    int64_t key = ht_keys[h];
                    if (key == grow) {
                        slot_id = ht_vals[h];
                        break;
                    }
                    if (key == -1) {
                        slot_id = n_act++;
                        ht_keys[h] = grow;
                        ht_vals[h] = slot_id;
                        active_rows[slot_id] = grow;
                        memset(active_grads + slot_id * D, 0, (size_t)D * sizeof(float));
                        break;
                    }
                    h = (h + 1) & ht_mask;
                }
                float scale = c->psw_p ? (c->psw_p[k] * inv_cnt) : inv_cnt;
                rt_tbe_accum_grad(active_grads + slot_id * D, gsrc, D, scale);
            }
        }

        /* Pass 3: Sparse RowWiseAdagrad update on table t's disjoint global rows. */
        for (int64_t u = 0; u < n_act; ++u) {
            int64_t row = active_rows[u];
            rt_tbe_adagrad_update_row(c->w_out + row * D, &c->acc_out[row],
                                      active_grads + u * D, D,
                                      c->lrf, c->epsf, c->wdf, c->inv_d);
        }
        local_total_active += n_act;
    }

    c->thr_active[tid] = local_total_active;
}

static inline int rt_tbe_row_owner(int64_t grow, int nt, int shift) {
    return (int)(((uint64_t)grow >> shift) % (uint64_t)nt);
}

typedef struct {
    const RtSlot *row_offs;
    const RtSlot *indices;
    const RtSlot *bag_offs;
    const float *dout_p;
    const float *psw_p;
    float *w_out;
    float *acc_out;
    RtTbeBwdThreadScratch scratch[RT_POOL_MAX_THREADS];
    size_t thr_ht_cap[RT_POOL_MAX_THREADS];
    int64_t thr_nnz[RT_POOL_MAX_THREADS];
    int64_t thr_active[RT_POOL_MAX_THREADS];
    int64_t B;
    int64_t T;
    int64_t D;
    float lrf;
    float epsf;
    float wdf;
    float inv_d;
    int mode;
    int shift;
    int nt;
} RtTbeBwdRowCtx;

/* Counts how many active indices belong to each thread's disjoint cyclic row blocks. */
static void rt_tbe_bwd_row_count_worker(void *vctx, int tid, int nthreads) {
    (void)nthreads;
    RtTbeBwdRowCtx *c = (RtTbeBwdRowCtx *)vctx;
    int nt = c->nt;
    int shift = c->shift;
    int64_t B = c->B, T = c->T;
    int64_t count = 0;
    for (int64_t t = 0; t < T; ++t) {
        int64_t row_base = rt_read_idx_elem(c->row_offs, t);
        int64_t seg_start = rt_read_idx_elem(c->bag_offs, t * B);
        int64_t seg_end = rt_read_idx_elem(c->bag_offs, (t + 1) * B);
        for (int64_t k = seg_start; k < seg_end; ++k) {
            int64_t grow = row_base + rt_read_idx_elem(c->indices, k);
            if (rt_tbe_row_owner(grow, nt, shift) == tid) count++;
        }
    }
    c->thr_nnz[tid] = count;
}

/* Processes each thread's disjoint cyclic row blocks through fused dedup+grad
 * accumulation and sparse RowWiseAdagrad with zero shared writes. */
static void rt_tbe_bwd_row_worker(void *vctx, int tid, int nthreads) {
    (void)nthreads;
    RtTbeBwdRowCtx *c = (RtTbeBwdRowCtx *)vctx;
    if (c->thr_nnz[tid] <= 0) {
        c->thr_active[tid] = 0;
        return;
    }
    RtTbeBwdThreadScratch *sc = &c->scratch[tid];
    size_t ht_cap = c->thr_ht_cap[tid];
    size_t ht_mask = ht_cap - 1;
    int64_t *ht_keys = sc->ht_keys;
    int64_t *ht_vals = sc->ht_vals;
    int64_t *active_rows = sc->active_rows;
    float *active_grads = sc->active_grads;
    for (size_t i = 0; i < ht_cap; ++i) ht_keys[i] = -1;

    int nt = c->nt;
    int shift = c->shift;
    int64_t B = c->B, T = c->T, D = c->D;
    int64_t n_act = 0;

    for (int64_t t = 0; t < T; ++t) {
        int64_t row_base = rt_read_idx_elem(c->row_offs, t);
        for (int64_t b = 0; b < B; ++b) {
            int64_t tb_idx = t * B + b;
            int64_t s0 = rt_read_idx_elem(c->bag_offs, tb_idx);
            int64_t s1 = rt_read_idx_elem(c->bag_offs, tb_idx + 1);
            if (s0 >= s1) continue;
            const float *gsrc = c->dout_p + (b * T + t) * D;
            float inv_cnt = (c->mode == 1) ? (1.0f / (float)(s1 - s0)) : 1.0f;
            for (int64_t k = s0; k < s1; ++k) {
                int64_t grow = row_base + rt_read_idx_elem(c->indices, k);
                if (rt_tbe_row_owner(grow, nt, shift) != tid) continue;
                size_t h = (size_t)rt_tbe_hash_row(grow) & ht_mask;
                int64_t slot_id = -1;
                for (;;) {
                    int64_t key = ht_keys[h];
                    if (key == grow) {
                        slot_id = ht_vals[h];
                        break;
                    }
                    if (key == -1) {
                        slot_id = n_act++;
                        ht_keys[h] = grow;
                        ht_vals[h] = slot_id;
                        active_rows[slot_id] = grow;
                        memset(active_grads + slot_id * D, 0, (size_t)D * sizeof(float));
                        break;
                    }
                    h = (h + 1) & ht_mask;
                }
                float scale = c->psw_p ? (c->psw_p[k] * inv_cnt) : inv_cnt;
                rt_tbe_accum_grad(active_grads + slot_id * D, gsrc, D, scale);
            }
        }
    }

    for (int64_t u = 0; u < n_act; ++u) {
        int64_t row = active_rows[u];
        rt_tbe_adagrad_update_row(c->w_out + row * D, &c->acc_out[row],
                                  active_grads + u * D, D,
                                  c->lrf, c->epsf, c->wdf, c->inv_d);
    }
    c->thr_active[tid] = n_act;
}

/* Sorts non-empty table indices by descending nnz_t using in-place heapsort
 * so greedy min-load thread assignment balances skewed tables cleanly. */
static void rt_tbe_sort_tables_desc(int64_t *order, const int64_t *nnz_by_t, int64_t n) {
    for (int64_t i = n / 2 - 1; i >= 0; --i) {
        int64_t root = i;
        while (root * 2 + 1 < n) {
            int64_t child = root * 2 + 1;
            if (child + 1 < n && nnz_by_t[order[child + 1]] < nnz_by_t[order[child]]) {
                child++;
            }
            if (nnz_by_t[order[root]] <= nnz_by_t[order[child]]) break;
            int64_t tmp = order[root];
            order[root] = order[child];
            order[child] = tmp;
            root = child;
        }
    }
    for (int64_t end = n - 1; end > 0; --end) {
        int64_t tmp = order[0];
        order[0] = order[end];
        order[end] = tmp;
        int64_t root = 0;
        while (root * 2 + 1 < end) {
            int64_t child = root * 2 + 1;
            if (child + 1 < end && nnz_by_t[order[child + 1]] < nnz_by_t[order[child]]) {
                child++;
            }
            if (nnz_by_t[order[root]] <= nnz_by_t[order[child]]) break;
            int64_t sw = order[root];
            order[root] = order[child];
            order[child] = sw;
            root = child;
        }
    }
}

static bool rt_tbe_bwd_prepare_outputs(RtState *st, RtSlot *weights, RtSlot *row_acc,
                                       bool in_place, uint64_t *out_w_h, uint64_t *out_acc_h,
                                       float **out_w_ptr, float **out_acc_ptr,
                                       char *errcode, char *errbuf, size_t errsz) {
    if (in_place) {
        *out_w_ptr = (float *)weights->host_ptr;
        *out_acc_ptr = (float *)row_acc->host_ptr;
        return true;
    }
    int ws = rt_alloc_slot_ex(st, DT_F32, weights->numel, false, out_w_h, errbuf, errsz);
    if (ws < 0) return rt_op_err(errcode, NULL, 0, "ERR_OOM", "");
    int as = rt_alloc_slot_ex(st, DT_F32, row_acc->numel, false, out_acc_h, errbuf, errsz);
    if (as < 0) {
        rt_free_slot_idx(st, ws);
        *out_w_h = 0;
        return rt_op_err(errcode, NULL, 0, "ERR_OOM", "");
    }
    if (weights->nbytes > 0) memcpy(st->slots[ws].host_ptr, weights->host_ptr, weights->nbytes);
    if (row_acc->nbytes > 0) memcpy(st->slots[as].host_ptr, row_acc->host_ptr, row_acc->nbytes);
    *out_w_ptr = (float *)st->slots[ws].host_ptr;
    *out_acc_ptr = (float *)st->slots[as].host_ptr;
    return true;
}

/* Core sparse O(nnz) TBE backward + RowWiseAdagrad update.
 * When in_place=true, updates weights and row_acc directly without copying inactive rows.
 * When in_place=false, allocates fresh output slots for weights and row_acc.
 * Sets *out_active_rows to the exact number of unique active rows updated. */
static bool rt_op_tbe_bwd_adagrad_core(RtState *st,
                                       RtSlot *weights, RtSlot *row_acc,
                                       const RtSlot *dout, const RtSlot *row_offs,
                                       const RtSlot *indices, const RtSlot *bag_offs,
                                       const RtSlot *psw,
                                       int64_t B, int64_t T, int64_t D,
                                       double lr, double eps, double wd,
                                       int mode, bool in_place,
                                       uint64_t *out_w_h, uint64_t *out_acc_h,
                                       int64_t *out_active_rows,
                                       char *errcode, char *errbuf, size_t errsz) {
    if (st->is_cuda || (weights && weights->is_cuda) || (row_acc && row_acc->is_cuda) ||
        (dout && dout->is_cuda)) {
        return rt_op_err(errcode, errbuf, errsz, "ERR_INVALID_ARG", "CPU TBE_BWD_ADAGRAD not supported on CUDA backend");
    }
    if (!weights || !row_acc || !dout ||
        weights->dtype != DT_F32 || row_acc->dtype != DT_F32 || dout->dtype != DT_F32 ||
        D <= 0 || (mode != 0 && mode != 1) ||
        !isfinite(lr) || lr < 0.0 ||
        !isfinite(eps) || eps <= 0.0 ||
        !isfinite(wd) || wd < 0.0) {
        return rt_op_err(errcode, errbuf, errsz, "ERR_INVALID_ARG", "invalid TBE_BWD_ADAGRAD args");
    }
    if (in_place && (weights == row_acc || weights == dout || row_acc == dout)) {
        return rt_op_err(errcode, errbuf, errsz, "ERR_INVALID_ARG", "TBE_BWD_ADAGRAD in_place handles must not alias");
    }

    int64_t total_rows = 0, active_nnz = 0;
    if (!rt_tbe_validate_csr(row_offs, indices, bag_offs, psw, B, T,
                             &total_rows, &active_nnz, errcode, errbuf, errsz)) {
        return false;
    }

    int64_t w_needed = 0, tb = 0, dout_needed = 0;
    if (__builtin_mul_overflow(total_rows, D, &w_needed) ||
        weights->numel < w_needed ||
        row_acc->numel < total_rows ||
        __builtin_mul_overflow(B, T, &tb) ||
        __builtin_mul_overflow(tb, D, &dout_needed) ||
        dout->numel < dout_needed) {
        return rt_op_err(errcode, errbuf, errsz, "ERR_RANGE", "TBE_BWD_ADAGRAD tensor size mismatch");
    }

    /* Zero active indices: fast path without touching any rows. */
    if (active_nnz == 0 || B == 0 || T == 0) {
        if (out_active_rows) *out_active_rows = 0;
        if (in_place) return true;
        float *w_dummy = NULL, *acc_dummy = NULL;
        return rt_tbe_bwd_prepare_outputs(st, weights, row_acc, false, out_w_h, out_acc_h,
                                          &w_dummy, &acc_dummy, errcode, errbuf, errsz);
    }

    float lrf = (float)lr;
    float epsf = (float)eps;
    float wdf = (float)wd;
    float inv_d = 1.0f / (float)D;
    const float *dout_p = (const float *)dout->host_ptr;
    const float *psw_p = psw ? (const float *)psw->host_ptr : NULL;

    int64_t work_elems = 0;
    if (__builtin_mul_overflow(active_nnz, D, &work_elems)) work_elems = INT64_MAX;
    /* In-place psw aliasing weights/row_acc must read all psw before any in-place
     * update, so route to sequential Path C (zero races, exact base semantics). */
    bool psw_aliases_out = in_place && psw && (psw == weights || psw == row_acc);
    int max_nt = psw_aliases_out ? 1 : rt_tbe_choose_threads(st, work_elems, active_nnz, 8192, 64);

    /* Fast path A: Per-table parallel execution when multiple balanced tables exist.
     * Distinct tables own strictly disjoint global row ranges [row_offs[t], row_offs[t+1]),
     * allowing all 3 passes (dedup, grad accumulation, Adagrad) to run lock-free in L2. */
    if (max_nt > 1 && T >= 2) {
        int64_t non_empty = 0, max_t_nnz = 0;
        for (int64_t t = 0; t < T; ++t) {
            int64_t nnz_t = rt_read_idx_elem(bag_offs, (t + 1) * B) - rt_read_idx_elem(bag_offs, t * B);
            if (nnz_t > 0) {
                non_empty++;
                if (nnz_t > max_t_nnz) max_t_nnz = nnz_t;
            }
        }
        if (non_empty >= 2 && (non_empty >= max_nt || max_t_nnz <= active_nnz / 2)) {
            int nt = ((int64_t)max_nt < non_empty) ? max_nt : (int)non_empty;
            int64_t *nnz_by_t = (int64_t *)malloc((size_t)T * sizeof(int64_t));
            int64_t *cap_by_t = (int64_t *)malloc((size_t)T * sizeof(int64_t));
            int64_t *order = (int64_t *)malloc((size_t)non_empty * sizeof(int64_t));
            int *owner_by_ord = (int *)malloc((size_t)non_empty * sizeof(int));
            int64_t *thr_tables = (int64_t *)malloc((size_t)non_empty * sizeof(int64_t));
            if (!nnz_by_t || !cap_by_t || !order || !owner_by_ord || !thr_tables) {
                free(nnz_by_t); free(cap_by_t); free(order); free(owner_by_ord); free(thr_tables);
                return rt_op_err(errcode, errbuf, errsz, "ERR_OOM", "TBE_BWD_ADAGRAD table schedule OOM");
            }
            int64_t oi = 0;
            for (int64_t t = 0; t < T; ++t) {
                int64_t nnz_t = rt_read_idx_elem(bag_offs, (t + 1) * B) - rt_read_idx_elem(bag_offs, t * B);
                int64_t local_v = rt_read_idx_elem(row_offs, t + 1) - rt_read_idx_elem(row_offs, t);
                nnz_by_t[t] = nnz_t;
                cap_by_t[t] = (nnz_t < local_v) ? nnz_t : local_v;
                if (nnz_t > 0) order[oi++] = t;
            }
            rt_tbe_sort_tables_desc(order, nnz_by_t, non_empty);

            int64_t thr_load[RT_POOL_MAX_THREADS] = {0};
            int64_t thr_cnt[RT_POOL_MAX_THREADS] = {0};
            int64_t thr_max_cap[RT_POOL_MAX_THREADS] = {0};
            for (int64_t i = 0; i < non_empty; ++i) {
                int64_t t = order[i];
                int best = 0;
                for (int r = 1; r < nt; ++r) {
                    if (thr_load[r] < thr_load[best]) best = r;
                }
                owner_by_ord[i] = best;
                thr_load[best] += nnz_by_t[t];
                thr_cnt[best]++;
                if (cap_by_t[t] > thr_max_cap[best]) thr_max_cap[best] = cap_by_t[t];
            }

            RtTbeBwdTableCtx tctx;
            memset(&tctx, 0, sizeof(tctx));
            tctx.row_offs = row_offs;
            tctx.indices = indices;
            tctx.bag_offs = bag_offs;
            tctx.dout_p = dout_p;
            tctx.psw_p = psw_p;
            tctx.thr_tables = thr_tables;
            tctx.B = B;
            tctx.T = T;
            tctx.D = D;
            tctx.lrf = lrf;
            tctx.epsf = epsf;
            tctx.wdf = wdf;
            tctx.inv_d = inv_d;
            tctx.mode = mode;

            int64_t thr_cur[RT_POOL_MAX_THREADS];
            tctx.thr_tbl_off[0] = 0;
            for (int r = 0; r < nt; ++r) {
                thr_cur[r] = tctx.thr_tbl_off[r];
                tctx.thr_tbl_off[r + 1] = tctx.thr_tbl_off[r] + thr_cnt[r];
            }
            for (int64_t i = 0; i < non_empty; ++i) {
                int r = owner_by_ord[i];
                thr_tables[thr_cur[r]++] = order[i];
            }
            free(nnz_by_t); free(cap_by_t); free(order); free(owner_by_ord);

            /* Pre-allocate per-thread scratch atomically before mutating outputs. */
            bool alloc_ok = true;
            for (int r = 0; r < nt; ++r) {
                size_t min_cap = 0, grad_elems = 0;
                if (__builtin_mul_overflow((size_t)thr_max_cap[r], (size_t)2, &min_cap) ||
                    min_cap > (size_t)(1ULL << 30) ||
                    __builtin_mul_overflow((size_t)thr_max_cap[r], (size_t)D, &grad_elems)) {
                    alloc_ok = false;
                    break;
                }
                size_t ht_cap = 16;
                while (ht_cap < min_cap) ht_cap <<= 1;
                tctx.scratch[r].ht_keys = (int64_t *)malloc(ht_cap * sizeof(int64_t));
                tctx.scratch[r].ht_vals = (int64_t *)malloc(ht_cap * sizeof(int64_t));
                tctx.scratch[r].active_rows = (int64_t *)malloc((size_t)thr_max_cap[r] * sizeof(int64_t));
                tctx.scratch[r].active_grads = (float *)malloc(grad_elems * sizeof(float));
                if (!tctx.scratch[r].ht_keys || !tctx.scratch[r].ht_vals ||
                    !tctx.scratch[r].active_rows || !tctx.scratch[r].active_grads) {
                    alloc_ok = false;
                    break;
                }
            }
            if (!alloc_ok) {
                for (int r = 0; r < nt; ++r) {
                    free(tctx.scratch[r].ht_keys);
                    free(tctx.scratch[r].ht_vals);
                    free(tctx.scratch[r].active_rows);
                    free(tctx.scratch[r].active_grads);
                }
                free(thr_tables);
                return rt_op_err(errcode, errbuf, errsz, "ERR_OOM", "TBE_BWD_ADAGRAD per-thread scratch OOM");
            }

            if (!rt_tbe_bwd_prepare_outputs(st, weights, row_acc, in_place, out_w_h, out_acc_h,
                                            &tctx.w_out, &tctx.acc_out, errcode, errbuf, errsz)) {
                for (int r = 0; r < nt; ++r) {
                    free(tctx.scratch[r].ht_keys);
                    free(tctx.scratch[r].ht_vals);
                    free(tctx.scratch[r].active_rows);
                    free(tctx.scratch[r].active_grads);
                }
                free(thr_tables);
                return false;
            }

            rt_pool_run(&st->pool, nt, rt_tbe_bwd_table_worker, &tctx);

            int64_t total_active = 0;
            for (int r = 0; r < nt; ++r) {
                total_active += tctx.thr_active[r];
                free(tctx.scratch[r].ht_keys);
                free(tctx.scratch[r].ht_vals);
                free(tctx.scratch[r].active_rows);
                free(tctx.scratch[r].active_grads);
            }
            free(thr_tables);
            if (out_active_rows) *out_active_rows = total_active;
            return true;
        }
    }

    /* Fast path B: Cyclic row-block parallel execution for single-table or skewed-table workloads.
     * Every global row belongs to exactly one thread via (row >> shift) % nt, enabling
     * lock-free parallel Pass 1+2+3 with zero false sharing and exact sequential bag order. */
    if (max_nt > 1 && total_rows >= 2) {
        int nt = ((int64_t)max_nt < total_rows) ? max_nt : (int)total_rows;
        int shift = (total_rows >= (int64_t)nt * 32) ? 4 : 0;
        int64_t n_blocks = ((total_rows - 1) >> shift) + 1;
        int64_t max_blks = (n_blocks / (int64_t)nt) + ((n_blocks % (int64_t)nt) ? 1 : 0);
        int64_t max_owned = total_rows;
        int64_t scaled_owned = 0;
        if (!__builtin_mul_overflow(max_blks, (int64_t)1 << shift, &scaled_owned) &&
            scaled_owned < max_owned) {
            max_owned = scaled_owned;
        }

        RtTbeBwdRowCtx rctx;
        memset(&rctx, 0, sizeof(rctx));
        rctx.row_offs = row_offs;
        rctx.indices = indices;
        rctx.bag_offs = bag_offs;
        rctx.dout_p = dout_p;
        rctx.psw_p = psw_p;
        rctx.B = B;
        rctx.T = T;
        rctx.D = D;
        rctx.lrf = lrf;
        rctx.epsf = epsf;
        rctx.wdf = wdf;
        rctx.inv_d = inv_d;
        rctx.mode = mode;
        rctx.shift = shift;
        rctx.nt = nt;

        rt_pool_run(&st->pool, nt, rt_tbe_bwd_row_count_worker, &rctx);

        bool alloc_ok = true;
        for (int r = 0; r < nt; ++r) {
            int64_t cap_r = (rctx.thr_nnz[r] < max_owned) ? rctx.thr_nnz[r] : max_owned;
            if (cap_r <= 0) continue;
            size_t min_cap = 0, grad_elems = 0;
            if (__builtin_mul_overflow((size_t)cap_r, (size_t)2, &min_cap) ||
                min_cap > (size_t)(1ULL << 30) ||
                __builtin_mul_overflow((size_t)cap_r, (size_t)D, &grad_elems)) {
                alloc_ok = false;
                break;
            }
            size_t ht_cap = 16;
            while (ht_cap < min_cap) ht_cap <<= 1;
            rctx.thr_ht_cap[r] = ht_cap;
            rctx.scratch[r].ht_keys = (int64_t *)malloc(ht_cap * sizeof(int64_t));
            rctx.scratch[r].ht_vals = (int64_t *)malloc(ht_cap * sizeof(int64_t));
            rctx.scratch[r].active_rows = (int64_t *)malloc((size_t)cap_r * sizeof(int64_t));
            rctx.scratch[r].active_grads = (float *)malloc(grad_elems * sizeof(float));
            if (!rctx.scratch[r].ht_keys || !rctx.scratch[r].ht_vals ||
                !rctx.scratch[r].active_rows || !rctx.scratch[r].active_grads) {
                alloc_ok = false;
                break;
            }
        }
        if (!alloc_ok) {
            for (int r = 0; r < nt; ++r) {
                free(rctx.scratch[r].ht_keys);
                free(rctx.scratch[r].ht_vals);
                free(rctx.scratch[r].active_rows);
                free(rctx.scratch[r].active_grads);
            }
            return rt_op_err(errcode, errbuf, errsz, "ERR_OOM", "TBE_BWD_ADAGRAD row-partition scratch OOM");
        }

        if (!rt_tbe_bwd_prepare_outputs(st, weights, row_acc, in_place, out_w_h, out_acc_h,
                                        &rctx.w_out, &rctx.acc_out, errcode, errbuf, errsz)) {
            for (int r = 0; r < nt; ++r) {
                free(rctx.scratch[r].ht_keys);
                free(rctx.scratch[r].ht_vals);
                free(rctx.scratch[r].active_rows);
                free(rctx.scratch[r].active_grads);
            }
            return false;
        }

        rt_pool_run(&st->pool, nt, rt_tbe_bwd_row_worker, &rctx);

        int64_t total_active = 0;
        for (int r = 0; r < nt; ++r) {
            total_active += rctx.thr_active[r];
            free(rctx.scratch[r].ht_keys);
            free(rctx.scratch[r].ht_vals);
            free(rctx.scratch[r].active_rows);
            free(rctx.scratch[r].active_grads);
        }
        if (out_active_rows) *out_active_rows = total_active;
        return true;
    }

    /* Path C: Sequential fused dedup + grad accumulation + RowWiseAdagrad for small batches. */
    int64_t cap_total = (active_nnz < total_rows) ? active_nnz : total_rows;
    size_t ht_cap = 16;
    size_t min_cap = 0, grad_elems = 0;
    if (__builtin_mul_overflow((size_t)cap_total, (size_t)2, &min_cap) || min_cap > (size_t)(1ULL << 30) ||
        __builtin_mul_overflow((size_t)cap_total, (size_t)D, &grad_elems)) {
        return rt_op_err(errcode, errbuf, errsz, "ERR_OOM", "TBE_BWD_ADAGRAD active nnz too large");
    }
    while (ht_cap < min_cap) ht_cap <<= 1;
    size_t ht_mask = ht_cap - 1;

    int64_t *ht_keys = (int64_t *)malloc(ht_cap * sizeof(int64_t));
    int64_t *ht_vals = (int64_t *)malloc(ht_cap * sizeof(int64_t));
    int64_t *active_rows = (int64_t *)malloc((size_t)cap_total * sizeof(int64_t));
    float *active_grads = (float *)malloc(grad_elems * sizeof(float));
    if (!ht_keys || !ht_vals || !active_rows || !active_grads) {
        free(ht_keys); free(ht_vals); free(active_rows); free(active_grads);
        return rt_op_err(errcode, errbuf, errsz, "ERR_OOM", "TBE_BWD_ADAGRAD scratch OOM");
    }
    for (size_t i = 0; i < ht_cap; ++i) ht_keys[i] = -1;

    int64_t n_active = 0;
    for (int64_t t = 0; t < T; ++t) {
        int64_t row_base = rt_read_idx_elem(row_offs, t);
        for (int64_t b = 0; b < B; ++b) {
            int64_t tb_idx = t * B + b;
            int64_t s0 = rt_read_idx_elem(bag_offs, tb_idx);
            int64_t s1 = rt_read_idx_elem(bag_offs, tb_idx + 1);
            if (s0 >= s1) continue;
            const float *gsrc = dout_p + (b * T + t) * D;
            float inv_cnt = (mode == 1) ? (1.0f / (float)(s1 - s0)) : 1.0f;
            for (int64_t k = s0; k < s1; ++k) {
                int64_t grow = row_base + rt_read_idx_elem(indices, k);
                size_t h = (size_t)rt_tbe_hash_row(grow) & ht_mask;
                int64_t slot_id = -1;
                for (;;) {
                    int64_t key = ht_keys[h];
                    if (key == grow) {
                        slot_id = ht_vals[h];
                        break;
                    }
                    if (key == -1) {
                        slot_id = n_active++;
                        ht_keys[h] = grow;
                        ht_vals[h] = slot_id;
                        active_rows[slot_id] = grow;
                        memset(active_grads + slot_id * D, 0, (size_t)D * sizeof(float));
                        break;
                    }
                    h = (h + 1) & ht_mask;
                }
                float scale = psw_p ? (psw_p[k] * inv_cnt) : inv_cnt;
                rt_tbe_accum_grad(active_grads + slot_id * D, gsrc, D, scale);
            }
        }
    }
    free(ht_keys);
    free(ht_vals);

    float *w_out = NULL;
    float *acc_out = NULL;
    if (!rt_tbe_bwd_prepare_outputs(st, weights, row_acc, in_place, out_w_h, out_acc_h,
                                    &w_out, &acc_out, errcode, errbuf, errsz)) {
        free(active_rows); free(active_grads);
        return false;
    }

    for (int64_t u = 0; u < n_active; ++u) {
        int64_t row = active_rows[u];
        rt_tbe_adagrad_update_row(w_out + row * D, &acc_out[row],
                                  active_grads + u * D, D,
                                  lrf, epsf, wdf, inv_d);
    }

    free(active_rows);
    free(active_grads);
    if (out_active_rows) *out_active_rows = n_active;
    return true;
}

/* -------------------------------------------------------------------------
 * 3. Row-Wise Affine INT8 & INT4 Quantization Packing (TBE_QUANT_PACK)
 * ------------------------------------------------------------------------- */

/* Computes quantized integer code in [0, qmax_d] using double precision and
 * clamps before converting to int so extreme finite ranges never trigger NaN or UB. */
static inline uint8_t rt_tbe_quant_scalar(float v, float mn, double scale_d, double qmax_d) {
    double qf = floor(((double)v - (double)mn) / scale_d + 0.5);
    if (!(qf > 0.0)) return 0u;
    if (qf >= qmax_d) return (uint8_t)(int)qmax_d;
    return (uint8_t)(int)qf;
}

static bool rt_op_tbe_quant_pack(RtState *st, const RtSlot *weights,
                                 int64_t rows, int64_t D, int bits,
                                 uint64_t *out_q_h, uint64_t *out_p_h,
                                 char *errcode, char *errbuf, size_t errsz) {
    if (st->is_cuda || (weights && weights->is_cuda)) {
        return rt_op_err(errcode, errbuf, errsz, "ERR_INVALID_ARG", "CPU TBE_QUANT_PACK not supported on CUDA backend");
    }
    if (!weights || weights->dtype != DT_F32 || rows < 0 || D <= 0 || (bits != 4 && bits != 8)) {
        return rt_op_err(errcode, errbuf, errsz, "ERR_INVALID_ARG", "invalid TBE_QUANT_PACK args");
    }
    int64_t w_needed = 0, q_stride = (bits == 8) ? D : ((D / 2) + (D & 1));
    int64_t q_numel = 0, p_numel = 0;
    if (__builtin_mul_overflow(rows, D, &w_needed) ||
        weights->numel < w_needed ||
        __builtin_mul_overflow(rows, q_stride, &q_numel) ||
        __builtin_mul_overflow(rows, 2, &p_numel)) {
        return rt_op_err(errcode, errbuf, errsz, "ERR_RANGE", "TBE_QUANT_PACK shape overflow or weights too small");
    }

    /* Validate all values are finite before allocating outputs. */
    const float *wp = (const float *)weights->host_ptr;
    for (int64_t i = 0; i < w_needed; ++i) {
        if (!isfinite(wp[i])) {
            return rt_op_err(errcode, errbuf, errsz, "ERR_INVALID_ARG", "TBE_QUANT_PACK non-finite weight");
        }
    }

    int qslot = rt_alloc_slot_ex(st, DT_U8, q_numel, false, out_q_h, errbuf, errsz);
    if (qslot < 0) return rt_op_err(errcode, NULL, 0, "ERR_OOM", "");
    int pslot = rt_alloc_slot_ex(st, DT_F32, p_numel, false, out_p_h, errbuf, errsz);
    if (pslot < 0) {
        rt_free_slot_idx(st, qslot);
        *out_q_h = 0;
        return rt_op_err(errcode, NULL, 0, "ERR_OOM", "");
    }
    if (rows == 0) return true;

    uint8_t *qp = (uint8_t *)st->slots[qslot].host_ptr;
    float *pp = (float *)st->slots[pslot].host_ptr;
    double qmax_d = (bits == 8) ? 255.0 : 15.0;

    for (int64_t r = 0; r < rows; ++r) {
        const float *row = wp + r * D;
        float mn = row[0], mx = row[0];
        for (int64_t d = 1; d < D; ++d) {
            float v = row[d];
            if (v < mn) mn = v;
            if (v > mx) mx = v;
        }
        double range = (double)mx - (double)mn;
        double scale_d = (range > 0.0) ? (range / qmax_d) : 0.0;
        float scale_f = (float)scale_d;
        pp[2 * r] = scale_f;
        pp[2 * r + 1] = mn;

        uint8_t *qrow = qp + r * q_stride;
        if (bits == 8) {
            if (scale_f == 0.0f) {
                memset(qrow, 0, (size_t)D);
            } else {
                for (int64_t d = 0; d < D; ++d) {
                    qrow[d] = rt_tbe_quant_scalar(row[d], mn, scale_d, qmax_d);
                }
            }
        } else {
            if (scale_f == 0.0f) {
                memset(qrow, 0, (size_t)q_stride);
            } else {
                for (int64_t j = 0; j < q_stride; ++j) {
                    int64_t d0 = 2 * j;
                    int64_t d1 = d0 + 1;
                    uint8_t q0 = rt_tbe_quant_scalar(row[d0], mn, scale_d, qmax_d);
                    uint8_t q1 = (d1 < D) ? rt_tbe_quant_scalar(row[d1], mn, scale_d, qmax_d) : 0u;
                    qrow[j] = (uint8_t)((q0 & 0x0Fu) | ((q1 & 0x0Fu) << 4));
                }
            }
        }
    }
    return true;
}

/* -------------------------------------------------------------------------
 * 4. Fused Quantized INT8 / INT4 TBE Forward (TBE_QUANT_FWD)
 * ------------------------------------------------------------------------- */

typedef struct {
    const uint8_t *q_data;
    const float *q_params;
    const RtSlot *row_offs;
    const RtSlot *indices;
    const RtSlot *bag_offs;
    const float *psw;
    float *out;
    int64_t B;
    int64_t T;
    int64_t D;
    int64_t q_stride;
    int bits;
    int mode;
} RtTbeQuantFwdCtx;

static inline void rt_tbe_quant_fwd_one_bag(const RtTbeQuantFwdCtx *c, int64_t t, int64_t b,
                                            int64_t row_base, int64_t tb_idx) {
#if defined(__clang__)
#pragma STDC FP_CONTRACT OFF
#endif
    int64_t D = c->D, T = c->T;
    int64_t s0 = rt_read_idx_elem(c->bag_offs, tb_idx);
    int64_t s1 = rt_read_idx_elem(c->bag_offs, tb_idx + 1);
    if (s0 >= s1) return;
    float *dst = c->out + (b * T + t) * D;

    for (int64_t k = s0; k < s1; ++k) {
        int64_t row = row_base + rt_read_idx_elem(c->indices, k);
        const uint8_t *qrow = c->q_data + row * c->q_stride;
        float scale = c->q_params[2 * row];
        float bias = c->q_params[2 * row + 1];
        float w = c->psw ? c->psw[k] : 1.0f;
        int64_t d = 0;

        /* Avoid float32 overflow in q * scale before adding negative bias on extreme
         * finite rows (e.g. [-3e38, 3e38]) while keeping AVX-512 and scalar bit-identical. */
        float max_prod = (c->bits == 8 ? 255.0f : 15.0f) * scale;
        if (!isfinite(max_prod)) {
            double sd = (double)scale, bd = (double)bias;
            if (c->bits == 8) {
                for (; d < D; ++d) {
                    float deq = (float)((double)qrow[d] * sd + bd);
                    dst[d] += c->psw ? (deq * w) : deq;
                }
            } else {
                for (; d < D; ++d) {
                    uint8_t byte = qrow[d >> 1];
                    uint8_t q = (d & 1) ? (uint8_t)(byte >> 4) : (uint8_t)(byte & 0x0F);
                    float deq = (float)((double)q * sd + bd);
                    dst[d] += c->psw ? (deq * w) : deq;
                }
            }
            continue;
        }

        if (c->bits == 8) {
#if defined(__AVX512F__)
            __m512 vs = _mm512_set1_ps(scale);
            __m512 vb = _mm512_set1_ps(bias);
            if (!c->psw) {
                for (; d + 16 <= D; d += 16) {
                    __m128i raw = _mm_loadu_si128((const __m128i *)(const void *)(qrow + d));
                    __m512 qf = _mm512_cvtepi32_ps(_mm512_cvtepu8_epi32(raw));
                    __m512 deq = _mm512_add_ps(_mm512_mul_ps(qf, vs), vb);
                    __m512 acc = _mm512_loadu_ps(dst + d);
                    _mm512_storeu_ps(dst + d, _mm512_add_ps(acc, deq));
                }
            } else {
                __m512 vw = _mm512_set1_ps(w);
                for (; d + 16 <= D; d += 16) {
                    __m128i raw = _mm_loadu_si128((const __m128i *)(const void *)(qrow + d));
                    __m512 qf = _mm512_cvtepi32_ps(_mm512_cvtepu8_epi32(raw));
                    __m512 deq = _mm512_add_ps(_mm512_mul_ps(qf, vs), vb);
                    __m512 acc = _mm512_loadu_ps(dst + d);
                    _mm512_storeu_ps(dst + d, _mm512_add_ps(acc, _mm512_mul_ps(deq, vw)));
                }
            }
#endif
            for (; d < D; ++d) {
                float deq = (float)qrow[d] * scale + bias;
                dst[d] += c->psw ? (deq * w) : deq;
            }
        } else {
            /* INT4: 2 nibbles per byte (low nibble = even col, high nibble = odd col). */
#if defined(__AVX512F__)
            __m512 vs = _mm512_set1_ps(scale);
            __m512 vb = _mm512_set1_ps(bias);
            __m128i mask0f = _mm_set1_epi8(0x0F);
            if (!c->psw) {
                for (; d + 16 <= D; d += 16) {
                    uint64_t b8 = 0;
                    memcpy(&b8, qrow + (d >> 1), 8);
                    __m128i packed = _mm_cvtsi64_si128((long long)b8);
                    __m128i lo = _mm_and_si128(packed, mask0f);
                    __m128i hi = _mm_and_si128(_mm_srli_epi16(packed, 4), mask0f);
                    __m128i nibs = _mm_unpacklo_epi8(lo, hi);
                    __m512 qf = _mm512_cvtepi32_ps(_mm512_cvtepu8_epi32(nibs));
                    __m512 deq = _mm512_add_ps(_mm512_mul_ps(qf, vs), vb);
                    __m512 acc = _mm512_loadu_ps(dst + d);
                    _mm512_storeu_ps(dst + d, _mm512_add_ps(acc, deq));
                }
            } else {
                __m512 vw = _mm512_set1_ps(w);
                for (; d + 16 <= D; d += 16) {
                    uint64_t b8 = 0;
                    memcpy(&b8, qrow + (d >> 1), 8);
                    __m128i packed = _mm_cvtsi64_si128((long long)b8);
                    __m128i lo = _mm_and_si128(packed, mask0f);
                    __m128i hi = _mm_and_si128(_mm_srli_epi16(packed, 4), mask0f);
                    __m128i nibs = _mm_unpacklo_epi8(lo, hi);
                    __m512 qf = _mm512_cvtepi32_ps(_mm512_cvtepu8_epi32(nibs));
                    __m512 deq = _mm512_add_ps(_mm512_mul_ps(qf, vs), vb);
                    __m512 acc = _mm512_loadu_ps(dst + d);
                    _mm512_storeu_ps(dst + d, _mm512_add_ps(acc, _mm512_mul_ps(deq, vw)));
                }
            }
#endif
            for (; d < D; ++d) {
                uint8_t byte = qrow[d >> 1];
                uint8_t q = (d & 1) ? (uint8_t)(byte >> 4) : (uint8_t)(byte & 0x0F);
                float deq = (float)q * scale + bias;
                dst[d] += c->psw ? (deq * w) : deq;
            }
        }
    }

    if (c->mode == 1 && (s1 - s0) > 1) {
        float inv = 1.0f / (float)(s1 - s0);
        int64_t d = 0;
#if defined(__AVX512F__)
        __m512 vi = _mm512_set1_ps(inv);
        for (; d + 16 <= D; d += 16) {
            _mm512_storeu_ps(dst + d, _mm512_mul_ps(_mm512_loadu_ps(dst + d), vi));
        }
#endif
        for (; d < D; ++d) dst[d] *= inv;
    }
}

static void rt_tbe_quant_fwd_worker(void *vctx, int tid, int nthreads) {
    const RtTbeQuantFwdCtx *c = (const RtTbeQuantFwdCtx *)vctx;
    int64_t B = c->B, T = c->T, D = c->D;
    if (B >= (int64_t)nthreads) {
        int64_t qb = B / nthreads;
        int64_t remb = B % nthreads;
        int64_t b_start = (int64_t)tid * qb + ((int64_t)tid < remb ? (int64_t)tid : remb);
        int64_t b_end = b_start + qb + ((int64_t)tid < remb ? 1 : 0);
        if (b_end > b_start && T > 0 && D > 0) {
            memset(c->out + b_start * T * D, 0,
                   (size_t)(b_end - b_start) * (size_t)T * (size_t)D * sizeof(float));
        }
        for (int64_t t = 0; t < T; ++t) {
            int64_t row_base = rt_read_idx_elem(c->row_offs, t);
            int64_t tb_base = t * B;
            for (int64_t b = b_start; b < b_end; ++b) {
                rt_tbe_quant_fwd_one_bag(c, t, b, row_base, tb_base + b);
            }
        }
        return;
    }

    int64_t total_bags = T * B;
    int64_t q_bags = total_bags / nthreads;
    int64_t rem = total_bags % nthreads;
    int64_t start = (int64_t)tid * q_bags + ((int64_t)tid < rem ? (int64_t)tid : rem);
    int64_t end = start + q_bags + ((int64_t)tid < rem ? 1 : 0);

    if (end > start && D > 0) {
        memset(c->out + start * D, 0, (size_t)(end - start) * (size_t)D * sizeof(float));
    }

    for (int64_t out_idx = start; out_idx < end; ++out_idx) {
        int64_t b = out_idx / T;
        int64_t t = out_idx % T;
        int64_t row_base = rt_read_idx_elem(c->row_offs, t);
        rt_tbe_quant_fwd_one_bag(c, t, b, row_base, t * B + b);
    }
}

static bool rt_op_tbe_quant_fwd(RtState *st, const RtSlot *q_data, const RtSlot *q_params,
                                const RtSlot *row_offs, const RtSlot *indices,
                                const RtSlot *bag_offs, const RtSlot *psw,
                                int64_t B, int64_t T, int64_t D, int bits, int mode,
                                uint64_t *out_h, char *errcode, char *errbuf, size_t errsz) {
    if (st->is_cuda || (q_data && q_data->is_cuda) || (q_params && q_params->is_cuda)) {
        return rt_op_err(errcode, errbuf, errsz, "ERR_INVALID_ARG", "CPU TBE_QUANT_FWD not supported on CUDA backend");
    }
    if (!q_data || !q_params || q_data->dtype != DT_U8 || q_params->dtype != DT_F32 ||
        D <= 0 || (bits != 4 && bits != 8) || (mode != 0 && mode != 1)) {
        return rt_op_err(errcode, errbuf, errsz, "ERR_INVALID_ARG", "invalid TBE_QUANT_FWD args");
    }

    int64_t total_rows = 0, active_nnz = 0;
    if (!rt_tbe_validate_csr(row_offs, indices, bag_offs, psw, B, T,
                             &total_rows, &active_nnz, errcode, errbuf, errsz)) {
        return false;
    }

    int64_t q_stride = (bits == 8) ? D : ((D / 2) + (D & 1));
    int64_t q_needed = 0, p_needed = 0, tb = 0, out_numel = 0;
    if (__builtin_mul_overflow(total_rows, q_stride, &q_needed) ||
        q_data->numel < q_needed ||
        __builtin_mul_overflow(total_rows, 2, &p_needed) ||
        q_params->numel < p_needed ||
        __builtin_mul_overflow(B, T, &tb) ||
        __builtin_mul_overflow(tb, D, &out_numel)) {
        return rt_op_err(errcode, errbuf, errsz, "ERR_RANGE", "TBE_QUANT_FWD buffer size mismatch");
    }

    bool need_zero = (out_numel == 0 || active_nnz == 0);
    int slot = rt_alloc_slot_ex(st, DT_F32, out_numel, need_zero, out_h, errbuf, errsz);
    if (slot < 0) return rt_op_err(errcode, NULL, 0, "ERR_OOM", "");
    if (need_zero) return true;

    RtTbeQuantFwdCtx ctx;
    ctx.q_data = (const uint8_t *)q_data->host_ptr;
    ctx.q_params = (const float *)q_params->host_ptr;
    ctx.row_offs = row_offs;
    ctx.indices = indices;
    ctx.bag_offs = bag_offs;
    ctx.psw = psw ? (const float *)psw->host_ptr : NULL;
    ctx.out = (float *)st->slots[slot].host_ptr;
    ctx.B = B;
    ctx.T = T;
    ctx.D = D;
    ctx.q_stride = q_stride;
    ctx.bits = bits;
    ctx.mode = mode;

    int64_t work_elems = out_numel, nnz_d = 0;
    if (!__builtin_mul_overflow(active_nnz, D, &nnz_d) && nnz_d > work_elems) {
        work_elems = nnz_d;
    }
    int nt = rt_tbe_choose_threads(st, work_elems, tb, 8192, 4);
    rt_pool_run(&st->pool, nt, rt_tbe_quant_fwd_worker, &ctx);
    return true;
}

#endif /* ALIEN_ML_RT_TBE_OPS_H */
