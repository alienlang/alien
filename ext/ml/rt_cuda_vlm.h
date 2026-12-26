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
 *   VLM_PREFILL_QKNORM_MROPE_KV_BF16 qkv qnw knw cos sin slots qo ko vo kc vc S Hq Hkv D bs eps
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
    uint32_t kind, op, fn, ns, nints, fmode, fidx, opt_mask, d80_bshd, expected_nargs;
} W4dVlmVerbMeta;
typedef struct {
    uint64_t gx, gy, bx, smem, aux0, aux1, nargs;
    uint64_t args[18];
} W4dVlmSched;

_Static_assert(sizeof(W4dVlmSlot) == 40 && offsetof(W4dVlmSlot, present) == 0 && offsetof(W4dVlmSlot, dtype) == 8 &&
                   offsetof(W4dVlmSlot, numel) == 16 && offsetof(W4dVlmSlot, ptr) == 24 &&
                   offsetof(W4dVlmSlot, nbytes) == 32,
               "W4dVlmSlot layout");
_Static_assert(sizeof(W4dVlmReq) == 104 && offsetof(W4dVlmReq, op) == 0 && offsetof(W4dVlmReq, flags) == 8 &&
                   offsetof(W4dVlmReq, p) == 16 && offsetof(W4dVlmReq, f0) == 88 && offsetof(W4dVlmReq, nslots) == 96,
               "W4dVlmReq layout");
_Static_assert(sizeof(W4dVlmVerbMeta) == 40 && offsetof(W4dVlmVerbMeta, expected_nargs) == 36 &&
                   sizeof(W4dVlmSched) == 200 && offsetof(W4dVlmSched, nargs) == 48 &&
                   offsetof(W4dVlmSched, args) == 56,
               "W4dVlmVerbMeta/Sched layout");
_Static_assert(DT_F32 == 0 && DT_I32 == 2 && DT_BF16 == 8 && DT_U8 == 9, "VLM RtDtype pin");

#ifdef ALIEN_ML_HAVE_W4D_LEAVES
extern int64_t w4d_vlm_classify_verb(const uint8_t *verb, int64_t vlen, int64_t ntoks, const uint8_t *last_tok,
                                     int64_t llen, uint8_t *out, int64_t olen);
extern int64_t w4d_vlm_schedule_op(const uint8_t *req, int64_t rlen, const uint8_t *slots, int64_t slen, uint8_t *out,
                                   int64_t olen);
extern int64_t w4d_vlm_vit_rope_synth(int64_t gt, int64_t gh, int64_t gw, int64_t ms, int64_t qtr, int64_t theta_bits,
                                      uint8_t *hc, int64_t clen, uint8_t *hs, int64_t slen);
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

static int rt_vlm_launch_fn(RtState *st, CUfunction fn, W4dVlmSched *sc, const char *what, char *errcode,
                            char *errbuf, size_t errsz) {
    void *params[18] = {0};
    for (uint64_t i = 0; i < sc->nargs && i < 18u; ++i)
        params[i] = &sc->args[i];
    CUresult r = st->cu.cuLaunchKernel(fn, (unsigned)sc->gx, (unsigned)sc->gy, 1u, (unsigned)sc->bx, 1u, 1u,
                                       (unsigned)sc->smem, st->cu.stream, params, NULL);
    if (r != CUDA_SUCCESS) {
        RT_VLM_ERR("ERR_CUDA", "%s launch failed: %d", what, (int)r);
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

/* Unified argument parser, slot resolver, and Typed Alien-S launch scheduler for VLM ops 0..10.
 * Tensor-Core D=80 FlashAttention-2 dynamic SMEM sizes (BM=64 45,056 B; BM=128 67,584 B).
 * Preload D=80 flash module BEFORE committing vlm_mod (atomic init).
 * [C1] Resolve optional norm handle (0 = no normalizer, else valid CUDA f32 slot).
 * [C2] Overflow-safe bounds, dtypes, shapes, alignment, and non-overlap checked in w4d_vlm_schedule_op.
 * [C4] Pin handles for CUDA Graph capture before launch. */
static bool rt_vlm_parse_and_sched(RtState *st, const W4dVlmVerbMeta *vm, char **a, RtSlot **slots, uint64_t *hs,
                                   W4dVlmReq *req, W4dVlmSched *sc, char *errcode, char *errbuf, size_t errsz) {
    W4dVlmSlot sm[11];
    memset(req, 0, sizeof(*req));
    memset(sm, 0, sizeof(sm));
    memset(sc, 0, sizeof(*sc));
    req->op = (uint64_t)vm->op;
    req->nslots = (uint64_t)vm->ns;
    const bool is_d80 = (vm->op == 10u);

    uint32_t total_sc = vm->nints + (vm->fmode != 0u ? 1u : 0u), ii = 0u;
    for (uint32_t k = 0; k < total_sc; ++k) {
        uint32_t pos = vm->ns + k;
        if (vm->fmode != 0u && pos == vm->fidx) {
            char *end = NULL;
            if (vm->fmode == 2u) {
                if (a[pos][0] == '\0' || isspace((unsigned char)a[pos][0]))
                    goto bad_scalar;
                float fv = strtof(a[pos], &end);
                if (end == a[pos] || *end != '\0')
                    goto bad_scalar;
                uint32_t fb = 0;
                memcpy(&fb, &fv, 4u);
                req->f0 = (uint64_t)fb;
            } else {
                double dv = strtod(a[pos], &end);
                if (!end || *end != '\0') {
                    RT_VLM_ERR("ERR_INVALID_ARG", "VLM op %u: bad double arg", vm->op);
                    return false;
                }
                memcpy(&req->f0, &dv, 8u);
                if (vm->op == 9u) {
                    float feps = (float)dv;
                    uint32_t fb = 0;
                    memcpy(&fb, &feps, 4u);
                    req->flags = (uint64_t)fb;
                }
            }
        } else {
            int v = 0;
            if (!rt_parse_int(a[pos], &v)) {
                if (is_d80)
                    goto bad_scalar;
                RT_VLM_ERR("ERR_INVALID_ARG", "VLM op %u: bad integer arg", vm->op);
                return false;
            }
            req->p[ii++] = (int64_t)v;
        }
    }

    if (is_d80) {
        for (uint32_t i = 0; i < 6u; ++i) {
            if (!rt_parse_u64(a[i], &hs[i]) || (i < 5u && !rt_l3_slot(st, a[i], false, &slots[i]))) {
                RT_VLM_ERR("ERR_INVALID_ARG", "VLM_FLASH_FWD_D80: invalid or stale slot handle");
                return false;
            }
        }
        if (hs[5] != 0u && (!rt_l3_slot(st, a[5], false, &slots[5]) || !slots[5])) {
            RT_VLM_ERR("ERR_STALE_HANDLE", "VLM_FLASH_FWD_D80: stale norm handle");
            return false;
        }
        req->flags = st->cu.vlm_flash_d80_bm128_fn != NULL ? 1u : 0u;
        req->p[6] = (int64_t)vm->d80_bshd;
    } else {
        for (uint32_t i = 0; i < vm->ns; ++i) {
            if (!rt_l3_slot(st, a[i], (vm->opt_mask & (1u << i)) != 0u, &slots[i])) {
                RT_VLM_ERR("ERR_INVALID_ARG", "VLM op %u: invalid or stale slot handle", vm->op);
                return false;
            }
        }
    }
    for (uint32_t i = 0; i < vm->ns; ++i)
        rt_vlm_fill_slot(slots[i], &sm[i]);

    int64_t rc = w4d_vlm_schedule_op((const uint8_t *)req, (int64_t)sizeof(*req), (const uint8_t *)sm,
                                     (int64_t)(sizeof(W4dVlmSlot) * (size_t)vm->ns), (uint8_t *)sc,
                                     (int64_t)sizeof(*sc));
    if (rc != 0) {
        if (is_d80) {
            RT_VLM_ERR("ERR_INVALID_ARG", rc == -4 ? "VLM_FLASH_FWD_D80: norm must be f32 with >= 2*B*Hq*Sq elements"
                                                   : "VLM_FLASH_FWD_D80: invalid args/dtype/shape/alignment/aliasing");
        } else {
            RT_VLM_ERR("ERR_INVALID_ARG", "VLM op %u: dtype/shape/aliasing/range mismatch", vm->op);
        }
        return false;
    }
    return true;
bad_scalar:
    RT_VLM_ERR("ERR_INVALID_ARG",
               "VLM_FLASH_FWD_D80 expects q k v o lse norm B Hq Hkv Sq Sk scale(>0) causal [tok72|bshd]");
    return false;
}

/* VLM_VIT_ROPE_TABLE cos sin grid_t grid_h grid_w merge head_dim theta */
static int rt_vlm_vit_rope_table(RtState *st, const W4dVlmVerbMeta *vm, char **a, char *errcode, char *errbuf,
                                 size_t errsz) {
    RtSlot *s[2] = {0};
    W4dVlmReq req;
    W4dVlmSched sc;
    if (!rt_vlm_parse_and_sched(st, vm, a, s, NULL, &req, &sc, errcode, errbuf, errsz))
        return -1;
    if (st->cu.is_capturing) {
        RT_VLM_ERR("ERR_CAPTURE", "VLM_VIT_ROPE_TABLE uploads synchronously; call before capture");
        return -1;
    }
    size_t out_b = (size_t)sc.args[1];
    uint8_t *hc = (uint8_t *)malloc(out_b), *hs = (uint8_t *)malloc(out_b);
    if (!hc || !hs) {
        free(hc);
        free(hs);
        RT_VLM_ERR("ERR_OOM", "VLM_VIT_ROPE_TABLE host buffers");
        return -1;
    }
    if (w4d_vlm_vit_rope_synth(req.p[0], req.p[1], req.p[2], req.p[3], (int64_t)sc.bx, (int64_t)req.f0, hc,
                               (int64_t)out_b, hs, (int64_t)out_b) != 0) {
        free(hc);
        free(hs);
        RT_VLM_ERR("ERR_INVALID_ARG", "VLM_VIT_ROPE_TABLE fill failed");
        return -1;
    }
    bool cp1 = st->cu.cuMemcpyHtoDAsync_v2 &&
               st->cu.cuMemcpyHtoDAsync_v2(s[0]->dev_ptr, hc, out_b, st->cu.stream) == CUDA_SUCCESS;
    bool cp2 = cp1 && st->cu.cuMemcpyHtoDAsync_v2(s[1]->dev_ptr, hs, out_b, st->cu.stream) == CUDA_SUCCESS;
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
static int rt_vlm_flash_fwd_d80(RtState *st, const W4dVlmVerbMeta *vm, char **a, char *errcode, char *errbuf,
                                size_t errsz) {
    if (!st->cu.vlm_flash_d80_fn) {
        RT_VLM_ERR("ERR_UNSUPPORTED", "VLM_FLASH_FWD_D80: call VLM_PREPARE first");
        if (st->cu.is_capturing)
            rt_cgraph_mark_failed(st);
        return -1;
    }
    uint64_t hs[6] = {0};
    RtSlot *s[6] = {0};
    W4dVlmReq req;
    W4dVlmSched sc;
    if (!rt_vlm_parse_and_sched(st, vm, a, s, hs, &req, &sc, errcode, errbuf, errsz) ||
        (st->cu.is_capturing && !rt_cuda_flash_capture_slots(st, hs, s[5] ? 6 : 5, errcode, errbuf, errsz))) {
        if (st->cu.is_capturing)
            rt_cgraph_mark_failed(st);
        return -1;
    }
    CUfunction fn = sc.aux1 ? st->cu.vlm_flash_d80_bm128_fn : st->cu.vlm_flash_d80_fn;
    if (rt_vlm_launch_fn(st, fn, &sc, "VLM_FLASH_FWD_D80", errcode, errbuf, errsz) < 0) {
        if (st->cu.is_capturing)
            rt_cgraph_mark_failed(st);
        return -1;
    }
    return 1;
}
#endif

/* Returns 1 handled OK, -1 handled error, 0 not a VLM_ verb. */
static int rt_cuda_vlm_try_dispatch(RtState *st, const char *verb, char **toks, int ntoks, char *payload, size_t psz,
                                    char *errcode, char *errbuf, size_t errsz) {
    (void)psz;
#ifndef ALIEN_ML_HAVE_W4D_LEAVES
    if (strncmp(verb, "VLM_", 4) != 0)
        return 0;
    payload[0] = '\0';
    (void)st;
    (void)toks;
    (void)ntoks;
    RT_VLM_ERR("ERR_NO_CUDA", "VLM kernels require -DALIEN_ML_HAVE_W4D_LEAVES");
    return -1;
#else
    W4dVlmVerbMeta vm;
    memset(&vm, 0, sizeof(vm));
    const char *last = (ntoks > 3 && toks[ntoks - 1]) ? toks[ntoks - 1] : "";
    int64_t cls = w4d_vlm_classify_verb((const uint8_t *)verb, (int64_t)strlen(verb), (int64_t)ntoks,
                                        (const uint8_t *)last, (int64_t)strlen(last), (uint8_t *)&vm,
                                        (int64_t)sizeof(vm));
    if (cls == 0)
        return 0;
    payload[0] = '\0';
    if (cls == -1) {
        RT_VLM_ERR("ERR_PARSE", "unknown VLM verb");
        return -1;
    }
    if (cls == -2) {
        RT_VLM_ERR("ERR_PARSE", "%s expects %u arguments", verb, vm.expected_nargs);
        return -1;
    }
    if (!rt_l3_supported(st)) {
        RT_VLM_ERR("ERR_UNSUPPORTED", "VLM kernels require an sm_80+ NVIDIA CUDA device");
        return -1;
    }
    if (vm.kind == 0u) {
        return rt_vlm_ensure_module(st, errcode, errbuf, errsz) && rt_q3_ensure_module(st, errcode, errbuf, errsz) &&
                       rt_l3_ensure_module(st, errcode, errbuf, errsz) &&
                       rt_w4t_ensure_module(st, errcode, errbuf, errsz)
                   ? 1
                   : -1;
    }
    if (vm.kind == 1u)
        return rt_vlm_vit_rope_table(st, &vm, toks + 3, errcode, errbuf, errsz);
    if (vm.kind == 2u)
        return rt_vlm_flash_fwd_d80(st, &vm, toks + 3, errcode, errbuf, errsz);
    RtSlot *s[11] = {0};
    W4dVlmReq req;
    W4dVlmSched sc;
    if (!rt_vlm_parse_and_sched(st, &vm, toks + 3, s, NULL, &req, &sc, errcode, errbuf, errsz) ||
        !rt_vlm_ensure_module(st, errcode, errbuf, errsz))
        return -1;
    char lbl[24];
    snprintf(lbl, sizeof(lbl), "VLM kernel %u", vm.fn);
    return rt_vlm_launch_fn(st, st->cu.vlm_fn[vm.fn], &sc, lbl, errcode, errbuf, errsz);
#endif
}

#endif /* ALIEN_ML_RT_CUDA_VLM_H */
