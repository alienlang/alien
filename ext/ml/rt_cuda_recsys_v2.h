#ifndef ALIEN_ML_RT_CUDA_RECSYS_V2_H
#define ALIEN_ML_RT_CUDA_RECSYS_V2_H

#include "rt_common.h"

/* -------------------------------------------------------------------------
 * Mixed-Precision (bf16/f16) RecSys v2 Kernels: thin C11 CUDA/cuBLAS wrappers.
 * Pure-CPU verb classification, token parsing, IEEE-754 hyperparameter checks,
 * slot aliasing, shape/overflow validation, vectorization/smem selection,
 * launch geometry and GEMM config live in freestanding Typed Alien-S:
 * ext/ml/kernels/rt_w4c_mig_recsysv2_leaves.aln (w4c_rv2_plan_op) and
 * ext/ml/kernels/rt_w10b_path_cluster_leaves_c.aln (w10b_rv2_*).
 * Pure-Alien PTX overlay (rt_cuda_recsys_v2_ptx.h) is emitted at build time
 * from ext/ml/kernels/emit_recsys_v2*.aln (0 spills).
 * ------------------------------------------------------------------------- */

#ifndef ALIEN_ML_HAVE_W10B_PATH_CLUSTER_LEAVES
#error "rt_cuda_recsys_v2.h requires -DALIEN_ML_HAVE_W10B_PATH_CLUSTER_LEAVES + rt_w10b_path_cluster_leaves_c.o"
#endif

#ifdef ALIEN_ML_HAVE_GENERATED_PTX
#ifndef ALIEN_ML_HAVE_W4C_LEAVES
#error "rt_cuda_recsys_v2.h requires -DALIEN_ML_HAVE_W4C_LEAVES + rt_w4c_mig_recsysv2_leaves.o on PTX builds"
#endif
#include "rt_cuda_recsys_v2_ptx.h"
#endif

typedef struct {
    int64_t vid, n_slots, f32_start, f32_cnt, expect_dt, w4c_op, a[10];
} W10bRv2Cmd;
typedef struct {
    int64_t fn_idx, gx, gy, gz, bx, by, bz;
} W10bRv2Launch;
typedef struct {
    int64_t action, op_b, op_a, dt_ab_f16, dt_c_f32, ldb, lda, ldc_or_zbytes;
} W10bRv2GemmCfg;

_Static_assert(sizeof(W10bRv2Cmd) == 128 && offsetof(W10bRv2Cmd, vid) == 0 && offsetof(W10bRv2Cmd, n_slots) == 8 &&
                   offsetof(W10bRv2Cmd, f32_start) == 16 && offsetof(W10bRv2Cmd, f32_cnt) == 24 &&
                   offsetof(W10bRv2Cmd, expect_dt) == 32 && offsetof(W10bRv2Cmd, w4c_op) == 40 &&
                   offsetof(W10bRv2Cmd, a) == 48,
               "W10bRv2Cmd");
_Static_assert(sizeof(W10bRv2Launch) == 56 && offsetof(W10bRv2Launch, fn_idx) == 0 &&
                   offsetof(W10bRv2Launch, gx) == 8 && offsetof(W10bRv2Launch, gy) == 16 &&
                   offsetof(W10bRv2Launch, gz) == 24 && offsetof(W10bRv2Launch, bx) == 32 &&
                   offsetof(W10bRv2Launch, by) == 40 && offsetof(W10bRv2Launch, bz) == 48,
               "W10bRv2Launch");
_Static_assert(sizeof(W10bRv2GemmCfg) == 64 && offsetof(W10bRv2GemmCfg, action) == 0 &&
                   offsetof(W10bRv2GemmCfg, op_b) == 8 && offsetof(W10bRv2GemmCfg, op_a) == 16 &&
                   offsetof(W10bRv2GemmCfg, dt_ab_f16) == 24 && offsetof(W10bRv2GemmCfg, dt_c_f32) == 32 &&
                   offsetof(W10bRv2GemmCfg, ldb) == 40 && offsetof(W10bRv2GemmCfg, lda) == 48 &&
                   offsetof(W10bRv2GemmCfg, ldc_or_zbytes) == 56,
               "W10bRv2GemmCfg");

extern int64_t w10b_rv2_classify_verb(const uint8_t *verb, int64_t vlen);
extern int64_t w10b_rv2_parse_cmd(int64_t vid, const uint8_t *buf, int64_t blen, const uint8_t *spans, int64_t slen,
                                  int64_t argc, uint8_t *cmd, int64_t clen, uint8_t *req, int64_t rlen);
extern int64_t w10b_rv2_validate_f32(int64_t vid, const uint8_t *f32_bits, int64_t flen);
extern int64_t w10b_rv2_mark_aliasing(int64_t vid, const uint8_t *slot_ptrs, int64_t plen, int64_t n_slots,
                                      uint8_t *w4c_slots, int64_t wlen);
extern int64_t w10b_rv2_launch_desc(int64_t vid, const uint8_t *cmd, int64_t clen, const uint8_t *plan, int64_t plen,
                                    uint8_t *desc, int64_t dlen);
extern int64_t w10b_rv2_gemm_cfg(const uint8_t *cmd, int64_t clen, const uint8_t *plan, int64_t plen, int64_t rc,
                                 uint8_t *out, int64_t olen);

#ifdef ALIEN_ML_HAVE_W4C_LEAVES
extern int64_t w4c_rv2_plan_op(const uint8_t *req, int64_t req_len, const uint8_t *slots, int64_t slots_len,
                               uint8_t *out, int64_t out_len);
#endif

static const struct {
    const char *name;
    size_t off;
} k_rt_rv2_fns[26] = {
    {"alien_v2_tbe_fwd_bf16_vec", offsetof(CudaApi, fn_v2_tbe_fwd_bf16_vec)},
    {"alien_v2_tbe_fwd_bf16_scalar", offsetof(CudaApi, fn_v2_tbe_fwd_bf16_scalar)},
    {"alien_v2_tbe_fwd_f16_vec", offsetof(CudaApi, fn_v2_tbe_fwd_f16_vec)},
    {"alien_v2_tbe_fwd_f16_scalar", offsetof(CudaApi, fn_v2_tbe_fwd_f16_scalar)},
    {"alien_v2_tbe_ht_clear", offsetof(CudaApi, fn_v2_tbe_ht_clear)},
    {"alien_v2_tbe_dedup_insert", offsetof(CudaApi, fn_v2_tbe_dedup_insert)},
    {"alien_v2_tbe_dedup_lookup", offsetof(CudaApi, fn_v2_tbe_dedup_lookup)},
    {"alien_v2_tbe_bwd_zero_grads", offsetof(CudaApi, fn_v2_tbe_zero_grads)},
    {"alien_v2_tbe_bwd_zero_grads_v4", offsetof(CudaApi, fn_v2_tbe_zero_grads_v4)},
    {"alien_v2_tbe_bwd_accum_bf16", offsetof(CudaApi, fn_v2_tbe_bwd_accum_bf16)},
    {"alien_v2_tbe_adagrad_apply_bf16", offsetof(CudaApi, fn_v2_tbe_adagrad_bf16)},
    {"alien_v2_tbe_adagrad_apply_bf16_vec", offsetof(CudaApi, fn_v2_tbe_adagrad_bf16_vec)},
    {"alien_v2_tbe_bwd_accum_f16", offsetof(CudaApi, fn_v2_tbe_bwd_accum_f16)},
    {"alien_v2_tbe_adagrad_apply_f16", offsetof(CudaApi, fn_v2_tbe_adagrad_f16)},
    {"alien_v2_dlrm_interact_fwd_bf16", offsetof(CudaApi, fn_v2_interact_fwd_bf16)},
    {"alien_v2_dlrm_interact_bwd_bf16", offsetof(CudaApi, fn_v2_interact_bwd_bf16)},
    {"alien_v2_dlrm_interact_bwd_bf16_smem", offsetof(CudaApi, fn_v2_interact_bwd_bf16_smem)},
    {"alien_v2_bias_relu_fwd_bf16", offsetof(CudaApi, fn_v2_bias_relu_fwd_bf16)},
    {"alien_v2_relu_bias_bwd_bf16", offsetof(CudaApi, fn_v2_relu_bias_bwd_bf16)},
    {"alien_v2_bce_logits_fwd_bwd_bf16", offsetof(CudaApi, fn_v2_bce_fwd_bwd_bf16)},
    {"alien_v2_adam_step_bf16", offsetof(CudaApi, fn_v2_adam_step_bf16)},
    {"alien_v2_copy_2d_to_3d_bf16", offsetof(CudaApi, fn_v2_copy_2d_to_3d_bf16)},
    {"alien_v2_copy_3d_to_2d_bf16", offsetof(CudaApi, fn_v2_copy_3d_to_2d_bf16)},
    {"alien_v2_copy_2d_slice_bf16", offsetof(CudaApi, fn_v2_copy_2d_slice_bf16)},
    {"alien_v2_copy_2d_slice_scaled_bf16", offsetof(CudaApi, fn_v2_copy_2d_slice_scaled_bf16)},
    {"alien_v2_unpack_sharded_bf16", offsetof(CudaApi, fn_v2_unpack_sharded_bf16)},
};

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
    for (int i = 0; i < 26; ++i) {
        CUfunction *dst = (CUfunction *)((char *)&st->cu + k_rt_rv2_fns[i].off);
        if (st->cu.cuModuleGetFunction(dst, mod, k_rt_rv2_fns[i].name) != CUDA_SUCCESS) {
            st->cu.cuModuleUnload(mod);
            if (errcode) strcpy(errcode, "ERR_CUDA");
            if (errbuf && errsz > 0) snprintf(errbuf, errsz, "cuModuleGetFunction(recsys_v2) failed");
            return false;
        }
    }
    st->cu.recsys_v2_mod = mod;
    return true;
#endif
}

static bool rt_rs2_launch(RtState *st, const W10bRv2Launch *l, void **params, const char *verb, char *errcode,
                          char *errbuf, size_t errsz) {
    CUfunction fn = *(const CUfunction *)((const char *)&st->cu + k_rt_rv2_fns[l->fn_idx].off);
    CUresult r = st->cu.cuLaunchKernel(fn, (unsigned)l->gx, (unsigned)l->gy, (unsigned)l->gz, (unsigned)l->bx,
                                       (unsigned)l->by, (unsigned)l->bz, 0, st->cu.stream, params, NULL);
    if (r != CUDA_SUCCESS) {
        strcpy(errcode, "ERR_CUDA");
        snprintf(errbuf, errsz, "%s failed: %d", verb, r);
        return false;
    }
    st->cuda_launches++;
    return true;
}

static bool rt_rs2_exec_gemm(RtState *st, RtSlot **sl, const W10bRv2Cmd *cmd, const W4cPlan *pl, int64_t rc,
                             char *errcode, char *errbuf, size_t errsz) {
    W10bRv2GemmCfg gc;
    int64_t act = w10b_rv2_gemm_cfg((const uint8_t *)cmd, (int64_t)sizeof(*cmd), (const uint8_t *)pl,
                                    (int64_t)sizeof(*pl), rc, (uint8_t *)&gc, (int64_t)sizeof(gc));
    if (act < 0) {
        strcpy(errcode, "ERR_INVALID_ARG");
        snprintf(errbuf, errsz, "GEMM_INTO_BF16 invalid gemm config");
        return false;
    }
    if (act == 0) return true;
    if (act == 1) {
        if (!rt_cublas_zero_slot(st, sl[2], (size_t)gc.ldc_or_zbytes, errbuf, errsz)) {
            strcpy(errcode, "ERR_CUDA");
            if (errbuf && errsz > 0 && errbuf[0] == '\0') {
                snprintf(errbuf, errsz, "GEMM_INTO_BF16 zero output slot failed");
            }
            return false;
        }
        return true;
    }
    cudaDataType_t dt_ab = gc.dt_ab_f16 ? CUDA_R_16F : CUDA_R_16BF;
    cudaDataType_t dt_c = gc.dt_c_f32 ? CUDA_R_32F : dt_ab;
    float alpha = 1.0f, beta = 0.0f;
    if (st->cublas.cublasSetMathMode) (void)st->cublas.cublasSetMathMode(st->cublas.handle, CUBLAS_DEFAULT_MATH);
    cublasStatus_t status = st->cublas.cublasGemmEx(
        st->cublas.handle, gc.op_b ? CUBLAS_OP_T : CUBLAS_OP_N, gc.op_a ? CUBLAS_OP_T : CUBLAS_OP_N, (int)cmd->a[1],
        (int)cmd->a[0], (int)cmd->a[2], &alpha, (const void *)(uintptr_t)sl[1]->dev_ptr, dt_ab, (int)gc.ldb,
        (const void *)(uintptr_t)sl[0]->dev_ptr, dt_ab, (int)gc.lda, &beta, (void *)(uintptr_t)sl[2]->dev_ptr, dt_c,
        (int)gc.ldc_or_zbytes, CUBLAS_COMPUTE_32F, CUBLAS_GEMM_DEFAULT_TENSOR_OP);
    if (st->cublas.cublasSetMathMode) (void)st->cublas.cublasSetMathMode(st->cublas.handle, CUBLAS_PEDANTIC_MATH);
    if (status != CUBLAS_STATUS_SUCCESS) {
        strcpy(errcode, "ERR_CUDA");
        snprintf(errbuf, errsz, "GEMM_INTO_BF16 cublasGemmEx failed: status=%d", status);
        return false;
    }
    st->cublas_calls++;
    return true;
}

static bool rt_rs2_exec_kernels(RtState *st, const char *verb, const W10bRv2Cmd *cmd, const W4cPlan *pl,
                                const W10bRv2Launch *ls, const CUdeviceptr *dp, float *fv, char *errcode, char *errbuf,
                                size_t errsz) {
    int32_t ia[8];
    for (int i = 0; i < 8; ++i) ia[i] = (int32_t)cmd->a[i];
    uint64_t v0 = pl->v[0];
    int32_t v1 = (int32_t)pl->v[1], fl = (int32_t)pl->flags, mask = ia[6] - 1;
    CUdeviceptr d[12];
    for (int i = 0; i < 12; ++i) d[i] = dp[i];
    if (cmd->vid == 1 || cmd->vid == 2) {
        void *p[13] = {&d[0], &d[1], &d[2], &d[3], &d[4], &ia[0], &ia[1], &ia[2], &ia[3], &ia[4], &ia[5], &v0, &v1};
        return rt_rs2_launch(st, &ls[0], p, verb, errcode, errbuf, errsz);
    }
    if (cmd->vid == 3 || cmd->vid == 4) {
        void *p0[4] = {&d[6], &d[7], &d[9], &ia[6]};
        void *p1[13] = {&d[2], &d[3], &d[4], &d[6], &d[7], &d[8], &d[9], &ia[0], &ia[1], &mask, &v0, &v1, &ia[7]};
        void *p2[11] = {&d[2], &d[3], &d[4], &d[6], &d[7], &d[10], &ia[0], &ia[1], &mask, &v0, &v1};
        void *p3[3] = {&d[11], &d[9], &ia[2]};
        void *p4[11] = {&d[5], &d[4], &d[10], &d[11], &ia[0], &ia[1], &ia[2], &ia[3], &ia[4], &ia[5], &v1};
        void *p5[8] = {&d[0], &d[1], &d[8], &d[11], &d[9], &ia[2], &fv[0], &fv[1]};
        void **ps[6] = {p0, p1, p2, p3, p4, p5};
        for (int i = 0; i < 6; ++i)
            if (!rt_rs2_launch(st, &ls[i], ps[i], verb, errcode, errbuf, errsz)) return false;
        return true;
    }
    if (cmd->vid == 5) {
        void *p[8] = {&d[0], &d[1], &d[2], &d[3], &ia[0], &ia[1], &ia[2], &ia[3]};
        return rt_rs2_launch(st, &ls[0], p, verb, errcode, errbuf, errsz);
    }
    if (cmd->vid == 6) {
        void *p[7] = {&d[0], &d[1], &d[2], &ia[0], &ia[1], &ia[2], &ia[3]};
        return rt_rs2_launch(st, &ls[0], p, verb, errcode, errbuf, errsz);
    }
    if (cmd->vid == 7) {
        void *p[7] = {&d[0], &d[1], &d[2], &ia[0], &ia[1], &ia[2], &fl};
        return rt_rs2_launch(st, &ls[0], p, verb, errcode, errbuf, errsz);
    }
    if (cmd->vid == 8) {
        void *p[8] = {&d[0], &d[1], &d[2], &d[3], &ia[0], &ia[1], &ia[2], &fl};
        return rt_rs2_launch(st, &ls[0], p, verb, errcode, errbuf, errsz);
    }
    if (cmd->vid == 10) {
        if (st->cu.cuMemsetD32Async(d[3], 0, 1, st->cu.stream) != CUDA_SUCCESS) {
            strcpy(errcode, "ERR_CUDA");
            snprintf(errbuf, errsz, "BCE_FWD_BWD_BF16 zero loss failed");
            return false;
        }
        void *p[6] = {&d[0], &d[1], &d[2], &d[3], &ia[0], &fv[0]};
        return rt_rs2_launch(st, &ls[0], p, verb, errcode, errbuf, errsz);
    }
    if (cmd->vid == 11) {
        void *p[14] = {&d[0], &d[1], &d[2], &d[3], &d[4], &d[5], &v0,
                       &fv[0], &fv[1], &fv[2], &fv[3], &fv[4], &ia[0], &fl};
        return rt_rs2_launch(st, &ls[0], p, verb, errcode, errbuf, errsz);
    }
    if (cmd->vid == 12 || cmd->vid == 13) {
        void *p[6] = {&d[0], &d[1], &ia[0], &ia[1], &ia[2], &ia[3]};
        return rt_rs2_launch(st, &ls[0], p, verb, errcode, errbuf, errsz);
    }
    if (cmd->vid == 14) {
        uint64_t uss = (uint64_t)cmd->a[1], uso = (uint64_t)cmd->a[2], uds = (uint64_t)cmd->a[3],
                 udo = (uint64_t)cmd->a[4];
        void *p[9] = {&d[0], &d[1], &ia[0], &uss, &uso, &uds, &udo, &ia[5], &fv[0]};
        return rt_rs2_launch(st, &ls[0], p, verb, errcode, errbuf, errsz);
    }
    void *p[8] = {&d[0], &d[1], &ia[0], &ia[1], &ia[2], &ia[3], &ia[4], &ia[5]};
    return rt_rs2_launch(st, &ls[0], p, verb, errcode, errbuf, errsz);
}

static int rt_cuda_recsys_v2_try_dispatch(RtState *st, const char *verb, char **toks, int ntoks, char *payload,
                                          size_t payload_sz, char *errcode, char *errbuf, size_t errsz) {
    (void)payload_sz;
    payload[0] = '\0';
    int64_t vid = w10b_rv2_classify_verb((const uint8_t *)verb, (int64_t)strlen(verb));
    if (vid == 0) return 0;
    int argc = ntoks - 3;
    char sbuf[512];
    uint32_t spans[48] = {0};
    size_t need = 0;
    for (int i = 0; i < argc && i < 24; ++i) need += toks[3 + i] ? strlen(toks[3 + i]) : 0u;
    char *pbuf = need <= sizeof(sbuf) ? sbuf : (char *)malloc(need ? need : 1u);
    if (!pbuf) {
        strcpy(errcode, "ERR_OOM");
        snprintf(errbuf, errsz, "%s: out of memory", verb);
        return -1;
    }
    size_t pos = 0;
    for (int i = 0; i < argc && i < 24; ++i) {
        size_t l = toks[3 + i] ? strlen(toks[3 + i]) : 0u;
        spans[i * 2] = (uint32_t)pos;
        spans[i * 2 + 1] = (uint32_t)l;
        if (l) memcpy(pbuf + pos, toks[3 + i], l);
        pos += l;
    }
    W10bRv2Cmd cmd;
    W4cReq req;
    int64_t prc = w10b_rv2_parse_cmd(vid, (const uint8_t *)pbuf, (int64_t)pos, (const uint8_t *)spans,
                                     (int64_t)sizeof(spans), argc, (uint8_t *)&cmd, (int64_t)sizeof(cmd),
                                     (uint8_t *)&req, (int64_t)sizeof(req));
    if (pbuf != sbuf) free(pbuf);
    float fv[5] = {1.0f, 0.0f, 0.0f, 0.0f, 0.0f};
    uint32_t fbits[5] = {0};
    if (prc == 0) {
        for (int64_t i = 0; i < cmd.f32_cnt && i < 5; ++i) {
            if (!rt_ext_parse_f32(toks[3 + cmd.f32_start + i], &fv[i])) {
                prc = -1;
                break;
            }
            memcpy(&fbits[i], &fv[i], sizeof(uint32_t));
        }
    }
    if (prc != 0 || (vid == 14 && cmd.f32_cnt == 1 && w10b_rv2_validate_f32(14, (const uint8_t *)fbits, 4) == 0)) {
        strcpy(errcode, "ERR_PARSE");
        snprintf(errbuf, errsz, "%s: invalid argument count or token", verb);
        return -1;
    }
    if (vid == 9) {
        if (!st || !st->is_cuda || !st->cu.loaded || !st->cublas.loaded || !st->cublas.cublasGemmEx) {
            strcpy(errcode, "ERR_NO_CUDA");
            snprintf(errbuf, errsz, "cublasGemmEx not available");
            return -1;
        }
    } else if (!rt_cuda_ensure_recsys_v2_mod(st, errcode, errbuf, errsz)) {
        return -1;
    }
    if (cmd.f32_cnt > 0 && w10b_rv2_validate_f32(vid, (const uint8_t *)fbits, (int64_t)sizeof(fbits)) == 0) {
        strcpy(errcode, "ERR_INVALID_ARG");
        snprintf(errbuf, errsz, "%s: invalid float hyperparameter", verb);
        return -1;
    }
    RtSlot *sl[12] = {0};
    uint64_t sptrs[12] = {0};
    CUdeviceptr dp[12] = {0};
    W4cSlot ws[12];
    for (int64_t i = 0; i < cmd.n_slots && i < 12; ++i) {
        sl[i] = rt_ext_slot(st, toks[3 + i]);
        sptrs[i] = (uint64_t)(uintptr_t)sl[i];
        dp[i] = sl[i] ? sl[i]->dev_ptr : (CUdeviceptr)0;
        ws[i] = w4c_pack_slot(sl[i], false);
    }
    if (w10b_rv2_mark_aliasing(vid, (const uint8_t *)sptrs, (int64_t)sizeof(sptrs), cmd.n_slots, (uint8_t *)ws,
                               (int64_t)sizeof(ws)) != 0) {
        strcpy(errcode, "ERR_INVALID_ARG");
        snprintf(errbuf, errsz, "%s: slot aliasing check failed", verb);
        return -1;
    }
    W4cPlan pl;
    memset(&pl, 0, sizeof(pl));
    int64_t rc = -1;
#ifdef ALIEN_ML_HAVE_W4C_LEAVES
    rc = w4c_rv2_plan_op((const uint8_t *)&req, (int64_t)sizeof(req), (const uint8_t *)ws,
                         (int64_t)((size_t)cmd.n_slots * sizeof(W4cSlot)), (uint8_t *)&pl, (int64_t)sizeof(pl));
    if (rc < 0) {
        strcpy(errcode, "ERR_INVALID_ARG");
        snprintf(errbuf, errsz, "%s: bad dims, slots, or aliasing", verb);
        return -1;
    }
#else
    strcpy(errcode, "ERR_NO_CUDA");
    snprintf(errbuf, errsz, "recsys_v2 requires -DALIEN_ML_HAVE_W4C_LEAVES + rt_w4c_mig_recsysv2_leaves.o");
    return -1;
#endif
    if (vid == 9) return rt_rs2_exec_gemm(st, sl, &cmd, &pl, rc, errcode, errbuf, errsz) ? 1 : -1;
    if (vid == 11 && rc > 0) return 1;
    W10bRv2Launch ls[6];
    if (w10b_rv2_launch_desc(vid, (const uint8_t *)&cmd, (int64_t)sizeof(cmd), (const uint8_t *)&pl,
                             (int64_t)sizeof(pl), (uint8_t *)ls, (int64_t)sizeof(ls)) <= 0) {
        strcpy(errcode, "ERR_INVALID_ARG");
        snprintf(errbuf, errsz, "%s: launch descriptor planning failed", verb);
        return -1;
    }
    return rt_rs2_exec_kernels(st, verb, &cmd, &pl, ls, dp, fv, errcode, errbuf, errsz) ? 1 : -1;
}

#endif /* ALIEN_ML_RT_CUDA_RECSYS_V2_H */
