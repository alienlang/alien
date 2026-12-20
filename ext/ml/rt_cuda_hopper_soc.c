/* Standalone compiled translation unit for Alien-ML Hopper (sm_90a) modular microkernels.
 * PTX is generated purely from Alien (lib/ml/cuda_hopper_sm90a_isa.aln + ext/ml/hopper/hopper_*.aln)
 * into a build-time overlay (RT_HSOC_HAVE_GENERATED_PTX); zero checked-in PTX dumps exist in git.
 */
#include "rt_common.h"
#include "rt_cuda_hopper_soc.h"
#ifdef RT_HSOC_HAVE_GENERATED_PTX
#include "rt_cuda_hopper_soc_ptx.c"
#endif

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
    if (!st || !st->cu.loaded || st->cu.is_mock || st->poisoned || st->cu.capture_stuck) return false;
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
    if (is_capturing || st->cu.is_capturing || st->cu.capture_stuck) return false;
#ifdef RT_HSOC_HAVE_GENERATED_PTX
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
#else
    (void)out_d8192;
    (void)out_gen;
    st->cu.hsoc_rms_state = -1;
    return false;
#endif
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
    if (!st || !st->cu.loaded || !st->cu.cuLaunchKernel || !px || !pr || !pw || !py ||
        M <= 0 || D < 2048 || D > 8192 || (D & 7) != 0 || !isfinite(eps) || eps < 0.0f) return 0;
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
    if (!s) return;
    memset(s, 0, sizeof(*s));
    if (!st || !st->cu.loaded || st->poisoned || st->cu.is_capturing || st->cu.capture_stuck ||
        !fn_set_attr || !st->cu.cuModuleLoadDataEx || !st->cu.cuModuleGetFunction) return;
#ifdef RT_HSOC_HAVE_GENERATED_PTX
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
#endif
}

CUresult rt_hopper_soc_fa3_bf16_launch(
    RtState *st, const RtHopperSoc90a *hsoc,
    const void *tmq, const void *tmk, const void *tmv, const void *tmo,
    CUdeviceptr out, CUdeviceptr lse_or_zero, CUdeviceptr norm_or_zero,
    int32_t B, int32_t Sq, int32_t Sk, int32_t H, int32_t H_kv,
    float eff_scale, int32_t m_i32, int32_t use_tma_o, unsigned int gx_pers
) {
    if (!st || !hsoc || !hsoc->ready || !hsoc->fn_fa3_bf16_s2q2 || !st->cu.cuLaunchKernel ||
        !tmq || !tmk || !tmv || !tmo || gx_pers == 0u) return (CUresult)-1;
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
    if (!st || !hsoc || !hsoc->ready || !hsoc->fn_fa3_fp8_bc128 || !st->cu.cuLaunchKernel ||
        !tmq || !tmk || !tmv || !tmo || gx_pers == 0u) return (CUresult)-1;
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
    if (!st || !hsoc || !hsoc->ready || !st->cu.cuLaunchKernel || !tmx || !tmw || !tmo || sms == 0u)
        return (CUresult)-1;
    CUfunction hfn = is_fp8 ? hsoc->fn_gg_fp8_c1 : hsoc->fn_gg_bf16_c1;
    if (!hfn) return (CUresult)-1;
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

CUresult rt_hopper_soc_fa3_4d_dispatch(
    RtState *st, const RtHopperSoc90a *hsoc, RtHopperSocTmapEncodeFn fn_tmap, bool is_fp8,
    CUdeviceptr q, CUdeviceptr k, CUdeviceptr v, CUdeviceptr out,
    CUdeviceptr lse_or_zero, CUdeviceptr norm_or_zero,
    int64_t B, int64_t Sq, int64_t Sk, int64_t H, int64_t H_kv,
    float eff_scale, float out_scale, int32_t causal, unsigned int gx_pers
) {
    if (!fn_tmap) return (CUresult)-1;
    uint64_t eb = is_fp8 ? 1ULL : 2ULL;
    int dt_in = is_fp8 ? 0 : 9; /* RT_TMAP_DT_UINT8=0, RT_TMAP_DT_BFLOAT16=9 */
    int swz_qk = is_fp8 ? 2 : 3; /* SWIZZLE_64B=2, SWIZZLE_128B=3 */
    int swz_v  = is_fp8 ? 0 : 3; /* SWIZZLE_NONE=0, SWIZZLE_128B=3 */
    uint64_t gdim_q[4] = { 128ULL, (uint64_t)H, (uint64_t)Sq, (uint64_t)B };
    uint64_t gstr_q[3] = { 128ULL * eb, 128ULL * eb * (uint64_t)H, 128ULL * eb * (uint64_t)H * (uint64_t)Sq };
    uint64_t gdim_k[4] = { 128ULL, (uint64_t)H_kv, (uint64_t)Sk, (uint64_t)B };
    uint64_t gstr_k[3] = { 128ULL * eb, 128ULL * eb * (uint64_t)H_kv, 128ULL * eb * (uint64_t)H_kv * (uint64_t)Sk };
    uint64_t gstr_o[3] = { 256ULL, 256ULL * (uint64_t)H, 256ULL * (uint64_t)H * (uint64_t)Sq };
    uint32_t box_q[4] = { 64u, 1u, 64u, 1u }, box_kv[4] = { 64u, 1u, 128u, 1u }, estr[4] = { 1u, 1u, 1u, 1u };
    typedef struct { _Alignas(64) uint64_t b[16]; } HsocTmap;
    HsocTmap tmq, tmk, tmv, tmo;
    if (fn_tmap(&tmq, dt_in, 4u, (void *)(uintptr_t)q, gdim_q, gstr_q, box_q, estr, 0, swz_qk, 2, 0) != CUDA_SUCCESS ||
        fn_tmap(&tmk, dt_in, 4u, (void *)(uintptr_t)k, gdim_k, gstr_k, box_kv, estr, 0, swz_qk, 2, 0) != CUDA_SUCCESS ||
        fn_tmap(&tmv, dt_in, 4u, (void *)(uintptr_t)v, gdim_k, gstr_k, box_kv, estr, 0, swz_v, 2, 0) != CUDA_SUCCESS)
        return (CUresult)-1;
    int32_t use_tma_o = 0;
    if ((((uint64_t)out) & 15ULL) == 0ULL && (Sq & 63LL) == 0LL &&
        fn_tmap(&tmo, 9, 4u, (void *)(uintptr_t)out, gdim_q, gstr_o, box_q, estr, 0, 3, 2, 0) == CUDA_SUCCESS)
        use_tma_o = 1;
    else
        memset(&tmo, 0, sizeof(tmo));
    if (is_fp8)
        return rt_hopper_soc_fa3_fp8_launch(st, hsoc, &tmq, &tmk, &tmv, &tmo, out, lse_or_zero,
                                            (int32_t)B, (int32_t)Sq, (int32_t)Sk, (int32_t)H, (int32_t)H_kv,
                                            eff_scale, out_scale, causal, use_tma_o, gx_pers);
    return rt_hopper_soc_fa3_bf16_launch(st, hsoc, &tmq, &tmk, &tmv, &tmo, out, lse_or_zero, norm_or_zero,
                                         (int32_t)B, (int32_t)Sq, (int32_t)Sk, (int32_t)H, (int32_t)H_kv,
                                         eff_scale, causal, use_tma_o, gx_pers);
}

CUresult rt_hopper_soc_dense_fp8_dispatch(
    RtState *st, const RtHopperSoc90a *hsoc, RtHopperSocTmapEncodeFn fn_tmap, unsigned int sms,
    CUdeviceptr a_ptr, CUdeviceptr b_ptr, CUdeviceptr d_ptr,
    CUdeviceptr sc_a_ptr, CUdeviceptr sc_b_ptr, int64_t M, int64_t N, int64_t K, float alpha
) {
    if (!fn_tmap || !hsoc || !hsoc->ready || !hsoc->fn_gg_fp8_c1 || !a_ptr || !b_ptr || !d_ptr) return (CUresult)-1;
    const char *dis_gg = getenv("ALIEN_ML_DISABLE_HSOC_GG");
    if (dis_gg && strcmp(dis_gg, "1") == 0) return (CUresult)-1;
    if (M < 2048 || N < 2048 || K < 2048 || (K & 127LL) != 0LL || (N & 63LL) != 0LL ||
        M > 0x7FFFFFFFLL || N > 0x7FFFFFFFLL || K > 0x7FFFFFFFLL || !isfinite(alpha) ||
        ((uint64_t)K > ((1ULL << 40) - 1ULL) / (uint64_t)N) ||
        (((uint64_t)a_ptr | (uint64_t)b_ptr | (uint64_t)d_ptr) & 15ULL) != 0ULL ||
        (((uint64_t)sc_a_ptr | (uint64_t)sc_b_ptr) & 3ULL) != 0ULL)
        return (CUresult)-1;
    uint64_t gdx[2] = { (uint64_t)K, (uint64_t)M }, gsx[1] = { (uint64_t)K };
    uint32_t bx[2] = { 128u, 128u }, e2[2] = { 1u, 1u };
    uint64_t gdw[3] = { (uint64_t)K, (uint64_t)N, 1ULL }, gsw[2] = { (uint64_t)K, (uint64_t)K * (uint64_t)N };
    uint32_t bw[3] = { 128u, 128u, 1u }, e3[3] = { 1u, 1u, 1u };
    uint64_t gdo[2] = { (uint64_t)N, (uint64_t)M }, gso[1] = { (uint64_t)N * 2ULL };
    uint32_t bo[2] = { 64u, 64u };
    typedef struct { _Alignas(64) uint64_t b[16]; } HsocTmap;
    HsocTmap tmx, tmw, tmo;
    if (fn_tmap(&tmx, 0, 2u, (void *)(uintptr_t)a_ptr, gdx, gsx, bx, e2, 0, 3, 2, 0) != CUDA_SUCCESS ||
        fn_tmap(&tmw, 0, 3u, (void *)(uintptr_t)b_ptr, gdw, gsw, bw, e3, 0, 3, 2, 0) != CUDA_SUCCESS ||
        fn_tmap(&tmo, 9, 2u, (void *)(uintptr_t)d_ptr, gdo, gso, bo, e2, 0, 3, 2, 0) != CUDA_SUCCESS)
        return (CUresult)-1;
    return rt_hopper_soc_ggemm_launch(st, hsoc, true, &tmx, &tmw, &tmo, 0, sc_a_ptr, sc_b_ptr, d_ptr,
                                      1, (int32_t)M, (int32_t)K, (int32_t)N, alpha, 1.0f, 0, 0,
                                      1 | ((N > 8192) ? 2 : 0), sms);
}
