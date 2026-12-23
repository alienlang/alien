#ifndef ALIEN_ML_RT_CUDA_MOE_H
#define ALIEN_ML_RT_CUDA_MOE_H

#ifndef ALIEN_ML_HAVE_W8E_IO_CKPT_LEAVES
#error "ext/ml/rt_cuda_moe.h requires -DALIEN_ML_HAVE_W8E_IO_CKPT_LEAVES and rt_w8e_io_ckpt_leaves_{a,b,c}.o"
#endif

#define RT_MOE_MAX_SPANS 132
typedef struct {
    unsigned long long src, dst, bytes;
} RtMoeSpan;
typedef struct {
    RtMoeSpan spans[RT_MOE_MAX_SPANS];
} RtMoeSpanList;

/* Pinned C-ABI structs matching ext/ml/kernels/rt_w2g_moe_leaves.aln (w2gm_as_*)
 * and ext/ml/kernels/rt_w8e_io_ckpt_leaves_c.aln (w8e_moe_*). */
typedef struct {
    uint64_t x, gate_up, down, y, gu, act, xrow, arow;
    int64_t experts, dim, hidden;
} W2gMoeBatchIn;
typedef struct { int64_t experts, rows, dim, hidden, is_bf16; uint64_t gu_ptr, act_ptr; } W2gMoeExpIn;
typedef struct {
    uint64_t peer_buf, exp_buf;
    int64_t first, experts, capacity, row_bytes, reverse, reserved;
    RtMoeSpanList list;
} W2gMoeEpSpanPlan;
typedef struct { uint32_t experts, dim, hidden, topk, dtype, rank, tokens, pad; } W2gMoeEpMetaHdr;
typedef struct {
    int64_t capacity;
    int32_t source_offsets[129];
    int32_t pad0;
    int32_t expert_offsets[33];
    int32_t pad1;
} W2gMoeEpPlanOut;
typedef struct { int64_t is_ep, tokens, experts, topk, dim, hidden; } W2gMoeLayerIn;
typedef struct { int64_t v0, v1, v2, v3, v4, v5, v6, v7; } W2gMoeOut;

typedef struct {
    uint64_t handle;
    int64_t exp_dt, exp_numel;
} W8eMoeSlotSpec;
typedef struct {
    uint64_t dev_ptr, dtype;
} W8eMoeSlotRes;
typedef struct {
    uint64_t count, xb, ab, gb, d_wb, g_wb;
} W8eMoeBwdExp;
typedef struct {
    uint64_t xstep, astep, downstep, gatestep, n, gu_cols, sw_fwd, sw_bwd, n_active, pad;
    W8eMoeBwdExp act[128];
} W8eMoeBwdPlan;
typedef struct {
    uint64_t count, x_off, w_off, y_off;
} W8eMoeProjExp;
typedef struct {
    int m[128], k[128];
    uint64_t stage_off, data_type, compute_type;
} W8eMoeProjPlan;

_Static_assert(sizeof(RtMoeSpan) == 24 && offsetof(RtMoeSpan, src) == 0 && offsetof(RtMoeSpan, dst) == 8 &&
               offsetof(RtMoeSpan, bytes) == 16, "RtMoeSpan layout mismatch");
_Static_assert(sizeof(W2gMoeBatchIn) == 88 && offsetof(W2gMoeBatchIn, xrow) == 48 &&
               offsetof(W2gMoeBatchIn, hidden) == 80, "W2gMoeBatchIn layout mismatch");
_Static_assert(sizeof(W2gMoeExpIn) == 56 && offsetof(W2gMoeExpIn, act_ptr) == 48, "W2gMoeExpIn layout mismatch");
_Static_assert(sizeof(W2gMoeEpSpanPlan) == 3232 && offsetof(W2gMoeEpSpanPlan, list) == 64,
               "W2gMoeEpSpanPlan layout mismatch");
_Static_assert(sizeof(W2gMoeEpMetaHdr) == 32 && offsetof(W2gMoeEpMetaHdr, tokens) == 24,
               "W2gMoeEpMetaHdr layout mismatch");
_Static_assert(sizeof(W2gMoeEpPlanOut) == 664 && offsetof(W2gMoeEpPlanOut, source_offsets) == 8 &&
               offsetof(W2gMoeEpPlanOut, expert_offsets) == 528, "W2gMoeEpPlanOut layout mismatch");
_Static_assert(sizeof(W2gMoeLayerIn) == 48 && offsetof(W2gMoeLayerIn, hidden) == 40, "W2gMoeLayerIn layout mismatch");
_Static_assert(sizeof(W2gMoeOut) == 64 && offsetof(W2gMoeOut, v7) == 56, "W2gMoeOut layout mismatch");
#define W8M_O(T, f, o) (offsetof(T, f) == (o))
_Static_assert(sizeof(W8eMoeSlotSpec) == 24 && W8M_O(W8eMoeSlotSpec, handle, 0) &&
               W8M_O(W8eMoeSlotSpec, exp_dt, 8) && W8M_O(W8eMoeSlotSpec, exp_numel, 16) &&
               sizeof(W8eMoeSlotRes) == 16 && W8M_O(W8eMoeSlotRes, dev_ptr, 0) && W8M_O(W8eMoeSlotRes, dtype, 8) &&
               sizeof(W8eMoeBwdExp) == 48 && W8M_O(W8eMoeBwdExp, count, 0) && W8M_O(W8eMoeBwdExp, xb, 8) &&
               W8M_O(W8eMoeBwdExp, ab, 16) && W8M_O(W8eMoeBwdExp, gb, 24) && W8M_O(W8eMoeBwdExp, d_wb, 32) &&
               W8M_O(W8eMoeBwdExp, g_wb, 40) && sizeof(W8eMoeBwdPlan) == 6224 &&
               W8M_O(W8eMoeBwdPlan, xstep, 0) && W8M_O(W8eMoeBwdPlan, astep, 8) &&
               W8M_O(W8eMoeBwdPlan, downstep, 16) && W8M_O(W8eMoeBwdPlan, gatestep, 24) &&
               W8M_O(W8eMoeBwdPlan, n, 32) && W8M_O(W8eMoeBwdPlan, gu_cols, 40) &&
               W8M_O(W8eMoeBwdPlan, sw_fwd, 48) && W8M_O(W8eMoeBwdPlan, sw_bwd, 56) &&
               W8M_O(W8eMoeBwdPlan, n_active, 64) && W8M_O(W8eMoeBwdPlan, pad, 72) &&
               W8M_O(W8eMoeBwdPlan, act, 80) && sizeof(W8eMoeProjExp) == 32 &&
               W8M_O(W8eMoeProjExp, count, 0) && W8M_O(W8eMoeProjExp, x_off, 8) &&
               W8M_O(W8eMoeProjExp, w_off, 16) && W8M_O(W8eMoeProjExp, y_off, 24) &&
               sizeof(W8eMoeProjPlan) == 1048 && W8M_O(W8eMoeProjPlan, m, 0) && W8M_O(W8eMoeProjPlan, k, 512) &&
               W8M_O(W8eMoeProjPlan, stage_off, 1024) && W8M_O(W8eMoeProjPlan, data_type, 1032) &&
               W8M_O(W8eMoeProjPlan, compute_type, 1040),
               "W8eMoe ABI layout mismatch");
_Static_assert(sizeof(RtSlot) == 224 && RT_MAX_SLOTS == 32768 && RT_HANDLE_SLOT_BITS == 15 &&
               offsetof(RtSlot, in_use) == 0 && offsetof(RtSlot, gen) == 8 && offsetof(RtSlot, dtype) == 20 &&
               offsetof(RtSlot, numel) == 24 && offsetof(RtSlot, is_cuda) == 48 &&
               offsetof(RtSlot, is_optim_state) == 56 && offsetof(RtSlot, dev_ptr) == 104 &&
               offsetof(RtSlot, last_use_epoch) == 160,
               "RtSlot ABI layout for W8E MoE leaves");
_Static_assert(CUBLAS_COMPUTE_32F == 68 && CUBLAS_COMPUTE_32F_PEDANTIC == 69 &&
               CUDA_R_32F == 0 && CUDA_R_16BF == 14 && CUBLAS_OP_N == 0 && CUBLAS_OP_T == 1 &&
               DT_F32 == 0 && DT_I32 == 2 && DT_BF16 == 8,
               "MoE cuBLAS/RtDtype constants mismatch");

#ifndef RT_CUDA_ERR_DIST_TIMEOUT
#define RT_CUDA_ERR_DIST_TIMEOUT RT_CUDA_ERROR_DIST_TIMEOUT
#endif

#if defined(ALIEN_ML_HAVE_GENERATED_PTX) && !defined(ALIEN_ML_HAVE_W2G_LEAVES)
#error "rt_cuda_moe.h requires -DALIEN_ML_HAVE_W2G_LEAVES and rt_w2g_moe_leaves.o when built with generated PTX"
#endif

#define RT_MOE_MAX_EXPERTS 128
#define RT_MOE_MAX_TOPK 8
#define RT_MOE_EP_WORLD 4
#define RT_MOE_EP_FIELDS 5
typedef struct {
    int tokens, experts, topk, dim, hidden;
} RtMoeLayerShape;

static bool rt_moe_fail(char *errcode, char *errbuf, size_t errsz, const char *code, const char *detail) {
    strcpy(errcode, code);
    snprintf(errbuf, errsz, "%s", detail);
    return false;
}

extern int64_t w8e_moe_build_batch_groups(const uint8_t *offsets, int64_t olen, const uint8_t *in, int64_t ilen,
                                          uint8_t *out, int64_t outlen);
extern int64_t w8e_moe_validate_slots(uint8_t *st_slots, int64_t slen, const uint8_t *spec, int64_t splen,
                                      uint8_t *out_ptrs, int64_t olen, int64_t comp_epoch);
extern int64_t w8e_moe_grouped_bwd_plan(const uint8_t *offsets, int64_t olen, const uint8_t *in, int64_t ilen,
                                        uint8_t *out, int64_t outlen);
extern int64_t w8e_moe_parse_verb_args(const uint8_t *flat, int64_t flen, const uint8_t *spans, int64_t slen,
                                       uint8_t *out, int64_t olen);
extern int64_t w8e_moe_ep_plan_hdr(const uint8_t *in, int64_t ilen, const uint8_t *offs, int64_t olen,
                                   uint8_t *out, int64_t outlen);
typedef struct {
    uint64_t dtype;
    int64_t numel;
} W8eMoeAlloc;
typedef struct {
    uint64_t fn_id, gx, gy, bx, n_params, vals[10], ref_mask;
} W8eMoeLaunch;
typedef struct {
    int64_t n_out, has_temp, zero_idx, zero_bytes;
    W8eMoeAlloc allocs[8];
    int64_t n_launches;
    W8eMoeLaunch launches[4];
} W8eMoeOpPlan;
_Static_assert(sizeof(W8eMoeAlloc) == 16 && W8M_O(W8eMoeAlloc, dtype, 0) && W8M_O(W8eMoeAlloc, numel, 8) &&
               sizeof(W8eMoeLaunch) == 128 && W8M_O(W8eMoeLaunch, fn_id, 0) && W8M_O(W8eMoeLaunch, gx, 8) &&
               W8M_O(W8eMoeLaunch, gy, 16) && W8M_O(W8eMoeLaunch, bx, 24) && W8M_O(W8eMoeLaunch, n_params, 32) &&
               W8M_O(W8eMoeLaunch, vals, 40) && W8M_O(W8eMoeLaunch, ref_mask, 120) &&
               sizeof(W8eMoeOpPlan) == 680 && W8M_O(W8eMoeOpPlan, n_out, 0) && W8M_O(W8eMoeOpPlan, has_temp, 8) &&
               W8M_O(W8eMoeOpPlan, zero_idx, 16) && W8M_O(W8eMoeOpPlan, zero_bytes, 24) &&
               W8M_O(W8eMoeOpPlan, allocs, 32) && W8M_O(W8eMoeOpPlan, n_launches, 160) &&
               W8M_O(W8eMoeOpPlan, launches, 168),
               "W8eMoeOpPlan layout mismatch");
#undef W8M_O
extern int64_t w8e_moe_build_kernel_op(uint8_t *st_slots, int64_t slen, const uint8_t *in, int64_t ilen,
                                       uint8_t *out, int64_t olen);
extern int64_t w8e_moe_fmt_handles(const uint8_t *handles, int64_t hlen, int64_t nout, uint8_t *out, int64_t olen);

#ifdef ALIEN_ML_HAVE_W2G_LEAVES
extern int64_t w2gm_as_blocks(int64_t work, int64_t tile);
extern int64_t w2gm_as_route_shape(int64_t tokens, int64_t experts, int64_t topk);
extern int64_t w2gm_as_move_shape(int64_t tokens, int64_t topk, int64_t dim);
extern int64_t w2gm_as_move_kind(int64_t is_bf16, int64_t dim, uint8_t *out, int64_t olen);
extern int64_t w2gm_as_route_plan(int64_t tokens, int64_t experts, int64_t topk, uint8_t *out, int64_t olen);
extern int64_t w2gm_as_validate_offsets(const uint8_t *offs, int64_t olen, int64_t rows, int64_t experts);
extern int64_t w2gm_as_grouped_check(int64_t rows, int64_t experts, int64_t dim, int64_t hidden, uint8_t *out, int64_t olen);
extern int64_t w2gm_as_layer_check(const uint8_t *in, int64_t ilen, uint8_t *out, int64_t olen);
extern int64_t w2gm_as_parse_verb(const uint8_t *v, int64_t vlen, uint8_t *out, int64_t olen);
extern int64_t w2gm_as_experts_plan(const uint8_t *offs, int64_t olen, const uint8_t *in, int64_t ilen, uint8_t *out, int64_t outlen);
extern int64_t w2gm_as_batch_build_ptrs(const uint8_t *in, int64_t ilen, const uint8_t *offs, int64_t olen, uint8_t *out_ptrs, int64_t plen);
extern int64_t w2gm_as_zero_runs(const uint8_t *offs, int64_t olen, int64_t experts, uint8_t *out_runs, int64_t rlen);
extern int64_t w2gm_as_copy_spans_grid(const uint8_t *spans, int64_t slen, int64_t count);
extern int64_t w2gm_as_ep_reorder_plan(const uint8_t *counts, int64_t clen, const uint8_t *loffs, int64_t llen, uint8_t *plan, int64_t plen);
extern int64_t w2gm_as_ep_pack_plan(const uint8_t *offs, int64_t olen, uint8_t *plan, int64_t plen);
extern int64_t w2gm_as_ep_verify_meta(const uint8_t *counts, int64_t clen, const uint8_t *hdr, int64_t hlen, uint8_t *out, int64_t olen);

/* Pure-Alien PTX emitted into build-time overlay rt_cuda_moe_ptx.h
 * by ext/ml/kernels/emit_ml_ptx.aln (source: ext/ml/kernels/emit_moe.aln;
 * 24 .visible .entry kernels, PTX 7.0 sm_80, 0 .local, 0 spills, 0 B stack). */
#ifdef ALIEN_ML_HAVE_GENERATED_PTX
#include "rt_cuda_moe_ptx.h"
#endif

enum { MOE_F32_WIDE, MOE_BF16_WIDE, MOE_F32_SCALAR, MOE_BF16_SCALAR, MOE_MOVES };

/* cublasGemmGroupedBatchedEx (CUDA 12.5+). Matrix pointer arrays are device
 * resident, while group dimensions, operations and scalars are host arrays. */
typedef cublasStatus_t (*RtMoeCublasGrouped)(
    cublasHandle_t, const cublasOperation_t *, const cublasOperation_t *,
    const int *, const int *, const int *, const void *, const void *const *,
    cudaDataType_t, const int *, const void *const *, cudaDataType_t, const int *,
    const void *, void *const *, cudaDataType_t, const int *, int, const int *,
    cublasComputeType_t);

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

static bool rt_moe_cuda(CUresult status, const char *operation, char *errcode, char *errbuf, size_t errsz) {
    if (status == CUDA_SUCCESS) return true;
    strcpy(errcode, "ERR_CUDA");
    snprintf(errbuf, errsz, "%s failed: %d", operation, status);
    return false;
}

/* Result of a host sync / synchronous copy behind the C3 legacy barrier (rt_cuda_sync, rt_cu_dtoh, ...):
 * RT_CUDA_ERR_DIST_TIMEOUT (stuck comm groups aborted, stream drained, session healthy) keeps its own code. */
static bool rt_moe_sync_ok(RtState *st, CUresult status, const char *operation, char *errcode, char *errbuf,
                           size_t errsz) {
    if (status == CUDA_SUCCESS) return true;
    strcpy(errcode, rt_cuda_sync_errcode(st, status));
    if (status == RT_CUDA_ERR_DIST_TIMEOUT) snprintf(errbuf, errsz, "%.200s", g_rt_sync_errmsg);
    else snprintf(errbuf, errsz, "%s failed: %d", operation, status);
    return false;
}

static bool rt_moe_validate_slots(RtState *st, const W8eMoeSlotSpec *spec, int count, W8eMoeSlotRes *res,
                                  char *errcode, char *errbuf, size_t errsz) {
    int64_t rc = w8e_moe_validate_slots((uint8_t *)st->slots, (int64_t)sizeof(st->slots),
                                        (const uint8_t *)spec, (int64_t)count * (int64_t)sizeof(*spec),
                                        (uint8_t *)res, (int64_t)count * (int64_t)sizeof(*res),
                                        (int64_t)st->comp_epoch);
    if (rc == 0) return true;
    if (rc == -1) return rt_moe_fail(errcode, errbuf, errsz, "ERR_STALE_HANDLE", "stale MoE tensor handle");
    return rt_moe_fail(errcode, errbuf, errsz, "ERR_INVALID_ARG", "MoE tensor dtype, device, or size mismatch");
}

static void rt_moe_batch_free(RtState *st, RtMoeBatch *batch) {
    bool cap_blocked = st && (st->cu.is_capturing || st->cu.capture_stuck);
    bool can_cu = st && st->is_cuda && st->cu.loaded && !st->poisoned && !cap_blocked;
    if (can_cu) {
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
    if (!host_alloc || !batch->host_free || !batch->stream_wait || !st->cu.cuMemcpyHtoDAsync_v2 ||
        !rt_cublas_load_sym(st->cublas.dl_handle, "cublasGemmGroupedBatchedEx", &batch->gemm)) return false;
    void *host = NULL;
    if (host_alloc(&host, sizeof(RtMoeBatchPtrs), 0) != CUDA_SUCCESS) goto fail;
    batch->host = host;
    memset(host, 0, sizeof(RtMoeBatchPtrs));
    if (st->cu.cuMemAlloc_v2(&batch->device, sizeof(RtMoeBatchPtrs)) != CUDA_SUCCESS ||
        st->cu.cuEventCreate(&batch->uploaded, 2u) != CUDA_SUCCESS ||
        st->cu.cuEventCreate(&batch->consumed, 2u) != CUDA_SUCCESS) goto fail;
    return true;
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
        (!rt_moe_cuda(st->cu.cuEventSynchronize(batch->uploaded), "MoE grouped upload fence", errcode, errbuf, errsz) ||
         !rt_moe_cuda(batch->stream_wait(st->cu.stream, batch->consumed, 0), "MoE grouped GEMM fence",
                       errcode, errbuf, errsz))) return false;
    RtMoeBatchPtrs *buf = batch->host;
    const size_t xrow = (size_t)dim * rt_dtype_size(dt), arow = (size_t)hidden * rt_dtype_size(dt);
    W2gMoeBatchIn bi = {x, gate_up, down, y, gu, act, xrow, arow, experts, dim, hidden};
    int64_t ob = (int64_t)(experts + 1) * (int64_t)sizeof(int32_t);
    int64_t gi[6] = {0, experts, 0, 0, 0, 0};
    if (w2gm_as_batch_build_ptrs((const uint8_t *)&bi, (int64_t)sizeof(bi), (const uint8_t *)offsets, ob,
                                 (uint8_t *)buf, (int64_t)sizeof(*buf)) < 0 ||
        w8e_moe_build_batch_groups((const uint8_t *)offsets, ob, (const uint8_t *)gi, 48,
                                   (uint8_t *)groups, (int64_t)sizeof(*groups)) < 0)
        return rt_moe_fail(errcode, errbuf, errsz, "ERR_INVALID_ARG", "MoE batch pointer build failed");
    if (!rt_moe_cuda(st->cu.cuMemcpyHtoDAsync_v2(batch->device, buf, sizeof(*buf), st->cu.stream),
                      "MoE grouped pointer upload", errcode, errbuf, errsz)) return false;
    if (rt_moe_cuda(st->cu.cuEventRecord(batch->uploaded, st->cu.stream),
                    "MoE grouped upload event", errcode, errbuf, errsz)) return true;
    /* The pinned source must outlive the asynchronous copy even on failure. */
    (void)rt_cuda_sync(st);
    return false;
}

static cublasStatus_t rt_moe_batch_project(RtState *st, const RtMoeBatch *batch, const RtMoeBatchGroups *groups,
                                           RtDtype dt, int stage, int cols, int depth) {
    W8eMoeProjPlan pp;
    int64_t pi[6] = {1, groups->count, cols, depth, stage, dt == DT_BF16 ? 1 : 0};
    uint8_t z = 0;
    if (w8e_moe_build_batch_groups(&z, 0, (const uint8_t *)pi, 48, (uint8_t *)&pp, (int64_t)sizeof(pp)) < 0)
        return (cublasStatus_t)7;
    const size_t stride = RT_MOE_MAX_EXPERTS * sizeof(CUdeviceptr);
    const CUdeviceptr ptr = batch->device + (size_t)pp.stage_off;
    cublasStatus_t status = batch->gemm(st->cublas.handle, groups->transpose, groups->identity, pp.m, groups->rows,
        pp.k, groups->alpha, (const void *const *)(uintptr_t)ptr, (cudaDataType_t)pp.data_type, pp.k,
        (const void *const *)(uintptr_t)(ptr + stride), (cudaDataType_t)pp.data_type, pp.k, groups->beta,
        (void *const *)(uintptr_t)(ptr + stride * 2), (cudaDataType_t)pp.data_type, pp.m, groups->count,
        groups->group_size, (cublasComputeType_t)pp.compute_type);
    if (status == CUBLAS_STATUS_SUCCESS) st->cublas_calls++;
    return status;
}

static bool rt_moe_batch_record(RtState *st, RtMoeBatch *batch, char *errcode, char *errbuf, size_t errsz) {
    const CUresult status = st->cu.cuEventRecord(batch->consumed, st->cu.stream);
    if (status == CUDA_SUCCESS) {
        batch->pending = true;
        return true;
    }
    (void)rt_cuda_sync(st);
    return rt_moe_cuda(status, "MoE grouped completion event", errcode, errbuf, errsz);
}

static void rt_moe_shutdown(RtState *st) {
    RtCudaMoe *ctx = st->cu.moe;
    if (!ctx) return;
    rt_moe_batch_free(st, &ctx->batch);
    bool cap_blocked = st->cu.is_capturing || st->cu.capture_stuck;
    if (ctx->module) {
        if (st->cu.loaded && !st->poisoned && !cap_blocked && st->cu.cuModuleUnload)
            (void)st->cu.cuModuleUnload(ctx->module);
        else if (cap_blocked)
            (void)rt_cublas_defer_stuck_handle((void *)ctx->module);
    }
    free(ctx);
    st->cu.moe = NULL;
}

static RtCudaMoe *rt_moe_module(RtState *st, char *errcode, char *errbuf, size_t errsz) {
    if (st->cu.moe) return st->cu.moe;
#ifndef ALIEN_ML_HAVE_GENERATED_PTX
    rt_moe_fail(errcode, errbuf, errsz, "ERR_NO_CUDA", "MoE built without generated PTX overlay");
    return NULL;
#else
    RtCudaMoe *ctx = calloc(1, sizeof(*ctx));
    if (!ctx) {
        rt_moe_fail(errcode, errbuf, errsz, "ERR_OOM", "MoE module state allocation failed");
        return NULL;
    }
    st->cu.moe = ctx;
    CUresult result = st->cu.cuModuleLoadDataEx(&ctx->module, RT_CUDA_MOE_PTX, 0, NULL, NULL);
    if (!rt_moe_cuda(result, "MoE PTX load", errcode, errbuf, errsz)) goto failed;
    static const char *const fn_names[24] = {
        "moe_route_f32", "moe_route_bf16", "moe_aux_parts", "moe_prefix", "moe_layout", "moe_layout_det",
        "moe_permute_f32x4", "moe_permute_bf16x8", "moe_permute_f32", "moe_permute_bf16",
        "moe_combine_f32x4", "moe_combine_bf16x8", "moe_combine_f32", "moe_combine_bf16",
        "moe_unperm_bwd_f32x4", "moe_unperm_bwd_bf16x8", "moe_unperm_bwd_f32", "moe_unperm_bwd_bf16",
        "moe_router_bwd", "moe_swiglu_f32", "moe_swiglu_bf16", "moe_swiglu_bwd_f32", "moe_swiglu_bwd_bf16",
        "moe_copy_spans",
    };
    for (int i = 0; i < 24; ++i) {
        result = st->cu.cuModuleGetFunction(&ctx->fn[i], ctx->module, fn_names[i]);
        if (!rt_moe_cuda(result, fn_names[i], errcode, errbuf, errsz)) goto failed;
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
    CUresult status = st->cu.cuLaunchKernel(fn, gx, gy, 1, block, 1, 1, 0, st->cu.stream, args, NULL);
    if (!rt_moe_cuda(status, "MoE kernel launch", errcode, errbuf, errsz)) return false;
    st->cuda_launches++;
    return true;
}

static unsigned rt_moe_blocks(uint64_t work, unsigned tile) {
    return (unsigned)w2gm_as_blocks((int64_t)work, (int64_t)tile);
}

static bool rt_moe_copy_spans(RtState *st, const RtMoeSpanList *list, unsigned count,
                              char *errcode, char *errbuf, size_t errsz) {
    int64_t gx = w2gm_as_copy_spans_grid((const uint8_t *)list->spans, (int64_t)sizeof(list->spans), (int64_t)count);
    if (gx < 0) return rt_moe_fail(errcode, errbuf, errsz, "ERR_INVALID_ARG", "MoE dispatch span count exceeds limit");
    if (gx == 0) return true;
    RtCudaMoe *ctx = rt_moe_module(st, errcode, errbuf, errsz);
    if (!ctx) return false;
    void *args[] = {(void *)list};
    return rt_moe_launch(st, ctx->fn[23], (unsigned)gx, count, 256, args, errcode, errbuf, errsz);
}

static bool rt_moe_ready(RtState *st, char *errcode, char *errbuf, size_t errsz) {
    if (!st->is_cuda || !st->cu.loaded)
        return rt_moe_fail(errcode, errbuf, errsz, "ERR_NO_CUDA", "MoE requires a CUDA session");
    if (st->cu.is_capturing)
        return rt_moe_fail(errcode, errbuf, errsz, "ERR_INVALID_ARG", "MoE is not available during CUDA Graph capture");
    return true;
}

static bool rt_moe_route_shape(int tokens, int experts, int topk) {
    return w2gm_as_route_shape(tokens, experts, topk) != 0;
}

static bool rt_moe_move_shape(int tokens, int topk, int dim) {
    return w2gm_as_move_shape(tokens, topk, dim) != 0;
}

/* The value -1 accepts either supported floating-point dtype. */
static RtSlot *rt_moe_slot(RtState *st, uint64_t handle, int dtype, int64_t numel,
                           char *errcode, char *errbuf, size_t errsz) {
    W8eMoeSlotSpec sp = {handle, dtype, numel};
    W8eMoeSlotRes rs = {0};
    if (!rt_moe_validate_slots(st, &sp, 1, &rs, errcode, errbuf, errsz)) return NULL;
    return &st->slots[rt_handle_slot(handle)];
}

static CUdeviceptr rt_moe_alloc(RtState *st, RtDtype dt, int64_t n, uint64_t *out,
                               char *errcode, char *errbuf, size_t errsz) {
    int slot = rt_alloc_slot_ex(st, dt, n, false, out, errbuf, errsz);
    if (slot >= 0) return st->slots[slot].dev_ptr;
    strcpy(errcode, st->poisoned ? "ERR_SESSION_POISONED" : "ERR_OOM");
    return 0;
}

static void rt_moe_drop(RtState *st, uint64_t handle) {
    if (handle && rt_lookup_handle(st, handle)) rt_free_slot_idx(st, rt_handle_slot(handle));
}

static bool rt_moe_zero(RtState *st, CUdeviceptr ptr, size_t bytes,
                        char *errcode, char *errbuf, size_t errsz) {
    return !bytes || rt_moe_cuda(st->cu.cuMemsetD8Async(ptr, 0, bytes, st->cu.stream),
                                 "MoE clear", errcode, errbuf, errsz);
}

static int rt_moe_move_kind(RtDtype dtype, int dim, unsigned *width) {
    W2gMoeOut o = {0};
    int k = (int)w2gm_as_move_kind(dtype == DT_BF16 ? 1 : 0, dim, (uint8_t *)&o, (int64_t)sizeof(o));
    *width = (unsigned)o.v0;
    return k;
}

/* Unified executor for kernel-only MoE ops (0=ROUTE, 1=PERMUTE, 2=COMBINE, 3=UNPERM_BWD, 4=ROUTER_BWD). */
static bool rt_moe_exec_kernel_op(RtState *st, int op, const uint64_t hs[5], int a, int b, int c,
                                  float auxgrad, uint64_t *out, int n_out_clr,
                                  char *errcode, char *errbuf, size_t errsz) {
    memset(out, 0, (size_t)n_out_clr * sizeof(*out));
    if (op <= 2 && !rt_moe_ready(st, errcode, errbuf, errsz)) return false;
    W2gMoeOut rp = {0};
    float scale = 0.0f;
    if (op == 0) {
        if (w2gm_as_route_plan(a, b, c, (uint8_t *)&rp, (int64_t)sizeof(rp)) != 0)
            return rt_moe_fail(errcode, errbuf, errsz, "ERR_INVALID_ARG", "invalid MoE router dimensions");
        scale = a > 0 ? (float)((double)b / ((double)a * (double)rp.v0)) : 0.0f;
    } else if (op <= 3) {
        if (!rt_moe_move_shape(a, b, c))
            return rt_moe_fail(errcode, errbuf, errsz, "ERR_INVALID_ARG", "invalid MoE permute/combine dimensions");
    } else {
        if (!rt_moe_route_shape(a, b, c) || !isfinite(auxgrad))
            return rt_moe_fail(errcode, errbuf, errsz, "ERR_INVALID_ARG", "invalid MoE router backward arguments");
        scale = a ? (float)((double)auxgrad * b / ((double)a * (double)(a * c))) : 0.0f;
    }
    uint32_t sc_u32 = 0;
    memcpy(&sc_u32, &scale, 4);
    uint64_t in[18] = {
        (uint64_t)op, hs[0], hs[1], hs[2], hs[3], hs[4], (uint64_t)(int64_t)a, (uint64_t)(int64_t)b,
        (uint64_t)(int64_t)c, op == 0 ? (st->deterministic ? 1u : 0u) : 0u, 1u, sc_u32, st->comp_epoch,
        (uint64_t)rp.v1, (uint64_t)rp.v2, (uint64_t)rp.v3, (uint64_t)rp.v4, (uint64_t)rp.v5,
    };
    W8eMoeOpPlan P;
    int64_t prc = w8e_moe_build_kernel_op((uint8_t *)st->slots, (int64_t)sizeof(st->slots),
                                          (const uint8_t *)in, (int64_t)sizeof(in), (uint8_t *)&P, (int64_t)sizeof(P));
    if (prc != 0)
        return rt_moe_fail(errcode, errbuf, errsz, prc == -1 ? "ERR_STALE_HANDLE" : "ERR_INVALID_ARG",
                           prc == -1 ? "stale MoE tensor handle" : "MoE tensor dtype, device, or size mismatch");
    RtCudaMoe *ctx = rt_moe_module(st, errcode, errbuf, errsz);
    if (!ctx) return false;
    if (op >= 1 && op <= 3) {
        unsigned width = 1;
        P.launches[0].fn_id += (uint64_t)rt_moe_move_kind((RtDtype)P.allocs[0].dtype, c, &width);
        if (op <= 2) P.launches[0].gx = rt_moe_blocks((uint64_t)P.allocs[0].numel / width, 256);
    }
    CUdeviceptr dev[8] = {0};
    uint64_t temp_h = 0;
    bool ok = true;
    for (int64_t i = 0; ok && i < P.n_out; ++i)
        ok = (dev[i] = rt_moe_alloc(st, (RtDtype)P.allocs[i].dtype, P.allocs[i].numel, &out[i], errcode, errbuf, errsz)) != 0;
    if (ok && P.has_temp)
        ok = (dev[7] = rt_moe_alloc(st, (RtDtype)P.allocs[7].dtype, P.allocs[7].numel, &temp_h, errcode, errbuf, errsz)) != 0;
    if (ok && P.zero_idx >= 0) ok = rt_moe_zero(st, dev[P.zero_idx], (size_t)P.zero_bytes, errcode, errbuf, errsz);
    for (int64_t l = 0; ok && l < P.n_launches; ++l) {
        W8eMoeLaunch *L = &P.launches[l];
        void *args[10];
        for (uint64_t p = 0; p < L->n_params; ++p) {
            if ((L->ref_mask >> p) & 1u) L->vals[p] = (uint64_t)(dev[L->vals[p] & 7u] + (L->vals[p] >> 8));
            args[p] = &L->vals[p];
        }
        ok = rt_moe_launch(st, ctx->fn[L->fn_id], (unsigned)L->gx, (unsigned)L->gy, (unsigned)L->bx,
                           args, errcode, errbuf, errsz);
    }
    rt_moe_drop(st, temp_h);
    if (!ok) {
        for (int i = 0; i < n_out_clr; ++i) rt_moe_drop(st, out[i]);
        memset(out, 0, (size_t)n_out_clr * sizeof(*out));
    }
    return ok;
}

static bool rt_moe_route(RtState *st, uint64_t logits_h, int tokens, int experts, int topk,
                         uint64_t out[7], char *errcode, char *errbuf, size_t errsz) {
    uint64_t hs[5] = {logits_h, 0, 0, 0, 0};
    return rt_moe_exec_kernel_op(st, 0, hs, tokens, experts, topk, 0.0f, out, 7, errcode, errbuf, errsz);
}

static bool rt_moe_permute(RtState *st, uint64_t x_h, uint64_t mapping_h, int tokens, int topk, int dim,
                           uint64_t *out_h, char *errcode, char *errbuf, size_t errsz) {
    uint64_t hs[5] = {x_h, mapping_h, 0, 0, 0};
    return rt_moe_exec_kernel_op(st, 1, hs, tokens, topk, dim, 0.0f, out_h, 1, errcode, errbuf, errsz);
}

/* A null weights handle selects the inverse-permute gradient (unit weights). */
static bool rt_moe_combine(RtState *st, uint64_t sorted_h, uint64_t mapping_h, uint64_t weights_h,
                           int tokens, int topk, int dim, uint64_t *out_h,
                           char *errcode, char *errbuf, size_t errsz) {
    uint64_t hs[5] = {sorted_h, mapping_h, weights_h, 0, 0};
    return rt_moe_exec_kernel_op(st, 2, hs, tokens, topk, dim, 0.0f, out_h, 1, errcode, errbuf, errsz);
}

static bool rt_moe_unperm_bwd(RtState *st, const uint64_t in[4], int tokens, int topk, int dim,
                              uint64_t out[2], char *errcode, char *errbuf, size_t errsz) {
    uint64_t hs[5] = {in[0], in[1], in[2], in[3], 0};
    return rt_moe_exec_kernel_op(st, 3, hs, tokens, topk, dim, 0.0f, out, 2, errcode, errbuf, errsz);
}

static bool rt_moe_router_bwd(RtState *st, const uint64_t handles[5], int tokens, int experts, int topk,
                              float auxgrad, uint64_t *out, char *errcode, char *errbuf, size_t errsz) {
    return rt_moe_exec_kernel_op(st, 4, handles, tokens, experts, topk, auxgrad, out, 1, errcode, errbuf, errsz);
}

/* Copy only the small expert schedule. Validation prevents forged offsets
 * from turning into unchecked cuBLAS submatrix addresses. */
static bool rt_moe_read_offsets(RtState *st, uint64_t h, int rows, int experts,
                                int32_t out[RT_MOE_MAX_EXPERTS + 1],
                                char *errcode, char *errbuf, size_t errsz) {
    if (rows < 0 || experts < 1 || experts > RT_MOE_MAX_EXPERTS)
        return rt_moe_fail(errcode, errbuf, errsz, "ERR_INVALID_ARG", "invalid MoE offset dimensions");
    RtSlot *slot = rt_moe_slot(st, h, DT_I32, experts + 1, errcode, errbuf, errsz);
    if (!slot) return false;
    if (!rt_moe_sync_ok(st, rt_cuda_sync(st), "MoE offset synchronization", errcode, errbuf, errsz) ||
        !rt_moe_sync_ok(st, rt_cu_dtoh(st, out, slot->dev_ptr, slot->nbytes), "MoE offset copy",
                        errcode, errbuf, errsz)) return false;
    int64_t vr = w2gm_as_validate_offsets((const uint8_t *)out, (int64_t)(experts + 1) * (int64_t)sizeof(int32_t),
                                          rows, experts);
    if (vr != 0)
        return rt_moe_fail(errcode, errbuf, errsz, "ERR_INVALID_ARG",
                           vr == 1 ? "MoE offsets must start at zero and end at row count"
                                   : "MoE offsets must be nondecreasing");
    return true;
}

static bool rt_moe_matmul(RtState *st, RtDtype dt, CUdeviceptr input, CUdeviceptr weight, CUdeviceptr out,
                          int rows, int cols, int depth, bool ta, bool tb,
                          char *errcode, char *errbuf, size_t errsz) {
    RtSlot a = {.dtype = dt, .is_cuda = true, .dev_ptr = input, .numel = (int64_t)rows * depth};
    RtSlot b = {.dtype = dt, .is_cuda = true, .dev_ptr = weight, .numel = (int64_t)cols * depth};
    RtSlot c = {.dtype = dt, .is_cuda = true, .dev_ptr = out, .numel = (int64_t)rows * cols};
    if (rt_cublas_gemm(st, &a, &b, &c, rows, cols, depth, ta, tb, errbuf, errsz)) return true;
    strcpy(errcode, "ERR_CUBLAS");
    return false;
}

static bool rt_moe_project(RtState *st, const RtMoeBatch *batch, const RtMoeBatchGroups *groups,
                           RtDtype dt, int stage, CUdeviceptr x, CUdeviceptr weights, CUdeviceptr y,
                           const int32_t *offsets, int experts, int cols, int depth,
                           char *errcode, char *errbuf, size_t errsz) {
    if (batch) {
        /* Older libraries or kernels may reject this grouped shape (8=ARCH_MISMATCH, 15=NOT_SUPPORTED).
         * A serial expert projection remains available for explicit lack of library/architecture support. */
        cublasStatus_t status = rt_moe_batch_project(st, batch, groups, dt, stage, cols, depth);
        if (status == CUBLAS_STATUS_SUCCESS) return true;
        if (status != (cublasStatus_t)8 && status != (cublasStatus_t)15) {
            strcpy(errcode, "ERR_CUBLAS");
            snprintf(errbuf, errsz, "MoE cuBLAS grouped GEMM failed: %d", status);
            return false;
        }
    }
    W8eMoeProjExp exps[RT_MOE_MAX_EXPERTS];
    int64_t pi[9] = {1, experts, cols, depth, (int64_t)rt_dtype_size(dt), 0, 0, 0, 0};
    int64_t na = w8e_moe_grouped_bwd_plan((const uint8_t *)offsets, (int64_t)(experts + 1) * (int64_t)sizeof(int32_t),
                                          (const uint8_t *)pi, 72, (uint8_t *)exps, (int64_t)sizeof(exps));
    if (na < 0) return rt_moe_fail(errcode, errbuf, errsz, "ERR_INVALID_ARG", "MoE projection plan failed");
    for (int64_t i = 0; i < na; ++i) {
        if (!rt_moe_matmul(st, dt, x + exps[i].x_off, weights + exps[i].w_off, y + exps[i].y_off,
                           (int)exps[i].count, cols, depth, false, true, errcode, errbuf, errsz)) return false;
    }
    return true;
}

/* One packed gate/up projection and one down projection per nonempty expert.
 * Two grouped launches share one fused activation over all expert rows. */
static bool rt_moe_experts(RtState *st, RtDtype dt, CUdeviceptr x, CUdeviceptr gate_up,
                           CUdeviceptr down, CUdeviceptr y, const int32_t *offsets,
                           int rows, int experts, int dim, int hidden,
                           char *errcode, char *errbuf, size_t errsz) {
    if (!rows) return true;
    RtCudaMoe *ctx = rt_moe_module(st, errcode, errbuf, errsz);
    if (!ctx) return false;
    if (!st->cublas.loaded || (dt == DT_BF16 && !st->cublas.cublasGemmEx))
        return rt_moe_fail(errcode, errbuf, errsz, "ERR_UNSUPPORTED", "MoE grouped GEMM requires cuBLAS");
    uint64_t gu_h = 0, act_h = 0;
    unsigned long long n = (unsigned long long)rows * hidden;
    CUdeviceptr gu = rt_moe_alloc(st, dt, (int64_t)(n * 2), &gu_h, errcode, errbuf, errsz);
    if (!gu) return false;
    CUdeviceptr act = rt_moe_alloc(st, dt, (int64_t)n, &act_h, errcode, errbuf, errsz);
    bool ok = false;
    RtMoeBatch *batch = NULL;
    if (!act) goto done;
    W2gMoeExpIn ei = {experts, rows, dim, hidden, dt == DT_BF16 ? 1 : 0, gu, act};
    W2gMoeOut eo = {0};
    if (w2gm_as_experts_plan((const uint8_t *)offsets, (int64_t)(experts + 1) * (int64_t)sizeof(int32_t),
                             (const uint8_t *)&ei, (int64_t)sizeof(ei), (uint8_t *)&eo, (int64_t)sizeof(eo)) != 0)
        goto done;
    RtMoeBatchGroups groups = {.count = 0};
    if (eo.v1 != 0 && rt_moe_batch_init(st, &ctx->batch)) {
        if (!rt_moe_batch_prepare(st, &ctx->batch, &groups, dt, x, gate_up, down, y, gu, act,
                                  offsets, experts, dim, hidden, errcode, errbuf, errsz)) goto done;
        batch = &ctx->batch;
    }
    void *args[] = {&gu, &act, &n, &hidden};
    ok = rt_moe_project(st, batch, &groups, dt, 0, x, gate_up, gu, offsets, experts, hidden * 2, dim,
                        errcode, errbuf, errsz) &&
         rt_moe_launch(st, ctx->fn[19 + (dt == DT_BF16)], (unsigned)eo.v3, 1, 256, args, errcode, errbuf, errsz) &&
         rt_moe_project(st, batch, &groups, dt, 1, act, down, y, offsets, experts, dim, hidden,
                        errcode, errbuf, errsz);
done:
    if (batch) {
        if (ok) {
            ok = rt_moe_batch_record(st, batch, errcode, errbuf, errsz);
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
static bool rt_moe_grouped_prep(RtState *st, RtDtype dt, const uint64_t *in, bool bwd, int rows, int experts,
                                int dim, int hidden, W2gMoeOut *go, W8eMoeSlotRes *rs, int32_t offsets[RT_MOE_MAX_EXPERTS + 1],
                                char *errcode, char *errbuf, size_t errsz) {
    if (w2gm_as_grouped_check(rows, experts, dim, hidden, (uint8_t *)go, (int64_t)sizeof(*go)) != 0)
        return rt_moe_fail(errcode, errbuf, errsz, "ERR_INVALID_ARG", "invalid MoE expert dimensions");
    W8eMoeSlotSpec sp[4] = {
        {in[0], dt, go->v1}, {bwd ? in[1] : in[2], dt, bwd ? go->v1 : go->v0},
        {in[3], dt, bwd ? go->v0 : go->v2}, {bwd ? in[4] : 0, dt, go->v2},
    };
    return rt_moe_validate_slots(st, sp, bwd ? 4 : 3, rs, errcode, errbuf, errsz) &&
           rt_moe_read_offsets(st, in[bwd ? 2 : 1], rows, experts, offsets, errcode, errbuf, errsz);
}

static bool rt_moe_grouped(RtState *st, RtDtype dt, const uint64_t in[4], int rows, int experts,
                           int dim, int hidden, uint64_t *out, char *errcode, char *errbuf, size_t errsz) {
    W2gMoeOut go = {0};
    W8eMoeSlotRes rs[4];
    int32_t offsets[RT_MOE_MAX_EXPERTS + 1];
    if (!rt_moe_grouped_prep(st, dt, in, false, rows, experts, dim, hidden, &go, rs, offsets, errcode, errbuf, errsz))
        return false;
    CUdeviceptr y = rt_moe_alloc(st, dt, go.v1, out, errcode, errbuf, errsz);
    return y && rt_moe_experts(st, dt, (CUdeviceptr)rs[0].dev_ptr, (CUdeviceptr)rs[1].dev_ptr,
                               (CUdeviceptr)rs[2].dev_ptr, y, offsets, rows, experts, dim, hidden,
                               errcode, errbuf, errsz);
}

static bool rt_moe_bwd_phase(RtState *st, RtDtype dt, const W8eMoeBwdPlan *bp, bool is_p2,
                             CUdeviceptr a0, CUdeviceptr w0, CUdeviceptr out0, CUdeviceptr x0, CUdeviceptr dw0,
                             int c1, int d1, int c2, int d2, char *errcode, char *errbuf, size_t errsz) {
    for (uint64_t i = 0; i < bp->n_active; ++i) {
        const W8eMoeBwdExp *ae = &bp->act[i];
        uint64_t ao = is_p2 ? ae->gb : ae->xb, wo = is_p2 ? ae->g_wb : ae->d_wb;
        uint64_t oo = is_p2 ? ae->xb : ae->ab, xo = is_p2 ? ae->xb : ae->ab;
        if (!rt_moe_matmul(st, dt, a0 + ao, w0 + wo, out0 + oo, (int)ae->count, c1, d1, false, false,
                           errcode, errbuf, errsz) ||
            !rt_moe_matmul(st, dt, a0 + ao, x0 + xo, dw0 + wo, c2, d2, (int)ae->count, true, false,
                           errcode, errbuf, errsz))
            return false;
    }
    return true;
}

/* Recompute packed gate/up and activation from the caller's inputs. All
 * projections use FP32 accumulation, rounding each BF16 result on store. */
static bool rt_moe_grouped_bwd(RtState *st, RtDtype dt, const uint64_t in[5], int rows, int experts,
                               int dim, int hidden, uint64_t out[3],
                               char *errcode, char *errbuf, size_t errsz) {
    W2gMoeOut go = {0};
    W8eMoeSlotRes rs[4];
    int32_t offsets[RT_MOE_MAX_EXPERTS + 1];
    if (!rt_moe_grouped_prep(st, dt, in, true, rows, experts, dim, hidden, &go, rs, offsets, errcode, errbuf, errsz))
        return false;
    CUdeviceptr dx = rt_moe_alloc(st, dt, go.v1, &out[0], errcode, errbuf, errsz);
    CUdeviceptr dgate = dx ? rt_moe_alloc(st, dt, go.v0, &out[1], errcode, errbuf, errsz) : 0;
    CUdeviceptr ddown = dgate ? rt_moe_alloc(st, dt, go.v2, &out[2], errcode, errbuf, errsz) : 0;
    if (!ddown) return false;
    const size_t downstep = (size_t)dim * (size_t)hidden * rt_dtype_size(dt), gatestep = downstep * 2;
    uint32_t zruns[RT_MOE_MAX_EXPERTS * 2];
    int64_t ob = (int64_t)(experts + 1) * (int64_t)sizeof(int32_t);
    int64_t nz = w2gm_as_zero_runs((const uint8_t *)offsets, ob, experts, (uint8_t *)zruns, (int64_t)sizeof(zruns));
    if (nz < 0) return rt_moe_fail(errcode, errbuf, errsz, "ERR_INVALID_ARG", "MoE zero-run planning failed");
    for (int64_t r = 0; r < nz; ++r) {
        size_t e = zruns[r * 2], len = zruns[r * 2 + 1];
        if (!rt_moe_zero(st, dgate + e * gatestep, len * gatestep, errcode, errbuf, errsz) ||
            !rt_moe_zero(st, ddown + e * downstep, len * downstep, errcode, errbuf, errsz))
            return false;
    }
    if (rows == 0) return true;
    RtCudaMoe *ctx = rt_moe_module(st, errcode, errbuf, errsz);
    if (!ctx) return false;
    uint64_t gu_h = 0, act_h = 0, dact_h = 0;
    unsigned long long n = (unsigned long long)rows * hidden;
    CUdeviceptr gu = rt_moe_alloc(st, dt, (int64_t)(n * 2), &gu_h, errcode, errbuf, errsz);
    CUdeviceptr act = gu ? rt_moe_alloc(st, dt, (int64_t)n, &act_h, errcode, errbuf, errsz) : 0;
    CUdeviceptr dact = act ? rt_moe_alloc(st, dt, (int64_t)n, &dact_h, errcode, errbuf, errsz) : 0;
    bool ok = false;
    W8eMoeBwdPlan bp;
    int64_t bi[9] = {0, experts, rows, dim, hidden, dt == DT_BF16 ? 1 : 0, (int64_t)gu, (int64_t)act, (int64_t)dact};
    if (!dact) goto done;
    if (w8e_moe_grouped_bwd_plan((const uint8_t *)offsets, ob, (const uint8_t *)bi, 72,
                                 (uint8_t *)&bp, (int64_t)sizeof(bp)) < 0) {
        rt_moe_fail(errcode, errbuf, errsz, "ERR_INVALID_ARG", "MoE backward schedule failed");
        goto done;
    }
    const int kind = dt == DT_BF16, gu_cols = (int)bp.gu_cols;
    void *fwd_args[] = {&gu, &act, &n, &hidden}, *bwd_args[] = {&gu, &dact, &n, &hidden};
    CUdeviceptr xp = (CUdeviceptr)rs[0].dev_ptr, dyp = (CUdeviceptr)rs[1].dev_ptr,
                gp = (CUdeviceptr)rs[2].dev_ptr, dp = (CUdeviceptr)rs[3].dev_ptr;
    /* Every lane owns its gate/up pair, allowing gradients to replace the saved projection. */
    ok = rt_moe_project(st, NULL, NULL, dt, 0, xp, gp, gu, offsets, experts, gu_cols, dim, errcode, errbuf, errsz) &&
         rt_moe_launch(st, ctx->fn[19 + kind], rt_moe_blocks(bp.sw_fwd, 256), 1, 256, fwd_args, errcode, errbuf, errsz) &&
         rt_moe_bwd_phase(st, dt, &bp, false, dyp, dp, dact, act, ddown, hidden, dim, dim, hidden, errcode, errbuf, errsz) &&
         rt_moe_launch(st, ctx->fn[21 + kind], rt_moe_blocks(bp.sw_bwd, 256), 1, 256, bwd_args, errcode, errbuf, errsz) &&
         rt_moe_bwd_phase(st, dt, &bp, true, gu, gp, dx, xp, dgate, dim, gu_cols, gu_cols, dim, errcode, errbuf, errsz);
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
    CUresult status = st->cu.cuMemcpyDtoDAsync_v2
        ? st->cu.cuMemcpyDtoDAsync_v2(dst, src, bytes, st->cu.stream)
        : (st->cu.cuMemcpyDtoD_v2 ? rt_cu_dtod(st, dst, src, bytes) : (CUresult)1);
    return rt_moe_sync_ok(st, status, "MoE dispatch copy", errcode, errbuf, errsz);
}

/* A copy always covers a whole expert/source span (source rows are already sorted by global expert,
 * so each peer uses one span), with no per-token host work. */
static bool rt_moe_ep_spans(RtState *st, bool pack, CUdeviceptr peer_buffer, CUdeviceptr other_buf,
                            const int32_t *counts_or_offs, const int32_t *local_offsets,
                            int first, int experts, int capacity, size_t row_bytes, bool reverse,
                            char *errcode, char *errbuf, size_t errsz) {
    _Static_assert(RT_MOE_MAX_SPANS >= RT_MOE_MAX_EXPERTS + RT_MOE_EP_WORLD, "EP copy plan capacity");
    _Static_assert(RT_MOE_MAX_EXPERTS == 128 && RT_MOE_EP_WORLD == 4 && RT_MOE_EP_FIELDS == 5,
                   "MoE EP constants pin");
    W2gMoeEpSpanPlan plan = {peer_buffer, other_buf, first, experts, capacity, (int64_t)row_bytes, reverse ? 1 : 0, 0, {{{0}}}};
    int64_t nr = pack
                     ? w2gm_as_ep_pack_plan((const uint8_t *)counts_or_offs, (int64_t)(4 * experts + 1) * 4,
                                            (uint8_t *)&plan, (int64_t)sizeof(plan))
                     : w2gm_as_ep_reorder_plan((const uint8_t *)counts_or_offs,
                                               (int64_t)(RT_MOE_EP_WORLD * (RT_MOE_MAX_EXPERTS + RT_MOE_EP_FIELDS) * 4),
                                               (const uint8_t *)local_offsets, (int64_t)(experts + 1) * 4,
                                               (uint8_t *)&plan, (int64_t)sizeof(plan));
    if (nr < 0) return rt_moe_fail(errcode, errbuf, errsz, "ERR_INVALID_ARG", "MoE EP span plan failed");
    return rt_moe_copy_spans(st, &plan.list, (unsigned)nr, errcode, errbuf, errsz);
}

/* Reject-together for the EP verb (persist-dist C5, closing the open Wave 3 integrator item).
 *
 * MOE_EP_FORWARD runs three collectives inside one RPC: the metadata all-gather (seq), the dispatch all-to-all
 * (seq + 1) and the combine all-to-all (seq + 2). Every rank issues them in this order (SPMD), and each one is a
 * verified C1/C2 collective: its schedule exchange fails on every rank together when one rank joins it with a
 * poisoned record (ERR_DIST_PEER_REJECTED, communicator consistent, group healthy). *next names the collective
 * this rank must join next: a local failure (stale handle, bad shape, OOM, a failed kernel, an injected fault)
 * before that collective's exchange leaves *next >= 0, and the dispatcher then joins that exchange poisoned
 * (dist_end_collective), so the peers fail at the same stage within one exchange instead of hanging in it until
 * the group timeout (Wave 3 aborted this rank's communicator: peers timed out and the group was lost).
 * *next = -1: nothing to join, because the failing collective itself reached its exchange (it then failed on every
 * rank together, or aborted the group by itself), every rank decided the same outcome from verified gathered data
 * (metadata mismatch, empty dispatch), or the last collective already completed (later failures are local only;
 * the group stays healthy). Collective outputs are preallocated (into / DIST_ALLTOALL_INTO destinations) so no
 * allocation can fail after an exchange was verified. */

/* TEST-ONLY (C5 probe): MOE_EP_FAULT <stage> arms a one-shot local failure of this rank's next MOE_EP_FORWARD:
 * pre (before the all-gather), dispatch (after the verified all-gather, standing in for a dispatch-buffer OOM),
 * combine (after the dispatch all-to-all and the expert GEMMs), post (after the combine all-to-all) or none. */
enum { RT_MOE_FAULT_NONE, RT_MOE_FAULT_PRE, RT_MOE_FAULT_DISPATCH, RT_MOE_FAULT_COMBINE, RT_MOE_FAULT_POST };
static int g_moe_ep_fault;
static const char *const g_moe_ep_fault_names[] = { "none", "pre", "dispatch", "combine", "post" };

static bool rt_moe_ep_fault(int stage, char *errcode, char *errbuf, size_t errsz) {
    if (g_moe_ep_fault != stage) return false;
    g_moe_ep_fault = RT_MOE_FAULT_NONE;
    strcpy(errcode, "ERR_MOE_FAULT_INJECTED");
    snprintf(errbuf, errsz, "injected local MoE EP failure at stage %s (MOE_EP_FAULT)", g_moe_ep_fault_names[stage]);
    return true;
}

/* Runs one verified collective of the EP verb as the stage *next names. On success *next advances to `then`
 * (-1 after the last collective); on failure it becomes -1 once the collective reached its exchange. */
static void rt_moe_ep_coll_begin(int64_t *next, int64_t seq_k) {
    g_dist_preflight_entered = false;
    *next = seq_k;
}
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
    (rt_moe_ep_coll_begin((next), (seq_k)), rt_moe_ep_coll_end((next), (call), (then)))

/* Allgather the expert counts and the common layer shape. The largest actual rank-to-rank bucket determines
 * the common padded all-to-all count. Returns 1 = planned, 0 = failed locally (*next says which collective to
 * join), -1 = every rank failed identically on the verified gathered metadata (group aborted consistently). */
static int rt_moe_ep_plan(RtState *st, RtDistGroup *pg, int pg_id, int rank, int64_t seq, RtDtype dtype,
                          RtMoeLayerShape s, uint64_t count_h,
                          int32_t counts[RT_MOE_EP_WORLD][RT_MOE_MAX_EXPERTS + RT_MOE_EP_FIELDS],
                          int32_t source_offsets[RT_MOE_MAX_EXPERTS + 1],
                          int32_t expert_offsets[RT_MOE_MAX_EXPERTS / RT_MOE_EP_WORLD + 1],
                          int *capacity, int64_t *next, char *errcode, char *errbuf, size_t errsz) {
    uint64_t send = 0, gathered = 0, out_h = 0;
    const int fields = RT_MOE_EP_FIELDS, len = fields + RT_MOE_MAX_EXPERTS;
    int32_t header[RT_MOE_MAX_EXPERTS + RT_MOE_EP_FIELDS];
    int64_t hi[8] = {0, s.experts, s.dim, s.hidden, s.topk, (int64_t)dtype, 0, 0};
    uint8_t z = 0;
    (void)w8e_moe_ep_plan_hdr((const uint8_t *)hi, 64, &z, 0, (uint8_t *)header, (int64_t)sizeof(header));
    int rc = 0;
    CUdeviceptr send_ptr = rt_moe_alloc(st, DT_I32, len, &send, errcode, errbuf, errsz);
    if (!send_ptr || !rt_moe_alloc(st, DT_I32, (int64_t)len * RT_MOE_EP_WORLD, &gathered, errcode, errbuf, errsz) ||
        !dist_host_to_slot(st, rt_lookup_handle(st, send), header, sizeof(header), errcode, errbuf, errsz)) goto done;
    if (count_h && !rt_moe_ep_copy(st, send_ptr + fields * sizeof(int32_t),
                                    rt_lookup_handle(st, count_h)->dev_ptr, s.experts * sizeof(int32_t),
                                    errcode, errbuf, errsz)) goto done;
    if (rt_moe_ep_fault(RT_MOE_FAULT_PRE, errcode, errbuf, errsz)) goto done;
    if (!RT_MOE_EP_COLL(next, seq, seq + 1,
                        rt_dist_allgather_into(st, pg_id, seq, send, gathered, &out_h, errcode, errbuf, errsz))) goto done;
    /* The all-gather completed (bounded wait): the legacy-barrier copy cannot block on a peer. */
    if (!rt_moe_sync_ok(st, rt_cu_dtoh(st, counts, rt_lookup_handle(st, gathered)->dev_ptr, sizeof(int32_t) *
                                       (size_t)len * RT_MOE_EP_WORLD), "MoE count readback", errcode, errbuf, errsz))
        goto done;
    /* Checks on the gathered metadata alone: every rank holds identical bytes, so every rank decides alike. */
    W2gMoeEpMetaHdr hdr = {(uint32_t)s.experts, (uint32_t)s.dim, (uint32_t)s.hidden, (uint32_t)s.topk,
                           (uint32_t)dtype, (uint32_t)rank, (uint32_t)s.tokens, 0u};
    W2gMoeEpPlanOut pout = {0};
    int64_t vm = w2gm_as_ep_verify_meta((const uint8_t *)counts, (int64_t)(sizeof(int32_t) * (size_t)len * RT_MOE_EP_WORLD),
                                        (const uint8_t *)&hdr, (int64_t)sizeof(hdr), (uint8_t *)&pout, (int64_t)sizeof(pout));
    if (vm < 0) goto mismatch;
    if (vm == 0) {
        rt_moe_fail(errcode, errbuf, errsz, "ERR_INVALID_ARG", "MoE token counts do not cover this rank's routes");
        goto done;
    }
    *capacity = (int)pout.capacity;
    memcpy(source_offsets, pout.source_offsets, (size_t)(s.experts + 1) * sizeof(int32_t));
    memcpy(expert_offsets, pout.expert_offsets, (size_t)(s.experts / RT_MOE_EP_WORLD + 1) * sizeof(int32_t));
    rc = 1;
    goto done;
mismatch:
    /* A verified disagreement (C1 rule): abort consistently everywhere; the communicator is idle and consistent,
     * so DIST_DESTROY tears it down gracefully. No rank joins anything further. */
    rt_dist_abort_group_consistent(pg);
    *next = -1;
    rc = -1;
    strcpy(errcode, "ERR_DIST_SCHEDULE_MISMATCH");
    snprintf(errbuf, errsz, "MoE ranks disagree on the layer shape or token count metadata is invalid");
done:
    rt_moe_drop(st, gathered);
    rt_moe_drop(st, send);
    return rc;
}

static bool rt_moe_ep_experts(RtState *st, RtDistGroup *pg, int pg_id, int64_t seq, RtDtype dtype,
                              RtMoeLayerShape s, CUdeviceptr sorted, CUdeviceptr gate, CUdeviceptr down,
                              uint64_t count_h, int64_t *next, char *errcode, char *errbuf, size_t errsz) {
    int32_t counts[RT_MOE_EP_WORLD][RT_MOE_MAX_EXPERTS + RT_MOE_EP_FIELDS];
    int32_t source_offsets[RT_MOE_MAX_EXPERTS + 1];
    int32_t expert_offsets[RT_MOE_MAX_EXPERTS / RT_MOE_EP_WORLD + 1];
    int capacity = 0;
    if (rt_moe_ep_plan(st, pg, pg_id, pg->rank, seq, dtype, s, count_h, counts, source_offsets,
                       expert_offsets, &capacity, next, errcode, errbuf, errsz) != 1) return false;
    if (capacity == 0) {
        /* All ranks make the same empty-batch decision from the verified counts: nobody issues the all-to-alls. A rank
         * whose count readback or local coverage check failed cannot know that and joins seq + 1 poisoned (review L1),
         * so the empty case still runs one header-only verified exchange at seq + 1: that rank then rejects together
         * with its peers instead of waiting out the timeout or pairing with their next collective. */
        DistPreflight npf = { pg_id, 5, seq + 1, 0, 0, 0 };
        return RT_MOE_EP_COLL(next, seq + 1, -1, dist_nccl_preflight(st, pg, &npf, true, NULL, errcode, errbuf, errsz));
    }
    int64_t gi[8] = {1, s.experts, s.dim, (int64_t)dtype, pg->rank, capacity, 0, 0}, go[5] = {0};
    if (w8e_moe_ep_plan_hdr((const uint8_t *)gi, 64, (const uint8_t *)expert_offsets,
                            (int64_t)sizeof(expert_offsets), (uint8_t *)go, 40) != 0)
        return rt_moe_fail(errcode, errbuf, errsz, "ERR_INVALID_ARG", "MoE dispatch size overflow");
    uint64_t send = 0, recv = 0, local_x = 0, local_y = 0, returned = 0, out_h = 0;
    const int local = (int)go[0], first = (int)go[1], rows = (int)go[2];
    const size_t row_bytes = (size_t)go[3];
    const int64_t padded_elements = go[4];
    bool ok = false;
    /* Dispatch stage: the all-to-all destination is allocated up front (DIST_ALLTOALL_INTO form), so an OOM is a
     * local failure before the exchange (rejects together) rather than after it (would abort the group). */
    CUdeviceptr p = rt_moe_alloc(st, dtype, padded_elements, &send, errcode, errbuf, errsz);
    if (!p || !rt_moe_alloc(st, dtype, padded_elements, &recv, errcode, errbuf, errsz) ||
        !rt_moe_ep_spans(st, true, p, sorted, source_offsets, NULL, 0, local, capacity, row_bytes, false,
                         errcode, errbuf, errsz) ||
        rt_moe_ep_fault(RT_MOE_FAULT_DISPATCH, errcode, errbuf, errsz) ||
        !RT_MOE_EP_COLL(next, seq + 1, seq + 2,
                        rt_nccl_alltoall(st, pg_id, seq + 1, send, recv, &out_h, errcode, errbuf, errsz))) goto done;
    CUdeviceptr x = 0, y = 0;
    if (rows) {
        x = rt_moe_alloc(st, dtype, (int64_t)rows * s.dim, &local_x, errcode, errbuf, errsz);
        if (!x) goto done;
        y = rt_moe_alloc(st, dtype, (int64_t)rows * s.dim, &local_y, errcode, errbuf, errsz);
        if (!y || !rt_moe_ep_spans(st, false, rt_lookup_handle(st, recv)->dev_ptr, x, &counts[0][0], expert_offsets,
                                   first, local, capacity, row_bytes, false, errcode, errbuf, errsz) ||
            !rt_moe_experts(st, dtype, x, gate, down, y, expert_offsets, rows, local, s.dim, s.hidden,
                            errcode, errbuf, errsz)) goto done;
    }
    /* Combine stage. */
    if (!rt_moe_ep_spans(st, false, p, y, &counts[0][0], expert_offsets, first, local, capacity, row_bytes, true,
                         errcode, errbuf, errsz) ||
        rt_moe_ep_fault(RT_MOE_FAULT_COMBINE, errcode, errbuf, errsz)) goto done;
    rt_moe_drop(st, recv);
    recv = 0;
    if (!rt_moe_alloc(st, dtype, padded_elements, &returned, errcode, errbuf, errsz) ||
        !RT_MOE_EP_COLL(next, seq + 2, -1,
                        rt_nccl_alltoall(st, pg_id, seq + 2, send, returned, &out_h, errcode, errbuf, errsz))) goto done;
    ok = rt_moe_ep_spans(st, true, rt_lookup_handle(st, returned)->dev_ptr, sorted, source_offsets, NULL, 0, local,
                         capacity, row_bytes, true, errcode, errbuf, errsz) &&
         !rt_moe_ep_fault(RT_MOE_FAULT_POST, errcode, errbuf, errsz);
done:
    /* Freed scratch goes through rt_free_slot_idx -> rt_cuda_free_slot_dev, which parks it while any comm lane
     * has pending work (C1 B1). The collectives above ran on the session stream and completed (or were aborted
     * and the stream drained by rt_nccl_wait, else the session is poisoned), so no NCCL kernel still reads them. */
    rt_moe_drop(st, returned);
    rt_moe_drop(st, local_y);
    rt_moe_drop(st, local_x);
    rt_moe_drop(st, recv);
    rt_moe_drop(st, send);
    return ok;
}

/* Both layer entry points retain caller-owned inputs and release every internal handle. */
static bool rt_moe_layer_forward(RtState *st, RtDistGroup *pg, int pg_id, int64_t seq, RtDtype dtype,
                                 const uint64_t ins[4], RtMoeLayerShape s, uint64_t *out, int64_t *ep_next,
                                 char *errcode, char *errbuf, size_t errsz) {
    W2gMoeLayerIn li = {pg ? 1 : 0, s.tokens, s.experts, s.topk, s.dim, s.hidden};
    W2gMoeOut lo = {0};
    int64_t lc = w2gm_as_layer_check((const uint8_t *)&li, (int64_t)sizeof(li), (uint8_t *)&lo, (int64_t)sizeof(lo));
    if (lc != 0)
        return rt_moe_fail(errcode, errbuf, errsz, "ERR_INVALID_ARG",
                           lc == -2 ? "MoE expert weight size overflow" : "invalid MoE layer or expert shard shape");
    W8eMoeSlotSpec sp[4] = {
        {ins[0], pg ? -1 : (int)dtype, lo.v2}, {ins[1], -1, lo.v3},
        {ins[2], pg ? -2 : (int)dtype, lo.v4}, {ins[3], pg ? -2 : (int)dtype, lo.v5}
    };
    W8eMoeSlotRes rs[4];
    if (!rt_moe_validate_slots(st, sp, 4, rs, errcode, errbuf, errsz)) return false;
    dtype = (RtDtype)rs[0].dtype;
    if (dtype != DT_F32 && dtype != DT_BF16)
        return rt_moe_fail(errcode, errbuf, errsz, "ERR_INVALID_ARG", "MoE layer requires f32 or bf16");
    uint64_t route[7] = {0}, sorted = 0, sorted_y = 0;
    bool ok = false;
    if (s.tokens && (!rt_moe_route(st, ins[1], s.tokens, s.experts, s.topk, route, errcode, errbuf, errsz) ||
                     !rt_moe_permute(st, ins[0], route[5], s.tokens, s.topk, s.dim, &sorted,
                                     errcode, errbuf, errsz))) goto done;
    if (pg) {
        CUdeviceptr x = sorted ? rt_lookup_handle(st, sorted)->dev_ptr : 0;
        if (!rt_moe_ep_experts(st, pg, pg_id, seq, dtype, s, x, (CUdeviceptr)rs[2].dev_ptr, (CUdeviceptr)rs[3].dev_ptr,
                               route[3], ep_next, errcode, errbuf, errsz)) goto done;
    } else if (s.tokens) {
        int32_t offsets[RT_MOE_MAX_EXPERTS + 1];
        int r = s.tokens * s.topk;
        if (!rt_moe_read_offsets(st, route[4], r, s.experts, offsets, errcode, errbuf, errsz)) goto done;
        CUdeviceptr y = rt_moe_alloc(st, dtype, (int64_t)r * s.dim, &sorted_y, errcode, errbuf, errsz);
        if (!y || !rt_moe_experts(st, dtype, rt_lookup_handle(st, sorted)->dev_ptr, (CUdeviceptr)rs[2].dev_ptr,
                                   (CUdeviceptr)rs[3].dev_ptr, y, offsets, r, (int)lo.v0, s.dim, s.hidden,
                                   errcode, errbuf, errsz)) goto done;
    }
    ok = s.tokens ? rt_moe_combine(st, pg ? sorted : sorted_y, route[5], route[1], s.tokens, s.topk, s.dim,
                                   out, errcode, errbuf, errsz)
                  : rt_moe_alloc(st, dtype, 0, out, errcode, errbuf, errsz) != 0;
done:
    rt_moe_drop(st, sorted_y);
    rt_moe_drop(st, sorted);
    for (int i = 0; i < 7; ++i) rt_moe_drop(st, route[i]);
    return ok;
}

/* The device pool is shared by all session streams. Complete operations before the next RPC can switch streams
 * and recycle a released MoE allocation. The sync is the comm-aware bounded one (C3): a timeout of comm work
 * the stream waits on reports ERR_DIST_TIMEOUT without poisoning. A failure that already set errcode keeps it. */
static bool rt_moe_finish(RtState *st, bool ok, char *errcode, char *errbuf, size_t errsz) {
    if (st->poisoned) {
        if (ok || !errcode[0]) rt_moe_fail(errcode, errbuf, errsz, "ERR_SESSION_POISONED", "session is poisoned");
        return false;
    }
    CUresult r = rt_cuda_sync(st);
    if (r != CUDA_SUCCESS) {
        if (ok || st->poisoned) (void)rt_moe_sync_ok(st, r, "MoE completion", errcode, errbuf, errsz);
        return false;
    }
    return ok;
}

/* EP local failure before collective `next` (>= 0): join its schedule exchange poisoned so every rank fails it
 * together and the group stays healthy (C1 reject-together). With ALIEN_ML_DIST_REJECT_TOGETHER=0 the peers are
 * left to time out, so this rank aborts its communicator as Wave 3 did (the group is lost on every rank). */
static void rt_moe_ep_reject(RtState *st, RtDistGroup *pg, int pg_id, int64_t next) {
    if (!pg || next < 0 || pg->aborted || !pg->nccl_comm) return;
    const char *rt_env = getenv("ALIEN_ML_DIST_REJECT_TOGETHER");
    if (rt_env && strcmp(rt_env, "0") == 0) {
        rt_nccl_abort_comm(pg);
        return;
    }
    g_dist_preflight_entered = false;
    (void)dist_end_collective(st, false, pg_id, next);
}

static int64_t rt_moe_parse_toks(char **toks, int ntoks, int64_t kind, int64_t a, int64_t b, int64_t c,
                                 int64_t out[16]) {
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
    return w8e_moe_parse_verb_args(flat, (int64_t)pos, (const uint8_t *)spans, (int64_t)ntoks * 8,
                                   (uint8_t *)out, 128);
}

/* Parse (pg_id, seq) prefix (any length, incl. zero-padded) so bad tails still reject collectively. */
static bool rt_moe_parse_ep_prefix(char **toks, int ntoks, int *pg_out, int64_t *seq_out) {
    return ntoks >= 5 && rt_parse_int(toks[3], pg_out) && rt_parse_i64(toks[4], seq_out) &&
           *seq_out >= 0 && *seq_out <= INT64_MAX - 3;
}

static int rt_cuda_moe_try_dispatch_impl(RtState *st, const char *verb, char **toks, int ntoks,
                                         char *payload, size_t payload_sz, char *errcode, char *errbuf, size_t errsz) {
    if (strncmp(verb, "MOE_", 4) != 0) return 0;
    int64_t po[16] = {0};
    if (strcmp(verb, "MOE_EP_FAULT") == 0) {
        int64_t stage = rt_moe_parse_toks(toks, ntoks, 0, 0, 0, 0, po);
        if (stage < 0)
            return rt_moe_fail(errcode, errbuf, errsz, "ERR_PARSE", "MOE_EP_FAULT expects none|pre|dispatch|combine|post") ? 1 : -1;
        g_moe_ep_fault = (int)stage;
        return 1;
    }
    bool ep = strcmp(verb, "MOE_EP_FORWARD") == 0;
    if (ep && st->is_cuda) {
        /* C5: refused before touching the stream or the group (no poisoned join, no group abort): its collectives
         * would be captured (C4) while the plan reads expert counts back to the host. Like any RPC failing
         * mid-capture, the reply ends the capture (rt_wire_fail_code), so peers capturing collectives on a
         * known group still fail together at CGRAPH_END. */
        if (st->cu.is_capturing)
            return rt_moe_fail(errcode, errbuf, errsz, "ERR_CAPTURE", "MOE_EP_FORWARD cannot run during CUDA Graph capture") ? 1 : -1;
        if (g_dg_pending.on)
            return rt_moe_fail(errcode, errbuf, errsz, "ERR_CAPTURE_ABORTED", "CUDA Graph capture aborted: call CGRAPH_END before MOE_EP_FORWARD") ? 1 : -1;
    }
    if (!rt_moe_ready(st, errcode, errbuf, errsz)) return -1;
    W2gMoeOut vo = {0};
    uint64_t out[7] = {0};
    int nout = 1;
    bool ok = false;
    if (!w2gm_as_parse_verb((const uint8_t *)verb, (int64_t)strlen(verb), (uint8_t *)&vo, (int64_t)sizeof(vo))) {
        if (!ep && strcmp(verb, "MOE_FORWARD") != 0) return 0;
        int pg_id = -1;
        int64_t seq = 0, ep_next = -1;
        RtDistGroup *pg = NULL;
        if (ep) {
            if (!rt_moe_parse_ep_prefix(toks, ntoks, &pg_id, &seq))
                return rt_moe_fail(errcode, errbuf, errsz, "ERR_PARSE",
                                   "MOE_EP_FORWARD expects pg seq x logits gate_up down T E K D F") ? 1 : -1;
            pg = rt_p2p_group(st, pg_id, errcode, errbuf, errsz);
            if (!pg) return -1;
            if (pg->world_size != RT_MOE_EP_WORLD)
                return rt_moe_fail(errcode, errbuf, errsz, "ERR_INVALID_ARG", "MoE expert parallelism requires four NCCL ranks") ? 1 : -1;
            /* From here every local failure joins the all-gather (seq) poisoned: peers fail it together. */
            ep_next = seq;
            dist_begin_collective();
        }
        int64_t prc = rt_moe_parse_toks(toks, ntoks, 1, ep ? 1 : 0, 0, 0, po);
        ok = (prc == 0);
        if (!ok) rt_moe_fail(errcode, errbuf, errsz, "ERR_PARSE", ep ? "MOE_EP_FORWARD bad args" : "MOE_FORWARD bad args");
        /* The session stream must be the default (blocking) stream: the count header is staged with a synchronous
         * HtoD on the legacy stream, which only the blocking stream is ordered after. */
        if (ok && ep && st->streams_state && ((RtCudaStreamsState *)st->streams_state)->active_sid != 0)
            ok = rt_moe_fail(errcode, errbuf, errsz, "ERR_INVALID_ARG", "MoE expert parallelism requires the default session stream");
        uint64_t in4[4] = {(uint64_t)po[5], (uint64_t)po[6], (uint64_t)po[7], (uint64_t)po[8]};
        RtMoeLayerShape shape = {(int)po[9], (int)po[10], (int)po[11], (int)po[12], (int)po[13]};
        if (ep) g_fx_force_verified = true; /* review L2: no trusted all-to-all inside the EP verb */
        if (ok) ok = rt_moe_layer_forward(st, pg, pg_id, seq, (RtDtype)po[4], in4, shape, &out[0], &ep_next, errcode, errbuf, errsz);
        g_fx_force_verified = false;
        if (ep) {
            /* Join the collective the failure stopped this rank short of (no-op when nothing is pending), then
             * finish the per-RPC dist telemetry. The fault is one-shot per call. */
            if (!ok) rt_moe_ep_reject(st, pg, pg_id, ep_next);
            (void)dist_end_collective(st, true, pg_id, -1);
            g_moe_ep_fault = RT_MOE_FAULT_NONE;
        }
    } else {
        enum { ROUTE, PERMUTE, COMBINE, UNPERM_BWD, ROUTER_BWD, GROUPED, GROUPED_BWD, PERM_BWD } op = (int)vo.v0;
        AlienArg aux;
        if (rt_moe_parse_toks(toks, ntoks, 2, vo.v1, vo.v2, op == ROUTER_BWD ? 1 : 0, po) != 0 ||
            (op == ROUTER_BWD && !rt_parse_scalar_val(DT_F32, toks[ntoks - 1], &aux)))
            return rt_moe_fail(errcode, errbuf, errsz, "ERR_PARSE", "invalid arguments for MoE verb") ? 1 : -1;
        uint64_t in[5] = {(uint64_t)po[5], (uint64_t)po[6], (uint64_t)po[7], (uint64_t)po[8], (uint64_t)po[9]};
        int a = (int)po[10], b = (int)po[11], c = (int)po[12], d = (int)po[13];
        nout = (int)vo.v3;
        RtDtype dtype = (RtDtype)vo.v4;
        if (op <= ROUTER_BWD || op == PERM_BWD)
            ok = rt_moe_exec_kernel_op(st, op == PERM_BWD ? COMBINE : (int)op, in, a, b, c,
                                       op == ROUTER_BWD ? aux.val.f32 : 0.0f, out, nout, errcode, errbuf, errsz);
        else if (op == GROUPED)
            ok = rt_moe_grouped(st, dtype, in, a, b, c, d, out, errcode, errbuf, errsz);
        else
            ok = rt_moe_grouped_bwd(st, dtype, in, a, b, c, d, out, errcode, errbuf, errsz);
    }
    ok = rt_moe_finish(st, ok, errcode, errbuf, errsz);
    /* The protocol uses positive signed-60-bit handles; seven of them fit in 140 bytes incl. NUL. */
    if (ok && w8e_moe_fmt_handles((const uint8_t *)out, (int64_t)sizeof(out), nout, (uint8_t *)payload, (int64_t)payload_sz) < 0)
        ok = rt_moe_fail(errcode, errbuf, errsz, "ERR_INTERNAL", "MoE response buffer is too small");
    if (ok) return 1;
    for (int i = 0; i < nout; ++i) rt_moe_drop(st, out[i]);
    return -1;
}

static int rt_cuda_moe_try_dispatch(RtState *st, const char *verb, char **toks, int ntoks,
                                    char *payload, size_t payload_sz, char *errcode, char *errbuf, size_t errsz) {
    int rc = rt_cuda_moe_try_dispatch_impl(st, verb, toks, ntoks, payload, payload_sz, errcode, errbuf, errsz);
    /* MOE_EP_FAULT is one-shot per MOE_EP_FORWARD call, whatever its exit path (review L4). */
    if (strcmp(verb, "MOE_EP_FORWARD") == 0) g_moe_ep_fault = RT_MOE_FAULT_NONE;
    return rc;
}

#else /* Non-PTX CPU-only build: fail closed with ERR_NO_CUDA on all MoE ops (zero helper stubs). */
#define RT_MOE_NC(ec, eb, es) rt_moe_fail((ec), (eb), (es), "ERR_NO_CUDA", "MoE requires W2G leaves")
static inline void rt_moe_shutdown(RtState *st) { (void)st; (void)g_rt_sync_errmsg; }
static inline void rt_moe_drop(RtState *st, uint64_t h) { (void)st; (void)h; }
static inline bool rt_moe_route_shape(int t, int e, int k) { (void)t; (void)e; (void)k; return false; }
static inline bool rt_moe_sync_ok(RtState *st, CUresult r, const char *op, char *ec, char *eb, size_t es) { (void)st; (void)r; (void)op; return RT_MOE_NC(ec, eb, es); }
static inline CUdeviceptr rt_moe_alloc(RtState *st, RtDtype dt, int64_t n, uint64_t *o, char *ec, char *eb, size_t es) { (void)st; (void)dt; (void)n; if (o) *o = 0; RT_MOE_NC(ec, eb, es); return 0; }
static inline RtSlot *rt_moe_slot(RtState *st, uint64_t h, int dt, int64_t n, char *ec, char *eb, size_t es) { (void)st; (void)h; (void)dt; (void)n; RT_MOE_NC(ec, eb, es); return NULL; }
static inline bool rt_moe_zero(RtState *st, CUdeviceptr p, size_t b, char *ec, char *eb, size_t es) { (void)st; (void)p; (void)b; return RT_MOE_NC(ec, eb, es); }
static inline bool rt_moe_copy_spans(RtState *st, const RtMoeSpanList *l, unsigned c, char *ec, char *eb, size_t es) { (void)st; (void)l; (void)c; return RT_MOE_NC(ec, eb, es); }
static inline bool rt_moe_ep_copy(RtState *st, CUdeviceptr d, CUdeviceptr s, size_t b, char *ec, char *eb, size_t es) { (void)st; (void)d; (void)s; (void)b; return RT_MOE_NC(ec, eb, es); }
static inline bool rt_moe_finish(RtState *st, bool ok, char *ec, char *eb, size_t es) { (void)st; (void)ok; return RT_MOE_NC(ec, eb, es); }
static inline bool rt_moe_route(RtState *st, uint64_t l, int t, int e, int k, uint64_t o[7], char *ec, char *eb, size_t es) { (void)st; (void)l; (void)t; (void)e; (void)k; memset(o, 0, 7 * sizeof(*o)); return RT_MOE_NC(ec, eb, es); }
static inline bool rt_moe_permute(RtState *st, uint64_t x, uint64_t m, int t, int k, int d, uint64_t *o, char *ec, char *eb, size_t es) { (void)st; (void)x; (void)m; (void)t; (void)k; (void)d; if (o) *o = 0; return RT_MOE_NC(ec, eb, es); }
static inline bool rt_moe_combine(RtState *st, uint64_t s, uint64_t m, uint64_t w, int t, int k, int d, uint64_t *o, char *ec, char *eb, size_t es) { (void)st; (void)s; (void)m; (void)w; (void)t; (void)k; (void)d; if (o) *o = 0; return RT_MOE_NC(ec, eb, es); }
static inline bool rt_moe_unperm_bwd(RtState *st, const uint64_t in[4], int t, int k, int d, uint64_t o[2], char *ec, char *eb, size_t es) { (void)st; (void)in; (void)t; (void)k; (void)d; o[0] = o[1] = 0; return RT_MOE_NC(ec, eb, es); }
static inline bool rt_moe_router_bwd(RtState *st, const uint64_t in[5], int t, int e, int k, float a, uint64_t *o, char *ec, char *eb, size_t es) { (void)st; (void)in; (void)t; (void)e; (void)k; (void)a; if (o) *o = 0; return RT_MOE_NC(ec, eb, es); }
static inline bool rt_moe_experts(RtState *st, RtDtype dt, CUdeviceptr x, CUdeviceptr g, CUdeviceptr dn, CUdeviceptr y, const int32_t *offs, int r, int e, int d, int h, char *ec, char *eb, size_t es) { (void)st; (void)dt; (void)x; (void)g; (void)dn; (void)y; (void)offs; (void)r; (void)e; (void)d; (void)h; return RT_MOE_NC(ec, eb, es); }
static inline bool rt_moe_grouped(RtState *st, RtDtype dt, const uint64_t in[4], int r, int e, int d, int h, uint64_t *o, char *ec, char *eb, size_t es) { (void)st; (void)dt; (void)in; (void)r; (void)e; (void)d; (void)h; if (o) *o = 0; return RT_MOE_NC(ec, eb, es); }
static inline bool rt_moe_grouped_bwd(RtState *st, RtDtype dt, const uint64_t in[5], int r, int e, int d, int h, uint64_t o[3], char *ec, char *eb, size_t es) { (void)st; (void)dt; (void)in; (void)r; (void)e; (void)d; (void)h; o[0] = o[1] = o[2] = 0; return RT_MOE_NC(ec, eb, es); }
static inline bool rt_moe_layer_forward(RtState *st, RtDistGroup *pg, int id, int64_t sq, RtDtype dt, const uint64_t in[4], RtMoeLayerShape s, uint64_t *o, int64_t *en, char *ec, char *eb, size_t es) { (void)st; (void)pg; (void)id; (void)sq; (void)dt; (void)in; (void)s; (void)en; if (o) *o = 0; return RT_MOE_NC(ec, eb, es); }
static inline int rt_cuda_moe_try_dispatch(RtState *st, const char *v, char **t, int n, char *p, size_t ps, char *ec, char *eb, size_t es) { (void)st; (void)t; (void)n; if (!v || strncmp(v, "MOE_", 4) != 0) return 0; if (p && ps) p[0] = '\0'; return RT_MOE_NC(ec, eb, es) ? 1 : -1; }
#undef RT_MOE_NC
#endif /* ALIEN_ML_HAVE_W2G_LEAVES */

#endif /* ALIEN_ML_RT_CUDA_MOE_H */
