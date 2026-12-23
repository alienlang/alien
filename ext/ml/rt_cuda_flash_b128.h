#ifndef ALIEN_ML_RT_CUDA_FLASH_B128_H
#define ALIEN_ML_RT_CUDA_FLASH_B128_H

/* Br=128 Bc=64 D=128 2-Stage FlashAttention-2 (BF16 & sm_89+ E4M3 FP8) + GQA-8/16 FlashDecode.
 * PTX overlay (rt_cuda_flash_b128_ptx.h) emitted from ext/ml/kernels/emit_flash_b128*.aln.
 * H1: vt_scratch retired until no live CUDA Graphs exist; M2: BF16/GQA auto-dispatch cc >= 10 only.
 * Verbs: FLASH_ATTN_FP8_PREPARE | FLASH_ATTN_FP8_FWD q k v o lse B Hq Hkv Sq Sk D qk_scale v_scale causal [vt|bshd] */

#include <dlfcn.h>
#include <math.h>
#include <stdbool.h>
#include <stddef.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#if defined(ALIEN_ML_HAVE_GENERATED_PTX) && !defined(ALIEN_ML_HAVE_W4E_LEAVES)
#error "rt_cuda_flash_b128.h: ALIEN_ML_HAVE_GENERATED_PTX requires -DALIEN_ML_HAVE_W4E_LEAVES and W4E freestanding leaf objects"
#endif
#ifndef ALIEN_ML_HAVE_W10_HOPPER_FLASH_LEAVES
#error "rt_cuda_flash_b128.h requires -DALIEN_ML_HAVE_W10_HOPPER_FLASH_LEAVES and rt_w10_flash_leaves.o"
#endif

#ifdef ALIEN_ML_HAVE_GENERATED_PTX
#include "rt_cuda_flash_b128_ptx.h"
#endif

typedef struct {
    CUmodule bf16_mod, fp8_mod;
    CUfunction fn_bf16_bhsd, fn_bf16_bshd, fn_decode_gqa8, fn_decode_gqa16, fn_fp8_fwd, fn_fp8_vt;
    CUdeviceptr vt_scratch, *vt_retired;
    size_t vt_scratch_bytes;
    int vt_retired_len, vt_retired_cap, cc_major;
    bool bf16_tried, fp8_tried;
    void *fa4_state;
} RtFlashB128State;

extern int64_t w10_fl_fb128_classify_verb(const uint8_t *, int64_t, int64_t);
extern int64_t w10_fl_fb128_has_live_cgraphs(int64_t, const uint8_t *, int64_t, int64_t, int64_t, int64_t);
extern int64_t w10_fl_fb128_ensure_gate(int64_t, int64_t, int64_t, int64_t, int64_t);
extern int64_t w10_fl_fb128_bf16_prep(int64_t, const uint8_t *, int64_t, int64_t, uint8_t *, int64_t);
extern int64_t w10_fl_fb128_fp8_parse_args(const uint8_t *, int64_t, int64_t, int64_t, int64_t, int64_t, uint8_t *, int64_t);
extern int64_t w10_fl_fb128_fp8_route(int64_t, int64_t, int64_t, int64_t, int64_t, const uint8_t *, int64_t);

static inline int rt_fb128_err(char *ec, char *eb, size_t es, const char *code, const char *msg) {
    strcpy(ec, code); snprintf(eb, es, "%s", msg); return -1;
}

static inline void rt_fa4_sm100_shutdown(RtState *st, void *vfa4);

static inline bool rt_flash_b128_has_live_cgraphs(const RtState *st) {
    if (!st) return false;
    return w10_fl_fb128_has_live_cgraphs(st->cu.is_capturing ? 1 : 0, (const uint8_t *)st->cgraphs,
                                         (int64_t)sizeof(st->cgraphs), RT_MAX_CGRAPHS,
                                         (int64_t)sizeof(st->cgraphs[0]), (int64_t)offsetof(RtCudaGraph, in_use)) != 0;
}

static inline void rt_flash_b128_free_retired(RtState *st, RtFlashB128State *bs) {
    if (!st->cu.loaded || !st->cu.cuMemFree_v2 || !bs->vt_retired) return;
    for (int i = 0; i < bs->vt_retired_len; ++i)
        if (bs->vt_retired[i]) (void)st->cu.cuMemFree_v2(bs->vt_retired[i]);
}

static inline void rt_flash_b128_drain_retired(RtState *st, RtFlashB128State *bs) {
    if (!st || !bs || bs->vt_retired_len == 0 || rt_flash_b128_has_live_cgraphs(st)) return;
    if (st->cu.loaded && st->cu.cuStreamSynchronize && st->cu.stream)
        (void)st->cu.cuStreamSynchronize(st->cu.stream);
    rt_flash_b128_free_retired(st, bs);
    bs->vt_retired_len = 0;
}

static inline void rt_flash_b128_shutdown(void *vst) {
    RtState *st = (RtState *)vst;
    if (!st || !st->flash_b128_state) return;
    RtFlashB128State *bs = (RtFlashB128State *)st->flash_b128_state;
    bool cap_blocked = st->cu.is_capturing || st->cu.capture_stuck;
    if (st->cu.loaded && !st->poisoned && !cap_blocked) {
        if (bs->vt_scratch && st->cu.cuMemFree_v2) (void)st->cu.cuMemFree_v2(bs->vt_scratch);
        rt_flash_b128_free_retired(st, bs);
        if (bs->bf16_mod && st->cu.cuModuleUnload) (void)st->cu.cuModuleUnload(bs->bf16_mod);
        if (bs->fp8_mod && st->cu.cuModuleUnload) (void)st->cu.cuModuleUnload(bs->fp8_mod);
    } else if (cap_blocked) {
        if (bs->bf16_mod) (void)rt_cublas_defer_stuck_handle((void *)bs->bf16_mod);
        if (bs->fp8_mod) (void)rt_cublas_defer_stuck_handle((void *)bs->fp8_mod);
    }
    rt_fa4_sm100_shutdown(st, bs->fa4_state); bs->fa4_state = NULL;
    free(bs->vt_retired); free(bs); st->flash_b128_state = NULL;
}

#include "rt_cuda_flash_fa4_sm100.h"

#ifdef ALIEN_ML_HAVE_W4E_LEAVES
typedef struct { uint64_t dev_ptr; int64_t numel; uint64_t nbytes, alloc_bytes; uint32_t dtype, flags; } RtFb128W4eSlot;
typedef struct { int64_t mode, b, hq, hkv, sq, sk, d, causal, flags, cc_maj; uint64_t ptr_or, ptr_or2; int64_t has_lse, has_vt; } RtFb128W4eReq;
typedef struct { uint64_t gx, gy, tgx, tgz, groups, qn, kn; } RtFb128W4ePlan;
typedef struct { uint64_t hs[6]; RtFb128W4eReq req; } W10Fb128Fp8Parsed;

#define W10_O(T, f, o) (offsetof(T, f) == (o))
_Static_assert(sizeof(RtFb128W4eSlot) == 40u && W10_O(RtFb128W4eSlot, dtype, 32u) && W10_O(RtFb128W4eSlot, flags, 36u) &&
               sizeof(((RtCudaGraph *)0)->in_use) == 1u && sizeof(RtFb128W4ePlan) == 56u && W10_O(RtFb128W4ePlan, kn, 48u) &&
               sizeof(W10Fb128Fp8Parsed) == 160u && W10_O(W10Fb128Fp8Parsed, req, 48u), "Fb128 ABI");
_Static_assert(sizeof(RtFb128W4eReq) == 112u && W10_O(RtFb128W4eReq, b, 8u) && W10_O(RtFb128W4eReq, hq, 16u) &&
               W10_O(RtFb128W4eReq, hkv, 24u) && W10_O(RtFb128W4eReq, sq, 32u) && W10_O(RtFb128W4eReq, sk, 40u) &&
               W10_O(RtFb128W4eReq, d, 48u) && W10_O(RtFb128W4eReq, causal, 56u) && W10_O(RtFb128W4eReq, flags, 64u) &&
               W10_O(RtFb128W4eReq, cc_maj, 72u) && W10_O(RtFb128W4eReq, ptr_or, 80u) && W10_O(RtFb128W4eReq, ptr_or2, 88u) &&
               W10_O(RtFb128W4eReq, has_lse, 96u) && W10_O(RtFb128W4eReq, has_vt, 104u), "Fb128Req");
#undef W10_O

extern int64_t w4e_as_fb128_plan_bf16(const uint8_t *req, int64_t rlen, uint8_t *out, int64_t olen);
extern int64_t w4e_as_fb128_plan_fp8(const uint8_t *req, int64_t rlen, const uint8_t *slots, int64_t slen,
                                     uint8_t *out, int64_t olen);
extern int64_t w4e_as_fb128_retire_cap(int64_t cur_cap);

static inline void rt_fb128_pack_slot(RtFb128W4eSlot *o, const RtSlot *s) {
    memset(o, 0, sizeof(*o));
    if (!s) return;
    o->dev_ptr = (uint64_t)s->dev_ptr;
    o->numel = s->numel;
    o->nbytes = (uint64_t)s->nbytes;
    o->alloc_bytes = (uint64_t)s->alloc_bytes;
    o->dtype = (uint32_t)s->dtype;
    o->flags = 1u | (s->is_cuda ? 2u : 0u) | (rt_slot_is_readonly(s) ? 4u : 0u);
}
#endif

static inline RtFlashB128State *rt_flash_b128_get_or_alloc(RtState *st) {
    RtFlashB128State *bs = (RtFlashB128State *)st->flash_b128_state;
    if (!bs && (bs = (RtFlashB128State *)calloc(1, sizeof(*bs))) != NULL) {
        st->flash_b128_state = bs; st->flash_b128_teardown = rt_flash_b128_shutdown;
    }
    return bs;
}

static inline int64_t rt_fb128_stb(const RtState *st, bool has_m, bool tried, int cc_ok) {
    return st ? ((st->is_cuda ? 1 : 0) | (st->cu.loaded ? 2 : 0) | (st->cu.is_mock ? 4 : 0) |
                 (has_m ? 8 : 0) | (tried ? 16 : 0) | (st->cu.is_capturing ? 32 : 0) | (cc_ok ? 64 : 0)) : 0;
}

static inline bool rt_flash_b128_ensure_bf16(RtState *st) {
    if (!st) return false;
    RtFlashB128State *bs = (RtFlashB128State *)st->flash_b128_state;
    int maj = 0, cc_ok = 0;
    bool has_m = bs && bs->bf16_mod != NULL, tried = bs && bs->bf16_tried;
    if (st->is_cuda && st->cu.loaded && !st->cu.is_mock && !has_m && !tried && !st->cu.is_capturing &&
        st->cu.max_smem_per_block_optin >= 65536 &&
        st->cu.cuDeviceGetAttribute && st->cu.cuDeviceGetAttribute(&maj, 75, st->cu.dev) == CUDA_SUCCESS) cc_ok = 1;
    int64_t gate = w10_fl_fb128_ensure_gate(0, rt_fb128_stb(st, has_m, tried, cc_ok), st->cu.max_smem_per_block_optin, maj, 0);
    if (gate <= 1) return gate == 1;
    if (!(bs = rt_flash_b128_get_or_alloc(st))) return false;
    bs->cc_major = maj; bs->bf16_tried = true;
#ifndef ALIEN_ML_HAVE_GENERATED_PTX
    return false;
#else
    CUmodule mod = NULL; CUfunction f0 = NULL, f1 = NULL, f2 = NULL, f3 = NULL;
    if (st->cu.cuModuleLoadDataEx(&mod, RT_FLASH_B128_BF16_PTX, 0, NULL, NULL) != CUDA_SUCCESS || !mod) return false;
    if (st->cu.cuModuleGetFunction(&f0, mod, "flash_fwd_bf16_b128_d128") != CUDA_SUCCESS ||
        st->cu.cuModuleGetFunction(&f1, mod, "flash_fwd_bf16_b128_bshd_d128") != CUDA_SUCCESS ||
        st->cu.cuModuleGetFunction(&f2, mod, "flash_decode_gqa8_bf16_d128") != CUDA_SUCCESS ||
        st->cu.cuModuleGetFunction(&f3, mod, "flash_decode_gqa16_bf16_d128") != CUDA_SUCCESS) {
        (void)st->cu.cuModuleUnload(mod); return false;
    }
    CUresult (*set_attr)(CUfunction, int, int) = NULL;
    void *sym = st->cu.dl_handle ? dlsym(st->cu.dl_handle, "cuFuncSetAttribute") : NULL;
    memcpy(&set_attr, &sym, sizeof(set_attr));
    if (!set_attr ||
        set_attr(f0, 8 /* CU_FUNC_ATTRIBUTE_MAX_DYNAMIC_SHARED_SIZE_BYTES */, 65536) != CUDA_SUCCESS ||
        set_attr(f1, 8, 65536) != CUDA_SUCCESS) {
        (void)st->cu.cuModuleUnload(mod); return false;
    }
    bs->bf16_mod = mod; bs->fn_bf16_bhsd = f0; bs->fn_bf16_bshd = f1;
    bs->fn_decode_gqa8 = f2; bs->fn_decode_gqa16 = f3;
    (void)rt_fa4_sm100_prepare(st);
    return true;
#endif
}

#ifdef ALIEN_ML_HAVE_W4E_LEAVES
static inline int rt_fb128_launch(RtState *st, CUfunction fn, unsigned gx, unsigned gy, unsigned gz,
                                  unsigned bx, unsigned by, unsigned smem, void **params,
                                  const char *tag, int g, char *ec, char *eb, size_t es) {
    CUresult cr = st->cu.cuLaunchKernel(fn, gx, gy, gz, bx, by, 1u, smem, st->cu.stream, params, NULL);
    if (cr != CUDA_SUCCESS) {
        rt_cgraph_mark_failed(st); strcpy(ec, "ERR_CUDA");
        if (g > 0) snprintf(eb, es, "FlashDecode GQA-%d launch failed: %d", g, (int)cr);
        else snprintf(eb, es, "%s: %d", tag ? tag : "FlashDecode", (int)cr);
        return -1;
    }
    st->cuda_launches++;
    return 1;
}

static inline bool rt_fb128_prep_plan(int mode, const char *ename, float scale, RtFb128W4eReq *req, RtFb128W4ePlan *po) {
    if (mode == 0 && !isfinite(scale * 1.4426950408889634f)) return false;
    const char *env = getenv(ename); uint32_t sb = 0u; memcpy(&sb, &scale, 4u);
    return w10_fl_fb128_bf16_prep(mode, (const uint8_t *)env, env ? (int64_t)strnlen(env, 2u) : 0, (int64_t)sb,
                                  (uint8_t *)req, (int64_t)sizeof(*req)) &&
           w4e_as_fb128_plan_bf16((const uint8_t *)req, (int64_t)sizeof(*req), (uint8_t *)po, (int64_t)sizeof(*po));
}
#endif

/* M2: Auto-dispatch Br=128 Bc=64 2-stage BF16 FlashAttention-2 strictly on Blackwell (cc >= 10)
 * only: A100/H100 paths are never taken, even with ALIEN_ML_FA_B128=1 (=0 disables it on Blackwell too). */
static inline int rt_flash_b128_try_bf16_fwd(RtState *st, CUdeviceptr q, CUdeviceptr k, CUdeviceptr v,
                                             CUdeviceptr o, CUdeviceptr lse, CUdeviceptr norm,
                                             int b, int hq, int hkv, int sq, int sk, int d,
                                             float scale, int causal, int bshd,
                                             char *errcode, char *errbuf, size_t errsz) {
#ifndef ALIEN_ML_HAVE_W4E_LEAVES
    (void)st; (void)q; (void)k; (void)v; (void)o; (void)lse; (void)norm; (void)b; (void)hq; (void)hkv;
    (void)sq; (void)sk; (void)d; (void)scale; (void)causal; (void)bshd; (void)errcode; (void)errbuf; (void)errsz;
    return 0;
#else
    RtFb128W4eReq req = { 0, b, hq, hkv, sq, sk, d, causal, bshd ? 1 : 0, 0, (uint64_t)q | (uint64_t)k | (uint64_t)v | (uint64_t)o, 0, 0, 0 };
    RtFb128W4ePlan po = {0};
    if (!rt_fb128_prep_plan(0, "ALIEN_ML_FA_B128", scale, &req, &po)) return 0;
    int fa4_rc = rt_fa4_sm100_try_bf16_fwd(st, q, k, v, o, lse, norm, b, hq, hkv, sq, sk, d, scale, causal, bshd, errcode, errbuf, errsz);
    if (fa4_rc != 0) return fa4_rc;
    if (!rt_flash_b128_ensure_bf16(st)) return 0;
    RtFlashB128State *bs = (RtFlashB128State *)st->flash_b128_state;
    req.cc_maj = bs->cc_major;
    if (!w4e_as_fb128_plan_bf16((const uint8_t *)&req, (int64_t)sizeof(req), (uint8_t *)&po, (int64_t)sizeof(po))) return 0;
    int groups = (int)po.groups;
    void *params[] = {&q, &k, &v, &o, &lse, &norm, &sq, &sk, &hq, &groups, &scale, &causal};
    return rt_fb128_launch(st, bshd ? bs->fn_bf16_bshd : bs->fn_bf16_bhsd, (unsigned)po.gx, (unsigned)po.gy, 1u,
                           256u, 1u, 65536u, params, "FlashAttention Br=128 launch failed", 0, errcode, errbuf, errsz);
#endif
}

/* Wave 18: Single-pass GQA-8/16 BF16 FlashDecode (Sq=1, D=128, non-causal, BHSD) on Blackwell (cc >= 10).
 * Reads K and V once for all G query heads (8x/16x KV traffic savings) with zero scratch buffers. */
static inline int rt_flash_b128_try_gqa_decode(RtState *st, CUdeviceptr q, CUdeviceptr k, CUdeviceptr v,
                                               CUdeviceptr o, CUdeviceptr lse,
                                               int b, int hq, int hkv, int sk, int d,
                                               float scale, int causal, int bshd,
                                               char *errcode, char *errbuf, size_t errsz) {
#ifndef ALIEN_ML_HAVE_W4E_LEAVES
    (void)st; (void)q; (void)k; (void)v; (void)o; (void)lse; (void)b; (void)hq; (void)hkv;
    (void)sk; (void)d; (void)scale; (void)causal; (void)bshd; (void)errcode; (void)errbuf; (void)errsz;
    return 0;
#else
    RtFb128W4eReq req = { 1, b, hq, hkv, 1, sk, d, causal, bshd ? 1 : 0, 0, (uint64_t)k | (uint64_t)v | (uint64_t)o, 0, 0, 0 };
    RtFb128W4ePlan po = {0};
    if (!rt_fb128_prep_plan(1, "ALIEN_ML_FA_GQA_DECODE", scale, &req, &po) || !rt_flash_b128_ensure_bf16(st)) return 0;
    RtFlashB128State *bs = (RtFlashB128State *)st->flash_b128_state;
    req.cc_maj = bs->cc_major;
    if (!w4e_as_fb128_plan_bf16((const uint8_t *)&req, (int64_t)sizeof(req), (uint8_t *)&po, (int64_t)sizeof(po))) return 0;
    void *params[] = {&q, &k, &v, &o, &lse, &sk, &hq, &hkv, &scale};
    return rt_fb128_launch(st, (po.groups == 8u) ? bs->fn_decode_gqa8 : bs->fn_decode_gqa16, (unsigned)po.gx, 1u, 1u,
                           256u, 1u, 0u, params, NULL, (int)po.groups, errcode, errbuf, errsz);
#endif
}

static inline bool rt_flash_b128_ensure_fp8(RtState *st, char *errcode, char *errbuf, size_t errsz) {
#ifndef ALIEN_ML_HAVE_GENERATED_PTX
    (void)st;
    return rt_fb128_err(errcode, errbuf, errsz, "ERR_NO_CUDA", "FLASH_ATTN_FP8 built without generated PTX overlay"), false;
#else
    RtFlashB128State *bs = st ? (RtFlashB128State *)st->flash_b128_state : NULL;
    int maj = 0, min_cc = 0, cc_ok = 0; bool has_m = bs && bs->fp8_mod != NULL;
    if (st && st->is_cuda && st->cu.loaded && !st->cu.is_mock && !has_m && !st->cu.is_capturing &&
        st->cu.cuDeviceGetAttribute &&
        st->cu.cuDeviceGetAttribute(&maj, 75, st->cu.dev) == CUDA_SUCCESS &&
        st->cu.cuDeviceGetAttribute(&min_cc, 76, st->cu.dev) == CUDA_SUCCESS) cc_ok = 1;
    int64_t gate = w10_fl_fb128_ensure_gate(1, rt_fb128_stb(st, has_m, false, cc_ok), 0, maj, min_cc);
    if (gate == 1) return true;
    if (gate < 0)
        return rt_fb128_err(errcode, errbuf, errsz, gate == -2 ? "ERR_CAPTURE" : "ERR_UNSUPPORTED",
                            gate == -2 ? "call FLASH_ATTN_FP8_PREPARE before CUDA Graph capture"
                            : (gate == -3 ? "FLASH_ATTN_FP8 requires sm_89 or newer"
                                          : "FLASH_ATTN_FP8 requires a physical sm_89+ CUDA device")), false;
    if (!(bs = rt_flash_b128_get_or_alloc(st)))
        return rt_fb128_err(errcode, errbuf, errsz, "ERR_OOM", "FlashB128 host OOM"), false;
    bs->cc_major = maj;
    CUmodule mod = NULL; CUfunction f0 = NULL, f1 = NULL;
    CUresult cr = st->cu.cuModuleLoadDataEx(&mod, RT_FLASH_B128_FP8_PTX, 0, NULL, NULL);
    if (cr != CUDA_SUCCESS || !mod) {
        strcpy(errcode, "ERR_CUDA"); snprintf(errbuf, errsz, "FLASH_ATTN_FP8 PTX load failed: %d", (int)cr); return false;
    }
    if (st->cu.cuModuleGetFunction(&f0, mod, "flash_fwd_fp8_b128_d128") != CUDA_SUCCESS ||
        st->cu.cuModuleGetFunction(&f1, mod, "alien_fp8_transpose_v_128") != CUDA_SUCCESS) {
        (void)st->cu.cuModuleUnload(mod);
        return rt_fb128_err(errcode, errbuf, errsz, "ERR_CUDA", "FLASH_ATTN_FP8 kernel lookup failed"), false;
    }
    bs->fp8_mod = mod; bs->fn_fp8_fwd = f0; bs->fn_fp8_vt = f1;
    (void)rt_fa4_sm100_prepare(st);
    return true;
#endif
}

static void rt_flash_sm90a_prepare(RtState *st);

static inline bool rt_fb128_pack_dec_tok(const char *s, uint8_t *dst, size_t cap, size_t *pos) {
    if (!s || !*s) return false;
    bool neg = (*s == '-'); if (neg) ++s;
    while (s[0] == '0' && s[1] >= '0' && s[1] <= '9') ++s;
    size_t n = strnlen(s, 21u);
    if (n == 0 || n > 20u || *pos + (size_t)neg + n + 1u > cap) return false;
    if (neg) dst[(*pos)++] = '-';
    memcpy(dst + *pos, s, n + 1u); *pos += n + 1u; return true;
}

#ifdef ALIEN_ML_HAVE_W4E_LEAVES
static inline int rt_flash_b128_fp8_fwd_verb(RtState *st, char **a, int narg, char *errcode, char *errbuf, size_t errsz) {
    /* q k v o lse B Hq Hkv Sq Sk D qk_scale v_scale causal [vt_pretransposed|0] */
    double qks = 0.0, vs = 1.0; uint8_t pbuf[320];
    static const int tidx[13] = {0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 13, 14};
    size_t pos = 0; bool ok = (narg == 14 || narg == 15) && rt_parse_f64_str(a[11], &qks) && rt_parse_f64_str(a[12], &vs);
    for (int i = 0, nt = (narg == 15) ? 13 : 12; ok && i < nt; ++i)
        ok = rt_fb128_pack_dec_tok(a[tidx[i]], pbuf, sizeof(pbuf), &pos);
    float qkf = (float)qks, vf = (float)vs; uint64_t qk64 = 0, vs64 = 0; uint32_t qk32 = 0, vs32 = 0;
    memcpy(&qk64, &qks, 8u); memcpy(&vs64, &vs, 8u); memcpy(&qk32, &qkf, 4u); memcpy(&vs32, &vf, 4u);
    W10Fb128Fp8Parsed pa = {0};
    if (!ok || !isfinite(qkf * 1.4426950408889634f) ||
        !w10_fl_fb128_fp8_parse_args(pbuf, (int64_t)pos, (int64_t)narg, (int64_t)qk64, (int64_t)vs64,
                                     (int64_t)(((uint64_t)vs32 << 32) | (uint64_t)qk32), (uint8_t *)&pa, (int64_t)sizeof(pa)))
        return rt_fb128_err(errcode, errbuf, errsz, "ERR_INVALID_ARG",
                            "FLASH_ATTN_FP8_FWD: bad args/shape (requires D=128, Sk%16==0, positive finite f32 qk_scale, finite f32 v_scale)");
    bool is_bshd = pa.req.mode != 0;
    int B = (int)pa.req.b, Hq = (int)pa.req.hq, Hkv = (int)pa.req.hkv, Sq = (int)pa.req.sq, Sk = (int)pa.req.sk, D = (int)pa.req.d, causal = (int)pa.req.causal;
    RtSlot *sl[6]; RtFb128W4eSlot ds[6];
    for (int i = 0; i < 6; ++i) {
        sl[i] = (i < 4 || pa.hs[i]) ? rt_lookup_handle(st, pa.hs[i]) : NULL;
        rt_fb128_pack_slot(&ds[i], sl[i]);
    }
    RtFb128W4ePlan po = {0};
    int64_t prc = w4e_as_fb128_plan_fp8((const uint8_t *)&pa.req, (int64_t)sizeof(pa.req), (const uint8_t *)ds, (int64_t)sizeof(ds), (uint8_t *)&po, (int64_t)sizeof(po));
    if (prc == -1 || prc == -2)
        return rt_fb128_err(errcode, errbuf, errsz, "ERR_INVALID_ARG", prc == -2 ? "FLASH_ATTN_FP8_FWD: shape overflow" : "FLASH_ATTN_FP8_FWD: bad args/shape");
    if (is_bshd) {
        if (!st->is_cuda || !st->cu.loaded) return rt_fb128_err(errcode, errbuf, errsz, "ERR_NO_CUDA", "FLASH_ATTN_FP8_FWD(bshd): requires CUDA session");
    } else if (!rt_flash_b128_ensure_fp8(st, errcode, errbuf, errsz)) return -1;
    if (prc != 0) return rt_fb128_err(errcode, errbuf, errsz, "ERR_INVALID_ARG", "FLASH_ATTN_FP8_FWD: bad slot dtype, size, alignment or alias");
    CUdeviceptr pq = sl[0]->dev_ptr, pk = sl[1]->dev_ptr, pv = sl[2]->dev_ptr, p_o = sl[3]->dev_ptr, pl = sl[4] ? sl[4]->dev_ptr : 0;
    RtFlashB128State *bs = (RtFlashB128State *)st->flash_b128_state;
    if (is_bshd) {
        const RtSm90WgmmaState *ws8 = (const RtSm90WgmmaState *)st->cu.sm90a_wgmma;
        int64_t smlen = (int64_t)strnlen(st->sm_arch, sizeof(st->sm_arch));
        int64_t rfl = 1 | (st->is_cuda ? 2 : 0) | (st->cu.loaded ? 4 : 0) | (st->cu.is_mock ? 8 : 0) |
                      (causal ? 16 : 0) | (ws8 ? 32 : 0) | ((ws8 && ws8->initialized && ws8->has_sm90a) ? 64 : 0);
        int64_t rt = w10_fl_fb128_fp8_route(rfl, Sq, Sk, 0, 0, (const uint8_t *)st->sm_arch, smlen);
        if (rt == -2) return rt_fb128_err(errcode, errbuf, errsz, "ERR_UNSUPPORTED", "FLASH_ATTN_FP8_FWD(bshd): requires Hopper sm_90a with Sq,Sk>=128");
        if (rt == 1) {
            int cap_st = rt_cuda_capture_state(st);
            if (cap_st < 0) { st->poisoned = true; return rt_fb128_err(errcode, errbuf, errsz, "ERR_SESSION_POISONED", "FLASH_ATTN_FP8_FWD(bshd): CUDA capture query failed"); }
            if (cap_st > 0) { if (st->cu.is_capturing) rt_cgraph_mark_failed(st); return rt_fb128_err(errcode, errbuf, errsz, "ERR_CAPTURE", "FLASH_ATTN_FP8_FWD(bshd): call FLASH_ATTN_PREPARE before capture"); }
            rt_flash_sm90a_prepare(st);
            ws8 = (const RtSm90WgmmaState *)st->cu.sm90a_wgmma;
            rfl |= (ws8 ? 32 : 0) | ((ws8 && ws8->initialized && ws8->has_sm90a) ? 64 : 0);
            rt = w10_fl_fb128_fp8_route(rfl, Sq, Sk, 0, 0, (const uint8_t *)st->sm_arch, smlen);
        }
        if (rt != 2) return rt_fb128_err(errcode, errbuf, errsz, "ERR_UNSUPPORTED", "FLASH_ATTN_FP8_FWD(bshd): Hopper sm_90a FA3 unavailable");
        CUresult r8 = rt_cuda_sm90a_dense_bshd_attn_fp8_fwd(st, ws8, pq, pk, pv, p_o, pl, B, Sq, Sk, Hq, Hkv, qkf, vf, causal != 0);
        if (r8 == CUDA_SUCCESS) { sl[3]->flash_delta_ready = 0; if (sl[4]) sl[4]->flash_delta_ready = 0; st->cuda_launches++; return 1; }
        if (r8 == RT_SM90_CUDA_INELIGIBLE) return rt_fb128_err(errcode, errbuf, errsz, "ERR_UNSUPPORTED", "FLASH_ATTN_FP8_FWD(bshd): Hopper sm_90a FA3 shape unsupported");
        if (st->cu.is_capturing) rt_cgraph_mark_failed(st);
        strcpy(errcode, "ERR_CUDA"); snprintf(errbuf, errsz, "FLASH_ATTN_FP8_FWD(bshd): Hopper sm_90a FA3 launch failed (%d)", (int)r8); return -1;
    }
    /* Native Blackwell (sm_100+) tcgen05 FP8 FA4 fast path: reads untransposed V directly (0 vt_scratch!). */
    if (!sl[5]) {
        int fa4_rc = rt_fa4_sm100_try_fp8_fwd(st, pq, pk, pv, p_o, pl, B, Hq, Hkv, Sq, Sk, D, qkf, vf, causal, errcode, errbuf, errsz);
        if (fa4_rc != 0) return fa4_rc;
        rt_flash_b128_drain_retired(st, bs);
    }
    int64_t brt = w10_fl_fb128_fp8_route((sl[5] ? 128 : 0) | (st->cu.is_capturing ? 256 : 0) | (bs->vt_retired_len >= bs->vt_retired_cap ? 512 : 0),
                                         Sq, Sk, (int64_t)po.kn, (int64_t)bs->vt_scratch_bytes, NULL, 0);
    if (brt == -4) { rt_cgraph_mark_failed(st); return rt_fb128_err(errcode, errbuf, errsz, "ERR_CAPTURE", "FLASH_ATTN_FP8_FWD: warm up or pass vt_scratch before capture"); }
    CUdeviceptr vt_ptr = sl[5] ? sl[5]->dev_ptr : bs->vt_scratch;
    if (brt >= 5) {
        /* H1: Allocate new vt_scratch BEFORE touching the old buffer, and NEVER free the old
         * buffer while any live CUDA Graph exists (retire it until all graphs are freed or shutdown). */
        CUdeviceptr new_vt = 0;
        if (st->cu.cuMemAlloc_v2(&new_vt, (size_t)po.kn) != CUDA_SUCCESS || !new_vt)
            return rt_fb128_err(errcode, errbuf, errsz, "ERR_OOM", "FLASH_ATTN_FP8_FWD: vt scratch OOM");
        if (bs->vt_scratch) {
            if (rt_flash_b128_has_live_cgraphs(st)) {
                if (brt == 6) {
                    int64_t ncap = w4e_as_fb128_retire_cap(bs->vt_retired_cap);
                    CUdeviceptr *np = ncap > 0 ? (CUdeviceptr *)realloc(bs->vt_retired, (size_t)ncap * sizeof(CUdeviceptr)) : NULL;
                    if (!np) { (void)st->cu.cuMemFree_v2(new_vt); return rt_fb128_err(errcode, errbuf, errsz, "ERR_OOM", "FLASH_ATTN_FP8_FWD: vt retire list OOM"); }
                    bs->vt_retired = np; bs->vt_retired_cap = (int)ncap;
                }
                bs->vt_retired[bs->vt_retired_len++] = bs->vt_scratch;
            } else {
                if (st->cu.cuStreamSynchronize && st->cu.stream) (void)st->cu.cuStreamSynchronize(st->cu.stream);
                (void)st->cu.cuMemFree_v2(bs->vt_scratch);
            }
        }
        bs->vt_scratch = new_vt; bs->vt_scratch_bytes = (size_t)po.kn; vt_ptr = new_vt;
    }
    if (brt >= 4) {
        void *tparams[] = {&pv, &vt_ptr, &Sk};
        if (rt_fb128_launch(st, bs->fn_fp8_vt, (unsigned)po.tgx, 4u, (unsigned)po.tgz, 32u, 8u, 0u, tparams,
                            "FLASH_ATTN_FP8_FWD V transpose failed", 0, errcode, errbuf, errsz) < 0) return -1;
    }
    int groups = (int)po.groups;
    void *params[] = {&pq, &pk, &vt_ptr, &p_o, &pl, &Sq, &Sk, &Hq, &groups, &qkf, &vf, &causal};
    return rt_fb128_launch(st, bs->fn_fp8_fwd, (unsigned)po.gx, (unsigned)po.gy, 1u, 256u, 1u, 32768u, params,
                           "FLASH_ATTN_FP8_FWD launch failed", 0, errcode, errbuf, errsz);
}
#endif

static inline int rt_flash_b128_try_dispatch(RtState *st, const char *verb, char **toks, int ntoks,
                                             char *errcode, char *errbuf, size_t errsz) {
    if (!verb || verb[0] != 'F') return 0;
    int64_t vc = w10_fl_fb128_classify_verb((const uint8_t *)verb, (int64_t)strnlen(verb, 23u), (int64_t)ntoks);
    if (vc == 0) return 0;
    if (vc < 0)
        return rt_fb128_err(errcode, errbuf, errsz, "ERR_PARSE",
                            vc == -1 ? "FLASH_ATTN_FP8_PREPARE takes 0 args" : "FLASH_ATTN_FP8_FWD takes 14 or 15 args");
    if (vc == 1) return rt_flash_b128_ensure_fp8(st, errcode, errbuf, errsz) ? 1 : -1;
#ifndef ALIEN_ML_HAVE_W4E_LEAVES
    (void)st; (void)toks;
    return rt_fb128_err(errcode, errbuf, errsz, "ERR_UNSUPPORTED", "FLASH_ATTN_FP8_FWD requires ALIEN_ML_HAVE_W4E_LEAVES");
#else
    return rt_flash_b128_fp8_fwd_verb(st, toks + 3, ntoks - 3, errcode, errbuf, errsz);
#endif
}

#endif /* ALIEN_ML_RT_CUDA_FLASH_B128_H */
