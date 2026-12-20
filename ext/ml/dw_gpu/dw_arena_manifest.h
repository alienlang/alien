#ifndef DW_ARENA_MANIFEST_H
#define DW_ARENA_MANIFEST_H

#include "dw_guards.h"

#ifdef __cplusplus
extern "C" {
#endif

static inline uint64_t dw_max_u64(uint64_t a, uint64_t b) {
  return a > b ? a : b;
}

static inline int dw_add_aligned(uint64_t *acc, uint64_t elems,
                                 uint64_t elem_bytes) {
  uint64_t raw = 0, al = 0, sum = 0;
  if (!dw_u64_mul(elems, elem_bytes, &raw)) return 0;
  if (!dw_align256(raw, &al)) return 0;
  if (!dw_u64_add(*acc, al, &sum)) return 0;
  *acc = sum;
  return 1;
}

static inline int dw_compute_r0(const DwConfig *cfg, DwArenaPlan *p) {
  uint64_t mr = (uint64_t)cfg->max_rows_per_slot;
  uint64_t eb = (uint64_t)cfg->max_col_elem_bytes;
  uint64_t raw_d = 0, raw_v = 0, words = 0, per_slot = 0;
  if (!dw_u64_mul(mr, eb, &raw_d) || !dw_u64_add(raw_d, 64u, &raw_d) ||
      !dw_align256(raw_d, &p->slot_data_bytes)) {
    return 0;
  }
  words = (mr + 31u) / 32u;
  if (!dw_u64_mul(words, 4u, &raw_v) || !dw_u64_add(raw_v, 64u, &raw_v) ||
      !dw_align256(raw_v, &p->slot_valid_bytes)) {
    return 0;
  }
  if (!dw_u64_add(p->slot_data_bytes, p->slot_valid_bytes, &per_slot) ||
      !dw_u64_mul(per_slot, (uint64_t)cfg->max_col_slots, &p->sz_r0)) {
    return 0;
  }
  return 1;
}

static inline int dw_compute_r1(const DwConfig *cfg, DwArenaPlan *p,
                                uint64_t *out_max_b) {
  uint64_t sz_r1 = 0, mb = 0;
  uint64_t P = (uint64_t)cfg->max_hash_partitions;
  uint64_t kb = (uint64_t)cfg->max_hash_key_bytes;
  uint32_t t = 0;
  for (t = 0; t < 6u; ++t) p->bucket_slots[t] = 0u;
  for (t = 0; t < cfg->max_hash_tables; ++t) {
    uint64_t b = cfg->max_build_rows[t];
    uint64_t slots = 0, sz_t = 0, t1 = 0, t2 = 0;
    if (b > mb) mb = b;
    if (b == 0u) continue;
    if (!dw_u64_mul(4u, b, &t1) || !dw_u64_mul(17u, P, &t2) ||
        !dw_u64_add(t1, t2, &slots)) {
      return 0;
    }
    if (slots > (uint64_t)UINT32_MAX) return 0;
    p->bucket_slots[t] = slots;
    if (!dw_add_aligned(&sz_t, slots, kb)) return 0;
    if (!dw_add_aligned(&sz_t, slots, 4u)) return 0;
    if (!dw_add_aligned(&sz_t, slots, 4u)) return 0;
    if (!dw_add_aligned(&sz_t, b, 4u)) return 0;
    if (!dw_add_aligned(&sz_t, P + 1u, 4u)) return 0;
    if (!dw_add_aligned(&sz_t, P + 1u, 4u)) return 0;
    if (!dw_u64_add(sz_r1, sz_t, &sz_r1)) return 0;
  }
  p->sz_r1 = sz_r1;
  *out_max_b = mb;
  return 1;
}

static inline int dw_compute_r2(const DwConfig *cfg, DwArenaPlan *p) {
  uint64_t sz = 0, eb = 0, d_pad = 0, d_f32 = 0, n_ivf = 0;
  uint64_t N = (uint64_t)cfg->max_vec_n;
  uint64_t D = (uint64_t)cfg->max_vec_d;
  uint64_t Q = (uint64_t)cfg->max_queries;
  uint64_t K = (uint64_t)cfg->max_k;
  uint64_t NL = (uint64_t)cfg->max_nlist;
  uint64_t MS = (uint64_t)cfg->max_m_sub;
  uint64_t DEG = (uint64_t)cfg->max_graph_deg;
  uint64_t qk = 0, q_dp = 0, q_df = 0, n_dp = 0, n_df = 0;
  if (cfg->vec_dtype == DW_TYPE_NONE) {
    p->sz_r2 = 0u;
    return 1;
  }
  eb = (uint64_t)dw_dtype_bytes(cfg->vec_dtype);
  if (eb == 0u) return 0;
  if (!dw_align_up(D, 16u / eb, &d_pad) || !dw_align_up(D, 4u, &d_f32)) {
    return 0;
  }
  if (Q > 0u && K > 0u) {
    if (!dw_u64_mul(Q, d_pad, &q_dp) || !dw_u64_mul(Q, d_f32, &q_df) ||
        !dw_u64_mul(Q, K, &qk)) {
      return 0;
    }
    if (!dw_add_aligned(&sz, q_dp, eb)) return 0;
    if (cfg->rerank_fp32_enabled && !dw_add_aligned(&sz, q_df, 4u)) return 0;
    if (!dw_add_aligned(&sz, Q, 4u) || !dw_add_aligned(&sz, Q, 4u) ||
        !dw_add_aligned(&sz, Q, 8u)) {
      return 0;
    }
    if (!dw_add_aligned(&sz, qk, 4u) || !dw_add_aligned(&sz, qk, 4u)) return 0;
  }
  if (N > 0u) {
    if (!dw_u64_mul(N, d_pad, &n_dp) || !dw_u64_mul(N, d_f32, &n_df)) return 0;
    if (!dw_add_aligned(&sz, n_dp, eb)) return 0;
    if (cfg->rerank_fp32_enabled && !dw_add_aligned(&sz, n_df, 4u)) return 0;
    if (!dw_add_aligned(&sz, N, 4u) || !dw_add_aligned(&sz, N, 4u) ||
        !dw_add_aligned(&sz, N, 8u)) {
      return 0;
    }
  }
  if (NL > 0u) {
    uint64_t nl_df = 0, cb_d = 0, ivf_ms = 0, pad_nl = 0;
    if (!dw_u64_mul(31u, NL, &pad_nl) || !dw_u64_add(N, pad_nl, &n_ivf) ||
        !dw_u64_mul(NL, d_f32, &nl_df) || !dw_u64_mul(256u, D, &cb_d) ||
        !dw_u64_mul(n_ivf, MS, &ivf_ms)) {
      return 0;
    }
    if (!dw_add_aligned(&sz, nl_df, 4u) || !dw_add_aligned(&sz, cb_d, 4u) ||
        !dw_add_aligned(&sz, NL + 1u, 4u) || !dw_add_aligned(&sz, NL, 4u) ||
        !dw_add_aligned(&sz, ivf_ms, 1u) || !dw_add_aligned(&sz, n_ivf, 4u)) {
      return 0;
    }
  }
  if (DEG > 0u && N > 0u) {
    uint64_t n_deg = 0;
    if (!dw_u64_mul(N, DEG, &n_deg) || !dw_add_aligned(&sz, n_deg, 4u)) {
      return 0;
    }
    if (cfg->max_upper_nodes > 0u) {
      uint64_t un = (uint64_t)cfg->max_upper_nodes;
      uint64_t ue = (uint64_t)cfg->max_upper_edges;
      uint64_t ul = (uint64_t)cfg->max_upper_levels;
      if (!dw_add_aligned(&sz, ul + 1u, 4u) ||
          !dw_add_aligned(&sz, un + 1u, 4u) || !dw_add_aligned(&sz, ue, 4u) ||
          !dw_add_aligned(&sz, un, 4u) || !dw_add_aligned(&sz, un, 4u)) {
        return 0;
      }
    }
  }
  p->sz_r2 = sz;
  return 1;
}

static inline int dw_compute_vec_work(const DwConfig *cfg, uint64_t *out_sz) {
  uint64_t Q = (uint64_t)cfg->max_queries;
  uint64_t K = (uint64_t)cfg->max_k;
  uint64_t MR_r = (uint64_t)cfg->max_r;
  uint64_t R_ex = cfg->rerank_fp32_enabled ? MR_r : K;
  uint64_t N = (uint64_t)cfg->max_vec_n;
  uint64_t D = (uint64_t)cfg->max_vec_d;
  uint64_t NL = (uint64_t)cfg->max_nlist;
  uint64_t MS = (uint64_t)cfg->max_m_sub;
  uint64_t DEG = (uint64_t)cfg->max_graph_deg;
  uint64_t d_f32 = 0, sz_ex = 0, sz_ivf = 0, sz_bld = 0, sz_gr = 0;
  if (cfg->vec_dtype == DW_TYPE_NONE) {
    *out_sz = 0u;
    return 1;
  }
  if (!dw_align_up(D, 4u, &d_f32)) return 0;
  if (Q > 0u && R_ex > 0u) {
    uint64_t q_r = 0, q_64_r = 0;
    if (!dw_u64_mul(Q, R_ex, &q_r) || !dw_u64_mul(q_r, 64u, &q_64_r) ||
        !dw_add_aligned(&sz_ex, q_64_r, 8u) ||
        !dw_add_aligned(&sz_ex, q_r, 8u)) {
      return 0;
    }
  }
  if (NL > 0u) {
    uint64_t bit_b = ((N + 31u) / 32u) * 4u + 64u;
    uint64_t imp_b = 0u;
    if (!dw_add_aligned(&imp_b, bit_b, 1u)) return 0;
    sz_ivf = imp_b;
  }
  if (NL > 0u && Q > 0u) {
    uint64_t s_base = 0, s_c = 0, s_24 = 0, q256 = 0, q256r = 0, qr = 0;
    uint64_t lut_e = 0, bit_b = ((N + 31u) / 32u) * 4u + 64u, sz_q = 0u;
    if (!dw_u64_mul(Q, 256u, &q256) || !dw_u64_mul(q256, MR_r, &q256r) ||
        !dw_u64_mul(Q, MR_r, &qr) ||
        !dw_u64_mul((uint64_t)DW_PLAN_MAX_CTAS * 256u, MS, &lut_e)) {
      return 0;
    }
    if (!dw_add_aligned(&s_base, q256, 8u) ||
        !dw_add_aligned(&s_c, q256 * (uint64_t)DW_PLAN_IVF_COARSE_SPLIT_N, 8u)) {
      return 0;
    }
    if (!dw_add_aligned(&s_24, q256, 12u) ||
        !dw_add_aligned(&s_24, NL + 1u, 4u) ||
        !dw_add_aligned(&s_24, q256r, 8u) || !dw_add_aligned(&s_24, qr, 8u) ||
        !dw_add_aligned(&s_24, lut_e, 4u) || !dw_add_aligned(&s_24, bit_b, 1u)) {
      return 0;
    }
    if (!dw_u64_add(s_base, dw_max_u64(s_c, s_24), &sz_q)) return 0;
    sz_ivf = dw_max_u64(sz_ivf, sz_q);
  }
  if (cfg->ivfpq_build_enabled && NL > 0u) {
    uint64_t pa = 0, pcd = 0, tr_df = 0, nl256 = dw_max_u64(NL, 256u);
    uint64_t nl256_df = 0;
    if (!dw_u64_mul((uint64_t)DW_PLAN_IVF_MAX_TRAIN_N, d_f32, &tr_df) ||
        !dw_u64_mul(nl256, d_f32, &nl256_df)) {
      return 0;
    }
    if (!dw_add_aligned(&pa, tr_df, 4u) ||
        !dw_add_aligned(&pa, (uint64_t)DW_PLAN_IVF_MAX_TRAIN_N, 4u) ||
        !dw_add_aligned(&pa, nl256_df, 4u) || !dw_add_aligned(&pa, nl256, 4u)) {
      return 0;
    }
    if (!dw_add_aligned(&pcd, N, 4u) || !dw_add_aligned(&pcd, NL + 1u, 4u)) {
      return 0;
    }
    sz_bld = dw_max_u64(pa, pcd);
  }
  if (DEG > 0u) {
    uint64_t gc = (uint64_t)DW_PLAN_MAX_GRAPH_CTAS;
    uint64_t v_e = 0, cand = 0, c_e = 0, t_e = 0, sw_d = 0;
    if (!dw_u64_mul((uint64_t)cfg->max_search_width, DEG, &sw_d) ||
        !dw_u64_add((uint64_t)cfg->max_itopk, sw_d, &cand) ||
        !dw_u64_mul(gc, (uint64_t)cfg->max_graph_visited_cap, &v_e) ||
        !dw_u64_mul(gc, cand, &c_e) ||
        !dw_u64_mul(gc, (uint64_t)cfg->max_itopk, &t_e)) {
      return 0;
    }
    if (!dw_add_aligned(&sz_gr, v_e, 8u) || !dw_add_aligned(&sz_gr, c_e, 8u) ||
        !dw_add_aligned(&sz_gr, t_e, 8u)) {
      return 0;
    }
  }
  *out_sz = dw_max_u64(dw_max_u64(sz_ex, sz_ivf), dw_max_u64(sz_bld, sz_gr));
  return 1;
}

static inline int dw_compute_r4(const DwConfig *cfg, uint64_t mb,
                                DwArenaPlan *p) {
  uint64_t mr = (uint64_t)cfg->max_rows_per_slot;
  uint64_t ft = (mr + DW_PLAN_FILTER_TILE - 1u) / DW_PLAN_FILTER_TILE;
  uint64_t st = (mr + DW_PLAN_SORT_TILE_MIN - 1u) / DW_PLAN_SORT_TILE_MIN;
  uint64_t P = (uint64_t)cfg->max_hash_partitions;
  uint64_t s_f = 0, s_s = 0, s_lb8 = 0, s_h11 = 0, s_j = 0;
  uint64_t mr8 = 0, g_cap = 0, s_a1 = 0, s_a2 = 0, s_q1 = 0, s_q9 = 0, s_qd = 0;
  uint64_t s_cb = 0;
  /* Filter work: FT + 1 slots */
  if (!dw_add_aligned(&s_f, ft + 1u, 4u) || !dw_add_aligned(&s_f, ft + 1u, 8u) ||
      !dw_add_aligned(&s_f, ft + 1u, 8u)) {
    return 0;
  }
  p->sz_filter_work = s_f;
  /* Sort work: 2x ping-pong keys + 2x ping-pong vals + null/valid scratch */
  if (!dw_add_aligned(&s_s, mr, 8u) || !dw_add_aligned(&s_s, mr, 8u) ||
      !dw_add_aligned(&s_s, mr, 8u) || !dw_add_aligned(&s_s, mr, 8u) ||
      !dw_add_aligned(&s_s, mr, 8u) || !dw_add_aligned(&s_s, 8u * 2048u, 8u)) {
    return 0;
  }
  if (!dw_add_aligned(&s_lb8, st * 256u, 4u) ||
      !dw_add_aligned(&s_lb8, st * 256u, 8u) ||
      !dw_add_aligned(&s_lb8, st * 256u, 8u) ||
      !dw_add_aligned(&s_h11, st * 2048u, 4u) ||
      !dw_u64_add(s_s, dw_max_u64(s_lb8, s_h11), &s_s)) {
    return 0;
  }
  p->sz_sort_work = s_s;
  /* Join work: build+probe part bufs + match_count + lookback + max(sort, mr*8) */
  if (!dw_add_aligned(&s_j, mb, 16u) || !dw_add_aligned(&s_j, mr, 16u) ||
      !dw_add_aligned(&s_j, mr, 4u) || !dw_u64_add(s_j, s_f, &s_j) ||
      !dw_add_aligned(&mr8, mr, 8u) ||
      !dw_u64_add(s_j, dw_max_u64(s_s, mr8), &s_j)) {
    return 0;
  }
  p->sz_join_work = s_j;
  /* Agg work */
  if (!dw_add_aligned(&s_a1, (uint64_t)DW_PLAN_MAX_CTAS,
                      (uint64_t)DW_PLAN_MAX_DENSE_SMEM)) {
    return 0;
  }
  if (!dw_next_pow2_u64(dw_max_u64(16u, 2u * (uint64_t)cfg->max_groups),
                        &g_cap)) {
    return 0;
  }
  if (!dw_add_aligned(&s_a2, g_cap + 1u, (uint64_t)DW_PLAN_AGG_ENTRY_BYTES) ||
      !dw_add_aligned(&s_a2, mr, 16u) || !dw_add_aligned(&s_a2, P + 1u, 4u) ||
      !dw_u64_add(s_a2, s_s, &s_a2)) {
    return 0;
  }
  p->sz_agg_work = dw_max_u64(s_a1, s_a2);
  /* TPC-H / ClickBench work */
  if (!dw_add_aligned(&s_q1, (uint64_t)DW_PLAN_MAX_CTAS,
                      (uint64_t)DW_PLAN_Q1_CTA_BYTES) ||
      !dw_add_aligned(&s_q9, (uint64_t)DW_PLAN_MAX_CTAS,
                      (uint64_t)DW_PLAN_Q9_CTA_BYTES) ||
      !dw_add_aligned(&s_qd, mr, 4u) || !dw_add_aligned(&s_qd, mr, 8u) ||
      !dw_u64_add(s_qd, s_s, &s_qd) ||
      !dw_add_aligned(&s_cb, 1024u, 16u) ||
      !dw_u64_add(s_cb, p->sz_agg_work, &s_cb)) {
    return 0;
  }
  p->sz_tpch_work = dw_max_u64(dw_max_u64(s_q1, s_q9), dw_max_u64(s_qd, s_cb));
  if (!dw_compute_vec_work(cfg, &p->sz_vec_work)) return 0;
  p->sz_r4 = dw_max_u64(
      dw_max_u64(dw_max_u64(p->sz_filter_work, p->sz_sort_work),
                 dw_max_u64(p->sz_join_work, p->sz_agg_work)),
      dw_max_u64(p->sz_tpch_work, p->sz_vec_work));
  return 1;
}

static inline int dw_compute_plan_inline(const DwConfig *cfg,
                                         DwArenaPlan *out_plan) {
  DwArenaPlan p;
  uint64_t mb = 0, cur = 0;
  int rc = dw_validate_config(cfg);
  if (rc != DW_OK) return rc;
  if (out_plan == NULL) return DW_ERR_INVALID_ARG;
  memset(&p, 0, sizeof(p));
  p.abi_version = DW_GPU_ABI_VERSION;
  p.struct_size = (uint32_t)sizeof(DwArenaPlan);
  if (!dw_compute_r0(cfg, &p) || !dw_compute_r1(cfg, &p, &mb) ||
      !dw_compute_r2(cfg, &p)) {
    return DW_ERR_PLAN_INVALID;
  }
  p.sz_r3 = DW_PLAN_CTRL_BYTES;
  if (!dw_compute_r4(cfg, mb, &p)) return DW_ERR_PLAN_INVALID;
  p.off_r0 = cur;
  if (!dw_u64_add(cur, p.sz_r0, &cur)) return DW_ERR_PLAN_INVALID;
  p.off_r1 = cur;
  if (!dw_u64_add(cur, p.sz_r1, &cur)) return DW_ERR_PLAN_INVALID;
  p.off_r2 = cur;
  if (!dw_u64_add(cur, p.sz_r2, &cur)) return DW_ERR_PLAN_INVALID;
  p.off_r3 = cur;
  if (!dw_u64_add(cur, p.sz_r3, &cur)) return DW_ERR_PLAN_INVALID;
  p.off_r4 = cur;
  if (!dw_u64_add(cur, p.sz_r4, &cur)) return DW_ERR_PLAN_INVALID;
  p.total_slab_bytes = cur;
  if (cfg->vram_budget_bytes > 0u &&
      p.total_slab_bytes > cfg->vram_budget_bytes) {
    return DW_ERR_VRAM_BUDGET;
  }
  *out_plan = p;
  return DW_OK;
}

#ifdef __cplusplus
}
#endif

#endif /* DW_ARENA_MANIFEST_H */
