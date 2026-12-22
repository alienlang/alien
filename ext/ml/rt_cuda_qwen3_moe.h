#ifndef ALIEN_ML_RT_CUDA_QWEN3_MOE_H
#define ALIEN_ML_RT_CUDA_QWEN3_MOE_H

/* -------------------------------------------------------------------------
 * Qwen3 Dense & Qwen3-MoE serving kernels (Wave 5): thin C11 CUDA wrappers.
 * Pure-CPU validation, shape/overflow/aliasing checks, wide-MoE routing policy
 * and grid/smem planning live in ext/ml/kernels/rt_w4c_qwen3_dcn_leaves.aln
 * (w4c_q3_*). Pure-Alien PTX overlay (rt_cuda_qwen3_moe_ptx.h) is emitted at
 * build time from ext/ml/kernels/emit_qwen3_moe*.aln (0 .local, 0 spills).
 * ------------------------------------------------------------------------- */

#include "rt_common.h"

#ifdef ALIEN_ML_HAVE_GENERATED_PTX
#ifndef ALIEN_ML_HAVE_W4C_LEAVES
#error "rt_cuda_qwen3_moe.h requires -DALIEN_ML_HAVE_W4C_LEAVES + rt_w4c_qwen3_dcn_leaves.o on PTX builds"
#endif
#include "rt_cuda_qwen3_moe_ptx.h"
#endif

#ifdef ALIEN_ML_HAVE_W4C_LEAVES
extern int64_t w4c_q3_use_wide(int64_t wmode, int64_t wok, int64_t t, int64_t k_top, int64_t e);
extern int64_t w4c_q3_plan_op(const uint8_t *req, int64_t req_len, const uint8_t *slots, int64_t slots_len,
                              uint8_t *out, int64_t out_len);
#endif

#define RT_Q3_ERR(code, ...)                                                                                           \
    do {                                                                                                               \
        strcpy(errcode, (code));                                                                                       \
        snprintf(errbuf, errsz, __VA_ARGS__);                                                                          \
    } while (0)

enum {
    RT_Q3_FN_QKNORM_ROPE_KV = 0,
    RT_Q3_FN_QKNORM_QKV = 1,
    RT_Q3_FN_ROUTE_F32 = 2,
    RT_Q3_FN_ROUTE_BF16 = 3,
    RT_Q3_FN_GROUP_TOKENS = 4,
    RT_Q3_FN_GU_DIRECT = 5,
    RT_Q3_FN_DN_DIRECT = 6,
    RT_Q3_FN_GU_GROUPED = 7,
    RT_Q3_FN_DN_GROUPED = 8,
    RT_Q3_FN_REDUCE_TOPK = 9,
    RT_Q3_FN_ROUTER_GEMV = 10,
    RT_Q3_FN_GU_TC16 = 11,
    RT_Q3_FN_DN_TC16 = 12,
    RT_Q3_FN_GU_TC32 = 13,
    RT_Q3_FN_DN_TC32 = 14,
    RT_Q3_FN_GU_WIDE = 15,
    RT_Q3_FN_DN_WIDE = 16,
    RT_Q3_FN_REDUCE_IDS = 17,
    RT_Q3_FN_COUNT = 18
};
_Static_assert(RT_Q3_FN_GU_DIRECT == 5 && RT_Q3_FN_DN_DIRECT == 6 && RT_Q3_FN_GU_GROUPED == 7 &&
                   RT_Q3_FN_DN_GROUPED == 8 && RT_Q3_FN_GU_TC16 == 11 && RT_Q3_FN_DN_TC16 == 12 &&
                   RT_Q3_FN_GU_TC32 == 13 && RT_Q3_FN_DN_TC32 == 14 && RT_Q3_FN_GU_WIDE == 15 &&
                   RT_Q3_FN_DN_WIDE == 16 && RT_Q3_FN_REDUCE_IDS == 17,
               "RT_Q3_FN");

#define RT_Q3_WIDE_SMEM (3u * 64u * 136u * 2u)
#define RT_Q3_WIDE_MIN_PAIRS_PER_EXPERT 32u

static bool rt_q3_ensure_module(RtState *st, char *errcode, char *errbuf, size_t errsz) {
    if (st->cu.q3_mod) return true;
    if (!rt_l3_supported(st)) {
        RT_Q3_ERR("ERR_UNSUPPORTED", "Q3 kernels require an sm_80+ NVIDIA CUDA device");
        return false;
    }
    if (st->cu.is_capturing) {
        RT_Q3_ERR("ERR_INVALID_ARG", "Q3_PREPARE must be called before CUDA Graph capture");
        return false;
    }
#ifndef ALIEN_ML_HAVE_GENERATED_PTX
    RT_Q3_ERR("ERR_NO_CUDA", "Q3 kernels built without generated PTX overlay");
    return false;
#else
    static const char *const names[RT_Q3_FN_COUNT] = {
        "q3_qknorm_rope_kv_write_bf16", "q3_qknorm_qkv_bf16",          "q3_moe_route_topk_f32",
        "q3_moe_route_topk_bf16",       "q3_moe_group_tokens",         "q3_moe_w4_gate_up_silu_direct",
        "q3_moe_w4_down_acc_direct",    "q3_moe_w4_gate_up_silu_tc",   "q3_moe_w4_down_tc",
        "q3_moe_reduce_topk_bf16",      "q3_moe_router_gemv_bf16",     "q3_moe_w4_gate_up_silu_tc16",
        "q3_moe_w4_down_tc16",          "q3_moe_w4_gate_up_silu_tc32", "q3_moe_w4_down_tc32",
        "q3_moe_w4_gate_up_silu_tcw",   "q3_moe_w4_down_tcw",          "q3_moe_reduce_topk_ids_bf16"};
    CUmodule mod = NULL;
    CUresult r = st->cu.cuModuleLoadDataEx(&mod, RT_Q3_PTX, 0, NULL, NULL);
    if (r != CUDA_SUCCESS) {
        RT_Q3_ERR("ERR_CUDA", "loading Q3 PTX module failed: %d", r);
        return false;
    }
    CUfunction fn[RT_Q3_FN_COUNT];
    for (int i = 0; i < RT_Q3_FN_COUNT; ++i) {
        r = st->cu.cuModuleGetFunction(&fn[i], mod, names[i]);
        if (r != CUDA_SUCCESS) {
            st->cu.cuModuleUnload(mod);
            RT_Q3_ERR("ERR_CUDA", "missing Q3 kernel %s: %d", names[i], r);
            return false;
        }
    }
    memcpy(st->cu.q3_fn, fn, sizeof(fn));
    st->cu.q3_mod = mod;
    if (st->cu.dl_handle) {
        typedef CUresult (*Q3SetAttrFn)(CUfunction, int, int);
        void *sym = dlsym(st->cu.dl_handle, "cuFuncSetAttribute");
        if (sym) {
            Q3SetAttrFn set_attr = NULL;
            memcpy(&set_attr, &sym, sizeof(set_attr));
            static const int carve[8] = {RT_Q3_FN_GU_GROUPED, RT_Q3_FN_DN_GROUPED, RT_Q3_FN_GU_TC16, RT_Q3_FN_DN_TC16,
                                         RT_Q3_FN_GU_TC32,    RT_Q3_FN_DN_TC32,    RT_Q3_FN_GU_WIDE, RT_Q3_FN_DN_WIDE};
            for (int i = 0; i < 8; ++i)
                (void)set_attr(fn[carve[i]], 9, 100);
            st->cu.q3_wide_ok = set_attr(fn[RT_Q3_FN_GU_WIDE], 8, (int)RT_Q3_WIDE_SMEM) == CUDA_SUCCESS &&
                                set_attr(fn[RT_Q3_FN_DN_WIDE], 8, (int)RT_Q3_WIDE_SMEM) == CUDA_SUCCESS;
        }
    }
    return true;
#endif
}

static int rt_q3_launch_smem(RtState *st, int fn, unsigned gx, unsigned gy, unsigned bx, unsigned smem, void **params,
                             char *errcode, char *errbuf, size_t errsz) {
    CUresult r = st->cu.cuLaunchKernel(st->cu.q3_fn[fn], gx, gy, 1u, bx, 1u, 1u, smem, st->cu.stream, params, NULL);
    if (r != CUDA_SUCCESS) {
        RT_Q3_ERR("ERR_CUDA", "Q3 kernel %d launch failed: %d", fn, r);
        return -1;
    }
    st->cuda_launches++;
    return 1;
}

static int rt_q3_launch(RtState *st, int fn, unsigned gx, unsigned gy, unsigned bx, void **params, char *errcode,
                        char *errbuf, size_t errsz) {
    return rt_q3_launch_smem(st, fn, gx, gy, bx, 0u, params, errcode, errbuf, errsz);
}

#ifdef ALIEN_ML_HAVE_W4C_LEAVES
static bool rt_q3_use_wide(const RtState *st, uint32_t T, uint32_t K_top, uint32_t E) {
    return w4c_q3_use_wide(st->cu.q3_wide_mode, st->cu.q3_wide_ok ? 1 : 0, (int64_t)T, (int64_t)K_top, (int64_t)E) != 0;
}

static bool rt_q3_slots(RtState *st, char **a, int n, uint32_t opt_mask, RtSlot **s) {
    for (int i = 0; i < n; ++i)
        if (!rt_l3_slot(st, a[i], ((opt_mask >> i) & 1u) != 0u, &s[i])) return false;
    return true;
}

static bool rt_q3_raw_ints(char **a, int n, int64_t *dst) {
    for (int i = 0; i < n; ++i) {
        int v = 0;
        if (!rt_parse_int(a[i], &v)) return false;
        dst[i] = (int64_t)v;
    }
    return true;
}

static int64_t rt_q3_plan(const W4cReq *req, RtSlot *const *s, int ns, W4cPlan *pl, char *errcode, char *errbuf,
                          size_t errsz, const char *msg) {
    memset(pl, 0, sizeof(*pl));
    W4cSlot ws[9];
    for (int i = 0; i < ns; ++i)
        ws[i] = w4c_pack_slot(s[i], false);
    int64_t rc = w4c_q3_plan_op((const uint8_t *)req, (int64_t)sizeof(*req), (const uint8_t *)ws,
                                (int64_t)((size_t)ns * sizeof(W4cSlot)), (uint8_t *)pl, (int64_t)sizeof(*pl));
    if (rc < 0) RT_Q3_ERR("ERR_INVALID_ARG", "%s", msg);
    return rc;
}

static int rt_q3_qknorm_rope_kv_bf16(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *s[9];
    W4cReq req = {.op = 0};
    W4cPlan pl;
    char *end = NULL;
    double eps = strtod(a[14], &end);
    if (!rt_q3_slots(st, a, 9, (1u << 1) | (1u << 2), s) || !rt_q3_raw_ints(a + 9, 5, req.p) || !end || *end ||
        !isfinite(eps) || eps < 0.0) {
        RT_Q3_ERR("ERR_INVALID_ARG",
                  "Q3_QKNORM_ROPE_KV_WRITE_BF16 expects qkv qnw|0 knw|0 cos sin slots q_out kc vc B Hq Hkv D bs eps");
        return -1;
    }
    if (rt_q3_plan(&req, s, 9, &pl, errcode, errbuf, errsz,
                   "Q3_QKNORM_ROPE_KV_WRITE_BF16: dims/dtype/shape/aliasing error") < 0)
        return -1;
    if (!rt_q3_ensure_module(st, errcode, errbuf, errsz)) return -1;
    CUdeviceptr p[9];
    for (int i = 0; i < 9; ++i)
        p[i] = s[i] ? s[i]->dev_ptr : 0;
    uint32_t ub = (uint32_t)req.p[0], uhq = (uint32_t)req.p[1], uhkv = (uint32_t)req.p[2], ud = (uint32_t)req.p[3];
    uint32_t ubs = (uint32_t)req.p[4], unslots = (uint32_t)pl.v[0];
    float feps = (float)eps;
    void *params[] = {&p[0], &p[1], &p[2], &p[3], &p[4], &p[5], &p[6],    &p[7],
                      &p[8], &ub,   &uhq,  &uhkv, &ud,   &ubs,  &unslots, &feps};
    return rt_q3_launch(st, RT_Q3_FN_QKNORM_ROPE_KV, (unsigned)pl.gx, 1u, 128u, params, errcode, errbuf, errsz);
}

static int rt_q3_qknorm_qkv_bf16(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *s[3];
    W4cReq req = {.op = 1};
    W4cPlan pl;
    char *end = NULL;
    double eps = strtod(a[7], &end);
    if (!rt_q3_slots(st, a, 3, (1u << 1) | (1u << 2), s) || !rt_q3_raw_ints(a + 3, 4, req.p) || !end || *end ||
        !isfinite(eps) || eps < 0.0) {
        RT_Q3_ERR("ERR_INVALID_ARG", "Q3_QKNORM_QKV_BF16 expects qkv qnw|0 knw|0 T Hq Hkv D eps");
        return -1;
    }
    if (rt_q3_plan(&req, s, 3, &pl, errcode, errbuf, errsz, "Q3_QKNORM_QKV_BF16: dims/shape/aliasing error") < 0)
        return -1;
    if (!rt_q3_ensure_module(st, errcode, errbuf, errsz)) return -1;
    CUdeviceptr p0 = s[0]->dev_ptr, p1 = s[1] ? s[1]->dev_ptr : 0, p2 = s[2] ? s[2]->dev_ptr : 0;
    uint32_t ut = (uint32_t)req.p[0], uhq = (uint32_t)req.p[1], uhkv = (uint32_t)req.p[2], ud = (uint32_t)req.p[3];
    float feps = (float)eps;
    void *params[] = {&p0, &p1, &p2, &ut, &uhq, &uhkv, &ud, &feps};
    return rt_q3_launch(st, RT_Q3_FN_QKNORM_QKV, (unsigned)pl.gx, 1u, 128u, params, errcode, errbuf, errsz);
}

static int rt_q3_moe_route_topk(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *s[3];
    W4cReq req = {.op = 2};
    W4cPlan pl;
    if (!rt_q3_slots(st, a, 3, 0u, s) || !rt_q3_raw_ints(a + 3, 4, req.p)) {
        RT_Q3_ERR("ERR_INVALID_ARG", "Q3_MOE_ROUTE_TOPK expects logits topk_ids topk_weights T E K_top norm");
        return -1;
    }
    if (rt_q3_plan(&req, s, 3, &pl, errcode, errbuf, errsz, "Q3_MOE_ROUTE_TOPK: dims/dtype/shape/aliasing error") < 0)
        return -1;
    if (!rt_q3_ensure_module(st, errcode, errbuf, errsz)) return -1;
    CUdeviceptr p0 = s[0]->dev_ptr, p1 = s[1]->dev_ptr, p2 = s[2]->dev_ptr;
    uint32_t ut = (uint32_t)req.p[0], ue = (uint32_t)req.p[1], uk = (uint32_t)req.p[2], un = (uint32_t)req.p[3];
    void *params[] = {&p0, &p1, &p2, &ut, &ue, &uk, &un};
    return rt_q3_launch(st, (pl.flags & 1u) ? RT_Q3_FN_ROUTE_BF16 : RT_Q3_FN_ROUTE_F32, (unsigned)pl.gx, 1u, 128u,
                        params, errcode, errbuf, errsz);
}

static int rt_q3_moe_group(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *s[3];
    W4cReq req = {.op = 3};
    W4cPlan pl;
    if (!rt_q3_slots(st, a, 3, 0u, s) || !rt_q3_raw_ints(a + 3, 3, req.p)) {
        RT_Q3_ERR("ERR_INVALID_ARG", "Q3_MOE_GROUP expects topk_ids exp_offsets sorted_pairs T E K_top");
        return -1;
    }
    if (rt_q3_plan(&req, s, 3, &pl, errcode, errbuf, errsz, "Q3_MOE_GROUP: dims/dtype/shape/aliasing error") < 0)
        return -1;
    if (!rt_q3_ensure_module(st, errcode, errbuf, errsz)) return -1;
    CUdeviceptr p0 = s[0]->dev_ptr, p1 = s[1]->dev_ptr, p2 = s[2]->dev_ptr;
    uint32_t ut = (uint32_t)req.p[0], ue = (uint32_t)req.p[1], uk = (uint32_t)req.p[2];
    void *params[] = {&p0, &p1, &p2, &ut, &ue, &uk};
    return rt_q3_launch(st, RT_Q3_FN_GROUP_TOKENS, 1u, 1u, 1024u, params, errcode, errbuf, errsz);
}

static int rt_q3_moe_w4_gate_up_silu(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *s[7];
    W4cReq req = {.op = 4};
    W4cPlan pl;
    if (!rt_q3_slots(st, a, 7, (1u << 4) | (1u << 5), s) || !rt_q3_raw_ints(a + 7, 5, req.p)) {
        RT_Q3_ERR("ERR_INVALID_ARG",
                  "Q3_MOE_W4_GATE_UP_SILU expects x packed_gu scales_gu topk_ids offs|0 pairs|0 inter T I D E K_top");
        return -1;
    }
    if (rt_q3_plan(&req, s, 7, &pl, errcode, errbuf, errsz,
                   "Q3_MOE_W4_GATE_UP_SILU: dims/dtype/shape/aliasing mismatch") < 0)
        return -1;
    if (!rt_q3_ensure_module(st, errcode, errbuf, errsz)) return -1;
    CUdeviceptr px = s[0]->dev_ptr, pp = s[1]->dev_ptr, ps = s[2]->dev_ptr, pi = s[3]->dev_ptr, pout = s[6]->dev_ptr;
    uint32_t ut = (uint32_t)req.p[0], ui = (uint32_t)req.p[1], ud = (uint32_t)req.p[2], ue = (uint32_t)req.p[3],
             uk = (uint32_t)req.p[4];
    if (!(pl.flags & 1u)) {
        void *params[] = {&px, &pp, &ps, &pi, &pout, &ut, &ui, &ud, &ue, &uk};
        return rt_q3_launch(st, RT_Q3_FN_GU_DIRECT, (unsigned)pl.gx, (unsigned)pl.gy, 128u, params, errcode, errbuf,
                            errsz);
    }
    CUdeviceptr po = s[4]->dev_ptr, psrt = s[5]->dev_ptr;
    void *gparams[] = {&pi, &po, &psrt, &ut, &ue, &uk};
    if (rt_q3_launch(st, RT_Q3_FN_GROUP_TOKENS, 1u, 1u, 1024u, gparams, errcode, errbuf, errsz) < 0) return -1;
    void *params[] = {&px, &pp, &ps, &po, &psrt, &pout, &ut, &ui, &ud, &ue, &uk};
    if (rt_q3_use_wide(st, ut, uk, ue))
        return rt_q3_launch_smem(st, RT_Q3_FN_GU_WIDE, (unsigned)pl.v[0], (unsigned)pl.v[1], 192u, RT_Q3_WIDE_SMEM,
                                 params, errcode, errbuf, errsz);
    return rt_q3_launch(st, (int)pl.fn, (unsigned)pl.gx, (unsigned)pl.gy, 128u, params, errcode, errbuf, errsz);
}

static int rt_q3_moe_w4_down_acc(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *s[9];
    W4cReq req = {.op = 5};
    W4cPlan pl;
    if (!rt_q3_slots(st, a, 9, (1u << 5) | (1u << 6) | (1u << 7), s) || !rt_q3_raw_ints(a + 9, 5, req.p)) {
        RT_Q3_ERR(
            "ERR_INVALID_ARG",
            "Q3_MOE_W4_DOWN_ACC expects inter packed_dn scales_dn ids wts offs|0 pairs|0 down_tmp|0 out T D I E K_top");
        return -1;
    }
    if (rt_q3_plan(&req, s, 9, &pl, errcode, errbuf, errsz, "Q3_MOE_W4_DOWN_ACC: dims/dtype/shape/aliasing mismatch") <
        0)
        return -1;
    if (!rt_q3_ensure_module(st, errcode, errbuf, errsz)) return -1;
    CUdeviceptr pin = s[0]->dev_ptr, pp = s[1]->dev_ptr, ps = s[2]->dev_ptr, pi = s[3]->dev_ptr, pw = s[4]->dev_ptr,
                pout = s[8]->dev_ptr;
    uint32_t ut = (uint32_t)req.p[0], ud = (uint32_t)req.p[1], ui = (uint32_t)req.p[2], ue = (uint32_t)req.p[3],
             uk = (uint32_t)req.p[4];
    if (!(pl.flags & 1u)) {
        void *params[] = {&pin, &pp, &ps, &pi, &pw, &pout, &ut, &ud, &ui, &ue, &uk};
        return rt_q3_launch(st, RT_Q3_FN_DN_DIRECT, (unsigned)pl.gx, (unsigned)pl.gy, 128u, params, errcode, errbuf,
                            errsz);
    }
    CUdeviceptr po = s[5]->dev_ptr, psrt = s[6]->dev_ptr, pdt = s[7]->dev_ptr;
    void *gparams[] = {&pi, &po, &psrt, &ut, &ue, &uk};
    if (rt_q3_launch(st, RT_Q3_FN_GROUP_TOKENS, 1u, 1u, 1024u, gparams, errcode, errbuf, errsz) < 0) return -1;
    bool ids_reduce = (pl.flags & 2u) != 0u;
    if (!ids_reduce && st->cu.cuMemsetD32Async(pdt, 0u, (size_t)pl.v[1], st->cu.stream) != CUDA_SUCCESS) {
        RT_Q3_ERR("ERR_CUDA", "Q3_MOE_W4_DOWN_ACC: cuMemsetD32Async(down_tmp) failed");
        return -1;
    }
    void *params[] = {&pin, &pp, &ps, &pw, &po, &psrt, &pdt, &ut, &ud, &ui, &ue, &uk};
    bool wide = rt_q3_use_wide(st, ut, uk, ue);
    int fn_dn = wide ? RT_Q3_FN_DN_WIDE : (int)pl.fn;
    unsigned gy = wide ? (unsigned)pl.v[0] : (unsigned)pl.gy;
    if (rt_q3_launch_smem(st, fn_dn, (unsigned)pl.gx, gy, 128u, wide ? RT_Q3_WIDE_SMEM : 0u, params, errcode, errbuf,
                          errsz) < 0)
        return -1;
    if (ids_reduce) {
        void *iparams[] = {&pdt, &pi, &pout, &ut, &ud, &uk, &ue};
        return rt_q3_launch(st, RT_Q3_FN_REDUCE_IDS, (unsigned)pl.gz, (unsigned)ut, 256u, iparams, errcode, errbuf,
                            errsz);
    }
    void *rparams[] = {&pdt, &pout, &ut, &ud, &uk};
    return rt_q3_launch(st, RT_Q3_FN_REDUCE_TOPK, (unsigned)pl.gz, (unsigned)ut, 256u, rparams, errcode, errbuf, errsz);
}

static int rt_q3_load_moe_layer_w4(RtState *st, char **a, int nargs, char *errcode, char *errbuf, size_t errsz) {
    if (st->cu.is_capturing) {
        RT_Q3_ERR("ERR_INVALID_ARG", "Q3_LOAD_MOE_LAYER_W4 is not allowed during CUDA Graph capture");
        return -1;
    }
    if (!rt_st_cuda_ok(st) || !rt_w4t_supported(st)) {
        RT_Q3_ERR("ERR_UNSUPPORTED", "Q3_LOAD_MOE_LAYER_W4 requires an sm_80+ CUDA device");
        return -1;
    }
    RtStState *s = rt_st_state(st);
    RtStFile *f = s ? rt_st_file(s, a[0]) : NULL;
    RtSlot *sl[4];
    W4cReq req = {.op = 6};
    W4cPlan pl;
    if (!f || !rt_q3_raw_ints(a + 1, 4, req.p) || !rt_q3_slots(st, a + 5, 4, 0u, sl)) {
        RT_Q3_ERR("ERR_INVALID_ARG", "Q3_LOAD_MOE_LAYER_W4 expects fid layer E I D pgu sgu pdn sdn [e0 [i0 I_full]]");
        return -1;
    }
    if (nargs >= 10 && !rt_q3_raw_ints(a + 9, 1, &req.p[4])) {
        RT_Q3_ERR("ERR_INVALID_ARG", "Q3_LOAD_MOE_LAYER_W4: bad e0");
        return -1;
    }
    if (nargs == 12) {
        if (!rt_q3_raw_ints(a + 10, 2, &req.p[5])) {
            RT_Q3_ERR("ERR_INVALID_ARG", "Q3_LOAD_MOE_LAYER_W4: bad i0/I_full");
            return -1;
        }
    } else
        req.p[6] = req.p[2];
    if (rt_q3_plan(&req, sl, 4, &pl, errcode, errbuf, errsz, "Q3_LOAD_MOE_LAYER_W4: dim / slice / buffer mismatch") < 0)
        return -1;
    if (!rt_st_ensure_module(st, s, errcode, errbuf, errsz) || !rt_w4t_ensure_module(st, errcode, errbuf, errsz))
        return -1;
    int layer_idx = (int)req.p[0], E = (int)req.p[1], e0 = (int)req.p[4];
    uint32_t uI = (uint32_t)req.p[2], uD = (uint32_t)req.p[3], u2I = 2u * uI, g32 = 128u, ui0 = (uint32_t)req.p[5],
             uIf = (uint32_t)req.p[6];
    uint64_t gu_words_e = pl.v[0], dn_words_e = pl.v[1], gu_sc_e = pl.v[2], dn_sc_e = pl.v[3];
    CUdeviceptr raw = 0, cbuf = 0, err = 0;
    size_t raw_alloc = 0, cbuf_alloc = 0, err_alloc = 0;
    bool ok = rt_cuda_alloc_dev(st, (size_t)pl.gx, &raw, &raw_alloc) &&
              rt_cuda_alloc_dev(st, (size_t)(pl.gy * 4u), &cbuf, &cbuf_alloc) &&
              rt_cuda_alloc_dev(st, 4, &err, &err_alloc);
    if (!ok) RT_Q3_ERR("ERR_OOM", "Q3_LOAD_MOE_LAYER_W4: temporary device buffer allocation failed");
    if (ok && st->cu.cuMemsetD32Async(err, 0u, 1, st->cu.stream) != CUDA_SUCCESS) {
        RT_Q3_ERR("ERR_CUDA", "Q3_LOAD_MOE_LAYER_W4: cuMemsetD32Async failed");
        ok = false;
    }
    char name_g[160], name_u[160], name_d[160];
    for (int e = 0; ok && e < E; ++e) {
        snprintf(name_g, sizeof(name_g), "model.layers.%d.mlp.experts.%d.gate_proj.weight", layer_idx, e0 + e);
        snprintf(name_u, sizeof(name_u), "model.layers.%d.mlp.experts.%d.up_proj.weight", layer_idx, e0 + e);
        snprintf(name_d, sizeof(name_d), "model.layers.%d.mlp.experts.%d.down_proj.weight", layer_idx, e0 + e);
        int ig = rt_st_lookup(f, name_g), iu = rt_st_lookup(f, name_u), id = rt_st_lookup(f, name_d);
        if (ig < 0 || iu < 0 || id < 0) {
            RT_Q3_ERR("ERR_NOT_FOUND", "Q3_LOAD_MOE_LAYER_W4: missing expert %d weight in layer %d", e0 + e, layer_idx);
            ok = false;
            break;
        }
        const RtStTensor *tg = &f->tensors[ig], *tu = &f->tensors[iu], *td = &f->tensors[id];
        int rtg = rt_st_dtypes[tg->dtype].rt, rtu = rt_st_dtypes[tu->dtype].rt, rtd = rt_st_dtypes[td->dtype].rt;
        int sg_dt = rtg >= 0 ? rt_st_float_code((RtDtype)rtg) : -1,
            su_dt = rtu >= 0 ? rt_st_float_code((RtDtype)rtu) : -1,
            sd_dt = rtd >= 0 ? rt_st_float_code((RtDtype)rtd) : -1;
        if (tg->rank != 2 || tu->rank != 2 || td->rank != 2 || sg_dt < 0 || su_dt < 0 || sd_dt < 0 ||
            tg->shape[0] != uIf || tg->shape[1] != uD || tu->shape[0] != uIf || tu->shape[1] != uD ||
            td->shape[0] != uD || td->shape[1] != uIf) {
            RT_Q3_ERR("ERR_INVALID_ARG", "Q3_LOAD_MOE_LAYER_W4: bad shape/dtype for expert %d layer %d", e, layer_idx);
            ok = false;
            break;
        }
        CUdeviceptr dst_pgu = sl[0]->dev_ptr + (uint64_t)(uint32_t)e * gu_words_e * 4u,
                    dst_sgu = sl[1]->dev_ptr + (uint64_t)(uint32_t)e * gu_sc_e * 4u;
        CUdeviceptr dst_pdn = sl[2]->dev_ptr + (uint64_t)(uint32_t)e * dn_words_e * 4u,
                    dst_sdn = sl[3]->dev_ptr + (uint64_t)(uint32_t)e * dn_sc_e * 4u;
        const RtStShard *shg = &f->shards[tg->shard], *shu = &f->shards[tu->shard], *shd = &f->shards[td->shard];
        uint64_t esg = rt_st_dtypes[tg->dtype].size, esu = rt_st_dtypes[tu->dtype].size,
                 esd = rt_st_dtypes[td->dtype].size;
        ok = rt_st_upload(st, s, shg, shg->data_off + tg->begin + (uint64_t)ui0 * uD * esg, (uint64_t)uI * uD * esg,
                          raw, NULL, errcode, errbuf, errsz);
        if (ok) {
            uint32_t roff = 0u;
            void *qp[] = {&raw, &sg_dt, &cbuf, &dst_sgu, &uI, &uD, &g32, &roff, &err};
            ok = rt_st_launch(st, s->fn_quant, (uint64_t)uI * (uD / g32) * 32u, qp, errcode, errbuf, errsz) > 0;
        }
        if (ok)
            ok = rt_st_upload(st, s, shu, shu->data_off + tu->begin + (uint64_t)ui0 * uD * esu, (uint64_t)uI * uD * esu,
                              raw, NULL, errcode, errbuf, errsz);
        if (ok) {
            uint32_t roff = uI;
            void *qp[] = {&raw, &su_dt, &cbuf, &dst_sgu, &uI, &uD, &g32, &roff, &err};
            ok = rt_st_launch(st, s->fn_quant, (uint64_t)uI * (uD / g32) * 32u, qp, errcode, errbuf, errsz) > 0;
        }
        if (ok) {
            void *pp[] = {&cbuf, &dst_pgu, &u2I, &uD, &uD};
            ok = rt_st_launch(st, st->cu.fn_w4t_pack, gu_words_e, pp, errcode, errbuf, errsz) > 0;
        }
        if (ok && uI == uIf)
            ok = rt_st_upload(st, s, shd, shd->data_off + td->begin, td->end - td->begin, raw, NULL, errcode, errbuf,
                              errsz);
        else if (ok)
            ok = rt_st_upload_strided_rows(st, s, shd, shd->data_off + td->begin, uD, (uint64_t)uIf * esd,
                                           (uint64_t)ui0 * esd, (uint64_t)uI * esd, (uint64_t)uI * esd, raw, errcode,
                                           errbuf, errsz);
        if (ok) {
            uint32_t roff = 0u;
            void *qp[] = {&raw, &sd_dt, &cbuf, &dst_sdn, &uD, &uI, &g32, &roff, &err};
            ok = rt_st_launch(st, s->fn_quant, (uint64_t)uD * (uI / g32) * 32u, qp, errcode, errbuf, errsz) > 0;
        }
        if (ok) {
            void *pp[] = {&cbuf, &dst_pdn, &uD, &uI, &uI};
            ok = rt_st_launch(st, st->cu.fn_w4t_pack, dn_words_e, pp, errcode, errbuf, errsz) > 0;
        }
    }
    uint32_t flag = 0;
    if (ok) {
        bool cp =
            st->cu.cuMemcpyDtoHAsync_v2 && st->cu.cuMemcpyDtoHAsync_v2(&flag, err, 4, st->cu.stream) == CUDA_SUCCESS;
        CUresult sr = cp ? rt_cuda_sync(st) : CUDA_SUCCESS;
        if (!cp || sr != CUDA_SUCCESS) {
            st->poisoned = true;
            RT_Q3_ERR("ERR_SESSION_POISONED", "Q3_LOAD_MOE_LAYER_W4: error-flag readback failed");
            ok = false;
        } else if (flag) {
            RT_Q3_ERR("ERR_INVALID_ARG", "Q3_LOAD_MOE_LAYER_W4: non-finite expert weights in layer %d", layer_idx);
            ok = false;
        }
    } else if (!st->poisoned && (raw || cbuf || err))
        (void)rt_cuda_sync(st);
    if (raw) rt_cuda_free_dev(st, raw, raw_alloc);
    if (cbuf) rt_cuda_free_dev(st, cbuf, cbuf_alloc);
    if (err) rt_cuda_free_dev(st, err, err_alloc);
    if (ok) s->tensors_loaded += (uint64_t)(uint32_t)E * 3u;
    return ok ? 1 : -1;
}

static int rt_q3_moe_router_gemv_bf16(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *s[3];
    W4cReq req = {.op = 7};
    W4cPlan pl;
    if (!rt_q3_slots(st, a, 3, 0u, s) || !rt_q3_raw_ints(a + 3, 3, req.p)) {
        RT_Q3_ERR("ERR_INVALID_ARG", "Q3_MOE_ROUTER_GEMV_BF16 expects x gate_w logits T E D");
        return -1;
    }
    if (rt_q3_plan(&req, s, 3, &pl, errcode, errbuf, errsz,
                   "Q3_MOE_ROUTER_GEMV_BF16: dims/dtype/shape/aliasing mismatch") < 0)
        return -1;
    if (!rt_q3_ensure_module(st, errcode, errbuf, errsz)) return -1;
    CUdeviceptr px = s[0]->dev_ptr, pw = s[1]->dev_ptr, plg = s[2]->dev_ptr;
    uint32_t ut = (uint32_t)req.p[0], ue = (uint32_t)req.p[1], ud = (uint32_t)req.p[2];
    void *params[] = {&px, &pw, &plg, &ut, &ue, &ud};
    return rt_q3_launch(st, RT_Q3_FN_ROUTER_GEMV, (unsigned)pl.gx, (unsigned)pl.gy, 64u, params, errcode, errbuf,
                        errsz);
}

#include "q3_bf16_dispatch.h"
#endif

static int rt_cuda_qwen3_try_dispatch(RtState *st, const char *verb, char **toks, int ntoks, char *payload, size_t psz,
                                      char *errcode, char *errbuf, size_t errsz) {
    (void)psz;
    if (strncmp(verb, "Q3_", 3) != 0) return 0;
    payload[0] = '\0';
#ifndef ALIEN_ML_HAVE_W4C_LEAVES
    (void)st;
    (void)toks;
    (void)ntoks;
    RT_Q3_ERR("ERR_NO_CUDA", "qwen3_moe requires -DALIEN_ML_HAVE_W4C_LEAVES + rt_w4c_qwen3_dcn_leaves.o");
    return -1;
#else
    static const struct {
        const char *name;
        int nargs;
    } verbs[] = {
        {"Q3_PREPARE", 0},
        {"Q3_QKNORM_ROPE_KV_WRITE_BF16", 15},
        {"Q3_QKNORM_QKV_BF16", 8},
        {"Q3_MOE_ROUTE_TOPK", 7},
        {"Q3_MOE_GROUP", 6},
        {"Q3_MOE_W4_GATE_UP_SILU", 12},
        {"Q3_MOE_W4_DOWN_ACC", 14},
        {"Q3_LOAD_MOE_LAYER_W4", 9},
        {"Q3_MOE_ROUTER_GEMV_BF16", 6},
        {"Q3_MOE_WIDE", 1},
        {"Q3_MOE_BF16_GATE_UP_SILU", 9},
        {"Q3_MOE_BF16_DOWN_ACC", 10},
    };
    int vi = -1;
    for (int i = 0; i < (int)(sizeof(verbs) / sizeof(verbs[0])); ++i)
        if (strcmp(verb, verbs[i].name) == 0) vi = i;
    if (vi < 0) {
        RT_Q3_ERR("ERR_PARSE", "unknown Q3 verb");
        return -1;
    }
    if (ntoks != 3 + verbs[vi].nargs && !(vi == 7 && (ntoks == 3 + 10 || ntoks == 3 + 12))) {
        RT_Q3_ERR("ERR_PARSE", "%s expects %d arguments", verb, verbs[vi].nargs);
        return -1;
    }
    if (!rt_l3_supported(st)) {
        RT_Q3_ERR("ERR_UNSUPPORTED", "Q3 kernels require an sm_80+ NVIDIA CUDA device");
        return -1;
    }
    char **a = toks + 3;
    switch (vi) {
    case 0:
        return rt_q3_ensure_module(st, errcode, errbuf, errsz) && rt_l3_ensure_module(st, errcode, errbuf, errsz) &&
                       rt_w4t_ensure_module(st, errcode, errbuf, errsz) &&
                       rt_q3_bf16_ensure_module(st, errcode, errbuf, errsz)
                   ? 1
                   : -1;
    case 1:
        return rt_q3_qknorm_rope_kv_bf16(st, a, errcode, errbuf, errsz);
    case 2:
        return rt_q3_qknorm_qkv_bf16(st, a, errcode, errbuf, errsz);
    case 3:
        return rt_q3_moe_route_topk(st, a, errcode, errbuf, errsz);
    case 4:
        return rt_q3_moe_group(st, a, errcode, errbuf, errsz);
    case 5:
        return rt_q3_moe_w4_gate_up_silu(st, a, errcode, errbuf, errsz);
    case 6:
        return rt_q3_moe_w4_down_acc(st, a, errcode, errbuf, errsz);
    case 7:
        return rt_q3_load_moe_layer_w4(st, a, ntoks - 3, errcode, errbuf, errsz);
    case 8:
        return rt_q3_moe_router_gemv_bf16(st, a, errcode, errbuf, errsz);
    case 10:
        return rt_q3_moe_bf16_gate_up_silu(st, a, errcode, errbuf, errsz);
    case 11:
        return rt_q3_moe_bf16_down_acc(st, a, errcode, errbuf, errsz);
    default:
        if (strcmp(a[0], "off") == 0)
            st->cu.q3_wide_mode = 2;
        else if (strcmp(a[0], "on") == 0)
            st->cu.q3_wide_mode = 1;
        else if (strcmp(a[0], "auto") == 0)
            st->cu.q3_wide_mode = 0;
        else {
            RT_Q3_ERR("ERR_INVALID_ARG", "Q3_MOE_WIDE expects off|on|auto");
            return -1;
        }
        return 1;
    }
#endif
}

#endif /* ALIEN_ML_RT_CUDA_QWEN3_MOE_H */
