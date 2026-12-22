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

#include "rt_common.h"
#include <stddef.h>

#if defined(ALIEN_ML_HAVE_GENERATED_PTX) && !defined(ALIEN_ML_HAVE_W4D_LEAVES)
#error "rt_cuda_vision_vit.h requires -DALIEN_ML_HAVE_W4D_LEAVES + W4D leaf .o on PTX builds"
#endif

#ifdef ALIEN_ML_HAVE_GENERATED_PTX
#include "rt_cuda_vision_vit_ptx.h"
#endif

enum {
    RT_VITF_FN_PATCHIFY_F16 = 0,
    RT_VITF_FN_PATCHIFY_BF16,
    RT_VITF_FN_PATCHIFY_F32_F16,
    RT_VITF_FN_PATCHIFY_F32_BF16,
    RT_VITF_FN_PAD_ROWS_U16,
    RT_VITF_FN_BICUBIC_POS_F32,
    RT_VITF_FN_EMBED_VIS_F16,
    RT_VITF_FN_EMBED_VIS_BF16,
    RT_VITF_FN_EMBED_TXT_F16,
    RT_VITF_FN_EMBED_TXT_BF16,
    RT_VITF_FN_RES_BIAS_LS_LN_F16,
    RT_VITF_FN_RES_BIAS_LS_LN_BF16,
    RT_VITF_FN_CLIP_POOL_LN_F16,
    RT_VITF_FN_CLIP_POOL_LN_BF16,
    RT_VITF_FN_L2NORM_F16,
    RT_VITF_FN_L2NORM_BF16,
    RT_VITF_FN_BIAS_ACT_F16,
    RT_VITF_FN_BIAS_ACT_BF16,
    RT_VITF_FN_FA2_D64_F16,
    RT_VITF_FN_FA2_D64_BF16,
    RT_VITF_FN_FA2_D64_BR128_F16,
    RT_VITF_FN_FA2_D64_BR128_BF16,
    RT_VITF_FN_FA2_D80_F16,
    RT_VITF_FN_FA2_D80_BF16,
    RT_VITF_FN_CAST_F32_F16,
    RT_VITF_FN_CAST_F32_BF16,
    RT_VITF_FN_CAST_F16_F32,
    RT_VITF_FN_CAST_BF16_F32,
    RT_VITF_NFN
};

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
extern int64_t w4d_vitf_plan_op(const uint8_t *req, int64_t rlen, const uint8_t *slots, int64_t slen, uint8_t *out,
                                int64_t olen);
#endif

#define RT_VITF_ERR(code, ...)                                                                                         \
    do {                                                                                                               \
        strcpy(errcode, (code));                                                                                       \
        snprintf(errbuf, errsz, __VA_ARGS__);                                                                          \
    } while (0)

#ifdef ALIEN_ML_HAVE_W4D_LEAVES
static inline bool rt_vitf_slot(RtState *st, const char *tok, bool opt, RtSlot **out) {
    *out = NULL;
    uint64_t h = 0;
    if (!rt_parse_u64(tok, &h))
        return false;
    if (h == 0u)
        return opt;
    RtSlot *s = rt_lookup_handle(st, h);
    if (!s || !s->is_cuda || !s->dev_ptr || s->numel < 0)
        return false;
    *out = s;
    return true;
}

static inline bool rt_vitf_parse_f32(const char *s, float *out, uint64_t *bits) {
    if (!s || !s[0])
        return false;
    char *end = NULL;
    double v = strtod(s, &end);
    if (!end || *end != '\0' || !isfinite(v))
        return false;
    float fv = (float)v;
    uint32_t u = 0;
    memcpy(&u, &fv, 4u);
    *out = fv;
    *bits = (uint64_t)u;
    return true;
}

static bool rt_vitf_ensure_module(RtState *st, char *errcode, char *errbuf, size_t errsz) {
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
    CUmodule mod = NULL;
    CUresult r = st->cu.cuModuleLoadDataEx(&mod, RT_VITF_PTX, 0, NULL, NULL);
    if (r != CUDA_SUCCESS || !mod) {
        RT_VITF_ERR("ERR_CUDA", "cuModuleLoadDataEx(vitf) failed: %d", r);
        return false;
    }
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
    CUfunction fn[RT_VITF_NFN];
    for (int i = 0; i < RT_VITF_NFN; ++i) {
        if (st->cu.cuModuleGetFunction(&fn[i], mod, names[i]) != CUDA_SUCCESS) {
            st->cu.cuModuleUnload(mod);
            RT_VITF_ERR("ERR_CUDA", "cuModuleGetFunction(%s) failed", names[i]);
            return false;
        }
    }
    st->cu.vitf_mod = mod;
    for (int i = 0; i < RT_VITF_NFN; ++i)
        st->cu.vitf_fn[i] = fn[i];
    return true;
#endif
}

/* VITF verb wire grammar (validated & planned by w4d_vitf_plan_op):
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
static int rt_vitf_dispatch_op(RtState *st, int vi, char **a, char *errcode, char *errbuf, size_t errsz) {
    /* Table for ops 0..10 (vi 1..11): ns, opt_mask, nints, nfloats, is_u64_p0 */
    static const struct {
        uint8_t ns, nints, nfloats, u64_p0;
        uint16_t opt;
    } cfg[] = {
        {2, 5, 0, 0, 0},    /* 0: PATCHIFY */
        {2, 3, 0, 0, 0},    /* 1: PAD_ROWS */
        {2, 5, 0, 0, 0},    /* 2: BICUBIC_POS */
        {10, 5, 2, 0, 756}, /* 3: EMBED_VIS (opt: 2,4,5,6,7,9 = 0x2F4 = 756) */
        {8, 4, 1, 0, 216},  /* 4: EMBED_TXT (opt: 3,4,6,7 = 0xD8 = 216) */
        {2, 5, 1, 0, 0},    /* 5: FA2_QKV */
        {7, 2, 1, 0, 124},  /* 6: RES_BIAS_LS_LN (opt: 2,3,4,5,6 = 0x7C = 124) */
        {7, 3, 1, 0, 14},   /* 7: CLIP_POOL_LN (opt: 1,2,3 = 0x0E = 14) */
        {3, 2, 1, 0, 4},    /* 8: L2NORM (opt: 2 = 0x04) */
        {3, 3, 0, 0, 2},    /* 9: BIAS_ACT (opt: 1 = 0x02) */
        {2, 1, 0, 1, 0},    /* 10: CAST */
    };
    const int op = vi - 1;
    const int ns = cfg[op].ns, ni = cfg[op].nints, nf = cfg[op].nfloats;
    RtSlot *s[10] = {0};
    W4dVitSlot sm[10];
    W4dVitReq req;
    W4dVitPlan pl;
    memset(sm, 0, sizeof(sm));
    memset(&req, 0, sizeof(req));
    memset(&pl, 0, sizeof(pl));
    req.op = (uint64_t)op;
    req.nslots = (uint64_t)ns;
    for (int i = 0; i < ns; ++i) {
        if (!rt_vitf_slot(st, a[i], (cfg[op].opt & (1u << i)) != 0u, &s[i])) {
            RT_VITF_ERR("ERR_INVALID_ARG", "VITF op %d: invalid slot handle", op);
            return -1;
        }
        if (s[i]) {
            sm[i].present = 1u;
            sm[i].dtype = (uint64_t)s[i]->dtype;
            sm[i].numel = (uint64_t)s[i]->numel;
            sm[i].ptr = (uint64_t)s[i]->dev_ptr;
            sm[i].blen = (uint64_t)(s[i]->nbytes > s[i]->alloc_bytes ? s[i]->nbytes : s[i]->alloc_bytes);
            sm[i].slot_id = (uint64_t)(uintptr_t)s[i];
        }
    }
    uint32_t u[6] = {0};
    uint64_t u64_0 = 0;
    float fv[2] = {0.0f, 0.0f};
    uint64_t fb[2] = {0, 0};
    if (cfg[op].u64_p0) {
        if (!rt_parse_u64(a[ns], &u64_0) || u64_0 > (uint64_t)INT64_MAX) {
            RT_VITF_ERR("ERR_INVALID_ARG", "VITF_CAST: invalid args or bounds");
            return -1;
        }
        req.p[0] = (int64_t)u64_0;
    } else {
        for (int i = 0; i < ni; ++i) {
            int iv = 0;
            if (!rt_parse_int(a[ns + i], &iv)) {
                RT_VITF_ERR("ERR_INVALID_ARG", "VITF op %d: bad int arg", op);
                return -1;
            }
            req.p[i] = (int64_t)iv;
            u[i] = (uint32_t)iv;
        }
    }
    for (int i = 0; i < nf; ++i) {
        if (!rt_vitf_parse_f32(a[ns + ni + i], &fv[i], &fb[i])) {
            RT_VITF_ERR("ERR_INVALID_ARG", "VITF op %d: bad float arg", op);
            return -1;
        }
    }
    req.f0 = fb[0];
    req.f1 = fb[1];
    if (w4d_vitf_plan_op((const uint8_t *)&req, (int64_t)sizeof(req), (const uint8_t *)sm,
                         (int64_t)(sizeof(W4dVitSlot) * (size_t)ns), (uint8_t *)&pl, (int64_t)sizeof(pl)) != 0) {
        RT_VITF_ERR("ERR_INVALID_ARG", "VITF op %d: invalid args, bounds, or aliasing", op);
        return -1;
    }
    if (!rt_vitf_ensure_module(st, errcode, errbuf, errsz))
        return -1;
    if (pl.gx == 0u || pl.gy == 0u)
        return 1;
    CUdeviceptr dp[10];
    for (int i = 0; i < ns; ++i)
        dp[i] = s[i] ? s[i]->dev_ptr : (CUdeviceptr)0;
    void *params[20];
    int np = 0;
    for (int i = 0; i < ns; ++i)
        params[np++] = &dp[i];
    if (cfg[op].u64_p0) {
        params[np++] = &u64_0;
    } else if (op == 5) {
        /* FA2_QKV skips D (index 3), passing B, S, H, causal, scale */
        params[np++] = &u[0];
        params[np++] = &u[1];
        params[np++] = &u[2];
        params[np++] = &u[4];
        params[np++] = &fv[0];
    } else {
        for (int i = 0; i < ni; ++i)
            params[np++] = &u[i];
        for (int i = 0; i < nf; ++i)
            params[np++] = &fv[i];
    }
    CUresult r = st->cu.cuLaunchKernel(st->cu.vitf_fn[pl.fn_id], (unsigned)pl.gx, (unsigned)pl.gy, 1u, (unsigned)pl.bx,
                                       1u, 1u, 0u, st->cu.stream, params, NULL);
    if (r != CUDA_SUCCESS) {
        RT_VITF_ERR("ERR_CUDA", "vitf kernel %u launch failed: %d", (unsigned)pl.fn_id, r);
        return -1;
    }
    st->cuda_launches++;
    return 1;
}
#endif

/* Returns 1 handled OK, -1 handled error, 0 not a VITF_ verb. */
static int rt_cuda_vitf_try_dispatch(RtState *st, const char *verb, char **toks, int ntoks, char *payload, size_t psz,
                                     char *errcode, char *errbuf, size_t errsz) {
    (void)psz;
    if (strncmp(verb, "VITF_", 5) != 0)
        return 0;
    payload[0] = '\0';
#ifndef ALIEN_ML_HAVE_W4D_LEAVES
    (void)st;
    (void)toks;
    (void)ntoks;
    RT_VITF_ERR("ERR_NO_CUDA", "VITF kernels require -DALIEN_ML_HAVE_W4D_LEAVES");
    return -1;
#else
    static const struct {
        const char *name;
        int nargs;
    } verbs[] = {
        {"VITF_PREPARE", 0},       {"VITF_PATCHIFY", 7},   {"VITF_PAD_ROWS", 5}, {"VITF_BICUBIC_POS", 7},
        {"VITF_EMBED_VIS", 17},    {"VITF_EMBED_TXT", 13}, {"VITF_FA2_QKV", 8},  {"VITF_RES_BIAS_LS_LN", 10},
        {"VITF_CLIP_POOL_LN", 11}, {"VITF_L2NORM", 6},     {"VITF_BIAS_ACT", 6}, {"VITF_CAST", 3},
    };
    int vi = -1;
    for (int i = 0; i < (int)(sizeof(verbs) / sizeof(verbs[0])); ++i)
        if (strcmp(verb, verbs[i].name) == 0)
            vi = i;
    if (vi < 0) {
        RT_VITF_ERR("ERR_PARSE", "unknown VITF verb");
        return -1;
    }
    if (ntoks != 3 + verbs[vi].nargs) {
        RT_VITF_ERR("ERR_PARSE", "%s expects %d arguments", verb, verbs[vi].nargs);
        return -1;
    }
    if (!rt_l3_supported(st)) {
        RT_VITF_ERR("ERR_UNSUPPORTED", "VITF kernels require an sm_80+ NVIDIA CUDA device");
        return -1;
    }
    if (vi == 0)
        return rt_vitf_ensure_module(st, errcode, errbuf, errsz) ? 1 : -1;
    return rt_vitf_dispatch_op(st, vi, toks + 3, errcode, errbuf, errsz);
#endif
}

#endif /* ALIEN_ML_RT_CUDA_VISION_VIT_H */
