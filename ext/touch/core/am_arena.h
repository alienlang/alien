/*
 * ext/touch/core/am_arena.h -- Freestanding 8-byte aligned bump arenas with
 * provenance verification for AlienTouch (touch, TOUCH.md 2.2/4.3).
 *
 * Every heap object starts with an 8-byte AmObjHdr (kind_tag, arena_id,
 * flags, payload_len) and is 8-byte aligned. Raw scratch blocks (no header)
 * are only ever allocated from scratch arenas that are never scanned.
 *
 * The execution context lists the arenas a turn may read. An AmVal is only dereferenced after am_val_obj()
 * proves that its pointer lies inside one of them and carries the expected tag.
 *
 * Header flag layout (AmObjHdr.flags):
 *   bit 0       AM_OBJ_FLAG_FROZEN (mob-freeze: promote on next evacuation)
 *   bits 4..7   survival age (saturating at 15)
 */
#ifndef ALIEN_TOUCH_ARENA_H
#define ALIEN_TOUCH_ARENA_H

#include "am_aot_rt.h"

#ifdef __cplusplus
extern "C" {
#endif

#define AM_OBJ_AGE_SHIFT     4U
#define AM_OBJ_AGE_MASK      0x00F0U
#define AM_OBJ_PROMOTE_AGE   4U

static inline size_t am_align8(size_t n) {
    return (n + 7U) & ~(size_t)7U;
}

static inline uint16_t am_obj_age(const AmObjHdr *h) {
    return (uint16_t)((h->flags & AM_OBJ_AGE_MASK) >> AM_OBJ_AGE_SHIFT);
}

static inline uint16_t am_obj_with_age(uint16_t flags, uint16_t age) {
    if (age > 15U) age = 15U;
    return (uint16_t)((flags & (uint16_t)~AM_OBJ_AGE_MASK) | (uint16_t)(age << AM_OBJ_AGE_SHIFT));
}

static inline void am_arena_init(AmArena *a, uint8_t *base, size_t cap, uint8_t arena_id) {
    a->base = base;
    a->cap = cap;
    a->used = 0;
    a->arena_id = arena_id;
}

static inline void am_arena_reset(AmArena *a) {
    a->used = 0;
}

/* True iff [p, p + n) lies inside the used region [base, base + used).
 * Single unsigned range subtraction catches p < base via wraparound. */
#if defined(AM_WASM_OUTLINE_HELPERS) && !defined(AM_WASM_OUTLINE_IMPL)
bool am_arena_contains(const AmArena *a, const void *p, size_t n);
#else
AM_OUT_LINK bool am_arena_contains(const AmArena *a, const void *p, size_t n) {
    if (a == NULL || a->base == NULL || a->used < n) return false;
    return ((uintptr_t)p - (uintptr_t)a->base) <= (a->used - n);
}
#endif

/* Allocates an 8-byte aligned raw block (no header). Returns NULL on OOM. */
#if defined(AM_WASM_OUTLINE_HELPERS) && !defined(AM_WASM_OUTLINE_IMPL)
void *am_arena_alloc_raw(AmArena *a, size_t bytes);
#else
AM_OUT_LINK void *am_arena_alloc_raw(AmArena *a, size_t bytes) {
    if (a == NULL || a->base == NULL || a->used > a->cap) {
        return NULL;
    }
    size_t need = am_align8(bytes);
    if (need < bytes || need > a->cap - a->used) {
        return NULL;
    }
    void *p = a->base + a->used;
    a->used += need;
    return p;
}
#endif

/* True iff `bytes` more fit, so never when used exceeds cap. Code that fills or borrows free space without
 * am_arena_alloc_raw asks here, so no C compares sizes with an arena's fields itself. */
#if defined(AM_WASM_OUTLINE_HELPERS) && !defined(AM_WASM_OUTLINE_IMPL)
bool am_arena_fits(const AmArena *a, size_t bytes);
#else
AM_OUT_LINK bool am_arena_fits(const AmArena *a, size_t bytes) {
    return a != NULL && a->base != NULL && a->used <= a->cap && bytes <= a->cap - a->used;
}
#endif

/* Reserve a header and aligned payload without touching payload bytes. */
static inline AmObjHdr *am_arena_alloc_obj_header(AmArena *a, uint8_t kind_tag, uint32_t payload_len) {
    size_t total = 8U + (size_t)payload_len;
    if (total < (size_t)payload_len) return NULL;
    AmObjHdr *h = (AmObjHdr *)am_arena_alloc_raw(a, total);
    if (h != NULL) {
        AmObjHdr hdr = {kind_tag, a->arena_id, 0, payload_len};
        *h = hdr;
    }
    return h;
}

/* Allocates a headered object with payload_len payload bytes (zero-filled). */
#if defined(AM_WASM_AOT_ONLY) && defined(AM_WASM_OUTLINE_HELPERS) && !defined(AM_WASM_OUTLINE_IMPL)
AmObjHdr *am_arena_alloc_obj(AmArena *a, uint8_t kind_tag, uint32_t payload_len);
#else
#if defined(AM_WASM_AOT_ONLY) && defined(AM_WASM_OUTLINE_HELPERS)
AM_OUT_LINK
#else
static inline
#endif
AmObjHdr *am_arena_alloc_obj(AmArena *a, uint8_t kind_tag, uint32_t payload_len) {
    AmObjHdr *h = am_arena_alloc_obj_header(a, kind_tag, payload_len);
    if (h != NULL) am_memset((uint8_t *)h + 8U, 0, am_align8((size_t)payload_len));
    return h;
}
#endif

/* Allocates a headered object whose caller immediately initializes all payload_len bytes.
 * Only the 0..7 trailing 8-byte alignment pad bytes are zeroed so the arena remains
 * deterministic with zero redundant memset traffic. */
#if defined(AM_WASM_AOT_ONLY) && defined(AM_WASM_OUTLINE_HELPERS) && !defined(AM_WASM_OUTLINE_IMPL)
AmObjHdr *am_arena_alloc_obj_uninit(AmArena *a, uint8_t kind_tag, uint32_t payload_len);
#else
#if defined(AM_WASM_AOT_ONLY) && defined(AM_WASM_OUTLINE_HELPERS)
AM_OUT_LINK
#else
static inline
#endif
AmObjHdr *am_arena_alloc_obj_uninit(AmArena *a, uint8_t kind_tag, uint32_t payload_len) {
    AmObjHdr *h = am_arena_alloc_obj_header(a, kind_tag, payload_len);
    if (h != NULL) {
        size_t pad = am_align8((size_t)payload_len) - (size_t)payload_len;
        if (pad != 0U) am_memset((uint8_t *)h + 8U + payload_len, 0, pad);
    }
    return h;
}
#endif

static inline size_t am_obj_total_bytes(const AmObjHdr *h) {
    return 8U + am_align8((size_t)h->payload_len);
}

/*
 * Provenance check (TOUCH 2.2): 8-byte aligned, header and payload fully
 * inside [base, base + used], header arena_id matches, and kind_tag matches.
 */
#if defined(AM_WASM_AOT_ONLY) && defined(AM_WASM_OUTLINE_HELPERS) && !defined(AM_WASM_OUTLINE_IMPL)
bool am_ptr_valid(const AmArena *a, const void *p, uint8_t kind_tag);
#else
#if defined(AM_WASM_AOT_ONLY) && defined(AM_WASM_OUTLINE_HELPERS)
AM_OUT_LINK
#else
static inline
#endif
bool am_ptr_valid(const AmArena *a, const void *p, uint8_t kind_tag) {
    if (((uintptr_t)p & 7U) != 0U) return false;
    if (!am_arena_contains(a, p, 8U)) return false;
    const AmObjHdr *h = (const AmObjHdr *)p;
    if (h->kind_tag != kind_tag) return false;
    if (h->arena_id != a->arena_id) return false;
    return am_arena_contains(a, p, 8U + (size_t)h->payload_len);
}
#endif

/* ========================================================================= */
/* Execution context and provenance-checked AmVal access                     */
/* ========================================================================= */

#define AM_CTX_MAX_SPACES 8U

struct AmExecCtx {
    AmApp         *app;
    AmArena       *arena;                       /* allocation target */
    const AmArena *spaces[AM_CTX_MAX_SPACES];   /* dereferenceable spaces */
    uint32_t       nspaces;
    uint32_t       depth;
    int64_t        fuel;                        /* remaining instr/ticks */
    int64_t        work;                        /* remaining work units */
    uint32_t       cap_mask;                    /* module capability mask */
    int            trap;                        /* first sticky error */
    void          *code_slot;                   /* cached active AmCodeSlot* */
};

static inline int am_ctx_fail(AmExecCtx *ctx, int err) {
    if (ctx != NULL && ctx->trap == 0) ctx->trap = err;
    return err;
}

static inline const AmArena *am_ctx_space_of(const AmExecCtx *ctx, const void *p) {
    uint32_t n = ctx->nspaces;
    if (n == 0U) return NULL;
    /* spaces[0] is the per-turn frame arena on >95% of all VNode/Vec/Pair/Str lookups. */
    const AmArena *s0 = ctx->spaces[0];
    if (am_arena_contains(s0, p, 8U)) return s0;
    for (uint32_t i = 1U; i < n; ++i) {
        if (am_arena_contains(ctx->spaces[i], p, 8U)) return ctx->spaces[i];
    }
    return NULL;
}

static inline AmVal *am_vec_elems(AmObjHdr *h) { return (AmVal *)(void *)((uint8_t *)h + 8); }
static inline uint32_t am_vec_count(const AmObjHdr *h) { return h->payload_len / 8U; }
static inline AmVal *am_struct_fields(AmStructObj *s) { return (AmVal *)(void *)(s + 1); }

/* am_val_obj resolves v to its checked header or NULL; the typed accessors return false instead. */
#if defined(AM_WASM_OUTLINE_HELPERS) && !defined(AM_WASM_OUTLINE_IMPL)
int am_ctx_charge_work(AmExecCtx *ctx, int64_t units);
AmObjHdr *am_val_obj(const AmExecCtx *ctx, AmVal v, AmValTag tag);
bool am_val_get_str(const AmExecCtx *ctx, AmVal v, const uint8_t **bytes, uint32_t *len);
bool am_val_get_vec(const AmExecCtx *ctx, AmVal v, AmVal **elems, uint32_t *count);
bool am_val_get_i64(AmVal v, int64_t *out);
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

/* Fuses space lookup with header/payload bounds using one unsigned offset. */
AM_SHARED(AM_OUT_LINK, AmObjHdr *, am_val_obj, (const AmExecCtx *ctx, AmVal v, AmValTag tag)) {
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

AM_OUT_LINK bool am_val_get_str(const AmExecCtx *ctx, AmVal v, const uint8_t **bytes, uint32_t *len) {
    AmObjHdr *h = am_val_obj(ctx, v, AM_TAG_STR);
    if (h == NULL) return false;
    *bytes = (const uint8_t *)h + 8;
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

/* The two's-complement bits of an I_MOB value. */
static inline uint64_t am_i64_to_u64(int64_t x) { return (uint64_t)x; }

#ifdef __cplusplus
}
#endif

#endif /* ALIEN_TOUCH_ARENA_H */
