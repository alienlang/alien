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

#ifndef ALIEN_ML_HAVE_C8D2B_LEAVES
#error "ext/ml/rt_cuda_qwen3_moe.h requires -DALIEN_ML_HAVE_C8D2B_LEAVES + rt_c8d2b_moe_leaves.o"
#endif

typedef struct {
    int64_t fn, gx, gy, gz, bx, smem, n_params, flags;
    uint64_t vals[20];
} C8d2bQ3K;
typedef struct {
    int64_t n_launches, need_memset;
    uint64_t memset_ptr, memset_n;
    C8d2bQ3K k[3];
} C8d2bQ3Exec;
typedef struct {
    uint64_t e, ui, ud, uif, ui0, gu_words_e, dn_words_e, gu_sc_e, dn_sc_e;
    uint64_t base_pgu, base_sgu, base_pdn, base_sdn, shg_off, shu_off, shd_off;
} C8d2bQ3ExpMeta;
typedef struct {
    uint64_t sg_dt, su_dt, sd_dt, d_contig, dst_pgu, dst_sgu, dst_pdn, dst_sdn;
    uint64_t g_off, g_bytes, u_off, u_bytes, d_off, d_bytes;
    uint64_t d_row_stride, d_col_off, d_row_bytes, gu_qthreads, dn_qthreads, pad0;
} C8d2bQ3ExpPlan;
_Static_assert(sizeof(C8d2bQ3K) == 224 && offsetof(C8d2bQ3K, vals) == 64 &&
               sizeof(C8d2bQ3Exec) == 704 && offsetof(C8d2bQ3Exec, k) == 32 &&
               sizeof(C8d2bQ3ExpMeta) == 128 && offsetof(C8d2bQ3ExpMeta, shd_off) == 120 &&
               sizeof(C8d2bQ3ExpPlan) == 160 && offsetof(C8d2bQ3ExpPlan, dn_qthreads) == 144,
               "C8d2bQ3 ABI");

extern int64_t c8d2b_q3_match_verb(const uint8_t *verb, int64_t vlen, int64_t ntoks, uint8_t *out, int64_t olen);
extern int64_t c8d2b_q3_parse_wide_mode(const uint8_t *tok, int64_t tlen);
extern int64_t c8d2b_q3_eps_f32(int64_t eps_bits, uint8_t *out, int64_t olen);
extern int64_t c8d2b_q3_build_launch(int64_t op, const uint8_t *pl, int64_t plen, const uint8_t *req_p, int64_t rplen,
                                     const uint8_t *ptrs, int64_t ptrlen, int64_t use_wide, int64_t eps_bits,
                                     uint8_t *out, int64_t olen);
extern int64_t c8d2b_q3_plan_expert_load(const uint8_t *meta, int64_t mlen, const uint8_t *tg, int64_t tglen,
                                         const uint8_t *tu, int64_t tulen, const uint8_t *td, int64_t tdlen,
                                         uint8_t *out, int64_t olen);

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
_Static_assert(RT_Q3_FN_QKNORM_ROPE_KV == 0 && RT_Q3_FN_QKNORM_QKV == 1 && RT_Q3_FN_ROUTE_F32 == 2 &&
                   RT_Q3_FN_ROUTE_BF16 == 3 && RT_Q3_FN_GROUP_TOKENS == 4 && RT_Q3_FN_REDUCE_TOPK == 9 &&
                   RT_Q3_FN_ROUTER_GEMV == 10 && RT_Q3_FN_COUNT == 18,
               "RT_Q3_FN pin for c8d2b_q3_build_launch");
_Static_assert(RT_Q3_FN_GU_DIRECT == 5 && RT_Q3_FN_DN_DIRECT == 6 && RT_Q3_FN_GU_GROUPED == 7 &&
                   RT_Q3_FN_DN_GROUPED == 8 && RT_Q3_FN_GU_TC16 == 11 && RT_Q3_FN_DN_TC16 == 12 &&
                   RT_Q3_FN_GU_TC32 == 13 && RT_Q3_FN_DN_TC32 == 14 && RT_Q3_FN_GU_WIDE == 15 &&
                   RT_Q3_FN_DN_WIDE == 16 && RT_Q3_FN_REDUCE_IDS == 17,
               "RT_Q3_FN");

#define RT_Q3_WIDE_SMEM (3u * 64u * 136u * 2u)
#define RT_Q3_WIDE_MIN_PAIRS_PER_EXPERT 32u
_Static_assert(RT_Q3_WIDE_SMEM == 52224u, "RT_Q3_WIDE_SMEM pin for c8d2b_q3_build_launch");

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

static bool rt_q3_parse_eps(const char *tok, int64_t *eps_bits) {
    char *end = NULL;
    double eps = strtod(tok, &end);
    if (!end || *end) return false;
    uint64_t eb = 0;
    uint32_t fb = 0;
    memcpy(&eb, &eps, sizeof(eb));
    if (c8d2b_q3_eps_f32((int64_t)eb, (uint8_t *)&fb, 4) != 0) return false;
    *eps_bits = (int64_t)eb;
    return true;
}

/* Bounds every leaf-returned index before the launch loop uses it. */
static bool rt_q3_exec_ok(const C8d2bQ3Exec *ex) {
    if (ex->n_launches < 1 || ex->n_launches > 3) return false;
    for (int i = 0; i < (int)ex->n_launches; ++i)
        if (ex->k[i].fn < 0 || ex->k[i].fn >= RT_Q3_FN_COUNT || ex->k[i].n_params < 1 || ex->k[i].n_params > 20)
            return false;
    return true;
}

static int rt_q3_exec_op(RtState *st, int64_t op, char **a, int ns, uint32_t opt_mask, int nints, bool has_eps,
                         const char *usage, const char *errmsg, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *s[9] = {NULL};
    W4cReq req = {.op = (uint64_t)op};
    W4cPlan pl;
    int64_t eps_bits = 0;
    if (!rt_q3_slots(st, a, ns, opt_mask, s) || !rt_q3_raw_ints(a + ns, nints, req.p) ||
        (has_eps && !rt_q3_parse_eps(a[ns + nints], &eps_bits))) {
        RT_Q3_ERR("ERR_INVALID_ARG", "%s", usage);
        return -1;
    }
    if (rt_q3_plan(&req, s, ns, &pl, errcode, errbuf, errsz, errmsg) < 0 ||
        !rt_q3_ensure_module(st, errcode, errbuf, errsz))
        return -1;
    uint64_t ptrs[9] = {0};
    for (int i = 0; i < ns; ++i)
        ptrs[i] = s[i] ? (uint64_t)s[i]->dev_ptr : 0u;
    bool wide = ((op == 4 || op == 5) && (pl.flags & 1u))
                    ? rt_q3_use_wide(st, (uint32_t)req.p[0], (uint32_t)req.p[4], (uint32_t)req.p[3])
                    : false;
    C8d2bQ3Exec ex = {0};
    if (c8d2b_q3_build_launch(op, (const uint8_t *)&pl, (int64_t)sizeof(pl), (const uint8_t *)req.p, 40,
                              (const uint8_t *)ptrs, (int64_t)sizeof(ptrs), wide ? 1 : 0, eps_bits,
                              (uint8_t *)&ex, (int64_t)sizeof(ex)) != 0 ||
        !rt_q3_exec_ok(&ex)) {
        RT_Q3_ERR("ERR_INVALID_ARG", "%s", errmsg);
        return -1;
    }
    for (int i = 0; i < (int)ex.n_launches; ++i) {
        C8d2bQ3K *K = &ex.k[i];
        if ((K->flags & 1) && ex.need_memset &&
            st->cu.cuMemsetD32Async((CUdeviceptr)ex.memset_ptr, 0u, (size_t)ex.memset_n, st->cu.stream) !=
                CUDA_SUCCESS) {
            RT_Q3_ERR("ERR_CUDA", "Q3_MOE_W4_DOWN_ACC: cuMemsetD32Async(down_tmp) failed");
            return -1;
        }
        void *params[20];
        for (int j = 0; j < (int)K->n_params; ++j)
            params[j] = &K->vals[j];
        if (rt_q3_launch_smem(st, (int)K->fn, (unsigned)K->gx, (unsigned)K->gy, (unsigned)K->bx, (unsigned)K->smem,
                              params, errcode, errbuf, errsz) < 0)
            return -1;
    }
    return 1;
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
    uint32_t uI = (uint32_t)req.p[2], uD = (uint32_t)req.p[3], u2I = 2u * uI, g32 = 128u;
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
    static const char *const suf[3] = {"gate", "up", "down"};
    char tname[160];
    for (int e = 0; ok && e < E; ++e) {
        int ti[3];
        for (int k = 0; k < 3; ++k) {
            snprintf(tname, sizeof(tname), "model.layers.%d.mlp.experts.%d.%s_proj.weight", layer_idx, e0 + e, suf[k]);
            ti[k] = rt_st_lookup(f, tname);
        }
        if (ti[0] < 0 || ti[1] < 0 || ti[2] < 0) {
            RT_Q3_ERR("ERR_NOT_FOUND", "Q3_LOAD_MOE_LAYER_W4: missing expert %d weight in layer %d", e0 + e, layer_idx);
            ok = false;
            break;
        }
        const RtStTensor *tg = &f->tensors[ti[0]], *tu = &f->tensors[ti[1]], *td = &f->tensors[ti[2]];
        const RtStShard *shg = &f->shards[tg->shard], *shu = &f->shards[tu->shard], *shd = &f->shards[td->shard];
        C8d2bQ3ExpMeta meta = {(uint64_t)(uint32_t)e, uI, uD, (uint32_t)req.p[6], (uint32_t)req.p[5],
                               pl.v[0], pl.v[1], pl.v[2], pl.v[3],
                               sl[0]->dev_ptr, sl[1]->dev_ptr, sl[2]->dev_ptr, sl[3]->dev_ptr,
                               shg->data_off, shu->data_off, shd->data_off};
        C8d2bQ3ExpPlan ep = {0};
        if (c8d2b_q3_plan_expert_load((const uint8_t *)&meta, (int64_t)sizeof(meta),
                                      (const uint8_t *)tg, (int64_t)sizeof(*tg),
                                      (const uint8_t *)tu, (int64_t)sizeof(*tu),
                                      (const uint8_t *)td, (int64_t)sizeof(*td),
                                      (uint8_t *)&ep, (int64_t)sizeof(ep)) != 0) {
            RT_Q3_ERR("ERR_INVALID_ARG", "Q3_LOAD_MOE_LAYER_W4: bad shape/dtype for expert %d layer %d", e, layer_idx);
            ok = false;
            break;
        }
        int sg_dt = (int)ep.sg_dt, su_dt = (int)ep.su_dt, sd_dt = (int)ep.sd_dt;
        CUdeviceptr dst_pgu = ep.dst_pgu, dst_sgu = ep.dst_sgu, dst_pdn = ep.dst_pdn, dst_sdn = ep.dst_sdn;
        uint32_t r0 = 0u, rI = uI;
        ok = rt_st_upload(st, s, shg, ep.g_off, ep.g_bytes, raw, NULL, errcode, errbuf, errsz);
        if (ok) {
            void *qp[] = {&raw, &sg_dt, &cbuf, &dst_sgu, &uI, &uD, &g32, &r0, &err};
            ok = rt_st_launch(st, s->fn_quant, ep.gu_qthreads, qp, errcode, errbuf, errsz) > 0;
        }
        if (ok) ok = rt_st_upload(st, s, shu, ep.u_off, ep.u_bytes, raw, NULL, errcode, errbuf, errsz);
        if (ok) {
            void *qp[] = {&raw, &su_dt, &cbuf, &dst_sgu, &uI, &uD, &g32, &rI, &err};
            ok = rt_st_launch(st, s->fn_quant, ep.gu_qthreads, qp, errcode, errbuf, errsz) > 0;
        }
        if (ok) {
            void *pp[] = {&cbuf, &dst_pgu, &u2I, &uD, &uD};
            ok = rt_st_launch(st, st->cu.fn_w4t_pack, pl.v[0], pp, errcode, errbuf, errsz) > 0;
        }
        if (ok && ep.d_contig)
            ok = rt_st_upload(st, s, shd, ep.d_off, ep.d_bytes, raw, NULL, errcode, errbuf, errsz);
        else if (ok)
            ok = rt_st_upload_strided_rows(st, s, shd, ep.d_off, uD, ep.d_row_stride, ep.d_col_off, ep.d_row_bytes,
                                           ep.d_row_bytes, raw, errcode, errbuf, errsz);
        if (ok) {
            void *qp[] = {&raw, &sd_dt, &cbuf, &dst_sdn, &uD, &uI, &g32, &r0, &err};
            ok = rt_st_launch(st, s->fn_quant, ep.dn_qthreads, qp, errcode, errbuf, errsz) > 0;
        }
        if (ok) {
            void *pp[] = {&cbuf, &dst_pdn, &uD, &uI, &uI};
            ok = rt_st_launch(st, st->cu.fn_w4t_pack, pl.v[1], pp, errcode, errbuf, errsz) > 0;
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

#include "q3_bf16_dispatch.h"
#endif

static int rt_cuda_qwen3_try_dispatch(RtState *st, const char *verb, char **toks, int ntoks, char *payload, size_t psz,
                                      char *errcode, char *errbuf, size_t errsz) {
    (void)psz;
    uint64_t want = 0;
    /* O(1): the longest Q3_ verb is 28 bytes, so 40 scanned bytes decide any token. */
    int64_t m =
        c8d2b_q3_match_verb((const uint8_t *)verb, (int64_t)strnlen(verb, 40), (int64_t)ntoks, (uint8_t *)&want, 8);
    if (m == 0) return 0;
    payload[0] = '\0';
#ifndef ALIEN_ML_HAVE_W4C_LEAVES
    (void)st;
    (void)toks;
    RT_Q3_ERR("ERR_NO_CUDA", "qwen3_moe requires -DALIEN_ML_HAVE_W4C_LEAVES + rt_w4c_qwen3_dcn_leaves.o");
    return -1;
#else
    if (m == -1) {
        RT_Q3_ERR("ERR_PARSE", "unknown Q3 verb");
        return -1;
    }
    if (m < 0) {
        RT_Q3_ERR("ERR_PARSE", "%s expects %" PRIu64 " arguments", verb, want);
        return -1;
    }
    if (!rt_l3_supported(st)) {
        RT_Q3_ERR("ERR_UNSUPPORTED", "Q3 kernels require an sm_80+ NVIDIA CUDA device");
        return -1;
    }
    char **a = toks + 3;
    switch (m - 1) {
    case 0:
        return rt_q3_ensure_module(st, errcode, errbuf, errsz) && rt_l3_ensure_module(st, errcode, errbuf, errsz) &&
                       rt_w4t_ensure_module(st, errcode, errbuf, errsz) &&
                       rt_q3_bf16_ensure_module(st, errcode, errbuf, errsz)
                   ? 1
                   : -1;
    case 1:
        return rt_q3_exec_op(
            st, 0, a, 9, (1u << 1) | (1u << 2), 5, true,
            "Q3_QKNORM_ROPE_KV_WRITE_BF16 expects qkv qnw|0 knw|0 cos sin slots q_out kc vc B Hq Hkv D bs eps",
            "Q3_QKNORM_ROPE_KV_WRITE_BF16: dims/dtype/shape/aliasing error", errcode, errbuf, errsz);
    case 2:
        return rt_q3_exec_op(st, 1, a, 3, (1u << 1) | (1u << 2), 4, true,
                             "Q3_QKNORM_QKV_BF16 expects qkv qnw|0 knw|0 T Hq Hkv D eps",
                             "Q3_QKNORM_QKV_BF16: dims/shape/aliasing error", errcode, errbuf, errsz);
    case 3:
        return rt_q3_exec_op(st, 2, a, 3, 0u, 4, false,
                             "Q3_MOE_ROUTE_TOPK expects logits topk_ids topk_weights T E K_top norm",
                             "Q3_MOE_ROUTE_TOPK: dims/dtype/shape/aliasing error", errcode, errbuf, errsz);
    case 4:
        return rt_q3_exec_op(st, 3, a, 3, 0u, 3, false,
                             "Q3_MOE_GROUP expects topk_ids exp_offsets sorted_pairs T E K_top",
                             "Q3_MOE_GROUP: dims/dtype/shape/aliasing error", errcode, errbuf, errsz);
    case 5:
        return rt_q3_exec_op(
            st, 4, a, 7, (1u << 4) | (1u << 5), 5, false,
            "Q3_MOE_W4_GATE_UP_SILU expects x packed_gu scales_gu topk_ids offs|0 pairs|0 inter T I D E K_top",
            "Q3_MOE_W4_GATE_UP_SILU: dims/dtype/shape/aliasing mismatch", errcode, errbuf, errsz);
    case 6:
        return rt_q3_exec_op(
            st, 5, a, 9, (1u << 5) | (1u << 6) | (1u << 7), 5, false,
            "Q3_MOE_W4_DOWN_ACC expects inter packed_dn scales_dn ids wts offs|0 pairs|0 down_tmp|0 out T D I E K_top",
            "Q3_MOE_W4_DOWN_ACC: dims/dtype/shape/aliasing mismatch", errcode, errbuf, errsz);
    case 7:
        return rt_q3_load_moe_layer_w4(st, a, ntoks - 3, errcode, errbuf, errsz);
    case 8:
        return rt_q3_exec_op(st, 7, a, 3, 0u, 3, false, "Q3_MOE_ROUTER_GEMV_BF16 expects x gate_w logits T E D",
                             "Q3_MOE_ROUTER_GEMV_BF16: dims/dtype/shape/aliasing mismatch", errcode, errbuf, errsz);
    case 10:
        return rt_q3_moe_bf16_gate_up_silu(st, a, errcode, errbuf, errsz);
    case 11:
        return rt_q3_moe_bf16_down_acc(st, a, errcode, errbuf, errsz);
    default: {
        int64_t wm = c8d2b_q3_parse_wide_mode((const uint8_t *)a[0], (int64_t)strnlen(a[0], 8));
        if (wm < 0) {
            RT_Q3_ERR("ERR_INVALID_ARG", "Q3_MOE_WIDE expects off|on|auto");
            return -1;
        }
        st->cu.q3_wide_mode = (int)wm;
        return 1;
    }
    }
#endif
}

#endif /* ALIEN_ML_RT_CUDA_QWEN3_MOE_H */
