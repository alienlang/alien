#include "alien_dw_gpu_cuda.h"
#include "test_dw_gpu_regress.cuh"
#include "dw_guards.h"
#define DW_CHECK(cond) do { if (!(cond)) { fprintf(stderr, "FAIL %s:%d: %s\n", __FILE__, __LINE__, #cond); exit(1); } } while (0)
#include <math.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

static DwConfig make_live_cfg(uint32_t vec_dtype, uint32_t rr, uint32_t ivf_b) {
  DwConfig c;
  memset(&c, 0, sizeof(c));
  c.abi_version = DW_GPU_ABI_VERSION;
  c.struct_size = (uint32_t)sizeof(DwConfig);
  c.max_col_slots = 16u;
  c.max_rows_per_slot = 8192u;
  c.max_col_elem_bytes = 8u;
  c.max_hash_tables = 4u;
  c.max_hash_partitions = 16u;
  c.max_hash_key_bytes = 4u;
  c.max_groups = 1024u;
  c.max_build_rows[0] = 4096u;
  c.max_build_rows[1] = 4096u;
  c.vec_dtype = vec_dtype;
  if (vec_dtype != DW_TYPE_NONE) {
    c.max_vec_n = 1024u;
    c.max_vec_d = 128u;
    c.max_queries = 16u;
    c.max_k = 16u;
    c.max_r = 32u;
    c.max_nlist = 16u;
    c.max_m_sub = 16u;
    c.max_graph_deg = 32u;
    c.max_upper_levels = 0u;
    c.max_upper_nodes = 0u;
    c.max_upper_edges = 0u;
    c.max_graph_visited_cap = 256u;
    c.max_itopk = 32u;
    c.max_search_width = 4u;
    c.rerank_fp32_enabled = rr;
    c.ivfpq_build_enabled = ivf_b;
  }
  c.staging_bytes = 256u * 1024u;
  return c;
}

static float cpu_canonical_l2(const float *q, const float *x, uint32_t dim, uint32_t d_pad) {
  float lane[32] = {0};
  for (uint32_t l = 0u; l < 32u; ++l) {
    float acc = 0.0f;
    for (uint32_t i = l; i < d_pad; i += 32u) {
      float d = (i < dim) ? (q[i] - x[i]) : 0.0f;
      acc = fmaf(d, d, acc);
    }
    lane[l] = acc;
  }
  for (uint32_t off = 16u; off > 0u; off >>= 1) {
    for (uint32_t l = 0u; l < off; ++l) lane[l] += lane[l + off];
  }
  return isnan(lane[0]) ? NAN : lane[0];
}

static void test_relational_suite(DwEngine *eng) {
  const uint32_t N = 5000u;
  int32_t *col0 = (int32_t *)malloc(N * sizeof(int32_t));
  uint32_t *val0 = (uint32_t *)calloc((N + 31u) / 32u, sizeof(uint32_t));
  uint32_t *out_idx = (uint32_t *)malloc(N * sizeof(uint32_t));
  uint32_t exp_cnt = 0u;
  for (uint32_t i = 0u; i < N; ++i) {
    col0[i] = (int32_t)(i % 100u) - 50;
    if ((i % 7u) != 0u) val0[i >> 5] |= (1u << (i & 31u));
    if (((i % 7u) != 0u && col0[i] >= 10 && col0[i] <= 30)) exp_cnt++;
  }
  DW_CHECK(dw_col_upload(eng, 0u, col0, N * 4u, val0, ((N + 31u) / 32u) * 4u, N, DW_TYPE_I32) == DW_OK);
  /* Filter default 3-step zero-spin + out_cap overflow check */
  DwFilterSpec fs;
  memset(&fs, 0, sizeof(fs));
  fs.abi_version = DW_GPU_ABI_VERSION;
  fs.struct_size = (uint32_t)sizeof(DwFilterSpec);
  fs.n_preds = 1u;
  fs.out_idx_col = 1u;
  fs.col_ids[0] = 0u;
  fs.op_codes[0] = DW_PRED_BETWEEN;
  fs.n_rows = N;
  fs.out_cap = 5u;
  fs.u_lo[0] = (uint64_t)(int64_t)10;
  fs.u_hi[0] = (uint64_t)(int64_t)30;
  uint64_t got_cnt = 0u;
  DW_CHECK(dw_op_filter_scan(eng, &fs, &got_cnt, NULL) == DW_ERR_OUT_CAPACITY);
  DW_CHECK(got_cnt == exp_cnt);
  fs.out_cap = N;
  DW_CHECK(dw_op_filter_scan(eng, &fs, &got_cnt, NULL) == DW_OK);
  DW_CHECK(got_cnt == exp_cnt);
  uint64_t dl_n = 0u; uint32_t dl_dt = 0u;
  DW_CHECK(dw_col_download(eng, 1u, out_idx, N * 4u, NULL, 0u, &dl_n, &dl_dt) == DW_OK);
  uint32_t k = 0u;
  for (uint32_t i = 0u; i < N; ++i) {
    if ((i % 7u) != 0u && col0[i] >= 10 && col0[i] <= 30) DW_CHECK(out_idx[k++] == i);
  }
  /* Opt-in DW_FLAG_ENABLE_LOOKBACK parity */
  fs.flags = DW_FLAG_ENABLE_LOOKBACK;
  DW_CHECK(dw_op_filter_scan(eng, &fs, &got_cnt, NULL) == DW_OK);
  DW_CHECK(got_cnt == exp_cnt);

  /* Radix sort: SQL canonical with signed zero & nullable payload + invalid u32 flag rejection */
  float fkeys[8] = {1.0f, -0.0f, 0.0f, -2.5f, NAN, 3.0f, -0.0f, 0.5f};
  uint32_t fvals[8] = {10, 20, 30, 40, 50, 60, 70, 80};
  uint32_t fvv[1] = {0x55u}; /* alternating valid bits */
  DW_CHECK(dw_col_upload(eng, 2u, fkeys, sizeof(fkeys), NULL, 0u, 8u, DW_TYPE_F32) == DW_OK);
  DW_CHECK(dw_col_upload(eng, 3u, fvals, sizeof(fvals), fvv, 4u, 8u, DW_TYPE_U32) == DW_OK);
  DwSortSpec ss;
  memset(&ss, 0, sizeof(ss));
  ss.abi_version = DW_GPU_ABI_VERSION;
  ss.struct_size = (uint32_t)sizeof(DwSortSpec);
  ss.in_key_col = 3u; ss.out_key_col = 4u; ss.n_rows = 8u;
  ss.sort_flags = DW_SORT_SQL_CANONICAL | DW_SORT_CANONICAL_OUTPUT;
  DW_CHECK(dw_op_radix_sort(eng, &ss, NULL) == DW_ERR_INVALID_ARG); /* u32 canonical rejected */
  ss.in_key_col = 2u; ss.in_val_col = 3u; ss.out_key_col = 4u; ss.out_val_col = 5u;
  ss.has_val = 1u;
  DW_CHECK(dw_op_radix_sort(eng, &ss, NULL) == DW_OK);
  uint32_t sk_bits[8] = {0}, sv_out[8] = {0}, svv_out[1] = {0};
  DW_CHECK(dw_col_download(eng, 4u, sk_bits, 32u, NULL, 0u, &dl_n, &dl_dt) == DW_OK);
  DW_CHECK(dw_col_download(eng, 5u, sv_out, 32u, svv_out, 4u, &dl_n, &dl_dt) == DW_OK);
  /* -2.5 (40), 0.0 (20), 0.0 (30), 0.0 (70), 0.5 (80), 1.0 (10), 3.0 (60), NaN (50) */
  DW_CHECK(sv_out[0] == 40u && sv_out[1] == 20u && sv_out[2] == 30u && sv_out[3] == 70u && sv_out[7] == 50u);
  DW_CHECK(sk_bits[1] == 0x00000000u && sk_bits[3] == 0x00000000u); /* -0.0 canonicalized to +0.0! */

  /* Hash Join: sentinel UINT32_MAX + LEFT_OUTER + unique_keys duplicate rejection */
  uint32_t bkeys[4] = {10u, DW_EMPTY_KEY_32, 20u, 10u};
  uint32_t pkeys[4] = {DW_EMPTY_KEY_32, 99u, 10u, 20u};
  DW_CHECK(dw_col_upload(eng, 6u, bkeys, 16u, NULL, 0u, 4u, DW_TYPE_U32) == DW_OK);
  DW_CHECK(dw_col_upload(eng, 7u, pkeys, 16u, NULL, 0u, 4u, DW_TYPE_U32) == DW_OK);
  DwJoinBuildSpec jbs;
  memset(&jbs, 0, sizeof(jbs));
  jbs.abi_version = DW_GPU_ABI_VERSION; jbs.struct_size = (uint32_t)sizeof(jbs);
  jbs.table_slot = 0u; jbs.build_key_col = 6u; jbs.n_build = 4u; jbs.unique_keys = 1u;
  DW_CHECK(dw_op_hash_join_build(eng, &jbs, NULL) == DW_ERR_DUPLICATE_KEY);
  jbs.unique_keys = 0u; jbs.exec_flags = DW_FLAG_DETERMINISTIC;
  DW_CHECK(dw_op_hash_join_build(eng, &jbs, NULL) == DW_OK);
  DwJoinProbeSpec jps;
  memset(&jps, 0, sizeof(jps));
  jps.abi_version = DW_GPU_ABI_VERSION; jps.struct_size = (uint32_t)sizeof(jps);
  jps.table_slot = 0u; jps.probe_key_col = 7u;
  jps.out_probe_row_col = 8u; jps.out_build_row_col = 9u;
  jps.join_mode = DW_JOIN_LEFT_OUTER; jps.n_probe = 4u; jps.out_cap = 16u;
  uint64_t n_m = 0u;
  DW_CHECK(dw_op_hash_join_probe(eng, &jps, &n_m, NULL) == DW_OK);
  DW_CHECK(n_m == 5u); /* p0->b1, p1->NULL, p2->b0,b3, p3->b2 */
  uint32_t pr[8], br[8];
  DW_CHECK(dw_col_download(eng, 8u, pr, 32u, NULL, 0u, &dl_n, &dl_dt) == DW_OK);
  DW_CHECK(dw_col_download(eng, 9u, br, 32u, NULL, 0u, &dl_n, &dl_dt) == DW_OK);
  DW_CHECK(pr[0] == 0u && br[0] == 1u && pr[1] == 1u && br[1] == DW_NULL_ROW);
  DW_CHECK(pr[2] == 2u && br[2] == 0u && pr[3] == 2u && br[3] == 3u);

  /* Group-By: 128-bit SUM(i64) overflow rejection + all-NULL validity 0 */
  uint32_t gkeys[3] = {1u, 1u, 2u};
  int64_t gvals[3] = {INT64_MAX, 5LL, 42LL};
  uint32_t gvv[1] = {0x3u}; /* row 2 (key=2) has NULL value! */
  DW_CHECK(dw_col_upload(eng, 10u, gkeys, 12u, NULL, 0u, 3u, DW_TYPE_U32) == DW_OK);
  DW_CHECK(dw_col_upload(eng, 11u, gvals, 24u, gvv, 4u, 3u, DW_TYPE_I64) == DW_OK);
  DwAggSpec as;
  memset(&as, 0, sizeof(as));
  as.abi_version = DW_GPU_ABI_VERSION; as.struct_size = (uint32_t)sizeof(as);
  as.key_col = 10u; as.out_key_col = 12u; as.n_aggs = 2u;
  as.val_cols[0] = 11u; as.out_val_cols[0] = 13u; as.agg_ops[0] = DW_AGG_SUM;
  as.val_cols[1] = 11u; as.out_val_cols[1] = 14u; as.agg_ops[1] = DW_AGG_COUNT_COL;
  as.n_rows = 3u; as.out_cap = 8u;
  uint64_t ng = 0u;
  DW_CHECK(dw_op_hash_groupby(eng, &as, &ng, NULL) == DW_ERR_OVERFLOW);
  gvals[0] = 100LL;
  DW_CHECK(dw_col_upload(eng, 11u, gvals, 24u, gvv, 4u, 3u, DW_TYPE_I64) == DW_OK);
  DW_CHECK(dw_op_hash_groupby(eng, &as, &ng, NULL) == DW_OK);
  DW_CHECK(ng == 2u);
  uint32_t ok[4] = {0}, ovv[1] = {0}; int64_t osum[4] = {0}, ocnt[4] = {0};
  DW_CHECK(dw_col_download(eng, 12u, ok, 16u, NULL, 0u, &dl_n, &dl_dt) == DW_OK);
  DW_CHECK(dw_col_download(eng, 13u, osum, 32u, ovv, 4u, &dl_n, &dl_dt) == DW_OK);
  DW_CHECK(dw_col_download(eng, 14u, ocnt, 32u, NULL, 0u, &dl_n, &dl_dt) == DW_OK);
  for (uint32_t i = 0u; i < 2u; ++i) {
    if (ok[i] == 1u) { DW_CHECK(osum[i] == 105LL && ocnt[i] == 2LL && ((ovv[0] >> i) & 1u) == 1u); }
    else { DW_CHECK(ok[i] == 2u && ocnt[i] == 0LL && ((ovv[0] >> i) & 1u) == 0u); }
  }

  /* TPC-H Q6 parity */
  int32_t sd[4] = {8800, 8800, 9200, 8800};
  double disc[4] = {0.06, 0.08, 0.06, 0.05};
  double qty[4] = {10.0, 10.0, 10.0, 20.0};
  double ext[4] = {100.0, 200.0, 300.0, 50.0};
  DW_CHECK(dw_col_upload(eng, 0u, sd, 16u, NULL, 0u, 4u, DW_TYPE_I32) == DW_OK);
  DW_CHECK(dw_col_upload(eng, 1u, disc, 32u, NULL, 0u, 4u, DW_TYPE_F64) == DW_OK);
  DW_CHECK(dw_col_upload(eng, 2u, qty, 32u, NULL, 0u, 4u, DW_TYPE_F64) == DW_OK);
  DW_CHECK(dw_col_upload(eng, 3u, ext, 32u, NULL, 0u, 4u, DW_TYPE_F64) == DW_OK);
  DwQuerySpec qs;
  memset(&qs, 0, sizeof(qs));
  qs.abi_version = DW_GPU_ABI_VERSION; qs.struct_size = (uint32_t)sizeof(qs);
  qs.query_id = DW_QUERY_TPCH_Q6; qs.n_rows = 4u; qs.out_cap = 1u;
  qs.in_cols[0] = 0u; qs.in_cols[1] = 1u; qs.in_cols[2] = 2u; qs.in_cols[3] = 3u;
  qs.out_cols[0] = 4u;
  uint64_t qr = 0u;
  DW_CHECK(dw_op_tpch_query(eng, &qs, &qr, NULL) == DW_OK && qr == 1u);
  double rev = 0.0;
  DW_CHECK(dw_col_download(eng, 4u, &rev, 8u, NULL, 0u, &dl_n, &dl_dt) == DW_OK);
  DW_CHECK(fabs(rev - (100.0 * 0.06 + 50.0 * 0.05)) < 1e-12);
  free(col0); free(val0); free(out_idx);
}

static void test_vector_suite(DwEngine *eng) {
  /* Canonical FP32 Exact L2 bit-exact parity + flat degree-32 CAGRA + 2-list Residual-IP IVF-PQ */
  const uint32_t N = 64u, Q = 2u, D = 16u, K = 5u;
  float base[64 * 16], qry[2 * 16];
  for (uint32_t i = 0u; i < N * D; ++i) base[i] = (float)((int)(i * 17u % 31u) - 15) * 0.25f;
  for (uint32_t i = 0u; i < Q * D; ++i) qry[i] = (float)((int)(i * 13u % 29u) - 14) * 0.25f;
  DW_CHECK(dw_vec_upload_base(eng, base, sizeof(base), N, D, D, DW_TYPE_F32, NULL, 0u) == DW_OK);
  DW_CHECK(dw_vec_upload_queries(eng, qry, sizeof(qry), Q, D, D, DW_TYPE_F32, NULL, 0u) == DW_OK);
  DwVecExactSpec es;
  memset(&es, 0, sizeof(es));
  es.abi_version = DW_GPU_ABI_VERSION; es.struct_size = (uint32_t)sizeof(es);
  es.n = N; es.q = Q; es.dim = D; es.k = K; es.metric = DW_METRIC_L2;
  DW_CHECK(dw_vec_exact_search(eng, &es, NULL) == DW_OK);
  float dists[10]; uint32_t ids[10]; uint32_t oq = 0u, ok = 0u;
  DW_CHECK(dw_vec_download_results(eng, dists, 10u, ids, 10u, &oq, &ok) == DW_OK);
  DW_CHECK(oq == Q && ok == K);
  for (uint32_t q = 0u; q < Q; ++q) {
    float best = cpu_canonical_l2(&qry[q * D], &base[ids[q * K] * D], D, D);
    DW_CHECK(dists[q * K] == best); /* bit-exact max_delta == 0! */
  }
  /* Flat degree-32 CAGRA with max_upper_nodes == 0! */
  uint32_t adj[64 * 32];
  for (uint32_t i = 0u; i < N; ++i) {
    for (uint32_t d = 0u; d < 32u; ++d) adj[i * 32u + d] = (i + d + 1u) % N;
  }
  DW_CHECK(dw_vec_graph_load(eng, 32u, 0u, 0u, 0u, 0u, adj, N * 32u,
                           NULL, 0u, NULL, 0u, NULL, 0u, NULL, 0u, NULL, 0u) == DW_OK);
  DwGraphSearchSpec gs;
  memset(&gs, 0, sizeof(gs));
  gs.abi_version = DW_GPU_ABI_VERSION; gs.struct_size = (uint32_t)sizeof(gs);
  gs.n = N; gs.q = Q; gs.dim = D; gs.k = K; gs.itopk = 16u; gs.search_width = 2u;
  gs.max_steps = 8u; gs.metric = DW_METRIC_L2; gs.seed_mode = DW_SEED_MEDOID;
  DW_CHECK(dw_vec_graph_search(eng, &gs, NULL) == DW_OK);
  DW_CHECK(dw_vec_download_results(eng, dists, 10u, ids, 10u, &oq, &ok) == DW_OK);
  DW_CHECK(oq == Q && ok == K && ids[0] < N);

  /* 2-list Residual-IP IVF-PQ test where <q, centroid_c> flips global winner + import-only Build rejection */
  float cents[2 * 16] = {0}, cbs[256 * 16] = {0};
  cents[0] = 1.0f; cents[16] = 10.0f; /* list 1 centroid dot = 10x list 0! */
  uint32_t offs[3] = {0u, 32u, 64u}, lens[2] = {1u, 1u}, pids[64];
  uint8_t codes[64 * 4] = {0};
  for (uint32_t i = 0u; i < 64u; ++i) pids[i] = DW_NULL_ROW;
  pids[0] = 0u; pids[32] = 1u;
  DW_CHECK(dw_vec_ivfpq_load_prebuilt(eng, 2u, 4u, DW_METRIC_IP, 0u, DW_IVF_RESIDUAL,
                                    cents, 32u, cbs, 256u * 16u, offs, 3u, lens, 2u,
                                    codes, 64u * 4u, pids, 64u) == DW_OK);
  /* Import-only plan (ivfpq_build_enabled == 0) MUST reject Build without invalidating index! */
  DW_CHECK(dw_vec_ivfpq_build(eng, 2u, 4u, DW_METRIC_IP, 0u, DW_IVF_RESIDUAL, 5u, 1u, NULL) ==
         DW_ERR_PLAN_INVALID);
  float q_ip[16] = {0}; q_ip[0] = 1.0f;
  DW_CHECK(dw_vec_upload_queries(eng, q_ip, sizeof(q_ip), 1u, D, D, DW_TYPE_F32, NULL, 0u) == DW_OK);
  DwIvfPqSearchSpec is;
  memset(&is, 0, sizeof(is));
  is.abi_version = DW_GPU_ABI_VERSION; is.struct_size = (uint32_t)sizeof(is);
  is.n = N; is.q = 1u; is.dim = D; is.k = 2u; is.r = 2u; is.nprobe = 2u; is.metric = DW_METRIC_IP;
  DW_CHECK(dw_vec_ivfpq_search(eng, &is, NULL) == DW_OK);
  DW_CHECK(dw_vec_download_results(eng, dists, 10u, ids, 10u, &oq, &ok) == DW_OK);
  DW_CHECK(ids[0] == 1u && fabs(dists[0] - 10.0f) < 1e-5f && ids[1] == 0u);
}

static void test_quant_int8_adjacent_scales(void) {
  DwConfig c = make_live_cfg(DW_TYPE_I8, 0u, 0u);
  DwEngine *eng = NULL;
  DW_CHECK(dw_engine_create(&c, &eng) == DW_OK);
  int8_t b[2] = {1, 1}, q[1] = {1};
  float bsc[2] = {1e12f, nextafterf(1e12f, 0.0f)}, qsc[1] = {1e12f};
  DW_CHECK(dw_vec_upload_base(eng, b, 2u, 2u, 1u, 1u, DW_TYPE_I8, bsc, 2u) == DW_OK);
  DW_CHECK(dw_vec_upload_queries(eng, q, 1u, 1u, 1u, 1u, DW_TYPE_I8, qsc, 1u) == DW_OK);
  DwVecExactSpec es;
  memset(&es, 0, sizeof(es));
  es.abi_version = DW_GPU_ABI_VERSION; es.struct_size = (uint32_t)sizeof(es);
  es.n = 2u; es.q = 1u; es.dim = 1u; es.k = 2u; es.metric = DW_METRIC_L2;
  DW_CHECK(dw_vec_exact_search(eng, &es, NULL) == DW_OK);
  float d[2]; uint32_t id[2], oq, ok;
  DW_CHECK(dw_vec_download_results(eng, d, 2u, id, 2u, &oq, &ok) == DW_OK);
  /* Identical decoded vector A (id 0) MUST score exact 0.0f and beat B (id 1)! */
  DW_CHECK(id[0] == 0u && d[0] == 0.0f && id[1] == 1u && d[1] > 0.0f);
  dw_engine_destroy(eng);
}

int main(void) {
  DwConfig c = make_live_cfg(DW_TYPE_F32, 0u, 0u);
  DwEngine *eng = NULL;
  DW_CHECK(dw_engine_create(&c, &eng) == DW_OK);
  DwVramStats vs;
  memset(&vs, 0, sizeof(vs));
  vs.abi_version = DW_GPU_ABI_VERSION; vs.struct_size = (uint32_t)sizeof(vs);
  DW_CHECK(dw_engine_get_vram_stats(eng, &vs) == DW_OK);
  printf("AlienDW-GPU Live GPU: sm_%u%u, SMs=%u, optin_smem=%u B, slab=%llu B\n",
         vs.sm_major, vs.sm_minor, vs.sm_count, vs.max_optin_smem_bytes,
         (unsigned long long)vs.total_slab_bytes);
  test_relational_suite(eng);
  test_vector_suite(eng);
  dw_engine_destroy(eng);
  test_quant_int8_adjacent_scales();
  run_audit_regressions();
  printf("LIVE_DW_GPU_ALL_TESTS_PASS\n");
  return 0;
}
