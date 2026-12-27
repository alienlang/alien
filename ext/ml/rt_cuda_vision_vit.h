#ifndef ALIEN_ML_RT_CUDA_VISION_VIT_H
#define ALIEN_ML_RT_CUDA_VISION_VIT_H

/* -------------------------------------------------------------------------
 * Pure-Alien Vision Transformer Foundation Kernels (Wave 5):
 *   - Fused Patchify + K=592 Tensor-Core alignment padding (Conv2d patch=14 im2col)
 *   - 2D Bicubic Positional Embedding Interpolation (align_corners=False, a=-0.75)
 *   - Unified Vision Token Assembly (CLS + Register tokens + PosEmbed + optional Pre-LN + LN1)
 *   - CLIP Text Token + PosEmbed + LN1 + Argmax EOS position extraction
 *   - Packed-QKV Ampere Tensor Core (mma.sync.aligned.m16n8k16) FlashAttention-2
 *     for head_dim = 64 and head_dim = 80, causal and non-causal, FP16 and BF16
 *   - Fused Residual + Bias + optional LayerScale (x + ls * (y + b)) + LayerNorm
 *   - Fused Final-Layer CLIP Pooler (CLS or EOS gather + Residual + Bias + Post-LN)
 *   - Exact FP32 L2-Normalization (with optional dual BF16 output for GPU ANN search)
 *   - Fused Bias + Exact-ERF GELU / Tanh-GELU / QuickGELU activation kernel
 *
 * RPC verbs (rt_cuda_vitf_try_dispatch):
 *   VITF_PREPARE
 *   VITF_PATCHIFY img out B H W patch k_pad
 *   VITF_PAD_ROWS src dst rows k_in k_pad
 *   VITF_BICUBIC_POS src dst gh0 gw0 gh gw D
 *   VITF_EMBED_VIS patches cls reg pos pre_w pre_b ln1_w ln1_b x_out h_out B Np n_reg D pos_has_pfx eps_pre eps_ln1
 *   VITF_EMBED_TXT ids tok_emb pos_emb ln1_w ln1_b x_out h_out eos_out B S V D eps
 *   VITF_FA2_QKV qkv out B S H D causal scale
 *   VITF_RES_BIAS_LS_LN x y bias ls ln_w ln_b h_out N D eps
 *   VITF_CLIP_POOL_LN x y bias eos_idx ln_w ln_b out B S D eps
 *   VITF_L2NORM in out_f32 out_bf16 B D eps
 *   VITF_BIAS_ACT x bias out N D mode
 *
 * All launch verbs are stream-ordered and CUDA-Graph capturable once VITF_PREPARE has run.
 *
 * Pure-Alien PTX overlay (rt_cuda_vision_vit_ptx.h) is emitted at build time by
 * ext/ml/kernels/emit_ml_ptx.aln from ext/ml/kernels/emit_vision_vit*.aln
 * (PTX 7.0, sm_80+; 0 .local, 0 spills, 0 bytes stack frame on sm_80/sm_90a/sm_100a/sm_103a).
 * ------------------------------------------------------------------------- */

#if defined(ALIEN_ML_HAVE_GENERATED_PTX) && !defined(ALIEN_ML_HAVE_W4D_LEAVES)
#error "rt_cuda_vision_vit.h requires -DALIEN_ML_HAVE_W4D_LEAVES + W4D leaf .o on PTX builds"
#endif

#include "rt_cuda_mamba2.h" /* RtCuVerb, RtCuStep, rt_cu_verb_* */
#include <stddef.h>

#ifdef ALIEN_ML_HAVE_GENERATED_PTX
#include "rt_cuda_vision_vit_ptx.h"
#endif

enum { RT_VITF_NFN = 28 };

typedef struct {
    uint64_t present, dtype, numel, ptr, blen, slot_id;
} W4dVitSlot;
typedef struct {
    uint64_t op;
    int64_t p[6];
    uint64_t f0, f1, nslots;
} W4dVitReq;
typedef struct {
    uint64_t fn_id, gx, gy, bx;
} W4dVitPlan;

_Static_assert(sizeof(W4dVitSlot) == 48 && offsetof(W4dVitSlot, present) == 0 && offsetof(W4dVitSlot, dtype) == 8 &&
                   offsetof(W4dVitSlot, numel) == 16 && offsetof(W4dVitSlot, ptr) == 24 &&
                   offsetof(W4dVitSlot, blen) == 32 && offsetof(W4dVitSlot, slot_id) == 40,
               "W4dVitSlot layout");
_Static_assert(sizeof(W4dVitReq) == 80 && offsetof(W4dVitReq, op) == 0 && offsetof(W4dVitReq, p) == 8 &&
                   offsetof(W4dVitReq, f0) == 56 && offsetof(W4dVitReq, f1) == 64 && offsetof(W4dVitReq, nslots) == 72,
               "W4dVitReq layout");
_Static_assert(sizeof(W4dVitPlan) == 32 && offsetof(W4dVitPlan, fn_id) == 0 && offsetof(W4dVitPlan, gx) == 8 &&
                   offsetof(W4dVitPlan, gy) == 16 && offsetof(W4dVitPlan, bx) == 24,
               "W4dVitPlan layout");
_Static_assert(DT_F32 == 0 && DT_I32 == 2 && DT_F16 == 7 && DT_BF16 == 8, "VITF RtDtype pin");

#ifdef ALIEN_ML_HAVE_W4D_LEAVES
extern int64_t w4d_vitf_verb(const uint8_t *verb, int64_t verb_len);
extern int64_t w4d_vitf_run(const uint8_t *req, int64_t req_len, const uint8_t *slots, int64_t slots_len, uint8_t *q, int64_t q_len);
#endif

#define RT_VITF_ERR(code, ...)                                                                                         \
    do {                                                                                                               \
        strcpy(errcode, (code));                                                                                       \
        snprintf(errbuf, errsz, __VA_ARGS__);                                                                          \
    } while (0)

#ifdef ALIEN_ML_HAVE_W4D_LEAVES
static inline bool rt_vitf_parse_f32(const char *s, uint64_t *bits) {
    if (!s || !s[0])
        return false;
    char *end = NULL;
    double v = strtod(s, &end);
    if (!end || *end != '\0' || !isfinite(v))
        return false;
    float fv = (float)v;
    uint32_t u = 0;
    memcpy(&u, &fv, 4u);
    *bits = (uint64_t)u;
    return true;
}

static RT_NOINLINE bool rt_vitf_ensure_module(RtState *st, char *errcode, char *errbuf, size_t errsz) {
    if (st->cu.vitf_mod)
        return true;
    if (st->cu.is_capturing) {
        RT_VITF_ERR("ERR_CAPTURE", "run VITF_PREPARE before CUDA Graph capture");
        return false;
    }
#ifndef ALIEN_ML_HAVE_GENERATED_PTX
    RT_VITF_ERR("ERR_NO_CUDA", "Vision ViT built without generated PTX overlay");
    return false;
#else
    static const char *const names[RT_VITF_NFN] = {
        "vitf_patchify_f16",
        "vitf_patchify_bf16",
        "vitf_patchify_f32_to_f16",
        "vitf_patchify_f32_to_bf16",
        "vitf_pad_rows_u16",
        "vitf_bicubic_pos_f32",
        "vitf_embed_vis_f16",
        "vitf_embed_vis_bf16",
        "vitf_embed_txt_f16",
        "vitf_embed_txt_bf16",
        "vitf_res_bias_ls_ln_f16",
        "vitf_res_bias_ls_ln_bf16",
        "vitf_clip_pool_ln_f16",
        "vitf_clip_pool_ln_bf16",
        "vitf_l2norm_f16",
        "vitf_l2norm_bf16",
        "vitf_bias_act_f16",
        "vitf_bias_act_bf16",
        "vitf_fa2_qkv_d64_f16",
        "vitf_fa2_qkv_d64_bf16",
        "vitf_fa2_qkv_d64_br128_f16",
        "vitf_fa2_qkv_d64_br128_bf16",
        "vitf_fa2_qkv_d80_f16",
        "vitf_fa2_qkv_d80_bf16",
        "vitf_cast_f32_to_f16",
        "vitf_cast_f32_to_bf16",
        "vitf_cast_f16_to_f32",
        "vitf_cast_bf16_to_f32",
    };
    CUmodule mod = NULL;
    const CUresult r = st->cu.cuModuleLoadDataEx(&mod, RT_VITF_PTX, 0, NULL, NULL);
    if (!rt_cu_module_fns(st, r, &mod, names, RT_VITF_NFN, st->cu.vitf_fn, "cuModuleLoadDataEx(vitf) failed: %d",
                          "cuModuleGetFunction(%s) failed", errcode, errbuf, errsz)) return false;
    st->cu.vitf_mod = mod;
    return true;
#endif
}

/* VITF verb wire grammar (w4d_vitf_verb holds it, w4d_vitf_run validates and plans):
 *   VITF_PATCHIFY img out B H W patch k_pad
 *   VITF_PAD_ROWS src dst rows k_in k_pad
 *   VITF_BICUBIC_POS src dst gh0 gw0 gh gw D
 *   VITF_EMBED_VIS patches cls reg pos pre_w pre_b ln1_w ln1_b x_out h_out B Np n_reg D pos_has_pfx eps_pre eps_ln1
 *   VITF_EMBED_TXT ids tok_emb pos_emb ln1_w ln1_b x_out h_out eos_out B S V D eps
 *   VITF_FA2_QKV qkv out B S H D causal scale
 *   VITF_RES_BIAS_LS_LN x y bias ls ln_w ln_b h_out N D eps (x updated in-place; x/h_out disjoint from inputs)
 *   VITF_CLIP_POOL_LN x y bias eos_idx ln_w ln_b out B S D eps
 *   VITF_L2NORM in out_f32 out_bf16 B D eps
 *   VITF_BIAS_ACT x bias out N D mode (exact in-place out == x allowed; partial overlap or bias alias rejected)
 *   VITF_CAST src dst N */
/* Parses the arguments of a verb in their order: tensors, integers, then floats. Fills the words, plans the request and
 * queues the launch. Returns NULL, or what is wrong. */
static inline __attribute__((always_inline)) const char *rt_vitf_plan(RtState *st, RtCuVerb v, char **a, uint64_t *w, RtCuStep *q) {
    const int ns = v.ns, x = ns + v.ni;
    W4dVitReq req = {.op = v.op, .nslots = v.ns};
    W4dVitSlot slots[ns];
    for (int i = 0; i < ns; ++i) {
        const RtSlot *s;
        uint64_t h;
        if (!rt_cu_verb_slot(st, a[i], v.opt, i, RT_CU_ON_DEV | RT_CU_HAS_PTR | RT_CU_HAS_NUMEL, &s, &h))
            return "invalid slot handle";
        slots[i] = !s ? (W4dVitSlot){0}
                      : (W4dVitSlot){1u, (uint64_t)s->dtype, (uint64_t)s->numel, (uint64_t)s->dev_ptr,
                                     (uint64_t)(s->nbytes > s->alloc_bytes ? s->nbytes : s->alloc_bytes), (uint64_t)(uintptr_t)s};
        w[i] = slots[i].ptr;
    }
    if (v.op == 10) {
        if (!rt_parse_u64(a[x], &w[x]) || w[x] > (uint64_t)INT64_MAX)
            return "";
        req.p[0] = (int64_t)w[x];
    } else if (!rt_cu_verb_req_ints(a + ns, v.ni, req.p, w + ns)) {
        return "bad int arg";
    }
    if ((v.kind > 0 && !rt_vitf_parse_f32(a[x], &w[x])) || (v.kind > 1 && !rt_vitf_parse_f32(a[x + 1], &w[x + 1])))
        return "bad float arg";
    req.f0 = v.kind > 0 ? w[x] : 0;
    req.f1 = v.kind > 1 ? w[x + 1] : 0;
    memset(q, 0, sizeof(*q));
    return w4d_vitf_run((const uint8_t *)&req, (int64_t)sizeof(req), (const uint8_t *)slots, (int64_t)sizeof(slots), (uint8_t *)q,
                        (int64_t)sizeof(*q)) == 0 ? NULL : "invalid args, bounds, or aliasing";
}

/* Out of line, to keep the frame of rt_vitf_request small. */
static RT_NOINLINE bool rt_vitf_supported(RtState *st) { return rt_l3_supported(st); }

/* Plans and submits one kernel verb. */
static RT_NOINLINE int rt_vitf_exec(RtState *st, int64_t word, char **toks, char *errcode, char *errbuf, size_t errsz) {
    const RtCuVerb v = rt_cu_verb(word);
    RtCuStep q;
    uint64_t w[10 + 5 + 2]; /* up to 10 tensors, 5 integers and 2 floats */
    const char *why = rt_vitf_plan(st, v, toks + 3, w, &q);
    if (why && !why[0]) {
        RT_VITF_ERR("ERR_INVALID_ARG", "VITF_CAST: invalid args or bounds");
        return -1;
    }
    if (why) {
        RT_VITF_ERR("ERR_INVALID_ARG", "VITF op %d: %s", (int)v.op, why);
        return -1;
    }
    if (!rt_vitf_ensure_module(st, errcode, errbuf, errsz))
        return -1;
    CUresult r = rt_cu_verb_submit(st, st->cu.vitf_fn, w, &q, 20);
    if (r != CUDA_SUCCESS) {
        RT_VITF_ERR("ERR_CUDA", "vitf kernel %u launch failed: %d", (unsigned)q.fn, r);
        return -1;
    }
    return 1;
}
#endif

/* Runs a VITF_* request. */
static RT_NOINLINE int rt_vitf_request(RtState *st, const char *verb, char **toks, int ntoks, char *payload, size_t psz,
                                       char *errcode, char *errbuf, size_t errsz) {
    (void)psz;
    payload[0] = '\0';
#ifndef ALIEN_ML_HAVE_W4D_LEAVES
    (void)st;
    (void)verb;
    (void)toks;
    (void)ntoks;
    RT_VITF_ERR("ERR_NO_CUDA", "VITF kernels require -DALIEN_ML_HAVE_W4D_LEAVES");
    return -1;
#else
    const int64_t word = w4d_vitf_verb((const uint8_t *)verb, (int64_t)strlen(verb));
    const RtCuVerb v = rt_cu_verb(word);
    if (word < 0) {
        RT_VITF_ERR("ERR_PARSE", "unknown VITF verb");
        return -1;
    }
    if (ntoks != 3 + v.nargs) {
        RT_VITF_ERR("ERR_PARSE", "%s expects %d arguments", toks[2], (int)v.nargs);
        return -1;
    }
    if (!rt_vitf_supported(st)) {
        RT_VITF_ERR("ERR_UNSUPPORTED", "VITF kernels require an sm_80+ NVIDIA CUDA device");
        return -1;
    }
    if (v.nargs == 0)
        return rt_vitf_ensure_module(st, errcode, errbuf, errsz) ? 1 : -1;
    return rt_vitf_exec(st, word, toks, errcode, errbuf, errsz);
#endif
}

/* Returns 1 handled OK, -1 handled error, 0 not a VITF_ verb. */
static int rt_cuda_vitf_try_dispatch(RtState *st, const char *verb, char **toks, int ntoks, char *payload, size_t psz,
                                     char *errcode, char *errbuf, size_t errsz) {
    if (verb[0] != 'V' || verb[1] != 'I' || verb[2] != 'T' || verb[3] != 'F' || verb[4] != '_')
        return 0;
    return rt_vitf_request(st, verb, toks, ntoks, payload, psz, errcode, errbuf, errsz);
}

#endif /* ALIEN_ML_RT_CUDA_VISION_VIT_H */
