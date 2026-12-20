/* Standalone compiled translation unit for Alien-ML Hopper (sm_90a) modular microkernels:
 *   - Persistent 4-stage WGMMA + TMA 2D Store Grouped & Dense GEMM (BF16 / FP8 E4M3)
 *   - Persistent 3-WG Double-Buffered-Q + 3D TMA Store FA3 (BF16 & FP8 E4M3, D=128)
 *   - Single-barrier streaming BF16 residual_rmsnorm (sm_90a only; A100 stays on rt_xf_fast)
 * Compiled as a separate -fPIC TU linked into alien-ml-rt and libalien_ml_rt.so so PTX and
 * loader code stay outside alien_ml_rt.c's single-TU header include footprint.
 */
#include "rt_common.h"
#include "rt_cuda_hopper_soc.h"
#include "rt_cuda_hopper_soc_ptx.c"

#define RT_HSOC_CU_ATTR_MAX_DYN_SMEM 8

static inline bool rt_hopper_soc_rms_enabled(void) {
    const char *e = getenv("ALIEN_ML_DISABLE_HSOC_RMSNORM");
    return !(e && strcmp(e, "1") == 0);
}

bool rt_hopper_soc_fa3_enabled(void) {
    const char *e = getenv("ALIEN_ML_DISABLE_HSOC_FA3");
    return !(e && strcmp(e, "1") == 0);
}

/* O(1) lock-free per-session loader for sm_90a residual RMSNorm.
 * Caches ineligible architectures (sm_80, sm_100, etc.) as -1 on the first call so A100/Blackwell
 * never repeat getenv() or cuDeviceGetAttribute() on the hot path. Never loads during capture. */
static bool rt_hopper_soc_rms_ensure(RtState *st, bool is_capturing,
                                     CUfunction *out_d8192, CUfunction *out_gen) {
    if (!st || !st->cu.loaded || st->cu.is_mock || st->poisoned) return false;
    if (st->cu.hsoc_rms_state == 1) {
        if (out_d8192) *out_d8192 = st->cu.hsoc_rms_d8192;
        if (out_gen)   *out_gen   = st->cu.hsoc_rms_gen;
        return st->cu.hsoc_rms_d8192 != NULL && st->cu.hsoc_rms_gen != NULL;
    }
    if (st->cu.hsoc_rms_state < 0) return false;
    if (!rt_hopper_soc_rms_enabled()) {
        st->cu.hsoc_rms_state = -1;
        return false;
    }
    int maj = 0, min_cc = 0;
    if (!st->cu.cuDeviceGetAttribute ||
        !st->cu.cuModuleLoadDataEx || !st->cu.cuModuleGetFunction ||
        st->cu.cuDeviceGetAttribute(&maj, 75, st->cu.dev) != CUDA_SUCCESS ||
        st->cu.cuDeviceGetAttribute(&min_cc, 76, st->cu.dev) != CUDA_SUCCESS ||
        !(maj == 9 && min_cc == 0)) {
        st->cu.hsoc_rms_state = -1;
        return false;
    }
    if (is_capturing) return false;
    CUmodule mod = NULL;
    if (st->cu.cuModuleLoadDataEx(&mod, RT_HOPPER_SOC_RMS_SM90A_PTX, 0, NULL, NULL) != CUDA_SUCCESS || !mod) {
        st->cu.hsoc_rms_state = -1;
        return false;
    }
    CUfunction f8 = NULL, fg = NULL;
    if (st->cu.cuModuleGetFunction(&f8, mod, "alien_hopper_res_rmsnorm_bf16_d8192") != CUDA_SUCCESS ||
        st->cu.cuModuleGetFunction(&fg, mod, "alien_hopper_res_rmsnorm_bf16_gen") != CUDA_SUCCESS ||
        !f8 || !fg) {
        if (st->cu.cuModuleUnload) (void)st->cu.cuModuleUnload(mod);
        st->cu.hsoc_rms_state = -1;
        return false;
    }
    st->cu.hsoc_rms_mod   = mod;
    st->cu.hsoc_rms_d8192 = f8;
    st->cu.hsoc_rms_gen   = fg;
    st->cu.hsoc_rms_state = 1;
    if (out_d8192) *out_d8192 = f8;
    if (out_gen)   *out_gen   = fg;
    return true;
}

/* Attempts Hopper sm_90a streaming BF16 residual_rmsnorm.
 * Returns: 1 = launched, 0 = ineligible (caller falls back to rt_xf_fast), -1 = launch error. */
int rt_hopper_soc_res_rmsnorm_bf16(
    RtState *st, CUdeviceptr px, CUdeviceptr pr, CUdeviceptr pw,
    CUdeviceptr pxs, CUdeviceptr py, int M, int D, float eps,
    bool is_capturing, bool *out_cap_fail,
    char *errcode, char *errbuf, size_t errsz
) {
    if (out_cap_fail) *out_cap_fail = false;
    /* Only route D >= 2048 (width >= 256 uint4s) so every thread in the 256T/512T CTA does work. */
    if (!st || !st->cu.loaded || M <= 0 || D < 2048 || D > 8192 || (D & 7) != 0) return 0;
    if ((px & 15u) || (pr & 15u) || (pw & 15u) || (py & 15u) || (pxs && (pxs & 15u))) return 0;
    CUfunction fn_d8192 = NULL, fn_gen = NULL;
    if (!rt_hopper_soc_rms_ensure(st, is_capturing, &fn_d8192, &fn_gen)) return 0;
    float invD = 1.0f / (float)D;
    CUresult cr;
    if (D == 8192 && pxs != 0) {
        void *args[] = { &px, &pr, &pw, &pxs, &py, &M, &eps, &invD };
        cr = st->cu.cuLaunchKernel(fn_d8192, (unsigned)M, 1u, 1u, 512u, 1u, 1u, 0u, st->cu.stream, args, NULL);
    } else {
        int width = D / 8;
        void *args[] = { &px, &pr, &pw, &pxs, &py, &M, &width, &eps, &invD };
        cr = st->cu.cuLaunchKernel(fn_gen, (unsigned)M, 1u, 1u, 256u, 1u, 1u, 0u, st->cu.stream, args, NULL);
    }
    if (cr != CUDA_SUCCESS) {
        if (st->cu.is_capturing && out_cap_fail) *out_cap_fail = true;
        if (errcode) snprintf(errcode, 64, "%s", "ERR_CUDA");
        if (errbuf && errsz > 0) snprintf(errbuf, errsz, "hopper_soc residual_rmsnorm launch failed: %d", (int)cr);
        return -1;
    }
    st->cuda_launches++;
    st->cu.hsoc_rms_launches++;
    return 1;
}

void rt_hopper_soc_90a_free_ex(RtState *st, RtHopperSoc90a *s, CUmodule *out_defer_mod) {
    if (out_defer_mod) *out_defer_mod = NULL;
    if (!s || !s->mod) { if (s) memset(s, 0, sizeof(*s)); return; }
    bool cap_blocked = st && (st->cu.is_capturing || st->cu.capture_stuck);
    if (st && st->cu.loaded && !st->poisoned && !cap_blocked && st->cu.cuModuleUnload) {
        (void)st->cu.cuModuleUnload(s->mod);
    } else if (cap_blocked && out_defer_mod) {
        *out_defer_mod = s->mod;
    }
    memset(s, 0, sizeof(*s));
}

void rt_hopper_soc_90a_init(RtState *st, RtHopperSoc90a *s, RtHopperSocSetAttrFn fn_set_attr) {
    memset(s, 0, sizeof(*s));
    if (!st || !fn_set_attr || !st->cu.cuModuleLoadDataEx || !st->cu.cuModuleGetFunction) return;
    CUmodule mod = NULL;
    if (st->cu.cuModuleLoadDataEx(&mod, RT_HOPPER_SOC_SM90A_PTX, 0, NULL, NULL) != CUDA_SUCCESS || !mod)
        return;
    bool ok =
        st->cu.cuModuleGetFunction(&s->fn_gg_bf16_c1,    mod, "alien_hopper_ggemm_bf16_c1")   == CUDA_SUCCESS &&
        st->cu.cuModuleGetFunction(&s->fn_gg_fp8_c1,     mod, "alien_hopper_ggemm_fp8_c1")    == CUDA_SUCCESS &&
        st->cu.cuModuleGetFunction(&s->fn_fa3_bf16_s2q2, mod, "alien_hopper_fa3_bf16_s2q2")   == CUDA_SUCCESS &&
        st->cu.cuModuleGetFunction(&s->fn_fa3_fp8_bc128, mod, "alien_hopper_fa3_fp8_bc128")   == CUDA_SUCCESS;
    if (ok) {
        ok = fn_set_attr(s->fn_gg_bf16_c1,    RT_HSOC_CU_ATTR_MAX_DYN_SMEM, RT_HSOC_GG_SMEM_B)  == CUDA_SUCCESS &&
             fn_set_attr(s->fn_gg_fp8_c1,     RT_HSOC_CU_ATTR_MAX_DYN_SMEM, RT_HSOC_GG_SMEM_B)  == CUDA_SUCCESS &&
             fn_set_attr(s->fn_fa3_bf16_s2q2, RT_HSOC_CU_ATTR_MAX_DYN_SMEM, RT_HSOC_FA3_SMEM_B) == CUDA_SUCCESS &&
             fn_set_attr(s->fn_fa3_fp8_bc128, RT_HSOC_CU_ATTR_MAX_DYN_SMEM, RT_HSOC_FA3_SMEM_B) == CUDA_SUCCESS;
    }
    if (!ok) {
        if (st->cu.cuModuleUnload) (void)st->cu.cuModuleUnload(mod);
        memset(s, 0, sizeof(*s));
        return;
    }
    s->mod   = mod;
    s->ready = true;
}

CUresult rt_hopper_soc_fa3_bf16_launch(
    RtState *st, const RtHopperSoc90a *hsoc,
    const void *tmq, const void *tmk, const void *tmv, const void *tmo,
    CUdeviceptr out, CUdeviceptr lse_or_zero, CUdeviceptr norm_or_zero,
    int32_t B, int32_t Sq, int32_t Sk, int32_t H, int32_t H_kv,
    float eff_scale, int32_t m_i32, int32_t use_tma_o, unsigned int gx_pers
) {
    void *hargs[] = {
        (void *)(uintptr_t)tmq, (void *)(uintptr_t)tmk, (void *)(uintptr_t)tmv, (void *)(uintptr_t)tmo,
        &out, &lse_or_zero, &norm_or_zero,
        &B, &Sq, &Sk, &H, &H_kv, &eff_scale, &m_i32, &use_tma_o
    };
    CUresult hcr = st->cu.cuLaunchKernel(hsoc->fn_fa3_bf16_s2q2, gx_pers, 1u, 1u,
                                         384u, 1u, 1u, (unsigned int)RT_HSOC_FA3_SMEM_B, st->cu.stream, hargs, NULL);
    if (hcr == CUDA_SUCCESS) st->cu.hsoc_fa3_bf16_launches++;
    return hcr;
}

CUresult rt_hopper_soc_fa3_fp8_launch(
    RtState *st, const RtHopperSoc90a *hsoc,
    const void *tmq, const void *tmk, const void *tmv, const void *tmo,
    CUdeviceptr out, CUdeviceptr lse_or_zero,
    int32_t B, int32_t Sq, int32_t Sk, int32_t H, int32_t H_kv,
    float eff_scale, float out_scale, int32_t causal, int32_t use_tma_o, unsigned int gx_pers
) {
    void *hargs[] = {
        (void *)(uintptr_t)tmq, (void *)(uintptr_t)tmk, (void *)(uintptr_t)tmv, (void *)(uintptr_t)tmo,
        &out, &lse_or_zero,
        &B, &Sq, &Sk, &H, &H_kv, &eff_scale, &out_scale, &causal, &use_tma_o
    };
    CUresult hcr = st->cu.cuLaunchKernel(hsoc->fn_fa3_fp8_bc128, gx_pers, 1u, 1u,
                                         384u, 1u, 1u, (unsigned int)RT_HSOC_FA3_SMEM_B, st->cu.stream, hargs, NULL);
    if (hcr == CUDA_SUCCESS) st->cu.hsoc_fa3_fp8_launches++;
    return hcr;
}

CUresult rt_hopper_soc_ggemm_launch(
    RtState *st, const RtHopperSoc90a *hsoc, bool is_fp8,
    const void *tmx, const void *tmw, const void *tmo,
    CUdeviceptr offsets_i32, CUdeviceptr bias_or_zero, CUdeviceptr alpha_f32_or_zero, CUdeviceptr out,
    int32_t G, int32_t total_M, int32_t K, int32_t N,
    float ab_scale, float out_inv_scale, int32_t ep_i32, int32_t bf_i32, int32_t flags, unsigned int sms
) {
    CUfunction hfn = is_fp8 ? hsoc->fn_gg_fp8_c1 : hsoc->fn_gg_bf16_c1;
    void *hargs[] = {
        (void *)(uintptr_t)tmx, (void *)(uintptr_t)tmw, (void *)(uintptr_t)tmo,
        &offsets_i32, &bias_or_zero, &alpha_f32_or_zero, &out,
        &G, &total_M, &K, &N, &ab_scale, &out_inv_scale, &ep_i32, &bf_i32, &flags
    };
    CUresult hcr = st->cu.cuLaunchKernel(hfn, sms, 1u, 1u, 384u, 1u, 1u,
                                         (unsigned int)RT_HSOC_GG_SMEM_B, st->cu.stream, hargs, NULL);
    if (hcr == CUDA_SUCCESS) st->cu.hsoc_gg_launches++;
    return hcr;
}
