#ifndef ALIEN_ML_RT_CUDA_ANN_H
#define ALIEN_ML_RT_CUDA_ANN_H

/* -------------------------------------------------------------------------
 * Native GPU RAG & Vector-Search Kernels (Wave 5):
 *   - Fused Qwen3 QK-Norm + per-token-position RoPE + QKV split to varlen FA2 layout (BF16)
 *   - Exact online-softmax LSE merge for shared-prefix KV-cached cross-encoder reranking
 *   - Fused last-token gather + FP32 L2-normalization for dense embedding models
 *   - Fused last-token 2-class ("yes"/"no") cross-encoder scoring kernel (avoids full LM head)
 *   - Exact two-stage GPU Top-K (K <= 128) via threshold-filtered shared-memory bitonic merge
 *   - GPU IVF-SQ8 1M-vector ANN index build (K-Means, count/prefix-sum, scatter-quantize)
 *     and dp4a-accelerated search (adaptive multi-slice single-query + 4-query list-grouped HBM reuse)
 *   - Deterministic GPU clustered spherical corpus generator for reproducible ANN benchmarks
 *
 * RPC verbs (rt_cuda_ann_try_dispatch):
 *   ANN_PREPARE
 *   ANN_QKNORM_ROPE_SPLIT_BF16 qkv qnw knw cos sin pos_ids q_out k_out v_out T Hq Hkv D eps
 *   ANN_ATTN_MERGE_LSE_BF16 o1 lse1 o2 lse2 out T Hq D
 *   ANN_POOL_L2NORM_BF16 x last_idx out_f32 out_bf16 B T D eps
 *   ANN_RERANK_SCORE_BF16 x last_idx w_yes w_no probs diffs B T D
 *   ANN_TOPK_PLAN Q N K
 *   ANN_TOPK_F32 scores out_val out_idx part_val part_idx Q N K
 *   ANN_TOPK_MERGE_F32 part_val part_idx out_val out_idx Q M K
 *   ANN_QUANT_QUERY_SQ8 q_in q_codes q_gscales Q D
 *   ANN_IVF_COUNT assign counts M nlist
 *   ANN_IVF_PREFIX_SUM counts offsets nlist
 *   ANN_IVF_SCATTER_SQ8 vecs assign cursors codes scales vec_ids M D nlist base_id
 *   ANN_IVF_PLAN Q nlist nprobe K
 *   ANN_IVF_SEARCH_SQ8 q_codes q_gscales probe_ids list_offs db_codes db_scales db_ids
 *                      part_val part_idx out_val out_idx list_q_cnt list_q_offs list_qp
 *                      Q D nlist nprobe K
 *   ANN_KMEANS_ACCUM vecs assign cent_sum cent_cnt M D nlist
 *   ANN_KMEANS_NORM cent_sum cent_cnt centroids nlist D
 *   ANN_GEN_CLUSTERED_BF16 centers out assign base_id M n_clusters D sigma seed
 *
 * All launch verbs are stream-ordered and CUDA-Graph capturable once ANN_PREPARE has run.
 *
 * Pure-Alien PTX overlay (rt_cuda_ann_ptx.h) is emitted at build time by
 * ext/ml/kernels/emit_ml_ptx.aln from ext/ml/kernels/emit_ann.aln
 * (PTX 7.0, sm_80+; 0 .local, 0 spills, 0 bytes stack frame on sm_80/sm_90a/sm_100a/sm_103a).
 * ------------------------------------------------------------------------- */

#include "rt_common.h"

/* Pure-Alien PTX emitted into build-time overlay rt_cuda_ann_ptx.h
 * by ext/ml/kernels/emit_ml_ptx.aln (source: ext/ml/kernels/emit_ann.aln). */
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

static inline bool rt_ann_mul2(uint64_t a, uint64_t b, uint64_t *out) {
    return !__builtin_mul_overflow(a, b, out);
}

static inline bool rt_cann_mul3(uint64_t a, uint64_t b, uint64_t c, uint64_t *out) {
    uint64_t t = 0;
    return !__builtin_mul_overflow(a, b, &t) && !__builtin_mul_overflow(t, c, out);
}

static bool rt_ann_slot_off(RtState *st, const char *tok, bool opt, RtSlot **out, uint64_t *off_elems) {
    *off_elems = 0u;
    const char *plus = strchr(tok, '+');
    if (!plus) {
        uint64_t h = 0;
        if (!rt_parse_u64(tok, &h)) return false;
        if (h == 0) {
            *out = NULL;
            return opt;
        }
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

static bool rt_ann_slot(RtState *st, const char *tok, bool opt, RtSlot **out) {
    uint64_t off = 0;
    if (!rt_ann_slot_off(st, tok, opt, out, &off)) return false;
    return off == 0u;
}

static bool rt_ann_fits_off(const RtSlot *s, uint64_t off, RtDtype dt, uint64_t need, CUdeviceptr *ptr_out) {
    if (!s || !s->is_cuda || s->dtype != dt || s->dev_ptr == 0 || s->numel < 0) return false;
    uint64_t esz = (uint64_t)rt_dtype_size(dt);
    uint64_t off_bytes = 0, total_need = 0;
    if (off > (uint64_t)s->numel || __builtin_add_overflow(off, need, &total_need) ||
        total_need > (uint64_t)s->numel || __builtin_mul_overflow(off, esz, &off_bytes))
        return false;
    CUdeviceptr p = s->dev_ptr + off_bytes;
    if ((p & 15u) != 0) return false;
    if (ptr_out) *ptr_out = p;
    return true;
}

static bool rt_ann_fits(const RtSlot *s, RtDtype dt, uint64_t need) {
    return rt_ann_fits_off(s, 0u, dt, need, NULL);
}

static bool rt_ann_overlap(const RtSlot *a, const RtSlot *b) {
    if (!a || !b) return false;
    if (a == b) return true;
    uint64_t alen = (uint64_t)(a->nbytes > a->alloc_bytes ? a->nbytes : a->alloc_bytes);
    uint64_t blen = (uint64_t)(b->nbytes > b->alloc_bytes ? b->nbytes : b->alloc_bytes);
    if (alen == 0u || blen == 0u) return false;
    uint64_t a0 = (uint64_t)a->dev_ptr, b0 = (uint64_t)b->dev_ptr;
    return (a0 <= b0) ? ((b0 - a0) < alen) : ((a0 - b0) < blen);
}

static bool rt_ann_no_alias(RtSlot *const *outs, int nout, RtSlot *const *ins, int nin) {
    for (int i = 0; i < nout; ++i) {
        if (!outs[i]) continue;
        for (int j = i + 1; j < nout; ++j) {
            if (rt_ann_overlap(outs[i], outs[j])) return false;
        }
        for (int j = 0; j < nin; ++j) {
            if (rt_ann_overlap(outs[i], ins[j])) return false;
        }
    }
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
        "ann_qknorm_rope_split_bf16",
        "ann_attn_merge_lse_bf16",
        "ann_pool_l2norm_bf16",
        "ann_rerank_score_bf16",
        "ann_topk_stage1_f32",
        "ann_topk_merge_f32",
        "ann_quant_query_sq8",
        "ann_ivf_count",
        "ann_ivf_prefix_sum",
        "ann_ivf_scatter_sq8",
        "ann_ivf_sq8_scan_single",
        "ann_ivf_group_scatter",
        "ann_ivf_sq8_scan_multi",
        "ann_kmeans_accum_bf16",
        "ann_kmeans_norm_bf16",
        "ann_gen_clustered_bf16",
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

static uint32_t rt_ann_topk_chunks(uint32_t Q, uint32_t N) {
    if (N <= 4096u) return 1u;
    uint32_t c_mem = (N + 4095u) / 4096u;
    uint32_t c_sm = (108u + Q - 1u) / Q;
    uint32_t C = (c_sm > 1u) ? c_sm : 1u;
    if (C < 8u && N >= 65536u && Q <= 16u) C = 32u;
    if (C > c_mem) C = c_mem;
    if (C > 256u) C = 256u;
    return C;
}

static void rt_ann_ivf_plan_calc(uint32_t Q, uint32_t nprobe, int *mode_out, uint32_t *slices_out) {
    if (Q >= 32u) {
        *mode_out = 1; /* list-grouped 4-query HBM reuse */
        *slices_out = 1u;
    } else {
        *mode_out = 0; /* single-query multi-slice */
        uint32_t tot = Q * nprobe;
        uint32_t sl = (tot < 108u) ? ((108u + tot - 1u) / tot) : 1u;
        if (sl > 4u) sl = 4u;
        if (sl < 1u) sl = 1u;
        *slices_out = sl;
    }
}

/* ANN_QKNORM_ROPE_SPLIT_BF16 qkv qnw knw cos sin pos_ids q_out k_out v_out T Hq Hkv D eps */
static int rt_ann_qknorm_rope_split(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *qkv, *qnw, *knw, *ct, *stb, *pids, *qo, *ko, *vo;
    int T = 0, Hq = 0, Hkv = 0, D = 0;
    float eps = 0.0f;
    if (!rt_ann_slot(st, a[0], false, &qkv) || !rt_ann_slot(st, a[1], false, &qnw) ||
        !rt_ann_slot(st, a[2], false, &knw) || !rt_ann_slot(st, a[3], false, &ct) ||
        !rt_ann_slot(st, a[4], false, &stb) || !rt_ann_slot(st, a[5], false, &pids) ||
        !rt_ann_slot(st, a[6], false, &qo) || !rt_ann_slot(st, a[7], false, &ko) ||
        !rt_ann_slot(st, a[8], false, &vo) ||
        !rt_parse_int(a[9], &T) || !rt_parse_int(a[10], &Hq) || !rt_parse_int(a[11], &Hkv) ||
        !rt_parse_int(a[12], &D) || !rt_ann_parse_f32(a[13], &eps) ||
        T < 1 || Hq < 1 || Hkv < 1 || (Hq % Hkv) != 0 || D < 2 || D > 256 || (D & 1) || eps < 0.0f) {
        RT_ANN_ERR("ERR_INVALID_ARG", "ANN_QKNORM_ROPE_SPLIT_BF16: invalid args");
        return -1;
    }
    uint64_t nh = (uint64_t)(uint32_t)Hq + 2u * (uint64_t)(uint32_t)Hkv;
    uint64_t qkv_n = 0, q_n = 0, kv_n = 0, warps = 0;
    if (!rt_cann_mul3((uint64_t)(uint32_t)T, nh, (uint64_t)(uint32_t)D, &qkv_n) ||
        !rt_cann_mul3((uint64_t)(uint32_t)T, (uint64_t)(uint32_t)Hq, (uint64_t)(uint32_t)D, &q_n) ||
        !rt_cann_mul3((uint64_t)(uint32_t)T, (uint64_t)(uint32_t)Hkv, (uint64_t)(uint32_t)D, &kv_n) ||
        !rt_ann_mul2((uint64_t)(uint32_t)T, nh, &warps)) {
        RT_ANN_ERR("ERR_INVALID_ARG", "ANN_QKNORM_ROPE_SPLIT_BF16: shape overflow");
        return -1;
    }
    uint32_t half = (uint32_t)D >> 1;
    uint64_t max_pos64 = (ct->numel >= 0 && half > 0u) ? ((uint64_t)ct->numel / (uint64_t)half) : 0u;
    if (max_pos64 < 1u || max_pos64 > UINT32_MAX ||
        !rt_ann_fits(qkv, DT_BF16, qkv_n) || !rt_ann_fits(qnw, DT_BF16, (uint64_t)(uint32_t)D) ||
        !rt_ann_fits(knw, DT_BF16, (uint64_t)(uint32_t)D) || !rt_ann_fits(ct, DT_F32, max_pos64 * half) ||
        !rt_ann_fits(stb, DT_F32, max_pos64 * half) || !rt_ann_fits(pids, DT_I32, (uint64_t)(uint32_t)T) ||
        !rt_ann_fits(qo, DT_BF16, q_n) || !rt_ann_fits(ko, DT_BF16, kv_n) || !rt_ann_fits(vo, DT_BF16, kv_n)) {
        RT_ANN_ERR("ERR_INVALID_ARG", "ANN_QKNORM_ROPE_SPLIT_BF16: dtype/size/alignment mismatch");
        return -1;
    }
    RtSlot *outs[3] = {qo, ko, vo};
    RtSlot *ins[6] = {qkv, qnw, knw, ct, stb, pids};
    if (!rt_ann_no_alias(outs, 3, ins, 6)) {
        RT_ANN_ERR("ERR_INVALID_ARG", "ANN_QKNORM_ROPE_SPLIT_BF16: output aliasing not allowed");
        return -1;
    }
    if (!rt_ann_ensure_module(st, errcode, errbuf, errsz)) return -1;
    CUdeviceptr pqkv = qkv->dev_ptr, pqnw = qnw->dev_ptr, pknw = knw->dev_ptr;
    CUdeviceptr pct = ct->dev_ptr, pst = stb->dev_ptr, pp = pids->dev_ptr;
    CUdeviceptr pqo = qo->dev_ptr, pko = ko->dev_ptr, pvo = vo->dev_ptr;
    uint32_t uT = (uint32_t)T, uHq = (uint32_t)Hq, uHkv = (uint32_t)Hkv, uD = (uint32_t)D;
    uint32_t uMP = (uint32_t)max_pos64;
    void *params[] = {&pqkv, &pqnw, &pknw, &pct, &pst, &pp, &pqo, &pko, &pvo, &uT, &uHq, &uHkv, &uD, &uMP, &eps};
    uint64_t gx = (warps + 3u) >> 2;
    if (gx > UINT32_MAX) {
        RT_ANN_ERR("ERR_INVALID_ARG", "ANN_QKNORM_ROPE_SPLIT_BF16: grid overflow");
        return -1;
    }
    return rt_ann_launch(st, RT_ANN_FN_QKNORM_ROPE_SPLIT, (unsigned)gx, 1u, 128u, 0u, params, errcode, errbuf, errsz);
}

/* ANN_ATTN_MERGE_LSE_BF16 o1 lse1 o2 lse2 out T Hq D */
static int rt_ann_attn_merge_lse(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *o1, *l1, *o2, *l2, *out;
    int T = 0, Hq = 0, D = 0;
    if (!rt_ann_slot(st, a[0], false, &o1) || !rt_ann_slot(st, a[1], false, &l1) ||
        !rt_ann_slot(st, a[2], false, &o2) || !rt_ann_slot(st, a[3], false, &l2) ||
        !rt_ann_slot(st, a[4], false, &out) ||
        !rt_parse_int(a[5], &T) || !rt_parse_int(a[6], &Hq) || !rt_parse_int(a[7], &D) ||
        T < 1 || Hq < 1 || D < 1 || D > 512) {
        RT_ANN_ERR("ERR_INVALID_ARG", "ANN_ATTN_MERGE_LSE_BF16: invalid args");
        return -1;
    }
    uint64_t o_n = 0, l_n = 0;
    if (!rt_cann_mul3((uint64_t)(uint32_t)T, (uint64_t)(uint32_t)Hq, (uint64_t)(uint32_t)D, &o_n) ||
        !rt_ann_mul2((uint64_t)(uint32_t)T, (uint64_t)(uint32_t)Hq, &l_n) ||
        !rt_ann_fits(o1, DT_BF16, o_n) || !rt_ann_fits(o2, DT_BF16, o_n) ||
        !rt_ann_fits(out, DT_BF16, o_n) || !rt_ann_fits(l1, DT_F32, l_n) || !rt_ann_fits(l2, DT_F32, l_n)) {
        RT_ANN_ERR("ERR_INVALID_ARG", "ANN_ATTN_MERGE_LSE_BF16: shape/dtype/alignment mismatch");
        return -1;
    }
    RtSlot *outs[1] = {out};
    RtSlot *ins[4] = {o1, l1, o2, l2};
    if (!rt_ann_no_alias(outs, 1, ins, 4)) {
        RT_ANN_ERR("ERR_INVALID_ARG", "ANN_ATTN_MERGE_LSE_BF16: output aliasing not allowed");
        return -1;
    }
    if (!rt_ann_ensure_module(st, errcode, errbuf, errsz)) return -1;
    CUdeviceptr po1 = o1->dev_ptr, pl1 = l1->dev_ptr, po2 = o2->dev_ptr, pl2 = l2->dev_ptr, pout = out->dev_ptr;
    uint32_t uT = (uint32_t)T, uHq = (uint32_t)Hq, uD = (uint32_t)D;
    void *params[] = {&po1, &pl1, &po2, &pl2, &pout, &uT, &uHq, &uD};
    uint64_t gx = (l_n + 3u) >> 2;
    if (gx == 0u || gx > 0x7fffffffULL) {
        RT_ANN_ERR("ERR_INVALID_ARG", "ANN_ATTN_MERGE_LSE_BF16: grid overflow");
        return -1;
    }
    return rt_ann_launch(st, RT_ANN_FN_ATTN_MERGE_LSE, (unsigned)gx, 1u, 128u, 0u, params, errcode, errbuf, errsz);
}

/* ANN_POOL_L2NORM_BF16 x last_idx out_f32 out_bf16 B T D eps */
static int rt_ann_pool_l2norm(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *x, *lidx, *of, *ob;
    int B = 0, T = 0, D = 0;
    float eps = 0.0f;
    if (!rt_ann_slot(st, a[0], false, &x) || !rt_ann_slot(st, a[1], false, &lidx) ||
        !rt_ann_slot(st, a[2], true, &of) || !rt_ann_slot(st, a[3], true, &ob) || (!of && !ob) ||
        !rt_parse_int(a[4], &B) || !rt_parse_int(a[5], &T) || !rt_parse_int(a[6], &D) ||
        !rt_ann_parse_f32(a[7], &eps) || B < 1 || T < 1 || D < 1 || eps < 0.0f) {
        RT_ANN_ERR("ERR_INVALID_ARG", "ANN_POOL_L2NORM_BF16: invalid args");
        return -1;
    }
    uint64_t x_n = 0, o_n = 0;
    if (!rt_ann_mul2((uint64_t)(uint32_t)T, (uint64_t)(uint32_t)D, &x_n) ||
        !rt_ann_mul2((uint64_t)(uint32_t)B, (uint64_t)(uint32_t)D, &o_n) ||
        !rt_ann_fits(x, DT_BF16, x_n) || !rt_ann_fits(lidx, DT_I32, (uint64_t)(uint32_t)B) ||
        (of && !rt_ann_fits(of, DT_F32, o_n)) || (ob && !rt_ann_fits(ob, DT_BF16, o_n))) {
        RT_ANN_ERR("ERR_INVALID_ARG", "ANN_POOL_L2NORM_BF16: shape/dtype/alignment mismatch");
        return -1;
    }
    RtSlot *outs[2] = {of, ob};
    RtSlot *ins[2] = {x, lidx};
    if (!rt_ann_no_alias(outs, 2, ins, 2)) {
        RT_ANN_ERR("ERR_INVALID_ARG", "ANN_POOL_L2NORM_BF16: output aliasing not allowed");
        return -1;
    }
    if (!rt_ann_ensure_module(st, errcode, errbuf, errsz)) return -1;
    CUdeviceptr px = x->dev_ptr, pl = lidx->dev_ptr, pof = of ? of->dev_ptr : 0, pob = ob ? ob->dev_ptr : 0;
    uint32_t uB = (uint32_t)B, uT = (uint32_t)T, uD = (uint32_t)D;
    void *params[] = {&px, &pl, &pof, &pob, &uB, &uT, &uD, &eps};
    return rt_ann_launch(st, RT_ANN_FN_POOL_L2NORM, uB, 1u, 256u, 0u, params, errcode, errbuf, errsz);
}

/* ANN_RERANK_SCORE_BF16 x last_idx w_yes w_no probs diffs B T D */
static int rt_ann_rerank_score(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *x, *lidx, *wy, *wn, *pr, *df;
    int B = 0, T = 0, D = 0;
    if (!rt_ann_slot(st, a[0], false, &x) || !rt_ann_slot(st, a[1], false, &lidx) ||
        !rt_ann_slot(st, a[2], false, &wy) || !rt_ann_slot(st, a[3], false, &wn) ||
        !rt_ann_slot(st, a[4], false, &pr) || !rt_ann_slot(st, a[5], true, &df) ||
        !rt_parse_int(a[6], &B) || !rt_parse_int(a[7], &T) || !rt_parse_int(a[8], &D) ||
        B < 1 || T < 1 || D < 1) {
        RT_ANN_ERR("ERR_INVALID_ARG", "ANN_RERANK_SCORE_BF16: invalid args");
        return -1;
    }
    uint64_t x_n = 0;
    if (!rt_ann_mul2((uint64_t)(uint32_t)T, (uint64_t)(uint32_t)D, &x_n) ||
        !rt_ann_fits(x, DT_BF16, x_n) || !rt_ann_fits(lidx, DT_I32, (uint64_t)(uint32_t)B) ||
        !rt_ann_fits(wy, DT_BF16, (uint64_t)(uint32_t)D) || !rt_ann_fits(wn, DT_BF16, (uint64_t)(uint32_t)D) ||
        !rt_ann_fits(pr, DT_F32, (uint64_t)(uint32_t)B) || (df && !rt_ann_fits(df, DT_F32, (uint64_t)(uint32_t)B))) {
        RT_ANN_ERR("ERR_INVALID_ARG", "ANN_RERANK_SCORE_BF16: shape/dtype/alignment mismatch");
        return -1;
    }
    RtSlot *outs[2] = {pr, df};
    RtSlot *ins[4] = {x, lidx, wy, wn};
    if (!rt_ann_no_alias(outs, 2, ins, 4)) {
        RT_ANN_ERR("ERR_INVALID_ARG", "ANN_RERANK_SCORE_BF16: output aliasing not allowed");
        return -1;
    }
    if (!rt_ann_ensure_module(st, errcode, errbuf, errsz)) return -1;
    CUdeviceptr px = x->dev_ptr, pl = lidx->dev_ptr, pwy = wy->dev_ptr, pwn = wn->dev_ptr;
    CUdeviceptr ppr = pr->dev_ptr, pdf = df ? df->dev_ptr : 0;
    uint32_t uB = (uint32_t)B, uT = (uint32_t)T, uD = (uint32_t)D;
    void *params[] = {&px, &pl, &pwy, &pwn, &ppr, &pdf, &uB, &uT, &uD};
    return rt_ann_launch(st, RT_ANN_FN_RERANK_SCORE, uB, 1u, 256u, 0u, params, errcode, errbuf, errsz);
}

/* ANN_TOPK_F32 scores out_val out_idx part_val part_idx Q N K */
static int rt_ann_topk_f32(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *sc, *ov, *oi, *pv, *pi;
    int Q = 0, N = 0, K = 0;
    if (!rt_ann_slot(st, a[0], false, &sc) || !rt_ann_slot(st, a[1], false, &ov) ||
        !rt_ann_slot(st, a[2], false, &oi) || !rt_ann_slot(st, a[3], true, &pv) ||
        !rt_ann_slot(st, a[4], true, &pi) ||
        !rt_parse_int(a[5], &Q) || !rt_parse_int(a[6], &N) || !rt_parse_int(a[7], &K) ||
        Q < 1 || Q > 65535 || N < 1 || K < 1 || K > 128 || K > N) {
        RT_ANN_ERR("ERR_INVALID_ARG", "ANN_TOPK_F32: expects 1<=Q<=65535, 1<=K<=min(128,N)");
        return -1;
    }
    uint32_t uQ = (uint32_t)Q, uN = (uint32_t)N, uK = (uint32_t)K;
    uint32_t C = (pv && pi) ? rt_ann_topk_chunks(uQ, uN) : 1u;
    uint64_t sc_n = 0, out_n = 0, part_n = 0;
    if (!rt_ann_mul2(uQ, uN, &sc_n) || !rt_ann_mul2(uQ, uK, &out_n) || !rt_cann_mul3(uQ, C, uK, &part_n)) {
        RT_ANN_ERR("ERR_INVALID_ARG", "ANN_TOPK_F32: shape overflow");
        return -1;
    }
    if (C > 1u && (!rt_ann_fits(pv, DT_F32, part_n) || !rt_ann_fits(pi, DT_I32, part_n))) {
        C = 1u;
        part_n = out_n;
    }
    if (!rt_ann_fits(sc, DT_F32, sc_n) || !rt_ann_fits(ov, DT_F32, out_n) || !rt_ann_fits(oi, DT_I32, out_n)) {
        RT_ANN_ERR("ERR_INVALID_ARG", "ANN_TOPK_F32: slot dtype/size/alignment mismatch");
        return -1;
    }
    RtSlot *outs[4] = {ov, oi, C > 1u ? pv : NULL, C > 1u ? pi : NULL};
    RtSlot *ins[1] = {sc};
    if (!rt_ann_no_alias(outs, 4, ins, 1)) {
        RT_ANN_ERR("ERR_INVALID_ARG", "ANN_TOPK_F32: output aliasing not allowed");
        return -1;
    }
    if (!rt_ann_ensure_module(st, errcode, errbuf, errsz)) return -1;
    CUdeviceptr psc = sc->dev_ptr;
    CUdeviceptr pov = (C == 1u) ? ov->dev_ptr : pv->dev_ptr;
    CUdeviceptr poi = (C == 1u) ? oi->dev_ptr : pi->dev_ptr;
    void *p1[] = {&psc, &pov, &poi, &uQ, &uN, &uK, &C};
    if (rt_ann_launch(st, RT_ANN_FN_TOPK_STAGE1, C, uQ, 256u, 0u, p1, errcode, errbuf, errsz) < 0) return -1;
    if (C == 1u) return 1;
    uint32_t M = C * uK;
    CUdeviceptr fov = ov->dev_ptr, foi = oi->dev_ptr;
    void *p2[] = {&pov, &poi, &fov, &foi, &uQ, &M, &uK};
    return rt_ann_launch(st, RT_ANN_FN_TOPK_MERGE, uQ, 1u, 256u, 0u, p2, errcode, errbuf, errsz);
}

/* ANN_TOPK_MERGE_F32 part_val part_idx out_val out_idx Q M K */
static int rt_ann_topk_merge_f32(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *pv, *pi, *ov, *oi;
    int Q = 0, M = 0, K = 0;
    if (!rt_ann_slot(st, a[0], false, &pv) || !rt_ann_slot(st, a[1], false, &pi) ||
        !rt_ann_slot(st, a[2], false, &ov) || !rt_ann_slot(st, a[3], false, &oi) ||
        !rt_parse_int(a[4], &Q) || !rt_parse_int(a[5], &M) || !rt_parse_int(a[6], &K) ||
        Q < 1 || M < 1 || K < 1 || K > 128 || K > M) {
        RT_ANN_ERR("ERR_INVALID_ARG", "ANN_TOPK_MERGE_F32: invalid args");
        return -1;
    }
    uint64_t pn = 0, on = 0;
    if (!rt_ann_mul2((uint64_t)(uint32_t)Q, (uint64_t)(uint32_t)M, &pn) ||
        !rt_ann_mul2((uint64_t)(uint32_t)Q, (uint64_t)(uint32_t)K, &on) ||
        !rt_ann_fits(pv, DT_F32, pn) || !rt_ann_fits(pi, DT_I32, pn) ||
        !rt_ann_fits(ov, DT_F32, on) || !rt_ann_fits(oi, DT_I32, on)) {
        RT_ANN_ERR("ERR_INVALID_ARG", "ANN_TOPK_MERGE_F32: shape/dtype/alignment mismatch");
        return -1;
    }
    RtSlot *outs[2] = {ov, oi};
    RtSlot *ins[2] = {pv, pi};
    if (!rt_ann_no_alias(outs, 2, ins, 2)) {
        RT_ANN_ERR("ERR_INVALID_ARG", "ANN_TOPK_MERGE_F32: output aliasing not allowed");
        return -1;
    }
    if (!rt_ann_ensure_module(st, errcode, errbuf, errsz)) return -1;
    CUdeviceptr ppv = pv->dev_ptr, ppi = pi->dev_ptr, pov = ov->dev_ptr, poi = oi->dev_ptr;
    uint32_t uQ = (uint32_t)Q, uM = (uint32_t)M, uK = (uint32_t)K;
    void *params[] = {&ppv, &ppi, &pov, &poi, &uQ, &uM, &uK};
    return rt_ann_launch(st, RT_ANN_FN_TOPK_MERGE, uQ, 1u, 256u, 0u, params, errcode, errbuf, errsz);
}

/* ANN_QUANT_QUERY_SQ8 q_in q_codes q_gscales Q D */
static int rt_ann_quant_query_sq8(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *qi, *qc, *qg;
    int Q = 0, D = 0;
    if (!rt_ann_slot(st, a[0], false, &qi) || !rt_ann_slot(st, a[1], false, &qc) ||
        !rt_ann_slot(st, a[2], false, &qg) ||
        !rt_parse_int(a[3], &Q) || !rt_parse_int(a[4], &D) ||
        Q < 1 || D < 128 || D > 8192 || (D & 127) != 0 ||
        (qi->dtype != DT_BF16 && qi->dtype != DT_F32)) {
        RT_ANN_ERR("ERR_INVALID_ARG", "ANN_QUANT_QUERY_SQ8: expects bf16|f32 q_in, D%%128==0, 128<=D<=8192");
        return -1;
    }
    uint64_t qn = 0, gn = 0;
    if (!rt_ann_mul2((uint64_t)(uint32_t)Q, (uint64_t)(uint32_t)D, &qn) ||
        !rt_ann_mul2((uint64_t)(uint32_t)Q, (uint64_t)(uint32_t)(D >> 7), &gn) ||
        !rt_ann_fits(qi, qi->dtype, qn) || !rt_ann_fits(qc, DT_U8, qn) || !rt_ann_fits(qg, DT_F32, gn)) {
        RT_ANN_ERR("ERR_INVALID_ARG", "ANN_QUANT_QUERY_SQ8: slot dtype/size/alignment mismatch");
        return -1;
    }
    RtSlot *outs[2] = {qc, qg};
    RtSlot *ins[1] = {qi};
    if (!rt_ann_no_alias(outs, 2, ins, 1)) {
        RT_ANN_ERR("ERR_INVALID_ARG", "ANN_QUANT_QUERY_SQ8: output aliasing not allowed");
        return -1;
    }
    if (!rt_ann_ensure_module(st, errcode, errbuf, errsz)) return -1;
    CUdeviceptr pqi = qi->dev_ptr, pqc = qc->dev_ptr, pqg = qg->dev_ptr;
    uint32_t uQ = (uint32_t)Q, uD = (uint32_t)D, is_bf = (qi->dtype == DT_BF16) ? 1u : 0u;
    void *params[] = {&pqi, &pqc, &pqg, &uQ, &uD, &is_bf};
    return rt_ann_launch(st, RT_ANN_FN_QUANT_QUERY_SQ8, uQ, 1u, 256u, 0u, params, errcode, errbuf, errsz);
}

/* ANN_IVF_COUNT assign counts M nlist */
static int rt_ann_ivf_count(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *asg, *cnt;
    int M = 0, nlist = 0;
    if (!rt_ann_slot(st, a[0], false, &asg) || !rt_ann_slot(st, a[1], false, &cnt) ||
        !rt_parse_int(a[2], &M) || !rt_parse_int(a[3], &nlist) ||
        M < 1 || nlist < 1 || nlist > 65536 ||
        !rt_ann_fits(asg, DT_I32, (uint64_t)(uint32_t)M) ||
        !rt_ann_fits(cnt, DT_I32, (uint64_t)(uint32_t)nlist) || rt_ann_overlap(asg, cnt)) {
        RT_ANN_ERR("ERR_INVALID_ARG", "ANN_IVF_COUNT: invalid args/slots");
        return -1;
    }
    if (!rt_ann_ensure_module(st, errcode, errbuf, errsz)) return -1;
    CUdeviceptr pa = asg->dev_ptr, pc = cnt->dev_ptr;
    uint32_t uM = (uint32_t)M, uL = (uint32_t)nlist;
    void *params[] = {&pa, &pc, &uM, &uL};
    return rt_ann_launch(st, RT_ANN_FN_IVF_COUNT, (uM + 255u) / 256u, 1u, 256u, 0u, params, errcode, errbuf, errsz);
}

/* ANN_IVF_PREFIX_SUM counts offsets nlist */
static int rt_ann_ivf_prefix_sum(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *cnt, *off;
    int nlist = 0;
    if (!rt_ann_slot(st, a[0], false, &cnt) || !rt_ann_slot(st, a[1], false, &off) ||
        !rt_parse_int(a[2], &nlist) || nlist < 1 || nlist > 65536 ||
        !rt_ann_fits(cnt, DT_I32, (uint64_t)(uint32_t)nlist) ||
        !rt_ann_fits(off, DT_I32, (uint64_t)(uint32_t)nlist + 1u) || rt_ann_overlap(cnt, off)) {
        RT_ANN_ERR("ERR_INVALID_ARG", "ANN_IVF_PREFIX_SUM: invalid args/slots");
        return -1;
    }
    if (!rt_ann_ensure_module(st, errcode, errbuf, errsz)) return -1;
    CUdeviceptr pc = cnt->dev_ptr, po = off->dev_ptr;
    uint32_t uL = (uint32_t)nlist;
    void *params[] = {&pc, &po, &uL};
    return rt_ann_launch(st, RT_ANN_FN_IVF_PREFIX_SUM, 1u, 1u, 256u, 0u, params, errcode, errbuf, errsz);
}

/* ANN_IVF_SCATTER_SQ8 vecs[+off] assign cursors codes scales vec_ids M D nlist base_id */
static int rt_ann_ivf_scatter_sq8(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *vecs, *asg, *cur, *cod, *sc, *vid;
    uint64_t v_off = 0;
    int M = 0, D = 0, nlist = 0, base_id = 0;
    if (!rt_ann_slot_off(st, a[0], false, &vecs, &v_off) || !rt_ann_slot(st, a[1], false, &asg) ||
        !rt_ann_slot(st, a[2], false, &cur) || !rt_ann_slot(st, a[3], false, &cod) ||
        !rt_ann_slot(st, a[4], false, &sc) || !rt_ann_slot(st, a[5], false, &vid) ||
        !rt_parse_int(a[6], &M) || !rt_parse_int(a[7], &D) || !rt_parse_int(a[8], &nlist) ||
        !rt_parse_int(a[9], &base_id) ||
        M < 1 || D < 128 || D > 8192 || (D & 127) != 0 || nlist < 1 || nlist > 65536 || base_id < 0 ||
        (vecs->dtype != DT_BF16 && vecs->dtype != DT_F32)) {
        RT_ANN_ERR("ERR_INVALID_ARG", "ANN_IVF_SCATTER_SQ8: invalid args");
        return -1;
    }
    uint64_t vn = 0;
    if (!rt_ann_mul2((uint64_t)(uint32_t)M, (uint64_t)(uint32_t)D, &vn)) {
        RT_ANN_ERR("ERR_INVALID_ARG", "ANN_IVF_SCATTER_SQ8: shape overflow");
        return -1;
    }
    uint64_t cap_c = (cod->numel >= 0) ? ((uint64_t)cod->numel / (uint64_t)(uint32_t)D) : 0u;
    uint64_t cap_s = (sc->numel >= 0) ? (uint64_t)sc->numel : 0u;
    uint64_t cap_i = (vid->numel >= 0) ? (uint64_t)vid->numel : 0u;
    uint64_t max_N64 = cap_c < cap_s ? cap_c : cap_s;
    if (cap_i < max_N64) max_N64 = cap_i;
    CUdeviceptr pv = 0;
    if (max_N64 < (uint64_t)(uint32_t)M || max_N64 > UINT32_MAX ||
        !rt_ann_fits_off(vecs, v_off, vecs->dtype, vn, &pv) || !rt_ann_fits(asg, DT_I32, (uint64_t)(uint32_t)M) ||
        !rt_ann_fits(cur, DT_I32, (uint64_t)(uint32_t)nlist) ||
        !rt_ann_fits(cod, DT_U8, max_N64 * (uint64_t)(uint32_t)D) ||
        !rt_ann_fits(sc, DT_F32, max_N64) || !rt_ann_fits(vid, DT_I32, max_N64)) {
        RT_ANN_ERR("ERR_INVALID_ARG", "ANN_IVF_SCATTER_SQ8: slot dtype/size/alignment mismatch");
        return -1;
    }
    RtSlot *outs[4] = {cur, cod, sc, vid};
    RtSlot *ins[2] = {vecs, asg};
    if (!rt_ann_no_alias(outs, 4, ins, 2)) {
        RT_ANN_ERR("ERR_INVALID_ARG", "ANN_IVF_SCATTER_SQ8: output aliasing not allowed");
        return -1;
    }
    if (!rt_ann_ensure_module(st, errcode, errbuf, errsz)) return -1;
    CUdeviceptr pa = asg->dev_ptr, pcur = cur->dev_ptr;
    CUdeviceptr pcod = cod->dev_ptr, psc = sc->dev_ptr, pvid = vid->dev_ptr;
    uint32_t uM = (uint32_t)M, uD = (uint32_t)D, uL = (uint32_t)nlist;
    uint32_t uMaxN = (uint32_t)max_N64, uBase = (uint32_t)base_id, is_bf = (vecs->dtype == DT_BF16) ? 1u : 0u;
    void *params[] = {&pv, &pa, &pcur, &pcod, &psc, &pvid, &uM, &uD, &uL, &uMaxN, &uBase, &is_bf};
    return rt_ann_launch(st, RT_ANN_FN_IVF_SCATTER_SQ8, uM, 1u, 256u, 0u, params, errcode, errbuf, errsz);
}

/* ANN_IVF_SEARCH_SQ8 q_codes q_gscales probe_ids list_offs db_codes db_scales db_ids
 *                    part_val part_idx out_val out_idx list_q_cnt list_q_offs list_qp
 *                    Q D nlist nprobe K */
static int rt_ann_ivf_search_sq8(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *qc, *qg, *pids, *loffs, *dbc, *dbs, *dbi, *pv, *pi, *ov, *oi, *lqcnt, *lqoff, *lqp;
    int Q = 0, D = 0, nlist = 0, nprobe = 0, K = 0;
    if (!rt_ann_slot(st, a[0], false, &qc) || !rt_ann_slot(st, a[1], false, &qg) ||
        !rt_ann_slot(st, a[2], false, &pids) || !rt_ann_slot(st, a[3], false, &loffs) ||
        !rt_ann_slot(st, a[4], false, &dbc) || !rt_ann_slot(st, a[5], false, &dbs) ||
        !rt_ann_slot(st, a[6], false, &dbi) || !rt_ann_slot(st, a[7], false, &pv) ||
        !rt_ann_slot(st, a[8], false, &pi) || !rt_ann_slot(st, a[9], false, &ov) ||
        !rt_ann_slot(st, a[10], false, &oi) || !rt_ann_slot(st, a[11], true, &lqcnt) ||
        !rt_ann_slot(st, a[12], true, &lqoff) || !rt_ann_slot(st, a[13], true, &lqp) ||
        !rt_parse_int(a[14], &Q) || !rt_parse_int(a[15], &D) || !rt_parse_int(a[16], &nlist) ||
        !rt_parse_int(a[17], &nprobe) || !rt_parse_int(a[18], &K) ||
        Q < 1 || Q > 65535 || D < 128 || D > 8192 || (D & 127) != 0 ||
        nlist < 1 || nlist > 65536 || nprobe < 1 || nprobe > nlist || nprobe > 4095 ||
        K < 1 || K > 128) {
        RT_ANN_ERR("ERR_INVALID_ARG", "ANN_IVF_SEARCH_SQ8: invalid args");
        return -1;
    }
    uint32_t uQ = (uint32_t)Q, uD = (uint32_t)D, uL = (uint32_t)nlist, uP = (uint32_t)nprobe, uK = (uint32_t)K;
    uint32_t ngroups = uD >> 7;
    int mode = 0;
    uint32_t slices = 1u;
    rt_ann_ivf_plan_calc(uQ, uP, &mode, &slices);
    if (mode == 1 && (!lqcnt || !lqoff || !lqp)) {
        mode = 0;
        slices = 1u;
    }
    uint64_t qn = 0, gn = 0, qpn = 0, outn = 0, partn = 0;
    if (!rt_ann_mul2(uQ, uD, &qn) || !rt_ann_mul2(uQ, ngroups, &gn) ||
        !rt_ann_mul2(uQ, uP, &qpn) || !rt_ann_mul2(uQ, uK, &outn) ||
        !rt_cann_mul3(qpn, slices, uK, &partn)) {
        RT_ANN_ERR("ERR_INVALID_ARG", "ANN_IVF_SEARCH_SQ8: shape overflow");
        return -1;
    }
    uint64_t cap_c = (dbc->numel >= 0) ? ((uint64_t)dbc->numel / (uint64_t)uD) : 0u;
    uint64_t cap_s = (dbs->numel >= 0) ? (uint64_t)dbs->numel : 0u;
    uint64_t cap_i = (dbi->numel >= 0) ? (uint64_t)dbi->numel : 0u;
    uint64_t max_N64 = cap_c < cap_s ? cap_c : cap_s;
    if (cap_i < max_N64) max_N64 = cap_i;
    if (max_N64 < 1u || max_N64 > (uint64_t)INT32_MAX ||
        !rt_ann_fits(qc, DT_U8, qn) || !rt_ann_fits(qg, DT_F32, gn) ||
        !rt_ann_fits(pids, DT_I32, qpn) || !rt_ann_fits(loffs, DT_I32, (uint64_t)uL + 1u) ||
        !rt_ann_fits(dbc, DT_U8, max_N64 * (uint64_t)uD) || !rt_ann_fits(dbs, DT_F32, max_N64) ||
        !rt_ann_fits(dbi, DT_I32, max_N64) || !rt_ann_fits(pv, DT_F32, partn) ||
        !rt_ann_fits(pi, DT_I32, partn) || !rt_ann_fits(ov, DT_F32, outn) || !rt_ann_fits(oi, DT_I32, outn)) {
        RT_ANN_ERR("ERR_INVALID_ARG", "ANN_IVF_SEARCH_SQ8: slot dtype/size/alignment mismatch");
        return -1;
    }
    if (mode == 1 && (!rt_ann_fits(lqcnt, DT_I32, uL) || !rt_ann_fits(lqoff, DT_I32, (uint64_t)uL + 1u) ||
                      !rt_ann_fits(lqp, DT_U32, qpn))) {
        RT_ANN_ERR("ERR_INVALID_ARG", "ANN_IVF_SEARCH_SQ8: multi-query scratch slot mismatch");
        return -1;
    }
    RtSlot *outs[7] = {pv, pi, ov, oi, mode == 1 ? lqcnt : NULL, mode == 1 ? lqoff : NULL, mode == 1 ? lqp : NULL};
    RtSlot *ins[7] = {qc, qg, pids, loffs, dbc, dbs, dbi};
    if (!rt_ann_no_alias(outs, 7, ins, 7)) {
        RT_ANN_ERR("ERR_INVALID_ARG", "ANN_IVF_SEARCH_SQ8: output aliasing not allowed");
        return -1;
    }
    if (!rt_ann_ensure_module(st, errcode, errbuf, errsz)) return -1;

    CUdeviceptr pqc = qc->dev_ptr, pqg = qg->dev_ptr, ppids = pids->dev_ptr, ploffs = loffs->dev_ptr;
    CUdeviceptr pdbc = dbc->dev_ptr, pdbs = dbs->dev_ptr, pdbi = dbi->dev_ptr;
    CUdeviceptr ppv = pv->dev_ptr, ppi = pi->dev_ptr, pov = ov->dev_ptr, poi = oi->dev_ptr;
    uint32_t uMaxN = (uint32_t)max_N64;

    if (mode == 0) {
        uint32_t off_sv = (uD + ngroups * 4u + 15u) & ~15u;
        uint32_t smem = off_sv + 512u * 8u + 32u;
        void *p1[] = {&pqc, &pqg, &ppids, &ploffs, &pdbc, &pdbs, &pdbi, &ppv, &ppi,
                      &uQ, &uD, &uL, &uP, &slices, &uK, &uMaxN};
        if (rt_ann_launch(st, RT_ANN_FN_IVF_SCAN_SINGLE, uP * slices, uQ, 256u, smem, p1, errcode, errbuf, errsz) < 0)
            return -1;
    } else {
        CUdeviceptr plqcnt = lqcnt->dev_ptr, plqoff = lqoff->dev_ptr, plqp = lqp->dev_ptr;
        if (st->cu.cuMemsetD32Async(plqcnt, 0u, uL, st->cu.stream) != CUDA_SUCCESS ||
            st->cu.cuMemsetD32Async(ppi, 0xffffffffu, (size_t)partn, st->cu.stream) != CUDA_SUCCESS) {
            RT_ANN_ERR("ERR_CUDA", "ANN_IVF_SEARCH_SQ8: cuMemsetD32Async(scratch) failed");
            return -1;
        }
        uint32_t tot_qp = (uint32_t)qpn;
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
        uint32_t off_sv = (4u * uD + 4u * ngroups * 4u + 15u) & ~15u;
        uint32_t smem = off_sv + 1024u * 8u + 80u;
        void *pm[] = {&pqc, &pqg, &ploffs, &plqoff, &plqp, &pdbc, &pdbs, &pdbi, &ppv, &ppi,
                      &uQ, &uD, &uL, &uP, &uK, &uMaxN};
        if (rt_ann_launch(st, RT_ANN_FN_IVF_SCAN_MULTI, uL, 1u, 256u, smem, pm, errcode, errbuf, errsz) < 0)
            return -1;
    }

    uint32_t M_merge = uP * slices * uK;
    void *p2[] = {&ppv, &ppi, &pov, &poi, &uQ, &M_merge, &uK};
    return rt_ann_launch(st, RT_ANN_FN_TOPK_MERGE, uQ, 1u, 256u, 0u, p2, errcode, errbuf, errsz);
}

/* ANN_KMEANS_ACCUM vecs[+off] assign cent_sum cent_cnt M D nlist */
static int rt_ann_kmeans_accum(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *vecs, *asg, *csum, *ccnt;
    uint64_t v_off = 0;
    int M = 0, D = 0, nlist = 0;
    if (!rt_ann_slot_off(st, a[0], false, &vecs, &v_off) || !rt_ann_slot(st, a[1], false, &asg) ||
        !rt_ann_slot(st, a[2], false, &csum) || !rt_ann_slot(st, a[3], false, &ccnt) ||
        !rt_parse_int(a[4], &M) || !rt_parse_int(a[5], &D) || !rt_parse_int(a[6], &nlist) ||
        M < 1 || D < 1 || nlist < 1 || nlist > 65536) {
        RT_ANN_ERR("ERR_INVALID_ARG", "ANN_KMEANS_ACCUM: invalid args");
        return -1;
    }
    uint64_t vn = 0, cn = 0;
    CUdeviceptr pv = 0;
    if (!rt_ann_mul2((uint64_t)(uint32_t)M, (uint64_t)(uint32_t)D, &vn) ||
        !rt_ann_mul2((uint64_t)(uint32_t)nlist, (uint64_t)(uint32_t)D, &cn) ||
        !rt_ann_fits_off(vecs, v_off, DT_BF16, vn, &pv) || !rt_ann_fits(asg, DT_I32, (uint64_t)(uint32_t)M) ||
        !rt_ann_fits(csum, DT_F32, cn) || !rt_ann_fits(ccnt, DT_I32, (uint64_t)(uint32_t)nlist)) {
        RT_ANN_ERR("ERR_INVALID_ARG", "ANN_KMEANS_ACCUM: slot mismatch");
        return -1;
    }
    RtSlot *outs[2] = {csum, ccnt};
    RtSlot *ins[2] = {vecs, asg};
    if (!rt_ann_no_alias(outs, 2, ins, 2)) {
        RT_ANN_ERR("ERR_INVALID_ARG", "ANN_KMEANS_ACCUM: output aliasing not allowed");
        return -1;
    }
    if (!rt_ann_ensure_module(st, errcode, errbuf, errsz)) return -1;
    CUdeviceptr pa = asg->dev_ptr, ps = csum->dev_ptr, pc = ccnt->dev_ptr;
    uint32_t uM = (uint32_t)M, uD = (uint32_t)D, uL = (uint32_t)nlist;
    void *params[] = {&pv, &pa, &ps, &pc, &uM, &uD, &uL};
    return rt_ann_launch(st, RT_ANN_FN_KMEANS_ACCUM, uM, 1u, 256u, 0u, params, errcode, errbuf, errsz);
}

/* ANN_KMEANS_NORM cent_sum cent_cnt centroids nlist D */
static int rt_ann_kmeans_norm(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *csum, *ccnt, *cent;
    int nlist = 0, D = 0;
    if (!rt_ann_slot(st, a[0], false, &csum) || !rt_ann_slot(st, a[1], false, &ccnt) ||
        !rt_ann_slot(st, a[2], false, &cent) ||
        !rt_parse_int(a[3], &nlist) || !rt_parse_int(a[4], &D) ||
        nlist < 1 || nlist > 65536 || D < 1) {
        RT_ANN_ERR("ERR_INVALID_ARG", "ANN_KMEANS_NORM: invalid args");
        return -1;
    }
    uint64_t cn = 0;
    if (!rt_ann_mul2((uint64_t)(uint32_t)nlist, (uint64_t)(uint32_t)D, &cn) ||
        !rt_ann_fits(csum, DT_F32, cn) || !rt_ann_fits(ccnt, DT_I32, (uint64_t)(uint32_t)nlist) ||
        !rt_ann_fits(cent, DT_BF16, cn)) {
        RT_ANN_ERR("ERR_INVALID_ARG", "ANN_KMEANS_NORM: slot mismatch");
        return -1;
    }
    RtSlot *outs[1] = {cent};
    RtSlot *ins[2] = {csum, ccnt};
    if (!rt_ann_no_alias(outs, 1, ins, 2)) {
        RT_ANN_ERR("ERR_INVALID_ARG", "ANN_KMEANS_NORM: output aliasing not allowed");
        return -1;
    }
    if (!rt_ann_ensure_module(st, errcode, errbuf, errsz)) return -1;
    CUdeviceptr ps = csum->dev_ptr, pc = ccnt->dev_ptr, pcent = cent->dev_ptr;
    uint32_t uL = (uint32_t)nlist, uD = (uint32_t)D;
    void *params[] = {&ps, &pc, &pcent, &uL, &uD};
    return rt_ann_launch(st, RT_ANN_FN_KMEANS_NORM, uL, 1u, 256u, 0u, params, errcode, errbuf, errsz);
}

/* ANN_GEN_CLUSTERED_BF16 centers out assign base_id M n_clusters D sigma seed */
static int rt_ann_gen_clustered(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *ctr, *out, *asg;
    int base_id = 0, M = 0, nc = 0, D = 0, seed = 0;
    float sigma = 0.0f;
    if (!rt_ann_slot(st, a[0], false, &ctr) || !rt_ann_slot(st, a[1], false, &out) ||
        !rt_ann_slot(st, a[2], true, &asg) ||
        !rt_parse_int(a[3], &base_id) || !rt_parse_int(a[4], &M) || !rt_parse_int(a[5], &nc) ||
        !rt_parse_int(a[6], &D) || !rt_ann_parse_f32(a[7], &sigma) || !rt_parse_int(a[8], &seed) ||
        base_id < 0 || M < 1 || nc < 1 || D < 2 || (D & 1) != 0 || sigma < 0.0f) {
        RT_ANN_ERR("ERR_INVALID_ARG", "ANN_GEN_CLUSTERED_BF16: invalid args");
        return -1;
    }
    uint64_t cn = 0, on = 0;
    if (!rt_ann_mul2((uint64_t)(uint32_t)nc, (uint64_t)(uint32_t)D, &cn) ||
        !rt_ann_mul2((uint64_t)(uint32_t)M, (uint64_t)(uint32_t)D, &on) ||
        !rt_ann_fits(ctr, DT_BF16, cn) || !rt_ann_fits(out, DT_BF16, on) ||
        (asg && !rt_ann_fits(asg, DT_I32, (uint64_t)(uint32_t)M))) {
        RT_ANN_ERR("ERR_INVALID_ARG", "ANN_GEN_CLUSTERED_BF16: slot mismatch");
        return -1;
    }
    RtSlot *outs[2] = {out, asg};
    RtSlot *ins[1] = {ctr};
    if (!rt_ann_no_alias(outs, 2, ins, 1)) {
        RT_ANN_ERR("ERR_INVALID_ARG", "ANN_GEN_CLUSTERED_BF16: output aliasing not allowed");
        return -1;
    }
    if (!rt_ann_ensure_module(st, errcode, errbuf, errsz)) return -1;
    CUdeviceptr pctr = ctr->dev_ptr, pout = out->dev_ptr, pasg = asg ? asg->dev_ptr : 0;
    uint32_t uBase = (uint32_t)base_id, uM = (uint32_t)M, uNc = (uint32_t)nc, uD = (uint32_t)D, uSeed = (uint32_t)seed;
    void *params[] = {&pctr, &pout, &pasg, &uBase, &uM, &uNc, &uD, &sigma, &uSeed};
    return rt_ann_launch(st, RT_ANN_FN_GEN_CLUSTERED, uM, 1u, 256u, 0u, params, errcode, errbuf, errsz);
}

/* Returns 1 handled OK, -1 handled error, 0 not a GPU ANN_ verb. */
static int rt_cuda_ann_try_dispatch(RtState *st, const char *verb, char **toks, int ntoks,
                                    char *payload, size_t psz, char *errcode, char *errbuf, size_t errsz) {
    if (strncmp(verb, "ANN_", 4) != 0) return 0;
    payload[0] = '\0';
    static const struct { const char *name; int nargs; } verbs[] = {
        {"ANN_PREPARE", 0},
        {"ANN_QKNORM_ROPE_SPLIT_BF16", 14},
        {"ANN_ATTN_MERGE_LSE_BF16", 8},
        {"ANN_POOL_L2NORM_BF16", 8},
        {"ANN_RERANK_SCORE_BF16", 9},
        {"ANN_TOPK_PLAN", 3},
        {"ANN_TOPK_F32", 8},
        {"ANN_TOPK_MERGE_F32", 7},
        {"ANN_QUANT_QUERY_SQ8", 5},
        {"ANN_IVF_COUNT", 4},
        {"ANN_IVF_PREFIX_SUM", 3},
        {"ANN_IVF_SCATTER_SQ8", 10},
        {"ANN_IVF_PLAN", 4},
        {"ANN_IVF_SEARCH_SQ8", 19},
        {"ANN_KMEANS_ACCUM", 7},
        {"ANN_KMEANS_NORM", 5},
        {"ANN_GEN_CLUSTERED_BF16", 9},
    };
    int vi = -1;
    for (int i = 0; i < (int)(sizeof(verbs) / sizeof(verbs[0])); ++i) {
        if (strcmp(verb, verbs[i].name) == 0) vi = i;
    }
    /* Not a GPU ANN verb: decline so the daemon reports its generic "unknown verb" (a CPU ANN_*
     * verb with too few tokens for rt_ann_try_dispatch reaches here on a CPU session too). */
    if (vi < 0) return 0;
    if (ntoks != 3 + verbs[vi].nargs) {
        RT_ANN_ERR("ERR_PARSE", "%s expects %d arguments", verb, verbs[vi].nargs);
        return -1;
    }
    if (!rt_l3_supported(st)) {
        RT_ANN_ERR("ERR_UNSUPPORTED", "ANN kernels require an sm_80+ NVIDIA CUDA device");
        return -1;
    }
    char **a = toks + 3;
    switch (vi) {
        case 0:
            return rt_ann_ensure_module(st, errcode, errbuf, errsz) ? 1 : -1;
        case 1: return rt_ann_qknorm_rope_split(st, a, errcode, errbuf, errsz);
        case 2: return rt_ann_attn_merge_lse(st, a, errcode, errbuf, errsz);
        case 3: return rt_ann_pool_l2norm(st, a, errcode, errbuf, errsz);
        case 4: return rt_ann_rerank_score(st, a, errcode, errbuf, errsz);
        case 5: {
            int Q = 0, N = 0, K = 0;
            if (!rt_parse_int(a[0], &Q) || !rt_parse_int(a[1], &N) || !rt_parse_int(a[2], &K) ||
                Q < 1 || Q > 65535 || N < 1 || K < 1 || K > 128 || K > N) {
                RT_ANN_ERR("ERR_INVALID_ARG", "ANN_TOPK_PLAN expects 1<=Q<=65535, 1<=K<=min(128,N)");
                return -1;
            }
            uint32_t C = rt_ann_topk_chunks((uint32_t)Q, (uint32_t)N);
            uint64_t pe = 0;
            if (!rt_cann_mul3((uint64_t)(uint32_t)Q, C, (uint64_t)(uint32_t)K, &pe)) {
                RT_ANN_ERR("ERR_INVALID_ARG", "ANN_TOPK_PLAN overflow");
                return -1;
            }
            snprintf(payload, psz, "%u %" PRIu64, C, pe);
            return 1;
        }
        case 6: return rt_ann_topk_f32(st, a, errcode, errbuf, errsz);
        case 7: return rt_ann_topk_merge_f32(st, a, errcode, errbuf, errsz);
        case 8: return rt_ann_quant_query_sq8(st, a, errcode, errbuf, errsz);
        case 9: return rt_ann_ivf_count(st, a, errcode, errbuf, errsz);
        case 10: return rt_ann_ivf_prefix_sum(st, a, errcode, errbuf, errsz);
        case 11: return rt_ann_ivf_scatter_sq8(st, a, errcode, errbuf, errsz);
        case 12: {
            int Q = 0, nlist = 0, nprobe = 0, K = 0;
            if (!rt_parse_int(a[0], &Q) || !rt_parse_int(a[1], &nlist) || !rt_parse_int(a[2], &nprobe) ||
                !rt_parse_int(a[3], &K) || Q < 1 || Q > 65535 || nlist < 1 || nlist > 65536 ||
                nprobe < 1 || nprobe > nlist || nprobe > 4095 || K < 1 || K > 128) {
                RT_ANN_ERR("ERR_INVALID_ARG", "ANN_IVF_PLAN expects valid Q nlist nprobe K");
                return -1;
            }
            int mode = 0;
            uint32_t sl = 1u;
            rt_ann_ivf_plan_calc((uint32_t)Q, (uint32_t)nprobe, &mode, &sl);
            uint64_t pe = 0;
            uint64_t qp = 0;
            if (!rt_ann_mul2((uint64_t)(uint32_t)Q, (uint64_t)(uint32_t)nprobe, &qp) ||
                !rt_cann_mul3(qp, sl, (uint64_t)(uint32_t)K, &pe)) {
                RT_ANN_ERR("ERR_INVALID_ARG", "ANN_IVF_PLAN overflow");
                return -1;
            }
            snprintf(payload, psz, "%d %u %" PRIu64, mode, sl, pe);
            return 1;
        }
        case 13: return rt_ann_ivf_search_sq8(st, a, errcode, errbuf, errsz);
        case 14: return rt_ann_kmeans_accum(st, a, errcode, errbuf, errsz);
        case 15: return rt_ann_kmeans_norm(st, a, errcode, errbuf, errsz);
        default: return rt_ann_gen_clustered(st, a, errcode, errbuf, errsz);
    }
}

#endif /* ALIEN_ML_RT_CUDA_ANN_H */
