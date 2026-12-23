#ifndef ALIEN_ML_RT_CPU_FUSED_OPS_H
#define ALIEN_ML_RT_CPU_FUSED_OPS_H
#ifndef ALIEN_ML_HAVE_C9C_CPU_SCALAR_LEAVES
#error "rt_cpu_fused_ops.h requires -DALIEN_ML_HAVE_C9C_CPU_SCALAR_LEAVES"
#endif

#include "rt_common.h"

#ifndef ALIEN_ML_HAVE_W7_CPUFUSED_LEAVES
#error "ext/ml/rt_cpu_fused_ops.h requires -DALIEN_ML_HAVE_W7_CPUFUSED_LEAVES + rt_w7_cpufused_*_leaves.o"
#endif

/* -------------------------------------------------------------------------
 * CPU Fused Operators (CR1-W3):
 *   1. GEMM_EPI       : C = act(A @ B (+ bias broadcast) (+ residual))
 *                       with tile-hot epilogue reusing rt_gemm_f32_tile and
 *                       rt_gemv_f32_nrange (bit-identical to unfused f32 ops).
 *   2. LAYERNORM_FWD  : two-pass f32 LayerNorm with an f64 fallback.
 *   3. LAYERNORM_BWD  : fused LayerNorm backward packing [dx, dw(, db)] with
 *                       deterministic fixed-block reduction for dw/db.
 *   4. EW_CHAIN       : single-pass L1-blocked f32 unary/binary-with-scalar
 *                       elementwise chain fusion (up to 16 ops).
 * All pure-integer parsing, validation, workspace sizing, quantized repacking,
 * partitioning, block-table/KV verification, and speculative FSM logic live in
 * freestanding Typed Alien-S (ext/ml/kernels/rt_w7_cpufused_*_leaves.aln).
 * ------------------------------------------------------------------------- */

typedef enum {
    RT_EPI_NONE = 0,
    RT_EPI_RELU = 1,
    RT_EPI_SILU = 2,
    RT_EPI_GELU_ERF = 3,
    RT_EPI_GELU_TANH = 4,
    RT_EPI_SIGMOID = 5,
    RT_EPI_RELU_BWD = 6
} RtGemmEpiAct;

/* Pinned flat ABI layouts matching rt_w7_cpufused_{core,wpack,llama}_leaves.aln. */
typedef struct {
    int64_t flags, a_dt, b_dt, bias_dt, res_dt, a_n, b_n, bias_n, res_n;
    int64_t m, n, k, min_work_pool, nsplit_max_m, nsplit_aspect, n_unit_f32, pool_max_t, pad0;
} W7GemmEpiReq;
typedef struct { int64_t err_id, act, mk, kn, mn, need_zero, mode, max_t, n_unit; } W7GemmEpiPlan;
typedef struct { int64_t err_id, md, max_t; } W7LnFwdPlan;
typedef struct { int64_t err_id, md, total, n_blks, blk_bytes, wide_dims, max_t; } W7LnBwdPlan;
typedef struct {
    int64_t flags, esz, rank, in_numel, in_off, out_numel, out_off;
    int64_t sh0, sh1, sh2, is0, is1, is2, os0, os1, os2, pool_nt;
} W7StridedReq;
typedef struct { int64_t d0, d1, d2, s0, s1, s2, nt; } W7StridedPlan;
typedef struct {
    int64_t ka, ngrp, bytes, off_asum, off_gsum, off_azero, off_as8, qt, gt, chunk, units;
} W7WpqGemmPlan;
typedef struct {
    int64_t nl, d, ff, nh, nk, hd, v, n_pos, width, bs;
    int64_t kw, vd, dd, kwd, ffd, np_hd, eps_u32, sc_u32;
} W7LvGeom;
typedef struct { int64_t nt, sz_md, sz_mk, sz_mf, sz_lg, sz_as, sz_af, tot; } W7LvWsPlan;
typedef struct { int64_t uq, uk, qkv_tot, uff, ulm, use_dyn, ch_qkv, ch_o, ch_mlp, ch_lm; } W7LvSched;
typedef struct {
    int64_t nl, d, ff, nh, nk, hd, v, kw, vd, dd, kwd, ffd, dn_hd, tn_hd;
    int64_t d_mode, d_npos, d_bs, t_npos, t_bs;
    int64_t pending0, base_pos, d_base, d_plen, t_base, t_plen, d_w, t_w, n_eos;
    int64_t te_u32, tsc_u32, de_u32, dsc_u32, t_end, d_end;
} W7LsGeom;
typedef struct {
    int64_t d, kw, ff, v, hd, k_draft, t_plen, d_plen, d_mode;
    int64_t max_new, pool_nt, sz_ds_raw, sz_ts_raw, max_slot_bytes;
} W7LsWsReq;
typedef struct {
    int64_t max_m, nt, need_ubuf, sz_md, sz_mk, sz_mf, sz_lg, sz_ub;
    int64_t sz_qad, sz_dad, sz_qaf, sz_daf, sz_as, sz_af, sz_ds, sz_ts, sz_em, tot, scr_tot;
} W7LsWsPlan;
typedef struct {
    int64_t pending0, base_pos, d_base, t_base, k_draft, max_new, t_bs;
    int64_t n_emit, accepted, drafted, rounds, status, finish_code, d_kv_committed, t_kv_committed;
    int64_t phase, cur_pos, d_kv_len, t_kv_len, pending, kcur, z_streak, skip, d_feed_len, k_eff, stop0;
} W7LsState;

#define W7_PIN_F(S, f, idx) (offsetof(S, f) == (size_t)(idx) * 8u)
_Static_assert(sizeof(W7GemmEpiReq) == 144 &&
               W7_PIN_F(W7GemmEpiReq, flags, 0) && W7_PIN_F(W7GemmEpiReq, a_dt, 1) &&
               W7_PIN_F(W7GemmEpiReq, b_dt, 2) && W7_PIN_F(W7GemmEpiReq, bias_dt, 3) &&
               W7_PIN_F(W7GemmEpiReq, res_dt, 4) && W7_PIN_F(W7GemmEpiReq, a_n, 5) &&
               W7_PIN_F(W7GemmEpiReq, b_n, 6) && W7_PIN_F(W7GemmEpiReq, bias_n, 7) &&
               W7_PIN_F(W7GemmEpiReq, res_n, 8) && W7_PIN_F(W7GemmEpiReq, m, 9) &&
               W7_PIN_F(W7GemmEpiReq, n, 10) && W7_PIN_F(W7GemmEpiReq, k, 11) &&
               W7_PIN_F(W7GemmEpiReq, min_work_pool, 12) && W7_PIN_F(W7GemmEpiReq, nsplit_max_m, 13) &&
               W7_PIN_F(W7GemmEpiReq, nsplit_aspect, 14) && W7_PIN_F(W7GemmEpiReq, n_unit_f32, 15) &&
               W7_PIN_F(W7GemmEpiReq, pool_max_t, 16) && W7_PIN_F(W7GemmEpiReq, pad0, 17),
               "W7GemmEpiReq layout");
_Static_assert(sizeof(W7GemmEpiPlan) == 72 &&
               W7_PIN_F(W7GemmEpiPlan, err_id, 0) && W7_PIN_F(W7GemmEpiPlan, act, 1) &&
               W7_PIN_F(W7GemmEpiPlan, mk, 2) && W7_PIN_F(W7GemmEpiPlan, kn, 3) &&
               W7_PIN_F(W7GemmEpiPlan, mn, 4) && W7_PIN_F(W7GemmEpiPlan, need_zero, 5) &&
               W7_PIN_F(W7GemmEpiPlan, mode, 6) && W7_PIN_F(W7GemmEpiPlan, max_t, 7) &&
               W7_PIN_F(W7GemmEpiPlan, n_unit, 8), "W7GemmEpiPlan layout");
_Static_assert(sizeof(W7LnFwdPlan) == 24 &&
               W7_PIN_F(W7LnFwdPlan, err_id, 0) && W7_PIN_F(W7LnFwdPlan, md, 1) &&
               W7_PIN_F(W7LnFwdPlan, max_t, 2) &&
               sizeof(W7LnBwdPlan) == 56 &&
               W7_PIN_F(W7LnBwdPlan, err_id, 0) && W7_PIN_F(W7LnBwdPlan, md, 1) &&
               W7_PIN_F(W7LnBwdPlan, total, 2) && W7_PIN_F(W7LnBwdPlan, n_blks, 3) &&
               W7_PIN_F(W7LnBwdPlan, blk_bytes, 4) && W7_PIN_F(W7LnBwdPlan, wide_dims, 5) &&
               W7_PIN_F(W7LnBwdPlan, max_t, 6), "W7Ln layout");
_Static_assert(sizeof(W7StridedReq) == 136 &&
               W7_PIN_F(W7StridedReq, flags, 0) && W7_PIN_F(W7StridedReq, esz, 1) &&
               W7_PIN_F(W7StridedReq, rank, 2) && W7_PIN_F(W7StridedReq, in_numel, 3) &&
               W7_PIN_F(W7StridedReq, in_off, 4) && W7_PIN_F(W7StridedReq, out_numel, 5) &&
               W7_PIN_F(W7StridedReq, out_off, 6) && W7_PIN_F(W7StridedReq, sh0, 7) &&
               W7_PIN_F(W7StridedReq, sh1, 8) && W7_PIN_F(W7StridedReq, sh2, 9) &&
               W7_PIN_F(W7StridedReq, is0, 10) && W7_PIN_F(W7StridedReq, is1, 11) &&
               W7_PIN_F(W7StridedReq, is2, 12) && W7_PIN_F(W7StridedReq, os0, 13) &&
               W7_PIN_F(W7StridedReq, os1, 14) && W7_PIN_F(W7StridedReq, os2, 15) &&
               W7_PIN_F(W7StridedReq, pool_nt, 16) &&
               sizeof(W7StridedPlan) == 56 &&
               W7_PIN_F(W7StridedPlan, d0, 0) && W7_PIN_F(W7StridedPlan, d1, 1) &&
               W7_PIN_F(W7StridedPlan, d2, 2) && W7_PIN_F(W7StridedPlan, s0, 3) &&
               W7_PIN_F(W7StridedPlan, s1, 4) && W7_PIN_F(W7StridedPlan, s2, 5) &&
               W7_PIN_F(W7StridedPlan, nt, 6), "W7Strided layout");
_Static_assert(sizeof(W7WpqGemmPlan) == 88 &&
               W7_PIN_F(W7WpqGemmPlan, ka, 0) && W7_PIN_F(W7WpqGemmPlan, ngrp, 1) &&
               W7_PIN_F(W7WpqGemmPlan, bytes, 2) && W7_PIN_F(W7WpqGemmPlan, off_asum, 3) &&
               W7_PIN_F(W7WpqGemmPlan, off_gsum, 4) && W7_PIN_F(W7WpqGemmPlan, off_azero, 5) &&
               W7_PIN_F(W7WpqGemmPlan, off_as8, 6) && W7_PIN_F(W7WpqGemmPlan, qt, 7) &&
               W7_PIN_F(W7WpqGemmPlan, gt, 8) && W7_PIN_F(W7WpqGemmPlan, chunk, 9) &&
               W7_PIN_F(W7WpqGemmPlan, units, 10), "W7WpqGemmPlan layout");
_Static_assert(sizeof(W7LvGeom) == 144 &&
               W7_PIN_F(W7LvGeom, nl, 0) && W7_PIN_F(W7LvGeom, d, 1) &&
               W7_PIN_F(W7LvGeom, ff, 2) && W7_PIN_F(W7LvGeom, nh, 3) &&
               W7_PIN_F(W7LvGeom, nk, 4) && W7_PIN_F(W7LvGeom, hd, 5) &&
               W7_PIN_F(W7LvGeom, v, 6) && W7_PIN_F(W7LvGeom, n_pos, 7) &&
               W7_PIN_F(W7LvGeom, width, 8) && W7_PIN_F(W7LvGeom, bs, 9) &&
               W7_PIN_F(W7LvGeom, kw, 10) && W7_PIN_F(W7LvGeom, vd, 11) &&
               W7_PIN_F(W7LvGeom, dd, 12) && W7_PIN_F(W7LvGeom, kwd, 13) &&
               W7_PIN_F(W7LvGeom, ffd, 14) && W7_PIN_F(W7LvGeom, np_hd, 15) &&
               W7_PIN_F(W7LvGeom, eps_u32, 16) && W7_PIN_F(W7LvGeom, sc_u32, 17), "W7LvGeom layout");
_Static_assert(sizeof(W7LvWsPlan) == 64 &&
               W7_PIN_F(W7LvWsPlan, nt, 0) && W7_PIN_F(W7LvWsPlan, sz_md, 1) &&
               W7_PIN_F(W7LvWsPlan, sz_mk, 2) && W7_PIN_F(W7LvWsPlan, sz_mf, 3) &&
               W7_PIN_F(W7LvWsPlan, sz_lg, 4) && W7_PIN_F(W7LvWsPlan, sz_as, 5) &&
               W7_PIN_F(W7LvWsPlan, sz_af, 6) && W7_PIN_F(W7LvWsPlan, tot, 7) &&
               sizeof(W7LvSched) == 80 &&
               W7_PIN_F(W7LvSched, uq, 0) && W7_PIN_F(W7LvSched, uk, 1) &&
               W7_PIN_F(W7LvSched, qkv_tot, 2) && W7_PIN_F(W7LvSched, uff, 3) &&
               W7_PIN_F(W7LvSched, ulm, 4) && W7_PIN_F(W7LvSched, use_dyn, 5) &&
               W7_PIN_F(W7LvSched, ch_qkv, 6) && W7_PIN_F(W7LvSched, ch_o, 7) &&
               W7_PIN_F(W7LvSched, ch_mlp, 8) && W7_PIN_F(W7LvSched, ch_lm, 9), "W7LvWs/Sched layout");
_Static_assert(sizeof(W7LsGeom) == 272 &&
               W7_PIN_F(W7LsGeom, nl, 0) && W7_PIN_F(W7LsGeom, d, 1) &&
               W7_PIN_F(W7LsGeom, ff, 2) && W7_PIN_F(W7LsGeom, nh, 3) &&
               W7_PIN_F(W7LsGeom, nk, 4) && W7_PIN_F(W7LsGeom, hd, 5) &&
               W7_PIN_F(W7LsGeom, v, 6) && W7_PIN_F(W7LsGeom, kw, 7) &&
               W7_PIN_F(W7LsGeom, vd, 8) && W7_PIN_F(W7LsGeom, dd, 9) &&
               W7_PIN_F(W7LsGeom, kwd, 10) && W7_PIN_F(W7LsGeom, ffd, 11) &&
               W7_PIN_F(W7LsGeom, dn_hd, 12) && W7_PIN_F(W7LsGeom, tn_hd, 13) &&
               W7_PIN_F(W7LsGeom, d_mode, 14) && W7_PIN_F(W7LsGeom, d_npos, 15) &&
               W7_PIN_F(W7LsGeom, d_bs, 16) && W7_PIN_F(W7LsGeom, t_npos, 17) &&
               W7_PIN_F(W7LsGeom, t_bs, 18) && W7_PIN_F(W7LsGeom, pending0, 19) &&
               W7_PIN_F(W7LsGeom, base_pos, 20) && W7_PIN_F(W7LsGeom, d_base, 21) &&
               W7_PIN_F(W7LsGeom, d_plen, 22) && W7_PIN_F(W7LsGeom, t_base, 23) &&
               W7_PIN_F(W7LsGeom, t_plen, 24) && W7_PIN_F(W7LsGeom, d_w, 25) &&
               W7_PIN_F(W7LsGeom, t_w, 26) && W7_PIN_F(W7LsGeom, n_eos, 27) &&
               W7_PIN_F(W7LsGeom, te_u32, 28) && W7_PIN_F(W7LsGeom, tsc_u32, 29) &&
               W7_PIN_F(W7LsGeom, de_u32, 30) && W7_PIN_F(W7LsGeom, dsc_u32, 31) &&
               W7_PIN_F(W7LsGeom, t_end, 32) && W7_PIN_F(W7LsGeom, d_end, 33), "W7LsGeom layout");
_Static_assert(sizeof(W7LsWsReq) == 112 &&
               W7_PIN_F(W7LsWsReq, d, 0) && W7_PIN_F(W7LsWsReq, kw, 1) &&
               W7_PIN_F(W7LsWsReq, ff, 2) && W7_PIN_F(W7LsWsReq, v, 3) &&
               W7_PIN_F(W7LsWsReq, hd, 4) && W7_PIN_F(W7LsWsReq, k_draft, 5) &&
               W7_PIN_F(W7LsWsReq, t_plen, 6) && W7_PIN_F(W7LsWsReq, d_plen, 7) &&
               W7_PIN_F(W7LsWsReq, d_mode, 8) && W7_PIN_F(W7LsWsReq, max_new, 9) &&
               W7_PIN_F(W7LsWsReq, pool_nt, 10) && W7_PIN_F(W7LsWsReq, sz_ds_raw, 11) &&
               W7_PIN_F(W7LsWsReq, sz_ts_raw, 12) && W7_PIN_F(W7LsWsReq, max_slot_bytes, 13),
               "W7LsWsReq layout");
_Static_assert(sizeof(W7LsWsPlan) == 152 &&
               W7_PIN_F(W7LsWsPlan, max_m, 0) && W7_PIN_F(W7LsWsPlan, nt, 1) &&
               W7_PIN_F(W7LsWsPlan, need_ubuf, 2) && W7_PIN_F(W7LsWsPlan, sz_md, 3) &&
               W7_PIN_F(W7LsWsPlan, sz_mk, 4) && W7_PIN_F(W7LsWsPlan, sz_mf, 5) &&
               W7_PIN_F(W7LsWsPlan, sz_lg, 6) && W7_PIN_F(W7LsWsPlan, sz_ub, 7) &&
               W7_PIN_F(W7LsWsPlan, sz_qad, 8) && W7_PIN_F(W7LsWsPlan, sz_dad, 9) &&
               W7_PIN_F(W7LsWsPlan, sz_qaf, 10) && W7_PIN_F(W7LsWsPlan, sz_daf, 11) &&
               W7_PIN_F(W7LsWsPlan, sz_as, 12) && W7_PIN_F(W7LsWsPlan, sz_af, 13) &&
               W7_PIN_F(W7LsWsPlan, sz_ds, 14) && W7_PIN_F(W7LsWsPlan, sz_ts, 15) &&
               W7_PIN_F(W7LsWsPlan, sz_em, 16) && W7_PIN_F(W7LsWsPlan, tot, 17) &&
               W7_PIN_F(W7LsWsPlan, scr_tot, 18), "W7LsWsPlan layout");
_Static_assert(sizeof(W7LsState) == 208 &&
               W7_PIN_F(W7LsState, pending0, 0) && W7_PIN_F(W7LsState, base_pos, 1) &&
               W7_PIN_F(W7LsState, d_base, 2) && W7_PIN_F(W7LsState, t_base, 3) &&
               W7_PIN_F(W7LsState, k_draft, 4) && W7_PIN_F(W7LsState, max_new, 5) &&
               W7_PIN_F(W7LsState, t_bs, 6) && W7_PIN_F(W7LsState, n_emit, 7) &&
               W7_PIN_F(W7LsState, accepted, 8) && W7_PIN_F(W7LsState, drafted, 9) &&
               W7_PIN_F(W7LsState, rounds, 10) && W7_PIN_F(W7LsState, status, 11) &&
               W7_PIN_F(W7LsState, finish_code, 12) && W7_PIN_F(W7LsState, d_kv_committed, 13) &&
               W7_PIN_F(W7LsState, t_kv_committed, 14) && W7_PIN_F(W7LsState, phase, 15) &&
               W7_PIN_F(W7LsState, cur_pos, 16) && W7_PIN_F(W7LsState, d_kv_len, 17) &&
               W7_PIN_F(W7LsState, t_kv_len, 18) && W7_PIN_F(W7LsState, pending, 19) &&
               W7_PIN_F(W7LsState, kcur, 20) && W7_PIN_F(W7LsState, z_streak, 21) &&
               W7_PIN_F(W7LsState, skip, 22) && W7_PIN_F(W7LsState, d_feed_len, 23) &&
               W7_PIN_F(W7LsState, k_eff, 24) && W7_PIN_F(W7LsState, stop0, 25), "W7LsState layout");
#undef W7_PIN_F
_Static_assert(RT_EPI_NONE == 0 && RT_EPI_RELU == 1 && RT_EPI_SILU == 2 && RT_EPI_GELU_ERF == 3 &&
               RT_EPI_GELU_TANH == 4 && RT_EPI_SIGMOID == 5 && RT_EPI_RELU_BWD == 6, "RtGemmEpiAct enums");
#define RT_LV_ATTN_STACK_CAP 256
_Static_assert(DT_F32 == 0 && DT_F64 == 1 && DT_I32 == 2 && DT_I64 == 4 && DT_F16 == 7 && DT_U8 == 9 &&
               RT_POOL_MAX_THREADS == 16 && RT_QD_QK == 32 && RT_QD_NR == 16 &&
               RT_WPACK_NR == 32 && RT_WPB_NR == 32 && (int64_t)RT_WP_DECODE_BYTES == 262144 &&
               RT_LV_ATTN_STACK_CAP == 256,
               "RtDtype, pool, QD, WPACK & LV ABI constants");

extern int64_t w7cf_mul_i64_nonneg(int64_t a, int64_t b, uint8_t *out, int64_t out_len);
extern int64_t w7cf_partition_units(int64_t n, int64_t unit, int64_t tid, int64_t nt, uint8_t *out, int64_t out_len);
extern int64_t w7cf_f32_all_finite(const uint8_t *buf, int64_t buf_len, int64_t n);
extern int64_t w7cf_parse_gemm_epi_act(const uint8_t *s, int64_t s_len);
extern int64_t w7cf_gemm_epi_mb_step(int64_t nc);
extern int64_t w7cf_gemm_epi_pool_bounds(int64_t m, int64_t n, int64_t n_unit, int64_t tid, int64_t nt, uint8_t *out, int64_t out_len);
extern int64_t w7cf_plan_gemm_epi(const uint8_t *act_s, int64_t act_len, const uint8_t *req, int64_t req_len, uint8_t *out, int64_t out_len);
extern int64_t w7cf_plan_ln_fwd(int64_t flags, int64_t x_dt, int64_t w_dt, int64_t b_dt, int64_t x_n, int64_t w_n, int64_t b_n, int64_t m, int64_t d, int64_t eps_u32, int64_t pool_max_t, uint8_t *out, int64_t out_len);
extern int64_t w7cf_plan_ln_bwd(int64_t flags, int64_t dy_dt, int64_t x_dt, int64_t w_dt, int64_t dy_n, int64_t x_n, int64_t w_n, int64_t m, int64_t d, int64_t eps_u32, int64_t pool_max_t, uint8_t *out, int64_t out_len);
extern int64_t w7cf_ew_chain_parse_step(const uint8_t *tok, int64_t tok_len, uint8_t *out, int64_t out_len);
extern int64_t w7cf_plan_ew_chain(int64_t flags, int64_t in_dt, int64_t in_n, int64_t n_steps, int64_t pool_max_t);
extern int64_t w7cf_ewp_plan_op(int64_t kind, const uint8_t *op_s, int64_t op_len, int64_t flags, int64_t a_dt, int64_t b_dt, int64_t dst_dt, int64_t a_n, int64_t b_n, int64_t pool_nt);
extern int64_t w7cf_cpy_concat2_plan(int64_t flags, int64_t a_dt, int64_t b_dt, int64_t a_n, int64_t b_n, int64_t esz, int64_t rows, int64_t a_cols, int64_t b_cols, int64_t pool_nt, uint8_t *out, int64_t out_len);
extern int64_t w7cf_cpy_strided_plan(const uint8_t *req, int64_t req_len, uint8_t *out, int64_t out_len);
extern int64_t w7cf_pin_parse_proc_stat(const uint8_t *buf, int64_t buf_len, uint8_t *idle_out, int64_t idle_len, int64_t cap);
extern int64_t w7cf_pin_select_idle(const uint8_t *before_u64, int64_t before_len, const uint8_t *after_u64, int64_t after_len, const uint8_t *allowed_bits, int64_t allowed_len, int64_t cap, int64_t nt, uint8_t *order_out, int64_t order_len);
extern int64_t w7cf_wpack_parse_fmt(const uint8_t *s, int64_t s_len);
extern int64_t w7cf_wpack_q8_bytes(int64_t n, int64_t k);
extern int64_t w7cf_wpack_q4_bytes(int64_t n, int64_t k);
extern int64_t w7cf_wpack_q80_bytes(int64_t n, int64_t k);
extern int64_t w7cf_wpq_panel_range(int64_t ng, int64_t tid, int64_t nt, uint8_t *out, int64_t out_len);
extern int64_t w7cf_wpq_pack_q8_range(const uint8_t *qw, int64_t qw_len, uint8_t *dst, int64_t dst_len, int64_t n, int64_t k, int64_t g0, int64_t g1);
extern int64_t w7cf_wpq_pack_q4_range(const uint8_t *qw, int64_t qw_len, const uint8_t *sc, int64_t sc_len, uint8_t *dst, int64_t dst_len, int64_t n, int64_t k, int64_t g0, int64_t g1);
extern int64_t w7cf_wpq0_pack_range(const uint8_t *qw, int64_t qw_len, uint8_t *dst, int64_t dst_len, int64_t n, int64_t k, int64_t p0, int64_t p1);
extern int64_t w7cf_plan_wpq_gemm(int64_t m, int64_t n, int64_t k, int64_t q4, int64_t pool_nt, uint8_t *out, int64_t out_len);
extern int64_t w7cf_plan_wpq0_gemm(int64_t m, int64_t n, int64_t k, int64_t pool_nt, uint8_t *out, int64_t out_len);
extern int64_t w7cf_plan_wpack_qgemm(const uint8_t *mode_s, int64_t mode_len, int64_t flags, int64_t a_dt, int64_t qw_dt, int64_t sc_dt, int64_t a_n, int64_t qw_n, int64_t sc_n, int64_t m, int64_t n, int64_t k, uint8_t *out, int64_t out_len);
extern int64_t w7cf_lv_bt_ht_cap(int64_t bs, int64_t start_pos, int64_t end_pos_excl);
extern int64_t w7cf_lv_check_writable_bt(const uint8_t *bt, int64_t bt_len, int64_t bs, int64_t start_pos, int64_t end_pos_excl, int64_t num_blocks, uint8_t *ht, int64_t ht_len);
extern int64_t w7cf_lv_check_kv_handles(const uint8_t *tkv, int64_t tkv_len, int64_t nl, const uint8_t *dkv, int64_t dkv_len, int64_t has_draft, uint8_t *ht, int64_t ht_len);
extern int64_t w7cf_lv_validate_geom(const uint8_t *desc_buf, int64_t desc_len, int64_t desc_n, int64_t meta_n, int64_t kv_n, int64_t m, uint8_t *out, int64_t out_len);
extern int64_t w7cf_lv_validate_meta(const uint8_t *meta_buf, int64_t meta_len, int64_t m, int64_t v, int64_t n_pos, int64_t width, int64_t bs);
extern int64_t w7cf_lv_plan_workspace(int64_t m, int64_t d, int64_t kw, int64_t ff, int64_t v, int64_t hd, int64_t pool_nt, int64_t max_slot_bytes, uint8_t *out, int64_t out_len);
extern int64_t w7cf_lv_qkv_subranges(int64_t uq, int64_t uk, int64_t d, int64_t kw, int64_t u0, int64_t u1, uint8_t *out, int64_t out_len);
extern int64_t w7cf_lv_worker_sched(int64_t d, int64_t kw, int64_t ff, int64_t v, int64_t nt, int64_t is_draft, uint8_t *out, int64_t out_len);
extern int64_t w7cf_f32_argmax_probe(const uint8_t *logits, int64_t logits_len, int64_t v, uint8_t *out, int64_t out_len);
extern int64_t w7cf_ls_qslot_sizes(int64_t mode, int64_t n, int64_t k, uint8_t *out, int64_t out_len);
extern int64_t w7cf_ls_validate_geom(const uint8_t *pack_buf, int64_t pack_len, int64_t pack_n, const uint8_t *meta_buf, int64_t meta_len, int64_t meta_n, int64_t k_draft, int64_t max_new, int64_t has_avx512, uint8_t *out, int64_t out_len);
extern int64_t w7cf_ls_plan_workspace(const uint8_t *req, int64_t req_len, uint8_t *out, int64_t out_len);
extern int64_t w7cf_ls_init_state(uint8_t *st, int64_t st_len, const uint8_t *eos_buf, int64_t eos_len, int64_t n_eos, uint8_t *emitted, int64_t em_len, uint8_t *d_feed, int64_t df_len);
extern int64_t w7cf_ls_next_step(uint8_t *st, int64_t st_len, const uint8_t *t_bt, int64_t bt_len, uint8_t *t_toks, int64_t tk_len, uint8_t *t_poss, int64_t ps_len, uint8_t *t_slots, int64_t sl_len);
extern int64_t w7cf_ls_fill_target_slots(const uint8_t *st, int64_t st_len, const uint8_t *t_bt, int64_t bt_len, const uint8_t *src_toks, int64_t src_len, int64_t mode, int64_t m, uint8_t *t_toks, int64_t tk_len, uint8_t *t_poss, int64_t ps_len, uint8_t *t_slots, int64_t sl_len);
extern int64_t w7cf_ls_commit_plain(uint8_t *st, int64_t st_len, int64_t tok, const uint8_t *eos_buf, int64_t eos_len, int64_t n_eos, uint8_t *emitted, int64_t em_len, uint8_t *d_feed, int64_t df_len);
extern int64_t w7cf_ls_commit_verify(uint8_t *st, int64_t st_len, const uint8_t *target_toks, int64_t tt_len, const uint8_t *props, int64_t pr_len, const uint8_t *eos_buf, int64_t eos_len, int64_t n_eos, int64_t k_opt, uint8_t *emitted, int64_t em_len, uint8_t *d_feed, int64_t df_len);

static inline bool rt_w7c_err(char *errcode, char *errbuf, size_t errsz, int64_t id, const char *op) {
    static const char *const codes[9] = {
        "", "ERR_INVALID_ARG", "BAD_OP", "BAD_DTYPE", "ERR_INVALID_ARG",
        "SHAPE_MISMATCH", "ERR_INVALID_ARG", "ERR_OOM", "ERR_INVALID_ARG"
    };
    static const char *const msgs[9] = {
        "", "is CPU-only", "unknown GEMM_EPI activation", "requires f32 tensors",
        "relu_bwd requires res and no bias", "shape mismatch", "bad dims or eps",
        "workspace overflow", "requires 1..16 steps"
    };
    int64_t k = (id >= 1 && id <= 8) ? id : 1;
    return rt_op_errf(errcode, errbuf, errsz, codes[k], "%s %s", op, msgs[k]);
}

static inline bool rt_parse_gemm_epi_act(const char *s, RtGemmEpiAct *out) {
    if (!s || !out) return false;
    int64_t v = w7cf_parse_gemm_epi_act((const uint8_t *)s, (int64_t)strnlen(s, 16));
    if (v < 0) return false;
    *out = (RtGemmEpiAct)v;
    return true;
}

/* gelu_tanh(x) = 0.5 * x * (1 + tanh(sqrt(2 / pi) * (x + 0.044715 * x^3))) with the lane-wise tanh, so
 * it equals that composition of eager f32 ops bit for bit for every finite x (gelu_tanh(-inf) is the
 * limit 0). Beyond |x| = 10 the tanh argument exceeds 43, where tanhf is exactly +-1 and the result is
 * exactly x or -0.0: this returns those (and NaN unchanged, the limit 0 at -Inf) from the bits alone,
 * with no FP compare and no x^3 (which overflows past 6.9e12), so +-Inf, +-FLT_MAX and NaN raise no
 * FE_INVALID / FE_OVERFLOW. Meaningful only for |x| > 10 or NaN. */
static inline float rt_gelu_tanh_edge_f32(float x) {
    uint32_t u = rt_f32_bits(x), ax = u & 0x7fffffffu;
    if (ax > 0x7f800000u || !(u >> 31)) return x;
    return ax == 0x7f800000u ? 0.0f : -0.0f;
}

#if defined(__AVX512F__)
/* gelu_tanh of 16 lanes; a lane's result is meaningful only for |x| <= 10. */
static inline __m512 rt_avx512_gelu_tanh_poly_ps(__m512 vx) {
    __m512 x3 = _mm512_mul_ps(_mm512_mul_ps(vx, vx), vx);
    __m512 inner = _mm512_mul_ps(_mm512_set1_ps(0.7978845608028654f),
                                 _mm512_add_ps(vx, _mm512_mul_ps(_mm512_set1_ps(0.044715f), x3)));
    return _mm512_mul_ps(_mm512_mul_ps(_mm512_set1_ps(0.5f), vx),
                         _mm512_add_ps(_mm512_set1_ps(1.0f), rt_avx512_tanh_ps(inner)));
}

/* Lane-wise gelu_tanh (see rt_avx512_silu_ps): |x| > 10 and NaN lanes take rt_gelu_tanh_edge_f32. */
static inline __m512 rt_avx512_gelu_tanh_ps(__m512 vx) {
    __mmask16 bad = rt_avx512_out_of_range(vx, 10.0f);
    if (__builtin_expect(bad == 0, 1)) return rt_avx512_gelu_tanh_poly_ps(vx);
    return rt_avx512_bad_lanes_ps(vx, bad, rt_avx512_gelu_tanh_poly_ps, rt_gelu_tanh_edge_f32);
}
#endif

/* Scalar gelu_tanh equal to one lane of rt_avx512_gelu_tanh_ps; without AVX-512 the formula with the
 * libm tanh for |x| <= 10. */
static inline float rt_gelu_tanh_f32(float x) {
    if (rt_f32_abs_bits(x) > rt_f32_abs_bits(10.0f)) return rt_gelu_tanh_edge_f32(x);
#if defined(__AVX512F__)
    return _mm_cvtss_f32(_mm512_castps512_ps128(rt_avx512_gelu_tanh_poly_ps(_mm512_set1_ps(x))));
#else
    float x3 = x * x * x;
    float inner = 0.7978845608028654f * (x + 0.044715f * x3);
    return 0.5f * x * (1.0f + rt_tanh_f32(inner));
#endif
}

/* Applies activation in-place to contiguous flat f32 slice [0, n) through the lane-wise kernels of
 * rt_op_ew_unary, so the result never depends on where the slice starts or how a caller tiles it. */
static void rt_gemm_epi_act_flat_f32(float * __restrict__ p, int64_t n, RtGemmEpiAct act) {
    switch (act) {
        case RT_EPI_NONE:
        case RT_EPI_RELU_BWD:
            return;
        case RT_EPI_RELU:
#if defined(__AVX512F__)
            rt_avx512_map_ps(p, p, n, rt_avx512_relu_ps);
#else
            for (int64_t i = 0; i < n; ++i) p[i] = rt_relu_f32(p[i]);
#endif
            return;
        case RT_EPI_SIGMOID:
#if defined(__AVX512F__)
            rt_avx512_map_ps(p, p, n, rt_avx512_sigmoid_ps);
#else
            for (int64_t i = 0; i < n; ++i) p[i] = rt_sigmoid_f32(p[i]);
#endif
            return;
        case RT_EPI_SILU:
#if defined(__AVX512F__)
            rt_avx512_map_ps(p, p, n, rt_avx512_silu_ps);
#else
            for (int64_t i = 0; i < n; ++i) p[i] = rt_silu_f32(p[i]);
#endif
            return;
        case RT_EPI_GELU_ERF:
#if defined(__AVX512F__)
            rt_avx512_map_ps(p, p, n, rt_avx512_gelu_ps);
#else
            for (int64_t i = 0; i < n; ++i) p[i] = rt_gelu_f32(p[i]);
#endif
            return;
        case RT_EPI_GELU_TANH:
#if defined(__AVX512F__)
            rt_avx512_map_ps(p, p, n, rt_avx512_gelu_tanh_ps);
#else
            for (int64_t i = 0; i < n; ++i) p[i] = rt_gelu_tanh_f32(p[i]);
#endif
            return;
    }
}

/* Applies tile-hot epilogue to C[m0..m1, n0..n1):
 *   1. If act == RT_EPI_RELU_BWD: C[r,c] = (res[r,c] <= 0.0f) ? 0.0f : C[r,c]
 *   2. Else: optional + bias[c], then optional + res[r,c], then optional act. The activation
 *      kernels are lane-wise, so applying them per tile row equals one flat pass over C. */
static void rt_gemm_epi_apply_tile(float * __restrict__ C,
                                   const float * __restrict__ bias,
                                   const float * __restrict__ res,
                                   int64_t N, int64_t m0, int64_t m1,
                                   int64_t n0, int64_t n1,
                                   RtGemmEpiAct act) {
    if (act == RT_EPI_RELU_BWD) {
        for (int64_t r = m0; r < m1; ++r) {
            float * __restrict__ cr = C + r * N + n0;
            const float * __restrict__ zr = res + r * N + n0;
            int64_t nc = n1 - n0;
            int64_t j = 0;
#if defined(__AVX512F__)
            __m512 vzero = _mm512_setzero_ps();
            for (; j + 16 <= nc; j += 16) {
                __m512 vc = _mm512_loadu_ps(cr + j);
                __m512 vz = _mm512_loadu_ps(zr + j);
                __mmask16 m = rt_avx512_le_zero_mask_ps(vz);
                _mm512_storeu_ps(cr + j, _mm512_mask_mov_ps(vc, m, vzero));
            }
#endif
            for (; j < nc; ++j) {
                if (rt_f32_le_zero(zr[j])) cr[j] = 0.0f;
            }
        }
        return;
    }

    int64_t nc = n1 - n0;
    for (int64_t r = m0; r < m1; ++r) {
        float * __restrict__ cr = C + r * N + n0;
        const float * __restrict__ br = bias ? (bias + n0) : NULL;
        const float * __restrict__ rr = res ? (res + r * N + n0) : NULL;
        int64_t j = 0;
#if defined(__AVX512F__)
        if (act == RT_EPI_RELU) {
            for (; j + 16 <= nc; j += 16) {
                __m512 v = _mm512_loadu_ps(cr + j);
                if (br) v = _mm512_add_ps(v, _mm512_loadu_ps(br + j));
                if (rr) v = _mm512_add_ps(v, _mm512_loadu_ps(rr + j));
                _mm512_storeu_ps(cr + j, rt_avx512_relu_ps(v));
            }
            for (; j < nc; ++j) {
                float v = cr[j];
                if (br) v += br[j];
                if (rr) v += rr[j];
                cr[j] = rt_relu_f32(v);
            }
            continue;
        }
        if (act != RT_EPI_NONE) {
            __m512 (*kern)(__m512) =
                act == RT_EPI_SIGMOID ? rt_avx512_sigmoid_ps :
                act == RT_EPI_SILU ? rt_avx512_silu_ps :
                act == RT_EPI_GELU_ERF ? rt_avx512_gelu_ps :
                rt_avx512_gelu_tanh_ps;
            for (; j + 16 <= nc; j += 16) {
                __m512 v = _mm512_loadu_ps(cr + j);
                if (br) v = _mm512_add_ps(v, _mm512_loadu_ps(br + j));
                if (rr) v = _mm512_add_ps(v, _mm512_loadu_ps(rr + j));
                _mm512_storeu_ps(cr + j, kern(v));
            }
            if (j < nc) {
                int64_t t = j;
                if (br && rr) {
                    for (; t < nc; ++t) cr[t] = (cr[t] + br[t]) + rr[t];
                } else if (br) {
                    for (; t < nc; ++t) cr[t] += br[t];
                } else if (rr) {
                    for (; t < nc; ++t) cr[t] += rr[t];
                }
                rt_avx512_map_ps(cr + j, cr + j, nc - j, kern);
            }
            continue;
        }
        if (br && rr) {
            for (; j + 16 <= nc; j += 16) {
                __m512 v = _mm512_add_ps(_mm512_loadu_ps(cr + j), _mm512_loadu_ps(br + j));
                v = _mm512_add_ps(v, _mm512_loadu_ps(rr + j));
                _mm512_storeu_ps(cr + j, v);
            }
        } else if (br) {
            for (; j + 16 <= nc; j += 16) {
                _mm512_storeu_ps(cr + j, _mm512_add_ps(_mm512_loadu_ps(cr + j), _mm512_loadu_ps(br + j)));
            }
        } else if (rr) {
            for (; j + 16 <= nc; j += 16) {
                _mm512_storeu_ps(cr + j, _mm512_add_ps(_mm512_loadu_ps(cr + j), _mm512_loadu_ps(rr + j)));
            }
        }
#endif
        if (br && rr) {
            for (; j < nc; ++j) cr[j] = (cr[j] + br[j]) + rr[j];
        } else if (br) {
            for (; j < nc; ++j) cr[j] += br[j];
        } else if (rr) {
            for (; j < nc; ++j) cr[j] += rr[j];
        }
        if (act != RT_EPI_NONE) rt_gemm_epi_act_flat_f32(cr, nc, act);
    }
}

typedef struct {
    const float *A;
    const float *B;
    const float *bias;
    const float *res;
    float *C;
    int64_t M, N, K;
    bool trans_a, trans_b;
    int64_t n_unit;
    RtGemmEpiAct act;
} RtGemmEpiPoolCtx;

static void rt_gemm_epi_gemv_pool_task(void *ctx, int tid, int nthreads) {
    RtGemmEpiPoolCtx *c = (RtGemmEpiPoolCtx *)ctx;
    int64_t rng[2];
    if (!w7cf_partition_units(c->N, 16, tid, nthreads, (uint8_t *)rng, sizeof(rng))) return;
    rt_gemv_f32_nrange(c->A, c->B, c->C, c->N, c->K, c->trans_b, rng[0], rng[1]);
    rt_gemm_epi_apply_tile(c->C, c->bias, c->res, c->N, 0, 1, rng[0], rng[1], c->act);
}

static void rt_gemm_epi_run_block_tiled(const RtGemmEpiPoolCtx *c,
                                        int64_t m0, int64_t m1,
                                        int64_t n0, int64_t n1) {
    /* Keep C strip <= 512 KiB (L2-hot) in multiples of MC=64 rows while amortizing packB. */
    int64_t mb_step = w7cf_gemm_epi_mb_step(n1 - n0);
    for (int64_t mb = m0; mb < m1; mb += mb_step) {
        int64_t mb1 = mb + mb_step;
        if (mb1 > m1) mb1 = m1;
#if defined(__AVX512F__)
        if (!c->trans_a && c->trans_b && c->M >= 2 && c->M <= 8 && mb1 - mb >= 2 && mb1 - mb <= 8)
            rt_gemm_f32_transb_small_m_avx512(c->A, c->B, c->C, c->N, c->K, mb, mb1, n0, n1);
        else if (rt_gemm2_f32_covers(c->M, c->N, c->K, c->trans_a, c->trans_b))
            rt_gemm2_f32_tile(c->A, c->B, NULL, c->C, c->M, c->N, c->K,
                              c->trans_a, c->trans_b, mb, mb1, n0, n1);
        else
#endif
            rt_gemm_f32_tile(c->A, c->B, c->C, c->M, c->N, c->K,
                             c->trans_a, c->trans_b, mb, mb1, n0, n1);
        rt_gemm_epi_apply_tile(c->C, c->bias, c->res, c->N, mb, mb1, n0, n1, c->act);
    }
}

#if defined(__AVX512F__)
typedef struct {
    const RtGemmEpiPoolCtx *epi;
    RtGemm2Ctx g;
} RtGemmEpi2Ctx;

/* 2-D grid worker for GEMM_EPI on covered AVX-512 shapes: each tile runs rt_gemm2_f32_tile
 * followed immediately by its lane-wise epilogue while the tile stays cache-hot. */
static void rt_gemm_epi2_pool_task(void *ctx, int tid, int nthreads) {
    const RtGemmEpi2Ctx *ec = (const RtGemmEpi2Ctx *)ctx;
    const RtGemm2Ctx *g = &ec->g;
    int64_t per = (int64_t)g->gm * g->gn;
    for (int64_t t = tid; t < per; t += nthreads) {
        int64_t m0 = (t / g->gn) * g->rows, n0 = (t % g->gn) * g->cols;
        int64_t m1 = m0 + g->rows < g->M ? m0 + g->rows : g->M;
        int64_t n1 = n0 + g->cols < g->N ? n0 + g->cols : g->N;
        if (m0 < m1 && n0 < n1) rt_gemm_epi_run_block_tiled(ec->epi, m0, m1, n0, n1);
    }
}
#endif

static void rt_gemm_epi_pool_task(void *ctx, int tid, int nthreads) {
    RtGemmEpiPoolCtx *c = (RtGemmEpiPoolCtx *)ctx;
    int64_t b[4];
    if (!w7cf_gemm_epi_pool_bounds(c->M, c->N, c->n_unit, tid, nthreads, (uint8_t *)b, sizeof(b))) return;
    rt_gemm_epi_run_block_tiled(c, b[0], b[1], b[2], b[3]);
}

/* Epilogue operands handed to a packed product's per-column-block hook. */
typedef struct {
    const float *bias;
    const float *res;
    float *c;
    int64_t n;
    RtGemmEpiAct act;
} RtGemmEpiWpHook;

/* RtWpEpiFn for GEMM_EPI: the same lane-wise tile pass the unpacked engine runs, on rows [0, m)
 * and columns [c0, c1) just after the packed kernel stored them. */
static void rt_gemm_epi_wp_hook(const void *ctx, int64_t m, int64_t c0, int64_t c1) {
    const RtGemmEpiWpHook *h = (const RtGemmEpiWpHook *)ctx;
    rt_gemm_epi_apply_tile(h->c, h->bias, h->res, h->n, 0, m, c0, c1, h->act);
}

/* Runs GEMM_EPI on b's CPU_WPACK pack when one is registered for this [N, K] weight and the
 * product has the packed layout (A row-major, B^T): bf16 packs at every M (decode GEMV and
 * prefill), f32 packs from 2 rows up (one f32 row keeps the column-sharded GEMV, as plain GEMM
 * does in rt_wpack_gemm_try). The output then carries exactly the bits of the packed GEMM followed
 * by the unfused add / act ops. Returns false with C untouched when no pack applies. */
static bool rt_gemm_epi_wpack_try(RtState *st, const RtSlot *b, const float *ap,
                                  const float *biasp, const float *resp, float *cp,
                                  int64_t M, int64_t N, int64_t K,
                                  bool trans_a, bool trans_b, RtGemmEpiAct act) {
    if (trans_a || !trans_b || M <= 0 || N <= 0 || K <= 0) return false;
    int fmt = 0;
    const uint8_t *wp = rt_wpack_lookup(st, b, 0, N, K, NULL, &fmt);
    if (!wp) return false;
    RtGemmEpiWpHook h = { biasp, resp, cp, N, act };
    if (fmt == RT_WPACK_BF16)
        return rt_wp_bf16_gemm_epi(st, ap, wp, cp, M, N, K, rt_gemm_epi_wp_hook, &h);
#if defined(__AVX512F__)
    if (fmt == RT_WPACK_F32 && M > 1) {
        rt_wp_f32_gemm_epi(st, ap, (const float *)(const void *)wp, cp, M, N, K, rt_gemm_epi_wp_hook, &h);
        return true;
    }
#endif
    return false;
}

/* Executes f32 GEMM + fused cache-hot epilogue:
 *   act != RT_EPI_RELU_BWD: C = act(A @ B (+ bias[j]) (+ res[i,j]))
 *   act == RT_EPI_RELU_BWD: C = where(res[i,j] <= 0.0f, 0.0f, A @ B)
 * Reuses rt_gemm_f32_tile / rt_gemv_f32_nrange and matches unfused GEMM -> add -> act
 * bit-for-bit across all shapes (M, N, K) and thread counts. A B weight registered with
 * CPU_WPACK runs on its pack (rt_gemm_epi_wpack_try), matching the packed GEMM the same way. */
static bool rt_op_gemm_epi(RtState *st, const char *act_str,
                           const RtSlot *a, const RtSlot *b,
                           const RtSlot *bias, const RtSlot *res,
                           int64_t M, int64_t N, int64_t K,
                           bool trans_a, bool trans_b,
                           uint64_t *out_h, char *errcode, char *errbuf, size_t errsz) {
    bool any_cuda = (a && a->is_cuda) || (b && b->is_cuda) || (bias && bias->is_cuda) || (res && res->is_cuda);
#if defined(__AVX512F__)
    int64_t avx_fl = (1LL << 8) | (rt_gemm2_f32_covers(M, N, K, trans_a, trans_b) ? (1LL << 9) : 0);
#else
    int64_t avx_fl = 0;
#endif
    W7GemmEpiReq req = {
        (st->is_cuda ? 1LL : 0) | (any_cuda ? 2LL : 0) | (a ? 4LL : 0) | (b ? 8LL : 0) |
            (bias ? 16LL : 0) | (res ? 32LL : 0) | (trans_a ? 64LL : 0) | (trans_b ? 128LL : 0) | avx_fl,
        a ? (int64_t)a->dtype : -1, b ? (int64_t)b->dtype : -1,
        bias ? (int64_t)bias->dtype : -1, res ? (int64_t)res->dtype : -1,
        a ? a->numel : 0, b ? b->numel : 0, bias ? bias->numel : 0, res ? res->numel : 0,
        M, N, K, (int64_t)RT_GEMM_POOL_MIN_WORK, RT_GEMM_NSPLIT_MAX_M,
        RT_GEMM_NSPLIT_ASPECT, rt_gemm_n_unit(DT_F32), RT_POOL_MAX_THREADS, 0
    };
    W7GemmEpiPlan pl;
    int64_t ec = w7cf_plan_gemm_epi((const uint8_t *)(act_str ? act_str : ""),
                                    act_str ? (int64_t)strnlen(act_str, 16) : 0,
                                    (const uint8_t *)&req, sizeof(req), (uint8_t *)&pl, sizeof(pl));
    if (ec != 0) return rt_w7c_err(errcode, errbuf, errsz, ec, "GEMM_EPI");
    int slot = rt_alloc_slot_ex(st, DT_F32, pl.mn, pl.need_zero != 0, out_h, errbuf, errsz);
    if (slot < 0) return rt_op_err(errcode, NULL, 0, "ALLOC_FAIL", "");
    if (pl.mn == 0) return true;

    const float *ap = (const float *)a->host_ptr, *bp = (const float *)b->host_ptr;
    const float *biasp = bias ? (const float *)bias->host_ptr : NULL;
    const float *resp = res ? (const float *)res->host_ptr : NULL;
    float *cp = (float *)st->slots[slot].host_ptr;
    RtGemmEpiAct act = (RtGemmEpiAct)pl.act;
    /* The epilogue always runs in-tile: rt_op_ew_unary's activations are lane-wise, so a tile row
     * segment gets exactly the bits a flat pass over the unfused GEMM -> add result would. */
    if (pl.mode == 0) {
        rt_gemm_epi_apply_tile(cp, biasp, resp, N, 0, M, 0, N, act);
        return true;
    }
    if (b->numel == pl.kn && rt_gemm_epi_wpack_try(st, b, ap, biasp, resp, cp, M, N, K, trans_a, trans_b, act))
        return true;

    RtGemmEpiPoolCtx gctx = { ap, bp, biasp, resp, cp, M, N, K, trans_a, trans_b, pl.n_unit, act };
    if (pl.mode == 1) {
        int max_t = rt_f32_gemv_workers(&st->pool, N, K);
        if (max_t > 1) rt_pool_run(&st->pool, max_t, rt_gemm_epi_gemv_pool_task, &gctx);
        else {
            rt_gemv_f32_nrange(ap, bp, cp, N, K, trans_b, 0, N);
            rt_gemm_epi_apply_tile(cp, biasp, resp, N, 0, 1, 0, N, act);
        }
        return true;
    }
#if defined(__AVX512F__)
    if (pl.mode == 2) {
        int nt = rt_gemm2_threads(st);
        RtGemmEpi2Ctx e2;
        e2.epi = &gctx;
        e2.g = (RtGemm2Ctx){ ap, bp, NULL, cp, M, N, K, trans_a, trans_b, 1, 1, M, N, 1, pl.mk, pl.kn, pl.mn };
        if (nt > 1) rt_gemm2_grid(M, N, nt, &e2.g);
        int64_t tasks = (int64_t)e2.g.gm * e2.g.gn;
        if (tasks > 1) rt_pool_run(&st->pool, tasks < nt ? (int)tasks : nt, rt_gemm_epi2_pool_task, &e2);
        else rt_gemm_epi_run_block_tiled(&gctx, 0, M, 0, N);
        return true;
    }
#endif
    if (pl.mode == 3 || pl.mode == 4) {
        rt_pool_run(&st->pool, (int)pl.max_t, rt_gemm_epi_pool_task, &gctx);
        return true;
    }
    rt_gemm_epi_run_block_tiled(&gctx, 0, M, 0, N);
    return true;
}

/* -------------------------------------------------------------------------
 * Fused LayerNorm Forward & Backward (f32 fast path, centered f64 fallback)
 *
 * Rows use pairwise f32 mean and centered variance, with an f64 retry when
 * the f32 statistics are too large. Rows are independent; backward dw/db
 * uses fixed-size 64-row blocks reduced in ascending block order.
 * ------------------------------------------------------------------------- */

typedef struct {
    const float *x;
    const float *w;
    const float *b;
    float *y;
    int64_t M, D;
    float eps;
} RtLnFwdCtx;

/* f64-free iterative binary pairwise summation in f32 (O(log2(D/64)) error
 * even for D >= 1M on both AVX-512 and portable scalar builds). */
typedef struct {
    float stk[32];
    uint32_t mask;
} RtF32PairSum;

static inline void rt_f32_pair_init(RtF32PairSum *ps) {
    ps->mask = 0u;
}

static inline void rt_f32_pair_add(RtF32PairSum *ps, float v) {
    int k = 0;
    while (k < 31 && (ps->mask & (1u << k))) {
        v += ps->stk[k];
        ps->mask &= ~(1u << k);
        k++;
    }
    if (k == 31 && (ps->mask & (1u << 31))) {
        ps->stk[31] += v;
    } else {
        ps->stk[k] = v;
        ps->mask |= (1u << k);
    }
}

static inline float rt_f32_pair_finish(const RtF32PairSum *ps) {
    float sum = 0.0f;
    uint32_t m = ps->mask;
    for (int k = 0; k < 32 && m; ++k) {
        if (m & (1u << k)) {
            sum += ps->stk[k];
            m &= ~(1u << k);
        }
    }
    return sum;
}

/* Computes f64-free compensated two-pass (mu, inv_std) for one f32 row of length D.
 * Pass 1 computes an initial pairwise mean mu0; pass 2 accumulates both the
 * residual sum (x - mu0) and sum((x - mu0)^2), applying Chan's shift correction
 * mu = mu0 + delta and var = max(0, sum_sq/D - delta^2). Constant rows (including
 * non-dyadic values like 1000.1 or 0.1) yield exact mu = c and var = 0.
 * Return false when wide centering is needed, including when a sum overflowed. */
static inline bool rt_ln_row_stats(const float *xr, int64_t D, float eps,
                                   float *out_mu, float *out_inv_std) {
    const float d_f = (float)D;
    /* Guard element magnitudes in integer bits before any f32 sum or square so finite wide rows
     * (e.g. +-1e20f with zero mean) and NaN/Inf fall through to rt_ln_row_stats_wide without
     * raising FE_OVERFLOW or FE_INVALID under FP traps. */
    const uint32_t lim_bits = rt_f32_abs_bits(D <= 16384 ? 1.0e15f : 1.0e13f);
    RtF32PairSum ps_sum;
    rt_f32_pair_init(&ps_sum);
    int64_t j = 0;
#if defined(__AVX512F__)
    const __m512i vabs_mask = _mm512_set1_epi32(0x7fffffff);
    const __m512i vlim_bits = _mm512_set1_epi32((int)lim_bits);
    for (; j + 64 <= D; j += 64) {
        __m512 a0 = _mm512_loadu_ps(xr + j);
        __m512 a1 = _mm512_loadu_ps(xr + j + 16);
        __m512 a2 = _mm512_loadu_ps(xr + j + 32);
        __m512 a3 = _mm512_loadu_ps(xr + j + 48);
        __m512i m0 = _mm512_and_si512(_mm512_castps_si512(a0), vabs_mask);
        __m512i m1 = _mm512_and_si512(_mm512_castps_si512(a1), vabs_mask);
        __m512i m2 = _mm512_and_si512(_mm512_castps_si512(a2), vabs_mask);
        __m512i m3 = _mm512_and_si512(_mm512_castps_si512(a3), vabs_mask);
        __m512i mx = _mm512_max_epu32(_mm512_max_epu32(m0, m1), _mm512_max_epu32(m2, m3));
        if (__builtin_expect(_mm512_cmpgt_epu32_mask(mx, vlim_bits) != 0, 0)) return false;
        __m512 v0 = _mm512_add_ps(a0, a1);
        __m512 v1 = _mm512_add_ps(a2, a3);
        rt_f32_pair_add(&ps_sum, _mm512_reduce_add_ps(_mm512_add_ps(v0, v1)));
    }
    if (j + 16 <= D) {
        __m512 vt = _mm512_setzero_ps();
        for (; j + 16 <= D; j += 16) {
            __m512 a0 = _mm512_loadu_ps(xr + j);
            __m512i m0 = _mm512_and_si512(_mm512_castps_si512(a0), vabs_mask);
            if (__builtin_expect(_mm512_cmpgt_epu32_mask(m0, vlim_bits) != 0, 0)) return false;
            vt = _mm512_add_ps(vt, a0);
        }
        rt_f32_pair_add(&ps_sum, _mm512_reduce_add_ps(vt));
    }
#else
    for (; j + 64 <= D; j += 64) {
        for (int64_t t = 0; t < 64; ++t) {
            if (__builtin_expect(rt_f32_abs_bits(xr[j + t]) > lim_bits, 0)) return false;
        }
        float s0 = 0.0f, s1 = 0.0f, s2 = 0.0f, s3 = 0.0f;
        for (int64_t t = 0; t < 64; t += 4) {
            s0 += xr[j + t];
            s1 += xr[j + t + 1];
            s2 += xr[j + t + 2];
            s3 += xr[j + t + 3];
        }
        rt_f32_pair_add(&ps_sum, (s0 + s1) + (s2 + s3));
    }
#endif
    if (j < D) {
        float tail = 0.0f;
        for (; j < D; ++j) {
            if (__builtin_expect(rt_f32_abs_bits(xr[j]) > lim_bits, 0)) return false;
            tail += xr[j];
        }
        rt_f32_pair_add(&ps_sum, tail);
    }
    float mu0 = rt_f32_pair_finish(&ps_sum) / d_f;
    if (!isfinite(mu0) || fabsf(mu0) > 1.0e15f) return false;

    RtF32PairSum ps_corr, ps_sq;
    rt_f32_pair_init(&ps_corr);
    rt_f32_pair_init(&ps_sq);
    j = 0;
#if defined(__AVX512F__)
    __m512 vmu0 = _mm512_set1_ps(mu0);
    for (; j + 64 <= D; j += 64) {
        __m512 d0 = _mm512_sub_ps(_mm512_loadu_ps(xr + j), vmu0);
        __m512 d1 = _mm512_sub_ps(_mm512_loadu_ps(xr + j + 16), vmu0);
        __m512 d2 = _mm512_sub_ps(_mm512_loadu_ps(xr + j + 32), vmu0);
        __m512 d3 = _mm512_sub_ps(_mm512_loadu_ps(xr + j + 48), vmu0);
        __m512 c0 = _mm512_add_ps(d0, d1);
        __m512 c1 = _mm512_add_ps(d2, d3);
        rt_f32_pair_add(&ps_corr, _mm512_reduce_add_ps(_mm512_add_ps(c0, c1)));
        __m512 q0 = _mm512_add_ps(_mm512_mul_ps(d0, d0), _mm512_mul_ps(d1, d1));
        __m512 q1 = _mm512_add_ps(_mm512_mul_ps(d2, d2), _mm512_mul_ps(d3, d3));
        rt_f32_pair_add(&ps_sq, _mm512_reduce_add_ps(_mm512_add_ps(q0, q1)));
    }
    if (j + 16 <= D) {
        __m512 vc = _mm512_setzero_ps();
        __m512 vsq = _mm512_setzero_ps();
        for (; j + 16 <= D; j += 16) {
            __m512 d = _mm512_sub_ps(_mm512_loadu_ps(xr + j), vmu0);
            vc = _mm512_add_ps(vc, d);
            vsq = _mm512_add_ps(vsq, _mm512_mul_ps(d, d));
        }
        rt_f32_pair_add(&ps_corr, _mm512_reduce_add_ps(vc));
        rt_f32_pair_add(&ps_sq, _mm512_reduce_add_ps(vsq));
    }
#else
    for (; j + 64 <= D; j += 64) {
        float c0 = 0.0f, c1 = 0.0f, c2 = 0.0f, c3 = 0.0f;
        float q0 = 0.0f, q1 = 0.0f, q2 = 0.0f, q3 = 0.0f;
        for (int64_t t = 0; t < 64; t += 4) {
            float d0 = xr[j + t] - mu0;
            float d1 = xr[j + t + 1] - mu0;
            float d2 = xr[j + t + 2] - mu0;
            float d3 = xr[j + t + 3] - mu0;
            c0 += d0; c1 += d1; c2 += d2; c3 += d3;
            q0 += d0 * d0;
            q1 += d1 * d1;
            q2 += d2 * d2;
            q3 += d3 * d3;
        }
        rt_f32_pair_add(&ps_corr, (c0 + c1) + (c2 + c3));
        rt_f32_pair_add(&ps_sq, (q0 + q1) + (q2 + q3));
    }
#endif
    if (j < D) {
        float tail_c = 0.0f, tail_sq = 0.0f;
        for (; j < D; ++j) {
            float d = xr[j] - mu0;
            tail_c += d;
            tail_sq += d * d;
        }
        rt_f32_pair_add(&ps_corr, tail_c);
        rt_f32_pair_add(&ps_sq, tail_sq);
    }
    float sum_sq = rt_f32_pair_finish(&ps_sq);
    if (!(sum_sq <= 1.0e30f)) return false;
    float delta = rt_f32_pair_finish(&ps_corr) / d_f;
    float mu = mu0 + delta;
    float var = sum_sq / d_f - delta * delta;
    if (var < 0.0f) var = 0.0f;
    float std = sqrtf(var + eps);
    if (!(std > 1.0e-18f)) return false;
    /* A rounded f32 mean can lose meaningful low bits when the row is nearly
     * constant relative to its offset. Recenter in f64 in that case. */
    if (fabsf(mu0) > 4096.0f * std) return false;
    *out_mu = mu;
    *out_inv_std = 1.0f / std;
    return true;
}

typedef struct {
    double mean, inv_std;
} RtLnWideStats;

/* Retry with centered f64 statistics: even differences of opposite FLT_MAX
 * values and their squares fit, and centering does not round the mean to f32. */
static RtLnWideStats rt_ln_row_stats_wide(const float *xr, int64_t D, float eps) {
    double origin = xr[0], sum = 0.0, sum_sq = 0.0;
    /* Sum deviations from the first value so even very wide constant rows are exact. */
    for (int64_t j = 0; j < D; ++j) sum += (double)xr[j] - origin;
    double mean = origin + sum / (double)D;
    for (int64_t j = 0; j < D; ++j) {
        double d = (double)xr[j] - mean;
        sum_sq += d * d;
    }
    return (RtLnWideStats){mean, 1.0 / sqrt(sum_sq / (double)D + (double)eps)};
}

static void rt_ln_fwd_rows(const RtLnFwdCtx *c, int64_t r0, int64_t r1) {
    const int64_t D = c->D;
    const float *w = c->w;
    const float *b = c->b;
    const float eps = c->eps;
    bool wide_affine = false;
    for (int64_t j = 0; j < D; ++j) {
        if (!(fabsf(w[j]) <= 1.0e30f) || (b && !(fabsf(b[j]) <= 1.0e30f))) { wide_affine = true; break; }
    }
    for (int64_t r = r0; r < r1; ++r) {
        const float *xr = c->x + r * D;
        float *yr = c->y + r * D;
        float mu, inv_std;
        if (wide_affine || !rt_ln_row_stats(xr, D, eps, &mu, &inv_std)) {
            RtLnWideStats s = rt_ln_row_stats_wide(xr, D, eps);
            for (int64_t j = 0; j < D; ++j) {
                double y = ((double)xr[j] - s.mean) * s.inv_std * w[j];
                yr[j] = (float)(b ? y + b[j] : y);
            }
            continue;
        }

        int64_t j = 0;
#if defined(__AVX512F__)
        __m512 vmu = _mm512_set1_ps(mu);
        __m512 vinv = _mm512_set1_ps(inv_std);
        if (b) {
            for (; j + 16 <= D; j += 16) {
                __m512 xh = _mm512_mul_ps(_mm512_sub_ps(_mm512_loadu_ps(xr + j), vmu), vinv);
                __m512 out = _mm512_add_ps(_mm512_mul_ps(xh, _mm512_loadu_ps(w + j)), _mm512_loadu_ps(b + j));
                _mm512_storeu_ps(yr + j, out);
            }
        } else {
            for (; j + 16 <= D; j += 16) {
                __m512 xh = _mm512_mul_ps(_mm512_sub_ps(_mm512_loadu_ps(xr + j), vmu), vinv);
                _mm512_storeu_ps(yr + j, _mm512_mul_ps(xh, _mm512_loadu_ps(w + j)));
            }
        }
#endif
        if (b) {
            for (; j < D; ++j) yr[j] = ((xr[j] - mu) * inv_std) * w[j] + b[j];
        } else {
            for (; j < D; ++j) yr[j] = ((xr[j] - mu) * inv_std) * w[j];
        }
    }
}

static void rt_ln_fwd_pool_task(void *ctx, int tid, int nthreads) {
    RtLnFwdCtx *c = (RtLnFwdCtx *)ctx;
    int64_t rng[2];
    if (w7cf_partition_units(c->M, 1, tid, nthreads, (uint8_t *)rng, sizeof(rng)))
        rt_ln_fwd_rows(c, rng[0], rng[1]);
}

static bool rt_op_layernorm_fwd(RtState *st, const RtSlot *x, const RtSlot *w,
                                const RtSlot *b, int64_t M, int64_t D, float eps,
                                uint64_t *out_h, char *errcode, char *errbuf, size_t errsz) {
    int64_t flags = ((st->is_cuda || (x && x->is_cuda) || (w && w->is_cuda) || (b && b->is_cuda)) ? 1LL : 0) |
                    (x ? 2LL : 0) | (w ? 4LL : 0) | (b ? 8LL : 0);
    W7LnFwdPlan pl;
    int64_t ec = w7cf_plan_ln_fwd(flags, x ? (int64_t)x->dtype : -1, w ? (int64_t)w->dtype : -1,
                                  b ? (int64_t)b->dtype : -1, x ? x->numel : 0, w ? w->numel : 0,
                                  b ? b->numel : 0, M, D, (int64_t)rt_f32_bits(eps), RT_POOL_MAX_THREADS,
                                  (uint8_t *)&pl, sizeof(pl));
    if (ec != 0) return rt_w7c_err(errcode, errbuf, errsz, ec, "LAYERNORM_FWD");
    int slot = rt_alloc_slot_ex(st, DT_F32, pl.md, false, out_h, errbuf, errsz);
    if (slot < 0) return rt_op_err(errcode, NULL, 0, "ALLOC_FAIL", "");
    if (pl.md == 0) return true;
    RtLnFwdCtx ctx = {
        (const float *)x->host_ptr, (const float *)w->host_ptr,
        b ? (const float *)b->host_ptr : NULL, (float *)st->slots[slot].host_ptr, M, D, eps
    };
    if (pl.max_t > 1) rt_pool_run(&st->pool, (int)pl.max_t, rt_ln_fwd_pool_task, &ctx);
    else rt_ln_fwd_rows(&ctx, 0, M);
    return true;
}

/* Fused LayerNorm backward: computes dx [M, D], dw [D], and optional db [D] in one
 * packed f32 buffer [M*D + D (+ D)]. Uses fixed 64-row blocks for dw/db partial sums
 * reduced in ascending block order so results are bit-identical for any thread count. */
#define RT_LN_BWD_BLK_ROWS 64
_Static_assert(RT_LN_BWD_BLK_ROWS == 64, "RT_LN_BWD_BLK_ROWS leaf cap");

typedef struct {
    const float *dy;
    const float *x;
    const float *w;
    float *dx;
    float *blk_dw; /* [n_blks * D] */
    float *blk_db; /* [n_blks * D] or NULL */
    int64_t M, D, n_blks;
    float eps;
    bool has_bias;
} RtLnBwdCtx;

/* Keep the wide row's normalized values and gradient reductions in f64 (optionally f64 dw/db). */
static void rt_ln_bwd_row_wide(const float *x, const float *dy, const float *w, float *dx,
                               float *dw, float *db, double *dw64, double *db64, int64_t D, float eps) {
    RtLnWideStats s = rt_ln_row_stats_wide(x, D, eps);
    double g_sum = 0.0, gx_sum = 0.0;
    for (int64_t j = 0; j < D; ++j) {
        double xh = ((double)x[j] - s.mean) * s.inv_std, g = (double)dy[j] * w[j];
        g_sum += g; gx_sum += g * xh;
        if (dw64) { dw64[j] += (double)dy[j] * xh; if (db64) db64[j] += (double)dy[j]; }
        else { dw[j] += (float)((double)dy[j] * xh); if (db) db[j] += dy[j]; }
    }
    double c1 = g_sum / (double)D, c2 = gx_sum / (double)D;
    for (int64_t j = 0; j < D; ++j) {
        double xh = ((double)x[j] - s.mean) * s.inv_std, g = (double)dy[j] * w[j];
        dx[j] = (float)(s.inv_std * ((g - c1) - xh * c2));
    }
}

static void rt_ln_bwd_block(const RtLnBwdCtx *c, int64_t blk) {
    const int64_t D = c->D;
    const float d_f = (float)D;
    const float *w = c->w;
    const float eps = c->eps;
    int64_t r0 = blk * RT_LN_BWD_BLK_ROWS;
    int64_t r1 = r0 + RT_LN_BWD_BLK_ROWS;
    if (r1 > c->M) r1 = c->M;
    float *dw_acc = c->blk_dw + blk * D;
    float *db_acc = c->has_bias ? (c->blk_db + blk * D) : NULL;
    memset(dw_acc, 0, (size_t)D * sizeof(float));
    if (db_acc) memset(db_acc, 0, (size_t)D * sizeof(float));

    for (int64_t r = r0; r < r1; ++r) {
        const float *xr = c->x + r * D;
        const float *dyr = c->dy + r * D;
        float *dxr = c->dx + r * D;

        float mu, inv_std;
        if (!rt_ln_row_stats(xr, D, eps, &mu, &inv_std) || inv_std > 1.0e8f) {
            rt_ln_bwd_row_wide(xr, dyr, w, dxr, dw_acc, db_acc, NULL, NULL, D, eps);
            continue;
        }

        RtF32PairSum ps_s1, ps_s2;
        rt_f32_pair_init(&ps_s1);
        rt_f32_pair_init(&ps_s2);
        int64_t j = 0;
#if defined(__AVX512F__)
        __m512 vmu = _mm512_set1_ps(mu);
        __m512 vinv = _mm512_set1_ps(inv_std);
        for (; j + 64 <= D; j += 64) {
            __m512 vs1 = _mm512_setzero_ps();
            __m512 vs2 = _mm512_setzero_ps();
            for (int64_t t = 0; t < 64; t += 16) {
                int64_t idx = j + t;
                __m512 vdy = _mm512_loadu_ps(dyr + idx);
                __m512 vw = _mm512_loadu_ps(w + idx);
                __m512 vxh = _mm512_mul_ps(_mm512_sub_ps(_mm512_loadu_ps(xr + idx), vmu), vinv);
                __m512 vg = _mm512_mul_ps(vdy, vw);
                vs1 = _mm512_add_ps(vs1, vg);
                vs2 = _mm512_add_ps(vs2, _mm512_mul_ps(vg, vxh));
                _mm512_storeu_ps(dw_acc + idx, _mm512_add_ps(_mm512_loadu_ps(dw_acc + idx), _mm512_mul_ps(vdy, vxh)));
                if (db_acc) {
                    _mm512_storeu_ps(db_acc + idx, _mm512_add_ps(_mm512_loadu_ps(db_acc + idx), vdy));
                }
            }
            rt_f32_pair_add(&ps_s1, _mm512_reduce_add_ps(vs1));
            rt_f32_pair_add(&ps_s2, _mm512_reduce_add_ps(vs2));
        }
        if (j + 16 <= D) {
            __m512 vs1 = _mm512_setzero_ps();
            __m512 vs2 = _mm512_setzero_ps();
            for (; j + 16 <= D; j += 16) {
                __m512 vdy = _mm512_loadu_ps(dyr + j);
                __m512 vw = _mm512_loadu_ps(w + j);
                __m512 vxh = _mm512_mul_ps(_mm512_sub_ps(_mm512_loadu_ps(xr + j), vmu), vinv);
                __m512 vg = _mm512_mul_ps(vdy, vw);
                vs1 = _mm512_add_ps(vs1, vg);
                vs2 = _mm512_add_ps(vs2, _mm512_mul_ps(vg, vxh));
                _mm512_storeu_ps(dw_acc + j, _mm512_add_ps(_mm512_loadu_ps(dw_acc + j), _mm512_mul_ps(vdy, vxh)));
                if (db_acc) {
                    _mm512_storeu_ps(db_acc + j, _mm512_add_ps(_mm512_loadu_ps(db_acc + j), vdy));
                }
            }
            rt_f32_pair_add(&ps_s1, _mm512_reduce_add_ps(vs1));
            rt_f32_pair_add(&ps_s2, _mm512_reduce_add_ps(vs2));
        }
#else
        for (; j + 64 <= D; j += 64) {
            float a0 = 0.0f, a1 = 0.0f, b0 = 0.0f, b1 = 0.0f;
            for (int64_t t = 0; t < 64; t += 2) {
                int64_t i0 = j + t, i1 = j + t + 1;
                float xh0 = (xr[i0] - mu) * inv_std;
                float xh1 = (xr[i1] - mu) * inv_std;
                float g0 = dyr[i0] * w[i0];
                float g1 = dyr[i1] * w[i1];
                a0 += g0; a1 += g1;
                b0 += g0 * xh0; b1 += g1 * xh1;
                dw_acc[i0] += dyr[i0] * xh0;
                dw_acc[i1] += dyr[i1] * xh1;
                if (db_acc) {
                    db_acc[i0] += dyr[i0];
                    db_acc[i1] += dyr[i1];
                }
            }
            rt_f32_pair_add(&ps_s1, a0 + a1);
            rt_f32_pair_add(&ps_s2, b0 + b1);
        }
#endif
        if (j < D) {
            float ts1 = 0.0f, ts2 = 0.0f;
            for (; j < D; ++j) {
                float xh = (xr[j] - mu) * inv_std;
                float g = dyr[j] * w[j];
                ts1 += g;
                ts2 += g * xh;
                dw_acc[j] += dyr[j] * xh;
                if (db_acc) db_acc[j] += dyr[j];
            }
            rt_f32_pair_add(&ps_s1, ts1);
            rt_f32_pair_add(&ps_s2, ts2);
        }

        float c1 = rt_f32_pair_finish(&ps_s1) / d_f;
        float c2 = rt_f32_pair_finish(&ps_s2) / d_f;
        j = 0;
#if defined(__AVX512F__)
        __m512 vc1 = _mm512_set1_ps(c1);
        __m512 vc2 = _mm512_set1_ps(c2);
        for (; j + 16 <= D; j += 16) {
            __m512 vdy = _mm512_loadu_ps(dyr + j);
            __m512 vw = _mm512_loadu_ps(w + j);
            __m512 vxh = _mm512_mul_ps(_mm512_sub_ps(_mm512_loadu_ps(xr + j), vmu), vinv);
            __m512 vg = _mm512_mul_ps(vdy, vw);
            __m512 vdx = _mm512_mul_ps(vinv, _mm512_sub_ps(_mm512_sub_ps(vg, vc1), _mm512_mul_ps(vxh, vc2)));
            _mm512_storeu_ps(dxr + j, vdx);
        }
#endif
        for (; j < D; ++j) {
            float xh = (xr[j] - mu) * inv_std;
            float g = dyr[j] * w[j];
            dxr[j] = inv_std * ((g - c1) - xh * c2);
        }
    }
}

static void rt_ln_bwd_pool_task(void *ctx, int tid, int nthreads) {
    RtLnBwdCtx *c = (RtLnBwdCtx *)ctx;
    int64_t rng[2];
    if (!w7cf_partition_units(c->n_blks, 1, tid, nthreads, (uint8_t *)rng, sizeof(rng))) return;
    for (int64_t blk = rng[0]; blk < rng[1]; ++blk) rt_ln_bwd_block(c, blk);
}

static bool rt_op_layernorm_bwd(RtState *st, const RtSlot *dy, const RtSlot *x,
                                const RtSlot *w, int64_t M, int64_t D, float eps,
                                bool has_bias, uint64_t *out_h,
                                char *errcode, char *errbuf, size_t errsz) {
    int64_t flags = ((st->is_cuda || (dy && dy->is_cuda) || (x && x->is_cuda) || (w && w->is_cuda)) ? 1LL : 0) |
                    (dy ? 2LL : 0) | (x ? 4LL : 0) | (w ? 8LL : 0) | (has_bias ? 16LL : 0);
    W7LnBwdPlan pl;
    int64_t ec = w7cf_plan_ln_bwd(flags, dy ? (int64_t)dy->dtype : -1, x ? (int64_t)x->dtype : -1,
                                  w ? (int64_t)w->dtype : -1, dy ? dy->numel : 0, x ? x->numel : 0,
                                  w ? w->numel : 0, M, D, (int64_t)rt_f32_bits(eps), RT_POOL_MAX_THREADS,
                                  (uint8_t *)&pl, sizeof(pl));
    if (ec != 0) return rt_w7c_err(errcode, errbuf, errsz, ec, "LAYERNORM_BWD");

    int slot = rt_alloc_slot_ex(st, DT_F32, pl.total, false, out_h, errbuf, errsz);
    if (slot < 0) return rt_op_err(errcode, NULL, 0, "ALLOC_FAIL", "");
    float *outp = (float *)st->slots[slot].host_ptr;
    float *dxp = outp, *dwp = outp + pl.md, *dbp = has_bias ? (outp + pl.md + D) : NULL;
    if (M == 0) {
        memset(dwp, 0, (size_t)D * sizeof(float));
        if (dbp) memset(dbp, 0, (size_t)D * sizeof(float));
        return true;
    }

    const float *dyp = (const float *)dy->host_ptr, *xp = (const float *)x->host_ptr, *wp = (const float *)w->host_ptr;
    bool wide_all = pl.wide_dims != 0;
    for (int64_t j = 0; !wide_all && j < D; ++j) if (!(fabsf(wp[j]) <= 1.0e8f)) wide_all = true;
    for (int64_t i = 0; !wide_all && i < pl.md; ++i) if (!(fabsf(dyp[i]) <= 1.0e8f)) wide_all = true;
    if (wide_all) {
        double *dw64 = (double *)calloc((size_t)D, sizeof(double));
        double *db64 = has_bias ? (double *)calloc((size_t)D, sizeof(double)) : NULL;
        if (!dw64 || (has_bias && !db64)) {
            free(dw64); free(db64); rt_free_slot_idx(st, slot); *out_h = 0;
            return rt_op_err(errcode, errbuf, errsz, "ERR_OOM", "LAYERNORM_BWD wide workspace OOM");
        }
        for (int64_t r = 0; r < M; ++r)
            rt_ln_bwd_row_wide(xp + r * D, dyp + r * D, wp, dxp + r * D, NULL, NULL, dw64, db64, D, eps);
        for (int64_t j = 0; j < D; ++j) { dwp[j] = (float)dw64[j]; if (dbp) dbp[j] = (float)db64[j]; }
        free(dw64); free(db64);
        return true;
    }

    if (pl.n_blks == 1) {
        RtLnBwdCtx ctx = { dyp, xp, wp, dxp, dwp, dbp, M, D, 1, eps, has_bias };
        rt_ln_bwd_block(&ctx, 0);
        return true;
    }
    if (pl.blk_bytes < 0) {
        rt_free_slot_idx(st, slot); *out_h = 0;
        return rt_op_err(errcode, errbuf, errsz, "ERR_OOM", "LAYERNORM_BWD workspace overflow");
    }
    float *blk_dw = (float *)malloc((size_t)pl.blk_bytes);
    float *blk_db = has_bias ? (float *)malloc((size_t)pl.blk_bytes) : NULL;
    if (!blk_dw || (has_bias && !blk_db)) {
        free(blk_dw); free(blk_db);
        rt_free_slot_idx(st, slot); *out_h = 0;
        return rt_op_err(errcode, errbuf, errsz, "ERR_OOM", "LAYERNORM_BWD workspace OOM");
    }

    RtLnBwdCtx ctx = { dyp, xp, wp, dxp, blk_dw, blk_db, M, D, pl.n_blks, eps, has_bias };
    if (pl.max_t > 1) rt_pool_run(&st->pool, (int)pl.max_t, rt_ln_bwd_pool_task, &ctx);
    else for (int64_t blk = 0; blk < pl.n_blks; ++blk) rt_ln_bwd_block(&ctx, blk);

    /* Deterministic ascending-block reduction into final dw / db. */
    memcpy(dwp, blk_dw, (size_t)D * sizeof(float));
    if (dbp) memcpy(dbp, blk_db, (size_t)D * sizeof(float));
    for (int64_t blk = 1; blk < pl.n_blks; ++blk) {
        const float *sdw = blk_dw + blk * D;
        const float *sdb = has_bias ? (blk_db + blk * D) : NULL;
        int64_t j = 0;
#if defined(__AVX512F__)
        for (; j + 16 <= D; j += 16) {
            _mm512_storeu_ps(dwp + j, _mm512_add_ps(_mm512_loadu_ps(dwp + j), _mm512_loadu_ps(sdw + j)));
            if (dbp) _mm512_storeu_ps(dbp + j, _mm512_add_ps(_mm512_loadu_ps(dbp + j), _mm512_loadu_ps(sdb + j)));
        }
#endif
        for (; j < D; ++j) {
            dwp[j] += sdw[j];
            if (dbp) dbp[j] += sdb[j];
        }
    }
    free(blk_dw);
    free(blk_db);
    return true;
}

/* -------------------------------------------------------------------------
 * Fused Elementwise Chain (EW_CHAIN): single-pass L1-blocked f32 pipeline
 *
 * Each step is either a unary op (neg, abs, exp, log, sqrt, rsqrt, tanh,
 * sigmoid, relu, silu, gelu, sin, cos) or binary-with-scalar op
 * (adds, subs, rsubs, muls, divs, rdivs, maxs, mins, pows).
 * Processes 256-element L1-hot chunks through the same lane-wise unary kernels
 * and exact elementwise binary ops as unfused rt_op_ew_unary and rt_op_ew_binary,
 * matching them bit-for-bit.
 * ------------------------------------------------------------------------- */

#define RT_EW_CHAIN_MAX_STEPS 16

typedef enum {
    EWC_NEG = 1,
    EWC_ABS,
    EWC_EXP,
    EWC_LOG,
    EWC_SQRT,
    EWC_RSQRT,
    EWC_TANH,
    EWC_SIGMOID,
    EWC_RELU,
    EWC_SILU,
    EWC_GELU,
    EWC_SIN,
    EWC_COS,
    EWC_ADDS,
    EWC_SUBS,
    EWC_RSUBS,
    EWC_MULS,
    EWC_DIVS,
    EWC_RDIVS,
    EWC_MAXS,
    EWC_MINS,
    EWC_POWS
} RtEwChainOpKind;

typedef struct {
    RtEwChainOpKind kind;
    float scalar;
} RtEwChainStep;

typedef struct {
    int n_steps;
    RtEwChainStep steps[RT_EW_CHAIN_MAX_STEPS];
} RtEwChainSpec;

_Static_assert(EWC_NEG == 1 && EWC_ABS == 2 && EWC_EXP == 3 && EWC_LOG == 4 &&
               EWC_SQRT == 5 && EWC_RSQRT == 6 && EWC_TANH == 7 && EWC_SIGMOID == 8 &&
               EWC_RELU == 9 && EWC_SILU == 10 && EWC_GELU == 11 && EWC_SIN == 12 &&
               EWC_COS == 13 && EWC_ADDS == 14 && EWC_SUBS == 15 && EWC_RSUBS == 16 &&
               EWC_MULS == 17 && EWC_DIVS == 18 && EWC_RDIVS == 19 && EWC_MAXS == 20 &&
               EWC_MINS == 21 && EWC_POWS == 22 && RT_EW_CHAIN_MAX_STEPS == 16,
               "RtEwChainOpKind enums");

static bool rt_ew_chain_parse_step(const char *tok, RtEwChainStep *out) {
    if (!tok || !tok[0] || !out) return false;
    memset(out, 0, sizeof(*out));
    int64_t res[2];
    if (!w7cf_ew_chain_parse_step((const uint8_t *)tok, (int64_t)strnlen(tok, 8), (uint8_t *)res, sizeof(res)))
        return false;
    if (res[1] > 0) {
        AlienArg a;
        if (!rt_parse_scalar_val(DT_F32, tok + res[1] + 1, &a)) return false;
        out->scalar = a.val.f32;
    }
    out->kind = (RtEwChainOpKind)res[0];
    return true;
}

static void rt_ew_chain_apply_step_f32(float * __restrict__ buf, int64_t len, const RtEwChainStep *s) {
    int64_t i = 0;
    float c = s->scalar;
    switch (s->kind) {
        case EWC_NEG: {
#if defined(__AVX512F__)
            __m512i vsign = _mm512_set1_epi32((int)0x80000000u);
            for (; i + 16 <= len; i += 16)
                _mm512_storeu_si512((void *)(buf + i), _mm512_xor_si512(_mm512_loadu_si512((const void *)(buf + i)), vsign));
#endif
            for (; i < len; ++i) buf[i] = -buf[i];
            return;
        }
        case EWC_ABS: {
#if defined(__AVX512F__)
            __m512i vmask = _mm512_set1_epi32(0x7fffffff);
            for (; i + 16 <= len; i += 16)
                _mm512_storeu_si512((void *)(buf + i), _mm512_and_si512(_mm512_loadu_si512((const void *)(buf + i)), vmask));
#endif
            for (; i < len; ++i) buf[i] = fabsf(buf[i]);
            return;
        }
        case EWC_SQRT: {
#if defined(__AVX512F__)
            for (; i + 16 <= len; i += 16)
                _mm512_storeu_ps(buf + i, _mm512_sqrt_ps(_mm512_loadu_ps(buf + i)));
#endif
            for (; i < len; ++i) buf[i] = sqrtf(buf[i]);
            return;
        }
        case EWC_RSQRT: {
#if defined(__AVX512F__)
            __m512 vone = _mm512_set1_ps(1.0f);
            for (; i + 16 <= len; i += 16)
                _mm512_storeu_ps(buf + i, _mm512_div_ps(vone, _mm512_sqrt_ps(_mm512_loadu_ps(buf + i))));
#endif
            for (; i < len; ++i) buf[i] = 1.0f / sqrtf(buf[i]);
            return;
        }
        case EWC_EXP:
#if defined(__AVX512F__)
            rt_avx512_map_ps(buf, buf, len, rt_avx512_exp_full_ps);
#else
            for (; i < len; ++i) buf[i] = rt_exp_f32(buf[i]);
#endif
            return;
        case EWC_LOG:
            for (i = 0; i < len; ++i) buf[i] = logf(buf[i]);
            return;
        case EWC_TANH:
#if defined(__AVX512F__)
            rt_avx512_map_ps(buf, buf, len, rt_avx512_tanh_ps);
#else
            for (; i < len; ++i) buf[i] = rt_tanh_f32(buf[i]);
#endif
            return;
        case EWC_SIGMOID: rt_gemm_epi_act_flat_f32(buf, len, RT_EPI_SIGMOID); return;
        case EWC_RELU:    rt_gemm_epi_act_flat_f32(buf, len, RT_EPI_RELU);    return;
        case EWC_SILU:    rt_gemm_epi_act_flat_f32(buf, len, RT_EPI_SILU);    return;
        case EWC_GELU:    rt_gemm_epi_act_flat_f32(buf, len, RT_EPI_GELU_ERF); return;
        case EWC_SIN:
            for (i = 0; i < len; ++i) buf[i] = sinf(buf[i]);
            return;
        case EWC_COS:
            for (i = 0; i < len; ++i) buf[i] = cosf(buf[i]);
            return;
        case EWC_ADDS: {
#if defined(__AVX512F__)
            __m512 vc = _mm512_set1_ps(c);
            for (; i + 16 <= len; i += 16) _mm512_storeu_ps(buf + i, _mm512_add_ps(_mm512_loadu_ps(buf + i), vc));
#endif
            for (; i < len; ++i) buf[i] += c;
            return;
        }
        case EWC_SUBS: {
#if defined(__AVX512F__)
            __m512 vc = _mm512_set1_ps(c);
            for (; i + 16 <= len; i += 16) _mm512_storeu_ps(buf + i, _mm512_sub_ps(_mm512_loadu_ps(buf + i), vc));
#endif
            for (; i < len; ++i) buf[i] -= c;
            return;
        }
        case EWC_RSUBS: {
#if defined(__AVX512F__)
            __m512 vc = _mm512_set1_ps(c);
            for (; i + 16 <= len; i += 16) _mm512_storeu_ps(buf + i, _mm512_sub_ps(vc, _mm512_loadu_ps(buf + i)));
#endif
            for (; i < len; ++i) buf[i] = c - buf[i];
            return;
        }
        case EWC_MULS: {
#if defined(__AVX512F__)
            __m512 vc = _mm512_set1_ps(c);
            for (; i + 16 <= len; i += 16) _mm512_storeu_ps(buf + i, _mm512_mul_ps(_mm512_loadu_ps(buf + i), vc));
#endif
            for (; i < len; ++i) buf[i] *= c;
            return;
        }
        case EWC_DIVS: {
#if defined(__AVX512F__)
            __m512 vc = _mm512_set1_ps(c);
            for (; i + 16 <= len; i += 16) _mm512_storeu_ps(buf + i, _mm512_div_ps(_mm512_loadu_ps(buf + i), vc));
#endif
            for (; i < len; ++i) buf[i] /= c;
            return;
        }
        case EWC_RDIVS: {
#if defined(__AVX512F__)
            __m512 vc = _mm512_set1_ps(c);
            for (; i + 16 <= len; i += 16) _mm512_storeu_ps(buf + i, _mm512_div_ps(vc, _mm512_loadu_ps(buf + i)));
#endif
            for (; i < len; ++i) buf[i] = c / buf[i];
            return;
        }
        case EWC_MAXS: {
            if (isnan(c)) {
                for (i = 0; i < len; ++i) buf[i] = (float)NAN;
                return;
            }
#if defined(__AVX512F__)
            __m512 vc = _mm512_set1_ps(c), vnan = _mm512_set1_ps((float)NAN);
            bool neg_zero = rt_f32_bits(c) == 0x80000000u;
            for (; i + 16 <= len; i += 16) {
                __m512 vx = _mm512_loadu_ps(buf + i);
                __mmask16 nm = _mm512_cmp_ps_mask(vx, vx, _CMP_UNORD_Q);
                __m512 vs = _mm512_mask_mov_ps(vx, nm, vc);
                __m512 vr = neg_zero ? _mm512_max_ps(vc, vs) : _mm512_max_ps(vs, vc);
                _mm512_storeu_ps(buf + i, _mm512_mask_mov_ps(vr, nm, vnan));
            }
#endif
            for (; i < len; ++i) buf[i] = rt_max_f32(buf[i], c);
            return;
        }
        case EWC_MINS: {
            if (isnan(c)) {
                for (i = 0; i < len; ++i) buf[i] = (float)NAN;
                return;
            }
#if defined(__AVX512F__)
            __m512 vc = _mm512_set1_ps(c), vnan = _mm512_set1_ps((float)NAN);
            bool pos_zero = rt_f32_bits(c) == 0u;
            for (; i + 16 <= len; i += 16) {
                __m512 vx = _mm512_loadu_ps(buf + i);
                __mmask16 nm = _mm512_cmp_ps_mask(vx, vx, _CMP_UNORD_Q);
                __m512 vs = _mm512_mask_mov_ps(vx, nm, vc);
                __m512 vr = pos_zero ? _mm512_min_ps(vc, vs) : _mm512_min_ps(vs, vc);
                _mm512_storeu_ps(buf + i, _mm512_mask_mov_ps(vr, nm, vnan));
            }
#endif
            for (; i < len; ++i) buf[i] = rt_min_f32(buf[i], c);
            return;
        }
        case EWC_POWS:
            for (i = 0; i < len; ++i) buf[i] = powf(buf[i], c);
            return;
    }
}

typedef struct {
    const float *in;
    float *out;
    int64_t n;
    const RtEwChainSpec *spec;
} RtEwChainCtx;

static void rt_ew_chain_range(const RtEwChainCtx *c, int64_t i0, int64_t i1) {
    /* 256-element blocks (1 KiB) fit in L1d and align to 16-lane AVX-512 boundaries. */
    enum { BLK = 256 };
    for (int64_t pos = i0; pos < i1; pos += BLK) {
        int64_t len = i1 - pos;
        if (len > BLK) len = BLK;
        float *dst = c->out + pos;
        memcpy(dst, c->in + pos, (size_t)len * sizeof(float));
        for (int s = 0; s < c->spec->n_steps; ++s) {
            rt_ew_chain_apply_step_f32(dst, len, &c->spec->steps[s]);
        }
    }
}

static void rt_ew_chain_pool_task(void *ctx, int tid, int nthreads) {
    RtEwChainCtx *c = (RtEwChainCtx *)ctx;
    int64_t rng[2];
    if (w7cf_partition_units(c->n, 256, tid, nthreads, (uint8_t *)rng, sizeof(rng)))
        rt_ew_chain_range(c, rng[0], rng[1]);
}

static bool rt_op_ew_chain(RtState *st, const RtSlot *in, const RtEwChainSpec *spec,
                           uint64_t *out_h, char *errcode, char *errbuf, size_t errsz) {
    int64_t flags = ((st->is_cuda || (in && in->is_cuda)) ? 1LL : 0) | (in ? 2LL : 0) | (spec ? 4LL : 0);
    int64_t mt = w7cf_plan_ew_chain(flags, in ? (int64_t)in->dtype : -1, in ? in->numel : 0,
                                    spec ? (int64_t)spec->n_steps : 0, RT_POOL_MAX_THREADS);
    if (mt < 0) return rt_w7c_err(errcode, errbuf, errsz, -mt, "EW_CHAIN");
    int slot = rt_alloc_slot_ex(st, DT_F32, in->numel, false, out_h, errbuf, errsz);
    if (slot < 0) return rt_op_err(errcode, NULL, 0, "ALLOC_FAIL", "");
    if (mt == 0) return true;
    RtEwChainCtx ctx = { (const float *)in->host_ptr, (float *)st->slots[slot].host_ptr, in->numel, spec };
    if (mt > 1) rt_pool_run(&st->pool, (int)mt, rt_ew_chain_pool_task, &ctx);
    else rt_ew_chain_range(&ctx, 0, in->numel);
    return true;
}


/* -------------------------------------------------------------------------
 * Packed multi-row AVX-512 VNNI QGEMM over CPU_WPACK q8_vnni / q4_g32 weights.
 *
 * Both packs put 16 output columns in the 16 dword lanes of one zmm so a broadcast 4-byte
 * activation group feeds vpdpbusd directly: no horizontal reductions, and each weight vector
 * is loaded once for an 8-row (q8) or 4-row (q4) strip of A.
 *
 * q8_vnni (exact): layout [ceil(N/16)][ceil(K/4)][16][4] bytes of w ^ 0x80 (unsigned w + 128,
 *   zero K padding). Activations quantize per row exactly like rt_op_qgemm's q8_vnni path
 *   (rt_quant_compute_scale_f32 + rt_quant_round16_avx512), every dot is an exact int32 sum
 *   (K <= 65536), and the epilogue is the same ((double)(dot - 128 * asum) * as) * sw rounded
 *   once, so outputs are bit-identical to the unpacked kernel for every M and thread count.
 *   K is blocked in 2048-byte chunks for M > 8 so the A block and the 48-column weight panel
 *   stay in L2; the int32 partial dots live in the output buffer between chunks.
 * q4_g32 (prefill): layout [ceil(N/16)][K/8][16][4] bytes where byte b of lane j holds the
 *   unsigned codes (q + 8) of k = 8s + b (low nibble) and k = 8s + 4 + b (high nibble), then
 *   [ceil(N/16)][K/32][16] f32 group scales. vpandd / vpsrlw expand 64 nibbles per load and
 *   vpdpbusd multiplies them by int8 activations quantized per row (as q8_vnni); each group's
 *   exact int dot minus 8 * sum_group(a) is scaled by its f32 group scale in an fp32 lane
 *   accumulator and the row scale is applied once. This trades the f32-activation canonical
 *   q4 reduction (kept for M < RT_WPACK_Q4_MIN_M, i.e. decode) for int8 activation rounding,
 *   the standard Q4 x Q8 prefill contract.
 * ------------------------------------------------------------------------- */

#define RT_WPACK_Q4_MIN_M 4
#define RT_WPACK_Q8_MIN_M 2
#define RT_WPACK_Q8_VNNI_MIN_M 1
#define RT_WPACK_Q8_KC 2048
_Static_assert(RT_WPACK_Q4_MIN_M == 4 && RT_WPACK_Q8_MIN_M == 2 && RT_WPACK_Q8_VNNI_MIN_M == 1,
               "RT_WPACK_*_MIN_M leaf caps");

typedef struct {
    const uint8_t *qw;
    const float *sc;
    uint8_t *dst;
    int64_t n, k;
    bool q4;
} RtWpqPackJob;

/* Repacks column groups [g0, g1) of a q8 or q4 weight via freestanding Alien-S. */
static void rt_wpq_pack_task(void *ctx, int tid, int nt) {
    const RtWpqPackJob *j = (const RtWpqPackJob *)ctx;
    int64_t rng[2];
    if (!w7cf_wpq_panel_range(rt_wp_ceil(j->n, 16), tid, nt, (uint8_t *)rng, sizeof(rng))) return;
    if (!j->q4) {
        int64_t dlen = w7cf_wpack_q8_bytes(j->n, j->k);
        (void)w7cf_wpq_pack_q8_range(j->qw, j->n * j->k, j->dst, dlen, j->n, j->k, rng[0], rng[1]);
        return;
    }
    int64_t dlen = w7cf_wpack_q4_bytes(j->n, j->k);
    (void)w7cf_wpq_pack_q4_range(j->qw, j->n * (j->k / 2), (const uint8_t *)j->sc,
                                 j->n * (j->k / 32) * 4, j->dst, dlen, j->n, j->k, rng[0], rng[1]);
}

/* True when this build and CPU run the packed VNNI kernels. */
static bool rt_wpack_vnni_supported(void) {
#if defined(__AVX512VNNI__) && defined(__AVX512BW__) && defined(__AVX512F__) && (defined(__GNUC__) || defined(__clang__))
    static int cached = -1;
    int v = __atomic_load_n(&cached, __ATOMIC_RELAXED);
    if (v < 0) {
        __builtin_cpu_init();
        v = __builtin_cpu_supports("avx512vnni") && __builtin_cpu_supports("avx512bw") ? 1 : 0;
        __atomic_store_n(&cached, v, __ATOMIC_RELAXED);
    }
    return v == 1;
#else
    return false;
#endif
}

/* Builds a q8_vnni (q4 = false) or q4_g32 pack; false without VNNI. */
static bool rt_wpack_build_q(RtState *st, const uint8_t *qw, const float *sc, uint8_t *dst,
                             int64_t n, int64_t k, bool q4) {
    if (!rt_wpack_vnni_supported()) return false;
    RtWpqPackJob j = { qw, sc, dst, n, k, q4 };
    rt_pool_init(&st->pool);
    int nt = st->pool.nthreads > 1 ? st->pool.nthreads : 1;
    if (nt > 1) rt_pool_run(&st->pool, nt, rt_wpq_pack_task, &j);
    else rt_wpq_pack_task(&j, 0, 1);
    return true;
}

#if defined(__AVX512VNNI__) && defined(__AVX512BW__) && defined(__AVX512F__)
typedef struct {
    const float *a;
    int8_t *as8;      /* m x k quantized rows (row stride ka) */
    int32_t *gsum;    /* q4: m x k/32 group sums */
    float *ascale;
    int64_t *asum;
    uint8_t *azero;
    const uint8_t *wp;
    const float *sw;  /* q8: per-column scales */
    float *c;
    int64_t m, n, k, ka;
    bool q4;
    bool bad;         /* set by any worker that meets a nonfinite activation */
    _Atomic int64_t next;
    int64_t chunk;
} RtWpqGemm;

/* Quantizes rows [r0, r1) exactly like rt_op_qgemm's q8_vnni activation path. */
static void rt_wpq_quant_rows(RtWpqGemm *g, int64_t r0, int64_t r1) {
    const __m512 vmin = _mm512_set1_ps(-127.0f), vmax = _mm512_set1_ps(127.0f);
    for (int64_t r = r0; r < r1; ++r) {
        const float *arow = g->a + r * g->k;
        int8_t *q = g->as8 + r * g->ka;
        float asc = 1.0f;
        bool all_zero = false;
        if (!rt_quant_compute_scale_f32(arow, g->k, 127.0f, &asc, &all_zero)) {
            __atomic_store_n(&g->bad, true, __ATOMIC_RELAXED);
            all_zero = true;
        }
        g->azero[r] = all_zero ? 1 : 0;
        g->ascale[r] = all_zero ? 0.0f : asc;
        int64_t rsum = 0;
        if (all_zero) {
            memset(q, 0, (size_t)g->ka);
        } else {
            const __m512 vasc = _mm512_set1_ps(asc);
            for (int64_t k0 = 0; k0 < g->k; k0 += 16384) {
                int64_t k1 = g->k - k0 < 16384 ? g->k : k0 + 16384, j = k0;
                __m512i vsum = _mm512_setzero_si512();
                for (; j + 16 <= k1; j += 16) {
                    __m512i qi = rt_quant_round16_avx512(_mm512_loadu_ps(arow + j), vasc, vmin, vmax);
                    vsum = _mm512_add_epi32(vsum, qi);
                    _mm_storeu_si128((__m128i *)(void *)(q + j), _mm512_cvtsepi32_epi8(qi));
                }
                if (j < k1) {
                    int64_t rem = k1 - j;
                    __mmask16 mk = (__mmask16)((1u << (unsigned)rem) - 1u);
                    __m512i qi = rt_quant_round16_mask_avx512(mk, _mm512_maskz_loadu_ps(mk, arow + j), vasc, vmin, vmax);
                    vsum = _mm512_add_epi32(vsum, qi);
                    int8_t tmp[16]; _mm_storeu_si128((__m128i *)(void *)tmp, _mm512_cvtsepi32_epi8(qi));
                    memcpy(q + j, tmp, (size_t)rem);
                }
                rsum += (int64_t)rt_avx512_hsum_epi32(vsum);
            }
            for (int64_t j = g->k; j < g->ka; ++j) q[j] = 0;
        }
        g->asum[r] = rsum;
        if (g->q4) {
            int64_t ngrp = g->k / 32;
            for (int64_t gi = 0; gi < ngrp; ++gi) {
                int32_t s = 0;
                for (int64_t j = 0; j < 32; ++j) s += q[gi * 32 + j];
                g->gsum[r * ngrp + gi] = 8 * s;
            }
        }
    }
}

static void rt_wpq_quant_task(void *ctx, int tid, int nt) {
    RtWpqGemm *g = (RtWpqGemm *)ctx;
    rt_wpq_quant_rows(g, g->m * tid / nt, g->m * (tid + 1) / nt);
}

#define RT_WPQ8_UKR(MR, NV) \
    static void rt_wpq8_ukr_##MR##_##NV(const int8_t *a, int64_t lda, const uint8_t *w, int64_t wstride, \
                                        int32_t *c, int64_t ldc, int64_t kq, bool first) { \
        __m512i acc[MR][NV]; \
        _Pragma("GCC unroll 8") for (int r = 0; r < MR; ++r) \
            _Pragma("GCC unroll 3") for (int v = 0; v < NV; ++v) \
                acc[r][v] = first ? _mm512_setzero_si512() : _mm512_loadu_si512((const void *)(c + r * ldc + 16 * v)); \
        for (int64_t s = 0; s < kq; ++s) { \
            __m512i wv[NV]; \
            _Pragma("GCC unroll 3") for (int v = 0; v < NV; ++v) wv[v] = _mm512_loadu_si512((const void *)(w + v * wstride + s * 64)); \
            _Pragma("GCC unroll 8") for (int r = 0; r < MR; ++r) { \
                int32_t pr; memcpy(&pr, a + r * lda + 4 * s, sizeof(pr)); \
                __m512i av = _mm512_set1_epi32(pr); \
                _Pragma("GCC unroll 3") for (int v = 0; v < NV; ++v) acc[r][v] = _mm512_dpbusd_epi32(acc[r][v], wv[v], av); \
            } \
        } \
        _Pragma("GCC unroll 8") for (int r = 0; r < MR; ++r) \
            _Pragma("GCC unroll 3") for (int v = 0; v < NV; ++v) _mm512_storeu_si512((void *)(c + r * ldc + 16 * v), acc[r][v]); \
    }
#define RT_WPQ8_UKR_ROWS(NV) RT_WPQ8_UKR(1, NV) RT_WPQ8_UKR(2, NV) RT_WPQ8_UKR(3, NV) RT_WPQ8_UKR(4, NV) \
    RT_WPQ8_UKR(5, NV) RT_WPQ8_UKR(6, NV) RT_WPQ8_UKR(7, NV) RT_WPQ8_UKR(8, NV)
RT_WPQ8_UKR_ROWS(1) RT_WPQ8_UKR_ROWS(2) RT_WPQ8_UKR_ROWS(3)
#undef RT_WPQ8_UKR_ROWS
#undef RT_WPQ8_UKR
typedef void (*RtWpq8Ukr)(const int8_t *, int64_t, const uint8_t *, int64_t, int32_t *, int64_t, int64_t, bool);
static const RtWpq8Ukr rt_wpq8_ukrs[9][4] = {
    { NULL, NULL, NULL, NULL },
    { NULL, rt_wpq8_ukr_1_1, rt_wpq8_ukr_1_2, rt_wpq8_ukr_1_3 }, { NULL, rt_wpq8_ukr_2_1, rt_wpq8_ukr_2_2, rt_wpq8_ukr_2_3 },
    { NULL, rt_wpq8_ukr_3_1, rt_wpq8_ukr_3_2, rt_wpq8_ukr_3_3 }, { NULL, rt_wpq8_ukr_4_1, rt_wpq8_ukr_4_2, rt_wpq8_ukr_4_3 },
    { NULL, rt_wpq8_ukr_5_1, rt_wpq8_ukr_5_2, rt_wpq8_ukr_5_3 }, { NULL, rt_wpq8_ukr_6_1, rt_wpq8_ukr_6_2, rt_wpq8_ukr_6_3 },
    { NULL, rt_wpq8_ukr_7_1, rt_wpq8_ukr_7_2, rt_wpq8_ukr_7_3 }, { NULL, rt_wpq8_ukr_8_1, rt_wpq8_ukr_8_2, rt_wpq8_ukr_8_3 },
};

static inline void rt_wpq8_store16_f64(__m512i vdot, int64_t b128, __m512d vas,
                                       const float *sw, float *dst, int64_t nc) {
    if (nc <= 0) return;
    if (__builtin_expect(nc >= 16, 1)) {
        __m512i vd = _mm512_sub_epi32(vdot, _mm512_set1_epi32((int32_t)b128));
        __m512d d0 = _mm512_cvtepi32_pd(_mm512_castsi512_si256(vd));
        __m512d d1 = _mm512_cvtepi32_pd(_mm512_extracti64x4_epi64(vd, 1));
        __m512d p0 = _mm512_mul_pd(_mm512_mul_pd(d0, vas), _mm512_cvtps_pd(_mm256_loadu_ps(sw)));
        __m512d p1 = _mm512_mul_pd(_mm512_mul_pd(d1, vas), _mm512_cvtps_pd(_mm256_loadu_ps(sw + 8)));
        _mm256_storeu_ps(dst, _mm512_cvtpd_ps(p0));
        _mm256_storeu_ps(dst + 8, _mm512_cvtpd_ps(p1));
        return;
    }
    int32_t tmp[16];
    _mm512_storeu_si512((void *)tmp, vdot);
    double as = _mm_cvtsd_f64(_mm512_castpd512_pd128(vas));
    for (int64_t j = 0; j < nc; ++j) dst[j] = (float)((double)((int64_t)tmp[j] - b128) * as * (double)sw[j]);
}

static void rt_wpq8_epilogue(const RtWpqGemm *g, int64_t c0, int64_t nc) {
    for (int64_t r = 0; r < g->m; ++r) {
        float *crow = g->c + r * g->n + c0;
        if (g->azero[r]) { memset(crow, 0, (size_t)nc * 4u); continue; }
        double as = (double)g->ascale[r];
        int64_t b128 = 128LL * g->asum[r];
        __m512d vas = _mm512_set1_pd(as);
        int64_t j = 0;
        for (; j + 16 <= nc; j += 16)
            rt_wpq8_store16_f64(_mm512_loadu_si512((const void *)(crow + j)), b128, vas, g->sw + c0 + j, crow + j, 16);
        for (; j < nc; ++j) {
            int32_t dot; memcpy(&dot, crow + j, sizeof(dot));
            crow[j] = (float)((double)((int64_t)dot - b128) * as * (double)g->sw[c0 + j]);
        }
    }
}

static void rt_wpq8_m1_groups(const RtWpqGemm *g, int64_t g0, int64_t g1) {
    if (g->azero[0]) {
        int64_t c0 = g0 * 16, c1 = g1 * 16;
        if (c1 > g->n) c1 = g->n;
        if (c0 < c1) memset(g->c + c0, 0, (size_t)(c1 - c0) * 4u);
        return;
    }
    const int64_t kq = g->ka / 4, ws = kq * 64, b128 = 128LL * g->asum[0];
    const __m512d vas = _mm512_set1_pd((double)g->ascale[0]);
    int64_t cg = g0;
    for (; cg + 4 <= g1; cg += 4) {
        const uint8_t *w0 = g->wp + (size_t)cg * (size_t)ws, *w1 = w0 + ws, *w2 = w1 + ws, *w3 = w2 + ws;
        __m512i c0 = _mm512_setzero_si512(), c1 = c0, c2 = c0, c3 = c0;
        int64_t s = 0;
        for (; s + 4 <= kq; s += 4) {
            if (s + 8 < kq) {
                int64_t pf = (s + 8) * 64;
                _mm_prefetch((const char *)(w0 + pf), _MM_HINT_T0); _mm_prefetch((const char *)(w1 + pf), _MM_HINT_T0);
                _mm_prefetch((const char *)(w2 + pf), _MM_HINT_T0); _mm_prefetch((const char *)(w3 + pf), _MM_HINT_T0);
            }
            _Pragma("GCC unroll 4") for (int u = 0; u < 4; ++u) {
                int32_t pr; memcpy(&pr, g->as8 + 4 * (s + u), sizeof(pr));
                __m512i av = _mm512_set1_epi32(pr);
                int64_t off = (s + u) * 64;
                c0 = _mm512_dpbusd_epi32(c0, _mm512_loadu_si512((const void *)(w0 + off)), av);
                c1 = _mm512_dpbusd_epi32(c1, _mm512_loadu_si512((const void *)(w1 + off)), av);
                c2 = _mm512_dpbusd_epi32(c2, _mm512_loadu_si512((const void *)(w2 + off)), av);
                c3 = _mm512_dpbusd_epi32(c3, _mm512_loadu_si512((const void *)(w3 + off)), av);
            }
        }
        for (; s < kq; ++s) {
            int32_t pr; memcpy(&pr, g->as8 + 4 * s, sizeof(pr));
            __m512i av = _mm512_set1_epi32(pr);
            c0 = _mm512_dpbusd_epi32(c0, _mm512_loadu_si512((const void *)(w0 + s * 64)), av);
            c1 = _mm512_dpbusd_epi32(c1, _mm512_loadu_si512((const void *)(w1 + s * 64)), av);
            c2 = _mm512_dpbusd_epi32(c2, _mm512_loadu_si512((const void *)(w2 + s * 64)), av);
            c3 = _mm512_dpbusd_epi32(c3, _mm512_loadu_si512((const void *)(w3 + s * 64)), av);
        }
        int64_t c = cg * 16;
        rt_wpq8_store16_f64(c0, b128, vas, g->sw + c,      g->c + c,      g->n - c);
        rt_wpq8_store16_f64(c1, b128, vas, g->sw + c + 16, g->c + c + 16, g->n - (c + 16));
        rt_wpq8_store16_f64(c2, b128, vas, g->sw + c + 32, g->c + c + 32, g->n - (c + 32));
        rt_wpq8_store16_f64(c3, b128, vas, g->sw + c + 48, g->c + c + 48, g->n - (c + 48));
    }
    for (; cg < g1; ++cg) {
        const uint8_t *w0 = g->wp + (size_t)cg * (size_t)ws;
        __m512i acc = _mm512_setzero_si512();
        for (int64_t s = 0; s < kq; ++s) { int32_t pr; memcpy(&pr, g->as8 + 4 * s, 4); acc = _mm512_dpbusd_epi32(acc, _mm512_loadu_si512((const void *)(w0 + s * 64)), _mm512_set1_epi32(pr)); }
        rt_wpq8_store16_f64(acc, b128, vas, g->sw + cg * 16, g->c + cg * 16, g->n - cg * 16);
    }
}

static void rt_wpq8_panel(const RtWpqGemm *g, int64_t cg, int64_t nv, int64_t k0, int64_t kq,
                          int32_t *tile, int64_t ldt) {
    int64_t strips = (g->m + 7) / 8;
    const uint8_t *w = g->wp + (size_t)cg * (size_t)(g->ka / 4) * 64u + (size_t)(k0 / 4) * 64u;
    int64_t wstride = (g->ka / 4) * 64;
    for (int64_t s = 0; s < strips; ++s) {
        int64_t r0 = g->m * s / strips, r1 = g->m * (s + 1) / strips;
        rt_wpq8_ukrs[r1 - r0][nv](g->as8 + r0 * g->ka + k0, g->ka, w, wstride, tile + r0 * ldt, ldt, kq, k0 == 0);
    }
}

static void rt_wpq8_task(void *ctx, int tid, int nt) {
    RtWpqGemm *g = (RtWpqGemm *)ctx;
    int64_t ng16 = rt_wp_ceil(g->n, 16);
    if (g->m == 1) {
        if (nt > 1 && g->chunk > 0) {
            for (;;) {
                int64_t g0 = atomic_fetch_add_explicit(&g->next, g->chunk, memory_order_relaxed);
                if (g0 >= ng16) return;
                int64_t g1 = g0 + g->chunk < ng16 ? g0 + g->chunk : ng16;
                rt_wpq8_m1_groups(g, g0, g1);
            }
        }
        rt_wpq8_m1_groups(g, ng16 * tid / nt, ng16 * (tid + 1) / nt);
        return;
    }
    int64_t kcb = g->m <= 8 ? g->ka : RT_WPACK_Q8_KC;
    bool direct = (g->n % 16) == 0;
    int32_t *tile = NULL;
    if (!direct) {
        tile = (int32_t *)malloc((size_t)g->m * 48u * sizeof(int32_t));
        if (!tile) { __atomic_store_n(&g->bad, true, __ATOMIC_RELAXED); return; }
    }
    for (int iter = 0;; ++iter) {
        int64_t g0, g1;
        if (nt > 1 && g->chunk > 0) {
            g0 = atomic_fetch_add_explicit(&g->next, g->chunk, memory_order_relaxed);
            if (g0 >= ng16) break;
            g1 = g0 + g->chunk < ng16 ? g0 + g->chunk : ng16;
        } else {
            if (iter > 0) break;
            g0 = ng16 * tid / nt; g1 = ng16 * (tid + 1) / nt;
        }
        for (int64_t cg = g0; cg < g1; cg += 3) {
            int64_t nv = g1 - cg < 3 ? g1 - cg : 3, c0 = cg * 16;
            int64_t nc = g->n - c0 < nv * 16 ? g->n - c0 : nv * 16;
            for (int64_t k0 = 0; k0 < g->ka; k0 += kcb) {
                int64_t kc = g->ka - k0 < kcb ? g->ka - k0 : kcb;
                if (direct) rt_wpq8_panel(g, cg, nv, k0, kc / 4, (int32_t *)(void *)(g->c + c0), g->n);
                else rt_wpq8_panel(g, cg, nv, k0, kc / 4, tile, 48);
            }
            if (!direct)
                for (int64_t r = 0; r < g->m; ++r) memcpy(g->c + r * g->n + c0, tile + r * 48, (size_t)nc * 4u);
            rt_wpq8_epilogue(g, c0, nc);
        }
    }
    free(tile);
}

/* q4 MR x 32 block over all K/32 groups of one 32-column panel (two 16-column groups). */
#define RT_WPQ4_UKR(MR)                                                                          \
    static void rt_wpq4_ukr_##MR(const RtWpqGemm *g, int64_t r0, int64_t cg, int nv) {         \
        const int64_t k8 = g->k / 8, ngrp = g->k / 32;                                         \
        const int64_t ng16 = rt_wp_ceil(g->n, 16);                                                 \
        const uint8_t *w0 = g->wp + (size_t)cg * (size_t)k8 * 64u;                             \
        const uint8_t *w1 = nv > 1 ? w0 + (size_t)k8 * 64u : w0;                               \
        const float *s0 = (const float *)(const void *)(g->wp + (size_t)ng16 * (size_t)k8 * 64u) + \
                          (size_t)cg * (size_t)ngrp * 16u;                                     \
        const float *s1 = nv > 1 ? s0 + ngrp * 16 : s0;                                        \
        const __m512i m4 = _mm512_set1_epi8(0x0F);                                             \
        __m512 f0[MR], f1[MR];                                                                 \
        _Pragma("GCC unroll 8") for (int r = 0; r < MR; ++r) {                                 \
            f0[r] = _mm512_setzero_ps();                                                       \
            f1[r] = _mm512_setzero_ps();                                                       \
        }                                                                                      \
        for (int64_t gi = 0; gi < ngrp; ++gi) {                                                \
            __m512i i0[MR], i1[MR];                                                            \
            _Pragma("GCC unroll 8") for (int r = 0; r < MR; ++r) {                             \
                i0[r] = _mm512_set1_epi32(-g->gsum[(r0 + r) * ngrp + gi]);                     \
                i1[r] = i0[r];                                                                 \
            }                                                                                  \
            _Pragma("GCC unroll 4") for (int st = 0; st < 4; ++st) {                           \
                int64_t s = gi * 4 + st;                                                       \
                __m512i v0 = _mm512_loadu_si512((const void *)(w0 + s * 64));                  \
                __m512i v1 = _mm512_loadu_si512((const void *)(w1 + s * 64));                  \
                __m512i l0 = _mm512_and_si512(v0, m4);                                         \
                __m512i h0 = _mm512_and_si512(_mm512_srli_epi16(v0, 4), m4);                   \
                __m512i l1 = _mm512_and_si512(v1, m4);                                         \
                __m512i h1 = _mm512_and_si512(_mm512_srli_epi16(v1, 4), m4);                   \
                _Pragma("GCC unroll 8") for (int r = 0; r < MR; ++r) {                         \
                    const int8_t *ar = g->as8 + (r0 + r) * g->ka + 8 * s;                      \
                    int32_t plo, phi;                                                          \
                    memcpy(&plo, ar, 4);                                                       \
                    memcpy(&phi, ar + 4, 4);                                                   \
                    __m512i alo = _mm512_set1_epi32(plo), ahi = _mm512_set1_epi32(phi);        \
                    i0[r] = _mm512_dpbusd_epi32(_mm512_dpbusd_epi32(i0[r], l0, alo), h0, ahi); \
                    i1[r] = _mm512_dpbusd_epi32(_mm512_dpbusd_epi32(i1[r], l1, alo), h1, ahi); \
                }                                                                              \
            }                                                                                  \
            __m512 sc0 = _mm512_loadu_ps(s0 + gi * 16), sc1 = _mm512_loadu_ps(s1 + gi * 16);   \
            _Pragma("GCC unroll 8") for (int r = 0; r < MR; ++r) {                             \
                f0[r] = _mm512_fmadd_ps(_mm512_cvtepi32_ps(i0[r]), sc0, f0[r]);                \
                f1[r] = _mm512_fmadd_ps(_mm512_cvtepi32_ps(i1[r]), sc1, f1[r]);                \
            }                                                                                  \
        }                                                                                      \
        int64_t c0 = cg * 16;                                                                  \
        int64_t nc = g->n - c0 < 16 * nv ? g->n - c0 : 16 * nv;                                \
        __mmask16 mk0 = nc >= 16 ? (__mmask16)0xFFFF : (__mmask16)((1u << nc) - 1u);           \
        __mmask16 mk1 = nc >= 32 ? (__mmask16)0xFFFF : nc <= 16 ? (__mmask16)0                 \
                                                     : (__mmask16)((1u << (nc - 16)) - 1u);    \
        _Pragma("GCC unroll 8") for (int r = 0; r < MR; ++r) {                                 \
            float *crow = g->c + (r0 + r) * g->n + c0;                                         \
            __m512 as = _mm512_set1_ps(g->azero[r0 + r] ? 0.0f : g->ascale[r0 + r]);           \
            _mm512_mask_storeu_ps(crow, mk0, _mm512_mul_ps(f0[r], as));                        \
            if (mk1) _mm512_mask_storeu_ps(crow + 16, mk1, _mm512_mul_ps(f1[r], as));          \
        }                                                                                      \
    }
RT_WPQ4_UKR(1)
RT_WPQ4_UKR(2)
RT_WPQ4_UKR(3)
RT_WPQ4_UKR(4)
#undef RT_WPQ4_UKR

typedef void (*RtWpq4Ukr)(const RtWpqGemm *, int64_t, int64_t, int);
static const RtWpq4Ukr rt_wpq4_ukrs[5] = { NULL, rt_wpq4_ukr_1, rt_wpq4_ukr_2, rt_wpq4_ukr_3, rt_wpq4_ukr_4 };

static void rt_wpq4_task(void *ctx, int tid, int nt) {
    const RtWpqGemm *g = (const RtWpqGemm *)ctx;
    int64_t ng16 = rt_wp_ceil(g->n, 16), np = (ng16 + 1) / 2, strips = (g->m + 3) / 4;
    int64_t p0 = np * tid / nt, p1 = np * (tid + 1) / nt;
    for (int64_t p = p0; p < p1; ++p) {
        int64_t cg = 2 * p;
        int nv = cg + 1 < ng16 ? 2 : 1;
        for (int64_t s = 0; s < strips; ++s) {
            int64_t r0 = g->m * s / strips, r1 = g->m * (s + 1) / strips;
            rt_wpq4_ukrs[r1 - r0](g, r0, cg, nv);
        }
    }
}
#endif

static bool rt_wpq_gemm(RtState *st, const float *a, const uint8_t *wp, const float *sw, float *c,
                        int64_t m, int64_t n, int64_t k, bool q4) {
#if defined(__AVX512VNNI__) && defined(__AVX512BW__) && defined(__AVX512F__)
    rt_pool_init(&st->pool);
    W7WpqGemmPlan pl;
    if (!w7cf_plan_wpq_gemm(m, n, k, q4 ? 1 : 0, st->pool.nthreads, (uint8_t *)&pl, sizeof(pl)))
        return false;
    uint8_t *buf = (uint8_t *)rt_wp_scratch((size_t)pl.bytes);
    if (!buf) return false;
    RtWpqGemm g;
    memset(&g, 0, sizeof(g));
    g.ascale = (float *)(void *)buf;
    g.asum = (int64_t *)(void *)(buf + (size_t)pl.off_asum);
    g.gsum = (int32_t *)(void *)(buf + (size_t)pl.off_gsum);
    g.azero = buf + (size_t)pl.off_azero;
    g.as8 = (int8_t *)(buf + (size_t)pl.off_as8);
    g.a = a;
    g.wp = wp;
    g.sw = sw;
    g.c = c;
    g.m = m;
    g.n = n;
    g.k = k;
    g.ka = pl.ka;
    g.q4 = q4;
    g.chunk = pl.chunk;
    if (pl.qt > 1) rt_pool_run(&st->pool, (int)pl.qt, rt_wpq_quant_task, &g);
    else rt_wpq_quant_rows(&g, 0, m);
    if (!g.bad) {
        if (pl.chunk > 0) atomic_init(&g.next, 0);
        RtPoolTaskFn fn = q4 ? rt_wpq4_task : rt_wpq8_task;
        if (pl.gt > 1) rt_pool_run(&st->pool, (int)pl.gt, fn, &g);
        else fn(&g, 0, 1);
    }
    return !g.bad;
#else
    (void)st; (void)a; (void)wp; (void)sw; (void)c; (void)m; (void)n; (void)k; (void)q4;
    return false;
#endif
}

#if defined(__AVX512F__)
typedef struct { const int8_t *qw; int8_t *dst; int64_t n, k; } RtWpq0PackJob;

static void rt_wpq0_pack_task(void *ctx, int tid, int nt) {
    const RtWpq0PackJob *j = (const RtWpq0PackJob *)ctx;
    int64_t rng[2];
    if (!w7cf_wpq_panel_range(rt_wp_ceil(j->n, 32), tid, nt, (uint8_t *)rng, sizeof(rng))) return;
    int64_t dlen = w7cf_wpack_q80_bytes(j->n, j->k);
    (void)w7cf_wpq0_pack_range((const uint8_t *)j->qw, j->n * j->k, (uint8_t *)j->dst, dlen,
                               j->n, j->k, rng[0], rng[1]);
}
#endif

static bool rt_wpack_build_q80(RtState *st, const uint8_t *qw, uint8_t *dst, int64_t n, int64_t k) {
#if defined(__AVX512F__)
    RtWpq0PackJob j = { (const int8_t *)qw, (int8_t *)dst, n, k };
    rt_pool_init(&st->pool);
    int nt = st->pool.nthreads > 1 ? st->pool.nthreads : 1;
    if (nt > 1) rt_pool_run(&st->pool, nt, rt_wpq0_pack_task, &j);
    else rt_wpq0_pack_task(&j, 0, 1);
    return true;
#else
    (void)st; (void)qw; (void)dst; (void)n; (void)k;
    return false;
#endif
}

#if defined(__AVX512F__)
#define RT_WPQ0_PFD 1024u
#define RT_WPQ0_UKR(MR)                                                                          \
    static bool rt_wpq0_ukr_##MR(const float * __restrict__ a, int64_t lda,                      \
                                 const int8_t * __restrict__ w, const float * __restrict__ sw,   \
                                 float * __restrict__ c, int64_t ldc, int64_t kc,                \
                                 bool first, bool scale_out) {                                   \
        __m512 acc0[MR], acc1[MR];                                                               \
        _Pragma("GCC unroll 8") for (int r = 0; r < MR; ++r) {                                   \
            acc0[r] = first ? _mm512_setzero_ps() : _mm512_loadu_ps(c + r * ldc);                \
            acc1[r] = first ? _mm512_setzero_ps() : _mm512_loadu_ps(c + r * ldc + 16);           \
        }                                                                                        \
        const float *a0 = a, *a4 = (MR > 4) ? (a + 4 * lda) : a;                                 \
        int64_t s1 = lda, s2 = 2 * lda, s3 = 3 * lda, kk = 0;                                    \
        for (; kk + 2 <= kc; kk += 2) {                                                          \
            const int8_t *wu0 = w + kk * 32, *wu1 = wu0 + 32;                                    \
            if (kk + 32 < kc) _mm_prefetch((const char *)(wu0 + RT_WPQ0_PFD), _MM_HINT_T0);       \
            __m512 w0a = _mm512_cvtepi32_ps(_mm512_cvtepi8_epi32(_mm_loadu_si128((const __m128i *)(const void *)wu0))); \
            __m512 w1a = _mm512_cvtepi32_ps(_mm512_cvtepi8_epi32(_mm_loadu_si128((const __m128i *)(const void *)(wu0 + 16)))); \
            __m512 w0b = _mm512_cvtepi32_ps(_mm512_cvtepi8_epi32(_mm_loadu_si128((const __m128i *)(const void *)wu1))); \
            __m512 w1b = _mm512_cvtepi32_ps(_mm512_cvtepi8_epi32(_mm_loadu_si128((const __m128i *)(const void *)(wu1 + 16)))); \
            _Pragma("GCC unroll 8") for (int r = 0; r < MR; ++r) {                               \
                const float *ar = (r < 4 ? a0 : a4) + ((r & 3) == 0 ? 0 : (r & 3) == 1 ? s1 : (r & 3) == 2 ? s2 : s3); \
                __m512 av = _mm512_set1_ps(ar[kk]);                                              \
                acc0[r] = _mm512_fmadd_ps(av, w0a, acc0[r]); acc1[r] = _mm512_fmadd_ps(av, w1a, acc1[r]); \
            }                                                                                    \
            _Pragma("GCC unroll 8") for (int r = 0; r < MR; ++r) {                               \
                const float *ar = (r < 4 ? a0 : a4) + ((r & 3) == 0 ? 0 : (r & 3) == 1 ? s1 : (r & 3) == 2 ? s2 : s3); \
                __m512 av = _mm512_set1_ps(ar[kk + 1]);                                          \
                acc0[r] = _mm512_fmadd_ps(av, w0b, acc0[r]); acc1[r] = _mm512_fmadd_ps(av, w1b, acc1[r]); \
            }                                                                                    \
        }                                                                                        \
        if (kk < kc) {                                                                           \
            const int8_t *wu = w + kk * 32;                                                      \
            __m512 w0 = _mm512_cvtepi32_ps(_mm512_cvtepi8_epi32(_mm_loadu_si128((const __m128i *)(const void *)wu))); \
            __m512 w1 = _mm512_cvtepi32_ps(_mm512_cvtepi8_epi32(_mm_loadu_si128((const __m128i *)(const void *)(wu + 16)))); \
            _Pragma("GCC unroll 8") for (int r = 0; r < MR; ++r) {                               \
                const float *ar = (r < 4 ? a0 : a4) + ((r & 3) == 0 ? 0 : (r & 3) == 1 ? s1 : (r & 3) == 2 ? s2 : s3); \
                __m512 av = _mm512_set1_ps(ar[kk]);                                              \
                acc0[r] = _mm512_fmadd_ps(av, w0, acc0[r]); acc1[r] = _mm512_fmadd_ps(av, w1, acc1[r]); \
            }                                                                                    \
        }                                                                                        \
        if (scale_out) {                                                                         \
            __m512 s0 = _mm512_loadu_ps(sw), s1v = _mm512_loadu_ps(sw + 16);                     \
            const __m512i am = _mm512_set1_epi32(0x7FFFFFFF), ib = _mm512_set1_epi32(0x7F800000); \
            __mmask16 bad_m = 0;                                                                 \
            _Pragma("GCC unroll 8") for (int r = 0; r < MR; ++r) {                               \
                __m512 y0 = _mm512_mul_ps(acc0[r], s0), y1 = _mm512_mul_ps(acc1[r], s1v);        \
                _mm512_storeu_ps(c + r * ldc, y0); _mm512_storeu_ps(c + r * ldc + 16, y1);       \
                bad_m |= _mm512_cmpge_epi32_mask(_mm512_and_si512(_mm512_castps_si512(y0), am), ib); \
                bad_m |= _mm512_cmpge_epi32_mask(_mm512_and_si512(_mm512_castps_si512(y1), am), ib); \
            }                                                                                    \
            return bad_m != 0;                                                                   \
        }                                                                                        \
        _Pragma("GCC unroll 8") for (int r = 0; r < MR; ++r) {                                   \
            _mm512_storeu_ps(c + r * ldc, acc0[r]); _mm512_storeu_ps(c + r * ldc + 16, acc1[r]); \
        }                                                                                        \
        return false;                                                                            \
    }
RT_WPQ0_UKR(1) RT_WPQ0_UKR(2) RT_WPQ0_UKR(3) RT_WPQ0_UKR(4)
RT_WPQ0_UKR(5) RT_WPQ0_UKR(6) RT_WPQ0_UKR(7) RT_WPQ0_UKR(8)
#undef RT_WPQ0_UKR

typedef bool (*RtWpq0Ukr)(const float *, int64_t, const int8_t *, const float *, float *, int64_t, int64_t, bool, bool);
static const RtWpq0Ukr rt_wpq0_ukrs[9] = {
    NULL, rt_wpq0_ukr_1, rt_wpq0_ukr_2, rt_wpq0_ukr_3, rt_wpq0_ukr_4, rt_wpq0_ukr_5, rt_wpq0_ukr_6, rt_wpq0_ukr_7, rt_wpq0_ukr_8
};

typedef struct {
    const float *a; const int8_t *wp, *qw; const float *sw; float *c;
    int64_t m, n, k, chunk; bool bad; _Atomic int64_t next;
} RtWpq0Gemm;

static void rt_wpq0_task(void *ctx, int tid, int nt) {
    RtWpq0Gemm *g = (RtWpq0Gemm *)ctx;
    int64_t np = rt_wp_ceil(g->n, 32), strips = (g->m + 7) / 8;
    enum { KC = 1024 };
    float *tile = NULL;
    for (int iter = 0;; ++iter) {
        int64_t p0, p1;
        if (nt > 1 && g->chunk > 0) {
            p0 = atomic_fetch_add_explicit(&g->next, g->chunk, memory_order_relaxed);
            if (p0 >= np) break;
            p1 = p0 + g->chunk < np ? p0 + g->chunk : np;
        } else {
            if (iter > 0) break;
            p0 = np * tid / nt; p1 = np * (tid + 1) / nt;
        }
        for (int64_t p = p0; p < p1; ++p) {
            int64_t c0 = p * 32, nc = g->n - c0 < 32 ? g->n - c0 : 32;
            if (nc == 32) {
                for (int64_t k0 = 0; k0 < g->k; k0 += KC) {
                    int64_t kc = g->k - k0 < KC ? g->k - k0 : KC;
                    bool last = (k0 + kc >= g->k);
                    const int8_t *wp = g->wp + ((size_t)p * (size_t)g->k + (size_t)k0) * 32u;
                    for (int64_t s = 0; s < strips; ++s) {
                        int64_t r0 = g->m * s / strips, r1 = g->m * (s + 1) / strips;
                        bool nf = rt_wpq0_ukrs[r1 - r0](g->a + r0 * g->k + k0, g->k, wp, g->sw + c0,
                                                        g->c + r0 * g->n + c0, g->n, kc, k0 == 0, last);
                        if (__builtin_expect(nf, 0)) {
                            for (int64_t r = r0; r < r1; ++r) {
                                float *cr = g->c + r * g->n + c0;
                                for (int64_t j = 0; j < 32; ++j)
                                    if (!isfinite(cr[j]))
                                        cr[j] = rt_scale_q8_dot((float)NAN, g->sw[c0 + j], g->a + r * g->k,
                                                                g->qw + (c0 + j) * g->k, g->k);
                            }
                        }
                    }
                }
                continue;
            }
            if (!tile) {
                tile = (float *)rt_wp_scratch((size_t)g->m * 32u * sizeof(float));
                if (!tile) { __atomic_store_n(&g->bad, true, __ATOMIC_RELAXED); return; }
            }
            for (int64_t k0 = 0; k0 < g->k; k0 += KC) {
                int64_t kc = g->k - k0 < KC ? g->k - k0 : KC;
                const int8_t *wp = g->wp + ((size_t)p * (size_t)g->k + (size_t)k0) * 32u;
                for (int64_t s = 0; s < strips; ++s) {
                    int64_t r0 = g->m * s / strips, r1 = g->m * (s + 1) / strips;
                    rt_wpq0_ukrs[r1 - r0](g->a + r0 * g->k + k0, g->k, wp, NULL, tile + r0 * 32, 32, kc, k0 == 0, false);
                }
            }
            for (int64_t r = 0; r < g->m; ++r)
                for (int64_t j = 0; j < nc; ++j)
                    g->c[r * g->n + c0 + j] = rt_scale_q8_dot(tile[r * 32 + j], g->sw[c0 + j], g->a + r * g->k,
                                                              g->qw + (c0 + j) * g->k, g->k);
        }
    }
}
#endif

static bool rt_wpq0_gemm(RtState *st, const float *a, const uint8_t *wp, const uint8_t *qw, const float *sw,
                         float *c, int64_t m, int64_t n, int64_t k) {
#if defined(__AVX512F__)
    rt_pool_init(&st->pool);
    int64_t pl[3];
    if (!w7cf_plan_wpq0_gemm(m, n, k, st->pool.nthreads, (uint8_t *)pl, sizeof(pl))) return false;
    RtWpq0Gemm g = { a, (const int8_t *)wp, (const int8_t *)qw, sw, c, m, n, k, pl[2], false, 0 };
    if (pl[2] > 0) atomic_init(&g.next, 0);
    if (pl[1] > 1) rt_pool_run(&st->pool, (int)pl[1], rt_wpq0_task, &g);
    else rt_wpq0_task(&g, 0, 1);
    return !g.bad;
#else
    (void)st; (void)a; (void)wp; (void)qw; (void)sw; (void)c; (void)m; (void)n; (void)k;
    return false;
#endif
}

static bool rt_wpack_qgemm(RtState *st, const char *mode_str, const RtSlot *a, const RtSlot *qw,
                           const RtSlot *sc, int64_t m, int64_t n, int64_t k,
                           uint64_t *out_h, char *errcode, char *errbuf, size_t errsz) {
    int64_t flags = (st->is_cuda ? 1LL : 0) |
                    (rt_qgemm_select_impl() == RT_QGEMM_IMPL_AVX512 ? 2LL : 0) |
                    ((a && qw && sc && !a->is_cuda && !qw->is_cuda && !sc->is_cuda) ? 4LL : 0);
    int64_t pl[3];
    if (mode_str && w7cf_plan_wpack_qgemm((const uint8_t *)mode_str, (int64_t)strnlen(mode_str, 16), flags,
                                          a ? (int64_t)a->dtype : -1, qw ? (int64_t)qw->dtype : -1,
                                          sc ? (int64_t)sc->dtype : -1, a ? a->numel : 0,
                                          qw ? qw->numel : 0, sc ? sc->numel : 0, m, n, k,
                                          (uint8_t *)pl, sizeof(pl))) {
        const uint8_t *wp = rt_wpack_lookup(st, qw, (int)pl[1], n, k, sc, NULL);
        bool scales_ok = wp != NULL;
        if (scales_ok && pl[0] == 1) {
            const float *swp = (const float *)sc->host_ptr;
            int64_t i = 0;
#if defined(__AVX512F__)
            const __m512i am = _mm512_set1_epi32(0x7FFFFFFF), ib = _mm512_set1_epi32(0x7F800000);
            for (; i + 16 <= n && scales_ok; i += 16)
                scales_ok = _mm512_cmplt_epi32_mask(_mm512_and_si512(_mm512_loadu_si512((const void *)(swp + i)), am), ib) == (__mmask16)0xFFFFu;
#endif
            if (scales_ok && i < n)
                scales_ok = w7cf_f32_all_finite((const uint8_t *)(swp + i), (n - i) * 4, n - i) != 0;
        }
        if (scales_ok) {
            int slot = rt_alloc_slot_ex(st, DT_F32, pl[2], false, out_h, errbuf, errsz);
            if (slot < 0) return rt_op_err(errcode, NULL, 0, "OOM", "");
            bool done = pl[0] == 3
                            ? rt_wpq0_gemm(st, (const float *)a->host_ptr, wp, (const uint8_t *)qw->host_ptr,
                                           (const float *)sc->host_ptr, (float *)st->slots[slot].host_ptr, m, n, k)
                            : rt_wpq_gemm(st, (const float *)a->host_ptr, wp, (const float *)sc->host_ptr,
                                          (float *)st->slots[slot].host_ptr, m, n, k, pl[0] == 2);
            if (done) return true;
            rt_free_slot_idx(st, slot);
            *out_h = 0;
        }
    }
    return (rt_op_qgemm)(st, mode_str, a, qw, sc, m, n, k, out_h, errcode, errbuf, errsz);
}
#define rt_op_qgemm(...) rt_wpack_qgemm(__VA_ARGS__)


/* -------------------------------------------------------------------------
 * Pool-parallel large elementwise, cast, concat and strided-copy ops for inference steps.
 *
 * A prefill or batched-decode step applies SwiGLU (silu, mul), residual adds, RMSNorm
 * broadcasts and f64 RoPE rotations to [tokens, d_ff] / [tokens, d] activations; rt_ops.h
 * runs these on the calling thread while the pool idles. For operands of at least
 * RT_EWP_MIN elements this layer splits the work across the pool:
 *   - EW_UNARY silu (f32) and same-shape EW_BINARY add / sub / mul (f32, f64): 16-aligned
 *     chunks of the same lane-wise kernel (rt_avx512_silu_ps, or one IEEE add/sub/mul);
 *   - CAST f32 <-> f64: chunks of the same exact widening / round-to-nearest narrowing;
 *   - CONCAT2 and rank-2 / rank-3 COPY_STRIDED gathers of 4- or 8-byte elements into a
 *     fresh contiguous output: row blocks of plain copies, after the same bounds checks.
 * Every result is therefore bit-identical to the serial op for any thread count; every other
 * op, dtype, layout, broadcast or size defers to rt_ops.h unchanged.
 * ------------------------------------------------------------------------- */

#define RT_EWP_MIN 32768
_Static_assert(RT_EWP_MIN == 32768, "RT_EWP_MIN leaf cap");

/* Worker count for a pooled elementwise job (1 = run serially in rt_ops.h). */
static inline int rt_ewp_threads(RtState *st, int64_t n) {
    if (st->is_cuda || n < RT_EWP_MIN) return 1;
    rt_pool_init(&st->pool);
    return st->pool.nthreads > 1 ? st->pool.nthreads : 1;
}

#if defined(__AVX512F__)
typedef struct {
    const void *a, *b;
    void *o;
    int64_t n;
    int op;   /* 0 add, 1 sub, 2 mul, 3 silu, 4 cast f32->f64, 5 cast f64->f32 */
    bool f64; /* binary ops on doubles */
} RtEwpJob;

/* Binary ops over [i0, i1) in f32 or f64. */
static void rt_ewp_binary_range(const RtEwpJob *j, int64_t i0, int64_t i1) {
    int64_t i = i0;
    if (j->f64) {
        const double *a = (const double *)j->a, *b = (const double *)j->b;
        double *o = (double *)j->o;
        for (; i + 8 <= i1; i += 8) {
            __m512d x = _mm512_loadu_pd(a + i), y = _mm512_loadu_pd(b + i);
            _mm512_storeu_pd(o + i, j->op == 0 ? _mm512_add_pd(x, y) : j->op == 1 ? _mm512_sub_pd(x, y) : _mm512_mul_pd(x, y));
        }
        for (; i < i1; ++i) o[i] = j->op == 0 ? a[i] + b[i] : j->op == 1 ? a[i] - b[i] : a[i] * b[i];
        return;
    }
    const float *a = (const float *)j->a, *b = (const float *)j->b;
    float *o = (float *)j->o;
    for (; i + 16 <= i1; i += 16) {
        __m512 x = _mm512_loadu_ps(a + i), y = _mm512_loadu_ps(b + i);
        _mm512_storeu_ps(o + i, j->op == 0 ? _mm512_add_ps(x, y) : j->op == 1 ? _mm512_sub_ps(x, y) : _mm512_mul_ps(x, y));
    }
    for (; i < i1; ++i) o[i] = j->op == 0 ? a[i] + b[i] : j->op == 1 ? a[i] - b[i] : a[i] * b[i];
}

static void rt_ewp_task(void *ctx, int tid, int nt) {
    const RtEwpJob *j = (const RtEwpJob *)ctx;
    int64_t units = rt_wp_ceil(j->n, 16);
    int64_t i0 = (units * tid / nt) * 16, i1 = (units * (tid + 1) / nt) * 16;
    if (i1 > j->n) i1 = j->n;
    if (i0 >= i1) return;
    if (j->op == 3) {
        rt_avx512_map_ps((float *)j->o + i0, (const float *)j->a + i0, i1 - i0, rt_avx512_silu_ps);
    } else if (j->op == 4) {
        const float *a = (const float *)j->a;
        double *o = (double *)j->o;
        int64_t i = i0;
        for (; i + 8 <= i1; i += 8) _mm512_storeu_pd(o + i, _mm512_cvtps_pd(_mm256_loadu_ps(a + i)));
        for (; i < i1; ++i) o[i] = (double)a[i];
    } else if (j->op == 5) {
        const double *a = (const double *)j->a;
        float *o = (float *)j->o;
        int64_t i = i0;
        for (; i + 8 <= i1; i += 8) _mm256_storeu_ps(o + i, _mm512_cvtpd_ps(_mm512_loadu_pd(a + i)));
        for (; i < i1; ++i) o[i] = (float)a[i];
    } else {
        rt_ewp_binary_range(j, i0, i1);
    }
}

/* Runs a covered op into a fresh slot of out_dt; false (nothing allocated) when not covered. */
static bool rt_ewp_try(RtState *st, int kind, const char *op_s, const RtSlot *a, const RtSlot *b,
                       RtDtype dst_dt, uint64_t *out_h, bool *ok,
                       char *errcode, char *errbuf, size_t errsz) {
    int pnt = st->pool.initialized ? st->pool.nthreads : RT_POOL_MAX_THREADS;
    int64_t flags = (st->is_cuda ? 1LL : 0) |
                    ((a && !a->is_cuda && a->host_ptr) ? 2LL : 0) |
                    ((b && !b->is_cuda && b->host_ptr) ? 4LL : 0);
    int64_t plan = w7cf_ewp_plan_op(kind, (const uint8_t *)(op_s ? op_s : ""),
                                    op_s ? (int64_t)strnlen(op_s, 8) : 0,
                                    flags, a ? (int64_t)a->dtype : -1, b ? (int64_t)b->dtype : -1,
                                    (int64_t)dst_dt, a ? a->numel : 0, b ? b->numel : 0, pnt);
    if (plan < 0) return false;
    int nt = rt_ewp_threads(st, a->numel);
    if (nt <= 1) return false;
    RtDtype out_dt = kind == 2 ? dst_dt : a->dtype;
    int slot = rt_alloc_slot_ex(st, out_dt, a->numel, false, out_h, errbuf, errsz);
    if (slot < 0) { *ok = rt_op_err(errcode, NULL, 0, "ALLOC_FAIL", ""); return true; }
    RtEwpJob j = { a->host_ptr, b ? b->host_ptr : NULL, st->slots[slot].host_ptr, a->numel,
                   (int)(plan >> 16), ((plan >> 8) & 1) != 0 };
    rt_pool_run(&st->pool, nt, rt_ewp_task, &j);
    *ok = true;
    return true;
}
#endif

/* EW_UNARY interposer (f32 silu; see above). */
static bool rt_ewp_unary(RtState *st, const char *op, const RtSlot *in, uint64_t *out_h,
                         char *errcode, char *errbuf, size_t errsz) {
#if defined(__AVX512F__)
    bool ok = false;
    if (rt_ewp_try(st, 0, op, in, NULL, DT_F32, out_h, &ok, errcode, errbuf, errsz)) return ok;
#endif
    return (rt_op_ew_unary)(st, op, in, out_h, errcode, errbuf, errsz);
}

/* EW_BINARY interposer (same-shape f32 / f64 add, sub, mul; see above). */
static bool rt_ewp_binary(RtState *st, const char *op, const RtSlot *a, const RtSlot *b,
                          uint64_t *out_h, char *errcode, char *errbuf, size_t errsz) {
#if defined(__AVX512F__)
    bool ok = false;
    if (rt_ewp_try(st, 1, op, a, b, DT_F32, out_h, &ok, errcode, errbuf, errsz)) return ok;
#endif
    return (rt_op_ew_binary)(st, op, a, b, out_h, errcode, errbuf, errsz);
}

/* CAST interposer (f32 <-> f64; see above). */
static bool rt_ewp_cast(RtState *st, RtDtype dst_dt, const RtSlot *in, uint64_t *out_h,
                        char *errcode, char *errbuf, size_t errsz) {
#if defined(__AVX512F__)
    bool ok = false;
    if (rt_ewp_try(st, 2, "", in, NULL, dst_dt, out_h, &ok, errcode, errbuf, errsz)) return ok;
#endif
    return (rt_op_cast)(st, dst_dt, in, out_h, errcode, errbuf, errsz);
}
#define rt_op_ew_unary(...) rt_ewp_unary(__VA_ARGS__)
#define rt_op_ew_binary(...) rt_ewp_binary(__VA_ARGS__)
#define rt_op_cast(...) rt_ewp_cast(__VA_ARGS__)

/* Row-block copy job shared by CONCAT2 and COPY_STRIDED (esz-byte elements). */
typedef struct {
    const uint8_t *a, *b;
    uint8_t *o;
    size_t esz;
    int64_t rows, acols, bcols;           /* CONCAT2 */
    int64_t d1, cols, off, s0, s1, s2;    /* COPY_STRIDED: rows x d1 x cols (d1 = 1 for rank 2) */
    bool concat;
} RtCpyJob;

/* One output row of a strided gather: cols elements from src at element stride s. */
static inline void rt_cpy_row(uint8_t *dst, const uint8_t *src, int64_t cols, int64_t s, size_t esz) {
    if (s == 1) {
        memcpy(dst, src, (size_t)cols * esz);
    } else if (esz == 4) {
        for (int64_t c = 0; c < cols; ++c) memcpy(dst + (size_t)c * 4u, src + (c * s) * 4, 4);
    } else {
        for (int64_t c = 0; c < cols; ++c) memcpy(dst + (size_t)c * 8u, src + (c * s) * 8, 8);
    }
}

static void rt_cpy_task(void *ctx, int tid, int nt) {
    const RtCpyJob *j = (const RtCpyJob *)ctx;
    int64_t rng[2];
    if (!w7cf_wpq_panel_range(j->rows, tid, nt, (uint8_t *)rng, sizeof(rng))) return;
    for (int64_t r = rng[0]; r < rng[1]; ++r) {
        if (j->concat) {
            size_t ab = (size_t)j->acols * j->esz, bb = (size_t)j->bcols * j->esz;
            memcpy(j->o + (size_t)r * (ab + bb), j->a + (size_t)r * ab, ab);
            memcpy(j->o + (size_t)r * (ab + bb) + ab, j->b + (size_t)r * bb, bb);
            continue;
        }
        for (int64_t q = 0; q < j->d1; ++q) {
            int64_t e = j->off + r * j->s0 + q * j->s1;
            rt_cpy_row(j->o + (size_t)((r * j->d1 + q) * j->cols) * j->esz, j->a + e * (int64_t)j->esz,
                       j->cols, j->s2, j->esz);
        }
    }
}

/* CONCAT2 interposer: row-blocked when the output has at least RT_EWP_MIN elements and >= 2 rows. */
static bool rt_cpy_concat2(RtState *st, const RtSlot *a, const RtSlot *b, int64_t rows, int64_t a_cols,
                           int64_t b_cols, uint64_t *out_h, char *errcode, char *errbuf, size_t errsz) {
    int64_t flags = (st->is_cuda ? 1LL : 0) |
                    ((a && !a->is_cuda && a->host_ptr) ? 2LL : 0) |
                    ((b && !b->is_cuda && b->host_ptr) ? 4LL : 0);
    size_t esz = a ? rt_dtype_size(a->dtype) : 0;
    int pnt = st->pool.initialized ? st->pool.nthreads : RT_POOL_MAX_THREADS;
    int64_t pl[2];
    if (w7cf_cpy_concat2_plan(flags, a ? (int64_t)a->dtype : -1, b ? (int64_t)b->dtype : -1,
                              a ? a->numel : 0, b ? b->numel : 0, (int64_t)esz, rows, a_cols, b_cols,
                              pnt, (uint8_t *)pl, sizeof(pl))) {
        int nt = rt_ewp_threads(st, pl[0]);
        if (nt > rows) nt = (int)rows;
        if (nt > 1) {
            int slot = rt_alloc_slot_ex(st, a->dtype, pl[0], false, out_h, errbuf, errsz);
            if (slot < 0) return rt_op_err(errcode, NULL, 0, "ALLOC_FAIL", "");
            RtCpyJob j;
            memset(&j, 0, sizeof(j));
            j.a = (const uint8_t *)a->host_ptr;
            j.b = (const uint8_t *)b->host_ptr;
            j.o = (uint8_t *)st->slots[slot].host_ptr;
            j.esz = esz;
            j.rows = rows;
            j.acols = a_cols;
            j.bcols = b_cols;
            j.concat = true;
            rt_pool_run(&st->pool, nt, rt_cpy_task, &j);
            return true;
        }
    }
    return (rt_op_concat2)(st, a, b, rows, a_cols, b_cols, out_h, errcode, errbuf, errsz);
}
#define rt_op_concat2(...) rt_cpy_concat2(__VA_ARGS__)

/* COPY_STRIDED interposer: rank-2 / rank-3 gathers of 4- or 8-byte elements, every extent > 1,
 * into a fresh contiguous row-major output that it fully overwrites (out_off 0, total ==
 * out_numel). Bounds are proven in freestanding Alien-S before any copy. */
static bool rt_cs_copy_strided(RtState *st, const RtSlot *in, int rank, int64_t in_off,
                               const int64_t *shape, const int64_t *in_strides,
                               int64_t out_numel, int64_t out_off, const int64_t *out_strides,
                               uint64_t *out_h, char *errcode, char *errbuf, size_t errsz) {
    size_t esz = in ? rt_dtype_size(in->dtype) : 0;
    if (shape && in_strides && out_strides && (rank == 2 || rank == 3)) {
        W7StridedReq req = {
            (st->is_cuda ? 1LL : 0) | ((in && !in->is_cuda && in->host_ptr) ? 2LL : 0),
            (int64_t)esz, (int64_t)rank, in ? in->numel : 0, in_off, out_numel, out_off,
            shape[0], shape[1], rank == 3 ? shape[2] : 0,
            in_strides[0], in_strides[1], rank == 3 ? in_strides[2] : 0,
            out_strides[0], out_strides[1], rank == 3 ? out_strides[2] : 0,
            st->pool.initialized ? st->pool.nthreads : RT_POOL_MAX_THREADS
        };
        W7StridedPlan pl;
        if (w7cf_cpy_strided_plan((const uint8_t *)&req, sizeof(req), (uint8_t *)&pl, sizeof(pl))) {
            int nt = rt_ewp_threads(st, out_numel);
            if (nt > pl.d0) nt = (int)pl.d0;
            if (nt > 1) {
                int slot = rt_alloc_slot_ex(st, in->dtype, out_numel, false, out_h, errbuf, errsz);
                if (slot < 0) return rt_op_err(errcode, NULL, 0, "ALLOC_FAIL", "");
                RtCpyJob j;
                memset(&j, 0, sizeof(j));
                j.a = (const uint8_t *)in->host_ptr;
                j.o = (uint8_t *)st->slots[slot].host_ptr;
                j.esz = esz;
                j.rows = pl.d0;
                j.d1 = pl.d1;
                j.cols = pl.d2;
                j.off = in_off;
                j.s0 = pl.s0;
                j.s1 = pl.s1;
                j.s2 = pl.s2;
                rt_pool_run(&st->pool, nt, rt_cpy_task, &j);
                return true;
            }
        }
    }
    return (rt_op_copy_strided)(st, in, rank, in_off, shape, in_strides, out_numel, out_off, out_strides,
                                out_h, errcode, errbuf, errsz);
}
#define rt_op_copy_strided(...) rt_cs_copy_strided(__VA_ARGS__)


/* -------------------------------------------------------------------------
 * Idle-CPU pool pinning (CPU_POOL_PIN) for latency-bound inference sessions.
 *
 * Unpinned workers migrate between CPUs that other processes are also using, so a
 * bandwidth-bound decode GEMV or a barrier-synchronized prefill GEMM runs at the speed of
 * its slowest, most-shared worker. Pinning samples per-CPU idle time from /proc/stat over
 * ~100 ms, then pins the calling thread and each pool worker (tid 0..nt-1) to the nt most
 * idle CPUs of the process affinity mask, one CPU each (the OMP_PROC_BIND=spread analogue).
 * Results are unchanged: only placement moves. Linux-only; elsewhere it reports no pins.
 * ------------------------------------------------------------------------- */

#if defined(__linux__)
/* Reads cumulative idle + iowait ticks per CPU into idle[0..cap) via Alien-S parser. */
static bool rt_pin_read_idle(uint64_t *idle, int cap) {
    FILE *f = fopen("/proc/stat", "r");
    if (!f) return false;
    size_t bcap = 65536u, blen = 0;
    uint8_t *buf = (uint8_t *)malloc(bcap);
    if (!buf) { fclose(f); return false; }
    for (;;) {
        if (blen == bcap) {
            if (bcap >= 4u * 1024u * 1024u) break;
            uint8_t *nb = (uint8_t *)realloc(buf, bcap * 2u);
            if (!nb) { free(buf); fclose(f); return false; }
            buf = nb; bcap *= 2u;
        }
        size_t got = fread(buf + blen, 1, bcap - blen, f);
        blen += got;
        if (got == 0) break;
    }
    fclose(f);
    int64_t ok = w7cf_pin_parse_proc_stat(buf, (int64_t)blen, (uint8_t *)idle, (int64_t)cap * 8, cap);
    free(buf);
    return ok >= 0;
}

typedef struct {
    const int *cpus;
    int ok[RT_POOL_MAX_THREADS];
} RtPinJob;

/* The process affinity before any pinning: once tid 0 is pinned its own mask shrinks to one CPU,
 * so a later CPU_POOL_PIN must choose from this snapshot instead. */
static cpu_set_t rt_pin_initial_mask;
static bool rt_pin_initial_ok;
static pthread_once_t rt_pin_mask_once = PTHREAD_ONCE_INIT;

static void rt_pin_snapshot_mask(void) {
    CPU_ZERO(&rt_pin_initial_mask);
    rt_pin_initial_ok = sched_getaffinity(0, sizeof(rt_pin_initial_mask), &rt_pin_initial_mask) == 0;
}

static void rt_pin_task(void *ctx, int tid, int nt) {
    RtPinJob *j = (RtPinJob *)ctx;
    (void)nt;
    cpu_set_t set;
    CPU_ZERO(&set);
    CPU_SET(j->cpus[tid], &set);
    j->ok[tid] = pthread_setaffinity_np(pthread_self(), sizeof(set), &set) == 0;
}
#endif

/* Pins the session pool to its most idle CPUs; writes the CPU of each tid (or -1) to out and returns
 * the worker count (0 when pinning is unavailable). */
static int rt_pool_pin_idle(RtState *st, int64_t *out, int cap) {
#if defined(__linux__)
    enum { RT_PIN_MAXCPU = 1024 };
    rt_pool_init(&st->pool);
    int nt = st->pool.nthreads > 1 ? st->pool.nthreads : 1;
    if (nt > cap || nt > RT_POOL_MAX_THREADS) return 0;
    pthread_once(&rt_pin_mask_once, rt_pin_snapshot_mask);
    if (!rt_pin_initial_ok) return 0;
    uint64_t *a = (uint64_t *)calloc(2u * RT_PIN_MAXCPU, sizeof(uint64_t));
    int32_t *order = (int32_t *)calloc(RT_PIN_MAXCPU, sizeof(int32_t));
    uint64_t mask_w[RT_PIN_MAXCPU / 64];
    memset(mask_w, 0, sizeof(mask_w));
    for (int c = 0; c < RT_PIN_MAXCPU && c < CPU_SETSIZE; ++c)
        if (CPU_ISSET(c, &rt_pin_initial_mask)) mask_w[c >> 6] |= (uint64_t)1u << (c & 63);
    int cpus[RT_POOL_MAX_THREADS];
    bool picked = false;
    if (a && order && rt_pin_read_idle(a, RT_PIN_MAXCPU)) {
        struct timespec ts = { 0, 100000000L };
        nanosleep(&ts, NULL);
        if (rt_pin_read_idle(a + RT_PIN_MAXCPU, RT_PIN_MAXCPU) &&
            w7cf_pin_select_idle((const uint8_t *)a, RT_PIN_MAXCPU * 8,
                                 (const uint8_t *)(a + RT_PIN_MAXCPU), RT_PIN_MAXCPU * 8,
                                 (const uint8_t *)mask_w, (int64_t)sizeof(mask_w),
                                 RT_PIN_MAXCPU, nt, (uint8_t *)order, RT_PIN_MAXCPU * 4)) {
            for (int i = 0; i < nt; ++i) cpus[i] = order[i];
            picked = true;
        }
    }
    free(a);
    free(order);
    if (!picked) return 0;
    RtPinJob j;
    memset(&j, 0, sizeof(j));
    j.cpus = cpus;
    if (nt > 1) rt_pool_run(&st->pool, nt, rt_pin_task, &j);
    else rt_pin_task(&j, 0, 1);
    for (int i = 0; i < nt; ++i) out[i] = j.ok[i] ? cpus[i] : -1;
    return nt;
#else
    (void)st; (void)out; (void)cap;
    return 0;
#endif
}

/* ---- Fused persistent-pool multi-token FP32 Llama speculative verification -------------------- */

#define RT_LV_MAX_LAYERS 512
#define RT_LV_MAX_M 16
_Static_assert(RT_LV_MAX_LAYERS == 512 && RT_LV_MAX_M == 16, "RT_LV_MAX_* leaf caps");

#if defined(__clang__)
#pragma float_control(push)
#pragma clang fp contract(off)
#pragma clang fp exceptions(strict)
#elif defined(__GNUC__)
#pragma GCC push_options
#pragma GCC optimize("fp-contract=off")
#endif

typedef struct {
    _Alignas(64) _Atomic int arrived;
    _Alignas(64) _Atomic uint32_t gen;
    _Alignas(64) _Atomic uint32_t waiters;
} RtLvBar;

static inline void rt_lv_bar_wait(RtLvBar *b, int nt, uint32_t *local_gen) {
    if (nt <= 1) return;
    uint32_t next = *local_gen + 1u;
    *local_gen = next;
    if (atomic_fetch_add_explicit(&b->arrived, 1, memory_order_acq_rel) == nt - 1) {
        atomic_store_explicit(&b->arrived, 0, memory_order_relaxed);
        atomic_store_explicit(&b->gen, next, memory_order_seq_cst);
        if (__builtin_expect(atomic_load_explicit(&b->waiters, memory_order_seq_cst) != 0u, 0))
            rt_pool_futex_wake(&b->gen, INT_MAX);
    } else {
        for (int spin = 0; spin < 8192; ++spin) {
            if (atomic_load_explicit(&b->gen, memory_order_acquire) == next) return;
            rt_cpu_relax();
        }
        atomic_fetch_add_explicit(&b->waiters, 1u, memory_order_seq_cst);
        uint32_t cur;
        while ((cur = atomic_load_explicit(&b->gen, memory_order_seq_cst)) != next)
            rt_pool_futex_wait(&b->gen, cur);
        atomic_fetch_sub_explicit(&b->waiters, 1u, memory_order_relaxed);
    }
}

typedef struct {
    const float *norm1_w, *norm2_w;
    const float *wq, *wk, *wv, *wo, *wg, *wu, *wd;
    float *k_pool, *v_pool;
    int64_t num_blocks;
} RtLvLayer;

typedef struct {
    int n_layers;
    int64_t M, d, ff, nh, nk, hd, kw, v, n_pos, width, bs;
    float invd, eps, attn_scale;
    const float *emb, *final_norm_w, *lm_w;
    const double *cos_tab, *sin_tab;
    const int32_t *toks, *poss, *slots, *bt;
    RtLvLayer layers[RT_LV_MAX_LAYERS];
} RtLvSpec;

/* Deterministic FP32 logit-row probe reduction bit-identical to rt_op_reduce_axis (sum + max + lowest-index tie). */
static inline void rt_qd_exact_f32_probe(const float *logits, int64_t v,
                                         float *out_best_val, int64_t *out_best_idx,
                                         float *out_sum, bool *out_nonfinite) {
    int64_t pr[3] = { 0, -1, 1 };
    (void)w7cf_f32_argmax_probe((const uint8_t *)logits, v * 4, v, (uint8_t *)pr, sizeof(pr));
    uint32_t bv_u = (uint32_t)pr[0];
    float bv = -FLT_MAX;
    memcpy(&bv, &bv_u, 4);
    int64_t a = 0;
    float acc = 0.0f;
#if defined(__AVX512F__)
    if (v >= 16) {
        __m512 vacc = _mm512_setzero_ps();
        for (; a + 16 <= v; a += 16) vacc = _mm512_add_ps(vacc, _mm512_loadu_ps(logits + a));
        acc = _mm512_reduce_add_ps(vacc);
    }
#endif
    for (; a < v; ++a) acc += logits[a];
    *out_best_val = bv;
    *out_best_idx = pr[1];
    *out_sum = acc;
    *out_nonfinite = pr[2] != 0;
}

typedef struct {
    const RtLvSpec *sp;
    float *x, *h, *r, *q, *k, *v, *att, *mlp, *logits;
    float *attn_scratch;
    double *attn_scratch_f64;
    RtLvBar bar;
    _Alignas(64) _Atomic int64_t dyn_qkv;
    _Alignas(64) _Atomic int64_t dyn_o;
    _Alignas(64) _Atomic int64_t dyn_mlp;
    _Alignas(64) _Atomic int64_t dyn_down;
    _Alignas(64) _Atomic int64_t dyn_lm;
} RtLvCtx;

/* Overflow-checked non-negative i64 multiply (also used by rt_cpu_pr1_ops.h). */
static inline bool rt_lv_mul_i64(int64_t a, int64_t b, int64_t *out) {
    int64_t prod = 0;
    if (!w7cf_mul_i64_nonneg(a, b, (uint8_t *)&prod, sizeof(prod))) return false;
    *out = prod;
    return true;
}

/* Validates every reachable page in bt[0..max_bi] is in [0, num_blocks) and rejects any writable
 * physical page [w0..max_bi] that aliases another writable page or an earlier prefix page [0..w0-1].
 * Runs in deterministic worst-case O(B log W) time and O(W) space via freestanding Alien-S heapsort. */
static bool rt_lv_check_writable_bt(const int32_t *bt, int64_t bt_width, int64_t bs,
                                    int64_t start_pos, int64_t end_pos_excl, int64_t num_blocks) {
    int64_t cap = w7cf_lv_bt_ht_cap(bs, start_pos, end_pos_excl);
    if (cap < 0) return false;
    uint32_t stack_buf[512];
    uint32_t *buf = cap <= 512 ? stack_buf : (uint32_t *)malloc((size_t)cap * sizeof(uint32_t));
    if (!buf) return false;
    int64_t buf_bytes = cap <= 512 ? (int64_t)sizeof(stack_buf) : cap * 4;
    bool ok = w7cf_lv_check_writable_bt((const uint8_t *)bt, bt_width * 4, bs, start_pos,
                                        end_pos_excl, num_blocks, (uint8_t *)buf, buf_bytes) != 0;
    if (buf != stack_buf) free(buf);
    return ok;
}

/* Bit-exact single-row f32 RMSNorm matching static_plan.aln norm-op + rt_op_reduce_axis. */
static inline void rt_lv_rmsnorm_row(const float *x, const float *w, float *out,
                                     int64_t d, float invd, float eps) {
    int64_t i = 0;
    float sum = 0.0f;
#if defined(__AVX512F__)
    if (d >= 16) {
        __m512 vacc = _mm512_setzero_ps();
        for (; i + 16 <= d; i += 16) {
            __m512 vx = _mm512_loadu_ps(x + i);
            vacc = _mm512_add_ps(vacc, _mm512_mul_ps(vx, vx));
        }
        sum = _mm512_reduce_add_ps(vacc);
    }
#endif
    for (; i < d; ++i) sum = sum + x[i] * x[i];
    float sc = 1.0f / sqrtf(sum * invd + eps);
    int64_t j = 0;
#if defined(__AVX512F__)
    __m512 vsc = _mm512_set1_ps(sc);
    for (; j + 16 <= d; j += 16) {
        __m512 vx = _mm512_loadu_ps(x + j);
        _mm512_storeu_ps(out + j, _mm512_mul_ps(_mm512_mul_ps(vx, vsc), _mm512_loadu_ps(w + j)));
    }
#endif
    for (; j < d; ++j) out[j] = (x[j] * sc) * w[j];
}

/* Exact f64 RoPE rotation for one head [hd] in place (bit-identical to rope-op). */
static inline void rt_lv_rope_head(float *h, const double *cos_row, const double *sin_row, int64_t hd) {
    int64_t half = hd / 2;
    for (int64_t i = 0; i < half; ++i) {
        double x0 = (double)h[i], x1 = (double)h[half + i];
        double y0 = x0 * cos_row[i] + x1 * sin_row[i];
        double y1 = x1 * cos_row[half + i] + x0 * sin_row[half + i];
        h[i] = (float)y0;
        h[half + i] = (float)y1;
    }
}

/* Bit-exact multi-row FP32 A[M,K] @ B[N,K]^T over [n0, n1) for CPU_LLAMA_VERIFY_F32 & SPEC_RUN.
 * Preserves the exact 32-wide non-FMA (vmulps + vaddps) and _mm512_reduce_add_ps reduction tree of
 * rt_gemv_f32_nrange (including the n4 = n0 + ((n1 - n0) & ~3) tail split) while adding software
 * prefetching on B (large K >= 512) and 4-column unrolling for M = 2..3. */
#if defined(__clang__)
#pragma STDC FP_CONTRACT OFF
#elif defined(__GNUC__)
#pragma GCC push_options
#pragma GCC optimize("fp-contract=off")
#endif
#if defined(__AVX512F__)
static void rt_lv_gemv_rows_f32(const float * __restrict__ A, const float * __restrict__ B,
                                float * __restrict__ C, int64_t M, int64_t N, int64_t K,
                                int64_t n0, int64_t n1) {
    if (n0 >= n1 || M <= 0 || K <= 0) return;
    if (M == 1) {
        rt_gemv_f32_nrange(A, B, C, N, K, true, n0, n1);
        return;
    }
    const int64_t n4 = n0 + ((n1 - n0) & ~(int64_t)3);
    if (M == 2) {
        const float *a0 = A, *a1 = A + K;
        float *c0 = C, *c1 = C + N;
        int64_t j = n0;
        for (; j + 4 <= n1; j += 4) {
            const float *b0 = B + j * K, *b1 = b0 + K, *b2 = b1 + K, *b3 = b2 + K;
            if (K >= 512 && j + 8 <= n1) {
                _mm_prefetch((const char *)((uintptr_t)b3 + (uint64_t)K * 4u), _MM_HINT_T1);
                _mm_prefetch((const char *)((uintptr_t)b3 + (uint64_t)K * 8u), _MM_HINT_T1);
            }
            __m512 p0a = _mm512_setzero_ps(), p0b = p0a, p1a = p0a, p1b = p0a;
            __m512 p2a = p0a, p2b = p0a, p3a = p0a, p3b = p0a;
            __m512 q0a = p0a, q0b = p0a, q1a = p0a, q1b = p0a;
            __m512 q2a = p0a, q2b = p0a, q3a = p0a, q3b = p0a;
            int64_t k = 0;
            for (; k + 32 <= K; k += 32) {
                __m512 x00 = _mm512_loadu_ps(a0 + k), x01 = _mm512_loadu_ps(a0 + k + 16);
                __m512 x10 = _mm512_loadu_ps(a1 + k), x11 = _mm512_loadu_ps(a1 + k + 16);
                __m512 v0 = _mm512_loadu_ps(b0 + k), v1 = _mm512_loadu_ps(b0 + k + 16);
                p0a = _mm512_add_ps(p0a, rt_mul512_nc(x00, v0)); p0b = _mm512_add_ps(p0b, rt_mul512_nc(x01, v1));
                q0a = _mm512_add_ps(q0a, rt_mul512_nc(x10, v0)); q0b = _mm512_add_ps(q0b, rt_mul512_nc(x11, v1));
                v0 = _mm512_loadu_ps(b1 + k); v1 = _mm512_loadu_ps(b1 + k + 16);
                p1a = _mm512_add_ps(p1a, rt_mul512_nc(x00, v0)); p1b = _mm512_add_ps(p1b, rt_mul512_nc(x01, v1));
                q1a = _mm512_add_ps(q1a, rt_mul512_nc(x10, v0)); q1b = _mm512_add_ps(q1b, rt_mul512_nc(x11, v1));
                v0 = _mm512_loadu_ps(b2 + k); v1 = _mm512_loadu_ps(b2 + k + 16);
                p2a = _mm512_add_ps(p2a, rt_mul512_nc(x00, v0)); p2b = _mm512_add_ps(p2b, rt_mul512_nc(x01, v1));
                q2a = _mm512_add_ps(q2a, rt_mul512_nc(x10, v0)); q2b = _mm512_add_ps(q2b, rt_mul512_nc(x11, v1));
                v0 = _mm512_loadu_ps(b3 + k); v1 = _mm512_loadu_ps(b3 + k + 16);
                p3a = _mm512_add_ps(p3a, rt_mul512_nc(x00, v0)); p3b = _mm512_add_ps(p3b, rt_mul512_nc(x01, v1));
                q3a = _mm512_add_ps(q3a, rt_mul512_nc(x10, v0)); q3b = _mm512_add_ps(q3b, rt_mul512_nc(x11, v1));
            }
            for (; k + 16 <= K; k += 16) {
                __m512 x00 = _mm512_loadu_ps(a0 + k), x10 = _mm512_loadu_ps(a1 + k);
                __m512 v0 = _mm512_loadu_ps(b0 + k);
                p0a = _mm512_add_ps(p0a, rt_mul512_nc(x00, v0)); q0a = _mm512_add_ps(q0a, rt_mul512_nc(x10, v0));
                v0 = _mm512_loadu_ps(b1 + k);
                p1a = _mm512_add_ps(p1a, rt_mul512_nc(x00, v0)); q1a = _mm512_add_ps(q1a, rt_mul512_nc(x10, v0));
                v0 = _mm512_loadu_ps(b2 + k);
                p2a = _mm512_add_ps(p2a, rt_mul512_nc(x00, v0)); q2a = _mm512_add_ps(q2a, rt_mul512_nc(x10, v0));
                v0 = _mm512_loadu_ps(b3 + k);
                p3a = _mm512_add_ps(p3a, rt_mul512_nc(x00, v0)); q3a = _mm512_add_ps(q3a, rt_mul512_nc(x10, v0));
            }
            float s00 = _mm512_reduce_add_ps(_mm512_add_ps(p0a, p0b));
            float s01 = _mm512_reduce_add_ps(_mm512_add_ps(p1a, p1b));
            float s02 = _mm512_reduce_add_ps(_mm512_add_ps(p2a, p2b));
            float s03 = _mm512_reduce_add_ps(_mm512_add_ps(p3a, p3b));
            float s10 = _mm512_reduce_add_ps(_mm512_add_ps(q0a, q0b));
            float s11 = _mm512_reduce_add_ps(_mm512_add_ps(q1a, q1b));
            float s12 = _mm512_reduce_add_ps(_mm512_add_ps(q2a, q2b));
            float s13 = _mm512_reduce_add_ps(_mm512_add_ps(q3a, q3b));
            if (__builtin_expect(k < K, 0)) {
                for (int64_t kt = k; kt < K; ++kt) {
                    float f0 = a0[kt], f1 = a1[kt];
                    s00 += rt_mul_f32_nc(f0, b0[kt]); s01 += rt_mul_f32_nc(f0, b1[kt]);
                    s02 += rt_mul_f32_nc(f0, b2[kt]); s03 += rt_mul_f32_nc(f0, b3[kt]);
                    s10 += rt_mul_f32_nc(f1, b0[kt]); s11 += rt_mul_f32_nc(f1, b1[kt]);
                    s12 += rt_mul_f32_nc(f1, b2[kt]); s13 += rt_mul_f32_nc(f1, b3[kt]);
                }
            }
            c0[j+0] = s00; c0[j+1] = s01; c0[j+2] = s02; c0[j+3] = s03;
            c1[j+0] = s10; c1[j+1] = s11; c1[j+2] = s12; c1[j+3] = s13;
        }
        if (j < n1) rt_gemv_rows_f32_nrange(A, B, C, 2, N, K, j, n1);
        return;
    }
    if (M == 3) {
        const float *a0 = A, *a1 = A + K, *a2 = A + 2 * K;
        float *c0 = C, *c1 = C + N, *c2 = C + 2 * N;
        int64_t j = n0;
        for (; j + 4 <= n1; j += 4) {
            const float *b0 = B + j * K, *b1 = b0 + K, *b2 = b1 + K, *b3 = b2 + K;
            if (K >= 512 && j + 8 <= n1) {
                _mm_prefetch((const char *)((uintptr_t)b3 + (uint64_t)K * 4u), _MM_HINT_T1);
                _mm_prefetch((const char *)((uintptr_t)b3 + (uint64_t)K * 8u), _MM_HINT_T1);
            }
            __m512 p0a = _mm512_setzero_ps(), p0b = p0a, p1a = p0a, p1b = p0a, p2a = p0a, p2b = p0a, p3a = p0a, p3b = p0a;
            __m512 q0a = p0a, q0b = p0a, q1a = p0a, q1b = p0a, q2a = p0a, q2b = p0a, q3a = p0a, q3b = p0a;
            __m512 r0a = p0a, r0b = p0a, r1a = p0a, r1b = p0a, r2a = p0a, r2b = p0a, r3a = p0a, r3b = p0a;
            int64_t k = 0;
            for (; k + 32 <= K; k += 32) {
                __m512 x00 = _mm512_loadu_ps(a0 + k), x01 = _mm512_loadu_ps(a0 + k + 16);
                __m512 x10 = _mm512_loadu_ps(a1 + k), x11 = _mm512_loadu_ps(a1 + k + 16);
                __m512 x20 = _mm512_loadu_ps(a2 + k), x21 = _mm512_loadu_ps(a2 + k + 16);
                __m512 v0 = _mm512_loadu_ps(b0 + k), v1 = _mm512_loadu_ps(b0 + k + 16);
                p0a = _mm512_add_ps(p0a, rt_mul512_nc(x00, v0)); p0b = _mm512_add_ps(p0b, rt_mul512_nc(x01, v1));
                q0a = _mm512_add_ps(q0a, rt_mul512_nc(x10, v0)); q0b = _mm512_add_ps(q0b, rt_mul512_nc(x11, v1));
                r0a = _mm512_add_ps(r0a, rt_mul512_nc(x20, v0)); r0b = _mm512_add_ps(r0b, rt_mul512_nc(x21, v1));
                v0 = _mm512_loadu_ps(b1 + k); v1 = _mm512_loadu_ps(b1 + k + 16);
                p1a = _mm512_add_ps(p1a, rt_mul512_nc(x00, v0)); p1b = _mm512_add_ps(p1b, rt_mul512_nc(x01, v1));
                q1a = _mm512_add_ps(q1a, rt_mul512_nc(x10, v0)); q1b = _mm512_add_ps(q1b, rt_mul512_nc(x11, v1));
                r1a = _mm512_add_ps(r1a, rt_mul512_nc(x20, v0)); r1b = _mm512_add_ps(r1b, rt_mul512_nc(x21, v1));
                v0 = _mm512_loadu_ps(b2 + k); v1 = _mm512_loadu_ps(b2 + k + 16);
                p2a = _mm512_add_ps(p2a, rt_mul512_nc(x00, v0)); p2b = _mm512_add_ps(p2b, rt_mul512_nc(x01, v1));
                q2a = _mm512_add_ps(q2a, rt_mul512_nc(x10, v0)); q2b = _mm512_add_ps(q2b, rt_mul512_nc(x11, v1));
                r2a = _mm512_add_ps(r2a, rt_mul512_nc(x20, v0)); r2b = _mm512_add_ps(r2b, rt_mul512_nc(x21, v1));
                v0 = _mm512_loadu_ps(b3 + k); v1 = _mm512_loadu_ps(b3 + k + 16);
                p3a = _mm512_add_ps(p3a, rt_mul512_nc(x00, v0)); p3b = _mm512_add_ps(p3b, rt_mul512_nc(x01, v1));
                q3a = _mm512_add_ps(q3a, rt_mul512_nc(x10, v0)); q3b = _mm512_add_ps(q3b, rt_mul512_nc(x11, v1));
                r3a = _mm512_add_ps(r3a, rt_mul512_nc(x20, v0)); r3b = _mm512_add_ps(r3b, rt_mul512_nc(x21, v1));
            }
            for (; k + 16 <= K; k += 16) {
                __m512 x00 = _mm512_loadu_ps(a0 + k), x10 = _mm512_loadu_ps(a1 + k), x20 = _mm512_loadu_ps(a2 + k);
                __m512 v0 = _mm512_loadu_ps(b0 + k);
                p0a = _mm512_add_ps(p0a, rt_mul512_nc(x00, v0)); q0a = _mm512_add_ps(q0a, rt_mul512_nc(x10, v0)); r0a = _mm512_add_ps(r0a, rt_mul512_nc(x20, v0));
                v0 = _mm512_loadu_ps(b1 + k);
                p1a = _mm512_add_ps(p1a, rt_mul512_nc(x00, v0)); q1a = _mm512_add_ps(q1a, rt_mul512_nc(x10, v0)); r1a = _mm512_add_ps(r1a, rt_mul512_nc(x20, v0));
                v0 = _mm512_loadu_ps(b2 + k);
                p2a = _mm512_add_ps(p2a, rt_mul512_nc(x00, v0)); q2a = _mm512_add_ps(q2a, rt_mul512_nc(x10, v0)); r2a = _mm512_add_ps(r2a, rt_mul512_nc(x20, v0));
                v0 = _mm512_loadu_ps(b3 + k);
                p3a = _mm512_add_ps(p3a, rt_mul512_nc(x00, v0)); q3a = _mm512_add_ps(q3a, rt_mul512_nc(x10, v0)); r3a = _mm512_add_ps(r3a, rt_mul512_nc(x20, v0));
            }
            float s00 = _mm512_reduce_add_ps(_mm512_add_ps(p0a, p0b));
            float s01 = _mm512_reduce_add_ps(_mm512_add_ps(p1a, p1b));
            float s02 = _mm512_reduce_add_ps(_mm512_add_ps(p2a, p2b));
            float s03 = _mm512_reduce_add_ps(_mm512_add_ps(p3a, p3b));
            float s10 = _mm512_reduce_add_ps(_mm512_add_ps(q0a, q0b));
            float s11 = _mm512_reduce_add_ps(_mm512_add_ps(q1a, q1b));
            float s12 = _mm512_reduce_add_ps(_mm512_add_ps(q2a, q2b));
            float s13 = _mm512_reduce_add_ps(_mm512_add_ps(q3a, q3b));
            float s20 = _mm512_reduce_add_ps(_mm512_add_ps(r0a, r0b));
            float s21 = _mm512_reduce_add_ps(_mm512_add_ps(r1a, r1b));
            float s22 = _mm512_reduce_add_ps(_mm512_add_ps(r2a, r2b));
            float s23 = _mm512_reduce_add_ps(_mm512_add_ps(r3a, r3b));
            if (__builtin_expect(k < K, 0)) {
                for (int64_t kt = k; kt < K; ++kt) {
                    float f0 = a0[kt], f1 = a1[kt], f2 = a2[kt];
                    s00 += rt_mul_f32_nc(f0, b0[kt]); s01 += rt_mul_f32_nc(f0, b1[kt]);
                    s02 += rt_mul_f32_nc(f0, b2[kt]); s03 += rt_mul_f32_nc(f0, b3[kt]);
                    s10 += rt_mul_f32_nc(f1, b0[kt]); s11 += rt_mul_f32_nc(f1, b1[kt]);
                    s12 += rt_mul_f32_nc(f1, b2[kt]); s13 += rt_mul_f32_nc(f1, b3[kt]);
                    s20 += rt_mul_f32_nc(f2, b0[kt]); s21 += rt_mul_f32_nc(f2, b1[kt]);
                    s22 += rt_mul_f32_nc(f2, b2[kt]); s23 += rt_mul_f32_nc(f2, b3[kt]);
                }
            }
            c0[j+0] = s00; c0[j+1] = s01; c0[j+2] = s02; c0[j+3] = s03;
            c1[j+0] = s10; c1[j+1] = s11; c1[j+2] = s12; c1[j+3] = s13;
            c2[j+0] = s20; c2[j+1] = s21; c2[j+2] = s22; c2[j+3] = s23;
        }
        if (j < n1) rt_gemv_rows_f32_nrange(A, B, C, 3, N, K, j, n1);
        return;
    }
    if (M == 4) {
        const float *a0 = A, *a1 = A + K, *a2 = A + 2 * K, *a3 = A + 3 * K;
        float *c0 = C, *c1 = C + N, *c2 = C + 2 * N, *c3 = C + 3 * N;
        int64_t j = n0;
        for (; j + 2 <= n4; j += 2) {
            const float *b0 = B + j * K, *b1 = b0 + K;
            if (K >= 512 && j + 6 <= n4) {
                _mm_prefetch((const char *)((uintptr_t)b1 + (uint64_t)K * 4u), _MM_HINT_T1);
                _mm_prefetch((const char *)((uintptr_t)b1 + (uint64_t)K * 8u), _MM_HINT_T1);
            }
            __m512 p0a = _mm512_setzero_ps(), p0b = p0a, q0a = p0a, q0b = p0a;
            __m512 p1a = p0a, p1b = p0a, q1a = p0a, q1b = p0a;
            __m512 p2a = p0a, p2b = p0a, q2a = p0a, q2b = p0a;
            __m512 p3a = p0a, p3b = p0a, q3a = p0a, q3b = p0a;
            int64_t k = 0;
            for (; k + 32 <= K; k += 32) {
                __m512 vb00 = _mm512_loadu_ps(b0 + k), vb01 = _mm512_loadu_ps(b0 + k + 16);
                __m512 vb10 = _mm512_loadu_ps(b1 + k), vb11 = _mm512_loadu_ps(b1 + k + 16);
                __m512 va0, va1;
                va0 = _mm512_loadu_ps(a0 + k); va1 = _mm512_loadu_ps(a0 + k + 16);
                p0a = _mm512_add_ps(p0a, rt_mul512_nc(va0, vb00)); p0b = _mm512_add_ps(p0b, rt_mul512_nc(va1, vb01));
                q0a = _mm512_add_ps(q0a, rt_mul512_nc(va0, vb10)); q0b = _mm512_add_ps(q0b, rt_mul512_nc(va1, vb11));
                va0 = _mm512_loadu_ps(a1 + k); va1 = _mm512_loadu_ps(a1 + k + 16);
                p1a = _mm512_add_ps(p1a, rt_mul512_nc(va0, vb00)); p1b = _mm512_add_ps(p1b, rt_mul512_nc(va1, vb01));
                q1a = _mm512_add_ps(q1a, rt_mul512_nc(va0, vb10)); q1b = _mm512_add_ps(q1b, rt_mul512_nc(va1, vb11));
                va0 = _mm512_loadu_ps(a2 + k); va1 = _mm512_loadu_ps(a2 + k + 16);
                p2a = _mm512_add_ps(p2a, rt_mul512_nc(va0, vb00)); p2b = _mm512_add_ps(p2b, rt_mul512_nc(va1, vb01));
                q2a = _mm512_add_ps(q2a, rt_mul512_nc(va0, vb10)); q2b = _mm512_add_ps(q2b, rt_mul512_nc(va1, vb11));
                va0 = _mm512_loadu_ps(a3 + k); va1 = _mm512_loadu_ps(a3 + k + 16);
                p3a = _mm512_add_ps(p3a, rt_mul512_nc(va0, vb00)); p3b = _mm512_add_ps(p3b, rt_mul512_nc(va1, vb01));
                q3a = _mm512_add_ps(q3a, rt_mul512_nc(va0, vb10)); q3b = _mm512_add_ps(q3b, rt_mul512_nc(va1, vb11));
            }
            for (; k + 16 <= K; k += 16) {
                __m512 vb0 = _mm512_loadu_ps(b0 + k), vb1 = _mm512_loadu_ps(b1 + k);
                __m512 va;
                va = _mm512_loadu_ps(a0 + k); p0a = _mm512_add_ps(p0a, rt_mul512_nc(va, vb0)); q0a = _mm512_add_ps(q0a, rt_mul512_nc(va, vb1));
                va = _mm512_loadu_ps(a1 + k); p1a = _mm512_add_ps(p1a, rt_mul512_nc(va, vb0)); q1a = _mm512_add_ps(q1a, rt_mul512_nc(va, vb1));
                va = _mm512_loadu_ps(a2 + k); p2a = _mm512_add_ps(p2a, rt_mul512_nc(va, vb0)); q2a = _mm512_add_ps(q2a, rt_mul512_nc(va, vb1));
                va = _mm512_loadu_ps(a3 + k); p3a = _mm512_add_ps(p3a, rt_mul512_nc(va, vb0)); q3a = _mm512_add_ps(q3a, rt_mul512_nc(va, vb1));
            }
            float s00 = _mm512_reduce_add_ps(_mm512_add_ps(p0a, p0b));
            float s01 = _mm512_reduce_add_ps(_mm512_add_ps(q0a, q0b));
            float s10 = _mm512_reduce_add_ps(_mm512_add_ps(p1a, p1b));
            float s11 = _mm512_reduce_add_ps(_mm512_add_ps(q1a, q1b));
            float s20 = _mm512_reduce_add_ps(_mm512_add_ps(p2a, p2b));
            float s21 = _mm512_reduce_add_ps(_mm512_add_ps(q2a, q2b));
            float s30 = _mm512_reduce_add_ps(_mm512_add_ps(p3a, p3b));
            float s31 = _mm512_reduce_add_ps(_mm512_add_ps(q3a, q3b));
            if (__builtin_expect(k < K, 0)) {
                for (int64_t kt = k; kt < K; ++kt) {
                    s00 += rt_mul_f32_nc(a0[kt], b0[kt]); s01 += rt_mul_f32_nc(a0[kt], b1[kt]);
                    s10 += rt_mul_f32_nc(a1[kt], b0[kt]); s11 += rt_mul_f32_nc(a1[kt], b1[kt]);
                    s20 += rt_mul_f32_nc(a2[kt], b0[kt]); s21 += rt_mul_f32_nc(a2[kt], b1[kt]);
                    s30 += rt_mul_f32_nc(a3[kt], b0[kt]); s31 += rt_mul_f32_nc(a3[kt], b1[kt]);
                }
            }
            c0[j] = s00; c0[j+1] = s01; c1[j] = s10; c1[j+1] = s11;
            c2[j] = s20; c2[j+1] = s21; c3[j] = s30; c3[j+1] = s31;
        }
        if (j < n1) rt_gemv_rows_f32_nrange(A, B, C, 4, N, K, j, n1);
        return;
    }
    if (M == 5) {
        const float *a0 = A, *a1 = A + K, *a2 = A + 2 * K, *a3 = A + 3 * K, *a4 = A + 4 * K;
        float *c0 = C, *c1 = C + N, *c2 = C + 2 * N, *c3 = C + 3 * N, *c4 = C + 4 * N;
        int64_t j = n0;
        for (; j + 2 <= n4; j += 2) {
            const float *b0 = B + j * K, *b1 = b0 + K;
            if (K >= 512 && j + 6 <= n4) {
                _mm_prefetch((const char *)((uintptr_t)b1 + (uint64_t)K * 4u), _MM_HINT_T1);
                _mm_prefetch((const char *)((uintptr_t)b1 + (uint64_t)K * 8u), _MM_HINT_T1);
            }
            __m512 p0a = _mm512_setzero_ps(), p0b = p0a, q0a = p0a, q0b = p0a;
            __m512 p1a = p0a, p1b = p0a, q1a = p0a, q1b = p0a;
            __m512 p2a = p0a, p2b = p0a, q2a = p0a, q2b = p0a;
            __m512 p3a = p0a, p3b = p0a, q3a = p0a, q3b = p0a;
            __m512 p4a = p0a, p4b = p0a, q4a = p0a, q4b = p0a;
            int64_t k = 0;
            for (; k + 32 <= K; k += 32) {
                __m512 vb00 = _mm512_loadu_ps(b0 + k), vb01 = _mm512_loadu_ps(b0 + k + 16);
                __m512 vb10 = _mm512_loadu_ps(b1 + k), vb11 = _mm512_loadu_ps(b1 + k + 16);
                __m512 va0, va1;
                va0 = _mm512_loadu_ps(a0 + k); va1 = _mm512_loadu_ps(a0 + k + 16);
                p0a = _mm512_add_ps(p0a, rt_mul512_nc(va0, vb00)); p0b = _mm512_add_ps(p0b, rt_mul512_nc(va1, vb01));
                q0a = _mm512_add_ps(q0a, rt_mul512_nc(va0, vb10)); q0b = _mm512_add_ps(q0b, rt_mul512_nc(va1, vb11));
                va0 = _mm512_loadu_ps(a1 + k); va1 = _mm512_loadu_ps(a1 + k + 16);
                p1a = _mm512_add_ps(p1a, rt_mul512_nc(va0, vb00)); p1b = _mm512_add_ps(p1b, rt_mul512_nc(va1, vb01));
                q1a = _mm512_add_ps(q1a, rt_mul512_nc(va0, vb10)); q1b = _mm512_add_ps(q1b, rt_mul512_nc(va1, vb11));
                va0 = _mm512_loadu_ps(a2 + k); va1 = _mm512_loadu_ps(a2 + k + 16);
                p2a = _mm512_add_ps(p2a, rt_mul512_nc(va0, vb00)); p2b = _mm512_add_ps(p2b, rt_mul512_nc(va1, vb01));
                q2a = _mm512_add_ps(q2a, rt_mul512_nc(va0, vb10)); q2b = _mm512_add_ps(q2b, rt_mul512_nc(va1, vb11));
                va0 = _mm512_loadu_ps(a3 + k); va1 = _mm512_loadu_ps(a3 + k + 16);
                p3a = _mm512_add_ps(p3a, rt_mul512_nc(va0, vb00)); p3b = _mm512_add_ps(p3b, rt_mul512_nc(va1, vb01));
                q3a = _mm512_add_ps(q3a, rt_mul512_nc(va0, vb10)); q3b = _mm512_add_ps(q3b, rt_mul512_nc(va1, vb11));
                va0 = _mm512_loadu_ps(a4 + k); va1 = _mm512_loadu_ps(a4 + k + 16);
                p4a = _mm512_add_ps(p4a, rt_mul512_nc(va0, vb00)); p4b = _mm512_add_ps(p4b, rt_mul512_nc(va1, vb01));
                q4a = _mm512_add_ps(q4a, rt_mul512_nc(va0, vb10)); q4b = _mm512_add_ps(q4b, rt_mul512_nc(va1, vb11));
            }
            for (; k + 16 <= K; k += 16) {
                __m512 vb0 = _mm512_loadu_ps(b0 + k), vb1 = _mm512_loadu_ps(b1 + k);
                __m512 va;
                va = _mm512_loadu_ps(a0 + k); p0a = _mm512_add_ps(p0a, rt_mul512_nc(va, vb0)); q0a = _mm512_add_ps(q0a, rt_mul512_nc(va, vb1));
                va = _mm512_loadu_ps(a1 + k); p1a = _mm512_add_ps(p1a, rt_mul512_nc(va, vb0)); q1a = _mm512_add_ps(q1a, rt_mul512_nc(va, vb1));
                va = _mm512_loadu_ps(a2 + k); p2a = _mm512_add_ps(p2a, rt_mul512_nc(va, vb0)); q2a = _mm512_add_ps(q2a, rt_mul512_nc(va, vb1));
                va = _mm512_loadu_ps(a3 + k); p3a = _mm512_add_ps(p3a, rt_mul512_nc(va, vb0)); q3a = _mm512_add_ps(q3a, rt_mul512_nc(va, vb1));
                va = _mm512_loadu_ps(a4 + k); p4a = _mm512_add_ps(p4a, rt_mul512_nc(va, vb0)); q4a = _mm512_add_ps(q4a, rt_mul512_nc(va, vb1));
            }
            float s00 = _mm512_reduce_add_ps(_mm512_add_ps(p0a, p0b));
            float s01 = _mm512_reduce_add_ps(_mm512_add_ps(q0a, q0b));
            float s10 = _mm512_reduce_add_ps(_mm512_add_ps(p1a, p1b));
            float s11 = _mm512_reduce_add_ps(_mm512_add_ps(q1a, q1b));
            float s20 = _mm512_reduce_add_ps(_mm512_add_ps(p2a, p2b));
            float s21 = _mm512_reduce_add_ps(_mm512_add_ps(q2a, q2b));
            float s30 = _mm512_reduce_add_ps(_mm512_add_ps(p3a, p3b));
            float s31 = _mm512_reduce_add_ps(_mm512_add_ps(q3a, q3b));
            float s40 = _mm512_reduce_add_ps(_mm512_add_ps(p4a, p4b));
            float s41 = _mm512_reduce_add_ps(_mm512_add_ps(q4a, q4b));
            if (__builtin_expect(k < K, 0)) {
                for (int64_t kt = k; kt < K; ++kt) {
                    s00 += rt_mul_f32_nc(a0[kt], b0[kt]); s01 += rt_mul_f32_nc(a0[kt], b1[kt]);
                    s10 += rt_mul_f32_nc(a1[kt], b0[kt]); s11 += rt_mul_f32_nc(a1[kt], b1[kt]);
                    s20 += rt_mul_f32_nc(a2[kt], b0[kt]); s21 += rt_mul_f32_nc(a2[kt], b1[kt]);
                    s30 += rt_mul_f32_nc(a3[kt], b0[kt]); s31 += rt_mul_f32_nc(a3[kt], b1[kt]);
                    s40 += rt_mul_f32_nc(a4[kt], b0[kt]); s41 += rt_mul_f32_nc(a4[kt], b1[kt]);
                }
            }
            c0[j] = s00; c0[j+1] = s01; c1[j] = s10; c1[j+1] = s11;
            c2[j] = s20; c2[j+1] = s21; c3[j] = s30; c3[j+1] = s31;
            c4[j] = s40; c4[j+1] = s41;
        }
        if (j < n1) rt_gemv_rows_f32_nrange(A, B, C, 5, N, K, j, n1);
        return;
    }
    rt_gemv_rows_f32_nrange(A, B, C, M, N, K, n0, n1);
}
#else
#define rt_lv_gemv_rows_f32 rt_gemv_rows_f32_nrange
#endif
#if defined(__clang__)
#pragma STDC FP_CONTRACT DEFAULT
#elif defined(__GNUC__)
#pragma GCC pop_options
#endif

/* Executes [u0, u1) 16-column strips of fused Q+K+V via bit-exact rt_lv_gemv_rows_f32. */
static void rt_lv_qkv_range(RtLvCtx *c, const RtLvLayer *L, int64_t uq, int64_t uk, int64_t u0, int64_t u1) {
    const RtLvSpec *sp = c->sp;
    int64_t r[6];
    if (!w7cf_lv_qkv_subranges(uq, uk, sp->d, sp->kw, u0, u1, (uint8_t *)r, sizeof(r))) return;
    if (r[0] < r[1]) rt_lv_gemv_rows_f32(c->h, L->wq, c->q, sp->M, sp->d, sp->d, r[0], r[1]);
    if (r[2] < r[3]) rt_lv_gemv_rows_f32(c->h, L->wk, c->k, sp->M, sp->kw, sp->d, r[2], r[3]);
    if (r[4] < r[5]) rt_lv_gemv_rows_f32(c->h, L->wv, c->v, sp->M, sp->kw, sp->d, r[4], r[5]);
}

/* Executes [u0, u1) 16-column strips of proj + residual add (dst = res + in @ W^T). */
static void rt_lv_proj_add_range(const float *in, const float *W, const float *res, float *dst,
                                 int64_t M, int64_t N, int64_t K, int64_t u0, int64_t u1) {
    if (u0 >= u1) return;
    int64_t c0 = u0 * 16, c1 = u1 * 16;
    if (c1 > N) c1 = N;
    int64_t nc = c1 - c0;
    rt_lv_gemv_rows_f32(in, W, dst, M, N, K, c0, c1);
    for (int64_t r = 0; r < M; ++r) {
        const float *rr = res + r * N + c0;
        float *dr = dst + r * N + c0;
        int64_t j = 0;
#if defined(__AVX512F__)
        for (; j + 16 <= nc; j += 16)
            _mm512_storeu_ps(dr + j, _mm512_add_ps(_mm512_loadu_ps(rr + j), _mm512_loadu_ps(dr + j)));
#endif
        for (; j < nc; ++j) dr[j] = rr[j] + dr[j];
    }
}

/* Executes [u0, u1) 16-column strips of fused Gate + Up + SwiGLU into mlp[M, ff] in 64-col chunks. */
static void rt_lv_swiglu_range(RtLvCtx *c, const RtLvLayer *L, int64_t u0, int64_t u1) {
    const RtLvSpec *sp = c->sp;
    const int64_t M = sp->M, ff = sp->ff, d = sp->d;
    float gtmp[RT_LV_MAX_M * 64], utmp[RT_LV_MAX_M * 64];
    int64_t c_end = u1 * 16;
    if (c_end > ff) c_end = ff;
    for (int64_t c0 = u0 * 16; c0 < c_end; c0 += 64) {
        int64_t nc = c_end - c0 < 64 ? c_end - c0 : 64;
        rt_lv_gemv_rows_f32(c->h, L->wg + c0 * d, gtmp, M, nc, d, 0, nc);
        rt_lv_gemv_rows_f32(c->h, L->wu + c0 * d, utmp, M, nc, d, 0, nc);
        for (int64_t r = 0; r < M; ++r) {
            float *mr = c->mlp + r * ff + c0;
            const float *gr = gtmp + r * nc, *ur = utmp + r * nc;
            int64_t j = 0;
#if defined(__AVX512F__)
            for (; j + 16 <= nc; j += 16)
                _mm512_storeu_ps(mr + j, _mm512_mul_ps(rt_avx512_silu_ps(_mm512_loadu_ps(gr + j)), _mm512_loadu_ps(ur + j)));
#endif
            for (; j < nc; ++j) mr[j] = rt_silu_f32(gr[j]) * ur[j];
        }
    }
}

/* Executes [u0, u1) 32-column strips of lm_head and writes exact logits directly into c->logits. */
static void rt_lv_lm_range(RtLvCtx *c, int64_t u0, int64_t u1) {
    if (u0 >= u1) return;
    const RtLvSpec *sp = c->sp;
    const int64_t M = sp->M, V = sp->v, d = sp->d;
    int64_t c0 = u0 * 32, c1 = u1 * 32;
    if (c1 > V) c1 = V;
    rt_lv_gemv_rows_f32(c->h, sp->lm_w, c->logits, M, V, d, c0, c1);
}

/* Pulls next [u0, u1) slab under dynamic atomic work-stealing or one static balanced slice. */
static inline bool rt_ls_next_slab(bool use_dyn, _Atomic int64_t *ctr, int64_t ch, int64_t tot,
                                   int tid, int nt, bool *st_done, int64_t *u0, int64_t *u1) {
    if (use_dyn) {
        int64_t a = atomic_fetch_add_explicit(ctr, ch, memory_order_relaxed);
        if (a >= tot) return false;
        *u0 = a; *u1 = a + ch < tot ? a + ch : tot;
        return true;
    }
    if (*st_done) return false;
    *st_done = true;
    *u0 = tot * tid / nt; *u1 = tot * (tid + 1) / nt;
    return *u0 < *u1;
}

/* Shared GQA paged-attention dispatch over one KV head's gqa_ratio query heads. */
static inline void rt_lv_gqa_attn(float *q_base, const float *k_pool, const float *v_pool, const int32_t *bt,
                                  int64_t nk, int64_t kv_h, int64_t gqa_ratio, int64_t bs, int64_t hd,
                                  int64_t k_limit, float scale, const double *cr, const double *sr,
                                  float *att_acc, double *att_f64, float *att_base) {
    for (int64_t g = 0; g < gqa_ratio; ++g) rt_lv_rope_head(q_base + g * hd, cr, sr, hd);
    int64_t g = 0;
#if defined(__AVX512F__)
    if (hd == 32) {
        for (; g + 2 <= gqa_ratio; g += 2)
            rt_paged_attn_gqa2_d32_avx512(q_base + g * 32, k_pool, v_pool, bt, nk, kv_h, bs, k_limit, scale, att_base + g * 32);
    } else if (hd == 64) {
        for (; g + 4 <= gqa_ratio; g += 4)
            rt_paged_attn_gqa4_d64_avx512(q_base + g * 64, k_pool, v_pool, bt, nk, kv_h, bs, k_limit, scale, att_base + g * 64);
    } else if (hd == 128) {
        for (; g + 4 <= gqa_ratio; g += 4)
            rt_paged_attn_gqa4_d128_avx512(q_base + g * 128, k_pool, v_pool, bt, nk, kv_h, bs, k_limit, scale, att_base + g * 128);
    }
#endif
    for (; g < gqa_ratio; ++g)
        rt_paged_attn_head(q_base + g * hd, k_pool, v_pool, bt, nk, kv_h, bs, hd, k_limit, scale,
                           att_acc, att_f64, att_base + g * hd);
}

/* Persistent body of M-token FP32 Llama verification sharing caller's barrier & generation counter. */
static void rt_lv_worker_body(RtLvCtx *c, int tid, int nt, uint32_t *gen) {
    const RtLvSpec *sp = c->sp;
    const int64_t M = sp->M, d = sp->d, ff = sp->ff, nh = sp->nh, nk = sp->nk, hd = sp->hd, bs = sp->bs;
    const int64_t gqa_ratio = nh / nk;
    W7LvSched sc;
    (void)w7cf_lv_worker_sched(d, sp->kw, ff, sp->v, nt, 0, (uint8_t *)&sc, sizeof(sc));
    const int64_t uq = sc.uq, uk = sc.uk, qkv_tot = sc.qkv_tot, uff = sc.uff, ulm = sc.ulm;
    const bool use_dyn = sc.use_dyn != 0;
    const int64_t ch_qkv = sc.ch_qkv, ch_o = sc.ch_o, ch_mlp = sc.ch_mlp, ch_lm = sc.ch_lm;
    const size_t kv_stride = (size_t)bs * (size_t)hd;
    float stack_acc[RT_LV_ATTN_STACK_CAP];
    float *att_acc = c->attn_scratch ? (c->attn_scratch + (size_t)tid * (size_t)hd) : stack_acc;
    double *att_f64 = c->attn_scratch_f64 ? (c->attn_scratch_f64 + (size_t)tid * (size_t)hd) : NULL;

    for (int64_t r = tid; r < M; r += nt) {
        memcpy(c->x + r * d, sp->emb + (int64_t)sp->toks[r] * d, (size_t)d * sizeof(float));
        rt_lv_rmsnorm_row(c->x + r * d, sp->layers[0].norm1_w, c->h + r * d, d, sp->invd, sp->eps);
    }
    if (use_dyn && tid == 0) atomic_store_explicit(&c->dyn_qkv, 0, memory_order_relaxed);
    rt_lv_bar_wait(&c->bar, nt, gen);

    for (int li = 0; li < sp->n_layers; ++li) {
        const RtLvLayer *L = &sp->layers[li];
        int64_t u0 = 0, u1 = 0;
        bool st_done = false;
        if (use_dyn) {
            while (rt_ls_next_slab(true, &c->dyn_qkv, ch_qkv, qkv_tot, tid, nt, &st_done, &u0, &u1))
                rt_lv_qkv_range(c, L, uq, uk, u0, u1);
            if (tid == 0) atomic_store_explicit(&c->dyn_o, 0, memory_order_relaxed);
        } else {
            int64_t q0 = (uq * tid / nt) * 16, q1 = (uq * (tid + 1) / nt) * 16;
            if (q1 > d) q1 = d;
            if (q0 < q1) rt_lv_gemv_rows_f32(c->h, L->wq, c->q, M, d, d, q0, q1);
            int64_t k0 = (uk * tid / nt) * 16, k1 = (uk * (tid + 1) / nt) * 16;
            if (k1 > sp->kw) k1 = sp->kw;
            if (k0 < k1) {
                rt_lv_gemv_rows_f32(c->h, L->wk, c->k, M, sp->kw, d, k0, k1);
                rt_lv_gemv_rows_f32(c->h, L->wv, c->v, M, sp->kw, d, k0, k1);
            }
        }
        rt_lv_bar_wait(&c->bar, nt, gen);

        for (int64_t kv_h = tid; kv_h < nk; kv_h += nt) {
            for (int64_t r = 0; r < M; ++r) {
                int64_t pos = (int64_t)sp->poss[r];
                float *kh = c->k + r * sp->kw + kv_h * hd;
                rt_lv_rope_head(kh, sp->cos_tab + pos * hd, sp->sin_tab + pos * hd, hd);
                size_t soff = (size_t)sp->slots[2 * r] * (size_t)nk * kv_stride +
                              (size_t)sp->slots[2 * r + 1] * (size_t)hd;
                memcpy(L->k_pool + soff + (size_t)kv_h * kv_stride, kh, (size_t)hd * sizeof(float));
                memcpy(L->v_pool + soff + (size_t)kv_h * kv_stride,
                       c->v + r * sp->kw + kv_h * hd, (size_t)hd * sizeof(float));
            }
        }
        rt_lv_bar_wait(&c->bar, nt, gen);

        int64_t attn_tot = M * nk;
        for (int64_t w = tid; w < attn_tot; w += nt) {
            int64_t r = w / nk, kv_h = w % nk, pos = (int64_t)sp->poss[r], qh0 = kv_h * gqa_ratio;
            rt_lv_gqa_attn(c->q + r * d + qh0 * hd, L->k_pool, L->v_pool, sp->bt, nk, kv_h, gqa_ratio, bs, hd,
                           pos + 1, sp->attn_scale, sp->cos_tab + pos * hd, sp->sin_tab + pos * hd,
                           att_acc, att_f64, c->att + r * d + qh0 * hd);
        }
        rt_lv_bar_wait(&c->bar, nt, gen);

        st_done = false;
        while (rt_ls_next_slab(use_dyn, &c->dyn_o, ch_o, uq, tid, nt, &st_done, &u0, &u1))
            rt_lv_proj_add_range(c->att, L->wo, c->x, c->r, M, d, d, u0, u1);
        if (use_dyn && tid == 0) atomic_store_explicit(&c->dyn_mlp, 0, memory_order_relaxed);
        rt_lv_bar_wait(&c->bar, nt, gen);

        for (int64_t r = tid; r < M; r += nt)
            rt_lv_rmsnorm_row(c->r + r * d, L->norm2_w, c->h + r * d, d, sp->invd, sp->eps);
        rt_lv_bar_wait(&c->bar, nt, gen);

        st_done = false;
        while (rt_ls_next_slab(use_dyn, &c->dyn_mlp, ch_mlp, uff, tid, nt, &st_done, &u0, &u1))
            rt_lv_swiglu_range(c, L, u0, u1);
        if (use_dyn && tid == 0) atomic_store_explicit(&c->dyn_down, 0, memory_order_relaxed);
        rt_lv_bar_wait(&c->bar, nt, gen);

        st_done = false;
        while (rt_ls_next_slab(use_dyn, &c->dyn_down, ch_o, uq, tid, nt, &st_done, &u0, &u1))
            rt_lv_proj_add_range(c->mlp, L->wd, c->r, c->x, M, d, ff, u0, u1);
        if (use_dyn && tid == 0) {
            if (li + 1 < sp->n_layers) atomic_store_explicit(&c->dyn_qkv, 0, memory_order_relaxed);
            else atomic_store_explicit(&c->dyn_lm, 0, memory_order_relaxed);
        }
        rt_lv_bar_wait(&c->bar, nt, gen);

        const float *nw = li + 1 < sp->n_layers ? sp->layers[li + 1].norm1_w : sp->final_norm_w;
        for (int64_t r = tid; r < M; r += nt)
            rt_lv_rmsnorm_row(c->x + r * d, nw, c->h + r * d, d, sp->invd, sp->eps);
        rt_lv_bar_wait(&c->bar, nt, gen);
    }

    int64_t u0 = 0, u1 = 0;
    bool st_done = false;
    while (rt_ls_next_slab(use_dyn, &c->dyn_lm, ch_lm, ulm, tid, nt, &st_done, &u0, &u1))
        rt_lv_lm_range(c, u0, u1);
}

/* Standalone pool entry for CPU_LLAMA_VERIFY_F32. */
static void rt_lv_worker(void *arg, int tid, int nt) {
    uint32_t gen = 0u;
    rt_lv_worker_body((RtLvCtx *)arg, tid, nt, &gen);
}

/* Validates a host f32/f64 weight slot referenced by handle in desc_i64. */
static const RtSlot *rt_lv_slot(RtState *st, int64_t h_i64, RtDtype dt, int64_t numel) {
    if (h_i64 <= 0) return NULL;
    const RtSlot *s = rt_lookup_handle(st, (uint64_t)h_i64);
    if (!s || s->is_cuda || s->is_mmap || s->is_kv_pool || s->dtype != dt || s->numel != numel || !s->host_ptr)
        return NULL;
    return s;
}

/* Validates a host f32 KV pool pair (k_h, v_h) matching (nk, bs, hd) and returns min num_blocks. */
static bool rt_lv_kv_pair(RtState *st, int64_t kh, int64_t vh, int64_t nk, int64_t bs, int64_t hd,
                          float **kp_out, float **vp_out, int64_t *nblk_out) {
    const RtSlot *kp = rt_lookup_handle(st, (uint64_t)kh), *vp = rt_lookup_handle(st, (uint64_t)vh);
    if (!kp || !vp || kp->is_cuda || vp->is_cuda || !kp->is_kv_pool || !vp->is_kv_pool ||
        kp->dtype != DT_F32 || vp->dtype != DT_F32 || !kp->host_ptr || !vp->host_ptr ||
        kp->kv_meta.n_kv_heads != nk || vp->kv_meta.n_kv_heads != nk ||
        kp->kv_meta.block_size != bs || vp->kv_meta.block_size != bs ||
        kp->kv_meta.head_dim != hd || vp->kv_meta.head_dim != hd ||
        kp->kv_meta.num_blocks < 1 || vp->kv_meta.num_blocks != kp->kv_meta.num_blocks)
        return false;
    if (kp_out) *kp_out = (float *)kp->host_ptr;
    if (vp_out) *vp_out = (float *)vp->host_ptr;
    if (nblk_out) *nblk_out = kp->kv_meta.num_blocks;
    return true;
}

/* True when w carries a resident CPU_WPACK other than f32. Plain GEMM then runs that pack (bf16 at every
 * M), while CPU_LLAMA_VERIFY_F32 always reads the raw f32 rows; f32 packs leave M = 1 GEMV untouched. */
static bool rt_lv_nonf32_pack(RtState *st, const RtSlot *w, int64_t n, int64_t k) {
    int fmt = 0;
    return rt_wpack_lookup(st, w, 0, n, k, NULL, &fmt) != NULL && fmt != RT_WPACK_F32;
}

/* Resolves & validates one target FP32 layer + KV pair (returns 0 ok, 1 BAD_HANDLE, 2 WPACK_ACTIVE). */
static int rt_lv_resolve_target_layer(RtState *st, const int64_t *ld, const int64_t *kv2,
                                      int64_t d, int64_t ff, int64_t kw, int64_t dd, int64_t kwd, int64_t ffd,
                                      int64_t nk, int64_t bs, int64_t hd, bool strict,
                                      RtLvLayer *L_out, int64_t *min_blocks) {
    const RtSlot *n1 = rt_lv_slot(st, ld[0], DT_F32, d), *wq = rt_lv_slot(st, ld[1], DT_F32, dd);
    const RtSlot *wk = rt_lv_slot(st, ld[2], DT_F32, kwd), *wv = rt_lv_slot(st, ld[3], DT_F32, kwd);
    const RtSlot *wo = rt_lv_slot(st, ld[4], DT_F32, dd), *n2 = rt_lv_slot(st, ld[5], DT_F32, d);
    const RtSlot *wg = rt_lv_slot(st, ld[6], DT_F32, ffd), *wu = rt_lv_slot(st, ld[7], DT_F32, ffd);
    const RtSlot *wd = rt_lv_slot(st, ld[8], DT_F32, ffd);
    float *kp = NULL, *vp = NULL;
    int64_t nb = 0;
    if (!n1 || !wq || !wk || !wv || !wo || !n2 || !wg || !wu || !wd ||
        !rt_lv_kv_pair(st, kv2[0], kv2[1], nk, bs, hd, &kp, &vp, &nb))
        return 1;
    if (strict && (rt_lv_nonf32_pack(st, wq, d, d) || rt_lv_nonf32_pack(st, wk, kw, d) ||
                   rt_lv_nonf32_pack(st, wv, kw, d) || rt_lv_nonf32_pack(st, wo, d, d) ||
                   rt_lv_nonf32_pack(st, wg, ff, d) || rt_lv_nonf32_pack(st, wu, ff, d) ||
                   rt_lv_nonf32_pack(st, wd, d, ff)))
        return 2;
    if (L_out) {
        L_out->norm1_w = (const float *)n1->host_ptr;
        L_out->norm2_w = (const float *)n2->host_ptr;
        L_out->wq = (const float *)wq->host_ptr;
        L_out->wk = (const float *)wk->host_ptr;
        L_out->wv = (const float *)wv->host_ptr;
        L_out->wo = (const float *)wo->host_ptr;
        L_out->wg = (const float *)wg->host_ptr;
        L_out->wu = (const float *)wu->host_ptr;
        L_out->wd = (const float *)wd->host_ptr;
        L_out->k_pool = kp;
        L_out->v_pool = vp;
        L_out->num_blocks = nb;
    }
    if (min_blocks && nb < *min_blocks) *min_blocks = nb;
    return 0;
}

/* CPU_LLAMA_VERIFY_F32 desc_i64 meta_i32 kv_i64 M: runs M-token causal FP32 Llama verification in one
 * persistent pool launch and returns f32 [2*M] probes [-argmax_r, sum_r] with exact lowest-index argmax
 * and finite-check logit sum parity against M x M=1 sequential steps. */
static bool rt_op_llama_verify_f32(RtState *st, const RtSlot *desc_s, const RtSlot *meta_s,
                                   const RtSlot *kv_s, int64_t M, bool strict, uint64_t *out_h,
                                   char *errcode, char *errbuf, size_t errsz) {
    if (st->is_cuda) return rt_op_err(errcode, errbuf, errsz, "UNSUPPORTED_BACKEND", "CPU_LLAMA_VERIFY_F32 is CPU-only");
    if (!desc_s || !meta_s || !kv_s || desc_s->is_cuda || meta_s->is_cuda || kv_s->is_cuda ||
        desc_s->dtype != DT_I64 || meta_s->dtype != DT_I32 || kv_s->dtype != DT_I64 ||
        !desc_s->host_ptr || !meta_s->host_ptr || !kv_s->host_ptr || M < 1 || M > RT_LV_MAX_M)
        return rt_op_err(errcode, errbuf, errsz, "BAD_ARGS", "invalid CPU_LLAMA_VERIFY_F32 inputs");
    W7LvGeom g;
    int64_t ge = w7cf_lv_validate_geom((const uint8_t *)desc_s->host_ptr, (int64_t)desc_s->nbytes,
                                       desc_s->numel, meta_s->numel, kv_s->numel, M, (uint8_t *)&g, sizeof(g));
    if (ge != 0)
        return rt_op_err(errcode, errbuf, errsz, ge == 4 ? "BAD_ARGS" : "BAD_SHAPE",
                         "invalid CPU_LLAMA_VERIFY_F32 geometry or metadata");
    const int64_t *D = (const int64_t *)desc_s->host_ptr;
    RtLvSpec *sp = (RtLvSpec *)malloc(sizeof(*sp));
    if (!sp) return rt_op_err(errcode, errbuf, errsz, "OOM", "CPU_LLAMA_VERIFY_F32 spec");
    uint32_t eps_u = (uint32_t)g.eps_u32, sc_u = (uint32_t)g.sc_u32;
    sp->n_layers = (int)g.nl;
    sp->M = M;
    sp->d = g.d;
    sp->ff = g.ff;
    sp->nh = g.nh;
    sp->nk = g.nk;
    sp->hd = g.hd;
    sp->kw = g.kw;
    sp->v = g.v;
    sp->n_pos = g.n_pos;
    sp->width = g.width;
    sp->bs = g.bs;
    sp->invd = 1.0f / (float)g.d;
    memcpy(&sp->eps, &eps_u, 4);
    memcpy(&sp->attn_scale, &sc_u, 4);

    const RtSlot *semb = rt_lv_slot(st, D[12], DT_F32, g.vd), *sfn = rt_lv_slot(st, D[13], DT_F32, g.d);
    const RtSlot *slm = rt_lv_slot(st, D[14], DT_F32, g.vd);
    const RtSlot *scos = rt_lv_slot(st, D[15], DT_F64, g.np_hd), *ssin = rt_lv_slot(st, D[16], DT_F64, g.np_hd);
    if (!semb || !sfn || !slm || !scos || !ssin) {
        free(sp);
        return rt_op_err(errcode, errbuf, errsz, "BAD_HANDLE", "invalid model handle in CPU_LLAMA_VERIFY_F32");
    }
    if (strict && rt_lv_nonf32_pack(st, slm, g.v, g.d)) {
        free(sp);
        return rt_op_err(errcode, errbuf, errsz, "WPACK_ACTIVE", "CPU_LLAMA_VERIFY_F32 strict: non-f32 lm_head pack");
    }
    sp->emb = (const float *)semb->host_ptr;
    sp->final_norm_w = (const float *)sfn->host_ptr;
    sp->lm_w = (const float *)slm->host_ptr;
    sp->cos_tab = (const double *)scos->host_ptr;
    sp->sin_tab = (const double *)ssin->host_ptr;

    const int64_t *kv_hs = (const int64_t *)kv_s->host_ptr;
    uint64_t kv_ht[4096];
    int64_t ke = w7cf_lv_check_kv_handles((const uint8_t *)kv_hs, (int64_t)kv_s->nbytes, g.nl,
                                          (const uint8_t *)kv_hs, 0, 0, (uint8_t *)kv_ht, sizeof(kv_ht));
    if (ke != 0) {
        free(sp);
        return rt_op_err(errcode, errbuf, errsz, ke == 1 ? "BAD_HANDLE" : "BAD_ARGS", "bad or duplicate KV pool");
    }
    int64_t min_blocks = INT64_MAX;
    for (int li = 0; li < g.nl; ++li) {
        int lr = rt_lv_resolve_target_layer(st, D + 17 + 9 * li, kv_hs + 2 * li, g.d, g.ff, g.kw,
                                            g.dd, g.kwd, g.ffd, g.nk, g.bs, g.hd, strict, &sp->layers[li], &min_blocks);
        if (lr != 0) {
            free(sp);
            return rt_op_err(errcode, errbuf, errsz, lr == 2 ? "WPACK_ACTIVE" : "BAD_HANDLE",
                             lr == 2 ? "CPU_LLAMA_VERIFY_F32 strict: non-f32 weight pack"
                                     : "invalid layer/KV handle in CPU_LLAMA_VERIFY_F32");
        }
    }

    const int32_t *m = (const int32_t *)meta_s->host_ptr;
    sp->toks = m; sp->poss = m + M; sp->slots = m + 2 * M; sp->bt = m + 4 * M;
    if (w7cf_lv_validate_meta((const uint8_t *)m, (int64_t)meta_s->nbytes, M, g.v, g.n_pos, g.width, g.bs) != 0 ||
        !rt_lv_check_writable_bt(sp->bt, g.width, g.bs, (int64_t)sp->poss[0], (int64_t)sp->poss[0] + M, min_blocks)) {
        free(sp);
        return rt_op_err(errcode, errbuf, errsz, "BAD_ARGS", "CPU_LLAMA_VERIFY_F32 metadata or block out of range");
    }

    rt_pool_init(&st->pool);
    W7LvWsPlan ws_pl;
    if (!w7cf_lv_plan_workspace(M, g.d, g.kw, g.ff, g.v, g.hd, st->pool.nthreads, (int64_t)RT_MAX_SLOT_BYTES,
                                (uint8_t *)&ws_pl, sizeof(ws_pl))) {
        free(sp);
        return rt_op_err(errcode, errbuf, errsz, "OVERFLOW", "CPU_LLAMA_VERIFY_F32 workspace overflow");
    }

    int out_slot = rt_alloc_slot_ex(st, DT_F32, 2 * M, false, out_h, errbuf, errsz);
    if (out_slot < 0) { free(sp); return rt_op_err(errcode, NULL, 0, "OOM", ""); }

    void *ws = NULL;
    if (posix_memalign(&ws, 64, (size_t)ws_pl.tot) != 0 || !ws) {
        rt_free_slot_idx(st, out_slot); *out_h = 0; free(sp);
        return rt_op_err(errcode, errbuf, errsz, "OOM", "CPU_LLAMA_VERIFY_F32 workspace");
    }
    uint8_t *p = (uint8_t *)ws;
    RtLvCtx ctx;
    memset(&ctx, 0, sizeof(ctx));
    ctx.sp = sp;
    ctx.x = (float *)(void *)p; p += ws_pl.sz_md;
    ctx.h = (float *)(void *)p; p += ws_pl.sz_md;
    ctx.r = (float *)(void *)p; p += ws_pl.sz_md;
    ctx.q = (float *)(void *)p; p += ws_pl.sz_md;
    ctx.att = (float *)(void *)p; p += ws_pl.sz_md;
    ctx.k = (float *)(void *)p; p += ws_pl.sz_mk;
    ctx.v = (float *)(void *)p; p += ws_pl.sz_mk;
    ctx.mlp = (float *)(void *)p; p += ws_pl.sz_mf;
    ctx.logits = (float *)(void *)p; p += ws_pl.sz_lg;
    if (ws_pl.sz_as) { ctx.attn_scratch = (float *)(void *)p; p += ws_pl.sz_as; }
    if (ws_pl.sz_af) { ctx.attn_scratch_f64 = (double *)(void *)p; p += ws_pl.sz_af; }
    atomic_init(&ctx.bar.arrived, 0);
    atomic_init(&ctx.bar.gen, 0u);
    atomic_init(&ctx.bar.waiters, 0u);

    rt_pool_run(&st->pool, (int)ws_pl.nt, rt_lv_worker, &ctx);

    float *out = (float *)st->slots[out_slot].host_ptr;
    for (int64_t r = 0; r < M; ++r) {
        float bv = -FLT_MAX, lsum = 0.0f;
        int64_t bi = -1;
        bool bad = false;
        rt_qd_exact_f32_probe(ctx.logits + r * g.v, g.v, &bv, &bi, &lsum, &bad);
        if (bad || bi < 0 || !isfinite(lsum) || !isfinite(bv)) {
            out[2 * r] = NAN;
            out[2 * r + 1] = NAN;
        } else {
            out[2 * r] = -(float)bi;
            out[2 * r + 1] = lsum;
        }
    }
    free(ws);
    free(sp);
    return true;
}

/* ---- In-daemon single-RPC speculative decoding loop (CPU_LLAMA_SPEC_RUN) ---------------------- */

typedef struct {
    const float *norm1_w, *norm2_w;
    const uint8_t *qw_q, *qw_k, *qw_v, *qw_o, *qw_g, *qw_u, *qw_d;
    const void *sc_q, *sc_k, *sc_v, *sc_o, *sc_g, *sc_u, *sc_d;
    float *k_pool, *v_pool;
    int64_t num_blocks;
} RtLsDraftLayer;

typedef struct {
    int n_layers, mode; /* 1 = ggml_q8_0, 2 = ggml_q4_0, 3 = q4_g32 */
    int64_t d, ff, nh, nk, hd, kw, v, n_pos, width, bs;
    float invd, eps, attn_scale;
    const float *emb, *final_norm_w;
    int lm_kind; /* 0 = fp32, 1 = q8_0, 2 = f16 */
    const float *lm_fp, *lm_sc;
    const uint8_t *lm_qw;
    const uint16_t *lm_f16;
    const double *cos_tab, *sin_tab;
    const int32_t *bt;
    RtLsDraftLayer layers[RT_LV_MAX_LAYERS];
} RtLsDraftSpec;

typedef struct {
    const RtLsDraftSpec *ds;
    RtQdTier tier;
    int64_t tok, pos;
    float *x, *h, *r, *q, *k, *v, *att, *mlp, *u_buf;
    int8_t *qa_d, *qa_ff;
    float *da_d, *da_ff;
    int32_t *corr_d, *corr_ff;
    float *attn_scratch;
    double *attn_scratch_f64;
    float best_val[RT_POOL_MAX_THREADS];
    int64_t best_idx[RT_POOL_MAX_THREADS];
    double sum[RT_POOL_MAX_THREADS];
    bool nonfinite[RT_POOL_MAX_THREADS];
    bool bad;
    bool skip_lm;
    RtLvBar bar;
    _Alignas(64) _Atomic int64_t dyn_qkv, dyn_o, dyn_mlp, dyn_down, dyn_lm;
    _Alignas(64) _Atomic bool q_bad, q_bad_attn, q_bad_norm2, q_bad_mlp;
} RtLsDraftCtx;

/* Quantized M=1 projection slice helper for CPU_LLAMA_SPEC_RUN draft worker (q4_g32 / ggml_q8_0 / ggml_q4_0). */
static inline void rt_ls_proj_pair(RtQdTier tier, int mode, const float *in_f32, const int8_t *qa,
                                   const float *da, const int32_t *corr, const uint8_t *qw, const void *sc,
                                   int64_t n, int64_t k, int64_t u, float *out32, bool pf_next) {
    int64_t c0 = u * 32, nc = n - c0 < 32 ? n - c0 : 32;
    if (mode == 3) {
#if defined(__AVX512F__)
        RtQgemmTask qt;
        memset(&qt, 0, sizeof(qt));
        qt.a = in_f32; qt.qw = qw + c0 * (k / 2); qt.sw = (const float *)sc + c0 * (k / 32);
        qt.out = out32; qt.mode = RT_QUANT_Q4_G32; qt.impl = RT_QGEMM_IMPL_AVX512;
        qt.m = 1; qt.n = nc; qt.k = k; qt.a_k_stride = k; qt.group_size = 32;
        rt_qgemm_q4_g32_m1_avx512(&qt, 0, nc);
#else
        (void)in_f32; (void)qw; (void)sc; (void)out32; (void)nc; (void)k;
#endif
        return;
    }
    RtQdFmt f = mode == 1 ? RT_QD_Q8_0 : RT_QD_Q4_0;
    int64_t nb = k / RT_QD_QK;
#if RT_QD_HAVE_VNNI512
    if (tier == RT_QD_TIER_VNNI512) {
        const int64_t pb = rt_qd_panel_block_bytes(f);
        rt_qd_gemv2_vnni_ex(f, qa, da, corr, qw + u * nb * 2 * pb, (const uint16_t *)sc + u * nb * 2 * RT_QD_NR,
                            nb, out32, pf_next);
        return;
    }
#endif
    (void)pf_next;
    rt_qd_tile(tier, f, qa, k, da, corr, qw, (const uint16_t *)sc, nb, 2 * u, 1, out32);
}

/* Quantizes a 32-element f32 block for ggml draft mode (no-op for q4_g32). */
static inline bool rt_ls_rmsnorm_prep(int mode, const float *x, const float *w, float *h, int64_t d,
                                      float invd, float eps, int8_t *qa, float *da, int32_t *corr, RtQdTier tier) {
    rt_lv_rmsnorm_row(x, w, h, d, invd, eps);
    if (mode == 3) return true;
    return rt_qd_quant_row(h, d / RT_QD_QK, mode == 1 ? 128 : 8, qa, da, corr, tier);
}

#if defined(__AVX512VNNI__) && defined(__AVX512BW__) && defined(__AVX512F__)
/* Quantizes f32 activation a[0..k-1] (k % 32 == 0) into pre-split even/odd int8 groups for
 * AVX-512 VNNI Q4_G32 draft projections (4 groups = 128 MACs per single vpdpbusd pair).
 * Returns false on non-finite activations so the caller falls back to the FP32 presplit path. */
static inline bool rt_ls_q4g32_quant_a_vnni(const float *a, int64_t k,
                                            int8_t *qa_e, int8_t *qa_o, float *da, int32_t *gsum8) {
    const int64_t ng = k / 32;
    const __m512i pe = _mm512_setr_epi32(0, 2, 4, 6, 8, 10, 12, 14, 16, 18, 20, 22, 24, 26, 28, 30);
    const __m512i po = _mm512_setr_epi32(1, 3, 5, 7, 9, 11, 13, 15, 17, 19, 21, 23, 25, 27, 29, 31);
    const __m512i vabs_i = _mm512_set1_epi32(0x7FFFFFFF);
    const __m512i inf_bits = _mm512_set1_epi32(0x7F800000);
    const __m512i vneg127 = _mm512_set1_epi32(-127), vpos127 = _mm512_set1_epi32(127);
    for (int64_t g = 0; g < ng; ++g) {
        __m512 a0 = _mm512_loadu_ps(a + g * 32), a1 = _mm512_loadu_ps(a + g * 32 + 16);
        __m512i mi0 = _mm512_and_si512(_mm512_castps_si512(a0), vabs_i);
        __m512i mi1 = _mm512_and_si512(_mm512_castps_si512(a1), vabs_i);
        /* Check both halves before max_ps: x86 vmaxps(NaN, finite) drops NaN from the 1st operand. */
        __mmask16 bad = _mm512_cmpge_epi32_mask(mi0, inf_bits) | _mm512_cmpge_epi32_mask(mi1, inf_bits);
        if (__builtin_expect(bad != 0, 0))
            return false;
        float amax = _mm512_reduce_max_ps(_mm512_max_ps(_mm512_castsi512_ps(mi0), _mm512_castsi512_ps(mi1)));
        if (amax == 0.0f) {
            da[g] = 0.0f;
            gsum8[g] = 0;
            _mm_storeu_si128((__m128i *)(void *)(qa_e + g * 16), _mm_setzero_si128());
            _mm_storeu_si128((__m128i *)(void *)(qa_o + g * 16), _mm_setzero_si128());
            continue;
        }
        /* Reject subnormal/tiny amax before dividing so 127.0f / amax cannot raise FE_OVERFLOW. */
        if (__builtin_expect(amax < 1e-36f, 0))
            return false;
        const __m128 v127 = _mm_set_ss(127.0f), vamax = _mm_set_ss(amax);
        float inv = _mm_cvtss_f32(_mm_div_round_ss(v127, vamax, _MM_FROUND_TO_NEAREST_INT | _MM_FROUND_NO_EXC));
        da[g] = _mm_cvtss_f32(_mm_mul_round_ss(vamax, _mm_set_ss(0x1.020408p-7f),
                                               _MM_FROUND_TO_NEAREST_INT | _MM_FROUND_NO_EXC));
        __m512 vinv = _mm512_set1_ps(inv);
        __m512 ae = _mm512_permutex2var_ps(a0, pe, a1);
        __m512 ao = _mm512_permutex2var_ps(a0, po, a1);
        __m512 se = _mm512_mul_round_ps(ae, vinv, _MM_FROUND_TO_NEAREST_INT | _MM_FROUND_NO_EXC);
        __m512 so = _mm512_mul_round_ps(ao, vinv, _MM_FROUND_TO_NEAREST_INT | _MM_FROUND_NO_EXC);
        __m512i qe = _mm512_cvt_roundps_epi32(se, _MM_FROUND_TO_NEAREST_INT | _MM_FROUND_NO_EXC);
        __m512i qo = _mm512_cvt_roundps_epi32(so, _MM_FROUND_TO_NEAREST_INT | _MM_FROUND_NO_EXC);
        qe = _mm512_min_epi32(_mm512_max_epi32(qe, vneg127), vpos127);
        qo = _mm512_min_epi32(_mm512_max_epi32(qo, vneg127), vpos127);
        gsum8[g] = 8 * _mm512_reduce_add_epi32(_mm512_add_epi32(qe, qo));
        _mm_storeu_si128((__m128i *)(void *)(qa_e + g * 16), _mm512_cvtsepi32_epi8(qe));
        _mm_storeu_si128((__m128i *)(void *)(qa_o + g * 16), _mm512_cvtsepi32_epi8(qo));
    }
    return true;
}

/* AVX-512 VNNI Q4_G32 x Q8 M=1 draft projection over [c0, c1) for k % 128 == 0.
 * Processes 4 groups (128 weights = 64 bytes) per single 512-bit load and 2x vpdpbusd,
 * hoisting activations/biases into registers across all output rows for k == 128. */
static inline void rt_ls_q4g32_vnni(const int8_t *qa_e, const int8_t *qa_o, const float *da,
                                    const int32_t *gsum8, const uint8_t *qw, const float *sw,
                                    float *out, int64_t k, int64_t c0, int64_t c1) {
    const int64_t ng = k / 32, hk = k / 2;
    const __m512i m0f = _mm512_set1_epi8(0x0F);
    const __m512i p4 = _mm512_setr_epi32(0, 0, 0, 0, 1, 1, 1, 1, 2, 2, 2, 2, 3, 3, 3, 3);
    int64_t n = c0;
    if (ng == 4) {
        /* k == 128 fast path: keep all quantized activations & biases hot in 4 ZMMs across all N rows! */
        const __m512i ae = _mm512_loadu_si512((const void *)qa_e);
        const __m512i ao = _mm512_loadu_si512((const void *)qa_o);
        const __m512i vb = _mm512_setr_epi32(-gsum8[0], 0, 0, 0, -gsum8[1], 0, 0, 0,
                                             -gsum8[2], 0, 0, 0, -gsum8[3], 0, 0, 0);
        const __m128 vda = _mm_loadu_ps(da);
        for (; n + 4 <= c1; n += 4) {
            const uint8_t *w0 = qw + n * 64;
            const float *s0 = sw + n * 4;
            __m512i b0 = _mm512_loadu_si512((const void *)(w0));
            __m512i b1 = _mm512_loadu_si512((const void *)(w0 + 64));
            __m512i b2 = _mm512_loadu_si512((const void *)(w0 + 128));
            __m512i b3 = _mm512_loadu_si512((const void *)(w0 + 192));
            __m512i d0 = _mm512_dpbusd_epi32(_mm512_dpbusd_epi32(vb, _mm512_and_si512(b0, m0f), ae),
                                             _mm512_and_si512(_mm512_srli_epi16(b0, 4), m0f), ao);
            __m512i d1 = _mm512_dpbusd_epi32(_mm512_dpbusd_epi32(vb, _mm512_and_si512(b1, m0f), ae),
                                             _mm512_and_si512(_mm512_srli_epi16(b1, 4), m0f), ao);
            __m512i d2 = _mm512_dpbusd_epi32(_mm512_dpbusd_epi32(vb, _mm512_and_si512(b2, m0f), ae),
                                             _mm512_and_si512(_mm512_srli_epi16(b2, 4), m0f), ao);
            __m512i d3 = _mm512_dpbusd_epi32(_mm512_dpbusd_epi32(vb, _mm512_and_si512(b3, m0f), ae),
                                             _mm512_and_si512(_mm512_srli_epi16(b3, 4), m0f), ao);
            __m512 acc0 = _mm512_mul_ps(_mm512_cvtepi32_ps(d0), _mm512_permutexvar_ps(p4, _mm512_castps128_ps512(_mm_mul_ps(_mm_loadu_ps(s0), vda))));
            __m512 acc1 = _mm512_mul_ps(_mm512_cvtepi32_ps(d1), _mm512_permutexvar_ps(p4, _mm512_castps128_ps512(_mm_mul_ps(_mm_loadu_ps(s0 + 4), vda))));
            __m512 acc2 = _mm512_mul_ps(_mm512_cvtepi32_ps(d2), _mm512_permutexvar_ps(p4, _mm512_castps128_ps512(_mm_mul_ps(_mm_loadu_ps(s0 + 8), vda))));
            __m512 acc3 = _mm512_mul_ps(_mm512_cvtepi32_ps(d3), _mm512_permutexvar_ps(p4, _mm512_castps128_ps512(_mm_mul_ps(_mm_loadu_ps(s0 + 12), vda))));
            rt_avx512_hsum4_store_ps(acc0, acc1, acc2, acc3, out + n);
        }
        for (; n < c1; ++n) {
            __m512i b0 = _mm512_loadu_si512((const void *)(qw + n * 64));
            __m512i d0 = _mm512_dpbusd_epi32(_mm512_dpbusd_epi32(vb, _mm512_and_si512(b0, m0f), ae),
                                             _mm512_and_si512(_mm512_srli_epi16(b0, 4), m0f), ao);
            __m512 sc0 = _mm512_permutexvar_ps(p4, _mm512_castps128_ps512(_mm_mul_ps(_mm_loadu_ps(sw + n * 4), vda)));
            out[n] = _mm512_reduce_add_ps(_mm512_mul_ps(_mm512_cvtepi32_ps(d0), sc0));
        }
        return;
    }
    const __m512 vz = _mm512_setzero_ps();
    for (; n + 4 <= c1; n += 4) {
        const uint8_t *w0 = qw + n * hk, *w1 = w0 + hk, *w2 = w1 + hk, *w3 = w2 + hk;
        const float *s0 = sw + n * ng, *s1 = s0 + ng, *s2 = s1 + ng, *s3 = s2 + ng;
        __m512 acc0 = vz, acc1 = vz, acc2 = vz, acc3 = vz;
        for (int64_t g = 0; g + 4 <= ng; g += 4) {
            __m512i ae = _mm512_loadu_si512((const void *)(qa_e + g * 16));
            __m512i ao = _mm512_loadu_si512((const void *)(qa_o + g * 16));
            __m512i vb = _mm512_setr_epi32(-gsum8[g], 0, 0, 0, -gsum8[g + 1], 0, 0, 0,
                                           -gsum8[g + 2], 0, 0, 0, -gsum8[g + 3], 0, 0, 0);
            __m128 vda = _mm_loadu_ps(da + g);
            __m512i b0 = _mm512_loadu_si512((const void *)(w0 + g * 16));
            __m512i d0 = _mm512_dpbusd_epi32(_mm512_dpbusd_epi32(vb, _mm512_and_si512(b0, m0f), ae),
                                             _mm512_and_si512(_mm512_srli_epi16(b0, 4), m0f), ao);
            __m512 sc0 = _mm512_permutexvar_ps(p4, _mm512_castps128_ps512(_mm_mul_ps(_mm_loadu_ps(s0 + g), vda)));
            acc0 = _mm512_fmadd_ps(_mm512_cvtepi32_ps(d0), sc0, acc0);

            __m512i b1 = _mm512_loadu_si512((const void *)(w1 + g * 16));
            __m512i d1 = _mm512_dpbusd_epi32(_mm512_dpbusd_epi32(vb, _mm512_and_si512(b1, m0f), ae),
                                             _mm512_and_si512(_mm512_srli_epi16(b1, 4), m0f), ao);
            __m512 sc1 = _mm512_permutexvar_ps(p4, _mm512_castps128_ps512(_mm_mul_ps(_mm_loadu_ps(s1 + g), vda)));
            acc1 = _mm512_fmadd_ps(_mm512_cvtepi32_ps(d1), sc1, acc1);

            __m512i b2 = _mm512_loadu_si512((const void *)(w2 + g * 16));
            __m512i d2 = _mm512_dpbusd_epi32(_mm512_dpbusd_epi32(vb, _mm512_and_si512(b2, m0f), ae),
                                             _mm512_and_si512(_mm512_srli_epi16(b2, 4), m0f), ao);
            __m512 sc2 = _mm512_permutexvar_ps(p4, _mm512_castps128_ps512(_mm_mul_ps(_mm_loadu_ps(s2 + g), vda)));
            acc2 = _mm512_fmadd_ps(_mm512_cvtepi32_ps(d2), sc2, acc2);

            __m512i b3 = _mm512_loadu_si512((const void *)(w3 + g * 16));
            __m512i d3 = _mm512_dpbusd_epi32(_mm512_dpbusd_epi32(vb, _mm512_and_si512(b3, m0f), ae),
                                             _mm512_and_si512(_mm512_srli_epi16(b3, 4), m0f), ao);
            __m512 sc3 = _mm512_permutexvar_ps(p4, _mm512_castps128_ps512(_mm_mul_ps(_mm_loadu_ps(s3 + g), vda)));
            acc3 = _mm512_fmadd_ps(_mm512_cvtepi32_ps(d3), sc3, acc3);
        }
        rt_avx512_hsum4_store_ps(acc0, acc1, acc2, acc3, out + n);
    }
    for (; n < c1; ++n) {
        const uint8_t *w0 = qw + n * hk;
        const float *s0 = sw + n * ng;
        __m512 acc0 = vz;
        for (int64_t g = 0; g + 4 <= ng; g += 4) {
            __m512i ae = _mm512_loadu_si512((const void *)(qa_e + g * 16));
            __m512i ao = _mm512_loadu_si512((const void *)(qa_o + g * 16));
            __m512i vb = _mm512_setr_epi32(-gsum8[g], 0, 0, 0, -gsum8[g + 1], 0, 0, 0,
                                           -gsum8[g + 2], 0, 0, 0, -gsum8[g + 3], 0, 0, 0);
            __m128 vda = _mm_loadu_ps(da + g);
            __m512i b0 = _mm512_loadu_si512((const void *)(w0 + g * 16));
            __m512i d0 = _mm512_dpbusd_epi32(_mm512_dpbusd_epi32(vb, _mm512_and_si512(b0, m0f), ae),
                                             _mm512_and_si512(_mm512_srli_epi16(b0, 4), m0f), ao);
            __m512 sc0 = _mm512_permutexvar_ps(p4, _mm512_castps128_ps512(_mm_mul_ps(_mm_loadu_ps(s0 + g), vda)));
            acc0 = _mm512_fmadd_ps(_mm512_cvtepi32_ps(d0), sc0, acc0);
        }
        out[n] = _mm512_reduce_add_ps(acc0);
    }
}

/* Pre-quantized M-row VNNI Q4_G32 projection: caller quantizes A once and reuses across Q/K/V and Gate/Up! */
static inline void rt_ls_q4g32_vnni_m_preq(const int8_t *qe, const int8_t *qo, const float *da,
                                           const int32_t *gs, const uint8_t *qw, const float *sw,
                                           float *out, int64_t M, int64_t N, int64_t K) {
    const int64_t ng = K / 32, hk = K / 2;
    const __m512 vz = _mm512_setzero_ps();
    const __m512i m0f = _mm512_set1_epi8(0x0F);
    const __m512i p4 = _mm512_setr_epi32(0, 0, 0, 0, 1, 1, 1, 1, 2, 2, 2, 2, 3, 3, 3, 3);
    for (int64_t n = 0; n < N; ++n) {
        const uint8_t *w0 = qw + n * hk;
        const float *s0 = sw + n * ng;
        __m512 acc[16];
        for (int64_t r = 0; r < M; ++r) acc[r] = vz;
        for (int64_t g = 0; g + 4 <= ng; g += 4) {
            __m512i wb = _mm512_loadu_si512((const void *)(w0 + g * 16));
            __m512i lo = _mm512_and_si512(wb, m0f);
            __m512i hi = _mm512_and_si512(_mm512_srli_epi16(wb, 4), m0f);
            __m128 vs = _mm_loadu_ps(s0 + g);
            for (int64_t r = 0; r < M; ++r) {
                const int32_t *gr = gs + r * ng + g;
                __m512i vb = _mm512_setr_epi32(-gr[0], 0, 0, 0, -gr[1], 0, 0, 0,
                                               -gr[2], 0, 0, 0, -gr[3], 0, 0, 0);
                __m512i ae = _mm512_loadu_si512((const void *)(qe + r * hk + g * 16));
                __m512i ao = _mm512_loadu_si512((const void *)(qo + r * hk + g * 16));
                __m512i d = _mm512_dpbusd_epi32(_mm512_dpbusd_epi32(vb, lo, ae), hi, ao);
                __m512 sc = _mm512_permutexvar_ps(p4, _mm512_castps128_ps512(_mm_mul_ps(vs, _mm_loadu_ps(da + r * ng + g))));
                acc[r] = _mm512_fmadd_ps(_mm512_cvtepi32_ps(d), sc, acc[r]);
            }
        }
        int64_t r = 0;
        for (; r + 4 <= M; r += 4) {
            float tmp4[4];
            rt_avx512_hsum4_store_ps(acc[r], acc[r + 1], acc[r + 2], acc[r + 3], tmp4);
            out[(r + 0) * N + n] = tmp4[0]; out[(r + 1) * N + n] = tmp4[1];
            out[(r + 2) * N + n] = tmp4[2]; out[(r + 3) * N + n] = tmp4[3];
        }
        for (; r < M; ++r) out[r * N + n] = _mm512_reduce_add_ps(acc[r]);
    }
}

static inline bool rt_ls_q4g32_quant_m_vnni(const float *a, int64_t M, int64_t K,
                                            int8_t *qe, int8_t *qo, float *da, int32_t *gs) {
    if (M < 1 || M > 16 || K <= 0 || K > 512 || (K % 128) != 0) return false;
    const int64_t ng = K / 32, hk = K / 2;
    for (int64_t r = 0; r < M; ++r)
        if (!rt_ls_q4g32_quant_a_vnni(a + r * K, K, qe + r * hk, qo + r * hk, da + r * ng, gs + r * ng))
            return false;
    return true;
}

static inline bool rt_ls_q4g32_vnni_m(const float *a, const uint8_t *qw, const float *sw,
                                      float *out, int64_t M, int64_t N, int64_t K) {
    _Alignas(64) int8_t qe[16 * 256], qo[16 * 256];
    _Alignas(64) float da[16 * 16];
    _Alignas(64) int32_t gs[16 * 16];
    if (!rt_ls_q4g32_quant_m_vnni(a, M, K, qe, qo, da, gs)) return false;
    rt_ls_q4g32_vnni_m_preq(qe, qo, da, gs, qw, sw, out, M, N, K);
    return true;
}
#endif

/* Pre-splits f32 activation a[0..k-1] into 16-even / 16-odd per 32-element group for q4_g32 reuse. */
static inline void rt_ls_q4g32_split_a(const float *a, float *as, int64_t k) {
#if defined(__AVX512F__)
    const __m512i pe = _mm512_setr_epi32(0, 2, 4, 6, 8, 10, 12, 14, 16, 18, 20, 22, 24, 26, 28, 30);
    const __m512i po = _mm512_setr_epi32(1, 3, 5, 7, 9, 11, 13, 15, 17, 19, 21, 23, 25, 27, 29, 31);
    for (int64_t g = 0; g < k / 32; ++g) {
        __m512 a0 = _mm512_loadu_ps(a + g * 32), a1 = _mm512_loadu_ps(a + g * 32 + 16);
        _mm512_storeu_ps(as + g * 32, _mm512_permutex2var_ps(a0, pe, a1));
        _mm512_storeu_ps(as + g * 32 + 16, _mm512_permutex2var_ps(a0, po, a1));
    }
#else
    (void)a; (void)as; (void)k;
#endif
}

/* Fast q4_g32 M=1 over [c0, c1) using pre-split activation `as`. Uses vpsubd + vcvtdq2ps instead of
 * port-5-bottlenecked vpermps(lut) on Zen 4, keeping exact (float)(nib - 8) values. */
static inline void rt_ls_q4g32_presplit(const float *as, const uint8_t *qw, const float *sw,
                                        float *out, int64_t k, int64_t c0, int64_t c1) {
#if defined(__AVX512F__)
    const int64_t ng = k / 32, hk = k / 2;
    const __m512 vz = _mm512_setzero_ps();
    const __m512i m4 = _mm512_set1_epi32(0x0F), v8 = _mm512_set1_epi32(8);
    int64_t n = c0;
    for (; n + 4 <= c1; n += 4) {
        const uint8_t *w0 = qw + n * hk, *w1 = w0 + hk, *w2 = w1 + hk, *w3 = w2 + hk;
        const float *s0 = sw + n * ng, *s1 = s0 + ng, *s2 = s1 + ng, *s3 = s2 + ng;
        __m512 acc0 = vz, acc1 = vz, acc2 = vz, acc3 = vz;
        for (int64_t g = 0; g < ng; ++g) {
            __m512 ae = _mm512_loadu_ps(as + g * 32), ao = _mm512_loadu_ps(as + g * 32 + 16);
            __m512i b0 = _mm512_cvtepu8_epi32(_mm_loadu_si128((const __m128i *)(const void *)(w0 + g * 16)));
            __m512i b1 = _mm512_cvtepu8_epi32(_mm_loadu_si128((const __m128i *)(const void *)(w1 + g * 16)));
            __m512i b2 = _mm512_cvtepu8_epi32(_mm_loadu_si128((const __m128i *)(const void *)(w2 + g * 16)));
            __m512i b3 = _mm512_cvtepu8_epi32(_mm_loadu_si128((const __m128i *)(const void *)(w3 + g * 16)));
            __m512 d0 = _mm512_fmadd_ps(ae, _mm512_cvtepi32_ps(_mm512_sub_epi32(_mm512_and_si512(b0, m4), v8)),
                                        _mm512_mul_ps(ao, _mm512_cvtepi32_ps(_mm512_sub_epi32(_mm512_srli_epi32(b0, 4), v8))));
            __m512 d1 = _mm512_fmadd_ps(ae, _mm512_cvtepi32_ps(_mm512_sub_epi32(_mm512_and_si512(b1, m4), v8)),
                                        _mm512_mul_ps(ao, _mm512_cvtepi32_ps(_mm512_sub_epi32(_mm512_srli_epi32(b1, 4), v8))));
            __m512 d2 = _mm512_fmadd_ps(ae, _mm512_cvtepi32_ps(_mm512_sub_epi32(_mm512_and_si512(b2, m4), v8)),
                                        _mm512_mul_ps(ao, _mm512_cvtepi32_ps(_mm512_sub_epi32(_mm512_srli_epi32(b2, 4), v8))));
            __m512 d3 = _mm512_fmadd_ps(ae, _mm512_cvtepi32_ps(_mm512_sub_epi32(_mm512_and_si512(b3, m4), v8)),
                                        _mm512_mul_ps(ao, _mm512_cvtepi32_ps(_mm512_sub_epi32(_mm512_srli_epi32(b3, 4), v8))));
            acc0 = _mm512_fmadd_ps(_mm512_set1_ps(s0[g]), d0, acc0);
            acc1 = _mm512_fmadd_ps(_mm512_set1_ps(s1[g]), d1, acc1);
            acc2 = _mm512_fmadd_ps(_mm512_set1_ps(s2[g]), d2, acc2);
            acc3 = _mm512_fmadd_ps(_mm512_set1_ps(s3[g]), d3, acc3);
        }
        rt_avx512_hsum4_store_ps(acc0, acc1, acc2, acc3, out + n);
    }
    for (; n < c1; ++n) {
        const uint8_t *w0 = qw + n * hk;
        const float *s0 = sw + n * ng;
        __m512 acc0 = vz;
        for (int64_t g = 0; g < ng; ++g) {
            __m512 ae = _mm512_loadu_ps(as + g * 32), ao = _mm512_loadu_ps(as + g * 32 + 16);
            __m512i b0 = _mm512_cvtepu8_epi32(_mm_loadu_si128((const __m128i *)(const void *)(w0 + g * 16)));
            __m512 d0 = _mm512_fmadd_ps(ae, _mm512_cvtepi32_ps(_mm512_sub_epi32(_mm512_and_si512(b0, m4), v8)),
                                        _mm512_mul_ps(ao, _mm512_cvtepi32_ps(_mm512_sub_epi32(_mm512_srli_epi32(b0, 4), v8))));
            acc0 = _mm512_fmadd_ps(_mm512_set1_ps(s0[g]), d0, acc0);
        }
        out[n] = _mm512_reduce_add_ps(acc0);
    }
#else
    (void)as; (void)qw; (void)sw; (void)out; (void)k; (void)c0; (void)c1;
#endif
}

#if defined(__AVX512F__)
/* Batched M-row q4_g32 prefill (skip_lm = true) for compact single-thread models (reads weights ONCE). */
static void rt_ls_draft_prefill_q4_m(RtLsDraftCtx *c, const int32_t *pref, int64_t d_base, int64_t M) {
    const RtLsDraftSpec *ds = c->ds;
    const int64_t d = ds->d, ff = ds->ff, nh = ds->nh, nk = ds->nk, hd = ds->hd, bs = ds->bs;
    const int64_t gqa_ratio = nh / nk;
    const size_t kv_stride = (size_t)bs * (size_t)hd;
    float stack_acc[RT_LV_ATTN_STACK_CAP];
    float *att_acc = c->attn_scratch ? c->attn_scratch : stack_acc;
    double *att_f64 = c->attn_scratch_f64;
    for (int64_t r = 0; r < M; ++r) {
        memcpy(c->x + r * d, ds->emb + (int64_t)pref[r] * d, (size_t)d * sizeof(float));
        rt_lv_rmsnorm_row(c->x + r * d, ds->layers[0].norm1_w, c->h + r * d, d, ds->invd, ds->eps);
    }
    for (int li = 0; li < ds->n_layers; ++li) {
        const RtLsDraftLayer *L = &ds->layers[li];
        RtQgemmTask qt;
        memset(&qt, 0, sizeof(qt));
        qt.mode = RT_QUANT_Q4_G32; qt.impl = RT_QGEMM_IMPL_AVX512; qt.m = M; qt.group_size = 32;
        qt.a = c->h; qt.k = d; qt.a_k_stride = d;
#if defined(__AVX512VNNI__) && defined(__AVX512BW__) && defined(__AVX512F__)
        _Alignas(64) int8_t qe_m[16 * 256], qo_m[16 * 256];
        _Alignas(64) float da_m[16 * 16];
        _Alignas(64) int32_t gs_m[16 * 16];
        if (rt_wpack_vnni_supported() && rt_ls_q4g32_quant_m_vnni(c->h, M, d, qe_m, qo_m, da_m, gs_m)) {
            rt_ls_q4g32_vnni_m_preq(qe_m, qo_m, da_m, gs_m, L->qw_q, (const float *)L->sc_q, c->q, M, d, d);
            rt_ls_q4g32_vnni_m_preq(qe_m, qo_m, da_m, gs_m, L->qw_k, (const float *)L->sc_k, c->k, M, ds->kw, d);
            rt_ls_q4g32_vnni_m_preq(qe_m, qo_m, da_m, gs_m, L->qw_v, (const float *)L->sc_v, c->v, M, ds->kw, d);
        } else
#endif
        {
            qt.qw = L->qw_q; qt.sw = (const float *)L->sc_q; qt.out = c->q; qt.n = d;
            rt_qgemm_q4_g32_mgt1_avx512(&qt, 0, d);
            qt.qw = L->qw_k; qt.sw = (const float *)L->sc_k; qt.out = c->k; qt.n = ds->kw;
            rt_qgemm_q4_g32_mgt1_avx512(&qt, 0, ds->kw);
            qt.qw = L->qw_v; qt.sw = (const float *)L->sc_v; qt.out = c->v; qt.n = ds->kw;
            rt_qgemm_q4_g32_mgt1_avx512(&qt, 0, ds->kw);
        }
        for (int64_t r = 0; r < M; ++r) {
            int64_t pos = d_base + r;
            const double *cr = ds->cos_tab + pos * hd, *sr = ds->sin_tab + pos * hd;
            size_t soff = (size_t)ds->bt[pos / bs] * (size_t)nk * kv_stride + (size_t)(pos % bs) * (size_t)hd;
            for (int64_t kv_h = 0; kv_h < nk; ++kv_h) {
                float *kh = c->k + r * ds->kw + kv_h * hd;
                rt_lv_rope_head(kh, cr, sr, hd);
                memcpy(L->k_pool + soff + (size_t)kv_h * kv_stride, kh, (size_t)hd * sizeof(float));
                memcpy(L->v_pool + soff + (size_t)kv_h * kv_stride, c->v + r * ds->kw + kv_h * hd, (size_t)hd * sizeof(float));
            }
        }
        if (li + 1 == ds->n_layers) break; /* skip last-layer attention/MLP/lm_head (skip_lm = true)! */
        for (int64_t r = 0; r < M; ++r) {
            int64_t pos = d_base + r;
            const double *cr = ds->cos_tab + pos * hd, *sr = ds->sin_tab + pos * hd;
            for (int64_t kv_h = 0; kv_h < nk; ++kv_h) {
                int64_t qh0 = kv_h * gqa_ratio;
                rt_lv_gqa_attn(c->q + r * d + qh0 * hd, L->k_pool, L->v_pool, ds->bt, nk, kv_h, gqa_ratio, bs, hd,
                               pos + 1, ds->attn_scale, cr, sr, att_acc, att_f64, c->att + r * d + qh0 * hd);
            }
        }
#if defined(__AVX512VNNI__) && defined(__AVX512BW__) && defined(__AVX512F__)
        if (!(rt_wpack_vnni_supported() && (d % 128) == 0 && d <= 512 &&
              rt_ls_q4g32_vnni_m(c->att, L->qw_o, (const float *)L->sc_o, c->r, M, d, d)))
#endif
        {
            qt.a = c->att; qt.qw = L->qw_o; qt.sw = (const float *)L->sc_o; qt.out = c->r; qt.n = d; qt.k = d; qt.a_k_stride = d;
            rt_qgemm_q4_g32_mgt1_avx512(&qt, 0, d);
        }
        for (int64_t j = 0; j < M * d; ++j) c->r[j] = c->x[j] + c->r[j];
        for (int64_t r = 0; r < M; ++r) rt_lv_rmsnorm_row(c->r + r * d, L->norm2_w, c->h + r * d, d, ds->invd, ds->eps);
        float *u_full = c->u_buf;
#if defined(__AVX512VNNI__) && defined(__AVX512BW__) && defined(__AVX512F__)
        if (rt_wpack_vnni_supported() && rt_ls_q4g32_quant_m_vnni(c->h, M, d, qe_m, qo_m, da_m, gs_m)) {
            rt_ls_q4g32_vnni_m_preq(qe_m, qo_m, da_m, gs_m, L->qw_g, (const float *)L->sc_g, c->mlp, M, ff, d);
            rt_ls_q4g32_vnni_m_preq(qe_m, qo_m, da_m, gs_m, L->qw_u, (const float *)L->sc_u, u_full, M, ff, d);
        } else
#endif
        {
            qt.a = c->h; qt.qw = L->qw_g; qt.sw = (const float *)L->sc_g; qt.out = c->mlp; qt.n = ff; qt.k = d; qt.a_k_stride = d;
            rt_qgemm_q4_g32_mgt1_avx512(&qt, 0, ff);
            qt.qw = L->qw_u; qt.sw = (const float *)L->sc_u; qt.out = u_full;
            rt_qgemm_q4_g32_mgt1_avx512(&qt, 0, ff);
        }
        int64_t mf = M * ff, j = 0;
        for (; j + 16 <= mf; j += 16)
            _mm512_storeu_ps(c->mlp + j, _mm512_mul_ps(rt_avx512_silu_ps(_mm512_loadu_ps(c->mlp + j)), _mm512_loadu_ps(u_full + j)));
        for (; j < mf; ++j) c->mlp[j] = rt_silu_f32(c->mlp[j]) * u_full[j];
#if defined(__AVX512VNNI__) && defined(__AVX512BW__) && defined(__AVX512F__)
        if (!(rt_wpack_vnni_supported() && (ff % 128) == 0 && ff <= 512 &&
              rt_ls_q4g32_vnni_m(c->mlp, L->qw_d, (const float *)L->sc_d, c->x, M, d, ff)))
#endif
        {
            qt.a = c->mlp; qt.qw = L->qw_d; qt.sw = (const float *)L->sc_d; qt.out = c->x; qt.n = d; qt.k = ff; qt.a_k_stride = ff;
            rt_qgemm_q4_g32_mgt1_avx512(&qt, 0, d);
        }
        for (int64_t i = 0; i < M * d; ++i) c->x[i] = c->r[i] + c->x[i];
        for (int64_t r = 0; r < M; ++r) rt_lv_rmsnorm_row(c->x + r * d, ds->layers[li + 1].norm1_w, c->h + r * d, d, ds->invd, ds->eps);
    }
}
#endif

/* Full-range q4_g32 M=1 helper: uses AVX-512 VNNI Q4xQ8 for k % 128 == 0 && k <= 512 when available,
 * else runs [c0, c1) in ONE call so A is split once per range, not per 32 cols. */
static inline void rt_ls_q4g32_range(const float *a, const uint8_t *qw, const void *sc,
                                     float *out, int64_t n, int64_t k, int64_t c0, int64_t c1) {
#if defined(__AVX512F__)
    if (c0 >= c1) return;
#if defined(__AVX512VNNI__) && defined(__AVX512BW__)
    if (k <= 512 && (k % 128) == 0 && rt_wpack_vnni_supported()) {
        _Alignas(64) int8_t qe[256], qo[256];
        _Alignas(64) float da[16];
        _Alignas(64) int32_t gs[16];
        if (rt_ls_q4g32_quant_a_vnni(a, k, qe, qo, da, gs)) {
            rt_ls_q4g32_vnni(qe, qo, da, gs, qw, (const float *)sc, out, k, c0, c1);
            return;
        }
    }
#endif
    if (k <= 512) {
        _Alignas(64) float as[512];
        rt_ls_q4g32_split_a(a, as, k);
        rt_ls_q4g32_presplit(as, qw, (const float *)sc, out, k, c0, c1);
        return;
    }
    RtQgemmTask qt;
    memset(&qt, 0, sizeof(qt));
    qt.a = a; qt.qw = qw; qt.sw = (const float *)sc; qt.out = out;
    qt.mode = RT_QUANT_Q4_G32; qt.impl = RT_QGEMM_IMPL_AVX512;
    qt.m = 1; qt.n = n; qt.k = k; qt.a_k_stride = k; qt.group_size = 32;
    rt_qgemm_q4_g32_m1_avx512(&qt, c0, c1);
#else
    (void)a; (void)qw; (void)sc; (void)out; (void)n; (void)k; (void)c0; (void)c1;
#endif
}

/* Shared draft lm_head + argmax/sum reduction for both M=1 and M=2 draft bodies. */
static inline void rt_ls_draft_lm_head(RtLsDraftCtx *c, int tid, int nt, int64_t plm,
                                       int64_t ch_lm, bool lm_dyn) {
    const RtLsDraftSpec *ds = c->ds;
    const int64_t d = ds->d;
    float tmp[32], bv = -FLT_MAX;
    int64_t bi = -1, u0 = 0, u1 = 0;
    double lsum = 0.0;
    bool nf = false, st_done = false;
    while (rt_ls_next_slab(lm_dyn, &c->dyn_lm, ch_lm, plm, tid, nt, &st_done, &u0, &u1)) {
        for (int64_t u = u0; u < u1; ++u) {
            int64_t c0 = u * 32, nc = ds->v - c0 < 32 ? ds->v - c0 : 32;
            if (ds->lm_kind == 1) {
#if defined(__AVX512F__)
                rt_qgemm_q8_m1_avx512(c->h, (const int8_t *)(ds->lm_qw + c0 * d), ds->lm_sc + c0,
                                      tmp, d, 0, nc, RT_QGEMM_IMPL_AVX512);
#endif
            } else if (ds->lm_kind == 2) {
                const uint16_t *wb = ds->lm_f16 + c0 * d;
                int64_t r = 0;
#if defined(__AVX512F__)
                for (; r + 4 <= nc; r += 4) {
                    const uint16_t *r0 = wb + r * d, *r1 = r0 + d, *r2 = r1 + d, *r3 = r2 + d;
                    if (d >= 512 && r + 8 <= nc) {
                        _mm_prefetch((const char *)((uintptr_t)r3 + (uint64_t)d * 2u), _MM_HINT_T1);
                        _mm_prefetch((const char *)((uintptr_t)r3 + (uint64_t)d * 4u), _MM_HINT_T1);
                    }
                    __m512 a0 = _mm512_setzero_ps(), a1 = _mm512_setzero_ps();
                    __m512 b0 = _mm512_setzero_ps(), b1 = _mm512_setzero_ps();
                    __m512 e0 = _mm512_setzero_ps(), e1 = _mm512_setzero_ps();
                    __m512 f0 = _mm512_setzero_ps(), f1 = _mm512_setzero_ps();
                    int64_t j = 0;
                    for (; j + 32 <= d; j += 32) {
                        __m512 x0 = _mm512_loadu_ps(c->h + j), x1 = _mm512_loadu_ps(c->h + j + 16);
                        a0 = _mm512_fmadd_ps(x0, _mm512_cvtph_ps(_mm256_loadu_si256((const __m256i *)(const void *)(r0 + j))), a0);
                        a1 = _mm512_fmadd_ps(x1, _mm512_cvtph_ps(_mm256_loadu_si256((const __m256i *)(const void *)(r0 + j + 16))), a1);
                        b0 = _mm512_fmadd_ps(x0, _mm512_cvtph_ps(_mm256_loadu_si256((const __m256i *)(const void *)(r1 + j))), b0);
                        b1 = _mm512_fmadd_ps(x1, _mm512_cvtph_ps(_mm256_loadu_si256((const __m256i *)(const void *)(r1 + j + 16))), b1);
                        e0 = _mm512_fmadd_ps(x0, _mm512_cvtph_ps(_mm256_loadu_si256((const __m256i *)(const void *)(r2 + j))), e0);
                        e1 = _mm512_fmadd_ps(x1, _mm512_cvtph_ps(_mm256_loadu_si256((const __m256i *)(const void *)(r2 + j + 16))), e1);
                        f0 = _mm512_fmadd_ps(x0, _mm512_cvtph_ps(_mm256_loadu_si256((const __m256i *)(const void *)(r3 + j))), f0);
                        f1 = _mm512_fmadd_ps(x1, _mm512_cvtph_ps(_mm256_loadu_si256((const __m256i *)(const void *)(r3 + j + 16))), f1);
                    }
                    rt_avx512_hsum4_store_ps(_mm512_add_ps(a0, a1), _mm512_add_ps(b0, b1),
                                             _mm512_add_ps(e0, e1), _mm512_add_ps(f0, f1), tmp + r);
                    for (; j < d; ++j) {
                        float xj = c->h[j];
                        tmp[r] += xj * rt_qd_f16_to_f32(r0[j]);
                        tmp[r + 1] += xj * rt_qd_f16_to_f32(r1[j]);
                        tmp[r + 2] += xj * rt_qd_f16_to_f32(r2[j]);
                        tmp[r + 3] += xj * rt_qd_f16_to_f32(r3[j]);
                    }
                }
#endif
                for (; r < nc; ++r) {
                    const uint16_t *rr = wb + r * d;
                    float s0 = 0.0f;
                    for (int64_t j = 0; j < d; ++j) s0 += c->h[j] * rt_qd_f16_to_f32(rr[j]);
                    tmp[r] = s0;
                }
            } else {
#if defined(__AVX512F__)
                const float *wb = ds->lm_fp + c0 * d;
                int64_t r = 0;
                for (; r + 4 <= nc; r += 4) {
                    const float *r0 = wb + r * d, *r1 = r0 + d, *r2 = r1 + d, *r3 = r2 + d;
                    __m512 a0 = _mm512_setzero_ps(), a1 = _mm512_setzero_ps();
                    __m512 a2 = _mm512_setzero_ps(), a3 = _mm512_setzero_ps();
                    int64_t j = 0;
                    for (; j + 16 <= d; j += 16) {
                        __m512 x = _mm512_loadu_ps(c->h + j);
                        a0 = _mm512_fmadd_ps(x, _mm512_loadu_ps(r0 + j), a0);
                        a1 = _mm512_fmadd_ps(x, _mm512_loadu_ps(r1 + j), a1);
                        a2 = _mm512_fmadd_ps(x, _mm512_loadu_ps(r2 + j), a2);
                        a3 = _mm512_fmadd_ps(x, _mm512_loadu_ps(r3 + j), a3);
                    }
                    rt_avx512_hsum4_store_ps(a0, a1, a2, a3, tmp + r);
                    for (; j < d; ++j) {
                        float xj = c->h[j];
                        tmp[r + 0] += xj * r0[j]; tmp[r + 1] += xj * r1[j];
                        tmp[r + 2] += xj * r2[j]; tmp[r + 3] += xj * r3[j];
                    }
                }
                for (; r < nc; ++r) rt_gemv_f32_nrange(c->h, wb + r * d, tmp + r, 1, d, true, 0, 1);
#else
                rt_gemv_f32_nrange(c->h, ds->lm_fp + c0 * d, tmp, nc, d, true, 0, nc);
#endif
            }
            for (int64_t j = 0; j < nc; ++j) {
                float val = tmp[j];
                if (rt_qd_nonfinite(val)) nf = true;
                else {
                    lsum += (double)val;
                    if (bi < 0 || val > bv || (val == bv && (c0 + j) < bi)) { bv = val; bi = c0 + j; }
                }
            }
        }
    }
    c->best_val[tid] = bv; c->best_idx[tid] = bi; c->sum[tid] = lsum; c->nonfinite[tid] = nf;
}

/* GGML quantized draft projection tile: m_rows == 1 preserves VNNI pf_next fast path, m_rows == 2 runs rt_qd_tile. */
static inline void rt_ls_ggml_proj(const RtLsDraftCtx *c, RtQdFmt f, const int8_t *qa, int64_t lda,
                                   const float *da, const int32_t *corr, const uint8_t *qw, const void *sc,
                                   int64_t n, int64_t k, int64_t nb, int64_t u, int64_t m_rows,
                                   float *out, bool pf_next) {
    if (m_rows == 1) rt_ls_proj_pair(c->tier, c->ds->mode, c->h, qa, da, corr, qw, sc, n, k, u, out, pf_next);
    else rt_qd_tile(c->tier, f, qa, lda, da, corr, qw, (const uint16_t *)sc, nb, 2 * u, m_rows, out);
}

/* Single-token q4_g32 draft body sharing caller's barrier & generation counter. */
static void rt_ls_draft_q4g32_body(RtLsDraftCtx *c, int tid, int nt, uint32_t *gen, RtLvBar *bar) {
    const RtLsDraftSpec *ds = c->ds;
    const int64_t d = ds->d, ff = ds->ff, nh = ds->nh, nk = ds->nk, hd = ds->hd, bs = ds->bs;
    const int64_t gqa_ratio = nh / nk;
    const size_t kv_stride = (size_t)bs * (size_t)hd;
    const size_t kv_soff = (size_t)ds->bt[c->pos / bs] * (size_t)nk * kv_stride + (size_t)(c->pos % bs) * (size_t)hd;
    const double *cr = ds->cos_tab + c->pos * hd, *sr = ds->sin_tab + c->pos * hd;
    float stack_acc[RT_LV_ATTN_STACK_CAP];
    float *att_acc = c->attn_scratch ? (c->attn_scratch + (size_t)tid * (size_t)hd) : stack_acc;
    double *att_f64 = c->attn_scratch_f64 ? (c->attn_scratch_f64 + (size_t)tid * (size_t)hd) : NULL;

    if (tid == 0) {
        c->bad = false;
        memcpy(c->x, ds->emb + c->tok * d, (size_t)d * sizeof(float));
        rt_lv_rmsnorm_row(c->x, ds->layers[0].norm1_w, c->h, d, ds->invd, ds->eps);
    }
    rt_lv_bar_wait(bar, nt, gen);

    for (int li = 0; li < ds->n_layers; ++li) {
        const RtLsDraftLayer *L = &ds->layers[li];
        bool use_vnni = false;
        _Alignas(64) float as[512];
#if defined(__AVX512VNNI__) && defined(__AVX512BW__) && defined(__AVX512F__)
        _Alignas(64) int8_t qe[256], qo[256];
        _Alignas(64) float da[16];
        _Alignas(64) int32_t gs[16];
        if (d <= 512 && (d % 128) == 0 && rt_wpack_vnni_supported())
            use_vnni = rt_ls_q4g32_quant_a_vnni(c->h, d, qe, qo, da, gs);
        if (use_vnni) {
            rt_ls_q4g32_vnni(qe, qo, da, gs, L->qw_q, (const float *)L->sc_q, c->q, d, d * tid / nt, d * (tid + 1) / nt);
            rt_ls_q4g32_vnni(qe, qo, da, gs, L->qw_k, (const float *)L->sc_k, c->k, d, ds->kw * tid / nt, ds->kw * (tid + 1) / nt);
            rt_ls_q4g32_vnni(qe, qo, da, gs, L->qw_v, (const float *)L->sc_v, c->v, d, ds->kw * tid / nt, ds->kw * (tid + 1) / nt);
        } else
#endif
        if (d <= 512) {
            rt_ls_q4g32_split_a(c->h, as, d);
            rt_ls_q4g32_presplit(as, L->qw_q, (const float *)L->sc_q, c->q, d, d * tid / nt, d * (tid + 1) / nt);
            rt_ls_q4g32_presplit(as, L->qw_k, (const float *)L->sc_k, c->k, d, ds->kw * tid / nt, ds->kw * (tid + 1) / nt);
            rt_ls_q4g32_presplit(as, L->qw_v, (const float *)L->sc_v, c->v, d, ds->kw * tid / nt, ds->kw * (tid + 1) / nt);
        } else {
            rt_ls_q4g32_range(c->h, L->qw_q, L->sc_q, c->q, d, d, d * tid / nt, d * (tid + 1) / nt);
            rt_ls_q4g32_range(c->h, L->qw_k, L->sc_k, c->k, ds->kw, d, ds->kw * tid / nt, ds->kw * (tid + 1) / nt);
            rt_ls_q4g32_range(c->h, L->qw_v, L->sc_v, c->v, ds->kw, d, ds->kw * tid / nt, ds->kw * (tid + 1) / nt);
        }
        rt_lv_bar_wait(bar, nt, gen);

        for (int64_t kv_h = tid; kv_h < nk; kv_h += nt) {
            float *kh = c->k + kv_h * hd;
            rt_lv_rope_head(kh, cr, sr, hd);
            memcpy(L->k_pool + kv_soff + (size_t)kv_h * kv_stride, kh, (size_t)hd * sizeof(float));
            memcpy(L->v_pool + kv_soff + (size_t)kv_h * kv_stride, c->v + kv_h * hd, (size_t)hd * sizeof(float));
            if (c->skip_lm && li + 1 == ds->n_layers) continue;
            int64_t qh0 = kv_h * gqa_ratio;
            rt_lv_gqa_attn(c->q + qh0 * hd, L->k_pool, L->v_pool, ds->bt, nk, kv_h, gqa_ratio, bs, hd,
                           c->pos + 1, ds->attn_scale, cr, sr, att_acc, att_f64, c->att + qh0 * hd);
        }
        rt_lv_bar_wait(bar, nt, gen);
        if (c->skip_lm && li + 1 == ds->n_layers) return;

        int64_t c0 = d * tid / nt, c1 = d * (tid + 1) / nt;
        rt_ls_q4g32_range(c->att, L->qw_o, L->sc_o, c->r, d, d, c0, c1);
        for (int64_t j = c0; j < c1; ++j) c->r[j] = c->x[j] + c->r[j];
        rt_lv_bar_wait(bar, nt, gen);

        if (tid == 0) rt_lv_rmsnorm_row(c->r, L->norm2_w, c->h, d, ds->invd, ds->eps);
        rt_lv_bar_wait(bar, nt, gen);

        int64_t f0 = ff * tid / nt, f1 = ff * (tid + 1) / nt;
        use_vnni = false;
#if defined(__AVX512VNNI__) && defined(__AVX512BW__) && defined(__AVX512F__)
        if (d <= 512 && (d % 128) == 0 && rt_wpack_vnni_supported())
            use_vnni = rt_ls_q4g32_quant_a_vnni(c->h, d, qe, qo, da, gs);
#endif
        if (!use_vnni && d <= 512) rt_ls_q4g32_split_a(c->h, as, d);
        float g_loc[512], u_loc[512];
        for (int64_t b0 = f0; b0 < f1; b0 += 512) {
            int64_t b1 = b0 + 512 < f1 ? b0 + 512 : f1, nb_l = b1 - b0;
#if defined(__AVX512VNNI__) && defined(__AVX512BW__) && defined(__AVX512F__)
            if (use_vnni) {
                rt_ls_q4g32_vnni(qe, qo, da, gs, L->qw_g + b0 * (d / 2), (const float *)L->sc_g + b0 * (d / 32), g_loc, d, 0, nb_l);
                rt_ls_q4g32_vnni(qe, qo, da, gs, L->qw_u + b0 * (d / 2), (const float *)L->sc_u + b0 * (d / 32), u_loc, d, 0, nb_l);
            } else
#endif
            if (d <= 512) {
                rt_ls_q4g32_presplit(as, L->qw_g + b0 * (d / 2), (const float *)L->sc_g + b0 * (d / 32), g_loc, d, 0, nb_l);
                rt_ls_q4g32_presplit(as, L->qw_u + b0 * (d / 2), (const float *)L->sc_u + b0 * (d / 32), u_loc, d, 0, nb_l);
            } else {
                rt_ls_q4g32_range(c->h, L->qw_g + b0 * (d / 2), (const float *)L->sc_g + b0 * (d / 32), g_loc, nb_l, d, 0, nb_l);
                rt_ls_q4g32_range(c->h, L->qw_u + b0 * (d / 2), (const float *)L->sc_u + b0 * (d / 32), u_loc, nb_l, d, 0, nb_l);
            }
            int64_t j = 0;
#if defined(__AVX512F__)
            for (; j + 16 <= nb_l; j += 16)
                _mm512_storeu_ps(c->mlp + b0 + j, _mm512_mul_ps(rt_avx512_silu_ps(_mm512_loadu_ps(g_loc + j)), _mm512_loadu_ps(u_loc + j)));
#endif
            for (; j < nb_l; ++j) c->mlp[b0 + j] = rt_silu_f32(g_loc[j]) * u_loc[j];
        }
        rt_lv_bar_wait(bar, nt, gen);

        rt_ls_q4g32_range(c->mlp, L->qw_d, L->sc_d, c->x, d, ff, c0, c1);
        for (int64_t j = c0; j < c1; ++j) c->x[j] = c->r[j] + c->x[j];
        rt_lv_bar_wait(bar, nt, gen);

        if (tid == 0) {
            if (li + 1 < ds->n_layers) rt_lv_rmsnorm_row(c->x, ds->layers[li + 1].norm1_w, c->h, d, ds->invd, ds->eps);
            else if (!c->skip_lm) rt_lv_rmsnorm_row(c->x, ds->final_norm_w, c->h, d, ds->invd, ds->eps);
        }
        rt_lv_bar_wait(bar, nt, gen);
    }
    if (!c->skip_lm) rt_ls_draft_lm_head(c, tid, nt, (ds->v + 31) / 32, 4, false);
}

/* Unified M=1 / M=2 GGML (q8_0 / q4_0) draft body sharing caller's barrier & generation counter. */
static void rt_ls_draft_ggml_body(RtLsDraftCtx *c, int tid, int nt, uint32_t *gen, RtLvBar *bar,
                                  int m_rows, int64_t tok0, int64_t tok1, int64_t pos0) {
    const RtLsDraftSpec *ds = c->ds;
    const int64_t d = ds->d, ff = ds->ff, nh = ds->nh, nk = ds->nk, hd = ds->hd, bs = ds->bs;
    const int64_t gqa_ratio = nh / nk, nb_d = d / RT_QD_QK, nb_ff = ff / RT_QD_QK;
    W7LvSched sc;
    (void)w7cf_lv_worker_sched(d, ds->kw, ff, ds->v, nt, 1, (uint8_t *)&sc, sizeof(sc));
    const int64_t pq = sc.uq, pk = sc.uk, qkv_tot = sc.qkv_tot, pff = sc.uff, plm = sc.ulm;
    const int32_t bias = ds->mode == 1 ? 128 : 8;
    const RtQdFmt f = ds->mode == 1 ? RT_QD_Q8_0 : RT_QD_Q4_0;
    const bool use_dyn = sc.use_dyn != 0;
    const int64_t ch_qkv = sc.ch_qkv, ch_o = sc.ch_o, ch_mlp = sc.ch_mlp, ch_lm = sc.ch_lm;
    const size_t kv_stride = (size_t)bs * (size_t)hd;
    size_t kv_soff[2];
    kv_soff[0] = (size_t)ds->bt[pos0 / bs] * (size_t)nk * kv_stride + (size_t)(pos0 % bs) * (size_t)hd;
    kv_soff[1] = m_rows == 2
                     ? (size_t)ds->bt[(pos0 + 1) / bs] * (size_t)nk * kv_stride + (size_t)((pos0 + 1) % bs) * (size_t)hd
                     : 0u;
    float stack_acc[RT_LV_ATTN_STACK_CAP], tmp[64], gbuf[64], ubuf[64];
    float *att_acc = c->attn_scratch ? (c->attn_scratch + (size_t)tid * (size_t)hd) : stack_acc;
    double *att_f64 = c->attn_scratch_f64 ? (c->attn_scratch_f64 + (size_t)tid * (size_t)hd) : NULL;

    if (tid == 0) {
        c->bad = false;
        atomic_store_explicit(&c->q_bad, false, memory_order_relaxed);
        atomic_store_explicit(&c->q_bad_attn, false, memory_order_relaxed);
        atomic_store_explicit(&c->q_bad_norm2, false, memory_order_relaxed);
        atomic_store_explicit(&c->q_bad_mlp, false, memory_order_relaxed);
        atomic_store_explicit(&c->dyn_qkv, 0, memory_order_relaxed);
    }
    rt_lv_bar_wait(bar, nt, gen);
    for (int r = tid; r < m_rows; r += nt) {
        int64_t tk = r == 0 ? tok0 : tok1;
        memcpy(c->x + r * d, ds->emb + tk * d, (size_t)d * sizeof(float));
        if (!rt_ls_rmsnorm_prep(ds->mode, c->x + r * d, ds->layers[0].norm1_w, c->h + r * d, d, ds->invd, ds->eps,
                                c->qa_d + r * d, c->da_d + r * nb_d, c->corr_d + r * nb_d, c->tier))
            atomic_store_explicit(&c->q_bad, true, memory_order_relaxed);
    }
    rt_lv_bar_wait(bar, nt, gen);
    if (atomic_load_explicit(&c->q_bad, memory_order_relaxed)) {
        if (tid == 0) c->bad = true;
        rt_lv_bar_wait(bar, nt, gen);
        return;
    }

    for (int li = 0; li < ds->n_layers; ++li) {
        const RtLsDraftLayer *L = &ds->layers[li];
        int64_t u0 = 0, u1 = 0;
        bool st_done = false;
        if (use_dyn) {
            while (rt_ls_next_slab(true, &c->dyn_qkv, ch_qkv, qkv_tot, tid, nt, &st_done, &u0, &u1)) {
                for (int64_t u = u0; u < u1; ++u) {
                    const uint8_t *qw = u < pq ? L->qw_q : (u < pq + pk ? L->qw_k : L->qw_v);
                    const void *scw = u < pq ? L->sc_q : (u < pq + pk ? L->sc_k : L->sc_v);
                    float *dst = u < pq ? c->q : (u < pq + pk ? c->k : c->v);
                    int64_t out_w = u < pq ? d : ds->kw;
                    int64_t p = u < pq ? u : (u < pq + pk ? u - pq : u - pq - pk);
                    int64_t c0 = p * 32, nc = out_w - c0 < 32 ? out_w - c0 : 32;
                    bool pf = u + 1 < u1 && ((u < pq && u + 1 < pq) || (u >= pq && u < pq + pk && u + 1 < pq + pk) || u >= pq + pk);
                    rt_ls_ggml_proj(c, f, c->qa_d, d, c->da_d, c->corr_d, qw, scw, out_w, d, nb_d, p, m_rows, tmp, pf);
                    for (int r = 0; r < m_rows; ++r) memcpy(dst + r * out_w + c0, tmp + r * 32, (size_t)nc * sizeof(float));
                }
            }
            if (tid == 0) atomic_store_explicit(&c->dyn_o, 0, memory_order_relaxed);
        } else {
            int64_t q0 = pq * tid / nt, q1 = pq * (tid + 1) / nt;
            for (int64_t u = q0; u < q1; ++u) {
                int64_t c0 = u * 32, nc = d - c0 < 32 ? d - c0 : 32;
                rt_ls_ggml_proj(c, f, c->qa_d, d, c->da_d, c->corr_d, L->qw_q, L->sc_q, d, d, nb_d, u, m_rows, tmp, u + 1 < q1);
                for (int r = 0; r < m_rows; ++r) memcpy(c->q + r * d + c0, tmp + r * 32, (size_t)nc * sizeof(float));
            }
            int64_t k0 = pk * tid / nt, k1 = pk * (tid + 1) / nt;
            for (int kvp = 0; kvp < 2; ++kvp) {
                const uint8_t *qw = kvp == 0 ? L->qw_k : L->qw_v;
                const void *scw = kvp == 0 ? L->sc_k : L->sc_v;
                float *dst = kvp == 0 ? c->k : c->v;
                for (int64_t u = k0; u < k1; ++u) {
                    int64_t c0 = u * 32, nc = ds->kw - c0 < 32 ? ds->kw - c0 : 32;
                    rt_ls_ggml_proj(c, f, c->qa_d, d, c->da_d, c->corr_d, qw, scw, ds->kw, d, nb_d, u, m_rows, tmp, u + 1 < k1);
                    for (int r = 0; r < m_rows; ++r) memcpy(dst + r * ds->kw + c0, tmp + r * 32, (size_t)nc * sizeof(float));
                }
            }
        }
        rt_lv_bar_wait(bar, nt, gen);

        const int r_start = (li + 1 == ds->n_layers && (m_rows == 2 || c->skip_lm)) ? 1 : 0;
        const int64_t m_tail = m_rows - r_start;
        bool inline_aq = ((gqa_ratio * hd) % RT_QD_QK) == 0;
        for (int64_t kv_h = tid; kv_h < nk; kv_h += nt) {
            for (int r = 0; r < m_rows; ++r) {
                const double *cr = ds->cos_tab + (pos0 + r) * hd, *sr = ds->sin_tab + (pos0 + r) * hd;
                float *kh = c->k + r * ds->kw + kv_h * hd;
                rt_lv_rope_head(kh, cr, sr, hd);
                memcpy(L->k_pool + kv_soff[r] + (size_t)kv_h * kv_stride, kh, (size_t)hd * sizeof(float));
                memcpy(L->v_pool + kv_soff[r] + (size_t)kv_h * kv_stride, c->v + r * ds->kw + kv_h * hd, (size_t)hd * sizeof(float));
            }
            int64_t qh0 = kv_h * gqa_ratio;
            for (int r = r_start; r < m_rows; ++r) {
                const double *cr = ds->cos_tab + (pos0 + r) * hd, *sr = ds->sin_tab + (pos0 + r) * hd;
                rt_lv_gqa_attn(c->q + r * d + qh0 * hd, L->k_pool, L->v_pool, ds->bt, nk, kv_h, gqa_ratio, bs, hd,
                               pos0 + 1 + r, ds->attn_scale, cr, sr, att_acc, att_f64, c->att + r * d + qh0 * hd);
                if (inline_aq) {
                    int64_t b0 = (qh0 * hd) / RT_QD_QK, bn = (gqa_ratio * hd) / RT_QD_QK;
                    for (int64_t bi = 0; bi < bn; ++bi)
                        if (!rt_qd_quant_block(c->att + r * d + (b0 + bi) * RT_QD_QK, bias,
                                               c->qa_d + r * d + (b0 + bi) * RT_QD_QK,
                                               &c->da_d[r * nb_d + b0 + bi], &c->corr_d[r * nb_d + b0 + bi], c->tier))
                            atomic_store_explicit(&c->q_bad_attn, true, memory_order_relaxed);
                }
            }
        }
        rt_lv_bar_wait(bar, nt, gen);
        if (m_tail <= 0) return;
        if (!inline_aq) {
            for (int r = r_start + tid; r < m_rows; r += nt)
                if (!rt_qd_quant_row(c->att + r * d, nb_d, bias, c->qa_d + r * d, c->da_d + r * nb_d, c->corr_d + r * nb_d, c->tier))
                    atomic_store_explicit(&c->q_bad_attn, true, memory_order_relaxed);
            rt_lv_bar_wait(bar, nt, gen);
        }
        if (atomic_load_explicit(&c->q_bad_attn, memory_order_relaxed)) {
            if (tid == 0) c->bad = true;
            rt_lv_bar_wait(bar, nt, gen);
            return;
        }

        st_done = false;
        while (rt_ls_next_slab(use_dyn, &c->dyn_o, ch_o, pq, tid, nt, &st_done, &u0, &u1)) {
            for (int64_t u = u0; u < u1; ++u) {
                int64_t c0 = u * 32, nc = d - c0 < 32 ? d - c0 : 32;
                rt_ls_ggml_proj(c, f, c->qa_d + r_start * d, d, c->da_d + r_start * nb_d, c->corr_d + r_start * nb_d,
                                L->qw_o, L->sc_o, d, d, nb_d, u, m_tail, tmp, u + 1 < u1);
                for (int64_t ri = 0; ri < m_tail; ++ri) {
                    int64_t ro = (r_start + ri) * d;
                    for (int64_t j = 0; j < nc; ++j) c->r[ro + c0 + j] = c->x[ro + c0 + j] + tmp[ri * 32 + j];
                }
            }
        }
        if (use_dyn && tid == 0) atomic_store_explicit(&c->dyn_mlp, 0, memory_order_relaxed);
        rt_lv_bar_wait(bar, nt, gen);

        for (int r = r_start + tid; r < m_rows; r += nt)
            if (!rt_ls_rmsnorm_prep(ds->mode, c->r + r * d, L->norm2_w, c->h + r * d, d, ds->invd, ds->eps,
                                    c->qa_d + r * d, c->da_d + r * nb_d, c->corr_d + r * nb_d, c->tier))
                atomic_store_explicit(&c->q_bad_norm2, true, memory_order_relaxed);
        rt_lv_bar_wait(bar, nt, gen);
        if (atomic_load_explicit(&c->q_bad_norm2, memory_order_relaxed)) {
            if (tid == 0) c->bad = true;
            rt_lv_bar_wait(bar, nt, gen);
            return;
        }

        st_done = false;
        while (rt_ls_next_slab(use_dyn, &c->dyn_mlp, ch_mlp, pff, tid, nt, &st_done, &u0, &u1)) {
            for (int64_t u = u0; u < u1; ++u) {
                int64_t c0 = u * 32, nc = ff - c0 < 32 ? ff - c0 : 32;
                rt_ls_ggml_proj(c, f, c->qa_d + r_start * d, d, c->da_d + r_start * nb_d, c->corr_d + r_start * nb_d,
                                L->qw_g, L->sc_g, ff, d, nb_d, u, m_tail, gbuf, u + 1 < u1);
                rt_ls_ggml_proj(c, f, c->qa_d + r_start * d, d, c->da_d + r_start * nb_d, c->corr_d + r_start * nb_d,
                                L->qw_u, L->sc_u, ff, d, nb_d, u, m_tail, ubuf, u + 1 < u1);
                for (int64_t ri = 0; ri < m_tail; ++ri) {
                    int r = r_start + (int)ri;
                    int64_t j = 0;
#if defined(__AVX512F__)
                    for (; j + 16 <= nc; j += 16)
                        _mm512_storeu_ps(tmp + j, _mm512_mul_ps(rt_avx512_silu_ps(_mm512_loadu_ps(gbuf + ri * 32 + j)), _mm512_loadu_ps(ubuf + ri * 32 + j)));
#endif
                    for (; j < nc; ++j) tmp[j] = rt_silu_f32(gbuf[ri * 32 + j]) * ubuf[ri * 32 + j];
                    if (!rt_qd_quant_block(tmp, bias, c->qa_ff + r * ff + c0, &c->da_ff[r * nb_ff + u], &c->corr_ff[r * nb_ff + u], c->tier))
                        atomic_store_explicit(&c->q_bad_mlp, true, memory_order_relaxed);
                }
            }
        }
        if (use_dyn && tid == 0) atomic_store_explicit(&c->dyn_down, 0, memory_order_relaxed);
        rt_lv_bar_wait(bar, nt, gen);
        if (atomic_load_explicit(&c->q_bad_mlp, memory_order_relaxed)) {
            if (tid == 0) c->bad = true;
            rt_lv_bar_wait(bar, nt, gen);
            return;
        }

        st_done = false;
        while (rt_ls_next_slab(use_dyn, &c->dyn_down, ch_o, pq, tid, nt, &st_done, &u0, &u1)) {
            for (int64_t u = u0; u < u1; ++u) {
                int64_t c0 = u * 32, nc = d - c0 < 32 ? d - c0 : 32;
                rt_ls_ggml_proj(c, f, c->qa_ff + r_start * ff, ff, c->da_ff + r_start * nb_ff, c->corr_ff + r_start * nb_ff,
                                L->qw_d, L->sc_d, d, ff, nb_ff, u, m_tail, tmp, u + 1 < u1);
                for (int64_t ri = 0; ri < m_tail; ++ri) {
                    int64_t ro = (r_start + ri) * d;
                    for (int64_t j = 0; j < nc; ++j) c->x[ro + c0 + j] = c->r[ro + c0 + j] + tmp[ri * 32 + j];
                }
            }
        }
        if (use_dyn && tid == 0) {
            if (li + 1 < ds->n_layers) atomic_store_explicit(&c->dyn_qkv, 0, memory_order_relaxed);
            else atomic_store_explicit(&c->dyn_lm, 0, memory_order_relaxed);
        }
        rt_lv_bar_wait(bar, nt, gen);

        if (li + 1 < ds->n_layers) {
            for (int r = tid; r < m_rows; r += nt)
                if (!rt_ls_rmsnorm_prep(ds->mode, c->x + r * d, ds->layers[li + 1].norm1_w, c->h + r * d, d, ds->invd, ds->eps,
                                        c->qa_d + r * d, c->da_d + r * nb_d, c->corr_d + r * nb_d, c->tier))
                    atomic_store_explicit(&c->q_bad, true, memory_order_relaxed);
            rt_lv_bar_wait(bar, nt, gen);
            if (atomic_load_explicit(&c->q_bad, memory_order_relaxed)) {
                if (tid == 0) c->bad = true;
                rt_lv_bar_wait(bar, nt, gen);
                return;
            }
        } else if (m_rows == 2 || !c->skip_lm) {
            if (tid == 0) rt_lv_rmsnorm_row(c->x + (m_rows - 1) * d, ds->final_norm_w, c->h, d, ds->invd, ds->eps);
            rt_lv_bar_wait(bar, nt, gen);
        }
    }
    if (m_rows == 2 || !c->skip_lm) rt_ls_draft_lm_head(c, tid, nt, plm, ch_lm, use_dyn);
}

/* Persistent body of a single draft token step sharing caller's barrier & generation counter. */
static void rt_ls_draft_body(RtLsDraftCtx *c, int tid, int nt, uint32_t *gen, RtLvBar *bar) {
    if (c->ds->mode == 3) rt_ls_draft_q4g32_body(c, tid, nt, gen, bar);
    else rt_ls_draft_ggml_body(c, tid, nt, gen, bar, 1, c->tok, 0, c->pos);
}

/* Batched M=2 draft catch-up + first proposal for ggml_q8_0 / ggml_q4_0 when d_feed_len == 2. */
static void rt_ls_draft_body_m2(RtLsDraftCtx *c, int tid, int nt, uint32_t *gen, RtLvBar *bar,
                                int64_t tok0, int64_t tok1, int64_t pos0) {
    rt_ls_draft_ggml_body(c, tid, nt, gen, bar, 2, tok0, tok1, pos0);
}

/* Persistent single-pool context for the entire CPU_LLAMA_SPEC_RUN loop (1 rt_pool_run total!). */
typedef struct {
    RtLsDraftCtx *dctx;
    RtLvCtx *tctx;
    RtLvSpec *ts;
    const int32_t *d_pref, *t_pref, *eos_ids;
    int64_t d_plen, t_plen, n_eos, t_w;
    int64_t *emitted;
    W7LsState st;
    int64_t d_feed[64], props[RT_LV_MAX_M];
    int32_t t_toks[RT_LV_MAX_M], t_poss[RT_LV_MAX_M], t_slots[2 * RT_LV_MAX_M];
    double ema_td, ema_tv; /* Online per-draft-step & per-verify-round wall-clock ns for optimal k* */
} RtLsSpecLoop;

/* Monotonic wall-clock nanoseconds helper for online cost-optimal draft horizon tuning. */
static inline double rt_ls_now_ns(void) {
    struct timespec ts;
    clock_gettime(CLOCK_MONOTONIC, &ts);
    return (double)ts.tv_sec * 1.0e9 + (double)ts.tv_nsec;
}

/* Computes cost-optimal draft horizon k* in [2..k_max] for moderate/high acceptance (keeps verify round
 * count minimal) and [1..k_max] for low acceptance (< 35%) where marginal acceptance alpha^j < c = T_d / T_v. */
static inline int64_t rt_ls_optimal_k(int64_t accepted, int64_t drafted, int64_t k_max,
                                      double ema_td, double ema_tv) {
    if (drafted < 3 || accepted >= drafted || ema_tv <= 0.0) return k_max;
    double alpha = (double)(accepted + 1) / (double)(drafted + 2);
    double c = ema_td / ema_tv;
    if (c < 0.05) c = 0.05;
    if (c > 0.90) c = 0.90;
    int64_t k_min = (alpha >= 0.40 && k_max >= 2) ? 2 : 1;
    double p = alpha;
    int64_t k = k_min;
    for (int64_t j = 2; j <= k_max; ++j) {
        p *= alpha;
        if (p >= c) k = j;
        else break;
    }
    return k < k_min ? k_min : k;
}

/* Helper: reduces per-thread draft argmax on tid 0, returning token id or -1 on non-finite. */
static inline int64_t rt_ls_reduce_draft(const RtLsDraftCtx *dctx, int nt) {
    if (dctx->bad) return -1;
    float bv = -FLT_MAX; int64_t bi = -1; double lsum = 0.0; bool bad = false;
    for (int t = 0; t < nt; ++t) {
        if (dctx->nonfinite[t]) bad = true;
        lsum += dctx->sum[t];
        if (dctx->best_idx[t] >= 0 && (bi < 0 || dctx->best_val[t] > bv ||
            (dctx->best_val[t] == bv && dctx->best_idx[t] < bi))) {
            bv = dctx->best_val[t]; bi = dctx->best_idx[t];
        }
    }
    return (bad || bi < 0 || !isfinite((float)lsum) || !isfinite(bv)) ? -1 : bi;
}

/* Helper: reduces row r of target logits using exact rt_op_reduce_axis FP32 order, returning token id or -1. */
static inline int64_t rt_ls_reduce_target(const RtLvCtx *tctx, int nt, int64_t r) {
    (void)nt;
    float bv = -FLT_MAX, lsum = 0.0f;
    int64_t bi = -1;
    bool bad = false;
    rt_qd_exact_f32_probe(tctx->logits + r * tctx->sp->v, tctx->sp->v, &bv, &bi, &lsum, &bad);
    return (bad || bi < 0 || !isfinite(lsum) || !isfinite(bv)) ? -1 : bi;
}

/* Single persistent pool worker running optional prefills + ALL speculative rounds with zero pool joins! */
static void rt_ls_spec_worker(void *arg, int tid, int nt) {
    RtLsSpecLoop *L = (RtLsSpecLoop *)arg;
    RtLvBar *bar = &L->tctx->bar;
    uint32_t gen = 0u;
    const int64_t bt_bytes = L->t_w * 4, em_bytes = L->st.max_new * 8, eos_bytes = L->n_eos * 4;

    /* 1. Optional inline target prompt prefill. */
    if (L->t_plen > 0) {
        if (tid == 0) {
            L->ts->M = L->t_plen;
            (void)w7cf_ls_fill_target_slots((const uint8_t *)&L->st, sizeof(L->st), (const uint8_t *)L->ts->bt, bt_bytes,
                                            (const uint8_t *)L->t_pref, L->t_plen * 4, 1, L->t_plen,
                                            (uint8_t *)L->t_toks, sizeof(L->t_toks), (uint8_t *)L->t_poss, sizeof(L->t_poss),
                                            (uint8_t *)L->t_slots, sizeof(L->t_slots));
            L->ts->toks = L->t_toks; L->ts->poss = L->t_poss; L->ts->slots = L->t_slots;
        }
        rt_lv_bar_wait(bar, nt, &gen);
        rt_lv_worker_body(L->tctx, tid, nt, &gen);
        rt_lv_bar_wait(bar, nt, &gen);
        if (tid == 0) {
            int64_t bi = rt_ls_reduce_target(L->tctx, nt, L->t_plen - 1);
            if (bi < 0) L->st.status = 2; else L->st.pending0 = bi;
        }
    }
    if (tid == 0) {
        (void)w7cf_ls_init_state((uint8_t *)&L->st, sizeof(L->st), (const uint8_t *)L->eos_ids, eos_bytes,
                                 L->n_eos, (uint8_t *)L->emitted, em_bytes, (uint8_t *)L->d_feed, sizeof(L->d_feed));
    }
    rt_lv_bar_wait(bar, nt, &gen);
    if (L->st.status != 0 || L->st.stop0 != 0 || L->st.n_emit >= L->st.max_new) return;

    /* 2. Optional inline draft prompt prefill (skipped when k_draft == 0 target-only mode). */
    if (L->st.k_draft > 0) {
#if defined(__AVX512F__)
        if (L->d_plen >= 2 && L->d_plen <= 16 && L->dctx->ds->mode == 3 && L->dctx->ds->ff <= 1024 && L->dctx->u_buf) {
            if (tid == 0) rt_ls_draft_prefill_q4_m(L->dctx, L->d_pref, L->st.d_base, L->d_plen);
        } else
#endif
        {
            for (int64_t pi = 0; pi < L->d_plen; ++pi) {
                if (tid == 0) { L->dctx->tok = L->d_pref[pi]; L->dctx->pos = L->st.d_base + pi; L->dctx->skip_lm = true; }
                rt_lv_bar_wait(bar, nt, &gen);
                rt_ls_draft_body(L->dctx, tid, nt, &gen, bar);
                rt_lv_bar_wait(bar, nt, &gen);
                if (L->dctx->bad) { if (tid == 0) L->st.status = 2; rt_lv_bar_wait(bar, nt, &gen); return; }
            }
        }
        if (tid == 0) {
            L->st.d_kv_len = L->st.base_pos;
            L->st.d_kv_committed = L->st.d_kv_len - L->st.d_base;
        }
        rt_lv_bar_wait(bar, nt, &gen);
    }

    /* 3. Main speculative decode loop inside ONE persistent rt_pool_run! */
    for (;;) {
        if (tid == 0) {
            int64_t ph = w7cf_ls_next_step((uint8_t *)&L->st, sizeof(L->st), (const uint8_t *)L->ts->bt, bt_bytes,
                                           (uint8_t *)L->t_toks, sizeof(L->t_toks), (uint8_t *)L->t_poss, sizeof(L->t_poss),
                                           (uint8_t *)L->t_slots, sizeof(L->t_slots));
            if (ph == 2) { L->ts->M = 1; L->ts->toks = L->t_toks; L->ts->poss = L->t_poss; L->ts->slots = L->t_slots; }
        }
        rt_lv_bar_wait(bar, nt, &gen);
        if (L->st.phase == 0) break;

        if (L->st.phase == 2) {
            rt_lv_worker_body(L->tctx, tid, nt, &gen);
            rt_lv_bar_wait(bar, nt, &gen);
            if (tid == 0) {
                int64_t bi = rt_ls_reduce_target(L->tctx, nt, 0);
                (void)w7cf_ls_commit_plain((uint8_t *)&L->st, sizeof(L->st), bi, (const uint8_t *)L->eos_ids, eos_bytes,
                                           L->n_eos, (uint8_t *)L->emitted, em_bytes, (uint8_t *)L->d_feed, sizeof(L->d_feed));
            }
            continue;
        }

        /* Phase 1a: feed d_feed + propose k_eff tokens. Use batched M=2 pass when fl == 2 on ggml draft! */
        int64_t fl = L->st.d_feed_len, ke = L->st.k_eff, dpos0 = L->st.d_kv_len;
        double ts_d0 = tid == 0 ? rt_ls_now_ns() : 0.0;
        bool d_bad = false;
        if (fl == 2 && L->dctx->ds->mode != 3) {
            rt_ls_draft_body_m2(L->dctx, tid, nt, &gen, bar, L->d_feed[0], L->d_feed[1], dpos0);
            rt_lv_bar_wait(bar, nt, &gen);
            if (tid == 0) {
                int64_t bi = L->dctx->bad ? -1 : rt_ls_reduce_draft(L->dctx, nt);
                if (bi < 0) L->st.status = 2; else L->props[0] = bi;
            }
            rt_lv_bar_wait(bar, nt, &gen);
            if (L->st.status != 0) d_bad = true;
        } else {
            for (int64_t fi = 0; fi < fl; ++fi) {
                if (tid == 0) { L->dctx->tok = L->d_feed[fi]; L->dctx->pos = dpos0 + fi; L->dctx->skip_lm = (fi + 1 < fl); }
                rt_lv_bar_wait(bar, nt, &gen);
                rt_ls_draft_body(L->dctx, tid, nt, &gen, bar);
                rt_lv_bar_wait(bar, nt, &gen);
                if (tid == 0) {
                    if (L->dctx->bad) L->st.status = 2;
                    else if (fi + 1 == fl) {
                        int64_t bi = rt_ls_reduce_draft(L->dctx, nt);
                        if (bi < 0) L->st.status = 2; else L->props[0] = bi;
                    }
                }
                rt_lv_bar_wait(bar, nt, &gen);
                if (L->st.status != 0) { d_bad = true; break; }
            }
        }
        if (d_bad) break;
        for (int64_t pi = 1; pi < ke; ++pi) {
            if (tid == 0) { L->dctx->tok = L->props[pi - 1]; L->dctx->pos = dpos0 + fl + pi - 1; L->dctx->skip_lm = false; }
            rt_lv_bar_wait(bar, nt, &gen);
            rt_ls_draft_body(L->dctx, tid, nt, &gen, bar);
            rt_lv_bar_wait(bar, nt, &gen);
            if (tid == 0) {
                int64_t bi = rt_ls_reduce_draft(L->dctx, nt);
                if (bi < 0) L->st.status = 2; else L->props[pi] = bi;
            }
            rt_lv_bar_wait(bar, nt, &gen);
            if (L->st.status != 0) { d_bad = true; break; }
        }
        if (d_bad) break;

        /* Phase 1b: batched M = k_eff + 1 FP32 target verification! */
        double ts_v0 = 0.0;
        if (tid == 0) {
            ts_v0 = rt_ls_now_ns();
            int64_t n_dsteps = (fl == 2 && L->dctx->ds->mode != 3) ? ke : (fl + ke - 1);
            if (n_dsteps > 0) {
                double dt_d = (ts_v0 - ts_d0) / (double)n_dsteps;
                L->ema_td = L->ema_td > 0.0 ? (0.5 * L->ema_td + 0.5 * dt_d) : dt_d;
            }
            L->ts->M = ke + 1;
            (void)w7cf_ls_fill_target_slots((const uint8_t *)&L->st, sizeof(L->st), (const uint8_t *)L->ts->bt, bt_bytes,
                                            (const uint8_t *)L->props, sizeof(L->props), 0, ke + 1,
                                            (uint8_t *)L->t_toks, sizeof(L->t_toks), (uint8_t *)L->t_poss, sizeof(L->t_poss),
                                            (uint8_t *)L->t_slots, sizeof(L->t_slots));
            L->ts->toks = L->t_toks; L->ts->poss = L->t_poss; L->ts->slots = L->t_slots;
        }
        rt_lv_bar_wait(bar, nt, &gen);
        rt_lv_worker_body(L->tctx, tid, nt, &gen);
        rt_lv_bar_wait(bar, nt, &gen);

        if (tid == 0) {
            double dt_v = rt_ls_now_ns() - ts_v0;
            L->ema_tv = L->ema_tv > 0.0 ? (0.5 * L->ema_tv + 0.5 * dt_v) : dt_v;
            /* Inspect only the reachable verification prefix before checking later proposal rows. */
            int64_t M = ke + 1, t_res[RT_LV_MAX_M] = { 0 };
            int64_t a_pre = 0;
            for (int64_t r = 0; r < M; ++r) {
                t_res[r] = rt_ls_reduce_target(L->tctx, nt, r);
                if (t_res[r] < 0) break;
                if (L->st.n_emit + r + 1 >= L->st.max_new) break;
                if (r < ke && t_res[r] == L->props[r]) a_pre++;
                else break;
            }
            /* Commit only reachable input rows actually fed into KV (never an accepted EOS/final output token). */
            int64_t k_opt = rt_ls_optimal_k(L->st.accepted + a_pre, L->st.drafted + ke, L->st.k_draft,
                                            L->ema_td, L->ema_tv);
            (void)w7cf_ls_commit_verify((uint8_t *)&L->st, sizeof(L->st), (const uint8_t *)t_res, M * 8,
                                        (const uint8_t *)L->props, sizeof(L->props), (const uint8_t *)L->eos_ids, eos_bytes,
                                        L->n_eos, k_opt,
                                        (uint8_t *)L->emitted, em_bytes, (uint8_t *)L->d_feed, sizeof(L->d_feed));
        }
    }
}

/* Validates a draft quantized weight + scale slot pair for mode (1=ggml_q8_0, 2=ggml_q4_0, 3=q4_g32). */
static bool rt_ls_qslot(RtState *st, int mode, int64_t hw, int64_t hs, int64_t n, int64_t k,
                        const uint8_t **ow, const void **os) {
    int64_t sz[3];
    if (!w7cf_ls_qslot_sizes(mode, n, k, (uint8_t *)sz, sizeof(sz))) return false;
    const RtSlot *sw = rt_lv_slot(st, hw, DT_U8, sz[0]), *ss = rt_lv_slot(st, hs, (RtDtype)sz[2], sz[1]);
    if (!sw || !ss) return false;
    if (ow) *ow = (const uint8_t *)sw->host_ptr;
    if (os) *os = ss->host_ptr;
    return true;
}

/* Resolves & validates one draft layer + KV pair (L_out may be NULL during pre-alloc validation). */
static bool rt_ls_resolve_draft_layer(RtState *st, int mode, const int64_t *dl, const int64_t *kv2,
                                      const W7LsGeom *g, RtLsDraftLayer *L_out, int64_t *min_blocks) {
    const RtSlot *n1 = rt_lv_slot(st, dl[0], DT_F32, g->d), *n2 = rt_lv_slot(st, dl[9], DT_F32, g->d);
    float *kp = NULL, *vp = NULL;
    int64_t nb = 0;
    const uint8_t *w[7];
    const void *s[7];
    if (!n1 || !n2 || !rt_lv_kv_pair(st, kv2[0], kv2[1], g->nk, g->d_bs, g->hd, &kp, &vp, &nb) ||
        !rt_ls_qslot(st, mode, dl[1], dl[2], g->d, g->d, &w[0], &s[0]) ||
        !rt_ls_qslot(st, mode, dl[3], dl[4], g->kw, g->d, &w[1], &s[1]) ||
        !rt_ls_qslot(st, mode, dl[5], dl[6], g->kw, g->d, &w[2], &s[2]) ||
        !rt_ls_qslot(st, mode, dl[7], dl[8], g->d, g->d, &w[3], &s[3]) ||
        !rt_ls_qslot(st, mode, dl[10], dl[11], g->ff, g->d, &w[4], &s[4]) ||
        !rt_ls_qslot(st, mode, dl[12], dl[13], g->ff, g->d, &w[5], &s[5]) ||
        !rt_ls_qslot(st, mode, dl[14], dl[15], g->d, g->ff, &w[6], &s[6]))
        return false;
    if (L_out) {
        L_out->norm1_w = (const float *)n1->host_ptr;
        L_out->norm2_w = (const float *)n2->host_ptr;
        L_out->qw_q = w[0];
        L_out->sc_q = s[0];
        L_out->qw_k = w[1];
        L_out->sc_k = s[1];
        L_out->qw_v = w[2];
        L_out->sc_v = s[2];
        L_out->qw_o = w[3];
        L_out->sc_o = s[3];
        L_out->qw_g = w[4];
        L_out->sc_g = s[4];
        L_out->qw_u = w[5];
        L_out->sc_u = s[5];
        L_out->qw_d = w[6];
        L_out->sc_d = s[6];
        L_out->k_pool = kp;
        L_out->v_pool = vp;
        L_out->num_blocks = nb;
    }
    if (min_blocks && nb < *min_blocks) *min_blocks = nb;
    return true;
}

/* CPU_LLAMA_SPEC_RUN packed_desc_i64 meta_i32 k_draft max_new: runs optional inline prompt prefill
 * plus all speculative decoding rounds in ONE single RPC with O(1) KV rollback and exact greedy parity.
 * packed_desc_i64 packs [d_desc(19+16*nl), t_desc(17+9*nl), d_kv(2*nl), t_kv(2*nl)] into one upload.
 * Exact KV write extent: when max_new == 1 no post-prefill KV row is written; k_draft == 0 writes no draft KV. */
#define RT_LS_MAX_NEW 65536
_Static_assert(RT_LS_MAX_NEW == 65536 && sizeof(int64_t[8]) == 64, "C9C result ABI");
extern int64_t c9c_spec_result(const uint8_t *, int64_t, uint8_t *, int64_t);

static int64_t rt_ls_result_header(const W7LsState *s, int64_t header[8]) {
    return c9c_spec_result((const uint8_t *)s, sizeof(*s), (uint8_t *)header, 8 * sizeof(*header));
}

static bool rt_op_llama_spec_run(RtState *st, const RtSlot *pack_s, const RtSlot *meta_s,
                                 int64_t k_draft, int64_t max_new, uint64_t *out_h,
                                 char *errcode, char *errbuf, size_t errsz) {
    if (st->is_cuda) return rt_op_err(errcode, errbuf, errsz, "UNSUPPORTED_BACKEND", "CPU_LLAMA_SPEC_RUN is CPU-only");
    if (!pack_s || !meta_s || pack_s->is_cuda || meta_s->is_cuda ||
        pack_s->dtype != DT_I64 || meta_s->dtype != DT_I32 || !pack_s->host_ptr || !meta_s->host_ptr ||
        k_draft < 0 || k_draft >= RT_LV_MAX_M || max_new < 1 || max_new > RT_LS_MAX_NEW)
        return rt_op_err(errcode, errbuf, errsz, "BAD_ARGS", "invalid CPU_LLAMA_SPEC_RUN args");
#if defined(__AVX512F__)
    int64_t has_avx = 1;
#else
    int64_t has_avx = 0;
#endif
    W7LsGeom g;
    int64_t ge = w7cf_ls_validate_geom((const uint8_t *)pack_s->host_ptr, (int64_t)pack_s->nbytes, pack_s->numel,
                                       (const uint8_t *)meta_s->host_ptr, (int64_t)meta_s->nbytes, meta_s->numel,
                                       k_draft, max_new, has_avx, (uint8_t *)&g, sizeof(g));
    if (ge != 0)
        return rt_op_err(errcode, errbuf, errsz,
                         ge == 4 ? "UNSUPPORTED" : (ge <= 3 ? "BAD_SHAPE" : "BAD_ARGS"),
                         "invalid CPU_LLAMA_SPEC_RUN descriptor or metadata");

    const int64_t *DD = (const int64_t *)pack_s->host_ptr;
    const int64_t *TD = DD + 19 + 16 * g.nl;
    const int64_t *dkv = TD + 17 + 9 * g.nl, *tkv = dkv + 2 * g.nl;
    const int32_t *M0 = (const int32_t *)meta_s->host_ptr;
    const int32_t *d_pref = M0 + 9, *t_pref = d_pref + g.d_plen;
    const int32_t *eos_ids = t_pref + g.t_plen, *d_bt = eos_ids + g.n_eos, *t_bt = d_bt + g.d_w;

    /* Validate all model/layer/KV handles and writable block tables BEFORE scratch allocation. */
    const RtSlot *t_emb = rt_lv_slot(st, TD[12], DT_F32, g.vd), *t_fn = rt_lv_slot(st, TD[13], DT_F32, g.d);
    const RtSlot *t_lm = rt_lv_slot(st, TD[14], DT_F32, g.vd);
    const RtSlot *t_cos = rt_lv_slot(st, TD[15], DT_F64, g.tn_hd), *t_sin = rt_lv_slot(st, TD[16], DT_F64, g.tn_hd);
    const RtSlot *d_emb = NULL, *d_fn = NULL, *d_cos = NULL, *d_sin = NULL;
    int d_lm_kind = 0;
    const float *d_lm_fp = NULL, *d_lm_sc = NULL;
    const uint8_t *d_lm_qw = NULL;
    const uint16_t *d_lm_f16 = NULL;
    bool lm_ok = (k_draft == 0);
    if (k_draft > 0) {
        d_emb = rt_lv_slot(st, DD[13], DT_F32, g.vd); d_fn = rt_lv_slot(st, DD[14], DT_F32, g.d);
        d_cos = rt_lv_slot(st, DD[17], DT_F64, g.dn_hd); d_sin = rt_lv_slot(st, DD[18], DT_F64, g.dn_hd);
        if (DD[16] == -1) {
            const RtSlot *dl16 = rt_lv_slot(st, DD[15], DT_F16, g.vd);
            if (dl16) { d_lm_kind = 2; d_lm_f16 = (const uint16_t *)dl16->host_ptr; lm_ok = true; }
        } else if (DD[16] > 0) {
#if defined(__AVX512F__)
            const RtSlot *dlw = rt_lv_slot(st, DD[15], DT_U8, g.vd), *dls = rt_lv_slot(st, DD[16], DT_F32, g.v);
            if (dlw && dls) { d_lm_kind = 1; d_lm_qw = (const uint8_t *)dlw->host_ptr; d_lm_sc = (const float *)dls->host_ptr; lm_ok = true; }
#endif
        } else {
            const RtSlot *dlf = rt_lv_slot(st, DD[15], DT_F32, g.vd);
            if (dlf) { d_lm_kind = 0; d_lm_fp = (const float *)dlf->host_ptr; lm_ok = true; }
        }
    }
    if (!t_emb || !t_fn || !t_lm || !t_cos || !t_sin || !lm_ok ||
        (k_draft > 0 && (!d_emb || !d_fn || !d_cos || !d_sin)))
        return rt_op_err(errcode, errbuf, errsz, "BAD_HANDLE", "invalid model handle in CPU_LLAMA_SPEC_RUN");

    uint64_t kv_ht[8192];
    int64_t ke = w7cf_lv_check_kv_handles((const uint8_t *)tkv, g.nl * 16, g.nl,
                                          (const uint8_t *)dkv, k_draft > 0 ? g.nl * 16 : 0, k_draft > 0 ? 1 : 0,
                                          (uint8_t *)kv_ht, sizeof(kv_ht));
    if (ke != 0)
        return rt_op_err(errcode, errbuf, errsz, ke == 1 ? "BAD_HANDLE" : "BAD_ARGS", "bad or aliased KV pool");

    int64_t t_min_blocks = INT64_MAX, d_min_blocks = INT64_MAX;
    for (int li = 0; li < g.nl; ++li) {
        if (rt_lv_resolve_target_layer(st, TD + 17 + 9 * li, tkv + 2 * li, g.d, g.ff, g.kw,
                                       g.dd, g.kwd, g.ffd, g.nk, g.t_bs, g.hd, false, NULL, &t_min_blocks) != 0 ||
            (k_draft > 0 && !rt_ls_resolve_draft_layer(st, (int)g.d_mode, DD + 19 + 16 * li, dkv + 2 * li,
                                                       &g, NULL, &d_min_blocks)))
            return rt_op_err(errcode, errbuf, errsz, "BAD_HANDLE", "invalid layer/KV in CPU_LLAMA_SPEC_RUN");
    }
    if ((k_draft > 0 && g.d_end > g.d_base && !rt_lv_check_writable_bt(d_bt, g.d_w, g.d_bs, g.d_base, g.d_end, d_min_blocks)) ||
        (g.t_end > g.t_base && !rt_lv_check_writable_bt(t_bt, g.t_w, g.t_bs, g.t_base, g.t_end, t_min_blocks)))
        return rt_op_err(errcode, errbuf, errsz, "BAD_ARGS", "block OOB or aliased");

    rt_pool_init(&st->pool);
    W7LsWsReq wreq = {
        g.d, g.kw, g.ff, g.v, g.hd, k_draft, g.t_plen, g.d_plen, g.d_mode,
        max_new, st->pool.nthreads, (int64_t)sizeof(RtLsDraftSpec), (int64_t)sizeof(RtLvSpec), (int64_t)RT_MAX_SLOT_BYTES
    };
    W7LsWsPlan wp;
    if (!w7cf_ls_plan_workspace((const uint8_t *)&wreq, sizeof(wreq), (uint8_t *)&wp, sizeof(wp)))
        return rt_op_err(errcode, errbuf, errsz, "OVERFLOW", "CPU_LLAMA_SPEC_RUN workspace overflow");

    uint8_t *scr_base = (uint8_t *)rt_qd_scratch(st, (size_t)wp.scr_tot);
    if (!scr_base) return rt_op_err(errcode, errbuf, errsz, "OOM", "CPU_LLAMA_SPEC_RUN scratch");
    RtLsDraftSpec *ds = (RtLsDraftSpec *)(void *)scr_base;
    RtLvSpec *ts = (RtLvSpec *)(void *)(scr_base + wp.sz_ds);
    int64_t *emitted = (int64_t *)(void *)(scr_base + wp.sz_ds + wp.sz_ts);
    uint8_t *p = scr_base + wp.sz_ds + wp.sz_ts + wp.sz_em;

    uint32_t te_u = (uint32_t)g.te_u32, tsc_u = (uint32_t)g.tsc_u32;
    uint32_t de_u = (uint32_t)g.de_u32, dsc_u = (uint32_t)g.dsc_u32;
    memset(ds, 0, offsetof(RtLsDraftSpec, layers) + (size_t)g.nl * sizeof(RtLsDraftLayer));
    if (k_draft > 0) {
        ds->n_layers = (int)g.nl;
        ds->mode = (int)g.d_mode;
        ds->d = g.d;
        ds->ff = g.ff;
        ds->nh = g.nh;
        ds->nk = g.nk;
        ds->hd = g.hd;
        ds->kw = g.kw;
        ds->v = g.v;
        ds->n_pos = g.d_npos;
        ds->width = g.d_w;
        ds->bs = g.d_bs;
        ds->invd = 1.0f / (float)g.d;
        memcpy(&ds->eps, &de_u, 4);
        memcpy(&ds->attn_scale, &dsc_u, 4);
        ds->lm_kind = d_lm_kind;
        ds->lm_fp = d_lm_fp;
        ds->lm_qw = d_lm_qw;
        ds->lm_sc = d_lm_sc;
        ds->lm_f16 = d_lm_f16;
        ds->emb = (const float *)d_emb->host_ptr;
        ds->final_norm_w = (const float *)d_fn->host_ptr;
        ds->cos_tab = (const double *)d_cos->host_ptr;
        ds->sin_tab = (const double *)d_sin->host_ptr;
        ds->bt = d_bt;
    }
    memset(ts, 0, offsetof(RtLvSpec, layers) + (size_t)g.nl * sizeof(RtLvLayer));
    ts->n_layers = (int)g.nl;
    ts->M = 1;
    ts->d = g.d;
    ts->ff = g.ff;
    ts->nh = g.nh;
    ts->nk = g.nk;
    ts->hd = g.hd;
    ts->kw = g.kw;
    ts->v = g.v;
    ts->n_pos = g.t_npos;
    ts->width = g.t_w;
    ts->bs = g.t_bs;
    ts->invd = 1.0f / (float)g.d;
    memcpy(&ts->eps, &te_u, 4);
    memcpy(&ts->attn_scale, &tsc_u, 4);
    ts->emb = (const float *)t_emb->host_ptr;
    ts->final_norm_w = (const float *)t_fn->host_ptr;
    ts->lm_w = (const float *)t_lm->host_ptr;
    ts->cos_tab = (const double *)t_cos->host_ptr;
    ts->sin_tab = (const double *)t_sin->host_ptr;
    ts->bt = t_bt;
    for (int li = 0; li < g.nl; ++li) {
        (void)rt_lv_resolve_target_layer(st, TD + 17 + 9 * li, tkv + 2 * li, g.d, g.ff, g.kw,
                                         g.dd, g.kwd, g.ffd, g.nk, g.t_bs, g.hd, false, &ts->layers[li], NULL);
        if (k_draft > 0)
            (void)rt_ls_resolve_draft_layer(st, ds->mode, DD + 19 + 16 * li, dkv + 2 * li, &g, &ds->layers[li], NULL);
    }

    float *buf_x = (float *)(void *)p; p += wp.sz_md;
    float *buf_h = (float *)(void *)p; p += wp.sz_md;
    float *buf_r = (float *)(void *)p; p += wp.sz_md;
    float *buf_q = (float *)(void *)p; p += wp.sz_md;
    float *buf_att = (float *)(void *)p; p += wp.sz_md;
    float *buf_k = (float *)(void *)p; p += wp.sz_mk;
    float *buf_v = (float *)(void *)p; p += wp.sz_mk;
    float *buf_mlp = (float *)(void *)p; p += wp.sz_mf;
    float *buf_lg = (float *)(void *)p; p += wp.sz_lg;
    float *buf_ub = wp.sz_ub ? (float *)(void *)p : NULL; p += wp.sz_ub;
    int8_t *buf_qad = (int8_t *)p; p += wp.sz_qad;
    float *buf_dad = (float *)(void *)p; p += wp.sz_dad;
    int32_t *buf_cod = (int32_t *)(void *)p; p += wp.sz_dad;
    int8_t *buf_qaf = (int8_t *)p; p += wp.sz_qaf;
    float *buf_daf = (float *)(void *)p; p += wp.sz_daf;
    int32_t *buf_cof = (int32_t *)(void *)p; p += wp.sz_daf;
    float *buf_as = wp.sz_as ? (float *)(void *)p : NULL; p += wp.sz_as;
    double *buf_af = wp.sz_af ? (double *)(void *)p : NULL; p += wp.sz_af;

    RtLsDraftCtx dctx;
    memset(&dctx, 0, sizeof(dctx));
    dctx.ds = ds;
    dctx.tier = rt_qd_tier();
    dctx.x = buf_x;
    dctx.h = buf_h;
    dctx.r = buf_r;
    dctx.q = buf_q;
    dctx.att = buf_att;
    dctx.k = buf_k;
    dctx.v = buf_v;
    dctx.mlp = buf_mlp;
    dctx.u_buf = buf_ub;
    dctx.qa_d = buf_qad;
    dctx.da_d = buf_dad;
    dctx.corr_d = buf_cod;
    dctx.qa_ff = buf_qaf;
    dctx.da_ff = buf_daf;
    dctx.corr_ff = buf_cof;
    dctx.attn_scratch = buf_as;
    dctx.attn_scratch_f64 = buf_af;

    RtLvCtx tctx;
    memset(&tctx, 0, sizeof(tctx));
    tctx.sp = ts;
    tctx.x = buf_x;
    tctx.h = buf_h;
    tctx.r = buf_r;
    tctx.q = buf_q;
    tctx.att = buf_att;
    tctx.k = buf_k;
    tctx.v = buf_v;
    tctx.mlp = buf_mlp;
    tctx.logits = buf_lg;
    tctx.attn_scratch = buf_as;
    tctx.attn_scratch_f64 = buf_af;

    RtLsSpecLoop loop;
    memset(&loop, 0, sizeof(loop));
    loop.dctx = &dctx;
    loop.tctx = &tctx;
    loop.ts = ts;
    loop.d_pref = d_pref;
    loop.t_pref = t_pref;
    loop.eos_ids = eos_ids;
    loop.d_plen = g.d_plen;
    loop.t_plen = g.t_plen;
    loop.n_eos = g.n_eos;
    loop.t_w = g.t_w;
    loop.emitted = emitted;
    loop.st.pending0 = g.pending0;
    loop.st.base_pos = g.base_pos;
    loop.st.d_base = g.d_base;
    loop.st.t_base = g.t_base;
    loop.st.k_draft = k_draft;
    loop.st.max_new = max_new;
    loop.st.t_bs = g.t_bs;
    atomic_init(&tctx.bar.arrived, 0);
    atomic_init(&tctx.bar.gen, 0u);
    atomic_init(&tctx.bar.waiters, 0u);

    if (wp.nt == 1) rt_ls_spec_worker(&loop, 0, 1);
    else rt_pool_run(&st->pool, (int)wp.nt, rt_ls_spec_worker, &loop);

    int64_t header[8];
    int64_t n = rt_ls_result_header(&loop.st, header);
    if (n < 0) return rt_op_err(errcode, errbuf, errsz, "OVERFLOW", "CPU_LLAMA_SPEC_RUN workspace overflow");
    int out_slot = rt_alloc_slot_ex(st, DT_I64, 8 + n, false, out_h, errbuf, errsz);
    if (out_slot < 0) return rt_op_err(errcode, NULL, 0, "OOM", "");
    int64_t *o = (int64_t *)st->slots[out_slot].host_ptr;
    memcpy(o, header, sizeof(header));
    if (loop.st.status == 0) memcpy(o + 8, emitted, (size_t)loop.st.n_emit * sizeof(int64_t));
    return true;
}

#if defined(__clang__)
#pragma float_control(pop)
#elif defined(__GNUC__)
#pragma GCC pop_options
#endif

#endif /* ALIEN_ML_RT_CPU_FUSED_OPS_H */
