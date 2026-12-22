#ifndef ALIEN_ML_RT_CUDA_QUANT_W4_TURBO_H
#define ALIEN_ML_RT_CUDA_QUANT_W4_TURBO_H

/* Pure-Alien PTX overlay (rt_cuda_quant_w4_turbo_ptx.h) is emitted at build time
 * by ext/ml/kernels/emit_ml_ptx.aln (source: ext/ml/kernels/emit_quant_w4_turbo.aln;
 * 6 entry kernels, PTX 7.4 sm_80, 0 .local). */
#ifdef ALIEN_ML_HAVE_GENERATED_PTX
#include "rt_cuda_quant_w4_turbo_ptx.h"
#endif

/* W4T consumes caller-owned device buffers. Keep all graph inputs and outputs
 * live through replay. Loading the module is kept outside stream capture. */
/* Smallest batch ever routed to the batched w4t_mmv_* kernels. */
#ifndef RT_W4T_MMV_MIN_M
#define RT_W4T_MMV_MIN_M 1u
#endif

/* A100 crossover of 8-warp w4t_mmv_* (16 rows/CTA, 256 threads, pipelined cp.async.ca)
 * against 8-warp w4t_gemv_* (8 rows/CTA, 256 threads). */
static bool rt_w4t_use_mmv(uint32_t m) {
    return m >= RT_W4T_MMV_MIN_M;
}

static bool rt_w4t_supported(const RtState *st) {
    int arch = 0;
    return st->is_cuda && st->cu.loaded && !st->cu.is_mock &&
           strncmp(st->sm_arch, "sm_", 3) == 0 &&
           rt_parse_int(st->sm_arch + 3, &arch) && arch >= 80;
}

static bool rt_w4t_ensure_module(RtState *st, char *errcode, char *errbuf, size_t errsz) {
    if (st->cu.w4t_mod) return true;
    if (st->cu.is_capturing) {
        strcpy(errcode, "ERR_CUDA");
        snprintf(errbuf, errsz, "W4T kernels could not be loaded before capture");
        return false;
    }
#ifndef ALIEN_ML_HAVE_GENERATED_PTX
    strcpy(errcode, "ERR_NO_CUDA");
    snprintf(errbuf, errsz, "W4T built without generated PTX overlay");
    return false;
#else
    CUmodule mod = NULL;
    CUresult result = st->cu.cuModuleLoadDataEx(&mod, RT_CUDA_W4_TURBO_PTX, 0, NULL, NULL);
    if (result != CUDA_SUCCESS) {
        strcpy(errcode, "ERR_CUDA");
        snprintf(errbuf, errsz, "cuModuleLoadDataEx(W4T) failed: %d", result);
        return false;
    }

    /* The batched entries are resolved by name per launch; probing them here
     * keeps lazy module loading out of CUDA Graph capture. */
    const char *const names[] = {"w4t_pack", "w4t_gemv_f16", "w4t_gemv_bf16", "w4t_gemv_general",
                                 "w4t_mmv_f16", "w4t_mmv_bf16"};
    CUfunction fn[sizeof(names) / sizeof(names[0])];
    for (size_t i = 0; i < sizeof(names) / sizeof(names[0]); ++i) {
        result = st->cu.cuModuleGetFunction(&fn[i], mod, names[i]);
        if (result != CUDA_SUCCESS) {
            st->cu.cuModuleUnload(mod);
            strcpy(errcode, "ERR_CUDA");
            snprintf(errbuf, errsz, "cuModuleGetFunction(%s) failed: %d", names[i], result);
            return false;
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

static void rt_cuda_w4_turbo_prepare_capture(RtState *st) {
    if (st->cu.w4t_mod || st->cu.is_capturing || !rt_cgraph_supported(st) || !rt_w4t_supported(st)) return;
    char errcode[64], errbuf[256];
    /* W4T is optional. A load failure must leave other graph operations usable. */
    (void)rt_w4t_ensure_module(st, errcode, errbuf, sizeof(errbuf));
}

static uint32_t rt_w4t_ceil_div(uint32_t value, uint32_t divisor) {
    return 1u + (value - 1u) / divisor;
}

static uint64_t rt_w4t_packed_words(uint32_t n, uint32_t padded_k) {
    return (uint64_t)rt_w4t_ceil_div(n, 16u) * 16u * (padded_k / 8u);
}

static bool rt_w4t_slot(RtState *st, const char *token, bool optional, const RtSlot **out) {
    uint64_t handle = 0;
    if (!rt_parse_u64(token, &handle)) return false;
    *out = rt_lookup_handle(st, handle);
    return (optional && handle == 0) || (*out && (*out)->is_cuda && (*out)->dev_ptr);
}

static bool rt_w4t_matches(const RtSlot *slot, RtDtype dtype, uint64_t numel) {
    return slot->dtype == dtype && (uint64_t)slot->numel == numel;
}

static int rt_w4t_launch_nt(RtState *st, CUfunction fn, uint32_t gx, uint32_t gy, uint32_t threads, uint32_t smem,
                            void **params, char *errcode, char *errbuf, size_t errsz) {
    CUresult result = st->cu.cuLaunchKernel(fn, gx, gy, 1u, threads, 1u, 1u, smem,
                                           st->cu.stream, params, NULL);
    if (result != CUDA_SUCCESS) {
        strcpy(errcode, "ERR_CUDA");
        snprintf(errbuf, errsz, "W4T kernel launch failed: %d", result);
        return -1;
    }
    st->cuda_launches++;
    return 1;
}

static int rt_w4t_launch(RtState *st, CUfunction fn, uint32_t gx, uint32_t gy, uint32_t smem, void **params,
                         char *errcode, char *errbuf, size_t errsz) {
    return rt_w4t_launch_nt(st, fn, gx, gy, 256u, smem, params, errcode, errbuf, errsz);
}

static int rt_w4t_pack(RtState *st, char **args, char *errcode, char *errbuf, size_t errsz) {
    const RtSlot *src, *dst;
    int rows, cols;
    if (!rt_parse_int(args[2], &rows) || !rt_parse_int(args[3], &cols) || rows < 1 || cols < 1 ||
        !rt_w4t_slot(st, args[0], false, &src) || !rt_w4t_slot(st, args[1], false, &dst)) {
        strcpy(errcode, "ERR_INVALID_ARG");
        snprintf(errbuf, errsz, "W4T_PACK requires live device buffers and positive N and K");
        return -1;
    }
    uint32_t n = (uint32_t)rows, k = (uint32_t)cols;
    uint32_t padded_k = rt_w4t_ceil_div(k, 128u) * 128u;
    uint64_t words = rt_w4t_packed_words(n, padded_k);
    if (words > UINT32_MAX || src == dst ||
        !rt_w4t_matches(src, DT_U32, (uint64_t)n * rt_w4t_ceil_div(k, 8u)) ||
        !rt_w4t_matches(dst, DT_U32, words)) {
        strcpy(errcode, "ERR_INVALID_ARG");
        snprintf(errbuf, errsz, "W4T_PACK requires distinct u32 input and padded output of the exact sizes");
        return -1;
    }
    if (!rt_w4t_ensure_module(st, errcode, errbuf, errsz)) return -1;
    CUdeviceptr p_src = src->dev_ptr, p_dst = dst->dev_ptr;
    void *params[] = {&p_src, &p_dst, &n, &k, &padded_k};
    return rt_w4t_launch(st, st->cu.fn_w4t_pack, rt_w4t_ceil_div((uint32_t)words, 256u), 1u, 0u, params,
                         errcode, errbuf, errsz);
}

static int rt_w4t_gemv(RtState *st, char **args, char *errcode, char *errbuf, size_t errsz) {
    const RtSlot *x, *packed, *scales, *zeros, *bias, *residual, *out;
    int batch, rows, cols, group_size;
    if (!rt_parse_int(args[7], &batch) || !rt_parse_int(args[8], &rows) ||
        !rt_parse_int(args[9], &cols) || !rt_parse_int(args[10], &group_size) ||
        batch < 1 || batch > 8 || rows < 1 || cols < 1 ||
        (group_size != 32 && group_size != 64 && group_size != 128)) {
        strcpy(errcode, "ERR_INVALID_ARG");
        snprintf(errbuf, errsz, "W4T_GEMV requires M in [1,8], positive N and K, and group size 32, 64 or 128");
        return -1;
    }
    if (!rt_w4t_slot(st, args[0], false, &x) || !rt_w4t_slot(st, args[1], false, &packed) ||
        !rt_w4t_slot(st, args[2], false, &scales) || !rt_w4t_slot(st, args[3], true, &zeros) ||
        !rt_w4t_slot(st, args[4], true, &bias) || !rt_w4t_slot(st, args[5], true, &residual) ||
        !rt_w4t_slot(st, args[6], false, &out)) {
        strcpy(errcode, "ERR_INVALID_ARG");
        snprintf(errbuf, errsz, "W4T_GEMV requires live device buffers or 0 for zeros, bias and residual");
        return -1;
    }
    RtDtype dt = x->dtype;
    if (dt != DT_F16 && dt != DT_BF16 && dt != DT_F32) {
        strcpy(errcode, "ERR_INVALID_ARG");
        snprintf(errbuf, errsz, "W4T_GEMV activation dtype must be f16, bf16 or f32");
        return -1;
    }
    uint32_t m = (uint32_t)batch, n = (uint32_t)rows, k = (uint32_t)cols;
    uint32_t group = (uint32_t)group_size;
    uint32_t padded_k = rt_w4t_ceil_div(k, 128u) * 128u;
    uint64_t weights = rt_w4t_packed_words(n, padded_k);
    uint64_t groups = (uint64_t)n * rt_w4t_ceil_div(k, group);
    uint64_t nx = (uint64_t)m * k, ny = (uint64_t)m * n;
    if (weights > UINT32_MAX || groups > UINT32_MAX || nx > UINT32_MAX || ny > UINT32_MAX ||
        !rt_w4t_matches(x, dt, nx) || !rt_w4t_matches(packed, DT_U32, weights) ||
        !rt_w4t_matches(scales, DT_F32, groups) || (zeros && !rt_w4t_matches(zeros, DT_F32, groups)) ||
        (bias && !rt_w4t_matches(bias, dt, n)) || (residual && !rt_w4t_matches(residual, dt, ny)) ||
        !rt_w4t_matches(out, dt, ny)) {
        strcpy(errcode, "ERR_INVALID_ARG");
        snprintf(errbuf, errsz, "W4T_GEMV buffer dtype or element count does not match the declared shape");
        return -1;
    }
    if (out == x || out == packed || out == scales || out == zeros || out == bias || out == residual) {
        strcpy(errcode, "ERR_INVALID_ARG");
        snprintf(errbuf, errsz, "W4T_GEMV output must be distinct from all inputs");
        return -1;
    }

    if (!rt_w4t_ensure_module(st, errcode, errbuf, errsz)) return -1;
    CUdeviceptr p_x = x->dev_ptr, p_w = packed->dev_ptr, p_s = scales->dev_ptr;
    CUdeviceptr p_z = zeros ? zeros->dev_ptr : 0, p_b = bias ? bias->dev_ptr : 0;
    CUdeviceptr p_r = residual ? residual->dev_ptr : 0, p_y = out->dev_ptr;
    uint32_t dtype = (uint32_t)dt;
    void *params[] = {&p_x, &p_w, &p_s, &p_z, &p_b, &p_r, &p_y, &m, &n, &k, &padded_k, &group, &dtype};
    bool fast = dt != DT_F32 && !zeros && group == 128u && n % 8u == 0 && k % 128u == 0;
    if (fast && rt_w4t_use_mmv(m) && (p_x & 15u) == 0) {
        /* 8-warp batched path: 16 rows/CTA, 256 threads, pipelined cp.async.ca, 2-stage L2::256B prefetch. */
        CUfunction mmv = NULL;
        CUresult r = st->cu.cuModuleGetFunction(&mmv, st->cu.w4t_mod, dt == DT_F16 ? "w4t_mmv_f16" : "w4t_mmv_bf16");
        if (r != CUDA_SUCCESS) {
            strcpy(errcode, "ERR_CUDA");
            snprintf(errbuf, errsz, "cuModuleGetFunction(w4t_mmv) failed: %d", r);
            return -1;
        }
        /* Eight warps x two stages x M rows of 272 B, and at least the 8 KB FP64 reduction. */
        uint32_t smem = 8u * 2u * m * 272u;
        return rt_w4t_launch(st, mmv, rt_w4t_ceil_div(n, 16u), 1u, smem < 8192u ? 8192u : smem, params,
                             errcode, errbuf, errsz);
    }
    unsigned int index = fast ? (dt == DT_F16 ? 0u : 1u) : 2u;
    return rt_w4t_launch(st, st->cu.fn_w4t_gemv[index], rt_w4t_ceil_div(n, 8u),
                         fast ? 1u : m, 0u, params, errcode, errbuf, errsz);
}

/* Returns 1 for success, -1 for a handled error, 0 for another dispatcher. */
static int rt_cuda_w4_turbo_try_dispatch(RtState *st, const char *verb, char **toks, int ntoks,
                                         char *errcode, char *errbuf, size_t errsz) {
    bool is_pack = strcmp(verb, "W4T_PACK") == 0;
    if (!is_pack && strcmp(verb, "W4T_GEMV") != 0) return 0;
    if (ntoks != (is_pack ? 7 : 14)) {
        strcpy(errcode, "ERR_PARSE");
        snprintf(errbuf, errsz, "%s", is_pack ? "W4T_PACK expects src dst N K"
                                             : "W4T_GEMV expects x packed scales zeros bias residual out M N K group");
        return -1;
    }
    if (!rt_w4t_supported(st)) {
        strcpy(errcode, "ERR_UNSUPPORTED");
        snprintf(errbuf, errsz, "W4T requires a real NVIDIA CUDA device with sm_80 or newer");
        return -1;
    }
    return is_pack ? rt_w4t_pack(st, toks + 3, errcode, errbuf, errsz)
                   : rt_w4t_gemv(st, toks + 3, errcode, errbuf, errsz);
}

#endif /* ALIEN_ML_RT_CUDA_QUANT_W4_TURBO_H */
