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
_Static_assert(sizeof(AmAotVTable) == 48 && AT(AmAotVTable, abi_version, 0, 4) && AT(AmAotVTable, cap_mask, 4, 4) &&
               AT(AmAotVTable, schema_desc, 16, 4) && AT(AmAotVTable, schema_desc_len, 20, 4) &&
               AT(AmAotVTable, fn_render_row, 40, 4) && AM_AOT_RODATA_BYTES == 65536, "AOT metadata leaf view");
_Static_assert(sizeof(void *) == 4 && sizeof(AmExecCtx) == 80 && AT(AmExecCtx, arena, 4, 4) &&
               AT(AmExecCtx, spaces, 8, 32) && AT(AmExecCtx, nspaces, 40, 4) && AT(AmExecCtx, depth, 44, 4) &&
               AT(AmExecCtx, fuel, 48, 8) && AT(AmExecCtx, work, 56, 8) && AT(AmExecCtx, cap_mask, 64, 4) &&
               AT(AmExecCtx, trap, 68, 4), "AmExecCtx wasm32 ABI");
_Static_assert(sizeof(AmArena) == 16 && AT(AmArena, base, 0, 4) && AT(AmArena, cap, 4, 4) &&
               AT(AmArena, used, 8, 4) && AT(AmArena, arena_id, 12, 1), "AmArena wasm32 ABI");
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
    int32_t rc = admit(WASM_LOAD, 0, 0);
    if (rc != AM_OK) return rc;
    uint64_t off = am_aot_app_meta(0U), len = am_aot_app_meta(1U), cap = am_aot_app_meta(3U), rrow = am_aot_app_meta(4U);
    rc = (int32_t)am_wasm_s_aot((void *)&g_aot_vt, offset(g_aot_rodata), (int64_t)off, (int64_t)len, (int64_t)cap, (int64_t)rrow);
    if (rc != AM_OK) return finish(rc);
    return finish(am_app_register_aot(app, &g_aot_vt));
}

/* App modules pass the effect kind as i32; the core takes i64. */
AM_WASM_EXPORT(am_rt_mk_effect) AmVal w_mk_effect(AmExecCtx *c, uint32_t k, AmVal p, int *e) { return am_rt_mk_effect(c, k, p, e); }
