/* Exhaustive C unit + parity + validation + mock CUDA/CUDA-Graph capture test suite
 * for ext/ml/rt_cublaslt_fp8.h and ext/ml/rt_ffi_fp8_lt.h via libalien_ml_rt.so.
 *
 * Usage:
 *   test_rt_fp8_lt [path/to/mock_libcuda.so]
 * (When mock_libcuda.so is supplied, ensure LD_LIBRARY_PATH includes a mock or real
 * libcublasLt.so.12 for the CUDA-Graph capture safety checks.)
 */
#define _GNU_SOURCE
#include <float.h>
#include <limits.h>
#include <math.h>
#include <stdbool.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>

#include "rt_dlpack.h"
#include "rt_ffi_api.h"

#define CHECK(cond)                                                                                \
    do {                                                                                           \
        if (!(cond)) {                                                                             \
            fprintf(stderr, "[FAIL] %s:%d: check failed: %s (last_err='%s')\n", __FILE__,          \
                    __LINE__, #cond, alien_ml_ffi_last_error());                                   \
            exit(1);                                                                               \
        }                                                                                          \
    } while (0)

static float ref_bf16_to_f32(uint16_t b) {
    uint32_t u = (uint32_t)b << 16;
    float f;
    memcpy(&f, &u, sizeof(f));
    return f;
}

static uint16_t ref_f32_to_bf16(float f) {
    uint32_t u;
    memcpy(&u, &f, sizeof(u));
    if ((u & 0x7fffffffu) > 0x7f800000u) return (uint16_t)((u >> 16) | 0x0040u);
    uint32_t lsb = (u >> 16) & 1u;
    u += 0x7fffu + lsb;
    return (uint16_t)(u >> 16);
}

static float ref_f16_to_f32(uint16_t h) {
    uint32_t sign = ((uint32_t)h & 0x8000u) << 16;
    uint32_t exp = ((uint32_t)h >> 10) & 0x1fu;
    uint32_t mant = (uint32_t)h & 0x03ffu;
    uint32_t bits;
    if (exp == 0u) {
        if (mant == 0u) {
            bits = sign;
        } else {
            float v = (float)mant * 0x1p-24f;
            memcpy(&bits, &v, sizeof(bits));
            bits |= sign;
        }
    } else if (exp == 31u) {
        bits = sign | 0x7f800000u | (mant ? (0x00400000u | (mant << 13)) : 0u);
    } else {
        bits = sign | ((exp + 112u) << 23) | (mant << 13);
    }
    float f;
    memcpy(&f, &bits, sizeof(f));
    return f;
}

static uint16_t ref_f32_to_f16(float f) {
    uint32_t u;
    memcpy(&u, &f, sizeof(u));
    uint32_t sign = (u >> 16) & 0x8000u;
    uint32_t mag = u & 0x7fffffffu;
    if (mag > 0x7f800000u) return (uint16_t)(sign | 0x7e00u | ((mag >> 13) & 0x01ffu));
    if (mag >= 0x47800000u) return (uint16_t)(sign | 0x7c00u);
    if (mag < 0x38800000u) {
        uint32_t exp = mag >> 23;
        if (exp < 102u) return (uint16_t)sign;
        uint32_t sig = (mag & 0x007fffffu) | 0x00800000u;
        uint32_t shift = 126u - exp;
        uint32_t m = sig >> shift;
        uint32_t rem = sig << (32u - shift);
        if (rem > 0x80000000u || (rem == 0x80000000u && (m & 1u))) m++;
        return (uint16_t)(sign | m);
    }
    uint32_t exp = ((mag >> 23) - 112u) << 10;
    uint32_t mant = (mag & 0x007fffffu) >> 13;
    uint32_t res = exp | mant;
    uint32_t rem = mag & 0x00001fffu;
    if (rem > 0x00001000u || (rem == 0x00001000u && (res & 1u))) res++;
    return (uint16_t)(sign | res);
}

static float ref_e4m3_to_f32(uint8_t b) {
    uint32_t sign = ((uint32_t)b & 0x80u) << 24;
    uint32_t mag = (uint32_t)b & 0x7fu;
    if (mag == 0x7fu) {
        uint32_t q = 0x7fc00000u;
        float f;
        memcpy(&f, &q, sizeof(f));
        return f;
    }
    if (mag == 0u) {
        float f;
        memcpy(&f, &sign, sizeof(f));
        return f;
    }
    uint32_t e = mag >> 3;
    uint32_t m = mag & 7u;
    if (e == 0u) {
        float v = (float)m * 0x1p-9f;
        return (b & 0x80u) ? -v : v;
    }
    uint32_t bits = sign | ((e + 120u) << 23) | (m << 20);
    float f;
    memcpy(&f, &bits, sizeof(f));
    return f;
}

static float ref_e5m2_to_f32(uint8_t b) {
    return ref_f16_to_f32((uint16_t)((uint32_t)b << 8));
}

static uint8_t ref_f32_to_e4m3_exact(float x) {
    if (isnan(x)) return 0x7fu;
    uint32_t u;
    memcpy(&u, &x, sizeof(u));
    uint8_t sign = (u & 0x80000000u) ? 0x80u : 0x00u;
    double ax = fabs((double)x);
    if (ax >= 448.0) return (uint8_t)(sign | 0x7eu);
    uint8_t best = 0u;
    double best_d = DBL_MAX;
    for (uint8_t c = 0u; c <= 0x7eu; ++c) {
        double v = fabs((double)ref_e4m3_to_f32(c));
        double d = fabs(ax - v);
        if (d < best_d || (d == best_d && (c & 1u) == 0u)) {
            best_d = d;
            best = c;
        }
    }
    return (uint8_t)(sign | best);
}

static uint8_t ref_f32_to_e5m2_exact(float x) {
    if (isnan(x)) return 0x7fu;
    uint32_t u;
    memcpy(&u, &x, sizeof(u));
    uint8_t sign = (u & 0x80000000u) ? 0x80u : 0x00u;
    double ax = fabs((double)x);
    if (ax >= 57344.0) return (uint8_t)(sign | 0x7bu);
    uint8_t best = 0u;
    double best_d = DBL_MAX;
    for (uint8_t c = 0u; c <= 0x7bu; ++c) {
        double v = fabs((double)ref_e5m2_to_f32(c));
        double d = fabs(ax - v);
        if (d < best_d || (d == best_d && (c & 1u) == 0u)) {
            best_d = d;
            best = c;
        }
    }
    return (uint8_t)(sign | best);
}

static uint64_t up_buf(RtFfiState *st, int32_t dtype, const void *src, int64_t numel) {
    uint64_t h = 0;
    CHECK(alien_ml_ffi_upload(st, dtype, src, numel, &h) == RT_FFI_OK && h != 0);
    return h;
}

static uint64_t up_zeros(RtFfiState *st, int32_t dtype, int64_t numel, size_t eb) {
    size_t nb = (size_t)numel * eb;
    void *z = calloc(nb ? nb : 1, 1);
    CHECK(z != NULL);
    uint64_t h = up_buf(st, dtype, z, numel);
    free(z);
    return h;
}

static void dl_buf(RtFfiState *st, uint64_t h, void *dst, uint64_t nbytes) {
    uint64_t got = 0;
    CHECK(alien_ml_ffi_download(st, h, dst, nbytes, &got) == RT_FFI_OK && got == nbytes);
}

/* 1. Exhaustive 256-pattern OFP8 E4M3FN & E5M2 decode and encode verification through public ABI. */
static void test_cpu_fp8_codecs(RtFfiState *st) {
    uint8_t all_bytes[256];
    for (int i = 0; i < 256; ++i) all_bytes[i] = (uint8_t)i;
    uint8_t one_e4 = ref_f32_to_e4m3_exact(1.0f); /* 0x38 */
    CHECK(one_e4 == 0x38u);

    uint64_t ha = up_buf(st, RT_FFI_U8, all_bytes, 256);
    uint64_t hb = up_buf(st, RT_FFI_U8, &one_e4, 1);
    uint64_t hd_f32 = up_zeros(st, RT_FFI_F32, 256, 4);

    /* Decode all 256 E4M3FN and E5M2 codes via [256, 1] x [1, 1] -> F32. */
    for (int mode = 0; mode < 2; ++mode) {
        uint32_t adt = (mode == 0) ? RT_FFI_FP8_DT_E4M3 : RT_FFI_FP8_DT_E5M2;
        RtFfiFp8LtGemmDesc gd;
        memset(&gd, 0, sizeof(gd));
        gd.a_h = ha;
        gd.b_h = hb;
        gd.d_h = hd_f32;
        gd.M = 256;
        gd.N = 1;
        gd.K = 1;
        gd.alpha = 1.0f;
        gd.beta = 0.0f;
        gd.a_dtype = adt;
        gd.b_dtype = RT_FFI_FP8_DT_E4M3;
        gd.d_dtype = RT_FFI_FP8_DT_F32;
        gd.epilogue = RT_FFI_FP8_EPI_NONE;
        gd.scale_mode = RT_FFI_FP8_SCALE_NONE;
        gd.trans_a = 0;
        gd.trans_b = 1;
        CHECK(alien_ml_ffi_fp8_lt_gemm_ex(st, &gd) == RT_FFI_OK);

        float got[256];
        dl_buf(st, hd_f32, got, sizeof(got));
        for (int i = 0; i < 256; ++i) {
            float ref = (mode == 0) ? ref_e4m3_to_f32((uint8_t)i) : ref_e5m2_to_f32((uint8_t)i);
            if (isnan(ref)) {
                CHECK(isnan(got[i]));
            } else if (ref == 0.0f) {
                /* GEMM accumulator starts at +0.0, so (+0.0) + (-0.0)*1.0 == +0.0 in IEEE-754. */
                CHECK(got[i] == 0.0f);
            } else {
                uint32_t bg, br;
                memcpy(&bg, &got[i], 4);
                memcpy(&br, &ref, 4);
                CHECK(bg == br);
            }
        }
    }

    /* Encode edge values (ties, subnormals, overflow saturation, -0.0, +/-Inf, NaN) via bias -> FP8 D. */
    const float edges[] = {
        0.0f, -0.0f, 1e-30f, -1e-30f,
        0x1p-17f, 0x1p-16f, 1.5f * 0x1p-16f, 0x1p-15f, 0x1p-14f,
        0x1p-10f, 1.5f * 0x1p-10f, 0x1p-9f, 0x1p-8f, 0x1p-7f, 0x1p-6f,
        0.0625f, 0.125f, 0.25f, 0.5f, 1.0f, -1.0f,
        1.0625f, 1.125f, 1.1875f, 1.25f, 1.375f, 1.5f, 1.75f, 1.875f,
        240.0f, 448.0f, 464.0f, 480.0f, -448.0f, -480.0f,
        57344.0f, 61440.0f, 65536.0f, -57344.0f, -65536.0f,
        INFINITY, -INFINITY, NAN
    };
    const int n_edges = (int)(sizeof(edges) / sizeof(edges[0]));
    uint8_t zero_e4 = 0u;
    uint64_t hz = up_buf(st, RT_FFI_U8, &zero_e4, 1);
    uint64_t hbias = up_buf(st, RT_FFI_F32, edges, n_edges);
    uint64_t hd_fp8 = up_zeros(st, RT_FFI_U8, n_edges, 1);
    for (int mode = 0; mode < 2; ++mode) {
        uint32_t ddt = (mode == 0) ? RT_FFI_FP8_DT_E4M3 : RT_FFI_FP8_DT_E5M2;
        uint8_t *b_zeros = (uint8_t *)calloc((size_t)n_edges, 1);
        CHECK(b_zeros != NULL);
        uint64_t hbz = up_buf(st, RT_FFI_U8, b_zeros, n_edges);
        free(b_zeros);

        RtFfiFp8LtGemmDesc gd;
        memset(&gd, 0, sizeof(gd));
        gd.a_h = hz;
        gd.b_h = hbz;
        gd.d_h = hd_fp8;
        gd.bias_h = hbias;
        gd.M = 1;
        gd.N = n_edges;
        gd.K = 1;
        gd.alpha = 1.0f;
        gd.beta = 0.0f;
        gd.a_dtype = RT_FFI_FP8_DT_E4M3;
        gd.b_dtype = RT_FFI_FP8_DT_E4M3;
        gd.d_dtype = ddt;
        gd.bias_dtype = RT_FFI_FP8_DT_F32;
        gd.epilogue = RT_FFI_FP8_EPI_BIAS;
        gd.scale_mode = RT_FFI_FP8_SCALE_NONE;
        gd.trans_a = 0;
        gd.trans_b = 1;
        CHECK(alien_ml_ffi_fp8_lt_gemm_ex(st, &gd) == RT_FFI_OK);

        uint8_t got_u8[64];
        dl_buf(st, hd_fp8, got_u8, (uint64_t)n_edges);
        for (int i = 0; i < n_edges; ++i) {
            uint8_t ref_u8 = (mode == 0) ? ref_f32_to_e4m3_exact(edges[i]) : ref_f32_to_e5m2_exact(edges[i]);
            /* Note: 0.0 + (-0.0) in IEEE addition produces +0.0, so skip -0.0 sign bit here (tested via C path). */
            if (edges[i] == 0.0f && signbit(edges[i])) {
                CHECK((got_u8[i] & 0x7fu) == 0u);
            } else {
                CHECK(got_u8[i] == ref_u8);
            }
        }
        CHECK(alien_ml_ffi_free(st, hbz) == RT_FFI_OK);
    }

    /* Direct -0.0f encode check through public ABI: alpha=0, beta=1, c=-0.0 -> 0x80 in E4M3FN and E5M2. */
    {
        uint8_t neg_zero_u8 = 0x80u;
        uint64_t hc_nz = up_buf(st, RT_FFI_U8, &neg_zero_u8, 1);
        uint64_t hd_nz = up_zeros(st, RT_FFI_U8, 1, 1);
        for (int mode = 0; mode < 2; ++mode) {
            uint32_t ddt = (mode == 0) ? RT_FFI_FP8_DT_E4M3 : RT_FFI_FP8_DT_E5M2;
            RtFfiFp8LtGemmDesc gd;
            memset(&gd, 0, sizeof(gd));
            gd.a_h = hz; gd.b_h = hz; gd.c_h = hc_nz; gd.d_h = hd_nz;
            gd.M = 1; gd.N = 1; gd.K = 1;
            gd.alpha = -0.0f; gd.beta = 1.0f;
            gd.a_dtype = RT_FFI_FP8_DT_E4M3; gd.b_dtype = RT_FFI_FP8_DT_E4M3; gd.d_dtype = ddt;
            gd.epilogue = RT_FFI_FP8_EPI_NONE; gd.scale_mode = RT_FFI_FP8_SCALE_NONE;
            gd.trans_a = 0; gd.trans_b = 1;
            CHECK(alien_ml_ffi_fp8_lt_gemm_ex(st, &gd) == RT_FFI_OK);
            uint8_t out_nz = 0u;
            dl_buf(st, hd_nz, &out_nz, 1);
            CHECK(out_nz == 0x80u);
        }
        CHECK(alien_ml_ffi_free(st, hc_nz) == RT_FFI_OK);
        CHECK(alien_ml_ffi_free(st, hd_nz) == RT_FFI_OK);
    }

    CHECK(alien_ml_ffi_free(st, ha) == RT_FFI_OK);
    CHECK(alien_ml_ffi_free(st, hb) == RT_FFI_OK);
    CHECK(alien_ml_ffi_free(st, hd_f32) == RT_FFI_OK);
    CHECK(alien_ml_ffi_free(st, hz) == RT_FFI_OK);
    CHECK(alien_ml_ffi_free(st, hbias) == RT_FFI_OK);
    CHECK(alien_ml_ffi_free(st, hd_fp8) == RT_FFI_OK);
    printf("[PASS] Bit-exact 256-pattern E4M3FN & E5M2 decode + edge/tie/saturation encode\n");
}

static uint32_t lcg_next(uint32_t *state) {
    *state = (*state) * 1664525u + 1013904223u;
    return *state;
}

static float rand_f(uint32_t *s, float lo, float hi) {
    float u = (float)(lcg_next(s) >> 8) * (1.0f / 16777216.0f);
    return lo + u * (hi - lo);
}

static int32_t fp8_dt_to_rt(uint32_t dt) {
    switch (dt) {
        case RT_FFI_FP8_DT_E4M3:
        case RT_FFI_FP8_DT_E5M2: return RT_FFI_U8;
        case RT_FFI_FP8_DT_BF16: return RT_FFI_BF16;
        case RT_FFI_FP8_DT_FP16: return RT_FFI_F16;
        default:                 return RT_FFI_F32;
    }
}

static size_t fp8_dt_bytes(uint32_t dt) {
    switch (dt) {
        case RT_FFI_FP8_DT_E4M3:
        case RT_FFI_FP8_DT_E5M2: return 1;
        case RT_FFI_FP8_DT_BF16:
        case RT_FFI_FP8_DT_FP16: return 2;
        default:                 return 4;
    }
}

static double ref_act(double v, uint32_t epi) {
    uint32_t act = epi >> 1;
    if (act == 0u || isnan(v)) return v;
    if (act == 1u) return v < 0.0 ? 0.0 : v;
    if (act == 2u) {
        if (v < -12.0) return 0.0;
        if (v > 12.0) return v;
        return 0.5 * v * (1.0 + tanh(0.7978845608028654 * (v + 0.044715 * v * v * v)));
    }
    if (v < -88.0) return 0.0;
    return v / (1.0 + exp(-v));
}

typedef struct {
    int M, N, K;
    uint32_t ta, tb;
    uint32_t adt, bdt, ddt, bias_dt;
    uint32_t epi, sm;
    float alpha, beta;
    bool inplace_c, use_amax, use_ramax, use_scc, use_scd;
} ParityCase;

/* 2. Exhaustive CPU GEMM parity across input pairs, layouts, output dtypes, epilogues, scales, amax. */
static void test_cpu_gemm_matrix(RtFfiState *st) {
    static const ParityCase cases[] = {
        /* E4M3 x E4M3 fwd: all 5 output dtypes + all 8 epilogues + 3 bias dtypes + NONE/TENSOR/ROWWISE */
        { 7,  9, 11, 0, 1, RT_FFI_FP8_DT_E4M3, RT_FFI_FP8_DT_E4M3, RT_FFI_FP8_DT_F32,  RT_FFI_FP8_DT_F32,  RT_FFI_FP8_EPI_NONE,      RT_FFI_FP8_SCALE_NONE,    1.0f,  0.0f, false, true,  true,  false, false },
        { 6,  8, 10, 0, 1, RT_FFI_FP8_DT_E4M3, RT_FFI_FP8_DT_E4M3, RT_FFI_FP8_DT_BF16, RT_FFI_FP8_DT_BF16, RT_FFI_FP8_EPI_BIAS,      RT_FFI_FP8_SCALE_TENSOR,  1.25f, 0.0f, false, true,  false, false, false },
        { 5,  7,  9, 0, 1, RT_FFI_FP8_DT_E4M3, RT_FFI_FP8_DT_E4M3, RT_FFI_FP8_DT_FP16, RT_FFI_FP8_DT_FP16, RT_FFI_FP8_EPI_RELU,      RT_FFI_FP8_SCALE_TENSOR,  0.75f, 0.0f, false, false, true,  false, false },
        { 6, 10,  8, 0, 1, RT_FFI_FP8_DT_E4M3, RT_FFI_FP8_DT_E4M3, RT_FFI_FP8_DT_F32,  RT_FFI_FP8_DT_BF16, RT_FFI_FP8_EPI_RELU_BIAS, RT_FFI_FP8_SCALE_ROWWISE, 1.1f,  0.0f, false, true,  true,  false, false },
        { 8,  6,  7, 0, 1, RT_FFI_FP8_DT_E4M3, RT_FFI_FP8_DT_E4M3, RT_FFI_FP8_DT_BF16, RT_FFI_FP8_DT_FP16, RT_FFI_FP8_EPI_GELU,      RT_FFI_FP8_SCALE_ROWWISE, 0.9f,  0.0f, false, true,  true,  false, false },
        { 5,  9,  6, 0, 1, RT_FFI_FP8_DT_E4M3, RT_FFI_FP8_DT_E4M3, RT_FFI_FP8_DT_FP16, RT_FFI_FP8_DT_F32,  RT_FFI_FP8_EPI_GELU_BIAS, RT_FFI_FP8_SCALE_TENSOR,  1.0f,  0.0f, false, true,  true,  false, false },
        { 7,  8,  5, 0, 1, RT_FFI_FP8_DT_E4M3, RT_FFI_FP8_DT_E4M3, RT_FFI_FP8_DT_E4M3, RT_FFI_FP8_DT_BF16, RT_FFI_FP8_EPI_SILU,      RT_FFI_FP8_SCALE_ROWWISE, 1.0f,  0.0f, false, true,  true,  false, true  },
        { 6,  7,  8, 0, 1, RT_FFI_FP8_DT_E4M3, RT_FFI_FP8_DT_E4M3, RT_FFI_FP8_DT_E5M2, RT_FFI_FP8_DT_F32,  RT_FFI_FP8_EPI_SILU_BIAS, RT_FFI_FP8_SCALE_TENSOR,  0.8f,  0.0f, false, true,  true,  false, true  },
        /* Backward dX (E5M2 x E4M3) NN & NT, dW (E5M2 x E4M3) TN + beta*C, E4M3 x E5M2 TT + inplace C==D */
        { 6,  8, 12, 0, 0, RT_FFI_FP8_DT_E5M2, RT_FFI_FP8_DT_E4M3, RT_FFI_FP8_DT_BF16, RT_FFI_FP8_DT_BF16, RT_FFI_FP8_EPI_NONE,      RT_FFI_FP8_SCALE_TENSOR,  1.0f,  0.0f, false, true,  true,  false, false },
        { 8,  7,  9, 1, 0, RT_FFI_FP8_DT_E5M2, RT_FFI_FP8_DT_E4M3, RT_FFI_FP8_DT_F32,  RT_FFI_FP8_DT_F32,  RT_FFI_FP8_EPI_NONE,      RT_FFI_FP8_SCALE_TENSOR,  1.0f,  0.5f, false, true,  false, false, false },
        { 5,  6,  8, 1, 1, RT_FFI_FP8_DT_E4M3, RT_FFI_FP8_DT_E5M2, RT_FFI_FP8_DT_BF16, RT_FFI_FP8_DT_BF16, RT_FFI_FP8_EPI_RELU,      RT_FFI_FP8_SCALE_TENSOR,  1.0f,  0.25f, true, false, true,  false, false },
        /* FP8 output with beta != 0, inplace C == D, scale_c, scale_d, bias */
        { 6,  6,  8, 0, 1, RT_FFI_FP8_DT_E4M3, RT_FFI_FP8_DT_E4M3, RT_FFI_FP8_DT_E4M3, RT_FFI_FP8_DT_BF16, RT_FFI_FP8_EPI_BIAS,      RT_FFI_FP8_SCALE_TENSOR,  0.5f,  0.5f,  true, true,  true,  true,  true  },
        { 5,  7,  6, 0, 0, RT_FFI_FP8_DT_E4M3, RT_FFI_FP8_DT_E5M2, RT_FFI_FP8_DT_E5M2, RT_FFI_FP8_DT_FP16, RT_FFI_FP8_EPI_SILU_BIAS, RT_FFI_FP8_SCALE_ROWWISE, 0.6f,  0.4f,  false, true, true,  true,  true  },
    };
    uint32_t rng = 0x12345678u;

    for (size_t ci = 0; ci < sizeof(cases) / sizeof(cases[0]); ++ci) {
        const ParityCase *tc = &cases[ci];
        int M = tc->M, N = tc->N, K = tc->K;
        int mk = M * K, nk = N * K, mn = M * N;

        uint8_t *a_u8 = (uint8_t *)malloc((size_t)mk);
        uint8_t *b_u8 = (uint8_t *)malloc((size_t)nk);
        CHECK(a_u8 && b_u8);
        for (int i = 0; i < mk; ++i) {
            float v = rand_f(&rng, -1.5f, 1.5f);
            a_u8[i] = (tc->adt == RT_FFI_FP8_DT_E4M3) ? ref_f32_to_e4m3_exact(v) : ref_f32_to_e5m2_exact(v);
        }
        for (int i = 0; i < nk; ++i) {
            float v = rand_f(&rng, -1.5f, 1.5f);
            b_u8[i] = (tc->bdt == RT_FFI_FP8_DT_E4M3) ? ref_f32_to_e4m3_exact(v) : ref_f32_to_e5m2_exact(v);
        }
        uint64_t ha = up_buf(st, RT_FFI_U8, a_u8, mk);
        uint64_t hb = up_buf(st, RT_FFI_U8, b_u8, nk);

        size_t d_eb = fp8_dt_bytes(tc->ddt);
        int32_t d_rt = fp8_dt_to_rt(tc->ddt);
        uint8_t *c_raw = (uint8_t *)calloc((size_t)mn, d_eb);
        CHECK(c_raw);
        for (int i = 0; i < mn; ++i) {
            float v = rand_f(&rng, -2.0f, 2.0f);
            if (tc->ddt == RT_FFI_FP8_DT_F32) ((float *)c_raw)[i] = v;
            else if (tc->ddt == RT_FFI_FP8_DT_BF16) ((uint16_t *)c_raw)[i] = ref_f32_to_bf16(v);
            else if (tc->ddt == RT_FFI_FP8_DT_FP16) ((uint16_t *)c_raw)[i] = ref_f32_to_f16(v);
            else if (tc->ddt == RT_FFI_FP8_DT_E4M3) c_raw[i] = ref_f32_to_e4m3_exact(v);
            else c_raw[i] = ref_f32_to_e5m2_exact(v);
        }
        uint64_t hd = tc->inplace_c ? up_buf(st, d_rt, c_raw, mn) : up_zeros(st, d_rt, mn, d_eb);
        uint64_t hc = 0;
        if (tc->beta != 0.0f) {
            hc = tc->inplace_c ? hd : up_buf(st, d_rt, c_raw, mn);
        }

        bool has_bias = (tc->epi & 1u) != 0u;
        uint64_t hbias = 0;
        float *bias_f = (float *)calloc((size_t)N, sizeof(float));
        CHECK(bias_f);
        if (has_bias) {
            size_t b_eb = fp8_dt_bytes(tc->bias_dt);
            uint8_t *b_raw = (uint8_t *)calloc((size_t)N, b_eb);
            CHECK(b_raw);
            for (int j = 0; j < N; ++j) {
                float v = rand_f(&rng, -0.5f, 0.5f);
                if (tc->bias_dt == RT_FFI_FP8_DT_F32) {
                    ((float *)b_raw)[j] = v;
                    bias_f[j] = v;
                } else if (tc->bias_dt == RT_FFI_FP8_DT_BF16) {
                    uint16_t bv = ref_f32_to_bf16(v);
                    ((uint16_t *)b_raw)[j] = bv;
                    bias_f[j] = ref_bf16_to_f32(bv);
                } else {
                    uint16_t fv = ref_f32_to_f16(v);
                    ((uint16_t *)b_raw)[j] = fv;
                    bias_f[j] = ref_f16_to_f32(fv);
                }
            }
            hbias = up_buf(st, fp8_dt_to_rt(tc->bias_dt), b_raw, N);
            free(b_raw);
        }

        uint64_t hsca = 0, hscb = 0, hscc = 0, hscd = 0;
        float sca_arr[32], scb_arr[32];
        float scc_val = 0.75f, scd_val = 1.5f;
        if (tc->sm == RT_FFI_FP8_SCALE_TENSOR) {
            sca_arr[0] = 0.8f;
            scb_arr[0] = 1.25f;
            hsca = up_buf(st, RT_FFI_F32, sca_arr, 1);
            hscb = up_buf(st, RT_FFI_F32, scb_arr, 1);
        } else if (tc->sm == RT_FFI_FP8_SCALE_ROWWISE) {
            for (int r = 0; r < M; ++r) sca_arr[r] = rand_f(&rng, 0.25f, 1.75f);
            for (int c = 0; c < N; ++c) scb_arr[c] = rand_f(&rng, 0.25f, 1.75f);
            hsca = up_buf(st, RT_FFI_F32, sca_arr, M);
            hscb = up_buf(st, RT_FFI_F32, scb_arr, N);
        }
        if (tc->use_scc) hscc = up_buf(st, RT_FFI_F32, &scc_val, 1);
        if (tc->use_scd) hscd = up_buf(st, RT_FFI_F32, &scd_val, 1);

        /* Pre-fill amax_d and row_amax_d with garbage to verify overwrite semantics! */
        float garbage_amax = 99999.0f;
        float garbage_ramax[32];
        for (int r = 0; r < M; ++r) garbage_ramax[r] = 99999.0f;
        uint64_t hamax = tc->use_amax ? up_buf(st, RT_FFI_F32, &garbage_amax, 1) : 0;
        uint64_t hramax = tc->use_ramax ? up_buf(st, RT_FFI_F32, garbage_ramax, M) : 0;

        RtFfiFp8LtGemmDesc gd;
        memset(&gd, 0, sizeof(gd));
        gd.a_h = ha;
        gd.b_h = hb;
        gd.c_h = hc;
        gd.d_h = hd;
        gd.bias_h = hbias;
        gd.scale_a_h = hsca;
        gd.scale_b_h = hscb;
        gd.scale_c_h = hscc;
        gd.scale_d_h = hscd;
        gd.amax_d_h = hamax;
        gd.row_amax_d_h = hramax;
        gd.M = M;
        gd.N = N;
        gd.K = K;
        gd.alpha = tc->alpha;
        gd.beta = tc->beta;
        gd.a_dtype = tc->adt;
        gd.b_dtype = tc->bdt;
        gd.d_dtype = tc->ddt;
        gd.bias_dtype = has_bias ? tc->bias_dt : 0u;
        gd.epilogue = tc->epi;
        gd.scale_mode = tc->sm;
        gd.trans_a = tc->ta;
        gd.trans_b = tc->tb;
        gd.fast_accum = 1u;

        CHECK(alien_ml_ffi_fp8_lt_gemm_ex(st, &gd) == RT_FFI_OK);

        uint8_t *got_raw = (uint8_t *)malloc((size_t)mn * d_eb);
        CHECK(got_raw);
        dl_buf(st, hd, got_raw, (uint64_t)((size_t)mn * d_eb));

        float ref_gamax = 0.0f;
        float ref_ramax[32];
        bool d_is_fp8 = (tc->ddt == RT_FFI_FP8_DT_E4M3 || tc->ddt == RT_FFI_FP8_DT_E5M2);
        for (int r = 0; r < M; ++r) {
            float rm = 0.0f;
            for (int c = 0; c < N; ++c) {
                double acc = 0.0;
                for (int p = 0; p < K; ++p) {
                    int ai = tc->ta ? (p * M + r) : (r * K + p);
                    int bi = tc->tb ? (c * K + p) : (p * N + c);
                    double av = (tc->adt == RT_FFI_FP8_DT_E4M3) ? ref_e4m3_to_f32(a_u8[ai]) : ref_e5m2_to_f32(a_u8[ai]);
                    double bv = (tc->bdt == RT_FFI_FP8_DT_E4M3) ? ref_e4m3_to_f32(b_u8[bi]) : ref_e5m2_to_f32(b_u8[bi]);
                    acc += av * bv;
                }
                double v = acc * (double)tc->alpha;
                if (tc->sm == RT_FFI_FP8_SCALE_TENSOR) v *= (double)sca_arr[0] * (double)scb_arr[0];
                else if (tc->sm == RT_FFI_FP8_SCALE_ROWWISE) v *= (double)sca_arr[r] * (double)scb_arr[c];
                int idx = r * N + c;
                if (tc->beta != 0.0f) {
                    double cv = 0.0;
                    if (tc->ddt == RT_FFI_FP8_DT_F32) cv = ((const float *)c_raw)[idx];
                    else if (tc->ddt == RT_FFI_FP8_DT_BF16) cv = ref_bf16_to_f32(((const uint16_t *)c_raw)[idx]);
                    else if (tc->ddt == RT_FFI_FP8_DT_FP16) cv = ref_f16_to_f32(((const uint16_t *)c_raw)[idx]);
                    else if (tc->ddt == RT_FFI_FP8_DT_E4M3) cv = ref_e4m3_to_f32(c_raw[idx]);
                    else cv = ref_e5m2_to_f32(c_raw[idx]);
                    if (d_is_fp8 && tc->use_scc) cv *= (double)scc_val;
                    v += (double)tc->beta * cv;
                }
                if (has_bias) v += (double)bias_f[c];
                v = ref_act(v, tc->epi);
                float vf = (float)v;
                float av = fabsf(vf);
                if (av > rm) rm = av;

                if (tc->ddt == RT_FFI_FP8_DT_F32) {
                    float g = ((const float *)got_raw)[idx];
                    CHECK(fabsf(g - vf) <= 1e-5f * (1.0f + fabsf(vf)));
                } else if (tc->ddt == RT_FFI_FP8_DT_BF16) {
                    uint16_t g = ((const uint16_t *)got_raw)[idx];
                    uint16_t ref_b = ref_f32_to_bf16(vf);
                    CHECK(fabsf(ref_bf16_to_f32(g) - ref_bf16_to_f32(ref_b)) <= 1e-5f * (1.0f + fabsf(vf)));
                } else if (tc->ddt == RT_FFI_FP8_DT_FP16) {
                    uint16_t g = ((const uint16_t *)got_raw)[idx];
                    uint16_t ref_h = ref_f32_to_f16(vf);
                    CHECK(fabsf(ref_f16_to_f32(g) - ref_f16_to_f32(ref_h)) <= 1e-4f * (1.0f + fabsf(vf)));
                } else {
                    float scd = tc->use_scd ? scd_val : 1.0f;
                    uint8_t ref_q = (tc->ddt == RT_FFI_FP8_DT_E4M3)
                                        ? ref_f32_to_e4m3_exact(vf * scd)
                                        : ref_f32_to_e5m2_exact(vf * scd);
                    CHECK(got_raw[idx] == ref_q);
                }
            }
            ref_ramax[r] = rm;
            if (rm > ref_gamax) ref_gamax = rm;
        }
        if (tc->use_amax) {
            float ga = 0.0f;
            dl_buf(st, hamax, &ga, sizeof(ga));
            CHECK(fabsf(ga - ref_gamax) <= 1e-5f * (1.0f + ref_gamax));
        }
        if (tc->use_ramax) {
            float grm[32];
            dl_buf(st, hramax, grm, (uint64_t)((size_t)M * sizeof(float)));
            for (int r = 0; r < M; ++r) {
                CHECK(fabsf(grm[r] - ref_ramax[r]) <= 1e-5f * (1.0f + ref_ramax[r]));
            }
        }

        free(a_u8);
        free(b_u8);
        free(c_raw);
        free(bias_f);
        free(got_raw);
        CHECK(alien_ml_ffi_free(st, ha) == RT_FFI_OK);
        CHECK(alien_ml_ffi_free(st, hb) == RT_FFI_OK);
        if (hc && hc != hd) CHECK(alien_ml_ffi_free(st, hc) == RT_FFI_OK);
        CHECK(alien_ml_ffi_free(st, hd) == RT_FFI_OK);
        if (hbias) CHECK(alien_ml_ffi_free(st, hbias) == RT_FFI_OK);
        if (hsca) CHECK(alien_ml_ffi_free(st, hsca) == RT_FFI_OK);
        if (hscb) CHECK(alien_ml_ffi_free(st, hscb) == RT_FFI_OK);
        if (hscc) CHECK(alien_ml_ffi_free(st, hscc) == RT_FFI_OK);
        if (hscd) CHECK(alien_ml_ffi_free(st, hscd) == RT_FFI_OK);
        if (hamax) CHECK(alien_ml_ffi_free(st, hamax) == RT_FFI_OK);
        if (hramax) CHECK(alien_ml_ffi_free(st, hramax) == RT_FFI_OK);
    }

    /* NaN isolation & propagation into amax_d and row_amax_d[row_only]. */
    {
        uint8_t a_nan[4 * 4];
        uint8_t b_one[4 * 4];
        memset(a_nan, 0, sizeof(a_nan));
        for (int i = 0; i < 16; ++i) b_one[i] = 0x38u; /* 1.0 in E4M3 */
        a_nan[2 * 4 + 1] = 0x7fu; /* NaN in row 2 only */
        uint64_t ha = up_buf(st, RT_FFI_U8, a_nan, 16);
        uint64_t hb = up_buf(st, RT_FFI_U8, b_one, 16);
        uint64_t hd = up_zeros(st, RT_FFI_F32, 16, 4);
        uint64_t ham = up_zeros(st, RT_FFI_F32, 1, 4);
        uint64_t hrm = up_zeros(st, RT_FFI_F32, 4, 4);

        RtFfiFp8LtGemmDesc gd;
        memset(&gd, 0, sizeof(gd));
        gd.a_h = ha; gd.b_h = hb; gd.d_h = hd; gd.amax_d_h = ham; gd.row_amax_d_h = hrm;
        gd.M = 4; gd.N = 4; gd.K = 4;
        gd.alpha = 1.0f; gd.beta = 0.0f;
        gd.a_dtype = RT_FFI_FP8_DT_E4M3; gd.b_dtype = RT_FFI_FP8_DT_E4M3; gd.d_dtype = RT_FFI_FP8_DT_F32;
        gd.epilogue = RT_FFI_FP8_EPI_SILU; gd.scale_mode = RT_FFI_FP8_SCALE_NONE;
        gd.trans_a = 0; gd.trans_b = 1;
        CHECK(alien_ml_ffi_fp8_lt_gemm_ex(st, &gd) == RT_FFI_OK);

        float am = 0.0f, rm[4] = {0};
        dl_buf(st, ham, &am, sizeof(am));
        dl_buf(st, hrm, rm, sizeof(rm));
        CHECK(isnan(am) && isnan(rm[2]) && !isnan(rm[0]) && !isnan(rm[1]) && !isnan(rm[3]));
        CHECK(alien_ml_ffi_free(st, ha) == RT_FFI_OK);
        CHECK(alien_ml_ffi_free(st, hb) == RT_FFI_OK);
        CHECK(alien_ml_ffi_free(st, hd) == RT_FFI_OK);
        CHECK(alien_ml_ffi_free(st, ham) == RT_FFI_OK);
        CHECK(alien_ml_ffi_free(st, hrm) == RT_FFI_OK);
    }

    int64_t active = -1;
    CHECK(alien_ml_ffi_stats(st, &active, NULL, NULL) == RT_FFI_OK && active == 0);
    printf("[PASS] CPU GEMM parity matrix (13 cases: E4M3/E5M2, NT/NN/TN/TT, 5 out dtypes, 8 epilogues, scales, amax, NaN)\n");
}

/* 3. Validation, aliasing, overflow, dtype, reserved/flag, and zero-leak checks. */
static void test_validation_and_aliasing(RtFfiState *st) {
    CHECK(alien_ml_ffi_fp8_lt_prepare(st, -1) == RT_FFI_E_INVAL);
    CHECK(alien_ml_ffi_fp8_lt_prepare(st, 0) == RT_FFI_OK);
    CHECK(alien_ml_ffi_fp8_lt_prepare(st, 4096) == RT_FFI_OK);
    CHECK(alien_ml_ffi_fp8_lt_gemm_ex(st, NULL) == RT_FFI_E_INVAL);

    uint64_t ha = up_zeros(st, RT_FFI_U8, 16, 1);
    uint64_t hb = up_zeros(st, RT_FFI_U8, 16, 1);
    uint64_t hd_f32 = up_zeros(st, RT_FFI_F32, 16, 4);
    uint64_t hd_u8 = up_zeros(st, RT_FFI_U8, 16, 1);
    uint64_t hbias_f32 = up_zeros(st, RT_FFI_F32, 4, 4);
    uint64_t hbias_bf16 = up_zeros(st, RT_FFI_BF16, 4, 2);
    uint64_t hsc1 = up_zeros(st, RT_FFI_F32, 1, 4);
    uint64_t hsc4 = up_zeros(st, RT_FFI_F32, 4, 4);
    uint64_t hamax = up_zeros(st, RT_FFI_F32, 1, 4);
    uint64_t hramax = up_zeros(st, RT_FFI_F32, 4, 4);

    RtFfiFp8LtGemmDesc base;
    memset(&base, 0, sizeof(base));
    base.a_h = ha; base.b_h = hb; base.d_h = hd_f32;
    base.M = 4; base.N = 4; base.K = 4;
    base.alpha = 1.0f; base.beta = 0.0f;
    base.a_dtype = RT_FFI_FP8_DT_E4M3;
    base.b_dtype = RT_FFI_FP8_DT_E4M3;
    base.d_dtype = RT_FFI_FP8_DT_F32;
    base.epilogue = RT_FFI_FP8_EPI_NONE;
    base.scale_mode = RT_FFI_FP8_SCALE_NONE;
    base.trans_a = 0; base.trans_b = 1; base.fast_accum = 1;
    CHECK(alien_ml_ffi_fp8_lt_gemm_ex(st, &base) == RT_FFI_OK);

    /* Reserved & binary flags */
    RtFfiFp8LtGemmDesc d = base; d.reserved = 1u;
    CHECK(alien_ml_ffi_fp8_lt_gemm_ex(st, &d) == RT_FFI_E_INVAL);
    d = base; d.trans_a = 2u; CHECK(alien_ml_ffi_fp8_lt_gemm_ex(st, &d) == RT_FFI_E_INVAL);
    d = base; d.trans_b = 2u; CHECK(alien_ml_ffi_fp8_lt_gemm_ex(st, &d) == RT_FFI_E_INVAL);
    d = base; d.fast_accum = 2u; CHECK(alien_ml_ffi_fp8_lt_gemm_ex(st, &d) == RT_FFI_E_INVAL);

    /* Bad dimensions & overflow */
    d = base; d.M = 0; CHECK(alien_ml_ffi_fp8_lt_gemm_ex(st, &d) == RT_FFI_E_INVAL);
    d = base; d.N = -1; CHECK(alien_ml_ffi_fp8_lt_gemm_ex(st, &d) == RT_FFI_E_INVAL);
    d = base; d.K = (int64_t)INT_MAX + 1; CHECK(alien_ml_ffi_fp8_lt_gemm_ex(st, &d) == RT_FFI_E_INVAL);
    d = base; d.M = INT_MAX; d.N = INT_MAX; CHECK(alien_ml_ffi_fp8_lt_gemm_ex(st, &d) == RT_FFI_E_INVAL);

    /* Non-finite alpha / beta */
    d = base; d.alpha = NAN; CHECK(alien_ml_ffi_fp8_lt_gemm_ex(st, &d) == RT_FFI_E_INVAL);
    d = base; d.beta = INFINITY; CHECK(alien_ml_ffi_fp8_lt_gemm_ex(st, &d) == RT_FFI_E_INVAL);

    /* Dtype guards */
    d = base; d.a_dtype = RT_FFI_FP8_DT_E5M2; d.b_dtype = RT_FFI_FP8_DT_E5M2;
    CHECK(alien_ml_ffi_fp8_lt_gemm_ex(st, &d) == RT_FFI_E_DTYPE);
    d = base; d.a_dtype = RT_FFI_FP8_DT_F32; CHECK(alien_ml_ffi_fp8_lt_gemm_ex(st, &d) == RT_FFI_E_DTYPE);
    d = base; d.d_dtype = 99u; CHECK(alien_ml_ffi_fp8_lt_gemm_ex(st, &d) == RT_FFI_E_DTYPE);
    d = base; d.d_dtype = RT_FFI_FP8_DT_BF16; /* tensor is F32 */
    CHECK(alien_ml_ffi_fp8_lt_gemm_ex(st, &d) == RT_FFI_E_DTYPE);

    /* Epilogue & bias guards */
    d = base; d.epilogue = 8u; CHECK(alien_ml_ffi_fp8_lt_gemm_ex(st, &d) == RT_FFI_E_INVAL);
    d = base; d.bias_h = hbias_f32; /* non-bias epilogue forbids bias_h */
    CHECK(alien_ml_ffi_fp8_lt_gemm_ex(st, &d) == RT_FFI_E_INVAL);
    d = base; d.epilogue = RT_FFI_FP8_EPI_BIAS; d.bias_dtype = RT_FFI_FP8_DT_F32; d.bias_h = 0;
    CHECK(alien_ml_ffi_fp8_lt_gemm_ex(st, &d) == RT_FFI_E_INVAL);
    d = base; d.epilogue = RT_FFI_FP8_EPI_BIAS; d.bias_dtype = RT_FFI_FP8_DT_E4M3; d.bias_h = hbias_f32;
    CHECK(alien_ml_ffi_fp8_lt_gemm_ex(st, &d) == RT_FFI_E_DTYPE);
    d = base; d.epilogue = RT_FFI_FP8_EPI_BIAS; d.bias_dtype = RT_FFI_FP8_DT_F32; d.bias_h = hbias_bf16;
    CHECK(alien_ml_ffi_fp8_lt_gemm_ex(st, &d) == RT_FFI_E_DTYPE);

    /* Scale guards */
    d = base; d.scale_mode = 3u; CHECK(alien_ml_ffi_fp8_lt_gemm_ex(st, &d) == RT_FFI_E_INVAL);
    d = base; d.scale_a_h = hsc1; /* NONE forbids scale_a_h */
    CHECK(alien_ml_ffi_fp8_lt_gemm_ex(st, &d) == RT_FFI_E_INVAL);
    d = base; d.scale_mode = RT_FFI_FP8_SCALE_ROWWISE; d.scale_a_h = hsc4; d.scale_b_h = 0;
    CHECK(alien_ml_ffi_fp8_lt_gemm_ex(st, &d) == RT_FFI_E_INVAL);
    d = base; d.scale_mode = RT_FFI_FP8_SCALE_ROWWISE; d.scale_a_h = hsc1; d.scale_b_h = hsc4; /* wrong len */
    CHECK(alien_ml_ffi_fp8_lt_gemm_ex(st, &d) == RT_FFI_E_INVAL);
    d = base; d.scale_d_h = hsc1; /* scale_d requires FP8 d_dtype */
    CHECK(alien_ml_ffi_fp8_lt_gemm_ex(st, &d) == RT_FFI_E_INVAL);
    d = base; d.scale_c_h = hsc1; /* scale_c requires FP8 d_dtype */
    CHECK(alien_ml_ffi_fp8_lt_gemm_ex(st, &d) == RT_FFI_E_INVAL);

    /* Residual & stale handle */
    d = base; d.beta = 1.0f; d.c_h = 0; CHECK(alien_ml_ffi_fp8_lt_gemm_ex(st, &d) == RT_FFI_E_INVAL);
    d = base; d.beta = 0.0f; d.c_h = hd_f32; CHECK(alien_ml_ffi_fp8_lt_gemm_ex(st, &d) == RT_FFI_E_INVAL);
    d = base; d.d_dtype = RT_FFI_FP8_DT_E4M3; d.d_h = hd_u8; d.beta = 0.0f; d.scale_c_h = hsc1;
    CHECK(alien_ml_ffi_fp8_lt_gemm_ex(st, &d) == RT_FFI_E_INVAL);
    d = base; d.a_h = 0xdeadbeefULL; CHECK(alien_ml_ffi_fp8_lt_gemm_ex(st, &d) == RT_FFI_E_STALE);

    /* Aliasing guards */
    d = base; d.d_dtype = RT_FFI_FP8_DT_E4M3; d.d_h = ha; /* D == A forbidden */
    CHECK(alien_ml_ffi_fp8_lt_gemm_ex(st, &d) == RT_FFI_E_INVAL);
    d = base; d.d_dtype = RT_FFI_FP8_DT_E4M3; d.d_h = hb; /* D == B forbidden */
    CHECK(alien_ml_ffi_fp8_lt_gemm_ex(st, &d) == RT_FFI_E_INVAL);
    d = base; d.scale_mode = RT_FFI_FP8_SCALE_TENSOR; d.scale_a_h = hsc1; d.amax_d_h = hsc1; /* amax == scale_a */
    CHECK(alien_ml_ffi_fp8_lt_gemm_ex(st, &d) == RT_FFI_E_INVAL);
    d = base; d.scale_mode = RT_FFI_FP8_SCALE_ROWWISE; d.scale_a_h = hsc4; d.scale_b_h = hramax; d.row_amax_d_h = hramax;
    CHECK(alien_ml_ffi_fp8_lt_gemm_ex(st, &d) == RT_FFI_E_INVAL);
    d = base; d.d_h = hd_u8; d.d_dtype = RT_FFI_FP8_DT_E4M3; d.a_h = ha; d.b_h = ha; /* read-only A == B allowed */
    CHECK(alien_ml_ffi_fp8_lt_gemm_ex(st, &d) == RT_FFI_OK);
    d = base; d.beta = 0.5f; d.c_h = hd_f32; /* in-place C == D allowed */
    CHECK(alien_ml_ffi_fp8_lt_gemm_ex(st, &d) == RT_FFI_OK);

    uint64_t all[] = { ha, hb, hd_f32, hd_u8, hbias_f32, hbias_bf16, hsc1, hsc4, hamax, hramax };
    for (size_t i = 0; i < sizeof(all) / sizeof(all[0]); ++i) {
        CHECK(alien_ml_ffi_free(st, all[i]) == RT_FFI_OK);
    }
    int64_t active = -1;
    CHECK(alien_ml_ffi_stats(st, &active, NULL, NULL) == RT_FFI_OK && active == 0);
    printf("[PASS] Validation, aliasing, overflow, dtype, reserved/flag, and zero-leak checks\n");
}

static int file_count_substr(const char *path, const char *needle) {
    FILE *f = fopen(path, "r");
    if (!f) return 0;
    char line[512];
    int n = 0;
    while (fgets(line, sizeof(line), f)) {
        if (strstr(line, needle) != NULL) n++;
    }
    fclose(f);
    return n;
}

static char g_cu_log_path[512];

static void cleanup_cu_log(void) {
    if (g_cu_log_path[0] != '\0') unlink(g_cu_log_path);
}

static void init_cu_log_path(const char *log_dir) {
    const char *dir = (log_dir && log_dir[0]) ? log_dir : (getenv("TMPDIR") ? getenv("TMPDIR") : "/tmp");
    snprintf(g_cu_log_path, sizeof(g_cu_log_path), "%s/test_fp8_lt_cu_%ld.log", dir, (long)getpid());
    atexit(cleanup_cu_log);
}

static void rpc_ok(RtFfiState *st, const char *cmd, char *resp, size_t rsz) {
    int64_t n = alien_ml_ffi_exec_cmd(st, cmd, (uint64_t)strlen(cmd), resp, (uint64_t)rsz);
    CHECK(n > 0 && strncmp(resp, "OK", 2) == 0);
}

/* 4. Mock CUDA (sm_80 fallback) + Mock cuBLASLt + CUDA Graph capture & stream-free safety checks. */
static void test_mock_cuda_sm80_and_capture(const char *mock_cuda_path) {
    setenv("ALIEN_ML_ALLOW_MOCK", "1", 1);
    setenv("ALIEN_ML_CUDA_LIB", mock_cuda_path, 1);
    unsetenv("ALIEN_ML_MOCK_CC_MAJOR");
    unsetenv("ALIEN_ML_MOCK_CC_MINOR");
    unlink(g_cu_log_path);

    RtFfiState *st = alien_ml_ffi_gpu_create("cuda", 0, 2);
    CHECK(st != NULL && alien_ml_ffi_gpu_is_cuda(st) == 1);

    const int M = 16, N = 32, K = 32;
    uint64_t ha = up_zeros(st, RT_FFI_U8, M * K, 1);
    uint64_t hb = up_zeros(st, RT_FFI_U8, N * K, 1);
    uint64_t hd = up_zeros(st, RT_FFI_BF16, M * N, 2);
    uint64_t hbias = up_zeros(st, RT_FFI_BF16, N, 2);
    uint64_t hsca = up_zeros(st, RT_FFI_F32, M, 4);
    uint64_t hscb = up_zeros(st, RT_FFI_F32, N, 4);
    uint64_t hamax = up_zeros(st, RT_FFI_F32, 1, 4);
    uint64_t hramax = up_zeros(st, RT_FFI_F32, M, 4);

    RtFfiFp8LtGemmDesc gd;
    memset(&gd, 0, sizeof(gd));
    gd.a_h = ha; gd.b_h = hb; gd.d_h = hd; gd.bias_h = hbias;
    gd.scale_a_h = hsca; gd.scale_b_h = hscb;
    gd.amax_d_h = hamax; gd.row_amax_d_h = hramax;
    gd.M = M; gd.N = N; gd.K = K;
    gd.alpha = 1.0f; gd.beta = 0.0f;
    gd.a_dtype = RT_FFI_FP8_DT_E4M3; gd.b_dtype = RT_FFI_FP8_DT_E4M3;
    gd.d_dtype = RT_FFI_FP8_DT_BF16; gd.bias_dtype = RT_FFI_FP8_DT_BF16;
    gd.epilogue = RT_FFI_FP8_EPI_SILU_BIAS;
    gd.scale_mode = RT_FFI_FP8_SCALE_ROWWISE;
    gd.trans_a = 0; gd.trans_b = 1; gd.fast_accum = 1;

    /* 4a. Unprepared prepare inside capture MUST fail closed without module loads or syncs. */
    CHECK(alien_ml_ffi_cgraph_begin(st) == RT_FFI_OK);
    unlink(g_cu_log_path);
    setenv("ALIEN_ML_MOCK_CUDA_LOG", g_cu_log_path, 1);
    CHECK(alien_ml_ffi_fp8_lt_prepare(st, 65536) == RT_FFI_E_UNSUPPORTED);
    unsetenv("ALIEN_ML_MOCK_CUDA_LOG");
    CHECK(file_count_substr(g_cu_log_path, "cuModuleLoadDataEx") == 0);
    CHECK(file_count_substr(g_cu_log_path, "cuMemAlloc_v2") == 0);
    CHECK(file_count_substr(g_cu_log_path, "cuStreamSynchronize") == 0);
    CHECK(file_count_substr(g_cu_log_path, "cuCtxSynchronize") == 0);

    /* 4b. Unprepared gemm_ex inside capture MUST fail closed without module loads or allocs. */
    CHECK(alien_ml_ffi_cgraph_begin(st) == RT_FFI_OK);
    unlink(g_cu_log_path);
    setenv("ALIEN_ML_MOCK_CUDA_LOG", g_cu_log_path, 1);
    CHECK(alien_ml_ffi_fp8_lt_gemm_ex(st, &gd) == RT_FFI_E_UNSUPPORTED);
    unsetenv("ALIEN_ML_MOCK_CUDA_LOG");
    CHECK(file_count_substr(g_cu_log_path, "cuModuleLoadDataEx") == 0);
    CHECK(file_count_substr(g_cu_log_path, "cuMemAlloc_v2") == 0);
    CHECK(file_count_substr(g_cu_log_path, "cuStreamSynchronize") == 0);
    CHECK(file_count_substr(g_cu_log_path, "cuCtxSynchronize") == 0);

    /* 4c. Prepare engine + 32 MiB workspaces + spare graph scratch pool (64 KiB each), warm cache. */
    CHECK(alien_ml_ffi_fp8_lt_prepare(st, 65536) == RT_FFI_OK);
    CHECK(alien_ml_ffi_fp8_lt_gemm_ex(st, &gd) == RT_FFI_OK);

    /* 4d. Capture TWO independent CUDA Graphs (gid1 & gid2): each gets private graph workspace &
     *     private graph scratch with ZERO allocs/frees/module loads/syncs during capture! */
    int32_t gid1 = -1, gid2 = -1;
    CHECK(alien_ml_ffi_cgraph_begin(st) == RT_FFI_OK);
    unlink(g_cu_log_path);
    setenv("ALIEN_ML_MOCK_CUDA_LOG", g_cu_log_path, 1);
    CHECK(alien_ml_ffi_fp8_lt_gemm_ex(st, &gd) == RT_FFI_OK);
    unsetenv("ALIEN_ML_MOCK_CUDA_LOG");
    CHECK(file_count_substr(g_cu_log_path, "cuModuleLoadDataEx") == 0);
    CHECK(file_count_substr(g_cu_log_path, "cuMemAlloc_v2") == 0);
    CHECK(file_count_substr(g_cu_log_path, "cuMemFree_v2") == 0);
    CHECK(file_count_substr(g_cu_log_path, "cuStreamSynchronize") == 0);
    CHECK(file_count_substr(g_cu_log_path, "cuCtxSynchronize") == 0);
    CHECK(file_count_substr(g_cu_log_path, "cuLaunchKernel") >= 3);
    CHECK(alien_ml_ffi_cgraph_end(st, &gid1) == RT_FFI_OK && gid1 >= 0);

    CHECK(alien_ml_ffi_cgraph_begin(st) == RT_FFI_OK);
    unlink(g_cu_log_path);
    setenv("ALIEN_ML_MOCK_CUDA_LOG", g_cu_log_path, 1);
    CHECK(alien_ml_ffi_fp8_lt_gemm_ex(st, &gd) == RT_FFI_OK);
    unsetenv("ALIEN_ML_MOCK_CUDA_LOG");
    CHECK(file_count_substr(g_cu_log_path, "cuMemAlloc_v2") == 0);
    CHECK(file_count_substr(g_cu_log_path, "cuMemFree_v2") == 0);
    CHECK(file_count_substr(g_cu_log_path, "cuStreamSynchronize") == 0);
    CHECK(alien_ml_ffi_cgraph_end(st, &gid2) == RT_FFI_OK && gid2 >= 0 && gid2 != gid1);

    /* 4e. Oversized shape needing > 64 KiB scratch during capture MUST fail closed with 0 allocs. */
    const int BM = 128, BN = 128, BK = 128;
    uint64_t b_a = up_zeros(st, RT_FFI_U8, BM * BK, 1);
    uint64_t b_b = up_zeros(st, RT_FFI_U8, BN * BK, 1);
    uint64_t b_d = up_zeros(st, RT_FFI_BF16, BM * BN, 2);
    RtFfiFp8LtGemmDesc gd_big;
    memset(&gd_big, 0, sizeof(gd_big));
    gd_big.a_h = b_a; gd_big.b_h = b_b; gd_big.d_h = b_d;
    gd_big.M = BM; gd_big.N = BN; gd_big.K = BK;
    gd_big.alpha = 1.0f; gd_big.beta = 0.0f;
    gd_big.a_dtype = RT_FFI_FP8_DT_E5M2; gd_big.b_dtype = RT_FFI_FP8_DT_E4M3;
    gd_big.d_dtype = RT_FFI_FP8_DT_BF16;
    gd_big.epilogue = RT_FFI_FP8_EPI_NONE;
    gd_big.scale_mode = RT_FFI_FP8_SCALE_NONE;
    gd_big.trans_a = 1; gd_big.trans_b = 0; gd_big.fast_accum = 1;

    CHECK(alien_ml_ffi_cgraph_begin(st) == RT_FFI_OK);
    unlink(g_cu_log_path);
    setenv("ALIEN_ML_MOCK_CUDA_LOG", g_cu_log_path, 1);
    CHECK(alien_ml_ffi_fp8_lt_gemm_ex(st, &gd_big) == RT_FFI_E_UNSUPPORTED);
    unsetenv("ALIEN_ML_MOCK_CUDA_LOG");
    CHECK(file_count_substr(g_cu_log_path, "cuMemAlloc_v2") == 0);
    CHECK(file_count_substr(g_cu_log_path, "cuStreamSynchronize") == 0);
    (void)alien_ml_ffi_cgraph_end(st, &(int32_t){-1});

    /* 4f. Eager scratch regrowth works independently of gid1 & gid2 private graph scratch,
     *     and both gid1 and gid2 replay cleanly afterwards! */
    CHECK(alien_ml_ffi_fp8_lt_gemm_ex(st, &gd_big) == RT_FFI_OK);
    CHECK(alien_ml_ffi_cgraph_launch_fast(st, gid1) == RT_FFI_OK);
    CHECK(alien_ml_ffi_cgraph_launch_ex(st, gid2, 1, 2) == RT_FFI_OK);
    CHECK(alien_ml_ffi_cuda_sync(st) == RT_FFI_OK);
    CHECK(alien_ml_ffi_cgraph_free(st, gid1) == RT_FFI_OK);
    CHECK(alien_ml_ffi_cgraph_free(st, gid2) == RT_FFI_OK);

    /* 4g. Stream-free reclamation: 40 create/use/gemm/free cycles exceed the 32-entry table
     *     and verify rt_fp8_lt_on_stream_free detaches and releases stream workspaces cleanly! */
    char resp[256], cmd[128];
    for (int si = 0; si < 40; ++si) {
        rpc_ok(st, "STREAM_CREATE", resp, sizeof(resp));
        int sid = -1;
        CHECK(sscanf(resp, "OK %*d %d", &sid) == 1 && sid > 0);
        snprintf(cmd, sizeof(cmd), "STREAM_SET %d", sid);
        rpc_ok(st, cmd, resp, sizeof(resp));
        CHECK(alien_ml_ffi_fp8_lt_gemm_ex(st, &gd) == RT_FFI_OK);
        snprintf(cmd, sizeof(cmd), "STREAM_FREE %d", sid);
        rpc_ok(st, cmd, resp, sizeof(resp));
    }

    /* 4h. Capture-query driver fault poisons session (never misreported as ERR_CAPTURE). */
    setenv("ALIEN_ML_MOCK_CUDA_FAIL_CAP_QUERY", "1", 1);
    CHECK(alien_ml_ffi_fp8_lt_gemm_ex(st, &gd) == RT_FFI_E_POISONED);
    CHECK(strstr(alien_ml_ffi_last_error(), "ERR_SESSION_POISONED") != NULL);
    unsetenv("ALIEN_ML_MOCK_CUDA_FAIL_CAP_QUERY");

    uint64_t all_h[] = { ha, hb, hd, hbias, hsca, hscb, hamax, hramax, b_a, b_b, b_d };
    for (size_t i = 0; i < sizeof(all_h) / sizeof(all_h[0]); ++i) {
        (void)alien_ml_ffi_free(st, all_h[i]);
    }
    CHECK(alien_ml_ffi_destroy(st) == RT_FFI_OK);
    unlink(g_cu_log_path);
    printf("[PASS] Mock CUDA sm_80 + per-graph private scratch + 40x STREAM_FREE + capture safety\n");
}

/* 5. Mock CUDA sm_90 (Hopper HW FP8) path coverage: Direct Path 1, Transpose, Native FP8 Amax,
 *    Fast Path 3 (FP16 + SiLU + amax routed via F32 scratch), and sm_90 CUDA Graph capture! */
static void test_mock_cuda_sm90_hw_paths(const char *mock_cuda_path) {
    setenv("ALIEN_ML_ALLOW_MOCK", "1", 1);
    setenv("ALIEN_ML_CUDA_LIB", mock_cuda_path, 1);
    setenv("ALIEN_ML_MOCK_CC_MAJOR", "9", 1);
    setenv("ALIEN_ML_MOCK_CC_MINOR", "0", 1);
    unlink(g_cu_log_path);

    RtFfiState *st = alien_ml_ffi_gpu_create("cuda", 0, 2);
    CHECK(st != NULL && alien_ml_ffi_gpu_is_cuda(st) == 1);
    CHECK(alien_ml_ffi_fp8_lt_prepare(st, 65536) == RT_FFI_OK);

    const int M = 16, N = 32, K = 32;
    uint64_t ha = up_zeros(st, RT_FFI_U8, M * K, 1);
    uint64_t hb = up_zeros(st, RT_FFI_U8, N * K, 1);
    uint64_t hd_bf16 = up_zeros(st, RT_FFI_BF16, M * N, 2);
    uint64_t hd_fp16 = up_zeros(st, RT_FFI_F16, M * N, 2);
    uint64_t hd_e4m3 = up_zeros(st, RT_FFI_U8, M * N, 1);
    uint64_t hbias_bf16 = up_zeros(st, RT_FFI_BF16, N, 2);
    uint64_t hbias_fp16 = up_zeros(st, RT_FFI_F16, N, 2);
    uint64_t hsca_m = up_zeros(st, RT_FFI_F32, M, 4);
    uint64_t hscb_n = up_zeros(st, RT_FFI_F32, N, 4);
    uint64_t hsc1 = up_zeros(st, RT_FFI_F32, 1, 4);
    uint64_t hamax = up_zeros(st, RT_FFI_F32, 1, 4);
    uint64_t hramax = up_zeros(st, RT_FFI_F32, M, 4);

    /* 5a. Direct Path 1: E4M3 x E4M3 -> BF16, RELU_BIAS, ROWWISE (native OUTER_VEC_32F): 0 auxiliary kernels! */
    RtFfiFp8LtGemmDesc gd_direct;
    memset(&gd_direct, 0, sizeof(gd_direct));
    gd_direct.a_h = ha; gd_direct.b_h = hb; gd_direct.d_h = hd_bf16; gd_direct.bias_h = hbias_bf16;
    gd_direct.scale_a_h = hsca_m; gd_direct.scale_b_h = hscb_n;
    gd_direct.M = M; gd_direct.N = N; gd_direct.K = K;
    gd_direct.alpha = 1.0f; gd_direct.beta = 0.0f;
    gd_direct.a_dtype = RT_FFI_FP8_DT_E4M3; gd_direct.b_dtype = RT_FFI_FP8_DT_E4M3;
    gd_direct.d_dtype = RT_FFI_FP8_DT_BF16; gd_direct.bias_dtype = RT_FFI_FP8_DT_BF16;
    gd_direct.epilogue = RT_FFI_FP8_EPI_RELU_BIAS;
    gd_direct.scale_mode = RT_FFI_FP8_SCALE_ROWWISE;
    gd_direct.trans_a = 0; gd_direct.trans_b = 1; gd_direct.fast_accum = 1;

    unlink(g_cu_log_path);
    setenv("ALIEN_ML_MOCK_CUDA_LOG", g_cu_log_path, 1);
    CHECK(alien_ml_ffi_fp8_lt_gemm_ex(st, &gd_direct) == RT_FFI_OK);
    unsetenv("ALIEN_ML_MOCK_CUDA_LOG");
    CHECK(file_count_substr(g_cu_log_path, "cuLaunchKernel") == 0);

    /* 5b. Direct Path 1 + Transpose (TN: trans_a=1, trans_b=0): exactly 2 transpose launches, 0 dequant! */
    RtFfiFp8LtGemmDesc gd_tn = gd_direct;
    gd_tn.a_dtype = RT_FFI_FP8_DT_E5M2;
    gd_tn.epilogue = RT_FFI_FP8_EPI_NONE;
    gd_tn.bias_h = 0;
    gd_tn.scale_mode = RT_FFI_FP8_SCALE_NONE;
    gd_tn.scale_a_h = 0; gd_tn.scale_b_h = 0;
    gd_tn.trans_a = 1; gd_tn.trans_b = 0;

    unlink(g_cu_log_path);
    setenv("ALIEN_ML_MOCK_CUDA_LOG", g_cu_log_path, 1);
    CHECK(alien_ml_ffi_fp8_lt_gemm_ex(st, &gd_tn) == RT_FFI_OK);
    unsetenv("ALIEN_ML_MOCK_CUDA_LOG");
    CHECK(file_count_substr(g_cu_log_path, "cuLaunchKernel") == 2);

    /* 5c. Direct Path 1 + native FP8 amax_d (E4M3 output + scale_d + amax_d): 0 auxiliary kernels! */
    RtFfiFp8LtGemmDesc gd_fp8_out;
    memset(&gd_fp8_out, 0, sizeof(gd_fp8_out));
    gd_fp8_out.a_h = ha; gd_fp8_out.b_h = hb; gd_fp8_out.d_h = hd_e4m3;
    gd_fp8_out.scale_a_h = hsc1; gd_fp8_out.scale_b_h = hsc1; gd_fp8_out.scale_d_h = hsc1;
    gd_fp8_out.amax_d_h = hamax;
    gd_fp8_out.M = M; gd_fp8_out.N = N; gd_fp8_out.K = K;
    gd_fp8_out.alpha = 1.0f; gd_fp8_out.beta = 0.0f;
    gd_fp8_out.a_dtype = RT_FFI_FP8_DT_E4M3; gd_fp8_out.b_dtype = RT_FFI_FP8_DT_E4M3;
    gd_fp8_out.d_dtype = RT_FFI_FP8_DT_E4M3;
    gd_fp8_out.epilogue = RT_FFI_FP8_EPI_NONE; gd_fp8_out.scale_mode = RT_FFI_FP8_SCALE_TENSOR;
    gd_fp8_out.trans_a = 0; gd_fp8_out.trans_b = 1; gd_fp8_out.fast_accum = 1;

    unlink(g_cu_log_path);
    setenv("ALIEN_ML_MOCK_CUDA_LOG", g_cu_log_path, 1);
    CHECK(alien_ml_ffi_fp8_lt_gemm_ex(st, &gd_fp8_out) == RT_FFI_OK);
    unsetenv("ALIEN_ML_MOCK_CUDA_LOG");
    CHECK(file_count_substr(g_cu_log_path, "cuLaunchKernel") == 0);

    /* 5d. Fast Path 3 (FP16 D + SILU_BIAS + amax_d + row_amax_d): routes through F32 scratch +
     *     exactly 1 post_epilogue launch (never reads rounded FP16 D for amax/SiLU)! */
    RtFfiFp8LtGemmDesc gd_fp3;
    memset(&gd_fp3, 0, sizeof(gd_fp3));
    gd_fp3.a_h = ha; gd_fp3.b_h = hb; gd_fp3.d_h = hd_fp16; gd_fp3.bias_h = hbias_fp16;
    gd_fp3.amax_d_h = hamax; gd_fp3.row_amax_d_h = hramax;
    gd_fp3.M = M; gd_fp3.N = N; gd_fp3.K = K;
    gd_fp3.alpha = 1.0f; gd_fp3.beta = 0.0f;
    gd_fp3.a_dtype = RT_FFI_FP8_DT_E4M3; gd_fp3.b_dtype = RT_FFI_FP8_DT_E4M3;
    gd_fp3.d_dtype = RT_FFI_FP8_DT_FP16; gd_fp3.bias_dtype = RT_FFI_FP8_DT_FP16;
    gd_fp3.epilogue = RT_FFI_FP8_EPI_SILU_BIAS; gd_fp3.scale_mode = RT_FFI_FP8_SCALE_NONE;
    gd_fp3.trans_a = 0; gd_fp3.trans_b = 1; gd_fp3.fast_accum = 1;

    unlink(g_cu_log_path);
    setenv("ALIEN_ML_MOCK_CUDA_LOG", g_cu_log_path, 1);
    CHECK(alien_ml_ffi_fp8_lt_gemm_ex(st, &gd_fp3) == RT_FFI_OK);
    unsetenv("ALIEN_ML_MOCK_CUDA_LOG");
    CHECK(file_count_substr(g_cu_log_path, "cuLaunchKernel") == 1);

    /* 5e. Capture all 4 sm_90 paths inside one CUDA Graph: 0 allocs/frees/loads/syncs! */
    int32_t gid = -1;
    CHECK(alien_ml_ffi_cgraph_begin(st) == RT_FFI_OK);
    unlink(g_cu_log_path);
    setenv("ALIEN_ML_MOCK_CUDA_LOG", g_cu_log_path, 1);
    CHECK(alien_ml_ffi_fp8_lt_gemm_ex(st, &gd_direct) == RT_FFI_OK);
    CHECK(alien_ml_ffi_fp8_lt_gemm_ex(st, &gd_tn) == RT_FFI_OK);
    CHECK(alien_ml_ffi_fp8_lt_gemm_ex(st, &gd_fp8_out) == RT_FFI_OK);
    CHECK(alien_ml_ffi_fp8_lt_gemm_ex(st, &gd_fp3) == RT_FFI_OK);
    unsetenv("ALIEN_ML_MOCK_CUDA_LOG");
    CHECK(file_count_substr(g_cu_log_path, "cuModuleLoadDataEx") == 0);
    CHECK(file_count_substr(g_cu_log_path, "cuMemAlloc_v2") == 0);
    CHECK(file_count_substr(g_cu_log_path, "cuMemFree_v2") == 0);
    CHECK(file_count_substr(g_cu_log_path, "cuStreamSynchronize") == 0);
    CHECK(file_count_substr(g_cu_log_path, "cuCtxSynchronize") == 0);
    CHECK(file_count_substr(g_cu_log_path, "cuLaunchKernel") == 3); /* 0 + 2 + 0 + 1 */
    CHECK(alien_ml_ffi_cgraph_end(st, &gid) == RT_FFI_OK && gid >= 0);
    CHECK(alien_ml_ffi_cgraph_launch_fast(st, gid) == RT_FFI_OK);
    CHECK(alien_ml_ffi_cuda_sync(st) == RT_FFI_OK);
    CHECK(alien_ml_ffi_cgraph_free(st, gid) == RT_FFI_OK);

    /* 5f. Non-16B-aligned bias_ptr (2B-aligned BF16) and rowwise scale_a_ptr (4B-aligned F32) MUST
     *     bypass cuBLASLt Direct Path (which requires 16B alignment) and route via Fast Path 3! */
    {
        _Alignas(16) uint16_t raw_bias[64] = {0};
        _Alignas(16) float raw_sca[64] = {0};
        uint64_t hbias_u2 = 0, hsca_u4 = 0;
        CHECK(alien_ml_dlpack_wrap_cuda(st, RT_FFI_BF16, (uint64_t)(uintptr_t)(raw_bias + 1), N, &hbias_u2) == RT_FFI_OK);
        CHECK(alien_ml_dlpack_wrap_cuda(st, RT_FFI_F32, (uint64_t)(uintptr_t)(raw_sca + 1), M, &hsca_u4) == RT_FFI_OK);

        RtFfiFp8LtGemmDesc gd_ubias = gd_direct;
        gd_ubias.bias_h = hbias_u2;
        gd_ubias.scale_mode = RT_FFI_FP8_SCALE_NONE;
        gd_ubias.scale_a_h = 0; gd_ubias.scale_b_h = 0;
        unlink(g_cu_log_path);
        setenv("ALIEN_ML_MOCK_CUDA_LOG", g_cu_log_path, 1);
        CHECK(alien_ml_ffi_fp8_lt_gemm_ex(st, &gd_ubias) == RT_FFI_OK);
        unsetenv("ALIEN_ML_MOCK_CUDA_LOG");
        CHECK(file_count_substr(g_cu_log_path, "cuLaunchKernel") == 1);

        RtFfiFp8LtGemmDesc gd_usca = gd_direct;
        gd_usca.epilogue = RT_FFI_FP8_EPI_NONE;
        gd_usca.bias_h = 0;
        gd_usca.scale_a_h = hsca_u4;
        unlink(g_cu_log_path);
        setenv("ALIEN_ML_MOCK_CUDA_LOG", g_cu_log_path, 1);
        CHECK(alien_ml_ffi_fp8_lt_gemm_ex(st, &gd_usca) == RT_FFI_OK);
        unsetenv("ALIEN_ML_MOCK_CUDA_LOG");
        CHECK(file_count_substr(g_cu_log_path, "cuLaunchKernel") == 1);

        CHECK(alien_ml_ffi_free(st, hbias_u2) == RT_FFI_OK);
        CHECK(alien_ml_ffi_free(st, hsca_u4) == RT_FFI_OK);
    }

    uint64_t all_h[] = { ha, hb, hd_bf16, hd_fp16, hd_e4m3, hbias_bf16, hbias_fp16,
                         hsca_m, hscb_n, hsc1, hamax, hramax };
    for (size_t i = 0; i < sizeof(all_h) / sizeof(all_h[0]); ++i) {
        CHECK(alien_ml_ffi_free(st, all_h[i]) == RT_FFI_OK);
    }
    CHECK(alien_ml_ffi_destroy(st) == RT_FFI_OK);
    unlink(g_cu_log_path);
    unsetenv("ALIEN_ML_MOCK_CC_MAJOR");
    unsetenv("ALIEN_ML_MOCK_CC_MINOR");
    unsetenv("ALIEN_ML_CUDA_LIB");
    unsetenv("ALIEN_ML_ALLOW_MOCK");
    printf("[PASS] Mock CUDA sm_90 HW FP8 paths (Direct, TN Transpose, Native Amax, Fast Path 3, Graph capture)\n");
}

/* 6. Missing libcublasLt regression (HIGH 2): prepare/gemm fail cleanly with RT_FFI_E_UNSUPPORTED
 *    without destroying or leaking an existing st->cublaslt (used by classic cuBLAS graph leases).
 *    Hermetic via ALIEN_ML_CUBLASLT_LIB=/nonexistent/... even on CUDA hosts with real libcublasLt. */
static void test_mock_cuda_missing_lt(const char *mock_cuda_path) {
    setenv("ALIEN_ML_ALLOW_MOCK", "1", 1);
    setenv("ALIEN_ML_CUDA_LIB", mock_cuda_path, 1);
    setenv("ALIEN_ML_CUBLASLT_LIB", "/nonexistent/alien_missing_libcublasLt.so.12", 1);

    RtFfiState *st = alien_ml_ffi_gpu_create("cuda", 0, 2);
    CHECK(st != NULL && alien_ml_ffi_gpu_is_cuda(st) == 1);
    /* First prepare initializes st->cublaslt with handle == NULL and fails with RT_FFI_E_UNSUPPORTED. */
    CHECK(alien_ml_ffi_fp8_lt_prepare(st, 65536) == RT_FFI_E_UNSUPPORTED);
    /* Second prepare MUST NOT overwrite or shut down st->cublaslt (0 leaks, 0 UAF). */
    CHECK(alien_ml_ffi_fp8_lt_prepare(st, 65536) == RT_FFI_E_UNSUPPORTED);
    CHECK(alien_ml_ffi_destroy(st) == RT_FFI_OK);

    unsetenv("ALIEN_ML_CUBLASLT_LIB");
    unsetenv("ALIEN_ML_CUDA_LIB");
    unsetenv("ALIEN_ML_ALLOW_MOCK");
    printf("[PASS] Missing libcublasLt fails with RT_FFI_E_UNSUPPORTED without clobbering st->cublaslt\n");
}

int main(int argc, char **argv) {
    if (argc >= 3 && strcmp(argv[1], "--missing-lt") == 0) {
        test_mock_cuda_missing_lt(argv[2]);
        printf("[PASS] test_rt_fp8_lt --missing-lt PASSED\n");
        return 0;
    }
    RtFfiState *st = alien_ml_ffi_create("cpu", 2);
    CHECK(st != NULL);
    test_cpu_fp8_codecs(st);
    test_cpu_gemm_matrix(st);
    test_validation_and_aliasing(st);
    CHECK(alien_ml_ffi_destroy(st) == RT_FFI_OK);

    if (argc >= 2 && argv[1][0] != '\0') {
        init_cu_log_path(argc >= 3 ? argv[2] : NULL);
        test_mock_cuda_sm80_and_capture(argv[1]);
        test_mock_cuda_sm90_hw_paths(argv[1]);
    } else {
        printf("[SKIP] Mock CUDA FP8 Lt checks: no mock_libcuda.so argument provided\n");
    }
    printf("[PASS] test_rt_fp8_lt ALL PASSED\n");
    return 0;
}
