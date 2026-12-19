/* AlienVLM Linear GEMM Dispatcher (cuBLASLt BF16/FP8 + Fused BIAS/GELU/Residual Epilogues).
 * Enforces `operand_base <= rows_capacity && M_pad <= rows_capacity - operand_base` across
 * BOTH cuBLASLt and allocation-free native CUDA fallback, with strict padding disjointness.
 */
#ifndef ALIEN_VLM_SM90_GEMM_CUH
#define ALIEN_VLM_SM90_GEMM_CUH

#include <cuda_bf16.h>
#include <cublasLt.h>
#include <stdint.h>
#include "vlm_internal.cuh"

enum VlmGemmEpilogue {
    VLM_EPI_NONE      = 0,
    VLM_EPI_BIAS      = 1,
    VLM_EPI_GELU_BIAS = 2
};

__global__ void __launch_bounds__(256)
k_vlm_native_gemm_bf16(const __nv_bfloat16 *__restrict__ A,
                       const __nv_bfloat16 *__restrict__ B,
                       const __nv_bfloat16 *__restrict__ bias,
                       void *__restrict__ C,
                       int M, int N, int K, int out_fp32, int epilogue, int add_res) {
    int n = blockIdx.x * 16 + threadIdx.x;
    int m = blockIdx.y * 16 + threadIdx.y;
    if (m >= M || n >= N) return;
    const __nv_bfloat16 *ar = A + (size_t)m * K;
    const __nv_bfloat16 *br = B + (size_t)n * K;
    float acc = bias ? __bfloat162float(bias[n]) : 0.0f;
    for (int k = 0; k < K; ++k) acc += __bfloat162float(ar[k]) * __bfloat162float(br[k]);
    if (epilogue == VLM_EPI_GELU_BIAS) {
        acc = 0.5f * acc * (1.0f + tanhf(0.7978845608f * (acc + 0.044715f * acc * acc * acc)));
    }
    if (out_fp32) {
        float *cp = (float *)C + (size_t)m * N + n;
        *cp = add_res ? (*cp + acc) : acc;
    } else {
        __nv_bfloat16 *cp = (__nv_bfloat16 *)C + (size_t)m * N + n;
        *cp = __float2bfloat16_rn(add_res ? (__bfloat162float(*cp) + acc) : acc);
    }
}

__global__ void k_vlm_zero_tail_rows(__nv_bfloat16 *__restrict__ buf, int M, int M_pad, int K) {
    int r = M + (int)blockIdx.x;
    if (r >= M_pad) return;
    __nv_bfloat16 *row = buf + (size_t)r * K;
    for (int k = threadIdx.x; k < K; k += blockDim.x) row[k] = __float2bfloat16_rn(0.0f);
}

static inline int vlm_pick_qwen_mpad(int M) {
    const int buckets[] = { 64, 128, 256, 512, 1024, 2048, 4096 };
    for (int i = 0; i < 7; ++i) if (M <= buckets[i]) return buckets[i];
    return M;
}

static inline int vlm_pick_small_mpad(int M, int max_b) {
    const int buckets[] = { 1, 2, 4, 8, 16 };
    for (int i = 0; i < 5; ++i) if (M <= buckets[i] && buckets[i] <= max_b) return buckets[i];
    return M;
}

static inline const cublasLtMatmulAlgo_t *vlm_lookup_or_query_lt_algo(
    VlmEngine *eng, cublasLtMatmulDesc_t op,
    cublasLtMatrixLayout_t a_desc, cublasLtMatrixLayout_t b_desc, cublasLtMatrixLayout_t c_desc,
    const void *pA, const void *pB, void *pC,
    int M_pad, int N, int K, int out_fp32, int epilogue, int add_res) {
    for (int i = 0; i < 96; ++i) {
        if (eng->lt_cache[i].valid && eng->lt_cache[i].M == M_pad &&
            eng->lt_cache[i].N == N && eng->lt_cache[i].K == K &&
            eng->lt_cache[i].out_fp32 == out_fp32 && eng->lt_cache[i].epilogue == epilogue &&
            eng->lt_cache[i].add_res == add_res)
            return &eng->lt_cache[i].algo;
    }
    cublasLtMatmulPreference_t pref = nullptr;
    if (cublasLtMatmulPreferenceCreate(&pref) != CUBLAS_STATUS_SUCCESS) return nullptr;
    size_t ws_lim = VLM_CUBLASLT_WS_BYTES;
    cublasLtMatmulPreferenceSetAttribute(pref, CUBLASLT_MATMUL_PREF_MAX_WORKSPACE_BYTES, &ws_lim, sizeof(ws_lim));
    cublasLtMatmulHeuristicResult_t res[8];
    int returned = 0;
    cublasStatus_t st = cublasLtMatmulAlgoGetHeuristic(
        eng->lt_handle, op, a_desc, b_desc, c_desc, c_desc, pref, 8, res, &returned);
    cublasLtMatmulPreferenceDestroy(pref);
    if (st != CUBLAS_STATUS_SUCCESS || returned == 0) return nullptr;
    int best = 0;
    if (returned > 1 && M_pad >= 512 && !add_res) {
        cudaEvent_t e0, e1;
        if (cudaEventCreate(&e0) == cudaSuccess && cudaEventCreate(&e1) == cudaSuccess) {
            float best_ms = 1e30f, alpha = 1.0f, beta = 0.0f;
            cudaStreamCaptureStatus cap_st = cudaStreamCaptureStatusNone;
            if (cudaStreamIsCapturing(eng->stream, &cap_st) == cudaSuccess && cap_st == cudaStreamCaptureStatusNone) {
                for (int c = 0; c < returned; ++c) {
                    if (res[c].state != CUBLAS_STATUS_SUCCESS) continue;
                    if (cublasLtMatmul(eng->lt_handle, op, &alpha, pB, a_desc, pA, b_desc, &beta,
                                       pC, c_desc, pC, c_desc, &res[c].algo,
                                       eng->d_workspace, VLM_CUBLASLT_WS_BYTES, eng->stream) != CUBLAS_STATUS_SUCCESS) continue;
                    cudaEventRecord(e0, eng->stream);
                    for (int r = 0; r < 3; ++r)
                        cublasLtMatmul(eng->lt_handle, op, &alpha, pB, a_desc, pA, b_desc, &beta,
                                       pC, c_desc, pC, c_desc, &res[c].algo,
                                       eng->d_workspace, VLM_CUBLASLT_WS_BYTES, eng->stream);
                    cudaEventRecord(e1, eng->stream);
                    cudaEventSynchronize(e1);
                    float ms = 1e30f; cudaEventElapsedTime(&ms, e0, e1);
                    if (ms < best_ms) { best_ms = ms; best = c; }
                }
            }
            cudaEventDestroy(e0); cudaEventDestroy(e1);
        }
    }
    for (int i = 0; i < 96; ++i) {
        if (!eng->lt_cache[i].valid) {
            eng->lt_cache[i].M = M_pad; eng->lt_cache[i].N = N;
            eng->lt_cache[i].K = K; eng->lt_cache[i].out_fp32 = out_fp32;
            eng->lt_cache[i].epilogue = epilogue; eng->lt_cache[i].add_res = add_res;
            eng->lt_cache[i].algo = res[best].algo; eng->lt_cache[i].valid = 1;
            return &eng->lt_cache[i].algo;
        }
    }
    return nullptr;
}

/* Fused GEMM with optional epilogue (BIAS / GELU_BIAS) and optional in-place residual add (beta = 1.0f)! */
static inline int vlm_gemm_bf16_ex(VlmEngine *eng,
                                   const __nv_bfloat16 *A_base, uint64_t a_row_base, uint64_t a_row_cap,
                                   const __nv_bfloat16 *B_w, const __nv_bfloat16 *bias,
                                   void *C_base, uint64_t c_row_base, uint64_t c_row_cap,
                                   int M, int M_pad, int N, int K,
                                   int out_fp32, int epilogue, int add_res) {
    if (M <= 0 || N <= 0 || K <= 0) return VLM_ERR_INVALID_ARG;
    if (a_row_base > a_row_cap || c_row_base > c_row_cap) return VLM_ERR_BOUNDS;
    cublasLtMatmulDesc_t op = (epilogue == VLM_EPI_GELU_BIAS) ? eng->lt_desc_tn_gelu_bias
                            : (epilogue == VLM_EPI_BIAS)      ? eng->lt_desc_tn_bias
                                                              : eng->lt_desc_tn;
    int use_lt = (M_pad >= M) &&
                 ((uint64_t)M_pad <= a_row_cap - a_row_base) &&
                 ((uint64_t)M_pad <= c_row_cap - c_row_base) &&
                 eng->lt_handle != nullptr && op != nullptr;
    const __nv_bfloat16 *A = A_base + a_row_base * (uint64_t)K;
    void *C = out_fp32 ? (void *)((float *)C_base + c_row_base * (uint64_t)N)
                       : (void *)((__nv_bfloat16 *)C_base + c_row_base * (uint64_t)N);
    if (use_lt) {
        if (M_pad > M) {
            k_vlm_zero_tail_rows<<<M_pad - M, 256, 0, eng->stream>>>(
                const_cast<__nv_bfloat16 *>(A), M, M_pad, K);
        }
        if (epilogue != VLM_EPI_NONE && bias) {
            cublasLtMatmulDescSetAttribute(op, CUBLASLT_MATMUL_DESC_BIAS_POINTER, &bias, sizeof(bias));
        }
        cublasLtMatrixLayout_t a_desc = nullptr, b_desc = nullptr, c_desc = nullptr;
        cudaDataType_t c_type = out_fp32 ? CUDA_R_32F : CUDA_R_16BF;
        int ok = 1;
        ok = ok && (cublasLtMatrixLayoutCreate(&a_desc, CUDA_R_16BF, K, N, K) == CUBLAS_STATUS_SUCCESS);
        ok = ok && (cublasLtMatrixLayoutCreate(&b_desc, CUDA_R_16BF, K, M_pad, K) == CUBLAS_STATUS_SUCCESS);
        ok = ok && (cublasLtMatrixLayoutCreate(&c_desc, c_type, N, M_pad, N) == CUBLAS_STATUS_SUCCESS);
        if (ok) {
            const cublasLtMatmulAlgo_t *algo = vlm_lookup_or_query_lt_algo(
                eng, op, a_desc, b_desc, c_desc, A, B_w, C, M_pad, N, K, out_fp32, epilogue, add_res);
            float alpha = 1.0f, beta = add_res ? 1.0f : 0.0f;
            cublasStatus_t st = cublasLtMatmul(eng->lt_handle, op, &alpha,
                                               B_w, a_desc, A, b_desc, &beta,
                                               C, c_desc, C, c_desc, algo,
                                               eng->d_workspace, VLM_CUBLASLT_WS_BYTES, eng->stream);
            if (st != CUBLAS_STATUS_SUCCESS) ok = 0;
        }
        if (c_desc) cublasLtMatrixLayoutDestroy(c_desc);
        if (b_desc) cublasLtMatrixLayoutDestroy(b_desc);
        if (a_desc) cublasLtMatrixLayoutDestroy(a_desc);
        if (ok) return VLM_OK;
    }
    if ((uint64_t)M > a_row_cap - a_row_base || (uint64_t)M > c_row_cap - c_row_base) return VLM_ERR_BOUNDS;
    dim3 blk(16, 16), grd((N + 15) / 16, (M + 15) / 16);
    k_vlm_native_gemm_bf16<<<grd, blk, 0, eng->stream>>>(A, B_w, bias, C, M, N, K, out_fp32, epilogue, add_res);
    return VLM_OK;
}

static inline int vlm_gemm_bf16_checked(VlmEngine *eng,
                                        const __nv_bfloat16 *A_base, uint64_t a_row_base, uint64_t a_row_cap,
                                        const __nv_bfloat16 *B_w,
                                        void *C_base, uint64_t c_row_base, uint64_t c_row_cap,
                                        int M, int M_pad, int N, int K, int out_fp32) {
    return vlm_gemm_bf16_ex(eng, A_base, a_row_base, a_row_cap, B_w, nullptr,
                            C_base, c_row_base, c_row_cap, M, M_pad, N, K, out_fp32, VLM_EPI_NONE, 0);
}

static inline int vlm_chunked_gemm_bf16(VlmEngine *eng,
                                        const __nv_bfloat16 *A_base, uint64_t a_row_cap,
                                        const __nv_bfloat16 *B_w,
                                        __nv_bfloat16 *C_base, uint64_t c_row_cap,
                                        int live_rows, int N, int K, int chunk_max,
                                        int pad_buckets_qwen, int c_is_scratch) {
    for (int start = 0; start < live_rows; start += chunk_max) {
        int m = (live_rows - start < chunk_max) ? (live_rows - start) : chunk_max;
        int is_final = (start + m == live_rows);
        int m_pad = m;
        if (pad_buckets_qwen && is_final) m_pad = vlm_pick_qwen_mpad(m);
        uint64_t c_base_row = c_is_scratch ? 0ULL : (uint64_t)start;
        int rc = vlm_gemm_bf16_ex(eng, A_base, (uint64_t)start, a_row_cap, B_w, nullptr,
                                  C_base, c_base_row, c_row_cap, m, m_pad, N, K, 0, VLM_EPI_NONE, 0);
        if (rc != VLM_OK) return rc;
    }
    return VLM_OK;
}

#endif /* ALIEN_VLM_SM90_GEMM_CUH */
