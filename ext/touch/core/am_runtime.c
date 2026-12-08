/*
 * ext/touch/core/am_runtime.c -- AlienTouch core runtime (TOUCH 3, 4.3):
 * slab allocation, owner-thread + atomic busy admission, engine dispatch
 * (AMBC VM or AOT vtable), AMEV event admission, transitive two-space GC
 * (state_nursery[2] + old_gen[2]), and the dual-epoch transactional FSM
 *
 *     IDLE -> MEASURE_PENDING(token, round, measure_env_gen)
 *          -> PATCH_PENDING(token) -> commit / abort -> IDLE
 *
 * GC model (side forwarding tables, every source space stays read-only):
 *  - Minor step: Cheney evacuation of the staged State from the frame arena,
 *    the committed nursery and the code string arenas into
 *    nursery[1 - state_active]. Objects with age >= 4 or AM_OBJ_FLAG_FROZEN
 *    are promoted together with their full transitive closure above the
 *    saved old_gen[old_active] watermark (restored verbatim on abort / OOM).
 *    Each source object has at most one nursery copy and one old-gen copy,
 *    so old-gen copies only ever reference old-gen copies.
 *  - Major step (old_gen[old_active] > 80% after the minor attempt, or the
 *    minor attempt ran out of space): the minor result is discarded and the
 *    graph is re-evacuated with every reachable committed old-gen object
 *    copied into old_gen[1 - old_active]; fails closed with AM_ERR_OOM when
 *    the compacted space still exceeds 80%. compacted => state_changed.
 *
 * Freestanding: no libc headers unless AM_HOST_ALLOC (hosted calloc/free
 * default allocator) is enabled.
 */
#include "am_runtime.h"
#include <stdatomic.h>

#if defined(__aarch64__) || defined(_M_ARM64) || defined(__x86_64__)
_Static_assert(offsetof(AmExecCtx, arena) == 8U, "AmExecCtx.arena offset changed (sync aot_arm64_stubs.aln)");
_Static_assert(offsetof(AmExecCtx, spaces) == 16U, "AmExecCtx.spaces offset changed (sync aot_arm64_stubs.aln)");
_Static_assert(offsetof(AmExecCtx, nspaces) == 80U, "AmExecCtx.nspaces offset changed (sync aot_arm64_stubs.aln)");
_Static_assert(offsetof(AmExecCtx, depth) == 84U, "AmExecCtx.depth offset changed (sync aot_arm64_mir.aln)");
_Static_assert(offsetof(AmExecCtx, fuel) == 88U, "AmExecCtx.fuel offset changed (sync aot_arm64_mir.aln)");
_Static_assert(offsetof(AmExecCtx, work) == 96U, "AmExecCtx.work offset changed (sync aot_arm64_stubs.aln)");
_Static_assert(offsetof(AmExecCtx, trap) == 108U, "AmExecCtx.trap offset changed (sync aot_arm64_mir.aln)");
_Static_assert(offsetof(AmArena, base) == 0U, "AmArena.base offset changed (sync aot_arm64_stubs.aln)");
_Static_assert(offsetof(AmArena, cap) == 8U, "AmArena.cap offset changed (sync aot_arm64_stubs.aln)");
_Static_assert(offsetof(AmArena, used) == 16U, "AmArena.used offset changed (sync aot_arm64_stubs.aln)");
_Static_assert(offsetof(AmArena, arena_id) == 24U, "AmArena.arena_id offset changed (sync aot_arm64_stubs.aln)");
#endif

#if !defined(AM_HOST_ALLOC) && !defined(AM_NO_HOST_ALLOC) && defined(__STDC_HOSTED__) && (!defined(__wasm__) || defined(__EMSCRIPTEN__))
#if __STDC_HOSTED__
#define AM_HOST_ALLOC 1
#endif
#endif

#ifdef AM_HOST_ALLOC
#include <stdlib.h>
#endif

/* AOT-only build flag that collapses the slab plan and the engine dispatch
 * tables to the AOT subset. Set by ALIEN_TOUCH_AOT_ONLY (native hosts) or by
 * AM_WASM_AOT_ONLY (ext/touch/web/am_wasm_aot_exports.c). The combined macro
 * keeps the rest of this file from depending on a specific host flag. */
#if defined(ALIEN_TOUCH_AOT_ONLY) || defined(AM_WASM_AOT_ONLY)
#define AM_RT_AOT_ONLY 1
#endif

/* ========================================================================= */
/* Thread identity and pluggable slab allocator                              */
/* ========================================================================= */

static _Thread_local uint8_t am_tid_anchor;

uintptr_t am_current_tid(void) {
    return (uintptr_t)(void *)&am_tid_anchor;
}

#ifdef AM_HOST_ALLOC
static void *am_host_calloc(size_t bytes) { return calloc(1, bytes); }
static void  am_host_free(void *p) { free(p); }
#define AM_DEFAULT_ALLOC am_host_calloc
#define AM_DEFAULT_FREE  am_host_free
#else
#define AM_DEFAULT_ALLOC NULL
#define AM_DEFAULT_FREE  NULL
#endif

static AmAllocFn g_alloc_fn = AM_DEFAULT_ALLOC;
static AmFreeFn  g_free_fn = AM_DEFAULT_FREE;

void am_set_allocator(AmAllocFn alloc_fn, AmFreeFn free_fn) {
    if (alloc_fn == NULL || free_fn == NULL) {
        g_alloc_fn = AM_DEFAULT_ALLOC;
        g_free_fn = AM_DEFAULT_FREE;
        return;
    }
    g_alloc_fn = alloc_fn;
    g_free_fn = free_fn;
}

/* ========================================================================= */
/* Slab tier presets and validation (feat-compact-slab)                      */
/*                                                                           */
/* Four self-contained freestanding presets:                                 */
/*   AM_SLAB_WIDGET   <1 MiB   widgets, App Clips, and wasm32 embeds         */
/*   AM_SLAB_COMPACT  <4 MiB   simple control-surface apps (counter, forms)  */
/*   AM_SLAB_FEED     <8 MiB   virtualized feeds up to 2^24 logical rows     */
/*   AM_SLAB_MAX     ~114 MiB  historical worst-case (matches am_app_required_bytes) */
/*                                                                           */
/* Every field MUST respect am_slab_config_valid(): non-zero, <= historical  */
/* protocol worst-case, mcache_slots a power of two, max_entries < slots.    */
/* ========================================================================= */

/* Historical worst-case: identical to the compile-time constants used by the
 * pre-compact-slab am_app_required_bytes() and am_app_create() paths, so any
 * host that passes &AM_SLAB_MAX is byte-for-byte compatible with the legacy
 * 120 MiB slab plan. Do NOT change these without bumping the derived caches. */
const AmSlabConfig AM_SLAB_MAX = {
    .frame_arena_bytes       = AM_FRAME_ARENA_BYTES,
    .state_nursery_bytes     = AM_STATE_NURSERY_BYTES,
    .old_gen_bytes           = AM_OLD_GEN_BYTES,
    .layout_scratch_bytes    = AM_LAYOUT_SCRATCH_BYTES,
    .patch_buf_bytes         = AM_PATCH_BUF_BYTES,
    .effect_buf_bytes        = AM_EFFECT_BUF_BYTES,
    .tree_snapshot_bytes     = AM_TREE_SNAPSHOT_BYTES,
    .mmq_buf_bytes           = AM_MMQ_BUF_BYTES,
    .mcache_slots            = AM_MCACHE_SLOTS,
    .mcache_max_entries      = AM_MCACHE_MAX_ENTRIES,
    .mcache_pool_bytes       = AM_MCACHE_POOL_BYTES,
    .reload_amst_bytes       = AM_RELOAD_AMST_BYTES,
    .bc_max_bytes            = AM_BC_MAX_BYTES,
    .bc_max_consts           = AM_BC_MAX_CONSTS,
    .bc_max_strs             = AM_BC_MAX_STRS,
    .code_str_arena_bytes    = AM_CODE_STR_ARENA_BYTES,
    .bc_verify_scratch_bytes = AM_BC_VERIFY_SCRATCH,
};

/* WIDGET tier: frozen <1 MiB preset (ALIEN-UI-DESIGN §3.1) sized for embedded
 * web islands, SDUI widgets, and App Clips (908,096 B LP64 release / 940,864 B
 * LP64 dev; 22/23 fresh-instance wasm32 pages with 256 KiB stack). Passes the
 * full counter.ambc Wave 1B suite with byte-identical AMBP output. */
const AmSlabConfig AM_SLAB_WIDGET = {
    .frame_arena_bytes       = 32U   * 1024U,
    .state_nursery_bytes     = 16U   * 1024U,
    .old_gen_bytes           = 32U   * 1024U,
    .layout_scratch_bytes    = 32U   * 1024U,
    .patch_buf_bytes         = 32U   * 1024U,
    .effect_buf_bytes        = 12U   * 1024U,
    .tree_snapshot_bytes     = 24U   * 1024U, /* 8-byte aligned */
    .mmq_buf_bytes           = 16U   * 1024U,
    .mcache_slots            = 128U,          /* power of two */
    .mcache_max_entries      = 64U,           /* < mcache_slots */
    .mcache_pool_bytes       = 16U   * 1024U,
    .reload_amst_bytes       = 32U   * 1024U, /* ignored in RELEASE */
    .bc_max_bytes            = 32U   * 1024U,
    .bc_max_consts           = 512U,
    .bc_max_strs             = 512U,
    .code_str_arena_bytes    = 32U   * 1024U,
    .bc_verify_scratch_bytes = 4U    * 1024U,
};

/* COMPACT tier: targeted at zero-list / low-widget control surfaces. Sized to
 * stay <4 MiB while still passing the full counter.ambc Wave 1B suite with
 * identical AMBP output. */
const AmSlabConfig AM_SLAB_COMPACT = {
    .frame_arena_bytes       = 128U  * 1024U,
    .state_nursery_bytes     = 64U   * 1024U,
    .old_gen_bytes           = 128U  * 1024U,
    .layout_scratch_bytes    = 128U  * 1024U,
    .patch_buf_bytes         = 64U   * 1024U,
    .effect_buf_bytes        = 16U   * 1024U,
    .tree_snapshot_bytes     = 96U   * 1024U,
    .mmq_buf_bytes           = 64U   * 1024U,
    .mcache_slots            = 512U,
    .mcache_max_entries      = 256U,
    .mcache_pool_bytes       = 64U   * 1024U,
    .reload_amst_bytes       = 128U  * 1024U,
    .bc_max_bytes            = 128U  * 1024U,
    .bc_max_consts           = 2048U,
    .bc_max_strs             = 2048U,
    .code_str_arena_bytes    = 256U  * 1024U,
    .bc_verify_scratch_bytes = 32U   * 1024U,
};

/* FEED tier: targeted at virtualized lists up to AM_MAX_LAZY_TOTAL (2^24).
 * The tree only ever materializes the visible window + overscan (<=
 * AM_MAX_LAZY_ROWS = 256 rows), so tree_snapshot and old_gen budgets scale
 * with VISIBLE rows, not total rows; 384 KiB of tree_snapshot holds ~2,600
 * AmTNode records with props/binds, comfortably above the 256-row ceiling
 * even with deep per-row sub-trees. Sized to stay <8 MiB on the 10,000-row
 * pulse_feed fixture with identical AMBP output. */
const AmSlabConfig AM_SLAB_FEED = {
    .frame_arena_bytes       = 256U  * 1024U,
    .state_nursery_bytes     = 256U  * 1024U,
    .old_gen_bytes           = 512U  * 1024U,
    .layout_scratch_bytes    = 384U  * 1024U,
    .patch_buf_bytes         = 192U  * 1024U,
    .effect_buf_bytes        = 32U   * 1024U,
    .tree_snapshot_bytes     = 384U  * 1024U,
    .mmq_buf_bytes           = 128U  * 1024U,
    .mcache_slots            = 2048U,
    .mcache_max_entries      = 1024U,
    .mcache_pool_bytes       = 128U  * 1024U,
    .reload_amst_bytes       = 384U  * 1024U,
    .bc_max_bytes            = 256U  * 1024U,
    .bc_max_consts           = 4096U,
    .bc_max_strs             = 4096U,
    .code_str_arena_bytes    = 256U  * 1024U,
    .bc_verify_scratch_bytes = 32U   * 1024U,
};

/* Fail-closed predicate on an AmSlabConfig: non-zero, within the historical
 * worst-case ceiling, mcache_slots a power of two, mcache_max_entries
 * strictly < mcache_slots. Invalid configs are refused by
 * am_app_init_with_config() / am_app_create_with_config(). */
bool am_slab_config_valid(const AmSlabConfig *cfg) {
    if (cfg == NULL) return false;
    if (cfg->frame_arena_bytes == 0U || cfg->frame_arena_bytes > AM_FRAME_ARENA_BYTES) return false;
    if (cfg->state_nursery_bytes == 0U || cfg->state_nursery_bytes > AM_STATE_NURSERY_BYTES) return false;
    if (cfg->old_gen_bytes == 0U || cfg->old_gen_bytes > AM_OLD_GEN_BYTES) return false;
    if (cfg->layout_scratch_bytes == 0U || cfg->layout_scratch_bytes > AM_LAYOUT_SCRATCH_BYTES) return false;
    if (cfg->patch_buf_bytes < AM_AMBP_HDR_SIZE || cfg->patch_buf_bytes > AM_PATCH_BUF_BYTES) return false;
    if (cfg->effect_buf_bytes < AM_AMEF_HDR_SIZE || cfg->effect_buf_bytes > AM_EFFECT_BUF_BYTES) return false;
    if (cfg->tree_snapshot_bytes < 64U + sizeof(AmTNode) ||
        cfg->tree_snapshot_bytes > AM_TREE_SNAPSHOT_BYTES ||
        (cfg->tree_snapshot_bytes & 7U) != 0U) return false;
    if (cfg->mmq_buf_bytes < AM_AMMQ_HDR_SIZE + 20U ||
        cfg->mmq_buf_bytes > AM_MMQ_BUF_BYTES) return false;
    if (cfg->mcache_slots == 0U || cfg->mcache_slots > AM_MCACHE_SLOTS) return false;
    if ((cfg->mcache_slots & (cfg->mcache_slots - 1U)) != 0U) return false;
    if (cfg->mcache_max_entries == 0U || cfg->mcache_max_entries >= cfg->mcache_slots) return false;
    if (cfg->mcache_pool_bytes == 0U || cfg->mcache_pool_bytes > AM_MCACHE_POOL_BYTES) return false;
#ifndef ALIEN_TOUCH_RELEASE
    if (cfg->reload_amst_bytes == 0U || cfg->reload_amst_bytes > AM_RELOAD_AMST_BYTES) return false;
#endif
    if (cfg->bc_max_bytes < (uint32_t)AM_AMBC_HDR_SIZE + AM_BC_SHA256_BYTES ||
        cfg->bc_max_bytes > AM_BC_MAX_BYTES) return false;
    if (cfg->bc_max_consts == 0U || cfg->bc_max_consts > AM_BC_MAX_CONSTS) return false;
    if (cfg->bc_max_strs == 0U || cfg->bc_max_strs > AM_BC_MAX_STRS) return false;
    if (cfg->code_str_arena_bytes == 0U ||
        cfg->code_str_arena_bytes > AM_CODE_STR_ARENA_BYTES) return false;
    if (cfg->bc_verify_scratch_bytes == 0U ||
        cfg->bc_verify_scratch_bytes > AM_BC_VERIFY_SCRATCH) return false;
    return true;
}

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

/* Computes the slab size and, when app != NULL, carves every buffer.
 * cfg MUST be non-NULL and have already passed am_slab_config_valid(). */
static size_t slab_plan(AmApp *app, uint8_t *base, const AmSlabConfig *cfg) {
    SlabCursor c;
    c.base = base;
    c.off = 0;
    (void)slab_take(&c, sizeof(AmApp));
    uint8_t *p = slab_take(&c, cfg->frame_arena_bytes);
    if (app != NULL) am_arena_init(&app->frame, p, cfg->frame_arena_bytes, AM_ARENA_FRAME);
    for (uint32_t i = 0; i < 2U; ++i) {
        p = slab_take(&c, cfg->state_nursery_bytes);
        if (app != NULL) am_arena_init(&app->nursery[i], p, cfg->state_nursery_bytes,
                                       (uint8_t)(AM_ARENA_STATE_0 + i));
    }
    for (uint32_t i = 0; i < 2U; ++i) {
        p = slab_take(&c, cfg->old_gen_bytes);
        if (app != NULL) am_arena_init(&app->old_gen[i], p, cfg->old_gen_bytes,
                                       (uint8_t)(AM_ARENA_OLD_0 + i));
    }
    p = slab_take(&c, cfg->layout_scratch_bytes);
    if (app != NULL) am_arena_init(&app->scratch, p, cfg->layout_scratch_bytes, AM_ARENA_SCRATCH_ID);
    p = slab_take(&c, cfg->patch_buf_bytes);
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
    /* AOT-only builds (ALIEN_TOUCH_AOT_ONLY / AM_WASM_AOT_ONLY) never load an
     * AMBC module, never run the VM interpreter, and never reload into slot 1,
     * so vm_regs / verify_scratch / per-slot bc,consts / slot 1 strs & str_arena
     * & fwd_code[1] are all unused. Skipping them in the slab plan cuts the
     * WIDGET tier under -DALIEN_TOUCH_AOT_ONLY to <= 520 KiB (>= 42% smaller
     * than the 908,096 B -DALIEN_TOUCH_RELEASE baseline); the surviving slot 0
     * strs + str_arena are the AOT-interned literal pool. */
    for (uint32_t i = 0; i < 2U; ++i) {
#ifdef AM_RT_AOT_ONLY
        if (i == 1U) {
            if (app != NULL) app->fwd_code[i] = NULL;
            continue;
        }
#endif
        p = slab_take(&c, 4U * fwd_pair_words(cfg->code_str_arena_bytes));
        if (app != NULL) app->fwd_code[i] = (uint32_t *)(void *)p;
    }
#ifdef AM_RT_AOT_ONLY
    if (app != NULL) app->verify_scratch = NULL;
#else
    p = slab_take(&c, cfg->bc_verify_scratch_bytes);
    if (app != NULL) app->verify_scratch = p;
#endif
#ifndef ALIEN_TOUCH_RELEASE
    p = slab_take(&c, cfg->reload_amst_bytes);
    if (app != NULL) app->reload_buf = p;
#endif
    p = slab_take(&c, (size_t)cfg->mcache_slots * sizeof(AmMEntry));
    if (app != NULL) app->mcache = (AmMEntry *)(void *)p;
    p = slab_take(&c, cfg->mcache_pool_bytes);
    if (app != NULL) app->mcache_pool = p;
#ifdef AM_RT_AOT_ONLY
    if (app != NULL) app->vm_regs = NULL;
#else
    p = slab_take(&c, (size_t)AM_VM_REG_WORDS * sizeof(AmVal));
    if (app != NULL) app->vm_regs = (AmVal *)(void *)p;
#endif
    for (uint32_t i = 0; i < 2U; ++i) {
#ifdef AM_RT_AOT_ONLY
        /* Slot 0 keeps strs + str_arena for am_rt_const_str interning; slot 1
         * is never loaded in AOT-only, so neither its bc/consts/strs nor its
         * code str_arena are needed. The AmCodeSlot's str_arena struct still
         * exists in-struct, but we zero-init it below so gc_add_src can skip
         * the empty arena cleanly (its ->used == 0 and ->base == NULL). */
        if (app != NULL) {
            app->code[i].bc = NULL;
            app->code[i].consts = NULL;
        }
        if (i == 1U) {
            if (app != NULL) {
                app->code[i].strs = NULL;
                am_memset(&app->code[i].str_arena, 0, sizeof(app->code[i].str_arena));
                app->code[i].str_arena.arena_id = AM_ARENA_CODE;
            }
            continue;
        }
        p = slab_take(&c, (size_t)cfg->bc_max_strs * sizeof(AmVal));
        if (app != NULL) app->code[i].strs = (AmVal *)(void *)p;
        p = slab_take(&c, cfg->code_str_arena_bytes);
        if (app != NULL) am_arena_init(&app->code[i].str_arena, p,
                                       cfg->code_str_arena_bytes, AM_ARENA_CODE);
#else
        p = slab_take(&c, cfg->bc_max_bytes);
        if (app != NULL) app->code[i].bc = p;
        p = slab_take(&c, (size_t)cfg->bc_max_consts * sizeof(AmVal));
        if (app != NULL) app->code[i].consts = (AmVal *)(void *)p;
        p = slab_take(&c, (size_t)cfg->bc_max_strs * sizeof(AmVal));
        if (app != NULL) app->code[i].strs = (AmVal *)(void *)p;
        p = slab_take(&c, cfg->code_str_arena_bytes);
        if (app != NULL) am_arena_init(&app->code[i].str_arena, p,
                                       cfg->code_str_arena_bytes, AM_ARENA_CODE);
#endif
    }
    return (c.off + (AM_SLAB_ALIGN - 1U)) & ~(size_t)(AM_SLAB_ALIGN - 1U);
}

size_t am_app_required_bytes_for(const AmSlabConfig *cfg) {
    if (!am_slab_config_valid(cfg)) return 0;
    return slab_plan(NULL, NULL, cfg);
}

size_t am_app_required_bytes(void) {
    return slab_plan(NULL, NULL, &AM_SLAB_MAX);
}

static AmApp *app_init_in(uint32_t profile, void *mem, size_t len, uint32_t policy,
                          bool owns, AmFreeFn fr, const AmSlabConfig *cfg) {
    if (!am_profile_valid(profile)) return NULL;
    if (cfg == NULL || !am_slab_config_valid(cfg)) return NULL;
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
    app->mcache_count = 0;
    app->mcache_pool_used = 0;
    app->mcache_env_gen = 0;
    for (uint32_t i = 0; i < 2U; ++i) {
        am_memset(app->tree_buf[i], 0, sizeof(AmTreeHdr));
        app->code[i].loaded = false;
    }
    app->committed_view_epoch = 0;
    app->next_view_epoch = 1;
    app->committed_code_epoch = 1;
    app->committed_frame_seq = 0;
    app->committed_measure_env_gen = 0;
    app->committed_vp.scale = AM_SCALE_Q4_MIN;
    app->committed_state = AM_NIL;
    app->next_effect_id = 1;
    app->force_full_reset = true;
    app->next_token = 1;
    app->turn_state = AM_TURN_IDLE;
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
    if (app->owner_tid != am_current_tid()) return;
    if (atomic_load(&app->busy) != 0U) return;
    app->magic = 0;
    if (app->owns_slab && app->slab_free != NULL) app->slab_free(app->slab);
}

/* ========================================================================= */
/* Admission guards                                                          */
/* ========================================================================= */

int am_app_enter(AmApp *app) {
    if (app == NULL || app->magic != AM_APP_MAGIC) return AM_ERR_INVALID;
    if (app->owner_tid != am_current_tid()) return AM_ERR_WRONG_THREAD;
    uint32_t expect = 0;
    if (!atomic_compare_exchange_strong(&app->busy, &expect, 1U)) return AM_ERR_BUSY;
    return AM_OK;
}

void am_app_leave(AmApp *app) {
    atomic_store(&app->busy, 0U);
}

int am_app_guard_turn(AmApp *app) {
    if (app->turn_state != AM_TURN_IDLE) return AM_ERR_PENDING;
    if (app->unacked_effects) return AM_ERR_EFFECTS_PENDING;
    return AM_OK;
}

/* ========================================================================= */
/* Execution context and engine dispatch                                     */
/*                                                                           */
/* INVARIANT (Opus M-5): every engine entrypoint (am_engine_init / update /  */
/* view / render_row / migrate) runs with ctx->arena == &app->frame, so the  */
/* AMBC VM's rt_alloc() and every AOT `am_rt_mk_*` call allocate ONLY into   */
/* the per-turn frame arena. No live engine code may allocate into a         */
/* nursery, old_gen or code str_arena: those are read-only sources for GC    */
/* evacuation (see gc_setup() below); writing into them would both relocate  */
/* the committed heap underneath live AmVal pointers AND silently defeat the */
/* two-space transactional GC's rollback guarantee. am_ctx_setup() and       */
/* ctx_use_staged() are the ONLY writers that set ctx->arena, and both set   */
/* it to &app->frame; am_amst_decode_direct/amstval are called under the    */
/* same invariant from am_reload.c (see am_ctx_setup call before every       */
/* am_amst_decode_* in am_reload.c), so the frame-arena guard below is a    */
/* fail-closed defense-in-depth check for every engine dispatch.             */
/* ========================================================================= */

void am_ctx_setup(AmApp *app, AmExecCtx *ctx, AmCodeSlot *slot) {
    ctx->app = app;
    ctx->arena = &app->frame;
    uint32_t n = 0;
    ctx->spaces[n++] = &app->frame;
    ctx->spaces[n++] = &app->nursery[app->state_active];
    ctx->spaces[n++] = &app->old_gen[app->old_active];
    if (slot != NULL && slot->loaded) ctx->spaces[n++] = &slot->str_arena;
    ctx->nspaces = n;
    ctx->cap_mask = slot != NULL ? (slot->cap_mask & app->host_policy_mask) : 0U;
}

/* Fail-closed check: every engine entrypoint MUST see ctx->arena set to the
 * per-turn frame arena. An external caller that somehow re-pointed ctx->arena
 * at a nursery / old / code arena (none exist in-tree today) would cause
 * rt_alloc and am_rt_mk_* to clobber the committed heap underneath live
 * AmVal pointers. Returns AM_ERR_INVALID without executing any user code. */
static int engine_frame_arena_ok(const AmApp *app, const AmExecCtx *ctx) {
    return (ctx != NULL && ctx->arena == &app->frame &&
            ctx->arena->arena_id == AM_ARENA_FRAME) ? AM_OK : AM_ERR_INVALID;
}

/* Post-staging spaces: frame + staged nursery / old space + staged code. */
static void ctx_use_staged(AmApp *app) {
    AmTurn *t = &app->turn;
    AmExecCtx *ctx = &app->ctx;
    AmCodeSlot *slot = &app->code[t->staged_code_slot];
    uint32_t sn = t->state_changed ? 1U - app->state_active : app->state_active;
    uint32_t so = t->compacted ? 1U - app->old_active : app->old_active;
    uint32_t n = 0;
    ctx->arena = &app->frame;
    ctx->spaces[n++] = &app->frame;
    ctx->spaces[n++] = &app->nursery[sn];
    ctx->spaces[n++] = &app->old_gen[so];
    if (slot->loaded) ctx->spaces[n++] = &slot->str_arena;
    ctx->nspaces = n;
    ctx->cap_mask = slot->cap_mask & app->host_policy_mask;
}

static int engine_ret(AmExecCtx *ctx, int rc) {
    ctx->depth = 0;
    if (rc == AM_OK && ctx->trap != 0) return ctx->trap;
    if (rc > 0) return AM_ERR_INVALID;
    return rc;
}

bool am_engine_has_render_row(const AmCodeSlot *slot) {
    if (!slot->loaded) return false;
    if (slot->is_aot) return slot->aot->fn_render_row != NULL;
    return slot->hdr.entry_render_row != AM_BC_ENTRY_ABSENT;
}

int am_engine_init(AmApp *app, AmCodeSlot *slot, AmVal *out) {
    if (!slot->loaded) return AM_ERR_INVALID;
    AmExecCtx *ctx = &app->ctx;
    *out = AM_NIL;
    int fa = engine_frame_arena_ok(app, ctx);
    if (fa != AM_OK) return fa;
    if (slot->is_aot) return engine_ret(ctx, slot->aot->fn_init(ctx, out));
#ifdef AM_RT_AOT_ONLY
    return AM_ERR_INVALID;
#else
    return engine_ret(ctx, am_vm_invoke(app, slot, ctx, slot->hdr.entry_init, NULL, 0, out));
#endif
}

int am_engine_update(AmApp *app, AmCodeSlot *slot, AmVal state, AmVal ev, AmVal *out) {
    if (!slot->loaded) return AM_ERR_INVALID;
    AmExecCtx *ctx = &app->ctx;
    *out = AM_NIL;
    int fa = engine_frame_arena_ok(app, ctx);
    if (fa != AM_OK) return fa;
    if (slot->is_aot) return engine_ret(ctx, slot->aot->fn_update(ctx, state, ev, out));
#ifdef AM_RT_AOT_ONLY
    (void)state; (void)ev;
    return AM_ERR_INVALID;
#else
    AmVal args[2] = { state, ev };
    return engine_ret(ctx, am_vm_invoke(app, slot, ctx, slot->hdr.entry_update, args, 2, out));
#endif
}

int am_engine_view(AmApp *app, AmCodeSlot *slot, AmVal state, AmVal *out) {
    if (!slot->loaded) return AM_ERR_INVALID;
    AmExecCtx *ctx = &app->ctx;
    *out = AM_NIL;
    int fa = engine_frame_arena_ok(app, ctx);
    if (fa != AM_OK) return fa;
    if (slot->is_aot) return engine_ret(ctx, slot->aot->fn_view(ctx, state, out));
#ifdef AM_RT_AOT_ONLY
    (void)state;
    return AM_ERR_INVALID;
#else
    AmVal args[1] = { state };
    return engine_ret(ctx, am_vm_invoke(app, slot, ctx, slot->hdr.entry_view, args, 1, out));
#endif
}

int am_engine_render_row(AmApp *app, AmCodeSlot *slot, AmVal state, uint32_t list_id,
                         uint32_t idx, AmVal *out) {
    if (!am_engine_has_render_row(slot)) return AM_ERR_NO_ROW_RENDERER;
    AmExecCtx *ctx = &app->ctx;
    *out = AM_NIL;
    int fa = engine_frame_arena_ok(app, ctx);
    if (fa != AM_OK) return fa;
    int rc;
    if (slot->is_aot) {
        rc = engine_ret(ctx, slot->aot->fn_render_row(ctx, state, (int64_t)list_id, (int64_t)idx, out));
    } else {
#ifdef AM_RT_AOT_ONLY
        (void)state; (void)list_id; (void)idx;
        return AM_ERR_INVALID;
#else
        AmVal args[3] = { state, am_val_from_i59((int64_t)list_id), am_val_from_i59((int64_t)idx) };
        rc = engine_ret(ctx, am_vm_invoke(app, slot, ctx, slot->hdr.entry_render_row, args, 3, out));
#endif
    }
    if (rc == AM_OK && am_val_tag(*out) != AM_TAG_VNODE) rc = AM_ERR_INVALID;
    return rc;
}

int am_engine_migrate(AmApp *app, AmCodeSlot *slot, AmVal amst, AmVal hex, AmVal *out) {
    if (!slot->loaded) return AM_ERR_INVALID;
    AmExecCtx *ctx = &app->ctx;
    *out = AM_NIL;
    int fa = engine_frame_arena_ok(app, ctx);
    if (fa != AM_OK) return fa;
    if (slot->is_aot) {
        if (slot->aot->fn_migrate == NULL) return AM_ERR_SCHEMA_MISMATCH;
        return engine_ret(ctx, slot->aot->fn_migrate(ctx, amst, hex, out));
    }
#ifdef AM_RT_AOT_ONLY
    (void)amst; (void)hex;
    return AM_ERR_INVALID;
#else
    if (slot->hdr.entry_migrate == AM_BC_ENTRY_ABSENT) return AM_ERR_SCHEMA_MISMATCH;
    AmVal args[2] = { amst, hex };
    return engine_ret(ctx, am_vm_invoke(app, slot, ctx, slot->hdr.entry_migrate, args, 2, out));
#endif
}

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

/* ========================================================================= */
/* Turn lifecycle                                                            */
/* ========================================================================= */

int am_turn_begin(AmApp *app, AmTurnKind kind) {
    AmTurn *t = &app->turn;
    am_memset(t, 0, sizeof(*t));
    t->kind = kind;
    t->token = app->next_token++;
    if (app->next_token == 0U) app->next_token = 1U;
    t->staged_code_slot = app->code_active;
    t->staged_code_epoch = app->committed_code_epoch;
    t->staged_view_epoch = app->committed_view_epoch;
    t->staged_frame_seq = app->committed_frame_seq;
    t->measure_env_gen = app->committed_measure_env_gen;
    t->vp = app->committed_vp;
    t->staged_state = app->committed_state;
    t->view_root = AM_NIL;
    t->old_watermark = app->old_gen[app->old_active].used;
    t->staged_next_effect_id = app->next_effect_id;
    t->pending_async_count = app->pending_async_count;
    for (uint32_t i = 0; i < app->pending_async_count; ++i) t->pending_async[i] = app->pending_async[i];
    t->has_old_tree = app->has_tree;
    t->want_full_reset = app->force_full_reset || !app->has_tree;
    t->next_req_id = 1;
    am_arena_reset(&app->frame);
    am_arena_reset(&app->scratch);
    app->mreq_count = 0;
    app->mmq_len = 0;
    app->staged_effect_len = 0;
    AmExecCtx *ctx = &app->ctx;
    ctx->fuel = AM_MAX_FUEL_INSTR;
    ctx->work = AM_MAX_WORK_UNITS;
    ctx->depth = 0;
    ctx->trap = 0;
    am_ctx_setup(app, ctx, &app->code[t->staged_code_slot]);
    am_amef_begin(&t->ef, app->effect_buf, app->cfg.effect_buf_bytes);
    return AM_OK;
}

void am_turn_rollback(AmApp *app) {
    AmTurn *t = &app->turn;
    app->old_gen[app->old_active].used = t->old_watermark;
    if (t->compacted) am_arena_reset(&app->old_gen[1U - app->old_active]);
    am_arena_reset(&app->nursery[1U - app->state_active]);
    am_arena_reset(&app->frame);
    am_arena_reset(&app->scratch);
    if (t->staged_code_slot != app->code_active) app->code[t->staged_code_slot].loaded = false;
    app->mreq_count = 0;
    app->mmq_len = 0;
    app->staged_effect_len = 0;
    app->ctx.depth = 0;
    t->token = 0;
    t->state_changed = false;
    t->compacted = false;
    app->turn_state = AM_TURN_IDLE;
}

static void env_clear(AmPatchEnvelope *p, AmMeasureEnvelope *m) {
    if (p != NULL) am_memset(p, 0, sizeof(*p));
    if (m != NULL) am_memset(m, 0, sizeof(*m));
}

static int turn_stage_patch(AmApp *app, uint32_t patch_len, AmPatchEnvelope *out) {
    AmTurn *t = &app->turn;
    if (t->effect_count > 0U) {
        am_amef_finish(&t->ef, t->staged_code_epoch);
        app->staged_effect_len = t->ef.len;
    } else {
        app->staged_effect_len = 0;
    }
    app->turn_state = AM_TURN_PATCH;
    out->pending_token = t->token;
    out->code_epoch = t->staged_code_epoch;
    out->measure_env_gen = t->measure_env_gen;
    out->patch_bytes = app->patch_buf;
    out->patch_len = patch_len;
    out->consumed_count = t->consumed_count;
    out->consumed_async = app->consumed;
    out->committed_text_rev_count = t->text_rev_count;
    out->committed_text_revs = app->text_revs;
    out->committed_scroll_ack_count = t->scroll_ack_count;
    out->committed_scroll_acks = app->scroll_acks;
    return AM_STATUS_PATCH_PENDING;
}

int am_turn_pipeline(AmApp *app, AmPatchEnvelope *out_patch, AmMeasureEnvelope *out_measure) {
    AmTurn *t = &app->turn;
    int rc = am_layout_run(app);
    if (rc == AM_STATUS_MEASURE_PENDING) {
        app->turn_state = AM_TURN_MEASURE;
        out_measure->pending_token = t->token;
        out_measure->measure_env_gen = t->measure_env_gen;
        out_measure->round = (uint16_t)t->measure_round;
        out_measure->ammq_bytes = app->mmq_buf;
        out_measure->ammq_len = app->mmq_len;
        return AM_STATUS_MEASURE_PENDING;
    }
    if (rc != AM_OK) {
        am_turn_rollback(app);
        return rc < 0 ? rc : AM_ERR_INVALID;
    }
    int len = am_reconcile_emit(app);
    if (len < 0) {
        am_turn_rollback(app);
        return len;
    }
    /* next_tree and the patch are self-contained: reclaim the frame arena */
    am_arena_reset(&app->frame);
    return turn_stage_patch(app, (uint32_t)len, out_patch);
}

int am_turn_view_and_pipeline(AmApp *app, AmVal new_state, bool state_changed,
                              AmPatchEnvelope *out_patch, AmMeasureEnvelope *out_measure) {
    AmTurn *t = &app->turn;
    int rc;
    if (state_changed) {
        rc = am_gc_stage_state(app, new_state, &t->staged_state);
        if (rc != AM_OK) {
            am_turn_rollback(app);
            return rc;
        }
    } else {
        t->staged_state = app->committed_state;
        t->state_changed = false;
        t->compacted = false;
    }
    ctx_use_staged(app);
    rc = am_engine_view(app, &app->code[t->staged_code_slot], t->staged_state, &t->view_root);
    if (rc != AM_OK) {
        am_turn_rollback(app);
        return rc;
    }
    t->frame_mark = app->frame.used;
    t->fuel_mark = app->ctx.fuel;
    t->work_mark = app->ctx.work;
    return am_turn_pipeline(app, out_patch, out_measure);
}

/* ========================================================================= */
/* Event admission                                                           */
/* ========================================================================= */

int am_viewport_admit(AmApp *app, const AmEvRec *r) {
    AmTurn *t = &app->turn;
    uint32_t gen = r->aux_seq;
    /* Defense in depth for callers that hand in a record which never went
     * through am_amev_decode: every viewport dimension and inset stays in the
     * q4 size envelope so layout arithmetic cannot overflow (R15 H-1). */
    if (r->arg0 < AM_SCALE_Q4_MIN || r->arg0 > AM_SCALE_Q4_MAX ||
        r->arg1 < 0 || r->arg1 > AM_Q4_COORD_MAX || r->arg2 < 0 || r->arg2 > AM_Q4_COORD_MAX ||
        r->arg3 < 0 || r->arg3 > AM_Q4_COORD_MAX || r->arg4 < 0 || r->arg4 > AM_Q4_COORD_MAX) {
        return AM_ERR_INVALID;
    }
    int32_t scale = (int32_t)r->arg0;
    if (gen < t->measure_env_gen || (scale != t->vp.scale && gen <= t->measure_env_gen)) {
        return AM_ERR_MEASURE_ENV;
    }
    t->vp.scale = scale;
    t->vp.w = r->arg1;
    t->vp.h = r->arg2;
    t->vp.safe_top = r->arg3;
    t->vp.safe_bot = r->arg4;
    t->measure_env_gen = gen;
    return AM_OK;
}

/* Wave 3 §A.5.3 paired VIEWPORT(1)+INSETS(13) geometry admission and freshness
 * fence: validates bounds, generation >= 1 && < AM_ROLLOVER_LIMIT, monotonic
 * non-regression, and rejects reusing the same committed generation with any
 * changed viewport/inset/scale field. */
int am_insets_admit(AmApp *app, const AmEvRec *vp_rec, const AmEvRec *in_rec) {
    AmTurn *t = &app->turn;
    if (vp_rec == NULL || in_rec == NULL ||
        vp_rec->kind != AM_EV_VIEWPORT || in_rec->kind != AM_EV_INSETS) {
        return AM_ERR_INVALID;
    }
    if (vp_rec->arg0 < AM_SCALE_Q4_MIN || vp_rec->arg0 > AM_SCALE_Q4_MAX ||
        vp_rec->arg1 < 0 || vp_rec->arg1 > AM_Q4_COORD_MAX ||
        vp_rec->arg2 < 0 || vp_rec->arg2 > AM_Q4_COORD_MAX ||
        vp_rec->arg3 < 0 || vp_rec->arg3 > AM_Q4_COORD_MAX ||
        vp_rec->arg4 < 0 || vp_rec->arg4 > AM_Q4_COORD_MAX ||
        in_rec->arg1 < 0 || in_rec->arg1 > AM_Q4_COORD_MAX ||
        in_rec->arg2 < 0 || in_rec->arg2 > AM_Q4_COORD_MAX ||
        in_rec->arg3 < 0 || in_rec->arg3 > AM_Q4_COORD_MAX) {
        return AM_ERR_INVALID;
    }
    uint32_t gen = vp_rec->aux_seq;
    if (gen == 0U || gen >= AM_ROLLOVER_LIMIT || in_rec->aux_seq != gen ||
        in_rec->timestamp_ms != vp_rec->timestamp_ms) {
        return (gen == 0U || gen >= AM_ROLLOVER_LIMIT) ? AM_ERR_MEASURE_ENV : AM_ERR_INVALID;
    }
    int32_t scale = (int32_t)vp_rec->arg0;
    if (gen < t->measure_env_gen) return AM_ERR_MEASURE_ENV;
    if (app->has_tree && gen == t->measure_env_gen) {
        bool same = scale == t->vp.scale && vp_rec->arg1 == t->vp.w && vp_rec->arg2 == t->vp.h &&
                    vp_rec->arg3 == t->vp.safe_top && vp_rec->arg4 == t->vp.safe_bot &&
                    in_rec->arg1 == t->vp.safe_left && in_rec->arg2 == t->vp.safe_right &&
                    in_rec->arg3 == t->vp.keyboard_bot;
        if (!same) return AM_ERR_MEASURE_ENV;
    }
    t->vp.scale = scale;
    t->vp.w = vp_rec->arg1;
    t->vp.h = vp_rec->arg2;
    t->vp.safe_top = vp_rec->arg3;
    t->vp.safe_bot = vp_rec->arg4;
    t->vp.safe_left = in_rec->arg1;
    t->vp.safe_right = in_rec->arg2;
    t->vp.keyboard_bot = in_rec->arg3;
    t->measure_env_gen = gen;
    return AM_OK;
}

static uint32_t effect_cap_bit(uint32_t kind) {
    switch (kind) {
        case AM_EFF_TIMER:   return AM_CAP_TIMER;
        case AM_EFF_LOG:     return AM_CAP_LOG;
        case AM_EFF_HAPTIC:  return AM_CAP_HAPTIC;
        case AM_EFF_HTTP:    return AM_CAP_NET;
        case AM_EFF_STORAGE: return AM_CAP_STORAGE;
        case AM_EFF_NATIVE:  return AM_CAP_NATIVE;
        default:             return 0;
    }
}

static int add_effect(AmApp *app, AmVal e) {
    AmTurn *t = &app->turn;
    AmExecCtx *ctx = &app->ctx;
    AmCodeSlot *slot = &app->code[t->staged_code_slot];
    AmStructObj *so = (AmStructObj *)am_val_obj(ctx, e, AM_TAG_STRUCT);
    if (so == NULL || (so->type_tag >> 16) != AM_EFFECT_TYPE_ID || so->field_count != 1U) return AM_ERR_INVALID;
    uint32_t kind = so->type_tag & 0xFFFFU;
    if (!am_profile_effect_admitted((uint32_t)app->profile, kind)) return AM_ERR_INVALID;
    uint32_t cap = effect_cap_bit(kind);
    if (cap == 0U) return AM_ERR_INVALID;
    if ((slot->cap_mask & cap) == 0U || (app->host_policy_mask & cap) == 0U) return AM_ERR_CAP_DENIED;
    const uint8_t *s;
    uint32_t l;
    if (!am_val_get_str(ctx, am_struct_fields(so)[0], &s, &l) || l > AM_STR_MAX_BYTES) return AM_ERR_INVALID;
    if (kind == AM_EFF_NATIVE) {
        int frc = am_eff_native_validate_payload(s, l);
        if (frc != AM_OK) return frc;
    }
    if (t->staged_next_effect_id >= AM_ROLLOVER_LIMIT || t->staged_next_effect_id == 0U) return AM_ERR_EFFECT_CAP;
    bool tracks = kind == AM_EFF_TIMER || kind == AM_EFF_HTTP ||
                  kind == AM_EFF_STORAGE || kind == AM_EFF_NATIVE;
    if (tracks && t->pending_async_count >= AM_PENDING_ASYNC_MAX) return AM_ERR_EFFECT_CAP;
    if (app->profile == AM_PROFILE_UI_V1 &&
        (t->ef.len > t->ef.cap || 8U + l > t->ef.cap - t->ef.len)) {
        return AM_ERR_OOM;
    }
    uint32_t id = t->staged_next_effect_id;
    int rc = am_amef_add(&t->ef, id, (uint8_t)kind, s, l);
    if (rc != AM_OK) return rc;
    if (tracks) {
        AmAsyncSlot *ps = &t->pending_async[t->pending_async_count++];
        am_memset(ps, 0, sizeof(*ps));
        ps->kind = (uint8_t)(kind == AM_EFF_TIMER ? AM_EV_TIMER : AM_EV_EFFECT_RESULT);
        ps->id = id;
    }
    t->staged_next_effect_id += 1U;
    t->effect_count += 1U;
    return AM_OK;
}

static int collect_effects(AmApp *app, AmVal effs) {
    AmExecCtx *ctx = &app->ctx;
    if (effs == AM_NIL) return AM_OK;
    AmVal *el;
    uint32_t n;
    if (am_val_get_vec(ctx, effs, &el, &n)) {
        for (uint32_t i = 0; i < n; ++i) {
            int rc = add_effect(app, el[i]);
            if (rc != AM_OK) return rc;
        }
        return AM_OK;
    }
    AmVal cur = effs;
    while (cur != AM_NIL) {
        AmPairObj *p = (AmPairObj *)am_val_obj(ctx, cur, AM_TAG_PAIR);
        if (p == NULL) return AM_ERR_INVALID;
        int rc = add_effect(app, p->car);
        if (rc != AM_OK) return rc;
        cur = p->cdr;
    }
    return AM_OK;
}

/* update(state, ev) -> (new_state . effects), conformance-checked. */
static int run_update(AmApp *app, const AmEvRec *r, AmVal *state) {
    if (!am_profile_event_admitted((uint32_t)app->profile, (uint32_t)r->kind)) return AM_ERR_INVALID;
    AmTurn *t = &app->turn;
    AmExecCtx *ctx = &app->ctx;
    AmCodeSlot *slot = &app->code[t->staged_code_slot];
    int err = 0;
    AmVal f[AM_EVENT_FIELD_COUNT];
    f[0] = am_val_from_i59((int64_t)r->target_node_id);
    f[1] = am_val_from_i59((int64_t)r->handler_id);
    f[2] = am_val_from_i59(r->arg0);
    f[3] = am_val_from_i59((int64_t)r->arg1_u);
    f[4] = am_val_from_i59((int64_t)r->arg2);
    f[5] = am_val_from_i59((int64_t)r->arg3_u);
    f[6] = am_val_from_i59((int64_t)r->arg4_u);
    f[7] = AM_NIL;
    if (r->kind == AM_EV_TEXT_CHANGE || r->kind == AM_EV_EFFECT_RESULT ||
        r->kind == AM_EV_DEEP_LINK || r->kind == AM_EV_NATIVE_EVENT) {
        f[7] = am_rt_mk_str(ctx, r->str, r->str_len, &err);
        if (err != 0) return err;
    }
    AmVal ev = am_rt_mk_struct(ctx, am_struct_tag(AM_EVENT_TYPE_ID, r->kind), f, AM_EVENT_FIELD_COUNT, &err);
    if (err != 0) return err;
    AmVal res;
    int rc = am_engine_update(app, slot, *state, ev, &res);
    if (rc != AM_OK) return rc;
    AmPairObj *pr = (AmPairObj *)am_val_obj(ctx, res, AM_TAG_PAIR);
    if (pr == NULL) return AM_ERR_INVALID;
    AmVal ns = pr->car;
    rc = collect_effects(app, pr->cdr);
    if (rc != AM_OK) return rc;
    rc = am_state_conforms(ctx, ns, slot->desc, slot->desc_len);
    if (rc != AM_OK) return rc;
    *state = ns;
    return AM_OK;
}

/* True iff (kind, id) is in the COMMITTED pending_async table, i.e. the
 * effect was issued by an earlier, committed turn and delivered to the host
 * before the current batch began. Effects emitted inside the current turn
 * live only in the staged table and are not completable yet. */
static bool async_committed(const AmApp *app, uint8_t kind, uint32_t id) {
    for (uint32_t i = 0; i < app->pending_async_count; ++i) {
        if (app->pending_async[i].kind == kind && app->pending_async[i].id == id) return true;
    }
    return false;
}

/* Retire (kind, id) from the staged pending_async table. Returns true only
 * when the slot existed and was removed, so callers can drop completions
 * that were never issued or were already consumed (R15 H-8). */
static bool async_remove(AmTurn *t, uint8_t kind, uint32_t id) {
    for (uint32_t i = 0; i < t->pending_async_count; ++i) {
        if (t->pending_async[i].kind == kind && t->pending_async[i].id == id) {
            for (uint32_t j = i + 1U; j < t->pending_async_count; ++j) t->pending_async[j - 1U] = t->pending_async[j];
            t->pending_async_count -= 1U;
            return true;
        }
    }
    return false;
}

/* node_id -> committed tree index (scratch-backed open addressing). */
typedef struct {
    bool      built;
    uint32_t *ht;
    uint32_t  cap;
    uint8_t  *tb;
} NodeIdx;

static uint32_t nidx_hash(uint32_t id, uint32_t mask) {
    return (id * 2654435761U) & mask;
}

static int nidx_build(AmApp *app, NodeIdx *ix) {
    ix->tb = app->tree_buf[app->tree_active];
    AmTreeHdr *h = am_tree_hdr(ix->tb);
    AmTNode *nodes = am_tree_nodes(ix->tb);
    uint32_t cap = 16;
    while (cap < h->node_count * 2U) cap <<= 1;
    ix->ht = (uint32_t *)am_arena_alloc_raw(&app->scratch, 4U * (size_t)cap);
    if (ix->ht == NULL) return AM_ERR_OOM;
    am_memset(ix->ht, 0, 4U * (size_t)cap);
    ix->cap = cap;
    for (uint32_t i = 0; i < h->node_count; ++i) {
        uint32_t s = nidx_hash(nodes[i].node_id, cap - 1U);
        while (ix->ht[s] != 0U) s = (s + 1U) & (cap - 1U);
        ix->ht[s] = i + 1U;
    }
    ix->built = true;
    return AM_OK;
}

static const AmTNode *nidx_find(const NodeIdx *ix, uint32_t node_id) {
    if (node_id == 0U) return NULL;
    AmTNode *nodes = am_tree_nodes(ix->tb);
    uint32_t s = nidx_hash(node_id, ix->cap - 1U);
    for (uint32_t p = 0; p < ix->cap; ++p) {
        uint32_t v = ix->ht[(s + p) & (ix->cap - 1U)];
        if (v == 0U) return NULL;
        if (nodes[v - 1U].node_id == node_id) return &nodes[v - 1U];
    }
    return NULL;
}

static uint32_t tnode_binding(uint8_t *tb, const AmTNode *n, uint8_t kind) {
    const AmTBind *b = am_tree_binds(tb, n);
    for (uint32_t i = 0; i < n->bind_count; ++i) {
        if (b[i].ev_kind == kind) return b[i].handler_id;
    }
    return 0;
}

static uint32_t staged_host_rev(const AmApp *app, const AmTNode *n) {
    uint32_t rev = n->last_host_rev;
    for (uint32_t i = 0; i < app->turn.staged_edit_count; ++i) {
        if (app->staged_edit[i].old_node_id == n->node_id) rev = app->staged_edit[i].rev;
    }
    return rev;
}

static int process_event(AmApp *app, NodeIdx *ix, const AmEvRec *r, bool allow_ui, AmVal *state) {
    AmTurn *t = &app->turn;
    /* Defense in depth against internal C callers that bypass
     * am_amev_decode_profile: reject kinds outside the committed profile
     * (notably reserved hole 10) with AM_ERR_INVALID before touching
     * state or allocating event structs (§A.6). */
    if (!am_profile_event_admitted((uint32_t)app->profile, (uint32_t)r->kind)) {
        return AM_ERR_INVALID;
    }
    switch (r->kind) {
        case AM_EV_VIEWPORT:
            return am_viewport_admit(app, r);
        case AM_EV_INSETS:
            /* Wave 3 §A.5.3: INSETS is only admitted as part of a validated
             * [VIEWPORT, INSETS] pair in step_inner -> am_insets_admit. Direct
             * standalone invocation fails closed. */
            return AM_ERR_INVALID;
        case AM_EV_DEEP_LINK:
            /* §A.5.4 defense in depth: step_inner already verified singleton,
             * flags==0, has_tree, in_sync, and committed_code_epoch. */
            if (!app->has_tree || !allow_ui || r->arg3_u != app->committed_code_epoch) {
                return AM_ERR_INVALID;
            }
            return run_update(app, r, state);
        case AM_EV_TIMER:
        case AM_EV_EFFECT_RESULT: {
            if (r->arg3_u != app->committed_code_epoch) return AM_OK;
            /* Only a completion for an effect committed (and so delivered)
             * before this batch began, and still pending in it, may run
             * update(): a forged, duplicated or replayed completion, or one
             * naming an effect emitted earlier in this same batch, is dropped
             * without a receipt or a state change (R15 H-8, Neon HIGH-1). */
            if (!async_committed(app, r->kind, r->arg1_u)) return AM_OK;
            if (!async_remove(t, r->kind, r->arg1_u)) return AM_OK;
            AmAsyncReceipt *rc = &app->consumed[t->consumed_count++];
            am_memset(rc, 0, sizeof(*rc));
            rc->kind = r->kind;
            rc->id = r->arg1_u;
            return run_update(app, r, state);
        }
        default:
            break;
    }
    if (!allow_ui || r->arg3_u != app->committed_view_epoch) return AM_OK;
    if (r->kind == AM_EV_NAV_POP) return run_update(app, r, state);
    if (!app->has_tree) return AM_OK;
    if (!ix->built) {
        int rc = nidx_build(app, ix);
        if (rc != AM_OK) return rc;
    }
    const AmTNode *n = nidx_find(ix, r->target_node_id);
    if (n == NULL) return AM_OK;
    uint32_t bound = tnode_binding(ix->tb, n, r->kind);
    bool fire = bound != 0U && bound == r->handler_id;
    switch (r->kind) {
        case AM_EV_TEXT_CHANGE: {
            if (n->kind != AM_VIEW_TEXT_FIELD || !fire) return AM_OK;
            uint32_t rev = r->arg1_u;
            /* The host must reset before entering the reserved rollover range.
             * A matching echo could otherwise commit that revision silently. */
            if (rev == 0U || rev >= AM_ROLLOVER_LIMIT || (rev & 1U) != 0U ||
                rev <= staged_host_rev(app, n)) return AM_OK;
            int err = 0;
            AmVal text = am_rt_mk_str(&app->ctx, r->str, r->str_len, &err);
            if (err != 0) return err;
            AmStagedEdit *e = &app->staged_edit[t->staged_edit_count++];
            e->field_id = n->field_id;
            e->old_node_id = n->node_id;
            e->rev = rev;
            e->text = text;
            AmTextRevReceipt *tr = &app->text_revs[t->text_rev_count++];
            tr->field_id = n->field_id;
            tr->rev = rev;
            return run_update(app, r, state);
        }
        case AM_EV_SCROLL: {
            if (n->kind == AM_VIEW_LAZY_LIST) {
                if (r->arg4_u != n->scroll_gen) return AM_OK;
                AmStagedScroll *ss = NULL;
                for (uint32_t i = 0; i < t->staged_scroll_count; ++i) {
                    if (app->staged_scroll[i].list_id == n->list_id) ss = &app->staged_scroll[i];
                }
                uint32_t last = ss != NULL ? ss->sample_seq : n->last_sample_seq;
                if (r->aux_seq <= last) return AM_OK;
                if (ss == NULL) ss = &app->staged_scroll[t->staged_scroll_count++];
                ss->list_id = n->list_id;
                ss->scroll_y = r->arg0;
                ss->velocity = r->arg2;
                ss->sample_seq = r->aux_seq;
                ss->origin_gen = r->arg4_u;
                AmScrollAckReceipt *ak = &app->scroll_acks[t->scroll_ack_count++];
                ak->list_id = n->list_id;
                ak->origin_scroll_gen = r->arg4_u;
                ak->sample_seq = r->aux_seq;
                return fire ? run_update(app, r, state) : AM_OK;
            }
            if (n->kind == AM_VIEW_SCROLL_VIEW) {
                AmStagedSv *sv = NULL;
                for (uint32_t i = 0; i < t->staged_sv_count; ++i) {
                    if (app->staged_sv[i].old_node_id == n->node_id) sv = &app->staged_sv[i];
                }
                if (sv == NULL) sv = &app->staged_sv[t->staged_sv_count++];
                sv->old_node_id = n->node_id;
                sv->scroll_y = r->arg0;
                return fire ? run_update(app, r, state) : AM_OK;
            }
            return AM_OK;
        }
        case AM_EV_REFRESH:
            if ((n->kind != AM_VIEW_SCROLL_VIEW && n->kind != AM_VIEW_LAZY_LIST) || !fire) {
                return AM_OK;
            }
            return run_update(app, r, state);
        case AM_EV_NATIVE_EVENT:
            if (n->kind != AM_VIEW_NATIVE || !fire) return AM_OK;
            return run_update(app, r, state);
        default:
            return fire ? run_update(app, r, state) : AM_OK;
    }
}

/* ========================================================================= */
/* Code loading                                                              */
/* ========================================================================= */

/* Runs init() and commits the resulting State (no patch, no tree). */
static int boot_init(AmApp *app, AmCodeSlot *slot) {
    am_turn_begin(app, AM_TK_STEP);
    AmTurn *t = &app->turn;
    AmVal st;
    int rc = am_engine_init(app, slot, &st);
    if (rc == AM_OK) rc = am_state_conforms(&app->ctx, st, slot->desc, slot->desc_len);
    if (rc == AM_OK) rc = am_gc_stage_state(app, st, &t->staged_state);
    if (rc != AM_OK) {
        am_turn_rollback(app);
        return rc;
    }
    app->state_active ^= 1U;
    app->committed_state = t->staged_state;
    if (t->compacted) app->old_active ^= 1U;
    am_arena_reset(&app->frame);
    t->token = 0;
    app->turn_state = AM_TURN_IDLE;
    am_ctx_setup(app, &app->ctx, slot);
    app->stats.old_gen_used = (uint32_t)app->old_gen[app->old_active].used;
    return AM_OK;
}

int am_app_load_bytecode(AmApp *app, const uint8_t *ambc, size_t len) {
    int rc = am_app_enter(app);
    if (rc != AM_OK) return rc;
    rc = am_app_guard_turn(app);
    AmCodeSlot *slot = &app->code[app->code_active];
    if (rc == AM_OK && slot->loaded) rc = AM_ERR_INVALID;
    if (rc == AM_OK && ambc == NULL) rc = AM_ERR_INVALID;
    if (rc == AM_OK) {
#ifdef AM_RT_AOT_ONLY
        (void)ambc; (void)len;
        rc = AM_ERR_CAP_DENIED;
#else
        rc = am_vm_load_slot(app, slot, ambc, len);
#endif
        if (rc == AM_OK) rc = boot_init(app, slot);
        if (rc != AM_OK) slot->loaded = false;
    }
    am_app_leave(app);
    return rc;
}

int am_app_register_aot(AmApp *app, const AmAotVTable *vt) {
    int rc = am_app_enter(app);
    if (rc != AM_OK) return rc;
    rc = am_app_guard_turn(app);
    AmCodeSlot *slot = &app->code[app->code_active];
    if (rc == AM_OK && (slot->loaded || vt == NULL)) rc = AM_ERR_INVALID;
    if (rc == AM_OK && (vt->abi_version != 1U || vt->fn_init == NULL || vt->fn_update == NULL ||
                        vt->fn_view == NULL || vt->schema_desc == NULL)) {
        rc = AM_ERR_INVALID;
    }
    if (rc == AM_OK && (vt->cap_mask & ~am_profile_cap_mask((uint32_t)app->profile)) != 0U) {
        rc = AM_ERR_VERIFY;
    }
    if (rc == AM_OK && (vt->cap_mask & ~app->host_policy_mask) != 0U) rc = AM_ERR_CAP_DENIED;
    if (rc == AM_OK && (am_schema_check(vt->schema_desc, vt->schema_desc_len) != AM_OK ||
                        am_schema_hash(vt->schema_desc, vt->schema_desc_len) != vt->schema_hash)) {
        rc = AM_ERR_VERIFY;
    }
    if (rc == AM_OK) {
        am_memset(&slot->hdr, 0, sizeof(slot->hdr));
        slot->hdr.entry_migrate = AM_BC_ENTRY_ABSENT;
        slot->hdr.entry_render_row = AM_BC_ENTRY_ABSENT;
        slot->is_aot = true;
        slot->aot = vt;
        slot->cap_mask = vt->cap_mask;
        slot->schema_hash = vt->schema_hash;
        slot->desc = vt->schema_desc;
        slot->desc_len = vt->schema_desc_len;
        slot->bc_len = 0;
        am_arena_reset(&slot->str_arena);
        am_memset(slot->strs, 0, (size_t)app->cfg.bc_max_strs * sizeof(AmVal));
        slot->loaded = true;
        rc = boot_init(app, slot);
        if (rc != AM_OK) slot->loaded = false;
    }
    am_app_leave(app);
    return rc;
}

/* ========================================================================= */
/* Step, recovery, quarantine                                                */
/* ========================================================================= */

static int recovery_inner(AmApp *app, AmPatchEnvelope *op, bool record, uint32_t me, uint32_t ms) {
    if (!app->has_tree) return AM_ERR_INVALID;
    if (app->next_view_epoch >= AM_ROLLOVER_LIMIT) return AM_ERR_EPOCH_EXHAUSTED;
    am_turn_begin(app, AM_TK_RECOVERY);
    AmTurn *t = &app->turn;
    const AmTreeHdr *h = am_tree_hdr(app->tree_buf[app->tree_active]);
    t->measure_env_gen = h->measure_env_gen;
    t->vp.w = h->vp_w;
    t->vp.h = h->vp_h;
    t->vp.safe_top = h->vp_safe_top;
    t->vp.safe_bot = h->vp_safe_bot;
    t->vp.scale = h->display_scale;
    if (h->env_off != 0U && h->env_off + (uint32_t)sizeof(AmWave3EnvBlock) <= h->cap) {
        const AmWave3EnvBlock *eb =
            (const AmWave3EnvBlock *)(const void *)(app->tree_buf[app->tree_active] + h->env_off);
        t->vp.safe_left = eb->safe_left;
        t->vp.safe_right = eb->safe_right;
        t->vp.keyboard_bot = eb->keyboard_bot;
    } else {
        t->vp.safe_left = 0;
        t->vp.safe_right = 0;
        t->vp.keyboard_bot = 0;
    }
    int len = am_reconcile_recovery(app);
    if (len < 0) {
        am_turn_rollback(app);
        return len;
    }
    t->record_mismatch = record;
    t->mismatch_epoch = me;
    t->mismatch_seq = ms;
    return turn_stage_patch(app, (uint32_t)len, op);
}

static int step_quarantine(AmApp *app, const AmEvHdr *h, AmPatchEnvelope *op) {
    if (h->event_count != 1U) return AM_ERR_INVALID;
    const AmEvRec *r = &app->ev_recs[0];
    if ((r->kind != AM_EV_TIMER && r->kind != AM_EV_EFFECT_RESULT) ||
        r->arg3_u != app->committed_code_epoch) {
        return AM_ERR_INVALID;
    }
    /* Quarantine retires exactly one issued completion: an unissued or
     * already-consumed (kind, id) has nothing to retire and is rejected
     * before any turn is staged (R15 H-8). */
    if (!async_committed(app, r->kind, r->arg1_u)) return AM_ERR_INVALID;
    am_turn_begin(app, AM_TK_QUARANTINE);
    AmTurn *t = &app->turn;
    (void)async_remove(t, r->kind, r->arg1_u);
    AmAsyncReceipt *rc = &app->consumed[0];
    am_memset(rc, 0, sizeof(*rc));
    rc->kind = r->kind;
    rc->id = r->arg1_u;
    t->consumed_count = 1;
    AmPw w;
    am_pw_begin(&w, app->patch_buf, app->cfg.patch_buf_bytes, false);
    am_pw_finish(&w, 0, app->committed_view_epoch, app->committed_frame_seq);
    t->tree_changed = false;
    t->state_changed = false;
    return turn_stage_patch(app, w.len, op);
}

static int step_inner(AmApp *app, const uint8_t *amev, size_t len, AmPatchEnvelope *op,
                      AmMeasureEnvelope *om) {
    int rc = am_app_guard_turn(app);
    if (rc != AM_OK) return rc;
    if (!app->code[app->code_active].loaded || amev == NULL) return AM_ERR_INVALID;
    AmEvHdr hdr;
    rc = am_amev_decode_profile((uint32_t)app->profile, amev, len, &hdr, app->ev_recs,
                                AM_MAX_EVENTS_PER_BATCH);
    if (rc != AM_OK) return rc;
    bool req_reset = (hdr.flags & AM_EV_FLAG_REQUEST_RESET) != 0U;
    bool quar = (hdr.flags & AM_EV_FLAG_QUARANTINE_ASYNC) != 0U;
    bool has_committed = app->has_tree;
    bool in_sync = hdr.view_epoch == app->committed_view_epoch &&
                   hdr.last_applied_frame_seq == app->committed_frame_seq;
    bool has_vp = false, has_insets = false, has_dl = false;
    for (uint32_t i = 0; i < hdr.event_count; ++i) {
        uint8_t k = app->ev_recs[i].kind;
        if (k == AM_EV_VIEWPORT) has_vp = true;
        else if (k == AM_EV_INSETS) has_insets = true;
        else if (k == AM_EV_DEEP_LINK) has_dl = true;
    }
    /* §A.5.4 DEEP_LINK admission (checked before quarantine/recovery/damping):
     * must be a singleton flags-0 batch after first mount, in sync with the
     * committed view_epoch/frame_seq, and stamped with committed_code_epoch. */
    if (has_dl) {
        if (hdr.event_count != 1U || hdr.flags != 0U || !has_committed || !in_sync ||
            app->ev_recs[0].arg3_u != app->committed_code_epoch) {
            return AM_ERR_INVALID;
        }
    }
    /* §A.5.3 Wave 3 VIEWPORT(1)+INSETS(13) pair admission:
     * - Under AM_PROFILE_WAVE3_V1, pre-first-mount and every batch carrying
     *   VIEWPORT or INSETS must be a flags 0/REQUEST_RESET 2-record pair
     *   [VIEWPORT, INSETS] with matching aux_seq and timestamp_ms.
     * - Under AM_PROFILE_UI_V1, any batch carrying INSETS must likewise be
     *   a valid [VIEWPORT, INSETS] pair (standalone VIEWPORT stays allowed
     *   for UI_V1 compatibility). */
    bool pair_required = (app->profile == AM_PROFILE_WAVE3_V1 &&
                          (!has_committed || has_vp || has_insets)) ||
                         (app->profile == AM_PROFILE_UI_V1 && has_insets);
    bool is_insets_pair = false;
    if (pair_required) {
        if (quar || hdr.event_count != 2U ||
            app->ev_recs[0].kind != AM_EV_VIEWPORT ||
            app->ev_recs[1].kind != AM_EV_INSETS ||
            app->ev_recs[0].aux_seq != app->ev_recs[1].aux_seq ||
            app->ev_recs[0].timestamp_ms != app->ev_recs[1].timestamp_ms) {
            return AM_ERR_INVALID;
        }
        is_insets_pair = true;
    }
    /* QUARANTINE_ASYNC admission (Opus M-6): hoist the mandatory single-event
     * check from step_quarantine() up here as defense-in-depth before dispatch.
     * We INTENTIONALLY DO NOT demand host-sync (view_epoch / frame_seq) for
     * quarantine: timers and effect-results arrive out-of-band from the host
     * so acknowledging them must not be blocked by a stale UI epoch. The
     * test_wave1b_core.c `test_effects_quarantine` suite exercises exactly
     * this contract with view_epoch=12345 and frame_seq=678 (comment:
     * "bypasses host-sync check") and must continue to pass all 6,812 checks.
     * step_quarantine() still enforces kind == TIMER/EFFECT_RESULT AND
     * arg3_u == committed_code_epoch, so adding sync here would break the
     * documented async-ack admission contract for zero security gain. */
    if (quar) {
        if (hdr.event_count != 1U) return AM_ERR_INVALID;
        return step_quarantine(app, &hdr, op);
    }
    if (req_reset && in_sync && hdr.event_count == 0U && has_committed) {
        return recovery_inner(app, op, false, 0, 0);
    }
    if (!in_sync && has_committed && !(req_reset && has_vp)) {
        if (app->has_mismatch && app->last_mismatch_epoch == hdr.view_epoch &&
            app->last_mismatch_seq == hdr.last_applied_frame_seq) {
            return AM_OK; /* damped: stale batch already recovered, nothing staged */
        }
        return recovery_inner(app, op, true, hdr.view_epoch, hdr.last_applied_frame_seq);
    }
    bool allow_ui = in_sync || !has_committed;
    am_turn_begin(app, AM_TK_STEP);
    AmTurn *t = &app->turn;
    if (req_reset) t->want_full_reset = true;
    AmVal state = app->committed_state;
    if (is_insets_pair) {
        rc = am_insets_admit(app, &app->ev_recs[0], &app->ev_recs[1]);
        if (rc == AM_OK) rc = run_update(app, &app->ev_recs[1], &state);
        if (rc != AM_OK) {
            am_turn_rollback(app);
            return rc;
        }
    } else {
        NodeIdx ix;
        am_memset(&ix, 0, sizeof(ix));
        for (uint32_t i = 0; i < hdr.event_count; ++i) {
            rc = process_event(app, &ix, &app->ev_recs[i], allow_ui, &state);
            if (rc != AM_OK) {
                am_turn_rollback(app);
                return rc;
            }
        }
    }
    am_arena_reset(&app->scratch);
    return am_turn_view_and_pipeline(app, state, state != app->committed_state, op, om);
}

int am_app_step(AmApp *app, const uint8_t *amev, size_t amev_len,
                AmPatchEnvelope *out_patch, AmMeasureEnvelope *out_measure) {
    int rc = am_app_enter(app);
    if (rc != AM_OK) return rc;
    if (out_patch == NULL || out_measure == NULL) {
        am_app_leave(app);
        return AM_ERR_INVALID;
    }
    env_clear(out_patch, out_measure);
    rc = step_inner(app, amev, amev_len, out_patch, out_measure);
    am_app_leave(app);
    return rc;
}

int am_app_emit_recovery_reset(AmApp *app, AmPatchEnvelope *out_patch) {
    int rc = am_app_enter(app);
    if (rc != AM_OK) return rc;
    rc = am_app_guard_turn(app);
    if (rc == AM_OK && out_patch == NULL) rc = AM_ERR_INVALID;
    if (rc == AM_OK) {
        env_clear(out_patch, NULL);
        rc = recovery_inner(app, out_patch, false, 0, 0);
    }
    am_app_leave(app);
    return rc;
}

/* ========================================================================= */
/* Measurement resumption                                                    */
/* ========================================================================= */

static int measures_validate(AmApp *app, uint64_t token, const uint8_t *ammr, size_t len) {
    AmTurn *t = &app->turn;
    uint16_t round;
    uint64_t tok;
    uint32_t gen, count;
    int rc = am_ammr_parse_header(ammr, len, &round, &tok, &gen, &count);
    if (rc != AM_OK) return rc;
    if (tok != token || round != (uint16_t)t->measure_round) return AM_ERR_INVALID;
    if (gen != t->measure_env_gen) return AM_ERR_MEASURE_ENV;
    if (count != app->mreq_count) return AM_ERR_INVALID;
    for (uint32_t i = 0; i < app->mreq_count; ++i) app->mreqs[i].answered = 0;
    uint32_t first = app->mreq_count > 0U ? app->mreqs[0].req_id : 0U;
    rc = AM_OK;
    for (uint32_t i = 0; i < count && rc == AM_OK; ++i) {
        const uint8_t *p = ammr + AM_AMMR_HDR_SIZE + 12U * (size_t)i;
        uint32_t id = am_rd_u32(p);
        int32_t w = am_rd_i32(p + 4), h = am_rd_i32(p + 8);
        uint32_t k = id - first;
        if (k >= app->mreq_count || app->mreqs[k].req_id != id || app->mreqs[k].answered != 0U) {
            rc = AM_ERR_INVALID;
        } else if (w < 0 || h < 0 || w > AM_Q4_COORD_MAX || h > AM_Q4_COORD_MAX) {
            rc = AM_ERR_INVALID;
        } else {
            app->mreqs[k].answered = 1U;
        }
    }
    for (uint32_t i = 0; i < app->mreq_count; ++i) app->mreqs[i].answered = 0;
    return rc;
}

int am_app_provide_measures(AmApp *app, uint64_t token, const uint8_t *ammr, size_t ammr_len,
                            AmPatchEnvelope *out_patch, AmMeasureEnvelope *out_measure) {
    int rc = am_app_enter(app);
    if (rc != AM_OK) return rc;
    AmTurn *t = &app->turn;
    if (out_patch == NULL || out_measure == NULL || ammr == NULL) {
        rc = AM_ERR_INVALID;
    } else if (app->turn_state != AM_TURN_MEASURE || token == 0U || token != t->token) {
        rc = AM_ERR_INVALID;
    } else {
        rc = measures_validate(app, token, ammr, ammr_len);
    }
    if (rc != AM_OK) {
        am_app_leave(app);
        return rc; /* turn stays MEASURE_PENDING: host retries or aborts */
    }
    env_clear(out_patch, out_measure);
    for (uint32_t i = 0; i < app->mreq_count; ++i) {
        const uint8_t *p = ammr + AM_AMMR_HDR_SIZE + 12U * (size_t)i;
        uint32_t k = am_rd_u32(p) - app->mreqs[0].req_id;
        const AmMReq *q = &app->mreqs[k];
        AmMKey key;
        key.font_id = q->font_id;
        key.font_weight = q->font_weight;
        key.max_lines = q->max_lines;
        key.font_size_q4 = q->font_size_q4;
        key.max_w_q4 = q->max_w_q4;
        key.text = app->mmq_buf + q->text_off;
        key.text_len = q->text_len;
        int mrc = am_mcache_insert(app, &key, am_rd_i32(p + 4), am_rd_i32(p + 8));
        if (mrc != AM_OK) {
            am_turn_rollback(app);
            am_app_leave(app);
            return mrc;
        }
    }
    rc = am_turn_pipeline(app, out_patch, out_measure);
    am_app_leave(app);
    return rc;
}

/* ========================================================================= */
/* Commit / abort / effects / stats                                          */
/* ========================================================================= */

int am_app_commit(AmApp *app, uint64_t token) {
    int rc = am_app_enter(app);
    if (rc != AM_OK) return rc;
    AmTurn *t = &app->turn;
    if (app->turn_state != AM_TURN_PATCH || token == 0U || token != t->token) {
        am_app_leave(app);
        return AM_ERR_INVALID;
    }
    if (t->tree_changed) {
        app->tree_active ^= 1U;
        app->has_tree = true;
        app->committed_view_epoch = t->staged_view_epoch;
        app->committed_frame_seq = t->staged_frame_seq;
        app->committed_measure_env_gen = t->measure_env_gen;
        app->committed_vp = t->vp;
        if (t->is_full_reset) app->force_full_reset = false;
    }
    if (t->state_changed) {
        app->state_active ^= 1U;
        app->committed_state = t->staged_state;
    }
    if (t->compacted) app->old_active ^= 1U;
    if (t->staged_code_slot != app->code_active) {
        app->code[app->code_active].loaded = false;
        app->code_active = t->staged_code_slot;
    }
    app->committed_code_epoch = t->staged_code_epoch;
    app->pending_async_count = t->pending_async_count;
    for (uint32_t i = 0; i < t->pending_async_count; ++i) app->pending_async[i] = t->pending_async[i];
    app->next_effect_id = t->staged_next_effect_id;
    if (t->record_mismatch) {
        app->has_mismatch = true;
        app->last_mismatch_epoch = t->mismatch_epoch;
        app->last_mismatch_seq = t->mismatch_seq;
    }
    if (t->effect_count > 0U) {
        app->effect_len = app->staged_effect_len;
        app->unacked_effects = true;
    } else {
        app->effect_len = 0;
    }
    am_arena_reset(&app->frame);
    am_ctx_setup(app, &app->ctx, &app->code[app->code_active]);
    app->stats.old_gen_used = (uint32_t)app->old_gen[app->old_active].used;
    t->token = 0;
    app->turn_state = AM_TURN_IDLE;
    am_app_leave(app);
    return AM_OK;
}

int am_app_abort(AmApp *app, uint64_t token, AmAbortReason reason) {
    int rc = am_app_enter(app);
    if (rc != AM_OK) return rc;
    AmTurn *t = &app->turn;
    if ((app->turn_state != AM_TURN_MEASURE && app->turn_state != AM_TURN_PATCH) || token == 0U ||
        token != t->token || (reason != AM_ABORT_VALIDATION && reason != AM_ABORT_HOST_RESET)) {
        am_app_leave(app);
        return AM_ERR_INVALID;
    }
    am_turn_rollback(app);
    am_ctx_setup(app, &app->ctx, &app->code[app->code_active]);
    if (reason == AM_ABORT_HOST_RESET) app->force_full_reset = true;
    am_app_leave(app);
    return AM_OK;
}

int am_app_read_effects(AmApp *app, const uint8_t **out_buf, uint32_t *out_len) {
    int rc = am_app_enter(app);
    if (rc != AM_OK) return rc;
    if (out_buf == NULL || out_len == NULL) {
        am_app_leave(app);
        return AM_ERR_INVALID;
    }
    if (app->unacked_effects) {
        *out_buf = app->effect_buf;
        *out_len = app->effect_len;
    } else {
        *out_buf = NULL;
        *out_len = 0;
    }
    am_app_leave(app);
    return AM_OK;
}

int am_app_ack_effects(AmApp *app) {
    int rc = am_app_enter(app);
    if (rc != AM_OK) return rc;
    app->unacked_effects = false;
    app->effect_len = 0;
    am_app_leave(app);
    return AM_OK;
}

void am_app_get_stats(const AmApp *app, AmAppStats *out_stats) {
    if (app == NULL || out_stats == NULL) return;
    *out_stats = app->stats;
    out_stats->old_gen_used = (uint32_t)app->old_gen[app->old_active].used;
}

uint32_t am_app_committed_view_epoch(const AmApp *app) {
    return app != NULL ? app->committed_view_epoch : 0U;
}

uint32_t am_app_committed_code_epoch(const AmApp *app) {
    return app != NULL ? app->committed_code_epoch : 0U;
}

uint32_t am_app_committed_frame_seq(const AmApp *app) {
    return app != NULL ? app->committed_frame_seq : 0U;
}

/* ========================================================================= */
/* Direct Native AOT Runtime Helpers (exact I_MOB 59-bit & struct semantics) */
/* ========================================================================= */

static AmVal aot_rt_fail(AmExecCtx *ctx, int *err, int code) {
    if (err != NULL) *err = code;
    am_ctx_fail(ctx, code);
    return AM_NIL;
}

/* op_id: 0=+ 1=- 2=* 3=/ 4=% 5=shl 6=shr-a 7=shr-l 8=and 9=or 10=xor
 *        11=< 12=<= 13=> 14=>= 15=min 16=max 17=abs */
AmVal am_rt_i59_op(AmExecCtx *ctx, uint32_t op_id, AmVal av, AmVal bv, int *err) {
    int64_t a = 0;
    int64_t b = 0;
    int64_t r = 0;
    int rc = AM_OK;
    if (!am_val_get_i64(av, &a)) return aot_rt_fail(ctx, err, AM_ERR_INVALID);
    if (op_id == 17U) {
        if (a < 0) {
            if (!am_mob_sub(0, a, &r)) return aot_rt_fail(ctx, err, AM_ERR_OVERFLOW);
        } else {
            r = a;
        }
        return am_val_from_i59(r);
    }
    if (!am_val_get_i64(bv, &b)) return aot_rt_fail(ctx, err, AM_ERR_INVALID);
    switch (op_id) {
        case 0U:  if (!am_mob_add(a, b, &r)) rc = AM_ERR_OVERFLOW; break;
        case 1U:  if (!am_mob_sub(a, b, &r)) rc = AM_ERR_OVERFLOW; break;
        case 2U:  if (!am_mob_mul(a, b, &r)) rc = AM_ERR_OVERFLOW; break;
        case 3U:  rc = am_mob_div_trunc(a, b, &r); break;
        case 4U:  rc = am_mob_mod_trunc(a, b, &r); break;
        case 5U:  rc = am_mob_shl(a, b, &r); break;
        case 6U:  rc = am_mob_shr_arith(a, b, &r); break;
        case 7U:  rc = am_mob_shr_log(a, b, &r); break;
        case 8U:  r = a & b; break;
        case 9U:  r = a | b; break;
        case 10U: r = a ^ b; break;
        case 11U: return am_val_from_bool(a < b);
        case 12U: return am_val_from_bool(a <= b);
        case 13U: return am_val_from_bool(a > b);
        case 14U: return am_val_from_bool(a >= b);
        case 15U: r = (a < b) ? a : b; break;
        case 16U: r = (a > b) ? a : b; break;
        default:  return aot_rt_fail(ctx, err, AM_ERR_INVALID);
    }
    if (rc != AM_OK) return aot_rt_fail(ctx, err, rc);
    return am_val_from_i59(r);
}

AmVal am_rt_i59_clamp(AmExecCtx *ctx, AmVal xv, AmVal lov, AmVal hiv, int *err) {
    int64_t x = 0;
    int64_t lo = 0;
    int64_t hi = 0;
    if (!am_val_get_i64(xv, &x) || !am_val_get_i64(lov, &lo) || !am_val_get_i64(hiv, &hi)) {
        return aot_rt_fail(ctx, err, AM_ERR_INVALID);
    }
    if (lo > hi) return aot_rt_fail(ctx, err, AM_ERR_INVALID);
    int64_t r = (x < lo) ? lo : ((x > hi) ? hi : x);
    return am_val_from_i59(r);
}

AmVal am_rt_struct_pred(AmExecCtx *ctx, AmVal obj, uint32_t expected_tag, int *err) {
    (void)err;
    if (am_val_tag(obj) != AM_TAG_STRUCT) return AM_FALSE;
    AmObjHdr *h = am_val_obj(ctx, obj, AM_TAG_STRUCT);
    if (h == NULL) return AM_FALSE;
    const AmStructObj *so = (const AmStructObj *)h;
    return am_val_from_bool(so->type_tag == expected_tag);
}
