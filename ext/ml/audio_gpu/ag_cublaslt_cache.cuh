/*
 * ag_cublaslt_cache.cuh -- Dispatch-Derived Finite cuBLASLt Plan Cache.
 * Zero runtime descriptor creation or heuristic calls post-READY.
 * Supports FP16 TN and Hopper sm_90a FP8 OUTER_VEC_32F (CUDA/cuBLASLt >= 12.9).
 */
#ifndef AG_CUBLASLT_CACHE_CUH
#define AG_CUBLASLT_CACHE_CUH

#include "ag_internal.cuh"
#include <cstdlib>
#include <vector>

struct AgLtKey {
  uint32_t m;
  uint32_t n;
  uint32_t k;
  uint8_t is_fp8;
  uint8_t with_bias;
};

struct AgLtEntry {
  AgLtKey key;
  cublasLtMatmulDesc_t op_desc;
  cublasLtMatrixLayout_t a_desc; /* W^T col-major [K, N] -> TN: A is [K, N] */
  cublasLtMatrixLayout_t b_desc; /* X   col-major [K, M] */
  cublasLtMatrixLayout_t c_desc; /* Y   col-major [N, M] */
  cublasLtMatmulAlgo_t algo;
  bool fused_bias;
  size_t ws_bytes;
};

struct AgPlanCache {
  std::vector<AgLtEntry> entries;
  int32_t htab[1024]; /* O(1) open-addressed index table (-1 = empty) */
};

static inline uint32_t ag_lt_key_hash(AgLtKey k) {
  uint32_t h = k.m * 2654435761u ^ k.n * 2246822519u ^ k.k * 3266489917u;
  h ^= ((uint32_t)k.is_fp8 << 8) ^ ((uint32_t)k.with_bias << 16);
  h ^= (h >> 16);
  return h & 1023u;
}

static inline bool ag_lt_key_eq(AgLtKey a, AgLtKey b) {
  return a.m == b.m && a.n == b.n && a.k == b.k &&
         a.is_fp8 == b.is_fp8 && a.with_bias == b.with_bias;
}

static inline uint32_t ag_batch_bucket_for(uint32_t b, uint32_t max_batch) {
  const uint32_t cands[6] = {1u, 2u, 4u, 8u, 16u, 32u};
  for (int i = 0; i < 6; ++i) {
    if (cands[i] >= b && cands[i] <= max_batch) return cands[i];
  }
  return max_batch;
}

static inline uint32_t ag_pfx_bucket_for(uint32_t s) {
  const uint32_t cands[7] = {4u, 8u, 16u, 32u, 64u, 128u, 224u};
  for (int i = 0; i < 7; ++i) {
    if (cands[i] >= s) return cands[i];
  }
  return 224u;
}

static inline bool ag_lt_destroy_entry(AgLtEntry& e, int32_t dev) noexcept {
  if (e.op_desc) { if (ag_fatal_latched(dev)) return false; cublasLtMatmulDescDestroy(e.op_desc); e.op_desc = nullptr; }
  if (e.a_desc) { if (ag_fatal_latched(dev)) return false; cublasLtMatrixLayoutDestroy(e.a_desc); e.a_desc = nullptr; }
  if (e.b_desc) { if (ag_fatal_latched(dev)) return false; cublasLtMatrixLayoutDestroy(e.b_desc); e.b_desc = nullptr; }
  if (e.c_desc) { if (ag_fatal_latched(dev)) return false; cublasLtMatrixLayoutDestroy(e.c_desc); e.c_desc = nullptr; }
  return !ag_fatal_latched(dev);
}

static inline bool ag_plan_cache_destroy(AgPlanCache* cache, int32_t dev) noexcept {
  if (cache == nullptr) return !ag_fatal_latched(dev);
  for (auto& e : cache->entries) {
    if (!ag_lt_destroy_entry(e, dev)) return false;
  }
  if (ag_fatal_latched(dev)) return false;
  delete cache;
  return true;
}

static inline bool ag_lt_build_one(cublasLtHandle_t lt, AgLtKey key,
                                   int32_t dev, AgLtEntry* out) {
  std::memset(out, 0, sizeof(*out));
  out->key = key;
  cublasOperation_t trans_a = CUBLAS_OP_T;
  cublasOperation_t trans_b = CUBLAS_OP_N;

#define AG_LT_CALL(expr) do { if (ag_fatal_latched(dev)) return false; if ((expr) != CUBLAS_STATUS_SUCCESS) return false; } while (0)
  auto try_create = [&](bool use_bias_epilogue, cudaDataType_t out_dt) -> bool {
    if (!ag_lt_destroy_entry(*out, dev)) return false;
    cublasComputeType_t comp = CUBLAS_COMPUTE_32F;
    cudaDataType_t scale_dt = CUDA_R_32F;
    AG_LT_CALL(cublasLtMatmulDescCreate(&out->op_desc, comp, scale_dt));
    AG_LT_CALL(cublasLtMatmulDescSetAttribute(out->op_desc, CUBLASLT_MATMUL_DESC_TRANSA, &trans_a, sizeof(trans_a)));
    AG_LT_CALL(cublasLtMatmulDescSetAttribute(out->op_desc, CUBLASLT_MATMUL_DESC_TRANSB, &trans_b, sizeof(trans_b)));
    if (use_bias_epilogue) {
      cublasLtEpilogue_t ep = CUBLASLT_EPILOGUE_BIAS;
      cudaDataType_t bdt = CUDA_R_16F;
      AG_LT_CALL(cublasLtMatmulDescSetAttribute(out->op_desc, CUBLASLT_MATMUL_DESC_EPILOGUE, &ep, sizeof(ep)));
      AG_LT_CALL(cublasLtMatmulDescSetAttribute(out->op_desc, CUBLASLT_MATMUL_DESC_BIAS_DATA_TYPE, &bdt, sizeof(bdt)));
    }
#if defined(CUDART_VERSION) && (CUDART_VERSION >= 12090)
    if (key.is_fp8) {
      int32_t sm = CUBLASLT_MATMUL_MATRIX_SCALE_OUTER_VEC_32F;
      AG_LT_CALL(cublasLtMatmulDescSetAttribute(out->op_desc, CUBLASLT_MATMUL_DESC_A_SCALE_MODE, &sm, sizeof(sm)));
      AG_LT_CALL(cublasLtMatmulDescSetAttribute(out->op_desc, CUBLASLT_MATMUL_DESC_B_SCALE_MODE, &sm, sizeof(sm)));
    }
#else
    if (key.is_fp8) return false;
#endif
    cudaDataType_t in_dt = key.is_fp8 ? CUDA_R_8F_E4M3 : CUDA_R_16F;
    /* Column-major TN: C^T[N, M] = A[K, N]^T * B[K, M] */
    AG_LT_CALL(cublasLtMatrixLayoutCreate(&out->a_desc, in_dt, key.k, key.n, key.k));
    AG_LT_CALL(cublasLtMatrixLayoutCreate(&out->b_desc, in_dt, key.k, key.m, key.k));
    AG_LT_CALL(cublasLtMatrixLayoutCreate(&out->c_desc, out_dt, key.n, key.m, key.n));

    cublasLtMatmulPreference_t pref = nullptr;
    AG_LT_CALL(cublasLtMatmulPreferenceCreate(&pref));
    size_t max_ws = (size_t)AG_CUBLAS_WS_BYTES;
    if (ag_fatal_latched(dev)) return false;
    (void)cublasLtMatmulPreferenceSetAttribute(pref, CUBLASLT_MATMUL_PREF_MAX_WORKSPACE_BYTES, &max_ws, sizeof(max_ws));
    cublasLtMatmulHeuristicResult_t hres[4];
    int returned = 0;
    if (ag_fatal_latched(dev)) return false;
    cublasStatus_t st = cublasLtMatmulAlgoGetHeuristic(
        lt, out->op_desc, out->a_desc, out->b_desc, out->c_desc, out->c_desc,
        pref, 4, hres, &returned);
    if (ag_fatal_latched(dev)) return false;
    cublasLtMatmulPreferenceDestroy(pref);
    if (st != CUBLAS_STATUS_SUCCESS || returned <= 0) return false;
    for (int i = 0; i < returned; ++i) {
      if (ag_fatal_latched(dev)) return false;
      if (hres[i].state == CUBLAS_STATUS_SUCCESS &&
          hres[i].workspaceSize <= (size_t)AG_CUBLAS_WS_BYTES) {
        cublasLtMatmulHeuristicResult_t chk;
        if (cublasLtMatmulAlgoCheck(lt, out->op_desc, out->a_desc, out->b_desc,
                                     out->c_desc, out->c_desc, &hres[i].algo, &chk) ==
                CUBLAS_STATUS_SUCCESS &&
            chk.workspaceSize <= (size_t)AG_CUBLAS_WS_BYTES) {
          if (ag_fatal_latched(dev)) return false;
          out->algo = hres[i].algo;
          out->ws_bytes = chk.workspaceSize;
          out->fused_bias = use_bias_epilogue;
          return true;
        }
      }
    }
    return false;
  };
#undef AG_LT_CALL

  if (key.with_bias) {
    if (try_create(true, CUDA_R_16F)) return true;
    if (ag_fatal_latched(dev)) return false;
    /* Fallback: FP32 output for FP8 when EPILOGUE_BIAS is unsupported, or FP16 no-bias */
    if (key.is_fp8 && try_create(false, CUDA_R_32F)) return true;
    if (ag_fatal_latched(dev)) return false;
    if (!key.is_fp8 && try_create(false, CUDA_R_16F)) return true;
    (void)ag_lt_destroy_entry(*out, dev);
    return false;
  }
  if (try_create(false, CUDA_R_16F)) return true;
  (void)ag_lt_destroy_entry(*out, dev);
  return false;
}

static inline bool ag_lt_push_unique(AgLtKey* keys, int* n_keys, int cap, AgLtKey k) noexcept {
  for (int i = 0; i < *n_keys; ++i) {
    if (ag_lt_key_eq(keys[i], k)) return true;
  }
  if (*n_keys >= cap) return false;
  keys[(*n_keys)++] = k;
  return true;
}

static inline int32_t ag_plan_cache_build(AgEngine* eng, AgPlanCache** out_cache) noexcept {
  AgPlanCache* cache = nullptr;
  try {
    AgLtKey keys[512];
    int n_keys = 0;
    const uint32_t max_b = eng->cfg.max_batch;
    const uint32_t max_m = eng->cfg.max_beams;
    const bool fp8 = eng->fp8_active;
    bool keys_ok = true;

    /* 1. Reachable Conv1 & Conv2 microbatches b_mb <= min(max_b, 8) */
    uint32_t conv_mbs[5];
    int n_conv = 0;
    const uint32_t mbs[4] = {1u, 2u, 4u, 8u};
    for (uint32_t mb : mbs) if (mb <= max_b) conv_mbs[n_conv++] = mb;
    uint32_t max_mb = max_b < 8u ? max_b : 8u;
    bool has_max_mb = false;
    for (int i = 0; i < n_conv; ++i) if (conv_mbs[i] == max_mb) has_max_mb = true;
    if (!has_max_mb) conv_mbs[n_conv++] = max_mb;
    for (int i = 0; i < n_conv; ++i) {
      uint32_t mb = conv_mbs[i];
      keys_ok &= ag_lt_push_unique(keys, &n_keys, 512, {mb * 3000u, 1280u, 384u, 0, 1});
      keys_ok &= ag_lt_push_unique(keys, &n_keys, 512, {mb * 1500u, 1280u, 3840u, 0, 1});
    }

    /* 2. Collect reachable batch buckets */
    uint32_t buckets[7];
    int n_buckets = 0;
    const uint32_t bcands[6] = {1u, 2u, 4u, 8u, 16u, 32u};
    for (uint32_t c : bcands) if (c <= max_b) buckets[n_buckets++] = c;
    bool has_max = false;
    for (int i = 0; i < n_buckets; ++i) if (buckets[i] == max_b) has_max = true;
    if (!has_max) buckets[n_buckets++] = max_b;

    /* 3. Encoder & Cross-KV shapes */
    const uint32_t enc_nk[5][2] = {
        {3840u, 1280u}, {2560u, 1280u}, {1280u, 1280u}, {5120u, 1280u}, {1280u, 5120u}};
    for (int bi = 0; bi < n_buckets; ++bi) {
      uint32_t m = buckets[bi] * 1500u;
      for (int i = 0; i < 5; ++i) {
        keys_ok &= ag_lt_push_unique(keys, &n_keys, 512, {m, enc_nk[i][0], enc_nk[i][1], 0, 1});
        if (fp8) keys_ok &= ag_lt_push_unique(keys, &n_keys, 512, {m, enc_nk[i][0], enc_nk[i][1], 1, 1});
      }
    }

    /* 4. Decoder Prefill shapes */
    const uint32_t pfx_s[7] = {4u, 8u, 16u, 32u, 64u, 128u, 224u};
    const uint32_t dec_nk[4][2] = {
        {3840u, 1280u}, {1280u, 1280u}, {5120u, 1280u}, {1280u, 5120u}};
    for (int bi = 0; bi < n_buckets; ++bi) {
      uint32_t b = buckets[bi];
      keys_ok &= ag_lt_push_unique(keys, &n_keys, 512, {b, 51968u, 1280u, 0, 0});
      for (uint32_t s : pfx_s) {
        uint32_t m = b * s;
        for (int i = 0; i < 4; ++i) {
          keys_ok &= ag_lt_push_unique(keys, &n_keys, 512, {m, dec_nk[i][0], dec_nk[i][1], 0, 1});
          if (fp8 && m >= 16u) keys_ok &= ag_lt_push_unique(keys, &n_keys, 512, {m, dec_nk[i][0], dec_nk[i][1], 1, 1});
        }
      }
    }

    /* 5. Decoder Single-Step shapes across all reachable R_phys = b * beam <= 160 */
    for (int bi = 0; bi < n_buckets; ++bi) {
      uint32_t b = buckets[bi];
      for (uint32_t bm = 1u; bm <= max_m; ++bm) {
        uint32_t r = b * bm;
        if (r > AG_MAX_PLAN_ROWS) continue;
        keys_ok &= ag_lt_push_unique(keys, &n_keys, 512, {r, 51968u, 1280u, 0, 0});
        for (int i = 0; i < 4; ++i) {
          keys_ok &= ag_lt_push_unique(keys, &n_keys, 512, {r, dec_nk[i][0], dec_nk[i][1], 0, 1});
          if (fp8 && r >= 16u) keys_ok &= ag_lt_push_unique(keys, &n_keys, 512, {r, dec_nk[i][0], dec_nk[i][1], 1, 1});
        }
      }
    }
    if (!keys_ok) return AG_ERR_UNSUPPORTED;

    const int d = (eng->cfg.device_id < AG_MAX_DEVICES) ? (int)eng->cfg.device_id : 0;
    cache = new (std::nothrow) AgPlanCache();
    if (cache == nullptr) return AG_ERR_CUDA;
    for (int i = 0; i < 1024; ++i) cache->htab[i] = -1;
    cache->entries.reserve((size_t)n_keys);
    for (int ki = 0; ki < n_keys; ++ki) {
      if (ag_fatal_latched(d)) return AG_ERR_CONTEXT_LOST;
      AgLtEntry e;
      if (!ag_lt_build_one(eng->lt_handle, keys[ki], d, &e)) {
        (void)ag_plan_cache_destroy(cache, d);
        return ag_fatal_latched(d) ? AG_ERR_CONTEXT_LOST : AG_ERR_UNSUPPORTED;
      }
      int32_t idx = (int32_t)cache->entries.size();
      cache->entries.push_back(e);
      uint32_t slot = ag_lt_key_hash(keys[ki]);
      while (cache->htab[slot] >= 0) slot = (slot + 1u) & 1023u;
      cache->htab[slot] = idx;
    }
    if (ag_fatal_latched(d)) return AG_ERR_CONTEXT_LOST;
    *out_cache = cache;
    return AG_OK;
  } catch (...) {
    const int d = (eng->cfg.device_id < AG_MAX_DEVICES) ? (int)eng->cfg.device_id : 0;
    (void)ag_plan_cache_destroy(cache, d);
    return ag_fatal_latched(d) ? AG_ERR_CONTEXT_LOST : AG_ERR_CUDA;
  }
}

static inline const AgLtEntry* ag_plan_cache_find(const AgPlanCache* cache,
                                                  AgLtKey key) {
  if (cache == nullptr) return nullptr;
  uint32_t slot = ag_lt_key_hash(key);
  for (uint32_t probe = 0; probe < 1024u; ++probe) {
    int32_t idx = cache->htab[(slot + probe) & 1023u];
    if (idx < 0) return nullptr;
    if (ag_lt_key_eq(cache->entries[(size_t)idx].key, key)) {
      return &cache->entries[(size_t)idx];
    }
  }
  return nullptr;
}

/* Execute pre-cached FP16 TN GEMM: Y[M, N] = X[M, K] * W[N, K]^T (+ optional bias[N]) */
static inline int32_t ag_lt_run_fp16(AgEngine* eng, const half* x, const half* w,
                                     const half* bias, half* y,
                                     uint32_t m, uint32_t n, uint32_t k,
                                     bool* out_used_fused_bias) {
  const AgLtEntry* e = ag_plan_cache_find(
      eng->plan_cache, {m, n, k, 0, (uint8_t)(bias != nullptr ? 1 : 0)});
  if (e == nullptr) return AG_ERR_UNSUPPORTED;
  if (e->fused_bias && bias != nullptr) {
    cublasLtMatmulDescSetAttribute(e->op_desc, CUBLASLT_MATMUL_DESC_BIAS_POINTER,
                                   &bias, sizeof(bias));
  }
  if (out_used_fused_bias != nullptr) *out_used_fused_bias = e->fused_bias;
  float alpha = 1.0f, beta = 0.0f;
  void* ws = eng->slab + eng->plan.cublas_ws_off;
  eng->dma_state = AG_DMA_IN_FLIGHT;
  cublasStatus_t st = cublasLtMatmul(
      eng->lt_handle, e->op_desc, &alpha, w, e->a_desc, x, e->b_desc, &beta,
      y, e->c_desc, y, e->c_desc, &e->algo, ws, (size_t)AG_CUBLAS_WS_BYTES,
      eng->stream);
  return (st == CUBLAS_STATUS_SUCCESS) ? AG_OK : AG_ERR_CUDA;
}

#endif /* AG_CUBLASLT_CACHE_CUH */
