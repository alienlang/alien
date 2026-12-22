#ifndef ALIEN_ML_RT_CUDA_OMNI_TALKER_H
#define ALIEN_ML_RT_CUDA_OMNI_TALKER_H

/* -------------------------------------------------------------------------
 * Qwen3-Omni Talker kernels (spoken-reply path)
 *
 * BF16 128-expert top-K MoE talker (sigmoid-gated shared expert), GQA decode attention with an
 * MRoPE position offset, code-predictor input / frame embedding with trailing text, top-k + top-p
 * sampler and the Code2Wav codebook-embedding front end. Dense GEMVs, the code predictor and the
 * Code2Wav convolution / transformer stack reuse the TTS_ / VLM_ / L3_ / LT_ verbs.
 *   OT_PREPARE
 *   OT_ATTN_DEC qkv kc vc out qnw knw cos sin pos delta NH NKV max_slots rope_max eps scale ctl
 *                          (B = 1 decode: QK-RMSNorm + RoPE at pos + delta, paged-identity KV write at
 *                           slot pos (block 16, [blk][NKV][16][128]), attention over slots [0, pos])
 *   OT_MOE_ROUTE h lnw xn wr E D K eps ids wts sg ctl
 *                          (xn = RMSNorm(h); logits = xn . wr[0..E] (row E = shared-expert gate);
 *                           softmax top-K renorm -> ids / bf16 weights, sg = bf16(sigmoid(row E)))
 *   OT_MOE_DEC_GU xn ids wgu wsgu inter I Is D K E ctl        (routed + shared gate/up + SiLU, B = 1)
 *   OT_MOE_DEC_DOWN inter ids wts sg wd wsd h I Is D K E ctl  (h += expert-ordered bf16 sum + sg * shared)
 *   OT_ROUTE_ROWS logits ld E K ids wts sg M                  (prefill routing from bf16 logits [M][ld])
 *   OT_MOE_GU x wgu offs pairs inter M I D E K                (tensor-core grouped BF16 gate/up + SiLU)
 *   OT_MOE_DOWN inter wd wts offs pairs dtmp M D I E K        (tensor-core grouped BF16 down * weight)
 *   OT_MOE_COMBINE dtmp ids sdn sg out M D K                  (expert-ordered bf16 sum + sg * shared)
 *   OT_CP_INPUT ch past temb tv cemb cv codes p D ctl         (code-predictor input row of pass p)
 *   OT_FRAME_EMBED codes temb tv cemb cv trail ntrail max_trail pad out D hist max_frames ctl
 *   OT_SAMPLE logits V top_k top_p temp seed step_add cb mode rep seen sup_lo sup_hi eos codes ld_codes ctl
 *   OT_C2W_EMBED codes ld_codes row_off emb nq cbs out T D     (Code2Wav mean of 16 codebook embeddings)
 * Weight banks: wgu [E][2I][D] (gate rows then up rows), wd [E][D][I], wsgu [2Is][D], wsd [D][Is].
 * Every slot operand is checked for residency, dtype, overflow-safe element count and output aliasing
 * (helpers shared with rt_cuda_tts.h, which must be included first); device-side indices (expert ids,
 * codes, positions, group offsets / pairs) are clamped or bounds-checked inside the kernels. Device verbs
 * are stream-ordered and CUDA-Graph capturable after OT_PREPARE; every reduction has a fixed order, so
 * graph replay is bit-identical to eager execution.
 *
 * Pure-Alien PTX overlay (rt_cuda_omni_talker_ptx.h) is emitted at build time by
 * ext/ml/kernels/emit_ml_ptx.aln from ext/ml/kernels/emit_omni_talker.aln
 * (PTX 7.0, sm_80+; 0 .local, 0 spills, 0 bytes stack frame on sm_80/sm_89/sm_90a/sm_100a/sm_103a).
 * ------------------------------------------------------------------------- */

#include "rt_common.h"
#include <math.h>
#include <stdarg.h>

#if defined(ALIEN_ML_HAVE_GENERATED_PTX) && !defined(ALIEN_ML_HAVE_W4E_LEAVES)
#error                                                                                                                 \
    "rt_cuda_omni_talker.h: ALIEN_ML_HAVE_GENERATED_PTX requires -DALIEN_ML_HAVE_W4E_LEAVES and W4E freestanding leaf objects"
#endif

#ifdef ALIEN_ML_HAVE_GENERATED_PTX
#include "rt_cuda_omni_talker_ptx.h"
#endif

enum {
    RT_OT_FN_ATTN_DEC = 0,
    RT_OT_FN_ROUTE,
    RT_OT_FN_DEC_GU,
    RT_OT_FN_DEC_DOWN,
    RT_OT_FN_ROUTE_ROWS,
    RT_OT_FN_GU_MMA,
    RT_OT_FN_DOWN_MMA,
    RT_OT_FN_COMBINE,
    RT_OT_FN_CP_INPUT,
    RT_OT_FN_FRAME_EMBED,
    RT_OT_FN_SAMPLE,
    RT_OT_FN_C2W_EMBED,
    RT_OT_FN_COUNT
};

static const char *const k_rt_ot_names[RT_OT_FN_COUNT] = {
    "ot_attn_dec",     "ot_moe_route",   "ot_moe_dec_gu", "ot_moe_dec_down", "ot_route_rows", "ot_moe_gu_mma",
    "ot_moe_down_mma", "ot_moe_combine", "ot_cp_input",   "ot_frame_embed",  "ot_sample",     "ot_c2w_embed"};

typedef struct {
    CUcontext owner_ctx;
    CUmodule mod;
    CUfunction fn[RT_OT_FN_COUNT];
} RtOtState;

static void rt_ot_shutdown(RtState *st) {
    RtOtState *ot = st ? (RtOtState *)st->ot_state : NULL;
    if (!ot)
        return;
    if (ot->mod && st->is_cuda && st->cu.loaded && !st->poisoned && !st->cu.is_capturing && !st->cu.capture_stuck &&
        st->cu.cuModuleUnload)
        (void)st->cu.cuModuleUnload(ot->mod);
    else if (ot->mod && (st->cu.is_capturing || st->cu.capture_stuck))
        (void)rt_cublas_defer_stuck_handle((void *)ot->mod);
    free(ot);
    st->ot_state = NULL;
}

#define RT_OT_BAD(...) rt_tts_err(errcode, "ERR_INVALID_ARG", errbuf, errsz, __VA_ARGS__)

static bool rt_ot_ensure_module(RtState *st, char *errcode, char *errbuf, size_t errsz) {
    if (!st->is_cuda || !st->cu.loaded || st->cu.is_mock) {
        rt_tts_err(errcode, "ERR_NO_CUDA", errbuf, errsz, "OT kernels require a physical CUDA backend");
        return false;
    }
    RtOtState *ot = (RtOtState *)st->ot_state;
    if (ot && ot->mod && ot->owner_ctx == st->cu.ctx)
        return true;
    if (st->cu.is_capturing) {
        rt_tts_err(errcode, "ERR_CAPTURE", errbuf, errsz, "call OT_PREPARE before capture");
        return false;
    }
#ifndef ALIEN_ML_HAVE_GENERATED_PTX
    rt_tts_err(errcode, "ERR_NO_CUDA", errbuf, errsz, "omni_talker built without generated PTX overlay");
    return false;
#else
    if (!ot) {
        ot = (RtOtState *)calloc(1, sizeof(*ot));
        if (!ot) {
            rt_tts_err(errcode, "ERR_OOM", errbuf, errsz, "OT state allocation failed");
            return false;
        }
        st->ot_state = ot;
    }
    if (ot->mod && st->cu.cuModuleUnload && !st->poisoned)
        (void)st->cu.cuModuleUnload(ot->mod);
    memset(ot, 0, sizeof(*ot));
    CUresult r = st->cu.cuModuleLoadDataEx(&ot->mod, RT_OT_PTX, 0, NULL, NULL);
    if (r != CUDA_SUCCESS || !ot->mod) {
        rt_tts_err(errcode, "ERR_CUDA", errbuf, errsz, "omni talker load failed: %d", (int)r);
        return false;
    }
    for (int i = 0; i < RT_OT_FN_COUNT; ++i) {
        r = st->cu.cuModuleGetFunction(&ot->fn[i], ot->mod, k_rt_ot_names[i]);
        if (r != CUDA_SUCCESS || !ot->fn[i]) {
            st->cu.cuModuleUnload(ot->mod);
            memset(ot, 0, sizeof(*ot));
            rt_tts_err(errcode, "ERR_CUDA", errbuf, errsz, "cuModuleGetFunction(%s) failed: %d", k_rt_ot_names[i],
                       (int)r);
            return false;
        }
    }
    ot->owner_ctx = st->cu.ctx;
    return true;
#endif
}

#ifdef ALIEN_ML_HAVE_W4E_LEAVES
typedef struct {
    uint64_t dev_ptr;
    int64_t numel;
    uint64_t nbytes, alloc_bytes;
    uint32_t dtype, flags;
} RtOtW4eSlot;
typedef struct {
    int64_t op, flags, d[10];
} RtOtW4eReq;
typedef struct {
    uint64_t v[8];
} RtOtW4ePlan;

_Static_assert(sizeof(RtOtW4eSlot) == 40u && offsetof(RtOtW4eSlot, dtype) == 32u && offsetof(RtOtW4eSlot, flags) == 36u,
               "OT W4eCSlot ABI pin");
_Static_assert(sizeof(RtOtW4eReq) == 96u && offsetof(RtOtW4eReq, d) == 16u, "OT CudaOpReq ABI pin");
_Static_assert(sizeof(RtOtW4ePlan) == 64u, "OT CudaOpPlan ABI pin");

extern int64_t w4e_as_ot_plan_op(const uint8_t *req, int64_t rlen, const uint8_t *slots, int64_t slen, uint8_t *out,
                                 int64_t olen);

static bool rt_ot_lookup_slots(RtState *st, char **a, const int *pos, int n, RtTtsArg *ops, RtOtW4eSlot *ds) {
    memset(ds, 0, 11u * sizeof(*ds));
    for (int i = 0; i < n; ++i) {
        uint64_t h = 0;
        memset(&ops[i], 0, sizeof(ops[i]));
        if (!rt_parse_u64(a[pos[i]], &h))
            return false;
        ops[i].h = h;
        if (h == 0)
            continue;
        RtSlot *s = rt_lookup_handle(st, h);
        if (!s)
            return false;
        ops[i].s = s;
        ops[i].p = s->dev_ptr;
        ds[i] = (RtOtW4eSlot){(uint64_t)s->dev_ptr,     s->numel,           (uint64_t)s->nbytes,
                              (uint64_t)s->alloc_bytes, (uint32_t)s->dtype, 1u | (s->is_cuda ? 2u : 0u)};
    }
    return true;
}

static bool rt_ot_plan(int64_t op, const int64_t *dims, int nd, const RtOtW4eSlot *ds, RtOtW4ePlan *po,
                       const char *what, char *errcode, char *errbuf, size_t errsz) {
    RtOtW4eReq req = {op, 0, {0}};
    for (int i = 0; i < nd && i < 10; ++i)
        req.d[i] = dims[i];
    memset(po, 0, sizeof(*po));
    if (w4e_as_ot_plan_op((const uint8_t *)&req, (int64_t)sizeof(req), (const uint8_t *)ds, 11 * (int64_t)sizeof(*ds),
                          (uint8_t *)po, (int64_t)sizeof(*po)) == 0)
        return true;
    RT_OT_BAD("%s: invalid dims, slot dtype/size, or output aliasing", what);
    return false;
}

static int rt_ot_launch(RtState *st, int fn, const RtOtW4ePlan *po, void **params, const RtTtsArg *ops, int nops,
                        char *errcode, char *errbuf, size_t errsz) {
    uint64_t hs[16];
    if (nops > 16)
        return rt_tts_err(errcode, "ERR_INTERNAL", errbuf, errsz, "too many captured operands");
    for (int i = 0; i < nops; ++i)
        hs[i] = ops[i].h;
    unsigned gx = (unsigned)po->v[0], gy = (unsigned)po->v[1], bx = (unsigned)po->v[2];
    if (gx == 0 || po->v[0] > 0x7fffffffu || gy == 0 || po->v[1] > 65535u)
        return RT_OT_BAD("%s: empty or oversized grid", k_rt_ot_names[fn]);
    if (nops > 0 && !rt_cuda_flash_capture_slots(st, hs, nops, errcode, errbuf, errsz))
        return -1;
    RtOtState *ot = (RtOtState *)st->ot_state;
    CUresult r = st->cu.cuLaunchKernel(ot->fn[fn], gx, gy, 1u, bx, 1u, 1u, 0u, st->cu.stream, params, NULL);
    if (r != CUDA_SUCCESS)
        return rt_tts_err(errcode, "ERR_CUDA", errbuf, errsz, "omni talker %s launch failed: %d", k_rt_ot_names[fn],
                          (int)r);
    st->cuda_launches++;
    return 1;
}

/* OT_ATTN_DEC qkv kc vc out qnw knw cos sin pos delta NH NKV max_slots rope_max eps scale ctl */
static int rt_ot_attn_dec(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    int d[4];
    float eps = 0.0f, scale = 0.0f;
    RtTtsArg o[11];
    RtOtW4eSlot ds[11];
    RtOtW4ePlan po;
    static const int sp[11] = {0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 16};
    if (!rt_tts_ints(a + 10, 4, d) || !rt_tts_f32(a[14], &eps) || !rt_tts_f32(a[15], &scale) || !(eps > 0.0f) ||
        !(scale > 0.0f) || !rt_ot_lookup_slots(st, a, sp, 11, o, ds))
        return RT_OT_BAD("OT_ATTN_DEC: parse/slot error");
    int64_t di[4] = {d[0], d[1], d[2], d[3]};
    if (!rt_ot_plan(0, di, 4, ds, &po, "OT_ATTN_DEC", errcode, errbuf, errsz))
        return -1;
    void *params[] = {&o[0].p, &o[1].p, &o[2].p, &o[3].p, &o[4].p, &o[5].p, &o[6].p, &o[7].p, &o[8].p,
                      &o[9].p, &d[0],   &d[1],   &d[2],   &d[3],   &eps,    &scale,  &o[10].p};
    return rt_ot_launch(st, RT_OT_FN_ATTN_DEC, &po, params, o, 11, errcode, errbuf, errsz);
}

/* OT_MOE_ROUTE h lnw xn wr E D K eps ids wts sg ctl */
static int rt_ot_route(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    int d[3];
    float eps = 0.0f;
    RtTtsArg o[8];
    RtOtW4eSlot ds[11];
    RtOtW4ePlan po;
    static const int sp[8] = {0, 1, 2, 3, 8, 9, 10, 11};
    if (!rt_tts_ints(a + 4, 3, d) || !rt_tts_f32(a[7], &eps) || !(eps > 0.0f) ||
        !rt_ot_lookup_slots(st, a, sp, 8, o, ds))
        return RT_OT_BAD("OT_MOE_ROUTE: parse/slot error");
    int64_t di[3] = {d[0], d[1], d[2]};
    if (!rt_ot_plan(1, di, 3, ds, &po, "OT_MOE_ROUTE", errcode, errbuf, errsz))
        return -1;
    void *params[] = {&o[0].p, &o[1].p, &o[2].p, &o[3].p, &d[0],   &d[1],
                      &d[2],   &eps,    &o[4].p, &o[5].p, &o[6].p, &o[7].p};
    return rt_ot_launch(st, RT_OT_FN_ROUTE, &po, params, o, 8, errcode, errbuf, errsz);
}

/* OT_MOE_DEC_GU xn ids wgu wsgu inter I Is D K E ctl */
static int rt_ot_dec_gu(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    int d[5];
    RtTtsArg o[6];
    RtOtW4eSlot ds[11];
    RtOtW4ePlan po;
    static const int sp[6] = {0, 1, 2, 3, 4, 10};
    if (!rt_tts_ints(a + 5, 5, d) || !rt_ot_lookup_slots(st, a, sp, 6, o, ds))
        return RT_OT_BAD("OT_MOE_DEC_GU: parse/slot error");
    int64_t di[5] = {d[0], d[1], d[2], d[3], d[4]};
    if (!rt_ot_plan(2, di, 5, ds, &po, "OT_MOE_DEC_GU", errcode, errbuf, errsz))
        return -1;
    void *params[] = {&o[0].p, &o[1].p, &o[2].p, &o[3].p, &o[4].p, &d[0], &d[1], &d[2], &d[3], &d[4], &o[5].p};
    return rt_ot_launch(st, RT_OT_FN_DEC_GU, &po, params, o, 6, errcode, errbuf, errsz);
}

/* OT_MOE_DEC_DOWN inter ids wts sg wd wsd h I Is D K E ctl */
static int rt_ot_dec_down(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    int d[5];
    RtTtsArg o[8];
    RtOtW4eSlot ds[11];
    RtOtW4ePlan po;
    static const int sp[8] = {0, 1, 2, 3, 4, 5, 6, 12};
    if (!rt_tts_ints(a + 7, 5, d) || !rt_ot_lookup_slots(st, a, sp, 8, o, ds))
        return RT_OT_BAD("OT_MOE_DEC_DOWN: parse/slot error");
    int64_t di[5] = {d[0], d[1], d[2], d[3], d[4]};
    if (!rt_ot_plan(3, di, 5, ds, &po, "OT_MOE_DEC_DOWN", errcode, errbuf, errsz))
        return -1;
    void *params[] = {&o[0].p, &o[1].p, &o[2].p, &o[3].p, &o[4].p, &o[5].p, &o[6].p,
                      &d[0],   &d[1],   &d[2],   &d[3],   &d[4],   &o[7].p};
    return rt_ot_launch(st, RT_OT_FN_DEC_DOWN, &po, params, o, 8, errcode, errbuf, errsz);
}

/* OT_ROUTE_ROWS logits ld E K ids wts sg M */
static int rt_ot_route_rows(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    int d[3], M = 0;
    RtTtsArg o[4];
    RtOtW4eSlot ds[11];
    RtOtW4ePlan po;
    static const int sp[4] = {0, 4, 5, 6};
    if (!rt_tts_ints(a + 1, 3, d) || !rt_parse_int(a[7], &M) || !rt_ot_lookup_slots(st, a, sp, 4, o, ds))
        return RT_OT_BAD("OT_ROUTE_ROWS: parse/slot error");
    int64_t di[4] = {d[0], d[1], d[2], M};
    if (!rt_ot_plan(4, di, 4, ds, &po, "OT_ROUTE_ROWS", errcode, errbuf, errsz))
        return -1;
    void *params[] = {&o[0].p, &d[0], &d[1], &d[2], &o[1].p, &o[2].p, &o[3].p, &M};
    return rt_ot_launch(st, RT_OT_FN_ROUTE_ROWS, &po, params, o, 4, errcode, errbuf, errsz);
}

/* OT_MOE_GU x wgu offs pairs inter M I D E K */
static int rt_ot_moe_gu(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    int d[5];
    RtTtsArg o[5];
    RtOtW4eSlot ds[11];
    RtOtW4ePlan po;
    static const int sp[5] = {0, 1, 2, 3, 4};
    if (!rt_tts_ints(a + 5, 5, d) || !rt_ot_lookup_slots(st, a, sp, 5, o, ds))
        return RT_OT_BAD("OT_MOE_GU: parse/slot error");
    int64_t di[5] = {d[0], d[1], d[2], d[3], d[4]};
    if (!rt_ot_plan(5, di, 5, ds, &po, "OT_MOE_GU", errcode, errbuf, errsz))
        return -1;
    unsigned Iu = (unsigned)d[1], Du = (unsigned)d[2], Ku = (unsigned)d[4], tot = (unsigned)po.v[3];
    void *params[] = {&o[0].p, &o[1].p, &o[2].p, &o[3].p, &o[4].p, &Iu, &Du, &Ku, &tot};
    return rt_ot_launch(st, RT_OT_FN_GU_MMA, &po, params, o, 5, errcode, errbuf, errsz);
}

/* OT_MOE_DOWN inter wd wts offs pairs dtmp M D I E K */
static int rt_ot_moe_down(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    int d[5];
    RtTtsArg o[6];
    RtOtW4eSlot ds[11];
    RtOtW4ePlan po;
    static const int sp[6] = {0, 1, 2, 3, 4, 5};
    if (!rt_tts_ints(a + 6, 5, d) || !rt_ot_lookup_slots(st, a, sp, 6, o, ds))
        return RT_OT_BAD("OT_MOE_DOWN: parse/slot error");
    int64_t di[5] = {d[0], d[1], d[2], d[3], d[4]};
    if (!rt_ot_plan(6, di, 5, ds, &po, "OT_MOE_DOWN", errcode, errbuf, errsz))
        return -1;
    unsigned Du = (unsigned)d[1], Iu = (unsigned)d[2], tot = (unsigned)po.v[3];
    void *params[] = {&o[0].p, &o[1].p, &o[2].p, &o[3].p, &o[4].p, &o[5].p, &Du, &Iu, &tot};
    return rt_ot_launch(st, RT_OT_FN_DOWN_MMA, &po, params, o, 6, errcode, errbuf, errsz);
}

/* OT_MOE_COMBINE dtmp ids sdn sg out M D K */
static int rt_ot_combine(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    int d[3];
    RtTtsArg o[5];
    RtOtW4eSlot ds[11];
    RtOtW4ePlan po;
    static const int sp[5] = {0, 1, 2, 3, 4};
    if (!rt_tts_ints(a + 5, 3, d) || !rt_ot_lookup_slots(st, a, sp, 5, o, ds))
        return RT_OT_BAD("OT_MOE_COMBINE: parse/slot error");
    int64_t di[3] = {d[0], d[1], d[2]};
    if (!rt_ot_plan(7, di, 3, ds, &po, "OT_MOE_COMBINE", errcode, errbuf, errsz))
        return -1;
    void *params[] = {&o[0].p, &o[1].p, &o[2].p, &o[3].p, &o[4].p, &d[1], &d[2]};
    return rt_ot_launch(st, RT_OT_FN_COMBINE, &po, params, o, 5, errcode, errbuf, errsz);
}

/* OT_CP_INPUT ch past temb tv cemb cv codes p D ctl */
static int rt_ot_cp_input(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    int tv = 0, cv = 0, p = 0, D = 0;
    RtTtsArg o[6];
    RtOtW4eSlot ds[11];
    RtOtW4ePlan po;
    static const int sp[6] = {0, 1, 2, 4, 6, 9};
    if (!rt_parse_int(a[3], &tv) || !rt_parse_int(a[5], &cv) || !rt_parse_int(a[7], &p) || !rt_parse_int(a[8], &D) ||
        !rt_ot_lookup_slots(st, a, sp, 6, o, ds))
        return RT_OT_BAD("OT_CP_INPUT: parse/slot error");
    int64_t di[4] = {tv, cv, p, D};
    if (!rt_ot_plan(8, di, 4, ds, &po, "OT_CP_INPUT", errcode, errbuf, errsz))
        return -1;
    void *params[] = {&o[0].p, &o[1].p, &o[2].p, &tv, &o[3].p, &cv, &o[4].p, &p, &D, &o[5].p};
    return rt_ot_launch(st, RT_OT_FN_CP_INPUT, &po, params, o, 6, errcode, errbuf, errsz);
}

/* OT_FRAME_EMBED codes temb tv cemb cv trail ntrail max_trail pad out D hist max_frames ctl */
static int rt_ot_frame_embed(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    int tv = 0, cv = 0, mt = 0, D = 0, mf = 0;
    RtTtsArg o[9];
    RtOtW4eSlot ds[11];
    RtOtW4ePlan po;
    static const int sp[9] = {0, 1, 3, 5, 6, 8, 9, 11, 13};
    if (!rt_parse_int(a[2], &tv) || !rt_parse_int(a[4], &cv) || !rt_parse_int(a[7], &mt) || !rt_parse_int(a[10], &D) ||
        !rt_parse_int(a[12], &mf) || !rt_ot_lookup_slots(st, a, sp, 9, o, ds))
        return RT_OT_BAD("OT_FRAME_EMBED: parse/slot error");
    int64_t di[5] = {tv, cv, mt, D, mf};
    if (!rt_ot_plan(9, di, 5, ds, &po, "OT_FRAME_EMBED", errcode, errbuf, errsz))
        return -1;
    void *params[] = {&o[0].p, &o[1].p, &tv,     &o[2].p, &cv,     &o[3].p, &o[4].p,
                      &mt,     &o[5].p, &o[6].p, &D,      &o[7].p, &mf,     &o[8].p};
    return rt_ot_launch(st, RT_OT_FN_FRAME_EMBED, &po, params, o, 9, errcode, errbuf, errsz);
}

/* OT_SAMPLE logits V top_k top_p temp seed step_add cb mode rep seen sup_lo sup_hi eos codes ld_codes ctl */
static int rt_ot_sample(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    int V = 0, top_k = 0, step_add = 0, cb = 0, mode = 0, sup[3], ld_codes = 0;
    uint64_t seed64 = 0;
    float top_p = 0.0f, temp = 0.0f, rep = 0.0f;
    RtTtsArg o[4];
    RtOtW4eSlot ds[11];
    RtOtW4ePlan po;
    static const int sp[4] = {0, 10, 14, 16};
    if (!rt_parse_int(a[1], &V) || !rt_parse_int(a[2], &top_k) || !rt_tts_f32(a[3], &top_p) ||
        !rt_tts_f32(a[4], &temp) || !rt_parse_u64(a[5], &seed64) || !rt_parse_int(a[6], &step_add) ||
        !rt_parse_int(a[7], &cb) || !rt_parse_int(a[8], &mode) || !rt_tts_f32(a[9], &rep) ||
        !rt_tts_ints(a + 11, 3, sup) || !rt_parse_int(a[15], &ld_codes) || !(top_p > 0.0f) || top_p > 1.0f ||
        temp < 0.0f || !(rep > 0.0f) || !rt_ot_lookup_slots(st, a, sp, 4, o, ds))
        return RT_OT_BAD("OT_SAMPLE: parse/slot error");
    int64_t di[10] = {V, top_k, (int64_t)seed64, step_add, cb, mode, sup[0], sup[1], sup[2], ld_codes};
    if (!rt_ot_plan(10, di, 10, ds, &po, "OT_SAMPLE", errcode, errbuf, errsz))
        return -1;
    uint32_t seed = (uint32_t)seed64;
    void *params[] = {&o[0].p, &V,   &top_k,  &top_p,  &temp,   &seed,   &step_add, &cb,
                      &mode,   &rep, &o[1].p, &sup[0], &sup[1], &sup[2], &o[2].p,   &o[3].p};
    return rt_ot_launch(st, RT_OT_FN_SAMPLE, &po, params, o, 4, errcode, errbuf, errsz);
}

/* OT_C2W_EMBED codes ld_codes row_off emb nq cbs out T D */
static int rt_ot_c2w_embed(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    int ld = 0, off = 0, nq = 0, cbs = 0, T = 0, D = 0;
    RtTtsArg o[3];
    RtOtW4eSlot ds[11];
    RtOtW4ePlan po;
    static const int sp[3] = {0, 3, 6};
    if (!rt_parse_int(a[1], &ld) || !rt_parse_int(a[2], &off) || !rt_parse_int(a[4], &nq) ||
        !rt_parse_int(a[5], &cbs) || !rt_parse_int(a[7], &T) || !rt_parse_int(a[8], &D) ||
        !rt_ot_lookup_slots(st, a, sp, 3, o, ds))
        return RT_OT_BAD("OT_C2W_EMBED: parse/slot error");
    int64_t di[6] = {ld, off, nq, cbs, T, D};
    if (!rt_ot_plan(11, di, 6, ds, &po, "OT_C2W_EMBED", errcode, errbuf, errsz))
        return -1;
    void *params[] = {&o[0].p, &ld, &off, &o[1].p, &nq, &cbs, &o[2].p, &D};
    return rt_ot_launch(st, RT_OT_FN_C2W_EMBED, &po, params, o, 3, errcode, errbuf, errsz);
}

typedef int (*RtOtFn)(RtState *, char **, char *, char *, size_t);
typedef struct {
    const char *verb;
    int nargs;
    RtOtFn fn;
} RtOtVerb;
static const RtOtVerb k_rt_ot_verbs[] = {
    {"OT_ATTN_DEC", 17, rt_ot_attn_dec},    {"OT_MOE_ROUTE", 12, rt_ot_route},
    {"OT_MOE_DEC_GU", 11, rt_ot_dec_gu},    {"OT_MOE_DEC_DOWN", 13, rt_ot_dec_down},
    {"OT_ROUTE_ROWS", 8, rt_ot_route_rows}, {"OT_MOE_GU", 10, rt_ot_moe_gu},
    {"OT_MOE_DOWN", 11, rt_ot_moe_down},    {"OT_MOE_COMBINE", 8, rt_ot_combine},
    {"OT_CP_INPUT", 10, rt_ot_cp_input},    {"OT_FRAME_EMBED", 14, rt_ot_frame_embed},
    {"OT_SAMPLE", 17, rt_ot_sample},        {"OT_C2W_EMBED", 9, rt_ot_c2w_embed},
};
#endif

static int rt_cuda_omni_talker_try_dispatch(RtState *st, const char *verb, char **toks, int ntoks, char *payload,
                                            size_t psz, char *errcode, char *errbuf, size_t errsz) {
    (void)payload;
    (void)psz;
    if (strncmp(verb, "OT_", 3) != 0)
        return 0;
    char **a = toks + 3;
    int na = ntoks - 3;
    if (strcmp(verb, "OT_PREPARE") == 0) {
        if (na != 0)
            return rt_tts_err(errcode, "ERR_PARSE", errbuf, errsz, "OT_PREPARE takes no args");
        return rt_ot_ensure_module(st, errcode, errbuf, errsz) ? 1 : -1;
    }
#ifndef ALIEN_ML_HAVE_W4E_LEAVES
    (void)st;
    (void)a;
    (void)na;
    return rt_tts_err(errcode, "ERR_NO_CUDA", errbuf, errsz, "%s requires generated PTX and ALIEN_ML_HAVE_W4E_LEAVES",
                      verb);
#else
    for (size_t i = 0; i < sizeof(k_rt_ot_verbs) / sizeof(k_rt_ot_verbs[0]); ++i) {
        const RtOtVerb *v = &k_rt_ot_verbs[i];
        if (strcmp(verb, v->verb) != 0)
            continue;
        if (na != v->nargs)
            return rt_tts_err(errcode, "ERR_PARSE", errbuf, errsz, "%s: wrong argument count %d", verb, na);
        if (!rt_ot_ensure_module(st, errcode, errbuf, errsz))
            return -1;
        return v->fn(st, a, errcode, errbuf, errsz);
    }
    return 0;
#endif
}

#undef RT_OT_BAD

#endif /* ALIEN_ML_RT_CUDA_OMNI_TALKER_H */
