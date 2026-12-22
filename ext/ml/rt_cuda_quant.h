#ifndef ALIEN_ML_RT_CUDA_QUANT_H
#define ALIEN_ML_RT_CUDA_QUANT_H

#include "rt_common.h"
#include "rt_cuda_quant_mma.h"

/* Pure-Alien PTX overlay (rt_cuda_quant_ptx.h) is emitted at build time by
 * ext/ml/kernels/emit_ml_ptx.aln (source: ext/ml/kernels/emit_quant.aln;
 * 30 entry kernels, PTX 7.0 sm_80, 0 .local). */
#ifdef ALIEN_ML_HAVE_GENERATED_PTX
#include "rt_cuda_quant_ptx.h"
#endif

typedef enum {
    RT_QUANT_PACK_W8, RT_QUANT_PACK_W4,
    RT_QUANT_W8_GEMV, RT_QUANT_W4_GEMV,
    RT_QUANT_W8_GEMM, RT_QUANT_W4_GEMM,
    RT_QUANT_W4_MMA, RT_QUANT_W8_MMA,
    RT_QUANT_NUM_KERNELS
} RtQuantOp;

_Static_assert(RT_QUANT_NUM_KERNELS == sizeof(((CudaApi *)0)->quant_fn) / sizeof(CUfunction),
               "quantized kernel table size mismatch");

static const struct {
    const char *verb;
    const char *entry;
} rt_quant_ops[] = {
    [RT_QUANT_PACK_W8] = { "QUANT_PACK_W8", "quant_pack_w8" },
    [RT_QUANT_PACK_W4] = { "QUANT_PACK_W4", "quant_pack_w4" },
    [RT_QUANT_W8_GEMV] = { "QUANT_W8A16_GEMV", "quant_w8a16_gemv" },
    [RT_QUANT_W4_GEMV] = { "QUANT_W4A16_GEMV", "quant_w4a16_gemv" },
    [RT_QUANT_W8_GEMM] = { "QUANT_W8A16_GEMM", "quant_w8a16_gemm" },
    [RT_QUANT_W4_GEMM] = { "QUANT_W4A16_GEMM", "quant_w4a16_gemm" },
    [RT_QUANT_W4_MMA] = { "QUANT_W4A16_GEMV", "quant_w4a16_mma" },
    [RT_QUANT_W8_MMA] = { "QUANT_W8A16_GEMV", "quant_w8a16_mma" },
};

static bool rt_quant_load(RtState *st, char *errcode, char *errbuf, size_t errsz) {
    if (st->cu.quant_mod) return true;
    if (st->cu.is_capturing) {
        strcpy(errcode, "ERR_INVALID_ARG");
        snprintf(errbuf, errsz, "run QUANT_WARMUP before CUDA Graph capture");
        return false;
    }
#ifndef ALIEN_ML_HAVE_GENERATED_PTX
    strcpy(errcode, "ERR_NO_CUDA");
    snprintf(errbuf, errsz, "quant built without generated PTX overlay");
    return false;
#else
    CUmodule mod = NULL;
    CUresult result = st->cu.cuModuleLoadDataEx(&mod, RT_CUDA_QUANT_PTX, 0, NULL, NULL);
    if (result != CUDA_SUCCESS) {
        strcpy(errcode, "ERR_CUDA");
        snprintf(errbuf, errsz, "cuModuleLoadDataEx(quant) failed: %d", result);
        return false;
    }
    CUfunction fn[RT_QUANT_NUM_KERNELS];
    for (int i = 0; i < RT_QUANT_NUM_KERNELS; ++i) {
        result = st->cu.cuModuleGetFunction(&fn[i], mod, rt_quant_ops[i].entry);
        if (result != CUDA_SUCCESS) {
            st->cu.cuModuleUnload(mod);
            strcpy(errcode, "ERR_CUDA");
            snprintf(errbuf, errsz, "cuModuleGetFunction(%s) failed: %d", rt_quant_ops[i].entry, result);
            return false;
        }
    }
    /* Resolve every tensor-core GEMM entry now so lazy module loading never
     * happens inside a CUDA Graph capture. Launches look them up by name. */
    CUresult (*set_attr)(CUfunction, int, int) = NULL;
    if (st->cu.dl_handle) {
        void *sym = dlsym(st->cu.dl_handle, "cuFuncSetAttribute");
        memcpy(&set_attr, &sym, sizeof(set_attr));
    }
    for (int i = 0; i < RT_QMMA_COUNT * 2; ++i) {
        CUfunction probe = NULL;
        const char *entry = rt_qmma_specs[i / 2].entry[i % 2];
        uint32_t smem = rt_qmma_specs[i / 2].smem;
        result = st->cu.cuModuleGetFunction(&probe, mod, entry);
        const char *what = "cuModuleGetFunction";
        /* 8 == CU_FUNC_ATTRIBUTE_MAX_DYNAMIC_SHARED_SIZE_BYTES: opt in above 48 KB. */
        if (result == CUDA_SUCCESS && smem > 49152u) {
            what = "cuFuncSetAttribute";
            result = set_attr ? set_attr(probe, 8, (int)smem) : (CUresult)801; /* CUDA_ERROR_NOT_SUPPORTED */
        }
        if (result != CUDA_SUCCESS) {
            st->cu.cuModuleUnload(mod);
            strcpy(errcode, "ERR_CUDA");
            snprintf(errbuf, errsz, "%s(%s) failed: %d", what, entry, result);
            return false;
        }
    }
    memcpy(st->cu.quant_fn, fn, sizeof(fn));
    st->cu.quant_mod = mod;
    return true;
#endif
}

static int rt_quant_launch(RtState *st, RtQuantOp op, uint32_t gx, uint32_t gy, uint32_t bx,
                           uint32_t smem, void **params, char *errcode, char *errbuf, size_t errsz) {
    if (gx == 0 || gx > INT32_MAX) {
        strcpy(errcode, "ERR_INVALID_ARG");
        snprintf(errbuf, errsz, "%s grid exceeds CUDA grid limits", rt_quant_ops[op].verb);
        return -1;
    }
    if (!rt_quant_load(st, errcode, errbuf, errsz)) return -1;
    CUresult result = st->cu.cuLaunchKernel(st->cu.quant_fn[op], gx, gy, 1u, bx, 1u, 1u,
                                          smem, st->cu.stream, params, NULL);
    if (result != CUDA_SUCCESS) {
        strcpy(errcode, "ERR_CUDA");
        snprintf(errbuf, errsz, "%s launch failed: %d", rt_quant_ops[op].verb, result);
        return -1;
    }
    st->cuda_launches++;
    return 1;
}

static bool rt_quant_dim(const char *token, uint32_t *dim) {
    uint64_t value;
    if (!rt_parse_u64(token, &value) || value == 0 || value > INT32_MAX) return false;
    *dim = (uint32_t)value;
    return true;
}

static bool rt_quant_extent(const RtSlot *slot, uint64_t items) {
    return slot && slot->is_cuda && slot->dev_ptr && (uint64_t)slot->numel == items;
}

static bool rt_quant_ptr_overlap(CUdeviceptr a0, uint64_t ab, CUdeviceptr b0, uint64_t bb) {
    if (!a0 || !b0 || ab == 0 || bb == 0) return false;
    return (a0 <= b0) ? ((uint64_t)(b0 - a0) < ab) : ((uint64_t)(a0 - b0) < bb);
}

static bool rt_quant_overlap(const RtSlot *a, uint64_t na, const RtSlot *b, uint64_t nb) {
    if (!a || !b || na == 0 || nb == 0) return false;
    return rt_quant_ptr_overlap(a->dev_ptr, na * (uint64_t)rt_dtype_size(a->dtype),
                                b->dev_ptr, nb * (uint64_t)rt_dtype_size(b->dtype));
}

static bool rt_quant_f32_slot(const RtSlot *slot, uint64_t items) {
    return rt_quant_extent(slot, items) && slot->dtype == DT_F32;
}

static bool rt_quant_float_slot(const RtSlot *slot, uint64_t items) {
    return rt_quant_extent(slot, items) &&
        (slot->dtype == DT_F32 || slot->dtype == DT_F16 || slot->dtype == DT_BF16);
}

static bool rt_quant_packed_slot(const RtSlot *slot, uint64_t items, bool w4) {
    return rt_quant_extent(slot, items) &&
        (w4 ? (slot->dtype == DT_I32 || slot->dtype == DT_U32) : slot->dtype == DT_U8);
}

static bool rt_quant_optional(RtState *st, const char *token, uint64_t items, CUdeviceptr *ptr) {
    uint64_t id;
    if (!rt_parse_u64(token, &id)) return false;
    if (id == 0) {
        *ptr = 0;
        return true;
    }
    RtSlot *slot = rt_lookup_handle(st, id);
    if (!rt_quant_f32_slot(slot, items)) return false;
    *ptr = slot->dev_ptr;
    return true;
}

static bool rt_quant_group(const char *token, uint32_t k, uint32_t *group) {
    return (k % 8 == 0) && rt_quant_dim(token, group) && (*group == 32 || *group == 64 || *group == 128);
}

static int rt_quant_pack(RtState *st, RtQuantOp op, char **arg, int count,
                         char *errcode, char *errbuf, size_t errsz) {
    bool w4 = op == RT_QUANT_PACK_W4;
    uint32_t n, k, group = 0, symmetric = 0;
    uint64_t mode;
    int dims = w4 ? 4 : 3;
    if (count != (w4 ? 8 : 5) || !rt_quant_dim(arg[dims], &n) || !rt_quant_dim(arg[dims + 1], &k) ||
        (w4 && (!rt_quant_group(arg[6], k, &group) || !rt_parse_u64(arg[7], &mode) || mode > 1))) {
        strcpy(errcode, "ERR_INVALID_ARG");
        snprintf(errbuf, errsz, "%s expects W packed scale %s", rt_quant_ops[op].verb,
                 w4 ? "zero N K group(32|64|128) symmetric(0|1), with K divisible by eight" : "N K");
        return -1;
    }
    if (w4) symmetric = (uint32_t)mode;
    uint64_t weights = (uint64_t)n * k;
    uint64_t metadata = w4 ? (uint64_t)n * ((k + group - 1) / group) : n;
    RtSlot *input = rt_ext_slot(st, arg[0]);
    RtSlot *packed = rt_ext_slot(st, arg[1]);
    RtSlot *scale = rt_ext_slot(st, arg[2]);
    RtSlot *zero = w4 ? rt_ext_slot(st, arg[3]) : NULL;
    uint64_t pitems = w4 ? weights / 8 : weights;
    if (!rt_quant_float_slot(input, weights) ||
        !rt_quant_packed_slot(packed, pitems, w4) ||
        !rt_quant_f32_slot(scale, metadata) ||
        rt_quant_overlap(packed, pitems, input, weights) ||
        rt_quant_overlap(scale, metadata, input, weights) ||
        rt_quant_overlap(packed, pitems, scale, metadata) ||
        (w4 && (!rt_quant_f32_slot(zero, metadata) ||
                rt_quant_overlap(zero, metadata, input, weights) ||
                rt_quant_overlap(zero, metadata, packed, pitems) ||
                rt_quant_overlap(zero, metadata, scale, metadata)))) {
        strcpy(errcode, "ERR_INVALID_ARG");
        snprintf(errbuf, errsz, "%s needs distinct CUDA slots with matching dtype and element counts",
                 rt_quant_ops[op].verb);
        return -1;
    }
    uint32_t dtype = (uint32_t)input->dtype;
    if (!w4) {
        void *params[] = { &input->dev_ptr, &packed->dev_ptr, &scale->dev_ptr, &n, &k, &dtype };
        return rt_quant_launch(st, op, n, 1, 128, 0, params, errcode, errbuf, errsz);
    }
    void *params[] = { &input->dev_ptr, &packed->dev_ptr, &scale->dev_ptr, &zero->dev_ptr,
                       &n, &k, &group, &symmetric, &dtype };
    return rt_quant_launch(st, op, (uint32_t)((metadata + 3) / 4), 1, 128, 0,
                           params, errcode, errbuf, errsz);
}

/* Launches one tensor-core spec. GEMM specs tile M x N by BM x BN; decode specs
 * (threads == 0) tile N by 16 rows and M by BM tokens, splitting K over up to
 * eight warps with at least two 128-K chunks each. Returns 0 when the grid
 * does not fit, leaving the caller's fallback path. */
static int rt_qmma_launch(RtState *st, RtQmmaKernel kid, bool f16, const char *verb, uint32_t m, uint32_t n,
                          uint32_t k, void **params, char *errcode, char *errbuf, size_t errsz) {
    const RtQmmaSpec *spec = &rt_qmma_specs[kid];
    uint32_t threads = spec->threads, smem = spec->smem;
    uint32_t gx = (m - 1u) / spec->bm + 1u, gy = (n - 1u) / spec->bn + 1u;
    if (threads == 0) {
        uint32_t warps = k / 256u;
        warps = warps < 1u ? 1u : (warps > 8u ? 8u : warps);
        threads = 32u * warps;
        smem = warps * (spec->bm / 8u) * 512u;
        uint32_t tmp = gx;
        gx = gy;
        gy = tmp;
    }
    if (gy > 65535u || k % spec->bk != 0) return 0;
    if (!rt_quant_load(st, errcode, errbuf, errsz)) return -1;
    CUfunction fn = NULL;
    CUresult result = st->cu.cuModuleGetFunction(&fn, st->cu.quant_mod, spec->entry[f16 ? 1 : 0]);
    if (result == CUDA_SUCCESS) {
        result = st->cu.cuLaunchKernel(fn, gx, gy, 1u, threads, 1u, 1u, smem, st->cu.stream, params, NULL);
    }
    if (result != CUDA_SUCCESS) {
        strcpy(errcode, "ERR_CUDA");
        snprintf(errbuf, errsz, "%s tensor-core launch failed: %d", verb, result);
        return -1;
    }
    st->cuda_launches++;
    return 1;
}

/* Picks the tensor-core kernel for M >= 2 half-precision activations with K a
 * multiple of 32 and 16-byte aligned X and W, or returns RT_QMMA_COUNT. The
 * shape rules come from A100 sweeps over Llama projection shapes: decode
 * sizes stream weights through registers, M <= 32 splits K inside the CTA,
 * mid-size M uses 64 x 32 split-K tiles and prefill-size M uses 128 x 64
 * tiles at three CTAs per SM unless N is too narrow to fill the SMs. */
static RtQmmaKernel rt_qmma_select(bool w4, uint32_t dtype, uint32_t m, uint32_t n, uint32_t k,
                                   uint32_t groups, uint32_t group_shift, CUdeviceptr x, CUdeviceptr w) {
    if ((dtype != DT_BF16 && dtype != DT_F16) || m < 2 || k % 32 != 0 || (x | w) % 16 != 0 ||
        (w4 && (uint64_t)n * groups > UINT32_MAX)) {
        return RT_QMMA_COUNT;
    }
    if (m <= 16 && k % 128 == 0 && (!w4 || group_shift == 7)) {
        if (m <= 8) return w4 ? RT_QMMV_w4_t1 : RT_QMMV_w8_t1;
        return w4 ? RT_QMMV_w4_t2 : RT_QMMV_w8_t2;
    }
    if (w4) {
        if (m <= 32) return RT_QMMA_w4_skinny;
        return m >= 256 && n >= 5120 && k <= 4096 ? RT_QMMA_w4_wide : RT_QMMA_w4_mid;
    }
    if (m <= 32) return n >= 4096 && k % 128 == 0 ? RT_QMMA_w8_m32 : RT_QMMA_w8_skinny;
    return m < 256 || n <= 2048 ? RT_QMMA_w8_mid : RT_QMMA_w8_wide;
}

static int rt_quant_linear(RtState *st, RtQuantOp op, char **arg, int count,
                           char *errcode, char *errbuf, size_t errsz) {
    bool w4 = op == RT_QUANT_W4_GEMV || op == RT_QUANT_W4_GEMM;
    bool gemv = op == RT_QUANT_W4_GEMV || op == RT_QUANT_W8_GEMV;
    uint32_t m, n, k, group = 0, groups = 0, group_shift = 0;
    int out_arg = w4 ? 4 : 3;
    int epilogue = w4 ? 9 : 7;
    if (count != epilogue + 2 || !rt_quant_dim(arg[out_arg + 1], &m) ||
        !rt_quant_dim(arg[out_arg + 2], &n) || !rt_quant_dim(arg[out_arg + 3], &k) ||
        (gemv && m > 8) || (w4 && !rt_quant_group(arg[8], k, &group))) {
        strcpy(errcode, "ERR_INVALID_ARG");
        snprintf(errbuf, errsz, "%s expects X packed scale %s",
                 rt_quant_ops[op].verb, w4 ? "zero Y M N K group bias residual" : "Y M N K bias residual");
        return -1;
    }
    if (w4) {
        groups = (k + group - 1) / group;
        group_shift = group == 32 ? 5 : (group == 64 ? 6 : 7);
    }
    uint64_t weights = (uint64_t)n * k;
    uint64_t outputs = (uint64_t)m * n;
    uint64_t metadata = w4 ? (uint64_t)n * groups : n;
    RtSlot *x = rt_ext_slot(st, arg[0]);
    RtSlot *packed = rt_ext_slot(st, arg[1]);
    RtSlot *scale = rt_ext_slot(st, arg[2]);
    RtSlot *zero = w4 ? rt_ext_slot(st, arg[3]) : NULL;
    RtSlot *out = rt_ext_slot(st, arg[out_arg]);
    CUdeviceptr bias, residual;
    uint64_t pitems = w4 ? weights / 8 : weights;
    uint64_t out_bytes = outputs * 4u;
    if (!rt_quant_float_slot(x, (uint64_t)m * k) ||
        !rt_quant_packed_slot(packed, pitems, w4) ||
        !rt_quant_f32_slot(scale, metadata) ||
        (w4 && !rt_quant_f32_slot(zero, metadata)) ||
        !rt_quant_f32_slot(out, outputs) ||
        rt_quant_overlap(out, outputs, x, (uint64_t)m * k) ||
        rt_quant_overlap(out, outputs, packed, pitems) ||
        rt_quant_overlap(out, outputs, scale, metadata) ||
        (w4 && rt_quant_overlap(out, outputs, zero, metadata)) ||
        !rt_quant_optional(st, arg[epilogue], n, &bias) ||
        rt_quant_ptr_overlap(out->dev_ptr, out_bytes, bias, (uint64_t)n * 4u) ||
        !rt_quant_optional(st, arg[epilogue + 1], outputs, &residual) ||
        (residual && residual != out->dev_ptr && rt_quant_ptr_overlap(out->dev_ptr, out_bytes, residual, out_bytes))) {
        strcpy(errcode, "ERR_INVALID_ARG");
        snprintf(errbuf, errsz, "%s needs CUDA slots with matching dtype, element counts, and no output alias except residual",
                 rt_quant_ops[op].verb);
        return -1;
    }
    uint32_t dtype = (uint32_t)x->dtype;
    CUdeviceptr zero_ptr = w4 ? zero->dev_ptr : 0;
    void *params[] = { &x->dev_ptr, &packed->dev_ptr, &scale->dev_ptr, &zero_ptr, &out->dev_ptr,
                       &bias, &residual, &m, &n, &k, &groups, &group_shift, &dtype };
    RtQmmaKernel tc = rt_qmma_select(w4, dtype, m, n, k, groups, group_shift, x->dev_ptr, packed->dev_ptr);
    if (tc != RT_QMMA_COUNT) {
        int launched = rt_qmma_launch(st, tc, dtype == DT_F16, rt_quant_ops[op].verb, m, n, k, params,
                                      errcode, errbuf, errsz);
        if (launched != 0) return launched;
    }
    /* A single token favors vector GEMV. Batch small aligned tiles to share
     * each packed load across activation rows. */
    if (gemv && m > 1 && dtype != DT_F32 && k % 128 == 0 && (!w4 || group == 128)) {
        uint32_t threads = k > 4096 && n <= 4096 ? 256 : 128;
        /* Match the staged sixteen weight rows and four FP32 partials per lane. */
        uint32_t weight_stride = w4 ? 80 : 144;
        uint32_t smem = (threads / 32) * (16 * weight_stride + 512);
        return rt_quant_launch(st, w4 ? RT_QUANT_W4_MMA : RT_QUANT_W8_MMA, (n + 15) / 16,
                               1, threads, smem, params, errcode, errbuf, errsz);
    }
    if (gemv) {
        return rt_quant_launch(st, op, (n + 3) / 4, m, 128, 0, params, errcode, errbuf, errsz);
    }
    uint64_t tiles = (uint64_t)((n + 31) / 32) * ((m + 15) / 16);
    uint32_t grid = tiles > INT32_MAX ? 0 : (uint32_t)tiles;
    return rt_quant_launch(st, op, grid, 1, 256, 0, params, errcode, errbuf, errsz);
}

/* Returns 0 for an unrelated verb, 1 on success, and -1 on an RPC error. */
static int rt_cuda_quant_try_dispatch(RtState *st, const char *verb, char **toks, int ntoks,
                                      char *errcode, char *errbuf, size_t errsz) {
    if (strncmp(verb, "QUANT_", 6) != 0) return 0;
    bool warmup = strcmp(verb, "QUANT_WARMUP") == 0;
    RtQuantOp op = RT_QUANT_NUM_KERNELS;
    if (!warmup) {
        for (int i = 0; i < RT_QUANT_W4_MMA; ++i) {
            if (strcmp(verb, rt_quant_ops[i].verb) == 0) {
                op = (RtQuantOp)i;
                break;
            }
        }
        if (op == RT_QUANT_NUM_KERNELS) return 0;
    }
    if (!st->is_cuda || !st->cu.loaded || st->cu.is_mock) {
        strcpy(errcode, "ERR_UNSUPPORTED");
        snprintf(errbuf, errsz, "%s requires a CUDA device with sm_80 or later", verb);
        return -1;
    }
    if (warmup) {
        if (ntoks != 3) {
            strcpy(errcode, "ERR_PARSE");
            snprintf(errbuf, errsz, "QUANT_WARMUP takes no args");
            return -1;
        }
        return rt_quant_load(st, errcode, errbuf, errsz) ? 1 : -1;
    }
    if (op == RT_QUANT_PACK_W4 || op == RT_QUANT_PACK_W8) {
        return rt_quant_pack(st, op, toks + 3, ntoks - 3, errcode, errbuf, errsz);
    }
    return rt_quant_linear(st, op, toks + 3, ntoks - 3, errcode, errbuf, errsz);
}

#endif /* ALIEN_ML_RT_CUDA_QUANT_H */
