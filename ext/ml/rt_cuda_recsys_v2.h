#ifndef ALIEN_ML_RT_CUDA_RECSYS_V2_H
#define ALIEN_ML_RT_CUDA_RECSYS_V2_H

#include "rt_common.h"

/* -------------------------------------------------------------------------
 * Built-in PTX 7.0 Mixed-Precision (bf16/f16) RecSys v2 Kernels
 * Targets: sm_80 (Ampere A100) & sm_90 (Hopper H100), 0 register spills
 *
 * All kernels are 100% stream-ordered, CUDA-Graph-capturable, and use full
 * 64-bit u64 byte offsets for multi-GB (>4 GiB) mega-scale embedding tables:
 *   1. TBE_FWD_BF16 / TBE_FWD_F16: 128-bit ld.global.v4.u32 / st.global.v4.u32
 *      vectorized Table-Batched EmbeddingBag Forward (8 halfs/thread, FP32
 *      accumulation, multi-bag warp packing, plus scalar fallback for D%8!=0)
 *   2. TBE_BWD_ADAGRAD_BF16 / TBE_BWD_ADAGRAD_F16: Deadlock-free 2-pass sparse
 *      active-row dedup + exact FP32-accumulated RowWiseAdagrad update directly
 *      on bf16/f16 tables with 64-bit u64 byte offsets
 *   3. DLRM_INTERACT_FWD_BF16 / BWD_BF16: Shared-memory-cached upper-triangular
 *      dot-interaction forward & fused backward in bf16 with FP32 accumulation
 *   4. BIAS_RELU_FWD_BF16 (alias BIAS_RELU_BF16) / RELU_BIAS_BWD_BF16:
 *      Fused MLP bias+ReLU forward and grad+dbias reduce in bf16 (FP32 accum)
 *   5. GEMM_INTO_BF16: Tensor Core cublasGemmEx (bf16/f16 inputs, FP32 accum,
 *      bf16/f16 or f32 output, CUDA-Graph-capturable)
 *   6. BCE_FWD_BWD_BF16, ADAM_STEP_BF16, COPY_2D_TO_3D_BF16, COPY_3D_TO_2D_BF16,
 *      COPY_2D_SLICE_BF16, UNPACK_SHARDED_BF16: Zero-cast end-to-end mixed-
 *      precision DLRM & 2-GPU NCCL sharded embedding helpers
 * ------------------------------------------------------------------------- */

/* Pure-Alien PTX emitted into build-time overlay rt_cuda_recsys_v2_ptx.h
 * by ext/ml/kernels/emit_ml_ptx.aln (source: ext/ml/kernels/emit_recsys_v2*.aln). */
#ifdef ALIEN_ML_HAVE_GENERATED_PTX
#include "rt_cuda_recsys_v2_ptx.h"
#endif

static bool rt_cuda_ensure_recsys_v2_mod(RtState *st, char *errcode, char *errbuf, size_t errsz) {
    if (st->cu.recsys_v2_mod) return true;
    if (!st->is_cuda || !st->cu.loaded) {
        if (errcode) strcpy(errcode, "ERR_NO_CUDA");
        if (errbuf && errsz > 0) snprintf(errbuf, errsz, "CUDA not initialized");
        return false;
    }
#ifndef ALIEN_ML_HAVE_GENERATED_PTX
    if (errcode) strcpy(errcode, "ERR_NO_CUDA");
    if (errbuf && errsz > 0) snprintf(errbuf, errsz, "recsys_v2: built without generated PTX overlay");
    return false;
#else
    CUmodule mod = NULL;
    CUresult r = st->cu.cuModuleLoadDataEx(&mod, RT_CUDA_RECSYS_V2_PTX, 0, NULL, NULL);
    if (r != CUDA_SUCCESS || !mod) {
        if (errcode) strcpy(errcode, "ERR_CUDA");
        if (errbuf && errsz > 0) snprintf(errbuf, errsz, "cuModuleLoadDataEx(recsys_v2) failed: %d", r);
        return false;
    }
    bool ok = true;
    ok = ok && (st->cu.cuModuleGetFunction(&st->cu.fn_v2_tbe_fwd_bf16_vec,    mod, "alien_v2_tbe_fwd_bf16_vec") == CUDA_SUCCESS);
    ok = ok && (st->cu.cuModuleGetFunction(&st->cu.fn_v2_tbe_fwd_bf16_scalar, mod, "alien_v2_tbe_fwd_bf16_scalar") == CUDA_SUCCESS);
    ok = ok && (st->cu.cuModuleGetFunction(&st->cu.fn_v2_tbe_fwd_f16_vec,     mod, "alien_v2_tbe_fwd_f16_vec") == CUDA_SUCCESS);
    ok = ok && (st->cu.cuModuleGetFunction(&st->cu.fn_v2_tbe_fwd_f16_scalar,  mod, "alien_v2_tbe_fwd_f16_scalar") == CUDA_SUCCESS);
    ok = ok && (st->cu.cuModuleGetFunction(&st->cu.fn_v2_tbe_ht_clear,        mod, "alien_v2_tbe_ht_clear") == CUDA_SUCCESS);
    ok = ok && (st->cu.cuModuleGetFunction(&st->cu.fn_v2_tbe_dedup_insert,    mod, "alien_v2_tbe_dedup_insert") == CUDA_SUCCESS);
    ok = ok && (st->cu.cuModuleGetFunction(&st->cu.fn_v2_tbe_dedup_lookup,    mod, "alien_v2_tbe_dedup_lookup") == CUDA_SUCCESS);
    ok = ok && (st->cu.cuModuleGetFunction(&st->cu.fn_v2_tbe_zero_grads,      mod, "alien_v2_tbe_bwd_zero_grads") == CUDA_SUCCESS);
    ok = ok && (st->cu.cuModuleGetFunction(&st->cu.fn_v2_tbe_zero_grads_v4,   mod, "alien_v2_tbe_bwd_zero_grads_v4") == CUDA_SUCCESS);
    ok = ok && (st->cu.cuModuleGetFunction(&st->cu.fn_v2_tbe_bwd_accum_bf16,  mod, "alien_v2_tbe_bwd_accum_bf16") == CUDA_SUCCESS);
    ok = ok && (st->cu.cuModuleGetFunction(&st->cu.fn_v2_tbe_adagrad_bf16,    mod, "alien_v2_tbe_adagrad_apply_bf16") == CUDA_SUCCESS);
    ok = ok && (st->cu.cuModuleGetFunction(&st->cu.fn_v2_tbe_adagrad_bf16_vec,mod, "alien_v2_tbe_adagrad_apply_bf16_vec") == CUDA_SUCCESS);
    ok = ok && (st->cu.cuModuleGetFunction(&st->cu.fn_v2_tbe_bwd_accum_f16,   mod, "alien_v2_tbe_bwd_accum_f16") == CUDA_SUCCESS);
    ok = ok && (st->cu.cuModuleGetFunction(&st->cu.fn_v2_tbe_adagrad_f16,     mod, "alien_v2_tbe_adagrad_apply_f16") == CUDA_SUCCESS);
    ok = ok && (st->cu.cuModuleGetFunction(&st->cu.fn_v2_interact_fwd_bf16,   mod, "alien_v2_dlrm_interact_fwd_bf16") == CUDA_SUCCESS);
    ok = ok && (st->cu.cuModuleGetFunction(&st->cu.fn_v2_interact_bwd_bf16,   mod, "alien_v2_dlrm_interact_bwd_bf16") == CUDA_SUCCESS);
    ok = ok && (st->cu.cuModuleGetFunction(&st->cu.fn_v2_interact_bwd_bf16_smem, mod, "alien_v2_dlrm_interact_bwd_bf16_smem") == CUDA_SUCCESS);
    ok = ok && (st->cu.cuModuleGetFunction(&st->cu.fn_v2_bias_relu_fwd_bf16,  mod, "alien_v2_bias_relu_fwd_bf16") == CUDA_SUCCESS);
    ok = ok && (st->cu.cuModuleGetFunction(&st->cu.fn_v2_relu_bias_bwd_bf16,  mod, "alien_v2_relu_bias_bwd_bf16") == CUDA_SUCCESS);
    ok = ok && (st->cu.cuModuleGetFunction(&st->cu.fn_v2_bce_fwd_bwd_bf16,    mod, "alien_v2_bce_logits_fwd_bwd_bf16") == CUDA_SUCCESS);
    ok = ok && (st->cu.cuModuleGetFunction(&st->cu.fn_v2_adam_step_bf16,      mod, "alien_v2_adam_step_bf16") == CUDA_SUCCESS);
    ok = ok && (st->cu.cuModuleGetFunction(&st->cu.fn_v2_copy_2d_to_3d_bf16,  mod, "alien_v2_copy_2d_to_3d_bf16") == CUDA_SUCCESS);
    ok = ok && (st->cu.cuModuleGetFunction(&st->cu.fn_v2_copy_3d_to_2d_bf16,  mod, "alien_v2_copy_3d_to_2d_bf16") == CUDA_SUCCESS);
    ok = ok && (st->cu.cuModuleGetFunction(&st->cu.fn_v2_copy_2d_slice_bf16,  mod, "alien_v2_copy_2d_slice_bf16") == CUDA_SUCCESS);
    ok = ok && (st->cu.cuModuleGetFunction(&st->cu.fn_v2_copy_2d_slice_scaled_bf16, mod, "alien_v2_copy_2d_slice_scaled_bf16") == CUDA_SUCCESS);
    ok = ok && (st->cu.cuModuleGetFunction(&st->cu.fn_v2_unpack_sharded_bf16, mod, "alien_v2_unpack_sharded_bf16") == CUDA_SUCCESS);
    if (!ok) {
        st->cu.cuModuleUnload(mod);
        if (errcode) strcpy(errcode, "ERR_CUDA");
        if (errbuf && errsz > 0) snprintf(errbuf, errsz, "cuModuleGetFunction(recsys_v2) failed");
        return false;
    }
    st->cu.recsys_v2_mod = mod;
    return true;
#endif
}

/* -------------------------------------------------------------------------
 * Host-side operand checks. The PTX kernels index raw device pointers with
 * caller-supplied dims, many of them in s32, so every operand is checked for
 * device, dtype, element count and aliasing before launch (as the f32 RecSys
 * ops in rt_cuda_recsys.h do). Products go through rt_rs_mul3 (-1 on overflow).
 * ------------------------------------------------------------------------- */

/* Live CUDA slot of dtype dt holding at least need elements; need < 0 (an overflowed product) never fits. */
static bool rt_rs2_slot(const RtSlot *s, RtDtype dt, int64_t need) {
    return s && s->is_cuda && s->dev_ptr && s->dtype == dt && need >= 0 && s->numel >= need;
}

/* True when no two of the n slots share a device buffer: a kernel that writes one operand while
 * other threads read or write an aliased one races on the GPU. */
static bool rt_rs2_distinct(RtSlot *const *slots, size_t n) {
    for (size_t i = 0; i < n; ++i) {
        for (size_t j = 0; j < i; ++j) {
            if (slots[i]->dev_ptr == slots[j]->dev_ptr) return false;
        }
    }
    return true;
}

/* Reports ERR_INVALID_ARG "<op>: <msg>" and returns false. */
static bool rt_rs2_fail(const char *op, const char *msg, char *errcode, char *errbuf, size_t errsz) {
    strcpy(errcode, "ERR_INVALID_ARG");
    snprintf(errbuf, errsz, "%s: %s", op, msg);
    return false;
}

/* Shared TBE_FWD / TBE_BWD_ADAGRAD (bf16/f16) layout checks. Launches use grid.y = T and the
 * kernels form bag ids in s32 (up to B * T + 63 with the launch rounding); they clamp bag
 * offsets to nnz_cap and skip indices outside their table or past total_rows, both returned
 * here for the launch. */
static bool rt_rs2_tbe_check(const char *op, RtDtype dt, RtSlot *tables, RtSlot *row_offs, RtSlot *indices,
                             RtSlot *offsets, RtSlot *out, int32_t B, int32_t T, int32_t D,
                             int32_t out_F, int32_t out_f_off, uint64_t *total_rows, int32_t *nnz_cap,
                             char *errcode, char *errbuf, size_t errsz) {
    if (B <= 0 || T <= 0 || T > 65535 || D <= 0 || D > 1024 || out_F <= 0 || out_f_off < 0 ||
        (int64_t)out_f_off + (int64_t)T > (int64_t)out_F || (int64_t)B * (int64_t)T > (int64_t)INT32_MAX - 64) {
        return rt_rs2_fail(op, "bad dims (need B > 0, 0 < T <= 65535, 0 < D <= 1024, "
                           "0 <= out_f_off, out_f_off + T <= out_F, B * T <= 2^31 - 65)", errcode, errbuf, errsz);
    }
    if (!rt_rs2_slot(tables, dt, D) || !rt_rs2_slot(row_offs, DT_I64, T) || !rt_rs2_slot(indices, DT_I32, 0) ||
        !rt_rs2_slot(offsets, DT_I32, (int64_t)B * T + 1) || !rt_rs2_slot(out, dt, rt_rs_mul3(B, out_F, D))) {
        return rt_rs2_fail(op, "operands must be CUDA slots of the expected dtypes and sizes", errcode, errbuf, errsz);
    }
    /* A partial trailing row means tables does not hold [rows, D] data (total_rows = numel / D would
     * silently drop it), so reject it as the f32 TBE does. */
    if (tables->numel % D) return rt_rs2_fail(op, "tables must hold whole rows (numel % D == 0)", errcode, errbuf, errsz);
    if (indices->numel > (int64_t)INT32_MAX) return rt_rs2_fail(op, "indices must have <= 2^31-1 elements", errcode, errbuf, errsz);
    *total_rows = (uint64_t)(tables->numel / D);
    *nnz_cap = (int32_t)indices->numel;
    return true;
}

static bool rt_recsys_v2_tbe_fwd(RtState *st, RtDtype expect_dt,
                                 RtSlot *tables, RtSlot *row_offs,
                                 RtSlot *indices, RtSlot *offsets, RtSlot *out,
                                 int32_t B, int32_t T, int32_t D, int32_t out_F,
                                 int32_t out_f_off, int32_t mode_mean,
                                 char *errcode, char *errbuf, size_t errsz) {
    if (!rt_cuda_ensure_recsys_v2_mod(st, errcode, errbuf, errsz)) return false;
    const char *op = expect_dt == DT_BF16 ? "TBE_FWD_BF16" : "TBE_FWD_F16";
    uint64_t total_rows = 0;
    int32_t nnz_cap = 0;
    if (!rt_rs2_tbe_check(op, expect_dt, tables, row_offs, indices, offsets, out, B, T, D, out_F, out_f_off,
                          &total_rows, &nnz_cap, errcode, errbuf, errsz)) {
        return false;
    }
    if (out == tables) return rt_rs2_fail(op, "out must not alias tables", errcode, errbuf, errsz);
    CUdeviceptr p0 = tables->dev_ptr, p1 = row_offs->dev_ptr, p2 = indices->dev_ptr,
                p3 = offsets->dev_ptr, p4 = out->dev_ptr;
    void *params[13] = { &p0, &p1, &p2, &p3, &p4, &B, &T, &D, &out_F, &out_f_off, &mode_mean,
                         &total_rows, &nnz_cap };
    bool use_vec = ((D & 7) == 0) && ((p0 & 15ULL) == 0ULL) && ((p4 & 15ULL) == 0ULL);
    CUresult r;
    if (use_vec) {
        unsigned int d_vecs = (unsigned int)(D >> 3);
        unsigned int bags_per_blk = (d_vecs < 128u) ? (128u / d_vecs) : 1u;
        if (bags_per_blk > 32u) bags_per_blk = 32u;
        if (bags_per_blk > (unsigned int)B) bags_per_blk = (unsigned int)B;
        unsigned int gx = ((unsigned int)B + bags_per_blk - 1u) / bags_per_blk;
        CUfunction fn = (expect_dt == DT_BF16) ? st->cu.fn_v2_tbe_fwd_bf16_vec : st->cu.fn_v2_tbe_fwd_f16_vec;
        r = st->cu.cuLaunchKernel(fn, gx, (unsigned int)T, 1u,
                                  d_vecs, bags_per_blk, 1u, 0, st->cu.stream, params, NULL);
    } else {
        CUfunction fn = (expect_dt == DT_BF16) ? st->cu.fn_v2_tbe_fwd_bf16_scalar : st->cu.fn_v2_tbe_fwd_f16_scalar;
        r = st->cu.cuLaunchKernel(fn, (unsigned int)B, (unsigned int)T, 1u,
                                  (unsigned int)D, 1u, 1u, 0, st->cu.stream, params, NULL);
    }
    if (r != CUDA_SUCCESS) {
        strcpy(errcode, "ERR_CUDA");
        snprintf(errbuf, errsz, "TBE_FWD_%s launch failed: %d", expect_dt == DT_BF16 ? "BF16" : "F16", r);
        return false;
    }
    st->cuda_launches++;
    return true;
}

static bool rt_recsys_v2_tbe_bwd_adagrad(RtState *st, RtDtype expect_dt,
                                         RtSlot *tables, RtSlot *row_acc,
                                         RtSlot *row_offs, RtSlot *indices, RtSlot *offsets,
                                         RtSlot *dout,
                                         RtSlot *ht_keys, RtSlot *ht_slots,
                                         RtSlot *active_rows, RtSlot *active_cnt,
                                         RtSlot *nnz_slot, RtSlot *active_grads,
                                         int32_t B, int32_t T, int32_t D,
                                         int32_t out_F, int32_t out_f_off, int32_t mode_mean,
                                         int32_t ht_cap, int32_t max_active,
                                         float lr, float eps,
                                         char *errcode, char *errbuf, size_t errsz) {
    if (!rt_cuda_ensure_recsys_v2_mod(st, errcode, errbuf, errsz)) return false;
    const char *op = expect_dt == DT_BF16 ? "TBE_BWD_ADAGRAD_BF16" : "TBE_BWD_ADAGRAD_F16";
    uint64_t total_rows = 0;
    int32_t nnz_cap = 0;
    if (!rt_rs2_tbe_check(op, expect_dt, tables, row_offs, indices, offsets, dout, B, T, D, out_F, out_f_off,
                          &total_rows, &nnz_cap, errcode, errbuf, errsz)) {
        return false;
    }
    /* Hash keys and active rows are s32 global row ids. */
    if (total_rows > (uint64_t)INT32_MAX) {
        return rt_rs2_fail(op, "total table rows must be <= 2^31-1", errcode, errbuf, errsz);
    }
    /* Unique active rows are bounded by min(nnz, total_rows). The open-addressing insert only
     * terminates while an empty bucket remains, and every active row needs an active_rows /
     * active_grads slot, so both capacities must cover that bound (else GPU hang / OOB write). */
    int64_t uniq = (int64_t)nnz_cap < (int64_t)total_rows ? (int64_t)nnz_cap : (int64_t)total_rows;
    if (ht_cap < 2 || (ht_cap & (ht_cap - 1)) != 0 || (int64_t)ht_cap <= uniq ||
        max_active <= 0 || (int64_t)max_active < uniq) {
        strcpy(errcode, "ERR_INVALID_ARG");
        snprintf(errbuf, errsz, "%s: need power-of-2 ht_cap > %lld and max_active >= %lld (min(nnz, total_rows))",
                 op, (long long)uniq, (long long)uniq);
        return false;
    }
    if (!(lr >= 0.0f) || !(eps > 0.0f) || !isfinite(lr) || !isfinite(eps))
        return rt_rs2_fail(op, "need finite lr >= 0 and eps > 0", errcode, errbuf, errsz);
    if (!rt_rs2_slot(row_acc, DT_F32, (int64_t)total_rows) ||
        !rt_rs2_slot(ht_keys, DT_I32, ht_cap) || !rt_rs2_slot(ht_slots, DT_I32, ht_cap) ||
        !rt_rs2_slot(active_rows, DT_I32, max_active) || !rt_rs2_slot(active_cnt, DT_I32, 1) ||
        !rt_rs2_slot(nnz_slot, DT_I32, nnz_cap) ||
        !rt_rs2_slot(active_grads, DT_F32, rt_rs_mul3(max_active, D, 1))) {
        return rt_rs2_fail(op, "row_acc/active_grads must be f32 and ht_keys/ht_slots/active_rows/active_cnt/nnz_slot "
                           "i32 CUDA slots holding >= total_rows, max_active*D, ht_cap, ht_cap, max_active, 1 and nnz "
                           "elements", errcode, errbuf, errsz);
    }
    RtSlot *slots[12] = { tables, row_acc, row_offs, indices, offsets, dout, ht_keys, ht_slots,
                          active_rows, active_cnt, nnz_slot, active_grads };
    if (!rt_rs2_distinct(slots, 12)) return rt_rs2_fail(op, "operands must be 12 distinct slots", errcode, errbuf, errsz);
    int32_t mask = ht_cap - 1;
    CUdeviceptr pt = tables->dev_ptr, pa = row_acc->dev_ptr, pro = row_offs->dev_ptr,
                pi = indices->dev_ptr, po = offsets->dev_ptr, pdo = dout->dev_ptr,
                phk = ht_keys->dev_ptr, phs = ht_slots->dev_ptr, par = active_rows->dev_ptr,
                pac = active_cnt->dev_ptr, pns = nnz_slot->dev_ptr, pag = active_grads->dev_ptr;
    CUresult r;
    /* 1. Clear hash table + active_cnt */
    {
        void *p[4] = { &phk, &phs, &pac, &ht_cap };
        unsigned int gx = (unsigned int)((ht_cap + 255) / 256);
        r = st->cu.cuLaunchKernel(st->cu.fn_v2_tbe_ht_clear, gx, 1u, 1u, 256u, 1u, 1u, 0, st->cu.stream, p, NULL);
        if (r != CUDA_SUCCESS) goto fail;
        st->cuda_launches++;
    }
    /* 2. Pass 1: Warp-parallel CAS-insert unique active global rows (16 threads/bag x 8 bags/blk);
     * invalid indices are skipped and the probe count and active slots are capped on device. */
    {
        void *p[13] = { &pro, &pi, &po, &phk, &phs, &par, &pac, &B, &T, &mask, &total_rows, &nnz_cap, &max_active };
        unsigned int gx = (unsigned int)(((int64_t)B * (int64_t)T + 7) / 8);
        r = st->cu.cuLaunchKernel(st->cu.fn_v2_tbe_dedup_insert, gx, 1u, 1u, 16u, 8u, 1u, 0, st->cu.stream, p, NULL);
        if (r != CUDA_SUCCESS) goto fail;
        st->cuda_launches++;
    }
    /* 3. Pass 2: Warp-parallel lookup nnz_slot[k] (16 threads/bag x 8 bags/blk; -1 = invalid index) */
    {
        void *p[11] = { &pro, &pi, &po, &phk, &phs, &pns, &B, &T, &mask, &total_rows, &nnz_cap };
        unsigned int gx = (unsigned int)(((int64_t)B * (int64_t)T + 7) / 8);
        r = st->cu.cuLaunchKernel(st->cu.fn_v2_tbe_dedup_lookup, gx, 1u, 1u, 16u, 8u, 1u, 0, st->cu.stream, p, NULL);
        if (r != CUDA_SUCCESS) goto fail;
        st->cuda_launches++;
    }
    /* 4. Zero active_grads[0..active_cnt * D) (128-bit v4.f32 flat path when D%4==0) */
    {
        void *p[3] = { &pag, &pac, &D };
        if ((D & 3) == 0 && (pag & 15ULL) == 0ULL) {
            uint64_t total_v4 = (uint64_t)max_active * (uint64_t)(D >> 2);
            unsigned int gx = (unsigned int)((total_v4 + 255ULL) / 256ULL);
            r = st->cu.cuLaunchKernel(st->cu.fn_v2_tbe_zero_grads_v4, gx, 1u, 1u,
                                      256u, 1u, 1u, 0, st->cu.stream, p, NULL);
        } else {
            unsigned int bx = (D < 256) ? (unsigned int)D : 256u;
            r = st->cu.cuLaunchKernel(st->cu.fn_v2_tbe_zero_grads, (unsigned int)max_active, 1u, 1u,
                                      bx, 1u, 1u, 0, st->cu.stream, p, NULL);
        }
        if (r != CUDA_SUCCESS) goto fail;
        st->cuda_launches++;
    }
    /* 5. Accumulate bf16/f16 bag grads into f32 active_grads */
    {
        void *p[11] = { &pdo, &po, &pns, &pag, &B, &T, &D, &out_F, &out_f_off, &mode_mean, &nnz_cap };
        CUfunction fn = (expect_dt == DT_BF16) ? st->cu.fn_v2_tbe_bwd_accum_bf16 : st->cu.fn_v2_tbe_bwd_accum_f16;
        r = st->cu.cuLaunchKernel(fn, (unsigned int)B, (unsigned int)T, 1u,
                                  (unsigned int)D, 1u, 1u, 0, st->cu.stream, p, NULL);
        if (r != CUDA_SUCCESS) goto fail;
        st->cuda_launches++;
    }
    /* 6. Sparse active-row-only RowWiseAdagrad update (128-bit warp-shuffle fast path for D in {64,128,256}) */
    {
        void *p[8] = { &pt, &pa, &par, &pag, &pac, &D, &lr, &eps };
        if (expect_dt == DT_BF16 && (D == 64 || D == 128 || D == 256) &&
            (pt & 15ULL) == 0ULL && (pag & 15ULL) == 0ULL) {
            unsigned int d_vecs = (unsigned int)(D >> 3); /* 8, 16, or 32 */
            unsigned int rows_per_blk = 128u / d_vecs;    /* 16, 8, or 4 -> always 128 threads = 4 full warps */
            unsigned int gx = ((unsigned int)max_active + rows_per_blk - 1u) / rows_per_blk;
            r = st->cu.cuLaunchKernel(st->cu.fn_v2_tbe_adagrad_bf16_vec, gx, 1u, 1u,
                                      d_vecs, rows_per_blk, 1u, 0, st->cu.stream, p, NULL);
        } else {
            unsigned int bx = 32u;
            unsigned int d_cap = (D < 256) ? (unsigned int)D : 256u;
            while (bx < d_cap && bx < 256u) bx <<= 1u;
            CUfunction fn = (expect_dt == DT_BF16) ? st->cu.fn_v2_tbe_adagrad_bf16 : st->cu.fn_v2_tbe_adagrad_f16;
            r = st->cu.cuLaunchKernel(fn, (unsigned int)max_active, 1u, 1u,
                                      bx, 1u, 1u, 0, st->cu.stream, p, NULL);
        }
        if (r != CUDA_SUCCESS) goto fail;
        st->cuda_launches++;
    }
    return true;
fail:
    strcpy(errcode, "ERR_CUDA");
    snprintf(errbuf, errsz, "TBE_BWD_ADAGRAD_%s launch failed: %d", expect_dt == DT_BF16 ? "BF16" : "F16", r);
    return false;
}

static bool rt_recsys_v2_interact_fwd_bf16(RtState *st, RtSlot *all_f, RtSlot *pair_i, RtSlot *pair_j, RtSlot *out,
                                           int32_t B, int32_t F, int32_t D, int32_t P,
                                           char *errcode, char *errbuf, size_t errsz) {
    if (!rt_cuda_ensure_recsys_v2_mod(st, errcode, errbuf, errsz)) return false;
    const char *op = "DLRM_INTERACT_FWD_BF16";
    /* The kernel forms F*D and D+P in s32 and strides its output index past D+P by up to 256. */
    if (B <= 0 || F <= 0 || D <= 0 || P < 0 || (int64_t)F * D > INT32_MAX || (int64_t)D + P > (int64_t)INT32_MAX - 256) {
        return rt_rs2_fail(op, "bad dims (need B, F, D > 0, P >= 0, F*D <= 2^31-1 and D+P <= 2^31-257)",
                           errcode, errbuf, errsz);
    }
    if (!rt_rs2_slot(all_f, DT_BF16, rt_rs_mul3(B, F, D)) || !rt_rs2_slot(pair_i, DT_I32, P) ||
        !rt_rs2_slot(pair_j, DT_I32, P) || !rt_rs2_slot(out, DT_BF16, rt_rs_mul3(B, (int64_t)D + P, 1))) {
        return rt_rs2_fail(op, "operands must be CUDA slots of the expected dtypes and sizes", errcode, errbuf, errsz);
    }
    if (out == all_f) return rt_rs2_fail(op, "out must not alias all_f", errcode, errbuf, errsz);
    CUdeviceptr p0 = all_f->dev_ptr, p1 = pair_i->dev_ptr, p2 = pair_j->dev_ptr, p3 = out->dev_ptr;
    void *params[8] = { &p0, &p1, &p2, &p3, &B, &F, &D, &P };
    CUresult r = st->cu.cuLaunchKernel(st->cu.fn_v2_interact_fwd_bf16, (unsigned int)B, 1u, 1u,
                                       256u, 1u, 1u, 0, st->cu.stream, params, NULL);
    if (r != CUDA_SUCCESS) { strcpy(errcode, "ERR_CUDA"); snprintf(errbuf, errsz, "DLRM_INTERACT_FWD_BF16 failed: %d", r); return false; }
    st->cuda_launches++;
    return true;
}

static bool rt_recsys_v2_interact_bwd_bf16(RtState *st, RtSlot *all_f, RtSlot *dout, RtSlot *d_all_f,
                                           int32_t B, int32_t F, int32_t D, int32_t P,
                                           char *errcode, char *errbuf, size_t errsz) {
    if (!rt_cuda_ensure_recsys_v2_mod(st, errcode, errbuf, errsz)) return false;
    const char *op = "DLRM_INTERACT_BWD_BF16";
    /* Both kernels read dout at the canonical upper-triangular pair index of every (i, j), i < j,
     * computed in s32 (i * (i + 1) needs F <= 46340), so P must cover all F*(F-1)/2 pairs. */
    if (B <= 0 || F <= 0 || F > 46340 || D <= 0 || D > 1024 || P < 0 ||
        (int64_t)P < (int64_t)F * (F - 1) / 2 || (int64_t)F * D > INT32_MAX || (int64_t)D + P > INT32_MAX) {
        return rt_rs2_fail(op, "bad dims (need B > 0, 0 < F <= 46340, 0 < D <= 1024, P >= F*(F-1)/2, "
                           "F*D and D+P <= 2^31-1)", errcode, errbuf, errsz);
    }
    if (!rt_rs2_slot(all_f, DT_BF16, rt_rs_mul3(B, F, D)) || !rt_rs2_slot(d_all_f, DT_BF16, rt_rs_mul3(B, F, D)) ||
        !rt_rs2_slot(dout, DT_BF16, rt_rs_mul3(B, (int64_t)D + P, 1))) {
        return rt_rs2_fail(op, "operands must be bf16 CUDA slots of the expected sizes", errcode, errbuf, errsz);
    }
    if (d_all_f == all_f || d_all_f == dout) {
        return rt_rs2_fail(op, "d_all_f must not alias all_f or dout", errcode, errbuf, errsz);
    }
    CUdeviceptr p0 = all_f->dev_ptr, p1 = dout->dev_ptr, p2 = d_all_f->dev_ptr;
    void *params[7] = { &p0, &p1, &p2, &B, &F, &D, &P };
    CUresult r;
    if ((int64_t)F * (int64_t)D <= 4096 && (int64_t)D + (int64_t)P <= 1024) {
        r = st->cu.cuLaunchKernel(st->cu.fn_v2_interact_bwd_bf16_smem, (unsigned int)B, 1u, 1u,
                                  256u, 1u, 1u, 0, st->cu.stream, params, NULL);
    } else {
        r = st->cu.cuLaunchKernel(st->cu.fn_v2_interact_bwd_bf16, (unsigned int)B, (unsigned int)F, 1u,
                                  (unsigned int)D, 1u, 1u, 0, st->cu.stream, params, NULL);
    }
    if (r != CUDA_SUCCESS) { strcpy(errcode, "ERR_CUDA"); snprintf(errbuf, errsz, "DLRM_INTERACT_BWD_BF16 failed: %d", r); return false; }
    st->cuda_launches++;
    return true;
}

static bool rt_recsys_v2_bias_relu_fwd_bf16(RtState *st, RtSlot *x, RtSlot *bias, RtSlot *out,
                                            int32_t B, int32_t C, int32_t do_relu,
                                            char *errcode, char *errbuf, size_t errsz) {
    if (!rt_cuda_ensure_recsys_v2_mod(st, errcode, errbuf, errsz)) return false;
    const char *op = "BIAS_RELU_BF16";
    /* The kernel's flat thread index and B*C are s32 (with up to 255 threads past the end). */
    if (B <= 0 || C <= 0 || (int64_t)B * C > (int64_t)INT32_MAX - 255) {
        return rt_rs2_fail(op, "bad dims (need B, C > 0 and B*C <= 2^31-256)", errcode, errbuf, errsz);
    }
    if (!rt_rs2_slot(x, DT_BF16, (int64_t)B * C) || !rt_rs2_slot(out, DT_BF16, (int64_t)B * C) ||
        !(rt_rs2_slot(bias, DT_BF16, C) || rt_rs2_slot(bias, DT_F32, C))) {
        return rt_rs2_fail(op, "operands must be CUDA slots of the expected dtypes and sizes", errcode, errbuf, errsz);
    }
    /* Thread b * C + c reads bias[c] while thread c writes out[c]; with B == 1 each thread reads and
     * writes only its own element, so an in-place out == bias is safe (as in the f32 BIAS_RELU_FWD). */
    if (B > 1 && out == bias) return rt_rs2_fail(op, "out must not alias bias when B > 1", errcode, errbuf, errsz);
    int32_t bias_f32 = (bias->dtype == DT_F32) ? 1 : 0;
    CUdeviceptr p0 = x->dev_ptr, p1 = bias->dev_ptr, p2 = out->dev_ptr;
    void *params[7] = { &p0, &p1, &p2, &B, &C, &do_relu, &bias_f32 };
    uint64_t total = (uint64_t)B * (uint64_t)C;
    unsigned int gx = (unsigned int)((total + 255ULL) / 256ULL);
    CUresult r = st->cu.cuLaunchKernel(st->cu.fn_v2_bias_relu_fwd_bf16, gx, 1u, 1u, 256u, 1u, 1u, 0, st->cu.stream, params, NULL);
    if (r != CUDA_SUCCESS) { strcpy(errcode, "ERR_CUDA"); snprintf(errbuf, errsz, "BIAS_RELU_BF16 failed: %d", r); return false; }
    st->cuda_launches++;
    return true;
}

static bool rt_recsys_v2_relu_bias_bwd_bf16(RtState *st, RtSlot *y, RtSlot *dy, RtSlot *dx, RtSlot *dbias,
                                            int32_t B, int32_t C, int32_t do_relu,
                                            char *errcode, char *errbuf, size_t errsz) {
    if (!rt_cuda_ensure_recsys_v2_mod(st, errcode, errbuf, errsz)) return false;
    const char *op = "RELU_BIAS_BWD_BF16";
    /* The kernel walks rows b += 128 (up to B + 127) and indexes b * C + c in s32. */
    if (B <= 0 || C <= 0 || B > INT32_MAX - 128 || (int64_t)B * C > INT32_MAX) {
        return rt_rs2_fail(op, "bad dims (need 0 < B <= 2^31-129, C > 0, B*C <= 2^31-1)", errcode, errbuf, errsz);
    }
    if (!rt_rs2_slot(y, DT_BF16, (int64_t)B * C) || !rt_rs2_slot(dy, DT_BF16, (int64_t)B * C) ||
        !rt_rs2_slot(dx, DT_BF16, (int64_t)B * C) ||
        !(rt_rs2_slot(dbias, DT_BF16, C) || rt_rs2_slot(dbias, DT_F32, C))) {
        return rt_rs2_fail(op, "operands must be CUDA slots of the expected dtypes and sizes", errcode, errbuf, errsz);
    }
    if (dbias == y || dbias == dy || dbias == dx) {
        return rt_rs2_fail(op, "dbias must not alias y, dy or dx", errcode, errbuf, errsz);
    }
    int32_t dbias_f32 = (dbias->dtype == DT_F32) ? 1 : 0;
    CUdeviceptr p0 = y->dev_ptr, p1 = dy->dev_ptr, p2 = dx->dev_ptr, p3 = dbias->dev_ptr;
    void *params[8] = { &p0, &p1, &p2, &p3, &B, &C, &do_relu, &dbias_f32 };
    CUresult r = st->cu.cuLaunchKernel(st->cu.fn_v2_relu_bias_bwd_bf16, (unsigned int)C, 1u, 1u,
                                       128u, 1u, 1u, 0, st->cu.stream, params, NULL);
    if (r != CUDA_SUCCESS) { strcpy(errcode, "ERR_CUDA"); snprintf(errbuf, errsz, "RELU_BIAS_BWD_BF16 failed: %d", r); return false; }
    st->cuda_launches++;
    return true;
}

static bool rt_recsys_v2_gemm_into_bf16(RtState *st, RtSlot *A, RtSlot *B, RtSlot *C,
                                        int64_t M, int64_t N, int64_t K, bool ta, bool tb,
                                        char *errcode, char *errbuf, size_t errsz) {
    if (!st || !st->is_cuda || !st->cu.loaded || !st->cublas.loaded || !st->cublas.cublasGemmEx) {
        strcpy(errcode, "ERR_NO_CUDA"); snprintf(errbuf, errsz, "cublasGemmEx not available"); return false;
    }
    if (!A || !B || !C || !A->is_cuda || !B->is_cuda || !C->is_cuda ||
        A->dtype != B->dtype || (A->dtype != DT_BF16 && A->dtype != DT_F16) ||
        (C->dtype != A->dtype && C->dtype != DT_F32)) {
        strcpy(errcode, "ERR_INVALID_ARG");
        snprintf(errbuf, errsz, "GEMM_INTO_BF16 requires bf16/f16 A,B and matching or f32 C");
        return false;
    }
    if (C == A || C == B) {
        strcpy(errcode, "ERR_INVALID_ARG"); snprintf(errbuf, errsz, "GEMM_INTO_BF16 output C must not alias A or B"); return false;
    }
    if (M < 0 || N < 0 || K < 0 || M > INT_MAX || N > INT_MAX || K > INT_MAX) {
        strcpy(errcode, "ERR_INVALID_ARG"); snprintf(errbuf, errsz, "GEMM_INTO_BF16 dims out of range"); return false;
    }
    int64_t mk = 0, kn = 0, mn = 0;
    if (__builtin_mul_overflow(M, K, &mk) || __builtin_mul_overflow(K, N, &kn) ||
        __builtin_mul_overflow(M, N, &mn) || A->numel < mk || B->numel < kn || C->numel < mn) {
        strcpy(errcode, "ERR_INVALID_ARG"); snprintf(errbuf, errsz, "GEMM_INTO_BF16 buffer mismatch"); return false;
    }
    if (M == 0 || N == 0) return true;
    if (K == 0) {
        size_t zero_bytes = (size_t)mn * rt_dtype_size(C->dtype);
        if (!rt_cublas_zero_slot(st, C, zero_bytes, errbuf, errsz)) { strcpy(errcode, "ERR_CUDA"); return false; }
        return true;
    }
    cublasOperation_t opB = tb ? CUBLAS_OP_T : CUBLAS_OP_N;
    cublasOperation_t opA = ta ? CUBLAS_OP_T : CUBLAS_OP_N;
    int m = (int)N, n = (int)M, k = (int)K;
    int ldb = (int)(tb ? K : N);
    int lda = (int)(ta ? M : K);
    int ldc = (int)N;
    cudaDataType_t dt_ab = (A->dtype == DT_BF16) ? CUDA_R_16BF : CUDA_R_16F;
    cudaDataType_t dt_c = (C->dtype == DT_F32) ? CUDA_R_32F : dt_ab;
    float alpha = 1.0f, beta = 0.0f;
    /* Enable Tensor Core math mode for bf16/f16 GemmEx, then restore pedantic IEEE mode for f32 Sgemm */
    if (st->cublas.cublasSetMathMode) {
        (void)st->cublas.cublasSetMathMode(st->cublas.handle, CUBLAS_DEFAULT_MATH);
    }
    cublasStatus_t status = st->cublas.cublasGemmEx(
        st->cublas.handle, opB, opA, m, n, k,
        &alpha,
        (const void *)(uintptr_t)B->dev_ptr, dt_ab, ldb,
        (const void *)(uintptr_t)A->dev_ptr, dt_ab, lda,
        &beta,
        (void *)(uintptr_t)C->dev_ptr, dt_c, ldc,
        CUBLAS_COMPUTE_32F,
        CUBLAS_GEMM_DEFAULT_TENSOR_OP);
    if (st->cublas.cublasSetMathMode) {
        (void)st->cublas.cublasSetMathMode(st->cublas.handle, CUBLAS_PEDANTIC_MATH);
    }
    if (status != CUBLAS_STATUS_SUCCESS) {
        strcpy(errcode, "ERR_CUDA");
        snprintf(errbuf, errsz, "GEMM_INTO_BF16 cublasGemmEx failed: status=%d", status);
        return false;
    }
    st->cublas_calls++;
    return true;
}

static bool rt_recsys_v2_bce_fwd_bwd_bf16(RtState *st, RtSlot *logits, RtSlot *labels,
                                          RtSlot *dlogits, RtSlot *loss_out,
                                          int32_t B, float pos_weight,
                                          char *errcode, char *errbuf, size_t errsz) {
    if (!rt_cuda_ensure_recsys_v2_mod(st, errcode, errbuf, errsz)) return false;
    const char *op = "BCE_FWD_BWD_BF16";
    /* The kernel's flat thread index is s32 (with up to 255 threads past B); pos_weight scales the
     * positive-label terms and must be finite and >= 0 (as in the f32 BCE_FWD_BWD). */
    if (B <= 0 || B > INT32_MAX - 255) return rt_rs2_fail(op, "need 0 < B <= 2^31-256", errcode, errbuf, errsz);
    if (!(pos_weight >= 0.0f) || !isfinite(pos_weight)) {
        return rt_rs2_fail(op, "pos_weight must be finite and >= 0", errcode, errbuf, errsz);
    }
    if (!rt_rs2_slot(logits, DT_BF16, B) || !rt_rs2_slot(labels, DT_F32, B) ||
        !rt_rs2_slot(dlogits, DT_BF16, B) || !rt_rs2_slot(loss_out, DT_F32, 1)) {
        return rt_rs2_fail(op, "operands must be CUDA slots of the expected dtypes and sizes", errcode, errbuf, errsz);
    }
    if (loss_out == labels) return rt_rs2_fail(op, "loss_out must not alias labels", errcode, errbuf, errsz);
    if (st->cu.cuMemsetD32Async(loss_out->dev_ptr, 0, 1, st->cu.stream) != CUDA_SUCCESS) {
        strcpy(errcode, "ERR_CUDA"); snprintf(errbuf, errsz, "BCE_FWD_BWD_BF16 zero loss failed"); return false;
    }
    CUdeviceptr p0 = logits->dev_ptr, p1 = labels->dev_ptr, p2 = dlogits->dev_ptr, p3 = loss_out->dev_ptr;
    void *params[6] = { &p0, &p1, &p2, &p3, &B, &pos_weight };
    unsigned int gx = (unsigned int)(((int64_t)B + 255) / 256);
    CUresult r = st->cu.cuLaunchKernel(st->cu.fn_v2_bce_fwd_bwd_bf16, gx, 1u, 1u, 256u, 1u, 1u, 0, st->cu.stream, params, NULL);
    if (r != CUDA_SUCCESS) { strcpy(errcode, "ERR_CUDA"); snprintf(errbuf, errsz, "BCE_FWD_BWD_BF16 failed: %d", r); return false; }
    st->cuda_launches++;
    return true;
}

static bool rt_recsys_v2_adam_step_bf16(RtState *st, RtSlot *param_f32, RtSlot *param_bf16,
                                        RtSlot *grad, RtSlot *m, RtSlot *v, RtSlot *step_buf,
                                        float lr, float beta1, float beta2,
                                        float eps, float wd, int32_t coupled,
                                        char *errcode, char *errbuf, size_t errsz) {
    if (!rt_cuda_ensure_recsys_v2_mod(st, errcode, errbuf, errsz)) return false;
    if (!param_f32 || !param_bf16 || !grad || !m || !v || !step_buf ||
        !param_f32->is_cuda || !param_bf16->is_cuda || !grad->is_cuda ||
        !m->is_cuda || !v->is_cuda || !step_buf->is_cuda ||
        param_f32->dtype != DT_F32 || param_bf16->dtype != DT_BF16 ||
        (grad->dtype != DT_BF16 && grad->dtype != DT_F32) ||
        m->dtype != DT_F32 || v->dtype != DT_F32 || step_buf->dtype != DT_F32 ||
        param_f32->numel != param_bf16->numel || param_f32->numel != grad->numel ||
        param_f32->numel != m->numel || param_f32->numel != v->numel || step_buf->numel < 4) {
        strcpy(errcode, "ERR_INVALID_ARG"); snprintf(errbuf, errsz, "bad ADAM_STEP_BF16 args"); return false;
    }
    RtSlot *slots[6] = { param_f32, param_bf16, grad, m, v, step_buf };
    if (!rt_rs2_distinct(slots, 6)) {
        strcpy(errcode, "ERR_INVALID_ARG"); snprintf(errbuf, errsz, "ADAM_STEP_BF16 slots must be distinct"); return false;
    }
    /* As the f32 ADAM_STEP: lr, wd >= 0, eps > 0 and 0 <= beta1, beta2 < 1, all finite (a negative lr or
     * wd ascends the loss, eps <= 0 can divide by zero, and beta >= 1 stalls or flips the moments). */
    if (!(lr >= 0.0f) || !(eps > 0.0f) || !(wd >= 0.0f) || !isfinite(lr) || !isfinite(eps) || !isfinite(wd) ||
        !(beta1 >= 0.0f && beta1 < 1.0f && beta2 >= 0.0f && beta2 < 1.0f)) {
        return rt_rs2_fail("ADAM_STEP_BF16", "need finite lr >= 0, eps > 0, wd >= 0 and 0 <= beta1, beta2 < 1",
                           errcode, errbuf, errsz);
    }
    if (param_f32->numel == 0) return true;
    uint64_t n = (uint64_t)param_f32->numel;
    int32_t grad_f32 = (grad->dtype == DT_F32) ? 1 : 0;
    CUdeviceptr p0 = param_f32->dev_ptr, p1 = param_bf16->dev_ptr, p2 = grad->dev_ptr,
                p3 = m->dev_ptr, p4 = v->dev_ptr, p5 = step_buf->dev_ptr;
    void *params[14] = { &p0, &p1, &p2, &p3, &p4, &p5, &n, &lr, &beta1, &beta2, &eps, &wd, &coupled, &grad_f32 };
    /* The kernel walks a 64-bit grid-stride element index, so the grid is capped. */
    unsigned int gx = rt_cuda_grid_1d_capped(n, 256u);
    CUresult r = st->cu.cuLaunchKernel(st->cu.fn_v2_adam_step_bf16, gx, 1u, 1u, 256u, 1u, 1u, 0, st->cu.stream, params, NULL);
    if (r != CUDA_SUCCESS) { strcpy(errcode, "ERR_CUDA"); snprintf(errbuf, errsz, "ADAM_STEP_BF16 failed: %d", r); return false; }
    st->cuda_launches++;
    return true;
}

static int rt_cuda_recsys_v2_try_dispatch(RtState *st, const char *verb, char **toks, int ntoks,
                                          char *payload, size_t payload_sz,
                                          char *errcode, char *errbuf, size_t errsz) {
    (void)payload_sz;
    payload[0] = '\0';
    if (strcmp(verb, "TBE_FWD_BF16") == 0 || strcmp(verb, "TBE_FWD_F16") == 0) {
        int B = 0, T = 0, D = 0, out_F = 0, out_f_off = 0, mode_mean = 0;
        if (ntoks != 14 ||
            !rt_parse_int(toks[8], &B) || !rt_parse_int(toks[9], &T) || !rt_parse_int(toks[10], &D) ||
            !rt_parse_int(toks[11], &out_F) || !rt_parse_int(toks[12], &out_f_off) || !rt_parse_int(toks[13], &mode_mean)) {
            strcpy(errcode, "ERR_PARSE"); snprintf(errbuf, errsz, "%s expects 11 args", verb); return -1;
        }
        RtDtype dt = (strcmp(verb, "TBE_FWD_BF16") == 0) ? DT_BF16 : DT_F16;
        return rt_recsys_v2_tbe_fwd(st, dt, rt_ext_slot(st, toks[3]), rt_ext_slot(st, toks[4]),
                                    rt_ext_slot(st, toks[5]), rt_ext_slot(st, toks[6]), rt_ext_slot(st, toks[7]),
                                    B, T, D, out_F, out_f_off, mode_mean, errcode, errbuf, errsz) ? 1 : -1;
    }
    if (strcmp(verb, "TBE_BWD_ADAGRAD_BF16") == 0 || strcmp(verb, "TBE_BWD_ADAGRAD_F16") == 0) {
        int B = 0, T = 0, D = 0, out_F = 0, out_f_off = 0, mode_mean = 0, ht_cap = 0, max_active = 0;
        float lr = 0.0f, eps = 0.0f;
        if (ntoks != 25 ||
            !rt_parse_int(toks[15], &B) || !rt_parse_int(toks[16], &T) || !rt_parse_int(toks[17], &D) ||
            !rt_parse_int(toks[18], &out_F) || !rt_parse_int(toks[19], &out_f_off) || !rt_parse_int(toks[20], &mode_mean) ||
            !rt_parse_int(toks[21], &ht_cap) || !rt_parse_int(toks[22], &max_active) ||
            !rt_ext_parse_f32(toks[23], &lr) || !rt_ext_parse_f32(toks[24], &eps)) {
            strcpy(errcode, "ERR_PARSE"); snprintf(errbuf, errsz, "%s expects 22 args", verb); return -1;
        }
        RtDtype dt = (strcmp(verb, "TBE_BWD_ADAGRAD_BF16") == 0) ? DT_BF16 : DT_F16;
        return rt_recsys_v2_tbe_bwd_adagrad(st, dt,
            rt_ext_slot(st, toks[3]),  rt_ext_slot(st, toks[4]),  rt_ext_slot(st, toks[5]),
            rt_ext_slot(st, toks[6]),  rt_ext_slot(st, toks[7]),  rt_ext_slot(st, toks[8]),
            rt_ext_slot(st, toks[9]),  rt_ext_slot(st, toks[10]), rt_ext_slot(st, toks[11]),
            rt_ext_slot(st, toks[12]), rt_ext_slot(st, toks[13]), rt_ext_slot(st, toks[14]),
            B, T, D, out_F, out_f_off, mode_mean, ht_cap, max_active, lr, eps,
            errcode, errbuf, errsz) ? 1 : -1;
    }
    if (strcmp(verb, "DLRM_INTERACT_FWD_BF16") == 0) {
        int B = 0, F = 0, D = 0, P = 0;
        if (ntoks != 11 || !rt_parse_int(toks[7], &B) || !rt_parse_int(toks[8], &F) ||
            !rt_parse_int(toks[9], &D) || !rt_parse_int(toks[10], &P)) {
            strcpy(errcode, "ERR_PARSE"); return -1;
        }
        return rt_recsys_v2_interact_fwd_bf16(st, rt_ext_slot(st, toks[3]), rt_ext_slot(st, toks[4]),
                                              rt_ext_slot(st, toks[5]), rt_ext_slot(st, toks[6]),
                                              B, F, D, P, errcode, errbuf, errsz) ? 1 : -1;
    }
    if (strcmp(verb, "DLRM_INTERACT_BWD_BF16") == 0) {
        int B = 0, F = 0, D = 0, P = 0;
        if (ntoks != 10 || !rt_parse_int(toks[6], &B) || !rt_parse_int(toks[7], &F) ||
            !rt_parse_int(toks[8], &D) || !rt_parse_int(toks[9], &P)) {
            strcpy(errcode, "ERR_PARSE"); return -1;
        }
        return rt_recsys_v2_interact_bwd_bf16(st, rt_ext_slot(st, toks[3]), rt_ext_slot(st, toks[4]),
                                              rt_ext_slot(st, toks[5]), B, F, D, P, errcode, errbuf, errsz) ? 1 : -1;
    }
    if (strcmp(verb, "BIAS_RELU_BF16") == 0 || strcmp(verb, "BIAS_RELU_FWD_BF16") == 0) {
        int B = 0, C = 0, do_relu = 1;
        if (ntoks != 9 || !rt_parse_int(toks[6], &B) || !rt_parse_int(toks[7], &C) || !rt_parse_int(toks[8], &do_relu)) {
            strcpy(errcode, "ERR_PARSE"); return -1;
        }
        return rt_recsys_v2_bias_relu_fwd_bf16(st, rt_ext_slot(st, toks[3]), rt_ext_slot(st, toks[4]),
                                               rt_ext_slot(st, toks[5]), B, C, do_relu, errcode, errbuf, errsz) ? 1 : -1;
    }
    if (strcmp(verb, "RELU_BIAS_BWD_BF16") == 0) {
        int B = 0, C = 0, do_relu = 1;
        if (ntoks != 10 || !rt_parse_int(toks[7], &B) || !rt_parse_int(toks[8], &C) || !rt_parse_int(toks[9], &do_relu)) {
            strcpy(errcode, "ERR_PARSE"); return -1;
        }
        return rt_recsys_v2_relu_bias_bwd_bf16(st, rt_ext_slot(st, toks[3]), rt_ext_slot(st, toks[4]),
                                               rt_ext_slot(st, toks[5]), rt_ext_slot(st, toks[6]),
                                               B, C, do_relu, errcode, errbuf, errsz) ? 1 : -1;
    }
    if (strcmp(verb, "GEMM_INTO_BF16") == 0) {
        int64_t M = 0, N = 0, K = 0, ta = 0, tb = 0;
        if (ntoks != 11 ||
            !rt_parse_i64(toks[6], &M) || !rt_parse_i64(toks[7], &N) || !rt_parse_i64(toks[8], &K) ||
            !rt_parse_i64(toks[9], &ta) || !rt_parse_i64(toks[10], &tb)) {
            strcpy(errcode, "ERR_PARSE"); snprintf(errbuf, errsz, "GEMM_INTO_BF16 expects A B C M N K ta tb"); return -1;
        }
        return rt_recsys_v2_gemm_into_bf16(st, rt_ext_slot(st, toks[3]), rt_ext_slot(st, toks[4]),
                                           rt_ext_slot(st, toks[5]), M, N, K, ta != 0, tb != 0,
                                           errcode, errbuf, errsz) ? 1 : -1;
    }
    if (strcmp(verb, "BCE_FWD_BWD_BF16") == 0) {
        int B = 0; float pw = 1.0f;
        if (ntoks != 9 || !rt_parse_int(toks[7], &B) || !rt_ext_parse_f32(toks[8], &pw)) {
            strcpy(errcode, "ERR_PARSE"); return -1;
        }
        return rt_recsys_v2_bce_fwd_bwd_bf16(st, rt_ext_slot(st, toks[3]), rt_ext_slot(st, toks[4]),
                                             rt_ext_slot(st, toks[5]), rt_ext_slot(st, toks[6]),
                                             B, pw, errcode, errbuf, errsz) ? 1 : -1;
    }
    if (strcmp(verb, "ADAM_STEP_BF16") == 0) {
        float lr = 0.0f, b1 = 0.0f, b2 = 0.0f, eps = 0.0f, wd = 0.0f;
        int coupled = 0;
        if (ntoks != 15 ||
            !rt_ext_parse_f32(toks[9], &lr) || !rt_ext_parse_f32(toks[10], &b1) ||
            !rt_ext_parse_f32(toks[11], &b2) || !rt_ext_parse_f32(toks[12], &eps) ||
            !rt_ext_parse_f32(toks[13], &wd) || !rt_parse_int(toks[14], &coupled)) {
            strcpy(errcode, "ERR_PARSE"); return -1;
        }
        return rt_recsys_v2_adam_step_bf16(st, rt_ext_slot(st, toks[3]), rt_ext_slot(st, toks[4]),
                                           rt_ext_slot(st, toks[5]), rt_ext_slot(st, toks[6]),
                                           rt_ext_slot(st, toks[7]), rt_ext_slot(st, toks[8]),
                                           lr, b1, b2, eps, wd, coupled,
                                           errcode, errbuf, errsz) ? 1 : -1;
    }
    if (strcmp(verb, "COPY_2D_TO_3D_BF16") == 0 || strcmp(verb, "COPY_3D_TO_2D_BF16") == 0) {
        int B = 0, F = 0, D = 0, fidx = 0;
        if (ntoks != 9 || !rt_parse_int(toks[5], &B) || !rt_parse_int(toks[6], &F) ||
            !rt_parse_int(toks[7], &D) || !rt_parse_int(toks[8], &fidx)) {
            strcpy(errcode, "ERR_PARSE"); return -1;
        }
        if (!rt_cuda_ensure_recsys_v2_mod(st, errcode, errbuf, errsz)) return -1;
        RtSlot *src = rt_ext_slot(st, toks[3]), *dst = rt_ext_slot(st, toks[4]);
        bool to_3d = (strcmp(verb, "COPY_2D_TO_3D_BF16") == 0);
        /* The kernels index the 3D side as (b * F + fidx) * D + d in s32, and for F > 1 the 2D and 3D
         * views of one buffer overlap (with F == 1 both are the same [B, D] layout, an identity copy). */
        int64_t n2 = rt_rs_mul3(B, D, 1), n3 = rt_rs_mul3(B, F, D);
        if (B <= 0 || F <= 0 || D <= 0 || fidx < 0 || fidx >= F || n3 > (int64_t)INT32_MAX - 255 ||
            !rt_rs2_slot(src, DT_BF16, to_3d ? n2 : n3) || !rt_rs2_slot(dst, DT_BF16, to_3d ? n3 : n2) ||
            (F > 1 && src == dst)) {
            (void)rt_rs2_fail(verb, "need B, F, D > 0, 0 <= fidx < F, B*F*D <= 2^31-256 and bf16 CUDA slots "
                               "of the expected sizes that are distinct when F > 1", errcode, errbuf, errsz);
            return -1;
        }
        CUdeviceptr p0 = src->dev_ptr, p1 = dst->dev_ptr;
        void *params[6] = { &p0, &p1, &B, &F, &D, &fidx };
        unsigned int gx = (unsigned int)(((uint64_t)B * (uint64_t)D + 255ULL) / 256ULL);
        CUfunction fn = to_3d ? st->cu.fn_v2_copy_2d_to_3d_bf16 : st->cu.fn_v2_copy_3d_to_2d_bf16;
        CUresult r = st->cu.cuLaunchKernel(fn, gx, 1u, 1u, 256u, 1u, 1u, 0, st->cu.stream, params, NULL);
        if (r != CUDA_SUCCESS) { strcpy(errcode, "ERR_CUDA"); snprintf(errbuf, errsz, "%s failed: %d", verb, r); return -1; }
        st->cuda_launches++;
        return 1;
    }
    if (strcmp(verb, "COPY_2D_SLICE_BF16") == 0) {
        int B = 0, w = 0;
        int64_t ss = 0, so = 0, ds = 0, doff = 0;
        float scale = 1.0f;
        if ((ntoks != 11 && ntoks != 12) || !rt_parse_int(toks[5], &B) || !rt_parse_i64(toks[6], &ss) ||
            !rt_parse_i64(toks[7], &so) || !rt_parse_i64(toks[8], &ds) ||
            !rt_parse_i64(toks[9], &doff) || !rt_parse_int(toks[10], &w) ||
            (ntoks == 12 && (!rt_ext_parse_f32(toks[11], &scale) || !isfinite(scale)))) {
            strcpy(errcode, "ERR_PARSE"); return -1;
        }
        if (!rt_cuda_ensure_recsys_v2_mod(st, errcode, errbuf, errsz)) return -1;
        RtSlot *src = rt_ext_slot(st, toks[3]), *dst = rt_ext_slot(st, toks[4]);
        /* Overflow-safe size checks: reject if (B-1)*stride + offset + w overflows int64. */
        int64_t sneed = -1, dneed = -1;
        if (B > 0 && ss >= 0) {
            int64_t t1, t2;
            if (__builtin_mul_overflow((int64_t)(B - 1), ss, &t1) ||
                __builtin_add_overflow(t1, so, &t2) ||
                __builtin_add_overflow(t2, (int64_t)w, &sneed)) sneed = -1;
        }
        if (B > 0 && ds >= 0) {
            int64_t t1, t2;
            if (__builtin_mul_overflow((int64_t)(B - 1), ds, &t1) ||
                __builtin_add_overflow(t1, doff, &t2) ||
                __builtin_add_overflow(t2, (int64_t)w, &dneed)) dneed = -1;
        }
        if (B <= 0 || w <= 0 || ss < 0 || ds < 0 || so < 0 || doff < 0 ||
            B > 65535 || /* gridDim.y limit */
            (B > 1 && ds < w) || /* distinct rows require nonzero dst stride */
            src == dst || /* overlapping src/dst always rejected */
            !rt_rs2_slot(src, DT_BF16, sneed) || !rt_rs2_slot(dst, DT_BF16, dneed)) {
            (void)rt_rs2_fail(verb, "bad COPY_2D_SLICE_BF16 args", errcode, errbuf, errsz);
            return -1;
        }
        CUdeviceptr p0 = src->dev_ptr, p1 = dst->dev_ptr;
        uint64_t uss = (uint64_t)ss, uso = (uint64_t)so, uds = (uint64_t)ds, udo = (uint64_t)doff;
        void *params[9] = { &p0, &p1, &B, &uss, &uso, &uds, &udo, &w, &scale };
        unsigned int gx = (unsigned int)(((uint64_t)w + 255ULL) / 256ULL);
        CUresult r = st->cu.cuLaunchKernel(st->cu.fn_v2_copy_2d_slice_scaled_bf16, gx, (unsigned int)B, 1u, 256u, 1u, 1u, 0, st->cu.stream, params, NULL);
        if (r != CUDA_SUCCESS) { strcpy(errcode, "ERR_CUDA"); snprintf(errbuf, errsz, "COPY_2D_SLICE_BF16 failed: %d", r); return -1; }
        st->cuda_launches++;
        return 1;
    }
    if (strcmp(verb, "UNPACK_SHARDED_BF16") == 0) {
        int W = 0, B = 0, Tloc = 0, D = 0, Ftot = 0, foff = 0;
        if (ntoks != 11 || !rt_parse_int(toks[5], &W) || !rt_parse_int(toks[6], &B) ||
            !rt_parse_int(toks[7], &Tloc) || !rt_parse_int(toks[8], &D) ||
            !rt_parse_int(toks[9], &Ftot) || !rt_parse_int(toks[10], &foff)) {
            strcpy(errcode, "ERR_PARSE"); return -1;
        }
        if (!rt_cuda_ensure_recsys_v2_mod(st, errcode, errbuf, errsz)) return -1;
        RtSlot *src = rt_ext_slot(st, toks[3]), *dst = rt_ext_slot(st, toks[4]);
        /* The kernel forms W*B*Tloc*D and (b * Ftot + f) * D + d in s32. */
        int64_t n_src = rt_rs_mul3(rt_rs_mul3(W, B, Tloc), D, 1), n_dst = rt_rs_mul3(B, Ftot, D);
        if (W <= 0 || B <= 0 || Tloc <= 0 || D <= 0 || foff < 0 ||
            (int64_t)foff + (int64_t)W * Tloc > Ftot || n_src > (int64_t)INT32_MAX - 255 || n_dst > INT32_MAX ||
            !rt_rs2_slot(src, DT_BF16, n_src) || !rt_rs2_slot(dst, DT_BF16, n_dst) || src == dst) {
            (void)rt_rs2_fail(verb, "need W, B, Tloc, D > 0, 0 <= foff, foff + W*Tloc <= Ftot, W*B*Tloc*D and "
                               "B*Ftot*D <= 2^31-1 and distinct bf16 CUDA slots of the expected sizes",
                               errcode, errbuf, errsz);
            return -1;
        }
        CUdeviceptr p0 = src->dev_ptr, p1 = dst->dev_ptr;
        void *params[8] = { &p0, &p1, &W, &B, &Tloc, &D, &Ftot, &foff };
        uint64_t total = (uint64_t)W * (uint64_t)B * (uint64_t)Tloc * (uint64_t)D;
        unsigned int gx = (unsigned int)((total + 255ULL) / 256ULL);
        CUresult r = st->cu.cuLaunchKernel(st->cu.fn_v2_unpack_sharded_bf16, gx, 1u, 1u, 256u, 1u, 1u, 0, st->cu.stream, params, NULL);
        if (r != CUDA_SUCCESS) { strcpy(errcode, "ERR_CUDA"); snprintf(errbuf, errsz, "UNPACK_SHARDED_BF16 failed: %d", r); return -1; }
        st->cuda_launches++;
        return 1;
    }
    return 0;
}

#endif /* ALIEN_ML_RT_CUDA_RECSYS_V2_H */
