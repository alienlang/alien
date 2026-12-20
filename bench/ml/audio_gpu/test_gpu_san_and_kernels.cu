/*
 * test_gpu_san_and_kernels.cu -- Live GPU Gate S (Sanitizer) + Kernel Correctness Suite.
 * Verified under compute-sanitizer --tool {memcheck,racecheck,initcheck,synccheck}
 * on BOTH A100 (sm_80) and H100 (sm_90a).
 */
#include "ag_engine.cu"
#include "ag_sparse_ckpt_helper.h"
#include <cmath>
#include <cstdio>
#include <cstdlib>
#include <vector>

#define AG_CHECK(cond)                                                          \
  do {                                                                          \
    if (!(cond)) {                                                              \
      std::fprintf(stderr, "AG_CHECK FAILED at %s:%d: %s\n", __FILE__, __LINE__,\
                   #cond);                                                      \
      std::exit(1);                                                             \
    }                                                                           \
  } while (0)

static void check_cos_err(const char* name, const std::vector<float>& ref,
                          const std::vector<float>& got, float max_tol, double min_cos) {
  AG_CHECK(ref.size() == got.size());
  double dot = 0.0, nr = 0.0, ng = 0.0;
  float max_err = 0.0f;
  for (size_t i = 0; i < ref.size(); ++i) {
    AG_CHECK(std::isfinite(ref[i]) && std::isfinite(got[i]));
    float e = fabsf(ref[i] - got[i]);
    if (e > max_err) max_err = e;
    dot += (double)ref[i] * (double)got[i];
    nr += (double)ref[i] * (double)ref[i];
    ng += (double)got[i] * (double)got[i];
  }
  double cos_sim = dot / (sqrt(nr * ng) + 1e-12);
  AG_CHECK(std::isfinite(max_err) && std::isfinite(cos_sim));
  std::printf("[KERNEL_PARITY] %-28s max_err=%.6f cos=%.7f\n", name, max_err, cos_sim);
  std::fflush(stdout);
  if (max_err > max_tol || cos_sim < min_cos) {
    std::fprintf(stderr, "FAIL %s: max_err=%.6f > %.6f or cos=%.7f < %.7f\n",
                 name, max_err, max_tol, cos_sim, min_cos);
    std::exit(1);
  }
}

/* Reference FP32 attention over [1, 20, Sq, 64] x [1, 20, Skv, 64] */
static void cpu_ref_attn(const std::vector<half>& Q, const std::vector<half>& K,
                         const std::vector<half>& V, std::vector<float>& O_out,
                         int Sq, int Skv, bool causal) {
  O_out.assign((size_t)Sq * 1280, 0.0f);
  for (int h = 0; h < 20; ++h) {
    const half* qh = Q.data() + (size_t)h * Sq * 64;
    const half* kh = K.data() + (size_t)h * Skv * 64;
    const half* vh = V.data() + (size_t)h * Skv * 64;
    std::vector<float> sc(Skv);
    for (int r = 0; r < Sq; ++r) {
      int lim = causal ? (r + 1) : Skv;
      float mx = -1e30f;
      for (int c = 0; c < lim; ++c) {
        float s = 0.0f;
        for (int d = 0; d < 64; ++d) s += __half2float(qh[r * 64 + d]) * __half2float(kh[c * 64 + d]);
        s *= 0.125f;
        sc[c] = s;
        if (s > mx) mx = s;
      }
      float sm = 0.0f;
      for (int c = 0; c < lim; ++c) { sc[c] = expf(sc[c] - mx); sm += sc[c]; }
      for (int d = 0; d < 64; ++d) {
        float o = 0.0f;
        for (int c = 0; c < lim; ++c) o += sc[c] * __half2float(vh[c * 64 + d]);
        O_out[(size_t)r * 1280 + h * 64 + d] = o / sm;
      }
    }
  }
}

static void test_attention_kernels(int sm_arch) {
  /* 1. Test Ampere FA2 Bidirectional (S=1500) & Causal (S=64) */
  const int S_enc = 1500;
  std::vector<half> hQ(20 * S_enc * 64), hK(20 * S_enc * 64), hV(20 * S_enc * 64);
  for (size_t i = 0; i < hQ.size(); ++i) {
    hQ[i] = __float2half_rn(0.3f * sinf((float)(i % 997) * 0.13f));
    hK[i] = __float2half_rn(0.3f * cosf((float)(i % 991) * 0.17f));
    hV[i] = __float2half_rn(0.3f * sinf((float)(i % 983) * 0.19f));
  }
  half *dQ = nullptr, *dK = nullptr, *dV = nullptr, *dO = nullptr;
  int32_t* dFault = nullptr;
  AG_CHECK(cudaMalloc(&dQ, hQ.size() * 2) == cudaSuccess);
  AG_CHECK(cudaMalloc(&dK, hK.size() * 2) == cudaSuccess);
  AG_CHECK(cudaMalloc(&dV, hV.size() * 2) == cudaSuccess);
  AG_CHECK(cudaMalloc(&dO, (size_t)S_enc * 1280 * 2) == cudaSuccess);
  AG_CHECK(cudaMalloc(&dFault, 32 * 4) == cudaSuccess);
  AG_CHECK(cudaMemcpy(dQ, hQ.data(), hQ.size() * 2, cudaMemcpyHostToDevice) == cudaSuccess);
  AG_CHECK(cudaMemcpy(dK, hK.data(), hK.size() * 2, cudaMemcpyHostToDevice) == cudaSuccess);
  AG_CHECK(cudaMemcpy(dV, hV.data(), hV.size() * 2, cudaMemcpyHostToDevice) == cudaSuccess);
  AG_CHECK(cudaMemset(dFault, 0, 32 * 4) == cudaSuccess);

  AG_CHECK(cudaFuncSetAttribute((const void*)ag_fa2_sm80_kernel<false>,
                              cudaFuncAttributeMaxDynamicSharedMemorySize, 88064) == cudaSuccess);
  AG_CHECK(cudaFuncSetAttribute((const void*)ag_fa2_sm80_kernel<true>,
                              cudaFuncAttributeMaxDynamicSharedMemorySize, 88064) == cudaSuccess);

  /* Reference on first 2 heads x 1500 is fast, or full 20 heads on S=192 + S=1500 spot check */
  dim3 g_enc((S_enc + 63) / 64, 20, 1);
  ag_fa2_sm80_kernel<false><<<g_enc, 128, 88064>>>(
      dQ, dK, dV, dO, dFault, 1, S_enc, S_enc, S_enc, S_enc, 20LL * S_enc * 64LL, (int64_t)S_enc * 64LL);
  AG_CHECK(cudaDeviceSynchronize() == cudaSuccess);
  std::vector<half> hO_fa2((size_t)S_enc * 1280);
  AG_CHECK(cudaMemcpy(hO_fa2.data(), dO, hO_fa2.size() * 2, cudaMemcpyDeviceToHost) == cudaSuccess);
  int32_t fault = 0;
  AG_CHECK(cudaMemcpy(&fault, dFault, 4, cudaMemcpyDeviceToHost) == cudaSuccess);
  AG_CHECK(fault == 0);

  /* Compare FA2 S=1500 head 0 row 0, 750, 1499 against exact FP32 reference */
  std::vector<float> ref_spot, got_spot;
  for (int h : {0, 15, 19}) for (int r : {0, 63, 64, 750, 1499}) {
    const half* qh = hQ.data() + (size_t)h * S_enc * 64;
    const half* kh = hK.data() + (size_t)h * S_enc * 64;
    const half* vh = hV.data() + (size_t)h * S_enc * 64;
    std::vector<float> sc(S_enc);
    float mx = -1e30f;
    for (int c = 0; c < S_enc; ++c) {
      float s = 0.0f;
      for (int d = 0; d < 64; ++d) s += __half2float(qh[r * 64 + d]) * __half2float(kh[c * 64 + d]);
      s *= 0.125f; sc[c] = s; if (s > mx) mx = s;
    }
    float sm = 0.0f;
    for (int c = 0; c < S_enc; ++c) { sc[c] = expf(sc[c] - mx); sm += sc[c]; }
    for (int d = 0; d < 64; ++d) {
      float o = 0.0f;
      for (int c = 0; c < S_enc; ++c) o += sc[c] * __half2float(vh[c * 64 + d]);
      ref_spot.push_back(o / sm);
      got_spot.push_back(__half2float(hO_fa2[(size_t)r * 1280 + h * 64 + d]));
    }
  }
  check_cos_err("FA2_sm80_bidir_S1500", ref_spot, got_spot, 2e-3f, 0.99995);

  /* Native Hopper sm_90a FA3 TMA+WGMMA verification on H100! */
  if (sm_arch >= 90) {
    AG_CHECK(cudaFuncSetAttribute((const void*)ag_fa3_sm90a_encoder_kernel,
                                cudaFuncAttributeMaxDynamicSharedMemorySize, 114752) == cudaSuccess);
    AG_CHECK(cudaMemset(dO, 0, (size_t)S_enc * 1280 * 2) == cudaSuccess);
    CUtensorMap tq{}, tk{}, tv{};
    const cuuint64_t gdim[3] = {64ULL, 1500ULL, 20ULL};
    const cuuint64_t gstr[2] = {64ULL * 2ULL, 1500ULL * 64ULL * 2ULL};
    const cuuint32_t bdim[3] = {64u, 128u, 1u};
    const cuuint32_t estr[3] = {1u, 1u, 1u};
    AG_CHECK(cuTensorMapEncodeTiled(&tq, CU_TENSOR_MAP_DATA_TYPE_FLOAT16, 3, dQ, gdim, gstr, bdim, estr,
                                  CU_TENSOR_MAP_INTERLEAVE_NONE, CU_TENSOR_MAP_SWIZZLE_128B,
                                  CU_TENSOR_MAP_L2_PROMOTION_L2_128B, CU_TENSOR_MAP_FLOAT_OOB_FILL_NONE) == CUDA_SUCCESS);
    AG_CHECK(cuTensorMapEncodeTiled(&tk, CU_TENSOR_MAP_DATA_TYPE_FLOAT16, 3, dK, gdim, gstr, bdim, estr,
                                  CU_TENSOR_MAP_INTERLEAVE_NONE, CU_TENSOR_MAP_SWIZZLE_128B,
                                  CU_TENSOR_MAP_L2_PROMOTION_L2_128B, CU_TENSOR_MAP_FLOAT_OOB_FILL_NONE) == CUDA_SUCCESS);
    AG_CHECK(cuTensorMapEncodeTiled(&tv, CU_TENSOR_MAP_DATA_TYPE_FLOAT16, 3, dV, gdim, gstr, bdim, estr,
                                  CU_TENSOR_MAP_INTERLEAVE_NONE, CU_TENSOR_MAP_SWIZZLE_128B,
                                  CU_TENSOR_MAP_L2_PROMOTION_L2_128B, CU_TENSOR_MAP_FLOAT_OOB_FILL_NONE) == CUDA_SUCCESS);
    ag_fa3_sm90a_encoder_kernel<<<132, 384, 114752u>>>(tq, tk, tv, dO, dFault, 1, 20 * 12);
    AG_CHECK(cudaDeviceSynchronize() == cudaSuccess);
    std::vector<half> hO_fa3((size_t)S_enc * 1280);
    AG_CHECK(cudaMemcpy(hO_fa3.data(), dO, hO_fa3.size() * 2, cudaMemcpyDeviceToHost) == cudaSuccess);
    std::vector<float> got_fa3;
    for (int h : {0, 15, 19}) for (int r : {0, 63, 64, 750, 1499}) {
      for (int d = 0; d < 64; ++d) got_fa3.push_back(__half2float(hO_fa3[(size_t)r * 1280 + h * 64 + d]));
    }
    check_cos_err("FA3_sm90a_WGMMA_TMA_S1500", ref_spot, got_fa3, 2e-3f, 0.99995);
  }

  /* 2. Test Causal FA2 (S=73, non-multiple of 64) */
  const int Sc = 73;
  std::vector<half> hQc(20 * Sc * 64), hKc(20 * Sc * 64), hVc(20 * Sc * 64);
  for (size_t i = 0; i < hQc.size(); ++i) {
    hQc[i] = hQ[i]; hKc[i] = hK[i]; hVc[i] = hV[i];
  }
  AG_CHECK(cudaMemcpy(dQ, hQc.data(), hQc.size() * 2, cudaMemcpyHostToDevice) == cudaSuccess);
  AG_CHECK(cudaMemcpy(dK, hKc.data(), hKc.size() * 2, cudaMemcpyHostToDevice) == cudaSuccess);
  AG_CHECK(cudaMemcpy(dV, hVc.data(), hVc.size() * 2, cudaMemcpyHostToDevice) == cudaSuccess);
  ag_fa2_sm80_kernel<true><<<dim3(2, 20, 1), 128, 88064>>>(
      dQ, dK, dV, dO, dFault, 1, Sc, Sc, Sc, Sc, 20LL * Sc * 64LL, (int64_t)Sc * 64LL);
  AG_CHECK(cudaDeviceSynchronize() == cudaSuccess);
  std::vector<half> hOc((size_t)Sc * 1280);
  AG_CHECK(cudaMemcpy(hOc.data(), dO, hOc.size() * 2, cudaMemcpyDeviceToHost) == cudaSuccess);
  std::vector<float> ref_c, got_c(hOc.size());
  cpu_ref_attn(hQc, hKc, hVc, ref_c, Sc, Sc, true);
  for (size_t i = 0; i < hOc.size(); ++i) got_c[i] = __half2float(hOc[i]);
  check_cos_err("FA2_sm80_causal_S73", ref_c, got_c, 2e-3f, 0.99995);

  /* 3. Test R5-05 FP8 Fallback finite-FP32 (70000.0f) -> infinite-FP16 fault detection! */
  float h_f32[4] = {1.5f, 70000.0f, -2.0f, 3.0f};
  half h_b16[4] = {__float2half_rn(0.5f), __float2half_rn(0.0f), __float2half_rn(0.0f), __float2half_rn(0.0f)};
  float* d_f32 = nullptr; half *d_b16 = nullptr, *d_out16 = nullptr;
  AG_CHECK(cudaMalloc(&d_f32, 16) == cudaSuccess);
  AG_CHECK(cudaMalloc(&d_b16, 8) == cudaSuccess);
  AG_CHECK(cudaMalloc(&d_out16, 8) == cudaSuccess);
  AG_CHECK(cudaMemcpy(d_f32, h_f32, 16, cudaMemcpyHostToDevice) == cudaSuccess);
  AG_CHECK(cudaMemcpy(d_b16, h_b16, 8, cudaMemcpyHostToDevice) == cudaSuccess);
  AG_CHECK(cudaMemset(dFault, 0, 4) == cudaSuccess);
  ag_fp32_bias_to_fp16_checked_kernel<<<1, 32>>>(d_f32, d_b16, d_out16, dFault, 1, 4, 1);
  AG_CHECK(cudaDeviceSynchronize() == cudaSuccess);
  AG_CHECK(cudaMemcpy(&fault, dFault, 4, cudaMemcpyDeviceToHost) == cudaSuccess);
  half h_res16[4];
  AG_CHECK(cudaMemcpy(h_res16, d_out16, 8, cudaMemcpyDeviceToHost) == cudaSuccess);
  AG_CHECK(fault == 1); /* 70000.0f -> FP16 Inf MUST latch d_item_fault! */
  AG_CHECK(__half2float(h_res16[1]) == 0.0f); /* must write 0.0, never Inf! */
  AG_CHECK(fabsf(__half2float(h_res16[0]) - 2.0f) < 1e-3f);
  std::printf("[KERNEL_PARITY] FP8_fallback_70000f_fault    PASS (fault=1, stored=0.0)\n");

  cudaFree(d_f32); cudaFree(d_b16); cudaFree(d_out16);
  cudaFree(dQ); cudaFree(dK); cudaFree(dV); cudaFree(dO); cudaFree(dFault);
}

static void test_engine_lifecycle_and_mel() {
  /* Full ag_engine_create (zero-init + CUDA Graph capture + warmup + reset + drain + audit) -> Pass 1 -> destroy */
  AgConfig cfg = {1, 0, 2, 2, 224, 64, 3000, 1500, 448, 51866, 0, 0, 0, 0};
  AudioArenaPlan plan{};
  AgError err{};
  AG_CHECK(ag_plan_compute(&cfg, &plan, &err) == AG_OK);
  AgEngine* eng = nullptr;
  int32_t rc = ag_engine_create(&cfg, &plan, &eng, &err);
  if (rc != AG_OK) {
    std::fprintf(stderr, "ag_engine_create failed: rc=%d msg=%s\n", rc, err.message);
    std::exit(1);
  }
  AG_CHECK(eng != nullptr);

  /* Pass 1 boundary test at total_samples = 201 (R5-06) under Gate S sanitizer! */
  std::vector<float> pcm201(201, 0.1f);
  AgMelPassReq mreq{};
  mreq.abi_version = 1;
  mreq.pcm_f32.ptr = pcm201.data();
  mreq.pcm_f32.bytes = 201 * 4;
  mreq.total_samples = 201;
  mreq.chunk_sample_origin = 0;
  mreq.chunk_samples = 201;
  mreq.left_halo_samples = 0;
  mreq.right_halo_samples = 0;
  mreq.running_m_max_in = -1e30f;
  float m_out = 0.0f;
  AG_CHECK(ag_engine_mel_global_max(eng, &mreq, &m_out, &err) == AG_OK);
  AG_CHECK(std::isfinite(m_out));
  std::printf("[ENGINE_LIVE]   ag_engine_create+Pass1(201)  PASS (m_global=%.4f)\n", m_out);

  /* NaN injection -> Class 1b AG_ERR_NONFINITE, engine stays healthy! */
  pcm201[50] = NAN;
  float m_nan = 123.0f;
  AG_CHECK(ag_engine_mel_global_max(eng, &mreq, &m_nan, &err) == AG_ERR_NONFINITE);
  AG_CHECK(m_nan == 123.0f);
  pcm201[50] = 0.1f;
  AG_CHECK(ag_engine_mel_global_max(eng, &mreq, &m_out, &err) == AG_OK);
  std::printf("[ENGINE_LIVE]   Class1b_NaN_non_poisoning    PASS\n");

  /* Full production load + Greedy + Beam-2 transcribe under compute-sanitizer! */
  const char* st_path = "/tmp/ag_san_sparse.safetensors";
  AG_CHECK(ag_write_sparse_whisper_v3_safetensors(st_path));
  int32_t sup[2] = {50257, 50258};
  AgModelLoadReq lreq{};
  lreq.abi_version = 1;
  lreq.safetensors_path_utf8.ptr = const_cast<char*>(st_path);
  lreq.safetensors_path_utf8.bytes = std::strlen(st_path);
  lreq.suppress_token_ids_i32.ptr = sup;
  lreq.suppress_token_ids_i32.bytes = sizeof(sup);
  lreq.load_flags = 0u;
  AG_CHECK(ag_engine_load_model(eng, &lreq, &err) == AG_OK);
  unlink(st_path);

  std::vector<float> pcm1s(16000, 0.05f);
  uint32_t plens[1] = {16000u};
  int32_t prm[4] = {50258, 50259, 50360, 50364};
  int32_t out_tok[16] = {0};
  uint32_t out_len[1] = {0};
  int32_t out_st[1] = {0};
  float out_sc[1] = {0.0f};
  AgTranscribeReq treq{};
  treq.abi_version = 1; treq.batch_size = 1;
  treq.pcm_f32.ptr = pcm1s.data(); treq.pcm_f32.bytes = pcm1s.size() * 4ULL;
  treq.pcm_sample_lens_u32.ptr = plens; treq.pcm_sample_lens_u32.bytes = sizeof(plens);
  treq.prompt_tokens_i32.ptr = prm; treq.prompt_tokens_i32.bytes = sizeof(prm);
  /* Full production load + Beam-2 transcribe (covers encoder + prefill + 2-step CUDA-Graph decode + beam) */
  treq.prompt_len = 4; treq.max_new_tokens = 2; treq.beam_size = 2;
  treq.decode_flags = AG_DEC_SUPPRESS_BLANK; treq.length_penalty = 1.0f;
  AgTranscribeOut tout{};
  tout.abi_version = 1;
  tout.token_ids_i32.ptr = out_tok; tout.token_ids_i32.bytes = sizeof(out_tok);
  tout.token_lens_u32.ptr = out_len; tout.token_lens_u32.bytes = sizeof(out_len);
  tout.row_status_i32.ptr = out_st; tout.row_status_i32.bytes = sizeof(out_st);
  tout.seq_scores_f32.ptr = out_sc; tout.seq_scores_f32.bytes = sizeof(out_sc);
  AG_CHECK(ag_engine_transcribe(eng, &treq, &tout, &err) == AG_OK);
  AG_CHECK(out_st[0] == AG_ROW_OK && out_len[0] > 0);
  std::printf("[ENGINE_LIVE]   prod_transcribe_beam2        PASS (len=%u)\n", out_len[0]);

  AG_CHECK(ag_engine_destroy(eng, &err) == AG_OK);
  std::printf("[ENGINE_LIVE]   ag_engine_destroy_clean      PASS\n");
}

int main() {
  int cnt = 0;
  AG_CHECK(cudaGetDeviceCount(&cnt) == cudaSuccess && cnt >= 1);
  cudaDeviceProp prop{};
  AG_CHECK(cudaGetDeviceProperties(&prop, 0) == cudaSuccess);
  int sm = prop.major * 10 + prop.minor;
  std::printf("=== AlienAudio-GPU Live GPU Test: %s (sm_%d, %.1f GiB, %d SMs) ===\n",
              prop.name, sm, (double)prop.totalGlobalMem / (1024.0 * 1024.0 * 1024.0),
              prop.multiProcessorCount);
  std::fflush(stdout);
  test_attention_kernels(sm);
  test_engine_lifecycle_and_mel();
  std::printf("LIVE_GPU_SAN_AND_KERNELS_PASS\n");
  return 0;
}
