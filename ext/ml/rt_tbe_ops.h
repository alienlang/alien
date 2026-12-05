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
 * AVX-512F FMA inner loops and portable C11 scalar fallbacks:
 *   1. rt_op_tbe_fwd          : Fused T-table x B-bag f32 forward (SUM/MEAN/weighted)
 *   2. rt_op_tbe_bwd_adagrad  : O(nnz) active-row dedup + exact sparse RowWiseAdagrad
 *   3. rt_op_tbe_quant_pack   : Row-wise affine INT8 (4x) & INT4 (8x) table packing
 *   4. rt_op_tbe_quant_fwd    : Fused in-register INT8/INT4 dequant + bag reduction
 * ------------------------------------------------------------------------- */

static inline bool rt_tbe_is_idx_dtype(RtDtype dt) {
    return dt == DT_I64 || dt == DT_I32;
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
    int64_t tb = 0, tb1 = 0, t1 = 0;
    if (B < 0 || T < 0 || __builtin_mul_overflow(T, B, &tb) || __builtin_add_overflow(tb, 1, &tb1) ||
        __builtin_add_overflow(T, 1, &t1)) {
        return rt_op_err(errcode, errbuf, errsz, "ERR_INVALID_ARG", "TBE invalid B/T dimensions");
    }
    /* T*B cannot overflow when B == 0, so T + 1 needs its own check: with
     * T = INT64_MAX a wrapped bound would pass and the scan below would read
     * table_row_offsets past its end. */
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
    const RtTbeFwdCtx *c = (const RtTbeFwdCtx *)vctx;
    int64_t B = c->B, T = c->T, D = c->D;
    int64_t total_bags = T * B;
    int64_t chunk = (total_bags + nthreads - 1) / nthreads;
    int64_t start = (int64_t)tid * chunk;
    int64_t end = start + chunk;
    if (end > total_bags) end = total_bags;

    for (int64_t tb_idx = start; tb_idx < end; ++tb_idx) {
        int64_t t = tb_idx / B;
        int64_t b = tb_idx % B;
        int64_t s0 = rt_read_idx_elem(c->bag_offs, tb_idx);
        int64_t s1 = rt_read_idx_elem(c->bag_offs, tb_idx + 1);
        float *dst = c->out + (b * T + t) * D;
        if (s0 >= s1) continue; /* Output slot is already zero-initialized. */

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
                    _mm512_storeu_ps(dst + d, _mm512_fmadd_ps(vr, vw, acc));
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

    int slot = rt_alloc_slot(st, DT_F32, out_numel, out_h, errbuf, errsz);
    if (slot < 0) return rt_op_err(errcode, NULL, 0, "ERR_OOM", "");
    if (out_numel == 0 || active_nnz == 0) return true;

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

    /* One thread per bag at most; rt_pool_run lazily initializes and caps the pool. */
    int nt = (out_numel >= 8192 && tb >= 4) ? (tb < RT_POOL_MAX_THREADS ? (int)tb : RT_POOL_MAX_THREADS) : 1;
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
        if (in_place) {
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
        return true;
    }

    /* Build O(nnz) open-addressing hash table to deduplicate active global row IDs. */
    size_t ht_cap = 16;
    size_t min_cap = 0;
    if (__builtin_mul_overflow((size_t)active_nnz, (size_t)2, &min_cap) || min_cap > (size_t)(1ULL << 30)) {
        return rt_op_err(errcode, errbuf, errsz, "ERR_OOM", "TBE_BWD_ADAGRAD active nnz too large");
    }
    while (ht_cap < min_cap) ht_cap <<= 1;
    size_t ht_mask = ht_cap - 1;

    int64_t *ht_keys = (int64_t *)malloc(ht_cap * sizeof(int64_t));
    int64_t *ht_vals = (int64_t *)malloc(ht_cap * sizeof(int64_t));
    int64_t *active_rows = (int64_t *)malloc((size_t)active_nnz * sizeof(int64_t));
    int64_t *entry_slot = (int64_t *)malloc((size_t)active_nnz * sizeof(int64_t));
    float *active_grads = NULL;
    if (!ht_keys || !ht_vals || !active_rows || !entry_slot) {
        free(ht_keys); free(ht_vals); free(active_rows); free(entry_slot);
        return rt_op_err(errcode, errbuf, errsz, "ERR_OOM", "TBE_BWD_ADAGRAD scratch OOM");
    }
    for (size_t i = 0; i < ht_cap; ++i) ht_keys[i] = -1;

    /* Pass 1: Deduplicate global row IDs in O(nnz). */
    int64_t n_active = 0;
    int64_t pos = 0;
    for (int64_t t = 0; t < T; ++t) {
        int64_t row_base = rt_read_idx_elem(row_offs, t);
        int64_t seg_start = rt_read_idx_elem(bag_offs, t * B);
        int64_t seg_end = rt_read_idx_elem(bag_offs, (t + 1) * B);
        for (int64_t k = seg_start; k < seg_end; ++k) {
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
                    break;
                }
                h = (h + 1) & ht_mask;
            }
            entry_slot[pos++] = slot_id;
        }
    }
    free(ht_keys);
    free(ht_vals);
    ht_keys = NULL;
    ht_vals = NULL;

    size_t grad_elems = 0;
    if (__builtin_mul_overflow((size_t)n_active, (size_t)D, &grad_elems)) {
        free(active_rows); free(entry_slot);
        return rt_op_err(errcode, errbuf, errsz, "ERR_OOM", "TBE_BWD_ADAGRAD grad buffer overflow");
    }
    active_grads = (float *)calloc(grad_elems, sizeof(float));
    if (!active_grads) {
        free(active_rows); free(entry_slot);
        return rt_op_err(errcode, errbuf, errsz, "ERR_OOM", "TBE_BWD_ADAGRAD grad buffer OOM");
    }

    /* Pass 2: Accumulate exact per-active-row gradients in O(nnz * D). */
    const float *dout_p = (const float *)dout->host_ptr;
    const float *psw_p = psw ? (const float *)psw->host_ptr : NULL;
    pos = 0;
    for (int64_t t = 0; t < T; ++t) {
        for (int64_t b = 0; b < B; ++b) {
            int64_t tb_idx = t * B + b;
            int64_t s0 = rt_read_idx_elem(bag_offs, tb_idx);
            int64_t s1 = rt_read_idx_elem(bag_offs, tb_idx + 1);
            if (s0 >= s1) continue;
            const float *gsrc = dout_p + (b * T + t) * D;
            float inv_cnt = (mode == 1) ? (1.0f / (float)(s1 - s0)) : 1.0f;
            for (int64_t k = s0; k < s1; ++k) {
                int64_t sid = entry_slot[pos++];
                float scale = psw_p ? (psw_p[k] * inv_cnt) : inv_cnt;
                float *gdst = active_grads + sid * D;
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
                        _mm512_storeu_ps(gdst + d, _mm512_fmadd_ps(vs, vsc, vg));
                    }
#endif
                    for (; d < D; ++d) gdst[d] += gsrc[d] * scale;
                }
            }
        }
    }
    free(entry_slot);
    entry_slot = NULL;

    /* Prepare output buffers (out-of-place copies full tensors; in-place mutates directly O(nnz)). */
    float *w_out = NULL;
    float *acc_out = NULL;
    int ws = -1, as = -1;
    if (in_place) {
        w_out = (float *)weights->host_ptr;
        acc_out = (float *)row_acc->host_ptr;
    } else {
        ws = rt_alloc_slot_ex(st, DT_F32, weights->numel, false, out_w_h, errbuf, errsz);
        if (ws < 0) {
            free(active_rows); free(active_grads);
            return rt_op_err(errcode, NULL, 0, "ERR_OOM", "");
        }
        as = rt_alloc_slot_ex(st, DT_F32, row_acc->numel, false, out_acc_h, errbuf, errsz);
        if (as < 0) {
            rt_free_slot_idx(st, ws);
            *out_w_h = 0;
            free(active_rows); free(active_grads);
            return rt_op_err(errcode, NULL, 0, "ERR_OOM", "");
        }
        if (weights->nbytes > 0) memcpy(st->slots[ws].host_ptr, weights->host_ptr, weights->nbytes);
        if (row_acc->nbytes > 0) memcpy(st->slots[as].host_ptr, row_acc->host_ptr, row_acc->nbytes);
        w_out = (float *)st->slots[ws].host_ptr;
        acc_out = (float *)st->slots[as].host_ptr;
    }

    /* Pass 3: Sparse RowWiseAdagrad update touching ONLY the n_active rows. */
    float lrf = (float)lr;
    float epsf = (float)eps;
    float wdf = (float)wd;
    float inv_d = 1.0f / (float)D;
    for (int64_t u = 0; u < n_active; ++u) {
        int64_t row = active_rows[u];
        const float *gr = active_grads + u * D;
        float *wr = w_out + row * D;

        float sum_sq = 0.0f;
        int64_t d = 0;
        if (wdf == 0.0f) {
#if defined(__AVX512F__)
            __m512 vacc = _mm512_setzero_ps();
            for (; d + 16 <= D; d += 16) {
                __m512 vg = _mm512_loadu_ps(gr + d);
                vacc = _mm512_fmadd_ps(vg, vg, vacc);
            }
            sum_sq = _mm512_reduce_add_ps(vacc);
#endif
            for (; d < D; ++d) sum_sq += gr[d] * gr[d];
        } else {
#if defined(__AVX512F__)
            __m512 vacc = _mm512_setzero_ps();
            __m512 vwd = _mm512_set1_ps(wdf);
            for (; d + 16 <= D; d += 16) {
                __m512 vg = _mm512_loadu_ps(gr + d);
                __m512 vw = _mm512_loadu_ps(wr + d);
                __m512 vge = _mm512_fmadd_ps(vwd, vw, vg);
                vacc = _mm512_fmadd_ps(vge, vge, vacc);
            }
            sum_sq = _mm512_reduce_add_ps(vacc);
#endif
            for (; d < D; ++d) {
                float ge = gr[d] + wdf * wr[d];
                sum_sq += ge * ge;
            }
        }

        float new_acc = (sum_sq == 0.0f) ? acc_out[row] : (acc_out[row] + sum_sq * inv_d);
        acc_out[row] = new_acc;

        if (sum_sq != 0.0f || wdf != 0.0f) {
            float step = lrf / (sqrtf(new_acc) + epsf);
            d = 0;
            if (wdf == 0.0f) {
#if defined(__AVX512F__)
                __m512 vstep = _mm512_set1_ps(step);
                for (; d + 16 <= D; d += 16) {
                    __m512 vw = _mm512_loadu_ps(wr + d);
                    __m512 vg = _mm512_loadu_ps(gr + d);
                    _mm512_storeu_ps(wr + d, _mm512_fnmadd_ps(vg, vstep, vw));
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
                    __m512 vge = _mm512_fmadd_ps(vwd, vw, vg);
                    _mm512_storeu_ps(wr + d, _mm512_fnmadd_ps(vge, vstep, vw));
                }
#endif
                for (; d < D; ++d) {
                    float ge = gr[d] + wdf * wr[d];
                    wr[d] -= ge * step;
                }
            }
        }
    }

    free(active_rows);
    free(active_grads);
    if (out_active_rows) *out_active_rows = n_active;
    return true;
}

/* -------------------------------------------------------------------------
 * 3. Row-Wise Affine INT8 & INT4 Quantization Packing (TBE_QUANT_PACK)
 * ------------------------------------------------------------------------- */

/* Computes one row's affine params (min, scale) over qmax levels. Returns 0, 1 for
 * a non-finite weight, or 2 when the row's range or its largest dequantized value
 * (qmax * scale + min, rounded with or without FMA) overflows f32. A finite row
 * such as {-3e38, 3e38} would otherwise get an infinite scale, which turns every
 * code (x - min) / scale into NaN (an undefined int conversion) and every
 * dequantized weight into NaN. */
static inline int rt_tbe_quant_row_params(const float *row, int64_t D, float qmax_f,
                                          float *out_mn, float *out_scale) {
    float mn = row[0], mx = row[0];
    for (int64_t d = 0; d < D; ++d) {
        float v = row[d];
        if (!isfinite(v)) return 1;
        if (v < mn) mn = v;
        if (v > mx) mx = v;
    }
    float range = mx - mn;
    float scale = (range > 0.0f) ? (range / qmax_f) : 0.0f;
    float top = qmax_f * scale;
    if (!isfinite(range) || !isfinite(top) || !isfinite(top + mn) || !isfinite(fmaf(qmax_f, scale, mn))) {
        return 2;
    }
    *out_mn = mn;
    *out_scale = scale;
    return 0;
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

    /* Validate every value and every row's affine range before allocating outputs. */
    const float *wp = (const float *)weights->host_ptr;
    float qmax_f = (bits == 8) ? 255.0f : 15.0f;
    int qmax_i = (bits == 8) ? 255 : 15;
    for (int64_t r = 0; r < rows; ++r) {
        float mn = 0.0f, scale = 0.0f;
        int rc = rt_tbe_quant_row_params(wp + r * D, D, qmax_f, &mn, &scale);
        if (rc == 1) {
            return rt_op_err(errcode, errbuf, errsz, "ERR_INVALID_ARG", "TBE_QUANT_PACK non-finite weight");
        }
        if (rc != 0) {
            return rt_op_err(errcode, errbuf, errsz, "ERR_INVALID_ARG", "TBE_QUANT_PACK row range overflows f32");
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

    for (int64_t r = 0; r < rows; ++r) {
        const float *row = wp + r * D;
        float mn = 0.0f, scale = 0.0f;
        (void)rt_tbe_quant_row_params(row, D, qmax_f, &mn, &scale);
        pp[2 * r] = scale;
        pp[2 * r + 1] = mn;

        uint8_t *qrow = qp + r * q_stride;
        if (bits == 8) {
            if (scale == 0.0f) {
                memset(qrow, 0, (size_t)D);
            } else {
                for (int64_t d = 0; d < D; ++d) {
                    int q = (int)floorf((row[d] - mn) / scale + 0.5f);
                    if (q < 0) q = 0;
                    if (q > qmax_i) q = qmax_i;
                    qrow[d] = (uint8_t)q;
                }
            }
        } else {
            if (scale == 0.0f) {
                memset(qrow, 0, (size_t)q_stride);
            } else {
                for (int64_t j = 0; j < q_stride; ++j) {
                    int64_t d0 = 2 * j;
                    int64_t d1 = d0 + 1;
                    int q0 = (int)floorf((row[d0] - mn) / scale + 0.5f);
                    if (q0 < 0) q0 = 0;
                    if (q0 > qmax_i) q0 = qmax_i;
                    int q1 = 0;
                    if (d1 < D) {
                        q1 = (int)floorf((row[d1] - mn) / scale + 0.5f);
                        if (q1 < 0) q1 = 0;
                        if (q1 > qmax_i) q1 = qmax_i;
                    }
                    qrow[j] = (uint8_t)((q0 & 0x0F) | ((q1 & 0x0F) << 4));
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

static void rt_tbe_quant_fwd_worker(void *vctx, int tid, int nthreads) {
    const RtTbeQuantFwdCtx *c = (const RtTbeQuantFwdCtx *)vctx;
    int64_t B = c->B, T = c->T, D = c->D;
    int64_t total_bags = T * B;
    int64_t chunk = (total_bags + nthreads - 1) / nthreads;
    int64_t start = (int64_t)tid * chunk;
    int64_t end = start + chunk;
    if (end > total_bags) end = total_bags;

    for (int64_t tb_idx = start; tb_idx < end; ++tb_idx) {
        int64_t t = tb_idx / B;
        int64_t b = tb_idx % B;
        int64_t s0 = rt_read_idx_elem(c->bag_offs, tb_idx);
        int64_t s1 = rt_read_idx_elem(c->bag_offs, tb_idx + 1);
        float *dst = c->out + (b * T + t) * D;
        if (s0 >= s1) continue;

        int64_t row_base = rt_read_idx_elem(c->row_offs, t);
        for (int64_t k = s0; k < s1; ++k) {
            int64_t row = row_base + rt_read_idx_elem(c->indices, k);
            const uint8_t *qrow = c->q_data + row * c->q_stride;
            float scale = c->q_params[2 * row];
            float bias = c->q_params[2 * row + 1];
            float w = c->psw ? c->psw[k] : 1.0f;
            int64_t d = 0;

            if (c->bits == 8) {
#if defined(__AVX512F__)
                __m512 vs = _mm512_set1_ps(scale);
                __m512 vb = _mm512_set1_ps(bias);
                if (!c->psw) {
                    for (; d + 16 <= D; d += 16) {
                        __m128i raw = _mm_loadu_si128((const __m128i *)(const void *)(qrow + d));
                        __m512 qf = _mm512_cvtepi32_ps(_mm512_cvtepu8_epi32(raw));
                        __m512 deq = _mm512_fmadd_ps(qf, vs, vb);
                        __m512 acc = _mm512_loadu_ps(dst + d);
                        _mm512_storeu_ps(dst + d, _mm512_add_ps(acc, deq));
                    }
                } else {
                    __m512 vw = _mm512_set1_ps(w);
                    for (; d + 16 <= D; d += 16) {
                        __m128i raw = _mm_loadu_si128((const __m128i *)(const void *)(qrow + d));
                        __m512 qf = _mm512_cvtepi32_ps(_mm512_cvtepu8_epi32(raw));
                        __m512 deq = _mm512_fmadd_ps(qf, vs, vb);
                        __m512 acc = _mm512_loadu_ps(dst + d);
                        _mm512_storeu_ps(dst + d, _mm512_fmadd_ps(deq, vw, acc));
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
                        __m512 deq = _mm512_fmadd_ps(qf, vs, vb);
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
                        __m512 deq = _mm512_fmadd_ps(qf, vs, vb);
                        __m512 acc = _mm512_loadu_ps(dst + d);
                        _mm512_storeu_ps(dst + d, _mm512_fmadd_ps(deq, vw, acc));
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

    int slot = rt_alloc_slot(st, DT_F32, out_numel, out_h, errbuf, errsz);
    if (slot < 0) return rt_op_err(errcode, NULL, 0, "ERR_OOM", "");
    if (out_numel == 0 || active_nnz == 0) return true;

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

    /* Request up to one thread per bag, as the other pooled ops do. rt_pool_run
     * initializes the pool lazily and caps this; st->pool.nthreads stays 0, and
     * the op single-threaded, until some other op has initialized the pool. */
    int nt = (out_numel >= 8192 && tb >= 4) ? (tb < RT_POOL_MAX_THREADS ? (int)tb : RT_POOL_MAX_THREADS) : 1;
    rt_pool_run(&st->pool, nt, rt_tbe_quant_fwd_worker, &ctx);
    return true;
}

#endif /* ALIEN_ML_RT_TBE_OPS_H */
