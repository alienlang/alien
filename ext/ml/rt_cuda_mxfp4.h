#ifndef ALIEN_ML_RT_CUDA_MXFP4_H
#define ALIEN_ML_RT_CUDA_MXFP4_H

/* -------------------------------------------------------------------------
 * Native OCP MXFP4 (E2M1 + UE8M0 block-32) + Sink-Attention + Sliding-Window
 * + Grouped MoE Clamped-SwiGLU CUDA kernels for GptOss serving.
 *
 * All kernels are stream-ordered and CUDA-Graph capturable once MXFP4_PREPARE
 * has loaded the module.
 *
 * Pure-Alien PTX emitted into build-time overlay rt_cuda_mxfp4_ptx.h
 * by ext/ml/kernels/emit_ml_ptx.aln (source: ext/ml/kernels/emit_mxfp4.aln;
 * 24 .visible .entry kernels, PTX 7.0 sm_80, 0 .local, 0 spills, 0 B stack).
 * ------------------------------------------------------------------------- */

#include "rt_common.h"
#include <math.h>

#ifdef ALIEN_ML_HAVE_GENERATED_PTX
#include "rt_cuda_mxfp4_ptx.h"
#endif

typedef struct {
    CUmodule mod;
    CUfunction fn_dequant;
    CUfunction fn_qkv_rope_kv;
    CUfunction fn_sink_prefill;
    CUfunction fn_sink_prefill_tc_d64;
    CUfunction fn_sink_decode;
    CUfunction fn_sink_reduce;
    CUfunction fn_moe_route;
    CUfunction fn_moe_route_m1;
    CUfunction fn_moe_gate_up;
    CUfunction fn_moe_gate_up_tc;
    CUfunction fn_moe_gu_b1;
    CUfunction fn_moe_gu_hybrid_m16;
    CUfunction fn_moe_gu_hybrid_m32;
    CUfunction fn_moe_down;
    CUfunction fn_moe_down_tc;
    CUfunction fn_moe_down_b1;
    CUfunction fn_moe_down_hybrid_m16;
    CUfunction fn_moe_down_hybrid_m32;
    CUfunction fn_slice_last;
    CUfunction fn_moe_combine;
    CUfunction fn_moe_combine_rmsnorm;
    CUfunction fn_add_rmsnorm;
    CUfunction fn_step_prep;
    CUfunction fn_bf16_gemv;
    CUdeviceptr tm_ptrs[64];
    uint8_t tm_vals[64];
    uint32_t tm_e[64];
    uint32_t tm_mk[64];
    uint32_t tm_next;
} RtMxfp4State;

static void rt_mx_record_tile_m(RtMxfp4State *ms, CUdeviceptr p, int tm, uint32_t E, uint32_t mk) {
    for (uint32_t i = 0; i < 64u; ++i) {
        if (ms->tm_ptrs[i] == p) {
            ms->tm_vals[i] = (uint8_t)tm;
            ms->tm_e[i] = E;
            ms->tm_mk[i] = mk;
            return;
        }
    }
    uint32_t idx = ms->tm_next & 63u;
    ms->tm_ptrs[idx] = p;
    ms->tm_vals[idx] = (uint8_t)tm;
    ms->tm_e[idx] = E;
    ms->tm_mk[idx] = mk;
    ms->tm_next++;
}

/* Looks up the tile_m recorded by MXFP4_MOE_ROUTE_GROUP for task_cnt buffer p, validating E and max_tasks.
 * Returns 0 (fail closed) if p was never routed or if E/max_tasks do not match. */
static int rt_mx_recorded_tm(const RtMxfp4State *ms, CUdeviceptr p, uint32_t E, uint32_t max_tasks) {
    for (uint32_t i = 0; i < 64u; ++i) {
        if (ms->tm_ptrs[i] == p && ms->tm_e[i] == E && ms->tm_mk[i] == max_tasks &&
            ((ms->tm_vals[i] >= 1u && ms->tm_vals[i] <= 16u) || ms->tm_vals[i] == 32u)) {
            return (int)ms->tm_vals[i];
        }
    }
    return 0;
}

#define RT_MX_ERR(code, ...) do { \
    if (errcode) strcpy(errcode, (code)); \
    if (errbuf && errsz) snprintf(errbuf, errsz, __VA_ARGS__); \
} while (0)

static bool rt_mxfp4_supported(const RtState *st) {
    int arch = 0;
    return st && st->is_cuda && st->cu.loaded && !st->cu.is_mock &&
           strncmp(st->sm_arch, "sm_", 3) == 0 && rt_parse_int(st->sm_arch + 3, &arch) && arch >= 80;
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
        if (st->cu.loaded && !st->poisoned && !cap_blocked && st->cu.cuModuleUnload) {
            (void)st->cu.cuModuleUnload(ms->mod);
        } else if (cap_blocked) {
            (void)rt_cublas_defer_stuck_handle((void *)ms->mod);
        }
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
    if (!ms) {
        RT_MX_ERR("ERR_OOM", "MXFP4 state allocation failed");
        return false;
    }
    CUresult r = st->cu.cuModuleLoadDataEx(&ms->mod, RT_MXFP4_PTX, 0, NULL, NULL);
    if (r != CUDA_SUCCESS) {
        free(ms);
        RT_MX_ERR("ERR_CUDA", "MXFP4 cuModuleLoadData failed: %d", (int)r);
        return false;
    }
    struct { const char *name; CUfunction *dst; } fns[] = {
        {"mxfp4_dequant_bf16", &ms->fn_dequant},
        {"mxfp4_qkv_rope_kv", &ms->fn_qkv_rope_kv},
        {"mxfp4_sink_attn_prefill", &ms->fn_sink_prefill},
        {"mxfp4_sink_attn_prefill_tc_d64", &ms->fn_sink_prefill_tc_d64},
        {"mxfp4_sink_attn_decode", &ms->fn_sink_decode},
        {"mxfp4_sink_attn_reduce", &ms->fn_sink_reduce},
        {"mxfp4_moe_route_group", &ms->fn_moe_route},
        {"mxfp4_moe_route_m1", &ms->fn_moe_route_m1},
        {"mxfp4_moe_gate_up_swiglu", &ms->fn_moe_gate_up},
        {"mxfp4_moe_gate_up_swiglu_tc", &ms->fn_moe_gate_up_tc},
        {"mxfp4_moe_gu_b1", &ms->fn_moe_gu_b1},
        {"mxfp4_moe_gu_hybrid_m16", &ms->fn_moe_gu_hybrid_m16},
        {"mxfp4_moe_gu_hybrid_m32", &ms->fn_moe_gu_hybrid_m32},
        {"mxfp4_moe_down", &ms->fn_moe_down},
        {"mxfp4_moe_down_tc", &ms->fn_moe_down_tc},
        {"mxfp4_moe_down_b1", &ms->fn_moe_down_b1},
        {"mxfp4_moe_down_hybrid_m16", &ms->fn_moe_down_hybrid_m16},
        {"mxfp4_moe_down_hybrid_m32", &ms->fn_moe_down_hybrid_m32},
        {"mxfp4_slice_last_bf16", &ms->fn_slice_last},
        {"mxfp4_moe_combine_add", &ms->fn_moe_combine},
        {"mxfp4_moe_combine_rmsnorm", &ms->fn_moe_combine_rmsnorm},
        {"mxfp4_add_rmsnorm", &ms->fn_add_rmsnorm},
        {"mxfp4_step_prep", &ms->fn_step_prep},
        {"mxfp4_bf16_gemv_bias", &ms->fn_bf16_gemv},
    };
    for (size_t i = 0; i < sizeof(fns) / sizeof(fns[0]); ++i) {
        r = st->cu.cuModuleGetFunction(fns[i].dst, ms->mod, fns[i].name);
        if (r != CUDA_SUCCESS) {
            if (st->cu.cuModuleUnload) (void)st->cu.cuModuleUnload(ms->mod);
            free(ms);
            RT_MX_ERR("ERR_CUDA", "MXFP4 missing kernel %s: %d", fns[i].name, (int)r);
            return false;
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

static bool rt_mx_slot(RtState *st, const char *tok, bool allow_zero, RtSlot **out) {
    uint64_t h = 0;
    if (!rt_parse_u64(tok, &h)) return false;
    if (h == 0) {
        *out = NULL;
        return allow_zero;
    }
    RtSlot *s = rt_lookup_handle(st, h);
    if (!s || !s->is_cuda) return false;
    *out = s;
    return true;
}

static bool rt_mx_fits(const RtSlot *s, RtDtype dt, uint64_t need, uint64_t align_bytes) {
    if (!s || !s->is_cuda || s->dtype != dt || s->numel < 0 || (uint64_t)s->numel < need) return false;
    if (align_bytes > 1u && ((uint64_t)s->dev_ptr % align_bytes) != 0u) return false;
    return true;
}

static bool rt_mx_overlap(const RtSlot *a, const RtSlot *b) {
    if (!a || !b) return false;
    if (a == b) return true;
    if (a->numel < 0 || b->numel < 0) return true;
    uint64_t ab = (uint64_t)a->dev_ptr;
    uint64_t bb = (uint64_t)b->dev_ptr;
    uint64_t alen = (uint64_t)(a->nbytes > a->alloc_bytes ? a->nbytes : a->alloc_bytes);
    uint64_t blen = (uint64_t)(b->nbytes > b->alloc_bytes ? b->nbytes : b->alloc_bytes);
    uint64_t anum_b = 0, bnum_b = 0;
    if (__builtin_mul_overflow((uint64_t)a->numel, (uint64_t)rt_dtype_size(a->dtype), &anum_b)) return true;
    if (__builtin_mul_overflow((uint64_t)b->numel, (uint64_t)rt_dtype_size(b->dtype), &bnum_b)) return true;
    if (anum_b > alen) alen = anum_b;
    if (bnum_b > blen) blen = bnum_b;
    if (alen == 0u || blen == 0u) return false;
    uint64_t ae = (ab <= UINT64_MAX - alen) ? (ab + alen) : UINT64_MAX;
    uint64_t be = (bb <= UINT64_MAX - blen) ? (bb + blen) : UINT64_MAX;
    return ab < be && bb < ae;
}

static bool rt_mx_mul2(uint64_t a, uint64_t b, uint64_t *out) {
    return !__builtin_mul_overflow(a, b, out);
}

static bool rt_mx_mul3(uint64_t a, uint64_t b, uint64_t c, uint64_t *out) {
    uint64_t t = 0;
    return !__builtin_mul_overflow(a, b, &t) && !__builtin_mul_overflow(t, c, out);
}

static bool rt_mx_mul4(uint64_t a, uint64_t b, uint64_t c, uint64_t d, uint64_t *out) {
    uint64_t t = 0;
    return rt_mx_mul3(a, b, c, &t) && !__builtin_mul_overflow(t, d, out);
}

static int rt_mx_launch(RtState *st, CUfunction fn, unsigned gx, unsigned gy, unsigned gz,
                        unsigned bx, void **params, char *errcode, char *errbuf, size_t errsz) {
    if (gx == 0u || gy == 0u || gz == 0u || bx == 0u) {
        RT_MX_ERR("ERR_INVALID_ARG", "MXFP4 zero launch grid/block");
        return -1;
    }
    CUresult r = st->cu.cuLaunchKernel(fn, gx, gy, gz, bx, 1u, 1u, 0u, st->cu.stream, params, NULL);
    if (r != CUDA_SUCCESS) {
        RT_MX_ERR("ERR_CUDA", "MXFP4 kernel launch failed: %d", (int)r);
        return -1;
    }
    st->cuda_launches++;
    return 1;
}

/* MXFP4_DEQUANT_BF16 blocks scales out N K */
static int rt_mx_dequant(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *blks, *sc, *out;
    int N = 0, K = 0;
    if (!rt_mx_slot(st, a[0], false, &blks) || !rt_mx_slot(st, a[1], false, &sc) ||
        !rt_mx_slot(st, a[2], false, &out) || !rt_parse_int(a[3], &N) || !rt_parse_int(a[4], &K) ||
        N < 1 || K < 32 || (K & 31) != 0) {
        RT_MX_ERR("ERR_INVALID_ARG", "MXFP4_DEQUANT_BF16 expects blocks scales out N(>=1) K(>=32, %%32==0)");
        return -1;
    }
    uint64_t nk = 0, nbytes = 0, nscales = 0;
    if (!rt_mx_mul2((uint64_t)N, (uint64_t)K, &nk) ||
        !rt_mx_mul2((uint64_t)N, (uint64_t)(K >> 1), &nbytes) ||
        !rt_mx_mul2((uint64_t)N, (uint64_t)(K >> 5), &nscales)) {
        RT_MX_ERR("ERR_INVALID_ARG", "MXFP4_DEQUANT_BF16 size overflow");
        return -1;
    }
    if (!rt_mx_fits(blks, DT_U8, nbytes, 1u) || !rt_mx_fits(sc, DT_U8, nscales, 1u) ||
        !rt_mx_fits(out, DT_BF16, nk, 4u) || rt_mx_overlap(out, blks) || rt_mx_overlap(out, sc)) {
        RT_MX_ERR("ERR_INVALID_ARG", "MXFP4_DEQUANT_BF16 buffer dtype/size/alias mismatch");
        return -1;
    }
    if (!rt_mxfp4_ensure_module(st, errcode, errbuf, errsz)) return -1;
    RtMxfp4State *ms = (RtMxfp4State *)st->mxfp4_state;
    uint64_t gx = (nbytes + 255ULL) / 256ULL;
    if (gx > 0x7fffffffULL) {
        RT_MX_ERR("ERR_INVALID_ARG", "MXFP4_DEQUANT_BF16 grid overflow");
        return -1;
    }
    CUdeviceptr pb = blks->dev_ptr, ps = sc->dev_ptr, po = out->dev_ptr;
    unsigned long long tb = (unsigned long long)nbytes;
    void *params[] = {&pb, &ps, &po, &tb};
    return rt_mx_launch(st, ms->fn_dequant, (unsigned)gx, 1u, 1u, 256u, params, errcode, errbuf, errsz);
}

/* MXFP4_ROPE_YARN cos_tab sin_tab max_pos head_dim theta factor beta_fast beta_slow orig_max_pos */
static int rt_mx_rope_yarn(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *ct, *st_s;
    int max_pos = 0, head_dim = 0, orig_max = 0;
    double theta = 0.0, factor = 0.0, beta_fast = 0.0, beta_slow = 0.0;
    if (!rt_mx_slot(st, a[0], false, &ct) || !rt_mx_slot(st, a[1], false, &st_s) ||
        !rt_parse_int(a[2], &max_pos) || !rt_parse_int(a[3], &head_dim) ||
        !rt_mx_parse_f64(a[4], &theta) || !rt_mx_parse_f64(a[5], &factor) ||
        !rt_mx_parse_f64(a[6], &beta_fast) || !rt_mx_parse_f64(a[7], &beta_slow) ||
        !rt_parse_int(a[8], &orig_max)) {
        RT_MX_ERR("ERR_INVALID_ARG", "MXFP4_ROPE_YARN bad arguments");
        return -1;
    }
    if (st->cu.is_capturing) {
        RT_MX_ERR("ERR_CAPTURE", "MXFP4_ROPE_YARN cannot run during CUDA Graph capture");
        return -1;
    }
    if (max_pos < 1 || max_pos > (1 << 20) || head_dim < 2 || (head_dim & 1) != 0 || head_dim > 512 ||
        orig_max < 1 || !isfinite(theta) || theta <= 1.0 || !isfinite(factor) || factor < 1.0 ||
        !isfinite(beta_fast) || beta_fast <= 0.0 || !isfinite(beta_slow) || beta_slow <= 0.0) {
        RT_MX_ERR("ERR_INVALID_ARG", "MXFP4_ROPE_YARN invalid hyper-parameters");
        return -1;
    }
    int half = head_dim / 2;
    uint64_t total = 0;
    if (!rt_mx_mul2((uint64_t)max_pos, (uint64_t)half, &total) ||
        !rt_mx_fits(ct, DT_F32, total, 4u) || !rt_mx_fits(st_s, DT_F32, total, 4u) || rt_mx_overlap(ct, st_s)) {
        RT_MX_ERR("ERR_INVALID_ARG", "MXFP4_ROPE_YARN cos/sin slots invalid or overlapping");
        return -1;
    }
    size_t nbytes = (size_t)total * sizeof(float);
    float *hc = (float *)malloc(nbytes);
    float *hs = (float *)malloc(nbytes);
    double *inv_freq = (double *)malloc((size_t)half * sizeof(double));
    if (!hc || !hs || !inv_freq) {
        free(hc); free(hs); free(inv_freq);
        RT_MX_ERR("ERR_OOM", "MXFP4_ROPE_YARN host allocation failed");
        return -1;
    }
    const double pi = 3.14159265358979323846;
    double concentration = (factor > 1.0) ? (0.1 * log(factor) + 1.0) : 1.0;
    double denom_log = 2.0 * log(theta);
    double low = ((double)head_dim * log((double)orig_max / (beta_fast * 2.0 * pi))) / denom_log;
    double high = ((double)head_dim * log((double)orig_max / (beta_slow * 2.0 * pi))) / denom_log;
    double span = (high - low > 0.001) ? (high - low) : 0.001;
    for (int i = 0; i < half; ++i) {
        double base_inv = 1.0 / pow(theta, (double)(2 * i) / (double)head_dim);
        if (factor > 1.0) {
            double ramp = ((double)i - low) / span;
            if (ramp < 0.0) ramp = 0.0;
            if (ramp > 1.0) ramp = 1.0;
            double extrap = 1.0 - ramp;
            inv_freq[i] = (base_inv / factor) * (1.0 - extrap) + base_inv * extrap;
        } else {
            inv_freq[i] = base_inv;
        }
    }
    for (int p = 0; p < max_pos; ++p) {
        size_t off = (size_t)p * (size_t)half;
        for (int i = 0; i < half; ++i) {
            double ang = (double)p * inv_freq[i];
            hc[off + (size_t)i] = (float)(cos(ang) * concentration);
            hs[off + (size_t)i] = (float)(sin(ang) * concentration);
        }
    }
    CUresult r1 = rt_cu_htod(st, ct->dev_ptr, hc, nbytes);
    CUresult r2 = (r1 == CUDA_SUCCESS) ? rt_cu_htod(st, st_s->dev_ptr, hs, nbytes) : r1;
    free(hc); free(hs); free(inv_freq);
    if (r2 != CUDA_SUCCESS) {
        RT_MX_ERR("ERR_CUDA", "MXFP4_ROPE_YARN HtoD failed: %d", (int)r2);
        return -1;
    }
    return 1;
}

/* MXFP4_QKV_ROPE_KV qkv cos_tab sin_tab positions q_out k_cache v_cache B T pos0 cache_cap Hq Hkv D */
static int rt_mx_qkv_rope_kv(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *qkv, *ct, *st_s, *pos_s, *qo, *kc, *vc;
    int B = 0, T = 0, pos0 = 0, cap = 0, Hq = 0, Hkv = 0, D = 0;
    if (!rt_mx_slot(st, a[0], false, &qkv) || !rt_mx_slot(st, a[1], false, &ct) ||
        !rt_mx_slot(st, a[2], false, &st_s) || !rt_mx_slot(st, a[3], true, &pos_s) ||
        !rt_mx_slot(st, a[4], false, &qo) || !rt_mx_slot(st, a[5], false, &kc) ||
        !rt_mx_slot(st, a[6], false, &vc) ||
        !rt_parse_int(a[7], &B) || !rt_parse_int(a[8], &T) || !rt_parse_int(a[9], &pos0) ||
        !rt_parse_int(a[10], &cap) || !rt_parse_int(a[11], &Hq) || !rt_parse_int(a[12], &Hkv) ||
        !rt_parse_int(a[13], &D)) {
        RT_MX_ERR("ERR_INVALID_ARG", "MXFP4_QKV_ROPE_KV bad arguments");
        return -1;
    }
    if (B < 1 || T < 1 || pos0 < 0 || cap < 1 || Hq < 1 || Hkv < 1 ||
        D < 2 || (D & 1) != 0 || D > 128 || (pos_s && T != 1)) {
        RT_MX_ERR("ERR_INVALID_ARG", "MXFP4_QKV_ROPE_KV invalid shape");
        return -1;
    }
    uint64_t bt = 0, qkv_need = 0, qo_need = 0, kv_need = 0;
    uint64_t tot_h = (uint64_t)Hq + 2ULL * (uint64_t)Hkv;
    if (!rt_mx_mul2((uint64_t)B, (uint64_t)T, &bt) ||
        !rt_mx_mul3(bt, tot_h, (uint64_t)D, &qkv_need) ||
        !rt_mx_mul3(bt, (uint64_t)Hq, (uint64_t)D, &qo_need) ||
        !rt_mx_mul4((uint64_t)B, (uint64_t)cap, (uint64_t)Hkv, (uint64_t)D, &kv_need)) {
        RT_MX_ERR("ERR_INVALID_ARG", "MXFP4_QKV_ROPE_KV size overflow");
        return -1;
    }
    uint32_t half = (uint32_t)(D / 2);
    uint64_t max_pos_c = (uint64_t)ct->numel / half;
    uint64_t max_pos_s = (uint64_t)st_s->numel / half;
    uint64_t max_pos = max_pos_c < max_pos_s ? max_pos_c : max_pos_s;
    if (max_pos == 0u || (!pos_s && (uint64_t)pos0 + (uint64_t)T > max_pos)) {
        RT_MX_ERR("ERR_INVALID_ARG", "MXFP4_QKV_ROPE_KV cos/sin table too small for positions");
        return -1;
    }
    if (!rt_mx_fits(qkv, DT_BF16, qkv_need, 2u) || !rt_mx_fits(ct, DT_F32, max_pos * half, 4u) ||
        !rt_mx_fits(st_s, DT_F32, max_pos * half, 4u) || (pos_s && !rt_mx_fits(pos_s, DT_I32, (uint64_t)B, 4u)) ||
        !rt_mx_fits(qo, DT_BF16, qo_need, 2u) || !rt_mx_fits(kc, DT_BF16, kv_need, 2u) ||
        !rt_mx_fits(vc, DT_BF16, kv_need, 2u) ||
        rt_mx_overlap(qo, qkv) || rt_mx_overlap(qo, kc) || rt_mx_overlap(qo, vc) || rt_mx_overlap(kc, vc) ||
        rt_mx_overlap(kc, qkv) || rt_mx_overlap(vc, qkv) ||
        rt_mx_overlap(qo, ct) || rt_mx_overlap(qo, st_s) || (pos_s && rt_mx_overlap(qo, pos_s)) ||
        rt_mx_overlap(kc, ct) || rt_mx_overlap(kc, st_s) || (pos_s && rt_mx_overlap(kc, pos_s)) ||
        rt_mx_overlap(vc, ct) || rt_mx_overlap(vc, st_s) || (pos_s && rt_mx_overlap(vc, pos_s))) {
        RT_MX_ERR("ERR_INVALID_ARG", "MXFP4_QKV_ROPE_KV buffer dtype/size/alias mismatch");
        return -1;
    }
    if (bt > 0x7fffffffULL || ((uint64_t)Hq + (uint64_t)Hkv) > 65535ULL) {
        RT_MX_ERR("ERR_INVALID_ARG", "MXFP4_QKV_ROPE_KV grid overflow");
        return -1;
    }
    if (!rt_mxfp4_ensure_module(st, errcode, errbuf, errsz)) return -1;
    RtMxfp4State *ms = (RtMxfp4State *)st->mxfp4_state;
    CUdeviceptr pqkv = qkv->dev_ptr, pct = ct->dev_ptr, pst = st_s->dev_ptr;
    CUdeviceptr ppos = pos_s ? pos_s->dev_ptr : 0;
    CUdeviceptr pqo = qo->dev_ptr, pkc = kc->dev_ptr, pvc = vc->dev_ptr;
    uint32_t uB = (uint32_t)B, uT = (uint32_t)T, uP0 = (uint32_t)pos0, uMP = (uint32_t)(max_pos > 0xffffffffULL ? 0xffffffffu : max_pos);
    uint32_t uCap = (uint32_t)cap, uHq = (uint32_t)Hq, uHkv = (uint32_t)Hkv, uD = (uint32_t)D;
    void *params[] = {&pqkv, &pct, &pst, &ppos, &pqo, &pkc, &pvc, &uB, &uT, &uP0, &uMP, &uCap, &uHq, &uHkv, &uD};
    return rt_mx_launch(st, ms->fn_qkv_rope_kv, (unsigned)bt, (unsigned)(Hq + Hkv), 1u, 64u,
                        params, errcode, errbuf, errsz);
}

/* MXFP4_SINK_ATTN_PREFILL q k_cache v_cache sinks out B T pos0 cache_cap Hq Hkv D window */
static int rt_mx_sink_prefill(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *q, *kc, *vc, *sinks, *out;
    int B = 0, T = 0, pos0 = 0, cap = 0, Hq = 0, Hkv = 0, D = 0, win = 0;
    if (!rt_mx_slot(st, a[0], false, &q) || !rt_mx_slot(st, a[1], false, &kc) ||
        !rt_mx_slot(st, a[2], false, &vc) || !rt_mx_slot(st, a[3], false, &sinks) ||
        !rt_mx_slot(st, a[4], false, &out) ||
        !rt_parse_int(a[5], &B) || !rt_parse_int(a[6], &T) || !rt_parse_int(a[7], &pos0) ||
        !rt_parse_int(a[8], &cap) || !rt_parse_int(a[9], &Hq) || !rt_parse_int(a[10], &Hkv) ||
        !rt_parse_int(a[11], &D) || !rt_parse_int(a[12], &win)) {
        RT_MX_ERR("ERR_INVALID_ARG", "MXFP4_SINK_ATTN_PREFILL bad arguments");
        return -1;
    }
    if (B < 1 || T < 1 || pos0 < 0 || cap < 1 || Hq < 1 || Hkv < 1 || (Hq % Hkv) != 0 || (Hq / Hkv) > 8 ||
        (D != 32 && D != 64 && D != 128) || win < 0 || (win > 0 && win > cap) ||
        (win > 0 && (uint64_t)T + (uint64_t)((pos0 < win - 1) ? pos0 : (win - 1)) > (uint64_t)cap) ||
        (win == 0 && (uint64_t)pos0 + (uint64_t)T > (uint64_t)cap)) {
        RT_MX_ERR("ERR_INVALID_ARG", "MXFP4_SINK_ATTN_PREFILL invalid shape/window/cap");
        return -1;
    }
    uint64_t qo_need = 0, kv_need = 0;
    if (!rt_mx_mul4((uint64_t)B, (uint64_t)T, (uint64_t)Hq, (uint64_t)D, &qo_need) ||
        !rt_mx_mul4((uint64_t)B, (uint64_t)cap, (uint64_t)Hkv, (uint64_t)D, &kv_need)) {
        RT_MX_ERR("ERR_INVALID_ARG", "MXFP4_SINK_ATTN_PREFILL size overflow");
        return -1;
    }
    if (!rt_mx_fits(q, DT_BF16, qo_need, 2u) || !rt_mx_fits(kc, DT_BF16, kv_need, 16u) ||
        !rt_mx_fits(vc, DT_BF16, kv_need, 16u) || !rt_mx_fits(sinks, DT_BF16, (uint64_t)Hq, 2u) ||
        !rt_mx_fits(out, DT_BF16, qo_need, 2u) ||
        rt_mx_overlap(out, q) || rt_mx_overlap(out, kc) || rt_mx_overlap(out, vc) || rt_mx_overlap(out, sinks)) {
        RT_MX_ERR("ERR_INVALID_ARG", "MXFP4_SINK_ATTN_PREFILL buffer dtype/size/alias mismatch");
        return -1;
    }
    if ((uint64_t)T > 0x7fffffffULL || Hkv > 65535 || B > 65535) {
        RT_MX_ERR("ERR_INVALID_ARG", "MXFP4_SINK_ATTN_PREFILL grid overflow");
        return -1;
    }
    if (!rt_mxfp4_ensure_module(st, errcode, errbuf, errsz)) return -1;
    RtMxfp4State *ms = (RtMxfp4State *)st->mxfp4_state;
    CUdeviceptr pq = q->dev_ptr, pkc = kc->dev_ptr, pvc = vc->dev_ptr, psk = sinks->dev_ptr, po = out->dev_ptr;
    uint32_t uB = (uint32_t)B, uT = (uint32_t)T, uP0 = (uint32_t)pos0, uCap = (uint32_t)cap;
    uint32_t uHq = (uint32_t)Hq, uHkv = (uint32_t)Hkv, uD = (uint32_t)D, uW = (uint32_t)win;
    if (D == 64 && T >= 16 && Hq <= 65535 &&
        (((uint64_t)q->dev_ptr & 15u) == 0u) && (((uint64_t)out->dev_ptr & 15u) == 0u)) {
        unsigned gx = (unsigned)(((uint64_t)T + 63ULL) / 64ULL);
        void *tc_params[] = {&pq, &pkc, &pvc, &psk, &po, &uB, &uT, &uP0, &uCap, &uHq, &uHkv, &uW};
        return rt_mx_launch(st, ms->fn_sink_prefill_tc_d64, gx, (unsigned)Hq, (unsigned)B, 128u,
                            tc_params, errcode, errbuf, errsz);
    }
    void *params[] = {&pq, &pkc, &pvc, &psk, &po, &uB, &uT, &uP0, &uCap, &uHq, &uHkv, &uD, &uW};
    return rt_mx_launch(st, ms->fn_sink_prefill, (unsigned)T, (unsigned)Hkv, (unsigned)B, 256u,
                        params, errcode, errbuf, errsz);
}

/* MXFP4_SINK_ATTN_DECODE q k_cache v_cache sinks seq_lens out split_o split_ml B cache_cap Hq Hkv D window nsplits */
static int rt_mx_sink_decode(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *q, *kc, *vc, *sinks, *sl, *out, *so, *sml;
    int B = 0, cap = 0, Hq = 0, Hkv = 0, D = 0, win = 0, nsp = 0;
    if (!rt_mx_slot(st, a[0], false, &q) || !rt_mx_slot(st, a[1], false, &kc) ||
        !rt_mx_slot(st, a[2], false, &vc) || !rt_mx_slot(st, a[3], false, &sinks) ||
        !rt_mx_slot(st, a[4], false, &sl) || !rt_mx_slot(st, a[5], false, &out) ||
        !rt_mx_slot(st, a[6], true, &so) || !rt_mx_slot(st, a[7], true, &sml) ||
        !rt_parse_int(a[8], &B) || !rt_parse_int(a[9], &cap) || !rt_parse_int(a[10], &Hq) ||
        !rt_parse_int(a[11], &Hkv) || !rt_parse_int(a[12], &D) || !rt_parse_int(a[13], &win) ||
        !rt_parse_int(a[14], &nsp)) {
        RT_MX_ERR("ERR_INVALID_ARG", "MXFP4_SINK_ATTN_DECODE bad arguments");
        return -1;
    }
    if (B < 1 || B > 65535 || cap < 1 || Hq < 1 || Hkv < 1 || Hkv > 65535 || (Hq % Hkv) != 0 || (Hq / Hkv) > 8 ||
        (D != 32 && D != 64 && D != 128) || win < 0 || (win > 0 && win > cap) || nsp < 1 || nsp > 64) {
        RT_MX_ERR("ERR_INVALID_ARG", "MXFP4_SINK_ATTN_DECODE invalid shape/window/nsplits");
        return -1;
    }
    uint64_t qo_need = 0, kv_need = 0, so_need = 0, sml_need = 0;
    if (!rt_mx_mul3((uint64_t)B, (uint64_t)Hq, (uint64_t)D, &qo_need) ||
        !rt_mx_mul4((uint64_t)B, (uint64_t)cap, (uint64_t)Hkv, (uint64_t)D, &kv_need) ||
        !rt_mx_mul4((uint64_t)B, (uint64_t)Hq, (uint64_t)nsp, (uint64_t)D, &so_need) ||
        !rt_mx_mul4((uint64_t)B, (uint64_t)Hq, (uint64_t)nsp, 2ULL, &sml_need)) {
        RT_MX_ERR("ERR_INVALID_ARG", "MXFP4_SINK_ATTN_DECODE size overflow");
        return -1;
    }
    uint64_t qo_align = (D == 64) ? 4u : 2u;
    if (!rt_mx_fits(q, DT_BF16, qo_need, qo_align) || !rt_mx_fits(kc, DT_BF16, kv_need, 16u) ||
        !rt_mx_fits(vc, DT_BF16, kv_need, 16u) || !rt_mx_fits(sinks, DT_BF16, (uint64_t)Hq, 2u) ||
        !rt_mx_fits(sl, DT_I32, (uint64_t)B, 4u) || !rt_mx_fits(out, DT_BF16, qo_need, qo_align) ||
        rt_mx_overlap(out, q) || rt_mx_overlap(out, kc) || rt_mx_overlap(out, vc) || rt_mx_overlap(out, sinks) ||
        rt_mx_overlap(out, sl)) {
        RT_MX_ERR("ERR_INVALID_ARG", "MXFP4_SINK_ATTN_DECODE buffer dtype/size/alias mismatch");
        return -1;
    }
    if (nsp > 1) {
        if (!so || !sml || !rt_mx_fits(so, DT_F32, so_need, 4u) || !rt_mx_fits(sml, DT_F32, sml_need, 4u) ||
            rt_mx_overlap(so, sml) || rt_mx_overlap(so, out) || rt_mx_overlap(sml, out) ||
            rt_mx_overlap(so, q) || rt_mx_overlap(so, kc) || rt_mx_overlap(so, vc) || rt_mx_overlap(so, sinks) ||
            rt_mx_overlap(so, sl) || rt_mx_overlap(sml, q) || rt_mx_overlap(sml, kc) || rt_mx_overlap(sml, vc) ||
            rt_mx_overlap(sml, sinks) || rt_mx_overlap(sml, sl)) {
            RT_MX_ERR("ERR_INVALID_ARG", "MXFP4_SINK_ATTN_DECODE split buffers invalid or overlapping");
            return -1;
        }
    }
    if (!rt_mxfp4_ensure_module(st, errcode, errbuf, errsz)) return -1;
    RtMxfp4State *ms = (RtMxfp4State *)st->mxfp4_state;
    CUdeviceptr pq = q->dev_ptr, pkc = kc->dev_ptr, pvc = vc->dev_ptr, psk = sinks->dev_ptr;
    CUdeviceptr psl = sl->dev_ptr, po = out->dev_ptr;
    CUdeviceptr pso = so ? so->dev_ptr : 0, psml = sml ? sml->dev_ptr : 0;
    uint32_t uB = (uint32_t)B, uCap = (uint32_t)cap, uHq = (uint32_t)Hq, uHkv = (uint32_t)Hkv;
    uint32_t uD = (uint32_t)D, uW = (uint32_t)win, uSp = (uint32_t)nsp;
    void *p1[] = {&pq, &pkc, &pvc, &psk, &psl, &po, &pso, &psml, &uB, &uCap, &uHq, &uHkv, &uD, &uW, &uSp};
    if (rt_mx_launch(st, ms->fn_sink_decode, (unsigned)nsp, (unsigned)Hkv, (unsigned)B, 256u,
                     p1, errcode, errbuf, errsz) < 0) return -1;
    if (nsp > 1) {
        void *p2[] = {&pso, &psml, &psk, &po, &uB, &uHq, &uD, &uSp};
        return rt_mx_launch(st, ms->fn_sink_reduce, (unsigned)Hq, (unsigned)B, 1u, 32u,
                            p2, errcode, errbuf, errsz);
    }
    return 1;
}

/* MXFP4_MOE_ROUTE_GROUP logits topk_e topk_w tok_ids slot_ids weights task_exp task_start task_cnt num_tasks M E K_top tile_m */
static int rt_mx_moe_route(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *lg, *tke, *tkw, *tids, *sids, *wts, *texp, *tst, *tcnt, *nt;
    int M = 0, E = 0, Kt = 0, tm = 0;
    if (!rt_mx_slot(st, a[0], false, &lg) || !rt_mx_slot(st, a[1], false, &tke) ||
        !rt_mx_slot(st, a[2], false, &tkw) || !rt_mx_slot(st, a[3], false, &tids) ||
        !rt_mx_slot(st, a[4], false, &sids) || !rt_mx_slot(st, a[5], false, &wts) ||
        !rt_mx_slot(st, a[6], false, &texp) || !rt_mx_slot(st, a[7], false, &tst) ||
        !rt_mx_slot(st, a[8], false, &tcnt) || !rt_mx_slot(st, a[9], false, &nt) ||
        !rt_parse_int(a[10], &M) || !rt_parse_int(a[11], &E) ||
        !rt_parse_int(a[12], &Kt) || !rt_parse_int(a[13], &tm)) {
        RT_MX_ERR("ERR_INVALID_ARG", "MXFP4_MOE_ROUTE_GROUP bad arguments");
        return -1;
    }
    if (M < 1 || E < 1 || E > 256 || Kt < 1 || Kt > 8 || Kt > E || !((tm >= 1 && tm <= 16) || tm == 32)) {
        RT_MX_ERR("ERR_INVALID_ARG", "MXFP4_MOE_ROUTE_GROUP requires M>=1, 1<=E<=256, 1<=K_top<=min(8,E), tile_m in 1..16 or 32");
        return -1;
    }
    uint64_t me = 0, mk = 0;
    if (!rt_mx_mul2((uint64_t)M, (uint64_t)E, &me) || !rt_mx_mul2((uint64_t)M, (uint64_t)Kt, &mk) ||
        mk > 0x7fffffffULL) {
        RT_MX_ERR("ERR_INVALID_ARG", "MXFP4_MOE_ROUTE_GROUP size overflow");
        return -1;
    }
    bool is_f32 = (lg->dtype == DT_F32);
    if ((!is_f32 && lg->dtype != DT_BF16) || !rt_mx_fits(lg, is_f32 ? DT_F32 : DT_BF16, me, is_f32 ? 4u : 2u) ||
        !rt_mx_fits(tke, DT_I32, mk, 4u) || !rt_mx_fits(tkw, DT_F32, mk, 4u) ||
        !rt_mx_fits(tids, DT_I32, mk, 4u) || !rt_mx_fits(sids, DT_I32, mk, 4u) ||
        !rt_mx_fits(wts, DT_F32, mk, 4u) || !rt_mx_fits(texp, DT_I32, mk, 4u) ||
        !rt_mx_fits(tst, DT_I32, mk, 4u) || !rt_mx_fits(tcnt, DT_I32, mk, 4u) ||
        !rt_mx_fits(nt, DT_I32, 1u, 4u)) {
        RT_MX_ERR("ERR_INVALID_ARG", "MXFP4_MOE_ROUTE_GROUP buffer dtype/size mismatch");
        return -1;
    }
    const RtSlot *outs[] = {tke, tkw, tids, sids, wts, texp, tst, tcnt, nt};
    for (size_t i = 0; i < 9; ++i) {
        if (rt_mx_overlap(lg, outs[i])) {
            RT_MX_ERR("ERR_INVALID_ARG", "MXFP4_MOE_ROUTE_GROUP output overlaps logits");
            return -1;
        }
        for (size_t j = i + 1; j < 9; ++j) {
            if (rt_mx_overlap(outs[i], outs[j])) {
                RT_MX_ERR("ERR_INVALID_ARG", "MXFP4_MOE_ROUTE_GROUP outputs overlap each other");
                return -1;
            }
        }
    }
    if (!rt_mxfp4_ensure_module(st, errcode, errbuf, errsz)) return -1;
    RtMxfp4State *ms = (RtMxfp4State *)st->mxfp4_state;
    CUdeviceptr plg = lg->dev_ptr, ptke = tke->dev_ptr, ptkw = tkw->dev_ptr;
    CUdeviceptr ptids = tids->dev_ptr, psids = sids->dev_ptr, pwts = wts->dev_ptr;
    CUdeviceptr ptexp = texp->dev_ptr, ptst = tst->dev_ptr, ptcnt = tcnt->dev_ptr, pnt = nt->dev_ptr;
    uint32_t uM = (uint32_t)M, uE = (uint32_t)E, uK = (uint32_t)Kt, uTm = (uint32_t)tm, uF = is_f32 ? 1u : 0u;
    void *params[] = {&plg, &ptke, &ptkw, &ptids, &psids, &pwts, &ptexp, &ptst, &ptcnt, &pnt,
                      &uM, &uE, &uK, &uTm, &uF};
    rt_mx_record_tile_m(ms, ptcnt, tm, (uint32_t)E, (uint32_t)mk);
    if (M == 1 && E <= 256 && Kt <= 8) {
        return rt_mx_launch(st, ms->fn_moe_route_m1, 1u, 1u, 1u, 32u, params, errcode, errbuf, errsz);
    }
    return rt_mx_launch(st, ms->fn_moe_route, 1u, 1u, 1u, 1024u, params, errcode, errbuf, errsz);
}

/* MXFP4_MOE_GATE_UP_SWIGLU x blocks scales bias tok_ids slot_ids task_exp task_start task_cnt num_tasks out max_tasks E I K alpha limit */
static int rt_mx_moe_gate_up(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *x, *blks, *sc, *bias, *tids, *sids, *texp, *tst, *tcnt, *nt, *out;
    int max_tasks = 0, E = 0, I = 0, K = 0;
    double alpha = 0.0, limit = 0.0;
    if (!rt_mx_slot(st, a[0], false, &x) || !rt_mx_slot(st, a[1], false, &blks) ||
        !rt_mx_slot(st, a[2], false, &sc) || !rt_mx_slot(st, a[3], false, &bias) ||
        !rt_mx_slot(st, a[4], false, &tids) || !rt_mx_slot(st, a[5], false, &sids) ||
        !rt_mx_slot(st, a[6], false, &texp) || !rt_mx_slot(st, a[7], false, &tst) ||
        !rt_mx_slot(st, a[8], false, &tcnt) || !rt_mx_slot(st, a[9], false, &nt) ||
        !rt_mx_slot(st, a[10], false, &out) ||
        !rt_parse_int(a[11], &max_tasks) || !rt_parse_int(a[12], &E) ||
        !rt_parse_int(a[13], &I) || !rt_parse_int(a[14], &K) ||
        !rt_mx_parse_f64(a[15], &alpha) || !rt_mx_parse_f64(a[16], &limit)) {
        RT_MX_ERR("ERR_INVALID_ARG", "MXFP4_MOE_GATE_UP_SWIGLU bad arguments");
        return -1;
    }
    if (max_tasks < 1 || max_tasks > 65535 || E < 1 || E > 256 || I < 1 || K < 32 || (K & 31) != 0 ||
        !isfinite(alpha) || !isfinite((float)alpha) || !isfinite(limit) || limit <= 0.0 ||
        !isfinite((float)limit) || (float)limit <= 0.0f) {
        RT_MX_ERR("ERR_INVALID_ARG", "MXFP4_MOE_GATE_UP_SWIGLU invalid dimensions or alpha/limit");
        return -1;
    }
    uint64_t two_i = 0, blk_need = 0, sc_need = 0, b_need = 0, out_need = 0;
    if (!rt_mx_mul2(2ULL, (uint64_t)I, &two_i) ||
        !rt_mx_mul3((uint64_t)E, two_i, (uint64_t)(K >> 1), &blk_need) ||
        !rt_mx_mul3((uint64_t)E, two_i, (uint64_t)(K >> 5), &sc_need) ||
        !rt_mx_mul2((uint64_t)E, two_i, &b_need) ||
        !rt_mx_mul2((uint64_t)max_tasks, (uint64_t)I, &out_need)) {
        RT_MX_ERR("ERR_INVALID_ARG", "MXFP4_MOE_GATE_UP_SWIGLU size overflow");
        return -1;
    }
    if (!rt_mx_fits(x, DT_BF16, (uint64_t)K, 16u) || !rt_mx_fits(blks, DT_U8, blk_need, 16u) ||
        !rt_mx_fits(sc, DT_U8, sc_need, 1u) || !rt_mx_fits(bias, DT_BF16, b_need, 2u) ||
        !rt_mx_fits(tids, DT_I32, (uint64_t)max_tasks, 4u) || !rt_mx_fits(sids, DT_I32, (uint64_t)max_tasks, 4u) ||
        !rt_mx_fits(texp, DT_I32, (uint64_t)max_tasks, 4u) || !rt_mx_fits(tst, DT_I32, (uint64_t)max_tasks, 4u) ||
        !rt_mx_fits(tcnt, DT_I32, (uint64_t)max_tasks, 4u) || !rt_mx_fits(nt, DT_I32, 1u, 4u) ||
        !rt_mx_fits(out, DT_BF16, out_need, 2u)) {
        RT_MX_ERR("ERR_INVALID_ARG", "MXFP4_MOE_GATE_UP_SWIGLU buffer dtype/size/alignment mismatch");
        return -1;
    }
    const RtSlot *ins[] = {x, blks, sc, bias, tids, sids, texp, tst, tcnt, nt};
    for (size_t i = 0; i < 10; ++i) {
        if (rt_mx_overlap(out, ins[i])) {
            RT_MX_ERR("ERR_INVALID_ARG", "MXFP4_MOE_GATE_UP_SWIGLU out overlaps input");
            return -1;
        }
    }
    if (!rt_mxfp4_ensure_module(st, errcode, errbuf, errsz)) return -1;
    RtMxfp4State *ms = (RtMxfp4State *)st->mxfp4_state;
    CUdeviceptr px = x->dev_ptr, pb = blks->dev_ptr, ps = sc->dev_ptr, pbi = bias->dev_ptr;
    CUdeviceptr ptids = tids->dev_ptr, psids = sids->dev_ptr, ptexp = texp->dev_ptr;
    CUdeviceptr ptst = tst->dev_ptr, ptcnt = tcnt->dev_ptr, pnt = nt->dev_ptr, po = out->dev_ptr;
    uint32_t uE = (uint32_t)E, uI = (uint32_t)I, uK = (uint32_t)K, uMT = (uint32_t)max_tasks;
    uint64_t xr = (uint64_t)x->numel / (uint64_t)K;
    uint32_t uXR = (uint32_t)(xr > 0xffffffffULL ? 0xffffffffu : xr);
    float fAlpha = (float)alpha, fLim = (float)limit;
    void *params[] = {&px, &pb, &ps, &pbi, &ptids, &psids, &ptexp, &ptst, &ptcnt, &pnt, &po,
                      &uE, &uI, &uK, &uMT, &uXR, &fAlpha, &fLim};
    int tm = rt_mx_recorded_tm(ms, ptcnt, (uint32_t)E, (uint32_t)max_tasks);
    if (tm == 0) {
        RT_MX_ERR("ERR_INVALID_ARG", "MXFP4_MOE_GATE_UP_SWIGLU requires matching MXFP4_MOE_ROUTE_GROUP on task_cnt");
        return -1;
    }
    uint64_t gy_ub = (uint64_t)E + ((uint64_t)max_tasks / (uint64_t)tm);
    if (gy_ub > (uint64_t)max_tasks) gy_ub = (uint64_t)max_tasks;
    if (max_tasks <= 8 && K <= 4096) {
        unsigned gx_b1 = (unsigned)(((uint64_t)I + 3ULL) / 4ULL);
        return rt_mx_launch(st, ms->fn_moe_gu_b1, gx_b1, (unsigned)gy_ub, 1u, 128u, params, errcode, errbuf, errsz);
    }
    unsigned gx = (tm == 32)
        ? (unsigned)(((uint64_t)I + 127ULL) / 128ULL)
        : (unsigned)(((uint64_t)I + 31ULL) / 32ULL);
    CUfunction fn_gu = (tm == 32) ? ms->fn_moe_gu_hybrid_m32 : ms->fn_moe_gu_hybrid_m16;
    return rt_mx_launch(st, fn_gu, gx, (unsigned)gy_ub, 1u, 256u, params, errcode, errbuf, errsz);
}

/* MXFP4_MOE_DOWN act blocks scales bias slot_ids weights task_exp task_start task_cnt num_tasks out_slots max_tasks E N K */
static int rt_mx_moe_down(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *act, *blks, *sc, *bias, *sids, *wts, *texp, *tst, *tcnt, *nt, *out;
    int max_tasks = 0, E = 0, N = 0, K = 0;
    if (!rt_mx_slot(st, a[0], false, &act) || !rt_mx_slot(st, a[1], false, &blks) ||
        !rt_mx_slot(st, a[2], false, &sc) || !rt_mx_slot(st, a[3], false, &bias) ||
        !rt_mx_slot(st, a[4], false, &sids) || !rt_mx_slot(st, a[5], false, &wts) ||
        !rt_mx_slot(st, a[6], false, &texp) || !rt_mx_slot(st, a[7], false, &tst) ||
        !rt_mx_slot(st, a[8], false, &tcnt) || !rt_mx_slot(st, a[9], false, &nt) ||
        !rt_mx_slot(st, a[10], false, &out) ||
        !rt_parse_int(a[11], &max_tasks) || !rt_parse_int(a[12], &E) ||
        !rt_parse_int(a[13], &N) || !rt_parse_int(a[14], &K)) {
        RT_MX_ERR("ERR_INVALID_ARG", "MXFP4_MOE_DOWN bad arguments");
        return -1;
    }
    if (max_tasks < 1 || max_tasks > 65535 || E < 1 || E > 256 || N < 1 || K < 32 || (K & 31) != 0) {
        RT_MX_ERR("ERR_INVALID_ARG", "MXFP4_MOE_DOWN invalid dimensions");
        return -1;
    }
    uint64_t blk_need = 0, sc_need = 0, b_need = 0, act_need = 0, out_need = 0;
    if (!rt_mx_mul3((uint64_t)E, (uint64_t)N, (uint64_t)(K >> 1), &blk_need) ||
        !rt_mx_mul3((uint64_t)E, (uint64_t)N, (uint64_t)(K >> 5), &sc_need) ||
        !rt_mx_mul2((uint64_t)E, (uint64_t)N, &b_need) ||
        !rt_mx_mul2((uint64_t)max_tasks, (uint64_t)K, &act_need) ||
        !rt_mx_mul2((uint64_t)max_tasks, (uint64_t)N, &out_need)) {
        RT_MX_ERR("ERR_INVALID_ARG", "MXFP4_MOE_DOWN size overflow");
        return -1;
    }
    if (!rt_mx_fits(act, DT_BF16, act_need, 16u) || !rt_mx_fits(blks, DT_U8, blk_need, 16u) ||
        !rt_mx_fits(sc, DT_U8, sc_need, 1u) || !rt_mx_fits(bias, DT_BF16, b_need, 2u) ||
        !rt_mx_fits(sids, DT_I32, (uint64_t)max_tasks, 4u) || !rt_mx_fits(wts, DT_F32, (uint64_t)max_tasks, 4u) ||
        !rt_mx_fits(texp, DT_I32, (uint64_t)max_tasks, 4u) || !rt_mx_fits(tst, DT_I32, (uint64_t)max_tasks, 4u) ||
        !rt_mx_fits(tcnt, DT_I32, (uint64_t)max_tasks, 4u) || !rt_mx_fits(nt, DT_I32, 1u, 4u) ||
        !rt_mx_fits(out, DT_F32, out_need, 4u)) {
        RT_MX_ERR("ERR_INVALID_ARG", "MXFP4_MOE_DOWN buffer dtype/size/alignment mismatch");
        return -1;
    }
    const RtSlot *ins[] = {act, blks, sc, bias, sids, wts, texp, tst, tcnt, nt};
    for (size_t i = 0; i < 10; ++i) {
        if (rt_mx_overlap(out, ins[i])) {
            RT_MX_ERR("ERR_INVALID_ARG", "MXFP4_MOE_DOWN out overlaps input");
            return -1;
        }
    }
    if (!rt_mxfp4_ensure_module(st, errcode, errbuf, errsz)) return -1;
    RtMxfp4State *ms = (RtMxfp4State *)st->mxfp4_state;
    CUdeviceptr pa = act->dev_ptr, pb = blks->dev_ptr, ps = sc->dev_ptr, pbi = bias->dev_ptr;
    CUdeviceptr psids = sids->dev_ptr, pwts = wts->dev_ptr, ptexp = texp->dev_ptr;
    CUdeviceptr ptst = tst->dev_ptr, ptcnt = tcnt->dev_ptr, pnt = nt->dev_ptr, po = out->dev_ptr;
    uint32_t uE = (uint32_t)E, uN = (uint32_t)N, uK = (uint32_t)K, uMT = (uint32_t)max_tasks;
    void *params[] = {&pa, &pb, &ps, &pbi, &psids, &pwts, &ptexp, &ptst, &ptcnt, &pnt, &po, &uE, &uN, &uK, &uMT};
    int tm = rt_mx_recorded_tm(ms, ptcnt, (uint32_t)E, (uint32_t)max_tasks);
    if (tm == 0) {
        RT_MX_ERR("ERR_INVALID_ARG", "MXFP4_MOE_DOWN requires matching MXFP4_MOE_ROUTE_GROUP on task_cnt");
        return -1;
    }
    uint64_t gy_ub = (uint64_t)E + ((uint64_t)max_tasks / (uint64_t)tm);
    if (gy_ub > (uint64_t)max_tasks) gy_ub = (uint64_t)max_tasks;
    if (max_tasks <= 8 && K <= 4096) {
        unsigned gx_b1 = (unsigned)(((uint64_t)N + 7ULL) / 8ULL);
        return rt_mx_launch(st, ms->fn_moe_down_b1, gx_b1, (unsigned)gy_ub, 1u, 128u, params, errcode, errbuf, errsz);
    }
    unsigned gx = (tm == 32)
        ? (unsigned)(((uint64_t)N + 255ULL) / 256ULL)
        : (unsigned)(((uint64_t)N + 63ULL) / 64ULL);
    CUfunction fn_dn = (tm == 32) ? ms->fn_moe_down_hybrid_m32 : ms->fn_moe_down_hybrid_m16;
    return rt_mx_launch(st, fn_dn, gx, (unsigned)gy_ub, 1u, 256u, params, errcode, errbuf, errsz);
}

/* MXFP4_MOE_COMBINE_ADD h out_slots M K_top D */
static int rt_mx_moe_combine(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *h, *os;
    int M = 0, Kt = 0, D = 0;
    if (!rt_mx_slot(st, a[0], false, &h) || !rt_mx_slot(st, a[1], false, &os) ||
        !rt_parse_int(a[2], &M) || !rt_parse_int(a[3], &Kt) || !rt_parse_int(a[4], &D) ||
        M < 1 || Kt < 1 || Kt > 8 || D < 1) {
        RT_MX_ERR("ERR_INVALID_ARG", "MXFP4_MOE_COMBINE_ADD bad arguments");
        return -1;
    }
    uint64_t md = 0, mkd = 0;
    if (!rt_mx_mul2((uint64_t)M, (uint64_t)D, &md) || !rt_mx_mul2(md, (uint64_t)Kt, &mkd) ||
        !rt_mx_fits(h, DT_BF16, md, 2u) || !rt_mx_fits(os, DT_F32, mkd, 4u) || rt_mx_overlap(h, os)) {
        RT_MX_ERR("ERR_INVALID_ARG", "MXFP4_MOE_COMBINE_ADD buffer dtype/size/alias mismatch");
        return -1;
    }
    if (!rt_mxfp4_ensure_module(st, errcode, errbuf, errsz)) return -1;
    RtMxfp4State *ms = (RtMxfp4State *)st->mxfp4_state;
    CUdeviceptr ph = h->dev_ptr, pos = os->dev_ptr;
    uint32_t uM = (uint32_t)M, uK = (uint32_t)Kt, uD = (uint32_t)D;
    void *params[] = {&ph, &pos, &uM, &uK, &uD};
    uint64_t gx64 = (md + 255ULL) / 256ULL;
    if (gx64 == 0u || gx64 > 0x7fffffffULL) {
        RT_MX_ERR("ERR_INVALID_ARG", "MXFP4_MOE_COMBINE_ADD grid overflow");
        return -1;
    }
    return rt_mx_launch(st, ms->fn_moe_combine, (unsigned)gx64, 1u, 1u, 256u, params, errcode, errbuf, errsz);
}

/* MXFP4_MOE_COMBINE_RMSNORM h out_slots weight out M K_top D eps */
static int rt_mx_moe_combine_rmsnorm(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *h, *os, *w, *out;
    int M = 0, Kt = 0, D = 0;
    double eps = 0.0;
    if (!rt_mx_slot(st, a[0], false, &h) || !rt_mx_slot(st, a[1], false, &os) ||
        !rt_mx_slot(st, a[2], false, &w) || !rt_mx_slot(st, a[3], false, &out) ||
        !rt_parse_int(a[4], &M) || !rt_parse_int(a[5], &Kt) || !rt_parse_int(a[6], &D) ||
        !rt_mx_parse_f64(a[7], &eps) ||
        M < 1 || Kt < 1 || Kt > 8 || D < 1 || !isfinite(eps) || eps < 0.0 || !isfinite((float)eps) || (float)eps < 0.0f) {
        RT_MX_ERR("ERR_INVALID_ARG", "MXFP4_MOE_COMBINE_RMSNORM bad arguments");
        return -1;
    }
    uint64_t md = 0, mkd = 0;
    if (!rt_mx_mul2((uint64_t)M, (uint64_t)D, &md) || !rt_mx_mul2(md, (uint64_t)Kt, &mkd) ||
        !rt_mx_fits(h, DT_BF16, md, 2u) || !rt_mx_fits(os, DT_F32, mkd, 4u) ||
        !rt_mx_fits(w, DT_BF16, (uint64_t)D, 2u) || !rt_mx_fits(out, DT_BF16, md, 2u) ||
        rt_mx_overlap(h, os) || rt_mx_overlap(h, w) || rt_mx_overlap(out, h) || rt_mx_overlap(out, os) || rt_mx_overlap(out, w)) {
        RT_MX_ERR("ERR_INVALID_ARG", "MXFP4_MOE_COMBINE_RMSNORM buffer dtype/size/alias mismatch");
        return -1;
    }
    if (!rt_mxfp4_ensure_module(st, errcode, errbuf, errsz)) return -1;
    RtMxfp4State *ms = (RtMxfp4State *)st->mxfp4_state;
    CUdeviceptr ph = h->dev_ptr, pos = os->dev_ptr, pw = w->dev_ptr, po = out->dev_ptr;
    uint32_t uM = (uint32_t)M, uK = (uint32_t)Kt, uD = (uint32_t)D;
    float fEps = (float)eps;
    void *params[] = {&ph, &pos, &pw, &po, &uM, &uK, &uD, &fEps};
    return rt_mx_launch(st, ms->fn_moe_combine_rmsnorm, (unsigned)M, 1u, 1u, 256u, params, errcode, errbuf, errsz);
}

/* MXFP4_ADD_RMSNORM h delta weight out M D eps */
static int rt_mx_add_rmsnorm(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *h, *delta, *w, *out;
    int M = 0, D = 0;
    double eps = 0.0;
    if (!rt_mx_slot(st, a[0], false, &h) || !rt_mx_slot(st, a[1], true, &delta) ||
        !rt_mx_slot(st, a[2], false, &w) || !rt_mx_slot(st, a[3], false, &out) ||
        !rt_parse_int(a[4], &M) || !rt_parse_int(a[5], &D) || !rt_mx_parse_f64(a[6], &eps) ||
        M < 1 || D < 1 || !isfinite(eps) || eps < 0.0 || !isfinite((float)eps) || (float)eps < 0.0f) {
        RT_MX_ERR("ERR_INVALID_ARG", "MXFP4_ADD_RMSNORM bad arguments");
        return -1;
    }
    uint64_t md = 0;
    if (!rt_mx_mul2((uint64_t)M, (uint64_t)D, &md) ||
        !rt_mx_fits(h, DT_BF16, md, 2u) || (delta && !rt_mx_fits(delta, DT_BF16, md, 2u)) ||
        !rt_mx_fits(w, DT_BF16, (uint64_t)D, 2u) || !rt_mx_fits(out, DT_BF16, md, 2u) ||
        rt_mx_overlap(out, h) || rt_mx_overlap(out, w) ||
        (delta && (rt_mx_overlap(h, delta) || rt_mx_overlap(h, w) || rt_mx_overlap(out, delta)))) {
        RT_MX_ERR("ERR_INVALID_ARG", "MXFP4_ADD_RMSNORM buffer dtype/size/alias mismatch");
        return -1;
    }
    if (!rt_mxfp4_ensure_module(st, errcode, errbuf, errsz)) return -1;
    RtMxfp4State *ms = (RtMxfp4State *)st->mxfp4_state;
    CUdeviceptr ph = h->dev_ptr, pd = delta ? delta->dev_ptr : 0, pw = w->dev_ptr, po = out->dev_ptr;
    uint32_t uM = (uint32_t)M, uD = (uint32_t)D;
    float fEps = (float)eps;
    void *params[] = {&ph, &pd, &pw, &po, &uM, &uD, &fEps};
    return rt_mx_launch(st, ms->fn_add_rmsnorm, (unsigned)M, 1u, 1u, 256u, params, errcode, errbuf, errsz);
}

/* MXFP4_STEP_PREP positions seq_lens B */
static int rt_mx_step_prep(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *pos, *sl;
    int B = 0;
    if (!rt_mx_slot(st, a[0], false, &pos) || !rt_mx_slot(st, a[1], false, &sl) ||
        !rt_parse_int(a[2], &B) || B < 1 ||
        !rt_mx_fits(pos, DT_I32, (uint64_t)B, 4u) || !rt_mx_fits(sl, DT_I32, (uint64_t)B, 4u) || rt_mx_overlap(pos, sl)) {
        RT_MX_ERR("ERR_INVALID_ARG", "MXFP4_STEP_PREP expects distinct i32 positions[B] seq_lens[B] B>=1");
        return -1;
    }
    if (!rt_mxfp4_ensure_module(st, errcode, errbuf, errsz)) return -1;
    RtMxfp4State *ms = (RtMxfp4State *)st->mxfp4_state;
    CUdeviceptr pp = pos->dev_ptr, psl = sl->dev_ptr;
    uint32_t uB = (uint32_t)B;
    void *params[] = {&pp, &psl, &uB};
    unsigned gx = (unsigned)(((uint64_t)B + 63ULL) / 64ULL);
    return rt_mx_launch(st, ms->fn_step_prep, gx, 1u, 1u, 64u, params, errcode, errbuf, errsz);
}

/* MXFP4_BF16_GEMV_BIAS x weight bias out M N K */
static int rt_mx_bf16_gemv(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *x, *w, *bias, *out;
    int M = 0, N = 0, K = 0;
    if (!rt_mx_slot(st, a[0], false, &x) || !rt_mx_slot(st, a[1], false, &w) ||
        !rt_mx_slot(st, a[2], true, &bias) || !rt_mx_slot(st, a[3], false, &out) ||
        !rt_parse_int(a[4], &M) || !rt_parse_int(a[5], &N) || !rt_parse_int(a[6], &K) ||
        M < 1 || M > 4 || N < 1 || K < 8 || (K & 7) != 0) {
        RT_MX_ERR("ERR_INVALID_ARG", "MXFP4_BF16_GEMV_BIAS expects 1<=M<=4, N>=1, K>=8 (%%8==0)");
        return -1;
    }
    uint64_t mk = 0, nk = 0, mn = 0;
    if (!rt_mx_mul2((uint64_t)M, (uint64_t)K, &mk) ||
        !rt_mx_mul2((uint64_t)N, (uint64_t)K, &nk) ||
        !rt_mx_mul2((uint64_t)M, (uint64_t)N, &mn) ||
        !rt_mx_fits(x, DT_BF16, mk, 16u) || !rt_mx_fits(w, DT_BF16, nk, 16u) ||
        (bias && !rt_mx_fits(bias, DT_BF16, (uint64_t)N, 2u)) || !rt_mx_fits(out, DT_BF16, mn, 2u) ||
        rt_mx_overlap(out, x) || rt_mx_overlap(out, w) || (bias && rt_mx_overlap(out, bias))) {
        RT_MX_ERR("ERR_INVALID_ARG", "MXFP4_BF16_GEMV_BIAS buffer dtype/size/alignment/alias mismatch");
        return -1;
    }
    if (!rt_mxfp4_ensure_module(st, errcode, errbuf, errsz)) return -1;
    RtMxfp4State *ms = (RtMxfp4State *)st->mxfp4_state;
    CUdeviceptr px = x->dev_ptr, pw = w->dev_ptr, pb = bias ? bias->dev_ptr : 0, po = out->dev_ptr;
    uint32_t uM = (uint32_t)M, uN = (uint32_t)N, uK = (uint32_t)K;
    void *params[] = {&px, &pw, &pb, &po, &uM, &uN, &uK};
    unsigned gx = (unsigned)(((uint64_t)N + 3ULL) / 4ULL);
    return rt_mx_launch(st, ms->fn_bf16_gemv, gx, 1u, 1u, 128u, params, errcode, errbuf, errsz);
}


/* MXFP4_SLICE_LAST src dst B S D */
static int rt_mx_slice_last(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *src, *dst;
    int B = 0, S = 0, D = 0;
    if (!rt_mx_slot(st, a[0], false, &src) || !rt_mx_slot(st, a[1], false, &dst) ||
        !rt_parse_int(a[2], &B) || !rt_parse_int(a[3], &S) || !rt_parse_int(a[4], &D) ||
        B < 1 || S < 1 || D < 1) {
        RT_MX_ERR("ERR_INVALID_ARG", "MXFP4_SLICE_LAST expects src dst B>=1 S>=1 D>=1");
        return -1;
    }
    uint64_t src_need = 0, dst_need = 0;
    if (!rt_mx_mul3((uint64_t)B, (uint64_t)S, (uint64_t)D, &src_need) ||
        !rt_mx_mul2((uint64_t)B, (uint64_t)D, &dst_need) ||
        !rt_mx_fits(src, DT_BF16, src_need, 2u) || !rt_mx_fits(dst, DT_BF16, dst_need, 2u) ||
        rt_mx_overlap(src, dst)) {
        RT_MX_ERR("ERR_INVALID_ARG", "MXFP4_SLICE_LAST buffer dtype/size/alias mismatch");
        return -1;
    }
    if (!rt_mxfp4_ensure_module(st, errcode, errbuf, errsz)) return -1;
    RtMxfp4State *ms = (RtMxfp4State *)st->mxfp4_state;
    CUdeviceptr ps = src->dev_ptr, pd = dst->dev_ptr;
    uint32_t uB = (uint32_t)B, uS = (uint32_t)S, uD = (uint32_t)D;
    void *params[] = {&ps, &pd, &uB, &uS, &uD};
    uint64_t gx = (dst_need + 255ULL) / 256ULL;
    if (gx == 0u || gx > 0x7fffffffULL) {
        RT_MX_ERR("ERR_INVALID_ARG", "MXFP4_SLICE_LAST grid overflow");
        return -1;
    }
    return rt_mx_launch(st, ms->fn_slice_last, (unsigned)gx, 1u, 1u, 256u, params, errcode, errbuf, errsz);
}

/* Returns 1 handled OK, -1 handled error, 0 not an MXFP4_ verb. */
static int rt_cuda_mxfp4_try_dispatch(RtState *st, const char *verb, char **toks, int ntoks,
                                      char *payload, size_t psz, char *errcode, char *errbuf, size_t errsz) {
    if (strncmp(verb, "MXFP4_", 6) != 0) return 0;
    (void)psz;
    if (payload) payload[0] = '\0';
    static const struct { const char *name; int nargs; } verbs[] = {
        {"MXFP4_PREPARE", 0},
        {"MXFP4_DEQUANT_BF16", 5},
        {"MXFP4_ROPE_YARN", 9},
        {"MXFP4_QKV_ROPE_KV", 14},
        {"MXFP4_SINK_ATTN_PREFILL", 13},
        {"MXFP4_SINK_ATTN_DECODE", 15},
        {"MXFP4_MOE_ROUTE_GROUP", 14},
        {"MXFP4_MOE_GATE_UP_SWIGLU", 17},
        {"MXFP4_MOE_DOWN", 15},
        {"MXFP4_MOE_COMBINE_ADD", 5},
        {"MXFP4_MOE_COMBINE_RMSNORM", 8},
        {"MXFP4_ADD_RMSNORM", 7},
        {"MXFP4_STEP_PREP", 3},
        {"MXFP4_BF16_GEMV_BIAS", 7},
        {"MXFP4_SLICE_LAST", 5},
    };
    int vi = -1;
    for (int i = 0; i < (int)(sizeof(verbs) / sizeof(verbs[0])); ++i) {
        if (strcmp(verb, verbs[i].name) == 0) { vi = i; break; }
    }
    if (vi < 0) {
        RT_MX_ERR("ERR_PARSE", "unknown MXFP4 verb");
        return -1;
    }
    if (ntoks != 3 + verbs[vi].nargs) {
        RT_MX_ERR("ERR_PARSE", "%s expects %d arguments", verb, verbs[vi].nargs);
        return -1;
    }
    if (!rt_mxfp4_supported(st)) {
        RT_MX_ERR("ERR_UNSUPPORTED", "MXFP4 kernels require a real NVIDIA CUDA device with sm_80 or newer");
        return -1;
    }
    char **a = toks + 3;
    switch (vi) {
        case 0:  return rt_mxfp4_ensure_module(st, errcode, errbuf, errsz) ? 1 : -1;
        case 1:  return rt_mx_dequant(st, a, errcode, errbuf, errsz);
        case 2:  return rt_mx_rope_yarn(st, a, errcode, errbuf, errsz);
        case 3:  return rt_mx_qkv_rope_kv(st, a, errcode, errbuf, errsz);
        case 4:  return rt_mx_sink_prefill(st, a, errcode, errbuf, errsz);
        case 5:  return rt_mx_sink_decode(st, a, errcode, errbuf, errsz);
        case 6:  return rt_mx_moe_route(st, a, errcode, errbuf, errsz);
        case 7:  return rt_mx_moe_gate_up(st, a, errcode, errbuf, errsz);
        case 8:  return rt_mx_moe_down(st, a, errcode, errbuf, errsz);
        case 9:  return rt_mx_moe_combine(st, a, errcode, errbuf, errsz);
        case 10: return rt_mx_moe_combine_rmsnorm(st, a, errcode, errbuf, errsz);
        case 11: return rt_mx_add_rmsnorm(st, a, errcode, errbuf, errsz);
        case 12: return rt_mx_step_prep(st, a, errcode, errbuf, errsz);
        case 13: return rt_mx_bf16_gemv(st, a, errcode, errbuf, errsz);
        default: return rt_mx_slice_last(st, a, errcode, errbuf, errsz);
    }
}

#endif /* ALIEN_ML_RT_CUDA_MXFP4_H */
