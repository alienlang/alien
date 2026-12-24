/*
 * ext/touch/core/am_reconcile.c -- Keyed reconciler and canonical AMBP v1
 * emitter for AlienTouch (TOUCH 3.1, 4.2, 4.3).
 *
 * Matches the staged flat tree (tree_snapshot[1 - tree_active]) against the
 * committed one by (kind, key[, field_id | list_id]) under matched parents,
 * plans moves with a deterministic LIS + right-to-left neighbor-anchor
 * simulation (O(m log m) through a deletion-only Fenwick tree), and emits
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

#if !defined(__BYTE_ORDER__) || __BYTE_ORDER__ != __ORDER_LITTLE_ENDIAN__
#error "am_reconcile_leaf_s requires little endian snapshot words"
#endif
#pragma GCC visibility push(hidden)
int64_t am_rec_s_moves(const uint32_t *pos, int64_t m, uint32_t *keys, uint32_t *targets, uint32_t *buf);
int64_t am_rec_s_metrics(const uint32_t *tb, uint64_t *out);
#pragma GCC visibility pop

_Static_assert(AM_LIS_SCRATCH(0) == 8 && AM_LIS_SCRATCH(1) == 18 && (UINT32_MAX - 8U) / 10U == 429496728U &&
               AM_LIS_SCRATCH(429496728U) >= 3U * 429496728U + 1U, "LIS scratch bound");
_Static_assert(AM_AMBP_HDR_SIZE == 20 && AM_VIEW_SCROLL_VIEW == 8 && AM_VIEW_LAZY_LIST == 9, "reset wire ABI");
_Static_assert(sizeof(AmTreeHdr) == 64 && sizeof(AmTNode) == 144 && sizeof(AmTProp) == 16 &&
               sizeof(AmTPresent) == 16 && sizeof(uint32_t) == 4 && sizeof(uint64_t) == 8, "snapshot strides");
#define REC_FIELD(S, F, T, O) \
    _Static_assert(offsetof(S, F) == (O) && _Generic(&((S *)0)->F, T *: 1, default: 0), #S "." #F " ABI")
REC_FIELD(AmTreeHdr, node_count, uint32_t, 4);
REC_FIELD(AmTreeHdr, main_root, uint32_t, 12);
REC_FIELD(AmTreeHdr, present_count, uint32_t, 16);
REC_FIELD(AmTreeHdr, present_off, uint32_t, 20);
REC_FIELD(AmTNode, child_count, uint32_t, 20);
REC_FIELD(AmTNode, extra_off, uint32_t, 24);
REC_FIELD(AmTNode, prop_count, uint16_t, 28);
REC_FIELD(AmTNode, bind_count, uint16_t, 30);
REC_FIELD(AmTNode, kind, uint8_t, 32);
REC_FIELD(AmTProp, is_str, uint8_t, 2);
REC_FIELD(AmTProp, str_len, uint32_t, 12);
REC_FIELD(AmTPresent, title_len, uint16_t, 10);
#undef REC_FIELD

uint32_t am_lis_moves(const uint32_t *old_pos, uint32_t m, uint32_t *out_k,
                      uint32_t *out_ti, uint32_t *scratch) {
    return (uint32_t)am_rec_s_moves(old_pos, m, out_k, out_ti, scratch);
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

/* Checks sibling identity uniqueness under every parent + global field/list ids. */
static int rec_check_dups(Rec *R) {
    AmArena *s = &R->app->scratch;
    uint32_t N = R->nh->node_count, ided = 0;
    if (am_ctx_charge_work(R->ctx, (int64_t)N) != AM_OK) return AM_ERR_FUEL;
    for (uint32_t p = 0; p < N; ++p) {
        AmTNode *P = &R->nn[p];
        if (P->kind == AM_VIEW_TEXT_FIELD || P->kind == AM_VIEW_LAZY_LIST) ided += 1U;
        uint32_t cn = P->child_count, fc = P->first_child;
        if (cn < 2U) continue;
        if (cn <= 8U) {
            for (uint32_t i = 1U; i < cn; ++i)
                for (uint32_t j = 0; j < i; ++j)
                    if (ident_eq(&R->nn[fc + j], &R->nn[fc + i])) return AM_ERR_DUP_KEY;
            continue;
        }
        size_t mark = s->used;
        uint32_t cap = 0, *ht = am_alloc_ht32(s, cn, &cap);
        if (ht == NULL) return AM_ERR_OOM;
        uint32_t mask = cap - 1U;
        for (uint32_t i = 0; i < cn; ++i) {
            uint32_t c = fc + i, slot = (uint32_t)(ident_hash(&R->nn[c]) & mask);
            while (ht[slot] != 0U) {
                if (ident_eq(&R->nn[ht[slot] - 1U], &R->nn[c])) return AM_ERR_DUP_KEY;
                slot = (slot + 1U) & mask;
            }
            ht[slot] = c + 1U;
        }
        s->used = mark;
    }
    if (ided == 0U) return AM_OK;
    size_t mark = s->used;
    uint32_t cap = 0, *ht = am_alloc_ht32(s, ided + 1U, &cap);
    if (ht == NULL) return AM_ERR_OOM;
    uint32_t mask = cap - 1U;
    for (uint32_t i = 0; i < N; ++i) {
        const AmTNode *n = &R->nn[i];
        uint32_t id = (n->kind == AM_VIEW_TEXT_FIELD) ? n->field_id :
                      (n->kind == AM_VIEW_LAZY_LIST ? n->list_id : 0U);
        if (n->kind != AM_VIEW_TEXT_FIELD && n->kind != AM_VIEW_LAZY_LIST) continue;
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

static bool rec_try_match(Rec *R, uint32_t oc, uint32_t c) {
    if (R->old_to_new[oc] || !match_ident_eq(R->ob, &R->on[oc], R->nb, &R->nn[c])) return false;
    R->old_to_new[oc] = c + 1U;
    R->nn[c].match = oc + 1U;
    return true;
}

static int rec_match_children(Rec *R, uint32_t oi, uint32_t ni, uint32_t depth) {
    const AmTNode *O = &R->on[oi], *N = &R->nn[ni];
    uint32_t ofirst = O->first_child, ocount = O->child_count;
    uint32_t nfirst = N->first_child, ncount = N->child_count;
    if (ocount == 0U || ncount == 0U) return AM_OK;
    if (depth > AM_MAX_TREE_DEPTH + 2U) return AM_ERR_INVALID;
    if (am_ctx_charge_work(R->ctx, (int64_t)ocount + ncount) != AM_OK) return AM_ERR_FUEL;

    /* Sibling identities are unique. Commit the common prefix before indexing the rest. */
    uint32_t i = 0;
    if (ocount == ncount) {
        while (i < ncount && rec_try_match(R, ofirst + i, nfirst + i)) ++i;
        if (i == ncount) return AM_OK;
    }
    if (ocount <= 6U && ncount <= 6U) {
        for (; i < ncount; ++i)
            for (uint32_t j = 0; j < ocount; ++j)
                if (rec_try_match(R, ofirst + j, nfirst + i)) break;
        return AM_OK;
    }
    AmArena *s = &R->app->scratch;
    uint32_t cap = 0, *ht = am_alloc_ht32(s, ocount, &cap);
    /* Preserve the pair reservation and its OOM boundary until this subtree completes. */
    if (!am_arena_alloc_raw(s, 8U * (size_t)ncount) || !ht) return AM_ERR_OOM;
    uint32_t mask = cap - 1U;
    for (uint32_t j = i; j < ocount; ++j) {
        uint32_t c = ofirst + j, slot = (uint32_t)ident_hash(&R->on[c]) & mask;
        while (ht[slot]) slot = (slot + 1U) & mask;
        ht[slot] = c + 1U;
    }
    for (; i < ncount; ++i) {
        uint32_t c = nfirst + i, slot = (uint32_t)ident_hash(&R->nn[c]) & mask;
        while (ht[slot] && !rec_try_match(R, ht[slot] - 1U, c)) slot = (slot + 1U) & mask;
    }
    return AM_OK;
}

/* Visit matched children in new sibling order. Parent links replace recursive pair frames;
 * only the arena watermark is live across a descent. Depth 2 is the root's child check. */
static int rec_match_pair(Rec *R, uint32_t oi, uint32_t root) {
    if (!rec_try_match(R, oi, root)) return AM_OK;
    size_t marks[AM_MAX_TREE_DEPTH + 3U];
    AmArena *s = &R->app->scratch;
    uint32_t idx = root, depth = 2;
    for (;;) {
        const AmTNode *n = &R->nn[idx];
        size_t mark = s->used;
        int rc = rec_match_children(R, n->match - 1U, idx, depth);
        if (rc != AM_OK) return rc;
        uint32_t next = n->first_child;
        for (;;) {
            while (next < n->first_child + n->child_count && !R->nn[next].match) ++next;
            if (next < n->first_child + n->child_count) {
                if (depth > AM_MAX_TREE_DEPTH + 2U) return AM_ERR_INVALID;
                marks[depth++] = mark;
                idx = next;
                break;
            }
            s->used = mark;
            if (idx == root) return AM_OK;
            next = idx + 1U;
            idx = n->parent - 1U;
            n = &R->nn[idx];
            mark = marks[--depth];
        }
    }
}

static int rec_match(Rec *R) {
    uint32_t N = R->nh->node_count;
    for (uint32_t i = 0; i < N; ++i) R->nn[i].match = 0;
    if (R->ob == NULL) return AM_OK;
    am_memset(R->old_to_new, 0, 4U * (size_t)R->oh->node_count);
    int rc;
    if (R->nh->main_root != 0U && R->oh->main_root != 0U) {
        uint32_t oi = R->oh->main_root - 1U, ni = R->nh->main_root - 1U;
        if ((rc = rec_match_pair(R, oi, ni)) != AM_OK) return rc;
    }
    const AmTPresent *op = (const AmTPresent *)(const void *)(R->ob + R->oh->present_off);
    const AmTPresent *np = (const AmTPresent *)(const void *)(R->nb + R->nh->present_off);
    for (uint32_t i = 0; i < R->nh->present_count; ++i) {
        for (uint32_t j = 0; j < R->oh->present_count; ++j) {
            if (op[j].screen_id != np[i].screen_id) continue;
            uint32_t oi = op[j].root - 1U, ni = np[i].root - 1U;
            if ((rc = rec_match_pair(R, oi, ni)) != AM_OK) return rc;
            break;
        }
    }
    return AM_OK;
}

static int rec_index_old_lists(Rec *R) {
    R->list_cap = 0;
    if (R->ob == NULL) return AM_OK;
    uint32_t lists = 0;
    for (uint32_t i = 0; i < R->oh->node_count; ++i)
        if (R->on[i].kind == AM_VIEW_LAZY_LIST) lists += 1U;
    if (lists == 0U) return AM_OK;
    uint32_t cap = 0;
    R->list_ht = am_alloc_ht32(&R->app->scratch, lists, &cap);
    if (R->list_ht == NULL) return AM_ERR_OOM;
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
/* Tree traversal helper (pre-order and post-order)                          */
/* ========================================================================= */

typedef int (*RecVisit)(Rec *R, uint32_t idx, void *arg);

static int rec_preorder_from(Rec *R, AmTNode *nodes, uint32_t idx, RecVisit fn, void *arg,
                             uint32_t depth) {
    if (depth > AM_MAX_TREE_DEPTH + 2U) return AM_ERR_INVALID;
    int rc = fn(R, idx, arg);
    if (rc != AM_OK) return rc;
    uint32_t first = nodes[idx].first_child, cnt = nodes[idx].child_count;
    for (uint32_t i = 0; i < cnt; ++i)
        if ((rc = rec_preorder_from(R, nodes, first + i, fn, arg, depth + 1U)) != AM_OK) return rc;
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

static int rec_walk(Rec *R, uint8_t *tb, RecVisit fn, void *arg, bool post) {
    AmTreeHdr *h = am_tree_hdr(tb);
    AmTNode *nodes = am_tree_nodes(tb);
    int rc;
    if (h->main_root != 0U) {
        rc = post ? rec_postorder_from(R, nodes, h->main_root - 1U, fn, arg, 1)
                  : rec_preorder_from(R, nodes, h->main_root - 1U, fn, arg, 1);
        if (rc != AM_OK) return rc;
    }
    const AmTPresent *p = (const AmTPresent *)(const void *)(tb + h->present_off);
    for (uint32_t i = 0; i < h->present_count; ++i) {
        rc = post ? rec_postorder_from(R, nodes, p[i].root - 1U, fn, arg, 1)
                  : rec_preorder_from(R, nodes, p[i].root - 1U, fn, arg, 1);
        if (rc != AM_OK) return rc;
    }
    return AM_OK;
}

/* ========================================================================= */
/* Finalize (node IDs, TEXT_FIELD revs, scroll generations, jumps)           */
/* ========================================================================= */

typedef struct {
    bool      full;
    bool      recovery;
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
        if (!a->recovery && a->next_id >= AM_ROLLOVER_LIMIT) return AM_ERR_EPOCH_EXHAUSTED;
        n->node_id = a->next_id++;
    }
    if (a->recovery) {
        n->match = 0;
        n->flags &= (uint8_t)~(AM_TN_NEW_JUMP | AM_TN_GEN_BUMP);
        if (n->kind == AM_VIEW_LAZY_LIST) {
            n->scroll_gen = 0;
            n->last_sample_seq = 0;
        } else if (n->kind == AM_VIEW_TEXT_FIELD) {
            n->text_rev = 1U;
            n->last_host_rev = 0U;
            n->flags |= AM_TN_EMIT_TEXT;
            AmTProp *rp = am_tree_find_prop(R->nb, n, AM_PROP_TEXT_REV);
            if (rp != NULL) rp->i32 = 1;
        }
    }
    if (n->kind == AM_VIEW_LAZY_LIST) a->total_lazy += 1U;
    else if (n->kind == AM_VIEW_SCROLL_VIEW) a->total_scroll += 1U;
    return AM_OK;
}

typedef struct {
    uint32_t *ht[3];
    uint32_t  cap[3];
} RecStagedIdx;

static bool tprop_str_eq(const uint8_t *ab, const AmTProp *a, const uint8_t *b, uint32_t bl) {
    if (a == NULL) return bl == 0U;
    return a->str_len == bl && (bl == 0U || am_memcmp(ab + a->str_off, b, bl) == 0);
}

static void rec_finalize_node(Rec *R, const RecStagedIdx *si, AmTNode *n, bool full, bool *need_reset) {
    AmApp *app = R->app;
    const AmTNode *o = (n->match != 0U) ? &R->on[n->match - 1U] : NULL;
    if (n->kind == AM_VIEW_TEXT_FIELD) {
        n->flags &= (uint8_t)~AM_TN_EMIT_TEXT;
        AmTProp *tp = am_tree_find_prop(R->nb, n, AM_PROP_TEXT);
        AmTProp *rp = am_tree_find_prop(R->nb, n, AM_PROP_TEXT_REV);
        if (full || o == NULL) {
            n->text_rev = 1U; n->last_host_rev = 0U; n->flags |= AM_TN_EMIT_TEXT;
        } else {
            uint32_t slh = o->last_host_rev, host_len = 0;
            const uint8_t *host_text = NULL;
            uint32_t ei = am_staged_ht_find(app, si->ht[2], si->cap[2], 2, o->node_id);
            const AmStagedEdit *e = (ei != 0U && app->staged_edit[ei - 1U].field_id == n->field_id)
                ? &app->staged_edit[ei - 1U] : NULL;
            AmTProp *otp = am_tree_find_prop(R->ob, o, AM_PROP_TEXT);
            if (e != NULL) {
                slh = e->rev;
                (void)am_val_get_str(R->ctx, e->text, &host_text, &host_len);
            } else if (otp != NULL && otp->str_len != 0U) {
                host_text = R->ob + otp->str_off; host_len = otp->str_len;
            }
            n->last_host_rev = slh;
            if (!tprop_str_eq(R->nb, tp, host_text, host_len)) {
                uint32_t base = slh > o->text_rev ? slh : o->text_rev;
                uint32_t rev = (base + 1U) | 1U;
                if (rev >= AM_ROLLOVER_LIMIT || base >= AM_ROLLOVER_LIMIT) { *need_reset = true; rev = 1U; }
                n->text_rev = rev; n->flags |= AM_TN_EMIT_TEXT;
            } else {
                n->text_rev = o->text_rev;
            }
        }
        if (rp != NULL) rp->i32 = am_u32_to_i32(n->text_rev);
    } else if (n->kind == AM_VIEW_LAZY_LIST) {
        const AmTNode *ol = rec_old_list(R, n->list_id);
        bool bumped = ((n->flags & AM_TN_GEN_BUMP) != 0U) || (ol != NULL && o == NULL);
        uint32_t sample = ol != NULL ? ol->last_sample_seq : 0U;
        uint32_t si_k = am_staged_ht_find(app, si->ht[0], si->cap[0], 0, n->list_id);
        if (si_k != 0U) sample = app->staged_scroll[si_k - 1U].sample_seq;
        if (full) {
            n->scroll_gen = 0; n->last_sample_seq = 0;
        } else {
            uint32_t g = (ol != NULL ? ol->scroll_gen : 0U) + (bumped ? 1U : 0U);
            if (g >= AM_ROLLOVER_LIMIT) *need_reset = true;
            n->scroll_gen = g; n->last_sample_seq = bumped ? 0U : sample;
        }
    } else if (n->kind == AM_VIEW_SCROLL_VIEW) {
        int64_t eff = o != NULL ? o->eff_scroll : 0;
        uint32_t js = o != NULL ? o->jump_seq : 0U;
        if (o != NULL) {
            uint32_t vk = am_staged_ht_find(app, si->ht[1], si->cap[1], 1, o->node_id);
            if (vk != 0U) eff = app->staged_sv[vk - 1U].scroll_y;
        }
        int64_t mx = n->content_h > n->h ? n->content_h - n->h : 0;
        n->flags &= (uint8_t)~AM_TN_NEW_JUMP;
        if (n->req_jump_seq > js) {
            eff = am_clamp_i64(n->req_jump_target, 0, mx);
            js = n->req_jump_seq; n->flags |= AM_TN_NEW_JUMP;
        } else {
            eff = am_clamp_i64(eff, 0, mx);
        }
        n->eff_scroll = eff; n->jump_seq = js; n->max_scroll = mx;
    }
}

static int rec_finalize(Rec *R, bool full, bool *need_reset) {
    *need_reset = false;
    uint32_t N = R->nh->node_count;
    uint32_t old_n = (R->ob != NULL) ? R->oh->node_count : 0U;
    size_t po_bytes = 4U * ((size_t)N + 1U);
    size_t lis_reserve = full ? 0U : (56U * (size_t)N + 4U * (size_t)old_n + 136U);
    size_t po_avail = R->app->scratch.cap - R->app->scratch.used;
    R->pre_order = (po_bytes <= po_avail && lis_reserve <= po_avail - po_bytes)
        ? (uint32_t *)am_arena_alloc_raw(&R->app->scratch, po_bytes) : NULL;
    AssignArg a = {0};
    a.full = full;
    a.next_id = full ? 1U : (R->ob != NULL ? R->oh->next_node_id : 1U);
    if (a.next_id == 0U) a.next_id = 1U;
    a.pre_order = R->pre_order;
    int rc = rec_walk(R, R->nb, v_assign, &a, false);
    if (rc != AM_OK) return rc;
    if (a.count != N) return AM_ERR_INVALID;
    R->nh->next_node_id = a.next_id;
    if (a.next_id >= AM_ROLLOVER_LIMIT) *need_reset = true;
    R->matched_count = a.matched_count;
    R->total_lazy = a.total_lazy;
    R->total_scroll = a.total_scroll;
    size_t smark = R->app->scratch.used;
    RecStagedIdx si = {0};
    for (int j = 0; j < 3 && rc == AM_OK; ++j)
        rc = am_staged_ht_build(R->app, j, &si.ht[j], &si.cap[j]);
    if (rc != AM_OK) { R->app->scratch.used = smark; return rc; }
    for (uint32_t i = 0; i < N; ++i) rec_finalize_node(R, &si, &R->nn[i], full, need_reset);
    R->app->scratch.used = smark;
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
            size_t mark = s->used, oc1 = (size_t)O->child_count + 1U;
            uint32_t *buf = (uint32_t *)am_arena_alloc_raw(s, 4U * (oc1 + 4U * (size_t)cn + (size_t)AM_LIS_SCRATCH(cn)));
            if (buf == NULL) return AM_ERR_OOM;
            uint32_t *rank = buf, *opos = rank + oc1, *tk = opos + cn, *out_k = tk + cn, *out_ti = out_k + cn, *scr = out_ti + cn;
            uint32_t r = 0, m = 0;
            for (uint32_t i = 0; i < O->child_count; ++i)
                rank[i] = (R->old_to_new[O->first_child + i] != 0U) ? r++ : UINT32_MAX;
            for (uint32_t i = 0; i < cn; ++i) {
                const AmTNode *c = &R->nn[P->first_child + i];
                if (c->match != 0U) { opos[m] = rank[c->match - 1U - O->first_child]; tk[m++] = P->first_child + i; }
            }
            uint32_t mv = am_lis_moves(opos, m, out_k, out_ti, scr);
            for (uint32_t i = 0; i < mv; ++i)
                am_pw_move_child(e->w, P->node_id, R->nn[tk[out_k[i]]].node_id, out_ti[i]);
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
    /* One sorted merge, including the equal-length case. Compare string contents, not offsets. */
    while (i < nc || j < oc) {
        uint32_t ni = i < nc ? np[i].prop_id : 0x10000U;
        uint32_t oj = j < oc ? op[j].prop_id : 0x10000U;
        uint32_t id = ni < oj ? ni : oj;
        bool special = tf && (id == AM_PROP_TEXT || id == AM_PROP_TEXT_REV);
        if (ni > oj) {
            if (!special) am_pw_unset(w, n->node_id, (uint16_t)oj);
        } else {
            if (special ? emit_text : (ni < oj || !tprop_eq(R->nb, &np[i], R->ob, &op[j])))
                emit_set(w, R->nb, n->node_id, &np[i]);
            ++i;
        }
        if (oj <= ni) ++j;
    }
    const AmTBind *nb = am_tree_binds(R->nb, n);
    const AmTBind *ob = o != NULL ? am_tree_binds(R->ob, o) : NULL;
    uint32_t nbc = n->bind_count, obc = o != NULL ? o->bind_count : 0U;
    i = 0;
    j = 0;
    while (i < nbc || j < obc) {
        uint32_t nk = i < nbc ? nb[i].ev_kind : 0x100U;
        uint32_t ok = j < obc ? ob[j].ev_kind : 0x100U;
        if (nk != ok || nb[i].handler_id != ob[j].handler_id)
            am_pw_bind(w, n->node_id, (uint8_t)(nk < ok ? nk : ok), nk <= ok ? nb[i].handler_id : 0);
        if (nk <= ok) ++i;
        if (ok <= nk) ++j;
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
    if (R->pre_order != NULL) {
        R->order = R->pre_order;
    } else {
        R->order = (uint32_t *)am_arena_alloc_raw(s, 4U * ((size_t)N + 1U));
        if (R->order == NULL) return AM_ERR_OOM;
        OrderArg oa = { R->order, 0 };
        int rc = rec_walk(R, R->nb, v_order_fill, &oa, false);
        if (rc != AM_OK) return rc;
        if (oa.count != N) return AM_ERR_INVALID;
    }
    if (full || N < 2U) return AM_OK;
    AmTNode *nn = R->nn;
    bool sorted = true;
    uint32_t prev_id = nn[R->order[0]].node_id, max_id = prev_id;
    for (uint32_t i = 1U; i < N; ++i) {
        uint32_t id = nn[R->order[i]].node_id;
        if (id < prev_id) sorted = false;
        if (id > max_id) max_id = id;
        prev_id = id;
    }
    if (sorted) return AM_OK;
    if (N <= 32U) {
        for (uint32_t i = 1U; i < N; ++i) {
            uint32_t x = R->order[i], xi = nn[x].node_id, j = i;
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
    uint32_t cnt[257], *src = R->order, *dst = tmp;
    for (uint32_t pass = 0; pass < 4U; ++pass) {
        uint32_t shift = pass * 8U;
        if (pass > 0U && (max_id >> shift) == 0U) break;
        am_memset(cnt, 0, sizeof(cnt));
        for (uint32_t i = 0; i < N; ++i) cnt[((nn[src[i]].node_id >> shift) & 0xFFU) + 1U] += 1U;
        for (uint32_t i = 0; i < 256U; ++i) cnt[i + 1U] += cnt[i];
        for (uint32_t i = 0; i < N; ++i) {
            uint32_t idx = src[i];
            dst[cnt[(nn[idx].node_id >> shift) & 0xFFU]++] = idx;
        }
        uint32_t *swap = src; src = dst; dst = swap;
    }
    if (src != R->order) am_memcpy(R->order, src, (size_t)N * sizeof(uint32_t));
    s->used = mark;
    return AM_OK;
}

static bool present_changed(const Rec *R) {
    if (R->ob == NULL || R->oh->present_count != R->nh->present_count) return true;
    const AmTPresent *op = (const AmTPresent *)(const void *)(R->ob + R->oh->present_off);
    const AmTPresent *np = (const AmTPresent *)(const void *)(R->nb + R->nh->present_off);
    for (uint32_t i = 0; i < R->nh->present_count; ++i) {
        if (op[i].screen_id != np[i].screen_id || op[i].pres_kind != np[i].pres_kind ||
            R->on[op[i].root - 1U].node_id != R->nn[np[i].root - 1U].node_id ||
            op[i].title_len != np[i].title_len ||
            (np[i].title_len != 0U &&
             am_memcmp(R->ob + op[i].title_off, R->nb + np[i].title_off, np[i].title_len) != 0)) {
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

static void rec_emit_scroll_ops(Rec *R, AmPw *w, bool full) {
    uint32_t N = R->nh->node_count;
    for (uint32_t k = 0; k < N; ++k) {
        const AmTNode *n = &R->nn[R->order[k]];
        const AmTNode *o = (!full && n->match != 0U) ? &R->on[n->match - 1U] : NULL;
        if (n->kind == AM_VIEW_LAZY_LIST) {
            if (o == NULL || list_window_changed(n, o)) {
                am_pw_list_window(w, n->node_id, n->list_id, n->total_items, n->first_idx, n->end_idx,
                                  n->item_h, n->content_h, (int64_t)n->first_idx * n->item_h,
                                  n->eff_scroll, n->scroll_gen, n->jump_seq);
            }
            if (!full && (n->flags & AM_TN_NEW_JUMP) != 0U) am_pw_scroll_to(w, n->node_id, n->eff_scroll, n->jump_seq);
        } else if (n->kind == AM_VIEW_SCROLL_VIEW) {
            if (full) am_pw_scroll_restore(w, n->node_id, n->eff_scroll, n->jump_seq);
            else if ((n->flags & AM_TN_NEW_JUMP) != 0U) am_pw_scroll_to(w, n->node_id, n->eff_scroll, n->jump_seq);
        }
    }
}

static int rec_emit(Rec *R, AmPw *w, bool full) {
    EmitArg ea = { w, full };
    AmArena *s = &R->app->scratch;
    size_t mark = s->used;
    bool has_old = !full && R->ob != NULL;
    uint32_t N = R->nh->node_count;
    const uint32_t *po = R->pre_order;
    int rc;
    /* 1. CREATE (pre-order). */
    if (po != NULL) {
        if (full || R->matched_count != N) {
            for (uint32_t k = 0; k < N; ++k) {
                const AmTNode *n = &R->nn[po[k]];
                if (full || n->match == 0U) am_pw_create(w, n->node_id, n->kind);
            }
        }
    } else if (full || R->matched_count != N) {
        if ((rc = rec_walk(R, R->nb, v_create_fallback, &ea, false)) != AM_OK) return rc;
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
    /* 3. REMOVE_CHILD then DESTROY (post-order over committed tree). */
    if (has_old && R->matched_count != R->oh->node_count) {
        if ((rc = rec_walk(R, R->ob, v_remove, &ea, true)) != AM_OK) return rc;
        if ((rc = rec_walk(R, R->ob, v_destroy, &ea, true)) != AM_OK) return rc;
    }
    /* 4. Per parent pre-order: MOVE_CHILD (LIS), INSERT_CHILD ascending. */
    if (po != NULL) {
        for (uint32_t k = 0; k < N; ++k) {
            if (R->nn[po[k]].child_count != 0U && (rc = v_children(R, po[k], &ea)) != AM_OK) return rc;
        }
    } else if ((rc = rec_walk(R, R->nb, v_children, &ea, false)) != AM_OK) {
        return rc;
    }
    /* 5-7. Ascending node_id: props/binds, frames, lazy-list & scroll ops. */
    if ((rc = rec_sort_ids(R, full)) != AM_OK) return rc;
    if (am_ctx_charge_work(R->ctx, 3 * (int64_t)N) != AM_OK) return AM_ERR_FUEL;
    for (uint32_t k = 0; k < N; ++k) {
        const AmTNode *n = &R->nn[R->order[k]];
        const AmTNode *o = (!full && n->match != 0U) ? &R->on[n->match - 1U] : NULL;
        if (o == NULL || (n->prop_count | o->prop_count | n->bind_count | o->bind_count) != 0U)
            emit_props(R, w, n, o);
    }
    for (uint32_t k = 0; k < N; ++k) {
        const AmTNode *n = &R->nn[R->order[k]];
        const AmTNode *o = (!full && n->match != 0U) ? &R->on[n->match - 1U] : NULL;
        if (o == NULL || o->x != n->x || o->y != n->y || o->w != n->w || o->h != n->h)
            am_pw_frame(w, n->node_id, n->x, n->y, n->w, n->h);
    }
    if (R->total_lazy != 0U || R->total_scroll != 0U) rec_emit_scroll_ops(R, w, full);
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
    /* Always-resettable pre-check in O(N) (+ sec. 3.1 writer-derived FULL_RESET size guard on UI_V1). */
    uint64_t metrics[3];
    int64_t reset_work = am_rec_s_metrics((const uint32_t *)(const void *)R.nb, metrics);
    size_t reset_ops = (size_t)metrics[0], reset_bytes = (size_t)metrics[1], reset_bound = (size_t)metrics[2];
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
    for (;; full = true) {
        /* At most one retry. Drop any partially assigned preorder before re-finalizing. */
        app->scratch.used = finalize_mark;
        if (full && app->next_view_epoch >= AM_ROLLOVER_LIMIT) return AM_ERR_EPOCH_EXHAUSTED;
        rc = rec_finalize(&R, full, &need_reset);
        if (!full && (rc == AM_ERR_EPOCH_EXHAUSTED || (rc == AM_OK && need_reset))) continue;
        if (rc != AM_OK) return rc;
        am_pw_begin(&w, app->patch_buf, app->cfg.patch_buf_bytes, false);
        if ((rc = rec_emit(&R, &w, full)) != AM_OK) return rc;
        if (!w.overflow) break;
        if (full) return AM_ERR_FRAME_LIMIT;
    }
    if (full) {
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

int am_reconcile_recovery(AmApp *app) {
    if (app->next_view_epoch >= AM_ROLLOVER_LIMIT) return AM_ERR_EPOCH_EXHAUSTED;
    uint8_t *src = app->tree_buf[app->tree_active];
    uint8_t *dst = app->tree_buf[1U - app->tree_active];
    AmTreeHdr *sh = am_tree_hdr(src);
    am_memcpy(dst, src, 64U + sh->node_count * (uint32_t)sizeof(AmTNode));
    if (sh->back_bytes != 0U) {
        am_memcpy(dst + sh->cap - sh->back_bytes, src + sh->cap - sh->back_bytes, sh->back_bytes);
    }
    am_arena_reset(&app->scratch);
    Rec R;
    rec_setup(&R, app, NULL, dst);
    size_t po_bytes = 4U * ((size_t)sh->node_count + 1U);
    R.pre_order = (po_bytes <= app->scratch.cap - app->scratch.used)
        ? (uint32_t *)am_arena_alloc_raw(&app->scratch, po_bytes) : NULL;
    AssignArg a = { true, true, 1U, 0, 0, 0, 0, R.pre_order };
    int rc = rec_walk(&R, dst, v_assign, &a, false);
    if (rc != AM_OK) return rc;
    if (a.count != sh->node_count) return AM_ERR_INVALID;
    R.nh->next_node_id = a.next_id;
    R.total_lazy = a.total_lazy;
    R.total_scroll = a.total_scroll;
    AmPw w;
    am_pw_begin(&w, app->patch_buf, app->cfg.patch_buf_bytes, false);
    int64_t saved_work = app->ctx.work;
    app->ctx.work = INT64_C(1) << 40; /* recovery is unmetered: guaranteed to fit */
    rc = rec_emit(&R, &w, true);
    app->ctx.work = saved_work;
    if (rc != AM_OK) return rc;
    if (w.overflow) return AM_ERR_FRAME_LIMIT;
    app->turn.staged_view_epoch = app->next_view_epoch++;
    app->turn.staged_frame_seq = 1U;
    app->turn.is_full_reset = true;
    app->turn.tree_changed = true;
    am_pw_finish(&w, AMBP_FLAG_FULL_RESET, app->turn.staged_view_epoch, 1U);
    app->stats.last_patch_bytes = w.len;
    app->stats.last_patch_ops = w.ops;
    return (int)w.len;
}
