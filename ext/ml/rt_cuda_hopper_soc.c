/* Standalone compiled translation unit for Alien-ML Hopper (sm_90a) modular microkernels.
 * PTX is generated purely from Alien into a build-time overlay (RT_HSOC_HAVE_GENERATED_PTX);
 * pure validation, env parsing, and TMA/dispatch planning live in zero-UND rt_hopper_soc_leaves.aln. */
#include <stddef.h>
#include "rt_common.h"
#include "rt_cuda_hopper_soc.h"
#ifdef RT_HSOC_HAVE_GENERATED_PTX
#include "rt_cuda_hopper_soc_ptx.c"
#endif

#define RT_HSOC_CU_ATTR_MAX_DYN_SMEM 8

typedef struct { _Alignas(64) uint64_t b[16]; } HsocTmap;
typedef struct { uint32_t block_x; int32_t width; uint32_t invd_bits; } HsocRmsPlan;
typedef struct {
    uint64_t gdim_q[4], gstr_q[3], gdim_k[4], gstr_k[3], gstr_o[3];
    uint32_t box_q[4], box_kv[4], estr[4];
    int32_t dt_in, swz_qk, swz_v, can_tma_o;
} HsocFa3Plan;
typedef struct {
    uint64_t gdx[2], gsx[1], gdw[3], gsw[2], gdo[2], gso[1];
    uint32_t bx[2], bw[3], bo[2], e3[3];
    int32_t flags, pad_;
} HsocDenseFp8Plan;

_Static_assert(sizeof(HsocRmsPlan) == 12 && offsetof(HsocRmsPlan, width) == 4 && offsetof(HsocRmsPlan, invd_bits) == 8 &&
               sizeof(HsocFa3Plan) == 200 && offsetof(HsocFa3Plan, gdim_k) == 56 && offsetof(HsocFa3Plan, box_q) == 136 &&
               offsetof(HsocFa3Plan, dt_in) == 184 && offsetof(HsocFa3Plan, can_tma_o) == 196 &&
               sizeof(HsocDenseFp8Plan) == 136 && offsetof(HsocDenseFp8Plan, gdw) == 24 &&
               offsetof(HsocDenseFp8Plan, bx) == 88 && offsetof(HsocDenseFp8Plan, flags) == 128,
               "Hsoc plan layouts must match rt_hopper_soc_leaves.aln");

extern int32_t hsoc_fs_env_enabled(const char *e);
extern int32_t hsoc_fs_is_sm90(int32_t maj, int32_t min_cc);
extern int32_t hsoc_fs_rms_gate(int32_t st_ok, int32_t rms_state, const char *dis_env, int32_t has_fns);
extern int32_t hsoc_fs_free_action(int32_t has_mod, int32_t can_unload, int32_t cap_blocked, int32_t has_defer_out);
extern int32_t hsoc_fs_plan_rms(const uint64_t *ptrs, int32_t m, int32_t d, uint32_t eps_bits, HsocRmsPlan *plan);
extern int32_t hsoc_fs_launch_guard(const uint64_t *ptrs, int32_t ready, uint32_t gx);
extern int32_t hsoc_fs_plan_fa3_4d(int32_t is_fp8, uint64_t out_ptr, uint64_t b, uint64_t sq,
                                   uint64_t sk, uint64_t h, uint64_t h_kv, HsocFa3Plan *plan);
extern int32_t hsoc_fs_plan_dense_fp8(const char *dis_gg, const uint64_t *ptrs, uint64_t m, uint64_t n,
                                      uint64_t k, uint32_t alpha_bits, HsocDenseFp8Plan *plan);

static inline uint32_t hsoc_f32_bits(float v) { uint32_t u; memcpy(&u, &v, sizeof(u)); return u; }
static inline CUresult hsoc_tmap(RtHopperSocTmapEncodeFn f, HsocTmap *t, int dt, uint32_t rk, CUdeviceptr p,
                                 const uint64_t *gd, const uint64_t *gs, const uint32_t *bx, const uint32_t *es, int swz) {
    return f(t, dt, rk, (void *)(uintptr_t)p, gd, gs, bx, es, 0, swz, 2, 0);
}

bool rt_hopper_soc_fa3_enabled(void) { return hsoc_fs_env_enabled(getenv("ALIEN_ML_DISABLE_HSOC_FA3")) != 0; }

static bool rt_hopper_soc_rms_ensure(RtState *st, bool is_capturing, CUfunction *out_d8192, CUfunction *out_gen) {
    int32_t st_ok = (st && st->cu.loaded && !st->cu.is_mock && !st->poisoned && !st->cu.capture_stuck) ? 1 : 0;
    int32_t has_fns = (st && st->cu.cuDeviceGetAttribute && st->cu.cuModuleLoadDataEx && st->cu.cuModuleGetFunction) ? 1 : 0;
    int32_t rms_state = st ? st->cu.hsoc_rms_state : -1;
    const char *dis_env = (st_ok && rms_state == 0) ? getenv("ALIEN_ML_DISABLE_HSOC_RMSNORM") : NULL;
    int32_t step = hsoc_fs_rms_gate(st_ok, rms_state, dis_env, has_fns);
    if (step == 1) {
        if (out_d8192) *out_d8192 = st->cu.hsoc_rms_d8192;
        if (out_gen) *out_gen = st->cu.hsoc_rms_gen;
        return st->cu.hsoc_rms_d8192 != NULL && st->cu.hsoc_rms_gen != NULL;
    }
    if (step != 2) { if (step == 3 && st) st->cu.hsoc_rms_state = -1; return false; }
    int maj = 0, min_cc = 0;
    if (st->cu.cuDeviceGetAttribute(&maj, 75, st->cu.dev) != CUDA_SUCCESS ||
        st->cu.cuDeviceGetAttribute(&min_cc, 76, st->cu.dev) != CUDA_SUCCESS || !hsoc_fs_is_sm90(maj, min_cc)) {
        st->cu.hsoc_rms_state = -1; return false;
    }
    if (is_capturing || st->cu.is_capturing || st->cu.capture_stuck) return false;
#ifdef RT_HSOC_HAVE_GENERATED_PTX
    CUmodule mod = NULL; CUfunction f8 = NULL, fg = NULL;
    if (st->cu.cuModuleLoadDataEx(&mod, RT_HOPPER_SOC_RMS_SM90A_PTX, 0, NULL, NULL) != CUDA_SUCCESS || !mod) {
        st->cu.hsoc_rms_state = -1; return false;
    }
    if (st->cu.cuModuleGetFunction(&f8, mod, "alien_hopper_res_rmsnorm_bf16_d8192") != CUDA_SUCCESS ||
        st->cu.cuModuleGetFunction(&fg, mod, "alien_hopper_res_rmsnorm_bf16_gen") != CUDA_SUCCESS || !f8 || !fg) {
        if (st->cu.cuModuleUnload) (void)st->cu.cuModuleUnload(mod);
        st->cu.hsoc_rms_state = -1; return false;
    }
    st->cu.hsoc_rms_mod = mod; st->cu.hsoc_rms_d8192 = f8; st->cu.hsoc_rms_gen = fg; st->cu.hsoc_rms_state = 1;
    if (out_d8192) *out_d8192 = f8;
    if (out_gen) *out_gen = fg;
    return true;
#else
    (void)out_d8192; (void)out_gen; st->cu.hsoc_rms_state = -1; return false;
#endif
}

int rt_hopper_soc_res_rmsnorm_bf16(
    RtState *st, CUdeviceptr px, CUdeviceptr pr, CUdeviceptr pw, CUdeviceptr pxs, CUdeviceptr py,
    int M, int D, float eps, bool is_capturing, bool *out_cap_fail, char *errcode, char *errbuf, size_t errsz) {
    if (out_cap_fail) *out_cap_fail = false;
    if (!st || !st->cu.loaded || !st->cu.cuLaunchKernel) return 0;
    const uint64_t ptrs[5] = { px, pr, pw, pxs, py };
    HsocRmsPlan pl;
    int32_t kind = hsoc_fs_plan_rms(ptrs, M, D, hsoc_f32_bits(eps), &pl);
    CUfunction fn_d8192 = NULL, fn_gen = NULL;
    if (kind == 0 || !rt_hopper_soc_rms_ensure(st, is_capturing, &fn_d8192, &fn_gen)) return 0;
    float invD; memcpy(&invD, &pl.invd_bits, sizeof(invD));
    void *args_fast[] = { &px, &pr, &pw, &pxs, &py, &M, &eps, &invD };
    void *args_gen[]  = { &px, &pr, &pw, &pxs, &py, &M, &pl.width, &eps, &invD };
    CUresult cr = st->cu.cuLaunchKernel(kind == 1 ? fn_d8192 : fn_gen, (unsigned)M, 1u, 1u,
                                        pl.block_x, 1u, 1u, 0u, st->cu.stream, kind == 1 ? args_fast : args_gen, NULL);
    if (cr != CUDA_SUCCESS) {
        if (st->cu.is_capturing && out_cap_fail) *out_cap_fail = true;
        if (errcode) snprintf(errcode, 64, "%s", "ERR_CUDA");
        if (errbuf && errsz > 0) snprintf(errbuf, errsz, "hopper_soc residual_rmsnorm launch failed: %d", (int)cr);
        return -1;
    }
    st->cuda_launches++; st->cu.hsoc_rms_launches++;
    return 1;
}

void rt_hopper_soc_90a_free_ex(RtState *st, RtHopperSoc90a *s, CUmodule *out_defer_mod) {
    if (out_defer_mod) *out_defer_mod = NULL;
    if (!s) return;
    int32_t act = hsoc_fs_free_action(s->mod != NULL, st && st->cu.loaded && !st->poisoned && st->cu.cuModuleUnload,
                                      st && (st->cu.is_capturing || st->cu.capture_stuck), out_defer_mod != NULL);
    if (act == 1) (void)st->cu.cuModuleUnload(s->mod);
    else if (act == 2) *out_defer_mod = s->mod;
    memset(s, 0, sizeof(*s));
}

void rt_hopper_soc_90a_init(RtState *st, RtHopperSoc90a *s, RtHopperSocSetAttrFn fn_set_attr) {
    if (!s) return;
    memset(s, 0, sizeof(*s));
    if (!st || !st->cu.loaded || st->poisoned || st->cu.is_capturing || st->cu.capture_stuck ||
        !fn_set_attr || !st->cu.cuModuleLoadDataEx || !st->cu.cuModuleGetFunction) return;
#ifdef RT_HSOC_HAVE_GENERATED_PTX
    CUmodule mod = NULL;
    if (st->cu.cuModuleLoadDataEx(&mod, RT_HOPPER_SOC_SM90A_PTX, 0, NULL, NULL) != CUDA_SUCCESS || !mod) return;
    CUfunction *slots[4] = { &s->fn_gg_bf16_c1, &s->fn_gg_fp8_c1, &s->fn_fa3_bf16_s2q2, &s->fn_fa3_fp8_bc128 };
    static const char *const names[4] = { "alien_hopper_ggemm_bf16_c1", "alien_hopper_ggemm_fp8_c1",
                                          "alien_hopper_fa3_bf16_s2q2", "alien_hopper_fa3_fp8_bc128" };
    static const int smems[4] = { RT_HSOC_GG_SMEM_B, RT_HSOC_GG_SMEM_B, RT_HSOC_FA3_SMEM_B, RT_HSOC_FA3_SMEM_B };
    for (int i = 0; i < 4; ++i) {
        if (st->cu.cuModuleGetFunction(slots[i], mod, names[i]) != CUDA_SUCCESS) {
            if (st->cu.cuModuleUnload) (void)st->cu.cuModuleUnload(mod);
            memset(s, 0, sizeof(*s)); return;
        }
    }
    for (int i = 0; i < 4; ++i) {
        if (fn_set_attr(*slots[i], RT_HSOC_CU_ATTR_MAX_DYN_SMEM, smems[i]) != CUDA_SUCCESS) {
            if (st->cu.cuModuleUnload) (void)st->cu.cuModuleUnload(mod);
            memset(s, 0, sizeof(*s)); return;
        }
    }
    s->mod = mod; s->ready = true;
#endif
}

static CUresult hsoc_launch384(RtState *st, const RtHopperSoc90a *hsoc, CUfunction fn,
                               const void *t0, const void *t1, const void *t2, const void *t3,
                               unsigned gx, unsigned smem, void **args, uint64_t *ctr) {
    const uint64_t ps[8] = { (uintptr_t)st, (uintptr_t)hsoc, (uintptr_t)fn, (uintptr_t)(st ? st->cu.cuLaunchKernel : NULL),
                             (uintptr_t)t0, (uintptr_t)t1, (uintptr_t)t2, (uintptr_t)t3 };
    if (!hsoc_fs_launch_guard(ps, hsoc ? (int32_t)hsoc->ready : 0, gx)) return (CUresult)-1;
    CUresult cr = st->cu.cuLaunchKernel(fn, gx, 1u, 1u, 384u, 1u, 1u, smem, st->cu.stream, args, NULL);
    if (cr == CUDA_SUCCESS) (*ctr)++;
    return cr;
}

CUresult rt_hopper_soc_fa3_bf16_launch(
    RtState *st, const RtHopperSoc90a *hsoc, const void *tmq, const void *tmk, const void *tmv, const void *tmo,
    CUdeviceptr out, CUdeviceptr lse, CUdeviceptr norm, int32_t B, int32_t Sq, int32_t Sk, int32_t H, int32_t H_kv,
    float eff_scale, int32_t m_i32, int32_t use_tma_o, unsigned gx) {
    void *args[] = { (void *)(uintptr_t)tmq, (void *)(uintptr_t)tmk, (void *)(uintptr_t)tmv, (void *)(uintptr_t)tmo,
                     &out, &lse, &norm, &B, &Sq, &Sk, &H, &H_kv, &eff_scale, &m_i32, &use_tma_o };
    return hsoc_launch384(st, hsoc, hsoc ? hsoc->fn_fa3_bf16_s2q2 : NULL, tmq, tmk, tmv, tmo,
                          gx, (unsigned)RT_HSOC_FA3_SMEM_B, args, st ? &st->cu.hsoc_fa3_bf16_launches : NULL);
}

CUresult rt_hopper_soc_fa3_fp8_launch(
    RtState *st, const RtHopperSoc90a *hsoc, const void *tmq, const void *tmk, const void *tmv, const void *tmo,
    CUdeviceptr out, CUdeviceptr lse, int32_t B, int32_t Sq, int32_t Sk, int32_t H, int32_t H_kv,
    float eff_scale, float out_scale, int32_t causal, int32_t use_tma_o, unsigned gx) {
    void *args[] = { (void *)(uintptr_t)tmq, (void *)(uintptr_t)tmk, (void *)(uintptr_t)tmv, (void *)(uintptr_t)tmo,
                     &out, &lse, &B, &Sq, &Sk, &H, &H_kv, &eff_scale, &out_scale, &causal, &use_tma_o };
    return hsoc_launch384(st, hsoc, hsoc ? hsoc->fn_fa3_fp8_bc128 : NULL, tmq, tmk, tmv, tmo,
                          gx, (unsigned)RT_HSOC_FA3_SMEM_B, args, st ? &st->cu.hsoc_fa3_fp8_launches : NULL);
}

CUresult rt_hopper_soc_ggemm_launch(
    RtState *st, const RtHopperSoc90a *hsoc, bool is_fp8, const void *tmx, const void *tmw, const void *tmo,
    CUdeviceptr off, CUdeviceptr bias, CUdeviceptr alpha_p, CUdeviceptr out, int32_t G, int32_t total_M,
    int32_t K, int32_t N, float ab_scale, float out_inv, int32_t ep, int32_t bf, int32_t flags, unsigned sms) {
    void *args[] = { (void *)(uintptr_t)tmx, (void *)(uintptr_t)tmw, (void *)(uintptr_t)tmo, &off, &bias, &alpha_p, &out,
                     &G, &total_M, &K, &N, &ab_scale, &out_inv, &ep, &bf, &flags };
    CUfunction fn = hsoc ? (is_fp8 ? hsoc->fn_gg_fp8_c1 : hsoc->fn_gg_bf16_c1) : NULL;
    return hsoc_launch384(st, hsoc, fn, tmx, tmw, tmo, tmo, sms, (unsigned)RT_HSOC_GG_SMEM_B, args, st ? &st->cu.hsoc_gg_launches : NULL);
}

CUresult rt_hopper_soc_fa3_4d_dispatch(
    RtState *st, const RtHopperSoc90a *hsoc, RtHopperSocTmapEncodeFn f, bool is_fp8,
    CUdeviceptr q, CUdeviceptr k, CUdeviceptr v, CUdeviceptr out, CUdeviceptr lse, CUdeviceptr norm,
    int64_t B, int64_t Sq, int64_t Sk, int64_t H, int64_t H_kv, float es, float os, int32_t causal, unsigned gx) {
    HsocFa3Plan pl;
    if (!f || !hsoc_fs_plan_fa3_4d(is_fp8, out, (uint64_t)B, (uint64_t)Sq, (uint64_t)Sk, (uint64_t)H, (uint64_t)H_kv, &pl))
        return (CUresult)-1;
    HsocTmap tmq, tmk, tmv, tmo;
    if (hsoc_tmap(f, &tmq, pl.dt_in, 4u, q, pl.gdim_q, pl.gstr_q, pl.box_q, pl.estr, pl.swz_qk) != CUDA_SUCCESS ||
        hsoc_tmap(f, &tmk, pl.dt_in, 4u, k, pl.gdim_k, pl.gstr_k, pl.box_kv, pl.estr, pl.swz_qk) != CUDA_SUCCESS ||
        hsoc_tmap(f, &tmv, pl.dt_in, 4u, v, pl.gdim_k, pl.gstr_k, pl.box_kv, pl.estr, pl.swz_v) != CUDA_SUCCESS)
        return (CUresult)-1;
    int32_t uo = (pl.can_tma_o && hsoc_tmap(f, &tmo, 9, 4u, out, pl.gdim_q, pl.gstr_o, pl.box_q, pl.estr, 3) == CUDA_SUCCESS) ? 1 : 0;
    if (!uo) memset(&tmo, 0, sizeof(tmo));
    return is_fp8 ? rt_hopper_soc_fa3_fp8_launch(st, hsoc, &tmq, &tmk, &tmv, &tmo, out, lse, (int32_t)B, (int32_t)Sq, (int32_t)Sk, (int32_t)H, (int32_t)H_kv, es, os, causal, uo, gx)
                  : rt_hopper_soc_fa3_bf16_launch(st, hsoc, &tmq, &tmk, &tmv, &tmo, out, lse, norm, (int32_t)B, (int32_t)Sq, (int32_t)Sk, (int32_t)H, (int32_t)H_kv, es, causal, uo, gx);
}

CUresult rt_hopper_soc_dense_fp8_dispatch(
    RtState *st, const RtHopperSoc90a *hsoc, RtHopperSocTmapEncodeFn f, unsigned sms,
    CUdeviceptr a, CUdeviceptr b, CUdeviceptr d, CUdeviceptr sca, CUdeviceptr scb, int64_t M, int64_t N, int64_t K, float alpha) {
    if (!f || !hsoc || !hsoc->ready || !hsoc->fn_gg_fp8_c1) return (CUresult)-1;
    const uint64_t ptrs[5] = { a, b, d, sca, scb };
    HsocDenseFp8Plan pl;
    if (!hsoc_fs_plan_dense_fp8(getenv("ALIEN_ML_DISABLE_HSOC_GG"), ptrs, (uint64_t)M, (uint64_t)N, (uint64_t)K, hsoc_f32_bits(alpha), &pl))
        return (CUresult)-1;
    HsocTmap tmx, tmw, tmo;
    if (hsoc_tmap(f, &tmx, 0, 2u, a, pl.gdx, pl.gsx, pl.bx, pl.e3, 3) != CUDA_SUCCESS ||
        hsoc_tmap(f, &tmw, 0, 3u, b, pl.gdw, pl.gsw, pl.bw, pl.e3, 3) != CUDA_SUCCESS ||
        hsoc_tmap(f, &tmo, 9, 2u, d, pl.gdo, pl.gso, pl.bo, pl.e3, 3) != CUDA_SUCCESS)
        return (CUresult)-1;
    return rt_hopper_soc_ggemm_launch(st, hsoc, true, &tmx, &tmw, &tmo, 0, sca, scb, d, 1, (int32_t)M, (int32_t)K, (int32_t)N, alpha, 1.0f, 0, 0, pl.flags, sms);
}
