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
 * Pure-CPU validation, verb classification, capability clamping, launch planning, and error
 * formatting live in freestanding Typed Alien-S (rt_w4e_cuda_ops_leaves.aln & rt_c8c_w8a8_qs_leaves.aln).
 * ------------------------------------------------------------------------- */

#include "rt_common.h"

#if defined(ALIEN_ML_HAVE_GENERATED_PTX) && !defined(ALIEN_ML_HAVE_W4E_LEAVES)
#error                                                                                                                 \
    "rt_cuda_sparse24.h: ALIEN_ML_HAVE_GENERATED_PTX requires -DALIEN_ML_HAVE_W4E_LEAVES and W4E freestanding leaf objects"
#endif

#ifdef ALIEN_ML_HAVE_GENERATED_PTX
#ifndef ALIEN_ML_HAVE_C8C_QUANT_SAMPLING_LEAVES
#error "Wave C8C requires -DALIEN_ML_HAVE_C8C_QUANT_SAMPLING_LEAVES and rt_c8c_* leaf objects"
#endif
#include "rt_cuda_sparse24_ptx.h"
#endif

typedef CUresult (*RtSp24SetAttrFn)(CUfunction, int, int);

typedef struct {
    CUmodule mod;
    CUfunction fn[14];
    CUdeviceptr sk_buf;
    size_t sk_elems;
    int cc_major, sm_count, max_optin_smem;
} RtSp24Ctx;

#define RT_SP24_MAX_DIM (1 << 24)
#define RT_SP24_SMEM_128 76800
#define RT_SP24_SMEM_64 52224
#define RT_SP24_SMEM_GEN 38400
#define RT_SP24_SK_ELEMS (4u * 1024u * 1024u)

_Static_assert(DT_F16 == 7 && DT_BF16 == 8 && DT_U32 == 3 && RT_SP24_MAX_DIM == 16777216 &&
               RT_SP24_SMEM_128 == 76800 && RT_SP24_SMEM_64 == 52224 && RT_SP24_SMEM_GEN == 38400 &&
               RT_SP24_SK_ELEMS == 4194304 && sizeof(((RtSp24Ctx *)0)->fn) == 14 * sizeof(CUfunction),
               "SP24 device, dtype and kernel table ABI");
typedef struct { int64_t ok, sm_count, max_optin_smem, attr_mask; } C8cSp24Caps;
_Static_assert(offsetof(C8cSp24Caps, ok) == 0 && offsetof(C8cSp24Caps, sm_count) == 8 &&
               offsetof(C8cSp24Caps, max_optin_smem) == 16,
               "C8cSp24Caps field offsets");
_Static_assert(sizeof(C8cSp24Caps) == 32 && offsetof(C8cSp24Caps, attr_mask) == 24, "C8cSp24Caps layout pin");

extern int64_t c8c_sp24_ctx_caps(int64_t cc_checked, int64_t cc_major, int64_t has_optin, int64_t raw_optin,
                                 int64_t has_sms, int64_t raw_sms, uint8_t *out, int64_t olen);

/* 16 MiB f32 */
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
    rt_sp24_fail(errcode, "ERR_NO_CUDA", errbuf, errsz, "sparse24 built without generated PTX overlay");
    return NULL;
#else
    int cc_major = 0, optin = 0, sms = 0;
    bool cc_ok = st->cu.cuDeviceGetAttribute && st->cu.cuDeviceGetAttribute(&cc_major, 75, st->cu.dev) == CUDA_SUCCESS;
    bool opt_ok = st->cu.cuDeviceGetAttribute && st->cu.cuDeviceGetAttribute(&optin, 97, st->cu.dev) == CUDA_SUCCESS;
    bool sms_ok = st->cu.cuDeviceGetAttribute && st->cu.cuDeviceGetAttribute(&sms, 16, st->cu.dev) == CUDA_SUCCESS;
    C8cSp24Caps caps = {0};
    if (!c8c_sp24_ctx_caps(cc_ok ? 1 : 0, cc_major, opt_ok ? 1 : 0, optin, sms_ok ? 1 : 0, sms,
                           (uint8_t *)&caps, (int64_t)sizeof(caps))) {
        rt_sp24_fail(errcode, "ERR_CUDA", errbuf, errsz, "SP24 hardware mma.sp requires Ampere sm_80+");
        return NULL;
    }
    RtSp24Ctx *cx = (RtSp24Ctx *)calloc(1, sizeof(RtSp24Ctx));
    if (!cx) {
        rt_sp24_fail(errcode, "ERR_OOM", errbuf, errsz, "failed to allocate RtSp24Ctx");
        return NULL;
    }
    cx->cc_major = cc_major;
    cx->sm_count = (int)caps.sm_count;
    cx->max_optin_smem = (int)caps.max_optin_smem;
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
    for (int i = 0; i < 14; ++i) {
        if (st->cu.cuModuleGetFunction(&cx->fn[i], cx->mod, names[i]) != CUDA_SUCCESS) {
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
            if (caps.attr_mask & 1) (void)set_attr(cx->fn[4 + dt], 8, RT_SP24_SMEM_128);
            if (caps.attr_mask & 2) {
                (void)set_attr(cx->fn[6 + dt], 8, RT_SP24_SMEM_64);
                (void)set_attr(cx->fn[10 + dt], 8, RT_SP24_SMEM_64);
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
    if (!st || !st->is_cuda || !st->cu.loaded || st->cu.is_mock || st->cu.is_capturing) return;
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
typedef struct { int64_t op, flags, d[10]; } RtSp24W4eReq;
typedef struct { uint64_t v[8]; } RtSp24W4ePlan;
typedef struct { int64_t op, expected_dt, nsl, ni, needs_cap; } C8cSp24VerbSpec;
typedef struct {
    int64_t fn1, gx1, gy1, gz1, bx1, smem1, has_st2, fn2, gx2, bx2, numel_i32, sk_i32;
} C8cSp24Launch;

_Static_assert(sizeof(RtSp24W4eSlot) == 40u && offsetof(RtSp24W4eSlot, dtype) == 32u &&
                   offsetof(RtSp24W4eSlot, flags) == 36u, "Sp24 W4eCSlot ABI pin");
_Static_assert(sizeof(RtSp24W4eReq) == 96u && offsetof(RtSp24W4eReq, d) == 16u, "Sp24 CudaOpReq ABI pin");
_Static_assert(sizeof(RtSp24W4ePlan) == 64u, "Sp24 CudaOpPlan ABI pin");
_Static_assert(offsetof(C8cSp24VerbSpec, op) == 0 && offsetof(C8cSp24VerbSpec, expected_dt) == 8 &&
               offsetof(C8cSp24VerbSpec, nsl) == 16 && offsetof(C8cSp24VerbSpec, ni) == 24,
               "C8cSp24VerbSpec field offsets");
_Static_assert(sizeof(C8cSp24VerbSpec) == 40u && offsetof(C8cSp24VerbSpec, needs_cap) == 32u, "C8cSp24VerbSpec pin");
_Static_assert(offsetof(C8cSp24Launch, fn1) == 0 && offsetof(C8cSp24Launch, gx1) == 8 &&
               offsetof(C8cSp24Launch, gy1) == 16 && offsetof(C8cSp24Launch, gz1) == 24 &&
               offsetof(C8cSp24Launch, bx1) == 32 && offsetof(C8cSp24Launch, smem1) == 40 &&
               offsetof(C8cSp24Launch, has_st2) == 48 && offsetof(C8cSp24Launch, fn2) == 56 &&
               offsetof(C8cSp24Launch, gx2) == 64 && offsetof(C8cSp24Launch, bx2) == 72 &&
               offsetof(C8cSp24Launch, numel_i32) == 80,
               "C8cSp24Launch field offsets");
_Static_assert(sizeof(C8cSp24Launch) == 96u && offsetof(C8cSp24Launch, sk_i32) == 88u, "C8cSp24Launch pin");

extern int64_t w4e_as_sp24_plan_op(const uint8_t *req, int64_t rlen, const uint8_t *slots, int64_t slen, uint8_t *out, int64_t olen);
extern int64_t c8c_sp24_classify_verb(const uint8_t *verb, int64_t vlen, int64_t ntoks, uint8_t *out, int64_t olen);
extern int64_t c8c_sp24_build_launch(int64_t op, const uint8_t *po, int64_t plen, uint8_t *out, int64_t olen);
extern int64_t c8c_sp24_format_err(int64_t rc, uint8_t *errbuf, int64_t errsz);

static bool rt_sp24_exec(RtState *st, const C8cSp24VerbSpec *sp, RtSlot *const *sl, int32_t M, int32_t N, int32_t K,
                         char *errcode, char *errbuf, size_t errsz) {
    RtSp24Ctx *cx = rt_cuda_ensure_sp24(st, errcode, errbuf, errsz);
    if (!cx) return false;
    RtSp24W4eSlot ds[4] = {0};
    for (int i = 0; i < (int)sp->nsl; ++i) {
        if (!sl[i]) continue;
        ds[i] = (RtSp24W4eSlot){(uint64_t)sl[i]->dev_ptr, sl[i]->numel, (uint64_t)sl[i]->nbytes,
                                (uint64_t)sl[i]->alloc_bytes, (uint32_t)sl[i]->dtype,
                                1u | (sl[i]->is_cuda ? 2u : 0u) | (sl[i]->in_use ? 32u : 0u)};
    }
    RtSp24W4eReq req = {sp->op, 0, {M, N, K, sp->expected_dt, cx->sm_count, cx->max_optin_smem,
                                    (int64_t)cx->sk_elems, cx->sk_buf != 0 ? 1 : 0, 0, 0}};
    RtSp24W4ePlan po = {0};
    int64_t rc = w4e_as_sp24_plan_op((const uint8_t *)&req, (int64_t)sizeof(req), (const uint8_t *)ds,
                                     (int64_t)sizeof(ds), (uint8_t *)&po, (int64_t)sizeof(po));
    if (rc != 0) {
        if (errcode) snprintf(errcode, 64, "%s", "ERR_INVALID_ARG");
        (void)c8c_sp24_format_err(rc, (uint8_t *)(errbuf ? errbuf : ""), errbuf ? (int64_t)errsz : 0);
        return false;
    }
    C8cSp24Launch kd;
    if (c8c_sp24_build_launch(sp->op, (const uint8_t *)&po, sizeof(po), (uint8_t *)&kd, sizeof(kd)) != 0)
        return rt_sp24_fail(errcode, "ERR_INVALID_ARG", errbuf, errsz, "SP24 invalid launch plan");
    CUdeviceptr p0 = sl[0]->dev_ptr, p1 = sl[1]->dev_ptr, p2 = sl[2]->dev_ptr;
    CUdeviceptr p3 = (sp->nsl > 3 && sl[3]) ? sl[3]->dev_ptr : 0, psk = cx->sk_buf;
    void *c_pr[5] = {&p0, &p1, &p2, &N, &K};
    void *g_pr[7] = {&p0, &p1, &p2, kd.has_st2 ? &psk : &p3, &M, &N, &K};
    if (st->cu.cuLaunchKernel(cx->fn[kd.fn1], (unsigned)kd.gx1, (unsigned)kd.gy1, (unsigned)kd.gz1,
                              (unsigned)kd.bx1, 1u, 1u, (unsigned)kd.smem1, st->cu.stream,
                              sp->op == 2 ? g_pr : c_pr, NULL) != CUDA_SUCCESS)
        return rt_sp24_fail(errcode, "ERR_CUDA", errbuf, errsz,
                            sp->op == 0 ? "SP24_PRUNE_COMPRESS launch failed" :
                            sp->op == 1 ? "SP24_DECOMPRESS launch failed" :
                            kd.has_st2 ? "SP24_GEMM split-K launch failed" : "SP24_GEMM launch failed");
    st->cuda_launches++;
    if (kd.has_st2) {
        int32_t numel_i32 = (int32_t)kd.numel_i32, sk_i32 = (int32_t)kd.sk_i32;
        void *r_pr[4] = {&psk, &p3, &numel_i32, &sk_i32};
        if (st->cu.cuLaunchKernel(cx->fn[kd.fn2], (unsigned)kd.gx2, 1u, 1u, (unsigned)kd.bx2, 1u, 1u,
                                  0u, st->cu.stream, r_pr, NULL) != CUDA_SUCCESS)
            return rt_sp24_fail(errcode, "ERR_CUDA", errbuf, errsz, "SP24_GEMM split-K reduce failed");
        st->cuda_launches++;
    }
    return true;
}
#endif

/* Returns 1 = handled OK, -1 = handled with error, 0 = not an SP24 verb. */
static int rt_cuda_sp24_try_dispatch(RtState *st, const char *verb, char **toks, int ntoks, char *payload,
                                     size_t payload_sz, char *errcode, char *errbuf, size_t errsz) {
    (void)payload_sz;
    if (strncmp(verb, "SP24_", 5) != 0) return 0;
    payload[0] = '\0';
#ifndef ALIEN_ML_HAVE_W4E_LEAVES
    (void)st;
    (void)toks;
    (void)ntoks;
    rt_sp24_fail(errcode, "ERR_NO_CUDA", errbuf, errsz, "SP24 ops require generated PTX and ALIEN_ML_HAVE_W4E_LEAVES");
    return -1;
#else
    C8cSp24VerbSpec sp;
    int64_t cls = c8c_sp24_classify_verb((const uint8_t *)verb, (int64_t)strnlen(verb, 33u), ntoks,
                                         (uint8_t *)&sp, (int64_t)sizeof(sp));
    if (cls == 0) return 0;
    int32_t iv[3] = {0};
    bool int_ok = (cls == 1);
    for (int i = 0; int_ok && i < (int)sp.ni; ++i) {
        int v = 0;
        if (!rt_parse_int(toks[3 + sp.nsl + i], &v)) int_ok = false;
        else iv[i] = (int32_t)v;
    }
    if (!int_ok) {
        rt_sp24_fail(errcode, "ERR_PARSE", errbuf, errsz,
                     sp.op == 2 ? "SP24_GEMM_{BF16,FP16} expects x w_comp w_meta y M N K"
                                : "SP24 codec op expects 3 slots and N K");
        return -1;
    }
    if (sp.needs_cap) {
        uint64_t cap_hs[4] = {0};
        for (int i = 0; i < 4; ++i) (void)rt_parse_u64(toks[3 + i], &cap_hs[i]);
        if (!rt_cuda_flash_capture_slots(st, cap_hs, 4, errcode, errbuf, errsz)) return -1;
    }
    RtSlot *sl[4] = {0};
    for (int i = 0; i < (int)sp.nsl; ++i) sl[i] = rt_ext_slot(st, toks[3 + i]);
    int32_t M = sp.op == 2 ? iv[0] : 0, N = sp.op == 2 ? iv[1] : iv[0], K = sp.op == 2 ? iv[2] : iv[1];
    return rt_sp24_exec(st, &sp, sl, M, N, K, errcode, errbuf, errsz) ? 1 : -1;
#endif
}

#endif /* ALIEN_ML_RT_CUDA_SPARSE24_H */
