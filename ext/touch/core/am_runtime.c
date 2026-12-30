/*
 * ext/touch/core/am_runtime.c -- AlienTouch core runtime (TOUCH 3, 4.3): owner-thread and busy admission, engine
 * dispatch (AMBC VM or AOT vtable), AMEV event admission and the dual-epoch transactional FSM
 *
 *     IDLE -> MEASURE_PENDING(token, round, measure_env_gen)
 *          -> PATCH_PENDING(token) -> commit / abort -> IDLE
 *
 * The slab plan, the copying GC and the index tables are leaves of am_runtime_leaf_s.als. This file keeps the calls that
 * a leaf cannot make: the engines, layout, reconcile, the codecs and the host allocator.
 *
 * Freestanding: no libc headers unless AM_HOST_ALLOC (hosted calloc/free default allocator) is enabled.
 */
#if defined(AM_NATIVE_OUTLINE_HELPERS) && !defined(__wasm__)
#define AM_NATIVE_OUTLINE_IMPL
#endif
#include "am_runtime.h"
#include <stdatomic.h>

/* Resize admission in lib/touch/am_core_leaf_s.aln and the turn fields it writes. */
#pragma GCC visibility push(hidden)
int64_t am_core_s_vp_admit(uint8_t *env_base, int64_t env_len, const uint8_t *v_base, int64_t v_len, const uint8_t *r_base, int64_t r_len, int64_t tree);
#define IN const uint8_t *, int64_t
#define IO uint8_t *, int64_t
int64_t am_core_s_batch_route(IN, IN, IN);
int64_t am_core_s_async(IO, int64_t, int64_t, int64_t, int64_t);
int64_t am_core_s_table_cap(int64_t, int64_t);
int64_t am_core_s_measure_replies(IO, IN);
int64_t am_core_s_turn_begin(IO, IO, int64_t);
int64_t am_core_s_turn_guard(IN, IN, int64_t, uint64_t, int64_t);
int64_t am_core_s_turn_commit(IO, IO, IO, IN);
int64_t am_core_s_turn_finish(IO, IO);
int64_t am_core_s_scroll_candidate(IN, IN, int64_t, int64_t, int64_t);
int64_t am_core_s_scroll_window(IN, IN, int64_t, int64_t, int64_t *);
int64_t am_core_s_event_route(IN, IN, int64_t);
int64_t am_rec_s_run(IO, uint32_t *);
int64_t am_rec_s_window(IO, int64_t, int64_t, int64_t, int64_t);
int64_t am_rec_s_header(IO, int64_t, int64_t, int64_t, int64_t, int64_t);
int64_t am_layout_s_run(IO, int64_t *, int64_t *, int64_t, int64_t);
int64_t am_layout_s_insert(IO, int64_t, int64_t, int64_t, int64_t, int64_t);
int64_t am_rt_s_gc(IO, int64_t, int64_t, int64_t, int64_t, int64_t, int64_t *);
int64_t am_rt_s_slab_valid(const uint32_t *, const uint32_t *, int64_t);
int64_t am_rt_s_slab_plan(IO, int64_t, const uint32_t *, int64_t, int64_t);
int64_t am_rt_s_lists(IN, IO);
int64_t am_rt_s_index(IO, IN, int64_t, int64_t, int64_t, IN);
int32_t am_rt_s_native(const void *s, size_t n);
#undef IN
#undef IO
#pragma GCC visibility pop
_Static_assert(AM_SCALE_Q4_MIN == 16 && AM_SCALE_Q4_MAX == 128 && AM_Q4_COORD_MAX == 0x1FFFFFFF && AM_ROLLOVER_LIMIT == 0xFFFFFF00U &&
               AM_OK == 0 && AM_ERR_INVALID == -1 && AM_ERR_MEASURE_ENV == -15, "resize leaf constants");

/* The address of an array element inside AmApp, held in a register. Clang 18 does not fold the array's offset into a
 * Wasm load or store, so it would repeat that constant and an addition for every field. */
#if defined(__wasm__) && defined(__OPTIMIZE_SIZE__)
#define AM_AT(p) __extension__({ __typeof__(p) at_ = (p); __asm__("" : "+r"(at_)); at_; })
#else
#define AM_AT(p) (p)
#endif

/* Layouts used by the core runtime leaves: offset and C type, so also width and sign, of every field they touch.
 * The committed view runs from code_active through turn_state. The turn view stops before ef and the record view
 * before str, so neither covers a pointer. In the ev_recs array each str lies between two records' views, and
 * am_core_s_batch_route reads only the first 56 bytes of a record. */
#define AM_SLAB(app) (uint8_t *)(app), (int64_t)(app)->slab_bytes, (int64_t)(uintptr_t)(app)
#define AM_READ(p) (const uint8_t *)(p), sizeof(*(p))
/* The measurement generation and the viewport right after it, which C copies as one run. */
#define AM_ENV_BYTES (4U + sizeof(AmViewport))
#define AM_TURN_ENV(t) ((uint8_t *)(t) + offsetof(AmTurn, measure_env_gen))
#define AM_APP_ENV(app) ((uint8_t *)(app) + offsetof(AmApp, committed_measure_env_gen))
#define AM_COMMITTED(app) ((uint8_t *)(app) + offsetof(AmApp, code_active)), 2172U
#define AM_TURN_VIEW(t) (uint8_t *)(t), offsetof(AmTurn, ef)
#define AM_EVENT_VIEW(r) (const uint8_t *)(r), offsetof(AmEvRec, str)
#define U32 uint32_t
#define I32 int32_t
#define WORD sizeof(size_t)
#define AT(T, W, f, o) (offsetof(T, f) == (o) && _Generic(((T *)0)->f, W: 1, default: 0))
#define APP(W, f, o) AT(AmApp, W, f, offsetof(AmApp, code_active) + (o))
#define TURN(W, f, o) AT(AmTurn, W, f, o)
_Static_assert(sizeof(AmTurnState) == 4 && sizeof(AmTurnKind) == 4 && sizeof(bool) == 1 && APP(bool, has_tree, 16) &&
               APP(bool, force_full_reset, 17) && APP(bool, unacked_effects, 18) && APP(uint8_t, profile, 19) &&
               APP(bool, has_mismatch, 2144) && APP(U32, code_active, 0) && APP(U32, state_active, 4) &&
               APP(U32, old_active, 8) && APP(U32, tree_active, 12) && APP(U32, committed_view_epoch, 20) &&
               APP(U32, committed_code_epoch, 28) && APP(U32, committed_frame_seq, 32) &&
               APP(U32, committed_measure_env_gen, 36) && APP(AmViewport, committed_vp, 40) && APP(U32, next_effect_id, 80) &&
               APP(U32, pending_async_count, 84) && APP(U32, last_mismatch_epoch, 2136) && APP(U32, last_mismatch_seq, 2140) &&
               APP(U32, effect_len, 2148) && APP(U32, staged_effect_len, 2152) && APP(AmVal, committed_state, 72) &&
               APP(uint64_t, next_token, 2160) && APP(AmTurnState, turn_state, 2168), "committed runtime leaf view");
_Static_assert(offsetof(AmTurn, ef) == (WORD == 8 ? 2240 : 2232) && TURN(AmTurnKind, kind, 0) && TURN(uint64_t, token, 8) &&
               TURN(bool, is_full_reset, 16) && TURN(bool, want_full_reset, 17) && TURN(bool, state_changed, 18) &&
               TURN(bool, compacted, 19) && TURN(bool, tree_changed, 20) && TURN(bool, has_old_tree, 21) &&
               TURN(U32, staged_view_epoch, 24) && TURN(U32, staged_frame_seq, 28) && TURN(U32, staged_code_epoch, 32) &&
               TURN(U32, staged_code_slot, 36) && TURN(U32, measure_env_gen, 40) && TURN(AmVal, staged_state, 80) &&
               TURN(AmVal, view_root, 88) && TURN(U32, staged_next_effect_id, 120 + WORD) &&
               TURN(U32, pending_async_count, 124 + WORD) && TURN(U32, consumed_count, 2176 + WORD) &&
               TURN(U32, staged_scroll_count, 2188 + WORD) && TURN(U32, staged_sv_count, 2192 + WORD) &&
               TURN(U32, staged_edit_count, 2196 + WORD) && TURN(U32, effect_count, 2200 + WORD) &&
               TURN(U32, next_req_id, 2212 + WORD) && TURN(U32, mismatch_epoch, 2216 + WORD) &&
               TURN(U32, mismatch_seq, 2220 + WORD) && TURN(bool, record_mismatch, 2224 + WORD) &&
               TURN(uint8_t, fast_scroll_state, 2227 + WORD), "turn leaf view");
_Static_assert(sizeof(AmViewport) == 32 && TURN(I32, vp.w, 44) && TURN(I32, vp.h, 48) && TURN(I32, vp.safe_top, 52) &&
               TURN(I32, vp.safe_bot, 56) && TURN(I32, vp.scale, 60) && TURN(I32, vp.safe_left, 64) &&
               TURN(I32, vp.safe_right, 68) && TURN(I32, vp.keyboard_bot, 72), "turn environment leaf view");
_Static_assert(sizeof(AmAsyncSlot) == 8 && AT(AmAsyncSlot, uint8_t, kind, 0) && AT(AmAsyncSlot, U32, id, 4) &&
               sizeof(AmEvHdr) == 16 && AT(AmEvHdr, uint16_t, flags, 0) && AT(AmEvHdr, U32, view_epoch, 4) &&
               AT(AmEvHdr, U32, last_applied_frame_seq, 8) && AT(AmEvHdr, U32, event_count, 12) && sizeof(AmEvRec) == 64 &&
               offsetof(AmEvRec, str) == 56 && AT(AmEvRec, uint8_t, kind, 0) && AT(AmEvRec, U32, timestamp_ms, 12) &&
               AT(AmEvRec, U32, arg3_u, 44) && AT(AmEvRec, U32, aux_seq, 52), "event and completion layouts");
_Static_assert(sizeof(AmTreeHdr) == 64 && AT(AmTreeHdr, U32, node_count, 4) && sizeof(AmTNode) == 144 &&
               AT(AmTNode, U32, node_id, 8) && AT(AmTNode, uint8_t, kind, 32) && AT(AmTNode, uint8_t, flags, 33) &&
               AT(AmTNode, U32, list_id, 40) && AT(AmTNode, I32, h, 56) && AT(AmTNode, U32, total_items, 68) &&
               AT(AmTNode, I32, item_h, 72) && AT(AmTNode, U32, scroll_gen, 88) && AT(AmTNode, U32, last_sample_seq, 92) &&
               AT(AmTNode, U32, jump_seq, 96) && AT(AmTNode, I32, velocity, 100) && AT(AmTNode, int64_t, eff_scroll, 104) &&
               AT(AmTNode, int64_t, max_scroll, 112) && AT(AmTNode, U32, req_jump_seq, 136), "tree layout");
_Static_assert(sizeof(AmStagedScroll) == 32 && AT(AmStagedScroll, U32, list_id, 0) && AT(AmStagedScroll, int64_t, scroll_y, 8) &&
               AT(AmStagedScroll, I32, velocity, 16) && AT(AmStagedScroll, U32, sample_seq, 20) &&
               AT(AmStagedScroll, U32, origin_gen, 24) && sizeof(AmMReq) == 40 && AT(AmMReq, U32, req_id, 0) &&
               AT(AmMReq, U32, answered, 32), "staging and measure layouts");
_Static_assert(AM_TURN_IDLE == 0 && AM_TURN_MEASURE == 1 && AM_TURN_PATCH == 2 && AM_ERR_PENDING == -16 &&
               AM_ERR_EFFECTS_PENDING == -17 && AM_ABORT_VALIDATION == 1 && AM_ABORT_HOST_RESET == 2 && AM_NIL == 1 &&
               AM_PENDING_ASYNC_MAX == 256 && AM_MAX_EVENTS_PER_BATCH == 1024 && AM_MAX_MEASURE_BATCH == 512 &&
               AM_PROFILE_LEGACY_V1 == 0 && AM_PROFILE_WAVE3_V1 == 1 && AM_PROFILE_UI_V1 == 2 && AM_AMMR_HDR_SIZE == 24 &&
               AM_EV_VIEWPORT == 1 && AM_EV_NAV_POP == 7 && AM_EV_KIND_MAX == 9 && AM_EV_TIMER == 8 && AM_EV_EFFECT_RESULT == 9 &&
               AM_EV_INSETS == 13 && AM_EV_KIND_MAX_WAVE3 == 14 && AM_EV_DEEP_LINK == 14 && AM_EV_LIFECYCLE == 19 &&
               AM_EV_FLAG_REQUEST_RESET == 1 && AM_EV_FLAG_QUARANTINE_ASYNC == 2 && AM_VIEW_SCROLL_VIEW == 8 &&
               AM_VIEW_LAZY_LIST == 9 && AM_TN_NEW_JUMP == 4, "runtime leaf constants");
_Static_assert(_Alignof(AmTreeHdr) == 4 && _Alignof(AmTNode) == 8 && AT(AmTreeHdr, U32, magic, 0) &&
               AT(AmTreeHdr, U32, measure_env_gen, 32) && AT(AmTreeHdr, I32, vp_w, 36) && AT(AmTreeHdr, I32, vp_h, 40) &&
               AT(AmTreeHdr, I32, vp_safe_top, 44) && AT(AmTreeHdr, I32, vp_safe_bot, 48) &&
               AT(AmTreeHdr, I32, display_scale, 52) && AT(AmTreeHdr, U32, env_off, 56) && AT(AmTreeHdr, U32, _pad, 60) &&
               AT(AmTNode, uint16_t, base_ov, 76) && AT(AmTNode, uint16_t, max_ov, 78) &&
               AT(AmTreeHdr, U32, next_node_id, 8) && AT(AmTreeHdr, U32, main_root, 12) &&
               AT(AmTreeHdr, U32, present_count, 16) && AT(AmTreeHdr, U32, present_off, 20) &&
               AT(AmTreeHdr, U32, back_bytes, 24) && AT(AmTreeHdr, U32, cap, 28) && AT(AmTNode, int64_t, key, 0) &&
               AT(AmTNode, U32, parent, 12) && AT(AmTNode, U32, first_child, 16) && AT(AmTNode, U32, child_count, 20) &&
               AT(AmTNode, U32, extra_off, 24) && AT(AmTNode, uint16_t, prop_count, 28) &&
               AT(AmTNode, uint16_t, bind_count, 30) && AT(AmTNode, uint16_t, depth, 34) && AT(AmTNode, U32, field_id, 36) &&
               AT(AmTNode, I32, x, 44) && AT(AmTNode, I32, y, 48) && AT(AmTNode, I32, w, 52) && AT(AmTNode, U32, text_rev, 60) &&
               AT(AmTNode, U32, last_host_rev, 64) && AT(AmTNode, U32, first_idx, 80) && AT(AmTNode, U32, end_idx, 84) &&
               AT(AmTNode, int64_t, content_h, 120) && AT(AmTNode, int64_t, req_jump_target, 128) &&
               AT(AmTNode, U32, match, 140), "reconcile tree layout");
_Static_assert(AT(AmTProp, uint16_t, prop_id, 0) && AT(AmTProp, uint8_t, is_str, 2) && AT(AmTProp, I32, i32, 4) &&
               AT(AmTProp, U32, str_off, 8) && AT(AmTProp, U32, str_len, 12) && AT(AmTBind, uint8_t, ev_kind, 0) &&
               AT(AmTBind, U32, handler_id, 4) && AT(AmTPresent, U32, screen_id, 0) && AT(AmTPresent, U32, root, 4) &&
               AT(AmTPresent, uint8_t, pres_kind, 8) && AT(AmTPresent, uint16_t, title_len, 10) &&
               AT(AmTPresent, U32, title_off, 12) && sizeof(AmStagedSv) == 16 && AT(AmStagedSv, U32, old_node_id, 0) &&
               AT(AmStagedSv, int64_t, scroll_y, 8) && sizeof(AmStagedEdit) == 24 && AT(AmStagedEdit, U32, field_id, 0) &&
               AT(AmStagedEdit, U32, old_node_id, 4) && AT(AmStagedEdit, U32, rev, 8) && AT(AmStagedEdit, AmVal, text, 16) &&
               AT(AmObjHdr, U32, payload_len, 4), "reconcile record layouts");
_Static_assert(AM_VIEW_TEXT_FIELD == 6 && AM_VIEW_NATIVE == 12 && AM_PROP_TEXT_REV == 13 && AM_PROP_TEXT == 100 &&
               AM_PROP_NATIVE_KIND == 108 && AM_TN_EMIT_TEXT == 1 && AM_TN_GEN_BUMP == 2 && AM_ERR_INVALID == -1 &&
               AM_ERR_FUEL == -5 && AM_ERR_OOM == -7 && AM_ERR_FRAME_LIMIT == -8 && AM_ERR_DUP_KEY == -13 && AM_ERR_EPOCH_EXHAUSTED == -18 &&
               AM_MAX_PATCH_OPS == 65536 && AM_MAX_WORK_UNITS <= UINT32_MAX && AM_MAGIC_AMBP == 0x50424D41U &&
               AM_PROTO_VERSION == 1 && AMBP_FLAG_FULL_RESET == 1 && AM_AMBP_HDR_SIZE == 20 && AM_BP_CREATE == 1 &&
               AM_BP_SET_ROOT == 2 && AM_BP_PRESENT_STACK == 3 && AM_BP_REMOVE_CHILD == 4 && AM_BP_DESTROY == 5 &&
               AM_BP_MOVE_CHILD == 6 && AM_BP_INSERT_CHILD == 7 && AM_BP_SET_PROP_I32 == 8 && AM_BP_SET_PROP_STR == 9 &&
               AM_BP_UNSET_PROP == 10 && AM_BP_BIND_EVENT == 11 && AM_BP_SET_FRAME == 12 && AM_BP_LIST_WINDOW == 13 &&
               AM_BP_SCROLL_TO == 14 && AM_BP_SCROLL_RESTORE == 15, "reconcile constants");
/* The view of am_runtime_leaf_s.als: am_rt_s_gc gets the slab as AM_SLAB, and am_rt_s_slab_plan fills the AmApp. An
 * offset is a constant and a number of words. ARENA covers the four words of an AmArena, PTR one pointer. */
#define AT_W(T, f, o, n) (offsetof(T, f) == (o) + (n) * WORD && sizeof(((T *)0)->f) == WORD)
#define ARENA(f, o, n) (offsetof(AmApp, f) == (o) + (n) * WORD && _Generic(((AmApp *)0)->f, AmArena: 1, default: 0))
#define PTR(f, n) AT_W(AmApp, f, 96, n)
#define CFG(f, i) AT(AmSlabConfig, U32, f, 4 * (i))
_Static_assert(sizeof(AmVal) == 8 && ARENA(frame, 96, 4) && ARENA(nursery[0], 96, 8) && ARENA(nursery[1], 96, 12) &&
               ARENA(old_gen[0], 96, 16) && ARENA(old_gen[1], 96, 20) && ARENA(scratch, 96, 24) && PTR(patch_buf, 28) &&
               PTR(effect_buf, 29) && PTR(tree_buf[1], 31) && PTR(mmq_buf, 32) && PTR(fwd_frame, 33) && PTR(fwd_nursery, 34) &&
               PTR(fwd_old, 35) && PTR(fwd_code[0], 36) && PTR(fwd_code[1], 37) && PTR(verify_scratch, 38) && PTR(reload_buf, 39) && PTR(mcache, 40) &&
               PTR(mcache_pool, 41) && AT_W(AmApp, vm_regs, 20600, 42) && AT_W(AmApp, code[0].bc, 192672, 46) &&
               AT_W(AmApp, code[0].consts, 192720, 50) && AT_W(AmApp, code[0].strs, 192720, 51) && ARENA(code[0].str_arena, 192720, 52) &&
               AT_W(AmApp, code[1].bc, 192736, 60) && AT_W(AmApp, code[1].consts, 192784, 64) && AT_W(AmApp, code[1].strs, 192784, 65) &&
               ARENA(code[1].str_arena, 192784, 66) && AT_W(AmApp, turn.old_watermark, 195080, 70), "slab leaf view");
_Static_assert(sizeof(AmArena) == 4 * WORD && AT(AmArena, uint8_t *, base, 0) && AT(AmArena, size_t, cap, WORD) &&
               AT(AmArena, size_t, used, 2 * WORD) && AT(AmArena, uint8_t, arena_id, 3 * WORD) && AT(AmObjHdr, uint8_t, kind_tag, 0) &&
               AT(AmObjHdr, uint8_t, arena_id, 1) && AT(AmObjHdr, uint16_t, flags, 2) && AT(AmObjHdr, U32, payload_len, 4) &&
               AT(AmStructObj, U32, field_count, 12) && sizeof(AmStructObj) == 16 && AM_ARENA_FRAME == 0 && AM_ARENA_STATE_0 == 1 && AM_ARENA_STATE_1 == 2 &&
               AM_ARENA_OLD_0 == 3 && AM_ARENA_OLD_1 == 4 && AM_ARENA_CODE == 5 && AM_ARENA_COUNT == 6 && AM_TAG_STR == 2 && AM_TAG_VEC == 3 &&
               AM_TAG_STRUCT == 4 && AM_TAG_VNODE == 5 && AM_TAG_PAIR == 6 && AM_OBJ_FLAG_FROZEN == 1U && AM_ERR_OOM == -7, "object leaf view");
_Static_assert(sizeof(AmSlabConfig) == 68 && CFG(frame_arena_bytes, 0) && CFG(state_nursery_bytes, 1) && CFG(old_gen_bytes, 2) &&
               CFG(layout_scratch_bytes, 3) && CFG(patch_buf_bytes, 4) && CFG(effect_buf_bytes, 5) && CFG(tree_snapshot_bytes, 6) &&
               CFG(mmq_buf_bytes, 7) && CFG(mcache_slots, 8) && CFG(mcache_max_entries, 9) && CFG(mcache_pool_bytes, 10) &&
               CFG(reload_amst_bytes, 11) && CFG(bc_max_bytes, 12) && CFG(bc_max_consts, 13) && CFG(bc_max_strs, 14) &&
               CFG(code_str_arena_bytes, 15) && CFG(bc_verify_scratch_bytes, 16) && AM_AMBP_HDR_SIZE == 20U && AM_AMEF_HDR_SIZE == 16U &&
               AM_AMMQ_HDR_SIZE == 24U && AM_AMBC_HDR_SIZE + AM_BC_SHA256_BYTES == 80U && sizeof(AmMEntry) == 40 &&
               AM_VM_REG_WORDS * sizeof(AmVal) == 131584U, "slab plan leaf view");
/* AOT code reads these at fixed offsets: keep aot_arm64_stubs.aln and aot_arm64_mir.aln in step. */
_Static_assert(WORD != 8 || (AT(AmExecCtx, AmArena *, arena, 8) && offsetof(AmExecCtx, spaces) == 16 && AT(AmExecCtx, U32, nspaces, 80) &&
               AT(AmExecCtx, U32, depth, 84) && AT(AmExecCtx, int64_t, fuel, 88) && AT(AmExecCtx, int64_t, work, 96) &&
               AT(AmExecCtx, int, trap, 108)), "AmExecCtx AOT view");
#undef CFG
#undef PTR
#undef ARENA
#undef AT_W
#undef TURN
#undef APP
#undef AT
#undef WORD
#undef I32
#undef U32

#if !defined(AM_HOST_ALLOC) && !defined(AM_NO_HOST_ALLOC) && defined(__STDC_HOSTED__) && __STDC_HOSTED__ && \
    (!defined(__wasm__) || defined(__EMSCRIPTEN__))
#define AM_HOST_ALLOC 1
#endif
#ifdef AM_HOST_ALLOC
#include <stdlib.h>
#endif

/* AOT-only builds (native ALIEN_TOUCH_AOT_ONLY, Wasm AM_WASM_AOT_ONLY) have no bytecode and use one code slot. */
#if defined(ALIEN_TOUCH_AOT_ONLY) || defined(AM_WASM_AOT_ONLY)
#define AM_RT_AOT_ONLY 1
enum { AM_RT_AOT = 1 };
#else
enum { AM_RT_AOT = 0 };
#endif
#ifdef ALIEN_TOUCH_RELEASE
enum { AM_RT_DEV = 0 };
#else
enum { AM_RT_DEV = 1 };
#endif

#if defined(AM_WASM_AOT_ONLY)
/* The app module's entrypoints, imported directly (see am_wasm_aot_s.als), so the core needs no function table. */
__attribute__((import_module("app"), import_name("init")))
extern int32_t am_aot_app_init(AmExecCtx *ctx, AmVal *out);
__attribute__((import_module("app"), import_name("update")))
extern int32_t am_aot_app_update(AmExecCtx *ctx, AmVal st, AmVal ev, AmVal *out);
__attribute__((import_module("app"), import_name("view")))
extern int32_t am_aot_app_view(AmExecCtx *ctx, AmVal st, AmVal *out);
__attribute__((import_module("app"), import_name("render_row")))
extern int32_t am_aot_app_render_row(AmExecCtx *ctx, AmVal st, int64_t lid, int64_t idx, AmVal *out);
#endif

/* ========================================================================= */
/* Slab: tier presets, plan and app lifecycle (am_runtime.h)                 */
/* ========================================================================= */

uintptr_t am_current_tid(void) {
#if defined(__wasm__) && !defined(__wasm_atomics__)
    return (uintptr_t)1U;
#else
    static _Thread_local uint8_t anchor;
    return (uintptr_t)(void *)&anchor;
#endif
}

/* Frozen: hosts and their recorded patches depend on every tier. */
#define K(n) ((n) * 1024U)
const AmSlabConfig AM_SLAB_MAX = {
    AM_FRAME_ARENA_BYTES, AM_STATE_NURSERY_BYTES, AM_OLD_GEN_BYTES, AM_LAYOUT_SCRATCH_BYTES, AM_PATCH_BUF_BYTES,
    AM_EFFECT_BUF_BYTES, AM_TREE_SNAPSHOT_BYTES, AM_MMQ_BUF_BYTES, AM_MCACHE_SLOTS, AM_MCACHE_MAX_ENTRIES,
    AM_MCACHE_POOL_BYTES, AM_RELOAD_AMST_BYTES, AM_BC_MAX_BYTES, AM_BC_MAX_CONSTS, AM_BC_MAX_STRS,
    AM_CODE_STR_ARENA_BYTES, AM_BC_VERIFY_SCRATCH };
/* 908,096 bytes on LP64 in release and 940,864 in dev. */
const AmSlabConfig AM_SLAB_WIDGET = { K(32U), K(16U), K(32U), K(32U), K(32U), K(12U), K(24U), K(16U), 128U, 64U,
    K(16U), K(32U), K(32U), 512U, 512U, K(32U), K(4U) };
const AmSlabConfig AM_SLAB_COMPACT = { K(128U), K(64U), K(128U), K(128U), K(64U), K(16U), K(96U), K(64U), 512U, 256U,
    K(64U), K(128U), K(128U), 2048U, 2048U, K(256U), K(32U) };
/* The tree holds only the visible rows of a list, so 384 KiB, or about 2,600 nodes, serves any AM_MAX_LAZY_ROWS. */
const AmSlabConfig AM_SLAB_FEED = { K(256U), K(256U), K(512U), K(384U), K(192U), K(32U), K(384U), K(128U), 2048U, 1024U,
    K(128U), K(384U), K(256U), 4096U, 4096U, K(256U), K(32U) };
#undef K

bool am_slab_config_valid(const AmSlabConfig *cfg) {
    return am_rt_s_slab_valid((const uint32_t *)cfg, (const uint32_t *)&AM_SLAB_MAX, AM_RT_DEV) != 0;
}

/* Computes the slab size and, when app != NULL, carves every buffer behind it. cfg must be valid and *app clear. The
 * mask names the rows of the plan that a build leaves out: the reload buffer, and all that serves only bytecode. */
static size_t slab_plan(AmApp *app, const AmSlabConfig *cfg) {
    return (size_t)am_rt_s_slab_plan((uint8_t *)app, app != NULL ? (int64_t)sizeof(AmApp) : 0, (int64_t)(uintptr_t)app,
                                     (const uint32_t *)cfg, sizeof(AmApp), (AM_RT_AOT ? 0x1E718000 : 0) | (AM_RT_DEV ? 0 : 1 << 17));
}

/* am_wasm_init passes one of the three small tiers, so a browser build leaves the full check out. */
static bool slab_cfg_ok(const AmSlabConfig *cfg) {
#ifdef AM_WASM_HAS_PROFILES
    return cfg == &AM_SLAB_WIDGET || cfg == &AM_SLAB_COMPACT || cfg == &AM_SLAB_FEED;
#else
    return am_slab_config_valid(cfg);
#endif
}

size_t am_app_required_bytes_for(const AmSlabConfig *cfg) { return slab_cfg_ok(cfg) ? slab_plan(NULL, cfg) : 0U; }

size_t am_app_required_bytes(void) { return slab_plan(NULL, &AM_SLAB_MAX); }

static AmApp *app_init_in(uint32_t profile, void *mem, size_t len, uint32_t policy,
                          bool owns, AmFreeFn fr, const AmSlabConfig *cfg) {
    if (!am_profile_valid(profile) || !slab_cfg_ok(cfg) || mem == NULL || ((uintptr_t)mem & 15U) != 0U) return NULL;
    size_t need = slab_plan(NULL, cfg);
    if (len < need) return NULL;
    AmApp *app = (AmApp *)mem;
    am_memset(app, 0, sizeof(*app));
    app->cfg = *cfg;
    app->mcache_mask = cfg->mcache_slots - 1U;
    app->slab_bytes = need;
    (void)slab_plan(app, cfg);
    app->magic = AM_APP_MAGIC;
    app->profile = (uint8_t)profile;
    app->host_policy_mask = policy;
    app->owner_tid = am_current_tid();
    atomic_store(&app->busy, 0U);
    app->owns_slab = owns;
    app->slab = (uint8_t *)mem;
    app->slab_free = fr;
    am_memset(app->mcache, 0, (size_t)cfg->mcache_slots * sizeof(AmMEntry));
    for (uint32_t i = 0; i < 2U; ++i) am_memset(app->tree_buf[i], 0, sizeof(AmTreeHdr));
    app->next_view_epoch = 1;
    app->committed_code_epoch = 1;
    app->committed_vp.scale = AM_SCALE_Q4_MIN;
    app->committed_state = AM_NIL;
    app->next_effect_id = 1;
    app->force_full_reset = true;
    app->next_token = 1;
    am_ctx_setup(app, &app->ctx, NULL);
    return app;
}

AmApp *am_app_create_in_buffer(uint32_t host_policy_mask, void *buf, size_t len) {
    return app_init_in(AM_PROFILE_LEGACY_V1, buf, len, host_policy_mask, false, NULL, &AM_SLAB_MAX);
}

AmApp *am_app_init_with_config_profile(uint32_t profile, uint32_t host_policy_mask, void *slab, size_t slab_bytes,
                                       const AmSlabConfig *cfg) {
    return app_init_in(profile, slab, slab_bytes, host_policy_mask, false, NULL, cfg);
}

AmApp *am_app_init_with_config(uint32_t host_policy_mask, void *slab, size_t slab_bytes, const AmSlabConfig *cfg) {
    return app_init_in(AM_PROFILE_LEGACY_V1, slab, slab_bytes, host_policy_mask, false, NULL, cfg);
}

AmApp *am_app_create(uint32_t host_policy_mask) { return am_app_create_with_config(host_policy_mask, &AM_SLAB_MAX); }

AmApp *am_app_create_with_config_profile(uint32_t profile, uint32_t host_policy_mask, const AmSlabConfig *cfg) {
    AmApp *app = NULL;
#ifdef AM_HOST_ALLOC
    size_t need = am_app_required_bytes_for(cfg);
    void *mem = need != 0U && am_profile_valid(profile) ? calloc(1, need) : NULL;
    if (mem != NULL && (app = app_init_in(profile, mem, need, host_policy_mask, true, free, cfg)) == NULL) free(mem);
#else
    (void)profile; (void)host_policy_mask; (void)cfg; /* no allocator: use caller memory */
#endif
    return app;
}

AmApp *am_app_create_with_config(uint32_t host_policy_mask, const AmSlabConfig *cfg) {
    return am_app_create_with_config_profile(AM_PROFILE_LEGACY_V1, host_policy_mask, cfg);
}

uint32_t am_app_profile(const AmApp *app) {
    return (app != NULL && app->magic == AM_APP_MAGIC) ? (uint32_t)app->profile : 0U;
}

/* Only the owner destroys an app, and not from within a call. */
void am_app_destroy(AmApp *app) {
    if (am_app_enter(app) != AM_OK) return;
    app->magic = 0;
#ifndef AM_WASM_AOT_ONLY
    if (app->owns_slab && app->slab_free != NULL) app->slab_free(app->slab);
#endif
}

AM_WASM_NOINLINE int am_app_enter(AmApp *app) {
    if (app == NULL || app->magic != AM_APP_MAGIC) return AM_ERR_INVALID;
#if defined(__wasm__) && !defined(__wasm_atomics__)
    if (atomic_load_explicit(&app->busy, memory_order_relaxed) != 0U) return AM_ERR_BUSY;
    atomic_store_explicit(&app->busy, 1U, memory_order_relaxed);
#else
    if (app->owner_tid != am_current_tid()) return AM_ERR_WRONG_THREAD;
    uint32_t expect = 0;
    if (!atomic_compare_exchange_strong(&app->busy, &expect, 1U)) return AM_ERR_BUSY;
#endif
    return AM_OK;
}

AM_WASM_NOINLINE void am_app_leave(AmApp *app) {
#if defined(__wasm__) && !defined(__wasm_atomics__)
    atomic_store_explicit(&app->busy, 0U, memory_order_relaxed);
#else
    atomic_store(&app->busy, 0U);
#endif
}

enum { AM_GUARD_IDLE, AM_GUARD_MEASURE, AM_GUARD_COMMIT, AM_GUARD_ABORT };

AM_WASM_NOINLINE static int turn_guard(AmApp *app, int op, uint64_t token, int mode) {
    return (int)am_core_s_turn_guard(AM_COMMITTED(app), AM_TURN_VIEW(&app->turn), op, token, mode);
}

int am_app_guard_turn(AmApp *app) { return turn_guard(app, AM_GUARD_IDLE, 0, 0); }

#ifndef AM_RT_AOT_ONLY
/* ========================================================================= */
/* Bytecode VM: the C checks and buffers around am_vm_leaf_s.als             */
/* ========================================================================= */

#pragma GCC visibility push(hidden)
int64_t am_vm_s_load(const uint8_t *buf_base, int64_t buf_len, int64_t profile_caps, int64_t host_caps,
                     uint8_t *seen_base, int64_t seen_len);
int64_t am_vm_s_fill(const uint8_t *pool_base, int64_t pool_len, const uint8_t *strs_base, int64_t strs_len,
                     uint8_t *out_base, int64_t out_len);
int64_t am_vm_s_run(const uint8_t *body_base, int64_t body_len, int64_t nf, const uint8_t *consts_base, int64_t consts_len,
                    uint8_t *regs_base, int64_t regs_len, uint8_t *st_base, int64_t st_len, uint8_t *work_base, int64_t work_len);
int32_t am_rt_s_literals(void *arena, const void *entries, int64_t n, void *strs);
int32_t am_rt_s_data(AmExecCtx *ctx, int64_t w, void *regs, uint32_t *err);
#pragma GCC visibility pop

int am_bc_verify_sized_profile(uint32_t profile, const uint8_t *buf, size_t len, uint32_t host_policy_mask,
                               uint8_t *scratch, size_t scratch_bytes, AmBcView *out) {
    uint8_t digest[AM_BC_SHA256_BYTES];
    if (!am_profile_valid(profile)) return AM_ERR_INVALID;
    if (buf == NULL || out == NULL || scratch == NULL || len < AM_AMBC_HDR_SIZE + sizeof(digest) || len > AM_BC_MAX_BYTES)
        return AM_ERR_VERIFY;
    am_sha256(buf, len - sizeof(digest), digest);
    if (!am_ct_memeq(digest, buf + len - sizeof(digest), sizeof(digest))) return AM_ERR_VERIFY;
    /* The offset of the function table, with every section in bounds, or a status. */
    int64_t fns = am_vm_s_load(buf, (int64_t)len, am_profile_cap_mask(profile), host_policy_mask, scratch, (int64_t)scratch_bytes);
    if (fns < 0) return (int)fns;
    am_memcpy(&out->hdr, buf, sizeof(out->hdr));
    out->consts = buf + AM_AMBC_HDR_SIZE;
    out->str_entries = out->consts + AM_BC_CONST_WIRE_SIZE * out->hdr.const_count + 4U;
    out->str_bytes = out->str_entries + AM_BC_STR_ENT_WIRE_SIZE * out->hdr.str_count;
    out->str_pool_bytes = am_rd_u32(out->str_entries - 4U);
    out->fn_table = buf + fns;
    out->code = out->fn_table + AM_BC_FN_ENT_WIRE_SIZE * out->hdr.fn_count;
    out->desc = out->code + 4U * out->hdr.code_words + 4U;
    out->desc_len = am_rd_u32(out->desc - 4U);
    for (const uint8_t *e = out->str_entries; e != out->str_bytes; e += AM_BC_STR_ENT_WIRE_SIZE)
        if (!am_utf8_valid(out->str_bytes + am_rd_u32(e), am_rd_u32(e + 4))) return AM_ERR_VERIFY;
    return am_schema_check(out->desc, out->desc_len) == AM_OK &&
           am_schema_hash(out->desc, out->desc_len) == out->hdr.schema_hash ? AM_OK : AM_ERR_VERIFY;
}

int am_bc_verify_profile(uint32_t profile, const uint8_t *buf, size_t len, uint32_t mask, uint8_t *scratch, AmBcView *out) {
    return am_bc_verify_sized_profile(profile, buf, len, mask, scratch, AM_BC_VERIFY_SCRATCH, out);
}
int am_bc_verify_sized(const uint8_t *buf, size_t len, uint32_t mask, uint8_t *scratch, size_t bytes, AmBcView *out) {
    return am_bc_verify_sized_profile(AM_PROFILE_LEGACY_V1, buf, len, mask, scratch, bytes, out);
}
int am_bc_verify(const uint8_t *buf, size_t len, uint32_t mask, uint8_t *scratch, AmBcView *out) {
    return am_bc_verify_profile(AM_PROFILE_LEGACY_V1, buf, len, mask, scratch, out);
}

int am_vm_load_slot(AmApp *app, AmCodeSlot *slot, const uint8_t *buf, size_t len) {
    const AmSlabConfig *cfg = &app->cfg;
    AmBcView v;
    if (slot->bc == NULL || slot->consts == NULL || slot->strs == NULL || app->verify_scratch == NULL) return AM_ERR_CAP_DENIED;
    if (buf == NULL || len < AM_AMBC_HDR_SIZE + AM_BC_SHA256_BYTES || len > cfg->bc_max_bytes) return AM_ERR_VERIFY;
    /* The code that was here is gone once its bytes and strings are overwritten. */
    slot->loaded = slot->is_aot = false;
    slot->aot = NULL;
    am_memcpy(slot->bc, buf, len);
    int rc = am_bc_verify_sized_profile((uint32_t)app->profile, slot->bc, len, app->host_policy_mask, app->verify_scratch,
                                        cfg->bc_verify_scratch_bytes, &v);
    if (rc != AM_OK) return rc;
    if (v.hdr.const_count > cfg->bc_max_consts || v.hdr.str_count > cfg->bc_max_strs) return AM_ERR_VERIFY;
    am_rt_s_arena_reset(&slot->str_arena);
    rc = (int)am_rt_s_literals(&slot->str_arena, v.str_entries, v.hdr.str_count, slot->strs);
    if (rc != AM_OK) return rc;
    am_vm_s_fill(v.consts, (int64_t)v.hdr.const_count * 12, (const uint8_t *)slot->strs, (int64_t)v.hdr.str_count * 8,
                 (uint8_t *)slot->consts, (int64_t)v.hdr.const_count * 8);
    slot->hdr = v.hdr;
    slot->fn_table = v.fn_table;
    slot->code = v.code;
    slot->desc = v.desc;
    slot->desc_len = v.desc_len;
    slot->cap_mask = v.hdr.cap_mask;
    slot->schema_hash = v.hdr.schema_hash;
    slot->bc_len = (uint32_t)len;
    slot->loaded = true;
    return AM_OK;
}

int am_vm_invoke(AmApp *app, AmCodeSlot *slot, AmExecCtx *ctx, uint16_t fn_idx, const AmVal *args, uint32_t argc, AmVal *out) {
    /* A slot without bytecode may have no function table, and an offset from a null one is undefined. */
    if (!slot->loaded || slot->is_aot || fn_idx >= slot->hdr.fn_count) return AM_ERR_INVALID;
    const uint8_t *body = slot->fn_table, *f = body + AM_BC_FN_ENT_WIRE_SIZE * fn_idx;
    if (argc != am_rd_u16(f + 8U)) return AM_ERR_INVALID;
    int rc = am_rt_enter_fn(ctx);
    if (rc != AM_OK) return rc;
    AmVal *regs = app->vm_regs;
    int64_t *st = app->vm_state, w = am_rd_u16(f + 10U); /* locals, then the instruction to run or a status */
    uint32_t err;
    /* Frame 0, then fuel, pc, the end of the saved frames, and bytes of locals with the next saved frame. */
    for (int64_t i = 0; i < w; ++i) regs[i] = i < argc ? args[i] : AM_NIL;
    st[0] = ctx->fuel;
    st[1] = am_rd_u32(f);
    st[2] = 32 + 16 * (int64_t)(AM_MAX_CALL_DEPTH - ctx->depth);
    st[3] = w * 8 | INT64_C(32) << 32;
    const int64_t nf = slot->hdr.fn_count, len = nf * AM_BC_FN_ENT_WIRE_SIZE + (int64_t)slot->hdr.code_words * 4;
    do {
        w = am_vm_s_run(body, len, nf, (const uint8_t *)slot->consts, (int64_t)slot->hdr.const_count * 8, (uint8_t *)regs,
                        AM_VM_REG_WORDS * sizeof(AmVal), (uint8_t *)st, sizeof(app->vm_state), (uint8_t *)&ctx->work, 8);
        /* am_rt_leaf_s.als runs an instruction on heap values, in the frame that starts at the byte offset in st[1]. */
    } while (w > 0 && (w = (int)am_rt_s_data(ctx, w, regs + (st[1] >> 35), &err)) == AM_OK);
    ctx->fuel = st[0];
    ctx->depth -= 1U;
    if (w == AM_OK) *out = regs[0];
    return am_rt_s_ctx_fail(ctx, (int)w);
}
#endif /* !AM_RT_AOT_ONLY */

/* ========================================================================= */
/* Execution context and engine dispatch                                     */
/* Every engine entrypoint allocates only from the per-turn frame arena. The */
/* nurseries, old spaces and code strings are read-only sources of the GC,   */
/* so a write there would move live values and defeat rollback.              */
/* ctx_setup_gen() alone sets ctx->arena, and engine_call() checks it.       */
/* ========================================================================= */

AM_WASM_NOINLINE static void ctx_setup_gen(AmApp *app, AmExecCtx *ctx, AmCodeSlot *slot, uint32_t sn, uint32_t so) {
    ctx->app = app;
    ctx->arena = &app->frame;
    uint32_t n = 0;
    ctx->spaces[n++] = &app->frame;
    ctx->spaces[n++] = &app->nursery[sn];
    ctx->spaces[n++] = &app->old_gen[so];
    bool loaded = slot != NULL && slot->loaded;
    if (loaded) ctx->spaces[n++] = &slot->str_arena;
    ctx->nspaces = n;
    ctx->cap_mask = slot != NULL ? (slot->cap_mask & app->host_policy_mask) : 0U;
    ctx->code_slot = loaded ? (void *)slot : NULL;
}

AM_WASM_NOINLINE void am_ctx_setup(AmApp *app, AmExecCtx *ctx, AmCodeSlot *slot) {
    ctx_setup_gen(app, ctx, slot, app->state_active, app->old_active);
}

/* Post-staging spaces: frame + staged nursery / old space + staged code. */
static void ctx_use_staged(AmApp *app) {
    const AmTurn *t = &app->turn;
    ctx_setup_gen(app, &app->ctx, &app->code[t->staged_code_slot], app->state_active ^ (uint32_t)t->state_changed,
                  app->old_active ^ (uint32_t)t->compacted);
}

bool am_engine_has_render_row(const AmCodeSlot *slot) {
#if defined(AM_WASM_AOT_ONLY)
    return slot->loaded && slot->aot_has_render_row;
#else
    return slot->loaded && (slot->is_aot ? slot->aot->fn_render_row != NULL : slot->hdr.entry_render_row != AM_BC_ENTRY_ABSENT);
#endif
}

/* The operations of an engine, in the order of entries below. */
enum { ENG_INIT, ENG_UPDATE, ENG_VIEW, ENG_MIGRATE, ENG_ROW };

/* Run one operation on up to three arguments. A positive status or a trap of the context is an error too. */
static int engine_call(AmApp *app, AmCodeSlot *slot, int op, AmVal a, AmVal b, AmVal c, AmVal *out) {
    AmExecCtx *ctx = &app->ctx;
    int rc = AM_ERR_INVALID;
    if (!slot->loaded) return rc;
    *out = AM_NIL;
    if (ctx->arena != &app->frame || ctx->arena->arena_id != AM_ARENA_FRAME) return rc;
#if defined(AM_WASM_AOT_ONLY)
    switch (op) {
        case ENG_INIT: rc = am_aot_app_init(ctx, out); break;
        case ENG_UPDATE: rc = am_aot_app_update(ctx, a, b, out); break;
        case ENG_VIEW: rc = am_aot_app_view(ctx, a, out); break;
        case ENG_MIGRATE: rc = AM_ERR_SCHEMA_MISMATCH; break; /* the app module has no migrate */
        default: rc = am_aot_app_render_row(ctx, a, (int64_t)b, (int64_t)c, out); break;
    }
#else
    if (slot->is_aot) {
        const AmAotVTable *vt = slot->aot;
        switch (op) {
            case ENG_INIT: rc = vt->fn_init(ctx, out); break;
            case ENG_UPDATE: rc = vt->fn_update(ctx, a, b, out); break;
            case ENG_VIEW: rc = vt->fn_view(ctx, a, out); break;
            case ENG_MIGRATE: rc = vt->fn_migrate == NULL ? AM_ERR_SCHEMA_MISMATCH : vt->fn_migrate(ctx, a, b, out); break;
            default: rc = vt->fn_render_row(ctx, a, (int64_t)b, (int64_t)c, out); break;
        }
    } else {
#ifndef AM_RT_AOT_ONLY
        const AmVal args[3] = { a, op == ENG_ROW ? am_val_from_i59((int64_t)b) : b, am_val_from_i59((int64_t)c) };
        const AmBcHeader *h = &slot->hdr;
        const uint16_t entries[] = { h->entry_init, h->entry_update, h->entry_view, h->entry_migrate, h->entry_render_row };
        uint16_t entry = entries[op];
        if (entry == AM_BC_ENTRY_ABSENT) return AM_ERR_SCHEMA_MISMATCH;
        rc = am_vm_invoke(app, slot, ctx, entry, args, (0x32120U >> (4 * op)) & 15U, out);
#endif
    }
#endif
    ctx->depth = 0;
    if (rc == AM_OK) return ctx->trap;
    return rc > 0 ? AM_ERR_INVALID : rc;
}

int am_engine_init(AmApp *app, AmCodeSlot *slot, AmVal *out) { return engine_call(app, slot, ENG_INIT, 0, 0, 0, out); }

int am_engine_update(AmApp *app, AmCodeSlot *slot, AmVal state, AmVal ev, AmVal *out) {
    return engine_call(app, slot, ENG_UPDATE, state, ev, 0, out);
}

int am_engine_view(AmApp *app, AmCodeSlot *slot, AmVal state, AmVal *out) {
    return engine_call(app, slot, ENG_VIEW, state, 0, 0, out);
}

int am_engine_migrate(AmApp *app, AmCodeSlot *slot, AmVal amst, AmVal hex, AmVal *out) {
    return engine_call(app, slot, ENG_MIGRATE, amst, hex, 0, out);
}

int am_engine_render_row(AmApp *app, AmCodeSlot *slot, AmVal state, uint32_t list_id, uint32_t idx, AmVal *out) {
    if (!am_engine_has_render_row(slot)) return AM_ERR_NO_ROW_RENDERER;
    int rc = engine_call(app, slot, ENG_ROW, state, list_id, idx, out);
    return rc == AM_OK && am_val_tag(*out) != AM_TAG_VNODE ? AM_ERR_INVALID : rc;
}

/* Stage root in the inactive nursery and the old space. When that runs out of room or leaves the old space more than
 * 80% full, compact the old space into the inactive one instead. A failure leaves both destinations as they were. */
int am_gc_stage_state(AmApp *app, AmVal root, AmVal *out_root) {
    AmTurn *t = &app->turn;
    AmArena *nur = &app->nursery[1U - app->state_active], *src = &app->old_gen[app->old_active], *old = src;
    int64_t from = 33 | 2 << app->state_active | 8 << app->old_active;
    src->used = t->old_watermark;
    for (t->compacted = false;; t->compacted = true) {
        size_t mark = old->used;
        am_rt_s_arena_reset(nur);
        am_memset(app->fwd_frame, 0, app->frame.used);
        am_memset(app->fwd_nursery, 0, app->nursery[app->state_active].used);
        am_memset(app->fwd_code[0], 0, app->code[0].str_arena.used);
#ifndef AM_RT_AOT_ONLY
        am_memset(app->fwd_code[1], 0, app->code[1].str_arena.used);
#endif
        if (t->compacted) am_memset(app->fwd_old, 0, src->used / 2U);
        app->gc_runs += 1U;
        int rc = (int)am_rt_s_gc(AM_SLAB(app), (int64_t)root, (uint8_t *)nur - (uint8_t *)app,
                                 (uint8_t *)old - (uint8_t *)app, from, (int64_t *)out_root);
        if (rc == AM_OK) {
            app->stats.state_bytes_copied = (uint32_t)(nur->used + (old->used - mark));
            if ((uint64_t)old->used * 5U <= (uint64_t)old->cap * 4U) { t->state_changed = true; return AM_OK; }
            rc = AM_ERR_OOM;
        }
        old->used = mark;
        if (t->compacted) *out_root = AM_NIL;
        if (rc != AM_ERR_OOM || t->compacted) { am_rt_s_arena_reset(nur); t->compacted = false; return rc; }
        app->gc_compactions += 1U;
        old = &app->old_gen[1U - app->old_active];
        am_rt_s_arena_reset(old);
    }
}

/* ========================================================================= */
/* Turn lifecycle                                                            */
/* ========================================================================= */

int am_turn_begin(AmApp *app, AmTurnKind kind) {
    AmTurn *t = &app->turn;
    am_memset(t, 0, sizeof(*t));
    (void)am_core_s_turn_begin(AM_COMMITTED(app), AM_TURN_VIEW(t), kind);
    am_memcpy(AM_TURN_ENV(t), AM_APP_ENV(app), AM_ENV_BYTES);
    am_memcpy(t->pending_async, app->pending_async, (size_t)t->pending_async_count * sizeof(AmAsyncSlot));
    t->old_watermark = app->old_gen[app->old_active].used;
    am_rt_s_arena_reset(&app->frame); am_rt_s_arena_reset(&app->scratch);
    app->mreq_count = 0; app->mmq_len = 0; app->staged_effect_len = 0;
    AmExecCtx *ctx = &app->ctx;
    ctx->fuel = AM_MAX_FUEL_INSTR; ctx->work = AM_MAX_WORK_UNITS; ctx->depth = 0; ctx->trap = 0;
    am_ctx_setup(app, ctx, &app->code[t->staged_code_slot]);
    am_amef_begin(&t->ef, app->effect_buf, app->cfg.effect_buf_bytes);
    return AM_OK;
}

AM_WASM_NOINLINE void am_turn_rollback(AmApp *app) {
    AmTurn *t = &app->turn;
    app->old_gen[app->old_active].used = t->old_watermark;
    if (t->compacted) am_rt_s_arena_reset(&app->old_gen[1U - app->old_active]);
    am_rt_s_arena_reset(&app->nursery[1U - app->state_active]);
    am_rt_s_arena_reset(&app->frame); am_rt_s_arena_reset(&app->scratch);
    if (t->staged_code_slot != app->code_active) app->code[t->staged_code_slot].loaded = false;
    app->mreq_count = 0; app->mmq_len = 0; app->ctx.depth = 0;
    (void)am_core_s_turn_finish(AM_COMMITTED(app), AM_TURN_VIEW(t));
}

static int turn_stage_patch(AmApp *app, uint32_t patch_len, AmPatchEnvelope *out) {
    AmTurn *t = &app->turn;
    if (t->effect_count > 0U) { am_amef_finish(&t->ef, t->staged_code_epoch); app->staged_effect_len = t->ef.len; }
    app->turn_state = AM_TURN_PATCH;
    out->pending_token = t->token; out->code_epoch = t->staged_code_epoch;
    out->measure_env_gen = t->measure_env_gen; out->patch_bytes = app->patch_buf; out->patch_len = patch_len;
    out->consumed_count = t->consumed_count; out->consumed_async = app->consumed;
    out->committed_text_rev_count = t->text_rev_count; out->committed_text_revs = app->text_revs;
    out->committed_scroll_ack_count = t->scroll_ack_count; out->committed_scroll_acks = app->scroll_acks;
    return AM_STATUS_PATCH_PENDING;
}

/* The whole slab, which starts with the app, without the address that AM_SLAB adds. */
#define AM_REC_SLAB(app) (uint8_t *)(app), (int64_t)(app)->slab_bytes

/* Write the header of an incremental patch, which slab tiers always have room for. */
static void patch_header(AmApp *app, uint32_t epoch, uint32_t seq, uint32_t ops) {
    (void)am_rec_s_header(AM_REC_SLAB(app), app->patch_buf - (uint8_t *)app, 0, epoch, seq, ops);
}

/* The words of a run in am_reconcile_leaf_s.als, in the order of its Rec: what it reads, mostly byte offsets into the
 * slab, then what it also hands back. The rest is its own. test_reconcile_leaf_s.aln compares every field of both. */
typedef struct {
    uint32_t base, old, fresh, mem, mem_end, patch, cap, scrolls, scrolls_end, views, views_end, edits, edits_end, staged, ui;
    uint32_t work, epoch, next_epoch, seq, full, ops;
    uint32_t inverse, table, mask, matched, moved, scrolling, order, list, listed, at, end, sink;
} AmRec;
#define WORD_OF(f, i) (offsetof(AmRec, f) == 4 * (i) && _Generic(((AmRec *)0)->f, uint32_t: 1, default: 0))
_Static_assert(WORD_OF(base, 0) && WORD_OF(old, 1) && WORD_OF(fresh, 2) && WORD_OF(mem, 3) && WORD_OF(mem_end, 4) &&
               WORD_OF(patch, 5) && WORD_OF(cap, 6) && WORD_OF(scrolls, 7) && WORD_OF(scrolls_end, 8) && WORD_OF(views, 9) &&
               WORD_OF(views_end, 10) && WORD_OF(edits, 11) && WORD_OF(edits_end, 12) && WORD_OF(staged, 13) && WORD_OF(ui, 14) &&
               WORD_OF(work, 15) && WORD_OF(epoch, 16) && WORD_OF(next_epoch, 17) && WORD_OF(seq, 18) && WORD_OF(full, 19) &&
               WORD_OF(ops, 20) && WORD_OF(inverse, 21) && WORD_OF(table, 22) && WORD_OF(mask, 23) && WORD_OF(matched, 24) &&
               WORD_OF(moved, 25) && WORD_OF(scrolling, 26) && WORD_OF(order, 27) && WORD_OF(list, 28) && WORD_OF(listed, 29) &&
               WORD_OF(at, 30) && WORD_OF(end, 31) && WORD_OF(sink, 32) && sizeof(AmRec) == 4 * 33, "reconcile record");
#undef WORD_OF

/* Reconcile the staged tree with the committed one, or for `full` 2 recover the committed one. Returns the patch length. */
static int reconcile(AmApp *app, uint32_t full) {
    AmTurn *t = &app->turn;
    AmRec r;
#define POS(p) ((uint32_t)((const uint8_t *)(p) - (const uint8_t *)app))
    r.base = (uint32_t)(uintptr_t)app;
    r.old = full == 2U || t->has_old_tree ? POS(app->tree_buf[app->tree_active]) : 0U;
    r.fresh = POS(app->tree_buf[1U - app->tree_active]);
    r.mem = POS(app->scratch.base);
    r.mem_end = r.mem + (uint32_t)app->scratch.cap;
    r.patch = POS(app->patch_buf);
    r.cap = app->cfg.patch_buf_bytes;
    r.scrolls = POS(app->staged_scroll);
    r.scrolls_end = r.scrolls + t->staged_scroll_count * (uint32_t)sizeof(AmStagedScroll);
    r.views = POS(app->staged_sv);
    r.views_end = r.views + t->staged_sv_count * (uint32_t)sizeof(AmStagedSv);
    r.edits = POS(app->staged_edit);
    r.edits_end = r.edits + t->staged_edit_count * (uint32_t)sizeof(AmStagedEdit);
#undef POS
    r.staged = t->staged_scroll_count + t->staged_sv_count + t->staged_edit_count;
    r.ui = app->profile == AM_PROFILE_UI_V1;
    int64_t work = app->ctx.work;
    r.work = full == 2U || work > (int64_t)UINT32_MAX ? UINT32_MAX : work < 0 ? 0U : (uint32_t)work;
    r.epoch = app->committed_view_epoch; r.next_epoch = app->next_view_epoch; r.seq = app->committed_frame_seq; r.full = full;
    am_rt_s_arena_reset(&app->scratch);
    int rc = (int)am_rec_s_run(AM_REC_SLAB(app), &r.base);
    if (full != 2U) app->ctx.work = r.work;
    if (rc == AM_ERR_FUEL) return am_rt_s_ctx_fail(&app->ctx, rc);
    if (rc < 0) return rc;
    app->next_view_epoch = r.next_epoch;
    t->staged_view_epoch = r.epoch; t->staged_frame_seq = r.seq; t->is_full_reset = r.full != 0U; t->tree_changed = true;
    app->stats.last_patch_bytes = (uint32_t)rc; app->stats.last_patch_ops = r.ops;
    return rc;
}

int am_reconcile_emit(AmApp *app) { return reconcile(app, app->turn.want_full_reset); }
int am_reconcile_recovery(AmApp *app) { return reconcile(app, 2); }

/* The layout itself is am_layout_leaf_s.als. A leaf cannot call C on Wasm, so it returns 2 to have row job[6] of list
 * job[5] rendered, and 3 to look that list up in the committed tree and in this turn's scroll events. */
int am_layout_run(AmApp *app) {
    AmCodeSlot *slot = &app->code[app->turn.staged_code_slot];
    uint8_t *old = app->turn.has_old_tree ? app->tree_buf[app->tree_active] : NULL;
    uint32_t *lists = NULL, *events = NULL, n = UINT32_MAX, m = 0; /* UINT32_MAX: no tables yet */
    int64_t *job = (int64_t *)(void *)app->ev_recs, rc = 1;
    AmVal v = am_engine_has_render_row(slot);
    while ((rc = am_layout_s_run((uint8_t *)app, (int64_t)app->slab_bytes, job, &app->ctx.work, rc, (int64_t)v)) > 1) {
        if (rc == 2) rc = am_engine_render_row(app, slot, app->turn.staged_state, (uint32_t)job[5], (uint32_t)job[6], &v);
        else if (n != UINT32_MAX || ((rc = am_index_old_lists(app, old, &lists, &n)) == AM_OK &&
                                     (rc = am_staged_ht_build(app, 0, &events, &m)) == AM_OK))
            v = am_old_list(old, lists, n, (uint32_t)job[5]) | (AmVal)am_staged_ht_find(app, events, m, 0, (uint32_t)job[5]) << 32, rc = 3;
    }
    if (rc == AM_OK) {
        if (app->frame.used > app->stats.frame_arena_peak) app->stats.frame_arena_peak = (uint32_t)app->frame.used;
        app->stats.tree_bytes_copied = am_tree_bytes(am_tree_hdr(app->tree_buf[1U - app->tree_active]));
    }
    return (int)rc;
}

static int am_turn_pipeline(AmApp *app, AmPatchEnvelope *out_patch, AmMeasureEnvelope *out_measure) {
    AmTurn *t = &app->turn;
    int rc = am_layout_run(app);
    if (rc == AM_STATUS_MEASURE_PENDING) {
        app->turn_state = AM_TURN_MEASURE;
        out_measure->pending_token = t->token; out_measure->measure_env_gen = t->measure_env_gen;
        out_measure->round = (uint16_t)t->measure_round;
        out_measure->ammq_bytes = app->mmq_buf; out_measure->ammq_len = app->mmq_len;
        return AM_STATUS_MEASURE_PENDING;
    }
    if (rc != AM_OK) { am_turn_rollback(app); return rc < 0 ? rc : AM_ERR_INVALID; }
    int len = am_reconcile_emit(app);
    if (len < 0) { am_turn_rollback(app); return len; }
    am_rt_s_arena_reset(&app->frame);
    return turn_stage_patch(app, (uint32_t)len, out_patch);
}

/* am_turn_begin has staged the committed state, which stands unless the caller brings a new one. */
int am_turn_view_and_pipeline(AmApp *app, AmVal new_state, bool state_changed,
                              AmPatchEnvelope *out_patch, AmMeasureEnvelope *out_measure) {
    AmTurn *t = &app->turn;
    int rc = state_changed ? am_gc_stage_state(app, new_state, &t->staged_state) : AM_OK;
    if (rc == AM_OK) {
        ctx_use_staged(app);
        rc = am_engine_view(app, &app->code[t->staged_code_slot], t->staged_state, &t->view_root);
    }
    if (rc != AM_OK) { am_turn_rollback(app); return rc; }
    t->frame_mark = app->frame.used;
    t->fuel_mark = app->ctx.fuel;
    t->work_mark = app->ctx.work;
    return am_turn_pipeline(app, out_patch, out_measure);
}

/* ========================================================================= */
/* Event admission                                                           */
/* ========================================================================= */

/* One VIEWPORT record, or the VIEWPORT and INSETS pair of one resize (R15 H-1). */
static int vp_admit(AmApp *app, const AmEvRec *vp, const AmEvRec *in) {
    int rc = (int)am_core_s_vp_admit(AM_TURN_ENV(&app->turn), AM_ENV_BYTES, AM_EVENT_VIEW(vp), AM_EVENT_VIEW(in), app->has_tree);
    if (rc == AM_OK) app->turn.fast_scroll_state = 1U;
    return rc;
}

int am_viewport_admit(AmApp *app, const AmEvRec *r) { return vp_admit(app, r, NULL); }

int am_insets_admit(AmApp *app, const AmEvRec *vp_rec, const AmEvRec *in_rec) {
    if (vp_rec == NULL || in_rec == NULL || vp_rec->kind != AM_EV_VIEWPORT || in_rec->kind != AM_EV_INSETS) return AM_ERR_INVALID;
    return vp_admit(app, vp_rec, in_rec);
}

_Static_assert(AM_EFF_TIMER == 1 && AM_CAP_TIMER == 1U && AM_CAP_LOG == 1U << (AM_EFF_LOG - 1) &&
               AM_CAP_HAPTIC == 1U << (AM_EFF_HAPTIC - 1) && AM_CAP_NET == 1U << (AM_EFF_HTTP - 1) &&
               AM_CAP_STORAGE == 1U << (AM_EFF_STORAGE - 1) && AM_CAP_NATIVE == 1U << (AM_EFF_NATIVE - 1) &&
               AM_EFF_NATIVE == 6, "an effect kind is its capability bit, counted from one");

static int add_effect(AmApp *app, AmVal e) {
    AmTurn *t = &app->turn;
    AmExecCtx *ctx = &app->ctx;
    AmCodeSlot *slot = AM_AT(&app->code[t->staged_code_slot]);
    AmStructObj *so = (AmStructObj *)am_rt_s_val_obj(ctx, e, AM_TAG_STRUCT);
    if (so == NULL || (so->type_tag >> 16) != AM_EFFECT_TYPE_ID || so->field_count != 1U) return AM_ERR_INVALID;
    uint32_t kind = so->type_tag & 0xFFFFU, cap = kind - 1U < 6U ? 1U << (kind - 1U) : 0U;
    if ((am_profile_cap_mask((uint32_t)app->profile) & cap) == 0U) return AM_ERR_INVALID;
    if ((slot->cap_mask & cap) == 0U || (app->host_policy_mask & cap) == 0U) return AM_ERR_CAP_DENIED;
    uint32_t l;
    const uint8_t *s = am_rt_s_payload(ctx, ((AmVal *)am_rt_s_struct_fields(so))[0], AM_TAG_STR, &l);
    if (s == NULL || l > AM_STR_MAX_BYTES) return AM_ERR_INVALID;
    int rc;
    if (kind == AM_EFF_NATIVE) {
        int frc = (int)am_rt_s_native(s, l);
        if (frc != AM_OK) return frc;
    }
    bool tracks = (cap & (AM_CAP_TIMER | AM_CAP_NET | AM_CAP_STORAGE | AM_CAP_NATIVE)) != 0U;
    if (t->staged_next_effect_id >= AM_ROLLOVER_LIMIT || t->staged_next_effect_id == 0U ||
        (tracks && t->pending_async_count >= AM_PENDING_ASYNC_MAX)) return AM_ERR_EFFECT_CAP;
    if (app->profile == AM_PROFILE_UI_V1 && (t->ef.len > t->ef.cap || 8U + l > t->ef.cap - t->ef.len))
        return AM_ERR_OOM;
    uint32_t id = t->staged_next_effect_id;
    if ((rc = am_amef_add(&t->ef, id, (uint8_t)kind, s, l)) != AM_OK) return rc;
    if (tracks) t->pending_async[t->pending_async_count++] =
        (AmAsyncSlot){ .kind = kind == AM_EFF_TIMER ? AM_EV_TIMER : AM_EV_EFFECT_RESULT, .id = id };
    t->staged_next_effect_id += 1U; t->effect_count += 1U;
    return AM_OK;
}

/* Effects are nil, a vector or a proper list. */
static int collect_effects(AmApp *app, AmVal effs) {
    AmVal *el;
    uint32_t n;
    int rc = AM_OK;
    if (effs != AM_NIL && (el = am_rt_s_payload(&app->ctx, effs, AM_TAG_VEC, &n)) != NULL) {
        for (uint32_t i = 0; i < n && rc == AM_OK; ++i) rc = add_effect(app, el[i]);
        return rc;
    }
    while (rc == AM_OK && effs != AM_NIL) {
        const AmPairObj *p = (const AmPairObj *)am_rt_s_val_obj(&app->ctx, effs, AM_TAG_PAIR);
        if (p == NULL) return AM_ERR_INVALID;
        rc = add_effect(app, p->car);
        effs = p->cdr;
    }
    return rc;
}

int am_ev_to_val(AmExecCtx *ctx, const AmEvRec *r, AmVal *out) {
    int err = 0;
    AmVal f[AM_EVENT_FIELD_COUNT] = {
        am_val_from_i59(r->target_node_id), am_val_from_i59(r->handler_id), am_val_from_i59(r->arg0), am_val_from_i59(r->arg1_u),
        am_val_from_i59(r->arg2), am_val_from_i59(r->arg3_u), am_val_from_i59(r->arg4_u), AM_NIL };
    if (r->kind == AM_EV_TEXT_CHANGE || r->kind == AM_EV_EFFECT_RESULT || r->kind == AM_EV_DEEP_LINK || r->kind == AM_EV_NATIVE_EVENT)
        f[7] = am_rt_mk_str(ctx, r->str, r->str_len, &err);
    if (err == 0) *out = am_rt_mk_struct(ctx, am_struct_tag(AM_EVENT_TYPE_ID, r->kind), f, AM_EVENT_FIELD_COUNT, &err);
    return err;
}

/* update(state, ev) -> (new_state . effects), conformance-checked. The event leaf or a resize pair has admitted r. */
static int run_update(AmApp *app, const AmEvRec *r, AmVal *state) {
    AmTurn *t = &app->turn;
    uint8_t prev_fast = t->fast_scroll_state;
    uint32_t prev_effects = t->effect_count;
    t->fast_scroll_state = 1U;
    AmExecCtx *ctx = &app->ctx;
    AmCodeSlot *slot = AM_AT(&app->code[t->staged_code_slot]);
    AmVal ev = AM_NIL, res = AM_NIL;
    int rc = am_ev_to_val(ctx, r, &ev);
    if (rc == AM_OK) rc = am_engine_update(app, slot, *state, ev, &res);
    if (rc != AM_OK) return rc;
    const AmPairObj *pr = (const AmPairObj *)am_rt_s_val_obj(ctx, res, AM_TAG_PAIR);
    if (pr == NULL) return AM_ERR_INVALID;
    AmVal ns = pr->car;
    rc = collect_effects(app, pr->cdr);
    if (rc == AM_OK) rc = am_state_conforms(ctx, ns, slot->desc, slot->desc_len);
    if (rc != AM_OK) return rc;
    if (r->kind == AM_EV_SCROLL && ns == *state && t->effect_count == prev_effects) t->fast_scroll_state = prev_fast;
    *state = ns;
    return AM_OK;
}

/* Whether an earlier, committed turn issued the effect. Those of the current turn are not completable yet. */
static bool async_committed(AmApp *app, uint8_t kind, uint32_t id) {
    return am_core_s_async((uint8_t *)app->pending_async, sizeof(app->pending_async),
                           app->pending_async_count, kind, id, 0) >= 0;
}

/* Only the staged queue is retired. The committed queue survives abort. */
static bool async_remove(AmTurn *t, uint8_t kind, uint32_t id) {
    if (am_core_s_async((uint8_t *)t->pending_async, sizeof(t->pending_async),
                        t->pending_async_count, kind, id, 1) < 0) return false;
    t->pending_async_count -= 1U;
    return true;
}

/* node_id -> committed tree index + turn-local staged event HTs (scratch-backed). */
typedef struct {
    bool      built;
    uint32_t *ht;
    uint32_t  cap;
    uint8_t  *tb;
    uint32_t *ev_ht[3];
    uint32_t  ev_cap;
} NodeIdx;

uint32_t *am_alloc_ht32(AmArena *s, uint32_t n, uint32_t *out_cap) {
    uint32_t cap = (uint32_t)am_core_s_table_cap(n, 8);
    *out_cap = cap;
    /* No table for a refused count (cap 0), or on 32-bit targets when its byte size would wrap. */
    if (cap - 1U >= (uint32_t)(SIZE_MAX / sizeof(uint32_t))) return NULL;
    size_t bytes = sizeof(uint32_t) * (size_t)cap;
    uint32_t *ht = (uint32_t *)am_rt_s_arena_alloc_raw(s, bytes);
    if (ht != NULL) am_memset(ht, 0, bytes);
    return ht;
}

/* The column of a u32 key in an array of T: its first byte and the bytes from one key to the next. */
#define AM_KEYS(p, T, f) (const uint8_t *)(p) + offsetof(T, f), sizeof(T)

/* Fill an empty table with n records: all of them, or the lists whose numbers found starts to give, with keys at the kind
 * of the first node. Of the records with one key, a probe finds the first if step is 1, and the last if it is -1. Each
 * record has at least 8 bytes after its key, or 12 after its kind. */
enum { AM_FOUND = 64 };
static int ht_fill(uint32_t *ht, uint32_t cap, const uint8_t *keys, uint32_t stride, uint32_t records, uint32_t n, int step,
                   const uint32_t *found) {
    return (int)am_rt_s_index((uint8_t *)ht, (int64_t)cap * 4, keys, ((int64_t)records - 1) * stride + 12, stride, n, step,
                              (const uint8_t *)found, found != NULL ? AM_FOUND * 4 : 0);
}

/* The slot of key, or the empty one where it belongs, and NULL when a full table lacks it. A leaf call would cost more
 * than one short probe. */
AM_WASM_NOINLINE static uint32_t *ht_slot(uint32_t *ht, uint32_t cap, const uint8_t *keys, uint32_t stride, uint32_t key) {
    uint32_t s = key * 2654435761U;
    for (uint32_t left = cap; left != 0U; --left, ++s) {
        uint32_t *slot = &ht[s & (cap - 1U)];
        if (*slot == 0U || *(const uint32_t *)(const void *)(keys + (size_t)(*slot - 1U) * stride) == key) return slot;
    }
    return NULL;
}

/* The number of the record with this key, or 0. */
static inline uint32_t ht_find(const uint32_t *ht, uint32_t cap, const uint8_t *keys, uint32_t stride, uint32_t key) {
    const uint32_t *slot = ht_slot((uint32_t *)(uintptr_t)ht, cap, keys, stride, key);
    return slot != NULL ? *slot : 0U;
}

/* Index the committed tree's lists by list_id in scratch. No tree or list, no table. */
int am_index_old_lists(AmApp *app, uint8_t *ob, uint32_t **ht, uint32_t *cap) {
    *cap = 0; *ht = NULL;
    if (ob == NULL) return AM_OK;
    const AmTNode *on = am_tree_nodes(ob);
    uint32_t found[AM_FOUND], n = am_tree_hdr(ob)->node_count;
    uint32_t lists = (uint32_t)am_rt_s_lists((const uint8_t *)on, (int64_t)n * (int64_t)sizeof(*on), (uint8_t *)found, sizeof(found));
    if (lists == 0U) return AM_OK;
    if ((*ht = am_alloc_ht32(&app->scratch, lists, cap)) == NULL) return AM_ERR_OOM;
    return ht_fill(*ht, *cap, AM_KEYS(on, AmTNode, kind), n, lists, 1, found);
}

uint32_t am_old_list(uint8_t *ob, const uint32_t *ht, uint32_t cap, uint32_t list_id) {
    if (cap == 0U) return 0U; /* perhaps no tree */
    return ht_find(ht, cap, AM_KEYS(am_tree_nodes(ob), AmTNode, list_id), list_id);
}

static int nidx_build(AmApp *app, NodeIdx *ix) {
    ix->tb = app->tree_buf[app->tree_active];
    uint32_t n = am_tree_hdr(ix->tb)->node_count;
    if ((ix->ht = am_alloc_ht32(&app->scratch, n, &ix->cap)) == NULL) return AM_ERR_OOM;
    ix->built = true;
    return ht_fill(ix->ht, ix->cap, AM_KEYS(am_tree_nodes(ix->tb), AmTNode, node_id), n, n, 1, NULL);
}

static const AmTNode *nidx_find(const NodeIdx *ix, uint32_t node_id) {
    const AmTNode *nodes = am_tree_nodes(ix->tb);
    uint32_t v = 0U, n = am_tree_hdr(ix->tb)->node_count;
    if (ix->ht == NULL) while (v < n && nodes[v].node_id != node_id) ++v;
    else v = ht_find(ix->ht, ix->cap, AM_KEYS(nodes, AmTNode, node_id), node_id) - 1U;
    return node_id == 0U || v >= n ? NULL : &nodes[v];
}

static uint32_t tnode_binding(uint8_t *tb, const AmTNode *n, uint8_t kind) {
    const AmTBind *b = am_tree_binds(tb, n);
    for (uint32_t i = 0; i < n->bind_count; ++i) if (b[i].ev_kind == kind) return b[i].handler_id;
    return 0;
}

/* The kinds of staged records, 0 scroll samples by list, 1 scroll views and 2 edits by node: the first key and the count
 * in AmApp, and the bytes from one key to the next. */
#define ROW(a, T, key, n) { offsetof(AmApp, a) + offsetof(T, key), offsetof(AmApp, turn) + offsetof(AmTurn, n), sizeof(T) }
static const struct { uint32_t keys, count, stride; } STAGED[3] = {
    ROW(staged_scroll, AmStagedScroll, list_id, staged_scroll_count), ROW(staged_sv, AmStagedSv, old_node_id, staged_sv_count),
    ROW(staged_edit, AmStagedEdit, old_node_id, staged_edit_count) };
#undef ROW
#define AM_STAGED(app, kind) (const uint8_t *)(app) + STAGED[kind].keys, STAGED[kind].stride

uint32_t *am_staged_ht_slot(AmApp *app, uint32_t **htp, uint32_t cap, int kind, uint32_t key) {
    uint32_t unused;
    if (*htp == NULL && (*htp = am_alloc_ht32(&app->scratch, cap >> 1, &unused)) == NULL) return NULL;
    return ht_slot(*htp, cap, AM_STAGED(app, kind), key);
}

int am_staged_ht_build(AmApp *app, int kind, uint32_t **out_ht, uint32_t *out_cap) {
    uint32_t n = *(const uint32_t *)(const void *)((const uint8_t *)app + STAGED[kind].count);
    *out_ht = NULL; *out_cap = 0U;
    if (n == 0U) return AM_OK;
    if ((*out_ht = am_alloc_ht32(&app->scratch, n, out_cap)) == NULL) return AM_ERR_OOM;
    return ht_fill(*out_ht, *out_cap, AM_STAGED(app, kind), n, n, -1, NULL);
}

uint32_t am_staged_ht_find(const AmApp *app, const uint32_t *ht, uint32_t cap, int kind, uint32_t key) {
    return ht_find(ht, cap, AM_STAGED(app, kind), key);
}

/* Stage a text revision or a scroll sample that is newer than the last one, with its receipt, then run the handler. */
static int process_ui_event(AmApp *app, NodeIdx *ix, const AmTNode *n, const AmEvRec *r, bool fire, AmVal *state) {
    AmTurn *t = &app->turn;
    uint32_t *sp, rev = r->arg1_u;
    switch (r->kind) {
        case AM_EV_TEXT_CHANGE: {
            if (n->kind != AM_VIEW_TEXT_FIELD || !fire || rev == 0U || rev >= AM_ROLLOVER_LIMIT || (rev & 1U) != 0U) return AM_OK;
            if ((sp = am_staged_ht_slot(app, &ix->ev_ht[2], ix->ev_cap, 2, n->node_id)) == NULL) return AM_ERR_OOM;
            if (rev <= (*sp != 0U ? app->staged_edit[*sp - 1U].rev : n->last_host_rev)) return AM_OK;
            int err = 0;
            AmVal text = am_rt_mk_str(&app->ctx, r->str, r->str_len, &err);
            if (err != 0) return err;
            *sp = ++t->staged_edit_count;
            *AM_AT(&app->staged_edit[*sp - 1U]) = (AmStagedEdit){ n->field_id, n->node_id, rev, text };
            *AM_AT(&app->text_revs[t->text_rev_count++]) = (AmTextRevReceipt){ n->field_id, rev };
            break;
        }
        case AM_EV_SCROLL:
            if (n->kind == AM_VIEW_SCROLL_VIEW) {
                if ((sp = am_staged_ht_slot(app, &ix->ev_ht[1], ix->ev_cap, 1, n->node_id)) == NULL) return AM_ERR_OOM;
                if (*sp == 0U) *sp = ++t->staged_sv_count;
                *AM_AT(&app->staged_sv[*sp - 1U]) = (AmStagedSv){ n->node_id, r->arg0 };
                break;
            }
            if (n->kind != AM_VIEW_LAZY_LIST || r->arg4_u != n->scroll_gen) return AM_OK;
            if ((sp = am_staged_ht_slot(app, &ix->ev_ht[0], ix->ev_cap, 0, n->list_id)) == NULL) return AM_ERR_OOM;
            if (r->aux_seq <= (*sp != 0U ? app->staged_scroll[*sp - 1U].sample_seq : n->last_sample_seq)) return AM_OK;
            if (*sp == 0U) *sp = ++t->staged_scroll_count;
            *AM_AT(&app->staged_scroll[*sp - 1U]) = (AmStagedScroll){ n->list_id, r->arg0, r->arg2, r->aux_seq, r->arg4_u };
            *AM_AT(&app->scroll_acks[t->scroll_ack_count++]) = (AmScrollAckReceipt){ n->list_id, r->arg4_u, r->aux_seq };
            break;
        case AM_EV_REFRESH: if (n->kind != AM_VIEW_SCROLL_VIEW && n->kind != AM_VIEW_LAZY_LIST) return AM_OK; break;
        case AM_EV_NATIVE_EVENT: if (n->kind != AM_VIEW_NATIVE) return AM_OK; break;
        default: break;
    }
    return fire ? run_update(app, r, state) : AM_OK;
}

static void add_receipt(AmApp *app, const AmEvRec *r) {
    *AM_AT(&app->consumed[app->turn.consumed_count++]) = (AmAsyncReceipt){ .kind = r->kind, .id = r->arg1_u };
}

AM_WASM_NOINLINE static int process_event(AmApp *app, NodeIdx *ix, const AmEvRec *r, bool allow_ui, AmVal *state) {
    enum { DROP, VIEWPORT, UPDATE, COMPLETE, LOOKUP };
    switch (am_core_s_event_route(AM_COMMITTED(app), AM_EVENT_VIEW(r), allow_ui)) {
        case DROP: return AM_OK;
        case VIEWPORT: return am_viewport_admit(app, r);
        case UPDATE: return run_update(app, r, state);
        case COMPLETE:
            if (!async_committed(app, r->kind, r->arg1_u) || !async_remove(&app->turn, r->kind, r->arg1_u)) return AM_OK;
            add_receipt(app, r);
            return run_update(app, r, state);
        case LOOKUP: break;
        default: return AM_ERR_INVALID;
    }
    if (!ix->built && nidx_build(app, ix) != AM_OK) return AM_ERR_OOM;
    const AmTNode *n = nidx_find(ix, r->target_node_id);
    if (n == NULL) return AM_OK;
    uint32_t bound = tnode_binding(ix->tb, n, r->kind);
    return process_ui_event(app, ix, n, r, bound != 0U && bound == r->handler_id, state);
}

/* ========================================================================= */
/* Code loading                                                              */
/* ========================================================================= */

/* Runs init() and commits the resulting State (no patch, no tree). An error unloads the slot. */
static int boot_init(AmApp *app, AmCodeSlot *slot) {
    am_turn_begin(app, AM_TK_STEP);
    AmTurn *t = &app->turn;
    AmVal st;
    int rc = am_engine_init(app, slot, &st);
    if (rc == AM_OK) rc = am_state_conforms(&app->ctx, st, slot->desc, slot->desc_len);
    if (rc == AM_OK) rc = am_gc_stage_state(app, st, &t->staged_state);
    if (rc != AM_OK) { am_turn_rollback(app); slot->loaded = false; return rc; }
    app->state_active ^= 1U;
    app->committed_state = t->staged_state;
    if (t->compacted) app->old_active ^= 1U;
    am_rt_s_arena_reset(&app->frame);
    t->token = 0;
    am_ctx_setup(app, &app->ctx, slot);
    app->stats.old_gen_used = (uint32_t)app->old_gen[app->old_active].used;
    return AM_OK;
}

/* Enter an idle app whose active slot is still free, or leave it again with the reason. */
static int load_begin(AmApp *app, const void *code, AmCodeSlot **slot) {
    int rc = am_app_enter(app);
    if (rc != AM_OK) return rc;
    *slot = AM_AT(&app->code[app->code_active]);
    rc = am_app_guard_turn(app);
    if (rc == AM_OK && ((*slot)->loaded || code == NULL)) rc = AM_ERR_INVALID;
    if (rc != AM_OK) am_app_leave(app);
    return rc;
}

int am_app_load_bytecode(AmApp *app, const uint8_t *ambc, size_t len) {
    AmCodeSlot *slot;
    int rc = load_begin(app, ambc, &slot);
    if (rc != AM_OK) return rc;
#ifdef AM_RT_AOT_ONLY
    (void)len;
    rc = AM_ERR_CAP_DENIED;
#else
    rc = am_vm_load_slot(app, slot, ambc, len);
    if (rc == AM_OK) rc = boot_init(app, slot);
    else slot->loaded = false;
#endif
    am_app_leave(app);
    return rc;
}

/* The AOT-only Wasm core imports its app module, so the table has no code, and nothing there reads the schema hash. */
static int aot_check(const AmApp *app, const AmAotVTable *vt) {
    if (vt->abi_version != 1U || vt->schema_desc == NULL) return AM_ERR_INVALID;
#if !defined(AM_WASM_AOT_ONLY)
    if (vt->fn_init == NULL || vt->fn_update == NULL || vt->fn_view == NULL) return AM_ERR_INVALID;
#endif
    if ((vt->cap_mask & ~am_profile_cap_mask((uint32_t)app->profile)) != 0U) return AM_ERR_VERIFY;
    if ((vt->cap_mask & ~app->host_policy_mask) != 0U) return AM_ERR_CAP_DENIED;
    if (am_schema_check(vt->schema_desc, vt->schema_desc_len) != AM_OK) return AM_ERR_VERIFY;
#if !defined(AM_WASM_AOT_ONLY)
    if (am_schema_hash(vt->schema_desc, vt->schema_desc_len) != vt->schema_hash) return AM_ERR_VERIFY;
#endif
    return AM_OK;
}

int am_app_register_aot(AmApp *app, const AmAotVTable *vt) {
    AmCodeSlot *slot;
    int rc = load_begin(app, vt, &slot);
    if (rc != AM_OK) return rc;
    if ((rc = aot_check(app, vt)) == AM_OK) {
        slot->is_aot = true;
        slot->aot_has_render_row = (vt->fn_render_row != NULL);
        slot->aot = vt;
        slot->cap_mask = vt->cap_mask;
#if !defined(AM_WASM_AOT_ONLY)
        am_memset(&slot->hdr, 0, sizeof(slot->hdr));
        slot->hdr.entry_migrate = AM_BC_ENTRY_ABSENT;
        slot->hdr.entry_render_row = AM_BC_ENTRY_ABSENT;
        slot->schema_hash = vt->schema_hash;
#endif
        slot->desc = vt->schema_desc;
        slot->desc_len = vt->schema_desc_len;
        slot->bc_len = 0;
        am_rt_s_arena_reset(&slot->str_arena);
        am_memset(slot->strs, 0, (size_t)app->cfg.bc_max_strs * sizeof(AmVal));
        slot->loaded = true;
        rc = boot_init(app, slot);
    }
    am_app_leave(app);
    return rc;
}

/* ========================================================================= */
/* Step, recovery, quarantine                                                */
/* ========================================================================= */

static int recovery_inner(AmApp *app, AmPatchEnvelope *op, bool record, uint32_t me, uint32_t ms) {
    if (!app->has_tree) return AM_ERR_INVALID;
    if (app->next_view_epoch >= AM_ROLLOVER_LIMIT) return AM_ERR_EPOCH_EXHAUSTED;
    am_turn_begin(app, AM_TK_RECOVERY);
    AmTurn *t = &app->turn;
    /* The tree has the generation and viewport it was laid out for, and later profiles keep the other insets apart. */
    const uint8_t *tb = app->tree_buf[app->tree_active];
    const AmTreeHdr *h = (const AmTreeHdr *)(const void *)tb;
    uint8_t *insets = (uint8_t *)&t->vp + offsetof(AmViewport, safe_left);
    am_memcpy(AM_TURN_ENV(t), tb + offsetof(AmTreeHdr, measure_env_gen), 24U);
    am_memset(insets, 0, 12U);
    if (h->env_off != 0U && h->env_off + (uint32_t)sizeof(AmWave3EnvBlock) <= h->cap)
        am_memcpy(insets, tb + h->env_off, 12U);
    int len = am_reconcile_recovery(app);
    if (len < 0) { am_turn_rollback(app); return len; }
    t->record_mismatch = record; t->mismatch_epoch = me; t->mismatch_seq = ms;
    return turn_stage_patch(app, (uint32_t)len, op);
}

/* The batch leaf routes only a lone event here. */
static int step_quarantine(AmApp *app, AmPatchEnvelope *op) {
    const AmEvRec *r = &app->ev_recs[0];
    if ((r->kind != AM_EV_TIMER && r->kind != AM_EV_EFFECT_RESULT) ||
        r->arg3_u != app->committed_code_epoch ||
        !async_committed(app, r->kind, r->arg1_u)) return AM_ERR_INVALID;
    am_turn_begin(app, AM_TK_QUARANTINE);
    (void)async_remove(&app->turn, r->kind, r->arg1_u);
    add_receipt(app, r);
    patch_header(app, app->committed_view_epoch, app->committed_frame_seq, 0);
    return turn_stage_patch(app, AM_AMBP_HDR_SIZE, op);
}

/* The 120 Hz scroll path. A batch that leaves state, effects, viewport and code alone, and the rows of the only live list
 * materialized, needs no view, layout or reconcile: emit OP_LIST_WINDOW, or no op at all, and commit the scroll in
 * place. The patch and the committed tree are those of the full path, which takes over on false. */
static bool try_fast_intra_window_scroll(AmApp *app, AmPatchEnvelope *op, int *out_rc) {
    AmTurn *t = &app->turn;
    uint8_t *cb = app->tree_buf[app->tree_active];
    int64_t list_idx = am_core_s_scroll_candidate(AM_TURN_VIEW(t), cb, app->cfg.tree_snapshot_bytes, app->staged_sv[0].old_node_id,
                                                  app->mcache_env_gen, app->committed_frame_seq);
    if (list_idx < 0) return false;
    const AmTNode *o = AM_AT(&am_tree_nodes(cb)[list_idx]);
    AmStagedScroll *ss = &app->staged_scroll[0];
    bool is_sv = t->staged_sv_count != 0U;
    int64_t raw_y = is_sv ? app->staged_sv[0].scroll_y : ss->scroll_y;
    int64_t scroll[3];
    if (!am_core_s_scroll_window(AM_READ(o), AM_READ(ss), raw_y, is_sv, scroll)) return false;
    int64_t clamped = scroll[0];
    uint32_t len = AM_AMBP_HDR_SIZE, ops = 0;
    if (!is_sv) {
        uint32_t next_gen = (uint32_t)scroll[1];
        if (clamped != o->eff_scroll || next_gen != o->scroll_gen) {
            len += 57U; ops = 1U;
            if (app->cfg.patch_buf_bytes < len) return false;
            app->patch_buf[AM_AMBP_HDR_SIZE] = AM_BP_LIST_WINDOW;
            (void)am_rec_s_window(AM_REC_SLAB(app), app->patch_buf - (uint8_t *)app + AM_AMBP_HDR_SIZE, (const uint8_t *)o - (uint8_t *)app,
                                  clamped, next_gen);
        }
        ss->sample_seq = (uint32_t)scroll[2];
        ss->origin_gen = next_gen;
    }
    ss->list_id = (uint32_t)list_idx;
    ss->scroll_y = clamped;
    t->fast_scroll_state = is_sv ? 3U : 2U;
    t->staged_frame_seq = app->committed_frame_seq + 1U;
    patch_header(app, t->staged_view_epoch, t->staged_frame_seq, ops);
    t->tree_changed = true;
    app->stats.last_patch_bytes = len;
    app->stats.last_patch_ops = ops;
    am_rt_s_arena_reset(&app->frame);
    *out_rc = turn_stage_patch(app, len, op);
    return true;
}

static int step_inner(AmApp *app, const uint8_t *amev, size_t len, AmPatchEnvelope *op, AmMeasureEnvelope *om) {
    int rc = am_app_guard_turn(app);
    if (rc != AM_OK) return rc;
    if (!app->code[app->code_active].loaded || amev == NULL) return AM_ERR_INVALID;
    AmEvHdr hdr;
    rc = am_amev_decode_profile((uint32_t)app->profile, amev, len, &hdr, app->ev_recs, AM_MAX_EVENTS_PER_BATCH);
    if (rc != AM_OK) return rc;
    enum { PAIR = 1, QUARANTINE, RECOVER, RECORD_MISMATCH, REPEAT_MISMATCH, ALLOW_UI = 8, RESET = 16 };
    int64_t route = am_core_s_batch_route(AM_COMMITTED(app), AM_READ(&hdr),
                                         (const uint8_t *)app->ev_recs, sizeof(app->ev_recs));
    if (route < 0) return (int)route;
    switch (route) {
        case QUARANTINE: return step_quarantine(app, op);
        case RECOVER: return recovery_inner(app, op, false, 0, 0);
        case RECORD_MISMATCH: return recovery_inner(app, op, true, hdr.view_epoch, hdr.last_applied_frame_seq);
        case REPEAT_MISMATCH: return AM_OK;
        default: break;
    }
    am_turn_begin(app, AM_TK_STEP);
    AmTurn *t = &app->turn;
    if (route & RESET) t->want_full_reset = true;
    AmVal state = app->committed_state;
    if (route & PAIR) {
        rc = am_insets_admit(app, &app->ev_recs[0], &app->ev_recs[1]);
        if (rc == AM_OK) rc = run_update(app, &app->ev_recs[1], &state);
    } else {
        bool allow_ui = (route & ALLOW_UI) != 0;
        /* A lone event looks its target up once, so it searches the nodes without an index. */
        NodeIdx ix = { .built = hdr.event_count == 1U, .tb = app->tree_buf[app->tree_active],
                       .ev_cap = (uint32_t)am_core_s_table_cap(hdr.event_count, 16) };
        for (uint32_t i = 0; i < hdr.event_count && rc == AM_OK; ++i)
            rc = process_event(app, &ix, AM_AT(&app->ev_recs[i]), allow_ui, &state);
    }
    if (rc != AM_OK) { am_turn_rollback(app); return rc; }
    am_rt_s_arena_reset(&app->scratch);
    if (t->fast_scroll_state == 0U && state == app->committed_state) {
        int fast_rc = AM_OK;
        if (try_fast_intra_window_scroll(app, op, &fast_rc)) return fast_rc;
    }
    return am_turn_view_and_pipeline(app, state, state != app->committed_state, op, om);
}

int am_app_step(AmApp *app, const uint8_t *amev, size_t amev_len,
                AmPatchEnvelope *out_patch, AmMeasureEnvelope *out_measure) {
    int rc = am_app_enter(app);
    if (rc != AM_OK) return rc;
    if (out_patch == NULL || out_measure == NULL) { am_app_leave(app); return AM_ERR_INVALID; }
    am_memset(out_patch, 0, sizeof(*out_patch));
    am_memset(out_measure, 0, sizeof(*out_measure));
    rc = step_inner(app, amev, amev_len, out_patch, out_measure);
    am_app_leave(app);
    return rc;
}

int am_app_emit_recovery_reset(AmApp *app, AmPatchEnvelope *out_patch) {
    int rc = am_app_enter(app);
    if (rc != AM_OK) return rc;
    rc = am_app_guard_turn(app);
    if (rc == AM_OK && out_patch == NULL) rc = AM_ERR_INVALID;
    if (rc == AM_OK) {
        am_memset(out_patch, 0, sizeof(*out_patch));
        rc = recovery_inner(app, out_patch, false, 0, 0);
    }
    am_app_leave(app);
    return rc;
}

static int measures_validate(AmApp *app, uint64_t token, const uint8_t *ammr, size_t len) {
    AmTurn *t = &app->turn;
    uint16_t round; uint64_t tok; uint32_t gen, count;
    int rc = am_ammr_parse_header(ammr, len, &round, &tok, &gen, &count);
    if (rc != AM_OK) return rc;
    if (tok != token || round != (uint16_t)t->measure_round) return AM_ERR_INVALID;
    if (gen != t->measure_env_gen) return AM_ERR_MEASURE_ENV;
    if (count != app->mreq_count) return AM_ERR_INVALID;
    return (int)am_core_s_measure_replies((uint8_t *)app->mreqs, (size_t)count * sizeof(AmMReq), ammr, len);
}

int am_app_provide_measures(AmApp *app, uint64_t token, const uint8_t *ammr, size_t ammr_len,
                            AmPatchEnvelope *out_patch, AmMeasureEnvelope *out_measure) {
    int rc = am_app_enter(app);
    if (rc != AM_OK) return rc;
    rc = out_patch == NULL || out_measure == NULL || ammr == NULL || turn_guard(app, AM_GUARD_MEASURE, token, 0) != AM_OK
        ? AM_ERR_INVALID : measures_validate(app, token, ammr, ammr_len);
    if (rc != AM_OK) { am_app_leave(app); return rc; }
    am_memset(out_patch, 0, sizeof(*out_patch));
    am_memset(out_measure, 0, sizeof(*out_measure));
    for (uint32_t i = 0; i < app->mreq_count; ++i) {
        const uint8_t *p = ammr + AM_AMMR_HDR_SIZE + 12U * (size_t)i;
        const AmMReq *q = &app->mreqs[am_rd_u32(p) - app->mreqs[0].req_id];
        const uint8_t *k = (const uint8_t *)&q->font_id; /* sixteen key bytes, as in an AMMQ record */
        int mrc = (int)am_layout_s_insert((uint8_t *)app, (int64_t)app->slab_bytes, (int64_t)am_rd_u64(k), (int64_t)am_rd_u64(k + 8),
                                          app->mmq_buf - (uint8_t *)app + q->text_off, am_rd_i32(p + 4), am_rd_i32(p + 8));
        if (mrc != AM_OK) { am_turn_rollback(app); am_app_leave(app); return mrc; }
    }
    rc = am_turn_pipeline(app, out_patch, out_measure);
    am_app_leave(app);
    return rc;
}

/* ========================================================================= */
/* Commit / abort / effects / stats                                          */
/* ========================================================================= */

int am_app_commit(AmApp *app, uint64_t token) {
    int rc = am_app_enter(app);
    if (rc != AM_OK) return rc;
    AmTurn *t = &app->turn;
    const uint32_t old_slot = app->code_active;
    AmTNode *n = t->tree_changed && t->fast_scroll_state >= 2U
        ? &am_tree_nodes(app->tree_buf[app->tree_active])[app->staged_scroll[0].list_id] : NULL;
    if (turn_guard(app, AM_GUARD_COMMIT, token, AM_RT_AOT) != AM_OK ||
        am_core_s_turn_commit(AM_COMMITTED(app), AM_TURN_VIEW(t), (uint8_t *)n, n != NULL ? sizeof(*n) : 0U,
                              AM_READ(&app->staged_scroll[0])) != AM_OK) {
        am_app_leave(app);
        return AM_ERR_INVALID;
    }
    if (!AM_RT_AOT && app->code_active != old_slot) app->code[old_slot].loaded = false;
    am_memcpy(AM_APP_ENV(app), AM_TURN_ENV(t), AM_ENV_BYTES);
    am_memcpy(app->pending_async, t->pending_async, (size_t)t->pending_async_count * sizeof(AmAsyncSlot));
    am_rt_s_arena_reset(&app->frame);
    am_ctx_setup(app, &app->ctx, &app->code[app->code_active]);
    app->stats.old_gen_used = (uint32_t)app->old_gen[app->old_active].used;
    am_app_leave(app);
    return AM_OK;
}

int am_app_abort(AmApp *app, uint64_t token, AmAbortReason reason) {
    int rc = am_app_enter(app);
    if (rc != AM_OK) return rc;
    if (turn_guard(app, AM_GUARD_ABORT, token, (int)reason) != AM_OK) { am_app_leave(app); return AM_ERR_INVALID; }
    am_turn_rollback(app);
    am_ctx_setup(app, &app->ctx, &app->code[app->code_active]);
    if (reason == AM_ABORT_HOST_RESET) app->force_full_reset = true;
    am_app_leave(app);
    return AM_OK;
}

int am_app_read_effects(AmApp *app, const uint8_t **out_buf, uint32_t *out_len) {
    int rc = am_app_enter(app);
    if (rc != AM_OK) return rc;
    if (out_buf == NULL || out_len == NULL) { am_app_leave(app); return AM_ERR_INVALID; }
    *out_buf = app->unacked_effects ? app->effect_buf : NULL;
    *out_len = app->unacked_effects ? app->effect_len : 0U;
    am_app_leave(app);
    return AM_OK;
}

int am_app_ack_effects(AmApp *app) {
    int rc = am_app_enter(app);
    if (rc != AM_OK) return rc;
    app->unacked_effects = false;
    app->effect_len = 0;
    am_app_leave(app);
    return AM_OK;
}

void am_app_get_stats(const AmApp *app, AmAppStats *out_stats) {
    if (app == NULL || out_stats == NULL) return;
    *out_stats = app->stats;
    out_stats->old_gen_used = (uint32_t)app->old_gen[app->old_active].used;
}

uint32_t am_app_committed_view_epoch(const AmApp *app) { return app ? app->committed_view_epoch : 0U; }
uint32_t am_app_committed_code_epoch(const AmApp *app) { return app ? app->committed_code_epoch : 0U; }
uint32_t am_app_committed_frame_seq(const AmApp *app)  { return app ? app->committed_frame_seq : 0U; }

/* ========================================================================= */
/* Direct Native AOT Runtime Helpers (exact I_MOB 59-bit & struct semantics) */
/* ========================================================================= */

#ifndef __wasm__
_Static_assert(sizeof(AmVal) == 8U && _Generic((AmVal)0, uint64_t: 1, default: 0) &&
               AM_TAG_MASK == 7U && AM_TAG_FIXNUM == 0 &&
               AM_I_MOB_MIN == -INT64_C(288230376151711744) &&
               AM_I_MOB_MAX == INT64_C(288230376151711743) &&
               AM_FALSE == 9U && AM_TRUE == 17U && AM_ERR_INVALID == -1 &&
               AM_ERR_OVERFLOW == -2 && AM_ERR_DIV_ZERO == -3 && AM_ERR_SHIFT == -4,
               "am_core_aot_leaf_s i59 constants");

static AmVal i59_op(AmExecCtx *ctx, int64_t op_id, AmVal a, AmVal b, AmVal c, int *err) {
    int64_t out = 0;
    int rc = (int)am_core_s_i59_op(op_id, (int64_t)a, (int64_t)b, (int64_t)c, &out);
    if (rc == AM_OK) return (AmVal)out;
    if (err != NULL) *err = rc;
    am_rt_s_ctx_fail(ctx, rc);
    return AM_NIL;
}

/* op_id: 0=+ 1=- 2=* 3=/ 4=% 5=shl 6=shr-a 7=shr-l 8=and 9=or 10=xor 11=< 12=<= 13=> 14=>= 15=min 16=max 17=abs. The
 * leaf's 18 is the clamp and -1 is none. */
AmVal am_rt_i59_op(AmExecCtx *ctx, uint32_t op_id, AmVal av, AmVal bv, int *err) {
    return i59_op(ctx, op_id < 18U ? (int64_t)op_id : -1, av, bv, 0, err);
}

AmVal am_rt_i59_clamp(AmExecCtx *ctx, AmVal xv, AmVal lov, AmVal hiv, int *err) { return i59_op(ctx, 18, xv, lov, hiv, err); }
#endif

AmVal am_rt_struct_pred(AmExecCtx *ctx, AmVal obj, uint32_t expected_tag, int *err) {
    (void)err;
    const AmStructObj *so = (const AmStructObj *)am_rt_s_val_obj(ctx, obj, AM_TAG_STRUCT);
    return am_val_from_bool(so != NULL && so->type_tag == expected_tag);
}
