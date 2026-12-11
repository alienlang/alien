/* Freestanding wasm32 AOT-only core bridge (alien_touch_core.wasm).
 * Dead-strips the AMBC bytecode verifier & interpreter via -DAM_WASM_AOT_ONLY
 * and links directly against pure-Alien compiled app.aot.wasm modules. */
#include "am_runtime.h"

#if !defined(__wasm32__)
#error "The AOT wasm32 bridge requires wasm32"
#endif

#ifndef AM_WASM_AOT_ONLY
#error "am_wasm_aot_exports.c requires -DAM_WASM_AOT_ONLY"
#endif

#define AM_WASM_EXPORT(name) __attribute__((export_name(#name)))
#define AM_WASM_IMPORT(mod, name) __attribute__((import_module(#mod), import_name(#name)))
#define AM_WASM_PAGE_BYTES 65536U
#define AM_AOT_RODATA_BYTES 65536U
#define AM_AOT_ARGSTACK_SLOTS 4096U
/* Leaf operand-stack helpers (VNode2..7, Vec1..8, Struct1..6) write up to 8 slots
 * at aot_sp and delegate only to non-reentrant C am_rt_* helpers (never calling back
 * into app exports); 1 wrapper *err slot + max recursion depth (64) * 48 + 8 = 3081. */
_Static_assert(AM_AOT_ARGSTACK_SLOTS >= 1U + 64U * 48U + 8U, "AOT argstack headroom for leaf operand-stack wrappers");

/* Pin wasm32 AmExecCtx & AmArena field offsets used by lib/touch/aot_wasm32.aln. */
_Static_assert(sizeof(void *) == 4U, "wasm32 pointer size");
_Static_assert(offsetof(AmExecCtx, arena) == 4U, "AmExecCtx.arena offset changed (sync aot_wasm32.aln)");
_Static_assert(offsetof(AmExecCtx, spaces) == 8U, "AmExecCtx.spaces offset changed (sync aot_wasm32_stubs.aln)");
_Static_assert(offsetof(AmExecCtx, nspaces) == 40U, "AmExecCtx.nspaces offset changed (sync aot_wasm32_stubs.aln)");
_Static_assert(offsetof(AmExecCtx, depth) == 44U, "AmExecCtx.depth offset changed (sync aot_wasm32.aln)");
_Static_assert(offsetof(AmExecCtx, fuel) == 48U, "AmExecCtx.fuel offset changed (sync aot_wasm32.aln)");
_Static_assert(offsetof(AmExecCtx, work) == 56U, "AmExecCtx.work offset changed (sync aot_wasm32.aln)");
_Static_assert(offsetof(AmExecCtx, cap_mask) == 64U, "AmExecCtx.cap_mask offset changed (sync aot_wasm32_stubs.aln)");
_Static_assert(AM_CAP_TIMER == (1U << (AM_EFF_TIMER - 1U)) &&
               AM_CAP_LOG == (1U << (AM_EFF_LOG - 1U)) &&
               AM_CAP_HAPTIC == (1U << (AM_EFF_HAPTIC - 1U)) &&
               AM_CAP_NET == (1U << (AM_EFF_HTTP - 1U)) &&
               AM_CAP_STORAGE == (1U << (AM_EFF_STORAGE - 1U)),
               "AM_CAP_* bit positions must equal 1u << (AM_EFF_* - 1) (sync aot_wasm32_stubs.aln)");
_Static_assert(offsetof(AmExecCtx, trap) == 68U, "AmExecCtx.trap offset changed (sync aot_wasm32.aln)");
_Static_assert(offsetof(AmArena, base) == 0U, "AmArena.base offset changed (sync aot_wasm32.aln)");
_Static_assert(offsetof(AmArena, cap) == 4U, "AmArena.cap offset changed (sync aot_wasm32.aln)");
_Static_assert(offsetof(AmArena, used) == 8U, "AmArena.used offset changed (sync aot_wasm32.aln)");
_Static_assert(offsetof(AmArena, arena_id) == 12U, "AmArena.arena_id offset changed (sync aot_wasm32.aln)");

/* App entrypoints imported from the pure-Alien compiled app.aot.wasm module. */
AM_WASM_IMPORT(app, init)       extern int32_t  am_aot_app_init(AmExecCtx *ctx, AmVal *out);
AM_WASM_IMPORT(app, update)     extern int32_t  am_aot_app_update(AmExecCtx *ctx, AmVal st, AmVal ev, AmVal *out);
AM_WASM_IMPORT(app, view)       extern int32_t  am_aot_app_view(AmExecCtx *ctx, AmVal st, AmVal *out);
AM_WASM_IMPORT(app, render_row) extern int32_t  am_aot_app_render_row(AmExecCtx *ctx, AmVal st, int64_t lid, int64_t idx, AmVal *out);
AM_WASM_IMPORT(app, meta)       extern uint64_t am_aot_app_meta(uint32_t which);

typedef enum {
    AM_WASM_BUF_BC = 0, AM_WASM_BUF_AMEV = 1, AM_WASM_BUF_AMMR = 2, AM_WASM_BUF_COUNT = 3
} AmWasmBufKind;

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
    uint32_t ptr;
    uint32_t len;
    uint32_t meta0;
    uint32_t meta1;
} AmWasmOut;

/* Compiler-emitted fallback intrinsics (explicit byte loops so -O0 never self-recurses). */
void *memcpy(void *dst, const void *src, size_t n) {
    uint8_t *d = (uint8_t *)dst; const uint8_t *s = (const uint8_t *)src;
    for (size_t i = 0; i < n; ++i) d[i] = s[i];
    return dst;
}
void *memmove(void *dst, const void *src, size_t n) {
    uint8_t *d = (uint8_t *)dst; const uint8_t *s = (const uint8_t *)src;
    if (d < s) { for (size_t i = 0; i < n; ++i) d[i] = s[i]; }
    else if (d > s) { for (size_t i = n; i > 0; --i) d[i - 1] = s[i - 1]; }
    return dst;
}
void *memset(void *dst, int c, size_t n) {
    uint8_t *d = (uint8_t *)dst;
    for (size_t i = 0; i < n; ++i) d[i] = (uint8_t)c;
    return dst;
}

extern unsigned char __heap_base;
static _Alignas(8) uint8_t  g_aot_rodata[AM_AOT_RODATA_BYTES];
static _Alignas(8) uint64_t g_aot_argstack[AM_AOT_ARGSTACK_SLOTS];
static AmAotVTable g_aot_vt;
static AmApp *app;
static AmWasmOut out;
static uint32_t instance_gen;
static uint32_t buf_ptrs[AM_WASM_BUF_COUNT], buf_caps[AM_WASM_BUF_COUNT];

static uint32_t offset(const void *p) { return (uint32_t)(uintptr_t)p; }

static const AmSlabConfig *tier_config(uint32_t tier) {
    if (tier == 0U) return &AM_SLAB_WIDGET;
    if (tier == 1U) return &AM_SLAB_COMPACT;
    if (tier == 2U) return &AM_SLAB_FEED;
    return NULL;
}

static size_t tier_pages(uint32_t tier) {
    /* AOT-only slab plan drops vm_regs (128 KiB), verify_scratch, both VM bc/
     * consts buffers, slot 1's strs/str_arena and fwd_code[1], shrinking each
     * tier's AmApp footprint by ~272 KiB (WIDGET 908 KB -> 629 KB, COMPACT
     * 3,086 KB -> 2,086 KB, FEED 6,441 KB -> 5,130 KB). Each tier reserves
     * enough extra 64 KiB pages for __heap_base + AMEV/AMMR buffers above the
     * slab. Pre-AOT-diet baseline was {24, 59, 112} (1.5 / 3.7 / 7.0 MiB). */
    static const uint8_t pages[] = {22, 46, 94};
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

AM_WASM_EXPORT(am_wasm_rodata_base)
uint32_t am_wasm_rodata_base(void) { return offset(g_aot_rodata); }

AM_WASM_EXPORT(am_wasm_rodata_cap)
uint32_t am_wasm_rodata_cap(void) { return AM_AOT_RODATA_BYTES; }

AM_WASM_EXPORT(am_wasm_argstack_base)
uint32_t am_wasm_argstack_base(void) { return offset(g_aot_argstack); }

AM_WASM_EXPORT(am_wasm_init)
int32_t am_wasm_init(uint32_t profile, uint32_t policy_mask, uint32_t tier) {
    if (app != NULL) return AM_ERR_BUSY;
    const AmSlabConfig *cfg = tier_config(tier);
    if (!am_profile_valid(profile) || cfg == NULL) return AM_ERR_INVALID;
    out = (AmWasmOut){0};

    uint32_t mr_cap = AM_AMMR_HDR_SIZE + 12U * AM_MAX_MEASURE_BATCH;
    size_t slab_bytes = am_app_required_bytes_for(cfg);
    size_t pages = tier_pages(tier);
    uint64_t end = (uint64_t)pages * AM_WASM_PAGE_BYTES;
    uint64_t base = ((uint64_t)offset(&__heap_base) + 15U) & ~UINT64_C(15);
    uint64_t ev = base + slab_bytes;
    if (slab_bytes == 0U || ev + mr_cap + AM_AMEV_HDR_SIZE > end) return finish(AM_ERR_OOM);
    uint64_t room = end - ev - mr_cap;
    uint32_t ev_cap = room < AM_EVENT_BUF_MAX_BYTES ? (uint32_t)room : AM_EVENT_BUF_MAX_BYTES;
    uint64_t mr = ev + ev_cap;
    size_t have = __builtin_wasm_memory_size(0);
    if (pages > have && __builtin_wasm_memory_grow(0, pages - have) == (size_t)-1) {
        return finish(AM_ERR_OOM);
    }
    app = am_app_init_with_config_profile(profile, policy_mask, (void *)(uintptr_t)base, slab_bytes, cfg);
    if (app == NULL) return finish(AM_ERR_OOM);
    app->next_token |= UINT64_C(1) << 32;
    buf_ptrs[AM_WASM_BUF_BC] = 0U;
    buf_ptrs[AM_WASM_BUF_AMEV] = (uint32_t)ev;
    buf_ptrs[AM_WASM_BUF_AMMR] = (uint32_t)mr;
    buf_caps[AM_WASM_BUF_BC] = 0U;
    buf_caps[AM_WASM_BUF_AMEV] = ev_cap;
    buf_caps[AM_WASM_BUF_AMMR] = mr_cap;
    return AM_OK;
}

static int vt_init(AmExecCtx *ctx, AmVal *out_val) { return am_aot_app_init(ctx, out_val); }
static int vt_update(AmExecCtx *ctx, AmVal st, AmVal ev, AmVal *out_val) {
    return am_aot_app_update(ctx, st, ev, out_val);
}
static int vt_view(AmExecCtx *ctx, AmVal st, AmVal *out_val) {
    return am_aot_app_view(ctx, st, out_val);
}
static int vt_render_row(AmExecCtx *ctx, AmVal st, int64_t lid, int64_t idx, AmVal *out_val) {
    return am_aot_app_render_row(ctx, st, lid, idx, out_val);
}

AM_WASM_EXPORT(am_wasm_register_aot)
int32_t am_wasm_register_aot(void) {
    uint32_t state = am_wasm_turn_state();
    if (state == AM_WASM_STATE_UNINIT) return AM_ERR_INVALID;
    if (state != AM_WASM_STATE_IDLE_NO_CODE) return AM_ERR_BUSY;
    out = (AmWasmOut){0};
    uint64_t schema_off_u64 = am_aot_app_meta(0U);
    uint64_t schema_len_u64 = am_aot_app_meta(1U);
    uint64_t schema_hash = am_aot_app_meta(2U);
    uint64_t cap_mask_u64 = am_aot_app_meta(3U);
    uint64_t has_rrow_u64 = am_aot_app_meta(4U);
    if (schema_off_u64 > AM_AOT_RODATA_BYTES ||
        schema_len_u64 > AM_AOT_RODATA_BYTES - schema_off_u64 ||
        cap_mask_u64 > UINT32_MAX || has_rrow_u64 > 1U) {
        return finish(AM_ERR_INVALID);
    }
    uint32_t schema_off = (uint32_t)schema_off_u64;
    uint32_t schema_len = (uint32_t)schema_len_u64;
    uint32_t cap_mask = (uint32_t)cap_mask_u64;
    uint32_t has_rrow = (uint32_t)has_rrow_u64;
    am_memset(&g_aot_vt, 0, sizeof(g_aot_vt));
    g_aot_vt.abi_version = 1U;
    g_aot_vt.cap_mask = cap_mask;
    g_aot_vt.schema_hash = schema_hash;
    g_aot_vt.schema_desc = g_aot_rodata + schema_off;
    g_aot_vt.schema_desc_len = schema_len;
    g_aot_vt.fn_init = vt_init;
    g_aot_vt.fn_update = vt_update;
    g_aot_vt.fn_view = vt_view;
    g_aot_vt.fn_render_row = has_rrow ? vt_render_row : NULL;
    g_aot_vt.fn_migrate = NULL;
    return finish(am_app_register_aot(app, &g_aot_vt));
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

AM_WASM_EXPORT(am_wasm_instance_gen) uint32_t am_wasm_instance_gen(void) { return instance_gen; }
AM_WASM_EXPORT(am_wasm_out_ptr)      uint32_t am_wasm_out_ptr(void) { return offset(&out); }
AM_WASM_EXPORT(am_wasm_buf_ptr)      uint32_t am_wasm_buf_ptr(uint32_t k) {
    return app != NULL && k < AM_WASM_BUF_COUNT ? buf_ptrs[k] : 0U;
}
AM_WASM_EXPORT(am_wasm_buf_cap)      uint32_t am_wasm_buf_cap(uint32_t k) {
    return app != NULL && k < AM_WASM_BUF_COUNT ? buf_caps[k] : 0U;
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
    int32_t rc = am_app_provide_measures(app, token, input(AM_WASM_BUF_AMMR), ammr_len, &patch, &measure);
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

AM_WASM_EXPORT(am_wasm_committed_view_epoch) uint32_t am_wasm_committed_view_epoch(void) {
    return am_app_committed_view_epoch(app);
}
AM_WASM_EXPORT(am_wasm_committed_code_epoch) uint32_t am_wasm_committed_code_epoch(void) {
    return am_app_committed_code_epoch(app);
}
AM_WASM_EXPORT(am_wasm_committed_frame_seq) uint32_t am_wasm_committed_frame_seq(void) {
    return am_app_committed_frame_seq(app);
}

/* Direct Wasm-to-Wasm exports of am_rt_* helpers imported by app.aot.wasm. */
AM_WASM_EXPORT(am_rt_const_str_reserve)
int32_t w_const_str_reserve(AmExecCtx *c, uint32_t n, uint64_t b) { return am_rt_const_str_reserve(c, n, b); }
AM_WASM_EXPORT(am_rt_const_str)
AmVal w_const_str(AmExecCtx *c, uint32_t i, const uint8_t *p, uint32_t n, int *e) {
    return am_rt_const_str(c, i, p, n, e);
}
AM_WASM_EXPORT(am_rt_str_cat)
AmVal w_str_cat(AmExecCtx *c, AmVal a, AmVal b, int *e) { return am_rt_str_cat(c, a, b, e); }
AM_WASM_EXPORT(am_rt_str_eq)
int32_t w_str_eq(AmExecCtx *c, AmVal a, AmVal b, int *e) { return am_rt_str_eq(c, a, b, e) ? 1 : 0; }
AM_WASM_EXPORT(am_rt_str_from_int)
AmVal w_str_from_int(AmExecCtx *c, int64_t v, int *e) { return am_rt_str_from_int(c, v, e); }
AM_WASM_EXPORT(am_rt_str_byte_len)
int64_t w_str_byte_len(AmExecCtx *c, AmVal s, int *e) { return am_rt_str_byte_len(c, s, e); }
AM_WASM_EXPORT(am_rt_str_codepoints)
int64_t w_str_codepoints(AmExecCtx *c, AmVal s, int *e) { return am_rt_str_codepoints(c, s, e); }
AM_WASM_EXPORT(am_rt_str_slice)
AmVal w_str_slice(AmExecCtx *c, AmVal s, int64_t a, int64_t b, int *e) { return am_rt_str_slice(c, s, a, b, e); }
AM_WASM_EXPORT(am_rt_mk_pair)
AmVal w_mk_pair(AmExecCtx *c, AmVal a, AmVal b, int *e) { return am_rt_mk_pair(c, a, b, e); }
AM_WASM_EXPORT(am_rt_car)
AmVal w_car(AmExecCtx *c, AmVal p, int *e) { return am_rt_car(c, p, e); }
AM_WASM_EXPORT(am_rt_cdr)
AmVal w_cdr(AmExecCtx *c, AmVal p, int *e) { return am_rt_cdr(c, p, e); }
AM_WASM_EXPORT(am_rt_mk_vec)
AmVal w_mk_vec(AmExecCtx *c, const AmVal *el, uint32_t n, int *e) { return am_rt_mk_vec(c, el, n, e); }
AM_WASM_EXPORT(am_rt_vec_get)
AmVal w_vec_get(AmExecCtx *c, AmVal v, int64_t i, int *e) { return am_rt_vec_get(c, v, i, e); }
AM_WASM_EXPORT(am_rt_vec_len)
int64_t w_vec_len(AmExecCtx *c, AmVal v, int *e) { return am_rt_vec_len(c, v, e); }
AM_WASM_EXPORT(am_rt_vec_set)
AmVal w_vec_set(AmExecCtx *c, AmVal v, int64_t i, AmVal x, int *e) { return am_rt_vec_set(c, v, i, x, e); }
AM_WASM_EXPORT(am_rt_vec_push)
AmVal w_vec_push(AmExecCtx *c, AmVal v, AmVal x, int *e) { return am_rt_vec_push(c, v, x, e); }
AM_WASM_EXPORT(am_rt_vec_slice)
AmVal w_vec_slice(AmExecCtx *c, AmVal v, int64_t a, int64_t b, int *e) { return am_rt_vec_slice(c, v, a, b, e); }
AM_WASM_EXPORT(am_rt_mk_struct)
AmVal w_mk_struct(AmExecCtx *c, uint32_t t, const AmVal *f, uint32_t n, int *e) {
    return am_rt_mk_struct(c, t, f, n, e);
}
AM_WASM_EXPORT(am_rt_struct_get)
AmVal w_struct_get(AmExecCtx *c, AmVal s, uint32_t i, int *e) { return am_rt_struct_get(c, s, i, e); }
AM_WASM_EXPORT(am_rt_struct_tag_of)
uint32_t w_struct_tag_of(AmExecCtx *c, AmVal s, int *e) { return am_rt_struct_tag_of(c, s, e); }
AM_WASM_EXPORT(am_rt_mk_vnode)
AmVal w_mk_vnode(AmExecCtx *c, const AmVal *a, uint32_t n, int *e) { return am_rt_mk_vnode(c, a, n, e); }
AM_WASM_EXPORT(am_rt_mk_effect)
AmVal w_mk_effect(AmExecCtx *c, uint32_t k, AmVal p, int *e) { return am_rt_mk_effect(c, k, p, e); }
AM_WASM_EXPORT(am_rt_freeze)
AmVal w_freeze(AmExecCtx *c, AmVal v, int *e) { return am_rt_freeze(c, v, e); }
