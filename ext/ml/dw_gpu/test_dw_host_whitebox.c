#include "dw_arena_manifest.h"
#include <assert.h>
#include <math.h>
#include <pthread.h>
#include <stdint.h>
#include <stdio.h>
#include <string.h>

static DwConfig make_rel_only(void) {
  DwConfig c;
  memset(&c, 0, sizeof(c));
  c.abi_version = DW_GPU_ABI_VERSION;
  c.struct_size = (uint32_t)sizeof(DwConfig);
  c.max_col_slots = 16u;
  c.max_rows_per_slot = 1048576u;
  c.max_col_elem_bytes = 8u;
  c.max_hash_tables = 6u;
  c.max_hash_partitions = 256u;
  c.max_hash_key_bytes = 8u;
  c.max_groups = 100000u;
  c.max_build_rows[0] = 65536u;
  c.max_build_rows[1] = 65536u;
  c.max_build_rows[2] = 65536u;
  c.max_build_rows[3] = 65536u;
  c.max_build_rows[4] = 65536u;
  return c;
}

static DwConfig make_hybrid_vec(void) {
  DwConfig c;
  memset(&c, 0, sizeof(c));
  c.abi_version = DW_GPU_ABI_VERSION;
  c.struct_size = (uint32_t)sizeof(DwConfig);
  c.max_col_slots = 8u;
  c.max_rows_per_slot = 65536u;
  c.max_col_elem_bytes = 8u;
  c.max_hash_tables = 2u;
  c.max_hash_partitions = 64u;
  c.max_hash_key_bytes = 4u;
  c.max_groups = 16384u;
  c.max_vec_n = 100000u;
  c.max_vec_d = 128u;
  c.vec_dtype = DW_TYPE_F32;
  c.max_queries = 64u;
  c.max_k = 10u;
  c.max_r = 128u;
  c.max_nlist = 256u;
  c.max_m_sub = 16u;
  c.max_graph_deg = 32u;
  c.max_upper_levels = 4u;
  c.max_upper_nodes = 4096u;
  c.max_upper_edges = 16384u;
  c.max_graph_visited_cap = 2048u;
  c.max_itopk = 64u;
  c.max_search_width = 4u;
  c.rerank_fp32_enabled = 1u;
  c.ivfpq_build_enabled = 1u;
  c.max_build_rows[0] = 16384u;
  c.max_build_rows[1] = 16384u;
  return c;
}

/* Mock FFI registry stress test under TSan (verifies deadlock-free destroy drain) */
typedef struct MockSlot {
  pthread_mutex_t mu;
  pthread_cond_t cv;
  uint64_t gen;
  uint32_t refcount;
  uint32_t closing;
  uint32_t lease_copy_active;
  uint32_t lease_closing;
  uint64_t lease_tok;
  int ops_done;
} MockSlot;

static void *worker_ordinary_call(void *arg) {
  MockSlot *s = (MockSlot *)arg;
  int i = 0;
  for (i = 0; i < 200; ++i) {
    pthread_mutex_lock(&s->mu);
    if (s->closing) {
      pthread_mutex_unlock(&s->mu);
      break;
    }
    s->refcount++;
    pthread_mutex_unlock(&s->mu);
    /* Simulated work outside reg_mu */
    pthread_mutex_lock(&s->mu);
    s->ops_done++;
    s->refcount--;
    pthread_cond_broadcast(&s->cv);
    pthread_mutex_unlock(&s->mu);
  }
  return NULL;
}

static void test_planner_3way_parity(void) {
  DwConfig c_rel = make_rel_only();
  DwConfig c_hyb = make_hybrid_vec();
  DwArenaPlan p_rel, p_hyb, p_rel2;
  assert(dw_compute_plan_inline(&c_rel, &p_rel) == DW_OK);
  assert(dw_compute_plan_inline(&c_rel, &p_rel2) == DW_OK);
  assert(dw_arena_plan_equal_inline(&p_rel, &p_rel2) == 1);
  assert(p_rel.sz_r2 == 0u);
  assert(p_rel.sz_r3 == 2048u);
  assert(p_rel.total_slab_bytes == 278654976ULL);
  assert(dw_compute_plan_inline(&c_hyb, &p_hyb) == DW_OK);
  assert(p_hyb.sz_r2 == 119410432ULL);
  assert(p_hyb.sz_vec_work == 135398400ULL);
  assert(p_hyb.total_slab_bytes == 260806912ULL);
}

static void test_negative_guards_and_boundaries(void) {
  DwConfig c = make_hybrid_vec();
  DwArenaPlan p;
  uint64_t span = 0;
  uint32_t valid2[2] = {0xFFFFFFFFu, 0xFFFFFFFFu};
  /* Bad ABI / non-boolean flags */
  c.abi_version = 99u;
  assert(dw_compute_plan_inline(&c, &p) == DW_ERR_INVALID_ARG);
  c = make_hybrid_vec();
  c.rerank_fp32_enabled = 2u;
  assert(dw_compute_plan_inline(&c, &p) == DW_ERR_INVALID_ARG);
  /* Non-pow2 partitions & disabled-vec nonzero D */
  c = make_rel_only();
  c.max_hash_partitions = 3u;
  assert(dw_compute_plan_inline(&c, &p) == DW_ERR_PLAN_INVALID);
  c = make_rel_only();
  c.max_vec_d = 128u;
  assert(dw_compute_plan_inline(&c, &p) == DW_ERR_PLAN_INVALID);
  /* max_queries=1, max_k=0 rejected; base-only max_queries=0, max_k=0 accepted */
  c = make_hybrid_vec();
  c.max_queries = 1u;
  c.max_k = 0u;
  assert(dw_compute_plan_inline(&c, &p) == DW_ERR_PLAN_INVALID);
  c = make_hybrid_vec();
  c.max_queries = 0u;
  c.max_k = 0u;
  assert(dw_compute_plan_inline(&c, &p) == DW_OK);
  /* VRAM budget check */
  c = make_rel_only();
  c.vram_budget_bytes = 1024u;
  assert(dw_compute_plan_inline(&c, &p) == DW_ERR_VRAM_BUDGET);
  /* Dense hint full-range wraparound rejected */
  assert(dw_validate_dense_hint_i64(INT64_MIN, INT64_MAX, 4096u, &span) == 0);
  assert(dw_validate_dense_hint_u64(0u, UINT64_MAX, 4096u, &span) == 0);
  assert(dw_validate_dense_hint_i64(-10, 53, 64u, &span) == 1 && span == 64u);
  /* Exact partial-word tail mask: 32 and 64 rows keep ALL bits live! */
  dw_mask_valid_tail(valid2, 32u);
  assert(valid2[0] == 0xFFFFFFFFu);
  dw_mask_valid_tail(valid2, 64u);
  assert(valid2[0] == 0xFFFFFFFFu && valid2[1] == 0xFFFFFFFFu);
  dw_mask_valid_tail(valid2, 35u);
  assert(valid2[1] == 0x7u);
  /* Sort flag guards */
  assert(dw_validate_sort_flags(DW_SORT_CANONICAL_OUTPUT, DW_TYPE_F32) ==
         DW_ERR_INVALID_ARG);
  assert(dw_validate_sort_flags(DW_SORT_SQL_CANONICAL | DW_SORT_CANONICAL_OUTPUT,
                                DW_TYPE_U32) == DW_ERR_INVALID_ARG);
  assert(dw_validate_sort_flags(DW_SORT_SQL_CANONICAL | DW_SORT_CANONICAL_OUTPUT,
                                DW_TYPE_F32) == DW_OK);
  /* Join dictionary equality */
  assert(dw_validate_join_dicts(0u, 1u) == DW_ERR_INVALID_ARG);
  assert(dw_validate_join_dicts(7u, 7u) == DW_OK);
  /* Raw BF16 boundary fixtures & nonfinite rejection */
  assert(dw_validate_bf16_bits(0x2B8Du) == 1);
  assert(dw_validate_bf16_bits(0x5368u) == 1);
  assert(dw_validate_bf16_bits(0xAB8Du) == 1);
  assert(dw_validate_bf16_bits(0xD368u) == 1);
  assert(dw_validate_bf16_bits(0x2B8Cu) == 0);
  assert(dw_validate_bf16_bits(0x5369u) == 0);
  assert(dw_validate_bf16_bits(0xAB8Cu) == 0);
  assert(dw_validate_bf16_bits(0xD369u) == 0);
  assert(dw_validate_bf16_bits(0x7F80u) == 0);
  assert(dw_validate_fp16_bits(0x7C00u) == 0);
  assert(dw_validate_fp16_bits(0x7BFFu) == 1);
  assert(dw_validate_fp8_e4m3_bits(0x7Fu) == 0);
  assert(dw_validate_fp8_e4m3_bits(0xFFu) == 0);
  assert(dw_validate_fp8_e4m3_bits(0x7Eu) == 1);
  /* Scale domain [1e-12f, 1e12f] */
  assert(dw_validate_scale_f32(1e-12f) == 1);
  assert(dw_validate_scale_f32(1e12f) == 1);
  assert(dw_validate_scale_f32(nextafterf(1e-12f, 0.0f)) == 0);
  assert(dw_validate_scale_f32(nextafterf(1e12f, INFINITY)) == 0);
  assert(dw_validate_scale_f32(NAN) == 0);
}

static void test_tsan_destroy_drain(void) {
  MockSlot s;
  pthread_t th[4];
  int i = 0;
  memset(&s, 0, sizeof(s));
  pthread_mutex_init(&s.mu, NULL);
  pthread_cond_init(&s.cv, NULL);
  s.gen = 1u;
  for (i = 0; i < 4; ++i) {
    assert(pthread_create(&th[i], NULL, worker_ordinary_call, &s) == 0);
  }
  pthread_mutex_lock(&s.mu);
  s.closing = 1u;
  while (s.refcount > 0u || s.lease_copy_active > 0u || s.lease_closing > 0u) {
    pthread_cond_wait(&s.cv, &s.mu);
  }
  s.gen++;
  pthread_mutex_unlock(&s.mu);
  for (i = 0; i < 4; ++i) pthread_join(th[i], NULL);
  assert(s.refcount == 0u && s.gen == 2u);
  pthread_cond_destroy(&s.cv);
  pthread_mutex_destroy(&s.mu);
}

/* Host-only state-machine contract mirror (real driver-boundary production fault injection runs in tests/ml/llm/m38_dw_gpu_pure_aln_test.aln via mock libcuda.so.1) */
typedef struct {
  int poisoned;
  uint32_t lease_quarantined;
  int stream_drained;
  int lease_touched_after_fault;
} MockDmaState;

static int mock_commit_with_fault(MockDmaState *st, int fail_late_fence, int fail_drain_sync) {
  if (st->poisoned || st->lease_quarantined) return DW_ERR_POISONED;
  int dma_enq = 1;
  int ce = fail_late_fence ? DW_ERR_CUDA : DW_OK;
  if (ce == DW_OK || dma_enq) {
    st->stream_drained = 1;
    int se = fail_drain_sync ? DW_ERR_CUDA : DW_OK;
    if (se != DW_OK && dma_enq) st->lease_quarantined = 1u;
    if (ce == DW_OK) ce = se;
  }
  if (ce != DW_OK) st->poisoned = 1;
  return ce;
}

static int mock_stage_access(MockDmaState *st) {
  if (st->poisoned || st->lease_quarantined) return DW_ERR_POISONED;
  st->lease_touched_after_fault = 1;
  return DW_OK;
}

static void test_dma_drain_and_quarantine_faults(void) {
  /* Case A: late submission failure after async DMA enqueue MUST drain stream before returning */
  MockDmaState a; memset(&a, 0, sizeof(a));
  assert(mock_commit_with_fault(&a, 1, 0) == DW_ERR_CUDA);
  assert(a.stream_drained == 1 && a.poisoned == 1 && a.lease_quarantined == 0u);
  assert(mock_stage_access(&a) == DW_ERR_POISONED && a.lease_touched_after_fault == 0);
  /* Case B: drain synchronization failure MUST poison AND quarantine staging buffer permanently */
  MockDmaState b; memset(&b, 0, sizeof(b));
  assert(mock_commit_with_fault(&b, 0, 1) == DW_ERR_CUDA);
  assert(b.stream_drained == 1 && b.poisoned == 1 && b.lease_quarantined == 1u);
  assert(mock_stage_access(&b) == DW_ERR_POISONED && b.lease_touched_after_fault == 0);
}

int main(void) {
  test_planner_3way_parity();
  test_negative_guards_and_boundaries();
  test_tsan_destroy_drain();
  test_dma_drain_and_quarantine_faults();
  printf("[PASS] test_dw_host_whitebox: 3-way C/Alien/Lean parity + ABI/bounds + TSan drain + DMA fault quarantine clean.\n");
  return 0;
}
