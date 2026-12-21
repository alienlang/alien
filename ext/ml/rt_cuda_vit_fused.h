#ifndef ALIEN_ML_RT_CUDA_VIT_FUSED_H
#define ALIEN_ML_RT_CUDA_VIT_FUSED_H

/* Fused Vision Transformer (ViT-B/16) kernel pack: patch extraction, fused residual / embedding +
 * LayerNorm, packed-QKV bidirectional attention (BF16 tensor cores and strict IEEE FP32 FFMA) and
 * their training counterparts. Geometry is fixed by the model: 197 tokens (196 patches + CLS),
 * 12 heads of 64, hidden 768, 16x16x3 patches of 224x224 images.
 *
 * Verbs (tensor arguments are slot handles or "<handle>+<element offset>", "0" when absent):
 *   VIT_PREPARE                                   load the module (outside CUDA Graph capture)
 *   VIT_PATCHIFY img out B                        [B,3,224,224] -> [B*196, 768] patch rows
 *   VIT_LN a res rbias cls pos w beta xout y stats M eps embed
 *                                                 fused residual (or CLS/position embedding) + LayerNorm
 *   VIT_ATTN_FWD qkv out lse B [work]             softmax(q k^T / 8) v per image and head
 *   VIT_ATTN_BWD qkv o do lse dqkv work B         FlashAttention-2 style backward into packed dqkv
 *   VIT_LN_BWD dy x stats w dres dx dx2 dw db dbias work M
 *                                                 LayerNorm backward + residual grad + gamma/beta/bias sums
 *   VIT_COLSUM x out M N ld work                  deterministic column sums (bias gradients)
 *   VIT_EMBED_BWD dx0 dpos dcls dpe B             position / CLS gradients and patch-row gradients
 *   VIT_TRANSPOSE src dst rows cols               2-D transpose (weight layout selection)
 *   VIT_ADAMW state lr b1 b2 eps wd K (p g m v shadow n) x K
 *                                                 multi-tensor AdamW (PyTorch op order) over K <= 32 tensors
 *   VIT_BIAS_GELU y bias u M N                    f32: u = gelu_tanh(y + bias) (u == y in-place allowed)
 *   VIT_DGELU_BGRAD upre bias du db work M N      f32: du *= dgelu_tanh(upre + bias?), db = colsum(du) (no atomics)
 *   VIT_GEMM a b d bias aux ws M N K ta tb epilogue
 *                                                 cuBLASLt GEMM, exhaustively tuned per shape, own workspace
 *
 * Pure-Alien PTX overlay (rt_cuda_vit_fused_ptx.h) is emitted at build time by
 * ext/ml/kernels/emit_ml_ptx.aln from ext/ml/kernels/emit_vit_fused*.aln
 * (PTX 7.0, sm_80+; 0 .local, 0 spills, 0 bytes stack frame on sm_80..sm_103a).
 */

#ifdef ALIEN_ML_HAVE_GENERATED_PTX
#include "rt_cuda_vit_fused_ptx.h"
#endif

/* ---------------------------------------------------------------------------------------------
 * Host side: module loading, argument validation and stream-ordered launches.
 * Every verb validates all slots before its first enqueue, is CUDA-Graph capturable once
 * VIT_PREPARE has loaded the module outside capture, and writes only its declared outputs.
 * --------------------------------------------------------------------------------------------- */

#define VT_TOK 197
#define VT_PATCHES 196
#define VT_HID 768
#define VT_QKVW 2304
#define VT_HEADS 12
#define VT_IMGPIX (3 * 224 * 224)
#define VT_F32_ATTN_SMEM (12800u * 4u)
#define VT_F32_BWD_SMEM (19776u * 4u)
#define VT_ERR(code, ...)                                         \
    do {                                                          \
        if (errcode) snprintf(errcode, 64, "%s", (code));           \
        if (errbuf && errsz) snprintf(errbuf, errsz, __VA_ARGS__);   \
    } while (0)

enum {
    VT_FN_PATCHIFY_BF16, VT_FN_PATCHIFY_F32,
    VT_FN_LN_BBB, VT_FN_LN_BFB, VT_FN_LN_FFF,
    VT_FN_EMBED_LN_BBB, VT_FN_EMBED_LN_BFB, VT_FN_EMBED_LN_FFF,
    VT_FN_ATTN_FWD_BF16, VT_FN_ATTN_FWD_F32,
    VT_FN_DELTA_BF16, VT_FN_DELTA_F32, VT_FN_DQ_BF16, VT_FN_DQ_F32,
    VT_FN_ATTN_BWD_BF16, VT_FN_ATTN_BWD_F32,
    VT_FN_LN_BWD_BF16, VT_FN_LN_BWD_F32, VT_FN_PART_REDUCE, VT_FN_COLSUM_BF16, VT_FN_COLSUM_F32,
    VT_FN_EMBED_BWD_BF16, VT_FN_EMBED_BWD_F32,
    VT_FN_TRANSPOSE_BF16, VT_FN_TRANSPOSE_F32, VT_FN_DQ_REDUCE4_F32, VT_FN_ADAMW_MT, VT_FN_ATTN_FWD_F32_R32, VT_FN_ATTN_FWD_F32_SPLIT, VT_FN_ATTN_COMBINE_F32,
    VT_FN_BIAS_GELU_F32, VT_FN_DGELU_BGRAD_F32,
    VT_FN_COUNT
};
_Static_assert(VT_FN_COUNT <= RT_VIT_MAX_FNS, "ViT function table fits the session state");

static const char *const rt_vit_fn_names[VT_FN_COUNT] = {
    "vit_patchify_bf16", "vit_patchify_f32",
    "vit_ln_bbb", "vit_ln_bfb", "vit_ln_fff",
    "vit_embed_ln_bbb", "vit_embed_ln_bfb", "vit_embed_ln_fff",
    "vit_attn_fwd_bf16", "vit_attn_fwd_f32",
    "vit_attn_delta_bf16", "vit_attn_delta_f32", "vit_dq_finalize_bf16", "vit_dq_finalize_f32",
    "vit_attn_bwd_bf16", "vit_attn_bwd_f32",
    "vit_ln_bwd_bf16", "vit_ln_bwd_f32", "vit_part_reduce", "vit_colsum_bf16", "vit_colsum_f32",
    "vit_embed_bwd_bf16", "vit_embed_bwd_f32",
    "vit_transpose_bf16", "vit_transpose_f32", "vit_dq_reduce4_f32", "vit_adamw_mt", "vit_attn_fwd_f32_r32", "vit_attn_fwd_f32_split", "vit_attn_combine_f32",
    "vit_bias_gelu_f32", "vit_dgelu_bgrad_f32",
};

/* Loads the module and opts the FP32 attention kernel into its dynamic shared memory. Must run
 * outside stream capture; later calls are no-ops. */
static bool rt_vit_load(RtState *st, char *errcode, char *errbuf, size_t errsz) {
    if (st->cu.vit_mod) return true;
    if (!st->is_cuda || !st->cu.loaded) {
        VT_ERR("ERR_NO_CUDA", "ViT kernels need a CUDA session");
        return false;
    }
    /* The PTX targets sm_80 (cp.async, ldmatrix, bf16 mma.sync); mock drivers cannot load it. */
    if (st->cu.is_mock || strncmp(st->sm_arch, "sm_", 3) != 0 || strtoul(st->sm_arch + 3, NULL, 10) < 80) {
        VT_ERR("ERR_UNSUPPORTED", "ViT kernels need a real sm_80+ CUDA device (have %s%s)", st->sm_arch,
               st->cu.is_mock ? ", mock driver" : "");
        return false;
    }
    if (st->cu.is_capturing) {
        VT_ERR("ERR_INVALID_ARG", "run VIT_PREPARE before CUDA Graph capture");
        return false;
    }
#ifndef ALIEN_ML_HAVE_GENERATED_PTX
    VT_ERR("ERR_NO_CUDA", "ViT kernels built without generated PTX overlay");
    return false;
#else
    CUmodule mod = NULL;
    CUfunction fn[VT_FN_COUNT];
    CUresult r = st->cu.cuModuleLoadDataEx(&mod, RT_CUDA_VIT_PTX, 0, NULL, NULL);
    if (r != CUDA_SUCCESS || !mod) {
        VT_ERR("ERR_CUDA", "cuModuleLoadDataEx(vit) failed: %d", (int)r);
        return false;
    }
    for (int i = 0; i < VT_FN_COUNT; ++i) {
        r = st->cu.cuModuleGetFunction(&fn[i], mod, rt_vit_fn_names[i]);
        if (r != CUDA_SUCCESS) {
            st->cu.cuModuleUnload(mod);
            VT_ERR("ERR_CUDA", "cuModuleGetFunction(%s) failed: %d", rt_vit_fn_names[i], (int)r);
            return false;
        }
    }
    typedef CUresult (*SetAttr)(CUfunction, int, int);
    void *sym = st->cu.dl_handle ? dlsym(st->cu.dl_handle, "cuFuncSetAttribute") : NULL;
    SetAttr set_attr = NULL;
    memcpy(&set_attr, &sym, sizeof(set_attr));
    /* 8 = CU_FUNC_ATTRIBUTE_MAX_DYNAMIC_SHARED_SIZE_BYTES */
    if (!set_attr || set_attr(fn[VT_FN_ATTN_FWD_F32], 8, (int)VT_F32_ATTN_SMEM) != CUDA_SUCCESS ||
        set_attr(fn[VT_FN_ATTN_FWD_F32_R32], 8, (int)VT_F32_ATTN_SMEM) != CUDA_SUCCESS ||
        set_attr(fn[VT_FN_ATTN_FWD_F32_SPLIT], 8, (int)VT_F32_ATTN_SMEM) != CUDA_SUCCESS ||
        set_attr(fn[VT_FN_ATTN_BWD_F32], 8, (int)VT_F32_BWD_SMEM) != CUDA_SUCCESS) {
        st->cu.cuModuleUnload(mod);
        VT_ERR("ERR_CUDA", "cuFuncSetAttribute(vit FP32 attention dynamic shared memory) failed");
        return false;
    }
    memcpy(st->cu.vit_fn, fn, sizeof(fn));
    st->cu.vit_mod = mod;
    return true;
#endif
}

/* Unloads the module after every graph that references it has been destroyed. */
static void rt_vit_gemm_free(RtState *st);
static void rt_cuda_vit_teardown(RtState *st) {
    bool cap_blocked = st->cu.is_capturing || st->cu.capture_stuck;
    if (st->cu.vit_mod) {
        if (st->cu.loaded && !st->poisoned && !cap_blocked && st->cu.cuModuleUnload) {
            (void)st->cu.cuModuleUnload(st->cu.vit_mod);
        } else if (cap_blocked) {
            (void)rt_cublas_defer_stuck_handle((void *)st->cu.vit_mod);
        }
    }
    st->cu.vit_mod = NULL;
    memset(st->cu.vit_fn, 0, sizeof(st->cu.vit_fn));
}

/* Late teardown hook chained after the CUDA graph and stream drain (see rt_cleanup_all). */
static void rt_cuda_vit_chain_teardown(void *opaque) {
    RtState *st = opaque;
    st->cu.sampling_teardown = st->cu.vit_prior_teardown;
    st->cu.vit_prior_teardown = NULL;
    rt_cuda_vit_teardown(st);
    if (st->cu.sampling_teardown) st->cu.sampling_teardown(st);
}

static bool rt_vit_launch(RtState *st, int fn, unsigned gx, unsigned gy, unsigned gz, unsigned bx,
                          unsigned smem, void **params, char *errcode, char *errbuf, size_t errsz) {
    CUresult r = st->cu.cuLaunchKernel(st->cu.vit_fn[fn], gx, gy, gz, bx, 1u, 1u, smem, st->cu.stream,
                                       params, NULL);
    if (r != CUDA_SUCCESS) {
        rt_cgraph_mark_failed(st);
        VT_ERR("ERR_CUDA", "%s launch failed: %d", rt_vit_fn_names[fn], (int)r);
        return false;
    }
    st->cuda_launches++;
    return true;
}

/* Parses n tensor tokens starting at toks[first]. */
static bool rt_vit_args(RtState *st, char **toks, int first, int n, XfArg *a,
                        char *errcode, char *errbuf, size_t errsz) {
    for (int i = 0; i < n; ++i)
        if (!rt_xf_arg(st, toks[first + i], &a[i], errcode, errbuf, errsz)) return false;
    return true;
}

/* Every output must be 16-byte aligned for the vectorized kernels. */
static bool rt_vit_aligned(const XfArg *a, int n, char *errcode, char *errbuf, size_t errsz) {
    for (int i = 0; i < n; ++i) {
        if (a[i].present && (a[i].ptr & 15u)) {
            VT_ERR("ERR_INVALID_ARG", "ViT tensor %d is not 16-byte aligned", i);
            return false;
        }
    }
    return true;
}

/* VIT_PATCHIFY img out B: img [B,3,224,224] -> out [B*196, 768], both f32 or both bf16. */
static bool rt_vit_patchify(RtState *st, char **toks, int ntoks, char *errcode, char *errbuf, size_t errsz) {
    XfArg a[2];
    int b = 0;
    if (ntoks != 6 || !rt_vit_args(st, toks, 3, 2, a, errcode, errbuf, errsz) || !rt_xf_int(toks[5], 1, 65536, &b)) {
        VT_ERR("ERR_PARSE", "VIT_PATCHIFY img out B");
        return false;
    }
    int64_t nin = (int64_t)b * VT_IMGPIX, nout = (int64_t)b * VT_PATCHES * VT_HID;
    const XfArg *outs[] = {&a[1]}, *ins[] = {&a[0]};
    const int64_t no[] = {nout}, ni[] = {nin};
    if (!rt_xf_need(&a[0], true, XF_FLOAT, nin, "img", errcode, errbuf, errsz) ||
        !rt_xf_need(&a[1], true, XF_FLOAT, nout, "out", errcode, errbuf, errsz) ||
        !rt_vit_aligned(a, 2, errcode, errbuf, errsz) ||
        !rt_xf_check_disjoint("VIT_PATCHIFY", outs, no, 1, ins, ni, 1, errcode, errbuf, errsz)) return false;
    if (a[0].dt != a[1].dt) {
        VT_ERR("ERR_DTYPE", "VIT_PATCHIFY: img and out dtypes differ");
        return false;
    }
    CUdeviceptr pi = a[0].ptr, po = a[1].ptr;
    void *params[] = {&pi, &po, &b};
    unsigned grid = (unsigned)(((int64_t)b * VT_PATCHES * 96 + 255) / 256);
    return rt_vit_launch(st, a[0].dt == DT_BF16 ? VT_FN_PATCHIFY_BF16 : VT_FN_PATCHIFY_F32, grid, 1u, 1u, 256u,
                         0u, params, errcode, errbuf, errsz);
}

/* Picks the LayerNorm kernel for (a, residual, y) dtypes: bf16/bf16/bf16, bf16/f32/bf16, f32/f32/f32. */
static int rt_vit_ln_fn(const XfArg *a, const XfArg *res, const XfArg *xout, const XfArg *y, bool embed) {
    RtDtype tr = res->present ? res->dt : xout->present ? xout->dt : a->dt;
    if ((res->present && xout->present && res->dt != xout->dt)) return -1;
    int base = embed ? VT_FN_EMBED_LN_BBB : VT_FN_LN_BBB;
    if (a->dt == DT_BF16 && y->dt == DT_BF16 && tr == DT_BF16) return base;
    if (a->dt == DT_BF16 && y->dt == DT_BF16 && tr == DT_F32) return base + 1;
    if (a->dt == DT_F32 && y->dt == DT_F32 && tr == DT_F32) return base + 2;
    return -1;
}

/* VIT_LN a res rbias cls pos w beta xout y stats M eps embed
 * embed 0: xs = a + res + rbias; embed 1: xs = (token 0 ? cls : a[patch row]) + pos[token].
 * xout = xs (may be the exact res view), y = LayerNorm(xs) * w + beta, stats = (mean, rstd) per row. */
static bool rt_vit_ln(RtState *st, char **toks, int ntoks, char *errcode, char *errbuf, size_t errsz) {
    XfArg a[10];
    int m = 0, embed = 0;
    double eps = 0.0;
    if (ntoks != 16 || !rt_vit_args(st, toks, 3, 10, a, errcode, errbuf, errsz) ||
        !rt_xf_int(toks[13], 1, XF_MAX_DIM / VT_HID, &m) || !rt_xf_f64(toks[14], &eps) || !(eps > 0.0 && eps < 1.0) ||
        !rt_xf_int(toks[15], 0, 1, &embed)) {
        VT_ERR("ERR_PARSE", "VIT_LN a res rbias cls pos w beta xout y stats M eps embed");
        return false;
    }
    const XfArg *x = &a[0], *res = &a[1], *rb = &a[2], *cls = &a[3], *pos = &a[4], *w = &a[5], *bt = &a[6];
    const XfArg *xo = &a[7], *y = &a[8], *sts = &a[9];
    int64_t md = (int64_t)m * VT_HID;
    if (embed && (m % VT_TOK != 0 || res->present || rb->present || !cls->present || !pos->present)) {
        VT_ERR("ERR_INVALID_ARG", "VIT_LN embed: M must be B*197 with cls/pos and without res/rbias");
        return false;
    }
    if (!embed && (cls->present || pos->present)) {
        VT_ERR("ERR_INVALID_ARG", "VIT_LN: cls/pos are only valid with embed=1");
        return false;
    }
    int64_t na = embed ? (int64_t)(m / VT_TOK) * VT_PATCHES * VT_HID : md;
    if (!rt_xf_need(x, true, XF_FLOAT, na, "a", errcode, errbuf, errsz) ||
        !rt_xf_need(res, false, XF_FLOAT, md, "res", errcode, errbuf, errsz) ||
        !rt_xf_need(rb, false, XF_F32, VT_HID, "rbias", errcode, errbuf, errsz) ||
        !rt_xf_need(cls, false, XF_F32, VT_HID, "cls", errcode, errbuf, errsz) ||
        !rt_xf_need(pos, false, XF_F32, (int64_t)VT_TOK * VT_HID, "pos", errcode, errbuf, errsz) ||
        !rt_xf_need(w, true, XF_F32, VT_HID, "w", errcode, errbuf, errsz) ||
        !rt_xf_need(bt, true, XF_F32, VT_HID, "beta", errcode, errbuf, errsz) ||
        !rt_xf_need(xo, false, XF_FLOAT, md, "xout", errcode, errbuf, errsz) ||
        !rt_xf_need(y, true, XF_FLOAT, md, "y", errcode, errbuf, errsz) ||
        !rt_xf_need(sts, false, XF_F32, 2 * (int64_t)m, "stats", errcode, errbuf, errsz) ||
        !rt_vit_aligned(a, 10, errcode, errbuf, errsz)) return false;
    int fn = rt_vit_ln_fn(x, res, xo, y, embed != 0);
    if (fn < 0) {
        VT_ERR("ERR_DTYPE", "VIT_LN: dtypes (a, residual, y) must be bf16/bf16/bf16, bf16/f32/bf16 or f32/f32/f32");
        return false;
    }
    const int64_t np = (int64_t)VT_TOK * VT_HID;
    const XfArg *outs[] = {y, sts}, *ins[] = {x, res, rb, cls, pos, w, bt, xo};
    const int64_t no[] = {md, 2 * (int64_t)m}, ni[] = {na, md, VT_HID, VT_HID, np, VT_HID, VT_HID, md};
    const XfArg *outs2[] = {xo}, *ins2[] = {x, rb, cls, pos, w, bt};
    const int64_t no2[] = {md}, ni2[] = {na, VT_HID, VT_HID, np, VT_HID, VT_HID};
    if (!rt_xf_check_disjoint("VIT_LN", outs, no, 2, ins, ni, 8, errcode, errbuf, errsz) ||
        !rt_xf_check_disjoint("VIT_LN", outs2, no2, 1, ins2, ni2, 6, errcode, errbuf, errsz) ||
        !rt_xf_check_exact_alias("VIT_LN", xo, md, res, md, true, errcode, errbuf, errsz)) return false;
    CUdeviceptr p[10];
    for (int i = 0; i < 10; ++i) p[i] = rt_xf_p(&a[i]);
    float feps = (float)eps;
    void *params[] = {&p[0], &p[1], &p[2], &p[3], &p[4], &p[5], &p[6], &p[7], &p[8], &p[9], &m, &feps};
    return rt_vit_launch(st, fn, (unsigned)((m + 7) / 8), 1u, 1u, 256u, 0u, params, errcode, errbuf, errsz);
}

/* f32 elements of the optional VIT_ATTN_FWD split-key workspace: 3 partial output planes + 3 (m, l) planes. */
static int64_t rt_vit_split_work(int b) {
    return 3 * ((int64_t)b * VT_TOK * VT_HID + 2 * (int64_t)b * VT_HEADS * VT_TOK);
}

/* VIT_ATTN_FWD qkv out lse B [work]: bidirectional softmax(q k^T / 8) v per (image, head) over packed
 * [B*197, 2304] rows; bf16 uses tensor cores, f32 is strict FFMA. lse (optional f32 [B*12*197]) holds
 * the row log-sum-exp (log2 units for bf16, natural log for f32) for the backward pass. With an f32
 * work slot of rt_vit_split_work(B) elements and B <= 2, FP32 splits the keys three ways across CTAs
 * and merges the partials (small batches are latency-bound). */
static bool rt_vit_attn_fwd(RtState *st, char **toks, int ntoks, char *errcode, char *errbuf, size_t errsz) {
    XfArg a[4];
    int b = 0;
    memset(a, 0, sizeof(a));
    if ((ntoks != 7 && ntoks != 8) || !rt_vit_args(st, toks, 3, 3, a, errcode, errbuf, errsz) ||
        !rt_xf_int(toks[6], 1, 65535, &b) || (ntoks == 8 && !rt_xf_arg(st, toks[7], &a[3], errcode, errbuf, errsz))) {
        VT_ERR("ERR_PARSE", "VIT_ATTN_FWD qkv out lse B [work]");
        return false;
    }
    int64_t nq = (int64_t)b * VT_TOK * VT_QKVW, no_ = (int64_t)b * VT_TOK * VT_HID, nl = (int64_t)b * VT_HEADS * VT_TOK;
    int64_t nw = rt_vit_split_work(b);
    const XfArg *outs[] = {&a[1], &a[2], &a[3]}, *ins[] = {&a[0]};
    const int64_t no[] = {no_, nl, nw}, ni[] = {nq};
    if (!rt_xf_need(&a[0], true, XF_FLOAT, nq, "qkv", errcode, errbuf, errsz) ||
        !rt_xf_need(&a[1], true, XF_FLOAT, no_, "out", errcode, errbuf, errsz) ||
        !rt_xf_need(&a[2], false, XF_F32, nl, "lse", errcode, errbuf, errsz) ||
        !rt_xf_need(&a[3], false, XF_F32, nw, "work", errcode, errbuf, errsz) ||
        !rt_vit_aligned(a, 4, errcode, errbuf, errsz) ||
        !rt_xf_check_disjoint("VIT_ATTN_FWD", outs, no, 3, ins, ni, 1, errcode, errbuf, errsz)) return false;
    if (a[0].dt != a[1].dt) {
        VT_ERR("ERR_DTYPE", "VIT_ATTN_FWD: qkv and out dtypes differ");
        return false;
    }
    CUdeviceptr pq = a[0].ptr, po = a[1].ptr, pl = rt_xf_p(&a[2]), pw = rt_xf_p(&a[3]);
    bool bf = a[0].dt == DT_BF16;
    float scale = bf ? (float)(0.125 * 1.4426950408889634) : 0.125f;
    void *params[] = {&pq, &po, &pl, &scale};
    if (bf)
        return rt_vit_launch(st, VT_FN_ATTN_FWD_BF16, 4u, VT_HEADS, (unsigned)b, 128u, 0u, params, errcode, errbuf,
                             errsz);
    if (pw && b <= 2) {
        void *sp[] = {&pq, &po, &pl, &scale, &pw};
        void *cp[] = {&pw, &po, &pl, &b};
        unsigned cgrid = (unsigned)(((int64_t)b * VT_TOK * VT_HEADS * 16 + 255) / 256);
        return rt_vit_launch(st, VT_FN_ATTN_FWD_F32_SPLIT, 7u, VT_HEADS, (unsigned)(3 * b), 128u, VT_F32_ATTN_SMEM, sp,
                             errcode, errbuf, errsz) &&
               rt_xf_launch_after_write(st, rt_vit_launch(st, VT_FN_ATTN_COMBINE_F32, cgrid, 1u, 1u, 256u, 0u, cp,
                                                          errcode, errbuf, errsz), true);
    }
    /* FP32: 64-row tiles (blocks 0..2) for rows 0..191 plus block 3 for rows 192..196 (one dense CTA),
     * or, for B <= 4, seven padded 32-row tiles (B >= 8 saturates SMs with the higher-intensity 64-row tile). */
    int fn = b <= 4 ? VT_FN_ATTN_FWD_F32_R32 : VT_FN_ATTN_FWD_F32;
    unsigned blocks = b <= 4 ? 7u : 4u;
    return rt_vit_launch(st, fn, blocks, VT_HEADS, (unsigned)b, 128u, VT_F32_ATTN_SMEM, params, errcode, errbuf,
                         errsz);
}

/* VIT_TRANSPOSE src dst rows cols: dst [cols, rows] = src [rows, cols]^T (both f32 or both bf16). */
static bool rt_vit_transpose(RtState *st, char **toks, int ntoks, char *errcode, char *errbuf, size_t errsz) {
    XfArg a[2];
    int r = 0, c = 0;
    /* rows <= 65535 * 32 keeps the (cols / 32, rows / 32) launch grid within CUDA's gridDim.y limit. */
    if (ntoks != 7 || !rt_vit_args(st, toks, 3, 2, a, errcode, errbuf, errsz) ||
        !rt_xf_int(toks[5], 1, 65535 * 32, &r) || !rt_xf_int(toks[6], 1, 1 << 24, &c)) {
        VT_ERR("ERR_PARSE", "VIT_TRANSPOSE src dst rows cols (rows <= 2097120)");
        return false;
    }
    int64_t n = (int64_t)r * c;
    const XfArg *outs[] = {&a[1]}, *ins[] = {&a[0]};
    const int64_t no[] = {n}, ni[] = {n};
    if (!rt_xf_need(&a[0], true, XF_FLOAT, n, "src", errcode, errbuf, errsz) ||
        !rt_xf_need(&a[1], true, XF_FLOAT, n, "dst", errcode, errbuf, errsz) ||
        !rt_xf_check_disjoint("VIT_TRANSPOSE", outs, no, 1, ins, ni, 1, errcode, errbuf, errsz)) return false;
    if (a[0].dt != a[1].dt) {
        VT_ERR("ERR_DTYPE", "VIT_TRANSPOSE: src and dst dtypes differ");
        return false;
    }
    CUdeviceptr ps = a[0].ptr, pd = a[1].ptr;
    void *params[] = {&ps, &pd, &r, &c};
    return rt_vit_launch(st, a[0].dt == DT_BF16 ? VT_FN_TRANSPOSE_BF16 : VT_FN_TRANSPOSE_F32, (unsigned)((c + 31) / 32),
                         (unsigned)((r + 31) / 32), 1u, 256u, 0u, params, errcode, errbuf, errsz);
}

/* f32 elements of the VIT_ATTN_BWD scratch: the dQ accumulator (bf16) or 4 per-key-block dQ partial
 * planes (f32), then the B*12*197 rowsum(dO * O) deltas. */
static int64_t rt_vit_attn_work(bool bf, int b) {
    int64_t nd = (int64_t)b * VT_TOK * VT_HID;
    return (bf ? nd : 4 * nd) + (int64_t)b * VT_HEADS * VT_TOK;
}

/* VIT_ATTN_BWD qkv o do lse dqkv work B: packed-QKV attention backward into dqkv [B*197, 2304]
 * (all four in one dtype). work is caller-owned f32 scratch of rt_vit_attn_work elements
 * (B*197*768 + B*12*197 for bf16, 4*B*197*768 + B*12*197 for f32), fully rewritten on every call. */
static bool rt_vit_attn_bwd(RtState *st, char **toks, int ntoks, char *errcode, char *errbuf, size_t errsz) {
    XfArg a[6];
    int b = 0;
    if (ntoks != 10 || !rt_vit_args(st, toks, 3, 6, a, errcode, errbuf, errsz) || !rt_xf_int(toks[9], 1, 65535, &b)) {
        VT_ERR("ERR_PARSE", "VIT_ATTN_BWD qkv o do lse dqkv work B");
        return false;
    }
    bool bf = a[0].present && a[0].dt == DT_BF16;
    int64_t m = (int64_t)b * VT_TOK, nq = m * VT_QKVW, nd = m * VT_HID, nl = (int64_t)b * VT_HEADS * VT_TOK;
    int64_t nw = rt_vit_attn_work(bf, b), nacc = nw - nl;
    if (!rt_xf_need(&a[0], true, XF_FLOAT, nq, "qkv", errcode, errbuf, errsz) ||
        !rt_xf_need(&a[1], true, XF_FLOAT, nd, "o", errcode, errbuf, errsz) ||
        !rt_xf_need(&a[2], true, XF_FLOAT, nd, "do", errcode, errbuf, errsz) ||
        !rt_xf_need(&a[3], true, XF_F32, nl, "lse", errcode, errbuf, errsz) ||
        !rt_xf_need(&a[4], true, XF_FLOAT, nq, "dqkv", errcode, errbuf, errsz) ||
        !rt_xf_need(&a[5], true, XF_F32, nw, "work", errcode, errbuf, errsz) ||
        !rt_vit_aligned(a, 6, errcode, errbuf, errsz)) return false;
    if (a[1].dt != a[0].dt || a[2].dt != a[0].dt || a[4].dt != a[0].dt) {
        VT_ERR("ERR_DTYPE", "VIT_ATTN_BWD: qkv, o, do and dqkv dtypes differ");
        return false;
    }
    const XfArg *outs[] = {&a[4], &a[5]}, *ins[] = {&a[0], &a[1], &a[2], &a[3]};
    const int64_t no[] = {nq, nw}, ni[] = {nq, nd, nd, nl};
    if (!rt_xf_check_disjoint("VIT_ATTN_BWD", outs, no, 2, ins, ni, 4, errcode, errbuf, errsz)) return false;
    CUdeviceptr pq = a[0].ptr, po = a[1].ptr, pdo = a[2].ptr, pl = a[3].ptr, pdq = a[4].ptr;
    CUdeviceptr acc = a[5].ptr, delta = acc + (CUdeviceptr)nacc * 4u;
    int rows = (int)nl, mi = (int)m;
    float sl2 = (float)(0.125 * 1.4426950408889634), sc = 0.125f;
    void *dp[] = {&po, &pdo, &delta, &rows};
    if (!rt_vit_launch(st, bf ? VT_FN_DELTA_BF16 : VT_FN_DELTA_F32, (unsigned)((rows + 7) / 8), 1u, 1u, 256u, 0u, dp,
                       errcode, errbuf, errsz)) return false;
    if (!bf) {
        /* FP32: 4 key-block CTAs per (b, h) write unscaled dQ partials into dq_part[0..3]; vit_dq_reduce4_f32 sums
         * all 4 planes in fixed order and scales by 1/8 into dqkv[:, 0:768] (100% deterministic, zero atomics). */
        void *bp32[] = {&pq, &pdo, &pl, &delta, &pdq, &acc, &sc};
        if (!rt_xf_launch_after_write(st, rt_vit_launch(st, VT_FN_ATTN_BWD_F32, 4u, VT_HEADS, (unsigned)b, 128u,
                                                        VT_F32_BWD_SMEM, bp32, errcode, errbuf, errsz), true))
            return false;
        unsigned red_grid = (unsigned)((m * 192 + 255) / 256);
        void *rp[] = {&acc, &pdq, &mi, &sc};
        return rt_xf_launch_after_write(st, rt_vit_launch(st, VT_FN_DQ_REDUCE4_F32, red_grid, 1u, 1u, 256u, 0u, rp,
                                                          errcode, errbuf, errsz), true);
    }
    unsigned fin_grid = (unsigned)((m * 96 + 255) / 256);
    void *fp[] = {&acc, &pdq, &mi, &sc};
    XfArg accv = a[5];
    if (!rt_xf_launch_after_write(st, rt_xf_memset0(st, &accv, nd, errcode, errbuf, errsz), true)) return false;
    void *bp16[] = {&pq, &pdo, &pl, &delta, &pdq, &acc, &sl2, &sc};
    if (!rt_xf_launch_after_write(st, rt_vit_launch(st, VT_FN_ATTN_BWD_BF16, 4u, VT_HEADS, (unsigned)b, 128u, 0u, bp16,
                                                    errcode, errbuf, errsz), true)) return false;
    return rt_xf_launch_after_write(st, rt_vit_launch(st, VT_FN_DQ_BF16, fin_grid, 1u, 1u, 256u, 0u, fp,
                                                      errcode, errbuf, errsz), true);
}

/* Reduces per-block column partials part[nblk][nq][n] into up to three f32 outputs. */
static bool rt_vit_part_reduce(RtState *st, CUdeviceptr part, int nblk, int nq, int n, CUdeviceptr o0,
                               CUdeviceptr o1, CUdeviceptr o2, char *errcode, char *errbuf, size_t errsz) {
    void *rp[] = {&part, &nblk, &nq, &n, &o0, &o1, &o2};
    return rt_xf_launch_after_write(st, rt_vit_launch(st, VT_FN_PART_REDUCE, (unsigned)((n + 255) / 256), (unsigned)nq,
                                                      1u, 256u, 0u, rp, errcode, errbuf, errsz), true);
}

/* VIT_LN_BWD dy x stats w dres dx dx2 dw db dbias work M
 * dx = dres + LayerNorm backward of dy (x = LN input in f32, stats = forward (mean, rstd)); dx2 is an
 * optional dy-dtype copy of dx; dw / db / dbias (optional f32 [768]) receive sum(dy * xhat), sum(dy)
 * and sum(dres) over rows (dbias needs dres). work: f32 scratch of ceil(M/64) * 3 * 768 elements. */
static bool rt_vit_ln_bwd(RtState *st, char **toks, int ntoks, char *errcode, char *errbuf, size_t errsz) {
    XfArg a[11];
    int m = 0;
    if (ntoks != 15 || !rt_vit_args(st, toks, 3, 11, a, errcode, errbuf, errsz) ||
        !rt_xf_int(toks[14], 1, XF_MAX_DIM / VT_HID, &m)) {
        VT_ERR("ERR_PARSE", "VIT_LN_BWD dy x stats w dres dx dx2 dw db dbias work M");
        return false;
    }
    int64_t md = (int64_t)m * VT_HID, nblk = (m + 63) / 64;
    const XfArg *dy = &a[0], *x = &a[1], *sts = &a[2], *w = &a[3], *dres = &a[4], *dx = &a[5], *dx2 = &a[6];
    const XfArg *dw = &a[7], *db = &a[8], *dbias = &a[9], *work = &a[10];
    if (!rt_xf_need(dy, true, XF_FLOAT, md, "dy", errcode, errbuf, errsz) ||
        !rt_xf_need(x, true, XF_F32, md, "x", errcode, errbuf, errsz) ||
        !rt_xf_need(sts, true, XF_F32, 2 * (int64_t)m, "stats", errcode, errbuf, errsz) ||
        !rt_xf_need(w, true, XF_F32, VT_HID, "w", errcode, errbuf, errsz) ||
        !rt_xf_need(dres, false, XF_F32, md, "dres", errcode, errbuf, errsz) ||
        !rt_xf_need(dx, true, XF_F32, md, "dx", errcode, errbuf, errsz) ||
        !rt_xf_need(dx2, false, XF_FLOAT, md, "dx2", errcode, errbuf, errsz) ||
        !rt_xf_need(dw, false, XF_F32, VT_HID, "dw", errcode, errbuf, errsz) ||
        !rt_xf_need(db, false, XF_F32, VT_HID, "db", errcode, errbuf, errsz) ||
        !rt_xf_need(dbias, false, XF_F32, VT_HID, "dbias", errcode, errbuf, errsz) ||
        !rt_xf_need(work, true, XF_F32, nblk * 3 * VT_HID, "work", errcode, errbuf, errsz) ||
        !rt_vit_aligned(a, 11, errcode, errbuf, errsz)) return false;
    if ((dx2->present && dx2->dt != dy->dt) || (dbias->present && !dres->present)) {
        VT_ERR("ERR_INVALID_ARG", "VIT_LN_BWD: dx2 must match dy's dtype and dbias needs dres");
        return false;
    }
    const XfArg *outs[] = {dx2, dw, db, dbias, work}, *ins[] = {dy, x, sts, w, dres, dx};
    const int64_t no[] = {md, VT_HID, VT_HID, VT_HID, nblk * 3 * VT_HID}, ni[] = {md, md, 2 * (int64_t)m, VT_HID, md, md};
    const XfArg *outs2[] = {dx}, *ins2[] = {dy, x, sts, w};
    const int64_t no2[] = {md}, ni2[] = {md, md, 2 * (int64_t)m, VT_HID};
    if (!rt_xf_check_disjoint("VIT_LN_BWD", outs, no, 5, ins, ni, 6, errcode, errbuf, errsz) ||
        !rt_xf_check_disjoint("VIT_LN_BWD", outs2, no2, 1, ins2, ni2, 4, errcode, errbuf, errsz) ||
        !rt_xf_check_exact_alias("VIT_LN_BWD", dx, md, dres, md, true, errcode, errbuf, errsz)) return false;
    CUdeviceptr p[11];
    for (int i = 0; i < 11; ++i) p[i] = rt_xf_p(&a[i]);
    void *params[] = {&p[0], &p[1], &p[2], &p[3], &p[4], &p[5], &p[6], &p[10], &m};
    if (!rt_vit_launch(st, dy->dt == DT_BF16 ? VT_FN_LN_BWD_BF16 : VT_FN_LN_BWD_F32, (unsigned)nblk, 1u, 1u, 256u, 0u,
                       params, errcode, errbuf, errsz)) return false;
    return rt_vit_part_reduce(st, p[10], (int)nblk, 3, VT_HID, p[7], p[8], p[9], errcode, errbuf, errsz);
}

/* VIT_COLSUM x out M N ld work: out[c] = sum_r x[r * ld + c] (x f32 or bf16, N even, out f32 [N]);
 * work is f32 scratch of ceil(M/64) * N elements. */
static bool rt_vit_colsum(RtState *st, char **toks, int ntoks, char *errcode, char *errbuf, size_t errsz) {
    XfArg a[3];
    int m = 0, n = 0, ld = 0;
    if (ntoks != 9 || !rt_vit_args(st, toks, 3, 2, a, errcode, errbuf, errsz) ||
        !rt_xf_arg(st, toks[8], &a[2], errcode, errbuf, errsz) || !rt_xf_int(toks[5], 1, 65535 * 64, &m) ||
        !rt_xf_int(toks[6], 2, 1 << 20, &n) || !rt_xf_int(toks[7], n, 1 << 24, &ld) || (n & 1) || (ld & 1)) {
        VT_ERR("ERR_PARSE", "VIT_COLSUM x out M N ld work (M <= 4194240 for the 64-row gridDim.y, N and ld even, ld >= N)");
        return false;
    }
    int64_t ext = (int64_t)(m - 1) * ld + n, nblk = (m + 63) / 64;
    if (!rt_xf_need(&a[0], true, XF_FLOAT, ext, "x", errcode, errbuf, errsz) ||
        !rt_xf_need(&a[1], true, XF_F32, n, "out", errcode, errbuf, errsz) ||
        !rt_xf_need(&a[2], true, XF_F32, nblk * n, "work", errcode, errbuf, errsz)) return false;
    if (a[0].ptr & 3u) {
        VT_ERR("ERR_INVALID_ARG", "VIT_COLSUM: x must be 4-byte aligned");
        return false;
    }
    const XfArg *outs[] = {&a[1], &a[2]}, *ins[] = {&a[0]};
    const int64_t no[] = {n, nblk * n}, ni[] = {ext};
    if (!rt_xf_check_disjoint("VIT_COLSUM", outs, no, 2, ins, ni, 1, errcode, errbuf, errsz)) return false;
    CUdeviceptr px = a[0].ptr, po = a[1].ptr, pw = a[2].ptr;
    void *cp[] = {&px, &m, &n, &ld, &pw};
    if (!rt_vit_launch(st, a[0].dt == DT_BF16 ? VT_FN_COLSUM_BF16 : VT_FN_COLSUM_F32, (unsigned)((n / 2 + 255) / 256),
                       (unsigned)nblk, 1u, 256u, 0u, cp, errcode, errbuf, errsz)) return false;
    return rt_vit_part_reduce(st, pw, (int)nblk, 1, n, po, 0, 0, errcode, errbuf, errsz);
}

/* VIT_EMBED_BWD dx0 dpos dcls dpe B: dpos[s] = sum_b dx0[b, s] (f32 [197*768]), dcls = dpos[0]
 * (f32 [768]), dpe[b*196 + s - 1] = dx0[b, s] for s >= 1 (f32 or bf16 [B*196, 768]). */
static bool rt_vit_embed_bwd(RtState *st, char **toks, int ntoks, char *errcode, char *errbuf, size_t errsz) {
    XfArg a[4];
    int b = 0;
    if (ntoks != 8 || !rt_vit_args(st, toks, 3, 4, a, errcode, errbuf, errsz) || !rt_xf_int(toks[7], 1, 65535, &b)) {
        VT_ERR("ERR_PARSE", "VIT_EMBED_BWD dx0 dpos dcls dpe B");
        return false;
    }
    int64_t nx = (int64_t)b * VT_TOK * VT_HID, np = (int64_t)VT_TOK * VT_HID, ne = (int64_t)b * VT_PATCHES * VT_HID;
    if (!rt_xf_need(&a[0], true, XF_F32, nx, "dx0", errcode, errbuf, errsz) ||
        !rt_xf_need(&a[1], true, XF_F32, np, "dpos", errcode, errbuf, errsz) ||
        !rt_xf_need(&a[2], true, XF_F32, VT_HID, "dcls", errcode, errbuf, errsz) ||
        !rt_xf_need(&a[3], true, XF_FLOAT, ne, "dpe", errcode, errbuf, errsz) ||
        !rt_vit_aligned(a, 4, errcode, errbuf, errsz)) return false;
    const XfArg *outs[] = {&a[1], &a[2], &a[3]}, *ins[] = {&a[0]};
    const int64_t no[] = {np, VT_HID, ne}, ni[] = {nx};
    if (!rt_xf_check_disjoint("VIT_EMBED_BWD", outs, no, 3, ins, ni, 1, errcode, errbuf, errsz)) return false;
    CUdeviceptr p0 = a[0].ptr, p1 = a[1].ptr, p2 = a[2].ptr, p3 = a[3].ptr;
    void *params[] = {&p0, &p1, &p2, &p3, &b};
    return rt_vit_launch(st, a[3].dt == DT_BF16 ? VT_FN_EMBED_BWD_BF16 : VT_FN_EMBED_BWD_F32, VT_TOK, 1u, 1u, 96u, 0u,
                         params, errcode, errbuf, errsz);
}

/* Host mirror of the device VtAdamwList kernel parameter (one launch covers up to 32 tensors). */
#define VT_MT_MAX 32
typedef struct {
    unsigned long long p[VT_MT_MAX], g[VT_MT_MAX], m[VT_MT_MAX], v[VT_MT_MAX], s[VT_MT_MAX];
    long long n[VT_MT_MAX];
    int first[VT_MT_MAX + 1];
    int count;
} VtAdamwList;

/* VIT_ADAMW state lr b1 b2 eps wd K (p g m v shadow n) x K: one multi-tensor AdamW launch (PyTorch op
 * order, as XFORM_ADAMW) over K <= 32 tensors of n f32 elements (16-byte aligned, n % 4 == 0); shadow is
 * an optional bf16 copy of the updated parameters. state is the XFORM_OPT_BEGIN f32[8] block. */
static bool rt_vit_adamw(RtState *st, char **toks, int ntoks, char *errcode, char *errbuf, size_t errsz) {
    int k = 0;
    double lr = 0, b1 = 0, b2 = 0, eps = 0, wd = 0;
    XfArg state;
    if (ntoks < 10 || !rt_xf_arg(st, toks[3], &state, errcode, errbuf, errsz) || !rt_xf_f64(toks[4], &lr) ||
        !rt_xf_f64(toks[5], &b1) || !rt_xf_f64(toks[6], &b2) || !rt_xf_f64(toks[7], &eps) || !rt_xf_f64(toks[8], &wd) ||
        !rt_xf_int(toks[9], 1, VT_MT_MAX, &k) || ntoks != 10 + 6 * k || !(lr >= 0 && lr < 1e3) ||
        !(b1 >= 0 && b1 < 1) || !(b2 >= 0 && b2 < 1) || !(eps > 0 && eps < 1) || !(wd >= 0 && wd < 1e3)) {
        VT_ERR("ERR_PARSE", "VIT_ADAMW state lr b1 b2 eps wd K (p g m v shadow n) x K, K <= 32");
        return false;
    }
    if (!rt_xf_need(&state, true, XF_F32, 8, "state", errcode, errbuf, errsz)) return false;
    VtAdamwList L;
    memset(&L, 0, sizeof(L));
    L.count = k;
    int blocks = 0;
    XfArg seen[VT_MT_MAX * 5];
    int64_t seen_n[VT_MT_MAX * 5];
    for (int i = 0; i < k; ++i) {
        XfArg a[5];
        int64_t n = 0;
        if (!rt_vit_args(st, toks, 10 + 6 * i, 5, a, errcode, errbuf, errsz) || !rt_parse_i64(toks[15 + 6 * i], &n) ||
            n < 4 || (n & 3) || n > XF_MAX_DIM) {
            VT_ERR("ERR_PARSE", "VIT_ADAMW: bad tensor %d (n must be a positive multiple of 4)", i);
            return false;
        }
        static const char *const names[5] = {"p", "g", "m", "v", "shadow"};
        for (int j = 0; j < 5; ++j) {
            if (!rt_xf_need(&a[j], j < 4, j < 4 ? XF_F32 : XF_BF16, n, names[j], errcode, errbuf, errsz)) return false;
            if (a[j].present && (a[j].ptr & 15u)) {
                VT_ERR("ERR_INVALID_ARG", "VIT_ADAMW: tensor %d %s is not 16-byte aligned", i, names[j]);
                return false;
            }
            if (rt_xf_overlaps(&a[j], n, &state, 8)) {
                VT_ERR("ERR_INVALID_ARG", "VIT_ADAMW: tensor %d %s overlaps the optimizer state", i, names[j]);
                return false;
            }
            for (int q = 0; q < i * 5 + j; ++q) {
                if (rt_xf_overlaps(&a[j], n, &seen[q], seen_n[q])) {
                    VT_ERR("ERR_INVALID_ARG", "VIT_ADAMW: tensor %d %s overlaps another operand", i, names[j]);
                    return false;
                }
            }
            seen[i * 5 + j] = a[j];
            seen_n[i * 5 + j] = n;
        }
        L.p[i] = a[0].ptr; L.g[i] = a[1].ptr; L.m[i] = a[2].ptr; L.v[i] = a[3].ptr; L.s[i] = rt_xf_p(&a[4]);
        L.n[i] = n;
        L.first[i] = blocks;
        blocks += (int)((n + 1023) / 1024);
    }
    L.first[k] = blocks;
    float decay = (float)(1.0 - lr * wd), omb1 = (float)(1.0 - b1), fb2 = (float)b2, omb2 = (float)(1.0 - b2);
    float feps = (float)eps;
    CUdeviceptr ps = state.ptr;
    void *params[] = {&L, &ps, &decay, &omb1, &fb2, &omb2, &feps};
    return rt_vit_launch(st, VT_FN_ADAMW_MT, (unsigned)blocks, 1u, 1u, 256u, 0u, params, errcode, errbuf, errsz);
}

/* ---------------------------------------------------------------------------------------------
 * VIT_GEMM: cuBLASLt GEMM with an exhaustive per-shape algorithm search (up to 48 heuristic
 * candidates, split-K and tile variants included, each timed outside capture) and a caller-owned
 * workspace, so a tuned GEMM replays inside CUDA Graphs without any shared workspace.
 * --------------------------------------------------------------------------------------------- */
#define VT_GEMM_CACHE 512
#define VT_GEMM_CANDS 48
typedef struct {
    int m, n, k, ta, tb, ep, dt, out_dt;
    int64_t ws;
    RtLtOp op;
    RtLtLayout first, second, out;
    RtLtAlgo algo;
    size_t algo_ws;
    float ms;
    uint64_t stamp; /* last use (LRU eviction when the cache is full) */
    bool used;
} VtGemmEntry;
typedef struct {
    VtGemmEntry e[VT_GEMM_CACHE];
    RtLtPreference pref;
    int64_t pref_ws;
    uint64_t clock;
} VtGemmCache;

static void rt_vit_gemm_free(RtState *st) {
    VtGemmCache *c = (VtGemmCache *)st->cu.vit_gemm;
    if (!c) return;
    struct RtCublasLt *lt = st->cublaslt;
    for (int i = 0; i < VT_GEMM_CACHE && lt; ++i) {
        VtGemmEntry *e = &c->e[i];
        if (!e->used) continue;
        if (e->out) lt->layout_destroy(e->out);
        if (e->second) lt->layout_destroy(e->second);
        if (e->first) lt->layout_destroy(e->first);
        if (e->op) lt->op_destroy(e->op);
    }
    if (lt && c->pref) lt->pref_destroy(c->pref);
    free(c);
    st->cu.vit_gemm = NULL;
}

/* Builds the row-major -> column-major descriptors (D^T = op(B)^T op(A)^T, like rt_cublaslt.h). */
static cublasStatus_t rt_vit_gemm_desc(struct RtCublasLt *lt, VtGemmEntry *e, CUdeviceptr bias, CUdeviceptr aux) {
    cudaDataType_t dt = e->dt == DT_F32 ? CUDA_R_32F : CUDA_R_16BF;
    cudaDataType_t odt = e->out_dt == DT_F32 ? CUDA_R_32F : CUDA_R_16BF;
    int32_t trans_first = e->tb ? CUBLAS_OP_T : CUBLAS_OP_N, trans_second = e->ta ? CUBLAS_OP_T : CUBLAS_OP_N;
    uint32_t epi = (uint32_t)e->ep;
    int64_t aux_ld = e->n;
    cublasStatus_t s = lt->op_create(&e->op, CUBLAS_COMPUTE_32F, CUDA_R_32F);
    if (s == CUBLAS_STATUS_SUCCESS) s = lt->op_set(e->op, RT_LT_DESC_TRANSA, &trans_first, sizeof(trans_first));
    if (s == CUBLAS_STATUS_SUCCESS) s = lt->op_set(e->op, RT_LT_DESC_TRANSB, &trans_second, sizeof(trans_second));
    if (s == CUBLAS_STATUS_SUCCESS) s = lt->op_set(e->op, RT_LT_DESC_EPILOGUE, &epi, sizeof(epi));
    if (s == CUBLAS_STATUS_SUCCESS && bias) s = lt->op_set(e->op, RT_LT_DESC_BIAS_POINTER, &bias, sizeof(bias));
    if (s == CUBLAS_STATUS_SUCCESS && aux) {
        s = lt->op_set(e->op, RT_LT_DESC_AUX_POINTER, &aux, sizeof(aux));
        if (s == CUBLAS_STATUS_SUCCESS) s = lt->op_set(e->op, RT_LT_DESC_AUX_LD, &aux_ld, sizeof(aux_ld));
    }
    if (s == CUBLAS_STATUS_SUCCESS)
        s = lt->layout_create(&e->first, dt, e->tb ? e->k : e->n, e->tb ? e->n : e->k, e->tb ? e->k : e->n);
    if (s == CUBLAS_STATUS_SUCCESS)
        s = lt->layout_create(&e->second, dt, e->ta ? e->m : e->k, e->ta ? e->k : e->m, e->ta ? e->m : e->k);
    if (s == CUBLAS_STATUS_SUCCESS) s = lt->layout_create(&e->out, odt, e->n, e->m, e->n);
    return s;
}

/* Rebinds the epilogue pointers of a cached descriptor (they are per call, the algorithm is per shape). */
static cublasStatus_t rt_vit_gemm_bind(struct RtCublasLt *lt, VtGemmEntry *e, CUdeviceptr bias, CUdeviceptr aux) {
    cublasStatus_t s = CUBLAS_STATUS_SUCCESS;
    if (bias) s = lt->op_set(e->op, RT_LT_DESC_BIAS_POINTER, &bias, sizeof(bias));
    if (s == CUBLAS_STATUS_SUCCESS && aux) s = lt->op_set(e->op, RT_LT_DESC_AUX_POINTER, &aux, sizeof(aux));
    return s;
}

static cublasStatus_t rt_vit_gemm_run(RtState *st, VtGemmEntry *e, const RtLtAlgo *algo, size_t algo_ws,
                                      CUdeviceptr a, CUdeviceptr b, CUdeviceptr d, CUdeviceptr ws) {
    struct RtCublasLt *lt = st->cublaslt;
    const float alpha = 1.0f, beta = 0.0f;
    return lt->matmul(lt->handle, e->op, &alpha, (const void *)(uintptr_t)b, e->first, (const void *)(uintptr_t)a,
                      e->second, &beta, (const void *)(uintptr_t)d, e->out, (void *)(uintptr_t)d, e->out, algo,
                      algo_ws ? (void *)(uintptr_t)ws : NULL, algo_ws, st->cu.stream);
}

/* Elapsed ms between two recorded events (after synchronizing on the second), or INFINITY on any failure. */
static float rt_vit_event_ms(RtState *st, CUevent ev0, CUevent ev1) {
    float ms = 0.f;
    if (st->cu.cuEventRecord(ev1, st->cu.stream) != CUDA_SUCCESS || st->cu.cuEventSynchronize(ev1) != CUDA_SUCCESS ||
        st->cu.cuEventElapsedTime(&ms, ev0, ev1) != CUDA_SUCCESS)
        return INFINITY;
    return ms;
}

/* Times one algorithm configuration: 2 warmups then reps timed runs (CUDA events); ms per run, or INFINITY when it
 * does not run or when wall clock reaches deadline (ns, 0 = unbounded) immediately before launching a warmup or timed
 * matmul (or after cuEventSynchronize on bail-out). When timed_out is non-NULL, it is set to true iff deadline expiry
 * stopped timing (distinguishing deadline expiry from cuBLAS execution failure). With bail_ms > 0 the second warmup
 * (the first may pay lazy kernel loading) is timed on its own and a configuration slower than bail_ms is rejected
 * (INFINITY) without the timed runs. */
static int64_t (*rt_vit_clock_fn)(void) = NULL;
static int64_t rt_vit_now_ns(void) {
    if (rt_vit_clock_fn) return rt_vit_clock_fn();
    struct timespec ts;
    clock_gettime(CLOCK_MONOTONIC, &ts);
    return (int64_t)ts.tv_sec * 1000000000LL + ts.tv_nsec;
}
static float rt_vit_gemm_time(RtState *st, VtGemmEntry *e, const RtLtAlgo *algo, size_t algo_ws, CUdeviceptr a,
                              CUdeviceptr b, CUdeviceptr d, CUdeviceptr ws, CUevent ev0, CUevent ev1, int reps,
                              float bail_ms, int64_t deadline, bool *timed_out) {
    if (timed_out) *timed_out = false;
    if (deadline > 0 && rt_vit_now_ns() >= deadline) {
        if (timed_out) *timed_out = true;
        return INFINITY;
    }
    if (rt_vit_gemm_run(st, e, algo, algo_ws, a, b, d, ws) != CUBLAS_STATUS_SUCCESS) return INFINITY;
    if (bail_ms > 0.f) {
        if (st->cu.cuEventRecord(ev0, st->cu.stream) != CUDA_SUCCESS) return INFINITY;
        if (deadline > 0 && rt_vit_now_ns() >= deadline) {
            if (timed_out) *timed_out = true;
            return INFINITY;
        }
        if (rt_vit_gemm_run(st, e, algo, algo_ws, a, b, d, ws) != CUBLAS_STATUS_SUCCESS) return INFINITY;
        float wms = rt_vit_event_ms(st, ev0, ev1);
        if (deadline > 0 && rt_vit_now_ns() >= deadline) {
            if (timed_out) *timed_out = true;
            return INFINITY;
        }
        if (!(wms <= bail_ms)) return INFINITY;
    } else {
        if (deadline > 0 && rt_vit_now_ns() >= deadline) {
            if (timed_out) *timed_out = true;
            return INFINITY;
        }
        if (rt_vit_gemm_run(st, e, algo, algo_ws, a, b, d, ws) != CUBLAS_STATUS_SUCCESS) return INFINITY;
    }
    bool ok = st->cu.cuEventRecord(ev0, st->cu.stream) == CUDA_SUCCESS;
    for (int r = 0; r < reps && ok; ++r) {
        if (deadline > 0 && rt_vit_now_ns() >= deadline) {
            if (timed_out) *timed_out = true;
            return INFINITY;
        }
        ok = rt_vit_gemm_run(st, e, algo, algo_ws, a, b, d, ws) == CUBLAS_STATUS_SUCCESS;
    }
    if (!ok) return INFINITY;
    float tms = rt_vit_event_ms(st, ev0, ev1);
    return isfinite(tms) ? tms / (float)reps : INFINITY;
}

#define VT_GEMM_SWEEP_MAX 1024
#define VT_GEMM_SWEEP_KEEP 6
#define VT_GEMM_SWEEP_BAIL 1.35f
#define VT_GEMM_SWEEP_MS_DEFAULT 1000L

/* Retimes the sorted sweep finalists (fastest first) with 7 timed runs under the hard wall-clock deadline.
 * Tracks the best successfully retimed finalist independently of the heuristic incumbent. Distinguishes deadline
 * expiry (stops retiming cleanly, falling back to the fastest non-failed screened finalist keep[q] with
 * keep_ms[q] < *best if no finalist completed retiming) from cuBLAS execution failure (marks the failing candidate
 * failed; if it matches the incumbent, immediately falls back to the best successfully retimed finalist if any,
 * otherwise invalidates the incumbent to INFINITY so the screened fallback or next finalist can replace it). */
static void rt_vit_retime_finalists(RtState *st, VtGemmEntry *e, const RtLtAlgo *keep, const size_t *keep_ws,
                                    const float *keep_ms, int nkeep, CUdeviceptr a, CUdeviceptr b, CUdeviceptr d,
                                    CUdeviceptr ws, CUevent ev0, CUevent ev1, int64_t deadline, float *best) {
    bool any_retimed = false, incumbent_valid = isfinite(*best);
    bool failed[VT_GEMM_SWEEP_KEEP];
    memset(failed, 0, sizeof(failed));
    float best_retimed_ms = INFINITY;
    RtLtAlgo best_retimed_algo;
    size_t best_retimed_ws = 0;
    memset(&best_retimed_algo, 0, sizeof(best_retimed_algo));
    for (int q = 0; q < nkeep; ++q) {
        if (deadline > 0 && rt_vit_now_ns() >= deadline) break;
        bool timed_out = false;
        float ms = rt_vit_gemm_time(st, e, &keep[q], keep_ws[q], a, b, d, ws, ev0, ev1, 7, 0.f, deadline, &timed_out);
        if (timed_out) break;
        if (!isfinite(ms)) {
            if (q < VT_GEMM_SWEEP_KEEP) failed[q] = true;
            if (incumbent_valid && memcmp(&keep[q], &e->algo, sizeof(RtLtAlgo)) == 0) {
                if (isfinite(best_retimed_ms)) {
                    *best = best_retimed_ms;
                    e->algo = best_retimed_algo;
                    e->algo_ws = best_retimed_ws;
                    incumbent_valid = true;
                } else {
                    *best = INFINITY;
                    incumbent_valid = false;
                    memset(&e->algo, 0, sizeof(e->algo));
                    e->algo_ws = 0;
                }
            }
            continue;
        }
        any_retimed = true;
        if (ms < best_retimed_ms) {
            best_retimed_ms = ms;
            best_retimed_algo = keep[q];
            best_retimed_ws = keep_ws[q];
        }
        if (ms < *best) {
            *best = ms;
            e->algo = keep[q];
            e->algo_ws = keep_ws[q];
            incumbent_valid = true;
        }
        if (deadline > 0 && rt_vit_now_ns() >= deadline) break;
    }
    if (!any_retimed) {
        for (int q = 0; q < nkeep; ++q) {
            bool is_failed = (q < VT_GEMM_SWEEP_KEEP && failed[q]);
            for (int f = 0; !is_failed && f < nkeep && f < VT_GEMM_SWEEP_KEEP; ++f) {
                if (failed[f] && memcmp(&keep[q], &keep[f], sizeof(RtLtAlgo)) == 0) is_failed = true;
            }
            if (!is_failed && isfinite(keep_ms[q]) && keep_ms[q] < *best) {
                *best = keep_ms[q];
                e->algo = keep[q];
                e->algo_ws = keep_ws[q];
            }
        }
    }
}

/* FP32 / BF16 (and mixed bf16 x bf16 -> f32) configuration sweep beyond the heuristic list: every cuBLASLt algorithm id
 * with each of its tiles (in reverse capability-list order), stages, split-K counts {1,2,3,4,5,6,8,9} (compute-type FP32
 * reduction for BF16 output; in-place or compute-type for FP32 output) and CTA swizzles that cublasLtMatmulAlgoCheck
 * accepts within the workspace, screened with 3 timed runs (at most VT_GEMM_SWEEP_MAX configurations); the best few are
 * re-timed with 7 runs against the heuristic winner. COMPUTE_32F accumulation is unchanged: only the kernel tiling /
 * split-K / swizzle choice differs. Bounded per GEMM: a configuration whose second warmup takes more than
 * VT_GEMM_SWEEP_BAIL x the best per-run time so far is dropped after that one run, and screening + finalist retiming
 * enforce wall-clock deadline ALIEN_ML_VIT_GEMM_SWEEP_MS (default VT_GEMM_SWEEP_MS_DEFAULT) before every check, warmup,
 * and timed matmul (retaining the best non-failed screened winner if deadline expires before finalist retiming
 * completes). Disabled with ALIEN_ML_VIT_GEMM_SWEEP=0. */
typedef cublasStatus_t (*VtLtAlgoIdsFn)(RtLtHandle, int, int, int, int, int, int, int, int *, int *);
typedef cublasStatus_t (*VtLtAlgoInitFn)(RtLtHandle, int, int, int, int, int, int, int, RtLtAlgo *);
typedef cublasStatus_t (*VtLtAlgoCapFn)(const RtLtAlgo *, int, void *, size_t, size_t *);
static bool rt_vit_bf16_bad_splitk(const struct RtCublasLt *lt, const RtLtAlgo *algo, RtDtype out_dt) {
    if (out_dt != DT_BF16) return false;
    if (!lt || !lt->algo_cfg_get) return true;
    int32_t sk = 0;
    size_t sz = 0;
    if (lt->algo_cfg_get(algo, RT_LT_ALGO_SPLITK_NUM, &sk, sizeof(sk), &sz) != CUBLAS_STATUS_SUCCESS ||
        sz != sizeof(sk))
        return true;
    if (sk <= 1) return false;
    uint32_t red = 0;
    sz = 0;
    if (lt->algo_cfg_get(algo, RT_LT_ALGO_REDUCTION_SCHEME, &red, sizeof(red), &sz) != CUBLAS_STATUS_SUCCESS ||
        sz != sizeof(red))
        return true;
    return red != (uint32_t)RT_LT_RED_COMPUTE_TYPE;
}
static bool rt_vit_force_splitk_test(const VtGemmEntry *e) {
    const char *env = getenv("ALIEN_ML_VIT_FORCE_SPLITK_TEST");
    return env && env[0] == '1' && e->out_dt == DT_BF16 && e->k >= 2048;
}
static int32_t rt_vit_algo_splitk(const struct RtCublasLt *lt, const RtLtAlgo *algo, uint32_t *red_out) {
    if (!lt || !lt->algo_cfg_get) return -1;
    int32_t sk = 0;
    size_t sz = 0;
    if (lt->algo_cfg_get(algo, RT_LT_ALGO_SPLITK_NUM, &sk, sizeof(sk), &sz) != CUBLAS_STATUS_SUCCESS ||
        sz != sizeof(sk))
        return -1;
    if (red_out) {
        uint32_t red = 0;
        sz = 0;
        if (lt->algo_cfg_get(algo, RT_LT_ALGO_REDUCTION_SCHEME, &red, sizeof(red), &sz) != CUBLAS_STATUS_SUCCESS ||
            sz != sizeof(red))
            return -1;
        *red_out = red;
    }
    return sk;
}
static void rt_vit_gemm_sweep(RtState *st, VtGemmEntry *e, CUdeviceptr a, CUdeviceptr b, CUdeviceptr d,
                              CUdeviceptr ws, CUevent ev0, CUevent ev1, float *best, bool force_sk) {
    struct RtCublasLt *lt = st->cublaslt;
    const char *env = getenv("ALIEN_ML_VIT_GEMM_SWEEP");
    if ((e->dt != DT_F32 && e->dt != DT_BF16) || (env && env[0] == '0') || !lt->lib || !lt->algo_check ||
        !lt->algo_cfg_set) return;
    VtLtAlgoIdsFn get_ids = (VtLtAlgoIdsFn)dlsym(lt->lib, "cublasLtMatmulAlgoGetIds");
    VtLtAlgoInitFn init = (VtLtAlgoInitFn)dlsym(lt->lib, "cublasLtMatmulAlgoInit");
    VtLtAlgoCapFn cap = (VtLtAlgoCapFn)dlsym(lt->lib, "cublasLtMatmulAlgoCapGetAttribute");
    if (!get_ids || !init || !cap) return;
    const char *benv = getenv("ALIEN_ML_VIT_GEMM_SWEEP_MS");
    long budget_ms = benv && benv[0] ? strtol(benv, NULL, 10) : VT_GEMM_SWEEP_MS_DEFAULT;
    if (budget_ms <= 0) budget_ms = VT_GEMM_SWEEP_MS_DEFAULT;
    if (budget_ms > 3600000L) budget_ms = 3600000L;
    const int64_t deadline = rt_vit_now_ns() + (int64_t)budget_ms * 1000000LL;
    /* Reserve up to 150 ms (or 20% of small budgets) inside deadline for 7-run finalist retiming so
     * screening stopping at screen_deadline never skips installing the best screened candidates. */
    const int64_t reserve_ns = budget_ms >= 750 ? 150000000LL : (int64_t)budget_ms * 200000LL;
    const int64_t screen_deadline = deadline - reserve_ns;
    enum { COMPUTE_32F = 68, R_32F = 0, R_16BF = 14, CAP_SPLITK = 0, CAP_RED = 1, CAP_SWZ = 2, CAP_TILES = 6,
           CAP_STAGES = 13, CFG_TILE = 1, CFG_SPLITK = 2, CFG_RED = 3, CFG_SWZ = 4, CFG_STAGES = 6 };
    const int adt = e->dt == DT_F32 ? R_32F : R_16BF;
    const int odt = e->out_dt == DT_F32 ? R_32F : R_16BF;
    int ids[128], nids = 0;
    if (get_ids(lt->handle, COMPUTE_32F, R_32F, adt, adt, odt, odt, 128, ids, &nids) != CUBLAS_STATUS_SUCCESS)
        return;
    if (nids > 128) nids = 128;
    RtLtAlgo keep[VT_GEMM_SWEEP_KEEP];
    size_t keep_ws[VT_GEMM_SWEEP_KEEP];
    float keep_ms[VT_GEMM_SWEEP_KEEP];
    int nkeep = 0, tried = 0;
    bool stop = false;
    float sbest = *best;  // fastest per-run time seen so far (heuristic winner or screened configuration)
    static const int splits[] = {1, 2, 3, 4, 5, 6, 8, 9};
    for (int ii = 0; ii < nids && !stop; ++ii) {
        RtLtAlgo base;
        if (init(lt->handle, COMPUTE_32F, R_32F, adt, adt, odt, odt, ids[ii], &base) != CUBLAS_STATUS_SUCCESS)
            continue;
        int tiles[64], stages[64], splitk = 0, swz = 0;
        uint32_t red_mask = 0;
        size_t sz = 0;
        int ntile = 0, nst = 0;
        if (cap(&base, CAP_TILES, tiles, sizeof(tiles), &sz) == CUBLAS_STATUS_SUCCESS) ntile = (int)(sz / sizeof(int));
        if (cap(&base, CAP_STAGES, stages, sizeof(stages), &sz) == CUBLAS_STATUS_SUCCESS) nst = (int)(sz / sizeof(int));
        if (ntile > 64) ntile = 64;
        if (nst > 64) nst = 64;
        if (ntile <= 0) { tiles[0] = 0; ntile = 1; }
        if (nst <= 0) { stages[0] = 0; nst = 1; }
        (void)cap(&base, CAP_SPLITK, &splitk, sizeof(splitk), &sz);
        (void)cap(&base, CAP_SWZ, &swz, sizeof(swz), &sz);
        (void)cap(&base, CAP_RED, &red_mask, sizeof(red_mask), &sz);
        for (int t = ntile - 1; t >= 0 && !stop; --t)
            for (int g = 0; g < nst && !stop; ++g)
                for (int si = 0; si < 8 && !stop; ++si)
                    for (int sw = 0; sw <= (swz ? 1 : 0) && !stop; ++sw)
                        for (uint32_t red = 1; red <= 2 && !stop; ++red) {
                            if (tried >= VT_GEMM_SWEEP_MAX || rt_vit_now_ns() > screen_deadline) {
                                stop = true;
                                break;
                            }
                            int sk = splits[si];
                            if (force_sk && sk <= 1) continue;
                            if (sk > 1 && (!splitk || !(red_mask & red))) continue;
                            if (sk > 1 && e->out_dt == DT_BF16 && red != (uint32_t)RT_LT_RED_COMPUTE_TYPE) continue;
                            if (sk == 1 && red != 1) continue;
                            uint32_t r2 = sk > 1 ? red : 0u;
                            RtLtAlgo cfg = base;
                            RtLtHeuristic chk;
                            if (lt->algo_cfg_set(&cfg, CFG_TILE, &tiles[t], sizeof(int)) != CUBLAS_STATUS_SUCCESS ||
                                lt->algo_cfg_set(&cfg, CFG_STAGES, &stages[g], sizeof(int)) != CUBLAS_STATUS_SUCCESS ||
                                lt->algo_cfg_set(&cfg, CFG_SPLITK, &sk, sizeof(int)) != CUBLAS_STATUS_SUCCESS ||
                                lt->algo_cfg_set(&cfg, CFG_SWZ, &sw, sizeof(int)) != CUBLAS_STATUS_SUCCESS ||
                                lt->algo_cfg_set(&cfg, CFG_RED, &r2, sizeof(r2)) != CUBLAS_STATUS_SUCCESS)
                                continue;
                            if (rt_vit_now_ns() > screen_deadline) {
                                stop = true;
                                break;
                            }
                            memset(&chk, 0, sizeof(chk));
                            if (lt->algo_check(lt->handle, e->op, e->first, e->second, e->out, e->out, &cfg, &chk) !=
                                    CUBLAS_STATUS_SUCCESS ||
                                chk.state != CUBLAS_STATUS_SUCCESS || (int64_t)chk.workspace_size > e->ws)
                                continue;
                            if (rt_vit_now_ns() >= screen_deadline) {
                                stop = true;
                                break;
                            }
                            ++tried;
                            bool screen_timed_out = false;
                            float ms = rt_vit_gemm_time(st, e, &cfg, chk.workspace_size, a, b, d, ws, ev0, ev1, 3,
                                                        VT_GEMM_SWEEP_BAIL * sbest, screen_deadline, &screen_timed_out);
                            if (screen_timed_out) {
                                stop = true;
                                break;
                            }
                            if (!isfinite(ms)) continue;
                            if (ms < sbest) sbest = ms;
                            int at = nkeep < VT_GEMM_SWEEP_KEEP ? nkeep++ : -1;
                            if (at < 0) {
                                int worst = 0;
                                for (int q = 1; q < nkeep; ++q) if (keep_ms[q] > keep_ms[worst]) worst = q;
                                if (ms >= keep_ms[worst]) continue;
                                at = worst;
                            }
                            keep[at] = cfg;
                            keep_ws[at] = chk.workspace_size;
                            keep_ms[at] = ms;
                        }
    }
    /* Sort finalists fastest-first so even an early hard-deadline stop evaluates the top candidates. */
    for (int i = 0; i < nkeep; ++i)
        for (int j = i + 1; j < nkeep; ++j)
            if (keep_ms[j] < keep_ms[i]) {
                RtLtAlgo ta = keep[i]; keep[i] = keep[j]; keep[j] = ta;
                size_t tw = keep_ws[i]; keep_ws[i] = keep_ws[j]; keep_ws[j] = tw;
                float tm = keep_ms[i]; keep_ms[i] = keep_ms[j]; keep_ms[j] = tm;
            }
    rt_vit_retime_finalists(st, e, keep, keep_ws, keep_ms, nkeep, a, b, d, ws, ev0, ev1, deadline, best);
}

/* Times every heuristic candidate (2 warmups + 7 timed runs each, CUDA events, outside capture), then runs the
 * FP32 / BF16 configuration sweep, and keeps the fastest; returns false only when no candidate runs. */
static bool rt_vit_gemm_tune(RtState *st, VtGemmCache *c, VtGemmEntry *e, CUdeviceptr a, CUdeviceptr b,
                             CUdeviceptr d, CUdeviceptr ws, char *errcode, char *errbuf, size_t errsz) {
    struct RtCublasLt *lt = st->cublaslt;
    RtLtHeuristic cand[VT_GEMM_CANDS];
    int count = 0;
    cublasStatus_t s = lt->heuristic(lt->handle, e->op, e->first, e->second, e->out, e->out, c->pref, VT_GEMM_CANDS,
                                     cand, &count);
    CUevent ev0 = NULL, ev1 = NULL;
    if (!st->cu.cuEventCreate || !st->cu.cuEventRecord || !st->cu.cuEventSynchronize || !st->cu.cuEventElapsedTime ||
        !st->cu.cuEventDestroy_v2) {
        VT_ERR("ERR_UNSUPPORTED", "VIT_GEMM: CUDA event timing is unavailable for algorithm search");
        return false;
    }
    if (s != CUBLAS_STATUS_SUCCESS || count <= 0 || st->cu.cuEventCreate(&ev0, 0) != CUDA_SUCCESS ||
        st->cu.cuEventCreate(&ev1, 0) != CUDA_SUCCESS) {
        if (ev0) st->cu.cuEventDestroy_v2(ev0);
        VT_ERR("ERR_UNSUPPORTED", "VIT_GEMM: no cuBLASLt heuristic for %dx%dx%d (status %d)", e->m, e->n, e->k, (int)s);
        return false;
    }
    const bool force_sk = rt_vit_force_splitk_test(e);
    /* Ramp GPU clocks to steady boost before timing candidate 0 (avoids cold-clock bias after weight I/O). */
    for (int i = 0; i < count; ++i) {
        if (cand[i].state != CUBLAS_STATUS_SUCCESS || (int64_t)cand[i].workspace_size > e->ws ||
            rt_vit_bf16_bad_splitk(lt, &cand[i].algo, e->out_dt) ||
            (force_sk && rt_vit_algo_splitk(lt, &cand[i].algo, NULL) < 2))
            continue;
        for (int r = 0; r < 12; ++r)
            (void)rt_vit_gemm_run(st, e, &cand[i].algo, cand[i].workspace_size, a, b, d, ws);
        (void)st->cu.cuStreamSynchronize(st->cu.stream);
        break;
    }
    float best = INFINITY;
    for (int i = 0; i < count; ++i) {
        if (cand[i].state != CUBLAS_STATUS_SUCCESS || (int64_t)cand[i].workspace_size > e->ws ||
            rt_vit_bf16_bad_splitk(lt, &cand[i].algo, e->out_dt) ||
            (force_sk && rt_vit_algo_splitk(lt, &cand[i].algo, NULL) < 2))
            continue;
        float ms = rt_vit_gemm_time(st, e, &cand[i].algo, cand[i].workspace_size, a, b, d, ws, ev0, ev1, 7, 0.f, 0, NULL);
        if (ms < best) {
            best = ms;
            e->algo = cand[i].algo;
            e->algo_ws = cand[i].workspace_size;
        }
    }
    if (isfinite(best) || force_sk) rt_vit_gemm_sweep(st, e, a, b, d, ws, ev0, ev1, &best, force_sk);
    st->cu.cuEventDestroy_v2(ev0);
    st->cu.cuEventDestroy_v2(ev1);
    if (!isfinite(best)) {
        VT_ERR("ERR_UNSUPPORTED", "VIT_GEMM: no runnable cuBLASLt candidate for %dx%dx%d", e->m, e->n, e->k);
        return false;
    }
    if (force_sk) {
        uint32_t red = 0;
        int32_t sk = rt_vit_algo_splitk(lt, &e->algo, &red);
        if (sk < 2 || red != (uint32_t)RT_LT_RED_COMPUTE_TYPE) {
            VT_ERR("ERR_UNSUPPORTED", "VIT_GEMM: forced split-K proof failed (sk=%d red=%u)", sk, red);
            return false;
        }
        fprintf(stderr, "[VIT_SPLITK_PROOF] M=%d N=%d K=%d splitK=%d red=%u\n", e->m, e->n, e->k, sk, red);
        fflush(stderr);
    }
    e->ms = best;
    return true;
}

static int rt_vit_gemm_epilogue(const char *s) {
    if (strcmp(s, "none") == 0) return RT_LT_NONE;
    if (strcmp(s, "bias") == 0) return RT_LT_BIAS;
    if (strcmp(s, "gelu_bias") == 0) return RT_LT_GELU_BIAS;
    if (strcmp(s, "gelu_aux_bias") == 0) return RT_LT_GELU_AUX_BIAS;
    if (strcmp(s, "dgelu_bgrad") == 0) return RT_LT_DGELU_BGRAD;
    return 0;
}

/* Finds or creates (tuning outside capture) the cache entry of one GEMM shape. */
static VtGemmEntry *rt_vit_gemm_entry(RtState *st, VtGemmEntry key, CUdeviceptr pa, CUdeviceptr pb, CUdeviceptr pd,
                                      CUdeviceptr pbias, CUdeviceptr paux, CUdeviceptr pws,
                                      char *errcode, char *errbuf, size_t errsz) {
    struct RtCublasLt *lt = st->cublaslt;
    if (!st->cu.vit_gemm && st->cu.is_capturing) {
        VT_ERR("ERR_CAPTURE", "VIT_GEMM %dx%dx%d is not tuned (run it once before CUDA Graph capture)", key.m, key.n,
               key.k);
        return NULL;
    }
    if (!st->cu.vit_gemm) {
        VtGemmCache *c = (VtGemmCache *)calloc(1, sizeof(VtGemmCache));
        if (!c || lt->pref_create(&c->pref) != CUBLAS_STATUS_SUCCESS) {
            free(c);
            VT_ERR("ERR_OOM", "VIT_GEMM: cache allocation failed");
            return NULL;
        }
        st->cu.vit_gemm = c;
    }
    VtGemmCache *c = (VtGemmCache *)st->cu.vit_gemm;
    int free_slot = -1, lru = 0;
    c->clock++;
    for (int i = 0; i < VT_GEMM_CACHE; ++i) {
        VtGemmEntry *e = &c->e[i];
        if (!e->used) {
            if (free_slot < 0) free_slot = i;
            continue;
        }
        if (e->stamp < c->e[lru].stamp || !c->e[lru].used) lru = i;
        if (e->m == key.m && e->n == key.n && e->k == key.k && e->ta == key.ta && e->tb == key.tb && e->ep == key.ep &&
            e->dt == key.dt && e->out_dt == key.out_dt && e->ws == key.ws) {
            e->stamp = c->clock;
            cublasStatus_t bs = rt_vit_gemm_bind(lt, e, pbias, paux);
            if (bs != CUBLAS_STATUS_SUCCESS) {
                VT_ERR("ERR_CUDA", "VIT_GEMM: rebinding epilogue pointers failed (status %d)", (int)bs);
                return NULL;
            }
            return e;
        }
    }
    if (!st->cu.is_capturing && free_slot < 0) {
        /* Full: evict the least recently used shape (captured graphs keep their own launches). */
        VtGemmEntry *old = &c->e[lru];
        if (old->out) lt->layout_destroy(old->out);
        if (old->second) lt->layout_destroy(old->second);
        if (old->first) lt->layout_destroy(old->first);
        if (old->op) lt->op_destroy(old->op);
        memset(old, 0, sizeof(*old));
        free_slot = lru;
    }
    if (st->cu.is_capturing || free_slot < 0) {
        VT_ERR("ERR_CAPTURE", "VIT_GEMM %dx%dx%d is not tuned (run it once before CUDA Graph capture)", key.m, key.n,
               key.k);
        return NULL;
    }
    if (c->pref_ws != key.ws) {
        uint64_t w = (uint64_t)key.ws;
        (void)lt->pref_set(c->pref, RT_LT_PREF_MAX_WORKSPACE_BYTES, &w, sizeof(w));
        c->pref_ws = key.ws;
    }
    /* For BF16 output, restrict split-K reduction to FP32 COMPUTE_TYPE (never INPLACE or OUTPUT_TYPE).
     * For FP32 output, allow all reduction schemes (all reduce in FP32). */
    {
        const uint32_t reduction =
            (key.out_dt == DT_BF16) ? (uint32_t)RT_LT_RED_COMPUTE_TYPE : (uint32_t)RT_LT_RED_ALL;
        (void)lt->pref_set(c->pref, RT_LT_PREF_REDUCTION_SCHEME_MASK, &reduction, sizeof(reduction));
    }
    VtGemmEntry *e = &c->e[free_slot];
    *e = key;
    if (rt_vit_gemm_desc(lt, e, pbias, paux) != CUBLAS_STATUS_SUCCESS ||
        !rt_vit_gemm_tune(st, c, e, pa, pb, pd, pws, errcode, errbuf, errsz)) {
        if (e->out) lt->layout_destroy(e->out);
        if (e->second) lt->layout_destroy(e->second);
        if (e->first) lt->layout_destroy(e->first);
        if (e->op) lt->op_destroy(e->op);
        memset(e, 0, sizeof(*e));
        if (!errcode[0]) VT_ERR("ERR_CUDA", "VIT_GEMM: descriptor setup failed");
        return NULL;
    }
    e->used = true;
    e->stamp = c->clock;
    return e;
}

/* VIT_GEMM a b d bias aux ws M N K ta tb epilogue
 * Row-major D[M,N] = op(A) op(B) with epilogue none | bias | gelu_bias | gelu_aux_bias (aux = GELU input,
 * [M,N]) | dgelu_bgrad (aux = saved GELU input, bias = dbias output); A, B, D, bias, aux share one dtype
 * (f32 or bf16), except epilogue=none which also allows mixed bf16 x bf16 -> f32 D (wgrad), all 256-byte
 * aligned; ws is a caller-owned workspace slot (its byte size bounds split-K). */
static bool rt_vit_gemm(RtState *st, char **toks, int ntoks, char *errcode, char *errbuf, size_t errsz) {
    XfArg a[6];
    int m = 0, n = 0, k = 0, ta = 0, tb = 0;
    int ep = ntoks == 15 ? rt_vit_gemm_epilogue(toks[14]) : 0;
    if (ntoks != 15 || !ep || !rt_vit_args(st, toks, 3, 6, a, errcode, errbuf, errsz) ||
        !rt_xf_int(toks[9], 1, XF_MAX_DIM, &m) || !rt_xf_int(toks[10], 1, XF_MAX_DIM, &n) ||
        !rt_xf_int(toks[11], 1, XF_MAX_DIM, &k) || !rt_xf_int(toks[12], 0, 1, &ta) || !rt_xf_int(toks[13], 0, 1, &tb) ||
        (n & 7)) {
        VT_ERR("ERR_PARSE", "VIT_GEMM a b d bias aux ws M N K ta tb none|bias|gelu_bias|gelu_aux_bias|dgelu_bgrad (N %% 8 == 0)");
        return false;
    }
    if (a[0].present && a[0].dt == DT_F32 &&
        (ep == RT_LT_GELU_BIAS || ep == RT_LT_GELU_AUX_BIAS || ep == RT_LT_DGELU_BGRAD)) {
        VT_ERR("ERR_UNSUPPORTED",
               "VIT_GEMM: FP32 GELU/dGELU cuBLASLt epilogues are disallowed (use VIT_BIAS_GELU / VIT_DGELU_BGRAD)");
        return false;
    }
    char lt_err[256] = {0};
    if (!st->cublaslt && !st->cu.is_capturing) (void)rt_cublaslt_init(st, lt_err, sizeof(lt_err));
    if (!st->cublaslt || !st->cublaslt->handle) {
        if (st->cu.is_capturing) {
            VT_ERR("ERR_UNSUPPORTED", "VIT_GEMM: cuBLASLt unavailable (initialize it outside CUDA Graph capture)");
        } else {
            VT_ERR("ERR_UNSUPPORTED", "VIT_GEMM: cuBLASLt unavailable%s%s", lt_err[0] ? ": " : "", lt_err);
        }
        return false;
    }
    bool need_bias = ep != RT_LT_NONE, need_aux = ep == RT_LT_GELU_AUX_BIAS || ep == RT_LT_DGELU_BGRAD;
    int64_t mk = (int64_t)m * k, kn = (int64_t)k * n, mn = (int64_t)m * n;
    if (!rt_xf_need(&a[0], true, XF_FLOAT, mk, "a", errcode, errbuf, errsz) ||
        !rt_xf_need(&a[1], true, XF_FLOAT, kn, "b", errcode, errbuf, errsz) ||
        !rt_xf_need(&a[2], true, XF_FLOAT, mn, "d", errcode, errbuf, errsz) ||
        !rt_xf_need(&a[3], need_bias, XF_FLOAT, n, "bias", errcode, errbuf, errsz) ||
        !rt_xf_need(&a[4], need_aux, XF_FLOAT, mn, "aux", errcode, errbuf, errsz) ||
        !rt_xf_need(&a[5], true, XF_FLOAT, 1, "ws", errcode, errbuf, errsz)) return false;
    if ((a[3].present && !need_bias) || (a[4].present && !need_aux)) {
        VT_ERR("ERR_INVALID_ARG", "VIT_GEMM: bias / aux given for an epilogue that does not use them");
        return false;
    }
    for (int i = 0; i < 5; ++i) {
        if (!a[i].present) continue;
        bool mixed_out = (i == 2 && ep == RT_LT_NONE && a[0].dt == DT_BF16 && a[2].dt == DT_F32);
        if ((!mixed_out && a[i].dt != a[0].dt) || (a[i].ptr & 255u)) {
            VT_ERR("ERR_INVALID_ARG", "VIT_GEMM: operand %d must share A's dtype and be 256-byte aligned", i);
            return false;
        }
    }
    if (a[5].ptr & 255u) {
        VT_ERR("ERR_INVALID_ARG", "VIT_GEMM: workspace must be 256-byte aligned");
        return false;
    }
    bool dgelu = ep == RT_LT_DGELU_BGRAD;
    const XfArg *outs[] = {&a[2], dgelu ? &a[3] : &a[4], &a[5]};
    const XfArg *ins[] = {&a[0], &a[1], dgelu ? &a[4] : &a[3]};
    int64_t wsn = a[5].avail * (int64_t)rt_dtype_size(a[5].dt);
    const int64_t no[] = {mn, dgelu ? n : mn, a[5].avail}, ni[] = {mk, kn, dgelu ? mn : n};
    if (!rt_xf_check_disjoint("VIT_GEMM", outs, no, 3, ins, ni, need_bias ? 3 : 2,
                              errcode, errbuf, errsz)) return false;
    VtGemmEntry key;
    memset(&key, 0, sizeof(key));
    key.m = m; key.n = n; key.k = k; key.ta = ta; key.tb = tb; key.ep = ep;
    key.dt = (int)a[0].dt; key.out_dt = (int)a[2].dt; key.ws = wsn;
    VtGemmEntry *e = rt_vit_gemm_entry(st, key, a[0].ptr, a[1].ptr, a[2].ptr, rt_xf_p(&a[3]), rt_xf_p(&a[4]),
                                       a[5].ptr, errcode, errbuf, errsz);
    if (!e) return false;
    cublasStatus_t s = rt_vit_gemm_run(st, e, &e->algo, e->algo_ws, a[0].ptr, a[1].ptr, a[2].ptr, a[5].ptr);
    if (s != CUBLAS_STATUS_SUCCESS) {
        rt_cgraph_mark_failed(st);
        VT_ERR("ERR_CUDA", "VIT_GEMM cuBLASLt matmul failed: status=%d", (int)s);
        return false;
    }
    st->cublas_calls++;
    return true;
}

/* VIT_BIAS_GELU y bias u M N: f32 u[r,c] = gelu_tanh(y[r,c] + bias[c]); u may alias y exactly in place;
 * N % 4 == 0; all operands 16-byte aligned. */
static bool rt_vit_bias_gelu(RtState *st, char **toks, int ntoks, char *errcode, char *errbuf, size_t errsz) {
    XfArg a[3];
    int m = 0, n = 0;
    if (ntoks != 8 || !rt_vit_args(st, toks, 3, 3, a, errcode, errbuf, errsz) ||
        !rt_xf_int(toks[6], 1, XF_MAX_DIM, &m) || !rt_xf_int(toks[7], 4, 1 << 20, &n) || (n & 3) ||
        (int64_t)m * n > XF_MAX_DIM) {
        VT_ERR("ERR_PARSE", "VIT_BIAS_GELU y bias u M N (N %% 4 == 0, M*N <= XF_MAX_DIM)");
        return false;
    }
    int64_t mn = (int64_t)m * n;
    if (!rt_xf_need(&a[0], true, XF_F32, mn, "y", errcode, errbuf, errsz) ||
        !rt_xf_need(&a[1], true, XF_F32, n, "bias", errcode, errbuf, errsz) ||
        !rt_xf_need(&a[2], true, XF_F32, mn, "u", errcode, errbuf, errsz) ||
        !rt_vit_aligned(a, 3, errcode, errbuf, errsz)) return false;
    const XfArg *outs_u[] = {&a[2]}, *ins_u[] = {&a[1]};
    const int64_t no_u[] = {mn}, ni_u[] = {n};
    if (!rt_xf_check_disjoint("VIT_BIAS_GELU", outs_u, no_u, 1, ins_u, ni_u, 1, errcode, errbuf, errsz) ||
        !rt_xf_check_exact_alias("VIT_BIAS_GELU", &a[2], mn, &a[0], mn, true, errcode, errbuf, errsz))
        return false;
    CUdeviceptr py = a[0].ptr, pb = a[1].ptr, pu = a[2].ptr;
    void *params[] = {&py, &pb, &pu, &m, &n};
    unsigned gx = (unsigned)(((int64_t)m * (n >> 2) + 255) / 256);
    return rt_vit_launch(st, VT_FN_BIAS_GELU_F32, gx, 1u, 1u, 256u, 0u, params, errcode, errbuf, errsz);
}

/* VIT_DGELU_BGRAD upre bias du db work M N: f32 in-place du *= dgelu_tanh(upre + bias?) (bias may be "0")
 * and deterministic db = colsum(du) through work (f32 scratch of ceil(M/64) * N elements); N % 4 == 0;
 * all present operands 16-byte aligned. */
static bool rt_vit_dgelu_bgrad(RtState *st, char **toks, int ntoks, char *errcode, char *errbuf, size_t errsz) {
    XfArg a[5];
    int m = 0, n = 0;
    if (ntoks != 10 || !rt_vit_args(st, toks, 3, 5, a, errcode, errbuf, errsz) ||
        !rt_xf_int(toks[8], 1, 65535 * 64, &m) || !rt_xf_int(toks[9], 4, 1 << 20, &n) || (n & 3) ||
        (int64_t)m * n > XF_MAX_DIM) {
        VT_ERR("ERR_PARSE", "VIT_DGELU_BGRAD upre bias du db work M N (N %% 4 == 0, M <= 4194240)");
        return false;
    }
    int64_t mn = (int64_t)m * n, nblk = (m + 63) / 64;
    if (!rt_xf_need(&a[0], true, XF_F32, mn, "upre", errcode, errbuf, errsz) ||
        !rt_xf_need(&a[1], false, XF_F32, n, "bias", errcode, errbuf, errsz) ||
        !rt_xf_need(&a[2], true, XF_F32, mn, "du", errcode, errbuf, errsz) ||
        !rt_xf_need(&a[3], true, XF_F32, n, "db", errcode, errbuf, errsz) ||
        !rt_xf_need(&a[4], true, XF_F32, nblk * n, "work", errcode, errbuf, errsz) ||
        !rt_vit_aligned(a, 5, errcode, errbuf, errsz)) return false;
    const XfArg *outs1[] = {&a[2], &a[3], &a[4]}, *ins1[] = {&a[0], &a[1]};
    const int64_t no1[] = {mn, n, nblk * n}, ni1[] = {mn, n};
    const XfArg *outs2[] = {&a[3], &a[4]}, *ins2[] = {&a[2]};
    const int64_t no2[] = {n, nblk * n}, ni2[] = {mn};
    if (!rt_xf_check_disjoint("VIT_DGELU_BGRAD", outs1, no1, 3, ins1, ni1, 2, errcode, errbuf, errsz) ||
        !rt_xf_check_disjoint("VIT_DGELU_BGRAD", outs2, no2, 2, ins2, ni2, 1, errcode, errbuf, errsz) ||
        rt_xf_overlaps(&a[3], n, &a[4], nblk * n)) {
        if (!errcode[0]) VT_ERR("ERR_INVALID_ARG", "VIT_DGELU_BGRAD: db and work must be disjoint");
        return false;
    }
    CUdeviceptr pup = a[0].ptr, pb = rt_xf_p(&a[1]), pdu = a[2].ptr, pdb = a[3].ptr, pw = a[4].ptr;
    void *params[] = {&pup, &pb, &pdu, &pw, &m, &n};
    if (!rt_vit_launch(st, VT_FN_DGELU_BGRAD_F32, (unsigned)(((n >> 2) + 127) / 128), (unsigned)nblk, 1u, 128u, 0u,
                       params, errcode, errbuf, errsz)) return false;
    return rt_vit_part_reduce(st, pw, (int)nblk, 1, n, pdb, 0, 0, errcode, errbuf, errsz);
}

/* Returns 1 on success, -1 for a rejected request, and 0 for another verb. */
static int rt_cuda_vit_try_dispatch(RtState *st, const char *verb, char **toks, int ntoks,
                                    char *errcode, char *errbuf, size_t errsz) {
    if (strncmp(verb, "VIT_", 4) != 0) return 0;
    if (!rt_vit_load(st, errcode, errbuf, errsz)) return -1;
    bool ok;
    if (strcmp(verb, "VIT_PREPARE") == 0) {
        ok = ntoks == 3;
        if (!ok) VT_ERR("ERR_PARSE", "VIT_PREPARE takes no arguments");
    }
    else if (strcmp(verb, "VIT_PATCHIFY") == 0) ok = rt_vit_patchify(st, toks, ntoks, errcode, errbuf, errsz);
    else if (strcmp(verb, "VIT_LN") == 0) ok = rt_vit_ln(st, toks, ntoks, errcode, errbuf, errsz);
    else if (strcmp(verb, "VIT_ATTN_FWD") == 0) ok = rt_vit_attn_fwd(st, toks, ntoks, errcode, errbuf, errsz);
    else if (strcmp(verb, "VIT_ATTN_BWD") == 0) ok = rt_vit_attn_bwd(st, toks, ntoks, errcode, errbuf, errsz);
    else if (strcmp(verb, "VIT_LN_BWD") == 0) ok = rt_vit_ln_bwd(st, toks, ntoks, errcode, errbuf, errsz);
    else if (strcmp(verb, "VIT_COLSUM") == 0) ok = rt_vit_colsum(st, toks, ntoks, errcode, errbuf, errsz);
    else if (strcmp(verb, "VIT_EMBED_BWD") == 0) ok = rt_vit_embed_bwd(st, toks, ntoks, errcode, errbuf, errsz);
    else if (strcmp(verb, "VIT_TRANSPOSE") == 0) ok = rt_vit_transpose(st, toks, ntoks, errcode, errbuf, errsz);
    else if (strcmp(verb, "VIT_ADAMW") == 0) ok = rt_vit_adamw(st, toks, ntoks, errcode, errbuf, errsz);
    else if (strcmp(verb, "VIT_BIAS_GELU") == 0) ok = rt_vit_bias_gelu(st, toks, ntoks, errcode, errbuf, errsz);
    else if (strcmp(verb, "VIT_DGELU_BGRAD") == 0) ok = rt_vit_dgelu_bgrad(st, toks, ntoks, errcode, errbuf, errsz);
    else if (strcmp(verb, "VIT_GEMM") == 0) ok = rt_vit_gemm(st, toks, ntoks, errcode, errbuf, errsz);
    else {
        VT_ERR("ERR_PARSE", "unknown ViT verb %s", verb);
        return -1;
    }
    return ok ? 1 : -1;
}

#undef VT_ERR
#endif /* ALIEN_ML_RT_CUDA_VIT_FUSED_H */
