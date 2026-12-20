/* Thin declaration header for Alien-ML Hopper (sm_90a) modular microkernels.
 * Implementation and PTX images live in standalone compiled TUs:
 *   ext/ml/rt_cuda_hopper_soc.c + ext/ml/rt_cuda_hopper_soc_ptx.c
 * Linked when compiled with -DALIEN_ML_WITH_HOPPER_SOC; single-TU legacy harnesses get no-op stubs.
 */
#ifndef ALIEN_ML_RT_CUDA_HOPPER_SOC_H
#define ALIEN_ML_RT_CUDA_HOPPER_SOC_H

#define RT_HSOC_GG_SMEM_B  230400
#define RT_HSOC_FA3_SMEM_B 230400

typedef struct {
    CUmodule   mod;
    CUfunction fn_gg_bf16_c1;
    CUfunction fn_gg_fp8_c1;
    CUfunction fn_fa3_bf16_s2q2;
    CUfunction fn_fa3_fp8_bc128;
    bool       ready;
} RtHopperSoc90a;

typedef CUresult (*RtHopperSocSetAttrFn)(CUfunction hfunc, int attrib, int value);

/* Clears per-session Hopper RMSNorm handles without calling CUDA driver APIs (abandon/fork safe). */
static inline void rt_hopper_soc_rms_clear_host(RtState *st) {
    if (!st) return;
    st->cu.hsoc_rms_mod = NULL;
    st->cu.hsoc_rms_d8192 = NULL;
    st->cu.hsoc_rms_gen = NULL;
    st->cu.hsoc_rms_state = 0;
}

#ifdef ALIEN_ML_WITH_HOPPER_SOC

bool rt_hopper_soc_fa3_enabled(void);

int rt_hopper_soc_res_rmsnorm_bf16(
    RtState *st, CUdeviceptr px, CUdeviceptr pr, CUdeviceptr pw,
    CUdeviceptr pxs, CUdeviceptr py, int M, int D, float eps,
    bool is_capturing, bool *out_cap_fail,
    char *errcode, char *errbuf, size_t errsz);

void rt_hopper_soc_90a_free_ex(RtState *st, RtHopperSoc90a *s, CUmodule *out_defer_mod);

void rt_hopper_soc_90a_init(RtState *st, RtHopperSoc90a *s, RtHopperSocSetAttrFn fn_set_attr);

CUresult rt_hopper_soc_fa3_bf16_launch(
    RtState *st, const RtHopperSoc90a *hsoc,
    const void *tmq, const void *tmk, const void *tmv, const void *tmo,
    CUdeviceptr out, CUdeviceptr lse_or_zero, CUdeviceptr norm_or_zero,
    int32_t B, int32_t Sq, int32_t Sk, int32_t H, int32_t H_kv,
    float eff_scale, int32_t m_i32, int32_t use_tma_o, unsigned int gx_pers);

CUresult rt_hopper_soc_fa3_fp8_launch(
    RtState *st, const RtHopperSoc90a *hsoc,
    const void *tmq, const void *tmk, const void *tmv, const void *tmo,
    CUdeviceptr out, CUdeviceptr lse_or_zero,
    int32_t B, int32_t Sq, int32_t Sk, int32_t H, int32_t H_kv,
    float eff_scale, float out_scale, int32_t causal, int32_t use_tma_o, unsigned int gx_pers);

CUresult rt_hopper_soc_ggemm_launch(
    RtState *st, const RtHopperSoc90a *hsoc, bool is_fp8,
    const void *tmx, const void *tmw, const void *tmo,
    CUdeviceptr offsets_i32, CUdeviceptr bias_or_zero, CUdeviceptr alpha_f32_or_zero, CUdeviceptr out,
    int32_t G, int32_t total_M, int32_t K, int32_t N,
    float ab_scale, float out_inv_scale, int32_t ep_i32, int32_t bf_i32, int32_t flags, unsigned int sms);

#else /* Single-TU legacy builds without rt_cuda_hopper_soc.c */

static inline bool rt_hopper_soc_fa3_enabled(void) { return false; }

static inline int rt_hopper_soc_res_rmsnorm_bf16(
    RtState *st, CUdeviceptr px, CUdeviceptr pr, CUdeviceptr pw,
    CUdeviceptr pxs, CUdeviceptr py, int M, int D, float eps,
    bool is_capturing, bool *out_cap_fail,
    char *errcode, char *errbuf, size_t errsz) {
    (void)st; (void)px; (void)pr; (void)pw; (void)pxs; (void)py;
    (void)M; (void)D; (void)eps; (void)is_capturing; (void)errcode; (void)errbuf; (void)errsz;
    if (out_cap_fail) *out_cap_fail = false;
    return 0;
}

static inline void rt_hopper_soc_90a_free_ex(RtState *st, RtHopperSoc90a *s, CUmodule *out_defer_mod) {
    (void)st;
    if (out_defer_mod) *out_defer_mod = NULL;
    if (s) memset(s, 0, sizeof(*s));
}

static inline void rt_hopper_soc_90a_init(RtState *st, RtHopperSoc90a *s, RtHopperSocSetAttrFn fn_set_attr) {
    (void)st; (void)fn_set_attr;
    if (s) memset(s, 0, sizeof(*s));
}

static inline CUresult rt_hopper_soc_fa3_bf16_launch(
    RtState *st, const RtHopperSoc90a *hsoc,
    const void *tmq, const void *tmk, const void *tmv, const void *tmo,
    CUdeviceptr out, CUdeviceptr lse_or_zero, CUdeviceptr norm_or_zero,
    int32_t B, int32_t Sq, int32_t Sk, int32_t H, int32_t H_kv,
    float eff_scale, int32_t m_i32, int32_t use_tma_o, unsigned int gx_pers) {
    (void)st; (void)hsoc; (void)tmq; (void)tmk; (void)tmv; (void)tmo;
    (void)out; (void)lse_or_zero; (void)norm_or_zero;
    (void)B; (void)Sq; (void)Sk; (void)H; (void)H_kv;
    (void)eff_scale; (void)m_i32; (void)use_tma_o; (void)gx_pers;
    return (CUresult)1;
}

static inline CUresult rt_hopper_soc_fa3_fp8_launch(
    RtState *st, const RtHopperSoc90a *hsoc,
    const void *tmq, const void *tmk, const void *tmv, const void *tmo,
    CUdeviceptr out, CUdeviceptr lse_or_zero,
    int32_t B, int32_t Sq, int32_t Sk, int32_t H, int32_t H_kv,
    float eff_scale, float out_scale, int32_t causal, int32_t use_tma_o, unsigned int gx_pers) {
    (void)st; (void)hsoc; (void)tmq; (void)tmk; (void)tmv; (void)tmo;
    (void)out; (void)lse_or_zero; (void)B; (void)Sq; (void)Sk; (void)H; (void)H_kv;
    (void)eff_scale; (void)out_scale; (void)causal; (void)use_tma_o; (void)gx_pers;
    return (CUresult)1;
}

static inline CUresult rt_hopper_soc_ggemm_launch(
    RtState *st, const RtHopperSoc90a *hsoc, bool is_fp8,
    const void *tmx, const void *tmw, const void *tmo,
    CUdeviceptr offsets_i32, CUdeviceptr bias_or_zero, CUdeviceptr alpha_f32_or_zero, CUdeviceptr out,
    int32_t G, int32_t total_M, int32_t K, int32_t N,
    float ab_scale, float out_inv_scale, int32_t ep_i32, int32_t bf_i32, int32_t flags, unsigned int sms) {
    (void)st; (void)hsoc; (void)is_fp8; (void)tmx; (void)tmw; (void)tmo;
    (void)offsets_i32; (void)bias_or_zero; (void)alpha_f32_or_zero; (void)out;
    (void)G; (void)total_M; (void)K; (void)N;
    (void)ab_scale; (void)out_inv_scale; (void)ep_i32; (void)bf_i32; (void)flags; (void)sms;
    return (CUresult)1;
}

#endif /* ALIEN_ML_WITH_HOPPER_SOC */

#endif /* ALIEN_ML_RT_CUDA_HOPPER_SOC_H */
