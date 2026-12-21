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

/* Pure-Alien PTX emitted into build-time overlay rt_cuda_vision_vit_ptx.h
 * by ext/ml/kernels/emit_ml_ptx.aln (source: ext/ml/kernels/emit_vision_vit*.aln). */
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

#define RT_VITF_ERR(code, ...) do { strcpy(errcode, (code)); snprintf(errbuf, errsz, __VA_ARGS__); } while (0)

static bool rt_vitf_mul2(uint64_t a, uint64_t b, uint64_t *out) {
    return !__builtin_mul_overflow(a, b, out);
}

static bool rt_vitf_mul3(uint64_t a, uint64_t b, uint64_t c, uint64_t *out) {
    uint64_t ab = 0;
    return !__builtin_mul_overflow(a, b, &ab) && !__builtin_mul_overflow(ab, c, out);
}

static bool rt_vitf_slot(RtState *st, const char *tok, bool opt, RtSlot **out) {
    *out = NULL;
    uint64_t h = 0;
    if (!rt_parse_u64(tok, &h)) return false;
    if (h == 0u) return opt;
    RtSlot *s = rt_lookup_handle(st, h);
    if (!s || !s->is_cuda || !s->dev_ptr || s->numel < 0) return false;
    *out = s;
    return true;
}

static bool rt_vitf_fits(const RtSlot *s, RtDtype dt, uint64_t need) {
    if (!s || !s->is_cuda || s->dtype != dt || s->dev_ptr == 0 || s->numel < 0) return false;
    if (need > (uint64_t)s->numel) return false;
    if ((s->dev_ptr & 15u) != 0) return false;
    return true;
}

static bool rt_vitf_overlap(const RtSlot *a, const RtSlot *b) {
    if (!a || !b) return false;
    if (a == b) return true;
    uint64_t alen = (uint64_t)(a->nbytes > a->alloc_bytes ? a->nbytes : a->alloc_bytes);
    uint64_t blen = (uint64_t)(b->nbytes > b->alloc_bytes ? b->nbytes : b->alloc_bytes);
    if (alen == 0u || blen == 0u) return false;
    uint64_t a0 = (uint64_t)a->dev_ptr, b0 = (uint64_t)b->dev_ptr;
    return (a0 <= b0) ? ((b0 - a0) < alen) : ((a0 - b0) < blen);
}

static bool rt_vitf_no_alias(RtSlot *const *outs, int nout, RtSlot *const *ins, int nin) {
    for (int i = 0; i < nout; ++i) {
        if (!outs[i]) continue;
        for (int j = i + 1; j < nout; ++j) {
            if (rt_vitf_overlap(outs[i], outs[j])) return false;
        }
        for (int j = 0; j < nin; ++j) {
            if (rt_vitf_overlap(outs[i], ins[j])) return false;
        }
    }
    return true;
}

static bool rt_vitf_parse_f32(const char *s, float *out) {
    if (!s || !s[0]) return false;
    char *end = NULL;
    double v = strtod(s, &end);
    if (!end || *end != '\0' || !isfinite(v)) return false;
    *out = (float)v;
    return true;
}

static bool rt_vitf_is_fp16_or_bf16(RtDtype dt) {
    return dt == DT_F16 || dt == DT_BF16;
}

static bool rt_vitf_ensure_module(RtState *st, char *errcode, char *errbuf, size_t errsz) {
    if (st->cu.vitf_mod) return true;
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
    for (int i = 0; i < RT_VITF_NFN; ++i) st->cu.vitf_fn[i] = fn[i];
    return true;
#endif
}

static int rt_vitf_launch(RtState *st, int fn, unsigned gx, unsigned gy, unsigned bx,
                          void **params, char *errcode, char *errbuf, size_t errsz) {
    if (gx == 0u || gy == 0u) return 1;
    CUresult r = st->cu.cuLaunchKernel(st->cu.vitf_fn[fn], gx, gy, 1u, bx, 1u, 1u, 0u, st->cu.stream, params, NULL);
    if (r != CUDA_SUCCESS) {
        RT_VITF_ERR("ERR_CUDA", "vitf kernel %d launch failed: %d", fn, r);
        return -1;
    }
    st->cuda_launches++;
    return 1;
}

/* VITF_PATCHIFY img out B H W patch k_pad */
static int rt_vitf_patchify(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *img, *out;
    int B = 0, H = 0, W = 0, P = 0, kpad = 0;
    if (!rt_vitf_slot(st, a[0], false, &img) || !rt_vitf_slot(st, a[1], false, &out) ||
        !rt_parse_int(a[2], &B) || !rt_parse_int(a[3], &H) || !rt_parse_int(a[4], &W) ||
        !rt_parse_int(a[5], &P) || !rt_parse_int(a[6], &kpad) ||
        B < 1 || H < 1 || W < 1 || P < 1 || P > 64 || kpad < 1 || (H % P) != 0 || (W % P) != 0 ||
        !rt_vitf_is_fp16_or_bf16(out->dtype) ||
        (img->dtype != out->dtype && img->dtype != DT_F32)) {
        RT_VITF_ERR("ERR_INVALID_ARG", "VITF_PATCHIFY: invalid args");
        return -1;
    }
    uint64_t k_raw = 0, hw = 0, img_n = 0, np = 0, bnp = 0, out_n = 0;
    uint64_t gh = (uint64_t)(uint32_t)(H / P), gw = (uint64_t)(uint32_t)(W / P);
    if (!rt_vitf_mul3(3u, (uint64_t)(uint32_t)P, (uint64_t)(uint32_t)P, &k_raw) ||
        (uint64_t)(uint32_t)kpad < k_raw ||
        !rt_vitf_mul2((uint64_t)(uint32_t)H, (uint64_t)(uint32_t)W, &hw) ||
        !rt_vitf_mul3((uint64_t)(uint32_t)B, 3u, hw, &img_n) ||
        !rt_vitf_mul2(gh, gw, &np) || !rt_vitf_mul2((uint64_t)(uint32_t)B, np, &bnp) ||
        bnp > 0x7fffffffULL || !rt_vitf_mul2(bnp, (uint64_t)(uint32_t)kpad, &out_n) ||
        !rt_vitf_fits(img, img->dtype, img_n) || !rt_vitf_fits(out, out->dtype, out_n)) {
        RT_VITF_ERR("ERR_INVALID_ARG", "VITF_PATCHIFY: bounds or overflow");
        return -1;
    }
    RtSlot *outs[1] = {out}, *ins[1] = {img};
    if (!rt_vitf_no_alias(outs, 1, ins, 1)) {
        RT_VITF_ERR("ERR_INVALID_ARG", "VITF_PATCHIFY: aliasing not allowed");
        return -1;
    }
    if (!rt_vitf_ensure_module(st, errcode, errbuf, errsz)) return -1;
    CUdeviceptr pi = img->dev_ptr, po = out->dev_ptr;
    uint32_t uB = (uint32_t)B, uH = (uint32_t)H, uW = (uint32_t)W, uP = (uint32_t)P, uKp = (uint32_t)kpad;
    void *params[] = {&pi, &po, &uB, &uH, &uW, &uP, &uKp};
    int fn = (img->dtype == DT_F32)
        ? (out->dtype == DT_BF16 ? RT_VITF_FN_PATCHIFY_F32_BF16 : RT_VITF_FN_PATCHIFY_F32_F16)
        : (out->dtype == DT_BF16 ? RT_VITF_FN_PATCHIFY_BF16 : RT_VITF_FN_PATCHIFY_F16);
    return rt_vitf_launch(st, fn, (unsigned)bnp, 1u, 256u, params, errcode, errbuf, errsz);
}

/* VITF_PAD_ROWS src dst rows k_in k_pad */
static int rt_vitf_pad_rows(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *src, *dst;
    int rows = 0, kin = 0, kpad = 0;
    if (!rt_vitf_slot(st, a[0], false, &src) || !rt_vitf_slot(st, a[1], false, &dst) ||
        !rt_parse_int(a[2], &rows) || !rt_parse_int(a[3], &kin) || !rt_parse_int(a[4], &kpad) ||
        rows < 1 || kin < 1 || kpad < kin || !rt_vitf_is_fp16_or_bf16(src->dtype) || dst->dtype != src->dtype) {
        RT_VITF_ERR("ERR_INVALID_ARG", "VITF_PAD_ROWS: invalid args");
        return -1;
    }
    uint64_t sn = 0, dn = 0;
    if (!rt_vitf_mul2((uint64_t)(uint32_t)rows, (uint64_t)(uint32_t)kin, &sn) ||
        !rt_vitf_mul2((uint64_t)(uint32_t)rows, (uint64_t)(uint32_t)kpad, &dn) ||
        !rt_vitf_fits(src, src->dtype, sn) || !rt_vitf_fits(dst, dst->dtype, dn)) {
        RT_VITF_ERR("ERR_INVALID_ARG", "VITF_PAD_ROWS: bounds or overflow");
        return -1;
    }
    RtSlot *outs[1] = {dst}, *ins[1] = {src};
    if (!rt_vitf_no_alias(outs, 1, ins, 1)) {
        RT_VITF_ERR("ERR_INVALID_ARG", "VITF_PAD_ROWS: aliasing not allowed");
        return -1;
    }
    if (!rt_vitf_ensure_module(st, errcode, errbuf, errsz)) return -1;
    CUdeviceptr ps = src->dev_ptr, pd = dst->dev_ptr;
    uint32_t uR = (uint32_t)rows, uKi = (uint32_t)kin, uKp = (uint32_t)kpad;
    void *params[] = {&ps, &pd, &uR, &uKi, &uKp};
    return rt_vitf_launch(st, RT_VITF_FN_PAD_ROWS_U16, uR, 1u, 256u, params, errcode, errbuf, errsz);
}

/* VITF_BICUBIC_POS src dst gh0 gw0 gh gw D */
static int rt_vitf_bicubic_pos(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *src, *dst;
    int gh0 = 0, gw0 = 0, gh = 0, gw = 0, D = 0;
    if (!rt_vitf_slot(st, a[0], false, &src) || !rt_vitf_slot(st, a[1], false, &dst) ||
        !rt_parse_int(a[2], &gh0) || !rt_parse_int(a[3], &gw0) ||
        !rt_parse_int(a[4], &gh) || !rt_parse_int(a[5], &gw) || !rt_parse_int(a[6], &D) ||
        gh0 < 1 || gw0 < 1 || gh < 1 || gw < 1 || D < 1) {
        RT_VITF_ERR("ERR_INVALID_ARG", "VITF_BICUBIC_POS: invalid args");
        return -1;
    }
    uint64_t sn = 0, dn = 0, ghw = 0;
    if (!rt_vitf_mul3((uint64_t)(uint32_t)gh0, (uint64_t)(uint32_t)gw0, (uint64_t)(uint32_t)D, &sn) ||
        !rt_vitf_mul2((uint64_t)(uint32_t)gh, (uint64_t)(uint32_t)gw, &ghw) || ghw > 0x7fffffffULL ||
        !rt_vitf_mul2(ghw, (uint64_t)(uint32_t)D, &dn) ||
        !rt_vitf_fits(src, DT_F32, sn) || !rt_vitf_fits(dst, DT_F32, dn)) {
        RT_VITF_ERR("ERR_INVALID_ARG", "VITF_BICUBIC_POS: bounds or overflow");
        return -1;
    }
    RtSlot *outs[1] = {dst}, *ins[1] = {src};
    if (!rt_vitf_no_alias(outs, 1, ins, 1)) {
        RT_VITF_ERR("ERR_INVALID_ARG", "VITF_BICUBIC_POS: aliasing not allowed");
        return -1;
    }
    if (!rt_vitf_ensure_module(st, errcode, errbuf, errsz)) return -1;
    CUdeviceptr ps = src->dev_ptr, pd = dst->dev_ptr;
    uint32_t uGh0 = (uint32_t)gh0, uGw0 = (uint32_t)gw0, uGh = (uint32_t)gh, uGw = (uint32_t)gw, uD = (uint32_t)D;
    void *params[] = {&ps, &pd, &uGh0, &uGw0, &uGh, &uGw, &uD};
    return rt_vitf_launch(st, RT_VITF_FN_BICUBIC_POS_F32, (unsigned)ghw, 1u, 256u, params, errcode, errbuf, errsz);
}

/* VITF_EMBED_VIS patches cls reg pos pre_w pre_b ln1_w ln1_b x_out h_out B Np n_reg D pos_has_pfx eps_pre eps_ln1 */
static int rt_vitf_embed_vis(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *pat, *cls, *reg, *pos, *pw, *pb, *lw, *lb, *xo, *ho;
    int B = 0, Np = 0, nreg = 0, D = 0, pfx = 0;
    float ep = 0.0f, el = 0.0f;
    if (!rt_vitf_slot(st, a[0], false, &pat) || !rt_vitf_slot(st, a[1], false, &cls) ||
        !rt_vitf_slot(st, a[2], true, &reg) || !rt_vitf_slot(st, a[3], false, &pos) ||
        !rt_vitf_slot(st, a[4], true, &pw) || !rt_vitf_slot(st, a[5], true, &pb) ||
        !rt_vitf_slot(st, a[6], true, &lw) || !rt_vitf_slot(st, a[7], true, &lb) ||
        !rt_vitf_slot(st, a[8], false, &xo) || !rt_vitf_slot(st, a[9], true, &ho) ||
        !rt_parse_int(a[10], &B) || !rt_parse_int(a[11], &Np) || !rt_parse_int(a[12], &nreg) ||
        !rt_parse_int(a[13], &D) || !rt_parse_int(a[14], &pfx) ||
        !rt_vitf_parse_f32(a[15], &ep) || !rt_vitf_parse_f32(a[16], &el) ||
        B < 1 || Np < 1 || nreg < 0 || nreg > 64 || D < 8 || D > 2048 || (pfx & ~1) || ep < 0.0f || el < 0.0f ||
        !rt_vitf_is_fp16_or_bf16(pat->dtype) || (nreg > 0 && !reg) ||
        ((pw != NULL) != (pb != NULL)) || ((lw != NULL) != (lb != NULL)) || ((lw != NULL) != (ho != NULL))) {
        RT_VITF_ERR("ERR_INVALID_ARG", "VITF_EMBED_VIS: invalid args");
        return -1;
    }
    RtDtype dt = pat->dtype;
    uint64_t S = 1u + (uint64_t)(uint32_t)nreg + (uint64_t)(uint32_t)Np;
    uint64_t pat_n = 0, bs = 0, out_n = 0, reg_n = 0, pos_n = 0;
    uint64_t pos_rows = pfx ? S : (uint64_t)(uint32_t)Np;
    if (!rt_vitf_mul3((uint64_t)(uint32_t)B, (uint64_t)(uint32_t)Np, (uint64_t)(uint32_t)D, &pat_n) ||
        !rt_vitf_mul2((uint64_t)(uint32_t)B, S, &bs) || bs > 0x7fffffffULL ||
        !rt_vitf_mul2(bs, (uint64_t)(uint32_t)D, &out_n) ||
        !rt_vitf_mul2((uint64_t)(uint32_t)nreg, (uint64_t)(uint32_t)D, &reg_n) ||
        !rt_vitf_mul2(pos_rows, (uint64_t)(uint32_t)D, &pos_n) ||
        !rt_vitf_fits(pat, dt, pat_n) || !rt_vitf_fits(cls, dt, (uint64_t)(uint32_t)D) ||
        (nreg > 0 && !rt_vitf_fits(reg, dt, reg_n)) || !rt_vitf_fits(pos, dt, pos_n) ||
        (pw && (!rt_vitf_fits(pw, dt, (uint64_t)(uint32_t)D) || !rt_vitf_fits(pb, dt, (uint64_t)(uint32_t)D))) ||
        (lw && (!rt_vitf_fits(lw, dt, (uint64_t)(uint32_t)D) || !rt_vitf_fits(lb, dt, (uint64_t)(uint32_t)D))) ||
        !rt_vitf_fits(xo, dt, out_n) || (ho && !rt_vitf_fits(ho, dt, out_n))) {
        RT_VITF_ERR("ERR_INVALID_ARG", "VITF_EMBED_VIS: slot size or dtype mismatch");
        return -1;
    }
    RtSlot *outs[2] = {xo, ho};
    RtSlot *ins[8] = {pat, cls, reg, pos, pw, pb, lw, lb};
    if (!rt_vitf_no_alias(outs, 2, ins, 8)) {
        RT_VITF_ERR("ERR_INVALID_ARG", "VITF_EMBED_VIS: aliasing not allowed");
        return -1;
    }
    if (!rt_vitf_ensure_module(st, errcode, errbuf, errsz)) return -1;
    CUdeviceptr pp = pat->dev_ptr, pc = cls->dev_ptr, pr = reg ? reg->dev_ptr : 0, ppos = pos->dev_ptr;
    CUdeviceptr ppw = pw ? pw->dev_ptr : 0, ppb = pb ? pb->dev_ptr : 0;
    CUdeviceptr plw = lw ? lw->dev_ptr : 0, plb = lb ? lb->dev_ptr : 0;
    CUdeviceptr pxo = xo->dev_ptr, pho = ho ? ho->dev_ptr : 0;
    uint32_t uB = (uint32_t)B, uNp = (uint32_t)Np, uNr = (uint32_t)nreg, uD = (uint32_t)D, uPfx = (uint32_t)pfx;
    void *params[] = {&pp, &pc, &pr, &ppos, &ppw, &ppb, &plw, &plb, &pxo, &pho, &uB, &uNp, &uNr, &uD, &uPfx, &ep, &el};
    int fn = (dt == DT_BF16) ? RT_VITF_FN_EMBED_VIS_BF16 : RT_VITF_FN_EMBED_VIS_F16;
    return rt_vitf_launch(st, fn, (unsigned)bs, 1u, 256u, params, errcode, errbuf, errsz);
}

/* VITF_EMBED_TXT ids tok_emb pos_emb ln1_w ln1_b x_out h_out eos_out B S V D eps */
static int rt_vitf_embed_txt(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *ids, *te, *pe, *lw, *lb, *xo, *ho, *eo;
    int B = 0, S = 0, V = 0, D = 0;
    float eps = 0.0f;
    if (!rt_vitf_slot(st, a[0], false, &ids) || !rt_vitf_slot(st, a[1], false, &te) ||
        !rt_vitf_slot(st, a[2], false, &pe) || !rt_vitf_slot(st, a[3], true, &lw) ||
        !rt_vitf_slot(st, a[4], true, &lb) || !rt_vitf_slot(st, a[5], false, &xo) ||
        !rt_vitf_slot(st, a[6], true, &ho) || !rt_vitf_slot(st, a[7], true, &eo) ||
        !rt_parse_int(a[8], &B) || !rt_parse_int(a[9], &S) || !rt_parse_int(a[10], &V) ||
        !rt_parse_int(a[11], &D) || !rt_vitf_parse_f32(a[12], &eps) ||
        B < 1 || S < 1 || V < 1 || D < 8 || D > 2048 || eps < 0.0f ||
        !rt_vitf_is_fp16_or_bf16(te->dtype) || ((lw != NULL) != (lb != NULL)) || ((lw != NULL) != (ho != NULL))) {
        RT_VITF_ERR("ERR_INVALID_ARG", "VITF_EMBED_TXT: invalid args");
        return -1;
    }
    RtDtype dt = te->dtype;
    uint64_t bs = 0, out_n = 0, te_n = 0, pe_n = 0;
    if (!rt_vitf_mul2((uint64_t)(uint32_t)B, (uint64_t)(uint32_t)S, &bs) || bs > 0x7fffffffULL ||
        !rt_vitf_mul2(bs, (uint64_t)(uint32_t)D, &out_n) ||
        !rt_vitf_mul2((uint64_t)(uint32_t)V, (uint64_t)(uint32_t)D, &te_n) ||
        !rt_vitf_mul2((uint64_t)(uint32_t)S, (uint64_t)(uint32_t)D, &pe_n) ||
        !rt_vitf_fits(ids, DT_I32, bs) || !rt_vitf_fits(te, dt, te_n) || !rt_vitf_fits(pe, dt, pe_n) ||
        (lw && (!rt_vitf_fits(lw, dt, (uint64_t)(uint32_t)D) || !rt_vitf_fits(lb, dt, (uint64_t)(uint32_t)D))) ||
        !rt_vitf_fits(xo, dt, out_n) || (ho && !rt_vitf_fits(ho, dt, out_n)) ||
        (eo && !rt_vitf_fits(eo, DT_I32, (uint64_t)(uint32_t)B))) {
        RT_VITF_ERR("ERR_INVALID_ARG", "VITF_EMBED_TXT: slot size or dtype mismatch");
        return -1;
    }
    RtSlot *outs[3] = {xo, ho, eo};
    RtSlot *ins[5] = {ids, te, pe, lw, lb};
    if (!rt_vitf_no_alias(outs, 3, ins, 5)) {
        RT_VITF_ERR("ERR_INVALID_ARG", "VITF_EMBED_TXT: aliasing not allowed");
        return -1;
    }
    if (!rt_vitf_ensure_module(st, errcode, errbuf, errsz)) return -1;
    CUdeviceptr pids = ids->dev_ptr, pte = te->dev_ptr, ppe = pe->dev_ptr;
    CUdeviceptr plw = lw ? lw->dev_ptr : 0, plb = lb ? lb->dev_ptr : 0;
    CUdeviceptr pxo = xo->dev_ptr, pho = ho ? ho->dev_ptr : 0, peo = eo ? eo->dev_ptr : 0;
    uint32_t uB = (uint32_t)B, uS = (uint32_t)S, uV = (uint32_t)V, uD = (uint32_t)D;
    void *params[] = {&pids, &pte, &ppe, &plw, &plb, &pxo, &pho, &peo, &uB, &uS, &uV, &uD, &eps};
    int fn = (dt == DT_BF16) ? RT_VITF_FN_EMBED_TXT_BF16 : RT_VITF_FN_EMBED_TXT_F16;
    return rt_vitf_launch(st, fn, (unsigned)bs, 1u, 256u, params, errcode, errbuf, errsz);
}

/* VITF_FA2_QKV qkv out B S H D causal scale */
static int rt_vitf_fa2_qkv(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *qkv, *out;
    int B = 0, S = 0, H = 0, D = 0, causal = 0;
    float scale = 0.0f;
    if (!rt_vitf_slot(st, a[0], false, &qkv) || !rt_vitf_slot(st, a[1], false, &out) ||
        !rt_parse_int(a[2], &B) || !rt_parse_int(a[3], &S) || !rt_parse_int(a[4], &H) ||
        !rt_parse_int(a[5], &D) || !rt_parse_int(a[6], &causal) || !rt_vitf_parse_f32(a[7], &scale) ||
        B < 1 || S < 1 || H < 1 || (D != 64 && D != 80) || (causal & ~1) ||
        !rt_vitf_is_fp16_or_bf16(qkv->dtype) || out->dtype != qkv->dtype) {
        RT_VITF_ERR("ERR_INVALID_ARG", "VITF_FA2_QKV: invalid args (D must be 64 or 80)");
        return -1;
    }
    uint64_t bs = 0, hd = 0, out_n = 0, qkv_n = 0, bh = 0;
    if (!rt_vitf_mul2((uint64_t)(uint32_t)B, (uint64_t)(uint32_t)S, &bs) ||
        !rt_vitf_mul2((uint64_t)(uint32_t)H, (uint64_t)(uint32_t)D, &hd) ||
        !rt_vitf_mul2(bs, hd, &out_n) || !rt_vitf_mul2(out_n, 3u, &qkv_n) ||
        !rt_vitf_mul2((uint64_t)(uint32_t)B, (uint64_t)(uint32_t)H, &bh) || bh > 65535u ||
        !rt_vitf_fits(qkv, qkv->dtype, qkv_n) || !rt_vitf_fits(out, out->dtype, out_n)) {
        RT_VITF_ERR("ERR_INVALID_ARG", "VITF_FA2_QKV: bounds or overflow");
        return -1;
    }
    RtSlot *outs[1] = {out}, *ins[1] = {qkv};
    if (!rt_vitf_no_alias(outs, 1, ins, 1)) {
        RT_VITF_ERR("ERR_INVALID_ARG", "VITF_FA2_QKV: aliasing not allowed");
        return -1;
    }
    if (!rt_vitf_ensure_module(st, errcode, errbuf, errsz)) return -1;
    CUdeviceptr pq = qkv->dev_ptr, po = out->dev_ptr;
    uint32_t uB = (uint32_t)B, uS = (uint32_t)S, uH = (uint32_t)H, uC = (uint32_t)causal;
    void *params[] = {&pq, &po, &uB, &uS, &uH, &uC, &scale};
    if (D == 64 && S > 128) {
        unsigned gx = (unsigned)((uS + 127u) / 128u);
        int fn = (qkv->dtype == DT_BF16) ? RT_VITF_FN_FA2_D64_BR128_BF16 : RT_VITF_FN_FA2_D64_BR128_F16;
        return rt_vitf_launch(st, fn, gx, (unsigned)bh, 256u, params, errcode, errbuf, errsz);
    }
    unsigned gx = (unsigned)((uS + 63u) / 64u);
    int fn = (D == 64)
        ? (qkv->dtype == DT_BF16 ? RT_VITF_FN_FA2_D64_BF16 : RT_VITF_FN_FA2_D64_F16)
        : (qkv->dtype == DT_BF16 ? RT_VITF_FN_FA2_D80_BF16 : RT_VITF_FN_FA2_D80_F16);
    return rt_vitf_launch(st, fn, gx, (unsigned)bh, 128u, params, errcode, errbuf, errsz);
}

/* VITF_RES_BIAS_LS_LN x y bias ls ln_w ln_b h_out N D eps */
static int rt_vitf_res_bias_ls_ln(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *x, *y, *b, *ls, *lw, *lb, *ho;
    int N = 0, D = 0;
    float eps = 0.0f;
    if (!rt_vitf_slot(st, a[0], false, &x) || !rt_vitf_slot(st, a[1], false, &y) ||
        !rt_vitf_slot(st, a[2], true, &b) || !rt_vitf_slot(st, a[3], true, &ls) ||
        !rt_vitf_slot(st, a[4], true, &lw) || !rt_vitf_slot(st, a[5], true, &lb) ||
        !rt_vitf_slot(st, a[6], true, &ho) ||
        !rt_parse_int(a[7], &N) || !rt_parse_int(a[8], &D) || !rt_vitf_parse_f32(a[9], &eps) ||
        N < 1 || D < 8 || D > 2048 || (D & 7) != 0 || eps < 0.0f || !rt_vitf_is_fp16_or_bf16(x->dtype) ||
        ((lw != NULL) != (lb != NULL)) || ((lw != NULL) != (ho != NULL))) {
        RT_VITF_ERR("ERR_INVALID_ARG", "VITF_RES_BIAS_LS_LN: invalid args");
        return -1;
    }
    RtDtype dt = x->dtype;
    uint64_t nd = 0;
    if (!rt_vitf_mul2((uint64_t)(uint32_t)N, (uint64_t)(uint32_t)D, &nd) ||
        !rt_vitf_fits(x, dt, nd) || !rt_vitf_fits(y, dt, nd) ||
        (b && !rt_vitf_fits(b, dt, (uint64_t)(uint32_t)D)) ||
        (ls && !rt_vitf_fits(ls, dt, (uint64_t)(uint32_t)D)) ||
        (lw && (!rt_vitf_fits(lw, dt, (uint64_t)(uint32_t)D) || !rt_vitf_fits(lb, dt, (uint64_t)(uint32_t)D))) ||
        (ho && !rt_vitf_fits(ho, dt, nd))) {
        RT_VITF_ERR("ERR_INVALID_ARG", "VITF_RES_BIAS_LS_LN: slot mismatch");
        return -1;
    }
    /* x is updated in-place; x and ho must not alias each other or any read-only inputs. */
    RtSlot *outs[2] = {x, ho};
    RtSlot *ins[5] = {y, b, ls, lw, lb};
    if (!rt_vitf_no_alias(outs, 2, ins, 5)) {
        RT_VITF_ERR("ERR_INVALID_ARG", "VITF_RES_BIAS_LS_LN: aliasing not allowed");
        return -1;
    }
    if (!rt_vitf_ensure_module(st, errcode, errbuf, errsz)) return -1;
    CUdeviceptr px = x->dev_ptr, py = y->dev_ptr, pb = b ? b->dev_ptr : 0, pls = ls ? ls->dev_ptr : 0;
    CUdeviceptr plw = lw ? lw->dev_ptr : 0, plb = lb ? lb->dev_ptr : 0, pho = ho ? ho->dev_ptr : 0;
    uint32_t uN = (uint32_t)N, uD = (uint32_t)D;
    void *params[] = {&px, &py, &pb, &pls, &plw, &plb, &pho, &uN, &uD, &eps};
    int fn = (dt == DT_BF16) ? RT_VITF_FN_RES_BIAS_LS_LN_BF16 : RT_VITF_FN_RES_BIAS_LS_LN_F16;
    return rt_vitf_launch(st, fn, uN, 1u, 256u, params, errcode, errbuf, errsz);
}

/* VITF_CLIP_POOL_LN x y bias eos_idx ln_w ln_b out B S D eps */
static int rt_vitf_clip_pool_ln(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *x, *y, *b, *eo, *lw, *lb, *out;
    int B = 0, S = 0, D = 0;
    float eps = 0.0f;
    if (!rt_vitf_slot(st, a[0], false, &x) || !rt_vitf_slot(st, a[1], true, &y) ||
        !rt_vitf_slot(st, a[2], true, &b) || !rt_vitf_slot(st, a[3], true, &eo) ||
        !rt_vitf_slot(st, a[4], false, &lw) || !rt_vitf_slot(st, a[5], false, &lb) ||
        !rt_vitf_slot(st, a[6], false, &out) ||
        !rt_parse_int(a[7], &B) || !rt_parse_int(a[8], &S) || !rt_parse_int(a[9], &D) ||
        !rt_vitf_parse_f32(a[10], &eps) ||
        B < 1 || S < 1 || D < 8 || D > 2048 || eps < 0.0f || !rt_vitf_is_fp16_or_bf16(x->dtype)) {
        RT_VITF_ERR("ERR_INVALID_ARG", "VITF_CLIP_POOL_LN: invalid args");
        return -1;
    }
    RtDtype dt = x->dtype;
    uint64_t bsd = 0, bd = 0;
    if (!rt_vitf_mul3((uint64_t)(uint32_t)B, (uint64_t)(uint32_t)S, (uint64_t)(uint32_t)D, &bsd) ||
        !rt_vitf_mul2((uint64_t)(uint32_t)B, (uint64_t)(uint32_t)D, &bd) ||
        !rt_vitf_fits(x, dt, bsd) || (y && !rt_vitf_fits(y, dt, bsd)) ||
        (b && !rt_vitf_fits(b, dt, (uint64_t)(uint32_t)D)) ||
        (eo && !rt_vitf_fits(eo, DT_I32, (uint64_t)(uint32_t)B)) ||
        !rt_vitf_fits(lw, dt, (uint64_t)(uint32_t)D) || !rt_vitf_fits(lb, dt, (uint64_t)(uint32_t)D) ||
        !rt_vitf_fits(out, dt, bd)) {
        RT_VITF_ERR("ERR_INVALID_ARG", "VITF_CLIP_POOL_LN: slot mismatch");
        return -1;
    }
    RtSlot *outs[1] = {out};
    RtSlot *ins[6] = {x, y, b, eo, lw, lb};
    if (!rt_vitf_no_alias(outs, 1, ins, 6)) {
        RT_VITF_ERR("ERR_INVALID_ARG", "VITF_CLIP_POOL_LN: aliasing not allowed");
        return -1;
    }
    if (!rt_vitf_ensure_module(st, errcode, errbuf, errsz)) return -1;
    CUdeviceptr px = x->dev_ptr, py = y ? y->dev_ptr : 0, pb = b ? b->dev_ptr : 0, peo = eo ? eo->dev_ptr : 0;
    CUdeviceptr plw = lw->dev_ptr, plb = lb->dev_ptr, po = out->dev_ptr;
    uint32_t uB = (uint32_t)B, uS = (uint32_t)S, uD = (uint32_t)D;
    void *params[] = {&px, &py, &pb, &peo, &plw, &plb, &po, &uB, &uS, &uD, &eps};
    int fn = (dt == DT_BF16) ? RT_VITF_FN_CLIP_POOL_LN_BF16 : RT_VITF_FN_CLIP_POOL_LN_F16;
    return rt_vitf_launch(st, fn, uB, 1u, 256u, params, errcode, errbuf, errsz);
}

/* VITF_L2NORM in out_f32 out_bf16 B D eps */
static int rt_vitf_l2norm(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *in, *of, *ob;
    int B = 0, D = 0;
    float eps = 0.0f;
    if (!rt_vitf_slot(st, a[0], false, &in) || !rt_vitf_slot(st, a[1], false, &of) ||
        !rt_vitf_slot(st, a[2], true, &ob) ||
        !rt_parse_int(a[3], &B) || !rt_parse_int(a[4], &D) || !rt_vitf_parse_f32(a[5], &eps) ||
        B < 1 || D < 1 || eps < 0.0f || !rt_vitf_is_fp16_or_bf16(in->dtype)) {
        RT_VITF_ERR("ERR_INVALID_ARG", "VITF_L2NORM: invalid args");
        return -1;
    }
    uint64_t bd = 0;
    if (!rt_vitf_mul2((uint64_t)(uint32_t)B, (uint64_t)(uint32_t)D, &bd) ||
        !rt_vitf_fits(in, in->dtype, bd) || !rt_vitf_fits(of, DT_F32, bd) ||
        (ob && !rt_vitf_fits(ob, DT_BF16, bd))) {
        RT_VITF_ERR("ERR_INVALID_ARG", "VITF_L2NORM: slot mismatch");
        return -1;
    }
    RtSlot *outs[2] = {of, ob}, *ins[1] = {in};
    if (!rt_vitf_no_alias(outs, 2, ins, 1)) {
        RT_VITF_ERR("ERR_INVALID_ARG", "VITF_L2NORM: aliasing not allowed");
        return -1;
    }
    if (!rt_vitf_ensure_module(st, errcode, errbuf, errsz)) return -1;
    CUdeviceptr pi = in->dev_ptr, pof = of->dev_ptr, pob = ob ? ob->dev_ptr : 0;
    uint32_t uB = (uint32_t)B, uD = (uint32_t)D;
    void *params[] = {&pi, &pof, &pob, &uB, &uD, &eps};
    int fn = (in->dtype == DT_BF16) ? RT_VITF_FN_L2NORM_BF16 : RT_VITF_FN_L2NORM_F16;
    return rt_vitf_launch(st, fn, uB, 1u, 256u, params, errcode, errbuf, errsz);
}

/* VITF_BIAS_ACT x bias out N D mode */
static int rt_vitf_bias_act(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *x, *b, *out;
    int N = 0, D = 0, mode = 0;
    if (!rt_vitf_slot(st, a[0], false, &x) || !rt_vitf_slot(st, a[1], true, &b) ||
        !rt_vitf_slot(st, a[2], false, &out) ||
        !rt_parse_int(a[3], &N) || !rt_parse_int(a[4], &D) || !rt_parse_int(a[5], &mode) ||
        N < 1 || D < 1 || mode < 0 || mode > 2 ||
        !rt_vitf_is_fp16_or_bf16(x->dtype) || out->dtype != x->dtype) {
        RT_VITF_ERR("ERR_INVALID_ARG", "VITF_BIAS_ACT: invalid args");
        return -1;
    }
    uint64_t nd = 0;
    if (!rt_vitf_mul2((uint64_t)(uint32_t)N, (uint64_t)(uint32_t)D, &nd) ||
        !rt_vitf_fits(x, x->dtype, nd) || (b && !rt_vitf_fits(b, x->dtype, (uint64_t)(uint32_t)D)) ||
        !rt_vitf_fits(out, out->dtype, nd)) {
        RT_VITF_ERR("ERR_INVALID_ARG", "VITF_BIAS_ACT: slot mismatch");
        return -1;
    }
    /* Allow in-place (out == x), disallow partial overlap or aliasing with bias. */
    if ((out != x && rt_vitf_overlap(out, x)) || (b && rt_vitf_overlap(out, b))) {
        RT_VITF_ERR("ERR_INVALID_ARG", "VITF_BIAS_ACT: aliasing not allowed");
        return -1;
    }
    if (!rt_vitf_ensure_module(st, errcode, errbuf, errsz)) return -1;
    CUdeviceptr px = x->dev_ptr, pb = b ? b->dev_ptr : 0, po = out->dev_ptr;
    uint32_t uN = (uint32_t)N, uD = (uint32_t)D, uM = (uint32_t)mode;
    void *params[] = {&px, &pb, &po, &uN, &uD, &uM};
    int fn = (x->dtype == DT_BF16) ? RT_VITF_FN_BIAS_ACT_BF16 : RT_VITF_FN_BIAS_ACT_F16;
    return rt_vitf_launch(st, fn, uN, 1u, 256u, params, errcode, errbuf, errsz);
}

/* VITF_CAST src dst N */
static int rt_vitf_cast(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *src, *dst;
    uint64_t N = 0;
    if (!rt_vitf_slot(st, a[0], false, &src) || !rt_vitf_slot(st, a[1], false, &dst) ||
        !rt_parse_u64(a[2], &N) || N == 0u ||
        !rt_vitf_fits(src, src->dtype, N) || !rt_vitf_fits(dst, dst->dtype, N)) {
        RT_VITF_ERR("ERR_INVALID_ARG", "VITF_CAST: invalid args or bounds");
        return -1;
    }
    int fn = -1;
    if (src->dtype == DT_F32 && dst->dtype == DT_F16) fn = RT_VITF_FN_CAST_F32_F16;
    else if (src->dtype == DT_F32 && dst->dtype == DT_BF16) fn = RT_VITF_FN_CAST_F32_BF16;
    else if (src->dtype == DT_F16 && dst->dtype == DT_F32) fn = RT_VITF_FN_CAST_F16_F32;
    else if (src->dtype == DT_BF16 && dst->dtype == DT_F32) fn = RT_VITF_FN_CAST_BF16_F32;
    if (fn < 0) {
        RT_VITF_ERR("ERR_INVALID_ARG", "VITF_CAST: unsupported dtype pair");
        return -1;
    }
    RtSlot *outs[1] = {dst}, *ins[1] = {src};
    if (!rt_vitf_no_alias(outs, 1, ins, 1)) {
        RT_VITF_ERR("ERR_INVALID_ARG", "VITF_CAST: aliasing not allowed");
        return -1;
    }
    if (!rt_vitf_ensure_module(st, errcode, errbuf, errsz)) return -1;
    uint64_t gx = (N + 255ull) / 256ull;
    if (gx > 0x7fffffffULL) {
        RT_VITF_ERR("ERR_INVALID_ARG", "VITF_CAST: grid overflow");
        return -1;
    }
    CUdeviceptr ps = src->dev_ptr, pd = dst->dev_ptr;
    void *params[] = {&ps, &pd, &N};
    return rt_vitf_launch(st, fn, (unsigned)gx, 1u, 256u, params, errcode, errbuf, errsz);
}

/* Returns 1 handled OK, -1 handled error, 0 not a VITF_ verb. */
static int rt_cuda_vitf_try_dispatch(RtState *st, const char *verb, char **toks, int ntoks,
                                     char *payload, size_t psz, char *errcode, char *errbuf, size_t errsz) {
    (void)psz;
    if (strncmp(verb, "VITF_", 5) != 0) return 0;
    payload[0] = '\0';
    static const struct { const char *name; int nargs; } verbs[] = {
        {"VITF_PREPARE", 0},
        {"VITF_PATCHIFY", 7},
        {"VITF_PAD_ROWS", 5},
        {"VITF_BICUBIC_POS", 7},
        {"VITF_EMBED_VIS", 17},
        {"VITF_EMBED_TXT", 13},
        {"VITF_FA2_QKV", 8},
        {"VITF_RES_BIAS_LS_LN", 10},
        {"VITF_CLIP_POOL_LN", 11},
        {"VITF_L2NORM", 6},
        {"VITF_BIAS_ACT", 6},
        {"VITF_CAST", 3},
    };
    int vi = -1;
    for (int i = 0; i < (int)(sizeof(verbs) / sizeof(verbs[0])); ++i) {
        if (strcmp(verb, verbs[i].name) == 0) vi = i;
    }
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
    char **a = toks + 3;
    switch (vi) {
        case 0: return rt_vitf_ensure_module(st, errcode, errbuf, errsz) ? 1 : -1;
        case 1: return rt_vitf_patchify(st, a, errcode, errbuf, errsz);
        case 2: return rt_vitf_pad_rows(st, a, errcode, errbuf, errsz);
        case 3: return rt_vitf_bicubic_pos(st, a, errcode, errbuf, errsz);
        case 4: return rt_vitf_embed_vis(st, a, errcode, errbuf, errsz);
        case 5: return rt_vitf_embed_txt(st, a, errcode, errbuf, errsz);
        case 6: return rt_vitf_fa2_qkv(st, a, errcode, errbuf, errsz);
        case 7: return rt_vitf_res_bias_ls_ln(st, a, errcode, errbuf, errsz);
        case 8: return rt_vitf_clip_pool_ln(st, a, errcode, errbuf, errsz);
        case 9: return rt_vitf_l2norm(st, a, errcode, errbuf, errsz);
        case 10: return rt_vitf_bias_act(st, a, errcode, errbuf, errsz);
        default: return rt_vitf_cast(st, a, errcode, errbuf, errsz);
    }
}

#endif /* ALIEN_ML_RT_CUDA_VISION_VIT_H */
