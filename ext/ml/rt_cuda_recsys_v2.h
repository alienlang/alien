#ifndef ALIEN_ML_RT_CUDA_RECSYS_V2_H
#define ALIEN_ML_RT_CUDA_RECSYS_V2_H

#include "rt_common.h"

/* -------------------------------------------------------------------------
 * Mixed-Precision (bf16/f16) RecSys v2 Kernels: thin C11 CUDA/cuBLAS wrappers.
 * Pure-CPU validation, shape/overflow/aliasing checks, vectorization/smem
 * selection and grid math live in ext/ml/kernels/rt_w4c_mig_recsysv2_leaves.aln
 * (w4c_rv2_plan_op). Pure-Alien PTX overlay (rt_cuda_recsys_v2_ptx.h) is emitted
 * at build time from ext/ml/kernels/emit_recsys_v2*.aln (0 spills).
 * ------------------------------------------------------------------------- */

#ifdef ALIEN_ML_HAVE_GENERATED_PTX
#ifndef ALIEN_ML_HAVE_W4C_LEAVES
#error "rt_cuda_recsys_v2.h requires -DALIEN_ML_HAVE_W4C_LEAVES + rt_w4c_mig_recsysv2_leaves.o on PTX builds"
#endif
#include "rt_cuda_recsys_v2_ptx.h"
#endif

#ifdef ALIEN_ML_HAVE_W4C_LEAVES
extern int64_t w4c_rv2_plan_op(const uint8_t *req, int64_t req_len, const uint8_t *slots, int64_t slots_len,
                               uint8_t *out, int64_t out_len);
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
    ok = ok &&
         (st->cu.cuModuleGetFunction(&st->cu.fn_v2_tbe_fwd_bf16_vec, mod, "alien_v2_tbe_fwd_bf16_vec") == CUDA_SUCCESS);
    ok = ok && (st->cu.cuModuleGetFunction(&st->cu.fn_v2_tbe_fwd_bf16_scalar, mod, "alien_v2_tbe_fwd_bf16_scalar") ==
                CUDA_SUCCESS);
    ok = ok &&
         (st->cu.cuModuleGetFunction(&st->cu.fn_v2_tbe_fwd_f16_vec, mod, "alien_v2_tbe_fwd_f16_vec") == CUDA_SUCCESS);
    ok = ok && (st->cu.cuModuleGetFunction(&st->cu.fn_v2_tbe_fwd_f16_scalar, mod, "alien_v2_tbe_fwd_f16_scalar") ==
                CUDA_SUCCESS);
    ok = ok && (st->cu.cuModuleGetFunction(&st->cu.fn_v2_tbe_ht_clear, mod, "alien_v2_tbe_ht_clear") == CUDA_SUCCESS);
    ok = ok &&
         (st->cu.cuModuleGetFunction(&st->cu.fn_v2_tbe_dedup_insert, mod, "alien_v2_tbe_dedup_insert") == CUDA_SUCCESS);
    ok = ok &&
         (st->cu.cuModuleGetFunction(&st->cu.fn_v2_tbe_dedup_lookup, mod, "alien_v2_tbe_dedup_lookup") == CUDA_SUCCESS);
    ok = ok &&
         (st->cu.cuModuleGetFunction(&st->cu.fn_v2_tbe_zero_grads, mod, "alien_v2_tbe_bwd_zero_grads") == CUDA_SUCCESS);
    ok = ok && (st->cu.cuModuleGetFunction(&st->cu.fn_v2_tbe_zero_grads_v4, mod, "alien_v2_tbe_bwd_zero_grads_v4") ==
                CUDA_SUCCESS);
    ok = ok && (st->cu.cuModuleGetFunction(&st->cu.fn_v2_tbe_bwd_accum_bf16, mod, "alien_v2_tbe_bwd_accum_bf16") ==
                CUDA_SUCCESS);
    ok = ok && (st->cu.cuModuleGetFunction(&st->cu.fn_v2_tbe_adagrad_bf16, mod, "alien_v2_tbe_adagrad_apply_bf16") ==
                CUDA_SUCCESS);
    ok = ok && (st->cu.cuModuleGetFunction(&st->cu.fn_v2_tbe_adagrad_bf16_vec, mod,
                                           "alien_v2_tbe_adagrad_apply_bf16_vec") == CUDA_SUCCESS);
    ok = ok && (st->cu.cuModuleGetFunction(&st->cu.fn_v2_tbe_bwd_accum_f16, mod, "alien_v2_tbe_bwd_accum_f16") ==
                CUDA_SUCCESS);
    ok = ok && (st->cu.cuModuleGetFunction(&st->cu.fn_v2_tbe_adagrad_f16, mod, "alien_v2_tbe_adagrad_apply_f16") ==
                CUDA_SUCCESS);
    ok = ok && (st->cu.cuModuleGetFunction(&st->cu.fn_v2_interact_fwd_bf16, mod, "alien_v2_dlrm_interact_fwd_bf16") ==
                CUDA_SUCCESS);
    ok = ok && (st->cu.cuModuleGetFunction(&st->cu.fn_v2_interact_bwd_bf16, mod, "alien_v2_dlrm_interact_bwd_bf16") ==
                CUDA_SUCCESS);
    ok = ok && (st->cu.cuModuleGetFunction(&st->cu.fn_v2_interact_bwd_bf16_smem, mod,
                                           "alien_v2_dlrm_interact_bwd_bf16_smem") == CUDA_SUCCESS);
    ok = ok && (st->cu.cuModuleGetFunction(&st->cu.fn_v2_bias_relu_fwd_bf16, mod, "alien_v2_bias_relu_fwd_bf16") ==
                CUDA_SUCCESS);
    ok = ok && (st->cu.cuModuleGetFunction(&st->cu.fn_v2_relu_bias_bwd_bf16, mod, "alien_v2_relu_bias_bwd_bf16") ==
                CUDA_SUCCESS);
    ok = ok && (st->cu.cuModuleGetFunction(&st->cu.fn_v2_bce_fwd_bwd_bf16, mod, "alien_v2_bce_logits_fwd_bwd_bf16") ==
                CUDA_SUCCESS);
    ok = ok &&
         (st->cu.cuModuleGetFunction(&st->cu.fn_v2_adam_step_bf16, mod, "alien_v2_adam_step_bf16") == CUDA_SUCCESS);
    ok = ok && (st->cu.cuModuleGetFunction(&st->cu.fn_v2_copy_2d_to_3d_bf16, mod, "alien_v2_copy_2d_to_3d_bf16") ==
                CUDA_SUCCESS);
    ok = ok && (st->cu.cuModuleGetFunction(&st->cu.fn_v2_copy_3d_to_2d_bf16, mod, "alien_v2_copy_3d_to_2d_bf16") ==
                CUDA_SUCCESS);
    ok = ok && (st->cu.cuModuleGetFunction(&st->cu.fn_v2_copy_2d_slice_bf16, mod, "alien_v2_copy_2d_slice_bf16") ==
                CUDA_SUCCESS);
    ok = ok && (st->cu.cuModuleGetFunction(&st->cu.fn_v2_copy_2d_slice_scaled_bf16, mod,
                                           "alien_v2_copy_2d_slice_scaled_bf16") == CUDA_SUCCESS);
    ok = ok && (st->cu.cuModuleGetFunction(&st->cu.fn_v2_unpack_sharded_bf16, mod, "alien_v2_unpack_sharded_bf16") ==
                CUDA_SUCCESS);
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

static bool rt_rs2_fail(const char *op, const char *msg, char *errcode, char *errbuf, size_t errsz) {
    strcpy(errcode, "ERR_INVALID_ARG");
    snprintf(errbuf, errsz, "%s: %s", op, msg);
    return false;
}

static int64_t rt_rs2_plan(const char *op, const W4cReq *req, const W4cSlot *ws, int ns, W4cPlan *pl, char *errcode,
                           char *errbuf, size_t errsz, const char *msg) {
    memset(pl, 0, sizeof(*pl));
#ifdef ALIEN_ML_HAVE_W4C_LEAVES
    int64_t rc = w4c_rv2_plan_op((const uint8_t *)req, (int64_t)sizeof(*req), (const uint8_t *)ws,
                                 (int64_t)((size_t)ns * sizeof(W4cSlot)), (uint8_t *)pl, (int64_t)sizeof(*pl));
    if (rc < 0) (void)rt_rs2_fail(op, msg, errcode, errbuf, errsz);
    return rc;
#else
    (void)op;
    (void)req;
    (void)ws;
    (void)ns;
    (void)msg;
    strcpy(errcode, "ERR_NO_CUDA");
    snprintf(errbuf, errsz, "recsys_v2 requires -DALIEN_ML_HAVE_W4C_LEAVES + rt_w4c_mig_recsysv2_leaves.o");
    return -1;
#endif
}

static bool rt_recsys_v2_tbe_fwd(RtState *st, RtDtype expect_dt, RtSlot *tables, RtSlot *row_offs, RtSlot *indices,
                                 RtSlot *offsets, RtSlot *out, int32_t B, int32_t T, int32_t D, int32_t out_F,
                                 int32_t out_f_off, int32_t mode_mean, char *errcode, char *errbuf, size_t errsz) {
    if (!rt_cuda_ensure_recsys_v2_mod(st, errcode, errbuf, errsz)) return false;
    const char *op = expect_dt == DT_BF16 ? "TBE_FWD_BF16" : "TBE_FWD_F16";
    W4cReq req = {.op = 0, .p = {(int64_t)expect_dt, B, T, D, out_F, out_f_off, mode_mean}};
    W4cSlot ws[5] = {w4c_pack_slot(tables, false), w4c_pack_slot(row_offs, false), w4c_pack_slot(indices, false),
                     w4c_pack_slot(offsets, false), w4c_pack_slot(out, out && out == tables)};
    W4cPlan pl;
    if (rt_rs2_plan(op, &req, ws, 5, &pl, errcode, errbuf, errsz, "bad dims, slots, or aliasing") < 0) return false;
    uint64_t total_rows = pl.v[0];
    int32_t nnz_cap = (int32_t)pl.v[1];
    CUdeviceptr p0 = tables->dev_ptr, p1 = row_offs->dev_ptr, p2 = indices->dev_ptr, p3 = offsets->dev_ptr,
                p4 = out->dev_ptr;
    void *params[13] = {&p0, &p1, &p2, &p3, &p4, &B, &T, &D, &out_F, &out_f_off, &mode_mean, &total_rows, &nnz_cap};
    CUfunction fn = (pl.flags & 1u)
                        ? ((expect_dt == DT_BF16) ? st->cu.fn_v2_tbe_fwd_bf16_vec : st->cu.fn_v2_tbe_fwd_f16_vec)
                        : ((expect_dt == DT_BF16) ? st->cu.fn_v2_tbe_fwd_bf16_scalar : st->cu.fn_v2_tbe_fwd_f16_scalar);
    CUresult r = st->cu.cuLaunchKernel(fn, (unsigned)pl.gx, (unsigned)pl.gy, 1u, (unsigned)pl.bx, (unsigned)pl.by, 1u,
                                       0, st->cu.stream, params, NULL);
    if (r != CUDA_SUCCESS) {
        strcpy(errcode, "ERR_CUDA");
        snprintf(errbuf, errsz, "%s launch failed: %d", op, r);
        return false;
    }
    st->cuda_launches++;
    return true;
}

static bool rt_recsys_v2_tbe_bwd_adagrad(RtState *st, RtDtype expect_dt, RtSlot *tables, RtSlot *row_acc,
                                         RtSlot *row_offs, RtSlot *indices, RtSlot *offsets, RtSlot *dout,
                                         RtSlot *ht_keys, RtSlot *ht_slots, RtSlot *active_rows, RtSlot *active_cnt,
                                         RtSlot *nnz_slot, RtSlot *active_grads, int32_t B, int32_t T, int32_t D,
                                         int32_t out_F, int32_t out_f_off, int32_t mode_mean, int32_t ht_cap,
                                         int32_t max_active, float lr, float eps, char *errcode, char *errbuf,
                                         size_t errsz) {
    if (!rt_cuda_ensure_recsys_v2_mod(st, errcode, errbuf, errsz)) return false;
    const char *op = expect_dt == DT_BF16 ? "TBE_BWD_ADAGRAD_BF16" : "TBE_BWD_ADAGRAD_F16";
    if (!(lr >= 0.0f) || !(eps > 0.0f) || !isfinite(lr) || !isfinite(eps))
        return rt_rs2_fail(op, "need finite lr >= 0 and eps > 0", errcode, errbuf, errsz);
    W4cReq req = {.op = 1, .p = {(int64_t)expect_dt, B, T, D, out_F, out_f_off, mode_mean, ht_cap, max_active}};
    RtSlot *sl[12] = {tables,  row_acc,  row_offs,    indices,    offsets,  dout,
                      ht_keys, ht_slots, active_rows, active_cnt, nnz_slot, active_grads};
    W4cSlot ws[12];
    for (int i = 0; i < 12; ++i)
        ws[i] = w4c_pack_slot(sl[i], false);
    W4cPlan pl;
    if (rt_rs2_plan(op, &req, ws, 12, &pl, errcode, errbuf, errsz, "bad dims, capacities, slots, or aliasing") < 0)
        return false;
    uint64_t total_rows = pl.v[0];
    int32_t nnz_cap = (int32_t)pl.v[1], mask = ht_cap - 1;
    CUdeviceptr pt = tables->dev_ptr, pa = row_acc->dev_ptr, pro = row_offs->dev_ptr, pi = indices->dev_ptr,
                po = offsets->dev_ptr, pdo = dout->dev_ptr, phk = ht_keys->dev_ptr, phs = ht_slots->dev_ptr,
                par = active_rows->dev_ptr, pac = active_cnt->dev_ptr, pns = nnz_slot->dev_ptr,
                pag = active_grads->dev_ptr;
    CUresult r;
    {
        void *p[4] = {&phk, &phs, &pac, &ht_cap};
        r = st->cu.cuLaunchKernel(st->cu.fn_v2_tbe_ht_clear, (unsigned)pl.gx, 1u, 1u, 256u, 1u, 1u, 0, st->cu.stream, p,
                                  NULL);
        if (r != CUDA_SUCCESS) goto fail;
        st->cuda_launches++;
    }
    {
        void *p[13] = {&pro, &pi, &po, &phk, &phs, &par, &pac, &B, &T, &mask, &total_rows, &nnz_cap, &max_active};
        r = st->cu.cuLaunchKernel(st->cu.fn_v2_tbe_dedup_insert, (unsigned)pl.gy, 1u, 1u, 16u, 8u, 1u, 0, st->cu.stream,
                                  p, NULL);
        if (r != CUDA_SUCCESS) goto fail;
        st->cuda_launches++;
    }
    {
        void *p[11] = {&pro, &pi, &po, &phk, &phs, &pns, &B, &T, &mask, &total_rows, &nnz_cap};
        r = st->cu.cuLaunchKernel(st->cu.fn_v2_tbe_dedup_lookup, (unsigned)pl.gy, 1u, 1u, 16u, 8u, 1u, 0, st->cu.stream,
                                  p, NULL);
        if (r != CUDA_SUCCESS) goto fail;
        st->cuda_launches++;
    }
    {
        void *p[3] = {&pag, &pac, &D};
        CUfunction fz = (pl.flags & 1u) ? st->cu.fn_v2_tbe_zero_grads_v4 : st->cu.fn_v2_tbe_zero_grads;
        r = st->cu.cuLaunchKernel(fz, (unsigned)pl.gz, 1u, 1u, (unsigned)pl.bx, 1u, 1u, 0, st->cu.stream, p, NULL);
        if (r != CUDA_SUCCESS) goto fail;
        st->cuda_launches++;
    }
    {
        void *p[11] = {&pdo, &po, &pns, &pag, &B, &T, &D, &out_F, &out_f_off, &mode_mean, &nnz_cap};
        CUfunction fa = (expect_dt == DT_BF16) ? st->cu.fn_v2_tbe_bwd_accum_bf16 : st->cu.fn_v2_tbe_bwd_accum_f16;
        r = st->cu.cuLaunchKernel(fa, (unsigned)B, (unsigned)T, 1u, (unsigned)D, 1u, 1u, 0, st->cu.stream, p, NULL);
        if (r != CUDA_SUCCESS) goto fail;
        st->cuda_launches++;
    }
    {
        void *p[8] = {&pt, &pa, &par, &pag, &pac, &D, &lr, &eps};
        CUfunction fu = (pl.flags & 2u)
                            ? st->cu.fn_v2_tbe_adagrad_bf16_vec
                            : ((expect_dt == DT_BF16) ? st->cu.fn_v2_tbe_adagrad_bf16 : st->cu.fn_v2_tbe_adagrad_f16);
        r = st->cu.cuLaunchKernel(fu, (unsigned)pl.by, 1u, 1u, (unsigned)pl.smem, (unsigned)pl.fn, 1u, 0, st->cu.stream,
                                  p, NULL);
        if (r != CUDA_SUCCESS) goto fail;
        st->cuda_launches++;
    }
    return true;
fail:
    strcpy(errcode, "ERR_CUDA");
    snprintf(errbuf, errsz, "%s launch failed: %d", op, r);
    return false;
}

static bool rt_recsys_v2_interact_fwd_bf16(RtState *st, RtSlot *all_f, RtSlot *pair_i, RtSlot *pair_j, RtSlot *out,
                                           int32_t B, int32_t F, int32_t D, int32_t P, char *errcode, char *errbuf,
                                           size_t errsz) {
    if (!rt_cuda_ensure_recsys_v2_mod(st, errcode, errbuf, errsz)) return false;
    W4cReq req = {.op = 2, .p = {B, F, D, P}};
    W4cSlot ws[4] = {w4c_pack_slot(all_f, false), w4c_pack_slot(pair_i, false), w4c_pack_slot(pair_j, false),
                     w4c_pack_slot(out, out && out == all_f)};
    W4cPlan pl;
    if (rt_rs2_plan("DLRM_INTERACT_FWD_BF16", &req, ws, 4, &pl, errcode, errbuf, errsz,
                    "bad dims, slots, or aliasing") < 0)
        return false;
    CUdeviceptr p0 = all_f->dev_ptr, p1 = pair_i->dev_ptr, p2 = pair_j->dev_ptr, p3 = out->dev_ptr;
    void *params[8] = {&p0, &p1, &p2, &p3, &B, &F, &D, &P};
    CUresult r = st->cu.cuLaunchKernel(st->cu.fn_v2_interact_fwd_bf16, (unsigned)B, 1u, 1u, 256u, 1u, 1u, 0,
                                       st->cu.stream, params, NULL);
    if (r != CUDA_SUCCESS) {
        strcpy(errcode, "ERR_CUDA");
        snprintf(errbuf, errsz, "DLRM_INTERACT_FWD_BF16 failed: %d", r);
        return false;
    }
    st->cuda_launches++;
    return true;
}

static bool rt_recsys_v2_interact_bwd_bf16(RtState *st, RtSlot *all_f, RtSlot *dout, RtSlot *d_all_f, int32_t B,
                                           int32_t F, int32_t D, int32_t P, char *errcode, char *errbuf, size_t errsz) {
    if (!rt_cuda_ensure_recsys_v2_mod(st, errcode, errbuf, errsz)) return false;
    W4cReq req = {.op = 3, .p = {B, F, D, P}};
    W4cSlot ws[3] = {w4c_pack_slot(all_f, false), w4c_pack_slot(dout, false),
                     w4c_pack_slot(d_all_f, d_all_f && (d_all_f == all_f || d_all_f == dout))};
    W4cPlan pl;
    if (rt_rs2_plan("DLRM_INTERACT_BWD_BF16", &req, ws, 3, &pl, errcode, errbuf, errsz,
                    "bad dims, slots, or aliasing") < 0)
        return false;
    CUdeviceptr p0 = all_f->dev_ptr, p1 = dout->dev_ptr, p2 = d_all_f->dev_ptr;
    void *params[7] = {&p0, &p1, &p2, &B, &F, &D, &P};
    CUresult r = (pl.flags & 1u) ? st->cu.cuLaunchKernel(st->cu.fn_v2_interact_bwd_bf16_smem, (unsigned)B, 1u, 1u, 256u,
                                                         1u, 1u, 0, st->cu.stream, params, NULL)
                                 : st->cu.cuLaunchKernel(st->cu.fn_v2_interact_bwd_bf16, (unsigned)B, (unsigned)F, 1u,
                                                         (unsigned)D, 1u, 1u, 0, st->cu.stream, params, NULL);
    if (r != CUDA_SUCCESS) {
        strcpy(errcode, "ERR_CUDA");
        snprintf(errbuf, errsz, "DLRM_INTERACT_BWD_BF16 failed: %d", r);
        return false;
    }
    st->cuda_launches++;
    return true;
}

static bool rt_recsys_v2_bias_relu_fwd_bf16(RtState *st, RtSlot *x, RtSlot *bias, RtSlot *out, int32_t B, int32_t C,
                                            int32_t do_relu, char *errcode, char *errbuf, size_t errsz) {
    if (!rt_cuda_ensure_recsys_v2_mod(st, errcode, errbuf, errsz)) return false;
    W4cReq req = {.op = 4, .p = {B, C}};
    W4cSlot ws[3] = {w4c_pack_slot(x, false), w4c_pack_slot(bias, false), w4c_pack_slot(out, out && out == bias)};
    W4cPlan pl;
    if (rt_rs2_plan("BIAS_RELU_BF16", &req, ws, 3, &pl, errcode, errbuf, errsz, "bad dims, slots, or aliasing") < 0)
        return false;
    int32_t bias_f32 = (int32_t)pl.flags;
    CUdeviceptr p0 = x->dev_ptr, p1 = bias->dev_ptr, p2 = out->dev_ptr;
    void *params[7] = {&p0, &p1, &p2, &B, &C, &do_relu, &bias_f32};
    CUresult r = st->cu.cuLaunchKernel(st->cu.fn_v2_bias_relu_fwd_bf16, (unsigned)pl.gx, 1u, 1u, 256u, 1u, 1u, 0,
                                       st->cu.stream, params, NULL);
    if (r != CUDA_SUCCESS) {
        strcpy(errcode, "ERR_CUDA");
        snprintf(errbuf, errsz, "BIAS_RELU_BF16 failed: %d", r);
        return false;
    }
    st->cuda_launches++;
    return true;
}

static bool rt_recsys_v2_relu_bias_bwd_bf16(RtState *st, RtSlot *y, RtSlot *dy, RtSlot *dx, RtSlot *dbias, int32_t B,
                                            int32_t C, int32_t do_relu, char *errcode, char *errbuf, size_t errsz) {
    if (!rt_cuda_ensure_recsys_v2_mod(st, errcode, errbuf, errsz)) return false;
    W4cReq req = {.op = 5, .p = {B, C}};
    W4cSlot ws[4] = {w4c_pack_slot(y, false), w4c_pack_slot(dy, false), w4c_pack_slot(dx, false),
                     w4c_pack_slot(dbias, dbias && (dbias == y || dbias == dy || dbias == dx))};
    W4cPlan pl;
    if (rt_rs2_plan("RELU_BIAS_BWD_BF16", &req, ws, 4, &pl, errcode, errbuf, errsz, "bad dims, slots, or aliasing") < 0)
        return false;
    int32_t dbias_f32 = (int32_t)pl.flags;
    CUdeviceptr p0 = y->dev_ptr, p1 = dy->dev_ptr, p2 = dx->dev_ptr, p3 = dbias->dev_ptr;
    void *params[8] = {&p0, &p1, &p2, &p3, &B, &C, &do_relu, &dbias_f32};
    CUresult r = st->cu.cuLaunchKernel(st->cu.fn_v2_relu_bias_bwd_bf16, (unsigned)pl.gx, 1u, 1u, 128u, 1u, 1u, 0,
                                       st->cu.stream, params, NULL);
    if (r != CUDA_SUCCESS) {
        strcpy(errcode, "ERR_CUDA");
        snprintf(errbuf, errsz, "RELU_BIAS_BWD_BF16 failed: %d", r);
        return false;
    }
    st->cuda_launches++;
    return true;
}

static bool rt_recsys_v2_gemm_into_bf16(RtState *st, RtSlot *A, RtSlot *B, RtSlot *C, int64_t M, int64_t N, int64_t K,
                                        bool ta, bool tb, char *errcode, char *errbuf, size_t errsz) {
    if (!st || !st->is_cuda || !st->cu.loaded || !st->cublas.loaded || !st->cublas.cublasGemmEx) {
        strcpy(errcode, "ERR_NO_CUDA");
        snprintf(errbuf, errsz, "cublasGemmEx not available");
        return false;
    }
    W4cReq req = {.op = 6, .p = {M, N, K, ta ? 1 : 0, tb ? 1 : 0}};
    W4cSlot ws[3] = {w4c_pack_slot(A, false), w4c_pack_slot(B, false), w4c_pack_slot(C, C && (C == A || C == B))};
    W4cPlan pl;
    int64_t rc = rt_rs2_plan("GEMM_INTO_BF16", &req, ws, 3, &pl, errcode, errbuf, errsz,
                             "invalid dims, dtypes, buffers, or aliasing");
    if (rc < 0) return false;
    if (rc == 1) return true;
    if (rc == 2) {
        if (!rt_cublas_zero_slot(st, C, (size_t)pl.v[0], errbuf, errsz)) {
            strcpy(errcode, "ERR_CUDA");
            return false;
        }
        return true;
    }
    cudaDataType_t dt_ab = (pl.flags & 1u) ? CUDA_R_16F : CUDA_R_16BF;
    cudaDataType_t dt_c = (pl.flags & 2u) ? CUDA_R_32F : dt_ab;
    float alpha = 1.0f, beta = 0.0f;
    if (st->cublas.cublasSetMathMode) (void)st->cublas.cublasSetMathMode(st->cublas.handle, CUBLAS_DEFAULT_MATH);
    cublasStatus_t status = st->cublas.cublasGemmEx(
        st->cublas.handle, tb ? CUBLAS_OP_T : CUBLAS_OP_N, ta ? CUBLAS_OP_T : CUBLAS_OP_N, (int)N, (int)M, (int)K,
        &alpha, (const void *)(uintptr_t)B->dev_ptr, dt_ab, (int)pl.v[0], (const void *)(uintptr_t)A->dev_ptr, dt_ab,
        (int)pl.v[1], &beta, (void *)(uintptr_t)C->dev_ptr, dt_c, (int)pl.v[2], CUBLAS_COMPUTE_32F,
        CUBLAS_GEMM_DEFAULT_TENSOR_OP);
    if (st->cublas.cublasSetMathMode) (void)st->cublas.cublasSetMathMode(st->cublas.handle, CUBLAS_PEDANTIC_MATH);
    if (status != CUBLAS_STATUS_SUCCESS) {
        strcpy(errcode, "ERR_CUDA");
        snprintf(errbuf, errsz, "GEMM_INTO_BF16 cublasGemmEx failed: status=%d", status);
        return false;
    }
    st->cublas_calls++;
    return true;
}

static bool rt_recsys_v2_bce_fwd_bwd_bf16(RtState *st, RtSlot *logits, RtSlot *labels, RtSlot *dlogits,
                                          RtSlot *loss_out, int32_t B, float pos_weight, char *errcode, char *errbuf,
                                          size_t errsz) {
    if (!rt_cuda_ensure_recsys_v2_mod(st, errcode, errbuf, errsz)) return false;
    if (!(pos_weight >= 0.0f) || !isfinite(pos_weight))
        return rt_rs2_fail("BCE_FWD_BWD_BF16", "pos_weight must be finite and >= 0", errcode, errbuf, errsz);
    W4cReq req = {.op = 7, .p = {B}};
    W4cSlot ws[4] = {w4c_pack_slot(logits, false), w4c_pack_slot(labels, false), w4c_pack_slot(dlogits, false),
                     w4c_pack_slot(loss_out, loss_out && loss_out == labels)};
    W4cPlan pl;
    if (rt_rs2_plan("BCE_FWD_BWD_BF16", &req, ws, 4, &pl, errcode, errbuf, errsz, "bad dims, slots, or aliasing") < 0)
        return false;
    if (st->cu.cuMemsetD32Async(loss_out->dev_ptr, 0, 1, st->cu.stream) != CUDA_SUCCESS) {
        strcpy(errcode, "ERR_CUDA");
        snprintf(errbuf, errsz, "BCE_FWD_BWD_BF16 zero loss failed");
        return false;
    }
    CUdeviceptr p0 = logits->dev_ptr, p1 = labels->dev_ptr, p2 = dlogits->dev_ptr, p3 = loss_out->dev_ptr;
    void *params[6] = {&p0, &p1, &p2, &p3, &B, &pos_weight};
    CUresult r = st->cu.cuLaunchKernel(st->cu.fn_v2_bce_fwd_bwd_bf16, (unsigned)pl.gx, 1u, 1u, 256u, 1u, 1u, 0,
                                       st->cu.stream, params, NULL);
    if (r != CUDA_SUCCESS) {
        strcpy(errcode, "ERR_CUDA");
        snprintf(errbuf, errsz, "BCE_FWD_BWD_BF16 failed: %d", r);
        return false;
    }
    st->cuda_launches++;
    return true;
}

static bool rt_recsys_v2_adam_step_bf16(RtState *st, RtSlot *param_f32, RtSlot *param_bf16, RtSlot *grad, RtSlot *m,
                                        RtSlot *v, RtSlot *step_buf, float lr, float beta1, float beta2, float eps,
                                        float wd, int32_t coupled, char *errcode, char *errbuf, size_t errsz) {
    if (!rt_cuda_ensure_recsys_v2_mod(st, errcode, errbuf, errsz)) return false;
    if (!(lr >= 0.0f) || !(eps > 0.0f) || !(wd >= 0.0f) || !isfinite(lr) || !isfinite(eps) || !isfinite(wd) ||
        !(beta1 >= 0.0f && beta1 < 1.0f && beta2 >= 0.0f && beta2 < 1.0f))
        return rt_rs2_fail("ADAM_STEP_BF16", "need finite lr >= 0, eps > 0, wd >= 0 and 0 <= beta1, beta2 < 1", errcode,
                           errbuf, errsz);
    W4cReq req = {.op = 8};
    W4cSlot ws[6] = {w4c_pack_slot(param_f32, false), w4c_pack_slot(param_bf16, false), w4c_pack_slot(grad, false),
                     w4c_pack_slot(m, false),         w4c_pack_slot(v, false),          w4c_pack_slot(step_buf, false)};
    W4cPlan pl;
    int64_t rc = rt_rs2_plan("ADAM_STEP_BF16", &req, ws, 6, &pl, errcode, errbuf, errsz, "bad slots or aliasing");
    if (rc < 0) return false;
    if (rc > 0) return true;
    uint64_t n = pl.v[0];
    int32_t grad_f32 = (int32_t)pl.flags;
    CUdeviceptr p0 = param_f32->dev_ptr, p1 = param_bf16->dev_ptr, p2 = grad->dev_ptr, p3 = m->dev_ptr, p4 = v->dev_ptr,
                p5 = step_buf->dev_ptr;
    void *params[14] = {&p0, &p1, &p2, &p3, &p4, &p5, &n, &lr, &beta1, &beta2, &eps, &wd, &coupled, &grad_f32};
    CUresult r = st->cu.cuLaunchKernel(st->cu.fn_v2_adam_step_bf16, (unsigned)pl.gx, 1u, 1u, 256u, 1u, 1u, 0,
                                       st->cu.stream, params, NULL);
    if (r != CUDA_SUCCESS) {
        strcpy(errcode, "ERR_CUDA");
        snprintf(errbuf, errsz, "ADAM_STEP_BF16 failed: %d", r);
        return false;
    }
    st->cuda_launches++;
    return true;
}

static int rt_cuda_recsys_v2_try_dispatch(RtState *st, const char *verb, char **toks, int ntoks, char *payload,
                                          size_t payload_sz, char *errcode, char *errbuf, size_t errsz) {
    (void)payload_sz;
    payload[0] = '\0';
    if (strcmp(verb, "TBE_FWD_BF16") == 0 || strcmp(verb, "TBE_FWD_F16") == 0) {
        int B = 0, T = 0, D = 0, out_F = 0, out_f_off = 0, mode_mean = 0;
        if (ntoks != 14 || !rt_parse_int(toks[8], &B) || !rt_parse_int(toks[9], &T) || !rt_parse_int(toks[10], &D) ||
            !rt_parse_int(toks[11], &out_F) || !rt_parse_int(toks[12], &out_f_off) ||
            !rt_parse_int(toks[13], &mode_mean)) {
            strcpy(errcode, "ERR_PARSE");
            snprintf(errbuf, errsz, "%s expects 11 args", verb);
            return -1;
        }
        return rt_recsys_v2_tbe_fwd(st, strcmp(verb, "TBE_FWD_BF16") == 0 ? DT_BF16 : DT_F16, rt_ext_slot(st, toks[3]),
                                    rt_ext_slot(st, toks[4]), rt_ext_slot(st, toks[5]), rt_ext_slot(st, toks[6]),
                                    rt_ext_slot(st, toks[7]), B, T, D, out_F, out_f_off, mode_mean, errcode, errbuf,
                                    errsz)
                   ? 1
                   : -1;
    }
    if (strcmp(verb, "TBE_BWD_ADAGRAD_BF16") == 0 || strcmp(verb, "TBE_BWD_ADAGRAD_F16") == 0) {
        int B = 0, T = 0, D = 0, out_F = 0, out_f_off = 0, mode_mean = 0, ht_cap = 0, max_active = 0;
        float lr = 0.0f, eps = 0.0f;
        if (ntoks != 25 || !rt_parse_int(toks[15], &B) || !rt_parse_int(toks[16], &T) || !rt_parse_int(toks[17], &D) ||
            !rt_parse_int(toks[18], &out_F) || !rt_parse_int(toks[19], &out_f_off) ||
            !rt_parse_int(toks[20], &mode_mean) || !rt_parse_int(toks[21], &ht_cap) ||
            !rt_parse_int(toks[22], &max_active) || !rt_ext_parse_f32(toks[23], &lr) ||
            !rt_ext_parse_f32(toks[24], &eps)) {
            strcpy(errcode, "ERR_PARSE");
            snprintf(errbuf, errsz, "%s expects 22 args", verb);
            return -1;
        }
        return rt_recsys_v2_tbe_bwd_adagrad(
                   st, strcmp(verb, "TBE_BWD_ADAGRAD_BF16") == 0 ? DT_BF16 : DT_F16, rt_ext_slot(st, toks[3]),
                   rt_ext_slot(st, toks[4]), rt_ext_slot(st, toks[5]), rt_ext_slot(st, toks[6]),
                   rt_ext_slot(st, toks[7]), rt_ext_slot(st, toks[8]), rt_ext_slot(st, toks[9]),
                   rt_ext_slot(st, toks[10]), rt_ext_slot(st, toks[11]), rt_ext_slot(st, toks[12]),
                   rt_ext_slot(st, toks[13]), rt_ext_slot(st, toks[14]), B, T, D, out_F, out_f_off, mode_mean, ht_cap,
                   max_active, lr, eps, errcode, errbuf, errsz)
                   ? 1
                   : -1;
    }
    if (strcmp(verb, "DLRM_INTERACT_FWD_BF16") == 0) {
        int B = 0, F = 0, D = 0, P = 0;
        if (ntoks != 11 || !rt_parse_int(toks[7], &B) || !rt_parse_int(toks[8], &F) || !rt_parse_int(toks[9], &D) ||
            !rt_parse_int(toks[10], &P)) {
            strcpy(errcode, "ERR_PARSE");
            return -1;
        }
        return rt_recsys_v2_interact_fwd_bf16(st, rt_ext_slot(st, toks[3]), rt_ext_slot(st, toks[4]),
                                              rt_ext_slot(st, toks[5]), rt_ext_slot(st, toks[6]), B, F, D, P, errcode,
                                              errbuf, errsz)
                   ? 1
                   : -1;
    }
    if (strcmp(verb, "DLRM_INTERACT_BWD_BF16") == 0) {
        int B = 0, F = 0, D = 0, P = 0;
        if (ntoks != 10 || !rt_parse_int(toks[6], &B) || !rt_parse_int(toks[7], &F) || !rt_parse_int(toks[8], &D) ||
            !rt_parse_int(toks[9], &P)) {
            strcpy(errcode, "ERR_PARSE");
            return -1;
        }
        return rt_recsys_v2_interact_bwd_bf16(st, rt_ext_slot(st, toks[3]), rt_ext_slot(st, toks[4]),
                                              rt_ext_slot(st, toks[5]), B, F, D, P, errcode, errbuf, errsz)
                   ? 1
                   : -1;
    }
    if (strcmp(verb, "BIAS_RELU_BF16") == 0 || strcmp(verb, "BIAS_RELU_FWD_BF16") == 0) {
        int B = 0, C = 0, do_relu = 1;
        if (ntoks != 9 || !rt_parse_int(toks[6], &B) || !rt_parse_int(toks[7], &C) ||
            !rt_parse_int(toks[8], &do_relu)) {
            strcpy(errcode, "ERR_PARSE");
            return -1;
        }
        return rt_recsys_v2_bias_relu_fwd_bf16(st, rt_ext_slot(st, toks[3]), rt_ext_slot(st, toks[4]),
                                               rt_ext_slot(st, toks[5]), B, C, do_relu, errcode, errbuf, errsz)
                   ? 1
                   : -1;
    }
    if (strcmp(verb, "RELU_BIAS_BWD_BF16") == 0) {
        int B = 0, C = 0, do_relu = 1;
        if (ntoks != 10 || !rt_parse_int(toks[7], &B) || !rt_parse_int(toks[8], &C) ||
            !rt_parse_int(toks[9], &do_relu)) {
            strcpy(errcode, "ERR_PARSE");
            return -1;
        }
        return rt_recsys_v2_relu_bias_bwd_bf16(st, rt_ext_slot(st, toks[3]), rt_ext_slot(st, toks[4]),
                                               rt_ext_slot(st, toks[5]), rt_ext_slot(st, toks[6]), B, C, do_relu,
                                               errcode, errbuf, errsz)
                   ? 1
                   : -1;
    }
    if (strcmp(verb, "GEMM_INTO_BF16") == 0) {
        int64_t M = 0, N = 0, K = 0, ta = 0, tb = 0;
        if (ntoks != 11 || !rt_parse_i64(toks[6], &M) || !rt_parse_i64(toks[7], &N) || !rt_parse_i64(toks[8], &K) ||
            !rt_parse_i64(toks[9], &ta) || !rt_parse_i64(toks[10], &tb)) {
            strcpy(errcode, "ERR_PARSE");
            snprintf(errbuf, errsz, "GEMM_INTO_BF16 expects A B C M N K ta tb");
            return -1;
        }
        return rt_recsys_v2_gemm_into_bf16(st, rt_ext_slot(st, toks[3]), rt_ext_slot(st, toks[4]),
                                           rt_ext_slot(st, toks[5]), M, N, K, ta != 0, tb != 0, errcode, errbuf, errsz)
                   ? 1
                   : -1;
    }
    if (strcmp(verb, "BCE_FWD_BWD_BF16") == 0) {
        int B = 0;
        float pw = 1.0f;
        if (ntoks != 9 || !rt_parse_int(toks[7], &B) || !rt_ext_parse_f32(toks[8], &pw)) {
            strcpy(errcode, "ERR_PARSE");
            return -1;
        }
        return rt_recsys_v2_bce_fwd_bwd_bf16(st, rt_ext_slot(st, toks[3]), rt_ext_slot(st, toks[4]),
                                             rt_ext_slot(st, toks[5]), rt_ext_slot(st, toks[6]), B, pw, errcode, errbuf,
                                             errsz)
                   ? 1
                   : -1;
    }
    if (strcmp(verb, "ADAM_STEP_BF16") == 0) {
        float lr = 0.0f, b1 = 0.0f, b2 = 0.0f, eps = 0.0f, wd = 0.0f;
        int coupled = 0;
        if (ntoks != 15 || !rt_ext_parse_f32(toks[9], &lr) || !rt_ext_parse_f32(toks[10], &b1) ||
            !rt_ext_parse_f32(toks[11], &b2) || !rt_ext_parse_f32(toks[12], &eps) || !rt_ext_parse_f32(toks[13], &wd) ||
            !rt_parse_int(toks[14], &coupled)) {
            strcpy(errcode, "ERR_PARSE");
            return -1;
        }
        return rt_recsys_v2_adam_step_bf16(st, rt_ext_slot(st, toks[3]), rt_ext_slot(st, toks[4]),
                                           rt_ext_slot(st, toks[5]), rt_ext_slot(st, toks[6]), rt_ext_slot(st, toks[7]),
                                           rt_ext_slot(st, toks[8]), lr, b1, b2, eps, wd, coupled, errcode, errbuf,
                                           errsz)
                   ? 1
                   : -1;
    }
    if (strcmp(verb, "COPY_2D_TO_3D_BF16") == 0 || strcmp(verb, "COPY_3D_TO_2D_BF16") == 0) {
        int B = 0, F = 0, D = 0, fidx = 0;
        if (ntoks != 9 || !rt_parse_int(toks[5], &B) || !rt_parse_int(toks[6], &F) || !rt_parse_int(toks[7], &D) ||
            !rt_parse_int(toks[8], &fidx)) {
            strcpy(errcode, "ERR_PARSE");
            return -1;
        }
        if (!rt_cuda_ensure_recsys_v2_mod(st, errcode, errbuf, errsz)) return -1;
        RtSlot *src = rt_ext_slot(st, toks[3]), *dst = rt_ext_slot(st, toks[4]);
        bool to_3d = (strcmp(verb, "COPY_2D_TO_3D_BF16") == 0);
        W4cReq req = {.op = 9, .p = {to_3d ? 1 : 0, B, F, D, fidx}};
        W4cSlot ws[2] = {w4c_pack_slot(src, false), w4c_pack_slot(dst, src && src == dst)};
        W4cPlan pl;
        if (rt_rs2_plan(verb, &req, ws, 2, &pl, errcode, errbuf, errsz, "bad dims, bf16 slots, or aliasing") < 0)
            return -1;
        CUdeviceptr p0 = src->dev_ptr, p1 = dst->dev_ptr;
        void *params[6] = {&p0, &p1, &B, &F, &D, &fidx};
        CUresult r = st->cu.cuLaunchKernel(to_3d ? st->cu.fn_v2_copy_2d_to_3d_bf16 : st->cu.fn_v2_copy_3d_to_2d_bf16,
                                           (unsigned)pl.gx, 1u, 1u, 256u, 1u, 1u, 0, st->cu.stream, params, NULL);
        if (r != CUDA_SUCCESS) {
            strcpy(errcode, "ERR_CUDA");
            snprintf(errbuf, errsz, "%s failed: %d", verb, r);
            return -1;
        }
        st->cuda_launches++;
        return 1;
    }
    if (strcmp(verb, "COPY_2D_SLICE_BF16") == 0) {
        int B = 0, w = 0;
        int64_t ss = 0, so = 0, ds = 0, doff = 0;
        float scale = 1.0f;
        if ((ntoks != 11 && ntoks != 12) || !rt_parse_int(toks[5], &B) || !rt_parse_i64(toks[6], &ss) ||
            !rt_parse_i64(toks[7], &so) || !rt_parse_i64(toks[8], &ds) || !rt_parse_i64(toks[9], &doff) ||
            !rt_parse_int(toks[10], &w) || (ntoks == 12 && (!rt_ext_parse_f32(toks[11], &scale) || !isfinite(scale)))) {
            strcpy(errcode, "ERR_PARSE");
            return -1;
        }
        if (!rt_cuda_ensure_recsys_v2_mod(st, errcode, errbuf, errsz)) return -1;
        RtSlot *src = rt_ext_slot(st, toks[3]), *dst = rt_ext_slot(st, toks[4]);
        W4cReq req = {.op = 10, .p = {B, ss, so, ds, doff, w}};
        W4cSlot ws[2] = {w4c_pack_slot(src, false), w4c_pack_slot(dst, src && src == dst)};
        W4cPlan pl;
        if (rt_rs2_plan(verb, &req, ws, 2, &pl, errcode, errbuf, errsz, "bad COPY_2D_SLICE_BF16 args") < 0) return -1;
        CUdeviceptr p0 = src->dev_ptr, p1 = dst->dev_ptr;
        uint64_t uss = (uint64_t)ss, uso = (uint64_t)so, uds = (uint64_t)ds, udo = (uint64_t)doff;
        void *params[9] = {&p0, &p1, &B, &uss, &uso, &uds, &udo, &w, &scale};
        CUresult r = st->cu.cuLaunchKernel(st->cu.fn_v2_copy_2d_slice_scaled_bf16, (unsigned)pl.gx, (unsigned)pl.gy, 1u,
                                           256u, 1u, 1u, 0, st->cu.stream, params, NULL);
        if (r != CUDA_SUCCESS) {
            strcpy(errcode, "ERR_CUDA");
            snprintf(errbuf, errsz, "COPY_2D_SLICE_BF16 failed: %d", r);
            return -1;
        }
        st->cuda_launches++;
        return 1;
    }
    if (strcmp(verb, "UNPACK_SHARDED_BF16") == 0) {
        int W = 0, B = 0, Tloc = 0, D = 0, Ftot = 0, foff = 0;
        if (ntoks != 11 || !rt_parse_int(toks[5], &W) || !rt_parse_int(toks[6], &B) || !rt_parse_int(toks[7], &Tloc) ||
            !rt_parse_int(toks[8], &D) || !rt_parse_int(toks[9], &Ftot) || !rt_parse_int(toks[10], &foff)) {
            strcpy(errcode, "ERR_PARSE");
            return -1;
        }
        if (!rt_cuda_ensure_recsys_v2_mod(st, errcode, errbuf, errsz)) return -1;
        RtSlot *src = rt_ext_slot(st, toks[3]), *dst = rt_ext_slot(st, toks[4]);
        W4cReq req = {.op = 11, .p = {W, B, Tloc, D, Ftot, foff}};
        W4cSlot ws[2] = {w4c_pack_slot(src, false), w4c_pack_slot(dst, src && src == dst)};
        W4cPlan pl;
        if (rt_rs2_plan(verb, &req, ws, 2, &pl, errcode, errbuf, errsz, "bad dims, bf16 slots, or aliasing") < 0)
            return -1;
        CUdeviceptr p0 = src->dev_ptr, p1 = dst->dev_ptr;
        void *params[8] = {&p0, &p1, &W, &B, &Tloc, &D, &Ftot, &foff};
        CUresult r = st->cu.cuLaunchKernel(st->cu.fn_v2_unpack_sharded_bf16, (unsigned)pl.gx, 1u, 1u, 256u, 1u, 1u, 0,
                                           st->cu.stream, params, NULL);
        if (r != CUDA_SUCCESS) {
            strcpy(errcode, "ERR_CUDA");
            snprintf(errbuf, errsz, "UNPACK_SHARDED_BF16 failed: %d", r);
            return -1;
        }
        st->cuda_launches++;
        return 1;
    }
    return 0;
}

#endif /* ALIEN_ML_RT_CUDA_RECSYS_V2_H */
