#ifndef ALIEN_ML_RT_CUDA_QUANT_H
#define ALIEN_ML_RT_CUDA_QUANT_H

#ifndef ALIEN_ML_HAVE_C9A_LEAVES
#error "rt_cuda_quant.h requires ALIEN_ML_HAVE_C9A_LEAVES and rt_c9a_cuda_leaves.o"
#endif

#include "rt_common.h"
#include "rt_cuda_quant_mma.h"

/* Pure-Alien PTX overlay (rt_cuda_quant_ptx.h) is emitted at build time by
 * ext/ml/kernels/emit_ml_ptx.aln (source: ext/ml/kernels/emit_quant.aln;
 * 30 entry kernels, PTX 7.0 sm_80, 0 .local). */
#ifdef ALIEN_ML_HAVE_GENERATED_PTX
#include "rt_cuda_quant_ptx.h"
#endif

/* Driver table order is the return order of c9a_dispatch (0..5), then two
 * internal GEMV fallbacks. Tensor-core selectors start after this table. */
#define RT_QUANT_NUM_KERNELS 8

_Static_assert(RT_QUANT_NUM_KERNELS == sizeof(((CudaApi *)0)->quant_fn) / sizeof(CUfunction),
               "quantized kernel table size mismatch");

#ifdef ALIEN_ML_HAVE_GENERATED_PTX
static const char *const rt_quant_entries[RT_QUANT_NUM_KERNELS] = {
    "quant_pack_w8", "quant_pack_w4", "quant_w8a16_gemv", "quant_w4a16_gemv",
    "quant_w8a16_gemm", "quant_w4a16_gemm", "quant_w4a16_mma", "quant_w8a16_mma",
};
#endif

static bool rt_quant_load(RtState *st, char *errcode, char *errbuf, size_t errsz) {
    if (st->cu.quant_mod) return true;
    if (st->cu.is_capturing)
        return rt_c9a_error(21, NULL, 0, errcode, errbuf, errsz) > 0;
#ifndef ALIEN_ML_HAVE_GENERATED_PTX
    return rt_c9a_error(22, NULL, 0, errcode, errbuf, errsz) > 0;
#else
    CUmodule mod = NULL;
    CUresult result = st->cu.cuModuleLoadDataEx(&mod, RT_CUDA_QUANT_PTX, 0, NULL, NULL);
    if (result != CUDA_SUCCESS)
        return rt_c9a_error(23, NULL, result, errcode, errbuf, errsz) > 0;
    CUfunction fn[RT_QUANT_NUM_KERNELS] = {0};
    for (int i = 0; i < RT_QUANT_NUM_KERNELS; ++i) {
        result = st->cu.cuModuleGetFunction(&fn[i], mod, rt_quant_entries[i]);
        if (result != CUDA_SUCCESS) {
            st->cu.cuModuleUnload(mod);
            return rt_c9a_error(24, rt_quant_entries[i], result, errcode, errbuf, errsz) > 0;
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
        int what = 24;
        /* 8 == CU_FUNC_ATTRIBUTE_MAX_DYNAMIC_SHARED_SIZE_BYTES: opt in above 48 KB. */
        if (result == CUDA_SUCCESS && smem > 49152u) {
            what = 25;
            result = set_attr ? set_attr(probe, 8, (int)smem) : (CUresult)801; /* CUDA_ERROR_NOT_SUPPORTED */
        }
        if (result != CUDA_SUCCESS) {
            st->cu.cuModuleUnload(mod);
            return rt_c9a_error(what, entry, result, errcode, errbuf, errsz) > 0;
        }
    }
    memcpy(st->cu.quant_fn, fn, sizeof(fn));
    st->cu.quant_mod = mod;
    return true;
#endif
}

/* Shared by quant and W4T. One slot per wire token; no pointers into RtState
 * cross this boundary. Only live device handles produce nonzero addresses. */
typedef struct {
    uint64_t id, dev;
    int64_t numel, dtype;
} C9Slot;
typedef struct {
    uint32_t gx, gy, bx, smem, fn, half, m, n, k, groups, shift, dtype, group, symmetric, padded;
    uint64_t zero, y, bias, residual;
} C9Plan;
#define C9_AT(T, f, n) (offsetof(T, f) == (n))
_Static_assert(sizeof(C9Slot) == 32 && C9_AT(C9Slot, id, 0) && C9_AT(C9Slot, dev, 8) &&
               C9_AT(C9Slot, numel, 16) && C9_AT(C9Slot, dtype, 24), "C9Slot ABI");
_Static_assert(sizeof(C9Plan) == 96 && C9_AT(C9Plan, gx, 0) && C9_AT(C9Plan, gy, 4) && C9_AT(C9Plan, bx, 8) &&
               C9_AT(C9Plan, smem, 12) && C9_AT(C9Plan, fn, 16) && C9_AT(C9Plan, half, 20) && C9_AT(C9Plan, m, 24) &&
               C9_AT(C9Plan, n, 28) && C9_AT(C9Plan, k, 32) && C9_AT(C9Plan, groups, 36) && C9_AT(C9Plan, shift, 40) &&
               C9_AT(C9Plan, dtype, 44) && C9_AT(C9Plan, group, 48) && C9_AT(C9Plan, symmetric, 52) &&
               C9_AT(C9Plan, padded, 56) && C9_AT(C9Plan, zero, 64) && C9_AT(C9Plan, y, 72) &&
               C9_AT(C9Plan, bias, 80) && C9_AT(C9Plan, residual, 88), "C9Plan ABI");
_Static_assert(sizeof(RtQmmaSpec) == 40 && C9_AT(RtQmmaSpec, entry, 0) && C9_AT(RtQmmaSpec, bm, 16) &&
               C9_AT(RtQmmaSpec, bn, 20) && C9_AT(RtQmmaSpec, threads, 24) && C9_AT(RtQmmaSpec, smem, 28) &&
               C9_AT(RtQmmaSpec, bk, 32), "Qmma ABI");
#undef C9_AT
_Static_assert(sizeof(RtQmmaKernel) == 4 && RT_QMMA_w8_wide == 0 && RT_QMMA_w8_mid == 1 && RT_QMMA_w8_m32 == 2 &&
               RT_QMMA_w8_skinny == 3 && RT_QMMA_w4_wide == 4 && RT_QMMA_w4_mid == 5 && RT_QMMA_w4_skinny == 6 &&
               RT_QMMV_w8_t1 == 7 && RT_QMMV_w8_t2 == 8 && RT_QMMV_w4_t1 == 9 && RT_QMMV_w4_t2 == 10 &&
               RT_QMMA_COUNT == 11, "Qmma kernel order");
extern int64_t c9a_dispatch(const void *, int64_t, int64_t, int64_t, int64_t);
extern int64_t c9a_handles(int64_t, const void *, int64_t);
extern int64_t c9a_plan(int64_t, const void *, int64_t, const void *, int64_t, const void *, int64_t,
                        int64_t, void *, int64_t);

static int rt_c9a_plan(RtState *st, int op, char **args, int count, int64_t min_m, C9Slot *slots, C9Plan *p) {
    uint64_t values[11] = {0};
    if (!args || count < 0 || count > 11) return -4;
    for (int i = 0; i < count; ++i)
        if (!rt_parse_u64(args[i], &values[i])) values[i] = UINT64_MAX;
    int mask = (int)c9a_handles(op, values, sizeof(values));
    if (mask < 0) return mask;
    for (int i = 0; i < count; ++i) {
        if (!(mask & (1 << i))) continue;
        RtSlot *slot = rt_lookup_handle(st, values[i]);
        if (!values[i]) slots[i].id = UINT64_MAX;
        else if (slot && slot->is_cuda && slot->dev_ptr)
            slots[i] = (C9Slot){(uintptr_t)slot, slot->dev_ptr, slot->numel, slot->dtype};
    }
    return (int)c9a_plan(op, values, sizeof(values), slots, 11 * sizeof(*slots), rt_qmma_specs,
                         sizeof(rt_qmma_specs), min_m, p, sizeof(*p));
}

/* Returns 0 for an unrelated verb, 1 on success, and -1 on an RPC error. */
static int rt_cuda_quant_try_dispatch(RtState *st, const char *verb, char **toks, int ntoks,
                                      char *errcode, char *errbuf, size_t errsz) {
    int op = (int)c9a_dispatch(verb, strnlen(verb, 17), ntoks, 0, st && st->is_cuda && st->cu.loaded && !st->cu.is_mock);
    if (op == -1) return 0;
    if (op < 0) return rt_c9a_error(-op, verb, 0, errcode, errbuf, errsz);
    if (op == 8) return rt_quant_load(st, errcode, errbuf, errsz) ? 1 : -1;
    C9Slot s[11] = {0};
    C9Plan p = {0};
    int rc = rt_c9a_plan(st, op, toks + 3, ntoks - 3, 0, s, &p);
    if (rc != 1) return rt_c9a_error(-rc, verb, 0, errcode, errbuf, errsz);
    if (!rt_quant_load(st, errcode, errbuf, errsz)) return -1;
    void *w8[] = {&s[0].dev, &s[1].dev, &s[2].dev, &p.n, &p.k, &p.dtype};
    void *w4[] = {&s[0].dev, &s[1].dev, &s[2].dev, &s[3].dev, &p.n, &p.k, &p.group, &p.symmetric, &p.dtype};
    void *linear[] = {&s[0].dev, &s[1].dev, &s[2].dev, &p.zero, &p.y, &p.bias, &p.residual,
                      &p.m, &p.n, &p.k, &p.groups, &p.shift, &p.dtype};
    void **params = op == 0 ? w8 : op == 1 ? w4 : linear;
    CUfunction fn = NULL;
    CUresult r = CUDA_SUCCESS;
    if (p.fn < RT_QUANT_NUM_KERNELS) fn = st->cu.quant_fn[p.fn];
    else r = st->cu.cuModuleGetFunction(&fn, st->cu.quant_mod, rt_qmma_specs[p.fn - RT_QUANT_NUM_KERNELS].entry[p.half]);
    if (r == CUDA_SUCCESS)
        r = st->cu.cuLaunchKernel(fn, p.gx, p.gy, 1, p.bx, 1, 1, p.smem, st->cu.stream, params, NULL);
    if (r != CUDA_SUCCESS) return rt_c9a_error(p.fn < RT_QUANT_NUM_KERNELS ? 26 : 27, verb, r, errcode, errbuf, errsz);
    st->cuda_launches++;
    return 1;
}

#endif /* ALIEN_ML_RT_CUDA_QUANT_H */
