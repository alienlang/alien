#ifndef AD_CUBLASLT_CUH
#define AD_CUBLASLT_CUH

#include "ad_kernels.cuh"

#include <algorithm>
#include <cstdint>
#include <cublasLt.h>
#include <cuda_bf16.h>
#include <cuda_runtime.h>
#include <cstring>
#include <unordered_map>

namespace ad {

enum class GemmEpilogue : int32_t {
    NONE      = 0,
    BIAS      = 1,
    GELU_BIAS = 2
};

struct LtPlanKey {
    int64_t M, N, K;
    int64_t lda, ldb, ldc, ldd;
    int32_t opA, opB;
    int32_t a_dtype, b_dtype, d_dtype;
    int32_t epilogue;
    int32_t beta_is_one;
    uint32_t align_a, align_b, align_c, align_d;
    uint32_t _pad = 0;

    bool operator==(const LtPlanKey& o) const {
        return M == o.M && N == o.N && K == o.K &&
               lda == o.lda && ldb == o.ldb && ldc == o.ldc && ldd == o.ldd &&
               opA == o.opA && opB == o.opB &&
               a_dtype == o.a_dtype && b_dtype == o.b_dtype && d_dtype == o.d_dtype &&
               epilogue == o.epilogue && beta_is_one == o.beta_is_one &&
               align_a == o.align_a && align_b == o.align_b &&
               align_c == o.align_c && align_d == o.align_d;
    }
};
static_assert(sizeof(LtPlanKey) == 104, "LtPlanKey must have zero implicit padding");

struct LtPlanKeyHash {
    size_t operator()(const LtPlanKey& k) const {
        auto mix = [](uint64_t h, uint64_t v) -> uint64_t {
            h ^= v;
            h *= 1099511628211ULL;
            return h;
        };
        uint64_t h = 14695981039346656037ULL;
        h = mix(h, static_cast<uint64_t>(k.M));
        h = mix(h, static_cast<uint64_t>(k.N));
        h = mix(h, static_cast<uint64_t>(k.K));
        h = mix(h, static_cast<uint64_t>(k.lda));
        h = mix(h, static_cast<uint64_t>(k.ldb));
        h = mix(h, static_cast<uint64_t>(k.ldc));
        h = mix(h, static_cast<uint64_t>(k.ldd));
        h = mix(h, (static_cast<uint64_t>(static_cast<uint32_t>(k.opA)) << 32) | static_cast<uint32_t>(k.opB));
        h = mix(h, (static_cast<uint64_t>(static_cast<uint32_t>(k.a_dtype)) << 32) | static_cast<uint32_t>(k.b_dtype));
        h = mix(h, (static_cast<uint64_t>(static_cast<uint32_t>(k.d_dtype)) << 32) | static_cast<uint32_t>(k.epilogue));
        h = mix(h, (static_cast<uint64_t>(static_cast<uint32_t>(k.beta_is_one)) << 32) | k.align_a);
        h = mix(h, (static_cast<uint64_t>(k.align_b) << 32) | k.align_c);
        h = mix(h, static_cast<uint64_t>(k.align_d));
        return static_cast<size_t>(h);
    }
};

struct LtPlanEntry {
    cublasLtMatmulAlgo_t algo {};
    size_t ws_bytes = 0;
    bool valid = false;
    bool use_f32_fallback = false;
};

static inline uint32_t ptr_alignment(const void* p) {
    uintptr_t u = reinterpret_cast<uintptr_t>(p);
    if (u == 0) return 256u;
    uintptr_t a = u & (~u + 1u);
    return static_cast<uint32_t>(a > 256u ? 256u : a);
}

struct LtPlanCache {
    cublasLtHandle_t lt = nullptr;
    void* ws_ptr = nullptr;
    size_t ws_cap = 32ULL * 1024ULL * 1024ULL;
    float* f32_strip_ptr = nullptr;
    size_t f32_strip_cap = 16ULL * 1024ULL * 1024ULL;
    int32_t deterministic_plan = 1;
    int32_t force_fallback_for_test = 0;
    int64_t autotune_shapes = 0;
    std::unordered_map<LtPlanKey, LtPlanEntry, LtPlanKeyHash> cache;

    void clear() { cache.clear(); autotune_shapes = 0; }

    static bool check_algo_alignment(const cublasLtMatmulAlgo_t* algo,
                                     uint32_t align_a, uint32_t align_b,
                                     uint32_t align_c, uint32_t align_d) {
        uint32_t min_a = 0, min_b = 0, min_c = 0, min_d = 0;
        size_t sz = 0;
        if (cublasLtMatmulAlgoCapGetAttribute(algo, CUBLASLT_ALGO_CAP_MIN_ALIGNMENT_A_BYTES, &min_a, sizeof(min_a), &sz) != CUBLAS_STATUS_SUCCESS) return false;
        if (cublasLtMatmulAlgoCapGetAttribute(algo, CUBLASLT_ALGO_CAP_MIN_ALIGNMENT_B_BYTES, &min_b, sizeof(min_b), &sz) != CUBLAS_STATUS_SUCCESS) return false;
        if (cublasLtMatmulAlgoCapGetAttribute(algo, CUBLASLT_ALGO_CAP_MIN_ALIGNMENT_C_BYTES, &min_c, sizeof(min_c), &sz) != CUBLAS_STATUS_SUCCESS) return false;
        if (cublasLtMatmulAlgoCapGetAttribute(algo, CUBLASLT_ALGO_CAP_MIN_ALIGNMENT_D_BYTES, &min_d, sizeof(min_d), &sz) != CUBLAS_STATUS_SUCCESS) return false;
        return align_a >= min_a && align_b >= min_b && align_c >= min_c && align_d >= min_d;
    }

    bool pick_valid_heuristic(
        cublasLtMatmulDesc_t desc,
        cublasLtMatrixLayout_t aD,
        cublasLtMatrixLayout_t bD,
        cublasLtMatrixLayout_t cD,
        cublasLtMatrixLayout_t dD,
        const void* ptrA,
        const void* ptrB,
        const void* ptrC,
        const void* ptrD,
        cublasLtMatmulAlgo_t* out_algo,
        size_t* out_ws) const {
        cublasLtMatmulPreference_t pref = nullptr;
        cublasLtMatmulPreferenceCreate(&pref);
        cublasLtMatmulPreferenceSetAttribute(pref, CUBLASLT_MATMUL_PREF_MAX_WORKSPACE_BYTES, &ws_cap, sizeof(ws_cap));
        cublasLtMatmulHeuristicResult_t res[8];
        int ret = 0;
        cublasStatus_t st = cublasLtMatmulAlgoGetHeuristic(lt, desc, aD, bD, cD, dD, pref, 8, res, &ret);
        cublasLtMatmulPreferenceDestroy(pref);
        if (st != CUBLAS_STATUS_SUCCESS || ret <= 0) {
            *out_ws = 0;
            return false;
        }
        uint32_t aa = ptr_alignment(ptrA);
        uint32_t ab = ptr_alignment(ptrB);
        uint32_t ac = ptr_alignment(ptrC);
        uint32_t ad = ptr_alignment(ptrD);
        for (int i = 0; i < ret; ++i) {
            if (res[i].state != CUBLAS_STATUS_SUCCESS) continue;
            if (res[i].workspaceSize > ws_cap) continue;
            cublasLtMatmulHeuristicResult_t chk {};
            if (cublasLtMatmulAlgoCheck(lt, desc, aD, bD, cD, dD, &res[i].algo, &chk) != CUBLAS_STATUS_SUCCESS) continue;
            if (chk.state != CUBLAS_STATUS_SUCCESS || chk.workspaceSize > ws_cap) continue;
            if (!check_algo_alignment(&res[i].algo, aa, ab, ac, ad)) continue;
            *out_algo = res[i].algo;
            *out_ws   = chk.workspaceSize;
            return true;
        }
        *out_ws = 0;
        return false;
    }

    bool allow_autotune_clobber = false;

    /* Row-major linear projection: Y[M, N] = X[M, K] @ W[N, K]^T + bias[N] (+ beta * Y)
     * Mapped via transposed column-major view:
     *   Y^T[N, M] = W[N, K] @ X^T[K, M] + bias[N]
     *   A = W (col-major [K, N], opA = OP_T -> [N, K], lda = K)
     *   B = X (col-major [K, M], opB = OP_N -> [K, M], ldb = K)
     *   C/D = Y (col-major [N, M], ldc/ldd = ldd_row_major)
     */
    cudaError_t gemm_rowmajor_bf16(
        const __nv_bfloat16* X,
        const __nv_bfloat16* W,
        const __nv_bfloat16* bias,
        __nv_bfloat16* Y,
        int64_t M,
        int64_t N,
        int64_t K,
        int64_t ldx,
        int64_t ldy,
        GemmEpilogue epilogue,
        float beta,
        cudaStream_t stream,
        bool is_capturing = false) {
        if (M <= 0 || N <= 0 || K <= 0) return cudaSuccess;

        cublasOperation_t opA = CUBLAS_OP_T;
        cublasOperation_t opB = CUBLAS_OP_N;
        int32_t beta_one = (beta == 1.0f) ? 1 : 0;
        GemmEpilogue eff_epi = (bias != nullptr) ? epilogue : GemmEpilogue::NONE;

        LtPlanKey key {};
        key.M = M; key.N = N; key.K = K;
        key.lda = K; key.ldb = ldx; key.ldc = ldy; key.ldd = ldy;
        key.opA = static_cast<int32_t>(opA);
        key.opB = static_cast<int32_t>(opB);
        key.a_dtype = static_cast<int32_t>(CUDA_R_16BF);
        key.b_dtype = static_cast<int32_t>(CUDA_R_16BF);
        key.d_dtype = static_cast<int32_t>(CUDA_R_16BF);
        key.epilogue = static_cast<int32_t>(eff_epi);
        key.beta_is_one = beta_one;
        key.align_a = ptr_alignment(W);
        key.align_b = ptr_alignment(X);
        key.align_c = ptr_alignment(Y);
        key.align_d = ptr_alignment(Y);

        cublasLtMatmulDesc_t opDesc = nullptr;
        cublasLtMatrixLayout_t aDesc = nullptr, bDesc = nullptr, cDesc = nullptr, dDesc = nullptr;
        cublasStatus_t st = cublasLtMatmulDescCreate(&opDesc, CUBLAS_COMPUTE_32F, CUDA_R_32F);
        if (st != CUBLAS_STATUS_SUCCESS) return cudaErrorUnknown;
        cublasLtMatmulDescSetAttribute(opDesc, CUBLASLT_MATMUL_DESC_TRANSA, &opA, sizeof(opA));
        cublasLtMatmulDescSetAttribute(opDesc, CUBLASLT_MATMUL_DESC_TRANSB, &opB, sizeof(opB));

        cublasLtEpilogue_t lt_epi = CUBLASLT_EPILOGUE_DEFAULT;
        if (eff_epi == GemmEpilogue::BIAS) {
            lt_epi = CUBLASLT_EPILOGUE_BIAS;
        } else if (eff_epi == GemmEpilogue::GELU_BIAS) {
            lt_epi = CUBLASLT_EPILOGUE_GELU_BIAS;
        }
        cublasLtMatmulDescSetAttribute(opDesc, CUBLASLT_MATMUL_DESC_EPILOGUE, &lt_epi, sizeof(lt_epi));
        if (bias && eff_epi != GemmEpilogue::NONE) {
            cublasLtMatmulDescSetAttribute(opDesc, CUBLASLT_MATMUL_DESC_BIAS_POINTER, &bias, sizeof(bias));
            cudaDataType_t bias_dt = CUDA_R_16BF;
            cublasLtMatmulDescSetAttribute(opDesc, CUBLASLT_MATMUL_DESC_BIAS_DATA_TYPE, &bias_dt, sizeof(bias_dt));
        }

        cublasLtMatrixLayoutCreate(&aDesc, CUDA_R_16BF, static_cast<uint64_t>(K), static_cast<uint64_t>(N), K);
        cublasLtMatrixLayoutCreate(&bDesc, CUDA_R_16BF, static_cast<uint64_t>(K), static_cast<uint64_t>(M), ldx);
        cublasLtMatrixLayoutCreate(&cDesc, CUDA_R_16BF, static_cast<uint64_t>(N), static_cast<uint64_t>(M), ldy);
        cublasLtMatrixLayoutCreate(&dDesc, CUDA_R_16BF, static_cast<uint64_t>(N), static_cast<uint64_t>(M), ldy);

        auto cleanup = [&]() {
            if (opDesc) cublasLtMatmulDescDestroy(opDesc);
            if (aDesc) cublasLtMatrixLayoutDestroy(aDesc);
            if (bDesc) cublasLtMatrixLayoutDestroy(bDesc);
            if (cDesc) cublasLtMatrixLayoutDestroy(cDesc);
            if (dDesc) cublasLtMatrixLayoutDestroy(dDesc);
        };

        auto it = cache.find(key);
        if (it == cache.end()) {
            LtPlanEntry entry {};
            if (!force_fallback_for_test) {
                cublasLtMatmulPreference_t pref = nullptr;
                cublasLtMatmulPreferenceCreate(&pref);
                cublasLtMatmulPreferenceSetAttribute(pref, CUBLASLT_MATMUL_PREF_MAX_WORKSPACE_BYTES, &ws_cap, sizeof(ws_cap));

                const int kMaxAlgo = (deterministic_plan == 1 || is_capturing) ? 8 : 32;
                cublasLtMatmulHeuristicResult_t results[32];
                int returned = 0;
                st = cublasLtMatmulAlgoGetHeuristic(lt, opDesc, aDesc, bDesc, cDesc, dDesc, pref, kMaxAlgo, results, &returned);
                cublasLtMatmulPreferenceDestroy(pref);

                if (st == CUBLAS_STATUS_SUCCESS && returned > 0) {
                    int valid_indices[32];
                    int num_valid = 0;
                    for (int i = 0; i < returned && num_valid < 32; ++i) {
                        if (results[i].state != CUBLAS_STATUS_SUCCESS) continue;
                        if (results[i].workspaceSize > ws_cap) continue;
                        cublasLtMatmulHeuristicResult_t chk {};
                        if (cublasLtMatmulAlgoCheck(lt, opDesc, aDesc, bDesc, cDesc, dDesc, &results[i].algo, &chk) != CUBLAS_STATUS_SUCCESS) continue;
                        if (chk.state != CUBLAS_STATUS_SUCCESS || chk.workspaceSize > ws_cap) continue;
                        if (!check_algo_alignment(&results[i].algo, key.align_a, key.align_b, key.align_c, key.align_d)) continue;
                        valid_indices[num_valid++] = i;
                        if (deterministic_plan == 1 || is_capturing) break;
                    }
                    if (num_valid > 0) {
                        int best_idx = valid_indices[0];
                        /* Never clobber live Y residuals (beta==1) outside explicit warmup! */
                        bool can_autotune = (deterministic_plan == 0 && !is_capturing && num_valid > 1 &&
                                             (!beta_one || allow_autotune_clobber));
                        if (can_autotune) {
                            /* Initialized-operand autotuning (R8-S2): verify every status/event; skip failed candidates */
                            float alpha = 1.0f;
                            float best_ms = 1e30f;
                            int chosen_idx = -1;
                            cudaEvent_t ev0 = nullptr, ev1 = nullptr;
                            if (cudaEventCreate(&ev0) == cudaSuccess && cudaEventCreate(&ev1) == cudaSuccess) {
                                for (int c = 0; c < num_valid; ++c) {
                                    int idx = valid_indices[c];
                                    bool cand_ok = true;
                                    if (beta_one) {
                                        if (cudaMemsetAsync(Y, 0, static_cast<size_t>(M) * ldy * sizeof(__nv_bfloat16), stream) != cudaSuccess) cand_ok = false;
                                    }
                                    if (cand_ok && cublasLtMatmul(lt, opDesc, &alpha, W, aDesc, X, bDesc, &beta, Y, cDesc, Y, dDesc,
                                                                  &results[idx].algo, ws_ptr, results[idx].workspaceSize, stream) != CUBLAS_STATUS_SUCCESS) {
                                        cand_ok = false;
                                    }
                                    if (cand_ok && cublasLtMatmul(lt, opDesc, &alpha, W, aDesc, X, bDesc, &beta, Y, cDesc, Y, dDesc,
                                                                  &results[idx].algo, ws_ptr, results[idx].workspaceSize, stream) != CUBLAS_STATUS_SUCCESS) {
                                        cand_ok = false;
                                    }
                                    if (cand_ok && cudaStreamSynchronize(stream) != cudaSuccess) cand_ok = false;
                                    float cand_min = 1e30f;
                                    for (int rep = 0; cand_ok && rep < 5; ++rep) {
                                        if (beta_one) {
                                            if (cudaMemsetAsync(Y, 0, static_cast<size_t>(M) * ldy * sizeof(__nv_bfloat16), stream) != cudaSuccess) { cand_ok = false; break; }
                                        }
                                        if (cudaEventRecord(ev0, stream) != cudaSuccess) { cand_ok = false; break; }
                                        if (cublasLtMatmul(lt, opDesc, &alpha, W, aDesc, X, bDesc, &beta, Y, cDesc, Y, dDesc,
                                                           &results[idx].algo, ws_ptr, results[idx].workspaceSize, stream) != CUBLAS_STATUS_SUCCESS) {
                                            cand_ok = false; break;
                                        }
                                        if (cudaEventRecord(ev1, stream) != cudaSuccess) { cand_ok = false; break; }
                                        if (cudaEventSynchronize(ev1) != cudaSuccess) { cand_ok = false; break; }
                                        float ms = 1e30f;
                                        if (cudaEventElapsedTime(&ms, ev0, ev1) != cudaSuccess || !(ms > 0.0f && ms < 1e20f)) { cand_ok = false; break; }
                                        if (ms < cand_min) cand_min = ms;
                                    }
                                    if (cand_ok && cand_min < best_ms) { best_ms = cand_min; chosen_idx = idx; }
                                }
                                if (beta_one) {
                                    (void)cudaMemsetAsync(Y, 0, static_cast<size_t>(M) * ldy * sizeof(__nv_bfloat16), stream);
                                }
                            }
                            if (ev0) cudaEventDestroy(ev0);
                            if (ev1) cudaEventDestroy(ev1);
                            if (chosen_idx >= 0) { best_idx = chosen_idx; ++autotune_shapes; }
                        }
                        entry.algo = results[best_idx].algo;
                        entry.ws_bytes = results[best_idx].workspaceSize;
                        entry.valid = true;
                        entry.use_f32_fallback = false;
                    }
                }
            }
            if (!entry.valid) {
                entry.use_f32_fallback = true;
                entry.valid = true;
            }
            it = cache.emplace(key, entry).first;
        }

        if (!it->second.use_f32_fallback) {
            float alpha = 1.0f;
            st = cublasLtMatmul(lt, opDesc, &alpha, W, aDesc, X, bDesc, &beta, Y, cDesc, Y, dDesc,
                                &it->second.algo, ws_ptr, it->second.ws_bytes, stream);
            cleanup();
            return (st == CUBLAS_STATUS_SUCCESS) ? cudaSuccess : cudaErrorUnknown;
        }

        cleanup();

        /* Lossless FP32 fallback using strictly disjoint AD_REG_GEMM_F32_STRIP (16 MiB) */
        int64_t max_strip_rows = static_cast<int64_t>(f32_strip_cap / (static_cast<size_t>(N) * sizeof(float)));
        if (max_strip_rows < 1) return cudaErrorMemoryAllocation;

        int32_t epi_mode = 0;
        if (eff_epi == GemmEpilogue::GELU_BIAS) epi_mode = 1;
        else if (beta_one) epi_mode = 2;

        cublasLtMatmulDesc_t fDesc = nullptr;
        cublasLtMatmulDescCreate(&fDesc, CUBLAS_COMPUTE_32F, CUDA_R_32F);
        cublasLtMatmulDescSetAttribute(fDesc, CUBLASLT_MATMUL_DESC_TRANSA, &opA, sizeof(opA));
        cublasLtMatmulDescSetAttribute(fDesc, CUBLASLT_MATMUL_DESC_TRANSB, &opB, sizeof(opB));

        cudaError_t cerr = cudaSuccess;
        for (int64_t m0 = 0; m0 < M; m0 += max_strip_rows) {
            int64_t mr = std::min<int64_t>(max_strip_rows, M - m0);
            cublasLtMatrixLayout_t fa = nullptr, fb = nullptr, fd = nullptr;
            cublasLtMatrixLayoutCreate(&fa, CUDA_R_16BF, static_cast<uint64_t>(K), static_cast<uint64_t>(N), K);
            cublasLtMatrixLayoutCreate(&fb, CUDA_R_16BF, static_cast<uint64_t>(K), static_cast<uint64_t>(mr), ldx);
            cublasLtMatrixLayoutCreate(&fd, CUDA_R_32F,  static_cast<uint64_t>(N), static_cast<uint64_t>(mr), N);

            cublasLtMatmulAlgo_t falgo {};
            size_t fws = 0;
            bool fhas = pick_valid_heuristic(fDesc, fa, fb, fd, fd, W, X + m0 * ldx, f32_strip_ptr, f32_strip_ptr, &falgo, &fws);

            float alpha = 1.0f, zero = 0.0f;
            st = cublasLtMatmul(lt, fDesc, &alpha, W, fa, X + m0 * ldx, fb, &zero,
                                f32_strip_ptr, fd, f32_strip_ptr, fd,
                                fhas ? &falgo : nullptr,
                                fhas ? ws_ptr : nullptr, fhas ? fws : 0, stream);
            cublasLtMatrixLayoutDestroy(fa);
            cublasLtMatrixLayoutDestroy(fb);
            cublasLtMatrixLayoutDestroy(fd);
            if (st != CUBLAS_STATUS_SUCCESS) { cerr = cudaErrorUnknown; break; }

            int64_t elems = mr * N;
            int blocks = static_cast<int>(std::min<int64_t>((elems + 255) / 256, 65535));
            ad_gemm_f32_epilogue_bf16_kernel<<<blocks, 256, 0, stream>>>(
                f32_strip_ptr, bias, Y + m0 * ldy, mr, static_cast<int32_t>(N), ldy, epi_mode);
        }
        cublasLtMatmulDescDestroy(fDesc);
        return cerr;
    }

    /* Row-major BF16@BF16 -> FP32 GEMM (Y_f32[M, N] = X[M, K] @ W[N, K]^T + beta * Y_f32)
     * with cached autotuned/heuristic cuBLASLt plans so split projections preserve exact FP32 accumulation! */
    cudaError_t gemm_rowmajor_bf16_to_f32(
        const __nv_bfloat16* X,
        const __nv_bfloat16* W,
        float* Y_f32,
        int64_t M,
        int64_t N,
        int64_t K,
        int64_t ldx,
        int64_t ldy,
        float beta,
        cudaStream_t stream,
        bool is_capturing = false) {
        if (M == 0 || N == 0 || K == 0) return cudaSuccess;
        cublasOperation_t opA = CUBLAS_OP_T, opB = CUBLAS_OP_N;
        int32_t beta_one = (beta != 0.0f) ? 1 : 0;
        LtPlanKey key {};
        key.M = M; key.N = N; key.K = K;
        key.lda = K; key.ldb = ldx; key.ldc = ldy; key.ldd = ldy;
        key.opA = static_cast<int32_t>(opA);
        key.opB = static_cast<int32_t>(opB);
        key.a_dtype = static_cast<int32_t>(CUDA_R_16BF);
        key.b_dtype = static_cast<int32_t>(CUDA_R_16BF);
        key.d_dtype = static_cast<int32_t>(CUDA_R_32F);
        key.epilogue = static_cast<int32_t>(GemmEpilogue::NONE);
        key.beta_is_one = beta_one;
        key.align_a = ptr_alignment(W);
        key.align_b = ptr_alignment(X);
        key.align_c = ptr_alignment(Y_f32);
        key.align_d = key.align_c;

        cublasLtMatmulDesc_t opDesc = nullptr;
        cublasLtMatrixLayout_t aDesc = nullptr, bDesc = nullptr, cDesc = nullptr, dDesc = nullptr;
        auto cleanup = [&]() {
            if (aDesc) cublasLtMatrixLayoutDestroy(aDesc);
            if (bDesc) cublasLtMatrixLayoutDestroy(bDesc);
            if (cDesc) cublasLtMatrixLayoutDestroy(cDesc);
            if (dDesc) cublasLtMatrixLayoutDestroy(dDesc);
            if (opDesc) cublasLtMatmulDescDestroy(opDesc);
        };
        cublasStatus_t st = cublasLtMatmulDescCreate(&opDesc, CUBLAS_COMPUTE_32F, CUDA_R_32F);
        if (st != CUBLAS_STATUS_SUCCESS) { cleanup(); return cudaErrorUnknown; }
        cublasLtMatmulDescSetAttribute(opDesc, CUBLASLT_MATMUL_DESC_TRANSA, &opA, sizeof(opA));
        cublasLtMatmulDescSetAttribute(opDesc, CUBLASLT_MATMUL_DESC_TRANSB, &opB, sizeof(opB));
        cublasLtMatrixLayoutCreate(&aDesc, CUDA_R_16BF, static_cast<uint64_t>(K), static_cast<uint64_t>(N), K);
        cublasLtMatrixLayoutCreate(&bDesc, CUDA_R_16BF, static_cast<uint64_t>(K), static_cast<uint64_t>(M), ldx);
        cublasLtMatrixLayoutCreate(&cDesc, CUDA_R_32F,  static_cast<uint64_t>(N), static_cast<uint64_t>(M), ldy);
        cublasLtMatrixLayoutCreate(&dDesc, CUDA_R_32F,  static_cast<uint64_t>(N), static_cast<uint64_t>(M), ldy);

        auto it = cache.find(key);
        if (it == cache.end()) {
            LtPlanEntry entry {};
            cublasLtMatmulPreference_t pref = nullptr;
            if (cublasLtMatmulPreferenceCreate(&pref) == CUBLAS_STATUS_SUCCESS) {
                cublasLtMatmulPreferenceSetAttribute(pref, CUBLASLT_MATMUL_PREF_MAX_WORKSPACE_BYTES, &ws_cap, sizeof(ws_cap));
                const int max_cands = (deterministic_plan == 1 || is_capturing) ? 8 : 32;
                cublasLtMatmulHeuristicResult_t results[32];
                int returned = 0;
                st = cublasLtMatmulAlgoGetHeuristic(lt, opDesc, aDesc, bDesc, cDesc, dDesc, pref, max_cands, results, &returned);
                cublasLtMatmulPreferenceDestroy(pref);
                if (st == CUBLAS_STATUS_SUCCESS && returned > 0) {
                    int valid_indices[32];
                    int num_valid = 0;
                    for (int i = 0; i < returned; ++i) {
                        if (results[i].state != CUBLAS_STATUS_SUCCESS || results[i].workspaceSize > ws_cap) continue;
                        cublasLtMatmulHeuristicResult_t chk {};
                        if (cublasLtMatmulAlgoCheck(lt, opDesc, aDesc, bDesc, cDesc, dDesc, &results[i].algo, &chk) != CUBLAS_STATUS_SUCCESS) continue;
                        if (chk.state != CUBLAS_STATUS_SUCCESS || chk.workspaceSize > ws_cap) continue;
                        if (!check_algo_alignment(&results[i].algo, key.align_a, key.align_b, key.align_c, key.align_d)) continue;
                        valid_indices[num_valid++] = i;
                        if (deterministic_plan == 1 || is_capturing) break;
                    }
                    if (num_valid > 0) {
                        int best_idx = valid_indices[0];
                        bool can_autotune = (deterministic_plan == 0 && !is_capturing && num_valid > 1 &&
                                             (!beta_one || allow_autotune_clobber));
                        if (can_autotune) {
                            float alpha = 1.0f, best_ms = 1e30f;
                            int chosen_idx = -1;
                            cudaEvent_t ev0 = nullptr, ev1 = nullptr;
                            if (cudaEventCreate(&ev0) == cudaSuccess && cudaEventCreate(&ev1) == cudaSuccess) {
                                for (int c = 0; c < num_valid; ++c) {
                                    int idx = valid_indices[c];
                                    bool cand_ok = true;
                                    if (beta_one && cudaMemsetAsync(Y_f32, 0, static_cast<size_t>(M) * ldy * sizeof(float), stream) != cudaSuccess) cand_ok = false;
                                    if (cand_ok && cublasLtMatmul(lt, opDesc, &alpha, W, aDesc, X, bDesc, &beta, Y_f32, cDesc, Y_f32, dDesc,
                                                                  &results[idx].algo, ws_ptr, results[idx].workspaceSize, stream) != CUBLAS_STATUS_SUCCESS) cand_ok = false;
                                    if (cand_ok && cudaStreamSynchronize(stream) != cudaSuccess) cand_ok = false;
                                    float cand_min = 1e30f;
                                    for (int rep = 0; cand_ok && rep < 5; ++rep) {
                                        if (beta_one && cudaMemsetAsync(Y_f32, 0, static_cast<size_t>(M) * ldy * sizeof(float), stream) != cudaSuccess) { cand_ok = false; break; }
                                        if (cudaEventRecord(ev0, stream) != cudaSuccess) { cand_ok = false; break; }
                                        if (cublasLtMatmul(lt, opDesc, &alpha, W, aDesc, X, bDesc, &beta, Y_f32, cDesc, Y_f32, dDesc,
                                                           &results[idx].algo, ws_ptr, results[idx].workspaceSize, stream) != CUBLAS_STATUS_SUCCESS) { cand_ok = false; break; }
                                        if (cudaEventRecord(ev1, stream) != cudaSuccess) { cand_ok = false; break; }
                                        if (cudaEventSynchronize(ev1) != cudaSuccess) { cand_ok = false; break; }
                                        float ms = 1e30f;
                                        if (cudaEventElapsedTime(&ms, ev0, ev1) != cudaSuccess || !(ms > 0.0f && ms < 1e20f)) { cand_ok = false; break; }
                                        if (ms < cand_min) cand_min = ms;
                                    }
                                    if (cand_ok && cand_min < best_ms) { best_ms = cand_min; chosen_idx = idx; }
                                }
                                if (beta_one) (void)cudaMemsetAsync(Y_f32, 0, static_cast<size_t>(M) * ldy * sizeof(float), stream);
                            }
                            if (ev0) cudaEventDestroy(ev0);
                            if (ev1) cudaEventDestroy(ev1);
                            if (chosen_idx >= 0) { best_idx = chosen_idx; ++autotune_shapes; }
                        }
                        entry.algo = results[best_idx].algo;
                        entry.ws_bytes = results[best_idx].workspaceSize;
                        entry.valid = true;
                        entry.use_f32_fallback = false;
                    }
                }
            }
            if (!entry.valid) {
                entry.use_f32_fallback = true;
                entry.valid = true;
            }
            it = cache.emplace(key, entry).first;
        }
        float alpha = 1.0f;
        st = cublasLtMatmul(lt, opDesc, &alpha, W, aDesc, X, bDesc, &beta, Y_f32, cDesc, Y_f32, dDesc,
                            it->second.use_f32_fallback ? nullptr : &it->second.algo,
                            it->second.use_f32_fallback ? nullptr : ws_ptr,
                            it->second.use_f32_fallback ? 0 : it->second.ws_bytes, stream);
        cleanup();
        return (st == CUBLAS_STATUS_SUCCESS) ? cudaSuccess : cudaErrorUnknown;
    }

    /* Streamed chunked-Q FP32-score GEMM for VAE mid-block attention:
     *   Scores_f32[rows, S] = scale * Q_chunk[rows, D] @ K[S, D]^T
     *   A = K (col-major [D, S], opA = OP_T -> [S, D], lda = D)
     *   B = Q_chunk (col-major [D, rows], opB = OP_N -> [D, rows], ldb = D)
     *   D_out = Scores_f32 (col-major [S, rows], ldd = S, CUDA_R_32F)
     */
    cudaError_t gemm_bf16_to_f32_scores(
        const __nv_bfloat16* Q_chunk,
        const __nv_bfloat16* K,
        float* Scores_f32,
        int64_t rows,
        int64_t S,
        int64_t D,
        float scale,
        cudaStream_t stream) {
        cublasOperation_t opA = CUBLAS_OP_T, opB = CUBLAS_OP_N;
        cublasLtMatmulDesc_t desc = nullptr;
        cublasLtMatrixLayout_t aD = nullptr, bD = nullptr, cD = nullptr;
        cublasLtMatmulDescCreate(&desc, CUBLAS_COMPUTE_32F, CUDA_R_32F);
        cublasLtMatmulDescSetAttribute(desc, CUBLASLT_MATMUL_DESC_TRANSA, &opA, sizeof(opA));
        cublasLtMatmulDescSetAttribute(desc, CUBLASLT_MATMUL_DESC_TRANSB, &opB, sizeof(opB));
        cublasLtMatrixLayoutCreate(&aD, CUDA_R_16BF, static_cast<uint64_t>(D), static_cast<uint64_t>(S), D);
        cublasLtMatrixLayoutCreate(&bD, CUDA_R_16BF, static_cast<uint64_t>(D), static_cast<uint64_t>(rows), D);
        cublasLtMatrixLayoutCreate(&cD, CUDA_R_32F,  static_cast<uint64_t>(S), static_cast<uint64_t>(rows), S);

        cublasLtMatmulAlgo_t salgo {};
        size_t sws = 0;
        bool shas = pick_valid_heuristic(desc, aD, bD, cD, cD, K, Q_chunk, Scores_f32, Scores_f32, &salgo, &sws);

        float zero = 0.0f;
        cublasStatus_t st = cublasLtMatmul(lt, desc, &scale, K, aD, Q_chunk, bD, &zero,
                                           Scores_f32, cD, Scores_f32, cD,
                                           shas ? &salgo : nullptr,
                                           shas ? ws_ptr : nullptr, shas ? sws : 0, stream);
        cublasLtMatmulDescDestroy(desc);
        cublasLtMatrixLayoutDestroy(aD);
        cublasLtMatrixLayoutDestroy(bD);
        cublasLtMatrixLayoutDestroy(cD);
        return (st == CUBLAS_STATUS_SUCCESS) ? cudaSuccess : cudaErrorUnknown;
    }

    /* Streamed chunked-Q Output GEMM for VAE mid-block attention:
     *   Out_chunk[rows, D] = P_bf16[rows, S] @ V[S, D]
     *   In col-major: Out^T[D, rows] = V^T[D, S] @ P^T[S, rows]
     *   A = V (row-major [S, D] == col-major [D, S], opA = OP_N, lda = D)
     *   B = P (row-major [rows, S] == col-major [S, rows], opB = OP_N, ldb = S)
     *   D_out = Out_chunk (row-major [rows, D] == col-major [D, rows], ldd = D)
     */
    cudaError_t gemm_bf16_pv(
        const __nv_bfloat16* P_chunk,
        const __nv_bfloat16* V,
        __nv_bfloat16* Out_chunk,
        int64_t rows,
        int64_t S,
        int64_t D,
        cudaStream_t stream) {
        cublasOperation_t opN = CUBLAS_OP_N;
        cublasLtMatmulDesc_t desc = nullptr;
        cublasLtMatrixLayout_t aD = nullptr, bD = nullptr, cD = nullptr;
        cublasLtMatmulDescCreate(&desc, CUBLAS_COMPUTE_32F, CUDA_R_32F);
        cublasLtMatmulDescSetAttribute(desc, CUBLASLT_MATMUL_DESC_TRANSA, &opN, sizeof(opN));
        cublasLtMatmulDescSetAttribute(desc, CUBLASLT_MATMUL_DESC_TRANSB, &opN, sizeof(opN));
        cublasLtMatrixLayoutCreate(&aD, CUDA_R_16BF, static_cast<uint64_t>(D), static_cast<uint64_t>(S), D);
        cublasLtMatrixLayoutCreate(&bD, CUDA_R_16BF, static_cast<uint64_t>(S), static_cast<uint64_t>(rows), S);
        cublasLtMatrixLayoutCreate(&cD, CUDA_R_16BF, static_cast<uint64_t>(D), static_cast<uint64_t>(rows), D);

        cublasLtMatmulAlgo_t palgo {};
        size_t pws = 0;
        bool phas = pick_valid_heuristic(desc, aD, bD, cD, cD, V, P_chunk, Out_chunk, Out_chunk, &palgo, &pws);

        float one = 1.0f, zero = 0.0f;
        cublasStatus_t st = cublasLtMatmul(lt, desc, &one, V, aD, P_chunk, bD, &zero,
                                           Out_chunk, cD, Out_chunk, cD,
                                           phas ? &palgo : nullptr,
                                           phas ? ws_ptr : nullptr, phas ? pws : 0, stream);
        cublasLtMatmulDescDestroy(desc);
        cublasLtMatrixLayoutDestroy(aD);
        cublasLtMatrixLayoutDestroy(bD);
        cublasLtMatrixLayoutDestroy(cD);
        return (st == CUBLAS_STATUS_SUCCESS) ? cudaSuccess : cudaErrorUnknown;
    }
};

} /* namespace ad */

#endif /* AD_CUBLASLT_CUH */
