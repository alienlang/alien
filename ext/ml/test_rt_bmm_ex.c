/* Focused C test suite for generic BMM_EX RPC and compiled plan op (POP_BMM_EX).
 *
 * Build against libalien_ml_rt.so:
 *   cc -std=c11 -O2 -ffp-contract=off -fno-fast-math -Wall -Wextra -Werror \
 *      -Iext/ml ext/ml/test_rt_bmm_ex.c -Lext/ml/build -lalien_ml_rt \
 *      -Wl,-rpath,'$ORIGIN' -pthread -ldl -lm -o /tmp/test_rt_bmm_ex
 *
 * Run:
 *   /tmp/test_rt_bmm_ex                                             (CPU suite)
 *   /tmp/test_rt_bmm_ex mock_cuda.so mock_cublas.so cublas.log      (CPU + mock CUDA/cuBLAS suite)
 */
#define _POSIX_C_SOURCE 200809L
#include <dlfcn.h>
#include <inttypes.h>
#include <math.h>
#include <stdbool.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#include "rt_device_abi.h"
#include "rt_ffi_api.h"

#define CHECK(cond)                                                                      \
    do {                                                                                 \
        if (!(cond)) {                                                                   \
            fprintf(stderr, "FAIL %s:%d: %s (last_error=%s)\n", __FILE__, __LINE__,      \
                    #cond, alien_ml_ffi_last_error());                                   \
            exit(1);                                                                     \
        }                                                                                \
    } while (0)

/* Independent IEEE-754 binary16 / bfloat16 conversion helpers for reference verification. */
static float ref_f16_to_f32(uint16_t h) {
    uint32_t sign = ((uint32_t)h & 0x8000u) << 16;
    uint32_t exp = ((uint32_t)h >> 10) & 0x1fu;
    uint32_t mant = (uint32_t)h & 0x03ffu;
    uint32_t u;
    if (exp == 0x1fu) {
        u = (mant == 0u) ? (sign | 0x7f800000u) : (sign | 0x7fc00000u | (mant << 13));
    } else if (exp == 0u) {
        if (mant == 0u) {
            u = sign;
        } else {
            uint32_t f32_exp = 113u;
            while ((mant & 0x0400u) == 0u) {
                mant <<= 1;
                f32_exp--;
            }
            mant &= 0x03ffu;
            u = sign | (f32_exp << 23) | (mant << 13);
        }
    } else {
        u = sign | ((exp + 112u) << 23) | (mant << 13);
    }
    float out;
    memcpy(&out, &u, sizeof(out));
    return out;
}

static uint16_t ref_f32_to_f16(float f) {
    uint32_t u;
    memcpy(&u, &f, sizeof(u));
    uint16_t sign16 = (uint16_t)((u >> 16) & 0x8000u);
    uint32_t exp32 = (u >> 23) & 0xffu;
    uint32_t mant23 = u & 0x7fffffu;
    if (exp32 == 0xffu) {
        if (mant23 == 0u) return (uint16_t)(sign16 | 0x7c00u);
        return (uint16_t)(sign16 | 0x7e00u | (uint16_t)(mant23 >> 13));
    }
    if (exp32 == 0u) return sign16;
    int32_t e = (int32_t)exp32 - 127;
    if (e > 15) return (uint16_t)(sign16 | 0x7c00u);
    if (e < -25) return sign16;
    uint32_t sig24 = 0x00800000u | mant23;
    if (e >= -14) {
        uint32_t q = sig24 >> 13;
        uint32_t rem = sig24 & 0x1fffu;
        if (rem > 0x1000u || (rem == 0x1000u && (q & 1u) != 0u)) q++;
        if (q == 2048u) {
            e++;
            if (e > 15) return (uint16_t)(sign16 | 0x7c00u);
            return (uint16_t)(sign16 | ((uint16_t)(e + 15) << 10));
        }
        return (uint16_t)(sign16 | ((uint16_t)(e + 15) << 10) | (uint16_t)(q & 0x03ffu));
    }
    uint32_t shift = (uint32_t)(-1 - e);
    uint32_t q = sig24 >> shift;
    uint32_t half = 1u << (shift - 1u);
    uint32_t rem = sig24 & ((1u << shift) - 1u);
    if (rem > half || (rem == half && (q & 1u) != 0u)) q++;
    return (uint16_t)(sign16 | (uint16_t)q);
}

static float ref_bf16_to_f32(uint16_t b) {
    uint32_t u = (uint32_t)b << 16;
    float out;
    memcpy(&out, &u, sizeof(out));
    return out;
}

static uint16_t ref_f32_to_bf16(float f) {
    uint32_t u;
    memcpy(&u, &f, sizeof(u));
    if ((u & 0x7fffffffu) > 0x7f800000u) return (uint16_t)((u >> 16) | 0x0040u);
    uint32_t lsb = (u >> 16) & 1u;
    return (uint16_t)((u + 0x7fffu + lsb) >> 16);
}

static const char *dt_name(int32_t dt) {
    if (dt == RT_FFI_F32) return "f32";
    if (dt == RT_FFI_BF16) return "bf16";
    if (dt == RT_FFI_F16) return "f16";
    return "unknown";
}

static size_t dt_size(int32_t dt) {
    return (dt == RT_FFI_F32) ? 4u : 2u;
}

static float ref_load16(const uint16_t *p, int32_t dt, int64_t idx) {
    return (dt == RT_FFI_BF16) ? ref_bf16_to_f32(p[idx]) : ref_f16_to_f32(p[idx]);
}

static uint16_t ref_encode16(float x, int32_t dt) {
    return (dt == RT_FFI_BF16) ? ref_f32_to_bf16(x) : ref_f32_to_f16(x);
}

static void ref_bmm_ex(const uint16_t *A, int32_t a_dt,
                       const uint16_t *B, int32_t b_dt,
                       void *C, int32_t out_dt,
                       int64_t batch, int64_t M, int64_t N, int64_t K,
                       int ta, int tb, float alpha) {
    int64_t mk = M * K, kn = K * N, mn = M * N;
    int64_t total = batch * mn;
    if (total == 0) return;
    if (K == 0 || alpha == 0.0f) {
        memset(C, 0, (size_t)total * dt_size(out_dt));
        return;
    }
    for (int64_t bi = 0; bi < batch; ++bi) {
        const uint16_t *ap = A + bi * mk;
        const uint16_t *bp = B + bi * kn;
        for (int64_t i = 0; i < M; ++i) {
            for (int64_t j = 0; j < N; ++j) {
                float acc = 0.0f;
                for (int64_t p = 0; p < K; ++p) {
                    float av = ref_load16(ap, a_dt, ta ? (p * M + i) : (i * K + p));
                    float bv = ref_load16(bp, b_dt, tb ? (j * K + p) : (p * N + j));
                    acc += av * bv;
                }
                float val = alpha * acc;
                int64_t idx = bi * mn + i * N + j;
                if (out_dt == RT_FFI_F32) ((float *)C)[idx] = val;
                else if (out_dt == RT_FFI_BF16) ((uint16_t *)C)[idx] = ref_f32_to_bf16(val);
                else ((uint16_t *)C)[idx] = ref_f32_to_f16(val);
            }
        }
    }
}

static void fill_pattern16(uint16_t *dst, int64_t n, int32_t dt, int seed) {
    for (int64_t i = 0; i < n; ++i) {
        int v = (int)(((i * 17 + seed * 31) % 19) - 9);
        float f = (float)v * 0.125f + (float)((i + seed) % 5) * 0.0625f;
        dst[i] = ref_encode16(f, dt);
    }
}

static void rpc_raw(RtFfiState *st, const char *cmd, char *out, size_t cap) {
    uint64_t n = 0;
    CHECK(alien_ml_ffi_rpc(st, cmd, strlen(cmd), out, cap - 1, &n) == RT_FFI_OK);
    out[n < cap ? n : cap - 1] = '\0';
}

static uint64_t rpc_ok_u64(RtFfiState *st, const char *cmd) {
    char out[512];
    rpc_raw(st, cmd, out, sizeof(out));
    if (strncmp(out, "OK ", 3) != 0) {
        fprintf(stderr, "RPC failed: %s -> %s\n", cmd, out);
        exit(1);
    }
    const char *p = strchr(out + 3, ' ');
    CHECK(p != NULL);
    return strtoull(p + 1, NULL, 10);
}

static void rpc_expect_err(RtFfiState *st, const char *cmd, const char *substr) {
    char out[512];
    rpc_raw(st, cmd, out, sizeof(out));
    if (strncmp(out, "ERR ", 4) != 0 || (substr && strstr(out, substr) == NULL)) {
        fprintf(stderr, "Expected ERR(%s) for '%s', got: %s\n", substr ? substr : "", cmd, out);
        exit(1);
    }
}

static void check_zero_handles(RtFfiState *st) {
    int64_t active = -1;
    CHECK(alien_ml_ffi_stats(st, &active, NULL, NULL) == RT_FFI_OK);
    CHECK(active == 0);
}

/* Verifies one BMM_EX call (RPC) against independent reference, optionally with oversized inputs. */
static void verify_one_bmm_ex(RtFfiState *st, int32_t a_dt, int32_t b_dt, int32_t out_dt,
                              int64_t B, int64_t M, int64_t N, int64_t K,
                              int ta, int tb, float alpha, int seed, int64_t extra_tail,
                              bool use_hex_alpha) {
    int64_t bmk = B * M * K, bkn = B * K * N, bmn = B * M * N;
    int64_t na = bmk + extra_tail, nb = bkn + extra_tail;
    uint16_t *A = (uint16_t *)calloc((size_t)(na > 0 ? na : 1), sizeof(uint16_t));
    uint16_t *Bm = (uint16_t *)calloc((size_t)(nb > 0 ? nb : 1), sizeof(uint16_t));
    CHECK(A && Bm);
    fill_pattern16(A, bmk, a_dt, seed);
    fill_pattern16(Bm, bkn, b_dt, seed + 13);
    /* Fill trailing padding with NaN sentinels so any over-read or over-cast is caught. */
    uint16_t a_nan = (a_dt == RT_FFI_BF16) ? 0x7fc1u : 0x7e01u;
    uint16_t b_nan = (b_dt == RT_FFI_BF16) ? 0x7fc1u : 0x7e01u;
    for (int64_t i = bmk; i < na; ++i) A[i] = a_nan;
    for (int64_t i = bkn; i < nb; ++i) Bm[i] = b_nan;
    if (alpha == 0.0f && bmk > 0 && bkn > 0) {
        /* BLAS rule: alpha == 0 yields exact zero even when A/B contain NaNs. */
        A[0] = a_nan;
        Bm[0] = b_nan;
    }

    uint64_t ha = 0, hb = 0;
    CHECK(alien_ml_ffi_upload(st, a_dt, A, na, &ha) == RT_FFI_OK);
    CHECK(alien_ml_ffi_upload(st, b_dt, Bm, nb, &hb) == RT_FFI_OK);

    char alpha_tok[32];
    if (use_hex_alpha) {
        uint32_t bits = 0;
        memcpy(&bits, &alpha, sizeof(bits));
        snprintf(alpha_tok, sizeof(alpha_tok), "0x%08x", bits);
    } else {
        snprintf(alpha_tok, sizeof(alpha_tok), "%.9g", (double)alpha);
    }
    char cmd[256];
    snprintf(cmd, sizeof(cmd),
             "V1 1 BMM_EX %" PRIu64 " %" PRIu64 " %" PRId64 " %" PRId64 " %" PRId64 " %" PRId64 " %d %d %s %s",
             ha, hb, B, M, N, K, ta, tb, dt_name(out_dt), alpha_tok);
    uint64_t hc = rpc_ok_u64(st, cmd);

    RtFfiTensorView view;
    CHECK(alien_ml_ffi_tensor_view(st, hc, &view) == RT_FFI_OK);
    CHECK(view.dtype == out_dt && view.numel == bmn);

    size_t out_bytes = (size_t)bmn * dt_size(out_dt);
    uint8_t *got = (uint8_t *)calloc(out_bytes > 0 ? out_bytes : 1u, 1u);
    uint8_t *ref = (uint8_t *)calloc(out_bytes > 0 ? out_bytes : 1u, 1u);
    CHECK(got && ref);
    uint64_t dl_bytes = 0;
    CHECK(alien_ml_ffi_download(st, hc, got, out_bytes > 0 ? out_bytes : 1u, &dl_bytes) == RT_FFI_OK);
    CHECK(dl_bytes == out_bytes);
    ref_bmm_ex(A, a_dt, Bm, b_dt, ref, out_dt, B, M, N, K, ta, tb, alpha);
    if (out_bytes > 0 && memcmp(got, ref, out_bytes) != 0) {
        fprintf(stderr,
                "Mismatch a=%s b=%s out=%s B=%" PRId64 " M=%" PRId64 " N=%" PRId64 " K=%" PRId64
                " ta=%d tb=%d alpha=%g\n",
                dt_name(a_dt), dt_name(b_dt), dt_name(out_dt), B, M, N, K, ta, tb, (double)alpha);
        exit(1);
    }

    CHECK(alien_ml_ffi_free(st, hc) == RT_FFI_OK);
    CHECK(alien_ml_ffi_free(st, hb) == RT_FFI_OK);
    CHECK(alien_ml_ffi_free(st, ha) == RT_FFI_OK);
    free(got);
    free(ref);
    free(A);
    free(Bm);
}

static void test_validation_and_empty(RtFfiState *st) {
    /* Empty geometry: B=0, M=0, N=0, K=0 across all output dtypes. */
    const int32_t outs[3] = {RT_FFI_F32, RT_FFI_BF16, RT_FFI_F16};
    for (int oi = 0; oi < 3; ++oi) {
        verify_one_bmm_ex(st, RT_FFI_BF16, RT_FFI_F16, outs[oi], 0, 3, 4, 5, 0, 0, 1.0f, 1, 0, false);
        verify_one_bmm_ex(st, RT_FFI_F16, RT_FFI_BF16, outs[oi], 2, 0, 4, 5, 1, 0, 0.5f, 2, 0, false);
        verify_one_bmm_ex(st, RT_FFI_BF16, RT_FFI_BF16, outs[oi], 2, 3, 0, 5, 0, 1, -1.0f, 3, 0, false);
        verify_one_bmm_ex(st, RT_FFI_F16, RT_FFI_F16, outs[oi], 2, 3, 4, 0, 1, 1, 2.0f, 4, 0, false);
    }

    uint16_t small_bf[8] = {0}, small_f16[8] = {0};
    float f32_buf[8] = {0};
    int32_t i32_buf[8] = {0};
    uint64_t hbf = 0, hf16 = 0, hf32 = 0, hi32 = 0;
    CHECK(alien_ml_ffi_upload(st, RT_FFI_BF16, small_bf, 8, &hbf) == RT_FFI_OK);
    CHECK(alien_ml_ffi_upload(st, RT_FFI_F16, small_f16, 8, &hf16) == RT_FFI_OK);
    CHECK(alien_ml_ffi_upload(st, RT_FFI_F32, f32_buf, 8, &hf32) == RT_FFI_OK);
    CHECK(alien_ml_ffi_upload(st, RT_FFI_I32, i32_buf, 8, &hi32) == RT_FFI_OK);

    char cmd[256];
    /* Omitted flags mean no transpose; omitted alpha means 1. */
    const uint16_t two_bf16 = 0x4000, three_f16 = 0x4200;
    uint64_t hx = 0, hy = 0;
    CHECK(alien_ml_ffi_upload(st, RT_FFI_BF16, &two_bf16, 1, &hx) == RT_FFI_OK);
    CHECK(alien_ml_ffi_upload(st, RT_FFI_F16, &three_f16, 1, &hy) == RT_FFI_OK);
    const char *forms[] = {"f32", "f32 0.5", "0 0 f32"};
    const float values[] = {6.0f, 3.0f, 6.0f};
    for (size_t i = 0; i < sizeof(forms) / sizeof(forms[0]); ++i) {
        snprintf(cmd, sizeof(cmd), "V1 1 BMM_EX %" PRIu64 " %" PRIu64 " 1 1 1 1 %s", hx, hy, forms[i]);
        uint64_t h = rpc_ok_u64(st, cmd), bytes = 0;
        float value = 0;
        CHECK(alien_ml_ffi_download(st, h, &value, sizeof(value), &bytes) == RT_FFI_OK);
        CHECK(bytes == sizeof(value) && value == values[i]);
        CHECK(alien_ml_ffi_free(st, h) == RT_FFI_OK);
    }
    uint64_t pid = rpc_ok_u64(st, "V1 2 PLAN_CREATE_INLINE INPUTS 2;OUTPUTS 1 0;NOPS 1;BMM_EX p:0 p:1 1 1 1 1 f32");
    uint64_t in[] = {hx, hy}, out = 0, bytes = 0;
    int32_t n_out = 0;
    float value = 0;
    CHECK(alien_ml_ffi_plan_run(st, (int64_t)pid, in, 2, NULL, 0, &out, 1, &n_out) == RT_FFI_OK && n_out == 1);
    CHECK(alien_ml_ffi_download(st, out, &value, sizeof(value), &bytes) == RT_FFI_OK);
    CHECK(bytes == sizeof(value) && value == 6.0f);
    CHECK(alien_ml_ffi_free(st, out) == RT_FFI_OK);
    snprintf(cmd, sizeof(cmd), "V1 2 PLAN_FREE %" PRIu64, pid);
    char reply[256];
    rpc_raw(st, cmd, reply, sizeof(reply));
    CHECK(strncmp(reply, "OK ", 3) == 0);
    CHECK(alien_ml_ffi_free(st, hx) == RT_FFI_OK && alien_ml_ffi_free(st, hy) == RT_FFI_OK);
    /* Missing dtype and extra arguments are still invalid. */
    snprintf(cmd, sizeof(cmd), "V1 1 BMM_EX %" PRIu64 " %" PRIu64 " 1 2 2 2", hbf, hf16);
    rpc_expect_err(st, cmd, "ERR_PARSE");
    snprintf(cmd, sizeof(cmd), "V1 1 BMM_EX %" PRIu64 " %" PRIu64 " 1 2 2 2 0 0 f32 1.0 extra", hbf, hf16);
    rpc_expect_err(st, cmd, "ERR_PARSE");
    /* Unsupported input dtypes */
    snprintf(cmd, sizeof(cmd), "V1 1 BMM_EX %" PRIu64 " %" PRIu64 " 1 2 2 2 0 0 f32 1.0", hf32, hf16);
    rpc_expect_err(st, cmd, "BAD_DTYPE");
    snprintf(cmd, sizeof(cmd), "V1 1 BMM_EX %" PRIu64 " %" PRIu64 " 1 2 2 2 0 0 f32 1.0", hbf, hi32);
    rpc_expect_err(st, cmd, "BAD_DTYPE");
    /* Unsupported output dtypes */
    snprintf(cmd, sizeof(cmd), "V1 1 BMM_EX %" PRIu64 " %" PRIu64 " 1 2 2 2 0 0 f64 1.0", hbf, hf16);
    rpc_expect_err(st, cmd, "BAD_DTYPE");
    snprintf(cmd, sizeof(cmd), "V1 1 BMM_EX %" PRIu64 " %" PRIu64 " 1 2 2 2 0 0 i32 1.0", hbf, hf16);
    rpc_expect_err(st, cmd, "BAD_DTYPE");
    snprintf(cmd, sizeof(cmd), "V1 1 BMM_EX %" PRIu64 " %" PRIu64 " 1 2 2 2 0 0 bogus 1.0", hbf, hf16);
    rpc_expect_err(st, cmd, "ERR_PARSE");
    /* Bad transpose flags */
    snprintf(cmd, sizeof(cmd), "V1 1 BMM_EX %" PRIu64 " %" PRIu64 " 1 2 2 2 2 0 f32 1.0", hbf, hf16);
    rpc_expect_err(st, cmd, "ERR_INVALID_ARG");
    snprintf(cmd, sizeof(cmd), "V1 1 BMM_EX %" PRIu64 " %" PRIu64 " 1 2 2 2 0 -1 f32 1.0", hbf, hf16);
    rpc_expect_err(st, cmd, "ERR_INVALID_ARG");
    /* Non-finite alpha (text and hex) */
    snprintf(cmd, sizeof(cmd), "V1 1 BMM_EX %" PRIu64 " %" PRIu64 " 1 2 2 2 0 0 f32 0x7fc00000", hbf, hf16);
    rpc_expect_err(st, cmd, "ERR_INVALID_ARG");
    snprintf(cmd, sizeof(cmd), "V1 1 BMM_EX %" PRIu64 " %" PRIu64 " 1 2 2 2 0 0 f32 0x7f800000", hbf, hf16);
    rpc_expect_err(st, cmd, "ERR_INVALID_ARG");
    snprintf(cmd, sizeof(cmd), "V1 1 BMM_EX %" PRIu64 " %" PRIu64 " 1 2 2 2 0 0 f32 nan", hbf, hf16);
    rpc_expect_err(st, cmd, "ERR_INVALID_ARG");
    snprintf(cmd, sizeof(cmd), "V1 1 BMM_EX %" PRIu64 " %" PRIu64 " 1 2 2 2 0 0 f32 inf", hbf, hf16);
    rpc_expect_err(st, cmd, "ERR_INVALID_ARG");
    /* Negative dims, > INT_MAX dims, overflow, undersized buffers, stale handle */
    snprintf(cmd, sizeof(cmd), "V1 1 BMM_EX %" PRIu64 " %" PRIu64 " -1 2 2 2 0 0 f32 1.0", hbf, hf16);
    rpc_expect_err(st, cmd, "SHAPE_MISMATCH");
    snprintf(cmd, sizeof(cmd), "V1 1 BMM_EX %" PRIu64 " %" PRIu64 " 1 2147483648 1 1 0 0 f32 1.0", hbf, hf16);
    rpc_expect_err(st, cmd, "SHAPE_MISMATCH");
    snprintf(cmd, sizeof(cmd), "V1 1 BMM_EX %" PRIu64 " %" PRIu64 " 1000000 1000000 1000000 1 0 0 f32 1.0", hbf, hf16);
    rpc_expect_err(st, cmd, "SHAPE_MISMATCH");
    snprintf(cmd, sizeof(cmd), "V1 1 BMM_EX %" PRIu64 " %" PRIu64 " 2 3 2 2 0 0 f32 1.0", hbf, hf16);
    rpc_expect_err(st, cmd, "SHAPE_MISMATCH");
    snprintf(cmd, sizeof(cmd), "V1 1 BMM_EX 99999999 %" PRIu64 " 1 2 2 2 0 0 f32 1.0", hf16);
    rpc_expect_err(st, cmd, "ERR_STALE_HANDLE");

    /* Malformed PLAN_CREATE_INLINE BMM_EX lines rejected at compile time */
    rpc_expect_err(st, "V1 2 PLAN_CREATE_INLINE INPUTS 2;OUTPUTS 1 0;NOPS 1;BMM_EX p:0 p:1 1 2 2 2", "ERR_PARSE");
    rpc_expect_err(st, "V1 2 PLAN_CREATE_INLINE INPUTS 2;OUTPUTS 1 0;NOPS 1;BMM_EX p:0 p:1 1 2 2 2 2 0 f32 1.0", "ERR_PARSE");
    rpc_expect_err(st, "V1 2 PLAN_CREATE_INLINE INPUTS 2;OUTPUTS 1 0;NOPS 1;BMM_EX p:0 p:1 1 2 2 2 0 0 i32 1.0", "ERR_PARSE");
    rpc_expect_err(st, "V1 2 PLAN_CREATE_INLINE INPUTS 2;OUTPUTS 1 0;NOPS 1;BMM_EX p:0 p:1 1 2 2 2 0 0 f32 0x7fc00000", "ERR_PARSE");
    rpc_expect_err(st, "V1 2 PLAN_CREATE_INLINE INPUTS 2;OUTPUTS 1 0;NOPS 1;BMM_EX p:0 p:1 -1 2 2 2 0 0 f32 1.0", "ERR_PARSE");
    rpc_expect_err(st, "V1 2 PLAN_CREATE_INLINE INPUTS 2;OUTPUTS 1 0;NOPS 1;BMM_EX p:0 p:1 1 2147483648 2 2 0 0 f32 1.0", "ERR_PARSE");
    rpc_expect_err(st, "V1 2 PLAN_CREATE_INLINE INPUTS 2;OUTPUTS 1 0;NOPS 1;BMM_EX p:0 p:1 1000000 1000000 1000000 1 0 0 f32 1.0", "ERR_PARSE");

    CHECK(alien_ml_ffi_free(st, hi32) == RT_FFI_OK);
    CHECK(alien_ml_ffi_free(st, hf32) == RT_FFI_OK);
    CHECK(alien_ml_ffi_free(st, hf16) == RT_FFI_OK);
    CHECK(alien_ml_ffi_free(st, hbf) == RT_FFI_OK);
    check_zero_handles(st);
}

static void test_cpu_suite(void) {
    RtFfiState *st = alien_ml_ffi_create("cpu", 2);
    CHECK(st != NULL);

    /* All 12 (A_dtype, B_dtype, out_dtype) x 4 (ta, tb) transpose combos on non-square dims. */
    const int32_t in_dts[2] = {RT_FFI_BF16, RT_FFI_F16};
    const int32_t out_dts[3] = {RT_FFI_F32, RT_FFI_BF16, RT_FFI_F16};
    const float alphas[4] = {1.0f, 0.125f, -0.75f, 0.0f};
    int seed = 1;
    for (int ai = 0; ai < 2; ++ai) {
        for (int bi = 0; bi < 2; ++bi) {
            for (int oi = 0; oi < 3; ++oi) {
                for (int ta = 0; ta < 2; ++ta) {
                    for (int tb = 0; tb < 2; ++tb) {
                        float alpha = alphas[(seed) % 4];
                        verify_one_bmm_ex(st, in_dts[ai], in_dts[bi], out_dts[oi],
                                          3, 5, 7, 4, ta, tb, alpha, seed, 5, (seed & 1) != 0);
                        seed++;
                    }
                }
            }
        }
    }

    /* Chained BATCH_INLINE with DONATE and r:0 -> second BMM_EX. */
    uint16_t a0[2 * 3 * 4], b0[2 * 4 * 5], c0[2 * 5 * 3];
    fill_pattern16(a0, 24, RT_FFI_BF16, 101);
    fill_pattern16(b0, 40, RT_FFI_F16, 102);
    fill_pattern16(c0, 30, RT_FFI_BF16, 103);
    uint64_t ha = 0, hb = 0, hc = 0;
    CHECK(alien_ml_ffi_upload(st, RT_FFI_BF16, a0, 24, &ha) == RT_FFI_OK);
    CHECK(alien_ml_ffi_upload(st, RT_FFI_F16, b0, 40, &hb) == RT_FFI_OK);
    CHECK(alien_ml_ffi_upload(st, RT_FFI_BF16, c0, 30, &hc) == RT_FFI_OK);
    char bcmd[512];
    snprintf(bcmd, sizeof(bcmd),
             "V1 7 BATCH_INLINE DONATE 3 %" PRIu64 " %" PRIu64 " %" PRIu64
             ";OUTPUTS 1 1;NOPS 2;"
             "BMM_EX h:%" PRIu64 " h:%" PRIu64 " 2 3 5 4 0 0 f16 0.5;"
             "BMM_EX r:0 h:%" PRIu64 " 2 3 3 5 0 0 f32 -0.25",
             ha, hb, hc, ha, hb, hc);
    uint64_t hout = rpc_ok_u64(st, bcmd);
    uint16_t mid[2 * 3 * 5];
    float ref2[2 * 3 * 3], got2[2 * 3 * 3];
    ref_bmm_ex(a0, RT_FFI_BF16, b0, RT_FFI_F16, mid, RT_FFI_F16, 2, 3, 5, 4, 0, 0, 0.5f);
    ref_bmm_ex(mid, RT_FFI_F16, c0, RT_FFI_BF16, ref2, RT_FFI_F32, 2, 3, 3, 5, 0, 0, -0.25f);
    int64_t got_n = 0;
    CHECK(alien_ml_ffi_download_f32(st, hout, got2, 18, &got_n) == RT_FFI_OK && got_n == 18);
    CHECK(memcmp(got2, ref2, sizeof(ref2)) == 0);
    CHECK(alien_ml_ffi_free(st, hout) == RT_FFI_OK);
    check_zero_handles(st);

    /* Compiled CPU plan with 2 chained BMM_EX ops (arena reuse across runs). */
    uint64_t pid = rpc_ok_u64(st,
        "V1 8 PLAN_CREATE_INLINE INPUTS 3;OUTPUTS 1 1;NOPS 2;"
        "BMM_EX p:0 p:1 2 3 5 4 0 0 f16 0.5;"
        "BMM_EX r:0 p:2 2 3 3 5 0 0 f32 -0.25");
    CHECK(alien_ml_ffi_upload(st, RT_FFI_BF16, a0, 24, &ha) == RT_FFI_OK);
    CHECK(alien_ml_ffi_upload(st, RT_FFI_F16, b0, 40, &hb) == RT_FFI_OK);
    CHECK(alien_ml_ffi_upload(st, RT_FFI_BF16, c0, 30, &hc) == RT_FFI_OK);
    uint64_t ins[3] = {ha, hb, hc}, outs[1] = {0};
    int32_t n_out = 0;
    for (int iter = 0; iter < 3; ++iter) {
        CHECK(alien_ml_ffi_plan_run(st, (int64_t)pid, ins, 3, NULL, 0, outs, 1, &n_out) == RT_FFI_OK && n_out == 1);
        CHECK(alien_ml_ffi_download_f32(st, outs[0], got2, 18, &got_n) == RT_FFI_OK && got_n == 18);
        CHECK(memcmp(got2, ref2, sizeof(ref2)) == 0);
        CHECK(alien_ml_ffi_free(st, outs[0]) == RT_FFI_OK);
    }
    char pf[64], resp[256];
    snprintf(pf, sizeof(pf), "V1 9 PLAN_FREE %" PRIu64, pid);
    rpc_raw(st, pf, resp, sizeof(resp));
    CHECK(strncmp(resp, "OK ", 3) == 0);
    CHECK(alien_ml_ffi_free(st, ha) == RT_FFI_OK && alien_ml_ffi_free(st, hb) == RT_FFI_OK &&
          alien_ml_ffi_free(st, hc) == RT_FFI_OK);
    test_validation_and_empty(st);
    CHECK(alien_ml_ffi_destroy(st) == RT_FFI_OK);

    /* Multi-thread bit-exactness: 1 thread vs 4 threads on batch-sharded and row-sharded shapes. */
    const int64_t shapes[2][4] = {{8, 64, 64, 128}, {1, 128, 128, 256}};
    for (int si = 0; si < 2; ++si) {
        int64_t B = shapes[si][0], M = shapes[si][1], N = shapes[si][2], K = shapes[si][3];
        uint16_t *A = (uint16_t *)malloc((size_t)(B * M * K) * sizeof(uint16_t));
        uint16_t *Bm = (uint16_t *)malloc((size_t)(B * K * N) * sizeof(uint16_t));
        float *o1 = (float *)malloc((size_t)(B * M * N) * sizeof(float));
        float *o4 = (float *)malloc((size_t)(B * M * N) * sizeof(float));
        CHECK(A && Bm && o1 && o4);
        fill_pattern16(A, B * M * K, RT_FFI_BF16, 200 + si);
        fill_pattern16(Bm, B * K * N, RT_FFI_F16, 300 + si);

        for (int ti = 0; ti < 2; ++ti) {
            RtFfiState *ts = alien_ml_ffi_create("cpu", ti == 0 ? 1 : 4);
            CHECK(ts != NULL);
            uint64_t tha = 0, thb = 0;
            CHECK(alien_ml_ffi_upload(ts, RT_FFI_BF16, A, B * M * K, &tha) == RT_FFI_OK);
            CHECK(alien_ml_ffi_upload(ts, RT_FFI_F16, Bm, B * K * N, &thb) == RT_FFI_OK);
            char mcmd[256];
            snprintf(mcmd, sizeof(mcmd),
                     "V1 1 BMM_EX %" PRIu64 " %" PRIu64 " %" PRId64 " %" PRId64 " %" PRId64 " %" PRId64
                     " 0 1 f32 0.25",
                     tha, thb, B, M, N, K);
            uint64_t thc = rpc_ok_u64(ts, mcmd);
            int64_t gn = 0;
            CHECK(alien_ml_ffi_download_f32(ts, thc, ti == 0 ? o1 : o4, B * M * N, &gn) == RT_FFI_OK &&
                  gn == B * M * N);
            CHECK(alien_ml_ffi_free(ts, thc) == RT_FFI_OK && alien_ml_ffi_free(ts, thb) == RT_FFI_OK &&
                  alien_ml_ffi_free(ts, tha) == RT_FFI_OK);
            check_zero_handles(ts);
            CHECK(alien_ml_ffi_destroy(ts) == RT_FFI_OK);
        }
        CHECK(memcmp(o1, o4, (size_t)(B * M * N) * sizeof(float)) == 0);
        free(A); free(Bm); free(o1); free(o4);
    }
    puts("[PASS] BMM_EX CPU suite (all 12 dtypes x 4 transposes, plans, batch, 1T==4T, validation)");
}

static char *read_whole_file(const char *path) {
    FILE *f = fopen(path, "rb");
    CHECK(f != NULL);
    CHECK(fseek(f, 0, SEEK_END) == 0);
    long sz = ftell(f);
    CHECK(sz >= 0);
    rewind(f);
    char *buf = (char *)malloc((size_t)sz + 1u);
    CHECK(buf != NULL);
    if (sz > 0) CHECK(fread(buf, 1, (size_t)sz, f) == (size_t)sz);
    buf[sz] = '\0';
    fclose(f);
    return buf;
}

static int parse_info_int(const char *info, const char *key) {
    char pat[64];
    snprintf(pat, sizeof(pat), "%s=", key);
    const char *p = strstr(info, pat);
    CHECK(p != NULL);
    return atoi(p + strlen(pat));
}

/* Proves mock_libcublas.so enforces hardware dtype constraints (never accepts unsupported tuples). */
static void test_mock_cublas_hw_guard(const char *mock_cublas_path) {
    void *h = dlopen(mock_cublas_path, RTLD_NOW | RTLD_LOCAL);
    CHECK(h != NULL);
    cublasStatus_t (*fn_create)(cublasHandle_t *) = NULL;
    cublasStatus_t (*fn_destroy)(cublasHandle_t) = NULL;
    cublasStatus_t (*fn_bmm)(cublasHandle_t, cublasOperation_t, cublasOperation_t,
                             int, int, int, const void *,
                             const void *, cudaDataType_t, int, long long int,
                             const void *, cudaDataType_t, int, long long int,
                             const void *, void *, cudaDataType_t, int, long long int,
                             int, cublasComputeType_t, cublasGemmAlgo_t) = NULL;
    void *s1 = dlsym(h, "cublasCreate_v2");
    void *s2 = dlsym(h, "cublasDestroy_v2");
    void *s3 = dlsym(h, "cublasGemmStridedBatchedEx");
    CHECK(s1 && s2 && s3);
    memcpy(&fn_create, &s1, sizeof(s1));
    memcpy(&fn_destroy, &s2, sizeof(s2));
    memcpy(&fn_bmm, &s3, sizeof(s3));

    cublasHandle_t ch = NULL;
    CHECK(fn_create(&ch) == CUBLAS_STATUS_SUCCESS && ch != NULL);
    uint16_t a[4] = {0}, b[4] = {0}, c[4] = {0};
    float f[4] = {0}, alpha = 1.0f, beta = 0.0f;
    /* Mixed A/B (16BF, 16F) must return CUBLAS_STATUS_NOT_SUPPORTED (15). */
    CHECK(fn_bmm(ch, CUBLAS_OP_N, CUBLAS_OP_N, 2, 2, 2, &alpha,
                 a, CUDA_R_16BF, 2, 4, b, CUDA_R_16F, 2, 4, &beta, f, CUDA_R_32F, 2, 4,
                 1, CUBLAS_COMPUTE_32F, CUBLAS_GEMM_DEFAULT_TENSOR_OP) == 15);
    /* Cross-16-bit output (16BF, 16BF -> 16F) must return CUBLAS_STATUS_NOT_SUPPORTED (15). */
    CHECK(fn_bmm(ch, CUBLAS_OP_N, CUBLAS_OP_N, 2, 2, 2, &alpha,
                 a, CUDA_R_16BF, 2, 4, b, CUDA_R_16BF, 2, 4, &beta, c, CUDA_R_16F, 2, 4,
                 1, CUBLAS_COMPUTE_32F, CUBLAS_GEMM_DEFAULT_TENSOR_OP) == 15);
    /* Cross-16-bit output (16F, 16F -> 16BF) must return CUBLAS_STATUS_NOT_SUPPORTED (15). */
    CHECK(fn_bmm(ch, CUBLAS_OP_N, CUBLAS_OP_N, 2, 2, 2, &alpha,
                 a, CUDA_R_16F, 2, 4, b, CUDA_R_16F, 2, 4, &beta, c, CUDA_R_16BF, 2, 4,
                 1, CUBLAS_COMPUTE_32F, CUBLAS_GEMM_DEFAULT_TENSOR_OP) == 15);
    CHECK(fn_destroy(ch) == CUBLAS_STATUS_SUCCESS);
    dlclose(h);
}

static void test_mock_cuda_suite(const char *mock_cuda, const char *mock_cublas, const char *log_path) {
    /* Truncate log before running runtime checks. */
    FILE *tf = fopen(log_path, "wb");
    CHECK(tf != NULL);
    fclose(tf);

    CHECK(setenv("ALIEN_ML_ALLOW_MOCK", "1", 1) == 0);
    CHECK(setenv("ALIEN_ML_CUDA_LIB", mock_cuda, 1) == 0);
    CHECK(setenv("ALIEN_ML_CUBLAS_LIB", mock_cublas, 1) == 0);
    CHECK(setenv("ALIEN_ML_MOCK_CUBLAS_LOG", log_path, 1) == 0);
    CHECK(setenv("ALIEN_ML_PLAN_CGRAPH", "1", 1) == 0);

    RtFfiState *st = alien_ml_ffi_create("cuda", 0);
    CHECK(st != NULL);

    /* Verify INFO reports CUDA backend with cublas_gemm_ex=1. */
    char info[4096];
    rpc_raw(st, "V1 1 INFO", info, sizeof(info));
    CHECK(strstr(info, "backend=cuda") != NULL);
    CHECK(strstr(info, "cublas=1") != NULL);
    CHECK(strstr(info, "cublas_gemm_ex=1") != NULL);

    /* All 12 (A_dtype, B_dtype, out_dtype) x 4 (ta, tb) transpose combos on non-square dims. */
    const int32_t in_dts[2] = {RT_FFI_BF16, RT_FFI_F16};
    const int32_t out_dts[3] = {RT_FFI_F32, RT_FFI_BF16, RT_FFI_F16};
    const float alphas[4] = {1.0f, -0.375f, 0.25f, 0.0f};
    int seed = 10;
    for (int ai = 0; ai < 2; ++ai) {
        for (int bi = 0; bi < 2; ++bi) {
            for (int oi = 0; oi < 3; ++oi) {
                for (int ta = 0; ta < 2; ++ta) {
                    for (int tb = 0; tb < 2; ++tb) {
                        float alpha = alphas[seed % 4];
                        verify_one_bmm_ex(st, in_dts[ai], in_dts[bi], out_dts[oi],
                                          3, 5, 7, 4, ta, tb, alpha, seed, 6, (seed & 1) != 0);
                        seed++;
                    }
                }
            }
        }
    }

    /* Inspect mock cuBLAS call log to prove exact hardware-valid dispatch paths. */
    char *log_txt = read_whole_file(log_path);
    /* Row-major [B=3, M=5, N=7, K=4] maps to col-major m=7 n=5 k=4 batch=3. */
    CHECK(strstr(log_txt, "cublasGemmStridedBatchedEx m=7 n=5 k=4 batch=3 atype=14 btype=14 ctype=14") != NULL);
    CHECK(strstr(log_txt, "cublasGemmStridedBatchedEx m=7 n=5 k=4 batch=3 atype=14 btype=14 ctype=0") != NULL);
    CHECK(strstr(log_txt, "cublasGemmStridedBatchedEx m=7 n=5 k=4 batch=3 atype=2 btype=2 ctype=2") != NULL);
    CHECK(strstr(log_txt, "cublasGemmStridedBatchedEx m=7 n=5 k=4 batch=3 atype=2 btype=2 ctype=0") != NULL);
    /* Mixed A/B widened to FP32 -> pedantic FP32 cublasGemmStridedBatchedEx. */
    CHECK(strstr(log_txt, "cublasGemmStridedBatchedEx m=7 n=5 k=4 batch=3 atype=0 btype=0 ctype=0") != NULL);
    /* Must NEVER invoke cuBLAS with mixed A/B or cross-16-bit output tuples. */
    CHECK(strstr(log_txt, "atype=14 btype=2") == NULL);
    CHECK(strstr(log_txt, "atype=2 btype=14") == NULL);
    CHECK(strstr(log_txt, "atype=14 btype=14 ctype=2") == NULL);
    CHECK(strstr(log_txt, "atype=2 btype=2 ctype=14") == NULL);
    free(log_txt);

    /* CUDA Graph plan test 1: same plan transitions from native (bf16, bf16) -> bf16 to mixed (bf16, f16) -> bf16,
     * proving warmup dscratch allocation, capture, replay with changing inputs, recapture on dtype change,
     * and clean PLAN_FREE lifetime. */
    uint64_t pid = rpc_ok_u64(st,
        "V1 20 PLAN_CREATE_INLINE INPUTS 2;OUTPUTS 1 0;NOPS 1;"
        "BMM_EX p:0 p:1 3 5 7 4 0 1 bf16 -0.25");
    uint16_t A[3 * 5 * 4], B[3 * 7 * 4], got16[3 * 5 * 7], ref16[3 * 5 * 7];
    for (int phase = 0; phase < 2; ++phase) {
        int32_t b_dt = (phase == 0) ? RT_FFI_BF16 : RT_FFI_F16;
        for (int iter = 0; iter < 3; ++iter) {
            fill_pattern16(A, 60, RT_FFI_BF16, 400 + phase * 50 + iter);
            fill_pattern16(B, 84, b_dt, 500 + phase * 50 + iter);
            uint64_t ha = 0, hb = 0, outs[1] = {0};
            int32_t n_out = 0;
            CHECK(alien_ml_ffi_upload(st, RT_FFI_BF16, A, 60, &ha) == RT_FFI_OK);
            CHECK(alien_ml_ffi_upload(st, b_dt, B, 84, &hb) == RT_FFI_OK);
            uint64_t ins[2] = {ha, hb};
            CHECK(alien_ml_ffi_plan_run(st, (int64_t)pid, ins, 2, NULL, 0, outs, 1, &n_out) == RT_FFI_OK &&
                  n_out == 1);
            uint64_t nb = 0;
            CHECK(alien_ml_ffi_download(st, outs[0], got16, sizeof(got16), &nb) == RT_FFI_OK &&
                  nb == sizeof(got16));
            ref_bmm_ex(A, RT_FFI_BF16, B, b_dt, ref16, RT_FFI_BF16, 3, 5, 7, 4, 0, 1, -0.25f);
            CHECK(memcmp(got16, ref16, sizeof(ref16)) == 0);
            CHECK(alien_ml_ffi_free(st, outs[0]) == RT_FFI_OK);
            CHECK(alien_ml_ffi_free(st, hb) == RT_FFI_OK);
            CHECK(alien_ml_ffi_free(st, ha) == RT_FFI_OK);
        }
    }
    char pinfo_cmd[64], pinfo[512];
    snprintf(pinfo_cmd, sizeof(pinfo_cmd), "V1 21 PLAN_INFO %" PRIu64, pid);
    rpc_raw(st, pinfo_cmd, pinfo, sizeof(pinfo));
    CHECK(strncmp(pinfo, "OK ", 3) == 0);
    /* Phase 0 captured once + 2 replays; phase 1 (dtype change) recaptured once + 2 replays -> 2 captures, 4 replays. */
    CHECK(parse_info_int(pinfo, "captures") == 2);
    CHECK(parse_info_int(pinfo, "replays") == 4);

    /* CUDA Graph plan test 2: 2-step chained plan (mixed bf16/f16 -> bf16, then bf16/bf16 -> f16 cross-16-bit cast). */
    uint64_t pid2 = rpc_ok_u64(st,
        "V1 22 PLAN_CREATE_INLINE INPUTS 3;OUTPUTS 1 1;NOPS 2;"
        "BMM_EX p:0 p:1 2 3 5 4 1 0 bf16 0.5;"
        "BMM_EX r:0 p:2 2 3 4 5 0 1 f16 -0.75");
    uint16_t a2[2 * 4 * 3], b2[2 * 4 * 5], c2[2 * 4 * 5], mid2[2 * 3 * 5], got_c2[2 * 3 * 4], ref_c2[2 * 3 * 4];
    for (int iter = 0; iter < 3; ++iter) {
        fill_pattern16(a2, 24, RT_FFI_BF16, 700 + iter);
        fill_pattern16(b2, 40, RT_FFI_F16, 750 + iter);
        fill_pattern16(c2, 40, RT_FFI_BF16, 800 + iter);
        uint64_t h0 = 0, h1 = 0, h2 = 0, outs[1] = {0};
        int32_t n_out = 0;
        CHECK(alien_ml_ffi_upload(st, RT_FFI_BF16, a2, 24, &h0) == RT_FFI_OK);
        CHECK(alien_ml_ffi_upload(st, RT_FFI_F16, b2, 40, &h1) == RT_FFI_OK);
        CHECK(alien_ml_ffi_upload(st, RT_FFI_BF16, c2, 40, &h2) == RT_FFI_OK);
        uint64_t ins[3] = {h0, h1, h2};
        CHECK(alien_ml_ffi_plan_run(st, (int64_t)pid2, ins, 3, NULL, 0, outs, 1, &n_out) == RT_FFI_OK && n_out == 1);
        uint64_t nb = 0;
        CHECK(alien_ml_ffi_download(st, outs[0], got_c2, sizeof(got_c2), &nb) == RT_FFI_OK && nb == sizeof(got_c2));
        ref_bmm_ex(a2, RT_FFI_BF16, b2, RT_FFI_F16, mid2, RT_FFI_BF16, 2, 3, 5, 4, 1, 0, 0.5f);
        ref_bmm_ex(mid2, RT_FFI_BF16, c2, RT_FFI_BF16, ref_c2, RT_FFI_F16, 2, 3, 4, 5, 0, 1, -0.75f);
        CHECK(memcmp(got_c2, ref_c2, sizeof(ref_c2)) == 0);
        CHECK(alien_ml_ffi_free(st, outs[0]) == RT_FFI_OK);
        CHECK(alien_ml_ffi_free(st, h2) == RT_FFI_OK && alien_ml_ffi_free(st, h1) == RT_FFI_OK &&
              alien_ml_ffi_free(st, h0) == RT_FFI_OK);
    }
    snprintf(pinfo_cmd, sizeof(pinfo_cmd), "V1 23 PLAN_INFO %" PRIu64, pid2);
    rpc_raw(st, pinfo_cmd, pinfo, sizeof(pinfo));
    CHECK(parse_info_int(pinfo, "captures") == 1);
    CHECK(parse_info_int(pinfo, "replays") == 2);

    char pf[64], resp[256];
    snprintf(pf, sizeof(pf), "V1 24 PLAN_FREE %" PRIu64, pid);
    rpc_raw(st, pf, resp, sizeof(resp));
    CHECK(strncmp(resp, "OK ", 3) == 0);
    snprintf(pf, sizeof(pf), "V1 25 PLAN_FREE %" PRIu64, pid2);
    rpc_raw(st, pf, resp, sizeof(resp));
    CHECK(strncmp(resp, "OK ", 3) == 0);

    test_validation_and_empty(st);

    /* Regression: alpha == 0.0f / -0.0f on mixed (bf16, f16) -> f16 with NaN inputs short-circuits
     * via zero-fill without calling cuBLAS or allocating conversion scratch (exact BLAS rule). */
    {
        FILE *cf = fopen(log_path, "wb");
        CHECK(cf != NULL);
        fclose(cf);
        uint16_t a_nan[8], b_nan[8], got_z[8];
        for (int i = 0; i < 8; ++i) { a_nan[i] = 0x7fc1u; b_nan[i] = 0x7e01u; }
        uint64_t ha = 0, hb = 0;
        CHECK(alien_ml_ffi_upload(st, RT_FFI_BF16, a_nan, 8, &ha) == RT_FFI_OK);
        CHECK(alien_ml_ffi_upload(st, RT_FFI_F16, b_nan, 8, &hb) == RT_FFI_OK);
        const char *z_alphas[2] = {"0.0", "-0.0"};
        for (int zi = 0; zi < 2; ++zi) {
            char zcmd[192];
            snprintf(zcmd, sizeof(zcmd), "V1 26 BMM_EX %" PRIu64 " %" PRIu64 " 2 2 2 2 0 0 f16 %s",
                     ha, hb, z_alphas[zi]);
            uint64_t hz = rpc_ok_u64(st, zcmd);
            uint64_t nb = 0;
            memset(got_z, 0x55, sizeof(got_z));
            CHECK(alien_ml_ffi_download(st, hz, got_z, sizeof(got_z), &nb) == RT_FFI_OK && nb == sizeof(got_z));
            for (int i = 0; i < 8; ++i) CHECK(got_z[i] == 0u);
            CHECK(alien_ml_ffi_free(st, hz) == RT_FFI_OK);
        }
        char *zlog = read_whole_file(log_path);
        CHECK(strstr(zlog, "cublasGemmStridedBatchedEx") == NULL);
        free(zlog);
        CHECK(alien_ml_ffi_free(st, ha) == RT_FFI_OK && alien_ml_ffi_free(st, hb) == RT_FFI_OK);
    }

    /* 20 simultaneously live mock-CUDA GEMM CUDA Graphs (real workspace lease & reclaim is verified
     * by st_lt_graph_workspace_lease_reclaim() in ALIEN_ML_RT_FFI_SELFTEST and on live CUDA in m19). */
    {
        float ma[4] = {1.0f, 3.0f, 2.0f, 4.0f};
        float mb[4] = {5.0f, 6.0f, 7.0f, 8.0f};
        float expected[4] = {19.0f, 22.0f, 43.0f, 50.0f};
        uint64_t ha = 0, hb = 0, hc = 0;
        CHECK(alien_ml_ffi_upload(st, RT_FFI_F32, ma, 4, &ha) == RT_FFI_OK);
        CHECK(alien_ml_ffi_upload(st, RT_FFI_F32, mb, 4, &hb) == RT_FFI_OK);
        CHECK(alien_ml_ffi_upload(st, RT_FFI_F32, expected, 4, &hc) == RT_FFI_OK);
        uint64_t gids[20] = {0};
        for (int g = 0; g < 20; ++g) {
            char cmd[192], rbuf[256];
            rpc_raw(st, "V1 30 CGRAPH_BEGIN", rbuf, sizeof(rbuf));
            CHECK(strncmp(rbuf, "OK ", 3) == 0);
            snprintf(cmd, sizeof(cmd), "V1 31 GEMM_INTO %" PRIu64 " %" PRIu64 " %" PRIu64 " 2 2 2 1 0", ha, hb, hc);
            rpc_raw(st, cmd, rbuf, sizeof(rbuf));
            CHECK(strncmp(rbuf, "OK ", 3) == 0);
            gids[g] = rpc_ok_u64(st, "V1 32 CGRAPH_END");
            CHECK(gids[g] > 0);
        }
        for (int g = 0; g < 20; ++g) {
            CHECK(alien_ml_ffi_cgraph_launch_ex(st, (int32_t)gids[g], 1, 1) == RT_FFI_OK);
        }
        for (int g = 0; g < 20; ++g) {
            char cmd[128], rbuf[256];
            snprintf(cmd, sizeof(cmd), "V1 34 CGRAPH_FREE %" PRIu64, gids[g]);
            rpc_raw(st, cmd, rbuf, sizeof(rbuf));
            CHECK(strncmp(rbuf, "OK ", 3) == 0);
        }
        CHECK(alien_ml_ffi_free(st, ha) == RT_FFI_OK && alien_ml_ffi_free(st, hb) == RT_FFI_OK &&
              alien_ml_ffi_free(st, hc) == RT_FFI_OK);
    }

    CHECK(alien_ml_ffi_destroy(st) == RT_FFI_OK);

    test_mock_cublas_hw_guard(mock_cublas);
    puts("[PASS] BMM_EX mock CUDA/cuBLAS suite (12 dtypes x 4 transposes, cuBLAS log, CUDA Graph capture/replay, hw guard)");
}

int main(int argc, char **argv) {
    test_cpu_suite();
    if (argc == 4) {
        test_mock_cuda_suite(argv[1], argv[2], argv[3]);
    } else if (argc != 1) {
        fprintf(stderr, "Usage: %s [mock_libcuda.so mock_libcublas.so cublas.log]\n", argv[0]);
        return 2;
    }
    return 0;
}
