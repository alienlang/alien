#ifndef ALIEN_ML_RT_CUDA_ANN_H
#define ALIEN_ML_RT_CUDA_ANN_H

/* Native GPU RAG & Vector-Search Kernels (Wave 5, sm_80+, stream-ordered & CUDA-Graph capturable).
 * Verb contracts, validation, alignment/overlap/alias checks, Top-K chunking, IVF search planning
 * and the driver-call queue live in freestanding Typed Alien-S leaves: ext/ml/kernels/rt_ann_leaves.aln. */

#if defined(ALIEN_ML_HAVE_GENERATED_PTX) && !defined(ALIEN_ML_HAVE_W4B_LEAVES)
#error "ext/ml/rt_cuda_ann.h requires -DALIEN_ML_HAVE_W4B_LEAVES + rt_ann_leaves.o on PTX builds"
#endif

#include "rt_cuda_rl.h"

#ifdef ALIEN_ML_HAVE_GENERATED_PTX
#include "rt_cuda_ann_ptx.h"
#endif

#define RT_ANN_ERR(code, ...) do { \
    strcpy(errcode, (code)); \
    snprintf(errbuf, errsz, __VA_ARGS__); \
} while (0)

#ifdef ALIEN_ML_HAVE_W4B_LEAVES
typedef struct {
    uint32_t present, dtype, esz, pad;
    int64_t numel;
    uint64_t dev_ptr, ov_len, off_elems, slot_ptr;
} W4bAnnSlot;

typedef struct {
    uint32_t op, pad0;
    int64_t p[5];
    uint32_t f0, pad1;
    uint64_t rsv;
    W4bAnnSlot slots[14];
} W4bAnnReq;

typedef struct {
    uint32_t mode, slices, c, gx, gy, bx, smem, aux0, aux1, aux2;
    uint64_t part_elems, vptr, pad;
} W4bAnnPlan;

/* Call frame of one verb. The leaf writes everything from plan on. req.pad1 holds the seed of ANN_GEN_CLUSTERED_BF16. */
typedef struct {
    W4bAnnReq req;
    W4bAnnPlan plan;
    int64_t nstep;
    RtVfStep step[];
} RtAnnFrame;
/* Frame size for n driver calls. Only ANN_IVF_SEARCH_SQ8 makes more than 2. */
#define RT_ANN_FRAME(n) (offsetof(RtAnnFrame, step) + (n) * sizeof(RtVfStep))

_Static_assert(DT_F32 == 0 && DT_I32 == 2 && DT_U32 == 3 && DT_BF16 == 8 && DT_U8 == 9, "W4bAnn RtDtype enum pin");
_Static_assert(sizeof(W4bAnnSlot) == 56 && offsetof(W4bAnnSlot, dtype) == 4 && offsetof(W4bAnnSlot, esz) == 8 &&
               offsetof(W4bAnnSlot, numel) == 16 && offsetof(W4bAnnSlot, dev_ptr) == 24 &&
               offsetof(W4bAnnSlot, ov_len) == 32 && offsetof(W4bAnnSlot, off_elems) == 40 &&
               offsetof(W4bAnnSlot, slot_ptr) == 48, "W4bAnnSlot layout pin");
_Static_assert(sizeof(W4bAnnReq) == 848 && offsetof(W4bAnnReq, p) == 8 && offsetof(W4bAnnReq, f0) == 48 &&
               offsetof(W4bAnnReq, slots) == 64, "W4bAnnReq layout pin");
_Static_assert(sizeof(W4bAnnPlan) == 64 && offsetof(W4bAnnPlan, slices) == 4 && offsetof(W4bAnnPlan, c) == 8 &&
               offsetof(W4bAnnPlan, gx) == 12 && offsetof(W4bAnnPlan, gy) == 16 && offsetof(W4bAnnPlan, bx) == 20 &&
               offsetof(W4bAnnPlan, smem) == 24 && offsetof(W4bAnnPlan, aux0) == 28 &&
               offsetof(W4bAnnPlan, aux1) == 32 && offsetof(W4bAnnPlan, aux2) == 36 &&
               offsetof(W4bAnnPlan, part_elems) == 40 && offsetof(W4bAnnPlan, vptr) == 48 &&
               offsetof(W4bAnnPlan, pad) == 56, "W4bAnnPlan layout pin");
_Static_assert(offsetof(W4bAnnReq, pad1) == 52 && offsetof(RtAnnFrame, plan) == 848 && offsetof(RtAnnFrame, nstep) == 912 &&
               offsetof(RtAnnFrame, step) == 920 && RT_ANN_FRAME(8) == 1240, "RtAnnFrame layout pin");

extern int64_t w4b_ann_verb(const uint8_t *verb, int64_t vlen, uint8_t *out, int64_t olen);
extern int64_t w4b_ann_run(const uint8_t *req, int64_t rlen, uint8_t *out, int64_t olen);

#define RT_ANN_NFN 16

static inline __attribute__((always_inline)) int rt_ann_slot(RtState *st, const char *tok, unsigned kind, void *dst) {
    char hbuf[32];
    uint64_t h = 0, off = 0;
    const char *plus = NULL;
    if (rt_parse_u64(tok, &h)) { /* digits only */
        if (h == 0) return kind == RT_VF_OPT ? 0 : RT_VF_SLOT;
    } else {
        plus = strchr(tok, '+');
        const size_t n = plus ? (size_t)(plus - tok) : 0;
        if (n == 0 || n >= sizeof(hbuf)) return RT_VF_SLOT;
        memcpy(hbuf, tok, n);
        hbuf[n] = '\0';
        if (!rt_parse_u64(hbuf, &h) || h == 0 || !rt_parse_u64(plus + 1, &off)) return RT_VF_SLOT;
    }
    const RtSlot *s = rt_lookup_handle(st, h);
    if (!s || !s->is_cuda || !s->dev_ptr || (plus && (s->numel < 0 || off > (uint64_t)s->numel)) ||
        (off != 0 && kind != RT_VF_OFF))
        return RT_VF_SLOT;
    *(W4bAnnSlot *)dst = (W4bAnnSlot){1u, (uint32_t)s->dtype, (uint32_t)rt_dtype_size(s->dtype), 0u, s->numel,
                                      (uint64_t)s->dev_ptr, (uint64_t)(s->nbytes > s->alloc_bytes ? s->nbytes : s->alloc_bytes),
                                      off, (uint64_t)(uintptr_t)s};
    return 0;
}

static bool rt_ann_ensure_module(RtState *st, char *errcode, char *errbuf, size_t errsz) {
    if (st->cu.ann_mod) return true;
    if (st->cu.is_capturing) {
        RT_ANN_ERR("ERR_CAPTURE", "run ANN_PREPARE before CUDA Graph capture");
        return false;
    }
#ifndef ALIEN_ML_HAVE_GENERATED_PTX
    RT_ANN_ERR("ERR_NO_CUDA", "ann built without generated PTX overlay");
    return false;
#else
    static const char *const names[RT_ANN_NFN] = {
        "ann_qknorm_rope_split_bf16", "ann_attn_merge_lse_bf16", "ann_pool_l2norm_bf16", "ann_rerank_score_bf16",
        "ann_topk_stage1_f32", "ann_topk_merge_f32", "ann_quant_query_sq8", "ann_ivf_count",
        "ann_ivf_prefix_sum", "ann_ivf_scatter_sq8", "ann_ivf_sq8_scan_single", "ann_ivf_group_scatter",
        "ann_ivf_sq8_scan_multi", "ann_kmeans_accum_bf16", "ann_kmeans_norm_bf16", "ann_gen_clustered_bf16",
    };
    CUmodule mod = NULL;
    const CUresult r = st->cu.cuModuleLoadDataEx(&mod, RT_ANN_PTX, 0, NULL, NULL);
    if (!rt_vf_bind(st, r, &mod, names, RT_ANN_NFN, st->cu.ann_fn, false, "cuModuleLoadDataEx(ann) failed: %d",
                    "cuModuleGetFunction(%s) failed", errcode, errbuf, errsz)) return false;
    st->cu.ann_mod = mod;
    return true;
#endif
}

/* Runs one verb in a call frame of size bytes. Inlined into one function per frame size. */
static inline __attribute__((always_inline)) int rt_ann_verb_run(RtState *st, const char *verb, char **toks, int ntoks, char *payload,
                                                            size_t psz, char *errcode, char *errbuf, size_t errsz,
                                                            RtAnnFrame *fr, size_t size) {
    RtVfVerb v;
    const int64_t op = w4b_ann_verb((const uint8_t *)verb, (int64_t)strlen(verb), (uint8_t *)&v, (int64_t)sizeof(v));
    if (op < 0) return 0;
    if (ntoks != 3 + v.nargs) {
        RT_ANN_ERR("ERR_PARSE", "%s expects %d arguments", verb, v.nargs);
        return -1;
    }
    if (!rt_l3_supported(st)) {
        RT_ANN_ERR("ERR_UNSUPPORTED", "ANN kernels require an sm_80+ NVIDIA CUDA device");
        return -1;
    }
    if (op == 0) return rt_ann_ensure_module(st, errcode, errbuf, errsz) ? 1 : -1;
    int seed = 0;
    if (op == 16 && !rt_parse_int(toks[11], &seed)) {
        RT_ANN_ERR("ERR_INVALID_ARG", "ANN_GEN_CLUSTERED_BF16: invalid seed");
        return -1;
    }
    memset(fr, 0, offsetof(RtAnnFrame, nstep));
    fr->req.op = (uint32_t)op;
    const int bad = rt_vf_args(st, toks + 3, &v, rt_ann_slot, fr->req.slots, sizeof(fr->req.slots[0]), fr->req.p, &fr->req.f0);
    if (bad) {
        RT_ANN_ERR("ERR_INVALID_ARG", bad == RT_VF_SLOT ? "%s: invalid slot argument" :
                   bad == RT_VF_INT ? "%s: invalid integer argument" : "%s: invalid float argument", verb);
        return -1;
    }
    fr->req.pad1 = (uint32_t)seed;
    const int64_t rc = w4b_ann_run((const uint8_t *)&fr->req, (int64_t)sizeof(fr->req), (uint8_t *)&fr->plan,
                                   (int64_t)(size - offsetof(RtAnnFrame, plan)));
    if (rc < 0) {
        static const char *const em[7] = {
            "ok", "invalid args", "shape overflow", "slot dtype/size/alignment mismatch",
            "output aliasing not allowed", "grid overflow", "multi-query scratch slot mismatch"
        };
        RT_ANN_ERR("ERR_INVALID_ARG", "%s: %s", verb, rc >= -6 ? em[-rc] : "invalid args");
        return -1;
    }
    if (op == 5) { snprintf(payload, psz, "%u %" PRIu64, fr->plan.c, fr->plan.part_elems); return 1; }
    if (op == 12) { snprintf(payload, psz, "%u %u %" PRIu64, fr->plan.mode, fr->plan.slices, fr->plan.part_elems); return 1; }
    if (!rt_ann_ensure_module(st, errcode, errbuf, errsz)) return -1;
    const RtVfStep *at = NULL;
    const CUresult r = rt_vf_submit(st, st->cu.ann_fn, fr, fr->step, fr->nstep, true, &at);
    if (r == CUDA_SUCCESS) return 1;
    if (at->fn >= 0) RT_ANN_ERR("ERR_CUDA", "ann kernel %d launch failed: %d", at->fn, r);
    else RT_ANN_ERR("ERR_CUDA", "ANN_IVF_SEARCH_SQ8: %s failed",
                    at->fn == -1 ? "cuMemsetD32Async(scratch)" : "cuMemcpyDtoDAsync(cursors)");
    return -1;
}

RT_NOINLINE static int rt_ann_op(RtState *st, const char *verb, char **toks, int ntoks, char *payload, size_t psz,
                                 char *errcode, char *errbuf, size_t errsz) {
    union { RtAnnFrame fr; uint8_t room[RT_ANN_FRAME(2)]; } u;
    return rt_ann_verb_run(st, verb, toks, ntoks, payload, psz, errcode, errbuf, errsz, &u.fr, sizeof(u));
}

RT_NOINLINE static int rt_ann_search_op(RtState *st, const char *verb, char **toks, int ntoks, char *payload, size_t psz,
                                        char *errcode, char *errbuf, size_t errsz) {
    union { RtAnnFrame fr; uint8_t room[RT_ANN_FRAME(8)]; } u;
    return rt_ann_verb_run(st, verb, toks, ntoks, payload, psz, errcode, errbuf, errsz, &u.fr, sizeof(u));
}
#endif /* ALIEN_ML_HAVE_W4B_LEAVES */

static int rt_cuda_ann_try_dispatch(RtState *st, const char *verb, char **toks, int ntoks,
                                    char *payload, size_t psz, char *errcode, char *errbuf, size_t errsz) {
    if (strncmp(verb, "ANN_", 4) != 0) return 0;
    payload[0] = '\0';
#ifndef ALIEN_ML_HAVE_W4B_LEAVES
    (void)st; (void)toks; (void)ntoks; (void)psz;
    RT_ANN_ERR("ERR_NO_CUDA", "ann requires -DALIEN_ML_HAVE_W4B_LEAVES");
    return -1;
#else
    /* One call through a pointer: Clang then makes it a tail call, and this frame costs no stack. */
    int (*const op)(RtState *, const char *, char **, int, char *, size_t, char *, char *, size_t) =
        strcmp(verb, "ANN_IVF_SEARCH_SQ8") ? rt_ann_op : rt_ann_search_op;
    return op(st, verb, toks, ntoks, payload, psz, errcode, errbuf, errsz);
#endif
}

#endif /* ALIEN_ML_RT_CUDA_ANN_H */
