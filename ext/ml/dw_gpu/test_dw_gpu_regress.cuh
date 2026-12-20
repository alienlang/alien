#ifndef TEST_DW_GPU_REGRESS_CUH
#define TEST_DW_GPU_REGRESS_CUH

#include "alien_dw_gpu_cuda.h"
#include <math.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

extern "C" {
int64_t dw_ffi_engine_create_rel_aln(int64_t dev_id, int64_t max_cols, int64_t max_rows, int64_t elem_bytes);
int64_t dw_ffi_engine_destroy_aln(int64_t h);
int64_t dw_ffi_stage_acquire_lease_aln(int64_t h);
int64_t dw_ffi_stage_abort_lease_aln(int64_t h, int64_t tok);
int64_t dw_ffi_stage_write_i32_aln(int64_t h, int64_t tok, int64_t off, int64_t v);
int64_t dw_ffi_stage_read_i32_aln(int64_t h, int64_t tok, int64_t off);
int64_t dw_ffi_stage_begin_col_aln(int64_t h, int64_t tok, int64_t col_id, int64_t total_rows, int64_t dtype, int64_t has_v);
int64_t dw_ffi_stage_commit_chunk_aln(int64_t h, int64_t tok, int64_t col_id, int64_t row_off, int64_t chunk_rows, int64_t is_v);
int64_t dw_ffi_stage_finalize_col_aln(int64_t h, int64_t tok, int64_t col_id);
}

#define R_CHK(cond) do { if (!(cond)) { fprintf(stderr, "REGRESS FAIL %s:%d: %s\n", __FILE__, __LINE__, #cond); exit(1); } } while (0)

static void run_audit_regressions(void) {
  /* 1. FFI _aln end-to-end round-trip + disjoint negative error channel + partial validity guard */
  R_CHK(dw_ffi_engine_create_rel_aln(-1, 8, 256, 8) == -(int64_t)DW_ERR_INVALID_ARG);
  R_CHK(dw_ffi_stage_acquire_lease_aln(999999) == -(int64_t)DW_ERR_INVALID_ARG);
  R_CHK(dw_ffi_stage_read_i32_aln(999999, 1, 0) < (int64_t)INT32_MIN);
  int64_t h = dw_ffi_engine_create_rel_aln(0, 8, 256, 8);
  R_CHK(h >= 1);
  int64_t tok = dw_ffi_stage_acquire_lease_aln(h);
  R_CHK(tok >= 1);
  R_CHK(dw_ffi_stage_write_i32_aln(h, tok, 0, 42) == 0);
  R_CHK(dw_ffi_stage_read_i32_aln(h, tok, 0) == 42);
  /* 64-bit narrowing rejection: (1LL << 32) + 1 must fail has_v bool check */
  R_CHK(dw_ffi_stage_begin_col_aln(h, tok, 0, 1, DW_TYPE_I32, (1LL << 32) + 1) == -(int64_t)DW_ERR_INVALID_ARG);
  R_CHK(dw_ffi_stage_begin_col_aln(h, tok, 0, 1, DW_TYPE_I32, 0) == 0);
  /* Second begin_col on same lease MUST return -DW_ERR_BUSY */
  R_CHK(dw_ffi_stage_begin_col_aln(h, tok, 1, 1, DW_TYPE_I32, 0) == -(int64_t)DW_ERR_BUSY);
  R_CHK(dw_ffi_stage_commit_chunk_aln(h, tok, 0, 0, 1, 0) == 0);
  R_CHK(dw_ffi_stage_finalize_col_aln(h, tok, 0) == 0);
  /* Nonfinal partial validity chunk (< total_rows and not multiple of 32) MUST be rejected before mutation */
  int64_t tok2 = dw_ffi_stage_acquire_lease_aln(h);
  R_CHK(tok2 >= 1);
  /* Fresh lease MUST NOT read/commit stale bytes or accept sparse / zero-length offset-advancing writes! */
  R_CHK(dw_ffi_stage_read_i32_aln(h, tok2, 0) < (int64_t)INT32_MIN);
  {
    uint8_t dummy4[4] = {1u, 2u, 3u, 4u};
    R_CHK(dw_ffi_stage_write((uint64_t)h, (uint64_t)tok2, 4u, dummy4, 0u) == DW_ERR_BOUNDS);
    R_CHK(dw_ffi_stage_write((uint64_t)h, (uint64_t)tok2, 4u, dummy4, 4u) == DW_ERR_BOUNDS);
    R_CHK(dw_ffi_stage_read_i32_aln(h, tok2, 0) < (int64_t)INT32_MIN);
  }
  R_CHK(dw_ffi_stage_begin_col_aln(h, tok2, 1, 40, DW_TYPE_I32, 1) == 0);
  R_CHK(dw_ffi_stage_commit_chunk_aln(h, tok2, 1, 0, 1, 0) == -(int64_t)DW_ERR_INVALID_ARG);
  R_CHK(dw_ffi_stage_commit_chunk_aln(h, tok2, 1, 0, 1, 1) == -(int64_t)DW_ERR_INVALID_ARG);
  R_CHK(dw_ffi_stage_abort_lease_aln(h, tok2) == 0);
  /* Narrow dtype DW_TYPE_F16 admitted via _aln shim */
  int64_t tok3 = dw_ffi_stage_acquire_lease_aln(h);
  R_CHK(tok3 >= 1 && dw_ffi_stage_begin_col_aln(h, tok3, 2, 1, DW_TYPE_F16, 0) == 0);
  R_CHK(dw_ffi_stage_abort_lease_aln(h, tok3) == 0);
  R_CHK(dw_ffi_engine_destroy_aln(h) == 0);

  /* 2. Narrow max_col_elem_bytes=2 rejects filter/join/groupby width overflow */
  DwConfig nc;
  memset(&nc, 0, sizeof(nc));
  nc.abi_version = DW_GPU_ABI_VERSION; nc.struct_size = (uint32_t)sizeof(nc);
  nc.max_col_slots = 4u; nc.max_rows_per_slot = 64u; nc.max_col_elem_bytes = 2u;
  nc.max_hash_tables = 1u; nc.max_hash_partitions = 16u; nc.max_hash_key_bytes = 4u;
  nc.max_groups = 16u; nc.max_build_rows[0] = 0u; /* zero-capacity table slot! */
  DwEngine *ne = NULL;
  R_CHK(dw_engine_create(&nc, &ne) == DW_OK);
  uint16_t u16_in[4] = {1, 2, 3, 4};
  R_CHK(dw_col_upload(ne, 0u, u16_in, sizeof(u16_in), NULL, 0u, 4u, DW_TYPE_F16) == DW_OK);
  DwFilterSpec nfs; memset(&nfs, 0, sizeof(nfs));
  nfs.abi_version = DW_GPU_ABI_VERSION; nfs.struct_size = (uint32_t)sizeof(nfs);
  nfs.n_preds = 1u; nfs.col_ids[0] = 0u; nfs.op_codes[0] = DW_PRED_EQ;
  nfs.out_idx_col = 1u; nfs.n_rows = 4u; nfs.out_cap = 4u;
  uint64_t cnt = 0u;
  R_CHK(dw_op_filter_scan(ne, &nfs, &cnt, NULL) == DW_ERR_PLAN_INVALID);
  /* Nonzero dict_id with zero cardinality MUST reject */
  R_CHK(dw_col_set_dict_meta(ne, 0u, 7u, 1u, 0u) == DW_ERR_INVALID_ARG);
  dw_engine_destroy(ne);

  /* 3. Zero-capacity join table rejected + many-to-many join slot overflow rejected
        + AVG(-1) exact + SKIP_NAN all-NaN -> +qNaN */
  DwConfig rc;
  memset(&rc, 0, sizeof(rc));
  rc.abi_version = DW_GPU_ABI_VERSION; rc.struct_size = (uint32_t)sizeof(rc);
  rc.max_col_slots = 8u; rc.max_rows_per_slot = 8u; rc.max_col_elem_bytes = 8u;
  rc.max_hash_tables = 2u; rc.max_hash_partitions = 16u; rc.max_hash_key_bytes = 4u;
  rc.max_groups = 8u; rc.max_build_rows[0] = 8u; rc.max_build_rows[1] = 0u;
  DwEngine *re = NULL;
  R_CHK(dw_engine_create(&rc, &re) == DW_OK);
  int32_t k4[4] = {7, 7, 7, 7};
  int64_t neg1[4] = {-1, -1, -1, -1};
  double all_nan[4] = {NAN, NAN, NAN, NAN};
  R_CHK(dw_col_upload(re, 0u, k4, sizeof(k4), NULL, 0u, 4u, DW_TYPE_I32) == DW_OK);
  R_CHK(dw_col_upload(re, 1u, neg1, sizeof(neg1), NULL, 0u, 4u, DW_TYPE_I64) == DW_OK);
  R_CHK(dw_col_upload(re, 2u, all_nan, sizeof(all_nan), NULL, 0u, 4u, DW_TYPE_F64) == DW_OK);

  DwJoinBuildSpec jb; memset(&jb, 0, sizeof(jb));
  jb.abi_version = DW_GPU_ABI_VERSION; jb.struct_size = (uint32_t)sizeof(jb);
  jb.table_slot = 1u; jb.build_key_col = 0u; jb.n_build = 0u;
  R_CHK(dw_op_hash_join_build(re, &jb, NULL) == DW_ERR_PLAN_INVALID);
  jb.table_slot = 0u; jb.n_build = 4u;
  R_CHK(dw_op_hash_join_build(re, &jb, NULL) == DW_OK);
  /* 4x4 many-to-many = 16 matches > max_rows_per_slot(8) even with huge caller out_cap */
  DwJoinProbeSpec jp; memset(&jp, 0, sizeof(jp));
  jp.abi_version = DW_GPU_ABI_VERSION; jp.struct_size = (uint32_t)sizeof(jp);
  jp.table_slot = 0u; jp.probe_key_col = 0u; jp.out_probe_row_col = 3u;
  jp.out_build_row_col = 4u; jp.join_mode = DW_JOIN_INNER; jp.n_probe = 4u;
  jp.out_cap = 1000000u;
  R_CHK(dw_op_hash_join_probe(re, &jp, &cnt, NULL) == DW_ERR_OUT_CAPACITY && cnt == 16u);

  /* op_code == 0 MUST be rejected before launch + deterministic group-by MUST reject */
  DwFilterSpec zfs; memset(&zfs, 0, sizeof(zfs));
  zfs.abi_version = DW_GPU_ABI_VERSION; zfs.struct_size = (uint32_t)sizeof(zfs);
  zfs.n_preds = 1u; zfs.col_ids[0] = 0u; zfs.op_codes[0] = 0u;
  zfs.out_idx_col = 3u; zfs.n_rows = 4u; zfs.out_cap = 4u;
  R_CHK(dw_op_filter_scan(re, &zfs, &cnt, NULL) == DW_ERR_INVALID_ARG);

  /* AVG(-1) exact == -1.0 AND SKIP_NAN all-NaN MIN -> +qNaN (not +Inf!) */
  DwAggSpec ag; memset(&ag, 0, sizeof(ag));
  ag.abi_version = DW_GPU_ABI_VERSION; ag.struct_size = (uint32_t)sizeof(ag);
  ag.key_col = 0u; ag.out_key_col = 5u; ag.n_aggs = 2u; ag.n_rows = 4u; ag.out_cap = 8u;
  ag.val_cols[0] = 1u; ag.out_val_cols[0] = 6u; ag.agg_ops[0] = DW_AGG_AVG;
  ag.val_cols[1] = 2u; ag.out_val_cols[1] = 7u; ag.agg_ops[1] = DW_AGG_MIN;
  ag.nan_policy = DW_AGG_SKIP_NAN;
  ag.exec_flags = DW_FLAG_DETERMINISTIC;
  uint64_t ng = 0u;
  R_CHK(dw_op_hash_groupby(re, &ag, &ng, NULL) == DW_ERR_UNSUPPORTED);
  ag.exec_flags = 0u;
  R_CHK(dw_op_hash_groupby(re, &ag, &ng, NULL) == DW_OK && ng == 1u);
  double avg_out = 0.0, min_out = 0.0;
  uint32_t vm = 0u;
  R_CHK(dw_col_download(re, 6u, &avg_out, sizeof(avg_out), &vm, 4u, NULL, NULL) == DW_OK);
  R_CHK(fabs(avg_out - (-1.0)) < 1e-12 && (vm & 1u) == 1u);
  R_CHK(dw_col_download(re, 7u, &min_out, sizeof(min_out), &vm, 4u, NULL, NULL) == DW_OK);
  R_CHK(isnan(min_out) && (vm & 1u) == 1u);
  dw_engine_destroy(re);

  /* 4. Exact search n == 0 with Q*K*4 > staging_bytes + HNSW L_max=2 + rerank=1 + bad CSR */
  DwConfig vc;
  memset(&vc, 0, sizeof(vc));
  vc.abi_version = DW_GPU_ABI_VERSION; vc.struct_size = (uint32_t)sizeof(vc);
  vc.max_col_slots = 2u; vc.max_rows_per_slot = 64u; vc.max_col_elem_bytes = 8u;
  vc.max_hash_tables = 1u; vc.max_hash_partitions = 16u; vc.max_hash_key_bytes = 4u;
  vc.max_groups = 16u; vc.max_build_rows[0] = 16u;
  vc.vec_dtype = DW_TYPE_F32; vc.max_vec_n = 64u; vc.max_vec_d = 16u;
  vc.max_queries = 128u; vc.max_k = 16u; vc.max_r = 16u;
  vc.max_graph_deg = 32u; vc.max_upper_levels = 2u; vc.max_upper_nodes = 8u; vc.max_upper_edges = 16u;
  vc.max_graph_visited_cap = 128u; vc.max_itopk = 32u; vc.max_search_width = 4u;
  vc.rerank_fp32_enabled = 1u; vc.staging_bytes = 4096u; /* 128 * 16 * 4 = 8192 > 4096! */
  DwEngine *ve = NULL;
  R_CHK(dw_engine_create(&vc, &ve) == DW_OK);
  float qb[128 * 16] = {0};
  R_CHK(dw_vec_upload_base(ve, qb, 0u, 0u, 16u, 16u, DW_TYPE_F32, NULL, 0u) == DW_OK);
  R_CHK(dw_vec_upload_queries(ve, qb, sizeof(qb), 128u, 16u, 16u, DW_TYPE_F32, NULL, 0u) == DW_OK);
  DwVecExactSpec es; memset(&es, 0, sizeof(es));
  es.abi_version = DW_GPU_ABI_VERSION; es.struct_size = (uint32_t)sizeof(es);
  es.n = 0u; es.q = 128u; es.dim = 16u; es.k = 16u; es.metric = DW_METRIC_L2;
  R_CHK(dw_vec_exact_search(ve, &es, NULL) == DW_OK);
  float od[128 * 16]; uint32_t oi[128 * 16], oq = 0u, ok = 0u;
  R_CHK(dw_vec_download_results(ve, od, 2048u, oi, 2048u, &oq, &ok) == DW_OK);
  R_CHK(oq == 128u && ok == 16u && oi[2047] == DW_NULL_ROW && isinf(od[2047]));

  /* HNSW L_max=2 valid load + improving hop (query matches node 5, NOT node 0!) + rerank=1 */
  float bb[64 * 16];
  for (uint32_t i = 0u; i < 64u * 16u; ++i) bb[i] = (float)(i / 16u) * 0.25f;
  for (uint32_t q = 0u; q < 4u; ++q)
    for (uint32_t d = 0u; d < 16u; ++d) qb[q * 16u + d] = bb[5u * 16u + d];
  R_CHK(dw_vec_upload_base(ve, bb, sizeof(bb), 64u, 16u, 16u, DW_TYPE_F32, NULL, 0u) == DW_OK);
  R_CHK(dw_vec_upload_queries(ve, qb, 4u * 16u * sizeof(float), 4u, 16u, 16u, DW_TYPE_F32, NULL, 0u) == DW_OK);
  uint32_t adj[64 * 32];
  for (uint32_t i = 0u; i < 64u; ++i)
    for (uint32_t d = 0u; d < 32u; ++d) adj[i * 32u + d] = (i + d + 1u) % 64u;
  /* Malformed level_offsets[1] = 999 > n_upper(4) MUST reject safely without OOB read! */
  uint32_t bad_lo[3] = {0u, 999u, 4u}, rp[5] = {0u, 1u, 1u, 2u, 2u};
  uint32_t ci[2] = {1u, 3u}, nids[4] = {0u, 5u, 0u, 5u}, dp[4] = {0u, 5u, 0u, 1u};
  R_CHK(dw_vec_graph_load(ve, 32u, 2u, 4u, 2u, 2u, adj, 64u * 32u,
                          bad_lo, 3u, rp, 5u, ci, 2u, nids, 4u, dp, 4u) == DW_ERR_INVALID_ARG);
  uint32_t good_lo[3] = {0u, 2u, 4u};
  R_CHK(dw_vec_graph_load(ve, 32u, 2u, 4u, 2u, 2u, adj, 64u * 32u,
                          good_lo, 3u, rp, 5u, ci, 2u, nids, 4u, dp, 4u) == DW_OK);
  DwGraphSearchSpec gs; memset(&gs, 0, sizeof(gs));
  gs.abi_version = DW_GPU_ABI_VERSION; gs.struct_size = (uint32_t)sizeof(gs);
  gs.n = 64u; gs.q = 4u; gs.dim = 16u; gs.k = 4u; gs.r = 8u; gs.itopk = 16u;
  gs.search_width = 2u; gs.max_steps = 8u; gs.metric = DW_METRIC_L2;
  gs.rerank = 1u; gs.seed_mode = DW_SEED_MEDOID;
  R_CHK(dw_vec_graph_search(ve, &gs, NULL) == DW_OK);
  R_CHK(dw_vec_download_results(ve, od, 2048u, oi, 2048u, &oq, &ok) == DW_OK);
  R_CHK(oq == 4u && ok == 4u && oi[0] == 5u && isfinite(od[0]) && od[0] < 1e-5f);
  dw_engine_destroy(ve);

  /* 5. Multi-warp + multi-wave (>32768) parallel scan + heapsort deterministic skew + deterministic-probe guard + K=256 merge */
  DwConfig wc; memset(&wc, 0, sizeof(wc));
  wc.abi_version = DW_GPU_ABI_VERSION; wc.struct_size = (uint32_t)sizeof(wc);
  wc.max_col_slots = 6u; wc.max_rows_per_slot = 40000u; wc.max_col_elem_bytes = 4u;
  wc.max_hash_tables = 2u; wc.max_hash_partitions = 16u; wc.max_hash_key_bytes = 4u;
  wc.max_groups = 16u; wc.max_build_rows[0] = 8192u; wc.max_build_rows[1] = 4096u;
  wc.vec_dtype = DW_TYPE_F32; wc.max_vec_n = 4096u; wc.max_vec_d = 16u;
  wc.max_queries = 4u; wc.max_k = 256u; wc.max_r = 256u;
  DwEngine *we = NULL;
  R_CHK(dw_engine_create(&wc, &we) == DW_OK);
  uint32_t *hb_u = (uint32_t *)malloc(8192u * 4u), *hp_u = (uint32_t *)malloc(40000u * 4u);
  uint32_t *op_u = (uint32_t *)malloc(40000u * 4u), *ob_u = (uint32_t *)malloc(40000u * 4u);
  R_CHK(hb_u && hp_u && op_u && ob_u);
  for (uint32_t i = 0u; i < 8192u; ++i) hb_u[i] = i;
  for (uint32_t i = 0u; i < 40000u; ++i) hp_u[i] = i & 8191u;
  R_CHK(dw_col_upload(we, 0u, hb_u, 8192u * 4u, NULL, 0u, 8192u, DW_TYPE_U32) == DW_OK);
  R_CHK(dw_col_upload(we, 1u, hp_u, 40000u * 4u, NULL, 0u, 40000u, DW_TYPE_U32) == DW_OK);
  DwJoinBuildSpec wjb; memset(&wjb, 0, sizeof(wjb));
  wjb.abi_version = DW_GPU_ABI_VERSION; wjb.struct_size = (uint32_t)sizeof(wjb);
  wjb.table_slot = 0u; wjb.build_key_col = 0u; wjb.n_build = 8192u; wjb.unique_keys = 1u;
  R_CHK(dw_op_hash_join_build(we, &wjb, NULL) == DW_OK);
  DwJoinProbeSpec wjp; memset(&wjp, 0, sizeof(wjp));
  wjp.abi_version = DW_GPU_ABI_VERSION; wjp.struct_size = (uint32_t)sizeof(wjp);
  wjp.table_slot = 0u; wjp.probe_key_col = 1u; wjp.out_probe_row_col = 2u;
  wjp.out_build_row_col = 3u; wjp.join_mode = DW_JOIN_INNER; wjp.n_probe = 40000u; wjp.out_cap = 40000u;
  R_CHK(dw_op_hash_join_probe(we, &wjp, &cnt, NULL) == DW_OK && cnt == 40000u);
  R_CHK(dw_col_download(we, 2u, op_u, 40000u * 4u, NULL, 0u, NULL, NULL) == DW_OK);
  R_CHK(dw_col_download(we, 3u, ob_u, 40000u * 4u, NULL, 0u, NULL, NULL) == DW_OK);
  for (uint32_t i = 0u; i < 40000u; ++i) R_CHK(op_u[i] == i && ob_u[i] == (i & 8191u));

  /* All-equal 4096-row duplicate key: unordered multimap rejects deterministic probe; deterministic build emits ascending [0..4095] */
  for (uint32_t i = 0u; i < 4096u; ++i) hb_u[i] = 77u;
  uint32_t one77 = 77u;
  R_CHK(dw_col_upload(we, 4u, hb_u, 4096u * 4u, NULL, 0u, 4096u, DW_TYPE_U32) == DW_OK);
  R_CHK(dw_col_upload(we, 5u, &one77, 4u, NULL, 0u, 1u, DW_TYPE_U32) == DW_OK);
  wjb.table_slot = 1u; wjb.build_key_col = 4u; wjb.n_build = 4096u; wjb.unique_keys = 0u; wjb.exec_flags = 0u;
  R_CHK(dw_op_hash_join_build(we, &wjb, NULL) == DW_OK);
  wjp.table_slot = 1u; wjp.probe_key_col = 5u; wjp.n_probe = 1u; wjp.out_cap = 4096u; wjp.exec_flags = DW_FLAG_DETERMINISTIC;
  R_CHK(dw_op_hash_join_probe(we, &wjp, &cnt, NULL) == DW_ERR_INVALID_ARG);
  wjb.exec_flags = DW_FLAG_DETERMINISTIC;
  R_CHK(dw_op_hash_join_build(we, &wjb, NULL) == DW_OK);
  R_CHK(dw_op_hash_join_probe(we, &wjp, &cnt, NULL) == DW_OK && cnt == 4096u);
  R_CHK(dw_col_download(we, 3u, ob_u, 4096u * 4u, NULL, 0u, NULL, NULL) == DW_OK);
  for (uint32_t i = 0u; i < 4096u; ++i) R_CHK(ob_u[i] == i);

  /* Multi-split (N=4096 => split_n=4) interleaved K=256 tournament-tree merge checking BOTH queries! */
  float *vb4k = (float *)calloc(4096u * 16u, 4u), *vq2 = (float *)calloc(2u * 16u, 4u);
  float *od256 = (float *)malloc(512u * 4u); uint32_t *oi256 = (uint32_t *)malloc(512u * 4u);
  R_CHK(vb4k && vq2 && od256 && oi256);
  for (uint32_t i = 0u; i < 4096u; ++i) vb4k[i * 16u] = 10000.0f;
  for (uint32_t r = 0u; r < 256u; ++r) {
    uint32_t sp = r & 3u, slot = r >> 2;
    uint32_t id_q0 = sp * 1024u + slot;
    uint32_t id_q1 = sp * 1024u + 512u + slot;
    vb4k[id_q0 * 16u] = (float)r;
    vb4k[id_q1 * 16u] = 1000.0f + (float)r;
  }
  vq2[0] = 0.0f; vq2[16] = 1000.0f;
  R_CHK(dw_vec_upload_base(we, vb4k, 4096u * 16u * 4u, 4096u, 16u, 16u, DW_TYPE_F32, NULL, 0u) == DW_OK);
  R_CHK(dw_vec_upload_queries(we, vq2, 2u * 16u * 4u, 2u, 16u, 16u, DW_TYPE_F32, NULL, 0u) == DW_OK);
  DwVecExactSpec es256; memset(&es256, 0, sizeof(es256));
  es256.abi_version = DW_GPU_ABI_VERSION; es256.struct_size = (uint32_t)sizeof(es256);
  es256.n = 4096u; es256.q = 2u; es256.dim = 16u; es256.k = 256u; es256.metric = DW_METRIC_L2;
  R_CHK(dw_vec_exact_search(we, &es256, NULL) == DW_OK);
  R_CHK(dw_vec_download_results(we, od256, 512u, oi256, 512u, &oq, &ok) == DW_OK && oq == 2u && ok == 256u);
  for (uint32_t r = 0u; r < 256u; ++r) {
    uint32_t sp = r & 3u, slot = r >> 2;
    uint32_t exp0 = sp * 1024u + slot, exp1 = sp * 1024u + 512u + slot;
    R_CHK(oi256[r] == exp0 && fabsf(od256[r] - (float)(r * r)) < 1e-3f);
    R_CHK(oi256[256u + r] == exp1 && fabsf(od256[256u + r] - (float)(r * r)) < 1e-3f);
  }
  free(hb_u); free(hp_u); free(op_u); free(ob_u); free(vb4k); free(vq2); free(od256); free(oi256);
  dw_engine_destroy(we);
  printf("[PASS] run_audit_regressions: FFI/_aln+contiguous-write, width/cap, AVG(-1), SKIP_NAN, n==0, HNSW hop=5, 40K wave scan, 4K O(N) det radix skew, 4-split K=256 Q=2 tournament merge.\n");
}

#endif
