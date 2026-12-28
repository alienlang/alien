/*
 * ext/touch/core/am_runtime.c -- AlienTouch core runtime (TOUCH 3, 4.3):
 * slab allocation, owner-thread + atomic busy admission, engine dispatch
 * (AMBC VM or AOT vtable), AMEV event admission, transitive two-space GC
 * (state_nursery[2] + old_gen[2]), and the dual-epoch transactional FSM
 *
 *     IDLE -> MEASURE_PENDING(token, round, measure_env_gen)
 *          -> PATCH_PENDING(token) -> commit / abort -> IDLE
 *
 * GC model (side forwarding tables, every source space stays read-only):
 *  - Minor step: Cheney evacuation of the staged State from the frame arena,
 *    the committed nursery and the code string arenas into
 *    nursery[1 - state_active]. Objects with age >= 4 or AM_OBJ_FLAG_FROZEN
 *    are promoted together with their full transitive closure above the
 *    saved old_gen[old_active] watermark (restored verbatim on abort / OOM).
 *    Each source object has at most one nursery copy and one old-gen copy,
 *    so old-gen copies only ever reference old-gen copies.
 *  - Major step (old_gen[old_active] > 80% after the minor attempt, or the
 *    minor attempt ran out of space): the minor result is discarded and the
 *    graph is re-evacuated with every reachable committed old-gen object
 *    copied into old_gen[1 - old_active]; fails closed with AM_ERR_OOM when
 *    the compacted space still exceeds 80%. compacted => state_changed.
 *
 * Freestanding: no libc headers unless AM_HOST_ALLOC (hosted calloc/free
 * default allocator) is enabled.
 */
#if defined(AM_NATIVE_OUTLINE_HELPERS) && !defined(__wasm__)
#define AM_NATIVE_OUTLINE_IMPL
#endif
#include "am_runtime.h"
#include <stdatomic.h>

/* Resize admission in lib/touch/am_core_leaf_s.aln and the turn fields it writes; am_codec.c pins AmEvRec. */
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
#undef TURN
#undef APP
#undef AT
#undef WORD
#undef I32
#undef U32

#if defined(__aarch64__) || defined(_M_ARM64) || defined(__x86_64__)
_Static_assert(offsetof(AmExecCtx, arena) == 8U, "AmExecCtx.arena offset changed (sync aot_arm64_stubs.aln)");
_Static_assert(offsetof(AmExecCtx, spaces) == 16U, "AmExecCtx.spaces offset changed (sync aot_arm64_stubs.aln)");
_Static_assert(offsetof(AmExecCtx, nspaces) == 80U, "AmExecCtx.nspaces offset changed (sync aot_arm64_stubs.aln)");
_Static_assert(offsetof(AmExecCtx, depth) == 84U, "AmExecCtx.depth offset changed (sync aot_arm64_mir.aln)");
_Static_assert(offsetof(AmExecCtx, fuel) == 88U, "AmExecCtx.fuel offset changed (sync aot_arm64_mir.aln)");
_Static_assert(offsetof(AmExecCtx, work) == 96U, "AmExecCtx.work offset changed (sync aot_arm64_stubs.aln)");
_Static_assert(offsetof(AmExecCtx, trap) == 108U, "AmExecCtx.trap offset changed (sync aot_arm64_mir.aln)");
_Static_assert(offsetof(AmArena, base) == 0U, "AmArena.base offset changed (sync aot_arm64_stubs.aln)");
_Static_assert(offsetof(AmArena, cap) == 8U, "AmArena.cap offset changed (sync aot_arm64_stubs.aln)");
_Static_assert(offsetof(AmArena, used) == 16U, "AmArena.used offset changed (sync aot_arm64_stubs.aln)");
_Static_assert(offsetof(AmArena, arena_id) == 24U, "AmArena.arena_id offset changed (sync aot_arm64_stubs.aln)");
#endif

#if !defined(AM_HOST_ALLOC) && !defined(AM_NO_HOST_ALLOC) && defined(__STDC_HOSTED__) && (!defined(__wasm__) || defined(__EMSCRIPTEN__))
#if __STDC_HOSTED__
#define AM_HOST_ALLOC 1
#endif
#endif

#ifdef AM_HOST_ALLOC
#include <stdlib.h>
#endif

/* AOT-only build flag that collapses the slab plan and the engine dispatch
 * tables to the AOT subset. Set by ALIEN_TOUCH_AOT_ONLY (native hosts) or by
 * AM_WASM_AOT_ONLY (ext/touch/web/am_wasm_aot_exports.c). The combined macro
 * keeps the rest of this file from depending on a specific host flag. */
#if defined(ALIEN_TOUCH_AOT_ONLY) || defined(AM_WASM_AOT_ONLY)
#define AM_RT_AOT_ONLY 1
#endif

#if defined(AM_WASM_AOT_ONLY)
/* Direct Wasm32 app-module imports (defined in am_wasm_aot_exports.c) let
 * am_engine_* call the AOT entrypoints directly without an indirect-call
 * function table or 4 trampoline wrappers. */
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
/* Thread identity and pluggable slab allocator                              */
/* ========================================================================= */

#if defined(__wasm__) && !defined(__wasm_atomics__)
uintptr_t am_current_tid(void) {
    return (uintptr_t)1U;
}
#else
static _Thread_local uint8_t am_tid_anchor;

uintptr_t am_current_tid(void) {
    return (uintptr_t)(void *)&am_tid_anchor;
}
#endif

#ifdef AM_HOST_ALLOC
static void *am_host_calloc(size_t bytes) { return calloc(1, bytes); }
static void  am_host_free(void *p) { free(p); }
#define AM_DEFAULT_ALLOC am_host_calloc
#define AM_DEFAULT_FREE  am_host_free
#else
#define AM_DEFAULT_ALLOC NULL
#define AM_DEFAULT_FREE  NULL
#endif

static const AmAllocFn g_alloc_fn = AM_DEFAULT_ALLOC;
static const AmFreeFn  g_free_fn = AM_DEFAULT_FREE;

/* ========================================================================= */
/* Slab tier presets and validation (feat-compact-slab)                      */
/*                                                                           */
/* Four self-contained freestanding presets:                                 */
/*   AM_SLAB_WIDGET   <1 MiB   widgets, App Clips, and wasm32 embeds         */
/*   AM_SLAB_COMPACT  <4 MiB   simple control-surface apps (counter, forms)  */
/*   AM_SLAB_FEED     <8 MiB   virtualized feeds up to 2^24 logical rows     */
/*   AM_SLAB_MAX     ~114 MiB  historical worst-case (matches am_app_required_bytes) */
/*                                                                           */
/* Every field MUST respect am_slab_config_valid(): non-zero, <= historical  */
/* protocol worst-case, mcache_slots a power of two, max_entries < slots.    */
/* ========================================================================= */

/* Historical worst-case: identical to the compile-time constants used by the
 * pre-compact-slab am_app_required_bytes() and am_app_create() paths, so any
 * host that passes &AM_SLAB_MAX is byte-for-byte compatible with the legacy
 * 120 MiB slab plan. Do NOT change these without bumping the derived caches. */
const AmSlabConfig AM_SLAB_MAX = {
    .frame_arena_bytes       = AM_FRAME_ARENA_BYTES,
    .state_nursery_bytes     = AM_STATE_NURSERY_BYTES,
    .old_gen_bytes           = AM_OLD_GEN_BYTES,
    .layout_scratch_bytes    = AM_LAYOUT_SCRATCH_BYTES,
    .patch_buf_bytes         = AM_PATCH_BUF_BYTES,
    .effect_buf_bytes        = AM_EFFECT_BUF_BYTES,
    .tree_snapshot_bytes     = AM_TREE_SNAPSHOT_BYTES,
    .mmq_buf_bytes           = AM_MMQ_BUF_BYTES,
    .mcache_slots            = AM_MCACHE_SLOTS,
    .mcache_max_entries      = AM_MCACHE_MAX_ENTRIES,
    .mcache_pool_bytes       = AM_MCACHE_POOL_BYTES,
    .reload_amst_bytes       = AM_RELOAD_AMST_BYTES,
    .bc_max_bytes            = AM_BC_MAX_BYTES,
    .bc_max_consts           = AM_BC_MAX_CONSTS,
    .bc_max_strs             = AM_BC_MAX_STRS,
    .code_str_arena_bytes    = AM_CODE_STR_ARENA_BYTES,
    .bc_verify_scratch_bytes = AM_BC_VERIFY_SCRATCH,
};

/* WIDGET tier: frozen <1 MiB preset (ALIEN-UI-DESIGN sec. 3.1) sized for embedded
 * web islands, SDUI widgets, and App Clips (908,096 B LP64 release / 940,864 B
 * LP64 dev; 22/23 fresh-instance wasm32 pages with 256 KiB stack). Passes the
 * full counter.ambc Wave 1B suite with byte-identical AMBP output. */
const AmSlabConfig AM_SLAB_WIDGET = {
    .frame_arena_bytes       = 32U   * 1024U,
    .state_nursery_bytes     = 16U   * 1024U,
    .old_gen_bytes           = 32U   * 1024U,
    .layout_scratch_bytes    = 32U   * 1024U,
    .patch_buf_bytes         = 32U   * 1024U,
    .effect_buf_bytes        = 12U   * 1024U,
    .tree_snapshot_bytes     = 24U   * 1024U, /* 8-byte aligned */
    .mmq_buf_bytes           = 16U   * 1024U,
    .mcache_slots            = 128U,          /* power of two */
    .mcache_max_entries      = 64U,           /* < mcache_slots */
    .mcache_pool_bytes       = 16U   * 1024U,
    .reload_amst_bytes       = 32U   * 1024U, /* ignored in RELEASE */
    .bc_max_bytes            = 32U   * 1024U,
    .bc_max_consts           = 512U,
    .bc_max_strs             = 512U,
    .code_str_arena_bytes    = 32U   * 1024U,
    .bc_verify_scratch_bytes = 4U    * 1024U,
};

/* COMPACT tier: targeted at zero-list / low-widget control surfaces. Sized to
 * stay <4 MiB while still passing the full counter.ambc Wave 1B suite with
 * identical AMBP output. */
const AmSlabConfig AM_SLAB_COMPACT = {
    .frame_arena_bytes       = 128U  * 1024U,
    .state_nursery_bytes     = 64U   * 1024U,
    .old_gen_bytes           = 128U  * 1024U,
    .layout_scratch_bytes    = 128U  * 1024U,
    .patch_buf_bytes         = 64U   * 1024U,
    .effect_buf_bytes        = 16U   * 1024U,
    .tree_snapshot_bytes     = 96U   * 1024U,
    .mmq_buf_bytes           = 64U   * 1024U,
    .mcache_slots            = 512U,
    .mcache_max_entries      = 256U,
    .mcache_pool_bytes       = 64U   * 1024U,
    .reload_amst_bytes       = 128U  * 1024U,
    .bc_max_bytes            = 128U  * 1024U,
    .bc_max_consts           = 2048U,
    .bc_max_strs             = 2048U,
    .code_str_arena_bytes    = 256U  * 1024U,
    .bc_verify_scratch_bytes = 32U   * 1024U,
};

/* FEED tier: targeted at virtualized lists up to AM_MAX_LAZY_TOTAL (2^24).
 * The tree only ever materializes the visible window + overscan (<=
 * AM_MAX_LAZY_ROWS = 256 rows), so tree_snapshot and old_gen budgets scale
 * with VISIBLE rows, not total rows; 384 KiB of tree_snapshot holds ~2,600
 * AmTNode records with props/binds, comfortably above the 256-row ceiling
 * even with deep per-row sub-trees. Sized to stay <8 MiB on the 10,000-row
 * pulse_feed fixture with identical AMBP output. */
const AmSlabConfig AM_SLAB_FEED = {
    .frame_arena_bytes       = 256U  * 1024U,
    .state_nursery_bytes     = 256U  * 1024U,
    .old_gen_bytes           = 512U  * 1024U,
    .layout_scratch_bytes    = 384U  * 1024U,
    .patch_buf_bytes         = 192U  * 1024U,
    .effect_buf_bytes        = 32U   * 1024U,
    .tree_snapshot_bytes     = 384U  * 1024U,
    .mmq_buf_bytes           = 128U  * 1024U,
    .mcache_slots            = 2048U,
    .mcache_max_entries      = 1024U,
    .mcache_pool_bytes       = 128U  * 1024U,
    .reload_amst_bytes       = 384U  * 1024U,
    .bc_max_bytes            = 256U  * 1024U,
    .bc_max_consts           = 4096U,
    .bc_max_strs             = 4096U,
    .code_str_arena_bytes    = 256U  * 1024U,
    .bc_verify_scratch_bytes = 32U   * 1024U,
};

static inline bool am_u32_in(uint32_t v, uint32_t lo, uint32_t hi) { return v >= lo && v <= hi; }

bool am_slab_config_valid(const AmSlabConfig *cfg) {
    if (cfg == NULL) return false;
    return am_u32_in(cfg->frame_arena_bytes, 1U, AM_FRAME_ARENA_BYTES) &&
           am_u32_in(cfg->state_nursery_bytes, 1U, AM_STATE_NURSERY_BYTES) &&
           am_u32_in(cfg->old_gen_bytes, 1U, AM_OLD_GEN_BYTES) &&
           am_u32_in(cfg->layout_scratch_bytes, 1U, AM_LAYOUT_SCRATCH_BYTES) &&
           am_u32_in(cfg->patch_buf_bytes, AM_AMBP_HDR_SIZE, AM_PATCH_BUF_BYTES) &&
           am_u32_in(cfg->effect_buf_bytes, AM_AMEF_HDR_SIZE, AM_EFFECT_BUF_BYTES) &&
           am_u32_in(cfg->tree_snapshot_bytes, 64U + (uint32_t)sizeof(AmTNode), AM_TREE_SNAPSHOT_BYTES) &&
           (cfg->tree_snapshot_bytes & 7U) == 0U &&
           am_u32_in(cfg->mmq_buf_bytes, AM_AMMQ_HDR_SIZE + 20U, AM_MMQ_BUF_BYTES) &&
           am_u32_in(cfg->mcache_slots, 1U, AM_MCACHE_SLOTS) &&
           (cfg->mcache_slots & (cfg->mcache_slots - 1U)) == 0U &&
           cfg->mcache_max_entries != 0U && cfg->mcache_max_entries < cfg->mcache_slots &&
           am_u32_in(cfg->mcache_pool_bytes, 1U, AM_MCACHE_POOL_BYTES) &&
#ifndef ALIEN_TOUCH_RELEASE
           am_u32_in(cfg->reload_amst_bytes, 1U, AM_RELOAD_AMST_BYTES) &&
#endif
           am_u32_in(cfg->bc_max_bytes, (uint32_t)AM_AMBC_HDR_SIZE + AM_BC_SHA256_BYTES, AM_BC_MAX_BYTES) &&
           am_u32_in(cfg->bc_max_consts, 1U, AM_BC_MAX_CONSTS) &&
           am_u32_in(cfg->bc_max_strs, 1U, AM_BC_MAX_STRS) &&
           am_u32_in(cfg->code_str_arena_bytes, 1U, AM_CODE_STR_ARENA_BYTES) &&
           am_u32_in(cfg->bc_verify_scratch_bytes, 1U, AM_BC_VERIFY_SCRATCH);
}

#include "am_rt_slab.h"

/* ========================================================================= */
/* Admission guards                                                          */
/* ========================================================================= */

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

/* ========================================================================= */
/* Execution context and engine dispatch                                     */
/*                                                                           */
/* INVARIANT (Opus M-5): every engine entrypoint (am_engine_init / update /  */
/* view / render_row / migrate) runs with ctx->arena == &app->frame, so the  */
/* AMBC VM's rt_alloc() and every AOT `am_rt_mk_*` call allocate ONLY into   */
/* the per-turn frame arena. No live engine code may allocate into a         */
/* nursery, old_gen or code str_arena: those are read-only sources for GC    */
/* evacuation (see gc_setup() below); writing into them would both relocate  */
/* the committed heap underneath live AmVal pointers AND silently defeat the */
/* two-space transactional GC's rollback guarantee. am_ctx_setup() and       */
/* ctx_use_staged() are the ONLY writers that set ctx->arena, and both set   */
/* it to &app->frame; am_amst_decode_direct/amstval are called under the    */
/* same invariant from am_reload.c (see am_ctx_setup call before every       */
/* am_amst_decode_* in am_reload.c), so the frame-arena guard below is a    */
/* fail-closed defense-in-depth check for every engine dispatch.             */
/* ========================================================================= */

AM_WASM_NOINLINE static void ctx_setup_gen(AmApp *app, AmExecCtx *ctx, AmCodeSlot *slot,
                                           uint32_t sn, uint32_t so) {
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

/* Fail-closed check: every engine entrypoint MUST see ctx->arena set to the
 * per-turn frame arena. An external caller that somehow re-pointed ctx->arena
 * at a nursery / old / code arena (none exist in-tree today) would cause
 * rt_alloc and am_rt_mk_* to clobber the committed heap underneath live
 * AmVal pointers. Returns AM_ERR_INVALID without executing any user code. */
AM_WASM_NOINLINE static int engine_frame_arena_ok(const AmApp *app, const AmExecCtx *ctx) {
    return (ctx != NULL && ctx->arena == &app->frame &&
            ctx->arena->arena_id == AM_ARENA_FRAME) ? AM_OK : AM_ERR_INVALID;
}

/* Post-staging spaces: frame + staged nursery / old space + staged code. */
static void ctx_use_staged(AmApp *app) {
    AmTurn *t = &app->turn;
    uint32_t sn = t->state_changed ? 1U - app->state_active : app->state_active;
    uint32_t so = t->compacted ? 1U - app->old_active : app->old_active;
    ctx_setup_gen(app, &app->ctx, &app->code[t->staged_code_slot], sn, so);
}

static int engine_ret(AmExecCtx *ctx, int rc) {
    ctx->depth = 0;
    if (rc == AM_OK && ctx->trap != 0) return ctx->trap;
    if (rc > 0) return AM_ERR_INVALID;
    return rc;
}

bool am_engine_has_render_row(const AmCodeSlot *slot) {
    if (!slot->loaded) return false;
#if defined(AM_WASM_AOT_ONLY)
    return slot->aot_has_render_row;
#else
    if (slot->is_aot) return slot->aot->fn_render_row != NULL;
    return slot->hdr.entry_render_row != AM_BC_ENTRY_ABSENT;
#endif
}

AM_WASM_NOINLINE static int engine_prep(const AmApp *app, const AmCodeSlot *slot, AmVal *out) {
    if (!slot->loaded) return AM_ERR_INVALID;
    *out = AM_NIL;
    return engine_frame_arena_ok(app, &app->ctx);
}

int am_engine_init(AmApp *app, AmCodeSlot *slot, AmVal *out) {
    int fa = engine_prep(app, slot, out);
    if (fa != AM_OK) return fa;
    AmExecCtx *ctx = &app->ctx;
#if defined(AM_WASM_AOT_ONLY)
    return engine_ret(ctx, am_aot_app_init(ctx, out));
#else
    if (slot->is_aot) return engine_ret(ctx, slot->aot->fn_init(ctx, out));
#ifdef AM_RT_AOT_ONLY
    return AM_ERR_INVALID;
#else
    return engine_ret(ctx, am_vm_invoke(app, slot, ctx, slot->hdr.entry_init, NULL, 0, out));
#endif
#endif
}

int am_engine_update(AmApp *app, AmCodeSlot *slot, AmVal state, AmVal ev, AmVal *out) {
    int fa = engine_prep(app, slot, out);
    if (fa != AM_OK) return fa;
    AmExecCtx *ctx = &app->ctx;
#if defined(AM_WASM_AOT_ONLY)
    return engine_ret(ctx, am_aot_app_update(ctx, state, ev, out));
#else
    if (slot->is_aot) return engine_ret(ctx, slot->aot->fn_update(ctx, state, ev, out));
#ifdef AM_RT_AOT_ONLY
    (void)state; (void)ev;
    return AM_ERR_INVALID;
#else
    AmVal args[2] = { state, ev };
    return engine_ret(ctx, am_vm_invoke(app, slot, ctx, slot->hdr.entry_update, args, 2, out));
#endif
#endif
}

int am_engine_view(AmApp *app, AmCodeSlot *slot, AmVal state, AmVal *out) {
    int fa = engine_prep(app, slot, out);
    if (fa != AM_OK) return fa;
    AmExecCtx *ctx = &app->ctx;
#if defined(AM_WASM_AOT_ONLY)
    return engine_ret(ctx, am_aot_app_view(ctx, state, out));
#else
    if (slot->is_aot) return engine_ret(ctx, slot->aot->fn_view(ctx, state, out));
#ifdef AM_RT_AOT_ONLY
    (void)state;
    return AM_ERR_INVALID;
#else
    AmVal args[1] = { state };
    return engine_ret(ctx, am_vm_invoke(app, slot, ctx, slot->hdr.entry_view, args, 1, out));
#endif
#endif
}

int am_engine_render_row(AmApp *app, AmCodeSlot *slot, AmVal state, uint32_t list_id,
                         uint32_t idx, AmVal *out) {
    if (!am_engine_has_render_row(slot)) return AM_ERR_NO_ROW_RENDERER;
    int fa = engine_prep(app, slot, out);
    if (fa != AM_OK) return fa;
    AmExecCtx *ctx = &app->ctx;
    int rc;
#if defined(AM_WASM_AOT_ONLY)
    rc = engine_ret(ctx, am_aot_app_render_row(ctx, state, (int64_t)list_id, (int64_t)idx, out));
#else
    if (slot->is_aot) {
        rc = engine_ret(ctx, slot->aot->fn_render_row(ctx, state, (int64_t)list_id, (int64_t)idx, out));
    } else {
#ifdef AM_RT_AOT_ONLY
        (void)state; (void)list_id; (void)idx;
        return AM_ERR_INVALID;
#else
        AmVal args[3] = { state, am_val_from_i59((int64_t)list_id), am_val_from_i59((int64_t)idx) };
        rc = engine_ret(ctx, am_vm_invoke(app, slot, ctx, slot->hdr.entry_render_row, args, 3, out));
#endif
    }
#endif
    if (rc == AM_OK && am_val_tag(*out) != AM_TAG_VNODE) rc = AM_ERR_INVALID;
    return rc;
}

int am_engine_migrate(AmApp *app, AmCodeSlot *slot, AmVal amst, AmVal hex, AmVal *out) {
    int fa = engine_prep(app, slot, out);
    if (fa != AM_OK) return fa;
    AmExecCtx *ctx = &app->ctx;
    if (slot->is_aot) {
        if (slot->aot->fn_migrate == NULL) return AM_ERR_SCHEMA_MISMATCH;
        return engine_ret(ctx, slot->aot->fn_migrate(ctx, amst, hex, out));
    }
#ifdef AM_RT_AOT_ONLY
    (void)amst; (void)hex;
    return AM_ERR_INVALID;
#else
    if (slot->hdr.entry_migrate == AM_BC_ENTRY_ABSENT) return AM_ERR_SCHEMA_MISMATCH;
    AmVal args[2] = { amst, hex };
    return engine_ret(ctx, am_vm_invoke(app, slot, ctx, slot->hdr.entry_migrate, args, 2, out));
#endif
}

#include "am_rt_gc.h"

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
    am_arena_reset(&app->frame); am_arena_reset(&app->scratch);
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
    if (t->compacted) am_arena_reset(&app->old_gen[1U - app->old_active]);
    am_arena_reset(&app->nursery[1U - app->state_active]);
    am_arena_reset(&app->frame); am_arena_reset(&app->scratch);
    if (t->staged_code_slot != app->code_active) app->code[t->staged_code_slot].loaded = false;
    app->mreq_count = 0; app->mmq_len = 0; app->ctx.depth = 0;
    (void)am_core_s_turn_finish(AM_COMMITTED(app), AM_TURN_VIEW(t));
}

static void env_clear(AmPatchEnvelope *p, AmMeasureEnvelope *m) {
    if (p != NULL) am_memset(p, 0, sizeof(*p));
    if (m != NULL) am_memset(m, 0, sizeof(*m));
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

/* The whole slab, which starts with the app. */
#define AM_SLAB(app) (uint8_t *)(app), (int64_t)(app)->slab_bytes

/* Write the header of an incremental patch, which slab tiers always have room for. */
static void patch_header(AmApp *app, uint32_t epoch, uint32_t seq, uint32_t ops) {
    (void)am_rec_s_header(AM_SLAB(app), app->patch_buf - (uint8_t *)app, 0, epoch, seq, ops);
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
    am_arena_reset(&app->scratch);
    int rc = (int)am_rec_s_run(AM_SLAB(app), &r.base);
    if (full != 2U) app->ctx.work = r.work;
    if (rc == AM_ERR_FUEL) return am_ctx_fail(&app->ctx, rc);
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
    am_arena_reset(&app->frame);
    return turn_stage_patch(app, (uint32_t)len, out_patch);
}

/* am_turn_begin has staged the committed state, which stands unless the caller brings a new one. */
int am_turn_view_and_pipeline(AmApp *app, AmVal new_state, bool state_changed,
                              AmPatchEnvelope *out_patch, AmMeasureEnvelope *out_measure) {
    AmTurn *t = &app->turn;
    int rc;
    if (state_changed) {
        rc = am_gc_stage_state(app, new_state, &t->staged_state);
        if (rc != AM_OK) {
            am_turn_rollback(app);
            return rc;
        }
    }
    ctx_use_staged(app);
    rc = am_engine_view(app, &app->code[t->staged_code_slot], t->staged_state, &t->view_root);
    if (rc != AM_OK) {
        am_turn_rollback(app);
        return rc;
    }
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
    AmTurn *t = &app->turn;
    int rc = (int)am_core_s_vp_admit(AM_TURN_ENV(t), AM_ENV_BYTES, AM_EVENT_VIEW(vp), AM_EVENT_VIEW(in), app->has_tree);
    if (rc == AM_OK) t->fast_scroll_state = 1U;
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
    AmStructObj *so = (AmStructObj *)am_val_obj(ctx, e, AM_TAG_STRUCT);
    if (so == NULL || (so->type_tag >> 16) != AM_EFFECT_TYPE_ID || so->field_count != 1U) return AM_ERR_INVALID;
    uint32_t kind = so->type_tag & 0xFFFFU, cap = kind - 1U < 6U ? 1U << (kind - 1U) : 0U;
    if ((am_profile_cap_mask((uint32_t)app->profile) & cap) == 0U) return AM_ERR_INVALID;
    if ((slot->cap_mask & cap) == 0U || (app->host_policy_mask & cap) == 0U) return AM_ERR_CAP_DENIED;
    const uint8_t *s; uint32_t l;
    if (!am_val_get_str(ctx, am_struct_fields(so)[0], &s, &l) || l > AM_STR_MAX_BYTES) return AM_ERR_INVALID;
    if (kind == AM_EFF_NATIVE) {
        int frc = am_eff_native_validate_payload(s, l);
        if (frc != AM_OK) return frc;
    }
    bool tracks = (cap & (AM_CAP_TIMER | AM_CAP_NET | AM_CAP_STORAGE | AM_CAP_NATIVE)) != 0U;
    if (t->staged_next_effect_id >= AM_ROLLOVER_LIMIT || t->staged_next_effect_id == 0U ||
        (tracks && t->pending_async_count >= AM_PENDING_ASYNC_MAX)) return AM_ERR_EFFECT_CAP;
    if (app->profile == AM_PROFILE_UI_V1 && (t->ef.len > t->ef.cap || 8U + l > t->ef.cap - t->ef.len))
        return AM_ERR_OOM;
    uint32_t id = t->staged_next_effect_id;
    int rc = am_amef_add(&t->ef, id, (uint8_t)kind, s, l);
    if (rc != AM_OK) return rc;
    if (tracks) {
        AmAsyncSlot *ps = &t->pending_async[t->pending_async_count++];
        am_memset(ps, 0, sizeof(*ps));
        ps->kind = (uint8_t)(kind == AM_EFF_TIMER ? AM_EV_TIMER : AM_EV_EFFECT_RESULT);
        ps->id = id;
    }
    t->staged_next_effect_id += 1U; t->effect_count += 1U;
    return AM_OK;
}

static int collect_effects(AmApp *app, AmVal effs) {
    AmExecCtx *ctx = &app->ctx;
    if (effs == AM_NIL) return AM_OK;
    AmVal *el;
    uint32_t n;
    if (am_val_get_vec(ctx, effs, &el, &n)) {
        for (uint32_t i = 0; i < n; ++i) {
            int rc = add_effect(app, el[i]);
            if (rc != AM_OK) return rc;
        }
        return AM_OK;
    }
    AmVal cur = effs;
    while (cur != AM_NIL) {
        AmPairObj *p = (AmPairObj *)am_val_obj(ctx, cur, AM_TAG_PAIR);
        if (p == NULL) return AM_ERR_INVALID;
        int rc = add_effect(app, p->car);
        if (rc != AM_OK) return rc;
        cur = p->cdr;
    }
    return AM_OK;
}

int am_ev_to_val(AmExecCtx *ctx, const AmEvRec *r, AmVal *out) {
    int err = 0;
    AmVal f[AM_EVENT_FIELD_COUNT];
    f[0] = am_val_from_i59((int64_t)r->target_node_id);
    f[1] = am_val_from_i59((int64_t)r->handler_id);
    f[2] = am_val_from_i59(r->arg0);
    f[3] = am_val_from_i59((int64_t)r->arg1_u);
    f[4] = am_val_from_i59((int64_t)r->arg2);
    f[5] = am_val_from_i59((int64_t)r->arg3_u);
    f[6] = am_val_from_i59((int64_t)r->arg4_u);
    f[7] = AM_NIL;
    if (r->kind == AM_EV_TEXT_CHANGE || r->kind == AM_EV_EFFECT_RESULT ||
        r->kind == AM_EV_DEEP_LINK || r->kind == AM_EV_NATIVE_EVENT) {
        f[7] = am_rt_mk_str(ctx, r->str, r->str_len, &err);
        if (err != 0) return err;
    }
    *out = am_rt_mk_struct(ctx, am_struct_tag(AM_EVENT_TYPE_ID, r->kind), f, AM_EVENT_FIELD_COUNT, &err);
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
    AmVal ev = AM_NIL;
    int rc = am_ev_to_val(ctx, r, &ev);
    if (rc != AM_OK) return rc;
    AmVal res;
    rc = am_engine_update(app, slot, *state, ev, &res);
    if (rc != AM_OK) return rc;
    AmPairObj *pr = (AmPairObj *)am_val_obj(ctx, res, AM_TAG_PAIR);
    if (pr == NULL) return AM_ERR_INVALID;
    AmVal ns = pr->car;
    rc = collect_effects(app, pr->cdr);
    if (rc != AM_OK) return rc;
    rc = am_state_conforms(ctx, ns, slot->desc, slot->desc_len);
    if (rc != AM_OK) return rc;
    if (r->kind == AM_EV_SCROLL && ns == *state && t->effect_count == prev_effects) {
        t->fast_scroll_state = prev_fast;
    }
    *state = ns;
    return AM_OK;
}

/* True iff (kind, id) is in the COMMITTED pending_async table, i.e. the
 * effect was issued by an earlier, committed turn and delivered to the host
 * before the current batch began. Effects emitted inside the current turn
 * live only in the staged table and are not completable yet. */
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

static uint32_t nidx_hash(uint32_t id, uint32_t mask) {
    return (id * 2654435761U) & mask;
}

uint32_t *am_alloc_ht32(AmArena *s, uint32_t n, uint32_t *out_cap) {
    uint32_t cap = (uint32_t)am_core_s_table_cap(n, 8);
    *out_cap = cap;
    /* No table for a refused count (cap 0), or on 32-bit targets when its byte size would wrap. */
    if (cap - 1U >= (uint32_t)(SIZE_MAX / sizeof(uint32_t))) return NULL;
    size_t bytes = sizeof(uint32_t) * (size_t)cap;
    uint32_t *ht = (uint32_t *)am_arena_alloc_raw(s, bytes);
    if (ht != NULL) am_memset(ht, 0, bytes);
    return ht;
}

/* Index the committed tree's lists by list_id in scratch. No tree or list, no table. */
int am_index_old_lists(AmApp *app, uint8_t *ob, uint32_t **ht, uint32_t *cap) {
    *cap = 0; *ht = NULL;
    if (ob == NULL) return AM_OK;
    AmTNode *on = am_tree_nodes(ob);
    uint32_t n = am_tree_hdr(ob)->node_count, lists = 0;
    for (uint32_t i = 0; i < n; ++i) lists += on[i].kind == AM_VIEW_LAZY_LIST;
    if (lists == 0U) return AM_OK;
    if ((*ht = am_alloc_ht32(&app->scratch, lists, cap)) == NULL) return AM_ERR_OOM;
    uint32_t mask = *cap - 1U;
    for (uint32_t i = 0; i < n; ++i) {
        if (on[i].kind != AM_VIEW_LAZY_LIST) continue;
        uint32_t s = nidx_hash(on[i].list_id, mask);
        while ((*ht)[s] != 0U) s = (s + 1U) & mask;
        (*ht)[s] = i + 1U;
    }
    return AM_OK;
}

uint32_t am_old_list(uint8_t *ob, const uint32_t *ht, uint32_t cap, uint32_t list_id) {
    if (cap == 0U) return 0;
    uint32_t s = nidx_hash(list_id, cap - 1U);
    for (uint32_t p = 0; p < cap; ++p) {
        uint32_t v = ht[(s + p) & (cap - 1U)];
        if (v == 0U) return 0;
        if (am_tree_nodes(ob)[v - 1U].list_id == list_id) return v;
    }
    return 0;
}

static int nidx_build(AmApp *app, NodeIdx *ix) {
    ix->tb = app->tree_buf[app->tree_active];
    AmTreeHdr *h = am_tree_hdr(ix->tb);
    AmTNode *nodes = am_tree_nodes(ix->tb);
    ix->ht = am_alloc_ht32(&app->scratch, h->node_count, &ix->cap);
    if (ix->ht == NULL) return AM_ERR_OOM;
    uint32_t cap = ix->cap;
    for (uint32_t i = 0; i < h->node_count; ++i) {
        uint32_t s = nidx_hash(nodes[i].node_id, cap - 1U);
        while (ix->ht[s] != 0U) s = (s + 1U) & (cap - 1U);
        ix->ht[s] = i + 1U;
    }
    ix->built = true;
    return AM_OK;
}

static const AmTNode *nidx_find(const NodeIdx *ix, uint32_t node_id) {
    if (node_id == 0U) return NULL;
    AmTNode *nodes = am_tree_nodes(ix->tb);
    uint32_t s = nidx_hash(node_id, ix->cap - 1U);
    for (uint32_t p = 0; p < ix->cap; ++p) {
        uint32_t v = ix->ht[(s + p) & (ix->cap - 1U)];
        if (v == 0U) return NULL;
        if (nodes[v - 1U].node_id == node_id) return &nodes[v - 1U];
    }
    return NULL;
}

static uint32_t tnode_binding(uint8_t *tb, const AmTNode *n, uint8_t kind) {
    const AmTBind *b = am_tree_binds(tb, n);
    for (uint32_t i = 0; i < n->bind_count; ++i) {
        if (b[i].ev_kind == kind) return b[i].handler_id;
    }
    return 0;
}

static uint32_t staged_key(const AmApp *app, int kind, uint32_t idx) {
    return kind == 0 ? app->staged_scroll[idx].list_id
         : (kind == 1 ? app->staged_sv[idx].old_node_id : app->staged_edit[idx].old_node_id);
}

static uint32_t staged_probe(const AmApp *app, const uint32_t *ht, uint32_t cap, int kind, uint32_t key) {
    uint32_t mask = cap - 1U, s = nidx_hash(key, mask);
    while (ht[s] != 0U && staged_key(app, kind, ht[s] - 1U) != key) s = (s + 1U) & mask;
    return s;
}

uint32_t *am_staged_ht_slot(AmApp *app, uint32_t **htp, uint32_t cap, int kind, uint32_t key) {
    uint32_t *ht = *htp;
    if (ht == NULL) {
        uint32_t dummy = 0U;
        ht = am_alloc_ht32(&app->scratch, cap >> 1, &dummy);
        if (ht == NULL) return NULL;
        *htp = ht;
    }
    return &ht[staged_probe(app, ht, cap, kind, key)];
}

int am_staged_ht_build(AmApp *app, int kind, uint32_t **out_ht, uint32_t *out_cap) {
    *out_ht = NULL; *out_cap = 0U;
    uint32_t cnt = kind == 0 ? app->turn.staged_scroll_count
                 : (kind == 1 ? app->turn.staged_sv_count : app->turn.staged_edit_count);
    if (cnt == 0U) return AM_OK;
    uint32_t cap = 0U, *ht = am_alloc_ht32(&app->scratch, cnt, &cap);
    if (ht == NULL) return AM_ERR_OOM;
    for (uint32_t k = 0; k < cnt; ++k)
        ht[staged_probe(app, ht, cap, kind, staged_key(app, kind, k))] = k + 1U;
    *out_ht = ht; *out_cap = cap;
    return AM_OK;
}

uint32_t am_staged_ht_find(const AmApp *app, const uint32_t *ht, uint32_t cap, int kind, uint32_t key) {
    return ht != NULL ? ht[staged_probe(app, ht, cap, kind, key)] : 0U;
}

static int process_ui_event(AmApp *app, NodeIdx *ix, const AmTNode *n,
                            const AmEvRec *r, bool fire, AmVal *state) {
    AmTurn *t = &app->turn;
    switch (r->kind) {
        case AM_EV_TEXT_CHANGE: {
            if (n->kind != AM_VIEW_TEXT_FIELD || !fire) return AM_OK;
            uint32_t rev = r->arg1_u;
            if (rev == 0U || rev >= AM_ROLLOVER_LIMIT || (rev & 1U) != 0U) return AM_OK;
            uint32_t *sp = am_staged_ht_slot(app, &ix->ev_ht[2], ix->ev_cap, 2, n->node_id);
            if (sp == NULL) return AM_ERR_OOM;
            uint32_t prev = *sp != 0U ? app->staged_edit[*sp - 1U].rev : n->last_host_rev;
            if (rev <= prev) return AM_OK;
            int err = 0;
            AmVal text = am_rt_mk_str(&app->ctx, r->str, r->str_len, &err);
            if (err != 0) return err;
            uint32_t idx = t->staged_edit_count++;
            AmStagedEdit *e = AM_AT(&app->staged_edit[idx]);
            e->field_id = n->field_id; e->old_node_id = n->node_id; e->rev = rev; e->text = text;
            *sp = idx + 1U;
            AmTextRevReceipt *tr = AM_AT(&app->text_revs[t->text_rev_count++]);
            tr->field_id = n->field_id; tr->rev = rev;
            break;
        }
        case AM_EV_SCROLL:
            if (n->kind == AM_VIEW_LAZY_LIST) {
                if (r->arg4_u != n->scroll_gen) return AM_OK;
                uint32_t *sp = am_staged_ht_slot(app, &ix->ev_ht[0], ix->ev_cap, 0, n->list_id);
                if (sp == NULL) return AM_ERR_OOM;
                AmStagedScroll *ss = *sp != 0U ? AM_AT(&app->staged_scroll[*sp - 1U]) : NULL;
                if (r->aux_seq <= (ss != NULL ? ss->sample_seq : n->last_sample_seq)) return AM_OK;
                if (ss == NULL) { uint32_t idx = t->staged_scroll_count++; ss = AM_AT(&app->staged_scroll[idx]); *sp = idx + 1U; }
                ss->list_id = n->list_id; ss->scroll_y = r->arg0; ss->velocity = r->arg2;
                ss->sample_seq = r->aux_seq; ss->origin_gen = r->arg4_u;
                AmScrollAckReceipt *ak = AM_AT(&app->scroll_acks[t->scroll_ack_count++]);
                ak->list_id = n->list_id; ak->origin_scroll_gen = r->arg4_u; ak->sample_seq = r->aux_seq;
            } else if (n->kind == AM_VIEW_SCROLL_VIEW) {
                uint32_t *sp = am_staged_ht_slot(app, &ix->ev_ht[1], ix->ev_cap, 1, n->node_id);
                if (sp == NULL) return AM_ERR_OOM;
                AmStagedSv *sv = *sp != 0U ? AM_AT(&app->staged_sv[*sp - 1U]) : NULL;
                if (sv == NULL) { uint32_t idx = t->staged_sv_count++; sv = AM_AT(&app->staged_sv[idx]); *sp = idx + 1U; }
                sv->old_node_id = n->node_id; sv->scroll_y = r->arg0;
            } else {
                return AM_OK;
            }
            break;
        case AM_EV_REFRESH:
            if (n->kind != AM_VIEW_SCROLL_VIEW && n->kind != AM_VIEW_LAZY_LIST) return AM_OK;
            break;
        case AM_EV_NATIVE_EVENT:
            if (n->kind != AM_VIEW_NATIVE) return AM_OK;
            break;
        default: break;
    }
    return fire ? run_update(app, r, state) : AM_OK;
}

static void add_receipt(AmApp *app, const AmEvRec *r) {
    AmAsyncReceipt *rc = AM_AT(&app->consumed[app->turn.consumed_count++]);
    am_memset(rc, 0, sizeof(*rc));
    rc->kind = r->kind; rc->id = r->arg1_u;
}

static int process_event(AmApp *app, NodeIdx *ix, const AmEvRec *r, bool allow_ui, AmVal *state) {
    enum { DROP, VIEWPORT, UPDATE, COMPLETE, LOOKUP };
    switch (am_core_s_event_route(AM_COMMITTED(app), AM_EVENT_VIEW(r), allow_ui)) {
        case DROP: return AM_OK;
        case VIEWPORT: return am_viewport_admit(app, r);
        case UPDATE: return run_update(app, r, state);
        case COMPLETE: {
            AmTurn *t = &app->turn;
            if (!async_committed(app, r->kind, r->arg1_u) || !async_remove(t, r->kind, r->arg1_u)) return AM_OK;
            add_receipt(app, r);
            return run_update(app, r, state);
        }
        case LOOKUP: break;
        default: return AM_ERR_INVALID;
    }
    if (!ix->built) {
        int rc = nidx_build(app, ix);
        if (rc != AM_OK) return rc;
    }
    const AmTNode *n = nidx_find(ix, r->target_node_id);
    if (n == NULL) return AM_OK;
    uint32_t bound = tnode_binding(ix->tb, n, r->kind);
    return process_ui_event(app, ix, n, r, bound != 0U && bound == r->handler_id, state);
}

/* ========================================================================= */
/* Code loading                                                              */
/* ========================================================================= */

/* Runs init() and commits the resulting State (no patch, no tree). */
static int boot_init(AmApp *app, AmCodeSlot *slot) {
    am_turn_begin(app, AM_TK_STEP);
    AmTurn *t = &app->turn;
    AmVal st;
    int rc = am_engine_init(app, slot, &st);
    if (rc == AM_OK) rc = am_state_conforms(&app->ctx, st, slot->desc, slot->desc_len);
    if (rc == AM_OK) rc = am_gc_stage_state(app, st, &t->staged_state);
    if (rc != AM_OK) {
        am_turn_rollback(app);
        return rc;
    }
    app->state_active ^= 1U;
    app->committed_state = t->staged_state;
    if (t->compacted) app->old_active ^= 1U;
    am_arena_reset(&app->frame);
    t->token = 0;
    am_ctx_setup(app, &app->ctx, slot);
    app->stats.old_gen_used = (uint32_t)app->old_gen[app->old_active].used;
    return AM_OK;
}

int am_app_load_bytecode(AmApp *app, const uint8_t *ambc, size_t len) {
    int rc = am_app_enter(app);
    if (rc != AM_OK) return rc;
    rc = am_app_guard_turn(app);
    AmCodeSlot *slot = AM_AT(&app->code[app->code_active]);
    if (rc == AM_OK && slot->loaded) rc = AM_ERR_INVALID;
    if (rc == AM_OK && ambc == NULL) rc = AM_ERR_INVALID;
    if (rc == AM_OK) {
#ifdef AM_RT_AOT_ONLY
        (void)ambc; (void)len;
        rc = AM_ERR_CAP_DENIED;
#else
        rc = am_vm_load_slot(app, slot, ambc, len);
#endif
        if (rc == AM_OK) rc = boot_init(app, slot);
        if (rc != AM_OK) slot->loaded = false;
    }
    am_app_leave(app);
    return rc;
}

int am_app_register_aot(AmApp *app, const AmAotVTable *vt) {
    int rc = am_app_enter(app);
    if (rc != AM_OK) return rc;
    rc = am_app_guard_turn(app);
    AmCodeSlot *slot = AM_AT(&app->code[app->code_active]);
    if (rc == AM_OK && (slot->loaded || vt == NULL)) rc = AM_ERR_INVALID;
#if defined(AM_WASM_AOT_ONLY)
    if (rc == AM_OK && (vt->abi_version != 1U || vt->schema_desc == NULL)) {
        rc = AM_ERR_INVALID;
    }
#else
    if (rc == AM_OK && (vt->abi_version != 1U || vt->fn_init == NULL || vt->fn_update == NULL ||
                        vt->fn_view == NULL || vt->schema_desc == NULL)) {
        rc = AM_ERR_INVALID;
    }
#endif
    if (rc == AM_OK && (vt->cap_mask & ~am_profile_cap_mask((uint32_t)app->profile)) != 0U) {
        rc = AM_ERR_VERIFY;
    }
    if (rc == AM_OK && (vt->cap_mask & ~app->host_policy_mask) != 0U) rc = AM_ERR_CAP_DENIED;
    if (rc == AM_OK && (am_schema_check(vt->schema_desc, vt->schema_desc_len) != AM_OK
#if !defined(AM_WASM_AOT_ONLY)
                        || am_schema_hash(vt->schema_desc, vt->schema_desc_len) != vt->schema_hash
#endif
                        )) {
        rc = AM_ERR_VERIFY;
    }
    if (rc == AM_OK) {
        slot->is_aot = true;
        slot->aot_has_render_row = (vt->fn_render_row != NULL);
        slot->aot = vt;
        slot->cap_mask = vt->cap_mask;
#if !defined(AM_WASM_AOT_ONLY)
        /* The AOT-only Wasm core has no bytecode or hot reload, so it leaves the
         * header and the caller's unverified schema_hash zero, as created. */
        am_memset(&slot->hdr, 0, sizeof(slot->hdr));
        slot->hdr.entry_migrate = AM_BC_ENTRY_ABSENT;
        slot->hdr.entry_render_row = AM_BC_ENTRY_ABSENT;
        slot->schema_hash = vt->schema_hash;
#endif
        slot->desc = vt->schema_desc;
        slot->desc_len = vt->schema_desc_len;
        slot->bc_len = 0;
        am_arena_reset(&slot->str_arena);
        am_memset(slot->strs, 0, (size_t)app->cfg.bc_max_strs * sizeof(AmVal));
        slot->loaded = true;
        rc = boot_init(app, slot);
        if (rc != AM_OK) slot->loaded = false;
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
    const AmTreeHdr *h = am_tree_hdr(app->tree_buf[app->tree_active]);
    t->measure_env_gen = h->measure_env_gen;
    t->vp.w = h->vp_w; t->vp.h = h->vp_h;
    t->vp.safe_top = h->vp_safe_top; t->vp.safe_bot = h->vp_safe_bot;
    t->vp.scale = h->display_scale;
    if (h->env_off != 0U && h->env_off + (uint32_t)sizeof(AmWave3EnvBlock) <= h->cap) {
        const AmWave3EnvBlock *eb =
            (const AmWave3EnvBlock *)(const void *)(app->tree_buf[app->tree_active] + h->env_off);
        t->vp.safe_left = eb->safe_left; t->vp.safe_right = eb->safe_right; t->vp.keyboard_bot = eb->keyboard_bot;
    } else {
        t->vp.safe_left = 0; t->vp.safe_right = 0; t->vp.keyboard_bot = 0;
    }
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

/* Intra-window LazyList & ScrollView 120 Hz scroll fast path: when an unbound
 * or no-op bound scroll batch leaves state, effects, viewport, code slot, and
 * (for LAZY_LIST) the sole live list's materialized window [first_idx, end_idx)
 * unchanged, emit only the exact OP_LIST_WINDOW or 0-op header and stage an
 * in-place commit without running view(), render_row(), layout, reconcile, or
 * copying tree_buf. Byte-identical AMBP wire output and committed tree state;
 * falls back cleanly. */
AM_WASM_NOINLINE static bool try_fast_intra_window_scroll(AmApp *app, AmPatchEnvelope *op, int *out_rc) {
    AmTurn *t = &app->turn;
    uint8_t *cb = app->tree_buf[app->tree_active];
    int64_t list_idx = am_core_s_scroll_candidate(AM_TURN_VIEW(t), cb, app->cfg.tree_snapshot_bytes,
                                                  app->staged_sv[0].old_node_id,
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
            (void)am_rec_s_window(AM_SLAB(app), app->patch_buf - (uint8_t *)app + AM_AMBP_HDR_SIZE, (const uint8_t *)o - (uint8_t *)app,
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
    am_arena_reset(&app->frame);
    *out_rc = turn_stage_patch(app, len, op);
    return true;
}

static int step_inner(AmApp *app, const uint8_t *amev, size_t len, AmPatchEnvelope *op,
                      AmMeasureEnvelope *om) {
    int rc = am_app_guard_turn(app);
    if (rc != AM_OK) return rc;
    if (!app->code[app->code_active].loaded || amev == NULL) return AM_ERR_INVALID;
    AmEvHdr hdr;
    if ((rc = am_amev_decode_profile((uint32_t)app->profile, amev, len, &hdr, app->ev_recs,
                                     AM_MAX_EVENTS_PER_BATCH)) != AM_OK) return rc;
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
        NodeIdx ix = { .ev_cap = (uint32_t)am_core_s_table_cap(hdr.event_count, 16) };
        for (uint32_t i = 0; i < hdr.event_count && rc == AM_OK; ++i)
            rc = process_event(app, &ix, AM_AT(&app->ev_recs[i]), allow_ui, &state);
    }
    if (rc != AM_OK) { am_turn_rollback(app); return rc; }
    am_arena_reset(&app->scratch);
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
    if (out_patch == NULL || out_measure == NULL) {
        am_app_leave(app);
        return AM_ERR_INVALID;
    }
    env_clear(out_patch, out_measure);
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
        env_clear(out_patch, NULL);
        rc = recovery_inner(app, out_patch, false, 0, 0);
    }
    am_app_leave(app);
    return rc;
}

/* ========================================================================= */
/* Measurement resumption                                                    */
/* ========================================================================= */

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
    if (out_patch == NULL || out_measure == NULL || ammr == NULL ||
        turn_guard(app, AM_GUARD_MEASURE, token, 0) != AM_OK) {
        rc = AM_ERR_INVALID;
    } else {
        rc = measures_validate(app, token, ammr, ammr_len);
    }
    if (rc != AM_OK) { am_app_leave(app); return rc; }
    env_clear(out_patch, out_measure);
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
#ifdef AM_RT_AOT_ONLY
    const int aot_only = 1;
#else
    const int aot_only = 0;
    const uint32_t old_slot = app->code_active;
#endif
    AmTNode *n = t->tree_changed && t->fast_scroll_state >= 2U
        ? &am_tree_nodes(app->tree_buf[app->tree_active])[app->staged_scroll[0].list_id] : NULL;
    if (turn_guard(app, AM_GUARD_COMMIT, token, aot_only) != AM_OK ||
        am_core_s_turn_commit(AM_COMMITTED(app), AM_TURN_VIEW(t), (uint8_t *)n, n != NULL ? sizeof(*n) : 0U,
                              AM_READ(&app->staged_scroll[0])) != AM_OK) {
        am_app_leave(app);
        return AM_ERR_INVALID;
    }
#ifndef AM_RT_AOT_ONLY
    if (app->code_active != old_slot) app->code[old_slot].loaded = false;
#endif
    am_memcpy(AM_APP_ENV(app), AM_TURN_ENV(t), AM_ENV_BYTES);
    am_memcpy(app->pending_async, t->pending_async, (size_t)t->pending_async_count * sizeof(AmAsyncSlot));
    am_arena_reset(&app->frame);
    am_ctx_setup(app, &app->ctx, &app->code[app->code_active]);
    app->stats.old_gen_used = (uint32_t)app->old_gen[app->old_active].used;
    am_app_leave(app);
    return AM_OK;
}

int am_app_abort(AmApp *app, uint64_t token, AmAbortReason reason) {
    int rc = am_app_enter(app);
    if (rc != AM_OK) return rc;
    if (turn_guard(app, AM_GUARD_ABORT, token, (int)reason) != AM_OK) {
        am_app_leave(app);
        return AM_ERR_INVALID;
    }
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

static AmVal aot_rt_fail(AmExecCtx *ctx, int *err, int code) {
    if (err != NULL) *err = code;
    am_ctx_fail(ctx, code);
    return AM_NIL;
}

/* op_id: 0=+ 1=- 2=* 3=/ 4=% 5=shl 6=shr-a 7=shr-l 8=and 9=or 10=xor
 *        11=< 12=<= 13=> 14=>= 15=min 16=max 17=abs (18 is internal clamp) */
AmVal am_rt_i59_op(AmExecCtx *ctx, uint32_t op_id, AmVal av, AmVal bv, int *err) {
    if (op_id >= 18U) return aot_rt_fail(ctx, err, AM_ERR_INVALID);
    int64_t out = 0;
    int rc = (int)am_core_s_i59_op((int64_t)op_id, (int64_t)av, (int64_t)bv, 0, &out);
    return rc != AM_OK ? aot_rt_fail(ctx, err, rc) : (AmVal)out;
}

AmVal am_rt_i59_clamp(AmExecCtx *ctx, AmVal xv, AmVal lov, AmVal hiv, int *err) {
    int64_t out = 0;
    int rc = (int)am_core_s_i59_op(18, (int64_t)xv, (int64_t)lov, (int64_t)hiv, &out);
    return rc != AM_OK ? aot_rt_fail(ctx, err, rc) : (AmVal)out;
}
#endif

AmVal am_rt_struct_pred(AmExecCtx *ctx, AmVal obj, uint32_t expected_tag, int *err) {
    (void)err;
    if (am_val_tag(obj) != AM_TAG_STRUCT) return AM_FALSE;
    const AmStructObj *so = (const AmStructObj *)am_val_obj(ctx, obj, AM_TAG_STRUCT);
    return am_val_from_bool(so != NULL && so->type_tag == expected_tag);
}
