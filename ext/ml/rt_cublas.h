#ifndef ALIEN_ML_RT_CUBLAS_H
#define ALIEN_ML_RT_CUBLAS_H

#include "rt_common.h"

static bool rt_cublas_load_sym(void *h, const char *name, void *dst) {
    void *sym = dlsym(h, name);
    if (!sym) return false;
    memcpy(dst, &sym, sizeof(sym));
    return true;
}

static bool rt_cublas_init(RtState *st) {
    memset(&st->cublas, 0, sizeof(st->cublas));

    const char *no_cublas = getenv("ALIEN_ML_NO_CUBLAS");
    if (no_cublas && strcmp(no_cublas, "1") == 0) {
        return false;
    }
    if (!st->is_cuda || !st->cu.loaded) {
        return false;
    }

    const char *allow_mock = getenv("ALIEN_ML_ALLOW_MOCK");
    const char *mock_cublas = getenv("ALIEN_ML_CUBLAS_LIB");
    const char *mock_cuda = getenv("ALIEN_ML_CUDA_LIB");
    bool is_mock_mode = (allow_mock && strcmp(allow_mock, "1") == 0);

    void *h = NULL;
    if (is_mock_mode && mock_cublas && mock_cublas[0] != '\0') {
        fprintf(stderr, "[alien-ml-rt] WARNING: loading test mock cuBLAS lib: %s\n", mock_cublas);
        h = dlopen(mock_cublas, RTLD_NOW | RTLD_LOCAL);
    } else if (is_mock_mode && mock_cuda && mock_cuda[0] != '\0') {
        /* Mock CUDA active without explicit mock cuBLAS: do not bind system libcublas to mock stream */
        return false;
    } else {
        static const char *const CANDIDATES[] = {
            "libcublas.so.12",
            "libcublas.so.13",
            "libcublas.so.11",
            "libcublas.so"
        };
        for (size_t i = 0; i < sizeof(CANDIDATES) / sizeof(CANDIDATES[0]); ++i) {
            h = dlopen(CANDIDATES[i], RTLD_NOW | RTLD_LOCAL);
            if (h) break;
        }
    }

    if (!h) {
        return false;
    }

    CublasApi cb;
    memset(&cb, 0, sizeof(cb));
    cb.dl_handle = h;

    bool ok = true;
    ok = ok && rt_cublas_load_sym(h, "cublasCreate_v2", &cb.cublasCreate_v2);
    ok = ok && rt_cublas_load_sym(h, "cublasDestroy_v2", &cb.cublasDestroy_v2);
    ok = ok && rt_cublas_load_sym(h, "cublasSetStream_v2", &cb.cublasSetStream_v2);
    ok = ok && rt_cublas_load_sym(h, "cublasSgemm_v2", &cb.cublasSgemm_v2);
    ok = ok && rt_cublas_load_sym(h, "cublasDgemm_v2", &cb.cublasDgemm_v2);
    ok = ok && rt_cublas_load_sym(h, "cublasSgemmStridedBatched", &cb.cublasSgemmStridedBatched);
    ok = ok && rt_cublas_load_sym(h, "cublasDgemmStridedBatched", &cb.cublasDgemmStridedBatched);
    /* Optional: request pedantic IEEE FP32 math (prevents silent TF32 contraction on Ampere/Hopper) */
    (void)rt_cublas_load_sym(h, "cublasSetMathMode", &cb.cublasSetMathMode);

    if (!ok) {
        dlclose(h);
        return false;
    }

    if (cb.cublasCreate_v2(&cb.handle) != CUBLAS_STATUS_SUCCESS) {
        dlclose(h);
        return false;
    }

    if (cb.cublasSetStream_v2(cb.handle, st->cu.stream) != CUBLAS_STATUS_SUCCESS) {
        (void)cb.cublasDestroy_v2(cb.handle);
        dlclose(h);
        return false;
    }

    if (cb.cublasSetMathMode) {
        (void)cb.cublasSetMathMode(cb.handle, CUBLAS_PEDANTIC_MATH);
    }

    cb.loaded = true;
    st->cublas = cb;
    return true;
}

static void rt_cublas_shutdown(RtState *st) {
    if (st->cublas.loaded && st->cublas.handle && st->cublas.cublasDestroy_v2) {
        (void)st->cublas.cublasDestroy_v2(st->cublas.handle);
        st->cublas.handle = NULL;
    }
    if (st->cublas.dl_handle) {
        dlclose(st->cublas.dl_handle);
        st->cublas.dl_handle = NULL;
    }
    st->cublas.loaded = false;
}

static bool rt_cublas_zero_slot(RtState *st, RtSlot *C, char *errbuf, size_t errsz) {
    if (C->nbytes == 0) return true;
    if (st->cu.cuMemsetD8_v2) {
        CUresult r = st->cu.cuMemsetD8_v2(C->dev_ptr, 0, C->nbytes);
        if (r != CUDA_SUCCESS) {
            if (errbuf && errsz > 0) snprintf(errbuf, errsz, "cuMemsetD8_v2 zeroing C failed: %d", r);
            return false;
        }
        return true;
    }
    uint8_t zeros[8192];
    memset(zeros, 0, sizeof(zeros));
    size_t off = 0;
    while (off < C->nbytes) {
        size_t chunk = C->nbytes - off;
        if (chunk > sizeof(zeros)) chunk = sizeof(zeros);
        CUresult r = st->cu.cuMemcpyHtoD_v2(C->dev_ptr + (CUdeviceptr)off, zeros, chunk);
        if (r != CUDA_SUCCESS) {
            if (errbuf && errsz > 0) snprintf(errbuf, errsz, "cuMemcpyHtoD_v2 zeroing C failed: %d", r);
            return false;
        }
        off += chunk;
    }
    return true;
}

static bool rt_cublas_gemm(RtState *st, RtSlot *A, RtSlot *B, RtSlot *C,
                           int64_t M, int64_t N, int64_t K, bool ta, bool tb,
                           char *errbuf, size_t errsz) {
    if (!st || !st->is_cuda || !st->cu.loaded || !st->cublas.loaded) {
        if (errbuf && errsz > 0) snprintf(errbuf, errsz, "cuBLAS not initialized");
        return false;
    }
    if (!A || !B || !C || !A->is_cuda || !B->is_cuda || !C->is_cuda) {
        if (errbuf && errsz > 0) snprintf(errbuf, errsz, "cuBLAS GEMM requires CUDA slots");
        return false;
    }
    if (A->dtype != B->dtype || A->dtype != C->dtype ||
        (A->dtype != DT_F32 && A->dtype != DT_F64)) {
        if (errbuf && errsz > 0) snprintf(errbuf, errsz, "cuBLAS GEMM requires matching f32 or f64 dtypes");
        return false;
    }
    if (M < 0 || N < 0 || K < 0 ||
        M > INT_MAX || N > INT_MAX || K > INT_MAX) {
        if (errbuf && errsz > 0) snprintf(errbuf, errsz, "cuBLAS GEMM dimensions out of int range");
        return false;
    }
    int64_t mk = 0, kn = 0, mn = 0;
    if (__builtin_mul_overflow(M, K, &mk) ||
        __builtin_mul_overflow(K, N, &kn) ||
        __builtin_mul_overflow(M, N, &mn) ||
        A->numel < mk || B->numel < kn || C->numel < mn) {
        if (errbuf && errsz > 0) snprintf(errbuf, errsz, "cuBLAS GEMM buffer size mismatch");
        return false;
    }

    if (M == 0 || N == 0) {
        return true;
    }
    if (K == 0) {
        return rt_cublas_zero_slot(st, C, errbuf, errsz);
    }

    /* Row-major C[M, N] = op(A)[M, K] @ op(B)[K, N]
     * Equivalent column-major: C_col[N, M] = opB(B_col) @ opA(A_col) */
    cublasOperation_t opB = tb ? CUBLAS_OP_T : CUBLAS_OP_N;
    cublasOperation_t opA = ta ? CUBLAS_OP_T : CUBLAS_OP_N;
    int m = (int)N;
    int n = (int)M;
    int k = (int)K;
    int ldb = (int)(tb ? K : N);
    int lda = (int)(ta ? M : K);
    int ldc = (int)N;

    cublasStatus_t status;
    if (A->dtype == DT_F32) {
        float alpha = 1.0f;
        float beta = 0.0f;
        status = st->cublas.cublasSgemm_v2(
            st->cublas.handle, opB, opA, m, n, k,
            &alpha,
            (const float *)(uintptr_t)B->dev_ptr, ldb,
            (const float *)(uintptr_t)A->dev_ptr, lda,
            &beta,
            (float *)(uintptr_t)C->dev_ptr, ldc);
    } else {
        double alpha = 1.0;
        double beta = 0.0;
        status = st->cublas.cublasDgemm_v2(
            st->cublas.handle, opB, opA, m, n, k,
            &alpha,
            (const double *)(uintptr_t)B->dev_ptr, ldb,
            (const double *)(uintptr_t)A->dev_ptr, lda,
            &beta,
            (double *)(uintptr_t)C->dev_ptr, ldc);
    }

    if (status != CUBLAS_STATUS_SUCCESS) {
        if (errbuf && errsz > 0) snprintf(errbuf, errsz, "cuBLAS GEMM failed: status=%d", status);
        return false;
    }
    st->cublas_calls++;
    return true;
}

static bool rt_cublas_bmm(RtState *st, RtSlot *A, RtSlot *B, RtSlot *C,
                          int64_t batch, int64_t M, int64_t N, int64_t K, bool ta, bool tb,
                          char *errbuf, size_t errsz) {
    if (!st || !st->is_cuda || !st->cu.loaded || !st->cublas.loaded) {
        if (errbuf && errsz > 0) snprintf(errbuf, errsz, "cuBLAS not initialized");
        return false;
    }
    if (!A || !B || !C || !A->is_cuda || !B->is_cuda || !C->is_cuda) {
        if (errbuf && errsz > 0) snprintf(errbuf, errsz, "cuBLAS BMM requires CUDA slots");
        return false;
    }
    if (A->dtype != B->dtype || A->dtype != C->dtype ||
        (A->dtype != DT_F32 && A->dtype != DT_F64)) {
        if (errbuf && errsz > 0) snprintf(errbuf, errsz, "cuBLAS BMM requires matching f32 or f64 dtypes");
        return false;
    }
    if (batch < 0 || M < 0 || N < 0 || K < 0 ||
        batch > INT_MAX || M > INT_MAX || N > INT_MAX || K > INT_MAX) {
        if (errbuf && errsz > 0) snprintf(errbuf, errsz, "cuBLAS BMM dimensions out of int range");
        return false;
    }
    int64_t mk = 0, bmk = 0, kn = 0, bkn = 0, mn = 0, bmn = 0;
    if (__builtin_mul_overflow(M, K, &mk) || __builtin_mul_overflow(batch, mk, &bmk) ||
        __builtin_mul_overflow(K, N, &kn) || __builtin_mul_overflow(batch, kn, &bkn) ||
        __builtin_mul_overflow(M, N, &mn) || __builtin_mul_overflow(batch, mn, &bmn) ||
        A->numel < bmk || B->numel < bkn || C->numel < bmn) {
        if (errbuf && errsz > 0) snprintf(errbuf, errsz, "cuBLAS BMM buffer size mismatch");
        return false;
    }

    if (batch == 0 || M == 0 || N == 0) {
        return true;
    }
    if (K == 0) {
        return rt_cublas_zero_slot(st, C, errbuf, errsz);
    }

    cublasOperation_t opB = tb ? CUBLAS_OP_T : CUBLAS_OP_N;
    cublasOperation_t opA = ta ? CUBLAS_OP_T : CUBLAS_OP_N;
    int m = (int)N;
    int n = (int)M;
    int k = (int)K;
    int ldb = (int)(tb ? K : N);
    int lda = (int)(ta ? M : K);
    int ldc = (int)N;
    long long int strideB = (long long int)kn;
    long long int strideA = (long long int)mk;
    long long int strideC = (long long int)mn;

    cublasStatus_t status;
    if (A->dtype == DT_F32) {
        float alpha = 1.0f;
        float beta = 0.0f;
        status = st->cublas.cublasSgemmStridedBatched(
            st->cublas.handle, opB, opA, m, n, k,
            &alpha,
            (const float *)(uintptr_t)B->dev_ptr, ldb, strideB,
            (const float *)(uintptr_t)A->dev_ptr, lda, strideA,
            &beta,
            (float *)(uintptr_t)C->dev_ptr, ldc, strideC,
            (int)batch);
    } else {
        double alpha = 1.0;
        double beta = 0.0;
        status = st->cublas.cublasDgemmStridedBatched(
            st->cublas.handle, opB, opA, m, n, k,
            &alpha,
            (const double *)(uintptr_t)B->dev_ptr, ldb, strideB,
            (const double *)(uintptr_t)A->dev_ptr, lda, strideA,
            &beta,
            (double *)(uintptr_t)C->dev_ptr, ldc, strideC,
            (int)batch);
    }

    if (status != CUBLAS_STATUS_SUCCESS) {
        if (errbuf && errsz > 0) snprintf(errbuf, errsz, "cuBLAS BMM failed: status=%d", status);
        return false;
    }
    st->cublas_calls++;
    return true;
}

#endif /* ALIEN_ML_RT_CUBLAS_H */
