#ifndef ALIEN_ML_RT_CUDA_LLAMA3_H
#define ALIEN_ML_RT_CUDA_LLAMA3_H

/* Llama-3 serving kernels (Wave 3 B1, sm_80+, stream-ordered & CUDA-Graph capturable).
 * Pure-CPU split-K/Stream-K heuristics, slot/shape/alias validation, and launch planning
 * live in freestanding Typed Alien-S leaves: ext/ml/kernels/rt_llama3_leaves.aln. */

#include <float.h>
#include <stddef.h>
#include "rt_common.h"

#if defined(ALIEN_ML_HAVE_GENERATED_PTX) && !defined(ALIEN_ML_HAVE_W4B_LEAVES)
#error "ext/ml/rt_cuda_llama3.h requires -DALIEN_ML_HAVE_W4B_LEAVES + rt_llama3_leaves.o on PTX builds"
#endif
#ifndef ALIEN_ML_HAVE_C8D2A_LEAVES
#error "rt_cuda_llama3.h requires -DALIEN_ML_HAVE_C8D2A_LEAVES + rt_c8d2a_llama_rl_leaves.o"
#endif

#ifdef ALIEN_ML_HAVE_GENERATED_PTX
#include "rt_cuda_llama3_ptx.h"
#endif

enum {
    RT_L3_FN_GEMV_M1 = 0,
    RT_L3_FN_GEMM_M16,
    RT_L3_FN_GEMM_M32,
    RT_L3_FN_GEMM_M64,
    RT_L3_FN_GEMM_M64_FAST,
    RT_L3_FN_GEMM_SK_M64_FAST,
    RT_L3_FN_DEQUANT,
    RT_L3_FN_STEP,
    RT_L3_FN_RANDN,
    RT_L3_FN_ADD_RMSNORM_BF16,
    RT_L3_FN_ROPE_KV_BF16,
    RT_L3_FN_ROPE_KV_INT8,
    RT_L3_FN_ROPE_KV_FP8,
    RT_L3_FN_SWIGLU_BF16,
    RT_L3_NFN
};
#define RT_L3_CTA_ROWS 128u
#define RT_L3_MAX_M 64u
#define RT_L3_MAX_STEP_B 1024u
#define RT_L3_MAX_SPLITS 65535u

#define RT_L3_ERR(code, ...) do { \
        if (errcode) snprintf(errcode, 64, "%s", code); \
        if (errbuf && errsz > 0) snprintf(errbuf, errsz, __VA_ARGS__); \
    } while (0)

#ifdef ALIEN_ML_HAVE_W4B_LEAVES
typedef struct {
    uint32_t present, dtype;
    int64_t numel;
    uint64_t dev_ptr, nbytes, slot_ptr;
} W4bL3Slot;

typedef struct {
    uint32_t op, sms;
    int64_t p[5];
    uint32_t flags, pad0;
    uint64_t rsv;
    W4bL3Slot slots[12];
} W4bL3Req;

typedef struct {
    uint32_t path, fn_id, gx, gy, bx, aux0, aux1, aux2;
    uint64_t ws_need, ctas, n_out, pad;
} W4bL3Plan;

_Static_assert(DT_F32 == 0 && DT_I32 == 2 && DT_U32 == 3 && DT_F16 == 7 && DT_BF16 == 8 && DT_U8 == 9,
               "W4bL3 RtDtype enum pin");
_Static_assert(sizeof(W4bL3Slot) == 40 && offsetof(W4bL3Slot, dtype) == 4 && offsetof(W4bL3Slot, numel) == 8 &&
               offsetof(W4bL3Slot, dev_ptr) == 16 && offsetof(W4bL3Slot, nbytes) == 24 &&
               offsetof(W4bL3Slot, slot_ptr) == 32, "W4bL3Slot layout pin");
_Static_assert(sizeof(W4bL3Req) == 544 && offsetof(W4bL3Req, sms) == 4 && offsetof(W4bL3Req, p) == 8 &&
               offsetof(W4bL3Req, flags) == 48 && offsetof(W4bL3Req, slots) == 64, "W4bL3Req layout pin");
_Static_assert(sizeof(W4bL3Plan) == 64 && offsetof(W4bL3Plan, fn_id) == 4 && offsetof(W4bL3Plan, gx) == 8 &&
               offsetof(W4bL3Plan, gy) == 12 && offsetof(W4bL3Plan, bx) == 16 && offsetof(W4bL3Plan, aux0) == 20 &&
               offsetof(W4bL3Plan, aux1) == 24 && offsetof(W4bL3Plan, aux2) == 28 &&
               offsetof(W4bL3Plan, ws_need) == 32 && offsetof(W4bL3Plan, ctas) == 40 &&
               offsetof(W4bL3Plan, n_out) == 48 && offsetof(W4bL3Plan, pad) == 56, "W4bL3Plan layout pin");

extern int64_t w4b_l3_default_splits(int64_t m, int64_t n, int64_t k, int64_t sms);
extern int64_t w4b_l3_plan_op(const uint8_t *req, int64_t rlen, uint8_t *out, int64_t olen);

static inline void rt_l3_pack_slot(W4bL3Slot *d, const RtSlot *s) {
    if (s) {
        *d = (W4bL3Slot){ 1u, (uint32_t)s->dtype, s->numel, (uint64_t)s->dev_ptr, (uint64_t)s->nbytes,
                          (uint64_t)(uintptr_t)s };
    } else {
        memset(d, 0, sizeof(*d));
    }
}
#endif /* ALIEN_ML_HAVE_W4B_LEAVES */

typedef struct {
    uint8_t op, nargs, nslots, nints, defer_stale, pflags;
    uint16_t opt_mask;
    uint8_t slot_idx[12], int_idx[5], pad[7];
} C8d2aL3Meta;

_Static_assert(sizeof(C8d2aL3Meta) == 32 && offsetof(C8d2aL3Meta, opt_mask) == 6 &&
               offsetof(C8d2aL3Meta, slot_idx) == 8 && offsetof(C8d2aL3Meta, int_idx) == 20, "C8d2aL3Meta layout pin");

extern int64_t c8d2a_sm_ge80(int64_t is_cuda, int64_t loaded, int64_t is_mock, const uint8_t *sm, int64_t slen);
extern int64_t c8d2a_l3_overlap(uint64_t a_ptr, uint64_t a_nb, uint64_t b_ptr, uint64_t b_nb);
extern int64_t c8d2a_l3_verb_info(const uint8_t *verb, int64_t vlen, int64_t ntoks, uint8_t *out, int64_t olen);
extern int64_t c8d2a_l3_rope_validate(int64_t llama3_scale, uint64_t theta_b, uint64_t fac_b, uint64_t low_b,
                                      uint64_t high_b, int64_t orig);
extern int64_t c8d2a_rope_scale_inv_f64(int64_t half, uint8_t *inv, int64_t inv_len, uint64_t fac_b, uint64_t low_b,
                                        uint64_t high_b, uint64_t orig_b, int64_t mode);
extern int64_t c8d2a_l3_check_floats(int64_t op, uint64_t f0_b, uint64_t f1_b, uint8_t *out, int64_t olen);

static inline uint64_t rt_l3_f64_bits(double v) {
    uint64_t b = 0;
    memcpy(&b, &v, 8u);
    return b;
}

/* Shared host RoPE cos/sin table builder used by L3_ROPE_TABLE[_LLAMA3] and SV_ROPE_TABLE. */
RT_MAYBE_UNUSED static bool rt_l3_build_rope_host(size_t P, size_t half, double theta, bool scale, double factor,
                                                  double low_freq, double high_freq, double orig, int64_t mode,
                                                  float **hc_out, float **hs_out) {
    if (!half || half > SIZE_MAX / sizeof(double) || P > SIZE_MAX / sizeof(float) / half)
        return false;
    size_t n = P * half;
    float *hc = (float *)malloc(n * sizeof(float)), *hs = (float *)malloc(n * sizeof(float));
    double *inv = (double *)malloc(half * sizeof(double));
    if (!hc || !hs || !inv) {
        free(hc);
        free(hs);
        free(inv);
        return false;
    }
    for (size_t j = 0; j < half; ++j)
        inv[j] = pow(theta, -(double)(2u * j) / (double)(2u * half));
    if (scale)
        (void)c8d2a_rope_scale_inv_f64((int64_t)half, (uint8_t *)inv, (int64_t)(half * sizeof(double)),
                                       rt_l3_f64_bits(factor), rt_l3_f64_bits(low_freq),
                                       rt_l3_f64_bits(high_freq), rt_l3_f64_bits(orig), mode);
    for (size_t p = 0; p < P; ++p)
        for (size_t j = 0; j < half; ++j) {
            double ang = (double)p * inv[j];
            hc[p * half + j] = (float)cos(ang);
            hs[p * half + j] = (float)sin(ang);
        }
    free(inv);
    *hc_out = hc;
    *hs_out = hs;
    return true;
}

static bool rt_l3_supported(const RtState *st) {
    return c8d2a_sm_ge80(st->is_cuda, st->cu.loaded, st->cu.is_mock, (const uint8_t *)st->sm_arch,
                         strnlen(st->sm_arch, sizeof(st->sm_arch))) != 0;
}

static bool rt_l3_ensure_module(RtState *st, char *errcode, char *errbuf, size_t errsz) {
    if (st->cu.l3_mod) return true;
    if (st->cu.is_capturing) { RT_L3_ERR("ERR_CAPTURE", "run L3_PREPARE before CUDA Graph capture"); return false; }
#ifndef ALIEN_ML_HAVE_GENERATED_PTX
    RT_L3_ERR("ERR_NO_CUDA", "llama3 built without generated PTX overlay");
    return false;
#else
    CUmodule mod = NULL;
    CUresult r = st->cu.cuModuleLoadDataEx(&mod, RT_L3_PTX, 0, NULL, NULL);
    if (r != CUDA_SUCCESS) { RT_L3_ERR("ERR_CUDA", "cuModuleLoadDataEx(llama3) failed: %d", r); return false; }
    static const char *const names[RT_L3_NFN] = {
        "l3_w4_gemv_m1", "l3_w4_gemm_m16", "l3_w4_gemm_m32", "l3_w4_gemm_m64",
        "l3_w4_gemm_m64_fast", "l3_w4_gemm_sk_m64_fast", "l3_w4_dequant", "l3_step_prep", "l3_randn",
        "l3_add_rmsnorm_bf16", "l3_rope_kv_write_bf16", "l3_rope_kv_write_int8",
        "l3_rope_kv_write_fp8", "l3_swiglu_fused_bf16"
    };
    CUfunction fn[RT_L3_NFN];
    for (int i = 0; i < RT_L3_NFN; ++i) {
        if (st->cu.cuModuleGetFunction(&fn[i], mod, names[i]) != CUDA_SUCCESS) {
            st->cu.cuModuleUnload(mod);
            RT_L3_ERR("ERR_CUDA", "cuModuleGetFunction(%s) failed", names[i]);
            return false;
        }
    }
    typedef CUresult (*RtL3SetAttrFn)(CUfunction, int, int);
    RtL3SetAttrFn set_attr = NULL;
    if (st->cu.dl_handle) { void *sym = dlsym(st->cu.dl_handle, "cuFuncSetAttribute"); memcpy(&set_attr, &sym, sizeof(set_attr)); }
    if (set_attr) {
        (void)set_attr(fn[RT_L3_FN_GEMM_M64_FAST], 9, 100);
        (void)set_attr(fn[RT_L3_FN_GEMM_SK_M64_FAST], 9, 100);
    }
    memcpy(st->cu.l3_fn, fn, sizeof(fn));
    st->cu.l3_mod = mod;
    return true;
#endif
}

/* Shared helpers also called by sibling headers (q3_bf16_dispatch.h, rt_cuda_awq_gptq.h, rt_cuda_vlm.h, etc.). */
static bool rt_l3_slot(RtState *st, const char *tok, bool optional, RtSlot **out) {
    uint64_t h = 0;
    *out = NULL;
    if (!rt_parse_u64(tok, &h)) return false;
    if (h == 0) return optional;
    RtSlot *s = rt_lookup_handle(st, h);
    if (!s || !s->is_cuda || !s->dev_ptr) return false;
    *out = s;
    return true;
}

static bool rt_l3_fits(const RtSlot *s, RtDtype dt, uint64_t numel) {
    return s && s->dtype == dt && (uint64_t)s->numel >= numel;
}

static bool rt_l3_overlap(const RtSlot *a, const RtSlot *b) {
    if (!a || !b) return false;
    return c8d2a_l3_overlap(a->dev_ptr, a->nbytes, b->dev_ptr, b->nbytes) != 0;
}

static uint32_t rt_l3_default_splits(RtState *st, uint32_t M, uint32_t N, uint32_t K) {
#ifdef ALIEN_ML_HAVE_W4B_LEAVES
    return (uint32_t)w4b_l3_default_splits((int64_t)M, (int64_t)N, (int64_t)K, (int64_t)rt_pa_query_sms(st));
#else
    (void)st; (void)M; (void)N; (void)K;
    return 0u;
#endif
}

RT_MAYBE_UNUSED static bool rt_l3_sem_zero(RtState *st, CUdeviceptr p, size_t ctas) {
    return st->cu.cuMemsetD32Async &&
           st->cu.cuMemsetD32Async(p, 0u, ctas, st->cu.stream) == CUDA_SUCCESS;
}

RT_MAYBE_UNUSED static int rt_l3_launch(RtState *st, int fn, unsigned gx, unsigned gy, unsigned bx, void **params,
                                        char *errcode, char *errbuf, size_t errsz) {
    CUresult r = st->cu.cuLaunchKernel(st->cu.l3_fn[fn], gx, gy, 1u, bx, 1u, 1u, 0u, st->cu.stream, params, NULL);
    if (r != CUDA_SUCCESS) { RT_L3_ERR("ERR_CUDA", "llama3 kernel %d launch failed: %d", fn, r); return -1; }
    st->cuda_launches++;
    return 1;
}

static int rt_l3_w4_linear_ptr(RtState *st, CUdeviceptr x, CUdeviceptr packed, CUdeviceptr scales,
                               CUdeviceptr residual, CUdeviceptr out, CUdeviceptr ws, CUdeviceptr sem,
                               uint32_t m, uint32_t n, uint32_t k, uint32_t splits,
                               char *errcode, char *errbuf, size_t errsz) {
#ifndef ALIEN_ML_HAVE_W4B_LEAVES
    (void)st; (void)x; (void)packed; (void)scales; (void)residual; (void)out; (void)ws; (void)sem;
    (void)m; (void)n; (void)k; (void)splits;
    RT_L3_ERR("ERR_NO_CUDA", "llama3 requires -DALIEN_ML_HAVE_W4B_LEAVES");
    return -1;
#else
    W4bL3Req req = {0};
    W4bL3Plan pl = {0};
    req.op = 14u; req.p[0] = m; req.p[1] = n; req.p[2] = k; req.p[3] = splits;
    req.flags = (ws ? 2u : 0u) | (sem ? 4u : 0u);
    if (w4b_l3_plan_op((const uint8_t *)&req, (int64_t)sizeof(req), (uint8_t *)&pl, (int64_t)sizeof(pl)) < 0) {
        RT_L3_ERR("ERR_INVALID_ARG", "L3 W4 linear: bad shape or split (M %u N %u K %u splits %u)", m, n, k, splits);
        return -1;
    }
    if (!st->cu.l3_mod && !rt_l3_ensure_module(st, errcode, errbuf, errsz)) return -1;
    uint32_t of = 0u;
    if (pl.path == 0u) {
        void *params[] = {&x, &packed, &scales, &residual, &out, &n, &k, &of};
        return rt_l3_launch(st, (int)pl.fn_id, pl.gx, pl.gy, pl.bx, params, errcode, errbuf, errsz);
    }
    CUdeviceptr pw = splits > 1u ? ws : 0, pm = splits > 1u ? sem : 0;
    void *params[] = {&x, &packed, &scales, &residual, &out, &pw, &pm, &m, &n, &k, &of, &splits};
    return rt_l3_launch(st, (int)pl.fn_id, pl.gx, pl.gy, pl.bx, params, errcode, errbuf, errsz);
#endif
}

#ifdef ALIEN_ML_HAVE_W4B_LEAVES
static bool rt_l3_parse_f64(const char *s, double *out) {
    char *end = NULL;
    *out = strtod(s, &end);
    return end && !*end;
}

static int rt_l3_rope_table_ex(RtState *st, char **a, bool llama3_scale, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *c = NULL, *s = NULL;
    int P = 0, half = 0, orig_max_pos = 1;
    double theta = 0.0, factor = 1.0, low_freq = 1.0, high_freq = 4.0;
    W4bL3Req req = {0};
    W4bL3Plan pl = {0};
    req.op = 5u;
    bool base_ok = rt_parse_int(a[2], &P) && rt_parse_int(a[3], &half) && rt_l3_parse_f64(a[4], &theta) &&
                   rt_l3_slot(st, a[0], false, &c) && rt_l3_slot(st, a[1], false, &s);
    if (base_ok) {
        req.p[0] = P;
        req.p[1] = half;
        rt_l3_pack_slot(&req.slots[0], c);
        rt_l3_pack_slot(&req.slots[1], s);
        base_ok = w4b_l3_plan_op((const uint8_t *)&req, (int64_t)sizeof(req), (uint8_t *)&pl, (int64_t)sizeof(pl)) >= 0;
    }
    if (!base_ok || c8d2a_l3_rope_validate(0, rt_l3_f64_bits(theta), 0, 0, 0, 1) < 0) {
        RT_L3_ERR("ERR_INVALID_ARG", "L3_ROPE_TABLE expects cos sin f32[P*half] P half theta>1");
        return -1;
    }
    if (llama3_scale &&
        !(rt_l3_parse_f64(a[5], &factor) && rt_l3_parse_f64(a[6], &low_freq) &&
          rt_l3_parse_f64(a[7], &high_freq) && rt_parse_int(a[8], &orig_max_pos) &&
          c8d2a_l3_rope_validate(1, rt_l3_f64_bits(theta), rt_l3_f64_bits(factor),
                                 rt_l3_f64_bits(low_freq), rt_l3_f64_bits(high_freq), orig_max_pos) == 0)) {
        RT_L3_ERR("ERR_INVALID_ARG",
                  "L3_ROPE_TABLE_LLAMA3 expects factor>=1 low_freq>0 high_freq>low_freq orig_max_pos>=1");
        return -1;
    }
    if (st->cu.is_capturing) { RT_L3_ERR("ERR_CAPTURE", "L3_ROPE_TABLE uploads synchronously; build tables before capture"); return -1; }
    size_t n = (size_t)pl.n_out;
    float *hc = NULL, *hs = NULL;
    if (!rt_l3_build_rope_host((size_t)P, (size_t)half, theta, llama3_scale, factor, low_freq, high_freq,
                               (double)orig_max_pos, 0, &hc, &hs)) {
        RT_L3_ERR("ERR_OOM", "L3_ROPE_TABLE host buffers");
        return -1;
    }
    bool uploaded = st->cu.cuMemcpyHtoDAsync_v2 &&
                    st->cu.cuMemcpyHtoDAsync_v2(c->dev_ptr, hc, n * 4u, st->cu.stream) == CUDA_SUCCESS;
    bool ok = uploaded && st->cu.cuMemcpyHtoDAsync_v2(s->dev_ptr, hs, n * 4u, st->cu.stream) == CUDA_SUCCESS;
    CUresult sr = uploaded ? rt_cuda_sync(st) : CUDA_SUCCESS;
    free(hc);
    free(hs);
    if (ok && sr == RT_CUDA_ERROR_DIST_TIMEOUT && !st->poisoned) {
        RT_L3_ERR("ERR_DIST_TIMEOUT", "L3_ROPE_TABLE: host sync behind a comm join timed out");
        return -1;
    }
    if (!ok || sr != CUDA_SUCCESS) { st->poisoned = true; RT_L3_ERR("ERR_SESSION_POISONED", "L3_ROPE_TABLE upload failed"); return -1; }
    return 1;
}

static int rt_l3_trim(RtState *st, char *payload, size_t psz, char *errcode, char *errbuf, size_t errsz) {
    if (st->cu.is_capturing) { RT_L3_ERR("ERR_CAPTURE", "L3_TRIM_POOL is not allowed during CUDA Graph capture"); return -1; }
    if (!rt_streams_drain_all(st, false)) {
        RT_L3_ERR(st->poisoned ? "ERR_SESSION_POISONED" : "ERR_DIST_TIMEOUT", "%s",
                  st->poisoned ? "stream sync before pool trim failed" : "comm stream drain before pool trim timed out");
        return -1;
    }
    size_t bytes = st->cu_pool_bytes;
    for (int i = 0; i < st->cu_pool_len; ++i)
        if (st->cu_pool[i].dev_ptr) (void)st->cu.cuMemFree_v2(st->cu_pool[i].dev_ptr);
    st->cu_pool_len = 0; st->cu_pool_bytes = 0;
    snprintf(payload, psz, "%zu", bytes);
    return 1;
}

static bool rt_l3_load_meta(RtState *st, char **a, const C8d2aL3Meta *m, RtSlot *sl[12], CUdeviceptr dp[12],
                            W4bL3Req *req, const char *verb, char *errcode, char *errbuf, size_t errsz) {
    for (int i = 0; i < (int)m->nints; ++i) {
        int iv = 0;
        if (!rt_parse_int(a[m->int_idx[i]], &iv)) {
            if (m->op == 4) {
                RT_L3_ERR("ERR_INVALID_ARG", "L3_STEP_PREP: bad int");
            } else {
                RT_L3_ERR("ERR_INVALID_ARG", "%s: invalid integer arg", verb);
            }
            return false;
        }
        req->p[i] = (int64_t)iv;
    }
    for (int i = 0; i < (int)m->nslots; ++i) {
        if (!rt_l3_slot(st, a[m->slot_idx[i]], ((m->opt_mask >> i) & 1u) != 0u, &sl[i])) {
            if (m->defer_stale) {
                req->flags |= 8u;
                continue;
            }
            RT_L3_ERR("ERR_INVALID_ARG", "%s: invalid handle", verb);
            return false;
        }
        dp[i] = sl[i] ? sl[i]->dev_ptr : 0;
        rt_l3_pack_slot(&req->slots[i], sl[i]);
    }
    return true;
}
#endif /* ALIEN_ML_HAVE_W4B_LEAVES */

static int rt_cuda_llama3_try_dispatch(RtState *st, const char *verb, char **toks, int ntoks,
                                       char *payload, size_t psz, char *errcode, char *errbuf, size_t errsz) {
    if (strncmp(verb, "L3_", 3) != 0) return 0;
    payload[0] = '\0';
    C8d2aL3Meta meta = {0};
    int64_t vi = c8d2a_l3_verb_info((const uint8_t *)verb, strnlen(verb, 22), (int64_t)ntoks,
                                    (uint8_t *)&meta, (int64_t)sizeof(meta));
    if (vi == -1) {
        RT_L3_ERR("ERR_PARSE", "unknown L3 verb");
        return -1;
    }
    if (vi == -2) {
        RT_L3_ERR("ERR_PARSE", "%s expects %d arguments", verb, (int)meta.nargs);
        return -1;
    }
    if (!rt_l3_supported(st)) {
        RT_L3_ERR("ERR_UNSUPPORTED", "L3 kernels require a real NVIDIA CUDA device with sm_80 or newer");
        return -1;
    }
    if (vi == 0)
        return rt_l3_ensure_module(st, errcode, errbuf, errsz) && rt_w4t_ensure_module(st, errcode, errbuf, errsz) ? 1 : -1;
#ifndef ALIEN_ML_HAVE_W4B_LEAVES
    (void)toks;
    (void)psz;
    RT_L3_ERR("ERR_NO_CUDA", "llama3 requires -DALIEN_ML_HAVE_W4B_LEAVES");
    return -1;
#else
    char **a = toks + 3;
    if (vi == 5 || vi == 14) return rt_l3_rope_table_ex(st, a, vi == 14, errcode, errbuf, errsz);
    if (vi == 7) return rt_l3_trim(st, payload, psz, errcode, errbuf, errsz);
    W4bL3Req req = {0};
    W4bL3Plan pl = {0};
    RtSlot *sl[12] = {0};
    CUdeviceptr dp[12] = {0};
    req.op = (uint32_t)vi;
    req.sms = (uint32_t)rt_pa_query_sms(st);
    float fv[2] = {0.0f, 0.0f};
    uint64_t seed = 0u;
    if (vi == 6) {
        uint64_t stream = 0u;
        double mean = 0.0, sd = 0.0;
        if (!rt_l3_slot(st, a[0], false, &sl[0]) || !rt_parse_u64(a[1], &seed) || !rt_parse_u64(a[2], &stream) ||
            !rt_l3_parse_f64(a[3], &mean) || !rt_l3_parse_f64(a[4], &sd) ||
            c8d2a_l3_check_floats(6, rt_l3_f64_bits(mean), rt_l3_f64_bits(sd), (uint8_t *)fv, 8) < 0) {
            RT_L3_ERR("ERR_INVALID_ARG", "L3_RANDN expects out(f32|bf16) seed stream mean std"); return -1;
        }
        dp[0] = sl[0]->dev_ptr;
        rt_l3_pack_slot(&req.slots[0], sl[0]);
        req.p[0] = (int64_t)stream;
    } else if (vi == 8) {
        uint64_t off = 0u, n = 0u;
        if (!rt_l3_slot(st, a[0], false, &sl[0]) || !rt_l3_slot(st, a[1], false, &sl[1]) ||
            !rt_parse_u64(a[2], &off) || !rt_parse_u64(a[3], &n) || !st->cu.cuMemcpyDtoDAsync_v2) {
            RT_L3_ERR("ERR_INVALID_ARG", "L3_COPY_I32 expects distinct i32 src dst, dst_off and n within both slots"); return -1;
        }
        dp[0] = sl[0]->dev_ptr; dp[1] = sl[1]->dev_ptr;
        rt_l3_pack_slot(&req.slots[0], sl[0]); rt_l3_pack_slot(&req.slots[1], sl[1]);
        req.p[0] = (int64_t)off; req.p[1] = (int64_t)n;
    } else {
        if (vi == 9) {
            double eps = 0.0;
            if (!rt_l3_parse_f64(a[7], &eps) || c8d2a_l3_check_floats(9, rt_l3_f64_bits(eps), 0, (uint8_t *)fv, 8) < 0) {
                /* As before, fail before slot lookup without overwriting the caller's error. */
                return -1;
            }
        }
        if (!rt_l3_load_meta(st, a, &meta, sl, dp, &req, verb, errcode, errbuf, errsz))
            return -1;
    }
    int64_t rc = w4b_l3_plan_op((const uint8_t *)&req, (int64_t)sizeof(req), (uint8_t *)&pl, (int64_t)sizeof(pl));
    if (vi == 1 && rc < 0) {
        RT_L3_ERR("ERR_INVALID_ARG", "L3_PLAN expects M N K");
        return -1;
    }
    if (rc == -5) {
        RT_L3_ERR("ERR_STALE_HANDLE", "%s: invalid handle", verb);
        return -1;
    }
    if (rc < 0) { RT_L3_ERR("ERR_INVALID_ARG", "%s: invalid shape, dtype, or aliasing", verb); return -1; }
    if (vi == 1) {
        snprintf(payload, psz, "%u %" PRIu64 " %" PRIu64, pl.aux0, pl.ws_need, pl.ctas);
        return 1;
    }
    if (vi == 8) {
        if (rc > 0) return 1;
        CUresult r = st->cu.cuMemcpyDtoDAsync_v2(dp[1] + (CUdeviceptr)pl.ws_need, dp[0], (size_t)pl.ctas, st->cu.stream);
        if (r != CUDA_SUCCESS) { RT_L3_ERR("ERR_CUDA", "L3_COPY_I32 failed: %d", r); return -1; }
        return 1;
    }
    if (!rt_l3_ensure_module(st, errcode, errbuf, errsz)) return -1;
    if (rc > 0) return 1;
    uint32_t u[5] = {(uint32_t)req.p[0], (uint32_t)req.p[1], (uint32_t)req.p[2], (uint32_t)req.p[3], (uint32_t)req.p[4]};
    uint32_t a0 = pl.aux0, a1 = pl.aux1, a2 = pl.aux2;
    if (vi == 2) {
        if (pl.aux2 && !rt_l3_sem_zero(st, dp[6], (size_t)pl.ctas)) {
            RT_L3_ERR("ERR_CUDA", "L3_W4_GEMM: zeroing the split-K counters failed");
            return -1;
        }
        CUdeviceptr pw = a2 ? dp[5] : 0, pm = a2 ? dp[6] : 0;
        if (pl.path == 0u) {
            void *p[] = {&dp[0], &dp[1], &dp[2], &dp[3], &dp[4], &u[1], &u[2], &a1};
            return rt_l3_launch(st, (int)pl.fn_id, pl.gx, pl.gy, pl.bx, p, errcode, errbuf, errsz);
        }
        if (pl.path == 1u || pl.path == 2u) {
            void *p[] = {&dp[0], &dp[1], &dp[2], &dp[4], &pw, &pm, &u[1], &u[2], &a0};
            return rt_l3_launch(st, (int)pl.fn_id, pl.gx, pl.gy, pl.bx, p, errcode, errbuf, errsz);
        }
        void *p[] = {&dp[0], &dp[1], &dp[2], &dp[3], &dp[4], &pw, &pm, &u[0], &u[1], &u[2], &a1, &a0};
        return rt_l3_launch(st, (int)pl.fn_id, pl.gx, pl.gy, pl.bx, p, errcode, errbuf, errsz);
    }
    if (vi == 4) {
        void *p[] = {&dp[0], &dp[1], &dp[2], &dp[3], &dp[4], &dp[5], &dp[6], &dp[7], &dp[8], &dp[9], &dp[10], &u[0], &u[1], &a2, &a0, &a1, &dp[11]};
        return rt_l3_launch(st, (int)pl.fn_id, pl.gx, pl.gy, pl.bx, p, errcode, errbuf, errsz);
    }
    if (vi == 6) {
        uint64_t n = pl.n_out;
        uint32_t slo = (uint32_t)seed, shi = (uint32_t)(seed >> 32), s32 = u[0];
        void *p[] = {&dp[0], &n, &a0, &slo, &shi, &s32, &fv[0], &fv[1]};
        return rt_l3_launch(st, (int)pl.fn_id, pl.gx, pl.gy, pl.bx, p, errcode, errbuf, errsz);
    }
    void *params[18];
    int np = 0;
    for (int i = 0; i < (int)meta.nslots; ++i)
        params[np++] = &dp[i];
    for (int i = 0; i < (int)meta.nints; ++i)
        params[np++] = &u[i];
    if (meta.pflags & 1u)
        params[np++] = &fv[0];
    if (meta.pflags & 2u)
        params[np++] = &a0;
    if (meta.pflags & 4u)
        params[np++] = &a1;
    return rt_l3_launch(st, (int)pl.fn_id, pl.gx, pl.gy, pl.bx, params, errcode, errbuf, errsz);
#endif
}

#endif /* ALIEN_ML_RT_CUDA_LLAMA3_H */
