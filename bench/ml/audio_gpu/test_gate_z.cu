/*
 * test_gate_z.cu -- Two-Layer Live GPU Gate Z (Post-READY Zero-Allocation) Verifier:
 *   Phase A (--phase=l1):    Fresh process, Layer 1 LD_PRELOAD interposer (host + CUDA)
 *                            without CUPTI subscribed (zero CUPTI observer noise),
 *                            observing true first-use load + hot reload + 100x Mel + 10x Transcribe.
 *   Phase B (--phase=cupti): Fresh process, Layer 2 CUPTI (RUNTIME_API, DRIVER_API,
 *                            RESOURCE module-load + ACTIVITY_KIND_MEMORY2) + Layer 1 CUDA,
 *                            observing true first-use load + hot reload + 100x Mel + 10x Transcribe.
 *   Default (no args):       Spawns Phase A and Phase B in two separate fresh processes.
 * Verifies independent positive controls for host alloc, CUDA alloc, CUPTI callbacks/MEMORY2,
 * AND CUPTI RESOURCE module-load (via cuModuleLoadData) before arming READY!
 */
#include "ag_engine.cu"
#include "ag_sparse_ckpt_helper.h"
#include <cupti.h>
#include <atomic>
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <dlfcn.h>
#include <sys/wait.h>
#include <unistd.h>
#include <vector>

#define GZ_CHECK(cond)                                                          \
  do {                                                                          \
    if (!(cond)) {                                                              \
      std::fprintf(stderr, "GATE_Z_FAIL at %s:%d: %s\n", __FILE__, __LINE__,    \
                   #cond);                                                      \
      std::exit(1);                                                             \
    }                                                                           \
  } while (0)

static std::atomic<int> g_cupti_armed{0};
static std::atomic<uint64_t> g_cupti_alloc_cbs{0};
static std::atomic<uint64_t> g_cupti_mod_loads{0};
static std::atomic<uint64_t> g_cupti_mem2_recs{0};
static std::atomic<int> g_cupti_activity_err{0};
static std::atomic<int> g_cupti_buf_overflow{0};

/* Pre-allocated CUPTI activity buffer pool with per-slot ownership tracking (zero malloc post-READY!) */
static constexpr size_t GZ_BUF_SIZE = 1024 * 1024;
static constexpr int GZ_NUM_BUFS = 16;
alignas(16) static uint8_t g_cupti_bufs[GZ_NUM_BUFS][GZ_BUF_SIZE];
static std::atomic<int> g_cupti_buf_in_use[GZ_NUM_BUFS];
static std::atomic<int> g_cupti_buf_cursor{0};

static const char k_gz_ptx_noop[] =
    ".version 7.0\n"
    ".target sm_80\n"
    ".address_size 64\n"
    ".visible .entry ag_gz_noop_kernel() { ret; }\n";

static void CUPTIAPI gz_buf_requested(uint8_t** buffer, size_t* size, size_t* maxNumRecords) {
  int start = g_cupti_buf_cursor.fetch_add(1, std::memory_order_relaxed);
  for (int i = 0; i < GZ_NUM_BUFS; ++i) {
    int idx = (start + i) % GZ_NUM_BUFS;
    int expected = 0;
    if (g_cupti_buf_in_use[idx].compare_exchange_strong(expected, 1, std::memory_order_acq_rel)) {
      *buffer = g_cupti_bufs[idx];
      *size = GZ_BUF_SIZE;
      *maxNumRecords = 0;
      return;
    }
  }
  /* Pool exhausted: NEVER reissue an in-use buffer; latch overflow failure instead! */
  g_cupti_buf_overflow.store(1, std::memory_order_release);
  *buffer = nullptr;
  *size = 0;
  *maxNumRecords = 0;
}

static void CUPTIAPI gz_buf_completed(CUcontext, uint32_t, uint8_t* buffer, size_t, size_t validSize) {
  if (buffer == nullptr) return;
  CUpti_Activity* rec = nullptr;
  CUptiResult r = CUPTI_SUCCESS;
  while ((r = cuptiActivityGetNextRecord(buffer, validSize, &rec)) == CUPTI_SUCCESS) {
    if (rec->kind == CUPTI_ACTIVITY_KIND_MEMORY2 && g_cupti_armed.load()) {
      auto* m2 = reinterpret_cast<CUpti_ActivityMemory2*>(rec);
      if (m2->memoryOperationType == CUPTI_ACTIVITY_MEMORY_OPERATION_TYPE_ALLOCATION) {
        g_cupti_mem2_recs.fetch_add(1);
      }
    }
  }
  if (r != CUPTI_ERROR_MAX_LIMIT_REACHED) {
    g_cupti_activity_err.store((int)r, std::memory_order_release);
  }
  for (int i = 0; i < GZ_NUM_BUFS; ++i) {
    if (buffer == g_cupti_bufs[i]) {
      g_cupti_buf_in_use[i].store(0, std::memory_order_release);
      break;
    }
  }
}

static void CUPTIAPI gz_callback(void*, CUpti_CallbackDomain domain, CUpti_CallbackId cbid, const void* cbdata) {
  if (!g_cupti_armed.load()) return;
  if (domain == CUPTI_CB_DOMAIN_RESOURCE && cbid == CUPTI_CBID_RESOURCE_MODULE_LOADED) {
    g_cupti_mod_loads.fetch_add(1);
    return;
  }
  auto* info = reinterpret_cast<const CUpti_CallbackData*>(cbdata);
  if (info->callbackSite != CUPTI_API_ENTER) return;
  if (domain == CUPTI_CB_DOMAIN_RUNTIME_API) {
    if (cbid == CUPTI_RUNTIME_TRACE_CBID_cudaMalloc_v3020 ||
        cbid == CUPTI_RUNTIME_TRACE_CBID_cudaMallocAsync_v11020 ||
        cbid == CUPTI_RUNTIME_TRACE_CBID_cudaHostAlloc_v3020 ||
        cbid == CUPTI_RUNTIME_TRACE_CBID_cudaMallocHost_v3020) {
      g_cupti_alloc_cbs.fetch_add(1);
    }
  } else if (domain == CUPTI_CB_DOMAIN_DRIVER_API) {
    if (cbid == CUPTI_DRIVER_TRACE_CBID_cuMemAlloc_v2 ||
        cbid == CUPTI_DRIVER_TRACE_CBID_cuMemHostAlloc_v2 ||
        cbid == CUPTI_DRIVER_TRACE_CBID_cuMemAllocAsync ||
        cbid == CUPTI_DRIVER_TRACE_CBID_cuMemCreate) {
      g_cupti_alloc_cbs.fetch_add(1);
    }
  }
}

struct GzWorkload {
  char st_path[128];
  AgEngine* eng;
  int32_t sup[2];
  AgModelLoadReq lreq;
  std::vector<float> pcm;
  AgMelPassReq mreq;
  uint32_t plens[1];
  int32_t prm[4];
  int32_t out_tok[64];
  uint32_t out_len[1];
  int32_t out_st[1];
  float out_sc[1];
  AgTranscribeReq treq;
  AgTranscribeOut tout;
};

static void gz_init_engine_ready(GzWorkload* w, const char* tag) {
  std::snprintf(w->st_path, sizeof(w->st_path), "/tmp/ag_gatez_%s_%d.safetensors", tag, (int)getpid());
  GZ_CHECK(ag_write_sparse_whisper_v3_safetensors(w->st_path));
  AgConfig cfg = {1, 0, 2, 2, 224, 64, 3000, 1500, 448, 51866, 0, 4, 0, 0};
  AudioArenaPlan plan{};
  AgError err{};
  GZ_CHECK(ag_plan_compute(&cfg, &plan, &err) == AG_OK);
  w->eng = nullptr;
  GZ_CHECK(ag_engine_create(&cfg, &plan, &w->eng, &err) == AG_OK);

  w->sup[0] = 50257; w->sup[1] = 50258;
  w->lreq = AgModelLoadReq{};
  w->lreq.abi_version = 1;
  w->lreq.safetensors_path_utf8.ptr = w->st_path;
  w->lreq.safetensors_path_utf8.bytes = std::strlen(w->st_path);
  w->lreq.suppress_token_ids_i32.ptr = w->sup;
  w->lreq.suppress_token_ids_i32.bytes = sizeof(w->sup);
  w->lreq.load_flags = 0u;

  w->pcm.assign(480000, 0.05f);
  w->mreq = AgMelPassReq{};
  w->mreq.abi_version = 1;
  w->mreq.pcm_f32.ptr = w->pcm.data();
  w->mreq.pcm_f32.bytes = w->pcm.size() * 4ULL;
  w->mreq.total_samples = 480000ULL;
  w->mreq.chunk_sample_origin = 0ULL;
  w->mreq.chunk_samples = 480000u;
  w->mreq.running_m_max_in = -1e30f;

  w->plens[0] = 480000u;
  w->prm[0] = 50258; w->prm[1] = 50259; w->prm[2] = 50360; w->prm[3] = 50364;
  std::memset(w->out_tok, 0, sizeof(w->out_tok));
  w->out_len[0] = 0; w->out_st[0] = 0; w->out_sc[0] = 0.0f;

  w->treq = AgTranscribeReq{};
  w->treq.abi_version = 1;
  w->treq.batch_size = 1;
  w->treq.pcm_f32.ptr = w->pcm.data();
  w->treq.pcm_f32.bytes = w->pcm.size() * 4ULL;
  w->treq.pcm_sample_lens_u32.ptr = w->plens;
  w->treq.pcm_sample_lens_u32.bytes = sizeof(w->plens);
  w->treq.prompt_tokens_i32.ptr = w->prm;
  w->treq.prompt_tokens_i32.bytes = sizeof(w->prm);
  w->treq.prompt_len = 4;
  w->treq.max_new_tokens = 8;
  w->treq.beam_size = 1;
  w->treq.decode_flags = AG_DEC_SUPPRESS_BLANK;
  w->treq.length_penalty = 1.0f;

  w->tout = AgTranscribeOut{};
  w->tout.abi_version = 1;
  w->tout.token_ids_i32.ptr = w->out_tok; w->tout.token_ids_i32.bytes = sizeof(w->out_tok);
  w->tout.token_lens_u32.ptr = w->out_len; w->tout.token_lens_u32.bytes = sizeof(w->out_len);
  w->tout.row_status_i32.ptr = w->out_st; w->tout.row_status_i32.bytes = sizeof(w->out_st);
  w->tout.seq_scores_f32.ptr = w->out_sc; w->tout.seq_scores_f32.bytes = sizeof(w->out_sc);
}

static void gz_run_first_use_workload(GzWorkload* w) {
  AgError err{};
  float m_out = 0.0f;
  /* True first-use initial load + hot reload + 100x Mel + 5x Greedy + 5x Beam-2 */
  GZ_CHECK(ag_engine_load_model(w->eng, &w->lreq, &err) == AG_OK);
  GZ_CHECK(ag_engine_load_model(w->eng, &w->lreq, &err) == AG_OK);
  for (int i = 0; i < 100; ++i) {
    GZ_CHECK(ag_engine_mel_global_max(w->eng, &w->mreq, &m_out, &err) == AG_OK);
  }
  for (int i = 0; i < 5; ++i) {
    w->treq.beam_size = 1;
    GZ_CHECK(ag_engine_transcribe(w->eng, &w->treq, &w->tout, &err) == AG_OK);
    w->treq.beam_size = 2;
    GZ_CHECK(ag_engine_transcribe(w->eng, &w->treq, &w->tout, &err) == AG_OK);
  }
  GZ_CHECK(cudaDeviceSynchronize() == cudaSuccess);
}

static void gz_cleanup(GzWorkload* w) {
  AgError err{};
  unlink(w->st_path);
  GZ_CHECK(ag_engine_destroy(w->eng, &err) == AG_OK);
}

static int run_phase_a_l1() {
  typedef void (*arm_fn)(int);
  typedef uint64_t (*cnt_fn)(void);
  arm_fn fn_arm = reinterpret_cast<arm_fn>(dlsym(RTLD_DEFAULT, "ag_gatez_arm"));
  cnt_fn fn_host = reinterpret_cast<cnt_fn>(dlsym(RTLD_DEFAULT, "ag_gatez_host_allocs"));
  cnt_fn fn_app_host = reinterpret_cast<cnt_fn>(dlsym(RTLD_DEFAULT, "ag_gatez_app_host_allocs"));
  cnt_fn fn_cuda = reinterpret_cast<cnt_fn>(dlsym(RTLD_DEFAULT, "ag_gatez_cuda_allocs"));
  GZ_CHECK(fn_arm != nullptr && fn_host != nullptr && fn_app_host != nullptr && fn_cuda != nullptr);

  GZ_CHECK(cudaFree(0) == cudaSuccess);

  /* Phase A Positive Control: host malloc + CUDA cudaMalloc interposition (no CUPTI!) */
  fn_arm(1);
  void* (*volatile fn_malloc)(size_t) = std::malloc;
  void (*volatile fn_free)(void*) = std::free;
  void* h_probe = fn_malloc(64);
  GZ_CHECK(h_probe != nullptr);
  reinterpret_cast<volatile unsigned char*>(h_probe)[0] = 0x5Au;
  fn_free(h_probe);
  ag_test_trigger_alloc_hooks();
  GZ_CHECK(cudaDeviceSynchronize() == cudaSuccess);
  uint64_t pos_h = fn_app_host();
  uint64_t pos_h_all = fn_host();
  uint64_t pos_c = fn_cuda();
  fn_arm(0);
  std::printf("[GATE_Z] Phase A (L1 LD_PRELOAD, fresh proc) positive control: L1_app_host=%llu L1_total_host=%llu L1_cuda=%llu\n",
              (unsigned long long)pos_h, (unsigned long long)pos_h_all, (unsigned long long)pos_c);
  GZ_CHECK(pos_h >= 1ULL && pos_c >= 1ULL);

  GzWorkload w{};
  gz_init_engine_ready(&w, "l1");

  /* Arm Layer 1 IMMEDIATELY after ag_engine_create() READY (zero pre-arm load/Mel/transcribe!) */
  fn_arm(1);
  gz_run_first_use_workload(&w);
  uint64_t post_h = fn_app_host();
  uint64_t post_h_drv = fn_host() - post_h;
  uint64_t post_c = fn_cuda();
  fn_arm(0);
  std::printf("[GATE_Z] Phase A Post-READY (no CUPTI, first use): L1_app_host=%llu L1_drv_internal=%llu L1_cuda=%llu\n",
              (unsigned long long)post_h, (unsigned long long)post_h_drv, (unsigned long long)post_c);
  typedef void* (*caller_fn)(int);
  typedef size_t (*sz_fn)(int);
  caller_fn fn_caller = reinterpret_cast<caller_fn>(dlsym(RTLD_DEFAULT, "ag_gatez_host_caller"));
  sz_fn fn_sz = reinterpret_cast<sz_fn>(dlsym(RTLD_DEFAULT, "ag_gatez_host_size"));
  if (fn_caller && fn_sz && post_h > 0) {
    for (int i = 0; i < (int)post_h && i < 8; ++i) {
      Dl_info di{};
      void* ra = fn_caller(i);
      dladdr(ra, &di);
      std::printf("[GATE_Z] Phase A host_alloc[%d]: size=%zu caller=%s (%s)\n",
                  i, fn_sz(i), di.dli_sname ? di.dli_sname : "?", di.dli_fname ? di.dli_fname : "?");
    }
  }
  GZ_CHECK(post_h == 0ULL && post_c == 0ULL);
  gz_cleanup(&w);
  std::printf("GATE_Z_PHASE_A_L1_PASS\n");
  return 0;
}

static int run_phase_b_cupti() {
  typedef void (*arm_fn)(int);
  typedef uint64_t (*cnt_fn)(void);
  arm_fn fn_arm = reinterpret_cast<arm_fn>(dlsym(RTLD_DEFAULT, "ag_gatez_arm"));
  cnt_fn fn_cuda = reinterpret_cast<cnt_fn>(dlsym(RTLD_DEFAULT, "ag_gatez_cuda_allocs"));
  GZ_CHECK(fn_arm != nullptr && fn_cuda != nullptr);

  GZ_CHECK(cudaFree(0) == cudaSuccess);

  CUpti_SubscriberHandle sub = nullptr;
  GZ_CHECK(cuptiSubscribe(&sub, gz_callback, nullptr) == CUPTI_SUCCESS);
  GZ_CHECK(cuptiEnableDomain(1, sub, CUPTI_CB_DOMAIN_RUNTIME_API) == CUPTI_SUCCESS);
  GZ_CHECK(cuptiEnableDomain(1, sub, CUPTI_CB_DOMAIN_DRIVER_API) == CUPTI_SUCCESS);
  GZ_CHECK(cuptiEnableDomain(1, sub, CUPTI_CB_DOMAIN_RESOURCE) == CUPTI_SUCCESS);
  GZ_CHECK(cuptiActivityRegisterCallbacks(gz_buf_requested, gz_buf_completed) == CUPTI_SUCCESS);
  GZ_CHECK(cuptiActivityEnable(CUPTI_ACTIVITY_KIND_MEMORY2) == CUPTI_SUCCESS);

  /* Phase B Positive Control: CUDA allocs (callbacks + MEMORY2) AND dynamic PTX module load! */
  g_cupti_alloc_cbs.store(0);
  g_cupti_mod_loads.store(0);
  g_cupti_mem2_recs.store(0);
  g_cupti_armed.store(1);
  ag_test_trigger_alloc_hooks();
  CUmodule pos_mod = nullptr;
  GZ_CHECK(cuModuleLoadData(&pos_mod, k_gz_ptx_noop) == CUDA_SUCCESS);
  GZ_CHECK(cuModuleUnload(pos_mod) == CUDA_SUCCESS);
  GZ_CHECK(cudaDeviceSynchronize() == cudaSuccess);
  GZ_CHECK(cuptiActivityFlushAll(CUPTI_ACTIVITY_FLAG_FLUSH_FORCED) == CUPTI_SUCCESS);
  g_cupti_armed.store(0);
  uint64_t pos_cupti_cb = g_cupti_alloc_cbs.load();
  uint64_t pos_cupti_mod = g_cupti_mod_loads.load();
  uint64_t pos_cupti_m2 = g_cupti_mem2_recs.load();
  std::printf("[GATE_Z] Phase B (L2 CUPTI, fresh proc) positive control: L2_cb=%llu L2_mod=%llu L2_mem2=%llu act_err=%d buf_ovf=%d\n",
              (unsigned long long)pos_cupti_cb, (unsigned long long)pos_cupti_mod,
              (unsigned long long)pos_cupti_m2, g_cupti_activity_err.load(), g_cupti_buf_overflow.load());
  GZ_CHECK(pos_cupti_cb >= 1ULL && pos_cupti_mod >= 1ULL && pos_cupti_m2 >= 1ULL &&
           g_cupti_activity_err.load() == 0 && g_cupti_buf_overflow.load() == 0);

  /* Create FRESH engine in this process, drain pre-READY CUPTI activity records from
   * ag_engine_create(), then arm CUPTI + L1 CUDA IMMEDIATELY at READY (true first use!) */
  GzWorkload w{};
  gz_init_engine_ready(&w, "cupti");
  GZ_CHECK(cudaDeviceSynchronize() == cudaSuccess);
  GZ_CHECK(cuptiActivityFlushAll(CUPTI_ACTIVITY_FLAG_FLUSH_FORCED) == CUPTI_SUCCESS);

  g_cupti_alloc_cbs.store(0);
  g_cupti_mod_loads.store(0);
  g_cupti_mem2_recs.store(0);
  fn_arm(1);
  g_cupti_armed.store(1);
  gz_run_first_use_workload(&w);
  size_t dropped = 0;
  GZ_CHECK(cuptiActivityFlushAll(CUPTI_ACTIVITY_FLAG_FLUSH_FORCED) == CUPTI_SUCCESS);
  GZ_CHECK(cuptiActivityGetNumDroppedRecords(nullptr, 0, &dropped) == CUPTI_SUCCESS);
  g_cupti_armed.store(0);
  uint64_t post_c2 = fn_cuda();
  uint64_t post_cb = g_cupti_alloc_cbs.load();
  uint64_t post_mod = g_cupti_mod_loads.load();
  uint64_t post_m2 = g_cupti_mem2_recs.load();
  fn_arm(0);

  std::printf("[GATE_Z] Phase B Post-READY (CUPTI, fresh proc first use): L1_cuda=%llu | L2_cb=%llu L2_mod=%llu L2_mem2=%llu dropped=%zu act_err=%d buf_ovf=%d\n",
              (unsigned long long)post_c2, (unsigned long long)post_cb,
              (unsigned long long)post_mod, (unsigned long long)post_m2, dropped,
              g_cupti_activity_err.load(), g_cupti_buf_overflow.load());
  GZ_CHECK(post_c2 == 0ULL && post_cb == 0ULL && post_mod == 0ULL && post_m2 == 0ULL &&
           dropped == 0u && g_cupti_activity_err.load() == 0 && g_cupti_buf_overflow.load() == 0);
  GZ_CHECK(cuptiUnsubscribe(sub) == CUPTI_SUCCESS);
  gz_cleanup(&w);
  std::printf("GATE_Z_PHASE_B_CUPTI_PASS\n");
  return 0;
}

static void spawn_child_phase(const char* self_path, const char* phase_arg) {
  std::fflush(stdout);
  std::fflush(stderr);
  pid_t pid = fork();
  GZ_CHECK(pid >= 0);
  if (pid == 0) {
    char* args[3] = {const_cast<char*>(self_path), const_cast<char*>(phase_arg), nullptr};
    execvp(self_path, args);
    std::perror("execvp");
    _exit(127);
  }
  int status = 0;
  GZ_CHECK(waitpid(pid, &status, 0) == pid);
  GZ_CHECK(WIFEXITED(status) && WEXITSTATUS(status) == 0);
}

int main(int argc, char** argv) {
  if (argc >= 2 && std::strcmp(argv[1], "--phase=l1") == 0) {
    return run_phase_a_l1();
  }
  if (argc >= 2 && std::strcmp(argv[1], "--phase=cupti") == 0) {
    return run_phase_b_cupti();
  }
  /* Run Phase A (L1) and Phase B (CUPTI) in two completely separate fresh processes! */
  spawn_child_phase(argv[0], "--phase=l1");
  spawn_child_phase(argv[0], "--phase=cupti");
  std::printf("GATE_Z_ZERO_ALLOC_CERTIFIED_PASS\n");
  return 0;
}
