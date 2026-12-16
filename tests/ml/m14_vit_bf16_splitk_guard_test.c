/* Unit test for rt_vit_bf16_bad_splitk() fail-closed & reduction-scheme gating in ext/ml/rt_cuda_vit_fused.h.
 * Compiled and executed by tests/ml/m14_vit_parity_test.aln against the real runtime translation unit. */

#define ALIEN_ML_RT_LIBRARY 1

#if defined(__GNUC__) || defined(__clang__)
#pragma GCC diagnostic push
#pragma GCC diagnostic ignored "-Wunused-function"
#endif
#include "alien_ml_rt.c"
#if defined(__GNUC__) || defined(__clang__)
#pragma GCC diagnostic pop
#endif

#include <stdio.h>
#include <stdlib.h>

typedef struct {
    int32_t sk;
    uint32_t red;
    cublasStatus_t sk_status;
    cublasStatus_t red_status;
    size_t sk_written;
    size_t red_written;
} MockAlgoCfg;

static MockAlgoCfg g_mock;

enum { MOCK_CUBLAS_ERR = 7 };

static cublasStatus_t mock_algo_cfg_get(const RtLtAlgo *algo, int attr, void *buf, size_t size_in_bytes,
                                        size_t *size_written) {
    (void)algo;
    if (attr == RT_LT_ALGO_SPLITK_NUM) {
        if (g_mock.sk_status != CUBLAS_STATUS_SUCCESS) return g_mock.sk_status;
        if (buf && size_in_bytes >= sizeof(int32_t)) memcpy(buf, &g_mock.sk, sizeof(int32_t));
        if (size_written) *size_written = g_mock.sk_written;
        return CUBLAS_STATUS_SUCCESS;
    }
    if (attr == RT_LT_ALGO_REDUCTION_SCHEME) {
        if (g_mock.red_status != CUBLAS_STATUS_SUCCESS) return g_mock.red_status;
        if (buf && size_in_bytes >= sizeof(uint32_t)) memcpy(buf, &g_mock.red, sizeof(uint32_t));
        if (size_written) *size_written = g_mock.red_written;
        return CUBLAS_STATUS_SUCCESS;
    }
    return (cublasStatus_t)MOCK_CUBLAS_ERR;
}

/* Mock clock & CUDA/cuBLASLt callbacks for testing hard-deadline & finalist-error handling. */
static int64_t g_mock_now_ns = 0;
static int64_t g_mock_step_ns = 30000000LL; /* 30 ms per simulated matmul */
static int64_t g_mock_sync_step_ns = 0;     /* optional advance inside cuEventSynchronize */
static int g_mock_matmuls = 0;
static int g_mock_matmuls_after_deadline = 0;
static int64_t g_mock_deadline_ns = 0;
static uint64_t g_mock_fail_algo_tag = 0;   /* non-zero: fail mock_lt_matmul when algo->data[0] matches */
static float g_mock_elapsed_ms = 1.0f;

static int64_t mock_clock_ns(void) { return g_mock_now_ns; }

static cublasStatus_t mock_lt_matmul(RtLtHandle h, RtLtOp op, const void *alpha, const void *a,
                                     RtLtLayout ad, const void *b, RtLtLayout bd, const void *beta,
                                     const void *c, RtLtLayout cd, void *d, RtLtLayout dd,
                                     const RtLtAlgo *algo, void *ws, size_t ws_bytes, CUstream stream) {
    (void)h; (void)op; (void)alpha; (void)a; (void)ad; (void)b; (void)bd; (void)beta;
    (void)c; (void)cd; (void)d; (void)dd; (void)ws; (void)ws_bytes; (void)stream;
    if (g_mock_deadline_ns > 0 && g_mock_now_ns >= g_mock_deadline_ns) ++g_mock_matmuls_after_deadline;
    ++g_mock_matmuls;
    g_mock_now_ns += g_mock_step_ns;
    if (g_mock_fail_algo_tag != 0 && algo && algo->data[0] == g_mock_fail_algo_tag) {
        return (cublasStatus_t)13; /* CUBLAS_STATUS_EXECUTION_FAILED */
    }
    return CUBLAS_STATUS_SUCCESS;
}

static CUresult mock_event_record(CUevent ev, CUstream stream) {
    (void)ev; (void)stream;
    return CUDA_SUCCESS;
}
static CUresult mock_event_sync(CUevent ev) {
    (void)ev;
    g_mock_now_ns += g_mock_sync_step_ns;
    return CUDA_SUCCESS;
}
static CUresult mock_event_elapsed(float *ms, CUevent e0, CUevent e1) {
    (void)e0; (void)e1;
    *ms = g_mock_elapsed_ms;
    return CUDA_SUCCESS;
}

static void expect_eq(const char *name, bool got, bool want) {
    if (got != want) {
        fprintf(stderr, "[FAIL] %s: got=%d want=%d\n", name, (int)got, (int)want);
        exit(1);
    }
}

int main(void) {
    struct RtCublasLt lt;
    RtLtAlgo algo;
    memset(&lt, 0, sizeof(lt));
    memset(&algo, 0, sizeof(algo));

    /* 1. Non-BF16 output is never rejected even if lt is NULL. */
    expect_eq("f32_null_lt", rt_vit_bf16_bad_splitk(NULL, &algo, DT_F32), false);

    /* 2-3. Missing lt or missing algo_cfg_get fails closed for BF16 output. */
    expect_eq("bf16_null_lt", rt_vit_bf16_bad_splitk(NULL, &algo, DT_BF16), true);
    expect_eq("bf16_null_cfg_get", rt_vit_bf16_bad_splitk(&lt, &algo, DT_BF16), true);

    lt.algo_cfg_get = mock_algo_cfg_get;

    /* 4. Non-split-K (sk == 1) is accepted regardless of reduction field. */
    g_mock = (MockAlgoCfg){1, 0u, CUBLAS_STATUS_SUCCESS, CUBLAS_STATUS_SUCCESS, sizeof(int32_t), sizeof(uint32_t)};
    expect_eq("bf16_sk1_red0", rt_vit_bf16_bad_splitk(&lt, &algo, DT_BF16), false);
    g_mock.red = (uint32_t)RT_LT_RED_INPLACE;
    expect_eq("bf16_sk1_red_inplace", rt_vit_bf16_bad_splitk(&lt, &algo, DT_BF16), false);

    /* 5. splitK > 1 with COMPUTE_TYPE (FP32) reduction is accepted. */
    g_mock = (MockAlgoCfg){4, (uint32_t)RT_LT_RED_COMPUTE_TYPE, CUBLAS_STATUS_SUCCESS, CUBLAS_STATUS_SUCCESS,
                           sizeof(int32_t), sizeof(uint32_t)};
    expect_eq("bf16_sk4_compute_type", rt_vit_bf16_bad_splitk(&lt, &algo, DT_BF16), false);

    /* 6-9. splitK > 1 with INPLACE, OUTPUT_TYPE, NONE (0), or mask (3) is rejected. */
    g_mock.red = (uint32_t)RT_LT_RED_INPLACE;
    expect_eq("bf16_sk4_inplace", rt_vit_bf16_bad_splitk(&lt, &algo, DT_BF16), true);
    g_mock.red = (uint32_t)RT_LT_RED_OUTPUT_TYPE;
    expect_eq("bf16_sk4_output_type", rt_vit_bf16_bad_splitk(&lt, &algo, DT_BF16), true);
    g_mock.red = 0u;
    expect_eq("bf16_sk4_red0", rt_vit_bf16_bad_splitk(&lt, &algo, DT_BF16), true);
    g_mock.red = 3u;
    expect_eq("bf16_sk4_red3", rt_vit_bf16_bad_splitk(&lt, &algo, DT_BF16), true);

    /* 10. Non-zero status on SPLITK_NUM or REDUCTION_SCHEME fails closed. */
    g_mock = (MockAlgoCfg){1, (uint32_t)RT_LT_RED_COMPUTE_TYPE, (cublasStatus_t)MOCK_CUBLAS_ERR, CUBLAS_STATUS_SUCCESS,
                           sizeof(int32_t), sizeof(uint32_t)};
    expect_eq("bf16_sk_err", rt_vit_bf16_bad_splitk(&lt, &algo, DT_BF16), true);
    g_mock = (MockAlgoCfg){4, (uint32_t)RT_LT_RED_COMPUTE_TYPE, CUBLAS_STATUS_SUCCESS, (cublasStatus_t)MOCK_CUBLAS_ERR,
                           sizeof(int32_t), sizeof(uint32_t)};
    expect_eq("bf16_red_err", rt_vit_bf16_bad_splitk(&lt, &algo, DT_BF16), true);

    /* 11. Short sizeWritten on SPLITK_NUM or REDUCTION_SCHEME fails closed. */
    g_mock = (MockAlgoCfg){1, (uint32_t)RT_LT_RED_COMPUTE_TYPE, CUBLAS_STATUS_SUCCESS, CUBLAS_STATUS_SUCCESS, 2u,
                           sizeof(uint32_t)};
    expect_eq("bf16_sk_short", rt_vit_bf16_bad_splitk(&lt, &algo, DT_BF16), true);
    g_mock = (MockAlgoCfg){4, (uint32_t)RT_LT_RED_COMPUTE_TYPE, CUBLAS_STATUS_SUCCESS, CUBLAS_STATUS_SUCCESS,
                           sizeof(int32_t), 2u};
    expect_eq("bf16_red_short", rt_vit_bf16_bad_splitk(&lt, &algo, DT_BF16), true);

    /* 12-13. Repeated failed rt_vit_gemm() calls never overwrite an existing st->cublaslt struct, and
     * only mention CUDA Graph capture when st->cu.is_capturing is true. */
    {
        RtState *st = (RtState *)calloc(1, sizeof(*st));
        if (!st) {
            fprintf(stderr, "[FAIL] calloc RtState failed\n");
            exit(1);
        }
        struct RtCublasLt existing_lt;
        memset(&existing_lt, 0, sizeof(existing_lt));
        existing_lt.handle = NULL;
        existing_lt.algo_cfg_get = mock_algo_cfg_get; /* sentinel field */
        st->cublaslt = &existing_lt;
        st->cu.is_capturing = false;
        char *toks[15] = {
            "CALL", "1", "VIT_GEMM", "0", "0", "0", "0", "0", "0", "16", "16", "16", "0", "0", "none"
        };
        for (int rep = 0; rep < 3; ++rep) {
            char errcode[64] = {0}, errbuf[256] = {0};
            bool ok = rt_vit_gemm(st, toks, 15, errcode, errbuf, sizeof(errbuf));
            expect_eq("vit_gemm_existing_lt_fails_closed", ok, false);
            expect_eq("vit_gemm_existing_lt_errcode", strcmp(errcode, "ERR_UNSUPPORTED") == 0, true);
            expect_eq("vit_gemm_existing_lt_ptr_preserved", st->cublaslt == &existing_lt, true);
            expect_eq("vit_gemm_existing_lt_sentinel_preserved", existing_lt.algo_cfg_get == mock_algo_cfg_get, true);
            expect_eq("vit_gemm_non_capture_no_capture_msg", strstr(errbuf, "CUDA Graph capture") == NULL, true);
        }
        /* 13. Capturing mode reports the CUDA Graph capture hint without touching st->cublaslt. */
        st->cu.is_capturing = true;
        {
            char errcode[64] = {0}, errbuf[256] = {0};
            bool ok = rt_vit_gemm(st, toks, 15, errcode, errbuf, sizeof(errbuf));
            expect_eq("vit_gemm_capturing_fails_closed", ok, false);
            expect_eq("vit_gemm_capturing_errcode", strcmp(errcode, "ERR_UNSUPPORTED") == 0, true);
            expect_eq("vit_gemm_capturing_has_capture_msg", strstr(errbuf, "CUDA Graph capture") != NULL, true);
            expect_eq("vit_gemm_capturing_ptr_preserved", st->cublaslt == &existing_lt, true);
        }

        /* 14. Warmup-2 & timed-loop deadline checks inside rt_vit_gemm_time(): 0 matmuls launched at/after deadline. */
        memset(&existing_lt, 0, sizeof(existing_lt));
        existing_lt.matmul = mock_lt_matmul;
        st->cublaslt = &existing_lt;
        st->cu.cuEventRecord = mock_event_record;
        st->cu.cuEventSynchronize = mock_event_sync;
        st->cu.cuEventElapsedTime = mock_event_elapsed;
        VtGemmEntry entry;
        memset(&entry, 0, sizeof(entry));
        bool timed_out = false;
        g_mock_fail_algo_tag = 0;
        g_mock_sync_step_ns = 0;
        g_mock_elapsed_ms = 1.0f;

        /* 14a. Warmup-2 deadline gate: step crosses deadline right after warmup 1 -> exactly 1 launch, 0 after. */
        rt_vit_clock_fn = mock_clock_ns;
        g_mock_now_ns = 1000000000LL;
        g_mock_step_ns = 60000000LL;
        g_mock_deadline_ns = g_mock_now_ns + 50000000LL;
        g_mock_matmuls = 0;
        g_mock_matmuls_after_deadline = 0;
        float ms = rt_vit_gemm_time(st, &entry, &algo, 0u, 0, 0, 0, 0, NULL, NULL, 7, 0.f, g_mock_deadline_ns, &timed_out);
        rt_vit_clock_fn = NULL;
        expect_eq("gemm_time_w2_inf", isinf(ms) != 0, true);
        expect_eq("gemm_time_w2_timed_out", timed_out, true);
        expect_eq("gemm_time_w2_zero_after", g_mock_matmuls_after_deadline == 0, true);
        expect_eq("gemm_time_w2_one_launch", g_mock_matmuls == 1, true);

        /* 14b. Timed-loop deadline gate (100 ms budget / 30 ms step -> 4 starts at 0,30,60,90 ms). */
        rt_vit_clock_fn = mock_clock_ns;
        g_mock_now_ns = 1000000000LL;
        g_mock_step_ns = 30000000LL;
        g_mock_deadline_ns = g_mock_now_ns + 100000000LL;
        g_mock_matmuls = 0;
        g_mock_matmuls_after_deadline = 0;
        ms = rt_vit_gemm_time(st, &entry, &algo, 0u, 0, 0, 0, 0, NULL, NULL, 7, 0.f, g_mock_deadline_ns, &timed_out);
        rt_vit_clock_fn = NULL;
        expect_eq("gemm_time_deadline_returns_inf", isinf(ms) != 0, true);
        expect_eq("gemm_time_deadline_timed_out", timed_out, true);
        expect_eq("gemm_time_zero_matmuls_after_deadline", g_mock_matmuls_after_deadline == 0, true);
        expect_eq("gemm_time_stopped_early", g_mock_matmuls == 4, true);

        /* 14c. Pre-expired deadline launches 0 matmuls. */
        rt_vit_clock_fn = mock_clock_ns;
        g_mock_now_ns = g_mock_deadline_ns;
        g_mock_matmuls = 0;
        g_mock_matmuls_after_deadline = 0;
        ms = rt_vit_gemm_time(st, &entry, &algo, 0u, 0, 0, 0, 0, NULL, NULL, 7, 0.f, g_mock_deadline_ns, &timed_out);
        rt_vit_clock_fn = NULL;
        expect_eq("gemm_time_pre_expired_inf", isinf(ms) != 0, true);
        expect_eq("gemm_time_pre_expired_timed_out", timed_out, true);
        expect_eq("gemm_time_pre_expired_zero_matmuls", g_mock_matmuls == 0, true);

        /* 15. Screening path (bail_ms > 0):
         * 15a: Deadline expires before warmup 2 -> timed_out=true, 1 launch, 0 after.
         * 15b: Slow warmup 2 (elapsed 3.0 ms > bail_ms 2.0 ms) with live deadline -> bails cleanly (timed_out=false, 2 launches).
         * 15c: cuEventSynchronize crosses deadline after warmup 2 -> timed_out=true, 2 launches, 0 after. */
        rt_vit_clock_fn = mock_clock_ns;
        g_mock_now_ns = 1000000000LL;
        g_mock_step_ns = 60000000LL;
        g_mock_sync_step_ns = 0;
        g_mock_elapsed_ms = 1.0f;
        g_mock_deadline_ns = g_mock_now_ns + 50000000LL;
        g_mock_matmuls = 0;
        g_mock_matmuls_after_deadline = 0;
        ms = rt_vit_gemm_time(st, &entry, &algo, 0u, 0, 0, 0, 0, NULL, NULL, 3, 2.0f, g_mock_deadline_ns, &timed_out);
        rt_vit_clock_fn = NULL;
        expect_eq("gemm_time_bail_w2_inf", isinf(ms) != 0, true);
        expect_eq("gemm_time_bail_w2_timed_out", timed_out, true);
        expect_eq("gemm_time_bail_w2_zero_after", g_mock_matmuls_after_deadline == 0, true);
        expect_eq("gemm_time_bail_w2_one_launch", g_mock_matmuls == 1, true);

        rt_vit_clock_fn = mock_clock_ns;
        g_mock_now_ns = 1000000000LL;
        g_mock_step_ns = 1000000LL;
        g_mock_sync_step_ns = 0;
        g_mock_elapsed_ms = 3.0f; /* > bail_ms=2.0f: exercises !(wms <= bail_ms) bail rejection */
        g_mock_deadline_ns = g_mock_now_ns + 500000000LL;
        g_mock_matmuls = 0;
        g_mock_matmuls_after_deadline = 0;
        ms = rt_vit_gemm_time(st, &entry, &algo, 0u, 0, 0, 0, 0, NULL, NULL, 3, 2.0f, g_mock_deadline_ns, &timed_out);
        rt_vit_clock_fn = NULL;
        expect_eq("gemm_time_bail_slow_inf", isinf(ms) != 0, true);
        expect_eq("gemm_time_bail_slow_not_timed_out", timed_out, false);
        expect_eq("gemm_time_bail_slow_two_launches", g_mock_matmuls == 2, true);

        rt_vit_clock_fn = mock_clock_ns;
        g_mock_now_ns = 1000000000LL;
        g_mock_step_ns = 10000000LL;
        g_mock_sync_step_ns = 50000000LL; /* cuEventSynchronize pushes clock past deadline after warmup 2 */
        g_mock_elapsed_ms = 3.0f; /* exceeds bail_ms too: post-sync deadline check still fires first */
        g_mock_deadline_ns = g_mock_now_ns + 50000000LL;
        g_mock_matmuls = 0;
        g_mock_matmuls_after_deadline = 0;
        ms = rt_vit_gemm_time(st, &entry, &algo, 0u, 0, 0, 0, 0, NULL, NULL, 3, 2.0f, g_mock_deadline_ns, &timed_out);
        rt_vit_clock_fn = NULL;
        expect_eq("gemm_time_bail_sync_inf", isinf(ms) != 0, true);
        expect_eq("gemm_time_bail_sync_timed_out", timed_out, true);
        expect_eq("gemm_time_bail_sync_zero_after", g_mock_matmuls_after_deadline == 0, true);
        expect_eq("gemm_time_bail_sync_two_launches", g_mock_matmuls == 2, true);
        g_mock_elapsed_ms = 1.0f;

        /* 16. Finalist retiming deadline expiry:
         * 16a: Deadline fires during keep[0] retiming -> falls back to valid screened keep[0].
         * 16b: Deadline fires in cuEventSynchronize at end of keep[0] -> stops cleanly before keep[1]. */
        RtLtAlgo keep[2];
        memset(keep, 0, sizeof(keep));
        keep[0].data[0] = 0x1111ULL;
        keep[1].data[0] = 0x2222ULL;
        size_t keep_ws[2] = {128u, 256u};
        float keep_ms[2] = {0.42f, 0.55f};
        RtLtAlgo heur;
        memset(&heur, 0, sizeof(heur));
        heur.data[0] = 0x9999ULL;

        entry.algo = heur;
        entry.algo_ws = 64u;
        float best = 1.0f;
        rt_vit_clock_fn = mock_clock_ns;
        g_mock_now_ns = 1000000000LL;
        g_mock_step_ns = 40000000LL;
        g_mock_sync_step_ns = 0;
        g_mock_deadline_ns = g_mock_now_ns + 50000000LL;
        g_mock_matmuls = 0;
        g_mock_matmuls_after_deadline = 0;
        rt_vit_retime_finalists(st, &entry, keep, keep_ws, keep_ms, 2, 0, 0, 0, 0, NULL, NULL, g_mock_deadline_ns, &best);
        rt_vit_clock_fn = NULL;
        expect_eq("retime_deadline_fallback_keep0", entry.algo.data[0] == 0x1111ULL, true);
        expect_eq("retime_deadline_fallback_ws", entry.algo_ws == 128u, true);
        expect_eq("retime_deadline_zero_after", g_mock_matmuls_after_deadline == 0, true);

        entry.algo = heur;
        entry.algo_ws = 64u;
        best = 1.0f;
        g_mock_elapsed_ms = 2.8f; /* 2.8 / 7 = 0.40 ms */
        rt_vit_clock_fn = mock_clock_ns;
        g_mock_now_ns = 1000000000LL;
        g_mock_step_ns = 1000000LL;
        g_mock_sync_step_ns = 100000000LL; /* cuEventSynchronize crosses deadline right after keep[0] completes */
        g_mock_deadline_ns = g_mock_now_ns + 50000000LL;
        g_mock_matmuls = 0;
        g_mock_matmuls_after_deadline = 0;
        rt_vit_retime_finalists(st, &entry, keep, keep_ws, keep_ms, 2, 0, 0, 0, 0, NULL, NULL, g_mock_deadline_ns, &best);
        rt_vit_clock_fn = NULL;
        expect_eq("retime_sync_deadline_keeps_keep0", entry.algo.data[0] == 0x1111ULL, true);
        expect_eq("retime_sync_deadline_stops_before_keep1", g_mock_matmuls == 9, true);
        expect_eq("retime_sync_deadline_zero_after", g_mock_matmuls_after_deadline == 0, true);

        /* 17. Finalist cuBLAS execution error (status 13) on keep[0]:
         * 17a: Skips failed keep[0] and continues to keep[1], installing keep[1].
         * 17b: If keep[1] then hits deadline, failed keep[0] is NEVER installed (heur stays installed). */
        entry.algo = heur;
        entry.algo_ws = 64u;
        best = 1.0f;
        g_mock_fail_algo_tag = 0x1111ULL;
        g_mock_elapsed_ms = 3.5f; /* 3.5 / 7 = 0.50 ms < 1.0 */
        rt_vit_clock_fn = mock_clock_ns;
        g_mock_now_ns = 1000000000LL;
        g_mock_step_ns = 1000000LL;
        g_mock_sync_step_ns = 0;
        g_mock_deadline_ns = g_mock_now_ns + 500000000LL;
        g_mock_matmuls = 0;
        g_mock_matmuls_after_deadline = 0;
        rt_vit_retime_finalists(st, &entry, keep, keep_ws, keep_ms, 2, 0, 0, 0, 0, NULL, NULL, g_mock_deadline_ns, &best);
        rt_vit_clock_fn = NULL;
        expect_eq("retime_err13_skips_keep0_installs_keep1", entry.algo.data[0] == 0x2222ULL, true);
        expect_eq("retime_err13_keep1_ws", entry.algo_ws == 256u, true);

        /* 17b: keep[0] fails and crosses deadline before keep[1]; failed keep[0] is NEVER installed,
         * and valid screened keep[1] (0.55 ms < heur 1.0 ms) is selected via the all-keep fallback. */
        entry.algo = heur;
        entry.algo_ws = 64u;
        best = 1.0f;
        g_mock_fail_algo_tag = 0x1111ULL;
        rt_vit_clock_fn = mock_clock_ns;
        g_mock_now_ns = 1000000000LL;
        g_mock_step_ns = 60000000LL; /* keep[0] fails on launch 1 and crosses deadline before keep[1] */
        g_mock_sync_step_ns = 0;
        g_mock_deadline_ns = g_mock_now_ns + 50000000LL;
        g_mock_matmuls = 0;
        g_mock_matmuls_after_deadline = 0;
        rt_vit_retime_finalists(st, &entry, keep, keep_ws, keep_ms, 2, 0, 0, 0, 0, NULL, NULL, g_mock_deadline_ns, &best);
        rt_vit_clock_fn = NULL;
        expect_eq("retime_err13_never_installs_failed_keep0", entry.algo.data[0] != 0x1111ULL, true);
        expect_eq("retime_err13_installs_screened_keep1", entry.algo.data[0] == 0x2222ULL, true);
        expect_eq("retime_err13_deadline_zero_after", g_mock_matmuls_after_deadline == 0, true);
        g_mock_fail_algo_tag = 0;

        /* 18. !any_retimed guard: keep[0] (screened 0.20 ms < heur 0.30 ms) retimes slower at 0.60 ms, then
         * keep[1] hits deadline -> heuristic incumbent (0x9999) MUST stay installed (NOT overwritten by keep[0]). */
        entry.algo = heur;
        entry.algo_ws = 64u;
        best = 0.30f;
        keep_ms[0] = 0.20f;
        keep_ms[1] = 0.25f;
        g_mock_fail_algo_tag = 0;
        g_mock_elapsed_ms = 4.2f; /* 4.2 / 7 = 0.60 ms > 0.30 ms */
        rt_vit_clock_fn = mock_clock_ns;
        g_mock_now_ns = 1000000000LL;
        g_mock_step_ns = 10000000LL; /* 9 launches for keep[0] = 90 ms; keep[1] hits deadline at 100 ms */
        g_mock_sync_step_ns = 0;
        g_mock_deadline_ns = g_mock_now_ns + 100000000LL;
        g_mock_matmuls = 0;
        g_mock_matmuls_after_deadline = 0;
        rt_vit_retime_finalists(st, &entry, keep, keep_ws, keep_ms, 2, 0, 0, 0, 0, NULL, NULL, g_mock_deadline_ns, &best);
        rt_vit_clock_fn = NULL;
        expect_eq("retime_any_retimed_preserves_heur", entry.algo.data[0] == 0x9999ULL, true);
        expect_eq("retime_any_retimed_preserves_ws", entry.algo_ws == 64u, true);
        expect_eq("retime_any_retimed_zero_after", g_mock_matmuls_after_deadline == 0, true);

        /* 19. Failed incumbent invalidation:
         * 19a: Heuristic incumbent (0.30 ms) matches keep[0], which fails with cuBLAS err 13; keep[1] succeeds
         *      at 0.50 ms -> stale incumbent is invalidated and keep[1] (0x2222) is installed!
         * 19b: Heuristic incumbent matches keep[0] and ALL finalists fail with cuBLAS err 13 -> incumbent is
         *      invalidated (*best == INFINITY, e->algo zeroed) so caller fails closed instead of running err-13 algo. */
        entry.algo = keep[0]; /* incumbent == keep[0] (0x1111) */
        entry.algo_ws = 128u;
        best = 0.30f;
        g_mock_fail_algo_tag = 0x1111ULL;
        g_mock_elapsed_ms = 3.5f; /* 3.5 / 7 = 0.50 ms > stale 0.30 ms */
        rt_vit_clock_fn = mock_clock_ns;
        g_mock_now_ns = 1000000000LL;
        g_mock_step_ns = 1000000LL;
        g_mock_sync_step_ns = 0;
        g_mock_deadline_ns = g_mock_now_ns + 500000000LL;
        g_mock_matmuls = 0;
        g_mock_matmuls_after_deadline = 0;
        rt_vit_retime_finalists(st, &entry, keep, keep_ws, keep_ms, 2, 0, 0, 0, 0, NULL, NULL, g_mock_deadline_ns, &best);
        rt_vit_clock_fn = NULL;
        expect_eq("retime_failed_incumbent_replaced_by_keep1", entry.algo.data[0] == 0x2222ULL, true);
        expect_eq("retime_failed_incumbent_keep1_ws", entry.algo_ws == 256u, true);
        expect_eq("retime_failed_incumbent_best_updated", fabsf(best - 0.50f) < 1e-4f, true);

        /* 19b: All finalists fail (both tagged 0x1111) -> incumbent invalidated to INFINITY. */
        keep[1].data[0] = 0x1111ULL;
        entry.algo = keep[0];
        entry.algo_ws = 128u;
        best = 0.30f;
        g_mock_fail_algo_tag = 0x1111ULL;
        rt_vit_clock_fn = mock_clock_ns;
        g_mock_now_ns = 1000000000LL;
        g_mock_step_ns = 1000000LL;
        g_mock_sync_step_ns = 0;
        g_mock_deadline_ns = g_mock_now_ns + 500000000LL;
        rt_vit_retime_finalists(st, &entry, keep, keep_ws, keep_ms, 2, 0, 0, 0, 0, NULL, NULL, g_mock_deadline_ns, &best);
        rt_vit_clock_fn = NULL;
        expect_eq("retime_all_fail_invalidates_best_inf", isinf(best) != 0, true);
        expect_eq("retime_all_fail_clears_algo", entry.algo.data[0] == 0ULL, true);
        expect_eq("retime_all_fail_clears_ws", entry.algo_ws == 0u, true);
        g_mock_fail_algo_tag = 0;

        /* 20. Best-retimed fallback on late incumbent failure & pre-expired keep_ms[0] < *best boundary:
         * 20a: Heuristic incumbent B (0.30 ms); keep[0] = A retimes cleanly at 0.50 ms; keep[1] = B fails with
         *      cuBLAS err 13 -> incumbent B is invalidated and replaced by already-retimed keep[0] (0.50 ms),
         *      NEVER discarding valid finalist keep[0] to INFINITY!
         * 20b: Pre-expired deadline -> keep_ms[0] < *best installs keep[0]; keep_ms[0] > *best keeps heur. */
        keep[0].data[0] = 0x1111ULL;
        keep[1].data[0] = 0x9999ULL; /* matches heur incumbent B */
        keep_ws[0] = 128u;
        keep_ws[1] = 64u;
        keep_ms[0] = 0.25f;
        keep_ms[1] = 0.28f;
        entry.algo = heur; /* B (0x9999) */
        entry.algo_ws = 64u;
        best = 0.30f;
        g_mock_fail_algo_tag = 0x9999ULL;
        g_mock_elapsed_ms = 3.5f; /* keep[0] retimes cleanly at 3.5 / 7 = 0.50 ms > 0.30 ms */
        rt_vit_clock_fn = mock_clock_ns;
        g_mock_now_ns = 1000000000LL;
        g_mock_step_ns = 1000000LL;
        g_mock_sync_step_ns = 0;
        g_mock_deadline_ns = g_mock_now_ns + 500000000LL;
        g_mock_matmuls = 0;
        g_mock_matmuls_after_deadline = 0;
        rt_vit_retime_finalists(st, &entry, keep, keep_ws, keep_ms, 2, 0, 0, 0, 0, NULL, NULL, g_mock_deadline_ns, &best);
        rt_vit_clock_fn = NULL;
        expect_eq("retime_late_incumbent_fail_keeps_retimed_keep0", entry.algo.data[0] == 0x1111ULL, true);
        expect_eq("retime_late_incumbent_fail_keep0_ws", entry.algo_ws == 128u, true);
        expect_eq("retime_late_incumbent_fail_best_050", fabsf(best - 0.50f) < 1e-4f, true);
        g_mock_fail_algo_tag = 0;

        /* 20b-i: Pre-expired deadline, keep_ms[0] (0.40) < *best (0.80) -> installs keep[0]. */
        keep[1].data[0] = 0x2222ULL;
        keep_ms[0] = 0.40f;
        keep_ms[1] = 0.55f;
        entry.algo = heur;
        entry.algo_ws = 64u;
        best = 0.80f;
        rt_vit_clock_fn = mock_clock_ns;
        g_mock_now_ns = 2000000000LL;
        g_mock_step_ns = 0;
        g_mock_sync_step_ns = 0;
        g_mock_deadline_ns = 1000000000LL; /* pre-expired */
        g_mock_matmuls = 0;
        rt_vit_retime_finalists(st, &entry, keep, keep_ws, keep_ms, 2, 0, 0, 0, 0, NULL, NULL, g_mock_deadline_ns, &best);
        rt_vit_clock_fn = NULL;
        expect_eq("retime_preexpired_keep0_faster_installs", entry.algo.data[0] == 0x1111ULL, true);
        expect_eq("retime_preexpired_keep0_faster_best", fabsf(best - 0.40f) < 1e-4f, true);
        expect_eq("retime_preexpired_zero_matmuls", g_mock_matmuls == 0, true);

        /* 20b-ii: Pre-expired deadline, keep_ms[0] (0.90) > *best (0.80) -> preserves heur. */
        keep_ms[0] = 0.90f;
        keep_ms[1] = 0.95f;
        entry.algo = heur;
        entry.algo_ws = 64u;
        best = 0.80f;
        rt_vit_clock_fn = mock_clock_ns;
        g_mock_now_ns = 2000000000LL;
        g_mock_deadline_ns = 1000000000LL;
        rt_vit_retime_finalists(st, &entry, keep, keep_ws, keep_ms, 2, 0, 0, 0, 0, NULL, NULL, g_mock_deadline_ns, &best);
        rt_vit_clock_fn = NULL;
        expect_eq("retime_preexpired_keep0_slower_preserves_heur", entry.algo.data[0] == 0x9999ULL, true);
        expect_eq("retime_preexpired_keep0_slower_best", fabsf(best - 0.80f) < 1e-4f, true);

        /* 21. GPU-free rt_vit_gemm() runtime rejection of FP32 GELU/dGELU cuBLASLt epilogues with ERR_UNSUPPORTED
         * BEFORE lazy rt_cublaslt_init() (verified with st->cublaslt == NULL so cuBLASLt is never loaded). */
        static const char *const bad_f32_eps[] = {"gelu_bias", "gelu_aux_bias", "dgelu_bgrad"};
        st->cu.loaded = true;
        st->cublaslt = NULL;
        st->cu.is_capturing = false;
        char idstr[7][32];
        for (int sid = 1; sid <= 6; ++sid) {
            RtSlot *s = &st->slots[sid];
            memset(s, 0, sizeof(*s));
            s->in_use = true;
            s->gen = 1u;
            s->is_cuda = true;
            s->dtype = DT_F32;
            s->numel = 65536;
            s->nbytes = 65536u * sizeof(float);
            s->dev_ptr = (CUdeviceptr)(0x1000000ULL + (uint64_t)sid * 0x100000ULL);
            snprintf(idstr[sid], sizeof(idstr[sid]), "%" PRIu64, rt_slot_handle(st, s));
        }
        for (int ei = 0; ei < 3; ++ei) {
            char *toks[] = {(char *)"0", (char *)"0", (char *)"VIT_GEMM",
                            idstr[1], idstr[2], idstr[3], idstr[4],
                            (char *)(ei == 0 ? "0" : idstr[5]), idstr[6],
                            (char *)"16", (char *)"16", (char *)"16",
                            (char *)"0", (char *)"1", (char *)bad_f32_eps[ei]};
            char ec[64] = {0}, eb[256] = {0};
            bool ok = rt_vit_gemm(st, toks, 15, ec, eb, sizeof(eb));
            expect_eq(bad_f32_eps[ei], ok, false);
            expect_eq("fp32_epilogue_err_unsupported", strcmp(ec, "ERR_UNSUPPORTED") == 0, true);
            expect_eq("fp32_epilogue_msg_disallowed", strstr(eb, "disallowed") != NULL, true);
            expect_eq("fp32_epilogue_no_cublaslt_init", st->cublaslt == NULL, true);
        }

        /* 22. Incumbent == keep[0] fails with cuBLAS err 13 AND deadline interrupts retiming before keep[1]:
         * incumbent is invalidated to INFINITY, then all-keep screened fallback selects valid screened keep[1]
         * (0x2222 at 0.35 ms) instead of leaving *best = INFINITY (ERR_UNSUPPORTED)! */
        st->cublaslt = &existing_lt;
        keep[0].data[0] = 0x1111ULL;
        keep[1].data[0] = 0x2222ULL;
        keep_ws[0] = 128u;
        keep_ws[1] = 256u;
        keep_ms[0] = 0.25f;
        keep_ms[1] = 0.35f;
        entry.algo = keep[0]; /* incumbent == keep[0] */
        entry.algo_ws = 128u;
        best = 0.30f;
        g_mock_fail_algo_tag = 0x1111ULL;
        rt_vit_clock_fn = mock_clock_ns;
        g_mock_now_ns = 1000000000LL;
        g_mock_step_ns = 60000000LL; /* keep[0] fails on launch 1 and crosses deadline before keep[1] */
        g_mock_sync_step_ns = 0;
        g_mock_deadline_ns = g_mock_now_ns + 50000000LL;
        g_mock_matmuls = 0;
        g_mock_matmuls_after_deadline = 0;
        rt_vit_retime_finalists(st, &entry, keep, keep_ws, keep_ms, 2, 0, 0, 0, 0, NULL, NULL, g_mock_deadline_ns, &best);
        rt_vit_clock_fn = NULL;
        expect_eq("retime_incumbent_fail_deadline_selects_keep1", entry.algo.data[0] == 0x2222ULL, true);
        expect_eq("retime_incumbent_fail_deadline_keep1_ws", entry.algo_ws == 256u, true);
        expect_eq("retime_incumbent_fail_deadline_best_035", fabsf(best - 0.35f) < 1e-4f, true);
        expect_eq("retime_incumbent_fail_deadline_zero_after", g_mock_matmuls_after_deadline == 0, true);
        g_mock_fail_algo_tag = 0;

        free(st);
    }

    puts("[PASS] rt_vit_bf16_bad_splitk: all 22 fail-closed, cublaslt-preserve, incumbent, deadline & FP32-epilogue cases verified");
    return 0;
}
