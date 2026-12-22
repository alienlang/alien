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

#if defined(ALIEN_ML_HAVE_GENERATED_PTX) && !defined(ALIEN_ML_HAVE_W4E_LEAVES)
#error                                                                                                                 \
    "rt_cuda_sparse24.h: ALIEN_ML_HAVE_GENERATED_PTX requires -DALIEN_ML_HAVE_W4E_LEAVES and W4E freestanding leaf objects"
#endif

#ifdef ALIEN_ML_HAVE_GENERATED_PTX
#include "rt_cuda_sparse24_ptx.h"
#endif

typedef CUresult (*RtSp24SetAttrFn)(CUfunction, int, int);

typedef struct {
    CUmodule mod;
    CUfunction prune_comp[2], decomp[2], gemm128[2], gemm64[2], gemm_gen[2], gemm_sk[2], sk_fin[2];
    CUdeviceptr sk_buf;
    size_t sk_elems;
    int cc_major, sm_count, max_optin_smem;
} RtSp24Ctx;

#define RT_SP24_MAX_DIM (1 << 24)
#define RT_SP24_SMEM_128 76800
#define RT_SP24_SMEM_64 52224
#define RT_SP24_SMEM_GEN 38400
#define RT_SP24_SK_ELEMS (4u * 1024u * 1024u)

/* 16 MiB f32 */
static bool rt_sp24_fail(char *errcode, const char *code, char *errbuf, size_t errsz, const char *msg) {
    if (errcode)
        snprintf(errcode, 64, "%s", code);
    if (errbuf && errsz > 0)
        snprintf(errbuf, errsz, "%s", msg);
    return false;
}

#ifdef ALIEN_ML_HAVE_GENERATED_PTX
static void rt_cuda_sp24_teardown(void *vst) {
    RtState *st = (RtState *)vst;
    if (!st || !st->cu.sparse24)
        return;
    RtSp24Ctx *cx = (RtSp24Ctx *)st->cu.sparse24;
    bool cap_blocked = st->cu.is_capturing || st->cu.capture_stuck;
    bool cu_ok = st->cu.loaded && !st->poisoned && !cap_blocked;
    if (cu_ok && cx->sk_buf && st->cu.cuMemFree_v2)
        (void)st->cu.cuMemFree_v2(cx->sk_buf);
    if (cx->mod) {
        if (cu_ok && st->cu.cuModuleUnload)
            (void)st->cu.cuModuleUnload(cx->mod);
        else if (cap_blocked)
            (void)rt_cublas_defer_stuck_handle((void *)cx->mod);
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
    if (st->cu.sparse24)
        return (RtSp24Ctx *)st->cu.sparse24;
    if (st->cu.is_capturing) {
        rt_sp24_fail(errcode, "ERR_INVALID_ARG", errbuf, errsz,
                     "SP24 module must be warmed up once before CUDA Graph capture");
        return NULL;
    }
#ifndef ALIEN_ML_HAVE_GENERATED_PTX
    rt_sp24_fail(errcode, "ERR_NO_CUDA", errbuf, errsz, "sparse24 built without generated PTX overlay");
    return NULL;
#else
    int cc_major = 0;
    if (st->cu.cuDeviceGetAttribute && st->cu.cuDeviceGetAttribute(&cc_major, 75, st->cu.dev) == CUDA_SUCCESS &&
        cc_major < 8) {
        rt_sp24_fail(errcode, "ERR_CUDA", errbuf, errsz, "SP24 hardware mma.sp requires Ampere sm_80+");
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
        "sp24_prune_compress_bf16", "sp24_prune_compress_fp16", "sp24_decompress_bf16",     "sp24_decompress_fp16",
        "sp24_gemm_bf16_128x128",   "sp24_gemm_fp16_128x128",   "sp24_gemm_bf16_128x64",    "sp24_gemm_fp16_128x64",
        "sp24_gemm_bf16_64x64_gen", "sp24_gemm_fp16_64x64_gen", "sp24_gemm_bf16_128x64_sk", "sp24_gemm_fp16_128x64_sk",
        "sp24_sk_reduce_bf16",      "sp24_sk_reduce_fp16"};
    CUfunction *dsts[14] = {&cx->prune_comp[0], &cx->prune_comp[1], &cx->decomp[0], &cx->decomp[1],   &cx->gemm128[0],
                            &cx->gemm128[1],    &cx->gemm64[0],     &cx->gemm64[1], &cx->gemm_gen[0], &cx->gemm_gen[1],
                            &cx->gemm_sk[0],    &cx->gemm_sk[1],    &cx->sk_fin[0], &cx->sk_fin[1]};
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
        for (int dt = 0; dt < 2; ++dt) {
            if (cx->max_optin_smem >= RT_SP24_SMEM_128)
                (void)set_attr(cx->gemm128[dt], 8, RT_SP24_SMEM_128);
            if (cx->max_optin_smem >= RT_SP24_SMEM_64) {
                (void)set_attr(cx->gemm64[dt], 8, RT_SP24_SMEM_64);
                (void)set_attr(cx->gemm_sk[dt], 8, RT_SP24_SMEM_64);
            }
        }
    }
    if (st->cu.cuMemAlloc_v2 && st->cu.cuMemAlloc_v2(&cx->sk_buf, (size_t)RT_SP24_SK_ELEMS * 4u) == CUDA_SUCCESS)
        cx->sk_elems = (size_t)RT_SP24_SK_ELEMS;
    st->cu.sparse24 = cx;
    st->cu.sparse24_teardown = rt_cuda_sp24_teardown;
    return cx;
#endif
}

static void rt_cuda_sp24_prepare_capture(RtState *st) {
    if (!st || !st->is_cuda || !st->cu.loaded || st->cu.is_mock || st->cu.is_capturing)
        return;
    char ec[64] = {0}, eb[128] = {0};
    (void)rt_cuda_ensure_sp24(st, ec, eb, sizeof(eb));
}

#ifdef ALIEN_ML_HAVE_W4E_LEAVES
typedef struct {
    uint64_t dev_ptr;
    int64_t numel;
    uint64_t nbytes, alloc_bytes;
    uint32_t dtype, flags;
} RtSp24W4eSlot;
typedef struct {
    int64_t op, flags, d[10];
} RtSp24W4eReq;
typedef struct {
    uint64_t v[8];
} RtSp24W4ePlan;

_Static_assert(sizeof(RtSp24W4eSlot) == 40u && offsetof(RtSp24W4eSlot, dtype) == 32u &&
                   offsetof(RtSp24W4eSlot, flags) == 36u,
               "Sp24 W4eCSlot ABI pin");
_Static_assert(sizeof(RtSp24W4eReq) == 96u && offsetof(RtSp24W4eReq, d) == 16u, "Sp24 CudaOpReq ABI pin");
_Static_assert(sizeof(RtSp24W4ePlan) == 64u, "Sp24 CudaOpPlan ABI pin");

extern int64_t w4e_as_sp24_plan_op(const uint8_t *req, int64_t rlen, const uint8_t *slots, int64_t slen, uint8_t *out,
                                   int64_t olen);

static void rt_sp24_pack_slot(RtSp24W4eSlot *o, const RtSlot *s) {
    memset(o, 0, sizeof(*o));
    if (!s)
        return;
    o->dev_ptr = (uint64_t)s->dev_ptr;
    o->numel = s->numel;
    o->nbytes = (uint64_t)s->nbytes;
    o->alloc_bytes = (uint64_t)s->alloc_bytes;
    o->dtype = (uint32_t)s->dtype;
    o->flags = 1u | (s->is_cuda ? 2u : 0u) | (s->in_use ? 32u : 0u);
}

static bool rt_sp24_plan(int64_t op, const RtSp24Ctx *cx, RtSlot *const *sl, int nsl, int32_t M, int32_t N, int32_t K,
                         RtDtype edt, RtSp24W4ePlan *po, char *errcode, char *errbuf, size_t errsz) {
    RtSp24W4eSlot ds[4];
    memset(ds, 0, sizeof(ds));
    for (int i = 0; i < nsl; ++i)
        rt_sp24_pack_slot(&ds[i], sl[i]);
    RtSp24W4eReq req = {op,
                        0,
                        {M, N, K, (int64_t)edt, cx->sm_count, cx->max_optin_smem, (int64_t)cx->sk_elems,
                         cx->sk_buf != 0 ? 1 : 0, 0, 0}};
    memset(po, 0, sizeof(*po));
    int64_t rc = w4e_as_sp24_plan_op((const uint8_t *)&req, (int64_t)sizeof(req), (const uint8_t *)ds,
                                     (int64_t)sizeof(ds), (uint8_t *)po, (int64_t)sizeof(*po));
    if (rc == 0)
        return true;
    static const char *const emsg[6] = {
        "SP24 dtype mismatch",         "SP24 invalid dims or size overflow", "SP24 slot too small",
        "SP24 requires 16B alignment", "SP24 output must not alias inputs",  "SP24 grid overflow"};
    int ei = (rc <= -1 && rc >= -6) ? (int)(-rc - 1) : 1;
    return rt_sp24_fail(errcode, "ERR_INVALID_ARG", errbuf, errsz, emsg[ei]);
}

static bool rt_sp24_codec_op(RtState *st, int64_t op, RtSlot *s0, RtSlot *s1, RtSlot *s2, int32_t N, int32_t K,
                             char *errcode, char *errbuf, size_t errsz) {
    RtSp24Ctx *cx = rt_cuda_ensure_sp24(st, errcode, errbuf, errsz);
    if (!cx)
        return false;
    RtSlot *sl[3] = {s0, s1, s2};
    RtSp24W4ePlan po;
    if (!rt_sp24_plan(op, cx, sl, 3, 0, N, K, DT_BF16, &po, errcode, errbuf, errsz))
        return false;
    CUdeviceptr p0 = s0->dev_ptr, p1 = s1->dev_ptr, p2 = s2->dev_ptr;
    void *params[5] = {&p0, &p1, &p2, &N, &K};
    CUfunction fn = (op == 0) ? cx->prune_comp[po.v[0]] : cx->decomp[po.v[0]];
    if (st->cu.cuLaunchKernel(fn, (unsigned)po.v[2], 1u, 1u, 256u, 1u, 1u, 0u, st->cu.stream, params, NULL) !=
        CUDA_SUCCESS)
        return rt_sp24_fail(errcode, "ERR_CUDA", errbuf, errsz,
                            op == 0 ? "SP24_PRUNE_COMPRESS launch failed" : "SP24_DECOMPRESS launch failed");
    st->cuda_launches++;
    return true;
}

static bool rt_sp24_gemm(RtState *st, RtDtype expected_dtype, RtSlot *x, RtSlot *w_comp, RtSlot *w_meta, RtSlot *y,
                         int32_t M, int32_t N, int32_t K, char *errcode, char *errbuf, size_t errsz) {
    RtSp24Ctx *cx = rt_cuda_ensure_sp24(st, errcode, errbuf, errsz);
    if (!cx)
        return false;
    RtSlot *sl[4] = {x, w_comp, w_meta, y};
    RtSp24W4ePlan po;
    if (!rt_sp24_plan(2, cx, sl, 4, M, N, K, expected_dtype, &po, errcode, errbuf, errsz))
        return false;
    int dt = (int)po.v[0];
    CUdeviceptr p0 = x->dev_ptr, p1 = w_comp->dev_ptr, p2 = w_meta->dev_ptr, p3 = y->dev_ptr;
    if (po.v[1] == 3u) {
        CUdeviceptr psk = cx->sk_buf;
        void *sk_params[7] = {&p0, &p1, &p2, &psk, &M, &N, &K};
        if (st->cu.cuLaunchKernel(cx->gemm_sk[dt], (unsigned)po.v[2], (unsigned)po.v[3], (unsigned)po.v[4], 128u, 1u,
                                  1u, (unsigned)po.v[5], st->cu.stream, sk_params, NULL) != CUDA_SUCCESS)
            return rt_sp24_fail(errcode, "ERR_CUDA", errbuf, errsz, "SP24_GEMM split-K launch failed");
        st->cuda_launches++;
        int32_t numel_i32 = (int32_t)po.v[7], sk_i32 = (int32_t)po.v[4];
        void *red_params[4] = {&psk, &p3, &numel_i32, &sk_i32};
        if (st->cu.cuLaunchKernel(cx->sk_fin[dt], (unsigned)po.v[6], 1u, 1u, 256u, 1u, 1u, 0u, st->cu.stream,
                                  red_params, NULL) != CUDA_SUCCESS)
            return rt_sp24_fail(errcode, "ERR_CUDA", errbuf, errsz, "SP24_GEMM split-K reduce failed");
        st->cuda_launches++;
        return true;
    }
    void *params[7] = {&p0, &p1, &p2, &p3, &M, &N, &K};
    CUfunction fn = (po.v[1] == 2u) ? cx->gemm128[dt] : ((po.v[1] == 1u) ? cx->gemm64[dt] : cx->gemm_gen[dt]);
    if (st->cu.cuLaunchKernel(fn, (unsigned)po.v[2], (unsigned)po.v[3], 1u, 128u, 1u, 1u, (unsigned)po.v[5],
                              st->cu.stream, params, NULL) != CUDA_SUCCESS)
        return rt_sp24_fail(errcode, "ERR_CUDA", errbuf, errsz, "SP24_GEMM launch failed");
    st->cuda_launches++;
    return true;
}

static bool rt_sp24_parse_ints(char **toks, int first, int n, int32_t *out) {
    for (int i = 0; i < n; ++i) {
        int v = 0;
        if (!rt_parse_int(toks[first + i], &v))
            return false;
        out[i] = (int32_t)v;
    }
    return true;
}
#endif

/* Returns 1 = handled OK, -1 = handled with error, 0 = not an SP24 verb. */
static int rt_cuda_sp24_try_dispatch(RtState *st, const char *verb, char **toks, int ntoks, char *payload,
                                     size_t payload_sz, char *errcode, char *errbuf, size_t errsz) {
    (void)payload_sz;
    if (strncmp(verb, "SP24_", 5) != 0)
        return 0;
    payload[0] = '\0';
#ifndef ALIEN_ML_HAVE_W4E_LEAVES
    (void)st;
    (void)toks;
    (void)ntoks;
    rt_sp24_fail(errcode, "ERR_NO_CUDA", errbuf, errsz, "SP24 ops require generated PTX and ALIEN_ML_HAVE_W4E_LEAVES");
    return -1;
#else
    if (strcmp(verb, "SP24_PRUNE_COMPRESS") == 0 || strcmp(verb, "SP24_DECOMPRESS") == 0) {
        int64_t op = (verb[5] == 'P') ? 0 : 1;
        int32_t iv[2];
        if (ntoks != 8 || !rt_sp24_parse_ints(toks, 6, 2, iv)) {
            rt_sp24_fail(errcode, "ERR_PARSE", errbuf, errsz, "SP24 codec op expects 3 slots and N K");
            return -1;
        }
        return rt_sp24_codec_op(st, op, rt_ext_slot(st, toks[3]), rt_ext_slot(st, toks[4]), rt_ext_slot(st, toks[5]),
                                iv[0], iv[1], errcode, errbuf, errsz)
                   ? 1
                   : -1;
    }
    if (strcmp(verb, "SP24_GEMM_BF16") == 0 || strcmp(verb, "SP24_GEMM_FP16") == 0) {
        int32_t iv[3];
        if (ntoks != 10 || !rt_sp24_parse_ints(toks, 7, 3, iv)) {
            rt_sp24_fail(errcode, "ERR_PARSE", errbuf, errsz, "SP24_GEMM_{BF16,FP16} expects x w_comp w_meta y M N K");
            return -1;
        }
        RtDtype expected_dt = (verb[10] == 'F') ? DT_F16 : DT_BF16;
        uint64_t cap_hs[4] = {0};
        for (int i = 0; i < 4; ++i)
            (void)rt_parse_u64(toks[3 + i], &cap_hs[i]);
        if (!rt_cuda_flash_capture_slots(st, cap_hs, 4, errcode, errbuf, errsz))
            return -1;
        return rt_sp24_gemm(st, expected_dt, rt_ext_slot(st, toks[3]), rt_ext_slot(st, toks[4]),
                            rt_ext_slot(st, toks[5]), rt_ext_slot(st, toks[6]), iv[0], iv[1], iv[2], errcode, errbuf,
                            errsz)
                   ? 1
                   : -1;
    }
    return 0;
#endif
}

#endif /* ALIEN_ML_RT_CUDA_SPARSE24_H */
