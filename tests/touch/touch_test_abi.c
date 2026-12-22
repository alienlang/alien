/*
 * tests/touch/touch_test_abi.c -- Razor-thin C ABI bridge for Pure-Alien
 * Pure-Alien touch test suites: opaque AmApp/AmDevTape/AmMockUIKit field access,
 * static-inline AmVal/AmArena helpers, pthread trampoline, and by-value
 * AMUIKitOps/AmAnim struct wrappers. Zero test logic lives here.
 */
#define _POSIX_C_SOURCE 200809L
#include <stddef.h>
#include <stdint.h>
#include <string.h>
#ifdef AM_TEST_WITH_ANIM
#include "am_anim.h"
#endif
#ifndef AM_TEST_ONLY_ANIM
#include "am_runtime.h"
#include "am_aot_rt.h"
#ifdef AM_TEST_WITH_PTHREAD
#include <pthread.h>
#endif
#ifdef AM_TEST_WITH_IOS
#include "am_ios_reconciler.h"
#include "AMUIKitMockRuntime.h"
#endif

_Static_assert(sizeof(AmEvRec) == 64 && offsetof(AmEvRec, arg0) == 16 && offsetof(AmEvRec, str) == 56, "AmEvRec ABI");
_Static_assert(sizeof(AmPatchEnvelope) == 72 && offsetof(AmPatchEnvelope, patch_bytes) == 16 && offsetof(AmPatchEnvelope, patch_len) == 24, "AmPatchEnvelope ABI");
_Static_assert(sizeof(AmMeasureEnvelope) == 32 && offsetof(AmMeasureEnvelope, ammq_bytes) == 16 && offsetof(AmMeasureEnvelope, ammq_len) == 24, "AmMeasureEnvelope ABI");
_Static_assert(sizeof(AmBpOp) == 136 && offsetof(AmBpOp, str) == 48 && offsetof(AmBpOp, payload) == 120, "AmBpOp ABI");
_Static_assert(sizeof(AmAotVTable) == 72 && offsetof(AmAotVTable, fn_init) == 32 && offsetof(AmAotVTable, fn_migrate) == 64, "AmAotVTable ABI");
_Static_assert(sizeof(AmSlabConfig) == 68 && sizeof(AmPw) == 24 && sizeof(AmFlexItem) == 32 && sizeof(AmLazyIn) == 56 && sizeof(AmLazyOut) == 56, "Core struct ABI");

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
int32_t am_t_val_get_str(const AmExecCtx *c, AmVal v, const uint8_t **b, uint32_t *n) { return am_val_get_str(c, v, b, n) ? 1 : 0; }
int32_t am_t_val_get_vec(const AmExecCtx *c, AmVal v, AmVal **e, uint32_t *n) { return am_val_get_vec(c, v, e, n) ? 1 : 0; }
void am_t_sha256(const uint8_t *d, uint64_t n, uint8_t out[32]) { am_sha256(d, (size_t)n, out); }
int32_t am_t_utf8_valid(const uint8_t *p, uint64_t n) { return am_utf8_valid(p, (size_t)n) ? 1 : 0; }
uint32_t am_t_utf8_cps(const uint8_t *p, uint64_t n) { return am_utf8_codepoints(p, (size_t)n); }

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
    pthread_join(th, NULL); memcpy(out_rcs, t.rcs, sizeof(t.rcs)); return 0;
}
#endif

#ifdef AM_TEST_WITH_IOS
uint64_t am_t_mock_sizeof(void) { return (uint64_t)sizeof(AmMockUIKit); }
AmIosHost *am_t_ios_host_create(uint32_t mask, AmMockUIKit *m) {
    AMUIKitOps ops = am_mock_uikit_ops(); return am_ios_host_create(mask, &ops, m);
}
uint32_t am_t_mock_get(const AmMockUIKit *m, int32_t id) {
    if (id == 0) return m->mutation_calls;
    if (id == 1) return m->reset_calls;
    if (id == 2) return m->next_slot;
    if (id == 3) return m->root_id;
    return 0;
}
#endif
#endif /* AM_TEST_ONLY_ANIM */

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
