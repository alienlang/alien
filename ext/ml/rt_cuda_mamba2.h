#ifndef ALIEN_ML_RT_CUDA_MAMBA2_H
#define ALIEN_ML_RT_CUDA_MAMBA2_H

/* -------------------------------------------------------------------------
 * Native Mamba-2 Structured State Space (SSD) & Hybrid Serving Kernels:
 *   M2_PREPARE
 *   M2_CONV1D_SILU_PREFILL proj conv_w conv_b conv_state out B S C_conv proj_stride xbc_off has_init
 *   M2_CONV1D_SILU_STEP    proj conv_w conv_b conv_state out B C_conv proj_stride xbc_off
 *   M2_SSD_SCAN_PREFILL    xbc proj A_log dt_bias D_w ssm_state out_y B S H P N G proj_stride dt_off init_zero
 *   M2_GROUP_RMSNORM_GATED y z_src norm_w out M D_in n_groups z_stride z_off eps
 *   M2_SSD_STEP            xbc proj A_log dt_bias D_w norm_w ssm_state out ws sem B H P N G proj_stride z_off dt_off eps
 *   M2_RELU2_BF16          x out numel
 *   M2_NOPE_KV_WRITE_BF16  qkv slot_mapping q_out k_cache v_cache B Hq Hkv D block_size
 *   M2_NOPE_PREFILL_QKV_BF16 qkv slot_mapping q_bhsd k_bhsd v_bhsd k_cache v_cache B S Hq Hkv D block_size
 *   M2_BHSD_TO_BSD_BF16    src dst B H S D
 *   M2_STEP_PREP           ctx bt slots attn B mbps err
 *   M2_BF16_GEMV           x w out N K
 *
 * All launch verbs are stream-ordered and CUDA-Graph capturable once M2_PREPARE
 * has loaded RT_M2_PTX. Pure-Alien PTX emitted into build-time overlay
 * rt_cuda_mamba2_ptx.h by ext/ml/kernels/emit_ml_ptx.aln
 * (source: ext/ml/kernels/emit_mamba2.aln; 13 .visible .entry kernels,
 * PTX 7.0 sm_80, 0 .local, 0 spills, 0 B stack).
 * ------------------------------------------------------------------------- */

#include "rt_common.h"
#include <float.h>

#ifdef ALIEN_ML_HAVE_GENERATED_PTX
#include "rt_cuda_mamba2_ptx.h"
#endif

/* ---------------------------------------------------------------------------
 * Host-side validation & launch dispatch
 * ------------------------------------------------------------------------- */
enum {
    RT_M2_FN_CONV_PREFILL_Z0 = 0,
    RT_M2_FN_CONV_PREFILL_INIT,
    RT_M2_FN_CONV_STEP,
    RT_M2_FN_SSD_PREFILL,
    RT_M2_FN_GROUP_RMSNORM,
    RT_M2_FN_SSD_STEP_DIRECT,
    RT_M2_FN_SSD_STEP_SPLIT,
    RT_M2_FN_RELU2_BF16,
    RT_M2_FN_NOPE_KV_WRITE,
    RT_M2_FN_NOPE_PREFILL_QKV,
    RT_M2_FN_BHSD_TO_BSD,
    RT_M2_FN_STEP_PREP,
    RT_M2_FN_BF16_GEMV_M1,
    RT_M2_NFN
};

#define RT_M2_ERR(code, ...) do { \
        if (errcode) snprintf(errcode, 64, "%s", code); \
        if (errbuf && errsz > 0) snprintf(errbuf, errsz, __VA_ARGS__); \
    } while (0)

static bool rt_m2_supported(const RtState *st) {
    int arch = 0;
    return st->is_cuda && st->cu.loaded && !st->cu.is_mock &&
           strncmp(st->sm_arch, "sm_", 3) == 0 &&
           rt_parse_int(st->sm_arch + 3, &arch) && arch >= 80;
}

static bool rt_m2_ensure_module(RtState *st, char *errcode, char *errbuf, size_t errsz) {
    if (st->cu.m2_mod) return true;
    if (st->cu.is_capturing) {
        RT_M2_ERR("ERR_CAPTURE", "run M2_PREPARE before CUDA Graph capture");
        return false;
    }
#ifndef ALIEN_ML_HAVE_GENERATED_PTX
    RT_M2_ERR("ERR_NO_CUDA", "Mamba-2 built without generated PTX overlay");
    return false;
#else
    CUmodule mod = NULL;
    CUresult r = st->cu.cuModuleLoadDataEx(&mod, RT_M2_PTX, 0, NULL, NULL);
    if (r != CUDA_SUCCESS) {
        RT_M2_ERR("ERR_CUDA", "cuModuleLoadDataEx(mamba2) failed: %d", r);
        return false;
    }
    static const char *const names[RT_M2_NFN] = {
        "m2_conv1d_silu_prefill_z0",
        "m2_conv1d_silu_prefill_init",
        "m2_conv1d_silu_step",
        "m2_ssd_scan_prefill",
        "m2_group_rmsnorm_gated",
        "m2_ssd_step_direct",
        "m2_ssd_step_split",
        "m2_relu2_bf16",
        "m2_nope_kv_write_bf16",
        "m2_nope_prefill_qkv_bf16",
        "m2_bhsd_to_bsd_bf16",
        "m2_step_prep",
        "m2_bf16_gemv_m1"
    };
    CUfunction fn[RT_M2_NFN];
    for (int i = 0; i < RT_M2_NFN; ++i) {
        if (st->cu.cuModuleGetFunction(&fn[i], mod, names[i]) != CUDA_SUCCESS) {
            st->cu.cuModuleUnload(mod);
            RT_M2_ERR("ERR_CUDA", "cuModuleGetFunction(%s) failed", names[i]);
            return false;
        }
    }
    memcpy(st->cu.m2_fn, fn, sizeof(fn));
    st->cu.m2_mod = mod;
    return true;
#endif
}

static bool rt_m2_slot(RtState *st, const char *tok, bool optional, RtSlot **out) {
    uint64_t h = 0;
    *out = NULL;
    if (!rt_parse_u64(tok, &h)) return false;
    if (h == 0) return optional;
    RtSlot *s = rt_lookup_handle(st, h);
    if (!s || !s->is_cuda || !s->dev_ptr) return false;
    *out = s;
    return true;
}

static bool rt_m2_fits(const RtSlot *s, RtDtype dt, uint64_t numel) {
    return s && s->dtype == dt && (uint64_t)s->numel >= numel;
}

static bool rt_m2_overlap(const RtSlot *a, const RtSlot *b) {
    if (!a || !b) return false;
    CUdeviceptr a0 = a->dev_ptr, a1 = a->dev_ptr + a->nbytes;
    CUdeviceptr b0 = b->dev_ptr, b1 = b->dev_ptr + b->nbytes;
    return a0 < b1 && b0 < a1;
}

static bool rt_m2_parse_f64(const char *s, double *out) {
    if (!s || !s[0]) return false;
    errno = 0;
    char *end = NULL;
    double v = strtod(s, &end);
    if (errno != 0 || end == s || *end != '\0' || !isfinite(v)) return false;
    *out = v;
    return true;
}

static bool rt_m2_mul2(uint64_t a, uint64_t b, uint64_t *out) {
    return !__builtin_mul_overflow(a, b, out);
}

static bool rt_m2_mul3(uint64_t a, uint64_t b, uint64_t c, uint64_t *out) {
    uint64_t t = 0;
    return !__builtin_mul_overflow(a, b, &t) && !__builtin_mul_overflow(t, c, out);
}

static bool rt_m2_mul4(uint64_t a, uint64_t b, uint64_t c, uint64_t d, uint64_t *out) {
    uint64_t t1 = 0, t2 = 0;
    return !__builtin_mul_overflow(a, b, &t1) &&
           !__builtin_mul_overflow(t1, c, &t2) &&
           !__builtin_mul_overflow(t2, d, out);
}

static int rt_m2_launch(RtState *st, int fni, unsigned gx, unsigned gy, unsigned gz, unsigned bx,
                        void **params, char *errcode, char *errbuf, size_t errsz) {
    CUresult r = st->cu.cuLaunchKernel(st->cu.m2_fn[fni], gx, gy, gz, bx, 1u, 1u, 0, st->cu.stream, params, NULL);
    if (r != CUDA_SUCCESS) {
        RT_M2_ERR("ERR_CUDA", "cuLaunchKernel(mamba2 fn %d) failed: %d", fni, r);
        return -1;
    }
    st->cuda_launches++;
    return 1;
}

/* M2_CONV1D_SILU_PREFILL proj conv_w conv_b conv_state out B S C_conv proj_stride xbc_off has_init */
static int rt_m2_conv1d_prefill(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *proj, *cw, *cb, *cs, *out;
    int B = 0, S = 0, C = 0, ps = 0, xoff = 0, hinit = 0;
    if (!rt_m2_slot(st, a[0], false, &proj) || !rt_m2_slot(st, a[1], false, &cw) ||
        !rt_m2_slot(st, a[2], true, &cb) || !rt_m2_slot(st, a[3], false, &cs) ||
        !rt_m2_slot(st, a[4], false, &out) ||
        !rt_parse_int(a[5], &B) || !rt_parse_int(a[6], &S) || !rt_parse_int(a[7], &C) ||
        !rt_parse_int(a[8], &ps) || !rt_parse_int(a[9], &xoff) || !rt_parse_int(a[10], &hinit)) {
        RT_M2_ERR("ERR_INVALID_ARG", "M2_CONV1D_SILU_PREFILL: bad handles or integers");
        return -1;
    }
    if (B < 1 || B > 65535 || S < 1 || S > 4194304 || C < 1 || C > 1048576 ||
        ps < 1 || xoff < 0 || (uint64_t)xoff + (uint64_t)C > (uint64_t)ps ||
        (hinit != 0 && hinit != 1)) {
        RT_M2_ERR("ERR_INVALID_ARG", "M2_CONV1D_SILU_PREFILL: invalid dims");
        return -1;
    }
    uint64_t n_proj = 0, n_cw = 0, n_cs = 0, n_out = 0;
    if (!rt_m2_mul3((uint64_t)B, (uint64_t)S, (uint64_t)ps, &n_proj) ||
        !rt_m2_mul2((uint64_t)C, 4u, &n_cw) ||
        !rt_m2_mul3((uint64_t)B, 3u, (uint64_t)C, &n_cs) ||
        !rt_m2_mul3((uint64_t)B, (uint64_t)S, (uint64_t)C, &n_out)) {
        RT_M2_ERR("ERR_INVALID_ARG", "M2_CONV1D_SILU_PREFILL: size overflow");
        return -1;
    }
    if (!rt_m2_fits(proj, DT_BF16, n_proj) || !rt_m2_fits(cw, DT_BF16, n_cw) ||
        (cb && !rt_m2_fits(cb, DT_BF16, (uint64_t)C)) ||
        !rt_m2_fits(cs, DT_BF16, n_cs) || !rt_m2_fits(out, DT_BF16, n_out)) {
        RT_M2_ERR("ERR_INVALID_ARG", "M2_CONV1D_SILU_PREFILL: bf16 slot shape mismatch");
        return -1;
    }
    if ((cw->dev_ptr & 7u) != 0u) {
        RT_M2_ERR("ERR_INVALID_ARG", "M2_CONV1D_SILU_PREFILL: conv_w must be 8-byte aligned");
        return -1;
    }
    if (rt_m2_overlap(cs, proj) || rt_m2_overlap(cs, cw) || rt_m2_overlap(cs, cb) || rt_m2_overlap(cs, out) ||
        rt_m2_overlap(out, proj) || rt_m2_overlap(out, cw) || rt_m2_overlap(out, cb)) {
        RT_M2_ERR("ERR_INVALID_ARG", "M2_CONV1D_SILU_PREFILL: output aliasing forbidden");
        return -1;
    }
    if (!rt_m2_ensure_module(st, errcode, errbuf, errsz)) return -1;

    CUdeviceptr pp = proj->dev_ptr, pcw = cw->dev_ptr, pcb = cb ? cb->dev_ptr : 0;
    CUdeviceptr pcs = cs->dev_ptr, po = out->dev_ptr;
    uint32_t uB = (uint32_t)B, uS = (uint32_t)S, uC = (uint32_t)C;
    uint32_t ups = (uint32_t)ps, uxoff = (uint32_t)xoff;
    void *params[] = {&pp, &pcw, &pcb, &pcs, &po, &uB, &uS, &uC, &ups, &uxoff};
    unsigned gx = (unsigned)((uC + 255u) / 256u);
    if (hinit == 0 && uS <= 65535u * 64u) {
        unsigned gz = (unsigned)((uS + 63u) / 64u);
        return rt_m2_launch(st, RT_M2_FN_CONV_PREFILL_Z0, gx, (unsigned)uB, gz, 256u, params, errcode, errbuf, errsz);
    }
    if (hinit == 0) {
        CUresult zr = st->cu.cuMemsetD8Async(cs->dev_ptr, 0, n_cs * 2u, st->cu.stream);
        if (zr != CUDA_SUCCESS) {
            RT_M2_ERR("ERR_CUDA", "M2_CONV1D_SILU_PREFILL: memset conv_state failed: %d", zr);
            return -1;
        }
    }
    return rt_m2_launch(st, RT_M2_FN_CONV_PREFILL_INIT, gx, (unsigned)uB, 1u, 256u, params, errcode, errbuf, errsz);
}

/* M2_CONV1D_SILU_STEP proj conv_w conv_b conv_state out B C_conv proj_stride xbc_off */
static int rt_m2_conv1d_step(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *proj, *cw, *cb, *cs, *out;
    int B = 0, C = 0, ps = 0, xoff = 0;
    if (!rt_m2_slot(st, a[0], false, &proj) || !rt_m2_slot(st, a[1], false, &cw) ||
        !rt_m2_slot(st, a[2], true, &cb) || !rt_m2_slot(st, a[3], false, &cs) ||
        !rt_m2_slot(st, a[4], false, &out) ||
        !rt_parse_int(a[5], &B) || !rt_parse_int(a[6], &C) ||
        !rt_parse_int(a[7], &ps) || !rt_parse_int(a[8], &xoff)) {
        RT_M2_ERR("ERR_INVALID_ARG", "M2_CONV1D_SILU_STEP: bad handles or integers");
        return -1;
    }
    if (B < 1 || B > 65535 || C < 1 || C > 1048576 || ps < 1 || xoff < 0 ||
        (uint64_t)xoff + (uint64_t)C > (uint64_t)ps) {
        RT_M2_ERR("ERR_INVALID_ARG", "M2_CONV1D_SILU_STEP: invalid dims");
        return -1;
    }
    uint64_t n_proj = 0, n_cw = 0, n_cs = 0, n_out = 0;
    if (!rt_m2_mul2((uint64_t)B, (uint64_t)ps, &n_proj) ||
        !rt_m2_mul2((uint64_t)C, 4u, &n_cw) ||
        !rt_m2_mul3((uint64_t)B, 3u, (uint64_t)C, &n_cs) ||
        !rt_m2_mul2((uint64_t)B, (uint64_t)C, &n_out)) {
        RT_M2_ERR("ERR_INVALID_ARG", "M2_CONV1D_SILU_STEP: size overflow");
        return -1;
    }
    if (!rt_m2_fits(proj, DT_BF16, n_proj) || !rt_m2_fits(cw, DT_BF16, n_cw) ||
        (cb && !rt_m2_fits(cb, DT_BF16, (uint64_t)C)) ||
        !rt_m2_fits(cs, DT_BF16, n_cs) || !rt_m2_fits(out, DT_BF16, n_out)) {
        RT_M2_ERR("ERR_INVALID_ARG", "M2_CONV1D_SILU_STEP: bf16 slot shape mismatch");
        return -1;
    }
    if ((cw->dev_ptr & 7u) != 0u) {
        RT_M2_ERR("ERR_INVALID_ARG", "M2_CONV1D_SILU_STEP: conv_w must be 8-byte aligned");
        return -1;
    }
    if (rt_m2_overlap(cs, proj) || rt_m2_overlap(cs, cw) || rt_m2_overlap(cs, cb) || rt_m2_overlap(cs, out) ||
        rt_m2_overlap(out, proj) || rt_m2_overlap(out, cw) || rt_m2_overlap(out, cb)) {
        RT_M2_ERR("ERR_INVALID_ARG", "M2_CONV1D_SILU_STEP: output aliasing forbidden");
        return -1;
    }
    if (!rt_m2_ensure_module(st, errcode, errbuf, errsz)) return -1;

    CUdeviceptr pp = proj->dev_ptr, pcw = cw->dev_ptr, pcb = cb ? cb->dev_ptr : 0;
    CUdeviceptr pcs = cs->dev_ptr, po = out->dev_ptr;
    uint32_t uB = (uint32_t)B, uC = (uint32_t)C, ups = (uint32_t)ps, uxoff = (uint32_t)xoff;
    void *params[] = {&pp, &pcw, &pcb, &pcs, &po, &uB, &uC, &ups, &uxoff};
    return rt_m2_launch(st, RT_M2_FN_CONV_STEP, (unsigned)((uC + 255u) / 256u), (unsigned)uB, 1u, 256u,
                        params, errcode, errbuf, errsz);
}

/* M2_SSD_SCAN_PREFILL xbc proj A_log dt_bias D_w ssm_state out_y B S H P N G proj_stride dt_off init_zero */
static int rt_m2_ssd_prefill(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *xbc, *proj, *alog, *dtb, *dw, *ssm, *outy;
    int B = 0, S = 0, H = 0, P = 0, N = 0, G = 0, ps = 0, dto = 0, iz = 0;
    if (!rt_m2_slot(st, a[0], false, &xbc) || !rt_m2_slot(st, a[1], false, &proj) ||
        !rt_m2_slot(st, a[2], false, &alog) || !rt_m2_slot(st, a[3], false, &dtb) ||
        !rt_m2_slot(st, a[4], false, &dw) || !rt_m2_slot(st, a[5], false, &ssm) ||
        !rt_m2_slot(st, a[6], false, &outy) ||
        !rt_parse_int(a[7], &B) || !rt_parse_int(a[8], &S) || !rt_parse_int(a[9], &H) ||
        !rt_parse_int(a[10], &P) || !rt_parse_int(a[11], &N) || !rt_parse_int(a[12], &G) ||
        !rt_parse_int(a[13], &ps) || !rt_parse_int(a[14], &dto) || !rt_parse_int(a[15], &iz)) {
        RT_M2_ERR("ERR_INVALID_ARG", "M2_SSD_SCAN_PREFILL: bad handles or integers");
        return -1;
    }
    if (B < 1 || B > 65535 || S < 1 || S > 4194304 || H < 1 || H > 65535 ||
        P < 1 || P > 1024 || N < 1 || N > 128 || G < 1 || G > H || (H % G) != 0 ||
        ps < 1 || dto < 0 || (uint64_t)dto + (uint64_t)H > (uint64_t)ps || (iz != 0 && iz != 1)) {
        RT_M2_ERR("ERR_INVALID_ARG", "M2_SSD_SCAN_PREFILL: invalid dims");
        return -1;
    }
    uint64_t d_in = 0, gn = 0, c_conv = 0, n_xbc = 0, n_proj = 0, n_ssm = 0, n_y = 0;
    if (!rt_m2_mul2((uint64_t)H, (uint64_t)P, &d_in) ||
        !rt_m2_mul2((uint64_t)G, (uint64_t)N, &gn) ||
        __builtin_add_overflow(d_in, gn * 2u, &c_conv) ||
        !rt_m2_mul3((uint64_t)B, (uint64_t)S, c_conv, &n_xbc) ||
        !rt_m2_mul3((uint64_t)B, (uint64_t)S, (uint64_t)ps, &n_proj) ||
        !rt_m2_mul4((uint64_t)B, (uint64_t)H, (uint64_t)P, (uint64_t)N, &n_ssm) ||
        !rt_m2_mul3((uint64_t)B, (uint64_t)S, d_in, &n_y)) {
        RT_M2_ERR("ERR_INVALID_ARG", "M2_SSD_SCAN_PREFILL: size overflow");
        return -1;
    }
    if (!rt_m2_fits(xbc, DT_BF16, n_xbc) || !rt_m2_fits(proj, DT_BF16, n_proj) ||
        !rt_m2_fits(alog, DT_BF16, (uint64_t)H) || !rt_m2_fits(dtb, DT_BF16, (uint64_t)H) ||
        !rt_m2_fits(dw, DT_BF16, (uint64_t)H) || !rt_m2_fits(ssm, DT_F32, n_ssm) ||
        !rt_m2_fits(outy, DT_BF16, n_y)) {
        RT_M2_ERR("ERR_INVALID_ARG", "M2_SSD_SCAN_PREFILL: slot dtype or shape mismatch");
        return -1;
    }
    if ((N % 4) == 0 && (ssm->dev_ptr & 15u) != 0u) {
        RT_M2_ERR("ERR_INVALID_ARG", "M2_SSD_SCAN_PREFILL: ssm_state must be 16-byte aligned");
        return -1;
    }
    if (rt_m2_overlap(ssm, outy) || rt_m2_overlap(ssm, xbc) || rt_m2_overlap(ssm, proj) ||
        rt_m2_overlap(ssm, alog) || rt_m2_overlap(ssm, dtb) || rt_m2_overlap(ssm, dw) ||
        rt_m2_overlap(outy, xbc) || rt_m2_overlap(outy, proj) ||
        rt_m2_overlap(outy, alog) || rt_m2_overlap(outy, dtb) || rt_m2_overlap(outy, dw)) {
        RT_M2_ERR("ERR_INVALID_ARG", "M2_SSD_SCAN_PREFILL: output aliasing forbidden");
        return -1;
    }
    if (!rt_m2_ensure_module(st, errcode, errbuf, errsz)) return -1;

    CUdeviceptr px = xbc->dev_ptr, pp = proj->dev_ptr, pa = alog->dev_ptr;
    CUdeviceptr pdt = dtb->dev_ptr, pdw = dw->dev_ptr, pssm = ssm->dev_ptr, py = outy->dev_ptr;
    uint32_t uB = (uint32_t)B, uS = (uint32_t)S, uH = (uint32_t)H, uP = (uint32_t)P;
    uint32_t uN = (uint32_t)N, uG = (uint32_t)G, ups = (uint32_t)ps, udto = (uint32_t)dto, uiz = (uint32_t)iz;
    void *params[] = {&px, &pp, &pa, &pdt, &pdw, &pssm, &py,
                      &uB, &uS, &uH, &uP, &uN, &uG, &ups, &udto, &uiz};
    unsigned gx = (unsigned)((uP + 15u) / 16u);
    return rt_m2_launch(st, RT_M2_FN_SSD_PREFILL, gx, (unsigned)uH, (unsigned)uB, 256u,
                        params, errcode, errbuf, errsz);
}

/* M2_GROUP_RMSNORM_GATED y z_src norm_w out M D_in n_groups z_stride z_off eps */
static int rt_m2_group_rmsnorm(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *y, *zs, *nw, *out;
    int M = 0, D = 0, ng = 0, zst = 0, zoff = 0;
    double eps_d = 0.0;
    if (!rt_m2_slot(st, a[0], false, &y) || !rt_m2_slot(st, a[1], false, &zs) ||
        !rt_m2_slot(st, a[2], false, &nw) || !rt_m2_slot(st, a[3], false, &out) ||
        !rt_parse_int(a[4], &M) || !rt_parse_int(a[5], &D) || !rt_parse_int(a[6], &ng) ||
        !rt_parse_int(a[7], &zst) || !rt_parse_int(a[8], &zoff) ||
        !rt_m2_parse_f64(a[9], &eps_d) || !(eps_d >= 0.0) || !isfinite(eps_d)) {
        RT_M2_ERR("ERR_INVALID_ARG", "M2_GROUP_RMSNORM_GATED: bad args");
        return -1;
    }
    if (M < 1 || M > (1 << 24) || D < 1 || ng < 1 || (D % ng) != 0 ||
        zst < 1 || zoff < 0 || (uint64_t)zoff + (uint64_t)D > (uint64_t)zst) {
        RT_M2_ERR("ERR_INVALID_ARG", "M2_GROUP_RMSNORM_GATED: invalid dims");
        return -1;
    }
    uint64_t n_md = 0, n_z = 0, gx64 = 0;
    if (!rt_m2_mul2((uint64_t)M, (uint64_t)D, &n_md) ||
        !rt_m2_mul2((uint64_t)M, (uint64_t)zst, &n_z) ||
        !rt_m2_mul2((uint64_t)M, (uint64_t)ng, &gx64) || gx64 > 2147483647u) {
        RT_M2_ERR("ERR_INVALID_ARG", "M2_GROUP_RMSNORM_GATED: size overflow");
        return -1;
    }
    if (!rt_m2_fits(y, DT_BF16, n_md) || !rt_m2_fits(zs, DT_BF16, n_z) ||
        !rt_m2_fits(nw, DT_BF16, (uint64_t)D) || !rt_m2_fits(out, DT_BF16, n_md)) {
        RT_M2_ERR("ERR_INVALID_ARG", "M2_GROUP_RMSNORM_GATED: bf16 shape mismatch");
        return -1;
    }
    if ((out != y && rt_m2_overlap(out, y)) || rt_m2_overlap(out, zs) || rt_m2_overlap(out, nw)) {
        RT_M2_ERR("ERR_INVALID_ARG", "M2_GROUP_RMSNORM_GATED: invalid aliasing");
        return -1;
    }
    if (!rt_m2_ensure_module(st, errcode, errbuf, errsz)) return -1;

    CUdeviceptr py = y->dev_ptr, pz = zs->dev_ptr, pnw = nw->dev_ptr, po = out->dev_ptr;
    uint32_t uM = (uint32_t)M, uD = (uint32_t)D, ung = (uint32_t)ng, uzst = (uint32_t)zst, uzoff = (uint32_t)zoff;
    float eps = (float)eps_d;
    void *params[] = {&py, &pz, &pnw, &po, &uM, &uD, &ung, &uzst, &uzoff, &eps};
    return rt_m2_launch(st, RT_M2_FN_GROUP_RMSNORM, (unsigned)gx64, 1u, 1u, 256u,
                        params, errcode, errbuf, errsz);
}

/* M2_SSD_STEP xbc proj A_log dt_bias D_w norm_w ssm_state out ws sem B H P N G proj_stride z_off dt_off eps */
static int rt_m2_ssd_step(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *xbc, *proj, *alog, *dtb, *dw, *nw, *ssm, *out, *ws, *sem;
    int B = 0, H = 0, P = 0, N = 0, G = 0, ps = 0, zoff = 0, dto = 0;
    double eps_d = 0.0;
    if (!rt_m2_slot(st, a[0], false, &xbc) || !rt_m2_slot(st, a[1], false, &proj) ||
        !rt_m2_slot(st, a[2], false, &alog) || !rt_m2_slot(st, a[3], false, &dtb) ||
        !rt_m2_slot(st, a[4], false, &dw) || !rt_m2_slot(st, a[5], false, &nw) ||
        !rt_m2_slot(st, a[6], false, &ssm) || !rt_m2_slot(st, a[7], false, &out) ||
        !rt_m2_slot(st, a[8], true, &ws) || !rt_m2_slot(st, a[9], true, &sem) ||
        !rt_parse_int(a[10], &B) || !rt_parse_int(a[11], &H) || !rt_parse_int(a[12], &P) ||
        !rt_parse_int(a[13], &N) || !rt_parse_int(a[14], &G) || !rt_parse_int(a[15], &ps) ||
        !rt_parse_int(a[16], &zoff) || !rt_parse_int(a[17], &dto) ||
        !rt_m2_parse_f64(a[18], &eps_d) || !(eps_d >= 0.0) || !isfinite(eps_d)) {
        RT_M2_ERR("ERR_INVALID_ARG", "M2_SSD_STEP: bad args");
        return -1;
    }
    if (B < 1 || B > 65535 || H < 1 || H > 65535 || P < 1 || P > 1024 ||
        N < 1 || N > 128 || G < 1 || G > H || (H % G) != 0 ||
        ps < 1 || zoff < 0 || dto < 0) {
        RT_M2_ERR("ERR_INVALID_ARG", "M2_SSD_STEP: invalid dims");
        return -1;
    }
    uint64_t d_in = 0, gs = 0, gn = 0, c_conv = 0, n_xbc = 0, n_proj = 0, n_ssm = 0, n_out = 0;
    if (!rt_m2_mul2((uint64_t)H, (uint64_t)P, &d_in) ||
        !rt_m2_mul2((uint64_t)(H / G), (uint64_t)P, &gs) ||
        !rt_m2_mul2((uint64_t)G, (uint64_t)N, &gn) ||
        __builtin_add_overflow(d_in, gn * 2u, &c_conv) ||
        (uint64_t)zoff + d_in > (uint64_t)ps || (uint64_t)dto + (uint64_t)H > (uint64_t)ps ||
        !rt_m2_mul2((uint64_t)B, c_conv, &n_xbc) ||
        !rt_m2_mul2((uint64_t)B, (uint64_t)ps, &n_proj) ||
        !rt_m2_mul4((uint64_t)B, (uint64_t)H, (uint64_t)P, (uint64_t)N, &n_ssm) ||
        !rt_m2_mul2((uint64_t)B, d_in, &n_out)) {
        RT_M2_ERR("ERR_INVALID_ARG", "M2_SSD_STEP: size overflow or stride bounds");
        return -1;
    }
    if (!rt_m2_fits(xbc, DT_BF16, n_xbc) || !rt_m2_fits(proj, DT_BF16, n_proj) ||
        !rt_m2_fits(alog, DT_BF16, (uint64_t)H) || !rt_m2_fits(dtb, DT_BF16, (uint64_t)H) ||
        !rt_m2_fits(dw, DT_BF16, (uint64_t)H) || !rt_m2_fits(nw, DT_BF16, d_in) ||
        !rt_m2_fits(ssm, DT_F32, n_ssm) || !rt_m2_fits(out, DT_BF16, n_out)) {
        RT_M2_ERR("ERR_INVALID_ARG", "M2_SSD_STEP: slot dtype or shape mismatch");
        return -1;
    }
    if ((N % 4) == 0 && (ssm->dev_ptr & 15u) != 0u) {
        RT_M2_ERR("ERR_INVALID_ARG", "M2_SSD_STEP: ssm_state must be 16-byte aligned");
        return -1;
    }
    if (rt_m2_overlap(ssm, out) || rt_m2_overlap(ssm, xbc) || rt_m2_overlap(ssm, proj) ||
        rt_m2_overlap(ssm, alog) || rt_m2_overlap(ssm, dtb) || rt_m2_overlap(ssm, dw) || rt_m2_overlap(ssm, nw) ||
        rt_m2_overlap(out, xbc) || rt_m2_overlap(out, proj) || rt_m2_overlap(out, alog) ||
        rt_m2_overlap(out, dtb) || rt_m2_overlap(out, dw) || rt_m2_overlap(out, nw)) {
        RT_M2_ERR("ERR_INVALID_ARG", "M2_SSD_STEP: output aliasing forbidden");
        return -1;
    }

    bool use_split = ((uint64_t)B * (uint64_t)G < 64u) && (H / G > 1) && (ws != NULL) && (sem != NULL);
    if (!use_split && gs > 2048u) {
        if (ws != NULL && sem != NULL && H / G > 1) {
            use_split = true;
        } else {
            RT_M2_ERR("ERR_INVALID_ARG", "M2_SSD_STEP: group_size > 2048 requires ws and sem");
            return -1;
        }
    }
    if (use_split) {
        uint64_t n_ws = 0, n_sem = 0;
        if (!rt_m2_mul2((uint64_t)B, d_in + (uint64_t)H, &n_ws) ||
            !rt_m2_mul2((uint64_t)B, (uint64_t)G, &n_sem) ||
            !rt_m2_fits(ws, DT_F32, n_ws) ||
            !(sem->dtype == DT_I32 || sem->dtype == DT_U32) || (uint64_t)sem->numel < n_sem) {
            RT_M2_ERR("ERR_INVALID_ARG", "M2_SSD_STEP: bad ws f32[B*(D_in+H)] or sem i32/u32[B*G]");
            return -1;
        }
        if (rt_m2_overlap(ws, ssm) || rt_m2_overlap(ws, out) || rt_m2_overlap(ws, sem) ||
            rt_m2_overlap(ws, xbc) || rt_m2_overlap(ws, proj) || rt_m2_overlap(ws, alog) ||
            rt_m2_overlap(ws, dtb) || rt_m2_overlap(ws, dw) || rt_m2_overlap(ws, nw) ||
            rt_m2_overlap(sem, ssm) || rt_m2_overlap(sem, out) || rt_m2_overlap(sem, xbc) ||
            rt_m2_overlap(sem, proj) || rt_m2_overlap(sem, alog) || rt_m2_overlap(sem, dtb) ||
            rt_m2_overlap(sem, dw) || rt_m2_overlap(sem, nw)) {
            RT_M2_ERR("ERR_INVALID_ARG", "M2_SSD_STEP: ws/sem aliasing forbidden");
            return -1;
        }
    }
    if ((uint64_t)B * (uint64_t)(use_split ? H : G) > 0x7fffffffULL) {
        RT_M2_ERR("ERR_INVALID_ARG", "M2_SSD_STEP: grid overflow");
        return -1;
    }
    if (!rt_m2_ensure_module(st, errcode, errbuf, errsz)) return -1;

    CUdeviceptr px = xbc->dev_ptr, pp = proj->dev_ptr, pa = alog->dev_ptr;
    CUdeviceptr pdt = dtb->dev_ptr, pdw = dw->dev_ptr, pnw = nw->dev_ptr;
    CUdeviceptr pssm = ssm->dev_ptr, po = out->dev_ptr;
    uint32_t uB = (uint32_t)B, uH = (uint32_t)H, uP = (uint32_t)P, uN = (uint32_t)N, uG = (uint32_t)G;
    uint32_t ups = (uint32_t)ps, uzoff = (uint32_t)zoff, udto = (uint32_t)dto;
    float eps = (float)eps_d;

    if (use_split) {
        CUdeviceptr pws = ws->dev_ptr, psem = sem->dev_ptr;
        void *params[] = {&px, &pp, &pa, &pdt, &pdw, &pnw, &pssm, &po, &pws, &psem,
                          &uB, &uH, &uP, &uN, &uG, &ups, &uzoff, &udto, &eps};
        return rt_m2_launch(st, RT_M2_FN_SSD_STEP_SPLIT, (unsigned)(uB * uH), 1u, 1u, 256u,
                            params, errcode, errbuf, errsz);
    }
    void *params[] = {&px, &pp, &pa, &pdt, &pdw, &pnw, &pssm, &po,
                      &uB, &uH, &uP, &uN, &uG, &ups, &uzoff, &udto, &eps};
    return rt_m2_launch(st, RT_M2_FN_SSD_STEP_DIRECT, (unsigned)(uB * uG), 1u, 1u, 256u,
                        params, errcode, errbuf, errsz);
}

/* M2_RELU2_BF16 x out numel */
static int rt_m2_relu2_bf16(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *x, *out;
    uint64_t numel = 0;
    if (!rt_m2_slot(st, a[0], false, &x) || !rt_m2_slot(st, a[1], false, &out) ||
        !rt_parse_u64(a[2], &numel) || numel == 0 || numel > (UINT64_C(1) << 34)) {
        RT_M2_ERR("ERR_INVALID_ARG", "M2_RELU2_BF16 expects x out numel>=1");
        return -1;
    }
    if (!rt_m2_fits(x, DT_BF16, numel) || !rt_m2_fits(out, DT_BF16, numel)) {
        RT_M2_ERR("ERR_INVALID_ARG", "M2_RELU2_BF16: bf16 slot too small");
        return -1;
    }
    if (out != x && rt_m2_overlap(out, x)) {
        RT_M2_ERR("ERR_INVALID_ARG", "M2_RELU2_BF16: partial aliasing forbidden");
        return -1;
    }
    if ((numel >= 8u) && (((x->dev_ptr & 15u) != 0u) || ((out->dev_ptr & 15u) != 0u))) {
        RT_M2_ERR("ERR_INVALID_ARG", "M2_RELU2_BF16: buffers must be 16-byte aligned");
        return -1;
    }
    if (!rt_m2_ensure_module(st, errcode, errbuf, errsz)) return -1;

    CUdeviceptr px = x->dev_ptr, po = out->dev_ptr;
    uint64_t blocks = ((numel + 7u) / 8u + 255u) / 256u;
    if (blocks < 1u) blocks = 1u;
    if (blocks > 65535u) blocks = 65535u;
    void *params[] = {&px, &po, &numel};
    return rt_m2_launch(st, RT_M2_FN_RELU2_BF16, (unsigned)blocks, 1u, 1u, 256u,
                        params, errcode, errbuf, errsz);
}

/* M2_NOPE_KV_WRITE_BF16 qkv slot_mapping q_out k_cache v_cache B Hq Hkv D block_size */
static int rt_m2_nope_kv_write(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *qkv, *sl, *qo, *kc, *vc;
    int B = 0, Hq = 0, Hkv = 0, D = 0, bs = 0;
    if (!rt_m2_slot(st, a[0], false, &qkv) || !rt_m2_slot(st, a[1], false, &sl) ||
        !rt_m2_slot(st, a[2], false, &qo) || !rt_m2_slot(st, a[3], false, &kc) ||
        !rt_m2_slot(st, a[4], false, &vc) ||
        !rt_parse_int(a[5], &B) || !rt_parse_int(a[6], &Hq) || !rt_parse_int(a[7], &Hkv) ||
        !rt_parse_int(a[8], &D) || !rt_parse_int(a[9], &bs)) {
        RT_M2_ERR("ERR_INVALID_ARG", "M2_NOPE_KV_WRITE_BF16: bad args");
        return -1;
    }
    if (B < 1 || B > 65535 || Hq < 1 || Hkv < 1 || D < 1 || bs != 16) {
        RT_M2_ERR("ERR_INVALID_ARG", "M2_NOPE_KV_WRITE_BF16: invalid dims (block_size must be 16)");
        return -1;
    }
    uint64_t qw = 0, n_qkv = 0, n_qo = 0, kv_per_slot = 0, kv_per_blk = 0;
    uint64_t tot_h = (uint64_t)Hq + 2ULL * (uint64_t)Hkv;
    if (!rt_m2_mul2(tot_h, (uint64_t)D, &qw) ||
        !rt_m2_mul2((uint64_t)B, qw, &n_qkv) ||
        !rt_m2_mul3((uint64_t)B, (uint64_t)Hq, (uint64_t)D, &n_qo) ||
        !rt_m2_mul2((uint64_t)Hkv, (uint64_t)D, &kv_per_slot) ||
        !rt_m2_mul2(kv_per_slot, (uint64_t)bs, &kv_per_blk) || kv_per_blk == 0) {
        RT_M2_ERR("ERR_INVALID_ARG", "M2_NOPE_KV_WRITE_BF16: size overflow");
        return -1;
    }
    uint64_t k_blks = (uint64_t)kc->numel / kv_per_blk;
    uint64_t v_blks = (uint64_t)vc->numel / kv_per_blk;
    uint64_t max_blks = v_blks < k_blks ? v_blks : k_blks;
    uint64_t max_slots = 0;
    if (!rt_m2_mul2(max_blks, (uint64_t)bs, &max_slots) || max_slots == 0 ||
        !rt_m2_fits(qkv, DT_BF16, n_qkv) || !rt_m2_fits(sl, DT_I32, (uint64_t)B) ||
        !rt_m2_fits(qo, DT_BF16, n_qo) || kc->dtype != DT_BF16 || vc->dtype != DT_BF16) {
        RT_M2_ERR("ERR_INVALID_ARG", "M2_NOPE_KV_WRITE_BF16: slot shape mismatch");
        return -1;
    }
    if (rt_m2_overlap(qo, qkv) || rt_m2_overlap(qo, sl) || rt_m2_overlap(qo, kc) || rt_m2_overlap(qo, vc) ||
        rt_m2_overlap(kc, qkv) || rt_m2_overlap(kc, sl) || rt_m2_overlap(vc, qkv) || rt_m2_overlap(vc, sl) ||
        rt_m2_overlap(kc, vc)) {
        RT_M2_ERR("ERR_INVALID_ARG", "M2_NOPE_KV_WRITE_BF16: output aliasing forbidden");
        return -1;
    }
    if (max_slots > UINT32_MAX) max_slots = UINT32_MAX;
    if (!rt_m2_ensure_module(st, errcode, errbuf, errsz)) return -1;

    CUdeviceptr pqkv = qkv->dev_ptr, psl = sl->dev_ptr, pqo = qo->dev_ptr, pkc = kc->dev_ptr, pvc = vc->dev_ptr;
    uint32_t uB = (uint32_t)B, uHq = (uint32_t)Hq, uHkv = (uint32_t)Hkv, uD = (uint32_t)D;
    uint32_t ubs = (uint32_t)bs, ums = (uint32_t)max_slots;
    void *params[] = {&pqkv, &psl, &pqo, &pkc, &pvc, &uB, &uHq, &uHkv, &uD, &ubs, &ums};
    return rt_m2_launch(st, RT_M2_FN_NOPE_KV_WRITE, (unsigned)uB, 1u, 1u, 256u,
                        params, errcode, errbuf, errsz);
}

/* M2_NOPE_PREFILL_QKV_BF16 qkv slots q_bhsd k_bhsd v_bhsd k_cache v_cache B S Hq Hkv D block_size */
static int rt_m2_nope_prefill_qkv(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *qkv, *sl, *qb, *kb, *vb, *kc, *vc;
    int B = 0, S = 0, Hq = 0, Hkv = 0, D = 0, bs = 0;
    if (!rt_m2_slot(st, a[0], false, &qkv) || !rt_m2_slot(st, a[1], false, &sl) ||
        !rt_m2_slot(st, a[2], false, &qb) || !rt_m2_slot(st, a[3], false, &kb) ||
        !rt_m2_slot(st, a[4], false, &vb) || !rt_m2_slot(st, a[5], false, &kc) ||
        !rt_m2_slot(st, a[6], false, &vc) ||
        !rt_parse_int(a[7], &B) || !rt_parse_int(a[8], &S) || !rt_parse_int(a[9], &Hq) ||
        !rt_parse_int(a[10], &Hkv) || !rt_parse_int(a[11], &D) || !rt_parse_int(a[12], &bs)) {
        RT_M2_ERR("ERR_INVALID_ARG", "M2_NOPE_PREFILL_QKV_BF16: bad args");
        return -1;
    }
    if (B < 1 || B > 65535 || S < 1 || S > 4194304 || Hq < 1 || Hkv < 1 || D < 1 || bs != 16) {
        RT_M2_ERR("ERR_INVALID_ARG", "M2_NOPE_PREFILL_QKV_BF16: invalid dims");
        return -1;
    }
    uint64_t tok = 0, qw = 0, n_qkv = 0, n_qb = 0, n_kb = 0, kv_per_slot = 0, kv_per_blk = 0;
    uint64_t tot_h = (uint64_t)Hq + 2ULL * (uint64_t)Hkv;
    if (!rt_m2_mul2((uint64_t)B, (uint64_t)S, &tok) || tok > 2147483647u ||
        !rt_m2_mul2(tot_h, (uint64_t)D, &qw) ||
        !rt_m2_mul2(tok, qw, &n_qkv) ||
        !rt_m2_mul3(tok, (uint64_t)Hq, (uint64_t)D, &n_qb) ||
        !rt_m2_mul3(tok, (uint64_t)Hkv, (uint64_t)D, &n_kb) ||
        !rt_m2_mul2((uint64_t)Hkv, (uint64_t)D, &kv_per_slot) ||
        !rt_m2_mul2(kv_per_slot, (uint64_t)bs, &kv_per_blk) || kv_per_blk == 0) {
        RT_M2_ERR("ERR_INVALID_ARG", "M2_NOPE_PREFILL_QKV_BF16: size overflow");
        return -1;
    }
    uint64_t k_blks = (uint64_t)kc->numel / kv_per_blk;
    uint64_t v_blks = (uint64_t)vc->numel / kv_per_blk;
    uint64_t max_blks = v_blks < k_blks ? v_blks : k_blks;
    uint64_t max_slots = 0;
    if (!rt_m2_mul2(max_blks, (uint64_t)bs, &max_slots) || max_slots == 0 ||
        !rt_m2_fits(qkv, DT_BF16, n_qkv) || !rt_m2_fits(sl, DT_I32, tok) ||
        !rt_m2_fits(qb, DT_BF16, n_qb) || !rt_m2_fits(kb, DT_BF16, n_kb) || !rt_m2_fits(vb, DT_BF16, n_kb) ||
        kc->dtype != DT_BF16 || vc->dtype != DT_BF16) {
        RT_M2_ERR("ERR_INVALID_ARG", "M2_NOPE_PREFILL_QKV_BF16: slot shape mismatch");
        return -1;
    }
    RtSlot *pouts[5] = {qb, kb, vb, kc, vc};
    for (int i = 0; i < 5; ++i) {
        if (rt_m2_overlap(pouts[i], qkv) || rt_m2_overlap(pouts[i], sl)) {
            RT_M2_ERR("ERR_INVALID_ARG", "M2_NOPE_PREFILL_QKV_BF16: output aliasing forbidden");
            return -1;
        }
        for (int j = i + 1; j < 5; ++j) {
            if (rt_m2_overlap(pouts[i], pouts[j])) {
                RT_M2_ERR("ERR_INVALID_ARG", "M2_NOPE_PREFILL_QKV_BF16: output aliasing forbidden");
                return -1;
            }
        }
    }
    if (max_slots > UINT32_MAX) max_slots = UINT32_MAX;
    if (!rt_m2_ensure_module(st, errcode, errbuf, errsz)) return -1;

    CUdeviceptr pqkv = qkv->dev_ptr, psl = sl->dev_ptr;
    CUdeviceptr pqb = qb->dev_ptr, pkb = kb->dev_ptr, pvb = vb->dev_ptr;
    CUdeviceptr pkc = kc->dev_ptr, pvc = vc->dev_ptr;
    uint32_t uB = (uint32_t)B, uS = (uint32_t)S, uHq = (uint32_t)Hq, uHkv = (uint32_t)Hkv;
    uint32_t uD = (uint32_t)D, ubs = (uint32_t)bs, ums = (uint32_t)max_slots;
    void *params[] = {&pqkv, &psl, &pqb, &pkb, &pvb, &pkc, &pvc,
                      &uB, &uS, &uHq, &uHkv, &uD, &ubs, &ums};
    return rt_m2_launch(st, RT_M2_FN_NOPE_PREFILL_QKV, (unsigned)tok, 1u, 1u, 256u,
                        params, errcode, errbuf, errsz);
}

/* M2_BHSD_TO_BSD_BF16 src dst B H S D */
static int rt_m2_bhsd_to_bsd(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *src, *dst;
    int B = 0, H = 0, S = 0, D = 0;
    if (!rt_m2_slot(st, a[0], false, &src) || !rt_m2_slot(st, a[1], false, &dst) ||
        !rt_parse_int(a[2], &B) || !rt_parse_int(a[3], &H) ||
        !rt_parse_int(a[4], &S) || !rt_parse_int(a[5], &D)) {
        RT_M2_ERR("ERR_INVALID_ARG", "M2_BHSD_TO_BSD_BF16: bad args");
        return -1;
    }
    if (B < 1 || H < 1 || S < 1 || D < 1) {
        RT_M2_ERR("ERR_INVALID_ARG", "M2_BHSD_TO_BSD_BF16: dims must be >= 1");
        return -1;
    }
    uint64_t tok = 0, numel = 0;
    if (!rt_m2_mul2((uint64_t)B, (uint64_t)S, &tok) || tok > 2147483647u ||
        !rt_m2_mul3(tok, (uint64_t)H, (uint64_t)D, &numel)) {
        RT_M2_ERR("ERR_INVALID_ARG", "M2_BHSD_TO_BSD_BF16: size overflow");
        return -1;
    }
    if (!rt_m2_fits(src, DT_BF16, numel) || !rt_m2_fits(dst, DT_BF16, numel) || rt_m2_overlap(src, dst)) {
        RT_M2_ERR("ERR_INVALID_ARG", "M2_BHSD_TO_BSD_BF16: distinct bf16 slots required");
        return -1;
    }
    if (!rt_m2_ensure_module(st, errcode, errbuf, errsz)) return -1;

    CUdeviceptr ps = src->dev_ptr, pd = dst->dev_ptr;
    uint32_t uB = (uint32_t)B, uH = (uint32_t)H, uS = (uint32_t)S, uD = (uint32_t)D;
    void *params[] = {&ps, &pd, &uB, &uH, &uS, &uD};
    return rt_m2_launch(st, RT_M2_FN_BHSD_TO_BSD, (unsigned)tok, 1u, 1u, 256u,
                        params, errcode, errbuf, errsz);
}

/* M2_STEP_PREP ctx bt slots attn B mbps err */
static int rt_m2_step_prep(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *ctx, *bt, *slots, *attn, *err;
    int B = 0, mbps = 0;
    if (!rt_m2_slot(st, a[0], false, &ctx) || !rt_m2_slot(st, a[1], false, &bt) ||
        !rt_m2_slot(st, a[2], false, &slots) || !rt_m2_slot(st, a[3], false, &attn) ||
        !rt_parse_int(a[4], &B) || !rt_parse_int(a[5], &mbps) ||
        !rt_m2_slot(st, a[6], false, &err)) {
        RT_M2_ERR("ERR_INVALID_ARG", "M2_STEP_PREP: bad args");
        return -1;
    }
    uint64_t n_bt = 0;
    if (B < 1 || B > 1024 || mbps < 1 || !rt_m2_mul2((uint64_t)B, (uint64_t)mbps, &n_bt)) {
        RT_M2_ERR("ERR_INVALID_ARG", "M2_STEP_PREP: invalid B or mbps");
        return -1;
    }
    if (!rt_m2_fits(ctx, DT_I32, (uint64_t)B) || !rt_m2_fits(bt, DT_I32, n_bt) ||
        !rt_m2_fits(slots, DT_I32, (uint64_t)B) || !rt_m2_fits(attn, DT_I32, (uint64_t)B) ||
        !(err->dtype == DT_I32 || err->dtype == DT_U32) || err->numel < 1) {
        RT_M2_ERR("ERR_INVALID_ARG", "M2_STEP_PREP: i32 slot mismatch");
        return -1;
    }
    RtSlot *all[5] = {ctx, bt, slots, attn, err};
    for (int i = 0; i < 5; ++i) {
        for (int j = i + 1; j < 5; ++j) {
            if (rt_m2_overlap(all[i], all[j])) {
                RT_M2_ERR("ERR_INVALID_ARG", "M2_STEP_PREP: buffers must be distinct");
                return -1;
            }
        }
    }
    if (!rt_m2_ensure_module(st, errcode, errbuf, errsz)) return -1;

    CUdeviceptr pc = ctx->dev_ptr, pbt = bt->dev_ptr, psl = slots->dev_ptr;
    CUdeviceptr pa = attn->dev_ptr, pe = err->dev_ptr;
    uint32_t uB = (uint32_t)B, um = (uint32_t)mbps;
    void *params[] = {&pc, &pbt, &psl, &pa, &pe, &uB, &um};
    return rt_m2_launch(st, RT_M2_FN_STEP_PREP, 1u, 1u, 1u, 256u, params, errcode, errbuf, errsz);
}

/* M2_BF16_GEMV x w out N K (M=1; out is bf16 or f32) */
static int rt_m2_bf16_gemv(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *x, *w, *out;
    int N = 0, K = 0;
    if (!rt_m2_slot(st, a[0], false, &x) || !rt_m2_slot(st, a[1], false, &w) ||
        !rt_m2_slot(st, a[2], false, &out) ||
        !rt_parse_int(a[3], &N) || !rt_parse_int(a[4], &K)) {
        RT_M2_ERR("ERR_INVALID_ARG", "M2_BF16_GEMV: bad args");
        return -1;
    }
    uint64_t n_w = 0;
    if (N < 1 || K < 8 || (K % 8) != 0 || !rt_m2_mul2((uint64_t)N, (uint64_t)K, &n_w)) {
        RT_M2_ERR("ERR_INVALID_ARG", "M2_BF16_GEMV: requires N>=1, K>=8, K%%8==0");
        return -1;
    }
    bool out_f32 = (out->dtype == DT_F32);
    if (!rt_m2_fits(x, DT_BF16, (uint64_t)K) || !rt_m2_fits(w, DT_BF16, n_w) ||
        !(out->dtype == DT_BF16 || out->dtype == DT_F32) || (uint64_t)out->numel < (uint64_t)N) {
        RT_M2_ERR("ERR_INVALID_ARG", "M2_BF16_GEMV: slot dtype or shape mismatch");
        return -1;
    }
    if (((x->dev_ptr & 15u) != 0u) || ((w->dev_ptr & 15u) != 0u)) {
        RT_M2_ERR("ERR_INVALID_ARG", "M2_BF16_GEMV: x and w must be 16-byte aligned");
        return -1;
    }
    if (rt_m2_overlap(out, x) || rt_m2_overlap(out, w)) {
        RT_M2_ERR("ERR_INVALID_ARG", "M2_BF16_GEMV: output aliasing forbidden");
        return -1;
    }
    if (!rt_m2_ensure_module(st, errcode, errbuf, errsz)) return -1;

    CUdeviceptr px = x->dev_ptr, pw = w->dev_ptr, po = out->dev_ptr;
    uint32_t uN = (uint32_t)N, uK = (uint32_t)K, uf = out_f32 ? 1u : 0u;
    void *params[] = {&px, &pw, &po, &uN, &uK, &uf};
    return rt_m2_launch(st, RT_M2_FN_BF16_GEMV_M1, (unsigned)((uN + 3u) / 4u), 1u, 1u, 128u,
                        params, errcode, errbuf, errsz);
}

/* Returns 1 handled OK, -1 handled error, 0 not an M2_ verb. */
static int rt_cuda_mamba2_try_dispatch(RtState *st, const char *verb, char **toks, int ntoks,
                                       char *payload, size_t psz, char *errcode, char *errbuf, size_t errsz) {
    (void)psz;
    if (strncmp(verb, "M2_", 3) != 0) return 0;
    payload[0] = '\0';
    static const struct { const char *name; int nargs; } verbs[] = {
        {"M2_PREPARE", 0},
        {"M2_CONV1D_SILU_PREFILL", 11},
        {"M2_CONV1D_SILU_STEP", 9},
        {"M2_SSD_SCAN_PREFILL", 16},
        {"M2_GROUP_RMSNORM_GATED", 10},
        {"M2_SSD_STEP", 19},
        {"M2_RELU2_BF16", 3},
        {"M2_NOPE_KV_WRITE_BF16", 10},
        {"M2_NOPE_PREFILL_QKV_BF16", 13},
        {"M2_BHSD_TO_BSD_BF16", 6},
        {"M2_STEP_PREP", 7},
        {"M2_BF16_GEMV", 5},
    };
    int vi = -1;
    for (int i = 0; i < (int)(sizeof(verbs) / sizeof(verbs[0])); ++i) {
        if (strcmp(verb, verbs[i].name) == 0) vi = i;
    }
    if (vi < 0) {
        RT_M2_ERR("ERR_PARSE", "unknown M2 verb");
        return -1;
    }
    if (ntoks != 3 + verbs[vi].nargs) {
        RT_M2_ERR("ERR_PARSE", "%s expects %d arguments", verb, verbs[vi].nargs);
        return -1;
    }
    if (!rt_m2_supported(st)) {
        RT_M2_ERR("ERR_UNSUPPORTED", "M2 kernels require a real NVIDIA CUDA device with sm_80 or newer");
        return -1;
    }
    char **a = toks + 3;
    switch (vi) {
    case 0: return rt_m2_ensure_module(st, errcode, errbuf, errsz) ? 1 : -1;
    case 1: return rt_m2_conv1d_prefill(st, a, errcode, errbuf, errsz);
    case 2: return rt_m2_conv1d_step(st, a, errcode, errbuf, errsz);
    case 3: return rt_m2_ssd_prefill(st, a, errcode, errbuf, errsz);
    case 4: return rt_m2_group_rmsnorm(st, a, errcode, errbuf, errsz);
    case 5: return rt_m2_ssd_step(st, a, errcode, errbuf, errsz);
    case 6: return rt_m2_relu2_bf16(st, a, errcode, errbuf, errsz);
    case 7: return rt_m2_nope_kv_write(st, a, errcode, errbuf, errsz);
    case 8: return rt_m2_nope_prefill_qkv(st, a, errcode, errbuf, errsz);
    case 9: return rt_m2_bhsd_to_bsd(st, a, errcode, errbuf, errsz);
    case 10: return rt_m2_step_prep(st, a, errcode, errbuf, errsz);
    case 11: return rt_m2_bf16_gemv(st, a, errcode, errbuf, errsz);
    default: return -1;
    }
}

#endif /* ALIEN_ML_RT_CUDA_MAMBA2_H */
