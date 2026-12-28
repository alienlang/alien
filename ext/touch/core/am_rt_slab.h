/*
 * ext/touch/core/am_rt_slab.h -- Contiguous single-slab planner & app lifecycle.
 * Internal helper included exclusively by ext/touch/core/am_runtime.c.
 */
#ifndef ALIEN_TOUCH_RT_SLAB_H
#define ALIEN_TOUCH_RT_SLAB_H

/* ========================================================================= */
/* Slab plan (one contiguous zero-pointer-chasing layout)                    */
/* ========================================================================= */

#if defined(AM_WASM_OUTLINE_HELPERS) && (defined(__GNUC__) || defined(__clang__))
#define AM_WASM_NOINLINE __attribute__((noinline))
#else
#define AM_WASM_NOINLINE
#endif

#define AM_SLAB_ALIGN(n)     (((n) + 63U) & ~(size_t)63U)
#define AM_ARENA_SCRATCH_ID  ((uint8_t)AM_ARENA_COUNT)
#define AM_SLAB_POINTER      255U /* a plain buffer pointer, not an arena */

typedef struct {
    uint8_t *base; /* the AmApp at the start of the slab, or NULL to only add up sizes */
    size_t   off;  /* always a multiple of 64 */
} SlabCursor;

/* Take the next n bytes, and point the AmApp field at them when there is one. */
AM_SIZE_NOINLINE AM_WASM_NOINLINE static void slab_take(SlabCursor *c, size_t field, size_t n, uint8_t arena_id) {
    size_t off = c->off;
    c->off = AM_SLAB_ALIGN(off + n);
    if (c->base == NULL) return;
    uint8_t *p = c->base + off, *dst = c->base + field;
    if (arena_id == AM_SLAB_POINTER) am_memcpy(dst, &p, sizeof(p));
    else am_arena_init((AmArena *)(void *)dst, p, n, arena_id);
}

/* Computes the slab size and, when app != NULL, carves every buffer behind it.
 * cfg MUST be non-NULL and have already passed am_slab_config_valid(). The GC
 * packs two forwarding slots (nursery / old) per 8-byte source word, except the
 * old space, which only needs one. */
static size_t slab_plan(AmApp *app, const AmSlabConfig *cfg) {
    SlabCursor c = { (uint8_t *)app, AM_SLAB_ALIGN(sizeof(AmApp)) };
#define ARENA(f, n, id) slab_take(&c, offsetof(AmApp, f), n, id)
#define BUF(f, n) slab_take(&c, offsetof(AmApp, f), n, AM_SLAB_POINTER)
#define FWD(f, n, slots) BUF(f, (size_t)(n) / 8U * (slots) * sizeof(uint32_t))
#define CODE(i) (BUF(code[i].bc, cfg->bc_max_bytes), BUF(code[i].consts, (size_t)cfg->bc_max_consts * sizeof(AmVal)))
#define STRS(i) (BUF(code[i].strs, (size_t)cfg->bc_max_strs * sizeof(AmVal)), \
                 ARENA(code[i].str_arena, cfg->code_str_arena_bytes, AM_ARENA_CODE))
    ARENA(frame, cfg->frame_arena_bytes, AM_ARENA_FRAME);
    ARENA(nursery[0], cfg->state_nursery_bytes, AM_ARENA_STATE_0);
    ARENA(nursery[1], cfg->state_nursery_bytes, AM_ARENA_STATE_1);
    ARENA(old_gen[0], cfg->old_gen_bytes, AM_ARENA_OLD_0);
    ARENA(old_gen[1], cfg->old_gen_bytes, AM_ARENA_OLD_1);
    ARENA(scratch, cfg->layout_scratch_bytes, AM_ARENA_SCRATCH_ID);
    BUF(patch_buf, cfg->patch_buf_bytes);
    BUF(effect_buf, cfg->effect_buf_bytes);
    BUF(tree_buf[0], cfg->tree_snapshot_bytes);
    BUF(tree_buf[1], cfg->tree_snapshot_bytes);
    BUF(mmq_buf, cfg->mmq_buf_bytes);
    FWD(fwd_frame, cfg->frame_arena_bytes, 2U);
    FWD(fwd_nursery, cfg->state_nursery_bytes, 2U);
    FWD(fwd_old, cfg->old_gen_bytes, 1U);
    FWD(fwd_code[0], cfg->code_str_arena_bytes, 2U);
#ifndef AM_RT_AOT_ONLY
    FWD(fwd_code[1], cfg->code_str_arena_bytes, 2U);
    BUF(verify_scratch, cfg->bc_verify_scratch_bytes);
#endif
#ifndef ALIEN_TOUCH_RELEASE
    BUF(reload_buf, cfg->reload_amst_bytes);
#endif
    BUF(mcache, (size_t)cfg->mcache_slots * sizeof(AmMEntry));
    BUF(mcache_pool, cfg->mcache_pool_bytes);
#ifdef AM_RT_AOT_ONLY
    STRS(0);
    if (app != NULL) app->code[1].str_arena.arena_id = AM_ARENA_CODE;
#else
    BUF(vm_regs, (size_t)AM_VM_REG_WORDS * sizeof(AmVal));
    CODE(0); STRS(0); CODE(1); STRS(1);
#endif
#undef STRS
#undef CODE
#undef FWD
#undef BUF
#undef ARENA
    return c.off;
}

/* In a browser build, am_wasm_init exclusively passes one of the three
 * static tier configs (WIDGET/COMPACT/FEED), so pointer-identity validation
 * suffices and dead-strips the generic am_slab_config_valid() checks. */
static bool slab_cfg_ok(const AmSlabConfig *cfg) {
#ifdef AM_WASM_HAS_PROFILES
    return cfg == &AM_SLAB_WIDGET || cfg == &AM_SLAB_COMPACT || cfg == &AM_SLAB_FEED;
#else
    return am_slab_config_valid(cfg);
#endif
}

size_t am_app_required_bytes_for(const AmSlabConfig *cfg) {
    if (!slab_cfg_ok(cfg)) return 0;
    return slab_plan(NULL, cfg);
}

size_t am_app_required_bytes(void) {
    return slab_plan(NULL, &AM_SLAB_MAX);
}

static AmApp *app_init_in(uint32_t profile, void *mem, size_t len, uint32_t policy,
                          bool owns, AmFreeFn fr, const AmSlabConfig *cfg) {
    if (!am_profile_valid(profile)) return NULL;
    if (cfg == NULL || !slab_cfg_ok(cfg)) return NULL;
    if (mem == NULL || ((uintptr_t)mem & 15U) != 0U) return NULL;
    size_t need = slab_plan(NULL, cfg);
    if (len < need) return NULL;
    AmApp *app = (AmApp *)mem;
    am_memset(app, 0, sizeof(*app));
    app->cfg = *cfg;
    app->mcache_mask = cfg->mcache_slots - 1U;
    app->slab_bytes = need;
    (void)slab_plan(app, cfg);
    app->magic = AM_APP_MAGIC;
    app->profile = (uint8_t)profile;
    app->host_policy_mask = policy;
    app->owner_tid = am_current_tid();
    atomic_store(&app->busy, 0U);
    app->owns_slab = owns;
    app->slab = (uint8_t *)mem;
    app->slab_free = fr;
    am_memset(app->mcache, 0, (size_t)cfg->mcache_slots * sizeof(AmMEntry));
    for (uint32_t i = 0; i < 2U; ++i) am_memset(app->tree_buf[i], 0, sizeof(AmTreeHdr));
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
