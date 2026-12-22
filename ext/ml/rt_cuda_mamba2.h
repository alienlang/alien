#ifndef ALIEN_ML_RT_CUDA_MAMBA2_H
#define ALIEN_ML_RT_CUDA_MAMBA2_H

/* -------------------------------------------------------------------------
 * Native Mamba-2 Structured State Space (SSD) & Hybrid Serving Kernels:
 * thin C11 CUDA driver wrappers. Pure-CPU validation, shape/overflow/aliasing/
 * alignment checks and split/grid planning live in
 * ext/ml/kernels/rt_w4c_omni_mamba2_leaves.aln (w4c_m2_plan_op).
 * Pure-Alien PTX overlay (rt_cuda_mamba2_ptx.h) is emitted at build time from
 * ext/ml/kernels/emit_mamba2.aln (13 entries, 0 .local, 0 spills, 0 B stack).
 * ------------------------------------------------------------------------- */

#include "rt_common.h"
#include <float.h>

#ifdef ALIEN_ML_HAVE_GENERATED_PTX
#ifndef ALIEN_ML_HAVE_W4C_LEAVES
#error "rt_cuda_mamba2.h requires -DALIEN_ML_HAVE_W4C_LEAVES + rt_w4c_omni_mamba2_leaves.o on PTX builds"
#endif
#include "rt_cuda_mamba2_ptx.h"
#endif


#ifdef ALIEN_ML_HAVE_W4C_LEAVES
extern int64_t w4c_m2_plan_op(const uint8_t *req, int64_t req_len, const uint8_t *slots, int64_t slots_len,
                              uint8_t *out, int64_t out_len);
#endif

enum {
    RT_M2_FN_CONV_PREFILL_Z0 = 0, RT_M2_FN_CONV_PREFILL_INIT, RT_M2_FN_CONV_STEP,
    RT_M2_FN_SSD_PREFILL, RT_M2_FN_GROUP_RMSNORM, RT_M2_FN_SSD_STEP_DIRECT, RT_M2_FN_SSD_STEP_SPLIT,
    RT_M2_FN_RELU2_BF16, RT_M2_FN_NOPE_KV_WRITE, RT_M2_FN_NOPE_PREFILL_QKV,
    RT_M2_FN_BHSD_TO_BSD, RT_M2_FN_STEP_PREP, RT_M2_FN_BF16_GEMV_M1, RT_M2_NFN
};

#define RT_M2_ERR(code, ...) do { \
        if (errcode) snprintf(errcode, 64, "%s", code); \
        if (errbuf && errsz > 0) snprintf(errbuf, errsz, __VA_ARGS__); \
    } while (0)

static bool rt_m2_supported(const RtState *st) {
    int arch = 0;
    return st->is_cuda && st->cu.loaded && !st->cu.is_mock &&
           strncmp(st->sm_arch, "sm_", 3) == 0 && rt_parse_int(st->sm_arch + 3, &arch) && arch >= 80;
}

static bool rt_m2_ensure_module(RtState *st, char *errcode, char *errbuf, size_t errsz) {
    if (st->cu.m2_mod) return true;
    if (st->cu.is_capturing) { RT_M2_ERR("ERR_CAPTURE", "run M2_PREPARE before CUDA Graph capture"); return false; }
#ifndef ALIEN_ML_HAVE_GENERATED_PTX
    RT_M2_ERR("ERR_NO_CUDA", "Mamba-2 built without generated PTX overlay");
    return false;
#else
    CUmodule mod = NULL;
    CUresult r = st->cu.cuModuleLoadDataEx(&mod, RT_M2_PTX, 0, NULL, NULL);
    if (r != CUDA_SUCCESS) { RT_M2_ERR("ERR_CUDA", "cuModuleLoadDataEx(mamba2) failed: %d", r); return false; }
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
            RT_M2_ERR("ERR_CUDA", "cuModuleGetFunction(%s) failed", names[i]);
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
        if (h == 0) { if (!((opt_mask >> i) & 1u)) return false; continue; }
        RtSlot *sl = rt_lookup_handle(st, h);
        if (!sl || !sl->is_cuda || !sl->dev_ptr) return false;
        s[i] = sl;
    }
    return true;
}

static bool rt_m2_raw_ints(char **a, int n, int64_t *dst) {
    for (int i = 0; i < n; ++i) { int v = 0; if (!rt_parse_int(a[i], &v)) return false; dst[i] = (int64_t)v; }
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

static int64_t rt_m2_plan(const W4cReq *req, RtSlot *const *s, int ns, int tag_i, const RtSlot *tag_ref,
                          W4cPlan *pl, char *errcode, char *errbuf, size_t errsz, const char *msg) {
    memset(pl, 0, sizeof(*pl));
#ifdef ALIEN_ML_HAVE_W4C_LEAVES
    W4cSlot ws[10];
    for (int i = 0; i < ns; ++i) ws[i] = w4c_pack_slot(s[i], i == tag_i && s[i] && s[i] == tag_ref);
    int64_t rc = w4c_m2_plan_op((const uint8_t *)req, (int64_t)sizeof(*req),
                                (const uint8_t *)ws, (int64_t)((size_t)ns * sizeof(W4cSlot)),
                                (uint8_t *)pl, (int64_t)sizeof(*pl));
    if (rc < 0) RT_M2_ERR("ERR_INVALID_ARG", "%s", msg);
    return rc;
#else
    (void)req; (void)s; (void)ns; (void)tag_i; (void)tag_ref; (void)msg;
    RT_M2_ERR("ERR_NO_CUDA", "mamba2 requires -DALIEN_ML_HAVE_W4C_LEAVES + rt_w4c_omni_mamba2_leaves.o");
    return -1;
#endif
}

static int rt_m2_launch(RtState *st, int fni, unsigned gx, unsigned gy, unsigned gz, unsigned bx,
                        void **params, char *errcode, char *errbuf, size_t errsz) {
    CUresult r = st->cu.cuLaunchKernel(st->cu.m2_fn[fni], gx, gy, gz, bx, 1u, 1u, 0, st->cu.stream, params, NULL);
    if (r != CUDA_SUCCESS) { RT_M2_ERR("ERR_CUDA", "cuLaunchKernel(mamba2 fn %d) failed: %d", fni, r); return -1; }
    st->cuda_launches++;
    return 1;
}

static int rt_m2_conv1d_prefill(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *s[5]; W4cReq req = {.op = 0}; W4cPlan pl;
    if (!rt_m2_slots(st, a, 5, 1u << 2, s) || !rt_m2_raw_ints(a + 5, 6, req.p)) {
        RT_M2_ERR("ERR_INVALID_ARG", "M2_CONV1D_SILU_PREFILL: bad handles or integers"); return -1;
    }
    if (rt_m2_plan(&req, s, 5, -1, NULL, &pl, errcode, errbuf, errsz, "M2_CONV1D_SILU_PREFILL: invalid dims/shape/alignment/aliasing") < 0) return -1;
    if (!rt_m2_ensure_module(st, errcode, errbuf, errsz)) return -1;
    CUdeviceptr p0 = s[0]->dev_ptr, p1 = s[1]->dev_ptr, p2 = s[2] ? s[2]->dev_ptr : 0, p3 = s[3]->dev_ptr, p4 = s[4]->dev_ptr;
    uint32_t uB = (uint32_t)req.p[0], uS = (uint32_t)req.p[1], uC = (uint32_t)req.p[2], ups = (uint32_t)req.p[3], ux = (uint32_t)req.p[4];
    void *params[] = {&p0, &p1, &p2, &p3, &p4, &uB, &uS, &uC, &ups, &ux};
    if (pl.fn == 0)
        return rt_m2_launch(st, RT_M2_FN_CONV_PREFILL_Z0, (unsigned)pl.gx, (unsigned)pl.gy, (unsigned)pl.gz, 256u, params, errcode, errbuf, errsz);
    if ((pl.flags & 1u) && st->cu.cuMemsetD8Async(p3, 0, (size_t)pl.v[0], st->cu.stream) != CUDA_SUCCESS) {
        RT_M2_ERR("ERR_CUDA", "M2_CONV1D_SILU_PREFILL: memset conv_state failed"); return -1;
    }
    return rt_m2_launch(st, RT_M2_FN_CONV_PREFILL_INIT, (unsigned)pl.gx, (unsigned)pl.gy, 1u, 256u, params, errcode, errbuf, errsz);
}

static int rt_m2_conv1d_step(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *s[5]; W4cReq req = {.op = 1}; W4cPlan pl;
    if (!rt_m2_slots(st, a, 5, 1u << 2, s) || !rt_m2_raw_ints(a + 5, 4, req.p)) {
        RT_M2_ERR("ERR_INVALID_ARG", "M2_CONV1D_SILU_STEP: bad handles or integers"); return -1;
    }
    if (rt_m2_plan(&req, s, 5, -1, NULL, &pl, errcode, errbuf, errsz, "M2_CONV1D_SILU_STEP: invalid dims/shape/alignment/aliasing") < 0) return -1;
    if (!rt_m2_ensure_module(st, errcode, errbuf, errsz)) return -1;
    CUdeviceptr p0 = s[0]->dev_ptr, p1 = s[1]->dev_ptr, p2 = s[2] ? s[2]->dev_ptr : 0, p3 = s[3]->dev_ptr, p4 = s[4]->dev_ptr;
    uint32_t uB = (uint32_t)req.p[0], uC = (uint32_t)req.p[1], ups = (uint32_t)req.p[2], ux = (uint32_t)req.p[3];
    void *params[] = {&p0, &p1, &p2, &p3, &p4, &uB, &uC, &ups, &ux};
    return rt_m2_launch(st, RT_M2_FN_CONV_STEP, (unsigned)pl.gx, (unsigned)pl.gy, 1u, 256u, params, errcode, errbuf, errsz);
}

static int rt_m2_ssd_prefill(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *s[7]; W4cReq req = {.op = 2}; W4cPlan pl;
    if (!rt_m2_slots(st, a, 7, 0u, s) || !rt_m2_raw_ints(a + 7, 9, req.p)) {
        RT_M2_ERR("ERR_INVALID_ARG", "M2_SSD_SCAN_PREFILL: bad handles or integers"); return -1;
    }
    if (rt_m2_plan(&req, s, 7, -1, NULL, &pl, errcode, errbuf, errsz, "M2_SSD_SCAN_PREFILL: invalid dims/shape/alignment/aliasing") < 0) return -1;
    if (!rt_m2_ensure_module(st, errcode, errbuf, errsz)) return -1;
    CUdeviceptr p[7]; for (int i = 0; i < 7; ++i) p[i] = s[i]->dev_ptr;
    uint32_t u[9]; for (int i = 0; i < 9; ++i) u[i] = (uint32_t)req.p[i];
    void *params[] = {&p[0], &p[1], &p[2], &p[3], &p[4], &p[5], &p[6],
                      &u[0], &u[1], &u[2], &u[3], &u[4], &u[5], &u[6], &u[7], &u[8]};
    return rt_m2_launch(st, RT_M2_FN_SSD_PREFILL, (unsigned)pl.gx, (unsigned)pl.gy, (unsigned)pl.gz, 256u, params, errcode, errbuf, errsz);
}

static int rt_m2_group_rmsnorm(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *s[4]; W4cReq req = {.op = 3}; W4cPlan pl; double eps_d = 0.0;
    if (!rt_m2_slots(st, a, 4, 0u, s) || !rt_m2_raw_ints(a + 4, 5, req.p) || !rt_m2_parse_f64(a[9], &eps_d) || !(eps_d >= 0.0)) {
        RT_M2_ERR("ERR_INVALID_ARG", "M2_GROUP_RMSNORM_GATED: bad args"); return -1;
    }
    if (rt_m2_plan(&req, s, 4, 3, s[0], &pl, errcode, errbuf, errsz, "M2_GROUP_RMSNORM_GATED: invalid dims/shape/aliasing") < 0) return -1;
    if (!rt_m2_ensure_module(st, errcode, errbuf, errsz)) return -1;
    CUdeviceptr p0 = s[0]->dev_ptr, p1 = s[1]->dev_ptr, p2 = s[2]->dev_ptr, p3 = s[3]->dev_ptr;
    uint32_t u[5]; for (int i = 0; i < 5; ++i) u[i] = (uint32_t)req.p[i];
    float eps = (float)eps_d;
    void *params[] = {&p0, &p1, &p2, &p3, &u[0], &u[1], &u[2], &u[3], &u[4], &eps};
    return rt_m2_launch(st, RT_M2_FN_GROUP_RMSNORM, (unsigned)pl.gx, 1u, 1u, 256u, params, errcode, errbuf, errsz);
}

static int rt_m2_ssd_step(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *s[10]; W4cReq req = {.op = 4}; W4cPlan pl; double eps_d = 0.0;
    if (!rt_m2_slots(st, a, 10, (1u << 8) | (1u << 9), s) || !rt_m2_raw_ints(a + 10, 8, req.p) ||
        !rt_m2_parse_f64(a[18], &eps_d) || !(eps_d >= 0.0)) {
        RT_M2_ERR("ERR_INVALID_ARG", "M2_SSD_STEP: bad args"); return -1;
    }
    if (rt_m2_plan(&req, s, 10, -1, NULL, &pl, errcode, errbuf, errsz, "M2_SSD_STEP: invalid dims/shape/alignment/aliasing") < 0) return -1;
    if (!rt_m2_ensure_module(st, errcode, errbuf, errsz)) return -1;
    CUdeviceptr p[10]; for (int i = 0; i < 10; ++i) p[i] = s[i] ? s[i]->dev_ptr : 0;
    uint32_t u[8]; for (int i = 0; i < 8; ++i) u[i] = (uint32_t)req.p[i];
    float eps = (float)eps_d;
    if (pl.flags & 1u) {
        void *params[] = {&p[0], &p[1], &p[2], &p[3], &p[4], &p[5], &p[6], &p[7], &p[8], &p[9],
                          &u[0], &u[1], &u[2], &u[3], &u[4], &u[5], &u[6], &u[7], &eps};
        return rt_m2_launch(st, RT_M2_FN_SSD_STEP_SPLIT, (unsigned)pl.gx, 1u, 1u, 256u, params, errcode, errbuf, errsz);
    }
    void *params[] = {&p[0], &p[1], &p[2], &p[3], &p[4], &p[5], &p[6], &p[7],
                      &u[0], &u[1], &u[2], &u[3], &u[4], &u[5], &u[6], &u[7], &eps};
    return rt_m2_launch(st, RT_M2_FN_SSD_STEP_DIRECT, (unsigned)pl.gx, 1u, 1u, 256u, params, errcode, errbuf, errsz);
}

static int rt_m2_relu2_bf16(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *s[2]; uint64_t numel = 0; W4cPlan pl;
    if (!rt_m2_slots(st, a, 2, 0u, s) || !rt_parse_u64(a[2], &numel)) {
        RT_M2_ERR("ERR_INVALID_ARG", "M2_RELU2_BF16 expects x out numel>=1"); return -1;
    }
    W4cReq req = {.op = 5, .p = {(int64_t)numel}};
    if (rt_m2_plan(&req, s, 2, 1, s[0], &pl, errcode, errbuf, errsz, "M2_RELU2_BF16: invalid numel/shape/alignment/aliasing") < 0) return -1;
    if (!rt_m2_ensure_module(st, errcode, errbuf, errsz)) return -1;
    CUdeviceptr px = s[0]->dev_ptr, po = s[1]->dev_ptr;
    void *params[] = {&px, &po, &numel};
    return rt_m2_launch(st, RT_M2_FN_RELU2_BF16, (unsigned)pl.gx, 1u, 1u, 256u, params, errcode, errbuf, errsz);
}

static int rt_m2_nope_kv_write(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *s[5]; W4cReq req = {.op = 6}; W4cPlan pl;
    if (!rt_m2_slots(st, a, 5, 0u, s) || !rt_m2_raw_ints(a + 5, 5, req.p)) {
        RT_M2_ERR("ERR_INVALID_ARG", "M2_NOPE_KV_WRITE_BF16: bad args"); return -1;
    }
    if (rt_m2_plan(&req, s, 5, -1, NULL, &pl, errcode, errbuf, errsz, "M2_NOPE_KV_WRITE_BF16: invalid dims/shape/aliasing") < 0) return -1;
    if (!rt_m2_ensure_module(st, errcode, errbuf, errsz)) return -1;
    CUdeviceptr p[5]; for (int i = 0; i < 5; ++i) p[i] = s[i]->dev_ptr;
    uint32_t u[5], ums = (uint32_t)pl.v[0];
    for (int i = 0; i < 5; ++i) u[i] = (uint32_t)req.p[i];
    void *params[] = {&p[0], &p[1], &p[2], &p[3], &p[4], &u[0], &u[1], &u[2], &u[3], &u[4], &ums};
    return rt_m2_launch(st, RT_M2_FN_NOPE_KV_WRITE, (unsigned)pl.gx, 1u, 1u, 256u, params, errcode, errbuf, errsz);
}

static int rt_m2_nope_prefill_qkv(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *s[7]; W4cReq req = {.op = 7}; W4cPlan pl;
    if (!rt_m2_slots(st, a, 7, 0u, s) || !rt_m2_raw_ints(a + 7, 6, req.p)) {
        RT_M2_ERR("ERR_INVALID_ARG", "M2_NOPE_PREFILL_QKV_BF16: bad args"); return -1;
    }
    if (rt_m2_plan(&req, s, 7, -1, NULL, &pl, errcode, errbuf, errsz, "M2_NOPE_PREFILL_QKV_BF16: invalid dims/shape/aliasing") < 0) return -1;
    if (!rt_m2_ensure_module(st, errcode, errbuf, errsz)) return -1;
    CUdeviceptr p[7]; for (int i = 0; i < 7; ++i) p[i] = s[i]->dev_ptr;
    uint32_t u[6], ums = (uint32_t)pl.v[0];
    for (int i = 0; i < 6; ++i) u[i] = (uint32_t)req.p[i];
    void *params[] = {&p[0], &p[1], &p[2], &p[3], &p[4], &p[5], &p[6], &u[0], &u[1], &u[2], &u[3], &u[4], &u[5], &ums};
    return rt_m2_launch(st, RT_M2_FN_NOPE_PREFILL_QKV, (unsigned)pl.gx, 1u, 1u, 256u, params, errcode, errbuf, errsz);
}

static int rt_m2_bhsd_to_bsd(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *s[2]; W4cReq req = {.op = 8}; W4cPlan pl;
    if (!rt_m2_slots(st, a, 2, 0u, s) || !rt_m2_raw_ints(a + 2, 4, req.p)) {
        RT_M2_ERR("ERR_INVALID_ARG", "M2_BHSD_TO_BSD_BF16: bad args"); return -1;
    }
    if (rt_m2_plan(&req, s, 2, -1, NULL, &pl, errcode, errbuf, errsz, "M2_BHSD_TO_BSD_BF16: invalid dims or distinct bf16 slots") < 0) return -1;
    if (!rt_m2_ensure_module(st, errcode, errbuf, errsz)) return -1;
    CUdeviceptr ps = s[0]->dev_ptr, pd = s[1]->dev_ptr;
    uint32_t u0 = (uint32_t)req.p[0], u1 = (uint32_t)req.p[1], u2 = (uint32_t)req.p[2], u3 = (uint32_t)req.p[3];
    void *params[] = {&ps, &pd, &u0, &u1, &u2, &u3};
    return rt_m2_launch(st, RT_M2_FN_BHSD_TO_BSD, (unsigned)pl.gx, 1u, 1u, 256u, params, errcode, errbuf, errsz);
}

static int rt_m2_step_prep(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *s[5]; W4cReq req = {.op = 9}; W4cPlan pl;
    if (!rt_m2_slots(st, a, 4, 0u, s) || !rt_m2_raw_ints(a + 4, 2, req.p) || !rt_m2_slots(st, a + 6, 1, 0u, s + 4)) {
        RT_M2_ERR("ERR_INVALID_ARG", "M2_STEP_PREP: bad args"); return -1;
    }
    if (rt_m2_plan(&req, s, 5, -1, NULL, &pl, errcode, errbuf, errsz, "M2_STEP_PREP: invalid dims/i32 slots/aliasing") < 0) return -1;
    if (!rt_m2_ensure_module(st, errcode, errbuf, errsz)) return -1;
    CUdeviceptr p[5]; for (int i = 0; i < 5; ++i) p[i] = s[i]->dev_ptr;
    uint32_t uB = (uint32_t)req.p[0], um = (uint32_t)req.p[1];
    void *params[] = {&p[0], &p[1], &p[2], &p[3], &p[4], &uB, &um};
    return rt_m2_launch(st, RT_M2_FN_STEP_PREP, 1u, 1u, 1u, 256u, params, errcode, errbuf, errsz);
}

static int rt_m2_bf16_gemv(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *s[3]; W4cReq req = {.op = 10}; W4cPlan pl;
    if (!rt_m2_slots(st, a, 3, 0u, s) || !rt_m2_raw_ints(a + 3, 2, req.p)) {
        RT_M2_ERR("ERR_INVALID_ARG", "M2_BF16_GEMV: bad args"); return -1;
    }
    if (rt_m2_plan(&req, s, 3, -1, NULL, &pl, errcode, errbuf, errsz, "M2_BF16_GEMV: invalid dims/slots/alignment/aliasing") < 0) return -1;
    if (!rt_m2_ensure_module(st, errcode, errbuf, errsz)) return -1;
    CUdeviceptr px = s[0]->dev_ptr, pw = s[1]->dev_ptr, po = s[2]->dev_ptr;
    uint32_t uN = (uint32_t)req.p[0], uK = (uint32_t)req.p[1], uf = (uint32_t)pl.flags;
    void *params[] = {&px, &pw, &po, &uN, &uK, &uf};
    return rt_m2_launch(st, RT_M2_FN_BF16_GEMV_M1, (unsigned)pl.gx, 1u, 1u, 128u, params, errcode, errbuf, errsz);
}

static int rt_cuda_mamba2_try_dispatch(RtState *st, const char *verb, char **toks, int ntoks,
                                       char *payload, size_t psz, char *errcode, char *errbuf, size_t errsz) {
    (void)psz;
    if (strncmp(verb, "M2_", 3) != 0) return 0;
    payload[0] = '\0';
    static const struct { const char *name; int nargs; } verbs[] = {
        {"M2_PREPARE", 0}, {"M2_CONV1D_SILU_PREFILL", 11}, {"M2_CONV1D_SILU_STEP", 9}, {"M2_SSD_SCAN_PREFILL", 16},
        {"M2_GROUP_RMSNORM_GATED", 10}, {"M2_SSD_STEP", 19}, {"M2_RELU2_BF16", 3}, {"M2_NOPE_KV_WRITE_BF16", 10},
        {"M2_NOPE_PREFILL_QKV_BF16", 13}, {"M2_BHSD_TO_BSD_BF16", 6}, {"M2_STEP_PREP", 7}, {"M2_BF16_GEMV", 5},
    };
    int vi = -1;
    for (int i = 0; i < (int)(sizeof(verbs) / sizeof(verbs[0])); ++i)
        if (strcmp(verb, verbs[i].name) == 0) vi = i;
    if (vi < 0) { RT_M2_ERR("ERR_PARSE", "unknown M2 verb"); return -1; }
    if (ntoks != 3 + verbs[vi].nargs) { RT_M2_ERR("ERR_PARSE", "%s expects %d arguments", verb, verbs[vi].nargs); return -1; }
    if (!rt_m2_supported(st)) { RT_M2_ERR("ERR_UNSUPPORTED", "M2 kernels require a real NVIDIA CUDA device with sm_80 or newer"); return -1; }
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
