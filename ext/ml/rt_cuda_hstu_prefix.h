#ifndef ALIEN_ML_RT_CUDA_HSTU_PREFIX_H
#define ALIEN_ML_RT_CUDA_HSTU_PREFIX_H

/* Wave 7: Fused Generative HSTU Shared-Prefix Ranker & Multimodal Pipeline CUDA Engine (sm_80+).
 * Pure-CPU op validation, alias/overlap guards, SMEM/grid/kernel-variant planning, and
 * copy-range bounds checking live in freestanding Typed Alien-S leaves:
 * ext/ml/kernels/rt_hstu_prefix_leaves.aln.
 * Wave C8D-1 verb classification, dtype/none token parsing, native f32 1/sqrt(dh) scale math,
 * and 1/2-pass launch descriptor construction live in ext/ml/kernels/rt_c8d1_dcn_hstu_rq_leaves.aln. */

#include <stddef.h>
#include "rt_common.h"

#if defined(ALIEN_ML_HAVE_GENERATED_PTX) && !defined(ALIEN_ML_HAVE_W4B_LEAVES)
#error "ext/ml/rt_cuda_hstu_prefix.h requires -DALIEN_ML_HAVE_W4B_LEAVES + rt_hstu_prefix_leaves.o on PTX builds"
#endif
#ifndef ALIEN_ML_HAVE_C8D1_LEAVES
#error "ext/ml/rt_cuda_hstu_prefix.h requires -DALIEN_ML_HAVE_C8D1_LEAVES + rt_c8d1_dcn_hstu_rq_leaves.o"
#endif

#ifdef ALIEN_ML_HAVE_GENERATED_PTX
#include "rt_cuda_hstu_prefix_ptx.h"
#endif

enum {
    RT_HSTUP_FN_LN_F32 = 0,
    RT_HSTUP_FN_LN_BF16,
    RT_HSTUP_FN_UVQK_F32,
    RT_HSTUP_FN_UVQK_BF16,
    RT_HSTUP_FN_PFX_F32,
    RT_HSTUP_FN_PFX_BF16_D64,
    RT_HSTUP_FN_CAND_BF16_D64,
    RT_HSTUP_FN_CAND_BF16_D64_BC128,
    RT_HSTUP_FN_CAND_F32,
    RT_HSTUP_FN_RED_F32,
    RT_HSTUP_FN_RED_BF16,
    RT_HSTUP_FN_POST_LN_F32,
    RT_HSTUP_FN_POST_LN_BF16,
    RT_HSTUP_FN_RES_BIAS_F32,
    RT_HSTUP_FN_RES_BIAS_BF16,
    RT_HSTUP_FN_SCORE_F32,
    RT_HSTUP_FN_SCORE_BF16,
    RT_HSTUP_FN_TOPK_MERGE_512,
    RT_HSTUP_FN_TOPK_1D,
    RT_HSTUP_FN_GATHER_TBE,
    RT_HSTUP_FN_CONCAT_PRE,
    RT_HSTUP_FN_BIAS_SILU_F32,
    RT_HSTUP_FN_GATHER_EMB_FF,
    RT_HSTUP_FN_GATHER_EMB_BB,
    RT_HSTUP_FN_GATHER_EMB_BF,
    RT_HSTUP_FN_GATHER_EMB_FB,
    RT_HSTUP_FN_COUNT
};

static const char *const RT_HSTUP_FN_NAMES[RT_HSTUP_FN_COUNT] = {
    "hstup_layernorm_f32", "hstup_layernorm_bf16", "hstup_uvqk_split_f32", "hstup_uvqk_split_bf16",
    "hstup_prefix_silu_attn_f32", "hstup_prefix_silu_attn_bf16_d64",
    "hstup_cand_silu_attn_bf16_d64", "hstup_cand_silu_attn_bf16_d64_bc128",
    "hstup_cand_silu_attn_f32", "hstup_cand_reduce_f32", "hstup_cand_reduce_bf16",
    "hstup_post_ln_gate_f32", "hstup_post_ln_gate_bf16", "hstup_res_bias_f32", "hstup_res_bias_bf16",
    "hstup_score_head_f32", "hstup_score_head_bf16", "hstup_topk_merge_512_f32", "hstup_topk_1d_f32",
    "hstup_gather_tbe_csr", "hstup_prerank_concat_f32", "hstup_bias_silu_f32",
    "hstup_gather_cand_emb_f32_f32", "hstup_gather_cand_emb_bf16_bf16",
    "hstup_gather_cand_emb_bf16_f32", "hstup_gather_cand_emb_f32_bf16",
};

static int rt_hstup_fail(char *errcode, const char *code, char *errbuf, size_t errsz, const char *fmt, ...)
    __attribute__((format(printf, 5, 6)));
static int rt_hstup_fail(char *errcode, const char *code, char *errbuf, size_t errsz, const char *fmt, ...) {
    if (errcode) snprintf(errcode, 64, "%s", code);
    if (errbuf && errsz > 0) {
        va_list ap;
        va_start(ap, fmt);
        vsnprintf(errbuf, errsz, fmt, ap);
        va_end(ap);
    }
    return -1;
}

extern int64_t c8d1_hstup_classify_verb(const uint8_t *verb, int64_t vlen, int64_t ntoks, uint8_t *out, int64_t olen);

#ifdef ALIEN_ML_HAVE_W4B_LEAVES

typedef struct {
    uint32_t present, dtype, esz, pad;
    int64_t numel;
    uint64_t dev_ptr, nbytes, slot_ptr;
} W4bHstupSlot;

typedef struct {
    uint32_t op, dt0, dt1, f0;
    int64_t p[8];
    W4bHstupSlot slots[10];
} W4bHstupReq;

typedef struct {
    uint32_t fn_id, fn_id2, gx, gy, gz, bx, smem, aux0;
    uint64_t src_ptr, dst_ptr, copy_bytes, pad;
} W4bHstupPlan;

typedef struct {
    uint32_t fn, gx, gy, gz, bx, smem, nparams;
    uint8_t tags[28];
} RtHstupPass;

typedef struct {
    uint32_t nlaunches, isd_bits;
    RtHstupPass pass[2];
    uint8_t pad[8];
} RtHstupLaunches;

_Static_assert(DT_F32 == 0 && DT_I32 == 2 && DT_I64 == 4 && DT_BF16 == 8, "W4bHstup RtDtype enum pin");
_Static_assert(sizeof(W4bHstupSlot) == 48 && offsetof(W4bHstupSlot, dtype) == 4 && offsetof(W4bHstupSlot, esz) == 8 &&
               offsetof(W4bHstupSlot, numel) == 16 && offsetof(W4bHstupSlot, dev_ptr) == 24 &&
               offsetof(W4bHstupSlot, nbytes) == 32 && offsetof(W4bHstupSlot, slot_ptr) == 40,
               "W4bHstupSlot layout pin");
_Static_assert(sizeof(W4bHstupReq) == 560 && offsetof(W4bHstupReq, dt0) == 4 && offsetof(W4bHstupReq, dt1) == 8 &&
               offsetof(W4bHstupReq, f0) == 12 && offsetof(W4bHstupReq, p) == 16 &&
               offsetof(W4bHstupReq, slots) == 80, "W4bHstupReq layout pin");
_Static_assert(sizeof(W4bHstupPlan) == 64 && offsetof(W4bHstupPlan, fn_id2) == 4 && offsetof(W4bHstupPlan, gx) == 8 &&
               offsetof(W4bHstupPlan, gy) == 12 && offsetof(W4bHstupPlan, gz) == 16 && offsetof(W4bHstupPlan, bx) == 20 &&
               offsetof(W4bHstupPlan, smem) == 24 && offsetof(W4bHstupPlan, aux0) == 28 &&
               offsetof(W4bHstupPlan, src_ptr) == 32 && offsetof(W4bHstupPlan, dst_ptr) == 40 &&
               offsetof(W4bHstupPlan, copy_bytes) == 48 && offsetof(W4bHstupPlan, pad) == 56,
               "W4bHstupPlan layout pin");
_Static_assert(sizeof(RtHstupPass) == 56 && sizeof(RtHstupLaunches) == 128 &&
               offsetof(RtHstupLaunches, pass) == 8 && offsetof(RtHstupPass, tags) == 28,
               "RtHstupLaunches layout pin");

extern int64_t w4b_hstup_plan_op(const uint8_t *req, int64_t rlen, uint8_t *out, int64_t olen);
extern int64_t c8d1_hstup_parse_dt(const uint8_t *s, int64_t n);
extern int64_t c8d1_hstup_is_none_tok(const uint8_t *s, int64_t n);
extern int64_t c8d1_hstup_build_launches(int64_t vi, const uint8_t *req, int64_t rlen,
                                         const uint8_t *pl, int64_t plen, uint8_t *out, int64_t olen);

static bool rt_hstup_parse_f32(const char *s, float *out) {
    if (!s || !s[0]) return false;
    char *end = NULL;
    double v = strtod(s, &end);
    if (!end || *end != '\0' || !isfinite(v)) return false;
    *out = (float)v;
    return true;
}

static bool rt_hstup_slot(RtState *st, const char *tok, bool allow_none, RtSlot **out) {
    *out = NULL;
    if (allow_none && tok && c8d1_hstup_is_none_tok((const uint8_t *)tok, (int64_t)strnlen(tok, 8u)) != 0)
        return true;
    uint64_t h = 0u;
    if (!rt_parse_u64(tok, &h)) return false;
    if (h == 0u) return allow_none;
    RtSlot *sl = rt_lookup_handle(st, h);
    if (!sl || !sl->in_use || !sl->is_cuda || sl->dev_ptr == 0 || sl->numel < 0) return false;
    *out = sl;
    return true;
}

static inline void rt_hstup_pack_slot(W4bHstupSlot *d, const RtSlot *s) {
    if (s) {
        *d = (W4bHstupSlot){1u, (uint32_t)s->dtype, (uint32_t)rt_dtype_size(s->dtype), 0u,
                            s->numel, (uint64_t)s->dev_ptr, (uint64_t)s->nbytes, (uint64_t)(uintptr_t)s};
    } else {
        memset(d, 0, sizeof(*d));
    }
}

static bool rt_hstup_ensure_module(RtState *st, char *errcode, char *errbuf, size_t errsz) {
    if (st->cu.hstup_mod) return true;
    if (st->cu.is_capturing)
        return rt_hstup_fail(errcode, "ERR_INVALID_ARG", errbuf, errsz,
                             "HSTUP_PREPARE must be called before CUDA Graph capture") == 0;
#ifndef ALIEN_ML_HAVE_GENERATED_PTX
    return rt_hstup_fail(errcode, "ERR_NO_CUDA", errbuf, errsz, "hstu_prefix built without generated PTX overlay") == 0;
#else
    CUmodule mod = NULL;
    CUresult r = st->cu.cuModuleLoadDataEx(&mod, RT_HSTUP_PTX, 0, NULL, NULL);
    if (r != CUDA_SUCCESS || !mod)
        return rt_hstup_fail(errcode, "ERR_CUDA", errbuf, errsz, "cuModuleLoadDataEx(RT_HSTUP_PTX) failed (%d)",
                             (int)r) == 0;
    for (int i = 0; i < RT_HSTUP_FN_COUNT; ++i) {
        CUfunction fn = NULL;
        r = st->cu.cuModuleGetFunction(&fn, mod, RT_HSTUP_FN_NAMES[i]);
        if (r != CUDA_SUCCESS || !fn) {
            st->cu.cuModuleUnload(mod);
            return rt_hstup_fail(errcode, "ERR_CUDA", errbuf, errsz, "cuModuleGetFunction(%s) failed (%d)",
                                 RT_HSTUP_FN_NAMES[i], (int)r) == 0;
        }
        st->cu.hstup_fn[i] = fn;
    }
    st->cu.hstup_mod = mod;
    return true;
#endif
}

static int rt_hstup_launch3(RtState *st, int fn_idx, unsigned gx, unsigned gy, unsigned gz,
                            unsigned bx, unsigned smem, void **params,
                            char *errcode, char *errbuf, size_t errsz) {
    if (gx == 0u || gy == 0u || gz == 0u) return 1;
    CUresult r = st->cu.cuLaunchKernel(st->cu.hstup_fn[fn_idx], gx, gy, gz, bx, 1u, 1u,
                                       smem, st->cu.stream, params, NULL);
    if (r != CUDA_SUCCESS)
        return rt_hstup_fail(errcode, "ERR_CUDA", errbuf, errsz, "cuLaunchKernel(%s) failed (%d)",
                             RT_HSTUP_FN_NAMES[fn_idx], (int)r);
    return 1;
}

static bool rt_hstup_pin_capture(RtState *st, char **toks, int ntoks, char *errcode, char *errbuf, size_t errsz) {
    if (!st->cu.is_capturing) return true;
    uint64_t handles[32];
    int nh = 0;
    for (int i = 3; i < ntoks && nh < 32; ++i) {
        uint64_t h = 0;
        if (rt_parse_u64(toks[i], &h) && h > 0 && rt_lookup_handle(st, h) != NULL) handles[nh++] = h;
    }
    return nh == 0 || rt_cuda_flash_capture_slots(st, handles, nh, errcode, errbuf, errsz);
}
#endif /* ALIEN_ML_HAVE_W4B_LEAVES */

static int rt_cuda_hstup_try_dispatch(RtState *st, const char *verb, char **toks, int ntoks,
                                      char *payload, size_t psz, char *errcode, char *errbuf, size_t errsz) {
    (void)psz;
    if (strncmp(verb, "HSTUP_", 6) != 0) return 0;
    payload[0] = '\0';
    int64_t vspec[6] = {0};
    int64_t vrc = c8d1_hstup_classify_verb((const uint8_t *)verb, (int64_t)strnlen(verb, 36u), ntoks,
                                           (uint8_t *)vspec, (int64_t)sizeof(vspec));
    if (vrc == 0) return 0;
    if (vrc == -2) return rt_hstup_fail(errcode, "ERR_PARSE", errbuf, errsz, "unknown HSTUP verb");
    if (vrc < 0) return rt_hstup_fail(errcode, "ERR_PARSE", errbuf, errsz, "%s expects %d arguments", verb, (int)vspec[0]);
    if (!rt_l3_supported(st))
        return rt_hstup_fail(errcode, "ERR_UNSUPPORTED", errbuf, errsz,
                             "HSTUP kernels require an sm_80+ NVIDIA CUDA device");
#ifndef ALIEN_ML_HAVE_W4B_LEAVES
    (void)toks;
    if (vrc == 1 && st->cu.is_capturing)
        return rt_hstup_fail(errcode, "ERR_INVALID_ARG", errbuf, errsz,
                             "HSTUP_PREPARE must be called before CUDA Graph capture");
    return rt_hstup_fail(errcode, "ERR_NO_CUDA", errbuf, errsz, "hstu_prefix requires -DALIEN_ML_HAVE_W4B_LEAVES");
#else
    int vi = (int)(vrc - 1);
    if (vi == 0) return rt_hstup_ensure_module(st, errcode, errbuf, errsz) ? 1 : -1;
    if (!rt_hstup_pin_capture(st, toks, ntoks, errcode, errbuf, errsz)) return -1;
    char **a = toks + 3;
    W4bHstupReq req = {0};
    W4bHstupPlan pl = {0};
    RtSlot *sl[10] = {0};
    CUdeviceptr dp[10] = {0};
    req.op = (uint32_t)vi;
    float f0 = 0.0f;
    if (vi == 14) {
        uint64_t soff = 0u, doff = 0u, cnt = 0u;
        if (!rt_hstup_slot(st, a[0], false, &sl[0]) || !rt_parse_u64(a[1], &soff) ||
            !rt_hstup_slot(st, a[2], false, &sl[1]) || !rt_parse_u64(a[3], &doff) ||
            !rt_parse_u64(a[4], &cnt))
            return rt_hstup_fail(errcode, "ERR_INVALID_ARG", errbuf, errsz, "HSTUP_COPY_RANGE: invalid args");
        rt_hstup_pack_slot(&req.slots[0], sl[0]);
        rt_hstup_pack_slot(&req.slots[1], sl[1]);
        req.p[0] = (int64_t)soff;
        req.p[1] = (int64_t)doff;
        req.p[2] = (int64_t)cnt;
    } else {
        int nsl = (int)vspec[1], opt = (int)vspec[2], ni = (int)vspec[3], nf = (int)vspec[4], ndt = (int)vspec[5];
        for (int i = 0; i < nsl; ++i) {
            if (!rt_hstup_slot(st, a[i], ((opt >> i) & 1) != 0, &sl[i]))
                return rt_hstup_fail(errcode, "ERR_INVALID_ARG", errbuf, errsz, "%s: invalid slot arg", verb);
            dp[i] = sl[i] ? sl[i]->dev_ptr : 0;
            rt_hstup_pack_slot(&req.slots[i], sl[i]);
        }
        int pos = nsl;
        for (int i = 0; i < ni; ++i) {
            int iv = 0;
            if (!rt_parse_int(a[pos++], &iv))
                return rt_hstup_fail(errcode, "ERR_INVALID_ARG", errbuf, errsz, "%s: invalid int arg", verb);
            req.p[i] = (int64_t)iv;
        }
        if (nf) {
            if (!rt_hstup_parse_f32(a[pos++], &f0))
                return rt_hstup_fail(errcode, "ERR_INVALID_ARG", errbuf, errsz, "%s: invalid float arg", verb);
            memcpy(&req.f0, &f0, 4u);
        }
        if (vi == 4) {
            int sk = 0;
            if (!rt_parse_int(a[pos++], &sk))
                return rt_hstup_fail(errcode, "ERR_INVALID_ARG", errbuf, errsz, "HSTUP_CAND_ATTN: invalid split_k");
            req.p[7] = (int64_t)sk;
        }
        for (int i = 0; i < ndt; ++i) {
            int64_t dt = a[pos] ? c8d1_hstup_parse_dt((const uint8_t *)a[pos], (int64_t)strnlen(a[pos], 8u)) : -1;
            if (dt < 0) return rt_hstup_fail(errcode, "ERR_INVALID_ARG", errbuf, errsz, "%s: invalid dtype", verb);
            if (i == 0)
                req.dt0 = (uint32_t)dt;
            else
                req.dt1 = (uint32_t)dt;
            pos++;
        }
    }
    int64_t rc = w4b_hstup_plan_op((const uint8_t *)&req, (int64_t)sizeof(req), (uint8_t *)&pl, (int64_t)sizeof(pl));
    if (rc < 0) {
        static const char *const em[6] = {
            "ok", "invalid args", "slot dtype/size/bounds mismatch",
            "output aliasing/overlap not allowed", "grid overflow", "bf16 Tensor Core path requires dh == 64"
        };
        int64_t idx = -rc;
        return rt_hstup_fail(errcode, "ERR_INVALID_ARG", errbuf, errsz, "%s: %s", verb,
                             (idx >= 1 && idx <= 5) ? em[idx] : "invalid args");
    }
    if (vi == 14) {
        if (rc > 0) return 1;
        CUresult r = st->cu.cuMemcpyDtoDAsync_v2((CUdeviceptr)pl.dst_ptr, (CUdeviceptr)pl.src_ptr,
                                                 (size_t)pl.copy_bytes, st->cu.stream);
        if (r != CUDA_SUCCESS)
            return rt_hstup_fail(errcode, "ERR_CUDA", errbuf, errsz,
                                 "HSTUP_COPY_RANGE: cuMemcpyDtoDAsync_v2 failed (%d)", (int)r);
        return 1;
    }
    if (!rt_hstup_ensure_module(st, errcode, errbuf, errsz)) return -1;
    RtHstupLaunches ls = {0};
    if (c8d1_hstup_build_launches(vi, (const uint8_t *)&req, sizeof(req),
                                  (const uint8_t *)&pl, sizeof(pl), (uint8_t *)&ls, sizeof(ls)) < 0 ||
        !ls.nlaunches || ls.nlaunches > 2 || ls.pass[0].nparams > 20 || ls.pass[1].nparams > 20)
        return rt_hstup_fail(errcode, "ERR_INVALID_ARG", errbuf, errsz, "invalid HSTUP launch");
    uint32_t u[8], a0 = pl.aux0;
    for (int i = 0; i < 8; ++i) u[i] = (uint32_t)req.p[i];
    float isd = 0.0f;
    memcpy(&isd, &ls.isd_bits, 4u);
    for (uint32_t pi = 0; pi < ls.nlaunches; ++pi) {
        const RtHstupPass *ps = &ls.pass[pi];
        void *params[20];
        for (uint32_t k = 0; k < ps->nparams; ++k) {
            int cat = ps->tags[k] >> 4, idx = ps->tags[k] & 15;
            params[k] = (cat == 1) ? (void *)&dp[idx]
                      : (cat == 2) ? (void *)&u[idx]
                      : (cat == 3) ? (void *)&f0
                      : (cat == 4) ? (void *)&isd : (void *)&a0;
        }
        if (rt_hstup_launch3(st, (int)ps->fn, ps->gx, ps->gy, ps->gz, ps->bx, ps->smem, params,
                             errcode, errbuf, errsz) < 0)
            return -1;
    }
    return 1;
#endif
}

#endif /* ALIEN_ML_RT_CUDA_HSTU_PREFIX_H */
