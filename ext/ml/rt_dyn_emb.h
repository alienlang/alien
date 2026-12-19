#ifndef ALIEN_ML_RT_DYN_EMB_H
#define ALIEN_ML_RT_DYN_EMB_H

#include "rt_tbe_ops.h"

/* -------------------------------------------------------------------------
 * Collisionless Dynamic Hash-Table Embedding Engine (TorchRec / HPS analogue)
 *
 * Streams unbounded signed 64-bit IDs with zero hash collisions inside a
 * fixed-capacity row arena [max_rows, D]:
 *   - Open-addressing 64-bit key hash table (load <= 0.50) with Knuth
 *     backward-shift deletion (zero tombstones; full 64-bit key range
 *     including -1 and INT64_MIN).
 *   - Exact O(1) LRU doubly-linked list or exact O(log N) LFU indexed
 *     min-heap (LRU tie-breaking on equal frequency).
 *   - Deterministic counter-based Philox-4x32-10 row initialization
 *     matching lib/ml/dyn_emb.aln bit-for-bit.
 *   - Sparse active-row RowWiseAdagrad backward (f32 / bf16).
 *   - Generation-tagged handles with low RT_HANDLE_SLOT_BITS == 0 so they
 *     never alias RtSlot handles yet participate seamlessly in FREE,
 *     EPOCH_KEEP, EPOCH_POP, and daemon shutdown cleanup.
 * ------------------------------------------------------------------------- */

#define RT_DYN_EMB_MAX_TABLES 63
#define RT_DYN_EMB_MAX_ROWS ((int64_t)(1LL << 29))
#define RT_DYN_EMB_MAX_DIM 65536
#define RT_DYN_EMB_GEN_SHIFT (RT_HANDLE_SLOT_BITS + 6)
#define RT_DYN_EMB_GEN_MASK ((UINT64_C(1) << (59 - RT_DYN_EMB_GEN_SHIFT)) - 1)

enum {
    RT_DYN_EVICT_LRU = 0,
    RT_DYN_EVICT_LFU = 1
};

typedef struct {
    bool in_use;
    uint64_t gen;
    int epoch;

    int64_t max_rows;
    int64_t dim;
    RtDtype dtype;      /* DT_F32 or DT_BF16 */
    int evict_policy;   /* RT_DYN_EVICT_LRU or RT_DYN_EVICT_LFU */
    float init_scale;
    uint64_t seed;

    /* Dense live row storage for slots [0 .. size - 1] inside [0 .. max_rows - 1]. */
    void *weights;      /* max_rows * dim * elem_size (64B aligned) */
    float *row_acc;     /* max_rows RowWiseAdagrad accumulators */
    int64_t *slot_keys; /* max_rows */
    uint64_t *slot_freq;/* max_rows */
    uint64_t *slot_tick;/* max_rows */
    int64_t size;
    uint64_t clock_tick;

    /* Open-addressing hash table: ht_slots[p] >= 0 is live row slot, -1 is empty. */
    size_t ht_cap;
    size_t ht_mask;
    int64_t *ht_keys;
    int32_t *ht_slots;

    /* O(1) LRU doubly-linked list (allocated only when evict_policy == LRU). */
    int32_t *lru_prev;
    int32_t *lru_next;
    int32_t lru_head;   /* most recently used */
    int32_t lru_tail;   /* least recently used */

    /* O(log N) LFU indexed min-heap (allocated only when evict_policy == LFU). */
    int32_t *heap_slots;
    int32_t *slot_heap_pos;
    int64_t heap_size;

    /* Lifetime telemetry counters. */
    uint64_t hits;
    uint64_t misses;
    uint64_t inserts;
    uint64_t evictions;
    size_t total_bytes; /* weights + all metadata allocations */
    const void *owner;  /* creating in-process context (g_rt_reg_owner), NULL in the daemon */
} RtDynEmb;

static RtDynEmb g_dyn_emb[RT_DYN_EMB_MAX_TABLES];

static inline uint64_t rt_dyn_emb_advance_gen(uint64_t gen) {
    gen = (gen + 1u) & RT_DYN_EMB_GEN_MASK;
    return gen == 0u ? 1u : gen;
}

/* Low RT_HANDLE_SLOT_BITS are always 0 so rt_lookup_handle() always returns NULL. */
static inline uint64_t rt_dyn_emb_make_handle(int idx, uint64_t gen) {
    return (gen << RT_DYN_EMB_GEN_SHIFT) | ((uint64_t)(idx + 1) << RT_HANDLE_SLOT_BITS);
}

static inline bool rt_dyn_emb_is_handle_shape(uint64_t h) {
    if ((h & (uint64_t)(RT_MAX_SLOTS - 1)) != 0u) return false;
    uint64_t idx1 = (h >> RT_HANDLE_SLOT_BITS) & 0x3Fu;
    uint64_t gen = h >> RT_DYN_EMB_GEN_SHIFT;
    return idx1 >= 1u && idx1 <= (uint64_t)RT_DYN_EMB_MAX_TABLES && gen != 0u;
}

static inline RtDynEmb *rt_dyn_emb_lookup(uint64_t h) {
    if (!rt_dyn_emb_is_handle_shape(h)) return NULL;
    int idx = (int)(((h >> RT_HANDLE_SLOT_BITS) & 0x3Fu) - 1u);
    uint64_t gen = h >> RT_DYN_EMB_GEN_SHIFT;
    RtDynEmb *e = &g_dyn_emb[idx];
    if (!e->in_use || e->gen != gen || e->owner != g_rt_reg_owner) return NULL;
    return e;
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
    free(e->slot_freq);
    free(e->slot_tick);
    free(e->ht_keys);
    free(e->ht_slots);
    free(e->lru_prev);
    free(e->lru_next);
    free(e->heap_slots);
    free(e->slot_heap_pos);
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
    if (e && e->epoch == cur_epoch) {
        e->epoch = st->epoch_depth;
    }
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
        if (g_dyn_emb[i].in_use) {
            rt_dyn_emb_free_entry(&g_dyn_emb[i]);
        }
    }
}

/* Releases the tables one in-process context created (its destroy while other contexts stay live). */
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

/* -------------------------------------------------------------------------
 * Hash Table (64-bit key open addressing + backward-shift delete)
 * ------------------------------------------------------------------------- */

static inline uint64_t rt_dyn_emb_hash64(int64_t key) {
    uint64_t x = (uint64_t)key;
    x ^= x >> 33;
    x *= UINT64_C(0xff51afd7ed558ccd);
    x ^= x >> 33;
    x *= UINT64_C(0xc4ceb9fe1a85ec53);
    x ^= x >> 33;
    return x;
}

static inline int32_t rt_dyn_emb_ht_find(const RtDynEmb *e, int64_t key) {
    size_t mask = e->ht_mask;
    size_t pos = (size_t)rt_dyn_emb_hash64(key) & mask;
    for (;;) {
        int32_t sl = e->ht_slots[pos];
        if (sl < 0) return -1;
        if (e->ht_keys[pos] == key) return sl;
        pos = (pos + 1u) & mask;
    }
}

static inline void rt_dyn_emb_ht_insert(RtDynEmb *e, int64_t key, int32_t slot) {
    size_t mask = e->ht_mask;
    size_t pos = (size_t)rt_dyn_emb_hash64(key) & mask;
    for (;;) {
        if (e->ht_slots[pos] < 0) {
            e->ht_keys[pos] = key;
            e->ht_slots[pos] = slot;
            return;
        }
        pos = (pos + 1u) & mask;
    }
}

static inline void rt_dyn_emb_ht_delete(RtDynEmb *e, int64_t key) {
    size_t mask = e->ht_mask;
    size_t i = (size_t)rt_dyn_emb_hash64(key) & mask;
    for (;;) {
        if (e->ht_slots[i] < 0) return;
        if (e->ht_keys[i] == key) break;
        i = (i + 1u) & mask;
    }
    size_t j = i;
    for (;;) {
        j = (j + 1u) & mask;
        if (e->ht_slots[j] < 0) break;
        size_t home = (size_t)rt_dyn_emb_hash64(e->ht_keys[j]) & mask;
        if (((i - home) & mask) < ((j - home) & mask)) {
            e->ht_keys[i] = e->ht_keys[j];
            e->ht_slots[i] = e->ht_slots[j];
            i = j;
        }
    }
    e->ht_slots[i] = -1;
}

/* -------------------------------------------------------------------------
 * Eviction Policies: O(1) LRU Doubly-Linked List & O(log N) LFU Min-Heap
 * ------------------------------------------------------------------------- */

static inline void rt_dyn_emb_lru_remove(RtDynEmb *e, int32_t slot) {
    int32_t p = e->lru_prev[slot];
    int32_t n = e->lru_next[slot];
    if (p >= 0) e->lru_next[p] = n;
    else e->lru_head = n;
    if (n >= 0) e->lru_prev[n] = p;
    else e->lru_tail = p;
    e->lru_prev[slot] = -1;
    e->lru_next[slot] = -1;
}

static inline void rt_dyn_emb_lru_push_front(RtDynEmb *e, int32_t slot) {
    e->lru_prev[slot] = -1;
    e->lru_next[slot] = e->lru_head;
    if (e->lru_head >= 0) e->lru_prev[e->lru_head] = slot;
    else e->lru_tail = slot;
    e->lru_head = slot;
}

static inline void rt_dyn_emb_lru_touch(RtDynEmb *e, int32_t slot) {
    if (e->lru_head == slot) return;
    rt_dyn_emb_lru_remove(e, slot);
    rt_dyn_emb_lru_push_front(e, slot);
}

static inline bool rt_dyn_emb_lfu_less(const RtDynEmb *e, int32_t s1, int32_t s2) {
    uint64_t f1 = e->slot_freq[s1], f2 = e->slot_freq[s2];
    if (f1 != f2) return f1 < f2;
    return e->slot_tick[s1] < e->slot_tick[s2];
}

static inline void rt_dyn_emb_heap_swap(RtDynEmb *e, int64_t p1, int64_t p2) {
    int32_t s1 = e->heap_slots[p1];
    int32_t s2 = e->heap_slots[p2];
    e->heap_slots[p1] = s2;
    e->heap_slots[p2] = s1;
    e->slot_heap_pos[s2] = (int32_t)p1;
    e->slot_heap_pos[s1] = (int32_t)p2;
}

static inline void rt_dyn_emb_heap_sift_up(RtDynEmb *e, int64_t pos) {
    while (pos > 0) {
        int64_t par = (pos - 1) >> 1;
        if (!rt_dyn_emb_lfu_less(e, e->heap_slots[pos], e->heap_slots[par])) break;
        rt_dyn_emb_heap_swap(e, pos, par);
        pos = par;
    }
}

static inline void rt_dyn_emb_heap_sift_down(RtDynEmb *e, int64_t pos) {
    int64_t n = e->heap_size;
    for (;;) {
        int64_t l = (pos << 1) + 1;
        if (l >= n) break;
        int64_t r = l + 1;
        int64_t best = l;
        if (r < n && rt_dyn_emb_lfu_less(e, e->heap_slots[r], e->heap_slots[l])) {
            best = r;
        }
        if (!rt_dyn_emb_lfu_less(e, e->heap_slots[best], e->heap_slots[pos])) break;
        rt_dyn_emb_heap_swap(e, pos, best);
        pos = best;
    }
}

static inline void rt_dyn_emb_touch_hit(RtDynEmb *e, int32_t slot) {
    e->slot_freq[slot]++;
    e->slot_tick[slot] = ++e->clock_tick;
    if (e->evict_policy == RT_DYN_EVICT_LRU) {
        rt_dyn_emb_lru_touch(e, slot);
    } else {
        rt_dyn_emb_heap_sift_down(e, (int64_t)e->slot_heap_pos[slot]);
    }
}

/* Allocates a free slot or evicts the LRU/LFU victim when at capacity.
 * Registers key in the hash table, initializes freq=1, tick=++clock, and zeroes row_acc. */
static inline int32_t rt_dyn_emb_alloc_or_evict(RtDynEmb *e, int64_t key) {
    int32_t slot = 0;
    if (e->size < e->max_rows) {
        slot = (int32_t)e->size++;
        e->slot_keys[slot] = key;
        e->slot_freq[slot] = 1u;
        e->slot_tick[slot] = ++e->clock_tick;
        e->row_acc[slot] = 0.0f;
        rt_dyn_emb_ht_insert(e, key, slot);
        if (e->evict_policy == RT_DYN_EVICT_LRU) {
            rt_dyn_emb_lru_push_front(e, slot);
        } else {
            int64_t pos = e->heap_size++;
            e->heap_slots[pos] = slot;
            e->slot_heap_pos[slot] = (int32_t)pos;
            rt_dyn_emb_heap_sift_up(e, pos);
        }
    } else {
        if (e->evict_policy == RT_DYN_EVICT_LRU) {
            slot = e->lru_tail;
        } else {
            slot = e->heap_slots[0];
        }
        int64_t old_key = e->slot_keys[slot];
        rt_dyn_emb_ht_delete(e, old_key);
        e->evictions++;
        e->slot_keys[slot] = key;
        e->slot_freq[slot] = 1u;
        e->slot_tick[slot] = ++e->clock_tick;
        e->row_acc[slot] = 0.0f;
        rt_dyn_emb_ht_insert(e, key, slot);
        if (e->evict_policy == RT_DYN_EVICT_LRU) {
            rt_dyn_emb_lru_touch(e, slot);
        } else {
            /* New entry has freq=1 and newest tick; sift down from root 0. */
            rt_dyn_emb_heap_sift_down(e, 0);
        }
    }
    e->inserts++;
    return slot;
}

/* -------------------------------------------------------------------------
 * Deterministic Philox-4x32-10 Row Initialization (matches ml.dyn_emb)
 * ------------------------------------------------------------------------- */

static inline void rt_dyn_emb_init_row(RtDynEmb *e, int32_t slot, int64_t key) {
#if defined(__clang__)
#pragma STDC FP_CONTRACT OFF
#endif
    int64_t D = e->dim;
    uint32_t k0 = (uint32_t)(e->seed & 0xFFFFFFFFu);
    uint32_t k1 = (uint32_t)(e->seed >> 32);
    uint32_t id_lo = (uint32_t)((uint64_t)key & 0xFFFFFFFFu);
    uint32_t id_hi = (uint32_t)((uint64_t)key >> 32);
    float scale = e->init_scale;

    if (e->dtype == DT_F32) {
        float *dst = (float *)e->weights + (int64_t)slot * D;
        for (int64_t col = 0; col < D; col += 4) {
            uint32_t rnd[4];
            rt_tbe_philox4x32_10((uint32_t)(col >> 2), id_lo, id_hi, UINT32_C(0x44594E45),
                                 k0, k1, rnd);
            int64_t lim = (col + 4 <= D) ? 4 : (D - col);
            for (int64_t l = 0; l < lim; ++l) {
                float u = (float)(rnd[l] >> 8) * (1.0f / 16777216.0f);
                dst[col + l] = (2.0f * u - 1.0f) * scale;
            }
        }
    } else {
        uint16_t *dst = (uint16_t *)e->weights + (int64_t)slot * D;
        for (int64_t col = 0; col < D; col += 4) {
            uint32_t rnd[4];
            rt_tbe_philox4x32_10((uint32_t)(col >> 2), id_lo, id_hi, UINT32_C(0x44594E45),
                                 k0, k1, rnd);
            int64_t lim = (col + 4 <= D) ? 4 : (D - col);
            for (int64_t l = 0; l < lim; ++l) {
                float u = (float)(rnd[l] >> 8) * (1.0f / 16777216.0f);
                float v = (2.0f * u - 1.0f) * scale;
                dst[col + l] = rt_f32_to_bf16(v);
            }
        }
    }
}

/* -------------------------------------------------------------------------
 * DYN_EMB_CREATE
 * ------------------------------------------------------------------------- */

static bool rt_op_dyn_emb_create(RtState *st, int64_t max_rows, int64_t dim,
                                 RtDtype dtype, int evict_policy,
                                 double init_scale, uint64_t seed,
                                 uint64_t *out_h, char *errcode, char *errbuf, size_t errsz) {
    if (st->is_cuda) {
        return rt_op_err(errcode, errbuf, errsz, "ERR_INVALID_ARG",
                         "DYN_EMB_CREATE not supported on CUDA backend");
    }
    if (max_rows <= 0 || max_rows > RT_DYN_EMB_MAX_ROWS ||
        dim <= 0 || dim > RT_DYN_EMB_MAX_DIM ||
        (dtype != DT_F32 && dtype != DT_BF16) ||
        (evict_policy != RT_DYN_EVICT_LRU && evict_policy != RT_DYN_EVICT_LFU) ||
        !isfinite(init_scale) || init_scale < 0.0 || init_scale > (double)FLT_MAX) {
        return rt_op_err(errcode, errbuf, errsz, "ERR_INVALID_ARG", "invalid DYN_EMB_CREATE args");
    }
    size_t elem_sz = rt_dtype_size(dtype);
    size_t total_elems = 0, w_bytes = 0;
    if (__builtin_mul_overflow((size_t)max_rows, (size_t)dim, &total_elems) ||
        __builtin_mul_overflow(total_elems, elem_sz, &w_bytes) ||
        w_bytes > RT_MAX_SLOT_BYTES) {
        return rt_op_err(errcode, errbuf, errsz, "ERR_RANGE", "DYN_EMB_CREATE table bytes overflow");
    }

    size_t ht_cap = 16u;
    size_t min_ht = 0;
    if (__builtin_mul_overflow((size_t)max_rows, (size_t)2u, &min_ht) || min_ht > (size_t)(1ULL << 30)) {
        return rt_op_err(errcode, errbuf, errsz, "ERR_RANGE", "DYN_EMB_CREATE hash table too large");
    }
    while (ht_cap < min_ht) ht_cap <<= 1;

    size_t w_alloc = (w_bytes + 63u) & ~(size_t)63u;
    if (w_alloc == 0u) w_alloc = 64u;
    size_t row_meta_bytes = 0, ht_meta_bytes = 0, meta_bytes = 0, total_bytes = 0;
    size_t per_row_meta = sizeof(float) + sizeof(int64_t) + 2u * sizeof(uint64_t) + 2u * sizeof(int32_t);
    size_t per_ht_meta = sizeof(int64_t) + sizeof(int32_t);
    if (__builtin_mul_overflow((size_t)max_rows, per_row_meta, &row_meta_bytes) ||
        __builtin_mul_overflow(ht_cap, per_ht_meta, &ht_meta_bytes) ||
        __builtin_add_overflow(row_meta_bytes, ht_meta_bytes, &meta_bytes) ||
        __builtin_add_overflow(w_alloc, meta_bytes, &total_bytes) ||
        meta_bytes > (RT_MAX_SLOT_BYTES / 4u) ||
        total_bytes > RT_MAX_SLOT_BYTES) {
        return rt_op_err(errcode, errbuf, errsz, "ERR_RANGE",
                         "DYN_EMB_CREATE total table + metadata bytes exceed RT_MAX_SLOT_BYTES");
    }

    int free_idx = -1;
    for (int i = 0; i < RT_DYN_EMB_MAX_TABLES; ++i) {
        if (!g_dyn_emb[i].in_use) {
            free_idx = i;
            break;
        }
    }
    if (free_idx < 0) {
        return rt_op_err(errcode, errbuf, errsz, "ERR_OOM", "dynamic embedding table limit reached");
    }

    void *weights = NULL;
    if (posix_memalign(&weights, 64, w_alloc) != 0) {
        return rt_op_err(errcode, errbuf, errsz, "ERR_OOM", "DYN_EMB_CREATE weights OOM");
    }
    memset(weights, 0, w_bytes);

    float *row_acc = (float *)calloc((size_t)max_rows, sizeof(float));
    int64_t *slot_keys = (int64_t *)calloc((size_t)max_rows, sizeof(int64_t));
    uint64_t *slot_freq = (uint64_t *)calloc((size_t)max_rows, sizeof(uint64_t));
    uint64_t *slot_tick = (uint64_t *)calloc((size_t)max_rows, sizeof(uint64_t));
    int64_t *ht_keys = (int64_t *)malloc(ht_cap * sizeof(int64_t));
    int32_t *ht_slots = (int32_t *)malloc(ht_cap * sizeof(int32_t));
    int32_t *lru_prev = NULL, *lru_next = NULL;
    int32_t *heap_slots = NULL, *slot_heap_pos = NULL;
    if (evict_policy == RT_DYN_EVICT_LRU) {
        lru_prev = (int32_t *)malloc((size_t)max_rows * sizeof(int32_t));
        lru_next = (int32_t *)malloc((size_t)max_rows * sizeof(int32_t));
    } else {
        heap_slots = (int32_t *)malloc((size_t)max_rows * sizeof(int32_t));
        slot_heap_pos = (int32_t *)malloc((size_t)max_rows * sizeof(int32_t));
    }

    bool ok_alloc = row_acc && slot_keys && slot_freq && slot_tick && ht_keys && ht_slots &&
                    (evict_policy == RT_DYN_EVICT_LRU ? (lru_prev && lru_next)
                                                      : (heap_slots && slot_heap_pos));
    if (!ok_alloc) {
        free(weights);
        free(row_acc);
        free(slot_keys);
        free(slot_freq);
        free(slot_tick);
        free(ht_keys);
        free(ht_slots);
        free(lru_prev);
        free(lru_next);
        free(heap_slots);
        free(slot_heap_pos);
        return rt_op_err(errcode, errbuf, errsz, "ERR_OOM", "DYN_EMB_CREATE metadata OOM");
    }

    memset(ht_slots, 0xFF, ht_cap * sizeof(int32_t));
    if (evict_policy == RT_DYN_EVICT_LRU) {
        memset(lru_prev, 0xFF, (size_t)max_rows * sizeof(int32_t));
        memset(lru_next, 0xFF, (size_t)max_rows * sizeof(int32_t));
    } else {
        memset(slot_heap_pos, 0xFF, (size_t)max_rows * sizeof(int32_t));
    }

    RtDynEmb *e = &g_dyn_emb[free_idx];
    uint64_t next_gen = rt_dyn_emb_advance_gen(e->gen == 0u ? (st->handle_seed & RT_DYN_EMB_GEN_MASK) : e->gen);
    memset(e, 0, sizeof(*e));
    e->in_use = true;
    e->owner = g_rt_reg_owner;
    e->gen = next_gen;
    e->epoch = st->epoch_depth;
    e->max_rows = max_rows;
    e->dim = dim;
    e->dtype = dtype;
    e->evict_policy = evict_policy;
    e->init_scale = (float)init_scale;
    e->seed = seed;
    e->weights = weights;
    e->row_acc = row_acc;
    e->slot_keys = slot_keys;
    e->slot_freq = slot_freq;
    e->slot_tick = slot_tick;
    e->size = 0;
    e->clock_tick = 0;
    e->ht_cap = ht_cap;
    e->ht_mask = ht_cap - 1u;
    e->ht_keys = ht_keys;
    e->ht_slots = ht_slots;
    e->lru_prev = lru_prev;
    e->lru_next = lru_next;
    e->lru_head = -1;
    e->lru_tail = -1;
    e->heap_slots = heap_slots;
    e->slot_heap_pos = slot_heap_pos;
    e->heap_size = 0;
    e->total_bytes = total_bytes;

    size_t combined_bytes = st->active_bytes + rt_dyn_emb_active_bytes();
    if (combined_bytes > st->peak_bytes) st->peak_bytes = combined_bytes;

    *out_h = rt_dyn_emb_make_handle(free_idx, e->gen);
    return true;
}

/* -------------------------------------------------------------------------
 * DYN_EMB_LOOKUP
 * ------------------------------------------------------------------------- */

static bool rt_dyn_emb_validate_bags(const RtSlot *ids, const RtSlot *offsets,
                                     int64_t *out_B, int64_t *out_off0, int64_t *out_nnz,
                                     char *errcode, char *errbuf, size_t errsz) {
    if (!ids || !offsets) {
        return rt_op_err(errcode, errbuf, errsz, "ERR_STALE_HANDLE", "stale DYN_EMB ids/offsets handle");
    }
    if (ids->is_cuda || offsets->is_cuda) {
        return rt_op_err(errcode, errbuf, errsz, "ERR_INVALID_ARG", "DYN_EMB requires CPU tensors");
    }
    if (!rt_tbe_is_idx_dtype(ids->dtype) || !rt_tbe_is_idx_dtype(offsets->dtype)) {
        return rt_op_err(errcode, errbuf, errsz, "ERR_INVALID_ARG", "DYN_EMB ids/offsets must be i64 or i32");
    }
    if (offsets->numel < 1) {
        return rt_op_err(errcode, errbuf, errsz, "ERR_RANGE", "DYN_EMB offsets must have at least 1 element");
    }
    int64_t B = offsets->numel - 1;
    int64_t L = ids->numel;
    int64_t off0 = rt_read_idx_elem(offsets, 0);
    if (off0 < 0 || off0 > L) {
        return rt_op_err(errcode, errbuf, errsz, "ERR_RANGE", "DYN_EMB offsets[0] out of range");
    }
    int64_t prev = off0;
    for (int64_t b = 1; b <= B; ++b) {
        int64_t cur = rt_read_idx_elem(offsets, b);
        if (cur < prev || cur > L) {
            return rt_op_err(errcode, errbuf, errsz, "ERR_RANGE", "DYN_EMB offsets non-monotonic or out of range");
        }
        prev = cur;
    }
    *out_B = B;
    *out_off0 = off0;
    *out_nnz = prev - off0;
    return true;
}

static inline void rt_dyn_emb_accum_row(float *dst, const void *weights, RtDtype dtype,
                                        int32_t slot, int64_t D) {
#if defined(__clang__)
#pragma STDC FP_CONTRACT OFF
#endif
    int64_t d = 0;
    if (dtype == DT_F32) {
        const float *src = (const float *)weights + (int64_t)slot * D;
#if defined(__AVX512F__)
        for (; d + 16 <= D; d += 16) {
            _mm512_storeu_ps(dst + d, _mm512_add_ps(_mm512_loadu_ps(dst + d), _mm512_loadu_ps(src + d)));
        }
#endif
        for (; d < D; ++d) dst[d] += src[d];
    } else {
        const uint16_t *src = (const uint16_t *)weights + (int64_t)slot * D;
#if defined(__AVX512F__)
        for (; d + 16 <= D; d += 16) {
            _mm512_storeu_ps(dst + d, _mm512_add_ps(_mm512_loadu_ps(dst + d), rt_avx512_load_bf16_as_f32(src + d)));
        }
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
    for (; d + 16 <= D; d += 16) {
        _mm512_storeu_ps(dst + d, _mm512_mul_ps(_mm512_loadu_ps(dst + d), vi));
    }
#endif
    for (; d < D; ++d) dst[d] *= inv;
}

typedef struct {
    const void *weights;
    RtDtype dtype;
    const int32_t *resolved;
    const RtSlot *offsets;
    float *out;
    int64_t B;
    int64_t D;
    int64_t off0;
    int mode;
    int pf_dist;
} RtDynEmbGatherCtx;

static void rt_dyn_emb_gather_worker(void *vctx, int tid, int nthreads) {
    const RtDynEmbGatherCtx *c = (const RtDynEmbGatherCtx *)vctx;
    int64_t B = c->B, D = c->D;
    int64_t q = B / nthreads;
    int64_t rem = B % nthreads;
    int64_t b0 = (int64_t)tid * q + ((int64_t)tid < rem ? (int64_t)tid : rem);
    int64_t b1 = b0 + q + ((int64_t)tid < rem ? 1 : 0);
    int64_t row_bytes = D * (c->dtype == DT_F32 ? 4 : 2);
    int64_t pf_end = c->pf_dist > 0 ? (rt_read_idx_elem(c->offsets, b1) - c->off0) : 0;
    int64_t pf_stop = c->pf_dist > 0 ? (pf_end - c->pf_dist) : 0;

    for (int64_t b = b0; b < b1; ++b) {
        int64_t s0 = rt_read_idx_elem(c->offsets, b) - c->off0;
        int64_t s1 = rt_read_idx_elem(c->offsets, b + 1) - c->off0;
        float *dst = c->out + b * D;
        memset(dst, 0, (size_t)D * sizeof(float));
        if (s0 >= s1) continue;
        for (int64_t k = s0; k < s1; ++k) {
            if (k < pf_stop) {
                int32_t psl = c->resolved[k + c->pf_dist];
                if (psl >= 0) {
                    rt_tbe_prefetch_row((const uint8_t *)c->weights + (int64_t)psl * row_bytes, row_bytes);
                }
            }
            int32_t sl = c->resolved[k];
            if (sl >= 0) {
                rt_dyn_emb_accum_row(dst, c->weights, c->dtype, sl, D);
            }
        }
        if (c->mode == 1 && (s1 - s0) > 1) {
            rt_dyn_emb_scale_row(dst, D, 1.0f / (float)(s1 - s0));
        }
    }
}

static bool rt_op_dyn_emb_lookup(RtState *st, RtDynEmb *e,
                                 const RtSlot *ids, const RtSlot *offsets,
                                 int mode, bool insert_missing,
                                 uint64_t *out_h, char *errcode, char *errbuf, size_t errsz) {
    if (!e || (mode != 0 && mode != 1)) {
        return rt_op_err(errcode, errbuf, errsz, "ERR_INVALID_ARG", "invalid DYN_EMB_LOOKUP args");
    }
    int64_t B = 0, off0 = 0, nnz = 0;
    if (!rt_dyn_emb_validate_bags(ids, offsets, &B, &off0, &nnz, errcode, errbuf, errsz)) {
        return false;
    }
    int64_t D = e->dim;
    int64_t out_numel = 0;
    if (__builtin_mul_overflow(B, D, &out_numel)) {
        return rt_op_err(errcode, errbuf, errsz, "ERR_RANGE", "DYN_EMB_LOOKUP output overflow");
    }

    bool need_zero = (out_numel == 0 || nnz == 0);
    int out_slot = rt_alloc_slot_ex(st, DT_F32, out_numel, need_zero, out_h, errbuf, errsz);
    if (out_slot < 0) return rt_op_err(errcode, NULL, 0, "ERR_OOM", "");
    if (need_zero) return true;

    float *out = (float *)st->slots[out_slot].host_ptr;
    const int64_t *idx64 = (ids->dtype == DT_I64) ? (const int64_t *)ids->host_ptr : NULL;
    const int32_t *idx32 = (ids->dtype == DT_I32) ? (const int32_t *)ids->host_ptr : NULL;

    /* If eviction cannot overwrite any slot during this batch, resolve all slots
     * sequentially (exact LRU/LFU) then gather & reduce in parallel with prefetch. */
    int64_t work_elems = 0;
    if (__builtin_mul_overflow(nnz, D, &work_elems)) work_elems = INT64_MAX;
    bool can_batch_gather = (!insert_missing || (e->size <= e->max_rows - nnz));
    if (can_batch_gather && B >= 4 && work_elems >= 8192) {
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
                    } else {
                        resolved[i] = -1;
                    }
                }
            }
            RtDynEmbGatherCtx gctx;
            gctx.weights = e->weights;
            gctx.dtype = e->dtype;
            gctx.resolved = resolved;
            gctx.offsets = offsets;
            gctx.out = out;
            gctx.B = B;
            gctx.D = D;
            gctx.off0 = off0;
            gctx.mode = mode;
            gctx.pf_dist = rt_tbe_prefetch_distance((size_t)e->max_rows * (size_t)D * rt_dtype_size(e->dtype));
            int nt = rt_tbe_choose_threads(st, work_elems, B, 8192, 4);
            rt_pool_run(&st->pool, nt, rt_dyn_emb_gather_worker, &gctx);
            free(resolved);
            return true;
        }
    }

    /* Single-pass fused lookup + accumulate (safe even when eviction recycles slots mid-batch). */
    for (int64_t b = 0; b < B; ++b) {
        int64_t s0 = rt_read_idx_elem(offsets, b);
        int64_t s1 = rt_read_idx_elem(offsets, b + 1);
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
        if (mode == 1 && (s1 - s0) > 1) {
            rt_dyn_emb_scale_row(dst, D, 1.0f / (float)(s1 - s0));
        }
    }
    return true;
}

/* -------------------------------------------------------------------------
 * DYN_EMB_BWD_ADAGRAD (sparse active-row update on live keys only)
 * ------------------------------------------------------------------------- */

static bool rt_op_dyn_emb_bwd_adagrad(RtState *st, RtDynEmb *e,
                                      const RtSlot *dout, const RtSlot *ids, const RtSlot *offsets,
                                      double lr, double eps, double wd, int mode,
                                      int64_t *out_active,
                                      char *errcode, char *errbuf, size_t errsz) {
    (void)st;
    if (!dout) {
        return rt_op_err(errcode, errbuf, errsz, "ERR_STALE_HANDLE", "stale DYN_EMB dout handle");
    }
    if (!e || dout->is_cuda || dout->dtype != DT_F32 ||
        (mode != 0 && mode != 1) ||
        !isfinite(lr) || lr < 0.0 || lr > (double)FLT_MAX ||
        !isfinite(eps) || eps <= 0.0 || eps > (double)FLT_MAX ||
        !isfinite(wd) || wd < 0.0 || wd > (double)FLT_MAX) {
        return rt_op_err(errcode, errbuf, errsz, "ERR_INVALID_ARG", "invalid DYN_EMB_BWD_ADAGRAD args");
    }
    float lrf = (float)lr, epsf = (float)eps, wdf = (float)wd;
    if (!isfinite(lrf) || lrf < 0.0f || !isfinite(epsf) || epsf <= 0.0f ||
        !isfinite(wdf) || wdf < 0.0f) {
        return rt_op_err(errcode, errbuf, errsz, "ERR_INVALID_ARG", "invalid narrowed DYN_EMB_BWD_ADAGRAD args");
    }

    int64_t B = 0, off0 = 0, nnz = 0;
    if (!rt_dyn_emb_validate_bags(ids, offsets, &B, &off0, &nnz, errcode, errbuf, errsz)) {
        return false;
    }
    int64_t D = e->dim;
    int64_t dout_need = 0;
    if (__builtin_mul_overflow(B, D, &dout_need) || dout->numel < dout_need) {
        return rt_op_err(errcode, errbuf, errsz, "ERR_RANGE", "DYN_EMB_BWD_ADAGRAD dout size mismatch");
    }
    if (nnz == 0 || B == 0 || e->size == 0) {
        if (out_active) *out_active = 0;
        return true;
    }

    int64_t cap_act = (nnz < e->size) ? nnz : e->size;
    size_t min_ht = 0, grad_elems = 0;
    if (__builtin_mul_overflow((size_t)cap_act, (size_t)2u, &min_ht) ||
        min_ht > (size_t)(1ULL << 30) ||
        __builtin_mul_overflow((size_t)cap_act, (size_t)D, &grad_elems)) {
        return rt_op_err(errcode, errbuf, errsz, "ERR_OOM", "DYN_EMB_BWD_ADAGRAD active scratch overflow");
    }
    size_t ht_cap = 16u;
    while (ht_cap < min_ht) ht_cap <<= 1;
    size_t ht_mask = ht_cap - 1u;

    int32_t *ht_k = (int32_t *)malloc(ht_cap * sizeof(int32_t));
    int64_t *ht_v = (int64_t *)malloc(ht_cap * sizeof(int64_t));
    int32_t *active_slots = (int32_t *)malloc((size_t)cap_act * sizeof(int32_t));
    float *active_grads = (float *)malloc(grad_elems * sizeof(float));
    float *wf32 = (e->dtype != DT_F32 && D > 256) ? (float *)malloc((size_t)D * sizeof(float)) : NULL;
    if (!ht_k || !ht_v || !active_slots || !active_grads ||
        (e->dtype != DT_F32 && D > 256 && !wf32)) {
        free(ht_k); free(ht_v); free(active_slots); free(active_grads); free(wf32);
        return rt_op_err(errcode, errbuf, errsz, "ERR_OOM", "DYN_EMB_BWD_ADAGRAD scratch OOM");
    }
    memset(ht_k, 0xFF, ht_cap * sizeof(int32_t));

    const float *dout_p = (const float *)dout->host_ptr;
    const int64_t *idx64 = (ids->dtype == DT_I64) ? (const int64_t *)ids->host_ptr : NULL;
    const int32_t *idx32 = (ids->dtype == DT_I32) ? (const int32_t *)ids->host_ptr : NULL;

    int64_t n_act = 0;
    for (int64_t b = 0; b < B; ++b) {
        int64_t s0 = rt_read_idx_elem(offsets, b);
        int64_t s1 = rt_read_idx_elem(offsets, b + 1);
        if (s0 >= s1) continue;
        const float *gsrc = dout_p + b * D;
        float inv_cnt = (mode == 1) ? (1.0f / (float)(s1 - s0)) : 1.0f;
        for (int64_t k = s0; k < s1; ++k) {
            int64_t key = rt_tbe_idx_at(idx64, idx32, k);
            int32_t sl = rt_dyn_emb_ht_find(e, key);
            if (sl < 0) continue; /* Key absent or already evicted: skip safely. */
            size_t h = (size_t)rt_dyn_emb_hash64((int64_t)sl) & ht_mask;
            int64_t act_idx = -1;
            for (;;) {
                int32_t cur = ht_k[h];
                if (cur == sl) {
                    act_idx = ht_v[h];
                    break;
                }
                if (cur < 0) {
                    act_idx = n_act++;
                    ht_k[h] = sl;
                    ht_v[h] = act_idx;
                    active_slots[act_idx] = sl;
                    memset(active_grads + act_idx * D, 0, (size_t)D * sizeof(float));
                    break;
                }
                h = (h + 1u) & ht_mask;
            }
            rt_tbe_accum_grad(active_grads + act_idx * D, gsrc, D, inv_cnt);
        }
    }

    float inv_d = 1.0f / (float)D;
    for (int64_t u = 0; u < n_act; ++u) {
        int32_t sl = active_slots[u];
        rt_tbe_adagrad_update_row_ex(e->weights, e->dtype, (int64_t)sl, &e->row_acc[sl],
                                     active_grads + u * D, wf32, D,
                                     lrf, epsf, wdf, inv_d,
                                     0, 0u, 0u);
    }

    free(ht_k);
    free(ht_v);
    free(active_slots);
    free(active_grads);
    free(wf32);
    if (out_active) *out_active = n_act;
    return true;
}

/* -------------------------------------------------------------------------
 * DYN_EMB_EXPORT & DYN_EMB_IMPORT
 * ------------------------------------------------------------------------- */

static bool rt_op_dyn_emb_export(RtState *st, const RtDynEmb *e,
                                 uint64_t *out_keys_h, uint64_t *out_w_h,
                                 char *errcode, char *errbuf, size_t errsz) {
    if (st->is_cuda || !e) {
        return rt_op_err(errcode, errbuf, errsz, "ERR_INVALID_ARG", "invalid DYN_EMB_EXPORT args");
    }
    int64_t n = e->size;
    int64_t w_numel = 0;
    if (__builtin_mul_overflow(n, e->dim, &w_numel)) {
        return rt_op_err(errcode, errbuf, errsz, "ERR_RANGE", "DYN_EMB_EXPORT overflow");
    }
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

static bool rt_op_dyn_emb_import(RtState *st, RtDynEmb *e,
                                 const RtSlot *keys, const RtSlot *weights,
                                 int64_t *out_imported,
                                 char *errcode, char *errbuf, size_t errsz) {
    (void)st;
    if (!keys || !weights) {
        return rt_op_err(errcode, errbuf, errsz, "ERR_STALE_HANDLE",
                         "stale DYN_EMB_IMPORT keys/weights handle");
    }
    if (!e || keys->is_cuda || weights->is_cuda ||
        !rt_tbe_is_idx_dtype(keys->dtype) || weights->dtype != e->dtype) {
        return rt_op_err(errcode, errbuf, errsz, "ERR_INVALID_ARG",
                         "DYN_EMB_IMPORT requires CPU i64/i32 keys and matching-dtype weights");
    }
    int64_t n = keys->numel;
    int64_t w_need = 0;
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
        } else {
            sl = rt_dyn_emb_alloc_or_evict(e, key);
        }
        memcpy(dst_bytes + (size_t)sl * row_bytes, src_bytes + (size_t)i * row_bytes, row_bytes);
    }
    if (out_imported) *out_imported = n;
    return true;
}

/* -------------------------------------------------------------------------
 * Verb Dispatch (returns 0 if not a DYN_EMB_* verb, >0 OK, <0 ERR)
 * ------------------------------------------------------------------------- */

RT_NOINLINE static int rt_dyn_emb_try_dispatch(RtState *st, const char *verb, char **toks, int ntoks,
                                   char *payload, size_t payload_sz,
                                   char *errcode, char *errbuf, size_t errsz) {
    if (strncmp(verb, "DYN_EMB_", 8) != 0) return 0;

    if (strcmp(verb, "DYN_EMB_CREATE") == 0) {
        if (ntoks != 9) {
            strcpy(errcode, "ERR_PARSE");
            snprintf(errbuf, errsz, "DYN_EMB_CREATE expects 6 args: <max_rows> <dim> <dtype> <evict_policy> <init_scale> <seed>");
            return -1;
        }
        int64_t max_rows = 0, dim = 0;
        RtDtype dt;
        int policy = -1;
        AlienArg scale_a;
        uint64_t seed = 0;
        if (!rt_parse_i64(toks[3], &max_rows) || !rt_parse_i64(toks[4], &dim) ||
            !rt_parse_dtype(toks[5], &dt) ||
            !rt_parse_scalar_val(DT_F64, toks[7], &scale_a) ||
            !rt_parse_u64(toks[8], &seed)) {
            strcpy(errcode, "ERR_PARSE");
            snprintf(errbuf, errsz, "bad DYN_EMB_CREATE args");
            return -1;
        }
        if (strcmp(toks[6], "lru") == 0) policy = RT_DYN_EVICT_LRU;
        else if (strcmp(toks[6], "lfu") == 0) policy = RT_DYN_EVICT_LFU;
        else {
            strcpy(errcode, "ERR_INVALID_ARG");
            snprintf(errbuf, errsz, "DYN_EMB_CREATE evict_policy must be lru or lfu");
            return -1;
        }
        uint64_t h = 0;
        if (!rt_op_dyn_emb_create(st, max_rows, dim, dt, policy, scale_a.val.f64, seed,
                                  &h, errcode, errbuf, errsz)) {
            return -1;
        }
        snprintf(payload, payload_sz, "%" PRIu64, h);
        return 1;
    }

    if (strcmp(verb, "DYN_EMB_LOOKUP") == 0) {
        if (ntoks != 8) {
            strcpy(errcode, "ERR_PARSE");
            snprintf(errbuf, errsz, "DYN_EMB_LOOKUP expects 5 args: <h> <ids_h> <offsets_h> <mode> <insert_missing>");
            return -1;
        }
        uint64_t h = 0, ids_h = 0, offs_h = 0;
        int64_t mode = 0, ins = 0;
        if (!rt_parse_u64(toks[3], &h) || !rt_parse_u64(toks[4], &ids_h) ||
            !rt_parse_u64(toks[5], &offs_h) || !rt_parse_i64(toks[6], &mode) ||
            !rt_parse_i64(toks[7], &ins) ||
            (mode != 0 && mode != 1) || (ins != 0 && ins != 1)) {
            strcpy(errcode, "ERR_PARSE");
            snprintf(errbuf, errsz, "bad DYN_EMB_LOOKUP args");
            return -1;
        }
        RtDynEmb *e = rt_dyn_emb_lookup(h);
        if (!e) {
            strcpy(errcode, "ERR_STALE_HANDLE");
            snprintf(errbuf, errsz, "stale DYN_EMB handle");
            return -1;
        }
        uint64_t out_h = 0;
        if (!rt_op_dyn_emb_lookup(st, e, rt_lookup_handle(st, ids_h), rt_lookup_handle(st, offs_h),
                                  (int)mode, ins != 0, &out_h, errcode, errbuf, errsz)) {
            return -1;
        }
        snprintf(payload, payload_sz, "%" PRIu64, out_h);
        return 1;
    }

    if (strcmp(verb, "DYN_EMB_BWD_ADAGRAD") == 0) {
        if (ntoks != 11) {
            strcpy(errcode, "ERR_PARSE");
            snprintf(errbuf, errsz, "DYN_EMB_BWD_ADAGRAD expects 8 args: <h> <dout_h> <ids_h> <offsets_h> <lr> <eps> <wd> <mode>");
            return -1;
        }
        uint64_t h = 0, dout_h = 0, ids_h = 0, offs_h = 0;
        AlienArg lr_a, eps_a, wd_a;
        int64_t mode = 0;
        if (!rt_parse_u64(toks[3], &h) || !rt_parse_u64(toks[4], &dout_h) ||
            !rt_parse_u64(toks[5], &ids_h) || !rt_parse_u64(toks[6], &offs_h) ||
            !rt_parse_scalar_val(DT_F64, toks[7], &lr_a) ||
            !rt_parse_scalar_val(DT_F64, toks[8], &eps_a) ||
            !rt_parse_scalar_val(DT_F64, toks[9], &wd_a) ||
            !rt_parse_i64(toks[10], &mode) || (mode != 0 && mode != 1)) {
            strcpy(errcode, "ERR_PARSE");
            snprintf(errbuf, errsz, "bad DYN_EMB_BWD_ADAGRAD args");
            return -1;
        }
        RtDynEmb *e = rt_dyn_emb_lookup(h);
        if (!e) {
            strcpy(errcode, "ERR_STALE_HANDLE");
            snprintf(errbuf, errsz, "stale DYN_EMB handle");
            return -1;
        }
        int64_t n_act = 0;
        if (!rt_op_dyn_emb_bwd_adagrad(st, e, rt_lookup_handle(st, dout_h),
                                       rt_lookup_handle(st, ids_h), rt_lookup_handle(st, offs_h),
                                       lr_a.val.f64, eps_a.val.f64, wd_a.val.f64, (int)mode,
                                       &n_act, errcode, errbuf, errsz)) {
            return -1;
        }
        snprintf(payload, payload_sz, "%" PRId64, n_act);
        return 1;
    }

    if (strcmp(verb, "DYN_EMB_STATS") == 0) {
        uint64_t h = 0;
        if (ntoks != 4 || !rt_parse_u64(toks[3], &h)) {
            strcpy(errcode, "ERR_PARSE");
            snprintf(errbuf, errsz, "DYN_EMB_STATS expects 1 handle");
            return -1;
        }
        RtDynEmb *e = rt_dyn_emb_lookup(h);
        if (!e) {
            strcpy(errcode, "ERR_STALE_HANDLE");
            snprintf(errbuf, errsz, "stale DYN_EMB handle");
            return -1;
        }
        snprintf(payload, payload_sz,
                 "size=%" PRId64 " cap=%" PRId64 " hits=%" PRIu64 " misses=%" PRIu64
                 " inserts=%" PRIu64 " evictions=%" PRIu64,
                 e->size, e->max_rows, e->hits, e->misses, e->inserts, e->evictions);
        return 1;
    }

    if (strcmp(verb, "DYN_EMB_EXPORT") == 0) {
        uint64_t h = 0;
        if (ntoks != 4 || !rt_parse_u64(toks[3], &h)) {
            strcpy(errcode, "ERR_PARSE");
            snprintf(errbuf, errsz, "DYN_EMB_EXPORT expects 1 handle");
            return -1;
        }
        RtDynEmb *e = rt_dyn_emb_lookup(h);
        if (!e) {
            strcpy(errcode, "ERR_STALE_HANDLE");
            snprintf(errbuf, errsz, "stale DYN_EMB handle");
            return -1;
        }
        uint64_t keys_h = 0, w_h = 0;
        if (!rt_op_dyn_emb_export(st, e, &keys_h, &w_h, errcode, errbuf, errsz)) {
            return -1;
        }
        snprintf(payload, payload_sz, "%" PRIu64 " %" PRIu64, keys_h, w_h);
        return 1;
    }

    if (strcmp(verb, "DYN_EMB_IMPORT") == 0) {
        uint64_t h = 0, keys_h = 0, w_h = 0;
        if (ntoks != 6 || !rt_parse_u64(toks[3], &h) ||
            !rt_parse_u64(toks[4], &keys_h) || !rt_parse_u64(toks[5], &w_h)) {
            strcpy(errcode, "ERR_PARSE");
            snprintf(errbuf, errsz, "DYN_EMB_IMPORT expects 3 args: <h> <keys_h> <weights_h>");
            return -1;
        }
        RtDynEmb *e = rt_dyn_emb_lookup(h);
        if (!e) {
            strcpy(errcode, "ERR_STALE_HANDLE");
            snprintf(errbuf, errsz, "stale DYN_EMB handle");
            return -1;
        }
        int64_t n_imp = 0;
        if (!rt_op_dyn_emb_import(st, e, rt_lookup_handle(st, keys_h), rt_lookup_handle(st, w_h),
                                  &n_imp, errcode, errbuf, errsz)) {
            return -1;
        }
        snprintf(payload, payload_sz, "%" PRId64, n_imp);
        return 1;
    }

    if (strcmp(verb, "DYN_EMB_FREE") == 0) {
        uint64_t h = 0;
        if (ntoks != 4 || !rt_parse_u64(toks[3], &h)) {
            strcpy(errcode, "ERR_PARSE");
            snprintf(errbuf, errsz, "DYN_EMB_FREE expects 1 handle");
            return -1;
        }
        if (!rt_dyn_emb_try_free(st, h)) {
            strcpy(errcode, "ERR_STALE_HANDLE");
            snprintf(errbuf, errsz, "stale DYN_EMB handle");
            return -1;
        }
        payload[0] = '\0';
        return 1;
    }

    strcpy(errcode, "ERR_PARSE");
    snprintf(errbuf, errsz, "unknown DYN_EMB verb");
    return -1;
}

#endif /* ALIEN_ML_RT_DYN_EMB_H */
