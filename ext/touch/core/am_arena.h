/* 8-byte aligned bump arenas. am_val_obj checks the execution context's readable arenas
 * before dereferencing an AmVal. Raw scratch blocks have no object header and are not scanned. */
#ifndef ALIEN_TOUCH_ARENA_H
#define ALIEN_TOUCH_ARENA_H

#include "am_aot_rt.h"

#ifdef __cplusplus
extern "C" {
#endif

static inline void am_arena_reset(AmArena *a) { a->used = 0; }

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

/* Allocates an 8-byte aligned raw block (no header; objects come from the value runtime). NULL on OOM. */
#if defined(AM_WASM_OUTLINE_HELPERS) && !defined(AM_WASM_OUTLINE_IMPL)
void *am_arena_alloc_raw(AmArena *a, size_t bytes);
#else
AM_OUT_LINK void *am_arena_alloc_raw(AmArena *a, size_t bytes) {
    if (a == NULL || a->base == NULL || a->used > a->cap) {
        return NULL;
    }
    size_t need = (bytes + 7U) & ~(size_t)7U;
    if (need < bytes || need > a->cap - a->used) {
        return NULL;
    }
    void *p = a->base + a->used;
    a->used += need;
    return p;
}
#endif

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

static inline AmVal *am_struct_fields(AmStructObj *s) { return (AmVal *)(void *)(s + 1); }

/* am_val_obj resolves v to its checked header or NULL; the typed accessors return false instead. */
#if defined(AM_WASM_OUTLINE_HELPERS) && !defined(AM_WASM_OUTLINE_IMPL)
AmObjHdr *am_val_obj(const AmExecCtx *ctx, AmVal v, AmValTag tag);
bool am_val_get_str(const AmExecCtx *ctx, AmVal v, const uint8_t **bytes, uint32_t *len);
bool am_val_get_vec(const AmExecCtx *ctx, AmVal v, AmVal **elems, uint32_t *count);
#else
/* Fuses space lookup with header/payload bounds using one unsigned offset. */
AM_SHARED(AM_OUT_LINK, AmObjHdr *, am_val_obj, (const AmExecCtx *ctx, AmVal v, AmValTag tag)) {
    if (am_val_tag(v) != tag) return NULL;
    void *p = (void *)(uintptr_t)(v & ~AM_TAG_MASK); /* masking guarantees 8-byte alignment */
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
    *elems = (AmVal *)(void *)((uint8_t *)h + 8);
    *count = h->payload_len / 8U;
    return true;
}
#endif

#ifdef __cplusplus
}
#endif

#endif /* ALIEN_TOUCH_ARENA_H */
