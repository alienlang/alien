#ifndef ALIEN_ML_RT_CUDA_OMNI_TALKER_H
#define ALIEN_ML_RT_CUDA_OMNI_TALKER_H

/* -------------------------------------------------------------------------
 * Qwen3-Omni Talker kernels (spoken-reply path, Wave C8B)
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
 * Shape/aliasing/grid planning lives in ext/ml/kernels/rt_w4e_cuda_ops_leaves.aln (w4e_as_ot_plan_op); 13-verb OT_*
 * classification, argument/param binding schemas and IEEE-754 float range validation live in
 * ext/ml/kernels/rt_c8b_audio_omni_leaves.aln (c8b_ot_*).
 *
 * Pure-Alien PTX overlay (rt_cuda_omni_talker_ptx.h) is emitted at build time by
 * ext/ml/kernels/emit_ml_ptx.aln from ext/ml/kernels/emit_omni_talker.aln
 * (PTX 7.0, sm_80+; 0 .local, 0 spills, 0 bytes stack frame on sm_80/sm_89/sm_90a/sm_100a/sm_103a).
 * ------------------------------------------------------------------------- */

#include "rt_common.h"
#include <math.h>
#include <stdarg.h>
#include <stddef.h>

#if defined(ALIEN_ML_HAVE_GENERATED_PTX) && (!defined(ALIEN_ML_HAVE_W4E_LEAVES) || !defined(ALIEN_ML_HAVE_C8B_LEAVES))
#error "rt_cuda_omni_talker.h: ALIEN_ML_HAVE_GENERATED_PTX requires -DALIEN_ML_HAVE_W4E_LEAVES and -DALIEN_ML_HAVE_C8B_LEAVES"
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
    "ot_moe_down_mma", "ot_moe_combine", "ot_cp_input",   "ot_frame_embed",  "ot_sample",     "ot_c2w_embed"
};

typedef struct {
    CUcontext owner_ctx;
    CUmodule mod;
    CUfunction fn[RT_OT_FN_COUNT];
} RtOtState;

static void rt_ot_shutdown(RtState *st) {
    RtOtState *ot = st ? (RtOtState *)st->ot_state : NULL;
    if (!ot) return;
    if (ot->mod && st->is_cuda && st->cu.loaded && !st->poisoned && !st->cu.is_capturing && !st->cu.capture_stuck &&
        st->cu.cuModuleUnload)
        (void)st->cu.cuModuleUnload(ot->mod);
    else if (ot->mod && (st->cu.is_capturing || st->cu.capture_stuck))
        (void)rt_cublas_defer_stuck_handle((void *)ot->mod);
    free(ot);
    st->ot_state = NULL;
}

#define RT_OT_BAD(...) rt_tts_err(errcode, "ERR_INVALID_ARG", errbuf, errsz, __VA_ARGS__)

#if defined(ALIEN_ML_HAVE_W4E_LEAVES) && defined(ALIEN_ML_HAVE_C8B_LEAVES)
static bool rt_ot_ensure_module(RtState *st, char *errcode, char *errbuf, size_t errsz) {
    if (!st->is_cuda || !st->cu.loaded || st->cu.is_mock) {
        rt_tts_err(errcode, "ERR_NO_CUDA", errbuf, errsz, "OT kernels require a physical CUDA backend");
        return false;
    }
    RtOtState *ot = (RtOtState *)st->ot_state;
    if (ot && ot->mod && ot->owner_ctx == st->cu.ctx) return true;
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
    if (ot->mod && st->cu.cuModuleUnload && !st->poisoned) (void)st->cu.cuModuleUnload(ot->mod);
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
            rt_tts_err(errcode, "ERR_CUDA", errbuf, errsz, "cuModuleGetFunction(%s) failed: %d",
                       k_rt_ot_names[i], (int)r);
            return false;
        }
    }
    ot->owner_ctx = st->cu.ctx;
    return true;
#endif
}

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

/* Pinned 64-byte verb descriptor matching C8bOtVerbSpec in rt_c8b_audio_omni_leaves.aln. */
typedef struct {
    uint8_t op, fn_id, n_slots, n_ints, u64_tok, u64_di, n_f32, f_mode, n_params, nd_plan;
    uint8_t slot_tok[11], int_tok[9], int_di[9], f32_tok[3], p_code[17], pad[5];
} C8bOtVerbSpecDesc;

_Static_assert(sizeof(RtOtW4eSlot) == 40u && offsetof(RtOtW4eSlot, dtype) == 32u && offsetof(RtOtW4eSlot, flags) == 36u,
               "OT W4eCSlot ABI pin");
_Static_assert(sizeof(RtOtW4eReq) == 96u && offsetof(RtOtW4eReq, d) == 16u, "OT CudaOpReq ABI pin");
_Static_assert(sizeof(RtOtW4ePlan) == 64u, "OT CudaOpPlan ABI pin");
_Static_assert(sizeof(C8bOtVerbSpecDesc) == 64u && offsetof(C8bOtVerbSpecDesc, slot_tok) == 10u &&
                   offsetof(C8bOtVerbSpecDesc, int_tok) == 21u && offsetof(C8bOtVerbSpecDesc, int_di) == 30u &&
                   offsetof(C8bOtVerbSpecDesc, f32_tok) == 39u && offsetof(C8bOtVerbSpecDesc, p_code) == 42u,
               "C8bOtVerbSpecDesc must match C8bOtVerbSpec");

/* Kernel ordinals: c8b_ot_classify_verb emits fn_id == op for all 12 device verbs. */
_Static_assert(RT_OT_FN_ATTN_DEC == 0 && RT_OT_FN_ROUTE == 1 && RT_OT_FN_DEC_GU == 2 && RT_OT_FN_DEC_DOWN == 3 &&
                   RT_OT_FN_ROUTE_ROWS == 4 && RT_OT_FN_GU_MMA == 5 && RT_OT_FN_DOWN_MMA == 6 &&
                   RT_OT_FN_COMBINE == 7 && RT_OT_FN_CP_INPUT == 8 && RT_OT_FN_FRAME_EMBED == 9 &&
                   RT_OT_FN_SAMPLE == 10 && RT_OT_FN_C2W_EMBED == 11 && RT_OT_FN_COUNT == 12,
               "RT_OT_FN_* order must match rt_c8b_audio_omni_leaves.aln");

extern int64_t w4e_as_ot_plan_op(const uint8_t *req, int64_t rlen, const uint8_t *slots, int64_t slen, uint8_t *out,
                                 int64_t olen);
extern int64_t c8b_ot_check_floats(int64_t f_mode, int64_t f0_bits, int64_t f1_bits, int64_t f2_bits);
extern int64_t c8b_ot_classify_verb(const uint8_t *verb, int64_t vlen, int64_t na, uint8_t *out_spec, int64_t splen);

static bool rt_ot_lookup_slots(RtState *st, char **a, const uint8_t *pos, int n, RtTtsArg *ops, RtOtW4eSlot *ds) {
    memset(ds, 0, 11u * sizeof(*ds));
    for (int i = 0; i < n; ++i) {
        uint64_t h = 0;
        memset(&ops[i], 0, sizeof(ops[i]));
        if (!rt_parse_u64(a[pos[i]], &h)) return false;
        ops[i].h = h;
        if (h == 0) continue;
        RtSlot *s = rt_lookup_handle(st, h);
        if (!s) return false;
        ops[i].s = s;
        ops[i].p = s->dev_ptr;
        ds[i] = (RtOtW4eSlot){(uint64_t)s->dev_ptr,     s->numel,           (uint64_t)s->nbytes,
                              (uint64_t)s->alloc_bytes, (uint32_t)s->dtype, 1u | (s->is_cuda ? 2u : 0u)};
    }
    return true;
}

static int rt_ot_launch(RtState *st, int fn, const RtOtW4ePlan *po, void **params, const RtTtsArg *ops, int nops,
                        char *errcode, char *errbuf, size_t errsz) {
    uint64_t hs[16];
    if (nops > 16) return rt_tts_err(errcode, "ERR_INTERNAL", errbuf, errsz, "too many captured operands");
    for (int i = 0; i < nops; ++i) hs[i] = ops[i].h;
    unsigned gx = (unsigned)po->v[0], gy = (unsigned)po->v[1], bx = (unsigned)po->v[2];
    if (gx == 0 || po->v[0] > 0x7fffffffu || gy == 0 || po->v[1] > 65535u)
        return RT_OT_BAD("%s: empty or oversized grid", k_rt_ot_names[fn]);
    if (nops > 0 && !rt_cuda_flash_capture_slots(st, hs, nops, errcode, errbuf, errsz)) return -1;
    RtOtState *ot = (RtOtState *)st->ot_state;
    CUresult r = st->cu.cuLaunchKernel(ot->fn[fn], gx, gy, 1u, bx, 1u, 1u, 0u, st->cu.stream, params, NULL);
    if (r != CUDA_SUCCESS)
        return rt_tts_err(errcode, "ERR_CUDA", errbuf, errsz, "omni talker %s launch failed: %d",
                          k_rt_ot_names[fn], (int)r);
    st->cuda_launches++;
    return 1;
}

/* Executes any of the 12 OT_* device verbs driven by Alien-S C8bOtVerbSpecDesc. */
static int rt_ot_exec_verb(RtState *st, const C8bOtVerbSpecDesc *sp, char **a, const char *verb,
                           char *errcode, char *errbuf, size_t errsz) {
    RtTtsArg o[11];
    RtOtW4eSlot ds[11];
    RtOtW4eReq req = {sp->op, 0, {0}};
    RtOtW4ePlan po = {{0}};
    int iv[9] = {0};
    unsigned uv[9] = {0};
    uint64_t u64 = 0;
    float fv[3] = {0.0f, 0.0f, 0.0f};
    uint32_t fb[3] = {0u, 0u, 0u};
    for (int i = 0; i < sp->n_ints; ++i) {
        if (!rt_parse_int(a[sp->int_tok[i]], &iv[i])) return RT_OT_BAD("%s: parse/slot error", verb);
        uv[i] = (unsigned)iv[i];
        req.d[sp->int_di[i]] = iv[i];
    }
    if (sp->u64_tok != 0xFFu) {
        if (!rt_parse_u64(a[sp->u64_tok], &u64)) return RT_OT_BAD("%s: parse/slot error", verb);
        req.d[sp->u64_di] = (int64_t)u64;
    }
    for (int i = 0; i < sp->n_f32; ++i) {
        if (!rt_tts_f32(a[sp->f32_tok[i]], &fv[i])) return RT_OT_BAD("%s: parse/slot error", verb);
        memcpy(&fb[i], &fv[i], 4);
    }
    if (c8b_ot_check_floats(sp->f_mode, (int64_t)fb[0], (int64_t)fb[1], (int64_t)fb[2]) == 0 ||
        !rt_ot_lookup_slots(st, a, sp->slot_tok, sp->n_slots, o, ds))
        return RT_OT_BAD("%s: parse/slot error", verb);
    if (w4e_as_ot_plan_op((const uint8_t *)&req, (int64_t)sizeof(req), (const uint8_t *)ds, 11 * (int64_t)sizeof(*ds),
                          (uint8_t *)&po, (int64_t)sizeof(po)) != 0)
        return RT_OT_BAD("%s: invalid dims, slot dtype/size, or output aliasing", verb);
    uint32_t seed = (uint32_t)u64;
    unsigned tot = (unsigned)po.v[3];
    void *params[17];
    for (int i = 0; i < sp->n_params; ++i) {
        uint8_t c = sp->p_code[i];
        if (c < 11u) params[i] = &o[c].p;
        else if (c >= 20u && c < 29u) params[i] = &iv[c - 20u];
        else if (c >= 30u && c < 39u) params[i] = &uv[c - 30u];
        else if (c == 40u) params[i] = &seed;
        else if (c == 41u) params[i] = &tot;
        else params[i] = &fv[c - 42u];
    }
    return rt_ot_launch(st, sp->fn_id, &po, params, o, sp->n_slots, errcode, errbuf, errsz);
}
#endif

static int rt_cuda_omni_talker_try_dispatch(RtState *st, const char *verb, char **toks, int ntoks, char *payload,
                                            size_t psz, char *errcode, char *errbuf, size_t errsz) {
    (void)payload;
    (void)psz;
    if (strncmp(verb, "OT_", 3) != 0) return 0;
#if !defined(ALIEN_ML_HAVE_W4E_LEAVES) || !defined(ALIEN_ML_HAVE_C8B_LEAVES)
    (void)st;
    (void)toks;
    (void)ntoks;
    return rt_tts_err(errcode, "ERR_NO_CUDA", errbuf, errsz,
                      "%s requires generated PTX, ALIEN_ML_HAVE_W4E_LEAVES and ALIEN_ML_HAVE_C8B_LEAVES", verb);
#else
    char **a = toks + 3;
    int na = ntoks - 3;
    C8bOtVerbSpecDesc sp = {0};
    int64_t vid = c8b_ot_classify_verb((const uint8_t *)verb, (int64_t)strnlen(verb, 16u), na, (uint8_t *)&sp, (int64_t)sizeof(sp));
    if (vid == 0) return 0;
    if (vid < 0) return rt_tts_err(errcode, "ERR_PARSE", errbuf, errsz, "%s: wrong argument count %d", verb, na);
    if (!rt_ot_ensure_module(st, errcode, errbuf, errsz)) return -1;
    if (vid == 100) return 1;
    return rt_ot_exec_verb(st, &sp, a, verb, errcode, errbuf, errsz);
#endif
}

#undef RT_OT_BAD

#endif /* ALIEN_ML_RT_CUDA_OMNI_TALKER_H */
