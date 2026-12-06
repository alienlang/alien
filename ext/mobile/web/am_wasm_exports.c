/* Freestanding wasm32 bridge. The host owns the instance and writes only to
 * the three input buffers; output pointers are borrowed until admission. */
#include "am_runtime.h"

#if !defined(__wasm32__)
#error "The browser bridge requires wasm32"
#endif

#define AM_WASM_EXPORT(name) __attribute__((export_name(#name)))
#define AM_WASM_PAGE_BYTES 65536U

typedef enum {
    AM_WASM_BUF_BC = 0, AM_WASM_BUF_AMEV = 1, AM_WASM_BUF_AMMR = 2, AM_WASM_BUF_COUNT = 3
} AmWasmBufKind;

typedef enum {
    AM_WASM_TIER_WIDGET = 0, AM_WASM_TIER_COMPACT = 1, AM_WASM_TIER_FEED = 2
} AmWasmTier;

typedef enum {
    AM_WASM_STATE_UNINIT = 0, AM_WASM_STATE_IDLE_NO_CODE = 1, AM_WASM_STATE_IDLE_READY = 2,
    AM_WASM_STATE_MEASURE = 3, AM_WASM_STATE_PATCH = 4
} AmWasmTurnState;

enum {
    AM_WASM_OUT_NONE = 0, AM_WASM_OUT_HAS_PATCH = 1,
    AM_WASM_OUT_HAS_MEASURE = 2, AM_WASM_OUT_HAS_EFFECTS = 4
};

typedef struct {
    int32_t status;
    uint32_t flags;
    uint64_t pending_token;
    uint32_t ptr; /* Borrowed offset, zero for an empty span. */
    uint32_t len;
    uint32_t meta0; /* Measure environment generation, or effect code epoch. */
    uint32_t meta1; /* Measure round, or patch code epoch. */
} AmWasmOut;

/* Keep the constants behind the build script's recursive frame bounds tied
 * to the same core headers as the linked traversals. */
_Static_assert(AM_MAX_TREE_DEPTH == 256 && AM_MAX_CALL_DEPTH == 256 && AM_AMST_MAX_DEPTH == 64,
               "Re-audit Wasm stack bounds after changing core depth limits");
_Static_assert(sizeof(AmWasmOut) == 32, "AmWasmOut size");
_Static_assert(offsetof(AmWasmOut, status) == 0, "status offset");
_Static_assert(offsetof(AmWasmOut, flags) == 4, "flags offset");
_Static_assert(offsetof(AmWasmOut, pending_token) == 8, "pending_token offset");
_Static_assert(offsetof(AmWasmOut, ptr) == 16, "ptr offset");
_Static_assert(offsetof(AmWasmOut, len) == 20, "len offset");
_Static_assert(offsetof(AmWasmOut, meta0) == 24, "meta0 offset");
_Static_assert(offsetof(AmWasmOut, meta1) == 28, "meta1 offset");

/* Clang can lower aggregate copies/clears to these even with -fno-builtin. */
void *memcpy(void *dst, const void *src, size_t n) { return am_memcpy(dst, src, n); }
void *memmove(void *dst, const void *src, size_t n) { return am_memmove(dst, src, n); }
void *memset(void *dst, int c, size_t n) { return am_memset(dst, c, n); }

extern unsigned char __heap_base;
static AmApp *app;
static AmWasmOut out;
static uint32_t instance_gen;
static uint32_t buf_ptrs[AM_WASM_BUF_COUNT], buf_caps[AM_WASM_BUF_COUNT];

static uint32_t offset(const void *p) { return (uint32_t)(uintptr_t)p; }

static const AmSlabConfig *tier_config(uint32_t tier) {
    switch (tier) {
        case AM_WASM_TIER_WIDGET: return &AM_SLAB_WIDGET;
        case AM_WASM_TIER_COMPACT: return &AM_SLAB_COMPACT;
        case AM_WASM_TIER_FEED: return &AM_SLAB_FEED;
        default: return NULL;
    }
}

/* Contract v1 fresh instance page counts, indexed by a validated tier. */
static size_t tier_pages(uint32_t tier) {
#ifdef ALIEN_MOBILE_RELEASE
    static const uint8_t pages[] = {22, 57, 110};
#else
    static const uint8_t pages[] = {23, 59, 116};
#endif
    return pages[tier];
}

/* The profile registry can land ahead of the runtime entry point. The build
 * probes both. Never downgrade a profile the linked core cannot enforce. */
static bool profile_supported(uint32_t profile) {
#ifdef AM_WASM_HAS_PROFILES
    return profile == AM_PROFILE_LEGACY_V1 || profile == AM_PROFILE_WAVE3_V1 ||
           profile == AM_PROFILE_UI_V1;
#else
    return profile == 0U;
#endif
}

static int32_t finish(int32_t status) {
    out.status = status;
    return status;
}

static int32_t finish_turn(int32_t status, const AmPatchEnvelope *patch,
                           const AmMeasureEnvelope *measure) {
    if (status == AM_STATUS_PATCH_PENDING) {
        out.flags = AM_WASM_OUT_HAS_PATCH;
        out.pending_token = patch->pending_token;
        out.ptr = patch->patch_len ? offset(patch->patch_bytes) : 0U;
        out.len = patch->patch_len;
        out.meta0 = patch->measure_env_gen;
        out.meta1 = patch->code_epoch;
    } else if (status == AM_STATUS_MEASURE_PENDING) {
        out.flags = AM_WASM_OUT_HAS_MEASURE;
        out.pending_token = measure->pending_token;
        out.ptr = measure->ammq_len ? offset(measure->ammq_bytes) : 0U;
        out.len = measure->ammq_len;
        out.meta0 = measure->measure_env_gen;
        out.meta1 = measure->round;
    }
    return finish(status);
}

AM_WASM_EXPORT(am_wasm_turn_state)
uint32_t am_wasm_turn_state(void) {
    if (app == NULL) return AM_WASM_STATE_UNINIT;
    if (app->turn_state == AM_TURN_MEASURE) return AM_WASM_STATE_MEASURE;
    if (app->turn_state == AM_TURN_PATCH) return AM_WASM_STATE_PATCH;
    return app->code[app->code_active].loaded ? AM_WASM_STATE_IDLE_READY
                                             : AM_WASM_STATE_IDLE_NO_CODE;
}

/* Shared orders 1 and 2. Argument validation is always done by the caller. */
static int32_t check_ready(bool effects_block) {
    uint32_t state = am_wasm_turn_state();
    if (state < AM_WASM_STATE_IDLE_READY) return AM_ERR_INVALID;
    if (state != AM_WASM_STATE_IDLE_READY) return AM_ERR_PENDING;
    if (effects_block && app->unacked_effects) return AM_ERR_EFFECTS_PENDING;
    return AM_OK;
}

static uint8_t *input(AmWasmBufKind kind) {
    return (uint8_t *)(uintptr_t)buf_ptrs[kind];
}

AM_WASM_EXPORT(am_wasm_init)
int32_t am_wasm_init(uint32_t profile, uint32_t policy_mask, uint32_t tier) {
    if (app != NULL) return AM_ERR_BUSY;
    const AmSlabConfig *cfg = tier_config(tier);
    if (!profile_supported(profile) || cfg == NULL) return AM_ERR_INVALID;
    out = (AmWasmOut){0};

    /* Reserve all staging in one grow. Fit a full AMMR batch and fill the
     * remainder of the tier's page budget with AMEV staging. */
    uint32_t mr_cap = AM_AMMR_HDR_SIZE + 12U * AM_MAX_MEASURE_BATCH;
    size_t slab_bytes = am_app_required_bytes_for(cfg);
    size_t pages = tier_pages(tier);
    uint64_t end = (uint64_t)pages * AM_WASM_PAGE_BYTES;
    uint64_t base = ((uint64_t)offset(&__heap_base) + 15U) & ~UINT64_C(15);
    uint64_t bc = base + slab_bytes;
    uint64_t ev = bc + cfg->bc_max_bytes;
    if (slab_bytes == 0U || ev + mr_cap + AM_AMEV_HDR_SIZE > end) return finish(AM_ERR_OOM);
    uint64_t room = end - ev - mr_cap;
    uint32_t ev_cap = room < AM_EVENT_BUF_MAX_BYTES ? (uint32_t)room : AM_EVENT_BUF_MAX_BYTES;
    uint64_t mr = ev + ev_cap;
    size_t have = __builtin_wasm_memory_size(0);
    if (pages > have && __builtin_wasm_memory_grow(0, pages - have) == (size_t)-1) {
        return finish(AM_ERR_OOM);
    }
    void *slab = (void *)(uintptr_t)base;
#ifdef AM_WASM_HAS_PROFILES
    app = am_app_init_with_config_profile(profile, policy_mask, slab, slab_bytes, cfg);
#else
    app = am_app_init_with_config(policy_mask, slab, slab_bytes, cfg);
#endif
    if (app == NULL) return finish(AM_ERR_OOM);
    /* Tokens are opaque. Start above 32 bits so a truncated host token cannot
     * accidentally work for all ordinary turns. */
    app->next_token |= UINT64_C(1) << 32;
    buf_ptrs[AM_WASM_BUF_BC] = (uint32_t)bc;
    buf_ptrs[AM_WASM_BUF_AMEV] = (uint32_t)ev;
    buf_ptrs[AM_WASM_BUF_AMMR] = (uint32_t)mr;
    buf_caps[AM_WASM_BUF_BC] = cfg->bc_max_bytes;
    buf_caps[AM_WASM_BUF_AMEV] = ev_cap;
    buf_caps[AM_WASM_BUF_AMMR] = mr_cap;
    return AM_OK;
}

AM_WASM_EXPORT(am_wasm_destroy)
void am_wasm_destroy(void) {
    if (app != NULL) {
        am_app_destroy(app);
        am_memset(app, 0, sizeof(*app));
        app = NULL;
    }
    instance_gen++;
    out = (AmWasmOut){0};
}

AM_WASM_EXPORT(am_wasm_instance_gen)
uint32_t am_wasm_instance_gen(void) { return instance_gen; }

AM_WASM_EXPORT(am_wasm_out_ptr)
uint32_t am_wasm_out_ptr(void) { return offset(&out); }

AM_WASM_EXPORT(am_wasm_buf_ptr)
uint32_t am_wasm_buf_ptr(uint32_t kind) {
    return app != NULL && kind < AM_WASM_BUF_COUNT ? buf_ptrs[kind] : 0U;
}

AM_WASM_EXPORT(am_wasm_buf_cap)
uint32_t am_wasm_buf_cap(uint32_t kind) {
    return app != NULL && kind < AM_WASM_BUF_COUNT ? buf_caps[kind] : 0U;
}

AM_WASM_EXPORT(am_wasm_load_bytecode)
int32_t am_wasm_load_bytecode(uint32_t bc_len) {
    uint32_t state = am_wasm_turn_state();
    if (state == AM_WASM_STATE_UNINIT) return AM_ERR_INVALID;
    if (state != AM_WASM_STATE_IDLE_NO_CODE) return AM_ERR_BUSY;
    if (bc_len > buf_caps[AM_WASM_BUF_BC]) return AM_ERR_INVALID;
    out = (AmWasmOut){0};
    return finish(am_app_load_bytecode(app, input(AM_WASM_BUF_BC), bc_len));
}

AM_WASM_EXPORT(am_wasm_step)
int32_t am_wasm_step(uint32_t amev_len) {
    int32_t rc = check_ready(true);
    if (rc != AM_OK) return rc;
    if (amev_len > buf_caps[AM_WASM_BUF_AMEV]) return AM_ERR_INVALID;
    out = (AmWasmOut){0};
    AmPatchEnvelope patch;
    AmMeasureEnvelope measure;
    rc = am_app_step(app, input(AM_WASM_BUF_AMEV), amev_len, &patch, &measure);
    return finish_turn(rc, &patch, &measure);
}

AM_WASM_EXPORT(am_wasm_provide_measures)
int32_t am_wasm_provide_measures(uint64_t token, uint32_t ammr_len) {
    if (am_wasm_turn_state() != AM_WASM_STATE_MEASURE) return AM_ERR_INVALID;
    if (token != app->turn.token || ammr_len > buf_caps[AM_WASM_BUF_AMMR]) return AM_ERR_INVALID;
    out = (AmWasmOut){0};
    AmPatchEnvelope patch;
    AmMeasureEnvelope measure;
    int32_t rc = am_app_provide_measures(app, token, input(AM_WASM_BUF_AMMR), ammr_len,
                                         &patch, &measure);
    return finish_turn(rc, &patch, &measure);
}

AM_WASM_EXPORT(am_wasm_commit)
int32_t am_wasm_commit(uint64_t token) {
    if (am_wasm_turn_state() != AM_WASM_STATE_PATCH) return AM_ERR_INVALID;
    if (token != app->turn.token) return AM_ERR_INVALID;
    out = (AmWasmOut){0};
    return finish(am_app_commit(app, token));
}

AM_WASM_EXPORT(am_wasm_abort)
int32_t am_wasm_abort(uint64_t token, uint32_t reason) {
    uint32_t state = am_wasm_turn_state();
    if (state != AM_WASM_STATE_MEASURE && state != AM_WASM_STATE_PATCH) return AM_ERR_INVALID;
    if (token != app->turn.token || (reason != AM_ABORT_VALIDATION && reason != AM_ABORT_HOST_RESET)) {
        return AM_ERR_INVALID;
    }
    out = (AmWasmOut){0};
    return finish(am_app_abort(app, token, (AmAbortReason)reason));
}

AM_WASM_EXPORT(am_wasm_emit_recovery_reset)
int32_t am_wasm_emit_recovery_reset(void) {
    int32_t rc = check_ready(true);
    if (rc != AM_OK) return rc;
    if (!app->has_tree) return AM_ERR_INVALID;
    out = (AmWasmOut){0};
    AmPatchEnvelope patch;
    rc = am_app_emit_recovery_reset(app, &patch);
    return finish_turn(rc, &patch, NULL);
}

AM_WASM_EXPORT(am_wasm_read_effects)
int32_t am_wasm_read_effects(void) {
    int32_t rc = check_ready(false);
    if (rc != AM_OK) return rc;
    out = (AmWasmOut){0};
    const uint8_t *effects;
    uint32_t len;
    rc = am_app_read_effects(app, &effects, &len);
    if (rc == AM_OK && len != 0U) {
        out.flags = AM_WASM_OUT_HAS_EFFECTS;
        out.ptr = offset(effects);
        out.len = len;
        out.meta0 = app->committed_code_epoch;
    }
    return finish(rc);
}

AM_WASM_EXPORT(am_wasm_ack_effects)
int32_t am_wasm_ack_effects(void) {
    int32_t rc = check_ready(false);
    if (rc != AM_OK) return rc;
    out = (AmWasmOut){0};
    return finish(am_app_ack_effects(app));
}

AM_WASM_EXPORT(am_wasm_committed_view_epoch)
uint32_t am_wasm_committed_view_epoch(void) { return am_app_committed_view_epoch(app); }

AM_WASM_EXPORT(am_wasm_committed_code_epoch)
uint32_t am_wasm_committed_code_epoch(void) { return am_app_committed_code_epoch(app); }

AM_WASM_EXPORT(am_wasm_committed_frame_seq)
uint32_t am_wasm_committed_frame_seq(void) { return am_app_committed_frame_seq(app); }

#ifndef ALIEN_MOBILE_RELEASE
AM_WASM_EXPORT(am_wasm_hot_reload)
int32_t am_wasm_hot_reload(uint32_t bc_len, uint32_t vp_len) {
    int32_t rc = check_ready(true);
    if (rc != AM_OK) return rc;
    if (bc_len > buf_caps[AM_WASM_BUF_BC] || vp_len > buf_caps[AM_WASM_BUF_AMEV]) return AM_ERR_INVALID;
    out = (AmWasmOut){0};
    AmPatchEnvelope patch;
    AmMeasureEnvelope measure;
    rc = am_app_hot_reload(app, input(AM_WASM_BUF_BC), bc_len,
                           vp_len ? input(AM_WASM_BUF_AMEV) : NULL, vp_len, &patch, &measure);
    return finish_turn(rc, &patch, &measure);
}
#endif
