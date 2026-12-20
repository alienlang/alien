/*
 * ag_internal.cuh -- Internal Engine State, Quarantine Budget, Two-Scope Class 3
 * CUDA Fault Classification, Scoped Stickiness Probe, and Context Affinity Guard.
 */
#ifndef AG_INTERNAL_CUH
#define AG_INTERNAL_CUH

#include "ag_weights_layout.cuh"
#include <cuda.h>
#include <cuda_runtime.h>
#include <cublasLt.h>
#include <atomic>
#include <cstdio>
#include <cstring>
#include <pthread.h>

#define AG_MAX_DEVICES 16
#define AG_MAX_GRAPH_BUCKETS 14

struct AgDeviceBudget {
  std::atomic<uint64_t> admitted_or_retained_bytes{0};
  std::atomic<uint64_t> quarantined_bytes{0};
  std::atomic<uint64_t> cap_bytes{0};
  std::atomic<bool> context_lost{false};
};

static std::atomic<bool> g_process_cuda_fatal{false};
static AgDeviceBudget g_dev_budget[AG_MAX_DEVICES];
static pthread_mutex_t g_create_cuda_mu = PTHREAD_MUTEX_INITIALIZER;

static inline bool ag_fatal_latched(int32_t dev) noexcept {
  return g_process_cuda_fatal.load(std::memory_order_acquire) ||
         (dev >= 0 && dev < AG_MAX_DEVICES &&
          g_dev_budget[dev].context_lost.load(std::memory_order_acquire));
}

struct AgCreateLock {
  AgCreateLock() noexcept { (void)pthread_mutex_lock(&g_create_cuda_mu); }
  ~AgCreateLock() noexcept { (void)pthread_mutex_unlock(&g_create_cuda_mu); }
  AgCreateLock(const AgCreateLock&) = delete;
  AgCreateLock& operator=(const AgCreateLock&) = delete;
};

static inline bool ag_cu_is_process_fatal(CUresult r) {
  switch (r) {
    case CUDA_ERROR_ILLEGAL_ADDRESS:
    case CUDA_ERROR_LAUNCH_FAILED:
    case CUDA_ERROR_HARDWARE_STACK_ERROR:
    case CUDA_ERROR_ILLEGAL_INSTRUCTION:
    case CUDA_ERROR_MISALIGNED_ADDRESS:
    case CUDA_ERROR_INVALID_ADDRESS_SPACE:
    case CUDA_ERROR_INVALID_PC:
    case CUDA_ERROR_ASSERT:
    case CUDA_ERROR_LAUNCH_TIMEOUT:
    case CUDA_ERROR_DEINITIALIZED:
    case CUDA_ERROR_NOT_INITIALIZED:
    case CUDA_ERROR_SYSTEM_DRIVER_MISMATCH:
      return true;
    default:
      return false;
  }
}

static inline bool ag_cu_is_device_fatal(CUresult r) {
  switch (r) {
    case CUDA_ERROR_CONTEXT_IS_DESTROYED:
    case CUDA_ERROR_ECC_UNCORRECTABLE:
    case CUDA_ERROR_DEVICE_UNAVAILABLE:
      return true;
    default:
      return false;
  }
}

static inline int32_t ag_classify_cu_failure(int32_t dev, CUresult r, uint32_t* out_cls) {
  if (ag_cu_is_process_fatal(r)) {
    g_process_cuda_fatal.store(true, std::memory_order_release);
    if (out_cls != nullptr) *out_cls = AG_ERRCLASS_3_CONTEXT_LOST;
    return AG_ERR_CONTEXT_LOST;
  }
  if (ag_cu_is_device_fatal(r)) {
    if (dev >= 0 && dev < AG_MAX_DEVICES) {
      g_dev_budget[dev].context_lost.store(true, std::memory_order_release);
    }
    if (out_cls != nullptr) *out_cls = AG_ERRCLASS_3_CONTEXT_LOST;
    return AG_ERR_CONTEXT_LOST;
  }
  if (out_cls != nullptr) *out_cls = AG_ERRCLASS_2_ENGINE_POISONED;
  return AG_ERR_CUDA;
}

static inline bool ag_rt_is_process_fatal(cudaError_t e) {
  switch (e) {
    case cudaErrorIllegalAddress:
    case cudaErrorLaunchFailure:
    case cudaErrorHardwareStackError:
    case cudaErrorIllegalInstruction:
    case cudaErrorMisalignedAddress:
    case cudaErrorInvalidAddressSpace:
    case cudaErrorInvalidPc:
    case cudaErrorAssert:
    case cudaErrorLaunchTimeout:
    case cudaErrorCudartUnloading:
    case cudaErrorInitializationError:
    case cudaErrorInsufficientDriver:
    case cudaErrorSystemDriverMismatch:
      return true;
    default:
      return false;
  }
}

static inline bool ag_rt_is_device_fatal(cudaError_t e) {
  switch (e) {
    case cudaErrorContextIsDestroyed:
    case cudaErrorECCUncorrectable:
    case cudaErrorDevicesUnavailable:
    case cudaErrorDeviceUninitialized:
      return true;
    default:
      return false;
  }
}

static inline int32_t ag_classify_rt_probe_failure(int32_t dev, cudaError_t ce, uint32_t* out_cls) {
  if (ag_rt_is_process_fatal(ce)) {
    g_process_cuda_fatal.store(true, std::memory_order_release);
    if (out_cls != nullptr) *out_cls = AG_ERRCLASS_3_CONTEXT_LOST;
    return AG_ERR_CONTEXT_LOST;
  }
  if (ag_rt_is_device_fatal(ce)) {
    if (dev >= 0 && dev < AG_MAX_DEVICES) {
      g_dev_budget[dev].context_lost.store(true, std::memory_order_release);
    }
    if (out_cls != nullptr) *out_cls = AG_ERRCLASS_3_CONTEXT_LOST;
    return AG_ERR_CONTEXT_LOST;
  }
  if (out_cls != nullptr) *out_cls = AG_ERRCLASS_2_ENGINE_POISONED;
  return AG_ERR_CUDA;
}

static inline void ag_err_write(AgError* out_err, bool err_valid, int32_t code,
                                uint32_t err_class, uint32_t dma_disp,
                                uint32_t ctx_restored, int32_t cuda_err,
                                uint64_t detail, const char* msg) {
  if (!err_valid || out_err == nullptr) return;
  std::memset(out_err, 0, sizeof(AgError));
  out_err->abi_version = AG_ABI_VERSION;
  out_err->code = code;
  out_err->error_class = err_class;
  out_err->dma_disposition = dma_disp;
  out_err->caller_ctx_restored = ctx_restored;
  out_err->cuda_error = cuda_err;
  out_err->detail_u64 = detail;
  if (msg != nullptr) {
    std::snprintf(out_err->message, sizeof(out_err->message), "%s", msg);
  }
}

static inline bool ag_check_all_disjoint(const AgByteRange* wr, int n_wr,
                                         const AgByteRange* rd, int n_rd) {
  for (int i = 0; i < n_wr; ++i) {
    for (int j = i + 1; j < n_wr; ++j) {
      if (!ag_ranges_disjoint(wr[i], wr[j])) return false;
    }
    for (int k = 0; k < n_rd; ++k) {
      if (!ag_ranges_disjoint(wr[i], rd[k])) return false;
    }
  }
  return true;
}

struct AgPlanCache;

struct AgGraphEntry {
  uint32_t b_bucket;
  uint32_t beam_size;
  cudaGraph_t graph;
  cudaGraphExec_t exec;
};

struct AgFa3TmapEntry {
  uint32_t b_bucket;
  CUtensorMap tq, tk, tv;
};

struct AgEngine {
  AgConfig cfg;
  AudioArenaPlan plan;
  uint32_t effective_burst_k;
  int32_t sm_arch;
  int32_t sm_count;
  bool fp8_active;
  bool primary_ctx_retained;
  CUdevice cu_dev;
  CUcontext primary_ctx;
  uint8_t* slab;
  uint8_t* host_stage;
  cudaStream_t stream;
  cudaEvent_t ev_sync;
  cublasLtHandle_t lt_handle;
  AgPlanCache* plan_cache;
  AgWeightPtrs w;
  AgPersistPtrs p;
  AgGraphEntry graphs[AG_MAX_GRAPH_BUCKETS];
  int num_graphs;
  AgFa3TmapEntry fa3_tmaps[7];
  int num_fa3_tmaps;
  uint64_t reserved_bytes;
  bool reservation_held;
  std::atomic<bool> loaded{false};
  bool c_weights_verified;
  uint64_t model_gen;
  std::atomic<bool> busy{false};
  std::atomic<bool> poisoned{false};
  std::atomic<uint32_t> dma_state{AG_DMA_NONE};
};

struct AgCtxGuard {
  CUcontext target;
  bool pushed;
  bool restored;
  CUresult enter_res;
  CUresult exit_res;

  explicit AgCtxGuard(CUcontext ctx)
      : target(ctx), pushed(false), restored(true),
        enter_res(CUDA_SUCCESS), exit_res(CUDA_SUCCESS) {
    enter_res = cuCtxPushCurrent(target);
    if (enter_res == CUDA_SUCCESS) pushed = true;
    else restored = false;
  }

  CUresult exit_now() {
    if (!pushed) return CUDA_SUCCESS;
    CUcontext popped = nullptr;
    exit_res = cuCtxPopCurrent(&popped);
    pushed = false;
    restored = (exit_res == CUDA_SUCCESS && popped == target);
    if (exit_res == CUDA_SUCCESS && popped != target) {
      exit_res = CUDA_ERROR_INVALID_CONTEXT;
    }
    return exit_res;
  }

  ~AgCtxGuard() { if (pushed) (void)exit_now(); }
};

/* Safe engine-scoped stickiness probe (NEVER calls cuCtxSynchronize!) */
static inline int32_t ag_classify_cuda_failure(AgEngine* eng, cudaError_t rt_err,
                                               bool ctx_proven_current,
                                               uint32_t* out_class) {
  int d = (eng != nullptr && eng->cfg.device_id < AG_MAX_DEVICES)
              ? (int)eng->cfg.device_id : 0;
  if (ag_rt_is_process_fatal(rt_err)) {
    g_process_cuda_fatal.store(true, std::memory_order_release);
    if (eng != nullptr) eng->poisoned.store(true, std::memory_order_release);
    *out_class = AG_ERRCLASS_3_CONTEXT_LOST;
    return AG_ERR_CONTEXT_LOST;
  }
  if (ag_rt_is_device_fatal(rt_err)) {
    g_dev_budget[d].context_lost.store(true, std::memory_order_release);
    if (eng != nullptr) eng->poisoned.store(true, std::memory_order_release);
    *out_class = AG_ERRCLASS_3_CONTEXT_LOST;
    return AG_ERR_CONTEXT_LOST;
  }
  if (g_process_cuda_fatal.load(std::memory_order_acquire) ||
      g_dev_budget[d].context_lost.load(std::memory_order_acquire)) {
    if (eng != nullptr) eng->poisoned.store(true, std::memory_order_release);
    *out_class = AG_ERRCLASS_3_CONTEXT_LOST;
    return AG_ERR_CONTEXT_LOST;
  }
  if (eng != nullptr && ctx_proven_current && eng->stream != nullptr) {
    CUresult qr = cuStreamQuery(reinterpret_cast<CUstream>(eng->stream));
    if (qr == CUDA_ERROR_NOT_READY) {
      eng->poisoned.store(true, std::memory_order_release);
      *out_class = AG_ERRCLASS_2_ENGINE_POISONED;
      return AG_ERR_CUDA;
    }
    if (ag_cu_is_process_fatal(qr)) {
      g_process_cuda_fatal.store(true, std::memory_order_release);
      eng->poisoned.store(true, std::memory_order_release);
      *out_class = AG_ERRCLASS_3_CONTEXT_LOST;
      return AG_ERR_CONTEXT_LOST;
    }
    if (ag_cu_is_device_fatal(qr) ||
        (qr != CUDA_SUCCESS && (int)qr == (int)rt_err)) {
      g_dev_budget[d].context_lost.store(true, std::memory_order_release);
      eng->poisoned.store(true, std::memory_order_release);
      *out_class = AG_ERRCLASS_3_CONTEXT_LOST;
      return AG_ERR_CONTEXT_LOST;
    }
  }
  if (eng != nullptr) eng->poisoned.store(true, std::memory_order_release);
  *out_class = AG_ERRCLASS_2_ENGINE_POISONED;
  return AG_ERR_CUDA;
}

#endif /* AG_INTERNAL_CUH */
