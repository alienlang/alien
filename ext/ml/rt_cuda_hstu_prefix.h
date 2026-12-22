#ifndef ALIEN_ML_RT_CUDA_HSTU_PREFIX_H
#define ALIEN_ML_RT_CUDA_HSTU_PREFIX_H

/* -------------------------------------------------------------------------
 * Wave 7: Fused Generative HSTU Shared-Prefix Ranker & Multimodal Pipeline
 *         CUDA Kernel Engine (sm_80+, nvcc-reproducible PTX 7.0)
 *
 * Implements standard open-source ICML 2024 HSTU (Pointwise SiLU-Attention
 * with relative position & logarithmic time-gap biases) with:
 *   1. Shared-Prefix User-History KV Cache + Candidate-Parallel Scoring:
 *      - Ampere Tensor Core (mma.sync.aligned.m16n8k16 + cp.async double-buf
 *        + ldmatrix.x4 / ldmatrix.x2.trans) BF16 kernel with FP32 accum &
 *        Split-K across S_hist = 1K..32K+ (zero [C, H, S] HBM materialization;
 *        relative pos+time bias precomputed ONCE per history tile and shared
 *        across 64 candidates in SMEM!)
 *      - Exact FP32 Split-K kernel for strict FP32 parity verification
 *   2. Causal Flash-HSTU Prefix Prefill (BF16 Tensor Core & exact FP32)
 *   3. Fused Pre-LN, UVQK Bias+SiLU+Head-Major Split, Post-LN+Gate+Transpose,
 *      Residual+Bias, and Final Scoring Head
 *   4. Zero-Sync Multimodal Pipeline Glue (Stage 1 -> Stage 2 -> Stage 3):
 *      - Top-K Bitonic Merge up to K=512 (extending IVF-SQ8 to K=128..512)
 *      - On-GPU Candidate-to-CR5-TBE CSR Bag Gather
 *      - Pre-Ranker Dense+Sparse Concat & Bias+SiLU
 *      - Candidate Embedding Gather for Stage 3 HSTU
 *
 * RPC verbs (rt_cuda_hstup_try_dispatch):
 *   HSTUP_PREPARE
 *   HSTUP_LAYERNORM x gamma beta out M D eps dtype
 *   HSTUP_BIAS_SILU_SPLIT_UVQK raw bias u v q k M H dh dtype
 *   HSTUP_PREFIX_ATTN q k v t_hist b_pos b_time out S H dh P_max T_buckets inv_norm dtype
 *   HSTUP_CAND_ATTN q_c k_c v_c k_h v_h t_h b_pos b_time o_part o_out C S H dh P_max T_buckets t_req inv_norm split_k dtype
 *   HSTUP_POST_LN_GATE o_hmd u gamma beta out M H dh eps dtype
 *   HSTUP_RES_BIAS x proj bias out M D dtype
 *   HSTUP_SCORE_HEAD x w_head b_head pre_scores out_scores C D alpha dtype
 *   HSTUP_TOPK_MERGE_512 part_val part_idx out_val out_idx Q M K
 *   HSTUP_GATHER_TBE_CSR cand_ids item_sparse out_idx out_offs K T_tables L_bag N_items
 *   HSTUP_PRERANK_CONCAT cand_ids ret_scores item_dense tbe_out out K D_dense TD_tbe N_items
 *   HSTUP_BIAS_SILU_F32 x bias out M D
 *   HSTUP_GATHER_CAND_EMB cand_ids sel_pos item_emb out_ids out_emb C D_emb N_items in_dtype out_dtype
 *   HSTUP_TOPK_1D_F32 scores out_val out_idx N K
 *
 * All launch verbs are stream-ordered and CUDA-Graph capturable once
 * HSTUP_PREPARE has run.
 *
 * Pure-Alien PTX overlay (rt_cuda_hstu_prefix_ptx.h) is emitted at build time by
 * ext/ml/kernels/emit_ml_ptx.aln from ext/ml/kernels/emit_hstu_prefix.aln
 * (PTX 7.0, sm_80+; 0 .local, 0 spills, 0 bytes stack frame on sm_80/sm_89/sm_90a/sm_100a/sm_103a).
 * ------------------------------------------------------------------------- */

#include "rt_common.h"

/* Pure-Alien PTX emitted into build-time overlay rt_cuda_hstu_prefix_ptx.h
 * by ext/ml/kernels/emit_ml_ptx.aln (source: ext/ml/kernels/emit_hstu_prefix.aln). */
#ifdef ALIEN_ML_HAVE_GENERATED_PTX
#include "rt_cuda_hstu_prefix_ptx.h"
#endif

/* -------------------------------------------------------------------------
 * Host Validation, Lazy Module Load & Dispatch (HSTUP_* verbs)
 * ------------------------------------------------------------------------- */

enum {
    RT_HSTUP_FN_LN_F32 = 0,
    RT_HSTUP_FN_LN_BF16,
    RT_HSTUP_FN_UVQK_F32,
    RT_HSTUP_FN_UVQK_BF16,
    RT_HSTUP_FN_PFX_F32,
    RT_HSTUP_FN_PFX_BF16_D64,
    RT_HSTUP_FN_CAND_BF16_D64,
    RT_HSTUP_FN_CAND_BF16_D64_BC128,
    RT_HSTUP_FN_CAND_F32,
    RT_HSTUP_FN_RED_F32,
    RT_HSTUP_FN_RED_BF16,
    RT_HSTUP_FN_POST_LN_F32,
    RT_HSTUP_FN_POST_LN_BF16,
    RT_HSTUP_FN_RES_BIAS_F32,
    RT_HSTUP_FN_RES_BIAS_BF16,
    RT_HSTUP_FN_SCORE_F32,
    RT_HSTUP_FN_SCORE_BF16,
    RT_HSTUP_FN_TOPK_MERGE_512,
    RT_HSTUP_FN_TOPK_1D,
    RT_HSTUP_FN_GATHER_TBE,
    RT_HSTUP_FN_CONCAT_PRE,
    RT_HSTUP_FN_BIAS_SILU_F32,
    RT_HSTUP_FN_GATHER_EMB_FF,
    RT_HSTUP_FN_GATHER_EMB_BB,
    RT_HSTUP_FN_GATHER_EMB_BF,
    RT_HSTUP_FN_GATHER_EMB_FB,
    RT_HSTUP_FN_COUNT
};

static const char *const RT_HSTUP_FN_NAMES[RT_HSTUP_FN_COUNT] = {
    "hstup_layernorm_f32",
    "hstup_layernorm_bf16",
    "hstup_uvqk_split_f32",
    "hstup_uvqk_split_bf16",
    "hstup_prefix_silu_attn_f32",
    "hstup_prefix_silu_attn_bf16_d64",
    "hstup_cand_silu_attn_bf16_d64",
    "hstup_cand_silu_attn_bf16_d64_bc128",
    "hstup_cand_silu_attn_f32",
    "hstup_cand_reduce_f32",
    "hstup_cand_reduce_bf16",
    "hstup_post_ln_gate_f32",
    "hstup_post_ln_gate_bf16",
    "hstup_res_bias_f32",
    "hstup_res_bias_bf16",
    "hstup_score_head_f32",
    "hstup_score_head_bf16",
    "hstup_topk_merge_512_f32",
    "hstup_topk_1d_f32",
    "hstup_gather_tbe_csr",
    "hstup_prerank_concat_f32",
    "hstup_bias_silu_f32",
    "hstup_gather_cand_emb_f32_f32",
    "hstup_gather_cand_emb_bf16_bf16",
    "hstup_gather_cand_emb_bf16_f32",
    "hstup_gather_cand_emb_f32_bf16",
};

#define RT_HSTUP_ERR(code, ...) do { \
    snprintf(errcode, 64, "%s", (code)); \
    snprintf(errbuf, errsz, __VA_ARGS__); \
} while (0)

static bool rt_hstup_mul2(uint64_t a, uint64_t b, uint64_t *out) {
    if (a != 0u && b > UINT64_MAX / a) return false;
    *out = a * b;
    return true;
}
static bool rt_hstup_mul3(uint64_t a, uint64_t b, uint64_t c, uint64_t *out) {
    uint64_t t = 0u;
    return rt_hstup_mul2(a, b, &t) && rt_hstup_mul2(t, c, out);
}
static bool rt_hstup_parse_f32(const char *s, float *out) {
    if (!s || !s[0]) return false;
    char *end = NULL;
    double v = strtod(s, &end);
    if (!end || *end != '\0' || !isfinite(v)) return false;
    *out = (float)v;
    return true;
}
static bool rt_hstup_parse_dt(const char *s, RtDtype *out) {
    if (!s) return false;
    if (strcmp(s, "f32") == 0) { *out = DT_F32; return true; }
    if (strcmp(s, "bf16") == 0) { *out = DT_BF16; return true; }
    return false;
}
static bool rt_hstup_slot(RtState *st, const char *tok, bool allow_none, RtSlot **out) {
    *out = NULL;
    if (allow_none && tok && (strcmp(tok, "none") == 0 || strcmp(tok, "0") == 0)) { return true; }
    uint64_t h = 0u;
    if (!rt_parse_u64(tok, &h)) return false;
    if (h == 0u) return allow_none;
    RtSlot *sl = rt_lookup_handle(st, h);
    if (!sl || !sl->in_use || !sl->is_cuda || sl->dev_ptr == 0 || sl->numel < 0) return false;
    *out = sl;
    return true;
}
static bool rt_hstup_fits(const RtSlot *sl, RtDtype dt, uint64_t need) {
    if (!sl || sl->dtype != dt || sl->numel < 0) return false;
    return (uint64_t)sl->numel >= need;
}
/* True when the device byte ranges of a and b intersect (views and sub-allocations included, not only equal bases). */
static bool rt_hstup_overlap(const RtSlot *a, const RtSlot *b) {
    if (!a || !b || a->dev_ptr == 0 || b->dev_ptr == 0) return false;
    uint64_t a0 = (uint64_t)a->dev_ptr, a1 = a0 + (uint64_t)a->nbytes;
    uint64_t b0 = (uint64_t)b->dev_ptr, b1 = b0 + (uint64_t)b->nbytes;
    if (a1 == a0) a1 = a0 + 1u;
    if (b1 == b0) b1 = b0 + 1u;
    return a0 < b1 && b0 < a1;
}
static bool rt_hstup_no_alias(RtSlot *const *outs, int nout, RtSlot *const *ins, int nin) {
    for (int i = 0; i < nout; ++i) {
        if (!outs[i]) continue;
        for (int j = i + 1; j < nout; ++j) {
            if (rt_hstup_overlap(outs[i], outs[j])) return false;
        }
        for (int j = 0; j < nin; ++j) {
            if (rt_hstup_overlap(outs[i], ins[j])) return false;
        }
    }
    return true;
}

static bool rt_hstup_ensure_module(RtState *st, char *errcode, char *errbuf, size_t errsz) {
    if (st->cu.hstup_mod) return true;
    if (st->cu.is_capturing) {
        RT_HSTUP_ERR("ERR_INVALID_ARG", "HSTUP_PREPARE must be called before CUDA Graph capture");
        return false;
    }
#ifndef ALIEN_ML_HAVE_GENERATED_PTX
    RT_HSTUP_ERR("ERR_NO_CUDA", "hstu_prefix built without generated PTX overlay");
    return false;
#else
    CUmodule mod = NULL;
    CUresult r = st->cu.cuModuleLoadDataEx(&mod, RT_HSTUP_PTX, 0, NULL, NULL);
    if (r != CUDA_SUCCESS || !mod) {
        RT_HSTUP_ERR("ERR_CUDA", "cuModuleLoadDataEx(RT_HSTUP_PTX) failed (%d)", (int)r);
        return false;
    }
    for (int i = 0; i < RT_HSTUP_FN_COUNT; ++i) {
        CUfunction fn = NULL;
        r = st->cu.cuModuleGetFunction(&fn, mod, RT_HSTUP_FN_NAMES[i]);
        if (r != CUDA_SUCCESS || !fn) {
            st->cu.cuModuleUnload(mod);
            RT_HSTUP_ERR("ERR_CUDA", "cuModuleGetFunction(%s) failed (%d)", RT_HSTUP_FN_NAMES[i], (int)r);
            return false;
        }
        st->cu.hstup_fn[i] = fn;
    }
    st->cu.hstup_mod = mod;
    return true;
#endif
}

static int rt_hstup_launch3(RtState *st, int fn_idx, unsigned gx, unsigned gy, unsigned gz,
                            unsigned bx, unsigned smem, void **params,
                            char *errcode, char *errbuf, size_t errsz) {
    if (gx == 0u || gy == 0u || gz == 0u) return 1;
    CUresult r = st->cu.cuLaunchKernel(st->cu.hstup_fn[fn_idx], gx, gy, gz, bx, 1u, 1u,
                                       smem, st->cu.stream, params, NULL);
    if (r != CUDA_SUCCESS) {
        RT_HSTUP_ERR("ERR_CUDA", "cuLaunchKernel(%s) failed (%d)", RT_HSTUP_FN_NAMES[fn_idx], (int)r);
        return -1;
    }
    return 1;
}

/* HSTUP_LAYERNORM x gamma beta out M D eps dtype */
static int rt_hstup_layernorm(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *x, *g, *b, *o;
    int M = 0, D = 0;
    float eps = 1e-5f;
    RtDtype dt = DT_F32;
    if (!rt_hstup_slot(st, a[0], false, &x) || !rt_hstup_slot(st, a[1], false, &g) ||
        !rt_hstup_slot(st, a[2], false, &b) || !rt_hstup_slot(st, a[3], false, &o) ||
        !rt_parse_int(a[4], &M) || !rt_parse_int(a[5], &D) ||
        !rt_hstup_parse_f32(a[6], &eps) || !rt_hstup_parse_dt(a[7], &dt) ||
        M < 1 || M > 65535 || D < 1 || D > 8192 || eps <= 0.0f) {
        RT_HSTUP_ERR("ERR_INVALID_ARG", "HSTUP_LAYERNORM: invalid args");
        return -1;
    }
    uint64_t md = 0u;
    if (!rt_hstup_mul2((uint64_t)(uint32_t)M, (uint64_t)(uint32_t)D, &md) ||
        !rt_hstup_fits(x, dt, md) || !rt_hstup_fits(o, dt, md) ||
        !rt_hstup_fits(g, DT_F32, (uint64_t)(uint32_t)D) || !rt_hstup_fits(b, DT_F32, (uint64_t)(uint32_t)D)) {
        RT_HSTUP_ERR("ERR_INVALID_ARG", "HSTUP_LAYERNORM: slot dtype/size mismatch");
        return -1;
    }
    RtSlot *outs[1] = {o}; RtSlot *ins[3] = {x, g, b};
    if (!rt_hstup_no_alias(outs, 1, ins, 3)) {
        RT_HSTUP_ERR("ERR_INVALID_ARG", "HSTUP_LAYERNORM: output aliasing not allowed");
        return -1;
    }
    if (!rt_hstup_ensure_module(st, errcode, errbuf, errsz)) return -1;
    CUdeviceptr px = x->dev_ptr, pg = g->dev_ptr, pb = b->dev_ptr, po = o->dev_ptr;
    uint32_t uM = (uint32_t)M, uD = (uint32_t)D;
    void *params[] = {&px, &pg, &pb, &po, &uM, &uD, &eps};
    int fn = (dt == DT_BF16) ? RT_HSTUP_FN_LN_BF16 : RT_HSTUP_FN_LN_F32;
    return rt_hstup_launch3(st, fn, uM, 1u, 1u, 128u, 0u, params, errcode, errbuf, errsz);
}

/* HSTUP_BIAS_SILU_SPLIT_UVQK raw bias u v q k M H dh dtype */
static int rt_hstup_uvqk_split(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *raw, *bias, *u, *v, *q, *k;
    int M = 0, H = 0, dh = 0;
    RtDtype dt = DT_F32;
    if (!rt_hstup_slot(st, a[0], false, &raw) || !rt_hstup_slot(st, a[1], false, &bias) ||
        !rt_hstup_slot(st, a[2], false, &u) || !rt_hstup_slot(st, a[3], false, &v) ||
        !rt_hstup_slot(st, a[4], false, &q) || !rt_hstup_slot(st, a[5], false, &k) ||
        !rt_parse_int(a[6], &M) || !rt_parse_int(a[7], &H) || !rt_parse_int(a[8], &dh) ||
        !rt_hstup_parse_dt(a[9], &dt) || M < 1 || H < 1 || H > 128 || dh < 1 || dh > 128) {
        RT_HSTUP_ERR("ERR_INVALID_ARG", "HSTUP_BIAS_SILU_SPLIT_UVQK: invalid args");
        return -1;
    }
    uint64_t D64 = 0u, md = 0u, md4 = 0u;
    if (!rt_hstup_mul2((uint64_t)(uint32_t)H, (uint64_t)(uint32_t)dh, &D64) ||
        !rt_hstup_mul2((uint64_t)(uint32_t)M, D64, &md) ||
        !rt_hstup_mul2(md, 4u, &md4) ||
        !rt_hstup_fits(raw, dt, md4) || !rt_hstup_fits(bias, DT_F32, 4u * D64) ||
        !rt_hstup_fits(u, dt, md) || !rt_hstup_fits(v, dt, md) ||
        !rt_hstup_fits(q, dt, md) || !rt_hstup_fits(k, dt, md)) {
        RT_HSTUP_ERR("ERR_INVALID_ARG", "HSTUP_BIAS_SILU_SPLIT_UVQK: slot dtype/size mismatch");
        return -1;
    }
    RtSlot *outs[4] = {u, v, q, k}; RtSlot *ins[2] = {raw, bias};
    if (!rt_hstup_no_alias(outs, 4, ins, 2)) {
        RT_HSTUP_ERR("ERR_INVALID_ARG", "HSTUP_BIAS_SILU_SPLIT_UVQK: output aliasing not allowed");
        return -1;
    }
    if (!rt_hstup_ensure_module(st, errcode, errbuf, errsz)) return -1;
    CUdeviceptr pr = raw->dev_ptr, pb = bias->dev_ptr;
    CUdeviceptr pu = u->dev_ptr, pv = v->dev_ptr, pq = q->dev_ptr, pk = k->dev_ptr;
    uint32_t uM = (uint32_t)M, uH = (uint32_t)H, udh = (uint32_t)dh;
    uint64_t gx = (md + 255u) / 256u;
    if (gx > UINT32_MAX) { RT_HSTUP_ERR("ERR_INVALID_ARG", "grid overflow"); return -1; }
    void *params[] = {&pr, &pb, &pu, &pv, &pq, &pk, &uM, &uH, &udh};
    int fn = (dt == DT_BF16) ? RT_HSTUP_FN_UVQK_BF16 : RT_HSTUP_FN_UVQK_F32;
    return rt_hstup_launch3(st, fn, (unsigned)gx, 1u, 1u, 256u, 0u, params, errcode, errbuf, errsz);
}

/* HSTUP_PREFIX_ATTN q k v t_hist b_pos b_time out S H dh P_max T_buckets inv_norm dtype */
static int rt_hstup_prefix_attn(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *q, *k, *v, *th, *bp, *bt, *o;
    int S = 0, H = 0, dh = 0, Pm = 0, Tb = 0;
    float inv_norm = 0.0f;
    RtDtype dt = DT_F32;
    if (!rt_hstup_slot(st, a[0], false, &q) || !rt_hstup_slot(st, a[1], false, &k) ||
        !rt_hstup_slot(st, a[2], false, &v) || !rt_hstup_slot(st, a[3], false, &th) ||
        !rt_hstup_slot(st, a[4], false, &bp) || !rt_hstup_slot(st, a[5], false, &bt) ||
        !rt_hstup_slot(st, a[6], false, &o) ||
        !rt_parse_int(a[7], &S) || !rt_parse_int(a[8], &H) || !rt_parse_int(a[9], &dh) ||
        !rt_parse_int(a[10], &Pm) || !rt_parse_int(a[11], &Tb) ||
        !rt_hstup_parse_f32(a[12], &inv_norm) || !rt_hstup_parse_dt(a[13], &dt) ||
        S < 1 || S > 65536 || H < 1 || H > 64 || dh < 1 || dh > 128 || Pm < 1 || Tb < 1 || inv_norm <= 0.0f) {
        RT_HSTUP_ERR("ERR_INVALID_ARG", "HSTUP_PREFIX_ATTN: invalid args");
        return -1;
    }
    if (dt == DT_BF16 && dh != 64) {
        RT_HSTUP_ERR("ERR_INVALID_ARG", "HSTUP_PREFIX_ATTN bf16 Tensor Core path requires dh == 64");
        return -1;
    }
    uint64_t qn = 0u, bpn = 0u, btn = 0u;
    if (!rt_hstup_mul3((uint64_t)(uint32_t)H, (uint64_t)(uint32_t)S, (uint64_t)(uint32_t)dh, &qn) ||
        !rt_hstup_mul2((uint64_t)(uint32_t)H, (uint64_t)(uint32_t)Pm, &bpn) ||
        !rt_hstup_mul2((uint64_t)(uint32_t)H, (uint64_t)(uint32_t)Tb, &btn) ||
        !rt_hstup_fits(q, dt, qn) || !rt_hstup_fits(k, dt, qn) ||
        !rt_hstup_fits(v, dt, qn) || !rt_hstup_fits(o, dt, qn) ||
        !rt_hstup_fits(th, DT_I32, (uint64_t)(uint32_t)S) ||
        !rt_hstup_fits(bp, DT_F32, bpn) || !rt_hstup_fits(bt, DT_F32, btn)) {
        RT_HSTUP_ERR("ERR_INVALID_ARG", "HSTUP_PREFIX_ATTN: slot dtype/size mismatch");
        return -1;
    }
    RtSlot *outs[1] = {o}; RtSlot *ins[6] = {q, k, v, th, bp, bt};
    if (!rt_hstup_no_alias(outs, 1, ins, 6)) {
        RT_HSTUP_ERR("ERR_INVALID_ARG", "HSTUP_PREFIX_ATTN: output aliasing not allowed");
        return -1;
    }
    if (!rt_hstup_ensure_module(st, errcode, errbuf, errsz)) return -1;
    CUdeviceptr pq = q->dev_ptr, pk = k->dev_ptr, pv = v->dev_ptr;
    CUdeviceptr pth = th->dev_ptr, pbp = bp->dev_ptr, pbt = bt->dev_ptr, po = o->dev_ptr;
    uint32_t uS = (uint32_t)S, uH = (uint32_t)H, udh = (uint32_t)dh, uPm = (uint32_t)Pm, uTb = (uint32_t)Tb;
    float inv_sqrt_d = 1.0f / sqrtf((float)dh);
    if (dt == DT_BF16) {
        unsigned smem = 2u * (2u * 64u * 72u * 2u) + 3u * 64u * 4u; /* 37,632 B */
        void *params[] = {&pq, &pk, &pv, &pth, &pbp, &pbt, &po, &uS, &uH, &uPm, &uTb, &inv_sqrt_d, &inv_norm};
        return rt_hstup_launch3(st, RT_HSTUP_FN_PFX_BF16_D64, (uS + 63u) / 64u, uH, 1u, 128u, smem,
                                params, errcode, errbuf, errsz);
    } else {
        unsigned smem = (2u * 32u * udh + 32u) * 4u;
        void *params[] = {&pq, &pk, &pv, &pth, &pbp, &pbt, &po, &uS, &uH, &udh, &uPm, &uTb, &inv_sqrt_d, &inv_norm};
        return rt_hstup_launch3(st, RT_HSTUP_FN_PFX_F32, (uS + 7u) / 8u, uH, 1u, 256u, smem,
                                params, errcode, errbuf, errsz);
    }
}

/* HSTUP_CAND_ATTN q_c k_c v_c k_h v_h t_h b_pos b_time o_part o_out
 *                 C S H dh P_max T_buckets t_req inv_norm split_k dtype */
static int rt_hstup_cand_attn(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *qc, *kc, *vc, *kh, *vh, *th, *bp, *bt, *op, *oo;
    int C = 0, S = 0, H = 0, dh = 0, Pm = 0, Tb = 0, t_req = 0, sk = 0;
    float inv_norm = 0.0f;
    RtDtype dt = DT_F32;
    if (!rt_hstup_slot(st, a[0], false, &qc) || !rt_hstup_slot(st, a[1], false, &kc) ||
        !rt_hstup_slot(st, a[2], false, &vc) || !rt_hstup_slot(st, a[3], false, &kh) ||
        !rt_hstup_slot(st, a[4], false, &vh) || !rt_hstup_slot(st, a[5], false, &th) ||
        !rt_hstup_slot(st, a[6], false, &bp) || !rt_hstup_slot(st, a[7], false, &bt) ||
        !rt_hstup_slot(st, a[8], false, &op) || !rt_hstup_slot(st, a[9], false, &oo) ||
        !rt_parse_int(a[10], &C) || !rt_parse_int(a[11], &S) || !rt_parse_int(a[12], &H) ||
        !rt_parse_int(a[13], &dh) || !rt_parse_int(a[14], &Pm) || !rt_parse_int(a[15], &Tb) ||
        !rt_parse_int(a[16], &t_req) || !rt_hstup_parse_f32(a[17], &inv_norm) ||
        !rt_parse_int(a[18], &sk) || !rt_hstup_parse_dt(a[19], &dt) ||
        C < 1 || C > 4096 || S < 1 || S > 65536 || H < 1 || H > 64 ||
        dh < 1 || dh > 128 || Pm < 1 || Tb < 1 || inv_norm <= 0.0f || sk < 1 || sk > 32) {
        RT_HSTUP_ERR("ERR_INVALID_ARG", "HSTUP_CAND_ATTN: invalid args");
        return -1;
    }
    if (dt == DT_BF16 && dh != 64) {
        RT_HSTUP_ERR("ERR_INVALID_ARG", "HSTUP_CAND_ATTN bf16 Tensor Core path requires dh == 64");
        return -1;
    }
    uint64_t cn = 0u, hn = 0u, pn = 0u, bpn = 0u, btn = 0u;
    if (!rt_hstup_mul3((uint64_t)(uint32_t)H, (uint64_t)(uint32_t)C, (uint64_t)(uint32_t)dh, &cn) ||
        !rt_hstup_mul3((uint64_t)(uint32_t)H, (uint64_t)(uint32_t)S, (uint64_t)(uint32_t)dh, &hn) ||
        !rt_hstup_mul2((uint64_t)(uint32_t)sk, cn, &pn) ||
        !rt_hstup_mul2((uint64_t)(uint32_t)H, (uint64_t)(uint32_t)Pm, &bpn) ||
        !rt_hstup_mul2((uint64_t)(uint32_t)H, (uint64_t)(uint32_t)Tb, &btn) ||
        !rt_hstup_fits(qc, dt, cn) || !rt_hstup_fits(kc, dt, cn) || !rt_hstup_fits(vc, dt, cn) ||
        !rt_hstup_fits(kh, dt, hn) || !rt_hstup_fits(vh, dt, hn) ||
        !rt_hstup_fits(th, DT_I32, (uint64_t)(uint32_t)S) ||
        !rt_hstup_fits(bp, DT_F32, bpn) || !rt_hstup_fits(bt, DT_F32, btn) ||
        !rt_hstup_fits(op, DT_F32, pn) || !rt_hstup_fits(oo, dt, cn)) {
        RT_HSTUP_ERR("ERR_INVALID_ARG", "HSTUP_CAND_ATTN: slot dtype/size mismatch");
        return -1;
    }
    RtSlot *outs[2] = {op, oo}; RtSlot *ins[8] = {qc, kc, vc, kh, vh, th, bp, bt};
    if (!rt_hstup_no_alias(outs, 2, ins, 8)) {
        RT_HSTUP_ERR("ERR_INVALID_ARG", "HSTUP_CAND_ATTN: output aliasing not allowed");
        return -1;
    }
    if (!rt_hstup_ensure_module(st, errcode, errbuf, errsz)) return -1;
    CUdeviceptr pqc = qc->dev_ptr, pkc = kc->dev_ptr, pvc = vc->dev_ptr;
    CUdeviceptr pkh = kh->dev_ptr, pvh = vh->dev_ptr, pth = th->dev_ptr;
    CUdeviceptr pbp = bp->dev_ptr, pbt = bt->dev_ptr, pop = op->dev_ptr, poo = oo->dev_ptr;
    uint32_t uC = (uint32_t)C, uS = (uint32_t)S, uH = (uint32_t)H, udh = (uint32_t)dh;
    uint32_t uPm = (uint32_t)Pm, uTb = (uint32_t)Tb, uSk = (uint32_t)sk;
    int32_t iTreq = (int32_t)t_req;
    float inv_sqrt_d = 1.0f / sqrtf((float)dh);

    if (dt == DT_BF16) {
        unsigned smem = 2u * (2u * 64u * 72u * 2u) + 2u * 64u * 4u; /* 37,376 B */
        void *p1[] = {&pqc, &pkh, &pvh, &pth, &pbp, &pbt, &pop, &uC, &uS, &uH, &uPm, &uTb, &iTreq, &inv_sqrt_d, &uSk};
        int cfn = (uC >= 96u) ? RT_HSTUP_FN_CAND_BF16_D64_BC128 : RT_HSTUP_FN_CAND_BF16_D64;
        unsigned cgx = (uC >= 96u) ? ((uC + 127u) / 128u) : ((uC + 63u) / 64u);
        unsigned cbx = (uC >= 96u) ? 256u : 128u;
        if (rt_hstup_launch3(st, cfn, cgx, uH, uSk, cbx, smem,
                             p1, errcode, errbuf, errsz) < 0) return -1;
        void *p2[] = {&pop, &pqc, &pkc, &pvc, &pbp, &pbt, &poo, &uC, &uH, &udh, &uPm, &uTb, &uSk, &inv_sqrt_d, &inv_norm};
        return rt_hstup_launch3(st, RT_HSTUP_FN_RED_BF16, uC, uH, 1u, 32u, 0u, p2, errcode, errbuf, errsz);
    } else {
        unsigned smem = (2u * 32u * udh + 32u) * 4u;
        void *p1[] = {&pqc, &pkh, &pvh, &pth, &pbp, &pbt, &pop, &uC, &uS, &uH, &udh, &uPm, &uTb, &iTreq, &inv_sqrt_d, &uSk};
        if (rt_hstup_launch3(st, RT_HSTUP_FN_CAND_F32, (uC + 7u) / 8u, uH, uSk, 256u, smem,
                             p1, errcode, errbuf, errsz) < 0) return -1;
        void *p2[] = {&pop, &pqc, &pkc, &pvc, &pbp, &pbt, &poo, &uC, &uH, &udh, &uPm, &uTb, &uSk, &inv_sqrt_d, &inv_norm};
        return rt_hstup_launch3(st, RT_HSTUP_FN_RED_F32, uC, uH, 1u, 32u, 0u, p2, errcode, errbuf, errsz);
    }
}

/* HSTUP_POST_LN_GATE o_hmd u gamma beta out M H dh eps dtype */
static int rt_hstup_post_ln_gate(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *oh, *u, *g, *b, *o;
    int M = 0, H = 0, dh = 0;
    float eps = 1e-5f;
    RtDtype dt = DT_F32;
    if (!rt_hstup_slot(st, a[0], false, &oh) || !rt_hstup_slot(st, a[1], false, &u) ||
        !rt_hstup_slot(st, a[2], false, &g) || !rt_hstup_slot(st, a[3], false, &b) ||
        !rt_hstup_slot(st, a[4], false, &o) ||
        !rt_parse_int(a[5], &M) || !rt_parse_int(a[6], &H) || !rt_parse_int(a[7], &dh) ||
        !rt_hstup_parse_f32(a[8], &eps) || !rt_hstup_parse_dt(a[9], &dt) ||
        M < 1 || M > 65535 || H < 1 || H > 128 || dh < 1 || dh > 128 || eps <= 0.0f) {
        RT_HSTUP_ERR("ERR_INVALID_ARG", "HSTUP_POST_LN_GATE: invalid args");
        return -1;
    }
    uint64_t D64 = 0u, md = 0u;
    if (!rt_hstup_mul2((uint64_t)(uint32_t)H, (uint64_t)(uint32_t)dh, &D64) ||
        !rt_hstup_mul2((uint64_t)(uint32_t)M, D64, &md) ||
        !rt_hstup_fits(oh, dt, md) || !rt_hstup_fits(u, dt, md) || !rt_hstup_fits(o, dt, md) ||
        !rt_hstup_fits(g, DT_F32, D64) || !rt_hstup_fits(b, DT_F32, D64)) {
        RT_HSTUP_ERR("ERR_INVALID_ARG", "HSTUP_POST_LN_GATE: slot dtype/size mismatch");
        return -1;
    }
    RtSlot *outs[1] = {o}; RtSlot *ins[4] = {oh, u, g, b};
    if (!rt_hstup_no_alias(outs, 1, ins, 4)) {
        RT_HSTUP_ERR("ERR_INVALID_ARG", "HSTUP_POST_LN_GATE: output aliasing not allowed");
        return -1;
    }
    if (!rt_hstup_ensure_module(st, errcode, errbuf, errsz)) return -1;
    CUdeviceptr poh = oh->dev_ptr, pu = u->dev_ptr, pg = g->dev_ptr, pb = b->dev_ptr, po = o->dev_ptr;
    uint32_t uM = (uint32_t)M, uH = (uint32_t)H, udh = (uint32_t)dh;
    void *params[] = {&poh, &pu, &pg, &pb, &po, &uM, &uH, &udh, &eps};
    int fn = (dt == DT_BF16) ? RT_HSTUP_FN_POST_LN_BF16 : RT_HSTUP_FN_POST_LN_F32;
    return rt_hstup_launch3(st, fn, uM, 1u, 1u, 128u, 0u, params, errcode, errbuf, errsz);
}

/* HSTUP_RES_BIAS x proj bias out M D dtype */
static int rt_hstup_res_bias(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *x, *p, *b, *o;
    int M = 0, D = 0;
    RtDtype dt = DT_F32;
    if (!rt_hstup_slot(st, a[0], false, &x) || !rt_hstup_slot(st, a[1], false, &p) ||
        !rt_hstup_slot(st, a[2], false, &b) || !rt_hstup_slot(st, a[3], false, &o) ||
        !rt_parse_int(a[4], &M) || !rt_parse_int(a[5], &D) || !rt_hstup_parse_dt(a[6], &dt) ||
        M < 1 || D < 1) {
        RT_HSTUP_ERR("ERR_INVALID_ARG", "HSTUP_RES_BIAS: invalid args");
        return -1;
    }
    uint64_t md = 0u;
    if (!rt_hstup_mul2((uint64_t)(uint32_t)M, (uint64_t)(uint32_t)D, &md) ||
        !rt_hstup_fits(x, dt, md) || !rt_hstup_fits(p, dt, md) || !rt_hstup_fits(o, dt, md) ||
        !rt_hstup_fits(b, DT_F32, (uint64_t)(uint32_t)D)) {
        RT_HSTUP_ERR("ERR_INVALID_ARG", "HSTUP_RES_BIAS: slot dtype/size mismatch");
        return -1;
    }
    RtSlot *outs[1] = {o}; RtSlot *ins[2] = {p, b};
    if (!rt_hstup_no_alias(outs, 1, ins, 2)) {
        RT_HSTUP_ERR("ERR_INVALID_ARG", "HSTUP_RES_BIAS: output aliasing not allowed");
        return -1;
    }
    if (o != x && rt_hstup_overlap(o, x)) {
        RT_HSTUP_ERR("ERR_INVALID_ARG", "HSTUP_RES_BIAS: partial overlap between o and x");
        return -1;
    }
    if (!rt_hstup_ensure_module(st, errcode, errbuf, errsz)) return -1;
    CUdeviceptr px = x->dev_ptr, pp = p->dev_ptr, pb = b->dev_ptr, po = o->dev_ptr;
    uint32_t uM = (uint32_t)M, uD = (uint32_t)D;
    uint64_t gx = (md + 255u) / 256u;
    if (gx > UINT32_MAX) { RT_HSTUP_ERR("ERR_INVALID_ARG", "grid overflow"); return -1; }
    void *params[] = {&px, &pp, &pb, &po, &uM, &uD};
    int fn = (dt == DT_BF16) ? RT_HSTUP_FN_RES_BIAS_BF16 : RT_HSTUP_FN_RES_BIAS_F32;
    return rt_hstup_launch3(st, fn, (unsigned)gx, 1u, 1u, 256u, 0u, params, errcode, errbuf, errsz);
}

/* HSTUP_SCORE_HEAD x w_head b_head pre_scores out_scores C D alpha dtype */
static int rt_hstup_score_head(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *x, *w, *b, *pre, *out;
    int C = 0, D = 0;
    float alpha = 0.0f;
    RtDtype dt = DT_F32;
    if (!rt_hstup_slot(st, a[0], false, &x) || !rt_hstup_slot(st, a[1], false, &w) ||
        !rt_hstup_slot(st, a[2], false, &b) || !rt_hstup_slot(st, a[3], true, &pre) ||
        !rt_hstup_slot(st, a[4], false, &out) ||
        !rt_parse_int(a[5], &C) || !rt_parse_int(a[6], &D) ||
        !rt_hstup_parse_f32(a[7], &alpha) || !rt_hstup_parse_dt(a[8], &dt) ||
        C < 1 || C > 65535 || D < 1 || D > 8192) {
        RT_HSTUP_ERR("ERR_INVALID_ARG", "HSTUP_SCORE_HEAD: invalid args");
        return -1;
    }
    uint64_t cd = 0u;
    if (!rt_hstup_mul2((uint64_t)(uint32_t)C, (uint64_t)(uint32_t)D, &cd) ||
        !rt_hstup_fits(x, dt, cd) || !rt_hstup_fits(w, DT_F32, (uint64_t)(uint32_t)D) ||
        !rt_hstup_fits(b, DT_F32, 1u) || !rt_hstup_fits(out, DT_F32, (uint64_t)(uint32_t)C) ||
        (pre && !rt_hstup_fits(pre, DT_F32, (uint64_t)(uint32_t)C))) {
        RT_HSTUP_ERR("ERR_INVALID_ARG", "HSTUP_SCORE_HEAD: slot dtype/size mismatch");
        return -1;
    }
    RtSlot *outs[1] = {out}; RtSlot *ins[4] = {x, w, b, pre};
    if (!rt_hstup_no_alias(outs, 1, ins, 4)) {
        RT_HSTUP_ERR("ERR_INVALID_ARG", "HSTUP_SCORE_HEAD: output aliasing not allowed");
        return -1;
    }
    if (!rt_hstup_ensure_module(st, errcode, errbuf, errsz)) return -1;
    CUdeviceptr px = x->dev_ptr, pw = w->dev_ptr, pb = b->dev_ptr;
    CUdeviceptr ppre = pre ? pre->dev_ptr : 0, pout = out->dev_ptr;
    uint32_t uC = (uint32_t)C, uD = (uint32_t)D;
    void *params[] = {&px, &pw, &pb, &ppre, &pout, &uC, &uD, &alpha};
    int fn = (dt == DT_BF16) ? RT_HSTUP_FN_SCORE_BF16 : RT_HSTUP_FN_SCORE_F32;
    return rt_hstup_launch3(st, fn, uC, 1u, 1u, 128u, 0u, params, errcode, errbuf, errsz);
}

/* HSTUP_TOPK_MERGE_512 part_val part_idx out_val out_idx Q M K */
static int rt_hstup_topk_merge_512(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *pv, *pi, *ov, *oi;
    int Q = 0, M = 0, K = 0;
    if (!rt_hstup_slot(st, a[0], false, &pv) || !rt_hstup_slot(st, a[1], false, &pi) ||
        !rt_hstup_slot(st, a[2], false, &ov) || !rt_hstup_slot(st, a[3], false, &oi) ||
        !rt_parse_int(a[4], &Q) || !rt_parse_int(a[5], &M) || !rt_parse_int(a[6], &K) ||
        Q < 1 || Q > 65535 || M < 1 || K < 1 || K > 512 || K > M) {
        RT_HSTUP_ERR("ERR_INVALID_ARG", "HSTUP_TOPK_MERGE_512: invalid args (1<=K<=min(512,M))");
        return -1;
    }
    uint64_t qm = 0u, qk = 0u;
    if (!rt_hstup_mul2((uint64_t)(uint32_t)Q, (uint64_t)(uint32_t)M, &qm) ||
        !rt_hstup_mul2((uint64_t)(uint32_t)Q, (uint64_t)(uint32_t)K, &qk) ||
        !rt_hstup_fits(pv, DT_F32, qm) || !rt_hstup_fits(pi, DT_I32, qm) ||
        !rt_hstup_fits(ov, DT_F32, qk) || !rt_hstup_fits(oi, DT_I32, qk)) {
        RT_HSTUP_ERR("ERR_INVALID_ARG", "HSTUP_TOPK_MERGE_512: slot mismatch");
        return -1;
    }
    RtSlot *outs[2] = {ov, oi}; RtSlot *ins[2] = {pv, pi};
    if (!rt_hstup_no_alias(outs, 2, ins, 2)) {
        RT_HSTUP_ERR("ERR_INVALID_ARG", "HSTUP_TOPK_MERGE_512: output aliasing not allowed");
        return -1;
    }
    if (!rt_hstup_ensure_module(st, errcode, errbuf, errsz)) return -1;
    CUdeviceptr ppv = pv->dev_ptr, ppi = pi->dev_ptr, pov = ov->dev_ptr, poi = oi->dev_ptr;
    uint32_t uQ = (uint32_t)Q, uM = (uint32_t)M, uK = (uint32_t)K;
    void *params[] = {&ppv, &ppi, &pov, &poi, &uQ, &uM, &uK};
    return rt_hstup_launch3(st, RT_HSTUP_FN_TOPK_MERGE_512, uQ, 1u, 1u, 256u, 0u, params, errcode, errbuf, errsz);
}

/* HSTUP_TOPK_1D_F32 scores out_val out_idx N K */
static int rt_hstup_topk_1d(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *sc, *ov, *oi;
    int N = 0, K = 0;
    if (!rt_hstup_slot(st, a[0], false, &sc) || !rt_hstup_slot(st, a[1], false, &ov) ||
        !rt_hstup_slot(st, a[2], false, &oi) || !rt_parse_int(a[3], &N) || !rt_parse_int(a[4], &K) ||
        N < 1 || K < 1 || K > 512 || K > N) {
        RT_HSTUP_ERR("ERR_INVALID_ARG", "HSTUP_TOPK_1D_F32: invalid args");
        return -1;
    }
    if (!rt_hstup_fits(sc, DT_F32, (uint64_t)(uint32_t)N) ||
        !rt_hstup_fits(ov, DT_F32, (uint64_t)(uint32_t)K) ||
        !rt_hstup_fits(oi, DT_I32, (uint64_t)(uint32_t)K)) {
        RT_HSTUP_ERR("ERR_INVALID_ARG", "HSTUP_TOPK_1D_F32: slot mismatch");
        return -1;
    }
    RtSlot *outs[2] = {ov, oi}; RtSlot *ins[1] = {sc};
    if (!rt_hstup_no_alias(outs, 2, ins, 1)) {
        RT_HSTUP_ERR("ERR_INVALID_ARG", "HSTUP_TOPK_1D_F32: output aliasing not allowed");
        return -1;
    }
    if (!rt_hstup_ensure_module(st, errcode, errbuf, errsz)) return -1;
    CUdeviceptr psc = sc->dev_ptr, pov = ov->dev_ptr, poi = oi->dev_ptr;
    uint32_t uN = (uint32_t)N, uK = (uint32_t)K;
    void *params[] = {&psc, &pov, &poi, &uN, &uK};
    return rt_hstup_launch3(st, RT_HSTUP_FN_TOPK_1D, 1u, 1u, 1u, 256u, 0u, params, errcode, errbuf, errsz);
}

/* HSTUP_GATHER_TBE_CSR cand_ids item_sparse out_idx out_offs K T_tables L_bag N_items */
static int rt_hstup_gather_tbe_csr(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *cids, *isp, *oidx, *ooff;
    int K = 0, Tt = 0, Lb = 0, Ni = 0;
    if (!rt_hstup_slot(st, a[0], false, &cids) || !rt_hstup_slot(st, a[1], false, &isp) ||
        !rt_hstup_slot(st, a[2], false, &oidx) || !rt_hstup_slot(st, a[3], false, &ooff) ||
        !rt_parse_int(a[4], &K) || !rt_parse_int(a[5], &Tt) || !rt_parse_int(a[6], &Lb) ||
        !rt_parse_int(a[7], &Ni) || K < 1 || Tt < 1 || Lb < 1 || Ni < 1) {
        RT_HSTUP_ERR("ERR_INVALID_ARG", "HSTUP_GATHER_TBE_CSR: invalid args");
        return -1;
    }
    uint64_t bags = 0u, tot_idx = 0u, sp_n = 0u;
    if (!rt_hstup_mul2((uint64_t)(uint32_t)K, (uint64_t)(uint32_t)Tt, &bags) ||
        !rt_hstup_mul2(bags, (uint64_t)(uint32_t)Lb, &tot_idx) ||
        !rt_hstup_mul3((uint64_t)(uint32_t)Ni, (uint64_t)(uint32_t)Tt, (uint64_t)(uint32_t)Lb, &sp_n) ||
        !rt_hstup_fits(cids, DT_I32, (uint64_t)(uint32_t)K) ||
        !rt_hstup_fits(isp, DT_I32, sp_n) ||
        !rt_hstup_fits(oidx, DT_I64, tot_idx) ||
        !rt_hstup_fits(ooff, DT_I64, bags + 1u)) {
        RT_HSTUP_ERR("ERR_INVALID_ARG", "HSTUP_GATHER_TBE_CSR: slot mismatch");
        return -1;
    }
    RtSlot *outs[2] = {oidx, ooff}; RtSlot *ins[2] = {cids, isp};
    if (!rt_hstup_no_alias(outs, 2, ins, 2)) {
        RT_HSTUP_ERR("ERR_INVALID_ARG", "HSTUP_GATHER_TBE_CSR: output aliasing not allowed");
        return -1;
    }
    if (!rt_hstup_ensure_module(st, errcode, errbuf, errsz)) return -1;
    CUdeviceptr pc = cids->dev_ptr, pi = isp->dev_ptr, poi = oidx->dev_ptr, poo = ooff->dev_ptr;
    uint32_t uK = (uint32_t)K, uT = (uint32_t)Tt, uL = (uint32_t)Lb, uN = (uint32_t)Ni;
    uint64_t work = (tot_idx > bags + 1u) ? tot_idx : (bags + 1u);
    uint64_t gx = (work + 255u) / 256u;
    if (gx > UINT32_MAX) { RT_HSTUP_ERR("ERR_INVALID_ARG", "grid overflow"); return -1; }
    void *params[] = {&pc, &pi, &poi, &poo, &uK, &uT, &uL, &uN};
    return rt_hstup_launch3(st, RT_HSTUP_FN_GATHER_TBE, (unsigned)gx, 1u, 1u, 256u, 0u, params, errcode, errbuf, errsz);
}

/* HSTUP_PRERANK_CONCAT cand_ids ret_scores item_dense tbe_out out K D_dense TD_tbe N_items */
static int rt_hstup_prerank_concat(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *cids, *rsc, *idns, *tbe, *out;
    int K = 0, Dd = 0, TD = 0, Ni = 0;
    if (!rt_hstup_slot(st, a[0], false, &cids) || !rt_hstup_slot(st, a[1], false, &rsc) ||
        !rt_hstup_slot(st, a[2], false, &idns) || !rt_hstup_slot(st, a[3], false, &tbe) ||
        !rt_hstup_slot(st, a[4], false, &out) ||
        !rt_parse_int(a[5], &K) || !rt_parse_int(a[6], &Dd) || !rt_parse_int(a[7], &TD) ||
        !rt_parse_int(a[8], &Ni) || K < 1 || Dd < 1 || TD < 1 || Ni < 1) {
        RT_HSTUP_ERR("ERR_INVALID_ARG", "HSTUP_PRERANK_CONCAT: invalid args");
        return -1;
    }
    uint64_t idn = 0u, tbn = 0u, outn = 0u;
    uint64_t dtot = 1u + (uint64_t)(uint32_t)Dd + (uint64_t)(uint32_t)TD;
    if (!rt_hstup_mul2((uint64_t)(uint32_t)Ni, (uint64_t)(uint32_t)Dd, &idn) ||
        !rt_hstup_mul2((uint64_t)(uint32_t)K, (uint64_t)(uint32_t)TD, &tbn) ||
        !rt_hstup_mul2((uint64_t)(uint32_t)K, dtot, &outn) ||
        !rt_hstup_fits(cids, DT_I32, (uint64_t)(uint32_t)K) ||
        !rt_hstup_fits(rsc, DT_F32, (uint64_t)(uint32_t)K) ||
        !rt_hstup_fits(idns, DT_F32, idn) ||
        !rt_hstup_fits(tbe, DT_F32, tbn) ||
        !rt_hstup_fits(out, DT_F32, outn)) {
        RT_HSTUP_ERR("ERR_INVALID_ARG", "HSTUP_PRERANK_CONCAT: slot mismatch");
        return -1;
    }
    RtSlot *outs[1] = {out}; RtSlot *ins[4] = {cids, rsc, idns, tbe};
    if (!rt_hstup_no_alias(outs, 1, ins, 4)) {
        RT_HSTUP_ERR("ERR_INVALID_ARG", "HSTUP_PRERANK_CONCAT: output aliasing not allowed");
        return -1;
    }
    if (!rt_hstup_ensure_module(st, errcode, errbuf, errsz)) return -1;
    CUdeviceptr pc = cids->dev_ptr, pr = rsc->dev_ptr, pd = idns->dev_ptr, pt = tbe->dev_ptr, po = out->dev_ptr;
    uint32_t uK = (uint32_t)K, uDd = (uint32_t)Dd, uTD = (uint32_t)TD, uN = (uint32_t)Ni;
    uint64_t gx = (outn + 255u) / 256u;
    if (gx > UINT32_MAX) { RT_HSTUP_ERR("ERR_INVALID_ARG", "grid overflow"); return -1; }
    void *params[] = {&pc, &pr, &pd, &pt, &po, &uK, &uDd, &uTD, &uN};
    return rt_hstup_launch3(st, RT_HSTUP_FN_CONCAT_PRE, (unsigned)gx, 1u, 1u, 256u, 0u, params, errcode, errbuf, errsz);
}

/* HSTUP_BIAS_SILU_F32 x bias out M D */
static int rt_hstup_bias_silu(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *x, *b, *o;
    int M = 0, D = 0;
    if (!rt_hstup_slot(st, a[0], false, &x) || !rt_hstup_slot(st, a[1], false, &b) ||
        !rt_hstup_slot(st, a[2], false, &o) || !rt_parse_int(a[3], &M) || !rt_parse_int(a[4], &D) ||
        M < 1 || D < 1) {
        RT_HSTUP_ERR("ERR_INVALID_ARG", "HSTUP_BIAS_SILU_F32: invalid args");
        return -1;
    }
    uint64_t md = 0u;
    if (!rt_hstup_mul2((uint64_t)(uint32_t)M, (uint64_t)(uint32_t)D, &md) ||
        !rt_hstup_fits(x, DT_F32, md) || !rt_hstup_fits(b, DT_F32, (uint64_t)(uint32_t)D) ||
        !rt_hstup_fits(o, DT_F32, md)) {
        RT_HSTUP_ERR("ERR_INVALID_ARG", "HSTUP_BIAS_SILU_F32: slot mismatch");
        return -1;
    }
    RtSlot *outs[1] = {o}; RtSlot *ins[1] = {b};
    if (!rt_hstup_no_alias(outs, 1, ins, 1)) {
        RT_HSTUP_ERR("ERR_INVALID_ARG", "HSTUP_BIAS_SILU_F32: output aliasing not allowed");
        return -1;
    }
    if (o != x && rt_hstup_overlap(o, x)) {
        RT_HSTUP_ERR("ERR_INVALID_ARG", "HSTUP_BIAS_SILU_F32: partial overlap between o and x");
        return -1;
    }
    if (!rt_hstup_ensure_module(st, errcode, errbuf, errsz)) return -1;
    CUdeviceptr px = x->dev_ptr, pb = b->dev_ptr, po = o->dev_ptr;
    uint32_t uM = (uint32_t)M, uD = (uint32_t)D;
    uint64_t gx = (md + 255u) / 256u;
    if (gx > UINT32_MAX) { RT_HSTUP_ERR("ERR_INVALID_ARG", "grid overflow"); return -1; }
    void *params[] = {&px, &pb, &po, &uM, &uD};
    return rt_hstup_launch3(st, RT_HSTUP_FN_BIAS_SILU_F32, (unsigned)gx, 1u, 1u, 256u, 0u, params, errcode, errbuf, errsz);
}

/* HSTUP_GATHER_CAND_EMB cand_ids sel_pos item_emb out_ids out_emb C D_emb N_items in_dtype out_dtype */
static int rt_hstup_gather_cand_emb(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *cids, *spos, *iemb, *oids, *oemb;
    int C = 0, D = 0, Ni = 0;
    RtDtype idt = DT_F32, odt = DT_F32;
    if (!rt_hstup_slot(st, a[0], false, &cids) || !rt_hstup_slot(st, a[1], false, &spos) ||
        !rt_hstup_slot(st, a[2], false, &iemb) || !rt_hstup_slot(st, a[3], false, &oids) ||
        !rt_hstup_slot(st, a[4], false, &oemb) ||
        !rt_parse_int(a[5], &C) || !rt_parse_int(a[6], &D) || !rt_parse_int(a[7], &Ni) ||
        !rt_hstup_parse_dt(a[8], &idt) || !rt_hstup_parse_dt(a[9], &odt) ||
        C < 1 || D < 1 || Ni < 1) {
        RT_HSTUP_ERR("ERR_INVALID_ARG", "HSTUP_GATHER_CAND_EMB: invalid args");
        return -1;
    }
    uint64_t in_n = 0u, out_n = 0u;
    if (!rt_hstup_mul2((uint64_t)(uint32_t)Ni, (uint64_t)(uint32_t)D, &in_n) ||
        !rt_hstup_mul2((uint64_t)(uint32_t)C, (uint64_t)(uint32_t)D, &out_n) ||
        !rt_hstup_fits(cids, DT_I32, (uint64_t)(uint32_t)C) ||
        !rt_hstup_fits(spos, DT_I32, (uint64_t)(uint32_t)C) ||
        !rt_hstup_fits(iemb, idt, in_n) ||
        !rt_hstup_fits(oids, DT_I32, (uint64_t)(uint32_t)C) ||
        !rt_hstup_fits(oemb, odt, out_n)) {
        RT_HSTUP_ERR("ERR_INVALID_ARG", "HSTUP_GATHER_CAND_EMB: slot mismatch");
        return -1;
    }
    RtSlot *outs[2] = {oids, oemb}; RtSlot *ins[3] = {cids, spos, iemb};
    if (!rt_hstup_no_alias(outs, 2, ins, 3)) {
        RT_HSTUP_ERR("ERR_INVALID_ARG", "HSTUP_GATHER_CAND_EMB: output aliasing not allowed");
        return -1;
    }
    if (!rt_hstup_ensure_module(st, errcode, errbuf, errsz)) return -1;
    CUdeviceptr pc = cids->dev_ptr, ps = spos->dev_ptr, pie = iemb->dev_ptr;
    CUdeviceptr poi = oids->dev_ptr, poe = oemb->dev_ptr;
    uint32_t uC = (uint32_t)C, uD = (uint32_t)D, uN = (uint32_t)Ni;
    uint32_t uKc = (cids->numel > UINT32_MAX) ? UINT32_MAX : (uint32_t)cids->numel;
    uint64_t gx = (out_n + 255u) / 256u;
    if (gx > UINT32_MAX) { RT_HSTUP_ERR("ERR_INVALID_ARG", "grid overflow"); return -1; }
    void *params[] = {&pc, &ps, &pie, &poi, &poe, &uC, &uD, &uN, &uKc};
    int fn = RT_HSTUP_FN_GATHER_EMB_FF;
    if (idt == DT_BF16 && odt == DT_BF16) fn = RT_HSTUP_FN_GATHER_EMB_BB;
    else if (idt == DT_BF16 && odt == DT_F32) fn = RT_HSTUP_FN_GATHER_EMB_BF;
    else if (idt == DT_F32 && odt == DT_BF16) fn = RT_HSTUP_FN_GATHER_EMB_FB;
    return rt_hstup_launch3(st, fn, (unsigned)gx, 1u, 1u, 256u, 0u, params, errcode, errbuf, errsz);
}

/* HSTUP_COPY_RANGE src src_off dst dst_off count (same dtype, stream-ordered DtoD copy) */
static int rt_hstup_copy_range(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *src, *dst;
    uint64_t soff = 0u, doff = 0u, cnt = 0u;
    if (!rt_hstup_slot(st, a[0], false, &src) || !rt_parse_u64(a[1], &soff) ||
        !rt_hstup_slot(st, a[2], false, &dst) || !rt_parse_u64(a[3], &doff) ||
        !rt_parse_u64(a[4], &cnt) || cnt == 0u || src->dtype != dst->dtype) {
        RT_HSTUP_ERR("ERR_INVALID_ARG", "HSTUP_COPY_RANGE: invalid args or dtype mismatch");
        return -1;
    }
    if (soff > (uint64_t)src->numel || cnt > (uint64_t)src->numel - soff ||
        doff > (uint64_t)dst->numel || cnt > (uint64_t)dst->numel - doff) {
        RT_HSTUP_ERR("ERR_INVALID_ARG", "HSTUP_COPY_RANGE: range out of bounds");
        return -1;
    }
    size_t esz = rt_dtype_size(src->dtype);
    if (esz == 0u) {
        RT_HSTUP_ERR("ERR_INVALID_ARG", "HSTUP_COPY_RANGE: unsupported dtype");
        return -1;
    }
    CUdeviceptr ps = src->dev_ptr + (CUdeviceptr)(soff * esz);
    CUdeviceptr pd = dst->dev_ptr + (CUdeviceptr)(doff * esz);
    if (ps == pd) return 1;
    /* cuMemcpyDtoDAsync has memcpy semantics: overlapping source and destination ranges are undefined. */
    uint64_t nb = cnt * (uint64_t)esz;
    if ((uint64_t)ps < (uint64_t)pd + nb && (uint64_t)pd < (uint64_t)ps + nb) {
        RT_HSTUP_ERR("ERR_INVALID_ARG", "HSTUP_COPY_RANGE: overlapping source and destination ranges");
        return -1;
    }
    CUresult r = st->cu.cuMemcpyDtoDAsync_v2(pd, ps, (size_t)(cnt * esz), st->cu.stream);
    if (r != CUDA_SUCCESS) {
        RT_HSTUP_ERR("ERR_CUDA", "HSTUP_COPY_RANGE: cuMemcpyDtoDAsync_v2 failed (%d)", (int)r);
        return -1;
    }
    return 1;
}

/* Returns 1 handled OK, -1 handled error, 0 not an HSTUP_ verb. */
/* Pins all handle-valued argument tokens during CUDA graph capture (no-op outside capture). */
static bool rt_hstup_pin_capture(RtState *st, char **toks, int ntoks,
                                 char *errcode, char *errbuf, size_t errsz) {
    if (!st->cu.is_capturing) return true;
    uint64_t handles[32];
    int nh = 0;
    for (int i = 3; i < ntoks && nh < 32; ++i) {
        uint64_t h = 0;
        if (rt_parse_u64(toks[i], &h) && h > 0 && rt_lookup_handle(st, h) != NULL)
            handles[nh++] = h;
    }
    return nh == 0 || rt_cuda_flash_capture_slots(st, handles, nh, errcode, errbuf, errsz);
}

static int rt_cuda_hstup_try_dispatch(RtState *st, const char *verb, char **toks, int ntoks,
                                      char *payload, size_t psz, char *errcode, char *errbuf, size_t errsz) {
    (void)psz;
    if (strncmp(verb, "HSTUP_", 6) != 0) return 0;
    payload[0] = '\0';
    static const struct { const char *name; int nargs; } verbs[] = {
        {"HSTUP_PREPARE", 0},
        {"HSTUP_LAYERNORM", 8},
        {"HSTUP_BIAS_SILU_SPLIT_UVQK", 10},
        {"HSTUP_PREFIX_ATTN", 14},
        {"HSTUP_CAND_ATTN", 20},
        {"HSTUP_POST_LN_GATE", 10},
        {"HSTUP_RES_BIAS", 7},
        {"HSTUP_SCORE_HEAD", 9},
        {"HSTUP_TOPK_MERGE_512", 7},
        {"HSTUP_TOPK_1D_F32", 5},
        {"HSTUP_GATHER_TBE_CSR", 8},
        {"HSTUP_PRERANK_CONCAT", 9},
        {"HSTUP_BIAS_SILU_F32", 5},
        {"HSTUP_GATHER_CAND_EMB", 10},
        {"HSTUP_COPY_RANGE", 5},
    };
    int vi = -1;
    for (int i = 0; i < (int)(sizeof(verbs) / sizeof(verbs[0])); ++i) {
        if (strcmp(verb, verbs[i].name) == 0) vi = i;
    }
    if (vi < 0) {
        RT_HSTUP_ERR("ERR_PARSE", "unknown HSTUP verb");
        return -1;
    }
    if (ntoks != 3 + verbs[vi].nargs) {
        RT_HSTUP_ERR("ERR_PARSE", "%s expects %d arguments", verb, verbs[vi].nargs);
        return -1;
    }
    if (!rt_l3_supported(st)) {
        RT_HSTUP_ERR("ERR_UNSUPPORTED", "HSTUP kernels require an sm_80+ NVIDIA CUDA device");
        return -1;
    }
    if (!rt_hstup_pin_capture(st, toks, ntoks, errcode, errbuf, errsz)) return -1;
    char **a = toks + 3;
    switch (vi) {
        case 0: return rt_hstup_ensure_module(st, errcode, errbuf, errsz) ? 1 : -1;
        case 1: return rt_hstup_layernorm(st, a, errcode, errbuf, errsz);
        case 2: return rt_hstup_uvqk_split(st, a, errcode, errbuf, errsz);
        case 3: return rt_hstup_prefix_attn(st, a, errcode, errbuf, errsz);
        case 4: return rt_hstup_cand_attn(st, a, errcode, errbuf, errsz);
        case 5: return rt_hstup_post_ln_gate(st, a, errcode, errbuf, errsz);
        case 6: return rt_hstup_res_bias(st, a, errcode, errbuf, errsz);
        case 7: return rt_hstup_score_head(st, a, errcode, errbuf, errsz);
        case 8: return rt_hstup_topk_merge_512(st, a, errcode, errbuf, errsz);
        case 9: return rt_hstup_topk_1d(st, a, errcode, errbuf, errsz);
        case 10: return rt_hstup_gather_tbe_csr(st, a, errcode, errbuf, errsz);
        case 11: return rt_hstup_prerank_concat(st, a, errcode, errbuf, errsz);
        case 12: return rt_hstup_bias_silu(st, a, errcode, errbuf, errsz);
        case 13: return rt_hstup_gather_cand_emb(st, a, errcode, errbuf, errsz);
        default: return rt_hstup_copy_range(st, a, errcode, errbuf, errsz);
    }
}

#endif /* ALIEN_ML_RT_CUDA_HSTU_PREFIX_H */
