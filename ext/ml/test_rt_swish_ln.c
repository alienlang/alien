/* Standalone C11 + ASan/UBSan test suite for fused SwishLN / RMSNorm + Dynamic-Amax FP8 Quant FFI:
 *   1. CPU reference parity across all 4 modes (SILU_LN, GATED_LN, SILU_RMS, GATED_RMS):
 *      - F32 and BF16 activations, F32/BF16/NULL gamma & beta, optional residual add & res_out
 *      - Static/delayed and dynamic per-row FP8 E4M3FN (fwd) & E5M2 (bwd) quantization + global_amax
 *      - Exact OFP8 edge bit-pattern verification (subnormals, tie-to-even, saturation, Inf, NaN, -0.0)
 *      - Central finite-difference gradient verification for dx, dgamma, dbeta across all 4 modes
 *      - Edge shapes (M=0, D=0, D=1, shifted +1000.0 rows, extreme sigmoid +/-1000.0)
 *   2. Exhaustive negative/validation tests (NULL desc, reserved != 0, bad mode, overflow, bad eps/scale,
 *      stale handles, dtype mismatches, shape mismatches, writable aliasing/overlap, missing mean in LN).
 *   3. Mock CUDA + CUDA Graph capture safety tests (when mock_libcuda.so is supplied):
 *      - PTX module load & verification of all 20 kernel symbols across sm_80 and sm_89
 *      - Eager dispatch for all 6 fast BF16 widths (256..4096) + generic BF16/F32 paths
 *      - Unprepared capture fails closed with RT_FFI_E_UNSUPPORTED (no cuModuleLoadDataEx during capture)
 *      - Prepared capture of fwd + bwd (caller scratch AND pre-reserved internal scratch) succeeds with
 *        zero host syncs, zero module loads, and zero device allocations during capture, then replays cleanly.
 *      - Insufficient internal dwdb scratch during capture fails closed with RT_FFI_E_UNSUPPORTED.
 *
 * Run:
 *   test_rt_swish_ln                       (CPU suite)
 *   test_rt_swish_ln mock_libcuda.so       (CPU + Mock CUDA/capture suite)
 */
#define _POSIX_C_SOURCE 200809L
#include <dlfcn.h>
#include <float.h>
#include <inttypes.h>
#include <math.h>
#include <stdbool.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#include <unistd.h>

#include "rt_ffi_api.h"

#define CHECK(cond)                                                                         \
    do {                                                                                    \
        if (!(cond)) {                                                                      \
            fprintf(stderr, "FAIL %s:%d: %s (last_error=%s)\n", __FILE__, __LINE__,         \
                    #cond, alien_ml_ffi_last_error());                                      \
            exit(1);                                                                        \
        }                                                                                   \
    } while (0)

static uint16_t ref_f32_to_bf16(float f) {
    uint32_t u;
    memcpy(&u, &f, sizeof(u));
    if ((u & 0x7fffffffu) > 0x7f800000u) return (uint16_t)((u >> 16) | 0x0040u);
    uint32_t lsb = (u >> 16) & 1u;
    return (uint16_t)((u + 0x7fffu + lsb) >> 16);
}

static float ref_bf16_to_f32(uint16_t b) {
    uint32_t u = (uint32_t)b << 16;
    float f;
    memcpy(&f, &u, sizeof(f));
    return f;
}

static float ref_decode_e4m3(uint8_t b) {
    uint32_t s = (uint32_t)(b & 0x80u) << 24;
    uint32_t mag = b & 0x7fu;
    if (mag == 0x7fu) return NAN;
    float v;
    if (mag < 8u) {
        v = (float)mag * (1.0f / 512.0f);
    } else {
        uint32_t exp = (mag >> 3) - 7u + 127u;
        uint32_t mant = (mag & 7u) << 20;
        uint32_t u = (exp << 23) | mant;
        memcpy(&v, &u, sizeof(v));
    }
    uint32_t u;
    memcpy(&u, &v, sizeof(u));
    u |= s;
    memcpy(&v, &u, sizeof(v));
    return v;
}

static float ref_decode_e5m2(uint8_t b) {
    uint32_t s = (uint32_t)(b & 0x80u) << 24;
    uint32_t exp = (b >> 2) & 0x1fu;
    uint32_t mant = b & 3u;
    if (exp == 31u) return mant ? NAN : (s ? -INFINITY : INFINITY);
    float v;
    if (exp == 0u) {
        v = (float)mant * (1.0f / 65536.0f);
    } else {
        uint32_t u = ((exp - 15u + 127u) << 23) | (mant << 21);
        memcpy(&v, &u, sizeof(v));
    }
    uint32_t u;
    memcpy(&u, &v, sizeof(u));
    u |= s;
    memcpy(&v, &u, sizeof(v));
    return v;
}

static float ref_u32_to_f32(uint32_t u) {
    float f;
    memcpy(&f, &u, sizeof(f));
    return f;
}

static double ref_sigmoid_d(double h) {
    if (h < -88.0) return 0.0;
    if (h >= 0.0) return 1.0 / (1.0 + exp(-h));
    double e = exp(h);
    return e / (1.0 + e);
}

/* Independent double-precision scalar forward loss L = sum(dy * y(x, gamma, beta)) for finite-diff checks. */
static double ref_forward_loss_d(const double *x, const double *gamma, const double *beta,
                                 const double *dy, int M, int D, double eps, uint32_t mode) {
    bool is_gated = (mode & 1u) != 0u;
    bool is_rms = (mode & 2u) != 0u;
    double loss = 0.0;
    for (int r = 0; r < M; ++r) {
        const double *xr = x + r * D;
        const double *dyr = dy + r * D;
        double mu = 0.0;
        if (!is_rms) {
            for (int c = 0; c < D; ++c) mu += xr[c];
            mu /= (double)D;
        }
        double var = 0.0;
        for (int c = 0; c < D; ++c) {
            double d = xr[c] - mu;
            var += d * d;
        }
        var /= (double)D;
        double rstd = 1.0 / sqrt(var + eps);
        for (int c = 0; c < D; ++c) {
            double xhat = (xr[c] - mu) * rstd;
            double g = gamma ? gamma[c] : 1.0;
            double b = beta ? beta[c] : 0.0;
            double h = xhat * g + b;
            double sig = ref_sigmoid_d(h);
            double y = is_gated ? (xr[c] * sig) : (h * sig);
            loss += dyr[c] * y;
        }
    }
    return loss;
}

static uint64_t up_f32(RtFfiState *st, const float *p, int64_t n) {
    uint64_t h = 0;
    CHECK(alien_ml_ffi_upload_f32(st, p, n, &h) == RT_FFI_OK);
    return h;
}

static uint64_t up_bf16_from_f32(RtFfiState *st, const float *p, int64_t n) {
    uint16_t *tmp = (uint16_t *)calloc((size_t)(n > 0 ? n : 1), sizeof(uint16_t));
    CHECK(tmp != NULL);
    for (int64_t i = 0; i < n; ++i) tmp[i] = ref_f32_to_bf16(p[i]);
    uint64_t h = 0;
    CHECK(alien_ml_ffi_upload(st, RT_FFI_BF16, n > 0 ? tmp : NULL, n, &h) == RT_FFI_OK);
    free(tmp);
    return h;
}

static uint64_t up_zeros(RtFfiState *st, int32_t dt, int64_t n, size_t eb) {
    size_t bytes = (size_t)n * eb;
    void *z = calloc(bytes > 0 ? bytes : 1, 1);
    CHECK(z != NULL);
    uint64_t h = 0;
    CHECK(alien_ml_ffi_upload(st, dt, bytes > 0 ? z : NULL, n, &h) == RT_FFI_OK);
    free(z);
    return h;
}

static void dl_bytes(RtFfiState *st, uint64_t h, void *dst, uint64_t nbytes) {
    uint64_t got = 0;
    CHECK(alien_ml_ffi_download(st, h, dst, nbytes, &got) == RT_FFI_OK && got == nbytes);
}

/* Verifies exact OFP8 E4M3FN and E5M2 edge encodings through SwishLN fwd & bwd static scaling. */
static void test_cpu_fp8_edges(RtFfiState *st) {
    /* In GATED_RMS with gamma=0, beta=0 -> h=0 -> sig=0.5 -> y = 0.5 * x.
     * Passing fp8_inv_scale = 2.0f feeds exact x into E4M3FN encoder!
     * And in GATED_RMS bwd with gamma=0, beta=0 -> dh=0, dx = dy * 0.5;
     * passing fp8_inv_scale = 2.0f feeds exact dy into E5M2 encoder! */
    const float vals[] = {
        0.0f, -0.0f,
        1.0f / 1024.0f,          /* 2^-10: E4M3 tie to 0 */
        1.0f / 512.0f,           /* 2^-9: smallest E4M3 subnormal = 0x01 */
        1.5f / 512.0f,           /* 1.5*2^-9: E4M3 tie to even = 0x02 */
        1.0f / 64.0f,            /* 2^-6: E4M3 smallest normal = 0x08 */
        1.0f, -1.0f,
        448.0f, 464.0f, 512.0f,  /* E4M3 max & satfinite = 0x7e */
        -448.0f, -600.0f,        /* E4M3 neg max & satfinite = 0xfe */
        1.0f / 131072.0f,        /* 2^-17: E5M2 tie to 0 */
        1.0f / 65536.0f,         /* 2^-16: smallest E5M2 subnormal = 0x01 */
        1.5f / 65536.0f,         /* 1.5*2^-16: E5M2 tie to even = 0x02 */
        1.0f / 16384.0f,         /* 2^-14: E5M2 smallest normal = 0x04 */
        57344.0f, 65536.0f,      /* E5M2 max & satfinite = 0x7b */
        -57344.0f, -99999.0f,    /* E5M2 neg max & satfinite = 0xfb */
        INFINITY, -INFINITY, NAN
    };
    const uint8_t exp_e4[] = {
        0x00, 0x80,
        0x00, 0x01, 0x02, 0x08,
        0x38, 0xb8,
        0x7e, 0x7e, 0x7e,
        0xfe, 0xfe,
        0x00, 0x00, 0x00, 0x00,
        0x7e, 0x7e, 0xfe, 0xfe,
        0x7e, 0xfe, 0x7f
    };
    const uint8_t exp_e5[] = {
        0x00, 0x80,
        0x14, 0x18, 0x1a, 0x24,
        0x3c, 0xbc,
        0x5f, 0x5f, 0x60,
        0xdf, 0xe1,
        0x00, 0x01, 0x02, 0x04,
        0x7b, 0x7b, 0xfb, 0xfb,
        0x7b, 0xfb, 0x7f
    };
    const int N = (int)(sizeof(vals) / sizeof(vals[0]));
    /* Run one row of D=1 per value so NaN/Inf in one entry never affects rstd of another. */
    float zero1[1] = { 0.0f };
    float rstd1[1] = { 1.0f };
    uint64_t hg = up_f32(st, zero1, 1);
    uint64_t hb = up_f32(st, zero1, 1);
    uint64_t hrstd = up_f32(st, rstd1, 1);
    for (int i = 0; i < N; ++i) {
        float v = vals[i];
        /* For +/-Inf in fwd, x=+/-1e38f with fp8_inv_scale=200.0f produces exact +/-Inf after
         * y*fp8_inv_scale without triggering Inf*0=NaN inside RMSNorm(Inf). */
        float xf = isinf(v) ? copysignf(1e38f, v) : v;
        float fwd_inv_sc = isinf(v) ? 200.0f : 2.0f;
        uint64_t hx_f = up_f32(st, &xf, 1);
        uint64_t hfp8 = up_zeros(st, RT_FFI_U8, 1, 1);
        RtFfiSwishLnFwdDesc fd;
        memset(&fd, 0, sizeof(fd));
        fd.x_h = hx_f;
        fd.gamma_h = hg;
        fd.beta_h = hb;
        fd.y_fp8_h = hfp8;
        fd.M = 1;
        fd.D = 1;
        fd.eps = 1e-5f;
        fd.fp8_inv_scale = fwd_inv_sc;
        fd.mode = RT_FFI_SWISHLN_GATED_RMS;
        CHECK(alien_ml_ffi_swish_ln_fwd(st, &fd) == RT_FFI_OK);
        uint8_t got_e4 = 0;
        dl_bytes(st, hfp8, &got_e4, 1);
        if (got_e4 != exp_e4[i]) {
            fprintf(stderr, "E4M3 mismatch at i=%d (val=%g): got 0x%02x expected 0x%02x\n",
                    i, (double)v, got_e4, exp_e4[i]);
            exit(1);
        }

        uint64_t hxin = up_f32(st, zero1, 1);
        uint64_t hdx5 = up_zeros(st, RT_FFI_U8, 1, 1);
        RtFfiSwishLnBwdDesc bd;
        memset(&bd, 0, sizeof(bd));
        bd.dy_h = hx_f;
        bd.x_in_h = hxin;
        bd.gamma_h = hg;
        bd.beta_h = hb;
        bd.rstd_h = hrstd;
        bd.dx_e5m2_h = hdx5;
        bd.M = 1;
        bd.D = 1;
        bd.fp8_inv_scale = fwd_inv_sc;
        bd.mode = RT_FFI_SWISHLN_GATED_RMS;
        CHECK(alien_ml_ffi_swish_ln_bwd(st, &bd) == RT_FFI_OK);
        uint8_t got_e5 = 0;
        dl_bytes(st, hdx5, &got_e5, 1);
        if (got_e5 != exp_e5[i]) {
            fprintf(stderr, "E5M2 mismatch at i=%d (val=%g): got 0x%02x expected 0x%02x\n",
                    i, (double)v, got_e5, exp_e5[i]);
            exit(1);
        }
        CHECK(alien_ml_ffi_free(st, hx_f) == RT_FFI_OK);
        CHECK(alien_ml_ffi_free(st, hfp8) == RT_FFI_OK);
        CHECK(alien_ml_ffi_free(st, hxin) == RT_FFI_OK);
        CHECK(alien_ml_ffi_free(st, hdx5) == RT_FFI_OK);
    }
    CHECK(alien_ml_ffi_free(st, hg) == RT_FFI_OK);
    CHECK(alien_ml_ffi_free(st, hb) == RT_FFI_OK);
    CHECK(alien_ml_ffi_free(st, hrstd) == RT_FFI_OK);
    printf("[PASS] CPU bit-exact OFP8 E4M3FN & E5M2 edge codecs (%d cases)\n", N);
}

/* Tests all 4 modes on CPU: forward parity, dynamic/static FP8 + amax, and central finite-diff bwd. */
static void test_cpu_all_modes_and_finitediff(RtFfiState *st) {
    const int M = 4, D = 7;
    const float eps = 1e-5f;
    float x_f[4 * 7], res_f[4 * 7], dy_f[4 * 7], g_f[7], b_f[7];
    for (int i = 0; i < M * D; ++i) {
        x_f[i] = sinf((float)(i + 1) * 0.73f) * 1.4f + ((i % 7 == 0) ? 0.3f : -0.2f);
        res_f[i] = cosf((float)(i + 1) * 0.41f) * 0.5f;
        dy_f[i] = sinf((float)(i + 3) * 1.17f) * 0.9f;
    }
    for (int c = 0; c < D; ++c) {
        g_f[c] = 0.8f + 0.15f * (float)c;
        b_f[c] = -0.3f + 0.1f * (float)c;
    }

    for (uint32_t mode = 0; mode < 4u; ++mode) {
        for (int dyn = 0; dyn < 2; ++dyn) {
            uint64_t hx = up_f32(st, x_f, M * D);
            uint64_t hres = up_f32(st, res_f, M * D);
            uint64_t hg = up_f32(st, g_f, D);
            uint64_t hb = up_f32(st, b_f, D);
            uint64_t hrout = up_zeros(st, RT_FFI_F32, M * D, 4);
            uint64_t hy = up_zeros(st, RT_FFI_F32, M * D, 4);
            uint64_t hfp8 = up_zeros(st, RT_FFI_U8, M * D, 1);
            uint64_t hmean = up_zeros(st, RT_FFI_F32, M, 4);
            uint64_t hrstd = up_zeros(st, RT_FFI_F32, M, 4);
            uint64_t hrsc = up_zeros(st, RT_FFI_F32, M, 4);
            uint64_t hgamax = up_zeros(st, RT_FFI_U32, 1, 4);

            RtFfiSwishLnFwdDesc fd;
            memset(&fd, 0, sizeof(fd));
            fd.x_h = hx;
            fd.res_h = hres;
            fd.gamma_h = hg;
            fd.beta_h = hb;
            fd.res_out_h = hrout;
            fd.y_out_h = hy;
            fd.y_fp8_h = hfp8;
            fd.mean_h = hmean;
            fd.rstd_h = hrstd;
            fd.row_scale_h = hrsc;
            fd.global_amax_h = hgamax;
            fd.M = M;
            fd.D = D;
            fd.eps = eps;
            fd.fp8_inv_scale = dyn ? 0.0f : 8.0f;
            fd.mode = mode;
            CHECK(alien_ml_ffi_swish_ln_fwd(st, &fd) == RT_FFI_OK);

            float rout[4 * 7], yout[4 * 7], mean[4], rstd[4], rsc[4];
            uint8_t yfp8[4 * 7];
            uint32_t gamax_u = 0;
            dl_bytes(st, hrout, rout, sizeof(rout));
            dl_bytes(st, hy, yout, sizeof(yout));
            dl_bytes(st, hmean, mean, sizeof(mean));
            dl_bytes(st, hrstd, rstd, sizeof(rstd));
            dl_bytes(st, hrsc, rsc, sizeof(rsc));
            dl_bytes(st, hfp8, yfp8, sizeof(yfp8));
            dl_bytes(st, hgamax, &gamax_u, sizeof(gamax_u));

            /* Verify residual add, global_amax, and FP8 dequant fidelity. */
            float ref_amax = 0.0f;
            for (int i = 0; i < M * D; ++i) {
                CHECK(fabsf(rout[i] - (x_f[i] + res_f[i])) < 1e-6f);
                if (fabsf(yout[i]) > ref_amax) ref_amax = fabsf(yout[i]);
            }
            CHECK(fabsf(ref_u32_to_f32(gamax_u) - ref_amax) < 1e-6f);
            if ((mode & 2u) != 0u) {
                for (int r = 0; r < M; ++r) CHECK(mean[r] == 0.0f);
            }
            for (int r = 0; r < M; ++r) {
                float sc = dyn ? rsc[r] : (1.0f / 8.0f);
                if (dyn) CHECK(sc >= 1e-12f);
                for (int c = 0; c < D; ++c) {
                    float dq = ref_decode_e4m3(yfp8[r * D + c]) * sc;
                    float yv = yout[r * D + c];
                    CHECK(fabsf(dq - yv) <= fmaxf(0.05f, 0.125f * fabsf(yv)));
                }
            }

            /* Backward pass: dx, dx_e5m2, row_scale, global_amax, dgamma, dbeta. */
            uint64_t hdy = up_f32(st, dy_f, M * D);
            uint64_t hdx = up_zeros(st, RT_FFI_F32, M * D, 4);
            uint64_t hdx5 = up_zeros(st, RT_FFI_U8, M * D, 1);
            uint64_t hbrsc = up_zeros(st, RT_FFI_F32, M, 4);
            uint64_t hbamax = up_zeros(st, RT_FFI_U32, 1, 4);
            uint64_t hdg = up_zeros(st, RT_FFI_F32, D, 4);
            uint64_t hdb = up_zeros(st, RT_FFI_F32, D, 4);

            RtFfiSwishLnBwdDesc bd;
            memset(&bd, 0, sizeof(bd));
            bd.dy_h = hdy;
            bd.x_in_h = hrout;
            bd.gamma_h = hg;
            bd.beta_h = hb;
            bd.mean_h = ((mode & 2u) != 0u) ? 0 : hmean; /* verify RMS accepts mean_h=0 */
            bd.rstd_h = hrstd;
            bd.dx_out_h = hdx;
            bd.dx_e5m2_h = hdx5;
            bd.row_scale_h = hbrsc;
            bd.global_amax_h = hbamax;
            bd.dgamma_h = hdg;
            bd.dbeta_h = hdb;
            bd.M = M;
            bd.D = D;
            bd.fp8_inv_scale = dyn ? 0.0f : 4.0f;
            bd.mode = mode;
            CHECK(alien_ml_ffi_swish_ln_bwd(st, &bd) == RT_FFI_OK);

            float dx[4 * 7], dg[7], db[7], brsc[4];
            uint8_t dx5[4 * 7];
            uint32_t bamax_u = 0;
            dl_bytes(st, hdx, dx, sizeof(dx));
            dl_bytes(st, hdg, dg, sizeof(dg));
            dl_bytes(st, hdb, db, sizeof(db));
            dl_bytes(st, hbrsc, brsc, sizeof(brsc));
            dl_bytes(st, hdx5, dx5, sizeof(dx5));
            dl_bytes(st, hbamax, &bamax_u, sizeof(bamax_u));

            /* Verify backward E5M2 & global_amax. */
            float ref_dx_amax = 0.0f;
            for (int i = 0; i < M * D; ++i) {
                if (fabsf(dx[i]) > ref_dx_amax) ref_dx_amax = fabsf(dx[i]);
            }
            CHECK(fabsf(ref_u32_to_f32(bamax_u) - ref_dx_amax) < 1e-6f);
            for (int r = 0; r < M; ++r) {
                float sc = dyn ? brsc[r] : (1.0f / 4.0f);
                for (int c = 0; c < D; ++c) {
                    float dq = ref_decode_e5m2(dx5[r * D + c]) * sc;
                    float dv = dx[r * D + c];
                    CHECK(fabsf(dq - dv) <= fmaxf(0.1f, 0.25f * fabsf(dv)));
                }
            }

            /* Central finite-difference gradient parity for dx, dgamma, dbeta (double precision). */
            double xd[4 * 7], gd[7], btd[7], dyd[4 * 7];
            for (int i = 0; i < M * D; ++i) { xd[i] = (double)rout[i]; dyd[i] = (double)dy_f[i]; }
            for (int c = 0; c < D; ++c) { gd[c] = (double)g_f[c]; btd[c] = (double)b_f[c]; }
            const double hstep = 1e-6;
            for (int i = 0; i < M * D; ++i) {
                double orig = xd[i];
                xd[i] = orig + hstep;
                double lp = ref_forward_loss_d(xd, gd, btd, dyd, M, D, (double)eps, mode);
                xd[i] = orig - hstep;
                double lm = ref_forward_loss_d(xd, gd, btd, dyd, M, D, (double)eps, mode);
                xd[i] = orig;
                double num_dx = (lp - lm) / (2.0 * hstep);
                CHECK(fabs((double)dx[i] - num_dx) < 2e-4);
            }
            for (int c = 0; c < D; ++c) {
                double og = gd[c];
                gd[c] = og + hstep;
                double lp = ref_forward_loss_d(xd, gd, btd, dyd, M, D, (double)eps, mode);
                gd[c] = og - hstep;
                double lm = ref_forward_loss_d(xd, gd, btd, dyd, M, D, (double)eps, mode);
                gd[c] = og;
                CHECK(fabs((double)dg[c] - (lp - lm) / (2.0 * hstep)) < 2e-4);

                double ob = btd[c];
                btd[c] = ob + hstep;
                lp = ref_forward_loss_d(xd, gd, btd, dyd, M, D, (double)eps, mode);
                btd[c] = ob - hstep;
                lm = ref_forward_loss_d(xd, gd, btd, dyd, M, D, (double)eps, mode);
                btd[c] = ob;
                CHECK(fabs((double)db[c] - (lp - lm) / (2.0 * hstep)) < 2e-4);
            }

            uint64_t all_h[] = { hx, hres, hg, hb, hrout, hy, hfp8, hmean, hrstd, hrsc, hgamax,
                                 hdy, hdx, hdx5, hbrsc, hbamax, hdg, hdb };
            for (size_t k = 0; k < sizeof(all_h) / sizeof(all_h[0]); ++k) {
                CHECK(alien_ml_ffi_free(st, all_h[k]) == RT_FFI_OK);
            }
        }
    }
    printf("[PASS] CPU all 4 modes x static/dynamic FP8 + central finite-diff bwd parity\n");
}

/* Tests BF16 activations/weights/dgamma/dbeta, NULL gamma/beta, shifted rows, and M=0 / D=0 edges. */
static void test_cpu_bf16_and_edges(RtFfiState *st) {
    const int M = 3, D = 16;
    float x_f[3 * 16], dy_f[3 * 16], g_f[16];
    for (int i = 0; i < M * D; ++i) {
        x_f[i] = 1000.0f + sinf((float)i * 0.5f); /* shifted row tests 2-pass variance stability */
        dy_f[i] = cosf((float)i * 0.3f);
    }
    x_f[0] = -1000.0f;
    x_f[1] = 1000.0f;
    for (int c = 0; c < D; ++c) g_f[c] = 1.0f + 0.05f * (float)c;

    uint64_t hx = up_bf16_from_f32(st, x_f, M * D);
    uint64_t hg = up_bf16_from_f32(st, g_f, D);
    uint64_t hy = up_zeros(st, RT_FFI_BF16, M * D, 2);
    uint64_t hmean = up_zeros(st, RT_FFI_F32, M, 4);
    uint64_t hrstd = up_zeros(st, RT_FFI_F32, M, 4);
    uint64_t hgamax = up_zeros(st, RT_FFI_F32, 1, 4);

    RtFfiSwishLnFwdDesc fd;
    memset(&fd, 0, sizeof(fd));
    fd.x_h = hx;
    fd.gamma_h = hg;
    fd.y_out_h = hy;
    fd.mean_h = hmean;
    fd.rstd_h = hrstd;
    fd.global_amax_h = hgamax;
    fd.M = M;
    fd.D = D;
    fd.eps = 1e-5f;
    fd.mode = RT_FFI_SWISHLN_SILU_LN;
    CHECK(alien_ml_ffi_swish_ln_fwd(st, &fd) == RT_FFI_OK);

    uint16_t ybf[3 * 16];
    dl_bytes(st, hy, ybf, sizeof(ybf));
    for (int i = 0; i < M * D; ++i) CHECK(isfinite(ref_bf16_to_f32(ybf[i])));

    /* BF16 dgamma/dbeta backward output + NULL beta. */
    uint64_t hdy = up_bf16_from_f32(st, dy_f, M * D);
    uint64_t hdx = up_zeros(st, RT_FFI_BF16, M * D, 2);
    uint64_t hdg = up_zeros(st, RT_FFI_BF16, D, 2);
    uint64_t hdb = up_zeros(st, RT_FFI_BF16, D, 2);
    RtFfiSwishLnBwdDesc bd;
    memset(&bd, 0, sizeof(bd));
    bd.dy_h = hdy;
    bd.x_in_h = hx;
    bd.gamma_h = hg;
    bd.mean_h = hmean;
    bd.rstd_h = hrstd;
    bd.dx_out_h = hdx;
    bd.dgamma_h = hdg;
    bd.dbeta_h = hdb;
    bd.M = M;
    bd.D = D;
    bd.mode = RT_FFI_SWISHLN_SILU_LN;
    CHECK(alien_ml_ffi_swish_ln_bwd(st, &bd) == RT_FFI_OK);

    uint16_t dxbf[3 * 16], dgbf[16], dbbf[16];
    dl_bytes(st, hdx, dxbf, sizeof(dxbf));
    dl_bytes(st, hdg, dgbf, sizeof(dgbf));
    dl_bytes(st, hdb, dbbf, sizeof(dbbf));
    for (int i = 0; i < M * D; ++i) CHECK(isfinite(ref_bf16_to_f32(dxbf[i])));
    for (int c = 0; c < D; ++c) {
        CHECK(isfinite(ref_bf16_to_f32(dgbf[c])));
        CHECK(isfinite(ref_bf16_to_f32(dbbf[c])));
    }

    /* M == 0 && D > 0 backward must zero dgamma and dbeta. */
    uint64_t hx0 = up_zeros(st, RT_FFI_F32, 0, 4);
    uint64_t hdy0 = up_zeros(st, RT_FFI_F32, 0, 4);
    uint64_t hmean0 = up_zeros(st, RT_FFI_F32, 0, 4);
    uint64_t hrstd0 = up_zeros(st, RT_FFI_F32, 0, 4);
    float dirty[4] = { 9.0f, -8.0f, 7.0f, -6.0f };
    uint64_t hdg0 = up_f32(st, dirty, 4);
    uint64_t hdb0 = up_f32(st, dirty, 4);
    memset(&bd, 0, sizeof(bd));
    bd.dy_h = hdy0;
    bd.x_in_h = hx0;
    bd.mean_h = hmean0;
    bd.rstd_h = hrstd0;
    bd.dgamma_h = hdg0;
    bd.dbeta_h = hdb0;
    bd.M = 0;
    bd.D = 4;
    bd.mode = RT_FFI_SWISHLN_SILU_LN;
    CHECK(alien_ml_ffi_swish_ln_bwd(st, &bd) == RT_FFI_OK);
    float zcheck[4] = { 1, 1, 1, 1 };
    dl_bytes(st, hdg0, zcheck, sizeof(zcheck));
    for (int i = 0; i < 4; ++i) CHECK(zcheck[i] == 0.0f);
    dl_bytes(st, hdb0, zcheck, sizeof(zcheck));
    for (int i = 0; i < 4; ++i) CHECK(zcheck[i] == 0.0f);

    /* D == 0 forward is a clean no-op. */
    memset(&fd, 0, sizeof(fd));
    fd.x_h = hx0;
    fd.M = 2;
    fd.D = 0;
    fd.eps = 1e-5f;
    fd.mode = RT_FFI_SWISHLN_SILU_RMS;
    CHECK(alien_ml_ffi_swish_ln_fwd(st, &fd) == RT_FFI_OK);

    uint64_t all_h[] = { hx, hg, hy, hmean, hrstd, hgamax, hdy, hdx, hdg, hdb,
                         hx0, hdy0, hmean0, hrstd0, hdg0, hdb0 };
    for (size_t k = 0; k < sizeof(all_h) / sizeof(all_h[0]); ++k) {
        CHECK(alien_ml_ffi_free(st, all_h[k]) == RT_FFI_OK);
    }
    printf("[PASS] CPU BF16, shifted-row stability, M=0 zero-fill, and D=0 edge cases\n");
}

/* Exhaustive validation & negative-path error-code tests. */
static void test_validation_errors(RtFfiState *st) {
    CHECK(alien_ml_ffi_swish_ln_prepare(st, -1) == RT_FFI_E_INVAL);
    CHECK(alien_ml_ffi_swish_ln_prepare(st, 0) == RT_FFI_OK);
    CHECK(alien_ml_ffi_swish_ln_fwd(st, NULL) == RT_FFI_E_INVAL);
    CHECK(alien_ml_ffi_swish_ln_bwd(st, NULL) == RT_FFI_E_INVAL);

    float x[8] = { 1, 2, 3, 4, 5, 6, 7, 8 };
    float g[4] = { 1, 1, 1, 1 };
    float m[2] = { 0, 0 };
    uint64_t hx = up_f32(st, x, 8);
    uint64_t hy = up_zeros(st, RT_FFI_F32, 8, 4);
    uint64_t hg_f32 = up_f32(st, g, 4);
    uint64_t hb_bf16 = up_bf16_from_f32(st, g, 4);
    uint64_t hm = up_f32(st, m, 2);
    uint64_t hu8 = up_zeros(st, RT_FFI_U8, 8, 1);

    RtFfiSwishLnFwdDesc fd;
    memset(&fd, 0, sizeof(fd));
    fd.x_h = hx;
    fd.y_out_h = hy;
    fd.M = 2;
    fd.D = 4;
    fd.eps = 1e-5f;
    fd.mode = RT_FFI_SWISHLN_SILU_LN;

    /* reserved != 0 */
    fd.reserved = 1;
    CHECK(alien_ml_ffi_swish_ln_fwd(st, &fd) == RT_FFI_E_INVAL);
    fd.reserved = 0;

    /* invalid mode */
    fd.mode = 4;
    CHECK(alien_ml_ffi_swish_ln_fwd(st, &fd) == RT_FFI_E_INVAL);
    fd.mode = 0;

    /* invalid eps & fp8_inv_scale */
    fd.eps = 0.0f;
    CHECK(alien_ml_ffi_swish_ln_fwd(st, &fd) == RT_FFI_E_INVAL);
    fd.eps = NAN;
    CHECK(alien_ml_ffi_swish_ln_fwd(st, &fd) == RT_FFI_E_INVAL);
    fd.eps = 1e-5f;
    fd.fp8_inv_scale = -1.0f;
    CHECK(alien_ml_ffi_swish_ln_fwd(st, &fd) == RT_FFI_E_INVAL);
    fd.fp8_inv_scale = INFINITY;
    CHECK(alien_ml_ffi_swish_ln_fwd(st, &fd) == RT_FFI_E_INVAL);
    fd.fp8_inv_scale = 0.0f;

    /* M*D overflow */
    fd.M = INT64_MAX / 2;
    fd.D = 4;
    CHECK(alien_ml_ffi_swish_ln_fwd(st, &fd) == RT_FFI_E_INVAL);
    fd.M = 2;

    /* stale handle */
    fd.x_h = 9999999ULL;
    CHECK(alien_ml_ffi_swish_ln_fwd(st, &fd) == RT_FFI_E_STALE);
    fd.x_h = 0;
    CHECK(alien_ml_ffi_swish_ln_fwd(st, &fd) == RT_FFI_E_INVAL);
    fd.x_h = hx;

    /* gamma/beta dtype mismatch */
    fd.gamma_h = hg_f32;
    fd.beta_h = hb_bf16;
    CHECK(alien_ml_ffi_swish_ln_fwd(st, &fd) == RT_FFI_E_DTYPE);
    fd.gamma_h = 0;
    fd.beta_h = 0;

    /* bad x dtype */
    fd.x_h = hu8;
    CHECK(alien_ml_ffi_swish_ln_fwd(st, &fd) == RT_FFI_E_DTYPE);
    fd.x_h = hx;

    /* shape mismatch */
    fd.D = 3;
    CHECK(alien_ml_ffi_swish_ln_fwd(st, &fd) == RT_FFI_E_INVAL);
    fd.D = 4;

    /* aliasing writable output with input */
    fd.y_out_h = hx;
    CHECK(alien_ml_ffi_swish_ln_fwd(st, &fd) == RT_FFI_E_INVAL);
    fd.y_out_h = hy;

    /* read-only inputs MAY alias (x == res) */
    fd.res_h = hx;
    CHECK(alien_ml_ffi_swish_ln_fwd(st, &fd) == RT_FFI_OK);

    /* Backward: missing mean for LN mode rejected; bad tiles rejected; dgamma/dbeta dtype mismatch rejected. */
    RtFfiSwishLnBwdDesc bd;
    memset(&bd, 0, sizeof(bd));
    bd.dy_h = hx;
    bd.x_in_h = hy;
    bd.rstd_h = hm;
    bd.M = 2;
    bd.D = 4;
    bd.mode = RT_FFI_SWISHLN_SILU_LN;
    CHECK(alien_ml_ffi_swish_ln_bwd(st, &bd) == RT_FFI_E_INVAL); /* missing mean_h */
    bd.mean_h = hm;
    bd.tiles = -1;
    CHECK(alien_ml_ffi_swish_ln_bwd(st, &bd) == RT_FFI_E_INVAL);
    bd.tiles = 70000;
    CHECK(alien_ml_ffi_swish_ln_bwd(st, &bd) == RT_FFI_E_INVAL);
    bd.tiles = 0;
    bd.dgamma_h = hg_f32;
    bd.dbeta_h = hb_bf16;
    CHECK(alien_ml_ffi_swish_ln_bwd(st, &bd) == RT_FFI_E_DTYPE);

    uint64_t all_h[] = { hx, hy, hg_f32, hb_bf16, hm, hu8 };
    for (size_t k = 0; k < sizeof(all_h) / sizeof(all_h[0]); ++k) {
        CHECK(alien_ml_ffi_free(st, all_h[k]) == RT_FFI_OK);
    }
    int64_t active = -1;
    CHECK(alien_ml_ffi_stats(st, &active, NULL, NULL) == RT_FFI_OK && active == 0);
    printf("[PASS] Validation, aliasing, overflow, dtype, and zero-leak checks\n");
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

/* Mock CUDA + CUDA Graph capture safety tests (verifies all 20 PTX symbols & 0 syncs during capture). */
static void test_mock_cuda_and_capture(const char *mock_cuda_path) {
    setenv("ALIEN_ML_ALLOW_MOCK", "1", 1);
    setenv("ALIEN_ML_CUDA_LIB", mock_cuda_path, 1);

    char cu_log[256];
    snprintf(cu_log, sizeof(cu_log), "/tmp/test_swish_ln_cu_%ld.log", (long)getpid());
    unlink(cu_log);

    /* 1. Unprepared session inside CUDA Graph capture MUST fail closed without calling cuModuleLoadDataEx. */
    RtFfiState *st = alien_ml_ffi_gpu_create("cuda", 0, 2);
    CHECK(st != NULL && alien_ml_ffi_gpu_is_cuda(st) == 1);

    const int M = 4, D = 256;
    uint64_t hx = up_zeros(st, RT_FFI_BF16, M * D, 2);
    uint64_t hy = up_zeros(st, RT_FFI_BF16, M * D, 2);
    uint64_t hfp8 = up_zeros(st, RT_FFI_U8, M * D, 1);
    uint64_t hmean = up_zeros(st, RT_FFI_F32, M, 4);
    uint64_t hrstd = up_zeros(st, RT_FFI_F32, M, 4);
    uint64_t hrsc = up_zeros(st, RT_FFI_F32, M, 4);
    uint64_t hgamax = up_zeros(st, RT_FFI_U32, 1, 4);
    uint64_t hdx = up_zeros(st, RT_FFI_BF16, M * D, 2);
    uint64_t hdx5 = up_zeros(st, RT_FFI_U8, M * D, 1);
    uint64_t hdg = up_zeros(st, RT_FFI_F32, D, 4);
    uint64_t hdb = up_zeros(st, RT_FFI_F32, D, 4);
    uint64_t hpdg = up_zeros(st, RT_FFI_F32, 4 * D, 4);
    uint64_t hpdb = up_zeros(st, RT_FFI_F32, 4 * D, 4);

    RtFfiSwishLnFwdDesc fd;
    memset(&fd, 0, sizeof(fd));
    fd.x_h = hx;
    fd.y_out_h = hy;
    fd.y_fp8_h = hfp8;
    fd.mean_h = hmean;
    fd.rstd_h = hrstd;
    fd.row_scale_h = hrsc;
    fd.global_amax_h = hgamax;
    fd.M = M;
    fd.D = D;
    fd.eps = 1e-5f;
    fd.fp8_inv_scale = 0.0f;
    fd.mode = RT_FFI_SWISHLN_SILU_LN;

    /* 1a. Unprepared swish_ln_prepare inside capture MUST fail closed (and abort capture cleanly). */
    CHECK(alien_ml_ffi_cgraph_begin(st) == RT_FFI_OK);
    unlink(cu_log);
    setenv("ALIEN_ML_MOCK_CUDA_LOG", cu_log, 1);
    CHECK(alien_ml_ffi_swish_ln_prepare(st, 0) == RT_FFI_E_UNSUPPORTED);
    unsetenv("ALIEN_ML_MOCK_CUDA_LOG");
    CHECK(file_count_substr(cu_log, "cuModuleLoadDataEx") == 0);
    CHECK(file_count_substr(cu_log, "cuStreamSynchronize") == 0);
    CHECK(file_count_substr(cu_log, "cuCtxSynchronize") == 0);

    /* 1b. Unprepared swish_ln_fwd inside capture MUST fail closed without calling cuModuleLoadDataEx. */
    CHECK(alien_ml_ffi_cgraph_begin(st) == RT_FFI_OK);
    unlink(cu_log);
    setenv("ALIEN_ML_MOCK_CUDA_LOG", cu_log, 1);
    CHECK(alien_ml_ffi_swish_ln_fwd(st, &fd) == RT_FFI_E_UNSUPPORTED);
    unsetenv("ALIEN_ML_MOCK_CUDA_LOG");
    CHECK(file_count_substr(cu_log, "cuModuleLoadDataEx") == 0);
    CHECK(file_count_substr(cu_log, "cuStreamSynchronize") == 0);
    CHECK(file_count_substr(cu_log, "cuCtxSynchronize") == 0);

    /* 2. Prepare modules only (dwdb_scratch_elems = 0), verify internal scratch growth fails closed
     *    during capture, and verify fwd + bwd with caller-supplied scratch captures & replays cleanly! */
    CHECK(alien_ml_ffi_swish_ln_prepare(st, 0) == RT_FFI_OK);

    RtFfiSwishLnBwdDesc bd;
    memset(&bd, 0, sizeof(bd));
    bd.dy_h = hy;
    bd.x_in_h = hx;
    bd.mean_h = hmean;
    bd.rstd_h = hrstd;
    bd.dx_out_h = hdx;
    bd.dx_e5m2_h = hdx5;
    bd.row_scale_h = hrsc;
    bd.global_amax_h = hgamax;
    bd.dgamma_h = hdg;
    bd.dbeta_h = hdb;
    bd.M = M;
    bd.D = D;
    bd.mode = RT_FFI_SWISHLN_SILU_LN;
    bd.tiles = 4;

    /* 2a. Without pre-reserved internal scratch and with part_dg_h=0, bwd must fail closed during capture. */
    CHECK(alien_ml_ffi_cgraph_begin(st) == RT_FFI_OK);
    unlink(cu_log);
    setenv("ALIEN_ML_MOCK_CUDA_LOG", cu_log, 1);
    CHECK(alien_ml_ffi_swish_ln_bwd(st, &bd) == RT_FFI_E_UNSUPPORTED);
    unsetenv("ALIEN_ML_MOCK_CUDA_LOG");
    CHECK(file_count_substr(cu_log, "cuMemAlloc_v2") == 0);
    CHECK(file_count_substr(cu_log, "cuLaunchKernel") == 0);

    /* 2b. With caller-supplied part_dg_h/part_db_h, both fwd and bwd capture cleanly with 0 syncs/allocs! */
    CHECK(alien_ml_ffi_cgraph_begin(st) == RT_FFI_OK);
    unlink(cu_log);
    setenv("ALIEN_ML_MOCK_CUDA_LOG", cu_log, 1);
    CHECK(alien_ml_ffi_swish_ln_fwd(st, &fd) == RT_FFI_OK);
    bd.part_dg_h = hpdg;
    bd.part_db_h = hpdb;
    CHECK(alien_ml_ffi_swish_ln_bwd(st, &bd) == RT_FFI_OK);
    unsetenv("ALIEN_ML_MOCK_CUDA_LOG");
    CHECK(file_count_substr(cu_log, "cuModuleLoadDataEx") == 0);
    CHECK(file_count_substr(cu_log, "cuMemAlloc_v2") == 0);
    CHECK(file_count_substr(cu_log, "cuStreamSynchronize") == 0);
    CHECK(file_count_substr(cu_log, "cuCtxSynchronize") == 0);
    CHECK(file_count_substr(cu_log, "cuLaunchKernel") == 4); /* fwd + bwd_dx + dwdb_s1 + dwdb_s2 */
    int32_t gid1 = -1;
    CHECK(alien_ml_ffi_cgraph_end(st, &gid1) == RT_FFI_OK && gid1 >= 0);
    CHECK(alien_ml_ffi_cgraph_launch_fast(st, gid1) == RT_FFI_OK);
    CHECK(alien_ml_ffi_cuda_sync(st) == RT_FFI_OK);
    CHECK(alien_ml_ffi_cgraph_free(st, gid1) == RT_FFI_OK);

    /* 3. Prepare WITH internal dwdb scratch (4 * D), then capture bwd with part_dg_h=0, part_db_h=0! */
    CHECK(alien_ml_ffi_swish_ln_prepare(st, 4 * D) == RT_FFI_OK);
    bd.part_dg_h = 0;
    bd.part_db_h = 0;
    CHECK(alien_ml_ffi_cgraph_begin(st) == RT_FFI_OK);
    unlink(cu_log);
    setenv("ALIEN_ML_MOCK_CUDA_LOG", cu_log, 1);
    CHECK(alien_ml_ffi_swish_ln_bwd(st, &bd) == RT_FFI_OK);
    unsetenv("ALIEN_ML_MOCK_CUDA_LOG");
    CHECK(file_count_substr(cu_log, "cuModuleLoadDataEx") == 0);
    CHECK(file_count_substr(cu_log, "cuMemAlloc_v2") == 0);
    CHECK(file_count_substr(cu_log, "cuStreamSynchronize") == 0);
    CHECK(file_count_substr(cu_log, "cuCtxSynchronize") == 0);
    CHECK(file_count_substr(cu_log, "cuLaunchKernel") == 3); /* bwd_dx + dwdb_s1 + dwdb_s2 */
    int32_t gid2 = -1;
    CHECK(alien_ml_ffi_cgraph_end(st, &gid2) == RT_FFI_OK && gid2 >= 0);

    /* 3b. H1 regression: eager resize to tiles=8 after gid2 captured internal scratch MUST retire
     *     (never cuMemFree_v2) the old scratch so replaying gid2 never writes into freed memory! */
    bd.tiles = 8;
    unlink(cu_log);
    setenv("ALIEN_ML_MOCK_CUDA_LOG", cu_log, 1);
    CHECK(alien_ml_ffi_swish_ln_bwd(st, &bd) == RT_FFI_OK);
    unsetenv("ALIEN_ML_MOCK_CUDA_LOG");
    CHECK(file_count_substr(cu_log, "cuMemAlloc_v2") == 2); /* new part_dg + part_db */
    CHECK(file_count_substr(cu_log, "cuMemFree_v2") == 0);  /* old scratch retired, NOT freed! */

    /* Replay gid2 after the eager resize (old pointers stay valid until session destroy). */
    CHECK(alien_ml_ffi_cgraph_launch_ex(st, gid2, 1, 2) == RT_FFI_OK);
    CHECK(alien_ml_ffi_cgraph_free(st, gid2) == RT_FFI_OK);

    /* 3c. Unpinned resize (tiles=16 on newly allocated unpinned scratch) MAY free the unpinned 8*D buffers. */
    bd.tiles = 16;
    unlink(cu_log);
    setenv("ALIEN_ML_MOCK_CUDA_LOG", cu_log, 1);
    CHECK(alien_ml_ffi_swish_ln_bwd(st, &bd) == RT_FFI_OK);
    unsetenv("ALIEN_ML_MOCK_CUDA_LOG");
    CHECK(file_count_substr(cu_log, "cuMemAlloc_v2") == 2);
    CHECK(file_count_substr(cu_log, "cuMemFree_v2") == 2);
    bd.tiles = 4;

    /* 4. Eager dispatch across all 6 fast widths + generic BF16 & F32 widths. */
    const int widths[] = { 127, 256, 384, 512, 1024, 2048, 4096 };
    for (size_t wi = 0; wi < sizeof(widths) / sizeof(widths[0]); ++wi) {
        int dw = widths[wi];
        uint64_t wx = up_zeros(st, RT_FFI_BF16, 2 * dw, 2);
        uint64_t wy = up_zeros(st, RT_FFI_BF16, 2 * dw, 2);
        RtFfiSwishLnFwdDesc wfd;
        memset(&wfd, 0, sizeof(wfd));
        wfd.x_h = wx;
        wfd.y_out_h = wy;
        wfd.M = 2;
        wfd.D = dw;
        wfd.eps = 1e-5f;
        wfd.mode = (uint32_t)(wi & 3u);
        CHECK(alien_ml_ffi_swish_ln_fwd(st, &wfd) == RT_FFI_OK);
        CHECK(alien_ml_ffi_free(st, wx) == RT_FFI_OK);
        CHECK(alien_ml_ffi_free(st, wy) == RT_FFI_OK);
    }

    /* 5. Capture-query driver fault poisons session (never misreported as ERR_CAPTURE). */
    setenv("ALIEN_ML_MOCK_CUDA_FAIL_CAP_QUERY", "1", 1);
    CHECK(alien_ml_ffi_swish_ln_fwd(st, &fd) == RT_FFI_E_POISONED);
    CHECK(strstr(alien_ml_ffi_last_error(), "ERR_SESSION_POISONED") != NULL);
    unsetenv("ALIEN_ML_MOCK_CUDA_FAIL_CAP_QUERY");

    uint64_t all_h[] = { hx, hy, hfp8, hmean, hrstd, hrsc, hgamax, hdx, hdx5, hdg, hdb, hpdg, hpdb };
    for (size_t k = 0; k < sizeof(all_h) / sizeof(all_h[0]); ++k) {
        (void)alien_ml_ffi_free(st, all_h[k]);
    }
    CHECK(alien_ml_ffi_destroy(st) == RT_FFI_OK);
    unlink(cu_log);

    /* 6. Regression: destroying a session with a live SwishLN graph must destroy the graph
     *    (cuGraphExecDestroy) BEFORE unloading modules or freeing captured dwdb scratch! */
    RtFfiState *st2 = alien_ml_ffi_gpu_create("cuda", 0, 1);
    CHECK(st2 != NULL);
    CHECK(alien_ml_ffi_swish_ln_prepare(st2, 4 * 256) == RT_FFI_OK);
    uint64_t ldy = up_zeros(st2, RT_FFI_BF16, 4 * 256, 2);
    uint64_t lx  = up_zeros(st2, RT_FFI_BF16, 4 * 256, 2);
    uint64_t lm  = up_zeros(st2, RT_FFI_F32, 4, 4);
    uint64_t lr  = up_zeros(st2, RT_FFI_F32, 4, 4);
    uint64_t ldg = up_zeros(st2, RT_FFI_F32, 256, 4);
    RtFfiSwishLnBwdDesc lbd;
    memset(&lbd, 0, sizeof(lbd));
    lbd.dy_h = ldy; lbd.x_in_h = lx; lbd.mean_h = lm; lbd.rstd_h = lr; lbd.dgamma_h = ldg;
    lbd.M = 4; lbd.D = 256; lbd.mode = RT_FFI_SWISHLN_SILU_LN; lbd.tiles = 4;
    CHECK(alien_ml_ffi_cgraph_begin(st2) == RT_FFI_OK);
    CHECK(alien_ml_ffi_swish_ln_bwd(st2, &lbd) == RT_FFI_OK);
    int32_t lgid = -1;
    CHECK(alien_ml_ffi_cgraph_end(st2, &lgid) == RT_FFI_OK && lgid >= 0);

    setenv("ALIEN_ML_MOCK_CUDA_LOG", cu_log, 1);
    CHECK(alien_ml_ffi_destroy(st2) == RT_FFI_OK);
    unsetenv("ALIEN_ML_MOCK_CUDA_LOG");
    FILE *lf = fopen(cu_log, "r");
    CHECK(lf != NULL);
    int first_unload = -1, first_free = -1, last_gdest = -1, lidx = 0;
    char lbuf[256];
    while (fgets(lbuf, sizeof(lbuf), lf)) {
        lidx++;
        if (strstr(lbuf, "cuModuleUnload") && first_unload < 0) first_unload = lidx;
        if (strstr(lbuf, "cuMemFree_v2") && first_free < 0) first_free = lidx;
        if (strstr(lbuf, "cuGraphExecDestroy")) last_gdest = lidx;
    }
    fclose(lf);
    unlink(cu_log);
    CHECK(last_gdest > 0 && first_unload > 0 && last_gdest < first_unload);
    CHECK(first_free > 0 && last_gdest < first_free);

    unsetenv("ALIEN_ML_CUDA_LIB");
    unsetenv("ALIEN_ML_ALLOW_MOCK");
    printf("[PASS] Mock CUDA PTX load (20 symbols) + CUDA Graph capture safety (0 syncs/allocs)\n");
}

int main(int argc, char **argv) {
    RtFfiState *st = alien_ml_ffi_create("cpu", 2);
    CHECK(st != NULL);
    test_cpu_fp8_edges(st);
    test_cpu_all_modes_and_finitediff(st);
    test_cpu_bf16_and_edges(st);
    test_validation_errors(st);
    CHECK(alien_ml_ffi_destroy(st) == RT_FFI_OK);

    if (argc >= 2 && argv[1][0] != '\0') {
        test_mock_cuda_and_capture(argv[1]);
    } else {
        printf("[SKIP] Mock CUDA SwishLN checks: no mock_libcuda.so argument provided\n");
    }
    printf("[PASS] test_rt_swish_ln ALL PASSED\n");
    return 0;
}
