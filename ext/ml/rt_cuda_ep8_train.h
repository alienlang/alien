#ifndef ALIEN_ML_RT_CUDA_EP8_TRAIN_H
#define ALIEN_ML_RT_CUDA_EP8_TRAIN_H

/* EP=1..16 MoE training. The W3D and W8D leaves validate tensors, build the
 * routing and projection schedules and select cache/rematerialization buffers.
 * Only the runtime owns CUDA pointers, slots, events and the NCCL group. */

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
#define EP8_FAIL(rc, ...) do { RT_EP8T_ERR(__VA_ARGS__); return (rc); } while (0)
#define EP8_ARGS errcode, errbuf, errsz

typedef struct { CUdeviceptr ptr; size_t cap; } RtEp8tBuf;

/* Scratch ids are assigned by w8d_ep8_plan_buf_reqs. Only the pre-route
 * buffers are acquired outside its allocation list. */
enum { RT_EP8T_SCR_LOGITS = 0, RT_EP8T_SCR_SRC_OFFS = 1, RT_EP8T_SCR_SEND = 3,
       RT_EP8T_SCR_GCNT = 16, RT_EP8T_SCR_COUNT = 24 };

#define EP8_AT(T, f, n) (offsetof(T, f) == (n))
/* Flat C-ABI descriptors pinned to struct-layout definitions in rt_ep8_train_leaves.aln. */
typedef struct { int64_t dev_ptr, numel, nbytes, dtype, present; } RtEp8SlotDesc;

typedef struct { int64_t op, d[7]; } RtEp8SimpleReq;
typedef struct { int64_t v[7], err; } RtEp8SimplePlan;
typedef struct {
    int64_t is_bwd, w, rank, t_tok, d, inter, e, k, r, norm_topk, flags, pl_valid, pl_has_cache, pl_key_ok;
} RtEp8MoeReq;
typedef struct {
    int64_t e_local, tk, g_cw, g_sc, d_cw, d_sc, logits_bytes, send_bytes, route_gx, n_rd, n_ri, err;
} RtEp8MoePlan;
typedef struct { int64_t w, rank, e, e_local, d, inter, has_batched_gemm; } RtEp8PlanCfg;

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

#define EP8_SCHED(f, n) (offsetof(RtEp8tSched, f) == (n))
#define EP8_REQ(f, n) (offsetof(RtEp8MoeReq, f) == (n))
#define EP8_MOE(f, n) (offsetof(RtEp8MoePlan, f) == (n))
_Static_assert(sizeof(RtEp8SlotDesc) == 40 && EP8_AT(RtEp8SlotDesc, dev_ptr, 0) && EP8_AT(RtEp8SlotDesc, numel, 8) &&
    EP8_AT(RtEp8SlotDesc, nbytes, 16) && EP8_AT(RtEp8SlotDesc, dtype, 24) && EP8_AT(RtEp8SlotDesc, present, 32) &&
    sizeof(RtEp8SimpleReq) == 64 && EP8_AT(RtEp8SimpleReq, op, 0) && EP8_AT(RtEp8SimpleReq, d, 8) &&
    sizeof(RtEp8SimplePlan) == 64 && EP8_AT(RtEp8SimplePlan, v, 0) && EP8_AT(RtEp8SimplePlan, err, 56) &&
    sizeof(RtEp8MoeReq) == 112 && EP8_REQ(is_bwd, 0) && EP8_REQ(w, 8) && EP8_REQ(rank, 16) && EP8_REQ(t_tok, 24) &&
    EP8_REQ(d, 32) && EP8_REQ(inter, 40) && EP8_REQ(e, 48) && EP8_REQ(k, 56) && EP8_REQ(r, 64) &&
    EP8_REQ(norm_topk, 72) && EP8_REQ(flags, 80) && EP8_REQ(pl_valid, 88) && EP8_REQ(pl_has_cache, 96) &&
    EP8_REQ(pl_key_ok, 104) && sizeof(RtEp8MoePlan) == 96 && EP8_MOE(e_local, 0) && EP8_MOE(tk, 8) &&
    EP8_MOE(g_cw, 16) && EP8_MOE(g_sc, 24) && EP8_MOE(d_cw, 32) && EP8_MOE(d_sc, 40) && EP8_MOE(logits_bytes, 48) &&
    EP8_MOE(send_bytes, 56) && EP8_MOE(route_gx, 64) && EP8_MOE(n_rd, 72) && EP8_MOE(n_ri, 80) && EP8_MOE(err, 88) &&
    sizeof(RtEp8PlanCfg) == 56 && EP8_AT(RtEp8PlanCfg, w, 0) && EP8_AT(RtEp8PlanCfg, rank, 8) &&
    EP8_AT(RtEp8PlanCfg, e, 16) && EP8_AT(RtEp8PlanCfg, e_local, 24) && EP8_AT(RtEp8PlanCfg, d, 32) &&
    EP8_AT(RtEp8PlanCfg, inter, 40) && EP8_AT(RtEp8PlanCfg, has_batched_gemm, 48) && sizeof(RtEp8tSched) == 53600 &&
    EP8_SCHED(total_recv, 0) && EP8_SCHED(c_max, 8) && EP8_SCHED(batched, 16) && EP8_SCHED(n_spans, 24) &&
    EP8_SCHED(local_rows, 32) && EP8_SCHED(recv_bytes, 40) && EP8_SCHED(local_d_bytes, 48) &&
    EP8_SCHED(inter_bytes, 56) && EP8_SCHED(wtmp_bytes, 64) && EP8_SCHED(swiglu_gx, 72) && EP8_SCHED(err, 80) &&
    EP8_SCHED(send_cnt, 88) && EP8_SCHED(send_off, 152) && EP8_SCHED(recv_cnt, 216) && EP8_SCHED(recv_off, 280) &&
    EP8_SCHED(exp_offs, 344) && EP8_SCHED(src_offs, 1372) && EP8_SCHED(global_counts, 2400) &&
    EP8_SCHED(exp_cur, 3424) && EP8_SCHED(spans, 4448), "RtEp8 flat descriptor layout mismatch");
#undef EP8_SCHED
#undef EP8_REQ
#undef EP8_MOE
_Static_assert(DT_F32 == 0 && DT_I32 == 2 && DT_U32 == 3 && DT_BF16 == 8 && RT_EP8T_MAX_WORLD == 16 &&
               RT_EP8T_MAX_EXPERTS == 256 && RT_EP8T_MAX_PLANS == 64 && RT_EP8T_MAX_EV == 512 &&
               RT_EP8T_SCR_COUNT == 24 && RT_MAX_SLOT_BYTES == UINT64_C(68719476736), "EP8T constants");

/* Each borrowed byte slice occupies two C ABI arguments. */
#define EP8_RO const uint8_t *, int64_t
#define EP8_RW uint8_t *, int64_t
#ifndef ALIEN_ML_HAVE_W8D_NCCL_TP_EP_LEAVES
#error "ext/ml/rt_cuda_ep8_train.h requires -DALIEN_ML_HAVE_W8D_NCCL_TP_EP_LEAVES + rt_w8d_nccl_tp_ep_leaves_c.o"
#endif

#ifndef ALIEN_ML_RT_W8D_SPAN_DEFINED
#define ALIEN_ML_RT_W8D_SPAN_DEFINED 1
typedef struct { uint32_t off, slen; } RtW8dSpan;
_Static_assert(sizeof(RtW8dSpan) == 8 && EP8_AT(RtW8dSpan, off, 0) && EP8_AT(RtW8dSpan, slen, 4),
    "RtW8dSpan layout");
#endif

typedef struct { int64_t kind; uint64_t a, b, c; int64_t sa, sb, sc, m, n, k, flags, ab_bits; } RtW8dEp8Op;
typedef struct {
    int64_t to;
    uint64_t send_ptr;
    int64_t send_numel, from;
    uint64_t recv_ptr;
    int64_t recv_numel;
} RtW8dEp8A2aOp;
#define EP8_OP(f, n) (offsetof(RtW8dEp8Op, f) == (n))
_Static_assert(sizeof(RtW8dEp8Op) == 96 && EP8_OP(kind, 0) && EP8_OP(a, 8) && EP8_OP(b, 16) && EP8_OP(c, 24) &&
    EP8_OP(sa, 32) && EP8_OP(sb, 40) && EP8_OP(sc, 48) && EP8_OP(m, 56) && EP8_OP(n, 64) && EP8_OP(k, 72) &&
    EP8_OP(flags, 80) && EP8_OP(ab_bits, 88) && sizeof(RtW8dEp8A2aOp) == 48 && EP8_AT(RtW8dEp8A2aOp, to, 0) &&
    EP8_AT(RtW8dEp8A2aOp, send_ptr, 8) && EP8_AT(RtW8dEp8A2aOp, send_numel, 16) && EP8_AT(RtW8dEp8A2aOp, from, 24) &&
    EP8_AT(RtW8dEp8A2aOp, recv_ptr, 32) && EP8_AT(RtW8dEp8A2aOp, recv_numel, 40),
    "W8D EP8 flat struct layout mismatch");
#undef EP8_OP

extern int64_t w8d_ep8_collect_cleanup(EP8_RW, int64_t mode_pi, EP8_RW, EP8_RW);
extern int64_t w8d_ep8_plan_buf_reqs(EP8_RO, EP8_RO, EP8_RW);
extern int64_t w8d_ep8_build_proj_ops(EP8_RO, EP8_RO, EP8_RO, EP8_RW);
extern int64_t w8d_ep8_plan_a2av(EP8_RO, EP8_RO, EP8_RW);
extern int64_t w8d_ep8_plan_shard_load(EP8_RO, EP8_RW, EP8_RW);
extern int64_t w8d_ep8_plan_key_init(EP8_RW, EP8_RO, int64_t mode, EP8_RW);
extern int64_t w8d_ep8_parse_moe_scalars(int64_t is_bwd, EP8_RO, EP8_RO, EP8_RW);
extern int64_t w8d_ep8_plan_klaunch(int64_t op, EP8_RO, EP8_RO, EP8_RW);

typedef struct {
    int64_t kind, sub;
    uint64_t p[8];
    int64_t s[8];
} RtEp8StepOp;
_Static_assert(sizeof(RtEp8StepOp) == 144 && EP8_AT(RtEp8StepOp, kind, 0) && EP8_AT(RtEp8StepOp, sub, 8) &&
    EP8_AT(RtEp8StepOp, p, 16) && EP8_AT(RtEp8StepOp, s, 80), "RtEp8StepOp layout mismatch");

#ifndef ALIEN_ML_HAVE_W3D_LEAVES
#error "ext/ml/rt_cuda_ep8_train.h requires -DALIEN_ML_HAVE_W3D_LEAVES + rt_ep8_train_leaves.o"
#endif
extern int64_t ep8_as_classify_verb(EP8_RO, int64_t ntoks);
extern int64_t ep8_as_a2a_xfer_bytes(EP8_RO, int64_t w, int64_t rank, int64_t d);
extern int64_t ep8_as_buf_grow(int64_t need, EP8_RW);
extern int64_t ep8_as_dequant_gx(int64_t n, int64_t k);
extern int64_t ep8_as_plan_simple(EP8_RO, EP8_RO, EP8_RW);
extern int64_t ep8_as_validate_moe(EP8_RO, EP8_RO, EP8_RW);
extern int64_t ep8_as_build_plan(EP8_RO, EP8_RO, EP8_RW);
extern int64_t ep8_as_prep_idx(int64_t is_bwd, EP8_RW);
extern int64_t ep8_as_shard_check(EP8_RO, EP8_RO, EP8_RO, EP8_RW);
extern int64_t ep8_as_prep_validate(EP8_RO, EP8_RO, EP8_RO, EP8_RO, EP8_RW);
extern int64_t ep8_as_plan_ops(int64_t phase, EP8_RO, EP8_RO, EP8_RO, EP8_RO, EP8_RO, EP8_RW);
#undef EP8_RO
#undef EP8_RW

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

#define EP8_IN(v) (const uint8_t *)&(v), (int64_t)sizeof(v)
#define EP8_OUT(v) (uint8_t *)&(v), (int64_t)sizeof(v)
static RtEp8tState g_ep8t;
#define EP8_PLAN(f, n) (offsetof(RtEp8tPlan, f) == (n))
_Static_assert(sizeof(RtEp8tBuf) == 16 && EP8_AT(RtEp8tBuf, ptr, 0) && EP8_AT(RtEp8tBuf, cap, 8) &&
    sizeof(RtEp8tPlan) == 53800 && EP8_PLAN(valid, 0) && EP8_PLAN(has_cache, 1) && EP8_PLAN(has_comm_cache, 2) &&
    EP8_PLAN(W, 4) && EP8_PLAN(rank, 8) && EP8_PLAN(E, 12) && EP8_PLAN(E_local, 16) && EP8_PLAN(T, 20) &&
    EP8_PLAN(D, 24) && EP8_PLAN(I, 28) && EP8_PLAN(K, 32) && EP8_PLAN(sched, 40) && EP8_PLAN(c_max, 48) &&
    EP8_PLAN(batched, 56) && EP8_PLAN(n_spans, 64) && EP8_PLAN(local_rows, 72) && EP8_PLAN(recv_bytes, 80) &&
    EP8_PLAN(local_d_bytes, 88) && EP8_PLAN(inter_bytes, 96) && EP8_PLAN(wtmp_bytes, 104) && EP8_PLAN(exp_offs, 384) &&
    EP8_PLAN(c_local_x, 53640) && EP8_PLAN(c_gate, 53656) && EP8_PLAN(c_up, 53672) && EP8_PLAN(c_act, 53688) &&
    EP8_PLAN(c_recv, 53704) && EP8_PLAN(c_ret, 53720) && EP8_PLAN(c_probs, 53736) && EP8_PLAN(c_ids, 53752) &&
    EP8_PLAN(c_wts, 53768) && EP8_PLAN(c_perm, 53784) && sizeof(RtEp8tState) == 3451944 &&
    EP8_AT(RtEp8tState, plans, 120) && EP8_AT(RtEp8tState, scr, 3443320) && EP8_AT(RtEp8tState, ev_start, 3443704) &&
    EP8_AT(RtEp8tState, ev_end, 3447800) && EP8_AT(RtEp8tState, ev_count, 3451896),
    "W8D RtEp8tState layout mismatch");
#undef EP8_PLAN

static void rt_ep8t_pack_slot(const RtSlot *s, RtEp8SlotDesc *d) {
    *d = s ? (RtEp8SlotDesc){s->dev_ptr, s->numel, s->nbytes, s->dtype, 1} : (RtEp8SlotDesc){0};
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
    if (!st->cu.cuMemcpyDtoD_v2) return (CUresult)801;
    CUresult r = rt_cuda_sync(st);
    return r != CUDA_SUCCESS ? r : st->cu.cuMemcpyDtoD_v2(dst, src, n);
}

static bool rt_ep8t_buf_ensure(RtState *st, RtEp8tBuf *b, size_t need, CUdeviceptr *out) {
    uint64_t sz[2] = {0, 0};
    if (ep8_as_buf_grow((int64_t)need, EP8_OUT(sz)) != 0) return false;
    size_t want = (size_t)sz[0], grow = (size_t)sz[1], alloc = 0;
    if (b->ptr && b->cap >= want) {
        *out = b->ptr;
        return true;
    }
    if (b->ptr) {
        (void)rt_cuda_sync(st);
        rt_cuda_free_dev(st, b->ptr, b->cap);
        *b = (RtEp8tBuf){0};
    }
    CUdeviceptr p = 0;
    if (!rt_cuda_alloc_dev(st, grow, &p, &alloc) && !rt_cuda_alloc_dev(st, want, &p, &alloc)) return false;
    *b = (RtEp8tBuf){p, alloc};
    *out = p;
    return true;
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
    int64_t pk = w8d_ep8_collect_cleanup(EP8_OUT(g_ep8t), (int64_t)mode | ((int64_t)plan_idx << 8), EP8_OUT(bufs),
                                         (uint8_t *)evs, mode == 4 ? (int64_t)sizeof(evs) : 0);
    if (pk < 0) return;
    int64_t nb = pk & ((1LL << 20) - 1), ne = (pk >> 20) & ((1LL << 20) - 1), any = (pk >> 40) & 1;
    bool cu_ok = st && st->is_cuda && st->cu.loaded && !st->poisoned;
    if (do_sync && any && cu_ok) (void)rt_cuda_sync(st);
    if (cu_ok && st->cu.cuEventDestroy_v2) for (int64_t i = 0; i < ne; ++i) (void)st->cu.cuEventDestroy_v2(evs[i]);
    if (st && st->is_cuda && st->cu.loaded)
        for (int64_t i = 0; i < nb; ++i) if (bufs[i].ptr) rt_cuda_free_dev(st, bufs[i].ptr, bufs[i].cap);
}

static void rt_ep8t_release_all_caches(RtState *st) { rt_ep8t_do_cleanup(st, 2, 0, true); }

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
        EP8_FAIL(false, "ERR_BUSY", "EP8T module is currently owned by another live session");
    }
    if (!st || !st->is_cuda || !st->cu.loaded || st->cu.is_mock || !rt_l3_supported(st))
        EP8_FAIL(false, "ERR_UNSUPPORTED", "EP8T kernels require an sm_80+ CUDA device");
#ifndef ALIEN_ML_HAVE_GENERATED_PTX
    EP8_FAIL(false, "ERR_NO_CUDA", "EP8T built without generated PTX overlay");
#else
    CUmodule mod = NULL;
    CUresult r = st->cu.cuModuleLoadDataEx(&mod, RT_EP8T_PTX, 0, NULL, NULL);
    if (r != CUDA_SUCCESS) EP8_FAIL(false, "ERR_CUDA", "cuModuleLoadDataEx(ep8t) failed: %d", (int)r);
    static const char *const names[14] = {
        "ep8t_route_fwd", "ep8t_route_bwd", "ep8t_aux_loss_calc", "ep8t_auxfree_bias_upd", "ep8t_build_perm",
        "ep8t_gather_rows_bf16", "ep8t_copy_spans_bf16", "ep8t_combine_fwd_bf16", "ep8t_combine_bwd_bf16",
        "ep8t_scatter_dx_bf16", "ep8t_w4_dequant_bf16", "ep8t_w4_quant_g128", "ep8t_swiglu_fwd_bf16",
        "ep8t_swiglu_bwd_bf16"};
    for (int i = 0; i < 14; ++i) {
        if (st->cu.cuModuleGetFunction(&g_ep8t.fns[i], mod, names[i]) != CUDA_SUCCESS) {
            st->cu.cuModuleUnload(mod);
            memset(&g_ep8t, 0, sizeof(g_ep8t));
            EP8_FAIL(false, "ERR_CUDA", "cuModuleGetFunction(%s) failed", names[i]);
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
    if (gx > 0x7FFFFFFFu || gy > 65535u)
        EP8_FAIL(false, "ERR_INVALID_ARG", "EP8T kernel grid overflow (gx=%u gy=%u)", gx, gy);
    CUresult r = st->cu.cuLaunchKernel(fn, gx, gy, 1u, bx, 1u, 1u, 0u, st->cu.stream, params, NULL);
    if (r != CUDA_SUCCESS) EP8_FAIL(false, "ERR_CUDA", "EP8T kernel launch failed: %d", (int)r);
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
    if (na < 1 || na > 11 || plan[0] >= 14u) EP8_FAIL(false, "ERR_INTERNAL", "EP8T klaunch plan failed");
    void *params[11];
    for (int64_t i = 0; i < na; ++i) params[i] = &plan[5 + i];
    return rt_ep8t_launch(st, g_ep8t.fns[plan[0]], (unsigned)plan[1], (unsigned)plan[2], (unsigned)plan[3], params,
                          EP8_ARGS);
}

static bool rt_ep8t_parse_f64(const char *s, double *out) {
    if (!s || !*s) return false;
    char *end = NULL; errno = 0;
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
    if (!st->cublas.loaded || (B_cnt ? !st->cublas.cublasGemmStridedBatchedEx : !st->cublas.cublasGemmEx))
        EP8_FAIL(false, "ERR_UNSUPPORTED", "EP8T requires cuBLAS GEMM API");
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
    if (cs != CUBLAS_STATUS_SUCCESS)
        EP8_FAIL(false, "ERR_CUDA", "EP8T cuBLAS GEMM failed: %d (B=%d M=%d N=%d K=%d)", (int)cs, B_cnt, M, N, K);
    return true;
}

/* Variable-length NCCL All-to-All (zero padding): sends/recvs BF16 rows of width D with async CUDA-event stats. */
static bool rt_ep8t_alltoallv(RtState *st, RtDistGroup *pg,
                              CUdeviceptr send_ptr, const int32_t *send_cnt, const int32_t *send_off,
                              CUdeviceptr recv_ptr, const int32_t *recv_cnt, const int32_t *recv_off,
                              int D, char *errcode, char *errbuf, size_t errsz) {
    int W = pg ? pg->world_size : 1, r = pg ? pg->rank : 0;
    if (W < 1 || W > RT_EP8T_MAX_WORLD || r < 0 || r >= W)
        EP8_FAIL(false, "ERR_INVALID_ARG", "EP8T alltoallv schedule invalid");
    CUstream stream = st->cu.stream;
    uint64_t xfer_bytes = (uint64_t)ep8_as_a2a_xfer_bytes((const uint8_t *)send_cnt, (int64_t)(W * 4), W, r, D);
    int32_t co[4 * RT_EP8T_MAX_WORLD];
    const int32_t *vecs[4] = {send_cnt, send_off, recv_cnt, recv_off};
    for (int i = 0; i < 4; ++i) memcpy(co + i * W, vecs[i], (size_t)W * 4u);
    int64_t meta[6] = {W, r, D, (int64_t)send_ptr, (int64_t)recv_ptr, 0};
    RtW8dEp8A2aOp ops[RT_EP8T_MAX_WORLD];
    int64_t nops = w8d_ep8_plan_a2av(EP8_IN(meta), (const uint8_t *)co, (int64_t)((size_t)(4 * W) * 4u), EP8_OUT(ops));
    if (nops < 1 || nops > W) EP8_FAIL(false, "ERR_INVALID_ARG", "EP8T alltoallv schedule invalid");
    int ev_idx = -1;
    if (W > 1 && st->cu.cuEventCreate && st->cu.cuEventRecord && st->cu.cuEventElapsedTime) {
        if (g_ep8t.ev_count >= RT_EP8T_MAX_EV) rt_ep8t_drain_a2a_events(st);
        ev_idx = g_ep8t.ev_count;
        if ((!g_ep8t.ev_start[ev_idx] && st->cu.cuEventCreate(&g_ep8t.ev_start[ev_idx], 0u) != CUDA_SUCCESS) ||
            (!g_ep8t.ev_end[ev_idx] && st->cu.cuEventCreate(&g_ep8t.ev_end[ev_idx], 0u) != CUDA_SUCCESS))
            ev_idx = -1;
        else (void)st->cu.cuEventRecord(g_ep8t.ev_start[ev_idx], stream);
    }
    if (ops[0].send_numel > 0 &&
        rt_ep8t_d2d_async(st, (CUdeviceptr)ops[0].recv_ptr, (CUdeviceptr)ops[0].send_ptr, (size_t)ops[0].send_numel) !=
            CUDA_SUCCESS)
        EP8_FAIL(false, "ERR_CUDA", "EP8T alltoallv self copy failed");
    if (W > 1) {
        rt_nccl_p2p_resolve(st);
        if (!pg->is_nccl || !pg->nccl_comm || !g_nccl_p2p.p2p_ok)
            EP8_FAIL(false, "ERR_UNSUPPORTED", "EP8T alltoallv requires live NCCL P2P communicator");
        rt_nccl_track_fallback(st, pg);
        rt_nccl_mark_launch(st);
        bool started = (g_nccl_p2p.ncclGroupStart() == ncclSuccess), ok = started;
        for (int64_t k = 1; ok && k < nops; ++k) {
            if ((ops[k].send_numel > 0 &&
                 g_nccl_p2p.ncclSend((const void *)(uintptr_t)ops[k].send_ptr, (size_t)ops[k].send_numel, ncclBfloat16,
                                     (int)ops[k].to, pg->nccl_comm, stream) != ncclSuccess) ||
                (ops[k].recv_numel > 0 &&
                 g_nccl_p2p.ncclRecv((void *)(uintptr_t)ops[k].recv_ptr, (size_t)ops[k].recv_numel, ncclBfloat16,
                                     (int)ops[k].from, pg->nccl_comm, stream) != ncclSuccess))
                ok = false;
        }
        if (started && g_nccl_p2p.ncclGroupEnd() != ncclSuccess) ok = false;
        rt_track_done(st, stream);
        if (!ok) {
            rt_nccl_abort_comm(pg);
            EP8_FAIL(false, "ERR_DIST_NCCL", "EP8T variable-length alltoallv ncclSend/ncclRecv failed");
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

/* The stage leaf binds the variable W8D request list to six projection contexts.
 * Keep the driver pointers separate from the flat ABI; never persist them in a plan. */
typedef struct {
    uint64_t spans, span_bytes, zero_words, iterations, gx, elements, checkpoint, save_bytes;
    uint64_t grads[6], proj[6][14];
} RtEp8Stage;
_Static_assert(sizeof(RtEp8Stage) == 784 && EP8_AT(RtEp8Stage, grads, 64) && EP8_AT(RtEp8Stage, proj, 112),
    "EP8 stage layout");
typedef struct { int64_t op, cfg[11]; uint64_t key[11], buf[20]; } RtEp8StageReq;
_Static_assert(EP8_AT(RtEp8StageReq, cfg, 8) && EP8_AT(RtEp8StageReq, key, 96) &&
               EP8_AT(RtEp8StageReq, buf, 184) && sizeof(RtEp8StageReq) == 344, "EP8 stage request");
typedef struct {
    RtState *st;
    RtEp8tPlan *pl;
    RtDistGroup *pg;
    char *code, *msg;
    size_t size;
    uint64_t slot[28];
    RtEp8StageReq req;
    RtEp8Stage stage;
} RtEp8Exec;
#define EP8_ERR(x) (x)->code, (x)->msg, (x)->size

static bool rt_ep8t_error(RtEp8Exec *x, const char *code, const char *msg) {
    strcpy(x->code, code);
    snprintf(x->msg, x->size, "%s", msg);
    return false;
}

static bool rt_ep8t_exec_proj(RtEp8Exec *x, int kind) {
    uint64_t *ctx = x->stage.proj[kind];
    for (ctx[1] = 0; ctx[1] < x->stage.iterations; ++ctx[1]) {
        RtW8dEp8Op ops[7];
        int64_t n = w8d_ep8_build_proj_ops(EP8_IN(*x->pl), (const uint8_t *)ctx, 112, EP8_IN(x->slot), EP8_OUT(ops));
        if (n < 0 || n > 7) return rt_ep8t_error(x, "ERR_INTERNAL", "EP8T projection op plan failed");
        for (const RtW8dEp8Op *o = ops; o != ops + n; ++o) {
            if (o->kind == 1) {
                uint64_t a = o->a, b = o->b, c = o->c;
                uint32_t uN = (uint32_t)o->m, uK = (uint32_t)o->n;
                void *params[] = {&a, &b, &c, &uN, &uK};
                if (!rt_ep8t_launch(x->st, g_ep8t.fns[10], (unsigned)ep8_as_dequant_gx(o->m, o->n), 1u, 256u, params,
                                    EP8_ERR(x)))
                    return false;
            } else {
                float ab[2];
                memcpy(ab, &o->ab_bits, sizeof(ab));
                if (!rt_ep8t_gemm_ex(x->st, o->a, CUDA_R_16BF, o->sa, o->b, CUDA_R_16BF, o->sb, o->c,
                                     (o->flags & 4) ? CUDA_R_32F : CUDA_R_16BF, o->sc, o->m, o->n, o->k,
                                     o->kind == 3 ? (int)((uint64_t)o->flags >> 16) : 0, o->flags & 1, o->flags & 2,
                                     ab[0], ab[1], EP8_ERR(x)))
                    return false;
            }
        }
    }
    return true;
}

/* Resolves target_id (0..23 -> g_ep8t.scr, 100..109 -> pl->c_*) and executes buffer-ensure + optional D2D copies. */
static bool rt_ep8t_apply_buf_reqs(RtState *st, RtEp8tPlan *pl, const int64_t reqs[][3], int64_t n,
                                   uint64_t *out_ptrs, bool do_d2d) {
    RtEp8tBuf *pbufs[10] = {&pl->c_local_x, &pl->c_gate, &pl->c_up, &pl->c_act, &pl->c_recv,
                            &pl->c_ret, &pl->c_probs, &pl->c_ids, &pl->c_wts, &pl->c_perm};
    for (int64_t i = 0; i < n; ++i) {
        int64_t tid = reqs[i][0];
        if ((uint64_t)tid >= RT_EP8T_SCR_COUNT && (tid < 100 || tid >= 110)) return false;
        RtEp8tBuf *b = (tid >= 100) ? pbufs[tid - 100] : &g_ep8t.scr[tid];
        CUdeviceptr p = 0;
        if (!rt_ep8t_buf_ensure(st, b, (size_t)reqs[i][1], &p) ||
            (do_d2d && reqs[i][2] &&
             rt_ep8t_d2d_async(st, p, (CUdeviceptr)(uint64_t)reqs[i][2], (size_t)reqs[i][1]) != CUDA_SUCCESS))
            return false;
        if (out_ptrs) out_ptrs[i] = p;
    }
    return true;
}

/* Shared slot lookup + pack + ep8_as_plan_simple validator for simple EP8T RPCs (1..3). */
static bool rt_ep8t_plan_simple_slots(RtState *st, int op, char **sa, int n_sl, const int64_t d[7], RtSlot **sl,
                                      RtEp8SlotDesc *sd, RtEp8SimplePlan *pl, const char *what, char *errcode,
                                      char *errbuf, size_t errsz) {
    for (int i = 0; i < n_sl; ++i) {
        if (!rt_l3_slot(st, sa[i], false, &sl[i]))
            EP8_FAIL(false, "ERR_INVALID_ARG", "%s: invalid tensor handle", what);
        rt_ep8t_pack_slot(sl[i], &sd[i]);
    }
    RtEp8SimpleReq rq = {op, {d[0], d[1], d[2], d[3], d[4], d[5], d[6]}};
    memset(pl, 0, sizeof(*pl));
    if (ep8_as_plan_simple(EP8_IN(rq), (const uint8_t *)sd, (int64_t)((size_t)n_sl * sizeof(RtEp8SlotDesc)),
                           EP8_OUT(*pl)) != 0)
        EP8_FAIL(false, "ERR_INVALID_ARG", "%s: invalid args, dtype, shape, or aliasing", what);
    return true;
}

/* Stream and W4-quantize the local expert shard. */
static int rt_ep8t_load_moe_shard_w4(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    if (st->cu.is_capturing)
        EP8_FAIL(-1, "ERR_INVALID_ARG", "EP8T_LOAD_MOE_SHARD_W4 is not allowed during CUDA Graph capture");
    if (!rt_st_cuda_ok(st) || !rt_ep8t_ensure_module(st, EP8_ARGS)) return -1;
    RtStState *s = rt_st_state(st);
    RtStFile *f = s ? rt_st_file(s, a[0]) : NULL;
    int ia[5] = {0};
    RtSlot *sl[6];
    RtEp8SlotDesc sd[6];
    RtEp8SimplePlan pl;
    for (int i = 0; i < 5; ++i)
        if (!f || !rt_parse_int(a[i + 1], &ia[i]))
            EP8_FAIL(-1, "ERR_INVALID_ARG",
                     "EP8T_LOAD_MOE_SHARD_W4 expects fid layer e_start E_local I(%%128) D(%%128) gc gs uc us dc ds");
    int64_t sd1[7] = {ia[0], ia[1], ia[2], ia[3], ia[4], 0, 0};
    if (!rt_ep8t_plan_simple_slots(st, 1, a + 6, 6, sd1, sl, sd, &pl, "EP8T_LOAD_MOE_SHARD_W4", EP8_ARGS) ||
        !rt_st_ensure_module(st, s, EP8_ARGS))
        return -1;
    CUdeviceptr raw = 0, err = 0;
    size_t raw_alloc = 0, err_alloc = 0;
    bool ok = rt_cuda_alloc_dev(st, (size_t)pl.v[4], &raw, &raw_alloc) && rt_cuda_alloc_dev(st, 4, &err, &err_alloc);
    if (!ok) RT_EP8T_ERR("ERR_OOM", "EP8T_LOAD_MOE_SHARD_W4: temp allocation failed");
    if (ok && st->cu.cuMemsetD32Async(err, 0u, 1, st->cu.stream) != CUDA_SUCCESS) {
        RT_EP8T_ERR("ERR_CUDA", "EP8T_LOAD_MOE_SHARD_W4: cuMemsetD32Async failed");
        ok = false;
    }
    uint32_t g32 = 128u, roff0 = 0u, flag = 0u;
    char tname[160];
    for (int flat = 0; ok && flat < ia[2] * 3; ++flat) {
        int le = flat / 3, p = flat % 3, e = ia[1] + le;
        int64_t jreq[10] = {ia[0], ia[1], le, p, ia[3], ia[4], pl.v[0], pl.v[1], pl.v[2], pl.v[3]};
        uint64_t job[6] = {0}, dst[2] = {0};
        if (w8d_ep8_plan_shard_load(EP8_IN(jreq), EP8_OUT(job), (uint8_t *)tname, 160) < 0) {
            RT_EP8T_ERR("ERR_INVALID_ARG", "EP8T_LOAD_MOE_SHARD_W4: job layout overflow");
            ok = false;
            break;
        }
        int idx = rt_st_lookup(f, tname);
        if (idx < 0) {
            RT_EP8T_ERR("ERR_NOT_FOUND", "EP8T_LOAD_MOE_SHARD_W4: missing expert %d in layer %d", e, ia[0]);
            ok = false;
            break;
        }
        const RtStTensor *t = &f->tensors[idx];
        int sdt = rt_st_dtypes[t->dtype].rt >= 0 ? rt_st_float_code((RtDtype)rt_st_dtypes[t->dtype].rt) : -1;
        int64_t tm[4] = {t->rank, sdt, (int64_t)t->shape[0], (int64_t)t->shape[1]};
        if (ep8_as_shard_check(EP8_IN(job), EP8_IN(tm), EP8_IN(sd), EP8_OUT(dst)) != 0) {
            RT_EP8T_ERR("ERR_INVALID_ARG", "EP8T_LOAD_MOE_SHARD_W4: bad shape/dtype for expert %d", e);
            ok = false;
            break;
        }
        CUdeviceptr dc = dst[0], ds = dst[1];
        uint32_t rows = (uint32_t)job[0], cols = (uint32_t)job[1];
        const RtStShard *sh = &f->shards[t->shard];
        void *qp[] = {&raw, &sdt, &dc, &ds, &rows, &cols, &g32, &roff0, &err};
        ok = rt_st_upload(st, s, sh, sh->data_off + t->begin, t->end - t->begin, raw, NULL, EP8_ARGS) &&
             rt_st_launch(st, s->fn_quant, job[4], qp, EP8_ARGS) > 0;
    }
    if (ok) {
        if (!st->cu.cuMemcpyDtoHAsync_v2 || st->cu.cuMemcpyDtoHAsync_v2(&flag, err, 4, st->cu.stream) != CUDA_SUCCESS ||
            rt_cuda_sync(st) != CUDA_SUCCESS) {
            st->poisoned = true; ok = false;
            RT_EP8T_ERR("ERR_SESSION_POISONED", "EP8T_LOAD_MOE_SHARD_W4: error-flag readback failed");
        } else if (flag) {
            ok = false;
            RT_EP8T_ERR("ERR_INVALID_ARG", "EP8T_LOAD_MOE_SHARD_W4: non-finite expert weight in layer %d", ia[0]);
        }
    }
    if (!ok && !st->poisoned && (raw || err)) (void)rt_cuda_sync(st);
    if (raw) rt_cuda_free_dev(st, raw, raw_alloc);
    if (err) rt_cuda_free_dev(st, err, err_alloc);
    if (ok) s->tensors_loaded += (uint64_t)(uint32_t)ia[2] * 3u;
    return ok ? 1 : -1;
}

/* Simple 1-kernel RPCs: op 2 = EP8T_W4_QUANT_SYNTH, op 3 = EP8T_AUXFREE_BIAS_UPD. */
static int rt_ep8t_simple_k(RtState *st, int op, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *sl[3];
    RtEp8SlotDesc sd[3];
    RtEp8SimplePlan pl;
    int64_t d[7] = {0}, ks[8] = {0};
    int a0 = 0, a1 = 0;
    double f0 = 0.0, f1 = 0.0;
    if (op == 2) {
        if (!rt_parse_int(a[3], &a0) || !rt_parse_int(a[4], &a1))
            EP8_FAIL(-1, "ERR_INVALID_ARG", "EP8T_W4_QUANT_SYNTH expects w_src codes_u32 scales_f32 N K(%%128)");
        d[0] = a0;
        d[1] = a1;
    } else {
        if (!rt_parse_int(a[2], &a0) || !rt_ep8t_parse_f64(a[3], &f0) || !rt_ep8t_parse_f64(a[4], &f1))
            EP8_FAIL(-1, "ERR_INVALID_ARG", "EP8T_AUXFREE_BIAS_UPD expects counts_i32 bias_f32 E gamma max_abs");
        d[0] = a0;
        d[1] = f0 >= 0.0;
        d[2] = f1 > 0.0;
    }
    if (!rt_ep8t_plan_simple_slots(st, op, a, op == 2 ? 3 : 2, d, sl, sd, &pl,
                                   op == 2 ? "EP8T_W4_QUANT_SYNTH" : "EP8T_AUXFREE_BIAS_UPD", EP8_ARGS) ||
        !rt_ep8t_ensure_module(st, EP8_ARGS))
        return -1;
    uint64_t kp[8] = {(uint64_t)sl[0]->dev_ptr, (uint64_t)sl[1]->dev_ptr, op == 2 ? (uint64_t)sl[2]->dev_ptr : 0u};
    if (op == 2) {
        ks[0] = a0;
        ks[1] = a1;
        ks[5] = pl.v[0];
        ks[6] = pl.v[1];
    } else {
        ks[3] = a0;
        ks[5] = rt_ep8t_f32_bits(f0);
        ks[7] = rt_ep8t_f32_bits(f1);
    }
    return rt_ep8t_run_k(st, op == 2 ? 11 : 12, kp, ks, EP8_ARGS) ? 1 : -1;
}

/* A failed optional checkpoint falls back to rematerialization without publishing partial cache state. */
static bool rt_ep8t_checkpoint(RtEp8Exec *x, const RtEp8MoePlan *mp, bool first) {
    int64_t cfg[] = {2, 0, 0, 0, 0, mp->tk, mp->send_bytes, mp->logits_bytes,
                     x->slot[20], x->slot[15], x->slot[16], x->slot[17], x->slot[18]};
    int64_t reqs[20][3] = {{104, x->stage.save_bytes, x->req.buf[0]}};
    if (first && !x->stage.save_bytes) return true;
    int64_t n = first ? 1 : w8d_ep8_plan_buf_reqs(EP8_IN(*x->pl), EP8_IN(cfg), EP8_OUT(reqs));
    if (n >= 0 && n <= 20 && rt_ep8t_apply_buf_reqs(x->st, x->pl, reqs, n, NULL, true)) return true;
    if (!x->st->poisoned) (void)rt_cuda_sync(x->st);
    rt_ep8t_do_cleanup(x->st, 0, (int)(x->pl - g_ep8t.plans), false);
    return false;
}

/* Executes an Alien-S planned sequence of EP8T driver ops (phases 0..3). */
static bool rt_ep8t_run_ops(RtEp8Exec *x, int phase, const int64_t ex[12], const RtEp8MoePlan *mp, bool *saved) {
    static const char *const ms_err[5] = {
        "EP8T_MOE_EP_FWD: memset failed", "EP8T_MOE_EP_FWD: zero aux_out failed",
        "EP8T_MOE_EP_BWD: zero LoRA grads failed", "EP8T: zero padded local_x failed",
        "EP8T_MOE_EP_BWD: zero padded local_dy failed"};
    static const char *const up_err[3] = {
        "EP8T_MOE_EP_BWD: gcnt upload failed", "EP8T_MOE_EP_FWD: src_offs upload failed",
        "EP8T_MOE_EP: span upload failed"};
    RtEp8StepOp ops[32];
    int64_t n = ep8_as_plan_ops(phase, EP8_IN(*x->pl), EP8_IN(x->stage), EP8_IN(x->req), EP8_IN(x->slot),
                                (const uint8_t *)ex, 96, EP8_OUT(ops));
    if (n < 0 || n > 32) return rt_ep8t_error(x, "ERR_INTERNAL", "EP8T step op plan failed");
    RtState *st = x->st;
    RtEp8tSched *sc = &x->pl->sched;
    for (int64_t i = 0; i < n; ++i) {
        const RtEp8StepOp *o = &ops[i];
        if (o->kind == 1) {
            if (st->cu.cuMemsetD32Async(o->p[0], 0u, (size_t)o->s[0], st->cu.stream) != CUDA_SUCCESS)
                return rt_ep8t_error(x, "ERR_CUDA", ms_err[(uint64_t)o->sub < 5u ? o->sub : 0]);
        } else if (o->kind == 2) {
            const void *src = o->s[0] == 0 ? (const void *)sc->global_counts
                                           : (o->s[0] == 1 ? (const void *)sc->src_offs : (const void *)sc->spans);
            CUresult r = o->s[2] ? rt_ep8t_h2d_async(st, o->p[0], src, (size_t)o->s[1])
                                 : st->cu.cuMemcpyHtoD_v2(o->p[0], src, (size_t)o->s[1]);
            if (r != CUDA_SUCCESS)
                return rt_ep8t_error(x, "ERR_CUDA", up_err[(uint64_t)o->s[0] < 3u ? o->s[0] : 2]);
        } else if (o->kind == 3) {
            if (!rt_ep8t_run_k(st, (int)o->sub, o->p, o->s, EP8_ERR(x))) return false;
        } else if (o->kind == 4) {
            if (!rt_ep8t_gemm_ex(st, o->p[0], CUDA_R_16BF, 0, o->p[1], CUDA_R_16BF, 0, o->p[2],
                                 (o->s[3] & 4) ? CUDA_R_32F : CUDA_R_16BF, 0, (int)o->s[0], (int)o->s[1],
                                 (int)o->s[2], 0, (o->s[3] & 1) != 0, (o->s[3] & 2) != 0, 1.0f,
                                 (o->s[3] & 8) ? 1.0f : 0.0f, EP8_ERR(x)))
                return false;
        } else if (o->kind == 5) {
            if (!rt_ep8t_exec_proj(x, (int)o->sub)) return false;
        } else if (o->kind == 6) {
            bool rev = o->sub != 0;
            if (!rt_ep8t_alltoallv(st, x->pg, o->p[0], rev ? sc->recv_cnt : sc->send_cnt,
                                   rev ? sc->recv_off : sc->send_off, o->p[1], rev ? sc->send_cnt : sc->recv_cnt,
                                   rev ? sc->send_off : sc->recv_off, x->pl->D, EP8_ERR(x)))
                return false;
        } else if (o->kind == 7) {
            if (o->sub) *saved = rt_ep8t_checkpoint(x, mp, true);
            else if (*saved) *saved = rt_ep8t_checkpoint(x, mp, false);
        } else return rt_ep8t_error(x, "ERR_INTERNAL", "EP8T unknown step op");
    }
    return true;
}

/* Forward helper: router GEMM, top-K routing, all-counts gather/plan, aux loss, and token permutation/gather. */
static bool rt_ep8t_fwd_route_and_plan(RtEp8Exec *x, const int64_t sv[11], int W, int rank, double aux_alpha_d,
                                       const RtEp8MoePlan *mp, CUdeviceptr d_logits, CUdeviceptr d_src_offs,
                                       CUdeviceptr d_send, uint64_t tmp[4]) {
    RtState *st = x->st;
    RtEp8tPlan *pl = x->pl;
    int pg_id = (int)sv[0], T = (int)sv[4], D = (int)sv[5], I = (int)sv[6], E = (int)sv[7], K = (int)sv[8];
    /* Reserve both collective sequence numbers before the first all-gather. */
    if (W > 1 && x->slot[22] && aux_alpha_d > 0 && sv[1] == INT64_MAX)
        return rt_ep8t_error(x, "ERR_INVALID_ARG", "EP8T_MOE_EP_FWD: auxiliary collective sequence overflow");
    int cslot = rt_alloc_slot(st, DT_I32, (int64_t)E, &tmp[0], x->msg, x->size);
    int pslot = rt_alloc_slot(st, DT_F32, (int64_t)E, &tmp[2], x->msg, x->size);
    if (cslot < 0 || pslot < 0) {
        strcpy(x->code, "ERR_OOM");
        return false;
    }
    CUdeviceptr d_cnt = st->slots[cslot].dev_ptr, d_psum = st->slots[pslot].dev_ptr, d_gpsum = d_psum;
    int64_t ex[12] = {T, D, I, E, K, sv[10], mp->route_gx, mp->tk,
                      (int64_t)d_logits, (int64_t)d_cnt, (int64_t)d_psum, 0};
    if (!rt_ep8t_run_ops(x, 0, ex, mp, NULL)) return false;
    int32_t all_counts[RT_EP8T_MAX_WORLD * RT_EP8T_MAX_EXPERTS] = {0};
    if (W > 1) {
        int gslot = rt_alloc_slot(st, DT_I32, (int64_t)W * (int64_t)E, &tmp[1], x->msg, x->size);
        uint64_t out_h = 0;
        if (gslot < 0) {
            strcpy(x->code, "ERR_OOM");
            return false;
        }
        if (!rt_dist_allgather_into(st, pg_id, sv[1], tmp[0], tmp[1], &out_h, EP8_ERR(x))) return false;
        if (rt_ep8t_d2h_sync(st, all_counts, st->slots[gslot].dev_ptr, (size_t)W * (size_t)E * 4u) != CUDA_SUCCESS)
            return rt_ep8t_error(x, "ERR_CUDA", "EP8T_MOE_EP_FWD: all_counts readback failed");
    } else if (rt_ep8t_d2h_sync(st, all_counts, d_cnt, (size_t)E * 4u) != CUDA_SUCCESS)
        return rt_ep8t_error(x, "ERR_CUDA", "EP8T_MOE_EP_FWD: local counts readback failed");
    int64_t kreq[8] = {W, rank, E, mp->e_local, T, D, I, K};
    RtEp8PlanCfg pcfg = {W, rank, E, mp->e_local, D, I, st->cublas.loaded && st->cublas.cublasGemmStridedBatchedEx};
    if (w8d_ep8_plan_key_init(EP8_OUT(*pl), EP8_IN(kreq), 0, NULL, 0) ||
        ep8_as_build_plan(EP8_IN(pcfg), (const uint8_t *)all_counts, W * E * 4, EP8_OUT(pl->sched)))
        return rt_ep8t_error(x, "ERR_INTERNAL", "EP8T_MOE_EP_FWD: schedule build failed");
    if (x->slot[23] && st->cu.cuMemcpyHtoD_v2(x->slot[23], pl->sched.global_counts, (size_t)E * 4u) != CUDA_SUCCESS)
        return rt_ep8t_error(x, "ERR_CUDA", "EP8T_MOE_EP_FWD: gcnt_out upload failed");
    if (x->slot[22] && aux_alpha_d > 0.0) {
        if (!x->slot[23] && st->cu.cuMemcpyHtoD_v2(d_cnt, pl->sched.global_counts, (size_t)E * 4u) != CUDA_SUCCESS)
            return rt_ep8t_error(x, "ERR_CUDA", "EP8T_MOE_EP_FWD: aux counts upload failed");
        if (W > 1) {
            int rslot = rt_alloc_slot(st, DT_F32, (int64_t)E, &tmp[3], x->msg, x->size);
            uint64_t out_h = 0;
            if (rslot < 0) {
                strcpy(x->code, "ERR_OOM");
                return false;
            }
            if (!rt_dist_allreduce_into(st, pg_id, sv[1] + 1, "sum", tmp[2], tmp[3], &out_h, EP8_ERR(x))) return false;
            d_gpsum = st->slots[rslot].dev_ptr;
        }
    }
    int64_t aux_pk = aux_alpha_d > 0.0 ? (rt_ep8t_f32_bits(aux_alpha_d) | (INT64_C(1) << 32)) : 0;
    int64_t ex1[12] = {T, D, I, E, K, sv[10], (int64_t)d_cnt, mp->tk, (int64_t)d_gpsum, (int64_t)d_src_offs,
                       (int64_t)d_send, aux_pk | ((int64_t)W << 40)};
    return rt_ep8t_run_ops(x, 1, ex1, mp, NULL);
}

/* Resolve scratch once, before dispatch. An exact count check precedes all optional buffer reads. */
static bool rt_ep8t_stage(RtEp8Exec *x, bool bwd, const int64_t *sv, double alpha, const RtEp8MoePlan *mp) {
    RtState *st = x->st;
    const char *fr = !bwd && sv[3] == 2 ? getenv("ALIEN_ML_EP8_FORCE_REMAT") : NULL;
    RtEp8StageReq *r = &x->req;
    r->op = 5;
    int64_t cfg[] = {bwd, bwd ? (int64_t)r->key[1] : sv[3], sv[9], sv[4], sv[7], mp->tk, mp->send_bytes,
                     mp->logits_bytes, rt_ep8t_f32_bits(alpha), st->cu.cuMemcpyDtoDAsync_v2 || st->cu.cuMemcpyDtoD_v2,
                     fr && !strcmp(fr, "1")};
    memcpy(r->cfg, cfg, sizeof(cfg));
    int64_t reqs[20][3];
    int64_t n = w8d_ep8_plan_buf_reqs(EP8_IN(*x->pl), EP8_IN(cfg), EP8_OUT(reqs));
    if (n < 0 || n > 20 || !rt_ep8t_apply_buf_reqs(st, x->pl, reqs, n, r->buf, false))
        return rt_ep8t_error(x, "ERR_OOM", "EP8T_MOE_EP: stage buffer allocation failed");
    if (ep8_as_plan_simple((const uint8_t *)r, offsetof(RtEp8StageReq, buf) + n * 8, EP8_IN(*x->pl), EP8_OUT(x->stage)))
        return rt_ep8t_error(x, "ERR_INTERNAL", "EP8T_MOE_EP: invalid stage plan");
    return true;
}

/* Shared FWD/BWD argument parsing, slot lookup, key check, validation, and module load. */
static bool rt_ep8t_moe_prep(RtState *st, bool is_bwd, char **a, int64_t sv[11], double *lora_alpha_d,
                             double *aux_alpha_d, RtDistGroup **pg_out, RtEp8tPlan **pl_out, RtSlot *sl[28],
                             RtEp8MoePlan *mp, uint64_t ko[11], char *errcode, char *errbuf, size_t errsz) {
    if (st->cu.is_capturing) EP8_FAIL(false, "ERR_INVALID_ARG", "EP8T_MOE_EP is not allowed during CUDA Graph capture");
    uint32_t idx[16] = {0};
    int64_t n_int = ep8_as_prep_idx(is_bwd ? 1 : 0, EP8_OUT(idx));
    uint8_t flat[384];
    RtW8dSpan spans[11];
    size_t pos = 0;
    for (int64_t i = 0; i < n_int; ++i) {
        const char *s = a[idx[5 + i]];
        size_t sln = s ? strlen(s) : 0;
        if (sln > 31 || pos + sln > sizeof(flat)) EP8_FAIL(false, "ERR_PARSE", "EP8T_MOE_EP: bad scalar arguments");
        spans[i] = (RtW8dSpan){(uint32_t)pos, (uint32_t)sln};
        if (sln > 0) memcpy(flat + pos, s, sln);
        pos += sln;
    }
    if (w8d_ep8_parse_moe_scalars(is_bwd, flat, (int64_t)pos, (const uint8_t *)spans,
                                  (int64_t)((size_t)n_int * sizeof(RtW8dSpan)), (uint8_t *)sv, 88) != 0 ||
        !rt_ep8t_parse_f64(a[idx[3]], lora_alpha_d) || !rt_ep8t_parse_f64(a[idx[4]], aux_alpha_d))
        EP8_FAIL(false, "ERR_PARSE", "EP8T_MOE_EP: bad scalar arguments");
    int pg_id = (int)sv[0];
    RtDistGroup *pg = (pg_id >= 0) ? rt_dist_get_group(pg_id, EP8_ARGS) : NULL;
    if (pg_id >= 0 && !pg) return false;
    int W = pg ? pg->world_size : 1, rank = pg ? pg->rank : 0;
    RtEp8tPlan *pl = &g_ep8t.plans[sv[2]];
    RtEp8SlotDesc sd[28];
    RtEp8SimpleReq mask = {4, {is_bwd, sv[9]}};
    RtEp8SimplePlan opt;
    if (ep8_as_plan_simple(EP8_IN(mask), NULL, 0, EP8_OUT(opt))) EP8_FAIL(false, "ERR_INTERNAL", "EP8T slot plan");
    for (uint32_t i = 0; i < idx[1]; ++i) {
        if (!rt_l3_slot(st, a[idx[2] + i], ((uint32_t)opt.v[0] >> i) & 1u, &sl[i]))
            EP8_FAIL(false, "ERR_STALE_HANDLE", "EP8T_MOE_EP: invalid handle");
        rt_ep8t_pack_slot(sl[i], &sd[i]);
    }
    int64_t key_ok = 0;
    if (is_bwd) {
        int64_t kreq[13] = {W, rank, sv[7], 0, sv[4], sv[5], sv[6], sv[8],
                            sd[15].dev_ptr, sd[16].dev_ptr, sd[17].dev_ptr, sd[18].dev_ptr, sd[19].dev_ptr};
        key_ok = w8d_ep8_plan_key_init(EP8_OUT(*pl), EP8_IN(kreq), 1, (uint8_t *)ko, 88);
    }
    int64_t pcfg[5] = {is_bwd, W, rank, *aux_alpha_d >= 0, key_ok};
    int64_t vrc = ep8_as_prep_validate(EP8_IN(pcfg), (const uint8_t *)sv, 88, EP8_IN(*pl), (const uint8_t *)sd,
                                       (int64_t)((size_t)idx[1] * sizeof(RtEp8SlotDesc)), EP8_OUT(*mp));
    static const char *const verr[4] = {
        "EP8T_MOE: invalid dims/hyperparams", "EP8T_MOE_EP_BWD: missing or mismatched cached forward plan",
        "EP8T_MOE_EP: dtype/shape/aliasing mismatch", "EP8T_MOE_EP: LoRA buffer shape mismatch"};
    if (vrc != 0) EP8_FAIL(false, "ERR_INVALID_ARG", "%s", verr[(vrc >= -4 && vrc <= -1) ? (-vrc - 1) : 2]);
    if (!rt_ep8t_ensure_module(st, EP8_ARGS)) return false;
    *pg_out = pg;
    *pl_out = pl;
    return true;
}

static int rt_ep8t_moe(RtState *st, char **a, bool bwd, char *payload, size_t psz,
                       char *errcode, char *errbuf, size_t errsz) {
    RtEp8Exec x = {.st = st, .code = errcode, .msg = errbuf, .size = errsz};
    int64_t sv[11];
    double alpha, aux;
    RtSlot *sl[28] = {0};
    RtEp8MoePlan mp;
    if (!rt_ep8t_moe_prep(st, bwd, a, sv, &alpha, &aux, &x.pg, &x.pl, sl, &mp, x.req.key, EP8_ERR(&x))) return -1;
    for (int i = 0; i < 28; ++i) if (sl[i]) x.slot[i] = sl[i]->dev_ptr;
    RtEp8tPlan *pl = x.pl;
    if (bwd) {
        double tg = (double)pl->T * pl->W;
        int64_t ex[12] = {0, 0, 0, 0, 0, sv[10], mp.route_gx, 0, 0, 0, 0,
                          aux > 0.0 ? (rt_ep8t_f32_bits(aux * pl->E / (tg * tg * pl->K)) | (INT64_C(1) << 32)) : 0};
        bool ok = rt_ep8t_stage(&x, true, sv, alpha, &mp) && rt_ep8t_run_ops(&x, 3, ex, &mp, NULL);
        if (!ok && !st->poisoned) (void)rt_cuda_sync(st);
        pl->valid = pl->has_cache = pl->has_comm_cache = false;
        return ok ? 1 : -1;
    }
    pl->valid = pl->has_cache = pl->has_comm_cache = false;
    uint64_t tmp[4] = {0};
    CUdeviceptr logits, offsets, send;
    bool ok = false, saved = false;
    if (!rt_ep8t_buf_ensure(st, &g_ep8t.scr[RT_EP8T_SCR_LOGITS], mp.logits_bytes, &logits) ||
        !rt_ep8t_buf_ensure(st, &g_ep8t.scr[RT_EP8T_SCR_SRC_OFFS], (sv[7] + 1) * 4, &offsets) ||
        !rt_ep8t_buf_ensure(st, &g_ep8t.scr[RT_EP8T_SCR_SEND], mp.send_bytes, &send)) {
        RT_EP8T_ERR("ERR_OOM", "EP8T_MOE_EP_FWD: temporary allocation failed");
        goto cleanup;
    }
    int64_t ex2[12] = {0, 0, 0, 0, 0, 0, 0, 0, 0, 0, (int64_t)send, 0};
    if (!rt_ep8t_fwd_route_and_plan(&x, sv, x.pg ? x.pg->world_size : 1, x.pg ? x.pg->rank : 0, aux, &mp,
                                    logits, offsets, send, tmp) ||
        !rt_ep8t_stage(&x, false, sv, alpha, &mp) || !rt_ep8t_run_ops(&x, 2, ex2, &mp, &saved))
        goto cleanup;
    pl->valid = ok = true;
    pl->has_cache = sv[3] == 1;
    pl->has_comm_cache = saved;
    if (sv[3] == 2 && payload && psz) snprintf(payload, psz, "%d", saved);
cleanup:
    if (!ok) {
        if (!st->poisoned) (void)rt_cuda_sync(st);
        rt_ep8t_do_cleanup(st, 0, (int)(pl - g_ep8t.plans), false);
    }
    for (int i = 0; i < 4; ++i) if (tmp[i]) rt_free_slot_idx(st, rt_handle_slot(tmp[i]));
    return ok ? 1 : -1;
}

static int rt_ep8t_moe_ep_fwd(RtState *st, char **a, char *payload, size_t psz, char *ec, char *eb, size_t sz) {
    return rt_ep8t_moe(st, a, false, payload, psz, ec, eb, sz);
}
static int rt_ep8t_moe_ep_bwd(RtState *st, char **a, char *ec, char *eb, size_t sz) {
    return rt_ep8t_moe(st, a, true, NULL, 0, ec, eb, sz);
}
#undef EP8_ERR

/* Returns 1 handled OK, -1 handled error, 0 not an EP8T_ verb. */
static int rt_cuda_ep8t_try_dispatch(RtState *st, const char *verb, char **toks, int ntoks,
                                     char *payload, size_t psz, char *errcode, char *errbuf, size_t errsz) {
    int64_t vid = ep8_as_classify_verb((const uint8_t *)verb, (int64_t)strlen(verb), ntoks);
    if (vid == 0) return 0;
    payload[0] = '\0';
    if (vid == -1) EP8_FAIL(-1, "ERR_PARSE", "unknown EP8T verb");
    if (vid <= -100) EP8_FAIL(-1, "ERR_PARSE", "%s expects %d arguments", verb, (int)(-vid - 100));
    if (g_ep8t.owner && g_ep8t.owner != st)
        EP8_FAIL(-1, "ERR_BUSY", "EP8T module is currently owned by another live session");
    if (vid == 2) {
        int reset = 0;
        if (!rt_parse_int(toks[3], &reset) || (reset != 0 && reset != 1))
            EP8_FAIL(-1, "ERR_PARSE", "EP8T_COMM_STATS expects 0 or 1");
        rt_ep8t_drain_a2a_events(st);
        snprintf(payload, psz, "%.6f %" PRIu64 " %" PRIu64, g_ep8t.a2a_ms, g_ep8t.a2a_bytes, g_ep8t.a2a_calls);
        if (reset) {
            g_ep8t.a2a_ms = 0.0;
            g_ep8t.a2a_bytes = 0u;
            g_ep8t.a2a_calls = 0u;
        }
        return 1;
    }
    if (!rt_l3_supported(st)) EP8_FAIL(-1, "ERR_UNSUPPORTED", "EP8T kernels require an sm_80+ NVIDIA CUDA device");
    char **a = toks + 3;
    if (vid == 1) {
        rt_ep8t_do_cleanup(st, 3, 0, true);
        return rt_ep8t_ensure_module(st, EP8_ARGS) ? 1 : -1;
    }
    if (vid == 3) return rt_ep8t_load_moe_shard_w4(st, a, EP8_ARGS);
    if (vid == 4 || vid == 5) return rt_ep8t_simple_k(st, (int)vid - 2, a, EP8_ARGS);
    if (vid == 6) return rt_ep8t_moe_ep_fwd(st, a, payload, psz, EP8_ARGS);
    if (vid == 7) return rt_ep8t_moe_ep_bwd(st, a, EP8_ARGS);
    if (vid == 8) {
        rt_ep8t_release_all_caches(st);
        return 1;
    }
    return -1;
}

#undef EP8_AT
#undef EP8_ARGS
#undef EP8_FAIL
#undef EP8_IN
#undef EP8_OUT
#endif /* ALIEN_ML_RT_CUDA_EP8_TRAIN_H */
