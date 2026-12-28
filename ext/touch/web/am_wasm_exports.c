/* Freestanding wasm32 exports. The host owns the instance and writes only to
 * input buffers. Output pointers are borrowed until admission. */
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
/* Operation IDs index the turn policy in am_wasm_exports_s.als. */
typedef enum {
    WASM_STEP, WASM_MEASURES, WASM_COMMIT, WASM_ABORT, WASM_RECOVERY, WASM_READY,
    WASM_LOAD, WASM_RELOAD, WASM_DELTA, WASM_REPLAY, WASM_AMBS_DIRECT, WASM_AMBS_FEED
} AmWasmOp;
/* meta0: measure_env_gen (patch/measure) or code_epoch (effects); meta1: code_epoch (patch) or round (measure). */
typedef struct { int32_t status; uint32_t flags; uint64_t pending_token; uint32_t ptr, len, meta0, meta1; } AmWasmOut;

_Static_assert(AM_MAX_TREE_DEPTH == 256 && AM_MAX_CALL_DEPTH == 256 && AM_AMST_MAX_DEPTH == 64 &&
               AM_PROFILE_LEGACY_V1 == 0 && AM_PROFILE_WAVE3_V1 == 1 && AM_PROFILE_UI_V1 == 2,
               "Re-audit Wasm stack bounds and profile ABI if core depth/profile constants change");
#define AT(T, f, off, w) (offsetof(T, f) == (off) && sizeof(((T *)0)->f) == (w))
_Static_assert(sizeof(AmWasmOut) == 32 && AT(AmWasmOut, status, 0, 4) && AT(AmWasmOut, flags, 4, 4) &&
               AT(AmWasmOut, pending_token, 8, 8) && AT(AmWasmOut, ptr, 16, 4) && AT(AmWasmOut, len, 20, 4) &&
               AT(AmWasmOut, meta0, 24, 4) && AT(AmWasmOut, meta1, 28, 4), "AmWasmOut ABI");

#include "am_wasm_exports_s.h"
#include "am_wasm_memory_s.h"

_Static_assert(sizeof(AmApp) == 197600 && AT(AmApp, mcache_seed, 276, 4) &&
               AT(AmApp, turn_state, 195232, 4) && AT(AmApp, turn.token, 195248, 8) &&
               AT(AmApp, code[0].loaded, 192824, 1) && AT(AmApp, code[1].loaded, 192944, 1) && AT(AmApp, code_active, 193064, 4) &&
               AT(AmApp, has_tree, 193080, 1) && AT(AmApp, unacked_effects, 193082, 1) &&
               AT(AmApp, next_token, 195224, 8) && AM_TURN_IDLE == 0 && AM_TURN_MEASURE == 1 && AM_TURN_PATCH == 2, "AmApp leaf view");
_Static_assert(sizeof(AmPatchEnvelope) == 48 && sizeof(AmMeasureEnvelope) == 24 &&
               AT(AmPatchEnvelope, pending_token, 0, 8) && AT(AmPatchEnvelope, code_epoch, 8, 4) && AT(AmPatchEnvelope, measure_env_gen, 12, 4) &&
               AT(AmPatchEnvelope, patch_bytes, 16, 4) && AT(AmPatchEnvelope, patch_len, 20, 4) &&
               AT(AmMeasureEnvelope, pending_token, 0, 8) && AT(AmMeasureEnvelope, measure_env_gen, 8, 4) && AT(AmMeasureEnvelope, round, 12, 2) &&
               AT(AmMeasureEnvelope, ammq_bytes, 16, 4) && AT(AmMeasureEnvelope, ammq_len, 20, 4), "envelope leaf view");
_Static_assert(AM_AMMR_HDR_SIZE + 12U * AM_MAX_MEASURE_BATCH == 6168U &&
               AM_OK == 0 && AM_STATUS_MEASURE_PENDING == 1 && AM_STATUS_PATCH_PENDING == 2 && AM_ERR_INVALID == -1 && AM_ERR_PENDING == -16 &&
               AM_ERR_EFFECTS_PENDING == -17 && AM_ERR_BUSY == -21 && AM_ABORT_VALIDATION == 1 && AM_ABORT_HOST_RESET == 2,
               "leaf constants");

void *memcpy(void *dst, const void *src, size_t n) { return am_memcpy(dst, src, n); }
void *memmove(void *dst, const void *src, size_t n) { return am_memmove(dst, src, n); }
void *memset(void *dst, int c, size_t n) { return am_memset(dst, c, n); }

extern unsigned char __heap_base;
static AmApp *app;
static AmWasmOut out;
static uint32_t instance_gen;
/* The leaf plans three packed words: the buffer addresses, then their capacities. */
static union { int64_t plan[3]; struct { uint32_t ptrs[AM_WASM_BUF_COUNT], caps[AM_WASM_BUF_COUNT]; }; } buf;
_Static_assert(sizeof(buf) == 24 && AT(__typeof__(buf), ptrs, 0, 12) && AT(__typeof__(buf), caps, 12, 12), "three packed leaf words");

static uint32_t offset(const void *p) { return (uint32_t)(uintptr_t)p; }
static uint8_t *input(AmWasmBufKind k) { return (uint8_t *)(uintptr_t)buf.ptrs[k]; }
static int32_t finish(int32_t status) { out.status = status; return status; }
static int32_t admit(AmWasmOp op, uint64_t x, uint32_t y) {
    return (int32_t)am_wasm_s_admit((const void *)app, (void *)&out, (const void *)&buf, op, (int64_t)x, y);
}
static int32_t finish_turn(int32_t status, const AmPatchEnvelope *patch, const AmMeasureEnvelope *measure) {
    return (int32_t)am_wasm_s_pending((void *)&out, status, (const void *)patch, (const void *)measure);
}

#ifndef AM_WASM_AOT_ONLY
#define AM_WASM_VARLIST_MAX_ITEMS 4096U
_Static_assert(AM_PRIM_MAX_EXTENT_Q4 == 1000000000 && AM_ANIM_MAX_SLOTS == 64 &&
               AM_ANIM_FMT_Q4 == 0 && AM_ANIM_FMT_Q8 == 1 &&
               AM_WASM_VARLIST_MAX_ITEMS * 4U + (AM_WASM_VARLIST_MAX_ITEMS + 1U) * 8U == 49160, "leaf limits");
static AmAnimEngine wasm_anim;
static AmAnimOut wasm_anim_out[AM_ANIM_MAX_SLOTS];
static uint64_t tier_end;
static AmAmbsHostGate wasm_ambs_gate;
static uint32_t wasm_ambs_region, wasm_varlist_region;
/* JS reads six int64 words. A window query fills words 1..5 in place, then widens its packed row pair into 0 and 1. */
static union { int64_t q[6]; struct { int64_t first; AmVarListWindow win; } w; } wasm_varlist_out;
_Static_assert(sizeof(wasm_varlist_out) == 48 && AT(__typeof__(wasm_varlist_out), w.win, 8, 40) &&
               AT(AmVarListWindow, first_idx, 0, 4) && AT(AmVarListWindow, end_idx, 4, 4) &&
               AT(AmVarListWindow, window_origin_y_q4, 8, 8) && AT(AmVarListWindow, content_h_q4, 16, 8) &&
               AT(AmVarListWindow, max_scroll_q4, 24, 8) && AT(AmVarListWindow, clamped_scroll_q4, 32, 8), "varlist output");
static AmVarList wasm_varlist;

static uint8_t *lazy_region(uint32_t *slot, uint32_t pages) {
    return (uint8_t *)(uintptr_t)am_wasm_s_region(slot, (int64_t)tier_end, pages);
}
#endif

#if !defined(AM_WASM_AOT_ONLY) && !defined(ALIEN_TOUCH_RELEASE)
typedef struct { AmDevTape tape; uint64_t pending_token; uint32_t pending_len; uint8_t pending[AM_DEV_TAPE_BUF_BYTES]; } AmWasmDevTape;
static AmWasmDevTape *dev_tape;
static uint32_t dev_tape_region;
static bool tape_recording;

_Static_assert(sizeof(AmWasmDevTape) == 262704 && AT(AmWasmDevTape, pending_token, 197152, 8) &&
               AT(AmWasmDevTape, pending_len, 197160, 4) && AT(AmWasmDevTape, tape.has_ckpt, 131092, 1) &&
               AT(AmWasmDevTape, tape.turn_count, 197144, 4) && sizeof(dev_tape->pending) == 65536 &&
               sizeof(AmTapeReplayReport) == 24 && AT(AmTapeReplayReport, turns_replayed, 0, 4) &&
               AT(AmTapeReplayReport, failed_turn_idx, 4, 4), "tape leaf view");

static void tape_stage(int32_t rc, const uint8_t *amev, uint32_t len, const AmPatchEnvelope *patch, const AmMeasureEnvelope *measure) {
    int64_t n = am_wasm_s_tape_stage((void *)dev_tape, (void *)dev_tape, tape_recording, rc, len, (const void *)patch, (const void *)measure);
    if (n < 0) tape_recording = false;
    if (n > 0) am_memcpy(dev_tape->pending, amev, (size_t)n);
}
static void tape_commit(uint64_t token) {
    size_t n = (size_t)am_wasm_s_tape_commit((const void *)dev_tape, (void *)dev_tape, tape_recording, (int64_t)token);
    if (n != 0U && am_dev_tape_record(&dev_tape->tape, dev_tape->pending, n) != AM_OK) tape_recording = false;
}
#endif

AM_WASM_EXPORT(am_wasm_turn_state) uint32_t am_wasm_turn_state(void) { return (uint32_t)am_wasm_s_state((const uint64_t *)(const void *)app); }

AM_WASM_EXPORT(am_wasm_init) int32_t am_wasm_init(uint32_t profile, uint32_t policy_mask, uint32_t tier, double random) {
    static const AmSlabConfig *const configs[] = {&AM_SLAB_WIDGET, &AM_SLAB_COMPACT, &AM_SLAB_FEED};
#ifdef AM_WASM_AOT_ONLY
    const int mode = 2;
#elif defined(ALIEN_TOUCH_RELEASE)
    const int mode = 1;
#else
    const int mode = 0;
#endif
    int32_t pages = (int32_t)am_wasm_s_tier((const void *)app, profile, tier, mode);
    if (pages < 0) return pages;
    const AmSlabConfig *cfg = configs[tier];
    size_t slab_bytes = am_app_required_bytes_for(cfg);
    uint32_t bc_max = mode == 2 ? 0U : cfg->bc_max_bytes;
    uintptr_t base = (uintptr_t)am_wasm_s_plan(buf.plan, offset(&__heap_base), slab_bytes, bc_max, pages);
    app = am_app_init_with_config_profile(profile, policy_mask, (void *)base, slab_bytes, cfg); /* NULL without memory */
    if (app == NULL) return finish(AM_ERR_OOM);
    am_wasm_s_seed((void *)app, ((union { double d; int64_t bits; }){random}).bits);
#ifndef AM_WASM_AOT_ONLY
    tier_end = (uint64_t)pages * AM_WASM_PAGE_BYTES;
    am_ambs_gate_init(&wasm_ambs_gate, NULL, 0U);
#else
    buf.ptrs[AM_WASM_BUF_BC] = 0U; /* no bytecode buffer */
#endif
    return finish(AM_OK); /* without an instance only the status of a failed init can be nonzero */
}

AM_WASM_EXPORT(am_wasm_destroy) void am_wasm_destroy(void) {
    if (app != NULL) { am_app_destroy(app); am_memset(app, 0, sizeof(*app)); app = NULL; }
#ifndef AM_WASM_AOT_ONLY
    am_anim_s_init(&wasm_anim, sizeof(wasm_anim)); am_memset(wasm_anim_out, 0, sizeof(wasm_anim_out));
    am_memset(&wasm_ambs_gate, 0, sizeof(wasm_ambs_gate));
    size_t clear = (size_t)am_wasm_s_varlist_clear(wasm_varlist_region, (int64_t)tier_end);
    if (clear != 0U) am_memset((void *)(uintptr_t)wasm_varlist_region, 0, clear);
    am_memset(&wasm_varlist, 0, sizeof(wasm_varlist)); am_memset(&wasm_varlist_out, 0, sizeof(wasm_varlist_out));
#ifndef ALIEN_TOUCH_RELEASE
    dev_tape = NULL; tape_recording = false;
#endif
#endif
    instance_gen++; am_memset(&out, 0, sizeof(out));
}

AM_WASM_EXPORT(am_wasm_instance_gen) uint32_t am_wasm_instance_gen(void) { return instance_gen; }
AM_WASM_EXPORT(am_wasm_out_ptr) uint32_t am_wasm_out_ptr(void) { return offset(&out); }
AM_WASM_EXPORT(am_wasm_buf_ptr) uint32_t am_wasm_buf_ptr(uint32_t k) { return (uint32_t)am_wasm_s_buffer((const void *)app, (const void *)&buf, k, 0); }
AM_WASM_EXPORT(am_wasm_buf_cap) uint32_t am_wasm_buf_cap(uint32_t k) { return (uint32_t)am_wasm_s_buffer((const void *)app, (const void *)&buf, k, 1); }
AM_WASM_EXPORT(am_wasm_committed_view_epoch) uint32_t am_wasm_committed_view_epoch(void) { return am_app_committed_view_epoch(app); }
AM_WASM_EXPORT(am_wasm_committed_code_epoch) uint32_t am_wasm_committed_code_epoch(void) { return am_app_committed_code_epoch(app); }
AM_WASM_EXPORT(am_wasm_committed_frame_seq) uint32_t am_wasm_committed_frame_seq(void) { return am_app_committed_frame_seq(app); }

AM_WASM_EXPORT(am_wasm_step) int32_t am_wasm_step(uint32_t amev_len) {
    int32_t rc = admit(WASM_STEP, amev_len, 0);
    if (rc != AM_OK) return rc;
    AmPatchEnvelope patch; AmMeasureEnvelope measure;
    rc = am_app_step(app, input(AM_WASM_BUF_AMEV), amev_len, &patch, &measure);
#if !defined(AM_WASM_AOT_ONLY) && !defined(ALIEN_TOUCH_RELEASE)
    tape_stage(rc, input(AM_WASM_BUF_AMEV), amev_len, &patch, &measure);
#endif
    return finish_turn(rc, &patch, &measure);
}
AM_WASM_EXPORT(am_wasm_provide_measures) int32_t am_wasm_provide_measures(uint64_t token, uint32_t ammr_len) {
    int32_t rc = admit(WASM_MEASURES, token, ammr_len);
    if (rc != AM_OK) return rc;
    AmPatchEnvelope patch; AmMeasureEnvelope measure;
    return finish_turn(am_app_provide_measures(app, token, input(AM_WASM_BUF_AMMR), ammr_len, &patch, &measure), &patch, &measure);
}
AM_WASM_EXPORT(am_wasm_commit) int32_t am_wasm_commit(uint64_t token) {
    int32_t rc = admit(WASM_COMMIT, token, 0);
    if (rc != AM_OK) return rc;
    rc = am_app_commit(app, token);
#if !defined(AM_WASM_AOT_ONLY) && !defined(ALIEN_TOUCH_RELEASE)
    if (rc == AM_OK) tape_commit(token);
#endif
    return finish(rc);
}
AM_WASM_EXPORT(am_wasm_abort) int32_t am_wasm_abort(uint64_t token, uint32_t reason) {
    int32_t rc = admit(WASM_ABORT, token, reason);
    if (rc != AM_OK) return rc;
    return finish(am_app_abort(app, token, (AmAbortReason)reason));
}
AM_WASM_EXPORT(am_wasm_emit_recovery_reset) int32_t am_wasm_emit_recovery_reset(void) {
    int32_t rc = admit(WASM_RECOVERY, 0, 0);
    if (rc != AM_OK) return rc;
    AmPatchEnvelope patch;
    return finish_turn(am_app_emit_recovery_reset(app, &patch), &patch, NULL);
}
AM_WASM_EXPORT(am_wasm_read_effects) int32_t am_wasm_read_effects(void) {
    int32_t rc = admit(WASM_READY, 0, 0);
    if (rc != AM_OK) return rc;
    const uint8_t *effects = NULL; uint32_t len = 0U;
    rc = am_app_read_effects(app, &effects, &len);
    return (int32_t)am_wasm_s_output((void *)&out, rc, 4, offset(effects), len, app->committed_code_epoch, 0);
}
AM_WASM_EXPORT(am_wasm_ack_effects) int32_t am_wasm_ack_effects(void) {
    int32_t rc = admit(WASM_READY, 0, 0);
    if (rc != AM_OK) return rc;
    return finish(am_app_ack_effects(app));
}

#ifndef AM_WASM_AOT_ONLY
AM_WASM_EXPORT(am_wasm_load_bytecode) int32_t am_wasm_load_bytecode(uint32_t bc_len) {
    int32_t rc = admit(WASM_LOAD, bc_len, 0);
    if (rc != AM_OK) return rc;
    return finish(am_app_load_bytecode(app, input(AM_WASM_BUF_BC), bc_len));
}

#ifndef ALIEN_TOUCH_RELEASE
static int32_t reload_turn(uint32_t bc_len, uint32_t vp_len, bool live, uint32_t flags) {
    int32_t rc = admit(WASM_RELOAD, bc_len, vp_len);
    if (rc != AM_OK) return rc;
    AmPatchEnvelope patch; AmMeasureEnvelope measure;
    const uint8_t *vp = vp_len ? input(AM_WASM_BUF_AMEV) : NULL;
    rc = live ? am_app_hot_reload_live(app, input(AM_WASM_BUF_BC), bc_len, vp, vp_len, flags, &patch, &measure, NULL)
              : am_app_hot_reload(app, input(AM_WASM_BUF_BC), bc_len, vp, vp_len, &patch, &measure);
    return finish_turn(rc, &patch, &measure);
}
AM_WASM_EXPORT(am_wasm_hot_reload) int32_t am_wasm_hot_reload(uint32_t bc_len, uint32_t vp_len) { return reload_turn(bc_len, vp_len, false, 0U); }
AM_WASM_EXPORT(am_wasm_hot_reload_live) int32_t am_wasm_hot_reload_live(uint32_t bc_len, uint32_t vp_len, uint32_t flags) { return reload_turn(bc_len, vp_len, true, flags); }
static int32_t apply_delta(uint32_t base_len, uint32_t amdp_len, bool check_target) {
    int32_t rc = admit(WASM_DELTA, base_len, amdp_len);
    if (rc != AM_OK) return rc;
    const uint8_t *ev = input(AM_WASM_BUF_AMEV); size_t len = 0U;
    rc = am_bc_rebuild_delta(ev, base_len, ev + base_len, amdp_len, input(AM_WASM_BUF_BC), buf.caps[AM_WASM_BUF_BC], &len, check_target);
    return (int32_t)am_wasm_s_output((void *)&out, rc, 0, buf.ptrs[AM_WASM_BUF_BC], len, 0, 0);
}
AM_WASM_EXPORT(am_wasm_apply_delta) int32_t am_wasm_apply_delta(uint32_t b, uint32_t d) { return apply_delta(b, d, true); }
/* Load these bytes before using or saving them. */
AM_WASM_EXPORT(am_wasm_apply_delta_unverified) int32_t am_wasm_apply_delta_unverified(uint32_t b, uint32_t d) {
    return apply_delta(b, d, false);
}
AM_WASM_EXPORT(am_wasm_tape_start) int32_t am_wasm_tape_start(void) {
    int32_t rc = admit(WASM_READY, 0, 0);
    if (rc != AM_OK) return rc;
    tape_recording = false;
    AmWasmDevTape *t = (AmWasmDevTape *)(void *)lazy_region(&dev_tape_region, (sizeof(AmWasmDevTape) + AM_WASM_PAGE_BYTES - 1U) / AM_WASM_PAGE_BYTES);
    if (t == NULL) return finish(AM_ERR_OOM);
    am_memset(t, 0, sizeof(*t)); /* an empty tape */
    dev_tape = t;
    rc = am_dev_tape_checkpoint(&t->tape, app);
    tape_recording = rc == AM_OK; /* a failed checkpoint leaves has_ckpt false, so nothing can replay */
    return finish(rc);
}
AM_WASM_EXPORT(am_wasm_tape_stop) int32_t am_wasm_tape_stop(void) {
    if (app == NULL) return AM_ERR_INVALID;
    tape_recording = false; /* a staged turn is only recorded while recording */
    return AM_OK;
}
AM_WASM_EXPORT(am_wasm_tape_count) uint32_t am_wasm_tape_count(void) { return (uint32_t)am_wasm_s_tape_info((const void *)dev_tape, 1); }
AM_WASM_EXPORT(am_wasm_tape_replay_reload) int32_t am_wasm_tape_replay_reload(uint32_t bc_len, uint32_t flags) {
    int32_t rc = admit(WASM_REPLAY, bc_len, (uint32_t)am_wasm_s_tape_info((const void *)dev_tape, 0));
    if (rc != AM_OK) return rc;
    AmPatchEnvelope patch; AmMeasureEnvelope measure;
    AmTapeReplayReport rep = {0}; rep.failed_turn_idx = -1; dev_tape->pending_len = 0U;
    rc = am_dev_tape_replay_reload(app, &dev_tape->tape, input(AM_WASM_BUF_BC), bc_len, flags, &patch, &measure, &rep);
    am_wasm_s_replay((void *)&out, rc, (const void *)&rep);
    return finish_turn(rc, &patch, &measure);
}
#endif

AM_WASM_EXPORT(am_wasm_anim_start_spring) uint32_t am_wasm_anim_start_spring(uint32_t nid, uint32_t pk, uint32_t fmt, double pos, double vel, double tgt, double k, double d) {
    if (wasm_anim.next_gen == 0U) am_anim_s_init(&wasm_anim, sizeof(wasm_anim));
    if (!am_wasm_s_spring_valid(pk, fmt)) return 0U;
    AmSpringConfig cfg = {k, d, 1.0, AM_ANIM_DEFAULT_POS_EPS, AM_ANIM_DEFAULT_VEL_EPS};
    AmAnimHandle h = am_anim_s_spring_start(&wasm_anim, sizeof(wasm_anim), nid, pk, fmt, pos, vel, tgt, &cfg, sizeof(cfg));
    return (uint32_t)am_wasm_s_handle(h & 0xFFFF, h >> 16);
}
AM_WASM_EXPORT(am_wasm_anim_retarget_spring) int32_t am_wasm_anim_retarget_spring(uint32_t p, double t) { return (int32_t)am_anim_s_spring_retarget(&wasm_anim, sizeof(wasm_anim), p, t); }
AM_WASM_EXPORT(am_wasm_anim_cancel) int32_t am_wasm_anim_cancel(uint32_t p) { return (int32_t)am_anim_s_cancel(&wasm_anim, sizeof(wasm_anim), p); }
AM_WASM_EXPORT(am_wasm_anim_active_count) uint32_t am_wasm_anim_active_count(void) { return (uint32_t)am_anim_s_active_count(&wasm_anim, sizeof(wasm_anim)); }
AM_WASM_EXPORT(am_wasm_anim_tick) uint32_t am_wasm_anim_tick(uint32_t dt_us) { return (uint32_t)am_anim_s_tick_spring(&wasm_anim, sizeof(wasm_anim), dt_us, wasm_anim_out, sizeof(wasm_anim_out)); }
AM_WASM_EXPORT(am_wasm_anim_out_ptr) uint32_t am_wasm_anim_out_ptr(void) { return offset(wasm_anim_out); }

AM_WASM_EXPORT(am_wasm_ambs_admit_direct) int32_t am_wasm_ambs_admit_direct(uint32_t bp_len) {
    int32_t rc = admit(WASM_AMBS_DIRECT, bp_len, 0);
    if (rc != AM_OK) return rc;
    uint32_t ep = 0U, seq = 0U;
    rc = am_ambs_gate_admit_direct(&wasm_ambs_gate, input(AM_WASM_BUF_AMEV), bp_len, &ep, &seq);
    return (int32_t)am_wasm_s_output((void *)&out, rc, 0, 0, 0, ep, seq);
}
AM_WASM_EXPORT(am_wasm_ambs_commit_direct) int32_t am_wasm_ambs_commit_direct(uint32_t ep, uint32_t seq) { return app != NULL ? am_ambs_gate_commit_direct(&wasm_ambs_gate, ep, seq) : AM_ERR_INVALID; }
AM_WASM_EXPORT(am_wasm_ambs_feed) int32_t am_wasm_ambs_feed(uint32_t chunk_len) {
    int32_t rc = admit(WASM_AMBS_FEED, chunk_len, 0);
    if (rc != AM_OK) return rc;
    if (wasm_ambs_gate.dst == NULL) {
        uint8_t *dst = lazy_region(&wasm_ambs_region, 1U);
        if (dst == NULL) return finish(AM_ERR_OOM);
        wasm_ambs_gate.dst = wasm_ambs_gate.reader.dst = dst; wasm_ambs_gate.dst_cap = wasm_ambs_gate.reader.dst_cap = AM_WASM_PAGE_BYTES;
    }
    const uint8_t *bp = NULL; uint32_t bp_len = 0U, ep = 0U, seq = 0U;
    rc = am_ambs_gate_feed_chunk(&wasm_ambs_gate, input(AM_WASM_BUF_AMEV), chunk_len, &bp, &bp_len, &ep, &seq);
    return (int32_t)am_wasm_s_output((void *)&out, rc, 0, offset(bp), bp_len, ep, seq);
}
AM_WASM_EXPORT(am_wasm_ambs_commit) int32_t am_wasm_ambs_commit(uint32_t ep, uint32_t seq) { return app != NULL ? am_ambs_gate_commit_ambs(&wasm_ambs_gate, ep, seq) : AM_ERR_INVALID; }
AM_WASM_EXPORT(am_wasm_ambs_abort) int32_t am_wasm_ambs_abort(void) { if (app == NULL) return AM_ERR_INVALID; am_ambs_gate_abort_inflight(&wasm_ambs_gate); return AM_OK; }

AM_WASM_EXPORT(am_wasm_varlist_out_ptr) uint32_t am_wasm_varlist_out_ptr(void) { return offset(&wasm_varlist_out); }
AM_WASM_EXPORT(am_wasm_varlist_init) int32_t am_wasm_varlist_init(uint32_t count, int32_t default_h_q4) {
    if (!am_wasm_s_varlist_valid((const void *)app, count)) return AM_ERR_INVALID;
    uint8_t *pg = lazy_region(&wasm_varlist_region, 1U);
    if (pg == NULL) return AM_ERR_OOM;
    int64_t *bit = (int64_t *)(void *)(pg + AM_WASM_VARLIST_MAX_ITEMS * 4U);
    return am_varlist_init(&wasm_varlist, (int32_t *)(void *)pg, bit, AM_WASM_VARLIST_MAX_ITEMS, count, NULL,
                           default_h_q4);
}
AM_WASM_EXPORT(am_wasm_varlist_set_height_anchored) int32_t am_wasm_varlist_set_height_anchored(uint32_t idx, int32_t new_h_q4, uint32_t anchor_idx, int64_t old_scroll_q4, int64_t viewport_h_q4) {
    am_memset(&wasm_varlist_out, 0, sizeof(wasm_varlist_out));
    return am_varlist_set_height_anchored(&wasm_varlist, idx, new_h_q4, anchor_idx, old_scroll_q4, viewport_h_q4,
                                          &wasm_varlist_out.q[0], &wasm_varlist_out.q[1]);
}
AM_WASM_EXPORT(am_wasm_varlist_window) int32_t am_wasm_varlist_window(int64_t scroll_y_q4, int64_t viewport_h_q4, uint32_t overscan) {
    AmVarListWindow *win = &wasm_varlist_out.w.win;
    int rc = am_varlist_window_checked(&wasm_varlist, scroll_y_q4, viewport_h_q4, overscan, win);
    return (int32_t)am_wasm_s_window(wasm_varlist_out.q, rc);
}

AM_WASM_EXPORT(am_wasm_prim_sticky_header) int32_t am_wasm_prim_sticky_header(uint32_t n, int64_t scroll_y_q4) {
    am_memset(&wasm_varlist_out, 0, sizeof(wasm_varlist_out));
    if (app == NULL) return AM_ERR_INVALID;
    return (int32_t)am_wasm_s_sticky(input(AM_WASM_BUF_AMEV), buf.caps[AM_WASM_BUF_AMEV], n, scroll_y_q4, AM_VARLIST_COORD_MAX, wasm_varlist_out.q);
}
AM_WASM_EXPORT(am_wasm_prim_pull_step) int64_t am_wasm_prim_pull_step(int64_t st, int32_t ev, int64_t drag) { return am_prim_pull_step(st, (AmPrimEvent)ev, drag); }
AM_WASM_EXPORT(am_wasm_prim_sheet_step) int64_t am_wasm_prim_sheet_step(int64_t st, int32_t ev, int64_t y, int64_t vel, int64_t vp, int64_t kb, int64_t peek, int64_t top, int32_t dis) { return am_prim_sheet_step(st, (AmPrimEvent)ev, y, vel, vp, kb, peek, top, dis != 0); }
AM_WASM_EXPORT(am_wasm_prim_swipe_step) int64_t am_wasm_prim_swipe_step(int64_t st, int32_t ev, int64_t tr, int64_t rw, int64_t aw) { return am_prim_swipe_step(st, (AmPrimEvent)ev, tr, rw, aw); }
#endif
