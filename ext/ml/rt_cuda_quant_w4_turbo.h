#ifndef ALIEN_ML_RT_CUDA_QUANT_W4_TURBO_H
#define ALIEN_ML_RT_CUDA_QUANT_W4_TURBO_H

#ifndef ALIEN_ML_HAVE_C9A_LEAVES
#error "rt_cuda_quant_w4_turbo.h requires ALIEN_ML_HAVE_C9A_LEAVES and rt_c9a_cuda_leaves.o"
#endif

/* Pure-Alien PTX overlay (rt_cuda_quant_w4_turbo_ptx.h) is emitted at build time
 * by ext/ml/kernels/emit_ml_ptx.aln (source: ext/ml/kernels/emit_quant_w4_turbo.aln;
 * 6 entry kernels, PTX 7.4 sm_80, 0 .local). */
#ifdef ALIEN_ML_HAVE_GENERATED_PTX
#include "rt_cuda_quant_w4_turbo_ptx.h"
#endif

/* Smallest batch routed to w4t_mmv_*: A100 crossover of 8-warp MMV (16 rows/CTA,
 * 256 threads, pipelined cp.async.ca) against 8-warp GEMV (8 rows/CTA, 256 threads). */
#ifndef RT_W4T_MMV_MIN_M
#define RT_W4T_MMV_MIN_M 1u
#endif

extern int64_t c9a_supported(int64_t, const void *, int64_t);
static bool rt_w4t_supported(const RtState *st) {
    return c9a_supported(st->is_cuda && st->cu.loaded && !st->cu.is_mock, st->sm_arch,
                         strnlen(st->sm_arch, sizeof(st->sm_arch))) == 1;
}

static bool rt_w4t_ensure_module(RtState *st, char *errcode, char *errbuf, size_t errsz) {
    if (st->cu.w4t_mod) return true;
    if (st->cu.is_capturing)
        return rt_c9a_error(28, NULL, 0, errcode, errbuf, errsz) > 0;
#ifndef ALIEN_ML_HAVE_GENERATED_PTX
    return rt_c9a_error(29, NULL, 0, errcode, errbuf, errsz) > 0;
#else
    CUmodule mod = NULL;
    CUresult result = st->cu.cuModuleLoadDataEx(&mod, RT_CUDA_W4_TURBO_PTX, 0, NULL, NULL);
    if (result != CUDA_SUCCESS)
        return rt_c9a_error(30, NULL, result, errcode, errbuf, errsz) > 0;

    /* The batched entries are resolved by name per launch; probing them here
     * keeps lazy module loading out of CUDA Graph capture. */
    const char *const names[] = {"w4t_pack", "w4t_gemv_f16", "w4t_gemv_bf16", "w4t_gemv_general",
                                 "w4t_mmv_f16", "w4t_mmv_bf16"};
    CUfunction fn[sizeof(names) / sizeof(names[0])] = {0};
    for (size_t i = 0; i < sizeof(names) / sizeof(names[0]); ++i) {
        result = st->cu.cuModuleGetFunction(&fn[i], mod, names[i]);
        if (result != CUDA_SUCCESS) {
            st->cu.cuModuleUnload(mod);
            return rt_c9a_error(24, names[i], result, errcode, errbuf, errsz) > 0;
        }
    }
    if (st->cu.cuFuncSetAttribute) {
        /* 128 KB SMEM + 64 KB L1 carveout: fits 3-4 CTAs/SM at M=8 (max 34,816 B <= 48 KB default) while keeping L1 large for cp.async.ca. */
        (void)st->cu.cuFuncSetAttribute(fn[4], 9 /* PREFERRED_SHARED_MEMORY_CARVEOUT */, 75);
        (void)st->cu.cuFuncSetAttribute(fn[5], 9 /* PREFERRED_SHARED_MEMORY_CARVEOUT */, 75);
    }
    st->cu.fn_w4t_pack = fn[0];
    memcpy(st->cu.fn_w4t_gemv, fn + 1, sizeof(st->cu.fn_w4t_gemv));
    _Static_assert(sizeof(st->cu.fn_w4t_gemv) / sizeof(CUfunction) + 3 == sizeof(names) / sizeof(names[0]),
                   "W4T probe table covers the GEMV slots plus the two batched entries");
    st->cu.w4t_mod = mod;
    return true;
#endif
}

/* W4T consumes caller-owned device buffers. Keep all graph inputs and outputs
 * live through replay. Loading the module is kept outside stream capture. */
static void rt_cuda_w4_turbo_prepare_capture(RtState *st) {
    if (st->cu.w4t_mod || st->cu.is_capturing || !rt_cgraph_supported(st) || !rt_w4t_supported(st)) return;
    char errcode[64], errbuf[256];
    /* W4T is optional. A load failure must leave other graph operations usable. */
    (void)rt_w4t_ensure_module(st, errcode, errbuf, sizeof(errbuf));
}

extern int64_t c9a_ceil(int64_t, int64_t);
extern int64_t c9a_words(int64_t, int64_t);

static uint32_t rt_w4t_ceil_div(uint32_t value, uint32_t divisor) {
    return (uint32_t)c9a_ceil(value, divisor);
}

static uint64_t rt_w4t_packed_words(uint32_t n, uint32_t padded_k) {
    return (uint64_t)c9a_words(n, padded_k);
}

static int rt_w4t_launch(RtState *st, CUfunction fn, uint32_t gx, uint32_t gy, uint32_t smem, void **params,
                         char *errcode, char *errbuf, size_t errsz) {
    CUresult r = st->cu.cuLaunchKernel(fn, gx, gy, 1, 256, 1, 1, smem, st->cu.stream, params, NULL);
    if (r != CUDA_SUCCESS) return rt_c9a_error(31, NULL, r, errcode, errbuf, errsz);
    st->cuda_launches++;
    return 1;
}

/* Returns 1 for success, -1 for a handled error, 0 for another dispatcher. */
static int rt_cuda_w4_turbo_try_dispatch(RtState *st, const char *verb, char **toks, int ntoks,
                                         char *errcode, char *errbuf, size_t errsz) {
    int op = (int)c9a_dispatch(verb, strnlen(verb, 9), ntoks, 1, st && rt_w4t_supported(st));
    if (op == -1) return 0;
    if (op < 0) return rt_c9a_error(-op, NULL, 0, errcode, errbuf, errsz);
    C9Slot s[11] = {0};
    C9Plan p = {0};
    int rc = rt_c9a_plan(st, op, toks + 3, ntoks - 3, RT_W4T_MMV_MIN_M, s, &p);
    if (rc != 1) return rt_c9a_error(-rc, NULL, 0, errcode, errbuf, errsz);
    if (!rt_w4t_ensure_module(st, errcode, errbuf, errsz)) return -1;
    void *pack[] = {&s[0].dev, &s[1].dev, &p.n, &p.k, &p.padded};
    void *gemv[] = {&s[0].dev, &s[1].dev, &s[2].dev, &s[3].dev, &s[4].dev, &s[5].dev, &s[6].dev,
                    &p.m, &p.n, &p.k, &p.padded, &p.group, &p.dtype};
    CUfunction fn = st->cu.fn_w4t_pack;
    if (p.fn >= 4) {
        /* 8-warp batched path: 16 rows/CTA, 256 threads, pipelined cp.async.ca, 2-stage L2::256B prefetch. */
        CUresult r = st->cu.cuModuleGetFunction(&fn, st->cu.w4t_mod, p.fn == 4 ? "w4t_mmv_f16" : "w4t_mmv_bf16");
        if (r != CUDA_SUCCESS) return rt_c9a_error(24, "w4t_mmv", r, errcode, errbuf, errsz);
    } else if (p.fn) fn = st->cu.fn_w4t_gemv[p.fn - 1];
    return rt_w4t_launch(st, fn, p.gx, p.gy, p.smem, p.fn ? gemv : pack, errcode, errbuf, errsz);
}

#endif /* ALIEN_ML_RT_CUDA_QUANT_W4_TURBO_H */
