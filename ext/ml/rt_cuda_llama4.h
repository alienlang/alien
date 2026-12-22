#ifndef ALIEN_ML_RT_CUDA_LLAMA4_H
#define ALIEN_ML_RT_CUDA_LLAMA4_H

/* -------------------------------------------------------------------------
 * Llama-4 (Scout / Maverick) serving kernels (Wave 6): iRoPE attention and the sigmoid top-1 MoE router
 * (lib/ml/llama4_maverick_tp8.aln drives them).
 *
 * iRoPE: Llama-4 interleaves chunked-local RoPE layers with global NoPE layers (config no_rope_layers[l] == 1: RoPE).
 *   RoPE layers  rotate q / k as complex pairs (2i, 2i + 1) (transformers' apply_rotary_emb, view_as_complex), apply
 *                the optional weightless L2 QK-norm (use_qk_norm; Scout only) and attend inside their chunk:
 *                key j is visible to query i iff j <= i and j / chunk == i / chunk (attention_chunk_size 8192).
 *   NoPE layers  skip RoPE, attend to every earlier position and, with attn_temperature_tuning, scale the query by
 *                log1p(floor((pos + 1) / floor_scale)) * attn_scale + 1 (pos >= floor_scale - 1 only).
 * Every bf16 rounding of transformers' Llama4TextAttention is reproduced (after RoPE, after the L2 norm, after the
 * temperature). K / V live in the paged pools [blocks, H_kv, 16, 128] of PAGED_ATTN_DECODE; decode attention of the
 * chunked layers runs PAGED_ATTN_DECODE on block-table suffixes (L4_CHUNK_TABLE), prefill attention runs L4_ATTN.
 * MoE: Llama4TextMoe routes every token to its top-1 expert and scales the expert INPUT by bf16(sigmoid(logit))
 *   (routed_in = x * score, rounded to bf16) before the SwiGLU expert, plus an always-on shared expert.
 * Checkpoint: compressed-tensors pack-quantized INT4 (group 128, symmetric) MLPs are repacked on the GPU into W4T
 *   (L4_LOAD_W4), for routed experts, the shared expert and the dense FFN layers alike.
 *
 * RPC verbs (rt_cuda_llama4_try_dispatch). Launch verbs are stream-ordered and CUDA-Graph capturable once L4_PREPARE
 * has run; ROPE_TABLE and the loader are synchronous and rejected during capture. Every slot is bounds-, dtype- and
 * (where vectorized) 16-byte-alignment-checked with overflow-checked products, and outputs may not alias inputs.
 *   L4_PREPARE
 *   L4_ROPE_TABLE cos sin P half theta          f32 [P, half] angle tables (transformers' f32 inv_freq / angles)
 *   L4_QKV_PREP qkv cos sin pos slots q_out kc vc T hq hkv P flags floor_scale attn_scale eps
 *       per row of the fused projection [q (hq x 128) | k (hkv x 128) | v (hkv x 128)]: flags 1 = RoPE at pos[t],
 *       2 = L2 QK-norm, 4 = NoPE temperature on q; q_out [T, hq * 128]; K / V written at slots[t] (< 0: none)
 *   L4_CHUNK_TABLE bt alen bt_out len_out B mbps chunk
 *       decode window of the chunked layers: bt_out = bt shifted by ((alen - 1) / chunk * chunk) / 16 blocks,
 *       len_out = alen - that start (chunk % 16 == 0)
 *   L4_ATTN q kc vc bt rowseq pos out T hq hkv mbps nseq chunk scale
 *       row t of sequence rowseq[t] at position pos[t] attends keys [ws, pos[t]] through block table bt [nseq, mbps]
 *       (ws = pos / chunk * chunk when chunk > 0, else 0); mma.sync tiles of 16 rows x 32 keys, P split into bf16
 *       hi + lo, f32 online softmax; out [T, hq * 128]
 *   L4_ROUTE logits x xs ids wts T E D K         top-1 (K = 1) of the bf16-rounded f32 logits, xs = bf16(x * score)
 *   L4_LOAD_W4 fid prefix E e0 I i0 I_full D gu_p gu_s dn_p dn_s   (see rt_l4_load_w4)
 * The host side reuses the DeepSeek header's slot / loader helpers (rt_ds_*; rt_cuda_deepseek_mla.h is included
 * first by alien_ml_rt.c).
 *
 * Pure-Alien PTX emitted into build-time overlay rt_cuda_llama4_ptx.h by
 * ext/ml/kernels/emit_ml_ptx.aln (source: ext/ml/kernels/emit_llama4.aln;
 * 4 .visible .entry kernels, PTX 7.0 sm_80, 0 .local, 0 spills, 0 B stack).
 * ------------------------------------------------------------------------- */

#include "rt_common.h"

#if defined(ALIEN_ML_HAVE_GENERATED_PTX) && !defined(ALIEN_ML_HAVE_W4E_LEAVES)
#error                                                                                                                 \
    "rt_cuda_llama4.h: ALIEN_ML_HAVE_GENERATED_PTX requires -DALIEN_ML_HAVE_W4E_LEAVES and W4E freestanding leaf objects"
#endif

#ifdef ALIEN_ML_HAVE_GENERATED_PTX
#include "rt_cuda_llama4_ptx.h"
#endif

enum { RT_L4_FN_QKV_PREP, RT_L4_FN_CHUNK_TABLE, RT_L4_FN_ATTN, RT_L4_FN_ROUTE, RT_L4_FN_COUNT };

typedef struct {
    CUmodule mod;
    CUfunction fn[RT_L4_FN_COUNT];
} RtL4State;

#define RT_L4_ERR(code, ...)                                                                                           \
    do {                                                                                                               \
        strcpy(errcode, code);                                                                                         \
        snprintf(errbuf, errsz, __VA_ARGS__);                                                                          \
    } while (0)

/* Loads the module once per session (never during a capture). */
static bool rt_l4_ensure_module(RtState *st, char *errcode, char *errbuf, size_t errsz) {
    RtL4State *l4 = (RtL4State *)st->l4_state;
    if (l4 && l4->mod)
        return true;
    if (st->cu.is_capturing) {
        RT_L4_ERR("ERR_CAPTURE", "run L4_PREPARE before CUDA Graph capture");
        return false;
    }
#ifndef ALIEN_ML_HAVE_GENERATED_PTX
    RT_L4_ERR("ERR_NO_CUDA", "Llama-4 built without generated PTX overlay");
    return false;
#else
    if (!l4) {
        l4 = (RtL4State *)calloc(1, sizeof(*l4));
        if (!l4) {
            RT_L4_ERR("ERR_OOM", "Llama-4 state allocation failed");
            return false;
        }
        st->l4_state = l4;
    }
    static const char *const names[RT_L4_FN_COUNT] = {"l4_qkv_prep", "l4_chunk_table", "l4_attn", "l4_route"};
    CUmodule mod = NULL;
    bool ok = st->cu.cuModuleLoadDataEx(&mod, RT_L4_PTX, 0, NULL, NULL) == CUDA_SUCCESS && mod;
    for (int i = 0; ok && i < RT_L4_FN_COUNT; ++i)
        ok = st->cu.cuModuleGetFunction(&l4->fn[i], mod, names[i]) == CUDA_SUCCESS;
    if (!ok) {
        if (mod && st->cu.cuModuleUnload)
            (void)st->cu.cuModuleUnload(mod);
        memset(l4, 0, sizeof(*l4));
        RT_L4_ERR("ERR_CUDA", "Llama-4 module load failed");
        return false;
    }
    l4->mod = mod;
    return true;
#endif
}

#ifdef ALIEN_ML_HAVE_W4E_LEAVES
typedef struct {
    uint64_t dev_ptr;
    int64_t numel;
    uint64_t nbytes, alloc_bytes;
    uint32_t dtype, flags;
} RtL4W4eSlot;
typedef struct {
    int64_t op, flags, d[10];
} RtL4W4eReq;
typedef struct {
    uint64_t v[8];
} RtL4W4ePlan;

_Static_assert(sizeof(RtL4W4eSlot) == 40u && offsetof(RtL4W4eSlot, dtype) == 32u && offsetof(RtL4W4eSlot, flags) == 36u,
               "L4 W4eCSlot ABI pin");
_Static_assert(sizeof(RtL4W4eReq) == 96u && offsetof(RtL4W4eReq, d) == 16u, "L4 CudaOpReq ABI pin");
_Static_assert(sizeof(RtL4W4ePlan) == 64u, "L4 CudaOpPlan ABI pin");

extern int64_t w4e_as_l4_prefix_ok(const uint8_t *s, int64_t n);
extern int64_t w4e_as_l4_plan_op(const uint8_t *req, int64_t rlen, const uint8_t *slots, int64_t slen, uint8_t *out,
                                 int64_t olen);

static bool rt_l4_plan(int64_t op, const int64_t *dims, int nd, RtSlot *const *sl, int nsl, RtL4W4ePlan *po,
                       const char *what, char *errcode, char *errbuf, size_t errsz) {
    RtL4W4eSlot ds[8];
    memset(ds, 0, sizeof(ds));
    for (int i = 0; i < nsl; ++i)
        if (sl[i]) {
            ds[i] =
                (RtL4W4eSlot){(uint64_t)sl[i]->dev_ptr,     sl[i]->numel,           (uint64_t)sl[i]->nbytes,
                              (uint64_t)sl[i]->alloc_bytes, (uint32_t)sl[i]->dtype, 1u | (sl[i]->is_cuda ? 2u : 0u)};
        }
    RtL4W4eReq req = {op, 0, {0}};
    for (int i = 0; i < nd && i < 10; ++i)
        req.d[i] = dims[i];
    memset(po, 0, sizeof(*po));
    if (w4e_as_l4_plan_op((const uint8_t *)&req, (int64_t)sizeof(req), (const uint8_t *)ds, (int64_t)sizeof(ds),
                          (uint8_t *)po, (int64_t)sizeof(*po)) == 0)
        return true;
    RT_L4_ERR("ERR_INVALID_ARG", "%s: invalid dims, slot dtype/size/alignment, or output aliasing", what);
    return false;
}

static bool rt_l4_parse_i64s(char **a, int n, int64_t *v) {
    for (int i = 0; i < n; ++i)
        if (!rt_parse_i64(a[i], &v[i]))
            return false;
    return true;
}

static int rt_l4_launch(RtState *st, int fn, unsigned gx, unsigned gy, unsigned bx, void **params, char *errcode,
                        char *errbuf, size_t errsz) {
    RtL4State *l4 = (RtL4State *)st->l4_state;
    CUresult r = st->cu.cuLaunchKernel(l4->fn[fn], gx, gy, 1u, bx, 1u, 1u, 0u, st->cu.stream, params, NULL);
    if (r != CUDA_SUCCESS) {
        RT_L4_ERR("ERR_CUDA", "Llama-4 kernel %d launch failed: %d", fn, (int)r);
        return -1;
    }
    st->cuda_launches++;
    return 1;
}

/* Prepares the launch: module loaded and the n handles recorded for a capture. */
static bool rt_l4_ready(RtState *st, char **a, int n, char *errcode, char *errbuf, size_t errsz) {
    return rt_l4_ensure_module(st, errcode, errbuf, errsz) && rt_ds_capture(st, a, n, errcode, errbuf, errsz);
}

/* L4_ROPE_TABLE cos sin P half theta: transformers' default Llama-4 rotary angles, reproduced step by step in f32
 * (inv_freq = 1 / theta^(2i / dim) with an f32 exponent and f32 reciprocal, angle = f32(p) * inv_freq rounded to
 * f32), then cos / sin of that f32 angle in f64 rounded once to f32. Synchronous; not capturable. */
static int rt_l4_rope_table(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *s[2];
    int64_t d[2];
    double theta = 0;
    RtL4W4ePlan po;
    if (!rt_ds_slots(st, a, 2, s, NULL) || !rt_l4_parse_i64s(a + 2, 2, d) || !rt_ds_parse_f64(a[4], &theta) ||
        !(theta > 1.0) || theta > 1e12 || s[0] == s[1]) {
        RT_L4_ERR("ERR_INVALID_ARG", "L4_ROPE_TABLE expects cos sin P(1..2^22) half(1..256) theta>1");
        return -1;
    }
    if (!rt_l4_plan(1, d, 2, s, 2, &po, "L4_ROPE_TABLE", errcode, errbuf, errsz))
        return -1;
    if (st->cu.is_capturing) {
        RT_L4_ERR("ERR_CAPTURE", "L4_ROPE_TABLE uploads synchronously; build before capture");
        return -1;
    }
    uint64_t n = po.v[0];
    float *hc = (float *)malloc((size_t)n * sizeof(float)), *hs = (float *)malloc((size_t)n * sizeof(float)), inv[256];
    if (!hc || !hs) {
        free(hc);
        free(hs);
        RT_L4_ERR("ERR_OOM", "L4_ROPE_TABLE host buffers");
        return -1;
    }
    const float base = (float)theta, dim = (float)(2 * d[1]);
    for (int64_t j = 0; j < d[1]; ++j) {
        volatile float e = (float)(2 * j) / dim;
        volatile float pw = (float)pow((double)base, (double)e);
        inv[j] = 1.0f / pw;
    }
    for (int64_t p = 0; p < d[0]; ++p)
        for (int64_t j = 0; j < d[1]; ++j) {
            volatile float ang = (float)p * inv[j];
            hc[(size_t)p * (size_t)d[1] + (size_t)j] = (float)cos((double)ang);
            hs[(size_t)p * (size_t)d[1] + (size_t)j] = (float)sin((double)ang);
        }
    bool c1 = st->cu.cuMemcpyHtoDAsync_v2 &&
              st->cu.cuMemcpyHtoDAsync_v2(s[0]->dev_ptr, hc, (size_t)n * 4u, st->cu.stream) == CUDA_SUCCESS;
    bool ok = c1 && st->cu.cuMemcpyHtoDAsync_v2(s[1]->dev_ptr, hs, (size_t)n * 4u, st->cu.stream) == CUDA_SUCCESS;
    CUresult sr = c1 ? rt_cuda_sync(st) : CUDA_SUCCESS;
    free(hc);
    free(hs);
    if (!ok || sr != CUDA_SUCCESS) {
        st->poisoned = st->poisoned || (ok && sr != RT_CUDA_ERROR_DIST_TIMEOUT);
        RT_L4_ERR(ok ? rt_cuda_sync_errcode(st, sr) : "ERR_CUDA", "L4_ROPE_TABLE: upload failed");
        return -1;
    }
    return 1;
}

/* L4_QKV_PREP qkv cos sin pos slots q_out kc vc T hq hkv P flags floor_scale attn_scale eps */
static int rt_l4_qkv_prep(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *s[8];
    int64_t d[5];
    double fs = 0, as = 0, eps = 0;
    RtL4W4ePlan po;
    if (!rt_ds_slots(st, a, 8, s, NULL) || !rt_l4_parse_i64s(a + 8, 5, d) || !rt_ds_parse_f64(a[13], &fs) ||
        !rt_ds_parse_f64(a[14], &as) || !rt_ds_parse_f64(a[15], &eps) || !(fs >= 1.0) || fs > 1e9 || fabs(as) > 1e3 ||
        !(eps > 0.0) || !(eps < 1.0)) {
        RT_L4_ERR("ERR_INVALID_ARG", "L4_QKV_PREP bad args");
        return -1;
    }
    if (!rt_l4_plan(2, d, 5, s, 8, &po, "L4_QKV_PREP", errcode, errbuf, errsz) ||
        !rt_l4_ready(st, a, 8, errcode, errbuf, errsz))
        return -1;
    CUdeviceptr p[8];
    for (int i = 0; i < 8; ++i)
        p[i] = s[i]->dev_ptr;
    uint32_t uhq = (uint32_t)d[1], uhkv = (uint32_t)d[2], up = (uint32_t)d[3], uns = (uint32_t)po.v[1],
             ufl = (uint32_t)d[4];
    float ffs = (float)fs, fas = (float)as, feps = (float)eps;
    void *params[] = {&p[0], &p[1], &p[2], &p[3], &p[4], &p[5], &p[6], &p[7],
                      &uhq,  &uhkv, &up,   &uns,  &ufl,  &ffs,  &fas,  &feps};
    return rt_l4_launch(st, RT_L4_FN_QKV_PREP, (unsigned)po.v[0], 1u, 128u, params, errcode, errbuf, errsz);
}

/* L4_CHUNK_TABLE bt alen bt_out len_out B mbps chunk */
static int rt_l4_chunk_table(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *s[4];
    int64_t d[3];
    RtL4W4ePlan po;
    if (!rt_ds_slots(st, a, 4, s, NULL) || !rt_l4_parse_i64s(a + 4, 3, d)) {
        RT_L4_ERR("ERR_INVALID_ARG", "L4_CHUNK_TABLE bad args");
        return -1;
    }
    if (!rt_l4_plan(3, d, 3, s, 4, &po, "L4_CHUNK_TABLE", errcode, errbuf, errsz) ||
        !rt_l4_ready(st, a, 4, errcode, errbuf, errsz))
        return -1;
    CUdeviceptr p0 = s[0]->dev_ptr, p1 = s[1]->dev_ptr, p2 = s[2]->dev_ptr, p3 = s[3]->dev_ptr;
    uint32_t um = (uint32_t)d[1], uc = (uint32_t)d[2];
    void *params[] = {&p0, &p1, &p2, &p3, &um, &uc};
    return rt_l4_launch(st, RT_L4_FN_CHUNK_TABLE, (unsigned)po.v[0], 1u, 128u, params, errcode, errbuf, errsz);
}

/* L4_ATTN q kc vc bt rowseq pos out T hq hkv mbps nseq chunk scale */
static int rt_l4_attn(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *s[7];
    int64_t d[6];
    double scale = 0;
    RtL4W4ePlan po;
    if (!rt_ds_slots(st, a, 7, s, NULL) || !rt_l4_parse_i64s(a + 7, 6, d) || !rt_ds_parse_f64(a[13], &scale) ||
        !(scale > 0.0) || scale > 1e3) {
        RT_L4_ERR("ERR_INVALID_ARG", "L4_ATTN bad args");
        return -1;
    }
    if (!rt_l4_plan(4, d, 6, s, 7, &po, "L4_ATTN", errcode, errbuf, errsz) ||
        !rt_l4_ready(st, a, 7, errcode, errbuf, errsz))
        return -1;
    CUdeviceptr p[7];
    for (int i = 0; i < 7; ++i)
        p[i] = s[i]->dev_ptr;
    uint32_t uT = (uint32_t)d[0], uhq = (uint32_t)d[1], uhkv = (uint32_t)d[2], um = (uint32_t)d[3];
    uint32_t uns = (uint32_t)d[4], unb = (uint32_t)po.v[3], uc = (uint32_t)d[5];
    float c2 = (float)(scale * 1.4426950408889634);
    void *params[] = {&p[0], &p[1], &p[2], &p[3], &p[4], &p[5], &p[6], &uT, &uhq, &uhkv, &um, &uns, &unb, &uc, &c2};
    return rt_l4_launch(st, RT_L4_FN_ATTN, (unsigned)po.v[0], (unsigned)po.v[1], (unsigned)po.v[2], params, errcode,
                        errbuf, errsz);
}

/* L4_ROUTE logits x xs ids wts T E D K (K = 1: Llama-4 routes every token to one expert) */
static int rt_l4_route(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *s[5];
    int64_t d[4];
    RtL4W4ePlan po;
    if (!rt_ds_slots(st, a, 5, s, NULL) || !rt_l4_parse_i64s(a + 5, 4, d)) {
        RT_L4_ERR("ERR_INVALID_ARG", "L4_ROUTE bad args");
        return -1;
    }
    if (!rt_l4_plan(5, d, 4, s, 5, &po, "L4_ROUTE", errcode, errbuf, errsz) ||
        !rt_l4_ready(st, a, 5, errcode, errbuf, errsz))
        return -1;
    CUdeviceptr p[5];
    for (int i = 0; i < 5; ++i)
        p[i] = s[i]->dev_ptr;
    uint32_t uE = (uint32_t)d[1], uD = (uint32_t)d[2];
    void *params[] = {&p[0], &p[1], &p[2], &p[3], &p[4], &uE, &uD};
    return rt_l4_launch(st, RT_L4_FN_ROUTE, (unsigned)po.v[0], 1u, 256u, params, errcode, errbuf, errsz);
}

/* Gate and up rows [i0, i0 + I) of the pack-quantized MLP `base` (base.gate_proj / base.up_proj): int32 code rows
 * straight into cbuf (gate rows, then up rows), W4T pack into dpgu, scales widened to f32 in dsgu (same row order). */
static bool rt_l4_load_gate_up(RtState *st, RtStState *s, const RtStFile *f, const char *base, const RtDsMoeGeom *g,
                               CUdeviceptr dpgu, CUdeviceptr dsgu, char *errcode, char *errbuf, size_t errsz) {
    static const char *const proj[2] = {"gate_proj", "up_proj"};
    uint64_t wrow = (uint64_t)g->D / 8u * 4u, srow_n = g->D / 128u;
    for (int k = 0; k < 2; ++k) {
        char name[176];
        int ip = -1, is = -1;
        int nlen = snprintf(name, sizeof(name), "%s.%s", base, proj[k]);
        if (nlen < 0 || (size_t)nlen >= sizeof(name)) {
            RT_L4_ERR("ERR_INVALID_ARG", "llama4 gate/up prefix too long");
            return false;
        }
        if (!rt_ds_ct_tensor(st, s, f, name, g->If, g->D, &ip, &is, errcode, errbuf, errsz))
            return false;
        const RtStTensor *tp = &f->tensors[ip], *ts = &f->tensors[is];
        const RtStShard *shp = &f->shards[tp->shard], *shs = &f->shards[ts->shard];
        uint64_t es = rt_st_dtypes[ts->dtype].size;
        if (!rt_st_upload(st, s, shp, shp->data_off + tp->begin + (uint64_t)g->i0 * wrow, (uint64_t)g->I * wrow,
                          g->cbuf + (uint64_t)k * g->I * wrow, NULL, errcode, errbuf, errsz) ||
            !rt_st_upload(st, s, shs, shs->data_off + ts->begin + (uint64_t)g->i0 * srow_n * es,
                          (uint64_t)g->I * srow_n * es, g->raw, NULL, errcode, errbuf, errsz) ||
            !rt_ds_scales_f32(st, s, ts, g->raw, dsgu + (uint64_t)k * g->I * srow_n * 4u, (uint64_t)g->I * srow_n,
                              errcode, errbuf, errsz))
            return false;
    }
    uint32_t n2 = 2u * g->I, k = g->D;
    CUdeviceptr cb = g->cbuf;
    void *pp[] = {&cb, &dpgu, &n2, &k, &k};
    return rt_st_launch(st, st->cu.fn_w4t_pack, rt_w4t_packed_words(n2, k), pp, errcode, errbuf, errsz) > 0;
}

/* Down columns [i0, i0 + I) of base.down_proj (strided code words and scale groups of every row) into dpdn / dsdn. */
static bool rt_l4_load_down(RtState *st, RtStState *s, const RtStFile *f, const char *base, const RtDsMoeGeom *g,
                            CUdeviceptr dpdn, CUdeviceptr dsdn, char *errcode, char *errbuf, size_t errsz) {
    char name[176];
    int ip = -1, is = -1;
    int nlen = snprintf(name, sizeof(name), "%s.down_proj", base);
    if (nlen < 0 || (size_t)nlen >= sizeof(name)) {
        RT_L4_ERR("ERR_INVALID_ARG", "llama4 down prefix too long");
        return false;
    }
    if (!rt_ds_ct_tensor(st, s, f, name, g->D, g->If, &ip, &is, errcode, errbuf, errsz))
        return false;
    const RtStTensor *tp = &f->tensors[ip], *ts = &f->tensors[is];
    const RtStShard *shp = &f->shards[tp->shard], *shs = &f->shards[ts->shard];
    uint64_t es = rt_st_dtypes[ts->dtype].size;
    uint64_t wrow = (uint64_t)g->If / 8u * 4u, wcol = (uint64_t)g->i0 / 8u * 4u, wlen = (uint64_t)g->I / 8u * 4u;
    uint64_t srow = (uint64_t)g->If / 128u * es, scol = (uint64_t)g->i0 / 128u * es, slen = (uint64_t)g->I / 128u * es;
    if (!rt_ds_upload_strided(st, s, shp, shp->data_off + tp->begin, g->D, wrow, wcol, wlen, g->cbuf, errcode, errbuf,
                              errsz) ||
        !rt_ds_upload_strided(st, s, shs, shs->data_off + ts->begin, g->D, srow, scol, slen, g->raw, errcode, errbuf,
                              errsz) ||
        !rt_ds_scales_f32(st, s, ts, g->raw, dsdn, (uint64_t)g->D * (g->I / 128u), errcode, errbuf, errsz))
        return false;
    uint32_t n = g->D, k = g->I;
    CUdeviceptr cb = g->cbuf;
    void *pp[] = {&cb, &dpdn, &n, &k, &k};
    return rt_st_launch(st, st->cu.fn_w4t_pack, rt_w4t_packed_words(n, k), pp, errcode, errbuf, errsz) > 0;
}

/* L4_LOAD_W4 fid prefix E e0 I i0 I_full D gu_p gu_s dn_p dn_s
 * Repacks compressed-tensors pack-quantized (symmetric INT4, group 128) SwiGLU MLPs on the GPU into the W4T layout
 * consumed by L3_W4_GEMM / L3_W4_DEQUANT (one MLP) and Q3_MOE_W4_* / DS_MOE_GU_W4 (E experts): E >= 1 loads the
 * experts prefix.e0 .. prefix.(e0 + E - 1) into local slots 0 .. E - 1, E == 0 the single MLP `prefix` (a shared
 * expert or a dense FFN). Intermediate slice [i0, i0 + I) of I_full: gate / up rows (packed as one [2 I, D] matrix,
 * gate first) and down columns ([D, I]); bf16 scales widened to f32 exactly. No dequantization. */
static int rt_l4_load_w4(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtStState *s = NULL;
    RtStFile *f = rt_ds_loader_file(st, a[0], "L4_LOAD_W4", &s, errcode, errbuf, errsz);
    if (!f)
        return -1;
    RtSlot *sl[4];
    int64_t d[6];
    RtL4W4ePlan po;
    if (!w4e_as_l4_prefix_ok((const uint8_t *)a[1], (int64_t)strlen(a[1])) || !rt_l4_parse_i64s(a + 2, 6, d) ||
        !rt_ds_slots(st, a + 8, 4, sl, NULL) || !rt_l4_plan(6, d, 6, sl, 4, &po, "L4_LOAD_W4", errcode, errbuf, errsz))
        return -1;
    RtDsMoeGeom g = {0, (uint32_t)d[2], (uint32_t)d[3], (uint32_t)d[4], (uint32_t)d[5], 0, 0};
    uint64_t n = d[0] == 0 ? 1u : (uint64_t)d[0];
    size_t ca = 0, ra = 0;
    bool ok =
        rt_cuda_alloc_dev(st, (size_t)po.v[4], &g.cbuf, &ca) && rt_cuda_alloc_dev(st, (size_t)po.v[5], &g.raw, &ra);
    if (!ok)
        RT_L4_ERR("ERR_OOM", "L4_LOAD_W4: temporary device buffer allocation failed");
    for (uint64_t e = 0; ok && e < n; ++e) {
        char base[160];
        if (d[0] == 0)
            snprintf(base, sizeof(base), "%s", a[1]);
        else
            snprintf(base, sizeof(base), "%s.%d", a[1], (int)d[1] + (int)e);
        ok = rt_l4_load_gate_up(st, s, f, base, &g, sl[0]->dev_ptr + e * po.v[0] * 4u,
                                sl[1]->dev_ptr + e * po.v[2] * 4u, errcode, errbuf, errsz) &&
             rt_l4_load_down(st, s, f, base, &g, sl[2]->dev_ptr + e * po.v[1] * 4u, sl[3]->dev_ptr + e * po.v[3] * 4u,
                             errcode, errbuf, errsz);
    }
    if (ok) {
        CUresult sr = rt_cuda_sync(st);
        if (sr != CUDA_SUCCESS) {
            st->poisoned = st->poisoned || sr != RT_CUDA_ERROR_DIST_TIMEOUT;
            RT_L4_ERR(rt_cuda_sync_errcode(st, sr), "L4_LOAD_W4: stream sync failed");
            ok = false;
        }
    } else if (!st->poisoned && (g.cbuf || g.raw))
        (void)rt_cuda_sync(st);
    if (g.cbuf)
        rt_cuda_free_dev(st, g.cbuf, ca);
    if (g.raw)
        rt_cuda_free_dev(st, g.raw, ra);
    if (ok)
        s->tensors_loaded += n * 9u;
    return ok ? 1 : -1;
}
#endif

/* Returns 1 handled OK, -1 handled error, 0 not an L4_ verb. */
static int rt_cuda_llama4_try_dispatch(RtState *st, const char *verb, char **toks, int ntoks, char *payload, size_t psz,
                                       char *errcode, char *errbuf, size_t errsz) {
    (void)psz;
    if (strncmp(verb, "L4_", 3) != 0)
        return 0;
    payload[0] = '\0';
    static const struct {
        const char *name;
        int nargs;
    } verbs[] = {
        {"L4_PREPARE", 0}, {"L4_ROPE_TABLE", 5}, {"L4_QKV_PREP", 16}, {"L4_CHUNK_TABLE", 7},
        {"L4_ATTN", 14},   {"L4_ROUTE", 9},      {"L4_LOAD_W4", 12},
    };
    int vi = -1;
    for (int i = 0; i < (int)(sizeof(verbs) / sizeof(verbs[0])); ++i)
        if (strcmp(verb, verbs[i].name) == 0)
            vi = i;
    if (vi < 0) {
        RT_L4_ERR("ERR_PARSE", "unknown L4 verb");
        return -1;
    }
    if (ntoks != 3 + verbs[vi].nargs) {
        RT_L4_ERR("ERR_PARSE", "%s expects %d arguments", verb, verbs[vi].nargs);
        return -1;
    }
    if (!rt_l3_supported(st)) {
        RT_L4_ERR("ERR_UNSUPPORTED", "L4 verbs require an sm_80+ NVIDIA CUDA device");
        return -1;
    }
    if (vi == 0)
        return rt_l4_ensure_module(st, errcode, errbuf, errsz) ? 1 : -1;
#ifndef ALIEN_ML_HAVE_W4E_LEAVES
    (void)toks;
    RT_L4_ERR("ERR_NO_CUDA", "%s requires generated PTX and ALIEN_ML_HAVE_W4E_LEAVES", verb);
    return -1;
#else
    char **a = toks + 3;
    switch (vi) {
    case 1:
        return rt_l4_rope_table(st, a, errcode, errbuf, errsz);
    case 2:
        return rt_l4_qkv_prep(st, a, errcode, errbuf, errsz);
    case 3:
        return rt_l4_chunk_table(st, a, errcode, errbuf, errsz);
    case 4:
        return rt_l4_attn(st, a, errcode, errbuf, errsz);
    case 5:
        return rt_l4_route(st, a, errcode, errbuf, errsz);
    default:
        return rt_l4_load_w4(st, a, errcode, errbuf, errsz);
    }
#endif
}

/* Session teardown: unloads the module. */
static void rt_l4_cleanup(RtState *st) {
    RtL4State *l4 = st ? (RtL4State *)st->l4_state : NULL;
    if (!l4)
        return;
    if (l4->mod && st->cu.loaded && st->cu.cuModuleUnload && !st->poisoned && !st->cu.is_capturing &&
        !st->cu.capture_stuck)
        (void)st->cu.cuModuleUnload(l4->mod);
    else if (l4->mod && (st->cu.is_capturing || st->cu.capture_stuck))
        (void)rt_cublas_defer_stuck_handle((void *)l4->mod);
    free(l4);
    st->l4_state = NULL;
}

#endif /* ALIEN_ML_RT_CUDA_LLAMA4_H */
