/*
 * ext/touch/core/am_mem.h -- Freestanding C11 memory, LE wire, UTF-8, and
 * UB-free I_MOB checked arithmetic primitives for AlienTouch (touch).
 *
 * Zero libc <string.h>/<stdlib.h> dependency so cross-object builds for
 * arm64-apple-ios17.0 (Mach-O) and aarch64-linux-android29 (PIC ELF) compile
 * cleanly off-SDK on Linux.
 */
#ifndef ALIEN_TOUCH_MEM_H
#define ALIEN_TOUCH_MEM_H

#include <stddef.h>
#include <stdint.h>
#include <stdbool.h>

#ifdef __cplusplus
extern "C" {
#endif

/* Under -DAM_WASM_OUTLINE_HELPERS (used by ext/touch/web/build_wasm.aln),
 * Wasm32 shared helpers are emitted once in am_codec.c (AM_WASM_OUTLINE_IMPL).
 * Under explicit -DAM_NATIVE_OUTLINE_HELPERS, selected large cold helpers are
 * emitted once in am_runtime.c (AM_NATIVE_OUTLINE_IMPL) while all hot per-node
 * and per-value accessors remain static inline. */
#if defined(AM_WASM_OUTLINE_HELPERS) && defined(AM_NATIVE_OUTLINE_HELPERS)
#  error "Define only one of AM_WASM_OUTLINE_HELPERS or AM_NATIVE_OUTLINE_HELPERS"
#endif
#if defined(AM_WASM_OUTLINE_HELPERS)
#  define AM_OUT_LINK
#else
#  define AM_OUT_LINK static inline
#endif
#if defined(AM_NATIVE_OUTLINE_HELPERS) && !defined(__wasm__)
#  define AM_COLD_OUTLINE 1
#  define AM_COLD_LINK
#else
#  define AM_COLD_LINK static inline
#endif
/* Size builds share cold helpers as hidden weak symbols, so no unit gains a dependency. The private
 * link name keeps an app from replacing one. ELF needs --gc-sections to drop spare copies. */
#if defined(__OPTIMIZE_SIZE__) && (defined(__APPLE__) || defined(__linux__)) && \
    !defined(AM_WASM_OUTLINE_HELPERS) && !defined(AM_NATIVE_OUTLINE_HELPERS)
#  define AM_SHARED(link, type, name, args) \
    __attribute__((weak, visibility("hidden"))) type name args __asm__("am_priv_" #name); type name args
#  define AM_SIZE_NOINLINE __attribute__((noinline))
#else
#  define AM_SHARED(link, type, name, args) link type name args
#  define AM_SIZE_NOINLINE
#endif

/* ========================================================================= */
/* Freestanding memory helpers                                               */
/* ========================================================================= */

/* Native hosted builds avoid libc PLT dispatch overhead on small copies/compares
 * (<= 64 B covers >95% of touch props, binds, strings & vecs) while letting
 * large buffers use compiler/libc SIMD. Freestanding Wasm32 (-fno-builtin /
 * -DAM_NO_HOST_ALLOC) retains compact zero-import byte loops. */
#if !defined(__wasm__) && !defined(AM_NO_HOST_ALLOC) && defined(__STDC_HOSTED__) && (__STDC_HOSTED__ == 1) && (defined(__clang__) || defined(__GNUC__))
static inline void *am_memcpy(void *dst, const void *src, size_t n) {
#if defined(__OPTIMIZE_SIZE__)
    if (n != 0) __builtin_memcpy(dst, src, n);
    return dst;
#else
    if (__builtin_constant_p(n)) {
        if (n != 0) __builtin_memcpy(dst, src, n);
        return dst;
    }
    uint8_t *d = (uint8_t *)dst;
    const uint8_t *s = (const uint8_t *)src;
    while (n >= 8U) { __builtin_memcpy(d, s, 8U); d += 8U; s += 8U; n -= 8U; }
    if (n >= 4U) { __builtin_memcpy(d, s, 4U); d += 4U; s += 4U; n -= 4U; }
    if (n >= 2U) { __builtin_memcpy(d, s, 2U); d += 2U; s += 2U; n -= 2U; }
    if (n != 0U) *d = *s;
    return dst;
#endif
}

static inline void *am_memmove(void *dst, const void *src, size_t n) {
    if (n != 0) __builtin_memmove(dst, src, n);
    return dst;
}
static inline void *am_memset(void *dst, int v, size_t n) {
    if (n != 0) __builtin_memset(dst, v, n);
    return dst;
}

static inline int am_memcmp(const void *a, const void *b, size_t n) {
#if defined(__OPTIMIZE_SIZE__)
    return (n != 0) ? __builtin_memcmp(a, b, n) : 0;
#else
    if (__builtin_constant_p(n)) return (n != 0) ? __builtin_memcmp(a, b, n) : 0;
    const uint8_t *pa = (const uint8_t *)a, *pb = (const uint8_t *)b;
    while (n >= 8U) {
        uint64_t va, vb;
        __builtin_memcpy(&va, pa, 8U); __builtin_memcpy(&vb, pb, 8U);
        if (va != vb) break;
        pa += 8U; pb += 8U; n -= 8U;
    }
    for (size_t i = 0; i < n; ++i) if (pa[i] != pb[i]) return (pa[i] < pb[i]) ? -1 : 1;
    return 0;
#endif
}
#else
#if defined(AM_WASM_AOT_ONLY) && defined(__wasm32__) && defined(__wasm_bulk_memory__)
/* memory.copy and memory.fill accept a zero length. */
static inline void *am_memcpy(void *dst, const void *src, size_t n) {
    __builtin_memcpy(dst, src, n);
    return dst;
}
static inline void *am_memmove(void *dst, const void *src, size_t n) {
    __builtin_memmove(dst, src, n);
    return dst;
}
static inline void *am_memset(void *dst, int v, size_t n) {
    __builtin_memset(dst, v, n);
    return dst;
}
#if defined(AM_WASM_OUTLINE_HELPERS) && !defined(AM_WASM_OUTLINE_IMPL)
int am_memcmp(const void *a, const void *b, size_t n);
#else
AM_OUT_LINK int am_memcmp(const void *a, const void *b, size_t n) {
    const uint8_t *pa = (const uint8_t *)a;
    const uint8_t *pb = (const uint8_t *)b;
    for (size_t i = 0; i < n; ++i) {
        if (pa[i] != pb[i]) {
            return (pa[i] < pb[i]) ? -1 : 1;
        }
    }
    return 0;
}
#endif
#elif defined(AM_WASM_OUTLINE_HELPERS) && !defined(AM_WASM_OUTLINE_IMPL)
void *am_memcpy(void *dst, const void *src, size_t n);
void *am_memmove(void *dst, const void *src, size_t n);
void *am_memset(void *dst, int v, size_t n);
int am_memcmp(const void *a, const void *b, size_t n);
#else
AM_OUT_LINK void *am_memcpy(void *dst, const void *src, size_t n) {
    uint8_t *d = (uint8_t *)dst;
    const uint8_t *s = (const uint8_t *)src;
    for (size_t i = 0; i < n; ++i) {
        d[i] = s[i];
    }
    return dst;
}

AM_OUT_LINK void *am_memmove(void *dst, const void *src, size_t n) {
    uint8_t *d = (uint8_t *)dst;
    const uint8_t *s = (const uint8_t *)src;
    if (d == s || n == 0) {
        return dst;
    }
    if ((uintptr_t)d < (uintptr_t)s) {
        for (size_t i = 0; i < n; ++i) {
            d[i] = s[i];
        }
    } else {
        for (size_t i = n; i > 0; --i) {
            d[i - 1] = s[i - 1];
        }
    }
    return dst;
}

AM_OUT_LINK void *am_memset(void *dst, int v, size_t n) {
    uint8_t *d = (uint8_t *)dst;
    uint8_t b = (uint8_t)v;
    for (size_t i = 0; i < n; ++i) {
        d[i] = b;
    }
    return dst;
}

AM_OUT_LINK int am_memcmp(const void *a, const void *b, size_t n) {
    const uint8_t *pa = (const uint8_t *)a;
    const uint8_t *pb = (const uint8_t *)b;
    for (size_t i = 0; i < n; ++i) {
        if (pa[i] != pb[i]) {
            return (pa[i] < pb[i]) ? -1 : 1;
        }
    }
    return 0;
}
#endif
#endif

static inline bool am_ct_memeq(const uint8_t *a, const uint8_t *b, size_t n) {
    uint8_t diff = 0;
    for (size_t i = 0; i < n; ++i) {
        diff |= (uint8_t)(a[i] ^ b[i]);
    }
    return diff == 0;
}

/* ========================================================================= */
/* Explicit little-endian wire readers/writers (zero unaligned struct casts) */
/* ========================================================================= */

#if (defined(AM_WASM_AOT_ONLY) && defined(__wasm32__)) || (!defined(__wasm__) && defined(__OPTIMIZE_SIZE__) && defined(__BYTE_ORDER__) && __BYTE_ORDER__ == __ORDER_LITTLE_ENDIAN__ && (defined(__clang__) || defined(__GNUC__)))
/* Little-endian unaligned loads/stores via __builtin_memcpy (zero UB/aliasing issues). */
static inline uint16_t am_rd_u16(const uint8_t *p) { uint16_t v; __builtin_memcpy(&v, p, 2); return v; }
static inline uint32_t am_rd_u32(const uint8_t *p) { uint32_t v; __builtin_memcpy(&v, p, 4); return v; }
static inline uint64_t am_rd_u64(const uint8_t *p) { uint64_t v; __builtin_memcpy(&v, p, 8); return v; }
static inline int32_t  am_rd_i32(const uint8_t *p) { int32_t  v; __builtin_memcpy(&v, p, 4); return v; }
static inline int64_t  am_rd_i64(const uint8_t *p) { int64_t  v; __builtin_memcpy(&v, p, 8); return v; }
static inline void am_wr_u16(uint8_t *p, uint16_t v) { __builtin_memcpy(p, &v, 2); }
static inline void am_wr_u32(uint8_t *p, uint32_t v) { __builtin_memcpy(p, &v, 4); }
static inline void am_wr_u64(uint8_t *p, uint64_t v) { __builtin_memcpy(p, &v, 8); }
static inline void am_wr_i32(uint8_t *p, int32_t  v) { __builtin_memcpy(p, &v, 4); }
static inline void am_wr_i64(uint8_t *p, int64_t  v) { __builtin_memcpy(p, &v, 8); }
#else
static inline uint16_t am_rd_u16(const uint8_t *p) {
    return (uint16_t)((uint16_t)p[0] | ((uint16_t)p[1] << 8));
}

static inline uint32_t am_rd_u32(const uint8_t *p) {
    return ((uint32_t)p[0]) |
           ((uint32_t)p[1] << 8) |
           ((uint32_t)p[2] << 16) |
           ((uint32_t)p[3] << 24);
}

static inline uint64_t am_rd_u64(const uint8_t *p) {
    return ((uint64_t)am_rd_u32(p)) | ((uint64_t)am_rd_u32(p + 4) << 32);
}

static inline int32_t am_rd_i32(const uint8_t *p) {
    uint32_t u = am_rd_u32(p);
    if (u <= 0x7FFFFFFFU) {
        return (int32_t)u;
    }
    return -(int32_t)(0xFFFFFFFFU - u) - 1;
}

static inline int64_t am_rd_i64(const uint8_t *p) {
    uint64_t u = am_rd_u64(p);
    if (u <= 0x7FFFFFFFFFFFFFFFULL) {
        return (int64_t)u;
    }
    return -(int64_t)(0xFFFFFFFFFFFFFFFFULL - u) - 1;
}

static inline void am_wr_u16(uint8_t *p, uint16_t v) {
    p[0] = (uint8_t)(v & 0xFFU);
    p[1] = (uint8_t)((v >> 8) & 0xFFU);
}

static inline void am_wr_u32(uint8_t *p, uint32_t v) {
    p[0] = (uint8_t)(v & 0xFFU);
    p[1] = (uint8_t)((v >> 8) & 0xFFU);
    p[2] = (uint8_t)((v >> 16) & 0xFFU);
    p[3] = (uint8_t)((v >> 24) & 0xFFU);
}

static inline void am_wr_u64(uint8_t *p, uint64_t v) {
    am_wr_u32(p, (uint32_t)(v & 0xFFFFFFFFULL));
    am_wr_u32(p + 4, (uint32_t)(v >> 32));
}

static inline void am_wr_i32(uint8_t *p, int32_t v) {
    uint32_t u = (v >= 0) ? (uint32_t)v : (0xFFFFFFFFU - (uint32_t)(-(v + 1)));
    am_wr_u32(p, u);
}

static inline void am_wr_i64(uint8_t *p, int64_t v) {
    uint64_t u = (v >= 0) ? (uint64_t)v : (0xFFFFFFFFFFFFFFFFULL - (uint64_t)(-(v + 1)));
    am_wr_u64(p, u);
}
#endif

/* ========================================================================= */
/* Strict length-delimited RFC 3629 UTF-8 validation (allows embedded U+0000)*/
/* ========================================================================= */

#if defined(AM_WASM_OUTLINE_HELPERS) || defined(AM_COLD_OUTLINE)
bool am_utf8_valid(const uint8_t *s, size_t len);
#endif
#if !((defined(AM_WASM_OUTLINE_HELPERS) && !defined(AM_WASM_OUTLINE_IMPL)) || (defined(AM_COLD_OUTLINE) && !defined(AM_NATIVE_OUTLINE_IMPL)))
#if defined(AM_COLD_OUTLINE)
AM_COLD_LINK bool am_utf8_valid(const uint8_t *s, size_t len) {
#else
AM_SHARED(AM_OUT_LINK, bool, am_utf8_valid, (const uint8_t *s, size_t len)) {
#endif
    size_t i = 0;
    while (i < len) {
        uint8_t b0 = s[i];
        if (b0 <= 0x7FU) {
            i += 1;
        } else if (b0 >= 0xC2U && b0 <= 0xDFU) {
            if (i + 1 >= len) return false;
            uint8_t b1 = s[i + 1];
            if ((b1 & 0xC0U) != 0x80U) return false;
            i += 2;
        } else if (b0 >= 0xE0U && b0 <= 0xEFU) {
            if (i + 2 >= len) return false;
            uint8_t b1 = s[i + 1];
            uint8_t b2 = s[i + 2];
            if ((b1 & 0xC0U) != 0x80U || (b2 & 0xC0U) != 0x80U) return false;
            if (b0 == 0xE0U && b1 < 0xA0U) return false; /* overlong */
            if (b0 == 0xEDU && b1 >= 0xA0U) return false; /* surrogate U+D800..U+DFFF */
            i += 3;
        } else if (b0 >= 0xF0U && b0 <= 0xF4U) {
            if (i + 3 >= len) return false;
            uint8_t b1 = s[i + 1];
            uint8_t b2 = s[i + 2];
            uint8_t b3 = s[i + 3];
            if ((b1 & 0xC0U) != 0x80U || (b2 & 0xC0U) != 0x80U || (b3 & 0xC0U) != 0x80U) {
                return false;
            }
            if (b0 == 0xF0U && b1 < 0x90U) return false; /* overlong */
            if (b0 == 0xF4U && b1 > 0x8FU) return false; /* > U+10FFFF */
            i += 4;
        } else {
            return false;
        }
    }
    return true;
}
#endif

static inline size_t am_utf8_codepoints(const uint8_t *s, size_t len) {
    size_t count = 0;
    for (size_t i = 0; i < len; ++i) {
        if ((s[i] & 0xC0U) != 0x80U) {
            count += 1;
        }
    }
    return count;
}

/* Returns largest valid UTF-8 prefix length <= max_bytes (input must be valid UTF-8). */
static inline size_t am_utf8_truncate_len(const uint8_t *s, size_t len, size_t max_bytes) {
    if (len <= max_bytes) {
        return len;
    }
    size_t n = max_bytes;
    while (n > 0 && (s[n] & 0xC0U) == 0x80U) {
        n -= 1;
    }
    return n;
}

/* ========================================================================= */
/* Normative I_MOB (signed 59-bit) checked arithmetic (zero C11 UB)          */
/* ========================================================================= */

#define AM_I_MOB_MIN (-INT64_C(288230376151711744)) /* -2^58 */
#define AM_I_MOB_MAX ( INT64_C(288230376151711743)) /*  2^58 - 1 */

static inline bool am_i_mob_in_range(int64_t x) {
    return x >= AM_I_MOB_MIN && x <= AM_I_MOB_MAX;
}

static inline bool am_mob_add(int64_t a, int64_t b, int64_t *out) {
    if (!am_i_mob_in_range(a) || !am_i_mob_in_range(b)) return false;
    int64_t r = a + b; /* |a|+|b| <= 2^59 << INT64_MAX: zero signed overflow UB */
    if (!am_i_mob_in_range(r)) return false;
    *out = r;
    return true;
}

static inline bool am_mob_sub(int64_t a, int64_t b, int64_t *out) {
    if (!am_i_mob_in_range(a) || !am_i_mob_in_range(b)) return false;
    int64_t r = a - b; /* |a|+|b| <= 2^59 << INT64_MAX: zero signed overflow UB */
    if (!am_i_mob_in_range(r)) return false;
    *out = r;
    return true;
}

static inline uint64_t am_abs_u64(int64_t x) {
    return (x >= 0) ? (uint64_t)x : ((uint64_t)(-(x + 1)) + 1ULL);
}

/* Sign-aware pre-operation overflow check per TOUCH.md §2.2. */
static inline bool am_mob_mul(int64_t a, int64_t b, int64_t *out) {
    if (!am_i_mob_in_range(a) || !am_i_mob_in_range(b)) return false;
    if (a == 0 || b == 0) {
        *out = 0;
        return true;
    }
    bool same_sign = ((a > 0) == (b > 0));
    uint64_t ua = am_abs_u64(a);
    uint64_t ub = am_abs_u64(b);
    uint64_t limit = same_sign ? ((1ULL << 58) - 1ULL) : (1ULL << 58);
    if (ub > limit / ua) {
        return false;
    }
    uint64_t prod = ua * ub;
    if (same_sign) {
        *out = (int64_t)prod;
    } else {
        *out = -(int64_t)(prod - 1ULL) - 1;
    }
    return true;
}

/* Returns 0 on OK, -3 on div-by-zero, -2 on overflow. */
static inline int am_mob_div_trunc(int64_t a, int64_t b, int64_t *out) {
    if (!am_i_mob_in_range(a) || !am_i_mob_in_range(b)) return -2;
    if (b == 0) return -3;
    if (a == AM_I_MOB_MIN && b == -1) return -2;
    *out = a / b;
    return 0;
}

/* Returns 0 on OK, -3 on div-by-zero (returns 0 directly on MIN % -1). */
static inline int am_mob_mod_trunc(int64_t a, int64_t b, int64_t *out) {
    if (!am_i_mob_in_range(a) || !am_i_mob_in_range(b)) return -2;
    if (b == 0) return -3;
    if (a == AM_I_MOB_MIN && b == -1) {
        *out = 0;
        return 0;
    }
    *out = a % b;
    return 0;
}

/* Returns 0 on OK, -4 on invalid shift count, -2 on overflow. */
static inline int am_mob_shl(int64_t a, int64_t s, int64_t *out) {
    if (!am_i_mob_in_range(a)) return -2;
    if (s < 0 || s > 58) return -4;
    if (s == 0) {
        *out = a;
        return 0;
    }
    int64_t lo = -(INT64_C(1) << (58 - s));
    int64_t hi = (INT64_C(1) << (58 - s)) - 1;
    if (a < lo || a > hi) return -2;
    *out = a * (INT64_C(1) << s);
    return 0;
}

/* Exact floor division by 2^s; returns 0 on OK, -4 on bad shift. */
static inline int am_mob_shr_arith(int64_t a, int64_t s, int64_t *out) {
    if (!am_i_mob_in_range(a)) return -2;
    if (s < 0 || s > 58) return -4;
    if (s == 0) {
        *out = a;
        return 0;
    }
    if (a >= 0) {
        *out = (int64_t)((uint64_t)a >> (unsigned)s);
    } else {
        uint64_t q = ((uint64_t)(-(a + 1)) >> (unsigned)s) + 1ULL;
        *out = -(int64_t)(q - 1ULL) - 1;
    }
    return 0;
}

/* Logical right shift on explicit 59-bit two's-complement width. */
static inline int am_mob_shr_log(int64_t a, int64_t s, int64_t *out) {
    if (!am_i_mob_in_range(a)) return -2;
    if (s < 0 || s > 58) return -4;
    if (s == 0) {
        *out = a;
        return 0;
    }
    uint64_t mask59 = (1ULL << 59) - 1ULL;
    uint64_t u59 = (a >= 0)
        ? (uint64_t)a
        : (((1ULL << 59) - (uint64_t)(-(a + 1)) - 1ULL) & mask59);
    *out = (int64_t)(u59 >> (unsigned)s);
    return 0;
}

/*
 * Exact portable 64x64 -> 128-bit floor((a * b) / d) for non-negative inputs
 * (d > 0), implemented with portable 32-bit limbs (zero __int128 dependency,
 * zero overflow UB). Caller ensures quotient fits in uint64_t.
 */
#if defined(AM_COLD_OUTLINE)
uint64_t am_muldiv_floor_u64(uint64_t a, uint64_t b, uint64_t d);
#endif
#if !defined(AM_COLD_OUTLINE) || defined(AM_NATIVE_OUTLINE_IMPL)
AM_COLD_LINK uint64_t am_muldiv_floor_u64(uint64_t a, uint64_t b, uint64_t d) {
    uint64_t a_lo = a & 0xFFFFFFFFULL, a_hi = a >> 32;
    uint64_t b_lo = b & 0xFFFFFFFFULL, b_hi = b >> 32;
    uint64_t p0 = a_lo * b_lo, p1 = a_lo * b_hi, p2 = a_hi * b_lo, p3 = a_hi * b_hi;
    uint64_t mid = (p0 >> 32) + (p1 & 0xFFFFFFFFULL) + (p2 & 0xFFFFFFFFULL);
    uint64_t lo = (p0 & 0xFFFFFFFFULL) | (mid << 32);
    uint64_t hi = p3 + (p1 >> 32) + (p2 >> 32) + (mid >> 32);
    if (hi == 0) return lo / d;
    uint64_t q = 0, rem = hi % d;
    for (int i = 63; i >= 0; --i) {
        uint64_t bit = (lo >> (unsigned)i) & 1ULL;
        bool carry = (rem >> 63) != 0;
        rem = (rem << 1) | bit;
        if (carry || rem >= d) { rem -= d; q |= (1ULL << (unsigned)i); }
    }
    return q;
}
#endif

static inline int64_t am_clamp_i64(int64_t x, int64_t lo, int64_t hi) {
    if (x < lo) return lo;
    if (x > hi) return hi;
    return x;
}

static inline int32_t am_clamp_i32(int32_t x, int32_t lo, int32_t hi) {
    if (x < lo) return lo;
    if (x > hi) return hi;
    return x;
}

/* Saturating int64 add/sub: identical to plain arithmetic whenever the exact
 * result is representable, and pinned to INT64_MIN/INT64_MAX instead of
 * signed-overflow UB otherwise. Used by geometry helpers that may see
 * unvalidated wire values (R15 H-2). */
static inline int64_t am_sat_add_i64(int64_t a, int64_t b) {
    if (b > 0 && a > INT64_MAX - b) return INT64_MAX;
    if (b < 0 && a < INT64_MIN - b) return INT64_MIN;
    return a + b;
}

static inline int64_t am_sat_sub_i64(int64_t a, int64_t b) {
    if (b < 0 && a > INT64_MAX + b) return INT64_MAX;
    if (b > 0 && a < INT64_MIN + b) return INT64_MIN;
    return a - b;
}

/* ========================================================================= */
/* Freestanding SHA-256 and HMAC-SHA256 (FIPS 180-4 / RFC 2104)              */
/* ========================================================================= */

static inline uint32_t am_rotr32(uint32_t x, unsigned n) {
    return (x >> n) | (x << (32U - n));
}

#if defined(AM_WASM_OUTLINE_HELPERS) && !defined(AM_WASM_OUTLINE_IMPL)
void am_sha256_transform(uint32_t st[8], const uint8_t *blk);
#else
AM_SHARED(AM_OUT_LINK, void, am_sha256_transform, (uint32_t st[8], const uint8_t *blk)) {
    static const uint32_t k[64] = {
        0x428a2f98U, 0x71374491U, 0xb5c0fbcfU, 0xe9b5dba5U,
        0x3956c25bU, 0x59f111f1U, 0x923f82a4U, 0xab1c5ed5U,
        0xd807aa98U, 0x12835b01U, 0x243185beU, 0x550c7dc3U,
        0x72be5d74U, 0x80deb1feU, 0x9bdc06a7U, 0xc19bf174U,
        0xe49b69c1U, 0xefbe4786U, 0x0fc19dc6U, 0x240ca1ccU,
        0x2de92c6fU, 0x4a7484aaU, 0x5cb0a9dcU, 0x76f988daU,
        0x983e5152U, 0xa831c66dU, 0xb00327c8U, 0xbf597fc7U,
        0xc6e00bf3U, 0xd5a79147U, 0x06ca6351U, 0x14292967U,
        0x27b70a85U, 0x2e1b2138U, 0x4d2c6dfcU, 0x53380d13U,
        0x650a7354U, 0x766a0abbU, 0x81c2c92eU, 0x92722c85U,
        0xa2bfe8a1U, 0xa81a664bU, 0xc24b8b70U, 0xc76c51a3U,
        0xd192e819U, 0xd6990624U, 0xf40e3585U, 0x106aa070U,
        0x19a4c116U, 0x1e376c08U, 0x2748774cU, 0x34b0bcb5U,
        0x391c0cb3U, 0x4ed8aa4aU, 0x5b9cca4fU, 0x682e6ff3U,
        0x748f82eeU, 0x78a5636fU, 0x84c87814U, 0x8cc70208U,
        0x90befffaU, 0xa4506cebU, 0xbef9a3f7U, 0xc67178f2U
    };
    uint32_t w[64];
    for (int i = 0; i < 16; ++i) {
        w[i] = ((uint32_t)blk[i * 4] << 24) |
               ((uint32_t)blk[i * 4 + 1] << 16) |
               ((uint32_t)blk[i * 4 + 2] << 8) |
               ((uint32_t)blk[i * 4 + 3]);
    }
    for (int i = 16; i < 64; ++i) {
        uint32_t s0 = am_rotr32(w[i - 15], 7) ^ am_rotr32(w[i - 15], 18) ^ (w[i - 15] >> 3);
        uint32_t s1 = am_rotr32(w[i - 2], 17) ^ am_rotr32(w[i - 2], 19) ^ (w[i - 2] >> 10);
        w[i] = w[i - 16] + s0 + w[i - 7] + s1;
    }
    uint32_t a = st[0], b = st[1], c = st[2], d = st[3];
    uint32_t e = st[4], f = st[5], g = st[6], h = st[7];
    for (int i = 0; i < 64; ++i) {
        uint32_t s1 = am_rotr32(e, 6) ^ am_rotr32(e, 11) ^ am_rotr32(e, 25);
        uint32_t ch = (e & f) ^ ((~e) & g);
        uint32_t t1 = h + s1 + ch + k[i] + w[i];
        uint32_t s0 = am_rotr32(a, 2) ^ am_rotr32(a, 13) ^ am_rotr32(a, 22);
        uint32_t maj = (a & b) ^ (a & c) ^ (b & c);
        uint32_t t2 = s0 + maj;
        h = g; g = f; f = e; e = d + t1;
        d = c; c = b; b = a; a = t1 + t2;
    }
    st[0] += a; st[1] += b; st[2] += c; st[3] += d;
    st[4] += e; st[5] += f; st[6] += g; st[7] += h;
}
#endif

typedef struct {
    uint32_t st[8];
    uint64_t bits;
    uint8_t buf[64];
    size_t len;
} AmSha256Ctx;

static inline void am_sha256_init(AmSha256Ctx *ctx) {
    ctx->st[0] = 0x6a09e667U; ctx->st[1] = 0xbb67ae85U;
    ctx->st[2] = 0x3c6ef372U; ctx->st[3] = 0xa54ff53aU;
    ctx->st[4] = 0x510e527fU; ctx->st[5] = 0x9b05688cU;
    ctx->st[6] = 0x1f83d9abU; ctx->st[7] = 0x5be0cd19U;
    ctx->bits = 0;
    ctx->len = 0;
}

static inline void am_sha256_update(AmSha256Ctx *ctx, const uint8_t *data, size_t n) {
    size_t off = 0;
    ctx->bits += (uint64_t)n * 8ULL;
    if (ctx->len > 0) {
        size_t take = 64 - ctx->len;
        if (take > n) take = n;
        am_memcpy(ctx->buf + ctx->len, data, take);
        ctx->len += take;
        off += take;
        if (ctx->len == 64) {
            am_sha256_transform(ctx->st, ctx->buf);
            ctx->len = 0;
        }
    }
    while (off + 64 <= n) {
        am_sha256_transform(ctx->st, data + off);
        off += 64;
    }
    if (off < n) {
        ctx->len = n - off;
        am_memcpy(ctx->buf, data + off, ctx->len);
    }
}

static inline void am_sha256_final(AmSha256Ctx *ctx, uint8_t out[32]) {
    ctx->buf[ctx->len++] = 0x80U;
    if (ctx->len > 56) {
        am_memset(ctx->buf + ctx->len, 0, 64 - ctx->len);
        am_sha256_transform(ctx->st, ctx->buf);
        ctx->len = 0;
    }
    am_memset(ctx->buf + ctx->len, 0, 56 - ctx->len);
    for (int i = 0; i < 8; ++i) {
        ctx->buf[56 + i] = (uint8_t)((ctx->bits >> (unsigned)(56 - i * 8)) & 0xFFULL);
    }
    am_sha256_transform(ctx->st, ctx->buf);
    for (int i = 0; i < 8; ++i) {
        out[i * 4 + 0] = (uint8_t)((ctx->st[i] >> 24) & 0xFFU);
        out[i * 4 + 1] = (uint8_t)((ctx->st[i] >> 16) & 0xFFU);
        out[i * 4 + 2] = (uint8_t)((ctx->st[i] >> 8) & 0xFFU);
        out[i * 4 + 3] = (uint8_t)(ctx->st[i] & 0xFFU);
    }
}

static inline void am_sha256(const uint8_t *data, size_t n, uint8_t out[32]) {
    AmSha256Ctx ctx;
    am_sha256_init(&ctx);
    am_sha256_update(&ctx, data, n);
    am_sha256_final(&ctx, out);
}

static inline void am_hmac_sha256(const uint8_t *key, size_t key_len,
                                  const uint8_t *msg, size_t msg_len,
                                  uint8_t out[32]) {
    uint8_t k_blk[64];
    am_memset(k_blk, 0, sizeof(k_blk));
    if (key_len > 64) {
        am_sha256(key, key_len, k_blk);
    } else {
        am_memcpy(k_blk, key, key_len);
    }
    uint8_t ipad[64], opad[64];
    for (int i = 0; i < 64; ++i) {
        ipad[i] = (uint8_t)(k_blk[i] ^ 0x36U);
        opad[i] = (uint8_t)(k_blk[i] ^ 0x5CU);
    }
    uint8_t inner[32];
    AmSha256Ctx ctx;
    am_sha256_init(&ctx);
    am_sha256_update(&ctx, ipad, 64);
    am_sha256_update(&ctx, msg, msg_len);
    am_sha256_final(&ctx, inner);

    am_sha256_init(&ctx);
    am_sha256_update(&ctx, opad, 64);
    am_sha256_update(&ctx, inner, 32);
    am_sha256_final(&ctx, out);
}

#ifdef __cplusplus
}
#endif

#endif /* ALIEN_TOUCH_MEM_H */
