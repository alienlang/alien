/*
 * ext/touch/core/am_rt_gc.h -- Generational two-space transitive copying GC.
 * Internal helper included exclusively by ext/touch/core/am_runtime.c.
 */
#ifndef ALIEN_TOUCH_RT_GC_H
#define ALIEN_TOUCH_RT_GC_H

/* ========================================================================= */
/* Transitive two-space GC                                                   */
/* ========================================================================= */

#define GC_MAX_SRC 5U

typedef struct {
    const AmArena *a;
    uint32_t      *fwd;
    uint32_t       words;    /* 2: (nursery, old) forwarding pair; 1: old only */
    bool           is_code;
    bool           is_old;
} GcSrc;

typedef struct {
    AmApp    *app;
    AmArena  *nur;           /* destination nursery (reset) */
    AmArena  *old;           /* destination old space */
    size_t    old_base;      /* first destination byte inside old */
    bool      major;
    GcSrc     src[GC_MAX_SRC];
    uint32_t  nsrc;
    AmExecCtx vctx;          /* provenance validation over source spaces */
    int       err;
} Gc;

static void gc_add_src(Gc *g, const AmArena *a, uint32_t *fwd, uint32_t words, bool is_code,
                       bool is_old, bool clear) {
    GcSrc *s = &g->src[g->nsrc++];
    s->a = a;
    s->fwd = fwd;
    s->words = words;
    s->is_code = is_code;
    s->is_old = is_old;
    if (clear) am_memset(fwd, 0, (a->used / 8U) * (size_t)words * sizeof(uint32_t));
    g->vctx.spaces[g->vctx.nspaces++] = a;
}

static void gc_setup(Gc *g, AmApp *app, bool major) {
    am_memset(g, 0, sizeof(*g));
    g->app = app;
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
    g->vctx.app = app;
    g->vctx.arena = NULL;
    gc_add_src(g, &app->frame, app->fwd_frame, 2U, false, false, true);
    gc_add_src(g, &app->nursery[app->state_active], app->fwd_nursery, 2U, false, false, true);
    gc_add_src(g, &app->code[0].str_arena, app->fwd_code[0], 2U, true, false, true);
    /* Under ALIEN_TOUCH_AOT_ONLY / AM_WASM_AOT_ONLY slot 1 is never loaded and
     * its str_arena is zero-sized with NULL fwd_code[1]; skip the empty source
     * to avoid am_memset(NULL, ...) via gc_add_src's clear path. */
    if (app->fwd_code[1] != NULL) {
        gc_add_src(g, &app->code[1].str_arena, app->fwd_code[1], 2U, true, false, true);
    }
    gc_add_src(g, old_src, app->fwd_old, 1U, false, true, major);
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
    if (tag == AM_TAG_VNODE) {
        g->err = AM_ERR_INVALID;
        return AM_NIL;
    }
    AmObjHdr *h = am_val_obj(&g->vctx, v, tag);
    if (h == NULL) {
        g->err = AM_ERR_INVALID;
        return AM_NIL;
    }
    GcSrc *s = NULL;
    for (uint32_t i = 0; i < g->nsrc; ++i) {
        if (am_arena_contains(g->src[i].a, h, 8U)) {
            s = &g->src[i];
            break;
        }
    }
    if (s == NULL) {
        g->err = AM_ERR_INVALID;
        return AM_NIL;
    }
    size_t off = (size_t)((const uint8_t *)h - s->a->base);
    size_t idx = off / 8U;
    if (s->is_old) {
        if (!g->major) {
            /* committed old-gen objects stay put; never reference speculative copies */
            if (off >= g->old_base) g->err = AM_ERR_INVALID;
            return v;
        }
        uint32_t *slot = &s->fwd[idx];
        if (*slot != 0U) return gc_fwd_val(g->old, *slot, tag);
        AmObjHdr *c = gc_copy(g, g->old, h, (uint16_t)((h->flags & AM_OBJ_FLAG_FROZEN) | AM_OBJ_AGE_MASK));
        if (c == NULL) return AM_NIL;
        *slot = (uint32_t)(((const uint8_t *)c - g->old->base) / 8U) + 1U;
        return am_val_make_ptr(c, tag);
    }
    uint16_t age = am_obj_age(h);
    bool frozen = !s->is_code && (h->flags & AM_OBJ_FLAG_FROZEN) != 0U;
    bool to_old = force_old || frozen || (!s->is_code && age >= AM_OBJ_PROMOTE_AGE);
    uint32_t *slot = &s->fwd[idx * 2U + (to_old ? 1U : 0U)];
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

static void gc_scan(Gc *g, AmObjHdr *h, bool in_old) {
    switch (h->kind_tag) {
        case AM_TAG_PAIR: {
            AmPairObj *p = (AmPairObj *)h;
            p->car = gc_evac(g, p->car, in_old);
            p->cdr = gc_evac(g, p->cdr, in_old);
            break;
        }
        case AM_TAG_VEC: {
            AmVal *e = am_vec_elems(h);
            uint32_t n = am_vec_count(h);
            for (uint32_t i = 0; i < n && g->err == 0; ++i) e[i] = gc_evac(g, e[i], in_old);
            break;
        }
        case AM_TAG_STRUCT: {
            AmStructObj *s = (AmStructObj *)h;
            AmVal *f = am_struct_fields(s);
            for (uint32_t i = 0; i < s->field_count && g->err == 0; ++i) f[i] = gc_evac(g, f[i], in_old);
            break;
        }
        default:
            break;
    }
}

static int gc_run(AmApp *app, AmVal root, bool major, AmVal *out) {
    Gc g;
    gc_setup(&g, app, major);
    app->gc_runs += 1U;
    AmVal r = gc_evac(&g, root, false);
    size_t ns = 0, os = g.old_base;
    while (g.err == 0 && (ns < g.nur->used || os < g.old->used)) {
        while (g.err == 0 && ns < g.nur->used) {
            AmObjHdr *h = (AmObjHdr *)(void *)(g.nur->base + ns);
            ns += am_obj_total_bytes(h);
            gc_scan(&g, h, false);
        }
        while (g.err == 0 && os < g.old->used) {
            AmObjHdr *h = (AmObjHdr *)(void *)(g.old->base + os);
            os += am_obj_total_bytes(h);
            gc_scan(&g, h, true);
        }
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
