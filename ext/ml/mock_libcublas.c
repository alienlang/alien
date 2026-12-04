#define _GNU_SOURCE
#include <fcntl.h>
#include <stddef.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>

typedef int cublasStatus_t;
typedef struct MockCublasHandle *cublasHandle_t;
typedef void *CUstream;

typedef enum {
    CUBLAS_OP_N = 0,
    CUBLAS_OP_T = 1,
    CUBLAS_OP_C = 2
} cublasOperation_t;

typedef enum {
    CUBLAS_DEFAULT_MATH = 0,
    CUBLAS_PEDANTIC_MATH = 2
} cublasMath_t;

#define CUBLAS_STATUS_SUCCESS 0
#define CUBLAS_STATUS_NOT_INITIALIZED 1
#define CUBLAS_STATUS_ALLOC_FAILED 3
#define CUBLAS_STATUS_INVALID_VALUE 7

struct MockCublasHandle {
    CUstream stream;
};

static void mock_cublas_log(const char *msg) {
    const char *log_path = getenv("ALIEN_ML_MOCK_CUBLAS_LOG");
    if (!log_path || log_path[0] == '\0') {
        return;
    }
    int fd = open(log_path, O_WRONLY | O_CREAT | O_APPEND | O_NOFOLLOW | O_CLOEXEC, 0600);
    if (fd < 0) {
        return;
    }
    size_t len = strlen(msg);
    if (len > 0) {
        ssize_t r1 = write(fd, msg, len);
        (void)r1;
    }
    ssize_t r2 = write(fd, "\n", 1);
    (void)r2;
    close(fd);
}

static int valid_op(cublasOperation_t op) {
    return op == CUBLAS_OP_N || op == CUBLAS_OP_T || op == CUBLAS_OP_C;
}

static int check_gemm_args(cublasHandle_t handle,
                           cublasOperation_t transa, cublasOperation_t transb,
                           int m, int n, int k,
                           const void *alpha,
                           const void *A, int lda,
                           const void *B, int ldb,
                           const void *beta,
                           void *C, int ldc) {
    if (!handle) {
        return CUBLAS_STATUS_NOT_INITIALIZED;
    }
    if (!valid_op(transa) || !valid_op(transb) || m < 0 || n < 0 || k < 0 || !alpha || !beta) {
        return CUBLAS_STATUS_INVALID_VALUE;
    }
    int min_lda = (transa == CUBLAS_OP_N) ? m : k;
    int min_ldb = (transb == CUBLAS_OP_N) ? k : n;
    if (lda < (min_lda > 0 ? min_lda : 1) ||
        ldb < (min_ldb > 0 ? min_ldb : 1) ||
        ldc < (m > 0 ? m : 1)) {
        return CUBLAS_STATUS_INVALID_VALUE;
    }
    if (m > 0 && n > 0) {
        if (!C) {
            return CUBLAS_STATUS_INVALID_VALUE;
        }
        if (k > 0 && (!A || !B)) {
            return CUBLAS_STATUS_INVALID_VALUE;
        }
    }
    return CUBLAS_STATUS_SUCCESS;
}

static void colmajor_sgemm_one(cublasOperation_t transa, cublasOperation_t transb,
                               int m, int n, int k,
                               float alpha,
                               const float *A, int lda,
                               const float *B, int ldb,
                               float beta,
                               float *C, int ldc) {
    int ta = (transa != CUBLAS_OP_N);
    int tb = (transb != CUBLAS_OP_N);
    for (int j = 0; j < n; ++j) {
        for (int i = 0; i < m; ++i) {
            float acc = 0.0f;
            for (int p = 0; p < k; ++p) {
                float av = ta ? A[(ptrdiff_t)p + (ptrdiff_t)i * (ptrdiff_t)lda]
                              : A[(ptrdiff_t)i + (ptrdiff_t)p * (ptrdiff_t)lda];
                float bv = tb ? B[(ptrdiff_t)j + (ptrdiff_t)p * (ptrdiff_t)ldb]
                              : B[(ptrdiff_t)p + (ptrdiff_t)j * (ptrdiff_t)ldb];
                acc += av * bv;
            }
            ptrdiff_t cidx = (ptrdiff_t)i + (ptrdiff_t)j * (ptrdiff_t)ldc;
            if (beta == 0.0f) {
                C[cidx] = alpha * acc;
            } else {
                C[cidx] = alpha * acc + beta * C[cidx];
            }
        }
    }
}

static void colmajor_dgemm_one(cublasOperation_t transa, cublasOperation_t transb,
                               int m, int n, int k,
                               double alpha,
                               const double *A, int lda,
                               const double *B, int ldb,
                               double beta,
                               double *C, int ldc) {
    int ta = (transa != CUBLAS_OP_N);
    int tb = (transb != CUBLAS_OP_N);
    for (int j = 0; j < n; ++j) {
        for (int i = 0; i < m; ++i) {
            double acc = 0.0;
            for (int p = 0; p < k; ++p) {
                double av = ta ? A[(ptrdiff_t)p + (ptrdiff_t)i * (ptrdiff_t)lda]
                               : A[(ptrdiff_t)i + (ptrdiff_t)p * (ptrdiff_t)lda];
                double bv = tb ? B[(ptrdiff_t)j + (ptrdiff_t)p * (ptrdiff_t)ldb]
                               : B[(ptrdiff_t)p + (ptrdiff_t)j * (ptrdiff_t)ldb];
                acc += av * bv;
            }
            ptrdiff_t cidx = (ptrdiff_t)i + (ptrdiff_t)j * (ptrdiff_t)ldc;
            if (beta == 0.0) {
                C[cidx] = alpha * acc;
            } else {
                C[cidx] = alpha * acc + beta * C[cidx];
            }
        }
    }
}

cublasStatus_t cublasCreate_v2(cublasHandle_t *handle) {
    mock_cublas_log("cublasCreate_v2");
    if (!handle) {
        return CUBLAS_STATUS_INVALID_VALUE;
    }
    struct MockCublasHandle *h = (struct MockCublasHandle *)calloc(1, sizeof(*h));
    if (!h) {
        return CUBLAS_STATUS_ALLOC_FAILED;
    }
    *handle = h;
    return CUBLAS_STATUS_SUCCESS;
}

cublasStatus_t cublasDestroy_v2(cublasHandle_t handle) {
    mock_cublas_log("cublasDestroy_v2");
    if (!handle) {
        return CUBLAS_STATUS_NOT_INITIALIZED;
    }
    free(handle);
    return CUBLAS_STATUS_SUCCESS;
}

cublasStatus_t cublasSetStream_v2(cublasHandle_t handle, CUstream streamId) {
    mock_cublas_log("cublasSetStream_v2");
    if (!handle) {
        return CUBLAS_STATUS_NOT_INITIALIZED;
    }
    handle->stream = streamId;
    return CUBLAS_STATUS_SUCCESS;
}

cublasStatus_t cublasSetMathMode(cublasHandle_t handle, cublasMath_t mode) {
    mock_cublas_log("cublasSetMathMode");
    if (!handle) {
        return CUBLAS_STATUS_NOT_INITIALIZED;
    }
    return mode == CUBLAS_PEDANTIC_MATH && !getenv("ALIEN_ML_MOCK_CUBLAS_FAIL_MATH")
        ? CUBLAS_STATUS_SUCCESS : CUBLAS_STATUS_INVALID_VALUE;
}

cublasStatus_t cublasSgemm_v2(cublasHandle_t handle,
                              cublasOperation_t transa, cublasOperation_t transb,
                              int m, int n, int k,
                              const float *alpha,
                              const float *A, int lda,
                              const float *B, int ldb,
                              const float *beta,
                              float *C, int ldc) {
    char buf[128];
    snprintf(buf, sizeof(buf), "cublasSgemm_v2 m=%d n=%d k=%d", m, n, k);
    mock_cublas_log(buf);
    int rc = check_gemm_args(handle, transa, transb, m, n, k, alpha, A, lda, B, ldb, beta, C, ldc);
    if (rc != CUBLAS_STATUS_SUCCESS) {
        return rc;
    }
    if (m == 0 || n == 0) {
        return CUBLAS_STATUS_SUCCESS;
    }
    colmajor_sgemm_one(transa, transb, m, n, k, *alpha, A, lda, B, ldb, *beta, C, ldc);
    return CUBLAS_STATUS_SUCCESS;
}

cublasStatus_t cublasDgemm_v2(cublasHandle_t handle,
                              cublasOperation_t transa, cublasOperation_t transb,
                              int m, int n, int k,
                              const double *alpha,
                              const double *A, int lda,
                              const double *B, int ldb,
                              const double *beta,
                              double *C, int ldc) {
    char buf[128];
    snprintf(buf, sizeof(buf), "cublasDgemm_v2 m=%d n=%d k=%d", m, n, k);
    mock_cublas_log(buf);
    int rc = check_gemm_args(handle, transa, transb, m, n, k, alpha, A, lda, B, ldb, beta, C, ldc);
    if (rc != CUBLAS_STATUS_SUCCESS) {
        return rc;
    }
    if (m == 0 || n == 0) {
        return CUBLAS_STATUS_SUCCESS;
    }
    colmajor_dgemm_one(transa, transb, m, n, k, *alpha, A, lda, B, ldb, *beta, C, ldc);
    return CUBLAS_STATUS_SUCCESS;
}

cublasStatus_t cublasSgemmStridedBatched(cublasHandle_t handle,
                                         cublasOperation_t transa, cublasOperation_t transb,
                                         int m, int n, int k,
                                         const float *alpha,
                                         const float *A, int lda, long long int strideA,
                                         const float *B, int ldb, long long int strideB,
                                         const float *beta,
                                         float *C, int ldc, long long int strideC,
                                         int batchCount) {
    char buf[128];
    snprintf(buf, sizeof(buf), "cublasSgemmStridedBatched m=%d n=%d k=%d batch=%d",
             m, n, k, batchCount);
    mock_cublas_log(buf);
    if (batchCount < 0) {
        return CUBLAS_STATUS_INVALID_VALUE;
    }
    int rc = check_gemm_args(handle, transa, transb, m, n, k, alpha, A, lda, B, ldb, beta, C, ldc);
    if (rc != CUBLAS_STATUS_SUCCESS) {
        return rc;
    }
    if (batchCount == 0 || m == 0 || n == 0) {
        return CUBLAS_STATUS_SUCCESS;
    }
    for (int b = 0; b < batchCount; ++b) {
        const float *Ab = A ? (A + (ptrdiff_t)b * (ptrdiff_t)strideA) : NULL;
        const float *Bb = B ? (B + (ptrdiff_t)b * (ptrdiff_t)strideB) : NULL;
        float *Cb = C + (ptrdiff_t)b * (ptrdiff_t)strideC;
        colmajor_sgemm_one(transa, transb, m, n, k, *alpha, Ab, lda, Bb, ldb, *beta, Cb, ldc);
    }
    return CUBLAS_STATUS_SUCCESS;
}

cublasStatus_t cublasDgemmStridedBatched(cublasHandle_t handle,
                                         cublasOperation_t transa, cublasOperation_t transb,
                                         int m, int n, int k,
                                         const double *alpha,
                                         const double *A, int lda, long long int strideA,
                                         const double *B, int ldb, long long int strideB,
                                         const double *beta,
                                         double *C, int ldc, long long int strideC,
                                         int batchCount) {
    char buf[128];
    snprintf(buf, sizeof(buf), "cublasDgemmStridedBatched m=%d n=%d k=%d batch=%d",
             m, n, k, batchCount);
    mock_cublas_log(buf);
    if (batchCount < 0) {
        return CUBLAS_STATUS_INVALID_VALUE;
    }
    int rc = check_gemm_args(handle, transa, transb, m, n, k, alpha, A, lda, B, ldb, beta, C, ldc);
    if (rc != CUBLAS_STATUS_SUCCESS) {
        return rc;
    }
    if (batchCount == 0 || m == 0 || n == 0) {
        return CUBLAS_STATUS_SUCCESS;
    }
    for (int b = 0; b < batchCount; ++b) {
        const double *Ab = A ? (A + (ptrdiff_t)b * (ptrdiff_t)strideA) : NULL;
        const double *Bb = B ? (B + (ptrdiff_t)b * (ptrdiff_t)strideB) : NULL;
        double *Cb = C + (ptrdiff_t)b * (ptrdiff_t)strideC;
        colmajor_dgemm_one(transa, transb, m, n, k, *alpha, Ab, lda, Bb, ldb, *beta, Cb, ldc);
    }
    return CUBLAS_STATUS_SUCCESS;
}
