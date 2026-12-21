#define _GNU_SOURCE
#include <fcntl.h>
#include <stddef.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>

#include "rt_device_abi.h"

#define CUBLAS_STATUS_NOT_INITIALIZED 1
#define CUBLAS_STATUS_ALLOC_FAILED 3
#define CUBLAS_STATUS_INVALID_VALUE 7
#define CUBLAS_STATUS_EXECUTION_FAILED 13
#define CUBLAS_STATUS_NOT_SUPPORTED 15

struct cublasContext {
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
    /* Reference BLAS skips alpha * A * B when alpha == 0 or k == 0, so a NaN or
     * Inf alpha never turns the empty product into NaN: C = beta * C. */
    if (alpha == 0.0f || k == 0) {
        for (int j = 0; j < n; ++j) {
            for (int i = 0; i < m; ++i) {
                ptrdiff_t cidx = (ptrdiff_t)i + (ptrdiff_t)j * (ptrdiff_t)ldc;
                C[cidx] = (beta == 0.0f) ? 0.0f : (beta * C[cidx]);
            }
        }
        return;
    }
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
    /* Same reference-BLAS rule as colmajor_sgemm_one for alpha == 0 or k == 0. */
    if (alpha == 0.0 || k == 0) {
        for (int j = 0; j < n; ++j) {
            for (int i = 0; i < m; ++i) {
                ptrdiff_t cidx = (ptrdiff_t)i + (ptrdiff_t)j * (ptrdiff_t)ldc;
                C[cidx] = (beta == 0.0) ? 0.0 : (beta * C[cidx]);
            }
        }
        return;
    }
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
    struct cublasContext *h = (struct cublasContext *)calloc(1, sizeof(*h));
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

/* CR2-W3: leading layout of mock_libcuda's stream; GEMMs go through its host-work hook so they
 * are recorded into mock CUDA Graphs (replayed in order) instead of running at capture time. */
#define MOCK_STREAM_MAGIC UINT64_C(0x4d4f434b53545231)
typedef void (*MockHostFn)(const void *ctx);
typedef struct {
    unsigned int flags;
    unsigned int pad;
    uint64_t magic;
    CUresult (*enqueue_host)(CUstream, MockHostFn, const void *, size_t);
} MockStreamAbi;

typedef struct {
    cublasOperation_t transa, transb;
    int m, n, k, lda, ldb, ldc;
    float alpha, beta;
    const float *A, *B;
    float *C;
} MockSgemmCtx;

static void mock_sgemm_host(const void *ctx) {
    const MockSgemmCtx *c = (const MockSgemmCtx *)ctx;
    colmajor_sgemm_one(c->transa, c->transb, c->m, c->n, c->k, c->alpha, c->A, c->lda, c->B, c->ldb,
                       c->beta, c->C, c->ldc);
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
    const MockStreamAbi *ms = (const MockStreamAbi *)(const void *)handle->stream;
    if (ms && ms->magic == MOCK_STREAM_MAGIC && ms->enqueue_host) {
        MockSgemmCtx c = { transa, transb, m, n, k, lda, ldb, ldc, *alpha, *beta, A, B, C };
        return ms->enqueue_host(handle->stream, mock_sgemm_host, &c, sizeof(c)) == CUDA_SUCCESS
            ? CUBLAS_STATUS_SUCCESS : CUBLAS_STATUS_EXECUTION_FAILED;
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

static float mock_f16_to_f32(uint16_t h) {
    uint32_t sign = ((uint32_t)h & 0x8000u) << 16;
    uint32_t exp = ((uint32_t)h >> 10) & 0x1fu;
    uint32_t mant = (uint32_t)h & 0x03ffu;
    uint32_t u;
    if (exp == 0x1fu) {
        if (mant == 0u) {
            u = sign | 0x7f800000u;
        } else {
            u = sign | 0x7fc00000u | (mant << 13);
        }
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

static uint16_t mock_f32_to_f16(float f) {
    uint32_t u;
    memcpy(&u, &f, sizeof(u));
    uint16_t sign16 = (uint16_t)((u >> 16) & 0x8000u);
    uint32_t exp32 = (u >> 23) & 0xffu;
    uint32_t mant23 = u & 0x7fffffu;
    if (exp32 == 0xffu) {
        if (mant23 == 0u) {
            return (uint16_t)(sign16 | 0x7c00u);
        }
        return (uint16_t)(sign16 | 0x7e00u | (uint16_t)(mant23 >> 13));
    }
    if (exp32 == 0u) {
        return sign16;
    }
    int32_t e = (int32_t)exp32 - 127;
    if (e > 15) {
        return (uint16_t)(sign16 | 0x7c00u);
    }
    if (e < -25) {
        return sign16;
    }
    uint32_t sig24 = 0x00800000u | mant23;
    if (e >= -14) {
        uint32_t q = sig24 >> 13;
        uint32_t rem = sig24 & 0x1fffu;
        if (rem > 0x1000u || (rem == 0x1000u && (q & 1u) != 0u)) {
            q++;
        }
        if (q == 2048u) {
            e++;
            if (e > 15) {
                return (uint16_t)(sign16 | 0x7c00u);
            }
            return (uint16_t)(sign16 | ((uint16_t)(e + 15) << 10));
        }
        return (uint16_t)(sign16 | ((uint16_t)(e + 15) << 10) | (uint16_t)(q & 0x03ffu));
    } else {
        uint32_t shift = (uint32_t)(-1 - e);
        uint32_t q = sig24 >> shift;
        uint32_t half = 1u << (shift - 1u);
        uint32_t rem = sig24 & ((1u << shift) - 1u);
        if (rem > half || (rem == half && (q & 1u) != 0u)) {
            q++;
        }
        return (uint16_t)(sign16 | (uint16_t)q);
    }
}

static float mock_bf16_to_f32(uint16_t b) {
    uint32_t u = (uint32_t)b << 16;
    float out;
    memcpy(&out, &u, sizeof(out));
    return out;
}

static uint16_t mock_f32_to_bf16(float f) {
    uint32_t u;
    memcpy(&u, &f, sizeof(u));
    if ((u & 0x7fffffffu) > 0x7f800000u) {
        return (uint16_t)((u >> 16) | 0x0040u);
    }
    uint32_t lsb = (u >> 16) & 1u;
    uint32_t rounding_bias = 0x7fffu + lsb;
    return (uint16_t)((u + rounding_bias) >> 16);
}

static size_t mock_cuda_dtype_size(cudaDataType_t dt) {
    switch (dt) {
        case CUDA_R_16F:
        case CUDA_R_16BF:
            return 2;
        case CUDA_R_32F:
            return 4;
        case CUDA_R_64F:
            return 8;
        default:
            return 0;
    }
}

static float mock_load_elem_f32(const void *ptr, cudaDataType_t dt, ptrdiff_t idx) {
    switch (dt) {
        case CUDA_R_16F:
            return mock_f16_to_f32(((const uint16_t *)ptr)[idx]);
        case CUDA_R_16BF:
            return mock_bf16_to_f32(((const uint16_t *)ptr)[idx]);
        case CUDA_R_32F:
            return ((const float *)ptr)[idx];
        case CUDA_R_64F:
            return (float)((const double *)ptr)[idx];
        default:
            return 0.0f;
    }
}

static void mock_store_elem_f32(void *ptr, cudaDataType_t dt, ptrdiff_t idx, float v) {
    switch (dt) {
        case CUDA_R_16F:
            ((uint16_t *)ptr)[idx] = mock_f32_to_f16(v);
            break;
        case CUDA_R_16BF:
            ((uint16_t *)ptr)[idx] = mock_f32_to_bf16(v);
            break;
        case CUDA_R_32F:
            ((float *)ptr)[idx] = v;
            break;
        case CUDA_R_64F:
            ((double *)ptr)[idx] = (double)v;
            break;
        default:
            break;
    }
}

static double mock_load_elem_f64(const void *ptr, cudaDataType_t dt, ptrdiff_t idx) {
    switch (dt) {
        case CUDA_R_16F:
            return (double)mock_f16_to_f32(((const uint16_t *)ptr)[idx]);
        case CUDA_R_16BF:
            return (double)mock_bf16_to_f32(((const uint16_t *)ptr)[idx]);
        case CUDA_R_32F:
            return (double)((const float *)ptr)[idx];
        case CUDA_R_64F:
            return ((const double *)ptr)[idx];
        default:
            return 0.0;
    }
}

static void mock_store_elem_f64(void *ptr, cudaDataType_t dt, ptrdiff_t idx, double v) {
    switch (dt) {
        case CUDA_R_16F:
            ((uint16_t *)ptr)[idx] = mock_f32_to_f16((float)v);
            break;
        case CUDA_R_16BF:
            ((uint16_t *)ptr)[idx] = mock_f32_to_bf16((float)v);
            break;
        case CUDA_R_32F:
            ((float *)ptr)[idx] = (float)v;
            break;
        case CUDA_R_64F:
            ((double *)ptr)[idx] = v;
            break;
        default:
            break;
    }
}

static int valid_compute_type(cublasComputeType_t ct) {
    return ct == CUBLAS_COMPUTE_32F ||
           ct == CUBLAS_COMPUTE_32F_PEDANTIC ||
           ct == CUBLAS_COMPUTE_64F;
}

/* Mirrors NVIDIA cuBLAS GemmEx / GemmStridedBatchedEx hardware dtype constraints so tests
 * catch unsupported mixed A/B or cross-16-bit output tuples on CPU-only hosts. */
static int valid_gemm_ex_types(cudaDataType_t Atype, cudaDataType_t Btype,
                               cudaDataType_t Ctype, cublasComputeType_t ct) {
    if (Atype != Btype) return 0;
    if (ct == CUBLAS_COMPUTE_64F) {
        return Atype == CUDA_R_64F && Ctype == CUDA_R_64F;
    }
    if (ct == CUBLAS_COMPUTE_32F || ct == CUBLAS_COMPUTE_32F_PEDANTIC) {
        if (Atype == CUDA_R_32F && Ctype == CUDA_R_32F) return 1;
        if (Atype == CUDA_R_16F && (Ctype == CUDA_R_16F || Ctype == CUDA_R_32F)) return 1;
        if (Atype == CUDA_R_16BF && (Ctype == CUDA_R_16BF || Ctype == CUDA_R_32F)) return 1;
    }
    return 0;
}

static void colmajor_gemm_ex_one(cublasOperation_t transa, cublasOperation_t transb,
                                 int m, int n, int k,
                                 const void *alpha,
                                 const void *A, cudaDataType_t Atype, int lda,
                                 const void *B, cudaDataType_t Btype, int ldb,
                                 const void *beta,
                                 void *C, cudaDataType_t Ctype, int ldc,
                                 cublasComputeType_t computeType) {
    if (computeType == CUBLAS_COMPUTE_64F) {
        double a = *(const double *)alpha;
        double b = *(const double *)beta;
        if (Atype == CUDA_R_64F && Btype == CUDA_R_64F && Ctype == CUDA_R_64F) {
            colmajor_dgemm_one(transa, transb, m, n, k, a,
                               (const double *)A, lda,
                               (const double *)B, ldb,
                               b, (double *)C, ldc);
            return;
        }
        if (a == 0.0 || k == 0) {
            for (int j = 0; j < n; ++j) {
                for (int i = 0; i < m; ++i) {
                    ptrdiff_t cidx = (ptrdiff_t)i + (ptrdiff_t)j * (ptrdiff_t)ldc;
                    double out = (b == 0.0) ? 0.0 : (b * mock_load_elem_f64(C, Ctype, cidx));
                    mock_store_elem_f64(C, Ctype, cidx, out);
                }
            }
            return;
        }
        int ta = (transa != CUBLAS_OP_N);
        int tb = (transb != CUBLAS_OP_N);
        for (int j = 0; j < n; ++j) {
            for (int i = 0; i < m; ++i) {
                double acc = 0.0;
                for (int p = 0; p < k; ++p) {
                    ptrdiff_t aidx = ta ? ((ptrdiff_t)p + (ptrdiff_t)i * (ptrdiff_t)lda)
                                        : ((ptrdiff_t)i + (ptrdiff_t)p * (ptrdiff_t)lda);
                    ptrdiff_t bidx = tb ? ((ptrdiff_t)j + (ptrdiff_t)p * (ptrdiff_t)ldb)
                                        : ((ptrdiff_t)p + (ptrdiff_t)j * (ptrdiff_t)ldb);
                    acc += mock_load_elem_f64(A, Atype, aidx) * mock_load_elem_f64(B, Btype, bidx);
                }
                ptrdiff_t cidx = (ptrdiff_t)i + (ptrdiff_t)j * (ptrdiff_t)ldc;
                double out = (b == 0.0) ? (a * acc) : (a * acc + b * mock_load_elem_f64(C, Ctype, cidx));
                mock_store_elem_f64(C, Ctype, cidx, out);
            }
        }
        return;
    }

    float a = *(const float *)alpha;
    float b = *(const float *)beta;
    if (Atype == CUDA_R_32F && Btype == CUDA_R_32F && Ctype == CUDA_R_32F) {
        colmajor_sgemm_one(transa, transb, m, n, k, a,
                           (const float *)A, lda,
                           (const float *)B, ldb,
                           b, (float *)C, ldc);
        return;
    }
    if (a == 0.0f || k == 0) {
        for (int j = 0; j < n; ++j) {
            for (int i = 0; i < m; ++i) {
                ptrdiff_t cidx = (ptrdiff_t)i + (ptrdiff_t)j * (ptrdiff_t)ldc;
                float out = (b == 0.0f) ? 0.0f : (b * mock_load_elem_f32(C, Ctype, cidx));
                mock_store_elem_f32(C, Ctype, cidx, out);
            }
        }
        return;
    }
    int ta = (transa != CUBLAS_OP_N);
    int tb = (transb != CUBLAS_OP_N);
    for (int j = 0; j < n; ++j) {
        for (int i = 0; i < m; ++i) {
            float acc = 0.0f;
            for (int p = 0; p < k; ++p) {
                ptrdiff_t aidx = ta ? ((ptrdiff_t)p + (ptrdiff_t)i * (ptrdiff_t)lda)
                                    : ((ptrdiff_t)i + (ptrdiff_t)p * (ptrdiff_t)lda);
                ptrdiff_t bidx = tb ? ((ptrdiff_t)j + (ptrdiff_t)p * (ptrdiff_t)ldb)
                                    : ((ptrdiff_t)p + (ptrdiff_t)j * (ptrdiff_t)ldb);
                acc += mock_load_elem_f32(A, Atype, aidx) * mock_load_elem_f32(B, Btype, bidx);
            }
            ptrdiff_t cidx = (ptrdiff_t)i + (ptrdiff_t)j * (ptrdiff_t)ldc;
            float out = (b == 0.0f) ? (a * acc) : (a * acc + b * mock_load_elem_f32(C, Ctype, cidx));
            mock_store_elem_f32(C, Ctype, cidx, out);
        }
    }
}

cublasStatus_t cublasGemmEx(cublasHandle_t handle,
                            cublasOperation_t transa, cublasOperation_t transb,
                            int m, int n, int k,
                            const void *alpha,
                            const void *A, cudaDataType_t Atype, int lda,
                            const void *B, cudaDataType_t Btype, int ldb,
                            const void *beta,
                            void *C, cudaDataType_t Ctype, int ldc,
                            cublasComputeType_t computeType,
                            cublasGemmAlgo_t algo) {
    (void)algo;
    char buf[160];
    snprintf(buf, sizeof(buf), "cublasGemmEx m=%d n=%d k=%d atype=%d btype=%d ctype=%d",
             m, n, k, (int)Atype, (int)Btype, (int)Ctype);
    mock_cublas_log(buf);
    if (mock_cuda_dtype_size(Atype) == 0 ||
        mock_cuda_dtype_size(Btype) == 0 ||
        mock_cuda_dtype_size(Ctype) == 0 ||
        !valid_compute_type(computeType)) {
        return CUBLAS_STATUS_INVALID_VALUE;
    }
    if (!valid_gemm_ex_types(Atype, Btype, Ctype, computeType)) {
        return CUBLAS_STATUS_NOT_SUPPORTED;
    }
    int rc = check_gemm_args(handle, transa, transb, m, n, k, alpha, A, lda, B, ldb, beta, C, ldc);
    if (rc != CUBLAS_STATUS_SUCCESS) {
        return rc;
    }
    if (m == 0 || n == 0) {
        return CUBLAS_STATUS_SUCCESS;
    }
    colmajor_gemm_ex_one(transa, transb, m, n, k,
                         alpha, A, Atype, lda, B, Btype, ldb, beta, C, Ctype, ldc,
                         computeType);
    return CUBLAS_STATUS_SUCCESS;
}

typedef struct {
    cublasOperation_t transa, transb;
    int m, n, k, lda, ldb, ldc, batchCount;
    long long int strideA, strideB, strideC;
    cudaDataType_t Atype, Btype, Ctype;
    cublasComputeType_t computeType;
    const void *A, *B;
    void *C;
    float alpha_f, beta_f;
    double alpha_d, beta_d;
} MockGemmStridedBatchedExCtx;

static void mock_gemm_strided_batched_ex_host(const void *ctx) {
    const MockGemmStridedBatchedExCtx *c = (const MockGemmStridedBatchedExCtx *)ctx;
    size_t asz = mock_cuda_dtype_size(c->Atype);
    size_t bsz = mock_cuda_dtype_size(c->Btype);
    size_t csz = mock_cuda_dtype_size(c->Ctype);
    const void *ap = (c->computeType == CUBLAS_COMPUTE_64F) ? (const void *)&c->alpha_d : (const void *)&c->alpha_f;
    const void *bp = (c->computeType == CUBLAS_COMPUTE_64F) ? (const void *)&c->beta_d : (const void *)&c->beta_f;
    for (int b = 0; b < c->batchCount; ++b) {
        const void *Ab = c->A ? (const void *)((const uint8_t *)c->A + (ptrdiff_t)b * (ptrdiff_t)c->strideA * (ptrdiff_t)asz) : NULL;
        const void *Bb = c->B ? (const void *)((const uint8_t *)c->B + (ptrdiff_t)b * (ptrdiff_t)c->strideB * (ptrdiff_t)bsz) : NULL;
        void *Cb = (void *)((uint8_t *)c->C + (ptrdiff_t)b * (ptrdiff_t)c->strideC * (ptrdiff_t)csz);
        colmajor_gemm_ex_one(c->transa, c->transb, c->m, c->n, c->k,
                             ap, Ab, c->Atype, c->lda, Bb, c->Btype, c->ldb, bp, Cb, c->Ctype, c->ldc,
                             c->computeType);
    }
}

cublasStatus_t cublasGemmStridedBatchedEx(cublasHandle_t handle,
                                          cublasOperation_t transa, cublasOperation_t transb,
                                          int m, int n, int k,
                                          const void *alpha,
                                          const void *A, cudaDataType_t Atype, int lda, long long int strideA,
                                          const void *B, cudaDataType_t Btype, int ldb, long long int strideB,
                                          const void *beta,
                                          void *C, cudaDataType_t Ctype, int ldc, long long int strideC,
                                          int batchCount,
                                          cublasComputeType_t computeType,
                                          cublasGemmAlgo_t algo) {
    (void)algo;
    char buf[192];
    snprintf(buf, sizeof(buf),
             "cublasGemmStridedBatchedEx m=%d n=%d k=%d batch=%d atype=%d btype=%d ctype=%d",
             m, n, k, batchCount, (int)Atype, (int)Btype, (int)Ctype);
    mock_cublas_log(buf);
    size_t asz = mock_cuda_dtype_size(Atype);
    size_t bsz = mock_cuda_dtype_size(Btype);
    size_t csz = mock_cuda_dtype_size(Ctype);
    if (batchCount < 0 || asz == 0 || bsz == 0 || csz == 0 || !valid_compute_type(computeType)) {
        return CUBLAS_STATUS_INVALID_VALUE;
    }
    if (!valid_gemm_ex_types(Atype, Btype, Ctype, computeType)) {
        return CUBLAS_STATUS_NOT_SUPPORTED;
    }
    int rc = check_gemm_args(handle, transa, transb, m, n, k, alpha, A, lda, B, ldb, beta, C, ldc);
    if (rc != CUBLAS_STATUS_SUCCESS) {
        return rc;
    }
    if (batchCount == 0 || m == 0 || n == 0) {
        return CUBLAS_STATUS_SUCCESS;
    }
    const MockStreamAbi *ms = (const MockStreamAbi *)(const void *)handle->stream;
    if (ms && ms->magic == MOCK_STREAM_MAGIC && ms->enqueue_host) {
        MockGemmStridedBatchedExCtx c;
        memset(&c, 0, sizeof(c));
        c.transa = transa; c.transb = transb;
        c.m = m; c.n = n; c.k = k;
        c.lda = lda; c.ldb = ldb; c.ldc = ldc;
        c.batchCount = batchCount;
        c.strideA = strideA; c.strideB = strideB; c.strideC = strideC;
        c.Atype = Atype; c.Btype = Btype; c.Ctype = Ctype;
        c.computeType = computeType;
        c.A = A; c.B = B; c.C = C;
        if (computeType == CUBLAS_COMPUTE_64F) {
            c.alpha_d = *(const double *)alpha;
            c.beta_d = *(const double *)beta;
        } else {
            c.alpha_f = *(const float *)alpha;
            c.beta_f = *(const float *)beta;
        }
        return ms->enqueue_host(handle->stream, mock_gemm_strided_batched_ex_host, &c, sizeof(c)) == CUDA_SUCCESS
            ? CUBLAS_STATUS_SUCCESS : CUBLAS_STATUS_EXECUTION_FAILED;
    }
    for (int b = 0; b < batchCount; ++b) {
        const void *Ab = A ? (const void *)((const uint8_t *)A + (ptrdiff_t)b * (ptrdiff_t)strideA * (ptrdiff_t)asz) : NULL;
        const void *Bb = B ? (const void *)((const uint8_t *)B + (ptrdiff_t)b * (ptrdiff_t)strideB * (ptrdiff_t)bsz) : NULL;
        void *Cb = (void *)((uint8_t *)C + (ptrdiff_t)b * (ptrdiff_t)strideC * (ptrdiff_t)csz);
        colmajor_gemm_ex_one(transa, transb, m, n, k,
                             alpha, Ab, Atype, lda, Bb, Btype, ldb, beta, Cb, Ctype, ldc,
                             computeType);
    }
    return CUBLAS_STATUS_SUCCESS;
}

/* Compact 3-arg probe for Pure-Alien FFI tests exercising cublasGemmStridedBatchedEx dtype guards.
 * Encodes create failure as -(100 + cr) and destroy failure as -(200 + dr) so setup/teardown
 * errors can never masquerade as GEMM status codes (e.g. CUBLAS_STATUS_NOT_SUPPORTED == 15). */
int mock_cublas_probe_bmm_ex_dtypes(int atype, int btype, int ctype) {
    cublasHandle_t ch = NULL;
    cublasStatus_t cr = cublasCreate_v2(&ch);
    if (cr != CUBLAS_STATUS_SUCCESS || !ch) return -(100 + (cr ? (int)cr : (int)CUBLAS_STATUS_NOT_INITIALIZED));
    float a[4] = {0}, b[4] = {0}, c[4] = {0}, alpha = 1.0f, beta = 0.0f;
    cublasStatus_t st = cublasGemmStridedBatchedEx(
        ch, CUBLAS_OP_N, CUBLAS_OP_N, 2, 2, 2, &alpha,
        a, (cudaDataType_t)atype, 2, 4, b, (cudaDataType_t)btype, 2, 4, &beta,
        c, (cudaDataType_t)ctype, 2, 4, 1, CUBLAS_COMPUTE_32F, CUBLAS_GEMM_DEFAULT_TENSOR_OP);
    cublasStatus_t dr = cublasDestroy_v2(ch);
    if (dr != CUBLAS_STATUS_SUCCESS) return -(200 + (int)dr);
    return (int)st;
}
