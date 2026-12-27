#ifndef ALIEN_ML_RT_CUDA_HSTU_PREFIX_H
#define ALIEN_ML_RT_CUDA_HSTU_PREFIX_H

/* Wave 7: Fused Generative HSTU Shared-Prefix Ranker & Multimodal Pipeline CUDA Engine (sm_80+).
 * Verb contracts, validation, alias/overlap guards, SMEM/grid/kernel-variant planning,
 * copy-range bounds checking and the driver-call queue live in freestanding Typed Alien-S leaves:
 * ext/ml/kernels/rt_hstu_prefix_leaves.aln. */

#if defined(ALIEN_ML_HAVE_GENERATED_PTX) && !defined(ALIEN_ML_HAVE_W4B_LEAVES)
#error "ext/ml/rt_cuda_hstu_prefix.h requires -DALIEN_ML_HAVE_W4B_LEAVES + rt_hstu_prefix_leaves.o on PTX builds"
#endif

#include "rt_cuda_recsys_quant.h"

#ifdef ALIEN_ML_HAVE_GENERATED_PTX
#include "rt_cuda_hstu_prefix_ptx.h"
#endif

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

/* Call frame of one verb. The leaf writes everything from plan on, except the attention scale that C computes. */
typedef struct {
    W4bHstupReq req;
    W4bHstupPlan plan;
    float isd;
    uint32_t pad;
    int64_t nstep;
    RtVfStep step[2];
} RtHstupFrame;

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
_Static_assert(offsetof(RtHstupFrame, plan) == 560 && offsetof(RtHstupFrame, isd) == 624 && offsetof(RtHstupFrame, nstep) == 632 &&
               offsetof(RtHstupFrame, step) == 640 && sizeof(RtHstupFrame) == 720, "RtHstupFrame layout pin");

extern int64_t w4b_hstup_verb(const uint8_t *verb, int64_t vlen, uint8_t *out, int64_t olen);
extern int64_t w4b_hstup_run(const uint8_t *req, int64_t rlen, uint8_t *out, int64_t olen);

#define RT_HSTUP_FN_COUNT 26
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

static bool rt_hstup_parse_dt(const char *s, uint32_t *out) {
    if (strcmp(s, "f32") == 0) { *out = DT_F32; return true; }
    if (strcmp(s, "bf16") == 0) { *out = DT_BF16; return true; }
    return false;
}

static int rt_hstup_slot(RtState *st, const char *tok, unsigned kind, void *dst) {
    uint64_t h = 0u;
    if (kind == RT_VF_OPT && strcmp(tok, "none") == 0) return 0;
    if (!rt_parse_u64(tok, &h)) return RT_VF_SLOT;
    if (h == 0u) return kind == RT_VF_OPT ? 0 : RT_VF_SLOT;
    const RtSlot *s = rt_lookup_handle(st, h);
    if (!s || !s->in_use || !s->is_cuda || s->dev_ptr == 0 || s->numel < 0) return RT_VF_SLOT;
    *(W4bHstupSlot *)dst = (W4bHstupSlot){1u, (uint32_t)s->dtype, (uint32_t)rt_dtype_size(s->dtype), 0u,
                                          s->numel, (uint64_t)s->dev_ptr, (uint64_t)s->nbytes, (uint64_t)(uintptr_t)s};
    return 0;
}

static bool rt_hstup_ensure_module(RtState *st, char *errcode, char *errbuf, size_t errsz) {
    if (st->cu.hstup_mod) return true;
    if (st->cu.is_capturing) { RT_HSTUP_ERR("ERR_INVALID_ARG", "HSTUP_PREPARE must be called before CUDA Graph capture"); return false; }
#ifndef ALIEN_ML_HAVE_GENERATED_PTX
    RT_HSTUP_ERR("ERR_NO_CUDA", "hstu_prefix built without generated PTX overlay");
    return false;
#else
    CUmodule mod = NULL;
    const CUresult r = st->cu.cuModuleLoadDataEx(&mod, RT_HSTUP_PTX, 0, NULL, NULL);
    if (!rt_vf_bind(st, r, &mod, RT_HSTUP_FN_NAMES, RT_HSTUP_FN_COUNT, st->cu.hstup_fn, true,
                    "cuModuleLoadDataEx(RT_HSTUP_PTX) failed (%d)", "cuModuleGetFunction(%s) failed (%d)",
                    errcode, errbuf, errsz)) return false;
    st->cu.hstup_mod = mod;
    return true;
#endif
}

static bool rt_hstup_supported(const RtState *st, char *errcode, char *errbuf, size_t errsz) {
    if (rt_l3_supported(st)) return true;
    RT_HSTUP_ERR("ERR_UNSUPPORTED", "HSTUP kernels require an sm_80+ NVIDIA CUDA device");
    return false;
}

/* During a capture, checks the device and pins the tensors before the frame of rt_hstup_op is on the stack. That function
 * reports an unknown verb or a wrong argument count. */
RT_NOINLINE static bool rt_hstup_pin(RtState *st, const char *verb, char **toks, int ntoks, char *errcode, char *errbuf, size_t errsz) {
    RtVfVerb v;
    const int64_t op = w4b_hstup_verb((const uint8_t *)verb, (int64_t)strlen(verb), (uint8_t *)&v, (int64_t)sizeof(v));
    if (op < 0 || ntoks != 3 + v.nargs) return true;
    return rt_hstup_supported(st, errcode, errbuf, errsz) &&
           (op == 0 || rt_vf_pin_capture(st, toks, ntoks, errcode, errbuf, errsz));
}

RT_NOINLINE static int rt_hstup_op(RtState *st, const char *verb, char **toks, int ntoks, char *payload, size_t psz,
                                   char *errcode, char *errbuf, size_t errsz) {
    (void)payload; (void)psz;
    RtVfVerb v;
    const int64_t op = w4b_hstup_verb((const uint8_t *)verb, (int64_t)strlen(verb), (uint8_t *)&v, (int64_t)sizeof(v));
    if (op < 0) { RT_HSTUP_ERR("ERR_PARSE", "unknown HSTUP verb"); return -1; }
    if (ntoks != 3 + v.nargs) { RT_HSTUP_ERR("ERR_PARSE", "%s expects %d arguments", verb, v.nargs); return -1; }
    if (!st->cu.is_capturing && !rt_hstup_supported(st, errcode, errbuf, errsz)) return -1;
    if (op == 0) return rt_hstup_ensure_module(st, errcode, errbuf, errsz) ? 1 : -1;
    char **a = toks + 3;
    RtHstupFrame fr;
    memset(&fr, 0, offsetof(RtHstupFrame, isd));
    fr.req.op = (uint32_t)op;
    const char *why = NULL;
    const int bad = rt_vf_args(st, a, &v, rt_hstup_slot, fr.req.slots, sizeof(fr.req.slots[0]), fr.req.p, &fr.req.f0);
    if (bad) why = op == 14 ? "%s: invalid args" : bad == RT_VF_SLOT ? "%s: invalid slot arg" :
                   bad == RT_VF_INT ? "%s: invalid int arg" : bad == RT_VF_INT2 ? "%s: invalid split_k" : "%s: invalid float arg";
    else if (v.aux && !rt_hstup_parse_dt(a[v.nargs - v.aux], &fr.req.dt0)) why = "%s: invalid dtype";
    else if (v.aux == 2 && !rt_hstup_parse_dt(a[v.nargs - 1], &fr.req.dt1)) why = "%s: invalid out_dtype";
    if (why) { RT_HSTUP_ERR("ERR_INVALID_ARG", why, verb); return -1; }
    const int64_t rc = w4b_hstup_run((const uint8_t *)&fr.req, (int64_t)sizeof(fr.req), (uint8_t *)&fr.plan,
                                     (int64_t)(sizeof(fr) - offsetof(RtHstupFrame, plan)));
    if (rc < 0) {
        static const char *const em[6] = {
            "ok", "invalid args", "slot dtype/size/bounds mismatch",
            "output aliasing/overlap not allowed", "grid overflow", "bf16 Tensor Core path requires dh == 64"
        };
        RT_HSTUP_ERR("ERR_INVALID_ARG", "%s: %s", verb, rc >= -5 ? em[-rc] : "invalid args");
        return -1;
    }
    if (op != 14 && !rt_hstup_ensure_module(st, errcode, errbuf, errsz)) return -1;
    if (op == 3 || op == 4) fr.isd = 1.0f / sqrtf((float)(uint32_t)fr.req.p[op - 1]);
    const RtVfStep *at = NULL;
    CUresult r = CUDA_SUCCESS; /* HSTUP_COPY_RANGE of a range onto itself queues nothing */
    if (op != 14) r = rt_vf_submit(st, st->cu.hstup_fn, &fr, fr.step, fr.nstep, false, &at);
    else if (fr.nstep) r = rt_vf_copy(st, at = fr.step);
    if (r == CUDA_SUCCESS) return 1;
    if (at->fn < 0) RT_HSTUP_ERR("ERR_CUDA", "HSTUP_COPY_RANGE: cuMemcpyDtoDAsync_v2 failed (%d)", (int)r);
    else RT_HSTUP_ERR("ERR_CUDA", "cuLaunchKernel(%s) failed (%d)", RT_HSTUP_FN_NAMES[at->fn], (int)r);
    return -1;
}

#endif /* ALIEN_ML_HAVE_W4B_LEAVES */

static int rt_cuda_hstup_try_dispatch(RtState *st, const char *verb, char **toks, int ntoks,
                                      char *payload, size_t psz, char *errcode, char *errbuf, size_t errsz) {
    if (strncmp(verb, "HSTUP_", 6) != 0) return 0;
    payload[0] = '\0';
#ifndef ALIEN_ML_HAVE_W4B_LEAVES
    (void)st; (void)toks; (void)ntoks; (void)psz;
    RT_HSTUP_ERR("ERR_NO_CUDA", "hstu_prefix requires -DALIEN_ML_HAVE_W4B_LEAVES");
    return -1;
#else
    if (st->cu.is_capturing && !rt_hstup_pin(st, verb, toks, ntoks, errcode, errbuf, errsz)) return -1;
    return rt_hstup_op(st, verb, toks, ntoks, payload, psz, errcode, errbuf, errsz);
#endif
}

#endif /* ALIEN_ML_RT_CUDA_HSTU_PREFIX_H */
