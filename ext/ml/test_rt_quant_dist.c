/* Standalone C11 + ASan/UBSan test suite for:
 *   1. Generic INT8 quantized inference matmul (W8A16, W8A8 static, W8A8 dynamic):
 *      - Exact CPU reference parity across F32/F16/BF16 activations, optional bias, F32/BF16/F16 outputs
 *      - Numerical edge regressions (F32 FMA cancellation parity, tiny subnormal scale products, 2^-101 dyn quant)
 *      - Compiled plan op (POP_QUANT_MATMUL), standalone RPC verb (QUANT_MATMUL), and mmap rejection
 *      - Mock CUDA PTX module load, kernel dispatch, CUDA Graph capture safety (W8A8_DYNAMIC capture refusal),
 *        and multi-stream / concurrent mock CUDA session support
 *   2. Generic NCCL AllToAll / AllToAllv FFI + async comm stream event handoff:
 *      - CPU single-rank local pass-through (RT_FFI_PG_LOCAL), multi-dtype exactness, validation errors
 *      - Mock CUDA + Mock NCCL single-rank (incl. WIRE_BF16 on comm stream) & 2-rank grouped P2P verification
 *      - CUDA Graph capture refusal (ERR_CAPTURE) and PG_LOCAL WIRE_BF16 rejection on CUDA
 *
 * Run:
 *   test_rt_quant_dist                                           (CPU suite)
 *   test_rt_quant_dist mock_cuda.so mock_nccl.so nccl.log        (CPU + Mock CUDA/NCCL suite)
 */
#define _POSIX_C_SOURCE 200809L
#include <dlfcn.h>
#include <fcntl.h>
#include <inttypes.h>
#include <math.h>
#include <netinet/in.h>
#include <stdbool.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/socket.h>
#include <sys/wait.h>
#include <unistd.h>

#include "rt_device_abi.h"
#include "rt_dlpack.h"
#include "rt_ffi_api.h"

#define CHECK(cond)                                                                         \
    do {                                                                                    \
        if (!(cond)) {                                                                      \
            fprintf(stderr, "FAIL %s:%d: %s (last_error=%s)\n", __FILE__, __LINE__,         \
                    #cond, alien_ml_ffi_last_error());                                      \
            exit(1);                                                                        \
        }                                                                                   \
    } while (0)

/* Independent IEEE-754 BF16/F16 and tie-to-even reference helpers. */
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

static uint16_t ref_f32_to_f16(float f) {
    uint32_t u;
    memcpy(&u, &f, sizeof(u));
    uint16_t sign = (uint16_t)((u >> 16) & 0x8000u);
    uint32_t exp = (u >> 23) & 0xffu;
    uint32_t mant = u & 0x7fffffu;
    if (exp == 0xffu) return (uint16_t)(sign | 0x7c00u | (mant ? 0x0200u : 0u));
    int32_t e = (int32_t)exp - 127;
    if (e > 15) return (uint16_t)(sign | 0x7c00u);
    if (e < -14) return sign;
    uint32_t sig = 0x00800000u | mant;
    uint32_t q = sig >> 13;
    uint32_t rem = sig & 0x1fffu;
    if (rem > 0x1000u || (rem == 0x1000u && (q & 1u))) q++;
    if (q == 2048u) { e++; q = 0; }
    if (e > 15) return (uint16_t)(sign | 0x7c00u);
    return (uint16_t)(sign | ((uint16_t)(e + 15) << 10) | (uint16_t)(q & 0x03ffu));
}

static float ref_f16_to_f32(uint16_t h) {
    uint32_t sign = ((uint32_t)h & 0x8000u) << 16;
    uint32_t exp = ((uint32_t)h >> 10) & 0x1fu;
    uint32_t mant = (uint32_t)h & 0x03ffu;
    uint32_t u;
    if (exp == 0x1fu) u = sign | 0x7f800000u | (mant ? (0x00400000u | (mant << 13)) : 0u);
    else if (exp == 0u) u = sign;
    else u = sign | ((exp + 112u) << 23) | (mant << 13);
    float f;
    memcpy(&f, &u, sizeof(f));
    return f;
}

static int8_t ref_round_even_i8(double x) {
    if (isnan(x)) return 0;
    if (x >= 127.0) return 127;
    if (x <= -127.0) return -127;
    double fl = floor(x);
    double d = x - fl;
    int32_t q;
    if (d > 0.5) q = (int32_t)fl + 1;
    else if (d < 0.5) q = (int32_t)fl;
    else { int32_t fi = (int32_t)fl; q = (fi & 1) ? (fi + 1) : fi; }
    if (q > 127) q = 127;
    if (q < -127) q = -127;
    return (int8_t)q;
}

/* Executes one V1 RPC line and asserts an OK response. */
static void rpc_ok(RtFfiState *st, const char *cmd, char *resp, size_t cap) {
    uint64_t out_len = 0;
    int32_t rc = alien_ml_ffi_rpc(st, cmd, (uint64_t)strlen(cmd), resp, (uint64_t)cap, &out_len);
    CHECK(rc == RT_FFI_OK);
    CHECK(out_len < cap);
    resp[out_len] = '\0';
    if (strncmp(resp, "OK ", 3) != 0) {
        fprintf(stderr, "RPC failed for '%s': %s\n", cmd, resp);
        exit(1);
    }
}

/* Executes one V1 RPC line and asserts an ERR response. */
static void rpc_expect_err(RtFfiState *st, const char *cmd, const char *sub) {
    char resp[512];
    uint64_t out_len = 0;
    int32_t rc = alien_ml_ffi_rpc(st, cmd, (uint64_t)strlen(cmd), resp, (uint64_t)sizeof(resp), &out_len);
    CHECK(rc == RT_FFI_OK && out_len < sizeof(resp));
    resp[out_len] = '\0';
    CHECK(strncmp(resp, "ERR ", 4) == 0);
    if (sub) CHECK(strstr(resp, sub) != NULL);
}

/* Tests CPU W8A16, W8A8 static, and W8A8 dynamic numerical parity across dtypes and bias. */
static void test_cpu_quant_modes(RtFfiState *st) {
    const int M = 3, N = 4, K = 7;
    float a_f32[3 * 7] = {
         1.5f, -2.0f,  0.5f,  3.25f, -1.0f,  0.25f,  2.0f,
         0.0f,  0.0f,  0.0f,  0.0f,   0.0f,  0.0f,   0.0f,
        -4.0f,  1.25f, 2.5f, -0.75f,  3.0f, -2.25f,  0.5f
    };
    uint16_t a_bf16[3 * 7], a_f16[3 * 7];
    for (int i = 0; i < M * K; ++i) {
        a_bf16[i] = ref_f32_to_bf16(a_f32[i]);
        a_f16[i] = ref_f32_to_f16(a_f32[i]);
    }
    int8_t w_i8[4 * 7] = {
         12, -5,  7,  3, -11,  2,  9,
        -64, 32, -8,  4,  16, -2,  1,
        127, -127, 0, 63, -63, 1, -1,
         -3, -4, -5, -6,  -7, -8, -9
    };
    float w_scale[4] = { 0.125f, 0.0625f, 0.03125f, 0.25f };
    float bias[4] = { 0.5f, -1.25f, 2.0f, -0.75f };
    int8_t aq[3 * 7] = {
         10, -20,  30,  40, -50,  60, -70,
          0,   0,   0,   0,   0,   0,   0,
       -127, 127, -64,  32, -16,   8,  -4
    };
    float as_row[3] = { 0.05f, 1.0f, 0.02f }, as_tensor[1] = { 0.04f };

    uint64_t ha_f32 = 0, ha_bf16 = 0, ha_f16 = 0, hw = 0, hws = 0, hbias = 0;
    uint64_t haq = 0, has_r = 0, has_t = 0;
    CHECK(alien_ml_ffi_upload(st, RT_FFI_F32, a_f32, M * K, &ha_f32) == RT_FFI_OK);
    CHECK(alien_ml_ffi_upload(st, RT_FFI_BF16, a_bf16, M * K, &ha_bf16) == RT_FFI_OK);
    CHECK(alien_ml_ffi_upload(st, RT_FFI_F16, a_f16, M * K, &ha_f16) == RT_FFI_OK);
    CHECK(alien_ml_ffi_upload(st, RT_FFI_U8, w_i8, N * K, &hw) == RT_FFI_OK);
    CHECK(alien_ml_ffi_upload(st, RT_FFI_F32, w_scale, N, &hws) == RT_FFI_OK);
    CHECK(alien_ml_ffi_upload(st, RT_FFI_F32, bias, N, &hbias) == RT_FFI_OK);
    CHECK(alien_ml_ffi_upload(st, RT_FFI_U8, aq, M * K, &haq) == RT_FFI_OK);
    CHECK(alien_ml_ffi_upload(st, RT_FFI_F32, as_row, M, &has_r) == RT_FFI_OK);
    CHECK(alien_ml_ffi_upload(st, RT_FFI_F32, as_tensor, 1, &has_t) == RT_FFI_OK);

    uint64_t ho1 = 0, ho2 = 0, ho3 = 0, ho_s1 = 0, ho_s2 = 0, ho_dyn = 0;
    CHECK(alien_ml_ffi_quant_matmul(st, RT_FFI_QUANT_W8A16, ha_f32, hw, hws, 0, hbias, M, N, K, RT_FFI_F32, &ho1) == RT_FFI_OK);
    CHECK(alien_ml_ffi_quant_matmul(st, RT_FFI_QUANT_W8A16, ha_bf16, hw, hws, 0, hbias, M, N, K, RT_FFI_BF16, &ho2) == RT_FFI_OK);
    CHECK(alien_ml_ffi_quant_matmul(st, RT_FFI_QUANT_W8A16, ha_f16, hw, hws, 0, 0, M, N, K, RT_FFI_F16, &ho3) == RT_FFI_OK);
    CHECK(alien_ml_ffi_quant_matmul(st, RT_FFI_QUANT_W8A8_STATIC, haq, hw, hws, has_r, hbias, M, N, K, RT_FFI_F32, &ho_s1) == RT_FFI_OK);
    CHECK(alien_ml_ffi_quant_matmul(st, RT_FFI_QUANT_W8A8_STATIC, haq, hw, hws, has_t, 0, M, N, K, RT_FFI_BF16, &ho_s2) == RT_FFI_OK);
    CHECK(alien_ml_ffi_quant_matmul(st, RT_FFI_QUANT_W8A8_DYNAMIC, ha_f32, hw, hws, 0, hbias, M, N, K, RT_FFI_F32, &ho_dyn) == RT_FFI_OK);

    float out1[3 * 4], out_s1[3 * 4], out_dyn[3 * 4];
    uint16_t out2[3 * 4], out3[3 * 4], out_s2[3 * 4];
    uint64_t nb = 0;
    CHECK(alien_ml_ffi_download(st, ho1, out1, sizeof(out1), &nb) == RT_FFI_OK && nb == sizeof(out1));
    CHECK(alien_ml_ffi_download(st, ho2, out2, sizeof(out2), &nb) == RT_FFI_OK);
    CHECK(alien_ml_ffi_download(st, ho3, out3, sizeof(out3), &nb) == RT_FFI_OK);
    CHECK(alien_ml_ffi_download(st, ho_s1, out_s1, sizeof(out_s1), &nb) == RT_FFI_OK);
    CHECK(alien_ml_ffi_download(st, ho_s2, out_s2, sizeof(out_s2), &nb) == RT_FFI_OK);
    CHECK(alien_ml_ffi_download(st, ho_dyn, out_dyn, sizeof(out_dyn), &nb) == RT_FFI_OK);

    for (int r = 0; r < M; ++r) {
        float rmax = 0.0f;
        for (int j = 0; j < K; ++j) { float ab = fabsf(a_f32[r * K + j]); if (ab > rmax) rmax = ab; }
        float asc = (rmax > 0.0f) ? (float)((double)rmax / 127.0) : 1.0f;
        double inv = (rmax > 0.0f) ? (127.0 / (double)rmax) : 0.0;
        for (int c = 0; c < N; ++c) {
            float acc1 = 0.0f, acc2 = 0.0f, acc3 = 0.0f;
            int64_t accs = 0, accd = 0;
            for (int j = 0; j < K; ++j) {
                acc1 = fmaf(a_f32[r * K + j], (float)w_i8[c * K + j], acc1);
                acc2 = fmaf(ref_bf16_to_f32(a_bf16[r * K + j]), (float)w_i8[c * K + j], acc2);
                acc3 = fmaf(ref_f16_to_f32(a_f16[r * K + j]), (float)w_i8[c * K + j], acc3);
                accs += (int64_t)aq[r * K + j] * (int64_t)w_i8[c * K + j];
                accd += (int64_t)ref_round_even_i8((double)a_f32[r * K + j] * inv) * (int64_t)w_i8[c * K + j];
            }
            CHECK(fabsf(out1[r * N + c] - (float)((double)acc1 * (double)w_scale[c] + (double)bias[c])) <= 1e-5f);
            CHECK(out2[r * N + c] == ref_f32_to_bf16((float)((double)acc2 * (double)w_scale[c] + (double)bias[c])));
            CHECK(out3[r * N + c] == ref_f32_to_f16((float)((double)acc3 * (double)w_scale[c])));
            CHECK(fabsf(out_s1[r * N + c] - (float)(((double)accs * (double)as_row[r]) * (double)w_scale[c] + (double)bias[c])) <= 1e-5f);
            CHECK(out_s2[r * N + c] == ref_f32_to_bf16((float)(((double)accs * (double)as_tensor[0]) * (double)w_scale[c])));
            CHECK(fabsf(out_dyn[r * N + c] - (float)(((double)accd * (double)asc) * (double)w_scale[c] + (double)bias[c])) <= 1e-5f);
        }
    }

    /* Compiled PLAN_CREATE_INLINE + PLAN_RUN and standalone RPC verb */
    char resp[512], qcmd[256];
    rpc_ok(st,
           "V1 1 PLAN_CREATE_INLINE INPUTS 4;OUTPUTS 2 0 1;NOPS 2;"
           "QUANT_MATMUL w8a16 p:0 p:1 p:2 none p:3 3 4 7 f32;"
           "QUANT_MATMUL w8a8_dyn p:0 p:1 p:2 none p:3 3 4 7 f32",
           resp, sizeof(resp));
    int64_t plan_id = 0;
    CHECK(sscanf(resp, "OK 1 %" SCNd64, &plan_id) == 1 && plan_id > 0);
    uint64_t ins[4] = { ha_f32, hw, hws, hbias }, outs[2] = { 0, 0 };
    int32_t n_out = 0;
    CHECK(alien_ml_ffi_plan_run(st, plan_id, ins, 4, NULL, 0, outs, 2, &n_out) == RT_FFI_OK && n_out == 2);
    float pout0[3 * 4], pout1[3 * 4], rout[3 * 4];
    CHECK(alien_ml_ffi_download(st, outs[0], pout0, sizeof(pout0), &nb) == RT_FFI_OK);
    CHECK(alien_ml_ffi_download(st, outs[1], pout1, sizeof(pout1), &nb) == RT_FFI_OK);
    snprintf(qcmd, sizeof(qcmd),
             "V1 2 QUANT_MATMUL w8a8 %" PRIu64 " %" PRIu64 " %" PRIu64 " %" PRIu64 " %" PRIu64 " 3 4 7 f32",
             haq, hw, hws, has_r, hbias);
    rpc_ok(st, qcmd, resp, sizeof(resp));
    uint64_t hrpc = 0;
    CHECK(sscanf(resp, "OK 2 %" SCNu64, &hrpc) == 1 && hrpc != 0);
    CHECK(alien_ml_ffi_download(st, hrpc, rout, sizeof(rout), &nb) == RT_FFI_OK);
    for (int i = 0; i < M * N; ++i) {
        CHECK(fabsf(pout0[i] - out1[i]) <= 1e-6f);
        CHECK(fabsf(pout1[i] - out_dyn[i]) <= 1e-6f);
        CHECK(fabsf(rout[i] - out_s1[i]) <= 1e-6f);
    }

    uint64_t hs[] = { ha_f32, ha_bf16, ha_f16, hw, hws, hbias, ho1, ho2, ho3,
                      haq, has_r, has_t, ho_s1, ho_s2, ho_dyn, outs[0], outs[1], hrpc };
    for (size_t i = 0; i < sizeof(hs) / sizeof(hs[0]); ++i) CHECK(alien_ml_ffi_free(st, hs[i]) == RT_FFI_OK);
}

/* Tests numerical edge cases (M2/M3/M4) and mmap/error rejections across FFI, RPC, and plans (H3). */
static void test_cpu_quant_edges_and_errors(RtFfiState *st) {
    /* R4-M5: FP64 W8A16 accumulation preserves [2^24, 1, -2^24] -> 1.0f AND FLT_MAX*127*(1/128) finite! */
    float a_cancel[3] = { 16777216.0f, 1.0f, -16777216.0f };
    int8_t w_ones[3] = { 1, 1, 1 };
    float s1[1] = { 1.0f };
    uint64_t hac = 0, hwo = 0, hs1 = 0, hoc = 0;
    CHECK(alien_ml_ffi_upload(st, RT_FFI_F32, a_cancel, 3, &hac) == RT_FFI_OK);
    CHECK(alien_ml_ffi_upload(st, RT_FFI_U8, w_ones, 3, &hwo) == RT_FFI_OK);
    CHECK(alien_ml_ffi_upload(st, RT_FFI_F32, s1, 1, &hs1) == RT_FFI_OK);
    CHECK(alien_ml_ffi_quant_matmul(st, RT_FFI_QUANT_W8A16, hac, hwo, hs1, 0, 0, 1, 1, 3, RT_FFI_F32, &hoc) == RT_FFI_OK);
    float oc = -1.0f;
    uint64_t nb = 0;
    CHECK(alien_ml_ffi_download(st, hoc, &oc, sizeof(oc), &nb) == RT_FFI_OK && oc == 1.0f);

    float a_fmax[1] = { 3.4028234663852886e+38f }, ws_inv128[1] = { 1.0f / 128.0f };
    int8_t w_127[1] = { 127 };
    uint64_t hafm = 0, hw127a = 0, hws128 = 0, hofm = 0;
    CHECK(alien_ml_ffi_upload(st, RT_FFI_F32, a_fmax, 1, &hafm) == RT_FFI_OK);
    CHECK(alien_ml_ffi_upload(st, RT_FFI_U8, w_127, 1, &hw127a) == RT_FFI_OK);
    CHECK(alien_ml_ffi_upload(st, RT_FFI_F32, ws_inv128, 1, &hws128) == RT_FFI_OK);
    CHECK(alien_ml_ffi_quant_matmul(st, RT_FFI_QUANT_W8A16, hafm, hw127a, hws128, 0, 0, 1, 1, 1, RT_FFI_F32, &hofm) == RT_FFI_OK);
    float ofm = 0.0f;
    CHECK(alien_ml_ffi_download(st, hofm, &ofm, sizeof(ofm), &nb) == RT_FFI_OK && isfinite(ofm) && ofm > 3.3e38f);

    /* R5-M3: FP64 -> F16 direct round-to-odd avoids double-rounding on [1+2^-11, 2^-25] -> 0x3c01 (1.0009765625) */
    float a_mid[2] = { 1.0f + ldexpf(1.0f, -11), ldexpf(1.0f, -25) };
    int8_t w_mid[2] = { 1, 1 };
    uint64_t hamid = 0, hwmid = 0, homid = 0;
    CHECK(alien_ml_ffi_upload(st, RT_FFI_F32, a_mid, 2, &hamid) == RT_FFI_OK);
    CHECK(alien_ml_ffi_upload(st, RT_FFI_U8, w_mid, 2, &hwmid) == RT_FFI_OK);
    CHECK(alien_ml_ffi_quant_matmul(st, RT_FFI_QUANT_W8A16, hamid, hwmid, hs1, 0, 0, 1, 1, 2, RT_FFI_F16, &homid) == RT_FFI_OK);
    uint16_t omid_f16 = 0;
    CHECK(alien_ml_ffi_download(st, homid, &omid_f16, sizeof(omid_f16), &nb) == RT_FFI_OK && omid_f16 == 0x3c01u);

    /* M3: tiny scale product 2^-75 * 2^-75 * 4 = 2^-148 (representable F32 subnormal, not 0) */
    int8_t two[1] = { 2 };
    float tiny_s[1] = { ldexpf(1.0f, -75) };
    uint64_t h2 = 0, hts = 0, ho_sub = 0;
    CHECK(alien_ml_ffi_upload(st, RT_FFI_U8, two, 1, &h2) == RT_FFI_OK);
    CHECK(alien_ml_ffi_upload(st, RT_FFI_F32, tiny_s, 1, &hts) == RT_FFI_OK);
    CHECK(alien_ml_ffi_quant_matmul(st, RT_FFI_QUANT_W8A8_STATIC, h2, h2, hts, hts, 0, 1, 1, 1, RT_FFI_F32, &ho_sub) == RT_FFI_OK);
    float osub = 0.0f;
    CHECK(alien_ml_ffi_download(st, ho_sub, &osub, sizeof(osub), &nb) == RT_FFI_OK && osub == ldexpf(1.0f, -148));

    /* M4/R2-M2: small normal 2^-101 AND subnormal 2^-149 * 2^100 = 2^-49 stay exact in W8A8_DYNAMIC */
    float a_small[1] = { ldexpf(1.0f, -101) };
    int8_t w127[1] = { 127 };
    uint64_t hasm = 0, hw127 = 0, ho_sm = 0;
    CHECK(alien_ml_ffi_upload(st, RT_FFI_F32, a_small, 1, &hasm) == RT_FFI_OK);
    CHECK(alien_ml_ffi_upload(st, RT_FFI_U8, w127, 1, &hw127) == RT_FFI_OK);
    CHECK(alien_ml_ffi_quant_matmul(st, RT_FFI_QUANT_W8A8_DYNAMIC, hasm, hw127, hs1, 0, 0, 1, 1, 1, RT_FFI_F32, &ho_sm) == RT_FFI_OK);
    float osm = 0.0f;
    CHECK(alien_ml_ffi_download(st, ho_sm, &osm, sizeof(osm), &nb) == RT_FFI_OK);
    CHECK(fabsf(osm - 127.0f * ldexpf(1.0f, -101)) <= 1e-35f);

    float a_sub[1] = { ldexpf(1.0f, -149) }, ws_big[1] = { ldexpf(1.0f, 100) };
    int8_t w1[1] = { 1 };
    uint64_t hasub = 0, hw1 = 0, hwsb = 0, ho_subd = 0;
    CHECK(alien_ml_ffi_upload(st, RT_FFI_F32, a_sub, 1, &hasub) == RT_FFI_OK);
    CHECK(alien_ml_ffi_upload(st, RT_FFI_U8, w1, 1, &hw1) == RT_FFI_OK);
    CHECK(alien_ml_ffi_upload(st, RT_FFI_F32, ws_big, 1, &hwsb) == RT_FFI_OK);
    CHECK(alien_ml_ffi_quant_matmul(st, RT_FFI_QUANT_W8A8_DYNAMIC, hasub, hw1, hwsb, 0, 0, 1, 1, 1, RT_FFI_F32, &ho_subd) == RT_FFI_OK);
    float osubd = 0.0f;
    CHECK(alien_ml_ffi_download(st, ho_subd, &osubd, sizeof(osubd), &nb) == RT_FFI_OK && osubd == ldexpf(1.0f, -49));
    /* R3-M3: subnormal 64u reconstructs cleanly to 64u * 2^100 = 2^-43 (not 127u!) */
    float a_sub64[1] = { ldexpf(64.0f, -149) };
    uint64_t hasub64 = 0, ho_sub64 = 0;
    CHECK(alien_ml_ffi_upload(st, RT_FFI_F32, a_sub64, 1, &hasub64) == RT_FFI_OK);
    CHECK(alien_ml_ffi_quant_matmul(st, RT_FFI_QUANT_W8A8_DYNAMIC, hasub64, hw1, hwsb, 0, 0, 1, 1, 1, RT_FFI_F32, &ho_sub64) == RT_FFI_OK);
    float osub64 = 0.0f;
    CHECK(alien_ml_ffi_download(st, ho_sub64, &osub64, sizeof(osub64), &nb) == RT_FFI_OK && osub64 == ldexpf(64.0f, -49));

    /* H3: mmap tensor rejected uniformly by FFI, standalone RPC, AND compiled plan */
    char mpath[] = "/tmp/test_qm_mmap_a_XXXXXX";
    int mfd = mkstemp(mpath);
    CHECK(mfd >= 0 && ftruncate(mfd, 12) == 0);
    close(mfd);
    char mcmd[256], mresp[256];
    snprintf(mcmd, sizeof(mcmd), "V1 4 TBE_MMAP_OPEN %s f32 3", mpath);
    rpc_ok(st, mcmd, mresp, sizeof(mresp));
    uint64_t hmmap = 0;
    CHECK(sscanf(mresp, "OK 4 %" SCNu64, &hmmap) == 1 && hmmap != 0);
    uint64_t hbad = 0;
    CHECK(alien_ml_ffi_quant_matmul(st, RT_FFI_QUANT_W8A16, hmmap, hwo, hs1, 0, 0, 1, 1, 3, RT_FFI_F32, &hbad) == RT_FFI_E_INVAL);
    snprintf(mcmd, sizeof(mcmd), "V1 5 QUANT_MATMUL w8a16 %" PRIu64 " %" PRIu64 " %" PRIu64 " none none 1 1 3 f32",
             hmmap, hwo, hs1);
    rpc_expect_err(st, mcmd, "ERR_INVALID_ARG");
    rpc_ok(st, "V1 6 PLAN_CREATE_INLINE INPUTS 3;OUTPUTS 1 0;NOPS 1;QUANT_MATMUL w8a16 p:0 p:1 p:2 none none 1 1 3 f32",
           mresp, sizeof(mresp));
    int64_t mpid = 0;
    CHECK(sscanf(mresp, "OK 6 %" SCNd64, &mpid) == 1 && mpid > 0);
    uint64_t mins[3] = { hmmap, hwo, hs1 }, mouts[1] = { 0 };
    int32_t mnout = 0;
    CHECK(alien_ml_ffi_plan_run(st, mpid, mins, 3, NULL, 0, mouts, 1, &mnout) != RT_FFI_OK);
    CHECK(alien_ml_ffi_free(st, hmmap) == RT_FFI_OK);
    unlink(mpath);

    /* Standard invalid-arg / stale / dtype checks */
    CHECK(alien_ml_ffi_quant_matmul(st, RT_FFI_QUANT_W8A16, hac, hwo, hs1, 0, 0, 1, 1, 3, RT_FFI_F32, NULL) == RT_FFI_E_INVAL);
    CHECK(alien_ml_ffi_quant_matmul(st, 99u, hac, hwo, hs1, 0, 0, 1, 1, 3, RT_FFI_F32, &hbad) == RT_FFI_E_INVAL);
    CHECK(alien_ml_ffi_quant_matmul(st, RT_FFI_QUANT_W8A16, hac, hwo, hs1, hs1, 0, 1, 1, 3, RT_FFI_F32, &hbad) == RT_FFI_E_INVAL);
    CHECK(alien_ml_ffi_quant_matmul(st, RT_FFI_QUANT_W8A8_STATIC, h2, h2, hts, 0, 0, 1, 1, 1, RT_FFI_F32, &hbad) == RT_FFI_E_INVAL);
    CHECK(alien_ml_ffi_quant_matmul(st, RT_FFI_QUANT_W8A8_STATIC, h2, h2, hts, hts, 0, 1, 1, 1, RT_FFI_F16, &hbad) == RT_FFI_E_DTYPE);
    CHECK(alien_ml_ffi_quant_matmul(st, RT_FFI_QUANT_W8A16, 999999u, hwo, hs1, 0, 0, 1, 1, 3, RT_FFI_F32, &hbad) == RT_FFI_E_STALE);
    CHECK(alien_ml_ffi_quant_matmul(st, RT_FFI_QUANT_W8A8_STATIC, h2, h2, hts, hts, 0, 1, 1, 131072, RT_FFI_F32, &hbad) == RT_FFI_E_INVAL);

    uint64_t hs[] = { hac, hwo, hs1, hoc, hafm, hw127a, hws128, hofm, hamid, hwmid, homid, h2, hts, ho_sub, hasm, hw127, ho_sm, hasub, hw1, hwsb, ho_subd, hasub64, ho_sub64 };
    for (size_t i = 0; i < sizeof(hs) / sizeof(hs[0]); ++i) CHECK(alien_ml_ffi_free(st, hs[i]) == RT_FFI_OK);
}

static void test_cpu_quant_matmul(void) {
    RtFfiState *st = alien_ml_ffi_gpu_create("cpu", -1, 2);
    CHECK(st != NULL && alien_ml_ffi_gpu_is_cuda(st) == 0);
    test_cpu_quant_modes(st);
    test_cpu_quant_edges_and_errors(st);
    int64_t live_h = -1, live_b = -1;
    CHECK(alien_ml_ffi_stats(st, &live_h, &live_b, NULL) == RT_FFI_OK && live_h == 0 && live_b == 0);
    CHECK(alien_ml_ffi_destroy(st) == RT_FFI_OK);
    printf("[PASS] CPU INT8 quant_matmul (W8A16, W8A8 static/dynamic, POP_QUANT_MATMUL, edges, errors)\n");
}

static void test_cpu_nccl_alltoall_local(void) {
    RtFfiState *st = alien_ml_ffi_gpu_create("cpu", -1, 2);
    CHECK(st != NULL);

    float src[8] = { 1.5f, -2.5f, 3.25f, 4.75f, -5.0f, 6.125f, 7.0f, -8.5f };
    float z[8] = { 0 };
    uint64_t hin = 0, hout = 0;
    CHECK(alien_ml_ffi_upload(st, RT_FFI_F32, src, 8, &hin) == RT_FFI_OK);
    CHECK(alien_ml_ffi_upload(st, RT_FFI_F32, z, 8, &hout) == RT_FFI_OK);

    CHECK(alien_ml_ffi_nccl_alltoall(st, RT_FFI_PG_LOCAL, hin, hout, 0, 0u) == RT_FFI_OK);
    float got[8] = { 0 };
    uint64_t nb = 0;
    CHECK(alien_ml_ffi_download(st, hout, got, sizeof(got), &nb) == RT_FFI_OK && nb == sizeof(got));
    for (int i = 0; i < 8; ++i) CHECK(got[i] == src[i]);

    CHECK(alien_ml_ffi_write(st, hout, z, sizeof(z)) == RT_FFI_OK);
    int64_t sp[1] = { 8 }, rp[1] = { 8 };
    CHECK(alien_ml_ffi_nccl_alltoallv(st, RT_FFI_PG_LOCAL, hin, hout, 1, sp, rp, 3,
                                      RT_FFI_ALLTOALL_FLAG_ASYNC) == RT_FFI_OK);
    CHECK(alien_ml_ffi_nccl_comm_wait(st, RT_FFI_PG_LOCAL, 3) == RT_FFI_OK);
    CHECK(alien_ml_ffi_nccl_comm_sync(st, RT_FFI_PG_LOCAL) == RT_FFI_OK);
    CHECK(alien_ml_ffi_download(st, hout, got, sizeof(got), &nb) == RT_FFI_OK);
    for (int i = 0; i < 8; ++i) CHECK(got[i] == src[i]);

    CHECK(alien_ml_ffi_nccl_alltoall(st, RT_FFI_PG_LOCAL, hin, hin, 0, 0u) == RT_FFI_E_INVAL);
    CHECK(alien_ml_ffi_nccl_alltoall(st, RT_FFI_PG_LOCAL, hin, hout, 8, 0u) == RT_FFI_E_INVAL);
    CHECK(alien_ml_ffi_nccl_alltoall(st, RT_FFI_PG_LOCAL, hin, hout, 0, 0x80u) == RT_FFI_E_INVAL);
    CHECK(alien_ml_ffi_nccl_alltoall(st, RT_FFI_PG_LOCAL, hin, hout, 0, RT_FFI_ALLTOALL_FLAG_WIRE_BF16) == RT_FFI_E_UNSUPPORTED);
    int64_t bad_sp[1] = { 7 }, sp2[2] = { 4, 4 };
    CHECK(alien_ml_ffi_nccl_alltoallv(st, RT_FFI_PG_LOCAL, hin, hout, 1, bad_sp, rp, 0, 0u) == RT_FFI_E_INVAL);
    CHECK(alien_ml_ffi_nccl_alltoallv(st, RT_FFI_PG_LOCAL, hin, hout, 2, sp2, sp2, 0, 0u) == RT_FFI_E_INVAL);
    CHECK(alien_ml_ffi_nccl_alltoallv(st, RT_FFI_PG_LOCAL, hin, hout, 1, NULL, rp, 0, 0u) == RT_FFI_E_INVAL);
    CHECK(alien_ml_ffi_nccl_comm_wait(st, RT_FFI_PG_LOCAL, -1) == RT_FFI_E_INVAL);

    char mpath[] = "/tmp/test_qm_mmap_XXXXXX";
    int mfd = mkstemp(mpath);
    CHECK(mfd >= 0 && ftruncate(mfd, 32) == 0);
    close(mfd);
    char mcmd[256], mresp[256];
    snprintf(mcmd, sizeof(mcmd), "V1 3 TBE_MMAP_OPEN %s f32 8", mpath);
    rpc_ok(st, mcmd, mresp, sizeof(mresp));
    uint64_t hmmap = 0;
    CHECK(sscanf(mresp, "OK 3 %" SCNu64, &hmmap) == 1 && hmmap != 0);
    CHECK(alien_ml_ffi_nccl_alltoall(st, RT_FFI_PG_LOCAL, hmmap, hout, 0, 0u) == RT_FFI_E_INVAL);
    CHECK(alien_ml_ffi_nccl_alltoall(st, RT_FFI_PG_LOCAL, hin, hmmap, 0, 0u) == RT_FFI_E_INVAL);
    CHECK(alien_ml_ffi_free(st, hmmap) == RT_FFI_OK);
    unlink(mpath);

    /* An external DLPack slot whose byte range wraps the address space is rejected at import
     * before any slot is created or any alltoall/kernel can touch it. */
    int64_t wshape[1] = { 2048 };
    RtDLManagedTensor wmt;
    memset(&wmt, 0, sizeof(wmt));
    wmt.dl_tensor.data = (void *)(uintptr_t)0xFFFFFFFFFFFFF000ULL;
    wmt.dl_tensor.device.device_type = RT_FFI_DEVICE_CPU;
    wmt.dl_tensor.ndim = 1;
    wmt.dl_tensor.dtype.code = 2;
    wmt.dl_tensor.dtype.bits = 32;
    wmt.dl_tensor.dtype.lanes = 1;
    wmt.dl_tensor.shape = wshape;
    uint64_t hwrap = 0;
    CHECK(alien_ml_dlpack_from_dlpack(st, &wmt, 0, &hwrap) == RT_FFI_E_INVAL && hwrap == 0);

    /* plan_run_ptrs rejects a wrapping input or output range, and one ending exactly at 2^64, before any op runs. */
    char presp[256];
    rpc_ok(st, "V1 9 PLAN_CREATE_INLINE INPUTS 1;OUTPUTS 1 1;NOPS 2;EW_BINARY add p:0 p:0;EW_BINARY add r:0 p:0",
           presp, sizeof(presp));
    int64_t pid = -1;
    CHECK(sscanf(presp, "OK 9 %" SCNd64, &pid) == 1 && pid >= 0);
    static float pin[64], pout[64];
    RtDlPtrArg pa_in = { (uint64_t)(uintptr_t)pin, 64, RT_FFI_F32, 0u };
    RtDlPtrArg pa_out = { (uint64_t)(uintptr_t)pout, 64, RT_FFI_F32, 0u };
    RtDlPtrArg pa_wrap = { 0xFFFFFFFFFFFFFFC0ULL, 64, RT_FFI_F32, 0u };
    RtDlPtrArg pa_end = { 0xFFFFFFFFFFFFFF00ULL, 64, RT_FFI_F32, 0u };
    CHECK(alien_ml_dlpack_plan_run_ptrs(st, pid, 0, 1, &pa_in, 1, &pa_out, 0u) == RT_FFI_OK);
    CHECK(alien_ml_dlpack_plan_run_ptrs(st, pid, 0, 1, &pa_wrap, 1, &pa_out, 0u) == RT_FFI_E_INVAL);
    CHECK(alien_ml_dlpack_plan_run_ptrs(st, pid, 0, 1, &pa_in, 1, &pa_wrap, 0u) == RT_FFI_E_INVAL);
    CHECK(alien_ml_dlpack_plan_run_ptrs(st, pid, 0, 1, &pa_end, 1, &pa_out, 0u) == RT_FFI_E_INVAL);
    CHECK(alien_ml_dlpack_plan_run_ptrs(st, pid, 0, 1, &pa_in, 1, &pa_end, 0u) == RT_FFI_E_INVAL);
    char pfree[64];
    snprintf(pfree, sizeof(pfree), "V1 10 PLAN_FREE %" PRId64, pid);
    rpc_ok(st, pfree, presp, sizeof(presp));

    CHECK(alien_ml_ffi_free(st, hin) == RT_FFI_OK);
    CHECK(alien_ml_ffi_free(st, hout) == RT_FFI_OK);
    CHECK(alien_ml_ffi_destroy(st) == RT_FFI_OK);
    printf("[PASS] CPU NCCL AllToAll / AllToAllv local pass-through & error paths\n");
}

static bool file_contains(const char *path, const char *needle) {
    FILE *f = fopen(path, "r");
    if (!f) return false;
    char line[512];
    bool found = false;
    while (fgets(line, sizeof(line), f)) {
        if (strstr(line, needle)) { found = true; break; }
    }
    fclose(f);
    return found;
}

static void test_mock_cuda_and_nccl(const char *mock_cuda, const char *mock_nccl, const char *nccl_log) {
    setenv("ALIEN_ML_ALLOW_MOCK", "1", 1);
    setenv("ALIEN_ML_CUDA_LIB", mock_cuda, 1);
    setenv("ALIEN_ML_NCCL_LIB", mock_nccl, 1);
    setenv("ALIEN_ML_MOCK_NCCL_LOG", nccl_log, 1);
    unlink(nccl_log);

    RtFfiState *st = alien_ml_ffi_gpu_create("cuda", 0, 2);
    CHECK(st != NULL && alien_ml_ffi_gpu_is_cuda(st) == 1);

    float a_f32[16] = { 0 };
    int8_t a_i8[16] = { 0 }, w_i8[32] = { 0 };
    float ws[8] = { 1, 1, 1, 1, 1, 1, 1, 1 }, as[4] = { 1, 1, 1, 1 }, bias[8] = { 0 };
    uint64_t ha = 0, ha2 = 0, haq = 0, hw = 0, hws = 0, has = 0, hbias = 0;
    CHECK(alien_ml_ffi_upload(st, RT_FFI_F32, a_f32, 16, &ha) == RT_FFI_OK);
    CHECK(alien_ml_ffi_upload(st, RT_FFI_F32, a_f32, 16, &ha2) == RT_FFI_OK);
    CHECK(alien_ml_ffi_upload(st, RT_FFI_U8, a_i8, 16, &haq) == RT_FFI_OK);
    CHECK(alien_ml_ffi_upload(st, RT_FFI_U8, w_i8, 32, &hw) == RT_FFI_OK);
    CHECK(alien_ml_ffi_upload(st, RT_FFI_F32, ws, 8, &hws) == RT_FFI_OK);
    CHECK(alien_ml_ffi_upload(st, RT_FFI_F32, as, 4, &has) == RT_FFI_OK);
    CHECK(alien_ml_ffi_upload(st, RT_FFI_F32, bias, 8, &hbias) == RT_FFI_OK);

    uint64_t ho1 = 0, ho2 = 0, ho3 = 0;
    CHECK(alien_ml_ffi_quant_matmul(st, RT_FFI_QUANT_W8A16, ha, hw, hws, 0, hbias, 4, 8, 4, RT_FFI_F32, &ho1) == RT_FFI_OK);
    CHECK(alien_ml_ffi_quant_matmul(st, RT_FFI_QUANT_W8A8_STATIC, haq, hw, hws, has, hbias, 4, 8, 4, RT_FFI_BF16, &ho2) == RT_FFI_OK);
    CHECK(alien_ml_ffi_quant_matmul(st, RT_FFI_QUANT_W8A8_DYNAMIC, ha, hw, hws, 0, 0, 4, 8, 4, RT_FFI_F32, &ho3) == RT_FFI_OK);

    /* Compiled CUDA plan op POP_QUANT_MATMUL (auto CUDA Graph capture + replay) */
    char presp_cu[256];
    rpc_ok(st,
           "V1 9 PLAN_CREATE_INLINE INPUTS 6;OUTPUTS 2 0 1;NOPS 2;"
           "QUANT_MATMUL w8a16 p:0 p:2 p:3 none p:5 4 8 4 f32;"
           "QUANT_MATMUL w8a8 p:1 p:2 p:3 p:4 p:5 4 8 4 bf16",
           presp_cu, sizeof(presp_cu));
    int64_t cu_pid = 0;
    CHECK(sscanf(presp_cu, "OK 9 %" SCNd64, &cu_pid) == 1 && cu_pid > 0);
    uint64_t cu_ins[6] = { ha, haq, hw, hws, has, hbias }, cu_outs[2] = { 0, 0 };
    int32_t cu_nout = 0;
    for (int iter = 0; iter < 3; ++iter) {
        CHECK(alien_ml_ffi_plan_run(st, cu_pid, cu_ins, 6, NULL, 0, cu_outs, 2, &cu_nout) == RT_FFI_OK && cu_nout == 2);
        CHECK(alien_ml_ffi_free(st, cu_outs[0]) == RT_FFI_OK && alien_ml_ffi_free(st, cu_outs[1]) == RT_FFI_OK);
    }

    /* Direct CUDA Graph capture: W8A16 + W8A8_STATIC succeed, W8A8_DYNAMIC / AllToAll refuse capture (H2) */
    CHECK(alien_ml_ffi_cgraph_begin(st) == RT_FFI_OK);
    uint64_t hc1 = 0, hc2 = 0, hc_dyn = 0;
    CHECK(alien_ml_ffi_quant_matmul(st, RT_FFI_QUANT_W8A16, ha, hw, hws, 0, hbias, 4, 8, 4, RT_FFI_F32, &hc1) == RT_FFI_OK);
    CHECK(alien_ml_ffi_quant_matmul(st, RT_FFI_QUANT_W8A8_STATIC, haq, hw, hws, has, 0, 4, 8, 4, RT_FFI_F32, &hc2) == RT_FFI_OK);
    int32_t gid = -1;
    CHECK(alien_ml_ffi_cgraph_end(st, &gid) == RT_FFI_OK && gid >= 0);
    CHECK(alien_ml_ffi_cgraph_launch_fast(st, gid) == RT_FFI_OK);
    CHECK(alien_ml_ffi_cuda_sync(st) == RT_FFI_OK && alien_ml_ffi_cgraph_free(st, gid) == RT_FFI_OK);

    CHECK(alien_ml_ffi_cgraph_begin(st) == RT_FFI_OK);
    CHECK(alien_ml_ffi_quant_matmul(st, RT_FFI_QUANT_W8A8_DYNAMIC, ha, hw, hws, 0, 0, 4, 8, 4, RT_FFI_F32, &hc_dyn) == RT_FFI_E_UNSUPPORTED);
    CHECK(alien_ml_ffi_cgraph_begin(st) == RT_FFI_OK);
    CHECK(alien_ml_ffi_nccl_alltoall(st, RT_FFI_PG_LOCAL, ha, ha2, 0, 0u) == RT_FFI_E_UNSUPPORTED);
    CHECK(alien_ml_ffi_cgraph_begin(st) == RT_FFI_OK);
    int64_t sp1[1] = { 16 };
    CHECK(alien_ml_ffi_nccl_alltoallv(st, RT_FFI_PG_LOCAL, ha, ha2, 1, sp1, sp1, 0, 0u) == RT_FFI_E_UNSUPPORTED);
    /* M8: PG_LOCAL rejects WIRE_BF16 on CUDA too */
    CHECK(alien_ml_ffi_nccl_alltoall(st, RT_FFI_PG_LOCAL, ha, ha2, 0, RT_FFI_ALLTOALL_FLAG_WIRE_BF16) == RT_FFI_E_UNSUPPORTED);

    /* Single-rank NCCL PG: tests async comm stream, events, and WIRE_BF16 kernel launch on comm stream (M16) */
    char resp[256];
    rpc_ok(st, "V1 10 DIST_INIT 0 0 1 nccl 127.0.0.1 19331 w33tok 5000", resp, sizeof(resp));
    float a_src[8] = { 10.0f, 20.0f, 30.0f, 40.0f, 50.0f, 60.0f, 70.0f, 80.0f }, a_dst[8] = { 0 };
    uint64_t hin = 0, hout = 0;
    CHECK(alien_ml_ffi_upload(st, RT_FFI_F32, a_src, 8, &hin) == RT_FFI_OK);
    CHECK(alien_ml_ffi_upload(st, RT_FFI_F32, a_dst, 8, &hout) == RT_FFI_OK);
    int64_t sp_w1[1] = { 8 };
    CHECK(alien_ml_ffi_nccl_alltoallv(st, 0, hin, hout, 1, sp_w1, sp_w1, 1, RT_FFI_ALLTOALL_FLAG_ASYNC) == RT_FFI_OK);
    CHECK(alien_ml_ffi_nccl_comm_wait(st, 0, 1) == RT_FFI_OK);
    CHECK(alien_ml_ffi_nccl_comm_sync(st, 0) == RT_FFI_OK);
    float got[8] = { 0 };
    uint64_t nb = 0;
    CHECK(alien_ml_ffi_download(st, hout, got, sizeof(got), &nb) == RT_FFI_OK && nb == sizeof(got));
    for (int i = 0; i < 8; ++i) CHECK(got[i] == a_src[i]);
    /* Exercise WIRE_BF16 on comm stream (verifies per-PG bf16_cast_mod + mock multi-stream launch) */
    CHECK(alien_ml_ffi_nccl_alltoallv(st, 0, hin, hout, 1, sp_w1, sp_w1, 2, RT_FFI_ALLTOALL_FLAG_WIRE_BF16) == RT_FFI_OK);
    CHECK(alien_ml_ffi_nccl_comm_sync(st, 0) == RT_FFI_OK);

    /* M16: second concurrent mock CUDA session can launch kernels and capture on its own stream */
    RtFfiState *st2 = alien_ml_ffi_gpu_create("cuda", 0, 1);
    CHECK(st2 != NULL);
    uint64_t h2a = 0, h2w = 0, h2s = 0, h2o = 0;
    CHECK(alien_ml_ffi_upload(st2, RT_FFI_F32, a_f32, 16, &h2a) == RT_FFI_OK);
    CHECK(alien_ml_ffi_upload(st2, RT_FFI_U8, w_i8, 32, &h2w) == RT_FFI_OK);
    CHECK(alien_ml_ffi_upload(st2, RT_FFI_F32, ws, 8, &h2s) == RT_FFI_OK);
    CHECK(alien_ml_ffi_quant_matmul(st2, RT_FFI_QUANT_W8A16, h2a, h2w, h2s, 0, 0, 4, 8, 4, RT_FFI_F32, &h2o) == RT_FFI_OK);
    CHECK(alien_ml_ffi_destroy(st2) == RT_FFI_OK);

    /* Wrapping CUDA external pointer ranges must be rejected by wrap_cuda and rebind_cuda. */
    uint64_t hwrap_cu = 0, hok_cu = 0;
    CHECK(alien_ml_dlpack_wrap_cuda(st, RT_FFI_F32, 0xFFFFFFFFFFFFF000ULL, 2048, &hwrap_cu) == RT_FFI_E_INVAL && hwrap_cu == 0);
    CHECK(alien_ml_dlpack_wrap_cuda(st, RT_FFI_F32, 0x100000ULL, 16, &hok_cu) == RT_FFI_OK && hok_cu != 0);
    CHECK(alien_ml_dlpack_rebind_cuda(st, hok_cu, 0xFFFFFFFFFFFFF000ULL, 2048) == RT_FFI_E_INVAL);
    CHECK(alien_ml_ffi_free(st, hok_cu) == RT_FFI_OK);

    rpc_ok(st, "V1 11 DIST_DESTROY 0", resp, sizeof(resp));
    CHECK(alien_ml_ffi_destroy(st) == RT_FFI_OK);

    /* Two-rank mock NCCL AllToAllv across two forked processes: verifies ncclGroupStart/Send/Recv/End */
    int port = 29330 + (int)(getpid() % 1000);
    fflush(NULL);
    pid_t pid = fork();
    CHECK(pid >= 0);
    if (pid == 0) {
        RtFfiState *cs = alien_ml_ffi_gpu_create("cuda", 0, 1);
        CHECK(cs != NULL);
        char cmd[256], cresp[256];
        snprintf(cmd, sizeof(cmd), "V1 20 DIST_INIT 1 1 2 nccl 127.0.0.1 %d w33p2p 5000", port);
        rpc_ok(cs, cmd, cresp, sizeof(cresp));
        float sb[6] = { 1, 2, 3, 4, 5, 6 }, rb[5] = { 0 };
        uint64_t h1 = 0, h2 = 0;
        CHECK(alien_ml_ffi_upload(cs, RT_FFI_F32, sb, 6, &h1) == RT_FFI_OK);
        CHECK(alien_ml_ffi_upload(cs, RT_FFI_F32, rb, 5, &h2) == RT_FFI_OK);
        int64_t ss[2] = { 4, 2 }, rs[2] = { 3, 2 };
        CHECK(alien_ml_ffi_nccl_alltoallv(cs, 1, h1, h2, 2, ss, rs, 2, 0u) == RT_FFI_OK);
        CHECK(alien_ml_ffi_nccl_comm_sync(cs, 1) == RT_FFI_OK);
        rpc_ok(cs, "V1 21 DIST_DESTROY 1", cresp, sizeof(cresp));
        CHECK(alien_ml_ffi_destroy(cs) == RT_FFI_OK);
        _exit(0);
    } else {
        RtFfiState *ps = alien_ml_ffi_gpu_create("cuda", 0, 1);
        CHECK(ps != NULL);
        char cmd[256], presp[256];
        snprintf(cmd, sizeof(cmd), "V1 30 DIST_INIT 1 0 2 nccl 127.0.0.1 %d w33p2p 5000", port);
        rpc_ok(ps, cmd, presp, sizeof(presp));
        float sb[5] = { 11, 22, 33, 44, 55 }, rb[6] = { 0 };
        uint64_t h1 = 0, h2 = 0;
        CHECK(alien_ml_ffi_upload(ps, RT_FFI_F32, sb, 5, &h1) == RT_FFI_OK);
        CHECK(alien_ml_ffi_upload(ps, RT_FFI_F32, rb, 6, &h2) == RT_FFI_OK);
        int64_t ss[2] = { 2, 3 }, rs[2] = { 2, 4 };
        CHECK(alien_ml_ffi_nccl_alltoallv(ps, 1, h1, h2, 2, ss, rs, 2, RT_FFI_ALLTOALL_FLAG_ASYNC) == RT_FFI_OK);
        CHECK(alien_ml_ffi_nccl_comm_wait(ps, 1, 2) == RT_FFI_OK);
        CHECK(alien_ml_ffi_nccl_comm_sync(ps, 1) == RT_FFI_OK);
        float got_r0[6] = { 0 };
        uint64_t nb0 = 0;
        CHECK(alien_ml_ffi_download(ps, h2, got_r0, sizeof(got_r0), &nb0) == RT_FFI_OK);
        CHECK(got_r0[0] == 11.0f && got_r0[1] == 22.0f);
        /* Verify remote peer 1 receive slice [2..6) was written at exact offset with peer-1 fill 0xA1 */
        const uint8_t *r0_bytes = (const uint8_t *)(&got_r0[2]);
        for (size_t bi = 0; bi < 4 * sizeof(float); ++bi) CHECK(r0_bytes[bi] == 0xA1u);
        rpc_ok(ps, "V1 31 DIST_DESTROY 1", presp, sizeof(presp));
        CHECK(alien_ml_ffi_destroy(ps) == RT_FFI_OK);
        int status = 0;
        CHECK(waitpid(pid, &status, 0) == pid && WIFEXITED(status) && WEXITSTATUS(status) == 0);
    }

    CHECK(file_contains(nccl_log, "ncclGroupStart"));
    CHECK(file_contains(nccl_log, "ncclSend count=3 datatype=7 peer=1"));
    CHECK(file_contains(nccl_log, "ncclRecv count=4 datatype=7 peer=1"));
    CHECK(file_contains(nccl_log, "ncclGroupEnd"));

    /* M1/R6-H1 + R6-H2 + R6-M2 regressions on mock CUDA/NCCL */
    RtFfiState *rs = alien_ml_ffi_gpu_create("cuda", 0, 1);
    CHECK(rs != NULL);
    char rresp[512];
    rpc_ok(rs, "V1 40 DIST_INIT 0 0 1 nccl 127.0.0.1 19950 r6tok 5000", rresp, sizeof(rresp));
    /* R6-H1: S1 & S2 wait on slot 0; unrelated S3 download succeeds without poisoning or polling slot 0 */
    rpc_ok(rs, "V1 41 STREAM_CREATE", rresp, sizeof(rresp));
    int s1_id = 0, s2_id = 0, s3_id = 0;
    CHECK(sscanf(rresp, "OK 41 %d", &s1_id) == 1);
    rpc_ok(rs, "V1 42 STREAM_CREATE", rresp, sizeof(rresp));
    CHECK(sscanf(rresp, "OK 42 %d", &s2_id) == 1);
    rpc_ok(rs, "V1 43 STREAM_CREATE", rresp, sizeof(rresp));
    CHECK(sscanf(rresp, "OK 43 %d", &s3_id) == 1);
    float r6_in[4] = { 1.0f, 2.0f, 3.0f, 4.0f }, r6_out[4] = { 0 };
    uint64_t hr6_in = 0, hr6_out = 0, hr6_other = 0;
    CHECK(alien_ml_ffi_upload(rs, RT_FFI_F32, r6_in, 4, &hr6_in) == RT_FFI_OK);
    CHECK(alien_ml_ffi_upload(rs, RT_FFI_F32, r6_out, 4, &hr6_out) == RT_FFI_OK);
    CHECK(alien_ml_ffi_upload(rs, RT_FFI_F32, r6_in, 4, &hr6_other) == RT_FFI_OK);
    CHECK(alien_ml_ffi_nccl_alltoall(rs, 0, hr6_in, hr6_out, 0, RT_FFI_ALLTOALL_FLAG_ASYNC) == RT_FFI_OK);
    char scmd[128];
    snprintf(scmd, sizeof(scmd), "V1 44 STREAM_SET %d", s1_id);
    rpc_ok(rs, scmd, rresp, sizeof(rresp));
    CHECK(alien_ml_ffi_nccl_comm_wait(rs, 0, 0) == RT_FFI_OK);
    snprintf(scmd, sizeof(scmd), "V1 45 STREAM_SET %d", s2_id);
    rpc_ok(rs, scmd, rresp, sizeof(rresp));
    CHECK(alien_ml_ffi_nccl_comm_wait(rs, 0, 0) == RT_FFI_OK);
    /* With cuEventQuery forced NOT_READY (and a per-run comm log), S3 MUST NOT poll slot 0, while S1 MUST! */
    char cu_log[512];
    snprintf(cu_log, sizeof(cu_log), "%s.cu", nccl_log);
    unlink(cu_log);
    setenv("ALIEN_ML_MOCK_CUDA_LOG", cu_log, 1);
    setenv("ALIEN_ML_MOCK_CUDA_EVENT_NOT_READY", "1", 1);
    snprintf(scmd, sizeof(scmd), "V1 46 STREAM_SET %d", s3_id);
    rpc_ok(rs, scmd, rresp, sizeof(rresp));
    float got_s3[4] = { 0 };
    uint64_t nb_s3 = 0;
    CHECK(alien_ml_ffi_download(rs, hr6_other, got_s3, sizeof(got_s3), &nb_s3) == RT_FFI_OK);
    CHECK(got_s3[0] == 1.0f && got_s3[3] == 4.0f);
    CHECK(!file_contains(cu_log, "cuEventQuery"));
    /* Now switch back to S1 (which waited BEFORE S2) with event ready: S1 MUST query slot 0! */
    unsetenv("ALIEN_ML_MOCK_CUDA_EVENT_NOT_READY");
    snprintf(scmd, sizeof(scmd), "V1 460 STREAM_SET %d", s1_id);
    rpc_ok(rs, scmd, rresp, sizeof(rresp));
    CHECK(alien_ml_ffi_download(rs, hr6_other, got_s3, sizeof(got_s3), &nb_s3) == RT_FFI_OK);
    CHECK(file_contains(cu_log, "cuEventQuery"));
    unsetenv("ALIEN_ML_MOCK_CUDA_LOG");
    unlink(cu_log);
    rpc_ok(rs, "V1 47 STREAM_SET -1", rresp, sizeof(rresp));
    CHECK(alien_ml_ffi_nccl_comm_sync(rs, 0) == RT_FFI_OK);

    /* R6-H2: caller-owned external capture + failing BATCH_RUN with recorded write does NOT poison session */
    void *mc_dl = dlopen(mock_cuda, RTLD_NOW);
    CHECK(mc_dl != NULL);
    typedef CUresult (*FnStreamCreate)(CUstream *, unsigned int);
    typedef CUresult (*FnStreamDestroy)(CUstream);
    typedef CUresult (*FnBeginCap)(CUstream, CUstreamCaptureMode);
    typedef CUresult (*FnEndCap)(CUstream, CUgraph *);
    typedef CUresult (*FnGraphDestroy)(CUgraph);
    FnStreamCreate fn_sc = (FnStreamCreate)(uintptr_t)dlsym(mc_dl, "cuStreamCreate");
    FnStreamDestroy fn_sd = (FnStreamDestroy)(uintptr_t)dlsym(mc_dl, "cuStreamDestroy_v2");
    FnBeginCap fn_bc = (FnBeginCap)(uintptr_t)dlsym(mc_dl, "cuStreamBeginCapture_v2");
    FnEndCap fn_ec = (FnEndCap)(uintptr_t)dlsym(mc_dl, "cuStreamEndCapture");
    FnGraphDestroy fn_gd = (FnGraphDestroy)(uintptr_t)dlsym(mc_dl, "cuGraphDestroy");
    CHECK(fn_sc && fn_sd && fn_bc && fn_ec && fn_gd);
    CUstream ext_stream = NULL;
    CHECK(fn_sc(&ext_stream, 1u) == CUDA_SUCCESS && ext_stream != NULL);
    CHECK(alien_ml_dlpack_set_stream(rs, (uint64_t)(uintptr_t)ext_stream) == RT_FFI_OK);
    int8_t rw1[4] = { 1, 1, 1, 1 };
    float rws1[1] = { 1.0f };
    uint64_t hrw1 = 0, hrws1 = 0;
    CHECK(alien_ml_ffi_upload(rs, RT_FFI_U8, rw1, 4, &hrw1) == RT_FFI_OK);
    CHECK(alien_ml_ffi_upload(rs, RT_FFI_F32, rws1, 1, &hrws1) == RT_FFI_OK);
    CHECK(fn_bc(ext_stream, (CUstreamCaptureMode)0) == CUDA_SUCCESS);
    char bcmd[512];
    snprintf(bcmd, sizeof(bcmd),
             "V1 48 BATCH_INLINE DONATE 0;OUTPUTS 1 1;NOPS 2;"
             "CUDA_COPY_STRIDED_INTO_F32 h:%llu h:%llu 1 0 4 1 0 1;"
             "QUANT_MATMUL w8a16 h:%llu h:%llu h:%llu none none 1 1 4 f32",
             (unsigned long long)hr6_in, (unsigned long long)hr6_out,
             (unsigned long long)hr6_in, (unsigned long long)hrw1, (unsigned long long)hrws1);
    uint64_t blen = 0;
    CHECK(alien_ml_ffi_rpc(rs, bcmd, strlen(bcmd), rresp, sizeof(rresp), &blen) == RT_FFI_OK);
    rresp[blen] = '\0';
    CHECK(strstr(rresp, "ERR_CAPTURE") != NULL && strstr(rresp, "ERR_SESSION_POISONED") == NULL);
    CUgraph ext_graph = NULL;
    CHECK(fn_ec(ext_stream, &ext_graph) == CUDA_SUCCESS);
    if (ext_graph) (void)fn_gd(ext_graph);
    CHECK(alien_ml_dlpack_set_stream(rs, RT_DLPACK_STREAM_RESTORE) == RT_FFI_OK);
    CHECK(fn_sd(ext_stream) == CUDA_SUCCESS);
    /* Session remains healthy (not poisoned) after external capture rejection */
    CHECK(alien_ml_ffi_download(rs, hr6_in, got_s3, sizeof(got_s3), &nb_s3) == RT_FFI_OK);
    rpc_ok(rs, "V1 49 DIST_DESTROY 0", rresp, sizeof(rresp));

    /* R6-M2: cuStreamIsCapturing driver fault poisons session (NOT misreported as ERR_CAPTURE) */
    setenv("ALIEN_ML_MOCK_CUDA_FAIL_CAP_QUERY", "1", 1);
    uint64_t hfault_out = 0;
    CHECK(alien_ml_ffi_quant_matmul(rs, RT_FFI_QUANT_W8A16, hr6_in, hrw1, hrws1, 0, 0, 1, 1, 4,
                                    RT_FFI_F32, &hfault_out) == RT_FFI_E_POISONED);
    CHECK(strstr(alien_ml_ffi_last_error(), "ERR_SESSION_POISONED") != NULL);
    unsetenv("ALIEN_ML_MOCK_CUDA_FAIL_CAP_QUERY");
    CHECK(alien_ml_ffi_destroy(rs) == RT_FFI_OK);
    /* TP4 serving runtime guards: L3_ARGMAX_SHARD/MERGE overlap+align, DIST_ALLREDUCE_SLICE partial overlap,
     * and EVENT_FREE mid-capture rejection without session poison. */
    {
        RtFfiState *ts = alien_ml_ffi_gpu_create("cuda", 0, 1);
        CHECK(ts != NULL);
        uint8_t *tbuf = (uint8_t *)calloc(1, 32768);
        CHECK(tbuf != NULL);
        uint64_t tb0 = ((uint64_t)(uintptr_t)tbuf + 255ULL) & ~255ULL;
        uint64_t tb1 = tb0 + 4096ULL, tb2 = tb0 + 8192ULL;
        uint64_t h_bf16 = 0, h_f32_same = 0, h_i32_same = 0, h_f32_u2 = 0;
        uint64_t h_f32_a = 0, h_f32_ov = 0, h_f32_disj = 0, h_i32_ok = 0;
        CHECK(alien_ml_dlpack_wrap_cuda(ts, RT_FFI_BF16, tb0, 128, &h_bf16) == RT_FFI_OK);
        CHECK(alien_ml_dlpack_wrap_cuda(ts, RT_FFI_F32,  tb0, 128, &h_f32_same) == RT_FFI_OK);
        CHECK(alien_ml_dlpack_wrap_cuda(ts, RT_FFI_I32,  tb0, 128, &h_i32_same) == RT_FFI_OK);
        CHECK(alien_ml_dlpack_wrap_cuda(ts, RT_FFI_F32,  tb1 + 2, 128, &h_f32_u2) == RT_FFI_E_INVAL && h_f32_u2 == 0);
        CHECK(alien_ml_dlpack_wrap_cuda(ts, RT_FFI_F32,  tb2, 64, &h_f32_a) == RT_FFI_OK);
        CHECK(alien_ml_dlpack_wrap_cuda(ts, RT_FFI_F32,  tb2 + 8, 64, &h_f32_ov) == RT_FFI_OK);
        CHECK(alien_ml_dlpack_wrap_cuda(ts, RT_FFI_F32,  tb2 + 1024, 64, &h_f32_disj) == RT_FFI_OK);
        CHECK(alien_ml_dlpack_wrap_cuda(ts, RT_FFI_I32,  tb2 + 2048, 64, &h_i32_ok) == RT_FFI_OK);
        char tcmd[256], tresp[512];
        uint64_t trlen = 0;
        /* L3_ARGMAX_SHARD overlap and off+V>2^24 rejected; disjoint aligned accepted */
        snprintf(tcmd, sizeof(tcmd), "V1 70 L3_ARGMAX_SHARD %llu %llu 1 16 0 0",
                 (unsigned long long)h_bf16, (unsigned long long)h_f32_same);
        CHECK(alien_ml_ffi_rpc(ts, tcmd, strlen(tcmd), tresp, sizeof(tresp), &trlen) == RT_FFI_OK);
        tresp[trlen] = '\0';
        CHECK(strstr(tresp, "ERR_INVALID_ARG") != NULL);
        snprintf(tcmd, sizeof(tcmd), "V1 71 L3_ARGMAX_SHARD %llu %llu 1 16 0 16777216",
                 (unsigned long long)h_bf16, (unsigned long long)h_f32_a);
        CHECK(alien_ml_ffi_rpc(ts, tcmd, strlen(tcmd), tresp, sizeof(tresp), &trlen) == RT_FFI_OK);
        tresp[trlen] = '\0';
        CHECK(strstr(tresp, "ERR_INVALID_ARG") != NULL);
        snprintf(tcmd, sizeof(tcmd), "V1 72 L3_ARGMAX_SHARD %llu %llu 1 16 0 0",
                 (unsigned long long)h_bf16, (unsigned long long)h_f32_a);
        rpc_ok(ts, tcmd, tresp, sizeof(tresp));
        /* L3_ARGMAX_MERGE overlap rejected; disjoint aligned accepted */
        snprintf(tcmd, sizeof(tcmd), "V1 73 L3_ARGMAX_MERGE %llu %llu 1 4",
                 (unsigned long long)h_f32_same, (unsigned long long)h_i32_same);
        CHECK(alien_ml_ffi_rpc(ts, tcmd, strlen(tcmd), tresp, sizeof(tresp), &trlen) == RT_FFI_OK);
        tresp[trlen] = '\0';
        CHECK(strstr(tresp, "ERR_INVALID_ARG") != NULL);
        snprintf(tcmd, sizeof(tcmd), "V1 74 L3_ARGMAX_MERGE %llu %llu 1 4",
                 (unsigned long long)h_f32_a, (unsigned long long)h_i32_ok);
        rpc_ok(ts, tcmd, tresp, sizeof(tresp));
        /* DIST_ALLREDUCE_SLICE partial overlap rejected; exact in-place and disjoint accepted */
        rpc_ok(ts, "V1 75 DIST_INIT 0 0 1 nccl 127.0.0.1 19956 tp4gtok 5000", tresp, sizeof(tresp));
        snprintf(tcmd, sizeof(tcmd), "V1 76 DIST_ALLREDUCE_SLICE 0 1 sum %llu %llu 0 16",
                 (unsigned long long)h_f32_a, (unsigned long long)h_f32_ov);
        CHECK(alien_ml_ffi_rpc(ts, tcmd, strlen(tcmd), tresp, sizeof(tresp), &trlen) == RT_FFI_OK);
        tresp[trlen] = '\0';
        CHECK(strstr(tresp, "ERR_INVALID_ARG") != NULL);
        snprintf(tcmd, sizeof(tcmd), "V1 77 DIST_ALLREDUCE_SLICE 0 2 sum %llu %llu 0 16",
                 (unsigned long long)h_f32_a, (unsigned long long)h_f32_a);
        rpc_ok(ts, tcmd, tresp, sizeof(tresp));
        snprintf(tcmd, sizeof(tcmd), "V1 78 DIST_ALLREDUCE_SLICE 0 3 sum %llu %llu 0 16",
                 (unsigned long long)h_f32_a, (unsigned long long)h_f32_disj);
        rpc_ok(ts, tcmd, tresp, sizeof(tresp));
        rpc_ok(ts, "V1 79 DIST_DESTROY 0", tresp, sizeof(tresp));
        /* EVENT_FREE mid-capture rejected cleanly without poisoning session; succeeds outside capture */
        rpc_ok(ts, "V1 80 EVENT_CREATE 2", tresp, sizeof(tresp));
        int ev_id = 0;
        CHECK(sscanf(tresp, "OK 80 %d", &ev_id) == 1 && ev_id >= 1);
        rpc_ok(ts, "V1 81 CGRAPH_BEGIN", tresp, sizeof(tresp));
        snprintf(tcmd, sizeof(tcmd), "V1 82 EVENT_FREE %d", ev_id);
        CHECK(alien_ml_ffi_rpc(ts, tcmd, strlen(tcmd), tresp, sizeof(tresp), &trlen) == RT_FFI_OK);
        tresp[trlen] = '\0';
        CHECK(strstr(tresp, "ERR_INVALID_ARG") != NULL && strstr(tresp, "ERR_SESSION_POISONED") == NULL);
        snprintf(tcmd, sizeof(tcmd), "V1 83 EVENT_FREE %d", ev_id);
        rpc_ok(ts, tcmd, tresp, sizeof(tresp));
        CHECK(alien_ml_ffi_destroy(ts) == RT_FFI_OK);
        free(tbuf);
    }

    dlclose(mc_dl);
    printf("[PASS] Mock CUDA + Mock NCCL quant_matmul (PTX + capture), TP4 guards & 2-rank grouped AllToAllv\n");
}

static int pick_free_tcp_port(bool prefer_v6_dual) {
    if (prefer_v6_dual) {
        int s = socket(AF_INET6, SOCK_STREAM, 0);
        if (s >= 0) {
            int zero = 0;
            (void)setsockopt(s, IPPROTO_IPV6, IPV6_V6ONLY, &zero, sizeof(zero));
            struct sockaddr_in6 a6;
            memset(&a6, 0, sizeof(a6));
            a6.sin6_family = AF_INET6;
            a6.sin6_addr = in6addr_any;
            a6.sin6_port = 0;
            if (bind(s, (struct sockaddr *)&a6, sizeof(a6)) == 0) {
                socklen_t al6 = sizeof(a6);
                if (getsockname(s, (struct sockaddr *)&a6, &al6) == 0) {
                    int p = (int)ntohs(a6.sin6_port);
                    close(s);
                    return p;
                }
            }
            close(s);
        }
    }
    int s = socket(AF_INET, SOCK_STREAM, 0);
    if (s < 0) return -1;
    struct sockaddr_in a;
    memset(&a, 0, sizeof(a));
    a.sin_family = AF_INET;
    a.sin_addr.s_addr = htonl(INADDR_LOOPBACK);
    a.sin_port = 0;
    if (bind(s, (struct sockaddr *)&a, sizeof(a)) != 0) { close(s); return -1; }
    socklen_t al = sizeof(a);
    if (getsockname(s, (struct sockaddr *)&a, &al) != 0) { close(s); return -1; }
    int p = (int)ntohs(a.sin_port);
    close(s);
    return p;
}

static bool host_has_ipv6_loopback(void) {
    int s = socket(AF_INET6, SOCK_STREAM, 0);
    if (s < 0) return false;
    struct sockaddr_in6 a;
    memset(&a, 0, sizeof(a));
    a.sin6_family = AF_INET6;
    a.sin6_addr = in6addr_loopback;
    a.sin6_port = 0;
    bool ok = (bind(s, (struct sockaddr *)&a, sizeof(a)) == 0);
    close(s);
    return ok;
}

static void run_tcp_rendezvous_pair(const char *listen_host, const char *connect_host,
                                    const char *tok, bool prefer_v6_dual) {
    int port = pick_free_tcp_port(prefer_v6_dual);
    CHECK(port > 0);
    fflush(stdout);
    fflush(stderr);
    pid_t pid = fork();
    CHECK(pid >= 0);
    if (pid == 0) {
        RtFfiState *cs = alien_ml_ffi_create("cpu", 1);
        CHECK(cs != NULL);
        char cmd[256], resp[256];
        snprintf(cmd, sizeof(cmd), "V1 1 DIST_INIT 0 1 2 tcp %s %d %s 5000", connect_host, port, tok);
        rpc_ok(cs, cmd, resp, sizeof(resp));
        float x[4] = { 2.5f, 3.5f, 4.5f, 5.5f };
        uint64_t hx = 0;
        CHECK(alien_ml_ffi_upload(cs, RT_FFI_F32, x, 4, &hx) == RT_FFI_OK);
        snprintf(cmd, sizeof(cmd), "V1 2 DIST_ALLREDUCE 0 1 sum %llu %llu",
                 (unsigned long long)hx, (unsigned long long)hx);
        rpc_ok(cs, cmd, resp, sizeof(resp));
        float got[4] = { 0 };
        uint64_t nb = 0;
        CHECK(alien_ml_ffi_download(cs, hx, got, sizeof(got), &nb) == RT_FFI_OK);
        CHECK(fabsf(got[0] - 4.0f) < 1e-5f && fabsf(got[3] - 10.0f) < 1e-5f);
        rpc_ok(cs, "V1 3 DIST_DESTROY 0", resp, sizeof(resp));
        CHECK(alien_ml_ffi_destroy(cs) == RT_FFI_OK);
        _exit(0);
    }
    RtFfiState *ps = alien_ml_ffi_create("cpu", 1);
    CHECK(ps != NULL);
    char cmd[256], resp[256];
    snprintf(cmd, sizeof(cmd), "V1 1 DIST_INIT 0 0 2 tcp %s %d %s 5000", listen_host, port, tok);
    rpc_ok(ps, cmd, resp, sizeof(resp));
    float x[4] = { 1.5f, 2.5f, 3.5f, 4.5f };
    uint64_t hx = 0;
    CHECK(alien_ml_ffi_upload(ps, RT_FFI_F32, x, 4, &hx) == RT_FFI_OK);
    snprintf(cmd, sizeof(cmd), "V1 2 DIST_ALLREDUCE 0 1 sum %llu %llu",
             (unsigned long long)hx, (unsigned long long)hx);
    rpc_ok(ps, cmd, resp, sizeof(resp));
    float got[4] = { 0 };
    uint64_t nb = 0;
    CHECK(alien_ml_ffi_download(ps, hx, got, sizeof(got), &nb) == RT_FFI_OK);
    CHECK(fabsf(got[0] - 4.0f) < 1e-5f && fabsf(got[3] - 10.0f) < 1e-5f);
    rpc_ok(ps, "V1 3 DIST_DESTROY 0", resp, sizeof(resp));
    CHECK(alien_ml_ffi_destroy(ps) == RT_FFI_OK);
    int wstatus = 0;
    CHECK(waitpid(pid, &wstatus, 0) == pid && WIFEXITED(wstatus) && WEXITSTATUS(wstatus) == 0);
}

static void test_cpu_dist_dualstack_tcp(void) {
    bool has_v6 = host_has_ipv6_loopback();
    /* Positive 2-rank TCP bootstrap + AllReduce across IPv4, DNS localhost, IPv6, bracketed IPv6, and dual-stack "::" */
    run_tcp_rendezvous_pair("127.0.0.1", "127.0.0.1", "ds_v4", false);
    run_tcp_rendezvous_pair("localhost", "localhost", "ds_dns", has_v6);
    if (has_v6) {
        run_tcp_rendezvous_pair("::1", "::1", "ds_v6", true);
        run_tcp_rendezvous_pair("[::1]", "[::1]", "ds_v6b", true);
        run_tcp_rendezvous_pair("::", "::1", "ds_any6", true);
        run_tcp_rendezvous_pair("::", "127.0.0.1", "ds_any4", true);
    }

    /* Security / negative guards: malformed bracketed hosts, wildcard connect, and EADDRINUSE fail closed */
    RtFfiState *st = alien_ml_ffi_create("cpu", 1);
    CHECK(st != NULL);
    char resp[256];
    uint64_t rlen = 0;
    const char *bad_cmds[] = {
        "V1 10 DIST_INIT 0 0 2 tcp [::1 29991 badtok 500",
        "V1 11 DIST_INIT 0 0 2 tcp [] 29992 badtok 500",
        "V1 12 DIST_INIT 0 0 2 tcp [127.0.0.1] 29993 badtok 500",
        "V1 13 DIST_INIT 0 1 2 tcp :: 29994 badtok 500",
        "V1 14 DIST_INIT 0 1 2 tcp * 29995 badtok 500",
        "V1 15 DIST_INIT 0 1 2 tcp ::0 29996 badtok 500",
        "V1 16 DIST_INIT 0 1 2 tcp [::0] 29997 badtok 500",
        "V1 17 DIST_INIT 0 1 2 tcp 0:0:0:0:0:0:0:0 29998 badtok 500",
        "V1 18 DIST_INIT 0 1 2 tcp [not:an:ip] 29999 badtok 500",
        "V1 19 DIST_INIT 0 0 2 tcp [not:an:ip] 29999 badtok 500",
        "V1 23 DIST_INIT 0 1 2 tcp ::ffff:0.0.0.0 29989 badtok 500",
        "V1 24 DIST_INIT 0 1 2 tcp [::ffff:0.0.0.0] 29989 badtok 500",
        "V1 25 DIST_INIT 0 1 2 tcp 0 29989 badtok 500",
        "V1 26 DIST_INIT 0 1 2 tcp 0x0 29989 badtok 500",
        "V1 27 DIST_INIT 0 1 2 tcp 00.0.0.0 29989 badtok 500",
        "V1 28 DIST_INIT 0 1 2 tcp ::%1 29989 badtok 500",
    };
    for (size_t i = 0; i < sizeof(bad_cmds) / sizeof(bad_cmds[0]); ++i) {
        CHECK(alien_ml_ffi_rpc(st, bad_cmds[i], strlen(bad_cmds[i]), resp, sizeof(resp), &rlen) == RT_FFI_OK);
        CHECK(rlen < sizeof(resp));
        resp[rlen] = '\0';
        CHECK(strstr(resp, "ERR_IO") != NULL);
    }

    /* Hold a bound 127.0.0.1 listening socket: DIST_INIT on 127.0.0.1:<busy_port> MUST return ERR_IO,
     * and NO wildcard spelling (IPv4-mapped, inet_aton octal/hex/short, scoped ::%1) may dial loopback. */
    int busy = socket(AF_INET, SOCK_STREAM, 0);
    CHECK(busy >= 0);
    struct sockaddr_in ba;
    memset(&ba, 0, sizeof(ba));
    ba.sin_family = AF_INET;
    ba.sin_addr.s_addr = htonl(INADDR_LOOPBACK);
    ba.sin_port = 0;
    CHECK(bind(busy, (struct sockaddr *)&ba, sizeof(ba)) == 0 && listen(busy, 16) == 0);
    socklen_t bal = sizeof(ba);
    CHECK(getsockname(busy, (struct sockaddr *)&ba, &bal) == 0);
    int busy_port = (int)ntohs(ba.sin_port);
    CHECK(fcntl(busy, F_SETFL, fcntl(busy, F_GETFL, 0) | O_NONBLOCK) == 0);
    int busy6 = -1;
    if (has_v6) {
        busy6 = socket(AF_INET6, SOCK_STREAM, 0);
        if (busy6 >= 0) {
            int one = 1;
            (void)setsockopt(busy6, IPPROTO_IPV6, IPV6_V6ONLY, &one, sizeof(one));
            struct sockaddr_in6 lb6;
            memset(&lb6, 0, sizeof(lb6));
            lb6.sin6_family = AF_INET6;
            lb6.sin6_addr = in6addr_loopback;
            lb6.sin6_port = htons((uint16_t)busy_port);
            if (bind(busy6, (struct sockaddr *)&lb6, sizeof(lb6)) == 0 && listen(busy6, 16) == 0) {
                CHECK(fcntl(busy6, F_SETFL, fcntl(busy6, F_GETFL, 0) | O_NONBLOCK) == 0);
            } else {
                close(busy6);
                busy6 = -1;
            }
        }
    }
    char cmd[256];
    snprintf(cmd, sizeof(cmd), "V1 15 DIST_INIT 0 0 2 tcp 127.0.0.1 %d busytok 500", busy_port);
    CHECK(alien_ml_ffi_rpc(st, cmd, strlen(cmd), resp, sizeof(resp), &rlen) == RT_FFI_OK);
    CHECK(rlen < sizeof(resp));
    resp[rlen] = '\0';
    CHECK(strstr(resp, "ERR_IO") != NULL);
    const char *wild_connect_hosts[] = {
        "0.0.0.0", "*", "::", "[::]", "::0", "[::0]", "0:0:0:0:0:0:0:0", "::0.0.0.0",
        "::ffff:0.0.0.0", "[::ffff:0.0.0.0]", "::ffff:0:0", "[::ffff:0:0]",
        "0", "0.0", "0.0.0", "0x0", "00.0.0.0", "000.000.000.000", "0x00000000",
        "::%1", "::%lo", "[::%lo]",
    };
    for (size_t i = 0; i < sizeof(wild_connect_hosts) / sizeof(wild_connect_hosts[0]); ++i) {
        snprintf(cmd, sizeof(cmd), "V1 %zu DIST_INIT 0 1 2 tcp %s %d wildtok 500",
                 40 + i, wild_connect_hosts[i], busy_port);
        CHECK(alien_ml_ffi_rpc(st, cmd, strlen(cmd), resp, sizeof(resp), &rlen) == RT_FFI_OK);
        CHECK(rlen < sizeof(resp));
        resp[rlen] = '\0';
        CHECK(strstr(resp, "ERR_IO") != NULL);
        int c4 = accept(busy, NULL, NULL);
        if (c4 >= 0) close(c4);
        CHECK(c4 < 0);
        if (busy6 >= 0) {
            int c6 = accept(busy6, NULL, NULL);
            if (c6 >= 0) close(c6);
            CHECK(c6 < 0);
        }
    }
    if (busy6 >= 0) close(busy6);
    close(busy);

    /* Hold an IPv6-only [::]:P socket: BOTH "*" and "::" wildcards MUST fail closed with ERR_IO (no silent IPv4 downgrade) */
    if (has_v6) {
        int bv6 = socket(AF_INET6, SOCK_STREAM, 0);
        CHECK(bv6 >= 0);
        int one = 1;
        CHECK(setsockopt(bv6, IPPROTO_IPV6, IPV6_V6ONLY, &one, sizeof(one)) == 0);
        struct sockaddr_in6 ba6;
        memset(&ba6, 0, sizeof(ba6));
        ba6.sin6_family = AF_INET6;
        ba6.sin6_addr = in6addr_any;
        ba6.sin6_port = 0;
        CHECK(bind(bv6, (struct sockaddr *)&ba6, sizeof(ba6)) == 0 && listen(bv6, 1) == 0);
        socklen_t bal6 = sizeof(ba6);
        CHECK(getsockname(bv6, (struct sockaddr *)&ba6, &bal6) == 0);
        int bv6_port = (int)ntohs(ba6.sin6_port);
        const char *wild_hosts[3] = { "*", "::", "[::0]" };
        for (int i = 0; i < 3; ++i) {
            snprintf(cmd, sizeof(cmd), "V1 %d DIST_INIT 0 0 2 tcp %s %d busyv6 500", 20 + i, wild_hosts[i], bv6_port);
            CHECK(alien_ml_ffi_rpc(st, cmd, strlen(cmd), resp, sizeof(resp), &rlen) == RT_FFI_OK);
            CHECK(rlen < sizeof(resp));
            resp[rlen] = '\0';
            CHECK(strstr(resp, "ERR_IO") != NULL);
        }
        close(bv6);
    }

    CHECK(alien_ml_ffi_destroy(st) == RT_FFI_OK);
    printf("[PASS] Dual-stack IPv6/IPv4/DNS TCP bootstrap (::1, [::1], localhost, 127.0.0.1, :: dual-stack, wildcard EADDRINUSE & negative guards)\n");
}

int main(int argc, char **argv) {
    test_cpu_quant_matmul();
    test_cpu_nccl_alltoall_local();
    test_cpu_dist_dualstack_tcp();
    if (argc >= 4) {
        test_mock_cuda_and_nccl(argv[1], argv[2], argv[3]);
    }
    printf("ALL_QUANT_DIST_TESTS_PASSED\n");
    return 0;
}
