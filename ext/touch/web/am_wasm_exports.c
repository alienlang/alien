/* Freestanding wasm32 bridge. The host owns the instance and writes only to
 * the input buffers; output pointers are borrowed until admission. */
#include "am_runtime.h"
#ifndef AM_WASM_AOT_ONLY
#include "am_anim.h"
#include "am_ambp_stream.h"
#include "am_layout_v2.h"
#include "am_primitives.h"
#endif

#if !defined(__wasm32__) || !defined(AM_WASM_HAS_PROFILES)
#error "The browser bridge requires wasm32 and profile-aware mobile core"
#endif

#define AM_WASM_EXPORT(name) __attribute__((export_name(#name)))
#define AM_WASM_PAGE_BYTES 65536U

typedef enum { AM_WASM_BUF_BC = 0, AM_WASM_BUF_AMEV = 1, AM_WASM_BUF_AMMR = 2, AM_WASM_BUF_COUNT = 3 } AmWasmBufKind;
typedef enum { AM_WASM_STATE_UNINIT = 0, AM_WASM_STATE_IDLE_NO_CODE = 1, AM_WASM_STATE_IDLE_READY = 2, AM_WASM_STATE_MEASURE = 3, AM_WASM_STATE_PATCH = 4 } AmWasmTurnState;
enum { AM_WASM_OUT_NONE = 0, AM_WASM_OUT_HAS_PATCH = 1, AM_WASM_OUT_HAS_MEASURE = 2, AM_WASM_OUT_HAS_EFFECTS = 4 };
/* meta0: measure_env_gen (patch/measure) or code_epoch (effects); meta1: code_epoch (patch) or round (measure). */
typedef struct { int32_t status; uint32_t flags; uint64_t pending_token; uint32_t ptr, len, meta0, meta1; } AmWasmOut;

_Static_assert(AM_MAX_TREE_DEPTH == 256 && AM_MAX_CALL_DEPTH == 256 && AM_AMST_MAX_DEPTH == 64 &&
               AM_PROFILE_LEGACY_V1 == 0 && AM_PROFILE_WAVE3_V1 == 1 && AM_PROFILE_UI_V1 == 2,
               "Re-audit Wasm stack bounds and profile ABI if core depth/profile constants change");
_Static_assert(sizeof(AmWasmOut) == 32 && offsetof(AmWasmOut, status) == 0 && offsetof(AmWasmOut, flags) == 4 &&
               offsetof(AmWasmOut, pending_token) == 8 && offsetof(AmWasmOut, ptr) == 16 &&
               offsetof(AmWasmOut, len) == 20 && offsetof(AmWasmOut, meta0) == 24 && offsetof(AmWasmOut, meta1) == 28, "AmWasmOut ABI");

void *memcpy(void *dst, const void *src, size_t n) { return am_memcpy(dst, src, n); }
void *memmove(void *dst, const void *src, size_t n) { return am_memmove(dst, src, n); }
void *memset(void *dst, int c, size_t n) { return am_memset(dst, c, n); }

extern unsigned char __heap_base;
static AmApp *app;
static AmWasmOut out;
static uint32_t instance_gen, buf_ptrs[AM_WASM_BUF_COUNT], buf_caps[AM_WASM_BUF_COUNT];

static uint32_t offset(const void *p) { return (uint32_t)(uintptr_t)p; }
static uint8_t *input(AmWasmBufKind k) { return (uint8_t *)(uintptr_t)buf_ptrs[k]; }
static int32_t finish(int32_t status) { out.status = status; return status; }

#ifndef AM_WASM_AOT_ONLY
#define AM_WASM_VARLIST_MAX_ITEMS 4096U
#define AM_WASM_VARLIST_PAGE_USED (AM_WASM_VARLIST_MAX_ITEMS * 4U + (AM_WASM_VARLIST_MAX_ITEMS + 1U) * 8U)
static AmAnimEngine wasm_anim;
static AmAnimOut wasm_anim_out[AM_ANIM_MAX_SLOTS];
static uint64_t tier_end;
static AmAmbsHostGate wasm_ambs_gate;
static uint32_t wasm_ambs_region, wasm_varlist_region;
static bool wasm_ambs_inited, wasm_varlist_inited;
static int64_t wasm_varlist_out[6];
static AmVarList wasm_varlist;

static uint8_t *lazy_region(uint32_t *slot, size_t need) {
    if (*slot != 0U && (uint64_t)*slot >= tier_end) return (uint8_t *)(uintptr_t)*slot;
    size_t have = __builtin_wasm_memory_size(0);
    if ((uint64_t)have * AM_WASM_PAGE_BYTES < tier_end || have + need > 65536U || __builtin_wasm_memory_grow(0, need) == (size_t)-1) return NULL;
    *slot = (uint32_t)(have * AM_WASM_PAGE_BYTES);
    return (uint8_t *)(uintptr_t)*slot;
}
#endif

#if !defined(AM_WASM_AOT_ONLY) && !defined(ALIEN_TOUCH_RELEASE)
typedef struct { AmDevTape tape; uint64_t pending_token; uint32_t pending_len; uint8_t pending[AM_DEV_TAPE_BUF_BYTES]; } AmWasmDevTape;
static AmWasmDevTape *dev_tape;
static uint32_t dev_tape_region;
static bool tape_recording;

static void tape_stage(int32_t rc, const uint8_t *amev, uint32_t len, const AmPatchEnvelope *patch, const AmMeasureEnvelope *measure) {
    if (!tape_recording || dev_tape == NULL) return;
    dev_tape->pending_len = 0U;
    if (rc != AM_STATUS_PATCH_PENDING && rc != AM_STATUS_MEASURE_PENDING) return;
    if (len == 0U || len > sizeof(dev_tape->pending)) { tape_recording = false; return; }
    am_memcpy(dev_tape->pending, amev, len); dev_tape->pending_len = len;
    dev_tape->pending_token = rc == AM_STATUS_PATCH_PENDING ? patch->pending_token : measure->pending_token;
}
static void tape_commit(uint64_t token) {
    if (dev_tape == NULL || dev_tape->pending_len == 0U) return;
    uint32_t len = dev_tape->pending_len; dev_tape->pending_len = 0U;
    if (tape_recording && dev_tape->pending_token == token && am_dev_tape_record(&dev_tape->tape, dev_tape->pending, len) != AM_OK) tape_recording = false;
}
#endif

static const AmSlabConfig *tier_config(uint32_t tier) {
    if (tier == 0U) return &AM_SLAB_WIDGET;
    if (tier == 1U) return &AM_SLAB_COMPACT;
    if (tier == 2U) return &AM_SLAB_FEED;
    return NULL;
}
static size_t tier_pages(uint32_t tier) {
#ifdef AM_WASM_AOT_ONLY
    static const uint8_t pages[] = {22, 46, 94};
#elif defined(ALIEN_TOUCH_RELEASE)
    static const uint8_t pages[] = {22, 57, 110};
#else
    static const uint8_t pages[] = {23, 59, 116};
#endif
    return pages[tier];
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

AM_WASM_EXPORT(am_wasm_turn_state) uint32_t am_wasm_turn_state(void) {
    if (app == NULL) return AM_WASM_STATE_UNINIT;
    if (app->turn_state == AM_TURN_MEASURE) return AM_WASM_STATE_MEASURE;
    if (app->turn_state == AM_TURN_PATCH) return AM_WASM_STATE_PATCH;
    return app->code[app->code_active].loaded ? AM_WASM_STATE_IDLE_READY : AM_WASM_STATE_IDLE_NO_CODE;
}
static int32_t check_ready(bool effects_block) {
    uint32_t st = am_wasm_turn_state();
    if (st < AM_WASM_STATE_IDLE_READY) return AM_ERR_INVALID;
    if (st != AM_WASM_STATE_IDLE_READY) return AM_ERR_PENDING;
    if (effects_block && app->unacked_effects) return AM_ERR_EFFECTS_PENDING;
    return AM_OK;
}

AM_WASM_EXPORT(am_wasm_init) int32_t am_wasm_init(uint32_t profile, uint32_t policy_mask, uint32_t tier) {
    if (app != NULL) return AM_ERR_BUSY;
    const AmSlabConfig *cfg = tier_config(tier);
    if (!am_profile_valid(profile) || cfg == NULL) return AM_ERR_INVALID;
    out = (AmWasmOut){0};
    uint32_t mr_cap = AM_AMMR_HDR_SIZE + 12U * AM_MAX_MEASURE_BATCH;
    size_t slab_bytes = am_app_required_bytes_for(cfg), pages = tier_pages(tier);
    uint64_t end = (uint64_t)pages * AM_WASM_PAGE_BYTES, base = ((uint64_t)offset(&__heap_base) + 15U) & ~UINT64_C(15);
#ifdef AM_WASM_AOT_ONLY
    uint64_t ev = base + slab_bytes;
#else
    uint64_t bc = base + slab_bytes, ev = bc + cfg->bc_max_bytes;
#endif
    if (slab_bytes == 0U || ev + mr_cap + AM_AMEV_HDR_SIZE > end) return finish(AM_ERR_OOM);
    uint64_t room = end - ev - mr_cap;
    uint32_t ev_cap = room < AM_EVENT_BUF_MAX_BYTES ? (uint32_t)room : AM_EVENT_BUF_MAX_BYTES;
    uint64_t mr = ev + ev_cap;
    size_t have = __builtin_wasm_memory_size(0);
    if (pages > have && __builtin_wasm_memory_grow(0, pages - have) == (size_t)-1) return finish(AM_ERR_OOM);
    app = am_app_init_with_config_profile(profile, policy_mask, (void *)(uintptr_t)base, slab_bytes, cfg);
    if (app == NULL) return finish(AM_ERR_OOM);
    /* Start pending tokens above 2^32 so JS callers immediately catch 32-bit truncation. */
    app->next_token |= UINT64_C(1) << 32;
#ifndef AM_WASM_AOT_ONLY
    buf_ptrs[AM_WASM_BUF_BC] = (uint32_t)bc; buf_caps[AM_WASM_BUF_BC] = cfg->bc_max_bytes; tier_end = end;
    am_ambs_gate_init(&wasm_ambs_gate, NULL, 0U); wasm_ambs_inited = true;
    wasm_varlist = (AmVarList){0}; wasm_varlist_inited = false; am_memset(wasm_varlist_out, 0, sizeof(wasm_varlist_out));
#endif
    buf_ptrs[AM_WASM_BUF_AMEV] = (uint32_t)ev; buf_ptrs[AM_WASM_BUF_AMMR] = (uint32_t)mr;
    buf_caps[AM_WASM_BUF_AMEV] = ev_cap; buf_caps[AM_WASM_BUF_AMMR] = mr_cap;
    return AM_OK;
}

AM_WASM_EXPORT(am_wasm_destroy) void am_wasm_destroy(void) {
    if (app != NULL) { am_app_destroy(app); am_memset(app, 0, sizeof(*app)); app = NULL; }
#ifndef AM_WASM_AOT_ONLY
    am_anim_init(&wasm_anim); am_memset(wasm_anim_out, 0, sizeof(wasm_anim_out));
    am_memset(&wasm_ambs_gate, 0, sizeof(wasm_ambs_gate)); wasm_ambs_inited = false;
    if (wasm_varlist_region != 0U && (uint64_t)wasm_varlist_region >= tier_end) am_memset((uint8_t *)(uintptr_t)wasm_varlist_region, 0, AM_WASM_VARLIST_PAGE_USED);
    wasm_varlist = (AmVarList){0}; wasm_varlist_inited = false; am_memset(wasm_varlist_out, 0, sizeof(wasm_varlist_out));
#ifndef ALIEN_TOUCH_RELEASE
    dev_tape = NULL; tape_recording = false;
#endif
#endif
    instance_gen++; out = (AmWasmOut){0};
}

AM_WASM_EXPORT(am_wasm_instance_gen) uint32_t am_wasm_instance_gen(void) { return instance_gen; }
AM_WASM_EXPORT(am_wasm_out_ptr) uint32_t am_wasm_out_ptr(void) { return offset(&out); }
AM_WASM_EXPORT(am_wasm_buf_ptr) uint32_t am_wasm_buf_ptr(uint32_t k) { return app != NULL && k < AM_WASM_BUF_COUNT ? buf_ptrs[k] : 0U; }
AM_WASM_EXPORT(am_wasm_buf_cap) uint32_t am_wasm_buf_cap(uint32_t k) { return app != NULL && k < AM_WASM_BUF_COUNT ? buf_caps[k] : 0U; }
AM_WASM_EXPORT(am_wasm_committed_view_epoch) uint32_t am_wasm_committed_view_epoch(void) { return am_app_committed_view_epoch(app); }
AM_WASM_EXPORT(am_wasm_committed_code_epoch) uint32_t am_wasm_committed_code_epoch(void) { return am_app_committed_code_epoch(app); }
AM_WASM_EXPORT(am_wasm_committed_frame_seq) uint32_t am_wasm_committed_frame_seq(void) { return am_app_committed_frame_seq(app); }

AM_WASM_EXPORT(am_wasm_step) int32_t am_wasm_step(uint32_t amev_len) {
    int32_t rc = check_ready(true); if (rc != AM_OK) return rc;
    if (amev_len > buf_caps[AM_WASM_BUF_AMEV]) return AM_ERR_INVALID;
    out = (AmWasmOut){0}; AmPatchEnvelope patch; AmMeasureEnvelope measure;
    rc = am_app_step(app, input(AM_WASM_BUF_AMEV), amev_len, &patch, &measure);
#if !defined(AM_WASM_AOT_ONLY) && !defined(ALIEN_TOUCH_RELEASE)
    tape_stage(rc, input(AM_WASM_BUF_AMEV), amev_len, &patch, &measure);
#endif
    return finish_turn(rc, &patch, &measure);
}
AM_WASM_EXPORT(am_wasm_provide_measures) int32_t am_wasm_provide_measures(uint64_t token, uint32_t ammr_len) {
    if (am_wasm_turn_state() != AM_WASM_STATE_MEASURE || token != app->turn.token || ammr_len > buf_caps[AM_WASM_BUF_AMMR]) return AM_ERR_INVALID;
    out = (AmWasmOut){0}; AmPatchEnvelope patch; AmMeasureEnvelope measure;
    return finish_turn(am_app_provide_measures(app, token, input(AM_WASM_BUF_AMMR), ammr_len, &patch, &measure), &patch, &measure);
}
AM_WASM_EXPORT(am_wasm_commit) int32_t am_wasm_commit(uint64_t token) {
    if (am_wasm_turn_state() != AM_WASM_STATE_PATCH || token != app->turn.token) return AM_ERR_INVALID;
    out = (AmWasmOut){0}; int32_t rc = am_app_commit(app, token);
#if !defined(AM_WASM_AOT_ONLY) && !defined(ALIEN_TOUCH_RELEASE)
    if (rc == AM_OK) tape_commit(token);
#endif
    return finish(rc);
}
AM_WASM_EXPORT(am_wasm_abort) int32_t am_wasm_abort(uint64_t token, uint32_t reason) {
    uint32_t st = am_wasm_turn_state();
    if ((st != AM_WASM_STATE_MEASURE && st != AM_WASM_STATE_PATCH) || token != app->turn.token ||
        (reason != AM_ABORT_VALIDATION && reason != AM_ABORT_HOST_RESET)) return AM_ERR_INVALID;
    out = (AmWasmOut){0}; return finish(am_app_abort(app, token, (AmAbortReason)reason));
}
AM_WASM_EXPORT(am_wasm_emit_recovery_reset) int32_t am_wasm_emit_recovery_reset(void) {
    int32_t rc = check_ready(true); if (rc != AM_OK) return rc;
    if (!app->has_tree) return AM_ERR_INVALID;
    out = (AmWasmOut){0}; AmPatchEnvelope patch;
    return finish_turn(am_app_emit_recovery_reset(app, &patch), &patch, NULL);
}
AM_WASM_EXPORT(am_wasm_read_effects) int32_t am_wasm_read_effects(void) {
    int32_t rc = check_ready(false); if (rc != AM_OK) return rc;
    out = (AmWasmOut){0}; const uint8_t *effects; uint32_t len;
    rc = am_app_read_effects(app, &effects, &len);
    if (rc == AM_OK && len != 0U) { out.flags = AM_WASM_OUT_HAS_EFFECTS; out.ptr = offset(effects); out.len = len; out.meta0 = app->committed_code_epoch; }
    return finish(rc);
}
AM_WASM_EXPORT(am_wasm_ack_effects) int32_t am_wasm_ack_effects(void) {
    int32_t rc = check_ready(false); if (rc != AM_OK) return rc;
    out = (AmWasmOut){0}; return finish(am_app_ack_effects(app));
}

#ifndef AM_WASM_AOT_ONLY
AM_WASM_EXPORT(am_wasm_load_bytecode) int32_t am_wasm_load_bytecode(uint32_t bc_len) {
    uint32_t st = am_wasm_turn_state();
    if (st == AM_WASM_STATE_UNINIT) return AM_ERR_INVALID;
    if (st != AM_WASM_STATE_IDLE_NO_CODE) return AM_ERR_BUSY;
    if (bc_len > buf_caps[AM_WASM_BUF_BC]) return AM_ERR_INVALID;
    out = (AmWasmOut){0}; return finish(am_app_load_bytecode(app, input(AM_WASM_BUF_BC), bc_len));
}

#ifndef ALIEN_TOUCH_RELEASE
static int32_t reload_turn(uint32_t bc_len, uint32_t vp_len, bool live, uint32_t flags) {
    int32_t rc = check_ready(true); if (rc != AM_OK) return rc;
    if (bc_len > buf_caps[AM_WASM_BUF_BC] || vp_len > buf_caps[AM_WASM_BUF_AMEV]) return AM_ERR_INVALID;
    out = (AmWasmOut){0}; AmPatchEnvelope patch; AmMeasureEnvelope measure;
    const uint8_t *vp = vp_len ? input(AM_WASM_BUF_AMEV) : NULL;
    rc = live ? am_app_hot_reload_live(app, input(AM_WASM_BUF_BC), bc_len, vp, vp_len, flags, &patch, &measure, NULL)
              : am_app_hot_reload(app, input(AM_WASM_BUF_BC), bc_len, vp, vp_len, &patch, &measure);
    return finish_turn(rc, &patch, &measure);
}
AM_WASM_EXPORT(am_wasm_hot_reload) int32_t am_wasm_hot_reload(uint32_t bc_len, uint32_t vp_len) { return reload_turn(bc_len, vp_len, false, 0U); }
AM_WASM_EXPORT(am_wasm_hot_reload_live) int32_t am_wasm_hot_reload_live(uint32_t bc_len, uint32_t vp_len, uint32_t flags) { return reload_turn(bc_len, vp_len, true, flags); }
AM_WASM_EXPORT(am_wasm_apply_delta) int32_t am_wasm_apply_delta(uint32_t base_len, uint32_t amdp_len) {
    int32_t rc = check_ready(false); if (rc != AM_OK) return rc;
    if (base_len == 0U || amdp_len == 0U || base_len > buf_caps[AM_WASM_BUF_AMEV] || amdp_len > buf_caps[AM_WASM_BUF_AMEV] - base_len) return AM_ERR_INVALID;
    out = (AmWasmOut){0}; const uint8_t *ev = input(AM_WASM_BUF_AMEV); size_t len = 0U;
    rc = am_bc_apply_delta(ev, base_len, ev + base_len, amdp_len, input(AM_WASM_BUF_BC), buf_caps[AM_WASM_BUF_BC], &len);
    if (rc == AM_OK) { out.ptr = buf_ptrs[AM_WASM_BUF_BC]; out.len = (uint32_t)len; }
    return finish(rc);
}
AM_WASM_EXPORT(am_wasm_tape_start) int32_t am_wasm_tape_start(void) {
    int32_t rc = check_ready(false); if (rc != AM_OK) return rc;
    out = (AmWasmOut){0}; tape_recording = false;
    AmWasmDevTape *t = (AmWasmDevTape *)(void *)lazy_region(&dev_tape_region, (sizeof(AmWasmDevTape) + AM_WASM_PAGE_BYTES - 1U) / AM_WASM_PAGE_BYTES);
    if (t == NULL) return finish(AM_ERR_OOM);
    am_memset(t, 0, sizeof(*t)); am_dev_tape_init(&t->tape); dev_tape = t;
    rc = am_dev_tape_checkpoint(&t->tape, app);
    if (rc != AM_OK) { am_dev_tape_init(&t->tape); return finish(rc); }
    tape_recording = true; return finish(AM_OK);
}
AM_WASM_EXPORT(am_wasm_tape_stop) int32_t am_wasm_tape_stop(void) {
    if (app == NULL) return AM_ERR_INVALID;
    tape_recording = false; if (dev_tape != NULL) dev_tape->pending_len = 0U; return AM_OK;
}
AM_WASM_EXPORT(am_wasm_tape_count) uint32_t am_wasm_tape_count(void) { return app != NULL && dev_tape != NULL ? dev_tape->tape.turn_count : 0U; }
AM_WASM_EXPORT(am_wasm_tape_replay_reload) int32_t am_wasm_tape_replay_reload(uint32_t bc_len, uint32_t flags) {
    int32_t rc = check_ready(true); if (rc != AM_OK) return rc;
    if (bc_len > buf_caps[AM_WASM_BUF_BC] || dev_tape == NULL || !dev_tape->tape.has_ckpt) return AM_ERR_INVALID;
    out = (AmWasmOut){0}; AmPatchEnvelope patch; AmMeasureEnvelope measure;
    AmTapeReplayReport rep = {0}; rep.failed_turn_idx = -1; dev_tape->pending_len = 0U;
    rc = am_dev_tape_replay_reload(app, &dev_tape->tape, input(AM_WASM_BUF_BC), bc_len, flags, &patch, &measure, &rep);
    /* On failure: meta0 = turns_replayed; meta1 (offset 28) = failed_turn_idx + 1 (0 if none). */
    if (rc < 0) { out.meta0 = rep.turns_replayed; out.meta1 = (uint32_t)(rep.failed_turn_idx + 1); }
    return finish_turn(rc, &patch, &measure);
}
#endif

static uint32_t anim_pack(AmAnimHandle h) { return am_anim_handle_valid(h) ? (((uint32_t)h.generation << 16U) | h.slot) : 0U; }
static AmAnimHandle anim_unpack(uint32_t p) { return p ? (AmAnimHandle){(uint16_t)(p & 0xFFFFU), (uint16_t)(p >> 16U)} : AM_ANIM_INVALID_HANDLE; }
AM_WASM_EXPORT(am_wasm_anim_start_spring) uint32_t am_wasm_anim_start_spring(uint32_t nid, uint32_t pk, uint32_t fmt, double pos, double vel, double tgt, double k, double d) {
    if (wasm_anim.next_gen == 0U) am_anim_init(&wasm_anim);
    if (pk > 255U || (fmt != AM_ANIM_FMT_Q4 && fmt != AM_ANIM_FMT_Q8)) return 0U;
    return anim_pack(am_anim_spring_start(&wasm_anim, nid, (uint8_t)pk, (uint8_t)fmt, pos, vel, tgt, (AmSpringConfig){k, d, 1.0, AM_ANIM_DEFAULT_POS_EPS, AM_ANIM_DEFAULT_VEL_EPS}));
}
AM_WASM_EXPORT(am_wasm_anim_retarget_spring) int32_t am_wasm_anim_retarget_spring(uint32_t p, double t) { return am_anim_spring_retarget(&wasm_anim, anim_unpack(p), t) ? 1 : 0; }
AM_WASM_EXPORT(am_wasm_anim_cancel) int32_t am_wasm_anim_cancel(uint32_t p) { return am_anim_cancel(&wasm_anim, anim_unpack(p)) ? 1 : 0; }
AM_WASM_EXPORT(am_wasm_anim_active_count) uint32_t am_wasm_anim_active_count(void) { return am_anim_active_count(&wasm_anim); }
AM_WASM_EXPORT(am_wasm_anim_tick) uint32_t am_wasm_anim_tick(uint32_t dt_us) { return am_anim_tick(&wasm_anim, dt_us, wasm_anim_out, AM_ANIM_MAX_SLOTS); }
AM_WASM_EXPORT(am_wasm_anim_out_ptr) uint32_t am_wasm_anim_out_ptr(void) { return offset(wasm_anim_out); }

AM_WASM_EXPORT(am_wasm_ambs_admit_direct) int32_t am_wasm_ambs_admit_direct(uint32_t bp_len) {
    if (app == NULL || !wasm_ambs_inited || bp_len > buf_caps[AM_WASM_BUF_AMEV]) return AM_ERR_INVALID;
    out = (AmWasmOut){0}; uint32_t ep = 0U, seq = 0U;
    int rc = am_ambs_gate_admit_direct(&wasm_ambs_gate, input(AM_WASM_BUF_AMEV), bp_len, &ep, &seq);
    if (rc == AM_OK) { out.meta0 = ep; out.meta1 = seq; }
    return finish(rc);
}
AM_WASM_EXPORT(am_wasm_ambs_commit_direct) int32_t am_wasm_ambs_commit_direct(uint32_t ep, uint32_t seq) { return app != NULL && wasm_ambs_inited ? am_ambs_gate_commit_direct(&wasm_ambs_gate, ep, seq) : AM_ERR_INVALID; }
AM_WASM_EXPORT(am_wasm_ambs_feed) int32_t am_wasm_ambs_feed(uint32_t chunk_len) {
    if (app == NULL || !wasm_ambs_inited || chunk_len == 0U || chunk_len > buf_caps[AM_WASM_BUF_AMEV]) return AM_ERR_INVALID;
    out = (AmWasmOut){0};
    if (wasm_ambs_gate.dst == NULL) {
        uint8_t *dst = lazy_region(&wasm_ambs_region, 1U); if (dst == NULL) return finish(AM_ERR_OOM);
        wasm_ambs_gate.dst = wasm_ambs_gate.reader.dst = dst; wasm_ambs_gate.dst_cap = wasm_ambs_gate.reader.dst_cap = AM_WASM_PAGE_BYTES;
    }
    const uint8_t *bp = NULL; uint32_t bp_len = 0U, ep = 0U, seq = 0U;
    int rc = am_ambs_gate_feed_chunk(&wasm_ambs_gate, input(AM_WASM_BUF_AMEV), chunk_len, &bp, &bp_len, &ep, &seq);
    if (rc == AM_OK) { out.ptr = offset(bp); out.len = bp_len; out.meta0 = ep; out.meta1 = seq; }
    return finish(rc);
}
AM_WASM_EXPORT(am_wasm_ambs_commit) int32_t am_wasm_ambs_commit(uint32_t ep, uint32_t seq) { return app != NULL && wasm_ambs_inited ? am_ambs_gate_commit_ambs(&wasm_ambs_gate, ep, seq) : AM_ERR_INVALID; }
AM_WASM_EXPORT(am_wasm_ambs_abort) int32_t am_wasm_ambs_abort(void) { if (app == NULL || !wasm_ambs_inited) return AM_ERR_INVALID; am_ambs_gate_abort_inflight(&wasm_ambs_gate); return AM_OK; }

AM_WASM_EXPORT(am_wasm_varlist_out_ptr) uint32_t am_wasm_varlist_out_ptr(void) { return offset(wasm_varlist_out); }
AM_WASM_EXPORT(am_wasm_varlist_init) int32_t am_wasm_varlist_init(uint32_t count, int32_t default_h_q4) {
    if (app == NULL || count == 0U || count > AM_WASM_VARLIST_MAX_ITEMS) return AM_ERR_INVALID;
    uint8_t *pg = lazy_region(&wasm_varlist_region, 1U); if (pg == NULL) return AM_ERR_OOM;
    AmVarList next = {0};
    int rc = am_varlist_init(&next, (int32_t *)(void *)pg, (int64_t *)(void *)(pg + AM_WASM_VARLIST_MAX_ITEMS * 4U), AM_WASM_VARLIST_MAX_ITEMS, count, NULL, default_h_q4);
    if (rc != AM_OK) return rc;
    wasm_varlist = next; wasm_varlist_inited = true; return AM_OK;
}
AM_WASM_EXPORT(am_wasm_varlist_set_height_anchored) int32_t am_wasm_varlist_set_height_anchored(uint32_t idx, int32_t new_h_q4, uint32_t anchor_idx, int64_t old_scroll_q4, int64_t viewport_h_q4) {
    am_memset(wasm_varlist_out, 0, sizeof(wasm_varlist_out));
    if (app == NULL || !wasm_varlist_inited) return AM_ERR_INVALID;
    int64_t delta = 0, new_scroll = 0;
    int rc = am_varlist_set_height_anchored(&wasm_varlist, idx, new_h_q4, anchor_idx, old_scroll_q4, viewport_h_q4, &delta, &new_scroll);
    if (rc != AM_OK) return rc;
    wasm_varlist_out[0] = delta; wasm_varlist_out[1] = new_scroll; return AM_OK;
}
AM_WASM_EXPORT(am_wasm_varlist_window) int32_t am_wasm_varlist_window(int64_t scroll_y_q4, int64_t viewport_h_q4, uint32_t overscan) {
    am_memset(wasm_varlist_out, 0, sizeof(wasm_varlist_out));
    if (app == NULL || !wasm_varlist_inited) return AM_ERR_INVALID;
    AmVarListWindow win = {0};
    int rc = am_varlist_window_checked(&wasm_varlist, scroll_y_q4, viewport_h_q4, overscan, &win);
    if (rc != AM_OK) return rc;
    wasm_varlist_out[0] = (int64_t)win.first_idx; wasm_varlist_out[1] = (int64_t)win.end_idx;
    wasm_varlist_out[2] = win.window_origin_y_q4; wasm_varlist_out[3] = win.content_h_q4;
    wasm_varlist_out[4] = win.max_scroll_q4; wasm_varlist_out[5] = win.clamped_scroll_q4;
    return AM_OK;
}

static inline void read_prim_section_at(const uint8_t *buf, uint32_t i, AmPrimSection *s) {
    const uint8_t *p = buf + (size_t)i * 24U;
    am_memcpy(&s->id, p, 8U); am_memcpy(&s->top, p + 8U, 8U); am_memcpy(&s->height, p + 16U, 8U);
}
AM_WASM_EXPORT(am_wasm_prim_sticky_header) int32_t am_wasm_prim_sticky_header(uint32_t n, int64_t scroll_y_q4) {
    am_memset(wasm_varlist_out, 0, sizeof(wasm_varlist_out));
    if (app == NULL || scroll_y_q4 < -AM_VARLIST_COORD_MAX || scroll_y_q4 > AM_VARLIST_COORD_MAX) return AM_ERR_INVALID;
    if (n == 0U) return 0;
    if (n > 256U || (uint64_t)n * 24U > buf_caps[AM_WASM_BUF_AMEV]) return AM_ERR_INVALID;
    const uint8_t *buf = input(AM_WASM_BUF_AMEV); int64_t prev_top = -AM_VARLIST_COORD_MAX;
    for (uint32_t i = 0U; i < n; ++i) {
        AmPrimSection s; read_prim_section_at(buf, i, &s);
        if (s.top < -AM_VARLIST_COORD_MAX || s.top > AM_VARLIST_COORD_MAX || s.height < 0 || s.height > AM_PRIM_MAX_EXTENT_Q4 || (i > 0U && s.top < prev_top)) return AM_ERR_INVALID;
        prev_top = s.top;
    }
    uint32_t lo = 0U, hi = n;
    while (lo < hi) { uint32_t mid = lo + (hi - lo) / 2U; AmPrimSection sm; read_prim_section_at(buf, mid, &sm); if (sm.top <= scroll_y_q4) lo = mid + 1U; else hi = mid; }
    if (lo == 0U) return 0;
    AmPrimSection cur; read_prim_section_at(buf, lo - 1U, &cur); int64_t push = 0;
    if (lo < n) { AmPrimSection nxt; read_prim_section_at(buf, lo, &nxt); uint64_t gap = (uint64_t)nxt.top - (uint64_t)scroll_y_q4; if (gap < (uint64_t)cur.height) push = (int64_t)gap - cur.height; }
    wasm_varlist_out[0] = cur.id; wasm_varlist_out[1] = push; return 1;
}
AM_WASM_EXPORT(am_wasm_prim_pull_step) int64_t am_wasm_prim_pull_step(int64_t st, int32_t ev, int64_t drag) { return am_prim_pull_step(st, (AmPrimEvent)ev, drag); }
AM_WASM_EXPORT(am_wasm_prim_sheet_step) int64_t am_wasm_prim_sheet_step(int64_t st, int32_t ev, int64_t y, int64_t vel, int64_t vp, int64_t kb, int64_t peek, int64_t top, int32_t dis) { return am_prim_sheet_step(st, (AmPrimEvent)ev, y, vel, vp, kb, peek, top, dis != 0); }
AM_WASM_EXPORT(am_wasm_prim_swipe_step) int64_t am_wasm_prim_swipe_step(int64_t st, int32_t ev, int64_t tr, int64_t rw, int64_t aw) { return am_prim_swipe_step(st, (AmPrimEvent)ev, tr, rw, aw); }
#endif
