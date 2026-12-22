/*
 * tests/touch/touch_test_abi.c -- Razor-thin C ABI bridge for Pure-Alien
 * Pure-Alien touch test suites: opaque AmApp/AmDevTape/AmMockUIKit field access,
 * static-inline AmVal/AmArena helpers, pthread trampoline, and by-value
 * AMUIKitOps/AmAnim struct wrappers. Zero test logic lives here.
 */
#ifdef AM_TEST_WITH_POSIX
#define _GNU_SOURCE
#else
#define _POSIX_C_SOURCE 200809L
#endif
#include <stddef.h>
#include <stdint.h>
#include <string.h>
#ifdef AM_TEST_WITH_ANIM
#include "am_anim.h"
#endif
#if !defined(AM_TEST_ONLY_ANIM) && !defined(AM_TEST_ONLY_PHASE0)
#include <errno.h>
#include <fcntl.h>
#include <stdlib.h>
#include <sys/stat.h>
#include <unistd.h>
#include "am_runtime.h"
#include "am_aot_rt.h"
#include "am_ambp_stream.h"
#include "am_layout_v2.h"
#include "am_primitives.h"
#ifdef AM_TEST_WITH_PTHREAD
#include <pthread.h>
#endif
#ifdef AM_TEST_WITH_IOS
#include "am_ios_reconciler.h"
#include "AMUIKitMockRuntime.h"
#include "am_native_service_val.h"
#endif

_Static_assert(sizeof(AmEvRec) == 64 && offsetof(AmEvRec, arg0) == 16 && offsetof(AmEvRec, arg3_u) == 44 && offsetof(AmEvRec, aux_seq) == 52 && offsetof(AmEvRec, str) == 56, "AmEvRec ABI");
_Static_assert(sizeof(AmPatchEnvelope) == 72 && offsetof(AmPatchEnvelope, patch_bytes) == 16 && offsetof(AmPatchEnvelope, patch_len) == 24, "AmPatchEnvelope ABI");
_Static_assert(sizeof(AmMeasureEnvelope) == 32 && offsetof(AmMeasureEnvelope, ammq_bytes) == 16 && offsetof(AmMeasureEnvelope, ammq_len) == 24, "AmMeasureEnvelope ABI");
_Static_assert(sizeof(AmBpOp) == 136 && offsetof(AmBpOp, prop_id) == 20 && offsetof(AmBpOp, str) == 48 && offsetof(AmBpOp, str_len) == 56 && offsetof(AmBpOp, payload) == 120, "AmBpOp ABI");
_Static_assert(sizeof(AmAotVTable) == 72 && offsetof(AmAotVTable, abi_version) == 0 && offsetof(AmAotVTable, cap_mask) == 4 && offsetof(AmAotVTable, schema_hash) == 8 && offsetof(AmAotVTable, schema_desc) == 16 && offsetof(AmAotVTable, schema_desc_len) == 24 && offsetof(AmAotVTable, fn_init) == 32 && offsetof(AmAotVTable, fn_update) == 40 && offsetof(AmAotVTable, fn_view) == 48 && offsetof(AmAotVTable, fn_render_row) == 56 && offsetof(AmAotVTable, fn_migrate) == 64, "AmAotVTable ABI");
_Static_assert(sizeof(AmSlabConfig) == 68 && sizeof(AmPw) == 24 && sizeof(AmFlexItem) == 32 && sizeof(AmLazyIn) == 56 && sizeof(AmLazyOut) == 56, "Core struct ABI");
_Static_assert(sizeof(AmArena) == 32 && offsetof(AmArena, base) == 0 && offsetof(AmArena, cap) == 8 && offsetof(AmArena, used) == 16 && offsetof(AmArena, arena_id) == 24, "AmArena ABI");
_Static_assert(sizeof(AmTNode) == 144 && offsetof(AmTNode, kind) == 32 && offsetof(AmTNode, flags) == 33 && offsetof(AmTNode, x) == 44 && offsetof(AmTNode, y) == 48 && offsetof(AmTNode, w) == 52 && offsetof(AmTNode, h) == 56 && offsetof(AmTNode, eff_scroll) == 104, "AmTNode ABI");
_Static_assert(sizeof(AmTreeHdr) == 64 && offsetof(AmTreeHdr, node_count) == 4 && offsetof(AmTreeHdr, main_root) == 12 && offsetof(AmTreeHdr, present_count) == 16 && offsetof(AmTreeHdr, present_off) == 20 && offsetof(AmTreeHdr, env_off) == 56, "AmTreeHdr ABI");
_Static_assert(sizeof(AmWave3EnvBlock) == 16 && offsetof(AmWave3EnvBlock, safe_left) == 0 && offsetof(AmWave3EnvBlock, safe_right) == 4 && offsetof(AmWave3EnvBlock, keyboard_bot) == 8, "AmWave3EnvBlock ABI");
_Static_assert(offsetof(AmPw, buf) == 0 && offsetof(AmPw, cap) == 8 && offsetof(AmPw, len) == 12 && offsetof(AmPw, ops) == 16 && offsetof(AmPw, count_only) == 20 && offsetof(AmPw, overflow) == 21, "AmPw ABI");
_Static_assert(sizeof(AmLayoutStyle) == 60U && sizeof(AmMKey) == 32U && offsetof(AmMKey, max_w_q4) == 12U && offsetof(AmMKey, text) == 16U && offsetof(AmMKey, text_len) == 24U, "Style/MKey ABI");
_Static_assert(sizeof(AmAmbpStreamReader) == 40U && offsetof(AmAmbpStreamReader, dst_used) == 12U && offsetof(AmAmbpStreamReader, started) == 32U && offsetof(AmAmbpStreamReader, aborted) == 34U, "AmAmbpStreamReader ABI");
_Static_assert(sizeof(AmAmbsHostGate) == 72U && offsetof(AmAmbsHostGate, applied_epoch) == 52U && offsetof(AmAmbsHostGate, applied_seq) == 56U && offsetof(AmAmbsHostGate, has_inflight) == 69U, "AmAmbsHostGate ABI");
_Static_assert(sizeof(AmVarList) == 24U && sizeof(AmVarListWindow) == 40U && offsetof(AmVarListWindow, window_origin_y_q4) == 8U && offsetof(AmVarListWindow, content_h_q4) == 16U && offsetof(AmVarListWindow, clamped_scroll_q4) == 32U, "AmVarList ABI");
_Static_assert(sizeof(AmPrimSection) == 24U && sizeof(AmPrimPinned) == 16U, "AmPrim ABI");
_Static_assert(sizeof(AmBcView) == 112, "AmBcView ABI");
_Static_assert(sizeof(AmAppStats) == 32 && offsetof(AmAppStats, frame_arena_peak) == 8, "AmAppStats ABI");

int32_t am_t_is_release(void) {
#ifdef ALIEN_TOUCH_RELEASE
    return 1;
#else
    return 0;
#endif
}
int32_t am_t_is_aot_only(void) {
#if defined(ALIEN_TOUCH_AOT_ONLY) || defined(AM_WASM_AOT_ONLY)
    return 1;
#else
    return 0;
#endif
}
int32_t am_t_is_lp64(void) {
#if defined(__LP64__)
    return 1;
#else
    return 0;
#endif
}

static int64_t g_t_slots[32];
int64_t am_t_slot_get(int32_t i) { return (i >= 0 && i < 32) ? g_t_slots[i] : 0; }
uint64_t am_t_slot_u64(int32_t i) { return (i >= 0 && i < 32) ? (uint64_t)g_t_slots[i] : 0U; }
void am_t_slot_set(int32_t i, int64_t v) { if (i >= 0 && i < 32) g_t_slots[i] = v; }
void am_t_slot_set_u64(int32_t i, uint64_t v) { if (i >= 0 && i < 32) g_t_slots[i] = (int64_t)v; }
int64_t am_t_slot_inc(int32_t i) { return (i >= 0 && i < 32) ? ++g_t_slots[i] : 0; }

const AmSlabConfig *am_t_slab_preset(int32_t id) {
    if (id == 0) return &AM_SLAB_WIDGET;
    if (id == 1) return &AM_SLAB_COMPACT;
    if (id == 2) return &AM_SLAB_FEED;
    return &AM_SLAB_MAX;
}

/* Field IDs for am_t_app_get / am_t_app_set / am_t_app_ptr (DEV + RELEASE safe). */
int64_t am_t_app_get(const AmApp *a, int32_t id) {
    switch (id) {
        case 0: return (int64_t)a->magic;
        case 1: return (int64_t)a->host_policy_mask;
        case 2: return a->owns_slab ? 1 : 0;
        case 3: return (int64_t)a->slab_bytes;
        case 4: return (int64_t)a->cfg.patch_buf_bytes;
        case 5: return (int64_t)a->cfg.tree_snapshot_bytes;
        case 6: return (int64_t)a->cfg.bc_max_strs;
        case 7: return (int64_t)a->code_active;
        case 8: return (int64_t)a->state_active;
        case 9: return (int64_t)a->old_active;
        case 10: return (int64_t)a->tree_active;
        case 11: return a->has_tree ? 1 : 0;
        case 12: return a->force_full_reset ? 1 : 0;
        case 13: return a->unacked_effects ? 1 : 0;
        case 14: return (int64_t)a->committed_view_epoch;
        case 15: return (int64_t)a->next_view_epoch;
        case 16: return (int64_t)a->committed_code_epoch;
        case 17: return (int64_t)a->committed_frame_seq;
        case 18: return (int64_t)a->committed_measure_env_gen;
        case 19: return (int64_t)a->committed_vp.w;
        case 20: return (int64_t)a->committed_vp.h;
        case 21: return (int64_t)a->committed_vp.safe_top;
        case 22: return (int64_t)a->committed_vp.safe_bot;
        case 23: return (int64_t)a->committed_vp.scale;
        case 24: return (int64_t)a->committed_vp.safe_left;
        case 25: return (int64_t)a->committed_vp.safe_right;
        case 26: return (int64_t)a->committed_vp.keyboard_bot;
        case 27: return (int64_t)a->pending_async_count;
        case 28: return (int64_t)a->pending_async[0].kind;
        case 29: return (int64_t)a->pending_async[0].id;
        case 30: return (int64_t)a->next_effect_id;
        case 31: return (int64_t)a->turn_state;
        case 32: return (int64_t)a->gc_runs;
        case 33: return (int64_t)a->gc_compactions;
        case 34: return (int64_t)a->stats.last_patch_ops;
        case 35: return (int64_t)a->frame.used;
        case 36: return (int64_t)a->frame.cap;
        case 37: return (int64_t)a->nursery[0].used;
        case 38: return (int64_t)a->nursery[1].used;
        case 39: return (int64_t)a->old_gen[0].used;
        case 40: return (int64_t)a->old_gen[1].used;
        case 41: return a->code[0].loaded ? 1 : 0;
        case 42: return a->code[1].loaded ? 1 : 0;
        case 43: return a->code[0].is_aot ? 1 : 0;
        case 44: return a->code[1].is_aot ? 1 : 0;
        case 45: return (int64_t)a->ctx.trap;
        case 46: return a->ctx.fuel;
        case 47: return a->ctx.work;
        case 48: return a->turn.is_full_reset ? 1 : 0;
        case 49: return a->turn.state_changed ? 1 : 0;
        case 50: return a->turn.compacted ? 1 : 0;
        case 51: return a->turn.tree_changed ? 1 : 0;
        case 52: return (int64_t)a->turn.fast_scroll_state;
        case 53: return (int64_t)a->turn.effect_count;
        case 54: return (int64_t)a->turn.staged_edit_count;
        case 55: return (int64_t)a->turn.frame_mark;
        case 56: return a->turn.fuel_mark;
        case 57: return a->turn.work_mark;
        case 58: return (int64_t)a->mcache_env_gen;
        case 59: return (int64_t)a->busy;
        case 60: return (int64_t)a->turn.measure_env_gen;
        case 61: return (int64_t)a->turn.vp.w;
        case 62: return (int64_t)a->turn.vp.h;
        case 63: return (int64_t)a->turn.vp.scale;
        case 64: return (int64_t)a->code[0].str_arena.used;
        case 65: return (int64_t)a->code[1].str_arena.used;
        case 66: return (int64_t)a->mcache_count;
        case 67: return (int64_t)a->cfg.mcache_max_entries;
        case 68: return (int64_t)a->cfg.code_str_arena_bytes;
        case 69: return (int64_t)a->code[a->code_active].str_arena.used;
        default: return 0;
    }
}

uint64_t am_t_app_u64(const AmApp *a, int32_t id) {
    if (id == 0) return a->committed_state;
    if (id == 1) return a->turn.token;
    if (id == 2) return a->code[a->code_active].schema_hash;
    if (id == 3) return a->turn.view_root;
    if (id == 4) return a->code[0].schema_hash;
    if (id == 5) return a->code[1].schema_hash;
    return 0;
}

void *am_t_app_ptr(AmApp *a, int32_t id) {
    switch (id) {
        case 0: return a->tree_buf[0];
        case 1: return a->tree_buf[1];
        case 2: return a->patch_buf;
        case 3: return &a->ctx;
        case 4: return &a->frame;
        case 5: return &a->nursery[0];
        case 6: return &a->nursery[1];
        case 7: return &a->old_gen[0];
        case 8: return &a->old_gen[1];
        case 9: return &a->code[0];
        case 10: return &a->code[1];
        case 11: return &a->code[0].str_arena;
        case 12: return &a->code[1].str_arena;
        case 13: return a->code[0].strs;
        case 14: return a->code[1].strs;
        case 15: return a->nursery[0].base;
        case 16: return a->nursery[1].base;
        case 17: return a->old_gen[0].base;
        case 18: return a->old_gen[1].base;
        default: return NULL;
    }
}

void am_t_app_set(AmApp *a, int32_t id, int64_t v) {
    switch (id) {
        case 0: a->has_tree = (v != 0); break;
        case 1: a->committed_view_epoch = (uint32_t)v; break;
        case 2: a->committed_frame_seq = (uint32_t)v; break;
        case 3: a->next_view_epoch = (uint32_t)v; break;
        case 4: a->frame.cap = (size_t)v; break;
        case 5: a->ctx.fuel = v; break;
        case 6: a->ctx.work = v; break;
        case 7: a->ctx.trap = (int)v; break;
        case 8: a->ctx.arena = (v == 0) ? &a->nursery[0] : (v == 1 ? &a->frame : &a->nursery[a->state_active]); break;
        case 9: a->turn.vp.w = (int32_t)v; break;
        case 10: a->turn.vp.h = (int32_t)v; break;
        case 11: a->turn.vp.scale = (int32_t)v; break;
        case 12: a->turn.measure_env_gen = (uint32_t)v; break;
        case 13: a->next_effect_id = (uint32_t)v; break;
        case 14: a->busy = (uint32_t)v; break;
        case 15: a->committed_state = (AmVal)v; break;
        case 16: a->host_policy_mask = (uint32_t)v; break;
        case 17: a->committed_vp.h = (int32_t)v; break;
        case 18: a->committed_vp.safe_top = (int32_t)v; break;
        case 19: a->committed_vp.safe_bot = (int32_t)v; break;
        case 20: a->committed_vp.scale = (int32_t)v; break;
        case 21: a->committed_measure_env_gen = (uint32_t)v; break;
        case 22: a->turn_state = (AmTurnState)v; break;
        case 23: a->turn.token = (uint64_t)v; break;
        case 24: a->turn.tree_changed = (v != 0); break;
        case 25: a->turn.view_root = (AmVal)v; break;
        case 26: a->turn.frame_mark = (size_t)v; break;
        case 27: a->turn.fuel_mark = v; break;
        case 28: a->turn.work_mark = v; break;
        case 29: a->code[0].loaded = (v != 0); break;
        case 30: a->cfg.bc_max_strs = (uint32_t)v; break;
        case 31: a->code[0].is_aot = (v != 0); break;
        case 32: a->code[1].loaded = (v != 0); break;
        case 33: a->code[1].is_aot = (v != 0); break;
        default: break;
    }
}

void am_t_app_set_u64(AmApp *a, int32_t id, uint64_t v) {
    if (id == 0) a->committed_state = (AmVal)v;
    else if (id == 1) a->turn.view_root = (AmVal)v;
    else if (id == 2) a->turn.token = v;
}
uint64_t am_t_app_sizeof(void) { return (uint64_t)sizeof(AmApp); }
void am_t_app_set_code_strs(AmApp *a, int32_t slot, AmVal *strs) { a->code[slot].strs = strs; }
void am_t_app_copy_ctx(AmApp *a, const AmExecCtx *c) { a->ctx = *c; }
void am_t_arena_init(AmArena *ar, uint8_t *base, uint64_t cap, uint32_t id) { am_arena_init(ar, base, (size_t)cap, (uint8_t)id); }
uint64_t am_t_arena_used(const AmArena *ar) { return (uint64_t)ar->used; }
void am_t_arena_set_used(AmArena *ar, uint64_t u) { ar->used = (size_t)u; }
void am_t_arena_set_cap(AmArena *ar, uint64_t c) { ar->cap = (size_t)c; }
int32_t am_t_ptr_valid(const AmArena *s, const void *p, uint32_t tag) { return am_ptr_valid(s, p, (uint8_t)tag) ? 1 : 0; }
int32_t am_t_ct_memeq(const uint8_t *a, const uint8_t *b, uint64_t n) { return am_ct_memeq(a, b, (size_t)n) ? 1 : 0; }
uint32_t am_t_lazy_max_rows(int32_t sc, int32_t ih) { return am_lazy_max_rows(sc, ih); }
int64_t am_t_lazy_logical_base(int64_t sy, int64_t lb, int64_t ch, int32_t sc) { return am_lazy_logical_base_q4(sy, lb, ch, sc); }
int64_t am_t_lazy_phys_surface(int32_t sc) { return am_lazy_phys_surface_q4(sc); }
int32_t am_t_lazy_covered(int64_t sy, int64_t vh, int64_t ih, int64_t wb, int64_t sp, int64_t lb, int64_t ch) {
    return am_lazy_is_viewport_covered(sy, vh, ih, wb, sp, lb, ch) ? 1 : 0;
}
uint64_t am_t_vnode_info(int32_t id) {
    if (id == 0) return (uint64_t)sizeof(AmVNodeObj);
    if (id == 1) return (uint64_t)(offsetof(AmVNodeObj, lazy_max_overscan) + sizeof(((AmVNodeObj *)0)->lazy_max_overscan));
    if (id == 2) return (uint64_t)offsetof(AmVNodeObj, scroll_target_y_q4);
    if (id == 3) return (uint64_t)(offsetof(AmVNodeObj, style) + sizeof(AmLayoutStyle));
    if (id == 4) return (uint64_t)offsetof(AmVNodeObj, props);
    if (id == 5) return (uint64_t)sizeof(AmBindEntry);
    if (id == 6) return (uint64_t)sizeof(AmExecCtx);
    return (uint64_t)sizeof(AmArena);
}
void am_t_ctx_init(AmExecCtx *c, AmApp *app, AmArena *ar, const AmArena *s0, const AmArena *s1,
                   const AmArena *s2, const AmArena *s3, uint32_t ns, int64_t fuel, int64_t work, void *cs) {
    memset(c, 0, sizeof(*c)); c->app = app; c->arena = ar; c->spaces[0] = s0; c->spaces[1] = s1;
    c->spaces[2] = s2; c->spaces[3] = s3; c->nspaces = ns; c->fuel = fuel; c->work = work; c->code_slot = cs;
}
void am_t_ctx_set_arena(AmExecCtx *c, AmArena *ar) { c->arena = ar; }
void am_t_ctx_set_trap(AmExecCtx *c, int32_t t) { c->trap = t; }
int32_t am_t_ctx_get_trap(const AmExecCtx *c) { return c->trap; }
int32_t am_t_ctx_get_depth(const AmExecCtx *c) { return (int32_t)c->depth; }
void am_t_ctx_set_depth(AmExecCtx *c, uint32_t d) { c->depth = d; }
void am_t_ctx_set_budgets(AmExecCtx *c, int64_t fuel, int64_t work) { c->fuel = fuel; c->work = work; }

void am_t_app_stage_scroll(AmApp *a, uint32_t list_id, int64_t y, int32_t vel, uint32_t seq) {
    a->staged_scroll[0].list_id = list_id; a->staged_scroll[0].scroll_y = y;
    a->staged_scroll[0].velocity = vel; a->staged_scroll[0].sample_seq = seq;
    a->staged_scroll[0].origin_gen = 0; a->turn.staged_scroll_count = 1U;
}

void am_t_arena_reset(AmArena *ar) { am_arena_reset(ar); }
int32_t am_t_arena_contains(const AmArena *ar, const void *p, uint64_t n) { return am_arena_contains(ar, p, (size_t)n) ? 1 : 0; }
void *am_t_val_obj(const AmExecCtx *c, AmVal v, int32_t tag) { return am_val_obj(c, v, (AmValTag)tag); }
int32_t am_t_val_get_i64(AmVal v, int64_t *out) { return am_val_get_i64(v, out) ? 1 : 0; }
int32_t am_t_val_get_str(const AmExecCtx *c, AmVal v, const uint8_t **b, uint32_t *n) { return am_val_get_str(c, v, b, n) ? 1 : 0; }
int32_t am_t_val_get_vec(const AmExecCtx *c, AmVal v, AmVal **e, uint32_t *n) { return am_val_get_vec(c, v, e, n) ? 1 : 0; }
void am_t_sha256(const uint8_t *d, uint64_t n, uint8_t out[32]) { am_sha256(d, (size_t)n, out); }
void am_t_hmac_sha256(const uint8_t *k, uint64_t kn, const uint8_t *d, uint64_t dn, uint8_t out[32]) { am_hmac_sha256(k, (size_t)kn, d, (size_t)dn, out); }
AmApp *am_t_app_create_slab_arena(int32_t preset, uint32_t code_str_arena_bytes) {
    AmSlabConfig cfg = *am_t_slab_preset(preset);
    if (code_str_arena_bytes != 0U) cfg.code_str_arena_bytes = code_str_arena_bytes;
    return am_app_create_with_config(0U, &cfg);
}
uint64_t am_t_rt_const_str(AmApp *a, uint32_t slot, const uint8_t *s, uint32_t n, int32_t *out_err) {
    int err = 0;
    AmVal v = am_rt_const_str(&a->ctx, slot, s, n, &err);
    if (out_err) *out_err = (int32_t)err;
    return (uint64_t)v;
}
int32_t am_t_utf8_valid(const uint8_t *p, uint64_t n) { return am_utf8_valid(p, (size_t)n) ? 1 : 0; }
uint32_t am_t_utf8_cps(const uint8_t *p, uint64_t n) { return am_utf8_codepoints(p, (size_t)n); }
int32_t am_t_amev_wr_hdr(uint8_t *b, uint64_t cap, uint32_t fl, uint32_t ve, uint32_t sq, uint32_t cnt) {
    return am_amev_write_header(b, (size_t)cap, (uint16_t)fl, ve, sq, cnt);
}
int32_t am_t_amef_add(AmEfWriter *w, uint32_t eid, uint32_t k, const uint8_t *p, uint32_t pl) {
    return am_amef_add(w, eid, (uint8_t)k, p, pl);
}
int32_t am_t_ammq_wr_hdr(uint8_t *b, uint32_t rd, uint64_t tok, uint32_t gen, uint32_t cnt) {
    return am_ammq_write_header(b, (uint16_t)rd, tok, gen, cnt);
}
int32_t am_t_ammr_wr_hdr(uint8_t *b, uint64_t cap, uint32_t rd, uint64_t tok, uint32_t gen, uint32_t cnt) {
    return am_ammr_write_header(b, (size_t)cap, (uint16_t)rd, tok, gen, cnt);
}
void am_t_pw_finish(AmPw *w, uint32_t fl, uint32_t ve, uint32_t sq) { am_pw_finish(w, (uint16_t)fl, ve, sq); }
void am_t_pw_create(AmPw *w, uint32_t id, uint32_t k) { am_pw_create(w, id, (uint8_t)k); }
void am_t_pw_present_begin(AmPw *w, uint32_t d, uint32_t tot) { am_pw_present_begin(w, (uint8_t)d, tot); }
void am_t_pw_present_entry(AmPw *w, uint32_t sid, uint32_t rid, uint32_t pk, const uint8_t *t, uint32_t tl) {
    am_pw_present_entry(w, sid, rid, (uint8_t)pk, t, (uint16_t)tl);
}
void am_t_pw_set_i32(AmPw *w, uint32_t id, uint32_t prop, int32_t v) { am_pw_set_i32(w, id, (uint16_t)prop, v); }
void am_t_pw_set_str(AmPw *w, uint32_t id, uint32_t prop, const uint8_t *s, uint32_t n) {
    am_pw_set_str(w, id, (uint16_t)prop, s, (uint16_t)n);
}
void am_t_pw_unset(AmPw *w, uint32_t id, uint32_t prop) { am_pw_unset(w, id, (uint16_t)prop); }
void am_t_pw_bind(AmPw *w, uint32_t id, uint32_t ek, uint32_t hid) { am_pw_bind(w, id, (uint8_t)ek, hid); }
uint8_t *am_t_slurp_bounded(const char *path, uint64_t min_n, uint64_t max_n, uint64_t *out_len) {
    if (out_len) *out_len = 0U;
    if (!path || max_n < min_n || max_n > (uint64_t)(64U * 1024U * 1024U)) return NULL;
    int flags = O_RDONLY | O_NONBLOCK;
#ifdef O_CLOEXEC
    flags |= O_CLOEXEC;
#endif
    int fd = open(path, flags);
    if (fd < 0) return NULL;
    struct stat st;
    if (fstat(fd, &st) != 0 || !S_ISREG(st.st_mode) || st.st_size < 0 ||
        (uint64_t)st.st_size < min_n || (uint64_t)st.st_size > max_n) {
        close(fd);
        return NULL;
    }
    size_t cap = (size_t)max_n + 1U;
    uint8_t *buf = (uint8_t *)malloc(cap);
    if (!buf) { close(fd); return NULL; }
    size_t got = 0U;
    for (;;) {
        ssize_t r = read(fd, buf + got, cap - got);
        if (r < 0) {
            if (errno == EINTR) continue;
            free(buf); close(fd); return NULL;
        }
        if (r == 0) break;
        got += (size_t)r;
        if (got > (size_t)max_n) { free(buf); close(fd); return NULL; }
    }
    close(fd);
    if ((uint64_t)got < min_n || (uint64_t)got > max_n) { free(buf); return NULL; }
    if (out_len) *out_len = (uint64_t)got;
    return buf;
}

#ifndef ALIEN_TOUCH_RELEASE
int32_t am_t_bc_apply_delta(const uint8_t *b, uint64_t bl, const uint8_t *d, uint64_t dl, uint8_t *o, uint64_t oc, uint64_t *ol) {
    size_t n = 0; int rc = am_bc_apply_delta(b, (size_t)bl, d, (size_t)dl, o, (size_t)oc, &n);
    if (ol) *ol = (uint64_t)n;
    return rc;
}
uint64_t am_t_reload_auth_sizeof(void) { return (uint64_t)sizeof(AmReloadAuth); }
void am_t_reload_auth_init(void *a, const uint8_t key[32]) { am_reload_auth_init((AmReloadAuth *)a, key); }
void am_t_reload_challenge(void *a, const uint8_t nh[16]) { am_reload_challenge((AmReloadAuth *)a, nh); }
void am_t_reload_auth_set_seq(void *a, uint64_t seq) { ((AmReloadAuth *)a)->last_reload_seq = seq; }
int32_t am_t_reload_verify_req(void *a, const uint8_t *req, uint64_t n) {
    const uint8_t *ao = NULL; uint32_t al = 0; uint64_t so = 0; uint8_t no[16];
    return am_reload_verify_request((AmReloadAuth *)a, req, (size_t)n, &ao, &al, &so, no);
}
int32_t am_t_reload_check_prebody(const uint8_t *hdr, uint64_t n, uint32_t *out_len) {
    return am_reload_check_prebody(hdr, (size_t)n, out_len);
}
void am_t_reload_host_mac(const uint8_t key[32], const uint8_t nh[16], const uint8_t nc[16], uint64_t seq, int32_t st, uint8_t out[32]) {
    am_reload_host_mac(key, nh, nc, seq, st, out);
}
int32_t am_t_app_hot_reload_auth(AmApp *app, void *a, const uint8_t *req, uint64_t n,
                                 AmPatchEnvelope *pe, AmMeasureEnvelope *me, uint8_t host_mac[32]) {
    return am_app_hot_reload_authenticated(app, (AmReloadAuth *)a, req, (size_t)n, NULL, 0U, pe, me, host_mac);
}
#else
uint64_t am_t_reload_auth_sizeof(void) { return 64U; }
void am_t_reload_auth_init(void *a, const uint8_t key[32]) { (void)a; (void)key; }
void am_t_reload_challenge(void *a, const uint8_t nh[16]) { (void)a; (void)nh; }
void am_t_reload_auth_set_seq(void *a, uint64_t seq) { (void)a; (void)seq; }
int32_t am_t_reload_verify_req(void *a, const uint8_t *req, uint64_t n) { (void)a; (void)req; (void)n; return AM_ERR_INVALID; }
int32_t am_t_reload_check_prebody(const uint8_t *hdr, uint64_t n, uint32_t *out_len) { (void)hdr; (void)n; (void)out_len; return AM_ERR_INVALID; }
void am_t_reload_host_mac(const uint8_t key[32], const uint8_t nh[16], const uint8_t nc[16], uint64_t seq, int32_t st, uint8_t out[32]) {
    (void)key; (void)nh; (void)nc; (void)seq; (void)st; (void)out;
}
int32_t am_t_app_hot_reload_auth(AmApp *app, void *a, const uint8_t *req, uint64_t n,
                                 AmPatchEnvelope *pe, AmMeasureEnvelope *me, uint8_t host_mac[32]) {
    (void)app; (void)a; (void)req; (void)n; (void)pe; (void)me; (void)host_mac; return AM_ERR_INVALID;
}
#endif

#ifdef AM_TEST_VTABLES_R79_BRANCH
extern const AmAotVTable r79_case_reset_vtable, r79_case_reset_ctl_vtable, r79_case_direct_vtable;
extern const AmAotVTable r79_match_work_vtable, r79_match_work_ctl_vtable, r79_pred_work_vtable;
extern const AmAotVTable r79_pred_work_ctl_vtable, r79_branch_shapes_vtable;
const AmAotVTable *am_t_vtable(int32_t idx) {
    static const AmAotVTable *const k_v[] = {
        &r79_case_reset_vtable, &r79_case_reset_ctl_vtable, &r79_case_direct_vtable,
        &r79_match_work_vtable, &r79_match_work_ctl_vtable, &r79_pred_work_vtable,
        &r79_pred_work_ctl_vtable, &r79_branch_shapes_vtable,
    };
    return (idx >= 0 && idx < 8) ? k_v[idx] : NULL;
}
#elif defined(AM_TEST_VTABLES_R79_CONST)
extern const AmAotVTable r79_str_loop_vtable;
const AmAotVTable *am_t_vtable(int32_t idx) { return idx == 0 ? &r79_str_loop_vtable : NULL; }
#elif defined(AM_TEST_VTABLES_R79_POOL)
extern const AmAotVTable pool601_vtable, bytes10_vtable, big10_vtable;
const AmAotVTable *am_t_vtable(int32_t idx) {
    if (idx == 0) return &pool601_vtable;
    if (idx == 1) return &bytes10_vtable;
    return idx == 2 ? &big10_vtable : NULL;
}
#elif defined(AM_TEST_VTABLES_WAVE2)
extern const AmAotVTable counter_vtable, pulse_vtable, spacer_vtable, edge_vtable;
extern const AmAotVTable inftail_vtable, fib_vtable, stack_vtable, trap_abs_vtable;
extern const AmAotVTable trap_clamp_vtable, shadow_vtable, r15scope_vtable;
const AmAotVTable *am_t_vtable(int32_t idx) {
    static const AmAotVTable *const k_v[] = {
        &counter_vtable, &pulse_vtable, &spacer_vtable, &edge_vtable,
        &inftail_vtable, &fib_vtable, &stack_vtable, &trap_abs_vtable,
        &trap_clamp_vtable, &shadow_vtable, &r15scope_vtable,
    };
    return (idx >= 0 && idx < 11) ? k_v[idx] : NULL;
}
#endif

#ifndef ALIEN_TOUCH_RELEASE
uint64_t am_t_tape_sizeof(void) { return (uint64_t)sizeof(AmDevTape); }
uint64_t am_t_tape_get(const AmDevTape *t, int32_t id) {
    switch (id) {
        case 0: return t->has_ckpt ? 1U : 0U;
        case 1: return t->ckpt_len;
        case 2: return t->ckpt_schema_hash;
        case 3: return t->turn_count;
        case 4: return (uint64_t)sizeof(t->ckpt_amst);
        case 5: return (uint64_t)sizeof(t->ev_buf);
        default: return 0;
    }
}
void am_t_tape_set(AmDevTape *t, int32_t id, uint32_t v) {
    if (id == 0) t->ckpt_len = v;
    else if (id == 1) t->turn_count = v;
    else if (id == 2) t->ev_off[0] = v;
    else if (id == 3) t->ev_len[0] = v;
    else if (id == 4) t->ckpt_amst[0] ^= (uint8_t)v;
}
#endif

#ifdef AM_TEST_WITH_PTHREAD
typedef struct { AmApp *app; const uint8_t *ev; size_t len; int32_t rcs[3]; } AmTThr;
static void *am_t_thr_entry(void *p) {
    AmTThr *t = (AmTThr *)p; AmPatchEnvelope pe; AmMeasureEnvelope me;
    t->rcs[0] = am_app_step(t->app, t->ev, t->len, &pe, &me);
    t->rcs[1] = am_app_commit(t->app, 1); t->rcs[2] = am_app_ack_effects(t->app);
    am_app_destroy(t->app); return NULL;
}
int32_t am_t_offthread_probe(AmApp *app, const uint8_t *ev, uint64_t len, int32_t out_rcs[3]) {
    AmTThr t; memset(&t, 0, sizeof(t)); t.app = app; t.ev = ev; t.len = (size_t)len;
    pthread_t th; if (pthread_create(&th, NULL, am_t_thr_entry, &t) != 0) return -1;
    if (pthread_join(th, NULL) != 0) return -2;
    memcpy(out_rcs, t.rcs, sizeof(t.rcs));
    return 0;
}
#endif

#ifdef AM_COUNTER_AOT
extern const AmAotVTable counter_vtable;
#endif
const AmAotVTable *am_t_counter_vtable(void) {
#ifdef AM_COUNTER_AOT
    return &counter_vtable;
#else
    return NULL;
#endif
}

#ifdef AM_TEST_WITH_IOS
#ifndef ALIEN_TOUCH_RELEASE
_Static_assert(sizeof(AmTapeReplayReport) == 24 && offsetof(AmTapeReplayReport, failed_turn_idx) == 4 && offsetof(AmTapeReplayReport, reload) == 8, "AmTapeReplayReport ABI");
#endif
uint64_t am_t_mock_sizeof(void) { return (uint64_t)sizeof(AmMockUIKit); }
AmIosHost *am_t_ios_host_create(uint32_t mask, AmMockUIKit *m) {
    AMUIKitOps ops = am_mock_uikit_ops(); return am_ios_host_create(mask, &ops, m);
}
AmIosHost *am_t_ios_host_create_cfg(uint32_t prof, uint32_t mask, AmMockUIKit *m, const AmSlabConfig *cfg) {
    AMUIKitOps ops = am_mock_uikit_ops(); return am_ios_host_create_with_config_profile(prof, mask, &ops, m, cfg);
}
typedef int (*AmTResetFn)(void *);
typedef int (*AmTCreateFn)(void *, uint32_t, AmViewKind);
typedef int (*AmTSetFrameFn)(void *, uint32_t, int32_t, int32_t, int32_t, int32_t);
typedef int (*AmTSetPropStrFn)(void *, uint32_t, uint16_t, const uint8_t *, uint16_t);
typedef int (*AmTUnsetPropFn)(void *, uint32_t, uint16_t);
typedef int (*AmTMeasureTextFn)(void *, uint16_t, uint16_t, int32_t, int32_t, uint16_t, const uint8_t *, uint16_t, int32_t *, int32_t *);
typedef int (*AmTAlienCreateFn)(void *, uint32_t, uint32_t);
typedef int (*AmTAlienStrFn)(void *, uint32_t, uint32_t, const uint8_t *, uint32_t);
typedef int (*AmTAlienUnsetFn)(void *, uint32_t, uint32_t);
typedef int (*AmTAlienMtFn)(void *, uint32_t, uint32_t, int32_t, int32_t, uint32_t, const uint8_t *, uint32_t, int32_t *, int32_t *);
static AmTAlienCreateFn g_t_cb_create = NULL;
static AmTAlienStrFn    g_t_cb_str    = NULL;
static AmTAlienUnsetFn  g_t_cb_unset  = NULL;
static AmTAlienMtFn     g_t_cb_mt     = NULL;
static int am_t_tramp_create(void *ctx, uint32_t id, AmViewKind k) {
    return g_t_cb_create(ctx, id, (uint32_t)k);
}
static int am_t_tramp_str(void *ctx, uint32_t id, uint16_t pid, const uint8_t *s, uint16_t n) {
    return g_t_cb_str(ctx, id, (uint32_t)pid, s, (uint32_t)n);
}
static int am_t_tramp_unset(void *ctx, uint32_t id, uint16_t pid) {
    return g_t_cb_unset(ctx, id, (uint32_t)pid);
}
static int am_t_tramp_mt(void *ctx, uint16_t fid, uint16_t fw, int32_t fs, int32_t mw, uint16_t ml,
                         const uint8_t *s, uint16_t sl, int32_t *ow, int32_t *oh) {
    return g_t_cb_mt(ctx, (uint32_t)fid, (uint32_t)fw, fs, mw, (uint32_t)ml, s, (uint32_t)sl, ow, oh);
}
AmIosHost *am_t_ios_host_create_ops(uint32_t prof, uint32_t mask, void *ctx, const AmSlabConfig *cfg,
                                    void *reset_fn, void *create_fn, void *set_frame_fn, void **out_orig_sf) {
    AMUIKitOps ops = am_mock_uikit_ops();
    if (out_orig_sf) { AmTSetFrameFn orig = ops.set_frame; memcpy(out_orig_sf, &orig, sizeof(orig)); }
    if (reset_fn) { AmTResetFn f; memcpy(&f, &reset_fn, sizeof(f)); ops.reset_all = f; }
    if (create_fn) { memcpy(&g_t_cb_create, &create_fn, sizeof(g_t_cb_create)); ops.create_view = am_t_tramp_create; }
    if (set_frame_fn) { AmTSetFrameFn f; memcpy(&f, &set_frame_fn, sizeof(f)); ops.set_frame = f; }
    return cfg ? am_ios_host_create_with_config_profile(prof, mask, &ops, ctx, cfg)
               : am_ios_host_create(mask, &ops, ctx);
}
AmIosHost *am_t_ios_host_create_ops_ext(uint32_t prof, uint32_t mask, void *ctx, const AmSlabConfig *cfg,
                                        void *create_fn, void *str_fn, void *unset_fn, void *mt_fn,
                                        void *out_origs[4]) {
    AMUIKitOps ops = am_mock_uikit_ops();
    if (out_origs) {
        AmTCreateFn oc = ops.create_view; memcpy(&out_origs[0], &oc, sizeof(oc));
        AmTSetPropStrFn os = ops.set_prop_str; memcpy(&out_origs[1], &os, sizeof(os));
        AmTUnsetPropFn ou = ops.unset_prop; memcpy(&out_origs[2], &ou, sizeof(ou));
        AmTMeasureTextFn om = ops.measure_text; memcpy(&out_origs[3], &om, sizeof(om));
    }
    if (create_fn) { memcpy(&g_t_cb_create, &create_fn, sizeof(g_t_cb_create)); ops.create_view = am_t_tramp_create; }
    if (str_fn) { memcpy(&g_t_cb_str, &str_fn, sizeof(g_t_cb_str)); ops.set_prop_str = am_t_tramp_str; }
    if (unset_fn) { memcpy(&g_t_cb_unset, &unset_fn, sizeof(g_t_cb_unset)); ops.unset_prop = am_t_tramp_unset; }
    if (mt_fn) { memcpy(&g_t_cb_mt, &mt_fn, sizeof(g_t_cb_mt)); ops.measure_text = am_t_tramp_mt; }
    return cfg ? am_ios_host_create_with_config_profile(prof, mask, &ops, ctx, cfg)
               : am_ios_host_create(mask, &ops, ctx);
}
int32_t am_t_ios_send_text_change(AmIosHost *h, uint32_t nid, uint32_t hid, uint32_t ep, uint32_t rev,
                                  const uint8_t *s, uint32_t n, uint32_t ts) {
    return am_ios_host_send_text_change(h, nid, hid, ep, rev, s, (uint16_t)n, ts);
}
int32_t am_t_ios_send_text_submit(AmIosHost *h, uint32_t nid, uint32_t hid, uint32_t ep, uint32_t rev,
                                  const uint8_t *s, uint32_t n, uint32_t ts) {
    return am_ios_host_send_text_submit(h, nid, hid, ep, rev, s, (uint16_t)n, ts);
}
int32_t am_t_ios_send_pan(AmIosHost *h, uint32_t nid, uint32_t hid, uint32_t ep,
                          int32_t dx, int32_t dy, int32_t vx, int32_t vy, uint32_t ph, uint32_t ts) {
    return am_ios_host_send_pan(h, nid, hid, ep, dx, dy, (int16_t)vx, (int16_t)vy, ph, ts);
}
int32_t am_t_ios_send_native_event(AmIosHost *h, uint32_t nid, uint32_t hid, uint32_t ep,
                                   int32_t ec, uint32_t a1, int32_t a2, const uint8_t *s, uint32_t n, uint32_t ts) {
    return am_ios_host_send_native_event(h, nid, hid, ep, ec, a1, a2, s, (uint16_t)n, ts);
}
int32_t am_t_ios_send_effect_result(AmIosHost *h, uint32_t eid, int32_t st, uint32_t ce,
                                    const uint8_t *s, uint32_t n, uint32_t ts) {
    return am_ios_host_send_effect_result(h, eid, st, ce, s, (uint16_t)n, ts);
}
int32_t am_t_ios_send_deep_link(AmIosHost *h, const uint8_t *s, uint32_t n, uint32_t ts) {
    return am_ios_host_send_deep_link(h, s, (uint16_t)n, ts);
}
int32_t am_t_ios_enqueue_deep_link(AmIosHost *h, const uint8_t *s, uint32_t n) {
    return am_ios_host_enqueue_deep_link(h, s, (uint16_t)n);
}
int32_t am_t_call_set_frame(void *fn, void *ctx, uint32_t id, int32_t x, int32_t y, int32_t w, int32_t h) {
    AmTSetFrameFn f; memcpy(&f, &fn, sizeof(f)); return f(ctx, id, x, y, w, h);
}
int32_t am_t_call_create_view(void *fn, void *ctx, uint32_t id, uint32_t k) {
    AmTCreateFn f; memcpy(&f, &fn, sizeof(f)); return f(ctx, id, (AmViewKind)k);
}
int32_t am_t_call_set_prop_str(void *fn, void *ctx, uint32_t id, uint32_t pid, const uint8_t *s, uint32_t n) {
    AmTSetPropStrFn f; memcpy(&f, &fn, sizeof(f)); return f(ctx, id, (uint16_t)pid, s, (uint16_t)n);
}
int32_t am_t_call_unset_prop(void *fn, void *ctx, uint32_t id, uint32_t pid) {
    AmTUnsetPropFn f; memcpy(&f, &fn, sizeof(f)); return f(ctx, id, (uint16_t)pid);
}
int32_t am_t_call_measure_text(void *fn, void *ctx, uint32_t fid, uint32_t fw, int32_t fs, int32_t mw,
                               uint32_t ml, const uint8_t *s, uint32_t sl, int32_t *ow, int32_t *oh) {
    AmTMeasureTextFn f; memcpy(&f, &fn, sizeof(f));
    return f(ctx, (uint16_t)fid, (uint16_t)fw, fs, mw, (uint16_t)ml, s, (uint16_t)sl, ow, oh);
}
int32_t am_t_ios_hot_reload_auth(AmIosHost *h, const uint8_t *req, uint64_t n, uint8_t out_mac[32]) {
#if !defined(ALIEN_TOUCH_RELEASE) && !defined(ALIEN_TOUCH_AOT_ONLY)
    AmReloadAuth auth; memset(&auth, 0, sizeof(auth));
    return am_ios_host_hot_reload_authenticated(h, &auth, req, (size_t)n, NULL, 0, out_mac);
#else
    (void)h; (void)req; (void)n; if (out_mac) memset(out_mac, 0, 32); return AM_ERR_BUSY;
#endif
}
#ifdef AM_TEST_WITH_PTHREAD
typedef struct {
    const AmIosHost *host;
    int64_t scroll_y;
    int64_t viewport_h;
    uint32_t overscan;
    int32_t rc;
    AmVarListWindow win;
} AmTVlThr;
static void *am_t_vl_thr_entry(void *p) {
    AmTVlThr *t = (AmTVlThr *)p;
    t->rc = am_ios_host_varlist_window(t->host, t->scroll_y, t->viewport_h, t->overscan, &t->win);
    return NULL;
}
int32_t am_t_offthread_varlist_win(const AmIosHost *h, int64_t scroll_y, int64_t viewport_h,
                                   uint32_t overscan, AmVarListWindow *io_win, int32_t *out_rc) {
    AmTVlThr t; memset(&t, 0, sizeof(t));
    t.host = h; t.scroll_y = scroll_y; t.viewport_h = viewport_h; t.overscan = overscan;
    if (io_win) t.win = *io_win;
    pthread_t th; if (pthread_create(&th, NULL, am_t_vl_thr_entry, &t) != 0) return -1;
    if (pthread_join(th, NULL) != 0) return -2;
    if (io_win) *io_win = t.win;
    if (out_rc) *out_rc = t.rc;
    return 0;
}
#endif
uint32_t am_t_mock_get(const AmMockUIKit *m, int32_t id) {
    switch (id) {
        case 0: return m->mutation_calls;
        case 1: return m->reset_calls;
        case 2: return m->next_slot;
        case 3: return m->root_id;
        case 4: return m->live_count;
        case 5: return m->presentation_depth;
        case 6: return m->measure_calls;
        case 7: return m->fail_on_mutation_n;
        default: return 0;
    }
}
void am_t_mock_set_reentrant(AmMockUIKit *m, AmIosHost *h, int32_t en) {
    m->host_for_reentrant_destroy = h; m->destroy_host_on_next_set_frame = (en != 0);
}
void am_t_mock_set_fail_n(AmMockUIKit *m, uint32_t n) { m->fail_on_mutation_n = n; }
uint32_t am_t_mock_pres_get(const AmMockUIKit *m, uint32_t i, int32_t id) {
    if (i >= AM_IOS_MAX_PRESENT_DEPTH) return 0;
    if (id == 0) return m->presentation[i].screen_id;
    if (id == 1) return m->presentation[i].root_node_id;
    if (id == 2) return m->presentation[i].pres_kind;
    if (id == 3) return m->presentation[i].title_len;
    return 0;
}
const AmMockView *am_t_mock_view_at(const AmMockUIKit *m, uint32_t slot) {
    return (slot < AM_MOCK_MAX_VIEWS) ? &m->views[slot] : NULL;
}
int64_t am_t_mock_view_get(const AmMockView *v, int32_t id) {
    if (!v) return 0;
    switch (id) {
        case 0: return v->alive ? 1 : 0;
        case 1: return (int64_t)v->node_id;
        case 2: return (int64_t)v->kind;
        case 3: return (int64_t)v->parent_id;
        case 4: return (int64_t)v->child_count;
        case 5: return (int64_t)v->x_q4;
        case 6: return (int64_t)v->y_q4;
        case 7: return (int64_t)v->w_q4;
        case 8: return (int64_t)v->h_q4;
        case 9: return (int64_t)v->text_len;
        case 10: return (int64_t)v->native_kind_len;
        case 11: return (int64_t)v->native_config_len;
        case 12: return (int64_t)v->tap_handler_id;
        case 13: return (int64_t)v->tap_view_epoch;
        case 14: return (int64_t)v->list_id;
        case 15: return (int64_t)v->total;
        case 16: return (int64_t)v->first;
        case 17: return (int64_t)v->end;
        case 18: return (int64_t)v->scroll_gen;
        case 19: return (int64_t)v->jump_seq;
        case 20: return (int64_t)v->placeholder_len;
        case 21: return v->scroll_y_q4;
        case 22: return (int64_t)v->bind_incarnation;
        case 23: return v->logical_base_y_q4;
        case 24: return (int64_t)v->enabled;
        default: return 0;
    }
}
int32_t am_t_mock_view_slot(const AmMockUIKit *m, const AmMockView *v) {
    if (!m || !v) return -1;
    uintptr_t va = (uintptr_t)v;
    uintptr_t base = (uintptr_t)&m->views[0];
    if (va < base) return -1;
    uintptr_t diff = va - base;
    if (diff >= sizeof(m->views) || (diff % sizeof(m->views[0])) != 0U) return -1;
    return (int32_t)(diff / sizeof(m->views[0]));
}
uint32_t am_t_mock_view_handler_epoch(const AmMockView *v, uint32_t ev) {
    return (v && ev <= AM_EV_KIND_MAX_UI) ? v->handler_epoch[ev] : 0;
}
int32_t am_t_mock_view_prop(const AmMockView *v, uint32_t pid) {
    return (v && pid <= AM_PROP_FOCUSED) ? v->props[pid] : 0;
}
uint32_t am_t_mock_view_handler(const AmMockView *v, uint32_t ev) {
    return (v && ev <= AM_EV_KIND_MAX_UI) ? v->handlers[ev] : 0;
}
uint32_t am_t_mock_view_child(const AmMockView *v, uint32_t idx) {
    return (v && idx < AM_MOCK_MAX_CHILDREN) ? v->children[idx] : 0;
}
const uint8_t *am_t_mock_view_str(const AmMockView *v, int32_t which) {
    if (!v) return NULL;
    if (which == 0) return v->text;
    if (which == 1) return v->native_kind;
    if (which == 2) return v->native_config;
    return v->placeholder;
}
int32_t am_t_https_url_valid(const uint8_t *s, uint64_t n) { return am_https_url_valid(s, (size_t)n) ? 1 : 0; }
int32_t am_t_validate_native_svc_json(const char *svc, const uint8_t *json, uint64_t n,
                                      uint32_t *out_flags, uint8_t *out_txt, uint32_t out_cap, uint32_t *out_len) {
    AmNativeServiceArgs a; memset(&a, 0, sizeof(a));
    if (out_flags) *out_flags = 0U;
    if (out_len) *out_len = 0U;
    int rc = am_validate_native_service_json(svc, json, (size_t)n, &a);
    if (rc == AM_OK) {
        if (out_flags) *out_flags = (a.has_title ? 1U : 0U) | (a.has_text ? 2U : 0U) | (a.has_url ? 4U : 0U);
        if (out_len) *out_len = a.text_len;
        if (out_txt && out_cap > 0U && a.text_len > 0U) {
            uint32_t cp = a.text_len < out_cap ? a.text_len : out_cap;
            memcpy(out_txt, a.text, cp);
        }
    }
    return rc;
}
int32_t am_t_ios_load_bc(AmIosHost *h, const uint8_t *bc, uint64_t n) {
#ifndef ALIEN_TOUCH_AOT_ONLY
    return am_ios_host_load_bytecode(h, bc, (size_t)n);
#else
    (void)h; (void)bc; (void)n; return AM_ERR_INVALID;
#endif
}
int32_t am_t_ios_hot_reload(AmIosHost *h, const uint8_t *bc, uint64_t n, const uint8_t *vp, uint64_t vpn) {
#if !defined(ALIEN_TOUCH_RELEASE) && !defined(ALIEN_TOUCH_AOT_ONLY)
    return am_ios_host_hot_reload(h, bc, (size_t)n, vp, (size_t)vpn);
#else
    (void)h; (void)bc; (void)n; (void)vp; (void)vpn; return AM_ERR_INVALID;
#endif
}
int32_t am_t_ios_hot_reload_diff(AmIosHost *h, const uint8_t *bc, uint64_t n, const uint8_t *vp, uint64_t vpn) {
#if !defined(ALIEN_TOUCH_RELEASE) && !defined(ALIEN_TOUCH_AOT_ONLY)
    return am_ios_host_hot_reload_diff(h, bc, (size_t)n, vp, (size_t)vpn);
#else
    (void)h; (void)bc; (void)n; (void)vp; (void)vpn; return AM_ERR_INVALID;
#endif
}
int32_t am_t_ios_tape_start(AmIosHost *h) {
#if !defined(ALIEN_TOUCH_RELEASE) && !defined(ALIEN_TOUCH_AOT_ONLY)
    return am_ios_host_tape_start(h);
#else
    (void)h; return AM_ERR_INVALID;
#endif
}
int32_t am_t_ios_tape_stop(AmIosHost *h) {
#if !defined(ALIEN_TOUCH_RELEASE) && !defined(ALIEN_TOUCH_AOT_ONLY)
    return am_ios_host_tape_stop(h);
#else
    (void)h; return AM_ERR_INVALID;
#endif
}
uint32_t am_t_ios_tape_count(const AmIosHost *h) {
#if !defined(ALIEN_TOUCH_RELEASE) && !defined(ALIEN_TOUCH_AOT_ONLY)
    return am_ios_host_tape_count(h);
#else
    (void)h; return 0U;
#endif
}
int32_t am_t_ios_tape_recording(const AmIosHost *h) {
#if !defined(ALIEN_TOUCH_RELEASE) && !defined(ALIEN_TOUCH_AOT_ONLY)
    return am_ios_host_tape_recording(h) ? 1 : 0;
#else
    (void)h; return 0;
#endif
}
int32_t am_t_ios_tape_replay_reload(AmIosHost *h, const uint8_t *bc, uint64_t n, uint32_t fl, void *rep) {
#if !defined(ALIEN_TOUCH_RELEASE) && !defined(ALIEN_TOUCH_AOT_ONLY)
    return am_ios_host_tape_replay_reload(h, bc, (size_t)n, fl, (AmTapeReplayReport *)rep);
#else
    (void)h; (void)bc; (void)n; (void)fl; (void)rep; return AM_ERR_INVALID;
#endif
}
#endif
#endif /* !AM_TEST_ONLY_ANIM && !AM_TEST_ONLY_PHASE0 */

#ifdef AM_TEST_ONLY_PHASE0
#include "am_aot_rt.h"
#include "am_arena.h"
int32_t am_t_p0_in_range(int64_t v) { return am_i_mob_in_range(v) ? 1 : 0; }
int32_t am_t_p0_mob_bin(int32_t op, int64_t a, int64_t b, int64_t *r) {
    switch (op) {
        case 0: return am_mob_add(a, b, r) ? 1 : 0;
        case 1: return am_mob_sub(a, b, r) ? 1 : 0;
        case 2: return am_mob_mul(a, b, r) ? 1 : 0;
        case 3: return am_mob_div_trunc(a, b, r);
        case 4: return am_mob_mod_trunc(a, b, r);
        case 5: return am_mob_shl(a, b, r);
        case 6: return am_mob_shr_arith(a, b, r);
        case 7: return am_mob_shr_log(a, b, r);
        default: return -1;
    }
}
uint64_t am_t_p0_muldiv_u64(uint64_t a, uint64_t b, uint64_t c) { return am_muldiv_floor_u64(a, b, c); }
uint64_t am_t_p0_val_from_i59(int64_t v) { return am_val_from_i59(v); }
int64_t am_t_p0_val_to_i59(uint64_t v) { return am_val_to_i59(v); }
int32_t am_t_p0_val_pred(int32_t which, uint64_t v) {
    if (which == 0) return am_val_is_fixnum(v) ? 1 : 0;
    if (which == 1) return am_val_is_nil(v) ? 1 : 0;
    if (which == 2) return am_val_is_bool(v) ? 1 : 0;
    return am_val_truthy(v) ? 1 : 0;
}
int32_t am_t_p0_utf8_valid(const uint8_t *s, uint64_t n) { return am_utf8_valid(s, (size_t)n) ? 1 : 0; }
uint32_t am_t_p0_utf8_cps(const uint8_t *s, uint64_t n) { return am_utf8_codepoints(s, (size_t)n); }
uint64_t am_t_p0_utf8_trunc(const uint8_t *s, uint64_t n, uint64_t maxb) { return (uint64_t)am_utf8_truncate_len(s, (size_t)n, (size_t)maxb); }
void am_t_p0_sha256(const uint8_t *d, uint64_t n, uint8_t out[32]) { am_sha256(d, (size_t)n, out); }
void am_t_p0_hmac_sha256(const uint8_t *k, uint64_t kn, const uint8_t *d, uint64_t dn, uint8_t out[32]) {
    am_hmac_sha256(k, (size_t)kn, d, (size_t)dn, out);
}
int32_t am_t_p0_ct_memeq(const uint8_t *a, const uint8_t *b, uint64_t n) { return am_ct_memeq(a, b, (size_t)n) ? 1 : 0; }
int64_t am_t_p0_lazy_phys(int32_t sc) { return am_lazy_phys_surface_q4(sc); }
uint32_t am_t_p0_lazy_max_rows(int32_t sc, int32_t ih) { return am_lazy_max_rows(sc, ih); }
uint32_t am_t_p0_lazy_worst_vis(uint32_t tot, int32_t vh, int32_t ih) { return am_lazy_worst_vis_rows(tot, vh, ih); }
int32_t am_t_p0_lazy_covered(int64_t sy, int64_t vh, int64_t ih, int64_t wb, int64_t sp, int64_t lb, int64_t ch) {
    return am_lazy_is_viewport_covered(sy, vh, ih, wb, sp, lb, ch) ? 1 : 0;
}
void am_t_p0_wr_u32(uint8_t *b, uint32_t v) { am_wr_u32(b, v); }
uint32_t am_t_p0_rd_u32(const uint8_t *b) { return am_rd_u32(b); }
void am_t_p0_wr_i64(uint8_t *b, int64_t v) { am_wr_i64(b, v); }
int64_t am_t_p0_rd_i64(const uint8_t *b) { return am_rd_i64(b); }
uint32_t am_t_p0_bc_call(uint32_t op, uint32_t d, uint32_t b, uint32_t f) { return am_bc_enc_call((uint8_t)op, d, b, f); }
uint32_t am_t_p0_bc_field(int32_t which, uint32_t w) {
    if (which == 0) return am_bc_op(w);
    if (which == 1) return am_bc_call_dst(w);
    if (which == 2) return am_bc_call_base(w);
    return am_bc_call_fn(w);
}
_Static_assert(sizeof(AmArena) == 32 && offsetof(AmArena, base) == 0 && offsetof(AmArena, cap) == 8 && offsetof(AmArena, used) == 16 && offsetof(AmArena, arena_id) == 24, "Phase0 AmArena ABI");
void *am_t_p0_arena_alloc_raw(AmArena *ar, uint64_t sz) { return am_arena_alloc_raw(ar, (size_t)sz); }
void *am_t_p0_arena_alloc_obj(AmArena *ar, uint32_t tag, uint32_t sz) { return am_arena_alloc_obj(ar, (AmValTag)tag, sz); }
void *am_t_p0_arena_alloc_obj_uninit(AmArena *ar, uint32_t tag, uint32_t sz) { return am_arena_alloc_obj_uninit(ar, (AmValTag)tag, sz); }
int32_t am_t_p0_profile_fn(int32_t which, uint32_t prof, uint32_t a, int32_t b) {
    switch (which) {
        case 0: return am_profile_valid(prof) ? 1 : 0;
        case 1: return (int32_t)am_profile_view_count(prof);
        case 2: return am_profile_view_admitted(prof, a) ? 1 : 0;
        case 3: return am_profile_prop_i32_admitted(prof, (uint16_t)a) ? 1 : 0;
        case 4: return am_profile_prop_str_admitted(prof, (uint16_t)a) ? 1 : 0;
        case 5: return am_profile_event_admitted(prof, (uint8_t)a) ? 1 : 0;
        case 6: return am_profile_event_bindable(prof, (uint8_t)a, (uint8_t)b) ? 1 : 0;
        case 7: return am_profile_effect_admitted(prof, (uint8_t)a) ? 1 : 0;
        case 8: return (int32_t)am_profile_cap_mask(prof);
        case 9: return am_prop_i32_default((uint16_t)a);
        case 10: return am_prop_i32_valid((uint16_t)a, b) ? 1 : 0;
        default: return 0;
    }
}
int64_t am_t_p0_const(int32_t id) {
    switch (id) {
        case 0: return AM_OK; case 1: return AM_ERR_RELOAD_SEQ;
        case 2: return AM_I_MOB_MIN; case 3: return AM_I_MOB_MAX;
        case 4: return (int64_t)AM_MAGIC_AMBP; case 5: return (int64_t)AM_MAGIC_AMEV;
        case 6: return (int64_t)AM_MAGIC_AMEF; case 7: return (int64_t)AM_MAGIC_AMMQ;
        case 8: return (int64_t)AM_MAGIC_AMMR; case 9: return (int64_t)AM_MAGIC_AMST;
        case 10: return (int64_t)AM_MAGIC_AMBC; case 11: return (int64_t)AM_AMBP_HDR_SIZE;
        case 12: return (int64_t)AM_AMEV_REC_HDR_SIZE; case 13: return (int64_t)AM_AMMQ_HDR_SIZE;
        case 14: return (int64_t)AM_AMBC_HDR_SIZE; case 15: return AM_BP_SCROLL_RESTORE;
        case 16: return AM_PROP_SCROLL_CONTENT_H; case 17: return AM_PROP_TEST_ID;
        case 18: return AM_OP_COUNT; case 19: return (int64_t)AM_MAX_PRESENT_DEPTH;
        case 20: return AM_PROFILE_LEGACY_V1; case 21: return AM_PROFILE_WAVE3_V1;
        case 22: return AM_PROFILE_UI_V1; case 23: return AM_ERR_CANCELLED;
        case 24: return AM_ERR_UNAVAILABLE; case 25: return AM_VIEW_NATIVE;
        case 26: return AM_VIEW_KIND_COUNT; case 27: return AM_VIEW_KIND_COUNT_UI;
        case 28: return AM_SHEET_TOP_MARGIN_Q4; case 29: return AM_PROP_SCALE_Q8;
        case 30: return AM_PROP_SHEET_DETENT; case 31: return AM_PROP_NATIVE_KIND;
        case 32: return AM_PROP_NATIVE_CONFIG; case 33: return AM_EV_PINCH;
        case 34: return AM_EV_PAN; case 35: return AM_EV_DOUBLE_TAP;
        case 36: return AM_EV_NATIVE_EVENT; case 37: return AM_EFF_NATIVE;
        case 38: return (int64_t)AM_CAP_NATIVE; case 39: return AM_PROP_INPUT_TYPE;
        case 40: return AM_PROP_RETURN_KEY; case 41: return AM_PROP_FOCUSED;
        case 42: return AM_EV_LIFECYCLE;
        default: return 0;
    }
}
#endif /* AM_TEST_ONLY_PHASE0 */

#ifdef AM_TEST_WITH_ANIM
_Static_assert(sizeof(AmAnimOut) == 12 && sizeof(AmSpringConfig) == 40 && sizeof(AmDecayConfig) == 56 && sizeof(AmHeroRect) == 24, "AmAnim ABI");
uint64_t am_t_anim_sizeof(void) { return (uint64_t)sizeof(AmAnimEngine); }
uint32_t am_t_anim_pack(AmAnimHandle h) { return ((uint32_t)h.generation << 16) | (uint32_t)h.slot; }
AmAnimHandle am_t_anim_unpack(uint32_t u) { AmAnimHandle h; h.slot = (uint16_t)(u & 0xFFFFU); h.generation = (uint16_t)(u >> 16); return h; }
void am_t_anim_spring_preset(int32_t preset, AmSpringConfig *out) { *out = am_anim_spring_preset((AmSpringPreset)preset); }
void am_t_anim_decay_default(double d, AmDecayConfig *out) { *out = am_anim_decay_default(d); }
void am_t_anim_hero_eval(const AmHeroRect *a, const AmHeroRect *b, double p, AmHeroRect *out) { *out = am_anim_hero_eval(a, b, p); }
uint32_t am_t_anim_spring_start(AmAnimEngine *e, uint32_t nid, uint8_t pk, uint8_t fmt, double pos, double vel, double tgt, const AmSpringConfig *cfg) {
    return am_t_anim_pack(am_anim_spring_start(e, nid, pk, fmt, pos, vel, tgt, *cfg));
}
uint32_t am_t_anim_decay_start(AmAnimEngine *e, uint32_t nid, uint8_t pk, uint8_t fmt, double pos, double vel, const AmDecayConfig *cfg) {
    return am_t_anim_pack(am_anim_decay_start(e, nid, pk, fmt, pos, vel, *cfg));
}
uint32_t am_t_anim_snap_detent(AmAnimEngine *e, uint32_t nid, uint8_t pk, uint8_t fmt, double pos, double vel, double dec, const double *d, uint32_t dc, const AmSpringConfig *cfg, uint32_t *oidx) {
    return am_t_anim_pack(am_anim_snap_detent(e, nid, pk, fmt, pos, vel, dec, d, dc, *cfg, oidx));
}
uint32_t am_t_anim_hero_start(AmAnimEngine *e, uint32_t nid, const AmHeroRect *fr, const AmHeroRect *to, double ip, double iv, double tp, const AmSpringConfig *cfg) {
    return am_t_anim_pack(am_anim_hero_start(e, nid, *fr, *to, ip, iv, tp, *cfg));
}
int32_t am_t_anim_is_active(const AmAnimEngine *e, uint32_t h) { return am_anim_is_active(e, am_t_anim_unpack(h)) ? 1 : 0; }
int32_t am_t_anim_cancel(AmAnimEngine *e, uint32_t h) { return am_anim_cancel(e, am_t_anim_unpack(h)) ? 1 : 0; }
int32_t am_t_anim_retarget(AmAnimEngine *e, uint32_t h, double t) { return am_anim_spring_retarget(e, am_t_anim_unpack(h), t) ? 1 : 0; }
int32_t am_t_anim_get_state(const AmAnimEngine *e, uint32_t h, double *p, double *v) { return am_anim_get_state(e, am_t_anim_unpack(h), p, v) ? 1 : 0; }
int32_t am_t_anim_hero_get_rect(const AmAnimEngine *e, uint32_t h, AmHeroRect *r) { return am_anim_hero_get_rect(e, am_t_anim_unpack(h), r) ? 1 : 0; }
#endif

#ifdef AM_TEST_WITH_POSIX
#include <arpa/inet.h>
#include <errno.h>
#include <fcntl.h>
#include <netinet/tcp.h>
#include <poll.h>
#include <signal.h>
#include <stdio.h>
#include <stdlib.h>
#if defined(__linux__)
#include <sys/random.h>
#endif
#include <sys/socket.h>
#include <sys/stat.h>
#include <sys/wait.h>
#include <time.h>
#include <unistd.h>

void am_t_posix_ignore_sigpipe(void) { signal(SIGPIPE, SIG_IGN); }
int64_t am_t_posix_ns_now(void) {
    struct timespec t;
    if (clock_gettime(CLOCK_MONOTONIC, &t) != 0) return -1;
    return (int64_t)t.tv_sec * 1000000000LL + (int64_t)t.tv_nsec;
}
void am_t_posix_sleep_ms(int32_t ms) { struct timespec t = { ms / 1000, (long)(ms % 1000) * 1000000L }; nanosleep(&t, NULL); }
void am_t_posix_random(uint8_t *p, uint64_t n) {
#if defined(__linux__)
    size_t rem = (size_t)n;
    while (rem) { ssize_t g = getrandom(p, rem, 0); if (g > 0) { p += g; rem -= (size_t)g; } }
#else
    arc4random_buf(p, (size_t)n);
#endif
}
int32_t am_t_posix_dial(uint32_t port) {
    int fd = socket(AF_INET, SOCK_STREAM, 0), on = 1;
    if (fd < 0) return -1;
    (void)setsockopt(fd, IPPROTO_TCP, TCP_NODELAY, &on, sizeof(on));
    struct sockaddr_in a; memset(&a, 0, sizeof(a));
    a.sin_family = AF_INET; a.sin_addr.s_addr = htonl(INADDR_LOOPBACK); a.sin_port = htons((uint16_t)port);
    if (connect(fd, (struct sockaddr *)&a, sizeof(a)) != 0) { close(fd); return -1; }
    return (int32_t)fd;
}
int32_t am_t_posix_listen_loopback(uint32_t *out_port) {
    int fd = socket(AF_INET, SOCK_STREAM, 0), on = 1;
    if (fd < 0) return -1;
    (void)setsockopt(fd, SOL_SOCKET, SO_REUSEADDR, &on, sizeof(on));
    struct sockaddr_in sa; memset(&sa, 0, sizeof(sa));
    sa.sin_family = AF_INET; sa.sin_addr.s_addr = htonl(INADDR_LOOPBACK);
    socklen_t slen = sizeof(sa);
    if (bind(fd, (struct sockaddr *)&sa, sizeof(sa)) != 0 || listen(fd, 4) != 0 ||
        getsockname(fd, (struct sockaddr *)&sa, &slen) != 0) { close(fd); return -1; }
    if (out_port) *out_port = (uint32_t)ntohs(sa.sin_port);
    return (int32_t)fd;
}
int32_t am_t_posix_poll_in(int32_t fd, int32_t ms) {
    for (;;) {
        struct pollfd pf = { fd, POLLIN, 0 };
        int r = poll(&pf, 1, ms);
        if (r < 0 && errno == EINTR) continue;
        return r > 0 ? 1 : (r == 0 ? 0 : -1);
    }
}
int32_t am_t_posix_accept(int32_t lfd, int32_t timeout_ms) {
    if (lfd < 0) return -1;
    int64_t t0 = am_t_posix_ns_now();
    if (t0 < 0) return -1;
    int fl = fcntl(lfd, F_GETFL, 0);
    if (fl < 0) return -1;
    int added_nb = !(fl & O_NONBLOCK);
    if (added_nb && fcntl(lfd, F_SETFL, fl | O_NONBLOCK) != 0) return -1;
    int64_t dl = t0 + (int64_t)(timeout_ms > 0 ? timeout_ms : 0) * 1000000LL;
    int32_t res = -1;
    int tried = 0;
    for (;;) {
        int64_t now = am_t_posix_ns_now();
        if (now < 0 || (tried && now >= dl)) break;
        tried = 1;
        int cfd = accept(lfd, NULL, NULL);
        if (cfd >= 0) {
            int cfl = fcntl(cfd, F_GETFL, 0);
            if (cfl < 0 || fcntl(cfd, F_SETFL, cfl & ~O_NONBLOCK) != 0) {
                close(cfd);
                break;
            }
            res = (int32_t)cfd;
            break;
        }
        if (errno == EINTR) continue;
        if (errno != EAGAIN && errno != EWOULDBLOCK) break;
        now = am_t_posix_ns_now();
        if (now < 0 || now >= dl) break;
        int64_t rem_ns = dl - now;
        int wait_ms = (int)((rem_ns + 999999LL) / 1000000LL);
        if (wait_ms > 60000) wait_ms = 60000;
        struct pollfd pf = { lfd, POLLIN, 0 };
        int pr = poll(&pf, 1, wait_ms);
        if (pr < 0 && errno != EINTR) break;
    }
    if (added_nb) (void)fcntl(lfd, F_SETFL, fl);
    return res;
}
void am_t_posix_set_rst(int32_t fd) { struct linger lg = { 1, 0 }; (void)setsockopt(fd, SOL_SOCKET, SO_LINGER, &lg, sizeof(lg)); }
int64_t am_t_posix_read(int32_t fd, uint8_t *b, uint64_t n) {
    for (;;) { ssize_t g = read(fd, b, (size_t)n); if (g < 0 && errno == EINTR) continue; return (int64_t)g; }
}
int64_t am_t_posix_write(int32_t fd, const uint8_t *b, uint64_t n) {
    for (;;) { ssize_t g = write(fd, b, (size_t)n); if (g < 0 && errno == EINTR) continue; return (int64_t)g; }
}
int64_t am_t_posix_send_nosig(int32_t fd, const uint8_t *b, uint64_t n) {
#ifdef MSG_NOSIGNAL
    return (int64_t)send(fd, b, (size_t)n, MSG_NOSIGNAL);
#else
    return (int64_t)send(fd, b, (size_t)n, 0);
#endif
}
void am_t_posix_close(int32_t fd) { if (fd >= 0) close(fd); }
int32_t am_t_posix_spawn(const uint8_t *argv_nul, int32_t argc, int32_t *out_fds) {
    if (argc <= 0 || argc > 24) return -1;
    char *av[25]; const uint8_t *p = argv_nul;
    for (int32_t i = 0; i < argc; ++i) { av[i] = (char *)(uintptr_t)p; p += strlen((const char *)p) + 1U; }
    av[argc] = NULL;
    int pin[2], pout[2];
    if (pipe(pin) != 0) return -1;
    if (pipe(pout) != 0) { close(pin[0]); close(pin[1]); return -1; }
    pid_t pid = fork();
    if (pid < 0) { close(pin[0]); close(pin[1]); close(pout[0]); close(pout[1]); return -1; }
    if (pid == 0) {
        dup2(pin[0], 0); dup2(pout[1], 1);
        close(pin[0]); close(pin[1]); close(pout[0]); close(pout[1]);
        execv(av[0], av); _exit(99);
    }
    close(pin[0]); close(pout[1]);
    out_fds[0] = (int32_t)pin[1]; out_fds[1] = (int32_t)pout[0];
    return (int32_t)pid;
}
int32_t am_t_posix_wait_exit(int32_t pid, int32_t ms) {
    if (pid <= 0) return -1;
    int64_t t0 = am_t_posix_ns_now();
    int64_t e = t0 >= 0 ? t0 + (int64_t)(ms > 0 ? ms : 0) * 1000000LL : -1;
    for (;;) {
        int st = 0; pid_t r = waitpid((pid_t)pid, &st, WNOHANG);
        if (r == (pid_t)pid) return WIFEXITED(st) ? WEXITSTATUS(st) : 128 + WTERMSIG(st);
        if (r < 0 && errno != EINTR) return -1;
        int64_t now = e >= 0 ? am_t_posix_ns_now() : -1;
        if (e < 0 || now < 0 || now >= e) {
            (void)kill((pid_t)pid, SIGKILL);
            int64_t k0 = am_t_posix_ns_now();
            int64_t kd = k0 >= 0 ? k0 + 2000LL * 1000000LL : -1;
            for (int i = 0; i < 200; ++i) {
                pid_t wr = waitpid((pid_t)pid, &st, WNOHANG);
                if (wr == (pid_t)pid) break;
                if (wr < 0 && errno != EINTR) break;
                if (kd >= 0) {
                    int64_t kn = am_t_posix_ns_now();
                    if (kn >= 0 && kn >= kd) break;
                }
                if (wr == 0) am_t_posix_sleep_ms(10);
            }
            return -1;
        }
        if (r == 0) am_t_posix_sleep_ms(2);
    }
}
void am_t_posix_kill_term(int32_t pid) { if (pid > 0) kill((pid_t)pid, SIGTERM); }
int32_t am_t_posix_file_mode(const char *path) { struct stat st; return stat(path, &st) == 0 ? (int32_t)(st.st_mode & 0777) : -1; }
int32_t am_t_posix_chmod(const char *path, uint32_t mode) { return chmod(path, (mode_t)mode) == 0 ? 0 : -1; }
int32_t am_t_posix_mkfifo(const char *path, uint32_t mode) { return mkfifo(path, (mode_t)mode) == 0 ? 0 : -1; }
int32_t am_t_posix_rename(const char *a, const char *b) { return rename(a, b) == 0 ? 0 : -1; }
int32_t am_t_posix_unlink(const char *path) { return unlink(path) == 0 ? 0 : -1; }
int32_t am_t_posix_set_mtime_offset(const char *path, int64_t delta_sec) {
    struct timespec ts[2]; ts[0].tv_sec = time(NULL) + delta_sec; ts[0].tv_nsec = 0; ts[1] = ts[0];
    return utimensat(AT_FDCWD, path, ts, 0) == 0 ? 0 : -1;
}
#endif
