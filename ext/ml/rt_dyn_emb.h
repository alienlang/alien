#ifndef ALIEN_ML_RT_DYN_EMB_H
#define ALIEN_ML_RT_DYN_EMB_H

#include "rt_tbe_ops.h"
#include <stddef.h>

/* -------------------------------------------------------------------------
 * Collisionless Dynamic Hash-Table Embedding Engine (TorchRec / HPS analogue)
 *
 * C keeps allocation, slot handles, threading and the wide SIMD row kernels.
 * Freestanding Typed Alien-S leaves in ext/ml/kernels/rt_dyn_emb_leaves.aln
 * (de_as_*) own everything that reads or writes table state: handle codecs,
 * the open-addressing hash table, LRU list and LFU heap eviction, row init,
 * validation and planning.
 * ------------------------------------------------------------------------- */

#define RT_DYN_EMB_MAX_TABLES 63
#define RT_DYN_EMB_MAX_ROWS ((int64_t)(1LL << 29))
#define RT_DYN_EMB_MAX_DIM 65536
#define RT_DYN_EMB_GEN_SHIFT (RT_HANDLE_SLOT_BITS + 6)
#define RT_DYN_EMB_GEN_MASK ((UINT64_C(1) << (59 - RT_DYN_EMB_GEN_SHIFT)) - 1)

enum { RT_DYN_EVICT_LRU = 0, RT_DYN_EVICT_LFU = 1 };

typedef struct {
    int64_t offs_is_i64, offs_numel, ids_numel;
} RtDeBagReq;
typedef struct {
    int64_t b_cnt, off0, nnz;
} RtDeBagOut;
typedef struct {
    uint64_t lrf_bits, epsf_bits, wdf_bits;
    int64_t cap_act;
    uint64_t ht_cap, grad_elems;
} RtDeBwdPlan;

/* One registry entry, shared with the leaves as DeTab. */
typedef struct {
    bool in_use;       /* one byte: gcc -O3 vectorizes the registry scans over a wider flag, and they get slower */
    uint8_t unused[7]; /* zero */
    uint64_t gen;
    int64_t epoch;
    const void *owner;
    uint64_t total_bytes;
    int64_t max_rows, dim, dtype, evict_policy;
    uint64_t init_scale_bits, seed, w_bytes;
    int64_t ht_cap, size;
    uint64_t clock_tick;
    int64_t lru_head, lru_tail;
    uint64_t hits, misses, inserts, evictions;
    uint8_t *weights;
    float *row_acc;                             /* [max_rows] */
    uint8_t *slot_keys, *row_meta;              /* i64[max_rows], 24-byte DeRowMeta[max_rows] */
    uint8_t *ht_keys, *ht_slots;                /* i64[ht_cap], i32[ht_cap] */
    uint64_t exact_bytes;                       /* total_bytes without its rounding, a check on the shape */
} RtDynEmb;

_Static_assert(RT_HANDLE_SLOT_BITS == 15 && RT_MAX_SLOTS == 32768 && RT_DYN_EMB_MAX_TABLES == 63 &&
                   RT_DYN_EMB_MAX_ROWS == ((int64_t)(1LL << 29)) && RT_DYN_EMB_MAX_DIM == 65536 &&
                   RT_DYN_EVICT_LRU == 0 && RT_DYN_EVICT_LFU == 1 && RT_DYN_EMB_GEN_SHIFT == 21 &&
                   RT_DYN_EMB_GEN_MASK == UINT64_C(274877906943) && RT_MAX_SLOT_BYTES == (64ULL << 30) && DT_F32 == 0 &&
                   DT_BF16 == 8,
               "DynEmb constants");
_Static_assert(sizeof(RtDeBagReq) == 24 && offsetof(RtDeBagReq, offs_is_i64) == 0 &&
                   offsetof(RtDeBagReq, offs_numel) == 8 && offsetof(RtDeBagReq, ids_numel) == 16 &&
                   sizeof(RtDeBagOut) == 24 && offsetof(RtDeBagOut, b_cnt) == 0 && offsetof(RtDeBagOut, off0) == 8 &&
                   offsetof(RtDeBagOut, nnz) == 16 && sizeof(RtDeBwdPlan) == 48 &&
                   offsetof(RtDeBwdPlan, lrf_bits) == 0 && offsetof(RtDeBwdPlan, epsf_bits) == 8 &&
                   offsetof(RtDeBwdPlan, wdf_bits) == 16 && offsetof(RtDeBwdPlan, cap_act) == 24 &&
                   offsetof(RtDeBwdPlan, ht_cap) == 32 && offsetof(RtDeBwdPlan, grad_elems) == 40,
               "DynEmb leaf request ABI layouts");
_Static_assert(sizeof(RtDynEmb) == 224 && offsetof(RtDynEmb, in_use) == 0 && offsetof(RtDynEmb, gen) == 8 &&
                   offsetof(RtDynEmb, epoch) == 16 && offsetof(RtDynEmb, owner) == 24 &&
                   offsetof(RtDynEmb, total_bytes) == 32 && offsetof(RtDynEmb, max_rows) == 40 &&
                   offsetof(RtDynEmb, dim) == 48 && offsetof(RtDynEmb, dtype) == 56 &&
                   offsetof(RtDynEmb, evict_policy) == 64 && offsetof(RtDynEmb, init_scale_bits) == 72 &&
                   offsetof(RtDynEmb, seed) == 80 && offsetof(RtDynEmb, w_bytes) == 88 &&
                   offsetof(RtDynEmb, ht_cap) == 96 && offsetof(RtDynEmb, size) == 104 &&
                   offsetof(RtDynEmb, clock_tick) == 112 && offsetof(RtDynEmb, lru_head) == 120 &&
                   offsetof(RtDynEmb, lru_tail) == 128 && offsetof(RtDynEmb, hits) == 136 &&
                   offsetof(RtDynEmb, misses) == 144 && offsetof(RtDynEmb, inserts) == 152 &&
                   offsetof(RtDynEmb, evictions) == 160 && offsetof(RtDynEmb, weights) == 168 &&
                   offsetof(RtDynEmb, row_acc) == 176 && offsetof(RtDynEmb, slot_keys) == 184 &&
                   offsetof(RtDynEmb, row_meta) == 192 && offsetof(RtDynEmb, ht_keys) == 200 &&
                   offsetof(RtDynEmb, ht_slots) == 208 && offsetof(RtDynEmb, exact_bytes) == 216,
               "RtDynEmb must match DeTab in rt_dyn_emb_leaves.aln");

#ifndef ALIEN_ML_HAVE_W7A_LEAVES
#error "ext/ml/rt_dyn_emb.h requires -DALIEN_ML_HAVE_W7A_LEAVES + rt_dyn_emb_leaves.o"
#endif
extern int64_t de_as_advance_gen(int64_t gen);
extern int64_t de_as_make_handle(int64_t idx, int64_t gen);
extern int64_t de_as_parse_handle(int64_t h, uint8_t *out_gen, int64_t out_len);
extern int64_t de_as_tab_init(uint8_t *tab, int64_t tab_len, int64_t is_cuda);
extern int64_t de_as_validate_bags(const uint8_t *offs, int64_t offs_len, const uint8_t *req, int64_t req_len,
                                   uint8_t *out, int64_t out_len);
extern int64_t de_as_tab_plan_bwd(const uint8_t *tab, int64_t tab_len, const uint8_t *hyper, int64_t hyper_len,
                                  int64_t dout_f32, int64_t dout_numel, int64_t mode, int64_t b_cnt, int64_t nnz,
                                  uint8_t *out, int64_t out_len);
extern int64_t de_as_tab_ok(const uint8_t *tab, int64_t tab_len);
extern int64_t de_as_find(const uint8_t *ht_keys, int64_t k_len, const uint8_t *ht_slots, int64_t s_len,
                          int64_t ht_mask, int64_t key);
extern int64_t de_as_use_lru(uint8_t *tab, int64_t tab_len, uint8_t *rows, int64_t rows_len, int64_t slot);
extern int64_t de_as_use_lfu(uint8_t *tab, int64_t tab_len, uint8_t *rows, int64_t rows_len, int64_t slot);
extern int64_t de_as_insert(uint8_t *tab, int64_t tab_len, uint8_t *rows, int64_t rows_len, uint8_t *slot_keys,
                            int64_t sk_len, uint8_t *ht_keys, int64_t k_len, uint8_t *ht_slots, int64_t s_len,
                            uint8_t *weights, int64_t w_len, int64_t key, int64_t at, int64_t init);
extern int64_t de_as_dedup(uint8_t *ht, int64_t ht_len, uint8_t *active_slots, int64_t as_len, int64_t ht_mask,
                           int64_t slot, int64_t n_act);
extern int64_t de_as_fmt_stats(const uint8_t *tab, int64_t tab_len, uint8_t *out, int64_t out_len);
extern int64_t de_as_parse_policy(const uint8_t *s, int64_t s_len);
extern int64_t de_as_match_verb(const uint8_t *verb, int64_t v_len);

static _Alignas(32) RtDynEmb g_dyn_emb[RT_DYN_EMB_MAX_TABLES]; /* clearing an entry then crosses no cache line */

/* Handles and other arguments, each kind in the order of the usage text. DYN_EMB_CREATE parses its own. */
typedef struct {
    uint64_t u[4];
    int64_t i[2];
    double f[3];
} RtDeArgs;

/* Destination of one ERR reply. */
typedef struct {
    char *code, *buf;
    size_t n;
} RtDeErr;

/* Copies literals inline: a call to snprintf would be a tenth of the cost of a refused request. */
static inline __attribute__((always_inline)) bool rt_de_err(const RtDeErr *x, const char *code, const char *msg) {
    size_t n = strlen(msg);
    if (n < x->n) {
        memcpy(x->buf, msg, n + 1);
    } else if (x->n > 0) {
        memcpy(x->buf, msg, x->n - 1);
        x->buf[x->n - 1] = '\0';
    }
    memcpy(x->code, code, strlen(code) + 1);
    return false;
}

static inline __attribute__((always_inline)) RtDynEmb *rt_dyn_emb_lookup(uint64_t h) {
    uint64_t gen = 0;
    int64_t idx = de_as_parse_handle((int64_t)h, (uint8_t *)&gen, (int64_t)sizeof(gen));
    if (idx < 0) return NULL;
    RtDynEmb *e = &g_dyn_emb[idx];
    return (e->in_use && e->gen == gen && e->owner == g_rt_reg_owner) ? e : NULL;
}

static inline bool rt_dyn_emb_is_valid(const RtState *st, uint64_t h) {
    (void)st;
    return rt_dyn_emb_lookup(h) != NULL;
}

static void rt_dyn_emb_free_entry(RtDynEmb *e) {
    free(e->weights);
    free(e->row_acc);
    free(e->slot_keys);
    free(e->row_meta);
    free(e->ht_keys);
    free(e->ht_slots);
    uint64_t next_gen = (uint64_t)de_as_advance_gen((int64_t)e->gen);
    memset(e, 0, sizeof(*e));
    e->gen = next_gen;
}

static bool rt_dyn_emb_try_free(RtState *st, uint64_t h) {
    (void)st;
    RtDynEmb *e = rt_dyn_emb_lookup(h);
    if (e) rt_dyn_emb_free_entry(e);
    return e != NULL;
}

static bool rt_dyn_emb_epoch_keep(RtState *st, uint64_t h) {
    (void)st;
    RtDynEmb *e = rt_dyn_emb_lookup(h);
    if (e) e->epoch = 0;
    return e != NULL;
}

static void rt_dyn_emb_epoch_promote(RtState *st, uint64_t h, int cur_epoch) {
    RtDynEmb *e = rt_dyn_emb_lookup(h);
    if (e && e->epoch == cur_epoch) e->epoch = st->epoch_depth;
}

/* The registry scans below are plain loops: most requests that run one find no table, and notice anything more. */
static int rt_dyn_emb_epoch_sweep(RtState *st, int cur_epoch) {
    (void)st;
    int freed = 0;
    for (int i = 0; i < RT_DYN_EMB_MAX_TABLES; ++i) {
        RtDynEmb *e = &g_dyn_emb[i];
        if (!e->in_use || e->owner != g_rt_reg_owner || e->epoch < cur_epoch) continue;
        rt_dyn_emb_free_entry(e);
        freed++;
    }
    return freed;
}

static void rt_dyn_emb_release_all(void) {
    for (int i = 0; i < RT_DYN_EMB_MAX_TABLES; ++i)
        if (g_dyn_emb[i].in_use) rt_dyn_emb_free_entry(&g_dyn_emb[i]);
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
        if (g_dyn_emb[i].in_use && g_dyn_emb[i].owner == g_rt_reg_owner) total += (size_t)g_dyn_emb[i].total_bytes;
    return total;
}

/* Every operation that reads table contents passes here once. The leaves then keep the table valid or report it. The
 * array pointers are taken on trust: that they are not null, and that each array has its declared size. */
static bool rt_dyn_emb_check(const RtDynEmb *e, const RtDeErr *x) {
    return de_as_tab_ok((const uint8_t *)e, (int64_t)sizeof(*e)) == 1 ||
           rt_de_err(x, "ERR_INVALID_ARG", "corrupt DYN_EMB table");
}

static inline int64_t rt_dyn_emb_find(const RtDynEmb *e, int64_t key) {
    return de_as_find(e->ht_keys, e->ht_cap * 8, e->ht_slots, e->ht_cap * 4, e->ht_cap - 1, key);
}

/* Row slot of key after counting its use, or -2 if the table is corrupt. An absent key gives -1, or a new row if
 * insert: that evicts one from a full table. Only a lookup initializes new rows and counts hits and misses. */
static inline __attribute__((always_inline)) int64_t rt_dyn_emb_step(RtDynEmb *e, int64_t key, bool insert,
                                                                     bool lookup) {
    int64_t slot = rt_dyn_emb_find(e, key);
    if (slot >= 0) {
        e->hits += lookup;
        int64_t ok = e->evict_policy == RT_DYN_EVICT_LRU
                         ? de_as_use_lru((uint8_t *)e, (int64_t)sizeof(*e), e->row_meta, e->max_rows * 24, slot)
                         : de_as_use_lfu((uint8_t *)e, (int64_t)sizeof(*e), e->row_meta, e->max_rows * 24, slot);
        return ok ? slot : -2;
    }
    e->misses += lookup;
    if (!insert) return -1;
    slot = de_as_insert((uint8_t *)e, (int64_t)sizeof(*e), e->row_meta, e->max_rows * 24, e->slot_keys, e->max_rows * 8,
                        e->ht_keys, e->ht_cap * 8, e->ht_slots, e->ht_cap * 4, e->weights, (int64_t)e->w_bytes, key,
                        -1 - slot, lookup);
    if (lookup && slot >= 0) e->row_acc[slot] = 0.0f; /* an import clears it for every row */
    return slot;
}

static inline bool rt_dyn_emb_parse_f64(const char *tok, double *out) {
    AlienArg v;
    if (!rt_parse_scalar_val(DT_F64, tok, &v)) return false;
    *out = v.val.f64;
    return true;
}

/* Parses its arguments t straight into the new entry: copying them there shows in the time of a refused request. */
RT_NOINLINE static bool rt_op_dyn_emb_create(RtState *st, char **t, uint64_t *out_h, const RtDeErr *x) {
    RtDynEmb e; /* the planner reads five fields and the rest wait for it: clearing all is slow for a refused request */
    RtDtype dtype;
    double init_scale;
    if (!rt_parse_i64(t[0], &e.max_rows) || !rt_parse_i64(t[1], &e.dim) || !rt_parse_dtype(t[2], &dtype) ||
        !rt_dyn_emb_parse_f64(t[4], &init_scale) || !rt_parse_u64(t[5], &e.seed))
        return rt_de_err(x, "ERR_PARSE", "bad DYN_EMB_CREATE args");
    e.evict_policy = de_as_parse_policy((const uint8_t *)t[3], (int64_t)strlen(t[3]));
    if (e.evict_policy < 0)
        return rt_de_err(x, "ERR_INVALID_ARG", "DYN_EMB_CREATE evict_policy must be lru or lfu");
    e.dtype = (int64_t)dtype;
    memcpy(&e.init_scale_bits, &init_scale, sizeof(init_scale));
    int64_t rc = de_as_tab_init((uint8_t *)&e, (int64_t)sizeof(e), st->is_cuda ? 1 : 0);
    if (rc == 1) return rt_de_err(x, "ERR_INVALID_ARG", "DYN_EMB_CREATE not supported on CUDA backend");
    if (rc == 2) return rt_de_err(x, "ERR_INVALID_ARG", "invalid DYN_EMB_CREATE args");
    if (rc == 3) return rt_de_err(x, "ERR_RANGE", "DYN_EMB_CREATE table bytes overflow");
    if (rc == 4) return rt_de_err(x, "ERR_RANGE", "DYN_EMB_CREATE hash table too large");
    if (rc != 0)
        return rt_de_err(x, "ERR_RANGE", "DYN_EMB_CREATE total table + metadata bytes exceed RT_MAX_SLOT_BYTES");

    int free_idx = 0;
    while (free_idx < RT_DYN_EMB_MAX_TABLES && g_dyn_emb[free_idx].in_use) ++free_idx;
    if (free_idx == RT_DYN_EMB_MAX_TABLES) return rt_de_err(x, "ERR_OOM", "dynamic embedding table limit reached");

    e.in_use = true;
    memset(e.unused, 0, sizeof(e.unused));
    e.epoch = st->epoch_depth;
    e.owner = g_rt_reg_owner;
    e.size = 0;
    e.clock_tick = e.hits = e.misses = e.inserts = e.evictions = 0;
    e.gen = g_dyn_emb[free_idx].gen;
    void *weights = NULL;
    if (posix_memalign(&weights, 64, ((size_t)e.w_bytes + 63u) & ~(size_t)63u) != 0)
        return rt_de_err(x, "ERR_OOM", "DYN_EMB_CREATE weights OOM");
    e.weights = (uint8_t *)weights;
    memset(e.weights, 0, (size_t)e.w_bytes);
    /* Separate arrays: one block of their sum is trimmed and faulted in again on every create at some sizes. */
    e.row_acc = (float *)calloc((size_t)e.max_rows, sizeof(float));
    e.slot_keys = (uint8_t *)calloc((size_t)e.max_rows, 8);
    e.row_meta = (uint8_t *)calloc((size_t)e.max_rows, 24);
    e.ht_keys = (uint8_t *)malloc((size_t)e.ht_cap * 8u);
    e.ht_slots = (uint8_t *)malloc((size_t)e.ht_cap * 4u);
    if (!e.row_acc || !e.slot_keys || !e.row_meta || !e.ht_keys || !e.ht_slots) {
        rt_dyn_emb_free_entry(&e);
        return rt_de_err(x, "ERR_OOM", "DYN_EMB_CREATE metadata OOM");
    }
    memset(e.ht_slots, 0xFF, (size_t)e.ht_cap * 4u);
    /* No link is read before it is written. This takes the page faults here, not in the first lookup or import. */
    if (e.evict_policy == RT_DYN_EVICT_LRU) memset(e.row_meta, 0xFF, (size_t)e.max_rows * 24u);
    e.gen = (uint64_t)de_as_advance_gen((int64_t)(e.gen == 0u ? (st->handle_seed & RT_DYN_EMB_GEN_MASK) : e.gen));
    g_dyn_emb[free_idx] = e;

    size_t combined_bytes = st->active_bytes + rt_dyn_emb_active_bytes();
    if (combined_bytes > st->peak_bytes) st->peak_bytes = combined_bytes;
    *out_h = (uint64_t)de_as_make_handle(free_idx, (int64_t)e.gen);
    return true;
}

static bool rt_dyn_emb_validate_bags(const RtSlot *ids, const RtSlot *offsets, RtDeBagOut *out, const RtDeErr *x) {
    if (!ids || !offsets) return rt_de_err(x, "ERR_STALE_HANDLE", "stale DYN_EMB ids/offsets handle");
    if (ids->is_cuda || offsets->is_cuda) return rt_de_err(x, "ERR_INVALID_ARG", "DYN_EMB requires CPU tensors");
    if (!rt_tbe_is_idx_dtype(ids->dtype) || !rt_tbe_is_idx_dtype(offsets->dtype))
        return rt_de_err(x, "ERR_INVALID_ARG", "DYN_EMB ids/offsets must be i64 or i32");
    int64_t is_i64 = (offsets->dtype == DT_I64) ? 1 : 0;
    RtDeBagReq req = {is_i64, offsets->numel, ids->numel};
    int64_t rc =
        de_as_validate_bags((const uint8_t *)offsets->host_ptr, (int64_t)((size_t)offsets->numel * (is_i64 ? 8u : 4u)),
                            (const uint8_t *)&req, (int64_t)sizeof(req), (uint8_t *)out, (int64_t)sizeof(*out));
    if (rc == 1) return rt_de_err(x, "ERR_RANGE", "DYN_EMB offsets must have at least 1 element");
    if (rc == 2) return rt_de_err(x, "ERR_RANGE", "DYN_EMB offsets[0] out of range");
    if (rc != 0) return rt_de_err(x, "ERR_RANGE", "DYN_EMB offsets non-monotonic or out of range");
    return true;
}

static inline void rt_dyn_emb_accum_row(float *restrict dst, const uint8_t *weights, RtDtype dtype, int64_t slot,
                                        int64_t D) {
    int64_t d = 0;
    if (dtype == DT_F32) {
        const float *restrict src = (const float *)(const void *)weights + slot * D;
#if defined(__AVX512F__)
        for (; d + 16 <= D; d += 16)
            _mm512_storeu_ps(dst + d, _mm512_add_ps(_mm512_loadu_ps(dst + d), _mm512_loadu_ps(src + d)));
#endif
#if !defined(__clang__)
        /* gcc -O2 vectorizes blocks of 8, but not the plain loop. clang does better with the plain loop. */
        for (; d + 8 <= D; d += 8)
            for (int i = 0; i < 8; ++i) dst[d + i] += src[d + i];
#endif
        for (; d < D; ++d) dst[d] += src[d];
        return;
    }
    const uint16_t *src = (const uint16_t *)(const void *)weights + slot * D;
#if defined(__AVX512F__)
    for (; d + 16 <= D; d += 16)
        _mm512_storeu_ps(dst + d, _mm512_add_ps(_mm512_loadu_ps(dst + d), rt_avx512_load_bf16_as_f32(src + d)));
#endif
    for (; d < D; ++d) dst[d] += rt_bf16_to_f32(src[d]);
}

static inline void rt_dyn_emb_scale_row(float *dst, int64_t D, float inv) {
    int64_t d = 0;
#if defined(__AVX512F__)
    for (; d + 16 <= D; d += 16)
        _mm512_storeu_ps(dst + d, _mm512_mul_ps(_mm512_loadu_ps(dst + d), _mm512_set1_ps(inv)));
#endif
    for (; d < D; ++d) dst[d] *= inv;
}

/* resolved holds the row slot of every id for a parallel gather. Without it one thread steps through the ids, and
 * reads each row before the next step can evict it. */
typedef struct {
    RtDynEmb *e;
    const RtSlot *offsets;
    const int64_t *idx64;
    const int32_t *idx32, *resolved;
    float *out;
    int64_t B, off0;
    int mode, pf_dist;
    bool insert, failed;
} RtDynEmbGatherCtx;

/* Bags [b0, b1). serial is constant at each call: a loop for both cases keeps too much in registers for gcc -O3, and
 * the single thread's hits then spill to the stack. */
static inline __attribute__((always_inline)) void rt_dyn_emb_gather(RtDynEmbGatherCtx *c, int64_t b0, int64_t b1,
                                                                    bool serial) {
    const RtSlot *offsets = c->offsets;
    const uint8_t *weights = c->e->weights;
    const RtDtype dtype = (RtDtype)c->e->dtype;
    const int64_t D = c->e->dim, row_bytes = D * (dtype == DT_F32 ? 4 : 2);
    const int64_t off0 = c->off0;
    const int32_t *resolved = serial ? NULL : c->resolved;
    const int64_t pf_stop = !serial && c->pf_dist > 0 ? rt_read_idx_elem(offsets, b1) - c->pf_dist : 0;
    float *dst = c->out + b0 * D, *dirty = dst; /* one memset clears a bag and the empty ones before it */
    for (int64_t b = b0; b < b1; ++b, dst += D) {
        const int64_t s0 = rt_read_idx_elem(offsets, b), s1 = rt_read_idx_elem(offsets, b + 1);
        if (s0 >= s1) continue;
        memset(dirty, 0, (size_t)(dst + D - dirty) * sizeof(float));
        dirty = dst + D;
        const bool insert = c->insert;
        for (int64_t k = s0; k < s1; ++k) {
            int64_t row =
                serial ? rt_dyn_emb_step(c->e, rt_tbe_idx_at(c->idx64, c->idx32, k), insert, true) : resolved[k - off0];
            if (row < -1) {
                c->failed = true;
                return;
            }
            if (!serial && k < pf_stop && resolved[k - off0 + c->pf_dist] >= 0)
                rt_tbe_prefetch_row(weights + (int64_t)resolved[k - off0 + c->pf_dist] * row_bytes, row_bytes);
            if (row >= 0) rt_dyn_emb_accum_row(dst, weights, dtype, row, D);
        }
        if (c->mode == 1 && (s1 - s0) > 1) rt_dyn_emb_scale_row(dst, D, 1.0f / (float)(s1 - s0));
    }
    memset(dirty, 0, (size_t)(dst - dirty) * sizeof(float));
}

static void rt_dyn_emb_gather_worker(void *vctx, int tid, int nthreads) {
    RtDynEmbGatherCtx *c = (RtDynEmbGatherCtx *)vctx;
    int64_t q = c->B / nthreads, rem = c->B % nthreads;
    int64_t b0 = (int64_t)tid * q + ((int64_t)tid < rem ? (int64_t)tid : rem), b1 = b0 + q + ((int64_t)tid < rem);
    if (c->resolved) rt_dyn_emb_gather(c, b0, b1, false);
    else rt_dyn_emb_gather(c, b0, b1, true);
}

static bool rt_op_dyn_emb_lookup(RtState *st, RtDynEmb *e, const RtSlot *ids, const RtSlot *offsets, int mode,
                                 bool insert_missing, uint64_t *out_h, const RtDeErr *x) {
    RtDeBagOut bags = {0};
    if (!rt_dyn_emb_validate_bags(ids, offsets, &bags, x) || !rt_dyn_emb_check(e, x)) return false;
    int64_t D = e->dim, out_numel = 0, work_elems = 0;
    if (__builtin_mul_overflow(bags.b_cnt, D, &out_numel))
        return rt_de_err(x, "ERR_RANGE", "DYN_EMB_LOOKUP output overflow");
    bool need_zero = (out_numel == 0 || bags.nnz == 0);
    int out_slot = rt_alloc_slot_ex(st, DT_F32, out_numel, need_zero, out_h, x->buf, x->n);
    if (out_slot < 0) return rt_op_err(x->code, NULL, 0, "ERR_OOM", "");
    if (need_zero) return true;
    if (__builtin_mul_overflow(bags.nnz, D, &work_elems)) work_elems = INT64_MAX;

    const bool wide = ids->dtype == DT_I64;
    RtDynEmbGatherCtx c = {.e = e, .offsets = offsets, .idx64 = wide ? (const int64_t *)ids->host_ptr : NULL,
                           .idx32 = wide ? NULL : (const int32_t *)ids->host_ptr,
                           .out = (float *)st->slots[out_slot].host_ptr, .B = bags.b_cnt, .off0 = bags.off0,
                           .mode = mode, .insert = insert_missing};
    int32_t *all = NULL;
    /* Resolve every id up front if that cannot evict a row before it is read, and the gather is worth threads. */
    if ((!insert_missing || e->size <= e->max_rows - bags.nnz) && bags.b_cnt >= 4 && work_elems >= 8192)
        all = (int32_t *)malloc((size_t)bags.nnz * sizeof(int32_t));
    int nt = 1;
    if (all) {
        for (int64_t k = 0; k < bags.nnz && !c.failed; ++k) {
            int64_t row = rt_dyn_emb_step(e, rt_tbe_idx_at(c.idx64, c.idx32, c.off0 + k), insert_missing, true);
            all[k] = (int32_t)row;
            c.failed = row < -1;
        }
        c.resolved = all;
        c.pf_dist = rt_tbe_prefetch_distance((size_t)e->max_rows * (size_t)D * rt_dtype_size((RtDtype)e->dtype));
        if (!c.failed) nt = rt_tbe_choose_threads(st, work_elems, c.B, 8192, 4);
    }
    if (nt > 1) rt_pool_run(&st->pool, nt, rt_dyn_emb_gather_worker, &c);
    else if (!c.failed) rt_dyn_emb_gather_worker(&c, 0, 1);
    free(all);
    if (!c.failed) return true;
    rt_free_slot_idx(st, out_slot);
    *out_h = 0;
    return rt_de_err(x, "ERR_INVALID_ARG", "corrupt DYN_EMB table");
}

/* Out of line, so that the other verbs do not carry its frame. */
RT_NOINLINE static bool rt_op_dyn_emb_bwd_adagrad(RtState *st, RtDynEmb *e, const RtDeArgs *a, uint64_t *out_active,
                                                  const RtDeErr *x) {
    const RtSlot *dout = rt_lookup_handle(st, a->u[1]);
    const RtSlot *ids = rt_lookup_handle(st, a->u[2]), *offsets = rt_lookup_handle(st, a->u[3]);
    const uint8_t *hyper = (const uint8_t *)a->f;
    const int64_t mode = a->i[0];
    if (!dout) return rt_de_err(x, "ERR_STALE_HANDLE", "stale DYN_EMB dout handle");
    int64_t D = e->dim, dout_f32 = !dout->is_cuda && dout->dtype == DT_F32;
    RtDeBwdPlan plan = {0};
    int64_t rc = de_as_tab_plan_bwd((const uint8_t *)e, (int64_t)sizeof(*e), hyper, 24, dout_f32,
                                    dout->numel, mode, -1, 0, (uint8_t *)&plan, (int64_t)sizeof(plan));
    if (rc == 1) return rt_de_err(x, "ERR_INVALID_ARG", "invalid DYN_EMB_BWD_ADAGRAD args");
    if (rc == 2) return rt_de_err(x, "ERR_INVALID_ARG", "invalid narrowed DYN_EMB_BWD_ADAGRAD args");
    RtDeBagOut bags = {0};
    if (!rt_dyn_emb_validate_bags(ids, offsets, &bags, x) || !rt_dyn_emb_check(e, x)) return false;
    rc = de_as_tab_plan_bwd((const uint8_t *)e, (int64_t)sizeof(*e), hyper, 24, dout_f32, dout->numel,
                            mode, bags.b_cnt, bags.nnz, (uint8_t *)&plan, (int64_t)sizeof(plan));
    if (rc == 3) return rt_de_err(x, "ERR_RANGE", "DYN_EMB_BWD_ADAGRAD dout size mismatch");
    if (rc == 4) return rt_de_err(x, "ERR_OOM", "DYN_EMB_BWD_ADAGRAD active scratch overflow");
    *out_active = 0;
    if (rc == 5) return true;

    uint32_t hyper_bits[3] = {(uint32_t)plan.lrf_bits, (uint32_t)plan.epsf_bits, (uint32_t)plan.wdf_bits};
    float hf[3];
    memcpy(hf, hyper_bits, sizeof(hf));
    /* One block: dedup table, active row slots, their gradients, and an f32 copy of one wide half row. */
    size_t ht_bytes = (size_t)plan.ht_cap * 12u, act_bytes = (size_t)plan.cap_act * sizeof(int32_t);
    size_t wide_row = (e->dtype != DT_F32 && D > 256) ? (size_t)D : 0;
    size_t need = ht_bytes + act_bytes + ((size_t)plan.grad_elems + wide_row) * sizeof(float);
    uint8_t *ht = (uint8_t *)malloc(need);
    if (!ht) return rt_de_err(x, "ERR_OOM", "DYN_EMB_BWD_ADAGRAD scratch OOM");
    memset(ht, 0xFF, (size_t)plan.ht_cap * 4u);
    int32_t *active_slots = (int32_t *)(void *)(ht + ht_bytes);
    float *active_grads = (float *)(void *)(ht + ht_bytes + act_bytes);
    float *wf32 = wide_row ? active_grads + plan.grad_elems : NULL;

    const float *dout_p = (const float *)dout->host_ptr;
    const int64_t *idx64 = ids->dtype == DT_I64 ? (const int64_t *)ids->host_ptr : NULL;
    const int32_t *idx32 = ids->dtype == DT_I32 ? (const int32_t *)ids->host_ptr : NULL;
    int64_t n_act = 0;
    for (int64_t b = 0; b < bags.b_cnt && n_act >= 0; ++b) {
        int64_t s0 = rt_read_idx_elem(offsets, b), s1 = rt_read_idx_elem(offsets, b + 1);
        float inv_cnt = (mode == 1 && s1 > s0) ? (1.0f / (float)(s1 - s0)) : 1.0f;
        for (int64_t k = s0; k < s1; ++k) {
            int64_t slot = rt_dyn_emb_find(e, rt_tbe_idx_at(idx64, idx32, k));
            if (slot < 0) continue;
            int64_t r = -1;
            if (slot < e->size)
                r = de_as_dedup(ht, (int64_t)ht_bytes, (uint8_t *)active_slots, (int64_t)act_bytes,
                                (int64_t)plan.ht_cap - 1, slot, n_act);
            if (r < 0) {
                n_act = -1;
                break;
            }
            if (r & 1) rt_tbe_init_grad(active_grads + n_act++ * D, dout_p + b * D, D, inv_cnt);
            else rt_tbe_accum_grad(active_grads + (r >> 1) * D, dout_p + b * D, D, inv_cnt);
        }
    }
    const float inv_d = 1.0f / (float)D; /* also with no active row, where it may raise FE_INEXACT as it always has */
    for (int64_t u = 0; u < n_act; ++u) {
        int32_t sl = active_slots[u];
        rt_tbe_adagrad_update_row_ex(e->weights, (RtDtype)e->dtype, (int64_t)sl, &e->row_acc[sl], active_grads + u * D,
                                     wf32, D, hf[0], hf[1], hf[2], inv_d, 0, 0u, 0u);
    }
    free(ht);
    if (n_act < 0) return rt_de_err(x, "ERR_INVALID_ARG", "corrupt DYN_EMB table");
    *out_active = (uint64_t)n_act;
    return true;
}

static bool rt_op_dyn_emb_export(RtState *st, const RtDynEmb *e, uint64_t *out_keys_h, uint64_t *out_w_h,
                                 const RtDeErr *x) {
    if (st->is_cuda) return rt_de_err(x, "ERR_INVALID_ARG", "invalid DYN_EMB_EXPORT args");
    if (!rt_dyn_emb_check(e, x)) return false;
    int64_t n = e->size, w_numel = 0;
    if (__builtin_mul_overflow(n, e->dim, &w_numel)) return rt_de_err(x, "ERR_RANGE", "DYN_EMB_EXPORT overflow");
    int ks = rt_alloc_slot_ex(st, DT_I64, n, false, out_keys_h, x->buf, x->n);
    if (ks < 0) return rt_op_err(x->code, NULL, 0, "ERR_OOM", "");
    int ws = rt_alloc_slot_ex(st, (RtDtype)e->dtype, w_numel, false, out_w_h, x->buf, x->n);
    if (ws < 0) {
        rt_free_slot_idx(st, ks);
        return rt_op_err(x->code, NULL, 0, "ERR_OOM", "");
    }
    if (n > 0) {
        memcpy(st->slots[ks].host_ptr, e->slot_keys, (size_t)n * sizeof(int64_t));
        memcpy(st->slots[ws].host_ptr, e->weights, (size_t)w_numel * rt_dtype_size((RtDtype)e->dtype));
    }
    return true;
}

/* The checked part of an import. On its own, so that a refused import does not save the registers this needs. */
RT_NOINLINE static bool rt_dyn_emb_import_rows(RtDynEmb *e, const RtSlot *keys, const RtSlot *weights,
                                               uint64_t *out_imported, const RtDeErr *x) {
    const int64_t n = keys->numel;
    size_t row_bytes = (size_t)e->dim * rt_dtype_size((RtDtype)e->dtype);
    const uint8_t *src = (const uint8_t *)weights->host_ptr;
    const int64_t *k64 = keys->dtype == DT_I64 ? (const int64_t *)keys->host_ptr : NULL;
    const int32_t *k32 = keys->dtype == DT_I32 ? (const int32_t *)keys->host_ptr : NULL;
    for (int64_t i = 0; i < n; ++i, src += row_bytes) {
        int64_t row = rt_dyn_emb_step(e, rt_tbe_idx_at(k64, k32, i), true, false);
        if (row < 0) return rt_de_err(x, "ERR_INVALID_ARG", "corrupt DYN_EMB table");
        e->row_acc[row] = 0.0f;
        memcpy(e->weights + (size_t)row * row_bytes, src, row_bytes);
    }
    *out_imported = (uint64_t)n;
    return true;
}

static inline bool rt_op_dyn_emb_import(RtDynEmb *e, const RtSlot *keys, const RtSlot *weights, uint64_t *out_imported,
                                        const RtDeErr *x) {
    if (!keys || !weights) return rt_de_err(x, "ERR_STALE_HANDLE", "stale DYN_EMB_IMPORT keys/weights handle");
    if (keys->is_cuda || weights->is_cuda || !rt_tbe_is_idx_dtype(keys->dtype) || (int64_t)weights->dtype != e->dtype)
        return rt_de_err(x, "ERR_INVALID_ARG", "DYN_EMB_IMPORT requires CPU i64/i32 keys and matching-dtype weights");
    int64_t n = keys->numel, w_need = 0;
    if (__builtin_mul_overflow(n, e->dim, &w_need) || weights->numel < w_need)
        return rt_de_err(x, "ERR_RANGE", "DYN_EMB_IMPORT weights too small");
    if (!rt_dyn_emb_check(e, x)) return false;
    return rt_dyn_emb_import_rows(e, keys, weights, out_imported, x);
}

/* Argument count, how many u64 handles lead them, and ERR_PARSE texts by de_as_match_verb id. */
static const struct {
    int nargs, handles;
    const char *usage, *bad;
} k_dyn_emb_verbs[8] = {
    [1] = {6, 0, "DYN_EMB_CREATE expects 6 args: <max_rows> <dim> <dtype> <evict_policy> <init_scale> <seed>", NULL},
    [2] = {5, 3, "DYN_EMB_LOOKUP expects 5 args: <h> <ids_h> <offsets_h> <mode> <insert_missing>",
           "bad DYN_EMB_LOOKUP args"},
    [3] = {8, 4, "DYN_EMB_BWD_ADAGRAD expects 8 args: <h> <dout_h> <ids_h> <offsets_h> <lr> <eps> <wd> <mode>",
           "bad DYN_EMB_BWD_ADAGRAD args"},
    [4] = {1, 1, "DYN_EMB_STATS expects 1 handle", "DYN_EMB_STATS expects 1 handle"},
    [5] = {1, 1, "DYN_EMB_EXPORT expects 1 handle", "DYN_EMB_EXPORT expects 1 handle"},
    [6] = {3, 3, "DYN_EMB_IMPORT expects 3 args: <h> <keys_h> <weights_h>",
           "DYN_EMB_IMPORT expects 3 args: <h> <keys_h> <weights_h>"},
    [7] = {1, 1, "DYN_EMB_FREE expects 1 handle", "DYN_EMB_FREE expects 1 handle"},
};

static inline bool rt_dyn_emb_parse_bit(const char *tok, int64_t *out) {
    return rt_parse_i64(tok, out) && (*out == 0 || *out == 1);
}

/* vid is a compile-time constant here and in rt_dyn_emb_exec, so each verb gets straight-line code. */
static inline bool rt_dyn_emb_parse(int64_t vid, char **t, RtDeArgs *a) {
    _Pragma("GCC unroll 4") for (int k = 0; k < k_dyn_emb_verbs[vid].handles; ++k)
        if (!rt_parse_u64(t[k], &a->u[k])) return false;
    if (vid == 2) return rt_dyn_emb_parse_bit(t[3], &a->i[0]) && rt_dyn_emb_parse_bit(t[4], &a->i[1]);
    return vid != 3 || (rt_dyn_emb_parse_f64(t[4], &a->f[0]) && rt_dyn_emb_parse_f64(t[5], &a->f[1]) &&
                        rt_dyn_emb_parse_f64(t[6], &a->f[2]) && rt_dyn_emb_parse_bit(t[7], &a->i[0]));
}

static inline __attribute__((always_inline)) bool rt_dyn_emb_exec(RtState *st, int64_t vid, char **toks, int ntoks,
                                                                  char *payload, size_t payload_sz,
                                                                  const RtDeErr *x) {
    RtDeArgs a;
    if (ntoks != k_dyn_emb_verbs[vid].nargs + 3) return rt_de_err(x, "ERR_PARSE", k_dyn_emb_verbs[vid].usage);
    if (!rt_dyn_emb_parse(vid, toks + 3, &a)) return rt_de_err(x, "ERR_PARSE", k_dyn_emb_verbs[vid].bad);
    RtDynEmb *e = vid == 1 ? NULL : rt_dyn_emb_lookup(a.u[0]);
    if (vid != 1 && !e) return rt_de_err(x, "ERR_STALE_HANDLE", "stale DYN_EMB handle");

    if (payload_sz < 192) return rt_de_err(x, "ERR_RANGE", "DYN_EMB reply buffer too small");
    /* A lookup, create, import or backward pass replies with one number, an export with two. */
    uint64_t r = 0, r2 = 0;
    if (vid == 2) {
        if (!rt_op_dyn_emb_lookup(st, e, rt_lookup_handle(st, a.u[1]), rt_lookup_handle(st, a.u[2]), (int)a.i[0],
                                  a.i[1] != 0, &r, x))
            return false;
    } else if (vid == 3) {
        if (!rt_op_dyn_emb_bwd_adagrad(st, e, &a, &r, x)) return false;
    } else if (vid == 4) {
        if (!rt_dyn_emb_check(e, x)) return false;
        return de_as_fmt_stats((const uint8_t *)e, (int64_t)sizeof(*e), (uint8_t *)payload, (int64_t)payload_sz) > 0;
    } else if (vid == 6) {
        if (!rt_op_dyn_emb_import(e, rt_lookup_handle(st, a.u[1]), rt_lookup_handle(st, a.u[2]), &r, x)) return false;
    } else if (vid == 1) {
        if (!rt_op_dyn_emb_create(st, toks + 3, &r, x)) return false;
    } else if (vid == 5) {
        if (!rt_op_dyn_emb_export(st, e, &r, &r2, x)) return false;
        payload += rt_fmt_u64(payload, r);
        *payload++ = ' ';
        r = r2;
    } else {
        rt_dyn_emb_free_entry(e);
        payload[0] = '\0';
        return true;
    }
    payload[rt_fmt_u64(payload, r)] = '\0';
    return true;
}

/* Returns 0 for a foreign verb, 1 with payload on success, or -1 with errcode and errbuf set. */
RT_NOINLINE static int rt_dyn_emb_try_dispatch(RtState *st, const char *verb, char **toks, int ntoks, char *payload,
                                               size_t payload_sz, char *errcode, char *errbuf, size_t errsz) {
    int64_t vid = de_as_match_verb((const uint8_t *)verb, (int64_t)strlen(verb));
    if (vid == 0) return 0;
    const RtDeErr x = {errcode, errbuf, errsz};
    bool ok = false;
    switch (vid) { /* one copy of rt_dyn_emb_exec per verb, each with a constant id */
    case 1: ok = rt_dyn_emb_exec(st, 1, toks, ntoks, payload, payload_sz, &x); break;
    case 2: ok = rt_dyn_emb_exec(st, 2, toks, ntoks, payload, payload_sz, &x); break;
    case 3: ok = rt_dyn_emb_exec(st, 3, toks, ntoks, payload, payload_sz, &x); break;
    case 4: ok = rt_dyn_emb_exec(st, 4, toks, ntoks, payload, payload_sz, &x); break;
    case 5: ok = rt_dyn_emb_exec(st, 5, toks, ntoks, payload, payload_sz, &x); break;
    case 6: ok = rt_dyn_emb_exec(st, 6, toks, ntoks, payload, payload_sz, &x); break;
    case 7: ok = rt_dyn_emb_exec(st, 7, toks, ntoks, payload, payload_sz, &x); break;
    default: ok = rt_de_err(&x, "ERR_PARSE", "unknown DYN_EMB verb");
    }
    return ok ? 1 : -1;
}

#endif /* ALIEN_ML_RT_DYN_EMB_H */
