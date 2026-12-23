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
#ifndef ALIEN_ML_HAVE_C8D2A_LEAVES
#error "rt_cuda_ann.h requires -DALIEN_ML_HAVE_C8D2A_LEAVES + rt_c8d2a_ann_serve_leaves.o"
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

_Static_assert(RT_ANN_FN_QKNORM_ROPE_SPLIT == 0 && RT_ANN_FN_ATTN_MERGE_LSE == 1 && RT_ANN_FN_POOL_L2NORM == 2 &&
               RT_ANN_FN_RERANK_SCORE == 3 && RT_ANN_FN_TOPK_STAGE1 == 4 && RT_ANN_FN_TOPK_MERGE == 5 &&
               RT_ANN_FN_QUANT_QUERY_SQ8 == 6 && RT_ANN_FN_IVF_COUNT == 7 && RT_ANN_FN_IVF_PREFIX_SUM == 8 &&
               RT_ANN_FN_IVF_SCATTER_SQ8 == 9 && RT_ANN_FN_IVF_SCAN_SINGLE == 10 && RT_ANN_FN_IVF_GROUP_SCATTER == 11 &&
               RT_ANN_FN_IVF_SCAN_MULTI == 12 && RT_ANN_FN_KMEANS_ACCUM == 13 && RT_ANN_FN_KMEANS_NORM == 14 &&
               RT_ANN_FN_GEN_CLUSTERED == 15 && RT_ANN_NFN == 16, "c8d2a_ann_verb_info function ids");

typedef struct {
    uint8_t vi, nargs, nslots, nints, has_f0;
    int8_t off_sl;
    uint16_t opt_mask;
    uint8_t fn_id, kind, pad[6];
} C8d2aAnnMeta;
_Static_assert(sizeof(C8d2aAnnMeta) == 16 && offsetof(C8d2aAnnMeta, opt_mask) == 6 &&
               offsetof(C8d2aAnnMeta, fn_id) == 8 && offsetof(C8d2aAnnMeta, kind) == 9, "C8d2aAnnMeta layout pin");
extern int64_t c8d2a_ann_verb_info(const uint8_t *verb, int64_t vlen, int64_t ntoks, uint8_t *out, int64_t olen);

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
extern int64_t c8d2a_ann_parse_tok(const uint8_t *tok, int64_t tlen, int64_t opt, uint8_t *out, int64_t olen);
extern int64_t c8d2a_ann_pack_slot(int64_t is_cuda, uint64_t dev_ptr, int64_t numel, uint64_t nbytes,
                                   uint64_t alloc_bytes, int64_t dtype, int64_t esz, uint64_t off, uint64_t slot_ptr,
                                   int64_t allow_off, uint8_t *out, int64_t olen);
extern int64_t c8d2a_ann_ivf_grids(int64_t up, int64_t slc, int64_t tot_qp, int64_t ul, uint8_t *out, int64_t olen);

static bool rt_ann_parse_f32(const char *s, float *out) {
    if (!s || !s[0]) return false;
    char *end = NULL;
    double v = strtod(s, &end);
    if (!end || *end != '\0' || !isfinite(v)) return false;
    *out = (float)v;
    return true;
}

static bool rt_ann_prep_plan(RtState *st, const C8d2aAnnMeta *m, char **a, RtSlot *sl[14], W4bAnnReq *req,
                             W4bAnnPlan *pl, float *f0_out, const char *verb,
                             char *errcode, char *errbuf, size_t errsz) {
    memset(req, 0, sizeof(*req));
    memset(pl, 0, sizeof(*pl));
    req->op = (uint32_t)m->vi;
    for (int i = 0; i < (int)m->nslots; ++i) {
        uint64_t pair[2] = {0, 0};
        int64_t prc = c8d2a_ann_parse_tok((const uint8_t *)a[i], (int64_t)strlen(a[i]),
                                          ((m->opt_mask >> i) & 1u) != 0u ? 1 : 0, (uint8_t *)pair, 16);
        if (prc < 0) {
            RT_ANN_ERR("ERR_INVALID_ARG", "%s: invalid slot argument", verb);
            return false;
        }
        if (prc == 0)
            continue;
        RtSlot *s = rt_lookup_handle(st, pair[0]);
        if (!s || c8d2a_ann_pack_slot(s->is_cuda ? 1 : 0, (uint64_t)s->dev_ptr, s->numel, (uint64_t)s->nbytes,
                                      (uint64_t)s->alloc_bytes, (int64_t)s->dtype, (int64_t)rt_dtype_size(s->dtype),
                                      pair[1], (uint64_t)(uintptr_t)s, i == (int)m->off_sl ? 1 : 0,
                                      (uint8_t *)&req->slots[i], (int64_t)sizeof(W4bAnnSlot)) < 0) {
            RT_ANN_ERR("ERR_INVALID_ARG", "%s: invalid slot argument", verb);
            return false;
        }
        sl[i] = s;
    }
    for (int i = 0; i < (int)m->nints; ++i) {
        int v = 0;
        if (!rt_parse_int(a[m->nslots + i], &v)) {
            RT_ANN_ERR("ERR_INVALID_ARG", "%s: invalid integer argument", verb);
            return false;
        }
        req->p[i] = (int64_t)v;
    }
    if (m->has_f0) {
        float fv = 0.0f;
        if (!rt_ann_parse_f32(a[m->nslots + m->nints], &fv)) {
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

RT_MAYBE_UNUSED static bool rt_ann_ensure_module(RtState *st, char *errcode, char *errbuf, size_t errsz) {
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
    uint64_t g[3] = {0};
    if (c8d2a_ann_ivf_grids(uP, slc, pl->aux2, uL, (uint8_t *)g, sizeof(g)) < 0) {
        RT_ANN_ERR("ERR_INVALID_ARG", "ANN_IVF_SEARCH_SQ8: grid overflow");
        return -1;
    }
    if (pl->mode == 0u) {
        void *p1[] = {&pqc, &pqg, &ppids, &ploffs, &pdbc, &pdbs, &pdbi, &ppv, &ppi,
                      &uQ, &uD, &uL, &uP, &slc, &uK, &uMaxN};
        if (rt_ann_launch(st, RT_ANN_FN_IVF_SCAN_SINGLE, (unsigned)g[0], uQ, 256u, pl->smem, p1, errcode, errbuf, errsz) < 0)
            return -1;
    } else {
        CUdeviceptr plqcnt = sl[11]->dev_ptr, plqoff = sl[12]->dev_ptr, plqp = sl[13]->dev_ptr;
        if (!st->cu.cuMemsetD32Async || st->cu.cuMemsetD32Async(plqcnt, 0u, uL, st->cu.stream) != CUDA_SUCCESS ||
            st->cu.cuMemsetD32Async(ppi, 0xffffffffu, (size_t)pl->part_elems, st->cu.stream) != CUDA_SUCCESS) {
            RT_ANN_ERR("ERR_CUDA", "ANN_IVF_SEARCH_SQ8: cuMemsetD32Async(scratch) failed");
            return -1;
        }
        uint32_t tot_qp = pl->aux2;
        void *pc[] = {&ppids, &plqcnt, &tot_qp, &uL};
        if (rt_ann_launch(st, RT_ANN_FN_IVF_COUNT, (unsigned)g[1], 1u, 256u, 0u, pc, errcode, errbuf, errsz) < 0)
            return -1;
        void *ps[] = {&plqcnt, &plqoff, &uL};
        if (rt_ann_launch(st, RT_ANN_FN_IVF_PREFIX_SUM, 1u, 1u, 256u, 0u, ps, errcode, errbuf, errsz) < 0)
            return -1;
        if (!st->cu.cuMemcpyDtoDAsync_v2 ||
            st->cu.cuMemcpyDtoDAsync_v2(plqcnt, plqoff, (size_t)g[2], st->cu.stream) != CUDA_SUCCESS) {
            RT_ANN_ERR("ERR_CUDA", "ANN_IVF_SEARCH_SQ8: cuMemcpyDtoDAsync(cursors) failed");
            return -1;
        }
        void *pg[] = {&ppids, &plqcnt, &plqp, &uQ, &uL, &uP, &tot_qp};
        if (rt_ann_launch(st, RT_ANN_FN_IVF_GROUP_SCATTER, (unsigned)g[1], 1u, 256u, 0u, pg, errcode, errbuf, errsz) < 0)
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
    C8d2aAnnMeta meta = {0};
    int64_t vi = c8d2a_ann_verb_info((const uint8_t *)verb, strnlen(verb, 27), (int64_t)ntoks,
                                     (uint8_t *)&meta, (int64_t)sizeof(meta));
    if (vi == -1)
        return 0;
    if (vi == -2) {
        RT_ANN_ERR("ERR_PARSE", "%s expects %d arguments", verb, (int)meta.nargs);
        return -1;
    }
    if (!rt_l3_supported(st)) {
        RT_ANN_ERR("ERR_UNSUPPORTED", "ANN kernels require an sm_80+ NVIDIA CUDA device");
        return -1;
    }
    if (vi == 0)
        return rt_ann_ensure_module(st, errcode, errbuf, errsz) ? 1 : -1;
#ifndef ALIEN_ML_HAVE_W4B_LEAVES
    (void)toks;
    (void)psz;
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
    if (!rt_ann_prep_plan(st, &meta, a, sl, &req, &pl, &f0, verb, errcode, errbuf, errsz))
        return -1;
    if (vi == 5) { snprintf(payload, psz, "%u %" PRIu64, pl.c, pl.part_elems); return 1; }
    if (vi == 12) { snprintf(payload, psz, "%u %u %" PRIu64, pl.mode, pl.slices, pl.part_elems); return 1; }
    if (!rt_ann_ensure_module(st, errcode, errbuf, errsz)) return -1;
    if (vi == 13)
        return rt_ann_exec_ivf_search(st, sl, &req, &pl, errcode, errbuf, errsz);
    uint32_t u[4] = {(uint32_t)req.p[0], (uint32_t)req.p[1], (uint32_t)req.p[2], (uint32_t)req.p[3]};
    CUdeviceptr dp[9] = {0};
    for (int i = 0; i < (int)meta.nslots && i < 9; ++i)
        dp[i] = sl[i] ? sl[i]->dev_ptr : 0;
    if (vi == 6) {
        CUdeviceptr pov = (pl.c == 1u) ? dp[1] : dp[3], poi = (pl.c == 1u) ? dp[2] : dp[4];
        uint32_t C = pl.c, M = pl.aux1;
        void *p1[] = {&dp[0], &pov, &poi, &u[0], &u[1], &u[2], &C};
        if (rt_ann_launch(st, RT_ANN_FN_TOPK_STAGE1, pl.gx, pl.gy, pl.bx, 0u, p1, errcode, errbuf, errsz) < 0)
            return -1;
        if (C == 1u)
            return 1;
        void *p2[] = {&pov, &poi, &dp[1], &dp[2], &u[0], &M, &u[2]};
        return rt_ann_launch(st, RT_ANN_FN_TOPK_MERGE, u[0], 1u, 256u, 0u, p2, errcode, errbuf, errsz);
    }
    if (vi == 11) {
        CUdeviceptr pv = (CUdeviceptr)pl.vptr;
        uint32_t uMaxN = pl.aux0, is_bf = pl.aux1;
        void *p[] = {&pv, &dp[1], &dp[2], &dp[3], &dp[4], &dp[5], &u[0], &u[1], &u[2], &uMaxN, &u[3], &is_bf};
        return rt_ann_launch(st, RT_ANN_FN_IVF_SCATTER_SQ8, pl.gx, pl.gy, pl.bx, 0u, p, errcode, errbuf, errsz);
    }
    uint32_t aux0 = pl.aux0, uSeed = (uint32_t)seed;
    if (meta.kind == 4)
        dp[0] = (CUdeviceptr)pl.vptr;
    void *params[16];
    int np = 0;
    for (int i = 0; i < (int)meta.nslots; ++i)
        params[np++] = &dp[i];
    for (int i = 0; i < (int)meta.nints; ++i)
        params[np++] = &u[i];
    if (meta.kind == 1 || meta.kind == 3)
        params[np++] = &aux0;
    if (meta.kind == 1 || meta.kind == 2 || meta.kind == 15)
        params[np++] = &f0;
    if (meta.kind == 15)
        params[np++] = &uSeed;
    return rt_ann_launch(st, (int)meta.fn_id, pl.gx, pl.gy, pl.bx, 0u, params, errcode, errbuf, errsz);
#endif
}

#endif /* ALIEN_ML_RT_CUDA_ANN_H */
