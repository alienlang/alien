#ifndef ALIEN_ML_RT_CUDA_MXFP4_H
#define ALIEN_ML_RT_CUDA_MXFP4_H

#if defined(ALIEN_ML_HAVE_GENERATED_PTX) && !defined(ALIEN_ML_HAVE_W4A_LEAVES)
#error "rt_cuda_mxfp4.h requires -DALIEN_ML_HAVE_W4A_LEAVES + rt_cuda_mxfp4_leaves.o on PTX builds"
#endif

/* -------------------------------------------------------------------------
 * Native OCP MXFP4 (E2M1 + UE8M0 block-32) + Sink-Attention + Sliding-Window
 * + Grouped MoE Clamped-SwiGLU CUDA kernels (thin C11 driver shell).
 *
 * Pure-Alien PTX overlay: rt_cuda_mxfp4_ptx.h (emit_mxfp4.aln).
 * Pure-CPU validation, tile_m cache, overlap, IEEE-754 bounds, verb dispatch,
 * launch packing, YaRN ramp, and error formatting live in freestanding Typed
 * Alien-S (ext/ml/kernels/rt_cuda_mxfp4_leaves.aln & rt_c8c_fp4_leaves.aln).
 * ------------------------------------------------------------------------- */

#include "rt_common.h"
#include <math.h>
#include <stddef.h>

#ifdef ALIEN_ML_HAVE_GENERATED_PTX
#ifndef ALIEN_ML_HAVE_C8C_QUANT_SAMPLING_LEAVES
#error "Wave C8C requires -DALIEN_ML_HAVE_C8C_QUANT_SAMPLING_LEAVES and rt_c8c_* leaf objects"
#endif
#include "rt_cuda_mxfp4_ptx.h"
#endif

typedef struct {
    uint64_t ptrs[64];
    uint32_t e[64];
    uint32_t mk[64];
    uint8_t vals[64];
    uint32_t next;
    uint32_t pad;
    uint8_t ht[128];
} RtMxTmCache;

typedef struct {
    uint64_t dev_ptr;
    int64_t numel;
    uint64_t nbytes;
    uint64_t alloc_bytes;
    uint64_t slot_id;
    uint32_t dtype;
    uint32_t flags;
} RtMxSlotDesc;

typedef struct {
    int64_t op_id;
    int64_t p[9];
    uint64_t f[4];
    int64_t is_cap;
    int64_t pad;
} RtMxPlanReq;

typedef struct {
    int64_t err_id, fn_sel, gx, gy, gz, bx, aux0, aux1;
} RtMxPlanOut;

typedef struct {
    int64_t vi, op, nslots, opt_mask, nints, nf64, f64_start, nargs;
} RtMxC8cSpec;

typedef struct {
    int64_t nstage, use_m1_fast, fn1, gx1, gy1, gz1, bx1, smem1, np1, aux_emk;
    int64_t fn2, gx2, gy2, gz2, bx2, smem2, np2, rsv;
    uint8_t k1[24];
    uint64_t v1[24];
    uint8_t k2[8];
    uint64_t v2[8];
} RtMxC8cLaunch;

typedef struct {
    CUmodule mod;
    CUfunction fn[24];
    RtMxTmCache tm;
} RtMxfp4State;

_Static_assert(sizeof(RtMxTmCache) == 1224 && offsetof(RtMxTmCache, e) == 512 &&
               offsetof(RtMxTmCache, mk) == 768 && offsetof(RtMxTmCache, vals) == 1024 &&
               offsetof(RtMxTmCache, next) == 1088 && offsetof(RtMxTmCache, ht) == 1096,
               "RtMxTmCache layout mismatch");
_Static_assert(sizeof(RtMxSlotDesc) == 48 && offsetof(RtMxSlotDesc, numel) == 8 &&
               offsetof(RtMxSlotDesc, alloc_bytes) == 24 && offsetof(RtMxSlotDesc, slot_id) == 32 &&
               offsetof(RtMxSlotDesc, dtype) == 40 && offsetof(RtMxSlotDesc, flags) == 44,
               "RtMxSlotDesc layout mismatch");
_Static_assert(sizeof(RtMxPlanReq) == 128 && offsetof(RtMxPlanReq, p) == 8 &&
               offsetof(RtMxPlanReq, f) == 80 && offsetof(RtMxPlanReq, is_cap) == 112,
               "RtMxPlanReq layout mismatch");
_Static_assert(sizeof(RtMxPlanOut) == 64 && offsetof(RtMxPlanOut, gx) == 16 &&
               offsetof(RtMxPlanOut, aux1) == 56, "RtMxPlanOut layout mismatch");
_Static_assert(sizeof(RtMxC8cSpec) == 64 && offsetof(RtMxC8cSpec, nargs) == 56,
               "RtMxC8cSpec layout mismatch");
_Static_assert(sizeof(RtMxC8cLaunch) == 432 && offsetof(RtMxC8cLaunch, k1) == 144 &&
               offsetof(RtMxC8cLaunch, v1) == 168 && offsetof(RtMxC8cLaunch, k2) == 360 &&
               offsetof(RtMxC8cLaunch, v2) == 368, "RtMxC8cLaunch layout mismatch");
_Static_assert(DT_F32 == 0 && DT_I32 == 2 && DT_BF16 == 8 && DT_U8 == 9, "RtDtype enum mismatch");

#ifdef ALIEN_ML_HAVE_W4A_LEAVES
extern int64_t w4a_mx_sm_ge80(const uint8_t *s, int64_t n);
extern int64_t w4a_mx_record_tm(uint8_t *cache, int64_t clen, int64_t p, int64_t tm, int64_t emk);
extern int64_t w4a_mx_lookup_tm(const uint8_t *cache, int64_t clen, int64_t p, int64_t e, int64_t mk);
extern int64_t w4a_mx_overlap_pair(const uint8_t *pair_slots, int64_t plen);
extern int64_t w4a_mx_plan_op(const uint8_t *req, int64_t rlen, const uint8_t *slots, int64_t slen, uint8_t *out, int64_t olen);
extern int64_t w4a_mx_moe_grid(int64_t op, int64_t mt, int64_t E, int64_t N, int64_t K, int64_t tm);
extern int64_t c8c_mx_classify_verb(const uint8_t *verb, int64_t vlen, int64_t nargs, uint8_t *out, int64_t olen);
extern int64_t c8c_mx_yarn_ramp(uint8_t *inv, int64_t ilen, int64_t half, int64_t low_b, int64_t high_b, int64_t fa_b);
extern int64_t c8c_mx_build_launch(const uint8_t *req, int64_t rlen, const uint8_t *po, int64_t plen,
                                   int64_t moe_pk, uint8_t *out, int64_t olen);
extern int64_t c8c_mx_format_err(int64_t err_id, uint8_t *errbuf, int64_t errsz);

#define RT_MX_ERR(...) rt_op_errf(errcode, errbuf, errsz, __VA_ARGS__)
#define RT_MX_FAIL(...) (RT_MX_ERR(__VA_ARGS__), -1)

static inline uint64_t rt_mx_f64_bits(double v) {
    uint64_t b = 0;
    memcpy(&b, &v, 8);
    return b;
}

static inline RtMxSlotDesc rt_mx_pack_slot(const RtSlot *s) {
    if (!s) return (RtMxSlotDesc){0};
    return (RtMxSlotDesc){ (uint64_t)s->dev_ptr, s->numel, (uint64_t)s->nbytes, (uint64_t)s->alloc_bytes,
                           (uint64_t)(uintptr_t)s, (uint32_t)s->dtype, 1u | (s->is_cuda ? 2u : 0u) };
}

static inline bool rt_mx_overlap(const RtSlot *a, const RtSlot *b) {
    if (!a || !b) return false;
    RtMxSlotDesc pair[2] = { rt_mx_pack_slot(a), rt_mx_pack_slot(b) };
    return w4a_mx_overlap_pair((const uint8_t *)pair, (int64_t)sizeof(pair)) != 0;
}

static bool rt_mxfp4_supported(const RtState *st) {
    return st && st->is_cuda && st->cu.loaded && !st->cu.is_mock &&
           w4a_mx_sm_ge80((const uint8_t *)st->sm_arch, (int64_t)strnlen(st->sm_arch, sizeof(st->sm_arch))) != 0;
}

static bool rt_mx_parse_f64(const char *s, double *out) {
    if (!s || !*s) return false;
    char *end = NULL;
    double v = strtod(s, &end);
    if (!end || *end != '\0' || !isfinite(v)) return false;
    *out = v;
    return true;
}

static void rt_cuda_mxfp4_shutdown(RtState *st) {
    if (!st || !st->mxfp4_state) return;
    RtMxfp4State *ms = (RtMxfp4State *)st->mxfp4_state;
    bool cap_blocked = st->cu.is_capturing || st->cu.capture_stuck;
    if (ms->mod) {
        if (st->cu.loaded && !st->poisoned && !cap_blocked && st->cu.cuModuleUnload) (void)st->cu.cuModuleUnload(ms->mod);
        else if (cap_blocked) (void)rt_cublas_defer_stuck_handle((void *)ms->mod);
    }
    free(ms);
    st->mxfp4_state = NULL;
}

static bool rt_mxfp4_ensure_module(RtState *st, char *errcode, char *errbuf, size_t errsz) {
    if (st->mxfp4_state && ((RtMxfp4State *)st->mxfp4_state)->mod) return true;
    if (st->cu.is_capturing)
        return RT_MX_ERR("ERR_CAPTURE", "MXFP4 module must be prepared before CUDA Graph capture (call MXFP4_PREPARE)");
#ifndef ALIEN_ML_HAVE_GENERATED_PTX
    return RT_MX_ERR("ERR_NO_CUDA", "MXFP4 built without generated PTX overlay");
#else
    static const char *const names[24] = {
        "mxfp4_dequant_bf16", "mxfp4_qkv_rope_kv",
        "mxfp4_sink_attn_prefill", "mxfp4_sink_attn_prefill_tc_d64",
        "mxfp4_sink_attn_decode", "mxfp4_sink_attn_reduce",
        "mxfp4_moe_route_group", "mxfp4_moe_route_m1",
        "mxfp4_moe_gate_up_swiglu", "mxfp4_moe_gate_up_swiglu_tc",
        "mxfp4_moe_gu_b1", "mxfp4_moe_gu_hybrid_m16", "mxfp4_moe_gu_hybrid_m32",
        "mxfp4_moe_down", "mxfp4_moe_down_tc",
        "mxfp4_moe_down_b1", "mxfp4_moe_down_hybrid_m16", "mxfp4_moe_down_hybrid_m32",
        "mxfp4_slice_last_bf16", "mxfp4_moe_combine_add",
        "mxfp4_moe_combine_rmsnorm", "mxfp4_add_rmsnorm",
        "mxfp4_step_prep", "mxfp4_bf16_gemv_bias",
    };
    RtMxfp4State *ms = (RtMxfp4State *)calloc(1, sizeof(RtMxfp4State));
    if (!ms)
        return RT_MX_ERR("ERR_OOM", "MXFP4 state allocation failed");
    CUresult r = st->cu.cuModuleLoadDataEx(&ms->mod, RT_MXFP4_PTX, 0, NULL, NULL);
    if (r != CUDA_SUCCESS) {
        free(ms);
        return RT_MX_ERR("ERR_CUDA", "MXFP4 cuModuleLoadData failed: %d", (int)r);
    }
    for (int i = 0; i < 24; ++i) {
        r = st->cu.cuModuleGetFunction(&ms->fn[i], ms->mod, names[i]);
        if (r != CUDA_SUCCESS) {
            if (st->cu.cuModuleUnload) (void)st->cu.cuModuleUnload(ms->mod);
            free(ms);
            return RT_MX_ERR("ERR_CUDA", "MXFP4 missing kernel %s: %d", names[i], (int)r);
        }
    }
    st->mxfp4_state = ms;
    return true;
#endif
}

static void rt_cuda_mxfp4_prepare_capture(RtState *st) {
    if (rt_mxfp4_supported(st) && (!st->mxfp4_state || !((RtMxfp4State *)st->mxfp4_state)->mod)) {
        char ec[32] = {0}, eb[128] = {0};
        (void)rt_mxfp4_ensure_module(st, ec, eb, sizeof(eb));
    }
}

static bool rt_mx_parse_slots(RtState *st, char **a, int n, uint32_t opt_mask,
                              CUdeviceptr *ptrs, RtMxSlotDesc *desc) {
    for (int i = 0; i < n; ++i) {
        uint64_t h = 0;
        if (!rt_parse_u64(a[i], &h)) return false;
        RtSlot *s = NULL;
        if (h == 0) {
            if (((opt_mask >> i) & 1u) == 0u) return false;
        } else {
            s = rt_lookup_handle(st, h);
            if (!s || !s->is_cuda) return false;
        }
        ptrs[i] = s ? s->dev_ptr : 0;
        desc[i] = rt_mx_pack_slot(s);
    }
    return true;
}

static bool rt_mx_parse_ints(char **a, int n, int64_t *dst) {
    for (int i = 0; i < n; ++i) {
        int v = 0;
        if (!rt_parse_int(a[i], &v)) return false;
        dst[i] = (int64_t)v;
    }
    return true;
}

static bool rt_mx_pl(const RtMxPlanReq *req, const RtMxSlotDesc *desc, int nslots, RtMxPlanOut *out,
                     char *errcode, char *errbuf, size_t errsz) {
    memset(out, 0, sizeof(*out));
    if (w4a_mx_plan_op((const uint8_t *)req, (int64_t)sizeof(*req), (const uint8_t *)desc,
                       (int64_t)((size_t)nslots * sizeof(*desc)), (uint8_t *)out, (int64_t)sizeof(*out)) == 0)
        return true;
    int64_t is_cap = c8c_mx_format_err(out->err_id, (uint8_t *)(errbuf ? errbuf : ""),
                                       errbuf ? (int64_t)errsz : 0);
    if (errcode) strcpy(errcode, is_cap ? "ERR_CAPTURE" : "ERR_INVALID_ARG");
    return false;
}

static int rt_mx_launch_stage(RtState *st, CUfunction fn, unsigned gx, unsigned gy, unsigned gz,
                              unsigned bx, const CUdeviceptr *p, const uint8_t *k, const uint64_t *v, int np,
                              char *errcode, char *errbuf, size_t errsz) {
    if (gx == 0u || gy == 0u || gz == 0u || bx == 0u)
        return RT_MX_FAIL("ERR_INVALID_ARG", "MXFP4 zero launch grid/block");
    /* cuLaunchKernel copies argument bytes: integer and float immediates share their raw bits. */
    uint32_t bits[24];
    void *params[24];
    for (int i = 0; i < np; ++i) {
        bits[i] = (uint32_t)v[i];
        params[i] = k[i] == 0 ? (void *)&p[v[i]] : k[i] == 2 ? (void *)&v[i] : (void *)&bits[i];
    }
    CUresult r = st->cu.cuLaunchKernel(fn, gx, gy, gz, bx, 1u, 1u, 0u, st->cu.stream, params, NULL);
    if (r != CUDA_SUCCESS)
        return RT_MX_FAIL("ERR_CUDA", "MXFP4 kernel launch failed: %d", (int)r);
    st->cuda_launches++;
    return 1;
}

static int rt_mx_rope_yarn(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    CUdeviceptr p[2];
    RtMxSlotDesc d[2];
    RtMxPlanReq req = {.op_id = 2, .is_cap = st->cu.is_capturing ? 1 : 0};
    RtMxPlanOut po;
    int om = 0;
    double th = 0, fa = 0, bf = 0, bs = 0;
    if (!rt_mx_parse_slots(st, a, 2, 0u, p, d) || !rt_mx_parse_ints(a + 2, 2, req.p) ||
        !rt_mx_parse_f64(a[4], &th) || !rt_mx_parse_f64(a[5], &fa) ||
        !rt_mx_parse_f64(a[6], &bf) || !rt_mx_parse_f64(a[7], &bs) || !rt_parse_int(a[8], &om))
        return RT_MX_FAIL("ERR_INVALID_ARG", "MXFP4_ROPE_YARN bad arguments");
    req.p[2] = om;
    req.f[0] = rt_mx_f64_bits(th);
    req.f[1] = rt_mx_f64_bits(fa);
    req.f[2] = rt_mx_f64_bits(bf);
    req.f[3] = rt_mx_f64_bits(bs);
    if (!rt_mx_pl(&req, d, 2, &po, errcode, errbuf, errsz)) return -1;
    int mp = (int)req.p[0], hd = (int)req.p[1], half = hd / 2;
    size_t nbytes = (size_t)po.aux0 * sizeof(float);
    float *hc = (float *)malloc(nbytes), *hs = (float *)malloc(nbytes);
    double *inv = (double *)malloc((size_t)half * sizeof(double));
    if (!hc || !hs || !inv) {
        free(hc);
        free(hs);
        free(inv);
        return RT_MX_FAIL("ERR_OOM", "MXFP4_ROPE_YARN host allocation failed");
    }
    const double pi = 3.14159265358979323846, conc = fa > 1.0 ? (0.1 * log(fa) + 1.0) : 1.0, dlog = 2.0 * log(th);
    double low = ((double)hd * log((double)om / (bf * 2.0 * pi))) / dlog;
    double high = ((double)hd * log((double)om / (bs * 2.0 * pi))) / dlog;
    for (int i = 0; i < half; ++i) inv[i] = 1.0 / pow(th, (double)(2 * i) / (double)hd);
    (void)c8c_mx_yarn_ramp((uint8_t *)inv, (int64_t)((size_t)half * 8u), half,
                           (int64_t)rt_mx_f64_bits(low), (int64_t)rt_mx_f64_bits(high), (int64_t)rt_mx_f64_bits(fa));
    for (int pos = 0; pos < mp; ++pos) {
        size_t off = (size_t)pos * (size_t)half;
        for (int i = 0; i < half; ++i) {
            double ang = (double)pos * inv[i];
            hc[off + (size_t)i] = (float)(cos(ang) * conc);
            hs[off + (size_t)i] = (float)(sin(ang) * conc);
        }
    }
    CUresult r1 = rt_cu_htod(st, p[0], hc, nbytes);
    CUresult r2 = (r1 == CUDA_SUCCESS) ? rt_cu_htod(st, p[1], hs, nbytes) : r1;
    free(hc);
    free(hs);
    free(inv);
    if (r2 != CUDA_SUCCESS)
        return RT_MX_FAIL("ERR_CUDA", "MXFP4_ROPE_YARN HtoD failed: %d", (int)r2);
    return 1;
}

static int rt_mx_exec_spec(RtState *st, const RtMxC8cSpec *sp, char **a, const char *verb,
                           char *errcode, char *errbuf, size_t errsz) {
    CUdeviceptr p[11];
    RtMxSlotDesc d[11];
    RtMxPlanReq req = {.op_id = sp->op};
    RtMxPlanOut po;
    const char *tag = sp->op <= 8 || sp->op == 11 ? verb : "MXFP4";
    if (!rt_mx_parse_slots(st, a, (int)sp->nslots, (uint32_t)sp->opt_mask, p, d) ||
        !rt_mx_parse_ints(a + sp->nslots, (int)sp->nints, req.p)) {
        if (sp->op == 1) {
            RT_MX_ERR("ERR_INVALID_ARG", "MXFP4_DEQUANT_BF16 expects blocks scales out N(>=1) K(>=32, %%32==0)");
        } else {
            RT_MX_ERR("ERR_INVALID_ARG", "%s bad arguments", tag);
        }
        return -1;
    }
    for (int i = 0; i < (int)sp->nf64; ++i) {
        double dv = 0.0;
        if (!rt_mx_parse_f64(a[sp->f64_start + i], &dv))
            return RT_MX_FAIL("ERR_INVALID_ARG", "%s bad arguments", tag);
        req.f[i] = rt_mx_f64_bits(dv);
    }
    if (!rt_mx_pl(&req, d, (int)sp->nslots, &po, errcode, errbuf, errsz) ||
        !rt_mxfp4_ensure_module(st, errcode, errbuf, errsz)) return -1;
    RtMxfp4State *ms = (RtMxfp4State *)st->mxfp4_state;
    int64_t moe_pk = 0;
    if (sp->op == 7 || sp->op == 8) {
        int64_t tm = w4a_mx_lookup_tm((const uint8_t *)&ms->tm, (int64_t)sizeof(ms->tm),
                                      (int64_t)(uint64_t)p[8], req.p[1], req.p[0]);
        moe_pk = w4a_mx_moe_grid(sp->op, req.p[0], req.p[1], req.p[2], req.p[3], tm);
    }
    RtMxC8cLaunch kd;
    int64_t brc = c8c_mx_build_launch((const uint8_t *)&req, (int64_t)sizeof(req),
                                      (const uint8_t *)&po, (int64_t)sizeof(po), moe_pk,
                                      (uint8_t *)&kd, (int64_t)sizeof(kd));
    if (brc == -2)
        return RT_MX_FAIL("ERR_INVALID_ARG", "%s requires matching MXFP4_MOE_ROUTE_GROUP on task_cnt", verb);
    if (brc != 0)
        return RT_MX_FAIL("ERR_INVALID_ARG", "MXFP4 launch build failed");
    if (sp->op == 6)
        (void)w4a_mx_record_tm((uint8_t *)&ms->tm, (int64_t)sizeof(ms->tm),
                               (int64_t)(uint64_t)p[8], req.p[3], kd.aux_emk);
    int rc = rt_mx_launch_stage(st, ms->fn[kd.fn1], (unsigned)kd.gx1, (unsigned)kd.gy1, (unsigned)kd.gz1,
                                (unsigned)kd.bx1, p, kd.k1, kd.v1, (int)kd.np1, errcode, errbuf, errsz);
    if (rc != 1 || kd.nstage < 2) return rc;
    return rt_mx_launch_stage(st, ms->fn[kd.fn2], (unsigned)kd.gx2, (unsigned)kd.gy2, (unsigned)kd.gz2,
                              (unsigned)kd.bx2, p, kd.k2, kd.v2, (int)kd.np2, errcode, errbuf, errsz);
}

static inline int rt_mx_add_rmsnorm(RtState *st, char **a, char *ec, char *eb, size_t ez) {
    RtMxC8cSpec sp;
    (void)c8c_mx_classify_verb((const uint8_t *)"MXFP4_ADD_RMSNORM", 17, 7, (uint8_t *)&sp, (int64_t)sizeof(sp));
    return rt_mx_exec_spec(st, &sp, a, "MXFP4_ADD_RMSNORM", ec, eb, ez);
}

static inline int rt_mx_moe_gate_up(RtState *st, char **a, char *ec, char *eb, size_t ez) {
    RtMxC8cSpec sp;
    (void)c8c_mx_classify_verb((const uint8_t *)"MXFP4_MOE_GATE_UP_SWIGLU", 24, 17, (uint8_t *)&sp, (int64_t)sizeof(sp));
    return rt_mx_exec_spec(st, &sp, a, "MXFP4_MOE_GATE_UP_SWIGLU", ec, eb, ez);
}

static int rt_cuda_mxfp4_try_dispatch(RtState *st, const char *verb, char **toks, int ntoks,
                                      char *payload, size_t psz, char *errcode, char *errbuf, size_t errsz) {
    (void)psz;
    RtMxC8cSpec sp;
    int64_t cls = c8c_mx_classify_verb((const uint8_t *)verb, (int64_t)strnlen(verb, 33u), (int64_t)(ntoks - 3),
                                       (uint8_t *)&sp, (int64_t)sizeof(sp));
    if (cls == 0) return 0;
    if (payload) payload[0] = '\0';
    if (cls == -2)
        return RT_MX_FAIL("ERR_PARSE", "unknown MXFP4 verb");
    if (cls == -1)
        return RT_MX_FAIL("ERR_PARSE", "%s expects %lld arguments", verb, (long long)sp.nargs);
    if (!rt_mxfp4_supported(st))
        return RT_MX_FAIL("ERR_UNSUPPORTED", "MXFP4 kernels require a real NVIDIA CUDA device with sm_80 or newer");
    char **a = toks + 3;
    if (sp.vi == 0) return rt_mxfp4_ensure_module(st, errcode, errbuf, errsz) ? 1 : -1;
    if (sp.vi == 2) return rt_mx_rope_yarn(st, a, errcode, errbuf, errsz);
    return rt_mx_exec_spec(st, &sp, a, verb, errcode, errbuf, errsz);
}
#else
static inline void rt_cuda_mxfp4_shutdown(RtState *st) {
    (void)st;
}
static inline void rt_cuda_mxfp4_prepare_capture(RtState *st) {
    (void)st;
}
static inline int rt_cuda_mxfp4_try_dispatch(RtState *st, const char *verb, char **toks, int ntoks,
                                             char *payload, size_t psz, char *errcode, char *errbuf, size_t errsz) {
    (void)st;
    (void)toks;
    (void)ntoks;
    (void)psz;
    if (strncmp(verb, "MXFP4_", 6) != 0) return 0;
    if (payload) payload[0] = '\0';
    if (errcode) strcpy(errcode, "ERR_NO_CUDA");
    if (errbuf && errsz > 0) snprintf(errbuf, errsz, "MXFP4 kernels require -DALIEN_ML_HAVE_W4A_LEAVES + rt_cuda_mxfp4_leaves.o");
    return -1;
}
#endif

#undef RT_MX_FAIL
#undef RT_MX_ERR
#endif /* ALIEN_ML_RT_CUDA_MXFP4_H */
