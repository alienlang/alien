#ifndef ALIEN_ML_RT_CUDA_SPARSE24_H
#define ALIEN_ML_RT_CUDA_SPARSE24_H

/* -------------------------------------------------------------------------
 * Hardware 2:4 Structured Sparse Tensor Core Engine (Ampere sm_80 / Hopper sm_90)
 *
 * Uses native PTX `mma.sp.sync.aligned.m16n8k32.row.col.f32.{bf16,f16}.{bf16,f16}.f32`
 * to unlock 2x sparse tensor core throughput with 0-byte stack frames and 0 register spills.
 *
 * All kernels are stream-ordered and CUDA-Graph capturable.
 * Wire verbs (all handles are runtime slot handles):
 *
 *   SP24_PRUNE_COMPRESS w_in w_comp w_meta N K
 *       Prunes dense BF16/FP16 weight matrix w_in [N, K] (K >= 32, K % 32 == 0) to 2:4 structured
 *       sparsity by top-2 magnitude per 4-element group along K, packing surviving values into
 *       w_comp [N, K/2] (same dtype) and Ampere warp-layout metadata into w_meta [N_pad/2, K/16]
 *       (u32, where N_pad = round_up(N, 16)).
 *
 *   SP24_DECOMPRESS w_comp w_meta w_out N K
 *       Bit-exact decompression: w_out [N, K] == prune_2_4(w_in) with max_abs_err == 0.0.
 *
 *   SP24_GEMM_BF16 x w_comp w_meta y M N K
 *   SP24_GEMM_FP16 x w_comp w_meta y M N K
 *       Computes y [M, N] = x [M, K] @ decompress(w_comp, w_meta)^T via hardware mma.sp
 *       (operand A = w_comp [N, K/2], operand B = x [M, K], f32 accumulation, bf16/fp16 output).
 *
 * Pure-Alien PTX overlay (rt_cuda_sparse24_ptx.h) is emitted at build time by
 * ext/ml/kernels/emit_ml_ptx.aln from ext/ml/kernels/emit_sparse24*.aln
 * (PTX 7.1, sm_80+; 0 .local, 0 spills, 0 bytes stack frame on sm_80/sm_89/sm_90a/sm_100a/sm_103a).
 * ------------------------------------------------------------------------- */

#include "rt_common.h"

#ifdef ALIEN_ML_HAVE_GENERATED_PTX
#include "rt_cuda_sparse24_ptx.h"
#endif

typedef CUresult (*RtSp24SetAttrFn)(CUfunction, int, int);

typedef struct {
    CUmodule mod;
    CUfunction prune_comp[2];  /* 0=bf16, 1=fp16 */
    CUfunction decomp[2];      /* 0=bf16, 1=fp16 */
    CUfunction gemm128[2];     /* 0=bf16, 1=fp16 (128x128x64, 76800 B SMEM) */
    CUfunction gemm64[2];      /* 0=bf16, 1=fp16 (128x64x64,  52224 B SMEM) */
    CUfunction gemm_gen[2];    /* 0=bf16, 1=fp16 (64x64x64,   38400 B SMEM) */
    CUfunction gemm_sk[2];     /* 0=bf16, 1=fp16 (64x64x64 split-K, 38400 B SMEM) */
    CUfunction sk_fin[2];      /* 0=bf16, 1=fp16 (f32 -> bf16/fp16 + self-zero) */
    CUdeviceptr sk_buf;        /* 16 MiB pre-zeroed L2-resident f32 split-K accumulator */
    size_t sk_elems;
    int cc_major;
    int sm_count;
    int max_optin_smem;
} RtSp24Ctx;

#define RT_SP24_MAX_DIM    (1 << 24)
#define RT_SP24_SMEM_128   76800
#define RT_SP24_SMEM_64    52224
#define RT_SP24_SMEM_GEN   38400
#define RT_SP24_SK_ELEMS   (4u * 1024u * 1024u) /* 16 MiB f32 */

static bool rt_sp24_fail(char *errcode, const char *code, char *errbuf, size_t errsz, const char *msg) {
    if (errcode) snprintf(errcode, 64, "%s", code);
    if (errbuf && errsz > 0) snprintf(errbuf, errsz, "%s", msg);
    return false;
}

#ifdef ALIEN_ML_HAVE_GENERATED_PTX
static void rt_cuda_sp24_teardown(void *vst) {
    RtState *st = (RtState *)vst;
    if (!st || !st->cu.sparse24) return;
    RtSp24Ctx *cx = (RtSp24Ctx *)st->cu.sparse24;
    bool cap_blocked = st->cu.is_capturing || st->cu.capture_stuck;
    bool cu_ok = st->cu.loaded && !st->poisoned && !cap_blocked;
    if (cu_ok && cx->sk_buf && st->cu.cuMemFree_v2) (void)st->cu.cuMemFree_v2(cx->sk_buf);
    if (cx->mod) {
        if (cu_ok && st->cu.cuModuleUnload) (void)st->cu.cuModuleUnload(cx->mod);
        else if (cap_blocked) (void)rt_cublas_defer_stuck_handle((void *)cx->mod);
    }
    free(cx);
    st->cu.sparse24 = NULL;
    st->cu.sparse24_teardown = NULL;
}
#endif

static RtSp24Ctx *rt_cuda_ensure_sp24(RtState *st, char *errcode, char *errbuf, size_t errsz) {
    if (!st || !st->is_cuda || !st->cu.loaded) {
        rt_sp24_fail(errcode, "ERR_CUDA", errbuf, errsz, "SP24 ops require an active CUDA session");
        return NULL;
    }
    if (st->cu.sparse24) return (RtSp24Ctx *)st->cu.sparse24;
    if (st->cu.is_capturing) {
        rt_sp24_fail(errcode, "ERR_INVALID_ARG", errbuf, errsz,
                     "SP24 module must be warmed up once before CUDA Graph capture");
        return NULL;
    }
#ifndef ALIEN_ML_HAVE_GENERATED_PTX
    rt_sp24_fail(errcode, "ERR_NO_CUDA", errbuf, errsz,
                 "sparse24 built without generated PTX overlay");
    return NULL;
#else
    int cc_major = 0;
    if (st->cu.cuDeviceGetAttribute &&
        st->cu.cuDeviceGetAttribute(&cc_major, 75 /* COMPUTE_CAPABILITY_MAJOR */, st->cu.dev) == CUDA_SUCCESS &&
        cc_major < 8) {
        rt_sp24_fail(errcode, "ERR_CUDA", errbuf, errsz,
                     "SP24 hardware mma.sp requires Ampere sm_80 or newer GPU");
        return NULL;
    }
    RtSp24Ctx *cx = (RtSp24Ctx *)calloc(1, sizeof(RtSp24Ctx));
    if (!cx) {
        rt_sp24_fail(errcode, "ERR_OOM", errbuf, errsz, "failed to allocate RtSp24Ctx");
        return NULL;
    }
    cx->cc_major = cc_major;
    cx->sm_count = 108;
    cx->max_optin_smem = 49152;
    if (st->cu.cuDeviceGetAttribute) {
        int optin = 0, sms = 0;
        /* 97 == CU_DEVICE_ATTRIBUTE_MAX_SHARED_MEMORY_PER_BLOCK_OPTIN, 16 == MULTIPROCESSOR_COUNT */
        if (st->cu.cuDeviceGetAttribute(&optin, 97, st->cu.dev) == CUDA_SUCCESS && optin > 0)
            cx->max_optin_smem = optin;
        if (st->cu.cuDeviceGetAttribute(&sms, 16, st->cu.dev) == CUDA_SUCCESS && sms > 0)
            cx->sm_count = sms;
    }
    if (st->cu.cuModuleLoadDataEx(&cx->mod, RT_SP24_PTX, 0, NULL, NULL) != CUDA_SUCCESS) {
        free(cx);
        rt_sp24_fail(errcode, "ERR_CUDA", errbuf, errsz, "failed to load RT_SP24_PTX module");
        return NULL;
    }
    static const char *const names[14] = {
        "sp24_prune_compress_bf16", "sp24_prune_compress_fp16",
        "sp24_decompress_bf16",     "sp24_decompress_fp16",
        "sp24_gemm_bf16_128x128",   "sp24_gemm_fp16_128x128",
        "sp24_gemm_bf16_128x64",    "sp24_gemm_fp16_128x64",
        "sp24_gemm_bf16_64x64_gen", "sp24_gemm_fp16_64x64_gen",
        "sp24_gemm_bf16_128x64_sk", "sp24_gemm_fp16_128x64_sk",
        "sp24_sk_reduce_bf16",      "sp24_sk_reduce_fp16"
    };
    CUfunction *dsts[14] = {
        &cx->prune_comp[0], &cx->prune_comp[1],
        &cx->decomp[0],     &cx->decomp[1],
        &cx->gemm128[0],    &cx->gemm128[1],
        &cx->gemm64[0],     &cx->gemm64[1],
        &cx->gemm_gen[0],   &cx->gemm_gen[1],
        &cx->gemm_sk[0],    &cx->gemm_sk[1],
        &cx->sk_fin[0],     &cx->sk_fin[1]
    };
    for (int i = 0; i < 14; ++i) {
        if (st->cu.cuModuleGetFunction(dsts[i], cx->mod, names[i]) != CUDA_SUCCESS) {
            st->cu.cuModuleUnload(cx->mod);
            free(cx);
            rt_sp24_fail(errcode, "ERR_CUDA", errbuf, errsz, "missing function in RT_SP24_PTX");
            return NULL;
        }
    }
    void *sym = st->cu.dl_handle ? dlsym(st->cu.dl_handle, "cuFuncSetAttribute") : NULL;
    if (sym) {
        RtSp24SetAttrFn set_attr = (RtSp24SetAttrFn)(uintptr_t)sym;
        /* 8 == CU_FUNC_ATTRIBUTE_MAX_DYNAMIC_SHARED_SIZE_BYTES */
        for (int dt = 0; dt < 2; ++dt) {
            if (cx->max_optin_smem >= RT_SP24_SMEM_128)
                (void)set_attr(cx->gemm128[dt], 8, RT_SP24_SMEM_128);
            if (cx->max_optin_smem >= RT_SP24_SMEM_64) {
                (void)set_attr(cx->gemm64[dt], 8, RT_SP24_SMEM_64);
                (void)set_attr(cx->gemm_sk[dt], 8, RT_SP24_SMEM_64);
            }
        }
    }
    /* Pre-allocate 16 MiB L2-resident f32 split-K scratch buffer (overwritten per slice; graph-safe). */
    if (st->cu.cuMemAlloc_v2 && st->cu.cuMemAlloc_v2(&cx->sk_buf, (size_t)RT_SP24_SK_ELEMS * 4u) == CUDA_SUCCESS) {
        cx->sk_elems = (size_t)RT_SP24_SK_ELEMS;
    }
    st->cu.sparse24 = cx;
    st->cu.sparse24_teardown = rt_cuda_sp24_teardown;
    return cx;
#endif
}

static void rt_cuda_sp24_prepare_capture(RtState *st) {
    if (!st || !st->is_cuda || !st->cu.loaded || st->cu.is_mock || st->cu.is_capturing) return;
    char ec[64] = {0}, eb[128] = {0};
    (void)rt_cuda_ensure_sp24(st, ec, eb, sizeof(eb));
}

static bool rt_sp24_slot_has_bytes(const RtSlot *s, size_t need_bytes) {
    return s && s->in_use && s->is_cuda && s->dev_ptr != 0 && s->nbytes >= need_bytes;
}

static bool rt_sp24_aligned16(const RtSlot *s) {
    return s && ((s->dev_ptr & 15u) == 0);
}

static bool rt_sp24_slots_overlap(const RtSlot *a, const RtSlot *b) {
    if (!a || !b || a->dev_ptr == 0 || b->dev_ptr == 0) return false;
    uint64_t a0 = (uint64_t)a->dev_ptr;
    uint64_t a1 = a0 + (uint64_t)a->nbytes;
    uint64_t b0 = (uint64_t)b->dev_ptr;
    uint64_t b1 = b0 + (uint64_t)b->nbytes;
    return (a0 < b1) && (b0 < a1);
}

static bool rt_sp24_mul_bytes(uint64_t a, uint64_t b, uint64_t elem_sz, size_t *out_bytes) {
    uint64_t elems = 0;
    uint64_t bytes = 0;
    if (__builtin_mul_overflow(a, b, &elems)) return false;
    if (__builtin_mul_overflow(elems, elem_sz, &bytes)) return false;
    if (bytes > (uint64_t)SIZE_MAX) return false;
    *out_bytes = (size_t)bytes;
    return true;
}

static bool rt_sp24_dtype_idx(int dtype, int *out_dt) {
    if (dtype == DT_BF16) { *out_dt = 0; return true; }
    if (dtype == DT_F16)  { *out_dt = 1; return true; }
    return false;
}

static bool rt_sp24_prune_compress(RtState *st, RtSlot *w_in, RtSlot *w_comp, RtSlot *w_meta,
                                   int32_t N, int32_t K, char *errcode, char *errbuf, size_t errsz) {
    RtSp24Ctx *cx = rt_cuda_ensure_sp24(st, errcode, errbuf, errsz);
    if (!cx) return false;
    int dt = 0;
    if (!w_in || !w_comp || !w_meta || !rt_sp24_dtype_idx(w_in->dtype, &dt) ||
        w_comp->dtype != w_in->dtype || w_meta->dtype != DT_U32)
        return rt_sp24_fail(errcode, "ERR_INVALID_ARG", errbuf, errsz,
                            "SP24_PRUNE_COMPRESS needs bf16/f16 w_in, matching w_comp, and u32 w_meta");
    if (N < 1 || N > RT_SP24_MAX_DIM || K < 32 || K > RT_SP24_MAX_DIM || (K & 31) != 0)
        return rt_sp24_fail(errcode, "ERR_INVALID_ARG", errbuf, errsz,
                            "SP24_PRUNE_COMPRESS needs 1 <= N <= 2^24, 32 <= K <= 2^24, K % 32 == 0");
    uint64_t npad2 = ((uint64_t)(N + 15) >> 4) << 3;
    size_t b_in = 0, b_comp = 0, b_meta = 0;
    if (!rt_sp24_mul_bytes((uint64_t)N, (uint64_t)K, 2u, &b_in) ||
        !rt_sp24_mul_bytes((uint64_t)N, (uint64_t)(K >> 1), 2u, &b_comp) ||
        !rt_sp24_mul_bytes(npad2, (uint64_t)(K >> 4), 4u, &b_meta))
        return rt_sp24_fail(errcode, "ERR_INVALID_ARG", errbuf, errsz, "SP24_PRUNE_COMPRESS size overflow");
    if (!rt_sp24_slot_has_bytes(w_in, b_in) || !rt_sp24_slot_has_bytes(w_comp, b_comp) ||
        !rt_sp24_slot_has_bytes(w_meta, b_meta))
        return rt_sp24_fail(errcode, "ERR_INVALID_ARG", errbuf, errsz, "SP24_PRUNE_COMPRESS slot too small");
    if (!rt_sp24_aligned16(w_in) || !rt_sp24_aligned16(w_comp) || !rt_sp24_aligned16(w_meta))
        return rt_sp24_fail(errcode, "ERR_INVALID_ARG", errbuf, errsz, "SP24_PRUNE_COMPRESS needs 16B alignment");
    if (rt_sp24_slots_overlap(w_comp, w_in) || rt_sp24_slots_overlap(w_meta, w_in) ||
        rt_sp24_slots_overlap(w_comp, w_meta))
        return rt_sp24_fail(errcode, "ERR_INVALID_ARG", errbuf, errsz, "SP24_PRUNE_COMPRESS slots must not alias");

    uint64_t total_words = npad2 * (uint64_t)(K >> 4);
    uint64_t gx64 = (total_words + 255u) >> 8;
    if (gx64 == 0 || gx64 > 2147483647ULL)
        return rt_sp24_fail(errcode, "ERR_INVALID_ARG", errbuf, errsz, "SP24_PRUNE_COMPRESS grid overflow");
    CUdeviceptr p0 = w_in->dev_ptr, p1 = w_comp->dev_ptr, p2 = w_meta->dev_ptr;
    void *params[5] = { &p0, &p1, &p2, &N, &K };
    if (st->cu.cuLaunchKernel(cx->prune_comp[dt], (unsigned)gx64, 1u, 1u, 256u, 1u, 1u, 0u,
                              st->cu.stream, params, NULL) != CUDA_SUCCESS)
        return rt_sp24_fail(errcode, "ERR_CUDA", errbuf, errsz, "SP24_PRUNE_COMPRESS launch failed");
    st->cuda_launches++;
    return true;
}

static bool rt_sp24_decompress(RtState *st, RtSlot *w_comp, RtSlot *w_meta, RtSlot *w_out,
                               int32_t N, int32_t K, char *errcode, char *errbuf, size_t errsz) {
    RtSp24Ctx *cx = rt_cuda_ensure_sp24(st, errcode, errbuf, errsz);
    if (!cx) return false;
    int dt = 0;
    if (!w_comp || !w_meta || !w_out || !rt_sp24_dtype_idx(w_comp->dtype, &dt) ||
        w_out->dtype != w_comp->dtype || w_meta->dtype != DT_U32)
        return rt_sp24_fail(errcode, "ERR_INVALID_ARG", errbuf, errsz,
                            "SP24_DECOMPRESS needs bf16/f16 w_comp, u32 w_meta, and matching w_out");
    if (N < 1 || N > RT_SP24_MAX_DIM || K < 32 || K > RT_SP24_MAX_DIM || (K & 31) != 0)
        return rt_sp24_fail(errcode, "ERR_INVALID_ARG", errbuf, errsz,
                            "SP24_DECOMPRESS needs 1 <= N <= 2^24, 32 <= K <= 2^24, K % 32 == 0");
    uint64_t npad2 = ((uint64_t)(N + 15) >> 4) << 3;
    size_t b_comp = 0, b_meta = 0, b_out = 0;
    if (!rt_sp24_mul_bytes((uint64_t)N, (uint64_t)(K >> 1), 2u, &b_comp) ||
        !rt_sp24_mul_bytes(npad2, (uint64_t)(K >> 4), 4u, &b_meta) ||
        !rt_sp24_mul_bytes((uint64_t)N, (uint64_t)K, 2u, &b_out))
        return rt_sp24_fail(errcode, "ERR_INVALID_ARG", errbuf, errsz, "SP24_DECOMPRESS size overflow");
    if (!rt_sp24_slot_has_bytes(w_comp, b_comp) || !rt_sp24_slot_has_bytes(w_meta, b_meta) ||
        !rt_sp24_slot_has_bytes(w_out, b_out))
        return rt_sp24_fail(errcode, "ERR_INVALID_ARG", errbuf, errsz, "SP24_DECOMPRESS slot too small");
    if (!rt_sp24_aligned16(w_comp) || !rt_sp24_aligned16(w_meta) || !rt_sp24_aligned16(w_out))
        return rt_sp24_fail(errcode, "ERR_INVALID_ARG", errbuf, errsz, "SP24_DECOMPRESS needs 16B alignment");
    if (rt_sp24_slots_overlap(w_out, w_comp) || rt_sp24_slots_overlap(w_out, w_meta))
        return rt_sp24_fail(errcode, "ERR_INVALID_ARG", errbuf, errsz, "SP24_DECOMPRESS output must not alias inputs");

    uint64_t total_words = npad2 * (uint64_t)(K >> 4);
    uint64_t gx64 = (total_words + 255u) >> 8;
    if (gx64 == 0 || gx64 > 2147483647ULL)
        return rt_sp24_fail(errcode, "ERR_INVALID_ARG", errbuf, errsz, "SP24_DECOMPRESS grid overflow");
    CUdeviceptr p0 = w_comp->dev_ptr, p1 = w_meta->dev_ptr, p2 = w_out->dev_ptr;
    void *params[5] = { &p0, &p1, &p2, &N, &K };
    if (st->cu.cuLaunchKernel(cx->decomp[dt], (unsigned)gx64, 1u, 1u, 256u, 1u, 1u, 0u,
                              st->cu.stream, params, NULL) != CUDA_SUCCESS)
        return rt_sp24_fail(errcode, "ERR_CUDA", errbuf, errsz, "SP24_DECOMPRESS launch failed");
    st->cuda_launches++;
    return true;
}

static bool rt_sp24_gemm(RtState *st, RtDtype expected_dtype, RtSlot *x, RtSlot *w_comp, RtSlot *w_meta, RtSlot *y,
                         int32_t M, int32_t N, int32_t K, char *errcode, char *errbuf, size_t errsz) {
    RtSp24Ctx *cx = rt_cuda_ensure_sp24(st, errcode, errbuf, errsz);
    if (!cx) return false;
    int dt = (expected_dtype == DT_F16) ? 1 : 0;
    if (!x || !w_comp || !w_meta || !y ||
        x->dtype != expected_dtype || w_comp->dtype != expected_dtype ||
        y->dtype != expected_dtype || w_meta->dtype != DT_U32)
        return rt_sp24_fail(errcode, "ERR_INVALID_ARG", errbuf, errsz,
                            "SP24_GEMM dtype mismatch (x, w_comp, y must match verb dtype; w_meta must be u32)");
    if (M < 1 || M > RT_SP24_MAX_DIM || N < 1 || N > RT_SP24_MAX_DIM ||
        K < 32 || K > RT_SP24_MAX_DIM || (K & 31) != 0)
        return rt_sp24_fail(errcode, "ERR_INVALID_ARG", errbuf, errsz,
                            "SP24_GEMM needs 1 <= M,N <= 2^24, 32 <= K <= 2^24, K % 32 == 0");
    uint64_t npad2 = ((uint64_t)(N + 15) >> 4) << 3;
    size_t b_x = 0, b_wc = 0, b_wm = 0, b_y = 0;
    if (!rt_sp24_mul_bytes((uint64_t)M, (uint64_t)K, 2u, &b_x) ||
        !rt_sp24_mul_bytes((uint64_t)N, (uint64_t)(K >> 1), 2u, &b_wc) ||
        !rt_sp24_mul_bytes(npad2, (uint64_t)(K >> 4), 4u, &b_wm) ||
        !rt_sp24_mul_bytes((uint64_t)M, (uint64_t)N, 2u, &b_y))
        return rt_sp24_fail(errcode, "ERR_INVALID_ARG", errbuf, errsz, "SP24_GEMM size overflow");
    if (!rt_sp24_slot_has_bytes(x, b_x) || !rt_sp24_slot_has_bytes(w_comp, b_wc) ||
        !rt_sp24_slot_has_bytes(w_meta, b_wm) || !rt_sp24_slot_has_bytes(y, b_y))
        return rt_sp24_fail(errcode, "ERR_INVALID_ARG", errbuf, errsz, "SP24_GEMM slot too small");
    if (!rt_sp24_aligned16(x) || !rt_sp24_aligned16(w_comp) || !rt_sp24_aligned16(w_meta) || !rt_sp24_aligned16(y))
        return rt_sp24_fail(errcode, "ERR_INVALID_ARG", errbuf, errsz, "SP24_GEMM requires 16B-aligned slots");
    if (rt_sp24_slots_overlap(y, x) || rt_sp24_slots_overlap(y, w_comp) || rt_sp24_slots_overlap(y, w_meta))
        return rt_sp24_fail(errcode, "ERR_INVALID_ARG", errbuf, errsz, "SP24_GEMM output y must not alias inputs");

    CUdeviceptr p0 = x->dev_ptr, p1 = w_comp->dev_ptr, p2 = w_meta->dev_ptr, p3 = y->dev_ptr;
    void *params[7] = { &p0, &p1, &p2, &p3, &M, &N, &K };

    /* Deterministic Split-K fast path for small-M batched decode (M <= 128, saturates all SMs & HBM2e). */
    uint64_t out_elems = (uint64_t)M * (uint64_t)N;
    if (M <= 128 && (N & 127) == 0 && (K & 63) == 0 && K >= 1024 &&
        cx->sk_buf != 0 && cx->max_optin_smem >= RT_SP24_SMEM_64 && out_elems > 0) {
        unsigned gx_sk = (unsigned)(N >> 7);
        unsigned gy_sk = (unsigned)((M + 63) >> 6);
        unsigned base_ctas = gx_sk * gy_sk;
        unsigned target_ctas = (unsigned)(cx->sm_count * 3);
        unsigned max_sk_k = (unsigned)(K >> 8); /* >= 4 K-stages (256 cols) per split */
        unsigned max_sk_buf = (unsigned)((uint64_t)cx->sk_elems / out_elems);
        unsigned max_sk = max_sk_k < max_sk_buf ? max_sk_k : max_sk_buf;
        if (max_sk > 16u) max_sk = 16u;
        unsigned sk = (base_ctas > 0u) ? ((target_ctas + base_ctas - 1u) / base_ctas) : 1u;
        if (sk > max_sk) sk = max_sk;
        if (sk >= 2u) {
            CUdeviceptr psk = cx->sk_buf;
            void *sk_params[7] = { &p0, &p1, &p2, &psk, &M, &N, &K };
            if (st->cu.cuLaunchKernel(cx->gemm_sk[dt], gx_sk, gy_sk, sk, 128u, 1u, 1u, RT_SP24_SMEM_64,
                                      st->cu.stream, sk_params, NULL) != CUDA_SUCCESS)
                return rt_sp24_fail(errcode, "ERR_CUDA", errbuf, errsz, "SP24_GEMM split-K launch failed");
            st->cuda_launches++;
            int32_t numel_i32 = (int32_t)out_elems;
            int32_t sk_i32 = (int32_t)sk;
            void *red_params[4] = { &psk, &p3, &numel_i32, &sk_i32 };
            unsigned fgx = (unsigned)((((out_elems + 3u) >> 2) + 255u) >> 8);
            if (fgx == 0u) fgx = 1u;
            if (st->cu.cuLaunchKernel(cx->sk_fin[dt], fgx, 1u, 1u, 256u, 1u, 1u, 0u,
                                      st->cu.stream, red_params, NULL) != CUDA_SUCCESS)
                return rt_sp24_fail(errcode, "ERR_CUDA", errbuf, errsz, "SP24_GEMM split-K reduce failed");
            st->cuda_launches++;
            return true;
        }
    }

    CUfunction fn = cx->gemm_gen[dt];
    unsigned gx = (unsigned)((N + 63) >> 6);
    unsigned gy = (unsigned)((M + 63) >> 6);
    unsigned smem = RT_SP24_SMEM_GEN;

    if ((K & 63) == 0 && (N & 127) == 0) {
        if ((M & 127) == 0 && M >= 1536 && cx->max_optin_smem >= RT_SP24_SMEM_128) {
            fn = cx->gemm128[dt];
            gx = (unsigned)(N >> 7);
            gy = (unsigned)(M >> 7);
            smem = RT_SP24_SMEM_128;
        } else if ((M & 63) == 0 && M >= 256 && cx->max_optin_smem >= RT_SP24_SMEM_64) {
            fn = cx->gemm64[dt];
            gx = (unsigned)(N >> 7);
            gy = (unsigned)(M >> 6);
            smem = RT_SP24_SMEM_64;
        }
    }

    if (gy == 0u || gy > 65535u || gx == 0u || gx > 0x7fffffffu)
        return rt_sp24_fail(errcode, "ERR_INVALID_ARG", errbuf, errsz, "SP24_GEMM grid dimension exceeds CUDA limit");
    if (st->cu.cuLaunchKernel(fn, gx, gy, 1u, 128u, 1u, 1u, smem, st->cu.stream, params, NULL) != CUDA_SUCCESS)
        return rt_sp24_fail(errcode, "ERR_CUDA", errbuf, errsz, "SP24_GEMM launch failed");
    st->cuda_launches++;
    return true;
}

static bool rt_sp24_parse_ints(char **toks, int first, int n, int32_t *out) {
    for (int i = 0; i < n; ++i) {
        int v = 0;
        if (!rt_parse_int(toks[first + i], &v)) return false;
        out[i] = (int32_t)v;
    }
    return true;
}

/* Returns 1 = handled OK, -1 = handled with error, 0 = not an SP24 verb. */
static int rt_cuda_sp24_try_dispatch(RtState *st, const char *verb, char **toks, int ntoks,
                                     char *payload, size_t payload_sz,
                                     char *errcode, char *errbuf, size_t errsz) {
    (void)payload_sz;
    if (strncmp(verb, "SP24_", 5) != 0) return 0;
    payload[0] = '\0';
    if (strcmp(verb, "SP24_PRUNE_COMPRESS") == 0) {
        int32_t iv[2];
        if (ntoks != 8 || !rt_sp24_parse_ints(toks, 6, 2, iv)) {
            rt_sp24_fail(errcode, "ERR_PARSE", errbuf, errsz,
                         "SP24_PRUNE_COMPRESS expects w_in w_comp w_meta N K");
            return -1;
        }
        return rt_sp24_prune_compress(st, rt_ext_slot(st, toks[3]), rt_ext_slot(st, toks[4]),
                                      rt_ext_slot(st, toks[5]), iv[0], iv[1], errcode, errbuf, errsz) ? 1 : -1;
    }
    if (strcmp(verb, "SP24_DECOMPRESS") == 0) {
        int32_t iv[2];
        if (ntoks != 8 || !rt_sp24_parse_ints(toks, 6, 2, iv)) {
            rt_sp24_fail(errcode, "ERR_PARSE", errbuf, errsz,
                         "SP24_DECOMPRESS expects w_comp w_meta w_out N K");
            return -1;
        }
        return rt_sp24_decompress(st, rt_ext_slot(st, toks[3]), rt_ext_slot(st, toks[4]),
                                  rt_ext_slot(st, toks[5]), iv[0], iv[1], errcode, errbuf, errsz) ? 1 : -1;
    }
    if (strcmp(verb, "SP24_GEMM_BF16") == 0 || strcmp(verb, "SP24_GEMM_FP16") == 0) {
        int32_t iv[3];
        if (ntoks != 10 || !rt_sp24_parse_ints(toks, 7, 3, iv)) {
            rt_sp24_fail(errcode, "ERR_PARSE", errbuf, errsz,
                         "SP24_GEMM_{BF16,FP16} expects x w_comp w_meta y M N K");
            return -1;
        }
        RtDtype expected_dt = (verb[10] == 'F') ? DT_F16 : DT_BF16;
        uint64_t cap_hs[4] = {0};
        for (int i = 0; i < 4; ++i) (void)rt_parse_u64(toks[3 + i], &cap_hs[i]);
        if (!rt_cuda_flash_capture_slots(st, cap_hs, 4, errcode, errbuf, errsz)) return -1;
        return rt_sp24_gemm(st, expected_dt, rt_ext_slot(st, toks[3]), rt_ext_slot(st, toks[4]),
                            rt_ext_slot(st, toks[5]), rt_ext_slot(st, toks[6]),
                            iv[0], iv[1], iv[2], errcode, errbuf, errsz) ? 1 : -1;
    }
    return 0;
}

#endif /* ALIEN_ML_RT_CUDA_SPARSE24_H */
