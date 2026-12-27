/*
 * tests/touch/touch_test_abi.c -- C side of the Pure-Alien touch test suites.
 * The suites read and write engine structs and call exported functions
 * directly, by the offsets and signatures in c11/touch_abi.aln. What is here
 * needs a C compiler: static inline helpers, structs passed by value, thread
 * entry points, addresses of C data, build flags and libc macros. The static
 * assertions hold every offset, size, constant and signature of that table
 * against the headers, with the compiler and flags that build this file.
 * c11/touch_abi_check.aln compares their text with the table.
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

typedef uint8_t u8; typedef uint16_t u16; typedef uint32_t u32; typedef uint64_t u64;
typedef int16_t i16; typedef int32_t i32; typedef int64_t i64;
/* S: size of a type. M: offset and type of a member. FN: signature. C: constant. */
#define S(t, n) _Static_assert(sizeof(t) == (n), "sizeof " #t);
#define M(t, m, o, ...) _Static_assert(offsetof(t, m) == (o) && _Generic(((t *)0)->m, __VA_ARGS__: 1, default: 0), #t "." #m);
#define FN(f, r, ...) _Static_assert(_Generic(&f, r (*)(__VA_ARGS__): 1, default: 0), #f);
#define C(e, v) _Static_assert((e) == (v), #e);

#ifndef AM_TEST_ONLY_ANIM
#include "am_aot_rt.h"
#include "am_arena.h"
S(AmArena, 32) M(AmArena, base, 0, u8 *) M(AmArena, cap, 8, size_t) M(AmArena, used, 16, size_t) M(AmArena, arena_id, 24, u8)

/* What this build leaves out: 1 for the dev-only parts, 2 for the VM. */
int32_t am_t_build(void) {
    int32_t left_out = 0;
#ifdef ALIEN_TOUCH_RELEASE
    left_out |= 1;
#endif
#if defined(ALIEN_TOUCH_AOT_ONLY) || defined(AM_WASM_AOT_ONLY)
    left_out |= 2;
#endif
    return left_out;
}
int32_t am_t_ct_memeq(const uint8_t *a, const uint8_t *b, uint64_t n) { return am_ct_memeq(a, b, (size_t)n) ? 1 : 0; }
int32_t am_t_utf8_valid(const uint8_t *p, uint64_t n) { return am_utf8_valid(p, (size_t)n) ? 1 : 0; }
uint32_t am_t_utf8_cps(const uint8_t *p, uint64_t n) { return am_utf8_codepoints(p, (size_t)n); }
void am_t_sha256(const uint8_t *d, uint64_t n, uint8_t out[32]) { am_sha256(d, (size_t)n, out); }
void am_t_hmac_sha256(const uint8_t *k, uint64_t kn, const uint8_t *d, uint64_t dn, uint8_t out[32]) { am_hmac_sha256(k, (size_t)kn, d, (size_t)dn, out); }
uint32_t am_t_lazy_max_rows(int32_t sc, int32_t ih) { return am_lazy_max_rows(sc, ih); }
int64_t am_t_lazy_phys_surface(int32_t sc) { return am_lazy_phys_surface_q4(sc); }
int32_t am_t_lazy_covered(int64_t sy, int64_t vh, int64_t ih, int64_t wb, int64_t sp, int64_t lb, int64_t ch) {
    return am_lazy_is_viewport_covered(sy, vh, ih, wb, sp, lb, ch) ? 1 : 0;
}

/* am_t_fn returns the C function of that name: a static inline helper, or an
 * entry point that some builds leave out. NULL where this build has none. */
typedef void (*AmTFn)(void);
#define AM_T_FN(f, ...) FN(f, __VA_ARGS__) if (strcmp(name, #f) == 0) return (AmTFn)f;
#endif

#if !defined(AM_TEST_ONLY_ANIM) && !defined(AM_TEST_ONLY_PHASE0)
#include <errno.h>
#include <fcntl.h>
#include <sys/stat.h>
#include <unistd.h>
#include "am_runtime.h"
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
S(AmApp, 197936) S(AmExecCtx, 120) S(AmSlabConfig, 68) S(AmVNodeObj, 152) S(AmLayoutStyle, 60) S(AmBindEntry, 8)
M(AmApp, magic, 0, u32) M(AmApp, host_policy_mask, 4, u32) M(AmApp, busy, 16, u32) M(AmApp, owns_slab, 20, bool)
M(AmApp, gc_runs, 40, u32) M(AmApp, gc_compactions, 44, u32) M(AmApp, cfg.tree_snapshot_bytes, 72, u32)
M(AmApp, cfg.patch_buf_bytes, 64, u32) M(AmApp, cfg.mcache_max_entries, 84, u32) M(AmApp, cfg.bc_max_strs, 104, u32)
M(AmApp, cfg.code_str_arena_bytes, 108, u32) M(AmApp, slab_bytes, 120, size_t) M(AmApp, frame, 128, AmArena)
M(AmApp, frame.cap, 136, size_t) M(AmApp, frame.used, 144, size_t) M(AmApp, nursery[0], 160, AmArena)
M(AmApp, nursery[0].base, 160, u8 *) M(AmApp, nursery[0].used, 176, size_t) M(AmApp, nursery[1], 192, AmArena)
M(AmApp, nursery[1].base, 192, u8 *) M(AmApp, nursery[1].used, 208, size_t) M(AmApp, old_gen[0], 224, AmArena)
M(AmApp, old_gen[0].base, 224, u8 *) M(AmApp, old_gen[0].used, 240, size_t) M(AmApp, old_gen[1], 256, AmArena)
M(AmApp, old_gen[1].base, 256, u8 *) M(AmApp, old_gen[1].used, 272, size_t) M(AmApp, patch_buf, 320, u8 *)
M(AmApp, tree_buf[0], 336, u8 *) M(AmApp, tree_buf[1], 344, u8 *) M(AmApp, mcache_count, 436, u32)
M(AmApp, mcache_env_gen, 440, u32) M(AmApp, staged_scroll[0].list_id, 119264, u32)
M(AmApp, staged_scroll[0].scroll_y, 119272, i64) M(AmApp, staged_scroll[0].velocity, 119280, i32)
M(AmApp, staged_scroll[0].sample_seq, 119284, u32) M(AmApp, staged_scroll[0].origin_gen, 119288, u32)
M(AmApp, code[0], 192992, AmCodeSlot) M(AmApp, code[0].loaded, 192992, bool) M(AmApp, code[0].is_aot, 192993, bool)
M(AmApp, code[0].schema_hash, 193016, u64) M(AmApp, code[0].strs, 193128, u64 *) M(AmApp, code[0].str_arena, 193136, AmArena)
M(AmApp, code[0].str_arena.used, 193152, size_t) M(AmApp, code[1], 193168, AmCodeSlot) M(AmApp, code[1].loaded, 193168, bool)
M(AmApp, code[1].is_aot, 193169, bool) M(AmApp, code[1].schema_hash, 193192, u64) M(AmApp, code[1].strs, 193304, u64 *)
M(AmApp, code[1].str_arena, 193312, AmArena) M(AmApp, code[1].str_arena.used, 193328, size_t)
M(AmApp, code_active, 193344, u32) M(AmApp, state_active, 193348, u32) M(AmApp, old_active, 193352, u32)
M(AmApp, tree_active, 193356, u32) M(AmApp, has_tree, 193360, bool) M(AmApp, force_full_reset, 193361, bool)
M(AmApp, unacked_effects, 193362, bool) M(AmApp, committed_view_epoch, 193364, u32) M(AmApp, next_view_epoch, 193368, u32)
M(AmApp, committed_code_epoch, 193372, u32) M(AmApp, committed_frame_seq, 193376, u32)
M(AmApp, committed_measure_env_gen, 193380, u32) M(AmApp, committed_vp.w, 193384, i32) M(AmApp, committed_vp.h, 193388, i32)
M(AmApp, committed_vp.safe_top, 193392, i32) M(AmApp, committed_vp.safe_bot, 193396, i32)
M(AmApp, committed_vp.scale, 193400, i32) M(AmApp, committed_vp.safe_left, 193404, i32)
M(AmApp, committed_vp.safe_right, 193408, i32) M(AmApp, committed_vp.keyboard_bot, 193412, i32)
M(AmApp, committed_state, 193416, u64) M(AmApp, next_effect_id, 193424, u32) M(AmApp, pending_async_count, 193428, u32)
M(AmApp, pending_async[0].kind, 193432, u8) M(AmApp, pending_async[0].id, 193436, u32)
M(AmApp, turn_state, 195512, AmTurnState) M(AmApp, turn.token, 195528, u64) M(AmApp, turn.is_full_reset, 195536, bool)
M(AmApp, turn.state_changed, 195538, bool) M(AmApp, turn.compacted, 195539, bool) M(AmApp, turn.tree_changed, 195540, bool)
M(AmApp, turn.measure_env_gen, 195560, u32) M(AmApp, turn.vp.w, 195564, i32) M(AmApp, turn.vp.h, 195568, i32)
M(AmApp, turn.vp.scale, 195580, i32) M(AmApp, turn.view_root, 195608, u64) M(AmApp, turn.frame_mark, 195616, size_t)
M(AmApp, turn.fuel_mark, 195624, i64) M(AmApp, turn.work_mark, 195632, i64) M(AmApp, turn.staged_scroll_count, 197716, u32)
M(AmApp, turn.staged_edit_count, 197724, u32) M(AmApp, turn.effect_count, 197728, u32)
M(AmApp, turn.fast_scroll_state, 197755, u8) M(AmApp, ctx, 197784, AmExecCtx) M(AmApp, ctx.arena, 197792, AmArena *)
M(AmApp, ctx.fuel, 197872, i64) M(AmApp, ctx.work, 197880, i64) M(AmApp, ctx.trap, 197892, i32)
M(AmApp, stats.last_patch_ops, 197920, u32) M(AmExecCtx, app, 0, AmApp *) M(AmExecCtx, arena, 8, AmArena *)
M(AmExecCtx, spaces[0], 16, const AmArena *) M(AmExecCtx, nspaces, 80, u32) M(AmExecCtx, depth, 84, u32)
M(AmExecCtx, fuel, 88, i64) M(AmExecCtx, work, 96, i64) M(AmExecCtx, trap, 108, i32) M(AmExecCtx, code_slot, 112, void *)
M(AmSlabConfig, code_str_arena_bytes, 60, u32) M(AmVNodeObj, lazy_max_overscan, 42, u16)
M(AmVNodeObj, scroll_target_y_q4, 48, i64) M(AmVNodeObj, style, 64, AmLayoutStyle) M(AmVNodeObj, props, 128, AmPropEntry *)
M(AmApp, turn, 195520, AmTurn) M(AmVNodeObj, kind, 8, u8) M(AmVNodeObj, prop_count, 9, u8)
M(AmVNodeObj, bind_count, 10, u8) M(AmVNodeObj, flags, 11, u8) M(AmVNodeObj, child_count, 12, u32)
M(AmVNodeObj, key, 16, i64) M(AmVNodeObj, field_id, 24, u32) M(AmVNodeObj, list_id, 28, u32)
M(AmVNodeObj, lazy_total_items, 32, u32) M(AmVNodeObj, lazy_item_h_q4, 36, i32) M(AmVNodeObj, lazy_base_overscan, 40, u16)
M(AmVNodeObj, scroll_jump_seq, 56, u32) M(AmVNodeObj, binds, 136, AmBindEntry *) M(AmVNodeObj, children, 144, u64 *)
M(AmLayoutStyle, w_q4, 0, i32) M(AmLayoutStyle, h_q4, 4, i32) M(AmLayoutStyle, min_w_q4, 8, i32)
M(AmLayoutStyle, max_w_q4, 12, i32) M(AmLayoutStyle, min_h_q4, 16, i32) M(AmLayoutStyle, max_h_q4, 20, i32)
M(AmLayoutStyle, pad_top_q4, 24, i32) M(AmLayoutStyle, pad_right_q4, 28, i32) M(AmLayoutStyle, pad_bot_q4, 32, i32)
M(AmLayoutStyle, pad_left_q4, 36, i32) M(AmLayoutStyle, gap_q4, 40, i32) M(AmLayoutStyle, flex_grow, 44, i32)
M(AmLayoutStyle, flex_shrink, 48, i32) M(AmLayoutStyle, flex_basis_q4, 52, i32) M(AmLayoutStyle, align_items, 56, u8)
M(AmLayoutStyle, justify, 57, u8) M(AmLayoutStyle, align_self, 58, u8) M(AmLayoutStyle, layout_flags, 59, u8)
M(AmBindEntry, ev_kind, 0, u8) M(AmBindEntry, handler_id, 4, u32) S(AmTurn, 2264) S(AmCodeSlot, 176)
S(AmPropEntry, 16) S(AmTNode, 144) S(AmTreeHdr, 64) S(AmTPresent, 16) S(AmPatchEnvelope, 72)
S(AmMeasureEnvelope, 32) S(AmAotVTable, 72) S(AmStructObj, 16) S(AmPairObj, 24)
M(AmTurn, want_full_reset, 17, bool) M(AmTurn, staged_code_epoch, 32, u32) M(AmTurn, staged_code_slot, 36, u32)
M(AmTurn, staged_next_effect_id, 128, u32) M(AmTurn, pending_async_count, 132, u32) M(AmTurn, is_reload, 2233, bool)
M(AmCodeSlot, loaded, 0, bool) M(AmCodeSlot, is_aot, 1, bool) M(AmCodeSlot, aot, 8, const AmAotVTable *)
M(AmCodeSlot, desc, 32, const u8 *) M(AmCodeSlot, desc_len, 40, u32) M(AmCodeSlot, hdr.entry_migrate, 104, u16)
M(AmPropEntry, prop_id, 0, u16) M(AmPropEntry, is_str, 2, u8) M(AmPropEntry, i32_val, 4, i32) M(AmPropEntry, str_val, 8, u64)
M(AmTNode, node_id, 8, u32) M(AmTNode, first_child, 16, u32) M(AmTNode, child_count, 20, u32) M(AmTNode, flags, 33, u8)
M(AmTNode, jump_seq, 96, u32) M(AmTNode, eff_scroll, 104, i64) M(AmTNode, max_scroll, 112, i64)
M(AmTreeHdr, node_count, 4, u32) M(AmTreeHdr, main_root, 12, u32) M(AmTreeHdr, present_count, 16, u32)
M(AmTreeHdr, present_off, 20, u32) M(AmTPresent, root, 4, u32) M(AmPatchEnvelope, pending_token, 0, u64)
M(AmMeasureEnvelope, pending_token, 0, u64) M(AmMeasureEnvelope, ammq_bytes, 16, const u8 *) M(AmMeasureEnvelope, ammq_len, 24, u32)
M(AmAotVTable, fn_init, 32, i32 (*)(AmExecCtx *, u64 *)) M(AmAotVTable, fn_update, 40, i32 (*)(AmExecCtx *, u64, u64, u64 *))
M(AmAotVTable, fn_migrate, 64, i32 (*)(AmExecCtx *, u64, u64, u64 *)) M(AmStructObj, hdr.kind_tag, 0, u8)
M(AmStructObj, hdr.arena_id, 1, u8) M(AmStructObj, hdr.payload_len, 4, u32) M(AmStructObj, type_tag, 8, u32)
M(AmStructObj, field_count, 12, u32) M(AmPairObj, car, 8, u64)
C(AM_STATUS_MEASURE_PENDING, 1) C(AM_STATUS_PATCH_PENDING, 2) C(AM_ERR_OVERFLOW, -2) C(AM_ERR_SHIFT, -4)
C(AM_ERR_FUEL, -5) C(AM_ERR_STACK, -6) C(AM_ERR_OOM, -7) C(AM_ERR_SCHEMA_MISMATCH, -10)
C(AM_ERR_NO_ROW_RENDERER, -12) C(AM_ERR_EPOCH_EXHAUSTED, -18) C(AM_PROFILE_UI_V1, 2) C(AM_BC_MAX_BYTES, 4194304)
C(AM_BC_ENTRY_ABSENT, 65535) C(AM_TK_RELOAD, 1) C(AM_NIL, 1) C(AM_TAG_STRUCT, 4) C(AM_TAG_VNODE, 5)
C(AM_TAG_PAIR, 6) C(AM_VN_FLAG_HAS_JUMP, 1) C(AM_VIEW_SCROLL_VIEW, 8) C(AM_VIEW_LAZY_LIST, 9) C(AM_TN_ROW, 8)
C(AM_AMEF_HDR_SIZE, 16) C(AM_EFFECT_BUF_BYTES, 262144) C(AM_TREE_SNAPSHOT_BYTES, 6291456) C(AM_PATCH_BUF_BYTES, 4194304)
C(AM_STR_MAX_BYTES, 65535) C(AM_MAX_FUEL_INSTR, 500000) C(AM_MAX_WORK_UNITS, 1000000) C(AM_AMST_MAX_DEPTH, 64)
C(AM_AMST_MAX_NODES, 100000) C(AM_AMST_MAX_BYTES, 4194304) C(AM_PENDING_ASYNC_MAX, 256) C(AM_EVENT_TYPE_ID, 32000)
C(AM_EVENT_FIELD_COUNT, 8) C(AM_EFFECT_TYPE_ID, 32256) C(AM_USER_TYPE_ID_MAX, 28672) C(AM_AMST_TYPE_ID, 32512)
C(AM_BC_MAX_CONSTS, 65536) C(AM_BC_MAX_STRS, 65536) C(AM_BC_MAX_STR_POOL, 2097152) C(AM_BC_MAX_FNS, 4096)
C(AM_BC_MAX_CODE_WORDS, 524288) C(AM_BC_MAX_LOCALS, 64) C(AM_BC_MAX_ARITY, 16) C(AM_ROLLOVER_LIMIT, 4294967040)
C(AM_MAX_PATCH_OPS, 65536)
FN(am_engine_view, i32, AmApp *, AmCodeSlot *, u64, u64 *) FN(am_engine_render_row, i32, AmApp *, AmCodeSlot *, u64, u32, u32, u64 *)
FN(am_engine_migrate, i32, AmApp *, AmCodeSlot *, u64, u64, u64 *) FN(am_engine_has_render_row, bool, const AmCodeSlot *)
S(AmTurnState, 4) S(AmViewKind, 4)
C(AM_ERR_INVALID, -1) C(AM_ERR_BUSY, -21) C(AM_EV_KIND_MAX_UI, 18) C(AM_PROP_FOCUSED, 32) C(sizeof(void *), 8)
FN(am_amev_write_header, i32, u8 *, size_t, u16, u32, u32, u32) FN(am_amef_add, i32, AmEfWriter *, u32, u8, const u8 *, u32)
FN(am_ammq_write_header, i32, u8 *, u16, u64, u32, u32) FN(am_ammr_write_header, i32, u8 *, size_t, u16, u64, u32, u32)
FN(am_pw_finish, void, AmPw *, u16, u32, u32) FN(am_pw_create, void, AmPw *, u32, u8)
FN(am_pw_present_begin, void, AmPw *, u8, u32) FN(am_pw_present_entry, void, AmPw *, u32, u32, u8, const u8 *, u16)
FN(am_pw_set_i32, void, AmPw *, u32, u16, i32) FN(am_pw_set_str, void, AmPw *, u32, u16, const u8 *, u16)
FN(am_pw_unset, void, AmPw *, u32, u16) FN(am_pw_bind, void, AmPw *, u32, u8, u32)
FN(am_app_create_with_config, AmApp *, u32, const AmSlabConfig *) FN(am_rt_const_str, u64, AmExecCtx *, u32, const u8 *, u32, i32 *)
#ifndef ALIEN_TOUCH_RELEASE
S(AmReloadAuth, 64) M(AmReloadAuth, last_reload_seq, 48, u64) FN(am_bc_apply_delta, i32, const u8 *, size_t, const u8 *, size_t, u8 *, size_t, size_t *)
#endif
#ifdef AM_TEST_WITH_IOS
S(AmMockUIKit, 1911104) S(AmMockView, 3696) S(AmIosPresentation, 32) S(AmNativeServiceArgs, 10016) S(AMUIKitOps, 136)
M(AmMockUIKit, views[0], 0, AmMockView) M(AmMockUIKit, next_slot, 1902596, u32) M(AmMockUIKit, live_count, 1902600, u32)
M(AmMockUIKit, root_id, 1902604, u32) M(AmMockUIKit, mutation_calls, 1902608, u32) M(AmMockUIKit, reset_calls, 1902612, u32)
M(AmMockUIKit, measure_calls, 1902616, u32) M(AmMockUIKit, presentation[0].screen_id, 1902632, u32)
M(AmMockUIKit, presentation[0].root_node_id, 1902636, u32) M(AmMockUIKit, presentation[0].pres_kind, 1902640, u8)
M(AmMockUIKit, presentation[0].title_len, 1902656, u16) M(AmMockUIKit, presentation_depth, 1911080, u8)
M(AmMockUIKit, fail_on_mutation_n, 1911084, u32) M(AmMockUIKit, destroy_host_on_next_set_frame, 1911088, bool)
M(AmMockUIKit, host_for_reentrant_destroy, 1911096, AmIosHost *) M(AmMockView, alive, 0, bool) M(AmMockView, node_id, 4, u32)
M(AmMockView, kind, 8, AmViewKind) M(AmMockView, parent_id, 12, u32) M(AmMockView, children[0], 16, u32)
M(AmMockView, child_count, 1040, u32) M(AmMockView, x_q4, 1044, i32) M(AmMockView, y_q4, 1048, i32)
M(AmMockView, w_q4, 1052, i32) M(AmMockView, h_q4, 1056, i32) M(AmMockView, props[0], 1060, i32)
M(AmMockView, enabled, 1204, i32) M(AmMockView, text[0], 1208, u8) M(AmMockView, placeholder[0], 2232, u8)
M(AmMockView, text_len, 3256, u16) M(AmMockView, placeholder_len, 3258, u16) M(AmMockView, native_kind[0], 3260, u8)
M(AmMockView, native_kind_len, 3326, u16) M(AmMockView, native_config[0], 3328, u8)
M(AmMockView, native_config_len, 3456, u16) M(AmMockView, handlers[0], 3460, u32) M(AmMockView, handler_epoch[0], 3536, u32)
M(AmMockView, tap_handler_id, 3612, u32) M(AmMockView, tap_view_epoch, 3616, u32) M(AmMockView, list_id, 3620, u32)
M(AmMockView, total, 3624, u32) M(AmMockView, first, 3628, u32) M(AmMockView, end, 3632, u32)
M(AmMockView, scroll_gen, 3636, u32) M(AmMockView, jump_seq, 3640, u32) M(AmMockView, bind_incarnation, 3648, u64)
M(AmMockView, logical_base_y_q4, 3672, i64) M(AmMockView, scroll_y_q4, 3688, i64) M(AmNativeServiceArgs, has_title, 0, bool)
M(AmNativeServiceArgs, has_text, 1, bool) M(AmNativeServiceArgs, has_url, 2, bool) M(AmNativeServiceArgs, text[0], 136, u8)
M(AmNativeServiceArgs, text_len, 7944, size_t) M(AMUIKitOps, reset_all, 0, i32 (*)(void *))
M(AMUIKitOps, create_view, 8, i32 (*)(void *, u32, AmViewKind))
M(AMUIKitOps, set_frame, 56, i32 (*)(void *, u32, i32, i32, i32, i32))
M(AMUIKitOps, set_prop_str, 72, i32 (*)(void *, u32, u16, const u8 *, u16))
M(AMUIKitOps, unset_prop, 80, i32 (*)(void *, u32, u16))
M(AMUIKitOps, measure_text, 96, i32 (*)(void *, u16, u16, i32, i32, u16, const u8 *, u16, i32 *, i32 *))
C(AM_IOS_MAX_PRESENT_DEPTH, 8) C(AM_MOCK_MAX_VIEWS, 512) C(AM_MOCK_MAX_CHILDREN, 256)
FN(am_ios_host_create, AmIosHost *, u32, const AMUIKitOps *, void *)
FN(am_ios_host_create_with_config_profile, AmIosHost *, u32, u32, const AMUIKitOps *, void *, const AmSlabConfig *)
FN(am_ios_host_send_text_change, i32, AmIosHost *, u32, u32, u32, u32, const u8 *, u16, u32)
FN(am_ios_host_send_text_submit, i32, AmIosHost *, u32, u32, u32, u32, const u8 *, u16, u32)
FN(am_ios_host_send_pan, i32, AmIosHost *, u32, u32, u32, i32, i32, i16, i16, u32, u32)
FN(am_ios_host_send_native_event, i32, AmIosHost *, u32, u32, u32, i32, u32, i32, const u8 *, u16, u32)
FN(am_ios_host_send_effect_result, i32, AmIosHost *, u32, i32, u32, const u8 *, u16, u32)
FN(am_ios_host_send_deep_link, i32, AmIosHost *, const u8 *, u16, u32)
FN(am_ios_host_enqueue_deep_link, i32, AmIosHost *, const u8 *, u16)
#ifndef ALIEN_TOUCH_RELEASE
_Static_assert(sizeof(AmTapeReplayReport) == 24 && offsetof(AmTapeReplayReport, failed_turn_idx) == 4 && offsetof(AmTapeReplayReport, reload) == 8, "AmTapeReplayReport ABI");
#endif
#endif

int32_t am_t_errno(void) { return errno; }
/* Opens a regular file without blocking and stores its size, or returns -1. */
int32_t am_t_open_file(const char *path, int64_t *size) {
    int fd = open(path, O_RDONLY | O_NONBLOCK | O_CLOEXEC);
    struct stat st;
    if (fd >= 0 && (fstat(fd, &st) != 0 || !S_ISREG(st.st_mode))) { close(fd); fd = -1; }
    if (fd >= 0) *size = (int64_t)st.st_size;
    return fd;
}
int64_t *am_t_slots(void) { static int64_t slots[32]; return slots; }

const AmSlabConfig *am_t_slab_preset(int32_t id) {
    if (id == 0) return &AM_SLAB_WIDGET;
    if (id == 1) return &AM_SLAB_COMPACT;
    if (id == 2) return &AM_SLAB_FEED;
    return &AM_SLAB_MAX;
}

void am_t_arena_init(AmArena *ar, uint8_t *base, uint64_t cap, uint32_t id) { am_arena_init(ar, base, (size_t)cap, (uint8_t)id); }
void am_t_arena_reset(AmArena *ar) { am_arena_reset(ar); }
int32_t am_t_arena_contains(const AmArena *ar, const void *p, uint64_t n) { return am_arena_contains(ar, p, (size_t)n) ? 1 : 0; }
int32_t am_t_ptr_valid(const AmArena *s, const void *p, uint32_t tag) { return am_ptr_valid(s, p, (uint8_t)tag) ? 1 : 0; }
int64_t am_t_lazy_logical_base(int64_t sy, int64_t lb, int64_t ch, int32_t sc) { return am_lazy_logical_base_q4(sy, lb, ch, sc); }
void *am_t_val_obj(const AmExecCtx *c, AmVal v, int32_t tag) { return am_val_obj(c, v, (AmValTag)tag); }
int32_t am_t_val_get_i64(AmVal v, int64_t *out) { return am_val_get_i64(v, out) ? 1 : 0; }
int32_t am_t_val_get_str(const AmExecCtx *c, AmVal v, const uint8_t **b, uint32_t *n) { return am_val_get_str(c, v, b, n) ? 1 : 0; }
int32_t am_t_val_get_vec(const AmExecCtx *c, AmVal v, AmVal **e, uint32_t *n) { return am_val_get_vec(c, v, e, n) ? 1 : 0; }

AmTFn am_t_fn(const char *name) {
#ifndef ALIEN_TOUCH_RELEASE
    AM_T_FN(am_reload_auth_init, void, AmReloadAuth *, const u8 *)
    AM_T_FN(am_reload_challenge, void, AmReloadAuth *, const u8 *)
    AM_T_FN(am_reload_verify_request, i32, AmReloadAuth *, const u8 *, size_t, const u8 **, u32 *, u64 *, u8 *)
    AM_T_FN(am_reload_check_prebody, i32, const u8 *, size_t, u32 *)
    AM_T_FN(am_reload_host_mac, void, const u8 *, const u8 *, const u8 *, u64, i32, u8 *)
    AM_T_FN(am_app_hot_reload_authenticated, i32, AmApp *, AmReloadAuth *, const u8 *, size_t, const u8 *, size_t, AmPatchEnvelope *, AmMeasureEnvelope *, u8 *)
#endif
#ifdef AM_TEST_WITH_IOS
#ifndef ALIEN_TOUCH_AOT_ONLY
    AM_T_FN(am_ios_host_load_bytecode, i32, AmIosHost *, const u8 *, size_t)
#endif
#if !defined(ALIEN_TOUCH_RELEASE) && !defined(ALIEN_TOUCH_AOT_ONLY)
    AM_T_FN(am_ios_host_hot_reload, i32, AmIosHost *, const u8 *, size_t, const u8 *, size_t)
    AM_T_FN(am_ios_host_hot_reload_diff, i32, AmIosHost *, const u8 *, size_t, const u8 *, size_t)
    AM_T_FN(am_ios_host_hot_reload_authenticated, i32, AmIosHost *, AmReloadAuth *, const u8 *, size_t, const u8 *, size_t, u8 *)
    AM_T_FN(am_ios_host_tape_start, i32, AmIosHost *)
    AM_T_FN(am_ios_host_tape_stop, i32, AmIosHost *)
    AM_T_FN(am_ios_host_tape_count, u32, const AmIosHost *)
    AM_T_FN(am_ios_host_tape_recording, bool, const AmIosHost *)
    AM_T_FN(am_ios_host_tape_replay_reload, i32, AmIosHost *, const u8 *, size_t, u32, AmTapeReplayReport *)
#endif
#endif
    (void)name;
    return NULL;
}

/* AM_TEST_VTABLES lists the generated AOT modules of a suite as V(module) ... */
#ifdef AM_TEST_VTABLES
#define V(m) extern const AmAotVTable m##_vtable;
AM_TEST_VTABLES
#undef V
#define V(m) &m##_vtable,
const AmAotVTable *am_t_vtable(int32_t idx) {
    static const AmAotVTable *const k_v[] = { AM_TEST_VTABLES };
    return (idx >= 0 && idx < (int32_t)(sizeof(k_v) / sizeof(k_v[0]))) ? k_v[idx] : NULL;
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

#ifdef AM_ORACLE_MODE_AOT
extern const AmAotVTable app_vtable;
#endif
/* The native-codegen oracle runs the AOT module when a build links one and
 * bytecode otherwise, so NULL here is what selects bytecode mode. */
const AmAotVTable *am_t_oracle_vtable(void) {
#ifdef AM_ORACLE_MODE_AOT
    return &app_vtable;
#else
    return NULL;
#endif
}

#ifdef AM_TEST_WITH_IOS
uint64_t am_t_mock_sizeof(void) { return (uint64_t)sizeof(AmMockUIKit); }
uint32_t am_t_mock_get(const AmMockUIKit *m, int32_t id) {
    switch (id) {
        case 0: return m->mutation_calls;
        case 1: return m->reset_calls;
        case 2: return m->next_slot;
        case 3: return m->root_id;
        default: return 0;
    }
}
void am_t_mock_ops(AMUIKitOps *out) { *out = am_mock_uikit_ops(); }
AmIosHost *am_t_ios_host_create(uint32_t mask, AmMockUIKit *m) {
    AMUIKitOps ops = am_mock_uikit_ops(); return am_ios_host_create(mask, &ops, m);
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
int32_t am_t_https_url_valid(const uint8_t *s, uint64_t n) { return am_https_url_valid(s, (size_t)n) ? 1 : 0; }
int32_t am_t_validate_native_svc_json(const char *svc, const uint8_t *json, uint64_t n, AmNativeServiceArgs *out) {
    return am_validate_native_service_json(svc, json, (size_t)n, out);
}
#endif
#endif /* !AM_TEST_ONLY_ANIM && !AM_TEST_ONLY_PHASE0 */

#ifdef AM_TEST_ONLY_PHASE0
/* The frozen protocol constants. */
C(AM_PROP_FOCUSED, 32) C(AM_OK, 0) C(AM_ERR_RELOAD_SEQ, -29) C(AM_I_MOB_MIN, -288230376151711744)
C(AM_I_MOB_MAX, 288230376151711743) C(AM_MAGIC_AMBP, 1346522433) C(AM_MAGIC_AMEV, 1447382337) C(AM_MAGIC_AMEF, 1178946881)
C(AM_MAGIC_AMMQ, 1364020545) C(AM_MAGIC_AMMR, 1380797761) C(AM_MAGIC_AMST, 1414745409) C(AM_MAGIC_AMBC, 1128418625)
C(AM_AMBP_HDR_SIZE, 20) C(AM_AMEV_REC_HDR_SIZE, 44) C(AM_AMMQ_HDR_SIZE, 24) C(AM_AMBC_HDR_SIZE, 48)
C(AM_BP_SCROLL_RESTORE, 15) C(AM_PROP_SCROLL_CONTENT_H, 17) C(AM_PROP_TEST_ID, 105) C(AM_OP_COUNT, 36)
C(AM_MAX_PRESENT_DEPTH, 8) C(AM_PROFILE_LEGACY_V1, 0) C(AM_PROFILE_WAVE3_V1, 1) C(AM_PROFILE_UI_V1, 2)
C(AM_ERR_CANCELLED, -30) C(AM_ERR_UNAVAILABLE, -31) C(AM_VIEW_NATIVE, 12) C(AM_VIEW_KIND_COUNT, 12)
C(AM_VIEW_KIND_COUNT_UI, 13) C(AM_SHEET_TOP_MARGIN_Q4, 864) C(AM_PROP_SCALE_Q8, 23) C(AM_PROP_SHEET_DETENT, 29)
C(AM_PROP_NATIVE_KIND, 108) C(AM_PROP_NATIVE_CONFIG, 109) C(AM_EV_PINCH, 15) C(AM_EV_PAN, 16) C(AM_EV_DOUBLE_TAP, 17)
C(AM_EV_NATIVE_EVENT, 18) C(AM_EFF_NATIVE, 6) C(AM_CAP_NATIVE, 32) C(AM_PROP_INPUT_TYPE, 30) C(AM_PROP_RETURN_KEY, 31)
C(AM_EV_LIFECYCLE, 19)

AmTFn am_t_fn(const char *name) {
    AM_T_FN(am_i_mob_in_range, bool, i64)
    AM_T_FN(am_mob_add, bool, i64, i64, i64 *)
    AM_T_FN(am_mob_sub, bool, i64, i64, i64 *)
    AM_T_FN(am_mob_mul, bool, i64, i64, i64 *)
    AM_T_FN(am_mob_div_trunc, i32, i64, i64, i64 *)
    AM_T_FN(am_mob_mod_trunc, i32, i64, i64, i64 *)
    AM_T_FN(am_mob_shl, i32, i64, i64, i64 *)
    AM_T_FN(am_mob_shr_arith, i32, i64, i64, i64 *)
    AM_T_FN(am_mob_shr_log, i32, i64, i64, i64 *)
    AM_T_FN(am_muldiv_floor_u64, u64, u64, u64, u64)
    AM_T_FN(am_val_from_i59, u64, i64)
    AM_T_FN(am_val_to_i59, i64, u64)
    AM_T_FN(am_val_is_fixnum, bool, u64)
    AM_T_FN(am_val_is_nil, bool, u64)
    AM_T_FN(am_val_is_bool, bool, u64)
    AM_T_FN(am_val_truthy, bool, u64)
    AM_T_FN(am_utf8_truncate_len, size_t, const u8 *, size_t, size_t)
    AM_T_FN(am_lazy_worst_vis_rows, u32, u32, i32, i32)
    AM_T_FN(am_wr_u32, void, u8 *, u32)
    AM_T_FN(am_rd_u32, u32, const u8 *)
    AM_T_FN(am_wr_i64, void, u8 *, i64)
    AM_T_FN(am_rd_i64, i64, const u8 *)
    AM_T_FN(am_bc_enc_call, u32, u8, u8, u8, u16)
    AM_T_FN(am_bc_op, u8, u32)
    AM_T_FN(am_bc_call_dst, u8, u32)
    AM_T_FN(am_bc_call_base, u8, u32)
    AM_T_FN(am_bc_call_fn, u16, u32)
    AM_T_FN(am_arena_alloc_raw, void *, AmArena *, size_t)
    AM_T_FN(am_arena_alloc_obj, AmObjHdr *, AmArena *, u8, u32)
    AM_T_FN(am_arena_alloc_obj_uninit, AmObjHdr *, AmArena *, u8, u32)
    AM_T_FN(am_profile_valid, bool, u32)
    AM_T_FN(am_profile_view_count, u32, u32)
    AM_T_FN(am_profile_view_admitted, bool, u32, u32)
    AM_T_FN(am_profile_prop_i32_admitted, bool, u32, u16)
    AM_T_FN(am_profile_prop_str_admitted, bool, u32, u16)
    AM_T_FN(am_profile_event_admitted, bool, u32, u32)
    AM_T_FN(am_profile_event_bindable, bool, u32, u32, u32)
    AM_T_FN(am_profile_effect_admitted, bool, u32, u32)
    AM_T_FN(am_profile_cap_mask, u32, u32)
    AM_T_FN(am_prop_i32_default, i32, u16)
    AM_T_FN(am_prop_i32_valid, bool, u16, i32)
    return NULL;
}
#endif /* AM_TEST_ONLY_PHASE0 */

#ifdef AM_TEST_WITH_ANIM
_Static_assert(sizeof(AmAnimOut) == 12 && sizeof(AmSpringConfig) == 40 && sizeof(AmDecayConfig) == 56 && sizeof(AmHeroRect) == 24, "AmAnim ABI");
S(AmAnimEngine, 7192) S(AmAnimHandle, 4) M(AmAnimHandle, slot, 0, u16) M(AmAnimHandle, generation, 2, u16)
FN(am_anim_is_active, bool, const AmAnimEngine *, AmAnimHandle) FN(am_anim_cancel, bool, AmAnimEngine *, AmAnimHandle)
FN(am_anim_spring_retarget, bool, AmAnimEngine *, AmAnimHandle, double)
FN(am_anim_get_state, bool, const AmAnimEngine *, AmAnimHandle, double *, double *)
FN(am_anim_hero_get_rect, bool, const AmAnimEngine *, AmAnimHandle, AmHeroRect *)
void am_t_anim_spring_preset(int32_t preset, AmSpringConfig *out) { *out = am_anim_spring_preset((AmSpringPreset)preset); }
void am_t_anim_decay_default(double d, AmDecayConfig *out) { *out = am_anim_decay_default(d); }
void am_t_anim_hero_eval(const AmHeroRect *a, const AmHeroRect *b, double p, AmHeroRect *out) { *out = am_anim_hero_eval(a, b, p); }
AmAnimHandle am_t_anim_spring_start(AmAnimEngine *e, uint32_t nid, uint8_t pk, uint8_t fmt, double pos, double vel, double tgt, const AmSpringConfig *cfg) {
    return am_anim_spring_start(e, nid, pk, fmt, pos, vel, tgt, *cfg);
}
AmAnimHandle am_t_anim_decay_start(AmAnimEngine *e, uint32_t nid, uint8_t pk, uint8_t fmt, double pos, double vel, const AmDecayConfig *cfg) {
    return am_anim_decay_start(e, nid, pk, fmt, pos, vel, *cfg);
}
AmAnimHandle am_t_anim_snap_detent(AmAnimEngine *e, uint32_t nid, uint8_t pk, uint8_t fmt, double pos, double vel, double dec, const double *d, uint32_t dc, const AmSpringConfig *cfg, uint32_t *oidx) {
    return am_anim_snap_detent(e, nid, pk, fmt, pos, vel, dec, d, dc, *cfg, oidx);
}
AmAnimHandle am_t_anim_hero_start(AmAnimEngine *e, uint32_t nid, const AmHeroRect *fr, const AmHeroRect *to, double ip, double iv, double tp, const AmSpringConfig *cfg) {
    return am_anim_hero_start(e, nid, *fr, *to, ip, iv, tp, *cfg);
}
#endif

#ifdef AM_TEST_WITH_POSIX
#include <arpa/inet.h>
#include <errno.h>
#include <fcntl.h>
#include <netinet/tcp.h>
#include <poll.h>
#include <sys/socket.h>
#include <time.h>
#include <unistd.h>

int64_t am_t_posix_ns_now(void) {
    struct timespec t;
    if (clock_gettime(CLOCK_MONOTONIC, &t) != 0) return -1;
    return (int64_t)t.tv_sec * 1000000000LL + (int64_t)t.tv_nsec;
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
#endif
