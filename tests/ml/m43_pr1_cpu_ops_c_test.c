/* tests/ml/m43_pr1_cpu_ops_c_test.c -- Comprehensive C FFI regression suite for PR #1 CPU ops.
 *
 * Uses explicit CHECK(...) (safe under -DNDEBUG) and mkstemp under $TMPDIR (unlinked on exit).
 * Covers:
 *   1. CPU_SDPA_FWD & CPU_SDPA_BIAS_FWD causal offset when Sq != Sk (1/512, 4/128, 64/256, 200/100)
 *   2. SDPA edge cases: unbiased all--Inf -> 0.0, biased small-prob (-104 < d < -87), masked tail Sk=73
 *   3. PROT_NONE guard-page test for stride-2 CPU_CONV1D_FWD ([1,2,31] K=1 s=2, [1,4,3008] K=3 s=2 p=1)
 *   4. Writable DLPack import (read_only == 0, alien_ml_ffi_write OK) + fork() foreign deleter safety
 *   5. alien_ml_dlpack_plan_run_ptrs on fused CPU plans + stateful POP_CPU_VERB allowlist rejection
 *   6. SAFETENSORS_LOAD snapshot immunity, same-page (64->16 f32) truncation, & >=2 MiB truncation
 *   7. CPU_ISTFT_F64: 1e200 window, K-block [1e10,1,...,1e10] NOLA, cropped slice [1,0,1,1],
 *      2-pt DC=Nyq=DBL_MAX, [10,1e-8] NOLA reject, mixed-scale [3e-320,DBL_MAX], 4,500-frame NaN scratch trim, & 1T==8T on nf=40,72,100,126
 *   8. Validly-typed wire-dim negative & INT64_MAX overflow rejection across all PR #1 verbs
 *   9. Zero leaked handles (alien_ml_ffi_stats == 0) and Valgrind-clean teardown.
 */
#define _DEFAULT_SOURCE
#define _POSIX_C_SOURCE 200809L
#include <float.h>
#include <math.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/mman.h>
#include <sys/wait.h>
#include <time.h>
#include <unistd.h>
#include "rt_dlpack.h"

#define CHECK(cond) do { \
    if (!(cond)) { \
        fprintf(stderr, "CHECK FAILED at %s:%d: %s\n", __FILE__, __LINE__, #cond); \
        abort(); \
    } \
} while (0)

static void rpc_ok_void(RtFfiState *st, const char *body) {
    char wire[512], out[512] = {0};
    uint64_t n = 0;
    snprintf(wire, sizeof(wire), "V1 1 %s", body);
    int32_t rc = alien_ml_ffi_rpc(st, wire, (uint64_t)strlen(wire), out, sizeof(out) - 1, &n);
    CHECK(rc == RT_FFI_OK);
    out[n] = '\0';
    if (strncmp(out, "OK 1", 4) != 0) { fprintf(stderr, "RPC FAIL [%s] -> [%s]\n", body, out); abort(); }
}

static uint64_t rpc_ok_u64(RtFfiState *st, const char *body) {
    char wire[512], out[512] = {0};
    uint64_t n = 0;
    snprintf(wire, sizeof(wire), "V1 1 %s", body);
    int32_t rc = alien_ml_ffi_rpc(st, wire, (uint64_t)strlen(wire), out, sizeof(out) - 1, &n);
    CHECK(rc == RT_FFI_OK);
    out[n] = '\0';
    if (strncmp(out, "OK 1 ", 5) != 0) { fprintf(stderr, "RPC FAIL [%s] -> [%s]\n", body, out); abort(); }
    return (uint64_t)strtoull(out + 5, NULL, 10);
}

static void rpc_expect_err(RtFfiState *st, const char *body) {
    char wire[512], out[512] = {0};
    uint64_t n = 0;
    snprintf(wire, sizeof(wire), "V1 9 %s", body);
    int32_t rc = alien_ml_ffi_rpc(st, wire, (uint64_t)strlen(wire), out, sizeof(out) - 1, &n);
    out[n] = '\0';
    if (rc == RT_FFI_OK && strncmp(out, "OK ", 3) == 0) {
        fprintf(stderr, "EXPECTED ERR [%s] got [%s]\n", body, out);
        abort();
    }
}

static void download_f32(RtFfiState *st, uint64_t h, float *dst, int64_t numel) {
    uint64_t nb = 0;
    int32_t rc = alien_ml_ffi_download(st, h, dst, (uint64_t)numel * sizeof(float), &nb);
    CHECK(rc == RT_FFI_OK && nb == (uint64_t)numel * sizeof(float));
}

static void download_f64(RtFfiState *st, uint64_t h, double *dst, int64_t numel) {
    uint64_t nb = 0;
    int32_t rc = alien_ml_ffi_download(st, h, dst, (uint64_t)numel * sizeof(double), &nb);
    CHECK(rc == RT_FFI_OK && nb == (uint64_t)numel * sizeof(double));
}

static int make_tmp_st_path(char *buf, size_t sz) {
    const char *td = getenv("TMPDIR");
    if (!td || !td[0]) td = "/tmp";
    snprintf(buf, sz, "%s/m43_st_XXXXXX", td);
    int fd = mkstemp(buf);
    CHECK(fd >= 0);
    return fd;
}

/* Exact double-precision reference for bottom-right causal SDPA with optional [Sq, Sk] bias. */
static void sdpa_ref_f64(const float *Q, const float *K, const float *V, const float *B,
                         int64_t Sq, int64_t Sk, int64_t D, int causal, double sc, float *out) {
    double *p = (double *)malloc((size_t)Sk * sizeof(double));
    CHECK(p != NULL);
    int64_t off = Sk - Sq;
    for (int64_t i = 0; i < Sq; ++i) {
        int64_t jn = Sk;
        if (causal) {
            jn = i + off + 1;
            if (jn < 0) jn = 0;
            if (jn > Sk) jn = Sk;
        }
        if (jn == 0) {
            for (int64_t d = 0; d < D; ++d) out[i * D + d] = 0.0f;
            continue;
        }
        double m = -INFINITY;
        for (int64_t j = 0; j < jn; ++j) {
            double s = 0.0;
            for (int64_t d = 0; d < D; ++d) s += (double)Q[i * D + d] * (double)K[j * D + d];
            double v = s * sc + (B ? (double)B[i * Sk + j] : 0.0);
            p[j] = v;
            if (v > m) m = v;
        }
        if (m == -INFINITY) {
            for (int64_t d = 0; d < D; ++d) out[i * D + d] = 0.0f;
            continue;
        }
        double sum = 0.0;
        for (int64_t j = 0; j < jn; ++j) { p[j] = exp(p[j] - m); sum += p[j]; }
        for (int64_t d = 0; d < D; ++d) {
            double acc = 0.0;
            for (int64_t j = 0; j < jn; ++j) acc += (p[j] / sum) * (double)V[j * D + d];
            out[i * D + d] = (float)acc;
        }
    }
    free(p);
}

static void test_sdpa_causal_and_edges(RtFfiState *st) {
    const int64_t shapes[4][3] = { {1, 512, 64}, {4, 128, 64}, {64, 256, 64}, {200, 100, 64} };
    for (int ci = 0; ci < 4; ++ci) {
        int64_t Sq = shapes[ci][0], Sk = shapes[ci][1], D = shapes[ci][2];
        double sc = 1.0 / sqrt((double)D);
        float *Q = (float *)malloc((size_t)(Sq * D) * sizeof(float));
        float *K = (float *)malloc((size_t)(Sk * D) * sizeof(float));
        float *V = (float *)malloc((size_t)(Sk * D) * sizeof(float));
        float *B = (float *)malloc((size_t)(Sq * Sk) * sizeof(float));
        float *ref = (float *)malloc((size_t)(Sq * D) * sizeof(float));
        float *got = (float *)malloc((size_t)(Sq * D) * sizeof(float));
        for (int64_t i = 0; i < Sq * D; ++i) Q[i] = 0.4f * sinf(0.013f * (float)i + 0.1f);
        for (int64_t i = 0; i < Sk * D; ++i) K[i] = 0.4f * cosf(0.017f * (float)i + 0.2f);
        for (int64_t i = 0; i < Sk * D; ++i) V[i] = 0.4f * sinf(0.023f * (float)i + 0.3f);
        for (int64_t i = 0; i < Sq * Sk; ++i) B[i] = 0.1f * cosf(0.011f * (float)i);
        uint64_t hq = 0, hk = 0, hv = 0, hb = 0;
        CHECK(alien_ml_ffi_upload(st, RT_FFI_F32, Q, Sq * D, &hq) == RT_FFI_OK);
        CHECK(alien_ml_ffi_upload(st, RT_FFI_F32, K, Sk * D, &hk) == RT_FFI_OK);
        CHECK(alien_ml_ffi_upload(st, RT_FFI_F32, V, Sk * D, &hv) == RT_FFI_OK);
        CHECK(alien_ml_ffi_upload(st, RT_FFI_F32, B, Sq * Sk, &hb) == RT_FFI_OK);

        char cmd[256];
        snprintf(cmd, sizeof(cmd), "CPU_SDPA_FWD %llu %llu %llu 1 %lld %lld %lld 1 %.17g",
                 (unsigned long long)hq, (unsigned long long)hk, (unsigned long long)hv,
                 (long long)Sq, (long long)Sk, (long long)D, sc);
        uint64_t ho = rpc_ok_u64(st, cmd);
        download_f32(st, ho, got, Sq * D);
        CHECK(alien_ml_ffi_free(st, ho) == RT_FFI_OK);
        sdpa_ref_f64(Q, K, V, NULL, Sq, Sk, D, 1, sc, ref);
        for (int64_t i = 0; i < Sq * D; ++i) CHECK(fabsf(got[i] - ref[i]) < 1e-4f);

        snprintf(cmd, sizeof(cmd), "CPU_SDPA_BIAS_FWD %llu %llu %llu %llu 1 %lld %lld %lld 1 %.17g 0 %lld 1",
                 (unsigned long long)hq, (unsigned long long)hk, (unsigned long long)hv, (unsigned long long)hb,
                 (long long)Sq, (long long)Sk, (long long)D, sc, (long long)Sk);
        uint64_t hob = rpc_ok_u64(st, cmd);
        download_f32(st, hob, got, Sq * D);
        CHECK(alien_ml_ffi_free(st, hob) == RT_FFI_OK);
        sdpa_ref_f64(Q, K, V, B, Sq, Sk, D, 1, sc, ref);
        for (int64_t i = 0; i < Sq * D; ++i) CHECK(fabsf(got[i] - ref[i]) < 1e-4f);

        CHECK(alien_ml_ffi_free(st, hq) == RT_FFI_OK);
        CHECK(alien_ml_ffi_free(st, hk) == RT_FFI_OK);
        CHECK(alien_ml_ffi_free(st, hv) == RT_FFI_OK);
        CHECK(alien_ml_ffi_free(st, hb) == RT_FFI_OK);
        free(Q); free(K); free(V); free(B); free(ref); free(got);
    }

    /* Unbiased all--Inf + masked tail Sk=73 + huge negative score row */
    {
        int64_t Sq = 6, Sk = 73, D = 64;
        float *Q = (float *)calloc((size_t)(Sq * D), sizeof(float));
        float *K = (float *)calloc((size_t)(Sk * D), sizeof(float));
        float *V = (float *)calloc((size_t)(Sk * D), sizeof(float));
        float *got = (float *)calloc((size_t)(Sq * D), sizeof(float));
        Q[0] = -INFINITY;
        for (int64_t j = 0; j < Sk; ++j) { K[j * D] = 1.0f; V[j * D] = 1.0f; }
        Q[1 * D] = -1e30f;
        uint64_t hq = 0, hk = 0, hv = 0;
        CHECK(alien_ml_ffi_upload(st, RT_FFI_F32, Q, Sq * D, &hq) == RT_FFI_OK);
        CHECK(alien_ml_ffi_upload(st, RT_FFI_F32, K, Sk * D, &hk) == RT_FFI_OK);
        CHECK(alien_ml_ffi_upload(st, RT_FFI_F32, V, Sk * D, &hv) == RT_FFI_OK);
        char cmd[256];
        snprintf(cmd, sizeof(cmd), "CPU_SDPA_FWD %llu %llu %llu 1 %lld %lld %lld 0 1.0",
                 (unsigned long long)hq, (unsigned long long)hk, (unsigned long long)hv,
                 (long long)Sq, (long long)Sk, (long long)D);
        uint64_t ho = rpc_ok_u64(st, cmd);
        download_f32(st, ho, got, Sq * D);
        CHECK(alien_ml_ffi_free(st, ho) == RT_FFI_OK);
        for (int64_t d = 0; d < D; ++d) CHECK(got[d] == 0.0f);
        CHECK(isfinite(got[1 * D]) && fabsf(got[1 * D] - 1.0f) < 1e-4f);
        CHECK(alien_ml_ffi_free(st, hq) == RT_FFI_OK);
        CHECK(alien_ml_ffi_free(st, hk) == RT_FFI_OK);
        CHECK(alien_ml_ffi_free(st, hv) == RT_FFI_OK);
        free(Q); free(K); free(V); free(got);
    }

    /* Biased small-probability (-104 < d < -87) finite output */
    {
        int64_t Sq = 6, Sk = 64, D = 64;
        float *Q = (float *)calloc((size_t)(Sq * D), sizeof(float));
        float *K = (float *)calloc((size_t)(Sk * D), sizeof(float));
        float *V = (float *)calloc((size_t)(Sk * D), sizeof(float));
        float *B = (float *)calloc((size_t)(Sq * Sk), sizeof(float));
        float *got = (float *)calloc((size_t)(Sq * D), sizeof(float));
        for (int64_t i = 0; i < Sq; ++i) {
            B[i * Sk + 0] = 0.0f;
            for (int64_t j = 1; j < Sk; ++j) B[i * Sk + j] = -88.0f;
        }
        V[1 * D + 0] = 1.35e37f;
        uint64_t hq = 0, hk = 0, hv = 0, hb = 0;
        CHECK(alien_ml_ffi_upload(st, RT_FFI_F32, Q, Sq * D, &hq) == RT_FFI_OK);
        CHECK(alien_ml_ffi_upload(st, RT_FFI_F32, K, Sk * D, &hk) == RT_FFI_OK);
        CHECK(alien_ml_ffi_upload(st, RT_FFI_F32, V, Sk * D, &hv) == RT_FFI_OK);
        CHECK(alien_ml_ffi_upload(st, RT_FFI_F32, B, Sq * Sk, &hb) == RT_FFI_OK);
        char cmd[256];
        snprintf(cmd, sizeof(cmd), "CPU_SDPA_BIAS_FWD %llu %llu %llu %llu 1 %lld %lld %lld 0 1.0 0 %lld 1",
                 (unsigned long long)hq, (unsigned long long)hk, (unsigned long long)hv, (unsigned long long)hb,
                 (long long)Sq, (long long)Sk, (long long)D, (long long)Sk);
        uint64_t ho = rpc_ok_u64(st, cmd);
        download_f32(st, ho, got, Sq * D);
        CHECK(alien_ml_ffi_free(st, ho) == RT_FFI_OK);
        double expected = exp(-88.0) * 1.35e37;
        CHECK(isfinite(got[0]) && fabs((double)got[0] - expected) / expected < 1e-3);
        CHECK(alien_ml_ffi_free(st, hq) == RT_FFI_OK);
        CHECK(alien_ml_ffi_free(st, hk) == RT_FFI_OK);
        CHECK(alien_ml_ffi_free(st, hv) == RT_FFI_OK);
        CHECK(alien_ml_ffi_free(st, hb) == RT_FFI_OK);
        free(Q); free(K); free(V); free(B); free(got);
    }
    printf("  [PASS] SDPA causal Sq!=Sk (1/512, 4/128, 64/256, 200/100) + all--Inf + masked tail + biased small-prob\n");
}

static void test_conv1d_stride2_guard_page(RtFfiState *st) {
    long ps = sysconf(_SC_PAGESIZE);
    CHECK(ps >= 4096);
    const int64_t cases[2][6] = { { 2, 31, 4, 1, 2, 0 }, { 4, 3008, 4, 3, 2, 1 } };
    for (int ci = 0; ci < 2; ++ci) {
        int64_t Cin = cases[ci][0], Lin = cases[ci][1], Cout = cases[ci][2];
        int64_t K = cases[ci][3], stride = cases[ci][4], pad = cases[ci][5];
        int64_t xel = Cin * Lin;
        size_t xbytes = (size_t)xel * sizeof(float);
        size_t data_pages = (xbytes + (size_t)ps - 1u) / (size_t)ps;
        size_t map_len = (data_pages + 1u) * (size_t)ps;
        uint8_t *base = (uint8_t *)mmap(NULL, map_len, PROT_READ | PROT_WRITE, MAP_PRIVATE | MAP_ANONYMOUS, -1, 0);
        CHECK(base != MAP_FAILED);
        CHECK(mprotect(base + data_pages * (size_t)ps, (size_t)ps, PROT_NONE) == 0);
        float *xp = (float *)(void *)(base + data_pages * (size_t)ps - xbytes);
        for (int64_t i = 0; i < xel; ++i) xp[i] = 0.01f * (float)((i % 29) - 14);

        RtDLManagedTensor mt;
        memset(&mt, 0, sizeof(mt));
        int64_t shape[3] = { 1, Cin, Lin };
        int64_t strides[3] = { Cin * Lin, Lin, 1 };
        mt.dl_tensor.data = xp;
        mt.dl_tensor.device.device_type = 1;
        mt.dl_tensor.ndim = 3;
        mt.dl_tensor.dtype.code = 2;
        mt.dl_tensor.dtype.bits = 32;
        mt.dl_tensor.dtype.lanes = 1;
        mt.dl_tensor.shape = shape;
        mt.dl_tensor.strides = strides;
        uint64_t hx = 0;
        CHECK(alien_ml_dlpack_from_dlpack(st, &mt, 0, &hx) == RT_FFI_OK);

        RtFfiTensorView vw;
        CHECK(alien_ml_ffi_tensor_view(st, hx, &vw) == RT_FFI_OK);
        CHECK(vw.read_only == 0);
        CHECK(alien_ml_ffi_write(st, hx, xp, xbytes) == RT_FFI_OK);

        int64_t wel = Cout * Cin * K;
        float *wp = (float *)malloc((size_t)wel * sizeof(float));
        for (int64_t i = 0; i < wel; ++i) wp[i] = 0.05f * (float)((i % 13) - 6);
        uint64_t hw = 0;
        CHECK(alien_ml_ffi_upload(st, RT_FFI_F32, wp, wel, &hw) == RT_FFI_OK);

        char cmd[256];
        snprintf(cmd, sizeof(cmd), "CPU_CONV1D_FWD %llu %llu 0 1 %lld %lld %lld %lld %lld %lld 1",
                 (unsigned long long)hx, (unsigned long long)hw,
                 (long long)Cin, (long long)Lin, (long long)Cout, (long long)K, (long long)stride, (long long)pad);
        uint64_t hy = rpc_ok_u64(st, cmd);
        int64_t Lout = 1 + (Lin + 2 * pad - K) / stride;
        float *got = (float *)malloc((size_t)(Cout * Lout) * sizeof(float));
        download_f32(st, hy, got, Cout * Lout);
        for (int64_t co = 0; co < Cout; ++co) {
            double ref = 0.0;
            int64_t o = Lout - 1;
            for (int64_t ci2 = 0; ci2 < Cin; ++ci2)
                for (int64_t k = 0; k < K; ++k) {
                    int64_t ix = o * stride - pad + k;
                    if (ix >= 0 && ix < Lin)
                        ref += (double)xp[ci2 * Lin + ix] * (double)wp[(co * Cin + ci2) * K + k];
                }
            CHECK(fabs((double)got[co * Lout + o] - ref) < 1e-4);
        }
        CHECK(alien_ml_ffi_free(st, hy) == RT_FFI_OK);
        CHECK(alien_ml_ffi_free(st, hw) == RT_FFI_OK);
        CHECK(alien_ml_ffi_free(st, hx) == RT_FFI_OK);
        free(wp); free(got);
        munmap(base, map_len);
    }
    printf("  [PASS] PROT_NONE guard-page stride-2 CPU_CONV1D_FWD + writable DLPack import\n");
}

/* Regression: fork() must NEVER invoke foreign DLPack deleters in the child, and parent calls it once. */
static volatile int g_del_calls = 0;
static void test_fork_deleter(RtDLManagedTensor *self) {
    (void)self;
    g_del_calls++;
}

static void test_fork_foreign_deleter_safety(void) {
    g_del_calls = 0;
    RtFfiState *st = alien_ml_ffi_create("cpu", 2);
    CHECK(st != NULL);
    float buf[16] = {1.0f};
    int64_t shape[1] = {16}, strides[1] = {1};
    RtDLManagedTensor mt;
    memset(&mt, 0, sizeof(mt));
    mt.dl_tensor.data = buf;
    mt.dl_tensor.device.device_type = 1;
    mt.dl_tensor.ndim = 1;
    mt.dl_tensor.dtype.code = 2;
    mt.dl_tensor.dtype.bits = 32;
    mt.dl_tensor.dtype.lanes = 1;
    mt.dl_tensor.shape = shape;
    mt.dl_tensor.strides = strides;
    mt.deleter = test_fork_deleter;
    uint64_t h = 0;
    CHECK(alien_ml_dlpack_from_dlpack(st, &mt, 1, &h) == RT_FFI_OK);

    pid_t pid = fork();
    CHECK(pid >= 0);
    if (pid == 0) {
        /* Child: opening a new session triggers post-fork cleanup of the inherited RtState;
         * foreign test_fork_deleter MUST NOT be invoked, and child exits with 0 leaks! */
        RtFfiState *cst = alien_ml_ffi_create("cpu", 1);
        int ok = (cst != NULL && g_del_calls == 0);
        if (cst) (void)alien_ml_ffi_destroy(cst);
        _exit((ok && g_del_calls == 0) ? 0 : 77);
    }
    int status = 0;
    CHECK(waitpid(pid, &status, 0) == pid);
    CHECK(WIFEXITED(status) && WEXITSTATUS(status) == 0);
    CHECK(g_del_calls == 0);
    CHECK(alien_ml_ffi_free(st, h) == RT_FFI_OK);
    CHECK(g_del_calls == 1);
    CHECK(alien_ml_ffi_destroy(st) == RT_FFI_OK);
    printf("  [PASS] fork() skips foreign DLPack deleter in child, calls once in parent\n");
}

static void test_dlpack_plan_run_ptrs_and_allowlist(RtFfiState *st) {
    char cmd[512];
    int64_t pid = (int64_t)rpc_ok_u64(st, "PLAN_CREATE_INLINE INPUTS 1;OUTPUTS 1 0;NOPS 1;CPU_PAD_1D p:0 2 16 2 2 1");
    float in_buf[32], out_buf[40];
    for (int i = 0; i < 32; ++i) in_buf[i] = (float)(i + 1);
    RtDlPtrArg pa_in = { (uint64_t)(uintptr_t)in_buf, 32, RT_FFI_F32, 0u };
    RtDlPtrArg pa_out = { (uint64_t)(uintptr_t)out_buf, 40, RT_FFI_F32, 0u };
    CHECK(alien_ml_dlpack_plan_run_ptrs(st, pid, 0, 1, &pa_in, 1, &pa_out, 0u) == RT_FFI_OK);
    CHECK(out_buf[0] == in_buf[2] && out_buf[1] == in_buf[1] && out_buf[2] == in_buf[0]);
    snprintf(cmd, sizeof(cmd), "PLAN_FREE %lld", (long long)pid);
    rpc_ok_void(st, cmd);

    int64_t pid2 = (int64_t)rpc_ok_u64(st, "PLAN_CREATE_INLINE INPUTS 3;OUTPUTS 1 0;NOPS 1;CPU_ROPE_INTERLEAVED p:0 p:1 p:2 1 4 4 0");
    float rx[32], rc[16], rs[16], ro[32];
    for (int i = 0; i < 32; ++i) rx[i] = (float)(i + 1) * 0.25f;
    for (int i = 0; i < 16; ++i) { rc[i] = 0.6f; rs[i] = 0.8f; }
    RtDlPtrArg r_ins[3] = {
        { (uint64_t)(uintptr_t)rx, 32, RT_FFI_F32, 0u },
        { (uint64_t)(uintptr_t)rc, 16, RT_FFI_F32, 0u },
        { (uint64_t)(uintptr_t)rs, 16, RT_FFI_F32, 0u }
    };
    RtDlPtrArg r_out = { (uint64_t)(uintptr_t)ro, 32, RT_FFI_F32, 0u };
    CHECK(alien_ml_dlpack_plan_run_ptrs(st, pid2, 0, 3, r_ins, 1, &r_out, 0u) == RT_FFI_OK);
    CHECK(fabsf(ro[0] - (rx[0] * 0.6f - rx[1] * 0.8f)) < 1e-5f);
    CHECK(fabsf(ro[1] - (rx[0] * 0.8f + rx[1] * 0.6f)) < 1e-5f);
    snprintf(cmd, sizeof(cmd), "PLAN_FREE %lld", (long long)pid2);
    rpc_ok_void(st, cmd);

    int64_t pid3 = (int64_t)rpc_ok_u64(st, "PLAN_CREATE_INLINE INPUTS 2;OUTPUTS 1 0;NOPS 1;CPU_CONV1D_FWD p:0 p:1 0 1 2 16 2 3 1 1 1");
    float cx[32], cw[12], cy[32];
    for (int i = 0; i < 32; ++i) cx[i] = 0.1f * (float)(i + 1);
    for (int i = 0; i < 12; ++i) cw[i] = 0.25f;
    RtDlPtrArg c_ins[2] = { { (uint64_t)(uintptr_t)cx, 32, RT_FFI_F32, 0u }, { (uint64_t)(uintptr_t)cw, 12, RT_FFI_F32, 0u } };
    RtDlPtrArg c_out = { (uint64_t)(uintptr_t)cy, 32, RT_FFI_F32, 0u };
    CHECK(alien_ml_dlpack_plan_run_ptrs(st, pid3, 0, 2, c_ins, 1, &c_out, 0u) == RT_FFI_OK);
    CHECK(isfinite(cy[0]) && cy[0] > 0.0f);
    snprintf(cmd, sizeof(cmd), "PLAN_FREE %lld", (long long)pid3);
    rpc_ok_void(st, cmd);

    int64_t pid4 = (int64_t)rpc_ok_u64(st, "PLAN_CREATE_INLINE INPUTS 3;OUTPUTS 1 0;NOPS 1;CPU_SDPA_FWD p:0 p:1 p:2 1 8 64 16 0 0.25");
    float sq[128], sk[1024], sv[1024], so[128];
    for (int i = 0; i < 128; ++i) sq[i] = 0.1f;
    for (int i = 0; i < 1024; ++i) { sk[i] = 0.1f; sv[i] = 2.0f; }
    RtDlPtrArg s_ins[3] = {
        { (uint64_t)(uintptr_t)sq, 128, RT_FFI_F32, 0u },
        { (uint64_t)(uintptr_t)sk, 1024, RT_FFI_F32, 0u },
        { (uint64_t)(uintptr_t)sv, 1024, RT_FFI_F32, 0u }
    };
    RtDlPtrArg s_out = { (uint64_t)(uintptr_t)so, 128, RT_FFI_F32, 0u };
    CHECK(alien_ml_dlpack_plan_run_ptrs(st, pid4, 0, 3, s_ins, 1, &s_out, 0u) == RT_FFI_OK);
    CHECK(fabsf(so[0] - 2.0f) < 1e-4f);
    snprintf(cmd, sizeof(cmd), "PLAN_FREE %lld", (long long)pid4);
    rpc_ok_void(st, cmd);

    /* Regression: stateful CPU_* verbs MUST be rejected inside compiled plans! */
    rpc_expect_err(st, "PLAN_CREATE_INLINE INPUTS 1;OUTPUTS 1 0;NOPS 1;CPU_WPACK f32 p:0 0 16 16");
    rpc_expect_err(st, "PLAN_CREATE_INLINE INPUTS 0;OUTPUTS 1 0;NOPS 1;CPU_POOL_PIN idle");
    printf("  [PASS] dlpack plan_run_ptrs on fused CPU plans + stateful POP_CPU_VERB allowlist rejection\n");
}

/* Regression: snapshot immunity + same-page (64->16 f32) truncation + >= 2 MiB mid-copy truncation via pread(). */
static void test_safetensors_snapshot_and_truncations(RtFfiState *st) {
    char p1[256];
    int fd1 = make_tmp_st_path(p1, sizeof(p1));
    const char *hdr = "{\"w\":{\"dtype\":\"F32\",\"shape\":[64],\"data_offsets\":[0,256]}}";
    uint64_t hlen = (uint64_t)strlen(hdr);
    float orig[64];
    for (int i = 0; i < 64; ++i) orig[i] = (float)(i + 1) * 0.5f;
    FILE *fp = fdopen(fd1, "wb");
    CHECK(fp != NULL);
    CHECK(fwrite(&hlen, 8, 1, fp) == 1);
    CHECK(fwrite(hdr, 1, (size_t)hlen, fp) == (size_t)hlen);
    CHECK(fwrite(orig, sizeof(float), 64, fp) == 64);
    fclose(fp);

    char cmd[320];
    snprintf(cmd, sizeof(cmd), "SAFETENSORS_OPEN %s", p1);
    uint64_t sid = rpc_ok_u64(st, cmd);
    snprintf(cmd, sizeof(cmd), "SAFETENSORS_LOAD %llu w f32", (unsigned long long)sid);
    uint64_t h = rpc_ok_u64(st, cmd);

    /* Overwrite payload on disk in place -> owned snapshot must stay identical! */
    fp = fopen(p1, "r+b");
    CHECK(fp != NULL);
    CHECK(fseek(fp, (long)(8 + hlen), SEEK_SET) == 0);
    uint8_t ff[256]; memset(ff, 0xFF, sizeof(ff));
    CHECK(fwrite(ff, 1, sizeof(ff), fp) == sizeof(ff));
    fclose(fp);
    float got[64];
    download_f32(st, h, got, 64);
    for (int i = 0; i < 64; ++i) CHECK(got[i] == orig[i]);
    CHECK(alien_ml_ffi_free(st, h) == RT_FFI_OK);

    /* Same-page truncation (64 floats -> 16 floats, still within first 4 KiB page!): pread() MUST fail closed! */
    CHECK(truncate(p1, (off_t)(8 + hlen + 64)) == 0);
    snprintf(cmd, sizeof(cmd), "SAFETENSORS_LOAD %llu w f32", (unsigned long long)sid);
    rpc_expect_err(st, cmd);
    snprintf(cmd, sizeof(cmd), "SAFETENSORS_CLOSE %llu", (unsigned long long)sid);
    rpc_ok_void(st, cmd);
    unlink(p1);

    /* Multi-MiB (>= 2 MiB) parallel pread truncation test */
    char p2[256];
    int fd2 = make_tmp_st_path(p2, sizeof(p2));
    const char *hdr2 = "{\"w\":{\"dtype\":\"F32\",\"shape\":[524288],\"data_offsets\":[0,2097152]}}";
    uint64_t hlen2 = (uint64_t)strlen(hdr2);
    uint8_t *big = (uint8_t *)calloc(1u, 2097152u);
    CHECK(big != NULL);
    fp = fdopen(fd2, "wb");
    CHECK(fp != NULL);
    CHECK(fwrite(&hlen2, 8, 1, fp) == 1);
    CHECK(fwrite(hdr2, 1, (size_t)hlen2, fp) == (size_t)hlen2);
    CHECK(fwrite(big, 1, 2097152u, fp) == 2097152u);
    fclose(fp);
    free(big);
    snprintf(cmd, sizeof(cmd), "SAFETENSORS_OPEN %s", p2);
    uint64_t sid2 = rpc_ok_u64(st, cmd);
    CHECK(truncate(p2, (off_t)(8 + hlen2 + 1048576)) == 0);
    snprintf(cmd, sizeof(cmd), "SAFETENSORS_LOAD %llu w f32", (unsigned long long)sid2);
    rpc_expect_err(st, cmd);
    snprintf(cmd, sizeof(cmd), "SAFETENSORS_CLOSE %llu", (unsigned long long)sid2);
    rpc_ok_void(st, cmd);
    unlink(p2);
    printf("  [PASS] SAFETENSORS_LOAD snapshot immunity, same-page (64->16 f32) & 2 MiB truncation safety\n");
}

/* Fix #2, #4, #7: 1e200, K-block NOLA, cropped slice, 2-pt DBL_MAX, sqrt NOLA reject, NaN trim, 1T==8T on nf=40,72,100,126. */
static void test_istft_hardening_and_determinism(void) {
    /* 1. 1T == 8T bit-exact determinism across nf = 40, 72, 100, 126 (non-multiples of 8*nt!) */
    const int nfs[4] = { 40, 72, 100, 126 };
    const int nfft = 512, hop = 128, nb = nfft / 2 + 1;
    double *win = (double *)malloc((size_t)nfft * sizeof(double));
    double *win_huge = (double *)malloc((size_t)nfft * sizeof(double));
    for (int i = 0; i < nfft; ++i) {
        win[i] = 0.5 * (1.0 - cos(6.283185307179586476925286766559 * (double)i / (double)nfft));
        win_huge[i] = win[i] * 1e200;
    }
    for (int ni = 0; ni < 4; ++ni) {
        int nf = nfs[ni];
        double *re = (double *)malloc((size_t)(nf * nb) * sizeof(double));
        double *im = (double *)malloc((size_t)(nf * nb) * sizeof(double));
        for (int f = 0; f < nf; ++f)
            for (int b = 0; b < nb; ++b) {
                re[f * nb + b] = sin(0.07 * (double)(f * nb + b));
                im[f * nb + b] = (b == 0 || b == nb - 1) ? 0.0 : cos(0.09 * (double)(f * nb + b));
            }
        int64_t out_len = (int64_t)(nfft + (nf - 1) * hop - nfft);
        double *o1 = (double *)malloc((size_t)out_len * sizeof(double));
        double *o8 = (double *)malloc((size_t)out_len * sizeof(double));
        char cmd[256];
        uint64_t hre = 0, him = 0, hw = 0;

        RtFfiState *s1 = alien_ml_ffi_create("cpu", 1); CHECK(s1 != NULL);
        CHECK(alien_ml_ffi_upload(s1, RT_FFI_F64, re, (int64_t)(nf * nb), &hre) == RT_FFI_OK);
        CHECK(alien_ml_ffi_upload(s1, RT_FFI_F64, im, (int64_t)(nf * nb), &him) == RT_FFI_OK);
        CHECK(alien_ml_ffi_upload(s1, RT_FFI_F64, win, (int64_t)nfft, &hw) == RT_FFI_OK);
        snprintf(cmd, sizeof(cmd), "CPU_ISTFT_F64 %llu %llu %llu %d %d 1 0",
                 (unsigned long long)hre, (unsigned long long)him, (unsigned long long)hw, nfft, hop);
        uint64_t ho1 = rpc_ok_u64(s1, cmd);
        download_f64(s1, ho1, o1, out_len);
        CHECK(alien_ml_ffi_free(s1, ho1) == RT_FFI_OK);
        if (ni == 0) {
            uint64_t hwh = 0;
            double *oh = (double *)malloc((size_t)out_len * sizeof(double));
            CHECK(alien_ml_ffi_upload(s1, RT_FFI_F64, win_huge, (int64_t)nfft, &hwh) == RT_FFI_OK);
            snprintf(cmd, sizeof(cmd), "CPU_ISTFT_F64 %llu %llu %llu %d %d 1 0",
                     (unsigned long long)hre, (unsigned long long)him, (unsigned long long)hwh, nfft, hop);
            uint64_t hoh = rpc_ok_u64(s1, cmd);
            download_f64(s1, hoh, oh, out_len);
            CHECK(alien_ml_ffi_free(s1, hoh) == RT_FFI_OK);
            CHECK(alien_ml_ffi_free(s1, hwh) == RT_FFI_OK);
            for (int64_t i = 0; i < out_len; ++i) {
                double ev = o1[i] * 1e-200;
                CHECK(isfinite(oh[i]));
                CHECK(fabs(oh[i] - ev) <= 1e-12 * (fabs(ev) + 1e-200));
            }
            free(oh);
        }
        CHECK(alien_ml_ffi_free(s1, hre) == RT_FFI_OK);
        CHECK(alien_ml_ffi_free(s1, him) == RT_FFI_OK);
        CHECK(alien_ml_ffi_free(s1, hw) == RT_FFI_OK);
        CHECK(alien_ml_ffi_destroy(s1) == RT_FFI_OK);

        RtFfiState *s8 = alien_ml_ffi_create("cpu", 8); CHECK(s8 != NULL);
        CHECK(alien_ml_ffi_upload(s8, RT_FFI_F64, re, (int64_t)(nf * nb), &hre) == RT_FFI_OK);
        CHECK(alien_ml_ffi_upload(s8, RT_FFI_F64, im, (int64_t)(nf * nb), &him) == RT_FFI_OK);
        CHECK(alien_ml_ffi_upload(s8, RT_FFI_F64, win, (int64_t)nfft, &hw) == RT_FFI_OK);
        snprintf(cmd, sizeof(cmd), "CPU_ISTFT_F64 %llu %llu %llu %d %d 1 0",
                 (unsigned long long)hre, (unsigned long long)him, (unsigned long long)hw, nfft, hop);
        uint64_t ho8 = rpc_ok_u64(s8, cmd);
        download_f64(s8, ho8, o8, out_len);
        CHECK(memcmp(o1, o8, (size_t)out_len * sizeof(double)) == 0);
        CHECK(alien_ml_ffi_free(s8, ho8) == RT_FFI_OK);
        CHECK(alien_ml_ffi_free(s8, hre) == RT_FFI_OK);
        CHECK(alien_ml_ffi_free(s8, him) == RT_FFI_OK);
        CHECK(alien_ml_ffi_free(s8, hw) == RT_FFI_OK);
        CHECK(alien_ml_ffi_destroy(s8) == RT_FFI_OK);
        free(re); free(im); free(o1); free(o8);
    }
    free(win); free(win_huge);

    /* 2. edge cases: K-block [1e10,1,...,1e10], cropped slice [1,0,1,1], 2-pt DBL_MAX, [10,1e-8] NOLA reject */
    RtFfiState *st = alien_ml_ffi_create("cpu", 4); CHECK(st != NULL);
    char cmd[256];
    /* (a) K-block zero-subtraction: win=[1e10,1,1,1,1,1,1,1e10], n_fft=8, hop=1, nf=3, center=0 */
    {
        double w[8] = { 1e10, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1e10 };
        double re[15] = {0}, im[15] = {0};
        for (int f = 0; f < 3; ++f) re[f * 5] = 8.0; /* constant 1.0 signal */
        uint64_t hre = 0, him = 0, hw = 0;
        CHECK(alien_ml_ffi_upload(st, RT_FFI_F64, re, 15, &hre) == RT_FFI_OK);
        CHECK(alien_ml_ffi_upload(st, RT_FFI_F64, im, 15, &him) == RT_FFI_OK);
        CHECK(alien_ml_ffi_upload(st, RT_FFI_F64, w, 8, &hw) == RT_FFI_OK);
        snprintf(cmd, sizeof(cmd), "CPU_ISTFT_F64 %llu %llu %llu 8 1 0 0",
                 (unsigned long long)hre, (unsigned long long)him, (unsigned long long)hw);
        uint64_t ho = rpc_ok_u64(st, cmd);
        double got[10]; download_f64(st, ho, got, 10);
        for (int i = 0; i < 10; ++i) {
            double num = 0.0, den = 0.0;
            for (int f = 0; f < 3; ++f) {
                int tap = i - f;
                if (tap >= 0 && tap < 8) { num += w[tap]; den += w[tap] * w[tap]; }
            }
            double exp_v = num / den;
            CHECK(isfinite(got[i]) && fabs(got[i] - exp_v) <= 1e-12 * fabs(exp_v));
        }
        CHECK(alien_ml_ffi_free(st, ho) == RT_FFI_OK);
        CHECK(alien_ml_ffi_free(st, hre) == RT_FFI_OK);
        CHECK(alien_ml_ffi_free(st, him) == RT_FFI_OK);
        CHECK(alien_ml_ffi_free(st, hw) == RT_FFI_OK);
    }
    /* (b) Cropped slice: n_fft=4, hop=3, center=1, len=1, win=[1,0,1,1] MUST succeed! */
    {
        double w[4] = { 1.0, 0.0, 1.0, 1.0 };
        double re[6] = { 4.0, 0.0, 0.0, 4.0, 0.0, 0.0 }, im[6] = {0};
        uint64_t hre = 0, him = 0, hw = 0;
        CHECK(alien_ml_ffi_upload(st, RT_FFI_F64, re, 6, &hre) == RT_FFI_OK);
        CHECK(alien_ml_ffi_upload(st, RT_FFI_F64, im, 6, &him) == RT_FFI_OK);
        CHECK(alien_ml_ffi_upload(st, RT_FFI_F64, w, 4, &hw) == RT_FFI_OK);
        snprintf(cmd, sizeof(cmd), "CPU_ISTFT_F64 %llu %llu %llu 4 3 1 1",
                 (unsigned long long)hre, (unsigned long long)him, (unsigned long long)hw);
        uint64_t ho = rpc_ok_u64(st, cmd);
        double got[1]; download_f64(st, ho, got, 1);
        CHECK(isfinite(got[0]) && fabs(got[0] - 1.0) < 1e-12);
        CHECK(alien_ml_ffi_free(st, ho) == RT_FFI_OK);
        CHECK(alien_ml_ffi_free(st, hre) == RT_FFI_OK);
        CHECK(alien_ml_ffi_free(st, him) == RT_FFI_OK);
        CHECK(alien_ml_ffi_free(st, hw) == RT_FFI_OK);
    }
    /* (c) 2-pt DC = Nyquist = DBL_MAX -> finite [DBL_MAX, 0.0] (never +Inf!) */
    {
        double w[2] = { 1.0, 1.0 };
        double re[2] = { DBL_MAX, DBL_MAX }, im[2] = { 0.0, 0.0 };
        uint64_t hre = 0, him = 0, hw = 0;
        CHECK(alien_ml_ffi_upload(st, RT_FFI_F64, re, 2, &hre) == RT_FFI_OK);
        CHECK(alien_ml_ffi_upload(st, RT_FFI_F64, im, 2, &him) == RT_FFI_OK);
        CHECK(alien_ml_ffi_upload(st, RT_FFI_F64, w, 2, &hw) == RT_FFI_OK);
        snprintf(cmd, sizeof(cmd), "CPU_ISTFT_F64 %llu %llu %llu 2 1 0 0",
                 (unsigned long long)hre, (unsigned long long)him, (unsigned long long)hw);
        uint64_t ho = rpc_ok_u64(st, cmd);
        double got[2]; download_f64(st, ho, got, 2);
        CHECK(isfinite(got[0]) && got[0] == DBL_MAX && got[1] == 0.0);
        CHECK(alien_ml_ffi_free(st, ho) == RT_FFI_OK);
        CHECK(alien_ml_ffi_free(st, hre) == RT_FFI_OK);
        CHECK(alien_ml_ffi_free(st, him) == RT_FFI_OK);
        CHECK(alien_ml_ffi_free(st, hw) == RT_FFI_OK);
    }
    /* (d) win = [10.0, 1e-8, 10.0, 10.0], hop=4, n_fft=4 MUST reject NOLA (wmax>=1 bypass sealed!) */
    {
        double w[4] = { 10.0, 1e-8, 10.0, 10.0 };
        double re[6] = { 1.0, 0.0, 0.0, 1.0, 0.0, 0.0 }, im[6] = {0};
        uint64_t hre = 0, him = 0, hw = 0;
        CHECK(alien_ml_ffi_upload(st, RT_FFI_F64, re, 6, &hre) == RT_FFI_OK);
        CHECK(alien_ml_ffi_upload(st, RT_FFI_F64, im, 6, &him) == RT_FFI_OK);
        CHECK(alien_ml_ffi_upload(st, RT_FFI_F64, w, 4, &hw) == RT_FFI_OK);
        snprintf(cmd, sizeof(cmd), "CPU_ISTFT_F64 %llu %llu %llu 4 4 0 0",
                 (unsigned long long)hre, (unsigned long long)him, (unsigned long long)hw);
        rpc_expect_err(st, cmd);
        CHECK(alien_ml_ffi_free(st, hre) == RT_FFI_OK);
        CHECK(alien_ml_ffi_free(st, him) == RT_FFI_OK);
        CHECK(alien_ml_ffi_free(st, hw) == RT_FFI_OK);
    }
    /* Regression: 4-point frame with re = [DBL_MAX, DBL_MAX, DBL_MAX], im = 0, unit window -> exact [DBL_MAX, 0, 0, 0]! */
    {
        double re[3] = { DBL_MAX, DBL_MAX, DBL_MAX }, im[3] = { 0.0, 0.0, 0.0 };
        double w[4] = { 1.0, 1.0, 1.0, 1.0 };
        uint64_t hre = 0, him = 0, hw = 0;
        CHECK(alien_ml_ffi_upload(st, RT_FFI_F64, re, 3, &hre) == RT_FFI_OK);
        CHECK(alien_ml_ffi_upload(st, RT_FFI_F64, im, 3, &him) == RT_FFI_OK);
        CHECK(alien_ml_ffi_upload(st, RT_FFI_F64, w, 4, &hw) == RT_FFI_OK);
        snprintf(cmd, sizeof(cmd), "CPU_ISTFT_F64 %llu %llu %llu 4 4 0 0",
                 (unsigned long long)hre, (unsigned long long)him, (unsigned long long)hw);
        uint64_t ho = rpc_ok_u64(st, cmd);
        double out[4] = {0};
        download_f64(st, ho, out, 4);
        CHECK(isfinite(out[0]) && out[0] == DBL_MAX && out[1] == 0.0 && out[2] == 0.0 && out[3] == 0.0);
        CHECK(alien_ml_ffi_free(st, ho) == RT_FFI_OK);
        CHECK(alien_ml_ffi_free(st, hre) == RT_FFI_OK);
        CHECK(alien_ml_ffi_free(st, him) == RT_FFI_OK);
        CHECK(alien_ml_ffi_free(st, hw) == RT_FFI_OK);
    }
    /* Regression: subnormal 4-pt [DBL_TRUE_MIN, DBL_TRUE_MIN, DBL_TRUE_MIN] -> exact [DBL_TRUE_MIN, 0, 0, 0]! */
    {
        double dmin = ldexp(1.0, -1074);
        double re[3] = { dmin, dmin, dmin }, im[3] = { 0.0, 0.0, 0.0 };
        double w[4] = { 1.0, 1.0, 1.0, 1.0 };
        uint64_t hre = 0, him = 0, hw = 0;
        CHECK(alien_ml_ffi_upload(st, RT_FFI_F64, re, 3, &hre) == RT_FFI_OK);
        CHECK(alien_ml_ffi_upload(st, RT_FFI_F64, im, 3, &him) == RT_FFI_OK);
        CHECK(alien_ml_ffi_upload(st, RT_FFI_F64, w, 4, &hw) == RT_FFI_OK);
        snprintf(cmd, sizeof(cmd), "CPU_ISTFT_F64 %llu %llu %llu 4 4 0 0",
                 (unsigned long long)hre, (unsigned long long)him, (unsigned long long)hw);
        uint64_t ho = rpc_ok_u64(st, cmd);
        double out[4] = {0};
        download_f64(st, ho, out, 4);
        CHECK(out[0] == dmin && out[1] == 0.0 && out[2] == 0.0 && out[3] == 0.0);
        CHECK(alien_ml_ffi_free(st, ho) == RT_FFI_OK);
        CHECK(alien_ml_ffi_free(st, hre) == RT_FFI_OK);
        CHECK(alien_ml_ffi_free(st, him) == RT_FFI_OK);
        CHECK(alien_ml_ffi_free(st, hw) == RT_FFI_OK);
    }
    /* Regression: 16-frame n_fft=512, hop=128 with a single 3e-320 subnormal DC bin in frame 7 -> exact finite output! */
    {
        const int nf = 16, nfft = 512, hop = 128, nb = 257;
        double *re = (double *)calloc((size_t)(nf * nb), sizeof(double));
        double *im = (double *)calloc((size_t)(nf * nb), sizeof(double));
        double *w  = (double *)malloc((size_t)nfft * sizeof(double));
        CHECK(re && im && w);
        for (int i = 0; i < nfft; ++i) w[i] = 1.0;
        re[7 * nb + 0] = 3.0e-320;
        uint64_t hre = 0, him = 0, hw = 0;
        CHECK(alien_ml_ffi_upload(st, RT_FFI_F64, re, nf * nb, &hre) == RT_FFI_OK);
        CHECK(alien_ml_ffi_upload(st, RT_FFI_F64, im, nf * nb, &him) == RT_FFI_OK);
        CHECK(alien_ml_ffi_upload(st, RT_FFI_F64, w, nfft, &hw) == RT_FFI_OK);
        snprintf(cmd, sizeof(cmd), "CPU_ISTFT_F64 %llu %llu %llu 512 128 0 0",
                 (unsigned long long)hre, (unsigned long long)him, (unsigned long long)hw);
        uint64_t ho = rpc_ok_u64(st, cmd);
        int64_t out_len = nfft + (nf - 1) * hop;
        double *out = (double *)malloc((size_t)out_len * sizeof(double));
        CHECK(out != NULL);
        download_f64(st, ho, out, out_len);
        /* At pos = 7*128 + 10 = 906, 4 unit-window frames overlap, DC=3e-320 -> x_7 = 3e-320 / 512, norm / 4 -> 3e-320 / 2048. */
        double exp_mid = (3.0e-320 / 512.0) / 4.0;
        for (int64_t i = 0; i < out_len; ++i) CHECK(isfinite(out[i]));
        CHECK(fabs(out[7 * hop + 10] - exp_mid) <= 2.0 * ldexp(1.0, -1074));
        CHECK(alien_ml_ffi_free(st, ho) == RT_FFI_OK);
        CHECK(alien_ml_ffi_free(st, hre) == RT_FFI_OK);
        CHECK(alien_ml_ffi_free(st, him) == RT_FFI_OK);
        CHECK(alien_ml_ffi_free(st, hw) == RT_FFI_OK);
        free(re); free(im); free(w); free(out);
    }
    /* Regression: tiny-overlap sample preservation on w=[1, 2, DBL_TRUE_MIN, 1] and [1, 1, DBL_TRUE_MIN, 1]! */
    {
        double dmin = ldexp(1.0, -1074);
        double bigx = ldexp(1.0, 1022);
        /* Frame 0 IRFFT([bigx, -bigx, bigx]) = [0, 0, bigx, 0]; Frame 1 = 0 -> pos=2 gets bigx * dmin / (w1^2) */
        const double w1s[2] = { 2.0, 1.0 };
        for (int wi = 0; wi < 2; ++wi) {
            double re[6] = { bigx, -bigx, bigx, 0.0, 0.0, 0.0 }, im[6] = {0};
            double w[4] = { 1.0, w1s[wi], dmin, 1.0 };
            uint64_t hre = 0, him = 0, hw = 0;
            CHECK(alien_ml_ffi_upload(st, RT_FFI_F64, re, 6, &hre) == RT_FFI_OK);
            CHECK(alien_ml_ffi_upload(st, RT_FFI_F64, im, 6, &him) == RT_FFI_OK);
            CHECK(alien_ml_ffi_upload(st, RT_FFI_F64, w, 4, &hw) == RT_FFI_OK);
            snprintf(cmd, sizeof(cmd), "CPU_ISTFT_F64 %llu %llu %llu 4 1 0 0",
                     (unsigned long long)hre, (unsigned long long)him, (unsigned long long)hw);
            uint64_t ho = rpc_ok_u64(st, cmd);
            double out[5] = {0};
            download_f64(st, ho, out, 5);
            double exp2 = ldexp(1.0, -52) / (w1s[wi] * w1s[wi]);
            CHECK(out[0] == 0.0 && out[1] == 0.0 && out[3] == 0.0 && out[4] == 0.0);
            CHECK(fabs(out[2] - exp2) <= 1e-14 * exp2);
            CHECK(alien_ml_ffi_free(st, ho) == RT_FFI_OK);
            CHECK(alien_ml_ffi_free(st, hre) == RT_FFI_OK);
            CHECK(alien_ml_ffi_free(st, him) == RT_FFI_OK);
            CHECK(alien_ml_ffi_free(st, hw) == RT_FFI_OK);
        }
    }
    /* Regression: uncentered 2-pt all-zero window MUST be rejected identically to pure Alien. */
    {
        double re[2] = { 1.0, 0.0 }, im[2] = { 0.0, 0.0 }, w[2] = { 0.0, 0.0 };
        uint64_t hre = 0, him = 0, hw = 0;
        CHECK(alien_ml_ffi_upload(st, RT_FFI_F64, re, 2, &hre) == RT_FFI_OK);
        CHECK(alien_ml_ffi_upload(st, RT_FFI_F64, im, 2, &him) == RT_FFI_OK);
        CHECK(alien_ml_ffi_upload(st, RT_FFI_F64, w, 2, &hw) == RT_FFI_OK);
        snprintf(cmd, sizeof(cmd), "CPU_ISTFT_F64 %llu %llu %llu 2 1 0 0",
                 (unsigned long long)hre, (unsigned long long)him, (unsigned long long)hw);
        rpc_expect_err(st, cmd);
        CHECK(alien_ml_ffi_free(st, hre) == RT_FFI_OK);
        CHECK(alien_ml_ffi_free(st, him) == RT_FFI_OK);
        CHECK(alien_ml_ffi_free(st, hw) == RT_FFI_OK);
    }
    /* Regression: locally scaled per-sample NOLA on [1e155, 1, 1, 1] and [1e200, 1, 1, 1] -> [1e-155/200, 1, 1, 1]! */
    {
        const double bigs[2] = { 1.0e155, 1.0e200 };
        for (int bi = 0; bi < 2; ++bi) {
            double re[3] = { 4.0, 0.0, 0.0 }, im[3] = { 0.0, 0.0, 0.0 }; /* constant signal [1, 1, 1, 1] */
            double w[4] = { bigs[bi], 1.0, 1.0, 1.0 };
            uint64_t hre = 0, him = 0, hw = 0;
            CHECK(alien_ml_ffi_upload(st, RT_FFI_F64, re, 3, &hre) == RT_FFI_OK);
            CHECK(alien_ml_ffi_upload(st, RT_FFI_F64, im, 3, &him) == RT_FFI_OK);
            CHECK(alien_ml_ffi_upload(st, RT_FFI_F64, w, 4, &hw) == RT_FFI_OK);
            snprintf(cmd, sizeof(cmd), "CPU_ISTFT_F64 %llu %llu %llu 4 4 0 0",
                     (unsigned long long)hre, (unsigned long long)him, (unsigned long long)hw);
            uint64_t ho = rpc_ok_u64(st, cmd);
            double out[4] = {0};
            download_f64(st, ho, out, 4);
            double inv_b = 1.0 / bigs[bi];
            CHECK(fabs(out[0] - inv_b) <= 1e-12 * inv_b);
            CHECK(fabs(out[1] - 1.0) <= 1e-12 && fabs(out[2] - 1.0) <= 1e-12 && fabs(out[3] - 1.0) <= 1e-12);
            CHECK(alien_ml_ffi_free(st, ho) == RT_FFI_OK);
            CHECK(alien_ml_ffi_free(st, hre) == RT_FFI_OK);
            CHECK(alien_ml_ffi_free(st, him) == RT_FFI_OK);
            CHECK(alien_ml_ffi_free(st, hw) == RT_FFI_OK);
        }
    }
    /* Regression: mixed-scale [3e-320, 0, 3e-320] + i[0, DBL_MAX, 0] -> exact [1.5e-320, -0.5*DBL_MAX, 1.5e-320, +0.5*DBL_MAX]! */
    {
        double re[3] = { 3.0e-320, 0.0, 3.0e-320 }, im[3] = { 0.0, DBL_MAX, 0.0 };
        double w[4] = { 1.0, 1.0, 1.0, 1.0 };
        uint64_t hre = 0, him = 0, hw = 0;
        CHECK(alien_ml_ffi_upload(st, RT_FFI_F64, re, 3, &hre) == RT_FFI_OK);
        CHECK(alien_ml_ffi_upload(st, RT_FFI_F64, im, 3, &him) == RT_FFI_OK);
        CHECK(alien_ml_ffi_upload(st, RT_FFI_F64, w, 4, &hw) == RT_FFI_OK);
        snprintf(cmd, sizeof(cmd), "CPU_ISTFT_F64 %llu %llu %llu 4 4 0 0",
                 (unsigned long long)hre, (unsigned long long)him, (unsigned long long)hw);
        uint64_t ho = rpc_ok_u64(st, cmd);
        double out[4] = {0};
        download_f64(st, ho, out, 4);
        CHECK(out[0] == 1.5e-320 && out[1] == -0.5 * DBL_MAX &&
              out[2] == 1.5e-320 && out[3] == 0.5 * DBL_MAX);
        CHECK(alien_ml_ffi_free(st, ho) == RT_FFI_OK);
        CHECK(alien_ml_ffi_free(st, hre) == RT_FFI_OK);
        CHECK(alien_ml_ffi_free(st, him) == RT_FFI_OK);
        CHECK(alien_ml_ffi_free(st, hw) == RT_FFI_OK);
    }
    /* Regression: n_fft=8, real=[1e-100, 0, 1e100, 0, -2e100] (within [1e-150, 1e150]!) -> exact 1.25e-101 at samples 0 & 4!
     * Tested for BOTH 1 frame (scalar Pass 1) and 8 frames (AVX-512 batch8 Pass 1 spread trigger!). */
    {
        double re8[8 * 5], im8[8 * 5], w8[8];
        for (int i = 0; i < 8; ++i) w8[i] = 1.0;
        for (int f = 0; f < 8; ++f) {
            re8[f * 5 + 0] = 1.0e-100; re8[f * 5 + 1] = 0.0; re8[f * 5 + 2] = 1.0e100;
            re8[f * 5 + 3] = 0.0;      re8[f * 5 + 4] = -2.0e100;
            for (int k = 0; k < 5; ++k) im8[f * 5 + k] = 0.0;
        }
        const int nfs[2] = { 1, 8 };
        for (int ni = 0; ni < 2; ++ni) {
            int nf = nfs[ni];
            uint64_t hre = 0, him = 0, hw = 0;
            CHECK(alien_ml_ffi_upload(st, RT_FFI_F64, re8, nf * 5, &hre) == RT_FFI_OK);
            CHECK(alien_ml_ffi_upload(st, RT_FFI_F64, im8, nf * 5, &him) == RT_FFI_OK);
            CHECK(alien_ml_ffi_upload(st, RT_FFI_F64, w8, 8, &hw) == RT_FFI_OK);
            snprintf(cmd, sizeof(cmd), "CPU_ISTFT_F64 %llu %llu %llu 8 8 0 0",
                     (unsigned long long)hre, (unsigned long long)him, (unsigned long long)hw);
            uint64_t ho = rpc_ok_u64(st, cmd);
            double out[64] = {0};
            download_f64(st, ho, out, nf * 8);
            for (int f = 0; f < nf; ++f) {
                CHECK(fabs(out[f * 8 + 0] - 1.25e-101) <= 1e-114);
                CHECK(fabs(out[f * 8 + 4] - 1.25e-101) <= 1e-114);
            }
            CHECK(alien_ml_ffi_free(st, ho) == RT_FFI_OK);
            CHECK(alien_ml_ffi_free(st, hre) == RT_FFI_OK);
            CHECK(alien_ml_ffi_free(st, him) == RT_FFI_OK);
            CHECK(alien_ml_ffi_free(st, hw) == RT_FFI_OK);
        }
    }
    /* Regression: n_fft=4, hop=1, unit window, 3 DC frames [DBL_MAX, 4.0, -DBL_MAX] -> exact 1/3 at sample 2! */
    {
        double re[9] = { DBL_MAX, 0.0, 0.0, 4.0, 0.0, 0.0, -DBL_MAX, 0.0, 0.0 };
        double im[9] = {0};
        double w[4] = { 1.0, 1.0, 1.0, 1.0 };
        uint64_t hre = 0, him = 0, hw = 0;
        CHECK(alien_ml_ffi_upload(st, RT_FFI_F64, re, 9, &hre) == RT_FFI_OK);
        CHECK(alien_ml_ffi_upload(st, RT_FFI_F64, im, 9, &him) == RT_FFI_OK);
        CHECK(alien_ml_ffi_upload(st, RT_FFI_F64, w, 4, &hw) == RT_FFI_OK);
        snprintf(cmd, sizeof(cmd), "CPU_ISTFT_F64 %llu %llu %llu 4 1 0 0",
                 (unsigned long long)hre, (unsigned long long)him, (unsigned long long)hw);
        uint64_t ho = rpc_ok_u64(st, cmd);
        double out[6] = {0};
        download_f64(st, ho, out, 6);
        CHECK(fabs(out[2] - (1.0 / 3.0)) <= 1e-15);
        CHECK(fabs(out[3] - (1.0 / 3.0)) <= 1e-15);
        CHECK(alien_ml_ffi_free(st, ho) == RT_FFI_OK);
        CHECK(alien_ml_ffi_free(st, hre) == RT_FFI_OK);
        CHECK(alien_ml_ffi_free(st, him) == RT_FFI_OK);
        CHECK(alien_ml_ffi_free(st, hw) == RT_FFI_OK);
    }
    /* Regression: n_fft=16 stage twiddle check (exercises exact 2*j==q cos(pi/2)=0, sin(pi/2)=1 in st_tw!). */
    {
        double re16[9] = { 16.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0 };
        double im16[9] = { 0.0,  0.0, 0.0, 0.0, 1.0e200, 0.0, 0.0, 0.0, 0.0 };
        double w16[16];
        for (int i = 0; i < 16; ++i) w16[i] = 1.0;
        uint64_t hre = 0, him = 0, hw = 0;
        CHECK(alien_ml_ffi_upload(st, RT_FFI_F64, re16, 9, &hre) == RT_FFI_OK);
        CHECK(alien_ml_ffi_upload(st, RT_FFI_F64, im16, 9, &him) == RT_FFI_OK);
        CHECK(alien_ml_ffi_upload(st, RT_FFI_F64, w16, 16, &hw) == RT_FFI_OK);
        snprintf(cmd, sizeof(cmd), "CPU_ISTFT_F64 %llu %llu %llu 16 16 0 0",
                 (unsigned long long)hre, (unsigned long long)him, (unsigned long long)hw);
        uint64_t ho = rpc_ok_u64(st, cmd);
        double out[16] = {0};
        download_f64(st, ho, out, 16);
        /* For bin k=4 (period 4), sin(2*pi*4*n/16) == 0 at even n, so x[even] MUST be exact 1.0! */
        for (int n = 0; n < 16; n += 2) CHECK(fabs(out[n] - 1.0) <= 1e-12);
        CHECK(alien_ml_ffi_free(st, ho) == RT_FFI_OK);
        CHECK(alien_ml_ffi_free(st, hre) == RT_FFI_OK);
        CHECK(alien_ml_ffi_free(st, him) == RT_FFI_OK);
        CHECK(alien_ml_ffi_free(st, hw) == RT_FFI_OK);
    }
    /* Regression: unified spread trigger (1e140 / >450b): [0.5, 0, 2^497, 0, -2^498] -> exact 0.0625 at samples 0 & 4! */
    {
        double re4[5] = { 0.5, 0.0, ldexp(1.0, 497), 0.0, -ldexp(1.0, 498) };
        double im4[5] = {0}, w4[8];
        for (int i = 0; i < 8; ++i) w4[i] = 1.0;
        uint64_t hre = 0, him = 0, hw = 0;
        CHECK(alien_ml_ffi_upload(st, RT_FFI_F64, re4, 5, &hre) == RT_FFI_OK);
        CHECK(alien_ml_ffi_upload(st, RT_FFI_F64, im4, 5, &him) == RT_FFI_OK);
        CHECK(alien_ml_ffi_upload(st, RT_FFI_F64, w4, 8, &hw) == RT_FFI_OK);
        snprintf(cmd, sizeof(cmd), "CPU_ISTFT_F64 %llu %llu %llu 8 8 0 0",
                 (unsigned long long)hre, (unsigned long long)him, (unsigned long long)hw);
        uint64_t ho = rpc_ok_u64(st, cmd);
        double out[8] = {0};
        download_f64(st, ho, out, 8);
        CHECK(fabs(out[0] - 0.0625) <= 1e-15 && fabs(out[4] - 0.0625) <= 1e-15);
        CHECK(alien_ml_ffi_free(st, ho) == RT_FFI_OK);
        CHECK(alien_ml_ffi_free(st, hre) == RT_FFI_OK);
        CHECK(alien_ml_ffi_free(st, him) == RT_FFI_OK);
        CHECK(alien_ml_ffi_free(st, hw) == RT_FFI_OK);
    }
    /* Regression: 64-bucket 52-bit OLA preserves [2^500, 4.0, -2^500] cancellation -> exact 1/3 at samples 2 & 3! */
    {
        double re5[9] = { ldexp(1.0, 500), 0.0, 0.0, 4.0, 0.0, 0.0, -ldexp(1.0, 500), 0.0, 0.0 };
        double im5[9] = {0}, w5[4] = { 1.0, 1.0, 1.0, 1.0 };
        uint64_t hre = 0, him = 0, hw = 0;
        CHECK(alien_ml_ffi_upload(st, RT_FFI_F64, re5, 9, &hre) == RT_FFI_OK);
        CHECK(alien_ml_ffi_upload(st, RT_FFI_F64, im5, 9, &him) == RT_FFI_OK);
        CHECK(alien_ml_ffi_upload(st, RT_FFI_F64, w5, 4, &hw) == RT_FFI_OK);
        snprintf(cmd, sizeof(cmd), "CPU_ISTFT_F64 %llu %llu %llu 4 1 0 0",
                 (unsigned long long)hre, (unsigned long long)him, (unsigned long long)hw);
        uint64_t ho = rpc_ok_u64(st, cmd);
        double out[6] = {0};
        download_f64(st, ho, out, 6);
        CHECK(fabs(out[2] - (1.0 / 3.0)) <= 1e-15 && fabs(out[3] - (1.0 / 3.0)) <= 1e-15);
        CHECK(alien_ml_ffi_free(st, ho) == RT_FFI_OK);
        CHECK(alien_ml_ffi_free(st, hre) == RT_FFI_OK);
        CHECK(alien_ml_ffi_free(st, him) == RT_FFI_OK);
        CHECK(alien_ml_ffi_free(st, hw) == RT_FFI_OK);
    }
    /* Regression: n_fft=32 (M=16 >= 16!), nf=8 exercises AVX-512 batch8 spread trigger! */
    {
        double re32[8 * 17], im32[8 * 17], w32[32];
        memset(re32, 0, sizeof(re32)); memset(im32, 0, sizeof(im32));
        for (int i = 0; i < 32; ++i) w32[i] = 1.0;
        for (int f = 0; f < 8; ++f) {
            re32[f * 17 + 0] = 0.5;
            re32[f * 17 + 8] = ldexp(1.0, 497);
            re32[f * 17 + 16] = -ldexp(1.0, 498);
        }
        uint64_t hre = 0, him = 0, hw = 0;
        CHECK(alien_ml_ffi_upload(st, RT_FFI_F64, re32, 8 * 17, &hre) == RT_FFI_OK);
        CHECK(alien_ml_ffi_upload(st, RT_FFI_F64, im32, 8 * 17, &him) == RT_FFI_OK);
        CHECK(alien_ml_ffi_upload(st, RT_FFI_F64, w32, 32, &hw) == RT_FFI_OK);
        snprintf(cmd, sizeof(cmd), "CPU_ISTFT_F64 %llu %llu %llu 32 32 0 0",
                 (unsigned long long)hre, (unsigned long long)him, (unsigned long long)hw);
        uint64_t ho = rpc_ok_u64(st, cmd);
        double out[256] = {0};
        download_f64(st, ho, out, 256);
        for (int f = 0; f < 8; ++f) {
            CHECK(fabs(out[f * 32 + 0] - (0.5 / 32.0)) <= 1e-15);
            CHECK(fabs(out[f * 32 + 4] - (0.5 / 32.0)) <= 1e-15);
        }
        CHECK(alien_ml_ffi_free(st, ho) == RT_FFI_OK);
        CHECK(alien_ml_ffi_free(st, hre) == RT_FFI_OK);
        CHECK(alien_ml_ffi_free(st, him) == RT_FFI_OK);
        CHECK(alien_ml_ffi_free(st, hw) == RT_FFI_OK);
    }
    /* Regression: n_fft=16 j=1 quarter-turn stage twiddle (M=8, q=2, 2*j==q -> exact cos(pi/2)=0, sin(pi/2)=1)! */
    {
        double re16b[9] = { 16.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0 };
        double im16b[9] = { 0.0,  0.0, 1.0e200, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0 };
        double w16b[16];
        for (int i = 0; i < 16; ++i) w16b[i] = 1.0;
        uint64_t hre = 0, him = 0, hw = 0;
        CHECK(alien_ml_ffi_upload(st, RT_FFI_F64, re16b, 9, &hre) == RT_FFI_OK);
        CHECK(alien_ml_ffi_upload(st, RT_FFI_F64, im16b, 9, &him) == RT_FFI_OK);
        CHECK(alien_ml_ffi_upload(st, RT_FFI_F64, w16b, 16, &hw) == RT_FFI_OK);
        snprintf(cmd, sizeof(cmd), "CPU_ISTFT_F64 %llu %llu %llu 16 16 0 0",
                 (unsigned long long)hre, (unsigned long long)him, (unsigned long long)hw);
        uint64_t ho = rpc_ok_u64(st, cmd);
        double out[16] = {0};
        download_f64(st, ho, out, 16);
        /* For bin k=2 (period 8), sin(2*pi*2*n/16) == 0 at n=0,4,8,12 -> exact 1.0! */
        for (int n = 0; n < 16; n += 4) CHECK(fabs(out[n] - 1.0) <= 1e-12);
        CHECK(alien_ml_ffi_free(st, ho) == RT_FFI_OK);
        CHECK(alien_ml_ffi_free(st, hre) == RT_FFI_OK);
        CHECK(alien_ml_ffi_free(st, him) == RT_FFI_OK);
        CHECK(alien_ml_ffi_free(st, hw) == RT_FFI_OK);
    }
    /* Regression: 0x1p449 spread trigger alignment ([0.5, 0, 2^457, 0, -2^458] & [2^-441, 0, 2^20, 0, -2^21])
     * plus bin-1 (k=1) non-zero j=1 stage-twiddle test at n_fft=16! */
    {
        double re_a[5] = { 0.5, 0.0, ldexp(1.0, 457), 0.0, -ldexp(1.0, 458) };
        double re_b[5] = { ldexp(1.0, -441), 0.0, ldexp(1.0, 20), 0.0, -ldexp(1.0, 21) };
        double im0[5] = {0}, w8[8];
        for (int i = 0; i < 8; ++i) w8[i] = 1.0;
        uint64_t hre = 0, him = 0, hw = 0;
        CHECK(alien_ml_ffi_upload(st, RT_FFI_F64, im0, 5, &him) == RT_FFI_OK);
        CHECK(alien_ml_ffi_upload(st, RT_FFI_F64, w8, 8, &hw) == RT_FFI_OK);
        CHECK(alien_ml_ffi_upload(st, RT_FFI_F64, re_a, 5, &hre) == RT_FFI_OK);
        snprintf(cmd, sizeof(cmd), "CPU_ISTFT_F64 %llu %llu %llu 8 8 0 0",
                 (unsigned long long)hre, (unsigned long long)him, (unsigned long long)hw);
        uint64_t ho = rpc_ok_u64(st, cmd);
        double out8[8] = {0};
        download_f64(st, ho, out8, 8);
        CHECK(fabs(out8[0] - 0.0625) <= 1e-15 && fabs(out8[4] - 0.0625) <= 1e-15);
        CHECK(alien_ml_ffi_free(st, ho) == RT_FFI_OK);
        CHECK(alien_ml_ffi_free(st, hre) == RT_FFI_OK);

        CHECK(alien_ml_ffi_upload(st, RT_FFI_F64, re_b, 5, &hre) == RT_FFI_OK);
        snprintf(cmd, sizeof(cmd), "CPU_ISTFT_F64 %llu %llu %llu 8 8 0 0",
                 (unsigned long long)hre, (unsigned long long)him, (unsigned long long)hw);
        ho = rpc_ok_u64(st, cmd);
        download_f64(st, ho, out8, 8);
        CHECK(fabs(out8[0] - ldexp(1.0, -444)) <= ldexp(1.0, -480));
        CHECK(alien_ml_ffi_free(st, ho) == RT_FFI_OK);
        CHECK(alien_ml_ffi_free(st, hre) == RT_FFI_OK);
        CHECK(alien_ml_ffi_free(st, him) == RT_FFI_OK);
        CHECK(alien_ml_ffi_free(st, hw) == RT_FFI_OK);

        /* 8-frame (nf=8) AVX-512 batch8 spread-trigger pin at n_fft=32 (M=16 -> genuinely runs AVX-512 M>=16 path!)
         * with exact boundary spectrum [0.5, 0, ..., 2^448 at bin 8, ..., -2^449 at bin 16] -> exact 0.5/32 = 0.015625! */
        double re_b8[8 * 17] = {0}, im_b8[8 * 17] = {0}, w32[32], out_b8[8 * 32] = {0};
        for (int i = 0; i < 32; ++i) w32[i] = 1.0;
        re_b8[3 * 17 + 0] = 0.5;
        re_b8[3 * 17 + 8] = ldexp(1.0, 448);
        re_b8[3 * 17 + 16] = -ldexp(1.0, 449);
        CHECK(alien_ml_ffi_upload(st, RT_FFI_F64, re_b8, 8 * 17, &hre) == RT_FFI_OK);
        CHECK(alien_ml_ffi_upload(st, RT_FFI_F64, im_b8, 8 * 17, &him) == RT_FFI_OK);
        CHECK(alien_ml_ffi_upload(st, RT_FFI_F64, w32, 32, &hw) == RT_FFI_OK);
        snprintf(cmd, sizeof(cmd), "CPU_ISTFT_F64 %llu %llu %llu 32 32 0 0",
                 (unsigned long long)hre, (unsigned long long)him, (unsigned long long)hw);
        ho = rpc_ok_u64(st, cmd);
        download_f64(st, ho, out_b8, 8 * 32);
        CHECK(fabs(out_b8[3 * 32 + 0] - 0.015625) <= 1e-15 && fabs(out_b8[3 * 32 + 4] - 0.015625) <= 1e-15);
        CHECK(alien_ml_ffi_free(st, ho) == RT_FFI_OK);
        CHECK(alien_ml_ffi_free(st, hre) == RT_FFI_OK);
        CHECK(alien_ml_ffi_free(st, him) == RT_FFI_OK);
        CHECK(alien_ml_ffi_free(st, hw) == RT_FFI_OK);

        /* Real bin-1 (k=1) fast-path test at n_fft=16 exercising j=1 non-trivial stage twiddle (M=8, q=2, j=1):
         * X[1] = 1.0 + i*1.0 (normal scale, stays on fast path) -> check ALL 16 samples against (cos - sin)/8! */
        double re16c[9] = { 0.0, 1.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0 };
        double im16c[9] = { 0.0, 1.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0 };
        double w16c[16], out16[16] = {0};
        for (int i = 0; i < 16; ++i) w16c[i] = 1.0;
        CHECK(alien_ml_ffi_upload(st, RT_FFI_F64, re16c, 9, &hre) == RT_FFI_OK);
        CHECK(alien_ml_ffi_upload(st, RT_FFI_F64, im16c, 9, &him) == RT_FFI_OK);
        CHECK(alien_ml_ffi_upload(st, RT_FFI_F64, w16c, 16, &hw) == RT_FFI_OK);
        snprintf(cmd, sizeof(cmd), "CPU_ISTFT_F64 %llu %llu %llu 16 16 0 0",
                 (unsigned long long)hre, (unsigned long long)him, (unsigned long long)hw);
        ho = rpc_ok_u64(st, cmd);
        download_f64(st, ho, out16, 16);
        for (int n = 0; n < 16; ++n) {
            double th = 2.0 * 3.14159265358979323846 * (double)n / 16.0;
            double exp_n = (cos(th) - sin(th)) / 8.0;
            CHECK(fabs(out16[n] - exp_n) <= 1e-14);
        }
        CHECK(alien_ml_ffi_free(st, ho) == RT_FFI_OK);
        CHECK(alien_ml_ffi_free(st, hre) == RT_FFI_OK);
        CHECK(alien_ml_ffi_free(st, him) == RT_FFI_OK);
        CHECK(alien_ml_ffi_free(st, hw) == RT_FFI_OK);
    }
    /* Regression: 4500-frame n_fft=4096 (> 32 MiB scratch!) late-NaN error MUST trim qd_scratch back to 0! */
    {
        int64_t nf = 4500, nb = 2049, nfft = 4096;
        double *re = (double *)calloc((size_t)(nf * nb), sizeof(double));
        double *im = (double *)calloc((size_t)(nf * nb), sizeof(double));
        double *w  = (double *)malloc((size_t)nfft * sizeof(double));
        CHECK(re && im && w);
        for (int64_t i = 0; i < nfft; ++i) w[i] = 1.0;
        re[(nf - 1) * nb + 10] = NAN;
        uint64_t hre = 0, him = 0, hw = 0;
        CHECK(alien_ml_ffi_upload(st, RT_FFI_F64, re, nf * nb, &hre) == RT_FFI_OK);
        CHECK(alien_ml_ffi_upload(st, RT_FFI_F64, im, nf * nb, &him) == RT_FFI_OK);
        CHECK(alien_ml_ffi_upload(st, RT_FFI_F64, w, nfft, &hw) == RT_FFI_OK);
        snprintf(cmd, sizeof(cmd), "CPU_ISTFT_F64 %llu %llu %llu 4096 1024 1 0",
                 (unsigned long long)hre, (unsigned long long)him, (unsigned long long)hw);
        rpc_expect_err(st, cmd);
#ifdef ALIEN_ML_RT_TEST_HOOKS
        extern size_t alien_ml_test_qd_scratch_cap(RtFfiState *handle);
        CHECK(alien_ml_test_qd_scratch_cap(st) == 0u);
#endif
        CHECK(alien_ml_ffi_free(st, hre) == RT_FFI_OK);
        CHECK(alien_ml_ffi_free(st, him) == RT_FFI_OK);
        CHECK(alien_ml_ffi_free(st, hw) == RT_FFI_OK);
        free(re); free(im); free(w);
    }
    CHECK(alien_ml_ffi_destroy(st) == RT_FFI_OK);
    printf("  [PASS] CPU_ISTFT_F64 1T==8T + subnormal DBL_TRUE_MIN/3e-320 + tiny-overlap + 4pt DBL_MAX + NOLA + 4500f >32MiB NaN trim\n");
}

/* Regression: ConvT2d Theta(k^2), 1x1*1023x1023 center-crop O(1), 0*NaN, left-clip UBSan, 'none' bias. */
static void test_conv_t2d_big_kernel_and_none_bias(RtFfiState *st) {
    const int64_t K = 128, K2 = K * K;
    float x0[1] = { 2.5f };
    float *w = (float *)malloc((size_t)K2 * sizeof(float));
    float *out = (float *)malloc((size_t)K2 * sizeof(float));
    CHECK(w && out);
    for (int64_t i = 0; i < K2; ++i) w[i] = (float)((i % 19) - 9) * 0.25f;
    uint64_t hx = 0, hw = 0;
    CHECK(alien_ml_ffi_upload(st, RT_FFI_F32, x0, 1, &hx) == RT_FFI_OK);
    CHECK(alien_ml_ffi_upload(st, RT_FFI_F32, w, K2, &hw) == RT_FFI_OK);
    char cmd[256];
    /* Use "none" absent-bias token  AND measure Theta(k^2) runtime (< 100 ms even under Valgrind!). */
    snprintf(cmd, sizeof(cmd), "CPU_CONV_TRANSPOSE2D_FWD %llu %llu none 1 1 1 1 1 128 128 0 0",
             (unsigned long long)hx, (unsigned long long)hw);
    struct timespec t0, t1;
    clock_gettime(CLOCK_MONOTONIC, &t0);
    uint64_t ho = rpc_ok_u64(st, cmd);
    clock_gettime(CLOCK_MONOTONIC, &t1);
    double ms = (t1.tv_sec - t0.tv_sec) * 1e3 + (t1.tv_nsec - t0.tv_nsec) * 1e-6;
    download_f32(st, ho, out, K2);
    for (int64_t i = 0; i < K2; ++i) CHECK(fabsf(out[i] - x0[0] * w[i]) <= 1e-6f);
    CHECK(ms < 100.0);
    CHECK(alien_ml_ffi_free(st, ho) == RT_FFI_OK);
    CHECK(alien_ml_ffi_free(st, hx) == RT_FFI_OK);
    CHECK(alien_ml_ffi_free(st, hw) == RT_FFI_OK);
    free(w); free(out);

    /* Regression: heavily cropped 1x1 * 1023x1023 (ph=pw=511 -> Hout=Wout=1) MUST touch only 1 tap (< 2 ms native, < 25 ms Valgrind). */
    const char *ldp = getenv("LD_PRELOAD");
    int under_vg = (ldp && strstr(ldp, "vgpreload") != NULL) ? 1 : 0;
    {
        const int64_t Kbig = 1023, Kbig2 = Kbig * Kbig;
        float x1[1] = { 3.25f }, y1[1] = { 0.0f };
        float *wb = (float *)calloc((size_t)Kbig2, sizeof(float));
        CHECK(wb != NULL);
        wb[511 * Kbig + 511] = -4.0f;
        uint64_t hxb = 0, hwb = 0;
        CHECK(alien_ml_ffi_upload(st, RT_FFI_F32, x1, 1, &hxb) == RT_FFI_OK);
        CHECK(alien_ml_ffi_upload(st, RT_FFI_F32, wb, Kbig2, &hwb) == RT_FFI_OK);
        snprintf(cmd, sizeof(cmd), "CPU_CONV_TRANSPOSE2D_FWD %llu %llu 0 1 1 1 1 1 1023 1023 511 511",
                 (unsigned long long)hxb, (unsigned long long)hwb);
        clock_gettime(CLOCK_MONOTONIC, &t0);
        uint64_t hob = rpc_ok_u64(st, cmd);
        clock_gettime(CLOCK_MONOTONIC, &t1);
        double ms_crop = (t1.tv_sec - t0.tv_sec) * 1e3 + (t1.tv_nsec - t0.tv_nsec) * 1e-6;
        download_f32(st, hob, y1, 1);
        CHECK(fabsf(y1[0] - (-13.0f)) <= 1e-6f);
        CHECK(ms_crop < (under_vg ? 25.0 : 2.0));
        CHECK(alien_ml_ffi_free(st, hob) == RT_FFI_OK);
        CHECK(alien_ml_ffi_free(st, hxb) == RT_FFI_OK);
        CHECK(alien_ml_ffi_free(st, hwb) == RT_FFI_OK);
        free(wb);
    }

    /* Regression: scatter post-accumulation bias (+2^24 + (-2^24) + 1.0f MUST equal 1.0f, never 0.0f!). */
    {
        float x2[2] = { 16777216.0f, -16777216.0f }; /* B=1, Cin=2, Hin=1, Win=1 */
        float w2[18], b1[1] = { 1.0f }, y9[9];       /* Cin=2, Cout=1, Kh=3, Kw=3 -> Hout=3, Wout=3 (scatter!) */
        for (int i = 0; i < 18; ++i) w2[i] = 1.0f;
        uint64_t hx2 = 0, hw2 = 0, hb1 = 0;
        CHECK(alien_ml_ffi_upload(st, RT_FFI_F32, x2, 2, &hx2) == RT_FFI_OK);
        CHECK(alien_ml_ffi_upload(st, RT_FFI_F32, w2, 18, &hw2) == RT_FFI_OK);
        CHECK(alien_ml_ffi_upload(st, RT_FFI_F32, b1, 1, &hb1) == RT_FFI_OK);
        snprintf(cmd, sizeof(cmd), "CPU_CONV_TRANSPOSE2D_FWD %llu %llu %llu 1 2 1 1 1 3 3 0 0",
                 (unsigned long long)hx2, (unsigned long long)hw2, (unsigned long long)hb1);
        uint64_t ho2 = rpc_ok_u64(st, cmd);
        download_f32(st, ho2, y9, 9);
        for (int i = 0; i < 9; ++i) CHECK(y9[i] == 1.0f);
        CHECK(alien_ml_ffi_free(st, ho2) == RT_FFI_OK);
        CHECK(alien_ml_ffi_free(st, hx2) == RT_FFI_OK);
        CHECK(alien_ml_ffi_free(st, hw2) == RT_FFI_OK);
        CHECK(alien_ml_ffi_free(st, hb1) == RT_FFI_OK);
    }

    /* Regression: flipped-GEMM shape (4x4, 3x3, ph=1, pw=1 -> ph2=1, pw2=1!) with +Inf corner weight MUST NOT
     * poison non-overlapping border outputs via artificial im2col 0 * +Inf = NaN! */
    {
        float x16[16], w9[9], y16[16];
        for (int i = 0; i < 16; ++i) x16[i] = 1.0f;
        for (int i = 0; i < 9; ++i) w9[i] = 1.0f;
        w9[0] = INFINITY; /* kh=0, kw=0 maps (ih,iw) -> (ih-1, iw-1), so row 3 & col 3 NEVER receive w9[0]! */
        uint64_t hx16 = 0, hw9 = 0;
        CHECK(alien_ml_ffi_upload(st, RT_FFI_F32, x16, 16, &hx16) == RT_FFI_OK);
        CHECK(alien_ml_ffi_upload(st, RT_FFI_F32, w9, 9, &hw9) == RT_FFI_OK);
        snprintf(cmd, sizeof(cmd), "CPU_CONV_TRANSPOSE2D_FWD %llu %llu 0 1 1 4 4 1 3 3 1 1",
                 (unsigned long long)hx16, (unsigned long long)hw9);
        uint64_t ho16 = rpc_ok_u64(st, cmd);
        download_f32(st, ho16, y16, 16);
        /* Bottom-right corner (3,3) gets only 4 finite taps (ih=2..3, iw=2..3 with kh>=1, kw>=1), NEVER w9[0]=Inf! */
        CHECK(isfinite(y16[3 * 4 + 3]) && fabsf(y16[3 * 4 + 3] - 4.0f) <= 1e-6f);
        CHECK(isinf(y16[0 * 4 + 0]) && y16[0 * 4 + 0] > 0.0f);
        /* Real active input zero * +Inf MUST still produce NaN! */
        x16[1 * 4 + 1] = 0.0f;
        uint64_t hx16z = 0;
        CHECK(alien_ml_ffi_upload(st, RT_FFI_F32, x16, 16, &hx16z) == RT_FFI_OK);
        snprintf(cmd, sizeof(cmd), "CPU_CONV_TRANSPOSE2D_FWD %llu %llu 0 1 1 4 4 1 3 3 1 1",
                 (unsigned long long)hx16z, (unsigned long long)hw9);
        uint64_t ho16z = rpc_ok_u64(st, cmd);
        download_f32(st, ho16z, y16, 16);
        CHECK(isnan(y16[0 * 4 + 0]));
        CHECK(isfinite(y16[3 * 4 + 3]) && fabsf(y16[3 * 4 + 3] - 4.0f) <= 1e-6f);
        CHECK(alien_ml_ffi_free(st, ho16) == RT_FFI_OK);
        CHECK(alien_ml_ffi_free(st, ho16z) == RT_FFI_OK);
        CHECK(alien_ml_ffi_free(st, hx16) == RT_FFI_OK);
        CHECK(alien_ml_ffi_free(st, hx16z) == RT_FFI_OK);
        CHECK(alien_ml_ffi_free(st, hw9) == RT_FFI_OK);
    }

    /* Regression: padded depthwise Conv1d L=1, K=8192, s=1, pad=8191 MUST run in O(K) (< 2 ms native, < 50 ms VG)! */
    {
        const int64_t Kdw = 8192;
        float xdw[1] = { 2.0f }, bdw[1] = { 0.5f };
        float *wdw = (float *)malloc((size_t)Kdw * sizeof(float));
        float *ydw = (float *)malloc((size_t)Kdw * sizeof(float));
        CHECK(wdw && ydw);
        for (int64_t i = 0; i < Kdw; ++i) wdw[i] = (float)(i % 13) - 6.0f;
        uint64_t hxd = 0, hwd = 0, hbd = 0;
        CHECK(alien_ml_ffi_upload(st, RT_FFI_F32, xdw, 1, &hxd) == RT_FFI_OK);
        CHECK(alien_ml_ffi_upload(st, RT_FFI_F32, wdw, Kdw, &hwd) == RT_FFI_OK);
        CHECK(alien_ml_ffi_upload(st, RT_FFI_F32, bdw, 1, &hbd) == RT_FFI_OK);
        snprintf(cmd, sizeof(cmd), "CPU_CONV1D_FWD %llu %llu %llu 1 1 1 1 8192 1 8191 1",
                 (unsigned long long)hxd, (unsigned long long)hwd, (unsigned long long)hbd);
        clock_gettime(CLOCK_MONOTONIC, &t0);
        uint64_t hod = rpc_ok_u64(st, cmd);
        clock_gettime(CLOCK_MONOTONIC, &t1);
        double ms_dw = (t1.tv_sec - t0.tv_sec) * 1e3 + (t1.tv_nsec - t0.tv_nsec) * 1e-6;
        download_f32(st, hod, ydw, Kdw);
        for (int64_t o = 0; o < Kdw; ++o) {
            float exp_v = 2.0f * wdw[8191 - o] + 0.5f;
            CHECK(fabsf(ydw[o] - exp_v) <= 1e-5f);
        }
        CHECK(ms_dw < (under_vg ? 50.0 : 5.0));
        CHECK(alien_ml_ffi_free(st, hod) == RT_FFI_OK);
        CHECK(alien_ml_ffi_free(st, hxd) == RT_FFI_OK);
        CHECK(alien_ml_ffi_free(st, hwd) == RT_FFI_OK);
        CHECK(alien_ml_ffi_free(st, hbd) == RT_FFI_OK);
        free(wdw); free(ydw);
    }

    /* Regression: explicit patch16 AVX-512 transpose + Cout-balanced non-zero bias Conv2d exactness test!
     * Shape: B=1, Cin=2, Hin=80, Win=80, Cout=54 (>= 6*8=48 -> balanced path!), Kh=16, Kw=16, s=16, p=0
     * -> Hout=Wout=5, Sout=25 (covers BOTH 16-wide AVX-512 transpose block j=0..15 AND scalar tail j=16..24!). */
    {
        const int64_t Cin = 2, H = 80, W = 80, Cout = 54, Kh = 16, Kw = 16, Ho = 5, Wo = 5, So = 25;
        float *xp = (float *)malloc((size_t)(Cin * H * W) * sizeof(float));
        float *wp = (float *)malloc((size_t)(Cout * Cin * Kh * Kw) * sizeof(float));
        float *bp = (float *)malloc((size_t)Cout * sizeof(float));
        float *yp = (float *)malloc((size_t)(Cout * So) * sizeof(float));
        CHECK(xp && wp && bp && yp);
        for (int64_t i = 0; i < Cin * H * W; ++i) xp[i] = (float)((i * 7 + 3) % 29 - 14) * 0.05f;
        for (int64_t i = 0; i < Cout * Cin * Kh * Kw; ++i) wp[i] = (float)((i * 11 + 5) % 23 - 11) * 0.03f;
        for (int64_t i = 0; i < Cout; ++i) bp[i] = (float)(i - 27) * 0.125f;
        uint64_t hxp = 0, hwp = 0, hbp = 0;
        CHECK(alien_ml_ffi_upload(st, RT_FFI_F32, xp, Cin * H * W, &hxp) == RT_FFI_OK);
        CHECK(alien_ml_ffi_upload(st, RT_FFI_F32, wp, Cout * Cin * Kh * Kw, &hwp) == RT_FFI_OK);
        CHECK(alien_ml_ffi_upload(st, RT_FFI_F32, bp, Cout, &hbp) == RT_FFI_OK);
        snprintf(cmd, sizeof(cmd), "CPU_CONV2D_FWD %llu %llu %llu 1 2 80 80 54 16 16 16 16 0 0",
                 (unsigned long long)hxp, (unsigned long long)hwp, (unsigned long long)hbp);
        uint64_t hop = rpc_ok_u64(st, cmd);
        download_f32(st, hop, yp, Cout * So);
        for (int64_t co = 0; co < Cout; ++co) {
            for (int64_t oh = 0; oh < Ho; ++oh) {
                for (int64_t ow = 0; ow < Wo; ++ow) {
                    double ref = 0.0;
                    for (int64_t ci = 0; ci < Cin; ++ci)
                        for (int64_t kh = 0; kh < Kh; ++kh)
                            for (int64_t kw = 0; kw < Kw; ++kw)
                                ref += (double)xp[(ci * H + oh * 16 + kh) * W + ow * 16 + kw] *
                                       (double)wp[((co * Cin + ci) * Kh + kh) * Kw + kw];
                    ref += (double)bp[co];
                    float got = yp[co * So + oh * Wo + ow];
                    CHECK(fabsf(got - (float)ref) <= 2e-4f);
                }
            }
        }
        CHECK(alien_ml_ffi_free(st, hop) == RT_FFI_OK);
        CHECK(alien_ml_ffi_free(st, hxp) == RT_FFI_OK);
        CHECK(alien_ml_ffi_free(st, hwp) == RT_FFI_OK);
        CHECK(alien_ml_ffi_free(st, hbp) == RT_FFI_OK);
        free(xp); free(wp); free(bp); free(yp);
    }

    /* Regression: 0.0f * NaN & 0.0f * Inf IEEE parity + left-clipped ih=0,iw=0,ph=1,pw=1 UBSan clean! */
    {
        float xz[1] = { 0.0f }, wn[25], yn[9];
        for (int i = 0; i < 25; ++i) wn[i] = (float)(i + 1);
        wn[6] = NAN; wn[7] = INFINITY; /* active inside [1..3] x [1..3] for ph=1, pw=1, Hout=Wout=3! */
        uint64_t hxz = 0, hwn = 0;
        CHECK(alien_ml_ffi_upload(st, RT_FFI_F32, xz, 1, &hxz) == RT_FFI_OK);
        CHECK(alien_ml_ffi_upload(st, RT_FFI_F32, wn, 25, &hwn) == RT_FFI_OK);
        snprintf(cmd, sizeof(cmd), "CPU_CONV_TRANSPOSE2D_FWD %llu %llu 0 1 1 1 1 1 5 5 1 1",
                 (unsigned long long)hxz, (unsigned long long)hwn);
        uint64_t hon = rpc_ok_u64(st, cmd);
        download_f32(st, hon, yn, 9);
        CHECK(isnan(yn[0]) && isnan(yn[1]) && yn[2] == 0.0f);
        CHECK(alien_ml_ffi_free(st, hon) == RT_FFI_OK);
        CHECK(alien_ml_ffi_free(st, hxz) == RT_FFI_OK);
        CHECK(alien_ml_ffi_free(st, hwn) == RT_FFI_OK);

        /* Also verify finite left-clipped ph=1, pw=1 exact values under Clang trap-UBSan! */
        float xf[1] = { 2.0f }, wf[25], yf[9];
        for (int i = 0; i < 25; ++i) wf[i] = (float)(i + 1);
        CHECK(alien_ml_ffi_upload(st, RT_FFI_F32, xf, 1, &hxz) == RT_FFI_OK);
        CHECK(alien_ml_ffi_upload(st, RT_FFI_F32, wf, 25, &hwn) == RT_FFI_OK);
        snprintf(cmd, sizeof(cmd), "CPU_CONV_TRANSPOSE2D_FWD %llu %llu 0 1 1 1 1 1 5 5 1 1",
                 (unsigned long long)hxz, (unsigned long long)hwn);
        hon = rpc_ok_u64(st, cmd);
        download_f32(st, hon, yf, 9);
        for (int r = 0; r < 3; ++r)
            for (int c2 = 0; c2 < 3; ++c2)
                CHECK(fabsf(yf[r * 3 + c2] - 2.0f * wf[(r + 1) * 5 + (c2 + 1)]) <= 1e-6f);
        CHECK(alien_ml_ffi_free(st, hon) == RT_FFI_OK);
        CHECK(alien_ml_ffi_free(st, hxz) == RT_FFI_OK);
        CHECK(alien_ml_ffi_free(st, hwn) == RT_FFI_OK);
    }

    /* Regression: 2x2 all-ones with 3x3 top-left +Inf weight and pad=(1,1) -> exact [Inf, 0, 0, 0]! */
    {
        float x4i[4] = { 1.0f, 1.0f, 1.0f, 1.0f };
        float w9i[9] = { INFINITY, 0.0f, 0.0f, 0.0f, 0.0f, 0.0f, 0.0f, 0.0f, 0.0f };
        float y4i[4] = {0};
        uint64_t hxi = 0, hwi = 0;
        CHECK(alien_ml_ffi_upload(st, RT_FFI_F32, x4i, 4, &hxi) == RT_FFI_OK);
        CHECK(alien_ml_ffi_upload(st, RT_FFI_F32, w9i, 9, &hwi) == RT_FFI_OK);
        snprintf(cmd, sizeof(cmd), "CPU_CONV_TRANSPOSE2D_FWD %llu %llu 0 1 1 2 2 1 3 3 1 1",
                 (unsigned long long)hxi, (unsigned long long)hwi);
        uint64_t hoi = rpc_ok_u64(st, cmd);
        download_f32(st, hoi, y4i, 4);
        CHECK(isinf(y4i[0]) && y4i[0] > 0.0f && y4i[1] == 0.0f && y4i[2] == 0.0f && y4i[3] == 0.0f);
        CHECK(alien_ml_ffi_free(st, hoi) == RT_FFI_OK);
        CHECK(alien_ml_ffi_free(st, hxi) == RT_FFI_OK);
        CHECK(alien_ml_ffi_free(st, hwi) == RT_FFI_OK);
    }

    /* Regression: dense Conv1d C=2, L=1, K=8192, pad=8191 (< 2 ms native) & dense Conv2d 1x1, K=128x128, pad=127 (< 2 ms native)! */
    {
        const int64_t Kd = 8192;
        float xd[2] = { 1.5f, -0.5f }, bd[2] = { 0.25f, -0.75f };
        float *wd = (float *)malloc((size_t)(4 * Kd) * sizeof(float));
        float *yd = (float *)malloc((size_t)(2 * Kd) * sizeof(float));
        CHECK(wd && yd);
        for (int64_t i = 0; i < 4 * Kd; ++i) wd[i] = (float)((i % 11) - 5) * 0.25f;
        uint64_t hxd = 0, hwd = 0, hbd = 0;
        CHECK(alien_ml_ffi_upload(st, RT_FFI_F32, xd, 2, &hxd) == RT_FFI_OK);
        CHECK(alien_ml_ffi_upload(st, RT_FFI_F32, wd, 4 * Kd, &hwd) == RT_FFI_OK);
        CHECK(alien_ml_ffi_upload(st, RT_FFI_F32, bd, 2, &hbd) == RT_FFI_OK);
        snprintf(cmd, sizeof(cmd), "CPU_CONV1D_FWD %llu %llu %llu 1 2 1 2 8192 1 8191 1",
                 (unsigned long long)hxd, (unsigned long long)hwd, (unsigned long long)hbd);
        clock_gettime(CLOCK_MONOTONIC, &t0);
        uint64_t hod = rpc_ok_u64(st, cmd);
        clock_gettime(CLOCK_MONOTONIC, &t1);
        double ms_d1 = (t1.tv_sec - t0.tv_sec) * 1e3 + (t1.tv_nsec - t0.tv_nsec) * 1e-6;
        download_f32(st, hod, yd, 2 * Kd);
        for (int64_t co = 0; co < 2; ++co) {
            for (int64_t o = 0; o < Kd; ++o) {
                int64_t kk = 8191 - o;
                float exp_v = xd[0] * wd[(co * 2 + 0) * Kd + kk] + xd[1] * wd[(co * 2 + 1) * Kd + kk] + bd[co];
                CHECK(fabsf(yd[co * Kd + o] - exp_v) <= 1e-5f);
            }
        }
        CHECK(ms_d1 < (under_vg ? 50.0 : 5.0));
        CHECK(alien_ml_ffi_free(st, hod) == RT_FFI_OK);
        CHECK(alien_ml_ffi_free(st, hxd) == RT_FFI_OK);
        CHECK(alien_ml_ffi_free(st, hwd) == RT_FFI_OK);
        CHECK(alien_ml_ffi_free(st, hbd) == RT_FFI_OK);
        free(wd); free(yd);

        const int64_t K2d = 128, K2d2 = K2d * K2d;
        float x2d[1] = { 3.0f }, b2d[1] = { 0.5f };
        float *w2d = (float *)malloc((size_t)K2d2 * sizeof(float));
        float *y2d = (float *)malloc((size_t)K2d2 * sizeof(float));
        CHECK(w2d && y2d);
        for (int64_t i = 0; i < K2d2; ++i) w2d[i] = (float)((i % 17) - 8) * 0.25f;
        uint64_t hx2 = 0, hw2 = 0, hb2 = 0;
        CHECK(alien_ml_ffi_upload(st, RT_FFI_F32, x2d, 1, &hx2) == RT_FFI_OK);
        CHECK(alien_ml_ffi_upload(st, RT_FFI_F32, w2d, K2d2, &hw2) == RT_FFI_OK);
        CHECK(alien_ml_ffi_upload(st, RT_FFI_F32, b2d, 1, &hb2) == RT_FFI_OK);
        snprintf(cmd, sizeof(cmd), "CPU_CONV2D_FWD %llu %llu %llu 1 1 1 1 1 128 128 1 1 127 127",
                 (unsigned long long)hx2, (unsigned long long)hw2, (unsigned long long)hb2);
        clock_gettime(CLOCK_MONOTONIC, &t0);
        uint64_t ho2 = rpc_ok_u64(st, cmd);
        clock_gettime(CLOCK_MONOTONIC, &t1);
        double ms_d2 = (t1.tv_sec - t0.tv_sec) * 1e3 + (t1.tv_nsec - t0.tv_nsec) * 1e-6;
        download_f32(st, ho2, y2d, K2d2);
        for (int64_t r = 0; r < K2d; ++r)
            for (int64_t c2 = 0; c2 < K2d; ++c2) {
                float exp_v = x2d[0] * w2d[(127 - r) * K2d + (127 - c2)] + b2d[0];
                CHECK(fabsf(y2d[r * K2d + c2] - exp_v) <= 1e-5f);
            }
        CHECK(ms_d2 < (under_vg ? 50.0 : 5.0));
        CHECK(alien_ml_ffi_free(st, ho2) == RT_FFI_OK);
        CHECK(alien_ml_ffi_free(st, hx2) == RT_FFI_OK);
        CHECK(alien_ml_ffi_free(st, hw2) == RT_FFI_OK);
        CHECK(alien_ml_ffi_free(st, hb2) == RT_FFI_OK);
        free(w2d); free(y2d);
    }

#ifdef ALIEN_ML_RT_TEST_HOOKS
    /* Regression: pin rt_qd_scratch_trim on Cout-balanced Conv2d early-return path (> 32 MiB wf_bytes!).
     * ConvT2d Cin=1024, Cout=4500, Kh=2, Kw=1, Hin=2, Win=2, ph=1, pw=0 -> Hout=2, Wout=2, ph2=0, pw2=0,
     * wf_bytes=36.86 MiB > 32 MiB AND enters rt_pr1_conv2d_gemm_co_worker early-return! */
    {
        extern size_t alien_ml_test_qd_scratch_cap(RtFfiState *handle);
        const int64_t Cin = 1024, Cout = 4500;
        float *xb = (float *)calloc((size_t)(Cin * 4), sizeof(float));
        float *wb = (float *)calloc((size_t)(Cin * Cout * 2), sizeof(float));
        CHECK(xb && wb);
        xb[0] = 1.0f; wb[0] = 2.0f;
        uint64_t hxb = 0, hwb = 0;
        CHECK(alien_ml_ffi_upload(st, RT_FFI_F32, xb, Cin * 4, &hxb) == RT_FFI_OK);
        CHECK(alien_ml_ffi_upload(st, RT_FFI_F32, wb, Cin * Cout * 2, &hwb) == RT_FFI_OK);
        snprintf(cmd, sizeof(cmd), "CPU_CONV_TRANSPOSE2D_FWD %llu %llu 0 1 1024 2 2 4500 2 1 1 0",
                 (unsigned long long)hxb, (unsigned long long)hwb);
        uint64_t hob = rpc_ok_u64(st, cmd);
        CHECK(alien_ml_test_qd_scratch_cap(st) == 0u);
        CHECK(alien_ml_ffi_free(st, hob) == RT_FFI_OK);
        CHECK(alien_ml_ffi_free(st, hxb) == RT_FFI_OK);
        CHECK(alien_ml_ffi_free(st, hwb) == RT_FFI_OK);
        free(xb); free(wb);
    }
#endif

    /* Regression: * (a) stride=INT64_MAX overflow-safe Conv1d & Conv2d under Clang trap-UBSan,
     * (b) pure-padding 0-active-tap Conv1d & Conv2d skipping Cin & returning exact bias,
     * (c) channel-heavy Conv1d (Cin=128, Cout=128, L=48, K=100, pad=50) staying on AVX-512 GEMM! */
    {
        float x4[4] = { 1.0f, 2.0f, 3.0f, 4.0f }, w3[3] = { 0.5f, 1.0f, -0.5f }, b1[1] = { 7.0f };
        uint64_t hx = 0, hw = 0, hb = 0;
        CHECK(alien_ml_ffi_upload(st, RT_FFI_F32, x4, 4, &hx) == RT_FFI_OK);
        CHECK(alien_ml_ffi_upload(st, RT_FFI_F32, w3, 3, &hw) == RT_FFI_OK);
        CHECK(alien_ml_ffi_upload(st, RT_FFI_F32, b1, 1, &hb) == RT_FFI_OK);
        snprintf(cmd, sizeof(cmd), "CPU_CONV1D_FWD %llu %llu %llu 1 1 4 1 3 9223372036854775807 1 1",
                 (unsigned long long)hx, (unsigned long long)hw, (unsigned long long)hb);
        uint64_t ho = rpc_ok_u64(st, cmd);
        float y1[1] = {0};
        download_f32(st, ho, y1, 1);
        CHECK(fabsf(y1[0] - (1.0f * 1.0f + 2.0f * -0.5f + 7.0f)) <= 1e-5f);
        CHECK(alien_ml_ffi_free(st, ho) == RT_FFI_OK);
        CHECK(alien_ml_ffi_free(st, hx) == RT_FFI_OK);
        CHECK(alien_ml_ffi_free(st, hw) == RT_FFI_OK);
        CHECK(alien_ml_ffi_free(st, hb) == RT_FFI_OK);

        float x16[16], w9[9];
        for (int i = 0; i < 16; ++i) x16[i] = (float)(i + 1);
        for (int i = 0; i < 9; ++i) w9[i] = 1.0f;
        CHECK(alien_ml_ffi_upload(st, RT_FFI_F32, x16, 16, &hx) == RT_FFI_OK);
        CHECK(alien_ml_ffi_upload(st, RT_FFI_F32, w9, 9, &hw) == RT_FFI_OK);
        CHECK(alien_ml_ffi_upload(st, RT_FFI_F32, b1, 1, &hb) == RT_FFI_OK);
        snprintf(cmd, sizeof(cmd), "CPU_CONV2D_FWD %llu %llu %llu 1 1 4 4 1 3 3 9223372036854775807 9223372036854775807 1 1",
                 (unsigned long long)hx, (unsigned long long)hw, (unsigned long long)hb);
        ho = rpc_ok_u64(st, cmd);
        download_f32(st, ho, y1, 1);
        CHECK(fabsf(y1[0] - (1.0f + 2.0f + 5.0f + 6.0f + 7.0f)) <= 1e-5f);
        CHECK(alien_ml_ffi_free(st, ho) == RT_FFI_OK);
        CHECK(alien_ml_ffi_free(st, hx) == RT_FFI_OK);
        CHECK(alien_ml_ffi_free(st, hw) == RT_FFI_OK);
        CHECK(alien_ml_ffi_free(st, hb) == RT_FFI_OK);

        /* Pure-padding 0-active-tap Conv1d (L=16, K=16, pad=31, st=62 -> Lout=2, both windows strictly outside [0,16)!) */
        float w16[16], b35[1] = { 3.5f }, y2[2] = {0};
        for (int i = 0; i < 16; ++i) w16[i] = 100.0f;
        CHECK(alien_ml_ffi_upload(st, RT_FFI_F32, x16, 16, &hx) == RT_FFI_OK);
        CHECK(alien_ml_ffi_upload(st, RT_FFI_F32, w16, 16, &hw) == RT_FFI_OK);
        CHECK(alien_ml_ffi_upload(st, RT_FFI_F32, b35, 1, &hb) == RT_FFI_OK);
        snprintf(cmd, sizeof(cmd), "CPU_CONV1D_FWD %llu %llu %llu 1 1 16 1 16 62 31 1",
                 (unsigned long long)hx, (unsigned long long)hw, (unsigned long long)hb);
        ho = rpc_ok_u64(st, cmd);
        download_f32(st, ho, y2, 2);
        CHECK(y2[0] == 3.5f && y2[1] == 3.5f);
        CHECK(alien_ml_ffi_free(st, ho) == RT_FFI_OK);
        CHECK(alien_ml_ffi_free(st, hx) == RT_FFI_OK);
        CHECK(alien_ml_ffi_free(st, hw) == RT_FFI_OK);
        CHECK(alien_ml_ffi_free(st, hb) == RT_FFI_OK);

        /* Pure-padding 0-active-tap Conv2d (H=W=8, Kh=Kw=8, ph=pw=15, sh=sw=30 -> 2x2 all bias!) */
        float x64[64], w64[64], bm125[1] = { -1.25f }, y4p[4] = {0};
        for (int i = 0; i < 64; ++i) { x64[i] = 10.0f; w64[i] = 20.0f; }
        CHECK(alien_ml_ffi_upload(st, RT_FFI_F32, x64, 64, &hx) == RT_FFI_OK);
        CHECK(alien_ml_ffi_upload(st, RT_FFI_F32, w64, 64, &hw) == RT_FFI_OK);
        CHECK(alien_ml_ffi_upload(st, RT_FFI_F32, bm125, 1, &hb) == RT_FFI_OK);
        snprintf(cmd, sizeof(cmd), "CPU_CONV2D_FWD %llu %llu %llu 1 1 8 8 1 8 8 30 30 15 15",
                 (unsigned long long)hx, (unsigned long long)hw, (unsigned long long)hb);
        ho = rpc_ok_u64(st, cmd);
        download_f32(st, ho, y4p, 4);
        for (int i = 0; i < 4; ++i) CHECK(y4p[i] == -1.25f);
        CHECK(alien_ml_ffi_free(st, ho) == RT_FFI_OK);
        CHECK(alien_ml_ffi_free(st, hx) == RT_FFI_OK);
        CHECK(alien_ml_ffi_free(st, hw) == RT_FFI_OK);
        CHECK(alien_ml_ffi_free(st, hb) == RT_FFI_OK);

        /* Non-depthwise (Cin=2, Cout=1) boundary-only sparse Conv1d (L=1000, K=1000, pad=999, st=1998 -> Lout=2, exact act_taps=2)
         * AND channel-heavy Conv1d (Cin=128, Cout=128, L=48, K=100, pad=50 -> stays on AVX-512 GEMM!). */
        float *x1k = (float *)calloc(2000, sizeof(float));
        float *w1k = (float *)calloc(2000, sizeof(float));
        CHECK(x1k && w1k);
        x1k[0] = 3.0f; x1k[999] = -2.0f; x1k[1000] = 1.5f; x1k[1999] = 4.0f;
        w1k[999] = 4.0f; w1k[0] = 5.0f; w1k[1999] = 2.0f; w1k[1000] = -3.0f;
        CHECK(alien_ml_ffi_upload(st, RT_FFI_F32, x1k, 2000, &hx) == RT_FFI_OK);
        CHECK(alien_ml_ffi_upload(st, RT_FFI_F32, w1k, 2000, &hw) == RT_FFI_OK);
        snprintf(cmd, sizeof(cmd), "CPU_CONV1D_FWD %llu %llu 0 1 2 1000 1 1000 1998 999 1",
                 (unsigned long long)hx, (unsigned long long)hw);
        ho = rpc_ok_u64(st, cmd);
        download_f32(st, ho, y2, 2);
        CHECK(fabsf(y2[0] - (3.0f * 4.0f + 1.5f * 2.0f)) <= 1e-5f &&
              fabsf(y2[1] - (-2.0f * 5.0f + 4.0f * -3.0f)) <= 1e-5f);
        CHECK(alien_ml_ffi_free(st, ho) == RT_FFI_OK);
        CHECK(alien_ml_ffi_free(st, hx) == RT_FFI_OK);
        CHECK(alien_ml_ffi_free(st, hw) == RT_FFI_OK);
        free(x1k); free(w1k);

        if (!under_vg) {
            const int64_t Cin_h = 128, Cout_h = 128, L_h = 48, K_h = 100;
            float *xh = (float *)calloc((size_t)(Cin_h * L_h), sizeof(float));
            float *wh = (float *)calloc((size_t)(Cout_h * Cin_h * K_h), sizeof(float));
            float *yh = (float *)malloc((size_t)(Cout_h * 49) * sizeof(float));
            CHECK(xh && wh && yh);
            for (int64_t ci = 0; ci < Cin_h; ++ci) xh[ci * L_h + 0] = 1.0f;
            for (int64_t co = 0; co < Cout_h; ++co) wh[(co * Cin_h + 0) * K_h + 50] = (float)(co + 1) * 0.25f;
            CHECK(alien_ml_ffi_upload(st, RT_FFI_F32, xh, Cin_h * L_h, &hx) == RT_FFI_OK);
            CHECK(alien_ml_ffi_upload(st, RT_FFI_F32, wh, Cout_h * Cin_h * K_h, &hw) == RT_FFI_OK);
            snprintf(cmd, sizeof(cmd), "CPU_CONV1D_FWD %llu %llu 0 1 128 48 128 100 1 50 1",
                     (unsigned long long)hx, (unsigned long long)hw);
            clock_gettime(CLOCK_MONOTONIC, &t0);
            ho = rpc_ok_u64(st, cmd);
            clock_gettime(CLOCK_MONOTONIC, &t1);
            double ms_ch = (t1.tv_sec - t0.tv_sec) * 1e3 + (t1.tv_nsec - t0.tv_nsec) * 1e-6;
            download_f32(st, ho, yh, Cout_h * 49);
            for (int64_t co = 0; co < Cout_h; ++co)
                CHECK(fabsf(yh[co * 49 + 0] - (float)(co + 1) * 0.25f) <= 1e-4f);
            CHECK(ms_ch < 50.0);
            CHECK(alien_ml_ffi_free(st, ho) == RT_FFI_OK);
            CHECK(alien_ml_ffi_free(st, hx) == RT_FFI_OK);
            CHECK(alien_ml_ffi_free(st, hw) == RT_FFI_OK);
            free(xh); free(wh); free(yh);
        }
    }

    /* Verify "none" bias accepted on Conv1d and Conv2d too. */
    float x4[4] = { 1.0f, 2.0f, 3.0f, 4.0f }, w1[1] = { 3.0f };
    uint64_t hx4 = 0, hw1 = 0;
    CHECK(alien_ml_ffi_upload(st, RT_FFI_F32, x4, 4, &hx4) == RT_FFI_OK);
    CHECK(alien_ml_ffi_upload(st, RT_FFI_F32, w1, 1, &hw1) == RT_FFI_OK);
    snprintf(cmd, sizeof(cmd), "CPU_CONV1D_FWD %llu %llu none 1 1 4 1 1 1 0 1",
             (unsigned long long)hx4, (unsigned long long)hw1);
    uint64_t h1 = rpc_ok_u64(st, cmd);
    snprintf(cmd, sizeof(cmd), "CPU_CONV2D_FWD %llu %llu none 1 1 2 2 1 1 1 1 1 0 0",
             (unsigned long long)hx4, (unsigned long long)hw1);
    uint64_t h2 = rpc_ok_u64(st, cmd);
    CHECK(alien_ml_ffi_free(st, h1) == RT_FFI_OK);
    CHECK(alien_ml_ffi_free(st, h2) == RT_FFI_OK);
    CHECK(alien_ml_ffi_free(st, hx4) == RT_FFI_OK);
    CHECK(alien_ml_ffi_free(st, hw1) == RT_FFI_OK);
    printf("  [PASS] ConvTranspose2d 1x1*128x128 (%.2f ms) + 1x1*1023x1023 crop + 0*NaN + left-clip UBSan + 'none' bias\n", ms);
}

/* Regression: SAFETENSORS_LOAD_INTO atomic rollback + read-only TBE_MMAP_OPEN write guard. */
static void test_readonly_and_load_into_atomic(RtFfiState *st) {
    char p_st[256], p_mm[256];
    float fdat[64];
    for (int i = 0; i < 64; ++i) fdat[i] = 100.0f + (float)i;
    int fd_st = make_tmp_st_path(p_st, sizeof(p_st));
    const char *hdr = "{\"w\":{\"dtype\":\"F32\",\"shape\":[64],\"data_offsets\":[0,256]}}";
    uint64_t hlen = (uint64_t)strlen(hdr);
    CHECK(write(fd_st, &hlen, 8) == 8);
    CHECK(write(fd_st, hdr, (size_t)hlen) == (ssize_t)hlen);
    CHECK(write(fd_st, fdat, sizeof(fdat)) == (ssize_t)sizeof(fdat));
    close(fd_st);
    int fd_mm = make_tmp_st_path(p_mm, sizeof(p_mm));
    CHECK(write(fd_mm, fdat, sizeof(fdat)) == (ssize_t)sizeof(fdat));
    close(fd_mm);
    char cmd[512];
    snprintf(cmd, sizeof(cmd), "SAFETENSORS_OPEN %s", p_st);
    uint64_t fid = rpc_ok_u64(st, cmd);
    /* Verify read-only TBE_MMAP_OPEN slot rejects mutators (FILL and SAFETENSORS_LOAD_INTO). */
    snprintf(cmd, sizeof(cmd), "TBE_MMAP_OPEN %s f32 64 0", p_mm);
    uint64_t hro = rpc_ok_u64(st, cmd);
    RtFfiTensorView tv;
    CHECK(alien_ml_ffi_tensor_view(st, hro, &tv) == RT_FFI_OK && tv.read_only == 1);
    snprintf(cmd, sizeof(cmd), "SAFETENSORS_LOAD_INTO %llu w %llu 0",
             (unsigned long long)fid, (unsigned long long)hro);
    rpc_expect_err(st, cmd);
    snprintf(cmd, sizeof(cmd), "FILL %llu 1.0", (unsigned long long)hro);
    rpc_expect_err(st, cmd);
    CHECK(alien_ml_ffi_free(st, hro) == RT_FFI_OK);
#ifdef ALIEN_ML_RT_TEST_HOOKS
    /* Deterministic mid-transfer short-pread fault injection: SAFETENSORS_LOAD_INTO must leave sentinel untouched! */
    extern size_t g_rt_st_test_fail_after_bytes;
    float sent[64], after[64];
    for (int i = 0; i < 64; ++i) sent[i] = -777.5f - (float)i;
    uint64_t hdst = 0;
    CHECK(alien_ml_ffi_upload(st, RT_FFI_F32, sent, 64, &hdst) == RT_FFI_OK);
    g_rt_st_test_fail_after_bytes = 64u; /* fail after 16 floats have been pread! */
    snprintf(cmd, sizeof(cmd), "SAFETENSORS_LOAD_INTO %llu w %llu 0",
             (unsigned long long)fid, (unsigned long long)hdst);
    rpc_expect_err(st, cmd);
    g_rt_st_test_fail_after_bytes = 0u;
    download_f32(st, hdst, after, 64);
    CHECK(memcmp(sent, after, sizeof(sent)) == 0);
    /* Re-run without fault: succeeds cleanly! */
    rpc_ok_void(st, cmd);
    download_f32(st, hdst, after, 64);
    CHECK(memcmp(fdat, after, sizeof(fdat)) == 0);
    CHECK(alien_ml_ffi_free(st, hdst) == RT_FFI_OK);
#endif
    snprintf(cmd, sizeof(cmd), "SAFETENSORS_CLOSE %llu", (unsigned long long)fid);
    rpc_ok_void(st, cmd);
    unlink(p_st);
    unlink(p_mm);
    printf("  [PASS] rt_slot_is_readonly rejection + SAFETENSORS_LOAD_INTO atomic rollback\n");
}

/* Validly-typed wire-dim negative & INT64_MAX overflow rejection across ALL PR #1 verbs. */
static void test_wire_dim_overflows(RtFfiState *st) {
    float xf[16] = {0}, wf1[1] = {1.0f}, wf9[9] = {1.0f};
    double xd[12] = { 1.0, 0.0, 0.0, 1.0, 0.0, 0.0, 1.0, 0.0, 0.0, 1.0, 0.0, 0.0 };
    double xw[4] = { 1.0, 1.0, 1.0, 1.0 };
    uint64_t hxf = 0, hwf1 = 0, hwf9 = 0, hxd = 0, hxw = 0;
    CHECK(alien_ml_ffi_upload(st, RT_FFI_F32, xf, 16, &hxf) == RT_FFI_OK);
    CHECK(alien_ml_ffi_upload(st, RT_FFI_F32, wf1, 1, &hwf1) == RT_FFI_OK);
    CHECK(alien_ml_ffi_upload(st, RT_FFI_F32, wf9, 9, &hwf9) == RT_FFI_OK);
    CHECK(alien_ml_ffi_upload(st, RT_FFI_F64, xd, 12, &hxd) == RT_FFI_OK);
    CHECK(alien_ml_ffi_upload(st, RT_FFI_F64, xw, 4, &hxw) == RT_FFI_OK);
    char cmd[256];
    snprintf(cmd, sizeof(cmd), "CPU_PAD_1D %llu 1 16 9223372036854775807 0 0", (unsigned long long)hxf);
    rpc_expect_err(st, cmd);
    snprintf(cmd, sizeof(cmd), "CPU_PAD_2D %llu 1 4 4 -1 0 0", (unsigned long long)hxf);
    rpc_expect_err(st, cmd);
    snprintf(cmd, sizeof(cmd), "CPU_ROPE_INTERLEAVED %llu %llu %llu 1 1 9223372036854775807 0",
             (unsigned long long)hxf, (unsigned long long)hxf, (unsigned long long)hxf);
    rpc_expect_err(st, cmd);
    snprintf(cmd, sizeof(cmd), "CPU_SDPA_BIAS_FWD %llu %llu %llu %llu 1 4 4 4 0 0.5 0 9223372036854775807 1",
             (unsigned long long)hxf, (unsigned long long)hxf, (unsigned long long)hxf, (unsigned long long)hxf);
    rpc_expect_err(st, cmd);
    /* Validly-sized weight (1x1x1=1) so pad=INT64_MAX specifically hits __builtin_add_overflow(Lin, pad)! */
    snprintf(cmd, sizeof(cmd), "CPU_CONV1D_FWD %llu %llu 0 1 1 16 1 1 1 9223372036854775807 1",
             (unsigned long long)hxf, (unsigned long long)hwf1);
    rpc_expect_err(st, cmd);
    /* Validly-sized weight (1x1x3x3=9) so B=-1 specifically hits B < 1! */
    snprintf(cmd, sizeof(cmd), "CPU_CONV2D_FWD %llu %llu 0 -1 1 4 4 1 3 3 1 1 0 0",
             (unsigned long long)hxf, (unsigned long long)hwf9);
    rpc_expect_err(st, cmd);
    snprintf(cmd, sizeof(cmd), "CPU_CONV_TRANSPOSE2D_FWD %llu %llu 0 1 1 4 4 1 -3 3 0 0",
             (unsigned long long)hxf, (unsigned long long)hwf9);
    rpc_expect_err(st, cmd);
    snprintf(cmd, sizeof(cmd), "CPU_CONV_TRANSPOSE2D_FWD %llu %llu 0 1 1 4 4 1 3 3 9223372036854775807 0",
             (unsigned long long)hxf, (unsigned long long)hwf9);
    rpc_expect_err(st, cmd);
    /* Validly-sized 4-frame n_fft=4 spectrum (12 f64s) and window (4 f64s) so req_len=INT64_MAX hits length guard! */
    snprintf(cmd, sizeof(cmd), "CPU_ISTFT_F64 %llu %llu %llu 4 2 1 9223372036854775807",
             (unsigned long long)hxd, (unsigned long long)hxd, (unsigned long long)hxw);
    rpc_expect_err(st, cmd);
    CHECK(alien_ml_ffi_free(st, hxf) == RT_FFI_OK);
    CHECK(alien_ml_ffi_free(st, hwf1) == RT_FFI_OK);
    CHECK(alien_ml_ffi_free(st, hwf9) == RT_FFI_OK);
    CHECK(alien_ml_ffi_free(st, hxd) == RT_FFI_OK);
    CHECK(alien_ml_ffi_free(st, hxw) == RT_FFI_OK);
    printf("  [PASS] Validly-typed wire-dim negative & INT64_MAX overflow rejection (all 8 PR #1 verbs)\n");
}

int main(void) {
    test_fork_foreign_deleter_safety();
    test_istft_hardening_and_determinism();
    RtFfiState *st = alien_ml_ffi_create("cpu", 8);
    CHECK(st != NULL);
    test_sdpa_causal_and_edges(st);
    test_conv1d_stride2_guard_page(st);
    test_conv_t2d_big_kernel_and_none_bias(st);
    test_dlpack_plan_run_ptrs_and_allowlist(st);
    test_safetensors_snapshot_and_truncations(st);
    test_readonly_and_load_into_atomic(st);
    test_wire_dim_overflows(st);
    int64_t ls = -1, lb = -1, bl = -1;
    CHECK(alien_ml_ffi_stats(st, &ls, &lb, &bl) == RT_FFI_OK);
    CHECK(ls == 0 && lb == 0);
    CHECK(alien_ml_ffi_destroy(st) == RT_FFI_OK);
    printf("M43_PR1_CPU_OPS_C_PASSED\n");
    return 0;
}
