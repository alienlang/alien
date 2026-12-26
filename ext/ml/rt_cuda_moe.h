#ifndef ALIEN_ML_RT_CUDA_MOE_H
#define ALIEN_ML_RT_CUDA_MOE_H

#ifndef ALIEN_ML_HAVE_W8E_IO_CKPT_LEAVES
#error "ext/ml/rt_cuda_moe.h requires -DALIEN_ML_HAVE_W8E_IO_CKPT_LEAVES"
#endif

/* MoE CUDA driver boundary. W2G (rt_w2g_moe_leaves.aln) and W8E own validation,
 * launch/GEMM/zero/EP span planning, metadata verification, and verb decoding. */
#define RT_MOE_MAX_SPANS 132
#define RT_MOE_MAX_EXPERTS 128
#define RT_MOE_MAX_TOPK 8
#define RT_MOE_EP_WORLD 4
#define RT_MOE_EP_FIELDS 5

typedef struct { unsigned long long src, dst, bytes; } RtMoeSpan;
typedef struct { RtMoeSpan spans[RT_MOE_MAX_SPANS]; } RtMoeSpanList;

/* Pinned C-ABI structs matching ext/ml/kernels/rt_w2g_moe_leaves.aln (w2gm_as_*)
 * and ext/ml/kernels/rt_w8e_io_ckpt_leaves_c.aln (w8e_moe_*). */
typedef struct { uint64_t a, b, c; int64_t m, n, k, ta, tb; } W2gMoeGemmOp;
typedef struct { uint64_t x, gate_up, down, y, gu, act, xrow, arow; int64_t experts, dim, hidden; } W2gMoeBatchIn;
typedef struct { int64_t experts, rows, dim, hidden, is_bf16; uint64_t gu_ptr, act_ptr; } W2gMoeExpIn;
typedef struct {
    uint64_t peer_buf, exp_buf;
    int64_t first, experts, capacity, row_bytes, reverse, reserved;
    RtMoeSpanList list;
} W2gMoeEpSpanPlan;
typedef struct { uint32_t experts, dim, hidden, topk, dtype, rank, tokens, pad; } W2gMoeEpMetaHdr;
typedef struct { int64_t capacity; int32_t source_offsets[129], pad0, expert_offsets[33], pad1; } W2gMoeEpPlanOut;
typedef struct { int64_t is_ep, tokens, experts, topk, dim, hidden; } W2gMoeLayerIn;
typedef struct { int64_t v0, v1, v2, v3, v4, v5, v6, v7; } W2gMoeOut;

typedef struct { uint64_t handle; int64_t exp_dt, exp_numel; } W8eMoeSlotSpec;
typedef struct { uint64_t dev_ptr, dtype; } W8eMoeSlotRes;
typedef struct { uint64_t count, xb, ab, gb, d_wb, g_wb; } W8eMoeBwdExp;
typedef struct {
    uint64_t xstep, astep, downstep, gatestep, n, gu_cols, sw_fwd, sw_bwd, n_active, pad;
    W8eMoeBwdExp act[128];
} W8eMoeBwdPlan;
typedef struct { uint64_t count, x_off, w_off, y_off; } W8eMoeProjExp;
typedef struct { int m[128], k[128]; uint64_t stage_off, data_type, compute_type; } W8eMoeProjPlan;
typedef struct { int tokens, experts, topk, dim, hidden; } RtMoeLayerShape;
typedef struct { uint64_t dtype; int64_t numel; } W8eMoeAlloc;
typedef struct { uint64_t fn_id, gx, gy, bx, n_params, vals[10], ref_mask; } W8eMoeLaunch;
typedef struct {
    int64_t n_out, has_temp, zero_idx, zero_bytes;
    W8eMoeAlloc allocs[8];
    int64_t n_launches;
    W8eMoeLaunch launches[4];
} W8eMoeOpPlan;

#define W8M_O(T, f, o) (offsetof(T, f) == (o))
_Static_assert(sizeof(RtMoeSpan) == 24 && W8M_O(RtMoeSpan, src, 0) && W8M_O(RtMoeSpan, dst, 8) &&
                   W8M_O(RtMoeSpan, bytes, 16) && sizeof(W2gMoeGemmOp) == 64 &&
                   W8M_O(W2gMoeGemmOp, a, 0) && W8M_O(W2gMoeGemmOp, tb, 56) &&
                   sizeof(W2gMoeBatchIn) == 88 && W8M_O(W2gMoeBatchIn, xrow, 48) &&
                   W8M_O(W2gMoeBatchIn, hidden, 80) && sizeof(W2gMoeExpIn) == 56 &&
                   W8M_O(W2gMoeExpIn, act_ptr, 48) && sizeof(W2gMoeEpSpanPlan) == 3232 &&
                   W8M_O(W2gMoeEpSpanPlan, list, 64) && sizeof(W2gMoeEpMetaHdr) == 32 &&
                   W8M_O(W2gMoeEpMetaHdr, tokens, 24) && sizeof(W2gMoeEpPlanOut) == 664 &&
                   W8M_O(W2gMoeEpPlanOut, source_offsets, 8) &&
                   W8M_O(W2gMoeEpPlanOut, expert_offsets, 528) && sizeof(W2gMoeLayerIn) == 48 &&
                   W8M_O(W2gMoeLayerIn, hidden, 40) && sizeof(W2gMoeOut) == 64 &&
                   W8M_O(W2gMoeOut, v7, 56) && sizeof(RtMoeLayerShape) == 20 &&
                   W8M_O(RtMoeLayerShape, tokens, 0) && W8M_O(RtMoeLayerShape, experts, 4) &&
                   W8M_O(RtMoeLayerShape, topk, 8) && W8M_O(RtMoeLayerShape, dim, 12) &&
                   W8M_O(RtMoeLayerShape, hidden, 16), "W2gMoe ABI layout mismatch");
_Static_assert(sizeof(W8eMoeSlotSpec) == 24 && W8M_O(W8eMoeSlotSpec, handle, 0) &&
                   W8M_O(W8eMoeSlotSpec, exp_dt, 8) && W8M_O(W8eMoeSlotSpec, exp_numel, 16) &&
                   sizeof(W8eMoeSlotRes) == 16 && W8M_O(W8eMoeSlotRes, dev_ptr, 0) &&
                   W8M_O(W8eMoeSlotRes, dtype, 8) && sizeof(W8eMoeBwdExp) == 48 &&
                   W8M_O(W8eMoeBwdExp, count, 0) && W8M_O(W8eMoeBwdExp, xb, 8) &&
                   W8M_O(W8eMoeBwdExp, ab, 16) && W8M_O(W8eMoeBwdExp, gb, 24) &&
                   W8M_O(W8eMoeBwdExp, d_wb, 32) && W8M_O(W8eMoeBwdExp, g_wb, 40) &&
                   sizeof(W8eMoeBwdPlan) == 6224 && W8M_O(W8eMoeBwdPlan, xstep, 0) &&
                   W8M_O(W8eMoeBwdPlan, astep, 8) && W8M_O(W8eMoeBwdPlan, downstep, 16) &&
                   W8M_O(W8eMoeBwdPlan, gatestep, 24) && W8M_O(W8eMoeBwdPlan, n, 32) &&
                   W8M_O(W8eMoeBwdPlan, gu_cols, 40) && W8M_O(W8eMoeBwdPlan, sw_fwd, 48) &&
                   W8M_O(W8eMoeBwdPlan, sw_bwd, 56) && W8M_O(W8eMoeBwdPlan, n_active, 64) &&
                   W8M_O(W8eMoeBwdPlan, pad, 72) && W8M_O(W8eMoeBwdPlan, act, 80) &&
                   sizeof(W8eMoeProjExp) == 32 && W8M_O(W8eMoeProjExp, count, 0) &&
                   W8M_O(W8eMoeProjExp, x_off, 8) && W8M_O(W8eMoeProjExp, w_off, 16) &&
                   W8M_O(W8eMoeProjExp, y_off, 24) && sizeof(W8eMoeProjPlan) == 1048 &&
                   W8M_O(W8eMoeProjPlan, m, 0) && W8M_O(W8eMoeProjPlan, k, 512) &&
                   W8M_O(W8eMoeProjPlan, stage_off, 1024) && W8M_O(W8eMoeProjPlan, data_type, 1032) &&
                   W8M_O(W8eMoeProjPlan, compute_type, 1040) && sizeof(W8eMoeAlloc) == 16 &&
                   W8M_O(W8eMoeAlloc, dtype, 0) && W8M_O(W8eMoeAlloc, numel, 8) &&
                   sizeof(W8eMoeLaunch) == 128 && W8M_O(W8eMoeLaunch, fn_id, 0) &&
                   W8M_O(W8eMoeLaunch, gx, 8) && W8M_O(W8eMoeLaunch, gy, 16) &&
                   W8M_O(W8eMoeLaunch, bx, 24) && W8M_O(W8eMoeLaunch, n_params, 32) &&
                   W8M_O(W8eMoeLaunch, vals, 40) && W8M_O(W8eMoeLaunch, ref_mask, 120) &&
                   sizeof(W8eMoeOpPlan) == 680 && W8M_O(W8eMoeOpPlan, n_out, 0) &&
                   W8M_O(W8eMoeOpPlan, has_temp, 8) && W8M_O(W8eMoeOpPlan, zero_idx, 16) &&
                   W8M_O(W8eMoeOpPlan, zero_bytes, 24) && W8M_O(W8eMoeOpPlan, allocs, 32) &&
                   W8M_O(W8eMoeOpPlan, n_launches, 160) && W8M_O(W8eMoeOpPlan, launches, 168),
               "W8eMoe ABI layout mismatch");
_Static_assert(sizeof(RtSlot) == 224 && RT_MAX_SLOTS == 32768 && RT_HANDLE_SLOT_BITS == 15 &&
                   W8M_O(RtSlot, in_use, 0) && W8M_O(RtSlot, gen, 8) && W8M_O(RtSlot, dtype, 20) &&
                   W8M_O(RtSlot, numel, 24) && W8M_O(RtSlot, is_cuda, 48) &&
                   W8M_O(RtSlot, is_optim_state, 56) && W8M_O(RtSlot, dev_ptr, 104) &&
                   W8M_O(RtSlot, last_use_epoch, 160) && CUBLAS_COMPUTE_32F == 68 &&
                   CUBLAS_COMPUTE_32F_PEDANTIC == 69 && CUDA_R_32F == 0 && CUDA_R_16BF == 14 &&
                   CUBLAS_OP_N == 0 && CUBLAS_OP_T == 1 && DT_F32 == 0 && DT_I32 == 2 &&
                   DT_BF16 == 8 && RT_MOE_MAX_SPANS >= RT_MOE_MAX_EXPERTS + RT_MOE_EP_WORLD &&
                   RT_MOE_MAX_EXPERTS == 128 && RT_MOE_EP_WORLD == 4 && RT_MOE_EP_FIELDS == 5,
               "RtSlot/cuBLAS/MoE constants mismatch");
#undef W8M_O

#ifndef RT_CUDA_ERR_DIST_TIMEOUT
#define RT_CUDA_ERR_DIST_TIMEOUT RT_CUDA_ERROR_DIST_TIMEOUT
#endif
#if defined(ALIEN_ML_HAVE_GENERATED_PTX) && !defined(ALIEN_ML_HAVE_W2G_LEAVES)
#error "rt_cuda_moe.h requires -DALIEN_ML_HAVE_W2G_LEAVES with generated PTX"
#endif

static bool rt_moe_fail(char *errcode, char *errbuf, size_t errsz, const char *code, const char *detail) {
    strcpy(errcode, code);
    snprintf(errbuf, errsz, "%s", detail);
    return false;
}

#define M_RO const uint8_t *, int64_t
#define M_RW uint8_t *, int64_t
extern int64_t w8e_moe_build_batch_groups(M_RO, M_RO, M_RW);
extern int64_t w8e_moe_validate_slots(M_RW, M_RO, M_RW, int64_t);
extern int64_t w8e_moe_grouped_bwd_plan(M_RO, M_RO, M_RW);
extern int64_t w8e_moe_parse_verb_args(M_RO, M_RO, M_RW);
extern int64_t w8e_moe_ep_plan_hdr(M_RO, M_RO, M_RW);
extern int64_t w8e_moe_build_kernel_op(M_RW, M_RO, M_RW);
extern int64_t w8e_moe_fmt_handles(M_RO, int64_t, M_RW);

#ifdef ALIEN_ML_HAVE_W2G_LEAVES
extern int64_t w2gm_as_route_shape(int64_t, int64_t, int64_t);
extern int64_t w2gm_as_validate_offsets(M_RO, int64_t, int64_t);
extern int64_t w2gm_as_grouped_check(int64_t, int64_t, int64_t, int64_t, M_RW);
extern int64_t w2gm_as_layer_check(M_RO, M_RW);
extern int64_t w2gm_as_experts_plan(M_RO, M_RO, M_RW);
extern int64_t w2gm_as_copy_spans_grid(M_RO, int64_t);
extern int64_t w2gm_as_ep_verify_meta(M_RO, M_RO, M_RW);
extern int64_t w2gm_as_kernel_op_prep(M_RO, M_RW);
extern int64_t w2gm_as_kernel_op_patch(int64_t, int64_t, M_RW);
extern int64_t w2gm_as_dispatch_classify(M_RO, int64_t, M_RW);
extern int64_t w2gm_as_parse_ep_prefix(M_RO, M_RO, M_RW);
extern int64_t w2gm_as_gemm_ops(int64_t, M_RO, M_RO, M_RW);
extern int64_t w2gm_as_bwd_zero_spans(M_RO, M_RO, M_RW);
extern int64_t w2gm_as_batch_prep(M_RO, M_RO, M_RW, M_RW);
extern int64_t w2gm_as_ep_stage_spans(int64_t, M_RO, M_RO, M_RO, M_RW);
extern int64_t w2gm_as_dispatch_err(int64_t, M_RW, M_RW);
extern int64_t w2gm_as_resolve_launch_refs(M_RO, M_RW);
extern int64_t w2gm_as_bwd_launch_plan(M_RO, int64_t, M_RO, M_RW);
extern int64_t w2gm_as_ep_meta_prep(M_RO, int64_t, int64_t, M_RW, M_RW);
extern int64_t w2gm_as_cmd_unpack(M_RO, M_RO, M_RW);
#undef M_RO
#undef M_RW

/* Pure-Alien PTX emitted into build-time overlay rt_cuda_moe_ptx.h
 * by ext/ml/kernels/emit_ml_ptx.aln (source: ext/ml/kernels/emit_moe.aln;
 * 24 .visible .entry kernels, PTX 7.0 sm_80, 0 .local, 0 spills, 0 B stack). */
#ifdef ALIEN_ML_HAVE_GENERATED_PTX
#include "rt_cuda_moe_ptx.h"
#endif

#define MOE_IN(x) (const uint8_t *)&(x), (int64_t)sizeof(x)
#define MOE_OUT(x) (uint8_t *)&(x), (int64_t)sizeof(x)
#define MOE_EA errcode, errbuf, errsz

enum { MOE_F32_WIDE, MOE_BF16_WIDE, MOE_F32_SCALAR, MOE_BF16_SCALAR, MOE_MOVES };

/* cublasGemmGroupedBatchedEx (CUDA 12.5+). Matrix pointer arrays are device
 * resident, while group dimensions, operations and scalars are host arrays. */
typedef cublasStatus_t (*RtMoeCublasGrouped)(cublasHandle_t, const cublasOperation_t *, const cublasOperation_t *,
    const int *, const int *, const int *, const void *, const void *const *,
    cudaDataType_t, const int *, const void *const *, cudaDataType_t, const int *,
    const void *, void *const *, cudaDataType_t, const int *, int, const int *, cublasComputeType_t);

typedef CUdeviceptr RtMoeBatchPtrs[6][RT_MOE_MAX_EXPERTS];

typedef struct {
    bool probed, pending;
    RtMoeCublasGrouped gemm;
    CUresult (*host_free)(void *);
    CUresult (*stream_wait)(CUstream, CUevent, unsigned int);
    CUevent uploaded, consumed;
    RtMoeBatchPtrs *host;
    CUdeviceptr device;
} RtMoeBatch;

typedef struct {
    CUmodule module;
    RtMoeBatch batch;
    CUfunction fn[24];
} RtCudaMoe;

typedef struct {
    int rows[RT_MOE_MAX_EXPERTS], group_size[RT_MOE_MAX_EXPERTS];
    cublasOperation_t transpose[RT_MOE_MAX_EXPERTS], identity[RT_MOE_MAX_EXPERTS];
    float alpha[RT_MOE_MAX_EXPERTS], beta[RT_MOE_MAX_EXPERTS];
    int count;
} RtMoeBatchGroups;

_Static_assert(sizeof(RtMoeBatchGroups) == 3076 && offsetof(RtMoeBatchGroups, group_size) == 512 &&
                   offsetof(RtMoeBatchGroups, transpose) == 1024 && offsetof(RtMoeBatchGroups, identity) == 1536 &&
                   offsetof(RtMoeBatchGroups, alpha) == 2048 && offsetof(RtMoeBatchGroups, beta) == 2560 &&
                   offsetof(RtMoeBatchGroups, count) == 3072, "RtMoeBatchGroups layout mismatch");

static bool rt_moe_cuda(CUresult status, const char *op, char *errcode, char *errbuf, size_t errsz) {
    if (status == CUDA_SUCCESS) return true;
    strcpy(errcode, "ERR_CUDA");
    snprintf(errbuf, errsz, "%s failed: %d", op, status);
    return false;
}

/* Result of a host sync / synchronous copy behind the C3 legacy barrier (rt_cuda_sync,
 * rt_cu_dtoh, ...): RT_CUDA_ERR_DIST_TIMEOUT (stuck comm groups aborted, stream drained,
 * session healthy) keeps its own code. */
static bool rt_moe_sync_ok(RtState *st, CUresult status, const char *op, char *errcode, char *errbuf, size_t errsz) {
    if (status == CUDA_SUCCESS) return true;
    strcpy(errcode, rt_cuda_sync_errcode(st, status));
    if (status == RT_CUDA_ERR_DIST_TIMEOUT) snprintf(errbuf, errsz, "%.200s", g_rt_sync_errmsg);
    else snprintf(errbuf, errsz, "%s failed: %d", op, status);
    return false;
}

static bool rt_moe_set_err(int64_t cls, char *errcode, char *errbuf, size_t errsz) {
    int64_t el = errsz > (size_t)INT64_MAX ? INT64_MAX : (int64_t)errsz;
    (void)w2gm_as_dispatch_err(cls, (uint8_t *)errcode, 64, errsz ? (uint8_t *)errbuf : NULL, el);
    return false;
}

static bool rt_moe_validate_slots(RtState *st, const W8eMoeSlotSpec *spec, int count,
                                  W8eMoeSlotRes *res, char *errcode, char *errbuf, size_t errsz) {
    int64_t rc = w8e_moe_validate_slots(MOE_OUT(st->slots), (const uint8_t *)spec,
                                        (int64_t)count * (int64_t)sizeof(*spec), (uint8_t *)res,
                                        (int64_t)count * (int64_t)sizeof(*res), (int64_t)st->comp_epoch);
    if (rc == 0) return true;
    return rt_moe_set_err(rc == -1 ? -8 : -9, MOE_EA);
}

static CUdeviceptr rt_moe_alloc(RtState *st, RtDtype dt, int64_t n, uint64_t *out,
                                char *errcode, char *errbuf, size_t errsz) {
    int slot = rt_alloc_slot_ex(st, dt, n, false, out, errbuf, errsz);
    if (slot >= 0) return st->slots[slot].dev_ptr;
    strcpy(errcode, st->poisoned ? "ERR_SESSION_POISONED" : "ERR_OOM");
    return 0;
}

static void rt_moe_drop(RtState *st, uint64_t h) {
    if (h && rt_lookup_handle(st, h)) rt_free_slot_idx(st, rt_handle_slot(h));
}

static bool rt_moe_zero(RtState *st, CUdeviceptr ptr, size_t bytes, char *errcode, char *errbuf, size_t errsz) {
    return !bytes || rt_moe_cuda(st->cu.cuMemsetD8Async(ptr, 0, bytes, st->cu.stream), "MoE clear", MOE_EA);
}

static inline bool rt_moe_route_shape(int tokens, int experts, int topk) {
    return w2gm_as_route_shape(tokens, experts, topk) != 0;
}

/* The value -1 accepts either supported floating-point dtype. */
static RtSlot *rt_moe_slot(RtState *st, uint64_t handle, int dtype, int64_t numel,
                           char *errcode, char *errbuf, size_t errsz) {
    W8eMoeSlotSpec sp = {handle, dtype, numel};
    W8eMoeSlotRes rs = {0};
    return rt_moe_validate_slots(st, &sp, 1, &rs, MOE_EA) ? &st->slots[rt_handle_slot(handle)] : NULL;
}

static void rt_moe_batch_free(RtState *st, RtMoeBatch *batch) {
    bool cap_blocked = st && (st->cu.is_capturing || st->cu.capture_stuck);
    if (st && st->is_cuda && st->cu.loaded && !st->poisoned && !cap_blocked) {
        if (batch->pending && batch->consumed && st->cu.cuEventSynchronize)
            (void)st->cu.cuEventSynchronize(batch->consumed);
        if (batch->consumed && st->cu.cuEventDestroy_v2) (void)st->cu.cuEventDestroy_v2(batch->consumed);
        if (batch->uploaded && st->cu.cuEventDestroy_v2) (void)st->cu.cuEventDestroy_v2(batch->uploaded);
        if (batch->device && st->cu.cuMemFree_v2) (void)st->cu.cuMemFree_v2(batch->device);
        if (batch->host && batch->host_free) (void)batch->host_free(batch->host);
    } else if (cap_blocked && batch->host) {
        (void)rt_cublas_defer_stuck_handle(batch->host);
    }
    *batch = (RtMoeBatch){.probed = true};
}

static bool rt_moe_batch_init(RtState *st, RtMoeBatch *batch) {
    if (batch->probed) return batch->gemm != NULL;
    batch->probed = true;
    CUresult (*host_alloc)(void **, size_t, unsigned int) = NULL;
    rt_cuda_load_opt_sym(st->cu.dl_handle, "cuMemHostAlloc", &host_alloc);
    rt_cuda_load_opt_sym(st->cu.dl_handle, "cuMemFreeHost", &batch->host_free);
    rt_cuda_load_opt_sym(st->cu.dl_handle, "cuStreamWaitEvent", &batch->stream_wait);
    void *host = NULL;
    if (!host_alloc || !batch->host_free || !batch->stream_wait || !st->cu.cuMemcpyHtoDAsync_v2 ||
        !rt_cublas_load_sym(st->cublas.dl_handle, "cublasGemmGroupedBatchedEx", &batch->gemm) ||
        host_alloc(&host, sizeof(RtMoeBatchPtrs), 0) != CUDA_SUCCESS) goto fail;
    batch->host = host;
    memset(host, 0, sizeof(RtMoeBatchPtrs));
    if (st->cu.cuMemAlloc_v2(&batch->device, sizeof(RtMoeBatchPtrs)) == CUDA_SUCCESS &&
        st->cu.cuEventCreate(&batch->uploaded, 2u) == CUDA_SUCCESS &&
        st->cu.cuEventCreate(&batch->consumed, 2u) == CUDA_SUCCESS) return true;
fail:
    rt_moe_batch_free(st, batch);
    return false;
}

static bool rt_moe_batch_prepare(RtState *st, RtMoeBatch *batch, RtMoeBatchGroups *groups,
                                 RtDtype dt, CUdeviceptr x, CUdeviceptr gate_up, CUdeviceptr down,
                                 CUdeviceptr y, CUdeviceptr gu, CUdeviceptr act,
                                 const int32_t *offsets, int experts, int dim, int hidden,
                                 char *errcode, char *errbuf, size_t errsz) {
    if (batch->pending &&
        (!rt_moe_cuda(st->cu.cuEventSynchronize(batch->uploaded), "MoE grouped upload fence", MOE_EA) ||
         !rt_moe_cuda(batch->stream_wait(st->cu.stream, batch->consumed, 0), "MoE grouped GEMM fence", MOE_EA)))
        return false;
    int64_t ba[10] = {(int64_t)x, (int64_t)gate_up, (int64_t)down, (int64_t)y, (int64_t)gu, (int64_t)act,
                      (int64_t)rt_dtype_size(dt), experts, dim, hidden};
    int64_t gi[6] = {0};
    int64_t ob = (int64_t)(experts + 1) * 4;
    if (w2gm_as_batch_prep(MOE_IN(ba), (const uint8_t *)offsets, ob,
                           (uint8_t *)batch->host, (int64_t)sizeof(*batch->host), MOE_OUT(gi)) < 0 ||
        w8e_moe_build_batch_groups((const uint8_t *)offsets, ob, MOE_IN(gi), MOE_OUT(*groups)) < 0)
        return rt_moe_fail(MOE_EA, "ERR_INVALID_ARG", "MoE batch pointer build failed");
    if (!rt_moe_cuda(st->cu.cuMemcpyHtoDAsync_v2(batch->device, batch->host, sizeof(*batch->host), st->cu.stream),
                     "MoE grouped pointer upload", MOE_EA)) return false;
    if (rt_moe_cuda(st->cu.cuEventRecord(batch->uploaded, st->cu.stream), "MoE grouped upload event", MOE_EA))
        return true;
    /* The pinned source must outlive the asynchronous copy even on failure. */
    (void)rt_cuda_sync(st);
    return false;
}

static bool rt_moe_batch_record(RtState *st, RtMoeBatch *batch, char *errcode, char *errbuf, size_t errsz) {
    CUresult status = st->cu.cuEventRecord(batch->consumed, st->cu.stream);
    if (status == CUDA_SUCCESS) {
        batch->pending = true;
        return true;
    }
    (void)rt_cuda_sync(st);
    return rt_moe_cuda(status, "MoE grouped completion event", MOE_EA);
}

static void rt_moe_shutdown(RtState *st) {
    RtCudaMoe *ctx = st->cu.moe;
    if (!ctx) return;
    rt_moe_batch_free(st, &ctx->batch);
    bool cap_blocked = st->cu.is_capturing || st->cu.capture_stuck;
    if (ctx->module) {
        if (st->cu.loaded && !st->poisoned && !cap_blocked && st->cu.cuModuleUnload)
            (void)st->cu.cuModuleUnload(ctx->module);
        else if (cap_blocked) (void)rt_cublas_defer_stuck_handle((void *)ctx->module);
    }
    free(ctx);
    st->cu.moe = NULL;
}

static RtCudaMoe *rt_moe_module(RtState *st, char *errcode, char *errbuf, size_t errsz) {
    if (st->cu.moe) return st->cu.moe;
#ifndef ALIEN_ML_HAVE_GENERATED_PTX
    rt_moe_fail(MOE_EA, "ERR_NO_CUDA", "MoE built without generated PTX overlay");
    return NULL;
#else
    RtCudaMoe *ctx = calloc(1, sizeof(*ctx));
    if (!ctx) {
        rt_moe_fail(MOE_EA, "ERR_OOM", "MoE module state allocation failed");
        return NULL;
    }
    st->cu.moe = ctx;
    if (!rt_moe_cuda(st->cu.cuModuleLoadDataEx(&ctx->module, RT_CUDA_MOE_PTX, 0, NULL, NULL), "MoE PTX load", MOE_EA))
        goto failed;
    static const char *const fn_names[24] = {
        "moe_route_f32", "moe_route_bf16", "moe_aux_parts", "moe_prefix", "moe_layout", "moe_layout_det",
        "moe_permute_f32x4", "moe_permute_bf16x8", "moe_permute_f32", "moe_permute_bf16",
        "moe_combine_f32x4", "moe_combine_bf16x8", "moe_combine_f32", "moe_combine_bf16",
        "moe_unperm_bwd_f32x4", "moe_unperm_bwd_bf16x8", "moe_unperm_bwd_f32", "moe_unperm_bwd_bf16",
        "moe_router_bwd", "moe_swiglu_f32", "moe_swiglu_bf16", "moe_swiglu_bwd_f32", "moe_swiglu_bwd_bf16",
        "moe_copy_spans"
    };
    for (int i = 0; i < 24; ++i) {
        if (!rt_moe_cuda(st->cu.cuModuleGetFunction(&ctx->fn[i], ctx->module, fn_names[i]), fn_names[i], MOE_EA))
            goto failed;
    }
    return ctx;
failed:
    rt_moe_shutdown(st);
    return NULL;
#endif
}

static bool rt_moe_launch(RtState *st, CUfunction fn, unsigned gx, unsigned gy, unsigned block,
                          void **args, char *errcode, char *errbuf, size_t errsz) {
    if (!gx) return true;
    if (!rt_moe_cuda(st->cu.cuLaunchKernel(fn, gx, gy, 1, block, 1, 1, 0, st->cu.stream, args, NULL),
                     "MoE kernel launch", MOE_EA)) return false;
    st->cuda_launches++;
    return true;
}

static bool rt_moe_copy_spans(RtState *st, const RtMoeSpanList *list, unsigned count,
                              char *errcode, char *errbuf, size_t errsz) {
    int64_t gx = w2gm_as_copy_spans_grid(MOE_IN(list->spans), (int64_t)count);
    if (gx < 0) return rt_moe_fail(MOE_EA, "ERR_INVALID_ARG", "MoE dispatch span count exceeds limit");
    if (gx == 0) return true;
    RtCudaMoe *ctx = rt_moe_module(st, MOE_EA);
    void *args[] = {(void *)list};
    return ctx && rt_moe_launch(st, ctx->fn[23], (unsigned)gx, count, 256, args, MOE_EA);
}

/* Unified executor for kernel-only MoE ops (0=ROUTE, 1=PERMUTE, 2=COMBINE, 3=UNPERM_BWD,
 * 4=ROUTER_BWD). */
static bool rt_moe_exec_kernel_op(RtState *st, int op, const uint64_t hs[5], int a, int b, int c,
                                  float auxgrad, uint64_t *out, int n_out_clr,
                                  char *errcode, char *errbuf, size_t errsz) {
    memset(out, 0, (size_t)n_out_clr * sizeof(*out));
    if (op <= 2) {
        if (!st->is_cuda || !st->cu.loaded) return rt_moe_set_err(-3, MOE_EA);
        if (st->cu.is_capturing) return rt_moe_set_err(-4, MOE_EA);
    }
    float scale = 0.0f;
    if (a > 0 && c > 0) {
        if (op == 0) scale = (float)((double)b / ((double)a * ((double)a * (double)c)));
        else if (op == 4) scale = (float)((double)auxgrad * b / ((double)a * ((double)a * (double)c)));
    }
    uint32_t sc_u32 = 0;
    memcpy(&sc_u32, &scale, 4);
    int64_t hdr[13] = {op, (int64_t)hs[0], (int64_t)hs[1], (int64_t)hs[2], (int64_t)hs[3], (int64_t)hs[4],
                       a, b, c, st->deterministic, sc_u32, (int64_t)st->comp_epoch, isfinite(auxgrad)};
    uint64_t in[18] = {0};
    int64_t krc = w2gm_as_kernel_op_prep(MOE_IN(hdr), MOE_OUT(in));
    if (krc != 0) return rt_moe_set_err(krc - 4, MOE_EA);
    W8eMoeOpPlan P;
    int64_t prc = w8e_moe_build_kernel_op(MOE_OUT(st->slots), MOE_IN(in), MOE_OUT(P));
    if (prc != 0) return rt_moe_set_err(prc == -1 ? -8 : -9, MOE_EA);
    RtCudaMoe *ctx = rt_moe_module(st, MOE_EA);
    if (!ctx) return false;
    (void)w2gm_as_kernel_op_patch(op, c, MOE_OUT(P));
    CUdeviceptr dev[8] = {0};
    uint64_t temp_h = 0;
    bool ok = true;
    for (int64_t i = 0; ok && i < P.n_out; ++i) {
        dev[i] = rt_moe_alloc(st, (RtDtype)P.allocs[i].dtype, P.allocs[i].numel, &out[i], MOE_EA);
        ok = dev[i] != 0;
    }
    if (ok && P.has_temp) {
        dev[7] = rt_moe_alloc(st, (RtDtype)P.allocs[7].dtype, P.allocs[7].numel, &temp_h, MOE_EA);
        ok = dev[7] != 0;
    }
    if (ok && P.zero_idx >= 0) ok = rt_moe_zero(st, dev[P.zero_idx], (size_t)P.zero_bytes, MOE_EA);
    for (int64_t l = 0; ok && l < P.n_launches; ++l) {
        W8eMoeLaunch *L = &P.launches[l];
        void *args[10];
        int64_t np = w2gm_as_resolve_launch_refs(MOE_IN(dev), MOE_OUT(*L));
        for (int64_t p = 0; p < np; ++p) args[p] = &L->vals[p];
        ok = np >= 0 && rt_moe_launch(st, ctx->fn[L->fn_id], (unsigned)L->gx, (unsigned)L->gy,
                                      (unsigned)L->bx, args, MOE_EA);
    }
    rt_moe_drop(st, temp_h);
    if (!ok) {
        for (int i = 0; i < n_out_clr; ++i) rt_moe_drop(st, out[i]);
        memset(out, 0, (size_t)n_out_clr * sizeof(*out));
    }
    return ok;
}

static bool rt_moe_route(RtState *st, uint64_t lh, int t, int e, int k, uint64_t out[7],
                         char *errcode, char *errbuf, size_t errsz) {
    uint64_t hs[5] = {lh, 0, 0, 0, 0};
    return rt_moe_exec_kernel_op(st, 0, hs, t, e, k, 0.0f, out, 7, MOE_EA);
}

static bool rt_moe_permute(RtState *st, uint64_t xh, uint64_t mh, int t, int k, int d,
                           uint64_t *oh, char *errcode, char *errbuf, size_t errsz) {
    uint64_t hs[5] = {xh, mh, 0, 0, 0};
    return rt_moe_exec_kernel_op(st, 1, hs, t, k, d, 0.0f, oh, 1, MOE_EA);
}

/* A null weights handle selects the inverse-permute gradient (unit weights). */
static bool rt_moe_combine(RtState *st, uint64_t sh, uint64_t mh, uint64_t wh, int t, int k,
                           int d, uint64_t *oh, char *errcode, char *errbuf, size_t errsz) {
    uint64_t hs[5] = {sh, mh, wh, 0, 0};
    return rt_moe_exec_kernel_op(st, 2, hs, t, k, d, 0.0f, oh, 1, MOE_EA);
}

static bool rt_moe_unperm_bwd(RtState *st, const uint64_t in[4], int t, int k, int d,
                              uint64_t out[2], char *errcode, char *errbuf, size_t errsz) {
    uint64_t hs[5] = {in[0], in[1], in[2], in[3], 0};
    return rt_moe_exec_kernel_op(st, 3, hs, t, k, d, 0.0f, out, 2, MOE_EA);
}

static bool rt_moe_router_bwd(RtState *st, const uint64_t hs[5], int t, int e, int k, float ag,
                              uint64_t *out, char *errcode, char *errbuf, size_t errsz) {
    return rt_moe_exec_kernel_op(st, 4, hs, t, e, k, ag, out, 1, MOE_EA);
}

/* Copy only the small expert schedule. Validation prevents forged offsets
 * from turning into unchecked cuBLAS submatrix addresses. */
static bool rt_moe_read_offsets(RtState *st, uint64_t h, int rows, int experts, int32_t out[RT_MOE_MAX_EXPERTS + 1],
                                char *errcode, char *errbuf, size_t errsz) {
    if (rows < 0 || experts < 1 || experts > RT_MOE_MAX_EXPERTS)
        return rt_moe_fail(MOE_EA, "ERR_INVALID_ARG", "invalid MoE offset dimensions");
    RtSlot *slot = rt_moe_slot(st, h, DT_I32, experts + 1, MOE_EA);
    if (!slot || !rt_moe_sync_ok(st, rt_cuda_sync(st), "MoE offset synchronization", MOE_EA) ||
        !rt_moe_sync_ok(st, rt_cu_dtoh(st, out, slot->dev_ptr, slot->nbytes), "MoE offset copy", MOE_EA))
        return false;
    int64_t vr = w2gm_as_validate_offsets((const uint8_t *)out, (int64_t)(experts + 1) * 4, rows, experts);
    return vr == 0 || rt_moe_fail(MOE_EA, "ERR_INVALID_ARG",
                                  vr == 1 ? "MoE offsets must start at zero and end at row count"
                                          : "MoE offsets must be nondecreasing");
}

static bool rt_moe_run_gemms(RtState *st, RtDtype dt, const W2gMoeGemmOp *ops, int64_t nops,
                             char *errcode, char *errbuf, size_t errsz) {
    for (int64_t i = 0; i < nops; ++i) {
        const W2gMoeGemmOp *g = &ops[i];
        RtSlot a = {.dtype = dt, .is_cuda = true, .dev_ptr = g->a, .numel = g->m * g->k};
        RtSlot b = {.dtype = dt, .is_cuda = true, .dev_ptr = g->b, .numel = g->n * g->k};
        RtSlot c = {.dtype = dt, .is_cuda = true, .dev_ptr = g->c, .numel = g->m * g->n};
        if (!rt_cublas_gemm(st, &a, &b, &c, (int)g->m, (int)g->n, (int)g->k, g->ta != 0, g->tb != 0, errbuf, errsz)) {
            strcpy(errcode, "ERR_CUBLAS");
            return false;
        }
    }
    return true;
}

static bool rt_moe_project(RtState *st, const RtMoeBatch *batch, const RtMoeBatchGroups *groups,
                           RtDtype dt, int stage, CUdeviceptr x, CUdeviceptr weights,
                           CUdeviceptr y, const int32_t *offsets, int experts, int cols,
                           int depth, char *errcode, char *errbuf, size_t errsz) {
    if (batch) {
        /* Older libraries or kernels may reject this grouped shape (8=ARCH_MISMATCH,
         * 15=NOT_SUPPORTED). Serial expert projection stays available for those cases. */
        W8eMoeProjPlan pp;
        int64_t pi[6] = {1, groups->count, cols, depth, stage, dt == DT_BF16};
        uint8_t z = 0;
        cublasStatus_t status = (cublasStatus_t)7;
        if (w8e_moe_build_batch_groups(&z, 0, MOE_IN(pi), MOE_OUT(pp)) >= 0) {
            size_t stride = RT_MOE_MAX_EXPERTS * sizeof(CUdeviceptr);
            CUdeviceptr ptr = batch->device + (size_t)pp.stage_off;
            status = batch->gemm(st->cublas.handle, groups->transpose, groups->identity, pp.m,
                                 groups->rows, pp.k, groups->alpha,
                                 (const void *const *)(uintptr_t)ptr, (cudaDataType_t)pp.data_type,
                                 pp.k, (const void *const *)(uintptr_t)(ptr + stride),
                                 (cudaDataType_t)pp.data_type, pp.k, groups->beta,
                                 (void *const *)(uintptr_t)(ptr + stride * 2),
                                 (cudaDataType_t)pp.data_type, pp.m, groups->count,
                                 groups->group_size, (cublasComputeType_t)pp.compute_type);
            if (status == CUBLAS_STATUS_SUCCESS) {
                st->cublas_calls++;
                return true;
            }
        }
        if (status != (cublasStatus_t)8 && status != (cublasStatus_t)15) {
            strcpy(errcode, "ERR_CUBLAS");
            snprintf(errbuf, errsz, "MoE cuBLAS grouped GEMM failed: %d", status);
            return false;
        }
    }
    W8eMoeProjExp exps[RT_MOE_MAX_EXPERTS];
    int64_t pi[9] = {1, experts, cols, depth, (int64_t)rt_dtype_size(dt), 0, 0, 0, 0};
    int64_t na = w8e_moe_grouped_bwd_plan((const uint8_t *)offsets, (int64_t)(experts + 1) * 4,
                                          MOE_IN(pi), MOE_OUT(exps));
    W2gMoeGemmOp ops[RT_MOE_MAX_EXPERTS];
    int64_t oa[6] = {na, (int64_t)x, (int64_t)weights, (int64_t)y, cols, depth};
    int64_t nops = na >= 0 ? w2gm_as_gemm_ops(0, MOE_IN(exps), MOE_IN(oa), MOE_OUT(ops)) : -1;
    if (nops < 0) return rt_moe_fail(MOE_EA, "ERR_INVALID_ARG", "MoE projection plan failed");
    return rt_moe_run_gemms(st, dt, ops, nops, MOE_EA);
}

/* One packed gate/up projection and one down projection per nonempty expert.
 * Two grouped launches share one fused activation over all expert rows. */
static bool rt_moe_experts(RtState *st, RtDtype dt, CUdeviceptr x, CUdeviceptr gate_up,
                           CUdeviceptr down, CUdeviceptr y, const int32_t *offsets,
                           int rows, int experts, int dim, int hidden, char *errcode, char *errbuf, size_t errsz) {
    if (!rows) return true;
    RtCudaMoe *ctx = rt_moe_module(st, MOE_EA);
    if (!ctx) return false;
    if (!st->cublas.loaded || (dt == DT_BF16 && !st->cublas.cublasGemmEx))
        return rt_moe_fail(MOE_EA, "ERR_UNSUPPORTED", "MoE grouped GEMM requires cuBLAS");
    uint64_t gu_h = 0, act_h = 0;
    unsigned long long n = (unsigned long long)rows * (unsigned long long)hidden;
    CUdeviceptr gu = rt_moe_alloc(st, dt, (int64_t)(n * 2), &gu_h, MOE_EA);
    if (!gu) return false;
    CUdeviceptr act = rt_moe_alloc(st, dt, (int64_t)n, &act_h, MOE_EA);
    bool ok = false;
    RtMoeBatch *batch = NULL;
    if (!act) goto done;
    W2gMoeExpIn ei = {experts, rows, dim, hidden, dt == DT_BF16, gu, act};
    W2gMoeOut eo = {0};
    if (w2gm_as_experts_plan((const uint8_t *)offsets, (int64_t)(experts + 1) * 4, MOE_IN(ei), MOE_OUT(eo)) != 0)
        goto done;
    RtMoeBatchGroups groups = {.count = 0};
    if (eo.v1 && rt_moe_batch_init(st, &ctx->batch)) {
        if (!rt_moe_batch_prepare(st, &ctx->batch, &groups, dt, x, gate_up, down, y, gu, act,
                                  offsets, experts, dim, hidden, MOE_EA)) goto done;
        batch = &ctx->batch;
    }
    void *args[] = {&gu, &act, &n, &hidden};
    ok = rt_moe_project(st, batch, &groups, dt, 0, x, gate_up, gu, offsets, experts, hidden * 2, dim, MOE_EA) &&
         rt_moe_launch(st, ctx->fn[19 + (dt == DT_BF16)], (unsigned)eo.v3, 1, 256, args, MOE_EA) &&
         rt_moe_project(st, batch, &groups, dt, 1, act, down, y, offsets, experts, dim, hidden, MOE_EA);
done:
    if (batch) {
        if (ok) {
            ok = rt_moe_batch_record(st, batch, MOE_EA);
        } else {
            char cc[64], cm[128];
            (void)rt_moe_batch_record(st, batch, cc, cm, sizeof(cm));
        }
    }
    rt_moe_drop(st, act_h);
    rt_moe_drop(st, gu_h);
    return ok;
}

/* Shared dimension check, input-slot validation, and offset readback for GROUPED / GROUPED_BWD. */
static bool rt_moe_grouped_prep(RtState *st, RtDtype dt, const uint64_t *in, bool bwd, int rows,
                                int experts, int dim, int hidden, W2gMoeOut *go, W8eMoeSlotRes *rs,
                                int32_t offsets[RT_MOE_MAX_EXPERTS + 1], char *errcode, char *errbuf, size_t errsz) {
    if (w2gm_as_grouped_check(rows, experts, dim, hidden, MOE_OUT(*go)) != 0)
        return rt_moe_fail(MOE_EA, "ERR_INVALID_ARG", "invalid MoE expert dimensions");
    W8eMoeSlotSpec sp[4] = {{in[0], dt, go->v1}, {bwd ? in[1] : in[2], dt, bwd ? go->v1 : go->v0},
                            {in[3], dt, bwd ? go->v0 : go->v2}, {bwd ? in[4] : 0, dt, go->v2}};
    return rt_moe_validate_slots(st, sp, bwd ? 4 : 3, rs, MOE_EA) &&
           rt_moe_read_offsets(st, in[bwd ? 2 : 1], rows, experts, offsets, MOE_EA);
}

static bool rt_moe_grouped(RtState *st, RtDtype dt, const uint64_t in[4], int rows, int experts,
                           int dim, int hidden, uint64_t *out, char *errcode, char *errbuf, size_t errsz) {
    W2gMoeOut go = {0};
    W8eMoeSlotRes rs[4];
    int32_t offsets[RT_MOE_MAX_EXPERTS + 1];
    if (!rt_moe_grouped_prep(st, dt, in, false, rows, experts, dim, hidden, &go, rs, offsets, MOE_EA)) return false;
    CUdeviceptr y = rt_moe_alloc(st, dt, go.v1, out, MOE_EA);
    return y && rt_moe_experts(st, dt, rs[0].dev_ptr, rs[1].dev_ptr, rs[2].dev_ptr, y,
                               offsets, rows, experts, dim, hidden, MOE_EA);
}

/* Recompute packed gate/up and activation from the caller's inputs. All
 * projections use FP32 accumulation, rounding each BF16 result on store. */
static bool rt_moe_grouped_bwd(RtState *st, RtDtype dt, const uint64_t in[5], int rows, int experts,
                               int dim, int hidden, uint64_t out[3], char *errcode, char *errbuf, size_t errsz) {
    W2gMoeOut go = {0};
    W8eMoeSlotRes rs[4];
    int32_t offsets[RT_MOE_MAX_EXPERTS + 1];
    if (!rt_moe_grouped_prep(st, dt, in, true, rows, experts, dim, hidden, &go, rs, offsets, MOE_EA)) return false;
    CUdeviceptr dx = rt_moe_alloc(st, dt, go.v1, &out[0], MOE_EA);
    CUdeviceptr dgate = dx ? rt_moe_alloc(st, dt, go.v0, &out[1], MOE_EA) : 0;
    CUdeviceptr ddown = dgate ? rt_moe_alloc(st, dt, go.v2, &out[2], MOE_EA) : 0;
    if (!ddown) return false;
    uint64_t zsp[RT_MOE_MAX_EXPERTS * 4];
    int64_t ob = (int64_t)(experts + 1) * 4;
    int64_t za[6] = {experts, dim, hidden, (int64_t)rt_dtype_size(dt), (int64_t)dgate, (int64_t)ddown};
    int64_t nz = w2gm_as_bwd_zero_spans((const uint8_t *)offsets, ob, MOE_IN(za), MOE_OUT(zsp));
    if (nz < 0) return rt_moe_fail(MOE_EA, "ERR_INVALID_ARG", "MoE zero-run planning failed");
    for (int64_t r = 0; r < nz; ++r) {
        if (!rt_moe_zero(st, zsp[r * 2], (size_t)zsp[r * 2 + 1], MOE_EA)) return false;
    }
    if (rows == 0) return true;
    RtCudaMoe *ctx = rt_moe_module(st, MOE_EA);
    if (!ctx) return false;
    uint64_t gu_h = 0, act_h = 0, dact_h = 0;
    unsigned long long n = (unsigned long long)rows * (unsigned long long)hidden;
    CUdeviceptr gu = rt_moe_alloc(st, dt, (int64_t)(n * 2), &gu_h, MOE_EA);
    CUdeviceptr act = gu ? rt_moe_alloc(st, dt, (int64_t)n, &act_h, MOE_EA) : 0;
    CUdeviceptr dact = act ? rt_moe_alloc(st, dt, (int64_t)n, &dact_h, MOE_EA) : 0;
    bool ok = false;
    W8eMoeBwdPlan bp;
    int64_t bi[9] = {0, experts, rows, dim, hidden, dt == DT_BF16, (int64_t)gu, (int64_t)act, (int64_t)dact};
    if (!dact) goto done;
    if (w8e_moe_grouped_bwd_plan((const uint8_t *)offsets, ob, MOE_IN(bi), MOE_OUT(bp)) < 0) {
        rt_moe_fail(MOE_EA, "ERR_INVALID_ARG", "MoE backward schedule failed");
        goto done;
    }
    int64_t lp[24] = {0};
    int64_t ptrs[12] = {(int64_t)rs[0].dev_ptr, (int64_t)rs[1].dev_ptr, (int64_t)rs[2].dev_ptr,
                        (int64_t)rs[3].dev_ptr, (int64_t)gu, (int64_t)act, (int64_t)dact, (int64_t)dx,
                        (int64_t)dgate, (int64_t)ddown, dim, hidden};
    void *fwd_args[] = {&gu, &act, &n, &hidden};
    void *bwd_args[] = {&gu, &dact, &n, &hidden};
    W2gMoeGemmOp gops[RT_MOE_MAX_EXPERTS * 2];
    int64_t n1 = w2gm_as_bwd_launch_plan(MOE_IN(bp), dt == DT_BF16, MOE_IN(ptrs), MOE_OUT(lp)) == 0
                     ? w2gm_as_gemm_ops(1, MOE_IN(bp), (const uint8_t *)(lp + 6), 72, MOE_OUT(gops)) : -1;
    /* Every lane owns its gate/up pair, allowing gradients to replace the saved projection. */
    ok = n1 >= 0 && rt_moe_project(st, NULL, NULL, dt, 0, rs[0].dev_ptr, rs[2].dev_ptr, gu, offsets, experts,
                        (int)lp[0], dim, MOE_EA) &&
         rt_moe_launch(st, ctx->fn[lp[1]], (unsigned)lp[2], 1, 256, fwd_args, MOE_EA) &&
         rt_moe_run_gemms(st, dt, gops, n1, MOE_EA) &&
         rt_moe_launch(st, ctx->fn[lp[3]], (unsigned)lp[4], 1, 256, bwd_args, MOE_EA);
    if (ok) {
        int64_t n2 = w2gm_as_gemm_ops(2, MOE_IN(bp), (const uint8_t *)(lp + 15), 72, MOE_OUT(gops));
        ok = n2 >= 0 && rt_moe_run_gemms(st, dt, gops, n2, MOE_EA);
    }
done:
    rt_moe_drop(st, dact_h);
    rt_moe_drop(st, act_h);
    rt_moe_drop(st, gu_h);
    return ok;
}

/* Layer-level forward and four-rank expert parallelism. Every rank stores one
 * contiguous shard of E/4 experts. Only fixed-size metadata crosses the host. */
static bool rt_moe_ep_copy(RtState *st, CUdeviceptr dst, CUdeviceptr src, size_t bytes,
                           char *errcode, char *errbuf, size_t errsz) {
    if (!bytes) return true;
    CUresult status = st->cu.cuMemcpyDtoDAsync_v2 ? st->cu.cuMemcpyDtoDAsync_v2(dst, src, bytes, st->cu.stream)
                          : (st->cu.cuMemcpyDtoD_v2 ? rt_cu_dtod(st, dst, src, bytes) : (CUresult)1);
    return rt_moe_sync_ok(st, status, "MoE dispatch copy", MOE_EA);
}

/* A copy always covers a whole expert/source span (source rows are already sorted by global
 * expert, so each peer uses one span), with no per-token host work. */
static bool rt_moe_ep_stage(RtState *st, int stage, CUdeviceptr peer_buf, CUdeviceptr other_buf,
                            const int32_t *counts, const int32_t *offs, int olen, int first,
                            int local, int capacity, size_t row_bytes, char *errcode, char *errbuf, size_t errsz) {
    W2gMoeEpSpanPlan plan;
    int64_t sa[6] = {(int64_t)peer_buf, (int64_t)other_buf, first, local, capacity, (int64_t)row_bytes};
    int64_t nr = w2gm_as_ep_stage_spans(stage, (const uint8_t *)counts, counts ? 2128 : 0,
                                        (const uint8_t *)offs, (int64_t)olen * 4, MOE_IN(sa), MOE_OUT(plan));
    if (nr < 0) return rt_moe_fail(MOE_EA, "ERR_INVALID_ARG", "MoE EP span plan failed");
    return rt_moe_copy_spans(st, &plan.list, (unsigned)nr, MOE_EA);
}

/* Reject-together for the EP verb (persist-dist C5):
 *
 * MOE_EP_FORWARD runs three collectives inside one RPC: the metadata all-gather (seq), the
 * dispatch all-to-all (seq + 1), and the combine all-to-all (seq + 2). Every rank issues them in
 * this order (SPMD), and each one is a verified C1/C2 collective whose schedule exchange fails on
 * every rank together when one rank joins poisoned (ERR_DIST_PEER_REJECTED, communicator
 * consistent, group healthy). *next names the collective this rank must join next: a local
 * failure before that collective's exchange leaves *next >= 0 so the dispatcher joins poisoned
 * (dist_end_collective). *next = -1 means nothing to join because the failing collective reached
 * its exchange, every rank decided identically from verified gathered data (metadata mismatch or
 * empty dispatch), or the last collective already completed. Collective destinations are
 * preallocated so OOM stays local before the exchange. */

/* TEST-ONLY (C5 probe): MOE_EP_FAULT <stage> arms a one-shot local failure of this rank's next
 * MOE_EP_FORWARD (pre, dispatch, combine, post, or none). */
enum {
    RT_MOE_FAULT_NONE, RT_MOE_FAULT_PRE, RT_MOE_FAULT_DISPATCH, RT_MOE_FAULT_COMBINE, RT_MOE_FAULT_POST
};
static int g_moe_ep_fault;
static const char *const g_moe_ep_fault_names[] = {"none", "pre", "dispatch", "combine", "post"};

static bool rt_moe_ep_fault(int stage, char *errcode, char *errbuf, size_t errsz) {
    if (g_moe_ep_fault != stage) return false;
    g_moe_ep_fault = RT_MOE_FAULT_NONE;
    strcpy(errcode, "ERR_MOE_FAULT_INJECTED");
    snprintf(errbuf, errsz, "injected local MoE EP failure at stage %s (MOE_EP_FAULT)", g_moe_ep_fault_names[stage]);
    return true;
}

/* Runs one verified collective of the EP verb as the stage *next names. On success *next advances
 * to `then` (-1 after the last collective); on failure it becomes -1 once the collective reached
 * its exchange. */
static bool rt_moe_ep_coll_end(int64_t *next, bool ok, int64_t then) {
    if (ok) {
        g_dist_preflight_entered = false;
        *next = then;
    } else if (g_dist_preflight_entered) {
        *next = -1;
    }
    return ok;
}
#define RT_MOE_EP_COLL(next, seq_k, then, call) \
    (g_dist_preflight_entered = false, *(next) = (seq_k), rt_moe_ep_coll_end((next), (call), (then)))

static bool rt_moe_ep_experts(RtState *st, RtDistGroup *pg, int pg_id, int64_t seq, RtDtype dtype,
                              RtMoeLayerShape s, CUdeviceptr sorted, CUdeviceptr gate,
                              CUdeviceptr down, uint64_t count_h, int64_t *next,
                              char *errcode, char *errbuf, size_t errsz) {
    int32_t counts[RT_MOE_EP_WORLD][RT_MOE_MAX_EXPERTS + RT_MOE_EP_FIELDS];
    int32_t header[RT_MOE_MAX_EXPERTS + RT_MOE_EP_FIELDS];
    W2gMoeEpPlanOut pout = {0};
    uint64_t send = 0, gathered = 0, out_h = 0, recv = 0, local_x = 0, local_y = 0, returned = 0;
    const int len = RT_MOE_EP_FIELDS + RT_MOE_MAX_EXPERTS;
    int64_t hi[8] = {0};
    W2gMoeEpMetaHdr hdr = {0};
    uint8_t z = 0;
    if (w2gm_as_ep_meta_prep(MOE_IN(s), dtype, pg->rank, MOE_OUT(hi), MOE_OUT(hdr)) != 0 ||
        w8e_moe_ep_plan_hdr(MOE_IN(hi), &z, 0, MOE_OUT(header)) < 0)
        return rt_moe_fail(MOE_EA, "ERR_INVALID_ARG", "invalid MoE EP metadata");
    bool ok = false;
    CUdeviceptr send_ptr = rt_moe_alloc(st, DT_I32, len, &send, MOE_EA);
    if (!send_ptr || !rt_moe_alloc(st, DT_I32, (int64_t)len * RT_MOE_EP_WORLD, &gathered, MOE_EA) ||
        !dist_host_to_slot(st, rt_lookup_handle(st, send), header, sizeof(header), MOE_EA) ||
        (count_h && !rt_moe_ep_copy(st, send_ptr + RT_MOE_EP_FIELDS * sizeof(int32_t),
                                    rt_lookup_handle(st, count_h)->dev_ptr,
                                    (size_t)s.experts * sizeof(int32_t), MOE_EA)) ||
        rt_moe_ep_fault(RT_MOE_FAULT_PRE, MOE_EA) || !RT_MOE_EP_COLL(next, seq, seq + 1,
                        rt_dist_allgather_into(st, pg_id, seq, send, gathered, &out_h, MOE_EA))) goto done;
    /* The all-gather completed (bounded wait): the legacy-barrier copy cannot block on a peer. */
    if (!rt_moe_sync_ok(st, rt_cu_dtoh(st, counts, rt_lookup_handle(st, gathered)->dev_ptr, sizeof(counts)),
                        "MoE count readback", MOE_EA)) goto done;
    /* Checks on the gathered metadata alone: every rank holds identical bytes and decides alike. */
    int64_t vm = w2gm_as_ep_verify_meta(MOE_IN(counts), MOE_IN(hdr), MOE_OUT(pout));
    rt_moe_drop(st, gathered);
    rt_moe_drop(st, send);
    gathered = send = 0;
    if (vm < 0) {
        /* Verified disagreement (C1 rule): abort consistently everywhere; communicator is idle,
         * so DIST_DESTROY tears it down gracefully and no rank joins anything further. */
        rt_dist_abort_group_consistent(pg);
        *next = -1;
        return rt_moe_fail(MOE_EA, "ERR_DIST_SCHEDULE_MISMATCH",
                           "MoE ranks disagree on the layer shape or token count metadata is invalid");
    }
    if (vm == 0) return rt_moe_fail(MOE_EA, "ERR_INVALID_ARG", "MoE token counts do not cover this rank's routes");
    int capacity = (int)pout.capacity;
    if (capacity == 0) {
        /* All ranks make the same empty-batch decision from verified counts, but a rank whose
         * count readback or coverage check failed joins seq + 1 poisoned (review L1), so run one
         * header-only verified exchange at seq + 1 so that rank rejects together with its peers. */
        DistPreflight npf = {pg_id, 5, seq + 1, 0, 0, 0};
        return RT_MOE_EP_COLL(next, seq + 1, -1, dist_nccl_preflight(st, pg, &npf, true, NULL, MOE_EA));
    }
    int64_t gi[8] = {1, s.experts, s.dim, (int64_t)dtype, pg->rank, capacity, 0, 0};
    int64_t go[5] = {0};
    if (w8e_moe_ep_plan_hdr(MOE_IN(gi), MOE_IN(pout.expert_offsets), MOE_OUT(go)) != 0)
        return rt_moe_fail(MOE_EA, "ERR_INVALID_ARG", "MoE dispatch size overflow");
    int local = (int)go[0], first = (int)go[1], rows = (int)go[2];
    size_t rb = (size_t)go[3];
    int64_t padded = go[4];
    /* Dispatch stage: preallocate the all-to-all destination so OOM stays local before exchange. */
    CUdeviceptr p = rt_moe_alloc(st, dtype, padded, &send, MOE_EA);
    if (!p || !rt_moe_alloc(st, dtype, padded, &recv, MOE_EA) ||
        !rt_moe_ep_stage(st, 0, p, sorted, NULL, pout.source_offsets, 4 * local + 1, 0, local,
                         capacity, rb, MOE_EA) || rt_moe_ep_fault(RT_MOE_FAULT_DISPATCH, MOE_EA) ||
        !RT_MOE_EP_COLL(next, seq + 1, seq + 2, rt_nccl_alltoall(st, pg_id, seq + 1, send, recv, &out_h, MOE_EA)))
        goto done;
    CUdeviceptr x = 0, y = 0;
    if (rows) {
        x = rt_moe_alloc(st, dtype, (int64_t)rows * s.dim, &local_x, MOE_EA);
        y = x ? rt_moe_alloc(st, dtype, (int64_t)rows * s.dim, &local_y, MOE_EA) : 0;
        if (!y || !rt_moe_ep_stage(st, 1, rt_lookup_handle(st, recv)->dev_ptr, x, &counts[0][0],
                             pout.expert_offsets, local + 1, first, local, capacity, rb, MOE_EA) ||
            !rt_moe_experts(st, dtype, x, gate, down, y, pout.expert_offsets, rows, local, s.dim, s.hidden, MOE_EA))
            goto done;
    }
    /* Combine stage. */
    if (!rt_moe_ep_stage(st, 2, p, y, &counts[0][0], pout.expert_offsets, local + 1, first, local,
                         capacity, rb, MOE_EA) || rt_moe_ep_fault(RT_MOE_FAULT_COMBINE, MOE_EA)) goto done;
    rt_moe_drop(st, recv);
    recv = 0;
    if (!rt_moe_alloc(st, dtype, padded, &returned, MOE_EA) || !RT_MOE_EP_COLL(next, seq + 2, -1,
                        rt_nccl_alltoall(st, pg_id, seq + 2, send, returned, &out_h, MOE_EA))) goto done;
    ok = rt_moe_ep_stage(st, 3, rt_lookup_handle(st, returned)->dev_ptr, sorted, NULL,
                         pout.source_offsets, 4 * local + 1, 0, local, capacity, rb, MOE_EA) &&
         !rt_moe_ep_fault(RT_MOE_FAULT_POST, MOE_EA);
done:
    /* Freed scratch goes through rt_free_slot_idx -> rt_cuda_free_slot_dev, which parks it while
     * any comm lane has pending work (C1 B1). The collectives above ran on the session stream and
     * completed (or were aborted and drained by rt_nccl_wait, else poisoned), so no NCCL kernel
     * still reads them. */
    rt_moe_drop(st, returned);
    rt_moe_drop(st, local_y);
    rt_moe_drop(st, local_x);
    rt_moe_drop(st, recv);
    rt_moe_drop(st, gathered);
    rt_moe_drop(st, send);
    return ok;
}

/* Both layer entry points retain caller-owned inputs and release every internal handle. */
static bool rt_moe_layer_forward(RtState *st, RtDistGroup *pg, int pg_id, int64_t seq,
                                 RtDtype dtype, const uint64_t ins[4], RtMoeLayerShape s,
                                 uint64_t *out, int64_t *ep_next, char *errcode, char *errbuf, size_t errsz) {
    W2gMoeLayerIn li = {pg != NULL, s.tokens, s.experts, s.topk, s.dim, s.hidden};
    W2gMoeOut lo = {0};
    int64_t lc = w2gm_as_layer_check(MOE_IN(li), MOE_OUT(lo));
    if (lc != 0) {
        return rt_moe_fail(MOE_EA, "ERR_INVALID_ARG", lc == -2 ? "MoE expert weight size overflow"
                                    : "invalid MoE layer or expert shard shape");
    }
    W8eMoeSlotSpec sp[4] = {{ins[0], pg ? -1 : (int)dtype, lo.v2}, {ins[1], -1, lo.v3},
                            {ins[2], pg ? -2 : (int)dtype, lo.v4}, {ins[3], pg ? -2 : (int)dtype, lo.v5}};
    W8eMoeSlotRes rs[4];
    if (!rt_moe_validate_slots(st, sp, 4, rs, MOE_EA)) return false;
    dtype = (RtDtype)rs[0].dtype;
    if (dtype != DT_F32 && dtype != DT_BF16)
        return rt_moe_fail(MOE_EA, "ERR_INVALID_ARG", "MoE layer requires f32 or bf16");
    uint64_t route[7] = {0}, sorted = 0, sorted_y = 0;
    bool ok = false;
    if (s.tokens && (!rt_moe_route(st, ins[1], s.tokens, s.experts, s.topk, route, MOE_EA) ||
                     !rt_moe_permute(st, ins[0], route[5], s.tokens, s.topk, s.dim, &sorted, MOE_EA))) goto done;
    if (pg) {
        CUdeviceptr x = sorted ? rt_lookup_handle(st, sorted)->dev_ptr : 0;
        if (!rt_moe_ep_experts(st, pg, pg_id, seq, dtype, s, x, rs[2].dev_ptr, rs[3].dev_ptr,
                               route[3], ep_next, MOE_EA)) goto done;
    } else if (s.tokens) {
        int32_t offsets[RT_MOE_MAX_EXPERTS + 1];
        int r = s.tokens * s.topk;
        if (!rt_moe_read_offsets(st, route[4], r, s.experts, offsets, MOE_EA)) goto done;
        CUdeviceptr y = rt_moe_alloc(st, dtype, (int64_t)r * s.dim, &sorted_y, MOE_EA);
        if (!y || !rt_moe_experts(st, dtype, rt_lookup_handle(st, sorted)->dev_ptr,
                                  rs[2].dev_ptr, rs[3].dev_ptr, y, offsets, r, (int)lo.v0, s.dim, s.hidden, MOE_EA))
            goto done;
    }
    ok = s.tokens ? rt_moe_combine(st, pg ? sorted : sorted_y, route[5], route[1],
                                   s.tokens, s.topk, s.dim, out, MOE_EA)
                  : rt_moe_alloc(st, dtype, 0, out, MOE_EA) != 0;
done:
    rt_moe_drop(st, sorted_y);
    rt_moe_drop(st, sorted);
    for (int i = 0; i < 7; ++i) rt_moe_drop(st, route[i]);
    return ok;
}

/* The device pool is shared by all session streams. Complete operations before the next RPC can
 * switch streams and recycle a released MoE allocation. The sync is the comm-aware bounded one
 * (C3): a timeout of comm work the stream waits on reports ERR_DIST_TIMEOUT without poisoning.
 * A failure that already set errcode keeps it. */
static bool rt_moe_finish(RtState *st, bool ok, char *errcode, char *errbuf, size_t errsz) {
    if (st->poisoned) {
        if (ok || !errcode[0]) rt_moe_fail(MOE_EA, "ERR_SESSION_POISONED", "session is poisoned");
        return false;
    }
    CUresult r = rt_cuda_sync(st);
    if (r != CUDA_SUCCESS) {
        if (ok || st->poisoned) (void)rt_moe_sync_ok(st, r, "MoE completion", MOE_EA);
        return false;
    }
    return ok;
}

/* EP local failure before collective `next` (>= 0): join its schedule exchange poisoned so every
 * rank fails it together and the group stays healthy (C1 reject-together). With
 * ALIEN_ML_DIST_REJECT_TOGETHER=0 peers time out and this rank aborts its communicator. */
static void rt_moe_ep_reject(RtState *st, RtDistGroup *pg, int pg_id, int64_t next) {
    if (!pg || next < 0 || pg->aborted || !pg->nccl_comm) return;
    const char *rt_env = getenv("ALIEN_ML_DIST_REJECT_TOGETHER");
    if (rt_env && !strcmp(rt_env, "0")) {
        rt_nccl_abort_comm(pg);
        return;
    }
    g_dist_preflight_entered = false;
    (void)dist_end_collective(st, false, pg_id, next);
}

static int64_t rt_moe_parse_toks(char **toks, int ntoks, int64_t kind, int64_t a, int64_t b,
                                 int64_t c, int64_t out[16]) {
    memset(out, 0, 16 * sizeof(*out));
    if (ntoks < 4 || ntoks > 20) return -2;
    uint8_t flat[1024];
    uint32_t spans[40];
    size_t pos = 0;
    for (int i = 0; i < ntoks; ++i) {
        size_t sl = toks[i] ? strlen(toks[i]) : 0;
        if (pos + sl > sizeof(flat)) return -2;
        spans[2 * i] = (uint32_t)pos;
        spans[2 * i + 1] = (uint32_t)sl;
        if (sl) {
            memcpy(flat + pos, toks[i], sl);
            pos += sl;
        }
    }
    out[0] = kind;
    out[1] = ntoks;
    out[2] = a;
    out[3] = b;
    out[4] = c;
    return w8e_moe_parse_verb_args(flat, (int64_t)pos, (const uint8_t *)spans,
                                   (int64_t)ntoks * 8, (uint8_t *)out, 128);
}

static int rt_cuda_moe_try_dispatch_impl(RtState *st, const char *verb, char **toks, int ntoks,
                                         char *payload, size_t payload_sz,
                                         char *errcode, char *errbuf, size_t errsz) {
    W2gMoeOut vo = {0};
    int64_t flags = (st->is_cuda ? 1 : 0) | (st->cu.loaded ? 2 : 0) |
                    (st->cu.is_capturing ? 4 : 0) | (g_dg_pending.on ? 8 : 0);
    /* C5: MOE_EP_FORWARD during capture / aborted capture is refused via cls -1/-2 before touching
     * the stream or group (no poisoned join, no group abort). */
    int64_t cls = w2gm_as_dispatch_classify((const uint8_t *)verb, (int64_t)strlen(verb), flags, MOE_OUT(vo));
    if (cls == 0) return 0;
    if (cls < 0) return rt_moe_set_err(cls, MOE_EA), -1;
    int64_t po[16] = {0};
    if (cls == 1) {
        int64_t stage = rt_moe_parse_toks(toks, ntoks, 0, 0, 0, 0, po);
        if (stage < 0) {
            rt_moe_fail(MOE_EA, "ERR_PARSE", "MOE_EP_FAULT expects none|pre|dispatch|combine|post");
            return -1;
        }
        g_moe_ep_fault = (int)stage;
        return 1;
    }
    uint64_t out[7] = {0};
    int nout = 1;
    bool ok = false, ep = cls == 2;
    if (cls == 2 || cls == 3) {
        int pg_id = -1;
        int64_t seq = 0, ep_next = -1;
        RtDistGroup *pg = NULL;
        if (ep) {
            int64_t pfx[2] = {0};
            if (ntoks < 5 || !w2gm_as_parse_ep_prefix((const uint8_t *)toks[3], (int64_t)strlen(toks[3]),
                                                      (const uint8_t *)toks[4],
                                                      (int64_t)strlen(toks[4]), MOE_OUT(pfx))) {
                rt_moe_fail(MOE_EA, "ERR_PARSE", "MOE_EP_FORWARD expects pg seq x logits gate_up down T E K D F");
                return -1;
            }
            pg_id = (int)pfx[0];
            seq = pfx[1];
            pg = rt_p2p_group(st, pg_id, MOE_EA);
            if (!pg) return -1;
            if (pg->world_size != RT_MOE_EP_WORLD) {
                rt_moe_fail(MOE_EA, "ERR_INVALID_ARG", "MoE expert parallelism requires four NCCL ranks");
                return -1;
            }
            /* From here every local failure joins the all-gather (seq) poisoned. */
            ep_next = seq;
            dist_begin_collective();
        }
        ok = rt_moe_parse_toks(toks, ntoks, 1, ep, 0, 0, po) == 0;
        if (!ok) rt_moe_fail(MOE_EA, "ERR_PARSE", ep ? "MOE_EP_FORWARD bad args" : "MOE_FORWARD bad args");
        /* The session stream must be the default (blocking) stream: the count header is staged
         * with a synchronous HtoD on the legacy stream, ordered only after the blocking stream. */
        if (ok && ep && st->streams_state && ((RtCudaStreamsState *)st->streams_state)->active_sid != 0)
            ok = rt_moe_fail(MOE_EA, "ERR_INVALID_ARG", "MoE expert parallelism requires the default session stream");
        uint64_t in4[4] = {(uint64_t)po[5], (uint64_t)po[6], (uint64_t)po[7], (uint64_t)po[8]};
        RtMoeLayerShape shape = {(int)po[9], (int)po[10], (int)po[11], (int)po[12], (int)po[13]};
        if (ep) g_fx_force_verified = true; /* review L2: no trusted all-to-all inside EP verb */
        if (ok) {
            ok = rt_moe_layer_forward(st, pg, pg_id, seq, (RtDtype)po[4], in4, shape, &out[0], &ep_next, MOE_EA);
        }
        g_fx_force_verified = false;
        if (ep) {
            if (!ok) rt_moe_ep_reject(st, pg, pg_id, ep_next);
            (void)dist_end_collective(st, true, pg_id, -1);
        }
    } else {
        int64_t cmd[12] = {0};
        AlienArg aux;
        if (rt_moe_parse_toks(toks, ntoks, 2, vo.v1, vo.v2, vo.v0 == 4, po) != 0 ||
            (vo.v0 == 4 && !rt_parse_scalar_val(DT_F32, toks[ntoks - 1], &aux)) ||
            w2gm_as_cmd_unpack(MOE_IN(vo), MOE_IN(po), MOE_OUT(cmd)) != 0) {
            rt_moe_fail(MOE_EA, "ERR_PARSE", "invalid arguments for MoE verb");
            return -1;
        }
        uint64_t in[5] = {(uint64_t)cmd[2], (uint64_t)cmd[3], (uint64_t)cmd[4], (uint64_t)cmd[5], (uint64_t)cmd[6]};
        nout = (int)(cmd[11] & 255);
        RtDtype dtype = (RtDtype)((cmd[11] >> 8) & 255);
        if (cmd[0] == 0) {
            ok = rt_moe_exec_kernel_op(st, (int)cmd[1], in, (int)cmd[7], (int)cmd[8], (int)cmd[9],
                                       vo.v0 == 4 ? aux.val.f32 : 0.0f, out, nout, MOE_EA);
        } else if (cmd[0] == 1) {
            ok = rt_moe_grouped(st, dtype, in, (int)cmd[7], (int)cmd[8], (int)cmd[9], (int)cmd[10], out, MOE_EA);
        } else {
            ok = rt_moe_grouped_bwd(st, dtype, in, (int)cmd[7], (int)cmd[8], (int)cmd[9], (int)cmd[10], out, MOE_EA);
        }
    }
    ok = rt_moe_finish(st, ok, MOE_EA);
    /* The protocol uses positive signed-60-bit handles; seven fit in 140 bytes incl. NUL. */
    if (ok && w8e_moe_fmt_handles(MOE_IN(out), nout, (uint8_t *)payload, (int64_t)payload_sz) < 0)
        ok = rt_moe_fail(MOE_EA, "ERR_INTERNAL", "MoE response buffer is too small");
    if (ok) return 1;
    for (int i = 0; i < nout; ++i) rt_moe_drop(st, out[i]);
    return -1;
}

static int rt_cuda_moe_try_dispatch(RtState *st, const char *verb, char **toks, int ntoks,
                                    char *payload, size_t payload_sz, char *errcode, char *errbuf, size_t errsz) {
    int rc = rt_cuda_moe_try_dispatch_impl(st, verb, toks, ntoks, payload, payload_sz, MOE_EA);
    /* MOE_EP_FAULT is one-shot per MOE_EP_FORWARD call on every exit path, incl. ERR_NO_CUDA. */
    if (strcmp(verb, "MOE_EP_FORWARD") == 0) g_moe_ep_fault = RT_MOE_FAULT_NONE;
    return rc;
}

#undef MOE_IN
#undef MOE_OUT
#undef MOE_EA
#else /* Non-PTX CPU-only build: fail closed with ERR_NO_CUDA on all MoE ops. */
#define RT_MOE_NC(ec, eb, es) rt_moe_fail((ec), (eb), (es), "ERR_NO_CUDA", "MoE requires W2G leaves")
static inline void rt_moe_shutdown(RtState *st) { (void)st; (void)g_rt_sync_errmsg; }
static inline void rt_moe_drop(RtState *st, uint64_t h) { (void)st; (void)h; }
static inline bool rt_moe_route_shape(int t, int e, int k) { (void)t; (void)e; (void)k; return false; }
static inline bool rt_moe_sync_ok(RtState *st, CUresult r, const char *op, char *ec, char *eb, size_t es) {
    (void)st; (void)r; (void)op;
    return RT_MOE_NC(ec, eb, es);
}
static inline CUdeviceptr rt_moe_alloc(RtState *st, RtDtype dt, int64_t n, uint64_t *o,
                                       char *ec, char *eb, size_t es) {
    (void)st; (void)dt; (void)n;
    if (o) *o = 0;
    RT_MOE_NC(ec, eb, es);
    return 0;
}
static inline RtSlot *rt_moe_slot(RtState *st, uint64_t h, int dt, int64_t n, char *ec, char *eb, size_t es) {
    (void)st; (void)h; (void)dt; (void)n;
    RT_MOE_NC(ec, eb, es);
    return NULL;
}
static inline bool rt_moe_zero(RtState *st, CUdeviceptr p, size_t b, char *ec, char *eb, size_t es) {
    (void)st; (void)p; (void)b;
    return RT_MOE_NC(ec, eb, es);
}
static inline bool rt_moe_copy_spans(RtState *st, const RtMoeSpanList *l, unsigned c, char *ec, char *eb, size_t es) {
    (void)st; (void)l; (void)c;
    return RT_MOE_NC(ec, eb, es);
}
static inline bool rt_moe_ep_copy(RtState *st, CUdeviceptr d, CUdeviceptr s, size_t b, char *ec, char *eb, size_t es) {
    (void)st; (void)d; (void)s; (void)b;
    return RT_MOE_NC(ec, eb, es);
}
static inline bool rt_moe_finish(RtState *st, bool ok, char *ec, char *eb, size_t es) {
    (void)st; (void)ok;
    return RT_MOE_NC(ec, eb, es);
}
static inline bool rt_moe_route(RtState *st, uint64_t l, int t, int e, int k, uint64_t o[7],
                                char *ec, char *eb, size_t es) {
    (void)st; (void)l; (void)t; (void)e; (void)k;
    memset(o, 0, 7 * sizeof(*o));
    return RT_MOE_NC(ec, eb, es);
}
static inline bool rt_moe_permute(RtState *st, uint64_t x, uint64_t m, int t, int k, int d, uint64_t *o,
                                  char *ec, char *eb, size_t es) {
    (void)st; (void)x; (void)m; (void)t; (void)k; (void)d;
    if (o) *o = 0;
    return RT_MOE_NC(ec, eb, es);
}
static inline bool rt_moe_combine(RtState *st, uint64_t s, uint64_t m, uint64_t w, int t, int k, int d,
                                  uint64_t *o, char *ec, char *eb, size_t es) {
    (void)st; (void)s; (void)m; (void)w; (void)t; (void)k; (void)d;
    if (o) *o = 0;
    return RT_MOE_NC(ec, eb, es);
}
static inline bool rt_moe_unperm_bwd(RtState *st, const uint64_t in[4], int t, int k, int d, uint64_t o[2],
                                     char *ec, char *eb, size_t es) {
    (void)st; (void)in; (void)t; (void)k; (void)d;
    o[0] = o[1] = 0;
    return RT_MOE_NC(ec, eb, es);
}
static inline bool rt_moe_router_bwd(RtState *st, const uint64_t in[5], int t, int e, int k, float a,
                                     uint64_t *o, char *ec, char *eb, size_t es) {
    (void)st; (void)in; (void)t; (void)e; (void)k; (void)a;
    if (o) *o = 0;
    return RT_MOE_NC(ec, eb, es);
}
static inline bool rt_moe_experts(RtState *st, RtDtype dt, CUdeviceptr x, CUdeviceptr g, CUdeviceptr dn,
                                  CUdeviceptr y, const int32_t *offs, int r, int e, int d, int h,
                                  char *ec, char *eb, size_t es) {
    (void)st; (void)dt; (void)x; (void)g; (void)dn; (void)y; (void)offs; (void)r; (void)e; (void)d; (void)h;
    return RT_MOE_NC(ec, eb, es);
}
static inline bool rt_moe_grouped(RtState *st, RtDtype dt, const uint64_t in[4], int r, int e, int d, int h,
                                  uint64_t *o, char *ec, char *eb, size_t es) {
    (void)st; (void)dt; (void)in; (void)r; (void)e; (void)d; (void)h;
    if (o) *o = 0;
    return RT_MOE_NC(ec, eb, es);
}
static inline bool rt_moe_grouped_bwd(RtState *st, RtDtype dt, const uint64_t in[5], int r, int e, int d, int h,
                                      uint64_t o[3], char *ec, char *eb, size_t es) {
    (void)st; (void)dt; (void)in; (void)r; (void)e; (void)d; (void)h;
    o[0] = o[1] = o[2] = 0;
    return RT_MOE_NC(ec, eb, es);
}
static inline bool rt_moe_layer_forward(RtState *st, RtDistGroup *pg, int id, int64_t sq, RtDtype dt,
                                        const uint64_t in[4], RtMoeLayerShape s, uint64_t *o, int64_t *en,
                                        char *ec, char *eb, size_t es) {
    (void)st; (void)pg; (void)id; (void)sq; (void)dt; (void)in; (void)s; (void)en;
    if (o) *o = 0;
    return RT_MOE_NC(ec, eb, es);
}
static inline int rt_cuda_moe_try_dispatch(RtState *st, const char *v, char **t, int n, char *p, size_t ps,
                                           char *ec, char *eb, size_t es) {
    (void)st; (void)t; (void)n;
    if (!v || strncmp(v, "MOE_", 4) != 0) return 0;
    if (p && ps) p[0] = '\0';
    return RT_MOE_NC(ec, eb, es) ? 1 : -1;
}
#undef RT_MOE_NC
#endif /* ALIEN_ML_HAVE_W2G_LEAVES */

#endif /* ALIEN_ML_RT_CUDA_MOE_H */
