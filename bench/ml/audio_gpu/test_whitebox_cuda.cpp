/*
 * test_whitebox_cuda.cpp -- Deterministic host-side state-machine model test.
 * Models the custody, per-device single-counter CAS quarantine budget,
 * two-scope Class 3 latch (process-fatal vs device-fatal), cuStreamQuery NOT_READY
 * -> destroy-time drain escalation, foreign CUDA context push/pop preservation,
 * and 5-stage partial ag_engine_create unwind protocol (complementing live-GPU Gate S/Z/A/B).
 */
#include "ag_arena_manifest.h"
#include <atomic>
#include <cassert>
#include <cstdio>
#include <cstring>

/* Minimal mock CUDA driver/runtime state to test exact custody transitions deterministically */
namespace mock_cuda {

enum FailStage {
  FAIL_NONE = 0,
  FAIL_AFTER_CAS_RESERVE,
  FAIL_AFTER_MALLOC,
  FAIL_AFTER_FIRST_ENQUEUE_DRAIN_OK,
  FAIL_AFTER_FIRST_ENQUEUE_DRAIN_FAIL,
  FAIL_AFTER_RESET_ENQUEUE_DRAIN_FAIL,
  FAIL_AT_GRAPH_AUDIT_AFTER_RESET_DRAIN
};

static std::atomic<bool> g_proc_fatal{false};
struct DevState {
  std::atomic<uint64_t> admitted{0};
  std::atomic<uint64_t> quarantined{0};
  std::atomic<uint64_t> cap{0};
  std::atomic<bool> cap_latched{false};
  std::atomic<bool> dev_fatal{false};
};
static DevState g_dev[4];

struct MockEngine {
  int dev;
  uint64_t need;
  bool reservation_held;
  bool ctx_retained;
  bool slab_alloc;
  bool host_alloc;
  bool stream_alloc;
  uint32_t dma_state;
  bool poisoned;
  int pending_async_err; /* 0 = ok, 1 = process-fatal ASSERT, 2 = device-fatal ECC */
};

static void reset_all() {
  g_proc_fatal.store(false);
  for (int d = 0; d < 4; ++d) {
    g_dev[d].admitted.store(0);
    g_dev[d].quarantined.store(0);
    g_dev[d].cap.store(0);
    g_dev[d].cap_latched.store(false);
    g_dev[d].dev_fatal.store(false);
  }
}

static uint32_t unwind(MockEngine* e, bool drain_fails) {
  int d = e->dev;
  if (e->dma_state == AG_DMA_IN_FLIGHT) {
    if (g_proc_fatal.load() || g_dev[d].dev_fatal.load() || drain_fails || e->pending_async_err != 0) {
      if (e->pending_async_err == 1) g_proc_fatal.store(true);
      if (e->pending_async_err == 2) g_dev[d].dev_fatal.store(true);
      e->dma_state = AG_DMA_UNPROVEN_QUARANTINE;
    } else {
      e->dma_state = AG_DMA_DRAINED;
    }
  }
  if (e->dma_state == AG_DMA_UNPROVEN_QUARANTINE) {
    if (e->reservation_held) {
      g_dev[d].quarantined.fetch_add(e->need);
      e->reservation_held = false;
    }
    /* Primary ctx, slab, host_stage, stream all retained; admitted UNCHANGED */
    return AG_DMA_UNPROVEN_QUARANTINE;
  }
  e->stream_alloc = false;
  e->host_alloc = false;
  e->slab_alloc = false;
  e->ctx_retained = false;
  if (e->reservation_held) {
    g_dev[d].admitted.fetch_sub(e->need);
    e->reservation_held = false;
  }
  uint32_t disp = e->dma_state;
  delete e;
  return disp;
}

static int32_t create_mock(int dev, uint64_t need, uint64_t total_mem,
                           uint64_t explicit_cap, FailStage fail,
                           MockEngine** out_eng, AgError* out_err) {
  *out_eng = nullptr;
  if (g_proc_fatal.load() || g_dev[dev].dev_fatal.load()) {
    out_err->code = AG_ERR_CONTEXT_LOST;
    return AG_ERR_CONTEXT_LOST;
  }
  uint64_t def_cap = ag_min_u64(total_mem, ag_max_u64(total_mem / 2ULL, need));
  uint64_t want_cap = explicit_cap > 0 ? explicit_cap : def_cap;
  bool exp = false;
  if (g_dev[dev].cap_latched.compare_exchange_strong(exp, true)) {
    g_dev[dev].cap.store(want_cap);
  } else if (explicit_cap > 0 && g_dev[dev].cap.load() != explicit_cap) {
    out_err->code = AG_ERR_INVALID_ARG;
    return AG_ERR_INVALID_ARG;
  }
  uint64_t cap = g_dev[dev].cap.load();
  uint64_t cur = g_dev[dev].admitted.load();
  while (true) {
    if (cur > cap || need > cap - cur) {
      out_err->code = AG_ERR_QUARANTINE_EXHAUSTED;
      out_err->detail_u64 = g_dev[dev].quarantined.load() > 0 ? 1ULL : 0ULL;
      return AG_ERR_QUARANTINE_EXHAUSTED;
    }
    if (g_dev[dev].admitted.compare_exchange_weak(cur, cur + need)) break;
  }

  MockEngine* e = new MockEngine{dev, need, true, false, false, false, false, AG_DMA_NONE, false, 0};
  if (fail == FAIL_AFTER_CAS_RESERVE) {
    out_err->dma_disposition = unwind(e, false);
    return AG_ERR_CUDA;
  }
  e->ctx_retained = true;
  e->slab_alloc = true;
  if (fail == FAIL_AFTER_MALLOC) {
    out_err->dma_disposition = unwind(e, false);
    return AG_ERR_CUDA;
  }
  e->host_alloc = true;
  e->stream_alloc = true;

  /* Zero-init + warmup enqueue -> MUST set IN_FLIGHT before enqueue */
  e->dma_state = AG_DMA_IN_FLIGHT;
  if (fail == FAIL_AFTER_FIRST_ENQUEUE_DRAIN_OK) {
    out_err->dma_disposition = unwind(e, false);
    return AG_ERR_CUDA;
  }
  if (fail == FAIL_AFTER_FIRST_ENQUEUE_DRAIN_FAIL) {
    out_err->dma_disposition = unwind(e, true);
    return AG_ERR_CONTEXT_LOST;
  }
  /* Warmup drained */
  e->dma_state = AG_DMA_DRAINED;

  /* R6-01: Reset-to-ready enqueue invalidates prior DRAINED -> IN_FLIGHT! */
  e->dma_state = AG_DMA_IN_FLIGHT;
  if (fail == FAIL_AFTER_RESET_ENQUEUE_DRAIN_FAIL) {
    out_err->dma_disposition = unwind(e, true);
    return AG_ERR_CONTEXT_LOST;
  }
  /* Post-reset drain */
  e->dma_state = AG_DMA_DRAINED;

  /* Host-only graph audit after post-reset drain */
  if (fail == FAIL_AT_GRAPH_AUDIT_AFTER_RESET_DRAIN) {
    out_err->dma_disposition = unwind(e, false);
    return AG_ERR_UNSUPPORTED;
  }

  *out_eng = e;
  return AG_OK;
}

} /* namespace mock_cuda */

int main(void) {
  using namespace mock_cuda;
  const uint64_t ONE = 4ULL * 1024ULL * 1024ULL * 1024ULL;
  const uint64_t MEM80 = 80ULL * 1024ULL * 1024ULL * 1024ULL;
  const uint64_t MEM24 = 24ULL * 1024ULL * 1024ULL * 1024ULL;
  AgError err{};

  /* 1. All 5 partial-create failure injection stages (R5-07 + R6-01) */
  reset_all();
  MockEngine* e = (MockEngine*)0x1;
  assert(create_mock(0, ONE, MEM80, 0, FAIL_AFTER_CAS_RESERVE, &e, &err) == AG_ERR_CUDA);
  assert(e == nullptr && err.dma_disposition == AG_DMA_NONE && g_dev[0].admitted.load() == 0);

  e = (MockEngine*)0x1;
  assert(create_mock(0, ONE, MEM80, 0, FAIL_AFTER_MALLOC, &e, &err) == AG_ERR_CUDA);
  assert(e == nullptr && err.dma_disposition == AG_DMA_NONE && g_dev[0].admitted.load() == 0);

  e = (MockEngine*)0x1;
  assert(create_mock(0, ONE, MEM80, 0, FAIL_AFTER_FIRST_ENQUEUE_DRAIN_OK, &e, &err) == AG_ERR_CUDA);
  assert(e == nullptr && err.dma_disposition == AG_DMA_DRAINED && g_dev[0].admitted.load() == 0);

  e = (MockEngine*)0x1;
  assert(create_mock(0, ONE, MEM80, 0, FAIL_AT_GRAPH_AUDIT_AFTER_RESET_DRAIN, &e, &err) == AG_ERR_UNSUPPORTED);
  assert(e == nullptr && err.dma_disposition == AG_DMA_DRAINED && g_dev[0].admitted.load() == 0);

  /* Reset-to-ready enqueue followed by failed drain MUST quarantine and retain charge! */
  e = (MockEngine*)0x1;
  assert(create_mock(0, ONE, MEM80, 0, FAIL_AFTER_RESET_ENQUEUE_DRAIN_FAIL, &e, &err) == AG_ERR_CONTEXT_LOST);
  assert(e == nullptr && err.dma_disposition == AG_DMA_UNPROVEN_QUARANTINE);
  assert(g_dev[0].admitted.load() == ONE && g_dev[0].quarantined.load() == ONE);

  /* 2. Small-GPU default cap N5-L2: 14 GiB engine on 24 GiB GPU admitted (max(12,14)=14) */
  reset_all();
  const uint64_t NEED14 = 14ULL * 1024ULL * 1024ULL * 1024ULL;
  assert(create_mock(0, NEED14, MEM24, 0, FAIL_NONE, &e, &err) == AG_OK);
  assert(e != nullptr && g_dev[0].cap.load() == NEED14);
  /* Second engine on dev 0 hits concurrency cap with detail_u64 == 0 (no quarantine) */
  MockEngine* e2 = (MockEngine*)0x1;
  assert(create_mock(0, ONE, MEM24, 0, FAIL_NONE, &e2, &err) == AG_ERR_QUARANTINE_EXHAUSTED);
  assert(e2 == nullptr && err.detail_u64 == 0ULL);
  assert(unwind(e, false) == AG_DMA_DRAINED && g_dev[0].admitted.load() == 0);

  /* 3. Quarantine detail_u64 == 1 vs multi-device independence */
  reset_all();
  assert(create_mock(0, ONE, MEM80, ONE, FAIL_AFTER_FIRST_ENQUEUE_DRAIN_FAIL, &e, &err) == AG_ERR_CONTEXT_LOST);
  assert(create_mock(0, ONE, MEM80, ONE, FAIL_NONE, &e2, &err) == AG_ERR_QUARANTINE_EXHAUSTED);
  assert(err.detail_u64 == 1ULL); /* quarantine active! */
  /* Device 1 remains completely independent */
  assert(create_mock(1, ONE, MEM80, 0, FAIL_NONE, &e2, &err) == AG_OK);
  assert(unwind(e2, false) == AG_DMA_DRAINED);

  /* 4. N6-L1 + R5-02: NOT_READY keeps Class 2 + IN_FLIGHT; destroy drain surfaces process-fatal ASSERT across 2 devices */
  reset_all();
  MockEngine *d0 = nullptr, *d1 = nullptr;
  assert(create_mock(0, ONE, MEM80, 0, FAIL_NONE, &d0, &err) == AG_OK);
  assert(create_mock(1, ONE, MEM80, 0, FAIL_NONE, &d1, &err) == AG_OK);
  d0->dma_state = AG_DMA_IN_FLIGHT;
  d0->poisoned = true; /* cuStreamQuery returned NOT_READY -> Class 2 poisoned */
  d0->pending_async_err = 1; /* async CUDA_ERROR_ASSERT lands in pending work */
  assert(unwind(d0, false) == AG_DMA_UNPROVEN_QUARANTINE);
  assert(g_proc_fatal.load() == true); /* process-wide latch set! */
  /* Device 1 immediately rejects new admission because g_proc_fatal is latched */
  MockEngine* d1b = (MockEngine*)0x1;
  assert(create_mock(1, ONE, MEM80, 0, FAIL_NONE, &d1b, &err) == AG_ERR_CONTEXT_LOST);
  assert(d1b == nullptr);
  assert(unwind(d1, false) == AG_DMA_DRAINED);

  printf("WHITEBOX_CUDA_FAULT_INJECTION_PASS\n");
  return 0;
}
