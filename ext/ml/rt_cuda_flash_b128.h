#ifndef ALIEN_ML_RT_CUDA_FLASH_B128_H
#define ALIEN_ML_RT_CUDA_FLASH_B128_H

/* High-Occupancy Br=128 Bc=64 D=128 2-Stage Pipelined FlashAttention-2 (BF16 & Native sm_89+ E4M3 FP8)
 * and GQA-8/16 BF16 FlashDecode for Blackwell (sm_100 / sm_103).
 *
 * Pure-Alien PTX overlay (rt_cuda_flash_b128_ptx.h) is emitted at build time by
 * ext/ml/kernels/emit_ml_ptx.aln from ext/ml/kernels/emit_flash_b128*.aln
 * (PTX 8.7, sm_80 for BF16/GQA & sm_89 for FP8; 0 .local, 0 B stack, 0 B spill across sm_80..sm_103a).
 *
 * Safety invariants:
 *   - H1: vt_scratch is NEVER freed while any CUDA Graph is live (retired buffers stay pinned until
 *     no live graphs exist or shutdown, eliminating silent UAF corruption).
 *   - M2: BF16 Br=128 & GQA-8/16 decode auto-dispatch ONLY on cc >= 10 (Blackwell) by default so
 *     A100/H100 behavior is untouched; partial/diagonal tiles guard non-finite V so 0 * inf != NaN.
 *
 * Verbs:
 *   FLASH_ATTN_FP8_PREPARE
 *   FLASH_ATTN_FP8_FWD q k v o lse B Hq Hkv Sq Sk D qk_scale v_scale causal [vt_pretransposed|0]
 */

#include <dlfcn.h>
#include <math.h>
#include <stdbool.h>
#include <stddef.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#ifdef ALIEN_ML_HAVE_GENERATED_PTX
#include "rt_cuda_flash_b128_ptx.h"
#endif

typedef struct {
    CUmodule bf16_mod;
    CUfunction fn_bf16_bhsd;
    CUfunction fn_bf16_bshd;
    CUfunction fn_decode_gqa8;
    CUfunction fn_decode_gqa16;
    CUmodule fp8_mod;
    CUfunction fn_fp8_fwd;
    CUfunction fn_fp8_vt;
    CUdeviceptr vt_scratch;
    size_t vt_scratch_bytes;
    CUdeviceptr *vt_retired;
    int vt_retired_len;
    int vt_retired_cap;
    int cc_major;
    bool bf16_tried, fp8_tried;
    void *fa4_state;
} RtFlashB128State;

static inline void rt_fa4_sm100_shutdown(RtState *st, void *vfa4);

static inline bool rt_flash_b128_has_live_cgraphs(const RtState *st) {
    if (!st) return false;
    if (st->cu.is_capturing) return true;
    for (int g = 1; g < RT_MAX_CGRAPHS; ++g) {
        if (st->cgraphs[g].in_use) return true;
    }
    return false;
}

static inline void rt_flash_b128_drain_retired(RtState *st, RtFlashB128State *bs) {
    if (!st || !bs || bs->vt_retired_len == 0) return;
    if (rt_flash_b128_has_live_cgraphs(st)) return;
    if (st->cu.loaded && st->cu.cuStreamSynchronize && st->cu.stream)
        (void)st->cu.cuStreamSynchronize(st->cu.stream);
    if (st->cu.loaded && st->cu.cuMemFree_v2) {
        for (int i = 0; i < bs->vt_retired_len; ++i) {
            if (bs->vt_retired[i]) (void)st->cu.cuMemFree_v2(bs->vt_retired[i]);
        }
    }
    bs->vt_retired_len = 0;
}

static inline void rt_flash_b128_shutdown(void *vst) {
    RtState *st = (RtState *)vst;
    if (!st || !st->flash_b128_state) return;
    RtFlashB128State *bs = (RtFlashB128State *)st->flash_b128_state;
    bool cap_blocked = st->cu.is_capturing || st->cu.capture_stuck;
    if (st->cu.loaded && !st->poisoned && !cap_blocked) {
        if (bs->vt_scratch && st->cu.cuMemFree_v2) (void)st->cu.cuMemFree_v2(bs->vt_scratch);
        if (bs->vt_retired && st->cu.cuMemFree_v2) {
            for (int i = 0; i < bs->vt_retired_len; ++i) {
                if (bs->vt_retired[i]) (void)st->cu.cuMemFree_v2(bs->vt_retired[i]);
            }
        }
        if (bs->bf16_mod && st->cu.cuModuleUnload) (void)st->cu.cuModuleUnload(bs->bf16_mod);
        if (bs->fp8_mod && st->cu.cuModuleUnload) (void)st->cu.cuModuleUnload(bs->fp8_mod);
    } else if (cap_blocked) {
        if (bs->bf16_mod) (void)rt_cublas_defer_stuck_handle((void *)bs->bf16_mod);
        if (bs->fp8_mod) (void)rt_cublas_defer_stuck_handle((void *)bs->fp8_mod);
    }
    rt_fa4_sm100_shutdown(st, bs->fa4_state);
    bs->fa4_state = NULL;
    free(bs->vt_retired);
    free(bs);
    st->flash_b128_state = NULL;
}

#include "rt_cuda_flash_fa4_sm100.h"

static inline bool rt_flash_b128_ensure_bf16(RtState *st) {
    if (!st || !st->is_cuda || !st->cu.loaded || st->cu.is_mock) return false;
    RtFlashB128State *bs = (RtFlashB128State *)st->flash_b128_state;
    if (bs && bs->bf16_mod) return true;
    if (bs && bs->bf16_tried) return false;
    if (st->cu.is_capturing) return false;
    if (st->cu.max_smem_per_block_optin < 65536) return false;
    int maj = 0;
    if (!st->cu.cuDeviceGetAttribute ||
        st->cu.cuDeviceGetAttribute(&maj, 75, st->cu.dev) != CUDA_SUCCESS || maj < 8)
        return false;
    if (!bs) {
        bs = (RtFlashB128State *)calloc(1, sizeof(*bs));
        if (!bs) return false;
        st->flash_b128_state = bs;
        st->flash_b128_teardown = rt_flash_b128_shutdown;
    }
    bs->cc_major = maj;
    bs->bf16_tried = true;
#ifndef ALIEN_ML_HAVE_GENERATED_PTX
    return false;
#else
    CUmodule mod = NULL;
    if (st->cu.cuModuleLoadDataEx(&mod, RT_FLASH_B128_BF16_PTX, 0, NULL, NULL) != CUDA_SUCCESS || !mod)
        return false;
    CUfunction f0 = NULL, f1 = NULL, f2 = NULL, f3 = NULL;
    if (st->cu.cuModuleGetFunction(&f0, mod, "flash_fwd_bf16_b128_d128") != CUDA_SUCCESS ||
        st->cu.cuModuleGetFunction(&f1, mod, "flash_fwd_bf16_b128_bshd_d128") != CUDA_SUCCESS ||
        st->cu.cuModuleGetFunction(&f2, mod, "flash_decode_gqa8_bf16_d128") != CUDA_SUCCESS ||
        st->cu.cuModuleGetFunction(&f3, mod, "flash_decode_gqa16_bf16_d128") != CUDA_SUCCESS) {
        (void)st->cu.cuModuleUnload(mod);
        return false;
    }
    CUresult (*set_attr)(CUfunction, int, int) = NULL;
    void *sym = st->cu.dl_handle ? dlsym(st->cu.dl_handle, "cuFuncSetAttribute") : NULL;
    memcpy(&set_attr, &sym, sizeof(set_attr));
    if (!set_attr ||
        set_attr(f0, 8 /* CU_FUNC_ATTRIBUTE_MAX_DYNAMIC_SHARED_SIZE_BYTES */, 65536) != CUDA_SUCCESS ||
        set_attr(f1, 8, 65536) != CUDA_SUCCESS) {
        (void)st->cu.cuModuleUnload(mod);
        return false;
    }
    bs->bf16_mod = mod;
    bs->fn_bf16_bhsd = f0;
    bs->fn_bf16_bshd = f1;
    bs->fn_decode_gqa8 = f2;
    bs->fn_decode_gqa16 = f3;
    (void)rt_fa4_sm100_prepare(st);
    return true;
#endif
}

/* M2: Auto-dispatch Br=128 Bc=64 2-stage BF16 FlashAttention-2 strictly on Blackwell (cc >= 10)
 * only: A100/H100 paths are never taken, even with ALIEN_ML_FA_B128=1 (=0 disables it on Blackwell too). */
static inline int rt_flash_b128_try_bf16_fwd(RtState *st, CUdeviceptr q, CUdeviceptr k, CUdeviceptr v,
                                             CUdeviceptr o, CUdeviceptr lse, CUdeviceptr norm,
                                             int b, int hq, int hkv, int sq, int sk, int d,
                                             float scale, int causal, int bshd,
                                             char *errcode, char *errbuf, size_t errsz) {
    const char *env = getenv("ALIEN_ML_FA_B128");
    if (env && strcmp(env, "0") == 0) return 0;
    if (b < 1 || hq < 1 || hkv < 1 || (hq % hkv) != 0 || d != 128 || sq < 128 || sk < 1 ||
        !(scale > 0.0f) || !isfinite(scale) || !isfinite(scale * 1.4426950408889634f) ||
        ((((uint64_t)q | (uint64_t)k | (uint64_t)v | (uint64_t)o) & 15ULL) != 0ULL)) return 0;
    {
        int fa4_rc = rt_fa4_sm100_try_bf16_fwd(st, q, k, v, o, lse, norm,
                                               b, hq, hkv, sq, sk, d, scale, causal, bshd,
                                               errcode, errbuf, errsz);
        if (fa4_rc != 0) return fa4_rc;
    }
    uint64_t bhq = (uint64_t)b * (uint64_t)hq;
    uint64_t gx64 = ((uint64_t)sq + 127ULL) / 128ULL;
    if (bhq > 65535ULL || gx64 > 0x7fffffffULL) return 0;
    if (!rt_flash_b128_ensure_bf16(st)) return 0;
    RtFlashB128State *bs = (RtFlashB128State *)st->flash_b128_state;
    if (bs->cc_major < 10) return 0;
    CUfunction fn = bshd ? bs->fn_bf16_bshd : bs->fn_bf16_bhsd;
    int groups = hq / hkv;
    unsigned gx = (unsigned)gx64;
    unsigned gy = (unsigned)bhq;
    void *params[] = {&q, &k, &v, &o, &lse, &norm, &sq, &sk, &hq, &groups, &scale, &causal};
    CUresult cr = st->cu.cuLaunchKernel(fn, gx, gy, 1u, 256u, 1u, 1u, 65536u, st->cu.stream, params, NULL);
    if (cr != CUDA_SUCCESS) {
        rt_cgraph_mark_failed(st);
        strcpy(errcode, "ERR_CUDA");
        snprintf(errbuf, errsz, "FlashAttention Br=128 launch failed: %d", (int)cr);
        return -1;
    }
    st->cuda_launches++;
    return 1;
}

/* Wave 18: Single-pass GQA-8/16 BF16 FlashDecode (Sq=1, D=128, non-causal, BHSD) on Blackwell (cc >= 10).
 * Reads K and V once for all G query heads (8x/16x KV traffic savings) with zero scratch buffers. */
static inline int rt_flash_b128_try_gqa_decode(RtState *st, CUdeviceptr q, CUdeviceptr k, CUdeviceptr v,
                                               CUdeviceptr o, CUdeviceptr lse,
                                               int b, int hq, int hkv, int sk, int d,
                                               float scale, int causal, int bshd,
                                               char *errcode, char *errbuf, size_t errsz) {
    const char *env = getenv("ALIEN_ML_FA_GQA_DECODE");
    bool force_on = (env && strcmp(env, "1") == 0);
    if (env && strcmp(env, "0") == 0) return 0;
    if (b < 1 || hq < 1 || hkv < 1 || (hq % hkv) != 0 || d != 128 || causal || bshd || sk < 64 ||
        !isfinite(scale)) return 0;
    int groups = hq / hkv;
    uint64_t bhq = (uint64_t)b * (uint64_t)hq;
    uint64_t bhkv = (uint64_t)b * (uint64_t)hkv;
    if ((groups != 8 && groups != 16) || bhq > (uint64_t)INT_MAX || bhkv > 0x7fffffffULL ||
        ((((uint64_t)k | (uint64_t)v | (uint64_t)o) & 7ULL) != 0ULL)) return 0;
    if (!rt_flash_b128_ensure_bf16(st)) return 0;
    RtFlashB128State *bs = (RtFlashB128State *)st->flash_b128_state;
    if (bs->cc_major < 10 || (!force_on && bhkv < 32ULL)) return 0;
    CUfunction fn = (groups == 8) ? bs->fn_decode_gqa8 : bs->fn_decode_gqa16;
    unsigned gx = (unsigned)bhkv;
    void *params[] = {&q, &k, &v, &o, &lse, &sk, &hq, &hkv, &scale};
    CUresult cr = st->cu.cuLaunchKernel(fn, gx, 1u, 1u, 256u, 1u, 1u, 0u, st->cu.stream, params, NULL);
    if (cr != CUDA_SUCCESS) {
        rt_cgraph_mark_failed(st);
        strcpy(errcode, "ERR_CUDA");
        snprintf(errbuf, errsz, "FlashDecode GQA-%d launch failed: %d", groups, (int)cr);
        return -1;
    }
    st->cuda_launches++;
    return 1;
}

static inline bool rt_flash_b128_ensure_fp8(RtState *st, char *errcode, char *errbuf, size_t errsz) {
#ifndef ALIEN_ML_HAVE_GENERATED_PTX
    (void)st;
    strcpy(errcode, "ERR_NO_CUDA");
    snprintf(errbuf, errsz, "FLASH_ATTN_FP8 built without generated PTX overlay");
    return false;
#else
    if (!st || !st->is_cuda || !st->cu.loaded || st->cu.is_mock) {
        strcpy(errcode, "ERR_UNSUPPORTED");
        snprintf(errbuf, errsz, "FLASH_ATTN_FP8 requires a physical sm_89+ CUDA device");
        return false;
    }
    RtFlashB128State *bs = (RtFlashB128State *)st->flash_b128_state;
    if (bs && bs->fp8_mod) return true;
    if (st->cu.is_capturing) {
        strcpy(errcode, "ERR_CAPTURE");
        snprintf(errbuf, errsz, "call FLASH_ATTN_FP8_PREPARE before CUDA Graph capture");
        return false;
    }
    int maj = 0, min_cc = 0;
    if (!st->cu.cuDeviceGetAttribute ||
        st->cu.cuDeviceGetAttribute(&maj, 75, st->cu.dev) != CUDA_SUCCESS ||
        st->cu.cuDeviceGetAttribute(&min_cc, 76, st->cu.dev) != CUDA_SUCCESS ||
        (maj < 8 || (maj == 8 && min_cc < 9))) {
        strcpy(errcode, "ERR_UNSUPPORTED");
        snprintf(errbuf, errsz, "FLASH_ATTN_FP8 requires sm_89 or newer");
        return false;
    }
    if (!bs) {
        bs = (RtFlashB128State *)calloc(1, sizeof(*bs));
        if (!bs) { strcpy(errcode, "ERR_OOM"); snprintf(errbuf, errsz, "FlashB128 host OOM"); return false; }
        st->flash_b128_state = bs;
        st->flash_b128_teardown = rt_flash_b128_shutdown;
    }
    bs->cc_major = maj;
    CUmodule mod = NULL;
    CUresult cr = st->cu.cuModuleLoadDataEx(&mod, RT_FLASH_B128_FP8_PTX, 0, NULL, NULL);
    if (cr != CUDA_SUCCESS || !mod) {
        strcpy(errcode, "ERR_CUDA");
        snprintf(errbuf, errsz, "FLASH_ATTN_FP8 PTX load failed: %d", (int)cr);
        return false;
    }
    CUfunction f0 = NULL, f1 = NULL;
    if (st->cu.cuModuleGetFunction(&f0, mod, "flash_fwd_fp8_b128_d128") != CUDA_SUCCESS ||
        st->cu.cuModuleGetFunction(&f1, mod, "alien_fp8_transpose_v_128") != CUDA_SUCCESS) {
        (void)st->cu.cuModuleUnload(mod);
        strcpy(errcode, "ERR_CUDA");
        snprintf(errbuf, errsz, "FLASH_ATTN_FP8 kernel lookup failed");
        return false;
    }
    bs->fp8_mod = mod;
    bs->fn_fp8_fwd = f0;
    bs->fn_fp8_vt = f1;
    (void)rt_fa4_sm100_prepare(st);
    return true;
#endif
}

static inline bool rt_flash_b128_overlap(const RtSlot *a, const RtSlot *b) {
    if (!a || !b) return false;
    if (a == b) return true;
    uint64_t a0 = (uint64_t)a->dev_ptr, b0 = (uint64_t)b->dev_ptr;
    size_t as = a->nbytes ? a->nbytes : a->alloc_bytes;
    size_t bs = b->nbytes ? b->nbytes : b->alloc_bytes;
    uint64_t a1 = a0 + (uint64_t)as, b1 = b0 + (uint64_t)bs;
    if (a1 < a0) a1 = UINT64_MAX;
    if (b1 < b0) b1 = UINT64_MAX;
    return a0 < b1 && b0 < a1;
}

static void rt_flash_sm90a_prepare(RtState *st);

static inline int rt_flash_b128_fp8_fwd_verb(RtState *st, char **a, int narg, char *errcode, char *errbuf, size_t errsz) {
    /* q k v o lse B Hq Hkv Sq Sk D qk_scale v_scale causal [vt_pretransposed|0] */
    uint64_t hq_s = 0, hk_s = 0, hv_s = 0, ho_s = 0, hl_s = 0, hvt = 0;
    int B = 0, Hq = 0, Hkv = 0, Sq = 0, Sk = 0, D = 0, causal = 0;
    double qks = 0.0, vs = 1.0;
    if (!rt_parse_u64(a[0], &hq_s) || !rt_parse_u64(a[1], &hk_s) || !rt_parse_u64(a[2], &hv_s) ||
        !rt_parse_u64(a[3], &ho_s) || !rt_parse_u64(a[4], &hl_s) ||
        !rt_parse_int(a[5], &B) || !rt_parse_int(a[6], &Hq) || !rt_parse_int(a[7], &Hkv) ||
        !rt_parse_int(a[8], &Sq) || !rt_parse_int(a[9], &Sk) || !rt_parse_int(a[10], &D) ||
        !rt_parse_f64_str(a[11], &qks) || !rt_parse_f64_str(a[12], &vs) || !rt_parse_int(a[13], &causal) ||
        (narg == 15 && strcmp(a[14], "bshd") != 0 && !rt_parse_u64(a[14], &hvt)) ||
        B < 1 || Hq < 1 || Hkv < 1 || (Hq % Hkv) != 0 || Sq < 1 || Sk < 16 || (Sk & 15) != 0 || D != 128 ||
        (causal & ~1) || !isfinite(qks) || !isfinite(vs) ||
        !isfinite((float)qks) || !((float)qks > 0.0f) ||
        !isfinite((float)qks * 1.4426950408889634f) || !isfinite((float)vs)) {
        strcpy(errcode, "ERR_INVALID_ARG");
        snprintf(errbuf, errsz, "FLASH_ATTN_FP8_FWD: bad args/shape (requires D=128, Sk%%16==0, positive finite f32 qk_scale, finite f32 v_scale)");
        return -1;
    }
    uint64_t b_u = (uint64_t)B, bhq = 0, bhkv = 0, qn = 0, kn = 0, ln = 0;
    uint64_t tgx64 = ((uint64_t)Sk + 31ULL) / 32ULL;
    uint64_t gx64 = ((uint64_t)Sq + 127ULL) / 128ULL;
    if (__builtin_mul_overflow(b_u, (uint64_t)Hq, &bhq) ||
        __builtin_mul_overflow(b_u, (uint64_t)Hkv, &bhkv) ||
        bhq > 65535ULL || bhkv > 65535ULL || tgx64 > 0x7fffffffULL || gx64 > 0x7fffffffULL ||
        __builtin_mul_overflow(bhq, (uint64_t)Sq, &ln) ||
        __builtin_mul_overflow(ln, 128ULL, &qn) ||
        __builtin_mul_overflow(bhkv, (uint64_t)Sk, &kn) ||
        __builtin_mul_overflow(kn, 128ULL, &kn)) {
        strcpy(errcode, "ERR_INVALID_ARG");
        snprintf(errbuf, errsz, "FLASH_ATTN_FP8_FWD: shape overflow");
        return -1;
    }
    bool is_bshd = (narg == 15 && strcmp(a[14], "bshd") == 0);
    if (is_bshd) {
        if (!st->is_cuda || !st->cu.loaded) {
            strcpy(errcode, "ERR_NO_CUDA");
            snprintf(errbuf, errsz, "FLASH_ATTN_FP8_FWD(bshd): requires CUDA session");
            return -1;
        }
        RtSlot *sq_s = rt_lookup_handle(st, hq_s), *sk_s = rt_lookup_handle(st, hk_s), *sv_s = rt_lookup_handle(st, hv_s);
        RtSlot *so_s = rt_lookup_handle(st, ho_s), *sl_s = hl_s ? rt_lookup_handle(st, hl_s) : NULL;
        if (!sq_s || !sk_s || !sv_s || !so_s || (hl_s && !sl_s) ||
            !sq_s->is_cuda || !sk_s->is_cuda || !sv_s->is_cuda || !so_s->is_cuda || (sl_s && !sl_s->is_cuda) ||
            !sq_s->dev_ptr || !sk_s->dev_ptr || !sv_s->dev_ptr || !so_s->dev_ptr || (sl_s && !sl_s->dev_ptr) ||
            rt_slot_is_readonly(so_s) || (sl_s && rt_slot_is_readonly(sl_s)) ||
            sq_s->dtype != DT_U8 || sk_s->dtype != DT_U8 || sv_s->dtype != DT_U8 ||
            so_s->dtype != DT_BF16 || (sl_s && sl_s->dtype != DT_F32) ||
            (uint64_t)sq_s->numel < qn || (uint64_t)sk_s->numel < kn || (uint64_t)sv_s->numel < kn ||
            (uint64_t)so_s->numel < qn || (sl_s && (uint64_t)sl_s->numel < ln) ||
            ((uint64_t)sq_s->dev_ptr & 15ULL) || ((uint64_t)sk_s->dev_ptr & 15ULL) ||
            ((uint64_t)sv_s->dev_ptr & 15ULL) || ((uint64_t)so_s->dev_ptr & 1ULL) ||
            (sl_s && ((uint64_t)sl_s->dev_ptr & 3ULL)) ||
            rt_flash_b128_overlap(so_s, sq_s) || rt_flash_b128_overlap(so_s, sk_s) ||
            rt_flash_b128_overlap(so_s, sv_s) || (sl_s && rt_flash_b128_overlap(so_s, sl_s)) ||
            (sl_s && (rt_flash_b128_overlap(sl_s, sq_s) || rt_flash_b128_overlap(sl_s, sk_s) ||
                      rt_flash_b128_overlap(sl_s, sv_s)))) {
            strcpy(errcode, "ERR_INVALID_ARG");
            snprintf(errbuf, errsz, "FLASH_ATTN_FP8_FWD(bshd): bad slot dtype, size, alignment or alias");
            return -1;
        }
        if (st->cu.is_mock || strcmp(st->sm_arch, "sm_90") != 0 || Sq < 128 || Sk < 128 || (causal && Sq != Sk)) {
            strcpy(errcode, "ERR_UNSUPPORTED");
            snprintf(errbuf, errsz, "FLASH_ATTN_FP8_FWD(bshd): requires Hopper sm_90a with Sq,Sk>=128");
            return -1;
        }
        if (!st->cu.sm90a_wgmma) {
            int cap_st = rt_cuda_capture_state(st);
            if (cap_st < 0) {
                st->poisoned = true;
                strcpy(errcode, "ERR_SESSION_POISONED");
                snprintf(errbuf, errsz, "FLASH_ATTN_FP8_FWD(bshd): CUDA capture query failed");
                return -1;
            }
            if (cap_st > 0) {
                if (st->cu.is_capturing) rt_cgraph_mark_failed(st);
                strcpy(errcode, "ERR_CAPTURE");
                snprintf(errbuf, errsz, "FLASH_ATTN_FP8_FWD(bshd): call FLASH_ATTN_PREPARE before capture");
                return -1;
            }
            rt_flash_sm90a_prepare(st);
        }
        const RtSm90WgmmaState *ws8 = (const RtSm90WgmmaState *)st->cu.sm90a_wgmma;
        if (!ws8 || !ws8->initialized || !ws8->has_sm90a) {
            strcpy(errcode, "ERR_UNSUPPORTED");
            snprintf(errbuf, errsz, "FLASH_ATTN_FP8_FWD(bshd): Hopper sm_90a FA3 unavailable");
            return -1;
        }
        CUresult r8 = rt_cuda_sm90a_dense_bshd_attn_fp8_fwd(
            st, ws8, sq_s->dev_ptr, sk_s->dev_ptr, sv_s->dev_ptr, so_s->dev_ptr, sl_s ? sl_s->dev_ptr : 0,
            B, Sq, Sk, Hq, Hkv, (float)qks, (float)vs, causal != 0);
        if (r8 == CUDA_SUCCESS) {
            so_s->flash_delta_ready = 0;
            if (sl_s) sl_s->flash_delta_ready = 0;
            st->cuda_launches++;
            return 1;
        }
        if (r8 == RT_SM90_CUDA_INELIGIBLE) {
            strcpy(errcode, "ERR_UNSUPPORTED");
            snprintf(errbuf, errsz, "FLASH_ATTN_FP8_FWD(bshd): Hopper sm_90a FA3 shape unsupported");
            return -1;
        }
        if (st->cu.is_capturing) rt_cgraph_mark_failed(st);
        strcpy(errcode, "ERR_CUDA");
        snprintf(errbuf, errsz, "FLASH_ATTN_FP8_FWD(bshd): Hopper sm_90a FA3 launch failed (%d)", (int)r8);
        return -1;
    }
    if (!rt_flash_b128_ensure_fp8(st, errcode, errbuf, errsz)) return -1;
    RtFlashB128State *bs = (RtFlashB128State *)st->flash_b128_state;
    RtSlot *sq_s = rt_lookup_handle(st, hq_s), *sk_s = rt_lookup_handle(st, hk_s), *sv_s = rt_lookup_handle(st, hv_s);
    RtSlot *so_s = rt_lookup_handle(st, ho_s), *sl_s = rt_lookup_handle(st, hl_s);
    RtSlot *svt_s = hvt ? rt_lookup_handle(st, hvt) : NULL;
    if (!sq_s || !sk_s || !sv_s || !so_s || !sl_s || (hvt && !svt_s) ||
        !sq_s->is_cuda || !sk_s->is_cuda || !sv_s->is_cuda || !so_s->is_cuda || !sl_s->is_cuda || (svt_s && !svt_s->is_cuda) ||
        sq_s->dtype != DT_U8 || sk_s->dtype != DT_U8 || sv_s->dtype != DT_U8 ||
        so_s->dtype != DT_BF16 || sl_s->dtype != DT_F32 || (svt_s && svt_s->dtype != DT_U8) ||
        (uint64_t)sq_s->numel < qn || (uint64_t)sk_s->numel < kn || (uint64_t)sv_s->numel < kn ||
        (uint64_t)so_s->numel < qn || (uint64_t)sl_s->numel < ln || (svt_s && (uint64_t)svt_s->numel < kn) ||
        ((uint64_t)sq_s->dev_ptr & 15ULL) || ((uint64_t)sk_s->dev_ptr & 15ULL) ||
        ((uint64_t)sv_s->dev_ptr & 15ULL) || ((uint64_t)so_s->dev_ptr & 15ULL) ||
        ((uint64_t)sl_s->dev_ptr & 3ULL) ||
        (svt_s && ((uint64_t)svt_s->dev_ptr & 15ULL)) ||
        rt_flash_b128_overlap(so_s, sq_s) || rt_flash_b128_overlap(so_s, sk_s) ||
        rt_flash_b128_overlap(so_s, sv_s) || rt_flash_b128_overlap(so_s, sl_s) ||
        (svt_s && rt_flash_b128_overlap(so_s, svt_s)) ||
        rt_flash_b128_overlap(sl_s, sq_s) || rt_flash_b128_overlap(sl_s, sk_s) ||
        rt_flash_b128_overlap(sl_s, sv_s) || (svt_s && rt_flash_b128_overlap(sl_s, svt_s))) {
        strcpy(errcode, "ERR_INVALID_ARG");
        snprintf(errbuf, errsz, "FLASH_ATTN_FP8_FWD: bad slot dtype, size, 16B alignment or alias");
        return -1;
    }
    /* Native Blackwell (sm_100+) tcgen05 FP8 FA4 fast path: reads untransposed V directly (0 vt_scratch!). */
    if (!svt_s) {
        int fa4_rc = rt_fa4_sm100_try_fp8_fwd(st, sq_s->dev_ptr, sk_s->dev_ptr, sv_s->dev_ptr,
                                              so_s->dev_ptr, sl_s->dev_ptr,
                                              B, Hq, Hkv, Sq, Sk, D, (float)qks, (float)vs, causal,
                                              errcode, errbuf, errsz);
        if (fa4_rc != 0) return fa4_rc;
    }
    CUdeviceptr vt_ptr = 0;
    if (svt_s) {
        vt_ptr = svt_s->dev_ptr;
    } else {
        rt_flash_b128_drain_retired(st, bs);
        if (kn > bs->vt_scratch_bytes) {
            if (st->cu.is_capturing) {
                rt_cgraph_mark_failed(st);
                strcpy(errcode, "ERR_CAPTURE");
                snprintf(errbuf, errsz, "FLASH_ATTN_FP8_FWD: warm up or pass vt_scratch before capture");
                return -1;
            }
            /* H1: Allocate new vt_scratch BEFORE touching the old buffer, and NEVER free the old
             * buffer while any live CUDA Graph exists (retire it until all graphs are freed or shutdown). */
            CUdeviceptr new_vt = 0;
            if (st->cu.cuMemAlloc_v2(&new_vt, (size_t)kn) != CUDA_SUCCESS || !new_vt) {
                strcpy(errcode, "ERR_OOM");
                snprintf(errbuf, errsz, "FLASH_ATTN_FP8_FWD: vt scratch OOM");
                return -1;
            }
            if (bs->vt_scratch) {
                if (rt_flash_b128_has_live_cgraphs(st)) {
                    if (bs->vt_retired_len == bs->vt_retired_cap) {
                        CUdeviceptr *np = NULL;
                        int ncap = 0;
                        if (bs->vt_retired_cap >= 0 && bs->vt_retired_cap <= INT_MAX / 2) {
                            ncap = bs->vt_retired_cap ? bs->vt_retired_cap * 2 : 8;
                            size_t vbytes = 0;
                            if (!__builtin_mul_overflow((size_t)ncap, sizeof(CUdeviceptr), &vbytes)) {
                                np = (CUdeviceptr *)realloc(bs->vt_retired, vbytes);
                            }
                        }
                        if (!np) {
                            (void)st->cu.cuMemFree_v2(new_vt);
                            strcpy(errcode, "ERR_OOM");
                            snprintf(errbuf, errsz, "FLASH_ATTN_FP8_FWD: vt retire list OOM");
                            return -1;
                        }
                        bs->vt_retired = np;
                        bs->vt_retired_cap = ncap;
                    }
                    bs->vt_retired[bs->vt_retired_len++] = bs->vt_scratch;
                } else {
                    if (st->cu.cuStreamSynchronize && st->cu.stream)
                        (void)st->cu.cuStreamSynchronize(st->cu.stream);
                    (void)st->cu.cuMemFree_v2(bs->vt_scratch);
                }
            }
            bs->vt_scratch = new_vt;
            bs->vt_scratch_bytes = (size_t)kn;
        }
        vt_ptr = bs->vt_scratch;
        CUdeviceptr pv = sv_s->dev_ptr;
        unsigned tgx = (unsigned)tgx64;
        unsigned tgz = (unsigned)bhkv;
        void *tparams[] = {&pv, &vt_ptr, &Sk};
        CUresult cr = st->cu.cuLaunchKernel(bs->fn_fp8_vt, tgx, 4u, tgz, 32u, 8u, 1u, 0u, st->cu.stream, tparams, NULL);
        if (cr != CUDA_SUCCESS) {
            rt_cgraph_mark_failed(st);
            strcpy(errcode, "ERR_CUDA");
            snprintf(errbuf, errsz, "FLASH_ATTN_FP8_FWD V transpose failed: %d", (int)cr);
            return -1;
        }
        st->cuda_launches++;
    }
    int groups = Hq / Hkv;
    float qkf = (float)qks, vf = (float)vs;
    CUdeviceptr pq = sq_s->dev_ptr, pk = sk_s->dev_ptr, po = so_s->dev_ptr, pl = sl_s->dev_ptr;
    unsigned gx = (unsigned)gx64, gy = (unsigned)bhq;
    void *params[] = {&pq, &pk, &vt_ptr, &po, &pl, &Sq, &Sk, &Hq, &groups, &qkf, &vf, &causal};
    CUresult cr = st->cu.cuLaunchKernel(bs->fn_fp8_fwd, gx, gy, 1u, 256u, 1u, 1u, 32768u, st->cu.stream, params, NULL);
    if (cr != CUDA_SUCCESS) {
        rt_cgraph_mark_failed(st);
        strcpy(errcode, "ERR_CUDA");
        snprintf(errbuf, errsz, "FLASH_ATTN_FP8_FWD launch failed: %d", (int)cr);
        return -1;
    }
    st->cuda_launches++;
    return 1;
}

static inline int rt_flash_b128_try_dispatch(RtState *st, const char *verb, char **toks, int ntoks,
                                             char *errcode, char *errbuf, size_t errsz) {
    if (strcmp(verb, "FLASH_ATTN_FP8_PREPARE") == 0) {
        if (ntoks != 3) { strcpy(errcode, "ERR_PARSE"); snprintf(errbuf, errsz, "FLASH_ATTN_FP8_PREPARE takes 0 args"); return -1; }
        return rt_flash_b128_ensure_fp8(st, errcode, errbuf, errsz) ? 1 : -1;
    }
    if (strcmp(verb, "FLASH_ATTN_FP8_FWD") == 0) {
        if (ntoks != 17 && ntoks != 18) { strcpy(errcode, "ERR_PARSE"); snprintf(errbuf, errsz, "FLASH_ATTN_FP8_FWD takes 14 or 15 args"); return -1; }
        return rt_flash_b128_fp8_fwd_verb(st, toks + 3, ntoks - 3, errcode, errbuf, errsz);
    }
    return 0;
}

#endif /* ALIEN_ML_RT_CUDA_FLASH_B128_H */
