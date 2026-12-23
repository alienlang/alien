#ifndef ALIEN_ML_RT_TBE_OPS_H
#define ALIEN_ML_RT_TBE_OPS_H
#define TBE_ERR(c, m) rt_op_err(errcode, errbuf, errsz, (c), (m))

#include "rt_common.h"
#include "rt_fp8.h"

#include <float.h>

#if defined(__AVX512F__)
#include <immintrin.h>
#elif defined(__SSE__) || defined(__x86_64__) || defined(__i386__)
#include <xmmintrin.h>
#endif

/* The bit-identical AVX-512F / scalar contract below forbids FMA contraction regardless of the
 * caller's -ffp-contract flag (Clang defaults to "on", GCC's GNU modes to "fast"). The per-function
 * `#pragma STDC FP_CONTRACT OFF` only covers Clang, so pin it off for this header the way
 * ext/ml/rt_ann_ops.h does and restore the caller's setting at its end. */
#if defined(__clang__)
#pragma float_control(push)
#pragma clang fp contract(off)
/* Clang's module-level -ffp-contract=fast (AllowFPOpFusion::Fast in SelectionDAG) overrides
 * `contract(off)`, `#pragma STDC FP_CONTRACT OFF` and `float_control(precise, on)`, and silently
 * fused the kernels below into FMAs, breaking the bit-identical AVX-512 / scalar contract. Strict
 * exception semantics inhibit that fusion, so the contract holds whatever the caller passes. It also
 * stops Clang auto-vectorizing the scalar tails of these headers (measured on this host: +9% on
 * rt_tbe_fwd_one_bag and 2x on rt_ann_t16_raw against Clang without it, both then matching GCC,
 * which the daemon builder prefers and whose own pragma costs nothing). */
#pragma clang fp exceptions(strict)
#elif defined(__GNUC__)
#pragma GCC push_options
#pragma GCC optimize("fp-contract=off")
#endif

/* -------------------------------------------------------------------------
 * Open-Source Table-Batched Embedding (TBE) CPU Operations (v2)
 *
 * Implements standard SplitTableBatchedEmbeddingBags primitives on CPU with
 * bit-identical AVX-512F and portable C11 scalar inner loops:
 *   1. rt_op_tbe_fwd          : Fused T-table x B-bag f32/bf16/f16 forward
 *                               (SUM/MEAN/weighted, register-tiled fast path)
 *   2. rt_op_tbe_bwd_adagrad  : O(nnz) active-row dedup + parallel deterministic
 *                               sparse RowWiseAdagrad (f32/bf16/f16, RNE or
 *                               counter-based Philox-4x32-10 stochastic rounding,
 *                               backward prefetch, grow-only daemon scratch arena)
 *   3. rt_op_tbe_quant_pack   : Row-wise affine INT8 (4x) & INT4 (8x) table packing
 *   4. rt_op_tbe_quant_fwd    : Fused in-register INT8/INT4 dequant + bag reduction
 * ------------------------------------------------------------------------- */

#ifndef ALIEN_ML_HAVE_W7_TBE_ANN_LEAVES
#error "ext/ml/rt_tbe_ops.h requires -DALIEN_ML_HAVE_W7_TBE_ANN_LEAVES + rt_w7_tbe_leaves_{a,b}.o"
#endif

#if defined(__has_feature)
#if __has_feature(memory_sanitizer)
#include <sanitizer/msan_interface.h>
#define RT_W7_TBE_UNPOISON(p, n) __msan_unpoison((p), (size_t)(n))
#endif
#endif
#ifndef RT_W7_TBE_UNPOISON
#define RT_W7_TBE_UNPOISON(p, n) ((void)0)
#endif

typedef struct {
    int64_t ro_dt, ro_numel, idx_dt, idx_numel, bo_dt, bo_numel;
    int64_t psw_present, psw_dt, psw_numel, cuda_flags;
} W7TbeCsrMeta;

typedef struct {
    int64_t total_rows, active_nnz;
} W7TbeCsrOut;

typedef struct {
    int64_t c0, b0, c1, b1, c2, b2, c3, b3;
} W7TbeGrowPlan;

typedef struct {
    int64_t w_needed, tb, out_numel, work_elems;
} W7TbeFwdPlan;

typedef struct {
    int64_t q_stride, q_or_w_needed, p_needed, tb, out_numel, work_elems;
} W7TbeQuantPlan;

typedef struct {
    int64_t flags, w_dt, acc_dt, dout_dt, w_numel, acc_numel, dout_numel;
    int64_t nb, ntbl, dim, mode, sr_mode;
    uint64_t lr_f64, eps_f64, wd_f64;
    int64_t total_rows, active_nnz;
} W7TbeBwdMeta;

typedef struct {
    uint64_t slot_ptr, data_ptr, nbytes;
} W7TbeSpan;

typedef struct {
    int64_t work_elems, psw_aliases_out, ht_cap_seq, grad_elems_seq;
} W7TbeBwdPostOut;

typedef struct {
    int64_t off[17];
    int64_t ht[16];
    int64_t cap[16];
    int64_t grad[16];
    int64_t load[16];
    int64_t cnt[16];
    int64_t cur[16];
    int64_t rhist_pad[15];
} W7TbeTableSched;

_Static_assert(sizeof(int) == 4 && sizeof(size_t) == 8 && sizeof(void *) == 8, "W7 TBE ABI widths");
_Static_assert(DT_F32 == 0 && DT_I32 == 2 && DT_U32 == 3 && DT_I64 == 4 &&
               DT_F16 == 7 && DT_BF16 == 8 && DT_U8 == 9 &&
               RT_POOL_MAX_THREADS == 16 && RT_TBE_FP8 == 9, "W7 TBE constants & DT");
_Static_assert(sizeof(W7TbeCsrMeta) == 80 && offsetof(W7TbeCsrMeta, ro_dt) == 0 &&
               offsetof(W7TbeCsrMeta, ro_numel) == 8 && offsetof(W7TbeCsrMeta, idx_dt) == 16 &&
               offsetof(W7TbeCsrMeta, idx_numel) == 24 && offsetof(W7TbeCsrMeta, bo_dt) == 32 &&
               offsetof(W7TbeCsrMeta, bo_numel) == 40 && offsetof(W7TbeCsrMeta, psw_present) == 48 &&
               offsetof(W7TbeCsrMeta, psw_dt) == 56 && offsetof(W7TbeCsrMeta, psw_numel) == 64 &&
               offsetof(W7TbeCsrMeta, cuda_flags) == 72, "W7TbeCsrMeta");
_Static_assert(sizeof(W7TbeCsrOut) == 16 && offsetof(W7TbeCsrOut, total_rows) == 0 &&
               offsetof(W7TbeCsrOut, active_nnz) == 8, "W7TbeCsrOut");
_Static_assert(sizeof(W7TbeGrowPlan) == 64 && offsetof(W7TbeGrowPlan, c0) == 0 &&
               offsetof(W7TbeGrowPlan, b0) == 8 && offsetof(W7TbeGrowPlan, c1) == 16 &&
               offsetof(W7TbeGrowPlan, b1) == 24 && offsetof(W7TbeGrowPlan, c2) == 32 &&
               offsetof(W7TbeGrowPlan, b2) == 40 && offsetof(W7TbeGrowPlan, c3) == 48 &&
               offsetof(W7TbeGrowPlan, b3) == 56, "W7TbeGrowPlan");
_Static_assert(sizeof(W7TbeFwdPlan) == 32 && offsetof(W7TbeFwdPlan, w_needed) == 0 &&
               offsetof(W7TbeFwdPlan, tb) == 8 && offsetof(W7TbeFwdPlan, out_numel) == 16 &&
               offsetof(W7TbeFwdPlan, work_elems) == 24, "W7TbeFwdPlan");
_Static_assert(sizeof(W7TbeQuantPlan) == 48 && offsetof(W7TbeQuantPlan, q_stride) == 0 &&
               offsetof(W7TbeQuantPlan, q_or_w_needed) == 8 && offsetof(W7TbeQuantPlan, p_needed) == 16 &&
               offsetof(W7TbeQuantPlan, tb) == 24 && offsetof(W7TbeQuantPlan, out_numel) == 32 &&
               offsetof(W7TbeQuantPlan, work_elems) == 40, "W7TbeQuantPlan");
_Static_assert(sizeof(W7TbeBwdMeta) == 136 && offsetof(W7TbeBwdMeta, flags) == 0 &&
               offsetof(W7TbeBwdMeta, w_dt) == 8 && offsetof(W7TbeBwdMeta, acc_dt) == 16 &&
               offsetof(W7TbeBwdMeta, dout_dt) == 24 && offsetof(W7TbeBwdMeta, w_numel) == 32 &&
               offsetof(W7TbeBwdMeta, acc_numel) == 40 && offsetof(W7TbeBwdMeta, dout_numel) == 48 &&
               offsetof(W7TbeBwdMeta, nb) == 56 && offsetof(W7TbeBwdMeta, ntbl) == 64 &&
               offsetof(W7TbeBwdMeta, dim) == 72 && offsetof(W7TbeBwdMeta, mode) == 80 &&
               offsetof(W7TbeBwdMeta, sr_mode) == 88 && offsetof(W7TbeBwdMeta, lr_f64) == 96 &&
               offsetof(W7TbeBwdMeta, eps_f64) == 104 && offsetof(W7TbeBwdMeta, wd_f64) == 112 &&
               offsetof(W7TbeBwdMeta, total_rows) == 120 && offsetof(W7TbeBwdMeta, active_nnz) == 128,
               "W7TbeBwdMeta");
_Static_assert(sizeof(W7TbeSpan) == 24 && offsetof(W7TbeSpan, slot_ptr) == 0 &&
               offsetof(W7TbeSpan, data_ptr) == 8 && offsetof(W7TbeSpan, nbytes) == 16, "W7TbeSpan");
_Static_assert(sizeof(W7TbeBwdPostOut) == 32 && offsetof(W7TbeBwdPostOut, work_elems) == 0 &&
               offsetof(W7TbeBwdPostOut, psw_aliases_out) == 8 && offsetof(W7TbeBwdPostOut, ht_cap_seq) == 16 &&
               offsetof(W7TbeBwdPostOut, grad_elems_seq) == 24, "W7TbeBwdPostOut");
_Static_assert(sizeof(W7TbeTableSched) == 1024 && offsetof(W7TbeTableSched, off) == 0 &&
               offsetof(W7TbeTableSched, ht) == 136 && offsetof(W7TbeTableSched, cap) == 264 &&
               offsetof(W7TbeTableSched, grad) == 392 && offsetof(W7TbeTableSched, load) == 520 &&
               offsetof(W7TbeTableSched, cnt) == 648 && offsetof(W7TbeTableSched, cur) == 776,
               "W7TbeTableSched");

/* Freestanding Typed Alien-S leaves (ext/ml/kernels/rt_w7_tbe_leaves_{a,b}.aln). */
extern int64_t w7_tbe_parse_prefetch_env(const uint8_t *env, int64_t n);
extern int64_t w7_tbe_prefetch_dist(int64_t cached, int64_t table_bytes);
extern int64_t w7_tbe_choose_threads(int64_t work_elems, int64_t work_items, int64_t min_elems,
                                     int64_t min_items, int64_t pool_nt, int64_t max_threads);
extern int64_t w7_tbe_partition_range(int64_t total, int64_t tid, int64_t nthreads, uint8_t *out, int64_t out_len);
extern int64_t w7_tbe_check_finite_f32(const uint8_t *buf, int64_t buf_len, int64_t n);
extern int64_t w7_tbe_parse_quant_mode(const uint8_t *tok, int64_t tok_len);
extern int64_t w7_tbe_scratch_bytes(const uint8_t *sc, int64_t sc_len, int64_t pool_max_threads,
                                    int64_t t_cap_off, int64_t sizeof_sc);
extern int64_t w7_tbe_plan_tables_grow(int64_t cur_cap, int64_t need_t, uint8_t *out, int64_t out_len);
extern int64_t w7_tbe_plan_arena_grow(int64_t cur_ht, int64_t cur_rows, int64_t cur_grads, int64_t cur_wf32,
                                      int64_t need_ht, int64_t need_rows, int64_t need_grads, int64_t need_wf32,
                                      uint8_t *out, int64_t out_len);
extern int64_t w7_tbe_philox4x32_10(uint8_t *out, int64_t out_len, int64_t c0, int64_t c1,
                                    int64_t c2, int64_t c3, int64_t k0, int64_t k1);
extern int64_t w7_tbe_sr_step_key(int64_t sr_seed, int64_t sr_step, uint8_t *out, int64_t out_len);
extern int64_t w7_tbe_f32_to_f16_sr(int64_t f_bits, int64_t rand_bits);
extern int64_t w7_tbe_sr_pack_row16(const uint8_t *wr, int64_t wr_len, uint8_t *dst, int64_t dst_len,
                                    int64_t row, int64_t col_start, int64_t dim, int64_t is_f16,
                                    int64_t sr_k0, int64_t sr_k1);
extern int64_t w7_tbe_validate_csr(const uint8_t *meta, int64_t meta_len, const uint8_t *ro, int64_t ro_len,
                                   const uint8_t *idx, int64_t idx_len, const uint8_t *bo, int64_t bo_len,
                                   int64_t nb, int64_t ntbl, uint8_t *out, int64_t out_len);
extern int64_t w7_tbe_plan_fwd(int64_t st_cuda, int64_t w_pres, int64_t w_cuda, int64_t w_dt, int64_t w_numel,
                               int64_t nb, int64_t ntbl, int64_t dim, int64_t mode, int64_t total_rows,
                               int64_t active_nnz, uint8_t *out, int64_t out_len);
extern int64_t w7_tbe_plan_quant_pack(int64_t st_cuda, int64_t w_pres, int64_t w_cuda, int64_t w_dt, int64_t w_numel,
                                      int64_t rows, int64_t dim, int64_t bits, uint8_t *out, int64_t out_len);
extern int64_t w7_tbe_plan_quant_fwd(int64_t flags, int64_t q_numel, int64_t p_numel, int64_t nb, int64_t ntbl,
                                     int64_t dim, int64_t bits, int64_t mode, int64_t total_rows,
                                     int64_t active_nnz, uint8_t *out, int64_t out_len);
extern int64_t w7_tbe_validate_mmap_open(const uint8_t *path, int64_t path_len, int64_t st_cuda, int64_t dt,
                                         int64_t numel, int64_t max_slot_bytes, uint8_t *out, int64_t out_len);
extern int64_t w7_tbe_validate_mmap_stat(int64_t is_reg, int64_t writable, int64_t unsafe_path,
                                         int64_t sb_uid, int64_t euid, int64_t sb_size, int64_t nbytes);
extern int64_t w7_tbe_bwd_validate_pre(const uint8_t *meta, int64_t meta_len, const uint8_t *spans, int64_t spans_len);
extern int64_t w7_tbe_bwd_validate_post(const uint8_t *meta, int64_t meta_len, const uint8_t *spans, int64_t spans_len,
                                        uint8_t *out, int64_t out_len);
extern int64_t w7_tbe_ht_clear(uint8_t *ht_keys, int64_t ht_keys_len, int64_t ht_cap);
extern int64_t w7_tbe_bwd_count_nonempty(const uint8_t *bo, int64_t bo_len, int64_t bo_i64,
                                         int64_t nb, int64_t ntbl, uint8_t *out, int64_t out_len);
extern int64_t w7_tbe_bwd_fill_tables(const uint8_t *ro, int64_t ro_len, const uint8_t *bo, int64_t bo_len,
                                      int64_t dtype_flags, int64_t nb, int64_t ntbl,
                                      uint8_t *nnz_by_t, int64_t nnz_len, uint8_t *cap_by_t, int64_t cap_len,
                                      uint8_t *order, int64_t order_len);
extern int64_t w7_tbe_bwd_assign_tables(const uint8_t *nnz_by_t, int64_t nnz_len,
                                        const uint8_t *cap_by_t, int64_t cap_len,
                                        uint8_t *order, int64_t order_len,
                                        int64_t non_empty, int64_t dim, int64_t nt,
                                        uint8_t *owner_by_ord, int64_t owner_len,
                                        uint8_t *thr_tables, int64_t tt_len, uint8_t *out_sched, int64_t sched_len);
extern int64_t w7_tbe_bwd_plan_rows_pre(int64_t total_rows, int64_t max_nt, uint8_t *out, int64_t out_len);
extern int64_t w7_tbe_bwd_plan_rows_post(const uint8_t *thr_nnz, int64_t nnz_len, int64_t nt, int64_t max_owned,
                                         int64_t dim, uint8_t *out_ht, int64_t ht_len, uint8_t *out_cap, int64_t cap_len,
                                         uint8_t *out_ge, int64_t ge_len);

static inline bool rt_tbe_is_idx_dtype(RtDtype dt) {
    return dt == DT_I64 || dt == DT_I32;
}

static inline void rt_tbe_prefetch_t0(const void *p) {
#if defined(__AVX512F__) || defined(__SSE__) || defined(__x86_64__) || defined(__i386__)
    _mm_prefetch((const char *)p, _MM_HINT_T0);
#else
    __builtin_prefetch(p, 0, 3);
#endif
}

static inline void rt_tbe_prefetch_row(const uint8_t *base, int64_t row_bytes) {
    for (int64_t off = 0; off < row_bytes; off += 64) {
        rt_tbe_prefetch_t0(base + off);
    }
}

/* Returns configured prefetch distance in rows (0 disables prefetching).
 * Caches ALIEN_ML_TBE_PREFETCH once per process to avoid getenv() on every TBE op. */
static inline int rt_tbe_prefetch_distance(size_t table_bytes) {
    static _Atomic int g_tbe_pf_env = -1;
    int cached = atomic_load_explicit(&g_tbe_pf_env, memory_order_relaxed);
    if (__builtin_expect(cached == -1, 0)) {
        const char *env = getenv("ALIEN_ML_TBE_PREFETCH");
        int parsed = env ? (int)w7_tbe_parse_prefetch_env((const uint8_t *)env, (int64_t)strlen(env)) : -2;
        atomic_store_explicit(&g_tbe_pf_env, parsed, memory_order_relaxed);
        cached = parsed;
    }
    return (int)w7_tbe_prefetch_dist((int64_t)cached, (int64_t)table_bytes);
}

/* Lazily initializes st->pool before querying thread count so fresh sessions
 * immediately use multicore workers once work exceeds the minimum thresholds. */
static inline int rt_tbe_choose_threads(RtState *st, int64_t work_elems, int64_t work_items,
                                        int64_t min_elems, int64_t min_items) {
    if (work_elems < min_elems || work_items < min_items) return 1;
    if (!st->pool.initialized) rt_pool_init(&st->pool);
    return (int)w7_tbe_choose_threads(work_elems, work_items, min_elems, min_items,
                                      st->pool.nthreads, RT_POOL_MAX_THREADS);
}

/* -------------------------------------------------------------------------
 * Grow-Only Per-Thread Scratch Arena for TBE Backward
 * Eliminates per-step malloc/free and mmap page-fault thrashing across calls.
 * ------------------------------------------------------------------------- */

typedef struct {
    int64_t *ht_keys;
    int64_t *ht_vals;
    size_t ht_cap;

    int64_t *active_rows;
    size_t active_rows_cap;

    float *active_grads;
    size_t active_grads_cap;

    float *wf32;
    size_t wf32_cap;
} RtTbeThreadArena;

typedef struct {
    RtTbeThreadArena thr[RT_POOL_MAX_THREADS];
    int64_t *nnz_by_t;
    int64_t *cap_by_t;
    int64_t *order;
    int *owner_by_ord;
    int64_t *thr_tables;
    size_t t_cap;
} RtTbeScratch;

_Static_assert(sizeof(RtTbeThreadArena) == 72 && offsetof(RtTbeThreadArena, ht_keys) == 0 &&
               offsetof(RtTbeThreadArena, ht_vals) == 8 && offsetof(RtTbeThreadArena, ht_cap) == 16 &&
               offsetof(RtTbeThreadArena, active_rows) == 24 &&
               offsetof(RtTbeThreadArena, active_rows_cap) == 32 &&
               offsetof(RtTbeThreadArena, active_grads) == 40 &&
               offsetof(RtTbeThreadArena, active_grads_cap) == 48 &&
               offsetof(RtTbeThreadArena, wf32) == 56 &&
               offsetof(RtTbeThreadArena, wf32_cap) == 64 &&
               offsetof(RtTbeScratch, thr) == 0, "RtTbeThreadArena & RtTbeScratch");

static void rt_tbe_scratch_free(RtState *st) {
    if (!st || !st->tbe_scratch) return;
    RtTbeScratch *sc = (RtTbeScratch *)st->tbe_scratch;
    for (int r = 0; r < RT_POOL_MAX_THREADS; ++r) {
        free(sc->thr[r].ht_keys);
        free(sc->thr[r].ht_vals);
        free(sc->thr[r].active_rows);
        free(sc->thr[r].active_grads);
        free(sc->thr[r].wf32);
    }
    free(sc->nnz_by_t);
    free(sc->cap_by_t);
    free(sc->order);
    free(sc->owner_by_ord);
    free(sc->thr_tables);
    free(sc);
    st->tbe_scratch = NULL;
}

static size_t rt_tbe_scratch_bytes(const RtState *st) {
    if (!st || !st->tbe_scratch) return 0;
    return (size_t)w7_tbe_scratch_bytes((const uint8_t *)st->tbe_scratch, (int64_t)sizeof(RtTbeScratch),
                                        RT_POOL_MAX_THREADS, (int64_t)offsetof(RtTbeScratch, t_cap),
                                        (int64_t)sizeof(RtTbeScratch));
}

static RtTbeScratch *rt_tbe_scratch_get(RtState *st) {
    if (!st->tbe_scratch) st->tbe_scratch = calloc(1, sizeof(RtTbeScratch));
    return (RtTbeScratch *)st->tbe_scratch;
}

static bool rt_tbe_scratch_ensure_tables(RtTbeScratch *sc, size_t need_t) {
    W7TbeGrowPlan pl = {0};
    int64_t rc = w7_tbe_plan_tables_grow((int64_t)sc->t_cap, (int64_t)need_t, (uint8_t *)&pl, (int64_t)sizeof(pl));
    if (rc <= 0) return rc == 0;
    int64_t *a = (int64_t *)malloc((size_t)pl.b0);
    int64_t *b = (int64_t *)malloc((size_t)pl.b0);
    int64_t *c = (int64_t *)malloc((size_t)pl.b0);
    int *d = (int *)malloc((size_t)pl.b1);
    int64_t *e = (int64_t *)malloc((size_t)pl.b0);
    if (!a || !b || !c || !d || !e) {
        free(a);
        free(b);
        free(c);
        free(d);
        free(e);
        return false;
    }
    free(sc->nnz_by_t);
    free(sc->cap_by_t);
    free(sc->order);
    free(sc->owner_by_ord);
    free(sc->thr_tables);
    sc->nnz_by_t = a;
    sc->cap_by_t = b;
    sc->order = c;
    sc->owner_by_ord = d;
    sc->thr_tables = e;
    sc->t_cap = (size_t)pl.c0;
    return true;
}

static bool rt_tbe_thread_arena_ensure(RtTbeThreadArena *ta, size_t ht_cap,
                                       size_t need_rows, size_t need_grads, size_t need_wf32) {
    W7TbeGrowPlan pl = {0};
    if (w7_tbe_plan_arena_grow((int64_t)ta->ht_cap, (int64_t)ta->active_rows_cap,
                               (int64_t)ta->active_grads_cap, (int64_t)ta->wf32_cap,
                               (int64_t)ht_cap, (int64_t)need_rows, (int64_t)need_grads,
                               (int64_t)need_wf32, (uint8_t *)&pl, (int64_t)sizeof(pl)) < 0) {
        return false;
    }
    if (pl.c0) {
        int64_t *nk = (int64_t *)malloc((size_t)pl.b0);
        int64_t *nv = (int64_t *)malloc((size_t)pl.b0);
        if (!nk || !nv) {
            free(nk);
            free(nv);
            return false;
        }
        free(ta->ht_keys);
        free(ta->ht_vals);
        ta->ht_keys = nk;
        ta->ht_vals = nv;
        ta->ht_cap = (size_t)pl.c0;
    }
    if (pl.c1) {
        int64_t *nr = (int64_t *)malloc((size_t)pl.b1);
        if (!nr) return false;
        free(ta->active_rows);
        ta->active_rows = nr;
        ta->active_rows_cap = (size_t)pl.c1;
    }
    if (pl.c2) {
        float *ng = (float *)malloc((size_t)pl.b2);
        if (!ng) return false;
        free(ta->active_grads);
        ta->active_grads = ng;
        ta->active_grads_cap = (size_t)pl.c2;
    }
    if (pl.c3) {
        float *nw = (float *)malloc((size_t)pl.b3);
        if (!nw) return false;
        free(ta->wf32);
        ta->wf32 = nw;
        ta->wf32_cap = (size_t)pl.c3;
    }
    return true;
}

/* -------------------------------------------------------------------------
 * Counter-Based Philox-4x32-10 PRNG & Stochastic Rounding (BF16 / FP16)
 * Matches lib/ml/philox.aln Salmon et al. SC11 constants bit-for-bit.
 * ------------------------------------------------------------------------- */

static inline void rt_tbe_philox4x32_10(uint32_t c0, uint32_t c1, uint32_t c2, uint32_t c3,
                                        uint32_t k0, uint32_t k1, uint32_t out[4]) {
    (void)w7_tbe_philox4x32_10((uint8_t *)out, 16, (int64_t)c0, (int64_t)c1, (int64_t)c2,
                               (int64_t)c3, (int64_t)k0, (int64_t)k1);
    RT_W7_TBE_UNPOISON(out, 16);
}

static inline void rt_tbe_sr_step_key(uint64_t sr_seed, uint64_t sr_step,
                                      uint32_t *out_k0, uint32_t *out_k1) {
    uint32_t ks[2] = {0, 0};
    (void)w7_tbe_sr_step_key((int64_t)sr_seed, (int64_t)sr_step, (uint8_t *)ks, 8);
    *out_k0 = ks[0];
    *out_k1 = ks[1];
}

/* Exact unbiased stochastic rounding from f32 to IEEE-754 f16 (normals & subnormals). */
static inline uint16_t rt_f32_to_f16_sr(float f, uint32_t rand_bits) {
    uint32_t u;
    memcpy(&u, &f, sizeof(u));
    return (uint16_t)w7_tbe_f32_to_f16_sr((int64_t)u, (int64_t)rand_bits);
}

#if defined(__AVX512F__)
/* Accumulates one weighted D % 16 != 0 TAIL vector under live-lane mask `m`.
 * The dead lanes of a tail vector are zero padding, so `0 * psw` with an infinite per-sample weight
 * raised FE_INVALID on lanes whose results the masked store discards, killing a daemon that traps
 * FE_INVALID | FE_OVERFLOW with SIGFPE. Both operands are zeroed outside `m` BEFORE the hardware
 * masked multiply, so the dead lanes compute 0 * 0 and raise nothing even where a compiler lowers a
 * masked intrinsic to an unmasked operation plus a blend (Clang 22 does). Live lanes keep the exact
 * non-FMA mul-then-add of the unmasked kernels. */
static inline __m512 rt_tbe_tail_acc_w(__m512 acc, __m512 v, __m512 vw, __mmask16 m) {
#if defined(__clang__)
#pragma clang fp exceptions(strict)
#endif
    __m512 p = _mm512_maskz_mul_ps(m, _mm512_maskz_mov_ps(m, v), _mm512_maskz_mov_ps(m, vw));
    return _mm512_mask_add_ps(acc, m, acc, p);
}

/* Dequantizes and accumulates one INT8 / INT4 tail vector under live-lane mask `m`, the same dead-lane
 * rule as rt_tbe_tail_acc_w: an unmasked dead lane computed `0 * scale + bias`, which overflows for an
 * extreme row bias (+-3e38 over a multi-index bag), and `* psw` turns an infinite weight into NaN.
 * `use_w` selects the weighted form so an unweighted bag keeps its exact two-operation sequence. */
static inline __m512 rt_tbe_tail_acc_deq(__m512 acc, __m512 qf, __m512 vs, __m512 vb,
                                         __m512 vw, bool use_w, __mmask16 m) {
#if defined(__clang__)
#pragma clang fp exceptions(strict)
#endif
    __m512 q = _mm512_maskz_mov_ps(m, qf);
    __m512 deq = _mm512_mask_add_ps(_mm512_setzero_ps(), m,
                                    _mm512_maskz_mul_ps(m, q, _mm512_maskz_mov_ps(m, vs)),
                                    _mm512_maskz_mov_ps(m, vb));
    if (use_w) deq = _mm512_maskz_mul_ps(m, deq, _mm512_maskz_mov_ps(m, vw));
    return _mm512_mask_add_ps(acc, m, acc, deq);
}

/* Vectorized RNE conversion from 16 f32 lanes to 16 bf16 lanes matching rt_f32_to_bf16. */
static inline __m256i rt_avx512_f32_to_bf16_rne(__m512 vf) {
    __m512i vu = _mm512_castps_si512(vf);
    __m512i vabs = _mm512_and_si512(vu, _mm512_set1_epi32(0x7FFFFFFF));
    __mmask16 nan_mask = _mm512_cmpgt_epu32_mask(vabs, _mm512_set1_epi32(0x7F800000));
    __m512i lsb = _mm512_and_si512(_mm512_srli_epi32(vu, 16), _mm512_set1_epi32(1));
    __m512i bias = _mm512_add_epi32(_mm512_set1_epi32(0x7FFF), lsb);
    __m512i rounded = _mm512_srli_epi32(_mm512_add_epi32(vu, bias), 16);
    __m512i nan_res = _mm512_or_si512(_mm512_srli_epi32(vu, 16), _mm512_set1_epi32(0x0040));
    __m512i res32 = _mm512_mask_mov_epi32(rounded, nan_mask, nan_res);
    return _mm512_cvtepi32_epi16(res32);
}

static inline __m512 rt_avx512_load_bf16_as_f32(const uint16_t *src) {
    __m256i v16 = _mm256_loadu_si256((const __m256i *)(const void *)src);
    return _mm512_castsi512_ps(_mm512_slli_epi32(_mm512_cvtepu16_epi32(v16), 16));
}

static inline __m512 rt_avx512_load_f16_as_f32(const uint16_t *src) {
    __m256i v16 = _mm256_loadu_si256((const __m256i *)(const void *)src);
    return _mm512_cvtph_ps(v16);
}

/* Computes 4 consecutive Philox-4x32-10 blocks (16 uint32 outputs for c0_base + 0..3) in parallel
 * using 8-wide 64-bit vpmuludq. Output lane order matches 4 sequential calls to rt_tbe_philox4x32_10. */
static inline __m512i rt_tbe_philox4x32_10_x4_avx512(uint32_t c0_base, uint32_t c1, uint32_t c2,
                                                     uint32_t c3, uint32_t k0, uint32_t k1) {
    __m512i vc02 = _mm512_set_epi64((long long)c2, (long long)(c0_base + 3u),
                                    (long long)c2, (long long)(c0_base + 2u),
                                    (long long)c2, (long long)(c0_base + 1u),
                                    (long long)c2, (long long)(c0_base + 0u));
    __m512i vc13 = _mm512_set_epi64((long long)c3, (long long)c1,
                                    (long long)c3, (long long)c1,
                                    (long long)c3, (long long)c1,
                                    (long long)c3, (long long)c1);
    const __m512i vmul = _mm512_set_epi64((long long)UINT32_C(0xCD9E8D57), (long long)UINT32_C(0xD2511F53),
                                          (long long)UINT32_C(0xCD9E8D57), (long long)UINT32_C(0xD2511F53),
                                          (long long)UINT32_C(0xCD9E8D57), (long long)UINT32_C(0xD2511F53),
                                          (long long)UINT32_C(0xCD9E8D57), (long long)UINT32_C(0xD2511F53));
    const __m512i vkw = _mm512_set_epi64((long long)UINT32_C(0xBB67AE85), (long long)UINT32_C(0x9E3779B9),
                                         (long long)UINT32_C(0xBB67AE85), (long long)UINT32_C(0x9E3779B9),
                                         (long long)UINT32_C(0xBB67AE85), (long long)UINT32_C(0x9E3779B9),
                                         (long long)UINT32_C(0xBB67AE85), (long long)UINT32_C(0x9E3779B9));
    __m512i vk = _mm512_set_epi64((long long)k1, (long long)k0,
                                  (long long)k1, (long long)k0,
                                  (long long)k1, (long long)k0,
                                  (long long)k1, (long long)k0);
    for (int round = 0; round < 10; ++round) {
        __m512i vp = _mm512_mul_epu32(vc02, vmul);
        __m512i vp_sw = _mm512_shuffle_epi32(vp, _MM_PERM_BADC);
        __m512i vhi_sw = _mm512_srli_epi64(vp_sw, 32);
        vc02 = _mm512_ternarylogic_epi32(vhi_sw, vc13, vk, 0x96);
        vc13 = vp_sw;
        vk = _mm512_add_epi32(vk, vkw);
    }
    return _mm512_mask_mov_epi32(vc02, (__mmask16)0xAAAAu, _mm512_slli_epi64(vc13, 32));
}

/* Computes 16 consecutive Philox-4x32-10 blocks (64 uint32 outputs for c0_base + 0..15) as 4
 * interleaved AVX-512 streams in a single 10-round loop to maximize ILP on D=64 rows. */
static inline void rt_tbe_philox4x32_10_x16_avx512(uint32_t c0_base, uint32_t c1, uint32_t c2,
                                                   uint32_t c3, uint32_t k0, uint32_t k1,
                                                   __m512i out[4]) {
    __m512i a0 = _mm512_set_epi64((long long)c2, (long long)(c0_base + 3u), (long long)c2, (long long)(c0_base + 2u),
                                  (long long)c2, (long long)(c0_base + 1u), (long long)c2, (long long)(c0_base + 0u));
    __m512i a1 = _mm512_set_epi64((long long)c2, (long long)(c0_base + 7u), (long long)c2, (long long)(c0_base + 6u),
                                  (long long)c2, (long long)(c0_base + 5u), (long long)c2, (long long)(c0_base + 4u));
    __m512i a2 = _mm512_set_epi64((long long)c2, (long long)(c0_base + 11u), (long long)c2, (long long)(c0_base + 10u),
                                  (long long)c2, (long long)(c0_base + 9u), (long long)c2, (long long)(c0_base + 8u));
    __m512i a3 = _mm512_set_epi64((long long)c2, (long long)(c0_base + 15u), (long long)c2, (long long)(c0_base + 14u),
                                  (long long)c2, (long long)(c0_base + 13u), (long long)c2, (long long)(c0_base + 12u));
    __m512i b0 = _mm512_set_epi64((long long)c3, (long long)c1, (long long)c3, (long long)c1,
                                  (long long)c3, (long long)c1, (long long)c3, (long long)c1);
    __m512i b1 = b0, b2 = b0, b3 = b0;
    const __m512i vmul = _mm512_set_epi64((long long)UINT32_C(0xCD9E8D57), (long long)UINT32_C(0xD2511F53),
                                          (long long)UINT32_C(0xCD9E8D57), (long long)UINT32_C(0xD2511F53),
                                          (long long)UINT32_C(0xCD9E8D57), (long long)UINT32_C(0xD2511F53),
                                          (long long)UINT32_C(0xCD9E8D57), (long long)UINT32_C(0xD2511F53));
    const __m512i vkw = _mm512_set_epi64((long long)UINT32_C(0xBB67AE85), (long long)UINT32_C(0x9E3779B9),
                                         (long long)UINT32_C(0xBB67AE85), (long long)UINT32_C(0x9E3779B9),
                                         (long long)UINT32_C(0xBB67AE85), (long long)UINT32_C(0x9E3779B9),
                                         (long long)UINT32_C(0xBB67AE85), (long long)UINT32_C(0x9E3779B9));
    __m512i vk = _mm512_set_epi64((long long)k1, (long long)k0, (long long)k1, (long long)k0,
                                  (long long)k1, (long long)k0, (long long)k1, (long long)k0);
    for (int round = 0; round < 10; ++round) {
        __m512i p0 = _mm512_shuffle_epi32(_mm512_mul_epu32(a0, vmul), _MM_PERM_BADC);
        __m512i p1 = _mm512_shuffle_epi32(_mm512_mul_epu32(a1, vmul), _MM_PERM_BADC);
        __m512i p2 = _mm512_shuffle_epi32(_mm512_mul_epu32(a2, vmul), _MM_PERM_BADC);
        __m512i p3 = _mm512_shuffle_epi32(_mm512_mul_epu32(a3, vmul), _MM_PERM_BADC);
        a0 = _mm512_ternarylogic_epi32(_mm512_srli_epi64(p0, 32), b0, vk, 0x96); b0 = p0;
        a1 = _mm512_ternarylogic_epi32(_mm512_srli_epi64(p1, 32), b1, vk, 0x96); b1 = p1;
        a2 = _mm512_ternarylogic_epi32(_mm512_srli_epi64(p2, 32), b2, vk, 0x96); b2 = p2;
        a3 = _mm512_ternarylogic_epi32(_mm512_srli_epi64(p3, 32), b3, vk, 0x96); b3 = p3;
        vk = _mm512_add_epi32(vk, vkw);
    }
    out[0] = _mm512_mask_mov_epi32(a0, (__mmask16)0xAAAAu, _mm512_slli_epi64(b0, 32));
    out[1] = _mm512_mask_mov_epi32(a1, (__mmask16)0xAAAAu, _mm512_slli_epi64(b1, 32));
    out[2] = _mm512_mask_mov_epi32(a2, (__mmask16)0xAAAAu, _mm512_slli_epi64(b2, 32));
    out[3] = _mm512_mask_mov_epi32(a3, (__mmask16)0xAAAAu, _mm512_slli_epi64(b3, 32));
}

/* Vectorized unbiased stochastic rounding f32 -> bf16, bit-identical to rt_f32_to_bf16_sr. */
static inline __m256i rt_avx512_f32_to_bf16_sr(__m512 vf, __m512i vrnd) {
    __m512i vu = _mm512_castps_si512(vf);
    __m512i vabs = _mm512_and_si512(vu, _mm512_set1_epi32(0x7FFFFFFF));
    __m512i vinf = _mm512_set1_epi32(0x7F800000);
    __mmask16 nan_m = _mm512_cmpgt_epu32_mask(vabs, vinf);
    __mmask16 inf_m = _mm512_cmpeq_epi32_mask(vabs, vinf);
    __m512i vsum = _mm512_add_epi32(vu, _mm512_and_si512(vrnd, _mm512_set1_epi32(0xFFFF)));
    __m512i res32 = _mm512_srli_epi32(vsum, 16);
    __m512i raw_hi = _mm512_srli_epi32(vu, 16);
    res32 = _mm512_mask_mov_epi32(res32, inf_m, raw_hi);
    res32 = _mm512_mask_mov_epi32(res32, nan_m, _mm512_or_si512(raw_hi, _mm512_set1_epi32(0x0040)));
    return _mm512_cvtepi32_epi16(res32);
}

/* Vectorized unbiased stochastic rounding f32 -> f16, bit-identical to rt_f32_to_f16_sr. */
static inline __m256i rt_avx512_f32_to_f16_sr(__m512 vf, __m512i vrnd) {
    __m512i vu = _mm512_castps_si512(vf);
    __m512i vabs = _mm512_and_si512(vu, _mm512_set1_epi32(0x7FFFFFFF));
    __mmask16 ge_norm = _mm512_cmpge_epu32_mask(vabs, _mm512_set1_epi32(0x38800000));
    __mmask16 lt_ovf = _mm512_cmplt_epu32_mask(vabs, _mm512_set1_epi32(0x47800000));
    __mmask16 zero_m = _mm512_cmpeq_epi32_mask(vabs, _mm512_setzero_si512());
    if (((ge_norm & lt_ovf) | zero_m) == (__mmask16)0xFFFFu) {
        __m512i vsign = _mm512_and_si512(_mm512_srli_epi32(vu, 16), _mm512_set1_epi32(0x8000));
        __m512i rounded = _mm512_add_epi32(vabs, _mm512_and_si512(vrnd, _mm512_set1_epi32(0x1FFF)));
        __m512i exp32 = _mm512_and_si512(_mm512_srli_epi32(rounded, 23), _mm512_set1_epi32(0xFF));
        __mmask16 ovf_m = _mm512_cmpge_epu32_mask(exp32, _mm512_set1_epi32(143));
        __m512i exp16 = _mm512_slli_epi32(_mm512_sub_epi32(exp32, _mm512_set1_epi32(112)), 10);
        __m512i mant16 = _mm512_and_si512(_mm512_srli_epi32(rounded, 13), _mm512_set1_epi32(0x03FF));
        __m512i res = _mm512_or_si512(vsign, _mm512_or_si512(exp16, mant16));
        res = _mm512_mask_mov_epi32(res, ovf_m, _mm512_or_si512(vsign, _mm512_set1_epi32(0x7C00)));
        res = _mm512_mask_mov_epi32(res, zero_m, vsign);
        return _mm512_cvtepi32_epi16(res);
    }
    float fs[16];
    uint32_t rs[16];
    uint16_t out[16];
    _mm512_storeu_ps(fs, vf);
    _mm512_storeu_si512((void *)rs, vrnd);
    for (int i = 0; i < 16; ++i) out[i] = rt_f32_to_f16_sr(fs[i], rs[i]);
    return _mm256_loadu_si256((const __m256i *)(const void *)out);
}
#endif
/* CR1-W2 end */

/* Validates table_row_offsets[T+1], bag_offsets[T*B+1], and every index in [0, V_t).
 * Sets *out_total_rows = table_row_offsets[T] and *out_active_nnz = bag_offsets[T*B] - bag_offsets[0]. */
static bool rt_tbe_validate_csr(const RtSlot *row_offs, const RtSlot *indices,
                                const RtSlot *bag_offs, const RtSlot *psw,
                                int64_t B, int64_t T,
                                int64_t *out_total_rows, int64_t *out_active_nnz,
                                char *errcode, char *errbuf, size_t errsz) {
    static const char *const k_codes[13] = {
        NULL, "ERR_STALE_HANDLE", "ERR_INVALID_ARG", "ERR_INVALID_ARG", "ERR_INVALID_ARG",
        "ERR_INVALID_ARG", "ERR_RANGE", "ERR_RANGE", "ERR_RANGE", "ERR_RANGE",
        "ERR_RANGE", "ERR_RANGE", "ERR_RANGE"
    };
    static const char *const k_msgs[13] = {
        NULL,
        "stale TBE CSR handle",
        "CPU TBE op not supported on CUDA backend",
        "TBE index/offset tensors must be i64 or i32",
        "TBE per_sample_weights must be f32 with numel >= indices.numel",
        "TBE invalid B/T dimensions",
        "TBE table_row_offsets shorter than T+1",
        "TBE bag_offsets shorter than T*B+1",
        "TBE table_row_offsets[0] must be 0",
        "TBE table_row_offsets not monotonic",
        "TBE bag_offsets[0] out of range",
        "TBE bag_offsets non-monotonic or out of range",
        "TBE index out of table bounds"
    };
    W7TbeCsrMeta m = {0};
    if (!row_offs || !indices || !bag_offs) {
        m.cuda_flags = 16;
    } else {
        m.ro_dt = (int64_t)row_offs->dtype;
        m.ro_numel = row_offs->numel;
        m.idx_dt = (int64_t)indices->dtype;
        m.idx_numel = indices->numel;
        m.bo_dt = (int64_t)bag_offs->dtype;
        m.bo_numel = bag_offs->numel;
        m.psw_present = psw ? 1 : 0;
        m.psw_dt = psw ? (int64_t)psw->dtype : 0;
        m.psw_numel = psw ? psw->numel : 0;
        m.cuda_flags = (row_offs->is_cuda ? 1 : 0) | (indices->is_cuda ? 2 : 0) |
                       (bag_offs->is_cuda ? 4 : 0) | ((psw && psw->is_cuda) ? 8 : 0);
    }
    W7TbeCsrOut out = {0, 0};
    int64_t rc = w7_tbe_validate_csr(
        (const uint8_t *)&m, (int64_t)sizeof(m),
        row_offs ? (const uint8_t *)row_offs->host_ptr : NULL, row_offs ? (int64_t)row_offs->nbytes : 0,
        indices ? (const uint8_t *)indices->host_ptr : NULL, indices ? (int64_t)indices->nbytes : 0,
        bag_offs ? (const uint8_t *)bag_offs->host_ptr : NULL, bag_offs ? (int64_t)bag_offs->nbytes : 0,
        B, T, (uint8_t *)&out, (int64_t)sizeof(out));
    if (rc != 0) {
        int idx = (rc >= 1 && rc <= 12) ? (int)rc : 5;
        return TBE_ERR(k_codes[idx], k_msgs[idx]);
    }
    RT_W7_TBE_UNPOISON(&out, sizeof(out));
    int64_t tb = T * B;
    int64_t L = indices->numel;
    int64_t b0 = out.active_nnz;
    int64_t prev_b = b0;
    if (bag_offs->dtype == DT_I64) {
        const int64_t *bo64 = (const int64_t *)bag_offs->host_ptr;
        int64_t i = 1;
#if defined(__AVX512F__)
        const __m512i vL = _mm512_set1_epi64((long long)L);
        for (; i + 8 <= tb + 1; i += 8) {
            __m512i vp = _mm512_loadu_si512((const void *)(bo64 + i - 1));
            __m512i vc = _mm512_loadu_si512((const void *)(bo64 + i));
            if (_mm512_cmpgt_epi64_mask(vp, vc) != 0 || _mm512_cmpgt_epi64_mask(vc, vL) != 0) {
                return TBE_ERR(k_codes[11], k_msgs[11]);
            }
        }
        prev_b = bo64[i - 1];
#endif
        for (; i <= tb; ++i) {
            int64_t cur_b = bo64[i];
            if (cur_b < prev_b || cur_b > L) return TBE_ERR(k_codes[11], k_msgs[11]);
            prev_b = cur_b;
        }
    } else {
        const int32_t *bo32 = (const int32_t *)bag_offs->host_ptr;
        int64_t i = 1;
#if defined(__AVX512F__)
        if (L <= (int64_t)INT32_MAX) {
            const __m512i vL = _mm512_set1_epi32((int)L);
            for (; i + 16 <= tb + 1; i += 16) {
                __m512i vp = _mm512_loadu_si512((const void *)(bo32 + i - 1));
                __m512i vc = _mm512_loadu_si512((const void *)(bo32 + i));
                if (_mm512_cmpgt_epi32_mask(vp, vc) != 0 || _mm512_cmpgt_epi32_mask(vc, vL) != 0) {
                    return TBE_ERR(k_codes[11], k_msgs[11]);
                }
            }
            prev_b = (int64_t)bo32[i - 1];
        }
#endif
        for (; i <= tb; ++i) {
            int64_t cur_b = (int64_t)bo32[i];
            if (cur_b < prev_b || cur_b > L) return TBE_ERR(k_codes[11], k_msgs[11]);
            prev_b = cur_b;
        }
    }
    const bool idx_i64 = (indices->dtype == DT_I64);
    const int64_t *idx64 = idx_i64 ? (const int64_t *)indices->host_ptr : NULL;
    const int32_t *idx32 = idx_i64 ? NULL : (const int32_t *)indices->host_ptr;
    for (int64_t t = 0; t < T; ++t) {
        int64_t local_v = rt_read_idx_elem(row_offs, t + 1) - rt_read_idx_elem(row_offs, t);
        int64_t seg_start = rt_read_idx_elem(bag_offs, t * B);
        int64_t seg_end = rt_read_idx_elem(bag_offs, (t + 1) * B);
        int64_t k = seg_start;
        if (idx_i64) {
#if defined(__AVX512F__)
            __m512i vlim = _mm512_set1_epi64((long long)local_v);
            for (; k + 8 <= seg_end; k += 8) {
                __m512i vi = _mm512_loadu_si512((const void *)(idx64 + k));
                if (_mm512_cmpge_epu64_mask(vi, vlim) != 0) return TBE_ERR(k_codes[12], k_msgs[12]);
            }
#endif
            const uint64_t ulv = (uint64_t)local_v;
            for (; k + 4 <= seg_end; k += 4) {
                unsigned bad = ((uint64_t)idx64[k] >= ulv) | ((uint64_t)idx64[k + 1] >= ulv) |
                               ((uint64_t)idx64[k + 2] >= ulv) | ((uint64_t)idx64[k + 3] >= ulv);
                if (__builtin_expect(bad != 0u, 0)) return TBE_ERR(k_codes[12], k_msgs[12]);
            }
            for (; k < seg_end; ++k) {
                if ((uint64_t)idx64[k] >= ulv) return TBE_ERR(k_codes[12], k_msgs[12]);
            }
        } else {
#if defined(__AVX512F__)
            if (local_v <= (int64_t)INT32_MAX) {
                __m512i vlim = _mm512_set1_epi32((int)local_v);
                for (; k + 16 <= seg_end; k += 16) {
                    __m512i vi = _mm512_loadu_si512((const void *)(idx32 + k));
                    if (_mm512_cmpge_epu32_mask(vi, vlim) != 0) return TBE_ERR(k_codes[12], k_msgs[12]);
                }
            }
#endif
            const uint64_t ulv = (uint64_t)local_v;
            for (; k + 4 <= seg_end; k += 4) {
                unsigned bad = ((uint64_t)(int64_t)idx32[k] >= ulv) | ((uint64_t)(int64_t)idx32[k + 1] >= ulv) |
                               ((uint64_t)(int64_t)idx32[k + 2] >= ulv) | ((uint64_t)(int64_t)idx32[k + 3] >= ulv);
                if (__builtin_expect(bad != 0u, 0)) return TBE_ERR(k_codes[12], k_msgs[12]);
            }
            for (; k < seg_end; ++k) {
                if ((uint64_t)(int64_t)idx32[k] >= ulv) return TBE_ERR(k_codes[12], k_msgs[12]);
            }
        }
    }
    *out_total_rows = out.total_rows;
    *out_active_nnz = prev_b - b0;
    return true;
}

/* -------------------------------------------------------------------------
 * 1. Fused Multi-Table Batched Embedding Forward (TBE_FWD: f32 / bf16 / f16)
 * ------------------------------------------------------------------------- */

typedef struct {
    const void *weights;
    RtDtype w_dtype;
    const RtSlot *row_offs;
    const RtSlot *indices;
    const RtSlot *bag_offs;
    const float *psw;
    float *out;
    int64_t B;
    int64_t T;
    int64_t D;
    int mode;
    int pf_dist;
    _Atomic bool sigbus_hit;
} RtTbeFwdCtx;

static inline int64_t rt_tbe_idx_at(const int64_t *idx64, const int32_t *idx32, int64_t k) {
    return idx64 ? idx64[k] : (int64_t)idx32[k];
}

/* Only look ahead within validated indices for the current table. This can
 * cross bag boundaries in a contiguous worker slice, including length-1 bags. */
static inline void rt_tbe_fwd_prefetch(const RtTbeFwdCtx *c,
                                      const int64_t *idx64, const int32_t *idx32,
                                      int64_t row_base, int64_t k, int64_t pf_stop,
                                      int64_t row_bytes) {
    if (k < pf_stop) {
        int64_t row = row_base + rt_tbe_idx_at(idx64, idx32, k + c->pf_dist);
        rt_tbe_prefetch_row((const uint8_t *)c->weights + row * row_bytes, row_bytes);
    }
}

/* Reduces one bag into dst[0..D-1] using non-FMA arithmetic so AVX-512F and
 * scalar builds are bit-identical for f32, bf16, and f16 weights. */
static inline void rt_tbe_fwd_one_bag(const RtTbeFwdCtx *c,
                                      const int64_t *idx64, const int32_t *idx32,
                                      int64_t row_base, int64_t s0, int64_t s1,
                                      int64_t pf_end, float *dst) {
#if defined(__clang__)
#pragma STDC FP_CONTRACT OFF
#endif
    int64_t D = c->D;
    int64_t row_bytes = D * (c->w_dtype == DT_F32 ? 4 : 2);
    int64_t pf_stop = c->pf_dist > 0 ? pf_end - c->pf_dist : 0;
    if (s0 >= s1) {
        if (D > 0) memset(dst, 0, (size_t)D * sizeof(float));
        return;
    }

    const float *wf32 = (c->w_dtype == DT_F32) ? (const float *)c->weights : NULL;
    const uint16_t *w16 = (c->w_dtype != DT_F32) ? (const uint16_t *)c->weights : NULL;
    const bool do_mean = (c->mode == 1 && (s1 - s0) > 1);
    const float inv = do_mean ? (1.0f / (float)(s1 - s0)) : 1.0f;

#if defined(__AVX512F__)
    /* Register-tiled fast path for all D <= 128 (exact multiples of 16 and general D via masked tail)
     * using non-FMA arithmetic so AVX-512F and scalar builds remain bit-identical. */
    if (D <= 128) {
        int full_vecs = (int)(D >> 4);
        int tail = (int)(D & 15);
        __mmask16 tmask = tail ? (__mmask16)((1u << (unsigned)tail) - 1u) : (__mmask16)0u;
        __m512 acc[8];
        int nvec = full_vecs + (tail ? 1 : 0);
        for (int v = 0; v < nvec; ++v) acc[v] = _mm512_setzero_ps();
        if (!c->psw) {
            if (c->w_dtype == DT_F32) {
                if (D == 64) {
                    __m512 a0 = _mm512_setzero_ps(), a1 = _mm512_setzero_ps();
                    __m512 a2 = _mm512_setzero_ps(), a3 = _mm512_setzero_ps();
                    for (int64_t k = s0; k < s1; ++k) {
                        rt_tbe_fwd_prefetch(c, idx64, idx32, row_base, k, pf_stop, row_bytes);
                        const float *src = wf32 + (row_base + rt_tbe_idx_at(idx64, idx32, k)) * 64;
                        a0 = _mm512_add_ps(a0, _mm512_loadu_ps(src));
                        a1 = _mm512_add_ps(a1, _mm512_loadu_ps(src + 16));
                        a2 = _mm512_add_ps(a2, _mm512_loadu_ps(src + 32));
                        a3 = _mm512_add_ps(a3, _mm512_loadu_ps(src + 48));
                    }
                    if (do_mean) {
                        __m512 vi = _mm512_set1_ps(inv);
                        a0 = _mm512_mul_ps(a0, vi); a1 = _mm512_mul_ps(a1, vi);
                        a2 = _mm512_mul_ps(a2, vi); a3 = _mm512_mul_ps(a3, vi);
                    }
                    _mm512_storeu_ps(dst, a0); _mm512_storeu_ps(dst + 16, a1);
                    _mm512_storeu_ps(dst + 32, a2); _mm512_storeu_ps(dst + 48, a3);
                    return;
                }
                if (D == 48) {
                    __m512 a0 = _mm512_setzero_ps(), a1 = _mm512_setzero_ps(), a2 = _mm512_setzero_ps();
                    for (int64_t k = s0; k < s1; ++k) {
                        rt_tbe_fwd_prefetch(c, idx64, idx32, row_base, k, pf_stop, row_bytes);
                        const float *src = wf32 + (row_base + rt_tbe_idx_at(idx64, idx32, k)) * 48;
                        a0 = _mm512_add_ps(a0, _mm512_loadu_ps(src));
                        a1 = _mm512_add_ps(a1, _mm512_loadu_ps(src + 16));
                        a2 = _mm512_add_ps(a2, _mm512_loadu_ps(src + 32));
                    }
                    if (do_mean) {
                        __m512 vi = _mm512_set1_ps(inv);
                        a0 = _mm512_mul_ps(a0, vi); a1 = _mm512_mul_ps(a1, vi); a2 = _mm512_mul_ps(a2, vi);
                    }
                    _mm512_storeu_ps(dst, a0); _mm512_storeu_ps(dst + 16, a1); _mm512_storeu_ps(dst + 32, a2);
                    return;
                }
                for (int64_t k = s0; k < s1; ++k) {
                    rt_tbe_fwd_prefetch(c, idx64, idx32, row_base, k, pf_stop, row_bytes);
                    const float *src = wf32 + (row_base + rt_tbe_idx_at(idx64, idx32, k)) * D;
                    for (int v = 0; v < full_vecs; ++v) acc[v] = _mm512_add_ps(acc[v], _mm512_loadu_ps(src + v * 16));
                    if (tail) acc[full_vecs] = _mm512_add_ps(acc[full_vecs], _mm512_maskz_loadu_ps(tmask, src + full_vecs * 16));
                }
            } else if (c->w_dtype == DT_BF16) {
                if (D == 64) {
                    __m512 a0 = _mm512_setzero_ps(), a1 = _mm512_setzero_ps();
                    __m512 a2 = _mm512_setzero_ps(), a3 = _mm512_setzero_ps();
                    for (int64_t k = s0; k < s1; ++k) {
                        rt_tbe_fwd_prefetch(c, idx64, idx32, row_base, k, pf_stop, row_bytes);
                        const uint16_t *src = w16 + (row_base + rt_tbe_idx_at(idx64, idx32, k)) * 64;
                        a0 = _mm512_add_ps(a0, rt_avx512_load_bf16_as_f32(src));
                        a1 = _mm512_add_ps(a1, rt_avx512_load_bf16_as_f32(src + 16));
                        a2 = _mm512_add_ps(a2, rt_avx512_load_bf16_as_f32(src + 32));
                        a3 = _mm512_add_ps(a3, rt_avx512_load_bf16_as_f32(src + 48));
                    }
                    if (do_mean) {
                        __m512 vi = _mm512_set1_ps(inv);
                        a0 = _mm512_mul_ps(a0, vi); a1 = _mm512_mul_ps(a1, vi);
                        a2 = _mm512_mul_ps(a2, vi); a3 = _mm512_mul_ps(a3, vi);
                    }
                    _mm512_storeu_ps(dst, a0); _mm512_storeu_ps(dst + 16, a1);
                    _mm512_storeu_ps(dst + 32, a2); _mm512_storeu_ps(dst + 48, a3);
                    return;
                }
                for (int64_t k = s0; k < s1; ++k) {
                    rt_tbe_fwd_prefetch(c, idx64, idx32, row_base, k, pf_stop, row_bytes);
                    const uint16_t *src = w16 + (row_base + rt_tbe_idx_at(idx64, idx32, k)) * D;
                    for (int v = 0; v < full_vecs; ++v) acc[v] = _mm512_add_ps(acc[v], rt_avx512_load_bf16_as_f32(src + v * 16));
                    if (tail) {
                        uint16_t tmp16[16] = {0};
                        memcpy(tmp16, src + full_vecs * 16, (size_t)tail * sizeof(uint16_t));
                        acc[full_vecs] = _mm512_add_ps(acc[full_vecs], rt_avx512_load_bf16_as_f32(tmp16));
                    }
                }
            } else {
                for (int64_t k = s0; k < s1; ++k) {
                    rt_tbe_fwd_prefetch(c, idx64, idx32, row_base, k, pf_stop, row_bytes);
                    const uint16_t *src = w16 + (row_base + rt_tbe_idx_at(idx64, idx32, k)) * D;
                    for (int v = 0; v < full_vecs; ++v) acc[v] = _mm512_add_ps(acc[v], rt_avx512_load_f16_as_f32(src + v * 16));
                    if (tail) {
                        uint16_t tmp16[16] = {0};
                        memcpy(tmp16, src + full_vecs * 16, (size_t)tail * sizeof(uint16_t));
                        acc[full_vecs] = _mm512_add_ps(acc[full_vecs], rt_avx512_load_f16_as_f32(tmp16));
                    }
                }
            }
        } else {
            if (c->w_dtype == DT_F32) {
                for (int64_t k = s0; k < s1; ++k) {
                    rt_tbe_fwd_prefetch(c, idx64, idx32, row_base, k, pf_stop, row_bytes);
                    const float *src = wf32 + (row_base + rt_tbe_idx_at(idx64, idx32, k)) * D;
                    __m512 vw = _mm512_set1_ps(c->psw[k]);
                    for (int v = 0; v < full_vecs; ++v) {
                        acc[v] = _mm512_add_ps(acc[v], _mm512_mul_ps(_mm512_loadu_ps(src + v * 16), vw));
                    }
                    if (tail) {
                        acc[full_vecs] = rt_tbe_tail_acc_w(acc[full_vecs],
                            _mm512_maskz_loadu_ps(tmask, src + full_vecs * 16), vw, tmask);
                    }
                }
            } else if (c->w_dtype == DT_BF16) {
                for (int64_t k = s0; k < s1; ++k) {
                    rt_tbe_fwd_prefetch(c, idx64, idx32, row_base, k, pf_stop, row_bytes);
                    const uint16_t *src = w16 + (row_base + rt_tbe_idx_at(idx64, idx32, k)) * D;
                    __m512 vw = _mm512_set1_ps(c->psw[k]);
                    for (int v = 0; v < full_vecs; ++v) {
                        acc[v] = _mm512_add_ps(acc[v], _mm512_mul_ps(rt_avx512_load_bf16_as_f32(src + v * 16), vw));
                    }
                    if (tail) {
                        uint16_t tmp16[16] = {0};
                        memcpy(tmp16, src + full_vecs * 16, (size_t)tail * sizeof(uint16_t));
                        acc[full_vecs] = rt_tbe_tail_acc_w(acc[full_vecs],
                            rt_avx512_load_bf16_as_f32(tmp16), vw, tmask);
                    }
                }
            } else {
                for (int64_t k = s0; k < s1; ++k) {
                    rt_tbe_fwd_prefetch(c, idx64, idx32, row_base, k, pf_stop, row_bytes);
                    const uint16_t *src = w16 + (row_base + rt_tbe_idx_at(idx64, idx32, k)) * D;
                    __m512 vw = _mm512_set1_ps(c->psw[k]);
                    for (int v = 0; v < full_vecs; ++v) {
                        acc[v] = _mm512_add_ps(acc[v], _mm512_mul_ps(rt_avx512_load_f16_as_f32(src + v * 16), vw));
                    }
                    if (tail) {
                        uint16_t tmp16[16] = {0};
                        memcpy(tmp16, src + full_vecs * 16, (size_t)tail * sizeof(uint16_t));
                        acc[full_vecs] = rt_tbe_tail_acc_w(acc[full_vecs],
                            rt_avx512_load_f16_as_f32(tmp16), vw, tmask);
                    }
                }
            }
        }
        if (do_mean) {
            __m512 vi = _mm512_set1_ps(inv);
            for (int v = 0; v < full_vecs; ++v) _mm512_storeu_ps(dst + v * 16, _mm512_mul_ps(acc[v], vi));
            if (tail) _mm512_mask_storeu_ps(dst + full_vecs * 16, tmask, _mm512_mul_ps(acc[full_vecs], vi));
        } else {
            for (int v = 0; v < full_vecs; ++v) _mm512_storeu_ps(dst + v * 16, acc[v]);
            if (tail) _mm512_mask_storeu_ps(dst + full_vecs * 16, tmask, acc[full_vecs]);
        }
        return;
    }
#endif

    if (D > 0) memset(dst, 0, (size_t)D * sizeof(float));
    if (!c->psw) {
        if (c->w_dtype == DT_F32) {
            for (int64_t k = s0; k < s1; ++k) {
                rt_tbe_fwd_prefetch(c, idx64, idx32, row_base, k, pf_stop, row_bytes);
                const float *src = wf32 + (row_base + rt_tbe_idx_at(idx64, idx32, k)) * D;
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
        } else if (c->w_dtype == DT_BF16) {
            for (int64_t k = s0; k < s1; ++k) {
                rt_tbe_fwd_prefetch(c, idx64, idx32, row_base, k, pf_stop, row_bytes);
                const uint16_t *src = w16 + (row_base + rt_tbe_idx_at(idx64, idx32, k)) * D;
                int64_t d = 0;
#if defined(__AVX512F__)
                for (; d + 16 <= D; d += 16) {
                    __m512 acc = _mm512_loadu_ps(dst + d);
                    __m512 vr = rt_avx512_load_bf16_as_f32(src + d);
                    _mm512_storeu_ps(dst + d, _mm512_add_ps(acc, vr));
                }
#endif
                for (; d < D; ++d) dst[d] += rt_bf16_to_f32(src[d]);
            }
        } else {
            for (int64_t k = s0; k < s1; ++k) {
                rt_tbe_fwd_prefetch(c, idx64, idx32, row_base, k, pf_stop, row_bytes);
                const uint16_t *src = w16 + (row_base + rt_tbe_idx_at(idx64, idx32, k)) * D;
                int64_t d = 0;
#if defined(__AVX512F__)
                for (; d + 16 <= D; d += 16) {
                    __m512 acc = _mm512_loadu_ps(dst + d);
                    __m512 vr = rt_avx512_load_f16_as_f32(src + d);
                    _mm512_storeu_ps(dst + d, _mm512_add_ps(acc, vr));
                }
#endif
                for (; d < D; ++d) dst[d] += rt_f16_to_f32(src[d]);
            }
        }
    } else {
        if (c->w_dtype == DT_F32) {
            for (int64_t k = s0; k < s1; ++k) {
                rt_tbe_fwd_prefetch(c, idx64, idx32, row_base, k, pf_stop, row_bytes);
                const float *src = wf32 + (row_base + rt_tbe_idx_at(idx64, idx32, k)) * D;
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
        } else if (c->w_dtype == DT_BF16) {
            for (int64_t k = s0; k < s1; ++k) {
                rt_tbe_fwd_prefetch(c, idx64, idx32, row_base, k, pf_stop, row_bytes);
                const uint16_t *src = w16 + (row_base + rt_tbe_idx_at(idx64, idx32, k)) * D;
                float w = c->psw[k];
                int64_t d = 0;
#if defined(__AVX512F__)
                __m512 vw = _mm512_set1_ps(w);
                for (; d + 16 <= D; d += 16) {
                    __m512 acc = _mm512_loadu_ps(dst + d);
                    __m512 vr = rt_avx512_load_bf16_as_f32(src + d);
                    _mm512_storeu_ps(dst + d, _mm512_add_ps(acc, _mm512_mul_ps(vr, vw)));
                }
#endif
                for (; d < D; ++d) dst[d] += rt_bf16_to_f32(src[d]) * w;
            }
        } else {
            for (int64_t k = s0; k < s1; ++k) {
                rt_tbe_fwd_prefetch(c, idx64, idx32, row_base, k, pf_stop, row_bytes);
                const uint16_t *src = w16 + (row_base + rt_tbe_idx_at(idx64, idx32, k)) * D;
                float w = c->psw[k];
                int64_t d = 0;
#if defined(__AVX512F__)
                __m512 vw = _mm512_set1_ps(w);
                for (; d + 16 <= D; d += 16) {
                    __m512 acc = _mm512_loadu_ps(dst + d);
                    __m512 vr = rt_avx512_load_f16_as_f32(src + d);
                    _mm512_storeu_ps(dst + d, _mm512_add_ps(acc, _mm512_mul_ps(vr, vw)));
                }
#endif
                for (; d < D; ++d) dst[d] += rt_f16_to_f32(src[d]) * w;
            }
        }
    }

    if (do_mean) {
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

static void rt_tbe_fwd_worker(void *vctx, int tid, int nthreads) {
    const RtTbeFwdCtx *c = (const RtTbeFwdCtx *)vctx;
    int64_t B = c->B, T = c->T, D = c->D;
    const int64_t *idx64 = (c->indices->dtype == DT_I64) ? (const int64_t *)c->indices->host_ptr : NULL;
    const int32_t *idx32 = (c->indices->dtype == DT_I32) ? (const int32_t *)c->indices->host_ptr : NULL;
    int64_t rng[2] = {0, 0};

    if (B >= (int64_t)nthreads) {
        (void)w7_tbe_partition_range(B, tid, nthreads, (uint8_t *)rng, 16);
        for (int64_t t = 0; t < T; ++t) {
            int64_t row_base = rt_read_idx_elem(c->row_offs, t);
            int64_t tb_base = t * B;
            int64_t pf_end = c->pf_dist ? rt_read_idx_elem(c->bag_offs, tb_base + rng[1]) : 0;
            for (int64_t b = rng[0]; b < rng[1]; ++b) {
                int64_t tb_idx = tb_base + b;
                rt_tbe_fwd_one_bag(c, idx64, idx32, row_base,
                                   rt_read_idx_elem(c->bag_offs, tb_idx),
                                   rt_read_idx_elem(c->bag_offs, tb_idx + 1),
                                   pf_end, c->out + (b * T + t) * D);
            }
        }
        return;
    }

    (void)w7_tbe_partition_range(T * B, tid, nthreads, (uint8_t *)rng, 16);
    for (int64_t out_idx = rng[0]; out_idx < rng[1]; ++out_idx) {
        int64_t b = out_idx / T;
        int64_t t = out_idx % T;
        int64_t tb_idx = t * B + b;
        int64_t s1 = rt_read_idx_elem(c->bag_offs, tb_idx + 1);
        rt_tbe_fwd_one_bag(c, idx64, idx32, rt_read_idx_elem(c->row_offs, t),
                           rt_read_idx_elem(c->bag_offs, tb_idx), s1, s1,
                           c->out + out_idx * D);
    }
}

static void rt_tbe_fwd_worker_guarded(void *vctx, int tid, int nthreads) {
    RtTbeFwdCtx *c = (RtTbeFwdCtx *)vctx;
    RT_SIGBUS_TRY_BEGIN()
        rt_tbe_fwd_worker(vctx, tid, nthreads);
    RT_SIGBUS_CATCH()
        atomic_store_explicit(&c->sigbus_hit, true, memory_order_relaxed);
    RT_SIGBUS_TRY_END()
}

static bool rt_op_tbe_fwd(RtState *st, const RtSlot *weights, const RtSlot *row_offs,
                          const RtSlot *indices, const RtSlot *bag_offs, const RtSlot *psw,
                          int64_t B, int64_t T, int64_t D, int mode,
                          uint64_t *out_h, char *errcode, char *errbuf, size_t errsz) {
    W7TbeFwdPlan pl = {0};
    int64_t pre = w7_tbe_plan_fwd(st->is_cuda ? 1 : 0, weights ? 1 : 0,
                                  (weights && weights->is_cuda) ? 1 : 0,
                                  weights ? (int64_t)weights->dtype : -1,
                                  weights ? weights->numel : 0, B, T, D, mode, 0, 0,
                                  (uint8_t *)&pl, (int64_t)sizeof(pl));
    if (pre == 1) return TBE_ERR("ERR_INVALID_ARG", "CPU TBE_FWD not supported on CUDA backend");
    if (pre == 2) return TBE_ERR("ERR_INVALID_ARG", "invalid TBE_FWD args");
    int64_t total_rows = 0, active_nnz = 0;
    if (!rt_tbe_validate_csr(row_offs, indices, bag_offs, psw, B, T,
                             &total_rows, &active_nnz, errcode, errbuf, errsz)) {
        return false;
    }
    if (w7_tbe_plan_fwd(0, 1, 0, (int64_t)weights->dtype, weights->numel, B, T, D, mode,
                        total_rows, active_nnz, (uint8_t *)&pl, (int64_t)sizeof(pl)) != 0) {
        return TBE_ERR("ERR_RANGE", "TBE_FWD weights/output shape overflow or underflow");
    }

    bool need_zero = (pl.out_numel == 0 || active_nnz == 0);
    int slot = rt_alloc_slot_ex(st, DT_F32, pl.out_numel, need_zero, out_h, errbuf, errsz);
    if (slot < 0) return rt_op_err(errcode, NULL, 0, "ERR_OOM", "");
    if (need_zero) return true;

    RtTbeFwdCtx ctx = {
        weights->host_ptr, weights->dtype, row_offs, indices, bag_offs,
        psw ? (const float *)psw->host_ptr : NULL, (float *)st->slots[slot].host_ptr,
        B, T, D, mode, rt_tbe_prefetch_distance(weights->nbytes), false
    };
    atomic_init(&ctx.sigbus_hit, false);

    bool has_mmap = weights->is_mmap || row_offs->is_mmap || indices->is_mmap ||
                    bag_offs->is_mmap || (psw && psw->is_mmap);
    if (has_mmap && !rt_sigbus_init()) {
        rt_free_slot_idx(st, slot);
        if (out_h) *out_h = 0;
        return TBE_ERR("ERR_IO", "TBE_FWD failed to install SIGBUS guard");
    }

    int nt = rt_tbe_choose_threads(st, pl.work_elems, pl.tb, 8192, 4);
    rt_pool_run(&st->pool, nt, has_mmap ? rt_tbe_fwd_worker_guarded : rt_tbe_fwd_worker, &ctx);
    if (has_mmap && atomic_load_explicit(&ctx.sigbus_hit, memory_order_relaxed)) {
        rt_free_slot_idx(st, slot);
        if (out_h) *out_h = 0;
        return TBE_ERR("ERR_IO",
                         "TBE_FWD mmap I/O error (SIGBUS: backing file truncated or unreadable)");
    }
    return true;
}

/* -------------------------------------------------------------------------
 * 2. Sparse Active-Row-Only TBE Backward + RowWiseAdagrad (TBE_BWD_ADAGRAD)
 *    Bit-identical across thread counts and AVX-512F vs scalar, supporting
 *    f32/bf16/f16 weights, RNE or Philox SR, prefetch, and grow-only arena.
 * ------------------------------------------------------------------------- */

/* Initializes a fresh active_grads row directly to 0.0f + gsrc * scale (eliminating memset + zero-load
 * while canonicalizing -0.0f to +0.0f so output bits stay identical to memset(0) + accum). */
static inline void rt_tbe_init_grad(float *gdst, const float *gsrc, int64_t D, float scale) {
#if defined(__clang__)
#pragma STDC FP_CONTRACT OFF
#endif
    int64_t d = 0;
    if (scale == 1.0f) {
#if defined(__AVX512F__)
        __m512 vzero = _mm512_setzero_ps();
        for (; d + 16 <= D; d += 16) {
            _mm512_storeu_ps(gdst + d, _mm512_add_ps(vzero, _mm512_loadu_ps(gsrc + d)));
        }
#endif
        for (; d < D; ++d) gdst[d] = 0.0f + gsrc[d];
    } else {
#if defined(__AVX512F__)
        __m512 vzero = _mm512_setzero_ps();
        __m512 vsc = _mm512_set1_ps(scale);
        for (; d + 16 <= D; d += 16) {
            _mm512_storeu_ps(gdst + d, _mm512_add_ps(vzero, _mm512_mul_ps(_mm512_loadu_ps(gsrc + d), vsc)));
        }
#endif
        for (; d < D; ++d) gdst[d] = 0.0f + gsrc[d] * scale;
    }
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

#if defined(__AVX512F__)
static inline void rt_tbe_load64_avx512(const void *w_base, RtDtype w_dtype, int64_t row,
                                        __m512 *w0, __m512 *w1, __m512 *w2, __m512 *w3) {
    if (w_dtype == DT_F32) {
        const float *wr = (const float *)w_base + row * 64;
        *w0 = _mm512_loadu_ps(wr);
        *w1 = _mm512_loadu_ps(wr + 16);
        *w2 = _mm512_loadu_ps(wr + 32);
        *w3 = _mm512_loadu_ps(wr + 48);
    } else if (w_dtype == DT_BF16) {
        const uint16_t *w16 = (const uint16_t *)w_base + row * 64;
        *w0 = rt_avx512_load_bf16_as_f32(w16);
        *w1 = rt_avx512_load_bf16_as_f32(w16 + 16);
        *w2 = rt_avx512_load_bf16_as_f32(w16 + 32);
        *w3 = rt_avx512_load_bf16_as_f32(w16 + 48);
    } else {
        const uint16_t *w16 = (const uint16_t *)w_base + row * 64;
        *w0 = rt_avx512_load_f16_as_f32(w16);
        *w1 = rt_avx512_load_f16_as_f32(w16 + 16);
        *w2 = rt_avx512_load_f16_as_f32(w16 + 32);
        *w3 = rt_avx512_load_f16_as_f32(w16 + 48);
    }
}
#endif

static inline void rt_tbe_load_w16_f32(float *wr, const uint16_t *w16_row, RtDtype w_dtype, int64_t D) {
    int64_t dl = 0;
    if (w_dtype == DT_BF16) {
#if defined(__AVX512F__)
        for (; dl + 16 <= D; dl += 16) {
            _mm512_storeu_ps(wr + dl, rt_avx512_load_bf16_as_f32(w16_row + dl));
        }
#endif
        for (; dl < D; ++dl) wr[dl] = rt_bf16_to_f32(w16_row[dl]);
    } else {
#if defined(__AVX512F__)
        for (; dl + 16 <= D; dl += 16) {
            _mm512_storeu_ps(wr + dl, rt_avx512_load_f16_as_f32(w16_row + dl));
        }
#endif
        for (; dl < D; ++dl) wr[dl] = rt_f16_to_f32(w16_row[dl]);
    }
}

/* Applies one RowWiseAdagrad row update for f32, bf16, or f16 weights with
 * identical 16-lane reduction order and non-FMA arithmetic across AVX-512F
 * and scalar builds, plus optional Philox-4x32-10 stochastic rounding. */
static inline void rt_tbe_adagrad_update_row_ex(void *w_base, RtDtype w_dtype, int64_t row,
                                                float *acc_slot, const float *gr,
                                                float *wf32_heap, int64_t D,
                                                float lrf, float epsf, float wdf, float inv_d,
                                                int sr_mode, uint32_t sr_k0, uint32_t sr_k1) {
#if defined(__clang__)
#pragma STDC FP_CONTRACT OFF
#endif
#if defined(__AVX512F__)
    /* Single-pass ZMM-resident fast path for D == 64: keeps gr and weights in registers
     * (zero wf32_stack bounce) and runs 4-way interleaved 64-lane Philox SR when sr_mode == 1. */
    if (D == 64) {
        __m512 g0 = _mm512_loadu_ps(gr);
        __m512 g1 = _mm512_loadu_ps(gr + 16);
        __m512 g2 = _mm512_loadu_ps(gr + 32);
        __m512 g3 = _mm512_loadu_ps(gr + 48);
        __m512 w0, w1, w2, w3;
        __m512 ge0, ge1, ge2, ge3;
        bool loaded_w = false;
        if (wdf == 0.0f) {
            ge0 = g0;
            ge1 = g1;
            ge2 = g2;
            ge3 = g3;
        } else {
            rt_tbe_load64_avx512(w_base, w_dtype, row, &w0, &w1, &w2, &w3);
            loaded_w = true;
            __m512 vwd = _mm512_set1_ps(wdf);
            ge0 = _mm512_add_ps(g0, _mm512_mul_ps(vwd, w0));
            ge1 = _mm512_add_ps(g1, _mm512_mul_ps(vwd, w1));
            ge2 = _mm512_add_ps(g2, _mm512_mul_ps(vwd, w2));
            ge3 = _mm512_add_ps(g3, _mm512_mul_ps(vwd, w3));
        }
        __m512 vacc = _mm512_add_ps(_mm512_setzero_ps(), _mm512_mul_ps(ge0, ge0));
        vacc = _mm512_add_ps(vacc, _mm512_mul_ps(ge1, ge1));
        vacc = _mm512_add_ps(vacc, _mm512_mul_ps(ge2, ge2));
        vacc = _mm512_add_ps(vacc, _mm512_mul_ps(ge3, ge3));
        float lanes[16];
        _mm512_storeu_ps(lanes, vacc);
        float sum_sq = 0.0f;
        for (int k = 0; k < 16; ++k) sum_sq += lanes[k];
        float new_acc = (sum_sq == 0.0f) ? *acc_slot : (*acc_slot + sum_sq * inv_d);
        /* Decide whether this row updates at all BEFORE touching sqrtf and lrf / denom: a row that
         * does not update needs neither, and computing them anyway raised FE_INVALID on a negative
         * stored accumulator (sqrtf) and FE_DIVBYZERO / FE_OVERFLOW on a zero or subnormal denom,
         * killing an FP-trapping daemon with SIGFPE on a row it then leaves untouched. */
        bool do_update = (sum_sq != 0.0f || wdf != 0.0f);
        if (!do_update) {
            __m512 vz = _mm512_setzero_ps();
            __mmask16 nz = (unsigned)_mm512_cmp_ps_mask(g0, vz, _CMP_NEQ_UQ) |
                           (unsigned)_mm512_cmp_ps_mask(g1, vz, _CMP_NEQ_UQ) |
                           (unsigned)_mm512_cmp_ps_mask(g2, vz, _CMP_NEQ_UQ) |
                           (unsigned)_mm512_cmp_ps_mask(g3, vz, _CMP_NEQ_UQ);
            do_update = (nz != 0);
        }
        if (!do_update) {
            *acc_slot = new_acc;
            return;
        }
        float denom = sqrtf(new_acc) + epsf;
        float step = lrf / denom;
        if (isfinite(step) && (step != 0.0f || lrf == 0.0f)) {
            *acc_slot = new_acc;
            if (!loaded_w) rt_tbe_load64_avx512(w_base, w_dtype, row, &w0, &w1, &w2, &w3);
            __m512 vstep = _mm512_set1_ps(step);
            w0 = _mm512_sub_ps(w0, _mm512_mul_ps(ge0, vstep));
            w1 = _mm512_sub_ps(w1, _mm512_mul_ps(ge1, vstep));
            w2 = _mm512_sub_ps(w2, _mm512_mul_ps(ge2, vstep));
            w3 = _mm512_sub_ps(w3, _mm512_mul_ps(ge3, vstep));
            if (w_dtype == DT_F32) {
                float *wr = (float *)w_base + row * 64;
                _mm512_storeu_ps(wr, w0);
                _mm512_storeu_ps(wr + 16, w1);
                _mm512_storeu_ps(wr + 32, w2);
                _mm512_storeu_ps(wr + 48, w3);
            } else if (w_dtype == DT_BF16) {
                uint16_t *w16 = (uint16_t *)w_base + row * 64;
                if (sr_mode == 0) {
                    _mm256_storeu_si256((__m256i *)(void *)(w16), rt_avx512_f32_to_bf16_rne(w0));
                    _mm256_storeu_si256((__m256i *)(void *)(w16 + 16), rt_avx512_f32_to_bf16_rne(w1));
                    _mm256_storeu_si256((__m256i *)(void *)(w16 + 32), rt_avx512_f32_to_bf16_rne(w2));
                    _mm256_storeu_si256((__m256i *)(void *)(w16 + 48), rt_avx512_f32_to_bf16_rne(w3));
                } else {
                    __m512i rnd[4];
                    rt_tbe_philox4x32_10_x16_avx512(0u, (uint32_t)((uint64_t)row & 0xFFFFFFFFu),
                                                    (uint32_t)((uint64_t)row >> 32), UINT32_C(0x53524246),
                                                    sr_k0, sr_k1, rnd);
                    _mm256_storeu_si256((__m256i *)(void *)(w16), rt_avx512_f32_to_bf16_sr(w0, rnd[0]));
                    _mm256_storeu_si256((__m256i *)(void *)(w16 + 16), rt_avx512_f32_to_bf16_sr(w1, rnd[1]));
                    _mm256_storeu_si256((__m256i *)(void *)(w16 + 32), rt_avx512_f32_to_bf16_sr(w2, rnd[2]));
                    _mm256_storeu_si256((__m256i *)(void *)(w16 + 48), rt_avx512_f32_to_bf16_sr(w3, rnd[3]));
                }
            } else {
                uint16_t *w16 = (uint16_t *)w_base + row * 64;
                if (sr_mode == 0) {
                    _mm256_storeu_si256((__m256i *)(void *)(w16), _mm512_cvtps_ph(w0, _MM_FROUND_TO_NEAREST_INT | _MM_FROUND_NO_EXC));
                    _mm256_storeu_si256((__m256i *)(void *)(w16 + 16), _mm512_cvtps_ph(w1, _MM_FROUND_TO_NEAREST_INT | _MM_FROUND_NO_EXC));
                    _mm256_storeu_si256((__m256i *)(void *)(w16 + 32), _mm512_cvtps_ph(w2, _MM_FROUND_TO_NEAREST_INT | _MM_FROUND_NO_EXC));
                    _mm256_storeu_si256((__m256i *)(void *)(w16 + 48), _mm512_cvtps_ph(w3, _MM_FROUND_TO_NEAREST_INT | _MM_FROUND_NO_EXC));
                } else {
                    __m512i rnd[4];
                    rt_tbe_philox4x32_10_x16_avx512(0u, (uint32_t)((uint64_t)row & 0xFFFFFFFFu),
                                                    (uint32_t)((uint64_t)row >> 32), UINT32_C(0x53524631),
                                                    sr_k0, sr_k1, rnd);
                    _mm256_storeu_si256((__m256i *)(void *)(w16), rt_avx512_f32_to_f16_sr(w0, rnd[0]));
                    _mm256_storeu_si256((__m256i *)(void *)(w16 + 16), rt_avx512_f32_to_f16_sr(w1, rnd[1]));
                    _mm256_storeu_si256((__m256i *)(void *)(w16 + 32), rt_avx512_f32_to_f16_sr(w2, rnd[2]));
                    _mm256_storeu_si256((__m256i *)(void *)(w16 + 48), rt_avx512_f32_to_f16_sr(w3, rnd[3]));
                }
            }
            return;
        }
    }
#endif
    float wf32_stack[256];
    float *wr = NULL;
    uint16_t *w16_row = NULL;
    bool loaded_w16 = false;

    if (w_dtype == DT_F32) {
        wr = (float *)w_base + row * D;
    } else {
        w16_row = (uint16_t *)w_base + row * D;
        wr = (D <= 256) ? wf32_stack : wf32_heap;
        if (wdf != 0.0f) {
            rt_tbe_load_w16_f32(wr, w16_row, w_dtype, D);
            loaded_w16 = true;
        }
    }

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

    /* A row whose non-zero gradients are all so tiny that their squares
     * underflow to zero still updates, as in rt_op_rowwise_adagrad_param; only
     * all-zero rows with wd == 0 are skipped. The scan runs only on that cold
     * sum_sq == 0 path. */
    bool do_update = (sum_sq != 0.0f || wdf != 0.0f);
    if (!do_update) {
        for (int64_t k = 0; k < D; ++k) {
            if (gr[k] != 0.0f) {
                do_update = true;
                break;
            }
        }
    }

    if (do_update) {
        if (w_dtype != DT_F32 && !loaded_w16) rt_tbe_load_w16_f32(wr, w16_row, w_dtype, D);

        float denom = sqrtf(new_acc) + epsf;
        float step = lrf / denom;
        d = 0;
        if (!isfinite(step) || (step == 0.0f && lrf != 0.0f)) {
            /* lr / denom overflowed (tiny or subnormal eps with a zero or tiny
             * accumulator, or a huge lr) or underflowed: g * step would turn a
             * finite row into -inf/NaN or freeze it. Use the same scalar
             * lr * (g_eff / denom) fallback as rt_op_rowwise_adagrad_param, so
             * every ISA build stays bit-identical to that reference. */
            for (; d < D; ++d) {
                float ge = (wdf == 0.0f) ? gr[d] : (gr[d] + wdf * wr[d]);
                wr[d] -= lrf * (ge / denom);
            }
        } else if (wdf == 0.0f) {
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

        if (w_dtype == DT_BF16 || w_dtype == DT_F16) {
            int is_f16 = (w_dtype == DT_F16);
            if (sr_mode == 0) {
                d = 0;
#if defined(__AVX512F__)
                for (; d + 16 <= D; d += 16) {
                    __m512 vw = _mm512_loadu_ps(wr + d);
                    __m256i v16 = is_f16 ? _mm512_cvtps_ph(vw, _MM_FROUND_TO_NEAREST_INT | _MM_FROUND_NO_EXC)
                                         : rt_avx512_f32_to_bf16_rne(vw);
                    _mm256_storeu_si256((__m256i *)(void *)(w16_row + d), v16);
                }
#endif
                for (; d < D; ++d) w16_row[d] = is_f16 ? rt_f32_to_f16(wr[d]) : rt_f32_to_bf16(wr[d]);
            } else {
                int64_t col = 0;
#if defined(__AVX512F__)
                uint32_t rlo = (uint32_t)((uint64_t)row & 0xFFFFFFFFu);
                uint32_t rhi = (uint32_t)((uint64_t)row >> 32);
                uint32_t tag = is_f16 ? UINT32_C(0x53524631) : UINT32_C(0x53524246);
                for (; col + 16 <= D; col += 16) {
                    __m512i vrnd = rt_tbe_philox4x32_10_x4_avx512((uint32_t)(col >> 2), rlo, rhi, tag, sr_k0, sr_k1);
                    __m512 vw = _mm512_loadu_ps(wr + col);
                    __m256i v16 = is_f16 ? rt_avx512_f32_to_f16_sr(vw, vrnd) : rt_avx512_f32_to_bf16_sr(vw, vrnd);
                    _mm256_storeu_si256((__m256i *)(void *)(w16_row + col), v16);
                }
#endif
                if (col < D) {
                    (void)w7_tbe_sr_pack_row16((const uint8_t *)wr, D * 4, (uint8_t *)w16_row, D * 2,
                                               row, col, D, is_f16, (int64_t)sr_k0, (int64_t)sr_k1);
                    RT_W7_TBE_UNPOISON(w16_row + col, (D - col) * 2);
                }
            }
        }
    }
}

static inline uint64_t rt_tbe_hash_row(int64_t row) {
    uint64_t x = (uint64_t)row;
    x ^= x >> 33;
    x *= UINT64_C(0xff51afd7ed558ccd);
    x ^= x >> 33;
    x *= UINT64_C(0xc4ceb9fe1a85ec53);
    x ^= x >> 33;
    return x;
}

/* Fused dedup + gradient accumulation for table t in exact bag order (inline hot loop). */
static inline int64_t rt_tbe_bwd_dedup_table_bags(const RtSlot *row_offs, const RtSlot *indices,
                                                  const RtSlot *bag_offs, const float *dout_p,
                                                  const float *psw_p, RtTbeThreadArena *sc, size_t ht_cap,
                                                  int64_t t, int64_t B, int64_t T, int64_t D, int mode,
                                                  int64_t n_act, bool filter_rows, int nt, int shift, int tid) {
    const int64_t row_base = rt_read_idx_elem(row_offs, t);
    const size_t ht_mask = ht_cap - 1u;
    int64_t *ht_keys = sc->ht_keys;
    int64_t *ht_vals = sc->ht_vals;
    int64_t *active_rows = sc->active_rows;
    float *active_grads = sc->active_grads;
    const size_t act_cap = sc->active_rows_cap;
    const bool idx_i64 = (indices->dtype == DT_I64);
    const int64_t *idx64 = idx_i64 ? (const int64_t *)indices->host_ptr : NULL;
    const int32_t *idx32 = idx_i64 ? NULL : (const int32_t *)indices->host_ptr;
    const bool pow2 = filter_rows && ((nt & (nt - 1)) == 0);
    const uint64_t nt_mask = (uint64_t)(nt - 1);
    const uint64_t utid = (uint64_t)tid;
    for (int64_t b = 0; b < B; ++b) {
        int64_t tb_idx = t * B + b;
        int64_t s0 = rt_read_idx_elem(bag_offs, tb_idx);
        int64_t s1 = rt_read_idx_elem(bag_offs, tb_idx + 1);
        if (s0 >= s1) continue;
        const float *gsrc = dout_p + (b * T + t) * D;
        float inv_cnt = (mode == 1) ? (1.0f / (float)(s1 - s0)) : 1.0f;
        for (int64_t k = s0; k < s1; ++k) {
            int64_t grow = row_base + (idx_i64 ? idx64[k] : (int64_t)idx32[k]);
            if (filter_rows) {
                uint64_t blk = (uint64_t)grow >> (unsigned)shift;
                uint64_t own = pow2 ? (blk & nt_mask) : (blk % (uint64_t)nt);
                if (own != utid) continue;
            }
            size_t h = (size_t)rt_tbe_hash_row(grow) & ht_mask;
            int64_t slot_id = -1;
            bool is_new = false;
            for (size_t probes = 0; probes < ht_cap; ++probes) {
                int64_t key = ht_keys[h];
                if (key == grow) {
                    slot_id = ht_vals[h];
                    break;
                }
                if (key == -1) {
                    if ((size_t)n_act >= act_cap) return -2;
                    slot_id = n_act++;
                    ht_keys[h] = grow;
                    ht_vals[h] = slot_id;
                    active_rows[slot_id] = grow;
                    is_new = true;
                    break;
                }
                h = (h + 1u) & ht_mask;
            }
            if (slot_id < 0) return -2;
            float scale = psw_p ? (psw_p[k] * inv_cnt) : inv_cnt;
            if (is_new) rt_tbe_init_grad(active_grads + slot_id * D, gsrc, D, scale);
            else rt_tbe_accum_grad(active_grads + slot_id * D, gsrc, D, scale);
        }
    }
    return n_act;
}

/* Pass 3: Sparse RowWiseAdagrad update on n_act active rows with software prefetching. */
static void rt_tbe_bwd_apply_updates(void *w_out, RtDtype w_dtype, float *acc_out,
                                     const int64_t *active_rows, const float *active_grads,
                                     float *wf32, int64_t n_act, int64_t D,
                                     float lrf, float epsf, float wdf, float inv_d,
                                     int sr_mode, uint32_t sr_k0, uint32_t sr_k1, int pf) {
    const int64_t w_row_bytes = D * (int64_t)((w_dtype == DT_F32) ? 4u : 2u);
    uint8_t *w_bytes = (uint8_t *)w_out;
    if (pf > 0) {
        int64_t pf_lim = (pf < n_act) ? pf : n_act;
        for (int64_t up = 0; up < pf_lim; ++up) {
            int64_t pf_row = active_rows[up];
            rt_tbe_prefetch_row(w_bytes + pf_row * w_row_bytes, w_row_bytes);
            rt_tbe_prefetch_t0(acc_out + pf_row);
        }
    }
    for (int64_t u = 0; u < n_act; ++u) {
        if (pf > 0 && u + pf < n_act) {
            int64_t pf_row = active_rows[u + pf];
            rt_tbe_prefetch_row(w_bytes + pf_row * w_row_bytes, w_row_bytes);
            rt_tbe_prefetch_t0(acc_out + pf_row);
        }
        int64_t row = active_rows[u];
        rt_tbe_adagrad_update_row_ex(w_out, w_dtype, row, &acc_out[row],
                                     active_grads + u * D, wf32, D,
                                     lrf, epsf, wdf, inv_d, sr_mode, sr_k0, sr_k1);
    }
}

typedef struct {
    const RtSlot *row_offs;
    const RtSlot *indices;
    const RtSlot *bag_offs;
    const float *dout_p;
    const float *psw_p;
    void *w_out;
    RtDtype w_dtype;
    float *acc_out;
    const int64_t *thr_tables;
    int64_t thr_tbl_off[RT_POOL_MAX_THREADS + 1];
    RtTbeThreadArena *thr_arenas;
    size_t thr_ht_cap[RT_POOL_MAX_THREADS];
    int64_t thr_nnz[RT_POOL_MAX_THREADS];
    int64_t thr_active[RT_POOL_MAX_THREADS];
    int64_t B, T, D;
    float lrf, epsf, wdf, inv_d;
    int mode, sr_mode, pf_dist, shift, nt;
    uint32_t sr_k0, sr_k1;
    _Atomic bool sigbus_hit;
    _Atomic bool dedup_err;
} RtTbeBwdCtx;

/* Processes each thread's strictly disjoint table set through fused dedup+grad
 * accumulation and sparse RowWiseAdagrad with zero shared writes. */
static void rt_tbe_bwd_table_worker(void *vctx, int tid, int nthreads) {
    (void)nthreads;
    RtTbeBwdCtx *c = (RtTbeBwdCtx *)vctx;
    RtTbeThreadArena *sc = &c->thr_arenas[tid];
    int64_t local_total = 0;
    for (int64_t ti = c->thr_tbl_off[tid]; ti < c->thr_tbl_off[tid + 1]; ++ti) {
        int64_t t = c->thr_tables[ti];
        int64_t local_v = rt_read_idx_elem(c->row_offs, t + 1) - rt_read_idx_elem(c->row_offs, t);
        int64_t nnz_t = rt_read_idx_elem(c->bag_offs, (t + 1) * c->B) - rt_read_idx_elem(c->bag_offs, t * c->B);
        if (nnz_t <= 0) continue;
        int64_t cap_t = (nnz_t < local_v) ? nnz_t : local_v;
        size_t ht_cap = 16, min_cap = (size_t)cap_t * 2u;
        while (ht_cap < min_cap) ht_cap <<= 1;
        (void)w7_tbe_ht_clear((uint8_t *)sc->ht_keys, (int64_t)(ht_cap * sizeof(int64_t)), (int64_t)ht_cap);
        RT_W7_TBE_UNPOISON(sc->ht_keys, ht_cap * sizeof(int64_t));
        int64_t n_act = rt_tbe_bwd_dedup_table_bags(c->row_offs, c->indices, c->bag_offs, c->dout_p,
                                                    c->psw_p, sc, ht_cap, t, c->B, c->T, c->D,
                                                    c->mode, 0, false, 1, 0, 0);
        if (n_act < 0) {
            atomic_store_explicit(&c->dedup_err, true, memory_order_relaxed);
            c->thr_active[tid] = 0;
            return;
        }
        rt_tbe_bwd_apply_updates(c->w_out, c->w_dtype, c->acc_out, sc->active_rows, sc->active_grads,
                                 sc->wf32, n_act, c->D, c->lrf, c->epsf, c->wdf, c->inv_d,
                                 c->sr_mode, c->sr_k0, c->sr_k1, c->pf_dist);
        local_total += n_act;
    }
    c->thr_active[tid] = local_total;
}

static void rt_tbe_bwd_table_worker_guarded(void *vctx, int tid, int nthreads) {
    RtTbeBwdCtx *c = (RtTbeBwdCtx *)vctx;
    RT_SIGBUS_TRY_BEGIN()
        rt_tbe_bwd_table_worker(vctx, tid, nthreads);
    RT_SIGBUS_CATCH()
        atomic_store_explicit(&c->sigbus_hit, true, memory_order_relaxed);
    RT_SIGBUS_TRY_END()
}

/* Counts how many active indices belong to each thread's disjoint cyclic row blocks. */
static void rt_tbe_bwd_row_count_worker(void *vctx, int tid, int nthreads) {
    (void)nthreads;
    RtTbeBwdCtx *c = (RtTbeBwdCtx *)vctx;
    const int nt = c->nt, shift = c->shift;
    const bool pow2 = (nt & (nt - 1)) == 0;
    const uint64_t nt_mask = (uint64_t)(nt - 1);
    const uint64_t utid = (uint64_t)tid;
    const int64_t B = c->B, T = c->T;
    const bool idx_i64 = (c->indices->dtype == DT_I64);
    const int64_t *idx64 = idx_i64 ? (const int64_t *)c->indices->host_ptr : NULL;
    const int32_t *idx32 = idx_i64 ? NULL : (const int32_t *)c->indices->host_ptr;
    int64_t count = 0;
    for (int64_t t = 0; t < T; ++t) {
        int64_t row_base = rt_read_idx_elem(c->row_offs, t);
        int64_t ss = rt_read_idx_elem(c->bag_offs, t * B);
        int64_t se = rt_read_idx_elem(c->bag_offs, (t + 1) * B);
        if (idx_i64) {
            if (pow2) {
                for (int64_t k = ss; k < se; ++k) {
                    count += ((((uint64_t)(row_base + idx64[k]) >> (unsigned)shift) & nt_mask) == utid);
                }
            } else {
                for (int64_t k = ss; k < se; ++k) {
                    count += ((((uint64_t)(row_base + idx64[k]) >> (unsigned)shift) % (uint64_t)nt) == utid);
                }
            }
        } else {
            if (pow2) {
                for (int64_t k = ss; k < se; ++k) {
                    count += ((((uint64_t)(row_base + (int64_t)idx32[k]) >> (unsigned)shift) & nt_mask) == utid);
                }
            } else {
                for (int64_t k = ss; k < se; ++k) {
                    count += ((((uint64_t)(row_base + (int64_t)idx32[k]) >> (unsigned)shift) % (uint64_t)nt) == utid);
                }
            }
        }
    }
    c->thr_nnz[tid] = count;
}

/* Processes each thread's disjoint cyclic row blocks through fused dedup+grad
 * accumulation and sparse RowWiseAdagrad with zero shared writes. */
static void rt_tbe_bwd_row_worker(void *vctx, int tid, int nthreads) {
    (void)nthreads;
    RtTbeBwdCtx *c = (RtTbeBwdCtx *)vctx;
    if (c->thr_nnz[tid] <= 0) {
        c->thr_active[tid] = 0;
        return;
    }
    RtTbeThreadArena *sc = &c->thr_arenas[tid];
    size_t ht_cap = c->thr_ht_cap[tid];
    (void)w7_tbe_ht_clear((uint8_t *)sc->ht_keys, (int64_t)(ht_cap * sizeof(int64_t)), (int64_t)ht_cap);
    RT_W7_TBE_UNPOISON(sc->ht_keys, ht_cap * sizeof(int64_t));
    int64_t n_act = 0;
    for (int64_t t = 0; t < c->T; ++t) {
        n_act = rt_tbe_bwd_dedup_table_bags(c->row_offs, c->indices, c->bag_offs, c->dout_p,
                                            c->psw_p, sc, ht_cap, t, c->B, c->T, c->D,
                                            c->mode, n_act, true, c->nt, c->shift, tid);
        if (n_act < 0) {
            atomic_store_explicit(&c->dedup_err, true, memory_order_relaxed);
            c->thr_active[tid] = 0;
            return;
        }
    }
    if (n_act > 0) {
        rt_tbe_bwd_apply_updates(c->w_out, c->w_dtype, c->acc_out, sc->active_rows, sc->active_grads,
                                 sc->wf32, n_act, c->D, c->lrf, c->epsf, c->wdf, c->inv_d,
                                 c->sr_mode, c->sr_k0, c->sr_k1, c->pf_dist);
    }
    c->thr_active[tid] = n_act;
}

static void rt_tbe_bwd_row_count_worker_guarded(void *vctx, int tid, int nthreads) {
    RtTbeBwdCtx *c = (RtTbeBwdCtx *)vctx;
    RT_SIGBUS_TRY_BEGIN()
        rt_tbe_bwd_row_count_worker(vctx, tid, nthreads);
    RT_SIGBUS_CATCH()
        atomic_store_explicit(&c->sigbus_hit, true, memory_order_relaxed);
    RT_SIGBUS_TRY_END()
}

static void rt_tbe_bwd_row_worker_guarded(void *vctx, int tid, int nthreads) {
    RtTbeBwdCtx *c = (RtTbeBwdCtx *)vctx;
    RT_SIGBUS_TRY_BEGIN()
        rt_tbe_bwd_row_worker(vctx, tid, nthreads);
    RT_SIGBUS_CATCH()
        atomic_store_explicit(&c->sigbus_hit, true, memory_order_relaxed);
    RT_SIGBUS_TRY_END()
}

static void rt_tbe_bwd_seq_accum_run(RtTbeBwdCtx *c) {
    RtTbeThreadArena *sc = &c->thr_arenas[0];
    int64_t n_act = 0;
    for (int64_t t = 0; t < c->T; ++t) {
        n_act = rt_tbe_bwd_dedup_table_bags(c->row_offs, c->indices, c->bag_offs, c->dout_p,
                                            c->psw_p, sc, c->thr_ht_cap[0], t, c->B, c->T, c->D,
                                            c->mode, n_act, false, 1, 0, 0);
        if (n_act < 0) {
            atomic_store_explicit(&c->dedup_err, true, memory_order_relaxed);
            c->thr_active[0] = 0;
            return;
        }
    }
    c->thr_active[0] = n_act;
}

static bool rt_tbe_bwd_seq_accum_guarded(RtTbeBwdCtx *c) {
    volatile bool ok = false;
    RT_SIGBUS_TRY_BEGIN()
        rt_tbe_bwd_seq_accum_run(c);
        ok = true;
    RT_SIGBUS_CATCH()
        ok = false;
    RT_SIGBUS_TRY_END()
    return ok;
}

static bool rt_tbe_bwd_seq_update_guarded(const RtTbeBwdCtx *c, int64_t n_act) {
    volatile bool ok = false;
    RT_SIGBUS_TRY_BEGIN()
        rt_tbe_bwd_apply_updates(c->w_out, c->w_dtype, c->acc_out, c->thr_arenas[0].active_rows,
                                 c->thr_arenas[0].active_grads, c->thr_arenas[0].wf32, n_act,
                                 c->D, c->lrf, c->epsf, c->wdf, c->inv_d,
                                 c->sr_mode, c->sr_k0, c->sr_k1, c->pf_dist);
        ok = true;
    RT_SIGBUS_CATCH()
        ok = false;
    RT_SIGBUS_TRY_END()
    return ok;
}

static inline bool rt_tbe_copy_slot_guarded(void *dst, const RtSlot *src) {
    if (src->nbytes == 0) return true;
    if (src->is_mmap) return rt_memcpy_sigbus_guarded(dst, src->host_ptr, src->nbytes);
    memcpy(dst, src->host_ptr, src->nbytes);
    return true;
}

static bool rt_tbe_bwd_prepare_outputs(RtState *st, RtSlot *weights, RtSlot *row_acc,
                                       bool in_place, uint64_t *out_w_h, uint64_t *out_acc_h,
                                       void **out_w_ptr, float **out_acc_ptr,
                                       char *errcode, char *errbuf, size_t errsz) {
    if (in_place) {
        *out_w_ptr = weights->host_ptr;
        *out_acc_ptr = (float *)row_acc->host_ptr;
        return true;
    }
    int ws = rt_alloc_slot_ex(st, weights->dtype, weights->numel, false, out_w_h, errbuf, errsz);
    if (ws < 0) return rt_op_err(errcode, NULL, 0, "ERR_OOM", "");
    int as = rt_alloc_slot_ex(st, DT_F32, row_acc->numel, false, out_acc_h, errbuf, errsz);
    if (as < 0) {
        rt_free_slot_idx(st, ws);
        *out_w_h = 0;
        return rt_op_err(errcode, NULL, 0, "ERR_OOM", "");
    }
    if (!rt_tbe_copy_slot_guarded(st->slots[ws].host_ptr, weights) ||
        !rt_tbe_copy_slot_guarded(st->slots[as].host_ptr, row_acc)) {
        rt_free_slot_idx(st, as);
        rt_free_slot_idx(st, ws);
        *out_w_h = 0;
        *out_acc_h = 0;
        return TBE_ERR("ERR_IO", "TBE_BWD_ADAGRAD mmap I/O error (SIGBUS: backing file truncated)");
    }
    *out_w_ptr = st->slots[ws].host_ptr;
    *out_acc_ptr = (float *)st->slots[as].host_ptr;
    return true;
}

static void rt_tbe_bwd_cleanup_outputs(RtState *st, bool in_place,
                                       uint64_t *out_w_h, uint64_t *out_acc_h) {
    if (in_place) return;
    if (out_w_h && *out_w_h) {
        rt_free_slot_idx(st, rt_handle_slot(*out_w_h));
        *out_w_h = 0;
    }
    if (out_acc_h && *out_acc_h) {
        rt_free_slot_idx(st, rt_handle_slot(*out_acc_h));
        *out_acc_h = 0;
    }
}

static bool rt_tbe_bwd_run_pool(RtState *st, RtSlot *weights, RtSlot *row_acc, RtTbeBwdCtx *ctx,
                                int nt, void (*fn)(void *, int, int), bool has_mmap, bool in_place,
                                uint64_t *out_w_h, uint64_t *out_acc_h, int64_t *out_active_rows,
                                char *errcode, char *errbuf, size_t errsz) {
    if (!rt_tbe_bwd_prepare_outputs(st, weights, row_acc, in_place, out_w_h, out_acc_h,
                                    &ctx->w_out, &ctx->acc_out, errcode, errbuf, errsz)) {
        return false;
    }
    rt_pool_run(&st->pool, nt, fn, ctx);
    if (has_mmap && atomic_load_explicit(&ctx->sigbus_hit, memory_order_relaxed)) {
        rt_tbe_bwd_cleanup_outputs(st, in_place, out_w_h, out_acc_h);
        return TBE_ERR("ERR_IO", "TBE_BWD_ADAGRAD mmap I/O error (SIGBUS: backing file truncated or ENOSPC)");
    }
    if (atomic_load_explicit(&ctx->dedup_err, memory_order_relaxed)) {
        rt_tbe_bwd_cleanup_outputs(st, in_place, out_w_h, out_acc_h);
        return TBE_ERR("ERR_INTERNAL", "TBE_BWD_ADAGRAD active-row dedup failed");
    }
    int64_t total_active = 0;
    for (int r = 0; r < nt; ++r) total_active += ctx->thr_active[r];
    if (out_active_rows) *out_active_rows = total_active;
    return true;
}

static inline void rt_tbe_fill_span(W7TbeSpan *sp, const RtSlot *s) {
    sp->slot_ptr = (uint64_t)(uintptr_t)s;
    sp->data_ptr = s ? (uint64_t)(uintptr_t)s->host_ptr : 0u;
    sp->nbytes = s ? (uint64_t)s->nbytes : 0u;
}

/* Extended sparse O(nnz) parallel deterministic TBE backward + RowWiseAdagrad update.
 * Supports f32/bf16/f16 weights, f32 row_acc, optional Philox stochastic rounding (sr_mode=1),
 * backward prefetching, and grow-only per-thread scratch arena reuse.
 * Bit-identical across thread counts (1..RT_POOL_MAX_THREADS) and AVX-512F vs scalar. */
static bool rt_op_tbe_bwd_adagrad_ex(RtState *st,
                                     RtSlot *weights, RtSlot *row_acc,
                                     const RtSlot *dout, const RtSlot *row_offs,
                                     const RtSlot *indices, const RtSlot *bag_offs,
                                     const RtSlot *psw,
                                     int64_t B, int64_t T, int64_t D,
                                     double lr, double eps, double wd,
                                     int mode, bool in_place,
                                     int sr_mode, uint64_t sr_seed, uint64_t sr_step,
                                     uint64_t *out_w_h, uint64_t *out_acc_h,
                                     int64_t *out_active_rows,
                                     char *errcode, char *errbuf, size_t errsz) {
    static const char *const k_pre_msgs[6] = {
        NULL,
        "CPU TBE_BWD_ADAGRAD not supported on CUDA backend",
        "invalid TBE_BWD_ADAGRAD args",
        "TBE_BWD_ADAGRAD in_place rejected on read-only mmap table",
        "invalid narrowed TBE_BWD_ADAGRAD args",
        "TBE_BWD_ADAGRAD in_place handles must not alias"
    };
    W7TbeBwdMeta bm;
    memset(&bm, 0, sizeof(bm));
    bm.flags = (st->is_cuda ? 1 : 0) | (weights ? 2 : 0) | ((weights && weights->is_cuda) ? 4 : 0) |
               ((weights && rt_slot_is_readonly(weights)) ? 8 : 0) | (row_acc ? 16 : 0) |
               ((row_acc && row_acc->is_cuda) ? 32 : 0) | ((row_acc && rt_slot_is_readonly(row_acc)) ? 64 : 0) |
               (dout ? 128 : 0) | ((dout && dout->is_cuda) ? 256 : 0) | (in_place ? 512 : 0) | (psw ? 1024 : 0);
    bm.w_dt = weights ? (int64_t)weights->dtype : -1;
    bm.acc_dt = row_acc ? (int64_t)row_acc->dtype : -1;
    bm.dout_dt = dout ? (int64_t)dout->dtype : -1;
    bm.w_numel = weights ? weights->numel : 0;
    bm.acc_numel = row_acc ? row_acc->numel : 0;
    bm.dout_numel = dout ? dout->numel : 0;
    bm.nb = B;
    bm.ntbl = T;
    bm.dim = D;
    bm.mode = mode;
    bm.sr_mode = sr_mode;
    memcpy(&bm.lr_f64, &lr, 8);
    memcpy(&bm.eps_f64, &eps, 8);
    memcpy(&bm.wd_f64, &wd, 8);
    W7TbeSpan spans[7];
    rt_tbe_fill_span(&spans[0], weights);
    rt_tbe_fill_span(&spans[1], row_acc);
    rt_tbe_fill_span(&spans[2], dout);
    rt_tbe_fill_span(&spans[3], row_offs);
    rt_tbe_fill_span(&spans[4], indices);
    rt_tbe_fill_span(&spans[5], bag_offs);
    rt_tbe_fill_span(&spans[6], psw);
    int64_t pre = w7_tbe_bwd_validate_pre((const uint8_t *)&bm, (int64_t)sizeof(bm),
                                          (const uint8_t *)spans, (int64_t)sizeof(spans));
    if (pre != 0) return TBE_ERR("ERR_INVALID_ARG", (pre >= 1 && pre <= 5) ? k_pre_msgs[pre] : k_pre_msgs[2]);

    /* Check the values the f32 update will actually use, before even the
     * empty-CSR fast path. A positive f64 epsilon can narrow to zero;
     * w7_tbe_bwd_validate_pre validated f64 bits first so out-of-range
     * doubles (e.g. 1e300) cannot trap FE_OVERFLOW / FE_INVALID here. */
    float lrf = (float)lr, epsf = (float)eps, wdf = (float)wd;
    if (!isfinite(lrf) || lrf < 0.0f || !isfinite(epsf) || epsf <= 0.0f ||
        !isfinite(wdf) || wdf < 0.0f) {
        return TBE_ERR("ERR_INVALID_ARG", k_pre_msgs[4]);
    }

    int64_t total_rows = 0, active_nnz = 0;
    if (!rt_tbe_validate_csr(row_offs, indices, bag_offs, psw, B, T,
                             &total_rows, &active_nnz, errcode, errbuf, errsz)) {
        return false;
    }
    bm.total_rows = total_rows;
    bm.active_nnz = active_nnz;
    W7TbeBwdPostOut post = {0};
    if (w7_tbe_bwd_validate_post((const uint8_t *)&bm, (int64_t)sizeof(bm),
                                 (const uint8_t *)spans, (int64_t)sizeof(spans),
                                 (uint8_t *)&post, (int64_t)sizeof(post)) != 0) {
        return TBE_ERR("ERR_RANGE", "TBE_BWD_ADAGRAD tensor size mismatch");
    }

    /* Zero active indices: fast path without touching any rows. */
    if (active_nnz == 0 || B == 0 || T == 0) {
        if (out_active_rows) *out_active_rows = 0;
        if (in_place) return true;
        void *w_dummy = NULL;
        float *acc_dummy = NULL;
        return rt_tbe_bwd_prepare_outputs(st, weights, row_acc, false, out_w_h, out_acc_h,
                                          &w_dummy, &acc_dummy, errcode, errbuf, errsz);
    }

    RtTbeScratch *sc = rt_tbe_scratch_get(st);
    if (!sc) return TBE_ERR("ERR_OOM", "TBE_BWD_ADAGRAD scratch arena OOM");

    uint32_t sr_k0 = 0, sr_k1 = 0;
    if (sr_mode == 1 && weights->dtype != DT_F32) rt_tbe_sr_step_key(sr_seed, sr_step, &sr_k0, &sr_k1);
    size_t need_wf32 = (weights->dtype != DT_F32 && D > 256) ? (size_t)D : 0u;

    bool has_mmap = weights->is_mmap || row_acc->is_mmap || dout->is_mmap ||
                    row_offs->is_mmap || indices->is_mmap || bag_offs->is_mmap ||
                    (psw && psw->is_mmap);
    if (has_mmap && !rt_sigbus_init()) {
        return TBE_ERR("ERR_IO", "TBE_BWD_ADAGRAD failed to install SIGBUS guard");
    }

    /* In-place psw aliasing weights/row_acc must read all psw before any in-place
     * update, so route to sequential Path C (zero races, exact base semantics). */
    int max_nt = post.psw_aliases_out ? 1 : rt_tbe_choose_threads(st, post.work_elems, active_nnz, 8192, 64);

    RtTbeBwdCtx ctx;
    memset(&ctx, 0, sizeof(ctx));
    ctx.row_offs = row_offs;
    ctx.indices = indices;
    ctx.bag_offs = bag_offs;
    ctx.dout_p = (const float *)dout->host_ptr;
    ctx.psw_p = psw ? (const float *)psw->host_ptr : NULL;
    ctx.w_dtype = weights->dtype;
    ctx.thr_arenas = sc->thr;
    ctx.B = B;
    ctx.T = T;
    ctx.D = D;
    ctx.lrf = lrf;
    ctx.epsf = epsf;
    ctx.wdf = wdf;
    ctx.inv_d = 1.0f / (float)D;
    ctx.mode = mode;
    ctx.sr_mode = sr_mode;
    ctx.sr_k0 = sr_k0;
    ctx.sr_k1 = sr_k1;
    ctx.pf_dist = rt_tbe_prefetch_distance(weights->nbytes);
    atomic_init(&ctx.sigbus_hit, false);
    atomic_init(&ctx.dedup_err, false);

    /* Fast path A: Per-table parallel execution when multiple balanced tables exist.
     * Distinct tables own strictly disjoint global row ranges [row_offs[t], row_offs[t+1]),
     * allowing all 3 passes (dedup, grad accumulation, Adagrad) to run lock-free in L2
     * in exact ascending (b, k) order per row. */
    if (max_nt > 1 && T >= 2) {
        int64_t ne_mx[2] = {0, 0};
        (void)w7_tbe_bwd_count_nonempty((const uint8_t *)bag_offs->host_ptr, (int64_t)bag_offs->nbytes,
                                        bag_offs->dtype == DT_I64 ? 1 : 0, B, T, (uint8_t *)ne_mx, 16);
        int64_t non_empty = ne_mx[0], max_t_nnz = ne_mx[1];
        if (non_empty >= 2 && (non_empty >= max_nt || max_t_nnz <= active_nnz / 2)) {
            int nt = ((int64_t)max_nt < non_empty) ? max_nt : (int)non_empty;
            if (!rt_tbe_scratch_ensure_tables(sc, (size_t)T)) {
                return TBE_ERR("ERR_OOM", "TBE_BWD_ADAGRAD table schedule OOM");
            }
            int64_t i64_bytes = (int64_t)(sc->t_cap * sizeof(int64_t));
            int64_t int_bytes = (int64_t)(sc->t_cap * sizeof(int));
            W7TbeTableSched sched;
            memset(&sched, 0, sizeof(sched));
            int64_t dt_flags = (row_offs->dtype == DT_I64 ? 1 : 0) | (bag_offs->dtype == DT_I64 ? 2 : 0);
            if (w7_tbe_bwd_fill_tables(
                    (const uint8_t *)row_offs->host_ptr, (int64_t)row_offs->nbytes,
                    (const uint8_t *)bag_offs->host_ptr, (int64_t)bag_offs->nbytes,
                    dt_flags, B, T, (uint8_t *)sc->nnz_by_t, i64_bytes, (uint8_t *)sc->cap_by_t, i64_bytes,
                    (uint8_t *)sc->order, i64_bytes) != non_empty ||
                w7_tbe_bwd_assign_tables((const uint8_t *)sc->nnz_by_t, i64_bytes,
                                         (const uint8_t *)sc->cap_by_t, i64_bytes,
                                         (uint8_t *)sc->order, i64_bytes, non_empty, D, nt,
                                         (uint8_t *)sc->owner_by_ord, int_bytes,
                                         (uint8_t *)sc->thr_tables, i64_bytes,
                                         (uint8_t *)&sched, (int64_t)sizeof(sched)) != 0) {
                return TBE_ERR("ERR_OOM", "TBE_BWD_ADAGRAD per-thread scratch OOM");
            }
            RT_W7_TBE_UNPOISON(sc->thr_tables, (size_t)non_empty * sizeof(int64_t));
            RT_W7_TBE_UNPOISON(&sched, sizeof(sched));
            ctx.thr_tables = sc->thr_tables;
            memcpy(ctx.thr_tbl_off, sched.off, (size_t)(nt + 1) * sizeof(int64_t));
            for (int r = 0; r < nt; ++r) {
                if (!rt_tbe_thread_arena_ensure(&sc->thr[r], (size_t)sched.ht[r],
                                                (size_t)sched.cap[r], (size_t)sched.grad[r], need_wf32)) {
                    return TBE_ERR("ERR_OOM", "TBE_BWD_ADAGRAD per-thread scratch OOM");
                }
            }
            return rt_tbe_bwd_run_pool(st, weights, row_acc, &ctx, nt,
                                       has_mmap ? rt_tbe_bwd_table_worker_guarded : rt_tbe_bwd_table_worker,
                                       has_mmap, in_place, out_w_h, out_acc_h, out_active_rows,
                                       errcode, errbuf, errsz);
        }
    }

    /* Fast path B: Cyclic row-block parallel execution for single-table or skewed-table workloads.
     * Every global row belongs to exactly one thread via (row >> shift) % nt, enabling
     * lock-free parallel Pass 1+2+3 with zero false sharing and exact sequential bag order. */
    if (max_nt > 1 && total_rows >= 2) {
        int64_t rplan[3] = {0, 0, 0};
        (void)w7_tbe_bwd_plan_rows_pre(total_rows, max_nt, (uint8_t *)rplan, 24);
        int nt = (int)rplan[0];
        ctx.nt = nt;
        ctx.shift = (int)rplan[1];
        rt_pool_run(&st->pool, nt,
                    has_mmap ? rt_tbe_bwd_row_count_worker_guarded : rt_tbe_bwd_row_count_worker, &ctx);
        if (has_mmap && atomic_load_explicit(&ctx.sigbus_hit, memory_order_relaxed)) {
            return TBE_ERR("ERR_IO", "TBE_BWD_ADAGRAD mmap I/O error (SIGBUS: backing file truncated)");
        }
        int64_t out_ht[RT_POOL_MAX_THREADS] = {0};
        int64_t out_cap[RT_POOL_MAX_THREADS] = {0};
        int64_t out_ge[RT_POOL_MAX_THREADS] = {0};
        if (w7_tbe_bwd_plan_rows_post((const uint8_t *)ctx.thr_nnz, (int64_t)sizeof(ctx.thr_nnz),
                                      nt, rplan[2], D, (uint8_t *)out_ht, (int64_t)sizeof(out_ht),
                                      (uint8_t *)out_cap, (int64_t)sizeof(out_cap),
                                      (uint8_t *)out_ge, (int64_t)sizeof(out_ge)) != 0) {
            return TBE_ERR("ERR_OOM", "TBE_BWD_ADAGRAD row-partition scratch OOM");
        }
        for (int r = 0; r < nt; ++r) {
            if (out_cap[r] <= 0) continue;
            ctx.thr_ht_cap[r] = (size_t)out_ht[r];
            if (!rt_tbe_thread_arena_ensure(&sc->thr[r], (size_t)out_ht[r],
                                            (size_t)out_cap[r], (size_t)out_ge[r], need_wf32)) {
                return TBE_ERR("ERR_OOM", "TBE_BWD_ADAGRAD row-partition scratch OOM");
            }
        }
        return rt_tbe_bwd_run_pool(st, weights, row_acc, &ctx, nt,
                                   has_mmap ? rt_tbe_bwd_row_worker_guarded : rt_tbe_bwd_row_worker,
                                   has_mmap, in_place, out_w_h, out_acc_h, out_active_rows,
                                   errcode, errbuf, errsz);
    }

    /* Path C: Sequential fused dedup + grad accumulation + RowWiseAdagrad for small batches
     * or in-place psw aliasing weights/row_acc. */
    if (post.ht_cap_seq < 0 || post.grad_elems_seq < 0) return TBE_ERR("ERR_OOM", "TBE_BWD_ADAGRAD active nnz too large");
    int64_t cap_total = (active_nnz < total_rows) ? active_nnz : total_rows;
    size_t ht_cap = (size_t)post.ht_cap_seq;
    RtTbeThreadArena *ta = &sc->thr[0];
    if (!rt_tbe_thread_arena_ensure(ta, ht_cap, (size_t)cap_total, (size_t)post.grad_elems_seq, need_wf32)) {
        return TBE_ERR("ERR_OOM", "TBE_BWD_ADAGRAD scratch OOM");
    }
    (void)w7_tbe_ht_clear((uint8_t *)ta->ht_keys, (int64_t)(ht_cap * sizeof(int64_t)), (int64_t)ht_cap);
    RT_W7_TBE_UNPOISON(ta->ht_keys, ht_cap * sizeof(int64_t));
    ctx.thr_ht_cap[0] = ht_cap;
    if (has_mmap) {
        if (!rt_tbe_bwd_seq_accum_guarded(&ctx)) {
            return TBE_ERR("ERR_IO", "TBE_BWD_ADAGRAD mmap I/O error (SIGBUS: backing file truncated)");
        }
    } else {
        rt_tbe_bwd_seq_accum_run(&ctx);
    }
    if (atomic_load_explicit(&ctx.dedup_err, memory_order_relaxed)) {
        return TBE_ERR("ERR_INTERNAL", "TBE_BWD_ADAGRAD active-row dedup failed");
    }
    int64_t n_active = ctx.thr_active[0];

    if (!rt_tbe_bwd_prepare_outputs(st, weights, row_acc, in_place, out_w_h, out_acc_h,
                                    &ctx.w_out, &ctx.acc_out, errcode, errbuf, errsz)) {
        return false;
    }
    if (has_mmap) {
        if (!rt_tbe_bwd_seq_update_guarded(&ctx, n_active)) {
            rt_tbe_bwd_cleanup_outputs(st, in_place, out_w_h, out_acc_h);
            return TBE_ERR("ERR_IO", "TBE_BWD_ADAGRAD mmap I/O error (SIGBUS: backing file truncated or ENOSPC)");
        }
    } else {
        rt_tbe_bwd_apply_updates(ctx.w_out, ctx.w_dtype, ctx.acc_out, ta->active_rows, ta->active_grads,
                                 ta->wf32, n_active, D, lrf, epsf, wdf, ctx.inv_d,
                                 sr_mode, sr_k0, sr_k1, ctx.pf_dist);
    }
    if (out_active_rows) *out_active_rows = n_active;
    return true;
}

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
    return rt_op_tbe_bwd_adagrad_ex(st, weights, row_acc, dout, row_offs, indices, bag_offs, psw,
                                    B, T, D, lr, eps, wd, mode, in_place,
                                    0, 0, 0, out_w_h, out_acc_h, out_active_rows,
                                    errcode, errbuf, errsz);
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

typedef struct {
    const float *wp;
    uint8_t *qp;
    float *pp;
    int64_t rows;
    int64_t D;
    int64_t q_stride;
    int bits;
    double qmax_d;
    _Atomic bool sigbus_hit;
} RtTbeQuantPackCtx;

/* Checks that all n float elements are finite (exponent bits != 0xFF). */
static bool rt_tbe_quant_check_finite(const float *wp, int64_t n) {
    int64_t fi = 0;
#if defined(__AVX512F__)
    const __m512i vexp_mask = _mm512_set1_epi32(0x7F800000);
    for (; fi + 16 <= n; fi += 16) {
        __m512i vu = _mm512_loadu_si512((const void *)(wp + fi));
        if (_mm512_cmpeq_epi32_mask(_mm512_and_si512(vu, vexp_mask), vexp_mask) != 0) {
            return false;
        }
    }
#endif
    if (fi < n) {
        return w7_tbe_check_finite_f32((const uint8_t *)(wp + fi), (n - fi) * 4, n - fi) == 1;
    }
    return true;
}

static int rt_tbe_quant_check_finite_guarded(const float *wp, int64_t n) {
    volatile int res = -1;
    RT_SIGBUS_TRY_BEGIN()
        res = rt_tbe_quant_check_finite(wp, n) ? 1 : 0;
    RT_SIGBUS_CATCH()
        res = -1;
    RT_SIGBUS_TRY_END()
    return res;
}

/* Keep affine dequantization finite even if the stored f32 scale rounds up.
 * Match both the f32 multiply/add and the wide fallback used by consumers. */
static inline float rt_tbe_quant_stored_scale(double exact, double qmax, float mn, float mx) {
    float scale = (float)exact;
    if (mx > FLT_MAX / 2.0f) {
        for (;;) {
            double prod = (double)scale * qmax;
            double decoded = (prod <= FLT_MAX ? (double)(float)prod : prod) + (double)mn;
            /* Half an f32 ULP above FLT_MAX rounds to infinity (the even endpoint). */
            if (decoded < 0x1.ffffffp127) break;
            scale = nextafterf(scale, 0.0f);
        }
    }
    return scale;
}

/* Quantizes a contiguous range of rows using AVX-512 min/max and IEEE-754 double rounding
 * matching rt_tbe_quant_scalar bit-for-bit (including signed-zero bias tie-breaking). */
static void rt_tbe_quant_pack_worker(void *vctx, int tid, int nthreads) {
    const RtTbeQuantPackCtx *c = (const RtTbeQuantPackCtx *)vctx;
    int64_t rng[2] = {0, 0};
    (void)w7_tbe_partition_range(c->rows, tid, nthreads, (uint8_t *)rng, 16);
    int64_t r0 = rng[0], r1 = rng[1];
    int64_t D = c->D, q_stride = c->q_stride;
    double qmax_d = c->qmax_d;

#if defined(__AVX512F__)
    const __m512d vhalf = _mm512_set1_pd(0.5);
    const __m512d vzero_d = _mm512_setzero_pd();
    const __m512d vqmax = _mm512_set1_pd(qmax_d);
#endif

    for (int64_t r = r0; r < r1; ++r) {
        const float *row = c->wp + r * D;
        float mn = row[0], mx = row[0];
        int64_t d = 0;
#if defined(__AVX512F__)
        if (D >= 16) {
            __m512 vmin = _mm512_loadu_ps(row);
            __m512 vmax = vmin;
            for (d = 16; d + 16 <= D; d += 16) {
                __m512 vv = _mm512_loadu_ps(row + d);
                vmin = _mm512_min_ps(vmin, vv);
                vmax = _mm512_max_ps(vmax, vv);
            }
            mn = _mm512_reduce_min_ps(vmin);
            mx = _mm512_reduce_max_ps(vmax);
        }
#endif
        for (; d < D; ++d) {
            float v = row[d];
            if (v < mn) mn = v;
            if (v > mx) mx = v;
        }
#if defined(__AVX512F__)
        if (D >= 16 && mn == 0.0f) {
            /* Match scalar tie-breaking: preserve the sign bit of the first zero element. */
            for (int64_t k = 0; k < D; ++k) {
                if (row[k] == 0.0f) {
                    mn = row[k];
                    break;
                }
            }
        }
#endif
        double range = (double)mx - (double)mn;
        double scale_d = (range > 0.0) ? (range / qmax_d) : 0.0;
        float scale_f = rt_tbe_quant_stored_scale(scale_d, qmax_d, mn, mx);
        c->pp[2 * r] = scale_f;
        c->pp[2 * r + 1] = mn;

        uint8_t *qrow = c->qp + r * q_stride;
        if (scale_f == 0.0f) {
            memset(qrow, 0, (size_t)q_stride);
            continue;
        }
        if (c->bits == 8) {
            int64_t col = 0;
#if defined(__AVX512F__)
            __m512d vmn = _mm512_set1_pd((double)mn);
            __m512d vsc = _mm512_set1_pd(scale_d);
            for (; col + 16 <= D; col += 16) {
                __m512d d0 = _mm512_cvtps_pd(_mm256_loadu_ps(row + col));
                __m512d d1 = _mm512_cvtps_pd(_mm256_loadu_ps(row + col + 8));
                __m512d q0 = _mm512_roundscale_pd(_mm512_add_pd(_mm512_div_pd(_mm512_sub_pd(d0, vmn), vsc), vhalf),
                                                  _MM_FROUND_TO_NEG_INF | _MM_FROUND_NO_EXC);
                __m512d q1 = _mm512_roundscale_pd(_mm512_add_pd(_mm512_div_pd(_mm512_sub_pd(d1, vmn), vsc), vhalf),
                                                  _MM_FROUND_TO_NEG_INF | _MM_FROUND_NO_EXC);
                q0 = _mm512_min_pd(vqmax, _mm512_max_pd(vzero_d, q0));
                q1 = _mm512_min_pd(vqmax, _mm512_max_pd(vzero_d, q1));
                __m256i i0 = _mm512_cvttpd_epi32(q0);
                __m256i i1 = _mm512_cvttpd_epi32(q1);
                __m512i i16 = _mm512_inserti64x4(_mm512_castsi256_si512(i0), i1, 1);
                _mm_storeu_si128((__m128i *)(void *)(qrow + col), _mm512_cvtepi32_epi8(i16));
            }
#endif
            for (; col < D; ++col) qrow[col] = rt_tbe_quant_scalar(row[col], mn, scale_d, qmax_d);
        } else {
            int64_t j = 0;
#if defined(__AVX512F__)
            __m512d vmn = _mm512_set1_pd((double)mn);
            __m512d vsc = _mm512_set1_pd(scale_d);
            const __m512i veven = _mm512_setr_epi32(0, 2, 4, 6, 8, 10, 12, 14, 0, 0, 0, 0, 0, 0, 0, 0);
            const __m512i vodd  = _mm512_setr_epi32(1, 3, 5, 7, 9, 11, 13, 15, 0, 0, 0, 0, 0, 0, 0, 0);
            for (; (j + 8) * 2 <= D; j += 8) {
                int64_t col = j * 2;
                __m512d d0 = _mm512_cvtps_pd(_mm256_loadu_ps(row + col));
                __m512d d1 = _mm512_cvtps_pd(_mm256_loadu_ps(row + col + 8));
                __m512d q0 = _mm512_roundscale_pd(_mm512_add_pd(_mm512_div_pd(_mm512_sub_pd(d0, vmn), vsc), vhalf),
                                                  _MM_FROUND_TO_NEG_INF | _MM_FROUND_NO_EXC);
                __m512d q1 = _mm512_roundscale_pd(_mm512_add_pd(_mm512_div_pd(_mm512_sub_pd(d1, vmn), vsc), vhalf),
                                                  _MM_FROUND_TO_NEG_INF | _MM_FROUND_NO_EXC);
                q0 = _mm512_min_pd(vqmax, _mm512_max_pd(vzero_d, q0));
                q1 = _mm512_min_pd(vqmax, _mm512_max_pd(vzero_d, q1));
                __m256i i0 = _mm512_cvttpd_epi32(q0);
                __m256i i1 = _mm512_cvttpd_epi32(q1);
                __m512i i16 = _mm512_inserti64x4(_mm512_castsi256_si512(i0), i1, 1);
                __m512i ev = _mm512_permutexvar_epi32(veven, i16);
                __m512i od = _mm512_permutexvar_epi32(vodd, i16);
                __m512i pk = _mm512_or_si512(ev, _mm512_slli_epi32(od, 4));
                __m128i b8 = _mm512_cvtepi32_epi8(pk);
                uint64_t packed = (uint64_t)_mm_cvtsi128_si64(b8);
                memcpy(qrow + j, &packed, 8);
            }
#endif
            for (; j < q_stride; ++j) {
                int64_t d0 = 2 * j;
                int64_t d1 = d0 + 1;
                uint8_t q0 = rt_tbe_quant_scalar(row[d0], mn, scale_d, qmax_d);
                uint8_t q1 = (d1 < D) ? rt_tbe_quant_scalar(row[d1], mn, scale_d, qmax_d) : 0u;
                qrow[j] = (uint8_t)((q0 & 0x0Fu) | ((q1 & 0x0Fu) << 4));
            }
        }
    }
}

/* Preserve the legacy integer parser while keeping the FP8 enum off the wire. */
static inline bool rt_parse_tbe_quant_mode(const char *tok, int64_t *kind) {
    if (!tok) return false;
    int64_t k = w7_tbe_parse_quant_mode((const uint8_t *)tok, (int64_t)strlen(tok));
    if (k < 0) return false;
    *kind = k;
    return true;
}

/* Share the integer packer's scheduler and SIGBUS protection. */
static void rt_tbe_quant_pack_dispatch(void *vctx, int tid, int nthreads) {
    const RtTbeQuantPackCtx *c = vctx;
    if (c->bits != RT_TBE_FP8) {
        rt_tbe_quant_pack_worker(vctx, tid, nthreads);
        return;
    }
    int64_t rng[2] = {0, 0};
    (void)w7_tbe_partition_range(c->rows, tid, nthreads, (uint8_t *)rng, 16);
    for (int64_t r = rng[0]; r < rng[1]; ++r)
        rt_fp8_pack_row(c->wp + r * c->D, c->D, c->qp + r * c->D, c->pp + r);
}

static void rt_tbe_quant_pack_worker_guarded(void *vctx, int tid, int nthreads) {
    RtTbeQuantPackCtx *c = (RtTbeQuantPackCtx *)vctx;
    RT_SIGBUS_TRY_BEGIN()
        rt_tbe_quant_pack_dispatch(vctx, tid, nthreads);
    RT_SIGBUS_CATCH()
        atomic_store_explicit(&c->sigbus_hit, true, memory_order_relaxed);
    RT_SIGBUS_TRY_END()
}

/* CR2-W3 begin */
/* Shared single-thread host packer for CUDA TBE_QUANT_PACK so GPU and CPU codes are byte-identical. */
static void rt_tbe_quant_pack_rows(const float *wp, int64_t rows, int64_t D, int bits,
                                   uint8_t *qp, float *pp) {
    if (rows <= 0) return;
    RtTbeQuantPackCtx pctx;
    pctx.wp = wp;
    pctx.qp = qp;
    pctx.pp = pp;
    pctx.rows = rows;
    pctx.D = D;
    pctx.q_stride = rt_tbe_quant_stride(bits, D);
    pctx.bits = bits;
    pctx.qmax_d = (bits == 8) ? 255.0 : 15.0;
    atomic_init(&pctx.sigbus_hit, false);
    rt_tbe_quant_pack_dispatch(&pctx, 0, 1);
}
/* CR2-W3 end */

static bool rt_op_tbe_quant_pack(RtState *st, const RtSlot *weights,
                                 int64_t rows, int64_t D, int bits,
                                 uint64_t *out_q_h, uint64_t *out_p_h,
                                 char *errcode, char *errbuf, size_t errsz) {
    W7TbeQuantPlan pl = {0};
    int64_t rc = w7_tbe_plan_quant_pack(st->is_cuda ? 1 : 0, weights ? 1 : 0,
                                        (weights && weights->is_cuda) ? 1 : 0,
                                        weights ? (int64_t)weights->dtype : -1,
                                        weights ? weights->numel : 0, rows, D, bits,
                                        (uint8_t *)&pl, (int64_t)sizeof(pl));
    if (rc == 1) return TBE_ERR("ERR_INVALID_ARG", "CPU TBE_QUANT_PACK not supported on CUDA backend");
    if (rc == 2) return TBE_ERR("ERR_INVALID_ARG", "invalid TBE_QUANT_PACK args");
    if (rc != 0) return TBE_ERR("ERR_RANGE", "TBE_QUANT_PACK shape overflow or weights too small");

    /* Affine integer formats reject non-finites; FP8 has its own policy. */
    const float *wp = (const float *)weights->host_ptr;
    if (weights->is_mmap && !rt_sigbus_init()) {
        return TBE_ERR("ERR_IO", "TBE_QUANT_PACK failed to install SIGBUS guard");
    }
    if (bits != RT_TBE_FP8 && weights->is_mmap) {
        int fin = rt_tbe_quant_check_finite_guarded(wp, pl.out_numel);
        if (fin < 0) return TBE_ERR("ERR_IO", "TBE_QUANT_PACK mmap I/O error (SIGBUS: backing file truncated)");
        if (fin == 0) return TBE_ERR("ERR_INVALID_ARG", "TBE_QUANT_PACK non-finite weight");
    } else if (bits != RT_TBE_FP8 && !rt_tbe_quant_check_finite(wp, pl.out_numel)) {
        return TBE_ERR("ERR_INVALID_ARG", "TBE_QUANT_PACK non-finite weight");
    }

    int qslot = rt_alloc_slot_ex(st, DT_U8, pl.q_or_w_needed, false, out_q_h, errbuf, errsz);
    if (qslot < 0) return rt_op_err(errcode, NULL, 0, "ERR_OOM", "");
    int pslot = rt_alloc_slot_ex(st, DT_F32, pl.p_needed, false, out_p_h, errbuf, errsz);
    if (pslot < 0) {
        rt_free_slot_idx(st, qslot);
        *out_q_h = 0;
        return rt_op_err(errcode, NULL, 0, "ERR_OOM", "");
    }
    if (rows == 0) return true;

    RtTbeQuantPackCtx pctx = {
        wp, (uint8_t *)st->slots[qslot].host_ptr, (float *)st->slots[pslot].host_ptr,
        rows, D, pl.q_stride, bits, (bits == 8) ? 255.0 : 15.0, false
    };
    atomic_init(&pctx.sigbus_hit, false);

    int nt = rt_tbe_choose_threads(st, pl.work_elems, rows, 65536, 16);
    rt_pool_run(&st->pool, nt,
                weights->is_mmap ? rt_tbe_quant_pack_worker_guarded : rt_tbe_quant_pack_dispatch,
                &pctx);
    if (weights->is_mmap && atomic_load_explicit(&pctx.sigbus_hit, memory_order_relaxed)) {
        rt_free_slot_idx(st, pslot);
        rt_free_slot_idx(st, qslot);
        *out_q_h = 0;
        *out_p_h = 0;
        return TBE_ERR("ERR_IO", "TBE_QUANT_PACK mmap I/O error (SIGBUS: backing file truncated)");
    }
    return true;
}

/* -------------------------------------------------------------------------
 * 4. Fused Quantized INT8 / INT4 / FP8 TBE Forward (TBE_QUANT_FWD)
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
    int pf_dist;
    _Atomic bool sigbus_hit;
} RtTbeQuantFwdCtx;

/* Routes a row to the double-precision dequantize when its largest |q * scale| is not a finite f32 or its
 * scale is NaN. Shared by every forward path so they stay bit-identical. The magnitude is taken in double
 * (an f32 product of an extreme finite row raises FE_OVERFLOW), covers negative scales (q * scale -> -Inf
 * while q * scale + bias is finite), and is tested with the quiet islessequal (an ordered `<=` raises
 * FE_INVALID on a quiet-NaN scale). Either kills a daemon that traps FE_INVALID | FE_OVERFLOW. */
static inline bool rt_tbe_quant_row_wide(int bits, float scale) {
    double max_prod = fabs((bits == 8 ? 255.0 : 15.0) * (double)scale);
    return !islessequal(max_prod, (double)FLT_MAX);
}

/* Cold double-precision dequantize accumulator for rows where |q * scale| exceeds FLT_MAX. */
static inline void rt_tbe_quant_accum_wide(const uint8_t *qrow, int64_t D, int bits,
                                           float scale, float bias, bool has_w, float w, float *dst) {
    double sd = (double)scale;
    double bd = (double)bias;
    for (int64_t d = 0; d < D; ++d) {
        uint8_t q = (bits == 8) ? qrow[d]
                                : ((d & 1) ? (uint8_t)(qrow[d >> 1] >> 4) : (uint8_t)(qrow[d >> 1] & 0x0Fu));
        float deq = (float)((double)q * sd + bd);
        dst[d] += has_w ? (deq * w) : deq;
    }
}

static inline void rt_tbe_quant_fwd_one_bag(const RtTbeQuantFwdCtx *c,
                                            const int64_t *idx64, const int32_t *idx32,
                                            int64_t row_base, int64_t s0, int64_t s1,
                                            int64_t pf_end, float *dst) {
#if defined(__clang__)
#pragma STDC FP_CONTRACT OFF
#endif
    int64_t D = c->D;
    if (s0 >= s1) {
        if (D > 0) memset(dst, 0, (size_t)D * sizeof(float));
        return;
    }
    int64_t pf_stop = c->pf_dist > 0 ? (pf_end < 0 ? s1 : pf_end) - c->pf_dist : 0;
    const bool do_mean = (c->mode == 1 && (s1 - s0) > 1);
    const float inv = do_mean ? (1.0f / (float)(s1 - s0)) : 1.0f;

#if defined(__AVX512F__)
    /* Register-tiled AVX-512 fast path for D <= 128: keeps accumulators in ZMMs across the bag
     * without upfront output memset or per-index load/store of dst. */
    if (D <= 128) {
        int full_vecs = (int)(D >> 4);
        int tail = (int)(D & 15);
        int nvec = full_vecs + (tail ? 1 : 0);
        __mmask16 tmask = tail ? (__mmask16)((1u << (unsigned)tail) - 1u) : (__mmask16)0u;
        __m512 acc[8];
        for (int v = 0; v < nvec; ++v) acc[v] = _mm512_setzero_ps();
        const __m128i mask0f = _mm_set1_epi8(0x0F);

        for (int64_t k = s0; k < s1; ++k) {
            if (k < pf_stop) {
                int64_t next = row_base + rt_tbe_idx_at(idx64, idx32, k + c->pf_dist);
                rt_tbe_prefetch_row(c->q_data + next * c->q_stride, c->q_stride);
                rt_tbe_prefetch_t0(c->q_params + 2 * next);
            }
            int64_t row = row_base + rt_tbe_idx_at(idx64, idx32, k);
            const uint8_t *qrow = c->q_data + row * c->q_stride;
            float scale = c->q_params[2 * row];
            float bias = c->q_params[2 * row + 1];
            float w = c->psw ? c->psw[k] : 1.0f;
            if (rt_tbe_quant_row_wide(c->bits, scale)) {
                /* Cold overflow path: flush acc to dst, finish this row in double, reload acc. */
                for (int v = 0; v < full_vecs; ++v) _mm512_storeu_ps(dst + v * 16, acc[v]);
                if (tail) _mm512_mask_storeu_ps(dst + full_vecs * 16, tmask, acc[full_vecs]);
                rt_tbe_quant_accum_wide(qrow, D, c->bits, scale, bias, c->psw != NULL, w, dst);
                for (int v = 0; v < full_vecs; ++v) acc[v] = _mm512_loadu_ps(dst + v * 16);
                if (tail) acc[full_vecs] = _mm512_maskz_loadu_ps(tmask, dst + full_vecs * 16);
                continue;
            }
            __m512 vs = _mm512_set1_ps(scale);
            __m512 vb = _mm512_set1_ps(bias);
            __m512 vw = c->psw ? _mm512_set1_ps(w) : _mm512_setzero_ps();
            if (c->bits == 8) {
                for (int v = 0; v < full_vecs; ++v) {
                    __m128i raw = _mm_loadu_si128((const __m128i *)(const void *)(qrow + v * 16));
                    __m512 qf = _mm512_cvtepi32_ps(_mm512_cvtepu8_epi32(raw));
                    __m512 deq = _mm512_add_ps(_mm512_mul_ps(qf, vs), vb);
                    acc[v] = _mm512_add_ps(acc[v], c->psw ? _mm512_mul_ps(deq, vw) : deq);
                }
                if (tail) {
                    uint8_t tb[16] = {0};
                    memcpy(tb, qrow + full_vecs * 16, (size_t)tail);
                    __m512 qf = _mm512_cvtepi32_ps(_mm512_cvtepu8_epi32(_mm_loadu_si128((const __m128i *)(const void *)tb)));
                    acc[full_vecs] = rt_tbe_tail_acc_deq(acc[full_vecs], qf, vs, vb, vw,
                                                         c->psw != NULL, tmask);
                }
            } else {
                int v = 0;
                for (; v + 2 <= full_vecs; v += 2) {
                    __m128i packed = _mm_loadu_si128((const __m128i *)(const void *)(qrow + v * 8));
                    __m128i lo = _mm_and_si128(packed, mask0f);
                    __m128i hi = _mm_and_si128(_mm_srli_epi16(packed, 4), mask0f);
                    __m128i nibs0 = _mm_unpacklo_epi8(lo, hi);
                    __m128i nibs1 = _mm_unpackhi_epi8(lo, hi);
                    __m512 deq0 = _mm512_add_ps(_mm512_mul_ps(_mm512_cvtepi32_ps(_mm512_cvtepu8_epi32(nibs0)), vs), vb);
                    __m512 deq1 = _mm512_add_ps(_mm512_mul_ps(_mm512_cvtepi32_ps(_mm512_cvtepu8_epi32(nibs1)), vs), vb);
                    if (c->psw) { deq0 = _mm512_mul_ps(deq0, vw); deq1 = _mm512_mul_ps(deq1, vw); }
                    acc[v] = _mm512_add_ps(acc[v], deq0);
                    acc[v + 1] = _mm512_add_ps(acc[v + 1], deq1);
                }
                for (; v < full_vecs; ++v) {
                    uint64_t b8 = 0;
                    memcpy(&b8, qrow + v * 8, 8);
                    __m128i packed = _mm_cvtsi64_si128((long long)b8);
                    __m128i lo = _mm_and_si128(packed, mask0f);
                    __m128i hi = _mm_and_si128(_mm_srli_epi16(packed, 4), mask0f);
                    __m128i nibs = _mm_unpacklo_epi8(lo, hi);
                    __m512 deq = _mm512_add_ps(_mm512_mul_ps(_mm512_cvtepi32_ps(_mm512_cvtepu8_epi32(nibs)), vs), vb);
                    acc[v] = _mm512_add_ps(acc[v], c->psw ? _mm512_mul_ps(deq, vw) : deq);
                }
                if (tail) {
                    uint8_t tb[8] = {0};
                    size_t nbytes = (size_t)((tail + 1) >> 1);
                    memcpy(tb, qrow + full_vecs * 8, nbytes);
                    /* An odd tail ends mid-byte: the high nibble of the last byte is column D, which
                     * does not exist. A packed row supplied from outside may hold dirt there, so clear
                     * it before the (masked) dequantize instead of multiplying it by an extreme scale. */
                    if ((tail & 1) != 0) tb[nbytes - 1] = (uint8_t)(tb[nbytes - 1] & 0x0Fu);
                    uint64_t b8 = 0;
                    memcpy(&b8, tb, 8);
                    __m128i packed = _mm_cvtsi64_si128((long long)b8);
                    __m128i lo = _mm_and_si128(packed, mask0f);
                    __m128i hi = _mm_and_si128(_mm_srli_epi16(packed, 4), mask0f);
                    __m128i nibs = _mm_unpacklo_epi8(lo, hi);
                    __m512 qf = _mm512_cvtepi32_ps(_mm512_cvtepu8_epi32(nibs));
                    acc[full_vecs] = rt_tbe_tail_acc_deq(acc[full_vecs], qf, vs, vb, vw,
                                                         c->psw != NULL, tmask);
                }
            }
        }
        if (do_mean) {
            __m512 vi = _mm512_set1_ps(inv);
            for (int v = 0; v < full_vecs; ++v) _mm512_storeu_ps(dst + v * 16, _mm512_mul_ps(acc[v], vi));
            if (tail) _mm512_mask_storeu_ps(dst + full_vecs * 16, tmask, _mm512_mul_ps(acc[full_vecs], vi));
        } else {
            for (int v = 0; v < full_vecs; ++v) _mm512_storeu_ps(dst + v * 16, acc[v]);
            if (tail) _mm512_mask_storeu_ps(dst + full_vecs * 16, tmask, acc[full_vecs]);
        }
        return;
    }
#endif

    if (D > 0) memset(dst, 0, (size_t)D * sizeof(float));
    for (int64_t k = s0; k < s1; ++k) {
        if (k < pf_stop) {
            int64_t next = row_base + rt_tbe_idx_at(idx64, idx32, k + c->pf_dist);
            rt_tbe_prefetch_row(c->q_data + next * c->q_stride, c->q_stride);
            rt_tbe_prefetch_t0(c->q_params + 2 * next);
        }
        int64_t row = row_base + rt_tbe_idx_at(idx64, idx32, k);
        const uint8_t *qrow = c->q_data + row * c->q_stride;
        float scale = c->q_params[2 * row];
        float bias = c->q_params[2 * row + 1];
        float w = c->psw ? c->psw[k] : 1.0f;
        int64_t d = 0;

        /* Avoid f32 overflow in q * scale on extreme finite rows of either sign (e.g. [-3e38, 3e38])
         * while keeping AVX-512 and scalar bit-identical. */
        if (rt_tbe_quant_row_wide(c->bits, scale)) {
            rt_tbe_quant_accum_wide(qrow, D, c->bits, scale, bias, c->psw != NULL, w, dst);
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

    if (do_mean) {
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

#if defined(__AVX512F__)
/* Specialized register-only AVX-512 fast path for D == 32, bits in {8, 4}, psw == NULL.
 * Keeps acc0/acc1 in ZMMs, hoists dtype/mode/bit branches out of the bag loop, prefetches
 * single-line rows (q_stride <= 32B) and q_params, and matches scalar dequant bit-for-bit. */
static void rt_tbe_quant_fwd_d32_fast_avx512(const RtTbeQuantFwdCtx *c,
                                             int64_t b_start, int64_t b_end) {
#if defined(__clang__)
#pragma STDC FP_CONTRACT OFF
#endif
    const uint8_t *q_data = c->q_data;
    const float *q_params = c->q_params;
    float *out = c->out;
    const int64_t B = c->B, T = c->T;
    const int bits = c->bits;
    const bool is_mean = (c->mode == 1);
    const int pf_dist = c->pf_dist;
    const int64_t *idx64 = (c->indices->dtype == DT_I64) ? (const int64_t *)c->indices->host_ptr : NULL;
    const int32_t *idx32 = (c->indices->dtype == DT_I32) ? (const int32_t *)c->indices->host_ptr : NULL;
    const int64_t *bo64 = (c->bag_offs->dtype == DT_I64) ? (const int64_t *)c->bag_offs->host_ptr : NULL;
    const int32_t *bo32 = (c->bag_offs->dtype == DT_I32) ? (const int32_t *)c->bag_offs->host_ptr : NULL;
    const int64_t *ro64 = (c->row_offs->dtype == DT_I64) ? (const int64_t *)c->row_offs->host_ptr : NULL;
    const int32_t *ro32 = (c->row_offs->dtype == DT_I32) ? (const int32_t *)c->row_offs->host_ptr : NULL;
    const __m128i mask0f = _mm_set1_epi8(0x0F);

    /* Tile b in blocks of 8 so the active slice of out [8, T, 32] stays warm in L1d. */
    const int64_t B_TILE = 8;
    for (int64_t b0 = b_start; b0 < b_end; b0 += B_TILE) {
        int64_t b1 = (b0 + B_TILE < b_end) ? (b0 + B_TILE) : b_end;
        for (int64_t t = 0; t < T; ++t) {
            const int64_t row_base = ro64 ? ro64[t] : (int64_t)ro32[t];
            const int64_t tb_base = t * B;
            const int64_t pf_end = pf_dist > 0 ? (bo64 ? bo64[tb_base + b1] : (int64_t)bo32[tb_base + b1]) : 0;
            const int64_t pf_stop = pf_dist > 0 ? pf_end - pf_dist : 0;

            if (bits == 8) {
                for (int64_t b = b0; b < b1; ++b) {
                    const int64_t tb_idx = tb_base + b;
                    const int64_t s0 = bo64 ? bo64[tb_idx] : (int64_t)bo32[tb_idx];
                    const int64_t s1 = bo64 ? bo64[tb_idx + 1] : (int64_t)bo32[tb_idx + 1];
                    float *dst = out + (b * T + t) * 32;
                    if (__builtin_expect(s0 >= s1, 0)) {
                        __m512 z = _mm512_setzero_ps();
                        _mm512_storeu_ps(dst, z);
                        _mm512_storeu_ps(dst + 16, z);
                        continue;
                    }
                    __m512 acc0 = _mm512_setzero_ps();
                    __m512 acc1 = _mm512_setzero_ps();
                    for (int64_t k = s0; k < s1; ++k) {
                        if (k < pf_stop) {
                            int64_t next = row_base + (idx64 ? idx64[k + pf_dist] : (int64_t)idx32[k + pf_dist]);
                            _mm_prefetch((const char *)(q_data + (next << 5)), _MM_HINT_T0);
                            _mm_prefetch((const char *)(q_params + (next << 1)), _MM_HINT_T0);
                        }
                        int64_t row = row_base + (idx64 ? idx64[k] : (int64_t)idx32[k]);
                        const uint8_t *qrow = q_data + (row << 5);
                        float scale = q_params[row << 1];
                        float bias = q_params[(row << 1) + 1];
                        if (__builtin_expect(rt_tbe_quant_row_wide(8, scale), 0)) {
                            _mm512_storeu_ps(dst, acc0);
                            _mm512_storeu_ps(dst + 16, acc1);
                            rt_tbe_quant_accum_wide(qrow, 32, 8, scale, bias, false, 1.0f, dst);
                            acc0 = _mm512_loadu_ps(dst);
                            acc1 = _mm512_loadu_ps(dst + 16);
                            continue;
                        }
                        __m512 vs = _mm512_set1_ps(scale);
                        __m512 vb = _mm512_set1_ps(bias);
                        __m512 qf0 = _mm512_cvtepi32_ps(_mm512_cvtepu8_epi32(_mm_loadu_si128((const __m128i *)(const void *)qrow)));
                        __m512 qf1 = _mm512_cvtepi32_ps(_mm512_cvtepu8_epi32(_mm_loadu_si128((const __m128i *)(const void *)(qrow + 16))));
                        acc0 = _mm512_add_ps(acc0, _mm512_add_ps(_mm512_mul_ps(qf0, vs), vb));
                        acc1 = _mm512_add_ps(acc1, _mm512_add_ps(_mm512_mul_ps(qf1, vs), vb));
                    }
                    if (is_mean && (s1 - s0) > 1) {
                        __m512 vi = _mm512_set1_ps(1.0f / (float)(s1 - s0));
                        acc0 = _mm512_mul_ps(acc0, vi);
                        acc1 = _mm512_mul_ps(acc1, vi);
                    }
                    _mm512_storeu_ps(dst, acc0);
                    _mm512_storeu_ps(dst + 16, acc1);
                }
            } else {
                for (int64_t b = b0; b < b1; ++b) {
                    const int64_t tb_idx = tb_base + b;
                    const int64_t s0 = bo64 ? bo64[tb_idx] : (int64_t)bo32[tb_idx];
                    const int64_t s1 = bo64 ? bo64[tb_idx + 1] : (int64_t)bo32[tb_idx + 1];
                    float *dst = out + (b * T + t) * 32;
                    if (__builtin_expect(s0 >= s1, 0)) {
                        __m512 z = _mm512_setzero_ps();
                        _mm512_storeu_ps(dst, z);
                        _mm512_storeu_ps(dst + 16, z);
                        continue;
                    }
                    __m512 acc0 = _mm512_setzero_ps();
                    __m512 acc1 = _mm512_setzero_ps();
                    for (int64_t k = s0; k < s1; ++k) {
                        if (k < pf_stop) {
                            int64_t next = row_base + (idx64 ? idx64[k + pf_dist] : (int64_t)idx32[k + pf_dist]);
                            _mm_prefetch((const char *)(q_data + (next << 4)), _MM_HINT_T0);
                            _mm_prefetch((const char *)(q_params + (next << 1)), _MM_HINT_T0);
                        }
                        int64_t row = row_base + (idx64 ? idx64[k] : (int64_t)idx32[k]);
                        const uint8_t *qrow = q_data + (row << 4);
                        float scale = q_params[row << 1];
                        float bias = q_params[(row << 1) + 1];
                        if (__builtin_expect(rt_tbe_quant_row_wide(4, scale), 0)) {
                            _mm512_storeu_ps(dst, acc0);
                            _mm512_storeu_ps(dst + 16, acc1);
                            rt_tbe_quant_accum_wide(qrow, 32, 4, scale, bias, false, 1.0f, dst);
                            acc0 = _mm512_loadu_ps(dst);
                            acc1 = _mm512_loadu_ps(dst + 16);
                            continue;
                        }
                        __m512 vs = _mm512_set1_ps(scale);
                        __m512 vb = _mm512_set1_ps(bias);
                        __m128i packed = _mm_loadu_si128((const __m128i *)(const void *)qrow);
                        __m128i lo = _mm_and_si128(packed, mask0f);
                        __m128i hi = _mm_and_si128(_mm_srli_epi16(packed, 4), mask0f);
                        __m512 qf0 = _mm512_cvtepi32_ps(_mm512_cvtepu8_epi32(_mm_unpacklo_epi8(lo, hi)));
                        __m512 qf1 = _mm512_cvtepi32_ps(_mm512_cvtepu8_epi32(_mm_unpackhi_epi8(lo, hi)));
                        acc0 = _mm512_add_ps(acc0, _mm512_add_ps(_mm512_mul_ps(qf0, vs), vb));
                        acc1 = _mm512_add_ps(acc1, _mm512_add_ps(_mm512_mul_ps(qf1, vs), vb));
                    }
                    if (is_mean && (s1 - s0) > 1) {
                        __m512 vi = _mm512_set1_ps(1.0f / (float)(s1 - s0));
                        acc0 = _mm512_mul_ps(acc0, vi);
                        acc1 = _mm512_mul_ps(acc1, vi);
                    }
                    _mm512_storeu_ps(dst, acc0);
                    _mm512_storeu_ps(dst + 16, acc1);
                }
            }
        }
    }
}
#endif

#if defined(__AVX512F__)
/* Decode 16 codes exactly using the same bit arithmetic as the scalar codec. */
static inline __m512 rt_tbe_fp8_lanes(const uint8_t *q) {
    __m512i bytes = _mm512_cvtepu8_epi32(_mm_loadu_si128((const void *)q));
    __m512i mag = _mm512_and_si512(bytes, _mm512_set1_epi32(127));
    __m512i sign = _mm512_slli_epi32(_mm512_and_si512(bytes, _mm512_set1_epi32(128)), 24);
    __mmask16 sub = _mm512_cmplt_epu32_mask(mag, _mm512_set1_epi32(8));
    __mmask16 nan = _mm512_cmpeq_epi32_mask(mag, _mm512_set1_epi32(127));
    __m512i normal = _mm512_slli_epi32(_mm512_add_epi32(mag, _mm512_set1_epi32(960)), 20);
    __m512 tiny = _mm512_mul_ps(_mm512_cvtepi32_ps(mag), _mm512_set1_ps(0x1p-9f));
    normal = _mm512_mask_mov_epi32(normal, sub, _mm512_castps_si512(tiny));
    normal = _mm512_mask_mov_epi32(normal, nan, _mm512_set1_epi32(0x7fc00000));
    return _mm512_castsi512_ps(_mm512_or_si512(normal, sign));
}
#endif

/* FP8 has one scale per row and no bias. Accumulate in index order as on CUDA. */
static void rt_tbe_quant_bag(const RtTbeQuantFwdCtx *c, const int64_t *idx64, const int32_t *idx32,
                             int64_t row_base, int64_t s0, int64_t s1, int64_t pf_end, float *dst) {
#if defined(__clang__)
#pragma STDC FP_CONTRACT OFF
#endif
    if (c->bits != RT_TBE_FP8) {
        rt_tbe_quant_fwd_one_bag(c, idx64, idx32, row_base, s0, s1, pf_end, dst);
        return;
    }
    memset(dst, 0, (size_t)c->D * sizeof(float));
    for (int64_t k = s0; k < s1; ++k) {
        int64_t row = row_base + rt_tbe_idx_at(idx64, idx32, k);
        const uint8_t *src = c->q_data + row * c->D;
        float scale = c->q_params[row];
        float w = c->psw ? c->psw[k] : 1.0f;
        int64_t d = 0;
#if defined(__AVX512F__)
        __m512 vs = _mm512_set1_ps(scale), vw = _mm512_set1_ps(w);
        for (; d + 16 <= c->D; d += 16) {
            __m512 v = _mm512_mul_ps(rt_tbe_fp8_lanes(src + d), vs);
            if (c->psw) v = _mm512_mul_ps(v, vw);
            _mm512_storeu_ps(dst + d, _mm512_add_ps(_mm512_loadu_ps(dst + d), v));
        }
#endif
        for (; d < c->D; ++d) {
            float v = rt_fp8_decode(src[d]) * scale;
            if (c->psw) v *= w;
            dst[d] += v;
        }
    }
    if (c->mode == 1 && s1 - s0 > 1) {
        float inv = 1.0f / (float)(s1 - s0);
        for (int64_t d = 0; d < c->D; ++d) dst[d] *= inv;
    }
}

static void rt_tbe_quant_fwd_worker(void *vctx, int tid, int nthreads) {
    const RtTbeQuantFwdCtx *c = (const RtTbeQuantFwdCtx *)vctx;
    int64_t B = c->B, T = c->T, D = c->D;
    const int64_t *idx64 = (c->indices->dtype == DT_I64) ? (const int64_t *)c->indices->host_ptr : NULL;
    const int32_t *idx32 = (c->indices->dtype == DT_I32) ? (const int32_t *)c->indices->host_ptr : NULL;
    int64_t rng[2] = {0, 0};
    if (B >= (int64_t)nthreads) {
        (void)w7_tbe_partition_range(B, tid, nthreads, (uint8_t *)rng, 16);
#if defined(__AVX512F__)
        if (D == 32 && !c->psw && c->bits != RT_TBE_FP8) {
            rt_tbe_quant_fwd_d32_fast_avx512(c, rng[0], rng[1]);
            return;
        }
#endif
        for (int64_t t = 0; t < T; ++t) {
            int64_t row_base = rt_read_idx_elem(c->row_offs, t);
            int64_t tb_base = t * B;
            int64_t pf_end = c->pf_dist ? rt_read_idx_elem(c->bag_offs, tb_base + rng[1]) : 0;
            for (int64_t b = rng[0]; b < rng[1]; ++b) {
                int64_t tb_idx = tb_base + b;
                rt_tbe_quant_bag(c, idx64, idx32, row_base,
                                 rt_read_idx_elem(c->bag_offs, tb_idx),
                                 rt_read_idx_elem(c->bag_offs, tb_idx + 1),
                                 pf_end, c->out + (b * T + t) * D);
            }
        }
        return;
    }

    (void)w7_tbe_partition_range(T * B, tid, nthreads, (uint8_t *)rng, 16);
    for (int64_t out_idx = rng[0]; out_idx < rng[1]; ++out_idx) {
        int64_t b = out_idx / T;
        int64_t t = out_idx % T;
        int64_t tb_idx = t * B + b;
        /* Output order interleaves tables here, so look only within this bag. */
        rt_tbe_quant_bag(c, idx64, idx32, rt_read_idx_elem(c->row_offs, t),
                         rt_read_idx_elem(c->bag_offs, tb_idx),
                         rt_read_idx_elem(c->bag_offs, tb_idx + 1),
                         -1, c->out + (b * T + t) * D);
    }
}

static void rt_tbe_quant_fwd_worker_guarded(void *vctx, int tid, int nthreads) {
    RtTbeQuantFwdCtx *c = (RtTbeQuantFwdCtx *)vctx;
    RT_SIGBUS_TRY_BEGIN()
        rt_tbe_quant_fwd_worker(vctx, tid, nthreads);
    RT_SIGBUS_CATCH()
        atomic_store_explicit(&c->sigbus_hit, true, memory_order_relaxed);
    RT_SIGBUS_TRY_END()
}

static bool rt_op_tbe_quant_fwd(RtState *st, const RtSlot *q_data, const RtSlot *q_params,
                                const RtSlot *row_offs, const RtSlot *indices,
                                const RtSlot *bag_offs, const RtSlot *psw,
                                int64_t B, int64_t T, int64_t D, int bits, int mode,
                                uint64_t *out_h, char *errcode, char *errbuf, size_t errsz) {
    int64_t fl = (st->is_cuda ? 1 : 0) | (q_data ? 2 : 0) | ((q_data && q_data->is_cuda) ? 4 : 0) |
                 ((q_data && q_data->dtype == DT_U8) ? 8 : 0) | (q_params ? 16 : 0) |
                 ((q_params && q_params->is_cuda) ? 32 : 0) | ((q_params && q_params->dtype == DT_F32) ? 64 : 0);
    int64_t qn = q_data ? q_data->numel : 0;
    int64_t pn = q_params ? q_params->numel : 0;
    W7TbeQuantPlan pl = {0};
    int64_t pre = w7_tbe_plan_quant_fwd(fl, qn, pn, B, T, D, bits, mode, 0, 0,
                                        (uint8_t *)&pl, (int64_t)sizeof(pl));
    if (pre == 1) return TBE_ERR("ERR_INVALID_ARG", "CPU TBE_QUANT_FWD not supported on CUDA backend");
    if (pre == 2) return TBE_ERR("ERR_INVALID_ARG", "invalid TBE_QUANT_FWD args");
    if (pre == 3) return TBE_ERR("ERR_RANGE", "FP8 TBE expects W[R,D] and scale[R]");

    int64_t total_rows = 0, active_nnz = 0;
    if (!rt_tbe_validate_csr(row_offs, indices, bag_offs, psw, B, T,
                             &total_rows, &active_nnz, errcode, errbuf, errsz)) {
        return false;
    }
    if (w7_tbe_plan_quant_fwd(fl, qn, pn, B, T, D, bits, mode, total_rows, active_nnz,
                              (uint8_t *)&pl, (int64_t)sizeof(pl)) != 0) {
        return TBE_ERR("ERR_RANGE", "TBE_QUANT_FWD buffer size mismatch");
    }

    bool need_zero = (pl.out_numel == 0 || active_nnz == 0);
    int slot = rt_alloc_slot_ex(st, DT_F32, pl.out_numel, need_zero, out_h, errbuf, errsz);
    if (slot < 0) return rt_op_err(errcode, NULL, 0, "ERR_OOM", "");
    if (need_zero) return true;

    RtTbeQuantFwdCtx ctx = {
        (const uint8_t *)q_data->host_ptr, (const float *)q_params->host_ptr,
        row_offs, indices, bag_offs, psw ? (const float *)psw->host_ptr : NULL,
        (float *)st->slots[slot].host_ptr, B, T, D, pl.q_stride, bits, mode,
        rt_tbe_prefetch_distance(q_data->nbytes), false
    };
    atomic_init(&ctx.sigbus_hit, false);

    bool has_mmap = q_data->is_mmap || q_params->is_mmap || row_offs->is_mmap ||
                    indices->is_mmap || bag_offs->is_mmap || (psw && psw->is_mmap);
    if (has_mmap && !rt_sigbus_init()) {
        rt_free_slot_idx(st, slot);
        if (out_h) *out_h = 0;
        return TBE_ERR("ERR_IO", "TBE_QUANT_FWD failed to install SIGBUS guard");
    }

    int nt = rt_tbe_choose_threads(st, pl.work_elems, pl.tb, 8192, 4);
    rt_pool_run(&st->pool, nt, has_mmap ? rt_tbe_quant_fwd_worker_guarded : rt_tbe_quant_fwd_worker, &ctx);
    if (has_mmap && atomic_load_explicit(&ctx.sigbus_hit, memory_order_relaxed)) {
        rt_free_slot_idx(st, slot);
        if (out_h) *out_h = 0;
        return TBE_ERR("ERR_IO",
                       "TBE_QUANT_FWD mmap I/O error (SIGBUS: backing file truncated or unreadable)");
    }
    return true;
}

/* -------------------------------------------------------------------------
 * 5. Out-of-Core mmap-Backed TBE Tables (TBE_MMAP_OPEN)
 *    Maps a regular file directly into an RtSlot with zero heap copy,
 *    madvise(MADV_RANDOM), strict file-size/S_IFREG/overflow validation,
 *    posix_fallocate backing check for writable=1, scoped SIGBUS recovery,
 *    and msync(MS_SYNC) (when writable) + munmap on FREE / EPOCH_POP / shutdown.
 * ------------------------------------------------------------------------- */

static bool rt_op_tbe_mmap_open(RtState *st, const char *path, RtDtype dt,
                                int64_t numel, bool writable,
                                uint64_t *out_h, char *errcode, char *errbuf, size_t errsz) {
    static const char *const k_mm_msgs[5] = {
        NULL,
        "TBE_MMAP_OPEN not supported on CUDA backend",
        "invalid TBE_MMAP_OPEN args (require non-empty path, f32/bf16/f16/u8, numel > 0)",
        "TBE_MMAP_OPEN path contains control byte",
        "TBE_MMAP_OPEN byte size overflow or exceeds limit"
    };
    uint64_t nbytes_u = 0;
    int64_t vrc = w7_tbe_validate_mmap_open((const uint8_t *)path, path ? (int64_t)strlen(path) : 0,
                                            st->is_cuda ? 1 : 0, (int64_t)dt, numel,
                                            (int64_t)RT_MAX_SLOT_BYTES, (uint8_t *)&nbytes_u, 8);
    if (vrc != 0) return TBE_ERR("ERR_INVALID_ARG", (vrc >= 1 && vrc <= 4) ? k_mm_msgs[vrc] : k_mm_msgs[2]);
    size_t nbytes = (size_t)nbytes_u;

    int slot = st->free_slot_head ? st->free_slot_head : st->last_new_slot + 1;
    if (slot >= RT_MAX_SLOTS) return TBE_ERR("ERR_OOM", "slot table full");

    RtPathRef ref;
    const char *pcode = NULL, *pmsg = NULL;
    if (!rt_pg_resolve(st, path, writable, &ref, &pcode, &pmsg)) return TBE_ERR(pcode, pmsg);
    bool unsafe_path = ref.unsafe;
    int flags = (writable ? O_RDWR : O_RDONLY) | O_CLOEXEC | O_NONBLOCK | (unsafe_path ? 0 : O_NOFOLLOW);
    int fd = openat(ref.dirfd, ref.leaf, flags);
    rt_pg_release(&ref);
    if (fd < 0) return TBE_ERR("ERR_IO", "TBE_MMAP_OPEN failed to open file");

    struct stat sb;
    if (fstat(fd, &sb) != 0) {
        close(fd);
        return TBE_ERR("ERR_IO", "TBE_MMAP_OPEN fstat failed");
    }
    int64_t ssrc = w7_tbe_validate_mmap_stat(S_ISREG(sb.st_mode) ? 1 : 0, writable ? 1 : 0,
                                             unsafe_path ? 1 : 0, (int64_t)sb.st_uid, (int64_t)geteuid(),
                                             (int64_t)sb.st_size, (int64_t)nbytes);
    if (ssrc != 0) {
        close(fd);
        const char *m = (ssrc == 1) ? "TBE_MMAP_OPEN path is not a regular file"
                      : (ssrc == 2) ? RT_PG_MSG_REPLACE
                                    : "TBE_MMAP_OPEN file smaller than requested numel * dtype_size";
        return TBE_ERR("ERR_INVALID_ARG", m);
    }
    /* Ensure backing blocks are allocated for writable maps so sparse-hole
     * writes cannot fail later with ENOSPC/SIGBUS. */
    if (writable) {
        int fa = rt_posix_fallocate(fd, 0, (off_t)nbytes);
        if (fa != 0 && fa != EOPNOTSUPP && fa != EINVAL) {
            close(fd);
            return TBE_ERR("ERR_IO",
                           "TBE_MMAP_OPEN posix_fallocate failed (insufficient disk space or I/O error)");
        }
    }

    int prot = writable ? (PROT_READ | PROT_WRITE) : PROT_READ;
    void *ptr = mmap(NULL, nbytes, prot, MAP_SHARED, fd, 0);
    close(fd);
    if (ptr == MAP_FAILED) return TBE_ERR("ERR_IO", "TBE_MMAP_OPEN mmap failed");
    (void)madvise(ptr, nbytes, MADV_RANDOM);

    RtSlot *s = &st->slots[slot];
    if (st->free_slot_head) st->free_slot_head = s->next_free;
    else st->last_new_slot = slot;
    s->gen = rt_advance_gen(s->gen == 0 ? st->handle_seed : s->gen);
    s->in_use = true;
    s->epoch = st->epoch_depth;
    s->dtype = dt;
    s->numel = numel;
    s->nbytes = nbytes;
    s->alloc_bytes = nbytes;
    s->is_cuda = false;
    s->is_kv_pool = false;
    s->is_vocab = false;
    s->arena_owned = false;
    s->is_mmap = true;
    s->mmap_writable = writable;
    s->host_ptr = ptr;
    s->dev_ptr = 0;
    st->active_handles++;
    st->active_mmap_handles++;
    st->active_bytes += nbytes;
    if (st->active_bytes > st->peak_bytes) st->peak_bytes = st->active_bytes;
    if (out_h) *out_h = rt_make_handle(slot, s->gen);
    return true;
}

#if defined(__clang__)
#pragma float_control(pop)
#elif defined(__GNUC__)
#pragma GCC pop_options
#endif

#undef TBE_ERR
#endif /* ALIEN_ML_RT_TBE_OPS_H */
