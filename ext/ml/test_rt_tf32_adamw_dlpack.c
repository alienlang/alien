/* Live CUDA FFI + DLPack regression test for W16-L5 Round-2 adversarial findings:
 *   HIGH-1: DLPack graph capture flushes ADAMW_MULTI_STEP descriptors before first cuGraphLaunch.
 *   HIGH-2: Eager (NO_CGRAPH) POP_ADAMW_MULTI never overwrites a live captured graph's op->dscratch.
 *   MED-1:  DLPack capture records pl->cg_tf32 so SET_TF32 1 replays instead of recapturing.
 *   MED-2:  Standalone ADAMW_MULTI_STEP accepts K=1 (15 tokens).
 *   MED-3:  16-byte CUDA buffer alignment check on base+4 fails closed without poisoning session.
 *   MED-4:  RT_DLPACK_RUN_CG_PATCH and RT_FFI_PLAN_CG_PATCH keep cg_patch_enable=0 for p: ADAMW_MULTI.
 *   LOW:    SET_PLAN_CGRAPH 0 is respected by DLPack auto-graph enablement.
 *
 * Build & run against libalien_ml_rt.so:
 *   gcc -std=c11 -O2 -Wall -Wextra -Werror ext/ml/test_rt_tf32_adamw_dlpack.c \
 *       -L<dir> -lalien_ml_rt -Wl,-rpath,<dir> -lm -o test_rt_tf32_adamw_dlpack
 */
#include <math.h>
#include <stdbool.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#include "rt_dlpack.h"

#define CHECK(cond, ...) do {                                                   \
    if (!(cond)) {                                                              \
        fprintf(stderr, "FAIL %s:%d: ", __FILE__, __LINE__);                    \
        fprintf(stderr, __VA_ARGS__);                                           \
        fprintf(stderr, " (last_error=%s)\n", alien_ml_ffi_last_error());       \
        exit(1);                                                                \
    }                                                                           \
} while (0)

static void rpc_expect_ok(RtFfiState *st, const char *cmd, char *out, size_t cap) {
    uint64_t olen = 0;
    int32_t rc = alien_ml_ffi_rpc(st, cmd, (uint64_t)strlen(cmd), out, (uint64_t)cap, &olen);
    CHECK(rc == RT_FFI_OK, "rpc rc=%d for '%s'", rc, cmd);
    if (olen < cap) out[olen] = '\0'; else out[cap - 1] = '\0';
    CHECK(strncmp(out, "OK ", 3) == 0, "expected OK for '%s', got '%s'", cmd, out);
}

static void rpc_expect_err(RtFfiState *st, const char *cmd, const char *want_code, char *out, size_t cap) {
    uint64_t olen = 0;
    int32_t rc = alien_ml_ffi_rpc(st, cmd, (uint64_t)strlen(cmd), out, (uint64_t)cap, &olen);
    CHECK(rc == RT_FFI_OK, "rpc rc=%d for '%s'", rc, cmd);
    if (olen < cap) out[olen] = '\0'; else out[cap - 1] = '\0';
    CHECK(strncmp(out, "ERR ", 4) == 0 && strstr(out, want_code) != NULL,
          "expected ERR %s for '%s', got '%s'", want_code, cmd, out);
}

static uint64_t parse_u64_after_ok(const char *resp) {
    /* Format: "OK <req_id> <val>" */
    const char *p = strchr(resp, ' ');
    CHECK(p != NULL, "bad OK resp '%s'", resp);
    p = strchr(p + 1, ' ');
    CHECK(p != NULL, "missing payload in '%s'", resp);
    return strtoull(p + 1, NULL, 10);
}

static int64_t parse_plan_id(const char *resp) {
    const char *p = strstr(resp, "plan_id=");
    if (p) return strtoll(p + 8, NULL, 10);
    return (int64_t)parse_u64_after_ok(resp);
}

static void ref_adamw_step(float *p, float *m, float *v, const float *g, int n,
                           double lr, double b1, double b2, double eps, double wd,
                           double *b1p, double *b2p) {
    *b1p *= b1;
    *b2p *= b2;
    float step_size = (float)(-(lr / (1.0 - *b1p)));
    float bc2s = (float)sqrt(1.0 - *b2p);
    float omb1 = (float)(1.0 - b1);
    float omb2 = (float)(1.0 - b2);
    float b2f = (float)b2;
    float epsf = (float)eps;
    float wd_fac = (float)(1.0 - lr * wd);
    for (int i = 0; i < n; ++i) {
        float pi = p[i] * wd_fac;
        float gi = g[i];
        float mi = fmaf(omb1, gi - m[i], m[i]);
        float vi = fmaf(omb2, gi * gi, v[i] * b2f);
        float denom = sqrtf(vi) / bc2s + epsf;
        pi = fmaf(step_size, mi / denom, pi);
        p[i] = pi; m[i] = mi; v[i] = vi;
    }
}

static float max_abs_diff(const float *a, const float *b, int n) {
    float md = 0.0f;
    for (int i = 0; i < n; ++i) {
        float d = fabsf(a[i] - b[i]);
        if (d > md) md = d;
    }
    return md;
}

static uint64_t upload_f32(RtFfiState *st, const float *buf, int64_t n) {
    uint64_t h = 0;
    CHECK(alien_ml_ffi_upload_f32(st, buf, n, &h) == RT_FFI_OK && h != 0, "upload_f32 failed");
    return h;
}

static void download_f32(RtFfiState *st, uint64_t h, float *buf, int64_t n) {
    int64_t got = 0;
    CHECK(alien_ml_ffi_download_f32(st, h, buf, n, &got) == RT_FFI_OK && got == n, "download_f32 failed");
}

static uint64_t dev_ptr_of(RtFfiState *st, uint64_t h) {
    RtFfiTensorView tv;
    memset(&tv, 0, sizeof(tv));
    CHECK(alien_ml_ffi_tensor_view(st, h, &tv) == RT_FFI_OK && tv.dev_ptr != 0, "tensor_view failed");
    return tv.dev_ptr;
}

static uint64_t free_h(RtFfiState *st, uint64_t h) {
    if (h) CHECK(alien_ml_ffi_free(st, h) == RT_FFI_OK, "free failed for handle %llu", (unsigned long long)h);
    return 0;
}

int main(void) {
    RtFfiState *st = alien_ml_ffi_create("cuda", 2);
    if (!st) {
        printf("[SKIP] test_rt_tf32_adamw_dlpack: CUDA unavailable (%s)\n", alien_ml_ffi_last_error());
        return 0;
    }

    char resp[4096];
    char cmd[4096];
    const int N = 256;
    float p0[256], g0[256], g1[256], zeros[256], out_p[256];
    float ref_p[256], ref_m[256], ref_v[256];
    for (int i = 0; i < N; ++i) {
        p0[i] = 0.05f * (float)((i % 19) - 9);
        g0[i] = 0.02f * (float)((i % 13) - 6) + 0.01f;
        g1[i] = -0.015f * (float)((i % 11) - 5) + 0.02f;
        zeros[i] = 0.0f;
    }

    /* --------------------------------------------------------------------
     * Test 1 (HIGH-1 + HIGH-2): DLPack capture flushes ADAMW_MULTI descs
     * AND eager NO_CGRAPH does not corrupt live captured op->dscratch.
     * Plan: r:0 = ADD p:0 p:0 (so r:0 lives in graph scratch on capture,
     * and fresh cu_pool memory on eager), r:1 = ADAMW_MULTI_STEP consuming r:0.
     * -------------------------------------------------------------------- */
    {
        rpc_expect_ok(st, "V1 1 SET_PLAN_CGRAPH 1", resp, sizeof(resp));
        rpc_expect_ok(st, "V1 2 OPTIM_STATE_NEW 1.0 2.0 0.5 2000", resp, sizeof(resp));
        uint64_t h_st = parse_u64_after_ok(resp);
        uint64_t h_p = upload_f32(st, p0, N);
        uint64_t h_m = upload_f32(st, zeros, N);
        uint64_t h_v = upload_f32(st, zeros, N);
        uint64_t h_in = upload_f32(st, g0, N);
        uint64_t h_out = 0;
        uint32_t u0 = 99u;
        CHECK(alien_ml_ffi_upload(st, RT_FFI_U32, &u0, 1, &h_out) == RT_FFI_OK, "upload u32 out failed");

        snprintf(cmd, sizeof(cmd),
                 "V1 3 PLAN_CREATE_INLINE INPUTS 1;OUTPUTS 1 1;NOPS 2;EW_BINARY add p:0 p:0;"
                 "ADAMW_MULTI_STEP h:%llu 0.01 0.9 0.999 1e-8 0.01 4 1 h:%llu r:0 h:%llu h:%llu",
                 (unsigned long long)h_st, (unsigned long long)h_p,
                 (unsigned long long)h_m, (unsigned long long)h_v);
        rpc_expect_ok(st, cmd, resp, sizeof(resp));
        int64_t pid = parse_plan_id(resp);

        RtDlPtrArg in_arg = { dev_ptr_of(st, h_in), N, RT_FFI_F32, 0u };
        RtDlPtrArg out_arg = { dev_ptr_of(st, h_out), 1, RT_FFI_U32, 0u };

        memcpy(ref_p, p0, sizeof(p0));
        memset(ref_m, 0, sizeof(ref_m));
        memset(ref_v, 0, sizeof(ref_v));
        double b1p = 1.0, b2p = 1.0;
        float g_eff[256];
        for (int i = 0; i < N; ++i) g_eff[i] = 2.0f * g0[i];

        /* 3 captured steps (1 capture + 2 replays). */
        for (int s = 0; s < 3; ++s) {
            CHECK(alien_ml_dlpack_plan_run_ptrs(st, pid, 0, 1, &in_arg, 1, &out_arg, 0u) == RT_FFI_OK,
                  "HIGH-1 DLPack step %d failed", s);
            ref_adamw_step(ref_p, ref_m, ref_v, g_eff, N, 0.01, 0.9, 0.999, 1e-8, 0.01, &b1p, &b2p);
        }
        RtDlPlanStats ps;
        CHECK(alien_ml_dlpack_plan_stats(st, pid, &ps) == RT_FFI_OK, "plan_stats failed");
        CHECK(ps.cg_captures == 1 && ps.cg_replays == 2,
              "HIGH-1 expected captures=1 replays=2, got %llu/%llu",
              (unsigned long long)ps.cg_captures, (unsigned long long)ps.cg_replays);
        download_f32(st, h_p, out_p, N);
        float d1 = max_abs_diff(out_p, ref_p, N);
        CHECK(d1 < 1e-6f, "HIGH-1 P diverged after 3 DLPack graph steps: max_diff=%g", d1);

        /* 2 eager NO_CGRAPH steps (with different input pointer/values so cu_pool addr differs). */
        uint64_t h_in2 = upload_f32(st, g1, N);
        RtDlPtrArg in_arg2 = { dev_ptr_of(st, h_in2), N, RT_FFI_F32, 0u };
        float g_eff2[256];
        for (int i = 0; i < N; ++i) g_eff2[i] = 2.0f * g1[i];
        for (int s = 0; s < 2; ++s) {
            CHECK(alien_ml_dlpack_plan_run_ptrs(st, pid, 0, 1, &in_arg2, 1, &out_arg, RT_DLPACK_RUN_NO_CGRAPH) == RT_FFI_OK,
                  "HIGH-2 eager step %d failed", s);
            ref_adamw_step(ref_p, ref_m, ref_v, g_eff2, N, 0.01, 0.9, 0.999, 1e-8, 0.01, &b1p, &b2p);
        }
        /* 2 more captured replays against original graph (must NOT have been overwritten by eager!). */
        for (int s = 0; s < 2; ++s) {
            CHECK(alien_ml_dlpack_plan_run_ptrs(st, pid, 0, 1, &in_arg, 1, &out_arg, 0u) == RT_FFI_OK,
                  "HIGH-2 post-eager replay %d failed", s);
            ref_adamw_step(ref_p, ref_m, ref_v, g_eff, N, 0.01, 0.9, 0.999, 1e-8, 0.01, &b1p, &b2p);
        }
        CHECK(alien_ml_dlpack_plan_stats(st, pid, &ps) == RT_FFI_OK, "plan_stats 2 failed");
        CHECK(ps.cg_captures == 1 && ps.cg_replays == 4,
              "HIGH-2 expected captures=1 replays=4, got %llu/%llu",
              (unsigned long long)ps.cg_captures, (unsigned long long)ps.cg_replays);
        download_f32(st, h_p, out_p, N);
        float d2 = max_abs_diff(out_p, ref_p, N);
        CHECK(d2 < 1e-6f, "HIGH-2 P diverged after capture+eager+replay: max_diff=%g", d2);

        snprintf(cmd, sizeof(cmd), "V1 4 PLAN_FREE %lld", (long long)pid);
        rpc_expect_ok(st, cmd, resp, sizeof(resp));
        free_h(st, h_in2); free_h(st, h_out); free_h(st, h_in);
        free_h(st, h_v); free_h(st, h_m); free_h(st, h_p); free_h(st, h_st);
        printf("[PASS] HIGH-1 + HIGH-2: DLPack ADAMW_MULTI flush (diff=%g) + eager isolation (diff=%g, caps=1, replays=4)\n",
               d1, d2);
    }

    /* --------------------------------------------------------------------
     * Test 2 (MED-1): DLPack capture sets pl->cg_tf32 under SET_TF32 1
     * so subsequent runs replay instead of recapturing, and toggling
     * SET_TF32 0 forces a recapture.
     * -------------------------------------------------------------------- */
    {
        rpc_expect_ok(st, "V1 10 SET_TF32 1", resp, sizeof(resp));
        rpc_expect_ok(st, "V1 11 SET_PLAN_CGRAPH 1", resp, sizeof(resp));
        const int M = 64;
        float a_buf[64 * 64], b_buf[64 * 64], c_buf[64 * 64];
        for (int i = 0; i < M * M; ++i) { a_buf[i] = 1.0f; b_buf[i] = 1.0f; c_buf[i] = 0.0f; }
        uint64_t h_a = upload_f32(st, a_buf, M * M);
        uint64_t h_b = upload_f32(st, b_buf, M * M);
        uint64_t h_c = upload_f32(st, c_buf, M * M);

        rpc_expect_ok(st, "V1 12 PLAN_CREATE_INLINE INPUTS 2;OUTPUTS 1 0;NOPS 1;LT_GEMM none p:0 p:1 none 64 64 64 0 0",
                      resp, sizeof(resp));
        int64_t pid = parse_plan_id(resp);
        RtDlPtrArg ins[2] = {
            { dev_ptr_of(st, h_a), M * M, RT_FFI_F32, 0u },
            { dev_ptr_of(st, h_b), M * M, RT_FFI_F32, 0u }
        };
        RtDlPtrArg out = { dev_ptr_of(st, h_c), M * M, RT_FFI_F32, 0u };
        for (int s = 0; s < 3; ++s) {
            CHECK(alien_ml_dlpack_plan_run_ptrs(st, pid, 0, 2, ins, 1, &out, 0u) == RT_FFI_OK,
                  "MED-1 TF32=1 step %d failed", s);
        }
        RtDlPlanStats ps;
        CHECK(alien_ml_dlpack_plan_stats(st, pid, &ps) == RT_FFI_OK, "MED-1 stats 1 failed");
        CHECK(ps.cg_captures == 1 && ps.cg_replays == 2,
              "MED-1 expected caps=1 replays=2 under TF32=1, got %llu/%llu",
              (unsigned long long)ps.cg_captures, (unsigned long long)ps.cg_replays);

        rpc_expect_ok(st, "V1 13 SET_TF32 0", resp, sizeof(resp));
        CHECK(alien_ml_dlpack_plan_run_ptrs(st, pid, 0, 2, ins, 1, &out, 0u) == RT_FFI_OK,
              "MED-1 TF32=0 recapture failed");
        CHECK(alien_ml_dlpack_plan_stats(st, pid, &ps) == RT_FFI_OK, "MED-1 stats 2 failed");
        CHECK(ps.cg_captures == 2, "MED-1 expected recapture on SET_TF32 0 (caps=2), got %llu",
              (unsigned long long)ps.cg_captures);

        snprintf(cmd, sizeof(cmd), "V1 14 PLAN_FREE %lld", (long long)pid);
        rpc_expect_ok(st, cmd, resp, sizeof(resp));
        free_h(st, h_c); free_h(st, h_b); free_h(st, h_a);
        printf("[PASS] MED-1: DLPack SET_TF32 1 replay (caps=1, replays=2) + toggle recapture (caps=2)\n");
    }

    /* --------------------------------------------------------------------
     * Test 3 (MED-2 + MED-3): K=1 standalone ADAMW_MULTI_STEP (15 tokens)
     * AND 16-byte alignment check on base+4 (wrap_cuda) fails closed
     * without poisoning the session.
     * -------------------------------------------------------------------- */
    {
        rpc_expect_ok(st, "V1 20 OPTIM_STATE_NEW 1.0 2.0 0.5 2000", resp, sizeof(resp));
        uint64_t h_st = parse_u64_after_ok(resp);
        uint64_t h_p = upload_f32(st, p0, N);
        uint64_t h_g = upload_f32(st, g0, N);
        uint64_t h_m = upload_f32(st, zeros, N);
        uint64_t h_v = upload_f32(st, zeros, N);

        snprintf(cmd, sizeof(cmd),
                 "V1 21 ADAMW_MULTI_STEP %llu 0.01 0.9 0.999 1e-8 0.01 4 1 %llu %llu %llu %llu",
                 (unsigned long long)h_st, (unsigned long long)h_p, (unsigned long long)h_g,
                 (unsigned long long)h_m, (unsigned long long)h_v);
        rpc_expect_ok(st, cmd, resp, sizeof(resp));
        memcpy(ref_p, p0, sizeof(p0));
        memset(ref_m, 0, sizeof(ref_m));
        memset(ref_v, 0, sizeof(ref_v));
        double b1p = 1.0, b2p = 1.0;
        ref_adamw_step(ref_p, ref_m, ref_v, g0, N, 0.01, 0.9, 0.999, 1e-8, 0.01, &b1p, &b2p);
        download_f32(st, h_p, out_p, N);
        float dk1 = max_abs_diff(out_p, ref_p, N);
        CHECK(dk1 < 1e-6f, "MED-2 K=1 ADAMW_MULTI_STEP diff=%g", dk1);

        /* Wrap a 4-byte-aligned (base+4) CUDA pointer and confirm fail-closed ERR_INVALID_ARG. */
        uint64_t h_raw = upload_f32(st, p0, N + 4);
        uint64_t unaligned_ptr = dev_ptr_of(st, h_raw) + 4ULL;
        uint64_t h_unaligned = 0;
        CHECK(alien_ml_dlpack_wrap_cuda(st, RT_FFI_F32, unaligned_ptr, N, &h_unaligned) == RT_FFI_OK,
              "wrap_cuda base+4 failed");
        snprintf(cmd, sizeof(cmd),
                 "V1 22 ADAMW_MULTI_STEP %llu 0.01 0.9 0.999 1e-8 0.01 4 1 %llu %llu %llu %llu",
                 (unsigned long long)h_st, (unsigned long long)h_unaligned, (unsigned long long)h_g,
                 (unsigned long long)h_m, (unsigned long long)h_v);
        rpc_expect_err(st, cmd, "ERR_INVALID_ARG", resp, sizeof(resp));

        /* Session must remain healthy: another valid K=1 call succeeds. */
        snprintf(cmd, sizeof(cmd),
                 "V1 23 ADAMW_MULTI_STEP %llu 0.01 0.9 0.999 1e-8 0.01 4 1 %llu %llu %llu %llu",
                 (unsigned long long)h_st, (unsigned long long)h_p, (unsigned long long)h_g,
                 (unsigned long long)h_m, (unsigned long long)h_v);
        rpc_expect_ok(st, cmd, resp, sizeof(resp));
        ref_adamw_step(ref_p, ref_m, ref_v, g0, N, 0.01, 0.9, 0.999, 1e-8, 0.01, &b1p, &b2p);
        download_f32(st, h_p, out_p, N);
        float dk2 = max_abs_diff(out_p, ref_p, N);
        CHECK(dk2 < 1e-6f, "MED-3 post-rejection K=1 diff=%g", dk2);

        free_h(st, h_unaligned); free_h(st, h_raw);
        free_h(st, h_v); free_h(st, h_m); free_h(st, h_g); free_h(st, h_p); free_h(st, h_st);
        printf("[PASS] MED-2 + MED-3: K=1 ADAMW_MULTI_STEP (diff=%g) + base+4 rejected cleanly without poison (diff=%g)\n",
               dk1, dk2);
    }

    /* --------------------------------------------------------------------
     * Test 4 (MED-4): RT_DLPACK_RUN_CG_PATCH & RT_FFI_PLAN_CG_PATCH never
     * enable cg_patch_enable when pl->has_adamw_multi_in_ref is true.
     * -------------------------------------------------------------------- */
    {
        rpc_expect_ok(st, "V1 30 SET_PLAN_CGRAPH 1", resp, sizeof(resp));
        rpc_expect_ok(st, "V1 31 OPTIM_STATE_NEW 1.0 2.0 0.5 2000", resp, sizeof(resp));
        uint64_t h_st = parse_u64_after_ok(resp);
        uint64_t h_p = upload_f32(st, p0, N);
        uint64_t h_m = upload_f32(st, zeros, N);
        uint64_t h_v = upload_f32(st, zeros, N);
        uint64_t h_g0 = upload_f32(st, g0, N);
        uint64_t h_g1 = upload_f32(st, g1, N);
        uint32_t u0 = 0u;
        uint64_t h_out = 0;
        CHECK(alien_ml_ffi_upload(st, RT_FFI_U32, &u0, 1, &h_out) == RT_FFI_OK, "upload u32 out failed");

        snprintf(cmd, sizeof(cmd),
                 "V1 32 PLAN_CREATE_INLINE INPUTS 1;OUTPUTS 1 0;NOPS 1;"
                 "ADAMW_MULTI_STEP h:%llu 0.01 0.9 0.999 1e-8 0.01 4 1 h:%llu p:0 h:%llu h:%llu",
                 (unsigned long long)h_st, (unsigned long long)h_p,
                 (unsigned long long)h_m, (unsigned long long)h_v);
        rpc_expect_ok(st, cmd, resp, sizeof(resp));
        int64_t pid = parse_plan_id(resp);

        RtDlPtrArg in0 = { dev_ptr_of(st, h_g0), N, RT_FFI_F32, 0u };
        RtDlPtrArg in1 = { dev_ptr_of(st, h_g1), N, RT_FFI_F32, 0u };
        RtDlPtrArg out = { dev_ptr_of(st, h_out), 1, RT_FFI_U32, 0u };
        CHECK(alien_ml_dlpack_plan_run_ptrs(st, pid, 0, 1, &in0, 1, &out, RT_DLPACK_RUN_CG_PATCH) == RT_FFI_OK,
              "MED-4 DLPack step 0 failed");
        CHECK(alien_ml_dlpack_plan_run_ptrs(st, pid, 0, 1, &in1, 1, &out, RT_DLPACK_RUN_CG_PATCH) == RT_FFI_OK,
              "MED-4 DLPack step 1 failed");
        RtDlPlanPatchStats pps;
        CHECK(alien_ml_dlpack_plan_patch_stats(st, pid, &pps) == RT_FFI_OK, "patch_stats failed");
        CHECK(pps.patch_enable == 0 && pps.patch_live == 0,
              "MED-4 DLPack enabled cg_patch on p: ADAMW_MULTI plan (%d/%d)",
              pps.patch_enable, pps.patch_live);

        /* Also test RT_FFI_PLAN_CG_PATCH on the same plan. */
        int64_t ffi_in = (int64_t)h_g0;
        int64_t ffi_out = 0;
        int32_t out_n = 0;
        CHECK(alien_ml_ffi_plan_run_handles(st, (int32_t)pid, &ffi_in, 1, &ffi_out, 1, &out_n,
                                            RT_FFI_PLAN_CG_PATCH) == RT_FFI_OK && out_n == 1,
              "MED-4 FFI step failed");
        free_h(st, (uint64_t)ffi_out);
        CHECK(alien_ml_dlpack_plan_patch_stats(st, pid, &pps) == RT_FFI_OK, "patch_stats 2 failed");
        CHECK(pps.patch_enable == 0 && pps.patch_live == 0,
              "MED-4 FFI enabled cg_patch on p: ADAMW_MULTI plan (%d/%d)",
              pps.patch_enable, pps.patch_live);

        memcpy(ref_p, p0, sizeof(p0));
        memset(ref_m, 0, sizeof(ref_m));
        memset(ref_v, 0, sizeof(ref_v));
        double b1p = 1.0, b2p = 1.0;
        ref_adamw_step(ref_p, ref_m, ref_v, g0, N, 0.01, 0.9, 0.999, 1e-8, 0.01, &b1p, &b2p);
        ref_adamw_step(ref_p, ref_m, ref_v, g1, N, 0.01, 0.9, 0.999, 1e-8, 0.01, &b1p, &b2p);
        ref_adamw_step(ref_p, ref_m, ref_v, g0, N, 0.01, 0.9, 0.999, 1e-8, 0.01, &b1p, &b2p);
        download_f32(st, h_p, out_p, N);
        float dp = max_abs_diff(out_p, ref_p, N);
        CHECK(dp < 1e-6f, "MED-4 P diverged when swapping p:0 grad pointers: max_diff=%g", dp);

        snprintf(cmd, sizeof(cmd), "V1 33 PLAN_FREE %lld", (long long)pid);
        rpc_expect_ok(st, cmd, resp, sizeof(resp));
        free_h(st, h_out); free_h(st, h_g1); free_h(st, h_g0);
        free_h(st, h_v); free_h(st, h_m); free_h(st, h_p); free_h(st, h_st);
        printf("[PASS] MED-4: CG_PATCH blocked for p: ADAMW_MULTI across DLPack & FFI (diff=%g)\n", dp);
    }

    /* --------------------------------------------------------------------
     * Test 5 (LOW): SET_PLAN_CGRAPH 0 suppresses DLPack auto-graph enable.
     * -------------------------------------------------------------------- */
    {
        rpc_expect_ok(st, "V1 40 SET_PLAN_CGRAPH 0", resp, sizeof(resp));
        uint64_t h_x = upload_f32(st, p0, N);
        uint64_t h_y = upload_f32(st, zeros, N);
        rpc_expect_ok(st, "V1 41 PLAN_CREATE_INLINE INPUTS 1;OUTPUTS 1 0;NOPS 1;EW_BINARY add p:0 p:0", resp, sizeof(resp));
        int64_t pid = parse_plan_id(resp);
        RtDlPtrArg in0 = { dev_ptr_of(st, h_x), N, RT_FFI_F32, 0u };
        RtDlPtrArg out0 = { dev_ptr_of(st, h_y), N, RT_FFI_F32, 0u };
        CHECK(alien_ml_dlpack_plan_run_ptrs(st, pid, 0, 1, &in0, 1, &out0, 0u) == RT_FFI_OK,
              "LOW SET_PLAN_CGRAPH 0 DLPack run failed");
        RtDlPlanStats ps;
        CHECK(alien_ml_dlpack_plan_stats(st, pid, &ps) == RT_FFI_OK, "LOW stats failed");
        CHECK(ps.cgraph_enable == 0 && ps.cg_captures == 0,
              "LOW expected cgraph_enable=0 captures=0 under SET_PLAN_CGRAPH 0, got %d/%llu",
              ps.cgraph_enable, (unsigned long long)ps.cg_captures);
        snprintf(cmd, sizeof(cmd), "V1 42 PLAN_FREE %lld", (long long)pid);
        rpc_expect_ok(st, cmd, resp, sizeof(resp));
        free_h(st, h_y); free_h(st, h_x);
        rpc_expect_ok(st, "V1 43 SET_PLAN_CGRAPH 1", resp, sizeof(resp));
        printf("[PASS] LOW: SET_PLAN_CGRAPH 0 respected by DLPack auto-graph enablement\n");
    }

    /* Verify 0 leaked handles via INFO. */
    rpc_expect_ok(st, "V1 99 INFO", resp, sizeof(resp));
    CHECK(strstr(resp, "active_handles=0") != NULL, "leaked handles: %s", resp);
    CHECK(alien_ml_ffi_destroy(st) == RT_FFI_OK, "destroy failed");
    printf("[PASS] test_rt_tf32_adamw_dlpack: ALL PASSED (active_handles=0)\n");
    return 0;
}
