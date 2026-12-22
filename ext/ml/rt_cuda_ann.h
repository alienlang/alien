#ifndef ALIEN_ML_RT_CUDA_ANN_H
#define ALIEN_ML_RT_CUDA_ANN_H

/* Native GPU RAG & Vector-Search Kernels (Wave 5, sm_80+, stream-ordered & CUDA-Graph capturable).
 * Pure-CPU validation, alignment/overlap/alias checks, Top-K chunking, and IVF search planning
 * live in freestanding Typed Alien-S leaves: ext/ml/kernels/rt_ann_leaves.aln. */

#include <stddef.h>
#include "rt_common.h"

#if defined(ALIEN_ML_HAVE_GENERATED_PTX) && !defined(ALIEN_ML_HAVE_W4B_LEAVES)
#error "ext/ml/rt_cuda_ann.h requires -DALIEN_ML_HAVE_W4B_LEAVES + rt_ann_leaves.o on PTX builds"
#endif

#ifdef ALIEN_ML_HAVE_GENERATED_PTX
#include "rt_cuda_ann_ptx.h"
#endif

enum {
    RT_ANN_FN_QKNORM_ROPE_SPLIT = 0,
    RT_ANN_FN_ATTN_MERGE_LSE,
    RT_ANN_FN_POOL_L2NORM,
    RT_ANN_FN_RERANK_SCORE,
    RT_ANN_FN_TOPK_STAGE1,
    RT_ANN_FN_TOPK_MERGE,
    RT_ANN_FN_QUANT_QUERY_SQ8,
    RT_ANN_FN_IVF_COUNT,
    RT_ANN_FN_IVF_PREFIX_SUM,
    RT_ANN_FN_IVF_SCATTER_SQ8,
    RT_ANN_FN_IVF_SCAN_SINGLE,
    RT_ANN_FN_IVF_GROUP_SCATTER,
    RT_ANN_FN_IVF_SCAN_MULTI,
    RT_ANN_FN_KMEANS_ACCUM,
    RT_ANN_FN_KMEANS_NORM,
    RT_ANN_FN_GEN_CLUSTERED,
    RT_ANN_NFN
};

#define RT_ANN_ERR(code, ...) do { \
    strcpy(errcode, (code)); \
    snprintf(errbuf, errsz, __VA_ARGS__); \
} while (0)

#ifdef ALIEN_ML_HAVE_W4B_LEAVES
typedef struct {
    uint32_t present, dtype, esz, pad;
    int64_t numel;
    uint64_t dev_ptr, ov_len, off_elems, slot_ptr;
} W4bAnnSlot;

typedef struct {
    uint32_t op, pad0;
    int64_t p[5];
    uint32_t f0, pad1;
    uint64_t rsv;
    W4bAnnSlot slots[14];
} W4bAnnReq;

typedef struct {
    uint32_t mode, slices, c, gx, gy, bx, smem, aux0, aux1, aux2;
    uint64_t part_elems, vptr, pad;
} W4bAnnPlan;

_Static_assert(DT_F32 == 0 && DT_I32 == 2 && DT_U32 == 3 && DT_BF16 == 8 && DT_U8 == 9, "W4bAnn RtDtype enum pin");
_Static_assert(sizeof(W4bAnnSlot) == 56 && offsetof(W4bAnnSlot, dtype) == 4 && offsetof(W4bAnnSlot, esz) == 8 &&
               offsetof(W4bAnnSlot, numel) == 16 && offsetof(W4bAnnSlot, dev_ptr) == 24 &&
               offsetof(W4bAnnSlot, ov_len) == 32 && offsetof(W4bAnnSlot, off_elems) == 40 &&
               offsetof(W4bAnnSlot, slot_ptr) == 48, "W4bAnnSlot layout pin");
_Static_assert(sizeof(W4bAnnReq) == 848 && offsetof(W4bAnnReq, p) == 8 && offsetof(W4bAnnReq, f0) == 48 &&
               offsetof(W4bAnnReq, slots) == 64, "W4bAnnReq layout pin");
_Static_assert(sizeof(W4bAnnPlan) == 64 && offsetof(W4bAnnPlan, slices) == 4 && offsetof(W4bAnnPlan, c) == 8 &&
               offsetof(W4bAnnPlan, gx) == 12 && offsetof(W4bAnnPlan, gy) == 16 && offsetof(W4bAnnPlan, bx) == 20 &&
               offsetof(W4bAnnPlan, smem) == 24 && offsetof(W4bAnnPlan, aux0) == 28 &&
               offsetof(W4bAnnPlan, aux1) == 32 && offsetof(W4bAnnPlan, aux2) == 36 &&
               offsetof(W4bAnnPlan, part_elems) == 40 && offsetof(W4bAnnPlan, vptr) == 48 &&
               offsetof(W4bAnnPlan, pad) == 56, "W4bAnnPlan layout pin");

extern int64_t w4b_ann_plan_op(const uint8_t *req, int64_t rlen, uint8_t *out, int64_t olen);

static bool rt_ann_slot_off(RtState *st, const char *tok, bool opt, RtSlot **out, uint64_t *off_elems) {
    *off_elems = 0u;
    const char *plus = strchr(tok, '+');
    if (!plus) {
        uint64_t h = 0;
        if (!rt_parse_u64(tok, &h)) return false;
        if (h == 0) { *out = NULL; return opt; }
        RtSlot *s = rt_lookup_handle(st, h);
        if (!s || !s->is_cuda || !s->dev_ptr) return false;
        *out = s;
        return true;
    }
    size_t hlen = (size_t)(plus - tok);
    if (hlen == 0 || hlen >= 32) return false;
    char hbuf[32];
    memcpy(hbuf, tok, hlen);
    hbuf[hlen] = '\0';
    uint64_t h = 0, off = 0;
    if (!rt_parse_u64(hbuf, &h) || h == 0 || !rt_parse_u64(plus + 1, &off)) return false;
    RtSlot *s = rt_lookup_handle(st, h);
    if (!s || !s->is_cuda || !s->dev_ptr || s->numel < 0 || off > (uint64_t)s->numel) return false;
    *out = s;
    *off_elems = off;
    return true;
}

static bool rt_ann_parse_f32(const char *s, float *out) {
    if (!s || !s[0]) return false;
    char *end = NULL;
    double v = strtod(s, &end);
    if (!end || *end != '\0' || !isfinite(v)) return false;
    *out = (float)v;
    return true;
}

static bool rt_ann_prep_plan(RtState *st, int op, char **a, int nslots, uint32_t opt_mask, int off_slot,
                             int nints, bool has_f0, RtSlot *sl[14], W4bAnnReq *req, W4bAnnPlan *pl,
                             float *f0_out, const char *verb, char *errcode, char *errbuf, size_t errsz) {
    memset(req, 0, sizeof(*req));
    memset(pl, 0, sizeof(*pl));
    req->op = (uint32_t)op;
    for (int i = 0; i < nslots; ++i) {
        uint64_t off = 0u;
        bool opt = ((opt_mask >> i) & 1u) != 0u;
        if (!rt_ann_slot_off(st, a[i], opt, &sl[i], &off) || (i != off_slot && off != 0u)) {
            RT_ANN_ERR("ERR_INVALID_ARG", "%s: invalid slot argument", verb);
            return false;
        }
        if (sl[i]) {
            uint64_t ov = (uint64_t)(sl[i]->nbytes > sl[i]->alloc_bytes ? sl[i]->nbytes : sl[i]->alloc_bytes);
            req->slots[i] = (W4bAnnSlot){ 1u, (uint32_t)sl[i]->dtype, (uint32_t)rt_dtype_size(sl[i]->dtype), 0u,
                                          sl[i]->numel, (uint64_t)sl[i]->dev_ptr, ov, off, (uint64_t)(uintptr_t)sl[i] };
        }
    }
    for (int i = 0; i < nints; ++i) {
        int v = 0;
        if (!rt_parse_int(a[nslots + i], &v)) {
            RT_ANN_ERR("ERR_INVALID_ARG", "%s: invalid integer argument", verb);
            return false;
        }
        req->p[i] = (int64_t)v;
    }
    if (has_f0) {
        float fv = 0.0f;
        if (!rt_ann_parse_f32(a[nslots + nints], &fv)) {
            RT_ANN_ERR("ERR_INVALID_ARG", "%s: invalid float argument", verb);
            return false;
        }
        uint32_t fb = 0u;
        memcpy(&fb, &fv, 4u);
        req->f0 = fb;
        if (f0_out) *f0_out = fv;
    }
    int64_t rc = w4b_ann_plan_op((const uint8_t *)req, (int64_t)sizeof(*req), (uint8_t *)pl, (int64_t)sizeof(*pl));
    if (rc < 0) {
        static const char *const em[7] = {
            "ok", "invalid args", "shape overflow", "slot dtype/size/alignment mismatch",
            "output aliasing not allowed", "grid overflow", "multi-query scratch slot mismatch"
        };
        int64_t idx = -rc;
        RT_ANN_ERR("ERR_INVALID_ARG", "%s: %s", verb, (idx >= 1 && idx <= 6) ? em[idx] : "invalid args");
        return false;
    }
    return true;
}
#endif /* ALIEN_ML_HAVE_W4B_LEAVES */

static bool rt_ann_ensure_module(RtState *st, char *errcode, char *errbuf, size_t errsz) {
    if (st->cu.ann_mod) return true;
    if (st->cu.is_capturing) {
        RT_ANN_ERR("ERR_CAPTURE", "run ANN_PREPARE before CUDA Graph capture");
        return false;
    }
#ifndef ALIEN_ML_HAVE_GENERATED_PTX
    RT_ANN_ERR("ERR_NO_CUDA", "ann built without generated PTX overlay");
    return false;
#else
    CUmodule mod = NULL;
    CUresult r = st->cu.cuModuleLoadDataEx(&mod, RT_ANN_PTX, 0, NULL, NULL);
    if (r != CUDA_SUCCESS || !mod) {
        RT_ANN_ERR("ERR_CUDA", "cuModuleLoadDataEx(ann) failed: %d", r);
        return false;
    }
    static const char *const names[RT_ANN_NFN] = {
        "ann_qknorm_rope_split_bf16", "ann_attn_merge_lse_bf16", "ann_pool_l2norm_bf16", "ann_rerank_score_bf16",
        "ann_topk_stage1_f32", "ann_topk_merge_f32", "ann_quant_query_sq8", "ann_ivf_count",
        "ann_ivf_prefix_sum", "ann_ivf_scatter_sq8", "ann_ivf_sq8_scan_single", "ann_ivf_group_scatter",
        "ann_ivf_sq8_scan_multi", "ann_kmeans_accum_bf16", "ann_kmeans_norm_bf16", "ann_gen_clustered_bf16",
    };
    CUfunction fn[RT_ANN_NFN];
    for (int i = 0; i < RT_ANN_NFN; ++i) {
        if (st->cu.cuModuleGetFunction(&fn[i], mod, names[i]) != CUDA_SUCCESS) {
            st->cu.cuModuleUnload(mod);
            RT_ANN_ERR("ERR_CUDA", "cuModuleGetFunction(%s) failed", names[i]);
            return false;
        }
    }
    st->cu.ann_mod = mod;
    for (int i = 0; i < RT_ANN_NFN; ++i) st->cu.ann_fn[i] = fn[i];
    return true;
#endif
}

#ifdef ALIEN_ML_HAVE_W4B_LEAVES
static int rt_ann_launch(RtState *st, int fn, unsigned gx, unsigned gy, unsigned bx, unsigned smem,
                         void **params, char *errcode, char *errbuf, size_t errsz) {
    if (gx == 0u || gy == 0u) return 1;
    CUresult r = st->cu.cuLaunchKernel(st->cu.ann_fn[fn], gx, gy, 1u, bx, 1u, 1u, smem, st->cu.stream, params, NULL);
    if (r != CUDA_SUCCESS) {
        RT_ANN_ERR("ERR_CUDA", "ann kernel %d launch failed: %d", fn, r);
        return -1;
    }
    st->cuda_launches++;
    return 1;
}

static int rt_ann_exec_ivf_search(RtState *st, RtSlot *sl[14], const W4bAnnReq *req, const W4bAnnPlan *pl,
                                  char *errcode, char *errbuf, size_t errsz) {
    CUdeviceptr pqc = sl[0]->dev_ptr, pqg = sl[1]->dev_ptr, ppids = sl[2]->dev_ptr, ploffs = sl[3]->dev_ptr;
    CUdeviceptr pdbc = sl[4]->dev_ptr, pdbs = sl[5]->dev_ptr, pdbi = sl[6]->dev_ptr;
    CUdeviceptr ppv = sl[7]->dev_ptr, ppi = sl[8]->dev_ptr, pov = sl[9]->dev_ptr, poi = sl[10]->dev_ptr;
    uint32_t uQ = (uint32_t)req->p[0], uD = (uint32_t)req->p[1], uL = (uint32_t)req->p[2];
    uint32_t uP = (uint32_t)req->p[3], uK = (uint32_t)req->p[4], uMaxN = pl->aux0, slc = pl->slices;
    if (pl->mode == 0u) {
        void *p1[] = {&pqc, &pqg, &ppids, &ploffs, &pdbc, &pdbs, &pdbi, &ppv, &ppi,
                      &uQ, &uD, &uL, &uP, &slc, &uK, &uMaxN};
        if (rt_ann_launch(st, RT_ANN_FN_IVF_SCAN_SINGLE, uP * slc, uQ, 256u, pl->smem, p1, errcode, errbuf, errsz) < 0)
            return -1;
    } else {
        CUdeviceptr plqcnt = sl[11]->dev_ptr, plqoff = sl[12]->dev_ptr, plqp = sl[13]->dev_ptr;
        if (st->cu.cuMemsetD32Async(plqcnt, 0u, uL, st->cu.stream) != CUDA_SUCCESS ||
            st->cu.cuMemsetD32Async(ppi, 0xffffffffu, (size_t)pl->part_elems, st->cu.stream) != CUDA_SUCCESS) {
            RT_ANN_ERR("ERR_CUDA", "ANN_IVF_SEARCH_SQ8: cuMemsetD32Async(scratch) failed");
            return -1;
        }
        uint32_t tot_qp = pl->aux2;
        void *pc[] = {&ppids, &plqcnt, &tot_qp, &uL};
        if (rt_ann_launch(st, RT_ANN_FN_IVF_COUNT, (tot_qp + 255u) / 256u, 1u, 256u, 0u, pc, errcode, errbuf, errsz) < 0)
            return -1;
        void *ps[] = {&plqcnt, &plqoff, &uL};
        if (rt_ann_launch(st, RT_ANN_FN_IVF_PREFIX_SUM, 1u, 1u, 256u, 0u, ps, errcode, errbuf, errsz) < 0)
            return -1;
        if (!st->cu.cuMemcpyDtoDAsync_v2 ||
            st->cu.cuMemcpyDtoDAsync_v2(plqcnt, plqoff, (size_t)uL * 4u, st->cu.stream) != CUDA_SUCCESS) {
            RT_ANN_ERR("ERR_CUDA", "ANN_IVF_SEARCH_SQ8: cuMemcpyDtoDAsync(cursors) failed");
            return -1;
        }
        void *pg[] = {&ppids, &plqcnt, &plqp, &uQ, &uL, &uP, &tot_qp};
        if (rt_ann_launch(st, RT_ANN_FN_IVF_GROUP_SCATTER, (tot_qp + 255u) / 256u, 1u, 256u, 0u, pg, errcode, errbuf, errsz) < 0)
            return -1;
        void *pm[] = {&pqc, &pqg, &ploffs, &plqoff, &plqp, &pdbc, &pdbs, &pdbi, &ppv, &ppi,
                      &uQ, &uD, &uL, &uP, &uK, &uMaxN};
        if (rt_ann_launch(st, RT_ANN_FN_IVF_SCAN_MULTI, uL, 1u, 256u, pl->smem, pm, errcode, errbuf, errsz) < 0)
            return -1;
    }
    uint32_t M_merge = pl->aux1;
    void *p2[] = {&ppv, &ppi, &pov, &poi, &uQ, &M_merge, &uK};
    return rt_ann_launch(st, RT_ANN_FN_TOPK_MERGE, uQ, 1u, 256u, 0u, p2, errcode, errbuf, errsz);
}
#endif /* ALIEN_ML_HAVE_W4B_LEAVES */

static int rt_cuda_ann_try_dispatch(RtState *st, const char *verb, char **toks, int ntoks,
                                    char *payload, size_t psz, char *errcode, char *errbuf, size_t errsz) {
    if (strncmp(verb, "ANN_", 4) != 0) return 0;
    payload[0] = '\0';
    static const struct { const char *name; uint8_t nargs, nslots, nints, has_f0; int8_t off_sl; uint16_t opt; } verbs[] = {
        {"ANN_PREPARE", 0, 0, 0, 0, -1, 0},
        {"ANN_QKNORM_ROPE_SPLIT_BF16", 14, 9, 4, 1, -1, 0},
        {"ANN_ATTN_MERGE_LSE_BF16", 8, 5, 3, 0, -1, 0},
        {"ANN_POOL_L2NORM_BF16", 8, 4, 3, 1, -1, 12},
        {"ANN_RERANK_SCORE_BF16", 9, 6, 3, 0, -1, 32},
        {"ANN_TOPK_PLAN", 3, 0, 3, 0, -1, 0},
        {"ANN_TOPK_F32", 8, 5, 3, 0, -1, 24},
        {"ANN_TOPK_MERGE_F32", 7, 4, 3, 0, -1, 0},
        {"ANN_QUANT_QUERY_SQ8", 5, 3, 2, 0, -1, 0},
        {"ANN_IVF_COUNT", 4, 2, 2, 0, -1, 0},
        {"ANN_IVF_PREFIX_SUM", 3, 2, 1, 0, -1, 0},
        {"ANN_IVF_SCATTER_SQ8", 10, 6, 4, 0, 0, 0},
        {"ANN_IVF_PLAN", 4, 0, 4, 0, -1, 0},
        {"ANN_IVF_SEARCH_SQ8", 19, 14, 5, 0, -1, 14336},
        {"ANN_KMEANS_ACCUM", 7, 4, 3, 0, 0, 0},
        {"ANN_KMEANS_NORM", 5, 3, 2, 0, -1, 0},
        {"ANN_GEN_CLUSTERED_BF16", 9, 3, 4, 1, -1, 4},
    };
    int vi = -1;
    for (int i = 0; i < (int)(sizeof(verbs) / sizeof(verbs[0])); ++i)
        if (strcmp(verb, verbs[i].name) == 0) vi = i;
    if (vi < 0) return 0;
    if (ntoks != 3 + verbs[vi].nargs) {
        RT_ANN_ERR("ERR_PARSE", "%s expects %d arguments", verb, (int)verbs[vi].nargs);
        return -1;
    }
    if (!rt_l3_supported(st)) {
        RT_ANN_ERR("ERR_UNSUPPORTED", "ANN kernels require an sm_80+ NVIDIA CUDA device");
        return -1;
    }
    if (vi == 0) return rt_ann_ensure_module(st, errcode, errbuf, errsz) ? 1 : -1;
#ifndef ALIEN_ML_HAVE_W4B_LEAVES
    (void)toks; (void)psz;
    RT_ANN_ERR("ERR_NO_CUDA", "ann requires -DALIEN_ML_HAVE_W4B_LEAVES");
    return -1;
#else
    char **a = toks + 3;
    RtSlot *sl[14] = {0};
    W4bAnnReq req;
    W4bAnnPlan pl;
    float f0 = 0.0f;
    int seed = 0;
    if (vi == 16 && !rt_parse_int(a[8], &seed)) {
        RT_ANN_ERR("ERR_INVALID_ARG", "ANN_GEN_CLUSTERED_BF16: invalid seed");
        return -1;
    }
    if (!rt_ann_prep_plan(st, vi, a, verbs[vi].nslots, verbs[vi].opt, verbs[vi].off_sl,
                          verbs[vi].nints, verbs[vi].has_f0 != 0, sl, &req, &pl, &f0,
                          verb, errcode, errbuf, errsz))
        return -1;
    if (vi == 5) { snprintf(payload, psz, "%u %" PRIu64, pl.c, pl.part_elems); return 1; }
    if (vi == 12) { snprintf(payload, psz, "%u %u %" PRIu64, pl.mode, pl.slices, pl.part_elems); return 1; }
    if (!rt_ann_ensure_module(st, errcode, errbuf, errsz)) return -1;
    uint32_t u0 = (uint32_t)req.p[0], u1 = (uint32_t)req.p[1], u2 = (uint32_t)req.p[2], u3 = (uint32_t)req.p[3];
    CUdeviceptr dp[9] = {0};
    for (int i = 0; i < verbs[vi].nslots && i < 9; ++i) dp[i] = sl[i] ? sl[i]->dev_ptr : 0;
    switch (vi) {
        case 1: {
            uint32_t uMP = pl.aux0;
            void *p[] = {&dp[0], &dp[1], &dp[2], &dp[3], &dp[4], &dp[5], &dp[6], &dp[7], &dp[8], &u0, &u1, &u2, &u3, &uMP, &f0};
            return rt_ann_launch(st, RT_ANN_FN_QKNORM_ROPE_SPLIT, pl.gx, pl.gy, pl.bx, 0u, p, errcode, errbuf, errsz);
        }
        case 2: {
            void *p[] = {&dp[0], &dp[1], &dp[2], &dp[3], &dp[4], &u0, &u1, &u2};
            return rt_ann_launch(st, RT_ANN_FN_ATTN_MERGE_LSE, pl.gx, pl.gy, pl.bx, 0u, p, errcode, errbuf, errsz);
        }
        case 3: {
            void *p[] = {&dp[0], &dp[1], &dp[2], &dp[3], &u0, &u1, &u2, &f0};
            return rt_ann_launch(st, RT_ANN_FN_POOL_L2NORM, pl.gx, pl.gy, pl.bx, 0u, p, errcode, errbuf, errsz);
        }
        case 4: {
            void *p[] = {&dp[0], &dp[1], &dp[2], &dp[3], &dp[4], &dp[5], &u0, &u1, &u2};
            return rt_ann_launch(st, RT_ANN_FN_RERANK_SCORE, pl.gx, pl.gy, pl.bx, 0u, p, errcode, errbuf, errsz);
        }
        case 6: {
            CUdeviceptr pov = (pl.c == 1u) ? dp[1] : dp[3], poi = (pl.c == 1u) ? dp[2] : dp[4];
            uint32_t C = pl.c, M = pl.aux1;
            void *p1[] = {&dp[0], &pov, &poi, &u0, &u1, &u2, &C};
            if (rt_ann_launch(st, RT_ANN_FN_TOPK_STAGE1, pl.gx, pl.gy, pl.bx, 0u, p1, errcode, errbuf, errsz) < 0) return -1;
            if (C == 1u) return 1;
            void *p2[] = {&pov, &poi, &dp[1], &dp[2], &u0, &M, &u2};
            return rt_ann_launch(st, RT_ANN_FN_TOPK_MERGE, u0, 1u, 256u, 0u, p2, errcode, errbuf, errsz);
        }
        case 7: {
            void *p[] = {&dp[0], &dp[1], &dp[2], &dp[3], &u0, &u1, &u2};
            return rt_ann_launch(st, RT_ANN_FN_TOPK_MERGE, pl.gx, pl.gy, pl.bx, 0u, p, errcode, errbuf, errsz);
        }
        case 8: {
            uint32_t is_bf = pl.aux0;
            void *p[] = {&dp[0], &dp[1], &dp[2], &u0, &u1, &is_bf};
            return rt_ann_launch(st, RT_ANN_FN_QUANT_QUERY_SQ8, pl.gx, pl.gy, pl.bx, 0u, p, errcode, errbuf, errsz);
        }
        case 9: {
            void *p[] = {&dp[0], &dp[1], &u0, &u1};
            return rt_ann_launch(st, RT_ANN_FN_IVF_COUNT, pl.gx, pl.gy, pl.bx, 0u, p, errcode, errbuf, errsz);
        }
        case 10: {
            void *p[] = {&dp[0], &dp[1], &u0};
            return rt_ann_launch(st, RT_ANN_FN_IVF_PREFIX_SUM, pl.gx, pl.gy, pl.bx, 0u, p, errcode, errbuf, errsz);
        }
        case 11: {
            CUdeviceptr pv = (CUdeviceptr)pl.vptr;
            uint32_t uMaxN = pl.aux0, is_bf = pl.aux1;
            void *p[] = {&pv, &dp[1], &dp[2], &dp[3], &dp[4], &dp[5], &u0, &u1, &u2, &uMaxN, &u3, &is_bf};
            return rt_ann_launch(st, RT_ANN_FN_IVF_SCATTER_SQ8, pl.gx, pl.gy, pl.bx, 0u, p, errcode, errbuf, errsz);
        }
        case 13:
            return rt_ann_exec_ivf_search(st, sl, &req, &pl, errcode, errbuf, errsz);
        case 14: {
            CUdeviceptr pv = (CUdeviceptr)pl.vptr;
            void *p[] = {&pv, &dp[1], &dp[2], &dp[3], &u0, &u1, &u2};
            return rt_ann_launch(st, RT_ANN_FN_KMEANS_ACCUM, pl.gx, pl.gy, pl.bx, 0u, p, errcode, errbuf, errsz);
        }
        case 15: {
            void *p[] = {&dp[0], &dp[1], &dp[2], &u0, &u1};
            return rt_ann_launch(st, RT_ANN_FN_KMEANS_NORM, pl.gx, pl.gy, pl.bx, 0u, p, errcode, errbuf, errsz);
        }
        default: {
            uint32_t uSeed = (uint32_t)seed;
            void *p[] = {&dp[0], &dp[1], &dp[2], &u0, &u1, &u2, &u3, &f0, &uSeed};
            return rt_ann_launch(st, RT_ANN_FN_GEN_CLUSTERED, pl.gx, pl.gy, pl.bx, 0u, p, errcode, errbuf, errsz);
        }
    }
#endif
}

#endif /* ALIEN_ML_RT_CUDA_ANN_H */
