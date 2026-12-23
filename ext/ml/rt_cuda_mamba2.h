#ifndef ALIEN_ML_RT_CUDA_MAMBA2_H
#define ALIEN_ML_RT_CUDA_MAMBA2_H

/* -------------------------------------------------------------------------
 * Native Mamba-2 Structured State Space (SSD) & Hybrid Serving Kernels:
 * thin C11 CUDA driver wrappers. Pure-CPU validation, shape/overflow/aliasing/
 * alignment checks and split/grid planning live in
 * ext/ml/kernels/rt_w4c_omni_mamba2_leaves.aln (w4c_m2_plan_op).
 * Wave C8D-1 arch gating, verb/arity classification, f64->f32 eps validation,
 * and unified launch parameter schedule construction live in
 * ext/ml/kernels/rt_c8d1_ssm_leaves.aln (c8d1_m2_*).
 * Pure-Alien PTX overlay (rt_cuda_mamba2_ptx.h) is emitted at build time from
 * ext/ml/kernels/emit_mamba2.aln (13 entries, 0 .local, 0 spills, 0 B stack).
 * ------------------------------------------------------------------------- */

#include "rt_common.h"
#include <float.h>

#ifdef ALIEN_ML_HAVE_GENERATED_PTX
#ifndef ALIEN_ML_HAVE_W4C_LEAVES
#error "rt_cuda_mamba2.h requires -DALIEN_ML_HAVE_W4C_LEAVES + rt_w4c_omni_mamba2_leaves.o on PTX builds"
#endif
#ifndef ALIEN_ML_HAVE_C8D1_LEAVES
#error "rt_cuda_mamba2.h requires -DALIEN_ML_HAVE_C8D1_LEAVES + rt_c8d1_ssm_leaves.o on PTX builds"
#endif
#include "rt_cuda_mamba2_ptx.h"
#endif

#ifdef ALIEN_ML_HAVE_W4C_LEAVES
#ifndef ALIEN_ML_HAVE_C8D1_LEAVES
#error "rt_cuda_mamba2.h requires -DALIEN_ML_HAVE_C8D1_LEAVES + rt_c8d1_ssm_leaves.o"
#endif
extern int64_t w4c_m2_plan_op(const uint8_t *req, int64_t req_len, const uint8_t *slots, int64_t slots_len,
                              uint8_t *out, int64_t out_len);
extern int64_t c8d1_m2_check_supported(int64_t is_cuda, int64_t loaded, int64_t is_mock, const uint8_t *sm, int64_t n);
extern int64_t c8d1_m2_classify_verb(const uint8_t *verb, int64_t vlen, int64_t ntoks, uint8_t *out, int64_t olen);
extern int64_t c8d1_m2_build_launch(int64_t op, const uint8_t *pl, int64_t plen, int64_t eps_bits, int64_t has_eps,
                                    uint8_t *out, int64_t olen);
#endif

enum {
    RT_M2_FN_CONV_PREFILL_Z0 = 0, RT_M2_FN_CONV_PREFILL_INIT, RT_M2_FN_CONV_STEP,
    RT_M2_FN_SSD_PREFILL, RT_M2_FN_GROUP_RMSNORM, RT_M2_FN_SSD_STEP_DIRECT, RT_M2_FN_SSD_STEP_SPLIT,
    RT_M2_FN_RELU2_BF16, RT_M2_FN_NOPE_KV_WRITE, RT_M2_FN_NOPE_PREFILL_QKV,
    RT_M2_FN_BHSD_TO_BSD, RT_M2_FN_STEP_PREP, RT_M2_FN_BF16_GEMV_M1, RT_M2_NFN
};

typedef struct {
    int64_t fn, gx, gy, gz, bx, need_memset_p3, memset_bytes;
    uint32_t derived_u32, eps_f32_bits, nparams;
    uint8_t tags[28];
} RtM2LaunchDesc;

_Static_assert(sizeof(RtM2LaunchDesc) == 96 && offsetof(RtM2LaunchDesc, derived_u32) == 56 &&
                   offsetof(RtM2LaunchDesc, nparams) == 64 && offsetof(RtM2LaunchDesc, tags) == 68,
               "RtM2LaunchDesc layout must match c8d1_m2_build_launch");

static int rt_m2_fail(char *errcode, const char *code, char *errbuf, size_t errsz, const char *fmt, ...)
    __attribute__((format(printf, 5, 6)));
static int rt_m2_fail(char *errcode, const char *code, char *errbuf, size_t errsz, const char *fmt, ...) {
    if (errcode) snprintf(errcode, 64, "%s", code);
    if (errbuf && errsz > 0) {
        va_list ap;
        va_start(ap, fmt);
        vsnprintf(errbuf, errsz, fmt, ap);
        va_end(ap);
    }
    return -1;
}

#ifdef ALIEN_ML_HAVE_W4C_LEAVES
static bool rt_m2_ensure_module(RtState *st, char *errcode, char *errbuf, size_t errsz) {
    if (st->cu.m2_mod) return true;
    if (st->cu.is_capturing) {
        (void)rt_m2_fail(errcode, "ERR_CAPTURE", errbuf, errsz, "run M2_PREPARE before CUDA Graph capture");
        return false;
    }
#ifndef ALIEN_ML_HAVE_GENERATED_PTX
    (void)rt_m2_fail(errcode, "ERR_NO_CUDA", errbuf, errsz, "Mamba-2 built without generated PTX overlay");
    return false;
#else
    CUmodule mod = NULL;
    CUresult r = st->cu.cuModuleLoadDataEx(&mod, RT_M2_PTX, 0, NULL, NULL);
    if (r != CUDA_SUCCESS) {
        (void)rt_m2_fail(errcode, "ERR_CUDA", errbuf, errsz, "cuModuleLoadDataEx(mamba2) failed: %d", r);
        return false;
    }
    static const char *const names[RT_M2_NFN] = {
        "m2_conv1d_silu_prefill_z0", "m2_conv1d_silu_prefill_init", "m2_conv1d_silu_step",
        "m2_ssd_scan_prefill", "m2_group_rmsnorm_gated", "m2_ssd_step_direct", "m2_ssd_step_split",
        "m2_relu2_bf16", "m2_nope_kv_write_bf16", "m2_nope_prefill_qkv_bf16",
        "m2_bhsd_to_bsd_bf16", "m2_step_prep", "m2_bf16_gemv_m1"
    };
    CUfunction fn[RT_M2_NFN];
    for (int i = 0; i < RT_M2_NFN; ++i) {
        if (st->cu.cuModuleGetFunction(&fn[i], mod, names[i]) != CUDA_SUCCESS) {
            st->cu.cuModuleUnload(mod);
            (void)rt_m2_fail(errcode, "ERR_CUDA", errbuf, errsz, "cuModuleGetFunction(%s) failed", names[i]);
            return false;
        }
    }
    memcpy(st->cu.m2_fn, fn, sizeof(fn));
    st->cu.m2_mod = mod;
    return true;
#endif
}

static bool rt_m2_slots(RtState *st, char **a, int n, uint32_t opt_mask, RtSlot **s) {
    for (int i = 0; i < n; ++i) {
        uint64_t h = 0;
        s[i] = NULL;
        if (!rt_parse_u64(a[i], &h)) return false;
        if (h == 0) {
            if (!((opt_mask >> i) & 1u)) return false;
            continue;
        }
        RtSlot *sl = rt_lookup_handle(st, h);
        if (!sl || !sl->is_cuda || !sl->dev_ptr) return false;
        s[i] = sl;
    }
    return true;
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
#endif /* ALIEN_ML_HAVE_W4C_LEAVES */

static int rt_cuda_mamba2_try_dispatch(RtState *st, const char *verb, char **toks, int ntoks,
                                       char *payload, size_t psz, char *errcode, char *errbuf, size_t errsz) {
    (void)psz;
    if (strncmp(verb, "M2_", 3) != 0) return 0;
    payload[0] = '\0';
#ifndef ALIEN_ML_HAVE_W4C_LEAVES
    (void)st;
    (void)toks;
    (void)ntoks;
    return rt_m2_fail(errcode, "ERR_NO_CUDA", errbuf, errsz,
                      "mamba2 requires -DALIEN_ML_HAVE_W4C_LEAVES + rt_w4c_omni_mamba2_leaves.o");
#else
    int64_t vspec[8] = {0};
    int64_t vrc = c8d1_m2_classify_verb((const uint8_t *)verb, (int64_t)strnlen(verb, 36u), ntoks,
                                        (uint8_t *)vspec, (int64_t)sizeof(vspec));
    if (vrc == 0) return 0;
    if (vrc == -2) return rt_m2_fail(errcode, "ERR_PARSE", errbuf, errsz, "unknown M2 verb");
    if (vrc < 0) return rt_m2_fail(errcode, "ERR_PARSE", errbuf, errsz, "%s expects %d arguments", verb, (int)vspec[0]);
    if (!c8d1_m2_check_supported(st->is_cuda ? 1 : 0, st->cu.loaded ? 1 : 0, st->cu.is_mock ? 1 : 0,
                                 (const uint8_t *)st->sm_arch, (int64_t)strnlen(st->sm_arch, sizeof(st->sm_arch))))
        return rt_m2_fail(errcode, "ERR_UNSUPPORTED", errbuf, errsz,
                          "M2 kernels require a real NVIDIA CUDA device with sm_80 or newer");
    if (vrc == 1) return rt_m2_ensure_module(st, errcode, errbuf, errsz) ? 1 : -1;
    char **a = toks + 3;
    int op = (int)vspec[1], ns = (int)vspec[2], ni = (int)vspec[4];
    uint32_t opt_mask = (uint32_t)vspec[3];
    int fl = (int)vspec[5], tag_i = (int)vspec[6], tag_ref_i = (int)vspec[7];
    RtSlot *s[10] = {0};
    W4cReq req = {.op = (uint64_t)op};
    uint64_t u64_0 = 0;
    double eps_d = 0.0;
    bool ok = true;
    if (fl & 4) {
        ok = rt_m2_slots(st, a, 4, 0u, s) && rt_m2_slots(st, a + 6, 1, 0u, s + 4);
        for (int i = 0; ok && i < 2; ++i) {
            int iv = 0;
            ok = rt_parse_int(a[4 + i], &iv);
            req.p[i] = (int64_t)iv;
        }
    } else {
        ok = rt_m2_slots(st, a, ns, opt_mask, s);
        if (ok && (fl & 2)) {
            ok = rt_parse_u64(a[ns], &u64_0);
            req.p[0] = (int64_t)u64_0;
        } else {
            for (int i = 0; ok && i < ni; ++i) {
                int iv = 0;
                ok = rt_parse_int(a[ns + i], &iv);
                req.p[i] = (int64_t)iv;
            }
        }
        if (ok && (fl & 1)) ok = rt_m2_parse_f64(a[ns + ni], &eps_d);
    }
    if (!ok) return rt_m2_fail(errcode, "ERR_INVALID_ARG", errbuf, errsz, "%s: bad args", verb);
    if (eps_d < 0.0)
        return rt_m2_fail(errcode, "ERR_INVALID_ARG", errbuf, errsz, "%s: invalid eps", verb);
    int64_t eps_bits = 0;
    memcpy(&eps_bits, &eps_d, 8);
    W4cSlot ws[10];
    const RtSlot *tref = (tag_ref_i >= 0) ? s[tag_ref_i] : NULL;
    for (int i = 0; i < ns; ++i) ws[i] = w4c_pack_slot(s[i], i == tag_i && s[i] && s[i] == tref);
    W4cPlan pl = {0};
    RtM2LaunchDesc ld = {0};
    if (w4c_m2_plan_op((const uint8_t *)&req, (int64_t)sizeof(req), (const uint8_t *)ws,
                       (int64_t)((size_t)ns * sizeof(W4cSlot)), (uint8_t *)&pl, (int64_t)sizeof(pl)) < 0 ||
        c8d1_m2_build_launch(op, (const uint8_t *)&pl, (int64_t)sizeof(pl), eps_bits, (fl & 1) ? 1 : 0,
                             (uint8_t *)&ld, (int64_t)sizeof(ld)) < 0 ||
        ld.nparams > 20 || (uint64_t)ld.fn >= RT_M2_NFN)
        return rt_m2_fail(errcode, "ERR_INVALID_ARG", errbuf, errsz, "%s: invalid dims/shape/alignment/aliasing", verb);
    if (!rt_m2_ensure_module(st, errcode, errbuf, errsz)) return -1;
    CUdeviceptr p[10] = {0};
    for (int i = 0; i < ns; ++i) p[i] = s[i] ? s[i]->dev_ptr : 0;
    uint32_t u[9] = {0};
    for (int i = 0; i < ni; ++i) u[i] = (uint32_t)req.p[i];
    if (ld.need_memset_p3 && st->cu.cuMemsetD8Async(p[3], 0, (size_t)ld.memset_bytes, st->cu.stream) != CUDA_SUCCESS)
        return rt_m2_fail(errcode, "ERR_CUDA", errbuf, errsz, "M2_CONV1D_SILU_PREFILL: memset conv_state failed");
    float eps = 0.0f;
    memcpy(&eps, &ld.eps_f32_bits, 4);
    void *params[20];
    for (uint32_t i = 0; i < ld.nparams; ++i) {
        int cat = ld.tags[i] >> 4, idx = ld.tags[i] & 15;
        if (cat == 1) params[i] = &p[idx];
        else if (cat == 2) params[i] = &u[idx];
        else if (cat == 3) params[i] = &u64_0;
        else if (cat == 4) params[i] = &eps;
        else params[i] = &ld.derived_u32;
    }
    CUresult r = st->cu.cuLaunchKernel(st->cu.m2_fn[ld.fn], (unsigned)ld.gx, (unsigned)ld.gy, (unsigned)ld.gz,
                                       (unsigned)ld.bx, 1u, 1u, 0, st->cu.stream, params, NULL);
    if (r != CUDA_SUCCESS)
        return rt_m2_fail(errcode, "ERR_CUDA", errbuf, errsz, "cuLaunchKernel(mamba2 fn %lld) failed: %d",
                          (long long)ld.fn, r);
    st->cuda_launches++;
    return 1;
#endif
}

#endif /* ALIEN_ML_RT_CUDA_MAMBA2_H */
