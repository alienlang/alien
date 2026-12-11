/*
 * ext/touch/core/am_rt_slab.h -- Contiguous single-slab planner & app lifecycle.
 * Internal helper included exclusively by ext/touch/core/am_runtime.c.
 */
#ifndef ALIEN_TOUCH_RT_SLAB_H
#define ALIEN_TOUCH_RT_SLAB_H

/* ========================================================================= */
/* Slab plan (one contiguous zero-pointer-chasing layout)                    */
/* ========================================================================= */

#define AM_SLAB_ALIGN        64U
#define AM_ARENA_SCRATCH_ID  ((uint8_t)AM_ARENA_COUNT)

typedef struct {
    uint8_t *base;
    size_t   off;
} SlabCursor;

static uint8_t *slab_take(SlabCursor *c, size_t n) {
    size_t off = (c->off + (AM_SLAB_ALIGN - 1U)) & ~(size_t)(AM_SLAB_ALIGN - 1U);
    c->off = off + n;
    return c->base != NULL ? c->base + off : NULL;
}

/* Forwarding word counts derived from runtime arena sizes. The GC packs two
 * forwarding slots (nursery / old) per 8-byte source word, except the old
 * space which only needs one slot. */
static size_t fwd_pair_words(uint32_t arena_bytes) {
    return ((size_t)arena_bytes / 8U) * 2U;
}
static size_t fwd_single_words(uint32_t arena_bytes) {
    return (size_t)arena_bytes / 8U;
}

static void slab_take_arena(SlabCursor *c, AmArena *dst, size_t bytes, uint8_t id) {
    uint8_t *p = slab_take(c, bytes);
    if (dst != NULL) am_arena_init(dst, p, bytes, id);
}

#ifdef AM_RT_AOT_ONLY
static void slab_take_slot(SlabCursor *c, void **dst, size_t bytes) {
    uint8_t *p = slab_take(c, bytes);
    if (dst != NULL) *dst = p;
}
#endif

/* Computes the slab size and, when app != NULL, carves every buffer.
 * cfg MUST be non-NULL and have already passed am_slab_config_valid(). */
static size_t slab_plan(AmApp *app, uint8_t *base, const AmSlabConfig *cfg) {
    SlabCursor c;
    c.base = base;
    c.off = 0;
    (void)slab_take(&c, sizeof(AmApp));
    slab_take_arena(&c, app ? &app->frame : NULL, cfg->frame_arena_bytes, AM_ARENA_FRAME);
    for (uint32_t i = 0; i < 2U; ++i) {
        slab_take_arena(&c, app ? &app->nursery[i] : NULL, cfg->state_nursery_bytes,
                        (uint8_t)(AM_ARENA_STATE_0 + i));
    }
    for (uint32_t i = 0; i < 2U; ++i) {
        slab_take_arena(&c, app ? &app->old_gen[i] : NULL, cfg->old_gen_bytes,
                        (uint8_t)(AM_ARENA_OLD_0 + i));
    }
    slab_take_arena(&c, app ? &app->scratch : NULL, cfg->layout_scratch_bytes, AM_ARENA_SCRATCH_ID);
#ifdef AM_RT_AOT_ONLY
    slab_take_slot(&c, app ? (void **)&app->patch_buf : NULL, cfg->patch_buf_bytes);
    slab_take_slot(&c, app ? (void **)&app->effect_buf : NULL, cfg->effect_buf_bytes);
    for (uint32_t i = 0; i < 2U; ++i) {
        slab_take_slot(&c, app ? (void **)&app->tree_buf[i] : NULL, cfg->tree_snapshot_bytes);
    }
    slab_take_slot(&c, app ? (void **)&app->mmq_buf : NULL, cfg->mmq_buf_bytes);
    slab_take_slot(&c, app ? (void **)&app->fwd_frame : NULL, 4U * fwd_pair_words(cfg->frame_arena_bytes));
    slab_take_slot(&c, app ? (void **)&app->fwd_nursery : NULL, 4U * fwd_pair_words(cfg->state_nursery_bytes));
    slab_take_slot(&c, app ? (void **)&app->fwd_old : NULL, 4U * fwd_single_words(cfg->old_gen_bytes));
    slab_take_slot(&c, app ? (void **)&app->fwd_code[0] : NULL, 4U * fwd_pair_words(cfg->code_str_arena_bytes));
#ifndef ALIEN_TOUCH_RELEASE
    slab_take_slot(&c, app ? (void **)&app->reload_buf : NULL, cfg->reload_amst_bytes);
#endif
    slab_take_slot(&c, app ? (void **)&app->mcache : NULL, (size_t)cfg->mcache_slots * sizeof(AmMEntry));
    slab_take_slot(&c, app ? (void **)&app->mcache_pool : NULL, cfg->mcache_pool_bytes);
    slab_take_slot(&c, app ? (void **)&app->code[0].strs : NULL, (size_t)cfg->bc_max_strs * sizeof(AmVal));
    slab_take_arena(&c, app ? &app->code[0].str_arena : NULL, cfg->code_str_arena_bytes, AM_ARENA_CODE);
    if (app != NULL) app->code[1].str_arena.arena_id = AM_ARENA_CODE;
#else
    uint8_t *p = slab_take(&c, cfg->patch_buf_bytes);
    if (app != NULL) app->patch_buf = p;
    p = slab_take(&c, cfg->effect_buf_bytes);
    if (app != NULL) app->effect_buf = p;
    for (uint32_t i = 0; i < 2U; ++i) {
        p = slab_take(&c, cfg->tree_snapshot_bytes);
        if (app != NULL) app->tree_buf[i] = p;
    }
    p = slab_take(&c, cfg->mmq_buf_bytes);
    if (app != NULL) app->mmq_buf = p;
    p = slab_take(&c, 4U * fwd_pair_words(cfg->frame_arena_bytes));
    if (app != NULL) app->fwd_frame = (uint32_t *)(void *)p;
    p = slab_take(&c, 4U * fwd_pair_words(cfg->state_nursery_bytes));
    if (app != NULL) app->fwd_nursery = (uint32_t *)(void *)p;
    p = slab_take(&c, 4U * fwd_single_words(cfg->old_gen_bytes));
    if (app != NULL) app->fwd_old = (uint32_t *)(void *)p;
    for (uint32_t i = 0; i < 2U; ++i) {
        p = slab_take(&c, 4U * fwd_pair_words(cfg->code_str_arena_bytes));
        if (app != NULL) app->fwd_code[i] = (uint32_t *)(void *)p;
    }
    p = slab_take(&c, cfg->bc_verify_scratch_bytes);
    if (app != NULL) app->verify_scratch = p;
#ifndef ALIEN_TOUCH_RELEASE
    p = slab_take(&c, cfg->reload_amst_bytes);
    if (app != NULL) app->reload_buf = p;
#endif
    p = slab_take(&c, (size_t)cfg->mcache_slots * sizeof(AmMEntry));
    if (app != NULL) app->mcache = (AmMEntry *)(void *)p;
    p = slab_take(&c, cfg->mcache_pool_bytes);
    if (app != NULL) app->mcache_pool = p;
    p = slab_take(&c, (size_t)AM_VM_REG_WORDS * sizeof(AmVal));
    if (app != NULL) app->vm_regs = (AmVal *)(void *)p;
    for (uint32_t i = 0; i < 2U; ++i) {
        p = slab_take(&c, cfg->bc_max_bytes);
        if (app != NULL) app->code[i].bc = p;
        p = slab_take(&c, (size_t)cfg->bc_max_consts * sizeof(AmVal));
        if (app != NULL) app->code[i].consts = (AmVal *)(void *)p;
        p = slab_take(&c, (size_t)cfg->bc_max_strs * sizeof(AmVal));
        if (app != NULL) app->code[i].strs = (AmVal *)(void *)p;
        p = slab_take(&c, cfg->code_str_arena_bytes);
        if (app != NULL) am_arena_init(&app->code[i].str_arena, p,
                                       cfg->code_str_arena_bytes, AM_ARENA_CODE);
    }
#endif
    return (c.off + (AM_SLAB_ALIGN - 1U)) & ~(size_t)(AM_SLAB_ALIGN - 1U);
}

/* Under AM_WASM_AOT_ONLY, am_wasm_init exclusively passes one of the three
 * static tier configs (WIDGET/COMPACT/FEED), so pointer-identity validation
 * suffices and dead-strips the generic am_slab_config_valid() checks. */
static bool slab_cfg_ok(const AmSlabConfig *cfg) {
#ifdef AM_WASM_AOT_ONLY
    return cfg == &AM_SLAB_WIDGET || cfg == &AM_SLAB_COMPACT || cfg == &AM_SLAB_FEED;
#else
    return am_slab_config_valid(cfg);
#endif
}

size_t am_app_required_bytes_for(const AmSlabConfig *cfg) {
    if (!slab_cfg_ok(cfg)) return 0;
    return slab_plan(NULL, NULL, cfg);
}

size_t am_app_required_bytes(void) {
    return slab_plan(NULL, NULL, &AM_SLAB_MAX);
}

static AmApp *app_init_in(uint32_t profile, void *mem, size_t len, uint32_t policy,
                          bool owns, AmFreeFn fr, const AmSlabConfig *cfg) {
    if (!am_profile_valid(profile)) return NULL;
    if (cfg == NULL || !slab_cfg_ok(cfg)) return NULL;
    if (mem == NULL || ((uintptr_t)mem & 15U) != 0U) return NULL;
    size_t need = slab_plan(NULL, NULL, cfg);
    if (len < need) return NULL;
    AmApp *app = (AmApp *)mem;
    am_memset(app, 0, sizeof(*app));
    app->cfg = *cfg;
    app->mcache_mask = cfg->mcache_slots - 1U;
    app->slab_bytes = need;
    (void)slab_plan(app, (uint8_t *)mem, cfg);
    app->magic = AM_APP_MAGIC;
    app->profile = (uint8_t)profile;
    app->host_policy_mask = policy;
    app->owner_tid = am_current_tid();
    atomic_store(&app->busy, 0U);
    app->owns_slab = owns;
    app->slab = (uint8_t *)mem;
    app->slab_free = fr;
    am_memset(app->mcache, 0, (size_t)cfg->mcache_slots * sizeof(AmMEntry));
#ifdef AM_RT_AOT_ONLY
    for (uint32_t i = 0; i < 2U; ++i) {
        am_memset(app->tree_buf[i], 0, sizeof(AmTreeHdr));
    }
#else
    app->mcache_count = 0;
    app->mcache_pool_used = 0;
    app->mcache_env_gen = 0;
    for (uint32_t i = 0; i < 2U; ++i) {
        am_memset(app->tree_buf[i], 0, sizeof(AmTreeHdr));
        app->code[i].loaded = false;
    }
    app->committed_view_epoch = 0;
    app->committed_frame_seq = 0;
    app->committed_measure_env_gen = 0;
    app->turn_state = AM_TURN_IDLE;
#endif
    app->next_view_epoch = 1;
    app->committed_code_epoch = 1;
    app->committed_vp.scale = AM_SCALE_Q4_MIN;
    app->committed_state = AM_NIL;
    app->next_effect_id = 1;
    app->force_full_reset = true;
    app->next_token = 1;
    am_ctx_setup(app, &app->ctx, NULL);
    return app;
}

AmApp *am_app_create_in_buffer(uint32_t host_policy_mask, void *buf, size_t len) {
    return app_init_in(AM_PROFILE_LEGACY_V1, buf, len, host_policy_mask, false, NULL, &AM_SLAB_MAX);
}

AmApp *am_app_init_with_config_profile(uint32_t profile, uint32_t host_policy_mask,
                                       void *slab, size_t slab_bytes,
                                       const AmSlabConfig *cfg) {
    return app_init_in(profile, slab, slab_bytes, host_policy_mask, false, NULL, cfg);
}

AmApp *am_app_init_with_config(uint32_t host_policy_mask, void *slab, size_t slab_bytes,
                               const AmSlabConfig *cfg) {
    return app_init_in(AM_PROFILE_LEGACY_V1, slab, slab_bytes, host_policy_mask, false, NULL, cfg);
}

AmApp *am_app_create(uint32_t host_policy_mask) {
    return am_app_create_with_config(host_policy_mask, &AM_SLAB_MAX);
}

AmApp *am_app_create_with_config_profile(uint32_t profile, uint32_t host_policy_mask,
                                         const AmSlabConfig *cfg) {
    if (!am_profile_valid(profile)) return NULL;
    AmAllocFn a = g_alloc_fn;
    AmFreeFn f = g_free_fn;
    if (a == NULL || f == NULL) return NULL;
    size_t need = am_app_required_bytes_for(cfg);
    if (need == 0U) return NULL;
    void *mem = a(need);
    if (mem == NULL) return NULL;
    AmApp *app = app_init_in(profile, mem, need, host_policy_mask, true, f, cfg);
    if (app == NULL) f(mem);
    return app;
}

AmApp *am_app_create_with_config(uint32_t host_policy_mask, const AmSlabConfig *cfg) {
    return am_app_create_with_config_profile(AM_PROFILE_LEGACY_V1, host_policy_mask, cfg);
}

uint32_t am_app_profile(const AmApp *app) {
    return (app != NULL && app->magic == AM_APP_MAGIC) ? (uint32_t)app->profile : 0U;
}

void am_app_destroy(AmApp *app) {
    if (app == NULL || app->magic != AM_APP_MAGIC) return;
#if defined(__wasm__) && !defined(__wasm_atomics__)
    if (atomic_load_explicit(&app->busy, memory_order_relaxed) != 0U) return;
#else
    if (app->owner_tid != am_current_tid()) return;
    if (atomic_load(&app->busy) != 0U) return;
#endif
    app->magic = 0;
#ifndef AM_WASM_AOT_ONLY
    if (app->owns_slab && app->slab_free != NULL) app->slab_free(app->slab);
#endif
}


#endif /* ALIEN_TOUCH_RT_SLAB_H */
