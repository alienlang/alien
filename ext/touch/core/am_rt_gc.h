/*
 * ext/touch/core/am_rt_gc.h -- Generational two-space transitive copying GC.
 * Internal helper included exclusively by ext/touch/core/am_runtime.c.
 */
#ifndef ALIEN_TOUCH_RT_GC_H
#define ALIEN_TOUCH_RT_GC_H

/* ========================================================================= */
/* Transitive two-space GC                                                   */
/* ========================================================================= */

typedef struct {
    AmArena  *nur;           /* destination nursery (reset) */
    AmArena  *old;           /* destination old space */
    size_t    old_base;      /* first destination byte inside old */
    bool      major;
    AmExecCtx vctx;          /* provenance validation over source spaces */
    uint32_t *fwd[AM_CTX_MAX_SPACES]; /* the forwarding table of each source space */
    int       err;
} Gc;

static bool gc_is_old(const AmArena *a) { return a->arena_id == AM_ARENA_OLD_0 || a->arena_id == AM_ARENA_OLD_1; }

/* A source word has a (nursery, old) pair of forwarding words, or one in the old space, unused in a minor step. */
static void gc_add_src(Gc *g, const AmArena *a, uint32_t *fwd) {
    uint32_t i = g->vctx.nspaces++;
    g->vctx.spaces[i] = a;
    g->fwd[i] = fwd;
    size_t words = gc_is_old(a) ? (g->major ? 1U : 0U) : 2U;
    am_memset(fwd, 0, a->used / 8U * words * sizeof(uint32_t));
}

static void gc_setup(Gc *g, AmApp *app, bool major) {
    am_memset(g, 0, sizeof(*g));
    g->major = major;
    g->nur = &app->nursery[1U - app->state_active];
    am_arena_reset(g->nur);
    AmArena *old_src = &app->old_gen[app->old_active];
    if (major) {
        g->old = &app->old_gen[1U - app->old_active];
        am_arena_reset(g->old);
        g->old_base = 0;
    } else {
        g->old = old_src;
        g->old_base = old_src->used;
    }
    gc_add_src(g, &app->frame, app->fwd_frame);
    gc_add_src(g, &app->nursery[app->state_active], app->fwd_nursery);
    gc_add_src(g, &app->code[0].str_arena, app->fwd_code[0]);
#ifndef AM_RT_AOT_ONLY
    /* Under ALIEN_TOUCH_AOT_ONLY / AM_WASM_AOT_ONLY slot 1 is never loaded and
     * its str_arena is zero-sized with NULL fwd_code[1]; skip the empty source. */
    if (app->fwd_code[1] != NULL) {
        gc_add_src(g, &app->code[1].str_arena, app->fwd_code[1]);
    }
#endif
    gc_add_src(g, old_src, app->fwd_old);
}

static AmObjHdr *gc_copy(Gc *g, AmArena *dst, const AmObjHdr *h, uint16_t flags) {
    /* gc_copy immediately overwrites every payload byte with am_memcpy below,
     * so the alloc_uninit variant (which only zeros the 0..7 alignment pad)
     * saves one am_memset of payload_len per copied object. */
    AmObjHdr *c = am_arena_alloc_obj_uninit(dst, h->kind_tag, h->payload_len);
    if (c == NULL) {
        g->err = AM_ERR_OOM;
        return NULL;
    }
    if (h->payload_len != 0U) am_memcpy((uint8_t *)c + 8, (const uint8_t *)h + 8, h->payload_len);
    c->flags = flags;
    return c;
}

static AmVal gc_fwd_val(const AmArena *dst, uint32_t word, AmValTag tag) {
    return am_val_make_ptr(dst->base + (size_t)(word - 1U) * 8U, tag);
}

static AmVal gc_evac(Gc *g, AmVal v, bool force_old) {
    if (g->err != 0 || !am_val_is_ptr(v)) return v;
    AmValTag tag = am_val_tag(v);
    AmObjHdr *h = tag == AM_TAG_VNODE ? NULL : am_val_obj(&g->vctx, v, tag);
    if (h == NULL) {
        g->err = AM_ERR_INVALID;
        return AM_NIL;
    }
    uint32_t i = 0; /* am_val_obj has found h in one of the spaces */
    while (!am_arena_contains(g->vctx.spaces[i], h, 8U)) ++i;
    const AmArena *s = g->vctx.spaces[i];
    bool is_old = gc_is_old(s), is_code = s->arena_id == AM_ARENA_CODE;
    size_t off = (size_t)((const uint8_t *)h - s->base);
    size_t idx = off / 8U;
    if (is_old && !g->major) {
        /* committed old-gen objects stay put; never reference speculative copies */
        if (off >= g->old_base) g->err = AM_ERR_INVALID;
        return v;
    }
    uint16_t age = am_obj_age(h);
    bool frozen = !is_code && (h->flags & AM_OBJ_FLAG_FROZEN) != 0U;
    bool to_old = is_old || force_old || frozen || (!is_code && age >= AM_OBJ_PROMOTE_AGE);
    uint32_t *slot = &g->fwd[i][is_old ? idx : idx * 2U + (to_old ? 1U : 0U)];
    AmArena *dst = to_old ? g->old : g->nur;
    if (*slot != 0U) return gc_fwd_val(dst, *slot, tag);
    uint16_t fl = to_old
        ? (uint16_t)((frozen ? AM_OBJ_FLAG_FROZEN : 0U) | AM_OBJ_AGE_MASK)
        : am_obj_with_age(0, (uint16_t)(age + 1U));
    AmObjHdr *c = gc_copy(g, dst, h, fl);
    if (c == NULL) return AM_NIL;
    *slot = (uint32_t)(((const uint8_t *)c - dst->base) / 8U) + 1U;
    return am_val_make_ptr(c, tag);
}

/* A pair is laid out as a vector of two, and a struct as one whose first word is its tag and field count. */
static void gc_scan(Gc *g, AmObjHdr *h, bool in_old) {
    AmVal *e = am_vec_elems(h);
    uint32_t n = h->kind_tag == AM_TAG_STR ? 0U : am_vec_count(h);
    if (h->kind_tag == AM_TAG_STRUCT) { ++e; --n; }
    for (uint32_t i = 0; i < n && g->err == 0; ++i) e[i] = gc_evac(g, e[i], in_old);
}

static int gc_run(AmApp *app, AmVal root, bool major, AmVal *out) {
    Gc g;
    gc_setup(&g, app, major);
    app->gc_runs += 1U;
    AmVal r = gc_evac(&g, root, false);
    size_t ns = 0, os = g.old_base;
    /* The nursery drains first. Scanning the old space only copies into the old space. */
    while (g.err == 0) {
        bool in_old = ns >= g.nur->used;
        const AmArena *a = in_old ? g.old : g.nur;
        size_t *at = in_old ? &os : &ns;
        if (*at >= a->used) break;
        AmObjHdr *h = (AmObjHdr *)(void *)(a->base + *at);
        *at += am_obj_total_bytes(h);
        gc_scan(&g, h, in_old);
    }
    if (g.err != 0) return g.err;
    *out = r;
    app->stats.state_bytes_copied = (uint32_t)(g.nur->used + (g.old->used - g.old_base));
    return AM_OK;
}

static bool gc_over_threshold(const AmArena *a) {
    return (uint64_t)a->used * 5U > (uint64_t)a->cap * 4U;
}

int am_gc_stage_state(AmApp *app, AmVal root, AmVal *out_root) {
    AmTurn *t = &app->turn;
    AmArena *old_src = &app->old_gen[app->old_active];
    old_src->used = t->old_watermark;
    t->compacted = false;
    int rc = gc_run(app, root, false, out_root);
    if (rc == AM_OK && !gc_over_threshold(old_src)) {
        t->state_changed = true;
        return AM_OK;
    }
    if (rc != AM_OK && rc != AM_ERR_OOM) {
        old_src->used = t->old_watermark;
        am_arena_reset(&app->nursery[1U - app->state_active]);
        return rc;
    }
    /* compaction: discard the speculative minor result and re-evacuate */
    old_src->used = t->old_watermark;
    app->gc_compactions += 1U;
    rc = gc_run(app, root, true, out_root);
    AmArena *od = &app->old_gen[1U - app->old_active];
    if (rc == AM_OK && gc_over_threshold(od)) rc = AM_ERR_OOM;
    if (rc != AM_OK) {
        am_arena_reset(od);
        am_arena_reset(&app->nursery[1U - app->state_active]);
        *out_root = AM_NIL;
        return rc;
    }
    t->compacted = true;
    t->state_changed = true;
    return AM_OK;
}


#endif /* ALIEN_TOUCH_RT_GC_H */
