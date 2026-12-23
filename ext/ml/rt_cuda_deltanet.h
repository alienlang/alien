/*
 * rt_cuda_deltanet.h -- Thin C11 CUDA driver wrapper for Hybrid Gated DeltaNet Linear-Attention,
 * Full Gated Attention (D<=256), Zero-Centered RMSNorm, Gated Shared Expert, and 512-Expert
 * W4A16 MoE Kernels (sm_80+).
 *
 * Pure-CPU validation, overflow-checked shape/stride arithmetic, dtype/alignment/aliasing checks,
 * kernel/grid launch planning, and safetensors MoE expert-name parsing live in freestanding
 * Typed Alien-S (ext/ml/kernels/rt_deltanet_leaves.aln).
 * Wave C8D-1 verb/arity classification, f64->f32 validation, 1/2-pass launch parameter schedule
 * building, and MoE per-expert upload/quant/pack step planning live in
 * ext/ml/kernels/rt_c8d1_ssm_leaves.aln (c8d1_dn_*).
 * Pure-Alien PTX overlay (rt_cuda_deltanet_ptx.h) is emitted at build time by
 * ext/ml/kernels/emit_ml_ptx.aln from ext/ml/kernels/emit_deltanet.aln.
 */
#ifndef ALIEN_ML_RT_CUDA_DELTANET_H
#define ALIEN_ML_RT_CUDA_DELTANET_H

#include <stddef.h>

#ifdef ALIEN_ML_HAVE_GENERATED_PTX
#include "rt_cuda_deltanet_ptx.h"
#endif

#define RT_DN_ERR(code, ...) do { \
    strcpy(errcode, (code)); \
    snprintf(errbuf, errsz, __VA_ARGS__); \
} while (0)

enum { RT_DN_MOE_GROUP = 128 };
_Static_assert(RT_DN_MOE_GROUP == (1u << 7), "c8d1_dn_moe_expert_step uses a 7-bit group shift");

enum {
    RT_DN_FN_ADD_ZCRMSNORM = 0,
    RT_DN_FN_ADD_GATED_SHARED_ZCRMSNORM = 1,
    RT_DN_FN_CONV1D_DECODE = 2,
    RT_DN_FN_CONV1D_PREFILL = 3,
    RT_DN_FN_REC_K128_BF16 = 4,
    RT_DN_FN_REC_K128_F32 = 5,
    RT_DN_FN_REC_K64_BF16 = 6,
    RT_DN_FN_REC_K64_F32 = 7,
    RT_DN_FN_REC_K32_BF16 = 8,
    RT_DN_FN_REC_K32_F32 = 9,
    RT_DN_FN_GATED_RMSNORM = 10,
    RT_DN_FN_QKNORM_PROPE_KV_DEC = 11,
    RT_DN_FN_QKNORM_PROPE_KV_PRE = 12,
    RT_DN_FN_PA_SPLIT_D256 = 13,
    RT_DN_FN_PA_SPLIT_D128 = 14,
    RT_DN_FN_PA_SPLIT_D64 = 15,
    RT_DN_FN_PA_REDUCE_GATE = 16,
    RT_DN_FN_CAUSAL_PRE_D256 = 17,
    RT_DN_FN_CAUSAL_PRE_D128 = 18,
    RT_DN_FN_CAUSAL_PRE_D64 = 19,
    RT_DN_FN_ROUTE_TOPK = 20,
    RT_DN_FN_GROUP_TOKENS = 21,
    RT_DN_FN_GU_DIRECT = 22,
    RT_DN_FN_DN_DIRECT = 23,
    RT_DN_FN_GU_GROUPED = 24,
    RT_DN_FN_DN_GROUPED = 25,
    RT_DN_FN_REDUCE_TOPK = 26,
    RT_DN_FN_ROUTER_GEMV = 27,
    RT_DN_FN_COUNT = 28
};

/* Pinned flat layouts matching struct-layout DnSlot, DnReqHdr, DnPlanOut in rt_deltanet_leaves.aln. */
typedef struct {
    uint64_t slot_id, dev_ptr, nbytes;
    int64_t numel, dtype;
} RtDnSlot;

typedef struct {
    int64_t verb, dims[8];
    RtDnSlot slots[10];
} RtDnPlanReq;

typedef struct {
    int64_t status, nlaunch;
    int64_t fn0, gx0, gy0, bx0;
    int64_t fn1, gx1, gy1, bx1;
    int64_t aux0, aux1, aux2, aux3, aux4, aux5;
} RtDnPlanOut;

typedef struct {
    uint32_t fn, gx, gy, bx, nparams;
    uint8_t tags[36];
} RtDnLaunchPass;

typedef struct {
    uint32_t nlaunches, ua0;
    RtDnLaunchPass pass[2];
    uint8_t pad[8];
} RtDnLaunches;

_Static_assert(sizeof(RtDnSlot) == 40 && offsetof(RtDnSlot, dev_ptr) == 8 && offsetof(RtDnSlot, nbytes) == 16 &&
               offsetof(RtDnSlot, numel) == 24 && offsetof(RtDnSlot, dtype) == 32,
               "RtDnSlot layout must match DnSlot");
_Static_assert(sizeof(RtDnPlanReq) == 472 && offsetof(RtDnPlanReq, dims) == 8 && offsetof(RtDnPlanReq, slots) == 72,
               "RtDnPlanReq layout must match DnReqHdr + 10*DnSlot");
_Static_assert(sizeof(RtDnPlanOut) == 128 && offsetof(RtDnPlanOut, nlaunch) == 8 &&
               offsetof(RtDnPlanOut, fn0) == 16 && offsetof(RtDnPlanOut, fn1) == 48 &&
               offsetof(RtDnPlanOut, aux0) == 80 && offsetof(RtDnPlanOut, aux5) == 120,
               "RtDnPlanOut layout must match DnPlanOut");
_Static_assert(sizeof(RtDnLaunchPass) == 56 && sizeof(RtDnLaunches) == 128 &&
               offsetof(RtDnLaunches, pass) == 8 && offsetof(RtDnLaunchPass, tags) == 20,
               "RtDnLaunches layout must match c8d1_dn_build_launches");

#ifndef ALIEN_ML_HAVE_W2E_LEAVES
#error "rt_cuda_deltanet.h requires -DALIEN_ML_HAVE_W2E_LEAVES and rt_deltanet_leaves.o"
#endif
#ifndef ALIEN_ML_HAVE_C8D1_LEAVES
#error "rt_cuda_deltanet.h requires -DALIEN_ML_HAVE_C8D1_LEAVES and rt_c8d1_ssm_leaves.o"
#endif
extern int64_t dn_as_plan(const uint8_t *req, int64_t req_len, uint8_t *out, int64_t out_len);
extern int64_t dn_as_parse_moe_tensor(const uint8_t *name, int64_t name_len, int64_t layer_idx, int64_t nexp);
extern int64_t c8d1_dn_classify_verb(const uint8_t *verb, int64_t vlen, int64_t ntoks, uint8_t *out, int64_t olen);
extern int64_t c8d1_dn_check_flt(int64_t flt_mode, int64_t dv_bits, uint8_t *out, int64_t olen);
extern int64_t c8d1_dn_build_launches(int64_t vi, const uint8_t *pl, int64_t plen, uint8_t *out, int64_t olen);
extern int64_t c8d1_dn_moe_expert_step(const uint8_t *in, int64_t ilen, uint8_t *out, int64_t olen);

static void rt_dn_pack_slot(RtDnSlot *dst, const RtSlot *s) {
    if (!s) {
        *dst = (RtDnSlot){0, 0, 0, 0, -1};
    } else {
        *dst = (RtDnSlot){(uint64_t)(uintptr_t)s, (uint64_t)s->dev_ptr, (uint64_t)s->nbytes,
                          (int64_t)s->numel, (int64_t)s->dtype};
    }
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

/* Executes stream-ordered launch verbs 1..15 using Alien-S dn_as_plan + c8d1_dn_build_launches. */
static int rt_dn_exec_verb(RtState *st, int vi, const char *verb, const int64_t vspec[5], char **a,
                           char *errcode, char *errbuf, size_t errsz) {
    int nslots = (int)vspec[1], nints = (int)vspec[2], opt_mask = (int)vspec[3], flt_mode = (int)vspec[4];
    RtDnPlanReq req;
    RtDnPlanOut out;
    memset(&req, 0, sizeof(req));
    memset(&out, 0, sizeof(out));
    req.verb = vi;
    for (int i = 0; i < 10; ++i) req.slots[i].dtype = -1;
    CUdeviceptr p[10] = {0};
    uint32_t u[8] = {0};
    float flt = 0.0f;
    for (int i = 0; i < nslots; ++i) {
        RtSlot *s = NULL;
        if (!rt_l3_slot(st, a[i], ((opt_mask >> i) & 1) != 0, &s)) {
            RT_DN_ERR("ERR_INVALID_ARG", "%s: invalid slot argument %d", verb, i);
            return -1;
        }
        rt_dn_pack_slot(&req.slots[i], s);
        p[i] = s ? s->dev_ptr : 0;
    }
    for (int i = 0; i < nints; ++i) {
        int iv = 0;
        if (!rt_parse_int(a[nslots + i], &iv)) {
            RT_DN_ERR("ERR_INVALID_ARG", "%s: invalid integer argument", verb);
            return -1;
        }
        req.dims[i] = iv;
        u[i] = (uint32_t)iv;
    }
    if (flt_mode > 0) {
        char *ep = NULL;
        double dv = strtod(a[nslots + nints], &ep);
        int64_t dvb = 0;
        memcpy(&dvb, &dv, 8);
        uint32_t fb = 0;
        int64_t fok = (ep && !*ep) ? c8d1_dn_check_flt(flt_mode, dvb, (uint8_t *)&fb, 4) : 0;
        req.dims[nints] = fok;
        memcpy(&flt, &fb, 4);
    }
    int64_t rc = dn_as_plan((const uint8_t *)&req, (int64_t)sizeof(req), (uint8_t *)&out, (int64_t)sizeof(out));
    if (rc < 0) {
        RT_DN_ERR("ERR_INVALID_ARG", "%s: %s", verb, rt_dn_err_detail(rc));
        return -1;
    }
    if (!rt_dn_ensure_module(st, errcode, errbuf, errsz)) return -1;
    RtDnLaunches ls = {0};
    if (c8d1_dn_build_launches(vi, (const uint8_t *)&out, sizeof(out), (uint8_t *)&ls, sizeof(ls)) < 0 ||
        !ls.nlaunches || ls.nlaunches > 2 || ls.pass[0].nparams > 20 || ls.pass[1].nparams > 20) {
        RT_DN_ERR("ERR_INVALID_ARG", "invalid DN launch");
        return -1;
    }
    for (uint32_t pi = 0; pi < ls.nlaunches; ++pi) {
        const RtDnLaunchPass *ps = &ls.pass[pi];
        void *pr[20];
        for (uint32_t k = 0; k < ps->nparams; ++k) {
            int cat = ps->tags[k] >> 4, idx = ps->tags[k] & 15;
            if (cat == 1) pr[k] = &p[idx];
            else if (cat == 2) pr[k] = &u[idx];
            else if (cat == 3) pr[k] = &ls.ua0;
            else pr[k] = &flt;
        }
        if (rt_dn_launch(st, (int)ps->fn, ps->gx, ps->gy, ps->bx, pr, errcode, errbuf, errsz) < 0) return -1;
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
        RT_DN_ERR("ERR_INVALID_ARG", "DN_LOAD_MOE_LAYER_W4 expects fid layer E(<=512) I(%%128) D(%%128) pgu sgu pdn sdn");
        return -1;
    }
    RtDnPlanReq req;
    RtDnPlanOut out;
    memset(&req, 0, sizeof(req));
    memset(&out, 0, sizeof(out));
    req.verb = 16;
    req.dims[0] = layer_idx;
    req.dims[1] = E;
    req.dims[2] = I;
    req.dims[3] = D;
    for (int i = 0; i < 10; ++i) req.slots[i].dtype = -1;
    rt_dn_pack_slot(&req.slots[0], pgu);
    rt_dn_pack_slot(&req.slots[1], sgu);
    rt_dn_pack_slot(&req.slots[2], pdn);
    rt_dn_pack_slot(&req.slots[3], sdn);
    int64_t rc = dn_as_plan((const uint8_t *)&req, (int64_t)sizeof(req), (uint8_t *)&out, (int64_t)sizeof(out));
    if (rc < 0) {
        RT_DN_ERR("ERR_INVALID_ARG", "DN_LOAD_MOE_LAYER_W4: %s", rt_dn_err_detail(rc));
        return -1;
    }
    if (!rt_st_ensure_module(st, s, errcode, errbuf, errsz) || !rt_w4t_ensure_module(st, errcode, errbuf, errsz))
        return -1;
    uint32_t uI = (uint32_t)I, uD = (uint32_t)D, u2I = 2u * uI, g32 = RT_DN_MOE_GROUP;
    uint64_t gu_words_e = (uint64_t)out.aux0, dn_words_e = (uint64_t)out.aux1;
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
    for (int e = 0; e < E; ++e) {
        idx_g[e] = -1;
        idx_u[e] = -1;
        idx_d[e] = -1;
    }
    for (uint32_t ti = 0; ok && ti < f->n; ++ti) {
        const char *nm = f->tensors[ti].name;
        if (!nm) continue;
        int64_t m = dn_as_parse_moe_tensor((const uint8_t *)nm, (int64_t)strnlen(nm, RT_ST_MAX_NAME + 1u), layer_idx, E);
        if (m < 0) continue;
        int kind = (int)(m >> 16), eid = (int)(m & 0xffff);
        if (kind == 1) idx_g[eid] = (int)ti;
        else if (kind == 2) idx_u[eid] = (int)ti;
        else if (kind == 3) idx_d[eid] = (int)ti;
    }
    for (int e = 0; ok && e < E; ++e) {
        int idxs[3] = {idx_g[e], idx_u[e], idx_d[e]};
        int64_t min[35] = {
            e, uI, uD, (int64_t)pgu->dev_ptr, (int64_t)sgu->dev_ptr, (int64_t)pdn->dev_ptr, (int64_t)sdn->dev_ptr,
            out.aux0, out.aux1, out.aux2, out.aux3, idxs[0], idxs[1], idxs[2], 0
        };
        const RtStTensor *tt[3] = {NULL, NULL, NULL};
        int sdt[3] = {-1, -1, -1};
        for (int k = 0; k < 3; ++k) {
            if (idxs[k] < 0) continue;
            tt[k] = &f->tensors[idxs[k]];
            int rt_dt = rt_st_dtypes[tt[k]->dtype].rt;
            sdt[k] = rt_dt >= 0 ? rt_st_float_code((RtDtype)rt_dt) : -1;
            int64_t *dst = &min[14 + k * 7];
            dst[0] = tt[k]->rank;
            dst[1] = sdt[k];
            dst[2] = (int64_t)tt[k]->shape[0];
            dst[3] = (int64_t)tt[k]->shape[1];
            dst[4] = (int64_t)f->shards[tt[k]->shard].data_off;
            dst[5] = (int64_t)tt[k]->begin;
            dst[6] = (int64_t)tt[k]->end;
        }
        int64_t mout[12] = {0};
        int64_t src = c8d1_dn_moe_expert_step((const uint8_t *)min, (int64_t)sizeof(min),
                                              (uint8_t *)mout, (int64_t)sizeof(mout));
        if (src == -1) {
            RT_DN_ERR("ERR_NOT_FOUND", "DN_LOAD_MOE_LAYER_W4: missing expert %d weight in layer %d", e, layer_idx);
            ok = false;
            break;
        }
        if (src < 0) {
            RT_DN_ERR("ERR_INVALID_ARG", "DN_LOAD_MOE_LAYER_W4: bad shape/dtype for expert %d layer %d", e, layer_idx);
            ok = false;
            break;
        }
        CUdeviceptr dst_pgu = (CUdeviceptr)(uint64_t)mout[0], dst_sgu = (CUdeviceptr)(uint64_t)mout[1];
        CUdeviceptr dst_pdn = (CUdeviceptr)(uint64_t)mout[2], dst_sdn = (CUdeviceptr)(uint64_t)mout[3];
        uint32_t roff0 = 0u, roffu = uI;
        ok = rt_st_upload(st, s, &f->shards[tt[0]->shard], (uint64_t)mout[4], (uint64_t)mout[5], raw, NULL, errcode, errbuf, errsz);
        if (ok) {
            void *qp[] = {&raw, &sdt[0], &cbuf, &dst_sgu, &uI, &uD, &g32, &roff0, &err};
            ok = rt_st_launch(st, s->fn_quant, (uint64_t)mout[10], qp, errcode, errbuf, errsz) > 0;
        }
        if (ok) ok = rt_st_upload(st, s, &f->shards[tt[1]->shard], (uint64_t)mout[6], (uint64_t)mout[7], raw, NULL, errcode, errbuf, errsz);
        if (ok) {
            void *qp[] = {&raw, &sdt[1], &cbuf, &dst_sgu, &uI, &uD, &g32, &roffu, &err};
            ok = rt_st_launch(st, s->fn_quant, (uint64_t)mout[10], qp, errcode, errbuf, errsz) > 0;
        }
        if (ok) {
            void *pp[] = {&cbuf, &dst_pgu, &u2I, &uD, &uD};
            ok = rt_st_launch(st, st->cu.fn_w4t_pack, gu_words_e, pp, errcode, errbuf, errsz) > 0;
        }
        if (ok) ok = rt_st_upload(st, s, &f->shards[tt[2]->shard], (uint64_t)mout[8], (uint64_t)mout[9], raw, NULL, errcode, errbuf, errsz);
        if (ok) {
            void *qp[] = {&raw, &sdt[2], &cbuf, &dst_sdn, &uD, &uI, &g32, &roff0, &err};
            ok = rt_st_launch(st, s->fn_quant, (uint64_t)mout[11], qp, errcode, errbuf, errsz) > 0;
        }
        if (ok) {
            void *pp[] = {&cbuf, &dst_pdn, &uD, &uI, &uI};
            ok = rt_st_launch(st, st->cu.fn_w4t_pack, dn_words_e, pp, errcode, errbuf, errsz) > 0;
        }
    }
    uint32_t flag = 0;
    if (ok) {
        bool cp = st->cu.cuMemcpyDtoHAsync_v2 && st->cu.cuMemcpyDtoHAsync_v2(&flag, err, 4, st->cu.stream) == CUDA_SUCCESS;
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
    int64_t vspec[5] = {0};
    int64_t vrc = c8d1_dn_classify_verb((const uint8_t *)verb, (int64_t)strnlen(verb, 36u), ntoks,
                                        (uint8_t *)vspec, (int64_t)sizeof(vspec));
    if (vrc == 0) return 0;
    payload[0] = '\0';
    if (vrc == -2) {
        RT_DN_ERR("ERR_PARSE", "unknown DN verb");
        return -1;
    }
    if (vrc < 0) {
        RT_DN_ERR("ERR_PARSE", "%s expects %d arguments", verb, (int)vspec[0]);
        return -1;
    }
    if (!rt_l3_supported(st)) {
        RT_DN_ERR("ERR_UNSUPPORTED", "DN kernels require an sm_80+ NVIDIA CUDA device");
        return -1;
    }
    int vi = (int)(vrc - 1);
    if (vi == 0) {
        return rt_dn_ensure_module(st, errcode, errbuf, errsz) &&
               rt_l3_ensure_module(st, errcode, errbuf, errsz) &&
               rt_w4t_ensure_module(st, errcode, errbuf, errsz) ? 1 : -1;
    }
    if (vi == 16) return rt_dn_load_moe_layer_w4(st, toks + 3, errcode, errbuf, errsz);
    return rt_dn_exec_verb(st, vi, verb, vspec, toks + 3, errcode, errbuf, errsz);
}

#endif /* ALIEN_ML_RT_CUDA_DELTANET_H */
