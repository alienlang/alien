#ifndef ALIEN_ML_RT_DYN_EMB_H
#define ALIEN_ML_RT_DYN_EMB_H

#include "rt_tbe_ops.h"
#include <stddef.h>

/* -------------------------------------------------------------------------
 * Collisionless Dynamic Hash-Table Embedding Engine (TorchRec / HPS analogue)
 *
 * Thin C allocation/threading/SIMD shell over freestanding Typed Alien-S
 * leaves in ext/ml/kernels/rt_dyn_emb_leaves.aln (de_as_*):
 *   - Generation-tagged handle codecs, SplitMix64 open-addressing hash table
 *     with Knuth backward-shift delete, O(1) LRU doubly-linked list, O(log N)
 *     LFU indexed min-heap, bit-exact Philox-4x32-10 F32/BF16 row init,
 *     create/bag/bwd validators & active-row dedup all execute in zero-UND
 *     --strict-unpriv Alien-S leaves.
 * ------------------------------------------------------------------------- */

#define RT_DYN_EMB_MAX_TABLES 63
#define RT_DYN_EMB_MAX_ROWS ((int64_t)(1LL << 29))
#define RT_DYN_EMB_MAX_DIM 65536
#define RT_DYN_EMB_GEN_SHIFT (RT_HANDLE_SLOT_BITS + 6)
#define RT_DYN_EMB_GEN_MASK ((UINT64_C(1) << (59 - RT_DYN_EMB_GEN_SHIFT)) - 1)

enum { RT_DYN_EVICT_LRU = 0, RT_DYN_EVICT_LFU = 1 };

typedef struct {
    int64_t is_cuda, max_rows, dim, dtype, evict_policy;
    uint64_t init_scale_bits, seed, pad;
} RtDeCreateReq;
typedef struct {
    int64_t err_code;
    uint64_t w_bytes, w_alloc, ht_cap, meta_bytes, total_bytes, scale_f32_bits;
} RtDeCreatePlan;
typedef struct {
    uint64_t freq, tick;
    int32_t p0, p1; /* LRU: prev/next; LFU: heap_pos/heap_slots */
} RtDeRowMeta;
typedef struct {
    int64_t ht_mask, key, slot;
} RtDeHtInsReq;
typedef struct {
    int64_t head, tail;
} RtDeLruState;
typedef struct {
    int64_t heap_size, pos, down, max_rows;
} RtDeLfuReq;
typedef struct {
    int64_t slot, dim, dtype;
    uint64_t seed;
    int64_t key;
    uint64_t scale_f32_bits;
} RtDeInitReq;
typedef struct {
    int64_t offs_is_i64, offs_numel, ids_numel;
} RtDeBagReq;
typedef struct {
    int64_t b_cnt, off0, nnz;
} RtDeBagOut;
typedef struct {
    int64_t is_cuda, dout_dtype, dout_numel, mode;
    uint64_t lr_bits, eps_bits, wd_bits;
    int64_t b_cnt, nnz, dim, table_size;
} RtDeBwdReq;
typedef struct {
    int64_t err_code;
    uint64_t lrf_bits, epsf_bits, wdf_bits;
    int64_t cap_act;
    uint64_t ht_cap, grad_elems;
} RtDeBwdPlan;
typedef struct {
    int64_t ht_mask, sl, n_act, is_new;
} RtDeDedupReq;

_Static_assert(RT_HANDLE_SLOT_BITS == 15 && RT_MAX_SLOTS == 32768 && RT_DYN_EMB_MAX_TABLES == 63 &&
                   RT_DYN_EMB_MAX_ROWS == ((int64_t)(1LL << 29)) && RT_DYN_EMB_MAX_DIM == 65536 &&
                   RT_DYN_EVICT_LRU == 0 && RT_DYN_EVICT_LFU == 1 && RT_DYN_EMB_GEN_SHIFT == 21 &&
                   RT_DYN_EMB_GEN_MASK == UINT64_C(274877906943) && RT_MAX_SLOT_BYTES == (64ULL << 30) && DT_F32 == 0 &&
                   DT_BF16 == 8,
               "DynEmb constants");
_Static_assert(sizeof(RtDeCreateReq) == 64 && offsetof(RtDeCreateReq, is_cuda) == 0 &&
                   offsetof(RtDeCreateReq, max_rows) == 8 && offsetof(RtDeCreateReq, dim) == 16 &&
                   offsetof(RtDeCreateReq, dtype) == 24 && offsetof(RtDeCreateReq, evict_policy) == 32 &&
                   offsetof(RtDeCreateReq, init_scale_bits) == 40 && offsetof(RtDeCreateReq, seed) == 48 &&
                   offsetof(RtDeCreateReq, pad) == 56 && sizeof(RtDeCreatePlan) == 56 &&
                   offsetof(RtDeCreatePlan, err_code) == 0 && offsetof(RtDeCreatePlan, w_bytes) == 8 &&
                   offsetof(RtDeCreatePlan, w_alloc) == 16 && offsetof(RtDeCreatePlan, ht_cap) == 24 &&
                   offsetof(RtDeCreatePlan, meta_bytes) == 32 && offsetof(RtDeCreatePlan, total_bytes) == 40 &&
                   offsetof(RtDeCreatePlan, scale_f32_bits) == 48 && sizeof(RtDeRowMeta) == 24 &&
                   offsetof(RtDeRowMeta, freq) == 0 && offsetof(RtDeRowMeta, tick) == 8 &&
                   offsetof(RtDeRowMeta, p0) == 16 && offsetof(RtDeRowMeta, p1) == 20 && sizeof(RtDeHtInsReq) == 24 &&
                   offsetof(RtDeHtInsReq, ht_mask) == 0 && offsetof(RtDeHtInsReq, key) == 8 &&
                   offsetof(RtDeHtInsReq, slot) == 16 && sizeof(RtDeLruState) == 16 &&
                   offsetof(RtDeLruState, head) == 0 && offsetof(RtDeLruState, tail) == 8 &&
                   sizeof(RtDeLfuReq) == 32 && offsetof(RtDeLfuReq, heap_size) == 0 &&
                   offsetof(RtDeLfuReq, pos) == 8 && offsetof(RtDeLfuReq, down) == 16 &&
                   offsetof(RtDeLfuReq, max_rows) == 24 && sizeof(RtDeInitReq) == 48 &&
                   offsetof(RtDeInitReq, slot) == 0 && offsetof(RtDeInitReq, dim) == 8 &&
                   offsetof(RtDeInitReq, dtype) == 16 && offsetof(RtDeInitReq, seed) == 24 &&
                   offsetof(RtDeInitReq, key) == 32 && offsetof(RtDeInitReq, scale_f32_bits) == 40 &&
                   sizeof(RtDeBagReq) == 24 && offsetof(RtDeBagReq, offs_is_i64) == 0 &&
                   offsetof(RtDeBagReq, offs_numel) == 8 && offsetof(RtDeBagReq, ids_numel) == 16 &&
                   sizeof(RtDeBagOut) == 24 && offsetof(RtDeBagOut, b_cnt) == 0 && offsetof(RtDeBagOut, off0) == 8 &&
                   offsetof(RtDeBagOut, nnz) == 16 && sizeof(RtDeBwdReq) == 88 && offsetof(RtDeBwdReq, is_cuda) == 0 &&
                   offsetof(RtDeBwdReq, dout_dtype) == 8 && offsetof(RtDeBwdReq, dout_numel) == 16 &&
                   offsetof(RtDeBwdReq, mode) == 24 && offsetof(RtDeBwdReq, lr_bits) == 32 &&
                   offsetof(RtDeBwdReq, eps_bits) == 40 && offsetof(RtDeBwdReq, wd_bits) == 48 &&
                   offsetof(RtDeBwdReq, b_cnt) == 56 && offsetof(RtDeBwdReq, nnz) == 64 &&
                   offsetof(RtDeBwdReq, dim) == 72 && offsetof(RtDeBwdReq, table_size) == 80 &&
                   sizeof(RtDeBwdPlan) == 56 && offsetof(RtDeBwdPlan, err_code) == 0 &&
                   offsetof(RtDeBwdPlan, lrf_bits) == 8 && offsetof(RtDeBwdPlan, epsf_bits) == 16 &&
                   offsetof(RtDeBwdPlan, wdf_bits) == 24 && offsetof(RtDeBwdPlan, cap_act) == 32 &&
                   offsetof(RtDeBwdPlan, ht_cap) == 40 && offsetof(RtDeBwdPlan, grad_elems) == 48 &&
                   sizeof(RtDeDedupReq) == 32 && offsetof(RtDeDedupReq, ht_mask) == 0 &&
                   offsetof(RtDeDedupReq, sl) == 8 && offsetof(RtDeDedupReq, n_act) == 16 &&
                   offsetof(RtDeDedupReq, is_new) == 24,
               "DynEmb leaf ABI layouts");

#ifndef ALIEN_ML_HAVE_W7A_LEAVES
#error "ext/ml/rt_dyn_emb.h requires -DALIEN_ML_HAVE_W7A_LEAVES + rt_dyn_emb_leaves.o"
#endif
extern int64_t de_as_advance_gen(int64_t gen);
extern int64_t de_as_make_handle(int64_t idx, int64_t gen);
extern int64_t de_as_parse_handle(int64_t h, uint8_t *out_gen, int64_t out_len);
extern int64_t de_as_ht_find(const uint8_t *ht_keys, int64_t k_len, const uint8_t *ht_slots, int64_t s_len,
                             int64_t ht_mask, int64_t key);
extern int64_t de_as_ht_insert(uint8_t *ht_keys, int64_t k_len, uint8_t *ht_slots, int64_t s_len, const uint8_t *req,
                               int64_t req_len);
extern int64_t de_as_ht_delete(uint8_t *ht_keys, int64_t k_len, uint8_t *ht_slots, int64_t s_len, int64_t ht_mask,
                               int64_t key);
extern int64_t de_as_lru_touch(uint8_t *st, int64_t st_len, uint8_t *rm, int64_t rm_len, int64_t slot,
                               int64_t push_only);
extern int64_t de_as_lfu_sift(uint8_t *rm, int64_t rm_len, const uint8_t *req, int64_t req_len);
extern int64_t de_as_philox_init_row(uint8_t *weights, int64_t w_len, const uint8_t *req, int64_t req_len);
extern int64_t de_as_plan_create(const uint8_t *req, int64_t req_len, uint8_t *out, int64_t out_len);
extern int64_t de_as_validate_bags(const uint8_t *offs, int64_t offs_len, const uint8_t *req, int64_t req_len,
                                   uint8_t *out, int64_t out_len);
extern int64_t de_as_plan_bwd(const uint8_t *req, int64_t req_len, uint8_t *out, int64_t out_len);
extern int64_t de_as_bwd_dedup_slot(uint8_t *ht, int64_t ht_len, uint8_t *active_slots, int64_t as_len, uint8_t *req,
                                    int64_t req_len);
extern int64_t de_as_parse_policy(const uint8_t *s, int64_t s_len);
extern int64_t de_as_match_verb(const uint8_t *verb, int64_t v_len);

typedef struct {
    bool in_use;
    uint64_t gen;
    int epoch;
    int64_t max_rows, dim;
    RtDtype dtype;
    int evict_policy;
    uint32_t init_scale_bits;
    uint64_t seed;
    void *weights;
    size_t w_bytes;
    float *row_acc;
    int64_t *slot_keys;
    RtDeRowMeta *row_meta;
    int64_t size;
    uint64_t clock_tick;
    size_t ht_cap, ht_mask;
    int64_t *ht_keys;
    int32_t *ht_slots;
    RtDeLruState lru;
    int64_t heap_size;
    uint64_t hits, misses, inserts, evictions;
    size_t total_bytes;
    const void *owner;
} RtDynEmb;

static RtDynEmb g_dyn_emb[RT_DYN_EMB_MAX_TABLES];

static inline RtDynEmb *rt_dyn_emb_lookup(uint64_t h) {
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
    if (!e || !e->in_use) return;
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
    for (int i = 0; i < RT_DYN_EMB_MAX_TABLES; ++i) {
        if (g_dyn_emb[i].in_use && g_dyn_emb[i].owner == g_rt_reg_owner && g_dyn_emb[i].epoch >= cur_epoch) {
            rt_dyn_emb_free_entry(&g_dyn_emb[i]);
            freed++;
        }
    }
    return freed;
}

static void rt_dyn_emb_release_all(void) {
    for (int i = 0; i < RT_DYN_EMB_MAX_TABLES; ++i) {
        if (g_dyn_emb[i].in_use) rt_dyn_emb_free_entry(&g_dyn_emb[i]);
    }
}

static void rt_dyn_emb_release_owner(const void *owner) {
    for (int i = 0; i < RT_DYN_EMB_MAX_TABLES; ++i) {
        if (g_dyn_emb[i].in_use && g_dyn_emb[i].owner == owner) rt_dyn_emb_free_entry(&g_dyn_emb[i]);
    }
}

static int rt_dyn_emb_active_count(void) {
    int count = 0;
    for (int i = 0; i < RT_DYN_EMB_MAX_TABLES; ++i) {
        if (g_dyn_emb[i].in_use && g_dyn_emb[i].owner == g_rt_reg_owner) count++;
    }
    return count;
}

static size_t rt_dyn_emb_active_bytes(void) {
    size_t total = 0;
    for (int i = 0; i < RT_DYN_EMB_MAX_TABLES; ++i) {
        if (g_dyn_emb[i].in_use && g_dyn_emb[i].owner == g_rt_reg_owner) total += g_dyn_emb[i].total_bytes;
    }
    return total;
}

static inline int32_t rt_dyn_emb_ht_find(const RtDynEmb *e, int64_t key) {
    return (int32_t)de_as_ht_find((const uint8_t *)e->ht_keys, (int64_t)(e->ht_cap * sizeof(int64_t)),
                                  (const uint8_t *)e->ht_slots, (int64_t)(e->ht_cap * sizeof(int32_t)),
                                  (int64_t)e->ht_mask, key);
}

static inline void rt_dyn_emb_touch_hit(RtDynEmb *e, int32_t slot) {
    e->row_meta[slot].freq++;
    e->row_meta[slot].tick = ++e->clock_tick;
    if (e->evict_policy == RT_DYN_EVICT_LRU) {
        (void)de_as_lru_touch((uint8_t *)&e->lru, (int64_t)sizeof(e->lru), (uint8_t *)e->row_meta,
                              (int64_t)((size_t)e->max_rows * sizeof(RtDeRowMeta)), slot, 0);
    } else {
        RtDeLfuReq req = {e->heap_size, (int64_t)e->row_meta[slot].p0, 1, e->max_rows};
        (void)de_as_lfu_sift((uint8_t *)e->row_meta, (int64_t)((size_t)e->max_rows * sizeof(RtDeRowMeta)),
                             (const uint8_t *)&req, (int64_t)sizeof(req));
    }
}

static inline int32_t rt_dyn_emb_alloc_or_evict(RtDynEmb *e, int64_t key) {
    int32_t slot = 0;
    int64_t rm_len = (int64_t)((size_t)e->max_rows * sizeof(RtDeRowMeta));
    int64_t hk_len = (int64_t)(e->ht_cap * sizeof(int64_t));
    int64_t hs_len = (int64_t)(e->ht_cap * sizeof(int32_t));
    if (e->size < e->max_rows) {
        slot = (int32_t)e->size++;
        e->slot_keys[slot] = key;
        e->row_meta[slot].freq = 1u;
        e->row_meta[slot].tick = ++e->clock_tick;
        e->row_acc[slot] = 0.0f;
        RtDeHtInsReq ins = {(int64_t)e->ht_mask, key, slot};
        (void)de_as_ht_insert((uint8_t *)e->ht_keys, hk_len, (uint8_t *)e->ht_slots, hs_len, (const uint8_t *)&ins,
                              (int64_t)sizeof(ins));
        if (e->evict_policy == RT_DYN_EVICT_LRU) {
            (void)de_as_lru_touch((uint8_t *)&e->lru, (int64_t)sizeof(e->lru), (uint8_t *)e->row_meta, rm_len, slot, 1);
        } else {
            int64_t pos = e->heap_size++;
            e->row_meta[pos].p1 = slot;
            e->row_meta[slot].p0 = (int32_t)pos;
            RtDeLfuReq req = {e->heap_size, pos, 0, e->max_rows};
            (void)de_as_lfu_sift((uint8_t *)e->row_meta, rm_len, (const uint8_t *)&req, (int64_t)sizeof(req));
        }
    } else {
        slot = (e->evict_policy == RT_DYN_EVICT_LRU) ? (int32_t)e->lru.tail : e->row_meta[0].p1;
        (void)de_as_ht_delete((uint8_t *)e->ht_keys, hk_len, (uint8_t *)e->ht_slots, hs_len, (int64_t)e->ht_mask,
                              e->slot_keys[slot]);
        e->evictions++;
        e->slot_keys[slot] = key;
        e->row_meta[slot].freq = 1u;
        e->row_meta[slot].tick = ++e->clock_tick;
        e->row_acc[slot] = 0.0f;
        RtDeHtInsReq ins = {(int64_t)e->ht_mask, key, slot};
        (void)de_as_ht_insert((uint8_t *)e->ht_keys, hk_len, (uint8_t *)e->ht_slots, hs_len, (const uint8_t *)&ins,
                              (int64_t)sizeof(ins));
        if (e->evict_policy == RT_DYN_EVICT_LRU) {
            (void)de_as_lru_touch((uint8_t *)&e->lru, (int64_t)sizeof(e->lru), (uint8_t *)e->row_meta, rm_len, slot, 0);
        } else {
            RtDeLfuReq req = {e->heap_size, 0, 1, e->max_rows};
            (void)de_as_lfu_sift((uint8_t *)e->row_meta, rm_len, (const uint8_t *)&req, (int64_t)sizeof(req));
        }
    }
    e->inserts++;
    return slot;
}

static inline void rt_dyn_emb_init_row(RtDynEmb *e, int32_t slot, int64_t key) {
    RtDeInitReq req = {slot, e->dim, (int64_t)e->dtype, e->seed, key, (uint64_t)e->init_scale_bits};
    (void)de_as_philox_init_row((uint8_t *)e->weights, (int64_t)e->w_bytes, (const uint8_t *)&req,
                                (int64_t)sizeof(req));
}

static bool rt_op_dyn_emb_create(RtState *st, int64_t max_rows, int64_t dim, RtDtype dtype, int evict_policy,
                                 double init_scale, uint64_t seed, uint64_t *out_h, char *errcode, char *errbuf,
                                 size_t errsz) {
    uint64_t s_bits = 0;
    memcpy(&s_bits, &init_scale, sizeof(s_bits));
    RtDeCreateReq req = {st->is_cuda ? 1 : 0, max_rows, dim, (int64_t)dtype, evict_policy, s_bits, seed, 0};
    RtDeCreatePlan plan = {0};
    int64_t rc =
        de_as_plan_create((const uint8_t *)&req, (int64_t)sizeof(req), (uint8_t *)&plan, (int64_t)sizeof(plan));
    if (rc == 1)
        return rt_op_err(errcode, errbuf, errsz, "ERR_INVALID_ARG", "DYN_EMB_CREATE not supported on CUDA backend");
    if (rc == 2) return rt_op_err(errcode, errbuf, errsz, "ERR_INVALID_ARG", "invalid DYN_EMB_CREATE args");
    if (rc == 3) return rt_op_err(errcode, errbuf, errsz, "ERR_RANGE", "DYN_EMB_CREATE table bytes overflow");
    if (rc == 4) return rt_op_err(errcode, errbuf, errsz, "ERR_RANGE", "DYN_EMB_CREATE hash table too large");
    if (rc != 0)
        return rt_op_err(errcode, errbuf, errsz, "ERR_RANGE",
                         "DYN_EMB_CREATE total table + metadata bytes exceed RT_MAX_SLOT_BYTES");

    int free_idx = -1;
    for (int i = 0; i < RT_DYN_EMB_MAX_TABLES; ++i) {
        if (!g_dyn_emb[i].in_use) {
            free_idx = i;
            break;
        }
    }
    if (free_idx < 0) return rt_op_err(errcode, errbuf, errsz, "ERR_OOM", "dynamic embedding table limit reached");

    void *weights = NULL;
    if (posix_memalign(&weights, 64, (size_t)plan.w_alloc) != 0) {
        return rt_op_err(errcode, errbuf, errsz, "ERR_OOM", "DYN_EMB_CREATE weights OOM");
    }
    memset(weights, 0, (size_t)plan.w_bytes);

    float *row_acc = (float *)calloc((size_t)max_rows, sizeof(float));
    int64_t *slot_keys = (int64_t *)calloc((size_t)max_rows, sizeof(int64_t));
    RtDeRowMeta *row_meta = (RtDeRowMeta *)calloc((size_t)max_rows, sizeof(RtDeRowMeta));
    int64_t *ht_keys = (int64_t *)malloc((size_t)plan.ht_cap * sizeof(int64_t));
    int32_t *ht_slots = (int32_t *)malloc((size_t)plan.ht_cap * sizeof(int32_t));
    if (!row_acc || !slot_keys || !row_meta || !ht_keys || !ht_slots) {
        free(weights);
        free(row_acc);
        free(slot_keys);
        free(row_meta);
        free(ht_keys);
        free(ht_slots);
        return rt_op_err(errcode, errbuf, errsz, "ERR_OOM", "DYN_EMB_CREATE metadata OOM");
    }
    memset(ht_slots, 0xFF, (size_t)plan.ht_cap * sizeof(int32_t));
    if (evict_policy == RT_DYN_EVICT_LRU) {
        for (int64_t i = 0; i < max_rows; ++i) {
            row_meta[i].p0 = -1;
            row_meta[i].p1 = -1;
        }
    }

    RtDynEmb *e = &g_dyn_emb[free_idx];
    uint64_t next_gen =
        (uint64_t)de_as_advance_gen((int64_t)(e->gen == 0u ? (st->handle_seed & RT_DYN_EMB_GEN_MASK) : e->gen));
    memset(e, 0, sizeof(*e));
    e->in_use = true;
    e->owner = g_rt_reg_owner;
    e->gen = next_gen;
    e->epoch = st->epoch_depth;
    e->max_rows = max_rows;
    e->dim = dim;
    e->dtype = dtype;
    e->evict_policy = evict_policy;
    e->init_scale_bits = (uint32_t)plan.scale_f32_bits;
    e->seed = seed;
    e->weights = weights;
    e->w_bytes = (size_t)plan.w_bytes;
    e->row_acc = row_acc;
    e->slot_keys = slot_keys;
    e->row_meta = row_meta;
    e->ht_cap = (size_t)plan.ht_cap;
    e->ht_mask = (size_t)plan.ht_cap - 1u;
    e->ht_keys = ht_keys;
    e->ht_slots = ht_slots;
    e->lru.head = -1;
    e->lru.tail = -1;
    e->total_bytes = (size_t)plan.total_bytes;

    size_t combined_bytes = st->active_bytes + rt_dyn_emb_active_bytes();
    if (combined_bytes > st->peak_bytes) st->peak_bytes = combined_bytes;
    *out_h = (uint64_t)de_as_make_handle(free_idx, (int64_t)e->gen);
    return true;
}

static bool rt_dyn_emb_validate_bags(const RtSlot *ids, const RtSlot *offsets, int64_t *out_B, int64_t *out_off0,
                                     int64_t *out_nnz, char *errcode, char *errbuf, size_t errsz) {
    if (!ids || !offsets)
        return rt_op_err(errcode, errbuf, errsz, "ERR_STALE_HANDLE", "stale DYN_EMB ids/offsets handle");
    if (ids->is_cuda || offsets->is_cuda)
        return rt_op_err(errcode, errbuf, errsz, "ERR_INVALID_ARG", "DYN_EMB requires CPU tensors");
    if (!rt_tbe_is_idx_dtype(ids->dtype) || !rt_tbe_is_idx_dtype(offsets->dtype)) {
        return rt_op_err(errcode, errbuf, errsz, "ERR_INVALID_ARG", "DYN_EMB ids/offsets must be i64 or i32");
    }
    int64_t is_i64 = (offsets->dtype == DT_I64) ? 1 : 0;
    RtDeBagReq req = {is_i64, offsets->numel, ids->numel};
    RtDeBagOut out = {0};
    int64_t rc =
        de_as_validate_bags((const uint8_t *)offsets->host_ptr, (int64_t)((size_t)offsets->numel * (is_i64 ? 8u : 4u)),
                            (const uint8_t *)&req, (int64_t)sizeof(req), (uint8_t *)&out, (int64_t)sizeof(out));
    if (rc == 1) return rt_op_err(errcode, errbuf, errsz, "ERR_RANGE", "DYN_EMB offsets must have at least 1 element");
    if (rc == 2) return rt_op_err(errcode, errbuf, errsz, "ERR_RANGE", "DYN_EMB offsets[0] out of range");
    if (rc != 0) return rt_op_err(errcode, errbuf, errsz, "ERR_RANGE", "DYN_EMB offsets non-monotonic or out of range");
    *out_B = out.b_cnt;
    *out_off0 = out.off0;
    *out_nnz = out.nnz;
    return true;
}

static inline void rt_dyn_emb_accum_row(float *dst, const void *weights, RtDtype dtype, int32_t slot, int64_t D) {
#if defined(__clang__)
#pragma STDC FP_CONTRACT OFF
#endif
    int64_t d = 0;
    if (dtype == DT_F32) {
        const float *src = (const float *)weights + (int64_t)slot * D;
#if defined(__AVX512F__)
        for (; d + 16 <= D; d += 16)
            _mm512_storeu_ps(dst + d, _mm512_add_ps(_mm512_loadu_ps(dst + d), _mm512_loadu_ps(src + d)));
#endif
        for (; d < D; ++d) dst[d] += src[d];
    } else {
        const uint16_t *src = (const uint16_t *)weights + (int64_t)slot * D;
#if defined(__AVX512F__)
        for (; d + 16 <= D; d += 16)
            _mm512_storeu_ps(dst + d, _mm512_add_ps(_mm512_loadu_ps(dst + d), rt_avx512_load_bf16_as_f32(src + d)));
#endif
        for (; d < D; ++d) dst[d] += rt_bf16_to_f32(src[d]);
    }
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
            if (k < pf_stop && c->resolved[k + c->pf_dist] >= 0) {
                rt_tbe_prefetch_row((const uint8_t *)c->weights + (int64_t)c->resolved[k + c->pf_dist] * row_bytes,
                                    row_bytes);
            }
            if (c->resolved[k] >= 0) rt_dyn_emb_accum_row(dst, c->weights, c->dtype, c->resolved[k], D);
        }
        if (c->mode == 1 && (s1 - s0) > 1) rt_dyn_emb_scale_row(dst, D, 1.0f / (float)(s1 - s0));
    }
}

static bool rt_op_dyn_emb_lookup(RtState *st, RtDynEmb *e, const RtSlot *ids, const RtSlot *offsets, int mode,
                                 bool insert_missing, uint64_t *out_h, char *errcode, char *errbuf, size_t errsz) {
    if (!e || (mode != 0 && mode != 1))
        return rt_op_err(errcode, errbuf, errsz, "ERR_INVALID_ARG", "invalid DYN_EMB_LOOKUP args");
    int64_t B = 0, off0 = 0, nnz = 0;
    if (!rt_dyn_emb_validate_bags(ids, offsets, &B, &off0, &nnz, errcode, errbuf, errsz)) return false;
    int64_t D = e->dim, out_numel = 0;
    if (__builtin_mul_overflow(B, D, &out_numel))
        return rt_op_err(errcode, errbuf, errsz, "ERR_RANGE", "DYN_EMB_LOOKUP output overflow");
    bool need_zero = (out_numel == 0 || nnz == 0);
    int out_slot = rt_alloc_slot_ex(st, DT_F32, out_numel, need_zero, out_h, errbuf, errsz);
    if (out_slot < 0) return rt_op_err(errcode, NULL, 0, "ERR_OOM", "");
    if (need_zero) return true;

    float *out = (float *)st->slots[out_slot].host_ptr;
    const int64_t *idx64 = (ids->dtype == DT_I64) ? (const int64_t *)ids->host_ptr : NULL;
    const int32_t *idx32 = (ids->dtype == DT_I32) ? (const int32_t *)ids->host_ptr : NULL;
    int64_t work_elems = 0;
    if (__builtin_mul_overflow(nnz, D, &work_elems)) work_elems = INT64_MAX;
    bool can_batch = (!insert_missing || (e->size <= e->max_rows - nnz));
    if (can_batch && B >= 4 && work_elems >= 8192) {
        int32_t *resolved = (int32_t *)malloc((size_t)nnz * sizeof(int32_t));
        if (resolved) {
            for (int64_t i = 0; i < nnz; ++i) {
                int64_t key = rt_tbe_idx_at(idx64, idx32, off0 + i);
                int32_t sl = rt_dyn_emb_ht_find(e, key);
                if (sl >= 0) {
                    e->hits++;
                    rt_dyn_emb_touch_hit(e, sl);
                    resolved[i] = sl;
                } else {
                    e->misses++;
                    if (insert_missing) {
                        sl = rt_dyn_emb_alloc_or_evict(e, key);
                        rt_dyn_emb_init_row(e, sl, key);
                        resolved[i] = sl;
                    } else resolved[i] = -1;
                }
            }
            RtDynEmbGatherCtx gctx = {
                e->weights, e->dtype,
                resolved,   offsets,
                out,        B,
                D,          off0,
                mode,       rt_tbe_prefetch_distance((size_t)e->max_rows * (size_t)D * rt_dtype_size(e->dtype))};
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
            int64_t key = rt_tbe_idx_at(idx64, idx32, k);
            int32_t sl = rt_dyn_emb_ht_find(e, key);
            if (sl >= 0) {
                e->hits++;
                rt_dyn_emb_touch_hit(e, sl);
                rt_dyn_emb_accum_row(dst, e->weights, e->dtype, sl, D);
            } else {
                e->misses++;
                if (insert_missing) {
                    sl = rt_dyn_emb_alloc_or_evict(e, key);
                    rt_dyn_emb_init_row(e, sl, key);
                    rt_dyn_emb_accum_row(dst, e->weights, e->dtype, sl, D);
                }
            }
        }
        if (mode == 1 && (s1 - s0) > 1) rt_dyn_emb_scale_row(dst, D, 1.0f / (float)(s1 - s0));
    }
    return true;
}

static bool rt_op_dyn_emb_bwd_adagrad(RtState *st, RtDynEmb *e, const RtSlot *dout, const RtSlot *ids,
                                      const RtSlot *offsets, double lr, double eps, double wd, int mode,
                                      int64_t *out_active, char *errcode, char *errbuf, size_t errsz) {
    (void)st;
    if (!dout) return rt_op_err(errcode, errbuf, errsz, "ERR_STALE_HANDLE", "stale DYN_EMB dout handle");
    if (!e) return rt_op_err(errcode, errbuf, errsz, "ERR_INVALID_ARG", "invalid DYN_EMB_BWD_ADAGRAD args");
    uint64_t lr_b = 0, eps_b = 0, wd_b = 0;
    memcpy(&lr_b, &lr, 8);
    memcpy(&eps_b, &eps, 8);
    memcpy(&wd_b, &wd, 8);
    RtDeBwdReq req = {
        dout->is_cuda ? 1 : 0, (int64_t)dout->dtype, dout->numel, mode, lr_b, eps_b, wd_b, -1, 0, e->dim, e->size};
    RtDeBwdPlan plan = {0};
    int64_t rc = de_as_plan_bwd((const uint8_t *)&req, (int64_t)sizeof(req), (uint8_t *)&plan, (int64_t)sizeof(plan));
    if (rc == 1) return rt_op_err(errcode, errbuf, errsz, "ERR_INVALID_ARG", "invalid DYN_EMB_BWD_ADAGRAD args");
    if (rc == 2)
        return rt_op_err(errcode, errbuf, errsz, "ERR_INVALID_ARG", "invalid narrowed DYN_EMB_BWD_ADAGRAD args");
    int64_t B = 0, off0 = 0, nnz = 0;
    if (!rt_dyn_emb_validate_bags(ids, offsets, &B, &off0, &nnz, errcode, errbuf, errsz)) return false;
    req.b_cnt = B;
    req.nnz = nnz;
    rc = de_as_plan_bwd((const uint8_t *)&req, (int64_t)sizeof(req), (uint8_t *)&plan, (int64_t)sizeof(plan));
    if (rc == 3) return rt_op_err(errcode, errbuf, errsz, "ERR_RANGE", "DYN_EMB_BWD_ADAGRAD dout size mismatch");
    if (rc == 4) return rt_op_err(errcode, errbuf, errsz, "ERR_OOM", "DYN_EMB_BWD_ADAGRAD active scratch overflow");
    if (rc == 5) {
        if (out_active) *out_active = 0;
        return true;
    }

    float lrf = 0.0f, epsf = 0.0f, wdf = 0.0f;
    uint32_t lu = (uint32_t)plan.lrf_bits, eu = (uint32_t)plan.epsf_bits, wu = (uint32_t)plan.wdf_bits;
    memcpy(&lrf, &lu, 4);
    memcpy(&epsf, &eu, 4);
    memcpy(&wdf, &wu, 4);
    int64_t D = e->dim;
    size_t ht_cap = (size_t)plan.ht_cap;
    size_t ht_bytes = ht_cap * 12u;
    uint8_t *ht = (uint8_t *)malloc(ht_bytes);
    int32_t *active_slots = (int32_t *)malloc((size_t)plan.cap_act * sizeof(int32_t));
    float *active_grads = (float *)malloc((size_t)plan.grad_elems * sizeof(float));
    float *wf32 = (e->dtype != DT_F32 && D > 256) ? (float *)malloc((size_t)D * sizeof(float)) : NULL;
    if (!ht || !active_slots || !active_grads || (e->dtype != DT_F32 && D > 256 && !wf32)) {
        free(ht);
        free(active_slots);
        free(active_grads);
        free(wf32);
        return rt_op_err(errcode, errbuf, errsz, "ERR_OOM", "DYN_EMB_BWD_ADAGRAD scratch OOM");
    }
    memset(ht, 0xFF, ht_cap * 4u);

    const float *dout_p = (const float *)dout->host_ptr;
    const int64_t *idx64 = (ids->dtype == DT_I64) ? (const int64_t *)ids->host_ptr : NULL;
    const int32_t *idx32 = (ids->dtype == DT_I32) ? (const int32_t *)ids->host_ptr : NULL;
    int64_t n_act = 0;
    for (int64_t b = 0; b < B; ++b) {
        int64_t s0 = rt_read_idx_elem(offsets, b), s1 = rt_read_idx_elem(offsets, b + 1);
        if (s0 >= s1) continue;
        const float *gsrc = dout_p + b * D;
        float inv_cnt = (mode == 1) ? (1.0f / (float)(s1 - s0)) : 1.0f;
        for (int64_t k = s0; k < s1; ++k) {
            int32_t sl = rt_dyn_emb_ht_find(e, rt_tbe_idx_at(idx64, idx32, k));
            if (sl < 0) continue;
            RtDeDedupReq dreq = {(int64_t)(ht_cap - 1u), sl, n_act, 0};
            int64_t act_idx = de_as_bwd_dedup_slot(ht, (int64_t)ht_bytes, (uint8_t *)active_slots,
                                                   (int64_t)((size_t)plan.cap_act * sizeof(int32_t)), (uint8_t *)&dreq,
                                                   (int64_t)sizeof(dreq));
            if (act_idx < 0) continue;
            if (dreq.is_new) {
                n_act++;
                memset(active_grads + act_idx * D, 0, (size_t)D * sizeof(float));
            }
            rt_tbe_accum_grad(active_grads + act_idx * D, gsrc, D, inv_cnt);
        }
    }
    float inv_d = 1.0f / (float)D;
    for (int64_t u = 0; u < n_act; ++u) {
        int32_t sl = active_slots[u];
        rt_tbe_adagrad_update_row_ex(e->weights, e->dtype, (int64_t)sl, &e->row_acc[sl], active_grads + u * D, wf32, D,
                                     lrf, epsf, wdf, inv_d, 0, 0u, 0u);
    }
    free(ht);
    free(active_slots);
    free(active_grads);
    free(wf32);
    if (out_active) *out_active = n_act;
    return true;
}

static bool rt_op_dyn_emb_export(RtState *st, const RtDynEmb *e, uint64_t *out_keys_h, uint64_t *out_w_h, char *errcode,
                                 char *errbuf, size_t errsz) {
    if (st->is_cuda || !e) return rt_op_err(errcode, errbuf, errsz, "ERR_INVALID_ARG", "invalid DYN_EMB_EXPORT args");
    int64_t n = e->size, w_numel = 0;
    if (__builtin_mul_overflow(n, e->dim, &w_numel))
        return rt_op_err(errcode, errbuf, errsz, "ERR_RANGE", "DYN_EMB_EXPORT overflow");
    int ks = rt_alloc_slot_ex(st, DT_I64, n, false, out_keys_h, errbuf, errsz);
    if (ks < 0) return rt_op_err(errcode, NULL, 0, "ERR_OOM", "");
    int ws = rt_alloc_slot_ex(st, e->dtype, w_numel, false, out_w_h, errbuf, errsz);
    if (ws < 0) {
        rt_free_slot_idx(st, ks);
        *out_keys_h = 0;
        return rt_op_err(errcode, NULL, 0, "ERR_OOM", "");
    }
    if (n > 0) {
        memcpy(st->slots[ks].host_ptr, e->slot_keys, (size_t)n * sizeof(int64_t));
        memcpy(st->slots[ws].host_ptr, e->weights, (size_t)w_numel * rt_dtype_size(e->dtype));
    }
    return true;
}

static bool rt_op_dyn_emb_import(RtState *st, RtDynEmb *e, const RtSlot *keys, const RtSlot *weights,
                                 int64_t *out_imported, char *errcode, char *errbuf, size_t errsz) {
    (void)st;
    if (!keys || !weights)
        return rt_op_err(errcode, errbuf, errsz, "ERR_STALE_HANDLE", "stale DYN_EMB_IMPORT keys/weights handle");
    if (!e || keys->is_cuda || weights->is_cuda || !rt_tbe_is_idx_dtype(keys->dtype) || weights->dtype != e->dtype) {
        return rt_op_err(errcode, errbuf, errsz, "ERR_INVALID_ARG",
                         "DYN_EMB_IMPORT requires CPU i64/i32 keys and matching-dtype weights");
    }
    int64_t n = keys->numel, w_need = 0;
    if (__builtin_mul_overflow(n, e->dim, &w_need) || weights->numel < w_need) {
        return rt_op_err(errcode, errbuf, errsz, "ERR_RANGE", "DYN_EMB_IMPORT weights too small");
    }
    size_t row_bytes = (size_t)e->dim * rt_dtype_size(e->dtype);
    const uint8_t *src_bytes = (const uint8_t *)weights->host_ptr;
    uint8_t *dst_bytes = (uint8_t *)e->weights;
    const int64_t *k64 = (keys->dtype == DT_I64) ? (const int64_t *)keys->host_ptr : NULL;
    const int32_t *k32 = (keys->dtype == DT_I32) ? (const int32_t *)keys->host_ptr : NULL;
    for (int64_t i = 0; i < n; ++i) {
        int64_t key = rt_tbe_idx_at(k64, k32, i);
        int32_t sl = rt_dyn_emb_ht_find(e, key);
        if (sl >= 0) {
            e->row_acc[sl] = 0.0f;
            rt_dyn_emb_touch_hit(e, sl);
        } else sl = rt_dyn_emb_alloc_or_evict(e, key);
        memcpy(dst_bytes + (size_t)sl * row_bytes, src_bytes + (size_t)i * row_bytes, row_bytes);
    }
    if (out_imported) *out_imported = n;
    return true;
}

RT_NOINLINE static int rt_dyn_emb_try_dispatch(RtState *st, const char *verb, char **toks, int ntoks, char *payload,
                                               size_t payload_sz, char *errcode, char *errbuf, size_t errsz) {
    int64_t vid = de_as_match_verb((const uint8_t *)verb, (int64_t)strlen(verb));
    if (vid == 0) return 0;
    if (vid == 1) {
        if (ntoks != 9) {
            rt_op_errf(errcode, errbuf, errsz, "ERR_PARSE",
                       "DYN_EMB_CREATE expects 6 args: <max_rows> <dim> <dtype> <evict_policy> <init_scale> <seed>");
            return -1;
        }
        int64_t max_rows = 0, dim = 0;
        RtDtype dt;
        AlienArg scale_a;
        uint64_t seed = 0;
        if (!rt_parse_i64(toks[3], &max_rows) || !rt_parse_i64(toks[4], &dim) || !rt_parse_dtype(toks[5], &dt) ||
            !rt_parse_scalar_val(DT_F64, toks[7], &scale_a) || !rt_parse_u64(toks[8], &seed)) {
            rt_op_errf(errcode, errbuf, errsz, "ERR_PARSE", "bad DYN_EMB_CREATE args");
            return -1;
        }
        int64_t policy = de_as_parse_policy((const uint8_t *)toks[6], (int64_t)strlen(toks[6]));
        if (policy < 0) {
            rt_op_errf(errcode, errbuf, errsz, "ERR_INVALID_ARG", "DYN_EMB_CREATE evict_policy must be lru or lfu");
            return -1;
        }
        uint64_t h = 0;
        if (!rt_op_dyn_emb_create(st, max_rows, dim, dt, (int)policy, scale_a.val.f64, seed, &h, errcode, errbuf,
                                  errsz))
            return -1;
        snprintf(payload, payload_sz, "%" PRIu64, h);
        return 1;
    }
    if (vid == 2) {
        if (ntoks != 8) {
            rt_op_errf(errcode, errbuf, errsz, "ERR_PARSE",
                       "DYN_EMB_LOOKUP expects 5 args: <h> <ids_h> <offsets_h> <mode> <insert_missing>");
            return -1;
        }
        uint64_t h = 0, ids_h = 0, offs_h = 0;
        int64_t mode = 0, ins = 0;
        if (!rt_parse_u64(toks[3], &h) || !rt_parse_u64(toks[4], &ids_h) || !rt_parse_u64(toks[5], &offs_h) ||
            !rt_parse_i64(toks[6], &mode) || !rt_parse_i64(toks[7], &ins) || (mode != 0 && mode != 1) ||
            (ins != 0 && ins != 1)) {
            rt_op_errf(errcode, errbuf, errsz, "ERR_PARSE", "bad DYN_EMB_LOOKUP args");
            return -1;
        }
        RtDynEmb *e = rt_dyn_emb_lookup(h);
        if (!e) {
            rt_op_errf(errcode, errbuf, errsz, "ERR_STALE_HANDLE", "stale DYN_EMB handle");
            return -1;
        }
        uint64_t out_h = 0;
        if (!rt_op_dyn_emb_lookup(st, e, rt_lookup_handle(st, ids_h), rt_lookup_handle(st, offs_h), (int)mode, ins != 0,
                                  &out_h, errcode, errbuf, errsz))
            return -1;
        snprintf(payload, payload_sz, "%" PRIu64, out_h);
        return 1;
    }
    if (vid == 3) {
        if (ntoks != 11) {
            rt_op_errf(errcode, errbuf, errsz, "ERR_PARSE",
                       "DYN_EMB_BWD_ADAGRAD expects 8 args: <h> <dout_h> <ids_h> <offsets_h> <lr> <eps> <wd> <mode>");
            return -1;
        }
        uint64_t h = 0, dout_h = 0, ids_h = 0, offs_h = 0;
        AlienArg lr_a, eps_a, wd_a;
        int64_t mode = 0;
        if (!rt_parse_u64(toks[3], &h) || !rt_parse_u64(toks[4], &dout_h) || !rt_parse_u64(toks[5], &ids_h) ||
            !rt_parse_u64(toks[6], &offs_h) || !rt_parse_scalar_val(DT_F64, toks[7], &lr_a) ||
            !rt_parse_scalar_val(DT_F64, toks[8], &eps_a) || !rt_parse_scalar_val(DT_F64, toks[9], &wd_a) ||
            !rt_parse_i64(toks[10], &mode) || (mode != 0 && mode != 1)) {
            rt_op_errf(errcode, errbuf, errsz, "ERR_PARSE", "bad DYN_EMB_BWD_ADAGRAD args");
            return -1;
        }
        RtDynEmb *e = rt_dyn_emb_lookup(h);
        if (!e) {
            rt_op_errf(errcode, errbuf, errsz, "ERR_STALE_HANDLE", "stale DYN_EMB handle");
            return -1;
        }
        int64_t n_act = 0;
        if (!rt_op_dyn_emb_bwd_adagrad(st, e, rt_lookup_handle(st, dout_h), rt_lookup_handle(st, ids_h),
                                       rt_lookup_handle(st, offs_h), lr_a.val.f64, eps_a.val.f64, wd_a.val.f64,
                                       (int)mode, &n_act, errcode, errbuf, errsz))
            return -1;
        snprintf(payload, payload_sz, "%" PRId64, n_act);
        return 1;
    }
    if (vid == 4) {
        uint64_t h = 0;
        if (ntoks != 4 || !rt_parse_u64(toks[3], &h)) {
            rt_op_errf(errcode, errbuf, errsz, "ERR_PARSE", "DYN_EMB_STATS expects 1 handle");
            return -1;
        }
        RtDynEmb *e = rt_dyn_emb_lookup(h);
        if (!e) {
            rt_op_errf(errcode, errbuf, errsz, "ERR_STALE_HANDLE", "stale DYN_EMB handle");
            return -1;
        }
        snprintf(payload, payload_sz,
                 "size=%" PRId64 " cap=%" PRId64 " hits=%" PRIu64 " misses=%" PRIu64 " inserts=%" PRIu64
                 " evictions=%" PRIu64,
                 e->size, e->max_rows, e->hits, e->misses, e->inserts, e->evictions);
        return 1;
    }
    if (vid == 5) {
        uint64_t h = 0;
        if (ntoks != 4 || !rt_parse_u64(toks[3], &h)) {
            rt_op_errf(errcode, errbuf, errsz, "ERR_PARSE", "DYN_EMB_EXPORT expects 1 handle");
            return -1;
        }
        RtDynEmb *e = rt_dyn_emb_lookup(h);
        if (!e) {
            rt_op_errf(errcode, errbuf, errsz, "ERR_STALE_HANDLE", "stale DYN_EMB handle");
            return -1;
        }
        uint64_t keys_h = 0, w_h = 0;
        if (!rt_op_dyn_emb_export(st, e, &keys_h, &w_h, errcode, errbuf, errsz)) return -1;
        snprintf(payload, payload_sz, "%" PRIu64 " %" PRIu64, keys_h, w_h);
        return 1;
    }
    if (vid == 6) {
        uint64_t h = 0, keys_h = 0, w_h = 0;
        if (ntoks != 6 || !rt_parse_u64(toks[3], &h) || !rt_parse_u64(toks[4], &keys_h) ||
            !rt_parse_u64(toks[5], &w_h)) {
            rt_op_errf(errcode, errbuf, errsz, "ERR_PARSE", "DYN_EMB_IMPORT expects 3 args: <h> <keys_h> <weights_h>");
            return -1;
        }
        RtDynEmb *e = rt_dyn_emb_lookup(h);
        if (!e) {
            rt_op_errf(errcode, errbuf, errsz, "ERR_STALE_HANDLE", "stale DYN_EMB handle");
            return -1;
        }
        int64_t n_imp = 0;
        if (!rt_op_dyn_emb_import(st, e, rt_lookup_handle(st, keys_h), rt_lookup_handle(st, w_h), &n_imp, errcode,
                                  errbuf, errsz))
            return -1;
        snprintf(payload, payload_sz, "%" PRId64, n_imp);
        return 1;
    }
    if (vid == 7) {
        uint64_t h = 0;
        if (ntoks != 4 || !rt_parse_u64(toks[3], &h)) {
            rt_op_errf(errcode, errbuf, errsz, "ERR_PARSE", "DYN_EMB_FREE expects 1 handle");
            return -1;
        }
        if (!rt_dyn_emb_try_free(st, h)) {
            rt_op_errf(errcode, errbuf, errsz, "ERR_STALE_HANDLE", "stale DYN_EMB handle");
            return -1;
        }
        payload[0] = '\0';
        return 1;
    }
    rt_op_errf(errcode, errbuf, errsz, "ERR_PARSE", "unknown DYN_EMB verb");
    return -1;
}

#endif /* ALIEN_ML_RT_DYN_EMB_H */
