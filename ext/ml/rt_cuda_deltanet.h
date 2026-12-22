/*
 * rt_cuda_deltanet.h -- Thin C11 CUDA driver wrapper for Hybrid Gated DeltaNet Linear-Attention,
 * Full Gated Attention (D<=256), Zero-Centered RMSNorm, Gated Shared Expert, and 512-Expert
 * W4A16 MoE Kernels (sm_80+).
 *
 * Pure-CPU validation, overflow-checked shape/stride arithmetic, dtype/alignment/aliasing checks,
 * kernel/grid launch planning, and safetensors MoE expert-name parsing live in freestanding
 * Typed Alien-S (ext/ml/kernels/rt_deltanet_leaves.aln).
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

_Static_assert(sizeof(RtDnSlot) == 40 && offsetof(RtDnSlot, dev_ptr) == 8 && offsetof(RtDnSlot, nbytes) == 16 &&
               offsetof(RtDnSlot, numel) == 24 && offsetof(RtDnSlot, dtype) == 32,
               "RtDnSlot layout must match DnSlot");
_Static_assert(sizeof(RtDnPlanReq) == 472 && offsetof(RtDnPlanReq, dims) == 8 && offsetof(RtDnPlanReq, slots) == 72,
               "RtDnPlanReq layout must match DnReqHdr + 10*DnSlot");
_Static_assert(sizeof(RtDnPlanOut) == 128 && offsetof(RtDnPlanOut, nlaunch) == 8 &&
               offsetof(RtDnPlanOut, fn0) == 16 && offsetof(RtDnPlanOut, fn1) == 48 &&
               offsetof(RtDnPlanOut, aux0) == 80 && offsetof(RtDnPlanOut, aux5) == 120,
               "RtDnPlanOut layout must match DnPlanOut");

#ifndef ALIEN_ML_HAVE_W2E_LEAVES
#error "rt_cuda_deltanet.h requires -DALIEN_ML_HAVE_W2E_LEAVES and rt_deltanet_leaves.o"
#endif
extern int64_t dn_as_plan(const uint8_t *req, int64_t req_len, uint8_t *out, int64_t out_len);
extern int64_t dn_as_parse_moe_tensor(const uint8_t *name, int64_t name_len, int64_t layer_idx, int64_t nexp);

static void rt_dn_pack_slot(RtDnSlot *dst, const RtSlot *s) {
    if (!s) {
        dst->slot_id = 0; dst->dev_ptr = 0; dst->nbytes = 0; dst->numel = 0; dst->dtype = -1;
    } else {
        dst->slot_id = (uint64_t)(uintptr_t)s;
        dst->dev_ptr = (uint64_t)s->dev_ptr;
        dst->nbytes = (uint64_t)s->nbytes;
        dst->numel = (int64_t)s->numel;
        dst->dtype = (int64_t)s->dtype;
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

typedef struct {
    const char *name;
    uint8_t nargs, nslots, nints;
    uint16_t opt_mask;
    int8_t flt_mode; /* 0=none, 1=eps >= 0, 2=scale > 0 */
} RtDnVerbSpec;

static const RtDnVerbSpec rt_dn_verbs[] = {
    {"DN_PREPARE", 0, 0, 0, 0, 0},
    {"DN_ADD_ZCRMSNORM_BF16", 8, 5, 2, 0x0Au, 1},
    {"DN_ADD_GATED_SHARED_ZCRMSNORM_BF16", 11, 8, 2, 0x5Cu, 1},
    {"DN_CONV1D_SILU_DECODE", 11, 5, 6, 0x10u, 0},
    {"DN_CONV1D_SILU_PREFILL", 12, 4, 8, 0x00u, 0},
    {"DN_RECURRENCE_STEP", 14, 7, 7, 0x40u, 0},
    {"DN_GATED_RMSNORM_BF16", 10, 4, 5, 0x00u, 1},
    {"DN_GATED_QKNORM_PROPE_KV_DECODE", 16, 9, 6, 0x00u, 1},
    {"DN_GATED_QKNORM_PROPE_KV_PREFILL", 17, 9, 7, 0x00u, 1},
    {"DN_PAGED_ATTN_GATED_DECODE", 18, 10, 7, 0x02u, 2},
    {"DN_CAUSAL_ATTN_GATED_PREFILL", 14, 6, 7, 0x02u, 2},
    {"DN_MOE_ROUTER_GEMV_BF16", 6, 3, 3, 0x00u, 0},
    {"DN_MOE_ROUTE_TOPK", 7, 3, 4, 0x00u, 0},
    {"DN_MOE_GROUP", 6, 3, 3, 0x00u, 0},
    {"DN_MOE_W4_GATE_UP_SILU", 12, 7, 5, 0x30u, 0},
    {"DN_MOE_W4_DOWN_ACC", 14, 9, 5, 0xE0u, 0},
    {"DN_LOAD_MOE_LAYER_W4", 9, 4, 4, 0x00u, 0},
};

static const char *rt_dn_err_detail(int64_t status) {
    switch (status) {
        case -2: return "dtype/shape/alignment mismatch";
        case -3: return "output aliasing error";
        case -4: return "grid or cache count overflow";
        case -5: return "invalid grouped workspace";
        default: return "invalid args";
    }
}

/* Executes stream-ordered launch verbs 1..15 using Alien-S dn_as_plan for all validation & planning. */
static int rt_dn_exec_verb(RtState *st, int vi, char **a, char *errcode, char *errbuf, size_t errsz) {
    const RtDnVerbSpec *sp = &rt_dn_verbs[vi];
    RtDnPlanReq req;
    RtDnPlanOut out;
    memset(&req, 0, sizeof(req));
    memset(&out, 0, sizeof(out));
    req.verb = vi;
    for (int i = 0; i < 10; ++i) req.slots[i].dtype = -1;
    CUdeviceptr p[10] = {0};
    uint32_t u[8] = {0};
    float flt = 0.0f;
    for (int i = 0; i < sp->nslots; ++i) {
        RtSlot *s = NULL;
        if (!rt_l3_slot(st, a[i], ((sp->opt_mask >> i) & 1u) != 0, &s)) {
            RT_DN_ERR("ERR_INVALID_ARG", "%s: invalid slot argument %d", sp->name, i);
            return -1;
        }
        rt_dn_pack_slot(&req.slots[i], s);
        p[i] = s ? s->dev_ptr : 0;
    }
    for (int i = 0; i < sp->nints; ++i) {
        int iv = 0;
        if (!rt_parse_int(a[sp->nslots + i], &iv)) {
            RT_DN_ERR("ERR_INVALID_ARG", "%s: invalid integer argument", sp->name);
            return -1;
        }
        req.dims[i] = iv;
        u[i] = (uint32_t)iv;
    }
    if (sp->flt_mode > 0) {
        char *ep = NULL;
        double dv = strtod(a[sp->nslots + sp->nints], &ep);
        bool ok = ep && !*ep && isfinite(dv) && (sp->flt_mode == 1 ? dv >= 0.0 : dv > 0.0);
        req.dims[sp->nints] = ok ? 1 : 0;
        flt = (float)dv;
    }
    int64_t rc = dn_as_plan((const uint8_t *)&req, (int64_t)sizeof(req), (uint8_t *)&out, (int64_t)sizeof(out));
    if (rc < 0) {
        RT_DN_ERR("ERR_INVALID_ARG", "%s: %s", sp->name, rt_dn_err_detail(rc));
        return -1;
    }
    if (!rt_dn_ensure_module(st, errcode, errbuf, errsz)) return -1;
    uint32_t ua0 = (uint32_t)out.aux0;
    int fn0 = (int)out.fn0, fn1 = (int)out.fn1;
    unsigned gx0 = (unsigned)out.gx0, gy0 = (unsigned)out.gy0, bx0 = (unsigned)out.bx0;
    unsigned gx1 = (unsigned)out.gx1, gy1 = (unsigned)out.gy1, bx1 = (unsigned)out.bx1;
    switch (vi) {
        case 1: { void *pr[] = {&p[0], &p[1], &p[2], &p[3], &p[4], &u[0], &u[1], &flt};
                  return rt_dn_launch(st, fn0, gx0, gy0, bx0, pr, errcode, errbuf, errsz); }
        case 2: { void *pr[] = {&p[0], &p[1], &p[2], &p[3], &p[4], &p[5], &p[6], &p[7], &u[0], &u[1], &flt};
                  return rt_dn_launch(st, fn0, gx0, gy0, bx0, pr, errcode, errbuf, errsz); }
        case 3: { void *pr[] = {&p[0], &p[1], &p[2], &p[3], &p[4], &u[0], &u[1], &u[2], &u[3], &u[4], &u[5]};
                  return rt_dn_launch(st, fn0, gx0, gy0, bx0, pr, errcode, errbuf, errsz); }
        case 4: { void *pr[] = {&p[0], &p[1], &p[2], &p[3], &u[0], &u[1], &u[2], &u[3], &u[4], &u[5], &u[6], &u[7]};
                  return rt_dn_launch(st, fn0, gx0, gy0, bx0, pr, errcode, errbuf, errsz); }
        case 5: { void *pr[] = {&p[0], &p[1], &p[2], &p[3], &p[4], &p[5], &p[6], &u[0], &u[1], &u[2], &u[3], &u[4], &u[5], &u[6], &ua0};
                  return rt_dn_launch(st, fn0, gx0, gy0, bx0, pr, errcode, errbuf, errsz); }
        case 6: { void *pr[] = {&p[0], &p[1], &p[2], &p[3], &u[0], &u[1], &u[2], &u[3], &u[4], &flt, &ua0};
                  return rt_dn_launch(st, fn0, gx0, gy0, bx0, pr, errcode, errbuf, errsz); }
        case 7: { void *pr[] = {&p[0], &p[1], &p[2], &p[3], &p[4], &p[5], &p[6], &p[7], &p[8], &u[0], &u[1], &u[2], &u[3], &u[4], &u[5], &ua0, &flt};
                  return rt_dn_launch(st, fn0, gx0, gy0, bx0, pr, errcode, errbuf, errsz); }
        case 8: { void *pr[] = {&p[0], &p[1], &p[2], &p[3], &p[4], &p[5], &p[6], &p[7], &p[8], &u[0], &u[1], &u[2], &u[3], &u[4], &u[5], &u[6], &ua0, &flt};
                  return rt_dn_launch(st, fn0, gx0, gy0, bx0, pr, errcode, errbuf, errsz); }
        case 9: { void *p1[] = {&p[0], &p[2], &p[3], &p[4], &p[5], &p[6], &p[7], &p[8], &u[0], &u[1], &u[2], &u[3], &u[4], &u[5], &u[6], &ua0, &flt};
                  if (rt_dn_launch(st, fn0, gx0, gy0, bx0, p1, errcode, errbuf, errsz) < 0) return -1;
                  void *p2[] = {&p[6], &p[7], &p[8], &p[1], &p[9], &u[0], &u[1], &u[2], &u[3], &u[6]};
                  return rt_dn_launch(st, fn1, gx1, gy1, bx1, p2, errcode, errbuf, errsz); }
        case 10: { void *pr[] = {&p[0], &p[1], &p[2], &p[3], &p[4], &p[5], &u[0], &u[1], &u[2], &u[3], &u[4], &u[5], &u[6], &ua0, &flt};
                   return rt_dn_launch(st, fn0, gx0, gy0, bx0, pr, errcode, errbuf, errsz); }
        case 11: { void *pr[] = {&p[0], &p[1], &p[2], &u[0], &u[1], &u[2], &ua0};
                   return rt_dn_launch(st, fn0, gx0, gy0, bx0, pr, errcode, errbuf, errsz); }
        case 12: { void *pr[] = {&p[0], &p[1], &p[2], &u[0], &u[1], &u[2], &u[3]};
                   return rt_dn_launch(st, fn0, gx0, gy0, bx0, pr, errcode, errbuf, errsz); }
        case 13: { void *pr[] = {&p[0], &p[1], &p[2], &u[0], &u[1], &u[2]};
                   return rt_dn_launch(st, fn0, gx0, gy0, bx0, pr, errcode, errbuf, errsz); }
        case 14: {
            if (!ua0) {
                void *pr[] = {&p[0], &p[1], &p[2], &p[3], &p[6], &u[0], &u[1], &u[2], &u[3], &u[4]};
                return rt_dn_launch(st, fn0, gx0, gy0, bx0, pr, errcode, errbuf, errsz);
            }
            void *gp[] = {&p[3], &p[4], &p[5], &u[0], &u[3], &u[4]};
            if (rt_dn_launch(st, fn0, gx0, gy0, bx0, gp, errcode, errbuf, errsz) < 0) return -1;
            void *pr[] = {&p[0], &p[1], &p[2], &p[4], &p[5], &p[6], &u[0], &u[1], &u[2], &u[3], &u[4]};
            return rt_dn_launch(st, fn1, gx1, gy1, bx1, pr, errcode, errbuf, errsz);
        }
        default: {
            if (!ua0) {
                void *pr[] = {&p[0], &p[1], &p[2], &p[3], &p[4], &p[8], &u[0], &u[1], &u[2], &u[3], &u[4]};
                return rt_dn_launch(st, fn0, gx0, gy0, bx0, pr, errcode, errbuf, errsz);
            }
            void *pr[] = {&p[0], &p[1], &p[2], &p[4], &p[5], &p[6], &p[7], &u[0], &u[1], &u[2], &u[3], &u[4]};
            if (rt_dn_launch(st, fn0, gx0, gy0, bx0, pr, errcode, errbuf, errsz) < 0) return -1;
            void *rp[] = {&p[7], &p[8], &u[0], &u[1], &u[4]};
            return rt_dn_launch(st, fn1, gx1, gy1, bx1, rp, errcode, errbuf, errsz);
        }
    }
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
    uint64_t max_raw_bytes = (uint64_t)out.aux4, max_code_words = (uint64_t)out.aux5;
    CUdeviceptr raw = 0, cbuf = 0, err = 0;
    size_t raw_alloc = 0, cbuf_alloc = 0, err_alloc = 0;
    bool ok = rt_cuda_alloc_dev(st, (size_t)max_raw_bytes, &raw, &raw_alloc) &&
              rt_cuda_alloc_dev(st, (size_t)(max_code_words * 4u), &cbuf, &cbuf_alloc) &&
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
        if (tg->rank != 2 || tu->rank != 2 || td->rank != 2 || sg_dt < 0 || su_dt < 0 || sd_dt < 0 ||
            tg->shape[0] != uI || tg->shape[1] != uD || tu->shape[0] != uI || tu->shape[1] != uD ||
            td->shape[0] != uD || td->shape[1] != uI) {
            RT_DN_ERR("ERR_INVALID_ARG", "DN_LOAD_MOE_LAYER_W4: bad shape/dtype for expert %d layer %d", e, layer_idx);
            ok = false; break;
        }
        CUdeviceptr dst_pgu = pgu->dev_ptr + (uint64_t)(uint32_t)e * gu_words_e * 4u;
        CUdeviceptr dst_sgu = sgu->dev_ptr + (uint64_t)(uint32_t)e * gu_sc_e * 4u;
        CUdeviceptr dst_pdn = pdn->dev_ptr + (uint64_t)(uint32_t)e * dn_words_e * 4u;
        CUdeviceptr dst_sdn = sdn->dev_ptr + (uint64_t)(uint32_t)e * dn_sc_e * 4u;
        const RtStShard *shg = &f->shards[tg->shard], *shu = &f->shards[tu->shard], *shd = &f->shards[td->shard];
        uint32_t roff0 = 0u, roffu = uI;
        ok = rt_st_upload(st, s, shg, shg->data_off + tg->begin, tg->end - tg->begin, raw, NULL, errcode, errbuf, errsz);
        if (ok) { void *qp[] = {&raw, &sg_dt, &cbuf, &dst_sgu, &uI, &uD, &g32, &roff0, &err};
                  ok = rt_st_launch(st, s->fn_quant, (uint64_t)uI * (uD / g32) * 32u, qp, errcode, errbuf, errsz) > 0; }
        if (ok) ok = rt_st_upload(st, s, shu, shu->data_off + tu->begin, tu->end - tu->begin, raw, NULL, errcode, errbuf, errsz);
        if (ok) { void *qp[] = {&raw, &su_dt, &cbuf, &dst_sgu, &uI, &uD, &g32, &roffu, &err};
                  ok = rt_st_launch(st, s->fn_quant, (uint64_t)uI * (uD / g32) * 32u, qp, errcode, errbuf, errsz) > 0; }
        if (ok) { void *pp[] = {&cbuf, &dst_pgu, &u2I, &uD, &uD};
                  ok = rt_st_launch(st, st->cu.fn_w4t_pack, gu_words_e, pp, errcode, errbuf, errsz) > 0; }
        if (ok) ok = rt_st_upload(st, s, shd, shd->data_off + td->begin, td->end - td->begin, raw, NULL, errcode, errbuf, errsz);
        if (ok) { void *qp[] = {&raw, &sd_dt, &cbuf, &dst_sdn, &uD, &uI, &g32, &roff0, &err};
                  ok = rt_st_launch(st, s->fn_quant, (uint64_t)uD * (uI / g32) * 32u, qp, errcode, errbuf, errsz) > 0; }
        if (ok) { void *pp[] = {&cbuf, &dst_pdn, &uD, &uI, &uI};
                  ok = rt_st_launch(st, st->cu.fn_w4t_pack, dn_words_e, pp, errcode, errbuf, errsz) > 0; }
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
    if (strncmp(verb, "DN_", 3) != 0) return 0;
    payload[0] = '\0';
    int vi = -1;
    for (int i = 0; i < (int)(sizeof(rt_dn_verbs) / sizeof(rt_dn_verbs[0])); ++i)
        if (strcmp(verb, rt_dn_verbs[i].name) == 0) vi = i;
    if (vi < 0) { RT_DN_ERR("ERR_PARSE", "unknown DN verb"); return -1; }
    if (ntoks != 3 + rt_dn_verbs[vi].nargs) {
        RT_DN_ERR("ERR_PARSE", "%s expects %d arguments", verb, rt_dn_verbs[vi].nargs);
        return -1;
    }
    if (!rt_l3_supported(st)) {
        RT_DN_ERR("ERR_UNSUPPORTED", "DN kernels require an sm_80+ NVIDIA CUDA device");
        return -1;
    }
    if (vi == 0) {
        return rt_dn_ensure_module(st, errcode, errbuf, errsz) &&
               rt_l3_ensure_module(st, errcode, errbuf, errsz) &&
               rt_w4t_ensure_module(st, errcode, errbuf, errsz) ? 1 : -1;
    }
    if (vi == 16) return rt_dn_load_moe_layer_w4(st, toks + 3, errcode, errbuf, errsz);
    return rt_dn_exec_verb(st, vi, toks + 3, errcode, errbuf, errsz);
}

#endif /* ALIEN_ML_RT_CUDA_DELTANET_H */
