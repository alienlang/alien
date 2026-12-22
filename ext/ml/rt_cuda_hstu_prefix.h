#ifndef ALIEN_ML_RT_CUDA_HSTU_PREFIX_H
#define ALIEN_ML_RT_CUDA_HSTU_PREFIX_H

/* Wave 7: Fused Generative HSTU Shared-Prefix Ranker & Multimodal Pipeline CUDA Engine (sm_80+).
 * Pure-CPU op validation, alias/overlap guards, SMEM/grid/kernel-variant planning, and
 * copy-range bounds checking live in freestanding Typed Alien-S leaves:
 * ext/ml/kernels/rt_hstu_prefix_leaves.aln. */

#include <stddef.h>
#include "rt_common.h"

#if defined(ALIEN_ML_HAVE_GENERATED_PTX) && !defined(ALIEN_ML_HAVE_W4B_LEAVES)
#error "ext/ml/rt_cuda_hstu_prefix.h requires -DALIEN_ML_HAVE_W4B_LEAVES + rt_hstu_prefix_leaves.o on PTX builds"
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

#define RT_HSTUP_ERR(code, ...) do { \
    snprintf(errcode, 64, "%s", (code)); \
    snprintf(errbuf, errsz, __VA_ARGS__); \
} while (0)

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

extern int64_t w4b_hstup_plan_op(const uint8_t *req, int64_t rlen, uint8_t *out, int64_t olen);

static bool rt_hstup_parse_f32(const char *s, float *out) {
    if (!s || !s[0]) return false;
    char *end = NULL;
    double v = strtod(s, &end);
    if (!end || *end != '\0' || !isfinite(v)) return false;
    *out = (float)v;
    return true;
}

static bool rt_hstup_parse_dt(const char *s, RtDtype *out) {
    if (!s) return false;
    if (strcmp(s, "f32") == 0) { *out = DT_F32; return true; }
    if (strcmp(s, "bf16") == 0) { *out = DT_BF16; return true; }
    return false;
}

static bool rt_hstup_slot(RtState *st, const char *tok, bool allow_none, RtSlot **out) {
    *out = NULL;
    if (allow_none && tok && (strcmp(tok, "none") == 0 || strcmp(tok, "0") == 0)) return true;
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
        *d = (W4bHstupSlot){ 1u, (uint32_t)s->dtype, (uint32_t)rt_dtype_size(s->dtype), 0u,
                             s->numel, (uint64_t)s->dev_ptr, (uint64_t)s->nbytes, (uint64_t)(uintptr_t)s };
    } else {
        memset(d, 0, sizeof(*d));
    }
}
#endif /* ALIEN_ML_HAVE_W4B_LEAVES */

static bool rt_hstup_ensure_module(RtState *st, char *errcode, char *errbuf, size_t errsz) {
    if (st->cu.hstup_mod) return true;
    if (st->cu.is_capturing) { RT_HSTUP_ERR("ERR_INVALID_ARG", "HSTUP_PREPARE must be called before CUDA Graph capture"); return false; }
#ifndef ALIEN_ML_HAVE_GENERATED_PTX
    RT_HSTUP_ERR("ERR_NO_CUDA", "hstu_prefix built without generated PTX overlay");
    return false;
#else
    CUmodule mod = NULL;
    CUresult r = st->cu.cuModuleLoadDataEx(&mod, RT_HSTUP_PTX, 0, NULL, NULL);
    if (r != CUDA_SUCCESS || !mod) { RT_HSTUP_ERR("ERR_CUDA", "cuModuleLoadDataEx(RT_HSTUP_PTX) failed (%d)", (int)r); return false; }
    for (int i = 0; i < RT_HSTUP_FN_COUNT; ++i) {
        CUfunction fn = NULL;
        r = st->cu.cuModuleGetFunction(&fn, mod, RT_HSTUP_FN_NAMES[i]);
        if (r != CUDA_SUCCESS || !fn) {
            st->cu.cuModuleUnload(mod);
            RT_HSTUP_ERR("ERR_CUDA", "cuModuleGetFunction(%s) failed (%d)", RT_HSTUP_FN_NAMES[i], (int)r);
            return false;
        }
        st->cu.hstup_fn[i] = fn;
    }
    st->cu.hstup_mod = mod;
    return true;
#endif
}

#ifdef ALIEN_ML_HAVE_W4B_LEAVES
static int rt_hstup_launch3(RtState *st, int fn_idx, unsigned gx, unsigned gy, unsigned gz,
                            unsigned bx, unsigned smem, void **params,
                            char *errcode, char *errbuf, size_t errsz) {
    if (gx == 0u || gy == 0u || gz == 0u) return 1;
    CUresult r = st->cu.cuLaunchKernel(st->cu.hstup_fn[fn_idx], gx, gy, gz, bx, 1u, 1u,
                                       smem, st->cu.stream, params, NULL);
    if (r != CUDA_SUCCESS) { RT_HSTUP_ERR("ERR_CUDA", "cuLaunchKernel(%s) failed (%d)", RT_HSTUP_FN_NAMES[fn_idx], (int)r); return -1; }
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
    static const struct { const char *name; uint8_t nargs, nsl, opt, ni, nf, ndt; } verbs[] = {
        {"HSTUP_PREPARE", 0, 0, 0, 0, 0, 0},
        {"HSTUP_LAYERNORM", 8, 4, 0, 2, 1, 1},
        {"HSTUP_BIAS_SILU_SPLIT_UVQK", 10, 6, 0, 3, 0, 1},
        {"HSTUP_PREFIX_ATTN", 14, 7, 0, 5, 1, 1},
        {"HSTUP_CAND_ATTN", 20, 10, 0, 7, 1, 1},
        {"HSTUP_POST_LN_GATE", 10, 5, 0, 3, 1, 1},
        {"HSTUP_RES_BIAS", 7, 4, 0, 2, 0, 1},
        {"HSTUP_SCORE_HEAD", 9, 5, 8, 2, 1, 1},
        {"HSTUP_TOPK_MERGE_512", 7, 4, 0, 3, 0, 0},
        {"HSTUP_TOPK_1D_F32", 5, 3, 0, 2, 0, 0},
        {"HSTUP_GATHER_TBE_CSR", 8, 4, 0, 4, 0, 0},
        {"HSTUP_PRERANK_CONCAT", 9, 5, 0, 4, 0, 0},
        {"HSTUP_BIAS_SILU_F32", 5, 3, 0, 2, 0, 0},
        {"HSTUP_GATHER_CAND_EMB", 10, 5, 0, 3, 0, 2},
        {"HSTUP_COPY_RANGE", 5, 2, 0, 0, 0, 0},
    };
    int vi = -1;
    for (int i = 0; i < (int)(sizeof(verbs) / sizeof(verbs[0])); ++i)
        if (strcmp(verb, verbs[i].name) == 0) vi = i;
    if (vi < 0) { RT_HSTUP_ERR("ERR_PARSE", "unknown HSTUP verb"); return -1; }
    if (ntoks != 3 + verbs[vi].nargs) { RT_HSTUP_ERR("ERR_PARSE", "%s expects %d arguments", verb, (int)verbs[vi].nargs); return -1; }
    if (!rt_l3_supported(st)) { RT_HSTUP_ERR("ERR_UNSUPPORTED", "HSTUP kernels require an sm_80+ NVIDIA CUDA device"); return -1; }
    if (vi == 0) return rt_hstup_ensure_module(st, errcode, errbuf, errsz) ? 1 : -1;
#ifndef ALIEN_ML_HAVE_W4B_LEAVES
    (void)toks;
    RT_HSTUP_ERR("ERR_NO_CUDA", "hstu_prefix requires -DALIEN_ML_HAVE_W4B_LEAVES");
    return -1;
#else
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
            !rt_parse_u64(a[4], &cnt)) {
            RT_HSTUP_ERR("ERR_INVALID_ARG", "HSTUP_COPY_RANGE: invalid args"); return -1;
        }
        rt_hstup_pack_slot(&req.slots[0], sl[0]); rt_hstup_pack_slot(&req.slots[1], sl[1]);
        req.p[0] = (int64_t)soff; req.p[1] = (int64_t)doff; req.p[2] = (int64_t)cnt;
    } else {
        for (int i = 0; i < verbs[vi].nsl; ++i) {
            if (!rt_hstup_slot(st, a[i], ((verbs[vi].opt >> i) & 1u) != 0u, &sl[i])) {
                RT_HSTUP_ERR("ERR_INVALID_ARG", "%s: invalid slot arg", verb); return -1;
            }
            dp[i] = sl[i] ? sl[i]->dev_ptr : 0;
            rt_hstup_pack_slot(&req.slots[i], sl[i]);
        }
        int pos = verbs[vi].nsl;
        for (int i = 0; i < verbs[vi].ni; ++i) {
            int iv = 0;
            if (!rt_parse_int(a[pos++], &iv)) { RT_HSTUP_ERR("ERR_INVALID_ARG", "%s: invalid int arg", verb); return -1; }
            req.p[i] = (int64_t)iv;
        }
        if (verbs[vi].nf) {
            if (!rt_hstup_parse_f32(a[pos++], &f0)) { RT_HSTUP_ERR("ERR_INVALID_ARG", "%s: invalid float arg", verb); return -1; }
            memcpy(&req.f0, &f0, 4u);
        }
        if (vi == 4) {
            int sk = 0;
            if (!rt_parse_int(a[pos++], &sk)) { RT_HSTUP_ERR("ERR_INVALID_ARG", "HSTUP_CAND_ATTN: invalid split_k"); return -1; }
            req.p[7] = (int64_t)sk;
        }
        if (verbs[vi].ndt >= 1) {
            RtDtype dt = DT_F32;
            if (!rt_hstup_parse_dt(a[pos++], &dt)) { RT_HSTUP_ERR("ERR_INVALID_ARG", "%s: invalid dtype", verb); return -1; }
            req.dt0 = (uint32_t)dt;
        }
        if (verbs[vi].ndt >= 2) {
            RtDtype dt2 = DT_F32;
            if (!rt_hstup_parse_dt(a[pos++], &dt2)) { RT_HSTUP_ERR("ERR_INVALID_ARG", "%s: invalid out_dtype", verb); return -1; }
            req.dt1 = (uint32_t)dt2;
        }
    }
    int64_t rc = w4b_hstup_plan_op((const uint8_t *)&req, (int64_t)sizeof(req), (uint8_t *)&pl, (int64_t)sizeof(pl));
    if (rc < 0) {
        static const char *const em[6] = {
            "ok", "invalid args", "slot dtype/size/bounds mismatch",
            "output aliasing/overlap not allowed", "grid overflow", "bf16 Tensor Core path requires dh == 64"
        };
        int64_t idx = -rc;
        RT_HSTUP_ERR("ERR_INVALID_ARG", "%s: %s", verb, (idx >= 1 && idx <= 5) ? em[idx] : "invalid args");
        return -1;
    }
    if (vi == 14) {
        if (rc > 0) return 1;
        CUresult r = st->cu.cuMemcpyDtoDAsync_v2((CUdeviceptr)pl.dst_ptr, (CUdeviceptr)pl.src_ptr, (size_t)pl.copy_bytes, st->cu.stream);
        if (r != CUDA_SUCCESS) { RT_HSTUP_ERR("ERR_CUDA", "HSTUP_COPY_RANGE: cuMemcpyDtoDAsync_v2 failed (%d)", (int)r); return -1; }
        return 1;
    }
    if (!rt_hstup_ensure_module(st, errcode, errbuf, errsz)) return -1;
    uint32_t u0 = (uint32_t)req.p[0], u1 = (uint32_t)req.p[1], u2 = (uint32_t)req.p[2], u3 = (uint32_t)req.p[3];
    uint32_t u4 = (uint32_t)req.p[4], u5 = (uint32_t)req.p[5], u7 = (uint32_t)req.p[7], a0 = pl.aux0;
    int32_t i6 = (int32_t)req.p[6];
    switch (vi) {
        case 1: { void *p[] = {&dp[0], &dp[1], &dp[2], &dp[3], &u0, &u1, &f0}; return rt_hstup_launch3(st, (int)pl.fn_id, pl.gx, pl.gy, pl.gz, pl.bx, 0u, p, errcode, errbuf, errsz); }
        case 2: { void *p[] = {&dp[0], &dp[1], &dp[2], &dp[3], &dp[4], &dp[5], &u0, &u1, &u2}; return rt_hstup_launch3(st, (int)pl.fn_id, pl.gx, pl.gy, pl.gz, pl.bx, 0u, p, errcode, errbuf, errsz); }
        case 3: {
            float isd = 1.0f / sqrtf((float)u2);
            if (req.dt0 == DT_BF16) {
                void *p[] = {&dp[0], &dp[1], &dp[2], &dp[3], &dp[4], &dp[5], &dp[6], &u0, &u1, &u3, &u4, &isd, &f0};
                return rt_hstup_launch3(st, (int)pl.fn_id, pl.gx, pl.gy, pl.gz, pl.bx, pl.smem, p, errcode, errbuf, errsz);
            }
            void *p[] = {&dp[0], &dp[1], &dp[2], &dp[3], &dp[4], &dp[5], &dp[6], &u0, &u1, &u2, &u3, &u4, &isd, &f0};
            return rt_hstup_launch3(st, (int)pl.fn_id, pl.gx, pl.gy, pl.gz, pl.bx, pl.smem, p, errcode, errbuf, errsz);
        }
        case 4: {
            float isd = 1.0f / sqrtf((float)u3);
            if (req.dt0 == DT_BF16) {
                void *p1[] = {&dp[0], &dp[3], &dp[4], &dp[5], &dp[6], &dp[7], &dp[8], &u0, &u1, &u2, &u4, &u5, &i6, &isd, &u7};
                if (rt_hstup_launch3(st, (int)pl.fn_id, pl.gx, pl.gy, pl.gz, pl.bx, pl.smem, p1, errcode, errbuf, errsz) < 0) return -1;
            } else {
                void *p1[] = {&dp[0], &dp[3], &dp[4], &dp[5], &dp[6], &dp[7], &dp[8], &u0, &u1, &u2, &u3, &u4, &u5, &i6, &isd, &u7};
                if (rt_hstup_launch3(st, (int)pl.fn_id, pl.gx, pl.gy, pl.gz, pl.bx, pl.smem, p1, errcode, errbuf, errsz) < 0) return -1;
            }
            void *p2[] = {&dp[8], &dp[0], &dp[1], &dp[2], &dp[6], &dp[7], &dp[9], &u0, &u2, &u3, &u4, &u5, &u7, &isd, &f0};
            return rt_hstup_launch3(st, (int)pl.fn_id2, u0, u2, 1u, 32u, 0u, p2, errcode, errbuf, errsz);
        }
        case 5: { void *p[] = {&dp[0], &dp[1], &dp[2], &dp[3], &dp[4], &u0, &u1, &u2, &f0}; return rt_hstup_launch3(st, (int)pl.fn_id, pl.gx, pl.gy, pl.gz, pl.bx, 0u, p, errcode, errbuf, errsz); }
        case 6: { void *p[] = {&dp[0], &dp[1], &dp[2], &dp[3], &u0, &u1}; return rt_hstup_launch3(st, (int)pl.fn_id, pl.gx, pl.gy, pl.gz, pl.bx, 0u, p, errcode, errbuf, errsz); }
        case 7: { void *p[] = {&dp[0], &dp[1], &dp[2], &dp[3], &dp[4], &u0, &u1, &f0}; return rt_hstup_launch3(st, (int)pl.fn_id, pl.gx, pl.gy, pl.gz, pl.bx, 0u, p, errcode, errbuf, errsz); }
        case 8: { void *p[] = {&dp[0], &dp[1], &dp[2], &dp[3], &u0, &u1, &u2}; return rt_hstup_launch3(st, (int)pl.fn_id, pl.gx, pl.gy, pl.gz, pl.bx, 0u, p, errcode, errbuf, errsz); }
        case 9: { void *p[] = {&dp[0], &dp[1], &dp[2], &u0, &u1}; return rt_hstup_launch3(st, (int)pl.fn_id, pl.gx, pl.gy, pl.gz, pl.bx, 0u, p, errcode, errbuf, errsz); }
        case 10: { void *p[] = {&dp[0], &dp[1], &dp[2], &dp[3], &u0, &u1, &u2, &u3}; return rt_hstup_launch3(st, (int)pl.fn_id, pl.gx, pl.gy, pl.gz, pl.bx, 0u, p, errcode, errbuf, errsz); }
        case 11: { void *p[] = {&dp[0], &dp[1], &dp[2], &dp[3], &dp[4], &u0, &u1, &u2, &u3}; return rt_hstup_launch3(st, (int)pl.fn_id, pl.gx, pl.gy, pl.gz, pl.bx, 0u, p, errcode, errbuf, errsz); }
        case 12: { void *p[] = {&dp[0], &dp[1], &dp[2], &u0, &u1}; return rt_hstup_launch3(st, (int)pl.fn_id, pl.gx, pl.gy, pl.gz, pl.bx, 0u, p, errcode, errbuf, errsz); }
        default: { void *p[] = {&dp[0], &dp[1], &dp[2], &dp[3], &dp[4], &u0, &u1, &u2, &a0}; return rt_hstup_launch3(st, (int)pl.fn_id, pl.gx, pl.gy, pl.gz, pl.bx, 0u, p, errcode, errbuf, errsz); }
    }
#endif
}

#endif /* ALIEN_ML_RT_CUDA_HSTU_PREFIX_H */
