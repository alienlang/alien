#ifndef ALIEN_ML_RT_FP8_H
#define ALIEN_ML_RT_FP8_H

#include <float.h>
#include <math.h>
#include <stdbool.h>
#include <stdint.h>
#include <string.h>

#define RT_FP8_MAX 448.0f
/* Internal tag only; the wire format uses a name, never the numeric tag. */
enum { RT_TBE_FP8 = 9 };

static inline bool rt_is_fp8(const char *mode) {
    return mode && (strcmp(mode, "fp8") == 0 || strcmp(mode, "e4m3") == 0 ||
                    strcmp(mode, "e4m3fn") == 0);
}

/* Tensor cores can accumulate at reduced precision. Keep native CUDA FP8
 * experimental and never select its PTX for mocks or devices below Ada. */
static inline bool rt_fp8_native_allowed(const char *opt, int arch, bool is_mock) {
    return !is_mock && arch >= 89 && opt && strcmp(opt, "1") == 0;
}

static inline bool rt_tbe_quant_valid(int kind) {
    return kind == 4 || kind == 8 || kind == RT_TBE_FP8;
}

static inline int rt_tbe_quant_params(int kind) { return kind == RT_TBE_FP8 ? 1 : 2; }

static inline int64_t rt_tbe_quant_stride(int kind, int64_t cols) {
    return kind == 4 ? cols / 2 + (cols & 1) : cols;
}

/* OCP E4M3 has no infinity, uses exponent 15 for finite values, and reserves
 * only the all-ones magnitude for NaN. Preserve the signs of zero and NaN. */
static inline float rt_fp8_decode(uint8_t code) {
    uint32_t sign = (uint32_t)(code & 128u) << 24;
    uint32_t mag = code & 127u;
    uint32_t word;
    if (mag == 127u) {
        word = 0x7fc00000u;
    } else if (mag < 8u) {
        float value = (float)mag * 0x1p-9f;
        memcpy(&word, &value, sizeof(word));
    } else {
        word = (mag + (120u << 3)) << 20;
    }
    word |= sign;
    float value;
    memcpy(&value, &word, sizeof(value));
    return value;
}

/* Encode with saturation and explicit RNE (independent of the fenv rounding
 * mode). Accept double so row packing needn't round the normalized value to
 * binary32 before its final FP8 rounding. */
static inline uint8_t rt_fp8_encode(double x) {
    uint8_t sign = signbit(x) ? 128u : 0u;
    double mag = fabs(x);
    if (isnan(mag)) return sign | 127u;
    if (mag >= RT_FP8_MAX) return sign | 126u;
    if (mag <= 0x1p-10) return sign;
    if (mag < 0x1p-6) {
        double units = mag * 512.0;
        unsigned lo = (unsigned)units;
        double frac = units - lo;
        return sign | (uint8_t)(lo + (frac > 0.5 || (frac == 0.5 && (lo & 1u))));
    }
    uint64_t raw;
    memcpy(&raw, &mag, sizeof(raw));
    unsigned lo = (unsigned)(raw >> 49) - ((1023u - 7u) << 3);
    uint64_t tail = raw & ((UINT64_C(1) << 49) - 1);
    const uint64_t half = UINT64_C(1) << 48;
    return sign | (uint8_t)(lo + (tail > half || (tail == half && (lo & 1u))));
}

/* One symmetric binary32 scale per row/output channel. Ignore non-finites
 * when finding the range, preserve NaNs, and saturate infinities. */
static inline void rt_fp8_pack_row(const float *src, int64_t cols, uint8_t *dst, float *scale) {
    float amax = 0.0f;
    for (int64_t c = 0; c < cols; ++c)
        if (isfinite(src[c]) && fabsf(src[c]) > amax) amax = fabsf(src[c]);
    float s = amax == 0.0f ? 1.0f : (float)((double)amax / RT_FP8_MAX);
    if (s == 0.0f) s = FLT_TRUE_MIN;
    if ((double)s * RT_FP8_MAX > FLT_MAX) s = nextafterf(s, 0.0f);
    *scale = s;
    for (int64_t c = 0; c < cols; ++c) dst[c] = rt_fp8_encode((double)src[c] / (double)s);
}

/* Inline software PTX decode shared by pooling and GEMM. The enclosing
 * kernel supplies a byte in a .b32 and a destination .f32 register. */
#define RT_FP8_PTX_DECODE(q, f) \
    "  { .reg .b32 fp8_mag, fp8_bits, fp8_sign; .reg .pred fp8_sub, fp8_nan; .reg .f32 fp8_v;\n" \
    "    and.b32 fp8_mag, " q ", 127; and.b32 fp8_sign, " q ", 128; shl.b32 fp8_sign, fp8_sign, 24;\n" \
    "    setp.lt.u32 fp8_sub, fp8_mag, 8; setp.eq.u32 fp8_nan, fp8_mag, 127;\n" \
    "    add.u32 fp8_bits, fp8_mag, 960; shl.b32 fp8_bits, fp8_bits, 20;\n" \
    "    @fp8_sub cvt.rn.f32.u32 fp8_v, fp8_mag; @fp8_sub mul.rn.f32 fp8_v, fp8_v, 0f3b000000; @fp8_sub mov.b32 fp8_bits, fp8_v;\n" \
    "    @fp8_nan mov.b32 fp8_bits, 0x7fc00000; or.b32 fp8_bits, fp8_bits, fp8_sign; mov.b32 " f ", fp8_bits; }\n"

/* CUDA 8.9+ can convert packed FP8 with a native instruction. The upper
 * input byte is zero, and the lower f16 lane is an exact E4M3 decode. */
#define RT_FP8_PTX_NATIVE_DECODE(q, f) \
    "  { .reg .b16 code, lo, hi; .reg .b32 pair;\n" \
    "    cvt.u16.u32 code, " q "; cvt.rn.f16x2.e4m3x2 pair, code;\n" \
    "    mov.b32 {lo, hi}, pair; cvt.f32.f16 " f ", lo; }\n"

#endif
