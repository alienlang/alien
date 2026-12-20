/* Real production RtState + Hopper sm_90a modular TU white-box & oracle tests.
 * Compiled together with rt_cuda_hopper_soc.c under -DALIEN_ML_WITH_HOPPER_SOC. */
#include "rt_common.h"

#include <dlfcn.h>
#include <math.h>
#include <stdbool.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

static void *g_deferred_handles[32];
static int g_deferred_count = 0;
#define RT_HAVE_CUBLAS_DEFER_STUCK_HANDLE 1
static inline bool rt_cublas_defer_stuck_handle(void *h) {
    if (h && g_deferred_count < 32) g_deferred_handles[g_deferred_count++] = h;
    return true;
}

#if defined(__GNUC__) || defined(__clang__)
#pragma GCC diagnostic push
#pragma GCC diagnostic ignored "-Wunused-function"
#endif
#include "rt_cuda_sm90a_wgmma.h"
#if defined(__GNUC__) || defined(__clang__)
#pragma GCC diagnostic pop
#endif

#define CHECK(cond)                                                              \
    do {                                                                         \
        if (!(cond)) {                                                           \
            fprintf(stderr, "FAIL %s:%d: %s\n", __FILE__, __LINE__, #cond);     \
            exit(1);                                                             \
        }                                                                        \
    } while (0)

/* -------------------------------------------------------------------------
 * Fake CUDA driver callbacks recording exact module/attr/TMA/launch calls
 * ------------------------------------------------------------------------- */

static int g_fake_cc_major = 9;
static int g_fake_cc_minor = 0;
static int g_fake_sms = 132;
static int g_mod_load_calls = 0;
static int g_mod_unload_calls = 0;
static int g_get_fn_calls = 0;
static int g_set_attr_calls = 0;
static int g_launch_calls = 0;
static CUresult g_launch_rc = CUDA_SUCCESS;
static const char *g_last_ptx_image = NULL;
static CUfunction g_last_launch_fn = NULL;
static unsigned int g_last_gx = 0, g_last_bx = 0, g_last_smem = 0;
static int g_last_use_tma_o = -1;
static int g_last_gg_flags = -1;

typedef struct {
    int dt;
    uint32_t rank;
    void *addr;
    uint64_t gdim[4];
    uint64_t gstr[3];
    uint32_t box[4];
} TmapRec;

static TmapRec g_tmaps[8];
static int g_tmap_calls = 0;
static int g_tmap_fail_at = -1;

static void reset_fakes(void) {
    g_fake_cc_major = 9; g_fake_cc_minor = 0; g_fake_sms = 132;
    g_mod_load_calls = g_mod_unload_calls = g_get_fn_calls = g_set_attr_calls = g_launch_calls = 0;
    g_launch_rc = CUDA_SUCCESS; g_last_ptx_image = NULL; g_last_launch_fn = NULL;
    g_last_gx = g_last_bx = g_last_smem = 0; g_last_use_tma_o = g_last_gg_flags = -1;
    g_tmap_calls = 0; g_tmap_fail_at = -1; g_deferred_count = 0;
    memset(g_tmaps, 0, sizeof(g_tmaps)); memset(g_deferred_handles, 0, sizeof(g_deferred_handles));
}

static CUresult fake_dev_attr(int *pi, int attr, CUdevice dev) {
    (void)dev;
    if (attr == 75) { *pi = g_fake_cc_major; return CUDA_SUCCESS; }
    if (attr == 76) { *pi = g_fake_cc_minor; return CUDA_SUCCESS; }
    if (attr == RT_CU_DEV_ATTR_MULTIPROC_COUNT) { *pi = g_fake_sms; return CUDA_SUCCESS; }
    return (CUresult)1;
}

static CUresult fake_mod_load(CUmodule *mod, const void *image, unsigned int n, CUjit_option *opts, void **vals) {
    (void)n; (void)opts; (void)vals; g_mod_load_calls++; g_last_ptx_image = (const char *)image;
    *mod = (CUmodule)(uintptr_t)(0x1000u + (uintptr_t)g_mod_load_calls * 16u); return CUDA_SUCCESS;
}
static CUresult fake_mod_unload(CUmodule mod) { (void)mod; g_mod_unload_calls++; return CUDA_SUCCESS; }
static CUresult fake_mod_get_fn(CUfunction *fn, CUmodule mod, const char *name) {
    (void)mod; g_get_fn_calls++; *fn = (CUfunction)(uintptr_t)name; return CUDA_SUCCESS;
}
static CUresult fake_set_attr(CUfunction fn, int attr, int val) {
    (void)fn; (void)attr; (void)val; g_set_attr_calls++; return CUDA_SUCCESS;
}

static CUresult fake_tmap_encode(
    void *tmap, int dt, uint32_t rank, void *addr,
    const uint64_t *gdim, const uint64_t *gstr, const uint32_t *box, const uint32_t *estr,
    int il, int swz, int l2, int oob
) {
    (void)estr; (void)il; (void)swz; (void)l2; (void)oob;
    int idx = g_tmap_calls++;
    if (g_tmap_fail_at >= 0 && idx == g_tmap_fail_at) return (CUresult)1;
    if (idx < 8) {
        TmapRec *r = &g_tmaps[idx];
        r->dt = dt;
        r->rank = rank;
        r->addr = addr;
        for (uint32_t i = 0; i < rank && i < 4u; ++i) {
            r->gdim[i] = gdim[i];
            r->box[i] = box[i];
        }
        for (uint32_t i = 0; i + 1u < rank && i < 3u; ++i) {
            r->gstr[i] = gstr[i];
        }
    }
    memset(tmap, 0, 128u);
    return CUDA_SUCCESS;
}

static CUresult fake_launch(
    CUfunction fn, unsigned int gx, unsigned int gy, unsigned int gz,
    unsigned int bx, unsigned int by, unsigned int bz,
    unsigned int smem, CUstream stream, void **args, void **extra
) {
    (void)gy; (void)gz; (void)by; (void)bz; (void)stream; (void)extra;
    g_launch_calls++;
    g_last_launch_fn = fn;
    g_last_gx = gx;
    g_last_bx = bx;
    g_last_smem = smem;
    if (args && fn) {
        const char *nm = (const char *)fn;
        if (strcmp(nm, "alien_hopper_fa3_bf16_s2q2") == 0 ||
            strcmp(nm, "alien_hopper_fa3_fp8_bc128") == 0) {
            g_last_use_tma_o = *(const int32_t *)args[14];
        } else if (strcmp(nm, "alien_hopper_ggemm_bf16_c1") == 0 ||
                   strcmp(nm, "alien_hopper_ggemm_fp8_c1") == 0) {
            g_last_gg_flags = *(const int32_t *)args[15];
        }
    }
    return g_launch_rc;
}

static void init_fake_st(RtState *st) {
    memset(st, 0, sizeof(*st));
    st->is_cuda = true;
    st->cu.loaded = true;
    st->cu.is_mock = false;
    st->cu.dev = 0;
    st->cu.stream = (CUstream)(uintptr_t)0x5555u;
    st->cu.cuDeviceGetAttribute = fake_dev_attr;
    st->cu.cuModuleLoadDataEx = fake_mod_load;
    st->cu.cuModuleUnload = fake_mod_unload;
    st->cu.cuModuleGetFunction = fake_mod_get_fn;
    st->cu.cuFuncSetAttribute = fake_set_attr;
    st->cu.cuLaunchKernel = fake_launch;
}

static void init_fake_ws(RtState *st, RtSm90WgmmaState *ws) {
    memset(ws, 0, sizeof(*ws));
    ws->cc_major = 9;
    ws->cc_minor = 0;
    ws->num_sms = 132;
    ws->has_sm90a = true;
    ws->has_sm89 = true;
    ws->initialized = true;
    ws->fn_tmap_encode = fake_tmap_encode;
    ws->fn_set_attr = fake_set_attr;
    ws->fn_attn_90a[0][1] = (CUfunction)(uintptr_t)"alien_sm90a_jag_attn_fwd_bf16_bf16_d128";
    ws->fn_attn_90a[1][1] = (CUfunction)(uintptr_t)"alien_sm90a_jag_attn_fwd_e4m3_bf16_d128";
    ws->fn_ggemm_90a[0]   = (CUfunction)(uintptr_t)"alien_sm90a_grouped_gemm_bf16_bf16";
    ws->fn_ggemm_90a[2]   = (CUfunction)(uintptr_t)"alien_sm90a_grouped_gemm_e4m3_bf16";
    ws->fn_ggemm_fb[0]    = (CUfunction)(uintptr_t)"alien_fb_grouped_gemm_bf16_bf16_sm_89";
    ws->fn_ggemm_fb[2]    = (CUfunction)(uintptr_t)"alien_fb_grouped_gemm_e4m3_bf16_sm_89";
    rt_hopper_soc_90a_init(st, &ws->hsoc, fake_set_attr);
}

/* -------------------------------------------------------------------------
 * 1. PTX verification & Hopper SoC module lifecycle / capture / poison guards
 * ------------------------------------------------------------------------- */
static void test_hsoc_ptx_and_lifecycle(void) {
    reset_fakes();
    RtState *st = (RtState *)calloc(1, sizeof(*st));
    CHECK(st != NULL);
    init_fake_st(st);

    /* NULL s must not crash; capture/poison/unloaded must refuse module load. */
    rt_hopper_soc_90a_init(st, NULL, fake_set_attr); CHECK(g_mod_load_calls == 0);
    RtHopperSoc90a s;
    st->poisoned = true; rt_hopper_soc_90a_init(st, &s, fake_set_attr); CHECK(!s.ready && g_mod_load_calls == 0); st->poisoned = false;
    st->cu.is_capturing = true; rt_hopper_soc_90a_init(st, &s, fake_set_attr); CHECK(!s.ready && g_mod_load_calls == 0); st->cu.is_capturing = false;
    st->cu.capture_stuck = true; rt_hopper_soc_90a_init(st, &s, fake_set_attr); CHECK(!s.ready && g_mod_load_calls == 0); st->cu.capture_stuck = false;
    st->cu.loaded = false; rt_hopper_soc_90a_init(st, &s, fake_set_attr); CHECK(!s.ready && g_mod_load_calls == 0); st->cu.loaded = true;

    /* Healthy init loads embedded sm_90a PTX and configures all 4 kernels. */
    rt_hopper_soc_90a_init(st, &s, fake_set_attr);
    CHECK(s.ready && s.mod != NULL && g_mod_load_calls == 1 && g_get_fn_calls == 4 && g_set_attr_calls == 4 && g_last_ptx_image != NULL);
    CHECK(strstr(g_last_ptx_image, "min.NaN.f32") && strstr(g_last_ptx_image, "max.NaN.f32"));
    CHECK(strstr(g_last_ptx_image, "cp.async.bulk.tensor.4d.shared::cluster.global") && strstr(g_last_ptx_image, "cp.async.bulk.tensor.4d.global.shared::cta"));
    CHECK(!strstr(g_last_ptx_image, "min.f32") && !strstr(g_last_ptx_image, "max.f32"));

    /* Launch wrappers must fail closed on NULL st/hsoc/tmap, unready, NULL fn, NULL cuLaunchKernel, or gx=0. */
    RtCuTensorMap dummy;
    memset(&dummy, 0, sizeof(dummy));
#define CHK_BF16(a,b,c,d,e,f,gx) CHECK(rt_hopper_soc_fa3_bf16_launch((a),(b),(c),(d),(e),(f),0x1000,0,0,1,128,128,1,1,0.1f,0,1,(gx)) == RT_SM90_CUDA_INELIGIBLE)
#define CHK_FP8(a,b,c,d,e,f,gx)  CHECK(rt_hopper_soc_fa3_fp8_launch((a),(b),(c),(d),(e),(f),0x1000,0,1,128,128,1,1,0.1f,1.0f,0,1,(gx)) == RT_SM90_CUDA_INELIGIBLE)
#define CHK_GG(a,b,fp8,c,d,e,gx) CHECK(rt_hopper_soc_ggemm_launch((a),(b),(fp8),(c),(d),(e),0,0,0,0x1000,1,128,128,128,1.0f,1.0f,0,0,1,(gx)) == RT_SM90_CUDA_INELIGIBLE)
    CHK_BF16(NULL,&s,&dummy,&dummy,&dummy,&dummy,1); CHK_BF16(st,NULL,&dummy,&dummy,&dummy,&dummy,1);
    CHK_BF16(st,&s,NULL,&dummy,&dummy,&dummy,1);     CHK_BF16(st,&s,&dummy,NULL,&dummy,&dummy,1);
    CHK_BF16(st,&s,&dummy,&dummy,NULL,&dummy,1);     CHK_BF16(st,&s,&dummy,&dummy,&dummy,NULL,1);
    CHK_BF16(st,&s,&dummy,&dummy,&dummy,&dummy,0);
    CHK_FP8(NULL,&s,&dummy,&dummy,&dummy,&dummy,1);  CHK_FP8(st,NULL,&dummy,&dummy,&dummy,&dummy,1);
    CHK_FP8(st,&s,NULL,&dummy,&dummy,&dummy,1);      CHK_FP8(st,&s,&dummy,NULL,&dummy,&dummy,1);
    CHK_FP8(st,&s,&dummy,&dummy,NULL,&dummy,1);      CHK_FP8(st,&s,&dummy,&dummy,&dummy,NULL,1);
    CHK_FP8(st,&s,&dummy,&dummy,&dummy,&dummy,0);
    CHK_GG(NULL,&s,true,&dummy,&dummy,&dummy,1);     CHK_GG(st,NULL,true,&dummy,&dummy,&dummy,1);
    CHK_GG(st,&s,true,NULL,&dummy,&dummy,1);         CHK_GG(st,&s,true,&dummy,NULL,&dummy,1);
    CHK_GG(st,&s,true,&dummy,&dummy,NULL,1);         CHK_GG(st,&s,true,&dummy,&dummy,&dummy,0);
    s.ready = false;
    CHK_BF16(st,&s,&dummy,&dummy,&dummy,&dummy,1);   CHK_FP8(st,&s,&dummy,&dummy,&dummy,&dummy,1);
    CHK_GG(st,&s,true,&dummy,&dummy,&dummy,1);
    s.ready = true;
    {
        CUfunction sf = s.fn_fa3_bf16_s2q2; s.fn_fa3_bf16_s2q2 = NULL; CHK_BF16(st,&s,&dummy,&dummy,&dummy,&dummy,1); s.fn_fa3_bf16_s2q2 = sf;
        sf = s.fn_fa3_fp8_bc128; s.fn_fa3_fp8_bc128 = NULL; CHK_FP8(st,&s,&dummy,&dummy,&dummy,&dummy,1); s.fn_fa3_fp8_bc128 = sf;
        sf = s.fn_gg_fp8_c1; s.fn_gg_fp8_c1 = NULL; CHK_GG(st,&s,true,&dummy,&dummy,&dummy,1); s.fn_gg_fp8_c1 = sf;
        sf = s.fn_gg_bf16_c1; s.fn_gg_bf16_c1 = NULL; CHK_GG(st,&s,false,&dummy,&dummy,&dummy,1); s.fn_gg_bf16_c1 = sf;
    }
    st->cu.cuLaunchKernel = NULL;
    CHK_BF16(st,&s,&dummy,&dummy,&dummy,&dummy,1); CHK_FP8(st,&s,&dummy,&dummy,&dummy,&dummy,1);
    CHK_GG(st,&s,false,&dummy,&dummy,&dummy,1);
    st->cu.cuLaunchKernel = fake_launch;
#undef CHK_BF16
#undef CHK_FP8
#undef CHK_GG

    /* Free under capture_stuck must defer module and invoke 0 cuModuleUnload calls. */
    CUmodule orig_mod = s.mod;
    CUmodule defer_mod = NULL;
    st->cu.capture_stuck = true;
    rt_hopper_soc_90a_free_ex(st, &s, &defer_mod);
    CHECK(g_mod_unload_calls == 0 && defer_mod == orig_mod && s.mod == NULL && !s.ready);
    st->cu.capture_stuck = false;

    /* Healthy free unloads cleanly. */
    rt_hopper_soc_90a_init(st, &s, fake_set_attr);
    CHECK(s.ready);
    rt_hopper_soc_90a_free_ex(st, &s, &defer_mod);
    CHECK(g_mod_unload_calls == 1 && defer_mod == NULL && s.mod == NULL && !s.ready);

    /* rt_cuda_sm90a_wgmma_init must reject poisoned & capture_stuck; free under capture_stuck defers cu_lib + hsoc.mod. */
    RtSm90WgmmaState ws;
    char eb[128] = {0};
    st->poisoned = true;
    CHECK(!rt_cuda_sm90a_wgmma_init(st, &ws, eb, sizeof(eb)));
    st->poisoned = false;
    st->cu.capture_stuck = true;
    CHECK(!rt_cuda_sm90a_wgmma_init(st, &ws, eb, sizeof(eb)));
    st->cu.capture_stuck = false;

    memset(&ws, 0, sizeof(ws));
    ws.mod_sm90a = (CUmodule)(uintptr_t)0x3001u;
    ws.mod_fb = (CUmodule)(uintptr_t)0x3002u;
    ws.hsoc.mod = (CUmodule)(uintptr_t)0x3003u;
    ws.hsoc.ready = true;
    ws.cu_lib = (void *)(uintptr_t)0x3004u; /* sentinel: dlclose would crash if invoked! */
    g_mod_unload_calls = 0;
    g_deferred_count = 0;
    st->cu.capture_stuck = true;
    rt_cuda_sm90a_wgmma_free(st, &ws);
    CHECK(g_mod_unload_calls == 0);
    CHECK(g_deferred_count == 4);
    CHECK(g_deferred_handles[0] == (void *)(uintptr_t)0x3003u);
    CHECK(g_deferred_handles[1] == (void *)(uintptr_t)0x3001u);
    CHECK(g_deferred_handles[2] == (void *)(uintptr_t)0x3002u);
    CHECK(g_deferred_handles[3] == (void *)(uintptr_t)0x3004u);

    free(st);
    printf("[PASS] Hopper SoC PTX invariants, init/launch guards & capture_stuck deferral\n");
}

/* -------------------------------------------------------------------------
 * 2. Residual RMSNorm dispatch, bounds, NULL ptr, eps, capture & arch gating
 * ------------------------------------------------------------------------- */
static void test_hsoc_rmsnorm_dispatch(void) {
    reset_fakes();
    RtState *st = (RtState *)calloc(1, sizeof(*st));
    CHECK(st != NULL);
    init_fake_st(st);
    CUdeviceptr px = 0x10000, pr = 0x20000, pw = 0x30000, pxs = 0x40000, py = 0x50000;
    bool cap_fail = false;
    char ec[64] = {0}, eb[128] = {0};

    /* NULL device pointers, negative/non-finite eps, NULL cuLaunchKernel, bad dims/align must return 0. */
#define CHK_RMS(x,r,w,xs,y,m,d,e,cap) rt_hopper_soc_res_rmsnorm_bf16(st,(x),(r),(w),(xs),(y),(m),(d),(e),(cap),&cap_fail,ec,eb,sizeof(eb))
    CHECK(CHK_RMS(0,pr,pw,pxs,py,8,8192,1e-6f,false) == 0 && CHK_RMS(px,0,pw,pxs,py,8,8192,1e-6f,false) == 0);
    CHECK(CHK_RMS(px,pr,0,pxs,py,8,8192,1e-6f,false) == 0 && CHK_RMS(px,pr,pw,pxs,0,8,8192,1e-6f,false) == 0);
    CHECK(CHK_RMS(px,pr,pw,pxs,py,8,8192,-1e-6f,false) == 0 && CHK_RMS(px,pr,pw,pxs,py,8,8192,NAN,false) == 0);
    CHECK(CHK_RMS(px,pr,pw,pxs,py,8,8192,INFINITY,false) == 0 && CHK_RMS(px,pr,pw,pxs,py,8,2040,1e-6f,false) == 0);
    CHECK(CHK_RMS(px,pr,pw,pxs,py,8,8200,1e-6f,false) == 0 && CHK_RMS(px,pr,pw,pxs,py,8,2052,1e-6f,false) == 0);
    CHECK(CHK_RMS(px,pr,pw,pxs+8,py,8,8192,1e-6f,false) == 0);
    st->cu.cuLaunchKernel = NULL; CHECK(CHK_RMS(px,pr,pw,pxs,py,8,8192,1e-6f,false) == 0); st->cu.cuLaunchKernel = fake_launch;
    CHECK(g_mod_load_calls == 0);
    st->cu.is_capturing = true; CHECK(CHK_RMS(px,pr,pw,pxs,py,8,8192,1e-6f,false) == 0); st->cu.is_capturing = false;
    st->cu.capture_stuck = true; CHECK(CHK_RMS(px,pr,pw,pxs,py,8,8192,1e-6f,false) == 0); st->cu.capture_stuck = false;
    CHECK(g_mod_load_calls == 0 && st->cu.hsoc_rms_state == 0);
    g_fake_cc_major = 10; g_fake_cc_minor = 0; CHECK(CHK_RMS(px,pr,pw,pxs,py,8,8192,1e-6f,false) == 0);
    CHECK(g_mod_load_calls == 0 && st->cu.hsoc_rms_state == -1);
    rt_hopper_soc_rms_clear_host(st); CHECK(st->cu.hsoc_rms_state == 0 && st->cu.hsoc_rms_mod == NULL);
    g_fake_cc_major = 9; g_fake_cc_minor = 0;
    CHECK(CHK_RMS(px,pr,pw,pxs,py,16,8192,0.0f,false) == 1 && g_mod_load_calls == 1 && g_launch_calls == 1 && g_last_bx == 512u && g_last_gx == 16u);
    CHECK(strcmp((const char *)g_last_launch_fn, "alien_hopper_res_rmsnorm_bf16_d8192") == 0);
    CHECK(CHK_RMS(px,pr,pw,0,py,12,8192,1e-6f,false) == 1 && g_mod_load_calls == 1 && g_launch_calls == 2 && g_last_bx == 256u && g_last_gx == 12u);
    CHECK(strcmp((const char *)g_last_launch_fn, "alien_hopper_res_rmsnorm_bf16_gen") == 0);
    st->cu.capture_stuck = true; CHECK(CHK_RMS(px,pr,pw,pxs,py,16,8192,1e-6f,false) == 0 && g_launch_calls == 2); st->cu.capture_stuck = false;
    CHECK(CHK_RMS(px,pr,pw,pxs,py,4,2048,1e-6f,false) == 1 && g_launch_calls == 3 && g_last_bx == 256u && st->cu.hsoc_rms_launches == 3u && st->cuda_launches == 3u);
    st->cu.is_capturing = true; g_launch_rc = (CUresult)700;
    CHECK(CHK_RMS(px,pr,pw,pxs,py,4,2048,1e-6f,true) == -1 && cap_fail && strcmp(ec, "ERR_CUDA") == 0);
#undef CHK_RMS

    free(st);
    printf("[PASS] Hopper SoC residual RMSNorm host dispatch & lifecycle guards\n");
}

/* -------------------------------------------------------------------------
 * 3. FA3 BF16 & FP8 4D TMA encoding (cross-batch isolation) + stride bounds
 * ------------------------------------------------------------------------- */
static void test_fa3_4d_tma_and_ggemm_guards(void) {
    reset_fakes();
    RtState *st = (RtState *)calloc(1, sizeof(*st));
    CHECK(st != NULL);
    init_fake_st(st);
    RtSm90WgmmaState ws;
    init_fake_ws(st, &ws);
    CHECK(ws.hsoc.ready);

    CUdeviceptr q = 0x10000, k = 0x20000, v = 0x30000, o = 0x40000, lse = 0x50000, norm = 0x60000;

    /* 3a. FA3 BF16 with B=2, Sq=128, Sk=192 (Sk%128!=0): MUST encode 4D TMA {128, H_kv, 192, 2} (never flattened 384). */
    g_tmap_calls = 0; g_launch_calls = 0;
    CHECK(rt_cuda_sm90a_dense_bshd_attn_fwd(st, &ws, q, k, v, o, lse, norm, 2, 128, 192, 8, 2, 0.088388f, 0) == CUDA_SUCCESS);
    CHECK(g_tmap_calls == 4 && g_launch_calls == 1 && st->cu.hsoc_fa3_bf16_launches == 1u);
    CHECK(strcmp((const char *)g_last_launch_fn, "alien_hopper_fa3_bf16_s2q2") == 0);
    CHECK(g_last_use_tma_o == 1);
    /* Q (idx 0) and O (idx 3): 4D {128, 8, 128, 2}, gstr={256, 2048, 262144}, box={64,1,64,1} */
    CHECK(g_tmaps[0].rank == 4u && g_tmaps[0].gdim[0] == 128u && g_tmaps[0].gdim[1] == 8u &&
          g_tmaps[0].gdim[2] == 128u && g_tmaps[0].gdim[3] == 2u && g_tmaps[0].gstr[2] == 256ULL * 8ULL * 128ULL);
    CHECK(g_tmaps[3].rank == 4u && g_tmaps[3].gdim[2] == 128u && g_tmaps[3].gdim[3] == 2u);
    /* K (idx 1) and V (idx 2): 4D {128, 2, 192, 2}, gstr={256, 512, 98304}, box={64,1,128,1} */
    CHECK(g_tmaps[1].rank == 4u && g_tmaps[1].gdim[1] == 2u && g_tmaps[1].gdim[2] == 192u && g_tmaps[1].gdim[3] == 2u &&
          g_tmaps[1].gstr[2] == 256ULL * 2ULL * 192ULL && g_tmaps[1].box[2] == 128u && g_tmaps[1].box[3] == 1u);
    CHECK(g_tmaps[2].rank == 4u && g_tmaps[2].gdim[2] == 192u && g_tmaps[2].gdim[3] == 2u);

    /* 3b. Sk=4096 hits hsoc (4D); B=2, Sk=4097 (Sk%128!=0) ALSO uses 4D (never cross-batch 3D!);
     * B=2, Sk=4224 (Sk%128==0, Sq%64==0) cleanly uses legacy 3D. */
    g_tmap_calls = 0; g_launch_calls = 0;
    CHECK(rt_cuda_sm90a_dense_bshd_attn_fwd(st, &ws, q, k, v, o, lse, 0, 2, 128, 4096, 8, 2, 0.088388f, 0) == CUDA_SUCCESS);
    CHECK(g_tmaps[1].rank == 4u && st->cu.hsoc_fa3_bf16_launches == 2u);

    g_tmap_calls = 0; g_launch_calls = 0;
    CHECK(rt_cuda_sm90a_dense_bshd_attn_fwd(st, &ws, q, k, v, o, lse, 0, 2, 128, 4097, 8, 2, 0.088388f, 0) == CUDA_SUCCESS);
    CHECK(g_tmap_calls == 4 && g_tmaps[1].rank == 4u && g_tmaps[1].gdim[2] == 4097u && g_tmaps[1].gdim[3] == 2u &&
          st->cu.hsoc_fa3_bf16_launches == 3u && st->cu.legacy_fa3_bf16_launches == 0u);

    g_tmap_calls = 0; g_launch_calls = 0;
    CHECK(rt_cuda_sm90a_dense_bshd_attn_fwd(st, &ws, q, k, v, o, lse, 0, 2, 128, 4224, 8, 2, 0.088388f, 0) == CUDA_SUCCESS);
    CHECK(g_tmap_calls == 3 && g_tmaps[1].rank == 3u && g_tmaps[1].gdim[2] == 8448u && st->cu.legacy_fa3_bf16_launches == 1u);

    /* Unaligned batched tail with ALIEN_ML_DISABLE_HSOC_FA3=1 MUST reject (INELIGIBLE), never use 3D TMA! */
    setenv("ALIEN_ML_DISABLE_HSOC_FA3", "1", 1);
    g_tmap_calls = 0; g_launch_calls = 0;
    CHECK(rt_cuda_sm90a_dense_bshd_attn_fwd(st, &ws, q, k, v, o, lse, 0, 2, 128, 4097, 8, 2, 0.088388f, 0) == RT_SM90_CUDA_INELIGIBLE);
    CHECK(g_tmap_calls == 0 && g_launch_calls == 0);
    unsetenv("ALIEN_ML_DISABLE_HSOC_FA3");

    /* Driver launch error CUDA_ERROR_INVALID_VALUE (1) MUST NOT collide with RT_SM90_CUDA_INELIGIBLE (-1). */
    g_launch_rc = (CUresult)1;
    CHECK(rt_cuda_sm90a_dense_bshd_attn_fwd(st, &ws, q, k, v, o, lse, 0, 2, 128, 192, 8, 2, 0.088388f, 0) == (CUresult)1);
    CHECK((CUresult)1 != RT_SM90_CUDA_INELIGIBLE);
    g_launch_rc = CUDA_SUCCESS;

    /* 3c. 4D TMA 40-bit stride boundary for BF16:
     * H=4096, Sq=1048576 -> 256*H*Sq = 2^40 (exceeds 2^40-1 -> must skip hsoc 4D and use legacy 3D!).
     * H=4096, Sq=1048575 -> 256*H*Sq = 2^40 - 1048576 <= 2^40-1 (hits hsoc 4D!). */
    g_tmap_calls = 0;
    CHECK(rt_cuda_sm90a_dense_bshd_attn_fwd(st, &ws, q, k, v, o, lse, 0, 1, 1048576, 128, 4096, 4096, 0.088388f, 0) == CUDA_SUCCESS);
    CHECK(g_tmaps[0].rank == 3u && st->cu.legacy_fa3_bf16_launches == 2u);

    g_tmap_calls = 0;
    CHECK(rt_cuda_sm90a_dense_bshd_attn_fwd(st, &ws, q, k, v, o, lse, 0, 1, 1048575, 128, 4096, 4096, 0.088388f, 0) == CUDA_SUCCESS);
    CHECK(g_tmaps[0].rank == 4u && st->cu.hsoc_fa3_bf16_launches == 4u);

    /* 3d. FA3 FP8 with B=2, Sq=128, Sk=144 (Sk%128!=0): MUST encode 4D TMA {128, H_kv, 144, 2}. */
    g_tmap_calls = 0; g_launch_calls = 0;
    CHECK(rt_cuda_sm90a_dense_bshd_attn_fp8_fwd(st, &ws, q, k, v, o, lse, 2, 128, 144, 8, 2, 0.088388f, 1.0f, false) == CUDA_SUCCESS);
    CHECK(g_tmap_calls == 4 && st->cu.hsoc_fa3_fp8_launches == 1u);
    CHECK(strcmp((const char *)g_last_launch_fn, "alien_hopper_fa3_fp8_bc128") == 0);
    CHECK(g_tmaps[0].rank == 4u && g_tmaps[0].gstr[2] == 128ULL * 8ULL * 128ULL);
    CHECK(g_tmaps[2].rank == 4u && g_tmaps[2].gdim[2] == 144u && g_tmaps[2].gdim[3] == 2u &&
          g_tmaps[2].gstr[2] == 128ULL * 2ULL * 144ULL);
    CHECK(g_tmaps[3].rank == 4u && g_tmaps[3].gstr[2] == 256ULL * 8ULL * 128ULL);

    /* FP8 40-bit stride boundary for O (256*H*Sq): Sq=1048576 -> legacy 3D; Sq=1048575 -> hsoc 4D. */
    g_tmap_calls = 0;
    CHECK(rt_cuda_sm90a_dense_bshd_attn_fp8_fwd(st, &ws, q, k, v, o, lse, 1, 1048576, 128, 4096, 4096, 0.088388f, 1.0f, false) == CUDA_SUCCESS);
    CHECK(g_tmaps[0].rank == 3u && st->cu.legacy_fa3_fp8_launches == 1u);

    g_tmap_calls = 0;
    CHECK(rt_cuda_sm90a_dense_bshd_attn_fp8_fwd(st, &ws, q, k, v, o, lse, 1, 1048575, 128, 4096, 4096, 0.088388f, 1.0f, false) == CUDA_SUCCESS);
    CHECK(g_tmaps[0].rank == 4u && st->cu.hsoc_fa3_fp8_launches == 2u);

    /* ALIEN_ML_DISABLE_HSOC_FA3="1" disables hsoc (uses legacy 3D only when aligned; rejects unaligned batched tail); "10" must NOT disable it. */
    setenv("ALIEN_ML_DISABLE_HSOC_FA3", "1", 1);
    g_tmap_calls = 0;
    CHECK(rt_cuda_sm90a_dense_bshd_attn_fp8_fwd(st, &ws, q, k, v, o, lse, 2, 128, 144, 8, 2, 0.088388f, 1.0f, false) == RT_SM90_CUDA_INELIGIBLE);
    CHECK(g_tmap_calls == 0);
    CHECK(rt_cuda_sm90a_dense_bshd_attn_fp8_fwd(st, &ws, q, k, v, o, lse, 2, 128, 256, 8, 2, 0.088388f, 1.0f, false) == CUDA_SUCCESS);
    CHECK(g_tmaps[0].rank == 3u && st->cu.legacy_fa3_fp8_launches == 2u);
    setenv("ALIEN_ML_DISABLE_HSOC_FA3", "10", 1);
    g_tmap_calls = 0;
    CHECK(rt_cuda_sm90a_dense_bshd_attn_fp8_fwd(st, &ws, q, k, v, o, lse, 2, 128, 144, 8, 2, 0.088388f, 1.0f, false) == CUDA_SUCCESS);
    CHECK(g_tmaps[0].rank == 4u && st->cu.hsoc_fa3_fp8_launches == 3u);
    unsetenv("ALIEN_ML_DISABLE_HSOC_FA3");

    /* 3e. Dense FP8 GEMM: 40-bit stride boundary + ALIEN_ML_DISABLE_HSOC_GG exact "1" + NULL fn_tmap_encode. */
    st->cu.sm90a_wgmma = &ws; g_tmap_calls = 0;
    CHECK(rt_cuda_sm90a_dense_fp8_gemm(st, q, k, o, lse, norm, 2048, 1048576, 1048576, 1.0f) == RT_SM90_CUDA_INELIGIBLE && g_tmap_calls == 0);
    CHECK(rt_cuda_sm90a_dense_fp8_gemm(st, q, k, o, lse, norm, 2048, 1048704, 1048448, 1.0f) == CUDA_SUCCESS && g_tmap_calls == 3 && st->cu.hsoc_gg_launches == 1u);
    setenv("ALIEN_ML_DISABLE_HSOC_GG", "1", 1); g_tmap_calls = 0;
    CHECK(rt_cuda_sm90a_dense_fp8_gemm(st, q, k, o, lse, norm, 2048, 2048, 2048, 1.0f) == RT_SM90_CUDA_INELIGIBLE && g_tmap_calls == 0);
    CHECK(rt_cuda_sm90a_grouped_gemm(st, &ws, RT_SM90_DT_E4M3, RT_SM90_DT_BF16, false, q, k, lse, 0, 0, o, 2, 128, 128, 128, 1.0f, 1.0f, RT_SM90_EP_NONE) == CUDA_SUCCESS);
    CHECK(st->cu.legacy_gg_tma_launches == 1u && st->cu.hsoc_gg_launches == 1u);
    setenv("ALIEN_ML_DISABLE_HSOC_GG", "10", 1);
    CHECK(rt_cuda_sm90a_dense_fp8_gemm(st, q, k, o, lse, norm, 2048, 2048, 2048, 1.0f) == CUDA_SUCCESS && st->cu.hsoc_gg_launches == 2u);
    CHECK(rt_cuda_sm90a_grouped_gemm(st, &ws, RT_SM90_DT_E4M3, RT_SM90_DT_BF16, false, q, k, lse, 0, 0, o, 2, 128, 128, 128, 1.0f, 1.0f, RT_SM90_EP_NONE) == CUDA_SUCCESS && st->cu.hsoc_gg_launches == 3u);
    unsetenv("ALIEN_ML_DISABLE_HSOC_GG");
    CUfunction saved_gg_fp8 = ws.hsoc.fn_gg_fp8_c1; ws.hsoc.fn_gg_fp8_c1 = NULL;
    CHECK(rt_cuda_sm90a_grouped_gemm(st, &ws, RT_SM90_DT_E4M3, RT_SM90_DT_BF16, false, q, k, lse, 0, 0, o, 2, 128, 128, 128, 1.0f, 1.0f, RT_SM90_EP_NONE) == CUDA_SUCCESS && st->cu.legacy_gg_tma_launches == 2u);
    ws.hsoc.fn_gg_fp8_c1 = saved_gg_fp8;
    CUfunction saved_gg_bf16 = ws.hsoc.fn_gg_bf16_c1; ws.hsoc.fn_gg_bf16_c1 = NULL;
    CHECK(rt_cuda_sm90a_grouped_gemm(st, &ws, RT_SM90_DT_BF16, RT_SM90_DT_BF16, false, q, k, lse, 0, 0, o, 2, 128, 128, 128, 1.0f, 1.0f, RT_SM90_EP_NONE) == CUDA_SUCCESS && st->cu.legacy_gg_tma_launches == 3u);
    ws.hsoc.fn_gg_bf16_c1 = saved_gg_bf16;
    ws.fn_tmap_encode = NULL;
    CHECK(rt_cuda_sm90a_dense_bshd_attn_fwd(st, &ws, q, k, v, o, lse, norm, 1, 128, 128, 8, 2, 0.088388f, 0) == RT_SM90_CUDA_INELIGIBLE);
    CHECK(rt_cuda_sm90a_dense_bshd_attn_fp8_fwd(st, &ws, q, k, v, o, lse, 1, 128, 128, 8, 2, 0.088388f, 1.0f, false) == RT_SM90_CUDA_INELIGIBLE);
    CHECK(rt_cuda_sm90a_dense_fp8_gemm(st, q, k, o, lse, norm, 2048, 2048, 2048, 1.0f) == RT_SM90_CUDA_INELIGIBLE);
    ws.fn_tmap_encode = fake_tmap_encode;
    st->cu.sm90a_wgmma = NULL; rt_cuda_sm90a_wgmma_free(st, &ws); free(st);
    printf("[PASS] FA3 BF16/FP8 4D TMA encoding, 40-bit stride bounds & GGEMM guards\n");
}

/* Pure FP64 FA3 softmax oracle (cases 1..12) moved to tests/ml/m30_hopper_sm90a_pure_aln_test.aln. */
int main(void) {
    test_hsoc_ptx_and_lifecycle();
    test_hsoc_rmsnorm_dispatch();
    test_fa3_4d_tma_and_ggemm_guards();
    printf("[PASS] test_rt_hopper_soc ALL PASSED\n");
    return 0;
}
