#ifndef ALIEN_ML_RT_DYN_EMB_H
#define ALIEN_ML_RT_DYN_EMB_H

#include "rt_tbe_ops.h"
#include <stddef.h>

/* -------------------------------------------------------------------------
 * Collisionless Dynamic Hash-Table Embedding Engine (thin C shell)
 *
 * All hash-table probing/Knuth backward-shift delete, O(1) LRU, O(log N) LFU,
 * create-sizing overflow checks, bag offset validation, backward active-slot
 * deduplication, and Philox-4x32-10 IEEE-754 RNE f32/bf16 row initialization
 * live in freestanding Typed Alien-S (ext/ml/kernels/rt_dyn_emb_leaves.aln).
 * ------------------------------------------------------------------------- */

#define RT_DYN_EMB_MAX_TABLES 63
#define RT_DYN_EMB_MAX_ROWS ((int64_t)(1LL << 29))
#define RT_DYN_EMB_MAX_DIM 65536
#define RT_DYN_EMB_GEN_SHIFT (RT_HANDLE_SLOT_BITS + 6)
#define RT_DYN_EMB_GEN_MASK ((UINT64_C(1) << (59 - RT_DYN_EMB_GEN_SHIFT)) - 1)

enum { RT_DYN_EVICT_LRU = 0, RT_DYN_EVICT_LFU = 1 };

/* Pinned flat layout matching struct-layout DeState in rt_dyn_emb_leaves.aln. */
typedef struct {
    int64_t max_rows, dim, dtype, evict_policy;
    uint64_t seed;
    int64_t init_scale_u32, size;
    uint64_t clock_tick, ht_cap, ht_mask;
    int64_t lru_head, lru_tail, heap_size;
    uint64_t hits, misses, inserts, evictions;
    int64_t off_row_acc, off_slot_keys, off_slot_freq, off_slot_tick;
    int64_t off_ht_keys, off_ht_slots, off_evict_a, off_evict_b;
    int64_t meta_bytes, w_bytes, w_alloc, total_bytes;
} RtDynEmbState;

/* Pinned flat layout matching struct-layout DeDedupHdr in rt_dyn_emb_leaves.aln. */
typedef struct {
    int64_t ht_cap, ht_mask, cap_act, n_act;
    int64_t off_ht_k, off_ht_v, off_active_slots, slab_bytes, grad_elems;
} RtDynEmbDedupHdr;

_Static_assert(sizeof(RtDynEmbState) == 232, "RtDynEmbState size must match DeState");
_Static_assert(offsetof(RtDynEmbState, max_rows) == 0 && offsetof(RtDynEmbState, dim) == 8 &&
               offsetof(RtDynEmbState, dtype) == 16 && offsetof(RtDynEmbState, evict_policy) == 24 &&
               offsetof(RtDynEmbState, seed) == 32 && offsetof(RtDynEmbState, init_scale_u32) == 40 &&
               offsetof(RtDynEmbState, size) == 48 && offsetof(RtDynEmbState, clock_tick) == 56 &&
               offsetof(RtDynEmbState, ht_cap) == 64 && offsetof(RtDynEmbState, ht_mask) == 72 &&
               offsetof(RtDynEmbState, lru_head) == 80 && offsetof(RtDynEmbState, lru_tail) == 88 &&
               offsetof(RtDynEmbState, heap_size) == 96 && offsetof(RtDynEmbState, hits) == 104 &&
               offsetof(RtDynEmbState, misses) == 112 && offsetof(RtDynEmbState, inserts) == 120 &&
               offsetof(RtDynEmbState, evictions) == 128 && offsetof(RtDynEmbState, off_row_acc) == 136 &&
               offsetof(RtDynEmbState, off_slot_keys) == 144 && offsetof(RtDynEmbState, off_ht_keys) == 168 &&
               offsetof(RtDynEmbState, off_evict_a) == 184 && offsetof(RtDynEmbState, meta_bytes) == 200 &&
               offsetof(RtDynEmbState, total_bytes) == 224,
               "RtDynEmbState field offsets must match DeState");
_Static_assert(sizeof(RtDynEmbDedupHdr) == 72 && offsetof(RtDynEmbDedupHdr, off_ht_k) == 32 &&
               offsetof(RtDynEmbDedupHdr, off_active_slots) == 48 && offsetof(RtDynEmbDedupHdr, grad_elems) == 64,
               "RtDynEmbDedupHdr layout must match DeDedupHdr");

#ifdef ALIEN_ML_HAVE_PARQUET_DYNEMB_LEAVES
extern int64_t de_as_plan_create(uint8_t *st, int64_t st_len, int64_t max_slot_bytes);
extern int64_t de_as_init_meta(const uint8_t *st, int64_t st_len, uint8_t *meta, int64_t meta_len);
extern int64_t de_as_bwd_plan(const uint8_t *st, int64_t st_len, uint8_t *hdr, int64_t hdr_len, int64_t nnz);
extern int64_t de_as_ht_find(const uint8_t *st, int64_t st_len, const uint8_t *meta, int64_t meta_len, int64_t key);
extern int64_t de_as_lookup_step(uint8_t *st, int64_t st_len, uint8_t *meta, int64_t meta_len, int64_t key, int64_t ins);
extern int64_t de_as_import_step(uint8_t *st, int64_t st_len, uint8_t *meta, int64_t meta_len, int64_t key);
extern int64_t de_as_validate_bags(const uint8_t *offs, int64_t offs_len, int64_t ids_numel, int64_t is_i64, uint8_t *out, int64_t out_len);
extern int64_t de_as_bwd_dedup_insert(uint8_t *hdr, int64_t hdr_len, uint8_t *slab, int64_t slab_len, int64_t slot);
extern int64_t de_as_init_row(const uint8_t *st, int64_t st_len, uint8_t *weights, int64_t w_len, int64_t slot, int64_t key);
#else
static inline int64_t de_as_plan_create(uint8_t *a, int64_t b, int64_t c) { (void)a; (void)b; (void)c; return -1; }
static inline int64_t de_as_init_meta(const uint8_t *a, int64_t b, uint8_t *c, int64_t d) { (void)a; (void)b; (void)c; (void)d; return -1; }
static inline int64_t de_as_bwd_plan(const uint8_t *a, int64_t b, uint8_t *c, int64_t d, int64_t e) { (void)a; (void)b; (void)c; (void)d; (void)e; return -1; }
static inline int64_t de_as_ht_find(const uint8_t *a, int64_t b, const uint8_t *c, int64_t d, int64_t e) { (void)a; (void)b; (void)c; (void)d; (void)e; return -1; }
static inline int64_t de_as_lookup_step(uint8_t *a, int64_t b, uint8_t *c, int64_t d, int64_t e, int64_t f) { (void)a; (void)b; (void)c; (void)d; (void)e; (void)f; return -2; }
static inline int64_t de_as_import_step(uint8_t *a, int64_t b, uint8_t *c, int64_t d, int64_t e) { (void)a; (void)b; (void)c; (void)d; (void)e; return -1; }
static inline int64_t de_as_validate_bags(const uint8_t *a, int64_t b, int64_t c, int64_t d, uint8_t *e, int64_t f) { (void)a; (void)b; (void)c; (void)d; (void)e; (void)f; return -1; }
static inline int64_t de_as_bwd_dedup_insert(uint8_t *a, int64_t b, uint8_t *c, int64_t d, int64_t e) { (void)a; (void)b; (void)c; (void)d; (void)e; return -1; }
static inline int64_t de_as_init_row(const uint8_t *a, int64_t b, uint8_t *c, int64_t d, int64_t e, int64_t f) { (void)a; (void)b; (void)c; (void)d; (void)e; (void)f; return -1; }
#endif

typedef struct {
    bool in_use;
    uint64_t gen;
    int epoch;
    RtDtype dtype;
    RtDynEmbState s;
    void *weights;
    uint8_t *meta_slab;
    const void *owner;
} RtDynEmb;

static RtDynEmb g_dyn_emb[RT_DYN_EMB_MAX_TABLES];

static inline uint64_t rt_dyn_emb_advance_gen(uint64_t gen) {
    gen = (gen + 1u) & RT_DYN_EMB_GEN_MASK;
    return gen == 0u ? 1u : gen;
}
static inline uint64_t rt_dyn_emb_make_handle(int idx, uint64_t gen) {
    return (gen << RT_DYN_EMB_GEN_SHIFT) | ((uint64_t)(idx + 1) << RT_HANDLE_SLOT_BITS);
}
static inline bool rt_dyn_emb_is_handle_shape(uint64_t h) {
    if ((h & (uint64_t)(RT_MAX_SLOTS - 1)) != 0u) return false;
    uint64_t idx1 = (h >> RT_HANDLE_SLOT_BITS) & 0x3Fu;
    return idx1 >= 1u && idx1 <= (uint64_t)RT_DYN_EMB_MAX_TABLES && (h >> RT_DYN_EMB_GEN_SHIFT) != 0u;
}
static inline RtDynEmb *rt_dyn_emb_lookup(uint64_t h) {
    if (!rt_dyn_emb_is_handle_shape(h)) return NULL;
    int idx = (int)(((h >> RT_HANDLE_SLOT_BITS) & 0x3Fu) - 1u);
    RtDynEmb *e = &g_dyn_emb[idx];
    return (e->in_use && e->gen == (h >> RT_DYN_EMB_GEN_SHIFT) && e->owner == g_rt_reg_owner) ? e : NULL;
}
static inline bool rt_dyn_emb_is_valid(const RtState *st, uint64_t h) { (void)st; return rt_dyn_emb_lookup(h) != NULL; }

static void rt_dyn_emb_free_entry(RtDynEmb *e) {
    if (!e || !e->in_use) return;
    free(e->weights);
    free(e->meta_slab);
    uint64_t next_gen = rt_dyn_emb_advance_gen(e->gen);
    memset(e, 0, sizeof(*e));
    e->gen = next_gen;
}
static bool rt_dyn_emb_try_free(RtState *st, uint64_t h) {
    (void)st;
    RtDynEmb *e = rt_dyn_emb_lookup(h);
    if (!e) return false;
    rt_dyn_emb_free_entry(e);
    return true;
}
static bool rt_dyn_emb_epoch_keep(RtState *st, uint64_t h) {
    (void)st;
    RtDynEmb *e = rt_dyn_emb_lookup(h);
    if (!e) return false;
    e->epoch = 0;
    return true;
}
static void rt_dyn_emb_epoch_promote(RtState *st, uint64_t h, int cur_epoch) {
    RtDynEmb *e = rt_dyn_emb_lookup(h);
    if (e && e->epoch == cur_epoch) e->epoch = st->epoch_depth;
}
static int rt_dyn_emb_epoch_sweep(RtState *st, int cur_epoch) {
    (void)st;
    int freed = 0;
    for (int i = 0; i < RT_DYN_EMB_MAX_TABLES; ++i)
        if (g_dyn_emb[i].in_use && g_dyn_emb[i].owner == g_rt_reg_owner && g_dyn_emb[i].epoch >= cur_epoch) {
            rt_dyn_emb_free_entry(&g_dyn_emb[i]);
            freed++;
        }
    return freed;
}
static void rt_dyn_emb_release_all(void) {
    for (int i = 0; i < RT_DYN_EMB_MAX_TABLES; ++i) if (g_dyn_emb[i].in_use) rt_dyn_emb_free_entry(&g_dyn_emb[i]);
}
static void rt_dyn_emb_release_owner(const void *owner) {
    for (int i = 0; i < RT_DYN_EMB_MAX_TABLES; ++i)
        if (g_dyn_emb[i].in_use && g_dyn_emb[i].owner == owner) rt_dyn_emb_free_entry(&g_dyn_emb[i]);
}
static int rt_dyn_emb_active_count(void) {
    int count = 0;
    for (int i = 0; i < RT_DYN_EMB_MAX_TABLES; ++i)
        if (g_dyn_emb[i].in_use && g_dyn_emb[i].owner == g_rt_reg_owner) count++;
    return count;
}
static size_t rt_dyn_emb_active_bytes(void) {
    size_t total = 0;
    for (int i = 0; i < RT_DYN_EMB_MAX_TABLES; ++i)
        if (g_dyn_emb[i].in_use && g_dyn_emb[i].owner == g_rt_reg_owner) total += (size_t)g_dyn_emb[i].s.total_bytes;
    return total;
}

static inline int32_t rt_dyn_emb_step_and_init(RtDynEmb *e, int64_t key, bool insert_missing) {
    int64_t r = de_as_lookup_step((uint8_t *)&e->s, (int64_t)sizeof(e->s), e->meta_slab, e->s.meta_bytes,
                                  key, insert_missing ? 1 : 0);
    if (r < 0) return -1;
    int32_t sl = (int32_t)(r >> 1);
    if (r & 1) (void)de_as_init_row((const uint8_t *)&e->s, (int64_t)sizeof(e->s),
                                    (uint8_t *)e->weights, e->s.w_bytes, (int64_t)sl, key);
    return sl;
}

static bool rt_op_dyn_emb_create(RtState *st, int64_t max_rows, int64_t dim,
                                 RtDtype dtype, int evict_policy, double init_scale, uint64_t seed,
                                 uint64_t *out_h, char *errcode, char *errbuf, size_t errsz) {
    if (st->is_cuda) return rt_op_err(errcode, errbuf, errsz, "ERR_INVALID_ARG", "DYN_EMB_CREATE not supported on CUDA backend");
    if ((dtype != DT_F32 && dtype != DT_BF16) || !isfinite(init_scale) || init_scale < 0.0 || init_scale > (double)FLT_MAX)
        return rt_op_err(errcode, errbuf, errsz, "ERR_INVALID_ARG", "invalid DYN_EMB_CREATE args");
    RtDynEmbState s;
    memset(&s, 0, sizeof(s));
    s.max_rows = max_rows;
    s.dim = dim;
    s.dtype = (dtype == DT_F32) ? 0 : 1;
    s.evict_policy = evict_policy;
    s.seed = seed;
    float scf = (float)init_scale;
    uint32_t sc_bits = 0;
    memcpy(&sc_bits, &scf, 4);
    s.init_scale_u32 = (int64_t)sc_bits;
    int64_t pr = de_as_plan_create((uint8_t *)&s, (int64_t)sizeof(s), (int64_t)RT_MAX_SLOT_BYTES);
    if (pr == -1) return rt_op_err(errcode, errbuf, errsz, "ERR_INVALID_ARG", "invalid DYN_EMB_CREATE args");
    if (pr != 0) return rt_op_err(errcode, errbuf, errsz, "ERR_RANGE", "DYN_EMB_CREATE table bytes overflow");

    int free_idx = -1;
    for (int i = 0; i < RT_DYN_EMB_MAX_TABLES; ++i) if (!g_dyn_emb[i].in_use) { free_idx = i; break; }
    if (free_idx < 0) return rt_op_err(errcode, errbuf, errsz, "ERR_OOM", "dynamic embedding table limit reached");

    void *weights = NULL;
    if (posix_memalign(&weights, 64, (size_t)s.w_alloc) != 0)
        return rt_op_err(errcode, errbuf, errsz, "ERR_OOM", "DYN_EMB_CREATE weights OOM");
    memset(weights, 0, (size_t)s.w_bytes);
    uint8_t *meta_slab = (uint8_t *)calloc(1, (size_t)s.meta_bytes);
    if (!meta_slab) { free(weights); return rt_op_err(errcode, errbuf, errsz, "ERR_OOM", "DYN_EMB_CREATE metadata OOM"); }
    if (de_as_init_meta((const uint8_t *)&s, (int64_t)sizeof(s), meta_slab, s.meta_bytes) != 0) {
        free(weights); free(meta_slab);
        return rt_op_err(errcode, errbuf, errsz, "ERR_INVALID_ARG", "DYN_EMB_CREATE leaf init failed");
    }

    RtDynEmb *e = &g_dyn_emb[free_idx];
    uint64_t next_gen = rt_dyn_emb_advance_gen(e->gen == 0u ? (st->handle_seed & RT_DYN_EMB_GEN_MASK) : e->gen);
    memset(e, 0, sizeof(*e));
    e->in_use = true;
    e->owner = g_rt_reg_owner;
    e->gen = next_gen;
    e->epoch = st->epoch_depth;
    e->dtype = dtype;
    e->s = s;
    e->weights = weights;
    e->meta_slab = meta_slab;
    size_t combined_bytes = st->active_bytes + rt_dyn_emb_active_bytes();
    if (combined_bytes > st->peak_bytes) st->peak_bytes = combined_bytes;
    *out_h = rt_dyn_emb_make_handle(free_idx, e->gen);
    return true;
}

static bool rt_dyn_emb_validate_bags(const RtSlot *ids, const RtSlot *offsets,
                                     int64_t *out_B, int64_t *out_off0, int64_t *out_nnz,
                                     char *errcode, char *errbuf, size_t errsz) {
    if (!ids || !offsets) return rt_op_err(errcode, errbuf, errsz, "ERR_STALE_HANDLE", "stale DYN_EMB ids/offsets handle");
    if (ids->is_cuda || offsets->is_cuda) return rt_op_err(errcode, errbuf, errsz, "ERR_INVALID_ARG", "DYN_EMB requires CPU tensors");
    if (!rt_tbe_is_idx_dtype(ids->dtype) || !rt_tbe_is_idx_dtype(offsets->dtype))
        return rt_op_err(errcode, errbuf, errsz, "ERR_INVALID_ARG", "DYN_EMB ids/offsets must be i64 or i32");
    int64_t is_i64 = (offsets->dtype == DT_I64) ? 1 : 0;
    int64_t obytes = offsets->numel * (is_i64 ? 8 : 4);
    int64_t res[3] = {0, 0, 0};
    if (offsets->numel < 1 ||
        de_as_validate_bags((const uint8_t *)offsets->host_ptr, obytes, ids->numel, is_i64,
                            (uint8_t *)res, (int64_t)sizeof(res)) != 0)
        return rt_op_err(errcode, errbuf, errsz, "ERR_RANGE", "DYN_EMB offsets non-monotonic or out of range");
    *out_B = res[0]; *out_off0 = res[1]; *out_nnz = res[2];
    return true;
}

static inline void rt_dyn_emb_accum_row(float *dst, const void *weights, RtDtype dtype, int32_t slot, int64_t D) {
#if defined(__clang__)
#pragma STDC FP_CONTRACT OFF
#endif
    if (dtype == DT_F32) { rt_tbe_accum_grad(dst, (const float *)weights + (int64_t)slot * D, D, 1.0f); return; }
    const uint16_t *src = (const uint16_t *)weights + (int64_t)slot * D;
    int64_t d = 0;
#if defined(__AVX512F__)
    for (; d + 16 <= D; d += 16)
        _mm512_storeu_ps(dst + d, _mm512_add_ps(_mm512_loadu_ps(dst + d), rt_avx512_load_bf16_as_f32(src + d)));
#endif
    for (; d < D; ++d) dst[d] += rt_bf16_to_f32(src[d]);
}

static inline void rt_dyn_emb_scale_row(float *dst, int64_t D, float inv) {
#if defined(__clang__)
#pragma STDC FP_CONTRACT OFF
#endif
    int64_t d = 0;
#if defined(__AVX512F__)
    __m512 vi = _mm512_set1_ps(inv);
    for (; d + 16 <= D; d += 16) _mm512_storeu_ps(dst + d, _mm512_mul_ps(_mm512_loadu_ps(dst + d), vi));
#endif
    for (; d < D; ++d) dst[d] *= inv;
}

typedef struct {
    const void *weights;
    RtDtype dtype;
    const int32_t *resolved;
    const RtSlot *offsets;
    float *out;
    int64_t B, D, off0;
    int mode, pf_dist;
} RtDynEmbGatherCtx;

static void rt_dyn_emb_gather_worker(void *vctx, int tid, int nthreads) {
    const RtDynEmbGatherCtx *c = (const RtDynEmbGatherCtx *)vctx;
    int64_t B = c->B, D = c->D, q = B / nthreads, rem = B % nthreads;
    int64_t b0 = (int64_t)tid * q + ((int64_t)tid < rem ? (int64_t)tid : rem);
    int64_t b1 = b0 + q + ((int64_t)tid < rem ? 1 : 0);
    int64_t row_bytes = D * (c->dtype == DT_F32 ? 4 : 2);
    int64_t pf_stop = c->pf_dist > 0 ? (rt_read_idx_elem(c->offsets, b1) - c->off0 - c->pf_dist) : 0;
    for (int64_t b = b0; b < b1; ++b) {
        int64_t s0 = rt_read_idx_elem(c->offsets, b) - c->off0;
        int64_t s1 = rt_read_idx_elem(c->offsets, b + 1) - c->off0;
        float *dst = c->out + b * D;
        memset(dst, 0, (size_t)D * sizeof(float));
        if (s0 >= s1) continue;
        for (int64_t k = s0; k < s1; ++k) {
            if (k < pf_stop && c->resolved[k + c->pf_dist] >= 0)
                rt_tbe_prefetch_row((const uint8_t *)c->weights + (int64_t)c->resolved[k + c->pf_dist] * row_bytes, row_bytes);
            if (c->resolved[k] >= 0) rt_dyn_emb_accum_row(dst, c->weights, c->dtype, c->resolved[k], D);
        }
        if (c->mode == 1 && (s1 - s0) > 1) rt_dyn_emb_scale_row(dst, D, 1.0f / (float)(s1 - s0));
    }
}

static bool rt_op_dyn_emb_lookup(RtState *st, RtDynEmb *e, const RtSlot *ids, const RtSlot *offsets,
                                 int mode, bool insert_missing, uint64_t *out_h,
                                 char *errcode, char *errbuf, size_t errsz) {
    if (!e || (mode != 0 && mode != 1)) return rt_op_err(errcode, errbuf, errsz, "ERR_INVALID_ARG", "invalid DYN_EMB_LOOKUP args");
    int64_t B = 0, off0 = 0, nnz = 0;
    if (!rt_dyn_emb_validate_bags(ids, offsets, &B, &off0, &nnz, errcode, errbuf, errsz)) return false;
    int64_t D = e->s.dim, out_numel = 0;
    if (__builtin_mul_overflow(B, D, &out_numel)) return rt_op_err(errcode, errbuf, errsz, "ERR_RANGE", "DYN_EMB_LOOKUP output overflow");
    bool need_zero = (out_numel == 0 || nnz == 0);
    int out_slot = rt_alloc_slot_ex(st, DT_F32, out_numel, need_zero, out_h, errbuf, errsz);
    if (out_slot < 0) return rt_op_err(errcode, NULL, 0, "ERR_OOM", "");
    if (need_zero) return true;

    float *out = (float *)st->slots[out_slot].host_ptr;
    const int64_t *idx64 = (ids->dtype == DT_I64) ? (const int64_t *)ids->host_ptr : NULL;
    const int32_t *idx32 = (ids->dtype == DT_I32) ? (const int32_t *)ids->host_ptr : NULL;
    int64_t work_elems = 0;
    if (__builtin_mul_overflow(nnz, D, &work_elems)) work_elems = INT64_MAX;
    if ((!insert_missing || (e->s.size <= e->s.max_rows - nnz)) && B >= 4 && work_elems >= 8192) {
        int32_t *resolved = (int32_t *)malloc((size_t)nnz * sizeof(int32_t));
        if (resolved) {
            for (int64_t i = 0; i < nnz; ++i)
                resolved[i] = rt_dyn_emb_step_and_init(e, rt_tbe_idx_at(idx64, idx32, off0 + i), insert_missing);
            RtDynEmbGatherCtx gctx = {e->weights, e->dtype, resolved, offsets, out, B, D, off0, mode,
                                      rt_tbe_prefetch_distance((size_t)e->s.w_bytes)};
            rt_pool_run(&st->pool, rt_tbe_choose_threads(st, work_elems, B, 8192, 4), rt_dyn_emb_gather_worker, &gctx);
            free(resolved);
            return true;
        }
    }
    for (int64_t b = 0; b < B; ++b) {
        int64_t s0 = rt_read_idx_elem(offsets, b), s1 = rt_read_idx_elem(offsets, b + 1);
        float *dst = out + b * D;
        memset(dst, 0, (size_t)D * sizeof(float));
        if (s0 >= s1) continue;
        for (int64_t k = s0; k < s1; ++k) {
            int32_t sl = rt_dyn_emb_step_and_init(e, rt_tbe_idx_at(idx64, idx32, k), insert_missing);
            if (sl >= 0) rt_dyn_emb_accum_row(dst, e->weights, e->dtype, sl, D);
        }
        if (mode == 1 && (s1 - s0) > 1) rt_dyn_emb_scale_row(dst, D, 1.0f / (float)(s1 - s0));
    }
    return true;
}

static bool rt_op_dyn_emb_bwd_adagrad(RtState *st, RtDynEmb *e, const RtSlot *dout,
                                      const RtSlot *ids, const RtSlot *offsets,
                                      double lr, double eps, double wd, int mode, int64_t *out_active,
                                      char *errcode, char *errbuf, size_t errsz) {
    (void)st;
    if (!dout) return rt_op_err(errcode, errbuf, errsz, "ERR_STALE_HANDLE", "stale DYN_EMB dout handle");
    if (!e || dout->is_cuda || dout->dtype != DT_F32 || (mode != 0 && mode != 1) ||
        !isfinite(lr) || lr < 0.0 || lr > (double)FLT_MAX ||
        !isfinite(eps) || eps <= 0.0 || eps > (double)FLT_MAX ||
        !isfinite(wd) || wd < 0.0 || wd > (double)FLT_MAX)
        return rt_op_err(errcode, errbuf, errsz, "ERR_INVALID_ARG", "invalid DYN_EMB_BWD_ADAGRAD args");
    float lrf = (float)lr, epsf = (float)eps, wdf = (float)wd;
    if (!isfinite(lrf) || lrf < 0.0f || !isfinite(epsf) || epsf <= 0.0f || !isfinite(wdf) || wdf < 0.0f)
        return rt_op_err(errcode, errbuf, errsz, "ERR_INVALID_ARG", "invalid narrowed DYN_EMB_BWD_ADAGRAD args");

    int64_t B = 0, off0 = 0, nnz = 0;
    if (!rt_dyn_emb_validate_bags(ids, offsets, &B, &off0, &nnz, errcode, errbuf, errsz)) return false;
    int64_t D = e->s.dim, dout_need = 0;
    if (__builtin_mul_overflow(B, D, &dout_need) || dout->numel < dout_need)
        return rt_op_err(errcode, errbuf, errsz, "ERR_RANGE", "DYN_EMB_BWD_ADAGRAD dout size mismatch");
    if (nnz == 0 || B == 0 || e->s.size == 0) { if (out_active) *out_active = 0; return true; }

    RtDynEmbDedupHdr dh;
    memset(&dh, 0, sizeof(dh));
    if (de_as_bwd_plan((const uint8_t *)&e->s, (int64_t)sizeof(e->s), (uint8_t *)&dh, (int64_t)sizeof(dh), nnz) != 0)
        return rt_op_err(errcode, errbuf, errsz, "ERR_OOM", "DYN_EMB_BWD_ADAGRAD active scratch overflow");
    uint8_t *dslab = (uint8_t *)malloc((size_t)dh.slab_bytes);
    float *active_grads = (float *)malloc((size_t)dh.grad_elems * sizeof(float));
    float *wf32 = (e->dtype != DT_F32 && D > 256) ? (float *)malloc((size_t)D * sizeof(float)) : NULL;
    if (!dslab || !active_grads || (e->dtype != DT_F32 && D > 256 && !wf32)) {
        free(dslab); free(active_grads); free(wf32);
        return rt_op_err(errcode, errbuf, errsz, "ERR_OOM", "DYN_EMB_BWD_ADAGRAD scratch OOM");
    }
    memset(dslab, 0xFF, (size_t)dh.ht_cap * 4u);

    const float *dout_p = (const float *)dout->host_ptr;
    const int64_t *idx64 = (ids->dtype == DT_I64) ? (const int64_t *)ids->host_ptr : NULL;
    const int32_t *idx32 = (ids->dtype == DT_I32) ? (const int32_t *)ids->host_ptr : NULL;
    for (int64_t b = 0; b < B; ++b) {
        int64_t s0 = rt_read_idx_elem(offsets, b), s1 = rt_read_idx_elem(offsets, b + 1);
        if (s0 >= s1) continue;
        const float *gsrc = dout_p + b * D;
        float inv_cnt = (mode == 1) ? (1.0f / (float)(s1 - s0)) : 1.0f;
        for (int64_t k = s0; k < s1; ++k) {
            int64_t sl = de_as_ht_find((const uint8_t *)&e->s, (int64_t)sizeof(e->s),
                                       e->meta_slab, e->s.meta_bytes, rt_tbe_idx_at(idx64, idx32, k));
            if (sl < 0) continue;
            int64_t dr = de_as_bwd_dedup_insert((uint8_t *)&dh, (int64_t)sizeof(dh), dslab, dh.slab_bytes, sl);
            if (dr < 0) continue;
            int64_t act_idx = dr >> 1;
            if (dr & 1) memset(active_grads + act_idx * D, 0, (size_t)D * sizeof(float));
            rt_tbe_accum_grad(active_grads + act_idx * D, gsrc, D, inv_cnt);
        }
    }
    float *row_acc = (float *)(void *)(e->meta_slab + e->s.off_row_acc);
    const int32_t *active_slots = (const int32_t *)(const void *)(dslab + dh.off_active_slots);
    float inv_d = 1.0f / (float)D;
    for (int64_t u = 0; u < dh.n_act; ++u) {
        int32_t sl = active_slots[u];
        rt_tbe_adagrad_update_row_ex(e->weights, e->dtype, (int64_t)sl, &row_acc[sl],
                                     active_grads + u * D, wf32, D, lrf, epsf, wdf, inv_d, 0, 0u, 0u);
    }
    free(dslab); free(active_grads); free(wf32);
    if (out_active) *out_active = dh.n_act;
    return true;
}

static bool rt_op_dyn_emb_export(RtState *st, const RtDynEmb *e, uint64_t *out_keys_h, uint64_t *out_w_h,
                                 char *errcode, char *errbuf, size_t errsz) {
    if (st->is_cuda || !e) return rt_op_err(errcode, errbuf, errsz, "ERR_INVALID_ARG", "invalid DYN_EMB_EXPORT args");
    int64_t n = e->s.size, w_numel = 0;
    if (__builtin_mul_overflow(n, e->s.dim, &w_numel)) return rt_op_err(errcode, errbuf, errsz, "ERR_RANGE", "DYN_EMB_EXPORT overflow");
    int ks = rt_alloc_slot_ex(st, DT_I64, n, false, out_keys_h, errbuf, errsz);
    if (ks < 0) return rt_op_err(errcode, NULL, 0, "ERR_OOM", "");
    int ws = rt_alloc_slot_ex(st, e->dtype, w_numel, false, out_w_h, errbuf, errsz);
    if (ws < 0) { rt_free_slot_idx(st, ks); *out_keys_h = 0; return rt_op_err(errcode, NULL, 0, "ERR_OOM", ""); }
    if (n > 0) {
        memcpy(st->slots[ks].host_ptr, e->meta_slab + e->s.off_slot_keys, (size_t)n * sizeof(int64_t));
        memcpy(st->slots[ws].host_ptr, e->weights, (size_t)w_numel * rt_dtype_size(e->dtype));
    }
    return true;
}

static bool rt_op_dyn_emb_import(RtState *st, RtDynEmb *e, const RtSlot *keys, const RtSlot *weights,
                                 int64_t *out_imported, char *errcode, char *errbuf, size_t errsz) {
    (void)st;
    if (!keys || !weights) return rt_op_err(errcode, errbuf, errsz, "ERR_STALE_HANDLE", "stale DYN_EMB_IMPORT keys/weights handle");
    if (!e || keys->is_cuda || weights->is_cuda || !rt_tbe_is_idx_dtype(keys->dtype) || weights->dtype != e->dtype)
        return rt_op_err(errcode, errbuf, errsz, "ERR_INVALID_ARG", "DYN_EMB_IMPORT requires CPU i64/i32 keys and matching-dtype weights");
    int64_t n = keys->numel, w_need = 0;
    if (__builtin_mul_overflow(n, e->s.dim, &w_need) || weights->numel < w_need)
        return rt_op_err(errcode, errbuf, errsz, "ERR_RANGE", "DYN_EMB_IMPORT weights too small");
    size_t row_bytes = (size_t)e->s.dim * rt_dtype_size(e->dtype);
    const uint8_t *src_bytes = (const uint8_t *)weights->host_ptr;
    uint8_t *dst_bytes = (uint8_t *)e->weights;
    const int64_t *k64 = (keys->dtype == DT_I64) ? (const int64_t *)keys->host_ptr : NULL;
    const int32_t *k32 = (keys->dtype == DT_I32) ? (const int32_t *)keys->host_ptr : NULL;
    for (int64_t i = 0; i < n; ++i) {
        int64_t sl = de_as_import_step((uint8_t *)&e->s, (int64_t)sizeof(e->s), e->meta_slab, e->s.meta_bytes,
                                       rt_tbe_idx_at(k64, k32, i));
        if (sl < 0) return rt_op_err(errcode, errbuf, errsz, "ERR_INVALID_ARG", "DYN_EMB_IMPORT leaf error");
        memcpy(dst_bytes + (size_t)sl * row_bytes, src_bytes + (size_t)i * row_bytes, row_bytes);
    }
    if (out_imported) *out_imported = n;
    return true;
}

static RtDynEmb *rt_de_lookup_or_err(uint64_t h, char *errcode, char *errbuf, size_t errsz) {
    RtDynEmb *e = rt_dyn_emb_lookup(h);
    if (!e) rt_op_errf(errcode, errbuf, errsz, "ERR_STALE_HANDLE", "stale DYN_EMB handle");
    return e;
}

RT_NOINLINE static int rt_dyn_emb_try_dispatch(RtState *st, const char *verb, char **toks, int ntoks,
                                               char *payload, size_t payload_sz,
                                               char *errcode, char *errbuf, size_t errsz) {
    if (strncmp(verb, "DYN_EMB_", 8) != 0) return 0;
    const char *op = verb + 8;
    if (strcmp(op, "CREATE") == 0) {
        if (ntoks != 9) { rt_op_errf(errcode, errbuf, errsz, "ERR_PARSE", "DYN_EMB_CREATE expects 6 args: <max_rows> <dim> <dtype> <evict_policy> <init_scale> <seed>"); return -1; }
        int64_t max_rows = 0, dim = 0; RtDtype dt; int policy = -1; AlienArg scale_a; uint64_t seed = 0, h = 0;
        if (!rt_parse_i64(toks[3], &max_rows) || !rt_parse_i64(toks[4], &dim) || !rt_parse_dtype(toks[5], &dt) ||
            !rt_parse_scalar_val(DT_F64, toks[7], &scale_a) || !rt_parse_u64(toks[8], &seed)) {
            rt_op_errf(errcode, errbuf, errsz, "ERR_PARSE", "bad DYN_EMB_CREATE args"); return -1;
        }
        if (strcmp(toks[6], "lru") == 0) policy = RT_DYN_EVICT_LRU;
        else if (strcmp(toks[6], "lfu") == 0) policy = RT_DYN_EVICT_LFU;
        else { rt_op_errf(errcode, errbuf, errsz, "ERR_INVALID_ARG", "DYN_EMB_CREATE evict_policy must be lru or lfu"); return -1; }
        if (!rt_op_dyn_emb_create(st, max_rows, dim, dt, policy, scale_a.val.f64, seed, &h, errcode, errbuf, errsz)) return -1;
        snprintf(payload, payload_sz, "%" PRIu64, h);
        return 1;
    }
    if (strcmp(op, "LOOKUP") == 0) {
        uint64_t h = 0, ids_h = 0, offs_h = 0, out_h = 0; int64_t mode = 0, ins = 0;
        if (ntoks != 8 || !rt_parse_u64(toks[3], &h) || !rt_parse_u64(toks[4], &ids_h) || !rt_parse_u64(toks[5], &offs_h) ||
            !rt_parse_i64(toks[6], &mode) || !rt_parse_i64(toks[7], &ins) || (mode != 0 && mode != 1) || (ins != 0 && ins != 1)) {
            rt_op_errf(errcode, errbuf, errsz, "ERR_PARSE", "bad DYN_EMB_LOOKUP args"); return -1;
        }
        RtDynEmb *e = rt_de_lookup_or_err(h, errcode, errbuf, errsz);
        if (!e || !rt_op_dyn_emb_lookup(st, e, rt_lookup_handle(st, ids_h), rt_lookup_handle(st, offs_h),
                                        (int)mode, ins != 0, &out_h, errcode, errbuf, errsz)) return -1;
        snprintf(payload, payload_sz, "%" PRIu64, out_h);
        return 1;
    }
    if (strcmp(op, "BWD_ADAGRAD") == 0) {
        uint64_t h = 0, dout_h = 0, ids_h = 0, offs_h = 0; AlienArg lr_a, eps_a, wd_a; int64_t mode = 0, n_act = 0;
        if (ntoks != 11 || !rt_parse_u64(toks[3], &h) || !rt_parse_u64(toks[4], &dout_h) || !rt_parse_u64(toks[5], &ids_h) ||
            !rt_parse_u64(toks[6], &offs_h) || !rt_parse_scalar_val(DT_F64, toks[7], &lr_a) ||
            !rt_parse_scalar_val(DT_F64, toks[8], &eps_a) || !rt_parse_scalar_val(DT_F64, toks[9], &wd_a) ||
            !rt_parse_i64(toks[10], &mode) || (mode != 0 && mode != 1)) {
            rt_op_errf(errcode, errbuf, errsz, "ERR_PARSE", "bad DYN_EMB_BWD_ADAGRAD args"); return -1;
        }
        RtDynEmb *e = rt_de_lookup_or_err(h, errcode, errbuf, errsz);
        if (!e || !rt_op_dyn_emb_bwd_adagrad(st, e, rt_lookup_handle(st, dout_h), rt_lookup_handle(st, ids_h),
                                             rt_lookup_handle(st, offs_h), lr_a.val.f64, eps_a.val.f64, wd_a.val.f64,
                                             (int)mode, &n_act, errcode, errbuf, errsz)) return -1;
        snprintf(payload, payload_sz, "%" PRId64, n_act);
        return 1;
    }
    if (strcmp(op, "STATS") == 0 || strcmp(op, "EXPORT") == 0 || strcmp(op, "FREE") == 0) {
        uint64_t h = 0, keys_h = 0, w_h = 0;
        if (ntoks != 4 || !rt_parse_u64(toks[3], &h)) { rt_op_errf(errcode, errbuf, errsz, "ERR_PARSE", "DYN_EMB op expects 1 handle"); return -1; }
        if (op[0] == 'F') {
            if (!rt_dyn_emb_try_free(st, h)) { rt_op_errf(errcode, errbuf, errsz, "ERR_STALE_HANDLE", "stale DYN_EMB handle"); return -1; }
            payload[0] = '\0'; return 1;
        }
        RtDynEmb *e = rt_de_lookup_or_err(h, errcode, errbuf, errsz);
        if (!e) return -1;
        if (op[0] == 'S') {
            snprintf(payload, payload_sz, "size=%" PRId64 " cap=%" PRId64 " hits=%" PRIu64 " misses=%" PRIu64 " inserts=%" PRIu64 " evictions=%" PRIu64,
                     e->s.size, e->s.max_rows, e->s.hits, e->s.misses, e->s.inserts, e->s.evictions);
            return 1;
        }
        if (!rt_op_dyn_emb_export(st, e, &keys_h, &w_h, errcode, errbuf, errsz)) return -1;
        snprintf(payload, payload_sz, "%" PRIu64 " %" PRIu64, keys_h, w_h);
        return 1;
    }
    if (strcmp(op, "IMPORT") == 0) {
        uint64_t h = 0, keys_h = 0, w_h = 0; int64_t n_imp = 0;
        if (ntoks != 6 || !rt_parse_u64(toks[3], &h) || !rt_parse_u64(toks[4], &keys_h) || !rt_parse_u64(toks[5], &w_h)) {
            rt_op_errf(errcode, errbuf, errsz, "ERR_PARSE", "DYN_EMB_IMPORT expects 3 args: <h> <keys_h> <weights_h>"); return -1;
        }
        RtDynEmb *e = rt_de_lookup_or_err(h, errcode, errbuf, errsz);
        if (!e || !rt_op_dyn_emb_import(st, e, rt_lookup_handle(st, keys_h), rt_lookup_handle(st, w_h), &n_imp, errcode, errbuf, errsz)) return -1;
        snprintf(payload, payload_sz, "%" PRId64, n_imp);
        return 1;
    }
    rt_op_errf(errcode, errbuf, errsz, "ERR_PARSE", "unknown DYN_EMB verb");
    return -1;
}

#endif /* ALIEN_ML_RT_DYN_EMB_H */
