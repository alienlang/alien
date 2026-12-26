/*
 * rt_cuda_deltanet.h -- Thin C11 CUDA driver wrapper for Hybrid Gated DeltaNet Linear-Attention,
 * Full Gated Attention (D<=256), Zero-Centered RMSNorm, Gated Shared Expert, and 512-Expert
 * W4A16 MoE Kernels (sm_80+).
 *
 * Verb classification, pure-CPU validation, overflow-checked shape/stride arithmetic, dtype/alignment/
 * aliasing checks, kernel/grid/argument launch packing, and safetensors MoE expert planning live in
 * freestanding Typed Alien-S (ext/ml/kernels/rt_deltanet_leaves.aln).
 * Pure-Alien PTX overlay (rt_cuda_deltanet_ptx.h) is emitted at build time by
 * ext/ml/kernels/emit_ml_ptx.aln from ext/ml/kernels/emit_deltanet.aln.
 */
#ifndef ALIEN_ML_RT_CUDA_DELTANET_H
#define ALIEN_ML_RT_CUDA_DELTANET_H

#include <stddef.h>

#ifdef ALIEN_ML_HAVE_GENERATED_PTX
#include "rt_cuda_deltanet_ptx.h"
#endif

#define RT_DN_ERR(code, ...) do { strcpy(errcode, (code)); snprintf(errbuf, errsz, __VA_ARGS__); } while (0)

enum {
    RT_DN_FN_ADD_ZCRMSNORM = 0, RT_DN_FN_ADD_GATED_SHARED_ZCRMSNORM = 1,
    RT_DN_FN_CONV1D_DECODE = 2, RT_DN_FN_CONV1D_PREFILL = 3,
    RT_DN_FN_REC_K128_BF16 = 4, RT_DN_FN_REC_K128_F32 = 5,
    RT_DN_FN_REC_K64_BF16 = 6, RT_DN_FN_REC_K64_F32 = 7,
    RT_DN_FN_REC_K32_BF16 = 8, RT_DN_FN_REC_K32_F32 = 9,
    RT_DN_FN_GATED_RMSNORM = 10, RT_DN_FN_QKNORM_PROPE_KV_DEC = 11,
    RT_DN_FN_QKNORM_PROPE_KV_PRE = 12, RT_DN_FN_PA_SPLIT_D256 = 13,
    RT_DN_FN_PA_SPLIT_D128 = 14, RT_DN_FN_PA_SPLIT_D64 = 15,
    RT_DN_FN_PA_REDUCE_GATE = 16, RT_DN_FN_CAUSAL_PRE_D256 = 17,
    RT_DN_FN_CAUSAL_PRE_D128 = 18, RT_DN_FN_CAUSAL_PRE_D64 = 19,
    RT_DN_FN_ROUTE_TOPK = 20, RT_DN_FN_GROUP_TOKENS = 21,
    RT_DN_FN_GU_DIRECT = 22, RT_DN_FN_DN_DIRECT = 23,
    RT_DN_FN_GU_GROUPED = 24, RT_DN_FN_DN_GROUPED = 25,
    RT_DN_FN_REDUCE_TOPK = 26, RT_DN_FN_ROUTER_GEMV = 27,
    RT_DN_FN_COUNT = 28
};

/* Pinned flat layouts matching ext/ml/kernels/rt_deltanet_leaves.aln. */
typedef struct { uint64_t slot_id, dev_ptr, nbytes; int64_t numel, dtype; } RtDnSlot;
typedef struct { int64_t verb, dims[8]; RtDnSlot slots[10]; } RtDnPlanReq;
typedef struct {
    int64_t status, nlaunch, fn0, gx0, gy0, bx0, fn1, gx1, gy1, bx1;
    int64_t aux0, aux1, aux2, aux3, aux4, aux5;
} RtDnPlanOut;
typedef struct { int64_t nargs, nslots, nints, opt_mask, flt_mode; } RtDnVerbSpec;
typedef struct { uint64_t fn, gx, gy, bx, nargs, args[18]; } RtDnLaunchStep;
typedef struct {
    int64_t e, nexp, idim, dim, tg_rank, tg_s0, tg_s1, sg_dt, tu_rank, tu_s0, tu_s1, su_dt;
    int64_t td_rank, td_s0, td_s1, sd_dt;
    uint64_t pgu_base, sgu_base, pdn_base, sdn_base, gu_words_e, dn_words_e, gu_sc_e, dn_sc_e;
} RtDnMoeExpIn;
typedef struct { uint64_t dst_pgu, dst_sgu, dst_pdn, dst_sdn, gu_qwork, dn_qwork; } RtDnMoeExpOut;

#define O(T, f, o) (offsetof(T, f) == (o))
_Static_assert(__BYTE_ORDER__ == __ORDER_LITTLE_ENDIAN__ && RT_DN_FN_COUNT == 28, "DN endian/fn ABI");
_Static_assert(sizeof(RtDnSlot) == 40 && O(RtDnSlot, slot_id, 0) && O(RtDnSlot, dev_ptr, 8) &&
               O(RtDnSlot, nbytes, 16) && O(RtDnSlot, numel, 24) && O(RtDnSlot, dtype, 32) &&
               sizeof(RtDnPlanReq) == 472 && O(RtDnPlanReq, verb, 0) && O(RtDnPlanReq, dims, 8) &&
               O(RtDnPlanReq, slots, 72) && sizeof(RtDnPlanOut) == 128 && O(RtDnPlanOut, status, 0) &&
               O(RtDnPlanOut, nlaunch, 8) && O(RtDnPlanOut, fn0, 16) && O(RtDnPlanOut, gx0, 24) &&
               O(RtDnPlanOut, gy0, 32) && O(RtDnPlanOut, bx0, 40) && O(RtDnPlanOut, fn1, 48) &&
               O(RtDnPlanOut, gx1, 56) && O(RtDnPlanOut, gy1, 64) && O(RtDnPlanOut, bx1, 72) &&
               O(RtDnPlanOut, aux0, 80) && O(RtDnPlanOut, aux1, 88) && O(RtDnPlanOut, aux2, 96) &&
               O(RtDnPlanOut, aux3, 104) && O(RtDnPlanOut, aux4, 112) && O(RtDnPlanOut, aux5, 120),
               "RtDnPlan ABI");
_Static_assert(sizeof(RtDnVerbSpec) == 40 && O(RtDnVerbSpec, nargs, 0) && O(RtDnVerbSpec, nslots, 8) &&
               O(RtDnVerbSpec, nints, 16) && O(RtDnVerbSpec, opt_mask, 24) && O(RtDnVerbSpec, flt_mode, 32) &&
               sizeof(RtDnLaunchStep) == 184 && O(RtDnLaunchStep, fn, 0) && O(RtDnLaunchStep, gx, 8) &&
               O(RtDnLaunchStep, gy, 16) && O(RtDnLaunchStep, bx, 24) && O(RtDnLaunchStep, nargs, 32) &&
               O(RtDnLaunchStep, args, 40) && sizeof(RtDnMoeExpOut) == 48 && O(RtDnMoeExpOut, dst_pgu, 0) &&
               O(RtDnMoeExpOut, dst_sgu, 8) && O(RtDnMoeExpOut, dst_pdn, 16) && O(RtDnMoeExpOut, dst_sdn, 24) &&
               O(RtDnMoeExpOut, gu_qwork, 32) && O(RtDnMoeExpOut, dn_qwork, 40), "RtDnSched/MoeOut ABI");
_Static_assert(sizeof(RtDnMoeExpIn) == 192 && O(RtDnMoeExpIn, e, 0) && O(RtDnMoeExpIn, nexp, 8) &&
               O(RtDnMoeExpIn, idim, 16) && O(RtDnMoeExpIn, dim, 24) && O(RtDnMoeExpIn, tg_rank, 32) &&
               O(RtDnMoeExpIn, tg_s0, 40) && O(RtDnMoeExpIn, tg_s1, 48) && O(RtDnMoeExpIn, sg_dt, 56) &&
               O(RtDnMoeExpIn, tu_rank, 64) && O(RtDnMoeExpIn, tu_s0, 72) && O(RtDnMoeExpIn, tu_s1, 80) &&
               O(RtDnMoeExpIn, su_dt, 88) && O(RtDnMoeExpIn, td_rank, 96) && O(RtDnMoeExpIn, td_s0, 104) &&
               O(RtDnMoeExpIn, td_s1, 112) && O(RtDnMoeExpIn, sd_dt, 120) && O(RtDnMoeExpIn, pgu_base, 128) &&
               O(RtDnMoeExpIn, sgu_base, 136) && O(RtDnMoeExpIn, pdn_base, 144) && O(RtDnMoeExpIn, sdn_base, 152) &&
               O(RtDnMoeExpIn, gu_words_e, 160) && O(RtDnMoeExpIn, dn_words_e, 168) &&
               O(RtDnMoeExpIn, gu_sc_e, 176) && O(RtDnMoeExpIn, dn_sc_e, 184), "RtDnMoeExpIn ABI");
#undef O

#ifndef ALIEN_ML_HAVE_W2E_LEAVES
#error "rt_cuda_deltanet.h requires -DALIEN_ML_HAVE_W2E_LEAVES and rt_deltanet_leaves.o"
#endif
extern int64_t dn_as_plan(const uint8_t *req_base, int64_t req_len, uint8_t *out_base, int64_t out_len);
extern int64_t dn_as_parse_moe_tensor(const uint8_t *name_base, int64_t name_len, int64_t layer_idx, int64_t nexp);
extern int64_t dn_as_classify_verb(const uint8_t *verb_base, int64_t verb_len, int64_t ntoks,
                                   uint8_t *out_base, int64_t out_len);
extern int64_t dn_as_pack_launches(const uint8_t *req_base, int64_t req_len,
                                   const uint8_t *plan_base, int64_t plan_len,
                                   int64_t flt_bits, uint8_t *out_base, int64_t out_len);
extern int64_t dn_as_moe_expert_plan(const uint8_t *in_base, int64_t in_len, uint8_t *out_base, int64_t out_len);

static void rt_dn_pack_slot(RtDnSlot *dst, const RtSlot *s) {
    if (!s) *dst = (RtDnSlot){ 0, 0, 0, 0, -1 };
    else *dst = (RtDnSlot){ (uint64_t)(uintptr_t)s, (uint64_t)s->dev_ptr, (uint64_t)s->nbytes,
                            (int64_t)s->numel, (int64_t)s->dtype };
}

static bool rt_dn_ensure_module(RtState *st, char *errcode, char *errbuf, size_t errsz) {
    if (st->cu.dn_mod) return true;
    if (!rt_l3_supported(st)) {
        RT_DN_ERR("ERR_UNSUPPORTED", "DN kernels require an sm_80+ NVIDIA CUDA device");
        return false;
    }
    if (st->cu.is_capturing) {
        RT_DN_ERR("ERR_INVALID_ARG", "DN_PREPARE must be called before CUDA Graph capture");
        return false;
    }
#ifndef ALIEN_ML_HAVE_GENERATED_PTX
    RT_DN_ERR("ERR_NO_CUDA", "deltanet built without generated PTX overlay");
    return false;
#else
    static const char *const names[RT_DN_FN_COUNT] = {
        "dn_add_zcrmsnorm_bf16", "dn_add_gated_shared_zcrmsnorm_bf16",
        "dn_conv1d_silu_decode", "dn_conv1d_silu_prefill",
        "dn_recurrence_k128_bf16", "dn_recurrence_k128_f32",
        "dn_recurrence_k64_bf16", "dn_recurrence_k64_f32",
        "dn_recurrence_k32_bf16", "dn_recurrence_k32_f32",
        "dn_gated_rmsnorm_bf16", "dn_gated_qknorm_prope_kv_decode",
        "dn_gated_qknorm_prope_kv_prefill", "dn_pa_split_d256",
        "dn_pa_split_d128", "dn_pa_split_d64", "dn_pa_reduce_gate_bf16",
        "dn_causal_prefill_d256", "dn_causal_prefill_d128", "dn_causal_prefill_d64",
        "dn_moe_route_topk_f32", "dn_moe_group_tokens",
        "dn_moe_w4_gate_up_silu_direct", "dn_moe_w4_down_acc_direct",
        "dn_moe_w4_gate_up_silu_grouped", "dn_moe_w4_down_grouped",
        "dn_moe_reduce_topk_bf16", "dn_moe_router_gemv"
    };
    CUmodule mod = NULL;
    CUresult r = st->cu.cuModuleLoadDataEx(&mod, RT_DN_PTX, 0, NULL, NULL);
    if (r != CUDA_SUCCESS || !mod) {
        RT_DN_ERR("ERR_CUDA", "loading DN PTX module failed: %d", r);
        return false;
    }
    CUfunction fn[RT_DN_FN_COUNT];
    for (int i = 0; i < RT_DN_FN_COUNT; ++i) {
        r = st->cu.cuModuleGetFunction(&fn[i], mod, names[i]);
        if (r != CUDA_SUCCESS || !fn[i]) {
            st->cu.cuModuleUnload(mod);
            RT_DN_ERR("ERR_CUDA", "missing DN kernel %s: %d", names[i], r);
            return false;
        }
    }
    st->cu.dn_mod = mod;
    memcpy(st->cu.dn_fn, fn, sizeof(fn));
    return true;
#endif
}

static int rt_dn_launch(RtState *st, int fn, unsigned gx, unsigned gy, unsigned bx, void **params,
                        char *errcode, char *errbuf, size_t errsz) {
    CUresult r = st->cu.cuLaunchKernel(st->cu.dn_fn[fn], gx, gy, 1u, bx, 1u, 1u, 0, st->cu.stream, params, NULL);
    if (r != CUDA_SUCCESS) {
        RT_DN_ERR("ERR_CUDA", "DN kernel %d launch failed: %d", fn, r);
        return -1;
    }
    st->cuda_launches++;
    return 1;
}

static const char *rt_dn_err_detail(int64_t status) {
    switch (status) {
        case -2: return "dtype/shape/alignment mismatch";
        case -3: return "output aliasing error";
        case -4: return "grid or cache count overflow";
        case -5: return "invalid grouped workspace";
        default: return "invalid args";
    }
}

/* Executes stream-ordered launch verbs 1..15 using Alien-S dn_as_plan + dn_as_pack_launches. */
static int rt_dn_exec_verb(RtState *st, int vi, const char *verb, const RtDnVerbSpec *sp, char **a,
                           char *errcode, char *errbuf, size_t errsz) {
    RtDnPlanReq req;
    RtDnPlanOut out;
    memset(&req, 0, sizeof(req));
    memset(&out, 0, sizeof(out));
    req.verb = vi;
    for (int i = 0; i < 10; ++i) req.slots[i].dtype = -1;
    uint32_t flt_bits = 0;
    for (int i = 0; i < (int)sp->nslots; ++i) {
        RtSlot *s = NULL;
        if (!rt_l3_slot(st, a[i], (((uint64_t)sp->opt_mask >> i) & 1u) != 0, &s)) {
            RT_DN_ERR("ERR_INVALID_ARG", "%s: invalid slot argument %d", verb, i);
            return -1;
        }
        rt_dn_pack_slot(&req.slots[i], s);
    }
    for (int i = 0; i < (int)sp->nints; ++i) {
        int iv = 0;
        if (!rt_parse_int(a[sp->nslots + i], &iv)) {
            RT_DN_ERR("ERR_INVALID_ARG", "%s: invalid integer argument", verb);
            return -1;
        }
        req.dims[i] = iv;
    }
    if (sp->flt_mode > 0) {
        char *ep = NULL;
        double dv = strtod(a[sp->nslots + sp->nints], &ep);
        bool ok = ep && !*ep && isfinite(dv) && (sp->flt_mode == 1 ? dv >= 0.0 : dv > 0.0);
        req.dims[sp->nints] = ok ? 1 : 0;
        float flt = (float)dv;
        memcpy(&flt_bits, &flt, sizeof(flt_bits));
    }
    int64_t rc = dn_as_plan((const uint8_t *)&req, (int64_t)sizeof(req), (uint8_t *)&out, (int64_t)sizeof(out));
    if (rc < 0) {
        RT_DN_ERR("ERR_INVALID_ARG", "%s: %s", verb, rt_dn_err_detail(rc));
        return -1;
    }
    RtDnLaunchStep steps[2];
    int64_t nl = dn_as_pack_launches((const uint8_t *)&req, (int64_t)sizeof(req), (const uint8_t *)&out,
                                     (int64_t)sizeof(out), (int64_t)flt_bits, (uint8_t *)steps, (int64_t)sizeof(steps));
    if (nl < 1 || nl > 2) {
        RT_DN_ERR("ERR_INVALID_ARG", "%s: invalid args", verb);
        return -1;
    }
    if (!rt_dn_ensure_module(st, errcode, errbuf, errsz)) return -1;
    for (int64_t li = 0; li < nl; ++li) {
        if (steps[li].fn >= RT_DN_FN_COUNT) {
            RT_DN_ERR("ERR_INVALID_ARG", "%s: invalid args", verb);
            return -1;
        }
        void *pr[18];
        for (int j = 0; j < 18; ++j) pr[j] = &steps[li].args[j];
        if (rt_dn_launch(st, (int)steps[li].fn, (unsigned)steps[li].gx, (unsigned)steps[li].gy,
                         (unsigned)steps[li].bx, pr, errcode, errbuf, errsz) < 0)
            return -1;
    }
    return 1;
}

/* DN_LOAD_MOE_LAYER_W4 fid layer_idx E I D gu_packed gu_scales dn_packed dn_scales (E <= 512) */
static int rt_dn_load_moe_layer_w4(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    if (st->cu.is_capturing) {
        RT_DN_ERR("ERR_CAPTURE", "DN_LOAD_MOE_LAYER_W4 cannot run during CUDA Graph capture");
        return -1;
    }
    RtStState *s = rt_st_state(st);
    RtStFile *f = s ? rt_st_file(s, a[0]) : NULL;
    int layer_idx = 0, E = 0, I = 0, D = 0;
    RtSlot *pgu = NULL, *sgu = NULL, *pdn = NULL, *sdn = NULL;
    if (!f || !rt_parse_int(a[1], &layer_idx) || !rt_parse_int(a[2], &E) ||
        !rt_parse_int(a[3], &I) || !rt_parse_int(a[4], &D) ||
        !rt_l3_slot(st, a[5], false, &pgu) || !rt_l3_slot(st, a[6], false, &sgu) ||
        !rt_l3_slot(st, a[7], false, &pdn) || !rt_l3_slot(st, a[8], false, &sdn)) {
        RT_DN_ERR("ERR_INVALID_ARG",
                  "DN_LOAD_MOE_LAYER_W4 expects fid layer E(<=512) I(%%128) D(%%128) pgu sgu pdn sdn");
        return -1;
    }
    RtDnPlanReq req;
    RtDnPlanOut out;
    memset(&req, 0, sizeof(req));
    memset(&out, 0, sizeof(out));
    req.verb = 16;
    req.dims[0] = layer_idx; req.dims[1] = E; req.dims[2] = I; req.dims[3] = D;
    for (int i = 0; i < 10; ++i) req.slots[i].dtype = -1;
    rt_dn_pack_slot(&req.slots[0], pgu); rt_dn_pack_slot(&req.slots[1], sgu);
    rt_dn_pack_slot(&req.slots[2], pdn); rt_dn_pack_slot(&req.slots[3], sdn);
    int64_t rc = dn_as_plan((const uint8_t *)&req, (int64_t)sizeof(req), (uint8_t *)&out, (int64_t)sizeof(out));
    if (rc < 0) {
        RT_DN_ERR("ERR_INVALID_ARG", "DN_LOAD_MOE_LAYER_W4: %s", rt_dn_err_detail(rc));
        return -1;
    }
    if (!rt_st_ensure_module(st, s, errcode, errbuf, errsz) || !rt_w4t_ensure_module(st, errcode, errbuf, errsz))
        return -1;
    uint32_t uI = (uint32_t)I, uD = (uint32_t)D, u2I = 2u * uI, g32 = 128u;
    uint64_t gu_words_e = (uint64_t)out.aux0, dn_words_e = (uint64_t)out.aux1;
    uint64_t gu_sc_e = (uint64_t)out.aux2, dn_sc_e = (uint64_t)out.aux3;
    CUdeviceptr raw = 0, cbuf = 0, err = 0;
    size_t raw_alloc = 0, cbuf_alloc = 0, err_alloc = 0;
    bool ok = rt_cuda_alloc_dev(st, (size_t)out.aux4, &raw, &raw_alloc) &&
              rt_cuda_alloc_dev(st, (size_t)((uint64_t)out.aux5 * 4u), &cbuf, &cbuf_alloc) &&
              rt_cuda_alloc_dev(st, 4, &err, &err_alloc);
    if (!ok) RT_DN_ERR("ERR_OOM", "DN_LOAD_MOE_LAYER_W4: temporary device buffer allocation failed");
    if (ok && st->cu.cuMemsetD32Async(err, 0u, 1, st->cu.stream) != CUDA_SUCCESS) {
        RT_DN_ERR("ERR_CUDA", "DN_LOAD_MOE_LAYER_W4: cuMemsetD32Async failed");
        ok = false;
    }
    /* Single O(ntensors) scan via Alien-S dn_as_parse_moe_tensor to index all E experts. */
    int idx_g[512], idx_u[512], idx_d[512];
    for (int e = 0; e < E; ++e) { idx_g[e] = -1; idx_u[e] = -1; idx_d[e] = -1; }
    for (uint32_t ti = 0; ok && ti < f->n; ++ti) {
        const char *nm = f->tensors[ti].name;
        if (!nm) continue;
        int64_t m = dn_as_parse_moe_tensor((const uint8_t *)nm, (int64_t)strlen(nm), layer_idx, E);
        if (m < 0) continue;
        int kind = (int)(m >> 16), eid = (int)(m & 0xffff);
        if (kind == 1) idx_g[eid] = (int)ti;
        else if (kind == 2) idx_u[eid] = (int)ti;
        else if (kind == 3) idx_d[eid] = (int)ti;
    }
    for (int e = 0; ok && e < E; ++e) {
        int ig = idx_g[e], iu = idx_u[e], id = idx_d[e];
        if (ig < 0 || iu < 0 || id < 0) {
            RT_DN_ERR("ERR_NOT_FOUND", "DN_LOAD_MOE_LAYER_W4: missing expert %d weight in layer %d", e, layer_idx);
            ok = false; break;
        }
        const RtStTensor *tg = &f->tensors[ig], *tu = &f->tensors[iu], *td = &f->tensors[id];
        int rtg = rt_st_dtypes[tg->dtype].rt, rtu = rt_st_dtypes[tu->dtype].rt, rtd = rt_st_dtypes[td->dtype].rt;
        int sg_dt = rtg >= 0 ? rt_st_float_code((RtDtype)rtg) : -1;
        int su_dt = rtu >= 0 ? rt_st_float_code((RtDtype)rtu) : -1;
        int sd_dt = rtd >= 0 ? rt_st_float_code((RtDtype)rtd) : -1;
        RtDnMoeExpIn ein = {
            e, E, I, D, tg->rank, (int64_t)tg->shape[0], (int64_t)tg->shape[1], sg_dt,
            tu->rank, (int64_t)tu->shape[0], (int64_t)tu->shape[1], su_dt,
            td->rank, (int64_t)td->shape[0], (int64_t)td->shape[1], sd_dt,
            (uint64_t)pgu->dev_ptr, (uint64_t)sgu->dev_ptr, (uint64_t)pdn->dev_ptr, (uint64_t)sdn->dev_ptr,
            gu_words_e, dn_words_e, gu_sc_e, dn_sc_e
        };
        RtDnMoeExpOut eout = { 0 };
        if (dn_as_moe_expert_plan((const uint8_t *)&ein, (int64_t)sizeof(ein),
                                  (uint8_t *)&eout, (int64_t)sizeof(eout)) < 0) {
            RT_DN_ERR("ERR_INVALID_ARG", "DN_LOAD_MOE_LAYER_W4: bad shape/dtype for expert %d layer %d", e, layer_idx);
            ok = false; break;
        }
        CUdeviceptr dst_pgu = (CUdeviceptr)eout.dst_pgu, dst_sgu = (CUdeviceptr)eout.dst_sgu;
        CUdeviceptr dst_pdn = (CUdeviceptr)eout.dst_pdn, dst_sdn = (CUdeviceptr)eout.dst_sdn;
        const RtStShard *shg = &f->shards[tg->shard], *shu = &f->shards[tu->shard], *shd = &f->shards[td->shard];
        uint32_t roff0 = 0u, roffu = uI;
        ok = rt_st_upload(st, s, shg, shg->data_off + tg->begin, tg->end - tg->begin, raw, NULL,
                          errcode, errbuf, errsz);
        if (ok) { void *qp[] = { &raw, &sg_dt, &cbuf, &dst_sgu, &uI, &uD, &g32, &roff0, &err };
                  ok = rt_st_launch(st, s->fn_quant, eout.gu_qwork, qp, errcode, errbuf, errsz) > 0; }
        if (ok) ok = rt_st_upload(st, s, shu, shu->data_off + tu->begin, tu->end - tu->begin, raw, NULL,
                                  errcode, errbuf, errsz);
        if (ok) { void *qp[] = { &raw, &su_dt, &cbuf, &dst_sgu, &uI, &uD, &g32, &roffu, &err };
                  ok = rt_st_launch(st, s->fn_quant, eout.gu_qwork, qp, errcode, errbuf, errsz) > 0; }
        if (ok) { void *pp[] = { &cbuf, &dst_pgu, &u2I, &uD, &uD };
                  ok = rt_st_launch(st, st->cu.fn_w4t_pack, gu_words_e, pp, errcode, errbuf, errsz) > 0; }
        if (ok) ok = rt_st_upload(st, s, shd, shd->data_off + td->begin, td->end - td->begin, raw, NULL,
                                  errcode, errbuf, errsz);
        if (ok) { void *qp[] = { &raw, &sd_dt, &cbuf, &dst_sdn, &uD, &uI, &g32, &roff0, &err };
                  ok = rt_st_launch(st, s->fn_quant, eout.dn_qwork, qp, errcode, errbuf, errsz) > 0; }
        if (ok) { void *pp[] = { &cbuf, &dst_pdn, &uD, &uI, &uI };
                  ok = rt_st_launch(st, st->cu.fn_w4t_pack, dn_words_e, pp, errcode, errbuf, errsz) > 0; }
    }
    uint32_t flag = 0;
    if (ok) {
        bool cp = st->cu.cuMemcpyDtoHAsync_v2 &&
                  st->cu.cuMemcpyDtoHAsync_v2(&flag, err, 4, st->cu.stream) == CUDA_SUCCESS;
        CUresult sr = cp ? rt_cuda_sync(st) : CUDA_SUCCESS;
        if (!cp || sr != CUDA_SUCCESS) {
            st->poisoned = true;
            RT_DN_ERR("ERR_SESSION_POISONED", "DN_LOAD_MOE_LAYER_W4: error-flag readback failed");
            ok = false;
        } else if (flag) {
            RT_DN_ERR("ERR_INVALID_ARG", "DN_LOAD_MOE_LAYER_W4: non-finite expert weights in layer %d", layer_idx);
            ok = false;
        }
    } else if (!st->poisoned && (raw || cbuf || err)) {
        (void)rt_cuda_sync(st);
    }
    if (raw) rt_cuda_free_dev(st, raw, raw_alloc);
    if (cbuf) rt_cuda_free_dev(st, cbuf, cbuf_alloc);
    if (err) rt_cuda_free_dev(st, err, err_alloc);
    if (ok) s->tensors_loaded += (uint64_t)(uint32_t)E * 3u;
    return ok ? 1 : -1;
}

/* Returns 1 handled OK, -1 handled error, 0 not a DN_ verb. */
static int rt_cuda_deltanet_try_dispatch(RtState *st, const char *verb, char **toks, int ntoks,
                                         char *payload, size_t psz, char *errcode, char *errbuf, size_t errsz) {
    (void)psz;
    RtDnVerbSpec sp = { 0 };
    int64_t vid = dn_as_classify_verb((const uint8_t *)verb, (int64_t)strlen(verb), ntoks,
                                      (uint8_t *)&sp, (int64_t)sizeof(sp));
    if (vid == 0) return 0;
    payload[0] = '\0';
    if (vid == -1) { RT_DN_ERR("ERR_PARSE", "unknown DN verb"); return -1; }
    if (vid <= -10) { RT_DN_ERR("ERR_PARSE", "%s expects %d arguments", verb, (int)(-vid - 10)); return -1; }
    if (vid < 1 || vid > 17) { RT_DN_ERR("ERR_PARSE", "unknown DN verb"); return -1; }
    if (!rt_l3_supported(st)) {
        RT_DN_ERR("ERR_UNSUPPORTED", "DN kernels require an sm_80+ NVIDIA CUDA device");
        return -1;
    }
    int vi = (int)(vid - 1);
    if (vi == 0) {
        return rt_dn_ensure_module(st, errcode, errbuf, errsz) &&
               rt_l3_ensure_module(st, errcode, errbuf, errsz) &&
               rt_w4t_ensure_module(st, errcode, errbuf, errsz) ? 1 : -1;
    }
    if (vi == 16) return rt_dn_load_moe_layer_w4(st, toks + 3, errcode, errbuf, errsz);
    return rt_dn_exec_verb(st, vi, verb, &sp, toks + 3, errcode, errbuf, errsz);
}

#endif /* ALIEN_ML_RT_CUDA_DELTANET_H */
