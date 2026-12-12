/*
 * ext/touch/core/am_arena.h -- Freestanding 8-byte aligned bump arenas with
 * provenance verification for AlienTouch (touch, TOUCH.md 2.2/4.3).
 *
 * Every heap object starts with an 8-byte AmObjHdr (kind_tag, arena_id,
 * flags, payload_len) and is 8-byte aligned. Raw scratch blocks (no header)
 * are only ever allocated from scratch arenas that are never scanned.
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

/* True iff p points anywhere inside the arena's full capacity. */
static inline bool am_arena_owns(const AmArena *a, const void *p) {
    if (a == NULL || a->base == NULL) return false;
    uintptr_t b = (uintptr_t)a->base;
    uintptr_t x = (uintptr_t)p;
    return x >= b && (x - b) < a->cap;
}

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
    if (a == NULL || a->base == NULL || a->used > a->cap) {
        return NULL;
    }
    size_t aligned = am_align8((size_t)payload_len);
    size_t total = 8U + aligned;
    if (aligned < (size_t)payload_len || total < aligned || total > a->cap - a->used) {
        return NULL;
    }
    AmObjHdr *h = (AmObjHdr *)(void *)(a->base + a->used);
    a->used += total;
    h->kind_tag = kind_tag;
    h->arena_id = a->arena_id;
    h->flags = 0;
    h->payload_len = payload_len;
    am_memset((uint8_t *)h + 8, 0, aligned);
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
    if (a == NULL || a->base == NULL || a->used > a->cap) {
        return NULL;
    }
    size_t aligned = am_align8((size_t)payload_len);
    size_t total = 8U + aligned;
    if (aligned < (size_t)payload_len || total < aligned || total > a->cap - a->used) {
        return NULL;
    }
    AmObjHdr *h = (AmObjHdr *)(void *)(a->base + a->used);
    a->used += total;
    h->kind_tag = kind_tag;
    h->arena_id = a->arena_id;
    h->flags = 0;
    h->payload_len = payload_len;
    size_t pad = aligned - (size_t)payload_len;
    if (pad != 0U) {
        am_memset((uint8_t *)h + 8U + payload_len, 0, pad);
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

#ifdef __cplusplus
}
#endif

#endif /* ALIEN_TOUCH_ARENA_H */
