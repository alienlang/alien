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

#ifdef ALIEN_ML_HAVE_GENERATED_PTX
#include "rt_cuda_ep8_train_ptx.h"
#endif

/* -------------------------------------------------------------------------
 * Host Runtime State & Helpers
 * ------------------------------------------------------------------------- */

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

typedef struct {
    bool valid;
    bool batched;
    int W;
    int rank;
    int E;
    int E_local;
    int T;
    int D;
    int I;
    int K;
    int total_recv;
    int c_max;
    int32_t send_cnt[RT_EP8T_MAX_WORLD];
    int32_t send_off[RT_EP8T_MAX_WORLD];
    int32_t recv_cnt[RT_EP8T_MAX_WORLD];
    int32_t recv_off[RT_EP8T_MAX_WORLD];
    int32_t exp_offs[RT_EP8T_MAX_EXPERTS + 1];
    int32_t src_offs[RT_EP8T_MAX_EXPERTS + 1];
    int32_t global_counts[RT_EP8T_MAX_EXPERTS];
    uint32_t n_spans;
    uint32_t spans[RT_EP8T_MAX_WORLD * RT_EP8T_MAX_EXPERTS * 3];
    /* Persistent cached backward activations from rematerialized forward (freed on shutdown). */
    bool has_cache;
    RtEp8tBuf c_local_x;
    RtEp8tBuf c_gate;
    RtEp8tBuf c_up;
    RtEp8tBuf c_act;
    /* Selective MoE comm-checkpoint (cache_bwd == 2): saves post-All-to-All recv/ret + routing. */
    bool has_comm_cache;
    RtEp8tBuf c_recv;
    RtEp8tBuf c_ret;
    RtEp8tBuf c_probs;
    RtEp8tBuf c_ids;
    RtEp8tBuf c_wts;
    RtEp8tBuf c_perm;
} RtEp8tPlan;

typedef struct {
    CUmodule mod;
    CUfunction fn_route_fwd;
    CUfunction fn_route_bwd;
    CUfunction fn_aux_loss;
    CUfunction fn_bias_upd;
    CUfunction fn_build_perm;
    CUfunction fn_gather_rows;
    CUfunction fn_copy_spans;
    CUfunction fn_combine_fwd;
    CUfunction fn_combine_bwd;
    CUfunction fn_scatter_dx;
    CUfunction fn_w4_dequant;
    CUfunction fn_w4_quant;
    CUfunction fn_swiglu_fwd;
    CUfunction fn_swiglu_bwd;
    RtEp8tPlan plans[RT_EP8T_MAX_PLANS];
    RtEp8tBuf scr[RT_EP8T_SCR_COUNT];
    CUevent ev_start[RT_EP8T_MAX_EV];
    CUevent ev_end[RT_EP8T_MAX_EV];
    int ev_count;
    double a2a_ms;
    uint64_t a2a_bytes;
    uint64_t a2a_calls;
    const RtState *owner;
    CUcontext ctx;
} RtEp8tState;

static RtEp8tState g_ep8t;

static CUresult rt_ep8t_h2d_async(RtState *st, CUdeviceptr dst, const void *src, size_t n) {
    if (st->cu.cuMemcpyHtoDAsync_v2) return st->cu.cuMemcpyHtoDAsync_v2(dst, src, n, st->cu.stream);
    return st->cu.cuMemcpyHtoD_v2(dst, src, n);
}

static CUresult rt_ep8t_d2h_sync(RtState *st, void *dst, CUdeviceptr src, size_t n) {
    if (st->cu.cuMemcpyDtoHAsync_v2) {
        CUresult r = st->cu.cuMemcpyDtoHAsync_v2(dst, src, n, st->cu.stream);
        if (r != CUDA_SUCCESS) return r;
        return rt_cuda_sync(st);
    }
    CUresult r = rt_cuda_sync(st);
    if (r != CUDA_SUCCESS) return r;
    return st->cu.cuMemcpyDtoH_v2(dst, src, n);
}

static CUresult rt_ep8t_d2d_async(RtState *st, CUdeviceptr dst, CUdeviceptr src, size_t n) {
    if (st->cu.cuMemcpyDtoDAsync_v2) return st->cu.cuMemcpyDtoDAsync_v2(dst, src, n, st->cu.stream);
    if (st->cu.cuMemcpyDtoD_v2) {
        CUresult r = rt_cuda_sync(st);
        if (r != CUDA_SUCCESS) return r;
        return st->cu.cuMemcpyDtoD_v2(dst, src, n);
    }
    return (CUresult)801; /* CUDA_ERROR_NOT_SUPPORTED */
}

static bool rt_ep8t_buf_ensure(RtState *st, RtEp8tBuf *b, size_t need, CUdeviceptr *out) {
    size_t want = need > 16u ? need : 16u;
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
    /* Grow with 25% headroom to prevent reallocation across variable-length MoE routing steps. */
    size_t grow = want + (want >> 2);
    size_t alloc = 0;
    CUdeviceptr p = 0;
    if (!rt_cuda_alloc_dev(st, grow, &p, &alloc)) {
        if (!rt_cuda_alloc_dev(st, want, &p, &alloc)) return false;
    }
    b->ptr = p;
    b->cap = alloc;
    *out = p;
    return true;
}

static void rt_ep8t_buf_free(RtState *st, RtEp8tBuf *b) {
    if (b->ptr && st && st->is_cuda && st->cu.loaded) {
        rt_cuda_free_dev(st, b->ptr, b->cap);
    }
    b->ptr = 0;
    b->cap = 0;
}

static void rt_ep8t_drain_a2a_events(RtState *st) {
    if (g_ep8t.ev_count <= 0) return;
    if (st && st->is_cuda && st->cu.loaded && st->cu.cuEventSynchronize && st->cu.cuEventElapsedTime) {
        (void)st->cu.cuEventSynchronize(g_ep8t.ev_end[g_ep8t.ev_count - 1]);
        for (int i = 0; i < g_ep8t.ev_count; ++i) {
            float ms = 0.0f;
            if (st->cu.cuEventElapsedTime(&ms, g_ep8t.ev_start[i], g_ep8t.ev_end[i]) == CUDA_SUCCESS && ms >= 0.0f) {
                g_ep8t.a2a_ms += (double)ms;
            }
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
    for (int i = 0; i < RT_EP8T_MAX_PLANS; ++i) {
        RtEp8tPlan *pl = &g_ep8t.plans[i];
        if (pl->valid || pl->has_cache || pl->has_comm_cache ||
            pl->c_local_x.ptr || pl->c_gate.ptr || pl->c_up.ptr || pl->c_act.ptr ||
            pl->c_recv.ptr || pl->c_ret.ptr || pl->c_probs.ptr ||
            pl->c_ids.ptr || pl->c_wts.ptr || pl->c_perm.ptr) {
            any = true;
            break;
        }
    }
    if (!any) return;
    if (st && st->is_cuda && st->cu.loaded && !st->poisoned) (void)rt_cuda_sync(st);
    for (int i = 0; i < RT_EP8T_MAX_PLANS; ++i) {
        rt_ep8t_free_plan_cache(st, &g_ep8t.plans[i]);
    }
}

static void rt_ep8t_release_idle_comm_caches(RtState *st) {
    bool any = false;
    for (int i = 0; i < RT_EP8T_MAX_PLANS; ++i) {
        RtEp8tPlan *pl = &g_ep8t.plans[i];
        if (!pl->has_comm_cache && (pl->c_recv.ptr || pl->c_ret.ptr || pl->c_probs.ptr ||
                                    pl->c_ids.ptr || pl->c_wts.ptr || pl->c_perm.ptr)) {
            any = true;
            break;
        }
    }
    if (!any) return;
    if (st && st->is_cuda && st->cu.loaded && !st->poisoned) (void)rt_cuda_sync(st);
    for (int i = 0; i < RT_EP8T_MAX_PLANS; ++i) {
        RtEp8tPlan *pl = &g_ep8t.plans[i];
        if (!pl->has_comm_cache) rt_ep8t_free_plan_comm_cache(st, pl);
    }
}

static void rt_ep8t_shutdown(RtState *st) {
    if (g_ep8t.owner && g_ep8t.owner != st) return;
    bool cap_blocked = st && (st->cu.is_capturing || st->cu.capture_stuck);
    bool cu_ok = st && st->is_cuda && st->cu.loaded && !st->poisoned && !cap_blocked;
    if (cu_ok) {
        rt_ep8t_drain_a2a_events(st);
        if (st->cu.cuEventDestroy_v2) {
            for (int i = 0; i < RT_EP8T_MAX_EV; ++i) {
                if (g_ep8t.ev_start[i]) (void)st->cu.cuEventDestroy_v2(g_ep8t.ev_start[i]);
                if (g_ep8t.ev_end[i]) (void)st->cu.cuEventDestroy_v2(g_ep8t.ev_end[i]);
            }
        }
        for (int i = 0; i < RT_EP8T_SCR_COUNT; ++i) rt_ep8t_buf_free(st, &g_ep8t.scr[i]);
        for (int i = 0; i < RT_EP8T_MAX_PLANS; ++i) {
            rt_ep8t_free_plan_cache(st, &g_ep8t.plans[i]);
            g_ep8t.plans[i].valid = false;
        }
        if (g_ep8t.mod && st->cu.cuModuleUnload) {
            (void)st->cu.cuModuleUnload(g_ep8t.mod);
        }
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
    static const char *const names[14] = {
        "ep8t_route_fwd", "ep8t_route_bwd", "ep8t_aux_loss_calc", "ep8t_auxfree_bias_upd",
        "ep8t_build_perm", "ep8t_gather_rows_bf16", "ep8t_copy_spans_bf16",
        "ep8t_combine_fwd_bf16", "ep8t_combine_bwd_bf16", "ep8t_scatter_dx_bf16",
        "ep8t_w4_dequant_bf16", "ep8t_w4_quant_g128", "ep8t_swiglu_fwd_bf16", "ep8t_swiglu_bwd_bf16"
    };
    CUfunction *fns[14] = {
        &g_ep8t.fn_route_fwd, &g_ep8t.fn_route_bwd, &g_ep8t.fn_aux_loss, &g_ep8t.fn_bias_upd,
        &g_ep8t.fn_build_perm, &g_ep8t.fn_gather_rows, &g_ep8t.fn_copy_spans,
        &g_ep8t.fn_combine_fwd, &g_ep8t.fn_combine_bwd, &g_ep8t.fn_scatter_dx,
        &g_ep8t.fn_w4_dequant, &g_ep8t.fn_w4_quant, &g_ep8t.fn_swiglu_fwd, &g_ep8t.fn_swiglu_bwd
    };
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

static bool rt_ep8t_no_alias(RtSlot *const *outs, int nout, RtSlot *const *ins, int nin) {
    for (int i = 0; i < nout; ++i) {
        if (!outs[i]) continue;
        for (int j = i + 1; j < nout; ++j) {
            if (outs[j] && rt_l3_overlap(outs[i], outs[j])) return false;
        }
        for (int j = 0; j < nin; ++j) {
            if (ins[j] && rt_l3_overlap(outs[i], ins[j])) return false;
        }
    }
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
static bool rt_ep8t_gemm(RtState *st, CUdeviceptr A, cudaDataType_t adt,
                         CUdeviceptr B, cudaDataType_t bdt,
                         CUdeviceptr C, cudaDataType_t cdt,
                         int M, int N, int K, bool ta, bool tb,
                         float alpha, float beta, char *errcode, char *errbuf, size_t errsz) {
    if (M <= 0 || N <= 0 || K <= 0) return true;
    if (!st->cublas.loaded || !st->cublas.cublasGemmEx) {
        RT_EP8T_ERR("ERR_UNSUPPORTED", "EP8T requires cuBLAS cublasGemmEx");
        return false;
    }
    cublasOperation_t opB = tb ? CUBLAS_OP_T : CUBLAS_OP_N;
    cublasOperation_t opA = ta ? CUBLAS_OP_T : CUBLAS_OP_N;
    int ldb = tb ? K : N;
    int lda = ta ? M : K;
    int ldc = N;
    bool entered = rt_cublas_math16_enter(st);
    cublasStatus_t cs = rt_cublas_math16_leave(st, entered, st->cublas.cublasGemmEx(
        st->cublas.handle, opB, opA, N, M, K,
        &alpha,
        (const void *)(uintptr_t)B, bdt, ldb,
        (const void *)(uintptr_t)A, adt, lda,
        &beta,
        (void *)(uintptr_t)C, cdt, ldc,
        CUBLAS_COMPUTE_32F, CUBLAS_GEMM_DEFAULT_TENSOR_OP));
    if (cs != CUBLAS_STATUS_SUCCESS) {
        RT_EP8T_ERR("ERR_CUDA", "EP8T cublasGemmEx failed: %d (M=%d N=%d K=%d)", (int)cs, M, N, K);
        return false;
    }
    return true;
}

/* Row-major batched C_b[M, N] = alpha * opA(A_b)[M, K] @ opB(B_b)[K, N] + beta * C_b[M, N]. */
static bool rt_ep8t_gemm_batched(RtState *st, CUdeviceptr A, cudaDataType_t adt, long long strideA,
                                 CUdeviceptr B, cudaDataType_t bdt, long long strideB,
                                 CUdeviceptr C, cudaDataType_t cdt, long long strideC,
                                 int M, int N, int K, int batch_count, bool ta, bool tb,
                                 float alpha, float beta, char *errcode, char *errbuf, size_t errsz) {
    if (M <= 0 || N <= 0 || K <= 0 || batch_count <= 0) return true;
    if (!st->cublas.loaded || !st->cublas.cublasGemmStridedBatchedEx) {
        RT_EP8T_ERR("ERR_UNSUPPORTED", "EP8T requires cuBLAS cublasGemmStridedBatchedEx");
        return false;
    }
    cublasOperation_t opB = tb ? CUBLAS_OP_T : CUBLAS_OP_N;
    cublasOperation_t opA = ta ? CUBLAS_OP_T : CUBLAS_OP_N;
    int ldb = tb ? K : N;
    int lda = ta ? M : K;
    int ldc = N;
    bool entered = rt_cublas_math16_enter(st);
    cublasStatus_t cs = rt_cublas_math16_leave(st, entered, st->cublas.cublasGemmStridedBatchedEx(
        st->cublas.handle, opB, opA, N, M, K,
        &alpha,
        (const void *)(uintptr_t)B, bdt, ldb, strideB,
        (const void *)(uintptr_t)A, adt, lda, strideA,
        &beta,
        (void *)(uintptr_t)C, cdt, ldc, strideC,
        batch_count, CUBLAS_COMPUTE_32F, CUBLAS_GEMM_DEFAULT_TENSOR_OP));
    if (cs != CUBLAS_STATUS_SUCCESS) {
        RT_EP8T_ERR("ERR_CUDA", "EP8T cublasGemmStridedBatchedEx failed: %d (B=%d M=%d N=%d K=%d)",
                    (int)cs, batch_count, M, N, K);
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
    int W = pg ? pg->world_size : 1;
    int r = pg ? pg->rank : 0;
    size_t row_bytes = (size_t)D * sizeof(uint16_t);
    CUstream stream = st->cu.stream;

    uint64_t xfer_bytes = 0;
    for (int p = 0; p < W; ++p) {
        if (p != r) xfer_bytes += (uint64_t)(uint32_t)send_cnt[p] * (uint64_t)row_bytes;
    }

    int ev_idx = -1;
    if (W > 1 && st->cu.cuEventCreate && st->cu.cuEventRecord && st->cu.cuEventElapsedTime) {
        if (g_ep8t.ev_count >= RT_EP8T_MAX_EV) rt_ep8t_drain_a2a_events(st);
        ev_idx = g_ep8t.ev_count;
        if (!g_ep8t.ev_start[ev_idx] && st->cu.cuEventCreate(&g_ep8t.ev_start[ev_idx], 0u) != CUDA_SUCCESS) ev_idx = -1;
        if (ev_idx >= 0 && !g_ep8t.ev_end[ev_idx] && st->cu.cuEventCreate(&g_ep8t.ev_end[ev_idx], 0u) != CUDA_SUCCESS) ev_idx = -1;
        if (ev_idx >= 0) (void)st->cu.cuEventRecord(g_ep8t.ev_start[ev_idx], stream);
    }

    /* Local self-chunk copy on the session stream. */
    if (send_cnt[r] > 0) {
        size_t nbytes = (size_t)send_cnt[r] * row_bytes;
        CUdeviceptr s = send_ptr + (size_t)send_off[r] * row_bytes;
        CUdeviceptr d = recv_ptr + (size_t)recv_off[r] * row_bytes;
        if (rt_ep8t_d2d_async(st, d, s, nbytes) != CUDA_SUCCESS) {
            RT_EP8T_ERR("ERR_CUDA", "EP8T alltoallv self copy failed");
            return false;
        }
    }

    if (W > 1) {
        rt_nccl_p2p_resolve(st);
        if (!pg->is_nccl || !pg->nccl_comm || !g_nccl_p2p.p2p_ok) {
            RT_EP8T_ERR("ERR_UNSUPPORTED", "EP8T alltoallv requires live NCCL P2P communicator");
            return false;
        }
        rt_nccl_mark_launch(st);
        bool ok = (g_nccl_p2p.ncclGroupStart() == ncclSuccess);
        if (ok) {
            for (int k = 1; k < W; ++k) {
                int to = (r + k) % W;
                int from = (r - k + W) % W;
                if (send_cnt[to] > 0) {
                    size_t sc = (size_t)send_cnt[to] * (size_t)D;
                    const void *sp = (const void *)(uintptr_t)(send_ptr + (size_t)send_off[to] * row_bytes);
                    if (g_nccl_p2p.ncclSend(sp, sc, ncclBfloat16, to, pg->nccl_comm, stream) != ncclSuccess) ok = false;
                }
                if (recv_cnt[from] > 0) {
                    size_t rc = (size_t)recv_cnt[from] * (size_t)D;
                    void *rp = (void *)(uintptr_t)(recv_ptr + (size_t)recv_off[from] * row_bytes);
                    if (g_nccl_p2p.ncclRecv(rp, rc, ncclBfloat16, from, pg->nccl_comm, stream) != ncclSuccess) ok = false;
                }
            }
            if (g_nccl_p2p.ncclGroupEnd() != ncclSuccess) ok = false;
        }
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

static bool rt_ep8t_dequant_expert(RtState *st, CUdeviceptr codes, CUdeviceptr scales,
                                   CUdeviceptr out_bf16, int N, int K,
                                   char *errcode, char *errbuf, size_t errsz) {
    uint32_t uN = (uint32_t)N, uK = (uint32_t)K;
    uint64_t words = (uint64_t)uN * (uint64_t)(uK >> 3);
    unsigned gx = (unsigned)((words + 255u) / 256u);
    if (gx > 65535u) gx = 65535u;
    void *params[] = {&codes, &scales, &out_bf16, &uN, &uK};
    return rt_ep8t_launch(st, g_ep8t.fn_w4_dequant, gx, 1u, 256u, params, errcode, errbuf, errsz);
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
    RtSlot *gc, *gs, *uc, *us, *dc, *ds;
    if (!f || !rt_parse_int(a[1], &layer_idx) || !rt_parse_int(a[2], &e_start) ||
        !rt_parse_int(a[3], &E_local) || !rt_parse_int(a[4], &I) || !rt_parse_int(a[5], &D) ||
        layer_idx < 0 || e_start < 0 || e_start > 1000000 || E_local < 1 || E_local > RT_EP8T_MAX_EXPERTS ||
        I < 128 || (I & 127) || D < 128 || (D & 127) ||
        !rt_l3_slot(st, a[6], false, &gc) || !rt_l3_slot(st, a[7], false, &gs) ||
        !rt_l3_slot(st, a[8], false, &uc) || !rt_l3_slot(st, a[9], false, &us) ||
        !rt_l3_slot(st, a[10], false, &dc) || !rt_l3_slot(st, a[11], false, &ds)) {
        RT_EP8T_ERR("ERR_INVALID_ARG",
                    "EP8T_LOAD_MOE_SHARD_W4 expects fid layer e_start E_local I(%%128) D(%%128) gc gs uc us dc ds");
        return -1;
    }
    uint64_t g_cw = 0, g_sc = 0, d_cw = 0, d_sc = 0, tot_gcw = 0, tot_gsc = 0, tot_dcw = 0, tot_dsc = 0;
    if (__builtin_mul_overflow((uint64_t)(uint32_t)I, (uint64_t)(uint32_t)(D >> 3), &g_cw) ||
        __builtin_mul_overflow((uint64_t)(uint32_t)I, (uint64_t)(uint32_t)(D >> 7), &g_sc) ||
        __builtin_mul_overflow((uint64_t)(uint32_t)D, (uint64_t)(uint32_t)(I >> 3), &d_cw) ||
        __builtin_mul_overflow((uint64_t)(uint32_t)D, (uint64_t)(uint32_t)(I >> 7), &d_sc) ||
        __builtin_mul_overflow((uint64_t)(uint32_t)E_local, g_cw, &tot_gcw) ||
        __builtin_mul_overflow((uint64_t)(uint32_t)E_local, g_sc, &tot_gsc) ||
        __builtin_mul_overflow((uint64_t)(uint32_t)E_local, d_cw, &tot_dcw) ||
        __builtin_mul_overflow((uint64_t)(uint32_t)E_local, d_sc, &tot_dsc)) {
        RT_EP8T_ERR("ERR_INVALID_ARG", "EP8T_LOAD_MOE_SHARD_W4: size overflow");
        return -1;
    }
    RtSlot *load_outs[6] = {gc, gs, uc, us, dc, ds};
    if (!rt_l3_fits(gc, DT_U32, tot_gcw) || !rt_l3_fits(gs, DT_F32, tot_gsc) ||
        !rt_l3_fits(uc, DT_U32, tot_gcw) || !rt_l3_fits(us, DT_F32, tot_gsc) ||
        !rt_l3_fits(dc, DT_U32, tot_dcw) || !rt_l3_fits(ds, DT_F32, tot_dsc) ||
        !rt_ep8t_no_alias(load_outs, 6, NULL, 0)) {
        RT_EP8T_ERR("ERR_INVALID_ARG", "EP8T_LOAD_MOE_SHARD_W4: dtype/shape/aliasing mismatch");
        return -1;
    }
    if (!rt_st_ensure_module(st, s, errcode, errbuf, errsz)) return -1;

    uint64_t max_raw_bytes = 0;
    if (__builtin_mul_overflow((uint64_t)(uint32_t)I, (uint64_t)(uint32_t)D, &max_raw_bytes) ||
        __builtin_mul_overflow(max_raw_bytes, 4u, &max_raw_bytes)) {
        RT_EP8T_ERR("ERR_INVALID_ARG", "EP8T_LOAD_MOE_SHARD_W4: staging size overflow");
        return -1;
    }
    CUdeviceptr raw = 0, err = 0;
    size_t raw_alloc = 0, err_alloc = 0;
    bool ok = rt_cuda_alloc_dev(st, (size_t)max_raw_bytes, &raw, &raw_alloc) &&
              rt_cuda_alloc_dev(st, 4, &err, &err_alloc);
    if (!ok) RT_EP8T_ERR("ERR_OOM", "EP8T_LOAD_MOE_SHARD_W4: temp allocation failed");
    if (ok && st->cu.cuMemsetD32Async(err, 0u, 1, st->cu.stream) != CUDA_SUCCESS) {
        RT_EP8T_ERR("ERR_CUDA", "EP8T_LOAD_MOE_SHARD_W4: cuMemsetD32Async failed");
        ok = false;
    }

    uint32_t uI = (uint32_t)I, uD = (uint32_t)D, g32 = 128u, roff0 = 0u;
    char name_g[160], name_u[160], name_d[160];
    for (int le = 0; ok && le < E_local; ++le) {
        int e = e_start + le;
        snprintf(name_g, sizeof(name_g), "model.layers.%d.mlp.experts.%d.gate_proj.weight", layer_idx, e);
        snprintf(name_u, sizeof(name_u), "model.layers.%d.mlp.experts.%d.up_proj.weight", layer_idx, e);
        snprintf(name_d, sizeof(name_d), "model.layers.%d.mlp.experts.%d.down_proj.weight", layer_idx, e);
        int ig = rt_st_lookup(f, name_g), iu = rt_st_lookup(f, name_u), id = rt_st_lookup(f, name_d);
        if (ig < 0 || iu < 0 || id < 0) {
            RT_EP8T_ERR("ERR_NOT_FOUND", "EP8T_LOAD_MOE_SHARD_W4: missing expert %d in layer %d", e, layer_idx);
            ok = false;
            break;
        }
        const RtStTensor *tg = &f->tensors[ig], *tu = &f->tensors[iu], *td = &f->tensors[id];
        int sg_dt = rt_st_dtypes[tg->dtype].rt >= 0 ? rt_st_float_code((RtDtype)rt_st_dtypes[tg->dtype].rt) : -1;
        int su_dt = rt_st_dtypes[tu->dtype].rt >= 0 ? rt_st_float_code((RtDtype)rt_st_dtypes[tu->dtype].rt) : -1;
        int sd_dt = rt_st_dtypes[td->dtype].rt >= 0 ? rt_st_float_code((RtDtype)rt_st_dtypes[td->dtype].rt) : -1;
        if (tg->rank != 2 || tu->rank != 2 || td->rank != 2 || sg_dt < 0 || su_dt < 0 || sd_dt < 0 ||
            tg->shape[0] != uI || tg->shape[1] != uD || tu->shape[0] != uI || tu->shape[1] != uD ||
            td->shape[0] != uD || td->shape[1] != uI) {
            RT_EP8T_ERR("ERR_INVALID_ARG", "EP8T_LOAD_MOE_SHARD_W4: bad shape/dtype for expert %d", e);
            ok = false;
            break;
        }
        CUdeviceptr dst_gc = gc->dev_ptr + (uint64_t)(uint32_t)le * g_cw * 4u;
        CUdeviceptr dst_gs = gs->dev_ptr + (uint64_t)(uint32_t)le * g_sc * 4u;
        CUdeviceptr dst_uc = uc->dev_ptr + (uint64_t)(uint32_t)le * g_cw * 4u;
        CUdeviceptr dst_us = us->dev_ptr + (uint64_t)(uint32_t)le * g_sc * 4u;
        CUdeviceptr dst_dc = dc->dev_ptr + (uint64_t)(uint32_t)le * d_cw * 4u;
        CUdeviceptr dst_ds = ds->dev_ptr + (uint64_t)(uint32_t)le * d_sc * 4u;

        const RtStShard *shg = &f->shards[tg->shard];
        ok = rt_st_upload(st, s, shg, shg->data_off + tg->begin, tg->end - tg->begin, raw, NULL, errcode, errbuf, errsz);
        if (ok) {
            void *qp[] = {&raw, &sg_dt, &dst_gc, &dst_gs, &uI, &uD, &g32, &roff0, &err};
            ok = rt_st_launch(st, s->fn_quant, (uint64_t)uI * (uD / g32) * 32u, qp, errcode, errbuf, errsz) > 0;
        }
        const RtStShard *shu = &f->shards[tu->shard];
        if (ok) ok = rt_st_upload(st, s, shu, shu->data_off + tu->begin, tu->end - tu->begin, raw, NULL, errcode, errbuf, errsz);
        if (ok) {
            void *qp[] = {&raw, &su_dt, &dst_uc, &dst_us, &uI, &uD, &g32, &roff0, &err};
            ok = rt_st_launch(st, s->fn_quant, (uint64_t)uI * (uD / g32) * 32u, qp, errcode, errbuf, errsz) > 0;
        }
        const RtStShard *shd = &f->shards[td->shard];
        if (ok) ok = rt_st_upload(st, s, shd, shd->data_off + td->begin, td->end - td->begin, raw, NULL, errcode, errbuf, errsz);
        if (ok) {
            void *qp[] = {&raw, &sd_dt, &dst_dc, &dst_ds, &uD, &uI, &g32, &roff0, &err};
            ok = rt_st_launch(st, s->fn_quant, (uint64_t)uD * (uI / g32) * 32u, qp, errcode, errbuf, errsz) > 0;
        }
    }
    uint32_t flag = 0;
    if (ok) {
        bool cp = st->cu.cuMemcpyDtoHAsync_v2 && st->cu.cuMemcpyDtoHAsync_v2(&flag, err, 4, st->cu.stream) == CUDA_SUCCESS;
        CUresult sr = cp ? rt_cuda_sync(st) : CUDA_SUCCESS;
        if (!cp || sr != CUDA_SUCCESS) {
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
    RtSlot *src, *codes, *scales;
    int N = 0, K = 0;
    if (!rt_parse_int(a[3], &N) || !rt_parse_int(a[4], &K) ||
        N < 1 || K < 128 || (K & 127) ||
        !rt_l3_slot(st, a[0], false, &src) || !rt_l3_slot(st, a[1], false, &codes) || !rt_l3_slot(st, a[2], false, &scales)) {
        RT_EP8T_ERR("ERR_INVALID_ARG", "EP8T_W4_QUANT_SYNTH expects w_src codes_u32 scales_f32 N K(%%128)");
        return -1;
    }
    uint64_t ne = 0, cw = 0, sc = 0;
    if (__builtin_mul_overflow((uint64_t)(uint32_t)N, (uint64_t)(uint32_t)K, &ne) ||
        __builtin_mul_overflow((uint64_t)(uint32_t)N, (uint64_t)(uint32_t)(K >> 3), &cw) ||
        __builtin_mul_overflow((uint64_t)(uint32_t)N, (uint64_t)(uint32_t)(K >> 7), &sc)) {
        RT_EP8T_ERR("ERR_INVALID_ARG", "EP8T_W4_QUANT_SYNTH: overflow");
        return -1;
    }
    if ((src->dtype != DT_BF16 && src->dtype != DT_F32) || (uint64_t)src->numel < ne ||
        !rt_l3_fits(codes, DT_U32, cw) || !rt_l3_fits(scales, DT_F32, sc) ||
        rt_l3_overlap(codes, scales) || rt_l3_overlap(codes, src) || rt_l3_overlap(scales, src)) {
        RT_EP8T_ERR("ERR_INVALID_ARG", "EP8T_W4_QUANT_SYNTH: dtype/shape/aliasing mismatch");
        return -1;
    }
    if (!rt_ep8t_ensure_module(st, errcode, errbuf, errsz)) return -1;
    CUdeviceptr ps = src->dev_ptr, pc = codes->dev_ptr, psc = scales->dev_ptr;
    uint32_t is_bf16 = (src->dtype == DT_BF16) ? 1u : 0u;
    uint32_t uN = (uint32_t)N, uK = (uint32_t)K;
    uint64_t warps = sc;
    uint64_t gx64 = (warps + 7ULL) / 8ULL;
    if (gx64 > 0x7FFFFFFFULL) {
        RT_EP8T_ERR("ERR_INVALID_ARG", "EP8T_W4_QUANT_SYNTH: grid overflow");
        return -1;
    }
    unsigned gx = (unsigned)gx64;
    void *params[] = {&ps, &is_bf16, &pc, &psc, &uN, &uK};
    return rt_ep8t_launch(st, g_ep8t.fn_w4_quant, gx, 1u, 256u, params, errcode, errbuf, errsz) ? 1 : -1;
}

/* -------------------------------------------------------------------------
 * RPC 3: EP8T_AUXFREE_BIAS_UPD counts_i32 bias_f32 E gamma max_abs
 * ------------------------------------------------------------------------- */
static int rt_ep8t_auxfree_bias_upd(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *cnt, *bias;
    int E = 0;
    double gamma_d = 0.0, max_abs_d = 0.0;
    if (!rt_parse_int(a[2], &E) || !rt_ep8t_parse_f64(a[3], &gamma_d) || !rt_ep8t_parse_f64(a[4], &max_abs_d) ||
        E < 1 || E > RT_EP8T_MAX_EXPERTS || gamma_d < 0.0 || max_abs_d <= 0.0 ||
        !rt_l3_slot(st, a[0], false, &cnt) || !rt_l3_slot(st, a[1], false, &bias)) {
        RT_EP8T_ERR("ERR_INVALID_ARG", "EP8T_AUXFREE_BIAS_UPD expects counts_i32 bias_f32 E(1..256) gamma(>=0) max_abs(>0)");
        return -1;
    }
    if ((cnt->dtype != DT_I32 && cnt->dtype != DT_U32) || (uint64_t)cnt->numel < (uint64_t)(uint32_t)E ||
        !rt_l3_fits(bias, DT_F32, (uint64_t)(uint32_t)E) || rt_l3_overlap(cnt, bias)) {
        RT_EP8T_ERR("ERR_INVALID_ARG", "EP8T_AUXFREE_BIAS_UPD: dtype/shape/aliasing mismatch");
        return -1;
    }
    if (!rt_ep8t_ensure_module(st, errcode, errbuf, errsz)) return -1;
    CUdeviceptr pc = cnt->dev_ptr, pb = bias->dev_ptr;
    uint32_t uE = (uint32_t)E;
    float gamma = (float)gamma_d, max_abs = (float)max_abs_d;
    void *params[] = {&pc, &pb, &uE, &gamma, &max_abs};
    return rt_ep8t_launch(st, g_ep8t.fn_bias_upd, 1u, 1u, 256u, params, errcode, errbuf, errsz) ? 1 : -1;
}

/* -------------------------------------------------------------------------
 * Shared geometry check for EP8T_MOE_EP_FWD & EP8T_MOE_EP_BWD
 * ------------------------------------------------------------------------- */
static bool rt_ep8t_check_dims(int W, int T, int D, int I, int E, int K, int R,
                               double lora_alpha, int norm_topk, double aux_alpha,
                               char *errcode, char *errbuf, size_t errsz) {
    if (W < 1 || W > RT_EP8T_MAX_WORLD || T < 1 || T > (1 << 18) ||
        D < 128 || D > 65536 || (D & 127) || I < 128 || I > 65536 || (I & 127) ||
        E < 1 || E > RT_EP8T_MAX_EXPERTS || (E % W) != 0 ||
        K < 1 || K > 16 || K > E || R < 0 || R > 256 ||
        (norm_topk != 0 && norm_topk != 1) || aux_alpha < 0.0 ||
        !isfinite(lora_alpha) || !isfinite(aux_alpha)) {
        RT_EP8T_ERR("ERR_INVALID_ARG", "EP8T_MOE: invalid dims/hyperparams (W=%d T=%d D=%d I=%d E=%d K=%d R=%d)",
                    W, T, D, I, E, K, R);
        return false;
    }
    uint64_t tmp = 0;
    if (__builtin_mul_overflow((uint64_t)(uint32_t)T, (uint64_t)(uint32_t)K, &tmp) ||
        __builtin_mul_overflow(tmp, (uint64_t)(uint32_t)W, &tmp) ||
        __builtin_mul_overflow(tmp, (uint64_t)(uint32_t)(D > I ? D : I), &tmp) ||
        __builtin_mul_overflow(tmp, 2u, &tmp) || tmp > (uint64_t)RT_MAX_SLOT_BYTES) {
        RT_EP8T_ERR("ERR_INVALID_ARG", "EP8T_MOE: tensor byte size overflow");
        return false;
    }
    return true;
}

/* Shared local expert forward: copy_spans(d_recv -> d_lx) + Gate + Up + SwiGLU -> d_act. */
static bool rt_ep8t_local_gate_up_swiglu(RtState *st, const RtEp8tPlan *pl,
                                         CUdeviceptr d_recv_in, CUdeviceptr d_spans,
                                         const RtSlot *gc, const RtSlot *gs,
                                         const RtSlot *uc, const RtSlot *us,
                                         const RtSlot *ga16, const RtSlot *gb16,
                                         const RtSlot *ua16, const RtSlot *ub16,
                                         CUdeviceptr d_lx, CUdeviceptr d_gate,
                                         CUdeviceptr d_up, CUdeviceptr d_act,
                                         CUdeviceptr d_wtmp, CUdeviceptr d_htmp,
                                         int R, float lalpha,
                                         char *errcode, char *errbuf, size_t errsz) {
    int E_local = pl->E_local, D = pl->D, I = pl->I, nr_tot = pl->total_recv;
    bool use_batched = pl->batched;
    int c_max = pl->c_max;
    int local_rows = use_batched ? (E_local * c_max) : nr_tot;
    size_t local_d_bytes = local_rows > 0 ? (size_t)local_rows * (size_t)D * sizeof(uint16_t) : 16u;
    uint32_t ns = pl->n_spans;
    uint64_t g_cw = (uint64_t)(uint32_t)I * (uint64_t)(uint32_t)(D >> 3);
    uint64_t g_sc = (uint64_t)(uint32_t)I * (uint64_t)(uint32_t)(D >> 7);
    bool use_lora = (R > 0 && lalpha != 0.0f);

    if (use_batched && local_rows > 0) {
        if (st->cu.cuMemsetD32Async(d_lx, 0u, local_d_bytes / 4u, st->cu.stream) != CUDA_SUCCESS) {
            RT_EP8T_ERR("ERR_CUDA", "EP8T: zero padded local_x failed");
            return false;
        }
    }
    if (ns > 0) {
        uint32_t uD = (uint32_t)D, rev0 = 0u;
        void *cp[] = {&d_recv_in, &d_lx, &d_spans, &ns, &uD, &rev0};
        if (!rt_ep8t_launch(st, g_ep8t.fn_copy_spans, ns, 1u, 256u, cp, errcode, errbuf, errsz)) return false;
    }
    if (use_batched) {
        long long s_x = (long long)c_max * (long long)D;
        long long s_g = (long long)c_max * (long long)I;
        long long s_h = (long long)c_max * (long long)R;
        long long s_w = (long long)I * (long long)D;
        long long s_rd = (long long)R * (long long)D;
        long long s_ri = (long long)R * (long long)I;
        if (!rt_ep8t_dequant_expert(st, gc->dev_ptr, gs->dev_ptr, d_wtmp, E_local * I, D, errcode, errbuf, errsz) ||
            !rt_ep8t_gemm_batched(st, d_lx, CUDA_R_16BF, s_x, d_wtmp, CUDA_R_16BF, s_w,
                                  d_gate, CUDA_R_16BF, s_g, c_max, I, D, E_local, false, true,
                                  1.0f, 0.0f, errcode, errbuf, errsz)) return false;
        if (use_lora) {
            if (!rt_ep8t_gemm_batched(st, d_lx, CUDA_R_16BF, s_x, ga16->dev_ptr, CUDA_R_16BF, s_rd,
                                      d_htmp, CUDA_R_16BF, s_h, c_max, R, D, E_local, false, true,
                                      1.0f, 0.0f, errcode, errbuf, errsz) ||
                !rt_ep8t_gemm_batched(st, d_htmp, CUDA_R_16BF, s_h, gb16->dev_ptr, CUDA_R_16BF, s_ri,
                                      d_gate, CUDA_R_16BF, s_g, c_max, I, R, E_local, false, true,
                                      lalpha, 1.0f, errcode, errbuf, errsz)) return false;
        }
        if (!rt_ep8t_dequant_expert(st, uc->dev_ptr, us->dev_ptr, d_wtmp, E_local * I, D, errcode, errbuf, errsz) ||
            !rt_ep8t_gemm_batched(st, d_lx, CUDA_R_16BF, s_x, d_wtmp, CUDA_R_16BF, s_w,
                                  d_up, CUDA_R_16BF, s_g, c_max, I, D, E_local, false, true,
                                  1.0f, 0.0f, errcode, errbuf, errsz)) return false;
        if (use_lora) {
            if (!rt_ep8t_gemm_batched(st, d_lx, CUDA_R_16BF, s_x, ua16->dev_ptr, CUDA_R_16BF, s_rd,
                                      d_htmp, CUDA_R_16BF, s_h, c_max, R, D, E_local, false, true,
                                      1.0f, 0.0f, errcode, errbuf, errsz) ||
                !rt_ep8t_gemm_batched(st, d_htmp, CUDA_R_16BF, s_h, ub16->dev_ptr, CUDA_R_16BF, s_ri,
                                      d_up, CUDA_R_16BF, s_g, c_max, I, R, E_local, false, true,
                                      lalpha, 1.0f, errcode, errbuf, errsz)) return false;
        }
        uint64_t n_act = (uint64_t)(uint32_t)local_rows * (uint64_t)(uint32_t)I;
        unsigned gx = (unsigned)((n_act + 255u) / 256u);
        if (gx > 65535u) gx = 65535u;
        void *sp[] = {&d_gate, &d_up, &d_act, &n_act};
        if (!rt_ep8t_launch(st, g_ep8t.fn_swiglu_fwd, gx, 1u, 256u, sp, errcode, errbuf, errsz)) return false;
    } else {
        for (int le = 0; le < E_local; ++le) {
            int r0 = pl->exp_offs[le];
            int me = pl->exp_offs[le + 1] - r0;
            if (me <= 0) continue;
            CUdeviceptr xe = d_lx + (size_t)r0 * (size_t)D * 2u;
            CUdeviceptr ge = d_gate + (size_t)r0 * (size_t)I * 2u;
            CUdeviceptr ue = d_up + (size_t)r0 * (size_t)I * 2u;
            if (!rt_ep8t_dequant_expert(st, gc->dev_ptr + (uint64_t)(uint32_t)le * g_cw * 4u,
                                        gs->dev_ptr + (uint64_t)(uint32_t)le * g_sc * 4u, d_wtmp, I, D, errcode, errbuf, errsz) ||
                !rt_ep8t_gemm(st, xe, CUDA_R_16BF, d_wtmp, CUDA_R_16BF, ge, CUDA_R_16BF,
                              me, I, D, false, true, 1.0f, 0.0f, errcode, errbuf, errsz)) return false;
            if (use_lora) {
                CUdeviceptr a_e = ga16->dev_ptr + (size_t)le * (size_t)R * (size_t)D * 2u;
                CUdeviceptr b_e = gb16->dev_ptr + (size_t)le * (size_t)I * (size_t)R * 2u;
                if (!rt_ep8t_gemm(st, xe, CUDA_R_16BF, a_e, CUDA_R_16BF, d_htmp, CUDA_R_16BF,
                                  me, R, D, false, true, 1.0f, 0.0f, errcode, errbuf, errsz) ||
                    !rt_ep8t_gemm(st, d_htmp, CUDA_R_16BF, b_e, CUDA_R_16BF, ge, CUDA_R_16BF,
                                  me, I, R, false, true, lalpha, 1.0f, errcode, errbuf, errsz)) return false;
            }
            if (!rt_ep8t_dequant_expert(st, uc->dev_ptr + (uint64_t)(uint32_t)le * g_cw * 4u,
                                        us->dev_ptr + (uint64_t)(uint32_t)le * g_sc * 4u, d_wtmp, I, D, errcode, errbuf, errsz) ||
                !rt_ep8t_gemm(st, xe, CUDA_R_16BF, d_wtmp, CUDA_R_16BF, ue, CUDA_R_16BF,
                              me, I, D, false, true, 1.0f, 0.0f, errcode, errbuf, errsz)) return false;
            if (use_lora) {
                CUdeviceptr a_e = ua16->dev_ptr + (size_t)le * (size_t)R * (size_t)D * 2u;
                CUdeviceptr b_e = ub16->dev_ptr + (size_t)le * (size_t)I * (size_t)R * 2u;
                if (!rt_ep8t_gemm(st, xe, CUDA_R_16BF, a_e, CUDA_R_16BF, d_htmp, CUDA_R_16BF,
                                  me, R, D, false, true, 1.0f, 0.0f, errcode, errbuf, errsz) ||
                    !rt_ep8t_gemm(st, d_htmp, CUDA_R_16BF, b_e, CUDA_R_16BF, ue, CUDA_R_16BF,
                                  me, I, R, false, true, lalpha, 1.0f, errcode, errbuf, errsz)) return false;
            }
        }
        if (nr_tot > 0) {
            uint64_t n_act = (uint64_t)(uint32_t)nr_tot * (uint64_t)(uint32_t)I;
            unsigned gx = (unsigned)((n_act + 255u) / 256u);
            if (gx > 65535u) gx = 65535u;
            void *sp[] = {&d_gate, &d_up, &d_act, &n_act};
            if (!rt_ep8t_launch(st, g_ep8t.fn_swiglu_fwd, gx, 1u, 256u, sp, errcode, errbuf, errsz)) return false;
        }
    }
    return true;
}

/* -------------------------------------------------------------------------
 * RPC 4: EP8T_MOE_EP_FWD (37 args)
 * ------------------------------------------------------------------------- */
static int rt_ep8t_moe_ep_fwd(RtState *st, char **a, char *payload, size_t psz,
                              char *errcode, char *errbuf, size_t errsz) {
    if (st->cu.is_capturing) {
        RT_EP8T_ERR("ERR_INVALID_ARG", "EP8T_MOE_EP_FWD is not allowed during CUDA Graph capture");
        return -1;
    }
    int pg_id = -1, plan_slot = 0, cache_bwd = 0;
    int64_t seq = 0;
    int T = 0, D = 0, I = 0, E = 0, K = 0, R = 0, norm_topk = 1;
    double lora_alpha_d = 0.0, aux_alpha_d = 0.0;
    if (!rt_parse_int(a[0], &pg_id) || !rt_parse_i64(a[1], &seq) ||
        !rt_parse_int(a[2], &plan_slot) || !rt_parse_int(a[3], &cache_bwd) ||
        plan_slot < 0 || plan_slot >= RT_EP8T_MAX_PLANS || (cache_bwd < 0 || cache_bwd > 2) ||
        !rt_parse_int(a[28], &T) || !rt_parse_int(a[29], &D) || !rt_parse_int(a[30], &I) ||
        !rt_parse_int(a[31], &E) || !rt_parse_int(a[32], &K) || !rt_parse_int(a[33], &R) ||
        !rt_ep8t_parse_f64(a[34], &lora_alpha_d) || !rt_parse_int(a[35], &norm_topk) ||
        !rt_ep8t_parse_f64(a[36], &aux_alpha_d)) {
        RT_EP8T_ERR("ERR_PARSE", "EP8T_MOE_EP_FWD: bad scalar arguments");
        return -1;
    }
    RtDistGroup *pg = NULL;
    if (pg_id >= 0) {
        pg = rt_dist_get_group(pg_id, errcode, errbuf, errsz);
        if (!pg) return -1;
    }
    int W = pg ? pg->world_size : 1;
    int rank = pg ? pg->rank : 0;
    if (!rt_ep8t_check_dims(W, T, D, I, E, K, R, lora_alpha_d, norm_topk, aux_alpha_d, errcode, errbuf, errsz))
        return -1;
    int E_local = E / W;

    RtSlot *x_in, *w_rtr, *bias_h, *gc, *gs, *uc, *us, *dc, *ds;
    RtSlot *ga16, *gb16, *ua16, *ub16, *da16, *db16;
    RtSlot *ws_probs, *ws_ids, *ws_wts, *ws_perm, *ws_inv, *ws_ret, *out_y, *aux_out, *gcnt_out;
    if (!rt_l3_slot(st, a[4], false, &x_in) || !rt_l3_slot(st, a[5], false, &w_rtr) ||
        !rt_l3_slot(st, a[6], true, &bias_h) ||
        !rt_l3_slot(st, a[7], false, &gc) || !rt_l3_slot(st, a[8], false, &gs) ||
        !rt_l3_slot(st, a[9], false, &uc) || !rt_l3_slot(st, a[10], false, &us) ||
        !rt_l3_slot(st, a[11], false, &dc) || !rt_l3_slot(st, a[12], false, &ds) ||
        !rt_l3_slot(st, a[13], R == 0, &ga16) || !rt_l3_slot(st, a[14], R == 0, &gb16) ||
        !rt_l3_slot(st, a[15], R == 0, &ua16) || !rt_l3_slot(st, a[16], R == 0, &ub16) ||
        !rt_l3_slot(st, a[17], R == 0, &da16) || !rt_l3_slot(st, a[18], R == 0, &db16) ||
        !rt_l3_slot(st, a[19], false, &ws_probs) || !rt_l3_slot(st, a[20], false, &ws_ids) ||
        !rt_l3_slot(st, a[21], false, &ws_wts) || !rt_l3_slot(st, a[22], false, &ws_perm) ||
        !rt_l3_slot(st, a[23], false, &ws_inv) || !rt_l3_slot(st, a[24], false, &ws_ret) ||
        !rt_l3_slot(st, a[25], false, &out_y) || !rt_l3_slot(st, a[26], true, &aux_out) ||
        !rt_l3_slot(st, a[27], true, &gcnt_out)) {
        RT_EP8T_ERR("ERR_STALE_HANDLE", "EP8T_MOE_EP_FWD: invalid handle");
        return -1;
    }
    uint64_t tk = (uint64_t)(uint32_t)T * (uint64_t)(uint32_t)K;
    uint64_t g_cw = (uint64_t)(uint32_t)I * (uint64_t)(uint32_t)(D >> 3);
    uint64_t g_sc = (uint64_t)(uint32_t)I * (uint64_t)(uint32_t)(D >> 7);
    uint64_t d_cw = (uint64_t)(uint32_t)D * (uint64_t)(uint32_t)(I >> 3);
    uint64_t d_sc = (uint64_t)(uint32_t)D * (uint64_t)(uint32_t)(I >> 7);
    RtSlot *fwd_outs[9] = {ws_probs, ws_ids, ws_wts, ws_perm, ws_inv, ws_ret, out_y, aux_out, gcnt_out};
    RtSlot *fwd_ins[15] = {x_in, w_rtr, bias_h, gc, gs, uc, us, dc, ds, ga16, gb16, ua16, ub16, da16, db16};
    if (!rt_l3_fits(x_in, DT_BF16, (uint64_t)(uint32_t)T * (uint64_t)(uint32_t)D) ||
        !rt_l3_fits(w_rtr, DT_BF16, (uint64_t)(uint32_t)E * (uint64_t)(uint32_t)D) ||
        (bias_h && !rt_l3_fits(bias_h, DT_F32, (uint64_t)(uint32_t)E)) ||
        !rt_l3_fits(gc, DT_U32, (uint64_t)(uint32_t)E_local * g_cw) ||
        !rt_l3_fits(gs, DT_F32, (uint64_t)(uint32_t)E_local * g_sc) ||
        !rt_l3_fits(uc, DT_U32, (uint64_t)(uint32_t)E_local * g_cw) ||
        !rt_l3_fits(us, DT_F32, (uint64_t)(uint32_t)E_local * g_sc) ||
        !rt_l3_fits(dc, DT_U32, (uint64_t)(uint32_t)E_local * d_cw) ||
        !rt_l3_fits(ds, DT_F32, (uint64_t)(uint32_t)E_local * d_sc) ||
        !rt_l3_fits(ws_probs, DT_F32, (uint64_t)(uint32_t)T * (uint64_t)(uint32_t)E) ||
        !rt_l3_fits(ws_ids, DT_I32, tk) || !rt_l3_fits(ws_wts, DT_F32, tk) ||
        !rt_l3_fits(ws_perm, DT_I32, tk) || !rt_l3_fits(ws_inv, DT_I32, tk) ||
        !rt_l3_fits(ws_ret, DT_BF16, tk * (uint64_t)(uint32_t)D) ||
        !rt_l3_fits(out_y, DT_BF16, (uint64_t)(uint32_t)T * (uint64_t)(uint32_t)D) ||
        (aux_out && !rt_l3_fits(aux_out, DT_F32, 1u)) ||
        (gcnt_out && !rt_l3_fits(gcnt_out, DT_I32, (uint64_t)(uint32_t)E)) ||
        !rt_ep8t_no_alias(fwd_outs, 9, fwd_ins, 15)) {
        RT_EP8T_ERR("ERR_INVALID_ARG", "EP8T_MOE_EP_FWD: dtype/shape/aliasing mismatch");
        return -1;
    }
    if (R > 0) {
        uint64_t rD = (uint64_t)(uint32_t)E_local * (uint64_t)(uint32_t)R * (uint64_t)(uint32_t)D;
        uint64_t rI = (uint64_t)(uint32_t)E_local * (uint64_t)(uint32_t)R * (uint64_t)(uint32_t)I;
        if (!rt_l3_fits(ga16, DT_BF16, rD) || !rt_l3_fits(gb16, DT_BF16, rI) ||
            !rt_l3_fits(ua16, DT_BF16, rD) || !rt_l3_fits(ub16, DT_BF16, rI) ||
            !rt_l3_fits(da16, DT_BF16, rI) || !rt_l3_fits(db16, DT_BF16, rD)) {
            RT_EP8T_ERR("ERR_INVALID_ARG", "EP8T_MOE_EP_FWD: LoRA buffer shape mismatch");
            return -1;
        }
    }
    if (!rt_ep8t_ensure_module(st, errcode, errbuf, errsz)) return -1;

    RtEp8tPlan *pl = &g_ep8t.plans[plan_slot];
    pl->has_cache = false;
    pl->has_comm_cache = false;
    pl->valid = false;
    pl->batched = false;
    pl->c_max = 0;

    /* Reuse persistent grow-only scratch buffers (zero per-layer cuMemAlloc/cuMemFree churn). */
    CUdeviceptr d_logits = 0, d_src_offs = 0, d_spans = 0, d_send = 0, d_recv = 0, d_wtmp = 0, d_htmp = 0;
    CUdeviceptr d_lx = 0, d_gate = 0, d_up = 0, d_act = 0, d_ly = 0;
    uint64_t cnt_slot_h = 0, gcnt_all_h = 0, psum_slot_h = 0, psum_red_h = 0;
    bool ok = false;

    size_t logits_bytes = (size_t)T * (size_t)E * sizeof(float);
    size_t send_bytes = (size_t)tk * (size_t)D * sizeof(uint16_t);

    if (!rt_ep8t_buf_ensure(st, &g_ep8t.scr[RT_EP8T_SCR_LOGITS], logits_bytes, &d_logits) ||
        !rt_ep8t_buf_ensure(st, &g_ep8t.scr[RT_EP8T_SCR_SRC_OFFS], (size_t)(E + 1) * sizeof(int32_t), &d_src_offs) ||
        !rt_ep8t_buf_ensure(st, &g_ep8t.scr[RT_EP8T_SCR_SEND], send_bytes, &d_send)) {
        RT_EP8T_ERR("ERR_OOM", "EP8T_MOE_EP_FWD: temporary allocation failed");
        goto cleanup;
    }
    int cslot = rt_alloc_slot(st, DT_I32, (int64_t)E, &cnt_slot_h, errbuf, errsz);
    int pslot = rt_alloc_slot(st, DT_F32, (int64_t)E, &psum_slot_h, errbuf, errsz);
    if (cslot < 0 || pslot < 0) {
        strcpy(errcode, "ERR_OOM");
        goto cleanup;
    }
    CUdeviceptr d_cnt = st->slots[cslot].dev_ptr;
    CUdeviceptr d_psum = st->slots[pslot].dev_ptr;
    if (st->cu.cuMemsetD32Async(d_cnt, 0u, (size_t)E, st->cu.stream) != CUDA_SUCCESS ||
        st->cu.cuMemsetD32Async(d_psum, 0u, (size_t)E, st->cu.stream) != CUDA_SUCCESS) {
        RT_EP8T_ERR("ERR_CUDA", "EP8T_MOE_EP_FWD: memset failed");
        goto cleanup;
    }

    /* 1. Router GEMM: logits [T, E] (f32) = x_in [T, D] (bf16) @ w_rtr^T [D, E] (bf16) */
    if (!rt_ep8t_gemm(st, x_in->dev_ptr, CUDA_R_16BF, w_rtr->dev_ptr, CUDA_R_16BF,
                      d_logits, CUDA_R_32F, T, E, D, false, true, 1.0f, 0.0f, errcode, errbuf, errsz))
        goto cleanup;

    /* 2. Top-K route forward */
    {
        CUdeviceptr pb = bias_h ? bias_h->dev_ptr : 0;
        CUdeviceptr pp = ws_probs->dev_ptr, pi = ws_ids->dev_ptr, pw = ws_wts->dev_ptr;
        uint32_t uT = (uint32_t)T, uE = (uint32_t)E, uK = (uint32_t)K, un = (uint32_t)norm_topk;
        unsigned gx = (unsigned)(((uint64_t)uT + 3u) / 4u);
        void *rp[] = {&d_logits, &pb, &pp, &pi, &pw, &d_cnt, &d_psum, &uT, &uE, &uK, &un};
        if (!rt_ep8t_launch(st, g_ep8t.fn_route_fwd, gx, 1u, 128u, rp, errcode, errbuf, errsz)) goto cleanup;
    }

    /* 3. Exchange counts across W ranks + optional Switch aux_loss */
    int32_t all_counts[RT_EP8T_MAX_WORLD][RT_EP8T_MAX_EXPERTS];
    memset(all_counts, 0, sizeof(all_counts));
    if (W > 1) {
        int gslot = rt_alloc_slot(st, DT_I32, (int64_t)W * (int64_t)E, &gcnt_all_h, errbuf, errsz);
        if (gslot < 0) { strcpy(errcode, "ERR_OOM"); goto cleanup; }
        uint64_t out_h = 0;
        if (!rt_dist_allgather_into(st, pg_id, seq, cnt_slot_h, gcnt_all_h, &out_h, errcode, errbuf, errsz)) goto cleanup;
        if (rt_ep8t_d2h_sync(st, all_counts, st->slots[gslot].dev_ptr,
                             (size_t)W * (size_t)E * sizeof(int32_t)) != CUDA_SUCCESS) {
            RT_EP8T_ERR("ERR_CUDA", "EP8T_MOE_EP_FWD: all_counts readback failed");
            goto cleanup;
        }
        /* Re-pack contiguous [W][E] into all_counts[p][e] if E < RT_EP8T_MAX_EXPERTS. */
        if (E < RT_EP8T_MAX_EXPERTS) {
            int32_t *flat = &all_counts[0][0];
            for (int p = W - 1; p >= 0; --p) {
                memmove(all_counts[p], flat + (size_t)p * (size_t)E, (size_t)E * sizeof(int32_t));
            }
        }
    } else {
        if (rt_ep8t_d2h_sync(st, all_counts[0], d_cnt, (size_t)E * sizeof(int32_t)) != CUDA_SUCCESS) {
            RT_EP8T_ERR("ERR_CUDA", "EP8T_MOE_EP_FWD: local counts readback failed");
            goto cleanup;
        }
    }

    /* Build plan metadata on host. */
    pl->W = W; pl->rank = rank; pl->E = E; pl->E_local = E_local;
    pl->T = T; pl->D = D; pl->I = I; pl->K = K;
    pl->src_offs[0] = 0;
    for (int e = 0; e < E; ++e) {
        int32_t gc_e = 0;
        for (int p = 0; p < W; ++p) gc_e += all_counts[p][e];
        pl->global_counts[e] = gc_e;
        pl->src_offs[e + 1] = pl->src_offs[e] + all_counts[rank][e];
    }
    int s_acc = 0, r_acc = 0;
    for (int p = 0; p < W; ++p) {
        int sc = 0, rc = 0;
        for (int le = 0; le < E_local; ++le) {
            sc += all_counts[rank][p * E_local + le];
            rc += all_counts[p][rank * E_local + le];
        }
        pl->send_cnt[p] = sc;
        pl->send_off[p] = s_acc;
        s_acc += sc;
        pl->recv_cnt[p] = rc;
        pl->recv_off[p] = r_acc;
        r_acc += rc;
    }
    pl->total_recv = r_acc;
    pl->exp_offs[0] = 0;
    int c_max = 0;
    for (int le = 0; le < E_local; ++le) {
        int n = 0;
        for (int p = 0; p < W; ++p) n += all_counts[p][rank * E_local + le];
        pl->exp_offs[le + 1] = pl->exp_offs[le] + n;
        if (n > c_max) c_max = n;
    }
    bool use_batched = (E_local > 1 && r_acc > 0 && c_max > 0 &&
                        st->cublas.loaded && st->cublas.cublasGemmStridedBatchedEx != NULL &&
                        (int64_t)E_local * (int64_t)c_max <= (int64_t)r_acc * 4 + 256);
    pl->batched = use_batched;
    pl->c_max = use_batched ? c_max : 0;
    /* Span table: map (peer p, local expert le) from recv_buf to local_x (padded by c_max if batched). */
    uint32_t ns = 0;
    int32_t exp_cur[RT_EP8T_MAX_EXPERTS];
    for (int le = 0; le < E_local; ++le) exp_cur[le] = use_batched ? (le * c_max) : pl->exp_offs[le];
    for (int p = 0; p < W; ++p) {
        int rcur = pl->recv_off[p];
        for (int le = 0; le < E_local; ++le) {
            int nr = all_counts[p][rank * E_local + le];
            if (nr > 0) {
                pl->spans[ns * 3u + 0u] = (uint32_t)rcur;
                pl->spans[ns * 3u + 1u] = (uint32_t)exp_cur[le];
                pl->spans[ns * 3u + 2u] = (uint32_t)nr;
                ns++;
                rcur += nr;
                exp_cur[le] += nr;
            }
        }
    }
    pl->n_spans = ns;

    if (gcnt_out) {
        if (st->cu.cuMemcpyHtoD_v2(gcnt_out->dev_ptr, pl->global_counts,
                                   (size_t)E * sizeof(int32_t)) != CUDA_SUCCESS) {
            RT_EP8T_ERR("ERR_CUDA", "EP8T_MOE_EP_FWD: gcnt_out upload failed");
            goto cleanup;
        }
    }
    if (aux_out) {
        if (aux_alpha_d > 0.0) {
            CUdeviceptr d_gcnt_tmp = gcnt_out ? gcnt_out->dev_ptr : d_cnt;
            if (!gcnt_out &&
                st->cu.cuMemcpyHtoD_v2(d_cnt, pl->global_counts, (size_t)E * sizeof(int32_t)) != CUDA_SUCCESS) {
                RT_EP8T_ERR("ERR_CUDA", "EP8T_MOE_EP_FWD: aux counts upload failed");
                goto cleanup;
            }
            CUdeviceptr d_gpsum = d_psum;
            if (W > 1) {
                int rslot = rt_alloc_slot(st, DT_F32, (int64_t)E, &psum_red_h, errbuf, errsz);
                if (rslot < 0) { strcpy(errcode, "ERR_OOM"); goto cleanup; }
                uint64_t out_h = 0;
                if (!rt_dist_allreduce_into(st, pg_id, seq + 1, "sum", psum_slot_h, psum_red_h, &out_h, errcode, errbuf, errsz))
                    goto cleanup;
                d_gpsum = st->slots[rslot].dev_ptr;
            }
            CUdeviceptr paux = aux_out->dev_ptr;
            uint32_t uE = (uint32_t)E, uTg = (uint32_t)(T * W), uK = (uint32_t)K;
            float aa = (float)aux_alpha_d;
            void *ap[] = {&d_gcnt_tmp, &d_gpsum, &paux, &uE, &uTg, &uK, &aa};
            if (!rt_ep8t_launch(st, g_ep8t.fn_aux_loss, 1u, 1u, 256u, ap, errcode, errbuf, errsz)) goto cleanup;
        } else {
            if (st->cu.cuMemsetD32Async(aux_out->dev_ptr, 0u, 1u, st->cu.stream) != CUDA_SUCCESS) {
                RT_EP8T_ERR("ERR_CUDA", "EP8T_MOE_EP_FWD: zero aux_out failed");
                goto cleanup;
            }
        }
    }

    /* 4. Build expert-sorted permutation & gather tokens into d_send */
    if (st->cu.cuMemcpyHtoD_v2(d_src_offs, pl->src_offs, (size_t)(E + 1) * sizeof(int32_t)) != CUDA_SUCCESS) {
        RT_EP8T_ERR("ERR_CUDA", "EP8T_MOE_EP_FWD: src_offs upload failed");
        goto cleanup;
    }
    {
        CUdeviceptr pi = ws_ids->dev_ptr, pp = ws_perm->dev_ptr, pinv = ws_inv->dev_ptr;
        uint32_t utot = (uint32_t)tk, uE = (uint32_t)E;
        void *bp[] = {&pi, &d_src_offs, &pp, &pinv, &utot, &uE};
        if (!rt_ep8t_launch(st, g_ep8t.fn_build_perm, 1u, 1u, 256u, bp, errcode, errbuf, errsz)) goto cleanup;

        CUdeviceptr px = x_in->dev_ptr;
        uint32_t uD = (uint32_t)D, uK = (uint32_t)K;
        void *gp[] = {&px, &pinv, &d_send, &utot, &uD, &uK};
        if (!rt_ep8t_launch(st, g_ep8t.fn_gather_rows, utot, 1u, 256u, gp, errcode, errbuf, errsz)) goto cleanup;
    }

    /* 5. Ensure persistent recv/local/weight buffers & run variable-length All-to-All dispatch */
    int nr_tot = pl->total_recv;
    int local_rows = use_batched ? (E_local * c_max) : nr_tot;
    size_t recv_bytes = nr_tot > 0 ? (size_t)nr_tot * (size_t)D * sizeof(uint16_t) : 16u;
    size_t local_d_bytes = local_rows > 0 ? (size_t)local_rows * (size_t)D * sizeof(uint16_t) : 16u;
    size_t inter_bytes = local_rows > 0 ? (size_t)local_rows * (size_t)I * sizeof(uint16_t) : 16u;
    size_t wtmp_bytes = (use_batched ? (size_t)E_local : 1u) * (size_t)I * (size_t)D * sizeof(uint16_t);
    RtEp8tBuf *b_lx = (cache_bwd == 1) ? &pl->c_local_x : &g_ep8t.scr[RT_EP8T_SCR_LX];
    RtEp8tBuf *b_gate = (cache_bwd == 1) ? &pl->c_gate : &g_ep8t.scr[RT_EP8T_SCR_GATE];
    RtEp8tBuf *b_up = (cache_bwd == 1) ? &pl->c_up : &g_ep8t.scr[RT_EP8T_SCR_UP];
    RtEp8tBuf *b_act = (cache_bwd == 1) ? &pl->c_act : &g_ep8t.scr[RT_EP8T_SCR_ACT];
    if (!rt_ep8t_buf_ensure(st, &g_ep8t.scr[RT_EP8T_SCR_RECV], recv_bytes, &d_recv) ||
        !rt_ep8t_buf_ensure(st, b_lx, local_d_bytes, &d_lx) ||
        !rt_ep8t_buf_ensure(st, &g_ep8t.scr[RT_EP8T_SCR_LY], local_d_bytes, &d_ly) ||
        !rt_ep8t_buf_ensure(st, b_gate, inter_bytes, &d_gate) ||
        !rt_ep8t_buf_ensure(st, b_up, inter_bytes, &d_up) ||
        !rt_ep8t_buf_ensure(st, b_act, inter_bytes, &d_act) ||
        !rt_ep8t_buf_ensure(st, &g_ep8t.scr[RT_EP8T_SCR_WTMP], wtmp_bytes, &d_wtmp)) {
        RT_EP8T_ERR("ERR_OOM", "EP8T_MOE_EP_FWD: local expert buffer allocation failed");
        goto cleanup;
    }
    if (R > 0 && local_rows > 0) {
        if (!rt_ep8t_buf_ensure(st, &g_ep8t.scr[RT_EP8T_SCR_HTMP],
                                (size_t)local_rows * (size_t)R * sizeof(uint16_t), &d_htmp)) {
            RT_EP8T_ERR("ERR_OOM", "EP8T_MOE_EP_FWD: LoRA scratch allocation failed");
            goto cleanup;
        }
    }
    if (ns > 0) {
        if (!rt_ep8t_buf_ensure(st, &g_ep8t.scr[RT_EP8T_SCR_SPANS], (size_t)ns * 3u * sizeof(uint32_t), &d_spans) ||
            st->cu.cuMemcpyHtoD_v2(d_spans, pl->spans, (size_t)ns * 3u * sizeof(uint32_t)) != CUDA_SUCCESS) {
            RT_EP8T_ERR("ERR_CUDA", "EP8T_MOE_EP_FWD: span upload failed");
            goto cleanup;
        }
    }

    if (!rt_ep8t_alltoallv(st, pg, d_send, pl->send_cnt, pl->send_off,
                           d_recv, pl->recv_cnt, pl->recv_off, D, errcode, errbuf, errsz)) goto cleanup;

    /* Selective MoE comm-checkpoint (cache_bwd == 2): save post-dispatch d_recv with graceful OOM fallback. */
    const char *fr_env = getenv("ALIEN_ML_EP8_FORCE_REMAT");
    bool has_d2d = (st->cu.cuMemcpyDtoDAsync_v2 != NULL || st->cu.cuMemcpyDtoD_v2 != NULL);
    bool cc_ok = (cache_bwd == 2 && has_d2d && !(fr_env && fr_env[0] == '1' && fr_env[1] == '\0'));
    if (cc_ok && nr_tot > 0) {
        CUdeviceptr d_crecv = 0;
        if (!rt_ep8t_buf_ensure(st, &pl->c_recv, recv_bytes, &d_crecv) ||
            rt_ep8t_d2d_async(st, d_crecv, d_recv, recv_bytes) != CUDA_SUCCESS) {
            if (!st->poisoned) (void)rt_cuda_sync(st);
            rt_ep8t_free_plan_comm_cache(st, pl);
            cc_ok = false;
        }
    }

    /* 6-7. Reorder recv_buf -> local_x + Gate + Up + SwiGLU + Down */
    float lalpha = (float)lora_alpha_d;
    bool use_lora = (R > 0 && lalpha != 0.0f);
    if (!rt_ep8t_local_gate_up_swiglu(st, pl, d_recv, d_spans, gc, gs, uc, us, ga16, gb16, ua16, ub16,
                                      d_lx, d_gate, d_up, d_act, d_wtmp, d_htmp, R, lalpha,
                                      errcode, errbuf, errsz)) goto cleanup;
    if (use_batched) {
        long long s_x = (long long)c_max * (long long)D;
        long long s_g = (long long)c_max * (long long)I;
        long long s_h = (long long)c_max * (long long)R;
        long long s_w = (long long)I * (long long)D;
        long long s_rd = (long long)R * (long long)D;
        long long s_ri = (long long)R * (long long)I;
        if (!rt_ep8t_dequant_expert(st, dc->dev_ptr, ds->dev_ptr, d_wtmp, E_local * D, I, errcode, errbuf, errsz) ||
            !rt_ep8t_gemm_batched(st, d_act, CUDA_R_16BF, s_g, d_wtmp, CUDA_R_16BF, s_w,
                                  d_ly, CUDA_R_16BF, s_x, c_max, D, I, E_local, false, true,
                                  1.0f, 0.0f, errcode, errbuf, errsz)) goto cleanup;
        if (use_lora) {
            if (!rt_ep8t_gemm_batched(st, d_act, CUDA_R_16BF, s_g, da16->dev_ptr, CUDA_R_16BF, s_ri,
                                      d_htmp, CUDA_R_16BF, s_h, c_max, R, I, E_local, false, true,
                                      1.0f, 0.0f, errcode, errbuf, errsz) ||
                !rt_ep8t_gemm_batched(st, d_htmp, CUDA_R_16BF, s_h, db16->dev_ptr, CUDA_R_16BF, s_rd,
                                      d_ly, CUDA_R_16BF, s_x, c_max, D, R, E_local, false, true,
                                      lalpha, 1.0f, errcode, errbuf, errsz)) goto cleanup;
        }
    } else {
        for (int le = 0; le < E_local; ++le) {
            int r0 = pl->exp_offs[le];
            int me = pl->exp_offs[le + 1] - r0;
            if (me <= 0) continue;
            CUdeviceptr ae = d_act + (size_t)r0 * (size_t)I * 2u;
            CUdeviceptr ye = d_ly + (size_t)r0 * (size_t)D * 2u;
            if (!rt_ep8t_dequant_expert(st, dc->dev_ptr + (uint64_t)(uint32_t)le * d_cw * 4u,
                                        ds->dev_ptr + (uint64_t)(uint32_t)le * d_sc * 4u, d_wtmp, D, I, errcode, errbuf, errsz) ||
                !rt_ep8t_gemm(st, ae, CUDA_R_16BF, d_wtmp, CUDA_R_16BF, ye, CUDA_R_16BF,
                              me, D, I, false, true, 1.0f, 0.0f, errcode, errbuf, errsz)) goto cleanup;
            if (use_lora) {
                CUdeviceptr a_e = da16->dev_ptr + (size_t)le * (size_t)R * (size_t)I * 2u;
                CUdeviceptr b_e = db16->dev_ptr + (size_t)le * (size_t)D * (size_t)R * 2u;
                if (!rt_ep8t_gemm(st, ae, CUDA_R_16BF, a_e, CUDA_R_16BF, d_htmp, CUDA_R_16BF,
                                  me, R, I, false, true, 1.0f, 0.0f, errcode, errbuf, errsz) ||
                    !rt_ep8t_gemm(st, d_htmp, CUDA_R_16BF, b_e, CUDA_R_16BF, ye, CUDA_R_16BF,
                                  me, D, R, false, true, lalpha, 1.0f, errcode, errbuf, errsz)) goto cleanup;
            }
        }
    }

    /* 8. Unreorder local_y -> d_recv & variable-length All-to-All combine -> ws_ret */
    if (ns > 0) {
        uint32_t uD = (uint32_t)D, rev1 = 1u;
        void *cp[] = {&d_recv, &d_ly, &d_spans, &ns, &uD, &rev1};
        if (!rt_ep8t_launch(st, g_ep8t.fn_copy_spans, ns, 1u, 256u, cp, errcode, errbuf, errsz)) goto cleanup;
    }
    if (!rt_ep8t_alltoallv(st, pg, d_recv, pl->recv_cnt, pl->recv_off,
                           ws_ret->dev_ptr, pl->send_cnt, pl->send_off, D, errcode, errbuf, errsz)) goto cleanup;

    /* Selective MoE comm-checkpoint (cache_bwd == 2): save post-combine ws_ret + routing with graceful OOM fallback. */
    if (cc_ok) {
        size_t tk_d_b = (size_t)tk * (size_t)D * sizeof(uint16_t);
        size_t probs_b = (size_t)T * (size_t)E * sizeof(float);
        size_t tk_b = (size_t)tk * sizeof(uint32_t);
        CUdeviceptr p_ret = 0, p_pr = 0, p_id = 0, p_wt = 0, p_pm = 0;
        if (!rt_ep8t_buf_ensure(st, &pl->c_ret, tk_d_b, &p_ret) ||
            !rt_ep8t_buf_ensure(st, &pl->c_probs, probs_b, &p_pr) ||
            !rt_ep8t_buf_ensure(st, &pl->c_ids, tk_b, &p_id) ||
            !rt_ep8t_buf_ensure(st, &pl->c_wts, tk_b, &p_wt) ||
            !rt_ep8t_buf_ensure(st, &pl->c_perm, tk_b, &p_pm) ||
            rt_ep8t_d2d_async(st, p_ret, ws_ret->dev_ptr, tk_d_b) != CUDA_SUCCESS ||
            rt_ep8t_d2d_async(st, p_pr, ws_probs->dev_ptr, probs_b) != CUDA_SUCCESS ||
            rt_ep8t_d2d_async(st, p_id, ws_ids->dev_ptr, tk_b) != CUDA_SUCCESS ||
            rt_ep8t_d2d_async(st, p_wt, ws_wts->dev_ptr, tk_b) != CUDA_SUCCESS ||
            rt_ep8t_d2d_async(st, p_pm, ws_perm->dev_ptr, tk_b) != CUDA_SUCCESS) {
            if (!st->poisoned) (void)rt_cuda_sync(st);
            rt_ep8t_free_plan_comm_cache(st, pl);
            cc_ok = false;
        }
    }

    /* 9. Weighted scatter-add combine -> out_y */
    {
        CUdeviceptr pr = ws_ret->dev_ptr, pp = ws_perm->dev_ptr, pw = ws_wts->dev_ptr, py = out_y->dev_ptr;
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

/* -------------------------------------------------------------------------
 * RPC 5: EP8T_MOE_EP_BWD (40 args)
 * ------------------------------------------------------------------------- */
static int rt_ep8t_moe_ep_bwd(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    if (st->cu.is_capturing) {
        RT_EP8T_ERR("ERR_INVALID_ARG", "EP8T_MOE_EP_BWD is not allowed during CUDA Graph capture");
        return -1;
    }
    int pg_id = -1, plan_slot = 0;
    int64_t seq = 0;
    int T = 0, D = 0, I = 0, E = 0, K = 0, R = 0, norm_topk = 1;
    double lora_alpha_d = 0.0, aux_alpha_d = 0.0;
    if (!rt_parse_int(a[0], &pg_id) || !rt_parse_i64(a[1], &seq) || !rt_parse_int(a[2], &plan_slot) ||
        plan_slot < 0 || plan_slot >= RT_EP8T_MAX_PLANS ||
        !rt_parse_int(a[31], &T) || !rt_parse_int(a[32], &D) || !rt_parse_int(a[33], &I) ||
        !rt_parse_int(a[34], &E) || !rt_parse_int(a[35], &K) || !rt_parse_int(a[36], &R) ||
        !rt_ep8t_parse_f64(a[37], &lora_alpha_d) || !rt_parse_int(a[38], &norm_topk) ||
        !rt_ep8t_parse_f64(a[39], &aux_alpha_d)) {
        RT_EP8T_ERR("ERR_PARSE", "EP8T_MOE_EP_BWD: bad scalar arguments");
        return -1;
    }
    (void)seq;
    RtDistGroup *pg = NULL;
    if (pg_id >= 0) {
        pg = rt_dist_get_group(pg_id, errcode, errbuf, errsz);
        if (!pg) return -1;
    }
    int W = pg ? pg->world_size : 1;
    int rank = pg ? pg->rank : 0;
    if (!rt_ep8t_check_dims(W, T, D, I, E, K, R, lora_alpha_d, norm_topk, aux_alpha_d, errcode, errbuf, errsz))
        return -1;
    RtEp8tPlan *pl = &g_ep8t.plans[plan_slot];
    if (!pl->valid || (!pl->has_cache && !pl->has_comm_cache) ||
        pl->W != W || pl->rank != rank || pl->T != T || pl->D != D || pl->I != I || pl->E != E || pl->K != K) {
        RT_EP8T_ERR("ERR_INVALID_ARG", "EP8T_MOE_EP_BWD: missing or mismatched cached forward plan");
        return -1;
    }
    int E_local = pl->E_local;

    RtSlot *x_in, *w_rtr, *dy_in, *gc, *gs, *uc, *us, *dc, *ds;
    RtSlot *ga16, *gb16, *ua16, *ub16, *da16, *db16;
    RtSlot *ws_probs, *ws_ids, *ws_wts, *ws_perm, *ws_ret;
    RtSlot *dx_out, *dw_rtr, *dga, *dgb, *dua, *dub, *dda, *ddb;
    if (!rt_l3_slot(st, a[3], false, &x_in) || !rt_l3_slot(st, a[4], false, &w_rtr) ||
        !rt_l3_slot(st, a[5], false, &dy_in) ||
        !rt_l3_slot(st, a[6], false, &gc) || !rt_l3_slot(st, a[7], false, &gs) ||
        !rt_l3_slot(st, a[8], false, &uc) || !rt_l3_slot(st, a[9], false, &us) ||
        !rt_l3_slot(st, a[10], false, &dc) || !rt_l3_slot(st, a[11], false, &ds) ||
        !rt_l3_slot(st, a[12], R == 0, &ga16) || !rt_l3_slot(st, a[13], R == 0, &gb16) ||
        !rt_l3_slot(st, a[14], R == 0, &ua16) || !rt_l3_slot(st, a[15], R == 0, &ub16) ||
        !rt_l3_slot(st, a[16], R == 0, &da16) || !rt_l3_slot(st, a[17], R == 0, &db16) ||
        !rt_l3_slot(st, a[18], false, &ws_probs) || !rt_l3_slot(st, a[19], false, &ws_ids) ||
        !rt_l3_slot(st, a[20], false, &ws_wts) || !rt_l3_slot(st, a[21], false, &ws_perm) ||
        !rt_l3_slot(st, a[22], false, &ws_ret) || !rt_l3_slot(st, a[23], false, &dx_out) ||
        !rt_l3_slot(st, a[24], false, &dw_rtr) ||
        !rt_l3_slot(st, a[25], R == 0, &dga) || !rt_l3_slot(st, a[26], R == 0, &dgb) ||
        !rt_l3_slot(st, a[27], R == 0, &dua) || !rt_l3_slot(st, a[28], R == 0, &dub) ||
        !rt_l3_slot(st, a[29], R == 0, &dda) || !rt_l3_slot(st, a[30], R == 0, &ddb)) {
        RT_EP8T_ERR("ERR_STALE_HANDLE", "EP8T_MOE_EP_BWD: invalid handle");
        return -1;
    }

    uint64_t tk = (uint64_t)(uint32_t)T * (uint64_t)(uint32_t)K;
    uint64_t g_cw = (uint64_t)(uint32_t)I * (uint64_t)(uint32_t)(D >> 3);
    uint64_t g_sc = (uint64_t)(uint32_t)I * (uint64_t)(uint32_t)(D >> 7);
    uint64_t d_cw = (uint64_t)(uint32_t)D * (uint64_t)(uint32_t)(I >> 3);
    uint64_t d_sc = (uint64_t)(uint32_t)D * (uint64_t)(uint32_t)(I >> 7);
    RtSlot *bwd_outs[8] = {dx_out, dw_rtr, dga, dgb, dua, dub, dda, ddb};
    RtSlot *bwd_ins[20] = {x_in, w_rtr, dy_in, gc, gs, uc, us, dc, ds,
                           ga16, gb16, ua16, ub16, da16, db16,
                           ws_probs, ws_ids, ws_wts, ws_perm, ws_ret};
    if (!rt_l3_fits(x_in, DT_BF16, (uint64_t)(uint32_t)T * (uint64_t)(uint32_t)D) ||
        !rt_l3_fits(w_rtr, DT_BF16, (uint64_t)(uint32_t)E * (uint64_t)(uint32_t)D) ||
        !rt_l3_fits(dy_in, DT_BF16, (uint64_t)(uint32_t)T * (uint64_t)(uint32_t)D) ||
        !rt_l3_fits(gc, DT_U32, (uint64_t)(uint32_t)E_local * g_cw) ||
        !rt_l3_fits(gs, DT_F32, (uint64_t)(uint32_t)E_local * g_sc) ||
        !rt_l3_fits(uc, DT_U32, (uint64_t)(uint32_t)E_local * g_cw) ||
        !rt_l3_fits(us, DT_F32, (uint64_t)(uint32_t)E_local * g_sc) ||
        !rt_l3_fits(dc, DT_U32, (uint64_t)(uint32_t)E_local * d_cw) ||
        !rt_l3_fits(ds, DT_F32, (uint64_t)(uint32_t)E_local * d_sc) ||
        !rt_l3_fits(ws_probs, DT_F32, (uint64_t)(uint32_t)T * (uint64_t)(uint32_t)E) ||
        !rt_l3_fits(ws_ids, DT_I32, tk) || !rt_l3_fits(ws_wts, DT_F32, tk) ||
        !rt_l3_fits(ws_perm, DT_I32, tk) ||
        !rt_l3_fits(ws_ret, DT_BF16, tk * (uint64_t)(uint32_t)D) ||
        !rt_l3_fits(dx_out, DT_BF16, (uint64_t)(uint32_t)T * (uint64_t)(uint32_t)D) ||
        !rt_l3_fits(dw_rtr, DT_F32, (uint64_t)(uint32_t)E * (uint64_t)(uint32_t)D) ||
        !rt_ep8t_no_alias(bwd_outs, 8, bwd_ins, 20)) {
        RT_EP8T_ERR("ERR_INVALID_ARG", "EP8T_MOE_EP_BWD: dtype/shape/aliasing mismatch");
        return -1;
    }
    if (R > 0) {
        uint64_t rD = (uint64_t)(uint32_t)E_local * (uint64_t)(uint32_t)R * (uint64_t)(uint32_t)D;
        uint64_t rI = (uint64_t)(uint32_t)E_local * (uint64_t)(uint32_t)R * (uint64_t)(uint32_t)I;
        if (!rt_l3_fits(ga16, DT_BF16, rD) || !rt_l3_fits(gb16, DT_BF16, rI) ||
            !rt_l3_fits(ua16, DT_BF16, rD) || !rt_l3_fits(ub16, DT_BF16, rI) ||
            !rt_l3_fits(da16, DT_BF16, rI) || !rt_l3_fits(db16, DT_BF16, rD) ||
            !rt_l3_fits(dga, DT_F32, rD) || !rt_l3_fits(dgb, DT_F32, rI) ||
            !rt_l3_fits(dua, DT_F32, rD) || !rt_l3_fits(dub, DT_F32, rI) ||
            !rt_l3_fits(dda, DT_F32, rI) || !rt_l3_fits(ddb, DT_F32, rD)) {
            RT_EP8T_ERR("ERR_INVALID_ARG", "EP8T_MOE_EP_BWD: LoRA grad buffer shape mismatch");
            return -1;
        }
    }
    if (!rt_ep8t_ensure_module(st, errcode, errbuf, errsz)) return -1;

    int nr_tot = pl->total_recv;
    bool use_batched = pl->batched;
    int c_max = pl->c_max;
    int local_rows = use_batched ? (E_local * c_max) : nr_tot;
    uint32_t ns = pl->n_spans;
    CUdeviceptr d_dwts = 0, d_dret = 0, d_dlogits = 0, d_gcnt = 0, d_spans = 0;
    CUdeviceptr d_drecv = 0, d_ldy = 0, d_ldx = 0, d_dact = 0, d_dgate = 0, d_dup = 0;
    CUdeviceptr d_dsend = 0, d_wtmp = 0, d_gtmp = 0, d_htmp = 0;
    bool ok = false;

    size_t tk_d_bytes = (size_t)tk * (size_t)D * sizeof(uint16_t);
    size_t recv_bytes = nr_tot > 0 ? (size_t)nr_tot * (size_t)D * sizeof(uint16_t) : 16u;
    size_t local_d_bytes = local_rows > 0 ? (size_t)local_rows * (size_t)D * sizeof(uint16_t) : 16u;
    size_t inter_bytes = local_rows > 0 ? (size_t)local_rows * (size_t)I * sizeof(uint16_t) : 16u;
    size_t wtmp_bytes = (use_batched ? (size_t)E_local : 1u) * (size_t)I * (size_t)D * sizeof(uint16_t);

    if (!rt_ep8t_buf_ensure(st, &g_ep8t.scr[RT_EP8T_SCR_DWTS], (size_t)tk * sizeof(float), &d_dwts) ||
        !rt_ep8t_buf_ensure(st, &g_ep8t.scr[RT_EP8T_SCR_DRET], tk_d_bytes, &d_dret) ||
        !rt_ep8t_buf_ensure(st, &g_ep8t.scr[RT_EP8T_SCR_DLOGITS], (size_t)T * (size_t)E * sizeof(uint16_t), &d_dlogits) ||
        !rt_ep8t_buf_ensure(st, &g_ep8t.scr[RT_EP8T_SCR_GCNT], (size_t)E * sizeof(int32_t), &d_gcnt) ||
        !rt_ep8t_buf_ensure(st, &g_ep8t.scr[RT_EP8T_SCR_DRECV], recv_bytes, &d_drecv) ||
        !rt_ep8t_buf_ensure(st, &g_ep8t.scr[RT_EP8T_SCR_LDY], local_d_bytes, &d_ldy) ||
        !rt_ep8t_buf_ensure(st, &g_ep8t.scr[RT_EP8T_SCR_LDX], local_d_bytes, &d_ldx) ||
        !rt_ep8t_buf_ensure(st, &g_ep8t.scr[RT_EP8T_SCR_DACT], inter_bytes, &d_dact) ||
        !rt_ep8t_buf_ensure(st, &g_ep8t.scr[RT_EP8T_SCR_DGATE], inter_bytes, &d_dgate) ||
        !rt_ep8t_buf_ensure(st, &g_ep8t.scr[RT_EP8T_SCR_DUP], inter_bytes, &d_dup) ||
        !rt_ep8t_buf_ensure(st, &g_ep8t.scr[RT_EP8T_SCR_DSEND], tk_d_bytes, &d_dsend) ||
        !rt_ep8t_buf_ensure(st, &g_ep8t.scr[RT_EP8T_SCR_WTMP], wtmp_bytes, &d_wtmp)) {
        RT_EP8T_ERR("ERR_OOM", "EP8T_MOE_EP_BWD: temporary allocation failed");
        goto cleanup;
    }
    if (R > 0 && local_rows > 0) {
        size_t lr_bytes = (size_t)local_rows * (size_t)R * sizeof(uint16_t);
        if (!rt_ep8t_buf_ensure(st, &g_ep8t.scr[RT_EP8T_SCR_GTMP], lr_bytes, &d_gtmp) ||
            !rt_ep8t_buf_ensure(st, &g_ep8t.scr[RT_EP8T_SCR_HTMP], lr_bytes, &d_htmp)) {
            RT_EP8T_ERR("ERR_OOM", "EP8T_MOE_EP_BWD: LoRA scratch allocation failed");
            goto cleanup;
        }
    }
    if (ns > 0) {
        if (!rt_ep8t_buf_ensure(st, &g_ep8t.scr[RT_EP8T_SCR_SPANS], (size_t)ns * 3u * sizeof(uint32_t), &d_spans) ||
            st->cu.cuMemcpyHtoD_v2(d_spans, pl->spans, (size_t)ns * 3u * sizeof(uint32_t)) != CUDA_SUCCESS) {
            RT_EP8T_ERR("ERR_CUDA", "EP8T_MOE_EP_BWD: span upload failed");
            goto cleanup;
        }
    }

    /* Resolve cached routing/combine buffers (from selective comm-checkpoint or workspace). */
    bool from_comm = (pl->has_comm_cache && !pl->has_cache);
    CUdeviceptr p_ret = from_comm ? pl->c_ret.ptr : ws_ret->dev_ptr;
    CUdeviceptr p_probs = from_comm ? pl->c_probs.ptr : ws_probs->dev_ptr;
    CUdeviceptr p_ids = from_comm ? pl->c_ids.ptr : ws_ids->dev_ptr;
    CUdeviceptr p_wts = from_comm ? pl->c_wts.ptr : ws_wts->dev_ptr;
    CUdeviceptr p_perm = from_comm ? pl->c_perm.ptr : ws_perm->dev_ptr;

    CUdeviceptr c_lx = pl->c_local_x.ptr, c_gt = pl->c_gate.ptr, c_up = pl->c_up.ptr, c_ac = pl->c_act.ptr;
    if (from_comm) {
        if (!rt_ep8t_buf_ensure(st, &g_ep8t.scr[RT_EP8T_SCR_LX], local_d_bytes, &c_lx) ||
            !rt_ep8t_buf_ensure(st, &g_ep8t.scr[RT_EP8T_SCR_GATE], inter_bytes, &c_gt) ||
            !rt_ep8t_buf_ensure(st, &g_ep8t.scr[RT_EP8T_SCR_UP], inter_bytes, &c_up) ||
            !rt_ep8t_buf_ensure(st, &g_ep8t.scr[RT_EP8T_SCR_ACT], inter_bytes, &c_ac)) {
            RT_EP8T_ERR("ERR_OOM", "EP8T_MOE_EP_BWD: comm-checkpoint local remat scratch OOM");
            goto cleanup;
        }
        /* Recompute ONLY local Gate + Up + SwiGLU from saved post-dispatch c_recv (0 All-to-Alls!). */
        if (!rt_ep8t_local_gate_up_swiglu(st, pl, pl->c_recv.ptr, d_spans, gc, gs, uc, us,
                                          ga16, gb16, ua16, ub16, c_lx, c_gt, c_up, c_ac,
                                          d_wtmp, d_htmp, R, (float)lora_alpha_d, errcode, errbuf, errsz))
            goto cleanup;
    }

    /* 1. Combine backward -> d_ret [T*K, D] & d_wts [T, K] */
    {
        CUdeviceptr pdy = dy_in->dev_ptr, pret = p_ret, pp = p_perm, pw = p_wts;
        uint32_t uT = (uint32_t)T, uD = (uint32_t)D, uK = (uint32_t)K;
        void *cb[] = {&pdy, &pret, &pp, &pw, &d_dret, &d_dwts, &uT, &uD, &uK};
        if (!rt_ep8t_launch(st, g_ep8t.fn_combine_bwd, uT, uK, 256u, cb, errcode, errbuf, errsz)) goto cleanup;
    }

    /* 2. Router backward (with exact Switch aux_loss grad) -> d_logits_bf16 [T, E] */
    if (aux_alpha_d > 0.0) {
        if (rt_ep8t_h2d_async(st, d_gcnt, pl->global_counts, (size_t)E * sizeof(int32_t)) != CUDA_SUCCESS) {
            RT_EP8T_ERR("ERR_CUDA", "EP8T_MOE_EP_BWD: gcnt upload failed");
            goto cleanup;
        }
    }
    {
        CUdeviceptr pp = p_probs, pi = p_ids, pw = p_wts;
        CUdeviceptr pgc = (aux_alpha_d > 0.0) ? d_gcnt : 0;
        uint32_t uT = (uint32_t)T, uE = (uint32_t)E, uK = (uint32_t)K, un = (uint32_t)norm_topk;
        double tg = (double)T * (double)W;
        float aux_coeff = (aux_alpha_d > 0.0) ? (float)(aux_alpha_d * (double)E / (tg * tg * (double)K)) : 0.0f;
        unsigned gx = (unsigned)(((uint64_t)uT + 3u) / 4u);
        void *rb[] = {&pp, &pi, &pw, &d_dwts, &pgc, &d_dlogits, &uT, &uE, &uK, &un, &aux_coeff};
        if (!rt_ep8t_launch(st, g_ep8t.fn_route_bwd, gx, 1u, 128u, rb, errcode, errbuf, errsz)) goto cleanup;
    }
    /* dW_router [E, D] (f32) = d_logits^T [E, T] @ x_in [T, D] */
    if (!rt_ep8t_gemm(st, d_dlogits, CUDA_R_16BF, x_in->dev_ptr, CUDA_R_16BF,
                      dw_rtr->dev_ptr, CUDA_R_32F, E, D, T, true, false, 1.0f, 0.0f, errcode, errbuf, errsz))
        goto cleanup;

    /* 3. Reverse All-to-All dispatch of d_ret -> d_drecv -> local_dy */
    if (!rt_ep8t_alltoallv(st, pg, d_dret, pl->send_cnt, pl->send_off,
                           d_drecv, pl->recv_cnt, pl->recv_off, D, errcode, errbuf, errsz)) goto cleanup;
    if (use_batched && local_rows > 0) {
        if (st->cu.cuMemsetD32Async(d_ldy, 0u, local_d_bytes / 4u, st->cu.stream) != CUDA_SUCCESS) {
            RT_EP8T_ERR("ERR_CUDA", "EP8T_MOE_EP_BWD: zero padded local_dy failed");
            goto cleanup;
        }
    }
    if (ns > 0) {
        uint32_t uD = (uint32_t)D, rev0 = 0u;
        void *cp[] = {&d_drecv, &d_ldy, &d_spans, &ns, &uD, &rev0};
        if (!rt_ep8t_launch(st, g_ep8t.fn_copy_spans, ns, 1u, 256u, cp, errcode, errbuf, errsz)) goto cleanup;
    }

    /* 4. Zero all local expert LoRA grad buffers upfront so inactive experts (m_e == 0) stay exact 0. */
    float lalpha = (float)lora_alpha_d;
    bool use_lora = (R > 0 && lalpha != 0.0f);
    if (R > 0) {
        size_t n_rD = (size_t)E_local * (size_t)R * (size_t)D;
        size_t n_rI = (size_t)E_local * (size_t)R * (size_t)I;
        if (st->cu.cuMemsetD32Async(dga->dev_ptr, 0u, n_rD, st->cu.stream) != CUDA_SUCCESS ||
            st->cu.cuMemsetD32Async(dgb->dev_ptr, 0u, n_rI, st->cu.stream) != CUDA_SUCCESS ||
            st->cu.cuMemsetD32Async(dua->dev_ptr, 0u, n_rD, st->cu.stream) != CUDA_SUCCESS ||
            st->cu.cuMemsetD32Async(dub->dev_ptr, 0u, n_rI, st->cu.stream) != CUDA_SUCCESS ||
            st->cu.cuMemsetD32Async(dda->dev_ptr, 0u, n_rI, st->cu.stream) != CUDA_SUCCESS ||
            st->cu.cuMemsetD32Async(ddb->dev_ptr, 0u, n_rD, st->cu.stream) != CUDA_SUCCESS) {
            RT_EP8T_ERR("ERR_CUDA", "EP8T_MOE_EP_BWD: zero LoRA grads failed");
            goto cleanup;
        }
    }

    /* 5. Local Experts Backward: Down -> SwiGLU -> Gate + Up */
    if (use_batched) {
        long long s_x = (long long)c_max * (long long)D;
        long long s_g = (long long)c_max * (long long)I;
        long long s_h = (long long)c_max * (long long)R;
        long long s_w = (long long)I * (long long)D;
        long long s_rd = (long long)R * (long long)D;
        long long s_ri = (long long)R * (long long)I;
        /* Down backward: bulk W4 dequant + batched GEMMs */
        if (!rt_ep8t_dequant_expert(st, dc->dev_ptr, ds->dev_ptr, d_wtmp, E_local * D, I, errcode, errbuf, errsz) ||
            !rt_ep8t_gemm_batched(st, d_ldy, CUDA_R_16BF, s_x, d_wtmp, CUDA_R_16BF, s_w,
                                  d_dact, CUDA_R_16BF, s_g, c_max, I, D, E_local, false, false,
                                  1.0f, 0.0f, errcode, errbuf, errsz)) goto cleanup;
        if (use_lora) {
            if (!rt_ep8t_gemm_batched(st, d_ldy, CUDA_R_16BF, s_x, db16->dev_ptr, CUDA_R_16BF, s_rd,
                                      d_gtmp, CUDA_R_16BF, s_h, c_max, R, D, E_local, false, false,
                                      1.0f, 0.0f, errcode, errbuf, errsz) ||
                !rt_ep8t_gemm_batched(st, d_gtmp, CUDA_R_16BF, s_h, da16->dev_ptr, CUDA_R_16BF, s_ri,
                                      d_dact, CUDA_R_16BF, s_g, c_max, I, R, E_local, false, false,
                                      lalpha, 1.0f, errcode, errbuf, errsz) ||
                !rt_ep8t_gemm_batched(st, c_ac, CUDA_R_16BF, s_g, da16->dev_ptr, CUDA_R_16BF, s_ri,
                                      d_htmp, CUDA_R_16BF, s_h, c_max, R, I, E_local, false, true,
                                      1.0f, 0.0f, errcode, errbuf, errsz) ||
                !rt_ep8t_gemm_batched(st, d_ldy, CUDA_R_16BF, s_x, d_htmp, CUDA_R_16BF, s_h,
                                      ddb->dev_ptr, CUDA_R_32F, s_rd, D, R, c_max, E_local, true, false,
                                      lalpha, 0.0f, errcode, errbuf, errsz) ||
                !rt_ep8t_gemm_batched(st, d_gtmp, CUDA_R_16BF, s_h, c_ac, CUDA_R_16BF, s_g,
                                      dda->dev_ptr, CUDA_R_32F, s_ri, R, I, c_max, E_local, true, false,
                                      lalpha, 0.0f, errcode, errbuf, errsz)) goto cleanup;
        }
        /* SwiGLU backward */
        {
            uint64_t n_act = (uint64_t)(uint32_t)local_rows * (uint64_t)(uint32_t)I;
            unsigned gx = (unsigned)((n_act + 255u) / 256u);
            if (gx > 65535u) gx = 65535u;
            void *sb[] = {&c_gt, &c_up, &d_dact, &d_dgate, &d_dup, &n_act};
            if (!rt_ep8t_launch(st, g_ep8t.fn_swiglu_bwd, gx, 1u, 256u, sb, errcode, errbuf, errsz)) goto cleanup;
        }
        /* Gate backward -> d_ldx (beta=0) */
        if (!rt_ep8t_dequant_expert(st, gc->dev_ptr, gs->dev_ptr, d_wtmp, E_local * I, D, errcode, errbuf, errsz) ||
            !rt_ep8t_gemm_batched(st, d_dgate, CUDA_R_16BF, s_g, d_wtmp, CUDA_R_16BF, s_w,
                                  d_ldx, CUDA_R_16BF, s_x, c_max, D, I, E_local, false, false,
                                  1.0f, 0.0f, errcode, errbuf, errsz)) goto cleanup;
        if (use_lora) {
            if (!rt_ep8t_gemm_batched(st, d_dgate, CUDA_R_16BF, s_g, gb16->dev_ptr, CUDA_R_16BF, s_ri,
                                      d_gtmp, CUDA_R_16BF, s_h, c_max, R, I, E_local, false, false,
                                      1.0f, 0.0f, errcode, errbuf, errsz) ||
                !rt_ep8t_gemm_batched(st, d_gtmp, CUDA_R_16BF, s_h, ga16->dev_ptr, CUDA_R_16BF, s_rd,
                                      d_ldx, CUDA_R_16BF, s_x, c_max, D, R, E_local, false, false,
                                      lalpha, 1.0f, errcode, errbuf, errsz) ||
                !rt_ep8t_gemm_batched(st, c_lx, CUDA_R_16BF, s_x, ga16->dev_ptr, CUDA_R_16BF, s_rd,
                                      d_htmp, CUDA_R_16BF, s_h, c_max, R, D, E_local, false, true,
                                      1.0f, 0.0f, errcode, errbuf, errsz) ||
                !rt_ep8t_gemm_batched(st, d_dgate, CUDA_R_16BF, s_g, d_htmp, CUDA_R_16BF, s_h,
                                      dgb->dev_ptr, CUDA_R_32F, s_ri, I, R, c_max, E_local, true, false,
                                      lalpha, 0.0f, errcode, errbuf, errsz) ||
                !rt_ep8t_gemm_batched(st, d_gtmp, CUDA_R_16BF, s_h, c_lx, CUDA_R_16BF, s_x,
                                      dga->dev_ptr, CUDA_R_32F, s_rd, R, D, c_max, E_local, true, false,
                                      lalpha, 0.0f, errcode, errbuf, errsz)) goto cleanup;
        }
        /* Up backward -> d_ldx += ... (beta=1) */
        if (!rt_ep8t_dequant_expert(st, uc->dev_ptr, us->dev_ptr, d_wtmp, E_local * I, D, errcode, errbuf, errsz) ||
            !rt_ep8t_gemm_batched(st, d_dup, CUDA_R_16BF, s_g, d_wtmp, CUDA_R_16BF, s_w,
                                  d_ldx, CUDA_R_16BF, s_x, c_max, D, I, E_local, false, false,
                                  1.0f, 1.0f, errcode, errbuf, errsz)) goto cleanup;
        if (use_lora) {
            if (!rt_ep8t_gemm_batched(st, d_dup, CUDA_R_16BF, s_g, ub16->dev_ptr, CUDA_R_16BF, s_ri,
                                      d_gtmp, CUDA_R_16BF, s_h, c_max, R, I, E_local, false, false,
                                      1.0f, 0.0f, errcode, errbuf, errsz) ||
                !rt_ep8t_gemm_batched(st, d_gtmp, CUDA_R_16BF, s_h, ua16->dev_ptr, CUDA_R_16BF, s_rd,
                                      d_ldx, CUDA_R_16BF, s_x, c_max, D, R, E_local, false, false,
                                      lalpha, 1.0f, errcode, errbuf, errsz) ||
                !rt_ep8t_gemm_batched(st, c_lx, CUDA_R_16BF, s_x, ua16->dev_ptr, CUDA_R_16BF, s_rd,
                                      d_htmp, CUDA_R_16BF, s_h, c_max, R, D, E_local, false, true,
                                      1.0f, 0.0f, errcode, errbuf, errsz) ||
                !rt_ep8t_gemm_batched(st, d_dup, CUDA_R_16BF, s_g, d_htmp, CUDA_R_16BF, s_h,
                                      dub->dev_ptr, CUDA_R_32F, s_ri, I, R, c_max, E_local, true, false,
                                      lalpha, 0.0f, errcode, errbuf, errsz) ||
                !rt_ep8t_gemm_batched(st, d_gtmp, CUDA_R_16BF, s_h, c_lx, CUDA_R_16BF, s_x,
                                      dua->dev_ptr, CUDA_R_32F, s_rd, R, D, c_max, E_local, true, false,
                                      lalpha, 0.0f, errcode, errbuf, errsz)) goto cleanup;
        }
    } else {
        for (int le = 0; le < E_local; ++le) {
            int r0 = pl->exp_offs[le];
            int me = pl->exp_offs[le + 1] - r0;
            if (me <= 0) continue;
            CUdeviceptr dye = d_ldy + (size_t)r0 * (size_t)D * 2u;
            CUdeviceptr ae = c_ac + (size_t)r0 * (size_t)I * 2u;
            CUdeviceptr dacte = d_dact + (size_t)r0 * (size_t)I * 2u;
            if (!rt_ep8t_dequant_expert(st, dc->dev_ptr + (uint64_t)(uint32_t)le * d_cw * 4u,
                                        ds->dev_ptr + (uint64_t)(uint32_t)le * d_sc * 4u, d_wtmp, D, I, errcode, errbuf, errsz) ||
                !rt_ep8t_gemm(st, dye, CUDA_R_16BF, d_wtmp, CUDA_R_16BF, dacte, CUDA_R_16BF,
                              me, I, D, false, false, 1.0f, 0.0f, errcode, errbuf, errsz)) goto cleanup;
            if (use_lora) {
                CUdeviceptr a_e = da16->dev_ptr + (size_t)le * (size_t)R * (size_t)I * 2u;
                CUdeviceptr b_e = db16->dev_ptr + (size_t)le * (size_t)D * (size_t)R * 2u;
                CUdeviceptr da_e = dda->dev_ptr + (size_t)le * (size_t)R * (size_t)I * 4u;
                CUdeviceptr db_e = ddb->dev_ptr + (size_t)le * (size_t)D * (size_t)R * 4u;
                if (!rt_ep8t_gemm(st, dye, CUDA_R_16BF, b_e, CUDA_R_16BF, d_gtmp, CUDA_R_16BF,
                                  me, R, D, false, false, 1.0f, 0.0f, errcode, errbuf, errsz) ||
                    !rt_ep8t_gemm(st, d_gtmp, CUDA_R_16BF, a_e, CUDA_R_16BF, dacte, CUDA_R_16BF,
                                  me, I, R, false, false, lalpha, 1.0f, errcode, errbuf, errsz) ||
                    !rt_ep8t_gemm(st, ae, CUDA_R_16BF, a_e, CUDA_R_16BF, d_htmp, CUDA_R_16BF,
                                  me, R, I, false, true, 1.0f, 0.0f, errcode, errbuf, errsz) ||
                    !rt_ep8t_gemm(st, dye, CUDA_R_16BF, d_htmp, CUDA_R_16BF, db_e, CUDA_R_32F,
                                  D, R, me, true, false, lalpha, 0.0f, errcode, errbuf, errsz) ||
                    !rt_ep8t_gemm(st, d_gtmp, CUDA_R_16BF, ae, CUDA_R_16BF, da_e, CUDA_R_32F,
                                  R, I, me, true, false, lalpha, 0.0f, errcode, errbuf, errsz)) goto cleanup;
            }
        }
        if (nr_tot > 0) {
            uint64_t n_act = (uint64_t)(uint32_t)nr_tot * (uint64_t)(uint32_t)I;
            unsigned gx = (unsigned)((n_act + 255u) / 256u);
            if (gx > 65535u) gx = 65535u;
            CUdeviceptr cg = c_gt, cu = c_up;
            void *sb[] = {&cg, &cu, &d_dact, &d_dgate, &d_dup, &n_act};
            if (!rt_ep8t_launch(st, g_ep8t.fn_swiglu_bwd, gx, 1u, 256u, sb, errcode, errbuf, errsz)) goto cleanup;
        }
        for (int le = 0; le < E_local; ++le) {
            int r0 = pl->exp_offs[le];
            int me = pl->exp_offs[le + 1] - r0;
            if (me <= 0) continue;
            CUdeviceptr xe = c_lx + (size_t)r0 * (size_t)D * 2u;
            CUdeviceptr dge = d_dgate + (size_t)r0 * (size_t)I * 2u;
            CUdeviceptr due = d_dup + (size_t)r0 * (size_t)I * 2u;
            CUdeviceptr dxe = d_ldx + (size_t)r0 * (size_t)D * 2u;
            if (!rt_ep8t_dequant_expert(st, gc->dev_ptr + (uint64_t)(uint32_t)le * g_cw * 4u,
                                        gs->dev_ptr + (uint64_t)(uint32_t)le * g_sc * 4u, d_wtmp, I, D, errcode, errbuf, errsz) ||
                !rt_ep8t_gemm(st, dge, CUDA_R_16BF, d_wtmp, CUDA_R_16BF, dxe, CUDA_R_16BF,
                              me, D, I, false, false, 1.0f, 0.0f, errcode, errbuf, errsz)) goto cleanup;
            if (use_lora) {
                CUdeviceptr a_e = ga16->dev_ptr + (size_t)le * (size_t)R * (size_t)D * 2u;
                CUdeviceptr b_e = gb16->dev_ptr + (size_t)le * (size_t)I * (size_t)R * 2u;
                CUdeviceptr da_e = dga->dev_ptr + (size_t)le * (size_t)R * (size_t)D * 4u;
                CUdeviceptr db_e = dgb->dev_ptr + (size_t)le * (size_t)I * (size_t)R * 4u;
                if (!rt_ep8t_gemm(st, dge, CUDA_R_16BF, b_e, CUDA_R_16BF, d_gtmp, CUDA_R_16BF,
                                  me, R, I, false, false, 1.0f, 0.0f, errcode, errbuf, errsz) ||
                    !rt_ep8t_gemm(st, d_gtmp, CUDA_R_16BF, a_e, CUDA_R_16BF, dxe, CUDA_R_16BF,
                                  me, D, R, false, false, lalpha, 1.0f, errcode, errbuf, errsz) ||
                    !rt_ep8t_gemm(st, xe, CUDA_R_16BF, a_e, CUDA_R_16BF, d_htmp, CUDA_R_16BF,
                                  me, R, D, false, true, 1.0f, 0.0f, errcode, errbuf, errsz) ||
                    !rt_ep8t_gemm(st, dge, CUDA_R_16BF, d_htmp, CUDA_R_16BF, db_e, CUDA_R_32F,
                                  I, R, me, true, false, lalpha, 0.0f, errcode, errbuf, errsz) ||
                    !rt_ep8t_gemm(st, d_gtmp, CUDA_R_16BF, xe, CUDA_R_16BF, da_e, CUDA_R_32F,
                                  R, D, me, true, false, lalpha, 0.0f, errcode, errbuf, errsz)) goto cleanup;
            }
            if (!rt_ep8t_dequant_expert(st, uc->dev_ptr + (uint64_t)(uint32_t)le * g_cw * 4u,
                                        us->dev_ptr + (uint64_t)(uint32_t)le * g_sc * 4u, d_wtmp, I, D, errcode, errbuf, errsz) ||
                !rt_ep8t_gemm(st, due, CUDA_R_16BF, d_wtmp, CUDA_R_16BF, dxe, CUDA_R_16BF,
                              me, D, I, false, false, 1.0f, 1.0f, errcode, errbuf, errsz)) goto cleanup;
            if (use_lora) {
                CUdeviceptr a_e = ua16->dev_ptr + (size_t)le * (size_t)R * (size_t)D * 2u;
                CUdeviceptr b_e = ub16->dev_ptr + (size_t)le * (size_t)I * (size_t)R * 2u;
                CUdeviceptr da_e = dua->dev_ptr + (size_t)le * (size_t)R * (size_t)D * 4u;
                CUdeviceptr db_e = dub->dev_ptr + (size_t)le * (size_t)I * (size_t)R * 4u;
                if (!rt_ep8t_gemm(st, due, CUDA_R_16BF, b_e, CUDA_R_16BF, d_gtmp, CUDA_R_16BF,
                                  me, R, I, false, false, 1.0f, 0.0f, errcode, errbuf, errsz) ||
                    !rt_ep8t_gemm(st, d_gtmp, CUDA_R_16BF, a_e, CUDA_R_16BF, dxe, CUDA_R_16BF,
                                  me, D, R, false, false, lalpha, 1.0f, errcode, errbuf, errsz) ||
                    !rt_ep8t_gemm(st, xe, CUDA_R_16BF, a_e, CUDA_R_16BF, d_htmp, CUDA_R_16BF,
                                  me, R, D, false, true, 1.0f, 0.0f, errcode, errbuf, errsz) ||
                    !rt_ep8t_gemm(st, due, CUDA_R_16BF, d_htmp, CUDA_R_16BF, db_e, CUDA_R_32F,
                                  I, R, me, true, false, lalpha, 0.0f, errcode, errbuf, errsz) ||
                    !rt_ep8t_gemm(st, d_gtmp, CUDA_R_16BF, xe, CUDA_R_16BF, da_e, CUDA_R_32F,
                                  R, D, me, true, false, lalpha, 0.0f, errcode, errbuf, errsz)) goto cleanup;
            }
        }
    }

    /* 6. Unreorder local_dx -> d_drecv & reverse All-to-All combine -> d_dsend */
    if (ns > 0) {
        uint32_t uD = (uint32_t)D, rev1 = 1u;
        void *cp[] = {&d_drecv, &d_ldx, &d_spans, &ns, &uD, &rev1};
        if (!rt_ep8t_launch(st, g_ep8t.fn_copy_spans, ns, 1u, 256u, cp, errcode, errbuf, errsz)) goto cleanup;
    }
    if (!rt_ep8t_alltoallv(st, pg, d_drecv, pl->recv_cnt, pl->recv_off,
                           d_dsend, pl->send_cnt, pl->send_off, D, errcode, errbuf, errsz)) goto cleanup;

    /* 7. Scatter-add expert dx -> dx_out, then accumulate router dx_router (beta=1.0)! */
    {
        CUdeviceptr pp = p_perm, pdx = dx_out->dev_ptr;
        uint32_t uT = (uint32_t)T, uD = (uint32_t)D, uK = (uint32_t)K;
        void *sp[] = {&d_dsend, &pp, &pdx, &uT, &uD, &uK};
        if (!rt_ep8t_launch(st, g_ep8t.fn_scatter_dx, uT, 1u, 256u, sp, errcode, errbuf, errsz)) goto cleanup;
    }
    if (!rt_ep8t_gemm(st, d_dlogits, CUDA_R_16BF, w_rtr->dev_ptr, CUDA_R_16BF,
                      dx_out->dev_ptr, CUDA_R_16BF, T, D, E, false, false, 1.0f, 1.0f, errcode, errbuf, errsz))
        goto cleanup;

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
    if (strncmp(verb, "EP8T_", 5) != 0) return 0;
    payload[0] = '\0';
    static const struct { const char *name; int nargs; } verbs[] = {
        {"EP8T_PREPARE", 0},
        {"EP8T_COMM_STATS", 1},
        {"EP8T_LOAD_MOE_SHARD_W4", 12},
        {"EP8T_W4_QUANT_SYNTH", 5},
        {"EP8T_AUXFREE_BIAS_UPD", 5},
        {"EP8T_MOE_EP_FWD", 37},
        {"EP8T_MOE_EP_BWD", 40},
        {"EP8T_RELEASE_CACHES", 0},
    };
    int vi = -1;
    for (int i = 0; i < (int)(sizeof(verbs) / sizeof(verbs[0])); ++i) {
        if (strcmp(verb, verbs[i].name) == 0) vi = i;
    }
    if (vi < 0) {
        RT_EP8T_ERR("ERR_PARSE", "unknown EP8T verb");
        return -1;
    }
    if (ntoks != 3 + verbs[vi].nargs) {
        RT_EP8T_ERR("ERR_PARSE", "%s expects %d arguments", verb, verbs[vi].nargs);
        return -1;
    }
    if (g_ep8t.owner && g_ep8t.owner != st) {
        RT_EP8T_ERR("ERR_BUSY", "EP8T module is currently owned by another live session");
        return -1;
    }
    if (vi == 1) {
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
    switch (vi) {
        case 0:
            rt_ep8t_release_idle_comm_caches(st);
            return rt_ep8t_ensure_module(st, errcode, errbuf, errsz) ? 1 : -1;
        case 2: return rt_ep8t_load_moe_shard_w4(st, a, errcode, errbuf, errsz);
        case 3: return rt_ep8t_w4_quant_synth(st, a, errcode, errbuf, errsz);
        case 4: return rt_ep8t_auxfree_bias_upd(st, a, errcode, errbuf, errsz);
        case 5: return rt_ep8t_moe_ep_fwd(st, a, payload, psz, errcode, errbuf, errsz);
        case 6: return rt_ep8t_moe_ep_bwd(st, a, errcode, errbuf, errsz);
        case 7: rt_ep8t_release_all_caches(st); return 1;
        default: return -1;
    }
}

#endif /* ALIEN_ML_RT_CUDA_EP8_TRAIN_H */
