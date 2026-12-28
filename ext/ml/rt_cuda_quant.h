#ifndef ALIEN_ML_RT_CUDA_QUANT_H
#define ALIEN_ML_RT_CUDA_QUANT_H

#include "rt_common.h"
#include "rt_cuda_quant_mma.h"

/* Pure-Alien PTX overlay (rt_cuda_quant_ptx.h) is built by
 * ext/ml/kernels/emit_ml_ptx.aln (source: ext/ml/kernels/emit_train_mods/emit_quant.aln;
 * 30 entry kernels, PTX 7.0 sm_80, 0 .local).
 *
 * Verb classification, dimension/group/slot/overlap validation, tensor-core
 * kernel selection (qmma/qmmv), and fallback grid/smem planning live in
 * freestanding Typed Alien-S (ext/ml/kernels/rt_quant_suite_leaves.aln).
 * Selection rules follow A100 Llama projection sweeps: decode streams weights
 * through registers (splitting K across up to 8 warps), M<=32 splits K inside
 * the CTA, mid-M uses 64x32 split-K, and prefill uses 128x64 at 3 CTAs/SM
 * unless N is narrow; single-token favors GEMV while small aligned batches use
 * MMA staging 16 weight rows and 4 FP32 partials per lane. */
#ifdef ALIEN_ML_HAVE_GENERATED_PTX
#include "rt_cuda_quant_ptx.h"
#endif

#ifndef ALIEN_ML_HAVE_W2F_LEAVES
#error "rt_cuda_quant.h requires -DALIEN_ML_HAVE_W2F_LEAVES and rt_quant_suite_leaves.o"
#endif

typedef enum {
    RT_QUANT_PACK_W8, RT_QUANT_PACK_W4,
    RT_QUANT_W8_GEMV, RT_QUANT_W4_GEMV,
    RT_QUANT_W8_GEMM, RT_QUANT_W4_GEMM,
    RT_QUANT_W4_MMA, RT_QUANT_W8_MMA,
    RT_QUANT_NUM_KERNELS
} RtQuantOp;

typedef struct { uint64_t dev_ptr; int64_t numel, dtype, flags; } RtQuantSlotDesc;
typedef struct { int64_t op, parse_ok; uint64_t m, n, k, group, sym; int64_t pad; } RtQuantReq;
typedef struct {
    int64_t launch_kind, fn_idx, f16, gx, gy, bx, smem;
    uint64_t args[13];
} RtQuantPlan;

#define RQ_O(T, f, o) (offsetof(T, f) == (o))
_Static_assert(__BYTE_ORDER__ == __ORDER_LITTLE_ENDIAN__ &&
               RT_QUANT_NUM_KERNELS == sizeof(((CudaApi *)0)->quant_fn) / sizeof(CUfunction),
               "quantized kernel table size mismatch");
_Static_assert(RT_QUANT_PACK_W8 == 0 && RT_QUANT_PACK_W4 == 1 && RT_QUANT_W8_GEMV == 2 &&
               RT_QUANT_W4_GEMV == 3 && RT_QUANT_W8_GEMM == 4 && RT_QUANT_W4_GEMM == 5 &&
               RT_QUANT_W4_MMA == 6 && RT_QUANT_W8_MMA == 7 && RT_QMMA_w8_wide == 0 &&
               RT_QMMA_w8_mid == 1 && RT_QMMA_w8_m32 == 2 && RT_QMMA_w8_skinny == 3 &&
               RT_QMMA_w4_wide == 4 && RT_QMMA_w4_mid == 5 && RT_QMMA_w4_skinny == 6 &&
               RT_QMMV_w8_t1 == 7 && RT_QMMV_w8_t2 == 8 && RT_QMMV_w4_t1 == 9 &&
               RT_QMMV_w4_t2 == 10 && RT_QMMA_COUNT == 11, "quant kernel enum ABI");
_Static_assert(DT_F32 == 0 && DT_I32 == 2 && DT_U32 == 3 && DT_F16 == 7 && DT_BF16 == 8 &&
               DT_U8 == 9 && sizeof(RtQuantSlotDesc) == 32 && RQ_O(RtQuantSlotDesc, dev_ptr, 0) &&
               RQ_O(RtQuantSlotDesc, numel, 8) && RQ_O(RtQuantSlotDesc, dtype, 16) &&
               RQ_O(RtQuantSlotDesc, flags, 24) && sizeof(RtQuantReq) == 64 &&
               RQ_O(RtQuantReq, op, 0) && RQ_O(RtQuantReq, parse_ok, 8) &&
               RQ_O(RtQuantReq, m, 16) && RQ_O(RtQuantReq, n, 24) && RQ_O(RtQuantReq, k, 32) &&
               RQ_O(RtQuantReq, group, 40) && RQ_O(RtQuantReq, sym, 48) && RQ_O(RtQuantReq, pad, 56) &&
               sizeof(RtQuantPlan) == 160 && RQ_O(RtQuantPlan, launch_kind, 0) &&
               RQ_O(RtQuantPlan, fn_idx, 8) && RQ_O(RtQuantPlan, f16, 16) &&
               RQ_O(RtQuantPlan, gx, 24) && RQ_O(RtQuantPlan, gy, 32) &&
               RQ_O(RtQuantPlan, bx, 40) && RQ_O(RtQuantPlan, smem, 48) &&
               RQ_O(RtQuantPlan, args, 56), "quant leaf ABI");
#undef RQ_O

extern int64_t qs_as_quant_classify_verb(const uint8_t *verb_base, int64_t verb_len);
extern int64_t qs_as_quant_plan(const uint8_t *req_base, int64_t req_len,
                                const uint8_t *slots_base, int64_t slots_len,
                                uint8_t *out_base, int64_t out_len);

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

static void rt_quant_fill_slot(RtState *st, const char *tok, bool opt, RtQuantSlotDesc *dst, RtSlot **out_s) {
    uint64_t id = 0;
    *out_s = NULL;
    if (!rt_parse_u64(tok, &id)) { *dst = (RtQuantSlotDesc){ 0, 0, -1, opt ? 4 : 0 }; return; }
    if (opt && id == 0) { *dst = (RtQuantSlotDesc){ 0, 0, -1, 0 }; return; }
    RtSlot *s = rt_lookup_live(st, id, false, true);
    if (!s) { *dst = (RtQuantSlotDesc){ 0, 0, -1, opt ? 4 : 0 }; return; }
    *out_s = s;
    *dst = (RtQuantSlotDesc){ (uint64_t)s->dev_ptr, (int64_t)s->numel, (int64_t)s->dtype,
                              1 | (s->is_cuda ? 2 : 0) };
}

static int rt_quant_exec(RtState *st, RtQuantOp op, char **arg, int count,
                         char *errcode, char *errbuf, size_t errsz) {
    bool is_pack = op == RT_QUANT_PACK_W8 || op == RT_QUANT_PACK_W4;
    bool w4 = (op == RT_QUANT_PACK_W4 || op == RT_QUANT_W4_GEMV || op == RT_QUANT_W4_GEMM);
    int need_cnt = is_pack ? (w4 ? 8 : 5) : (w4 ? 11 : 9);
    RtQuantReq req = { .op = (int64_t)op, .parse_ok = 0 };
    RtQuantSlotDesc slots[7];
    RtSlot *raw[7] = { NULL };
    memset(slots, 0, sizeof(slots));
    if (count == need_cnt) {
        if (is_pack) {
            int d = w4 ? 4 : 3;
            req.parse_ok = rt_parse_u64(arg[d], &req.n) && rt_parse_u64(arg[d + 1], &req.k) &&
                           (!w4 || (rt_parse_u64(arg[6], &req.group) && rt_parse_u64(arg[7], &req.sym)));
            for (int i = 0; i < (w4 ? 4 : 3); ++i) rt_quant_fill_slot(st, arg[i], false, &slots[i], &raw[i]);
        } else {
            int oa = w4 ? 4 : 3, ep = w4 ? 9 : 7;
            req.parse_ok = rt_parse_u64(arg[oa + 1], &req.m) && rt_parse_u64(arg[oa + 2], &req.n) &&
                           rt_parse_u64(arg[oa + 3], &req.k) && (!w4 || rt_parse_u64(arg[8], &req.group));
            for (int i = 0; i < (w4 ? 4 : 3); ++i) rt_quant_fill_slot(st, arg[i], false, &slots[i], &raw[i]);
            rt_quant_fill_slot(st, arg[oa], false, &slots[4], &raw[4]);
            rt_quant_fill_slot(st, arg[ep], true, &slots[5], &raw[5]);
            rt_quant_fill_slot(st, arg[ep + 1], true, &slots[6], &raw[6]);
        }
    }
    RtQuantPlan pl = { 0 };
    int64_t rc = qs_as_quant_plan((const uint8_t *)&req, (int64_t)sizeof(req),
                                  (const uint8_t *)slots, (int64_t)sizeof(slots),
                                  (uint8_t *)&pl, (int64_t)sizeof(pl));
    if (rc < 0) {
        strcpy(errcode, "ERR_INVALID_ARG");
        if (rc == -3) {
            snprintf(errbuf, errsz, "%s grid exceeds CUDA grid limits", rt_quant_ops[op].verb);
        } else if (rc == -2) {
            snprintf(errbuf, errsz, "%s %s", rt_quant_ops[op].verb,
                     is_pack ? "needs distinct CUDA slots with matching dtype and element counts"
                             : "needs CUDA slots with matching dtype, element counts, "
                               "and no output alias except residual");
        } else if (is_pack) {
            snprintf(errbuf, errsz, "%s expects W packed scale %s", rt_quant_ops[op].verb,
                     w4 ? "zero N K group(32|64|128) symmetric(0|1), with K divisible by eight" : "N K");
        } else {
            snprintf(errbuf, errsz, "%s expects X packed scale %s", rt_quant_ops[op].verb,
                     w4 ? "zero Y M N K group bias residual" : "Y M N K bias residual");
        }
        return -1;
    }
    uint64_t ep = st->comp_epoch ? st->comp_epoch : 1;
    for (int i = 0; i < 7; ++i) if (raw[i]) raw[i]->last_use_epoch = ep;
    if (!rt_quant_load(st, errcode, errbuf, errsz)) return -1;
    void *params[13];
    for (int i = 0; i < 13; ++i) params[i] = &pl.args[i];
    CUfunction fn = NULL;
    CUresult result = CUDA_SUCCESS;
    if (pl.launch_kind == 1) {
        if (pl.fn_idx < 0 || pl.fn_idx >= RT_QMMA_COUNT) {
            strcpy(errcode, "ERR_INVALID_ARG");
            snprintf(errbuf, errsz, "%s invalid tensor-core kernel", rt_quant_ops[op].verb);
            return -1;
        }
        result = st->cu.cuModuleGetFunction(&fn, st->cu.quant_mod, rt_qmma_specs[pl.fn_idx].entry[pl.f16 ? 1 : 0]);
    } else {
        if (pl.fn_idx < 0 || pl.fn_idx >= RT_QUANT_NUM_KERNELS) {
            strcpy(errcode, "ERR_INVALID_ARG");
            snprintf(errbuf, errsz, "%s invalid kernel", rt_quant_ops[op].verb);
            return -1;
        }
        fn = st->cu.quant_fn[pl.fn_idx];
    }
    if (result == CUDA_SUCCESS) {
        result = st->cu.cuLaunchKernel(fn, (uint32_t)pl.gx, (uint32_t)pl.gy, 1u, (uint32_t)pl.bx, 1u, 1u,
                                       (uint32_t)pl.smem, st->cu.stream, params, NULL);
    }
    if (result != CUDA_SUCCESS) {
        strcpy(errcode, "ERR_CUDA");
        snprintf(errbuf, errsz, "%s %slaunch failed: %d", rt_quant_ops[op].verb,
                 pl.launch_kind == 1 ? "tensor-core " : "", result);
        return -1;
    }
    st->cuda_launches++;
    return 1;
}

/* Returns 0 for an unrelated verb, 1 on success, and -1 on an RPC error. */
static int rt_cuda_quant_try_dispatch(RtState *st, const char *verb, char **toks, int ntoks,
                                      char *errcode, char *errbuf, size_t errsz) {
    int64_t vid = qs_as_quant_classify_verb((const uint8_t *)verb, (int64_t)strlen(verb));
    if (vid < 0) return 0;
    if (!st->is_cuda || !st->cu.loaded || st->cu.is_mock) {
        strcpy(errcode, "ERR_UNSUPPORTED");
        snprintf(errbuf, errsz, "%s requires a CUDA device with sm_80 or later", verb);
        return -1;
    }
    if (vid == 6) {
        if (ntoks != 3) {
            strcpy(errcode, "ERR_PARSE");
            snprintf(errbuf, errsz, "QUANT_WARMUP takes no args");
            return -1;
        }
        return rt_quant_load(st, errcode, errbuf, errsz) ? 1 : -1;
    }
    return rt_quant_exec(st, (RtQuantOp)vid, toks + 3, ntoks - 3, errcode, errbuf, errsz);
}

#endif /* ALIEN_ML_RT_CUDA_QUANT_H */
