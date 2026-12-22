#ifndef ALIEN_ML_RT_CUDA_VLM_H
#define ALIEN_ML_RT_CUDA_VLM_H

/* -------------------------------------------------------------------------
 * Qwen3-VL Multimodal Vision-Language kernels (Wave 5):
 *   - RGB u8 -> BF16 3D-patchified vision tokens in 2x2 spatial-merge order
 *   - Bilinearly interpolated 2D vision positional embedding addition (48x48 grid)
 *   - Exact FP64 host-built 2D Vision Rotary Positional Embedding table
 *   - Fused ViT QKV split + 2D-RoPE (FP32) + head-major transpose + zero-pad to D_pad (128)
 *   - Head-major ViT attention output unpad + transpose back to [N, H*D]
 *   - Interleaved 3D MRoPE cos/sin gather from exact FP64 RoPE tables
 *   - Multimodal visual token scatter (replace) & DeepStack residual add
 *   - Decode-time CUDA-Graph-capturable MRoPE delta cos/sin gather
 *   - Elementwise BF16 residual add (for DeepStack pre-norm injection)
 *
 * RPC verbs (rt_cuda_vlm_try_dispatch):
 *   VLM_PREPARE
 *   VLM_PATCHIFY_RGB_BF16 rgb_u8 patches H W patch_size temporal_patch merge
 *   VLM_ADD_POS_EMBED_BF16 x pos_embed grid_t grid_h grid_w merge num_grid_side D
 *   VLM_VIT_ROPE_TABLE cos sin grid_t grid_h grid_w merge head_dim theta
 *   VLM_VIT_QKV_ROPE_PAD_BF16 qkv cos sin q_pad k_pad v_pad N H D D_pad
 *   VLM_VIT_ATTN_UNPAD_BF16 o_pad out N H D D_pad
 *   VLM_MROPE_GATHER pos_3d cos_tab sin_tab cos_out sin_out S half max_ctx sec_h sec_w
 *   VLM_SCATTER_BF16 dst src indices K S D mode
 *   VLM_ROPE_GATHER_DELTA pos deltas cos_tab sin_tab cos_rows sin_rows B half max_ctx
 *   VLM_ADD_BF16 a b dst N
 *
 * All GPU launch verbs are stream-ordered and CUDA-Graph capturable once VLM_PREPARE has run.
 *
 * Pure-Alien PTX overlay (rt_cuda_vlm_ptx.h) is emitted at build time by
 * ext/ml/kernels/emit_ml_ptx.aln from ext/ml/kernels/emit_vlm*.aln
 * (RT_VLM_PTX: 9 kernels, RT_VLM_FLASH_D80_PTX: 2 kernels; PTX 7.0, sm_80+;
 * 0 .local, 0 spills, 0 bytes stack frame on sm_80..sm_103a).
 * ------------------------------------------------------------------------- */

#include "rt_common.h"

#ifdef ALIEN_ML_HAVE_GENERATED_PTX
#include "rt_cuda_vlm_ptx.h"
#endif

/* Tensor-Core D=80 FlashAttention-2 dynamic SMEM sizes (BM=64 45,056 B; BM=128 67,584 B). */
#define RT_VLM_D80_SMEM_BM64  45056u
#define RT_VLM_D80_SMEM_BM128 67584u

enum {
    RT_VLM_FN_PATCHIFY = 0,
    RT_VLM_FN_ADD_POS = 1,
    RT_VLM_FN_VIT_QKV_ROPE_PAD = 2,
    RT_VLM_FN_VIT_ATTN_UNPAD = 3,
    RT_VLM_FN_MROPE_GATHER = 4,
    RT_VLM_FN_SCATTER = 5,
    RT_VLM_FN_ROPE_GATHER_DELTA = 6,
    RT_VLM_FN_ADD_BF16 = 7,
    RT_VLM_FN_PREFILL_QKNORM_MROPE_KV = 8,
    RT_VLM_FN_COUNT = 9
};

#define RT_VLM_ERR(code, fmt, ...) do { \
    snprintf(errcode, 64, "%s", (code)); \
    snprintf(errbuf, errsz, fmt, ##__VA_ARGS__); \
} while (0)

static bool rt_vlm_ensure_module(RtState *st, char *errcode, char *errbuf, size_t errsz) {
    if (st->cu.vlm_mod) return true;
    if (!rt_l3_supported(st)) {
        RT_VLM_ERR("ERR_UNSUPPORTED", "VLM kernels require an sm_80+ NVIDIA CUDA device");
        return false;
    }
    if (st->cu.is_capturing) {
        RT_VLM_ERR("ERR_INVALID_ARG", "VLM_PREPARE must be called before CUDA Graph capture");
        return false;
    }
#ifndef ALIEN_ML_HAVE_GENERATED_PTX
    RT_VLM_ERR("ERR_NO_CUDA", "VLM kernels built without generated PTX overlay");
    return false;
#else
    static const char *const names[RT_VLM_FN_COUNT] = {
        "vlm_patchify_rgb_bf16",
        "vlm_add_pos_embed_bf16",
        "vlm_vit_qkv_rope_pad_bf16",
        "vlm_vit_attn_unpad_bf16",
        "vlm_mrope_gather",
        "vlm_scatter_bf16",
        "vlm_rope_gather_delta",
        "vlm_add_bf16",
        "vlm_prefill_qknorm_mrope_kv_bf16"
    };
    CUmodule mod = NULL;
    CUresult r = st->cu.cuModuleLoadDataEx(&mod, RT_VLM_PTX, 0, NULL, NULL);
    if (r != CUDA_SUCCESS) {
        RT_VLM_ERR("ERR_CUDA", "loading VLM PTX module failed: %d", r);
        return false;
    }
    CUfunction fn[RT_VLM_FN_COUNT];
    for (int i = 0; i < RT_VLM_FN_COUNT; ++i) {
        r = st->cu.cuModuleGetFunction(&fn[i], mod, names[i]);
        if (r != CUDA_SUCCESS) {
            st->cu.cuModuleUnload(mod);
            RT_VLM_ERR("ERR_CUDA", "missing VLM kernel %s: %d", names[i], r);
            return false;
        }
    }
    /* Preload D=80 flash module BEFORE committing vlm_mod (atomic init). */
    if (!st->cu.vlm_flash_d80_mod) {
        CUmodule d80m = NULL;
        r = st->cu.cuModuleLoadDataEx(&d80m, RT_VLM_FLASH_D80_PTX, 0, NULL, NULL);
        if (r != CUDA_SUCCESS) {
            st->cu.cuModuleUnload(mod);
            RT_VLM_ERR("ERR_CUDA", "loading D80 flash PTX failed: %d", (int)r);
            return false;
        }
        CUfunction d80f = NULL;
        r = st->cu.cuModuleGetFunction(&d80f, d80m, "vlm_flash_fwd_bf16_d80");
        if (r != CUDA_SUCCESS) {
            st->cu.cuModuleUnload(d80m);
            st->cu.cuModuleUnload(mod);
            RT_VLM_ERR("ERR_CUDA", "missing vlm_flash_fwd_bf16_d80: %d", (int)r);
            return false;
        }
        if (st->cu.cuFuncSetAttribute) {
            (void)st->cu.cuFuncSetAttribute(d80f, CU_FUNC_ATTRIBUTE_MAX_DYNAMIC_SHARED_SIZE_BYTES,
                                            (int)RT_VLM_D80_SMEM_BM64);
            (void)st->cu.cuFuncSetAttribute(d80f, CU_FUNC_ATTRIBUTE_PREFERRED_SHARED_MEMORY_CARVEOUT, 100);
        }
        CUfunction d80f128 = NULL;
        if (st->cu.cuFuncSetAttribute &&
            st->cu.cuModuleGetFunction(&d80f128, d80m, "vlm_flash_fwd_bf16_d80_bm128") == CUDA_SUCCESS) {
            if (st->cu.cuFuncSetAttribute(d80f128, CU_FUNC_ATTRIBUTE_MAX_DYNAMIC_SHARED_SIZE_BYTES,
                                          (int)RT_VLM_D80_SMEM_BM128) == CUDA_SUCCESS) {
                (void)st->cu.cuFuncSetAttribute(d80f128, CU_FUNC_ATTRIBUTE_PREFERRED_SHARED_MEMORY_CARVEOUT, 100);
            } else {
                d80f128 = NULL;
            }
        }
        st->cu.vlm_flash_d80_mod = d80m;
        st->cu.vlm_flash_d80_fn = d80f;
        st->cu.vlm_flash_d80_bm128_fn = d80f128;
    }
    memcpy(st->cu.vlm_fn, fn, sizeof(fn));
    st->cu.vlm_mod = mod;
    return true;
#endif
}

static int rt_vlm_launch(RtState *st, int fn, unsigned gx, unsigned gy, unsigned bx, void **params,
                         char *errcode, char *errbuf, size_t errsz) {
    CUresult r = st->cu.cuLaunchKernel(st->cu.vlm_fn[fn], gx, gy, 1u, bx, 1u, 1u, 0u, st->cu.stream, params, NULL);
    if (r != CUDA_SUCCESS) {
        RT_VLM_ERR("ERR_CUDA", "VLM kernel %d launch failed: %d", fn, r);
        return -1;
    }
    st->cuda_launches++;
    return 1;
}

/* VLM_PATCHIFY_RGB_BF16 rgb_u8 patches H W patch_size temporal_patch merge */
static int rt_vlm_patchify_rgb_bf16(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *rgb, *out;
    int H = 0, W = 0, P = 0, Tp = 0, ms = 0;
    if (!rt_parse_int(a[2], &H) || !rt_parse_int(a[3], &W) || !rt_parse_int(a[4], &P) ||
        !rt_parse_int(a[5], &Tp) || !rt_parse_int(a[6], &ms) ||
        H < 1 || W < 1 || P < 1 || Tp < 1 || ms < 1 ||
        H > 16384 || W > 16384 || P > 64 || Tp > 8 || ms > 8 ||
        (H % (P * ms)) != 0 || (W % (P * ms)) != 0 ||
        !rt_l3_slot(st, a[0], false, &rgb) || !rt_l3_slot(st, a[1], false, &out)) {
        RT_VLM_ERR("ERR_INVALID_ARG", "VLM_PATCHIFY_RGB_BF16 expects rgb_u8 patches H W P Tp merge");
        return -1;
    }
    uint64_t N = (uint64_t)(H / P) * (uint64_t)(W / P);
    uint64_t pdim = 3u * (uint64_t)Tp * (uint64_t)P * (uint64_t)P;
    if (!rt_l3_fits(rgb, DT_U8, (uint64_t)H * (uint64_t)W * 3u) ||
        !rt_l3_fits(out, DT_BF16, N * pdim) || rt_l3_overlap(rgb, out)) {
        RT_VLM_ERR("ERR_INVALID_ARG", "VLM_PATCHIFY_RGB_BF16: dtype/shape/aliasing mismatch");
        return -1;
    }
    if (!rt_vlm_ensure_module(st, errcode, errbuf, errsz)) return -1;
    CUdeviceptr pr = rgb->dev_ptr, po = out->dev_ptr;
    uint32_t uH = (uint32_t)H, uW = (uint32_t)W, uP = (uint32_t)P, uTp = (uint32_t)Tp, uMs = (uint32_t)ms;
    void *params[] = {&pr, &po, &uH, &uW, &uP, &uTp, &uMs};
    return rt_vlm_launch(st, RT_VLM_FN_PATCHIFY, (unsigned)N, 1u, 256u, params, errcode, errbuf, errsz);
}

/* VLM_ADD_POS_EMBED_BF16 x pos_embed grid_t grid_h grid_w merge num_grid_side D */
static int rt_vlm_add_pos_embed_bf16(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *x, *pe;
    int gt = 0, gh = 0, gw = 0, ms = 0, ngs = 0, D = 0;
    if (!rt_parse_int(a[2], &gt) || !rt_parse_int(a[3], &gh) || !rt_parse_int(a[4], &gw) ||
        !rt_parse_int(a[5], &ms) || !rt_parse_int(a[6], &ngs) || !rt_parse_int(a[7], &D) ||
        gt < 1 || gh < 1 || gw < 1 || ms < 1 || ngs < 1 || D < 1 ||
        gt > 64 || gh > 1024 || gw > 1024 || ms > 8 || ngs > 256 || D > 8192 ||
        (gh % ms) != 0 || (gw % ms) != 0 ||
        !rt_l3_slot(st, a[0], false, &x) || !rt_l3_slot(st, a[1], false, &pe)) {
        RT_VLM_ERR("ERR_INVALID_ARG", "VLM_ADD_POS_EMBED_BF16 expects x pos_embed gt gh gw merge num_grid_side D");
        return -1;
    }
    uint64_t N = (uint64_t)gt * (uint64_t)gh * (uint64_t)gw;
    if (!rt_l3_fits(x, DT_BF16, N * (uint64_t)D) ||
        !rt_l3_fits(pe, DT_BF16, (uint64_t)ngs * (uint64_t)ngs * (uint64_t)D) ||
        rt_l3_overlap(x, pe)) {
        RT_VLM_ERR("ERR_INVALID_ARG", "VLM_ADD_POS_EMBED_BF16: dtype/shape/aliasing mismatch");
        return -1;
    }
    if (!rt_vlm_ensure_module(st, errcode, errbuf, errsz)) return -1;
    CUdeviceptr px = x->dev_ptr, ppe = pe->dev_ptr;
    uint32_t ugt = (uint32_t)gt, ugh = (uint32_t)gh, ugw = (uint32_t)gw;
    uint32_t ums = (uint32_t)ms, ungs = (uint32_t)ngs, uD = (uint32_t)D;
    void *params[] = {&px, &ppe, &ugt, &ugh, &ugw, &ums, &ungs, &uD};
    return rt_vlm_launch(st, RT_VLM_FN_ADD_POS, (unsigned)N, 1u, 256u, params, errcode, errbuf, errsz);
}

/* VLM_VIT_ROPE_TABLE cos sin grid_t grid_h grid_w merge head_dim theta */
static int rt_vlm_vit_rope_table(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *c, *s;
    int gt = 0, gh = 0, gw = 0, ms = 0, hd = 0;
    char *end = NULL;
    double theta = strtod(a[7], &end);
    if (!rt_parse_int(a[2], &gt) || !rt_parse_int(a[3], &gh) || !rt_parse_int(a[4], &gw) ||
        !rt_parse_int(a[5], &ms) || !rt_parse_int(a[6], &hd) ||
        gt < 1 || gh < 1 || gw < 1 || ms < 1 || hd < 4 || (hd % 4) != 0 ||
        gt > 64 || gh > 1024 || gw > 1024 || ms > 8 || hd > 512 ||
        (gh % ms) != 0 || (gw % ms) != 0 ||
        !end || *end || !isfinite(theta) || !(theta > 1.0) ||
        !rt_l3_slot(st, a[0], false, &c) || !rt_l3_slot(st, a[1], false, &s)) {
        RT_VLM_ERR("ERR_INVALID_ARG", "VLM_VIT_ROPE_TABLE expects cos sin gt gh gw merge head_dim(%%4) theta>1");
        return -1;
    }
    uint64_t N = (uint64_t)gt * (uint64_t)gh * (uint64_t)gw;
    uint64_t half = (uint64_t)(hd / 2);
    if (!rt_l3_fits(c, DT_F32, N * half) || !rt_l3_fits(s, DT_F32, N * half) || rt_l3_overlap(c, s)) {
        RT_VLM_ERR("ERR_INVALID_ARG", "VLM_VIT_ROPE_TABLE: dtype/shape/aliasing mismatch");
        return -1;
    }
    if (st->cu.is_capturing) {
        RT_VLM_ERR("ERR_CAPTURE", "VLM_VIT_ROPE_TABLE uploads synchronously; call before capture");
        return -1;
    }
    size_t n = (size_t)(N * half);
    float *hc = (float *)malloc(n * sizeof(float));
    float *hs = (float *)malloc(n * sizeof(float));
    int qtr = hd / 4;
    double *inv = (double *)malloc((size_t)qtr * sizeof(double));
    if (!hc || !hs || !inv) {
        free(hc); free(hs); free(inv);
        RT_VLM_ERR("ERR_OOM", "VLM_VIT_ROPE_TABLE host buffers");
        return -1;
    }
    for (int k = 0; k < qtr; ++k) {
        inv[k] = 1.0 / pow(theta, (double)(2 * k) / (double)(2 * qtr));
    }
    int mh = gh / ms, mw = gw / ms;
    size_t tok = 0;
    for (int t = 0; t < gt; ++t) {
        for (int br = 0; br < mh; ++br) {
            for (int bc = 0; bc < mw; ++bc) {
                for (int ir = 0; ir < ms; ++ir) {
                    for (int ic = 0; ic < ms; ++ic) {
                        int r = br * ms + ir;
                        int col = bc * ms + ic;
                        for (int k = 0; k < qtr; ++k) {
                            double ar = (double)r * inv[k];
                            double ac = (double)col * inv[k];
                            hc[tok * (size_t)half + (size_t)k] = (float)cos(ar);
                            hs[tok * (size_t)half + (size_t)k] = (float)sin(ar);
                            hc[tok * (size_t)half + (size_t)(qtr + k)] = (float)cos(ac);
                            hs[tok * (size_t)half + (size_t)(qtr + k)] = (float)sin(ac);
                        }
                        tok++;
                    }
                }
            }
        }
    }
    bool cp1 = st->cu.cuMemcpyHtoDAsync_v2 &&
               st->cu.cuMemcpyHtoDAsync_v2(c->dev_ptr, hc, n * sizeof(float), st->cu.stream) == CUDA_SUCCESS;
    bool cp2 = cp1 &&
               st->cu.cuMemcpyHtoDAsync_v2(s->dev_ptr, hs, n * sizeof(float), st->cu.stream) == CUDA_SUCCESS;
    CUresult sr = cp1 ? rt_cuda_sync(st) : CUDA_SUCCESS;
    free(hc); free(hs); free(inv);
    if (!cp2 || sr != CUDA_SUCCESS) {
        st->poisoned = true;
        RT_VLM_ERR("ERR_SESSION_POISONED", "VLM_VIT_ROPE_TABLE upload failed");
        return -1;
    }
    return 1;
}

/* VLM_VIT_QKV_ROPE_PAD_BF16 qkv cos sin q_pad k_pad v_pad N H D D_pad */
static int rt_vlm_vit_qkv_rope_pad_bf16(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *qkv, *ct, *stb, *qp, *kp, *vp;
    int N = 0, H = 0, D = 0, Dp = 0;
    if (!rt_parse_int(a[6], &N) || !rt_parse_int(a[7], &H) ||
        !rt_parse_int(a[8], &D) || !rt_parse_int(a[9], &Dp) ||
        N < 1 || H < 1 || D < 4 || (D & 1) || Dp < D || Dp > 128 ||
        N > 65535 || H > 256 ||
        !rt_l3_slot(st, a[0], false, &qkv) || !rt_l3_slot(st, a[1], false, &ct) ||
        !rt_l3_slot(st, a[2], false, &stb) || !rt_l3_slot(st, a[3], false, &qp) ||
        !rt_l3_slot(st, a[4], false, &kp) || !rt_l3_slot(st, a[5], false, &vp)) {
        RT_VLM_ERR("ERR_INVALID_ARG", "VLM_VIT_QKV_ROPE_PAD_BF16 expects qkv cos sin qp kp vp N H D D_pad(<=128)");
        return -1;
    }
    uint64_t qkv_n = (uint64_t)N * 3u * (uint64_t)H * (uint64_t)D;
    uint64_t tab_n = (uint64_t)N * (uint64_t)(D / 2);
    uint64_t pad_n = (uint64_t)H * (uint64_t)N * (uint64_t)Dp;
    if (!rt_l3_fits(qkv, DT_BF16, qkv_n) || !rt_l3_fits(ct, DT_F32, tab_n) ||
        !rt_l3_fits(stb, DT_F32, tab_n) || !rt_l3_fits(qp, DT_BF16, pad_n) ||
        !rt_l3_fits(kp, DT_BF16, pad_n) || !rt_l3_fits(vp, DT_BF16, pad_n)) {
        RT_VLM_ERR("ERR_INVALID_ARG", "VLM_VIT_QKV_ROPE_PAD_BF16: dtype/shape mismatch");
        return -1;
    }
    const RtSlot *outs[] = {qp, kp, vp};
    const RtSlot *ins[] = {qkv, ct, stb};
    for (int i = 0; i < 3; ++i) {
        for (int j = i + 1; j < 3; ++j)
            if (rt_l3_overlap(outs[i], outs[j])) {
                RT_VLM_ERR("ERR_INVALID_ARG", "VLM_VIT_QKV_ROPE_PAD_BF16: outputs must be distinct");
                return -1;
            }
        for (int j = 0; j < 3; ++j)
            if (rt_l3_overlap(outs[i], ins[j])) {
                RT_VLM_ERR("ERR_INVALID_ARG", "VLM_VIT_QKV_ROPE_PAD_BF16: outputs must not overlap inputs");
                return -1;
            }
    }
    if (!rt_vlm_ensure_module(st, errcode, errbuf, errsz)) return -1;
    CUdeviceptr pqkv = qkv->dev_ptr, pc = ct->dev_ptr, ps = stb->dev_ptr;
    CUdeviceptr pqp = qp->dev_ptr, pkp = kp->dev_ptr, pvp = vp->dev_ptr;
    uint32_t uN = (uint32_t)N, uH = (uint32_t)H, uD = (uint32_t)D, uDp = (uint32_t)Dp;
    void *params[] = {&pqkv, &pc, &ps, &pqp, &pkp, &pvp, &uN, &uH, &uD, &uDp};
    return rt_vlm_launch(st, RT_VLM_FN_VIT_QKV_ROPE_PAD, (unsigned)uN, (unsigned)uH, 128u, params,
                         errcode, errbuf, errsz);
}

/* VLM_VIT_ATTN_UNPAD_BF16 o_pad out N H D D_pad */
static int rt_vlm_vit_attn_unpad_bf16(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *op, *out;
    int N = 0, H = 0, D = 0, Dp = 0;
    if (!rt_parse_int(a[2], &N) || !rt_parse_int(a[3], &H) ||
        !rt_parse_int(a[4], &D) || !rt_parse_int(a[5], &Dp) ||
        N < 1 || H < 1 || D < 1 || Dp < D || Dp > 128 || N > 65535 || H > 256 ||
        !rt_l3_slot(st, a[0], false, &op) || !rt_l3_slot(st, a[1], false, &out)) {
        RT_VLM_ERR("ERR_INVALID_ARG", "VLM_VIT_ATTN_UNPAD_BF16 expects o_pad out N H D D_pad(<=128)");
        return -1;
    }
    if (!rt_l3_fits(op, DT_BF16, (uint64_t)H * (uint64_t)N * (uint64_t)Dp) ||
        !rt_l3_fits(out, DT_BF16, (uint64_t)N * (uint64_t)H * (uint64_t)D) ||
        rt_l3_overlap(op, out)) {
        RT_VLM_ERR("ERR_INVALID_ARG", "VLM_VIT_ATTN_UNPAD_BF16: dtype/shape/aliasing mismatch");
        return -1;
    }
    if (!rt_vlm_ensure_module(st, errcode, errbuf, errsz)) return -1;
    CUdeviceptr pop = op->dev_ptr, pout = out->dev_ptr;
    uint32_t uN = (uint32_t)N, uH = (uint32_t)H, uD = (uint32_t)D, uDp = (uint32_t)Dp;
    void *params[] = {&pop, &pout, &uN, &uH, &uD, &uDp};
    return rt_vlm_launch(st, RT_VLM_FN_VIT_ATTN_UNPAD, (unsigned)uN, (unsigned)uH, 128u, params,
                         errcode, errbuf, errsz);
}

/* VLM_MROPE_GATHER pos_3d cos_tab sin_tab cos_out sin_out S half max_ctx sec_h sec_w */
static int rt_vlm_mrope_gather(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *pos, *ct, *stb, *co, *so;
    int S = 0, half = 0, mctx = 0, sh = 0, sw = 0;
    if (!rt_parse_int(a[5], &S) || !rt_parse_int(a[6], &half) || !rt_parse_int(a[7], &mctx) ||
        !rt_parse_int(a[8], &sh) || !rt_parse_int(a[9], &sw) ||
        S < 1 || half < 1 || mctx < 1 || sh < 0 || sw < 0 || sh > half || sw > half || S > 65535 || half > 2048 ||
        !rt_l3_slot(st, a[0], false, &pos) || !rt_l3_slot(st, a[1], false, &ct) ||
        !rt_l3_slot(st, a[2], false, &stb) || !rt_l3_slot(st, a[3], false, &co) ||
        !rt_l3_slot(st, a[4], false, &so)) {
        RT_VLM_ERR("ERR_INVALID_ARG", "VLM_MROPE_GATHER expects pos_3d cos_tab sin_tab cos_out sin_out S half max_ctx sec_h sec_w");
        return -1;
    }
    if (!rt_l3_fits(pos, DT_I32, 3u * (uint64_t)S) ||
        !rt_l3_fits(ct, DT_F32, (uint64_t)mctx * (uint64_t)half) ||
        !rt_l3_fits(stb, DT_F32, (uint64_t)mctx * (uint64_t)half) ||
        !rt_l3_fits(co, DT_F32, (uint64_t)S * (uint64_t)half) ||
        !rt_l3_fits(so, DT_F32, (uint64_t)S * (uint64_t)half) ||
        rt_l3_overlap(co, so) || rt_l3_overlap(co, ct) || rt_l3_overlap(co, stb) || rt_l3_overlap(co, pos) ||
        rt_l3_overlap(so, ct) || rt_l3_overlap(so, stb) || rt_l3_overlap(so, pos)) {
        RT_VLM_ERR("ERR_INVALID_ARG", "VLM_MROPE_GATHER: dtype/shape/aliasing mismatch");
        return -1;
    }
    if (!rt_vlm_ensure_module(st, errcode, errbuf, errsz)) return -1;
    CUdeviceptr pp = pos->dev_ptr, pct = ct->dev_ptr, pst = stb->dev_ptr, pco = co->dev_ptr, pso = so->dev_ptr;
    uint32_t uS = (uint32_t)S, uh = (uint32_t)half, um = (uint32_t)mctx, ush = (uint32_t)sh, usw = (uint32_t)sw;
    void *params[] = {&pp, &pct, &pst, &pco, &pso, &uS, &uh, &um, &ush, &usw};
    return rt_vlm_launch(st, RT_VLM_FN_MROPE_GATHER, (unsigned)uS, 1u, 128u, params, errcode, errbuf, errsz);
}

/* VLM_SCATTER_BF16 dst src indices K S D mode */
static int rt_vlm_scatter_bf16(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *dst, *src, *idx;
    int K = 0, S = 0, D = 0, mode = 0;
    if (!rt_parse_int(a[3], &K) || !rt_parse_int(a[4], &S) ||
        !rt_parse_int(a[5], &D) || !rt_parse_int(a[6], &mode) ||
        K < 1 || S < 1 || D < 1 || (mode != 0 && mode != 1) || K > 65535 || D > 16384 ||
        !rt_l3_slot(st, a[0], false, &dst) || !rt_l3_slot(st, a[1], false, &src) ||
        !rt_l3_slot(st, a[2], false, &idx)) {
        RT_VLM_ERR("ERR_INVALID_ARG", "VLM_SCATTER_BF16 expects dst src indices K S D mode(0|1)");
        return -1;
    }
    if (!rt_l3_fits(dst, DT_BF16, (uint64_t)S * (uint64_t)D) ||
        !rt_l3_fits(src, DT_BF16, (uint64_t)K * (uint64_t)D) ||
        !rt_l3_fits(idx, DT_I32, (uint64_t)K) ||
        rt_l3_overlap(dst, src) || rt_l3_overlap(dst, idx)) {
        RT_VLM_ERR("ERR_INVALID_ARG", "VLM_SCATTER_BF16: dtype/shape/aliasing mismatch");
        return -1;
    }
    if (!rt_vlm_ensure_module(st, errcode, errbuf, errsz)) return -1;
    CUdeviceptr pd = dst->dev_ptr, ps = src->dev_ptr, pi = idx->dev_ptr;
    uint32_t uK = (uint32_t)K, uS = (uint32_t)S, uD = (uint32_t)D, um = (uint32_t)mode;
    void *params[] = {&pd, &ps, &pi, &uK, &uS, &uD, &um};
    return rt_vlm_launch(st, RT_VLM_FN_SCATTER, (unsigned)uK, 1u, 256u, params, errcode, errbuf, errsz);
}

/* VLM_ROPE_GATHER_DELTA pos deltas cos_tab sin_tab cos_rows sin_rows B half max_ctx */
static int rt_vlm_rope_gather_delta(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *pos, *del, *ct, *stb, *cr, *sr;
    int B = 0, half = 0, mctx = 0;
    if (!rt_parse_int(a[6], &B) || !rt_parse_int(a[7], &half) || !rt_parse_int(a[8], &mctx) ||
        B < 1 || B > 65535 || half < 1 || half > 2048 || mctx < 1 ||
        !rt_l3_slot(st, a[0], false, &pos) || !rt_l3_slot(st, a[1], false, &del) ||
        !rt_l3_slot(st, a[2], false, &ct) || !rt_l3_slot(st, a[3], false, &stb) ||
        !rt_l3_slot(st, a[4], false, &cr) || !rt_l3_slot(st, a[5], false, &sr)) {
        RT_VLM_ERR("ERR_INVALID_ARG", "VLM_ROPE_GATHER_DELTA expects pos deltas cos_tab sin_tab cos_rows sin_rows B half max_ctx");
        return -1;
    }
    if (!rt_l3_fits(pos, DT_I32, (uint64_t)B) || !rt_l3_fits(del, DT_I32, (uint64_t)B) ||
        !rt_l3_fits(ct, DT_F32, (uint64_t)mctx * (uint64_t)half) ||
        !rt_l3_fits(stb, DT_F32, (uint64_t)mctx * (uint64_t)half) ||
        !rt_l3_fits(cr, DT_F32, (uint64_t)B * (uint64_t)half) ||
        !rt_l3_fits(sr, DT_F32, (uint64_t)B * (uint64_t)half) ||
        rt_l3_overlap(cr, sr) || rt_l3_overlap(cr, ct) || rt_l3_overlap(cr, stb) || rt_l3_overlap(cr, pos) ||
        rt_l3_overlap(cr, del) || rt_l3_overlap(sr, ct) || rt_l3_overlap(sr, stb) || rt_l3_overlap(sr, pos) ||
        rt_l3_overlap(sr, del)) {
        RT_VLM_ERR("ERR_INVALID_ARG", "VLM_ROPE_GATHER_DELTA: dtype/shape/aliasing mismatch");
        return -1;
    }
    if (!rt_vlm_ensure_module(st, errcode, errbuf, errsz)) return -1;
    CUdeviceptr pp = pos->dev_ptr, pd = del->dev_ptr, pct = ct->dev_ptr, pst = stb->dev_ptr;
    CUdeviceptr pcr = cr->dev_ptr, psr = sr->dev_ptr;
    uint32_t uB = (uint32_t)B, uh = (uint32_t)half, um = (uint32_t)mctx;
    void *params[] = {&pp, &pd, &pct, &pst, &pcr, &psr, &uB, &uh, &um};
    return rt_vlm_launch(st, RT_VLM_FN_ROPE_GATHER_DELTA, (unsigned)uB, 1u, 128u, params, errcode, errbuf, errsz);
}

/* VLM_ADD_BF16 a b dst N */
static int rt_vlm_add_bf16(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *sa, *sb, *sd;
    int N = 0;
    if (!rt_parse_int(a[3], &N) || N < 1 ||
        !rt_l3_slot(st, a[0], false, &sa) || !rt_l3_slot(st, a[1], false, &sb) ||
        !rt_l3_slot(st, a[2], false, &sd)) {
        RT_VLM_ERR("ERR_INVALID_ARG", "VLM_ADD_BF16 expects a b dst N");
        return -1;
    }
    if (!rt_l3_fits(sa, DT_BF16, (uint64_t)N) || !rt_l3_fits(sb, DT_BF16, (uint64_t)N) ||
        !rt_l3_fits(sd, DT_BF16, (uint64_t)N)) {
        RT_VLM_ERR("ERR_INVALID_ARG", "VLM_ADD_BF16: dtype/shape mismatch");
        return -1;
    }
    if (!rt_vlm_ensure_module(st, errcode, errbuf, errsz)) return -1;
    CUdeviceptr pa = sa->dev_ptr, pb = sb->dev_ptr, pd = sd->dev_ptr;
    uint32_t uN = (uint32_t)N;
    unsigned gx = (unsigned)(((uint64_t)uN + 255u) / 256u);
    void *params[] = {&pa, &pb, &pd, &uN};
    return rt_vlm_launch(st, RT_VLM_FN_ADD_BF16, gx, 1u, 256u, params, errcode, errbuf, errsz);
}

/* VLM_PREFILL_QKNORM_MROPE_KV_BF16 qkv qnw knw cos sin slots qo ko vo kc vc S Hq Hkv D bs eps */
static int rt_vlm_prefill_qknorm_mrope_kv(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *qkv, *qnw, *knw, *cm, *sm, *slots, *qo, *ko, *vo, *kc, *vc;
    int S = 0, Hq = 0, Hkv = 0, D = 0, bs = 0;
    char *end = NULL;
    double eps = strtod(a[16], &end);
    if (!rt_parse_int(a[11], &S) || !rt_parse_int(a[12], &Hq) || !rt_parse_int(a[13], &Hkv) ||
        !rt_parse_int(a[14], &D) || !rt_parse_int(a[15], &bs) ||
        S < 1 || Hq < 1 || Hkv < 1 || D < 2 || (D & 1) || bs < 1 ||
        S > 65535 || Hq > 1024 || Hkv > 1024 || D > 4096 || bs > 1024 ||
        !end || *end || !isfinite(eps) || eps < 0.0 ||
        !rt_l3_slot(st, a[0], false, &qkv) || !rt_l3_slot(st, a[1], true, &qnw) ||
        !rt_l3_slot(st, a[2], true, &knw) || !rt_l3_slot(st, a[3], false, &cm) ||
        !rt_l3_slot(st, a[4], false, &sm) || !rt_l3_slot(st, a[5], false, &slots) ||
        !rt_l3_slot(st, a[6], false, &qo) || !rt_l3_slot(st, a[7], false, &ko) ||
        !rt_l3_slot(st, a[8], false, &vo) || !rt_l3_slot(st, a[9], false, &kc) ||
        !rt_l3_slot(st, a[10], false, &vc)) {
        RT_VLM_ERR("ERR_INVALID_ARG",
                   "VLM_PREFILL_QKNORM_MROPE_KV_BF16 expects qkv qnw knw cos sin slots qo ko vo kc vc S Hq Hkv D bs eps");
        return -1;
    }
    uint64_t nheads = (uint64_t)Hq + 2u * (uint64_t)Hkv;
    uint64_t blk_elems = (uint64_t)Hkv * (uint64_t)bs * (uint64_t)D;
    if (!rt_l3_fits(qkv, DT_BF16, (uint64_t)S * nheads * (uint64_t)D) ||
        (qnw && !rt_l3_fits(qnw, DT_BF16, (uint64_t)D)) ||
        (knw && !rt_l3_fits(knw, DT_BF16, (uint64_t)D)) ||
        !rt_l3_fits(cm, DT_F32, (uint64_t)S * (uint64_t)(D / 2)) ||
        !rt_l3_fits(sm, DT_F32, (uint64_t)S * (uint64_t)(D / 2)) ||
        !rt_l3_fits(slots, DT_I32, (uint64_t)S) ||
        !rt_l3_fits(qo, DT_BF16, (uint64_t)Hq * (uint64_t)S * (uint64_t)D) ||
        !rt_l3_fits(ko, DT_BF16, (uint64_t)Hkv * (uint64_t)S * (uint64_t)D) ||
        !rt_l3_fits(vo, DT_BF16, (uint64_t)Hkv * (uint64_t)S * (uint64_t)D) ||
        kc->dtype != DT_BF16 || vc->dtype != DT_BF16 || kc->numel != vc->numel ||
        kc->numel == 0 || ((uint64_t)kc->numel % blk_elems) != 0) {
        RT_VLM_ERR("ERR_INVALID_ARG", "VLM_PREFILL_QKNORM_MROPE_KV_BF16: dtype or shape mismatch");
        return -1;
    }
    uint64_t nblocks = (uint64_t)kc->numel / blk_elems;
    uint64_t nslots64 = nblocks * (uint64_t)bs;
    if (nslots64 > 0x7fffffffULL) {
        RT_VLM_ERR("ERR_INVALID_ARG", "VLM_PREFILL_QKNORM_MROPE_KV_BF16: slot overflow");
        return -1;
    }
    const RtSlot *outs[] = {qo, ko, vo, kc, vc};
    const RtSlot *ins[] = {qkv, qnw, knw, cm, sm, slots};
    for (int i = 0; i < 5; ++i) {
        for (int j = i + 1; j < 5; ++j)
            if (rt_l3_overlap(outs[i], outs[j])) {
                RT_VLM_ERR("ERR_INVALID_ARG", "VLM_PREFILL_QKNORM_MROPE_KV_BF16: outputs must be distinct");
                return -1;
            }
        for (int j = 0; j < 6; ++j)
            if (rt_l3_overlap(outs[i], ins[j])) {
                RT_VLM_ERR("ERR_INVALID_ARG", "VLM_PREFILL_QKNORM_MROPE_KV_BF16: outputs must not overlap inputs");
                return -1;
            }
    }
    if (!rt_vlm_ensure_module(st, errcode, errbuf, errsz)) return -1;
    CUdeviceptr pqkv = qkv->dev_ptr, pqnw = qnw ? qnw->dev_ptr : 0, pknw = knw ? knw->dev_ptr : 0;
    CUdeviceptr pcm = cm->dev_ptr, psm = sm->dev_ptr, psl = slots->dev_ptr;
    CUdeviceptr pqo = qo->dev_ptr, pko = ko->dev_ptr, pvo = vo->dev_ptr, pkc = kc->dev_ptr, pvc = vc->dev_ptr;
    uint32_t uS = (uint32_t)S, uHq = (uint32_t)Hq, uHkv = (uint32_t)Hkv, uD = (uint32_t)D;
    uint32_t ubs = (uint32_t)bs, unslots = (uint32_t)nslots64;
    float feps = (float)eps;
    uint64_t warps = (uint64_t)uS * nheads;
    unsigned gx = (unsigned)((warps + 3u) / 4u);
    void *params[] = {&pqkv, &pqnw, &pknw, &pcm, &psm, &psl, &pqo, &pko, &pvo, &pkc, &pvc,
                      &uS, &uHq, &uHkv, &uD, &ubs, &unslots, &feps};
    return rt_vlm_launch(st, RT_VLM_FN_PREFILL_QKNORM_MROPE_KV, gx, 1u, 128u, params, errcode, errbuf, errsz);
}

/* VLM_FLASH_FWD_D80 q k v o lse norm B Hq Hkv Sq Sk scale causal [tok72|bshd]
 * D=80 BF16 Tensor-Core FlashAttention-2 forward for ViT (D_h=72, padded to 80).
 * bshd=0: BHSD [B*H, S, 80]; bshd=1: BSHD [B, S, H, 80]; bshd=2 (tok72): BHSD in -> [B*Sq, Hq*72] out. */
static int rt_vlm_flash_fwd_d80(RtState *st, char **a, int bshd, char *errcode, char *errbuf, size_t errsz) {
    if (!st->cu.vlm_flash_d80_fn) {
        RT_VLM_ERR("ERR_UNSUPPORTED", "VLM_FLASH_FWD_D80: call VLM_PREPARE first");
        if (st->cu.is_capturing) rt_cgraph_mark_failed(st);
        return -1;
    }
    RtSlot *sq = NULL, *sk = NULL, *sv = NULL, *so = NULL, *slse = NULL, *snorm = NULL;
    int B = 0, Hq = 0, Hkv = 0, Sq = 0, Sk = 0, causal = 0;
    float scale = 0.0f;
    char *scale_end = NULL;
    uint64_t h_q = 0, h_k = 0, h_v = 0, h_o = 0, h_lse = 0, h_norm = 0;
    /* Parse scalar args first (before any overflow-prone arithmetic). */
    if (!rt_parse_int(a[6], &B) || !rt_parse_int(a[7], &Hq) || !rt_parse_int(a[8], &Hkv) ||
        !rt_parse_int(a[9], &Sq) || !rt_parse_int(a[10], &Sk) ||
        a[11][0] == '\0' || isspace((unsigned char)a[11][0]) ||
        (scale = strtof(a[11], &scale_end), scale_end == a[11] || *scale_end != '\0' ||
         !isfinite(scale) || !(scale > 0.0f) || !isfinite(scale * 1.4426950408889634f)) ||
        !rt_parse_int(a[12], &causal) ||
        B < 1 || Hq < 1 || Hkv < 1 || Sq < 1 || Sk < 1 ||
        Sq > 16777215 || Sk > 16777215 || (causal != 0 && causal != 1) ||
        Hq < Hkv || (Hq % Hkv) != 0 || (int64_t)B * Hq > 65535) {
        RT_VLM_ERR("ERR_INVALID_ARG", "VLM_FLASH_FWD_D80 expects q k v o lse norm B Hq Hkv Sq Sk scale(>0) causal [tok72|bshd]");
        if (st->cu.is_capturing) rt_cgraph_mark_failed(st);
        return -1;
    }
    /* Parse and resolve slot handles (all must be CUDA device slots). */
    if (!rt_parse_u64(a[0], &h_q) || !rt_parse_u64(a[1], &h_k) ||
        !rt_parse_u64(a[2], &h_v) || !rt_parse_u64(a[3], &h_o) ||
        !rt_parse_u64(a[4], &h_lse) || !rt_parse_u64(a[5], &h_norm) ||
        !rt_l3_slot(st, a[0], false, &sq) || !rt_l3_slot(st, a[1], false, &sk) ||
        !rt_l3_slot(st, a[2], false, &sv) || !rt_l3_slot(st, a[3], false, &so) ||
        !rt_l3_slot(st, a[4], false, &slse)) {
        RT_VLM_ERR("ERR_INVALID_ARG", "VLM_FLASH_FWD_D80: invalid or stale slot handle");
        if (st->cu.is_capturing) rt_cgraph_mark_failed(st);
        return -1;
    }
    /* [C1] Resolve norm handle (0 = no normalizer, else must be valid CUDA f32 slot). */
    if (h_norm != 0) {
        if (!rt_l3_slot(st, a[5], false, &snorm) || !snorm) {
            RT_VLM_ERR("ERR_STALE_HANDLE", "VLM_FLASH_FWD_D80: stale norm handle");
            if (st->cu.is_capturing) rt_cgraph_mark_failed(st);
            return -1;
        }
        if (snorm->dtype != DT_F32 || snorm->numel < (int64_t)2 * B * Hq * Sq) {
            RT_VLM_ERR("ERR_INVALID_ARG", "VLM_FLASH_FWD_D80: norm must be f32 with >= 2*B*Hq*Sq elements");
            if (st->cu.is_capturing) rt_cgraph_mark_failed(st);
            return -1;
        }
    }
    /* [C2] Overflow-safe bounds, then validate dtypes, shapes, alignment, and non-overlap. */
    int64_t qn = (int64_t)B * Hq * Sq * 80, kn = (int64_t)B * Hkv * Sk * 80;
    int64_t on = (bshd == 2) ? ((int64_t)B * Hq * Sq * 72) : qn;
    int64_t lsen = (int64_t)B * Hq * Sq;
    if (sq->dtype != DT_BF16 || sk->dtype != DT_BF16 || sv->dtype != DT_BF16 || so->dtype != DT_BF16 ||
        slse->dtype != DT_F32 || sq->numel < qn || sk->numel < kn || sv->numel < kn ||
        so->numel < on || slse->numel < lsen ||
        ((sq->dev_ptr | sk->dev_ptr | sv->dev_ptr) & 15u) ||
        ((so->dev_ptr | slse->dev_ptr | (snorm ? snorm->dev_ptr : 0u)) & 3u)) {
        RT_VLM_ERR("ERR_INVALID_ARG", "VLM_FLASH_FWD_D80: dtype/shape/alignment mismatch (need bf16 q/k/v/o, f32 lse)");
        if (st->cu.is_capturing) rt_cgraph_mark_failed(st);
        return -1;
    }
    if (rt_l3_overlap(so, sq) || rt_l3_overlap(so, sk) || rt_l3_overlap(so, sv) || rt_l3_overlap(so, slse) ||
        rt_l3_overlap(slse, sq) || rt_l3_overlap(slse, sk) || rt_l3_overlap(slse, sv) ||
        (snorm && (rt_l3_overlap(snorm, sq) || rt_l3_overlap(snorm, sk) || rt_l3_overlap(snorm, sv) ||
                   rt_l3_overlap(snorm, so) || rt_l3_overlap(snorm, slse)))) {
        RT_VLM_ERR("ERR_INVALID_ARG", "VLM_FLASH_FWD_D80: outputs must not alias inputs or each other");
        if (st->cu.is_capturing) rt_cgraph_mark_failed(st);
        return -1;
    }
    int64_t grid_y = (int64_t)B * Hq;
    /* [C4] Pin handles for CUDA Graph capture. */
    if (st->cu.is_capturing) {
        uint64_t hs[6];
        int nh = 0;
        hs[nh++] = h_q; hs[nh++] = h_k; hs[nh++] = h_v;
        hs[nh++] = h_o; hs[nh++] = h_lse;
        if (snorm) hs[nh++] = h_norm;
        if (!rt_cuda_flash_capture_slots(st, hs, nh, errcode, errbuf, errsz)) {
            rt_cgraph_mark_failed(st);
            return -1;
        }
    }
    int groups = Hq / Hkv;
    CUdeviceptr pq = sq->dev_ptr, pk = sk->dev_ptr, pv = sv->dev_ptr, po = so->dev_ptr;
    CUdeviceptr plse = slse->dev_ptr;
    CUdeviceptr pnorm = snorm ? snorm->dev_ptr : (CUdeviceptr)0;
    unsigned gy = (unsigned)grid_y;
    bool use_bm128 = st->cu.vlm_flash_d80_bm128_fn != NULL && causal == 0 && groups == 1 &&
                     (bshd == 0 || bshd == 2) && Sq >= 1024;
    CUresult r;
    if (use_bm128) {
        int out_tok72 = (bshd == 2) ? 1 : 0;
        void *params[] = {&pq, &pk, &pv, &po, &plse, &Sq, &Sk, &Hq, &scale, &pnorm, &out_tok72};
        unsigned gx = (unsigned)((Sq + 127) / 128);
        r = st->cu.cuLaunchKernel(st->cu.vlm_flash_d80_bm128_fn, gx, gy, 1u, 256u, 1u, 1u,
                                  RT_VLM_D80_SMEM_BM128, st->cu.stream, params, NULL);
    } else {
        void *params[] = {&pq, &pk, &pv, &po, &plse, &Sq, &Sk, &Hq, &groups, &scale, &causal, &pnorm, &bshd};
        unsigned gx = (unsigned)((Sq + 63) / 64);
        r = st->cu.cuLaunchKernel(st->cu.vlm_flash_d80_fn, gx, gy, 1u, 128u, 1u, 1u,
                                  RT_VLM_D80_SMEM_BM64, st->cu.stream, params, NULL);
    }
    if (r != CUDA_SUCCESS) {
        if (st->cu.is_capturing) rt_cgraph_mark_failed(st);
        RT_VLM_ERR("ERR_CUDA", "VLM_FLASH_FWD_D80 launch failed: %d", (int)r);
        return -1;
    }
    st->cuda_launches++;
    return 1;
}

/* Returns 1 handled OK, -1 handled error, 0 not a VLM_ verb. */
static int rt_cuda_vlm_try_dispatch(RtState *st, const char *verb, char **toks, int ntoks,
                                    char *payload, size_t psz, char *errcode, char *errbuf, size_t errsz) {
    (void)psz;
    if (strncmp(verb, "VLM_", 4) != 0) return 0;
    payload[0] = '\0';
    static const struct { const char *name; int nargs; } verbs[] = {
        {"VLM_PREPARE", 0},
        {"VLM_PATCHIFY_RGB_BF16", 7},
        {"VLM_ADD_POS_EMBED_BF16", 8},
        {"VLM_VIT_ROPE_TABLE", 8},
        {"VLM_VIT_QKV_ROPE_PAD_BF16", 10},
        {"VLM_VIT_ATTN_UNPAD_BF16", 6},
        {"VLM_MROPE_GATHER", 10},
        {"VLM_SCATTER_BF16", 7},
        {"VLM_ROPE_GATHER_DELTA", 9},
        {"VLM_ADD_BF16", 4},
        {"VLM_PREFILL_QKNORM_MROPE_KV_BF16", 17},
        {"VLM_FLASH_FWD_D80", 13},
    };
    int vi = -1;
    for (int i = 0; i < (int)(sizeof(verbs) / sizeof(verbs[0])); ++i) {
        if (strcmp(verb, verbs[i].name) == 0) vi = i;
    }
    if (vi < 0) {
        RT_VLM_ERR("ERR_PARSE", "unknown VLM verb");
        return -1;
    }
    int d80_bshd = 0;
    bool d80_opt = false;
    if (vi == 11 && ntoks == 3 + 14) {
        if (strcmp(toks[3 + 13], "tok72") == 0) { d80_bshd = 2; d80_opt = true; }
        else if (strcmp(toks[3 + 13], "bshd") == 0) { d80_bshd = 1; d80_opt = true; }
    }
    if (ntoks != 3 + verbs[vi].nargs && !d80_opt) {
        RT_VLM_ERR("ERR_PARSE", "%s expects %d arguments", verb, verbs[vi].nargs);
        return -1;
    }
    if (!rt_l3_supported(st)) {
        RT_VLM_ERR("ERR_UNSUPPORTED", "VLM kernels require an sm_80+ NVIDIA CUDA device");
        return -1;
    }
    char **a = toks + 3;
    switch (vi) {
        case 0:
            return rt_vlm_ensure_module(st, errcode, errbuf, errsz) &&
                   rt_q3_ensure_module(st, errcode, errbuf, errsz) &&
                   rt_l3_ensure_module(st, errcode, errbuf, errsz) &&
                   rt_w4t_ensure_module(st, errcode, errbuf, errsz) ? 1 : -1;
        case 1: return rt_vlm_patchify_rgb_bf16(st, a, errcode, errbuf, errsz);
        case 2: return rt_vlm_add_pos_embed_bf16(st, a, errcode, errbuf, errsz);
        case 3: return rt_vlm_vit_rope_table(st, a, errcode, errbuf, errsz);
        case 4: return rt_vlm_vit_qkv_rope_pad_bf16(st, a, errcode, errbuf, errsz);
        case 5: return rt_vlm_vit_attn_unpad_bf16(st, a, errcode, errbuf, errsz);
        case 6: return rt_vlm_mrope_gather(st, a, errcode, errbuf, errsz);
        case 7: return rt_vlm_scatter_bf16(st, a, errcode, errbuf, errsz);
        case 8: return rt_vlm_rope_gather_delta(st, a, errcode, errbuf, errsz);
        case 9: return rt_vlm_add_bf16(st, a, errcode, errbuf, errsz);
        case 10: return rt_vlm_prefill_qknorm_mrope_kv(st, a, errcode, errbuf, errsz);
        case 11: return rt_vlm_flash_fwd_d80(st, a, d80_bshd, errcode, errbuf, errsz);
        default: return -1;
    }
}

#endif /* ALIEN_ML_RT_CUDA_VLM_H */
