#ifndef AE_ENGINE_GEMM_CUH
#define AE_ENGINE_GEMM_CUH

#include <cublasLt.h>
#include <cuda_bf16.h>
#include <cuda_runtime.h>
#include <float.h>
#include <math.h>
#include <stdint.h>
#include <stdio.h>
#include <string.h>

#include <unordered_map>
#include <vector>

#include "ae_kernels.cuh"
#include "alien_embed_cuda.h"

/* -------------------------------------------------------------------------
 * Empirically Autotuned cuBLASLt GEMM Engine (BF16 & W8A8 INT8 Tensor Cores)
 *
 * Computes row-major C[M, N] = A[M, K] @ B[N, K]^T (+ bias[N]) via col-major:
 *   C^T[N, M] = B[N, K] @ A^T[K, M].
 *
 * During warmup (outside CUDA Graph capture), benchmarks up to 16 cuBLASLt
 * heuristic algorithms on the actual GPU and pins the single fastest valid
 * algorithm per (M, N, K, dtype, has_bias) shape so both CUDA Graph replay
 * and eager execution run at peak A100 Tensor Core efficiency with zero
 * per-call search!
 * ------------------------------------------------------------------------- */

struct AeGemmKey {
    uint32_t M;
    uint32_t N;
    uint32_t K;
    uint8_t dtype;    /* 0 = BF16->BF16, 1 = I8->I32 */
    uint8_t has_bias; /* 0 or 1 (BF16 bias epilogue) */

    bool operator==(const AeGemmKey &o) const {
        return M == o.M && N == o.N && K == o.K && dtype == o.dtype && has_bias == o.has_bias;
    }
};

struct AeGemmKeyHash {
    size_t operator()(const AeGemmKey &k) const {
        uint64_t h = ((uint64_t)k.M << 32) ^ ((uint64_t)k.N << 16) ^ (uint64_t)k.K;
        h ^= ((uint64_t)k.dtype << 56) ^ ((uint64_t)k.has_bias << 60);
        h ^= h >> 33;
        h *= 0xff51afd7ed558ccdULL;
        h ^= h >> 33;
        return (size_t)h;
    }
};

struct AeGemmPlan {
    cublasLtMatmulDesc_t op_desc = nullptr;
    cublasLtMatrixLayout_t a_desc = nullptr; /* B_cm[K, N] */
    cublasLtMatrixLayout_t b_desc = nullptr; /* A_cm[K, M] */
    cublasLtMatrixLayout_t c_desc = nullptr; /* C_cm[N, M] */
    cublasLtMatmulAlgo_t algo;
    bool has_algo = false;
};

struct AeBlasEngine {
    cublasLtHandle_t lt = nullptr;
    void *workspace = nullptr;
    size_t workspace_bytes = 32u << 20;
    std::unordered_map<AeGemmKey, AeGemmPlan, AeGemmKeyHash> cache;

    int32_t init() {
        if (cublasLtCreate(&lt) != CUBLAS_STATUS_SUCCESS) return AE_ERR_CUDA;
        if (cudaMalloc(&workspace, workspace_bytes) != cudaSuccess) {
            cublasLtDestroy(lt); lt = nullptr;
            return AE_ERR_OOM;
        }
        return AE_OK;
    }

    void destroy() {
        for (auto &kv : cache) {
            if (kv.second.op_desc) cublasLtMatmulDescDestroy(kv.second.op_desc);
            if (kv.second.a_desc) cublasLtMatrixLayoutDestroy(kv.second.a_desc);
            if (kv.second.b_desc) cublasLtMatrixLayoutDestroy(kv.second.b_desc);
            if (kv.second.c_desc) cublasLtMatrixLayoutDestroy(kv.second.c_desc);
        }
        cache.clear();
        if (workspace) { cudaFree(workspace); workspace = nullptr; }
        if (lt) { cublasLtDestroy(lt); lt = nullptr; }
    }

    AeGemmPlan *get_or_create_plan(
        uint32_t M, uint32_t N, uint32_t K, uint8_t dtype, uint8_t has_bias,
        const void *sample_B, const void *sample_A, const void *sample_bias, void *sample_C,
        cudaStream_t stream)
    {
        AeGemmKey key{M, N, K, dtype, has_bias};
        auto it = cache.find(key);
        if (it != cache.end()) return &it->second;

        AeGemmPlan p{};
        cublasOperation_t opA = CUBLAS_OP_T;
        cublasOperation_t opB = CUBLAS_OP_N;

        if (dtype == 0) {
            cublasLtMatmulDescCreate(&p.op_desc, CUBLAS_COMPUTE_32F, CUDA_R_32F);
            cublasLtMatmulDescSetAttribute(p.op_desc, CUBLASLT_MATMUL_DESC_TRANSA, &opA, sizeof(opA));
            cublasLtMatmulDescSetAttribute(p.op_desc, CUBLASLT_MATMUL_DESC_TRANSB, &opB, sizeof(opB));
            if (has_bias) {
                cublasLtEpilogue_t epi = CUBLASLT_EPILOGUE_BIAS;
                cublasLtMatmulDescSetAttribute(p.op_desc, CUBLASLT_MATMUL_DESC_EPILOGUE, &epi, sizeof(epi));
                cudaDataType_t bias_dt = CUDA_R_16BF;
                cublasLtMatmulDescSetAttribute(p.op_desc, CUBLASLT_MATMUL_DESC_BIAS_DATA_TYPE, &bias_dt, sizeof(bias_dt));
            }
            cublasLtMatrixLayoutCreate(&p.a_desc, CUDA_R_16BF, K, N, K);
            cublasLtMatrixLayoutCreate(&p.b_desc, CUDA_R_16BF, K, M, K);
            cublasLtMatrixLayoutCreate(&p.c_desc, CUDA_R_16BF, N, M, N);
        } else {
            cublasLtMatmulDescCreate(&p.op_desc, CUBLAS_COMPUTE_32I, CUDA_R_32I);
            cublasLtMatmulDescSetAttribute(p.op_desc, CUBLASLT_MATMUL_DESC_TRANSA, &opA, sizeof(opA));
            cublasLtMatmulDescSetAttribute(p.op_desc, CUBLASLT_MATMUL_DESC_TRANSB, &opB, sizeof(opB));
            cublasLtMatrixLayoutCreate(&p.a_desc, CUDA_R_8I, K, N, K);
            cublasLtMatrixLayoutCreate(&p.b_desc, CUDA_R_8I, K, M, K);
            cublasLtMatrixLayoutCreate(&p.c_desc, CUDA_R_32I, N, M, N);
        }

        cublasLtMatmulPreference_t pref = nullptr;
        cublasLtMatmulPreferenceCreate(&pref);
        cublasLtMatmulPreferenceSetAttribute(
            pref, CUBLASLT_MATMUL_PREF_MAX_WORKSPACE_BYTES,
            &workspace_bytes, sizeof(workspace_bytes));

        cublasLtMatmulHeuristicResult_t heur[16];
        int returned = 0;
        cublasStatus_t st = cublasLtMatmulAlgoGetHeuristic(
            lt, p.op_desc, p.a_desc, p.b_desc, p.c_desc, p.c_desc,
            pref, 16, heur, &returned);
        cublasLtMatmulPreferenceDestroy(pref);

        if (st == CUBLAS_STATUS_SUCCESS && returned > 0) {
            p.algo = heur[0].algo;
            p.has_algo = true;

            /* Empirical autotune outside CUDA Graph capture when sample buffers are live! */
            cudaStreamCaptureStatus cap_st = cudaStreamCaptureStatusNone;
            cudaStreamIsCapturing(stream, &cap_st);
            if (cap_st == cudaStreamCaptureStatusNone && returned > 1 && sample_A && sample_B && sample_C) {
                if (dtype == 0 && has_bias && sample_bias) {
                    cublasLtMatmulDescSetAttribute(
                        p.op_desc, CUBLASLT_MATMUL_DESC_BIAS_POINTER, &sample_bias, sizeof(sample_bias));
                }
                float alpha_f = 1.0f, beta_f = 0.0f;
                int32_t alpha_i = 1, beta_i = 0;
                const void *al = (dtype == 0) ? (const void *)&alpha_f : (const void *)&alpha_i;
                const void *be = (dtype == 0) ? (const void *)&beta_f  : (const void *)&beta_i;

                cudaEvent_t ev0, ev1;
                cudaEventCreate(&ev0);
                cudaEventCreate(&ev1);
                float best_ms = FLT_MAX;
                int n_try = (returned < 12) ? returned : 12;
                for (int i = 0; i < n_try; ++i) {
                    if (heur[i].state != CUBLAS_STATUS_SUCCESS) continue;
                    /* 1 warmup + 2 timed launches */
                    cublasStatus_t r0 = cublasLtMatmul(
                        lt, p.op_desc, al, sample_B, p.a_desc, sample_A, p.b_desc,
                        be, sample_C, p.c_desc, sample_C, p.c_desc,
                        &heur[i].algo, workspace, workspace_bytes, stream);
                    if (r0 != CUBLAS_STATUS_SUCCESS) continue;
                    cudaEventRecord(ev0, stream);
                    for (int rep = 0; rep < 2; ++rep) {
                        cublasLtMatmul(
                            lt, p.op_desc, al, sample_B, p.a_desc, sample_A, p.b_desc,
                            be, sample_C, p.c_desc, sample_C, p.c_desc,
                            &heur[i].algo, workspace, workspace_bytes, stream);
                    }
                    cudaEventRecord(ev1, stream);
                    if (cudaEventSynchronize(ev1) == cudaSuccess) {
                        float ms = FLT_MAX;
                        cudaEventElapsedTime(&ms, ev0, ev1);
                        if (ms < best_ms) {
                            best_ms = ms;
                            p.algo = heur[i].algo;
                        }
                    }
                }
                cudaEventDestroy(ev0);
                cudaEventDestroy(ev1);
            }
        }

        auto res = cache.emplace(key, p);
        return &res.first->second;
    }

    cudaError_t gemm_bf16(
        const uint16_t *A, const uint16_t *B, const uint16_t *bias, uint16_t *C,
        uint32_t M, uint32_t N, uint32_t K, cudaStream_t stream)
    {
        uint8_t hb = (bias != nullptr) ? 1u : 0u;
        AeGemmPlan *p = get_or_create_plan(M, N, K, 0, hb, B, A, bias, C, stream);
        if (!p || !p->has_algo) return cudaErrorInvalidValue;
        if (hb) {
            cublasLtMatmulDescSetAttribute(
                p->op_desc, CUBLASLT_MATMUL_DESC_BIAS_POINTER, &bias, sizeof(bias));
        }
        float alpha = 1.0f, beta = 0.0f;
        cublasStatus_t st = cublasLtMatmul(
            lt, p->op_desc, &alpha,
            B, p->a_desc,
            A, p->b_desc,
            &beta,
            C, p->c_desc,
            C, p->c_desc,
            &p->algo, workspace, workspace_bytes, stream);
        return (st == CUBLAS_STATUS_SUCCESS) ? cudaSuccess : cudaErrorUnknown;
    }

    cudaError_t gemm_i8_i32(
        const int8_t *A, const int8_t *B, int32_t *C,
        uint32_t M, uint32_t N, uint32_t K, cudaStream_t stream)
    {
        AeGemmPlan *p = get_or_create_plan(M, N, K, 1, 0, B, A, nullptr, C, stream);
        if (!p || !p->has_algo) return cudaErrorInvalidValue;
        int32_t alpha = 1, beta = 0;
        cublasStatus_t st = cublasLtMatmul(
            lt, p->op_desc, &alpha,
            B, p->a_desc,
            A, p->b_desc,
            &beta,
            C, p->c_desc,
            C, p->c_desc,
            &p->algo, workspace, workspace_bytes, stream);
        return (st == CUBLAS_STATUS_SUCCESS) ? cudaSuccess : cudaErrorUnknown;
    }
};

/* Per-output-channel symmetric INT8 weight quantization on host (BF16 -> INT8 + w_scale) */
static inline int32_t ae_quantize_bf16_weight_to_i8_gpu(
    const uint16_t *d_w_bf16, uint32_t N, uint32_t K,
    int8_t **out_d_wq, float **out_d_ws)
{
    std::vector<uint16_t> h_bf16((size_t)N * K);
    if (cudaMemcpy(h_bf16.data(), d_w_bf16, (size_t)N * K * 2u, cudaMemcpyDeviceToHost) != cudaSuccess)
        return AE_ERR_CUDA;

    std::vector<int8_t> h_q((size_t)N * K);
    std::vector<float> h_s(N);
    for (uint32_t n = 0u; n < N; ++n) {
        float amax = 0.0f;
        const uint16_t *row = h_bf16.data() + (size_t)n * K;
        for (uint32_t k = 0u; k < K; ++k) {
            uint32_t u = ((uint32_t)row[k]) << 16;
            float f;
            memcpy(&f, &u, 4);
            float af = fabsf(f);
            if (af > amax) amax = af;
        }
        float sc = (amax > 0.0f) ? (amax / 127.0f) : 1.0f;
        float inv_sc = (amax > 0.0f) ? (127.0f / amax) : 0.0f;
        h_s[n] = sc;
        int8_t *qrow = h_q.data() + (size_t)n * K;
        for (uint32_t k = 0u; k < K; ++k) {
            uint32_t u = ((uint32_t)row[k]) << 16;
            float f;
            memcpy(&f, &u, 4);
            int32_t q = (int32_t)lrintf(f * inv_sc);
            if (q > 127) q = 127;
            if (q < -127) q = -127;
            qrow[k] = (int8_t)q;
        }
    }
    int8_t *d_q = nullptr;
    float *d_s = nullptr;
    if (cudaMalloc(&d_q, (size_t)N * K) != cudaSuccess) return AE_ERR_OOM;
    if (cudaMalloc(&d_s, (size_t)N * sizeof(float)) != cudaSuccess) { cudaFree(d_q); return AE_ERR_OOM; }
    if (cudaMemcpy(d_q, h_q.data(), (size_t)N * K, cudaMemcpyHostToDevice) != cudaSuccess ||
        cudaMemcpy(d_s, h_s.data(), (size_t)N * sizeof(float), cudaMemcpyHostToDevice) != cudaSuccess) {
        cudaFree(d_q); cudaFree(d_s);
        return AE_ERR_CUDA;
    }
    *out_d_wq = d_q;
    *out_d_ws = d_s;
    return AE_OK;
}

#endif /* AE_ENGINE_GEMM_CUH */
