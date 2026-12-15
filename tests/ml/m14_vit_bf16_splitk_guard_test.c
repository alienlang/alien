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

    puts("[PASS] rt_vit_bf16_bad_splitk: all 11 fail-closed & reduction-scheme cases verified");
    return 0;
}
