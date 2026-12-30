/* Freestanding helpers for the C adapters and emitted C11 apps. */
#ifndef ALIEN_TOUCH_MEM_H
#define ALIEN_TOUCH_MEM_H

#include <stddef.h>
#include <stdint.h>
#include <stdbool.h>

#ifdef __cplusplus
extern "C" {
#endif

/* AM_WASM_OUTLINE_IMPL marks the one Wasm32 unit that emits the outlined copy, fill, arena and protocol helpers. */
#if defined(AM_WASM_OUTLINE_HELPERS) && defined(AM_NATIVE_OUTLINE_HELPERS)
#  error "Define only one of AM_WASM_OUTLINE_HELPERS or AM_NATIVE_OUTLINE_HELPERS"
#endif
#if defined(AM_WASM_OUTLINE_HELPERS)
#  define AM_OUT_LINK
#else
#  define AM_OUT_LINK static inline
#endif
/* No cold helper is left, so AM_NATIVE_OUTLINE_HELPERS now only turns AM_SHARED off below. */
/* Size builds share cold helpers as hidden weak symbols, so no unit gains a dependency. The private
 * link name keeps an app from replacing one. ELF needs --gc-sections to drop spare copies. */
#if defined(__OPTIMIZE_SIZE__) && (defined(__APPLE__) || defined(__linux__)) && \
    !defined(AM_WASM_OUTLINE_HELPERS) && !defined(AM_NATIVE_OUTLINE_HELPERS)
#  define AM_SHARED(link, type, name, args) \
    __attribute__((weak, visibility("hidden"))) type name args __asm__("am_priv_" #name); type name args
#else
#  define AM_SHARED(link, type, name, args) link type name args
#endif

/* Native hosted builds avoid libc PLT dispatch overhead on small copies/compares
 * (<= 64 B covers >95% of touch props, binds, strings & vecs) while letting
 * large buffers use compiler/libc SIMD. The freestanding move below is a leaf
 * of am_codec_leaf_s.als, which every build already links. The copy and fill
 * stay here, because opaque leaves cost the Wasm VM module bytes. */
#if !defined(__wasm__) && !defined(AM_NO_HOST_ALLOC) && defined(__STDC_HOSTED__) && (__STDC_HOSTED__ == 1) && (defined(__clang__) || defined(__GNUC__))
static inline void *am_memcpy(void *dst, const void *src, size_t n) {
    if (n == 0) return dst;
#if defined(__OPTIMIZE_SIZE__)
    __builtin_memcpy(dst, src, n);
#else
    if (__builtin_constant_p(n)) { __builtin_memcpy(dst, src, n); return dst; }
    uint8_t *d = (uint8_t *)dst;
    const uint8_t *s = (const uint8_t *)src;
    while (n >= 8U) { __builtin_memcpy(d, s, 8U); d += 8U; s += 8U; n -= 8U; }
    if (n >= 4U) { __builtin_memcpy(d, s, 4U); d += 4U; s += 4U; n -= 4U; }
    if (n >= 2U) { __builtin_memcpy(d, s, 2U); d += 2U; s += 2U; n -= 2U; }
    if (n != 0U) *d = *s;
#endif
    return dst;
}

#define AM_MEM_BULK 0
#else
#if defined(AM_WASM_AOT_ONLY) && defined(__wasm32__) && defined(__wasm_bulk_memory__)
/* memory.copy and memory.fill accept a zero length. */
static inline void *am_memcpy(void *dst, const void *src, size_t n) {
    __builtin_memcpy(dst, src, n);
    return dst;
}
#define AM_MEM_BULK 1
#else
void *am_memmove(void *dst, const void *src, size_t n);
#if defined(AM_WASM_OUTLINE_HELPERS) && !defined(AM_WASM_OUTLINE_IMPL)
void *am_memcpy(void *dst, const void *src, size_t n);
void *am_memset(void *dst, int v, size_t n);
#else
AM_OUT_LINK void *am_memcpy(void *dst, const void *src, size_t n) {
    uint8_t *d = (uint8_t *)dst;
    const uint8_t *s = (const uint8_t *)src;
    for (size_t i = 0; i < n; ++i) {
        d[i] = s[i];
    }
    return dst;
}

AM_OUT_LINK void *am_memset(void *dst, int v, size_t n) {
    uint8_t *d = (uint8_t *)dst;
    for (size_t i = 0; i < n; ++i) {
        d[i] = (uint8_t)v;
    }
    return dst;
}
#endif
#endif

#endif

#ifdef AM_MEM_BULK
static inline void *am_memmove(void *dst, const void *src, size_t n) {
    if (AM_MEM_BULK || n) __builtin_memmove(dst, src, n);
    return dst;
}
static inline void *am_memset(void *dst, int v, size_t n) {
    if (AM_MEM_BULK || n) __builtin_memset(dst, v, n);
    return dst;
}
#endif

static inline bool am_ct_memeq(const uint8_t *a, const uint8_t *b, size_t n) {
    uint8_t diff = 0;
    for (size_t i = 0; i < n; ++i) {
        diff |= (uint8_t)(a[i] ^ b[i]);
    }
    return diff == 0;
}

/* Little-endian wire loads, and two's complement without implementation-defined casts. */
static inline int64_t am_u64_to_i64(uint64_t u) {
    if (u <= (uint64_t)INT64_MAX) return (int64_t)u;
    return -(int64_t)(~u) - 1;
}

#if defined(__wasm32__) || (defined(__BYTE_ORDER__) && __BYTE_ORDER__ == __ORDER_LITTLE_ENDIAN__ && (defined(__clang__) || defined(__GNUC__)))
/* Little-endian unaligned loads via __builtin_memcpy (zero UB/aliasing issues). A compiler or byte order
 * outside this branch assembles the bytes in standard C11 below, so no link symbol or label is involved. */
static inline uint16_t am_rd_u16(const uint8_t *p) { uint16_t v; __builtin_memcpy(&v, p, 2); return v; }
static inline uint32_t am_rd_u32(const uint8_t *p) { uint32_t v; __builtin_memcpy(&v, p, 4); return v; }
static inline uint64_t am_rd_u64(const uint8_t *p) { uint64_t v; __builtin_memcpy(&v, p, 8); return v; }
static inline int32_t  am_rd_i32(const uint8_t *p) { int32_t  v; __builtin_memcpy(&v, p, 4); return v; }
#else
static inline uint16_t am_rd_u16(const uint8_t *p) { return (uint16_t)(p[0] | ((uint16_t)p[1] << 8)); }
static inline uint32_t am_rd_u32(const uint8_t *p) { return p[0] | ((uint32_t)p[1] << 8) | ((uint32_t)p[2] << 16) | ((uint32_t)p[3] << 24); }
static inline uint64_t am_rd_u64(const uint8_t *p) { return am_rd_u32(p) | ((uint64_t)am_rd_u32(p + 4) << 32); }
static inline int32_t am_rd_i32(const uint8_t *p) { uint32_t u = am_rd_u32(p); return u <= 0x7FFFFFFFU ? (int32_t)u : -(int32_t)(~u) - 1; }
#endif

/* Length-delimited RFC 3629 UTF-8 (allows embedded U+0000). */
#pragma GCC visibility push(hidden)
int64_t am_codec_s_utf8(const uint8_t *s_base, int64_t s_len);
#pragma GCC visibility pop
static inline bool am_utf8_valid(const uint8_t *s, size_t len) {
    return am_codec_s_utf8(s, (int64_t)len) != 0;
}

/* Checked signed 59-bit I_MOB arithmetic. */
#define AM_I_MOB_MIN (-INT64_C(288230376151711744)) /* -2^58 */
#define AM_I_MOB_MAX ( INT64_C(288230376151711743)) /*  2^58 - 1 */

static inline bool am_i_mob_in_range(int64_t x) { return x >= AM_I_MOB_MIN && x <= AM_I_MOB_MAX; }

/* Checked operations whose result can leave the range are leaves of am_rt_leaf_s.als, which every build links
 * for the am_rt_* calls generated C11 already makes. An error leaves *out untouched: division and remainder
 * return -3 on a zero divisor, shifts -4 on a count outside 0..58, and an out-of-range operand or result is
 * -2, or false for multiplication. */
bool am_mob_mul(int64_t a, int64_t b, int64_t *out);
int am_mob_div_trunc(int64_t a, int64_t b, int64_t *out);
int am_mob_mod_trunc(int64_t a, int64_t b, int64_t *out);
int am_mob_shl(int64_t a, int64_t s, int64_t *out);
int am_mob_shr_arith(int64_t a, int64_t s, int64_t *out);
int am_mob_shr_log(int64_t a, int64_t s, int64_t *out);
static inline int64_t am_clamp_i64(int64_t x, int64_t lo, int64_t hi) {
    if (x < lo) return lo;
    if (x > hi) return hi;
    return x;
}

/* SHA-256 of a span into 32 bytes, a leaf of am_codec_leaf_s.als. A range that cannot be traps. */
void am_sha256(const uint8_t *data, size_t n, uint8_t out[32]);

#ifdef __cplusplus
}
#endif

#endif /* ALIEN_TOUCH_MEM_H */
