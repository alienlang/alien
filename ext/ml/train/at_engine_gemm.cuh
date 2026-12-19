#ifndef ALIEN_TRAIN_ENGINE_GEMM_CUH
#define ALIEN_TRAIN_ENGINE_GEMM_CUH

#include <cuda_runtime.h>
#include <cuda_bf16.h>
#include <cublasLt.h>
#include <stdint.h>
#include <unordered_map>
#include <algorithm>
#include <cstring>

namespace at_gemm {

struct GemmKey {
    int32_t m, n, k;
    int32_t lda, ldb, ldc;
    uint8_t opA, opB;
    uint8_t dt_cd; /* 0 = BF16, 1 = FP32 */
    uint8_t beta_nonzero;
    uint8_t det;
    uint8_t align_a, align_b, align_c; /* log2 or capped byte alignment (up to 256 -> encoded as bytes/1 or log2) */

    bool operator==(const GemmKey &o) const {
        return std::memcmp(this, &o, sizeof(GemmKey)) == 0;
    }
};

static inline uint32_t ptr_align_bytes_capped(const void *p) {
    uintptr_t u = reinterpret_cast<uintptr_t>(p);
    if (u == 0u) return 256u;
    uintptr_t low = u & (~u + 1u);
    return (low >= 256u) ? 256u : (uint32_t)low;
}

static inline uint8_t encode_align(uint32_t a) {
    /* Encode power-of-two alignment in [1..256] cleanly into uint8_t (256 -> 0) */
    return (a >= 256u) ? (uint8_t)0u : (uint8_t)a;
}

struct GemmKeyHash {
    size_t operator()(const GemmKey &k) const {
        const uint8_t *p = reinterpret_cast<const uint8_t *>(&k);
        uint64_t h = 14695981039346656037ULL;
        for (size_t i = 0; i < sizeof(GemmKey); ++i) {
            h ^= (uint64_t)p[i];
            h *= 1099511628211ULL;
        }
        return (size_t)h;
    }
};

struct CachedGemm {
    cublasLtMatmulDesc_t opDesc;
    cublasLtMatrixLayout_t aDesc;
    cublasLtMatrixLayout_t bDesc;
    cublasLtMatrixLayout_t cDesc;
    cublasLtMatrixLayout_t dDesc;
    cublasLtMatmulAlgo_t algo;
    int has_algo;
};

struct Fp8GemmKey {
    int32_t m, n, k;
    uint8_t a_is_e5m2;
    uint8_t out_fp32;
    uint8_t beta_nonzero;
    uint8_t fast_accum;
    uint8_t det;
    uint8_t align_a, align_b, align_c;
    uint32_t _pad;
    uintptr_t scale_cmA_ptr;
    uintptr_t scale_cmB_ptr;

    bool operator==(const Fp8GemmKey &o) const {
        return m == o.m && n == o.n && k == o.k &&
               a_is_e5m2 == o.a_is_e5m2 && out_fp32 == o.out_fp32 &&
               beta_nonzero == o.beta_nonzero && fast_accum == o.fast_accum &&
               det == o.det && align_a == o.align_a &&
               align_b == o.align_b && align_c == o.align_c &&
               scale_cmA_ptr == o.scale_cmA_ptr && scale_cmB_ptr == o.scale_cmB_ptr;
    }
};
static_assert(sizeof(Fp8GemmKey) == 40, "Fp8GemmKey must have explicit zero-padding layout");

struct Fp8GemmKeyHash {
    size_t operator()(const Fp8GemmKey &k) const {
        auto mix = [](uint64_t h, uint64_t v) -> uint64_t {
            h ^= v;
            h *= 1099511628211ULL;
            return h;
        };
        uint64_t h = 14695981039346656037ULL;
        h = mix(h, (uint64_t)(uint32_t)k.m);
        h = mix(h, (uint64_t)(uint32_t)k.n);
        h = mix(h, (uint64_t)(uint32_t)k.k);
        const uint64_t flags =
            ((uint64_t)k.a_is_e5m2) | ((uint64_t)k.out_fp32 << 8) |
            ((uint64_t)k.beta_nonzero << 16) | ((uint64_t)k.fast_accum << 24) |
            ((uint64_t)k.det << 32) | ((uint64_t)k.align_a << 40) |
            ((uint64_t)k.align_b << 48) | ((uint64_t)k.align_c << 56);
        h = mix(h, flags);
        h = mix(h, (uint64_t)k.scale_cmA_ptr);
        h = mix(h, (uint64_t)k.scale_cmB_ptr);
        return (size_t)h;
    }
};

struct LtRunner {
    cublasLtHandle_t handle = nullptr;
    void *workspace = nullptr;
    size_t ws_bytes = 0;
    int deterministic = 0;
    std::unordered_map<GemmKey, CachedGemm, GemmKeyHash> cache;
    std::unordered_map<Fp8GemmKey, CachedGemm, Fp8GemmKeyHash> fp8_cache;

    int init(size_t workspace_bytes, int det) {
        deterministic = det;
        ws_bytes = workspace_bytes;
        if (cublasLtCreate(&handle) != CUBLAS_STATUS_SUCCESS) return -1;
        if (cudaMalloc(&workspace, ws_bytes) != cudaSuccess) {
            cublasLtDestroy(handle);
            handle = nullptr;
            return -2;
        }
        return 0;
    }

    void destroy() {
        for (auto &kv : cache) {
            cublasLtMatrixLayoutDestroy(kv.second.aDesc);
            cublasLtMatrixLayoutDestroy(kv.second.bDesc);
            cublasLtMatrixLayoutDestroy(kv.second.cDesc);
            cublasLtMatrixLayoutDestroy(kv.second.dDesc);
            cublasLtMatmulDescDestroy(kv.second.opDesc);
        }
        cache.clear();
        for (auto &kv : fp8_cache) {
            cublasLtMatrixLayoutDestroy(kv.second.aDesc);
            cublasLtMatrixLayoutDestroy(kv.second.bDesc);
            cublasLtMatrixLayoutDestroy(kv.second.cDesc);
            cublasLtMatrixLayoutDestroy(kv.second.dDesc);
            cublasLtMatmulDescDestroy(kv.second.opDesc);
        }
        fp8_cache.clear();
        if (workspace) {
            cudaFree(workspace);
            workspace = nullptr;
        }
        if (handle) {
            cublasLtDestroy(handle);
            handle = nullptr;
        }
    }

    /* Row-major GEMM: D[M, N] = alpha * op(A) @ op(B) + beta * C[M, N]
     * Translated to col-major: D^T[N, M] = alpha * op(B)^T @ op(A)^T + beta * C^T[N, M]
     * transA_row: 0 -> A is [M, K] row-major (col-major K x M, op=N)
     *             1 -> A is [K, M] row-major (col-major M x K, op=T)
     * transB_row: 0 -> B is [K, N] row-major (col-major N x K, op=N)
     *             1 -> B is [N, K] row-major (col-major K x N, op=T)
     */
    CachedGemm *get_or_tune(
        int M, int N, int K,
        int transA_row, int lda_row,
        int transB_row, int ldb_row,
        int ldc_row,
        int out_fp32,
        int beta_nonzero,
        const void *dA_sample,
        const void *dB_sample,
        void *dC_sample,
        cudaStream_t tune_stream,
        int do_benchmark
    ) {
        /* Col-major dims: cm = N, cn = M, ck = K; cm_A = B_row, cm_B = A_row */
        const int cm = N;
        const int cn = M;
        const int ck = K;
        const cublasOperation_t op_cmA = transB_row ? CUBLAS_OP_T : CUBLAS_OP_N;
        const cublasOperation_t op_cmB = transA_row ? CUBLAS_OP_T : CUBLAS_OP_N;
        const int rows_cmA = transB_row ? ck : cm;
        const int cols_cmA = transB_row ? cm : ck;
        const int rows_cmB = transA_row ? cn : ck;
        const int cols_cmB = transA_row ? ck : cn;

        /* Col-major A is row-major B (dB_sample); col-major B is row-major A (dA_sample); C/D is dC_sample */
        const uint32_t align_cmA = ptr_align_bytes_capped(dB_sample);
        const uint32_t align_cmB = ptr_align_bytes_capped(dA_sample);
        const uint32_t align_cmC = ptr_align_bytes_capped(dC_sample);

        GemmKey key{};
        key.m = cm; key.n = cn; key.k = ck;
        key.lda = ldb_row; key.ldb = lda_row; key.ldc = ldc_row;
        key.opA = (uint8_t)op_cmA;
        key.opB = (uint8_t)op_cmB;
        key.dt_cd = (uint8_t)(out_fp32 ? 1 : 0);
        key.beta_nonzero = (uint8_t)(beta_nonzero ? 1 : 0);
        key.det = (uint8_t)(deterministic ? 1 : 0);
        key.align_a = encode_align(align_cmA);
        key.align_b = encode_align(align_cmB);
        key.align_c = encode_align(align_cmC);

        auto it = cache.find(key);
        if (it != cache.end()) return &it->second;

        struct CgGuard {
            CachedGemm cg{};
            bool armed = true;
            ~CgGuard() {
                if (!armed) return;
                if (cg.aDesc) cublasLtMatrixLayoutDestroy(cg.aDesc);
                if (cg.bDesc) cublasLtMatrixLayoutDestroy(cg.bDesc);
                if (cg.cDesc) cublasLtMatrixLayoutDestroy(cg.cDesc);
                if (cg.dDesc) cublasLtMatrixLayoutDestroy(cg.dDesc);
                if (cg.opDesc) cublasLtMatmulDescDestroy(cg.opDesc);
            }
        } guard;
        CachedGemm &cg = guard.cg;
        cudaDataType_t dt_ab = CUDA_R_16BF;
        cudaDataType_t dt_cd = out_fp32 ? CUDA_R_32F : CUDA_R_16BF;

        if (cublasLtMatmulDescCreate(&cg.opDesc, CUBLAS_COMPUTE_32F, CUDA_R_32F) != CUBLAS_STATUS_SUCCESS ||
            cublasLtMatmulDescSetAttribute(cg.opDesc, CUBLASLT_MATMUL_DESC_TRANSA, &op_cmA, sizeof(op_cmA)) != CUBLAS_STATUS_SUCCESS ||
            cublasLtMatmulDescSetAttribute(cg.opDesc, CUBLASLT_MATMUL_DESC_TRANSB, &op_cmB, sizeof(op_cmB)) != CUBLAS_STATUS_SUCCESS ||
            cublasLtMatrixLayoutCreate(&cg.aDesc, dt_ab, rows_cmA, cols_cmA, ldb_row) != CUBLAS_STATUS_SUCCESS ||
            cublasLtMatrixLayoutCreate(&cg.bDesc, dt_ab, rows_cmB, cols_cmB, lda_row) != CUBLAS_STATUS_SUCCESS ||
            cublasLtMatrixLayoutCreate(&cg.cDesc, dt_cd, cm, cn, ldc_row) != CUBLAS_STATUS_SUCCESS ||
            cublasLtMatrixLayoutCreate(&cg.dDesc, dt_cd, cm, cn, ldc_row) != CUBLAS_STATUS_SUCCESS) {
            return nullptr;
        }

        if (!deterministic) {
            /* Non-deterministic fast path: use cuBLASLt's internal tuned kernel selector (algo = nullptr),
             * avoiding thermal/zero-data warmup bias while cutting engine cold-start time to ~1s. */
            cg.has_algo = 0;
            auto res = cache.emplace(key, cg);
            guard.armed = false;
            return &res.first->second;
        }

        cublasLtMatmulPreference_t pref = nullptr;
        uint32_t red_mask = CUBLASLT_REDUCTION_SCHEME_NONE;
        if (cublasLtMatmulPreferenceCreate(&pref) != CUBLAS_STATUS_SUCCESS ||
            cublasLtMatmulPreferenceSetAttribute(pref, CUBLASLT_MATMUL_PREF_MAX_WORKSPACE_BYTES, &ws_bytes, sizeof(ws_bytes)) != CUBLAS_STATUS_SUCCESS ||
            cublasLtMatmulPreferenceSetAttribute(pref, CUBLASLT_MATMUL_PREF_MIN_ALIGNMENT_A_BYTES, &align_cmA, sizeof(align_cmA)) != CUBLAS_STATUS_SUCCESS ||
            cublasLtMatmulPreferenceSetAttribute(pref, CUBLASLT_MATMUL_PREF_MIN_ALIGNMENT_B_BYTES, &align_cmB, sizeof(align_cmB)) != CUBLAS_STATUS_SUCCESS ||
            cublasLtMatmulPreferenceSetAttribute(pref, CUBLASLT_MATMUL_PREF_MIN_ALIGNMENT_C_BYTES, &align_cmC, sizeof(align_cmC)) != CUBLAS_STATUS_SUCCESS ||
            cublasLtMatmulPreferenceSetAttribute(pref, CUBLASLT_MATMUL_PREF_MIN_ALIGNMENT_D_BYTES, &align_cmC, sizeof(align_cmC)) != CUBLAS_STATUS_SUCCESS ||
            cublasLtMatmulPreferenceSetAttribute(pref, CUBLASLT_MATMUL_PREF_REDUCTION_SCHEME_MASK, &red_mask, sizeof(red_mask)) != CUBLAS_STATUS_SUCCESS) {
            if (pref) cublasLtMatmulPreferenceDestroy(pref);
            return nullptr;
        }

        constexpr int MAX_ALGOS = 16;
        cublasLtMatmulHeuristicResult_t algos[MAX_ALGOS];
        int returned = 0;
        cublasStatus_t hs = cublasLtMatmulAlgoGetHeuristic(
            handle, cg.opDesc, cg.aDesc, cg.bDesc, cg.cDesc, cg.dDesc, pref, MAX_ALGOS, algos, &returned);
        cublasLtMatmulPreferenceDestroy(pref);

        /* Fail closed in --deterministic mode: never drop CUBLASLT_REDUCTION_SCHEME_NONE */
        if (hs != CUBLAS_STATUS_SUCCESS || returned == 0) {
            return nullptr;
        }

        (void)tune_stream; (void)do_benchmark;
        cg.algo = algos[0].algo;
        cg.has_algo = 1;
        auto res = cache.emplace(key, cg);
        guard.armed = false;
        return &res.first->second;
    }

    cublasStatus_t run_rowmajor(
        int M, int N, int K,
        int transA_row, const void *dA, int lda_row,
        int transB_row, const void *dB, int ldb_row,
        void *dC, int ldc_row,
        int out_fp32,
        float alpha, float beta,
        cudaStream_t stream,
        int do_benchmark = 0
    ) {
        CachedGemm *cg = get_or_tune(
            M, N, K, transA_row, lda_row, transB_row, ldb_row, ldc_row,
            out_fp32, (beta != 0.0f) ? 1 : 0,
            dA, dB, dC, stream, do_benchmark);
        if (!cg) return CUBLAS_STATUS_NOT_SUPPORTED;
        return cublasLtMatmul(
            handle, cg->opDesc, &alpha,
            dB, cg->aDesc,
            dA, cg->bDesc,
            &beta,
            dC, cg->cDesc,
            dC, cg->dDesc,
            cg->has_algo ? &cg->algo : nullptr, workspace, ws_bytes, stream);
    }

    /* Row-major FP8 TN GEMM: D[M, N] = alpha * A_row[M, K] @ B_row[N, K]^T + beta * C[M, N]
     * Col-major: cmA = B_row (K x N, op=T, E4M3), cmB = A_row (K x M, op=N, E4M3 or E5M2). */
    CachedGemm *get_or_tune_fp8_tn(
        int M, int N, int K,
        int a_is_e5m2,
        int out_fp32,
        int beta_nonzero,
        int fast_accum,
        const void *dA, const float *d_inv_scale_a,
        const void *dB, const float *d_inv_scale_b,
        void *dC
    ) {
        const uint32_t align_cmA = ptr_align_bytes_capped(dB);
        const uint32_t align_cmB = ptr_align_bytes_capped(dA);
        const uint32_t align_cmC = ptr_align_bytes_capped(dC);

        Fp8GemmKey key{};
        key.m = N; key.n = M; key.k = K;
        key.a_is_e5m2 = (uint8_t)(a_is_e5m2 ? 1 : 0);
        key.out_fp32 = (uint8_t)(out_fp32 ? 1 : 0);
        key.beta_nonzero = (uint8_t)(beta_nonzero ? 1 : 0);
        key.fast_accum = (uint8_t)(fast_accum ? 1 : 0);
        key.det = (uint8_t)(deterministic ? 1 : 0);
        key.align_a = encode_align(align_cmA);
        key.align_b = encode_align(align_cmB);
        key.align_c = encode_align(align_cmC);
        key.scale_cmA_ptr = reinterpret_cast<uintptr_t>(d_inv_scale_b);
        key.scale_cmB_ptr = reinterpret_cast<uintptr_t>(d_inv_scale_a);

        auto it = fp8_cache.find(key);
        if (it != fp8_cache.end()) return &it->second;

        struct CgGuard {
            CachedGemm cg{};
            bool armed = true;
            ~CgGuard() {
                if (!armed) return;
                if (cg.aDesc) cublasLtMatrixLayoutDestroy(cg.aDesc);
                if (cg.bDesc) cublasLtMatrixLayoutDestroy(cg.bDesc);
                if (cg.cDesc) cublasLtMatrixLayoutDestroy(cg.cDesc);
                if (cg.dDesc) cublasLtMatrixLayoutDestroy(cg.dDesc);
                if (cg.opDesc) cublasLtMatmulDescDestroy(cg.opDesc);
            }
        } guard;
        CachedGemm &cg = guard.cg;

        const cublasOperation_t op_cmA = CUBLAS_OP_T;
        const cublasOperation_t op_cmB = CUBLAS_OP_N;
        const cudaDataType_t dt_cmA = CUDA_R_8F_E4M3;
        const cudaDataType_t dt_cmB = a_is_e5m2 ? CUDA_R_8F_E5M2 : CUDA_R_8F_E4M3;
        const cudaDataType_t dt_cd  = out_fp32 ? CUDA_R_32F : CUDA_R_16BF;
        const int8_t fa = fast_accum ? (int8_t)1 : (int8_t)0;
        const void *sc_a = d_inv_scale_b;
        const void *sc_b = d_inv_scale_a;

        if (cublasLtMatmulDescCreate(&cg.opDesc, CUBLAS_COMPUTE_32F, CUDA_R_32F) != CUBLAS_STATUS_SUCCESS ||
            cublasLtMatmulDescSetAttribute(cg.opDesc, CUBLASLT_MATMUL_DESC_TRANSA, &op_cmA, sizeof(op_cmA)) != CUBLAS_STATUS_SUCCESS ||
            cublasLtMatmulDescSetAttribute(cg.opDesc, CUBLASLT_MATMUL_DESC_TRANSB, &op_cmB, sizeof(op_cmB)) != CUBLAS_STATUS_SUCCESS ||
            cublasLtMatmulDescSetAttribute(cg.opDesc, CUBLASLT_MATMUL_DESC_A_SCALE_POINTER, &sc_a, sizeof(sc_a)) != CUBLAS_STATUS_SUCCESS ||
            cublasLtMatmulDescSetAttribute(cg.opDesc, CUBLASLT_MATMUL_DESC_B_SCALE_POINTER, &sc_b, sizeof(sc_b)) != CUBLAS_STATUS_SUCCESS ||
            cublasLtMatmulDescSetAttribute(cg.opDesc, CUBLASLT_MATMUL_DESC_FAST_ACCUM, &fa, sizeof(fa)) != CUBLAS_STATUS_SUCCESS ||
            cublasLtMatrixLayoutCreate(&cg.aDesc, dt_cmA, K, N, K) != CUBLAS_STATUS_SUCCESS ||
            cublasLtMatrixLayoutCreate(&cg.bDesc, dt_cmB, K, M, K) != CUBLAS_STATUS_SUCCESS ||
            cublasLtMatrixLayoutCreate(&cg.cDesc, dt_cd, N, M, N) != CUBLAS_STATUS_SUCCESS ||
            cublasLtMatrixLayoutCreate(&cg.dDesc, dt_cd, N, M, N) != CUBLAS_STATUS_SUCCESS) {
            return nullptr;
        }

        if (!deterministic) {
            cg.has_algo = 0;
            auto res = fp8_cache.emplace(key, cg);
            guard.armed = false;
            return &res.first->second;
        }

        cublasLtMatmulPreference_t pref = nullptr;
        uint32_t red_mask = CUBLASLT_REDUCTION_SCHEME_NONE;
        if (cublasLtMatmulPreferenceCreate(&pref) != CUBLAS_STATUS_SUCCESS ||
            cublasLtMatmulPreferenceSetAttribute(pref, CUBLASLT_MATMUL_PREF_MAX_WORKSPACE_BYTES, &ws_bytes, sizeof(ws_bytes)) != CUBLAS_STATUS_SUCCESS ||
            cublasLtMatmulPreferenceSetAttribute(pref, CUBLASLT_MATMUL_PREF_MIN_ALIGNMENT_A_BYTES, &align_cmA, sizeof(align_cmA)) != CUBLAS_STATUS_SUCCESS ||
            cublasLtMatmulPreferenceSetAttribute(pref, CUBLASLT_MATMUL_PREF_MIN_ALIGNMENT_B_BYTES, &align_cmB, sizeof(align_cmB)) != CUBLAS_STATUS_SUCCESS ||
            cublasLtMatmulPreferenceSetAttribute(pref, CUBLASLT_MATMUL_PREF_MIN_ALIGNMENT_C_BYTES, &align_cmC, sizeof(align_cmC)) != CUBLAS_STATUS_SUCCESS ||
            cublasLtMatmulPreferenceSetAttribute(pref, CUBLASLT_MATMUL_PREF_MIN_ALIGNMENT_D_BYTES, &align_cmC, sizeof(align_cmC)) != CUBLAS_STATUS_SUCCESS ||
            cublasLtMatmulPreferenceSetAttribute(pref, CUBLASLT_MATMUL_PREF_REDUCTION_SCHEME_MASK, &red_mask, sizeof(red_mask)) != CUBLAS_STATUS_SUCCESS) {
            if (pref) cublasLtMatmulPreferenceDestroy(pref);
            return nullptr;
        }

        constexpr int MAX_ALGOS = 16;
        cublasLtMatmulHeuristicResult_t algos[MAX_ALGOS];
        int returned = 0;
        cublasStatus_t hs = cublasLtMatmulAlgoGetHeuristic(
            handle, cg.opDesc, cg.aDesc, cg.bDesc, cg.cDesc, cg.dDesc, pref, MAX_ALGOS, algos, &returned);
        cublasLtMatmulPreferenceDestroy(pref);
        if (hs != CUBLAS_STATUS_SUCCESS || returned == 0) return nullptr;

        cg.algo = algos[0].algo;
        cg.has_algo = 1;
        auto res = fp8_cache.emplace(key, cg);
        guard.armed = false;
        return &res.first->second;
    }

    cublasStatus_t run_rowmajor_fp8_tn(
        int M, int N, int K,
        int a_is_e5m2,
        const void *dA, const float *d_inv_scale_a,
        const void *dB, const float *d_inv_scale_b,
        void *dC,
        int out_fp32,
        float alpha, float beta,
        int fast_accum,
        cudaStream_t stream
    ) {
        CachedGemm *cg = get_or_tune_fp8_tn(
            M, N, K, a_is_e5m2, out_fp32, (beta != 0.0f) ? 1 : 0, fast_accum,
            dA, d_inv_scale_a, dB, d_inv_scale_b, dC);
        if (!cg) return CUBLAS_STATUS_NOT_SUPPORTED;
        return cublasLtMatmul(
            handle, cg->opDesc, &alpha,
            dB, cg->aDesc,
            dA, cg->bDesc,
            &beta,
            dC, cg->cDesc,
            dC, cg->dDesc,
            cg->has_algo ? &cg->algo : nullptr, workspace, ws_bytes, stream);
    }
};

} /* namespace at_gemm */

#endif /* ALIEN_TRAIN_ENGINE_GEMM_CUH */
