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

#include <math.h>
#include <stdarg.h>
#include "rt_common.h"

/* Pure-Alien PTX emitted into build-time overlay rt_cuda_omni_talker_ptx.h
 * by ext/ml/kernels/emit_ml_ptx.aln (source: ext/ml/kernels/emit_omni_talker.aln). */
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
    "ot_attn_dec", "ot_moe_route", "ot_moe_dec_gu", "ot_moe_dec_down", "ot_route_rows", "ot_moe_gu_mma",
    "ot_moe_down_mma", "ot_moe_combine", "ot_cp_input", "ot_frame_embed", "ot_sample", "ot_c2w_embed"
};

typedef struct {
    CUcontext owner_ctx;
    CUmodule mod;
    CUfunction fn[RT_OT_FN_COUNT];
} RtOtState;

static void rt_ot_shutdown(RtState *st) {
    RtOtState *ot = st ? (RtOtState *)st->ot_state : NULL;
    if (!ot) return;
    if (ot->mod && st->is_cuda && st->cu.loaded && !st->poisoned &&
        !st->cu.is_capturing && !st->cu.capture_stuck && st->cu.cuModuleUnload) {
        (void)st->cu.cuModuleUnload(ot->mod);
    } else if (ot->mod && (st->cu.is_capturing || st->cu.capture_stuck)) {
        (void)rt_cublas_defer_stuck_handle((void *)ot->mod);
    }
    free(ot);
    st->ot_state = NULL;
}

#define RT_OT_BAD(...) rt_tts_err(errcode, "ERR_INVALID_ARG", errbuf, errsz, __VA_ARGS__)
#define RT_OT_MAXC 4096
#define RT_OT_MAXD 4096
#define RT_OT_MAXI 8192
#define RT_OT_MAXK 8

static bool rt_ot_ensure_module(RtState *st, char *errcode, char *errbuf, size_t errsz) {
    if (!st->is_cuda || !st->cu.loaded || st->cu.is_mock) {
        rt_tts_err(errcode, "ERR_NO_CUDA", errbuf, errsz, "OT kernels require a physical CUDA backend");
        return false;
    }
    RtOtState *ot = (RtOtState *)st->ot_state;
    if (ot && ot->mod && ot->owner_ctx == st->cu.ctx) return true;
    if (st->cu.is_capturing) {
        rt_tts_err(errcode, "ERR_CAPTURE", errbuf, errsz, "call OT_PREPARE before CUDA Graph capture");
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
        rt_tts_err(errcode, "ERR_CUDA", errbuf, errsz, "cuModuleLoadDataEx(omni talker) failed: %d", (int)r);
        return false;
    }
    for (int i = 0; i < RT_OT_FN_COUNT; ++i) {
        r = st->cu.cuModuleGetFunction(&ot->fn[i], ot->mod, k_rt_ot_names[i]);
        if (r != CUDA_SUCCESS || !ot->fn[i]) {
            st->cu.cuModuleUnload(ot->mod);
            memset(ot, 0, sizeof(*ot));
            rt_tts_err(errcode, "ERR_CUDA", errbuf, errsz, "cuModuleGetFunction(%s) failed: %d", k_rt_ot_names[i], (int)r);
            return false;
        }
    }
    ot->owner_ctx = st->cu.ctx;
    return true;
#endif
}

static int rt_ot_launch(RtState *st, int fn, unsigned gx, unsigned gy, unsigned bx, void **params,
                        const RtTtsArg *const *ops, int nops, char *errcode, char *errbuf, size_t errsz) {
    uint64_t hs[16];
    if (nops > 16) return rt_tts_err(errcode, "ERR_INTERNAL", errbuf, errsz, "too many captured operands");
    for (int i = 0; i < nops; ++i) hs[i] = ops[i]->h;
    if (gx == 0 || gx > 0x7fffffffu || gy == 0 || gy > 65535u) return RT_OT_BAD("%s: empty or oversized grid", k_rt_ot_names[fn]);
    if (nops > 0 && !rt_cuda_flash_capture_slots(st, hs, nops, errcode, errbuf, errsz)) return -1;
    RtOtState *ot = (RtOtState *)st->ot_state;
    CUresult r = st->cu.cuLaunchKernel(ot->fn[fn], gx, gy, 1u, bx, 1u, 1u, 0u, st->cu.stream, params, NULL);
    if (r != CUDA_SUCCESS)
        return rt_tts_err(errcode, "ERR_CUDA", errbuf, errsz, "omni talker kernel %s launch failed: %d", k_rt_ot_names[fn], (int)r);
    st->cuda_launches++;
    return 1;
}

/* True when output o overlaps any of the n inputs. */
static bool rt_ot_aliases(const RtTtsArg *o, const RtTtsArg *const *ins, int n) {
    for (int i = 0; i < n; ++i)
        if (rt_tts_overlap(o, ins[i])) return true;
    return false;
}

/* OT_ATTN_DEC qkv kc vc out qnw knw cos sin pos delta NH NKV max_slots rope_max eps scale ctl */
static int rt_ot_attn_dec(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    int d[4];
    float eps = 0.0f, scale = 0.0f;
    if (!rt_tts_ints(a + 10, 4, d) || !rt_tts_f32(a[14], &eps) || !rt_tts_f32(a[15], &scale))
        return RT_OT_BAD("OT_ATTN_DEC: integer/float parse error");
    int NH = d[0], NKV = d[1], max_slots = d[2], rope_max = d[3];
    if (NKV < 1 || NKV > 64 || NH < NKV || NH > 256 || NH % NKV != 0 || NH / NKV > 32 || max_slots < 16 ||
        max_slots > RT_OT_MAXC || max_slots % 16 != 0 || rope_max < 1 || rope_max > 1 << 20 || !(eps > 0.0f) || !(scale > 0.0f))
        return RT_OT_BAD("OT_ATTN_DEC: need NKV|NH, NH/NKV<=32, 16<=max_slots<=4096 (multiple of 16), rope_max>=1, eps/scale>0");
    int64_t nq, ncache, nout, ntab;
    if (!rt_tts_mad((int64_t)NH + 2 * NKV, 128, 0, &nq) || !rt_tts_mad((int64_t)max_slots * NKV, 128, 0, &ncache) ||
        !rt_tts_mad(NH, 128, 0, &nout) || !rt_tts_mad(rope_max, 64, 0, &ntab))
        return RT_OT_BAD("OT_ATTN_DEC: size overflow");
    RtTtsArg qkv, kc, vc, out, qn, kn, cs, sn, pos, dl, ctl;
    if (!rt_tts_slot(st, a[0], DT_BF16, false, nq, &qkv) || !rt_tts_slot(st, a[1], DT_BF16, false, ncache, &kc) ||
        !rt_tts_slot(st, a[2], DT_BF16, false, ncache, &vc) || !rt_tts_slot(st, a[3], DT_BF16, false, nout, &out) ||
        !rt_tts_slot(st, a[4], DT_BF16, false, 128, &qn) || !rt_tts_slot(st, a[5], DT_BF16, false, 128, &kn) ||
        !rt_tts_slot(st, a[6], DT_BF16, false, ntab, &cs) || !rt_tts_slot(st, a[7], DT_BF16, false, ntab, &sn) ||
        !rt_tts_slot(st, a[8], DT_I32, false, 1, &pos) || !rt_tts_slot(st, a[9], DT_I32, false, 1, &dl) ||
        !rt_tts_slot(st, a[16], DT_I32, true, 3, &ctl))
        return RT_OT_BAD("OT_ATTN_DEC: slot dtype/size mismatch");
    const RtTtsArg *ins[] = {&qkv, &qn, &kn, &cs, &sn, &pos, &dl, &ctl};
    if (rt_tts_overlap(&kc, &vc) || rt_tts_overlap(&kc, &out) || rt_tts_overlap(&vc, &out) || rt_ot_aliases(&kc, ins, 8) ||
        rt_ot_aliases(&vc, ins, 8) || rt_ot_aliases(&out, ins, 8))
        return RT_OT_BAD("OT_ATTN_DEC: outputs alias each other or an input");
    void *params[] = {&qkv.p, &kc.p, &vc.p, &out.p, &qn.p, &kn.p, &cs.p, &sn.p, &pos.p, &dl.p,
                      &NH, &NKV, &max_slots, &rope_max, &eps, &scale, &ctl.p};
    const RtTtsArg *ops[] = {&qkv, &kc, &vc, &out, &qn, &kn, &cs, &sn, &pos, &dl, &ctl};
    return rt_ot_launch(st, RT_OT_FN_ATTN_DEC, (unsigned)NH, 1u, 256u, params, ops, 11, errcode, errbuf, errsz);
}

/* OT_MOE_ROUTE h lnw xn wr E D K eps ids wts sg ctl */
static int rt_ot_route(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    int d[3];
    float eps = 0.0f;
    if (!rt_tts_ints(a + 4, 3, d) || !rt_tts_f32(a[7], &eps)) return RT_OT_BAD("OT_MOE_ROUTE: integer/float parse error");
    int E = d[0], D = d[1], K = d[2];
    if (E < 2 || E > 128 || D < 8 || D > RT_OT_MAXD || D % 8 != 0 || K < 1 || K > RT_OT_MAXK || K > E || !(eps > 0.0f))
        return RT_OT_BAD("OT_MOE_ROUTE: need 2<=E<=128, 8<=D<=4096 (D%%8==0), 1<=K<=min(8,E), eps>0");
    int64_t nw;
    if (!rt_tts_mad((int64_t)E + 1, D, 0, &nw)) return RT_OT_BAD("OT_MOE_ROUTE: size overflow");
    RtTtsArg h, lnw, xn, wr, ids, wts, sg, ctl;
    if (!rt_tts_slot(st, a[0], DT_BF16, false, D, &h) || !rt_tts_slot(st, a[1], DT_BF16, false, D, &lnw) ||
        !rt_tts_slot(st, a[2], DT_BF16, false, D, &xn) || !rt_tts_slot(st, a[3], DT_BF16, false, nw, &wr) ||
        !rt_tts_slot(st, a[8], DT_I32, false, K, &ids) || !rt_tts_slot(st, a[9], DT_F32, false, K, &wts) ||
        !rt_tts_slot(st, a[10], DT_F32, false, 1, &sg) || !rt_tts_slot(st, a[11], DT_I32, true, 3, &ctl))
        return RT_OT_BAD("OT_MOE_ROUTE: slot dtype/size mismatch");
    const RtTtsArg *ins[] = {&h, &lnw, &wr, &ctl};
    if (rt_ot_aliases(&xn, ins, 4) || rt_ot_aliases(&ids, ins, 4) || rt_ot_aliases(&wts, ins, 4) || rt_ot_aliases(&sg, ins, 4) ||
        rt_tts_overlap(&xn, &ids) || rt_tts_overlap(&xn, &wts) || rt_tts_overlap(&xn, &sg) || rt_tts_overlap(&ids, &wts) ||
        rt_tts_overlap(&ids, &sg) || rt_tts_overlap(&wts, &sg))
        return RT_OT_BAD("OT_MOE_ROUTE: outputs alias each other or an input");
    void *params[] = {&h.p, &lnw.p, &xn.p, &wr.p, &E, &D, &K, &eps, &ids.p, &wts.p, &sg.p, &ctl.p};
    const RtTtsArg *ops[] = {&h, &lnw, &xn, &wr, &ids, &wts, &sg, &ctl};
    return rt_ot_launch(st, RT_OT_FN_ROUTE, 1u, 1u, 1024u, params, ops, 8, errcode, errbuf, errsz);
}

/* Shared shape checks of the B = 1 expert verbs: I, Is, D multiples of 8, K*I + Is <= RT_OT_MAXI. */
static bool rt_ot_expert_dims(int I, int Is, int D, int K, int E) {
    return I >= 8 && I % 8 == 0 && Is >= 8 && Is % 8 == 0 && D >= 8 && D % 8 == 0 && D <= RT_OT_MAXD && K >= 1 &&
           K <= RT_OT_MAXK && E >= K && E <= 4096 && (int64_t)K * I + Is <= RT_OT_MAXI;
}

/* OT_MOE_DEC_GU xn ids wgu wsgu inter I Is D K E ctl */
static int rt_ot_dec_gu(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    int d[5];
    if (!rt_tts_ints(a + 5, 5, d)) return RT_OT_BAD("OT_MOE_DEC_GU: integer parse error");
    int I = d[0], Is = d[1], D = d[2], K = d[3], E = d[4];
    if (!rt_ot_expert_dims(I, Is, D, K, E)) return RT_OT_BAD("OT_MOE_DEC_GU: need I/Is/D %% 8 == 0, D<=4096, K<=8<=..., K*I+Is<=8192");
    int64_t nb, ns;
    if (!rt_tts_mad((int64_t)E * 2 * I, D, 0, &nb) || !rt_tts_mad(2LL * Is, D, 0, &ns)) return RT_OT_BAD("OT_MOE_DEC_GU: size overflow");
    RtTtsArg xn, ids, wgu, wsgu, inter, ctl;
    if (!rt_tts_slot(st, a[0], DT_BF16, false, D, &xn) || !rt_tts_slot(st, a[1], DT_I32, false, K, &ids) ||
        !rt_tts_slot(st, a[2], DT_BF16, false, nb, &wgu) || !rt_tts_slot(st, a[3], DT_BF16, false, ns, &wsgu) ||
        !rt_tts_slot(st, a[4], DT_BF16, false, (int64_t)K * I + Is, &inter) || !rt_tts_slot(st, a[10], DT_I32, true, 3, &ctl))
        return RT_OT_BAD("OT_MOE_DEC_GU: slot dtype/size mismatch");
    const RtTtsArg *ins[] = {&xn, &ids, &wgu, &wsgu, &ctl};
    if (rt_ot_aliases(&inter, ins, 5)) return RT_OT_BAD("OT_MOE_DEC_GU: output aliases an input");
    void *params[] = {&xn.p, &ids.p, &wgu.p, &wsgu.p, &inter.p, &I, &Is, &D, &K, &E, &ctl.p};
    const RtTtsArg *ops[] = {&xn, &ids, &wgu, &wsgu, &inter, &ctl};
    return rt_ot_launch(st, RT_OT_FN_DEC_GU, rt_tts_blocks((uint64_t)K * I + Is, 4u), 1u, 128u, params, ops, 6,
                        errcode, errbuf, errsz);
}

/* OT_MOE_DEC_DOWN inter ids wts sg wd wsd h I Is D K E ctl */
static int rt_ot_dec_down(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    int d[5];
    if (!rt_tts_ints(a + 7, 5, d)) return RT_OT_BAD("OT_MOE_DEC_DOWN: integer parse error");
    int I = d[0], Is = d[1], D = d[2], K = d[3], E = d[4];
    if (!rt_ot_expert_dims(I, Is, D, K, E)) return RT_OT_BAD("OT_MOE_DEC_DOWN: need I/Is/D %% 8 == 0, D<=4096, K<=8, K*I+Is<=8192");
    int64_t nb, ns;
    if (!rt_tts_mad((int64_t)E * D, I, 0, &nb) || !rt_tts_mad(D, Is, 0, &ns)) return RT_OT_BAD("OT_MOE_DEC_DOWN: size overflow");
    RtTtsArg inter, ids, wts, sg, wd, wsd, h, ctl;
    if (!rt_tts_slot(st, a[0], DT_BF16, false, (int64_t)K * I + Is, &inter) || !rt_tts_slot(st, a[1], DT_I32, false, K, &ids) ||
        !rt_tts_slot(st, a[2], DT_F32, false, K, &wts) || !rt_tts_slot(st, a[3], DT_F32, false, 1, &sg) ||
        !rt_tts_slot(st, a[4], DT_BF16, false, nb, &wd) || !rt_tts_slot(st, a[5], DT_BF16, false, ns, &wsd) ||
        !rt_tts_slot(st, a[6], DT_BF16, false, D, &h) || !rt_tts_slot(st, a[12], DT_I32, true, 3, &ctl))
        return RT_OT_BAD("OT_MOE_DEC_DOWN: slot dtype/size mismatch");
    const RtTtsArg *ins[] = {&inter, &ids, &wts, &sg, &wd, &wsd, &ctl};
    if (rt_ot_aliases(&h, ins, 7)) return RT_OT_BAD("OT_MOE_DEC_DOWN: residual output aliases an input");
    void *params[] = {&inter.p, &ids.p, &wts.p, &sg.p, &wd.p, &wsd.p, &h.p, &I, &Is, &D, &K, &E, &ctl.p};
    const RtTtsArg *ops[] = {&inter, &ids, &wts, &sg, &wd, &wsd, &h, &ctl};
    return rt_ot_launch(st, RT_OT_FN_DEC_DOWN, rt_tts_blocks((uint64_t)D, 4u), 1u, 128u, params, ops, 8, errcode, errbuf, errsz);
}

/* OT_ROUTE_ROWS logits ld E K ids wts sg M */
static int rt_ot_route_rows(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    int d[3], M = 0;
    if (!rt_tts_ints(a + 1, 3, d) || !rt_parse_int(a[7], &M)) return RT_OT_BAD("OT_ROUTE_ROWS: integer parse error");
    int ld = d[0], E = d[1], K = d[2];
    if (E < 2 || E > 128 || ld <= E || K < 1 || K > RT_OT_MAXK || K > E || M < 1 || M > (1 << 24))
        return RT_OT_BAD("OT_ROUTE_ROWS: need 2<=E<=128, ld>E, 1<=K<=min(8,E), 1<=M<=2^24");
    int64_t nl, nk;
    if (!rt_tts_mad((int64_t)M - 1, ld, (int64_t)E + 1, &nl) || !rt_tts_mad(M, K, 0, &nk)) return RT_OT_BAD("OT_ROUTE_ROWS: size overflow");
    RtTtsArg lg, ids, wts, sg;
    if (!rt_tts_slot(st, a[0], DT_BF16, false, nl, &lg) || !rt_tts_slot(st, a[4], DT_I32, false, nk, &ids) ||
        !rt_tts_slot(st, a[5], DT_F32, false, nk, &wts) || !rt_tts_slot(st, a[6], DT_F32, false, M, &sg))
        return RT_OT_BAD("OT_ROUTE_ROWS: slot dtype/size mismatch");
    if (rt_tts_overlap(&ids, &lg) || rt_tts_overlap(&wts, &lg) || rt_tts_overlap(&sg, &lg) || rt_tts_overlap(&ids, &wts) ||
        rt_tts_overlap(&ids, &sg) || rt_tts_overlap(&wts, &sg))
        return RT_OT_BAD("OT_ROUTE_ROWS: outputs alias each other or the logits");
    void *params[] = {&lg.p, &ld, &E, &K, &ids.p, &wts.p, &sg.p, &M};
    const RtTtsArg *ops[] = {&lg, &ids, &wts, &sg};
    return rt_ot_launch(st, RT_OT_FN_ROUTE_ROWS, rt_tts_blocks((uint64_t)M, 4u), 1u, 128u, params, ops, 4, errcode, errbuf, errsz);
}

/* OT_MOE_GU x wgu offs pairs inter M I D E K */
static int rt_ot_moe_gu(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    int d[5];
    if (!rt_tts_ints(a + 5, 5, d)) return RT_OT_BAD("OT_MOE_GU: integer parse error");
    int M = d[0], I = d[1], D = d[2], E = d[3], K = d[4];
    if (M < 1 || M > (1 << 20) || I < 32 || I % 32 != 0 || D < 128 || D % 128 != 0 || D > 65536 || E < 1 || E > 65535 ||
        K < 1 || K > RT_OT_MAXK)
        return RT_OT_BAD("OT_MOE_GU: need M<=2^20, I%%32==0, D%%128==0 (<=65536), 1<=E<=65535, 1<=K<=8");
    int64_t nx, nb, np, ni;
    if (!rt_tts_mad(M, D, 0, &nx) || !rt_tts_mad((int64_t)E * 2 * I, D, 0, &nb) || !rt_tts_mad(M, K, 0, &np) ||
        !rt_tts_mad(np, I, 0, &ni))
        return RT_OT_BAD("OT_MOE_GU: size overflow");
    RtTtsArg x, wgu, offs, pairs, inter;
    if (!rt_tts_slot(st, a[0], DT_BF16, false, nx, &x) || !rt_tts_slot(st, a[1], DT_BF16, false, nb, &wgu) ||
        !rt_tts_slot(st, a[2], DT_U32, false, (int64_t)E + 1, &offs) || !rt_tts_slot(st, a[3], DT_U32, false, np, &pairs) ||
        !rt_tts_slot(st, a[4], DT_BF16, false, ni, &inter))
        return RT_OT_BAD("OT_MOE_GU: slot dtype/size mismatch");
    const RtTtsArg *ins[] = {&x, &wgu, &offs, &pairs};
    if (rt_ot_aliases(&inter, ins, 4)) return RT_OT_BAD("OT_MOE_GU: output aliases an input");
    unsigned Iu = (unsigned)I, Du = (unsigned)D, Ku = (unsigned)K, tot = (unsigned)np;
    void *params[] = {&x.p, &wgu.p, &offs.p, &pairs.p, &inter.p, &Iu, &Du, &Ku, &tot};
    const RtTtsArg *ops[] = {&x, &wgu, &offs, &pairs, &inter};
    return rt_ot_launch(st, RT_OT_FN_GU_MMA, (unsigned)(I / 32), (unsigned)E, 128u, params, ops, 5, errcode, errbuf, errsz);
}

/* OT_MOE_DOWN inter wd wts offs pairs dtmp M D I E K */
static int rt_ot_moe_down(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    int d[5];
    if (!rt_tts_ints(a + 6, 5, d)) return RT_OT_BAD("OT_MOE_DOWN: integer parse error");
    int M = d[0], D = d[1], I = d[2], E = d[3], K = d[4];
    if (M < 1 || M > (1 << 20) || D < 64 || D % 64 != 0 || D > 65536 || I < 128 || I % 128 != 0 || E < 1 || E > 65535 ||
        K < 1 || K > RT_OT_MAXK)
        return RT_OT_BAD("OT_MOE_DOWN: need M<=2^20, D%%64==0 (<=65536), I%%128==0, 1<=E<=65535, 1<=K<=8");
    int64_t np, ni, nb, nd;
    if (!rt_tts_mad(M, K, 0, &np) || !rt_tts_mad(np, I, 0, &ni) || !rt_tts_mad((int64_t)E * D, I, 0, &nb) ||
        !rt_tts_mad(np, D, 0, &nd))
        return RT_OT_BAD("OT_MOE_DOWN: size overflow");
    RtTtsArg inter, wd, wts, offs, pairs, dtmp;
    if (!rt_tts_slot(st, a[0], DT_BF16, false, ni, &inter) || !rt_tts_slot(st, a[1], DT_BF16, false, nb, &wd) ||
        !rt_tts_slot(st, a[2], DT_F32, false, np, &wts) || !rt_tts_slot(st, a[3], DT_U32, false, (int64_t)E + 1, &offs) ||
        !rt_tts_slot(st, a[4], DT_U32, false, np, &pairs) || !rt_tts_slot(st, a[5], DT_F32, false, nd, &dtmp))
        return RT_OT_BAD("OT_MOE_DOWN: slot dtype/size mismatch");
    const RtTtsArg *ins[] = {&inter, &wd, &wts, &offs, &pairs};
    if (rt_ot_aliases(&dtmp, ins, 5)) return RT_OT_BAD("OT_MOE_DOWN: output aliases an input");
    unsigned Du = (unsigned)D, Iu = (unsigned)I, tot = (unsigned)np;
    void *params[] = {&inter.p, &wd.p, &wts.p, &offs.p, &pairs.p, &dtmp.p, &Du, &Iu, &tot};
    const RtTtsArg *ops[] = {&inter, &wd, &wts, &offs, &pairs, &dtmp};
    return rt_ot_launch(st, RT_OT_FN_DOWN_MMA, (unsigned)(D / 64), (unsigned)E, 128u, params, ops, 6, errcode, errbuf, errsz);
}

/* OT_MOE_COMBINE dtmp ids sdn sg out M D K */
static int rt_ot_combine(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    int d[3];
    if (!rt_tts_ints(a + 5, 3, d)) return RT_OT_BAD("OT_MOE_COMBINE: integer parse error");
    int M = d[0], D = d[1], K = d[2];
    if (M < 1 || M > 65535 || D < 1 || D > 65536 || K < 1 || K > RT_OT_MAXK)
        return RT_OT_BAD("OT_MOE_COMBINE: need 1<=M<=65535, 1<=D<=65536, 1<=K<=8");
    int64_t nd, nk, no;
    if (!rt_tts_mad((int64_t)M * K, D, 0, &nd) || !rt_tts_mad(M, K, 0, &nk) || !rt_tts_mad(M, D, 0, &no))
        return RT_OT_BAD("OT_MOE_COMBINE: size overflow");
    RtTtsArg dtmp, ids, sdn, sg, out;
    if (!rt_tts_slot(st, a[0], DT_F32, false, nd, &dtmp) || !rt_tts_slot(st, a[1], DT_I32, false, nk, &ids) ||
        !rt_tts_slot(st, a[2], DT_BF16, false, no, &sdn) || !rt_tts_slot(st, a[3], DT_F32, false, M, &sg) ||
        !rt_tts_slot(st, a[4], DT_BF16, false, no, &out))
        return RT_OT_BAD("OT_MOE_COMBINE: slot dtype/size mismatch");
    const RtTtsArg *ins[] = {&dtmp, &ids, &sdn, &sg};
    if (rt_ot_aliases(&out, ins, 4)) return RT_OT_BAD("OT_MOE_COMBINE: output aliases an input");
    void *params[] = {&dtmp.p, &ids.p, &sdn.p, &sg.p, &out.p, &D, &K};
    const RtTtsArg *ops[] = {&dtmp, &ids, &sdn, &sg, &out};
    return rt_ot_launch(st, RT_OT_FN_COMBINE, rt_tts_blocks((uint64_t)D, 256u), (unsigned)M, 256u, params, ops, 5,
                        errcode, errbuf, errsz);
}

/* OT_CP_INPUT ch past temb tv cemb cv codes p D ctl */
static int rt_ot_cp_input(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    int tv = 0, cv = 0, p = 0, D = 0;
    if (!rt_parse_int(a[3], &tv) || !rt_parse_int(a[5], &cv) || !rt_parse_int(a[7], &p) || !rt_parse_int(a[8], &D))
        return RT_OT_BAD("OT_CP_INPUT: integer parse error");
    if (tv < 1 || cv < 1 || p < 0 || p > 16 || D < 1 || D > RT_OT_MAXD) return RT_OT_BAD("OT_CP_INPUT: need tv, cv >= 1, 0<=p<=16, 1<=D<=4096");
    int64_t nt, nc;
    if (!rt_tts_mad(tv, D, 0, &nt) || !rt_tts_mad(15LL * cv, D, 0, &nc)) return RT_OT_BAD("OT_CP_INPUT: size overflow");
    RtTtsArg ch, past, temb, cemb, codes, ctl;
    if (!rt_tts_slot(st, a[0], DT_BF16, false, D, &ch) || !rt_tts_slot(st, a[1], DT_BF16, false, D, &past) ||
        !rt_tts_slot(st, a[2], DT_BF16, false, nt, &temb) || !rt_tts_slot(st, a[4], DT_BF16, false, nc, &cemb) ||
        !rt_tts_slot(st, a[6], DT_I32, false, 16, &codes) || !rt_tts_slot(st, a[9], DT_I32, true, 3, &ctl))
        return RT_OT_BAD("OT_CP_INPUT: slot dtype/size mismatch");
    const RtTtsArg *ins[] = {&past, &temb, &cemb, &codes, &ctl};
    if (rt_ot_aliases(&ch, ins, 5)) return RT_OT_BAD("OT_CP_INPUT: output aliases an input");
    void *params[] = {&ch.p, &past.p, &temb.p, &tv, &cemb.p, &cv, &codes.p, &p, &D, &ctl.p};
    const RtTtsArg *ops[] = {&ch, &past, &temb, &cemb, &codes, &ctl};
    return rt_ot_launch(st, RT_OT_FN_CP_INPUT, rt_tts_blocks((uint64_t)D, 256u), 1u, 256u, params, ops, 6, errcode, errbuf, errsz);
}

/* OT_FRAME_EMBED codes temb tv cemb cv trail ntrail max_trail pad out D hist max_frames ctl */
static int rt_ot_frame_embed(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    int tv = 0, cv = 0, mt = 0, D = 0, mf = 0;
    if (!rt_parse_int(a[2], &tv) || !rt_parse_int(a[4], &cv) || !rt_parse_int(a[7], &mt) || !rt_parse_int(a[10], &D) ||
        !rt_parse_int(a[12], &mf))
        return RT_OT_BAD("OT_FRAME_EMBED: integer parse error");
    if (tv < 1 || cv < 1 || mt < 1 || D < 1 || D > RT_OT_MAXD || mf < 0) return RT_OT_BAD("OT_FRAME_EMBED: bad integer arguments");
    int64_t nt, nc, ntr, nh;
    if (!rt_tts_mad(tv, D, 0, &nt) || !rt_tts_mad(15LL * cv, D, 0, &nc) || !rt_tts_mad(mt, D, 0, &ntr) ||
        !rt_tts_mad(mf, 16, 0, &nh))
        return RT_OT_BAD("OT_FRAME_EMBED: size overflow");
    RtTtsArg codes, temb, cemb, trail, ntrail, pad, out, hist, ctl;
    if (!rt_tts_slot(st, a[0], DT_I32, false, 16, &codes) || !rt_tts_slot(st, a[1], DT_BF16, false, nt, &temb) ||
        !rt_tts_slot(st, a[3], DT_BF16, false, nc, &cemb) || !rt_tts_slot(st, a[5], DT_BF16, false, ntr, &trail) ||
        !rt_tts_slot(st, a[6], DT_I32, false, 1, &ntrail) || !rt_tts_slot(st, a[8], DT_BF16, false, D, &pad) ||
        !rt_tts_slot(st, a[9], DT_BF16, false, D, &out) || !rt_tts_slot(st, a[11], DT_I32, true, nh > 0 ? nh : 1, &hist) ||
        !rt_tts_slot(st, a[13], DT_I32, true, 6, &ctl))
        return RT_OT_BAD("OT_FRAME_EMBED: slot dtype/size mismatch");
    const RtTtsArg *ins[] = {&codes, &temb, &cemb, &trail, &ntrail, &pad, &ctl};
    if (rt_ot_aliases(&out, ins, 7) || rt_ot_aliases(&hist, ins, 7) || rt_tts_overlap(&out, &hist))
        return RT_OT_BAD("OT_FRAME_EMBED: outputs alias each other or an input");
    void *params[] = {&codes.p, &temb.p, &tv, &cemb.p, &cv, &trail.p, &ntrail.p, &mt, &pad.p, &out.p, &D, &hist.p, &mf, &ctl.p};
    const RtTtsArg *ops[] = {&codes, &temb, &cemb, &trail, &ntrail, &pad, &out, &hist, &ctl};
    return rt_ot_launch(st, RT_OT_FN_FRAME_EMBED, rt_tts_blocks((uint64_t)D, 256u), 1u, 256u, params, ops, 9,
                        errcode, errbuf, errsz);
}

/* OT_SAMPLE logits V top_k top_p temp seed step_add cb mode rep seen sup_lo sup_hi eos codes ld_codes ctl */
static int rt_ot_sample(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    int V = 0, top_k = 0, step_add = 0, cb = 0, mode = 0, sup[3], ld_codes = 0;
    uint64_t seed64 = 0;
    float top_p = 0.0f, temp = 0.0f, rep = 0.0f;
    if (!rt_parse_int(a[1], &V) || !rt_parse_int(a[2], &top_k) || !rt_tts_f32(a[3], &top_p) || !rt_tts_f32(a[4], &temp) ||
        !rt_parse_u64(a[5], &seed64) || !rt_parse_int(a[6], &step_add) || !rt_parse_int(a[7], &cb) ||
        !rt_parse_int(a[8], &mode) || !rt_tts_f32(a[9], &rep) || !rt_tts_ints(a + 11, 3, sup) || !rt_parse_int(a[15], &ld_codes))
        return RT_OT_BAD("OT_SAMPLE: integer/float parse error");
    if (V < 2 || V > 4096 || top_k < 1 || !(top_p > 0.0f) || top_p > 1.0f || temp < 0.0f || seed64 > 0xffffffffull ||
        step_add < 0 || step_add > 1 || cb < 0 || ld_codes < 1 || ld_codes > 64 || cb >= ld_codes || mode < 0 || mode > 1 ||
        !(rep > 0.0f) || sup[0] < 0 || sup[1] < sup[0] || sup[1] > V || sup[2] < 0 || sup[2] >= V)
        return RT_OT_BAD("OT_SAMPLE: need 2<=V<=4096, top_k>=1, 0<top_p<=1, temp>=0, 0<=cb<ld_codes<=64, mode 0..1");
    RtTtsArg lg, seen, codes, ctl;
    if (!rt_tts_slot(st, a[0], DT_BF16, false, V, &lg) || !rt_tts_slot(st, a[10], DT_I32, true, V, &seen) ||
        !rt_tts_slot(st, a[14], DT_I32, false, ld_codes, &codes) || !rt_tts_slot(st, a[16], DT_I32, true, 6, &ctl) ||
        rt_tts_overlap(&codes, &seen) || rt_tts_overlap(&codes, &ctl) || rt_tts_overlap(&seen, &ctl) ||
        rt_tts_overlap(&codes, &lg) || rt_tts_overlap(&seen, &lg) || rt_tts_overlap(&ctl, &lg) || (mode == 0 && seen.s))
        return RT_OT_BAD("OT_SAMPLE: slot dtype/size/aliasing mismatch");
    uint32_t seed = (uint32_t)seed64;
    void *params[] = {&lg.p, &V, &top_k, &top_p, &temp, &seed, &step_add, &cb, &mode, &rep, &seen.p,
                      &sup[0], &sup[1], &sup[2], &codes.p, &ctl.p};
    const RtTtsArg *ops[] = {&lg, &seen, &codes, &ctl};
    return rt_ot_launch(st, RT_OT_FN_SAMPLE, 1u, 1u, 1024u, params, ops, 4, errcode, errbuf, errsz);
}

/* OT_C2W_EMBED codes ld_codes row_off emb nq cbs out T D */
static int rt_ot_c2w_embed(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    int ld = 0, off = 0, nq = 0, cbs = 0, T = 0, D = 0;
    if (!rt_parse_int(a[1], &ld) || !rt_parse_int(a[2], &off) || !rt_parse_int(a[4], &nq) || !rt_parse_int(a[5], &cbs) ||
        !rt_parse_int(a[7], &T) || !rt_parse_int(a[8], &D))
        return RT_OT_BAD("OT_C2W_EMBED: integer parse error");
    if (nq < 1 || nq > 64 || ld < nq || off < 0 || cbs < 1 || T < 1 || T > 65535 || D < 1 || D > 65536)
        return RT_OT_BAD("OT_C2W_EMBED: need 1<=nq<=64, ld>=nq, off>=0, cbs>=1, 1<=T<=65535, 1<=D<=65536");
    int64_t nc, ne, no;
    if (!rt_tts_mad((int64_t)off + T - 1, ld, nq, &nc) || !rt_tts_mad((int64_t)nq * cbs, D, 0, &ne) || !rt_tts_mad(T, D, 0, &no))
        return RT_OT_BAD("OT_C2W_EMBED: size overflow");
    RtTtsArg codes, emb, out;
    if (!rt_tts_slot(st, a[0], DT_I32, false, nc, &codes) || !rt_tts_slot(st, a[3], DT_F32, false, ne, &emb) ||
        !rt_tts_slot(st, a[6], DT_F32, false, no, &out) || rt_tts_overlap(&out, &codes) || rt_tts_overlap(&out, &emb))
        return RT_OT_BAD("OT_C2W_EMBED: slot dtype/size/aliasing mismatch");
    void *params[] = {&codes.p, &ld, &off, &emb.p, &nq, &cbs, &out.p, &D};
    const RtTtsArg *ops[] = {&codes, &emb, &out};
    return rt_ot_launch(st, RT_OT_FN_C2W_EMBED, rt_tts_blocks((uint64_t)D, 256u), (unsigned)T, 256u, params, ops, 3,
                        errcode, errbuf, errsz);
}

typedef int (*RtOtFn)(RtState *, char **, char *, char *, size_t);
typedef struct { const char *verb; int nargs; RtOtFn fn; } RtOtVerb;

static const RtOtVerb k_rt_ot_verbs[] = {
    {"OT_ATTN_DEC", 17, rt_ot_attn_dec},   {"OT_MOE_ROUTE", 12, rt_ot_route},      {"OT_MOE_DEC_GU", 11, rt_ot_dec_gu},
    {"OT_MOE_DEC_DOWN", 13, rt_ot_dec_down}, {"OT_ROUTE_ROWS", 8, rt_ot_route_rows}, {"OT_MOE_GU", 10, rt_ot_moe_gu},
    {"OT_MOE_DOWN", 11, rt_ot_moe_down},   {"OT_MOE_COMBINE", 8, rt_ot_combine},   {"OT_CP_INPUT", 10, rt_ot_cp_input},
    {"OT_FRAME_EMBED", 14, rt_ot_frame_embed}, {"OT_SAMPLE", 17, rt_ot_sample},   {"OT_C2W_EMBED", 9, rt_ot_c2w_embed},
};

static int rt_cuda_omni_talker_try_dispatch(RtState *st, const char *verb, char **toks, int ntoks,
                                            char *payload, size_t psz, char *errcode, char *errbuf, size_t errsz) {
    (void)payload; (void)psz;
    if (strncmp(verb, "OT_", 3) != 0) return 0;
    char **a = toks + 3;
    int na = ntoks - 3;
    if (strcmp(verb, "OT_PREPARE") == 0) {
        if (na != 0) return rt_tts_err(errcode, "ERR_PARSE", errbuf, errsz, "OT_PREPARE takes no args");
        return rt_ot_ensure_module(st, errcode, errbuf, errsz) ? 1 : -1;
    }
    for (size_t i = 0; i < sizeof(k_rt_ot_verbs) / sizeof(k_rt_ot_verbs[0]); ++i) {
        const RtOtVerb *v = &k_rt_ot_verbs[i];
        if (strcmp(verb, v->verb) != 0) continue;
        if (na != v->nargs) return rt_tts_err(errcode, "ERR_PARSE", errbuf, errsz, "%s: wrong argument count %d", verb, na);
        if (!rt_ot_ensure_module(st, errcode, errbuf, errsz)) return -1;
        return v->fn(st, a, errcode, errbuf, errsz);
    }
    return 0;
}

#undef RT_OT_BAD

#endif /* ALIEN_ML_RT_CUDA_OMNI_TALKER_H */
