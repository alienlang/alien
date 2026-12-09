/*
 * ext/touch/core/am_val.h -- AmExecCtx, provenance-checked AmVal object
 * accessors, reserved runtime struct type IDs, and the MAKE_VNODE argument
 * convention shared by am_vm.c, generated AOT C11, and the C11 kernels.
 *
 * Values are only ever dereferenced after am_val_obj() has proven the
 * pointer is 8-byte aligned, lies fully inside one of the execution
 * context's registered spaces, and carries the expected kind_tag.
 */
#ifndef ALIEN_TOUCH_VAL_H
#define ALIEN_TOUCH_VAL_H

#include "am_arena.h"

#ifdef __cplusplus
extern "C" {
#endif

/* ========================================================================= */
/* Reserved runtime struct type IDs (type_tag = (type_id << 16) | ctor_id)   */
/* ========================================================================= */

/* Event value passed to update(state, ev): ctor = AmEventKind, 8 fields:
 * [target_node_id, handler_id, arg0, arg1, arg2, arg3, arg4, utf8-or-nil] */
#define AM_EVENT_TYPE_ID        0x7D00U
#define AM_EVENT_FIELD_COUNT    8U
/* Effect value built by mk-effect: ctor = AmEffectKind, 1 field: [payload] */
#define AM_EFFECT_TYPE_ID       0x7E00U
/* User schema types use type_id = named_type_index + 1 (< AM_EVENT_TYPE_ID). */
#define AM_USER_TYPE_ID_MAX     0x7000U

/* ========================================================================= */
/* MAKE_VNODE / am_rt_mk_vnode argument convention (argc 2..7, missing=nil)  */
/*   [0] kind:i59 (AmViewKind 0..11)                                         */
/*   [1] key:i59                                                             */
/*   [2] props:   nil | vec of pairs (prop_id:i59 . i59-or-str)              */
/*   [3] binds:   nil | vec of pairs (ev_kind:i59 . handler_id:i59)          */
/*   [4] children:nil | vec of vnodes (containers only)                      */
/*   [5] style:   nil | vec of 17 (legacy) or 18 (v2 layout_flags) i59      */
/*                in AmLayoutStyle field order                              */
/*   [6] extra:   nil | vec: LAZY_LIST [list_id, total_items, item_h_q4,     */
/*                base_overscan, max_overscan, jump_target_y_q4, jump_seq];  */
/*                SCROLL_VIEW [jump_target_y_q4, jump_seq]                   */
/* view(state) returns a vnode (main root) or a vec                          */
/*   [main_root_vnode, screen...] with screen = vec                          */
/*   [screen_id:i59, pres_kind:i59 (1..3), title:str, root:vnode].           */
/* update(state, ev) returns pair (new_state . effects) where effects is     */
/*   nil, a proper list, or a vec of effect structs.                         */
/* ========================================================================= */

#define AM_VN_ARG_KIND      0U
#define AM_VN_ARG_KEY       1U
#define AM_VN_ARG_PROPS     2U
#define AM_VN_ARG_BINDS     3U
#define AM_VN_ARG_CHILDREN  4U
#define AM_VN_ARG_STYLE     5U
#define AM_VN_ARG_EXTRA     6U
#define AM_VN_ARGC_MIN      2U
#define AM_VN_ARGC_MAX      7U
#define AM_VN_STYLE_FIELDS     17U
#define AM_VN_STYLE_FIELDS_V2  18U
#define AM_VN_FLAG_HAS_JUMP 0x01U

/* ========================================================================= */
/* Execution context                                                         */
/* ========================================================================= */

#define AM_CTX_MAX_SPACES 8U

struct AmExecCtx {
    AmApp         *app;
    AmArena       *arena;                       /* allocation target */
    const AmArena *spaces[AM_CTX_MAX_SPACES];  /* dereferenceable spaces */
    uint32_t       nspaces;
    uint32_t       depth;
    int64_t        fuel;                        /* remaining instr/ticks */
    int64_t        work;                        /* remaining work units */
    uint32_t       cap_mask;                    /* module capability mask */
    int            trap;                        /* first sticky error */
    void          *code_slot;                   /* cached active AmCodeSlot* (appended: 0 offset shift) */
};

static inline int am_ctx_fail(AmExecCtx *ctx, int err) {
    if (ctx != NULL && ctx->trap == 0) {
        ctx->trap = err;
    }
    return err;
}

#if defined(AM_WASM_OUTLINE_HELPERS) && !defined(AM_WASM_OUTLINE_IMPL)
int am_ctx_charge_work(AmExecCtx *ctx, int64_t units);
AmObjHdr *am_val_obj(const AmExecCtx *ctx, AmVal v, AmValTag tag);
#else
AM_OUT_LINK int am_ctx_charge_work(AmExecCtx *ctx, int64_t units) {
    if (units < 0) units = 0;
    if (ctx->work < units) {
        ctx->work = 0;
        return am_ctx_fail(ctx, AM_ERR_FUEL);
    }
    ctx->work -= units;
    return AM_OK;
}
#endif

static inline const AmArena *am_ctx_space_of(const AmExecCtx *ctx, const void *p) {
    uint32_t n = ctx->nspaces;
    if (n == 0U) return NULL;
    /* spaces[0] is the per-turn frame arena on >95% of all VNode/Vec/Pair/Str lookups. */
    const AmArena *s0 = ctx->spaces[0];
    if (am_arena_contains(s0, p, 8U)) return s0;
    for (uint32_t i = 1U; i < n; ++i) {
        if (am_arena_contains(ctx->spaces[i], p, 8U)) {
            return ctx->spaces[i];
        }
    }
    return NULL;
}

/* Resolves v to its provenance-checked header or NULL.
 * Fuses space lookup with header/payload bounds using one unsigned offset. */
#if !defined(AM_WASM_OUTLINE_HELPERS) || defined(AM_WASM_OUTLINE_IMPL)
AM_OUT_LINK AmObjHdr *am_val_obj(const AmExecCtx *ctx, AmVal v, AmValTag tag) {
    if (am_val_tag(v) != tag) return NULL;
    void *p = am_val_raw_ptr(v); /* & ~7U guarantees 8-byte alignment */
    const AmArena *s = am_ctx_space_of(ctx, p);
    if (s == NULL) return NULL;
    size_t off = (size_t)((uintptr_t)p - (uintptr_t)s->base);
    AmObjHdr *h = (AmObjHdr *)p;
    if (h->kind_tag != (uint8_t)tag || h->arena_id != s->arena_id) return NULL;
    if ((size_t)h->payload_len > (s->used - off) - 8U) return NULL;
    if (tag == AM_TAG_VEC && (h->payload_len & 7U) != 0U) return NULL;
    if (tag == AM_TAG_PAIR && h->payload_len != 16U) return NULL;
    if (tag == AM_TAG_STRUCT) {
        AmStructObj *so = (AmStructObj *)p;
        if (so->hdr.payload_len < 8U) return NULL;
        if ((uint64_t)so->field_count * 8U + 8U != so->hdr.payload_len) return NULL;
    }
    if (tag == AM_TAG_VNODE && h->payload_len < sizeof(AmVNodeObj) - 8U) return NULL;
    return h;
}
#endif

static inline const uint8_t *am_str_bytes(const AmObjHdr *h) {
    return (const uint8_t *)h + 8;
}

static inline AmVal *am_vec_elems(AmObjHdr *h) {
    return (AmVal *)(void *)((uint8_t *)h + 8);
}

static inline uint32_t am_vec_count(const AmObjHdr *h) {
    return h->payload_len / 8U;
}

static inline AmVal *am_struct_fields(AmStructObj *s) {
    return (AmVal *)(void *)((uint8_t *)s + sizeof(AmStructObj));
}

/* Typed convenience accessors (NULL / false on any provenance mismatch). */
#if defined(AM_WASM_OUTLINE_HELPERS) && !defined(AM_WASM_OUTLINE_IMPL)
bool am_val_get_str(const AmExecCtx *ctx, AmVal v, const uint8_t **bytes, uint32_t *len);
bool am_val_get_vec(const AmExecCtx *ctx, AmVal v, AmVal **elems, uint32_t *count);
bool am_val_get_i64(AmVal v, int64_t *out);
#else
AM_OUT_LINK bool am_val_get_str(const AmExecCtx *ctx, AmVal v,
                                const uint8_t **bytes, uint32_t *len) {
    AmObjHdr *h = am_val_obj(ctx, v, AM_TAG_STR);
    if (h == NULL) return false;
    *bytes = am_str_bytes(h);
    *len = h->payload_len;
    return true;
}

AM_OUT_LINK bool am_val_get_vec(const AmExecCtx *ctx, AmVal v, AmVal **elems, uint32_t *count) {
    AmObjHdr *h = am_val_obj(ctx, v, AM_TAG_VEC);
    if (h == NULL) return false;
    *elems = am_vec_elems(h);
    *count = am_vec_count(h);
    return true;
}

AM_OUT_LINK bool am_val_get_i64(AmVal v, int64_t *out) {
    if (!am_val_is_fixnum(v)) return false;
    int64_t x = am_val_to_i59(v);
    if (!am_i_mob_in_range(x)) return false;
    *out = x;
    return true;
}
#endif

/* Portable two's-complement bit ops on I_MOB values (zero impl-defined casts). */
static inline int64_t am_u64_to_i64(uint64_t u) {
    if (u <= (uint64_t)INT64_MAX) return (int64_t)u;
    return -(int64_t)(~u) - 1;
}

static inline uint64_t am_i64_to_u64(int64_t x) {
    return (uint64_t)x; /* well-defined modulo 2^64 conversion */
}

static inline uint32_t am_i64_to_u32_bits(int64_t x) {
    return (uint32_t)(am_i64_to_u64(x) & 0xFFFFFFFFULL);
}

static inline int32_t am_u32_to_i32(uint32_t u) {
    if (u <= 0x7FFFFFFFU) return (int32_t)u;
    return -(int32_t)(0xFFFFFFFFU - u) - 1;
}

/* Floor division for (possibly negative) numerators by positive d. */
static inline int64_t am_floor_div(int64_t a, int64_t d) {
    int64_t q = a / d;
    if ((a % d != 0) && (a < 0)) q -= 1;
    return q;
}

#ifdef __cplusplus
}
#endif

#endif /* ALIEN_TOUCH_VAL_H */
