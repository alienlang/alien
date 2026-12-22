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
 * Pure-CPU validation, tile_m cache, overlap, IEEE-754 bounds, and launch grid
 * planning live in freestanding Typed Alien-S (ext/ml/kernels/rt_cuda_mxfp4_leaves.aln).
 * ------------------------------------------------------------------------- */

#include "rt_common.h"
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

typedef struct {
    CUmodule mod;
    CUfunction fn_dequant, fn_qkv_rope_kv, fn_sink_prefill, fn_sink_prefill_tc_d64;
    CUfunction fn_sink_decode, fn_sink_reduce, fn_moe_route, fn_moe_route_m1;
    CUfunction fn_moe_gate_up, fn_moe_gate_up_tc, fn_moe_gu_b1, fn_moe_gu_hybrid_m16, fn_moe_gu_hybrid_m32;
    CUfunction fn_moe_down, fn_moe_down_tc, fn_moe_down_b1, fn_moe_down_hybrid_m16, fn_moe_down_hybrid_m32;
    CUfunction fn_slice_last, fn_moe_combine, fn_moe_combine_rmsnorm, fn_add_rmsnorm, fn_step_prep, fn_bf16_gemv;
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
extern int64_t w4a_mx_record_tm(uint8_t *cache, int64_t clen, int64_t p, int64_t tm, int64_t emk);
extern int64_t w4a_mx_lookup_tm(const uint8_t *cache, int64_t clen, int64_t p, int64_t e, int64_t mk);
extern int64_t w4a_mx_overlap_pair(const uint8_t *pair_slots, int64_t plen);
extern int64_t w4a_mx_plan_op(const uint8_t *req, int64_t rlen, const uint8_t *slots, int64_t slen, uint8_t *out, int64_t olen);
extern int64_t w4a_mx_moe_grid(int64_t op, int64_t mt, int64_t E, int64_t N, int64_t K, int64_t tm);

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
    CUresult r = st->cu.cuModuleLoadDataEx(&ms->mod, RT_MXFP4_PTX, 0, NULL, NULL);
    if (r != CUDA_SUCCESS) { free(ms); RT_MX_ERR("ERR_CUDA", "MXFP4 cuModuleLoadData failed: %d", (int)r); return false; }
    struct { const char *name; CUfunction *dst; } fns[] = {
        {"mxfp4_dequant_bf16", &ms->fn_dequant}, {"mxfp4_qkv_rope_kv", &ms->fn_qkv_rope_kv},
        {"mxfp4_sink_attn_prefill", &ms->fn_sink_prefill}, {"mxfp4_sink_attn_prefill_tc_d64", &ms->fn_sink_prefill_tc_d64},
        {"mxfp4_sink_attn_decode", &ms->fn_sink_decode}, {"mxfp4_sink_attn_reduce", &ms->fn_sink_reduce},
        {"mxfp4_moe_route_group", &ms->fn_moe_route}, {"mxfp4_moe_route_m1", &ms->fn_moe_route_m1},
        {"mxfp4_moe_gate_up_swiglu", &ms->fn_moe_gate_up}, {"mxfp4_moe_gate_up_swiglu_tc", &ms->fn_moe_gate_up_tc},
        {"mxfp4_moe_gu_b1", &ms->fn_moe_gu_b1}, {"mxfp4_moe_gu_hybrid_m16", &ms->fn_moe_gu_hybrid_m16},
        {"mxfp4_moe_gu_hybrid_m32", &ms->fn_moe_gu_hybrid_m32}, {"mxfp4_moe_down", &ms->fn_moe_down},
        {"mxfp4_moe_down_tc", &ms->fn_moe_down_tc}, {"mxfp4_moe_down_b1", &ms->fn_moe_down_b1},
        {"mxfp4_moe_down_hybrid_m16", &ms->fn_moe_down_hybrid_m16}, {"mxfp4_moe_down_hybrid_m32", &ms->fn_moe_down_hybrid_m32},
        {"mxfp4_slice_last_bf16", &ms->fn_slice_last}, {"mxfp4_moe_combine_add", &ms->fn_moe_combine},
        {"mxfp4_moe_combine_rmsnorm", &ms->fn_moe_combine_rmsnorm}, {"mxfp4_add_rmsnorm", &ms->fn_add_rmsnorm},
        {"mxfp4_step_prep", &ms->fn_step_prep}, {"mxfp4_bf16_gemv_bias", &ms->fn_bf16_gemv},
    };
    for (size_t i = 0; i < sizeof(fns) / sizeof(fns[0]); ++i) {
        r = st->cu.cuModuleGetFunction(fns[i].dst, ms->mod, fns[i].name);
        if (r != CUDA_SUCCESS) {
            if (st->cu.cuModuleUnload) (void)st->cu.cuModuleUnload(ms->mod);
            free(ms); RT_MX_ERR("ERR_CUDA", "MXFP4 missing kernel %s: %d", fns[i].name, (int)r); return false;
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

static bool rt_mx_parse_slots(RtState *st, char **a, int n, uint32_t opt_mask, RtSlot **out, RtMxSlotDesc *desc) {
    for (int i = 0; i < n; ++i) {
        uint64_t h = 0;
        if (!rt_parse_u64(a[i], &h)) return false;
        if (h == 0) {
            if (((opt_mask >> i) & 1u) == 0u) return false;
            out[i] = NULL;
        } else {
            RtSlot *s = rt_lookup_handle(st, h);
            if (!s || !s->is_cuda) return false;
            out[i] = s;
        }
        desc[i] = rt_mx_pack_slot(out[i]);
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
    int64_t eid = (out->err_id >= 0 && out->err_id < (int64_t)(sizeof(msgs) / sizeof(msgs[0]))) ? out->err_id : 0;
    RT_MX_ERR(eid == 5 ? "ERR_CAPTURE" : "ERR_INVALID_ARG", "%s", msgs[eid]);
    return false;
}

static int rt_mx_launch(RtState *st, CUfunction fn, unsigned gx, unsigned gy, unsigned gz,
                        unsigned bx, void **params, char *errcode, char *errbuf, size_t errsz) {
    if (gx == 0u || gy == 0u || gz == 0u || bx == 0u) { RT_MX_ERR("ERR_INVALID_ARG", "MXFP4 zero launch grid/block"); return -1; }
    CUresult r = st->cu.cuLaunchKernel(fn, gx, gy, gz, bx, 1u, 1u, 0u, st->cu.stream, params, NULL);
    if (r != CUDA_SUCCESS) { RT_MX_ERR("ERR_CUDA", "MXFP4 kernel launch failed: %d", (int)r); return -1; }
    st->cuda_launches++;
    return 1;
}

static int rt_mx_dequant(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *s[3]; RtMxSlotDesc d[3]; RtMxPlanReq req = {.op_id = 1}; RtMxPlanOut po;
    if (!rt_mx_parse_slots(st, a, 3, 0u, s, d) || !rt_mx_parse_ints(a + 3, 2, req.p)) {
        RT_MX_ERR("ERR_INVALID_ARG", "MXFP4_DEQUANT_BF16 expects blocks scales out N(>=1) K(>=32, %%32==0)"); return -1;
    }
    if (!rt_mx_pl(&req, d, 3, &po, errcode, errbuf, errsz) || !rt_mxfp4_ensure_module(st, errcode, errbuf, errsz)) return -1;
    RtMxfp4State *ms = (RtMxfp4State *)st->mxfp4_state;
    unsigned long long tb = (unsigned long long)po.aux0;
    void *params[] = {&s[0]->dev_ptr, &s[1]->dev_ptr, &s[2]->dev_ptr, &tb};
    return rt_mx_launch(st, ms->fn_dequant, (unsigned)po.gx, 1u, 1u, 256u, params, errcode, errbuf, errsz);
}

static int rt_mx_rope_yarn(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *s[2]; RtMxSlotDesc d[2]; RtMxPlanReq req = {.op_id = 2, .is_cap = st->cu.is_capturing ? 1 : 0}; RtMxPlanOut po;
    int om = 0; double th = 0, fa = 0, bf = 0, bs = 0;
    if (!rt_mx_parse_slots(st, a, 2, 0u, s, d) || !rt_mx_parse_ints(a + 2, 2, req.p) ||
        !rt_mx_parse_f64(a[4], &th) || !rt_mx_parse_f64(a[5], &fa) ||
        !rt_mx_parse_f64(a[6], &bf) || !rt_mx_parse_f64(a[7], &bs) || !rt_parse_int(a[8], &om)) {
        RT_MX_ERR("ERR_INVALID_ARG", "MXFP4_ROPE_YARN bad arguments"); return -1;
    }
    req.p[2] = om; req.f[0] = rt_mx_f64_bits(th); req.f[1] = rt_mx_f64_bits(fa);
    req.f[2] = rt_mx_f64_bits(bf); req.f[3] = rt_mx_f64_bits(bs);
    if (!rt_mx_pl(&req, d, 2, &po, errcode, errbuf, errsz)) return -1;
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
    CUresult r1 = rt_cu_htod(st, s[0]->dev_ptr, hc, nbytes);
    CUresult r2 = (r1 == CUDA_SUCCESS) ? rt_cu_htod(st, s[1]->dev_ptr, hs, nbytes) : r1;
    free(hc); free(hs); free(inv);
    if (r2 != CUDA_SUCCESS) { RT_MX_ERR("ERR_CUDA", "MXFP4_ROPE_YARN HtoD failed: %d", (int)r2); return -1; }
    return 1;
}

static int rt_mx_qkv_rope_kv(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *s[7]; RtMxSlotDesc d[7]; RtMxPlanReq req = {.op_id = 3}; RtMxPlanOut po;
    if (!rt_mx_parse_slots(st, a, 7, 1u << 3, s, d) || !rt_mx_parse_ints(a + 7, 7, req.p)) {
        RT_MX_ERR("ERR_INVALID_ARG", "MXFP4_QKV_ROPE_KV bad arguments"); return -1;
    }
    if (!rt_mx_pl(&req, d, 7, &po, errcode, errbuf, errsz) || !rt_mxfp4_ensure_module(st, errcode, errbuf, errsz)) return -1;
    RtMxfp4State *ms = (RtMxfp4State *)st->mxfp4_state;
    CUdeviceptr ppos = s[3] ? s[3]->dev_ptr : 0;
    uint32_t u[8] = { (uint32_t)req.p[0], (uint32_t)req.p[1], (uint32_t)req.p[2], (uint32_t)po.aux0,
                      (uint32_t)req.p[3], (uint32_t)req.p[4], (uint32_t)req.p[5], (uint32_t)req.p[6] };
    void *params[] = {&s[0]->dev_ptr, &s[1]->dev_ptr, &s[2]->dev_ptr, &ppos, &s[4]->dev_ptr, &s[5]->dev_ptr, &s[6]->dev_ptr,
                      &u[0], &u[1], &u[2], &u[3], &u[4], &u[5], &u[6], &u[7]};
    return rt_mx_launch(st, ms->fn_qkv_rope_kv, (unsigned)po.gx, (unsigned)po.gy, 1u, 64u, params, errcode, errbuf, errsz);
}

static int rt_mx_sink_prefill(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *s[5]; RtMxSlotDesc d[5]; RtMxPlanReq req = {.op_id = 4}; RtMxPlanOut po;
    if (!rt_mx_parse_slots(st, a, 5, 0u, s, d) || !rt_mx_parse_ints(a + 5, 8, req.p)) {
        RT_MX_ERR("ERR_INVALID_ARG", "MXFP4_SINK_ATTN_PREFILL bad arguments"); return -1;
    }
    if (!rt_mx_pl(&req, d, 5, &po, errcode, errbuf, errsz) || !rt_mxfp4_ensure_module(st, errcode, errbuf, errsz)) return -1;
    RtMxfp4State *ms = (RtMxfp4State *)st->mxfp4_state;
    uint32_t u[8]; for (int i = 0; i < 8; ++i) u[i] = (uint32_t)req.p[i];
    if (po.fn_sel == 1) {
        void *tp[] = {&s[0]->dev_ptr, &s[1]->dev_ptr, &s[2]->dev_ptr, &s[3]->dev_ptr, &s[4]->dev_ptr,
                      &u[0], &u[1], &u[2], &u[3], &u[4], &u[5], &u[7]};
        return rt_mx_launch(st, ms->fn_sink_prefill_tc_d64, (unsigned)po.gx, (unsigned)po.gy, (unsigned)po.gz,
                            (unsigned)po.bx, tp, errcode, errbuf, errsz);
    }
    void *params[] = {&s[0]->dev_ptr, &s[1]->dev_ptr, &s[2]->dev_ptr, &s[3]->dev_ptr, &s[4]->dev_ptr,
                      &u[0], &u[1], &u[2], &u[3], &u[4], &u[5], &u[6], &u[7]};
    return rt_mx_launch(st, ms->fn_sink_prefill, (unsigned)po.gx, (unsigned)po.gy, (unsigned)po.gz,
                        (unsigned)po.bx, params, errcode, errbuf, errsz);
}

static int rt_mx_sink_decode(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *s[8]; RtMxSlotDesc d[8]; RtMxPlanReq req = {.op_id = 5}; RtMxPlanOut po;
    if (!rt_mx_parse_slots(st, a, 8, (1u << 6) | (1u << 7), s, d) || !rt_mx_parse_ints(a + 8, 7, req.p)) {
        RT_MX_ERR("ERR_INVALID_ARG", "MXFP4_SINK_ATTN_DECODE bad arguments"); return -1;
    }
    if (!rt_mx_pl(&req, d, 8, &po, errcode, errbuf, errsz) || !rt_mxfp4_ensure_module(st, errcode, errbuf, errsz)) return -1;
    RtMxfp4State *ms = (RtMxfp4State *)st->mxfp4_state;
    CUdeviceptr pso = s[6] ? s[6]->dev_ptr : 0, psml = s[7] ? s[7]->dev_ptr : 0;
    uint32_t u[7]; for (int i = 0; i < 7; ++i) u[i] = (uint32_t)req.p[i];
    void *p1[] = {&s[0]->dev_ptr, &s[1]->dev_ptr, &s[2]->dev_ptr, &s[3]->dev_ptr, &s[4]->dev_ptr, &s[5]->dev_ptr,
                  &pso, &psml, &u[0], &u[1], &u[2], &u[3], &u[4], &u[5], &u[6]};
    if (rt_mx_launch(st, ms->fn_sink_decode, (unsigned)po.gx, (unsigned)po.gy, (unsigned)po.gz,
                     (unsigned)po.bx, p1, errcode, errbuf, errsz) < 0) return -1;
    if (po.aux0) {
        void *p2[] = {&pso, &psml, &s[3]->dev_ptr, &s[5]->dev_ptr, &u[0], &u[2], &u[4], &u[6]};
        return rt_mx_launch(st, ms->fn_sink_reduce, u[2], u[0], 1u, 32u, p2, errcode, errbuf, errsz);
    }
    return 1;
}

static int rt_mx_moe_route(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *s[10]; RtMxSlotDesc d[10]; RtMxPlanReq req = {.op_id = 6}; RtMxPlanOut po;
    if (!rt_mx_parse_slots(st, a, 10, 0u, s, d) || !rt_mx_parse_ints(a + 10, 4, req.p)) {
        RT_MX_ERR("ERR_INVALID_ARG", "MXFP4_MOE_ROUTE_GROUP bad arguments"); return -1;
    }
    if (!rt_mx_pl(&req, d, 10, &po, errcode, errbuf, errsz) || !rt_mxfp4_ensure_module(st, errcode, errbuf, errsz)) return -1;
    RtMxfp4State *ms = (RtMxfp4State *)st->mxfp4_state;
    uint32_t u[5] = { (uint32_t)req.p[0], (uint32_t)req.p[1], (uint32_t)req.p[2], (uint32_t)req.p[3], (uint32_t)po.aux0 };
    void *params[] = {&s[0]->dev_ptr, &s[1]->dev_ptr, &s[2]->dev_ptr, &s[3]->dev_ptr, &s[4]->dev_ptr,
                      &s[5]->dev_ptr, &s[6]->dev_ptr, &s[7]->dev_ptr, &s[8]->dev_ptr, &s[9]->dev_ptr,
                      &u[0], &u[1], &u[2], &u[3], &u[4]};
    int64_t emk = (req.p[1] << 32) | (po.aux1 & 0xffffffffLL);
    (void)w4a_mx_record_tm((uint8_t *)&ms->tm, (int64_t)sizeof(ms->tm), (int64_t)(uint64_t)s[8]->dev_ptr, req.p[3], emk);
    return rt_mx_launch(st, po.fn_sel ? ms->fn_moe_route_m1 : ms->fn_moe_route, 1u, 1u, 1u, (unsigned)po.bx,
                        params, errcode, errbuf, errsz);
}

static int rt_mx_moe_gate_up(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *s[11]; RtMxSlotDesc d[11]; RtMxPlanReq req = {.op_id = 7}; RtMxPlanOut po;
    double al = 0, li = 0;
    if (!rt_mx_parse_slots(st, a, 11, 0u, s, d) || !rt_mx_parse_ints(a + 11, 4, req.p) ||
        !rt_mx_parse_f64(a[15], &al) || !rt_mx_parse_f64(a[16], &li)) {
        RT_MX_ERR("ERR_INVALID_ARG", "MXFP4_MOE_GATE_UP_SWIGLU bad arguments"); return -1;
    }
    req.f[0] = rt_mx_f64_bits(al); req.f[1] = rt_mx_f64_bits(li);
    if (!rt_mx_pl(&req, d, 11, &po, errcode, errbuf, errsz) || !rt_mxfp4_ensure_module(st, errcode, errbuf, errsz)) return -1;
    RtMxfp4State *ms = (RtMxfp4State *)st->mxfp4_state;
    int64_t tm = w4a_mx_lookup_tm((const uint8_t *)&ms->tm, (int64_t)sizeof(ms->tm), (int64_t)(uint64_t)s[8]->dev_ptr, req.p[1], req.p[0]);
    int64_t pk = w4a_mx_moe_grid(7, req.p[0], req.p[1], req.p[2], req.p[3], tm);
    if (pk < 0) { RT_MX_ERR("ERR_INVALID_ARG", "MXFP4_MOE_GATE_UP_SWIGLU requires matching MXFP4_MOE_ROUTE_GROUP on task_cnt"); return -1; }
    uint32_t u[5] = { (uint32_t)req.p[1], (uint32_t)req.p[2], (uint32_t)req.p[3], (uint32_t)req.p[0], (uint32_t)po.aux0 };
    float fAl = (float)al, fLi = (float)li;
    void *params[] = {&s[0]->dev_ptr, &s[1]->dev_ptr, &s[2]->dev_ptr, &s[3]->dev_ptr, &s[4]->dev_ptr, &s[5]->dev_ptr,
                      &s[6]->dev_ptr, &s[7]->dev_ptr, &s[8]->dev_ptr, &s[9]->dev_ptr, &s[10]->dev_ptr,
                      &u[0], &u[1], &u[2], &u[3], &u[4], &fAl, &fLi};
    CUfunction fns[3] = { ms->fn_moe_gu_b1, ms->fn_moe_gu_hybrid_m16, ms->fn_moe_gu_hybrid_m32 };
    int fs = (int)((pk >> 48) & 3);
    return rt_mx_launch(st, fns[fs], (unsigned)(pk & 0xffffffffLL), (unsigned)((pk >> 32) & 0xffff),
                        1u, fs == 0 ? 128u : 256u, params, errcode, errbuf, errsz);
}

static int rt_mx_moe_down(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *s[11]; RtMxSlotDesc d[11]; RtMxPlanReq req = {.op_id = 8}; RtMxPlanOut po;
    if (!rt_mx_parse_slots(st, a, 11, 0u, s, d) || !rt_mx_parse_ints(a + 11, 4, req.p)) {
        RT_MX_ERR("ERR_INVALID_ARG", "MXFP4_MOE_DOWN bad arguments"); return -1;
    }
    if (!rt_mx_pl(&req, d, 11, &po, errcode, errbuf, errsz) || !rt_mxfp4_ensure_module(st, errcode, errbuf, errsz)) return -1;
    RtMxfp4State *ms = (RtMxfp4State *)st->mxfp4_state;
    int64_t tm = w4a_mx_lookup_tm((const uint8_t *)&ms->tm, (int64_t)sizeof(ms->tm), (int64_t)(uint64_t)s[8]->dev_ptr, req.p[1], req.p[0]);
    int64_t pk = w4a_mx_moe_grid(8, req.p[0], req.p[1], req.p[2], req.p[3], tm);
    if (pk < 0) { RT_MX_ERR("ERR_INVALID_ARG", "MXFP4_MOE_DOWN requires matching MXFP4_MOE_ROUTE_GROUP on task_cnt"); return -1; }
    uint32_t u[4] = { (uint32_t)req.p[1], (uint32_t)req.p[2], (uint32_t)req.p[3], (uint32_t)req.p[0] };
    void *params[] = {&s[0]->dev_ptr, &s[1]->dev_ptr, &s[2]->dev_ptr, &s[3]->dev_ptr, &s[4]->dev_ptr, &s[5]->dev_ptr,
                      &s[6]->dev_ptr, &s[7]->dev_ptr, &s[8]->dev_ptr, &s[9]->dev_ptr, &s[10]->dev_ptr,
                      &u[0], &u[1], &u[2], &u[3]};
    CUfunction fns[3] = { ms->fn_moe_down_b1, ms->fn_moe_down_hybrid_m16, ms->fn_moe_down_hybrid_m32 };
    int fs = (int)((pk >> 48) & 3);
    return rt_mx_launch(st, fns[fs], (unsigned)(pk & 0xffffffffLL), (unsigned)((pk >> 32) & 0xffff),
                        1u, fs == 0 ? 128u : 256u, params, errcode, errbuf, errsz);
}

static int rt_mx_add_rmsnorm(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *s[4]; RtMxSlotDesc d[4]; RtMxPlanReq req = {.op_id = 11}; RtMxPlanOut po;
    double eps = 0;
    if (!rt_mx_parse_slots(st, a, 4, 1u << 1, s, d) || !rt_mx_parse_ints(a + 4, 2, req.p) || !rt_mx_parse_f64(a[6], &eps)) {
        RT_MX_ERR("ERR_INVALID_ARG", "MXFP4_ADD_RMSNORM bad arguments"); return -1;
    }
    req.f[0] = rt_mx_f64_bits(eps);
    if (!rt_mx_pl(&req, d, 4, &po, errcode, errbuf, errsz) || !rt_mxfp4_ensure_module(st, errcode, errbuf, errsz)) return -1;
    RtMxfp4State *ms = (RtMxfp4State *)st->mxfp4_state;
    CUdeviceptr pd = s[1] ? s[1]->dev_ptr : 0;
    uint32_t uM = (uint32_t)req.p[0], uD = (uint32_t)req.p[1]; float fEps = (float)eps;
    void *params[] = {&s[0]->dev_ptr, &pd, &s[2]->dev_ptr, &s[3]->dev_ptr, &uM, &uD, &fEps};
    return rt_mx_launch(st, ms->fn_add_rmsnorm, (unsigned)po.gx, 1u, 1u, 256u, params, errcode, errbuf, errsz);
}

static int rt_mx_simple_op(RtState *st, int op_id, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *s[4] = {0}; RtMxSlotDesc d[4]; RtMxPlanReq req = {.op_id = op_id}; RtMxPlanOut po;
    double eps = 0;
    int ns = (op_id == 10 || op_id == 13) ? 4 : 2;
    int ni = (op_id == 12) ? 1 : 3;
    uint32_t om = (op_id == 13) ? (1u << 2) : 0u;
    if (!rt_mx_parse_slots(st, a, ns, om, s, d) || !rt_mx_parse_ints(a + ns, ni, req.p) ||
        (op_id == 10 && !rt_mx_parse_f64(a[7], &eps))) {
        RT_MX_ERR("ERR_INVALID_ARG", "MXFP4 bad arguments"); return -1;
    }
    if (op_id == 10) req.f[0] = rt_mx_f64_bits(eps);
    if (!rt_mx_pl(&req, d, ns, &po, errcode, errbuf, errsz) || !rt_mxfp4_ensure_module(st, errcode, errbuf, errsz)) return -1;
    RtMxfp4State *ms = (RtMxfp4State *)st->mxfp4_state;
    uint32_t u0 = (uint32_t)req.p[0], u1 = (uint32_t)req.p[1], u2 = (uint32_t)req.p[2];
    if (op_id == 9) {
        void *p[] = {&s[0]->dev_ptr, &s[1]->dev_ptr, &u0, &u1, &u2};
        return rt_mx_launch(st, ms->fn_moe_combine, (unsigned)po.gx, 1u, 1u, 256u, p, errcode, errbuf, errsz);
    }
    if (op_id == 10) {
        float fEps = (float)eps;
        void *p[] = {&s[0]->dev_ptr, &s[1]->dev_ptr, &s[2]->dev_ptr, &s[3]->dev_ptr, &u0, &u1, &u2, &fEps};
        return rt_mx_launch(st, ms->fn_moe_combine_rmsnorm, (unsigned)po.gx, 1u, 1u, 256u, p, errcode, errbuf, errsz);
    }
    if (op_id == 12) {
        void *p[] = {&s[0]->dev_ptr, &s[1]->dev_ptr, &u0};
        return rt_mx_launch(st, ms->fn_step_prep, (unsigned)po.gx, 1u, 1u, 64u, p, errcode, errbuf, errsz);
    }
    if (op_id == 13) {
        CUdeviceptr pb = s[2] ? s[2]->dev_ptr : 0;
        void *p[] = {&s[0]->dev_ptr, &s[1]->dev_ptr, &pb, &s[3]->dev_ptr, &u0, &u1, &u2};
        return rt_mx_launch(st, ms->fn_bf16_gemv, (unsigned)po.gx, 1u, 1u, 128u, p, errcode, errbuf, errsz);
    }
    void *p[] = {&s[0]->dev_ptr, &s[1]->dev_ptr, &u0, &u1, &u2};
    return rt_mx_launch(st, ms->fn_slice_last, (unsigned)po.gx, 1u, 1u, 256u, p, errcode, errbuf, errsz);
}

static int rt_cuda_mxfp4_try_dispatch(RtState *st, const char *verb, char **toks, int ntoks,
                                      char *payload, size_t psz, char *errcode, char *errbuf, size_t errsz) {
    if (strncmp(verb, "MXFP4_", 6) != 0) return 0;
    (void)psz; if (payload) payload[0] = '\0';
    static const struct { const char *name; int nargs; } verbs[] = {
        {"MXFP4_PREPARE", 0}, {"MXFP4_DEQUANT_BF16", 5}, {"MXFP4_ROPE_YARN", 9},
        {"MXFP4_QKV_ROPE_KV", 14}, {"MXFP4_SINK_ATTN_PREFILL", 13}, {"MXFP4_SINK_ATTN_DECODE", 15},
        {"MXFP4_MOE_ROUTE_GROUP", 14}, {"MXFP4_MOE_GATE_UP_SWIGLU", 17}, {"MXFP4_MOE_DOWN", 15},
        {"MXFP4_MOE_COMBINE_ADD", 5}, {"MXFP4_MOE_COMBINE_RMSNORM", 8}, {"MXFP4_ADD_RMSNORM", 7},
        {"MXFP4_STEP_PREP", 3}, {"MXFP4_BF16_GEMV_BIAS", 7}, {"MXFP4_SLICE_LAST", 5},
    };
    int vi = -1;
    for (int i = 0; i < (int)(sizeof(verbs) / sizeof(verbs[0])); ++i)
        if (strcmp(verb, verbs[i].name) == 0) { vi = i; break; }
    if (vi < 0) { RT_MX_ERR("ERR_PARSE", "unknown MXFP4 verb"); return -1; }
    if (ntoks != 3 + verbs[vi].nargs) { RT_MX_ERR("ERR_PARSE", "%s expects %d arguments", verb, verbs[vi].nargs); return -1; }
    if (!rt_mxfp4_supported(st)) {
        RT_MX_ERR("ERR_UNSUPPORTED", "MXFP4 kernels require a real NVIDIA CUDA device with sm_80 or newer"); return -1;
    }
    char **a = toks + 3;
    switch (vi) {
        case 0: return rt_mxfp4_ensure_module(st, errcode, errbuf, errsz) ? 1 : -1;
        case 1: return rt_mx_dequant(st, a, errcode, errbuf, errsz);
        case 2: return rt_mx_rope_yarn(st, a, errcode, errbuf, errsz);
        case 3: return rt_mx_qkv_rope_kv(st, a, errcode, errbuf, errsz);
        case 4: return rt_mx_sink_prefill(st, a, errcode, errbuf, errsz);
        case 5: return rt_mx_sink_decode(st, a, errcode, errbuf, errsz);
        case 6: return rt_mx_moe_route(st, a, errcode, errbuf, errsz);
        case 7: return rt_mx_moe_gate_up(st, a, errcode, errbuf, errsz);
        case 8: return rt_mx_moe_down(st, a, errcode, errbuf, errsz);
        case 11: return rt_mx_add_rmsnorm(st, a, errcode, errbuf, errsz);
        default: return rt_mx_simple_op(st, vi, a, errcode, errbuf, errsz);
    }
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
