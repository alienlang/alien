/* Freestanding wasm32 AOT-only core bridge (alien_touch_core.wasm).
 * Dead-strips the AMBC bytecode verifier & interpreter via -DAM_WASM_AOT_ONLY
 * and shares the common turn/buffer/commit ABI with am_wasm_exports.c. */
#ifndef AM_WASM_AOT_ONLY
#error "am_wasm_aot_exports.c requires -DAM_WASM_AOT_ONLY"
#endif

#define AM_WASM_IMPORT(mod, name) __attribute__((import_module(#mod), import_name(#name)))
#define AM_AOT_RODATA_BYTES 65536U
#define AM_AOT_ARGSTACK_SLOTS 4096U

#include "am_runtime.h"

static _Alignas(8) uint8_t g_aot_rodata[AM_AOT_RODATA_BYTES];
static _Alignas(8) uint64_t g_aot_argstack[AM_AOT_ARGSTACK_SLOTS];
static AmAotVTable g_aot_vt;

#include "am_wasm_exports.c"

/* Headroom for 1 root + 64 nested AOT calls x 48 args + 8 guard slots. */
_Static_assert(AM_AOT_ARGSTACK_SLOTS >= 1U + 64U * 48U + 8U, "AOT argstack headroom");
_Static_assert(sizeof(void *) == 4U && offsetof(AmExecCtx, arena) == 4U && offsetof(AmExecCtx, spaces) == 8U &&
               offsetof(AmExecCtx, nspaces) == 40U && offsetof(AmExecCtx, depth) == 44U && offsetof(AmExecCtx, fuel) == 48U &&
               offsetof(AmExecCtx, work) == 56U && offsetof(AmExecCtx, cap_mask) == 64U && offsetof(AmExecCtx, trap) == 68U,
               "AmExecCtx wasm32 ABI offsets");
_Static_assert(offsetof(AmArena, base) == 0U && offsetof(AmArena, cap) == 4U && offsetof(AmArena, used) == 8U &&
               offsetof(AmArena, arena_id) == 12U, "AmArena wasm32 ABI offsets");
_Static_assert(AM_CAP_TIMER == (1U << (AM_EFF_TIMER - 1U)) && AM_CAP_LOG == (1U << (AM_EFF_LOG - 1U)) &&
               AM_CAP_HAPTIC == (1U << (AM_EFF_HAPTIC - 1U)) && AM_CAP_NET == (1U << (AM_EFF_HTTP - 1U)) &&
               AM_CAP_STORAGE == (1U << (AM_EFF_STORAGE - 1U)), "AM_CAP bit positions");

AM_WASM_IMPORT(app, init) extern int32_t am_aot_app_init(AmExecCtx *ctx, AmVal *out);
AM_WASM_IMPORT(app, update) extern int32_t am_aot_app_update(AmExecCtx *ctx, AmVal st, AmVal ev, AmVal *out);
AM_WASM_IMPORT(app, view) extern int32_t am_aot_app_view(AmExecCtx *ctx, AmVal st, AmVal *out);
AM_WASM_IMPORT(app, render_row) extern int32_t am_aot_app_render_row(AmExecCtx *ctx, AmVal st, int64_t lid, int64_t idx, AmVal *out);
AM_WASM_IMPORT(app, meta) extern uint64_t am_aot_app_meta(uint32_t which);

AM_WASM_EXPORT(am_wasm_rodata_base) uint32_t am_wasm_rodata_base(void) { return offset(g_aot_rodata); }
AM_WASM_EXPORT(am_wasm_rodata_cap) uint32_t am_wasm_rodata_cap(void) { return AM_AOT_RODATA_BYTES; }
AM_WASM_EXPORT(am_wasm_argstack_base) uint32_t am_wasm_argstack_base(void) { return offset(g_aot_argstack); }

AM_WASM_EXPORT(am_wasm_register_aot) int32_t am_wasm_register_aot(void) {
    uint32_t st = am_wasm_turn_state();
    if (st == AM_WASM_STATE_UNINIT) return AM_ERR_INVALID;
    if (st != AM_WASM_STATE_IDLE_NO_CODE) return AM_ERR_BUSY;
    out = (AmWasmOut){0};
    uint64_t off = am_aot_app_meta(0U), len = am_aot_app_meta(1U), cap = am_aot_app_meta(3U), rrow = am_aot_app_meta(4U);
    if (off > AM_AOT_RODATA_BYTES || len > AM_AOT_RODATA_BYTES - off || cap > UINT32_MAX || rrow > 1U)
        return finish(AM_ERR_INVALID);
    am_memset(&g_aot_vt, 0, sizeof(g_aot_vt));
    g_aot_vt.abi_version = 1U; g_aot_vt.cap_mask = (uint32_t)cap;
    g_aot_vt.schema_desc = g_aot_rodata + (uint32_t)off; g_aot_vt.schema_desc_len = (uint32_t)len;
    g_aot_vt.fn_render_row = rrow ? (int (*)(AmExecCtx *, AmVal, int64_t, int64_t, AmVal *))(uintptr_t)1U : NULL;
    return finish(am_app_register_aot(app, &g_aot_vt));
}

#define W_RT(ret, nm, sig, args) AM_WASM_EXPORT(am_rt_##nm) ret w_##nm sig { return am_rt_##nm args; }
W_RT(int32_t, const_str_reserve, (AmExecCtx *c, uint32_t n, uint64_t b), (c, n, b))
W_RT(AmVal, const_str, (AmExecCtx *c, uint32_t i, const uint8_t *p, uint32_t n, int *e), (c, i, p, n, e))
W_RT(AmVal, str_cat, (AmExecCtx *c, AmVal a, AmVal b, int *e), (c, a, b, e))
AM_WASM_EXPORT(am_rt_str_eq) int32_t w_str_eq(AmExecCtx *c, AmVal a, AmVal b, int *e) { return am_rt_str_eq(c, a, b, e) ? 1 : 0; }
W_RT(AmVal, str_from_int, (AmExecCtx *c, int64_t v, int *e), (c, v, e))
W_RT(int64_t, str_byte_len, (AmExecCtx *c, AmVal s, int *e), (c, s, e))
W_RT(int64_t, str_codepoints, (AmExecCtx *c, AmVal s, int *e), (c, s, e))
W_RT(AmVal, str_slice, (AmExecCtx *c, AmVal s, int64_t a, int64_t b, int *e), (c, s, a, b, e))
W_RT(AmVal, mk_pair, (AmExecCtx *c, AmVal a, AmVal b, int *e), (c, a, b, e))
W_RT(AmVal, car, (AmExecCtx *c, AmVal p, int *e), (c, p, e))
W_RT(AmVal, cdr, (AmExecCtx *c, AmVal p, int *e), (c, p, e))
W_RT(AmVal, mk_vec, (AmExecCtx *c, const AmVal *el, uint32_t n, int *e), (c, el, n, e))
W_RT(AmVal, vec_get, (AmExecCtx *c, AmVal v, int64_t i, int *e), (c, v, i, e))
W_RT(int64_t, vec_len, (AmExecCtx *c, AmVal v, int *e), (c, v, e))
W_RT(AmVal, vec_set, (AmExecCtx *c, AmVal v, int64_t i, AmVal x, int *e), (c, v, i, x, e))
W_RT(AmVal, vec_push, (AmExecCtx *c, AmVal v, AmVal x, int *e), (c, v, x, e))
W_RT(AmVal, vec_slice, (AmExecCtx *c, AmVal v, int64_t a, int64_t b, int *e), (c, v, a, b, e))
W_RT(AmVal, mk_struct, (AmExecCtx *c, uint32_t t, const AmVal *f, uint32_t n, int *e), (c, t, f, n, e))
W_RT(AmVal, struct_get, (AmExecCtx *c, AmVal s, uint32_t i, int *e), (c, s, i, e))
W_RT(uint32_t, struct_tag_of, (AmExecCtx *c, AmVal s, int *e), (c, s, e))
W_RT(AmVal, mk_vnode, (AmExecCtx *c, const AmVal *a, uint32_t n, int *e), (c, a, n, e))
W_RT(AmVal, mk_effect, (AmExecCtx *c, uint32_t k, AmVal p, int *e), (c, k, p, e))
W_RT(AmVal, freeze, (AmExecCtx *c, AmVal v, int *e), (c, v, e))
