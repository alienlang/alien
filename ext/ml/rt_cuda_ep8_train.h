#ifndef ALIEN_ML_RT_CUDA_EP8_TRAIN_H
#define ALIEN_ML_RT_CUDA_EP8_TRAIN_H

/* -------------------------------------------------------------------------
 * 8-GPU Expert Parallelism (EP=1..16) Differentiable MoE Training & QLoRA
 * Extensions for alien-ml-rt:
 *   - Exact FP32 Top-K routing (E <= 256, K <= 16) with optional top-K renorm,
 *     Switch-Transformer auxiliary load-balancing loss + exact backward, and
 *     DeepSeek-style Auxiliary-Loss-Free dynamic routing bias updates.
 *   - True variable-length NCCL All-to-All (ncclGroupStart/Send/Recv/End, zero
 *     padding waste) for both Forward (dispatch + combine) and Backward
 *     (d_out dispatch + d_x combine), with hardware-timed comm telemetry.
 *   - Stacked per-rank W4A16 frozen base experts + BF16/FP32 LoRA (gate/up/down)
 *     using vectorized W4->BF16 dequantization + cuBLAS Tensor Core GEMMs
 *     (CUBLAS_COMPUTE_32F) and fused SwiGLU fwd/bwd in a single RPC per layer.
 *   - Bulk sharded safetensors expert W4 loader (streams & quantizes only
 *     experts [e_start .. e_start + E_local - 1] in 1 RPC per layer).
 *
 * RPC verbs (rt_cuda_ep8t_try_dispatch):
 *   EP8T_PREPARE
 *   EP8T_COMM_STATS reset
 *   EP8T_LOAD_MOE_SHARD_W4 fid layer e_start E_local I D g_c g_s u_c u_s d_c d_s
 *   EP8T_W4_QUANT_SYNTH w_src codes_u32 scales_f32 N K
 *   EP8T_AUXFREE_BIAS_UPD counts_i32 bias_f32 E gamma max_abs
 *   EP8T_MOE_EP_FWD pg_id seq plan_slot cache_bwd x_in w_router bias_h
 *                   g_c g_s u_c u_s d_c d_s ga16 gb16 ua16 ub16 da16 db16
 *                   ws_probs ws_ids ws_wts ws_perm ws_inv ws_ret out_y
 *                   aux_loss_out gcounts_out T D I E K_top rank lora_alpha
 *                   norm_topk aux_alpha
 *   EP8T_MOE_EP_BWD pg_id seq plan_slot x_in w_router dy_in
 *                   g_c g_s u_c u_s d_c d_s ga16 gb16 ua16 ub16 da16 db16
 *                   ws_probs ws_ids ws_wts ws_perm ws_ret
 *                   dx_out dw_router dga dgb dua dub dda ddb
 *                   T D I E K_top rank lora_alpha norm_topk aux_alpha
 *
 * Pure-Alien PTX emitted into build-time overlay rt_cuda_ep8_train_ptx.h
 * by ext/ml/kernels/emit_ml_ptx.aln (source: ext/ml/kernels/emit_ep8_train.aln;
 * 14 .visible .entry kernels, PTX 7.0 sm_80, 0 .local, 0 spills, 0 B stack).
 * ------------------------------------------------------------------------- */

#include "rt_common.h"
#include <stddef.h>

#ifdef ALIEN_ML_HAVE_GENERATED_PTX
#include "rt_cuda_ep8_train_ptx.h"
#endif

#define RT_EP8T_MAX_WORLD 16
#define RT_EP8T_MAX_EXPERTS 256
#define RT_EP8T_MAX_PLANS 64
#define RT_EP8T_MAX_EV 512
#define RT_EP8T_ERR(code, fmt, ...) \
    do { strcpy(errcode, (code)); snprintf(errbuf, errsz, fmt, ##__VA_ARGS__); } while (0)

typedef struct {
    CUdeviceptr ptr;
    size_t cap;
} RtEp8tBuf;

enum {
    RT_EP8T_SCR_LOGITS = 0,
    RT_EP8T_SCR_SRC_OFFS,
    RT_EP8T_SCR_SPANS,
    RT_EP8T_SCR_SEND,
    RT_EP8T_SCR_RECV,
    RT_EP8T_SCR_WTMP,
    RT_EP8T_SCR_HTMP,
    RT_EP8T_SCR_GTMP,
    RT_EP8T_SCR_LX,
    RT_EP8T_SCR_LY,
    RT_EP8T_SCR_GATE,
    RT_EP8T_SCR_UP,
    RT_EP8T_SCR_ACT,
    RT_EP8T_SCR_DWTS,
    RT_EP8T_SCR_DRET,
    RT_EP8T_SCR_DLOGITS,
    RT_EP8T_SCR_GCNT,
    RT_EP8T_SCR_DRECV,
    RT_EP8T_SCR_LDY,
    RT_EP8T_SCR_LDX,
    RT_EP8T_SCR_DACT,
    RT_EP8T_SCR_DGATE,
    RT_EP8T_SCR_DUP,
    RT_EP8T_SCR_DSEND,
    RT_EP8T_SCR_COUNT
};

/* Flat C-ABI descriptors pinned to struct-layout definitions in rt_ep8_train_leaves.aln. */
typedef struct {
    int64_t dev_ptr, numel, nbytes, dtype, present;
} RtEp8SlotDesc;
typedef struct {
    int64_t w, t_tok, d, inter, e, k, r, norm_topk, flags;
} RtEp8DimsDesc;
typedef struct {
    int64_t op, d[7];
} RtEp8SimpleReq;
typedef struct {
    int64_t v[7], err;
} RtEp8SimplePlan;
typedef struct {
    int64_t is_bwd, w, rank, t_tok, d, inter, e, k, r, norm_topk, flags, pl_valid, pl_has_cache, pl_key_ok;
} RtEp8MoeReq;
typedef struct {
    int64_t e_local, tk, g_cw, g_sc, d_cw, d_sc, logits_bytes, send_bytes, route_gx, n_rd, n_ri, err;
} RtEp8MoePlan;
typedef struct {
    int64_t w, rank, e, e_local, d, inter, has_batched_gemm;
} RtEp8PlanCfg;

typedef struct {
    int64_t total_recv, c_max, batched, n_spans, local_rows;
    int64_t recv_bytes, local_d_bytes, inter_bytes, wtmp_bytes, swiglu_gx, err;
    int32_t send_cnt[RT_EP8T_MAX_WORLD];
    int32_t send_off[RT_EP8T_MAX_WORLD];
    int32_t recv_cnt[RT_EP8T_MAX_WORLD];
    int32_t recv_off[RT_EP8T_MAX_WORLD];
    int32_t exp_offs[RT_EP8T_MAX_EXPERTS + 1];
    int32_t src_offs[RT_EP8T_MAX_EXPERTS + 1];
    int32_t global_counts[RT_EP8T_MAX_EXPERTS];
    int32_t exp_cur[RT_EP8T_MAX_EXPERTS];
    uint32_t spans[RT_EP8T_MAX_WORLD * RT_EP8T_MAX_EXPERTS * 3];
} RtEp8tSched;

_Static_assert(sizeof(RtEp8SlotDesc) == 40 && offsetof(RtEp8SlotDesc, dev_ptr) == 0 &&
                   offsetof(RtEp8SlotDesc, numel) == 8 && offsetof(RtEp8SlotDesc, nbytes) == 16 &&
                   offsetof(RtEp8SlotDesc, dtype) == 24 && offsetof(RtEp8SlotDesc, present) == 32 &&
                   sizeof(RtEp8DimsDesc) == 72 && offsetof(RtEp8DimsDesc, w) == 0 &&
                   offsetof(RtEp8DimsDesc, t_tok) == 8 && offsetof(RtEp8DimsDesc, d) == 16 &&
                   offsetof(RtEp8DimsDesc, inter) == 24 && offsetof(RtEp8DimsDesc, e) == 32 &&
                   offsetof(RtEp8DimsDesc, k) == 40 && offsetof(RtEp8DimsDesc, r) == 48 &&
                   offsetof(RtEp8DimsDesc, norm_topk) == 56 && offsetof(RtEp8DimsDesc, flags) == 64 &&
                   sizeof(RtEp8SimpleReq) == 64 && offsetof(RtEp8SimpleReq, op) == 0 &&
                   offsetof(RtEp8SimpleReq, d) == 8 && sizeof(RtEp8SimplePlan) == 64 &&
                   offsetof(RtEp8SimplePlan, v) == 0 && offsetof(RtEp8SimplePlan, err) == 56 &&
                   sizeof(RtEp8MoeReq) == 112 && offsetof(RtEp8MoeReq, is_bwd) == 0 &&
                   offsetof(RtEp8MoeReq, w) == 8 && offsetof(RtEp8MoeReq, rank) == 16 &&
                   offsetof(RtEp8MoeReq, t_tok) == 24 && offsetof(RtEp8MoeReq, d) == 32 &&
                   offsetof(RtEp8MoeReq, inter) == 40 && offsetof(RtEp8MoeReq, e) == 48 &&
                   offsetof(RtEp8MoeReq, k) == 56 && offsetof(RtEp8MoeReq, r) == 64 &&
                   offsetof(RtEp8MoeReq, norm_topk) == 72 && offsetof(RtEp8MoeReq, flags) == 80 &&
                   offsetof(RtEp8MoeReq, pl_valid) == 88 && offsetof(RtEp8MoeReq, pl_has_cache) == 96 &&
                   offsetof(RtEp8MoeReq, pl_key_ok) == 104 && sizeof(RtEp8MoePlan) == 96 &&
                   offsetof(RtEp8MoePlan, e_local) == 0 && offsetof(RtEp8MoePlan, tk) == 8 &&
                   offsetof(RtEp8MoePlan, g_cw) == 16 && offsetof(RtEp8MoePlan, g_sc) == 24 &&
                   offsetof(RtEp8MoePlan, d_cw) == 32 && offsetof(RtEp8MoePlan, d_sc) == 40 &&
                   offsetof(RtEp8MoePlan, logits_bytes) == 48 && offsetof(RtEp8MoePlan, send_bytes) == 56 &&
                   offsetof(RtEp8MoePlan, route_gx) == 64 && offsetof(RtEp8MoePlan, n_rd) == 72 &&
                   offsetof(RtEp8MoePlan, n_ri) == 80 && offsetof(RtEp8MoePlan, err) == 88 &&
                   sizeof(RtEp8PlanCfg) == 56 && offsetof(RtEp8PlanCfg, w) == 0 &&
                   offsetof(RtEp8PlanCfg, rank) == 8 && offsetof(RtEp8PlanCfg, e) == 16 &&
                   offsetof(RtEp8PlanCfg, e_local) == 24 && offsetof(RtEp8PlanCfg, d) == 32 &&
                   offsetof(RtEp8PlanCfg, inter) == 40 && offsetof(RtEp8PlanCfg, has_batched_gemm) == 48 &&
                   sizeof(RtEp8tSched) == 53600 && offsetof(RtEp8tSched, total_recv) == 0 &&
                   offsetof(RtEp8tSched, c_max) == 8 && offsetof(RtEp8tSched, batched) == 16 &&
                   offsetof(RtEp8tSched, n_spans) == 24 && offsetof(RtEp8tSched, local_rows) == 32 &&
                   offsetof(RtEp8tSched, recv_bytes) == 40 && offsetof(RtEp8tSched, local_d_bytes) == 48 &&
                   offsetof(RtEp8tSched, inter_bytes) == 56 && offsetof(RtEp8tSched, wtmp_bytes) == 64 &&
                   offsetof(RtEp8tSched, swiglu_gx) == 72 && offsetof(RtEp8tSched, err) == 80 &&
                   offsetof(RtEp8tSched, send_cnt) == 88 && offsetof(RtEp8tSched, send_off) == 152 &&
                   offsetof(RtEp8tSched, recv_cnt) == 216 && offsetof(RtEp8tSched, recv_off) == 280 &&
                   offsetof(RtEp8tSched, exp_offs) == 344 && offsetof(RtEp8tSched, src_offs) == 1372 &&
                   offsetof(RtEp8tSched, global_counts) == 2400 && offsetof(RtEp8tSched, exp_cur) == 3424 &&
                   offsetof(RtEp8tSched, spans) == 4448,
               "RtEp8 flat descriptor layout mismatch");
_Static_assert(DT_F32 == 0 && DT_I32 == 2 && DT_U32 == 3 && DT_BF16 == 8 && RT_EP8T_MAX_WORLD == 16 &&
                   RT_EP8T_MAX_EXPERTS == 256 && RT_EP8T_MAX_PLANS == 64 && RT_EP8T_MAX_EV == 512 &&
                   RT_EP8T_SCR_COUNT == 24 && RT_EP8T_SCR_SPANS == 2 && RT_EP8T_SCR_RECV == 4 &&
                   RT_EP8T_SCR_WTMP == 5 && RT_EP8T_SCR_HTMP == 6 && RT_EP8T_SCR_GTMP == 7 && RT_EP8T_SCR_LX == 8 &&
                   RT_EP8T_SCR_LY == 9 && RT_EP8T_SCR_GATE == 10 && RT_EP8T_SCR_UP == 11 && RT_EP8T_SCR_ACT == 12 &&
                   RT_EP8T_SCR_DWTS == 13 && RT_EP8T_SCR_DRET == 14 && RT_EP8T_SCR_DLOGITS == 15 &&
                   RT_EP8T_SCR_GCNT == 16 && RT_EP8T_SCR_DRECV == 17 && RT_EP8T_SCR_LDY == 18 &&
                   RT_EP8T_SCR_LDX == 19 && RT_EP8T_SCR_DACT == 20 && RT_EP8T_SCR_DGATE == 21 &&
                   RT_EP8T_SCR_DUP == 22 && RT_EP8T_SCR_DSEND == 23 && RT_MAX_SLOT_BYTES == UINT64_C(68719476736),
               "EP8T leaf constants mismatch");

#ifndef ALIEN_ML_HAVE_W8D_NCCL_TP_EP_LEAVES
#error "ext/ml/rt_cuda_ep8_train.h requires -DALIEN_ML_HAVE_W8D_NCCL_TP_EP_LEAVES + rt_w8d_nccl_tp_ep_leaves_c.o"
#endif

#ifndef ALIEN_ML_RT_W8D_SPAN_DEFINED
#define ALIEN_ML_RT_W8D_SPAN_DEFINED 1
typedef struct {
    uint32_t off, slen;
} RtW8dSpan;
_Static_assert(sizeof(RtW8dSpan) == 8 && offsetof(RtW8dSpan, off) == 0 && offsetof(RtW8dSpan, slen) == 4,
               "RtW8dSpan layout");
#endif

typedef struct {
    int64_t kind;
    uint64_t a, b, c;
    int64_t sa, sb, sc, m, n, k, flags, ab_bits;
} RtW8dEp8Op;
typedef struct {
    int64_t to;
    uint64_t send_ptr;
    int64_t send_numel, from;
    uint64_t recv_ptr;
    int64_t recv_numel;
} RtW8dEp8A2aOp;
_Static_assert(sizeof(RtW8dEp8Op) == 96 && offsetof(RtW8dEp8Op, kind) == 0 && offsetof(RtW8dEp8Op, a) == 8 &&
                   offsetof(RtW8dEp8Op, b) == 16 && offsetof(RtW8dEp8Op, c) == 24 && offsetof(RtW8dEp8Op, sa) == 32 &&
                   offsetof(RtW8dEp8Op, sb) == 40 && offsetof(RtW8dEp8Op, sc) == 48 && offsetof(RtW8dEp8Op, m) == 56 &&
                   offsetof(RtW8dEp8Op, n) == 64 && offsetof(RtW8dEp8Op, k) == 72 &&
                   offsetof(RtW8dEp8Op, flags) == 80 && offsetof(RtW8dEp8Op, ab_bits) == 88 &&
                   sizeof(RtW8dEp8A2aOp) == 48 && offsetof(RtW8dEp8A2aOp, to) == 0 &&
                   offsetof(RtW8dEp8A2aOp, send_ptr) == 8 && offsetof(RtW8dEp8A2aOp, send_numel) == 16 &&
                   offsetof(RtW8dEp8A2aOp, from) == 24 && offsetof(RtW8dEp8A2aOp, recv_ptr) == 32 &&
                   offsetof(RtW8dEp8A2aOp, recv_numel) == 40,
               "W8D EP8 flat struct layout mismatch");

extern int64_t w8d_ep8_collect_cleanup(uint8_t *st, int64_t slen, int64_t mode_pi, uint8_t *out_bufs, int64_t blen,
                                       uint8_t *out_evs, int64_t elen);
extern int64_t w8d_ep8_plan_buf_reqs(const uint8_t *pl, int64_t pllen, const uint8_t *cfg, int64_t clen, uint8_t *out,
                                     int64_t olen);
extern int64_t w8d_ep8_build_proj_ops(const uint8_t *pl, int64_t pllen, const uint8_t *ctx, int64_t clen,
                                      const uint8_t *slots_ptrs, int64_t splen, uint8_t *out, int64_t olen);
extern int64_t w8d_ep8_plan_a2av(const uint8_t *meta, int64_t mlen, const uint8_t *cnts_offs, int64_t clen,
                                 uint8_t *out, int64_t olen);
extern int64_t w8d_ep8_plan_shard_load(const uint8_t *req, int64_t rlen, uint8_t *out_job, int64_t jlen,
                                       uint8_t *out_name, int64_t nlen);
extern int64_t w8d_ep8_plan_key_init(uint8_t *pl, int64_t pllen, const uint8_t *req, int64_t rlen, int64_t mode,
                                     uint8_t *out, int64_t olen);
extern int64_t w8d_ep8_parse_moe_scalars(int64_t is_bwd, const uint8_t *flat, int64_t flen, const uint8_t *spans,
                                         int64_t slen, uint8_t *out, int64_t olen);
extern int64_t w8d_ep8_plan_klaunch(int64_t op, const uint8_t *ptrs, int64_t plen, const uint8_t *sc, int64_t slen,
                                    uint8_t *out, int64_t olen);

#ifndef ALIEN_ML_HAVE_W3D_LEAVES
#error "ext/ml/rt_cuda_ep8_train.h requires -DALIEN_ML_HAVE_W3D_LEAVES + rt_ep8_train_leaves.o"
#endif
extern int64_t ep8_as_classify_verb(const uint8_t *v, int64_t n, int64_t ntoks);
extern int64_t ep8_as_a2a_xfer_bytes(const uint8_t *send_cnt, int64_t slen, int64_t w, int64_t rank, int64_t d);
extern int64_t ep8_as_buf_grow(int64_t need, uint8_t *out, int64_t olen);
extern int64_t ep8_as_dequant_gx(int64_t n, int64_t k);
extern int64_t ep8_as_plan_simple(const uint8_t *req, int64_t rlen, const uint8_t *slots, int64_t slen, uint8_t *plan,
                                  int64_t plen);
extern int64_t ep8_as_validate_moe(const uint8_t *req, int64_t rlen, const uint8_t *slots, int64_t slen, uint8_t *plan,
                                   int64_t plen);
extern int64_t ep8_as_build_plan(const uint8_t *cfg, int64_t clen, const uint8_t *counts, int64_t cnt_len,
                                 uint8_t *sched, int64_t slen);

typedef struct {
    bool valid, has_cache, has_comm_cache;
    int W, rank, E, E_local, T, D, I, K;
    union {
        RtEp8tSched sched;
        struct {
            int64_t total_recv, c_max, batched, n_spans, local_rows;
            int64_t recv_bytes, local_d_bytes, inter_bytes, wtmp_bytes, swiglu_gx, err;
            int32_t send_cnt[RT_EP8T_MAX_WORLD], send_off[RT_EP8T_MAX_WORLD];
            int32_t recv_cnt[RT_EP8T_MAX_WORLD], recv_off[RT_EP8T_MAX_WORLD];
            int32_t exp_offs[RT_EP8T_MAX_EXPERTS + 1], src_offs[RT_EP8T_MAX_EXPERTS + 1];
            int32_t global_counts[RT_EP8T_MAX_EXPERTS], exp_cur[RT_EP8T_MAX_EXPERTS];
            uint32_t spans[RT_EP8T_MAX_WORLD * RT_EP8T_MAX_EXPERTS * 3];
        };
    };
    RtEp8tBuf c_local_x, c_gate, c_up, c_act;
    RtEp8tBuf c_recv, c_ret, c_probs, c_ids, c_wts, c_perm;
} RtEp8tPlan;

typedef struct {
    CUmodule mod;
    CUfunction fns[14];
    RtEp8tPlan plans[RT_EP8T_MAX_PLANS];
    RtEp8tBuf scr[RT_EP8T_SCR_COUNT];
    CUevent ev_start[RT_EP8T_MAX_EV], ev_end[RT_EP8T_MAX_EV];
    int ev_count;
    double a2a_ms;
    uint64_t a2a_bytes, a2a_calls;
    const RtState *owner;
    CUcontext ctx;
} RtEp8tState;

static RtEp8tState g_ep8t;
_Static_assert(sizeof(RtEp8tBuf) == 16 && offsetof(RtEp8tBuf, ptr) == 0 && offsetof(RtEp8tBuf, cap) == 8 &&
                   sizeof(RtEp8tPlan) == 53800 && offsetof(RtEp8tPlan, valid) == 0 &&
                   offsetof(RtEp8tPlan, has_cache) == 1 && offsetof(RtEp8tPlan, has_comm_cache) == 2 &&
                   offsetof(RtEp8tPlan, W) == 4 && offsetof(RtEp8tPlan, rank) == 8 && offsetof(RtEp8tPlan, E) == 12 &&
                   offsetof(RtEp8tPlan, E_local) == 16 && offsetof(RtEp8tPlan, T) == 20 &&
                   offsetof(RtEp8tPlan, D) == 24 && offsetof(RtEp8tPlan, I) == 28 && offsetof(RtEp8tPlan, K) == 32 &&
                   offsetof(RtEp8tPlan, sched) == 40 && offsetof(RtEp8tPlan, c_max) == 48 &&
                   offsetof(RtEp8tPlan, batched) == 56 && offsetof(RtEp8tPlan, n_spans) == 64 &&
                   offsetof(RtEp8tPlan, local_rows) == 72 && offsetof(RtEp8tPlan, recv_bytes) == 80 &&
                   offsetof(RtEp8tPlan, local_d_bytes) == 88 && offsetof(RtEp8tPlan, inter_bytes) == 96 &&
                   offsetof(RtEp8tPlan, wtmp_bytes) == 104 && offsetof(RtEp8tPlan, exp_offs) == 384 &&
                   offsetof(RtEp8tPlan, c_local_x) == 53640 && offsetof(RtEp8tPlan, c_gate) == 53656 &&
                   offsetof(RtEp8tPlan, c_up) == 53672 && offsetof(RtEp8tPlan, c_act) == 53688 &&
                   offsetof(RtEp8tPlan, c_recv) == 53704 && offsetof(RtEp8tPlan, c_ret) == 53720 &&
                   offsetof(RtEp8tPlan, c_probs) == 53736 && offsetof(RtEp8tPlan, c_ids) == 53752 &&
                   offsetof(RtEp8tPlan, c_wts) == 53768 && offsetof(RtEp8tPlan, c_perm) == 53784 &&
                   sizeof(RtEp8tState) == 3451944 && offsetof(RtEp8tState, plans) == 120 &&
                   offsetof(RtEp8tState, scr) == 3443320 && offsetof(RtEp8tState, ev_start) == 3443704 &&
                   offsetof(RtEp8tState, ev_end) == 3447800 && offsetof(RtEp8tState, ev_count) == 3451896,
               "W8D RtEp8tState layout mismatch");

static void rt_ep8t_pack_slot(const RtSlot *s, RtEp8SlotDesc *d) {
    if (!s) {
        memset(d, 0, sizeof(*d));
        return;
    }
    d->dev_ptr = (int64_t)(uint64_t)s->dev_ptr;
    d->numel = s->numel;
    d->nbytes = (int64_t)(uint64_t)s->nbytes;
    d->dtype = (int64_t)s->dtype;
    d->present = 1;
}

static CUresult rt_ep8t_h2d_async(RtState *st, CUdeviceptr dst, const void *src, size_t n) {
    return st->cu.cuMemcpyHtoDAsync_v2 ? st->cu.cuMemcpyHtoDAsync_v2(dst, src, n, st->cu.stream)
                                       : st->cu.cuMemcpyHtoD_v2(dst, src, n);
}

static CUresult rt_ep8t_d2h_sync(RtState *st, void *dst, CUdeviceptr src, size_t n) {
    if (st->cu.cuMemcpyDtoHAsync_v2) {
        CUresult r = st->cu.cuMemcpyDtoHAsync_v2(dst, src, n, st->cu.stream);
        return r != CUDA_SUCCESS ? r : rt_cuda_sync(st);
    }
    CUresult r = rt_cuda_sync(st);
    return r != CUDA_SUCCESS ? r : st->cu.cuMemcpyDtoH_v2(dst, src, n);
}

static CUresult rt_ep8t_d2d_async(RtState *st, CUdeviceptr dst, CUdeviceptr src, size_t n) {
    if (st->cu.cuMemcpyDtoDAsync_v2) return st->cu.cuMemcpyDtoDAsync_v2(dst, src, n, st->cu.stream);
    if (st->cu.cuMemcpyDtoD_v2) {
        CUresult r = rt_cuda_sync(st);
        return r != CUDA_SUCCESS ? r : st->cu.cuMemcpyDtoD_v2(dst, src, n);
    }
    return (CUresult)801;
}

static bool rt_ep8t_buf_ensure(RtState *st, RtEp8tBuf *b, size_t need, CUdeviceptr *out) {
    uint64_t sz[2] = {0, 0};
    if (ep8_as_buf_grow((int64_t)need, (uint8_t *)sz, (int64_t)sizeof(sz)) != 0) return false;
    size_t want = (size_t)sz[0], grow = (size_t)sz[1];
    if (b->ptr && b->cap >= want) {
        *out = b->ptr;
        return true;
    }
    if (b->ptr) {
        (void)rt_cuda_sync(st);
        rt_cuda_free_dev(st, b->ptr, b->cap);
        b->ptr = 0;
        b->cap = 0;
    }
    size_t alloc = 0;
    CUdeviceptr p = 0;
    if (!rt_cuda_alloc_dev(st, grow, &p, &alloc) && !rt_cuda_alloc_dev(st, want, &p, &alloc)) return false;
    b->ptr = p;
    b->cap = alloc;
    *out = p;
    return true;
}

static void rt_ep8t_buf_free(RtState *st, RtEp8tBuf *b) {
    if (b->ptr && st && st->is_cuda && st->cu.loaded) rt_cuda_free_dev(st, b->ptr, b->cap);
    b->ptr = 0;
    b->cap = 0;
}

static void rt_ep8t_drain_a2a_events(RtState *st) {
    if (g_ep8t.ev_count <= 0) return;
    if (st && st->is_cuda && st->cu.loaded && st->cu.cuEventSynchronize && st->cu.cuEventElapsedTime) {
        (void)st->cu.cuEventSynchronize(g_ep8t.ev_end[g_ep8t.ev_count - 1]);
        for (int i = 0; i < g_ep8t.ev_count; ++i) {
            float ms = 0.0f;
            if (st->cu.cuEventElapsedTime(&ms, g_ep8t.ev_start[i], g_ep8t.ev_end[i]) == CUDA_SUCCESS && ms >= 0.0f)
                g_ep8t.a2a_ms += (double)ms;
        }
    }
    g_ep8t.ev_count = 0;
}

static void rt_ep8t_do_cleanup(RtState *st, int mode, int plan_idx, bool do_sync) {
    RtEp8tBuf bufs[664];
    CUevent evs[1024];
    int64_t packed = w8d_ep8_collect_cleanup((uint8_t *)&g_ep8t, (int64_t)sizeof(g_ep8t),
                                             (int64_t)mode | ((int64_t)plan_idx << 8), (uint8_t *)bufs,
                                             (int64_t)sizeof(bufs), (uint8_t *)evs, mode == 4 ? (int64_t)sizeof(evs) : 0);
    if (packed < 0) return;
    int64_t nb = packed & ((1LL << 20) - 1), ne = (packed >> 20) & ((1LL << 20) - 1), any = (packed >> 40) & 1;
    bool cu_ok = st && st->is_cuda && st->cu.loaded && !st->poisoned;
    if (do_sync && any && cu_ok) (void)rt_cuda_sync(st);
    if (cu_ok && st->cu.cuEventDestroy_v2) {
        for (int64_t i = 0; i < ne; ++i) (void)st->cu.cuEventDestroy_v2(evs[i]);
    }
    for (int64_t i = 0; i < nb; ++i) rt_ep8t_buf_free(st, &bufs[i]);
}

static void rt_ep8t_free_plan_comm_cache(RtState *st, RtEp8tPlan *pl) {
    if (pl) rt_ep8t_do_cleanup(st, 0, (int)(pl - g_ep8t.plans), false);
}

static void rt_ep8t_release_all_caches(RtState *st) { rt_ep8t_do_cleanup(st, 2, 0, true); }

static void rt_ep8t_release_idle_comm_caches(RtState *st) { rt_ep8t_do_cleanup(st, 3, 0, true); }

static void rt_ep8t_shutdown(RtState *st) {
    if (g_ep8t.owner && g_ep8t.owner != st) return;
    bool cap_blocked = st && (st->cu.is_capturing || st->cu.capture_stuck);
    if (st && st->is_cuda && st->cu.loaded && !st->poisoned && !cap_blocked) {
        rt_ep8t_drain_a2a_events(st);
        rt_ep8t_do_cleanup(st, 4, 0, false);
        if (g_ep8t.mod && st->cu.cuModuleUnload) (void)st->cu.cuModuleUnload(g_ep8t.mod);
    } else if (cap_blocked && g_ep8t.mod) {
        (void)rt_cublas_defer_stuck_handle((void *)g_ep8t.mod);
    }
    memset(&g_ep8t, 0, sizeof(g_ep8t));
}

static bool rt_ep8t_ensure_module(RtState *st, char *errcode, char *errbuf, size_t errsz) {
    if (g_ep8t.mod) {
        if ((!g_ep8t.owner || g_ep8t.owner == st) && (!g_ep8t.ctx || g_ep8t.ctx == st->cu.ctx)) return true;
        RT_EP8T_ERR("ERR_BUSY", "EP8T module is currently owned by another live session");
        return false;
    }
    if (!st || !st->is_cuda || !st->cu.loaded || st->cu.is_mock || !rt_l3_supported(st)) {
        RT_EP8T_ERR("ERR_UNSUPPORTED", "EP8T kernels require an sm_80+ CUDA device");
        return false;
    }
#ifndef ALIEN_ML_HAVE_GENERATED_PTX
    RT_EP8T_ERR("ERR_NO_CUDA", "EP8T built without generated PTX overlay");
    return false;
#else
    CUmodule mod = NULL;
    CUresult r = st->cu.cuModuleLoadDataEx(&mod, RT_EP8T_PTX, 0, NULL, NULL);
    if (r != CUDA_SUCCESS) {
        RT_EP8T_ERR("ERR_CUDA", "cuModuleLoadDataEx(ep8t) failed: %d", (int)r);
        return false;
    }
    static const char *const names[14] = {"ep8t_route_fwd",        "ep8t_route_bwd",        "ep8t_aux_loss_calc",
                                          "ep8t_auxfree_bias_upd", "ep8t_build_perm",       "ep8t_gather_rows_bf16",
                                          "ep8t_copy_spans_bf16",  "ep8t_combine_fwd_bf16", "ep8t_combine_bwd_bf16",
                                          "ep8t_scatter_dx_bf16",  "ep8t_w4_dequant_bf16",  "ep8t_w4_quant_g128",
                                          "ep8t_swiglu_fwd_bf16",  "ep8t_swiglu_bwd_bf16"};
    for (int i = 0; i < 14; ++i) {
        if (st->cu.cuModuleGetFunction(&g_ep8t.fns[i], mod, names[i]) != CUDA_SUCCESS) {
            st->cu.cuModuleUnload(mod);
            memset(&g_ep8t, 0, sizeof(g_ep8t));
            RT_EP8T_ERR("ERR_CUDA", "cuModuleGetFunction(%s) failed", names[i]);
            return false;
        }
    }
    g_ep8t.mod = mod;
    g_ep8t.owner = st;
    g_ep8t.ctx = st->cu.ctx;
    return true;
#endif
}

static bool rt_ep8t_launch(RtState *st, CUfunction fn, unsigned gx, unsigned gy, unsigned bx,
                           void **params, char *errcode, char *errbuf, size_t errsz) {
    if (gx == 0u || gy == 0u) return true;
    if (gx > 0x7FFFFFFFu || gy > 65535u) {
        RT_EP8T_ERR("ERR_INVALID_ARG", "EP8T kernel grid overflow (gx=%u gy=%u)", gx, gy);
        return false;
    }
    CUresult r = st->cu.cuLaunchKernel(fn, gx, gy, 1u, bx, 1u, 1u, 0u, st->cu.stream, params, NULL);
    if (r != CUDA_SUCCESS) {
        RT_EP8T_ERR("ERR_CUDA", "EP8T kernel launch failed: %d", (int)r);
        return false;
    }
    st->cuda_launches++;
    return true;
}

static inline int64_t rt_ep8t_f32_bits(double v) {
    float f = (float)v;
    uint32_t u = 0;
    memcpy(&u, &f, 4);
    return (int64_t)u;
}

/* Packs PTX launch geometry + params via w8d_ep8_plan_klaunch and dispatches on st->cu.stream. */
static bool rt_ep8t_run_k(RtState *st, int op, const uint64_t ptrs[8], const int64_t sc[8], char *errcode, char *errbuf,
                          size_t errsz) {
    uint64_t plan[16] = {0};
    int64_t na = w8d_ep8_plan_klaunch(op, (const uint8_t *)ptrs, 64, (const uint8_t *)sc, 64, (uint8_t *)plan, 128);
    if (na < 1 || na > 11 || plan[0] >= 14u) {
        RT_EP8T_ERR("ERR_INTERNAL", "EP8T klaunch plan failed");
        return false;
    }
    void *params[11];
    for (int64_t i = 0; i < na; ++i) params[i] = &plan[5 + i];
    return rt_ep8t_launch(st, g_ep8t.fns[plan[0]], (unsigned)plan[1], (unsigned)plan[2], (unsigned)plan[3], params,
                          errcode, errbuf, errsz);
}

static bool rt_ep8t_parse_f64(const char *s, double *out) {
    if (!s || !*s) return false;
    char *end = NULL;
    errno = 0;
    double v = strtod(s, &end);
    if (!end || *end != '\0' || errno == ERANGE || !isfinite(v)) return false;
    *out = v;
    return true;
}

/* Unified row-major GEMM (B_cnt==0: cublasGemmEx; B_cnt>0: cublasGemmStridedBatchedEx, FP32 compute). */
static bool rt_ep8t_gemm_ex(RtState *st, CUdeviceptr A, cudaDataType_t adt, long long sA, CUdeviceptr B,
                            cudaDataType_t bdt, long long sB, CUdeviceptr C, cudaDataType_t cdt, long long sC, int M,
                            int N, int K, int B_cnt, bool ta, bool tb, float alpha, float beta, char *errcode,
                            char *errbuf, size_t errsz) {
    if (M <= 0 || N <= 0 || K <= 0 || B_cnt < 0) return true;
    if (!st->cublas.loaded || (B_cnt ? !st->cublas.cublasGemmStridedBatchedEx : !st->cublas.cublasGemmEx)) {
        RT_EP8T_ERR("ERR_UNSUPPORTED", "EP8T requires cuBLAS GEMM API");
        return false;
    }
    cublasOperation_t opB = tb ? CUBLAS_OP_T : CUBLAS_OP_N, opA = ta ? CUBLAS_OP_T : CUBLAS_OP_N;
    int ldB = tb ? K : N, ldA = ta ? M : K;
    bool entered = rt_cublas_math16_enter(st);
    cublasStatus_t cs = rt_cublas_math16_leave(
        st, entered,
        B_cnt ? st->cublas.cublasGemmStridedBatchedEx(st->cublas.handle, opB, opA, N, M, K, &alpha,
                                                      (const void *)(uintptr_t)B, bdt, ldB, sB,
                                                      (const void *)(uintptr_t)A, adt, ldA, sA, &beta,
                                                      (void *)(uintptr_t)C, cdt, N, sC, B_cnt, CUBLAS_COMPUTE_32F,
                                                      CUBLAS_GEMM_DEFAULT_TENSOR_OP)
              : st->cublas.cublasGemmEx(st->cublas.handle, opB, opA, N, M, K, &alpha, (const void *)(uintptr_t)B, bdt,
                                        ldB, (const void *)(uintptr_t)A, adt, ldA, &beta, (void *)(uintptr_t)C, cdt, N,
                                        CUBLAS_COMPUTE_32F, CUBLAS_GEMM_DEFAULT_TENSOR_OP));
    if (cs != CUBLAS_STATUS_SUCCESS) {
        RT_EP8T_ERR("ERR_CUDA", "EP8T cuBLAS GEMM failed: %d (B=%d M=%d N=%d K=%d)", (int)cs, B_cnt, M, N, K);
        return false;
    }
    return true;
}

static bool rt_ep8t_gemm(RtState *st, CUdeviceptr A, cudaDataType_t adt, CUdeviceptr B, cudaDataType_t bdt,
                         CUdeviceptr C, cudaDataType_t cdt, int M, int N, int K, bool ta, bool tb, float alpha,
                         float beta, char *errcode, char *errbuf, size_t errsz) {
    return rt_ep8t_gemm_ex(st, A, adt, 0, B, bdt, 0, C, cdt, 0, M, N, K, 0, ta, tb, alpha, beta, errcode, errbuf, errsz);
}

/* Variable-length NCCL All-to-All (zero padding): sends send_cnt[p] BF16 rows of width D to peer p
 * and receives recv_cnt[p] BF16 rows of width D from peer p. Tracks async CUDA-event comm stats. */
static bool rt_ep8t_alltoallv(RtState *st, RtDistGroup *pg,
                              CUdeviceptr send_ptr, const int32_t *send_cnt, const int32_t *send_off,
                              CUdeviceptr recv_ptr, const int32_t *recv_cnt, const int32_t *recv_off,
                              int D, char *errcode, char *errbuf, size_t errsz) {
    int W = pg ? pg->world_size : 1, r = pg ? pg->rank : 0;
    CUstream stream = st->cu.stream;
    uint64_t xfer_bytes = (uint64_t)ep8_as_a2a_xfer_bytes((const uint8_t *)send_cnt, (int64_t)(W * 4), W, r, D);
    int32_t co[4 * RT_EP8T_MAX_WORLD];
    memcpy(co, send_cnt, (size_t)W * 4u);
    memcpy(co + W, send_off, (size_t)W * 4u);
    memcpy(co + 2 * W, recv_cnt, (size_t)W * 4u);
    memcpy(co + 3 * W, recv_off, (size_t)W * 4u);
    int64_t meta[6] = {W, r, D, (int64_t)send_ptr, (int64_t)recv_ptr, 0};
    RtW8dEp8A2aOp ops[RT_EP8T_MAX_WORLD];
    int64_t nops = w8d_ep8_plan_a2av((const uint8_t *)meta, (int64_t)sizeof(meta), (const uint8_t *)co,
                                     (int64_t)((size_t)(4 * W) * 4u), (uint8_t *)ops, (int64_t)sizeof(ops));
    if (nops < 1) {
        RT_EP8T_ERR("ERR_INVALID_ARG", "EP8T alltoallv schedule invalid");
        return false;
    }
    int ev_idx = -1;
    if (W > 1 && st->cu.cuEventCreate && st->cu.cuEventRecord && st->cu.cuEventElapsedTime) {
        if (g_ep8t.ev_count >= RT_EP8T_MAX_EV) rt_ep8t_drain_a2a_events(st);
        ev_idx = g_ep8t.ev_count;
        if (!g_ep8t.ev_start[ev_idx] && st->cu.cuEventCreate(&g_ep8t.ev_start[ev_idx], 0u) != CUDA_SUCCESS) ev_idx = -1;
        if (ev_idx >= 0 && !g_ep8t.ev_end[ev_idx] && st->cu.cuEventCreate(&g_ep8t.ev_end[ev_idx], 0u) != CUDA_SUCCESS) ev_idx = -1;
        if (ev_idx >= 0) (void)st->cu.cuEventRecord(g_ep8t.ev_start[ev_idx], stream);
    }
    if (ops[0].send_numel > 0 &&
        rt_ep8t_d2d_async(st, (CUdeviceptr)ops[0].recv_ptr, (CUdeviceptr)ops[0].send_ptr, (size_t)ops[0].send_numel) !=
            CUDA_SUCCESS) {
        RT_EP8T_ERR("ERR_CUDA", "EP8T alltoallv self copy failed");
        return false;
    }
    if (W > 1) {
        rt_nccl_p2p_resolve(st);
        if (!pg->is_nccl || !pg->nccl_comm || !g_nccl_p2p.p2p_ok) {
            RT_EP8T_ERR("ERR_UNSUPPORTED", "EP8T alltoallv requires live NCCL P2P communicator");
            return false;
        }
        rt_nccl_track_fallback(st, pg);
        rt_nccl_mark_launch(st);
        bool started = (g_nccl_p2p.ncclGroupStart() == ncclSuccess);
        bool ok = started;
        for (int64_t k = 1; ok && k < nops; ++k) {
            if (ops[k].send_numel > 0 &&
                g_nccl_p2p.ncclSend((const void *)(uintptr_t)ops[k].send_ptr, (size_t)ops[k].send_numel, ncclBfloat16,
                                    (int)ops[k].to, pg->nccl_comm, stream) != ncclSuccess)
                ok = false;
            if (ok && ops[k].recv_numel > 0 &&
                g_nccl_p2p.ncclRecv((void *)(uintptr_t)ops[k].recv_ptr, (size_t)ops[k].recv_numel, ncclBfloat16,
                                    (int)ops[k].from, pg->nccl_comm, stream) != ncclSuccess)
                ok = false;
        }
        if (started && g_nccl_p2p.ncclGroupEnd() != ncclSuccess) ok = false;
        rt_track_done(st, stream);
        if (!ok) {
            rt_nccl_abort_comm(pg);
            RT_EP8T_ERR("ERR_DIST_NCCL", "EP8T variable-length alltoallv ncclSend/ncclRecv failed");
            return false;
        }
        if (ev_idx >= 0) {
            (void)st->cu.cuEventRecord(g_ep8t.ev_end[ev_idx], stream);
            g_ep8t.ev_count = ev_idx + 1;
        }
        g_ep8t.a2a_bytes += xfer_bytes;
        g_ep8t.a2a_calls += 1u;
    }
    return true;
}

static bool rt_ep8t_dequant_expert(RtState *st, CUdeviceptr codes, CUdeviceptr scales, CUdeviceptr out_bf16, int N,
                                   int K, char *errcode, char *errbuf, size_t errsz) {
    uint32_t uN = (uint32_t)N, uK = (uint32_t)K;
    void *params[] = {&codes, &scales, &out_bf16, &uN, &uK};
    return rt_ep8t_launch(st, g_ep8t.fns[10], (unsigned)ep8_as_dequant_gx(N, K), 1u, 256u, params, errcode, errbuf,
                          errsz);
}

/* Executes one projection stage (batched or per-expert loop) via w8d_ep8_build_proj_ops. */
static bool rt_ep8t_exec_proj(RtState *st, const RtEp8tPlan *pl, int proj_kind, int R, float lalpha,
                              uint64_t g_cw, uint64_t g_sc, uint64_t d_cw, uint64_t d_sc,
                              CUdeviceptr d_lx, CUdeviceptr d_out0, CUdeviceptr d_out1,
                              CUdeviceptr d_wtmp, CUdeviceptr d_htmp, CUdeviceptr d_gtmp,
                              RtSlot *const *sl, int n_sl, char *errcode, char *errbuf, size_t errsz) {
    uint64_t sptrs[28] = {0};
    for (int i = 0; i < n_sl && i < 28; ++i) sptrs[i] = sl[i] ? (uint64_t)sl[i]->dev_ptr : 0;
    uint32_t lab = 0;
    memcpy(&lab, &lalpha, sizeof(lab));
    int n_iter = pl->sched.batched ? 1 : pl->E_local;
    for (int le = 0; le < n_iter; ++le) {
        uint64_t ctx[14] = {(uint64_t)proj_kind, (uint64_t)le, (uint64_t)R,      (uint64_t)lab,   g_cw,
                            g_sc,                d_cw,         d_sc,             (uint64_t)d_lx,  (uint64_t)d_out0,
                            (uint64_t)d_out1,    (uint64_t)d_wtmp, (uint64_t)d_htmp, (uint64_t)d_gtmp};
        RtW8dEp8Op ops[7];
        int64_t n = w8d_ep8_build_proj_ops((const uint8_t *)pl, (int64_t)sizeof(*pl), (const uint8_t *)ctx, 112,
                                           (const uint8_t *)sptrs, (int64_t)sizeof(sptrs), (uint8_t *)ops,
                                           (int64_t)sizeof(ops));
        if (n < 0) {
            RT_EP8T_ERR("ERR_INTERNAL", "EP8T projection op plan failed");
            return false;
        }
        for (int64_t k = 0; k < n; ++k) {
            const RtW8dEp8Op *o = &ops[k];
            if (o->kind == 1) {
                if (!rt_ep8t_dequant_expert(st, (CUdeviceptr)o->a, (CUdeviceptr)o->b, (CUdeviceptr)o->c, (int)o->m,
                                            (int)o->n, errcode, errbuf, errsz))
                    return false;
            } else {
                uint32_t ab = (uint32_t)(o->ab_bits & 0xFFFFFFFFu), bb = (uint32_t)((uint64_t)o->ab_bits >> 32);
                float alpha = 0.0f, beta = 0.0f;
                memcpy(&alpha, &ab, 4);
                memcpy(&beta, &bb, 4);
                if (!rt_ep8t_gemm_ex(st, (CUdeviceptr)o->a, CUDA_R_16BF, (long long)o->sa, (CUdeviceptr)o->b,
                                     CUDA_R_16BF, (long long)o->sb, (CUdeviceptr)o->c,
                                     (o->flags & 4) ? CUDA_R_32F : CUDA_R_16BF, (long long)o->sc, (int)o->m, (int)o->n,
                                     (int)o->k, o->kind == 3 ? (int)((uint64_t)o->flags >> 16) : 0, (o->flags & 1) != 0,
                                     (o->flags & 2) != 0, alpha, beta, errcode, errbuf, errsz))
                    return false;
            }
        }
    }
    return true;
}

/* Resolves target_id (0..23 -> g_ep8t.scr, 100..109 -> pl->c_*) and executes buffer-ensure + optional D2D copies. */
static bool rt_ep8t_apply_buf_reqs(RtState *st, RtEp8tPlan *pl, const int64_t reqs[][3], int64_t n,
                                   CUdeviceptr *out_ptrs, bool do_d2d) {
    RtEp8tBuf *pbufs[10] = {&pl->c_local_x, &pl->c_gate,  &pl->c_up,  &pl->c_act, &pl->c_recv,
                            &pl->c_ret,     &pl->c_probs, &pl->c_ids, &pl->c_wts, &pl->c_perm};
    for (int64_t i = 0; i < n; ++i) {
        int64_t tid = reqs[i][0];
        RtEp8tBuf *b = (tid >= 100 && tid < 110) ? pbufs[tid - 100] : &g_ep8t.scr[tid];
        CUdeviceptr p = 0;
        if (!rt_ep8t_buf_ensure(st, b, (size_t)reqs[i][1], &p)) return false;
        if (do_d2d && reqs[i][2] &&
            rt_ep8t_d2d_async(st, p, (CUdeviceptr)(uint64_t)reqs[i][2], (size_t)reqs[i][1]) != CUDA_SUCCESS)
            return false;
        if (out_ptrs) out_ptrs[i] = p;
    }
    return true;
}

/* Shared slot lookup + pack + ep8_as_plan_simple validator for simple EP8T RPCs (1..3). */
static bool rt_ep8t_plan_simple_slots(RtState *st, int op, char **sa, int n_sl, const int64_t d[7], RtSlot **sl,
                                      RtEp8SimplePlan *pl, const char *what, char *errcode, char *errbuf,
                                      size_t errsz) {
    RtEp8SlotDesc sd[6];
    for (int i = 0; i < n_sl; ++i) {
        if (!rt_l3_slot(st, sa[i], false, &sl[i])) {
            RT_EP8T_ERR("ERR_INVALID_ARG", "%s: invalid tensor handle", what);
            return false;
        }
        rt_ep8t_pack_slot(sl[i], &sd[i]);
    }
    RtEp8SimpleReq rq = {op, {d[0], d[1], d[2], d[3], d[4], d[5], d[6]}};
    memset(pl, 0, sizeof(*pl));
    if (ep8_as_plan_simple((const uint8_t *)&rq, (int64_t)sizeof(rq), (const uint8_t *)sd,
                           (int64_t)((size_t)n_sl * sizeof(RtEp8SlotDesc)), (uint8_t *)pl, (int64_t)sizeof(*pl)) != 0) {
        RT_EP8T_ERR("ERR_INVALID_ARG", "%s: invalid args, dtype, shape, or aliasing", what);
        return false;
    }
    return true;
}

/* -------------------------------------------------------------------------
 * RPC 1: EP8T_LOAD_MOE_SHARD_W4 fid layer e_start E_local I D g_c g_s u_c u_s d_c d_s
 * Streams & W4-quantizes experts [e_start .. e_start + E_local - 1] in 1 RPC.
 * ------------------------------------------------------------------------- */
static int rt_ep8t_load_moe_shard_w4(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    if (st->cu.is_capturing) {
        RT_EP8T_ERR("ERR_INVALID_ARG", "EP8T_LOAD_MOE_SHARD_W4 is not allowed during CUDA Graph capture");
        return -1;
    }
    if (!rt_st_cuda_ok(st) || !rt_ep8t_ensure_module(st, errcode, errbuf, errsz)) return -1;
    RtStState *s = rt_st_state(st);
    RtStFile *f = s ? rt_st_file(s, a[0]) : NULL;
    int layer_idx = 0, e_start = 0, E_local = 0, I = 0, D = 0;
    RtSlot *sl[6];
    RtEp8SimplePlan pl;
    if (!f || !rt_parse_int(a[1], &layer_idx) || !rt_parse_int(a[2], &e_start) || !rt_parse_int(a[3], &E_local) ||
        !rt_parse_int(a[4], &I) || !rt_parse_int(a[5], &D)) {
        RT_EP8T_ERR("ERR_INVALID_ARG",
                    "EP8T_LOAD_MOE_SHARD_W4 expects fid layer e_start E_local I(%%128) D(%%128) gc gs uc us dc ds");
        return -1;
    }
    int64_t sd1[7] = {layer_idx, e_start, E_local, I, D, 0, 0};
    if (!rt_ep8t_plan_simple_slots(st, 1, a + 6, 6, sd1, sl, &pl, "EP8T_LOAD_MOE_SHARD_W4", errcode, errbuf, errsz) ||
        !rt_st_ensure_module(st, s, errcode, errbuf, errsz))
        return -1;
    uint64_t g_cw = (uint64_t)pl.v[0], g_sc = (uint64_t)pl.v[1], d_cw = (uint64_t)pl.v[2], d_sc = (uint64_t)pl.v[3];
    CUdeviceptr raw = 0, err = 0;
    size_t raw_alloc = 0, err_alloc = 0;
    bool ok = rt_cuda_alloc_dev(st, (size_t)pl.v[4], &raw, &raw_alloc) && rt_cuda_alloc_dev(st, 4, &err, &err_alloc);
    if (!ok) RT_EP8T_ERR("ERR_OOM", "EP8T_LOAD_MOE_SHARD_W4: temp allocation failed");
    if (ok && st->cu.cuMemsetD32Async(err, 0u, 1, st->cu.stream) != CUDA_SUCCESS) {
        RT_EP8T_ERR("ERR_CUDA", "EP8T_LOAD_MOE_SHARD_W4: cuMemsetD32Async failed");
        ok = false;
    }
    uint32_t g32 = 128u, roff0 = 0u;
    char tname[160];
    for (int le = 0; ok && le < E_local; ++le) {
        int e = e_start + le;
        for (int p = 0; ok && p < 3; ++p) {
            int64_t jreq[10] = {layer_idx, e_start, le, p, I, D, (int64_t)g_cw, (int64_t)g_sc, (int64_t)d_cw,
                                (int64_t)d_sc};
            uint64_t job[6] = {0};
            if (w8d_ep8_plan_shard_load((const uint8_t *)jreq, 80, (uint8_t *)job, 48, (uint8_t *)tname, 160) < 0) {
                RT_EP8T_ERR("ERR_INVALID_ARG", "EP8T_LOAD_MOE_SHARD_W4: job layout overflow");
                ok = false;
                break;
            }
            int idx = rt_st_lookup(f, tname);
            if (idx < 0) {
                RT_EP8T_ERR("ERR_NOT_FOUND", "EP8T_LOAD_MOE_SHARD_W4: missing expert %d in layer %d", e, layer_idx);
                ok = false;
                break;
            }
            const RtStTensor *t = &f->tensors[idx];
            int sdt = rt_st_dtypes[t->dtype].rt >= 0 ? rt_st_float_code((RtDtype)rt_st_dtypes[t->dtype].rt) : -1;
            uint32_t rows = (uint32_t)job[0], cols = (uint32_t)job[1];
            if (t->rank != 2 || sdt < 0 || t->shape[0] != rows || t->shape[1] != cols) {
                RT_EP8T_ERR("ERR_INVALID_ARG", "EP8T_LOAD_MOE_SHARD_W4: bad shape/dtype for expert %d", e);
                ok = false;
                break;
            }
            CUdeviceptr dc = sl[job[5]]->dev_ptr + job[2], ds = sl[job[5] + 1]->dev_ptr + job[3];
            const RtStShard *sh = &f->shards[t->shard];
            ok = rt_st_upload(st, s, sh, sh->data_off + t->begin, t->end - t->begin, raw, NULL, errcode, errbuf, errsz);
            if (ok) {
                void *qp[] = {&raw, &sdt, &dc, &ds, &rows, &cols, &g32, &roff0, &err};
                ok = rt_st_launch(st, s->fn_quant, job[4], qp, errcode, errbuf, errsz) > 0;
            }
        }
    }
    uint32_t flag = 0;
    if (ok) {
        bool cp = st->cu.cuMemcpyDtoHAsync_v2 && st->cu.cuMemcpyDtoHAsync_v2(&flag, err, 4, st->cu.stream) == CUDA_SUCCESS;
        if (!cp || rt_cuda_sync(st) != CUDA_SUCCESS) {
            st->poisoned = true;
            RT_EP8T_ERR("ERR_SESSION_POISONED", "EP8T_LOAD_MOE_SHARD_W4: error-flag readback failed");
            ok = false;
        } else if (flag) {
            RT_EP8T_ERR("ERR_INVALID_ARG", "EP8T_LOAD_MOE_SHARD_W4: non-finite expert weight in layer %d", layer_idx);
            ok = false;
        }
    }
    if (!ok && !st->poisoned && (raw || err)) (void)rt_cuda_sync(st);
    if (raw) rt_cuda_free_dev(st, raw, raw_alloc);
    if (err) rt_cuda_free_dev(st, err, err_alloc);
    if (ok) s->tensors_loaded += (uint64_t)(uint32_t)E_local * 3u;
    return ok ? 1 : -1;
}

/* RPC 2: EP8T_W4_QUANT_SYNTH w_src codes_u32 scales_f32 N K */
static int rt_ep8t_w4_quant_synth(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *sl[3];
    RtEp8SimplePlan pl;
    int N = 0, K = 0;
    if (!rt_parse_int(a[3], &N) || !rt_parse_int(a[4], &K)) {
        RT_EP8T_ERR("ERR_INVALID_ARG", "EP8T_W4_QUANT_SYNTH expects w_src codes_u32 scales_f32 N K(%%128)");
        return -1;
    }
    int64_t sd2[7] = {N, K, 0, 0, 0, 0, 0};
    if (!rt_ep8t_plan_simple_slots(st, 2, a, 3, sd2, sl, &pl, "EP8T_W4_QUANT_SYNTH", errcode, errbuf, errsz) ||
        !rt_ep8t_ensure_module(st, errcode, errbuf, errsz))
        return -1;
    uint64_t kp[8] = {(uint64_t)sl[0]->dev_ptr, (uint64_t)sl[1]->dev_ptr, (uint64_t)sl[2]->dev_ptr};
    int64_t ks[8] = {N, K, 0, 0, 0, pl.v[0], pl.v[1], 0};
    return rt_ep8t_run_k(st, 11, kp, ks, errcode, errbuf, errsz) ? 1 : -1;
}

/* RPC 3: EP8T_AUXFREE_BIAS_UPD counts_i32 bias_f32 E gamma max_abs */
static int rt_ep8t_auxfree_bias_upd(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *sl[2];
    RtEp8SimplePlan pl;
    int E = 0;
    double gamma_d = 0.0, max_abs_d = 0.0;
    if (!rt_parse_int(a[2], &E) || !rt_ep8t_parse_f64(a[3], &gamma_d) || !rt_ep8t_parse_f64(a[4], &max_abs_d)) {
        RT_EP8T_ERR("ERR_INVALID_ARG", "EP8T_AUXFREE_BIAS_UPD expects counts_i32 bias_f32 E gamma max_abs");
        return -1;
    }
    int64_t sd3[7] = {E, gamma_d >= 0.0 ? 1 : 0, max_abs_d > 0.0 ? 1 : 0, 0, 0, 0, 0};
    if (!rt_ep8t_plan_simple_slots(st, 3, a, 2, sd3, sl, &pl, "EP8T_AUXFREE_BIAS_UPD", errcode, errbuf, errsz) ||
        !rt_ep8t_ensure_module(st, errcode, errbuf, errsz))
        return -1;
    uint64_t kp[8] = {(uint64_t)sl[0]->dev_ptr, (uint64_t)sl[1]->dev_ptr};
    int64_t ks[8] = {0, 0, 0, E, 0, rt_ep8t_f32_bits(gamma_d), 0, rt_ep8t_f32_bits(max_abs_d)};
    return rt_ep8t_run_k(st, 12, kp, ks, errcode, errbuf, errsz) ? 1 : -1;
}

static bool rt_ep8t_copy_spans(RtState *st, CUdeviceptr a, CUdeviceptr b, CUdeviceptr d_spans, uint32_t ns, int D,
                               int rev, char *errcode, char *errbuf, size_t errsz) {
    if (ns == 0) return true;
    uint64_t kp[8] = {(uint64_t)a, (uint64_t)b, (uint64_t)d_spans};
    int64_t ks[8] = {0, D, 0, 0, 0, 0, ns, rev};
    return rt_ep8t_run_k(st, 4, kp, ks, errcode, errbuf, errsz);
}

/* Shared local expert forward: copy_spans(d_recv -> d_lx) + Gate + Up + SwiGLU -> d_act. */
static bool rt_ep8t_local_gate_up_swiglu(RtState *st, const RtEp8tPlan *pl, CUdeviceptr d_recv_in, CUdeviceptr d_spans,
                                         RtSlot *const *ins, CUdeviceptr d_lx, CUdeviceptr d_gate, CUdeviceptr d_up,
                                         CUdeviceptr d_act, CUdeviceptr d_wtmp, CUdeviceptr d_htmp, int R, float lalpha,
                                         char *errcode, char *errbuf, size_t errsz) {
    int D = pl->D, I = pl->I, lrows = (int)pl->sched.local_rows;
    uint64_t g_cw = (uint64_t)(uint32_t)I * (uint64_t)(uint32_t)(D >> 3);
    uint64_t g_sc = (uint64_t)(uint32_t)I * (uint64_t)(uint32_t)(D >> 7);
    if (pl->sched.batched && lrows > 0 &&
        st->cu.cuMemsetD32Async(d_lx, 0u, (size_t)pl->sched.local_d_bytes / 4u, st->cu.stream) != CUDA_SUCCESS) {
        RT_EP8T_ERR("ERR_CUDA", "EP8T: zero padded local_x failed");
        return false;
    }
    if (!rt_ep8t_copy_spans(st, d_recv_in, d_lx, d_spans, (uint32_t)pl->sched.n_spans, D, 0, errcode, errbuf, errsz) ||
        !rt_ep8t_exec_proj(st, pl, 0, R, lalpha, g_cw, g_sc, 0, 0, d_lx, d_gate, 0, d_wtmp, d_htmp, 0, ins, 15, errcode,
                           errbuf, errsz) ||
        !rt_ep8t_exec_proj(st, pl, 1, R, lalpha, g_cw, g_sc, 0, 0, d_lx, d_up, 0, d_wtmp, d_htmp, 0, ins, 15, errcode,
                           errbuf, errsz))
        return false;
    if (lrows > 0) {
        uint64_t kp[8] = {(uint64_t)d_gate, (uint64_t)d_up, (uint64_t)d_act};
        int64_t ks[8] = {0, 0, 0, 0, 0, 0, pl->sched.swiglu_gx, (int64_t)(uint32_t)lrows * (int64_t)(uint32_t)I};
        return rt_ep8t_run_k(st, 5, kp, ks, errcode, errbuf, errsz);
    }
    return true;
}

/* Forward helper: router GEMM, top-K routing, all-counts gather/plan, aux loss, and token permutation/gather. */
static bool rt_ep8t_fwd_route_and_plan(RtState *st, int pg_id, int64_t seq, int W, int rank, int T, int D, int I, int E,
                                       int E_local, int K, int norm_topk, double aux_alpha_d, RtSlot *sl[24],
                                       const RtEp8MoePlan *mp, RtEp8tPlan *pl, CUdeviceptr d_logits,
                                       CUdeviceptr d_src_offs, CUdeviceptr d_send, uint64_t *cnt_h, uint64_t *gcnt_h,
                                       uint64_t *psum_h, uint64_t *psum_red_h, char *errcode, char *errbuf,
                                       size_t errsz) {
    int cslot = rt_alloc_slot(st, DT_I32, (int64_t)E, cnt_h, errbuf, errsz);
    int pslot = rt_alloc_slot(st, DT_F32, (int64_t)E, psum_h, errbuf, errsz);
    if (cslot < 0 || pslot < 0) {
        strcpy(errcode, "ERR_OOM");
        return false;
    }
    CUdeviceptr d_cnt = st->slots[cslot].dev_ptr, d_psum = st->slots[pslot].dev_ptr;
    if (st->cu.cuMemsetD32Async(d_cnt, 0u, (size_t)E, st->cu.stream) != CUDA_SUCCESS ||
        st->cu.cuMemsetD32Async(d_psum, 0u, (size_t)E, st->cu.stream) != CUDA_SUCCESS) {
        RT_EP8T_ERR("ERR_CUDA", "EP8T_MOE_EP_FWD: memset failed");
        return false;
    }
    if (!rt_ep8t_gemm(st, sl[0]->dev_ptr, CUDA_R_16BF, sl[1]->dev_ptr, CUDA_R_16BF, d_logits, CUDA_R_32F, T, E, D,
                      false, true, 1.0f, 0.0f, errcode, errbuf, errsz))
        return false;
    {
        uint64_t kp[8] = {(uint64_t)d_logits,
                          sl[2] ? (uint64_t)sl[2]->dev_ptr : 0,
                          (uint64_t)sl[15]->dev_ptr,
                          (uint64_t)sl[16]->dev_ptr,
                          (uint64_t)sl[17]->dev_ptr,
                          (uint64_t)d_cnt,
                          (uint64_t)d_psum};
        int64_t ks[8] = {T, D, I, E, K, norm_topk, mp->route_gx, 0};
        if (!rt_ep8t_run_k(st, 0, kp, ks, errcode, errbuf, errsz)) return false;
    }
    int32_t all_counts[RT_EP8T_MAX_WORLD * RT_EP8T_MAX_EXPERTS] = {0};
    if (W > 1) {
        int gslot = rt_alloc_slot(st, DT_I32, (int64_t)W * (int64_t)E, gcnt_h, errbuf, errsz);
        uint64_t out_h = 0;
        if (gslot < 0) {
            strcpy(errcode, "ERR_OOM");
            return false;
        }
        if (!rt_dist_allgather_into(st, pg_id, seq, *cnt_h, *gcnt_h, &out_h, errcode, errbuf, errsz)) return false;
        if (rt_ep8t_d2h_sync(st, all_counts, st->slots[gslot].dev_ptr, (size_t)W * (size_t)E * sizeof(int32_t)) !=
            CUDA_SUCCESS) {
            RT_EP8T_ERR("ERR_CUDA", "EP8T_MOE_EP_FWD: all_counts readback failed");
            return false;
        }
    } else if (rt_ep8t_d2h_sync(st, all_counts, d_cnt, (size_t)E * sizeof(int32_t)) != CUDA_SUCCESS) {
        RT_EP8T_ERR("ERR_CUDA", "EP8T_MOE_EP_FWD: local counts readback failed");
        return false;
    }
    int64_t kreq[8] = {W, rank, E, E_local, T, D, I, K};
    (void)w8d_ep8_plan_key_init((uint8_t *)pl, (int64_t)sizeof(*pl), (const uint8_t *)kreq, (int64_t)sizeof(kreq), 0,
                                NULL, 0);
    RtEp8PlanCfg pcfg = {
        W, rank, E, E_local, D, I, (st->cublas.loaded && st->cublas.cublasGemmStridedBatchedEx != NULL) ? 1 : 0};
    if (ep8_as_build_plan((const uint8_t *)&pcfg, (int64_t)sizeof(pcfg), (const uint8_t *)all_counts,
                          (int64_t)((size_t)W * (size_t)E * sizeof(int32_t)), (uint8_t *)&pl->sched,
                          (int64_t)sizeof(pl->sched)) != 0) {
        RT_EP8T_ERR("ERR_INTERNAL", "EP8T_MOE_EP_FWD: schedule build failed");
        return false;
    }
    if (sl[23] &&
        st->cu.cuMemcpyHtoD_v2(sl[23]->dev_ptr, pl->sched.global_counts, (size_t)E * sizeof(int32_t)) != CUDA_SUCCESS) {
        RT_EP8T_ERR("ERR_CUDA", "EP8T_MOE_EP_FWD: gcnt_out upload failed");
        return false;
    }
    if (sl[22]) {
        if (aux_alpha_d > 0.0) {
            CUdeviceptr d_gcnt_tmp = sl[23] ? sl[23]->dev_ptr : d_cnt, d_gpsum = d_psum;
            if (!sl[23] &&
                st->cu.cuMemcpyHtoD_v2(d_cnt, pl->sched.global_counts, (size_t)E * sizeof(int32_t)) != CUDA_SUCCESS) {
                RT_EP8T_ERR("ERR_CUDA", "EP8T_MOE_EP_FWD: aux counts upload failed");
                return false;
            }
            if (W > 1) {
                int rslot = rt_alloc_slot(st, DT_F32, (int64_t)E, psum_red_h, errbuf, errsz);
                uint64_t out_h = 0;
                if (rslot < 0) {
                    strcpy(errcode, "ERR_OOM");
                    return false;
                }
                if (!rt_dist_allreduce_into(st, pg_id, seq + 1, "sum", *psum_h, *psum_red_h, &out_h, errcode, errbuf,
                                            errsz))
                    return false;
                d_gpsum = st->slots[rslot].dev_ptr;
            }
            uint64_t kp[8] = {(uint64_t)d_gcnt_tmp, (uint64_t)d_gpsum, (uint64_t)sl[22]->dev_ptr};
            int64_t ks[8] = {T, D, I, E, K, rt_ep8t_f32_bits(aux_alpha_d), (int64_t)T * W, 0};
            if (!rt_ep8t_run_k(st, 1, kp, ks, errcode, errbuf, errsz)) return false;
        } else if (st->cu.cuMemsetD32Async(sl[22]->dev_ptr, 0u, 1u, st->cu.stream) != CUDA_SUCCESS) {
            RT_EP8T_ERR("ERR_CUDA", "EP8T_MOE_EP_FWD: zero aux_out failed");
            return false;
        }
    }
    if (st->cu.cuMemcpyHtoD_v2(d_src_offs, pl->sched.src_offs, (size_t)(E + 1) * sizeof(int32_t)) != CUDA_SUCCESS) {
        RT_EP8T_ERR("ERR_CUDA", "EP8T_MOE_EP_FWD: src_offs upload failed");
        return false;
    }
    uint64_t bp[8] = {(uint64_t)sl[16]->dev_ptr, (uint64_t)d_src_offs, (uint64_t)sl[18]->dev_ptr,
                      (uint64_t)sl[19]->dev_ptr};
    uint64_t gp[8] = {(uint64_t)sl[0]->dev_ptr, (uint64_t)sl[19]->dev_ptr, (uint64_t)d_send};
    int64_t ks[8] = {T, D, I, E, K, 0, mp->tk, 0};
    return rt_ep8t_run_k(st, 2, bp, ks, errcode, errbuf, errsz) && rt_ep8t_run_k(st, 3, gp, ks, errcode, errbuf, errsz);
}

/* Shared stage buffer ensure + optional span H2D upload (FWD stage=0, BWD stage=1). */
static bool rt_ep8t_ensure_stage_bufs(RtState *st, RtEp8tPlan *pl, const int64_t cfg[8], int64_t min_n, uint32_t ns,
                                      int span_idx, CUdeviceptr ptrs[20], char *errcode, char *errbuf, size_t errsz) {
    int64_t breqs[20][3];
    int64_t nb = w8d_ep8_plan_buf_reqs((const uint8_t *)pl, (int64_t)sizeof(*pl), (const uint8_t *)cfg, 64,
                                       (uint8_t *)breqs, (int64_t)sizeof(breqs));
    if (nb < min_n || !rt_ep8t_apply_buf_reqs(st, pl, breqs, nb, ptrs, false)) {
        RT_EP8T_ERR("ERR_OOM", "EP8T_MOE_EP: stage buffer allocation failed");
        return false;
    }
    if (ns > 0 && st->cu.cuMemcpyHtoD_v2(ptrs[span_idx], pl->sched.spans, (size_t)ns * 12u) != CUDA_SUCCESS) {
        RT_EP8T_ERR("ERR_CUDA", "EP8T_MOE_EP: span upload failed");
        return false;
    }
    return true;
}

/* Shared FWD/BWD argument parsing, slot lookup, key check, validation, and module load. */
static bool rt_ep8t_moe_prep(RtState *st, bool is_bwd, char **a, int64_t sv[11], double *lora_alpha_d,
                             double *aux_alpha_d, RtDistGroup **pg_out, RtEp8tPlan **pl_out, RtSlot *sl[28],
                             RtEp8MoePlan *mp, uint64_t ko[11], char *errcode, char *errbuf, size_t errsz) {
    if (st->cu.is_capturing) {
        RT_EP8T_ERR("ERR_INVALID_ARG", "EP8T_MOE_EP is not allowed during CUDA Graph capture");
        return false;
    }
    uint8_t flat[384];
    RtW8dSpan spans[11];
    size_t pos = 0;
    int n_int = is_bwd ? 10 : 11, base = is_bwd ? 31 : 28, n_pre = is_bwd ? 3 : 4;
    for (int i = 0; i < n_int; ++i) {
        /* Last integer arg (norm_topk) sits after lora_alpha at a[35] (FWD) / a[38] (BWD). */
        int aidx = (i < n_pre) ? i : (i == n_int - 1 ? base + 7 : base + i - n_pre);
        const char *s = a[aidx];
        size_t sln = s ? strlen(s) : 0;
        if (sln > 31 || pos + sln > sizeof(flat)) {
            RT_EP8T_ERR("ERR_PARSE", "EP8T_MOE_EP: bad scalar arguments");
            return false;
        }
        spans[i] = (RtW8dSpan){(uint32_t)pos, (uint32_t)sln};
        if (sln > 0) memcpy(flat + pos, s, sln);
        pos += sln;
    }
    if (w8d_ep8_parse_moe_scalars(is_bwd ? 1 : 0, flat, (int64_t)pos, (const uint8_t *)spans,
                                  (int64_t)((size_t)n_int * sizeof(RtW8dSpan)), (uint8_t *)sv, 88) != 0 ||
        !rt_ep8t_parse_f64(a[is_bwd ? 37 : 34], lora_alpha_d) ||
        !rt_ep8t_parse_f64(a[is_bwd ? 39 : 36], aux_alpha_d)) {
        RT_EP8T_ERR("ERR_PARSE", "EP8T_MOE_EP: bad scalar arguments");
        return false;
    }
    int pg_id = (int)sv[0], R = (int)sv[9];
    RtDistGroup *pg = (pg_id >= 0) ? rt_dist_get_group(pg_id, errcode, errbuf, errsz) : NULL;
    if (pg_id >= 0 && !pg) return false;
    int W = pg ? pg->world_size : 1, rank = pg ? pg->rank : 0;
    RtEp8tPlan *pl = &g_ep8t.plans[sv[2]];
    RtEp8SlotDesc sd[28];
    int n_sl = is_bwd ? 28 : 24, sl_off = is_bwd ? 3 : 4;
    for (int i = 0; i < n_sl; ++i) {
        bool opt = is_bwd ? (((i >= 9 && i <= 14) || (i >= 22 && i <= 27)) && R == 0)
                          : ((i == 2) || (i >= 9 && i <= 14 && R == 0) || (i == 22) || (i == 23));
        if (!rt_l3_slot(st, a[sl_off + i], opt, &sl[i])) {
            RT_EP8T_ERR("ERR_STALE_HANDLE", "EP8T_MOE_EP: invalid handle");
            return false;
        }
        rt_ep8t_pack_slot(sl[i], &sd[i]);
    }
    int64_t key_ok = 0;
    if (is_bwd) {
        int64_t kreq[13] = {W,
                            rank,
                            sv[7],
                            0,
                            sv[4],
                            sv[5],
                            sv[6],
                            sv[8],
                            (int64_t)sl[15]->dev_ptr,
                            (int64_t)sl[16]->dev_ptr,
                            (int64_t)sl[17]->dev_ptr,
                            (int64_t)sl[18]->dev_ptr,
                            (int64_t)sl[19]->dev_ptr};
        key_ok = w8d_ep8_plan_key_init((uint8_t *)pl, (int64_t)sizeof(*pl), (const uint8_t *)kreq, 104, 1,
                                       (uint8_t *)ko, 88);
    }
    RtEp8MoeReq rq = {is_bwd ? 1 : 0,
                      W,
                      rank,
                      sv[4],
                      sv[5],
                      sv[6],
                      sv[7],
                      sv[8],
                      R,
                      sv[10],
                      (isfinite(*lora_alpha_d) ? 1 : 0) | ((isfinite(*aux_alpha_d) && *aux_alpha_d >= 0.0) ? 2 : 0),
                      is_bwd && pl->valid ? 1 : 0,
                      is_bwd && (pl->has_cache || pl->has_comm_cache) ? 1 : 0,
                      key_ok > 0 ? 1 : 0};
    int64_t vrc = ep8_as_validate_moe((const uint8_t *)&rq, (int64_t)sizeof(rq), (const uint8_t *)sd,
                                      (int64_t)((size_t)n_sl * sizeof(RtEp8SlotDesc)), (uint8_t *)mp,
                                      (int64_t)sizeof(*mp));
    if (vrc != 0) {
        RT_EP8T_ERR("ERR_INVALID_ARG",
                    vrc == -2 ? "EP8T_MOE_EP_BWD: missing or mismatched cached forward plan"
                              : (vrc == -4 ? "EP8T_MOE_EP: LoRA buffer shape mismatch"
                                           : (vrc == -1 ? "EP8T_MOE: invalid dims/hyperparams"
                                                        : "EP8T_MOE_EP: dtype/shape/aliasing mismatch")));
        return false;
    }
    if (!rt_ep8t_ensure_module(st, errcode, errbuf, errsz)) return false;
    *pg_out = pg;
    *pl_out = pl;
    return true;
}

/* -------------------------------------------------------------------------
 * RPC 4: EP8T_MOE_EP_FWD (37 args)
 * ------------------------------------------------------------------------- */
static int rt_ep8t_moe_ep_fwd(RtState *st, char **a, char *payload, size_t psz, char *errcode, char *errbuf,
                              size_t errsz) {
    int64_t sv[11] = {0};
    double lora_alpha_d = 0.0, aux_alpha_d = 0.0;
    RtDistGroup *pg = NULL;
    RtEp8tPlan *pl = NULL;
    RtSlot *sl[28] = {0};
    RtEp8MoePlan mp = {0};
    if (!rt_ep8t_moe_prep(st, false, a, sv, &lora_alpha_d, &aux_alpha_d, &pg, &pl, sl, &mp, NULL, errcode, errbuf,
                          errsz))
        return -1;
    int pg_id = (int)sv[0], cache_bwd = (int)sv[3], T = (int)sv[4], D = (int)sv[5], I = (int)sv[6], E = (int)sv[7],
        K = (int)sv[8], R = (int)sv[9], norm_topk = (int)sv[10];
    int W = pg ? pg->world_size : 1, rank = pg ? pg->rank : 0;
    pl->has_cache = false;
    pl->has_comm_cache = false;
    pl->valid = false;
    CUdeviceptr d_logits = 0, d_src_offs = 0, d_send = 0, lp[20] = {0};
    uint64_t tmp_h[4] = {0};
    bool ok = false;
    if (!rt_ep8t_buf_ensure(st, &g_ep8t.scr[RT_EP8T_SCR_LOGITS], (size_t)mp.logits_bytes, &d_logits) ||
        !rt_ep8t_buf_ensure(st, &g_ep8t.scr[RT_EP8T_SCR_SRC_OFFS], (size_t)(E + 1) * sizeof(int32_t), &d_src_offs) ||
        !rt_ep8t_buf_ensure(st, &g_ep8t.scr[RT_EP8T_SCR_SEND], (size_t)mp.send_bytes, &d_send)) {
        RT_EP8T_ERR("ERR_OOM", "EP8T_MOE_EP_FWD: temporary allocation failed");
        goto cleanup;
    }
    if (!rt_ep8t_fwd_route_and_plan(st, pg_id, sv[1], W, rank, T, D, I, E, (int)mp.e_local, K, norm_topk, aux_alpha_d,
                                    sl, &mp, pl, d_logits, d_src_offs, d_send, &tmp_h[0], &tmp_h[1], &tmp_h[2],
                                    &tmp_h[3], errcode, errbuf, errsz))
        goto cleanup;
    uint32_t ns = (uint32_t)pl->sched.n_spans;
    int has_h = (R > 0 && pl->sched.local_rows > 0) ? 1 : 0;
    int64_t fcfg[8] = {0, cache_bwd, R, 0, 0, 0, 0, 0};
    if (!rt_ep8t_ensure_stage_bufs(st, pl, fcfg, 7, ns, 7 + has_h, lp, errcode, errbuf, errsz) ||
        !rt_ep8t_alltoallv(st, pg, d_send, pl->sched.send_cnt, pl->sched.send_off, lp[0], pl->sched.recv_cnt,
                           pl->sched.recv_off, D, errcode, errbuf, errsz))
        goto cleanup;
    CUdeviceptr d_htmp = has_h ? lp[7] : 0, d_spans = ns > 0 ? lp[7 + has_h] : 0;
    /* Selective MoE comm-checkpoint (cache_bwd == 2): save post-dispatch d_recv with graceful OOM fallback. */
    const char *fr_env = getenv("ALIEN_ML_EP8_FORCE_REMAT");
    bool cc_ok = (cache_bwd == 2 && (st->cu.cuMemcpyDtoDAsync_v2 != NULL || st->cu.cuMemcpyDtoD_v2 != NULL) &&
                  !(fr_env && fr_env[0] == '1' && fr_env[1] == '\0'));
    if (cc_ok && (int)pl->sched.total_recv > 0) {
        CUdeviceptr d_crecv = 0;
        if (!rt_ep8t_buf_ensure(st, &pl->c_recv, (size_t)pl->sched.recv_bytes, &d_crecv) ||
            rt_ep8t_d2d_async(st, d_crecv, lp[0], (size_t)pl->sched.recv_bytes) != CUDA_SUCCESS) {
            if (!st->poisoned) (void)rt_cuda_sync(st);
            rt_ep8t_free_plan_comm_cache(st, pl);
            cc_ok = false;
        }
    }
    float lalpha = (float)lora_alpha_d;
    if (!rt_ep8t_local_gate_up_swiglu(st, pl, lp[0], d_spans, sl, lp[1], lp[3], lp[4], lp[5], lp[6], d_htmp, R, lalpha,
                                      errcode, errbuf, errsz) ||
        !rt_ep8t_exec_proj(st, pl, 2, R, lalpha, 0, 0, (uint64_t)mp.d_cw, (uint64_t)mp.d_sc, lp[5], lp[2], 0, lp[6],
                           d_htmp, 0, sl, 15, errcode, errbuf, errsz) ||
        !rt_ep8t_copy_spans(st, lp[0], lp[2], d_spans, ns, D, 1, errcode, errbuf, errsz) ||
        !rt_ep8t_alltoallv(st, pg, lp[0], pl->sched.recv_cnt, pl->sched.recv_off, sl[20]->dev_ptr, pl->sched.send_cnt,
                           pl->sched.send_off, D, errcode, errbuf, errsz))
        goto cleanup;
    if (cc_ok) {
        int64_t ccfg[13] = {2,
                            0,
                            0,
                            0,
                            0,
                            mp.tk,
                            mp.send_bytes,
                            mp.logits_bytes,
                            (int64_t)sl[20]->dev_ptr,
                            (int64_t)sl[15]->dev_ptr,
                            (int64_t)sl[16]->dev_ptr,
                            (int64_t)sl[17]->dev_ptr,
                            (int64_t)sl[18]->dev_ptr};
        int64_t breqs[20][3];
        int64_t nb = w8d_ep8_plan_buf_reqs((const uint8_t *)pl, (int64_t)sizeof(*pl), (const uint8_t *)ccfg,
                                           (int64_t)sizeof(ccfg), (uint8_t *)breqs, (int64_t)sizeof(breqs));
        if (nb < 0 || !rt_ep8t_apply_buf_reqs(st, pl, breqs, nb, NULL, true)) {
            if (!st->poisoned) (void)rt_cuda_sync(st);
            rt_ep8t_free_plan_comm_cache(st, pl);
            cc_ok = false;
        }
    }
    {
        uint64_t kp[8] = {(uint64_t)sl[20]->dev_ptr, (uint64_t)sl[18]->dev_ptr, (uint64_t)sl[17]->dev_ptr,
                          (uint64_t)sl[21]->dev_ptr};
        int64_t ks[8] = {T, D, I, E, K, 0, 0, 0};
        if (!rt_ep8t_run_k(st, 6, kp, ks, errcode, errbuf, errsz)) goto cleanup;
    }
    pl->valid = true;
    pl->has_cache = (cache_bwd == 1);
    pl->has_comm_cache = cc_ok;
    if (cache_bwd == 2 && payload && psz > 0) snprintf(payload, psz, "%d", cc_ok ? 1 : 0);
    ok = true;
cleanup:
    if (!ok) {
        if (!st->poisoned) (void)rt_cuda_sync(st);
        rt_ep8t_free_plan_comm_cache(st, pl);
    }
    for (int i = 0; i < 4; ++i)
        if (tmp_h[i]) rt_free_slot_idx(st, rt_handle_slot(tmp_h[i]));
    return ok ? 1 : -1;
}

/* -------------------------------------------------------------------------
 * RPC 5: EP8T_MOE_EP_BWD (40 args)
 * ------------------------------------------------------------------------- */
static int rt_ep8t_moe_ep_bwd(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    int64_t sv[11] = {0};
    double lora_alpha_d = 0.0, aux_alpha_d = 0.0;
    RtDistGroup *pg = NULL;
    RtEp8tPlan *pl = NULL;
    RtSlot *sl[28] = {0};
    RtEp8MoePlan mp = {0};
    uint64_t ko[11] = {0};
    if (!rt_ep8t_moe_prep(st, true, a, sv, &lora_alpha_d, &aux_alpha_d, &pg, &pl, sl, &mp, ko, errcode, errbuf, errsz))
        return -1;
    int T = (int)sv[4], D = (int)sv[5], I = (int)sv[6], E = (int)sv[7], K = (int)sv[8], R = (int)sv[9],
        norm_topk = (int)sv[10], W = pg ? pg->world_size : 1, lrows = (int)pl->sched.local_rows;
    uint32_t ns = (uint32_t)pl->sched.n_spans;
    bool ok = false, from_comm = ko[1] != 0;
    int has_r = (R > 0 && lrows > 0) ? 2 : 0, sp_i = 12 + has_r, rm_i = sp_i + (ns > 0 ? 1 : 0);
    CUdeviceptr bp[20] = {0};
    int64_t bcfg[8] = {1, from_comm ? 1 : 0, R, T, E, mp.tk, mp.send_bytes, mp.logits_bytes};
    if (!rt_ep8t_ensure_stage_bufs(st, pl, bcfg, 12, ns, sp_i, bp, errcode, errbuf, errsz)) goto cleanup;
    CUdeviceptr d_gtmp = has_r ? bp[12] : 0, d_htmp = has_r ? bp[13] : 0, d_spans = ns > 0 ? bp[sp_i] : 0;
    CUdeviceptr c_lx = from_comm ? bp[rm_i] : (CUdeviceptr)ko[7], c_gt = from_comm ? bp[rm_i + 1] : (CUdeviceptr)ko[8];
    CUdeviceptr c_up = from_comm ? bp[rm_i + 2] : (CUdeviceptr)ko[9], c_ac = from_comm ? bp[rm_i + 3] : (CUdeviceptr)ko[10];
    float lalpha = (float)lora_alpha_d;
    if (from_comm && !rt_ep8t_local_gate_up_swiglu(st, pl, pl->c_recv.ptr, d_spans, sl, c_lx, c_gt, c_up, c_ac, bp[11],
                                                   d_htmp, R, lalpha, errcode, errbuf, errsz))
        goto cleanup;
    {
        uint64_t cbp[8] = {(uint64_t)sl[2]->dev_ptr, ko[2], ko[6], ko[5], (uint64_t)bp[1], (uint64_t)bp[0]};
        int64_t ks[8] = {T, D, I, E, K, norm_topk, mp.route_gx, 0};
        if (!rt_ep8t_run_k(st, 7, cbp, ks, errcode, errbuf, errsz)) goto cleanup;
        if (aux_alpha_d > 0.0 &&
            rt_ep8t_h2d_async(st, bp[3], pl->sched.global_counts, (size_t)E * 4u) != CUDA_SUCCESS) {
            RT_EP8T_ERR("ERR_CUDA", "EP8T_MOE_EP_BWD: gcnt upload failed");
            goto cleanup;
        }
        double tg = (double)T * (double)W;
        ks[7] = aux_alpha_d > 0.0 ? rt_ep8t_f32_bits(aux_alpha_d * (double)E / (tg * tg * (double)K)) : 0;
        uint64_t rbp[8] = {ko[3], ko[4], ko[5], (uint64_t)bp[0], aux_alpha_d > 0.0 ? (uint64_t)bp[3] : 0,
                           (uint64_t)bp[2]};
        if (!rt_ep8t_run_k(st, 8, rbp, ks, errcode, errbuf, errsz) ||
            !rt_ep8t_gemm(st, bp[2], CUDA_R_16BF, sl[0]->dev_ptr, CUDA_R_16BF, sl[21]->dev_ptr, CUDA_R_32F, E, D, T,
                          true, false, 1.0f, 0.0f, errcode, errbuf, errsz))
            goto cleanup;
    }
    if (!rt_ep8t_alltoallv(st, pg, bp[1], pl->sched.send_cnt, pl->sched.send_off, bp[4], pl->sched.recv_cnt,
                           pl->sched.recv_off, D, errcode, errbuf, errsz))
        goto cleanup;
    if (pl->sched.batched && lrows > 0 &&
        st->cu.cuMemsetD32Async(bp[5], 0u, (size_t)pl->sched.local_d_bytes / 4u, st->cu.stream) != CUDA_SUCCESS) {
        RT_EP8T_ERR("ERR_CUDA", "EP8T_MOE_EP_BWD: zero padded local_dy failed");
        goto cleanup;
    }
    if (!rt_ep8t_copy_spans(st, bp[4], bp[5], d_spans, ns, D, 0, errcode, errbuf, errsz)) goto cleanup;
    if (R > 0) {
        size_t ns6[6] = {(size_t)mp.n_rd, (size_t)mp.n_ri, (size_t)mp.n_rd,
                         (size_t)mp.n_ri, (size_t)mp.n_ri, (size_t)mp.n_rd};
        for (int i = 0; i < 6; ++i) {
            if (st->cu.cuMemsetD32Async(sl[22 + i]->dev_ptr, 0u, ns6[i], st->cu.stream) != CUDA_SUCCESS) {
                RT_EP8T_ERR("ERR_CUDA", "EP8T_MOE_EP_BWD: zero LoRA grads failed");
                goto cleanup;
            }
        }
    }
    if (!rt_ep8t_exec_proj(st, pl, 3, R, lalpha, (uint64_t)mp.g_cw, (uint64_t)mp.g_sc, (uint64_t)mp.d_cw,
                           (uint64_t)mp.d_sc, c_ac, bp[5], bp[7], bp[11], d_htmp, d_gtmp, sl, 28, errcode, errbuf,
                           errsz))
        goto cleanup;
    if (lrows > 0) {
        uint64_t sbp[8] = {(uint64_t)c_gt, (uint64_t)c_up, (uint64_t)bp[7], (uint64_t)bp[8], (uint64_t)bp[9]};
        int64_t ks[8] = {0, 0, 0, 0, 0, 0, pl->sched.swiglu_gx, (int64_t)(uint32_t)lrows * (int64_t)(uint32_t)I};
        if (!rt_ep8t_run_k(st, 9, sbp, ks, errcode, errbuf, errsz)) goto cleanup;
    }
    if (!rt_ep8t_exec_proj(st, pl, 4, R, lalpha, (uint64_t)mp.g_cw, (uint64_t)mp.g_sc, (uint64_t)mp.d_cw,
                           (uint64_t)mp.d_sc, c_lx, bp[8], bp[6], bp[11], d_htmp, d_gtmp, sl, 28, errcode, errbuf,
                           errsz) ||
        !rt_ep8t_exec_proj(st, pl, 5, R, lalpha, (uint64_t)mp.g_cw, (uint64_t)mp.g_sc, (uint64_t)mp.d_cw,
                           (uint64_t)mp.d_sc, c_lx, bp[9], bp[6], bp[11], d_htmp, d_gtmp, sl, 28, errcode, errbuf,
                           errsz) ||
        !rt_ep8t_copy_spans(st, bp[4], bp[6], d_spans, ns, D, 1, errcode, errbuf, errsz) ||
        !rt_ep8t_alltoallv(st, pg, bp[4], pl->sched.recv_cnt, pl->sched.recv_off, bp[10], pl->sched.send_cnt,
                           pl->sched.send_off, D, errcode, errbuf, errsz))
        goto cleanup;
    {
        uint64_t scp[8] = {(uint64_t)bp[10], ko[6], (uint64_t)sl[20]->dev_ptr};
        int64_t ks[8] = {T, D, I, E, K, 0, 0, 0};
        if (!rt_ep8t_run_k(st, 10, scp, ks, errcode, errbuf, errsz) ||
            !rt_ep8t_gemm(st, bp[2], CUDA_R_16BF, sl[1]->dev_ptr, CUDA_R_16BF, sl[20]->dev_ptr, CUDA_R_16BF, T, D, E,
                          false, false, 1.0f, 1.0f, errcode, errbuf, errsz))
            goto cleanup;
    }
    ok = true;
cleanup:
    if (!ok && !st->poisoned) (void)rt_cuda_sync(st);
    pl->has_cache = false;
    pl->has_comm_cache = false;
    pl->valid = false;
    return ok ? 1 : -1;
}

/* Returns 1 handled OK, -1 handled error, 0 not an EP8T_ verb. */
static int rt_cuda_ep8t_try_dispatch(RtState *st, const char *verb, char **toks, int ntoks,
                                     char *payload, size_t psz, char *errcode, char *errbuf, size_t errsz) {
    int64_t vid = ep8_as_classify_verb((const uint8_t *)verb, (int64_t)strlen(verb), ntoks);
    if (vid == 0) return 0;
    payload[0] = '\0';
    if (vid == -1) {
        RT_EP8T_ERR("ERR_PARSE", "unknown EP8T verb");
        return -1;
    }
    if (vid <= -100) {
        RT_EP8T_ERR("ERR_PARSE", "%s expects %d arguments", verb, (int)(-vid - 100));
        return -1;
    }
    if (g_ep8t.owner && g_ep8t.owner != st) {
        RT_EP8T_ERR("ERR_BUSY", "EP8T module is currently owned by another live session");
        return -1;
    }
    if (vid == 2) {
        int reset = 0;
        if (!rt_parse_int(toks[3], &reset) || (reset != 0 && reset != 1)) {
            RT_EP8T_ERR("ERR_PARSE", "EP8T_COMM_STATS expects 0 or 1");
            return -1;
        }
        rt_ep8t_drain_a2a_events(st);
        snprintf(payload, psz, "%.6f %" PRIu64 " %" PRIu64, g_ep8t.a2a_ms, g_ep8t.a2a_bytes, g_ep8t.a2a_calls);
        if (reset) { g_ep8t.a2a_ms = 0.0; g_ep8t.a2a_bytes = 0u; g_ep8t.a2a_calls = 0u; }
        return 1;
    }
    if (!rt_l3_supported(st)) {
        RT_EP8T_ERR("ERR_UNSUPPORTED", "EP8T kernels require an sm_80+ NVIDIA CUDA device");
        return -1;
    }
    char **a = toks + 3;
    switch ((int)vid) {
    case 1:
        rt_ep8t_release_idle_comm_caches(st);
        return rt_ep8t_ensure_module(st, errcode, errbuf, errsz) ? 1 : -1;
    case 3:
        return rt_ep8t_load_moe_shard_w4(st, a, errcode, errbuf, errsz);
    case 4:
        return rt_ep8t_w4_quant_synth(st, a, errcode, errbuf, errsz);
    case 5:
        return rt_ep8t_auxfree_bias_upd(st, a, errcode, errbuf, errsz);
    case 6:
        return rt_ep8t_moe_ep_fwd(st, a, payload, psz, errcode, errbuf, errsz);
    case 7:
        return rt_ep8t_moe_ep_bwd(st, a, errcode, errbuf, errsz);
    case 8:
        rt_ep8t_release_all_caches(st);
        return 1;
    default:
        return -1;
    }
}

#endif /* ALIEN_ML_RT_CUDA_EP8_TRAIN_H */
