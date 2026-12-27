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
 * The verb table, validation, tile_m cache, overlap, IEEE-754 bounds, launch grids and
 * kernel parameters live in freestanding Typed Alien-S (ext/ml/kernels/rt_cuda_mxfp4_leaves.aln).
 * ------------------------------------------------------------------------- */

#include "rt_cuda_mamba2.h" /* RtCuVerb, RtCuStep, rt_cu_verb_* */
#include <math.h>
#include <stddef.h>

#ifdef ALIEN_ML_HAVE_GENERATED_PTX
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

enum { RT_MX_NFN = 24 };
typedef struct {
    CUmodule mod;
    CUfunction fn[RT_MX_NFN];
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
_Static_assert(DT_F32 == 0 && DT_I32 == 2 && DT_BF16 == 8 && DT_U8 == 9, "RtDtype enum mismatch");

#ifdef ALIEN_ML_HAVE_W4A_LEAVES
extern int64_t w4a_mx_sm_ge80(const uint8_t *s, int64_t n);
extern int64_t w4a_mx_plan_op(const uint8_t *req, int64_t rlen, const uint8_t *slots, int64_t slen, uint8_t *out, int64_t olen);
extern int64_t w4a_mx_verb(const uint8_t *verb, int64_t verb_len);
extern int64_t w4a_mx_run(const uint8_t *req, int64_t req_len, const uint8_t *slots, int64_t slots_len, uint8_t *q, int64_t q_len);
extern int64_t w4a_mx_bind_tm(uint8_t *cache, int64_t cache_len, const uint8_t *w, int64_t w_len, uint8_t *q, int64_t q_len, int64_t op);

#define RT_MX_ERR(code, ...) do { \
    if (errcode) strcpy(errcode, (code)); \
    if (errbuf && errsz) snprintf(errbuf, errsz, __VA_ARGS__); \
} while (0)

static inline uint64_t rt_mx_f64_bits(double v) { uint64_t b = 0; memcpy(&b, &v, 8); return b; }

static inline RtMxSlotDesc rt_mx_pack_slot(const RtSlot *s) {
    if (!s) return (RtMxSlotDesc){0};
    return (RtMxSlotDesc){ (uint64_t)s->dev_ptr, s->numel, (uint64_t)s->nbytes, (uint64_t)s->alloc_bytes,
                           (uint64_t)(uintptr_t)s, (uint32_t)s->dtype, 1u | (s->is_cuda ? 2u : 0u) };
}

static bool rt_mxfp4_supported(const RtState *st) {
    return st && st->is_cuda && st->cu.loaded && !st->cu.is_mock &&
           w4a_mx_sm_ge80((const uint8_t *)st->sm_arch, (int64_t)sizeof(st->sm_arch)) != 0; /* stops at the NUL */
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

static RT_NOINLINE bool rt_mxfp4_ensure_module(RtState *st, char *errcode, char *errbuf, size_t errsz) {
    if (st->mxfp4_state && ((RtMxfp4State *)st->mxfp4_state)->mod) return true;
    if (st->cu.is_capturing) {
        RT_MX_ERR("ERR_CAPTURE", "MXFP4 module must be prepared before CUDA Graph capture (call MXFP4_PREPARE)");
        return false;
    }
#ifndef ALIEN_ML_HAVE_GENERATED_PTX
    RT_MX_ERR("ERR_NO_CUDA", "MXFP4 built without generated PTX overlay");
    return false;
#else
    RtMxfp4State *ms = (RtMxfp4State *)calloc(1, sizeof(RtMxfp4State));
    if (!ms) { RT_MX_ERR("ERR_OOM", "MXFP4 state allocation failed"); return false; }
    static const char *const names[RT_MX_NFN] = {
        "mxfp4_dequant_bf16", "mxfp4_qkv_rope_kv", "mxfp4_sink_attn_prefill", "mxfp4_sink_attn_prefill_tc_d64",
        "mxfp4_sink_attn_decode", "mxfp4_sink_attn_reduce", "mxfp4_moe_route_group", "mxfp4_moe_route_m1",
        "mxfp4_moe_gate_up_swiglu", "mxfp4_moe_gate_up_swiglu_tc", "mxfp4_moe_gu_b1", "mxfp4_moe_gu_hybrid_m16",
        "mxfp4_moe_gu_hybrid_m32", "mxfp4_moe_down", "mxfp4_moe_down_tc", "mxfp4_moe_down_b1", "mxfp4_moe_down_hybrid_m16",
        "mxfp4_moe_down_hybrid_m32", "mxfp4_slice_last_bf16", "mxfp4_moe_combine_add", "mxfp4_moe_combine_rmsnorm",
        "mxfp4_add_rmsnorm", "mxfp4_step_prep", "mxfp4_bf16_gemv_bias"
    };
    const CUresult r = st->cu.cuModuleLoadDataEx(&ms->mod, RT_MXFP4_PTX, 0, NULL, NULL);
    if (!rt_cu_module_fns(st, r, &ms->mod, names, RT_MX_NFN, ms->fn, "MXFP4 cuModuleLoadData failed: %d",
                          "MXFP4 missing kernel %s: %d", errcode, errbuf, errsz)) { free(ms); return false; }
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

/* Reports the planner's refusal err_id. */
static RT_NOINLINE int rt_mx_plan_err(int64_t err_id, char *errcode, char *errbuf, size_t errsz) {
    static const char *const msgs[] = {
        "MXFP4 invalid arguments",
        "MXFP4_DEQUANT_BF16 expects blocks scales out N(>=1) K(>=32, %32==0)",
        "MXFP4_DEQUANT_BF16 size overflow", "MXFP4_DEQUANT_BF16 buffer dtype/size/alias mismatch",
        "MXFP4_DEQUANT_BF16 grid overflow", "MXFP4_ROPE_YARN cannot run during CUDA Graph capture",
        "MXFP4_ROPE_YARN invalid hyper-parameters", "MXFP4_ROPE_YARN cos/sin slots invalid or overlapping",
        "MXFP4_QKV_ROPE_KV invalid shape", "MXFP4_QKV_ROPE_KV size overflow",
        "MXFP4_QKV_ROPE_KV cos/sin table too small for positions", "MXFP4_QKV_ROPE_KV buffer dtype/size/alias mismatch",
        "MXFP4_QKV_ROPE_KV grid overflow", "MXFP4_SINK_ATTN_PREFILL invalid shape/window/cap",
        "MXFP4_SINK_ATTN_PREFILL size overflow", "MXFP4_SINK_ATTN_PREFILL buffer dtype/size/alias mismatch",
        "MXFP4_SINK_ATTN_PREFILL grid overflow", "MXFP4_SINK_ATTN_DECODE invalid shape/window/nsplits",
        "MXFP4_SINK_ATTN_DECODE size overflow", "MXFP4_SINK_ATTN_DECODE buffer dtype/size/alias mismatch",
        "MXFP4_SINK_ATTN_DECODE split buffers invalid or overlapping",
        "MXFP4_MOE_ROUTE_GROUP requires M>=1, 1<=E<=256, 1<=K_top<=min(8,E), tile_m in 1..16 or 32",
        "MXFP4_MOE_ROUTE_GROUP size overflow", "MXFP4_MOE_ROUTE_GROUP buffer dtype/size mismatch",
        "MXFP4_MOE_ROUTE_GROUP output overlaps logits", "MXFP4_MOE_ROUTE_GROUP outputs overlap each other",
        "MXFP4_MOE_GATE_UP_SWIGLU invalid dimensions or alpha/limit", "MXFP4_MOE_GATE_UP_SWIGLU size overflow",
        "MXFP4_MOE_GATE_UP_SWIGLU buffer dtype/size/alignment mismatch", "MXFP4_MOE_GATE_UP_SWIGLU out overlaps input",
        "MXFP4_MOE_DOWN invalid dimensions", "MXFP4_MOE_DOWN size overflow",
        "MXFP4_MOE_DOWN buffer dtype/size/alignment mismatch", "MXFP4_MOE_DOWN out overlaps input",
        "MXFP4_MOE_COMBINE_ADD bad arguments", "MXFP4_MOE_COMBINE_ADD buffer dtype/size/alias mismatch",
        "MXFP4_MOE_COMBINE_ADD grid overflow", "MXFP4_MOE_COMBINE_RMSNORM bad arguments",
        "MXFP4_MOE_COMBINE_RMSNORM buffer dtype/size/alias mismatch", "MXFP4_ADD_RMSNORM bad arguments",
        "MXFP4_ADD_RMSNORM buffer dtype/size/alias mismatch",
        "MXFP4_STEP_PREP expects distinct i32 positions[B] seq_lens[B] B>=1",
        "MXFP4_BF16_GEMV_BIAS expects 1<=M<=4, N>=1, K>=8 (%8==0)",
        "MXFP4_BF16_GEMV_BIAS buffer dtype/size/alignment/alias mismatch",
        "MXFP4_SLICE_LAST expects src dst B>=1 S>=1 D>=1", "MXFP4_SLICE_LAST buffer dtype/size/alias mismatch",
        "MXFP4_SLICE_LAST grid overflow"
    };
    int64_t eid = (err_id >= 0 && err_id < (int64_t)(sizeof(msgs) / sizeof(msgs[0]))) ? err_id : 0;
    RT_MX_ERR(eid == 5 ? "ERR_CAPTURE" : "ERR_INVALID_ARG", "%s", msgs[eid]);
    return -1;
}

static RT_NOINLINE int rt_mx_rope_yarn(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtMxSlotDesc d[2]; RtMxPlanReq req = {.op_id = 2, .is_cap = st->cu.is_capturing ? 1 : 0}; RtMxPlanOut po;
    int om = 0; double h[4];
    bool ok = true;
    for (int i = 0; ok && i < 2; ++i) {
        const RtSlot *s;
        uint64_t handle;
        ok = rt_cu_verb_slot(st, a[i], 0u, i, RT_CU_ON_DEV, &s, &handle);
        if (ok) d[i] = rt_mx_pack_slot(s);
    }
    ok = ok && rt_cu_verb_ints(a + 2, 2, (uint64_t *)req.p);
    for (int i = 0; ok && i < 4; ++i) {
        ok = rt_mx_parse_f64(a[4 + i], &h[i]);
        if (ok) req.f[i] = rt_mx_f64_bits(h[i]);
    }
    if (!ok || !rt_parse_int(a[8], &om)) { RT_MX_ERR("ERR_INVALID_ARG", "MXFP4_ROPE_YARN bad arguments"); return -1; }
    req.p[2] = om; po.err_id = 0;
    if (w4a_mx_plan_op((const uint8_t *)&req, (int64_t)sizeof(req), (const uint8_t *)d, (int64_t)sizeof(d), (uint8_t *)&po,
                       (int64_t)sizeof(po)) != 0) return rt_mx_plan_err(po.err_id, errcode, errbuf, errsz);
    const double th = h[0], fa = h[1], bf = h[2], bs = h[3];
    int mp = (int)req.p[0], hd = (int)req.p[1], half = hd / 2;
    size_t nbytes = (size_t)po.aux0 * sizeof(float);
    float *hc = (float *)malloc(nbytes), *hs = (float *)malloc(nbytes);
    double *inv = (double *)malloc((size_t)half * sizeof(double));
    if (!hc || !hs || !inv) { free(hc); free(hs); free(inv); RT_MX_ERR("ERR_OOM", "MXFP4_ROPE_YARN host allocation failed"); return -1; }
    const double pi = 3.14159265358979323846, conc = fa > 1.0 ? (0.1 * log(fa) + 1.0) : 1.0, dlog = 2.0 * log(th);
    double low = ((double)hd * log((double)om / (bf * 2.0 * pi))) / dlog;
    double high = ((double)hd * log((double)om / (bs * 2.0 * pi))) / dlog;
    double span = (high - low > 0.001) ? (high - low) : 0.001;
    for (int i = 0; i < half; ++i) {
        double bi = 1.0 / pow(th, (double)(2 * i) / (double)hd);
        if (fa > 1.0) {
            double r = ((double)i - low) / span; r = r < 0.0 ? 0.0 : (r > 1.0 ? 1.0 : r);
            double ex = 1.0 - r; inv[i] = (bi / fa) * (1.0 - ex) + bi * ex;
        } else inv[i] = bi;
    }
    for (int p = 0; p < mp; ++p) {
        size_t off = (size_t)p * (size_t)half;
        for (int i = 0; i < half; ++i) {
            double ang = (double)p * inv[i];
            hc[off + (size_t)i] = (float)(cos(ang) * conc);
            hs[off + (size_t)i] = (float)(sin(ang) * conc);
        }
    }
    CUresult r1 = rt_cu_htod(st, (CUdeviceptr)d[0].dev_ptr, hc, nbytes);
    CUresult r2 = (r1 == CUDA_SUCCESS) ? rt_cu_htod(st, (CUdeviceptr)d[1].dev_ptr, hs, nbytes) : r1;
    free(hc); free(hs); free(inv);
    if (r2 != CUDA_SUCCESS) { RT_MX_ERR("ERR_CUDA", "MXFP4_ROPE_YARN HtoD failed: %d", (int)r2); return -1; }
    return 1;
}

/* Parses the arguments of a verb in their order: tensors, integers, then floats, which stay doubles until the launch. */
static RT_NOINLINE bool rt_mx_args(RtState *st, int64_t word, char **a, uint64_t *w) {
    const RtCuVerb v = rt_cu_verb(word);
    if (!rt_cu_verb_slots(st, a, v, RT_CU_ON_DEV, w) || !rt_cu_verb_ints(a + v.ns, v.ni, w + v.ns)) return false;
    for (int i = v.ns + v.ni, end = i + v.kind; i < end; ++i) {
        double d;
        if (!rt_mx_parse_f64(a[i], &d)) return false;
        w[i] = rt_mx_f64_bits(d);
    }
    return true;
}

/* The plan of a verb, which w4a_mx_run replaces by a launch. aux0 and aux1 of the plan stay readable. */
typedef union { RtMxPlanOut plan; RtCuStep step; } RtMxQueue;

/* Plans and submits one kernel verb. */
static RT_NOINLINE int rt_mx_exec(RtState *st, int64_t word, char **toks, char *errcode, char *errbuf, size_t errsz) {
    const RtCuVerb v = rt_cu_verb(word);
    const int ns = v.ns, ni = v.ni, x = ns + ni, aux = x + v.kind, nq = v.op == 5 ? 2 : 1; /* split decode reduces in a second launch */
    RtMxQueue q[nq];
    uint64_t w[aux + 1]; /* From w[x]: the floats, then aux0 of the plan. */
    int64_t n;
    if (!rt_mx_args(st, word, toks + 3, w)) {
        if (errcode) strcpy(errcode, "ERR_INVALID_ARG");
        if (errbuf && errsz) rt_cu_verb_text(errbuf, errsz, v.op >= 9 && v.op != 11 ? "MXFP4" : toks[2],
                                             v.op == 1 ? " expects blocks scales out N(>=1) K(>=32, %32==0)" : " bad arguments");
        return -1;
    }
    {
        RtMxPlanReq req[rt_cu_verb_one(v)];
        RtMxSlotDesc slots[ns];
        for (int i = 0; i < ns; ++i) {
            slots[i] = rt_mx_pack_slot(rt_cu_verb_at(&w[i]));
            w[i] = slots[i].dev_ptr;
        }
        rt_cu_verb_copy(req->p, w + ns, ni);
        for (int i = 0; i < v.kind; ++i) req->f[i] = w[x + i];
        q->plan.err_id = 0;
        req->op_id = v.op; req->is_cap = 0;
        n = w4a_mx_run((const uint8_t *)req, (int64_t)sizeof(req), (const uint8_t *)slots, (int64_t)sizeof(slots), (uint8_t *)q, (int64_t)sizeof(q));
    }
    if (n < 0) return rt_mx_plan_err(q->plan.err_id, errcode, errbuf, errsz);
    w[aux] = (uint64_t)q->plan.aux0;
    if (!rt_mxfp4_ensure_module(st, errcode, errbuf, errsz)) return -1;
    RtMxfp4State *ms = (RtMxfp4State *)st->mxfp4_state;
    if (v.op >= 6 && v.op <= 8 && w4a_mx_bind_tm((uint8_t *)&ms->tm, (int64_t)sizeof(ms->tm), (const uint8_t *)w, (int64_t)sizeof(w),
                                                 (uint8_t *)q, (int64_t)sizeof(q), v.op) != 0) {
        if (errcode) strcpy(errcode, "ERR_INVALID_ARG");
        if (errbuf && errsz) rt_cu_verb_text(errbuf, errsz, toks[2], " requires matching MXFP4_MOE_ROUTE_GROUP on task_cnt");
        return -1;
    }
    for (int i = 0; i < v.kind; ++i) rt_cu_verb_narrow(&w[x + i]);
    for (int i = 0; i < (int)n; ++i) {
        CUresult r = rt_cu_verb_launch(st, ms->fn, w, &q[i].step);
        if (r != CUDA_SUCCESS) { RT_MX_ERR("ERR_CUDA", "MXFP4 kernel launch failed: %d", (int)r); return -1; }
    }
    return 1;
}

static int rt_cuda_mxfp4_try_dispatch(RtState *st, const char *verb, char **toks, int ntoks,
                                      char *payload, size_t psz, char *errcode, char *errbuf, size_t errsz) {
    if (strncmp(verb, "MXFP4_", 6) != 0) return 0;
    (void)psz; if (payload) payload[0] = '\0';
    const bool prepare = ntoks == 3 && strcmp(verb, "MXFP4_PREPARE") == 0;
    const int64_t word = prepare ? 0 : w4a_mx_verb((const uint8_t *)verb, (int64_t)strlen(verb));
    if (word < 0) { RT_MX_ERR("ERR_PARSE", "unknown MXFP4 verb"); return -1; }
    const RtCuVerb v = rt_cu_verb(word);
    if (ntoks != 3 + v.nargs) { RT_MX_ERR("ERR_PARSE", "%s expects %d arguments", verb, (int)v.nargs); return -1; }
    if (!rt_mxfp4_supported(st)) {
        RT_MX_ERR("ERR_UNSUPPORTED", "MXFP4 kernels require a real NVIDIA CUDA device with sm_80 or newer"); return -1;
    }
    if (prepare) return rt_mxfp4_ensure_module(st, errcode, errbuf, errsz) ? 1 : -1;
    if (v.op == 2) return rt_mx_rope_yarn(st, toks + 3, errcode, errbuf, errsz);
    return rt_mx_exec(st, word, toks, errcode, errbuf, errsz);
}
#else
static inline void rt_cuda_mxfp4_shutdown(RtState *st) { (void)st; }
static inline void rt_cuda_mxfp4_prepare_capture(RtState *st) { (void)st; }
static inline int rt_cuda_mxfp4_try_dispatch(RtState *st, const char *verb, char **toks, int ntoks,
                                             char *payload, size_t psz, char *errcode, char *errbuf, size_t errsz) {
    (void)st; (void)toks; (void)ntoks; (void)psz;
    if (strncmp(verb, "MXFP4_", 6) != 0) return 0;
    if (payload) payload[0] = '\0';
    if (errcode) strcpy(errcode, "ERR_NO_CUDA");
    if (errbuf && errsz > 0) snprintf(errbuf, errsz, "MXFP4 kernels require -DALIEN_ML_HAVE_W4A_LEAVES + rt_cuda_mxfp4_leaves.o");
    return -1;
}
#endif

#endif /* ALIEN_ML_RT_CUDA_MXFP4_H */
