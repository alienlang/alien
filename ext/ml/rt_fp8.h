#ifndef ALIEN_ML_RT_FP8_H
#define ALIEN_ML_RT_FP8_H

/* OCP E4M3FN FP8 codec, row packer, and policy helpers (thin C shell).
 * Fast inline rt_fp8_decode stays here for hot TBE loops and RT_FP8_DECODE_ONLY / PTX extractors;
 * bit-exact E4M3FN encode, per-row packing, and policy logic live in freestanding Typed Alien-S
 * (ext/ml/kernels/rt_path_wire_leaves.aln). */
#include <float.h>
#include <math.h>
#include <stdbool.h>
#include <stdint.h>
#include <string.h>

#define RT_FP8_MAX 448.0f
enum { RT_TBE_FP8 = 9 };

/* Fast inline branchless OCP E4M3FN byte -> binary32 decode (zero per-byte FFI call on hot TBE loops). */
static inline float rt_fp8_decode(uint8_t code) {
    uint32_t sign = ((uint32_t)code & 0x80u) << 24;
    uint32_t mag = (uint32_t)(code & 0x7Fu);
    if (mag == 0x7Fu) {
        uint32_t w = sign | 0x7FC00000u;
        float v;
        memcpy(&v, &w, sizeof(v));
        return v;
    }
    if (mag < 8u) {
        float v = (float)mag * 0x1p-9f;
        uint32_t w;
        memcpy(&w, &v, sizeof(w));
        w |= sign;
        memcpy(&v, &w, sizeof(v));
        return v;
    }
    uint32_t w = sign | ((mag + 960u) << 20);
    float v;
    memcpy(&v, &w, sizeof(v));
    return v;
}

#define RT_FP8_PTX_DECODE(q, f) \
    "  { .reg .b32 fp8_mag, fp8_bits, fp8_sign; .reg .pred fp8_sub, fp8_nan; .reg .f32 fp8_v;\n" \
    "    and.b32 fp8_mag, " q ", 127; and.b32 fp8_sign, " q ", 128; shl.b32 fp8_sign, fp8_sign, 24;\n" \
    "    setp.lt.u32 fp8_sub, fp8_mag, 8; setp.eq.u32 fp8_nan, fp8_mag, 127;\n" \
    "    add.u32 fp8_bits, fp8_mag, 960; shl.b32 fp8_bits, fp8_bits, 20;\n" \
    "    @fp8_sub cvt.rn.f32.u32 fp8_v, fp8_mag; @fp8_sub mul.rn.f32 fp8_v, fp8_v, 0f3b000000; @fp8_sub mov.b32 fp8_bits, fp8_v;\n" \
    "    @fp8_nan mov.b32 fp8_bits, 0x7fc00000; or.b32 fp8_bits, fp8_bits, fp8_sign; mov.b32 " f ", fp8_bits; }\n"

#define RT_FP8_PTX_NATIVE_DECODE(q, f) \
    "  { .reg .b16 code, lo, hi; .reg .b32 pair;\n" \
    "    cvt.u16.u32 code, " q "; cvt.rn.f16x2.e4m3x2 pair, code;\n" \
    "    mov.b32 {lo, hi}, pair; cvt.f32.f16 " f ", lo; }\n"

#if !defined(RT_FP8_DECODE_ONLY) && !defined(RT_CUDA_PLAN_OPS_PTX_ONLY)
#ifdef ALIEN_ML_HAVE_W2C_LEAVES
extern int64_t fp8_as_encode_f64_bits(int64_t bits);
extern int64_t fp8_as_pack_row(const uint8_t *src, int64_t slen, uint8_t *dst, int64_t dlen, uint8_t *sc, int64_t sclen);
extern int64_t fp8_as_mode_is_fp8(const uint8_t *mode, int64_t mlen);
extern int64_t fp8_as_native_allowed(const uint8_t *opt, int64_t olen, int64_t arch, int64_t is_mock);
#else
#error "ext/ml/rt_fp8.h requires -DALIEN_ML_HAVE_W2C_LEAVES + rt_path_wire_leaves.o"
#endif

static inline bool rt_is_fp8(const char *mode) {
    return mode && fp8_as_mode_is_fp8((const uint8_t *)mode, (int64_t)strlen(mode)) != 0;
}
static inline bool rt_fp8_native_allowed(const char *opt, int arch, bool is_mock) {
    return opt && fp8_as_native_allowed((const uint8_t *)opt, (int64_t)strlen(opt), arch, is_mock ? 1 : 0) != 0;
}
static inline bool rt_tbe_quant_valid(int kind) { return kind == 4 || kind == 8 || kind == RT_TBE_FP8; }
static inline int rt_tbe_quant_params(int kind) { return kind == RT_TBE_FP8 ? 1 : 2; }
static inline int64_t rt_tbe_quant_stride(int kind, int64_t cols) { return kind == 4 ? cols / 2 + (cols & 1) : cols; }

static inline uint8_t rt_fp8_encode(double x) {
    int64_t raw;
    memcpy(&raw, &x, sizeof(raw));
    return (uint8_t)fp8_as_encode_f64_bits(raw);
}

static inline void rt_fp8_pack_row(const float *src, int64_t cols, uint8_t *dst, float *scale) {
    uint8_t z = 0;
    if (cols > INT64_MAX / 4) {
        if (scale) *scale = 1.0f;
        return;
    }
    int64_t n = cols > 0 ? cols : 0;
    (void)fp8_as_pack_row(n ? (const uint8_t *)src : &z, n * 4, n ? dst : &z, n, (uint8_t *)scale, 4);
}
#endif

#endif
