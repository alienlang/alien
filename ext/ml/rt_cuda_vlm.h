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
#include <stddef.h>

#if defined(ALIEN_ML_HAVE_GENERATED_PTX) && !defined(ALIEN_ML_HAVE_W4D_LEAVES)
#error "rt_cuda_vlm.h requires -DALIEN_ML_HAVE_W4D_LEAVES + W4D leaf .o on PTX builds"
#endif

#ifdef ALIEN_ML_HAVE_GENERATED_PTX
#include "rt_cuda_vlm_ptx.h"
#endif

#define RT_VLM_D80_SMEM_BM64 45056u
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

typedef struct {
    uint64_t present, dtype, numel, ptr, nbytes;
} W4dVlmSlot;
typedef struct {
    uint64_t op, flags;
    int64_t p[9];
    uint64_t f0, nslots;
} W4dVlmReq;
typedef struct {
    uint64_t gx, gy, bx, smem, aux0, aux1;
} W4dVlmPlan;

_Static_assert(sizeof(W4dVlmSlot) == 40 && offsetof(W4dVlmSlot, present) == 0 && offsetof(W4dVlmSlot, dtype) == 8 &&
                   offsetof(W4dVlmSlot, numel) == 16 && offsetof(W4dVlmSlot, ptr) == 24 &&
                   offsetof(W4dVlmSlot, nbytes) == 32,
               "W4dVlmSlot layout");
_Static_assert(sizeof(W4dVlmReq) == 104 && offsetof(W4dVlmReq, op) == 0 && offsetof(W4dVlmReq, flags) == 8 &&
                   offsetof(W4dVlmReq, p) == 16 && offsetof(W4dVlmReq, f0) == 88 && offsetof(W4dVlmReq, nslots) == 96,
               "W4dVlmReq layout");
_Static_assert(sizeof(W4dVlmPlan) == 48 && offsetof(W4dVlmPlan, gx) == 0 && offsetof(W4dVlmPlan, gy) == 8 &&
                   offsetof(W4dVlmPlan, bx) == 16 && offsetof(W4dVlmPlan, smem) == 24 &&
                   offsetof(W4dVlmPlan, aux0) == 32 && offsetof(W4dVlmPlan, aux1) == 40,
               "W4dVlmPlan layout");
_Static_assert(DT_F32 == 0 && DT_I32 == 2 && DT_BF16 == 8 && DT_U8 == 9, "VLM RtDtype pin");

#ifdef ALIEN_ML_HAVE_W4D_LEAVES
extern int64_t w4d_vlm_plan_op(const uint8_t *req, int64_t rlen, const uint8_t *slots, int64_t slen, uint8_t *out,
                               int64_t olen);
extern int64_t w4d_vlm_vit_rope_fill(const uint8_t *tbl, int64_t tlen, uint8_t *hc, int64_t clen, uint8_t *hs,
                                     int64_t slen);
#endif

#define RT_VLM_ERR(code, fmt, ...)                                                                                     \
    do {                                                                                                               \
        snprintf(errcode, 64, "%s", (code));                                                                           \
        snprintf(errbuf, errsz, fmt, ##__VA_ARGS__);                                                                   \
    } while (0)

#ifdef ALIEN_ML_HAVE_W4D_LEAVES
static bool rt_vlm_ensure_module(RtState *st, char *errcode, char *errbuf, size_t errsz) {
    if (st->cu.vlm_mod)
        return true;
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
        "vlm_patchify_rgb_bf16",   "vlm_add_pos_embed_bf16", "vlm_vit_qkv_rope_pad_bf16",
        "vlm_vit_attn_unpad_bf16", "vlm_mrope_gather",       "vlm_scatter_bf16",
        "vlm_rope_gather_delta",   "vlm_add_bf16",           "vlm_prefill_qknorm_mrope_kv_bf16"};
    CUmodule mod = NULL;
    CUresult r = st->cu.cuModuleLoadDataEx(&mod, RT_VLM_PTX, 0, NULL, NULL);
    if (r != CUDA_SUCCESS) {
        RT_VLM_ERR("ERR_CUDA", "loading VLM PTX module failed: %d", r);
        return false;
    }
    CUfunction fn[RT_VLM_FN_COUNT];
    for (int i = 0; i < RT_VLM_FN_COUNT; ++i) {
        if ((r = st->cu.cuModuleGetFunction(&fn[i], mod, names[i])) != CUDA_SUCCESS) {
            st->cu.cuModuleUnload(mod);
            RT_VLM_ERR("ERR_CUDA", "missing VLM kernel %s: %d", names[i], r);
            return false;
        }
    }
    if (!st->cu.vlm_flash_d80_mod) {
        CUmodule d80m = NULL;
        CUfunction d80f = NULL, d80f128 = NULL;
        if ((r = st->cu.cuModuleLoadDataEx(&d80m, RT_VLM_FLASH_D80_PTX, 0, NULL, NULL)) != CUDA_SUCCESS) {
            st->cu.cuModuleUnload(mod);
            RT_VLM_ERR("ERR_CUDA", "loading D80 flash PTX failed: %d", (int)r);
            return false;
        }
        if ((r = st->cu.cuModuleGetFunction(&d80f, d80m, "vlm_flash_fwd_bf16_d80")) != CUDA_SUCCESS) {
            st->cu.cuModuleUnload(d80m);
            st->cu.cuModuleUnload(mod);
            RT_VLM_ERR("ERR_CUDA", "missing vlm_flash_fwd_bf16_d80: %d", (int)r);
            return false;
        }
        if (st->cu.cuFuncSetAttribute) {
            (void)st->cu.cuFuncSetAttribute(d80f, CU_FUNC_ATTRIBUTE_MAX_DYNAMIC_SHARED_SIZE_BYTES,
                                            (int)RT_VLM_D80_SMEM_BM64);
            (void)st->cu.cuFuncSetAttribute(d80f, CU_FUNC_ATTRIBUTE_PREFERRED_SHARED_MEMORY_CARVEOUT, 100);
            if (st->cu.cuModuleGetFunction(&d80f128, d80m, "vlm_flash_fwd_bf16_d80_bm128") == CUDA_SUCCESS &&
                st->cu.cuFuncSetAttribute(d80f128, CU_FUNC_ATTRIBUTE_MAX_DYNAMIC_SHARED_SIZE_BYTES,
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

static int rt_vlm_launch(RtState *st, int fn, unsigned gx, unsigned gy, unsigned bx, void **params, char *errcode,
                         char *errbuf, size_t errsz) {
    CUresult r = st->cu.cuLaunchKernel(st->cu.vlm_fn[fn], gx, gy, 1u, bx, 1u, 1u, 0u, st->cu.stream, params, NULL);
    if (r != CUDA_SUCCESS) {
        RT_VLM_ERR("ERR_CUDA", "VLM kernel %d launch failed: %d", fn, r);
        return -1;
    }
    st->cuda_launches++;
    return 1;
}

static inline void rt_vlm_fill_slot(const RtSlot *s, W4dVlmSlot *m) {
    if (!s) {
        memset(m, 0, sizeof(*m));
        return;
    }
    m->present = 1u;
    m->dtype = (uint64_t)s->dtype;
    m->numel = s->numel >= 0 ? (uint64_t)s->numel : 0u;
    m->ptr = (uint64_t)s->dev_ptr;
    m->nbytes = (uint64_t)s->nbytes;
}

static bool rt_vlm_resolve_and_plan(RtState *st, char **a, uint64_t op, int ns, uint32_t opt_mask, int nints, int f_idx,
                                    bool f_is_f32, uint64_t flags, RtSlot **slots, int *iv, W4dVlmPlan *plan,
                                    char *errcode, char *errbuf, size_t errsz) {
    W4dVlmReq req;
    W4dVlmSlot sm[11];
    memset(&req, 0, sizeof(req));
    memset(sm, 0, sizeof(sm));
    req.op = op;
    req.flags = flags;
    req.nslots = (uint64_t)ns;
    for (int i = 0; i < nints; ++i) {
        if (!rt_parse_int(a[ns + i], &iv[i])) {
            RT_VLM_ERR("ERR_INVALID_ARG", "VLM op %u: bad integer arg", (unsigned)op);
            return false;
        }
        req.p[i] = (int64_t)iv[i];
    }
    if (f_idx >= 0) {
        char *end = NULL;
        if (f_is_f32) {
            if (a[f_idx][0] == '\0' || isspace((unsigned char)a[f_idx][0])) {
                RT_VLM_ERR("ERR_INVALID_ARG", "VLM op %u: bad float arg", (unsigned)op);
                return false;
            }
            float fv = strtof(a[f_idx], &end);
            if (end == a[f_idx] || *end != '\0') {
                RT_VLM_ERR("ERR_INVALID_ARG", "VLM op %u: bad float arg", (unsigned)op);
                return false;
            }
            uint32_t fb = 0;
            memcpy(&fb, &fv, 4u);
            req.f0 = (uint64_t)fb;
        } else {
            double dv = strtod(a[f_idx], &end);
            if (!end || *end != '\0') {
                RT_VLM_ERR("ERR_INVALID_ARG", "VLM op %u: bad double arg", (unsigned)op);
                return false;
            }
            uint64_t db = 0;
            memcpy(&db, &dv, 8u);
            req.f0 = db;
        }
    }
    for (int i = 0; i < ns; ++i) {
        if (!rt_l3_slot(st, a[i], (opt_mask & (1u << i)) != 0u, &slots[i])) {
            RT_VLM_ERR("ERR_INVALID_ARG", "VLM op %u: invalid or stale slot handle", (unsigned)op);
            return false;
        }
        rt_vlm_fill_slot(slots[i], &sm[i]);
    }
    memset(plan, 0, sizeof(*plan));
    int64_t rc = w4d_vlm_plan_op((const uint8_t *)&req, (int64_t)sizeof(req), (const uint8_t *)sm,
                                 (int64_t)(sizeof(W4dVlmSlot) * (size_t)ns), (uint8_t *)plan, (int64_t)sizeof(*plan));
    if (rc != 0) {
        RT_VLM_ERR("ERR_INVALID_ARG", "VLM op %u: dtype/shape/aliasing/range mismatch", (unsigned)op);
        return false;
    }
    return true;
}

/* VLM_VIT_ROPE_TABLE cos sin grid_t grid_h grid_w merge head_dim theta */
static int rt_vlm_vit_rope_table(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *s[2] = {0};
    int iv[5] = {0};
    W4dVlmPlan pl;
    if (!rt_vlm_resolve_and_plan(st, a, 2u, 2, 0u, 5, 7, false, 0u, s, iv, &pl, errcode, errbuf, errsz))
        return -1;
    if (st->cu.is_capturing) {
        RT_VLM_ERR("ERR_CAPTURE", "VLM_VIT_ROPE_TABLE uploads synchronously; call before capture");
        return -1;
    }
    double theta = strtod(a[7], NULL);
    int gt = iv[0], gh = iv[1], gw = iv[2], ms = iv[3], qtr = (int)pl.bx;
    size_t n = (size_t)(pl.gx * pl.gy);
    size_t tbl_b = 40u + 2u * ((size_t)gh + (size_t)gw) * (size_t)qtr * sizeof(float);
    float *hc = (float *)malloc(n * sizeof(float)), *hs = (float *)malloc(n * sizeof(float));
    uint8_t *tbl = (uint8_t *)malloc(tbl_b);
    double *inv = (double *)malloc((size_t)qtr * sizeof(double));
    if (!hc || !hs || !tbl || !inv) {
        free(hc);
        free(hs);
        free(tbl);
        free(inv);
        RT_VLM_ERR("ERR_OOM", "VLM_VIT_ROPE_TABLE host buffers");
        return -1;
    }
    for (int k = 0; k < qtr; ++k)
        inv[k] = 1.0 / pow(theta, (double)(2 * k) / (double)(2 * qtr));
    uint64_t hdr[5] = {(uint64_t)gt, (uint64_t)gh, (uint64_t)gw, (uint64_t)ms, (uint64_t)qtr};
    memcpy(tbl, hdr, 40u);
    float *rc = (float *)(tbl + 40u), *rs = rc + (size_t)gh * (size_t)qtr;
    float *cc = rs + (size_t)gh * (size_t)qtr, *cs = cc + (size_t)gw * (size_t)qtr;
    for (int r = 0; r < gh; ++r)
        for (int k = 0; k < qtr; ++k) {
            double ar = (double)r * inv[k];
            rc[r * qtr + k] = (float)cos(ar);
            rs[r * qtr + k] = (float)sin(ar);
        }
    for (int col = 0; col < gw; ++col)
        for (int k = 0; k < qtr; ++k) {
            double ac = (double)col * inv[k];
            cc[col * qtr + k] = (float)cos(ac);
            cs[col * qtr + k] = (float)sin(ac);
        }
    int64_t frc =
        w4d_vlm_vit_rope_fill(tbl, (int64_t)tbl_b, (uint8_t *)hc, (int64_t)(n * 4u), (uint8_t *)hs, (int64_t)(n * 4u));
    free(tbl);
    free(inv);
    if (frc != 0) {
        free(hc);
        free(hs);
        RT_VLM_ERR("ERR_INVALID_ARG", "VLM_VIT_ROPE_TABLE fill failed");
        return -1;
    }
    bool cp1 = st->cu.cuMemcpyHtoDAsync_v2 &&
               st->cu.cuMemcpyHtoDAsync_v2(s[0]->dev_ptr, hc, n * 4u, st->cu.stream) == CUDA_SUCCESS;
    bool cp2 = cp1 && st->cu.cuMemcpyHtoDAsync_v2(s[1]->dev_ptr, hs, n * 4u, st->cu.stream) == CUDA_SUCCESS;
    CUresult sr = cp1 ? rt_cuda_sync(st) : CUDA_SUCCESS;
    free(hc);
    free(hs);
    if (!cp2 || sr != CUDA_SUCCESS) {
        st->poisoned = true;
        RT_VLM_ERR("ERR_SESSION_POISONED", "VLM_VIT_ROPE_TABLE upload failed");
        return -1;
    }
    return 1;
}

/* VLM_FLASH_FWD_D80 q k v o lse norm B Hq Hkv Sq Sk scale causal [tok72|bshd] */
static int rt_vlm_flash_fwd_d80(RtState *st, char **a, int bshd, char *errcode, char *errbuf, size_t errsz) {
    if (!st->cu.vlm_flash_d80_fn) {
        RT_VLM_ERR("ERR_UNSUPPORTED", "VLM_FLASH_FWD_D80: call VLM_PREPARE first");
        if (st->cu.is_capturing)
            rt_cgraph_mark_failed(st);
        return -1;
    }
    int iv[6] = {0};
    float scale = 0.0f;
    char *se = NULL;
    uint64_t hs[6] = {0};
    RtSlot *s[6] = {0};
    W4dVlmSlot sm[6];
    W4dVlmReq req;
    W4dVlmPlan pl;
    memset(&req, 0, sizeof(req));
    memset(sm, 0, sizeof(sm));
    memset(&pl, 0, sizeof(pl));
    if (!rt_parse_int(a[6], &iv[0]) || !rt_parse_int(a[7], &iv[1]) || !rt_parse_int(a[8], &iv[2]) ||
        !rt_parse_int(a[9], &iv[3]) || !rt_parse_int(a[10], &iv[4]) || a[11][0] == '\0' ||
        isspace((unsigned char)a[11][0]) || (scale = strtof(a[11], &se), se == a[11] || *se != '\0') ||
        !rt_parse_int(a[12], &iv[5])) {
        RT_VLM_ERR("ERR_INVALID_ARG",
                   "VLM_FLASH_FWD_D80 expects q k v o lse norm B Hq Hkv Sq Sk scale(>0) causal [tok72|bshd]");
        if (st->cu.is_capturing)
            rt_cgraph_mark_failed(st);
        return -1;
    }
    for (int i = 0; i < 6; ++i) {
        if (!rt_parse_u64(a[i], &hs[i]) || (i < 5 && !rt_l3_slot(st, a[i], false, &s[i]))) {
            RT_VLM_ERR("ERR_INVALID_ARG", "VLM_FLASH_FWD_D80: invalid or stale slot handle");
            if (st->cu.is_capturing)
                rt_cgraph_mark_failed(st);
            return -1;
        }
    }
    if (hs[5] != 0u && (!rt_l3_slot(st, a[5], false, &s[5]) || !s[5])) {
        RT_VLM_ERR("ERR_STALE_HANDLE", "VLM_FLASH_FWD_D80: stale norm handle");
        if (st->cu.is_capturing)
            rt_cgraph_mark_failed(st);
        return -1;
    }
    for (int i = 0; i < 6; ++i)
        rt_vlm_fill_slot(s[i], &sm[i]);
    req.op = 10u;
    req.flags = st->cu.vlm_flash_d80_bm128_fn != NULL ? 1u : 0u;
    req.nslots = 6u;
    for (int i = 0; i < 6; ++i)
        req.p[i] = (int64_t)iv[i];
    req.p[6] = (int64_t)bshd;
    uint32_t sb = 0;
    memcpy(&sb, &scale, 4u);
    req.f0 = (uint64_t)sb;
    int64_t rc = w4d_vlm_plan_op((const uint8_t *)&req, (int64_t)sizeof(req), (const uint8_t *)sm, (int64_t)sizeof(sm),
                                 (uint8_t *)&pl, (int64_t)sizeof(pl));
    if (rc != 0) {
        RT_VLM_ERR("ERR_INVALID_ARG", rc == -4 ? "VLM_FLASH_FWD_D80: norm must be f32 with >= 2*B*Hq*Sq elements"
                                               : "VLM_FLASH_FWD_D80: invalid args/dtype/shape/alignment/aliasing");
        if (st->cu.is_capturing)
            rt_cgraph_mark_failed(st);
        return -1;
    }
    if (st->cu.is_capturing && !rt_cuda_flash_capture_slots(st, hs, s[5] ? 6 : 5, errcode, errbuf, errsz)) {
        rt_cgraph_mark_failed(st);
        return -1;
    }
    CUdeviceptr pq = s[0]->dev_ptr, pk = s[1]->dev_ptr, pv = s[2]->dev_ptr, po = s[3]->dev_ptr;
    CUdeviceptr plse = s[4]->dev_ptr, pnorm = s[5] ? s[5]->dev_ptr : (CUdeviceptr)0;
    int Hq = iv[1], Sq = iv[3], Sk = iv[4], causal = iv[5], groups = (int)pl.aux0, out_tok72 = (bshd == 2) ? 1 : 0;
    void *p128[] = {&pq, &pk, &pv, &po, &plse, &Sq, &Sk, &Hq, &scale, &pnorm, &out_tok72};
    void *p64[] = {&pq, &pk, &pv, &po, &plse, &Sq, &Sk, &Hq, &groups, &scale, &causal, &pnorm, &bshd};
    CUfunction fn = pl.aux1 ? st->cu.vlm_flash_d80_bm128_fn : st->cu.vlm_flash_d80_fn;
    CUresult r = st->cu.cuLaunchKernel(fn, (unsigned)pl.gx, (unsigned)pl.gy, 1u, (unsigned)pl.bx, 1u, 1u,
                                       (unsigned)pl.smem, st->cu.stream, pl.aux1 ? p128 : p64, NULL);
    if (r != CUDA_SUCCESS) {
        if (st->cu.is_capturing)
            rt_cgraph_mark_failed(st);
        RT_VLM_ERR("ERR_CUDA", "VLM_FLASH_FWD_D80 launch failed: %d", (int)r);
        return -1;
    }
    st->cuda_launches++;
    return 1;
}

/* Dispatches VLM launch verbs 1,2,4..10 through the unified Alien-S validator + planner. */
/* VLM verb wire grammar (validated & planned by w4d_vlm_plan_op):
 *   VLM_PATCHIFY_RGB_BF16 rgb_u8 patches H W patch_size temporal_patch merge
 *   VLM_ADD_POS_EMBED_BF16 x pos_embed grid_t grid_h grid_w merge num_grid_side D
 *   VLM_VIT_ROPE_TABLE cos sin grid_t grid_h grid_w merge head_dim theta
 *   VLM_VIT_QKV_ROPE_PAD_BF16 qkv cos sin q_pad k_pad v_pad N H D D_pad
 *   VLM_VIT_ATTN_UNPAD_BF16 o_pad out N H D D_pad
 *   VLM_MROPE_GATHER pos_3d cos_tab sin_tab cos_out sin_out S half max_ctx sec_h sec_w
 *   VLM_SCATTER_BF16 dst src indices K S D mode
 *   VLM_ROPE_GATHER_DELTA pos deltas cos_tab sin_tab cos_rows sin_rows B half max_ctx
 *   VLM_ADD_BF16 a b dst N
 *   VLM_PREFILL_QKNORM_MROPE_KV_BF16 qkv qnw knw cos sin slots qo ko vo kc vc S Hq Hkv D bs eps
 * Tensor-Core D=80 FlashAttention-2 dynamic SMEM sizes (BM=64 45,056 B; BM=128 67,584 B).
 * Preload D=80 flash module BEFORE committing vlm_mod (atomic init).
 * [C1] Resolve optional norm handle (0 = no normalizer, else valid CUDA f32 slot).
 * [C2] Overflow-safe bounds, dtypes, shapes, alignment, and non-overlap checked in w4d_vlm_plan_op.
 * [C4] Pin handles for CUDA Graph capture before launch. */
static int rt_vlm_dispatch_kernel(RtState *st, int vi, char **a, char *errcode, char *errbuf, size_t errsz) {
    static const struct {
        uint8_t op, fn, ns, nints;
        int8_t fidx;
        uint16_t opt;
    } cfg[] = {
        {0, 0, 2, 5, -1, 0}, {1, 1, 2, 6, -1, 0}, {2, 0, 2, 5, 7, 0},  {3, 2, 6, 4, -1, 0}, {4, 3, 2, 4, -1, 0},
        {5, 4, 5, 5, -1, 0}, {6, 5, 3, 4, -1, 0}, {7, 6, 6, 3, -1, 0}, {8, 7, 3, 1, -1, 0}, {9, 8, 11, 5, 16, 6},
    };
    const int idx = vi - 1;
    RtSlot *s[11] = {0};
    int iv[6] = {0};
    W4dVlmPlan pl;
    if (!rt_vlm_resolve_and_plan(st, a, cfg[idx].op, cfg[idx].ns, cfg[idx].opt, cfg[idx].nints, cfg[idx].fidx, false,
                                 0u, s, iv, &pl, errcode, errbuf, errsz))
        return -1;
    if (!rt_vlm_ensure_module(st, errcode, errbuf, errsz))
        return -1;
    CUdeviceptr dp[11];
    uint32_t u[6];
    for (int i = 0; i < cfg[idx].ns; ++i)
        dp[i] = s[i] ? s[i]->dev_ptr : (CUdeviceptr)0;
    for (int i = 0; i < cfg[idx].nints; ++i)
        u[i] = (uint32_t)iv[i];
    uint32_t unslots = (uint32_t)pl.aux0;
    float feps = cfg[idx].fidx >= 0 ? (float)strtod(a[cfg[idx].fidx], NULL) : 0.0f;
    void *params[18];
    int np = 0;
    for (int i = 0; i < cfg[idx].ns; ++i)
        params[np++] = &dp[i];
    for (int i = 0; i < cfg[idx].nints; ++i)
        params[np++] = &u[i];
    if (cfg[idx].op == 9u) {
        params[np++] = &unslots;
        params[np++] = &feps;
    }
    return rt_vlm_launch(st, cfg[idx].fn, (unsigned)pl.gx, (unsigned)pl.gy, (unsigned)pl.bx, params, errcode, errbuf,
                         errsz);
}
#endif

/* Returns 1 handled OK, -1 handled error, 0 not a VLM_ verb. */
static int rt_cuda_vlm_try_dispatch(RtState *st, const char *verb, char **toks, int ntoks, char *payload, size_t psz,
                                    char *errcode, char *errbuf, size_t errsz) {
    (void)psz;
    if (strncmp(verb, "VLM_", 4) != 0)
        return 0;
    payload[0] = '\0';
#ifndef ALIEN_ML_HAVE_W4D_LEAVES
    (void)st;
    (void)toks;
    (void)ntoks;
    RT_VLM_ERR("ERR_NO_CUDA", "VLM kernels require -DALIEN_ML_HAVE_W4D_LEAVES");
    return -1;
#else
    static const struct {
        const char *name;
        int nargs;
    } verbs[] = {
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
    for (int i = 0; i < (int)(sizeof(verbs) / sizeof(verbs[0])); ++i)
        if (strcmp(verb, verbs[i].name) == 0)
            vi = i;
    if (vi < 0) {
        RT_VLM_ERR("ERR_PARSE", "unknown VLM verb");
        return -1;
    }
    int d80_bshd = 0;
    bool d80_opt = false;
    if (vi == 11 && ntoks == 3 + 14) {
        if (strcmp(toks[3 + 13], "tok72") == 0) {
            d80_bshd = 2;
            d80_opt = true;
        } else if (strcmp(toks[3 + 13], "bshd") == 0) {
            d80_bshd = 1;
            d80_opt = true;
        }
    }
    if (ntoks != 3 + verbs[vi].nargs && !d80_opt) {
        RT_VLM_ERR("ERR_PARSE", "%s expects %d arguments", verb, verbs[vi].nargs);
        return -1;
    }
    if (!rt_l3_supported(st)) {
        RT_VLM_ERR("ERR_UNSUPPORTED", "VLM kernels require an sm_80+ NVIDIA CUDA device");
        return -1;
    }
    if (vi == 0) {
        return rt_vlm_ensure_module(st, errcode, errbuf, errsz) && rt_q3_ensure_module(st, errcode, errbuf, errsz) &&
                       rt_l3_ensure_module(st, errcode, errbuf, errsz) &&
                       rt_w4t_ensure_module(st, errcode, errbuf, errsz)
                   ? 1
                   : -1;
    }
    if (vi == 3)
        return rt_vlm_vit_rope_table(st, toks + 3, errcode, errbuf, errsz);
    if (vi == 11)
        return rt_vlm_flash_fwd_d80(st, toks + 3, d80_bshd, errcode, errbuf, errsz);
    return rt_vlm_dispatch_kernel(st, vi, toks + 3, errcode, errbuf, errsz);
#endif
}

#endif /* ALIEN_ML_RT_CUDA_VLM_H */
