/*
 * ext/touch/core/am_reconcile.c -- Keyed reconciler and canonical AMBP v1
 * emitter for AlienTouch (TOUCH 3.1, 4.2, 4.3).
 *
 * Matches the staged flat tree (tree_snapshot[1 - tree_active]) against the
 * committed one by (kind, key[, field_id | list_id]) under matched parents,
 * plans moves with a deterministic LIS + right-to-left neighbor-anchor
 * simulation (O(m log m) through a Fenwick tree over static slots), and emits
 * the 7-step canonical order. Always-resettable pre-check: reset_ops /
 * reset_bytes are counted before staging (AM_ERR_FRAME_LIMIT); oversized
 * incremental diffs promote automatically to FULL_RESET. Recovery clones the
 * committed snapshot, renumbers IDs 1..N in pre-order and emits FULL_RESET
 * with zero layout / app code.
 */
#include "am_runtime.h"

/* ========================================================================= */
/* LIS move planner                                                          */
/* ========================================================================= */

#define LIS_NONE 0xFFFFFFFFU

static void fen_add(uint32_t *fen, uint32_t size, uint32_t pos, int32_t delta) {
    for (uint32_t i = pos + 1U; i <= size; i += i & (0U - i)) {
        fen[i] = (uint32_t)((int64_t)fen[i] + delta);
    }
}

/* Number of present slots in [0, pos] (pos may be -1 => 0). */
static uint32_t fen_prefix(const uint32_t *fen, int64_t pos) {
    uint32_t s = 0;
    for (int64_t i = pos + 1; i > 0; i -= i & (-i)) s += fen[i];
    return s;
}

uint32_t am_lis_moves(const uint32_t *old_pos, uint32_t m, uint32_t *out_k,
                      uint32_t *out_ti, uint32_t *scratch) {
    if (m <= 1U) return 0;
    if (old_pos == NULL || out_k == NULL || out_ti == NULL || scratch == NULL ||
        m > (UINT32_MAX - 8U) / 10U) {
        return 0;
    }
    bool strictly_inc = true;
    for (uint32_t k = 1U; k < m; ++k) {
        if (old_pos[k] <= old_pos[k - 1U]) {
            strictly_inc = false;
            break;
        }
    }
    if (strictly_inc) return 0;
    uint32_t *tails = scratch;
    uint32_t *prev = tails + m;
    uint32_t *in_lis = prev + m;
    uint32_t *lval = in_lis + m;
    uint32_t *cnt = lval + m;          /* m + 1 */
    uint32_t *base = cnt + m + 1U;     /* m + 1 */
    uint32_t *slot_a = base + m + 1U;  /* m */
    uint32_t *slot_b = slot_a + m;     /* m */
    uint32_t *fen = slot_b + m;        /* 2m + 1 */
    /* Validate old_pos[0..m-1] is a permutation of [0..m-1] before indexing cnt[]/slot_a[]. */
    for (uint32_t k = 0; k < m; ++k) in_lis[k] = 0;
    for (uint32_t k = 0; k < m; ++k) {
        uint32_t x = old_pos[k];
        if (x >= m || in_lis[x] != 0U) return 0;
        in_lis[x] = 1U;
    }
    uint32_t len = 0;
    for (uint32_t k = 0; k < m; ++k) {
        uint32_t x = old_pos[k];
        uint32_t lo = 0, hi = len;
        while (lo < hi) {
            uint32_t mid = lo + (hi - lo) / 2U;
            if (old_pos[tails[mid]] < x) lo = mid + 1U;
            else hi = mid;
        }
        prev[k] = lo > 0U ? tails[lo - 1U] : LIS_NONE;
        tails[lo] = k;
        if (lo == len) len += 1U;
    }
    for (uint32_t k = 0; k < m; ++k) in_lis[k] = 0;
    for (uint32_t k = tails[len - 1U]; k != LIS_NONE; k = prev[k]) in_lis[k] = 1;
    for (uint32_t p = 0; p <= m; ++p) cnt[p] = 0;
    uint32_t cur = m;
    for (uint32_t k = m; k > 0; --k) {
        uint32_t i = k - 1U;
        if (in_lis[i]) {
            cur = old_pos[i];
        } else {
            lval[i] = cur;
            cnt[cur] += 1U;
        }
    }
    uint32_t acc = 0;
    for (uint32_t p = 0; p <= m; ++p) {
        base[p] = acc;
        acc += cnt[p];
        if (p < m) {
            slot_a[p] = acc;
            acc += 1U;
        }
    }
    uint32_t size = acc;
    for (uint32_t p = 0; p <= m; ++p) cnt[p] = 0;
    for (uint32_t k = 0; k < m; ++k) {
        if (!in_lis[k]) {
            uint32_t p = lval[k];
            slot_b[k] = base[p] + cnt[p];
            cnt[p] += 1U;
        }
    }
    for (uint32_t i = 0; i <= size; ++i) fen[i] = 0;
    for (uint32_t p = 0; p < m; ++p) fen_add(fen, size, slot_a[p], 1);
    uint32_t anchor = size;
    uint32_t moves = 0;
    for (uint32_t k = m; k > 0; --k) {
        uint32_t i = k - 1U;
        if (in_lis[i]) {
            anchor = slot_a[old_pos[i]];
            continue;
        }
        fen_add(fen, size, slot_a[old_pos[i]], -1);
        out_k[moves] = i;
        out_ti[moves] = fen_prefix(fen, (int64_t)anchor - 1);
        moves += 1U;
        fen_add(fen, size, slot_b[i], 1);
        anchor = slot_b[i];
    }
    return moves;
}

/* ========================================================================= */
/* Reconciler state                                                          */
/* ========================================================================= */

typedef struct {
    AmApp     *app;
    uint8_t   *ob, *nb;
    AmTreeHdr *oh, *nh;
    AmTNode   *on, *nn;
    uint32_t  *old_to_new;   /* old idx -> new idx + 1 */
    uint32_t  *order;        /* new node indices sorted by node_id */
    uint32_t  *list_ht;      /* old list_id index */
    uint32_t   list_cap;
    AmExecCtx *ctx;
    /* Flat pre-order traversal of nn[], populated by v_assign / v_renumber.
     * Lets rec_emit's step 1 (v_create), step 4 (v_children) and step 5
     * (rec_sort_ids memcpy) walk the new tree as a dense array (one cache-
     * line load per node) instead of re-driving rec_preorder every time. */
    uint32_t  *pre_order;
    uint32_t   matched_count;   /* # of new nodes that matched an old node */
    uint32_t   total_lazy;      /* # of AM_VIEW_LAZY_LIST nodes in nn[] */
    uint32_t   total_scroll;    /* # of AM_VIEW_SCROLL_VIEW nodes in nn[] */
} Rec;

static uint64_t ident_hash(const AmTNode *n) {
    uint64_t h = (uint64_t)n->kind * 0x9E3779B97F4A7C15ULL;
    h ^= am_i64_to_u64(n->key) + 0x632BE59BD9B4E019ULL + (h << 6) + (h >> 2);
    uint32_t extra = n->kind == AM_VIEW_TEXT_FIELD ? n->field_id :
                     (n->kind == AM_VIEW_LAZY_LIST ? n->list_id : 0U);
    h ^= (uint64_t)extra * 0xC2B2AE3D27D4EB4FULL;
    h ^= h >> 29;
    return h;
}

static bool ident_eq(const AmTNode *a, const AmTNode *b) {
    if (a->kind != b->kind || a->key != b->key) return false;
    if (a->kind == AM_VIEW_TEXT_FIELD && a->field_id != b->field_id) return false;
    if (a->kind == AM_VIEW_LAZY_LIST && a->list_id != b->list_id) return false;
    return true;
}

static bool native_kind_eq(const uint8_t *tb_a, const AmTNode *a,
                           const uint8_t *tb_b, const AmTNode *b) {
    if (a->kind != AM_VIEW_NATIVE) return true;
    const AmTProp *pa = am_tree_find_prop((uint8_t *)tb_a, a, AM_PROP_NATIVE_KIND);
    const AmTProp *pb = am_tree_find_prop((uint8_t *)tb_b, b, AM_PROP_NATIVE_KIND);
    if (pa == NULL || pb == NULL) return pa == pb;
    if (pa->str_len != pb->str_len) return false;
    if (pa->str_len == 0U) return true;
    return am_memcmp(tb_a + pa->str_off, tb_b + pb->str_off, pa->str_len) == 0;
}

static bool match_ident_eq(const uint8_t *tb_a, const AmTNode *a,
                           const uint8_t *tb_b, const AmTNode *b) {
    return ident_eq(a, b) && native_kind_eq(tb_a, a, tb_b, b);
}

static uint32_t ht_cap_for(uint32_t n) {
    uint32_t cap = 8;
    while (cap < n * 2U) cap <<= 1;
    return cap;
}

/* Checks sibling identity uniqueness under every parent + global field/list ids.
 * Small parents (<= 8 children) run an O(n^2) linear scan over identity to
 * avoid allocating and zeroing a hash table; the global scan also skips the
 * HT alloc entirely when the tree has no TEXT_FIELD or LAZY_LIST nodes. */
static int rec_check_dups(Rec *R) {
    AmArena *s = &R->app->scratch;
    uint32_t N = R->nh->node_count;
    if (am_ctx_charge_work(R->ctx, (int64_t)N) != AM_OK) return AM_ERR_FUEL;
    uint32_t ided = 0;
    for (uint32_t p = 0; p < N; ++p) {
        AmTNode *P = &R->nn[p];
        if (P->kind == AM_VIEW_TEXT_FIELD || P->kind == AM_VIEW_LAZY_LIST) ided += 1U;
        if (P->child_count < 2U) continue;
        uint32_t cn = P->child_count;
        uint32_t fc = P->first_child;
        if (cn <= 8U) {
            for (uint32_t i = 1U; i < cn; ++i) {
                for (uint32_t j = 0; j < i; ++j) {
                    if (ident_eq(&R->nn[fc + j], &R->nn[fc + i])) return AM_ERR_DUP_KEY;
                }
            }
            continue;
        }
        size_t mark = s->used;
        uint32_t cap = ht_cap_for(cn);
        uint32_t mask = cap - 1U;
        uint32_t *ht = (uint32_t *)am_arena_alloc_raw(s, 4U * (size_t)cap);
        if (ht == NULL) return AM_ERR_OOM;
        am_memset(ht, 0, 4U * (size_t)cap);
        for (uint32_t i = 0; i < cn; ++i) {
            uint32_t c = fc + i;
            uint32_t slot = (uint32_t)(ident_hash(&R->nn[c]) & mask);
            while (ht[slot] != 0U) {
                if (ident_eq(&R->nn[ht[slot] - 1U], &R->nn[c])) return AM_ERR_DUP_KEY;
                slot = (slot + 1U) & mask;
            }
            ht[slot] = c + 1U;
        }
        s->used = mark;
    }
    if (ided == 0U) return AM_OK;
    /* global TEXT_FIELD field_id / LAZY_LIST list_id uniqueness */
    size_t mark = s->used;
    uint32_t cap = ht_cap_for(ided + 1U);
    uint32_t mask = cap - 1U;
    uint32_t *ht = (uint32_t *)am_arena_alloc_raw(s, 4U * (size_t)cap);
    if (ht == NULL) return AM_ERR_OOM;
    am_memset(ht, 0, 4U * (size_t)cap);
    for (uint32_t i = 0; i < N; ++i) {
        const AmTNode *n = &R->nn[i];
        uint32_t id;
        if (n->kind == AM_VIEW_TEXT_FIELD) id = n->field_id;
        else if (n->kind == AM_VIEW_LAZY_LIST) id = n->list_id;
        else continue;
        uint32_t slot = (uint32_t)(((uint64_t)id * 0x9E3779B97F4A7C15ULL + n->kind) >> 7) & mask;
        while (ht[slot] != 0U) {
            const AmTNode *o = &R->nn[ht[slot] - 1U];
            if (o->kind == n->kind &&
                (n->kind == AM_VIEW_TEXT_FIELD ? o->field_id == id : o->list_id == id)) {
                return AM_ERR_DUP_KEY;
            }
            slot = (slot + 1U) & mask;
        }
        ht[slot] = i + 1U;
    }
    s->used = mark;
    return AM_OK;
}

static int rec_match_children(Rec *R, uint32_t oi, uint32_t ni, uint32_t depth);

static int rec_match_pair(Rec *R, uint32_t oi, uint32_t ni, uint32_t depth) {
    R->nn[ni].match = oi + 1U;
    R->old_to_new[oi] = ni + 1U;
    return rec_match_children(R, oi, ni, depth + 1U);
}

static int rec_match_children(Rec *R, uint32_t oi, uint32_t ni, uint32_t depth) {
    const AmTNode *O = &R->on[oi];
    const AmTNode *N = &R->nn[ni];
    if (O->child_count == 0U || N->child_count == 0U) return AM_OK;
    if (depth > AM_MAX_TREE_DEPTH + 2U) return AM_ERR_INVALID;
    if (am_ctx_charge_work(R->ctx, (int64_t)O->child_count + N->child_count) != AM_OK) return AM_ERR_FUEL;
    uint32_t ofirst = O->first_child, ocount = O->child_count;
    uint32_t nfirst = N->first_child, ncount = N->child_count;
    /* Small-parent fast path: avoids the two scratch allocs and the hash-table
     * memset. Fires on container nodes with <= 6 children, which covers the
     * vast majority of real layouts (counter, chat threads, nav screens). */
    if (ocount <= 6U && ncount <= 6U) {
        uint32_t pairs[12];
        uint32_t np = 0;
        for (uint32_t i = 0; i < ncount; ++i) {
            uint32_t c = nfirst + i;
            if (i < ocount) {
                uint32_t oc = ofirst + i;
                if (R->old_to_new[oc] == 0U && match_ident_eq(R->ob, &R->on[oc], R->nb, &R->nn[c])) {
                    R->old_to_new[oc] = c + 1U;
                    R->nn[c].match = oc + 1U;
                    pairs[2U * np] = oc;
                    pairs[2U * np + 1U] = c;
                    np += 1U;
                    continue;
                }
            }
            for (uint32_t j = 0; j < ocount; ++j) {
                uint32_t oc = ofirst + j;
                if (R->old_to_new[oc] != 0U) continue;
                if (!match_ident_eq(R->ob, &R->on[oc], R->nb, &R->nn[c])) continue;
                R->old_to_new[oc] = c + 1U;
                R->nn[c].match = oc + 1U;
                pairs[2U * np] = oc;
                pairs[2U * np + 1U] = c;
                np += 1U;
                break;
            }
        }
        for (uint32_t k = 0; k < np; ++k) {
            int rc = rec_match_children(R, pairs[2U * k], pairs[2U * k + 1U], depth + 1U);
            if (rc != AM_OK) return rc;
        }
        return AM_OK;
    }
    /* Positional O(N) fast path for large containers (> 6 children): avoids hash-table
     * scratch allocation & memset when every child matches at the same index. */
    if (ocount == ncount) {
        bool all_pos = true;
        for (uint32_t i = 0; i < ncount; ++i) {
            if (!match_ident_eq(R->ob, &R->on[ofirst + i], R->nb, &R->nn[nfirst + i])) {
                all_pos = false;
                break;
            }
        }
        if (all_pos) {
            for (uint32_t i = 0; i < ncount; ++i) {
                R->old_to_new[ofirst + i] = nfirst + i + 1U;
                R->nn[nfirst + i].match = ofirst + i + 1U;
            }
            for (uint32_t i = 0; i < ncount; ++i) {
                int rc = rec_match_children(R, ofirst + i, nfirst + i, depth + 1U);
                if (rc != AM_OK) return rc;
            }
            return AM_OK;
        }
    }
    AmArena *s = &R->app->scratch;
    size_t mark = s->used;
    uint32_t cap = ht_cap_for(ocount);
    uint32_t mask = cap - 1U;
    uint32_t *ht = (uint32_t *)am_arena_alloc_raw(s, 4U * (size_t)cap);
    if (ht == NULL) return AM_ERR_OOM;
    am_memset(ht, 0, 4U * (size_t)cap);
    for (uint32_t i = 0; i < ocount; ++i) {
        uint32_t c = ofirst + i;
        uint32_t slot = (uint32_t)(ident_hash(&R->on[c]) & mask);
        while (ht[slot] != 0U) slot = (slot + 1U) & mask;
        ht[slot] = c + 1U;
    }
    /* first collect matches (hash lives in scratch), then recurse */
    uint32_t *pairs = (uint32_t *)am_arena_alloc_raw(s, 8U * (size_t)ncount);
    if (pairs == NULL) return AM_ERR_OOM;
    uint32_t np = 0;
    for (uint32_t i = 0; i < ncount; ++i) {
        uint32_t c = nfirst + i;
        uint32_t slot = (uint32_t)(ident_hash(&R->nn[c]) & mask);
        while (ht[slot] != 0U) {
            uint32_t oc = ht[slot] - 1U;
            if (R->old_to_new[oc] == 0U && match_ident_eq(R->ob, &R->on[oc], R->nb, &R->nn[c])) {
                R->old_to_new[oc] = c + 1U;
                R->nn[c].match = oc + 1U;
                pairs[2U * np] = oc;
                pairs[2U * np + 1U] = c;
                np += 1U;
                break;
            }
            slot = (slot + 1U) & mask;
        }
    }
    for (uint32_t k = 0; k < np; ++k) {
        int rc = rec_match_children(R, pairs[2U * k], pairs[2U * k + 1U], depth + 1U);
        if (rc != AM_OK) return rc;
    }
    s->used = mark;
    return AM_OK;
}

static int rec_match(Rec *R) {
    uint32_t N = R->nh->node_count;
    /* `match` lives mid-struct inside each 144-byte AmTNode, so a scatter
     * store is the right shape. The compiler vectorizes the scalar loop. */
    for (uint32_t i = 0; i < N; ++i) R->nn[i].match = 0;
    if (R->ob == NULL) return AM_OK;
    /* old_to_new[] is contiguous: one memset beats N scalar stores. */
    am_memset(R->old_to_new, 0, 4U * (size_t)R->oh->node_count);
    int rc;
    if (R->nh->main_root != 0U && R->oh->main_root != 0U) {
        uint32_t oi = R->oh->main_root - 1U, ni = R->nh->main_root - 1U;
        if (match_ident_eq(R->ob, &R->on[oi], R->nb, &R->nn[ni])) {
            if ((rc = rec_match_pair(R, oi, ni, 1)) != AM_OK) return rc;
        }
    }
    const AmTPresent *op = (const AmTPresent *)(const void *)(R->ob + R->oh->present_off);
    const AmTPresent *np = (const AmTPresent *)(const void *)(R->nb + R->nh->present_off);
    for (uint32_t i = 0; i < R->nh->present_count; ++i) {
        for (uint32_t j = 0; j < R->oh->present_count; ++j) {
            if (op[j].screen_id != np[i].screen_id) continue;
            uint32_t oi = op[j].root - 1U, ni = np[i].root - 1U;
            if (R->old_to_new[oi] == 0U && match_ident_eq(R->ob, &R->on[oi], R->nb, &R->nn[ni])) {
                if ((rc = rec_match_pair(R, oi, ni, 1)) != AM_OK) return rc;
            }
            break;
        }
    }
    return AM_OK;
}

static int rec_index_old_lists(Rec *R) {
    R->list_cap = 0;
    if (R->ob == NULL) return AM_OK;
    uint32_t lists = 0;
    for (uint32_t i = 0; i < R->oh->node_count; ++i) {
        if (R->on[i].kind == AM_VIEW_LAZY_LIST) lists += 1U;
    }
    if (lists == 0U) return AM_OK;
    uint32_t cap = ht_cap_for(lists);
    R->list_ht = (uint32_t *)am_arena_alloc_raw(&R->app->scratch, 4U * (size_t)cap);
    if (R->list_ht == NULL) return AM_ERR_OOM;
    am_memset(R->list_ht, 0, 4U * (size_t)cap);
    R->list_cap = cap;
    for (uint32_t i = 0; i < R->oh->node_count; ++i) {
        if (R->on[i].kind != AM_VIEW_LAZY_LIST) continue;
        uint32_t s = (R->on[i].list_id * 2654435761U) & (cap - 1U);
        while (R->list_ht[s] != 0U) s = (s + 1U) & (cap - 1U);
        R->list_ht[s] = i + 1U;
    }
    return AM_OK;
}

static const AmTNode *rec_old_list(const Rec *R, uint32_t list_id) {
    if (R->list_cap == 0U) return NULL;
    uint32_t s = (list_id * 2654435761U) & (R->list_cap - 1U);
    for (uint32_t p = 0; p < R->list_cap; ++p) {
        uint32_t v = R->list_ht[(s + p) & (R->list_cap - 1U)];
        if (v == 0U) return NULL;
        if (R->on[v - 1U].list_id == list_id) return &R->on[v - 1U];
    }
    return NULL;
}

/* ========================================================================= */
/* Pre-order traversal helper                                                */
/* ========================================================================= */

typedef int (*RecVisit)(Rec *R, uint32_t idx, void *arg);

static int rec_preorder_from(Rec *R, AmTNode *nodes, uint32_t idx, RecVisit fn, void *arg,
                             uint32_t depth) {
    if (depth > AM_MAX_TREE_DEPTH + 2U) return AM_ERR_INVALID;
    int rc = fn(R, idx, arg);
    if (rc != AM_OK) return rc;
    uint32_t first = nodes[idx].first_child, cnt = nodes[idx].child_count;
    for (uint32_t i = 0; i < cnt; ++i) {
        rc = rec_preorder_from(R, nodes, first + i, fn, arg, depth + 1U);
        if (rc != AM_OK) return rc;
    }
    return AM_OK;
}

static int rec_preorder(Rec *R, uint8_t *tb, RecVisit fn, void *arg) {
    AmTreeHdr *h = am_tree_hdr(tb);
    AmTNode *nodes = am_tree_nodes(tb);
    int rc;
    if (h->main_root != 0U) {
        if ((rc = rec_preorder_from(R, nodes, h->main_root - 1U, fn, arg, 1)) != AM_OK) return rc;
    }
    const AmTPresent *p = (const AmTPresent *)(const void *)(tb + h->present_off);
    for (uint32_t i = 0; i < h->present_count; ++i) {
        if ((rc = rec_preorder_from(R, nodes, p[i].root - 1U, fn, arg, 1)) != AM_OK) return rc;
    }
    return AM_OK;
}

static int rec_postorder_from(Rec *R, AmTNode *nodes, uint32_t idx, RecVisit fn, void *arg,
                              uint32_t depth) {
    if (depth > AM_MAX_TREE_DEPTH + 2U) return AM_ERR_INVALID;
    uint32_t first = nodes[idx].first_child, cnt = nodes[idx].child_count;
    for (uint32_t i = 0; i < cnt; ++i) {
        int rc = rec_postorder_from(R, nodes, first + i, fn, arg, depth + 1U);
        if (rc != AM_OK) return rc;
    }
    return fn(R, idx, arg);
}

static int rec_postorder(Rec *R, uint8_t *tb, RecVisit fn, void *arg) {
    AmTreeHdr *h = am_tree_hdr(tb);
    AmTNode *nodes = am_tree_nodes(tb);
    int rc;
    if (h->main_root != 0U) {
        if ((rc = rec_postorder_from(R, nodes, h->main_root - 1U, fn, arg, 1)) != AM_OK) return rc;
    }
    const AmTPresent *p = (const AmTPresent *)(const void *)(tb + h->present_off);
    for (uint32_t i = 0; i < h->present_count; ++i) {
        if ((rc = rec_postorder_from(R, nodes, p[i].root - 1U, fn, arg, 1)) != AM_OK) return rc;
    }
    return AM_OK;
}

/* ========================================================================= */
/* Finalize (node IDs, TEXT_FIELD revs, scroll generations, jumps)           */
/* ========================================================================= */

typedef struct {
    bool      full;
    uint32_t  next_id;
    uint32_t  count;
    uint32_t  matched_count;
    uint32_t  total_lazy;
    uint32_t  total_scroll;
    uint32_t *pre_order;    /* [0..count-1] filled with the visited idx */
} AssignArg;

static int v_assign(Rec *R, uint32_t idx, void *arg) {
    AssignArg *a = (AssignArg *)arg;
    AmTNode *n = &R->nn[idx];
    if (a->pre_order != NULL) {
        if (a->count >= R->nh->node_count) return AM_ERR_INVALID;
        a->pre_order[a->count] = idx;
    }
    a->count += 1U;
    if (!a->full && n->match != 0U) {
        n->node_id = R->on[n->match - 1U].node_id;
        a->matched_count += 1U;
    } else {
        /* Stop before uint32 wrap can hide exhaustion from the reset check. */
        if (a->next_id >= AM_ROLLOVER_LIMIT) return AM_ERR_EPOCH_EXHAUSTED;
        n->node_id = a->next_id++;
    }
    if (n->kind == AM_VIEW_LAZY_LIST) {
        a->total_lazy += 1U;
    } else if (n->kind == AM_VIEW_SCROLL_VIEW) {
        a->total_scroll += 1U;
    }
    return AM_OK;
}

static const AmStagedEdit *rec_edit_for(const AmApp *app, uint32_t field_id, uint32_t old_node_id) {
    const AmStagedEdit *found = NULL;
    for (uint32_t i = 0; i < app->turn.staged_edit_count; ++i) {
        const AmStagedEdit *e = &app->staged_edit[i];
        if (e->field_id == field_id && e->old_node_id == old_node_id) found = e;
    }
    return found;
}

static bool tprop_str_eq(const uint8_t *ab, const AmTProp *a, const uint8_t *b, uint32_t bl) {
    if (a == NULL) return bl == 0U;
    if (a->str_len != bl) return false;
    return a->str_len == 0U || am_memcmp(ab + a->str_off, b, bl) == 0;
}

static int rec_finalize(Rec *R, bool full, bool *need_reset) {
    AmApp *app = R->app;
    *need_reset = false;
    uint32_t N = R->nh->node_count;
    uint32_t old_n = (R->ob != NULL) ? R->oh->node_count : 0U;
    size_t po_bytes = 4U * ((size_t)N + 1U);
    /* Reserve worst-case v_children + am_lis_moves scratch:
     *   rank: 4*(O->child_count+1) <= 4*(old_n+1)
     *   opos/tk/out_k/out_ti: 16*cn <= 16*N
     *   scr: 4*AM_LIS_SCRATCH(cn) = 40*cn + 32 <= 40*N + 32
     * plus alignment slack across 6 allocations (also covers rec_sort_ids
     * tmp <= 4*(N+1)+8). Full resets skip both LIS and radix sort, so keeping
     * pre_order live can never cause an OOM that would have succeeded without it. */
    size_t lis_reserve = full ? 0U : (56U * (size_t)N + 4U * (size_t)old_n + 136U);
    size_t po_avail = R->app->scratch.cap - R->app->scratch.used;
    R->pre_order = (po_bytes <= po_avail && lis_reserve <= po_avail - po_bytes)
        ? (uint32_t *)am_arena_alloc_raw(&R->app->scratch, po_bytes)
        : NULL;
    AssignArg a;
    a.full = full;
    a.next_id = full ? 1U : (R->ob != NULL ? R->oh->next_node_id : 1U);
    if (a.next_id == 0U) a.next_id = 1U;
    a.count = 0;
    a.matched_count = 0;
    a.total_lazy = 0;
    a.total_scroll = 0;
    a.pre_order = R->pre_order;
    int rc = rec_preorder(R, R->nb, v_assign, &a);
    if (rc != AM_OK) return rc;
    if (a.count != N) return AM_ERR_INVALID;
    R->nh->next_node_id = a.next_id;
    if (a.next_id >= AM_ROLLOVER_LIMIT) *need_reset = true;
    R->matched_count = a.matched_count;
    R->total_lazy = a.total_lazy;
    R->total_scroll = a.total_scroll;
    for (uint32_t i = 0; i < N; ++i) {
        AmTNode *n = &R->nn[i];
        const AmTNode *o = (n->match != 0U) ? &R->on[n->match - 1U] : NULL;
        if (n->kind == AM_VIEW_TEXT_FIELD) {
            n->flags &= (uint8_t)~AM_TN_EMIT_TEXT;
            AmTProp *tp = am_tree_find_prop(R->nb, n, AM_PROP_TEXT);
            AmTProp *rp = am_tree_find_prop(R->nb, n, AM_PROP_TEXT_REV);
            if (full || o == NULL) {
                n->text_rev = 1U;
                n->last_host_rev = 0U;
                n->flags |= AM_TN_EMIT_TEXT;
                if (!full && o == NULL) {
                    /* fresh mount: last_host_rev = 0, next_core_rev = 1 */
                }
            } else {
                uint32_t slh = o->last_host_rev;
                const AmStagedEdit *e = rec_edit_for(app, n->field_id, o->node_id);
                const uint8_t *host_text = NULL;
                uint32_t host_len = 0;
                AmTProp *otp = am_tree_find_prop(R->ob, o, AM_PROP_TEXT);
                if (e != NULL) {
                    slh = e->rev;
                    (void)am_val_get_str(R->ctx, e->text, &host_text, &host_len);
                } else if (otp != NULL && otp->str_len != 0U) {
                    host_text = R->ob + otp->str_off;
                    host_len = otp->str_len;
                }
                n->last_host_rev = slh;
                if (!tprop_str_eq(R->nb, tp, host_text, host_len)) {
                    uint32_t base = slh > o->text_rev ? slh : o->text_rev;
                    uint32_t rev = (base + 1U) | 1U;
                    if (rev >= AM_ROLLOVER_LIMIT || base >= AM_ROLLOVER_LIMIT) {
                        *need_reset = true;
                        rev = 1U;
                    }
                    n->text_rev = rev;
                    n->flags |= AM_TN_EMIT_TEXT;
                } else {
                    n->text_rev = o->text_rev;
                }
            }
            if (rp != NULL) rp->i32 = am_u32_to_i32(n->text_rev);
        } else if (n->kind == AM_VIEW_LAZY_LIST) {
            const AmTNode *ol = rec_old_list(R, n->list_id);
            bool remount = (ol != NULL) && (o == NULL);
            bool bumped = ((n->flags & AM_TN_GEN_BUMP) != 0U) || remount;
            uint32_t sample = ol != NULL ? ol->last_sample_seq : 0U;
            for (uint32_t k = 0; k < app->turn.staged_scroll_count; ++k) {
                if (app->staged_scroll[k].list_id == n->list_id) sample = app->staged_scroll[k].sample_seq;
            }
            if (full) {
                n->scroll_gen = 0;
                n->last_sample_seq = 0;
            } else {
                uint32_t g = ol != NULL ? ol->scroll_gen : 0U;
                if (bumped) g += 1U;
                if (g >= AM_ROLLOVER_LIMIT) *need_reset = true;
                n->scroll_gen = g;
                n->last_sample_seq = bumped ? 0U : sample;
            }
        } else if (n->kind == AM_VIEW_SCROLL_VIEW) {
            int64_t eff = o != NULL ? o->eff_scroll : 0;
            uint32_t js = o != NULL ? o->jump_seq : 0U;
            if (o != NULL) {
                for (uint32_t k = 0; k < app->turn.staged_sv_count; ++k) {
                    if (app->staged_sv[k].old_node_id == o->node_id) eff = app->staged_sv[k].scroll_y;
                }
            }
            int64_t mx = n->content_h - n->h;
            if (mx < 0) mx = 0;
            n->flags &= (uint8_t)~AM_TN_NEW_JUMP;
            if (n->req_jump_seq > js) {
                eff = am_clamp_i64(n->req_jump_target, 0, mx);
                js = n->req_jump_seq;
                n->flags |= AM_TN_NEW_JUMP;
            } else {
                eff = am_clamp_i64(eff, 0, mx);
            }
            n->eff_scroll = eff;
            n->jump_seq = js;
            n->max_scroll = mx;
        }
    }
    return AM_OK;
}

/* ========================================================================= */
/* Emission                                                                  */
/* ========================================================================= */

typedef struct {
    AmPw *w;
    bool  full;
} EmitArg;

/* (v_create was inlined into rec_emit()'s flat pre_order loop; keeping the
 *  single-call CREATE emission in one place lets the compiler keep ea in
 *  registers and drops a RecVisit indirect call per node.) */

static int v_remove(Rec *R, uint32_t idx, void *arg) {
    EmitArg *e = (EmitArg *)arg;
    const AmTNode *o = &R->on[idx];
    if (R->old_to_new[idx] == 0U && o->parent != 0U) {
        am_pw_remove_child(e->w, R->on[o->parent - 1U].node_id, o->node_id);
    }
    return AM_OK;
}

static int v_destroy(Rec *R, uint32_t idx, void *arg) {
    EmitArg *e = (EmitArg *)arg;
    if (R->old_to_new[idx] == 0U) am_pw_destroy(e->w, R->on[idx].node_id);
    return AM_OK;
}

static int v_children(Rec *R, uint32_t idx, void *arg) {
    EmitArg *e = (EmitArg *)arg;
    const AmTNode *P = &R->nn[idx];
    uint32_t cn = P->child_count;
    if (cn == 0U) return AM_OK;
    if (am_ctx_charge_work(R->ctx, (int64_t)cn) != AM_OK) return AM_ERR_FUEL;
    if (!e->full && P->match != 0U) {
        const AmTNode *O = &R->on[P->match - 1U];
        /* Pre-scan matched children: skips LIS scratch allocation entirely when
         * fewer than 2 survive OR surviving match indices are already strictly
         * increasing (rank[] is strictly monotone on surviving old indices, so
         * 0 MOVE_CHILD ops are needed). */
        uint32_t matched = 0;
        uint32_t prev_match = 0;
        bool in_order = true;
        for (uint32_t i = 0; i < cn; ++i) {
            uint32_t mi = R->nn[P->first_child + i].match;
            if (mi != 0U) {
                matched += 1U;
                if (mi <= prev_match) in_order = false;
                prev_match = mi;
            }
        }
        if (matched >= 2U && !in_order) {
            AmArena *s = &R->app->scratch;
            size_t mark = s->used;
            uint32_t *rank = (uint32_t *)am_arena_alloc_raw(s, 4U * (size_t)(O->child_count + 1U));
            uint32_t *opos = (uint32_t *)am_arena_alloc_raw(s, 4U * (size_t)cn);
            uint32_t *tk = (uint32_t *)am_arena_alloc_raw(s, 4U * (size_t)cn);
            uint32_t *out_k = (uint32_t *)am_arena_alloc_raw(s, 4U * (size_t)cn);
            uint32_t *out_ti = (uint32_t *)am_arena_alloc_raw(s, 4U * (size_t)cn);
            uint32_t *scr = (uint32_t *)am_arena_alloc_raw(s, 4U * (size_t)AM_LIS_SCRATCH(cn));
            if (rank == NULL || opos == NULL || tk == NULL || out_k == NULL || out_ti == NULL || scr == NULL) {
                return AM_ERR_OOM;
            }
            uint32_t r = 0;
            for (uint32_t i = 0; i < O->child_count; ++i) {
                rank[i] = (R->old_to_new[O->first_child + i] != 0U) ? r++ : LIS_NONE;
            }
            uint32_t m = 0;
            for (uint32_t i = 0; i < cn; ++i) {
                const AmTNode *c = &R->nn[P->first_child + i];
                if (c->match == 0U) continue;
                opos[m] = rank[c->match - 1U - O->first_child];
                tk[m] = P->first_child + i;
                m += 1U;
            }
            uint32_t mv = am_lis_moves(opos, m, out_k, out_ti, scr);
            for (uint32_t i = 0; i < mv; ++i) {
                am_pw_move_child(e->w, P->node_id, R->nn[tk[out_k[i]]].node_id, out_ti[i]);
            }
            s->used = mark;
        }
        if (matched == cn) return AM_OK;
    }
    for (uint32_t i = 0; i < cn; ++i) {
        const AmTNode *c = &R->nn[P->first_child + i];
        if (e->full || c->match == 0U) am_pw_insert_child(e->w, P->node_id, c->node_id, i);
    }
    return AM_OK;
}

static bool tprop_eq(const uint8_t *ab, const AmTProp *a, const uint8_t *bb, const AmTProp *b) {
    if (a->is_str != b->is_str) return false;
    if (!a->is_str) return a->i32 == b->i32;
    if (a->str_len != b->str_len) return false;
    return a->str_len == 0U || am_memcmp(ab + a->str_off, bb + b->str_off, a->str_len) == 0;
}

static void emit_set(AmPw *w, const uint8_t *tb, uint32_t id, const AmTProp *p) {
    if (p->is_str) {
        am_pw_set_str(w, id, p->prop_id, p->str_len != 0U ? tb + p->str_off : tb, (uint16_t)p->str_len);
    } else {
        am_pw_set_i32(w, id, p->prop_id, p->i32);
    }
}

static void emit_props(Rec *R, AmPw *w, const AmTNode *n, const AmTNode *o) {
    const AmTProp *np = am_tree_props(R->nb, n);
    const AmTProp *op = o != NULL ? am_tree_props(R->ob, o) : NULL;
    uint32_t nc = n->prop_count, oc = o != NULL ? o->prop_count : 0U;
    uint32_t i = 0, j = 0;
    bool tf = n->kind == AM_VIEW_TEXT_FIELD;
    bool emit_text = (n->flags & AM_TN_EMIT_TEXT) != 0U;
    if (o != NULL && nc == oc && !tf) {
        _Static_assert(offsetof(AmTProp, prop_id) == 0U &&
                       offsetof(AmTProp, is_str) == 2U &&
                       offsetof(AmTProp, _pad) == 3U &&
                       offsetof(AmTProp, i32) == 4U &&
                       sizeof(int32_t) == 4U,
                       "AmTProp first-8B layout must match fast compare");
        for (; i < nc; ++i) {
            const AmTProp *a = &np[i];
            const AmTProp *b = &op[i];
            if (!a->is_str && am_memcmp(a, b, 8U) == 0) continue;
            if (a->prop_id != b->prop_id) { j = i; goto prop_merge; }
            if (!tprop_eq(R->nb, a, R->ob, b)) emit_set(w, R->nb, n->node_id, a);
        }
        j = oc;
    }
prop_merge:
    while (i < nc || j < oc) {
        uint16_t ni = i < nc ? np[i].prop_id : 0xFFFFU;
        uint16_t oj = j < oc ? op[j].prop_id : 0xFFFFU;
        uint16_t id = ni < oj ? ni : oj;
        bool special = tf && (id == AM_PROP_TEXT || id == AM_PROP_TEXT_REV);
        if (ni == oj) {
            if (special) {
                if (emit_text) emit_set(w, R->nb, n->node_id, &np[i]);
            } else if (!tprop_eq(R->nb, &np[i], R->ob, &op[j])) {
                emit_set(w, R->nb, n->node_id, &np[i]);
            }
            i += 1U;
            j += 1U;
        } else if (ni < oj) {
            if (!special || emit_text) emit_set(w, R->nb, n->node_id, &np[i]);
            i += 1U;
        } else {
            if (!special) am_pw_unset(w, n->node_id, oj);
            j += 1U;
        }
    }
    const AmTBind *nb = am_tree_binds(R->nb, n);
    const AmTBind *ob = o != NULL ? am_tree_binds(R->ob, o) : NULL;
    uint32_t nbc = n->bind_count, obc = o != NULL ? o->bind_count : 0U;
    if (o != NULL && nbc == obc && (nbc == 0U || am_memcmp(nb, ob, (size_t)nbc * sizeof(AmTBind)) == 0)) {
        return;
    }
    i = 0;
    j = 0;
    while (i < nbc || j < obc) {
        uint32_t nk = i < nbc ? nb[i].ev_kind : 0x100U;
        uint32_t ok = j < obc ? ob[j].ev_kind : 0x100U;
        if (nk == ok) {
            if (nb[i].handler_id != ob[j].handler_id) am_pw_bind(w, n->node_id, (uint8_t)nk, nb[i].handler_id);
            i += 1U;
            j += 1U;
        } else if (nk < ok) {
            am_pw_bind(w, n->node_id, (uint8_t)nk, nb[i].handler_id);
            i += 1U;
        } else {
            am_pw_bind(w, n->node_id, (uint8_t)ok, 0);
            j += 1U;
        }
    }
}

static bool list_window_changed(const AmTNode *n, const AmTNode *o) {
    return n->list_id != o->list_id || n->total_items != o->total_items ||
           n->first_idx != o->first_idx || n->end_idx != o->end_idx || n->item_h != o->item_h ||
           n->content_h != o->content_h || n->eff_scroll != o->eff_scroll ||
           n->scroll_gen != o->scroll_gen || n->jump_seq != o->jump_seq || n->h != o->h;
}

/* Builds R->order = new nodes sorted ascending by node_id. Full resets emit
 * IDs in pre-order (already sorted, next_id monotonically increasing), so the
 * sort is skipped. For incremental turns we use an insertion sort below the
 * 32-node threshold and a 4-pass 8-bit LSD radix above it; the 4x1KB bucket
 * clears beat the former 2x256KB (65k-bucket) zero on every tree size,
 * especially the tiny counter / detail-screen views where the 512KB memset
 * previously dominated the reconcile step.
 * The initial pre-order seed is cached in R->pre_order by rec_finalize /
 * v_renumber, so we memcpy it instead of re-driving rec_preorder+v_order. */
typedef struct { uint32_t *order; uint32_t count; } OrderArg;
static int v_order_fill(Rec *R, uint32_t idx, void *arg) {
    OrderArg *o = (OrderArg *)arg;
    if (o->count >= R->nh->node_count) return AM_ERR_INVALID;
    o->order[o->count++] = idx;
    return AM_OK;
}

static int rec_sort_ids(Rec *R, bool full) {
    uint32_t N = R->nh->node_count;
    AmArena *s = &R->app->scratch;
    /* Step 5 is the final consumer of R->pre_order (retry-with-full re-runs
     * rec_finalize); sorting it in place avoids a second N-word allocation
     * and preserves exact tight-scratch headroom on full, recovery & diff. */
    if (R->pre_order != NULL) {
        R->order = R->pre_order;
    } else {
        R->order = (uint32_t *)am_arena_alloc_raw(s, 4U * ((size_t)N + 1U));
        if (R->order == NULL) return AM_ERR_OOM;
        OrderArg oa;
        oa.order = R->order;
        oa.count = 0;
        int rc = rec_preorder(R, R->nb, v_order_fill, &oa);
        if (rc != AM_OK) return rc;
        if (oa.count != N) return AM_ERR_INVALID;
    }
    if (full || N < 2U) return AM_OK;
    AmTNode *nn = R->nn;
    bool sorted = true;
    uint32_t prev_id = nn[R->order[0]].node_id;
    uint32_t max_id = prev_id;
    for (uint32_t i = 1U; i < N; ++i) {
        uint32_t id = nn[R->order[i]].node_id;
        if (id < prev_id) sorted = false;
        if (id > max_id) max_id = id;
        prev_id = id;
    }
    if (sorted) return AM_OK;
    /* Insertion sort for small trees: zero scratch bytes and no bucket init. */
    if (N <= 32U) {
        for (uint32_t i = 1U; i < N; ++i) {
            uint32_t x = R->order[i];
            uint32_t xi = nn[x].node_id;
            uint32_t j = i;
            while (j > 0U && nn[R->order[j - 1U]].node_id > xi) {
                R->order[j] = R->order[j - 1U];
                j -= 1U;
            }
            R->order[j] = x;
        }
        return AM_OK;
    }
    size_t mark = s->used;
    uint32_t *tmp = (uint32_t *)am_arena_alloc_raw(s, 4U * ((size_t)N + 1U));
    if (tmp == NULL) return AM_ERR_OOM;
    uint32_t cnt[257];
    uint32_t *src = R->order;
    uint32_t *dst = tmp;
    /* Active-byte LSD radix on 8-bit digits with pointer ping-pong. */
    for (uint32_t pass = 0; pass < 4U; ++pass) {
        uint32_t shift = pass * 8U;
        if (pass > 0U && (max_id >> shift) == 0U) break;
        for (uint32_t i = 0; i < 257U; ++i) cnt[i] = 0;
        for (uint32_t i = 0; i < N; ++i) cnt[((nn[src[i]].node_id >> shift) & 0xFFU) + 1U] += 1U;
        for (uint32_t i = 0; i < 256U; ++i) cnt[i + 1U] += cnt[i];
        for (uint32_t i = 0; i < N; ++i) {
            uint32_t idx = src[i];
            uint32_t b = (nn[idx].node_id >> shift) & 0xFFU;
            dst[cnt[b]++] = idx;
        }
        uint32_t *swap = src;
        src = dst;
        dst = swap;
    }
    if (src != R->order) {
        am_memcpy(R->order, src, (size_t)N * sizeof(uint32_t));
    }
    s->used = mark;
    return AM_OK;
}

static bool present_changed(const Rec *R) {
    if (R->ob == NULL) return true;
    if (R->oh->present_count != R->nh->present_count) return true;
    const AmTPresent *op = (const AmTPresent *)(const void *)(R->ob + R->oh->present_off);
    const AmTPresent *np = (const AmTPresent *)(const void *)(R->nb + R->nh->present_off);
    for (uint32_t i = 0; i < R->nh->present_count; ++i) {
        if (op[i].screen_id != np[i].screen_id || op[i].pres_kind != np[i].pres_kind) return true;
        if (R->on[op[i].root - 1U].node_id != R->nn[np[i].root - 1U].node_id) return true;
        if (op[i].title_len != np[i].title_len) return true;
        if (np[i].title_len != 0U &&
            am_memcmp(R->ob + op[i].title_off, R->nb + np[i].title_off, np[i].title_len) != 0) {
            return true;
        }
    }
    return false;
}

static int v_create_fallback(Rec *R, uint32_t idx, void *arg) {
    EmitArg *e = (EmitArg *)arg;
    const AmTNode *n = &R->nn[idx];
    if (e->full || n->match == 0U) am_pw_create(e->w, n->node_id, n->kind);
    return AM_OK;
}

static int rec_emit(Rec *R, AmPw *w, bool full) {
    EmitArg ea;
    ea.w = w;
    ea.full = full;
    AmArena *s = &R->app->scratch;
    size_t mark = s->used;
    bool has_old = !full && R->ob != NULL;
    uint32_t N = R->nh->node_count;
    const uint32_t *po = R->pre_order;
    int rc;
    /* 1. CREATE (pre-order). O(1) skip when every new node matched an old one;
     * otherwise walk the flat pre-order buffer (falling back to rec_preorder
     * when tight scratch omitted pre_order). */
    if (po != NULL) {
        if (full) {
            for (uint32_t k = 0; k < N; ++k) {
                const AmTNode *n = &R->nn[po[k]];
                am_pw_create(w, n->node_id, n->kind);
            }
        } else if (R->matched_count != N) {
            for (uint32_t k = 0; k < N; ++k) {
                uint32_t idx = po[k];
                const AmTNode *n = &R->nn[idx];
                if (n->match == 0U) am_pw_create(w, n->node_id, n->kind);
            }
        }
    } else if (full || R->matched_count != N) {
        if ((rc = rec_preorder(R, R->nb, v_create_fallback, &ea)) != AM_OK) return rc;
    }
    /* 2. SET_ROOT, PRESENT_STACK */
    uint32_t new_root = R->nh->main_root ? R->nn[R->nh->main_root - 1U].node_id : 0U;
    uint32_t old_root = (has_old && R->oh->main_root) ? R->on[R->oh->main_root - 1U].node_id : 0U;
    if (full ? (new_root != 0U) : (new_root != old_root)) am_pw_set_root(w, new_root);
    if (full || present_changed(R)) {
        const AmTPresent *np = (const AmTPresent *)(const void *)(R->nb + R->nh->present_off);
        am_pw_present_begin(w, (uint8_t)R->nh->present_count, 0);
        for (uint32_t i = 0; i < R->nh->present_count; ++i) {
            am_pw_present_entry(w, np[i].screen_id, R->nn[np[i].root - 1U].node_id, np[i].pres_kind,
                                np[i].title_len ? R->nb + np[i].title_off : R->nb, np[i].title_len);
        }
    }
    /* 3. REMOVE_CHILD then DESTROY (post-order over the committed tree). O(1)
     * skip BOTH passes when every old node matched a new one: v_remove and
     * v_destroy both gate on R->old_to_new[idx] == 0U, so no ops fire. */
    if (has_old && R->matched_count != R->oh->node_count) {
        if ((rc = rec_postorder(R, R->ob, v_remove, &ea)) != AM_OK) return rc;
        if ((rc = rec_postorder(R, R->ob, v_destroy, &ea)) != AM_OK) return rc;
    }
    /* 4. per parent pre-order: MOVE_CHILD (LIS), INSERT_CHILD ascending.
     * Iterate flat pre_order and skip leaves (v_children is a no-op when
     * child_count == 0; a leaf-heavy tree saves one call per leaf). */
    if (po != NULL) {
        for (uint32_t k = 0; k < N; ++k) {
            uint32_t idx = po[k];
            const AmTNode *P = &R->nn[idx];
            uint32_t cn = P->child_count;
            if (cn == 0U) continue;
            /* Fast path: matched parent whose children all matched in strictly increasing order
             * produces 0 MOVE_CHILD and 0 INSERT_CHILD ops (skip v_children call + LIS). */
            if (!full && P->match != 0U) {
                uint32_t prev_m = 0;
                bool ok = true;
                for (uint32_t ci = 0; ci < cn; ++ci) {
                    uint32_t mi = R->nn[P->first_child + ci].match;
                    if (mi <= prev_m) { ok = false; break; }
                    prev_m = mi;
                }
                if (ok) {
                    if (am_ctx_charge_work(R->ctx, (int64_t)cn) != AM_OK) return AM_ERR_FUEL;
                    continue;
                }
            }
            if ((rc = v_children(R, idx, &ea)) != AM_OK) return rc;
        }
    } else {
        if ((rc = rec_preorder(R, R->nb, v_children, &ea)) != AM_OK) return rc;
    }
    /* 5-7. ascending node_id (reuses R->pre_order inside rec_sort_ids). */
    if ((rc = rec_sort_ids(R, full)) != AM_OK) return rc;
    if (am_ctx_charge_work(R->ctx, 3 * (int64_t)N) != AM_OK) return AM_ERR_FUEL;
    for (uint32_t k = 0; k < N; ++k) {
        const AmTNode *n = &R->nn[R->order[k]];
        const AmTNode *o = (!full && n->match != 0U) ? &R->on[n->match - 1U] : NULL;
        if (o == NULL || (n->prop_count | o->prop_count | n->bind_count | o->bind_count) != 0U) {
            emit_props(R, w, n, o);
        }
    }
    for (uint32_t k = 0; k < N; ++k) {
        const AmTNode *n = &R->nn[R->order[k]];
        const AmTNode *o = (!full && n->match != 0U) ? &R->on[n->match - 1U] : NULL;
        if (o == NULL || o->x != n->x || o->y != n->y || o->w != n->w || o->h != n->h) {
            am_pw_frame(w, n->node_id, n->x, n->y, n->w, n->h);
        }
    }
    /* 7. LAZY_LIST / SCROLL_VIEW emissions. Skip the entire O(N) scan when the
     * staged tree contains neither view kind (common for counter / chat UIs). */
    if (R->total_lazy != 0U || R->total_scroll != 0U) {
        for (uint32_t k = 0; k < N; ++k) {
            const AmTNode *n = &R->nn[R->order[k]];
            const AmTNode *o = (!full && n->match != 0U) ? &R->on[n->match - 1U] : NULL;
            if (n->kind == AM_VIEW_LAZY_LIST) {
                if (o == NULL || list_window_changed(n, o)) {
                    am_pw_list_window(w, n->node_id, n->list_id, n->total_items, n->first_idx, n->end_idx,
                                      n->item_h, n->content_h, (int64_t)n->first_idx * n->item_h,
                                      n->eff_scroll, n->scroll_gen, n->jump_seq);
                }
                if (!full && (n->flags & AM_TN_NEW_JUMP) != 0U) {
                    am_pw_scroll_to(w, n->node_id, n->eff_scroll, n->jump_seq);
                }
            } else if (n->kind == AM_VIEW_SCROLL_VIEW) {
                if (full) {
                    am_pw_scroll_restore(w, n->node_id, n->eff_scroll, n->jump_seq);
                } else if ((n->flags & AM_TN_NEW_JUMP) != 0U) {
                    am_pw_scroll_to(w, n->node_id, n->eff_scroll, n->jump_seq);
                }
            }
        }
    }
    s->used = mark;
    return AM_OK;
}

static void rec_setup(Rec *R, AmApp *app, uint8_t *ob, uint8_t *nb) {
    am_memset(R, 0, sizeof(*R));
    R->app = app;
    R->ctx = &app->ctx;
    R->ob = ob;
    R->nb = nb;
    R->nh = am_tree_hdr(nb);
    R->nn = am_tree_nodes(nb);
    if (ob != NULL) {
        R->oh = am_tree_hdr(ob);
        R->on = am_tree_nodes(ob);
    }
}

/* ========================================================================= */
/* Turn entry points                                                         */
/* ========================================================================= */

/* Single-pass O(N) exact FULL_RESET metrics + conservative §3.1 wire bound.
 * Computes the exact op count, exact AMBP wire byte count, and exact work charge
 * that rec_emit(&R, &w, true) would produce, avoiding redundant rec_finalize(true)
 * + 8-pass count-only rec_emit(true) on every incremental frame. */
static void rec_reset_metrics(const Rec *R, size_t *out_ops, size_t *out_bytes,
                              size_t *out_bound, int64_t *out_work) {
    size_t N = R->nh->node_count;
    size_t total_children = 0, total_i32 = 0, total_str = 0, total_str_bytes = 0;
    size_t total_binds = 0, total_lazy = 0, total_scroll = 0;
    for (uint32_t i = 0; i < R->nh->node_count; ++i) {
        const AmTNode *n = &R->nn[i];
        total_children += n->child_count;
        if (n->kind == AM_VIEW_LAZY_LIST) total_lazy += 1U;
        if (n->kind == AM_VIEW_SCROLL_VIEW) total_scroll += 1U;
        total_binds += n->bind_count;
        const AmTProp *pr = am_tree_props(R->nb, n);
        for (uint32_t p = 0; p < n->prop_count; ++p) {
            if (pr[p].is_str) {
                total_str += 1U;
                total_str_bytes += pr[p].str_len;
            } else {
                total_i32 += 1U;
            }
        }
    }
    size_t present_count = R->nh->present_count;
    size_t total_present_title_bytes = 0;
    if (present_count != 0U) {
        const AmTPresent *pr = (const AmTPresent *)(const void *)(R->nb + R->nh->present_off);
        for (uint32_t i = 0; i < present_count; ++i) total_present_title_bytes += pr[i].title_len;
    }
    size_t has_root = (R->nh->main_root != 0U) ? 1U : 0U;
    *out_ops = N + has_root + 1U + total_children + total_i32 + total_str +
               total_binds + N + total_lazy + total_scroll;
    *out_bytes = (size_t)AM_AMBP_HDR_SIZE
               + N * (6U + 21U)
               + has_root * 5U
               + 2U + present_count * 11U + total_present_title_bytes
               + total_children * 13U
               + total_i32 * 11U
               + total_str * 9U + total_str_bytes
               + total_binds * 10U
               + total_lazy * 57U
               + total_scroll * 17U;
    *out_bound = (size_t)AM_AMBP_HDR_SIZE + 8U
               + N * (6U + 13U + 21U)
               + total_i32 * 11U
               + total_str * 9U + total_str_bytes
               + total_binds * 10U
               + total_lazy * 57U
               + total_scroll * 17U
               + present_count * 12U + total_present_title_bytes;
    *out_work = (int64_t)total_children + 3 * (int64_t)N;
}

int am_reconcile_emit(AmApp *app) {
    AmTurn *t = &app->turn;
    am_arena_reset(&app->scratch);
    Rec R;
    rec_setup(&R, app, t->has_old_tree ? app->tree_buf[app->tree_active] : NULL,
              app->tree_buf[1U - app->tree_active]);
    if (R.ob != NULL) {
        R.old_to_new = (uint32_t *)am_arena_alloc_raw(&app->scratch, 4U * (size_t)(R.oh->node_count + 1U));
        if (R.old_to_new == NULL) return AM_ERR_OOM;
    }
    int rc = rec_check_dups(&R);
    if (rc != AM_OK) return rc;
    if ((rc = rec_match(&R)) != AM_OK) return rc;
    if ((rc = rec_index_old_lists(&R)) != AM_OK) return rc;

    bool want_full = t->want_full_reset || R.ob == NULL ||
                     app->committed_frame_seq + 1U >= AM_ROLLOVER_LIMIT;
    bool need_reset = false;
    /* Always-resettable pre-check in O(N) (+ §3.1 writer-derived FULL_RESET size guard on UI_V1). */
    size_t reset_ops = 0, reset_bytes = 0, reset_bound = 0;
    int64_t reset_work = 0;
    rec_reset_metrics(&R, &reset_ops, &reset_bytes, &reset_bound, &reset_work);
    if (am_ctx_charge_work(R.ctx, reset_work) != AM_OK) return AM_ERR_FUEL;
    if (reset_ops > AM_MAX_PATCH_OPS || reset_bytes > app->cfg.patch_buf_bytes) {
        if (app->profile == AM_PROFILE_UI_V1 && reset_ops <= AM_MAX_PATCH_OPS &&
            reset_bound > app->cfg.patch_buf_bytes) {
            return AM_ERR_OOM;
        }
        return AM_ERR_FRAME_LIMIT;
    }

    size_t finalize_mark = app->scratch.used;
    AmPw w;
    bool full = want_full;
    if (!full) {
        rc = rec_finalize(&R, false, &need_reset);
        if (rc != AM_OK && rc != AM_ERR_EPOCH_EXHAUSTED) return rc;
        /* Discard partial ID assignment and re-finalize the whole tree. */
        if (need_reset || rc == AM_ERR_EPOCH_EXHAUSTED) {
            full = true;
        } else {
            am_pw_begin(&w, app->patch_buf, app->cfg.patch_buf_bytes, false);
            if ((rc = rec_emit(&R, &w, false)) != AM_OK) return rc;
            if (w.overflow) full = true;
        }
    }
    if (full) {
        /* Release any pre_order cached by the incremental attempt so retry-to-full
         * never leaks scratch bytes ahead of rec_finalize(true) / rec_sort_ids. */
        app->scratch.used = finalize_mark;
        R.pre_order = NULL;
        if (app->next_view_epoch >= AM_ROLLOVER_LIMIT) return AM_ERR_EPOCH_EXHAUSTED;
        if ((rc = rec_finalize(&R, true, &need_reset)) != AM_OK) return rc;
        am_pw_begin(&w, app->patch_buf, app->cfg.patch_buf_bytes, false);
        if ((rc = rec_emit(&R, &w, true)) != AM_OK) return rc;
        if (w.overflow) return AM_ERR_FRAME_LIMIT;
        t->staged_view_epoch = app->next_view_epoch;
        app->next_view_epoch += 1U;
        t->staged_frame_seq = 1U;
    } else {
        t->staged_view_epoch = app->committed_view_epoch;
        t->staged_frame_seq = app->committed_frame_seq + 1U;
    }
    t->is_full_reset = full;
    am_pw_finish(&w, full ? AMBP_FLAG_FULL_RESET : 0U, t->staged_view_epoch, t->staged_frame_seq);
    app->stats.last_patch_bytes = w.len;
    app->stats.last_patch_ops = w.ops;
    app->turn.tree_changed = true;
    /* reset-only scratch: clear staged-only match links in the snapshot */
    return (int)w.len;
}

typedef struct {
    uint32_t  next;
    uint32_t  count;
    uint32_t  total_lazy;
    uint32_t  total_scroll;
    uint32_t *pre_order;
} RenumArg;

static int v_renumber(Rec *R, uint32_t idx, void *arg) {
    RenumArg *a = (RenumArg *)arg;
    AmTNode *n = &R->nn[idx];
    if (a->pre_order != NULL) {
        if (a->count >= R->nh->node_count) return AM_ERR_INVALID;
        a->pre_order[a->count] = idx;
    }
    a->count += 1U;
    n->node_id = a->next++;
    n->match = 0;
    n->flags &= (uint8_t)~(AM_TN_NEW_JUMP | AM_TN_GEN_BUMP);
    if (n->kind == AM_VIEW_LAZY_LIST) {
        n->scroll_gen = 0;
        n->last_sample_seq = 0;
        a->total_lazy += 1U;
    } else if (n->kind == AM_VIEW_TEXT_FIELD) {
        n->text_rev = 1U;
        n->last_host_rev = 0U;
        n->flags |= AM_TN_EMIT_TEXT;
        AmTProp *rp = am_tree_find_prop(R->nb, n, AM_PROP_TEXT_REV);
        if (rp != NULL) rp->i32 = 1;
    } else if (n->kind == AM_VIEW_SCROLL_VIEW) {
        a->total_scroll += 1U;
    }
    return AM_OK;
}

int am_reconcile_recovery(AmApp *app) {
    if (app->next_view_epoch >= AM_ROLLOVER_LIMIT) return AM_ERR_EPOCH_EXHAUSTED;
    uint8_t *src = app->tree_buf[app->tree_active];
    uint8_t *dst = app->tree_buf[1U - app->tree_active];
    AmTreeHdr *sh = am_tree_hdr(src);
    uint32_t front = 64U + sh->node_count * (uint32_t)sizeof(AmTNode);
    am_memcpy(dst, src, front);
    if (sh->back_bytes != 0U) {
        am_memcpy(dst + sh->cap - sh->back_bytes, src + sh->cap - sh->back_bytes, sh->back_bytes);
    }
    am_arena_reset(&app->scratch);
    Rec R;
    rec_setup(&R, app, NULL, dst);
    size_t po_bytes = 4U * ((size_t)sh->node_count + 1U);
    size_t po_avail = app->scratch.cap - app->scratch.used;
    /* Recovery always runs full=true (no LIS or radix sort in rec_emit). */
    R.pre_order = (po_bytes <= po_avail)
        ? (uint32_t *)am_arena_alloc_raw(&app->scratch, po_bytes)
        : NULL;
    RenumArg ra;
    ra.next = 1U;
    ra.count = 0;
    ra.total_lazy = 0;
    ra.total_scroll = 0;
    ra.pre_order = R.pre_order;
    int rc = rec_preorder(&R, dst, v_renumber, &ra);
    if (rc != AM_OK) return rc;
    if (ra.count != sh->node_count) return AM_ERR_INVALID;
    R.nh->next_node_id = ra.next;
    R.matched_count = 0;
    R.total_lazy = ra.total_lazy;
    R.total_scroll = ra.total_scroll;
    AmPw w;
    am_pw_begin(&w, app->patch_buf, app->cfg.patch_buf_bytes, false);
    int64_t saved_work = app->ctx.work;
    app->ctx.work = INT64_C(1) << 40; /* recovery is unmetered: guaranteed to fit */
    rc = rec_emit(&R, &w, true);
    app->ctx.work = saved_work;
    if (rc != AM_OK) return rc;
    if (w.overflow) return AM_ERR_FRAME_LIMIT;
    app->turn.staged_view_epoch = app->next_view_epoch;
    app->next_view_epoch += 1U;
    app->turn.staged_frame_seq = 1U;
    app->turn.is_full_reset = true;
    app->turn.tree_changed = true;
    am_pw_finish(&w, AMBP_FLAG_FULL_RESET, app->turn.staged_view_epoch, 1U);
    app->stats.last_patch_bytes = w.len;
    app->stats.last_patch_ops = w.ops;
    return (int)w.len;
}
