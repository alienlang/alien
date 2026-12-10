/* Freestanding wasm32 bridge. The host owns the instance and writes only to
 * the three input buffers; output pointers are borrowed until admission. */
#include "am_runtime.h"
#include "am_anim.h"
#include "am_ambp_stream.h"
#include "am_layout_v2.h"
#include "am_primitives.h"

#if !defined(__wasm32__)
#error "The browser bridge requires wasm32"
#endif

#ifndef AM_WASM_HAS_PROFILES
#error "The browser bridge requires the profile-aware mobile core"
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
_Static_assert(AM_PROFILE_LEGACY_V1 == 0 && AM_PROFILE_WAVE3_V1 == 1 && AM_PROFILE_UI_V1 == 2,
               "Web profile IDs are part of the wire ABI");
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
static AmAnimEngine wasm_anim;
static AmAnimOut wasm_anim_out[AM_ANIM_MAX_SLOTS];
static uint64_t tier_end;         /* First byte past the live tier's pages */
static AmAmbsHostGate wasm_ambs_gate;
static uint32_t wasm_ambs_region; /* Lazily grown 64 KiB page past tier_end */
static bool wasm_ambs_inited;
/* Wave 14C: Dedicated lazy 64 KiB page (heights[4096] + bit[4097] = 49,160 B <= 64 KiB)
 * plus always-valid 8-byte-aligned .bss result block (48 B, 0 B in .wasm binary). */
#define AM_WASM_VARLIST_MAX_ITEMS 4096U
#define AM_WASM_VARLIST_PAGE_USED (AM_WASM_VARLIST_MAX_ITEMS * 4U + (AM_WASM_VARLIST_MAX_ITEMS + 1U) * 8U)
static int64_t wasm_varlist_out[6];
static AmVarList wasm_varlist;
static uint32_t wasm_varlist_region;
static bool wasm_varlist_inited;

static uint32_t offset(const void *p) { return (uint32_t)(uintptr_t)p; }

static uint8_t *varlist_region(void) {
    if (wasm_varlist_region != 0U && (uint64_t)wasm_varlist_region >= tier_end) {
        return (uint8_t *)(uintptr_t)wasm_varlist_region;
    }
    size_t have = __builtin_wasm_memory_size(0);
    if ((uint64_t)have * AM_WASM_PAGE_BYTES < tier_end) return NULL;
    if (have + 1U > 65536U || __builtin_wasm_memory_grow(0, 1U) == (size_t)-1) return NULL;
    wasm_varlist_region = (uint32_t)(have * AM_WASM_PAGE_BYTES);
    return (uint8_t *)(uintptr_t)wasm_varlist_region;
}

static uint8_t *ambs_region(void) {
    if (wasm_ambs_region != 0U && (uint64_t)wasm_ambs_region >= tier_end) {
        return (uint8_t *)(uintptr_t)wasm_ambs_region;
    }
    size_t have = __builtin_wasm_memory_size(0);
    if ((uint64_t)have * AM_WASM_PAGE_BYTES < tier_end) return NULL;
    if (have + 1U > 65536U || __builtin_wasm_memory_grow(0, 1U) == (size_t)-1) return NULL;
    wasm_ambs_region = (uint32_t)(have * AM_WASM_PAGE_BYTES);
    return (uint8_t *)(uintptr_t)wasm_ambs_region;
}

#ifndef ALIEN_TOUCH_RELEASE
/* Dev-only AmDevTape plus the raw AMEV of the step turn awaiting commit. It
 * lives in pages grown past the tier's fresh-instance budget on the first
 * am_wasm_tape_start, so the contract v1 page counts are unchanged. */
typedef struct {
    AmDevTape tape;
    uint64_t pending_token;
    uint32_t pending_len;
    uint8_t pending[AM_DEV_TAPE_BUF_BYTES];
} AmWasmDevTape;

static AmWasmDevTape *dev_tape;   /* NULL until started on this instance */
static uint32_t dev_tape_region;  /* Grown region, reusable while above tier_end */
static bool tape_recording;

/* Reuse the grown region unless a larger tier now owns those pages. */
static AmWasmDevTape *tape_region(void) {
    if (dev_tape_region != 0U && (uint64_t)dev_tape_region >= tier_end) {
        return (AmWasmDevTape *)(uintptr_t)dev_tape_region;
    }
    size_t have = __builtin_wasm_memory_size(0);
    size_t need = (sizeof(AmWasmDevTape) + AM_WASM_PAGE_BYTES - 1U) / AM_WASM_PAGE_BYTES;
    if ((uint64_t)have * AM_WASM_PAGE_BYTES < tier_end) return NULL;
    if (have + need > 65536U || __builtin_wasm_memory_grow(0, need) == (size_t)-1) return NULL;
    dev_tape_region = (uint32_t)(have * AM_WASM_PAGE_BYTES);
    return (AmWasmDevTape *)(uintptr_t)dev_tape_region;
}

/* Stage an accepted step turn; it joins the tape only when its token commits. */
static void tape_stage(int32_t rc, const uint8_t *amev, uint32_t len,
                       const AmPatchEnvelope *patch, const AmMeasureEnvelope *measure) {
    if (!tape_recording || dev_tape == NULL) return;
    dev_tape->pending_len = 0U;
    if (rc != AM_STATUS_PATCH_PENDING && rc != AM_STATUS_MEASURE_PENDING) return;
    if (len == 0U || len > sizeof(dev_tape->pending)) {
        tape_recording = false;
        return;
    }
    am_memcpy(dev_tape->pending, amev, len);
    dev_tape->pending_len = len;
    dev_tape->pending_token = rc == AM_STATUS_PATCH_PENDING ? patch->pending_token : measure->pending_token;
}

/* Append the staged turn on commit; a full tape stops recording. */
static void tape_commit(uint64_t token) {
    if (dev_tape == NULL || dev_tape->pending_len == 0U) return;
    uint32_t len = dev_tape->pending_len;
    dev_tape->pending_len = 0U;
    if (tape_recording && dev_tape->pending_token == token &&
        am_dev_tape_record(&dev_tape->tape, dev_tape->pending, len) != AM_OK) {
        tape_recording = false;
    }
}
#endif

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
#ifdef ALIEN_TOUCH_RELEASE
    static const uint8_t pages[] = {22, 57, 110};
#else
    static const uint8_t pages[] = {23, 59, 116};
#endif
    return pages[tier];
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
    if (!am_profile_valid(profile) || cfg == NULL) return AM_ERR_INVALID;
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
    app = am_app_init_with_config_profile(profile, policy_mask, slab, slab_bytes, cfg);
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
    tier_end = end;
    am_ambs_gate_init(&wasm_ambs_gate, NULL, 0U);
    wasm_ambs_inited = true;
    wasm_varlist = (AmVarList){0};
    wasm_varlist_inited = false;
    am_memset(wasm_varlist_out, 0, sizeof(wasm_varlist_out));
    return AM_OK;
}

AM_WASM_EXPORT(am_wasm_destroy)
void am_wasm_destroy(void) {
    if (app != NULL) {
        am_app_destroy(app);
        am_memset(app, 0, sizeof(*app));
        app = NULL;
    }
    am_anim_init(&wasm_anim);
    am_memset(wasm_anim_out, 0, sizeof(wasm_anim_out));
    am_memset(&wasm_ambs_gate, 0, sizeof(wasm_ambs_gate));
    wasm_ambs_inited = false;
    if (wasm_varlist_region != 0U && (uint64_t)wasm_varlist_region >= tier_end) {
        am_memset((uint8_t *)(uintptr_t)wasm_varlist_region, 0, AM_WASM_VARLIST_PAGE_USED);
    }
    wasm_varlist = (AmVarList){0};
    wasm_varlist_inited = false;
    am_memset(wasm_varlist_out, 0, sizeof(wasm_varlist_out));
#ifndef ALIEN_TOUCH_RELEASE
    dev_tape = NULL;
    tape_recording = false;
#endif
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
#ifndef ALIEN_TOUCH_RELEASE
    tape_stage(rc, input(AM_WASM_BUF_AMEV), amev_len, &patch, &measure);
#endif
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
#ifndef ALIEN_TOUCH_RELEASE
    int32_t rc = am_app_commit(app, token);
    if (rc == AM_OK) tape_commit(token);
    return finish(rc);
#else
    return finish(am_app_commit(app, token));
#endif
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

#ifndef ALIEN_TOUCH_RELEASE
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

/* Flagged live reload (AM_RELOAD_FLAG_DIFF / AUTO_MIGRATE / FORCE_RESET) of the
 * staged BC buffer, with an optional staged viewport AMEV. */
AM_WASM_EXPORT(am_wasm_hot_reload_live)
int32_t am_wasm_hot_reload_live(uint32_t bc_len, uint32_t vp_len, uint32_t flags) {
    int32_t rc = check_ready(true);
    if (rc != AM_OK) return rc;
    if (bc_len > buf_caps[AM_WASM_BUF_BC] || vp_len > buf_caps[AM_WASM_BUF_AMEV]) return AM_ERR_INVALID;
    out = (AmWasmOut){0};
    AmPatchEnvelope patch;
    AmMeasureEnvelope measure;
    rc = am_app_hot_reload_live(app, input(AM_WASM_BUF_BC), bc_len,
                                vp_len ? input(AM_WASM_BUF_AMEV) : NULL, vp_len, flags,
                                &patch, &measure, NULL);
    return finish_turn(rc, &patch, &measure);
}

/* AMDP v1: the base AMBC and then the AMDP are staged back to back in the AMEV
 * buffer; the verified target AMBC is written to the BC buffer and borrowed
 * through out.ptr/out.len, ready for am_wasm_hot_reload_live(out.len, ...). */
AM_WASM_EXPORT(am_wasm_apply_delta)
int32_t am_wasm_apply_delta(uint32_t base_len, uint32_t amdp_len) {
    int32_t rc = check_ready(false);
    if (rc != AM_OK) return rc;
    if (base_len == 0U || amdp_len == 0U || base_len > buf_caps[AM_WASM_BUF_AMEV] ||
        amdp_len > buf_caps[AM_WASM_BUF_AMEV] - base_len) {
        return AM_ERR_INVALID;
    }
    out = (AmWasmOut){0};
    const uint8_t *ev = input(AM_WASM_BUF_AMEV);
    size_t len = 0U;
    rc = am_bc_apply_delta(ev, base_len, ev + base_len, amdp_len,
                           input(AM_WASM_BUF_BC), buf_caps[AM_WASM_BUF_BC], &len);
    if (rc == AM_OK) {
        out.ptr = buf_ptrs[AM_WASM_BUF_BC];
        out.len = (uint32_t)len;
    }
    return finish(rc);
}

/* Checkpoint the committed State and record every committed step turn. */
AM_WASM_EXPORT(am_wasm_tape_start)
int32_t am_wasm_tape_start(void) {
    int32_t rc = check_ready(false);
    if (rc != AM_OK) return rc;
    out = (AmWasmOut){0};
    tape_recording = false;
    AmWasmDevTape *t = tape_region();
    if (t == NULL) return finish(AM_ERR_OOM);
    am_memset(t, 0, sizeof(*t));
    am_dev_tape_init(&t->tape);
    dev_tape = t;
    rc = am_dev_tape_checkpoint(&t->tape, app);
    if (rc != AM_OK) {
        am_dev_tape_init(&t->tape);
        return finish(rc);
    }
    tape_recording = true;
    return finish(AM_OK);
}

/* Stop recording; the tape stays replayable. */
AM_WASM_EXPORT(am_wasm_tape_stop)
int32_t am_wasm_tape_stop(void) {
    if (app == NULL) return AM_ERR_INVALID;
    tape_recording = false;
    if (dev_tape != NULL) dev_tape->pending_len = 0U;
    return AM_OK;
}

AM_WASM_EXPORT(am_wasm_tape_count)
uint32_t am_wasm_tape_count(void) {
    return app != NULL && dev_tape != NULL ? dev_tape->tape.turn_count : 0U;
}

/* Replay the checkpoint and recorded turns through the staged BC buffer's
 * update(). On failure out.meta0 = turns replayed and out.meta1 = failed turn
 * index + 1 (0 when the reload failed before any turn ran). */
AM_WASM_EXPORT(am_wasm_tape_replay_reload)
int32_t am_wasm_tape_replay_reload(uint32_t bc_len, uint32_t flags) {
    int32_t rc = check_ready(true);
    if (rc != AM_OK) return rc;
    if (bc_len > buf_caps[AM_WASM_BUF_BC] || dev_tape == NULL || !dev_tape->tape.has_ckpt) {
        return AM_ERR_INVALID;
    }
    out = (AmWasmOut){0};
    AmPatchEnvelope patch;
    AmMeasureEnvelope measure;
    AmTapeReplayReport rep = {0};
    rep.failed_turn_idx = -1;
    dev_tape->pending_len = 0U;
    rc = am_dev_tape_replay_reload(app, &dev_tape->tape, input(AM_WASM_BUF_BC), bc_len, flags,
                                   &patch, &measure, &rep);
    if (rc < 0) {
        out.meta0 = rep.turns_replayed;
        out.meta1 = (uint32_t)(rep.failed_turn_idx + 1);
    }
    return finish_turn(rc, &patch, &measure);
}
#endif

/* ========================================================================= */
/* Wave 12A: Freestanding 120 Hz interruptible physics (am_anim)             */
/* ========================================================================= */

static uint32_t anim_pack(AmAnimHandle h) {
    return am_anim_handle_valid(h) ? (((uint32_t)h.generation << 16U) | (uint32_t)h.slot) : 0U;
}

static AmAnimHandle anim_unpack(uint32_t packed) {
    if (packed == 0U) return AM_ANIM_INVALID_HANDLE;
    AmAnimHandle h;
    h.slot = (uint16_t)(packed & 0xFFFFU);
    h.generation = (uint16_t)(packed >> 16U);
    return h;
}

AM_WASM_EXPORT(am_wasm_anim_start_spring)
uint32_t am_wasm_anim_start_spring(uint32_t node_id, uint32_t prop_kind, uint32_t value_format,
                                   double pos, double vel, double target,
                                   double stiffness, double damping) {
    if (wasm_anim.next_gen == 0U) am_anim_init(&wasm_anim);
    if (prop_kind > 255U || (value_format != AM_ANIM_FMT_Q4 && value_format != AM_ANIM_FMT_Q8)) return 0U;
    AmSpringConfig cfg = {stiffness, damping, 1.0, AM_ANIM_DEFAULT_POS_EPS, AM_ANIM_DEFAULT_VEL_EPS};
    return anim_pack(am_anim_spring_start(&wasm_anim, node_id, (uint8_t)prop_kind,
                                          (uint8_t)value_format, pos, vel, target, cfg));
}

AM_WASM_EXPORT(am_wasm_anim_retarget_spring)
int32_t am_wasm_anim_retarget_spring(uint32_t packed, double new_target) {
    return am_anim_spring_retarget(&wasm_anim, anim_unpack(packed), new_target) ? 1 : 0;
}

AM_WASM_EXPORT(am_wasm_anim_cancel)
int32_t am_wasm_anim_cancel(uint32_t packed) {
    return am_anim_cancel(&wasm_anim, anim_unpack(packed)) ? 1 : 0;
}

AM_WASM_EXPORT(am_wasm_anim_active_count)
uint32_t am_wasm_anim_active_count(void) {
    return am_anim_active_count(&wasm_anim);
}

AM_WASM_EXPORT(am_wasm_anim_tick)
uint32_t am_wasm_anim_tick(uint32_t dt_us) {
    return am_anim_tick(&wasm_anim, dt_us, wasm_anim_out, AM_ANIM_MAX_SLOTS);
}

AM_WASM_EXPORT(am_wasm_anim_out_ptr)
uint32_t am_wasm_anim_out_ptr(void) {
    return offset(wasm_anim_out);
}

/* ========================================================================= */
/* Wave 13B: Universal monotonic AMBS v2 chunk + gated direct AMBP transport */
/* ========================================================================= */

AM_WASM_EXPORT(am_wasm_ambs_admit_direct)
int32_t am_wasm_ambs_admit_direct(uint32_t bp_len) {
    if (app == NULL || !wasm_ambs_inited || bp_len > buf_caps[AM_WASM_BUF_AMEV]) {
        return AM_ERR_INVALID;
    }
    out = (AmWasmOut){0};
    uint32_t epoch = 0U, seq = 0U;
    int rc = am_ambs_gate_admit_direct(&wasm_ambs_gate, input(AM_WASM_BUF_AMEV), bp_len, &epoch, &seq);
    if (rc == AM_OK) {
        out.meta0 = epoch;
        out.meta1 = seq;
    }
    return finish(rc);
}

AM_WASM_EXPORT(am_wasm_ambs_commit_direct)
int32_t am_wasm_ambs_commit_direct(uint32_t epoch, uint32_t seq) {
    if (app == NULL || !wasm_ambs_inited) return AM_ERR_INVALID;
    return am_ambs_gate_commit_direct(&wasm_ambs_gate, epoch, seq);
}

AM_WASM_EXPORT(am_wasm_ambs_feed)
int32_t am_wasm_ambs_feed(uint32_t chunk_len) {
    if (app == NULL || !wasm_ambs_inited || chunk_len == 0U || chunk_len > buf_caps[AM_WASM_BUF_AMEV]) {
        return AM_ERR_INVALID;
    }
    out = (AmWasmOut){0};
    if (wasm_ambs_gate.dst == NULL) {
        uint8_t *dst = ambs_region();
        if (dst == NULL) return finish(AM_ERR_OOM);
        wasm_ambs_gate.dst = dst;
        wasm_ambs_gate.dst_cap = AM_WASM_PAGE_BYTES;
        wasm_ambs_gate.reader.dst = dst;
        wasm_ambs_gate.reader.dst_cap = AM_WASM_PAGE_BYTES;
    }
    const uint8_t *bp = NULL;
    uint32_t bp_len = 0U, epoch = 0U, seq = 0U;
    int rc = am_ambs_gate_feed_chunk(&wasm_ambs_gate, input(AM_WASM_BUF_AMEV), chunk_len,
                                     &bp, &bp_len, &epoch, &seq);
    if (rc == AM_OK) {
        out.ptr = offset(bp);
        out.len = bp_len;
        out.meta0 = epoch;
        out.meta1 = seq;
    }
    return finish(rc);
}

AM_WASM_EXPORT(am_wasm_ambs_commit)
int32_t am_wasm_ambs_commit(uint32_t epoch, uint32_t seq) {
    if (app == NULL || !wasm_ambs_inited) return AM_ERR_INVALID;
    return am_ambs_gate_commit_ambs(&wasm_ambs_gate, epoch, seq);
}

AM_WASM_EXPORT(am_wasm_ambs_abort)
int32_t am_wasm_ambs_abort(void) {
    if (app == NULL || !wasm_ambs_inited) return AM_ERR_INVALID;
    am_ambs_gate_abort_inflight(&wasm_ambs_gate);
    return AM_OK;
}

/* ========================================================================= */
/* Wave 14C: Variable-Height LazyList (AmVarList) & Native Primitives         */
/* ========================================================================= */

AM_WASM_EXPORT(am_wasm_varlist_out_ptr)
uint32_t am_wasm_varlist_out_ptr(void) {
    return offset(wasm_varlist_out);
}

AM_WASM_EXPORT(am_wasm_varlist_init)
int32_t am_wasm_varlist_init(uint32_t count, int32_t default_h_q4) {
    if (app == NULL || count == 0U || count > AM_WASM_VARLIST_MAX_ITEMS) {
        return AM_ERR_INVALID;
    }
    uint8_t *pg = varlist_region();
    if (pg == NULL) return AM_ERR_OOM;
    int32_t *heights = (int32_t *)(void *)pg;
    int64_t *bit = (int64_t *)(void *)(pg + AM_WASM_VARLIST_MAX_ITEMS * 4U);
    AmVarList next = {0};
    int rc = am_varlist_init(&next, heights, bit, AM_WASM_VARLIST_MAX_ITEMS, count, NULL, default_h_q4);
    if (rc != AM_OK) return rc;
    wasm_varlist = next;
    wasm_varlist_inited = true;
    return AM_OK;
}

AM_WASM_EXPORT(am_wasm_varlist_set_height_anchored)
int32_t am_wasm_varlist_set_height_anchored(uint32_t idx, int32_t new_h_q4, uint32_t anchor_idx,
                                            int64_t old_scroll_q4, int64_t viewport_h_q4) {
    if (app == NULL || !wasm_varlist_inited) {
        am_memset(wasm_varlist_out, 0, sizeof(wasm_varlist_out));
        return AM_ERR_INVALID;
    }
    int64_t delta = 0, new_scroll = 0;
    int rc = am_varlist_set_height_anchored(&wasm_varlist, idx, new_h_q4, anchor_idx,
                                            old_scroll_q4, viewport_h_q4, &delta, &new_scroll);
    if (rc != AM_OK) {
        am_memset(wasm_varlist_out, 0, sizeof(wasm_varlist_out));
        return rc;
    }
    am_memset(wasm_varlist_out, 0, sizeof(wasm_varlist_out));
    wasm_varlist_out[0] = delta;
    wasm_varlist_out[1] = new_scroll;
    return AM_OK;
}

AM_WASM_EXPORT(am_wasm_varlist_window)
int32_t am_wasm_varlist_window(int64_t scroll_y_q4, int64_t viewport_h_q4, uint32_t overscan) {
    am_memset(wasm_varlist_out, 0, sizeof(wasm_varlist_out));
    if (app == NULL || !wasm_varlist_inited) return AM_ERR_INVALID;
    AmVarListWindow win = {0};
    int rc = am_varlist_window_checked(&wasm_varlist, scroll_y_q4, viewport_h_q4, overscan, &win);
    if (rc != AM_OK) return rc;
    wasm_varlist_out[0] = (int64_t)win.first_idx;
    wasm_varlist_out[1] = (int64_t)win.end_idx;
    wasm_varlist_out[2] = win.window_origin_y_q4;
    wasm_varlist_out[3] = win.content_h_q4;
    wasm_varlist_out[4] = win.max_scroll_q4;
    wasm_varlist_out[5] = win.clamped_scroll_q4;
    return AM_OK;
}

static inline void read_prim_section_at(const uint8_t *buf, uint32_t i, AmPrimSection *out_s) {
    const uint8_t *p = buf + (size_t)i * 24U;
    am_memcpy(&out_s->id, p, 8U);
    am_memcpy(&out_s->top, p + 8U, 8U);
    am_memcpy(&out_s->height, p + 16U, 8U);
}

/* Streaming 0-stack binary search over AM_WASM_BUF_AMEV (<= 256 records x 24 B = 6,144 B). */
AM_WASM_EXPORT(am_wasm_prim_sticky_header)
int32_t am_wasm_prim_sticky_header(uint32_t section_count, int64_t scroll_y_q4) {
    am_memset(wasm_varlist_out, 0, sizeof(wasm_varlist_out));
    if (app == NULL) return AM_ERR_INVALID;
    if (scroll_y_q4 < -AM_VARLIST_COORD_MAX || scroll_y_q4 > AM_VARLIST_COORD_MAX) {
        return AM_ERR_INVALID;
    }
    if (section_count == 0U) return 0;
    if (section_count > 256U || (uint64_t)section_count * 24U > buf_caps[AM_WASM_BUF_AMEV]) {
        return AM_ERR_INVALID;
    }
    const uint8_t *buf = input(AM_WASM_BUF_AMEV);
    int64_t prev_top = -AM_VARLIST_COORD_MAX;
    for (uint32_t i = 0U; i < section_count; ++i) {
        AmPrimSection s;
        read_prim_section_at(buf, i, &s);
        if (s.top < -AM_VARLIST_COORD_MAX || s.top > AM_VARLIST_COORD_MAX ||
            s.height < 0 || s.height > AM_PRIM_MAX_EXTENT_Q4 ||
            (i > 0U && s.top < prev_top)) {
            return AM_ERR_INVALID;
        }
        prev_top = s.top;
    }
    uint32_t lo = 0U, hi = section_count;
    while (lo < hi) {
        uint32_t mid = lo + (hi - lo) / 2U;
        AmPrimSection sm;
        read_prim_section_at(buf, mid, &sm);
        if (sm.top <= scroll_y_q4) lo = mid + 1U;
        else hi = mid;
    }
    if (lo == 0U) return 0;
    AmPrimSection cur;
    read_prim_section_at(buf, lo - 1U, &cur);
    int64_t push = 0;
    if (lo < section_count) {
        AmPrimSection nxt;
        read_prim_section_at(buf, lo, &nxt);
        uint64_t gap = (uint64_t)nxt.top - (uint64_t)scroll_y_q4;
        if (gap < (uint64_t)cur.height) push = (int64_t)gap - cur.height;
    }
    wasm_varlist_out[0] = cur.id;
    wasm_varlist_out[1] = push;
    return 1;
}

AM_WASM_EXPORT(am_wasm_prim_pull_step)
int64_t am_wasm_prim_pull_step(int64_t state, int32_t ev, int64_t drag_q4) {
    return am_prim_pull_step(state, (AmPrimEvent)ev, drag_q4);
}

AM_WASM_EXPORT(am_wasm_prim_sheet_step)
int64_t am_wasm_prim_sheet_step(int64_t state, int32_t ev, int64_t y_q4, int64_t vel_q4,
                                int64_t vp_h_q4, int64_t kb_q4, int64_t peek_q4,
                                int64_t top_q4, int32_t dismiss) {
    return am_prim_sheet_step(state, (AmPrimEvent)ev, y_q4, vel_q4, vp_h_q4, kb_q4,
                              peek_q4, top_q4, dismiss != 0);
}

AM_WASM_EXPORT(am_wasm_prim_swipe_step)
int64_t am_wasm_prim_swipe_step(int64_t state, int32_t ev, int64_t travel_q4,
                                int64_t row_w_q4, int64_t action_w_q4) {
    return am_prim_swipe_step(state, (AmPrimEvent)ev, travel_q4, row_w_q4, action_w_q4);
}
