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
#define AM_MEM_BULK 0
#else
#if defined(AM_WASM_AOT_ONLY) && defined(__wasm32__) && defined(__wasm_bulk_memory__)
/* memory.copy and memory.fill accept a zero length. */
static inline void *am_memcpy(void *dst, const void *src, size_t n) {
    __builtin_memcpy(dst, src, n);
    return dst;
}
#define AM_MEM_BULK 1
#elif defined(AM_WASM_OUTLINE_HELPERS) && !defined(AM_WASM_OUTLINE_IMPL)
void *am_memcpy(void *dst, const void *src, size_t n);
void *am_memmove(void *dst, const void *src, size_t n);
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
    for (size_t i = 0; i < n; ++i) {
        d[i] = (uint8_t)v;
    }
    return dst;
}
#endif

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

/* ========================================================================= */
/* Explicit little-endian wire readers/writers (zero unaligned struct casts) */
/* ========================================================================= */

/* Two's complement without implementation-defined casts. */
static inline int64_t am_u64_to_i64(uint64_t u) {
    if (u <= (uint64_t)INT64_MAX) return (int64_t)u;
    return -(int64_t)(~u) - 1;
}

static inline int32_t am_u32_to_i32(uint32_t u) {
    if (u <= 0x7FFFFFFFU) return (int32_t)u;
    return -(int32_t)(~u) - 1;
}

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
    return am_u32_to_i32(am_rd_u32(p));
}

static inline int64_t am_rd_i64(const uint8_t *p) {
    return am_u64_to_i64(am_rd_u64(p));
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
    am_wr_u32(p, (uint32_t)v);
}

static inline void am_wr_i64(uint8_t *p, int64_t v) {
    am_wr_u64(p, (uint64_t)v);
}
#endif

/* ========================================================================= */
/* Strict length-delimited RFC 3629 UTF-8 validation (allows embedded U+0000)*/
/* ========================================================================= */

#pragma GCC visibility push(hidden)
int64_t am_codec_s_utf8(const uint8_t *s_base, int64_t s_len);
#pragma GCC visibility pop
static inline bool am_utf8_valid(const uint8_t *s, size_t len) {
    return am_codec_s_utf8(s, (int64_t)len) != 0;
}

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

/* Returns 0 on OK, -3 on div-by-zero. A 59-bit MIN % -1 is 0 in int64_t. */
static inline int am_mob_mod_trunc(int64_t a, int64_t b, int64_t *out) {
    if (!am_i_mob_in_range(a) || !am_i_mob_in_range(b)) return -2;
    if (b == 0) return -3;
    *out = a % b;
    return 0;
}

/* Returns 0 on OK, -4 on invalid shift count, -2 on overflow. */
static inline int am_mob_shl(int64_t a, int64_t s, int64_t *out) {
    if (!am_i_mob_in_range(a)) return -2;
    if (s < 0 || s > 58) return -4;
    int64_t hi = (INT64_C(1) << (58 - s)) - 1;
    if (a < -hi - 1 || a > hi) return -2;
    *out = a * (INT64_C(1) << s);
    return 0;
}

/* Exact floor division by 2^s; returns 0 on OK, -4 on bad shift. */
static inline int am_mob_shr_arith(int64_t a, int64_t s, int64_t *out) {
    if (!am_i_mob_in_range(a)) return -2;
    if (s < 0 || s > 58) return -4;
    *out = a >= 0 ? a >> s : -(-(a + 1) >> s) - 1;
    return 0;
}

/* Logical right shift on explicit 59-bit two's-complement width. */
static inline int am_mob_shr_log(int64_t a, int64_t s, int64_t *out) {
    if (!am_i_mob_in_range(a)) return -2;
    if (s < 0 || s > 58) return -4;
    *out = s == 0 ? a : (int64_t)(((uint64_t)a & ((1ULL << 59) - 1ULL)) >> s);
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

#pragma GCC visibility push(hidden)
int64_t am_codec_s_sha256(const uint8_t *msg_base, int64_t msg_len, const uint8_t *prefix_base, int64_t prefix_len,
                          uint8_t *out_base, int64_t out_len, uint8_t *work_base, int64_t work_len,
                          uint8_t *tail_base, int64_t tail_len);
#pragma GCC visibility pop

static inline void am_sha256(const uint8_t *data, size_t n, uint8_t out[32]) {
    uint8_t work[288], tail[64];
    am_codec_s_sha256(data, (int64_t)n, NULL, 0, out, 32, work, sizeof(work), tail, sizeof(tail));
}

#ifndef ALIEN_TOUCH_RELEASE
#pragma GCC visibility push(hidden)
int64_t am_reload_s_hmac_pad(uint8_t *pad_base, int64_t pad_len, int64_t outer);
int64_t am_reload_s_hmac_wipe(uint8_t *pad_base, int64_t pad_len, uint8_t *inner_base, int64_t inner_len,
                              uint8_t *work_base, int64_t work_len, uint8_t *tail_base, int64_t tail_len);
#pragma GCC visibility pop

/* Typed Alien-S cannot call across object modules on Wasm32; sequence the common SHA leaf here. */
static inline void am_hmac_sha256(const uint8_t *key, size_t key_len,
                                  const uint8_t *msg, size_t msg_len, uint8_t out[32]) {
    uint8_t pad[64] = {0}, inner[32], work[288], tail[64];
    if (key_len > sizeof(pad)) am_codec_s_sha256(key, (int64_t)key_len, NULL, 0, pad, 32, work, 288, tail, 64);
    else if (key_len != 0) am_memcpy(pad, key, key_len);
    am_reload_s_hmac_pad(pad, 64, 0);
    am_codec_s_sha256(msg, (int64_t)msg_len, pad, 64, inner, 32, work, 288, tail, 64);
    am_reload_s_hmac_pad(pad, 64, 1);
    am_codec_s_sha256(inner, 32, pad, 64, out, 32, work, 288, tail, 64);
    am_reload_s_hmac_wipe(pad, 64, inner, 32, work, 288, tail, 64);
}
#endif

#ifdef __cplusplus
}
#endif

#endif /* ALIEN_TOUCH_MEM_H */
