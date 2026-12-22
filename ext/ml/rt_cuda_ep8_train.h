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

_Static_assert(sizeof(RtEp8SlotDesc) == 40 && offsetof(RtEp8SlotDesc, present) == 32, "RtEp8SlotDesc mismatch");
_Static_assert(sizeof(RtEp8DimsDesc) == 72 && offsetof(RtEp8DimsDesc, flags) == 64, "RtEp8DimsDesc mismatch");
_Static_assert(sizeof(RtEp8SimpleReq) == 64 && offsetof(RtEp8SimpleReq, d) == 8, "RtEp8SimpleReq mismatch");
_Static_assert(sizeof(RtEp8SimplePlan) == 64 && offsetof(RtEp8SimplePlan, err) == 56, "RtEp8SimplePlan mismatch");
_Static_assert(sizeof(RtEp8MoeReq) == 112 && offsetof(RtEp8MoeReq, pl_key_ok) == 104, "RtEp8MoeReq mismatch");
_Static_assert(sizeof(RtEp8MoePlan) == 96 && offsetof(RtEp8MoePlan, err) == 88, "RtEp8MoePlan mismatch");
_Static_assert(sizeof(RtEp8PlanCfg) == 56 && offsetof(RtEp8PlanCfg, has_batched_gemm) == 48, "RtEp8PlanCfg mismatch");
_Static_assert(sizeof(RtEp8tSched) == 53600 && offsetof(RtEp8tSched, send_cnt) == 88 &&
                   offsetof(RtEp8tSched, send_off) == 152 && offsetof(RtEp8tSched, recv_cnt) == 216 &&
                   offsetof(RtEp8tSched, recv_off) == 280 && offsetof(RtEp8tSched, exp_offs) == 344 &&
                   offsetof(RtEp8tSched, src_offs) == 1372 && offsetof(RtEp8tSched, global_counts) == 2400 &&
                   offsetof(RtEp8tSched, exp_cur) == 3424 && offsetof(RtEp8tSched, spans) == 4448,
               "RtEp8tSched layout mismatch");
_Static_assert(DT_F32 == 0 && DT_I32 == 2 && DT_U32 == 3 && DT_BF16 == 8 && RT_EP8T_MAX_WORLD == 16 &&
                   RT_EP8T_MAX_EXPERTS == 256 && RT_MAX_SLOT_BYTES == UINT64_C(68719476736),
               "EP8T leaf constants mismatch");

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
    CUfunction fn_route_fwd, fn_route_bwd, fn_aux_loss, fn_bias_upd;
    CUfunction fn_build_perm, fn_gather_rows, fn_copy_spans, fn_combine_fwd;
    CUfunction fn_combine_bwd, fn_scatter_dx, fn_w4_dequant, fn_w4_quant;
    CUfunction fn_swiglu_fwd, fn_swiglu_bwd;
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

static void rt_ep8t_free_plan_comm_cache(RtState *st, RtEp8tPlan *pl) {
    if (!pl) return;
    rt_ep8t_buf_free(st, &pl->c_recv);
    rt_ep8t_buf_free(st, &pl->c_ret);
    rt_ep8t_buf_free(st, &pl->c_probs);
    rt_ep8t_buf_free(st, &pl->c_ids);
    rt_ep8t_buf_free(st, &pl->c_wts);
    rt_ep8t_buf_free(st, &pl->c_perm);
    pl->has_comm_cache = false;
}

static void rt_ep8t_free_plan_cache(RtState *st, RtEp8tPlan *pl) {
    if (!pl) return;
    rt_ep8t_buf_free(st, &pl->c_local_x);
    rt_ep8t_buf_free(st, &pl->c_gate);
    rt_ep8t_buf_free(st, &pl->c_up);
    rt_ep8t_buf_free(st, &pl->c_act);
    rt_ep8t_free_plan_comm_cache(st, pl);
    pl->has_cache = false;
    pl->valid = false;
}

static void rt_ep8t_release_all_caches(RtState *st) {
    bool any = false;
    for (int i = 0; i < RT_EP8T_MAX_PLANS && !any; ++i) {
        RtEp8tPlan *pl = &g_ep8t.plans[i];
        any = pl->valid || pl->has_cache || pl->has_comm_cache || pl->c_local_x.ptr || pl->c_gate.ptr || pl->c_up.ptr ||
              pl->c_act.ptr || pl->c_recv.ptr || pl->c_ret.ptr || pl->c_probs.ptr || pl->c_ids.ptr || pl->c_wts.ptr ||
              pl->c_perm.ptr;
    }
    if (!any) return;
    if (st && st->is_cuda && st->cu.loaded && !st->poisoned) (void)rt_cuda_sync(st);
    for (int i = 0; i < RT_EP8T_MAX_PLANS; ++i)
        rt_ep8t_free_plan_cache(st, &g_ep8t.plans[i]);
}

static void rt_ep8t_release_idle_comm_caches(RtState *st) {
    bool any = false;
    for (int i = 0; i < RT_EP8T_MAX_PLANS && !any; ++i) {
        RtEp8tPlan *pl = &g_ep8t.plans[i];
        any = !pl->has_comm_cache &&
              (pl->c_recv.ptr || pl->c_ret.ptr || pl->c_probs.ptr || pl->c_ids.ptr || pl->c_wts.ptr || pl->c_perm.ptr);
    }
    if (!any) return;
    if (st && st->is_cuda && st->cu.loaded && !st->poisoned) (void)rt_cuda_sync(st);
    for (int i = 0; i < RT_EP8T_MAX_PLANS; ++i)
        if (!g_ep8t.plans[i].has_comm_cache) rt_ep8t_free_plan_comm_cache(st, &g_ep8t.plans[i]);
}

static void rt_ep8t_shutdown(RtState *st) {
    if (g_ep8t.owner && g_ep8t.owner != st) return;
    bool cap_blocked = st && (st->cu.is_capturing || st->cu.capture_stuck);
    if (st && st->is_cuda && st->cu.loaded && !st->poisoned && !cap_blocked) {
        rt_ep8t_drain_a2a_events(st);
        if (st->cu.cuEventDestroy_v2) {
            for (int i = 0; i < RT_EP8T_MAX_EV; ++i) {
                if (g_ep8t.ev_start[i]) (void)st->cu.cuEventDestroy_v2(g_ep8t.ev_start[i]);
                if (g_ep8t.ev_end[i]) (void)st->cu.cuEventDestroy_v2(g_ep8t.ev_end[i]);
            }
        }
        for (int i = 0; i < RT_EP8T_SCR_COUNT; ++i) rt_ep8t_buf_free(st, &g_ep8t.scr[i]);
        for (int i = 0; i < RT_EP8T_MAX_PLANS; ++i)
            rt_ep8t_free_plan_cache(st, &g_ep8t.plans[i]);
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
    CUfunction *fns[14] = {&g_ep8t.fn_route_fwd,  &g_ep8t.fn_route_bwd,   &g_ep8t.fn_aux_loss,
                           &g_ep8t.fn_bias_upd,   &g_ep8t.fn_build_perm,  &g_ep8t.fn_gather_rows,
                           &g_ep8t.fn_copy_spans, &g_ep8t.fn_combine_fwd, &g_ep8t.fn_combine_bwd,
                           &g_ep8t.fn_scatter_dx, &g_ep8t.fn_w4_dequant,  &g_ep8t.fn_w4_quant,
                           &g_ep8t.fn_swiglu_fwd, &g_ep8t.fn_swiglu_bwd};
    for (int i = 0; i < 14; ++i) {
        if (st->cu.cuModuleGetFunction(fns[i], mod, names[i]) != CUDA_SUCCESS) {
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

static bool rt_ep8t_parse_f64(const char *s, double *out) {
    if (!s || !*s) return false;
    char *end = NULL;
    errno = 0;
    double v = strtod(s, &end);
    if (!end || *end != '\0' || errno == ERANGE || !isfinite(v)) return false;
    *out = v;
    return true;
}

/* Row-major C[M, N] = alpha * opA(A)[M, K] @ opB(B)[K, N] + beta * C[M, N] via cublasGemmEx (FP32 compute). */
static bool rt_ep8t_gemm(RtState *st, CUdeviceptr A, cudaDataType_t adt, CUdeviceptr B, cudaDataType_t bdt,
                         CUdeviceptr C, cudaDataType_t cdt, int M, int N, int K, bool ta, bool tb, float alpha,
                         float beta, char *errcode, char *errbuf, size_t errsz) {
    if (M <= 0 || N <= 0 || K <= 0) return true;
    if (!st->cublas.loaded || !st->cublas.cublasGemmEx) {
        RT_EP8T_ERR("ERR_UNSUPPORTED", "EP8T requires cuBLAS cublasGemmEx");
        return false;
    }
    bool entered = rt_cublas_math16_enter(st);
    cublasStatus_t cs = rt_cublas_math16_leave(
        st, entered,
        st->cublas.cublasGemmEx(st->cublas.handle, tb ? CUBLAS_OP_T : CUBLAS_OP_N, ta ? CUBLAS_OP_T : CUBLAS_OP_N, N, M,
                                K, &alpha, (const void *)(uintptr_t)B, bdt, tb ? K : N, (const void *)(uintptr_t)A, adt,
                                ta ? M : K, &beta, (void *)(uintptr_t)C, cdt, N, CUBLAS_COMPUTE_32F,
                                CUBLAS_GEMM_DEFAULT_TENSOR_OP));
    if (cs != CUBLAS_STATUS_SUCCESS) {
        RT_EP8T_ERR("ERR_CUDA", "EP8T cublasGemmEx failed: %d (M=%d N=%d K=%d)", (int)cs, M, N, K);
        return false;
    }
    return true;
}

/* Row-major batched C_b[M, N] = alpha * opA(A_b)[M, K] @ opB(B_b)[K, N] + beta * C_b[M, N]. */
static bool rt_ep8t_gemm_batched(RtState *st, CUdeviceptr A, cudaDataType_t adt, long long sA, CUdeviceptr B,
                                 cudaDataType_t bdt, long long sB, CUdeviceptr C, cudaDataType_t cdt, long long sC,
                                 int M, int N, int K, int B_cnt, bool ta, bool tb, float alpha, float beta,
                                 char *errcode, char *errbuf, size_t errsz) {
    if (M <= 0 || N <= 0 || K <= 0 || B_cnt <= 0) return true;
    if (!st->cublas.loaded || !st->cublas.cublasGemmStridedBatchedEx) {
        RT_EP8T_ERR("ERR_UNSUPPORTED", "EP8T requires cuBLAS cublasGemmStridedBatchedEx");
        return false;
    }
    bool entered = rt_cublas_math16_enter(st);
    cublasStatus_t cs = rt_cublas_math16_leave(
        st, entered,
        st->cublas.cublasGemmStridedBatchedEx(
            st->cublas.handle, tb ? CUBLAS_OP_T : CUBLAS_OP_N, ta ? CUBLAS_OP_T : CUBLAS_OP_N, N, M, K, &alpha,
            (const void *)(uintptr_t)B, bdt, tb ? K : N, sB, (const void *)(uintptr_t)A, adt, ta ? M : K, sA, &beta,
            (void *)(uintptr_t)C, cdt, N, sC, B_cnt, CUBLAS_COMPUTE_32F, CUBLAS_GEMM_DEFAULT_TENSOR_OP));
    if (cs != CUBLAS_STATUS_SUCCESS) {
        RT_EP8T_ERR("ERR_CUDA", "EP8T cublasGemmStridedBatchedEx failed: %d (B=%d M=%d N=%d K=%d)", (int)cs, B_cnt, M,
                    N, K);
        return false;
    }
    return true;
}

/* Variable-length NCCL All-to-All (zero padding): sends send_cnt[p] BF16 rows of width D to peer p
 * and receives recv_cnt[p] BF16 rows of width D from peer p. Tracks async CUDA-event comm stats. */
static bool rt_ep8t_alltoallv(RtState *st, RtDistGroup *pg,
                              CUdeviceptr send_ptr, const int32_t *send_cnt, const int32_t *send_off,
                              CUdeviceptr recv_ptr, const int32_t *recv_cnt, const int32_t *recv_off,
                              int D, char *errcode, char *errbuf, size_t errsz) {
    int W = pg ? pg->world_size : 1, r = pg ? pg->rank : 0;
    size_t row_bytes = (size_t)D * sizeof(uint16_t);
    CUstream stream = st->cu.stream;
    uint64_t xfer_bytes = (uint64_t)ep8_as_a2a_xfer_bytes((const uint8_t *)send_cnt, (int64_t)(W * 4), W, r, D);
    int ev_idx = -1;
    if (W > 1 && st->cu.cuEventCreate && st->cu.cuEventRecord && st->cu.cuEventElapsedTime) {
        if (g_ep8t.ev_count >= RT_EP8T_MAX_EV) rt_ep8t_drain_a2a_events(st);
        ev_idx = g_ep8t.ev_count;
        if (!g_ep8t.ev_start[ev_idx] && st->cu.cuEventCreate(&g_ep8t.ev_start[ev_idx], 0u) != CUDA_SUCCESS) ev_idx = -1;
        if (ev_idx >= 0 && !g_ep8t.ev_end[ev_idx] && st->cu.cuEventCreate(&g_ep8t.ev_end[ev_idx], 0u) != CUDA_SUCCESS) ev_idx = -1;
        if (ev_idx >= 0) (void)st->cu.cuEventRecord(g_ep8t.ev_start[ev_idx], stream);
    }
    if (send_cnt[r] > 0 &&
        rt_ep8t_d2d_async(st, recv_ptr + (size_t)recv_off[r] * row_bytes, send_ptr + (size_t)send_off[r] * row_bytes,
                          (size_t)send_cnt[r] * row_bytes) != CUDA_SUCCESS) {
        RT_EP8T_ERR("ERR_CUDA", "EP8T alltoallv self copy failed");
        return false;
    }
    if (W > 1) {
        rt_nccl_p2p_resolve(st);
        if (!pg->is_nccl || !pg->nccl_comm || !g_nccl_p2p.p2p_ok) {
            RT_EP8T_ERR("ERR_UNSUPPORTED", "EP8T alltoallv requires live NCCL P2P communicator");
            return false;
        }
        rt_nccl_mark_launch(st);
        bool ok = (g_nccl_p2p.ncclGroupStart() == ncclSuccess);
        for (int k = 1; ok && k < W; ++k) {
            int to = (r + k) % W, from = (r - k + W) % W;
            if (send_cnt[to] > 0 &&
                g_nccl_p2p.ncclSend((const void *)(uintptr_t)(send_ptr + (size_t)send_off[to] * row_bytes),
                                    (size_t)send_cnt[to] * (size_t)D, ncclBfloat16, to, pg->nccl_comm,
                                    stream) != ncclSuccess)
                ok = false;
            if (recv_cnt[from] > 0 &&
                g_nccl_p2p.ncclRecv((void *)(uintptr_t)(recv_ptr + (size_t)recv_off[from] * row_bytes),
                                    (size_t)recv_cnt[from] * (size_t)D, ncclBfloat16, from, pg->nccl_comm,
                                    stream) != ncclSuccess)
                ok = false;
        }
        if (ok && g_nccl_p2p.ncclGroupEnd() != ncclSuccess) ok = false;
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
    return rt_ep8t_launch(st, g_ep8t.fn_w4_dequant, (unsigned)ep8_as_dequant_gx(N, K), 1u, 256u, params, errcode,
                          errbuf, errsz);
}

/* Shared W4-base + optional LoRA linear projection forward (batched across E_local or single expert). */
static bool rt_ep8t_proj_fwd(RtState *st, bool batched, int el, int M, int N, int K, int R, float lalpha, CUdeviceptr x,
                             CUdeviceptr codes, CUdeviceptr scales, CUdeviceptr a16, CUdeviceptr b16, CUdeviceptr out,
                             CUdeviceptr wtmp, CUdeviceptr htmp, char *errcode, char *errbuf, size_t errsz) {
    bool use_lora = (R > 0 && lalpha != 0.0f);
    if (batched) {
        long long sx = (long long)M * K, sy = (long long)M * N, sh = (long long)M * R;
        long long sw = (long long)N * K, sa = (long long)R * K, sb = (long long)N * R;
        if (!rt_ep8t_dequant_expert(st, codes, scales, wtmp, el * N, K, errcode, errbuf, errsz) ||
            !rt_ep8t_gemm_batched(st, x, CUDA_R_16BF, sx, wtmp, CUDA_R_16BF, sw, out, CUDA_R_16BF, sy, M, N, K, el,
                                  false, true, 1.0f, 0.0f, errcode, errbuf, errsz))
            return false;
        if (use_lora && (!rt_ep8t_gemm_batched(st, x, CUDA_R_16BF, sx, a16, CUDA_R_16BF, sa, htmp, CUDA_R_16BF, sh, M,
                                               R, K, el, false, true, 1.0f, 0.0f, errcode, errbuf, errsz) ||
                         !rt_ep8t_gemm_batched(st, htmp, CUDA_R_16BF, sh, b16, CUDA_R_16BF, sb, out, CUDA_R_16BF, sy, M,
                                               N, R, el, false, true, lalpha, 1.0f, errcode, errbuf, errsz)))
            return false;
        return true;
    }
    if (!rt_ep8t_dequant_expert(st, codes, scales, wtmp, N, K, errcode, errbuf, errsz) ||
        !rt_ep8t_gemm(st, x, CUDA_R_16BF, wtmp, CUDA_R_16BF, out, CUDA_R_16BF, M, N, K, false, true, 1.0f, 0.0f,
                      errcode, errbuf, errsz))
        return false;
    if (use_lora && (!rt_ep8t_gemm(st, x, CUDA_R_16BF, a16, CUDA_R_16BF, htmp, CUDA_R_16BF, M, R, K, false, true, 1.0f,
                                   0.0f, errcode, errbuf, errsz) ||
                     !rt_ep8t_gemm(st, htmp, CUDA_R_16BF, b16, CUDA_R_16BF, out, CUDA_R_16BF, M, N, R, false, true,
                                   lalpha, 1.0f, errcode, errbuf, errsz)))
        return false;
    return true;
}

/* Shared W4-base + optional LoRA linear projection backward (batched across E_local or single expert). */
static bool rt_ep8t_proj_bwd(RtState *st, bool batched, int el, int M, int N_out, int K_in, int R, float lalpha,
                             float dx_beta, CUdeviceptr dy, CUdeviceptr x, CUdeviceptr codes, CUdeviceptr scales,
                             CUdeviceptr a16, CUdeviceptr b16, CUdeviceptr dx, CUdeviceptr da, CUdeviceptr db,
                             CUdeviceptr wtmp, CUdeviceptr gtmp, CUdeviceptr htmp, char *errcode, char *errbuf,
                             size_t errsz) {
    bool use_lora = (R > 0 && lalpha != 0.0f);
    if (batched) {
        long long sdy = (long long)M * N_out, sx = (long long)M * K_in, sh = (long long)M * R;
        long long sw = (long long)N_out * K_in, sa = (long long)R * K_in, sb = (long long)N_out * R;
        if (!rt_ep8t_dequant_expert(st, codes, scales, wtmp, el * N_out, K_in, errcode, errbuf, errsz) ||
            !rt_ep8t_gemm_batched(st, dy, CUDA_R_16BF, sdy, wtmp, CUDA_R_16BF, sw, dx, CUDA_R_16BF, sx, M, K_in, N_out,
                                  el, false, false, 1.0f, dx_beta, errcode, errbuf, errsz))
            return false;
        if (use_lora && (!rt_ep8t_gemm_batched(st, dy, CUDA_R_16BF, sdy, b16, CUDA_R_16BF, sb, gtmp, CUDA_R_16BF, sh, M,
                                               R, N_out, el, false, false, 1.0f, 0.0f, errcode, errbuf, errsz) ||
                         !rt_ep8t_gemm_batched(st, gtmp, CUDA_R_16BF, sh, a16, CUDA_R_16BF, sa, dx, CUDA_R_16BF, sx, M,
                                               K_in, R, el, false, false, lalpha, 1.0f, errcode, errbuf, errsz) ||
                         !rt_ep8t_gemm_batched(st, x, CUDA_R_16BF, sx, a16, CUDA_R_16BF, sa, htmp, CUDA_R_16BF, sh, M,
                                               R, K_in, el, false, true, 1.0f, 0.0f, errcode, errbuf, errsz) ||
                         !rt_ep8t_gemm_batched(st, dy, CUDA_R_16BF, sdy, htmp, CUDA_R_16BF, sh, db, CUDA_R_32F, sb,
                                               N_out, R, M, el, true, false, lalpha, 0.0f, errcode, errbuf, errsz) ||
                         !rt_ep8t_gemm_batched(st, gtmp, CUDA_R_16BF, sh, x, CUDA_R_16BF, sx, da, CUDA_R_32F, sa, R,
                                               K_in, M, el, true, false, lalpha, 0.0f, errcode, errbuf, errsz)))
            return false;
        return true;
    }
    if (!rt_ep8t_dequant_expert(st, codes, scales, wtmp, N_out, K_in, errcode, errbuf, errsz) ||
        !rt_ep8t_gemm(st, dy, CUDA_R_16BF, wtmp, CUDA_R_16BF, dx, CUDA_R_16BF, M, K_in, N_out, false, false, 1.0f,
                      dx_beta, errcode, errbuf, errsz))
        return false;
    if (use_lora && (!rt_ep8t_gemm(st, dy, CUDA_R_16BF, b16, CUDA_R_16BF, gtmp, CUDA_R_16BF, M, R, N_out, false, false,
                                   1.0f, 0.0f, errcode, errbuf, errsz) ||
                     !rt_ep8t_gemm(st, gtmp, CUDA_R_16BF, a16, CUDA_R_16BF, dx, CUDA_R_16BF, M, K_in, R, false, false,
                                   lalpha, 1.0f, errcode, errbuf, errsz) ||
                     !rt_ep8t_gemm(st, x, CUDA_R_16BF, a16, CUDA_R_16BF, htmp, CUDA_R_16BF, M, R, K_in, false, true,
                                   1.0f, 0.0f, errcode, errbuf, errsz) ||
                     !rt_ep8t_gemm(st, dy, CUDA_R_16BF, htmp, CUDA_R_16BF, db, CUDA_R_32F, N_out, R, M, true, false,
                                   lalpha, 0.0f, errcode, errbuf, errsz) ||
                     !rt_ep8t_gemm(st, gtmp, CUDA_R_16BF, x, CUDA_R_16BF, da, CUDA_R_32F, R, K_in, M, true, false,
                                   lalpha, 0.0f, errcode, errbuf, errsz)))
        return false;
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
    if (!f || !rt_parse_int(a[1], &layer_idx) || !rt_parse_int(a[2], &e_start) || !rt_parse_int(a[3], &E_local) ||
        !rt_parse_int(a[4], &I) || !rt_parse_int(a[5], &D)) {
        RT_EP8T_ERR("ERR_INVALID_ARG",
                    "EP8T_LOAD_MOE_SHARD_W4 expects fid layer e_start E_local I(%%128) D(%%128) gc gs uc us dc ds");
        return -1;
    }
    RtEp8SlotDesc sd[6];
    for (int i = 0; i < 6; ++i) {
        if (!rt_l3_slot(st, a[6 + i], false, &sl[i])) {
            RT_EP8T_ERR("ERR_INVALID_ARG",
                        "EP8T_LOAD_MOE_SHARD_W4 expects fid layer e_start E_local I(%%128) D(%%128) gc gs uc us dc ds");
            return -1;
        }
        rt_ep8t_pack_slot(sl[i], &sd[i]);
    }
    RtEp8SimpleReq rq = {1, {layer_idx, e_start, E_local, I, D, 0, 0}};
    RtEp8SimplePlan pl = {0};
    int64_t prc = ep8_as_plan_simple((const uint8_t *)&rq, (int64_t)sizeof(rq), (const uint8_t *)sd,
                                     (int64_t)sizeof(sd), (uint8_t *)&pl, (int64_t)sizeof(pl));
    if (prc != 0) {
        RT_EP8T_ERR("ERR_INVALID_ARG",
                    prc == -3 ? "EP8T_LOAD_MOE_SHARD_W4: dtype/shape/aliasing mismatch"
                              : (prc == -2 || prc == -4 ? "EP8T_LOAD_MOE_SHARD_W4: size overflow"
                                                        : "EP8T_LOAD_MOE_SHARD_W4 expects fid layer e_start E_local "
                                                          "I(%%128) D(%%128) gc gs uc us dc ds"));
        return -1;
    }
    if (!rt_st_ensure_module(st, s, errcode, errbuf, errsz)) return -1;
    uint64_t g_cw = (uint64_t)pl.v[0], g_sc = (uint64_t)pl.v[1], d_cw = (uint64_t)pl.v[2], d_sc = (uint64_t)pl.v[3];
    CUdeviceptr raw = 0, err = 0;
    size_t raw_alloc = 0, err_alloc = 0;
    bool ok = rt_cuda_alloc_dev(st, (size_t)pl.v[4], &raw, &raw_alloc) && rt_cuda_alloc_dev(st, 4, &err, &err_alloc);
    if (!ok) RT_EP8T_ERR("ERR_OOM", "EP8T_LOAD_MOE_SHARD_W4: temp allocation failed");
    if (ok && st->cu.cuMemsetD32Async(err, 0u, 1, st->cu.stream) != CUDA_SUCCESS) {
        RT_EP8T_ERR("ERR_CUDA", "EP8T_LOAD_MOE_SHARD_W4: cuMemsetD32Async failed");
        ok = false;
    }
    uint32_t uI = (uint32_t)I, uD = (uint32_t)D, g32 = 128u, roff0 = 0u;
    static const char *const projs[3] = {"gate_proj.weight", "up_proj.weight", "down_proj.weight"};
    char tname[160];
    for (int le = 0; ok && le < E_local; ++le) {
        int e = e_start + le;
        for (int p = 0; ok && p < 3; ++p) {
            snprintf(tname, sizeof(tname), "model.layers.%d.mlp.experts.%d.%s", layer_idx, e, projs[p]);
            int idx = rt_st_lookup(f, tname);
            if (idx < 0) {
                RT_EP8T_ERR("ERR_NOT_FOUND", "EP8T_LOAD_MOE_SHARD_W4: missing expert %d in layer %d", e, layer_idx);
                ok = false;
                break;
            }
            const RtStTensor *t = &f->tensors[idx];
            int sdt = rt_st_dtypes[t->dtype].rt >= 0 ? rt_st_float_code((RtDtype)rt_st_dtypes[t->dtype].rt) : -1;
            uint32_t rows = (p < 2) ? uI : uD, cols = (p < 2) ? uD : uI;
            if (t->rank != 2 || sdt < 0 || t->shape[0] != rows || t->shape[1] != cols) {
                RT_EP8T_ERR("ERR_INVALID_ARG", "EP8T_LOAD_MOE_SHARD_W4: bad shape/dtype for expert %d", e);
                ok = false;
                break;
            }
            uint64_t cw = (p < 2) ? g_cw : d_cw, sc = (p < 2) ? g_sc : d_sc;
            CUdeviceptr dc = sl[p * 2]->dev_ptr + (uint64_t)(uint32_t)le * cw * 4u;
            CUdeviceptr ds = sl[p * 2 + 1]->dev_ptr + (uint64_t)(uint32_t)le * sc * 4u;
            const RtStShard *sh = &f->shards[t->shard];
            ok = rt_st_upload(st, s, sh, sh->data_off + t->begin, t->end - t->begin, raw, NULL, errcode, errbuf, errsz);
            if (ok) {
                void *qp[] = {&raw, &sdt, &dc, &ds, &rows, &cols, &g32, &roff0, &err};
                ok = rt_st_launch(st, s->fn_quant, (uint64_t)rows * (cols / g32) * 32u, qp, errcode, errbuf, errsz) > 0;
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

/* -------------------------------------------------------------------------
 * RPC 2: EP8T_W4_QUANT_SYNTH w_src codes_u32 scales_f32 N K
 * ------------------------------------------------------------------------- */
static int rt_ep8t_w4_quant_synth(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *sl[3];
    int N = 0, K = 0;
    if (!rt_parse_int(a[3], &N) || !rt_parse_int(a[4], &K) || !rt_l3_slot(st, a[0], false, &sl[0]) ||
        !rt_l3_slot(st, a[1], false, &sl[1]) || !rt_l3_slot(st, a[2], false, &sl[2])) {
        RT_EP8T_ERR("ERR_INVALID_ARG", "EP8T_W4_QUANT_SYNTH expects w_src codes_u32 scales_f32 N K(%%128)");
        return -1;
    }
    RtEp8SlotDesc sd[3];
    for (int i = 0; i < 3; ++i)
        rt_ep8t_pack_slot(sl[i], &sd[i]);
    RtEp8SimpleReq rq = {2, {N, K, 0, 0, 0, 0, 0}};
    RtEp8SimplePlan pl = {0};
    if (ep8_as_plan_simple((const uint8_t *)&rq, (int64_t)sizeof(rq), (const uint8_t *)sd, (int64_t)sizeof(sd),
                           (uint8_t *)&pl, (int64_t)sizeof(pl)) != 0) {
        RT_EP8T_ERR("ERR_INVALID_ARG", "EP8T_W4_QUANT_SYNTH: invalid args, dtype, shape, or aliasing");
        return -1;
    }
    if (!rt_ep8t_ensure_module(st, errcode, errbuf, errsz)) return -1;
    CUdeviceptr ps = sl[0]->dev_ptr, pc = sl[1]->dev_ptr, psc = sl[2]->dev_ptr;
    uint32_t is_bf16 = (uint32_t)pl.v[0], uN = (uint32_t)N, uK = (uint32_t)K;
    void *params[] = {&ps, &is_bf16, &pc, &psc, &uN, &uK};
    return rt_ep8t_launch(st, g_ep8t.fn_w4_quant, (unsigned)pl.v[1], 1u, 256u, params, errcode, errbuf, errsz) ? 1 : -1;
}

/* -------------------------------------------------------------------------
 * RPC 3: EP8T_AUXFREE_BIAS_UPD counts_i32 bias_f32 E gamma max_abs
 * ------------------------------------------------------------------------- */
static int rt_ep8t_auxfree_bias_upd(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *sl[2];
    int E = 0;
    double gamma_d = 0.0, max_abs_d = 0.0;
    if (!rt_parse_int(a[2], &E) || !rt_ep8t_parse_f64(a[3], &gamma_d) || !rt_ep8t_parse_f64(a[4], &max_abs_d) ||
        !rt_l3_slot(st, a[0], false, &sl[0]) || !rt_l3_slot(st, a[1], false, &sl[1])) {
        RT_EP8T_ERR("ERR_INVALID_ARG", "EP8T_AUXFREE_BIAS_UPD expects counts_i32 bias_f32 E(1..256) gamma(>=0) max_abs(>0)");
        return -1;
    }
    RtEp8SlotDesc sd[2];
    rt_ep8t_pack_slot(sl[0], &sd[0]);
    rt_ep8t_pack_slot(sl[1], &sd[1]);
    RtEp8SimpleReq rq = {3, {E, gamma_d >= 0.0 ? 1 : 0, max_abs_d > 0.0 ? 1 : 0, 0, 0, 0, 0}};
    RtEp8SimplePlan pl = {0};
    if (ep8_as_plan_simple((const uint8_t *)&rq, (int64_t)sizeof(rq), (const uint8_t *)sd, (int64_t)sizeof(sd),
                           (uint8_t *)&pl, (int64_t)sizeof(pl)) != 0) {
        RT_EP8T_ERR("ERR_INVALID_ARG", "EP8T_AUXFREE_BIAS_UPD: dtype/shape/aliasing/arg mismatch");
        return -1;
    }
    if (!rt_ep8t_ensure_module(st, errcode, errbuf, errsz)) return -1;
    CUdeviceptr pc = sl[0]->dev_ptr, pb = sl[1]->dev_ptr;
    uint32_t uE = (uint32_t)E;
    float gamma = (float)gamma_d, max_abs = (float)max_abs_d;
    void *params[] = {&pc, &pb, &uE, &gamma, &max_abs};
    return rt_ep8t_launch(st, g_ep8t.fn_bias_upd, 1u, 1u, 256u, params, errcode, errbuf, errsz) ? 1 : -1;
}

/* Shared local expert forward: copy_spans(d_recv -> d_lx) + Gate + Up + SwiGLU -> d_act. */
static bool rt_ep8t_local_gate_up_swiglu(RtState *st, const RtEp8tPlan *pl, CUdeviceptr d_recv_in, CUdeviceptr d_spans,
                                         RtSlot *const *ins, CUdeviceptr d_lx, CUdeviceptr d_gate, CUdeviceptr d_up,
                                         CUdeviceptr d_act, CUdeviceptr d_wtmp, CUdeviceptr d_htmp, int R, float lalpha,
                                         char *errcode, char *errbuf, size_t errsz) {
    /* ins: 3=gc, 4=gs, 5=uc, 6=us, 9=ga16, 10=gb16, 11=ua16, 12=ub16 */
    int el = pl->E_local, D = pl->D, I = pl->I;
    bool ub = pl->sched.batched != 0;
    int cm = (int)pl->sched.c_max, lrows = (int)pl->sched.local_rows;
    uint32_t ns = (uint32_t)pl->sched.n_spans;
    uint64_t g_cw = (uint64_t)(uint32_t)I * (uint64_t)(uint32_t)(D >> 3);
    uint64_t g_sc = (uint64_t)(uint32_t)I * (uint64_t)(uint32_t)(D >> 7);
    if (ub && lrows > 0 &&
        st->cu.cuMemsetD32Async(d_lx, 0u, (size_t)pl->sched.local_d_bytes / 4u, st->cu.stream) != CUDA_SUCCESS) {
        RT_EP8T_ERR("ERR_CUDA", "EP8T: zero padded local_x failed");
        return false;
    }
    if (ns > 0) {
        uint32_t uD = (uint32_t)D, rev0 = 0u;
        void *cp[] = {&d_recv_in, &d_lx, &d_spans, &ns, &uD, &rev0};
        if (!rt_ep8t_launch(st, g_ep8t.fn_copy_spans, ns, 1u, 256u, cp, errcode, errbuf, errsz)) return false;
    }
    if (ub) {
        if (!rt_ep8t_proj_fwd(st, true, el, cm, I, D, R, lalpha, d_lx, ins[3]->dev_ptr, ins[4]->dev_ptr,
                              R > 0 ? ins[9]->dev_ptr : 0, R > 0 ? ins[10]->dev_ptr : 0, d_gate, d_wtmp, d_htmp,
                              errcode, errbuf, errsz) ||
            !rt_ep8t_proj_fwd(st, true, el, cm, I, D, R, lalpha, d_lx, ins[5]->dev_ptr, ins[6]->dev_ptr,
                              R > 0 ? ins[11]->dev_ptr : 0, R > 0 ? ins[12]->dev_ptr : 0, d_up, d_wtmp, d_htmp, errcode,
                              errbuf, errsz))
            return false;
    } else {
        for (int le = 0; le < el; ++le) {
            int r0 = pl->sched.exp_offs[le], me = pl->sched.exp_offs[le + 1] - r0;
            if (me <= 0) continue;
            CUdeviceptr xe = d_lx + (size_t)r0 * (size_t)D * 2u;
            CUdeviceptr ge = d_gate + (size_t)r0 * (size_t)I * 2u, ue = d_up + (size_t)r0 * (size_t)I * 2u;
            size_t a_off = (size_t)le * (size_t)R * (size_t)D * 2u, b_off = (size_t)le * (size_t)I * (size_t)R * 2u;
            if (!rt_ep8t_proj_fwd(
                    st, false, 1, me, I, D, R, lalpha, xe, ins[3]->dev_ptr + (uint64_t)(uint32_t)le * g_cw * 4u,
                    ins[4]->dev_ptr + (uint64_t)(uint32_t)le * g_sc * 4u, R > 0 ? ins[9]->dev_ptr + a_off : 0,
                    R > 0 ? ins[10]->dev_ptr + b_off : 0, ge, d_wtmp, d_htmp, errcode, errbuf, errsz) ||
                !rt_ep8t_proj_fwd(
                    st, false, 1, me, I, D, R, lalpha, xe, ins[5]->dev_ptr + (uint64_t)(uint32_t)le * g_cw * 4u,
                    ins[6]->dev_ptr + (uint64_t)(uint32_t)le * g_sc * 4u, R > 0 ? ins[11]->dev_ptr + a_off : 0,
                    R > 0 ? ins[12]->dev_ptr + b_off : 0, ue, d_wtmp, d_htmp, errcode, errbuf, errsz))
                return false;
        }
    }
    if (lrows > 0) {
        uint64_t n_act = (uint64_t)(uint32_t)lrows * (uint64_t)(uint32_t)I;
        void *sp[] = {&d_gate, &d_up, &d_act, &n_act};
        if (!rt_ep8t_launch(st, g_ep8t.fn_swiglu_fwd, (unsigned)pl->sched.swiglu_gx, 1u, 256u, sp, errcode, errbuf,
                            errsz))
            return false;
    }
    return true;
}

/* Forward helper: router GEMM, top-K routing, all-counts gather/plan, aux loss, and token permutation/gather. */
static bool rt_ep8t_fwd_route_and_plan(RtState *st, RtDistGroup *pg, int pg_id, int64_t seq, int W, int rank, int T,
                                       int D, int I, int E, int E_local, int K, int norm_topk, double aux_alpha_d,
                                       RtSlot *sl[24], const RtEp8MoePlan *mp, RtEp8tPlan *pl, CUdeviceptr d_logits,
                                       CUdeviceptr d_src_offs, CUdeviceptr d_send, uint64_t *cnt_h, uint64_t *gcnt_h,
                                       uint64_t *psum_h, uint64_t *psum_red_h, char *errcode, char *errbuf,
                                       size_t errsz) {
    (void)pg;
    int cslot = rt_alloc_slot(st, DT_I32, (int64_t)E, cnt_h, errbuf, errsz);
    int pslot = rt_alloc_slot(st, DT_F32, (int64_t)E, psum_h, errbuf, errsz);
    if (cslot < 0 || pslot < 0) {
        strcpy(errcode, "ERR_OOM");
        return false;
    }
    CUdeviceptr d_cnt = st->slots[cslot].dev_ptr;
    CUdeviceptr d_psum = st->slots[pslot].dev_ptr;
    if (st->cu.cuMemsetD32Async(d_cnt, 0u, (size_t)E, st->cu.stream) != CUDA_SUCCESS ||
        st->cu.cuMemsetD32Async(d_psum, 0u, (size_t)E, st->cu.stream) != CUDA_SUCCESS) {
        RT_EP8T_ERR("ERR_CUDA", "EP8T_MOE_EP_FWD: memset failed");
        return false;
    }
    if (!rt_ep8t_gemm(st, sl[0]->dev_ptr, CUDA_R_16BF, sl[1]->dev_ptr, CUDA_R_16BF, d_logits, CUDA_R_32F, T, E, D,
                      false, true, 1.0f, 0.0f, errcode, errbuf, errsz)) {
        return false;
    }
    {
        CUdeviceptr pb = sl[2] ? sl[2]->dev_ptr : 0;
        CUdeviceptr pp = sl[15]->dev_ptr;
        CUdeviceptr pi = sl[16]->dev_ptr;
        CUdeviceptr pw = sl[17]->dev_ptr;
        uint32_t uT = (uint32_t)T;
        uint32_t uE = (uint32_t)E;
        uint32_t uK = (uint32_t)K;
        uint32_t un = (uint32_t)norm_topk;
        void *rp[] = {&d_logits, &pb, &pp, &pi, &pw, &d_cnt, &d_psum, &uT, &uE, &uK, &un};
        if (!rt_ep8t_launch(st, g_ep8t.fn_route_fwd, (unsigned)mp->route_gx, 1u, 128u, rp, errcode, errbuf, errsz)) {
            return false;
        }
    }
    int32_t all_counts[RT_EP8T_MAX_WORLD * RT_EP8T_MAX_EXPERTS];
    memset(all_counts, 0, sizeof(all_counts));
    if (W > 1) {
        int gslot = rt_alloc_slot(st, DT_I32, (int64_t)W * (int64_t)E, gcnt_h, errbuf, errsz);
        if (gslot < 0) {
            strcpy(errcode, "ERR_OOM");
            return false;
        }
        uint64_t out_h = 0;
        if (!rt_dist_allgather_into(st, pg_id, seq, *cnt_h, *gcnt_h, &out_h, errcode, errbuf, errsz)) {
            return false;
        }
        if (rt_ep8t_d2h_sync(st, all_counts, st->slots[gslot].dev_ptr, (size_t)W * (size_t)E * sizeof(int32_t)) !=
            CUDA_SUCCESS) {
            RT_EP8T_ERR("ERR_CUDA", "EP8T_MOE_EP_FWD: all_counts readback failed");
            return false;
        }
    } else if (rt_ep8t_d2h_sync(st, all_counts, d_cnt, (size_t)E * sizeof(int32_t)) != CUDA_SUCCESS) {
        RT_EP8T_ERR("ERR_CUDA", "EP8T_MOE_EP_FWD: local counts readback failed");
        return false;
    }
    pl->W = W;
    pl->rank = rank;
    pl->E = E;
    pl->E_local = E_local;
    pl->T = T;
    pl->D = D;
    pl->I = I;
    pl->K = K;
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
            CUdeviceptr d_gcnt_tmp = sl[23] ? sl[23]->dev_ptr : d_cnt;
            if (!sl[23] &&
                st->cu.cuMemcpyHtoD_v2(d_cnt, pl->sched.global_counts, (size_t)E * sizeof(int32_t)) != CUDA_SUCCESS) {
                RT_EP8T_ERR("ERR_CUDA", "EP8T_MOE_EP_FWD: aux counts upload failed");
                return false;
            }
            CUdeviceptr d_gpsum = d_psum;
            if (W > 1) {
                int rslot = rt_alloc_slot(st, DT_F32, (int64_t)E, psum_red_h, errbuf, errsz);
                if (rslot < 0) {
                    strcpy(errcode, "ERR_OOM");
                    return false;
                }
                uint64_t out_h = 0;
                if (!rt_dist_allreduce_into(st, pg_id, seq + 1, "sum", *psum_h, *psum_red_h, &out_h, errcode, errbuf,
                                            errsz)) {
                    return false;
                }
                d_gpsum = st->slots[rslot].dev_ptr;
            }
            CUdeviceptr paux = sl[22]->dev_ptr;
            uint32_t uE = (uint32_t)E;
            uint32_t uTg = (uint32_t)(T * W);
            uint32_t uK = (uint32_t)K;
            float aa = (float)aux_alpha_d;
            void *ap[] = {&d_gcnt_tmp, &d_gpsum, &paux, &uE, &uTg, &uK, &aa};
            if (!rt_ep8t_launch(st, g_ep8t.fn_aux_loss, 1u, 1u, 256u, ap, errcode, errbuf, errsz)) {
                return false;
            }
        } else if (st->cu.cuMemsetD32Async(sl[22]->dev_ptr, 0u, 1u, st->cu.stream) != CUDA_SUCCESS) {
            RT_EP8T_ERR("ERR_CUDA", "EP8T_MOE_EP_FWD: zero aux_out failed");
            return false;
        }
    }
    if (st->cu.cuMemcpyHtoD_v2(d_src_offs, pl->sched.src_offs, (size_t)(E + 1) * sizeof(int32_t)) != CUDA_SUCCESS) {
        RT_EP8T_ERR("ERR_CUDA", "EP8T_MOE_EP_FWD: src_offs upload failed");
        return false;
    }
    CUdeviceptr pi = sl[16]->dev_ptr;
    CUdeviceptr pp = sl[18]->dev_ptr;
    CUdeviceptr pinv = sl[19]->dev_ptr;
    CUdeviceptr px = sl[0]->dev_ptr;
    uint32_t utot = (uint32_t)mp->tk;
    uint32_t uE = (uint32_t)E;
    uint32_t uD = (uint32_t)D;
    uint32_t uK = (uint32_t)K;
    void *bp[] = {&pi, &d_src_offs, &pp, &pinv, &utot, &uE};
    void *gp[] = {&px, &pinv, &d_send, &utot, &uD, &uK};
    return rt_ep8t_launch(st, g_ep8t.fn_build_perm, 1u, 1u, 256u, bp, errcode, errbuf, errsz) &&
           rt_ep8t_launch(st, g_ep8t.fn_gather_rows, utot, 1u, 256u, gp, errcode, errbuf, errsz);
}

/* Forward helper: down projection, reverse span copy, return AllToAllv, and selective comm-checkpoint snapshot. */
static bool rt_ep8t_fwd_down_and_return(RtState *st, RtDistGroup *pg, RtEp8tPlan *pl, RtSlot *sl[24],
                                        const RtEp8MoePlan *mp, int E_local, int D, int I, int R, float lalpha,
                                        CUdeviceptr d_act, CUdeviceptr d_ly, CUdeviceptr d_wtmp, CUdeviceptr d_htmp,
                                        CUdeviceptr d_recv, CUdeviceptr d_spans, uint32_t ns, bool *cc_ok_io,
                                        char *errcode, char *errbuf, size_t errsz) {
    uint64_t d_cw = (uint64_t)mp->d_cw;
    uint64_t d_sc = (uint64_t)mp->d_sc;
    if (pl->sched.batched) {
        if (!rt_ep8t_proj_fwd(st, true, E_local, (int)pl->sched.c_max, D, I, R, lalpha, d_act, sl[7]->dev_ptr,
                              sl[8]->dev_ptr, R > 0 ? sl[13]->dev_ptr : 0, R > 0 ? sl[14]->dev_ptr : 0, d_ly, d_wtmp,
                              d_htmp, errcode, errbuf, errsz)) {
            return false;
        }
    } else {
        for (int le = 0; le < E_local; ++le) {
            int r0 = pl->sched.exp_offs[le];
            int me = pl->sched.exp_offs[le + 1] - r0;
            if (me <= 0) continue;
            if (!rt_ep8t_proj_fwd(st, false, 1, me, D, I, R, lalpha, d_act + (size_t)r0 * (size_t)I * 2u,
                                  sl[7]->dev_ptr + (uint64_t)(uint32_t)le * d_cw * 4u,
                                  sl[8]->dev_ptr + (uint64_t)(uint32_t)le * d_sc * 4u,
                                  R > 0 ? sl[13]->dev_ptr + (size_t)le * (size_t)R * (size_t)I * 2u : 0,
                                  R > 0 ? sl[14]->dev_ptr + (size_t)le * (size_t)D * (size_t)R * 2u : 0,
                                  d_ly + (size_t)r0 * (size_t)D * 2u, d_wtmp, d_htmp, errcode, errbuf, errsz)) {
                return false;
            }
        }
    }
    if (ns > 0) {
        uint32_t uD = (uint32_t)D;
        uint32_t rev1 = 1u;
        void *cp[] = {&d_recv, &d_ly, &d_spans, &ns, &uD, &rev1};
        if (!rt_ep8t_launch(st, g_ep8t.fn_copy_spans, ns, 1u, 256u, cp, errcode, errbuf, errsz)) {
            return false;
        }
    }
    if (!rt_ep8t_alltoallv(st, pg, d_recv, pl->sched.recv_cnt, pl->sched.recv_off, sl[20]->dev_ptr, pl->sched.send_cnt,
                           pl->sched.send_off, D, errcode, errbuf, errsz)) {
        return false;
    }
    /* Selective MoE comm-checkpoint (cache_bwd == 2): save post-combine ws_ret + routing with graceful OOM fallback. */
    if (*cc_ok_io) {
        size_t tk_d_b = (size_t)mp->send_bytes;
        size_t probs_b = (size_t)mp->logits_bytes;
        size_t tk_b = (size_t)mp->tk * 4u;
        CUdeviceptr p_ret = 0;
        CUdeviceptr p_pr = 0;
        CUdeviceptr p_id = 0;
        CUdeviceptr p_wt = 0;
        CUdeviceptr p_pm = 0;
        if (!rt_ep8t_buf_ensure(st, &pl->c_ret, tk_d_b, &p_ret) ||
            !rt_ep8t_buf_ensure(st, &pl->c_probs, probs_b, &p_pr) || !rt_ep8t_buf_ensure(st, &pl->c_ids, tk_b, &p_id) ||
            !rt_ep8t_buf_ensure(st, &pl->c_wts, tk_b, &p_wt) || !rt_ep8t_buf_ensure(st, &pl->c_perm, tk_b, &p_pm) ||
            rt_ep8t_d2d_async(st, p_ret, sl[20]->dev_ptr, tk_d_b) != CUDA_SUCCESS ||
            rt_ep8t_d2d_async(st, p_pr, sl[15]->dev_ptr, probs_b) != CUDA_SUCCESS ||
            rt_ep8t_d2d_async(st, p_id, sl[16]->dev_ptr, tk_b) != CUDA_SUCCESS ||
            rt_ep8t_d2d_async(st, p_wt, sl[17]->dev_ptr, tk_b) != CUDA_SUCCESS ||
            rt_ep8t_d2d_async(st, p_pm, sl[18]->dev_ptr, tk_b) != CUDA_SUCCESS) {
            if (!st->poisoned) {
                (void)rt_cuda_sync(st);
            }
            rt_ep8t_free_plan_comm_cache(st, pl);
            *cc_ok_io = false;
        }
    }
    return true;
}

/* Forward helper: ensures local expert + LoRA + span scratch buffers and uploads spans. */
static bool rt_ep8t_fwd_ensure_local(RtState *st, RtEp8tPlan *pl, int cache_bwd, int R, uint32_t ns,
                                     CUdeviceptr *d_recv, CUdeviceptr *d_lx, CUdeviceptr *d_ly, CUdeviceptr *d_gate,
                                     CUdeviceptr *d_up, CUdeviceptr *d_act, CUdeviceptr *d_wtmp, CUdeviceptr *d_htmp,
                                     CUdeviceptr *d_spans, char *errcode, char *errbuf, size_t errsz) {
    int lrows = (int)pl->sched.local_rows;
    RtEp8tBuf *b_lx = (cache_bwd == 1) ? &pl->c_local_x : &g_ep8t.scr[RT_EP8T_SCR_LX];
    RtEp8tBuf *b_gate = (cache_bwd == 1) ? &pl->c_gate : &g_ep8t.scr[RT_EP8T_SCR_GATE];
    RtEp8tBuf *b_up = (cache_bwd == 1) ? &pl->c_up : &g_ep8t.scr[RT_EP8T_SCR_UP];
    RtEp8tBuf *b_act = (cache_bwd == 1) ? &pl->c_act : &g_ep8t.scr[RT_EP8T_SCR_ACT];
    if (!rt_ep8t_buf_ensure(st, &g_ep8t.scr[RT_EP8T_SCR_RECV], (size_t)pl->sched.recv_bytes, d_recv) ||
        !rt_ep8t_buf_ensure(st, b_lx, (size_t)pl->sched.local_d_bytes, d_lx) ||
        !rt_ep8t_buf_ensure(st, &g_ep8t.scr[RT_EP8T_SCR_LY], (size_t)pl->sched.local_d_bytes, d_ly) ||
        !rt_ep8t_buf_ensure(st, b_gate, (size_t)pl->sched.inter_bytes, d_gate) ||
        !rt_ep8t_buf_ensure(st, b_up, (size_t)pl->sched.inter_bytes, d_up) ||
        !rt_ep8t_buf_ensure(st, b_act, (size_t)pl->sched.inter_bytes, d_act) ||
        !rt_ep8t_buf_ensure(st, &g_ep8t.scr[RT_EP8T_SCR_WTMP], (size_t)pl->sched.wtmp_bytes, d_wtmp)) {
        RT_EP8T_ERR("ERR_OOM", "EP8T_MOE_EP_FWD: local expert buffer allocation failed");
        return false;
    }
    if (R > 0 && lrows > 0 &&
        !rt_ep8t_buf_ensure(st, &g_ep8t.scr[RT_EP8T_SCR_HTMP], (size_t)lrows * (size_t)R * 2u, d_htmp)) {
        RT_EP8T_ERR("ERR_OOM", "EP8T_MOE_EP_FWD: LoRA scratch allocation failed");
        return false;
    }
    if (ns > 0 && (!rt_ep8t_buf_ensure(st, &g_ep8t.scr[RT_EP8T_SCR_SPANS], (size_t)ns * 12u, d_spans) ||
                   st->cu.cuMemcpyHtoD_v2(*d_spans, pl->sched.spans, (size_t)ns * 12u) != CUDA_SUCCESS)) {
        RT_EP8T_ERR("ERR_CUDA", "EP8T_MOE_EP_FWD: span upload failed");
        return false;
    }
    return true;
}

/* -------------------------------------------------------------------------
 * RPC 4: EP8T_MOE_EP_FWD (37 args)
 * ------------------------------------------------------------------------- */
static int rt_ep8t_moe_ep_fwd(RtState *st, char **a, char *payload, size_t psz, char *errcode, char *errbuf,
                              size_t errsz) {
    if (st->cu.is_capturing) {
        RT_EP8T_ERR("ERR_INVALID_ARG", "EP8T_MOE_EP_FWD is not allowed during CUDA Graph capture");
        return -1;
    }
    int pg_id = -1, plan_slot = 0, cache_bwd = 0, T = 0, D = 0, I = 0, E = 0, K = 0, R = 0, norm_topk = 1;
    int64_t seq = 0;
    double lora_alpha_d = 0.0, aux_alpha_d = 0.0;
    if (!rt_parse_int(a[0], &pg_id) || !rt_parse_i64(a[1], &seq) || !rt_parse_int(a[2], &plan_slot) ||
        !rt_parse_int(a[3], &cache_bwd) || plan_slot < 0 || plan_slot >= RT_EP8T_MAX_PLANS || cache_bwd < 0 ||
        cache_bwd > 2 || !rt_parse_int(a[28], &T) || !rt_parse_int(a[29], &D) || !rt_parse_int(a[30], &I) ||
        !rt_parse_int(a[31], &E) || !rt_parse_int(a[32], &K) || !rt_parse_int(a[33], &R) ||
        !rt_ep8t_parse_f64(a[34], &lora_alpha_d) || !rt_parse_int(a[35], &norm_topk) ||
        !rt_ep8t_parse_f64(a[36], &aux_alpha_d)) {
        RT_EP8T_ERR("ERR_PARSE", "EP8T_MOE_EP_FWD: bad scalar arguments");
        return -1;
    }
    RtDistGroup *pg = (pg_id >= 0) ? rt_dist_get_group(pg_id, errcode, errbuf, errsz) : NULL;
    if (pg_id >= 0 && !pg) return -1;
    int W = pg ? pg->world_size : 1, rank = pg ? pg->rank : 0;
    RtSlot *sl[24];
    RtEp8SlotDesc sd[24];
    for (int i = 0; i < 24; ++i) {
        bool opt = (i == 2) || (i >= 9 && i <= 14 && R == 0) || (i == 22) || (i == 23);
        if (!rt_l3_slot(st, a[4 + i], opt, &sl[i])) {
            RT_EP8T_ERR("ERR_STALE_HANDLE", "EP8T_MOE_EP_FWD: invalid handle");
            return -1;
        }
        rt_ep8t_pack_slot(sl[i], &sd[i]);
    }
    RtEp8MoeReq rq = {0,
                      W,
                      rank,
                      T,
                      D,
                      I,
                      E,
                      K,
                      R,
                      norm_topk,
                      (isfinite(lora_alpha_d) ? 1 : 0) | ((isfinite(aux_alpha_d) && aux_alpha_d >= 0.0) ? 2 : 0),
                      0,
                      0,
                      0};
    RtEp8MoePlan mp = {0};
    int64_t vrc = ep8_as_validate_moe((const uint8_t *)&rq, (int64_t)sizeof(rq), (const uint8_t *)sd,
                                      (int64_t)sizeof(sd), (uint8_t *)&mp, (int64_t)sizeof(mp));
    if (vrc != 0) {
        RT_EP8T_ERR("ERR_INVALID_ARG", vrc == -4 ? "EP8T_MOE_EP_FWD: LoRA buffer shape mismatch"
                                                 : (vrc == -1 ? "EP8T_MOE: invalid dims/hyperparams"
                                                              : "EP8T_MOE_EP_FWD: dtype/shape/aliasing mismatch"));
        return -1;
    }
    if (!rt_ep8t_ensure_module(st, errcode, errbuf, errsz)) return -1;
    RtEp8tPlan *pl = &g_ep8t.plans[plan_slot];
    pl->has_cache = false;
    pl->has_comm_cache = false;
    pl->valid = false;
    CUdeviceptr d_logits = 0, d_src_offs = 0, d_spans = 0, d_send = 0, d_recv = 0, d_wtmp = 0, d_htmp = 0;
    CUdeviceptr d_lx = 0, d_gate = 0, d_up = 0, d_act = 0, d_ly = 0;
    uint64_t cnt_slot_h = 0, gcnt_all_h = 0, psum_slot_h = 0, psum_red_h = 0;
    bool ok = false;
    if (!rt_ep8t_buf_ensure(st, &g_ep8t.scr[RT_EP8T_SCR_LOGITS], (size_t)mp.logits_bytes, &d_logits) ||
        !rt_ep8t_buf_ensure(st, &g_ep8t.scr[RT_EP8T_SCR_SRC_OFFS], (size_t)(E + 1) * sizeof(int32_t), &d_src_offs) ||
        !rt_ep8t_buf_ensure(st, &g_ep8t.scr[RT_EP8T_SCR_SEND], (size_t)mp.send_bytes, &d_send)) {
        RT_EP8T_ERR("ERR_OOM", "EP8T_MOE_EP_FWD: temporary allocation failed");
        goto cleanup;
    }
    if (!rt_ep8t_fwd_route_and_plan(st, pg, pg_id, seq, W, rank, T, D, I, E, (int)mp.e_local, K, norm_topk, aux_alpha_d,
                                    sl, &mp, pl, d_logits, d_src_offs, d_send, &cnt_slot_h, &gcnt_all_h, &psum_slot_h,
                                    &psum_red_h, errcode, errbuf, errsz)) {
        goto cleanup;
    }
    uint32_t ns = (uint32_t)pl->sched.n_spans;
    if (!rt_ep8t_fwd_ensure_local(st, pl, cache_bwd, R, ns, &d_recv, &d_lx, &d_ly, &d_gate, &d_up, &d_act, &d_wtmp,
                                  &d_htmp, &d_spans, errcode, errbuf, errsz) ||
        !rt_ep8t_alltoallv(st, pg, d_send, pl->sched.send_cnt, pl->sched.send_off, d_recv, pl->sched.recv_cnt,
                           pl->sched.recv_off, D, errcode, errbuf, errsz)) {
        goto cleanup;
    }
    /* Selective MoE comm-checkpoint (cache_bwd == 2): save post-dispatch d_recv with graceful OOM fallback. */
    const char *fr_env = getenv("ALIEN_ML_EP8_FORCE_REMAT");
    bool cc_ok = (cache_bwd == 2 && (st->cu.cuMemcpyDtoDAsync_v2 != NULL || st->cu.cuMemcpyDtoD_v2 != NULL) &&
                  !(fr_env && fr_env[0] == '1' && fr_env[1] == '\0'));
    if (cc_ok && (int)pl->sched.total_recv > 0) {
        CUdeviceptr d_crecv = 0;
        if (!rt_ep8t_buf_ensure(st, &pl->c_recv, (size_t)pl->sched.recv_bytes, &d_crecv) ||
            rt_ep8t_d2d_async(st, d_crecv, d_recv, (size_t)pl->sched.recv_bytes) != CUDA_SUCCESS) {
            if (!st->poisoned) (void)rt_cuda_sync(st);
            rt_ep8t_free_plan_comm_cache(st, pl);
            cc_ok = false;
        }
    }
    float lalpha = (float)lora_alpha_d;
    if (!rt_ep8t_local_gate_up_swiglu(st, pl, d_recv, d_spans, sl, d_lx, d_gate, d_up, d_act, d_wtmp, d_htmp, R, lalpha,
                                      errcode, errbuf, errsz) ||
        !rt_ep8t_fwd_down_and_return(st, pg, pl, sl, &mp, (int)mp.e_local, D, I, R, lalpha, d_act, d_ly, d_wtmp, d_htmp,
                                     d_recv, d_spans, ns, &cc_ok, errcode, errbuf, errsz)) {
        goto cleanup;
    }
    {
        CUdeviceptr pr = sl[20]->dev_ptr, pp = sl[18]->dev_ptr, pw = sl[17]->dev_ptr, py = sl[21]->dev_ptr;
        uint32_t uT = (uint32_t)T, uD = (uint32_t)D, uK = (uint32_t)K;
        void *cp[] = {&pr, &pp, &pw, &py, &uT, &uD, &uK};
        if (!rt_ep8t_launch(st, g_ep8t.fn_combine_fwd, uT, 1u, 256u, cp, errcode, errbuf, errsz)) goto cleanup;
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
    if (cnt_slot_h) rt_free_slot_idx(st, rt_handle_slot(cnt_slot_h));
    if (gcnt_all_h) rt_free_slot_idx(st, rt_handle_slot(gcnt_all_h));
    if (psum_slot_h) rt_free_slot_idx(st, rt_handle_slot(psum_slot_h));
    if (psum_red_h) rt_free_slot_idx(st, rt_handle_slot(psum_red_h));
    return ok ? 1 : -1;
}

/* Backward helper: local expert down-proj, SwiGLU, and gate/up-proj backward (batched or per-expert). */
static bool rt_ep8t_bwd_local_experts(RtState *st, const RtEp8tPlan *pl, RtSlot *sl[28], const RtEp8MoePlan *mp, int D,
                                      int I, int R, float lalpha, CUdeviceptr c_lx, CUdeviceptr c_gt, CUdeviceptr c_up,
                                      CUdeviceptr c_ac, CUdeviceptr d_ldy, CUdeviceptr d_ldx, CUdeviceptr d_dact,
                                      CUdeviceptr d_dgate, CUdeviceptr d_dup, CUdeviceptr d_wtmp, CUdeviceptr d_gtmp,
                                      CUdeviceptr d_htmp, char *errcode, char *errbuf, size_t errsz) {
    int el = pl->E_local;
    int lrows = (int)pl->sched.local_rows;
    bool ub = pl->sched.batched != 0;
    int cm = (int)pl->sched.c_max;
    uint64_t g_cw = (uint64_t)mp->g_cw, g_sc = (uint64_t)mp->g_sc;
    uint64_t d_cw = (uint64_t)mp->d_cw, d_sc = (uint64_t)mp->d_sc;
    if (R > 0) {
        size_t n_rd = (size_t)mp->n_rd, n_ri = (size_t)mp->n_ri;
        if (st->cu.cuMemsetD32Async(sl[22]->dev_ptr, 0u, n_rd, st->cu.stream) != CUDA_SUCCESS ||
            st->cu.cuMemsetD32Async(sl[23]->dev_ptr, 0u, n_ri, st->cu.stream) != CUDA_SUCCESS ||
            st->cu.cuMemsetD32Async(sl[24]->dev_ptr, 0u, n_rd, st->cu.stream) != CUDA_SUCCESS ||
            st->cu.cuMemsetD32Async(sl[25]->dev_ptr, 0u, n_ri, st->cu.stream) != CUDA_SUCCESS ||
            st->cu.cuMemsetD32Async(sl[26]->dev_ptr, 0u, n_ri, st->cu.stream) != CUDA_SUCCESS ||
            st->cu.cuMemsetD32Async(sl[27]->dev_ptr, 0u, n_rd, st->cu.stream) != CUDA_SUCCESS) {
            RT_EP8T_ERR("ERR_CUDA", "EP8T_MOE_EP_BWD: zero LoRA grads failed");
            return false;
        }
    }
    if (ub) {
        if (!rt_ep8t_proj_bwd(st, true, el, cm, D, I, R, lalpha, 0.0f, d_ldy, c_ac, sl[7]->dev_ptr, sl[8]->dev_ptr,
                              R > 0 ? sl[13]->dev_ptr : 0, R > 0 ? sl[14]->dev_ptr : 0, d_dact,
                              R > 0 ? sl[26]->dev_ptr : 0, R > 0 ? sl[27]->dev_ptr : 0, d_wtmp, d_gtmp, d_htmp, errcode,
                              errbuf, errsz)) {
            return false;
        }
        uint64_t n_act = (uint64_t)(uint32_t)lrows * (uint64_t)(uint32_t)I;
        void *sb[] = {&c_gt, &c_up, &d_dact, &d_dgate, &d_dup, &n_act};
        if (!rt_ep8t_launch(st, g_ep8t.fn_swiglu_bwd, (unsigned)pl->sched.swiglu_gx, 1u, 256u, sb, errcode, errbuf,
                            errsz)) {
            return false;
        }
        return rt_ep8t_proj_bwd(st, true, el, cm, I, D, R, lalpha, 0.0f, d_dgate, c_lx, sl[3]->dev_ptr, sl[4]->dev_ptr,
                                R > 0 ? sl[9]->dev_ptr : 0, R > 0 ? sl[10]->dev_ptr : 0, d_ldx,
                                R > 0 ? sl[22]->dev_ptr : 0, R > 0 ? sl[23]->dev_ptr : 0, d_wtmp, d_gtmp, d_htmp,
                                errcode, errbuf, errsz) &&
               rt_ep8t_proj_bwd(st, true, el, cm, I, D, R, lalpha, 1.0f, d_dup, c_lx, sl[5]->dev_ptr, sl[6]->dev_ptr,
                                R > 0 ? sl[11]->dev_ptr : 0, R > 0 ? sl[12]->dev_ptr : 0, d_ldx,
                                R > 0 ? sl[24]->dev_ptr : 0, R > 0 ? sl[25]->dev_ptr : 0, d_wtmp, d_gtmp, d_htmp,
                                errcode, errbuf, errsz);
    }
    for (int le = 0; le < el; ++le) {
        int r0 = pl->sched.exp_offs[le], me = pl->sched.exp_offs[le + 1] - r0;
        if (me <= 0) continue;
        size_t rI2 = (size_t)le * (size_t)R * (size_t)I * 2u, rD2 = (size_t)le * (size_t)D * (size_t)R * 2u;
        if (!rt_ep8t_proj_bwd(st, false, 1, me, D, I, R, lalpha, 0.0f, d_ldy + (size_t)r0 * (size_t)D * 2u,
                              c_ac + (size_t)r0 * (size_t)I * 2u, sl[7]->dev_ptr + (uint64_t)(uint32_t)le * d_cw * 4u,
                              sl[8]->dev_ptr + (uint64_t)(uint32_t)le * d_sc * 4u, R > 0 ? sl[13]->dev_ptr + rI2 : 0,
                              R > 0 ? sl[14]->dev_ptr + rD2 : 0, d_dact + (size_t)r0 * (size_t)I * 2u,
                              R > 0 ? sl[26]->dev_ptr + rI2 * 2u : 0, R > 0 ? sl[27]->dev_ptr + rD2 * 2u : 0, d_wtmp,
                              d_gtmp, d_htmp, errcode, errbuf, errsz)) {
            return false;
        }
    }
    if (lrows > 0) {
        uint64_t n_act = (uint64_t)(uint32_t)lrows * (uint64_t)(uint32_t)I;
        void *sb[] = {&c_gt, &c_up, &d_dact, &d_dgate, &d_dup, &n_act};
        if (!rt_ep8t_launch(st, g_ep8t.fn_swiglu_bwd, (unsigned)pl->sched.swiglu_gx, 1u, 256u, sb, errcode, errbuf,
                            errsz)) {
            return false;
        }
    }
    for (int le = 0; le < el; ++le) {
        int r0 = pl->sched.exp_offs[le], me = pl->sched.exp_offs[le + 1] - r0;
        if (me <= 0) continue;
        size_t rD2 = (size_t)le * (size_t)R * (size_t)D * 2u, rI2 = (size_t)le * (size_t)I * (size_t)R * 2u;
        CUdeviceptr xe = c_lx + (size_t)r0 * (size_t)D * 2u, dxe = d_ldx + (size_t)r0 * (size_t)D * 2u;
        if (!rt_ep8t_proj_bwd(st, false, 1, me, I, D, R, lalpha, 0.0f, d_dgate + (size_t)r0 * (size_t)I * 2u, xe,
                              sl[3]->dev_ptr + (uint64_t)(uint32_t)le * g_cw * 4u,
                              sl[4]->dev_ptr + (uint64_t)(uint32_t)le * g_sc * 4u, R > 0 ? sl[9]->dev_ptr + rD2 : 0,
                              R > 0 ? sl[10]->dev_ptr + rI2 : 0, dxe, R > 0 ? sl[22]->dev_ptr + rD2 * 2u : 0,
                              R > 0 ? sl[23]->dev_ptr + rI2 * 2u : 0, d_wtmp, d_gtmp, d_htmp, errcode, errbuf, errsz) ||
            !rt_ep8t_proj_bwd(st, false, 1, me, I, D, R, lalpha, 1.0f, d_dup + (size_t)r0 * (size_t)I * 2u, xe,
                              sl[5]->dev_ptr + (uint64_t)(uint32_t)le * g_cw * 4u,
                              sl[6]->dev_ptr + (uint64_t)(uint32_t)le * g_sc * 4u, R > 0 ? sl[11]->dev_ptr + rD2 : 0,
                              R > 0 ? sl[12]->dev_ptr + rI2 : 0, dxe, R > 0 ? sl[24]->dev_ptr + rD2 * 2u : 0,
                              R > 0 ? sl[25]->dev_ptr + rI2 * 2u : 0, d_wtmp, d_gtmp, d_htmp, errcode, errbuf, errsz)) {
            return false;
        }
    }
    return true;
}

/* Backward helper: runs combine_bwd, optional aux-loss gcnt upload, route_bwd, and router weight grad GEMM. */
static bool rt_ep8t_bwd_combine_and_route(RtState *st, const RtEp8tPlan *pl, RtSlot *sl[28], const RtEp8MoePlan *mp,
                                          int W, int T, int D, int E, int K, int norm_topk, double aux_alpha_d,
                                          CUdeviceptr p_ret, CUdeviceptr p_probs, CUdeviceptr p_ids, CUdeviceptr p_wts,
                                          CUdeviceptr p_perm, CUdeviceptr d_dret, CUdeviceptr d_dwts,
                                          CUdeviceptr d_gcnt, CUdeviceptr d_dlogits, char *errcode, char *errbuf,
                                          size_t errsz) {
    CUdeviceptr pdy = sl[2]->dev_ptr;
    uint32_t uT = (uint32_t)T, uD = (uint32_t)D, uK = (uint32_t)K, uE = (uint32_t)E, un = (uint32_t)norm_topk;
    void *cb[] = {&pdy, &p_ret, &p_perm, &p_wts, &d_dret, &d_dwts, &uT, &uD, &uK};
    if (!rt_ep8t_launch(st, g_ep8t.fn_combine_bwd, uT, uK, 256u, cb, errcode, errbuf, errsz)) return false;
    if (aux_alpha_d > 0.0 && rt_ep8t_h2d_async(st, d_gcnt, pl->sched.global_counts, (size_t)E * 4u) != CUDA_SUCCESS) {
        RT_EP8T_ERR("ERR_CUDA", "EP8T_MOE_EP_BWD: gcnt upload failed");
        return false;
    }
    CUdeviceptr pgc = (aux_alpha_d > 0.0) ? d_gcnt : 0;
    double tg = (double)T * (double)W;
    float aux_coeff = (aux_alpha_d > 0.0) ? (float)(aux_alpha_d * (double)E / (tg * tg * (double)K)) : 0.0f;
    void *rb[] = {&p_probs, &p_ids, &p_wts, &d_dwts, &pgc, &d_dlogits, &uT, &uE, &uK, &un, &aux_coeff};
    if (!rt_ep8t_launch(st, g_ep8t.fn_route_bwd, (unsigned)mp->route_gx, 1u, 128u, rb, errcode, errbuf, errsz)) {
        return false;
    }
    return rt_ep8t_gemm(st, d_dlogits, CUDA_R_16BF, sl[0]->dev_ptr, CUDA_R_16BF, sl[21]->dev_ptr, CUDA_R_32F, E, D, T,
                        true, false, 1.0f, 0.0f, errcode, errbuf, errsz);
}

/* Backward helper: ensures backward scratch + LoRA + span buffers and uploads spans. */
static bool rt_ep8t_bwd_ensure_scr(RtState *st, const RtEp8tPlan *pl, const RtEp8MoePlan *mp, int T, int E, int R,
                                   uint32_t ns, CUdeviceptr *d_dwts, CUdeviceptr *d_dret, CUdeviceptr *d_dlogits,
                                   CUdeviceptr *d_gcnt, CUdeviceptr *d_drecv, CUdeviceptr *d_ldy, CUdeviceptr *d_ldx,
                                   CUdeviceptr *d_dact, CUdeviceptr *d_dgate, CUdeviceptr *d_dup, CUdeviceptr *d_dsend,
                                   CUdeviceptr *d_wtmp, CUdeviceptr *d_gtmp, CUdeviceptr *d_htmp, CUdeviceptr *d_spans,
                                   char *errcode, char *errbuf, size_t errsz) {
    int lrows = (int)pl->sched.local_rows;
    if (!rt_ep8t_buf_ensure(st, &g_ep8t.scr[RT_EP8T_SCR_DWTS], (size_t)mp->tk * 4u, d_dwts) ||
        !rt_ep8t_buf_ensure(st, &g_ep8t.scr[RT_EP8T_SCR_DRET], (size_t)mp->send_bytes, d_dret) ||
        !rt_ep8t_buf_ensure(st, &g_ep8t.scr[RT_EP8T_SCR_DLOGITS], (size_t)T * (size_t)E * 2u, d_dlogits) ||
        !rt_ep8t_buf_ensure(st, &g_ep8t.scr[RT_EP8T_SCR_GCNT], (size_t)E * 4u, d_gcnt) ||
        !rt_ep8t_buf_ensure(st, &g_ep8t.scr[RT_EP8T_SCR_DRECV], (size_t)pl->sched.recv_bytes, d_drecv) ||
        !rt_ep8t_buf_ensure(st, &g_ep8t.scr[RT_EP8T_SCR_LDY], (size_t)pl->sched.local_d_bytes, d_ldy) ||
        !rt_ep8t_buf_ensure(st, &g_ep8t.scr[RT_EP8T_SCR_LDX], (size_t)pl->sched.local_d_bytes, d_ldx) ||
        !rt_ep8t_buf_ensure(st, &g_ep8t.scr[RT_EP8T_SCR_DACT], (size_t)pl->sched.inter_bytes, d_dact) ||
        !rt_ep8t_buf_ensure(st, &g_ep8t.scr[RT_EP8T_SCR_DGATE], (size_t)pl->sched.inter_bytes, d_dgate) ||
        !rt_ep8t_buf_ensure(st, &g_ep8t.scr[RT_EP8T_SCR_DUP], (size_t)pl->sched.inter_bytes, d_dup) ||
        !rt_ep8t_buf_ensure(st, &g_ep8t.scr[RT_EP8T_SCR_DSEND], (size_t)mp->send_bytes, d_dsend) ||
        !rt_ep8t_buf_ensure(st, &g_ep8t.scr[RT_EP8T_SCR_WTMP], (size_t)pl->sched.wtmp_bytes, d_wtmp)) {
        RT_EP8T_ERR("ERR_OOM", "EP8T_MOE_EP_BWD: temporary allocation failed");
        return false;
    }
    if (R > 0 && lrows > 0 &&
        (!rt_ep8t_buf_ensure(st, &g_ep8t.scr[RT_EP8T_SCR_GTMP], (size_t)lrows * (size_t)R * 2u, d_gtmp) ||
         !rt_ep8t_buf_ensure(st, &g_ep8t.scr[RT_EP8T_SCR_HTMP], (size_t)lrows * (size_t)R * 2u, d_htmp))) {
        RT_EP8T_ERR("ERR_OOM", "EP8T_MOE_EP_BWD: LoRA scratch allocation failed");
        return false;
    }
    if (ns > 0 && (!rt_ep8t_buf_ensure(st, &g_ep8t.scr[RT_EP8T_SCR_SPANS], (size_t)ns * 12u, d_spans) ||
                   st->cu.cuMemcpyHtoD_v2(*d_spans, pl->sched.spans, (size_t)ns * 12u) != CUDA_SUCCESS)) {
        RT_EP8T_ERR("ERR_CUDA", "EP8T_MOE_EP_BWD: span upload failed");
        return false;
    }
    return true;
}

/* -------------------------------------------------------------------------
 * RPC 5: EP8T_MOE_EP_BWD (40 args)
 * ------------------------------------------------------------------------- */
static int rt_ep8t_moe_ep_bwd(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    if (st->cu.is_capturing) {
        RT_EP8T_ERR("ERR_INVALID_ARG", "EP8T_MOE_EP_BWD is not allowed during CUDA Graph capture");
        return -1;
    }
    int pg_id = -1, plan_slot = 0, T = 0, D = 0, I = 0, E = 0, K = 0, R = 0, norm_topk = 1;
    int64_t seq = 0;
    double lora_alpha_d = 0.0, aux_alpha_d = 0.0;
    if (!rt_parse_int(a[0], &pg_id) || !rt_parse_i64(a[1], &seq) || !rt_parse_int(a[2], &plan_slot) || plan_slot < 0 ||
        plan_slot >= RT_EP8T_MAX_PLANS || !rt_parse_int(a[31], &T) || !rt_parse_int(a[32], &D) ||
        !rt_parse_int(a[33], &I) || !rt_parse_int(a[34], &E) || !rt_parse_int(a[35], &K) || !rt_parse_int(a[36], &R) ||
        !rt_ep8t_parse_f64(a[37], &lora_alpha_d) || !rt_parse_int(a[38], &norm_topk) ||
        !rt_ep8t_parse_f64(a[39], &aux_alpha_d)) {
        RT_EP8T_ERR("ERR_PARSE", "EP8T_MOE_EP_BWD: bad scalar arguments");
        return -1;
    }
    (void)seq;
    RtDistGroup *pg = (pg_id >= 0) ? rt_dist_get_group(pg_id, errcode, errbuf, errsz) : NULL;
    if (pg_id >= 0 && !pg) return -1;
    int W = pg ? pg->world_size : 1, rank = pg ? pg->rank : 0;
    RtEp8tPlan *pl = &g_ep8t.plans[plan_slot];
    RtSlot *sl[28];
    RtEp8SlotDesc sd[28];
    for (int i = 0; i < 28; ++i) {
        bool opt = ((i >= 9 && i <= 14) || (i >= 22 && i <= 27)) && R == 0;
        if (!rt_l3_slot(st, a[3 + i], opt, &sl[i])) {
            RT_EP8T_ERR("ERR_STALE_HANDLE", "EP8T_MOE_EP_BWD: invalid handle");
            return -1;
        }
        rt_ep8t_pack_slot(sl[i], &sd[i]);
    }
    bool key_ok = pl->W == W && pl->rank == rank && pl->T == T && pl->D == D && pl->I == I && pl->E == E && pl->K == K;
    RtEp8MoeReq rq = {1,
                      W,
                      rank,
                      T,
                      D,
                      I,
                      E,
                      K,
                      R,
                      norm_topk,
                      (isfinite(lora_alpha_d) ? 1 : 0) | ((isfinite(aux_alpha_d) && aux_alpha_d >= 0.0) ? 2 : 0),
                      pl->valid ? 1 : 0,
                      (pl->has_cache || pl->has_comm_cache) ? 1 : 0,
                      key_ok ? 1 : 0};
    RtEp8MoePlan mp = {0};
    int64_t vrc = ep8_as_validate_moe((const uint8_t *)&rq, (int64_t)sizeof(rq), (const uint8_t *)sd,
                                      (int64_t)sizeof(sd), (uint8_t *)&mp, (int64_t)sizeof(mp));
    if (vrc != 0) {
        RT_EP8T_ERR("ERR_INVALID_ARG",
                    vrc == -2 ? "EP8T_MOE_EP_BWD: missing or mismatched cached forward plan"
                              : (vrc == -4 ? "EP8T_MOE_EP_BWD: LoRA grad buffer shape mismatch"
                                           : (vrc == -1 ? "EP8T_MOE: invalid dims/hyperparams"
                                                        : "EP8T_MOE_EP_BWD: dtype/shape/aliasing mismatch")));
        return -1;
    }
    if (!rt_ep8t_ensure_module(st, errcode, errbuf, errsz)) return -1;
    int lrows = (int)pl->sched.local_rows;
    bool ub = pl->sched.batched != 0;
    uint32_t ns = (uint32_t)pl->sched.n_spans;
    CUdeviceptr d_dwts = 0, d_dret = 0, d_dlogits = 0, d_gcnt = 0, d_spans = 0, d_drecv = 0, d_ldy = 0, d_ldx = 0;
    CUdeviceptr d_dact = 0, d_dgate = 0, d_dup = 0, d_dsend = 0, d_wtmp = 0, d_gtmp = 0, d_htmp = 0;
    bool ok = false;
    if (!rt_ep8t_bwd_ensure_scr(st, pl, &mp, T, E, R, ns, &d_dwts, &d_dret, &d_dlogits, &d_gcnt, &d_drecv, &d_ldy,
                                &d_ldx, &d_dact, &d_dgate, &d_dup, &d_dsend, &d_wtmp, &d_gtmp, &d_htmp, &d_spans,
                                errcode, errbuf, errsz)) {
        goto cleanup;
    }
    bool from_comm = (pl->has_comm_cache && !pl->has_cache);
    CUdeviceptr p_ret = from_comm ? pl->c_ret.ptr : sl[19]->dev_ptr;
    CUdeviceptr p_probs = from_comm ? pl->c_probs.ptr : sl[15]->dev_ptr;
    CUdeviceptr p_ids = from_comm ? pl->c_ids.ptr : sl[16]->dev_ptr;
    CUdeviceptr p_wts = from_comm ? pl->c_wts.ptr : sl[17]->dev_ptr;
    CUdeviceptr p_perm = from_comm ? pl->c_perm.ptr : sl[18]->dev_ptr;
    CUdeviceptr c_lx = pl->c_local_x.ptr, c_gt = pl->c_gate.ptr, c_up = pl->c_up.ptr, c_ac = pl->c_act.ptr;
    float lalpha = (float)lora_alpha_d;
    if (from_comm) {
        if (!rt_ep8t_buf_ensure(st, &g_ep8t.scr[RT_EP8T_SCR_LX], (size_t)pl->sched.local_d_bytes, &c_lx) ||
            !rt_ep8t_buf_ensure(st, &g_ep8t.scr[RT_EP8T_SCR_GATE], (size_t)pl->sched.inter_bytes, &c_gt) ||
            !rt_ep8t_buf_ensure(st, &g_ep8t.scr[RT_EP8T_SCR_UP], (size_t)pl->sched.inter_bytes, &c_up) ||
            !rt_ep8t_buf_ensure(st, &g_ep8t.scr[RT_EP8T_SCR_ACT], (size_t)pl->sched.inter_bytes, &c_ac)) {
            RT_EP8T_ERR("ERR_OOM", "EP8T_MOE_EP_BWD: comm-checkpoint local remat scratch OOM");
            goto cleanup;
        }
        if (!rt_ep8t_local_gate_up_swiglu(st, pl, pl->c_recv.ptr, d_spans, sl, c_lx, c_gt, c_up, c_ac, d_wtmp, d_htmp,
                                          R, lalpha, errcode, errbuf, errsz)) {
            goto cleanup;
        }
    }
    if (!rt_ep8t_bwd_combine_and_route(st, pl, sl, &mp, W, T, D, E, K, norm_topk, aux_alpha_d, p_ret, p_probs, p_ids,
                                       p_wts, p_perm, d_dret, d_dwts, d_gcnt, d_dlogits, errcode, errbuf, errsz) ||
        !rt_ep8t_alltoallv(st, pg, d_dret, pl->sched.send_cnt, pl->sched.send_off, d_drecv, pl->sched.recv_cnt,
                           pl->sched.recv_off, D, errcode, errbuf, errsz)) {
        goto cleanup;
    }
    if (ub && lrows > 0 &&
        st->cu.cuMemsetD32Async(d_ldy, 0u, (size_t)pl->sched.local_d_bytes / 4u, st->cu.stream) != CUDA_SUCCESS) {
        RT_EP8T_ERR("ERR_CUDA", "EP8T_MOE_EP_BWD: zero padded local_dy failed");
        goto cleanup;
    }
    if (ns > 0) {
        uint32_t uD = (uint32_t)D, rev0 = 0u;
        void *cp[] = {&d_drecv, &d_ldy, &d_spans, &ns, &uD, &rev0};
        if (!rt_ep8t_launch(st, g_ep8t.fn_copy_spans, ns, 1u, 256u, cp, errcode, errbuf, errsz)) goto cleanup;
    }
    if (!rt_ep8t_bwd_local_experts(st, pl, sl, &mp, D, I, R, lalpha, c_lx, c_gt, c_up, c_ac, d_ldy, d_ldx, d_dact,
                                   d_dgate, d_dup, d_wtmp, d_gtmp, d_htmp, errcode, errbuf, errsz)) {
        goto cleanup;
    }
    if (ns > 0) {
        uint32_t uD = (uint32_t)D, rev1 = 1u;
        void *cp[] = {&d_drecv, &d_ldx, &d_spans, &ns, &uD, &rev1};
        if (!rt_ep8t_launch(st, g_ep8t.fn_copy_spans, ns, 1u, 256u, cp, errcode, errbuf, errsz)) goto cleanup;
    }
    if (!rt_ep8t_alltoallv(st, pg, d_drecv, pl->sched.recv_cnt, pl->sched.recv_off, d_dsend, pl->sched.send_cnt,
                           pl->sched.send_off, D, errcode, errbuf, errsz)) {
        goto cleanup;
    }
    {
        CUdeviceptr pdx = sl[20]->dev_ptr;
        uint32_t uT = (uint32_t)T, uD = (uint32_t)D, uK = (uint32_t)K;
        void *sp[] = {&d_dsend, &p_perm, &pdx, &uT, &uD, &uK};
        if (!rt_ep8t_launch(st, g_ep8t.fn_scatter_dx, uT, 1u, 256u, sp, errcode, errbuf, errsz)) goto cleanup;
    }
    if (!rt_ep8t_gemm(st, d_dlogits, CUDA_R_16BF, sl[1]->dev_ptr, CUDA_R_16BF, sl[20]->dev_ptr, CUDA_R_16BF, T, D, E,
                      false, false, 1.0f, 1.0f, errcode, errbuf, errsz)) {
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
