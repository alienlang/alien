/*
 * ag_engine.cu -- Public C11 ABI Entry Points, Unified 4-State DMA Custody
 * Unwind (Partial Create + Destroy), Zero-Init Warmup, Post-Reset Drain,
 * Recursive Graph Audit, and Per-Device Single-Counter Quarantine Admission.
 */
#include "ag_dec_pipeline.cuh"
#include "ag_safetensors.cuh"
#include <cmath>
#include <cstdlib>
#include <new>

/* Recursive graph audit: rejects any MEM_ALLOC, MEM_FREE, or CONDITIONAL node */
static bool ag_audit_graph_recursive(cudaGraph_t g) noexcept {
  try {
    size_t n = 0;
    if (cudaGraphGetNodes(g, nullptr, &n) != cudaSuccess) return false;
    if (n == 0) return true;
    std::vector<cudaGraphNode_t> nodes(n);
    if (cudaGraphGetNodes(g, nodes.data(), &n) != cudaSuccess) return false;
    for (size_t i = 0; i < n; ++i) {
      cudaGraphNodeType t;
      if (cudaGraphNodeGetType(nodes[i], &t) != cudaSuccess) return false;
      if (t == cudaGraphNodeTypeMemAlloc || t == cudaGraphNodeTypeMemFree) return false;
#if defined(CUDART_VERSION) && CUDART_VERSION >= 12040
      if (t == cudaGraphNodeTypeConditional) return false;
#endif
      if (t == cudaGraphNodeTypeGraph) {
        cudaGraph_t child = nullptr;
        if (cudaGraphChildGraphNodeGetGraph(nodes[i], &child) != cudaSuccess) return false;
        if (!ag_audit_graph_recursive(child)) return false;
      }
    }
    return true;
  } catch (...) {
    return false;
  }
}

/*
 * Unified 4-State DMA Custody Unwind (shared identically between partial
 * ag_engine_create failures and ag_engine_destroy).
 */
static uint32_t ag_unwind_engine(AgEngine* eng, bool ctx_current) {
  if (eng == nullptr) return AG_DMA_NONE;
  const int d = (eng->cfg.device_id < AG_MAX_DEVICES) ? (int)eng->cfg.device_id : 0;
  const bool has_gpu_res = (eng->slab != nullptr) || (eng->host_stage != nullptr) ||
                           (eng->stream != nullptr) || (eng->ev_sync != nullptr) ||
                           (eng->lt_handle != nullptr) || (eng->num_graphs > 0);

  if (eng->dma_state == AG_DMA_IN_FLIGHT) {
    if (g_process_cuda_fatal.load(std::memory_order_acquire) ||
        g_dev_budget[d].context_lost.load(std::memory_order_acquire) ||
        !ctx_current || eng->stream == nullptr) {
      eng->dma_state = AG_DMA_UNPROVEN_QUARANTINE;
    } else {
      cudaError_t se = cudaStreamSynchronize(eng->stream);
      if (se == cudaSuccess) {
        eng->dma_state = AG_DMA_DRAINED;
      } else {
        uint32_t dummy_cls = 0;
        (void)ag_classify_cuda_failure(eng, se, true, &dummy_cls);
        eng->dma_state = AG_DMA_UNPROVEN_QUARANTINE;
      }
    }
  }

  /* Never free CUDA resources without proven context currency, or after a fatal CUDA latch */
  if ((!ctx_current && has_gpu_res) ||
      ((has_gpu_res || eng->primary_ctx_retained) &&
       (g_process_cuda_fatal.load(std::memory_order_acquire) ||
        g_dev_budget[d].context_lost.load(std::memory_order_acquire)))) {
    eng->dma_state = AG_DMA_UNPROVEN_QUARANTINE;
  }

  if (eng->dma_state == AG_DMA_UNPROVEN_QUARANTINE) {
    /* Quarantine ALL GPU/pinned resources + retain primary context; leave admitted counter UNCHANGED */
    if (eng->reservation_held) {
      g_dev_budget[d].quarantined_bytes.fetch_add(eng->reserved_bytes, std::memory_order_relaxed);
      eng->reservation_held = false;
    }
    return AG_DMA_UNPROVEN_QUARANTINE;
  }

  /* Proven AG_DMA_NONE or AG_DMA_DRAINED covering the LAST enqueue + ctx_current (if GPU res):
   * clean reverse release, stopping immediately if any teardown call trips a fatal CUDA latch. */
  auto fatal_latched = [&]() noexcept -> bool {
    return g_process_cuda_fatal.load(std::memory_order_acquire) ||
           g_dev_budget[d].context_lost.load(std::memory_order_acquire);
  };
  bool all_freed = true;
  for (int i = eng->num_graphs - 1; i >= 0; --i) {
    if (fatal_latched()) { all_freed = false; break; }
    if (eng->graphs[i].exec) {
      cudaError_t ce = cudaGraphExecDestroy(eng->graphs[i].exec);
      if (ce != cudaSuccess) {
        (void)ag_classify_rt_probe_failure(d, ce, nullptr);
        all_freed = false;
      }
      eng->graphs[i].exec = nullptr;
    }
    if (fatal_latched()) { all_freed = false; break; }
    if (eng->graphs[i].graph) {
      cudaError_t ce = cudaGraphDestroy(eng->graphs[i].graph);
      if (ce != cudaSuccess) {
        (void)ag_classify_rt_probe_failure(d, ce, nullptr);
        all_freed = false;
      }
      eng->graphs[i].graph = nullptr;
    }
  }
  if (!fatal_latched()) eng->num_graphs = 0;
  if (eng->plan_cache) {
    if (!ag_plan_cache_destroy(eng->plan_cache, d)) {
      all_freed = false;
    } else {
      eng->plan_cache = nullptr;
    }
  }
  if (eng->lt_handle) {
    if (fatal_latched()) {
      all_freed = false;
    } else {
      if (cublasLtDestroy(eng->lt_handle) != CUBLAS_STATUS_SUCCESS) all_freed = false;
      eng->lt_handle = nullptr;
    }
  }
  if (eng->ev_sync) {
    if (fatal_latched()) {
      all_freed = false;
    } else {
      cudaError_t ce = cudaEventDestroy(eng->ev_sync);
      if (ce != cudaSuccess) {
        (void)ag_classify_rt_probe_failure(d, ce, nullptr);
        all_freed = false;
      }
      eng->ev_sync = nullptr;
    }
  }
  if (eng->stream) {
    if (fatal_latched()) {
      all_freed = false;
    } else {
      cudaError_t ce = cudaStreamDestroy(eng->stream);
      if (ce != cudaSuccess) {
        (void)ag_classify_rt_probe_failure(d, ce, nullptr);
        all_freed = false;
      }
      eng->stream = nullptr;
    }
  }
  if (eng->host_stage) {
    if (fatal_latched()) {
      all_freed = false;
    } else {
      cudaError_t ce = cudaFreeHost(eng->host_stage);
      if (ce != cudaSuccess) {
        (void)ag_classify_rt_probe_failure(d, ce, nullptr);
        all_freed = false;
      }
      eng->host_stage = nullptr;
    }
  }
  if (eng->slab) {
    if (fatal_latched()) {
      all_freed = false;
    } else {
      cudaError_t ce = cudaFree(eng->slab);
      if (ce != cudaSuccess) {
        (void)ag_classify_rt_probe_failure(d, ce, nullptr);
        all_freed = false;
      }
      eng->slab = nullptr;
    }
  }
  if (eng->primary_ctx_retained) {
    if (fatal_latched()) {
      all_freed = false;
    } else {
      CUresult rel_r = cuDevicePrimaryCtxRelease(eng->cu_dev);
      if (rel_r != CUDA_SUCCESS) {
        (void)ag_classify_cu_failure(d, rel_r, nullptr);
        all_freed = false;
      }
      eng->primary_ctx_retained = false;
    }
  }
  if (!all_freed) {
    eng->dma_state = AG_DMA_UNPROVEN_QUARANTINE;
    if (eng->reservation_held) {
      g_dev_budget[d].quarantined_bytes.fetch_add(eng->reserved_bytes, std::memory_order_relaxed);
      eng->reservation_held = false;
    }
    return AG_DMA_UNPROVEN_QUARANTINE;
  }
  if (eng->reservation_held) {
    g_dev_budget[d].admitted_or_retained_bytes.fetch_sub(eng->reserved_bytes, std::memory_order_acq_rel);
    eng->reservation_held = false;
  }
  uint32_t disp = eng->dma_state;
  delete eng;
  return disp;
}

/* Probe per-device compatible kernel inventory (never probing sm_90a-only on sm_80) */
static bool ag_probe_device_kernels(int32_t sm_arch, int32_t dev, cudaError_t* out_ce) {
  if (out_ce != nullptr) *out_ce = cudaSuccess;
  auto probe_latched = [&]() noexcept -> bool {
    return g_process_cuda_fatal.load(std::memory_order_acquire) ||
           (dev >= 0 && dev < AG_MAX_DEVICES &&
            g_dev_budget[dev].context_lost.load(std::memory_order_acquire));
  };
  cudaFuncAttributes attr;
  cudaError_t ce = cudaSuccess;
  const void* common[] = {
      (const void*)ag_stft_mel_log10_kernel,
      (const void*)ag_mel_norm_f16_kernel,
      (const void*)ag_init_f32_array_kernel,
      (const void*)ag_im2col_conv1_kernel,
      (const void*)ag_im2col_conv2_kernel,
      (const void*)ag_gelu_pos_kernel,
      (const void*)ag_layernorm_kernel<false>,
      (const void*)ag_layernorm_kernel<true>,
      (const void*)ag_residual_add_kernel<false>,
      (const void*)ag_residual_add_kernel<true>,
      (const void*)ag_qkv_split_kernel,
      (const void*)ag_q_transpose_kernel,
      (const void*)ag_cross_kv_scatter_kernel,
      (const void*)ag_embed_tokens_pos_kernel,
      (const void*)ag_fa2_sm80_kernel<false>,
      (const void*)ag_fa2_sm80_kernel<true>,
      (const void*)ag_prefill_kv_scatter_kernel,
      (const void*)ag_dec_self_kv_append_kernel,
      (const void*)ag_dec_self_attn_splitk_kernel,
      (const void*)ag_dec_cross_attn_splitk_kernel,
      (const void*)ag_dec_splitk_merge_kernel,
      (const void*)ag_lm_head_gemv_kernel,
      (const void*)ag_f16_to_f32_logits_kernel,
      (const void*)ag_whisper_logit_proc_logsoftmax_kernel,
      (const void*)ag_greedy_step_kernel,
      (const void*)ag_advance_step_counters_kernel,
      (const void*)ag_beam_topk_stage1_kernel,
      (const void*)ag_beam_step_kernel,
      (const void*)ag_dec_ln_gemv_mr_kernel<1, 0>,
      (const void*)ag_dec_ln_gemv_mr_kernel<1, 1>,
      (const void*)ag_dec_ln_gemv_mr_kernel<1, 3>,
      (const void*)ag_dec_ln_gemv_mr_kernel<2, 0>,
      (const void*)ag_dec_ln_gemv_mr_kernel<2, 1>,
      (const void*)ag_dec_ln_gemv_mr_kernel<2, 3>,
      (const void*)ag_dec_ln_gemv_mr_kernel<4, 0>,
      (const void*)ag_dec_ln_gemv_mr_kernel<4, 1>,
      (const void*)ag_dec_ln_gemv_mr_kernel<4, 3>,
      (const void*)ag_dec_ln_gemv_mr_kernel<5, 0>,
      (const void*)ag_dec_ln_gemv_mr_kernel<5, 1>,
      (const void*)ag_dec_ln_gemv_mr_kernel<5, 3>,
      (const void*)ag_dec_ln_gemv_mr_kernel<8, 0>,
      (const void*)ag_dec_ln_gemv_mr_kernel<8, 1>,
      (const void*)ag_dec_ln_gemv_mr_kernel<8, 3>,
      (const void*)ag_dec_res_gemv_mr_kernel<1>,
      (const void*)ag_dec_res_gemv_mr_kernel<2>,
      (const void*)ag_dec_res_gemv_mr_kernel<4>,
      (const void*)ag_dec_res_gemv_mr_kernel<5>,
      (const void*)ag_dec_res_gemv_mr_kernel<8>,
      (const void*)ag_dec_fc2_mr_kernel<1>,
      (const void*)ag_dec_fc2_mr_kernel<2>,
      (const void*)ag_dec_fc2_mr_kernel<4>,
      (const void*)ag_dec_fc2_mr_kernel<5>,
      (const void*)ag_dec_fc2_mr_kernel<8>,
      (const void*)ag_lm_head_mr_kernel<1>,
      (const void*)ag_lm_head_mr_kernel<2>,
      (const void*)ag_lm_head_mr_kernel<4>,
      (const void*)ag_lm_head_mr_kernel<5>,
      (const void*)ag_lm_head_mr_kernel<8>,
      (const void*)ag_flip_beam_buf_kernel,
      (const void*)ag_beam_finalize_kernel,
  };
  for (const void* fn : common) {
    if (probe_latched()) return false;
    ce = cudaFuncGetAttributes(&attr, fn);
    if (ce != cudaSuccess) { if (out_ce) *out_ce = ce; return false; }
  }
  /* Configure 88 KiB dynamic SMEM for Ampere FA2 kernels */
  if (probe_latched()) return false;
  ce = cudaFuncSetAttribute((const void*)ag_fa2_sm80_kernel<false>,
                            cudaFuncAttributeMaxDynamicSharedMemorySize, 88064);
  if (ce != cudaSuccess) { if (out_ce) *out_ce = ce; return false; }
  if (probe_latched()) return false;
  ce = cudaFuncSetAttribute((const void*)ag_fa2_sm80_kernel<true>,
                            cudaFuncAttributeMaxDynamicSharedMemorySize, 88064);
  if (ce != cudaSuccess) { if (out_ce) *out_ce = ce; return false; }
  if (sm_arch >= 90) {
    if (probe_latched()) return false;
    ce = cudaFuncGetAttributes(&attr, (const void*)ag_fa3_sm90a_encoder_kernel);
    if (ce != cudaSuccess) { if (out_ce) *out_ce = ce; return false; }
    int32_t actual_r_pool = (attr.numRegs + 7) & ~7;
    if (!ag_verify_sm90_reg_pool(AG_SM90_R_PROD, AG_SM90_R_CONS, actual_r_pool)) return false;
    if (probe_latched()) return false;
    ce = cudaFuncSetAttribute((const void*)ag_fa3_sm90a_encoder_kernel,
                              cudaFuncAttributeMaxDynamicSharedMemorySize, 114752);
    if (ce != cudaSuccess) { if (out_ce) *out_ce = ce; return false; }
    if (probe_latched()) return false;
    ce = cudaFuncGetAttributes(&attr, (const void*)ag_quant_fp8_rowwise_kernel);
    if (ce != cudaSuccess) { if (out_ce) *out_ce = ce; return false; }
    if (probe_latched()) return false;
    ce = cudaFuncGetAttributes(&attr, (const void*)ag_fp32_bias_to_fp16_checked_kernel);
    if (ce != cudaSuccess) { if (out_ce) *out_ce = ce; return false; }
  }
  return true;
}

extern "C" int32_t ag_plan_compute(const AgConfig* cfg, AudioArenaPlan* out_plan,
                                   AgError* out_err) {
  AgByteRange r_cfg{}, r_pln{}, r_err{};
  bool ok_cfg = (cfg != nullptr) && ag_range_make(cfg, sizeof(AgConfig), &r_cfg);
  bool ok_pln = (out_plan != nullptr) && ag_range_make(out_plan, sizeof(AudioArenaPlan), &r_pln);
  bool ok_err = (out_err == nullptr) || ag_range_make(out_err, sizeof(AgError), &r_err);
  if (!ok_cfg || !ok_pln || !ok_err) return AG_ERR_BOUNDS;
  bool err_disjoint = (out_err == nullptr) ||
                      (ag_ranges_disjoint(r_err, r_cfg) && ag_ranges_disjoint(r_err, r_pln));
  if (!err_disjoint) return AG_ERR_INVALID_ARG;
  if (!ag_ranges_disjoint(r_pln, r_cfg)) {
    ag_err_write(out_err, true, AG_ERR_INVALID_ARG, AG_ERRCLASS_1A_CALLER,
                 AG_DMA_NONE, 1, 0, 0, "out_plan overlaps cfg");
    return AG_ERR_INVALID_ARG;
  }
  AudioArenaPlan tmp;
  int32_t rc = ag_plan_compute_raw(cfg, &tmp);
  if (rc != AG_OK) {
    ag_err_write(out_err, true, rc, AG_ERRCLASS_1A_CALLER, AG_DMA_NONE, 1, 0, 0,
                 "invalid AgConfig");
    return rc;
  }
  std::memcpy(out_plan, &tmp, sizeof(AudioArenaPlan));
  return AG_OK;
}

extern "C" int32_t ag_engine_create(const AgConfig* cfg,
                                    const AudioArenaPlan* expected_plan,
                                    AgEngine** out_eng, AgError* out_err) {
  /* Strict partitioned output validation: check ALL inputs/outputs first! */
  AgByteRange r_cfg{}, r_exp{}, r_eng{}, r_err{};
  bool ok_cfg = (cfg != nullptr) && ag_range_make(cfg, sizeof(AgConfig), &r_cfg);
  bool ok_exp = (expected_plan != nullptr) && ag_range_make(expected_plan, sizeof(AudioArenaPlan), &r_exp);
  bool ok_eng = (out_eng != nullptr) && ag_range_make(out_eng, sizeof(AgEngine*), &r_eng);
  bool ok_err = (out_err == nullptr) || ag_range_make(out_err, sizeof(AgError), &r_err);
  if (!ok_cfg || !ok_exp || !ok_eng || !ok_err) return AG_ERR_BOUNDS;

  bool err_valid = (out_err != nullptr) &&
                   ag_ranges_disjoint(r_err, r_cfg) &&
                   ag_ranges_disjoint(r_err, r_exp) &&
                   ag_ranges_disjoint(r_err, r_eng);

  /* R7-03: null *out_eng iff out_eng is disjoint from cfg, expected_plan, AND out_err */
  bool eng_disjoint = ag_ranges_disjoint(r_eng, r_cfg) &&
                      ag_ranges_disjoint(r_eng, r_exp) &&
                      (out_err == nullptr || ag_ranges_disjoint(r_eng, r_err));
  if (eng_disjoint) *out_eng = nullptr;
  if (out_err != nullptr && !err_valid) return AG_ERR_INVALID_ARG;
  if (!eng_disjoint) {
    ag_err_write(out_err, err_valid, AG_ERR_INVALID_ARG, AG_ERRCLASS_1A_CALLER,
                 AG_DMA_NONE, 1, 0, 0, "out_eng aliases cfg, expected_plan, or out_err");
    return AG_ERR_INVALID_ARG;
  }

  if (g_process_cuda_fatal.load(std::memory_order_acquire)) {
    ag_err_write(out_err, err_valid, AG_ERR_CONTEXT_LOST, AG_ERRCLASS_3_CONTEXT_LOST,
                 AG_DMA_NONE, 1, 0, 0, "process-wide CUDA fatal latch active");
    return AG_ERR_CONTEXT_LOST;
  }

  AudioArenaPlan trusted;
  int32_t rc = ag_plan_compute_raw(cfg, &trusted);
  if (rc != AG_OK) {
    ag_err_write(out_err, err_valid, rc, AG_ERRCLASS_1A_CALLER, AG_DMA_NONE, 1, 0, 0,
                 "invalid AgConfig");
    return rc;
  }
  if (std::memcmp(&trusted, expected_plan, sizeof(AudioArenaPlan)) != 0) {
    ag_err_write(out_err, err_valid, AG_ERR_PLAN_MISMATCH, AG_ERRCLASS_1A_CALLER,
                 AG_DMA_NONE, 1, 0, 0, "expected_plan does not match canonical trusted plan");
    return AG_ERR_PLAN_MISMATCH;
  }

  /* Serialize pre-READY create-time CUDA probing/initialization against concurrent creates
   * so any fatal latch set by one create atomically blocks subsequent creates before CUDA entry. */
  AgCreateLock create_lk;
  if (g_process_cuda_fatal.load(std::memory_order_acquire)) {
    ag_err_write(out_err, err_valid, AG_ERR_CONTEXT_LOST, AG_ERRCLASS_3_CONTEXT_LOST,
                 AG_DMA_NONE, 1, 0, 0, "process-wide CUDA fatal latch active");
    return AG_ERR_CONTEXT_LOST;
  }

  int dev_cnt = 0;
  cudaError_t cnt_ce = cudaGetDeviceCount(&dev_cnt);
  if (cnt_ce != cudaSuccess) {
    uint32_t cls = AG_ERRCLASS_1A_CALLER;
    int32_t code = AG_ERR_INVALID_ARG;
    if (ag_rt_is_process_fatal(cnt_ce) || ag_rt_is_device_fatal(cnt_ce)) {
      /* cudaGetDeviceCount takes no device id: an unattributed fatal runtime error
       * cannot be safely blamed on cfg->device_id, so latch process-wide fail-closed. */
      g_process_cuda_fatal.store(true, std::memory_order_release);
      cls = AG_ERRCLASS_3_CONTEXT_LOST;
      code = AG_ERR_CONTEXT_LOST;
    }
    ag_err_write(out_err, err_valid, code, cls,
                 AG_DMA_NONE, 1, (int32_t)cnt_ce, 0, "cudaGetDeviceCount failed");
    return code;
  }
  if (cfg->device_id >= (uint32_t)dev_cnt || cfg->device_id >= AG_MAX_DEVICES) {
    ag_err_write(out_err, err_valid, AG_ERR_INVALID_ARG, AG_ERRCLASS_1A_CALLER,
                 AG_DMA_NONE, 1, 0, 0, "invalid CUDA device_id");
    return AG_ERR_INVALID_ARG;
  }
  const int d = (int)cfg->device_id;
  if (g_process_cuda_fatal.load(std::memory_order_acquire) ||
      g_dev_budget[d].context_lost.load(std::memory_order_acquire)) {
    ag_err_write(out_err, err_valid, AG_ERR_CONTEXT_LOST, AG_ERRCLASS_3_CONTEXT_LOST,
                 AG_DMA_NONE, 1, 0, 0, "CUDA fatal/context_lost latch active");
    return AG_ERR_CONTEXT_LOST;
  }

  cudaDeviceProp prop;
  cudaError_t prop_ce = cudaGetDeviceProperties(&prop, d);
  if (prop_ce != cudaSuccess) {
    uint32_t cls = AG_ERRCLASS_2_ENGINE_POISONED;
    int32_t code = ag_classify_rt_probe_failure(d, prop_ce, &cls);
    ag_err_write(out_err, err_valid, code, cls,
                 AG_DMA_NONE, 1, (int32_t)prop_ce, 0, "cudaGetDeviceProperties failed");
    return code;
  }
  int32_t sm_arch = prop.major * 10 + prop.minor;
  if (sm_arch != 80 && sm_arch != 90) {
    ag_err_write(out_err, err_valid, AG_ERR_ARCH_UNSUPPORTED, AG_ERRCLASS_1A_CALLER,
                 AG_DMA_NONE, 1, 0, (uint64_t)sm_arch, "only sm_80 (A100) and sm_90a (H100) supported");
    return AG_ERR_ARCH_UNSUPPORTED;
  }
  const bool want_fp8 = (cfg->option_flags & AG_OPT_FP8_LINEAR) != 0u;
  if (want_fp8) {
    ag_err_write(out_err, err_valid, AG_ERR_UNSUPPORTED, AG_ERRCLASS_1A_CALLER,
                 AG_DMA_NONE, 1, 0, (uint64_t)cublasLtGetVersion(),
                 "FP8 linear projection pipeline is not enabled in this release (use FP16)");
    return AG_ERR_UNSUPPORTED;
  }

  /* Per-device single-counter atomic CAS quarantine budget admission (single-atomic cap latch) */
  const uint64_t need = trusted.total_slab_bytes + trusted.host_stage_bytes;
  const uint64_t total_mem = (uint64_t)prop.totalGlobalMem;
  uint64_t default_cap = ag_min_u64(total_mem, ag_max_u64(total_mem / 2ULL, need));
  uint64_t want_cap = (cfg->max_device_quarantine_bytes > 0ULL)
                          ? cfg->max_device_quarantine_bytes
                          : default_cap;
  uint64_t expected_cap = 0ULL;
  if (!g_dev_budget[d].cap_bytes.compare_exchange_strong(
          expected_cap, want_cap, std::memory_order_acq_rel, std::memory_order_acquire)) {
    if (cfg->max_device_quarantine_bytes > 0ULL && expected_cap != cfg->max_device_quarantine_bytes) {
      ag_err_write(out_err, err_valid, AG_ERR_INVALID_ARG, AG_ERRCLASS_1A_CALLER,
                   AG_DMA_NONE, 1, 0, 0, "conflicting nonzero max_device_quarantine_bytes on device");
      return AG_ERR_INVALID_ARG;
    }
  }
  const uint64_t cap = g_dev_budget[d].cap_bytes.load(std::memory_order_acquire);
  uint64_t cur = g_dev_budget[d].admitted_or_retained_bytes.load(std::memory_order_acquire);
  while (true) {
    if (cur > cap || need > cap - cur) {
      char mbuf[128];
      std::snprintf(mbuf, sizeof(mbuf), "quarantine/concurrency budget exhausted (need=%llu cap=%llu)",
                    (unsigned long long)need, (unsigned long long)cap);
      uint64_t qflag = g_dev_budget[d].quarantined_bytes.load(std::memory_order_relaxed) > 0ULL ? 1ULL : 0ULL;
      ag_err_write(out_err, err_valid, AG_ERR_QUARANTINE_EXHAUSTED, AG_ERRCLASS_1A_CALLER,
                   AG_DMA_NONE, 1, 0, qflag, mbuf);
      return AG_ERR_QUARANTINE_EXHAUSTED;
    }
    if (g_dev_budget[d].admitted_or_retained_bytes.compare_exchange_weak(
            cur, cur + need, std::memory_order_acq_rel)) {
      break;
    }
  }

  /* Initialize engine custody record immediately after CAS reservation (nothrow) */
  AgEngine* eng = new (std::nothrow) AgEngine{};
  if (eng == nullptr) {
    g_dev_budget[d].admitted_or_retained_bytes.fetch_sub(need, std::memory_order_acq_rel);
    ag_err_write(out_err, err_valid, AG_ERR_CUDA, AG_ERRCLASS_2_ENGINE_POISONED,
                 AG_DMA_NONE, 1, 0, 0, "host allocation failed for AgEngine");
    return AG_ERR_CUDA;
  }
  eng->cfg = *cfg;
  eng->plan = trusted;
  eng->effective_burst_k = ag_effective_burst_k(cfg->burst_k);
  eng->sm_arch = sm_arch;
  eng->sm_count = prop.multiProcessorCount;
  eng->fp8_active = false;
  eng->reserved_bytes = need;
  eng->reservation_held = true;
  eng->dma_state.store(AG_DMA_NONE, std::memory_order_release);

  auto latch_active = [&]() noexcept -> bool {
    return g_process_cuda_fatal.load(std::memory_order_acquire) ||
           g_dev_budget[d].context_lost.load(std::memory_order_acquire);
  };
  if (latch_active()) {
    uint32_t disp = ag_unwind_engine(eng, false);
    ag_err_write(out_err, err_valid, AG_ERR_CONTEXT_LOST, AG_ERRCLASS_3_CONTEXT_LOST,
                 disp, 1, 0, 0, "CUDA fatal/context_lost latch active before cuInit");
    return AG_ERR_CONTEXT_LOST;
  }

  CUresult cu_r = cuInit(0);
  if (cu_r == CUDA_SUCCESS && latch_active()) {
    uint32_t disp = ag_unwind_engine(eng, false);
    ag_err_write(out_err, err_valid, AG_ERR_CONTEXT_LOST, AG_ERRCLASS_3_CONTEXT_LOST,
                 disp, 1, 0, 0, "CUDA fatal/context_lost latch active before cuDeviceGet");
    return AG_ERR_CONTEXT_LOST;
  }
  if (cu_r == CUDA_SUCCESS) cu_r = cuDeviceGet(&eng->cu_dev, d);
  if (cu_r == CUDA_SUCCESS && latch_active()) {
    uint32_t disp = ag_unwind_engine(eng, false);
    ag_err_write(out_err, err_valid, AG_ERR_CONTEXT_LOST, AG_ERRCLASS_3_CONTEXT_LOST,
                 disp, 1, 0, 0, "CUDA fatal/context_lost latch active before cuDevicePrimaryCtxRetain");
    return AG_ERR_CONTEXT_LOST;
  }
  if (cu_r == CUDA_SUCCESS) cu_r = cuDevicePrimaryCtxRetain(&eng->primary_ctx, eng->cu_dev);
  if (cu_r != CUDA_SUCCESS) {
    uint32_t cls = AG_ERRCLASS_2_ENGINE_POISONED;
    int32_t code = ag_classify_cu_failure(d, cu_r, &cls);
    uint32_t disp = ag_unwind_engine(eng, false);
    if (disp == AG_DMA_UNPROVEN_QUARANTINE || latch_active()) {
      cls = AG_ERRCLASS_3_CONTEXT_LOST;
      code = AG_ERR_CONTEXT_LOST;
    }
    ag_err_write(out_err, err_valid, code, cls,
                 disp, 1, (int32_t)cu_r, 0, "cuDevicePrimaryCtxRetain failed");
    return code;
  }
  eng->primary_ctx_retained = true;

  if (latch_active()) {
    uint32_t disp = ag_unwind_engine(eng, false);
    ag_err_write(out_err, err_valid, AG_ERR_CONTEXT_LOST, AG_ERRCLASS_3_CONTEXT_LOST,
                 disp, 1, 0, 0, "CUDA fatal/context_lost latch active before cuCtxPushCurrent");
    return AG_ERR_CONTEXT_LOST;
  }

  AgCtxGuard guard(eng->primary_ctx);
  if (guard.enter_res != CUDA_SUCCESS) {
    uint32_t cls = AG_ERRCLASS_2_ENGINE_POISONED;
    int32_t code = ag_classify_cu_failure(d, guard.enter_res, &cls);
    uint32_t disp = ag_unwind_engine(eng, false);
    if (disp == AG_DMA_UNPROVEN_QUARANTINE || latch_active()) {
      cls = AG_ERRCLASS_3_CONTEXT_LOST;
      code = AG_ERR_CONTEXT_LOST;
    }
    ag_err_write(out_err, err_valid, code, cls,
                 disp, 0, (int32_t)guard.enter_res, 0, "cuCtxPushCurrent failed");
    return code;
  }

  auto fail_create = [&](int32_t code, cudaError_t ce, const char* msg) -> int32_t {
    uint32_t cls = (code == AG_ERR_UNSUPPORTED) ? AG_ERRCLASS_1A_CALLER : AG_ERRCLASS_2_ENGINE_POISONED;
    if (ce != cudaSuccess) code = ag_classify_cuda_failure(eng, ce, true, &cls);
    uint32_t disp = ag_unwind_engine(eng, true);
    if (disp == AG_DMA_UNPROVEN_QUARANTINE || latch_active()) {
      cls = AG_ERRCLASS_3_CONTEXT_LOST;
      code = AG_ERR_CONTEXT_LOST;
    }
    CUresult pop_r = guard.exit_now();
    if (pop_r != CUDA_SUCCESS) {
      if (ag_cu_is_process_fatal(pop_r)) {
        g_process_cuda_fatal.store(true, std::memory_order_release);
      } else if (!g_process_cuda_fatal.load(std::memory_order_acquire)) {
        g_dev_budget[d].context_lost.store(true, std::memory_order_release);
      }
      cls = AG_ERRCLASS_3_CONTEXT_LOST;
      code = AG_ERR_CONTEXT_LOST;
    }
    if (latch_active()) {
      cls = AG_ERRCLASS_3_CONTEXT_LOST;
      code = AG_ERR_CONTEXT_LOST;
    }
    ag_err_write(out_err, err_valid, code, cls, disp, guard.restored ? 1u : 0u,
                 (int32_t)ce, 0, msg);
    return code;
  };

  if (latch_active()) {
    return fail_create(AG_ERR_CONTEXT_LOST, cudaSuccess, "CUDA fatal/context_lost latch active after cuCtxPushCurrent");
  }
  cudaError_t pre_ce = cudaGetLastError(); /* Clear unrelated non-fatal error; never discard fatal CUDA error */
  if (ag_rt_is_process_fatal(pre_ce) || ag_rt_is_device_fatal(pre_ce)) {
    /* cudaGetLastError() is host-thread-scoped (unattributed to eng->cfg.device_id):
     * latch process-wide fail-closed so we never misattribute another GPU's fault. */
    g_process_cuda_fatal.store(true, std::memory_order_release);
    return fail_create(AG_ERR_CONTEXT_LOST, cudaSuccess, "pre-existing fatal CUDA error on thread");
  }
  if (latch_active()) {
    return fail_create(AG_ERR_CONTEXT_LOST, cudaSuccess, "CUDA fatal/context_lost latch active before cudaMalloc");
  }

  cudaError_t ce = cudaMalloc((void**)&eng->slab, (size_t)trusted.total_slab_bytes);
  if (ce != cudaSuccess) return fail_create(AG_ERR_CUDA, ce, "cudaMalloc A_slab failed");
  if (latch_active()) return fail_create(AG_ERR_CONTEXT_LOST, cudaSuccess, "CUDA fatal latch active before cudaHostAlloc");
  ce = cudaHostAlloc((void**)&eng->host_stage, (size_t)trusted.host_stage_bytes, cudaHostAllocDefault);
  if (ce != cudaSuccess) return fail_create(AG_ERR_CUDA, ce, "cudaHostAlloc A_host_stage failed");
  if (latch_active()) return fail_create(AG_ERR_CONTEXT_LOST, cudaSuccess, "CUDA fatal latch active before cudaStreamCreateWithFlags");
  ce = cudaStreamCreateWithFlags(&eng->stream, cudaStreamNonBlocking);
  if (ce != cudaSuccess) return fail_create(AG_ERR_CUDA, ce, "cudaStreamCreateWithFlags failed");
  if (latch_active()) return fail_create(AG_ERR_CONTEXT_LOST, cudaSuccess, "CUDA fatal latch active before cudaEventCreateWithFlags");
  ce = cudaEventCreateWithFlags(&eng->ev_sync, cudaEventDisableTiming);
  if (ce != cudaSuccess) return fail_create(AG_ERR_CUDA, ce, "cudaEventCreateWithFlags failed");
  if (latch_active()) return fail_create(AG_ERR_CONTEXT_LOST, cudaSuccess, "CUDA fatal latch active before cublasLtCreate");
  if (cublasLtCreate(&eng->lt_handle) != CUBLAS_STATUS_SUCCESS) {
    return fail_create(AG_ERR_CUDA, cudaSuccess, "cublasLtCreate failed");
  }

  ag_bind_weight_ptrs(eng->slab + trusted.weights_off, &eng->w);
  ag_bind_persist_ptrs(eng->slab + trusted.persist_off, &eng->p);

  if (latch_active()) return fail_create(AG_ERR_CONTEXT_LOST, cudaSuccess, "CUDA fatal latch active before kernel probe");
  cudaError_t probe_ce = cudaSuccess;
  if (!ag_probe_device_kernels(sm_arch, d, &probe_ce)) {
    if (latch_active()) {
      return fail_create(AG_ERR_CONTEXT_LOST, probe_ce, "CUDA fatal latch active during kernel probe");
    }
    if (probe_ce == cudaSuccess ||
        probe_ce == cudaErrorInvalidDeviceFunction ||
        probe_ce == cudaErrorNoKernelImageForDevice) {
      return fail_create(AG_ERR_UNSUPPORTED, cudaSuccess, "compatible kernel inventory probe failed");
    }
    return fail_create(AG_ERR_CUDA, probe_ce, "compatible kernel inventory probe CUDA failure");
  }
  if (latch_active()) return fail_create(AG_ERR_CONTEXT_LOST, cudaSuccess, "CUDA fatal latch active before plan cache build");
  rc = ag_plan_cache_build(eng, &eng->plan_cache);
  if (rc != AG_OK) return fail_create(rc, cudaSuccess, "cuBLASLt plan cache build failed");
  if (latch_active()) return fail_create(AG_ERR_CONTEXT_LOST, cudaSuccess, "CUDA fatal latch active before zero-init");

  /* Step 1: Zero-init 100% of A_slab and A_host_stage BEFORE any warmup launch (initcheck clean!) */
  std::memset(eng->host_stage, 0, (size_t)trusted.host_stage_bytes);
  eng->dma_state = AG_DMA_IN_FLIGHT;
  ce = cudaMemsetAsync(eng->slab, 0, (size_t)trusted.total_slab_bytes, eng->stream);
  if (ce != cudaSuccess) return fail_create(AG_ERR_CUDA, ce, "zero-init A_slab failed");
  ce = ag_init_mel_tables(eng);
  if (ce != cudaSuccess) return fail_create(AG_ERR_CUDA, ce, "init Mel tables failed");
  ag_init_f32_array_kernel<<<20, 256, 0, eng->stream>>>(eng->p.fp8_warmup_scales, 1.0f, 5120);
  if ((ce = cudaGetLastError()) != cudaSuccess) return fail_create(AG_ERR_CUDA, ce, "init FP8 warmup scales failed");

  /* Step 3a: Capture, recursively audit, instantiate, and warm decode CUDA Graphs BEFORE READY */
  {
    uint32_t buckets[7];
    int n_buckets = 0;
    const uint32_t bcands[6] = {1u, 2u, 4u, 8u, 16u, 32u};
    for (uint32_t c : bcands) if (c <= cfg->max_batch) buckets[n_buckets++] = c;
    bool has_max = false;
    for (int i = 0; i < n_buckets; ++i) if (buckets[i] == cfg->max_batch) has_max = true;
    if (!has_max) buckets[n_buckets++] = cfg->max_batch;
    uint32_t beams[2] = {1u, cfg->max_beams};
    int n_beams = (cfg->max_beams > 1u) ? 2 : 1;
    int32_t init_sp[8] = {1, 4, 4, 0, 0, 50, 1065353216, 0};
    ce = cudaMemcpyAsync(eng->p.d_step_params, init_sp, sizeof(init_sp), cudaMemcpyHostToDevice, eng->stream);
    if (ce != cudaSuccess) return fail_create(AG_ERR_CUDA, ce, "init d_step_params failed");
    if ((ce = cudaStreamSynchronize(eng->stream)) != cudaSuccess) return fail_create(AG_ERR_CUDA, ce, "pre-capture sync failed");
    eng->dma_state = AG_DMA_DRAINED;

    /* Precompute Hopper sm_90a FA3 TMA TensorMaps per batch bucket BEFORE READY */
    eng->num_fa3_tmaps = 0;
    if (eng->sm_arch >= 90) {
      const uint64_t B_max = (uint64_t)cfg->max_batch;
      uint8_t* enc_s = eng->slab + trusted.work_off + trusted.work_h0_bytes;
      enc_s += ag_align256(B_max * 1500ULL * 1280ULL * 2ULL) +
               ag_align256(B_max * 1500ULL * 5120ULL * 2ULL);
      half* enc_q = reinterpret_cast<half*>(enc_s);
      for (int bi = 0; bi < n_buckets; ++bi) {
        uint32_t bb = buckets[bi];
        half* enc_k = enc_q + (int64_t)bb * 20LL * 1500LL * 64LL;
        half* enc_v = enc_k + (int64_t)bb * 20LL * 1500LL * 64LL;
        const cuuint64_t gdim[3] = {64ULL, 1500ULL, (cuuint64_t)bb * 20ULL};
        const cuuint64_t gstr[2] = {64ULL * 2ULL, 1500ULL * 64ULL * 2ULL};
        const cuuint32_t bdim[3] = {64u, 128u, 1u};
        const cuuint32_t estr[3] = {1u, 1u, 1u};
        AgFa3TmapEntry te{};
        te.b_bucket = bb;
        if (cuTensorMapEncodeTiled(&te.tq, CU_TENSOR_MAP_DATA_TYPE_FLOAT16, 3, enc_q, gdim, gstr, bdim, estr,
                                   CU_TENSOR_MAP_INTERLEAVE_NONE, CU_TENSOR_MAP_SWIZZLE_128B,
                                   CU_TENSOR_MAP_L2_PROMOTION_L2_128B, CU_TENSOR_MAP_FLOAT_OOB_FILL_NONE) == CUDA_SUCCESS &&
            cuTensorMapEncodeTiled(&te.tk, CU_TENSOR_MAP_DATA_TYPE_FLOAT16, 3, enc_k, gdim, gstr, bdim, estr,
                                   CU_TENSOR_MAP_INTERLEAVE_NONE, CU_TENSOR_MAP_SWIZZLE_128B,
                                   CU_TENSOR_MAP_L2_PROMOTION_L2_128B, CU_TENSOR_MAP_FLOAT_OOB_FILL_NONE) == CUDA_SUCCESS &&
            cuTensorMapEncodeTiled(&te.tv, CU_TENSOR_MAP_DATA_TYPE_FLOAT16, 3, enc_v, gdim, gstr, bdim, estr,
                                   CU_TENSOR_MAP_INTERLEAVE_NONE, CU_TENSOR_MAP_SWIZZLE_128B,
                                   CU_TENSOR_MAP_L2_PROMOTION_L2_128B, CU_TENSOR_MAP_FLOAT_OOB_FILL_NONE) == CUDA_SUCCESS) {
          eng->fa3_tmaps[eng->num_fa3_tmaps++] = te;
        }
      }
    }

    for (int bki = 0; bki < n_buckets; ++bki) {
      uint32_t bb = buckets[bki];
      for (int bi = 0; bi < n_beams; ++bi) {
        uint32_t bm = beams[bi];
        if (bb * bm > AG_MAX_PLAN_ROWS || eng->num_graphs >= AG_MAX_GRAPH_BUCKETS) continue;
        ce = cudaStreamBeginCapture(eng->stream, cudaStreamCaptureModeThreadLocal);
        if (ce != cudaSuccess) return fail_create(AG_ERR_CUDA, ce, "cudaStreamBeginCapture failed");
        int32_t grc = ag_run_decoder_single_step(eng, bb, bm);
        cudaGraph_t g = nullptr;
        ce = cudaStreamEndCapture(eng->stream, &g);
        if (grc != AG_OK || ce != cudaSuccess || g == nullptr) {
          if (g) cudaGraphDestroy(g);
          return fail_create(grc != AG_OK ? grc : AG_ERR_CUDA, ce, "cudaStreamEndCapture failed");
        }
        if (!ag_audit_graph_recursive(g)) {
          cudaGraphDestroy(g);
          return fail_create(AG_ERR_UNSUPPORTED, cudaSuccess, "captured graph audit rejected node");
        }
        cudaGraphExec_t exec = nullptr;
        ce = cudaGraphInstantiate(&exec, g, nullptr, nullptr, 0);
        if (ce != cudaSuccess || exec == nullptr) {
          cudaGraphDestroy(g);
          return fail_create(AG_ERR_CUDA, ce, "cudaGraphInstantiate failed");
        }
        eng->graphs[eng->num_graphs++] = {bb, bm, g, exec};
      }
    }
  }

  /* Step 3b: Warm every distinct cached cuBLASLt plan over strictly non-overlapping bounds-checked views */
  half* dummy_a = reinterpret_cast<half*>(eng->slab + trusted.weights_off);
  uint8_t* work_base = eng->slab + trusted.work_off;
  void* ws = eng->slab + trusted.cublas_ws_off;
  float alpha = 1.0f, beta = 0.0f;
  for (const auto& e : eng->plan_cache->entries) {
    if (e.key.is_fp8) continue;
    uint64_t a_bytes = (uint64_t)e.key.k * (uint64_t)e.key.n * 2ULL;
    uint64_t b_bytes = (uint64_t)e.key.m * (uint64_t)e.key.k * 2ULL;
    uint64_t c_bytes = (uint64_t)e.key.m * (uint64_t)e.key.n * 2ULL;
    uint64_t c_off = ag_align256(b_bytes);
    if (a_bytes > trusted.weights_bytes || c_off > trusted.work_bytes ||
        c_bytes > trusted.work_bytes - c_off) {
      return fail_create(AG_ERR_BOUNDS, cudaSuccess, "cuBLASLt warmup operand exceeds slab bounds");
    }
    half* dummy_b = reinterpret_cast<half*>(work_base);
    half* dummy_c = reinterpret_cast<half*>(work_base + c_off);
    if (e.fused_bias) {
      const half* bp = dummy_a;
      cublasLtMatmulDescSetAttribute(e.op_desc, CUBLASLT_MATMUL_DESC_BIAS_POINTER, &bp, sizeof(bp));
    }
    eng->dma_state = AG_DMA_IN_FLIGHT;
    cublasStatus_t st = cublasLtMatmul(eng->lt_handle, e.op_desc, &alpha, dummy_a, e.a_desc,
                                       dummy_b, e.b_desc, &beta, dummy_c, e.c_desc, dummy_c, e.c_desc,
                                       &e.algo, ws, (size_t)AG_CUBLAS_WS_BYTES, eng->stream);
    if (st != CUBLAS_STATUS_SUCCESS) return fail_create(AG_ERR_CUDA, cudaSuccess, "cuBLASLt warmup failed");
  }
  for (int i = 0; i < eng->num_graphs; ++i) {
    eng->dma_state = AG_DMA_IN_FLIGHT;
    if ((ce = cudaGraphLaunch(eng->graphs[i].exec, eng->stream)) != cudaSuccess) {
      return fail_create(AG_ERR_CUDA, ce, "graph warmup launch failed");
    }
  }
  /* Warm pinned H2D, snprintf, Mel kernels, and beam finalize BEFORE READY (zero post-READY lazy allocs) */
  {
    char warm_buf[64];
    (void)std::snprintf(warm_buf, sizeof(warm_buf), "model.encoder.layers.%d.%s", 0, "warm");
    eng->dma_state = AG_DMA_IN_FLIGHT;
    ce = cudaMemcpyAsync(eng->slab + trusted.weights_off, eng->host_stage + AG_ST_IO_OFF,
                         AG_ST_IO_CHUNK, cudaMemcpyHostToDevice, eng->stream);
    if (ce != cudaSuccess) return fail_create(AG_ERR_CUDA, ce, "pinned H2D warmup failed");
    uint8_t* wk = eng->slab + trusted.work_off;
    uint8_t* ms = wk + trusted.work_h0_bytes + trusted.work_h1_bytes;
    float* w_pcm = reinterpret_cast<float*>(ms);
    float* w_mx = reinterpret_cast<float*>(ms + ag_align256((uint64_t)eng->cfg.max_batch * 480000ULL * 4ULL));
    float* w_lm = reinterpret_cast<float*>(
        ms + ag_align256((uint64_t)eng->cfg.max_batch * 480000ULL * 4ULL) +
        ag_align256((uint64_t)eng->cfg.max_batch * 400ULL * 4ULL) +
        ag_align256(ag_min_u64((uint64_t)eng->cfg.max_batch, 8ULL) * 3000ULL * 201ULL * 4ULL));
    ce = cudaMemsetAsync(w_pcm, 0, 400 * 4, eng->stream);
    if (ce != cudaSuccess) return fail_create(AG_ERR_CUDA, ce, "mel warmup memset failed");
    ag_init_f32_array_kernel<<<1, 32, 0, eng->stream>>>(w_mx, -1.0e30f, 1);
    ag_stft_mel_log10_kernel<<<1, 256, 0, eng->stream>>>(
        w_pcm, eng->p.hann_win, eng->p.dft_cos, eng->p.dft_sin, eng->p.mel_fb,
        w_lm, w_mx, eng->p.d_item_fault, 400LL, 0LL, 1, 0, 0, 1, 0);
    ag_mel_norm_f16_kernel<<<1, 256, 0, eng->stream>>>(
        w_lm, w_mx, 0.0f, false, reinterpret_cast<half*>(eng->slab + trusted.work_h0_off), 1, 1, 0);
    ag_beam_finalize_kernel<<<1, 1, 0, eng->stream>>>(
        eng->p.fin_tokens, eng->p.fin_lens, eng->p.fin_scores, eng->p.fin_count,
        eng->p.beam_tokens[0], eng->p.beam_tokens[1],
        eng->p.beam_scores[0], eng->p.beam_scores[1],
        eng->p.beam_buf_idx, eng->p.d_gen_step,
        eng->p.d_out_tokens, eng->p.d_out_lens, eng->p.d_out_scores, 1, 1, 1.0f);
    if ((ce = cudaGetLastError()) != cudaSuccess) return fail_create(AG_ERR_CUDA, ce, "finalize warmup failed");
  }
  if ((ce = cudaStreamSynchronize(eng->stream)) != cudaSuccess) {
    return fail_create(AG_ERR_CUDA, ce, "warmup drain failed");
  }
  eng->dma_state = AG_DMA_DRAINED;

  /* Step 3c: Reset-to-ready device-resident state -> MUST mark IN_FLIGHT and drain BEFORE audit! */
  eng->dma_state = AG_DMA_IN_FLIGHT;
  ce = cudaMemsetAsync(eng->p.d_item_fault, 0, 32 * 4, eng->stream);
  if (ce == cudaSuccess) ce = cudaMemsetAsync(eng->p.d_row_live, 0, 160 * 4, eng->stream);
  if (ce == cudaSuccess) ce = cudaMemsetAsync(eng->p.d_active_items, 0, 16, eng->stream);
  if (ce != cudaSuccess) return fail_create(AG_ERR_CUDA, ce, "reset-to-ready enqueue failed");
  if ((ce = cudaStreamSynchronize(eng->stream)) != cudaSuccess) {
    return fail_create(AG_ERR_CUDA, ce, "post-reset drain failed");
  }
  eng->dma_state = AG_DMA_DRAINED;

  /* Step 4: Final host-only recursive graph audit (zero device enqueues) */
  for (int i = 0; i < eng->num_graphs; ++i) {
    if (!ag_audit_graph_recursive(eng->graphs[i].graph)) {
      return fail_create(AG_ERR_UNSUPPORTED, cudaSuccess, "captured graph audit rejected node");
    }
  }

  CUresult pop_r = guard.exit_now();
  if (pop_r != CUDA_SUCCESS || latch_active()) {
    if (pop_r != CUDA_SUCCESS) {
      if (ag_cu_is_process_fatal(pop_r)) {
        g_process_cuda_fatal.store(true, std::memory_order_release);
      } else if (!g_process_cuda_fatal.load(std::memory_order_acquire)) {
        g_dev_budget[d].context_lost.store(true, std::memory_order_release);
      }
    }
    uint32_t disp = ag_unwind_engine(eng, false);
    ag_err_write(out_err, err_valid, AG_ERR_CONTEXT_LOST, AG_ERRCLASS_3_CONTEXT_LOST,
                 disp, guard.restored ? 1u : 0u, (int32_t)pop_r, 0,
                 "cuCtxPopCurrent failed or fatal CUDA latch tripped at create exit");
    return AG_ERR_CONTEXT_LOST;
  }

  *out_eng = eng;
  return AG_OK;
}

extern "C" int32_t ag_engine_destroy(AgEngine* eng, AgError* out_err) {
  AgByteRange r_err{};
  bool ok_err = (out_err == nullptr) || ag_range_make(out_err, sizeof(AgError), &r_err);
  if (!ok_err) return AG_ERR_BOUNDS;
  if (eng == nullptr) {
    ag_err_write(out_err, out_err != nullptr, AG_ERR_INVALID_ARG, AG_ERRCLASS_1A_CALLER,
                 AG_DMA_NONE, 1, 0, 0, "null engine");
    return AG_ERR_INVALID_ARG;
  }
  bool expected = false;
  if (!eng->busy.compare_exchange_strong(expected, true, std::memory_order_acq_rel)) {
    ag_err_write(out_err, out_err != nullptr, AG_ERR_BUSY, AG_ERRCLASS_1A_CALLER,
                 eng->dma_state, 1, 0, 0, "engine busy during destroy");
    return AG_ERR_BUSY;
  }
  const int d = (eng->cfg.device_id < AG_MAX_DEVICES) ? (int)eng->cfg.device_id : 0;
  AgCtxGuard guard(eng->primary_ctx);
  bool ctx_ok = (guard.enter_res == CUDA_SUCCESS);
  uint32_t enter_cls = AG_ERRCLASS_NONE;
  if (!ctx_ok) (void)ag_classify_cu_failure(d, guard.enter_res, &enter_cls);
  uint32_t disp = ag_unwind_engine(eng, ctx_ok);
  CUresult pop_r = guard.exit_now();
  if (pop_r != CUDA_SUCCESS) {
    if (ag_cu_is_process_fatal(pop_r)) g_process_cuda_fatal.store(true, std::memory_order_release);
    g_dev_budget[d].context_lost.store(true, std::memory_order_release);
  }
  if (disp == AG_DMA_UNPROVEN_QUARANTINE || pop_r != CUDA_SUCCESS ||
      enter_cls == AG_ERRCLASS_3_CONTEXT_LOST) {
    int32_t raw_r = (pop_r != CUDA_SUCCESS) ? (int32_t)pop_r : (int32_t)guard.enter_res;
    ag_err_write(out_err, out_err != nullptr, AG_ERR_CONTEXT_LOST, AG_ERRCLASS_3_CONTEXT_LOST,
                 disp, guard.restored ? 1u : 0u, raw_r, 0,
                 "destroy quarantined unproven DMA resources or lost CUDA context");
    return AG_ERR_CONTEXT_LOST;
  }
  return AG_OK;
}

extern "C" int32_t ag_engine_load_model(AgEngine* eng, const AgModelLoadReq* req,
                                        AgError* out_err) {
  AgByteRange r_req{}, r_err{}, r_path{}, r_sup{};
  bool ok_req = (req != nullptr) && ag_range_make(req, sizeof(AgModelLoadReq), &r_req);
  bool ok_err = (out_err == nullptr) || ag_range_make(out_err, sizeof(AgError), &r_err);
  if (!ok_req || !ok_err) return AG_ERR_BOUNDS;
  bool ok_path = ag_range_make(req->safetensors_path_utf8.ptr, req->safetensors_path_utf8.bytes, &r_path);
  bool ok_sup = ag_range_make(req->suppress_token_ids_i32.ptr, req->suppress_token_ids_i32.bytes, &r_sup);
  bool ok_spans = ok_path && ok_sup;
  bool err_valid = (out_err != nullptr) && ag_ranges_disjoint(r_err, r_req) &&
                   (!ok_path || ag_ranges_disjoint(r_err, r_path)) &&
                   (!ok_sup || ag_ranges_disjoint(r_err, r_sup));
  if (out_err != nullptr && !err_valid) return AG_ERR_INVALID_ARG;
  if (!ok_spans || (req->suppress_token_ids_i32.bytes % 4ULL) != 0ULL) {
    ag_err_write(out_err, err_valid, AG_ERR_BOUNDS, AG_ERRCLASS_1A_CALLER,
                 AG_DMA_NONE, 1, 0, 0, "invalid path or suppress span");
    return AG_ERR_BOUNDS;
  }
  if (eng == nullptr || req->abi_version != AG_ABI_VERSION ||
      req->reserved0 != 0u || req->reserved1 != 0u ||
      (req->load_flags & ~AG_LOAD_LEGAL_MASK) != 0u) {
    ag_err_write(out_err, err_valid, AG_ERR_INVALID_ARG, AG_ERRCLASS_1A_CALLER,
                 AG_DMA_NONE, 1, 0, 0, "invalid AgModelLoadReq");
    return AG_ERR_INVALID_ARG;
  }
  const int d = (int)eng->cfg.device_id;
  bool expected = false;
  if (!eng->busy.compare_exchange_strong(expected, true, std::memory_order_acq_rel)) {
    ag_err_write(out_err, err_valid, AG_ERR_BUSY, AG_ERRCLASS_1A_CALLER,
                 eng->dma_state.load(std::memory_order_acquire), 1, 0, 0, "engine busy");
    return AG_ERR_BUSY;
  }
  if (g_process_cuda_fatal.load(std::memory_order_acquire) ||
      g_dev_budget[d].context_lost.load(std::memory_order_acquire)) {
    uint32_t ds = eng->dma_state.load(std::memory_order_acquire);
    eng->busy.store(false, std::memory_order_release);
    ag_err_write(out_err, err_valid, AG_ERR_CONTEXT_LOST, AG_ERRCLASS_3_CONTEXT_LOST,
                 ds, 1, 0, 0, "CUDA context lost");
    return AG_ERR_CONTEXT_LOST;
  }
  if (eng->poisoned.load(std::memory_order_acquire)) {
    uint32_t ds = eng->dma_state.load(std::memory_order_acquire);
    eng->busy.store(false, std::memory_order_release);
    ag_err_write(out_err, err_valid, AG_ERR_POISONED, AG_ERRCLASS_2_ENGINE_POISONED,
                 ds, 1, 0, 0, "engine poisoned");
    return AG_ERR_POISONED;
  }

  /* Transactional reload: invalidate loaded/verified flags BEFORE touching weights slab */
  eng->loaded.store(false, std::memory_order_release);
  eng->c_weights_verified = false;

  AgCtxGuard guard(eng->primary_ctx);
  int32_t rc = AG_OK;
  uint32_t err_cls = AG_ERRCLASS_NONE;
  cudaError_t ce = cudaSuccess;
  if (guard.enter_res != CUDA_SUCCESS) {
    eng->poisoned.store(true, std::memory_order_release);
    rc = ag_classify_cu_failure(d, guard.enter_res, &err_cls);
    uint32_t dma_snap = eng->dma_state.load(std::memory_order_acquire);
    eng->busy.store(false, std::memory_order_release);
    ag_err_write(out_err, err_valid, rc, err_cls,
                 dma_snap, 0, (int32_t)guard.enter_res, 0, "cuCtxPushCurrent failed");
    return rc;
  }
  (void)cudaGetLastError();

  bool c_ver = false;
  cudaError_t load_ce = cudaSuccess;
  rc = ag_load_safetensors_streaming(eng, req, &c_ver, &load_ce);
  if (rc == AG_ERR_CUDA) {
    ce = (load_ce != cudaSuccess) ? load_ce : cudaGetLastError();
    rc = ag_classify_cuda_failure(eng, ce, true, &err_cls);
  } else if (rc != AG_OK) {
    err_cls = AG_ERRCLASS_1A_CALLER;
  } else {
    /* Build 51968-bit suppress bitmask into A_host_stage and copy to A_persist */
    uint32_t* mask = reinterpret_cast<uint32_t*>(eng->host_stage);
    std::memset(mask, 0, 1624 * 4u);
    size_t n_sup = (size_t)(req->suppress_token_ids_i32.bytes / 4ULL);
    for (size_t i = 0; i < n_sup; ++i) {
      int32_t tid = 0;
      std::memcpy(&tid, reinterpret_cast<const uint8_t*>(req->suppress_token_ids_i32.ptr) + i * 4, 4);
      if (tid >= 0 && tid < 51866) mask[tid >> 5] |= (1u << (tid & 31));
    }
    eng->dma_state.store(AG_DMA_IN_FLIGHT, std::memory_order_release);
    ce = cudaMemcpyAsync(eng->p.suppress_mask, mask, 1624 * 4u, cudaMemcpyHostToDevice, eng->stream);
    if (ce == cudaSuccess) ce = cudaStreamSynchronize(eng->stream);
    if (ce != cudaSuccess) {
      rc = ag_classify_cuda_failure(eng, ce, true, &err_cls);
    } else {
      eng->dma_state.store(AG_DMA_DRAINED, std::memory_order_release);
      eng->c_weights_verified = c_ver;
      eng->model_gen += 1ULL;
      eng->loaded.store(true, std::memory_order_release);
    }
  }
  uint32_t dma_snap = eng->dma_state.load(std::memory_order_acquire);
  CUresult pop_r = guard.exit_now();
  if (pop_r != CUDA_SUCCESS) {
    eng->loaded.store(false, std::memory_order_release);
    eng->c_weights_verified = false;
    if (ag_cu_is_process_fatal(pop_r)) g_process_cuda_fatal.store(true, std::memory_order_release);
    g_dev_budget[d].context_lost.store(true, std::memory_order_release);
  }
  eng->busy.store(false, std::memory_order_release);
  if (pop_r != CUDA_SUCCESS) {
    ag_err_write(out_err, err_valid, AG_ERR_CONTEXT_LOST, AG_ERRCLASS_3_CONTEXT_LOST,
                 dma_snap, 0, (int32_t)pop_r, 0, "cuCtxPopCurrent failed");
    return AG_ERR_CONTEXT_LOST;
  }
  if (rc != AG_OK) {
    ag_err_write(out_err, err_valid, rc, err_cls, dma_snap, 1, (int32_t)ce, 0, "model load failed");
  }
  return rc;
}

extern "C" int32_t ag_engine_mel_global_max(AgEngine* eng, const AgMelPassReq* req,
                                            float* out_m_global, AgError* out_err) {
  AgByteRange r_req{}, r_out{}, r_err{}, r_pcm{};
  if (!req || !out_m_global || !ag_range_make(req, sizeof(AgMelPassReq), &r_req) ||
      !ag_range_make(out_m_global, sizeof(float), &r_out) ||
      (out_err != nullptr && !ag_range_make(out_err, sizeof(AgError), &r_err))) {
    return AG_ERR_BOUNDS;
  }
  bool ok_pcm = ag_range_make(req->pcm_f32.ptr, req->pcm_f32.bytes, &r_pcm);
  bool err_valid = (out_err != nullptr) && ag_ranges_disjoint(r_err, r_req) &&
                   ag_ranges_disjoint(r_err, r_out) && (!ok_pcm || ag_ranges_disjoint(r_err, r_pcm));
  if (out_err != nullptr && !err_valid) return AG_ERR_INVALID_ARG;
  if (!ok_pcm) {
    ag_err_write(out_err, err_valid, AG_ERR_BOUNDS, AG_ERRCLASS_1A_CALLER, AG_DMA_NONE, 1, 0, 0, "invalid pcm span");
    return AG_ERR_BOUNDS;
  }
  if (!ag_ranges_disjoint(r_out, r_req) || !ag_ranges_disjoint(r_out, r_pcm)) {
    ag_err_write(out_err, err_valid, AG_ERR_INVALID_ARG, AG_ERRCLASS_1A_CALLER, AG_DMA_NONE, 1, 0, 0, "out_m_global overlaps req or pcm");
    return AG_ERR_INVALID_ARG;
  }
  if (!eng || req->abi_version != AG_ABI_VERSION || req->flags != 0u || req->reserved0 != 0ULL) {
    ag_err_write(out_err, err_valid, AG_ERR_INVALID_ARG, AG_ERRCLASS_1A_CALLER, AG_DMA_NONE, 1, 0, 0, "invalid AgMelPassReq");
    return AG_ERR_INVALID_ARG;
  }
  /* R5-06: strictly require total_samples >= 201 for 200-sample single reflection */
  if (req->total_samples < AG_WHISPER_MIN_LONGFORM_SAMPLES ||
      req->total_samples > (uint64_t)(INT64_MAX / 2) ||
      (req->chunk_sample_origin % 160ULL) != 0ULL ||
      req->chunk_samples == 0u || req->chunk_samples > 480000u ||
      req->chunk_sample_origin > req->total_samples ||
      (uint64_t)req->chunk_samples > req->total_samples - req->chunk_sample_origin) {
    ag_err_write(out_err, err_valid, AG_ERR_INVALID_ARG, AG_ERRCLASS_1A_CALLER, AG_DMA_NONE, 1, 0, 0, "invalid Pass 1 chunk bounds");
    return AG_ERR_INVALID_ARG;
  }
  const uint64_t chunk_end = req->chunk_sample_origin + (uint64_t)req->chunk_samples;
  if (chunk_end < req->total_samples && (req->chunk_samples < 160u || (req->chunk_samples % 160u) != 0u)) {
    ag_err_write(out_err, err_valid, AG_ERR_INVALID_ARG, AG_ERRCLASS_1A_CALLER, AG_DMA_NONE, 1, 0, 0, "non-final chunk not hop-aligned");
    return AG_ERR_INVALID_ARG;
  }
  const uint32_t want_lh = (uint32_t)ag_min_u64(200ULL, req->chunk_sample_origin);
  const uint32_t want_rh = (uint32_t)ag_min_u64(200ULL, req->total_samples - chunk_end);
  const uint64_t want_bytes = ((uint64_t)want_lh + (uint64_t)req->chunk_samples + (uint64_t)want_rh) * 4ULL;
  if (req->left_halo_samples != want_lh || req->right_halo_samples != want_rh ||
      req->pcm_f32.bytes != want_bytes) {
    ag_err_write(out_err, err_valid, AG_ERR_BOUNDS, AG_ERRCLASS_1A_CALLER, AG_DMA_NONE, 1, 0, 0, "Pass 1 halo/span mismatch");
    return AG_ERR_BOUNDS;
  }

  const int d = (int)eng->cfg.device_id;
  bool expected = false;
  if (!eng->busy.compare_exchange_strong(expected, true, std::memory_order_acq_rel)) {
    ag_err_write(out_err, err_valid, AG_ERR_BUSY, AG_ERRCLASS_1A_CALLER, eng->dma_state.load(std::memory_order_acquire), 1, 0, 0, "engine busy");
    return AG_ERR_BUSY;
  }
  if (g_process_cuda_fatal.load(std::memory_order_acquire) || g_dev_budget[d].context_lost.load(std::memory_order_acquire)) {
    uint32_t ds = eng->dma_state.load(std::memory_order_acquire);
    eng->busy.store(false, std::memory_order_release);
    ag_err_write(out_err, err_valid, AG_ERR_CONTEXT_LOST, AG_ERRCLASS_3_CONTEXT_LOST, ds, 1, 0, 0, "context lost");
    return AG_ERR_CONTEXT_LOST;
  }
  if (eng->poisoned.load(std::memory_order_acquire)) {
    uint32_t ds = eng->dma_state.load(std::memory_order_acquire);
    eng->busy.store(false, std::memory_order_release);
    ag_err_write(out_err, err_valid, AG_ERR_POISONED, AG_ERRCLASS_2_ENGINE_POISONED, ds, 1, 0, 0, "engine poisoned");
    return AG_ERR_POISONED;
  }

  /* Owned half-open frames [origin/160, chunk_end/160) */
  const uint64_t f0 = req->chunk_sample_origin / 160ULL;
  const uint64_t f1 = chunk_end / 160ULL;
  if (f1 <= f0) {
    eng->busy.store(false, std::memory_order_release);
    *out_m_global = req->running_m_max_in;
    return AG_OK;
  }

  AgCtxGuard guard(eng->primary_ctx);
  int32_t rc = AG_OK;
  uint32_t err_cls = AG_ERRCLASS_NONE;
  cudaError_t ce = cudaSuccess;
  float result_m = req->running_m_max_in;
  if (guard.enter_res != CUDA_SUCCESS) {
    eng->poisoned.store(true, std::memory_order_release);
    rc = ag_classify_cu_failure(d, guard.enter_res, &err_cls);
    uint32_t dma_snap = eng->dma_state.load(std::memory_order_acquire);
    eng->busy.store(false, std::memory_order_release);
    ag_err_write(out_err, err_valid, rc, err_cls,
                 dma_snap, 0, (int32_t)guard.enter_res, 0, "cuCtxPushCurrent failed");
    return rc;
  } else {
    (void)cudaGetLastError();
    std::memcpy(eng->host_stage, req->pcm_f32.ptr, (size_t)want_bytes);
    float* d_pcm = reinterpret_cast<float*>(eng->slab + eng->plan.work_off +
                                            eng->plan.work_h0_bytes + eng->plan.work_h1_bytes);
    eng->dma_state = AG_DMA_IN_FLIGHT;
    ce = cudaMemcpyAsync(d_pcm, eng->host_stage, (size_t)want_bytes, cudaMemcpyHostToDevice, eng->stream);
    if (ce == cudaSuccess) ce = cudaMemsetAsync(eng->p.d_item_fault, 0, 4, eng->stream);
    if (ce == cudaSuccess) {
      ag_init_f32_array_kernel<<<1, 32, 0, eng->stream>>>(eng->p.d_m_max_tmp, req->running_m_max_in, 1);
      dim3 g((int)(f1 - f0), 1);
      ag_stft_mel_log10_kernel<<<g, 256, 0, eng->stream>>>(
          d_pcm, eng->p.hann_win, eng->p.dft_cos, eng->p.dft_sin, eng->p.mel_fb,
          nullptr, eng->p.d_m_max_tmp, eng->p.d_item_fault,
          (int64_t)req->total_samples, (int64_t)req->chunk_sample_origin,
          (int32_t)req->left_halo_samples, 0, (int32_t)(f1 - f0), 0, 1);
      ce = cudaGetLastError();
      if (ce == cudaSuccess) ce = cudaMemcpyAsync(eng->host_stage, eng->p.d_m_max_tmp, 4, cudaMemcpyDeviceToHost, eng->stream);
      if (ce == cudaSuccess) ce = cudaMemcpyAsync(eng->host_stage + 4, eng->p.d_item_fault, 4, cudaMemcpyDeviceToHost, eng->stream);
      if (ce == cudaSuccess) ce = cudaStreamSynchronize(eng->stream);
    }
    if (ce != cudaSuccess) {
      rc = ag_classify_cuda_failure(eng, ce, true, &err_cls);
    } else {
      eng->dma_state = AG_DMA_DRAINED;
      int32_t fault = 0;
      std::memcpy(&result_m, eng->host_stage, 4);
      std::memcpy(&fault, eng->host_stage + 4, 4);
      if (fault != 0 || !std::isfinite(result_m)) {
        rc = AG_ERR_NONFINITE;
        err_cls = AG_ERRCLASS_1B_NONFINITE;
      }
    }
  }
  uint32_t dma_snap = eng->dma_state.load(std::memory_order_acquire);
  CUresult pop_r = guard.exit_now();
  if (pop_r != CUDA_SUCCESS) {
    if (ag_cu_is_process_fatal(pop_r)) g_process_cuda_fatal.store(true, std::memory_order_release);
    g_dev_budget[d].context_lost.store(true, std::memory_order_release);
  }
  eng->busy.store(false, std::memory_order_release);
  if (pop_r != CUDA_SUCCESS) {
    ag_err_write(out_err, err_valid, AG_ERR_CONTEXT_LOST, AG_ERRCLASS_3_CONTEXT_LOST,
                 dma_snap, 0, (int32_t)pop_r, 0, "cuCtxPopCurrent failed");
    return AG_ERR_CONTEXT_LOST;
  }
  if (rc == AG_OK) *out_m_global = result_m;
  else ag_err_write(out_err, err_valid, rc, err_cls, dma_snap, 1, (int32_t)ce, 0, "Pass 1 mel global max failed");
  return rc;
}

extern "C" int32_t ag_engine_transcribe(AgEngine* eng, const AgTranscribeReq* req,
                                        AgTranscribeOut* out, AgError* out_err) {
  /* 1. Strict address-range & full struct+payload pairwise disjointness validation BEFORE any write */
  AgByteRange r_req{}, r_out{}, r_err{}, r_pcm{}, r_plens{}, r_prm{};
  AgByteRange r_tok{}, r_tlen{}, r_rst{}, r_sc{};
  if (!req || !out || !ag_range_make(req, sizeof(AgTranscribeReq), &r_req) ||
      !ag_range_make(out, sizeof(AgTranscribeOut), &r_out) ||
      (out_err != nullptr && !ag_range_make(out_err, sizeof(AgError), &r_err))) {
    return AG_ERR_BOUNDS;
  }
  bool sp_ok[7] = {
      ag_range_make(req->pcm_f32.ptr, req->pcm_f32.bytes, &r_pcm),
      ag_range_make(req->pcm_sample_lens_u32.ptr, req->pcm_sample_lens_u32.bytes, &r_plens),
      ag_range_make(req->prompt_tokens_i32.ptr, req->prompt_tokens_i32.bytes, &r_prm),
      ag_range_make(out->token_ids_i32.ptr, out->token_ids_i32.bytes, &r_tok),
      ag_range_make(out->token_lens_u32.ptr, out->token_lens_u32.bytes, &r_tlen),
      ag_range_make(out->row_status_i32.ptr, out->row_status_i32.bytes, &r_rst),
      ag_range_make(out->seq_scores_f32.ptr, out->seq_scores_f32.bytes, &r_sc)
  };
  bool ok_spans = sp_ok[0] && sp_ok[1] && sp_ok[2] && sp_ok[3] && sp_ok[4] && sp_ok[5] && sp_ok[6];
  bool err_valid = (out_err != nullptr) &&
                   ag_ranges_disjoint(r_err, r_req) && ag_ranges_disjoint(r_err, r_out);
  if (err_valid) {
    const AgByteRange others[7] = {r_pcm, r_plens, r_prm, r_tok, r_tlen, r_rst, r_sc};
    for (int i = 0; i < 7; ++i) {
      if (sp_ok[i] && !ag_ranges_disjoint(r_err, others[i])) { err_valid = false; break; }
    }
  }
  if (out_err != nullptr && !err_valid) return AG_ERR_INVALID_ARG;
  if (!ok_spans) {
    ag_err_write(out_err, err_valid, AG_ERR_BOUNDS, AG_ERRCLASS_1A_CALLER, AG_DMA_NONE, 1, 0, 0, "span address wrap/null mismatch");
    return AG_ERR_BOUNDS;
  }
  const AgByteRange wr_ranges[6] = {r_out, r_tok, r_tlen, r_rst, r_sc, r_err};
  const AgByteRange rd_ranges[4] = {r_req, r_pcm, r_plens, r_prm};
  if (!ag_check_all_disjoint(wr_ranges, out_err ? 6 : 5, rd_ranges, 4)) {
    ag_err_write(out_err, err_valid, AG_ERR_INVALID_ARG, AG_ERRCLASS_1A_CALLER, AG_DMA_NONE, 1, 0, 0, "writable output overlaps input or other output");
    return AG_ERR_INVALID_ARG;
  }
  if (!eng || req->abi_version != AG_ABI_VERSION || out->abi_version != AG_ABI_VERSION ||
      req->reserved0 != 0u || (req->decode_flags & ~AG_DEC_LEGAL_MASK) != 0u ||
      req->early_stopping_mode > 2u || req->max_initial_timestamp_index > 1500u ||
      !std::isfinite(req->length_penalty)) {
    ag_err_write(out_err, err_valid, AG_ERR_INVALID_ARG, AG_ERRCLASS_1A_CALLER, AG_DMA_NONE, 1, 0, 0, "invalid AgTranscribeReq fields");
    return AG_ERR_INVALID_ARG;
  }
  const bool is_lf = (req->decode_flags & AG_REQ_LONGFORM_WINDOW) != 0u;
  const uint32_t B_real = req->batch_size;
  if (B_real < 1u || B_real > eng->cfg.max_batch || (is_lf && B_real != 1u) ||
      req->beam_size < 1u || req->beam_size > eng->cfg.max_beams ||
      (uint64_t)B_real * (uint64_t)req->beam_size > AG_MAX_PLAN_ROWS ||
      req->prompt_len < 1u || req->prompt_len > eng->cfg.max_prompt_tokens ||
      req->max_new_tokens < 1u || req->max_new_tokens > eng->cfg.max_new_tokens ||
      req->prompt_len + req->max_new_tokens > 448u) {
    ag_err_write(out_err, err_valid, AG_ERR_INVALID_ARG, AG_ERRCLASS_1A_CALLER, AG_DMA_NONE, 1, 0, 0, "batch/beam/length out of bounds");
    return AG_ERR_INVALID_ARG;
  }
  if (req->prompt_tokens_i32.bytes != (uint64_t)B_real * req->prompt_len * 4ULL ||
      out->token_ids_i32.bytes < (uint64_t)B_real * req->max_new_tokens * 4ULL ||
      out->token_lens_u32.bytes < (uint64_t)B_real * 4ULL ||
      out->row_status_i32.bytes < (uint64_t)B_real * 4ULL ||
      (out->seq_scores_f32.bytes != 0ULL && out->seq_scores_f32.bytes < (uint64_t)B_real * 4ULL)) {
    ag_err_write(out_err, err_valid, AG_ERR_BOUNDS, AG_ERRCLASS_1A_CALLER, AG_DMA_NONE, 1, 0, 0, "span capacity mismatch");
    return AG_ERR_BOUNDS;
  }

  uint32_t item_lens[32] = {0};
  uint64_t lf_seek_frames = 3000ULL;
  if (is_lf) {
    if (req->pcm_sample_lens_u32.ptr != nullptr || req->pcm_sample_lens_u32.bytes != 0ULL ||
        !std::isfinite(req->m_global) || req->total_samples < AG_WHISPER_MIN_LONGFORM_SAMPLES ||
        req->total_samples > (uint64_t)(INT64_MAX / 2)) {
      ag_err_write(out_err, err_valid, AG_ERR_INVALID_ARG, AG_ERRCLASS_1A_CALLER, AG_DMA_NONE, 1, 0, 0, "invalid longform Pass 2 args");
      return AG_ERR_INVALID_ARG;
    }
    const uint64_t T_total = req->total_samples / 160ULL;
    if (req->seek_frame >= T_total) {
      ag_err_write(out_err, err_valid, AG_ERR_INVALID_ARG, AG_ERRCLASS_1A_CALLER, AG_DMA_NONE, 1, 0, 0, "seek_frame >= T_total");
      return AG_ERR_INVALID_ARG;
    }
    lf_seek_frames = ag_min_u64(3000ULL, T_total - req->seek_frame);
    const uint64_t orig = req->seek_frame * 160ULL;
    const uint32_t want_cs = (uint32_t)ag_min_u64(480000ULL, req->total_samples - orig);
    const uint32_t want_lh = (uint32_t)ag_min_u64(200ULL, orig);
    const uint32_t want_rh = (uint32_t)ag_min_u64(200ULL, req->total_samples - (orig + want_cs));
    const uint64_t want_bytes = ((uint64_t)want_lh + want_cs + want_rh) * 4ULL;
    if (req->chunk_samples != want_cs || req->left_halo_samples != want_lh ||
        req->right_halo_samples != want_rh || req->pcm_f32.bytes != want_bytes) {
      ag_err_write(out_err, err_valid, AG_ERR_BOUNDS, AG_ERRCLASS_1A_CALLER, AG_DMA_NONE, 1, 0, 0, "Pass 2 halo/span mismatch");
      return AG_ERR_BOUNDS;
    }
  } else {
    if (req->pcm_sample_lens_u32.bytes != (uint64_t)B_real * 4ULL) {
      ag_err_write(out_err, err_valid, AG_ERR_BOUNDS, AG_ERRCLASS_1A_CALLER, AG_DMA_NONE, 1, 0, 0, "pcm_sample_lens size mismatch");
      return AG_ERR_BOUNDS;
    }
    std::memcpy(item_lens, req->pcm_sample_lens_u32.ptr, (size_t)B_real * 4u);
    uint64_t sum_s = 0ULL;
    for (uint32_t b = 0; b < B_real; ++b) {
      if (item_lens[b] < 1u || item_lens[b] > 480000u) {
        ag_err_write(out_err, err_valid, AG_ERR_INVALID_ARG, AG_ERRCLASS_1A_CALLER, AG_DMA_NONE, 1, 0, 0, "item sample len out of [1,480000]");
        return AG_ERR_INVALID_ARG;
      }
      sum_s += item_lens[b];
    }
    if (req->pcm_f32.bytes != sum_s * 4ULL) {
      ag_err_write(out_err, err_valid, AG_ERR_BOUNDS, AG_ERRCLASS_1A_CALLER, AG_DMA_NONE, 1, 0, 0, "packed pcm_f32 bytes mismatch");
      return AG_ERR_BOUNDS;
    }
  }
  /* Validate prompt token IDs using byte-safe memcpy */
  for (uint64_t i = 0; i < (uint64_t)B_real * req->prompt_len; ++i) {
    int32_t tid = 0;
    std::memcpy(&tid, reinterpret_cast<const uint8_t*>(req->prompt_tokens_i32.ptr) + i * 4, 4);
    if (tid < 0 || tid >= 51866) {
      ag_err_write(out_err, err_valid, AG_ERR_INVALID_ARG, AG_ERRCLASS_1A_CALLER, AG_DMA_NONE, 1, 0, 0, "prompt token out of range");
      return AG_ERR_INVALID_ARG;
    }
  }

  /* 2. Acquire busy FIRST, then check Class 3, Class 2, and loaded under exclusion */
  const int d = (int)eng->cfg.device_id;
  bool expected = false;
  if (!eng->busy.compare_exchange_strong(expected, true, std::memory_order_acq_rel)) {
    ag_err_write(out_err, err_valid, AG_ERR_BUSY, AG_ERRCLASS_1A_CALLER, eng->dma_state.load(std::memory_order_acquire), 1, 0, 0, "engine busy");
    return AG_ERR_BUSY;
  }
  if (g_process_cuda_fatal.load(std::memory_order_acquire) || g_dev_budget[d].context_lost.load(std::memory_order_acquire)) {
    uint32_t ds = eng->dma_state.load(std::memory_order_acquire);
    eng->busy.store(false, std::memory_order_release);
    ag_err_write(out_err, err_valid, AG_ERR_CONTEXT_LOST, AG_ERRCLASS_3_CONTEXT_LOST, ds, 1, 0, 0, "CUDA context lost");
    return AG_ERR_CONTEXT_LOST;
  }
  if (eng->poisoned.load(std::memory_order_acquire)) {
    uint32_t ds = eng->dma_state.load(std::memory_order_acquire);
    eng->busy.store(false, std::memory_order_release);
    ag_err_write(out_err, err_valid, AG_ERR_POISONED, AG_ERRCLASS_2_ENGINE_POISONED, ds, 1, 0, 0, "engine poisoned");
    return AG_ERR_POISONED;
  }
  if (!eng->loaded.load(std::memory_order_acquire)) {
    uint32_t ds = eng->dma_state.load(std::memory_order_acquire);
    eng->busy.store(false, std::memory_order_release);
    ag_err_write(out_err, err_valid, AG_ERR_NOT_LOADED, AG_ERRCLASS_1A_CALLER, ds, 1, 0, 0, "model not loaded");
    return AG_ERR_NOT_LOADED;
  }

  AgCtxGuard guard(eng->primary_ctx);
  int32_t rc = AG_OK;
  if (guard.enter_res != CUDA_SUCCESS) {
    eng->poisoned.store(true, std::memory_order_release);
    uint32_t cls = AG_ERRCLASS_2_ENGINE_POISONED;
    rc = ag_classify_cu_failure(d, guard.enter_res, &cls);
    uint32_t dma_snap = eng->dma_state.load(std::memory_order_acquire);
    eng->busy.store(false, std::memory_order_release);
    ag_err_write(out_err, err_valid, rc, cls, dma_snap, 0, (int32_t)guard.enter_res, 0, "cuCtxPushCurrent failed");
    return rc;
  }
  (void)cudaGetLastError();

  const uint32_t B_bucket = ag_batch_bucket_for(B_real, eng->cfg.max_batch);
  const uint32_t S_bucket = ag_pfx_bucket_for(req->prompt_len);
  const uint32_t beam = req->beam_size;
  const uint32_t R_phys = B_bucket * beam;

  /* 3. Phase 1: Audio Frontend -> H0 [B, 128, 3000] */
  uint8_t* wk = eng->slab + eng->plan.work_off;
  half* H0 = reinterpret_cast<half*>(eng->slab + eng->plan.work_h0_off);
  uint8_t* mel_s = wk + eng->plan.work_h0_bytes + eng->plan.work_h1_bytes;
  float* d_pcm = reinterpret_cast<float*>(mel_s);
  mel_s += ag_align256((uint64_t)eng->cfg.max_batch * 480000ULL * 4ULL) +
           ag_align256((uint64_t)eng->cfg.max_batch * 400ULL * 4ULL) +
           ag_align256(ag_min_u64((uint64_t)eng->cfg.max_batch, 8ULL) * 3000ULL * 201ULL * 4ULL);
  float* d_log_mel = reinterpret_cast<float*>(mel_s);

  eng->dma_state = AG_DMA_IN_FLIGHT;
  cudaError_t ce = cudaMemsetAsync(eng->p.d_item_fault, 0, 32 * 4, eng->stream);
  if (ce == cudaSuccess && is_lf) {
    std::memcpy(eng->host_stage, req->pcm_f32.ptr, (size_t)req->pcm_f32.bytes);
    ce = cudaMemcpyAsync(d_pcm, eng->host_stage, (size_t)req->pcm_f32.bytes, cudaMemcpyHostToDevice, eng->stream);
    if (ce == cudaSuccess) {
      ag_init_f32_array_kernel<<<1, 32, 0, eng->stream>>>(eng->p.d_m_max_tmp, -1.0e30f, 1);
      dim3 g((int)lf_seek_frames, 1);
      ag_stft_mel_log10_kernel<<<g, 256, 0, eng->stream>>>(
          d_pcm, eng->p.hann_win, eng->p.dft_cos, eng->p.dft_sin, eng->p.mel_fb,
          d_log_mel, eng->p.d_m_max_tmp, eng->p.d_item_fault,
          (int64_t)req->total_samples, (int64_t)(req->seek_frame * 160ULL),
          (int32_t)req->left_halo_samples, 0, (int32_t)lf_seek_frames, 0, (int32_t)lf_seek_frames);
      int64_t tot = 128LL * 3000LL;
      ag_mel_norm_f16_kernel<<<(int)((tot + 255) / 256), 256, 0, eng->stream>>>(
          d_log_mel, nullptr, req->m_global, true, H0, 0, 1, (int32_t)lf_seek_frames);
    }
  } else if (ce == cudaSuccess) {
    /* Right-zero-pad each item to 480,000 samples in d_pcm, then microbatch STFT/Mel */
    ce = cudaMemsetAsync(d_pcm, 0, (size_t)B_bucket * 480000ULL * 4ULL, eng->stream);
    uint64_t src_off = 0ULL;
    for (uint32_t b = 0; b < B_real && ce == cudaSuccess; ++b) {
      size_t nb = (size_t)item_lens[b] * 4u;
      std::memcpy(eng->host_stage, reinterpret_cast<const uint8_t*>(req->pcm_f32.ptr) + src_off, nb);
      ce = cudaMemcpyAsync(d_pcm + (int64_t)b * 480000LL, eng->host_stage, nb, cudaMemcpyHostToDevice, eng->stream);
      if (ce == cudaSuccess) ce = cudaStreamSynchronize(eng->stream);
      src_off += nb;
    }
    for (uint32_t base = 0; base < B_real && ce == cudaSuccess; base += 8u) {
      uint32_t mb = (B_real - base < 8u) ? (B_real - base) : 8u;
      ag_init_f32_array_kernel<<<1, 32, 0, eng->stream>>>(eng->p.d_m_max_tmp, -1.0e30f, (int)mb);
      dim3 g(3000, (int)mb);
      ag_stft_mel_log10_kernel<<<g, 256, 0, eng->stream>>>(
          d_pcm + (int64_t)base * 480000LL, eng->p.hann_win, eng->p.dft_cos, eng->p.dft_sin,
          eng->p.mel_fb, d_log_mel, eng->p.d_m_max_tmp, eng->p.d_item_fault,
          480000LL, 0LL, 0, 480000, 3000, (int32_t)base, 3000);
      int64_t tot = (int64_t)mb * 128LL * 3000LL;
      ag_mel_norm_f16_kernel<<<(int)((tot + 255) / 256), 256, 0, eng->stream>>>(
          d_log_mel, eng->p.d_m_max_tmp, 0.0f, false, H0, (int32_t)base, (int32_t)mb, 3000);
    }
  }

  /* 4. Phase 2-4: Encoder + Cross-KV */
  if (ce == cudaSuccess) rc = ag_run_encoder_and_cross_kv(eng, B_real, B_bucket);

  /* 5. Init decode state & Phase 5: Decoder Prefill (lane 0 only live at gstep == 0!) */
  if (ce == cudaSuccess && rc == AG_OK) {
    int32_t h_live[160] = {0};
    for (uint32_t b = 0; b < B_real; ++b) h_live[b * beam + 0u] = 1;
    int32_t h_act = (int32_t)B_real;
    int32_t h_pos = (int32_t)(req->prompt_len - 1u);
    int32_t h_zero = 0;
    int32_t lp_bits = 0;
    std::memcpy(&lp_bits, &req->length_penalty, 4);
    int32_t h_sp[8] = {(int32_t)B_real, (int32_t)req->prompt_len, (int32_t)req->max_new_tokens,
                       (int32_t)req->decode_flags, (int32_t)req->early_stopping_mode,
                       (int32_t)req->max_initial_timestamp_index, lp_bits, 0};
    eng->dma_state = AG_DMA_IN_FLIGHT;
    ce = cudaMemcpyAsync(eng->p.d_step_params, h_sp, sizeof(h_sp), cudaMemcpyHostToDevice, eng->stream);
    if (ce == cudaSuccess) ce = cudaMemcpyAsync(eng->p.d_row_live, h_live, R_phys * 4u, cudaMemcpyHostToDevice, eng->stream);
    if (ce == cudaSuccess) ce = cudaMemcpyAsync(eng->p.d_active_items, &h_act, 4, cudaMemcpyHostToDevice, eng->stream);
    if (ce == cudaSuccess) ce = cudaMemcpyAsync(eng->p.d_cur_pos, &h_pos, 4, cudaMemcpyHostToDevice, eng->stream);
    if (ce == cudaSuccess) ce = cudaMemcpyAsync(eng->p.d_gen_step, &h_zero, 4, cudaMemcpyHostToDevice, eng->stream);
    if (ce == cudaSuccess) ce = cudaMemcpyAsync(eng->p.beam_buf_idx, &h_zero, 4, cudaMemcpyHostToDevice, eng->stream);
    if (ce == cudaSuccess) ce = cudaMemsetAsync(eng->p.d_out_lens, 0, 32 * 4, eng->stream);
    if (ce == cudaSuccess) ce = cudaMemsetAsync(eng->p.d_out_scores, 0, 32 * 4, eng->stream);
    if (ce == cudaSuccess) ce = cudaMemsetAsync(eng->p.beam_scores[0], 0, 32 * 8 * 4, eng->stream);
    if (ce == cudaSuccess) {
      ag_init_f32_array_kernel<<<1, 256, 0, eng->stream>>>(eng->p.beam_scores[1], -1.0e30f, 32 * 8);
      ce = cudaGetLastError();
    }
    if (ce == cudaSuccess) ce = cudaMemsetAsync(eng->p.beam_ts_state[0], 0, 32 * 8 * 16, eng->stream);
    if (ce == cudaSuccess) ce = cudaMemsetAsync(eng->p.fin_count, 0, 32 * 4, eng->stream);

    /* Strictly disjoint from long-form Pass 2 PCM DMA in host_stage[0..pcm_bytes) */
    int32_t* d_prm = eng->p.beam_tokens[1];
    uint8_t* prm_stage = eng->host_stage + (is_lf ? ag_align256(req->pcm_f32.bytes) : 0ULL);
    std::memcpy(prm_stage, req->prompt_tokens_i32.ptr, (size_t)req->prompt_tokens_i32.bytes);
    if (ce == cudaSuccess) ce = cudaMemcpyAsync(d_prm, prm_stage, (size_t)req->prompt_tokens_i32.bytes, cudaMemcpyHostToDevice, eng->stream);
    if (ce == cudaSuccess) {
      rc = ag_run_decoder_prefill(eng, d_prm, B_real, B_bucket, beam, req->prompt_len, S_bucket);
    }
  }

  /* 6. Phase 6: K-Step Burst Autoregressive Decode Loop via Pre-Captured CUDA Graph */
  if (ce == cudaSuccess && rc == AG_OK) {
    cudaGraphExec_t graph_exec = nullptr;
    for (int i = 0; i < eng->num_graphs; ++i) {
      if (eng->graphs[i].b_bucket == B_bucket && eng->graphs[i].beam_size == beam) {
        graph_exec = eng->graphs[i].exec;
        break;
      }
    }
    uint32_t done_steps = 1u;
    const uint32_t K = eng->effective_burst_k;
    while (done_steps < req->max_new_tokens && rc == AG_OK && ce == cudaSuccess) {
      uint32_t burst = (req->max_new_tokens - done_steps < K) ? (req->max_new_tokens - done_steps) : K;
      for (uint32_t s = 0; s < burst && rc == AG_OK && ce == cudaSuccess; ++s) {
        if (graph_exec != nullptr) {
          eng->dma_state = AG_DMA_IN_FLIGHT;
          ce = cudaGraphLaunch(graph_exec, eng->stream);
        } else {
          rc = ag_run_decoder_single_step(eng, B_bucket, beam);
        }
      }
      done_steps += burst;
      if (rc == AG_OK && ce == cudaSuccess) {
        eng->dma_state = AG_DMA_IN_FLIGHT;
        ce = cudaMemcpyAsync(eng->host_stage, eng->p.d_active_items, 4, cudaMemcpyDeviceToHost, eng->stream);
        if (ce == cudaSuccess) ce = cudaStreamSynchronize(eng->stream);
        if (ce == cudaSuccess) {
          eng->dma_state = AG_DMA_DRAINED;
          int32_t act = 0;
          std::memcpy(&act, eng->host_stage, 4);
          if (act <= 0) break;
        }
      }
    }
    if (rc == AG_OK && ce == cudaSuccess && beam > 1u) {
      eng->dma_state = AG_DMA_IN_FLIGHT;
      ag_beam_finalize_kernel<<<(int)B_real, 1, 0, eng->stream>>>(
          eng->p.fin_tokens, eng->p.fin_lens, eng->p.fin_scores, eng->p.fin_count,
          eng->p.beam_tokens[0], eng->p.beam_tokens[1], eng->p.beam_scores[0], eng->p.beam_scores[1],
          eng->p.beam_buf_idx, eng->p.d_gen_step, eng->p.d_out_tokens, eng->p.d_out_lens,
          eng->p.d_out_scores, (int32_t)B_real, (int32_t)beam, req->length_penalty);
      ce = cudaGetLastError();
    }
  }

  /* 7. Final drain -> restore caller context FIRST -> Atomic Output Commit */
  if (ce == cudaSuccess && rc == AG_OK) {
    eng->dma_state = AG_DMA_IN_FLIGHT;
    ce = cudaMemcpyAsync(eng->host_stage, eng->p.d_item_fault, B_real * 4u, cudaMemcpyDeviceToHost, eng->stream);
    if (ce == cudaSuccess) ce = cudaMemcpyAsync(eng->host_stage + 256, eng->p.d_out_lens, B_real * 4u, cudaMemcpyDeviceToHost, eng->stream);
    if (ce == cudaSuccess) ce = cudaMemcpyAsync(eng->host_stage + 512, eng->p.d_out_scores, B_real * 4u, cudaMemcpyDeviceToHost, eng->stream);
    if (ce == cudaSuccess) ce = cudaMemcpyAsync(eng->host_stage + 1024, eng->p.d_out_tokens, (size_t)B_real * 448u * 4u, cudaMemcpyDeviceToHost, eng->stream);
    if (ce == cudaSuccess) ce = cudaStreamSynchronize(eng->stream);
  }
  uint32_t err_cls = AG_ERRCLASS_NONE;
  if (ce != cudaSuccess || rc == AG_ERR_CUDA) {
    cudaError_t raw_ce = (ce != cudaSuccess) ? ce : cudaGetLastError();
    ce = raw_ce;
    rc = ag_classify_cuda_failure(eng, raw_ce, true, &err_cls);
  } else if (rc != AG_OK) {
    err_cls = AG_ERRCLASS_1A_CALLER;
  } else {
    eng->dma_state = AG_DMA_DRAINED;
  }

  const uint32_t dma_snap = eng->dma_state.load(std::memory_order_acquire);
  const uint32_t out_flags_snap = (eng->c_weights_verified ? AG_OUT_C_WEIGHTS_AND_SUPPRESS_VERIFIED : 0u);
  const uint64_t mgen_snap = eng->model_gen;
  CUresult pop_r = guard.exit_now();
  if (pop_r != CUDA_SUCCESS) {
    if (ag_cu_is_process_fatal(pop_r)) g_process_cuda_fatal.store(true, std::memory_order_release);
    g_dev_budget[d].context_lost.store(true, std::memory_order_release);
    for (uint32_t b = 0; b < B_real; ++b) {
      int32_t rstat = AG_ROW_ERR_INTERNAL;
      uint32_t zlen = 0u;
      std::memcpy(reinterpret_cast<uint8_t*>(out->row_status_i32.ptr) + b * 4u, &rstat, 4);
      std::memcpy(reinterpret_cast<uint8_t*>(out->token_lens_u32.ptr) + b * 4u, &zlen, 4);
    }
    eng->busy.store(false, std::memory_order_release);
    ag_err_write(out_err, err_valid, AG_ERR_CONTEXT_LOST, AG_ERRCLASS_3_CONTEXT_LOST, dma_snap, 0, (int32_t)pop_r, 0, "cuCtxPopCurrent failed");
    return AG_ERR_CONTEXT_LOST;
  }

  if (rc == AG_OK) {
    int32_t h_faults[32] = {0}, h_lens[32] = {0};
    float h_scores[32] = {0};
    std::memcpy(h_faults, eng->host_stage, B_real * 4u);
    std::memcpy(h_lens, eng->host_stage + 256, B_real * 4u);
    std::memcpy(h_scores, eng->host_stage + 512, B_real * 4u);
    bool any_fault = false;
    for (uint32_t b = 0; b < B_real; ++b) {
      int32_t rstat = h_faults[b] ? AG_ROW_FAULT_NONFINITE : AG_ROW_OK;
      uint32_t tlen = h_faults[b] ? 0u : (uint32_t)(h_lens[b] < 0 ? 0 : (h_lens[b] > (int32_t)req->max_new_tokens ? (int32_t)req->max_new_tokens : h_lens[b]));
      if (h_faults[b]) any_fault = true;
      std::memcpy(reinterpret_cast<uint8_t*>(out->row_status_i32.ptr) + b * 4u, &rstat, 4);
      std::memcpy(reinterpret_cast<uint8_t*>(out->token_lens_u32.ptr) + b * 4u, &tlen, 4);
      if (tlen > 0u) {
        std::memcpy(reinterpret_cast<uint8_t*>(out->token_ids_i32.ptr) + (size_t)b * req->max_new_tokens * 4u,
                    eng->host_stage + 1024 + (size_t)b * 448u * 4u, (size_t)tlen * 4u);
      }
      if (out->seq_scores_f32.bytes >= (uint64_t)B_real * 4ULL) {
        float sc = h_faults[b] ? 0.0f : h_scores[b];
        std::memcpy(reinterpret_cast<uint8_t*>(out->seq_scores_f32.ptr) + b * 4u, &sc, 4);
      }
    }
    out->out_flags = out_flags_snap;
    out->model_gen_used = mgen_snap;
    if (any_fault) { rc = AG_ERR_NONFINITE; err_cls = AG_ERRCLASS_1B_NONFINITE; }
  }
  eng->busy.store(false, std::memory_order_release);
  if (rc != AG_OK) {
    ag_err_write(out_err, err_valid, rc, err_cls, dma_snap, 1, (int32_t)ce, 0,
                 rc == AG_ERR_NONFINITE ? "one or more batch items encountered nonfinite values" : "transcribe failed");
  }
  return rc;
}

#ifdef AG_ENABLE_BENCH_HOOKS
extern "C" int32_t ag_engine_transcribe_features_bench(
    AgEngine* eng, const AgFeatureBenchReq* req, AgTranscribeOut* out,
    AgError* out_err) {
  AgByteRange r_req{}, r_out{}, r_err{}, r_feat{}, r_prm{}, r_tok{}, r_tlen{}, r_rst{}, r_sc{};
  if (!req || !out || !ag_range_make(req, sizeof(AgFeatureBenchReq), &r_req) ||
      !ag_range_make(out, sizeof(AgTranscribeOut), &r_out) ||
      (out_err && !ag_range_make(out_err, sizeof(AgError), &r_err))) return AG_ERR_BOUNDS;
  bool sp_ok[6] = {
      ag_range_make(req->features_f16.ptr, req->features_f16.bytes, &r_feat),
      ag_range_make(req->prompt_tokens_i32.ptr, req->prompt_tokens_i32.bytes, &r_prm),
      ag_range_make(out->token_ids_i32.ptr, out->token_ids_i32.bytes, &r_tok),
      ag_range_make(out->token_lens_u32.ptr, out->token_lens_u32.bytes, &r_tlen),
      ag_range_make(out->row_status_i32.ptr, out->row_status_i32.bytes, &r_rst),
      ag_range_make(out->seq_scores_f32.ptr, out->seq_scores_f32.bytes, &r_sc)
  };
  bool ok_spans = sp_ok[0] && sp_ok[1] && sp_ok[2] && sp_ok[3] && sp_ok[4] && sp_ok[5];
  bool err_valid = (out_err != nullptr) &&
                   ag_ranges_disjoint(r_err, r_req) && ag_ranges_disjoint(r_err, r_out);
  if (err_valid) {
    const AgByteRange others[6] = {r_feat, r_prm, r_tok, r_tlen, r_rst, r_sc};
    for (int i = 0; i < 6; ++i) {
      if (sp_ok[i] && !ag_ranges_disjoint(r_err, others[i])) { err_valid = false; break; }
    }
  }
  if (out_err && !err_valid) return AG_ERR_INVALID_ARG;
  if (!ok_spans) {
    ag_err_write(out_err, err_valid, AG_ERR_BOUNDS, AG_ERRCLASS_1A_CALLER, AG_DMA_NONE, 1, 0, 0, "feature bench span invalid");
    return AG_ERR_BOUNDS;
  }
  const AgByteRange wr[6] = {r_out, r_tok, r_tlen, r_rst, r_sc, r_err};
  const AgByteRange rd[3] = {r_req, r_feat, r_prm};
  if (!ag_check_all_disjoint(wr, out_err ? 6 : 5, rd, 3)) {
    ag_err_write(out_err, err_valid, AG_ERR_INVALID_ARG, AG_ERRCLASS_1A_CALLER, AG_DMA_NONE, 1, 0, 0, "feature bench alias");
    return AG_ERR_INVALID_ARG;
  }
  if (!eng || req->abi_version != AG_ABI_VERSION || out->abi_version != AG_ABI_VERSION ||
      req->reserved0 != 0u || req->reserved1 != 0ULL ||
      (req->decode_flags & ~(AG_DEC_LEGAL_MASK & ~AG_REQ_LONGFORM_WINDOW)) != 0u ||
      req->early_stopping_mode > 2u || req->max_initial_timestamp_index > 1500u ||
      !std::isfinite(req->length_penalty) ||
      req->batch_size < 1u || req->batch_size > eng->cfg.max_batch ||
      req->beam_size < 1u || req->beam_size > eng->cfg.max_beams ||
      (uint64_t)req->batch_size * (uint64_t)req->beam_size > AG_MAX_PLAN_ROWS ||
      req->prompt_len < 1u || req->prompt_len > eng->cfg.max_prompt_tokens ||
      req->max_new_tokens < 1u || req->max_new_tokens > eng->cfg.max_new_tokens ||
      req->prompt_len + req->max_new_tokens > 448u) {
    ag_err_write(out_err, err_valid, AG_ERR_INVALID_ARG, AG_ERRCLASS_1A_CALLER, AG_DMA_NONE, 1, 0, 0, "invalid AgFeatureBenchReq");
    return AG_ERR_INVALID_ARG;
  }
  const uint32_t B_real = req->batch_size;
  const uint64_t feat_bytes = (uint64_t)B_real * 128ULL * 3000ULL * 2ULL;
  if (req->features_f16.bytes != feat_bytes ||
      req->prompt_tokens_i32.bytes != (uint64_t)B_real * req->prompt_len * 4ULL ||
      out->token_ids_i32.bytes < (uint64_t)B_real * req->max_new_tokens * 4ULL ||
      out->token_lens_u32.bytes < (uint64_t)B_real * 4ULL ||
      out->row_status_i32.bytes < (uint64_t)B_real * 4ULL ||
      (out->seq_scores_f32.bytes != 0ULL && out->seq_scores_f32.bytes < (uint64_t)B_real * 4ULL)) {
    ag_err_write(out_err, err_valid, AG_ERR_BOUNDS, AG_ERRCLASS_1A_CALLER, AG_DMA_NONE, 1, 0, 0, "feature bench span capacity mismatch");
    return AG_ERR_BOUNDS;
  }
  for (uint64_t i = 0; i < (uint64_t)B_real * req->prompt_len; ++i) {
    int32_t tid = 0;
    std::memcpy(&tid, reinterpret_cast<const uint8_t*>(req->prompt_tokens_i32.ptr) + i * 4, 4);
    if (tid < 0 || tid >= 51866) {
      ag_err_write(out_err, err_valid, AG_ERR_INVALID_ARG, AG_ERRCLASS_1A_CALLER, AG_DMA_NONE, 1, 0, 0, "prompt token out of range");
      return AG_ERR_INVALID_ARG;
    }
  }
  const int d = (int)eng->cfg.device_id;
  bool expected = false;
  if (!eng->busy.compare_exchange_strong(expected, true, std::memory_order_acq_rel)) {
    ag_err_write(out_err, err_valid, AG_ERR_BUSY, AG_ERRCLASS_1A_CALLER, eng->dma_state.load(std::memory_order_acquire), 1, 0, 0, "engine busy");
    return AG_ERR_BUSY;
  }
  if (g_process_cuda_fatal.load(std::memory_order_acquire) || g_dev_budget[d].context_lost.load(std::memory_order_acquire)) {
    uint32_t ds = eng->dma_state.load(std::memory_order_acquire);
    eng->busy.store(false, std::memory_order_release);
    ag_err_write(out_err, err_valid, AG_ERR_CONTEXT_LOST, AG_ERRCLASS_3_CONTEXT_LOST, ds, 1, 0, 0, "CUDA context lost");
    return AG_ERR_CONTEXT_LOST;
  }
  if (eng->poisoned.load(std::memory_order_acquire)) {
    uint32_t ds = eng->dma_state.load(std::memory_order_acquire);
    eng->busy.store(false, std::memory_order_release);
    ag_err_write(out_err, err_valid, AG_ERR_POISONED, AG_ERRCLASS_2_ENGINE_POISONED, ds, 1, 0, 0, "engine poisoned");
    return AG_ERR_POISONED;
  }
  if (!eng->loaded.load(std::memory_order_acquire)) {
    uint32_t ds = eng->dma_state.load(std::memory_order_acquire);
    eng->busy.store(false, std::memory_order_release);
    ag_err_write(out_err, err_valid, AG_ERR_NOT_LOADED, AG_ERRCLASS_1A_CALLER, ds, 1, 0, 0, "model not loaded");
    return AG_ERR_NOT_LOADED;
  }
  AgCtxGuard guard(eng->primary_ctx);
  int32_t rc = AG_OK;
  uint32_t err_cls = AG_ERRCLASS_NONE;
  cudaError_t ce = cudaSuccess;
  if (guard.enter_res != CUDA_SUCCESS) {
    eng->poisoned.store(true, std::memory_order_release);
    rc = ag_classify_cu_failure(d, guard.enter_res, &err_cls);
    uint32_t dma_snap = eng->dma_state.load(std::memory_order_acquire);
    eng->busy.store(false, std::memory_order_release);
    ag_err_write(out_err, err_valid, rc, err_cls, dma_snap, 0, (int32_t)guard.enter_res, 0, "cuCtxPushCurrent failed");
    return rc;
  }
  (void)cudaGetLastError();
  const uint32_t B_bucket = ag_batch_bucket_for(B_real, eng->cfg.max_batch);
  const uint32_t S_bucket = ag_pfx_bucket_for(req->prompt_len);
  const uint32_t beam = req->beam_size;
  const uint32_t R_phys = B_bucket * beam;
  half* H0 = reinterpret_cast<half*>(eng->slab + eng->plan.work_h0_off);
  eng->dma_state = AG_DMA_IN_FLIGHT;
  ce = cudaMemsetAsync(eng->p.d_item_fault, 0, 32 * 4, eng->stream);
  if (ce == cudaSuccess) {
    std::memcpy(eng->host_stage, req->features_f16.ptr, (size_t)feat_bytes);
    ce = cudaMemcpyAsync(H0, eng->host_stage, (size_t)feat_bytes, cudaMemcpyHostToDevice, eng->stream);
  }
  if (ce == cudaSuccess) rc = ag_run_encoder_and_cross_kv(eng, B_real, B_bucket);
  if (ce == cudaSuccess && rc == AG_OK) {
    int32_t h_live[160] = {0};
    for (uint32_t b = 0; b < B_real; ++b) h_live[b * beam + 0u] = 1;
    int32_t h_act = (int32_t)B_real, h_pos = (int32_t)(req->prompt_len - 1u), h_zero = 0, lp_bits = 0;
    std::memcpy(&lp_bits, &req->length_penalty, 4);
    int32_t h_sp[8] = {(int32_t)B_real, (int32_t)req->prompt_len, (int32_t)req->max_new_tokens,
                       (int32_t)req->decode_flags, (int32_t)req->early_stopping_mode,
                       (int32_t)req->max_initial_timestamp_index, lp_bits, 0};
    eng->dma_state = AG_DMA_IN_FLIGHT;
    ce = cudaMemcpyAsync(eng->p.d_step_params, h_sp, sizeof(h_sp), cudaMemcpyHostToDevice, eng->stream);
    if (ce == cudaSuccess) ce = cudaMemcpyAsync(eng->p.d_row_live, h_live, R_phys * 4u, cudaMemcpyHostToDevice, eng->stream);
    if (ce == cudaSuccess) ce = cudaMemcpyAsync(eng->p.d_active_items, &h_act, 4, cudaMemcpyHostToDevice, eng->stream);
    if (ce == cudaSuccess) ce = cudaMemcpyAsync(eng->p.d_cur_pos, &h_pos, 4, cudaMemcpyHostToDevice, eng->stream);
    if (ce == cudaSuccess) ce = cudaMemcpyAsync(eng->p.d_gen_step, &h_zero, 4, cudaMemcpyHostToDevice, eng->stream);
    if (ce == cudaSuccess) ce = cudaMemcpyAsync(eng->p.beam_buf_idx, &h_zero, 4, cudaMemcpyHostToDevice, eng->stream);
    if (ce == cudaSuccess) ce = cudaMemsetAsync(eng->p.d_out_lens, 0, 32 * 4, eng->stream);
    if (ce == cudaSuccess) ce = cudaMemsetAsync(eng->p.d_out_scores, 0, 32 * 4, eng->stream);
    if (ce == cudaSuccess) ce = cudaMemsetAsync(eng->p.beam_scores[0], 0, 32 * 8 * 4, eng->stream);
    if (ce == cudaSuccess) {
      ag_init_f32_array_kernel<<<1, 256, 0, eng->stream>>>(eng->p.beam_scores[1], -1.0e30f, 32 * 8);
      ce = cudaGetLastError();
    }
    if (ce == cudaSuccess) ce = cudaMemsetAsync(eng->p.beam_ts_state[0], 0, 32 * 8 * 16, eng->stream);
    if (ce == cudaSuccess) ce = cudaMemsetAsync(eng->p.fin_count, 0, 32 * 4, eng->stream);
    uint8_t* prm_stage = eng->host_stage + ag_align256(feat_bytes);
    std::memcpy(prm_stage, req->prompt_tokens_i32.ptr, (size_t)req->prompt_tokens_i32.bytes);
    if (ce == cudaSuccess) ce = cudaMemcpyAsync(eng->p.beam_tokens[1], prm_stage, (size_t)req->prompt_tokens_i32.bytes, cudaMemcpyHostToDevice, eng->stream);
    if (ce == cudaSuccess) rc = ag_run_decoder_prefill(eng, eng->p.beam_tokens[1], B_real, B_bucket, beam, req->prompt_len, S_bucket);
  }
  if (ce == cudaSuccess && rc == AG_OK) {
    cudaGraphExec_t graph_exec = nullptr;
    for (int i = 0; i < eng->num_graphs; ++i)
      if (eng->graphs[i].b_bucket == B_bucket && eng->graphs[i].beam_size == beam) { graph_exec = eng->graphs[i].exec; break; }
    uint32_t done_steps = 1u;
    const uint32_t K = eng->effective_burst_k;
    while (done_steps < req->max_new_tokens && rc == AG_OK && ce == cudaSuccess) {
      uint32_t burst = (req->max_new_tokens - done_steps < K) ? (req->max_new_tokens - done_steps) : K;
      for (uint32_t s = 0; s < burst && rc == AG_OK && ce == cudaSuccess; ++s) {
        if (graph_exec) { eng->dma_state = AG_DMA_IN_FLIGHT; ce = cudaGraphLaunch(graph_exec, eng->stream); }
        else rc = ag_run_decoder_single_step(eng, B_bucket, beam);
      }
      done_steps += burst;
      if (rc == AG_OK && ce == cudaSuccess) {
        eng->dma_state = AG_DMA_IN_FLIGHT;
        ce = cudaMemcpyAsync(eng->host_stage, eng->p.d_active_items, 4, cudaMemcpyDeviceToHost, eng->stream);
        if (ce == cudaSuccess) ce = cudaStreamSynchronize(eng->stream);
        if (ce == cudaSuccess) { eng->dma_state = AG_DMA_DRAINED; int32_t act = 0; std::memcpy(&act, eng->host_stage, 4); if (act <= 0) break; }
      }
    }
    if (rc == AG_OK && ce == cudaSuccess && beam > 1u) {
      eng->dma_state = AG_DMA_IN_FLIGHT;
      ag_beam_finalize_kernel<<<(int)B_real, 1, 0, eng->stream>>>(
          eng->p.fin_tokens, eng->p.fin_lens, eng->p.fin_scores, eng->p.fin_count,
          eng->p.beam_tokens[0], eng->p.beam_tokens[1], eng->p.beam_scores[0], eng->p.beam_scores[1],
          eng->p.beam_buf_idx, eng->p.d_gen_step, eng->p.d_out_tokens, eng->p.d_out_lens,
          eng->p.d_out_scores, (int32_t)B_real, (int32_t)beam, req->length_penalty);
      ce = cudaGetLastError();
    }
  }
  if (ce == cudaSuccess && rc == AG_OK) {
    eng->dma_state = AG_DMA_IN_FLIGHT;
    ce = cudaMemcpyAsync(eng->host_stage, eng->p.d_item_fault, B_real * 4u, cudaMemcpyDeviceToHost, eng->stream);
    if (ce == cudaSuccess) ce = cudaMemcpyAsync(eng->host_stage + 256, eng->p.d_out_lens, B_real * 4u, cudaMemcpyDeviceToHost, eng->stream);
    if (ce == cudaSuccess) ce = cudaMemcpyAsync(eng->host_stage + 512, eng->p.d_out_scores, B_real * 4u, cudaMemcpyDeviceToHost, eng->stream);
    if (ce == cudaSuccess) ce = cudaMemcpyAsync(eng->host_stage + 1024, eng->p.d_out_tokens, (size_t)B_real * 448u * 4u, cudaMemcpyDeviceToHost, eng->stream);
    if (ce == cudaSuccess) ce = cudaStreamSynchronize(eng->stream);
  }
  if (ce != cudaSuccess || rc == AG_ERR_CUDA) {
    cudaError_t raw_ce = (ce != cudaSuccess) ? ce : cudaGetLastError();
    ce = raw_ce;
    rc = ag_classify_cuda_failure(eng, raw_ce, true, &err_cls);
  } else if (rc != AG_OK) {
    err_cls = AG_ERRCLASS_1A_CALLER;
  } else {
    eng->dma_state = AG_DMA_DRAINED;
  }
  const uint32_t dma_snap = eng->dma_state.load(std::memory_order_acquire);
  const uint32_t out_flags_snap = (eng->c_weights_verified ? AG_OUT_C_WEIGHTS_AND_SUPPRESS_VERIFIED : 0u);
  const uint64_t mgen_snap = eng->model_gen;
  CUresult pop_r = guard.exit_now();
  if (pop_r != CUDA_SUCCESS) {
    if (ag_cu_is_process_fatal(pop_r)) g_process_cuda_fatal.store(true, std::memory_order_release);
    g_dev_budget[d].context_lost.store(true, std::memory_order_release);
    for (uint32_t b = 0; b < B_real; ++b) {
      int32_t rstat = AG_ROW_ERR_INTERNAL;
      uint32_t zlen = 0u;
      std::memcpy(reinterpret_cast<uint8_t*>(out->row_status_i32.ptr) + b * 4u, &rstat, 4);
      std::memcpy(reinterpret_cast<uint8_t*>(out->token_lens_u32.ptr) + b * 4u, &zlen, 4);
    }
    eng->busy.store(false, std::memory_order_release);
    ag_err_write(out_err, err_valid, AG_ERR_CONTEXT_LOST, AG_ERRCLASS_3_CONTEXT_LOST, dma_snap, 0, (int32_t)pop_r, 0, "cuCtxPopCurrent failed");
    return AG_ERR_CONTEXT_LOST;
  }
  if (rc == AG_OK) {
    int32_t hf[32] = {0}, hl[32] = {0};
    float hs[32] = {0};
    std::memcpy(hf, eng->host_stage, B_real * 4u);
    std::memcpy(hl, eng->host_stage + 256, B_real * 4u);
    std::memcpy(hs, eng->host_stage + 512, B_real * 4u);
    bool any_fault = false;
    for (uint32_t b = 0; b < B_real; ++b) {
      int32_t rs = hf[b] ? AG_ROW_FAULT_NONFINITE : AG_ROW_OK;
      uint32_t tl = hf[b] ? 0u : (uint32_t)(hl[b] < 0 ? 0 : (hl[b] > (int32_t)req->max_new_tokens ? (int32_t)req->max_new_tokens : hl[b]));
      if (hf[b]) any_fault = true;
      std::memcpy(reinterpret_cast<uint8_t*>(out->row_status_i32.ptr) + b * 4u, &rs, 4);
      std::memcpy(reinterpret_cast<uint8_t*>(out->token_lens_u32.ptr) + b * 4u, &tl, 4);
      if (tl > 0u) std::memcpy(reinterpret_cast<uint8_t*>(out->token_ids_i32.ptr) + (size_t)b * req->max_new_tokens * 4u,
                               eng->host_stage + 1024 + (size_t)b * 448u * 4u, (size_t)tl * 4u);
      if (out->seq_scores_f32.bytes >= (uint64_t)B_real * 4ULL) {
        float sc = hf[b] ? 0.0f : hs[b];
        std::memcpy(reinterpret_cast<uint8_t*>(out->seq_scores_f32.ptr) + b * 4u, &sc, 4);
      }
    }
    out->out_flags = out_flags_snap;
    out->model_gen_used = mgen_snap;
    if (any_fault) { rc = AG_ERR_NONFINITE; err_cls = AG_ERRCLASS_1B_NONFINITE; }
  }
  eng->busy.store(false, std::memory_order_release);
  if (rc != AG_OK) {
    ag_err_write(out_err, err_valid, rc, err_cls, dma_snap, 1, (int32_t)ce, 0,
                 rc == AG_ERR_NONFINITE ? "nonfinite in feature bench" : "feature bench failed");
  }
  return rc;
}
#endif

#ifdef AG_ENABLE_TEST_HOOKS
extern "C" void ag_test_trigger_alloc_hooks(void) {
  static volatile uintptr_t sink = 0;
  void* p = std::malloc(64);
  if (p) {
    sink = sink ^ (uintptr_t)p;
    std::free(p);
  }
  void* dp = nullptr;
  if (cudaMalloc(&dp, 256) == cudaSuccess && dp != nullptr) {
    sink = sink ^ (uintptr_t)dp;
    cudaFree(dp);
  }
  CUdeviceptr cdp = 0;
  if (cuMemAlloc(&cdp, 256) == CUDA_SUCCESS && cdp != 0) {
    sink = sink ^ (uintptr_t)cdp;
    cuMemFree(cdp);
  }
}
#endif
