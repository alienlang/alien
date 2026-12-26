/*
 * ext/touch/core/am_layout.c -- Integer Flexbox (TOUCH 4.1), SCROLL_VIEW
 * content height, window-relative LazyList windowing (4.2), and the
 * measure_env_gen-bound text measurement cache with chunked AMMQ suspension.
 *
 * am_layout_run() builds the staged view tree directly into the inactive flat
 * tree_snapshot buffer, lays it out, renders LazyList rows through the
 * checked render_row entrypoint, and returns AM_OK, AM_STATUS_MEASURE_PENDING
 * (with a <= 512-entry AMMQ batch staged in app->mmq_buf) or an error. Every
 * run restarts from the post-view() frame-arena / fuel marks, so measurement
 * batching never changes semantics or metering.
 *
 * Layout model (q4 integer units, frames relative to the parent):
 *  1. Round 1: intrinsic single-line text sizes (max_w = 2^29 - 1).
 *  2. Intrinsic widths bottom-up, widths top-down (HSTACK main-axis flex,
 *     cross-axis stretch / fit-content elsewhere).
 *  3. Round 2: wrapped text heights where content width < round-1 width.
 *  4. Intrinsic heights bottom-up, heights + positions top-down (VSTACK flex,
 *     SCROLL_VIEW column with PROP_SCROLL_CONTENT_H, ZSTACK/BOX overlay).
 *  Steps 2 and 4 share one tree walk (lay_assign); the passes over the
 *  children of a node are Typed Alien-S in am_layout_leaf_s.aln.
 *  5. LazyList windows, then rows laid out at (list_w, item_h) with steps 1-4.
 */
#include "am_runtime.h"

/* am_layout_leaf_s.aln C ABI, per --emit-header. */
#pragma GCC visibility push(hidden)
int64_t am_layout_s_flex_positions(const int64_t *sizes, int64_t n, int64_t inner, int64_t gap,
                                   int64_t justify, int64_t *out);
int64_t am_layout_s_size(const uint32_t *style, int64_t height, int64_t content, int64_t inner, int64_t align);
int64_t am_layout_s_scroll(int64_t top, int64_t bottom, int64_t extent, int64_t scale);
int64_t am_layout_s_flex_resolve(const int64_t *items, int64_t n, int64_t inner, int64_t gaps,
                                int64_t *sizes, uint8_t *flags, uint32_t *indices, int64_t *work);
int64_t am_layout_s_flex(uint8_t *slab_base, int64_t slab_len, int64_t base, int64_t node, int64_t aux, int64_t n,
                         const int64_t *tmp, int64_t *sizes, int64_t *pos, uint32_t *indices, uint8_t *flags,
                         int64_t *work, int64_t inner, int64_t gap, int64_t justify, int64_t mode);
int64_t am_layout_s_widths(uint8_t *slab_base, int64_t slab_len, int64_t base, int64_t node, int64_t aux, int64_t n,
                           int64_t inner, int64_t align);
int64_t am_layout_s_lines(const uint8_t *slab_base, int64_t slab_len, int64_t node, int64_t aux, int64_t n,
                          int64_t *tmp, int64_t lines, int64_t column, int64_t inner, int64_t gap, int64_t bits);
int64_t am_layout_s_place(uint8_t *slab_base, int64_t slab_len, int64_t base, int64_t node, int64_t aux, int64_t n,
                          const int64_t *tmp, int64_t kind, const uint32_t *parent, int64_t w, int64_t h,
                          int64_t lines, int64_t rtl);
int64_t am_layout_s_window(const uint8_t *in_base, int64_t in_len, uint8_t *o_base, int64_t o_len);
#pragma GCC visibility pop
_Static_assert(AM_OK == 0 && AM_ERR_INVALID == -1 && AM_ERR_OVERFLOW == -2 && AM_ERR_FUEL == -5 &&
               AM_ERR_VIEWPORT_ROWS == -11 && AM_Q4_COORD_MIN == -536870912 && AM_Q4_COORD_MAX == 536870911 &&
               AM_ALIGN_START == 0 && AM_ALIGN_CENTER == 1 && AM_ALIGN_END == 2 && AM_ALIGN_STRETCH == 3 &&
               AM_JUSTIFY_START == 0 && AM_JUSTIFY_CENTER == 1 && AM_JUSTIFY_END == 2 && AM_JUSTIFY_BETWEEN == 3 &&
               AM_JUSTIFY_AROUND == 4 && AM_JUSTIFY_EVENLY == 5 && AM_VIEW_VSTACK == 1 && AM_VIEW_HSTACK == 2 &&
               AM_VIEW_SCROLL_VIEW == 8 && AM_PHYS_SCROLL_MAX_PX * 256 == 1073741824 && AM_MAX_LAZY_ROWS == 256U &&
               AM_WINDOW_SPAN_MAX_PX * 256 == 536870912 && __BYTE_ORDER__ == __ORDER_LITTLE_ENDIAN__, "constants");
#define AT(T, f, off, type) (offsetof(T, f) == (off) && _Generic(((T *)0)->f, type: 1, default: 0))
_Static_assert(sizeof(AmTNode) == 144 && AT(AmTNode, x, 44, int32_t) && AT(AmTNode, y, 48, int32_t) &&
               AT(AmTNode, w, 52, int32_t) && AT(AmTNode, h, 56, int32_t) &&
               offsetof(AmVNodeObj, style) == 64, "nodes");
_Static_assert(sizeof(AmLayoutStyle) == 60 &&
               AT(AmLayoutStyle, w_q4, 0, int32_t) && AT(AmLayoutStyle, h_q4, 4, int32_t) &&
               AT(AmLayoutStyle, min_w_q4, 8, int32_t) && AT(AmLayoutStyle, max_w_q4, 12, int32_t) &&
               AT(AmLayoutStyle, min_h_q4, 16, int32_t) && AT(AmLayoutStyle, max_h_q4, 20, int32_t) &&
               AT(AmLayoutStyle, pad_top_q4, 24, int32_t) && AT(AmLayoutStyle, pad_right_q4, 28, int32_t) &&
               AT(AmLayoutStyle, pad_bot_q4, 32, int32_t) && AT(AmLayoutStyle, pad_left_q4, 36, int32_t) &&
               AT(AmLayoutStyle, gap_q4, 40, int32_t) && AT(AmLayoutStyle, flex_grow, 44, int32_t) &&
               AT(AmLayoutStyle, flex_shrink, 48, int32_t) && AT(AmLayoutStyle, flex_basis_q4, 52, int32_t) &&
               AT(AmLayoutStyle, align_items, 56, uint8_t) && AT(AmLayoutStyle, align_self, 58, uint8_t), "style");
_Static_assert(sizeof(AmFlexItem) == 32 && AT(AmFlexItem, base, 0, int64_t) && AT(AmFlexItem, min, 8, int64_t) &&
               AT(AmFlexItem, max, 16, int64_t) && AT(AmFlexItem, grow, 24, int32_t) &&
               AT(AmFlexItem, shrink, 28, int32_t), "flex item");
_Static_assert(sizeof(AmLazyIn) == 56 && AT(AmLazyIn, total, 0, uint32_t) && AT(AmLazyIn, item_h, 4, int32_t) &&
               AT(AmLazyIn, viewport_h, 8, int32_t) && AT(AmLazyIn, display_scale, 12, int32_t) &&
               AT(AmLazyIn, base_ov, 16, uint16_t) && AT(AmLazyIn, max_ov, 18, uint16_t) &&
               AT(AmLazyIn, velocity, 20, int32_t) && AT(AmLazyIn, committed_eff, 24, int64_t) &&
               AT(AmLazyIn, committed_max_scroll, 32, int64_t) && AT(AmLazyIn, committed_jump_seq, 40, uint32_t) &&
               AT(AmLazyIn, req_jump_seq, 44, uint32_t) && AT(AmLazyIn, req_jump_target, 48, int64_t), "lazy input");
_Static_assert(sizeof(AmLazyOut) == 56 &&
               AT(AmLazyOut, max_scroll, 0, int64_t) && AT(AmLazyOut, clamped_scroll, 8, int64_t) &&
               AT(AmLazyOut, staged_jump_seq, 16, uint32_t) && AT(AmLazyOut, gen_bumped, 20, bool) &&
               AT(AmLazyOut, new_jump, 21, bool) && AT(AmLazyOut, vis_first, 24, uint32_t) &&
               AT(AmLazyOut, vis_end, 28, uint32_t) && AT(AmLazyOut, first_idx, 32, uint32_t) &&
               AT(AmLazyOut, end_idx, 36, uint32_t) && AT(AmLazyOut, content_h, 40, int64_t) &&
               AT(AmLazyOut, window_origin, 48, int64_t), "lazy output");

/* ========================================================================= */
/* Flexbox kernel (exported for kernel differential tests)                   */
/* ========================================================================= */

int am_flex_resolve(const AmFlexItem *items, uint32_t n, int64_t inner, int64_t total_gaps,
                    int64_t *sizes, uint8_t *fl, uint32_t *unfrozen, int64_t *work) {
    return (int)am_layout_s_flex_resolve((const int64_t *)(const void *)items, n, inner, total_gaps,
                                        sizes, fl, unfrozen, work);
}

int am_flex_positions(const int64_t *sizes, uint32_t n, int64_t inner, int64_t gap,
                      uint8_t justify, int64_t *out) {
    return (int)am_layout_s_flex_positions(sizes, n, inner, gap, justify, out);
}

/* ========================================================================= */
/* LazyList window kernel (TOUCH 4.2 steps 1-4)                         */
/* ========================================================================= */

static int lazy_window(const AmLazyIn *in, AmLazyOut *o) {
    return (int)am_layout_s_window((const uint8_t *)in, sizeof(*in), (uint8_t *)o, sizeof(*o));
}

int am_lazy_compute_window(const AmLazyIn *in, AmLazyOut *o) {
    if (in == NULL || o == NULL) return AM_ERR_INVALID;
    am_memset(o, 0, sizeof(*o));
    if (in->total > AM_MAX_LAZY_TOTAL ||
        (uint32_t)in->item_h - (uint32_t)AM_LAZY_ITEM_H_MIN >
            (uint32_t)(AM_LAZY_ITEM_H_MAX - AM_LAZY_ITEM_H_MIN) ||
        (uint32_t)in->display_scale - (uint32_t)AM_SCALE_Q4_MIN >
            (uint32_t)(AM_SCALE_Q4_MAX - AM_SCALE_Q4_MIN)) {
        return AM_ERR_INVALID;
    }
    return lazy_window(in, o);
}

/* ========================================================================= */
/* Measurement cache                                                         */
/* ========================================================================= */

/* 64-bit word-at-a-time measurement key hash: folds header words w0/w1 directly
 * and hashes k->text in 8-byte chunks via splitmix64 mixing. Strictly a transient
 * in-RAM cache key (AmMEntry.hash / AmMReq.hash) that never reaches the AMBP wire. */
static inline uint64_t mk_mix64(uint64_t x) {
    x ^= x >> 30;
    x *= UINT64_C(0xBF58476D1CE4E5B9);
    x ^= x >> 27;
    x *= UINT64_C(0x94D049BB133111EB);
    return x ^ (x >> 31);
}

static uint64_t mk_hash(const AmMKey *k) {
    uint64_t w0 = ((uint64_t)k->font_id) |
                  ((uint64_t)k->font_weight << 16) |
                  ((uint64_t)k->max_lines << 32) |
                  ((uint64_t)k->text_len << 48);
    uint64_t w1 = ((uint64_t)(uint32_t)k->font_size_q4) |
                  ((uint64_t)(uint32_t)k->max_w_q4 << 32);
    uint64_t h = (w0 ^ UINT64_C(0x9E3779B97F4A7C15)) * UINT64_C(0xBF58476D1CE4E5B9);
    h = (h ^ (h >> 32) ^ w1) * UINT64_C(0x94D049BB133111EB);
    const uint8_t *p = k->text;
    uint32_t n = k->text_len;
    while (n >= 8U) {
        h = (h ^ am_rd_u64(p)) * UINT64_C(0x9E3779B97F4A7C15);
        h ^= h >> 32;
        p += 8U;
        n -= 8U;
    }
    if (n != 0U) {
        uint64_t tail = (n & 4U) ? am_rd_u32(p) : 0;
        if (n & 2U) tail |= (uint64_t)am_rd_u16(p + (n & 4U)) << (8U * (n & 4U));
        if (n & 1U) tail |= (uint64_t)p[n - 1U] << (8U * (n - 1U));
        h = (h ^ tail) * UINT64_C(0x9E3779B97F4A7C15);
    }
    return mk_mix64(h);
}

static bool mk_entry_eq(const AmApp *app, const AmMEntry *e, const AmMKey *k, uint64_t h) {
    return e->hash == h && e->str_len == k->text_len && e->font_id == k->font_id &&
           e->font_weight == k->font_weight && e->max_lines == k->max_lines &&
           e->font_size_q4 == k->font_size_q4 && e->max_w_q4 == k->max_w_q4 &&
           am_memcmp(app->mcache_pool + e->str_off, k->text, k->text_len) == 0;
}

/* Share the hash between the cache probe and pending-request deduplication. */
static uint32_t mcache_lookup_h(AmApp *app, const AmMKey *k, uint64_t hs,
                                int32_t *w, int32_t *h) {
    if (app->mcache_count == 0U) return 0;
    uint32_t mask = app->mcache_mask;
    uint32_t slots = app->cfg.mcache_slots;
    uint32_t s = (uint32_t)(hs & mask);
    for (uint32_t probe = 0; probe < slots; ++probe) {
        AmMEntry *e = &app->mcache[(s + probe) & mask];
        if (!e->used) return 0;
        if (mk_entry_eq(app, e, k, hs)) {
            *w = e->w_q4;
            *h = e->h_q4;
            return 1;
        }
    }
    return 0;
}

void am_mcache_flush(AmApp *app, uint32_t env_gen) {
    if (app->mcache_count != 0U) {
        uint32_t slots = app->cfg.mcache_slots;
        for (uint32_t i = 0; i < slots; ++i) app->mcache[i].used = 0;
    }
    app->mcache_count = 0;
    app->mcache_pool_used = 0;
    app->mcache_env_gen = env_gen;
}

uint32_t am_mcache_lookup(AmApp *app, const AmMKey *k, int32_t *w, int32_t *h) {
    if (app->mcache_count == 0U) return 0;
    return mcache_lookup_h(app, k, mk_hash(k), w, h);
}

int am_mcache_insert(AmApp *app, const AmMKey *k, int32_t w, int32_t h) {
    if ((uint32_t)k->text_len > app->cfg.mcache_pool_bytes) return AM_ERR_OOM;
    uint64_t hs = mk_hash(k);
    int32_t ow, oh;
    if (mcache_lookup_h(app, k, hs, &ow, &oh)) return AM_OK;
    if (app->mcache_count >= app->cfg.mcache_max_entries ||
        (uint32_t)k->text_len > app->cfg.mcache_pool_bytes - app->mcache_pool_used) {
        /* Every layout round restarts from scratch and needs all of the turn's measurements at
         * once. After one capacity flush the cache holds only this turn's entries, so a second
         * one proves the working set exceeds the slab tier's cache: each further round would
         * evict its own results and re-request them until AM_ERR_MEASURE_LIMIT. Fail closed. */
        if (app->turn.mcache_evicted) return AM_ERR_OOM;
        app->turn.mcache_evicted = true;
        am_mcache_flush(app, app->mcache_env_gen);
    }
    uint32_t mask = app->mcache_mask;
    uint32_t slots = app->cfg.mcache_slots;
    uint32_t s = (uint32_t)(hs & mask);
    for (uint32_t probe = 0; probe < slots; ++probe) {
        AmMEntry *e = &app->mcache[(s + probe) & mask];
        if (e->used) continue;
        e->used = 1;
        e->hash = hs;
        e->str_off = app->mcache_pool_used;
        e->str_len = k->text_len;
        e->font_id = k->font_id;
        e->font_weight = k->font_weight;
        e->max_lines = k->max_lines;
        e->font_size_q4 = k->font_size_q4;
        e->max_w_q4 = k->max_w_q4;
        e->w_q4 = w;
        e->h_q4 = h;
        if (k->text_len != 0U) am_memcpy(app->mcache_pool + app->mcache_pool_used, k->text, k->text_len);
        app->mcache_pool_used += k->text_len;
        app->mcache_count += 1U;
        return AM_OK;
    }
    return AM_ERR_OOM;
}

/* ========================================================================= */
/* Layout run state                                                          */
/* ========================================================================= */

typedef struct {
    const AmVNodeObj *vn;
    int32_t bw, iw;       /* base (unclamped) and clamped intrinsic outer width */
    int32_t bh, ih;
    struct { int32_t w, h; } text[2];
    uint16_t wrap_line;   /* line index in a wrapping stack */
} LAux;
_Static_assert(offsetof(LAux, vn) == 0 &&
               AT(LAux, bw, sizeof(void *), int32_t) && AT(LAux, iw, sizeof(void *) + 4U, int32_t) &&
               AT(LAux, bh, sizeof(void *) + 8U, int32_t) && AT(LAux, ih, sizeof(void *) + 12U, int32_t) &&
               AT(LAux, wrap_line, sizeof(void *) + 32U, uint16_t) &&
               sizeof(LAux) == (sizeof(void *) == 8U ? 48U : 40U), "layout record");
#undef AT

#if !defined(__wasm__) && defined(__BYTE_ORDER__) && __BYTE_ORDER__ == __ORDER_LITTLE_ENDIAN__
#define AM_LAY_NATIVE_LE_FAST 1
static inline uint64_t lay_hdr_word(const void *p) {
    uint64_t w;
    am_memcpy(&w, p, 8U);
    return w;
}
#else
#define AM_LAY_NATIVE_LE_FAST 0
#endif

#define AM_MREQ_HT_CAP 1024U

typedef struct {
    AmApp     *app;
    AmExecCtx *ctx;
    uint8_t   *tb;
    AmTreeHdr *th;
    AmTNode   *nodes;
    uint32_t   max_nodes;
    LAux      *aux;
    uint8_t   *ob;          /* old tree buffer or NULL */
    uint32_t  *old_list_ht; /* list_id -> old index + 1 */
    uint32_t   old_list_cap;
    uint32_t   misses;      /* misses this phase */
    uint32_t   mmq_pos;
    uint16_t   round;
    uint32_t   agg_native_config_bytes;
    uint16_t  *mreq_ht;     /* open-addressed hash -> mreqs index + 1 */
    /* Non-recursive scratch for lay_fill prop pass (0 bytes added to lay_fill stack frame). */
    const uint8_t *prop_sp[64];
    uint32_t       prop_sl[64];
#if AM_LAY_NATIVE_LE_FAST
    /* Scalar-hoisted spaces[0] (frame nursery) and spaces[3] (code-arena const strings)
     * refreshed on entry and after every render_row() to avoid ~220 4-space scans/frame. */
    uintptr_t  s0_base;
    size_t     s0_used;
    uint16_t   s0_vn_hdr16;
    uint16_t   s0_str_hdr16;
    uintptr_t  s3_base;
    size_t     s3_used;
    uint16_t   s3_str_hdr16;
#endif
} Lay;

#if AM_LAY_NATIVE_LE_FAST
/* Soundness invariant: spaces[0] (frame) and spaces[3] (slot->str_arena) are
 * bump-only arenas that never shrink or rebase during am_layout_run (only grow
 * when render_row() allocates/interns, after which lay_refresh_spaces() updates
 * s0_used/s3_used). Both fast helpers enforce the exact am_val_obj header/bounds
 * checks (plus payload_len >= sizeof(AmVNodeObj)-8 for VNodes) and fall back to
 * am_val_obj / am_val_get_str on any miss. */
static inline void lay_refresh_spaces(Lay *L) {
    const AmExecCtx *ctx = L->ctx;
    L->s0_base = 0U; L->s0_used = 0U; L->s0_vn_hdr16 = 0U; L->s0_str_hdr16 = 0U;
    L->s3_base = 0U; L->s3_used = 0U; L->s3_str_hdr16 = 0U;
    if (ctx->nspaces > 0U && ctx->spaces[0] != NULL && ctx->spaces[0]->base != NULL) {
        L->s0_base = (uintptr_t)ctx->spaces[0]->base;
        L->s0_used = ctx->spaces[0]->used;
        uint16_t aid = (uint16_t)ctx->spaces[0]->arena_id << 8;
        L->s0_vn_hdr16  = (uint16_t)AM_TAG_VNODE | aid;
        L->s0_str_hdr16 = (uint16_t)AM_TAG_STR   | aid;
    }
    if (ctx->nspaces > 3U && ctx->spaces[3] != NULL && ctx->spaces[3]->base != NULL) {
        L->s3_base = (uintptr_t)ctx->spaces[3]->base;
        L->s3_used = ctx->spaces[3]->used;
        L->s3_str_hdr16 = (uint16_t)AM_TAG_STR | ((uint16_t)ctx->spaces[3]->arena_id << 8);
    }
}

static inline AmVNodeObj *lay_get_vnode_fast(const Lay *L, AmVal v) {
    if (am_val_tag(v) != AM_TAG_VNODE) return NULL;
    uintptr_t p = (uintptr_t)am_val_raw_ptr(v);
    if (L->s0_used >= sizeof(AmVNodeObj) && p >= L->s0_base &&
        (size_t)(p - L->s0_base) <= (L->s0_used - sizeof(AmVNodeObj))) {
        uint64_t hw = lay_hdr_word((const void *)p);
        uint32_t plen = (uint32_t)(hw >> 32);
        if ((uint16_t)hw == L->s0_vn_hdr16 &&
            plen >= sizeof(AmVNodeObj) - 8U &&
            (size_t)plen <= (L->s0_used - (size_t)(p - L->s0_base)) - 8U) {
            return (AmVNodeObj *)(void *)p;
        }
    }
    return (AmVNodeObj *)am_val_obj(L->ctx, v, AM_TAG_VNODE);
}

static inline bool lay_str_in_arena(uintptr_t p, uintptr_t base, size_t used, uint16_t hdr16,
                                    const uint8_t **out_ptr, uint32_t *out_len) {
    if (used >= 8U && p >= base && (size_t)(p - base) <= (used - 8U)) {
        uint64_t hw = lay_hdr_word((const void *)p);
        uint32_t plen = (uint32_t)(hw >> 32);
        if ((uint16_t)hw == hdr16 && (size_t)plen <= (used - (size_t)(p - base)) - 8U) {
            *out_ptr = (const uint8_t *)p + 8U;
            *out_len = plen;
            return true;
        }
    }
    return false;
}

static inline bool lay_get_str_fast(const Lay *L, AmVal v,
                                    const uint8_t **out_ptr, uint32_t *out_len) {
    if (am_val_tag(v) != AM_TAG_STR) return false;
    uintptr_t p = (uintptr_t)am_val_raw_ptr(v);
    if (lay_str_in_arena(p, L->s3_base, L->s3_used, L->s3_str_hdr16, out_ptr, out_len) ||
        lay_str_in_arena(p, L->s0_base, L->s0_used, L->s0_str_hdr16, out_ptr, out_len)) return true;
    return am_val_get_str(L->ctx, v, out_ptr, out_len);
}
#else
#define lay_refresh_spaces(L)       ((void)(L))
#define lay_get_vnode_fast(L, v)    ((AmVNodeObj *)am_val_obj((L)->ctx, (v), AM_TAG_VNODE))
#define lay_get_str_fast(L, v, p, l) am_val_get_str((L)->ctx, (v), (p), (l))
#endif

static int lay_charge(Lay *L, int64_t units) {
    return am_ctx_charge_work(L->ctx, units);
}

static int lay_alloc_nodes(Lay *L, uint32_t n, uint32_t *first) {
    uint64_t front = 64ULL + ((uint64_t)L->th->node_count + n) * sizeof(AmTNode);
    if (front + L->th->back_bytes > L->th->cap || (uint64_t)L->th->node_count + n > L->max_nodes) {
        return AM_ERR_FRAME_LIMIT;
    }
    *first = L->th->node_count;
    am_memset(&L->nodes[*first], 0, (size_t)n * sizeof(AmTNode));
    am_memset(&L->aux[*first], 0, (size_t)n * sizeof(LAux));
    L->th->node_count += n;
    return AM_OK;
}

static int lay_alloc_back(Lay *L, uint32_t bytes, uint32_t *off) {
    uint64_t need = am_align8(bytes);
    uint64_t front = 64ULL + (uint64_t)L->th->node_count * sizeof(AmTNode);
    if (front + L->th->back_bytes + need > L->th->cap) return AM_ERR_FRAME_LIMIT;
    L->th->back_bytes += (uint32_t)need;
    *off = L->th->cap - L->th->back_bytes;
    return AM_OK;
}

static bool lay_is_text(uint8_t k) {
    return k == AM_VIEW_TEXT || k == AM_VIEW_BUTTON || k == AM_VIEW_TEXT_FIELD;
}

static int lay_fill(Lay *L, uint32_t idx, const AmVNodeObj *vn, uint32_t parent,
                    uint32_t depth, bool in_row);

static int lay_fill_children(Lay *L, uint32_t idx, const AmVNodeObj *vn, uint32_t depth,
                             bool in_row) {
    if (vn->child_count == 0U) return AM_OK;
    uint32_t first;
    int rc = lay_alloc_nodes(L, vn->child_count, &first);
    if (rc != AM_OK) return rc;
    L->nodes[idx].first_child = first;
    L->nodes[idx].child_count = vn->child_count;
    for (uint32_t i = 0; i < vn->child_count; ++i) {
        AmVNodeObj *c = lay_get_vnode_fast(L, vn->children[i]);
        if (c == NULL) return AM_ERR_INVALID;
        rc = lay_fill(L, first + i, c, idx + 1U, depth + 1U, in_row);
        if (rc != AM_OK) return rc;
    }
    return AM_OK;
}

static int lay_write_prop(Lay *L, AmTProp *dst, const AmPropEntry *e, uint32_t i) {
    dst->prop_id = e->prop_id;
    dst->_pad = 0;
    if (e->is_str) {
        uint32_t l = L->prop_sl[i], soff = 0;
        if (l != 0U) {
            int rc = lay_alloc_back(L, l, &soff);
            if (rc != AM_OK) return rc;
            am_memcpy(L->tb + soff, L->prop_sp[i], l);
        }
        dst->is_str = 1; dst->i32 = 0; dst->str_off = soff; dst->str_len = l;
    } else {
        dst->is_str = 0; dst->i32 = e->i32_val; dst->str_off = 0; dst->str_len = 0;
    }
    return AM_OK;
}

static inline void lay_set_inj_prop(AmTProp *dst, uint16_t pid, uint8_t is_str, int32_t i32) {
    dst->prop_id = pid; dst->is_str = is_str; dst->_pad = 0;
    dst->i32 = i32; dst->str_off = 0; dst->str_len = 0;
}

static int lay_fill_props(Lay *L, uint32_t idx, const AmVNodeObj *vn) {
    if (vn->prop_count > 64U) return AM_ERR_INVALID;
    bool is_tf = vn->kind == AM_VIEW_TEXT_FIELD, is_native = vn->kind == AM_VIEW_NATIVE;
    bool has_text = false, has_native_kind = false;
    uint32_t kept = 0;
    uint64_t keep_mask = 0;
    for (uint32_t i = 0; i < vn->prop_count; ++i) {
        const AmPropEntry *e = &vn->props[i];
        if (!e->is_str) {
            if (e->i32_val == am_prop_i32_default(e->prop_id) &&
                (!is_tf || e->prop_id != AM_PROP_FIELD_ID) &&
                e->prop_id != AM_PROP_NAV_TRANSITION) continue;
            keep_mask |= (UINT64_C(1) << i); kept += 1U;
            continue;
        }
        if ((e->prop_id == AM_PROP_NATIVE_KIND || e->prop_id == AM_PROP_NATIVE_CONFIG) && !is_native)
            return AM_ERR_INVALID;
        const uint8_t *s = NULL; uint32_t l = 0;
        bool ok = lay_get_str_fast(L, e->str_val, &s, &l);
        L->prop_sp[i] = s; L->prop_sl[i] = l;
        if (!((is_tf && e->prop_id == AM_PROP_TEXT) || (ok && l != 0U))) continue;
        keep_mask |= (UINT64_C(1) << i); kept += 1U;
        if (e->prop_id == AM_PROP_TEXT) has_text = true;
        if (e->prop_id == AM_PROP_NATIVE_KIND) {
            if (!am_ascii_id_valid(s, l, AM_NATIVE_KIND_MAX_BYTES)) return AM_ERR_INVALID;
            has_native_kind = true;
        } else if (e->prop_id == AM_PROP_NATIVE_CONFIG) {
            uint32_t cap = (L->app->slab_bytes < 1024U * 1024U)
                ? AM_NATIVE_CONFIG_AGG_WIDGET : AM_NATIVE_CONFIG_AGG_LARGE;
            if (l > cap || L->agg_native_config_bytes > cap - l) return AM_ERR_OOM;
            L->agg_native_config_bytes += l;
        }
    }
    if (is_native && !has_native_kind) return AM_ERR_INVALID;
    bool inj_rev = is_tf, inj_text = is_tf && !has_text, inj_sch = vn->kind == AM_VIEW_SCROLL_VIEW;
    uint32_t pc = kept + (inj_rev ? 1U : 0U) + (inj_text ? 1U : 0U) + (inj_sch ? 1U : 0U), off = 0;
    int rc = lay_alloc_back(L, 16U * pc + 8U * vn->bind_count, &off);
    if (rc != AM_OK) return rc;
    AmTNode *n = &L->nodes[idx];
    n->extra_off = off; n->prop_count = (uint16_t)pc; n->bind_count = vn->bind_count;
    AmTProp *tp = am_tree_props(L->tb, n);
    uint32_t w = 0;
    if (!inj_rev && !inj_sch && !inj_text) {
        uint64_t km = keep_mask;
        while (km != 0U) {
#if defined(__clang__) || defined(__GNUC__)
            uint32_t i = (uint32_t)__builtin_ctzll(km);
#else
            uint32_t i = 0; while (((km >> i) & 1U) == 0U) i += 1U;
#endif
            km &= km - 1U;
            if ((rc = lay_write_prop(L, &tp[w++], &vn->props[i], i)) != AM_OK) return rc;
        }
    } else {
        bool rev_done = !inj_rev, sch_done = !inj_sch, text_done = !inj_text;
        for (uint32_t i = 0; i <= vn->prop_count; ++i) {
            uint16_t next_id = (i < vn->prop_count) ? vn->props[i].prop_id : 0xFFFFU;
            if (!rev_done && AM_PROP_TEXT_REV < next_id) { lay_set_inj_prop(&tp[w++], AM_PROP_TEXT_REV, 0, 1); rev_done = true; }
            if (!sch_done && AM_PROP_SCROLL_CONTENT_H < next_id) { lay_set_inj_prop(&tp[w++], AM_PROP_SCROLL_CONTENT_H, 0, 0); sch_done = true; }
            if (!text_done && AM_PROP_TEXT < next_id) { lay_set_inj_prop(&tp[w++], AM_PROP_TEXT, 1, 0); text_done = true; }
            if (i == vn->prop_count) break;
            if ((keep_mask & (UINT64_C(1) << i)) == 0U) continue;
            if ((rc = lay_write_prop(L, &tp[w++], &vn->props[i], i)) != AM_OK) return rc;
        }
    }
    if (vn->bind_count != 0U) {
        _Static_assert(sizeof(AmTBind) == sizeof(AmBindEntry) &&
                       offsetof(AmTBind, ev_kind) == offsetof(AmBindEntry, ev_kind) &&
                       offsetof(AmTBind, handler_id) == offsetof(AmBindEntry, handler_id),
                       "AmTBind and AmBindEntry layout must match");
        am_memcpy(am_tree_binds(L->tb, n), vn->binds, (size_t)vn->bind_count * sizeof(AmTBind));
    }
    return AM_OK;
}

static int lay_fill(Lay *L, uint32_t idx, const AmVNodeObj *vn, uint32_t parent,
                    uint32_t depth, bool in_row) {
    if (depth > AM_MAX_TREE_DEPTH) return AM_ERR_INVALID;
    int rc = lay_charge(L, 1);
    if (rc != AM_OK) return rc;
    if ((in_row && (vn->kind == AM_VIEW_LAZY_LIST || vn->kind == AM_VIEW_NATIVE)) ||
        (vn->kind == AM_VIEW_NATIVE && vn->child_count != 0U)) return AM_ERR_INVALID;
    AmTNode *n = &L->nodes[idx];
    L->aux[idx].vn = vn;
    n->kind = vn->kind; n->key = vn->key; n->parent = parent;
    n->depth = (uint16_t)depth; n->field_id = vn->field_id;
    if (vn->kind == AM_VIEW_LAZY_LIST) {
        n->list_id = vn->list_id; n->total_items = vn->lazy_total_items;
        n->item_h = vn->lazy_item_h_q4; n->base_ov = vn->lazy_base_overscan; n->max_ov = vn->lazy_max_overscan;
    }
    n->req_jump_target = vn->scroll_target_y_q4;
    n->req_jump_seq = vn->scroll_jump_seq;
    if ((rc = lay_fill_props(L, idx, vn)) != AM_OK) return rc;
    return vn->child_count == 0U ? AM_OK : lay_fill_children(L, idx, vn, depth, in_row);
}

/* ========================================================================= */
/* Measurement requests                                                      */
/* ========================================================================= */

static void lay_text_key(Lay *L, const AmTNode *n, int32_t max_w, AmMKey *k) {
    /* Explicit scalar initializers avoid the store-to-load forwarding stall
     * triggered when am_memset(k, 0, 24) was immediately followed by partial
     * 16-bit writes to k->font_weight / k->max_lines / ...; the compiler now
     * stores every field once, in order, with no overlap. */
    k->font_id = 0;
    k->font_weight = 400;
    k->max_lines = 0;
    k->font_size_q4 = 224;
    k->max_w_q4 = max_w;
    k->text = NULL;
    k->text_len = 0;
    AmTProp *p = am_tree_props(L->tb, n);
    const AmTProp *text = NULL, *ph = NULL;
    for (uint32_t i = 0; i < n->prop_count; ++i) {
        uint16_t pid = p[i].prop_id;
        if (pid > AM_PROP_PLACEHOLDER) break;
        switch (pid) {
            case AM_PROP_FONT_WEIGHT: k->font_weight = (uint16_t)p[i].i32; break;
            case AM_PROP_FONT_SIZE_Q4: k->font_size_q4 = p[i].i32; break;
            case AM_PROP_MAX_LINES: k->max_lines = (uint16_t)p[i].i32; break;
            case AM_PROP_TEXT: text = &p[i]; break;
            case AM_PROP_PLACEHOLDER: ph = &p[i]; break;
            default: break;
        }
    }
    if ((text == NULL || text->str_len == 0U) && n->kind == AM_VIEW_TEXT_FIELD && ph != NULL) {
        text = ph;
    }
    if (text != NULL && text->str_len != 0U) {
        k->text = L->tb + text->str_off;
        k->text_len = (uint16_t)text->str_len;
    } else {
        k->text = L->tb;
        k->text_len = 0;
    }
}

/* A hash hit is only a candidate. Compare the full measurement key. */
static bool mreq_eq(const AmApp *app, const AmMReq *r, const AmMKey *k, uint64_t hs) {
    return r->hash == hs && r->text_len == k->text_len && r->font_id == k->font_id &&
           r->font_weight == k->font_weight && r->max_lines == k->max_lines &&
           r->font_size_q4 == k->font_size_q4 && r->max_w_q4 == k->max_w_q4 &&
           am_memcmp(app->mmq_buf + r->text_off, k->text, k->text_len) == 0;
}

/* Fill the measured size on a hit; on a miss enqueue at most one AMMQ request. */
static void lay_measure(Lay *L, const AmMKey *k, int32_t *w, int32_t *h) {
    AmApp *app = L->app;
    uint64_t hs = mk_hash(k);
    if (mcache_lookup_h(app, k, hs, w, h)) { app->stats.measure_cache_hits += 1U; return; }
    L->misses += 1U;
    uint32_t slot = (uint32_t)hs & (AM_MREQ_HT_CAP - 1U);
    if (app->mreq_count == 0U) {
        am_memset(L->mreq_ht, 0, AM_MREQ_HT_CAP * sizeof(uint16_t));
    } else {
        while (L->mreq_ht[slot] != 0U) {
            if (mreq_eq(app, &app->mreqs[L->mreq_ht[slot] - 1U], k, hs)) return;
            slot = (slot + 1U) & (AM_MREQ_HT_CAP - 1U);
        }
    }
    uint32_t need = 20U + k->text_len;
    if (app->mreq_count >= AM_MAX_MEASURE_BATCH || need > app->cfg.mmq_buf_bytes - L->mmq_pos) return;
    uint32_t idx = app->mreq_count++;
    AmMReq *r = &app->mreqs[idx];
    r->req_id = app->turn.next_req_id++; r->font_id = k->font_id; r->font_weight = k->font_weight;
    r->font_size_q4 = k->font_size_q4; r->max_w_q4 = k->max_w_q4; r->max_lines = k->max_lines;
    r->text_len = k->text_len; r->hash = hs; r->answered = 0;
    uint8_t *p = app->mmq_buf + L->mmq_pos;
    am_wr_u32(p, r->req_id); am_wr_u16(p + 4, r->font_id); am_wr_u16(p + 6, r->font_weight);
    am_wr_i32(p + 8, r->font_size_q4); am_wr_i32(p + 12, r->max_w_q4);
    am_wr_u16(p + 16, r->max_lines); am_wr_u16(p + 18, r->text_len);
    if (k->text_len != 0U) am_memcpy(p + 20, k->text, k->text_len);
    r->text_off = L->mmq_pos + 20U;
    L->mmq_pos += need;
    L->mreq_ht[slot] = (uint16_t)(idx + 1U);
    app->stats.measure_cache_misses += 1U;
}

/* ========================================================================= */
/* Subtree layout passes                                                     */
/* ========================================================================= */

static int lay_check_q4(int64_t v) {
    return (v < 0 || v > AM_Q4_COORD_MAX) ? AM_ERR_OVERFLOW : AM_OK;
}

/* Collect text in pre-order, then fold child sizes in source order. A miss suppresses
 * subsequent folds, but never skips a measurement or changes a traversal charge. */
static int lay_intrinsic(Lay *L, uint32_t idx, bool height) {
    AmTNode *n = &L->nodes[idx];
    LAux *x = &L->aux[idx];
    const AmLayoutStyle *s = &x->vn->style;
    int rc = lay_charge(L, 1);
    if (rc != AM_OK) return rc;
    if (lay_is_text(n->kind)) {
        int32_t limit = height ? n->w - s->pad_left_q4 - s->pad_right_q4 : AM_Q4_COORD_MAX;
        if (limit < 0) limit = 0;
        if (height && x->text[0].w <= limit) x->text[1] = x->text[0];
        else {
            AmMKey k;
            lay_text_key(L, n, limit, &k);
            lay_measure(L, &k, &x->text[height].w, &x->text[height].h);
        }
    }
    bool row = n->kind == AM_VIEW_HSTACK;
    bool sum = height ? n->kind == AM_VIEW_VSTACK || n->kind == AM_VIEW_SCROLL_VIEW : row;
    bool wrapped = height && row && am_layout_flags_wrap(s->layout_flags) != 0U;
    int64_t content = 0, line_h = 0;
    uint32_t line = 0;
    for (uint32_t i = 0; i < n->child_count; ++i) {
        uint32_t c = n->first_child + i;
        if ((L->nodes[c].flags & AM_TN_ROW) != 0U) continue;
        if ((rc = lay_intrinsic(L, c, height)) != AM_OK) return rc;
        if (L->misses != 0U) continue;
        LAux *a = &L->aux[c];
        int64_t size = height ? a->ih : a->iw;
        if (wrapped) {
            if (i == 0U || a->wrap_line != line) {
                content += line_h + (line ? s->gap_q4 : 0);
                line = a->wrap_line;
                line_h = size;
            } else if (size > line_h) line_h = size;
        } else if (sum) content += size + (i ? s->gap_q4 : 0);
        else if (size > content) content = size;
        if ((rc = lay_check_q4(content)) != AM_OK) return rc;
    }
    if (L->misses != 0U) return AM_OK;
    if (wrapped) {
        content += line_h + (line ? s->gap_q4 : 0);
        if ((rc = lay_check_q4(content)) != AM_OK) return rc;
    }
    if (lay_is_text(n->kind)) content = height ? x->text[1].h : x->text[0].w;
    if (n->kind == AM_VIEW_TOGGLE) content = height ? AM_TOGGLE_H_Q4 : AM_TOGGLE_W_Q4;
    int64_t pair = am_layout_s_size((const uint32_t *)(const void *)s, height, content, -1, 0);
    if (pair < 0) return (int)pair;
    if (height) { x->bh = (int32_t)(pair >> 32); x->ih = (int32_t)(uint32_t)pair; }
    else { x->bw = (int32_t)(pair >> 32); x->iw = (int32_t)(uint32_t)pair; }
    return AM_OK;
}

/* Assign widths, or heights and positions, below a root in pre-order. The free scratch holds the flex items, sizes,
 * positions, indices and flags of one stack, 53 bytes per child. A misplaced child (stop) fails the layout only
 * after its subtree, so an earlier work error in there still wins. */
static int lay_assign(Lay *L, uint32_t root, bool height) {
    const AmArena *scratch = &L->app->scratch;
    uint8_t *slab = (uint8_t *)L->app, *bytes = scratch->base + scratch->used;
    int64_t len = (int64_t)L->app->slab_bytes, base = (int64_t)(uintptr_t)slab, *t = (int64_t *)(void *)bytes;
    for (uint32_t i = root, end = 0, stop = UINT32_MAX;;) {
        AmTNode *n = &L->nodes[i];
        uint32_t first = n->first_child, cn = n->child_count; /* lazy lists have no children yet */
        if (cn != 0U || (height && n->kind == AM_VIEW_SCROLL_VIEW)) {
            const AmLayoutStyle *s = &L->aux[i].vn->style;
            bool vertical = n->kind == AM_VIEW_VSTACK, stack = vertical || n->kind == AM_VIEW_HSTACK;
            int64_t q = (uint8_t *)&L->nodes[first] - slab, a = (uint8_t *)&L->aux[first] - slab, lines = 0, rc = 0;
            int32_t w = n->w - s->pad_left_q4 - s->pad_right_q4, h = n->h - s->pad_top_q4 - s->pad_bot_q4;
            uint8_t wrap = !stack || (vertical && s->h_q4 < 0) ? 0U : am_layout_flags_wrap(s->layout_flags);
            if (w < 0) w = 0;
            if (h < 0) h = 0;
            if (stack && vertical == height) {
                if (53U * (size_t)cn > scratch->cap - scratch->used) return AM_ERR_OOM;
                rc = am_layout_s_flex(slab, len, base, q, a, cn, t, t + 4U * cn, t + 5U * cn,
                                      (uint32_t *)(void *)(t + 6U * cn), bytes + 52U * (size_t)cn, &L->ctx->work,
                                      height ? h : w, s->gap_q4, s->justify, height + 2 * wrap);
            } else if (!height) {
                rc = am_layout_s_widths(slab, len, base, q, a, cn, w, s->align_items);
            }
            /* The kernel emptied the budget; charge once more to record the trap. */
            if (rc != 0) return rc == AM_ERR_FUEL ? lay_charge(L, INT64_MAX) : (int)rc;
            if (height) {
                if (wrap) {
                    lines = L->aux[first + cn - 1U].wrap_line + 1;
                    if (lay_charge(L, lines) != AM_OK) return AM_ERR_FUEL;
                    rc = am_layout_s_lines(slab, len, q, a, cn, t, lines, vertical, vertical ? w : h, s->gap_q4,
                                           s->layout_flags);
                    if (rc != 0) return (int)rc;
                }
                rc = am_layout_s_place(slab, len, base, q, a, cn, t, n->kind, (const uint32_t *)(const void *)s, w, h,
                                       lines, am_layout_flags_rtl(s->layout_flags) ? n->w : -1);
                if (rc < 0) return (int)rc;
                if (rc < cn) stop = first + (uint32_t)rc;
                else if (n->kind == AM_VIEW_SCROLL_VIEW) {
                    const AmTNode *last = cn != 0U ? &L->nodes[first + cn - 1U] : NULL;
                    rc = am_layout_s_scroll(s->pad_top_q4, s->pad_bot_q4, last ? (int64_t)last->y + last->h : 0,
                                            L->app->turn.vp.scale);
                    if (rc < 0 && cn == 0U) return (int)rc;
                    if (rc < 0) stop = first + cn - 1U;
                    n->content_h = rc;
                    AmTProp *pp = am_tree_find_prop(L->tb, n, AM_PROP_SCROLL_CONTENT_H);
                    if (pp != NULL) pp->i32 = (int32_t)rc;
                }
            }
        }
        if (cn != 0U) { i = first; end = first + cn; continue; }
        for (;;) {
            if (i == stop) return AM_ERR_OVERFLOW;
            if (i == root) return AM_OK;
            if (++i < end) break;
            i = L->nodes[i - 1U].parent - 1U;
            if (i == root) continue;
            const AmTNode *up = &L->nodes[L->nodes[i].parent - 1U];
            end = up->first_child + up->child_count;
        }
    }
}

/* Fused measurement rounds and layout passes over the nr roots from node lo on: the views (lo = 0) or the list rows,
 * whose parents precede lo. Each root already has its position and size. */
static int lay_subtrees(Lay *L, uint32_t lo, uint32_t nr) {
    for (uint16_t pass = 0; pass < 4U; ++pass) {
        bool height = pass > 1U;
        for (uint32_t i = lo, k = 0; k < nr; ++i) {
            if (L->nodes[i].parent > lo) continue;
            int rc = (pass & 1U) ? lay_assign(L, i, height) : lay_intrinsic(L, i, height);
            if (rc != AM_OK) return rc;
            ++k;
        }
        if (L->misses != 0U) {
            L->round = (uint16_t)(1U + height);
            return AM_STATUS_MEASURE_PENDING;
        }
    }
    return AM_OK;
}

/* ========================================================================= */
/* View result -> tree                                                       */
/* ========================================================================= */

static int lay_build_roots(Lay *L, AmVal view) {
    AmExecCtx *ctx = L->ctx;
    AmVal main = AM_NIL, *el = NULL;
    uint32_t n = 0;
    if (am_val_tag(view) == AM_TAG_VNODE) { main = view; }
    else if (am_val_get_vec(ctx, view, &el, &n)) {
        if (n == 0U || n > 1U + AM_MAX_PRESENT_DEPTH) return AM_ERR_INVALID;
        main = el[0];
    } else if (view != AM_NIL) { return AM_ERR_INVALID; }
    int rc;
    if (main != AM_NIL) {
        AmVNodeObj *vn = (AmVNodeObj *)am_val_obj(ctx, main, AM_TAG_VNODE);
        if (vn == NULL) return AM_ERR_INVALID;
        uint32_t idx;
        if ((rc = lay_alloc_nodes(L, 1, &idx)) != AM_OK || (rc = lay_fill(L, idx, vn, 0, 1, false)) != AM_OK) return rc;
        L->th->main_root = idx + 1U;
    }
    uint32_t screens = n > 0U ? n - 1U : 0U, poff = 0;
    if (screens == 0U) return AM_OK;
    if ((rc = lay_alloc_back(L, 16U * screens, &poff)) != AM_OK) return rc;
    L->th->present_off = poff; L->th->present_count = screens;
    for (uint32_t i = 0; i < screens; ++i) {
        AmVal *se; uint32_t sn, tl, toff = 0, idx; int64_t sid, pk; const uint8_t *title;
        if (!am_val_get_vec(ctx, el[i + 1U], &se, &sn) || sn != 4U ||
            !am_val_get_i64(se[0], &sid) || sid < 0 || sid > INT64_C(0xFFFFFFFF) ||
            !am_val_get_i64(se[1], &pk) || pk < AM_PRES_NAV || pk > AM_PRES_ALERT ||
            !am_val_get_str(ctx, se[2], &title, &tl) || tl > AM_STR_MAX_BYTES) return AM_ERR_INVALID;
        AmVNodeObj *vn = (AmVNodeObj *)am_val_obj(ctx, se[3], AM_TAG_VNODE);
        if (vn == NULL) return AM_ERR_INVALID;
        for (uint32_t j = 0; j < i; ++j)
            if (((AmTPresent *)(void *)(L->tb + poff + 16U * j))->screen_id == (uint32_t)sid) return AM_ERR_DUP_KEY;
        if (tl != 0U) {
            if ((rc = lay_alloc_back(L, tl, &toff)) != AM_OK) return rc;
            am_memcpy(L->tb + toff, title, tl);
        }
        if ((rc = lay_alloc_nodes(L, 1, &idx)) != AM_OK || (rc = lay_fill(L, idx, vn, 0, 1, false)) != AM_OK) return rc;
        AmTPresent *p = (AmTPresent *)(void *)(L->tb + poff + 16U * i);
        am_memset(p, 0, sizeof(*p));
        p->screen_id = (uint32_t)sid; p->root = idx + 1U;
        p->pres_kind = (uint8_t)pk; p->title_len = (uint16_t)tl; p->title_off = toff;
    }
    return AM_OK;
}

static uint32_t lay_old_list(const Lay *L, uint32_t list_id) {
    if (L->old_list_cap == 0U) return 0;
    uint32_t mask = L->old_list_cap - 1U;
    uint32_t s = (list_id * 2654435761U) & mask;
    for (uint32_t p = 0; p < L->old_list_cap; ++p) {
        uint32_t v = L->old_list_ht[(s + p) & mask];
        if (v == 0U) return 0;
        const AmTNode *on = &am_tree_nodes(L->ob)[v - 1U];
        if (on->list_id == list_id) return v;
    }
    return 0;
}

static int lay_index_old_lists(Lay *L) {
    L->old_list_cap = 0;
    L->old_list_ht = NULL;
    if (L->ob == NULL) return AM_OK;
    AmTreeHdr *oh = am_tree_hdr(L->ob);
    AmTNode *on = am_tree_nodes(L->ob);
    uint32_t lists = 0;
    for (uint32_t i = 0; i < oh->node_count; ++i)
        if (on[i].kind == AM_VIEW_LAZY_LIST) lists += 1U;
    if (lists == 0U) return AM_OK;
    L->old_list_ht = am_alloc_ht32(&L->app->scratch, lists, &L->old_list_cap);
    if (L->old_list_ht == NULL) return AM_ERR_OOM;
    uint32_t mask = L->old_list_cap - 1U;
    for (uint32_t i = 0; i < oh->node_count; ++i) {
        if (on[i].kind != AM_VIEW_LAZY_LIST) continue;
        uint32_t s = (on[i].list_id * 2654435761U) & mask;
        while (L->old_list_ht[s] != 0U) s = (s + 1U) & mask;
        L->old_list_ht[s] = i + 1U;
    }
    return AM_OK;
}

static int lay_lists(Lay *L, uint32_t main_count, uint32_t *nrows) {
    AmApp *app = L->app;
    AmCodeSlot *slot = &app->code[app->turn.staged_code_slot];
    size_t smark = app->scratch.used;
    uint32_t *ss_ht = NULL, ss_cap = 0;
    int rc = am_staged_ht_build(app, 0, &ss_ht, &ss_cap);
    if (rc != AM_OK) { app->scratch.used = smark; return rc; }
    for (uint32_t i = 0; i < main_count; ++i) {
        AmTNode *n = &L->nodes[i];
        if (n->kind != AM_VIEW_LAZY_LIST) continue;
        AmLazyIn in = {0};
        in.total = n->total_items; in.item_h = n->item_h; in.viewport_h = n->h;
        in.display_scale = app->turn.vp.scale; in.base_ov = n->base_ov; in.max_ov = n->max_ov;
        in.req_jump_seq = n->req_jump_seq; in.req_jump_target = n->req_jump_target;
        uint32_t ov = lay_old_list(L, n->list_id), sample = 0;
        if (ov != 0U) {
            const AmTNode *o = &am_tree_nodes(L->ob)[ov - 1U];
            in.committed_eff = o->eff_scroll; in.committed_max_scroll = o->max_scroll;
            in.committed_jump_seq = o->jump_seq; sample = o->last_sample_seq;
        }
        uint32_t sk = am_staged_ht_find(app, ss_ht, ss_cap, 0, n->list_id);
        const AmStagedScroll *ss = sk != 0U ? &app->staged_scroll[sk - 1U] : NULL;
        if (ss != NULL) { in.committed_eff = ss->scroll_y; in.velocity = ss->velocity; sample = ss->sample_seq; }
        AmLazyOut out;
        if ((rc = lazy_window(&in, &out)) != AM_OK) break;
        n->first_idx = out.first_idx; n->end_idx = out.end_idx; n->content_h = out.content_h;
        n->max_scroll = out.max_scroll; n->eff_scroll = out.clamped_scroll;
        n->jump_seq = out.staged_jump_seq; n->velocity = in.velocity; n->last_sample_seq = sample;
        n->flags = (uint8_t)((n->flags & ~(AM_TN_GEN_BUMP | AM_TN_NEW_JUMP | AM_TN_HAS_STAGED)) |
                             ((out.gen_bumped || sample >= AM_ROLLOVER_LIMIT) ? AM_TN_GEN_BUMP : 0U) |
                             (out.new_jump ? AM_TN_NEW_JUMP : 0U) | (ss != NULL ? AM_TN_HAS_STAGED : 0U));
        uint32_t rows = out.end_idx - out.first_idx;
        if (n->total_items > 0U && !am_engine_has_render_row(slot)) { rc = AM_ERR_NO_ROW_RENDERER; break; }
        if (rows == 0U) continue;
        *nrows += rows;
        uint32_t first;
        if ((rc = lay_alloc_nodes(L, rows, &first)) != AM_OK) break;
        n = &L->nodes[i]; n->first_child = first; n->child_count = rows;
        uint32_t list_id = n->list_id, fidx = n->first_idx, depth = n->depth;
        for (uint32_t r = 0; r < rows; ++r) {
            AmVal row;
            if ((rc = am_engine_render_row(app, slot, app->turn.staged_state, list_id, fidx + r, &row)) != AM_OK) break;
            lay_refresh_spaces(L);
            AmVNodeObj *vn = lay_get_vnode_fast(L, row);
            if (vn == NULL) { rc = AM_ERR_INVALID; break; }
            if ((rc = lay_fill(L, first + r, vn, i + 1U, depth + 1U, true)) != AM_OK) break;
            AmTNode *rn = &L->nodes[first + r];
            rn->key = (int64_t)(fidx + r);
            rn->flags |= AM_TN_ROW;
            rn->y = (int32_t)r * n->item_h; rn->w = n->w; rn->h = n->item_h;
        }
        if (rc != AM_OK) break;
    }
    app->scratch.used = smark;
    return rc;
}

/* ========================================================================= */
/* Entry point                                                               */
/* ========================================================================= */

/* R15 H-1: keep viewport/safe-area coords inside the q4 size envelope. */
static inline bool lay_vp_ok(int32_t v) { return (uint32_t)v <= (uint32_t)AM_Q4_COORD_MAX; }

int am_layout_run(AmApp *app) {
    AmTurn *t = &app->turn;
    if (t->vp.scale < AM_SCALE_Q4_MIN || t->vp.scale > AM_SCALE_Q4_MAX ||
        !lay_vp_ok(t->vp.w) || !lay_vp_ok(t->vp.h) || !lay_vp_ok(t->vp.safe_top) ||
        !lay_vp_ok(t->vp.safe_bot) || !lay_vp_ok(t->vp.safe_left) ||
        !lay_vp_ok(t->vp.safe_right) || !lay_vp_ok(t->vp.keyboard_bot)) return AM_ERR_INVALID;
    Lay L = {0};
    L.app = app; L.ctx = &app->ctx;
    app->frame.used = t->frame_mark;
    app->ctx.fuel = t->fuel_mark;
    app->ctx.work = t->work_mark;
    am_arena_reset(&app->scratch);
    app->mreq_count = 0;
    L.mmq_pos = AM_AMMQ_HDR_SIZE;
    if (app->mcache_env_gen != t->measure_env_gen) am_mcache_flush(app, t->measure_env_gen);

    L.tb = app->tree_buf[1U - app->tree_active];
    L.th = am_tree_hdr(L.tb);
    am_memset(L.th, 0, sizeof(*L.th));
    uint32_t tree_cap = app->cfg.tree_snapshot_bytes & ~7U;
    L.th->magic = AM_TREE_MAGIC; L.th->cap = tree_cap;
    L.th->measure_env_gen = t->measure_env_gen;
    L.th->vp_w = t->vp.w; L.th->vp_h = t->vp.h;
    L.th->vp_safe_top = t->vp.safe_top; L.th->vp_safe_bot = t->vp.safe_bot;
    L.th->display_scale = t->vp.scale;
    L.nodes = am_tree_nodes(L.tb);
    L.max_nodes = (tree_cap - 64U) / (uint32_t)sizeof(AmTNode);
    L.aux = (LAux *)am_arena_alloc_raw(&app->scratch, sizeof(LAux) * (size_t)L.max_nodes);
    L.mreq_ht = (uint16_t *)am_arena_alloc_raw(&app->scratch, AM_MREQ_HT_CAP * sizeof(uint16_t));
    if (L.aux == NULL || L.mreq_ht == NULL) return AM_ERR_OOM;
    bool store_w3_env = (app->profile == AM_PROFILE_WAVE3_V1) ||
                        (app->profile == AM_PROFILE_UI_V1 &&
                         (t->vp.safe_left != 0 || t->vp.safe_right != 0 || t->vp.keyboard_bot != 0));
    if (store_w3_env) {
        uint32_t eoff = 0;
        int erc = lay_alloc_back(&L, (uint32_t)sizeof(AmWave3EnvBlock), &eoff);
        if (erc != AM_OK) return erc;
        AmWave3EnvBlock *eb = (AmWave3EnvBlock *)(void *)(L.tb + eoff);
        eb->safe_left = t->vp.safe_left; eb->safe_right = t->vp.safe_right;
        eb->keyboard_bot = t->vp.keyboard_bot; eb->reserved = 0U;
        L.th->env_off = eoff;
    }
    L.ob = (t->has_old_tree) ? app->tree_buf[app->tree_active] : NULL;
    lay_refresh_spaces(&L);
    int rc = lay_index_old_lists(&L);
    if (rc != AM_OK || (rc = lay_build_roots(&L, t->view_root)) != AM_OK) return rc;
    uint32_t main_count = L.th->node_count;

    int32_t root_x = 0, root_y = t->vp.safe_top, root_w = t->vp.w;
    int64_t content_h64;
    if (store_w3_env) {
        int64_t x64 = t->vp.w < t->vp.safe_left ? t->vp.w : t->vp.safe_left;
        int64_t y64 = t->vp.h < t->vp.safe_top ? t->vp.h : t->vp.safe_top;
        int64_t bot64 = t->vp.safe_bot > t->vp.keyboard_bot ? t->vp.safe_bot : t->vp.keyboard_bot;
        root_x = (int32_t)x64; root_y = (int32_t)y64;
        root_w = (int32_t)am_clamp_i64((int64_t)t->vp.w - x64 - (int64_t)t->vp.safe_right, 0, AM_Q4_COORD_MAX);
        content_h64 = (int64_t)t->vp.h - y64 - bot64;
    } else {
        content_h64 = (int64_t)t->vp.h - (int64_t)t->vp.safe_top - (int64_t)t->vp.safe_bot;
    }
    int32_t content_h = (int32_t)am_clamp_i64(content_h64, 0, AM_Q4_COORD_MAX);
    AmTPresent *p = (AmTPresent *)(void *)(L.tb + L.th->present_off);
    for (uint32_t i = 0; i <= L.th->present_count; ++i) {
        uint32_t r = i == 0U ? L.th->main_root : p[i - 1U].root;
        if (r == 0U) continue;
        AmTNode *n = &L.nodes[r - 1U];
        n->x = root_x; n->y = root_y; n->w = root_w; n->h = content_h;
        if (i != 0U && app->profile == AM_PROFILE_UI_V1 && p[i - 1U].pres_kind == AM_PRES_SHEET)
            n->h = (int32_t)am_clamp_i64((int64_t)t->vp.h - root_y - AM_SHEET_TOP_MARGIN_Q4, 0, AM_Q4_COORD_MAX);
    }
    uint32_t rows = 0;
    rc = lay_subtrees(&L, 0, (L.th->main_root != 0U) + L.th->present_count);
    if (rc == AM_OK && (rc = lay_lists(&L, main_count, &rows)) == AM_OK) rc = lay_subtrees(&L, main_count, rows);
    if (rc == AM_STATUS_MEASURE_PENDING) {
        uint32_t count = app->mreq_count;
        if (count == 0U) return AM_ERR_OOM;
        if (t->measure_misses + count > AM_MAX_MEASURE_FRAME) return AM_ERR_MEASURE_LIMIT;
        t->measure_misses += count;
        t->measure_round = L.round;
        am_ammq_write_header(app->mmq_buf, L.round, t->token, t->measure_env_gen, count);
        app->mmq_len = L.mmq_pos;
        return AM_STATUS_MEASURE_PENDING;
    }
    if (rc != AM_OK) return rc;
    uint32_t frame_peak = (uint32_t)app->frame.used;
    if (frame_peak > app->stats.frame_arena_peak) app->stats.frame_arena_peak = frame_peak;
    app->stats.tree_bytes_copied = am_tree_bytes(L.th);
    return AM_OK;
}
