#ifndef ALIEN_ML_RT_CUDA_LLAMA3_H
#define ALIEN_ML_RT_CUDA_LLAMA3_H

/* -------------------------------------------------------------------------
 * Llama-3 serving kernels (Wave 3 B1): batched W4A16 decode GEMM, W4 dequant for prefill,
 * decode-step bookkeeping, RoPE tables and deterministic synthetic weights.
 *
 *   L3_PREPARE                      load this module and the S18 W4T module (before graph capture)
 *   L3_PLAN M N K                   -> "splits ws_elems sem_elems" default K split for L3_W4_GEMM
 *   L3_W4_GEMM x packed scales residual out ws sem M N K splits
 *       out[M,N] (bf16 or f32) = x[M,K] (bf16) @ dequant(W4T packed [N,K], f32 scales g128)^T (+ residual
 *       bf16[M,N]; out may equal residual for an in-place residual add). 1 <= M <= 64, N % 8 == 0,
 *       K % 128 == 0. splits 0 picks the default. One CTA = 8 warps x 8 rows; each warp decodes its
 *       weights once per 128-K group (straight from the coalesced W4T layout) and runs every m16 tile
 *       of the cp.async-staged activations through mma.sync.m16n8k16 (f32 accumulate, per-group f32
 *       scale). With splits > 1 the partials land in ws f32[splits*M*N]; the last CTA of each column
 *       block (u32/i32 counter in sem[ceil(N/64)], zeroed by the daemon with a capturable memset before every split
 *       launch, so recycled or garbage sem memory cannot corrupt out) reduces them in split order: deterministic and
 *       CUDA-Graph replay stable. ws and sem must not alias any input, and are per-stream scratch (two GEMMs sharing
 *       one ws/sem must be ordered on the same stream). splits <= 65535 (grid.y), checked before anything is enqueued.
 *   L3_W4_DEQUANT packed scales out N K    out bf16[N,K] = (q - 8) * scale rounded to bf16
 *   L3_STEP_PREP ctx bt ids hist pos slots attn cos_tab sin_tab cos_rows sin_rows B mbps H err
 *       one decode step of B static slots: positions, paged-KV slot mapping, attention lengths, in-place
 *       ctx_lens += 1, token history for penalties, and per-slot RoPE rows gathered from the tables
 *       (ctx < 0 = idle slot; slots that hit the block-table capacity raise err bit 1, a negative or out of range
 *       block id err bit 2; idle and flagged slots write no KV and attend to nothing)
 *   L3_ROPE_TABLE cos sin P half theta     host libm f64 tables, rounded once to f32 (synchronous)
 *   L3_RANDN out seed stream mean std      deterministic Philox-4x32-10 Box-Muller fill (f32|bf16)
 *   L3_COPY_I32 src dst dst_off n          stream-ordered copy of n i32 into dst at an element offset
 *   L3_TRIM_POOL                           release cached free device blocks to the driver (before a
 *                                          capture, so CGRAPH_END cannot pin freed engine buffers)
 * All launch verbs are stream ordered and CUDA-Graph capturable once the module is loaded.
 *
 * Pure-Alien PTX overlay (rt_cuda_llama3_ptx.h) is emitted at build time by
 * ext/ml/kernels/emit_ml_ptx.aln from ext/ml/kernels/emit_llama3.aln
 * (PTX 7.0, sm_80+; 0 .local, 0 spills, 0 bytes stack frame on sm_80/sm_89/sm_90a/sm_100a/sm_103a).
 * ------------------------------------------------------------------------- */

#include "rt_common.h"
#include <float.h>

/* Pure-Alien PTX emitted into build-time overlay rt_cuda_llama3_ptx.h
 * by ext/ml/kernels/emit_ml_ptx.aln (source: ext/ml/kernels/emit_llama3.aln). */
#ifdef ALIEN_ML_HAVE_GENERATED_PTX
#include "rt_cuda_llama3_ptx.h"
#endif

/* ---------------------------------------------------------------------------
 * Host side
 * ------------------------------------------------------------------------- */
enum {
    RT_L3_FN_GEMV_M1 = 0,
    RT_L3_FN_GEMM_M16,
    RT_L3_FN_GEMM_M32,
    RT_L3_FN_GEMM_M64,
    RT_L3_FN_GEMM_M64_FAST,
    RT_L3_FN_GEMM_SK_M64_FAST,
    RT_L3_FN_DEQUANT,
    RT_L3_FN_STEP,
    RT_L3_FN_RANDN,
    RT_L3_FN_ADD_RMSNORM_BF16,
    RT_L3_FN_ROPE_KV_BF16,
    RT_L3_FN_ROPE_KV_INT8,
    RT_L3_FN_ROPE_KV_FP8,
    RT_L3_FN_SWIGLU_BF16,
    RT_L3_NFN
};
#define RT_L3_CTA_ROWS 128u
#define RT_L3_MAX_M 64u
#define RT_L3_MAX_STEP_B 1024u
#define RT_L3_MAX_SPLITS 65535u /* splits is the launch's grid.y */

#define RT_L3_ERR(code, ...) do { \
        if (errcode) snprintf(errcode, 64, "%s", code); \
        if (errbuf && errsz > 0) snprintf(errbuf, errsz, __VA_ARGS__); \
    } while (0)

static bool rt_l3_supported(const RtState *st) {
    int arch = 0;
    return st->is_cuda && st->cu.loaded && !st->cu.is_mock && strncmp(st->sm_arch, "sm_", 3) == 0 &&
           rt_parse_int(st->sm_arch + 3, &arch) && arch >= 80;
}

static bool rt_l3_ensure_module(RtState *st, char *errcode, char *errbuf, size_t errsz) {
    if (st->cu.l3_mod) return true;
    if (st->cu.is_capturing) {
        RT_L3_ERR("ERR_CAPTURE", "run L3_PREPARE before CUDA Graph capture");
        return false;
    }
#ifndef ALIEN_ML_HAVE_GENERATED_PTX
    RT_L3_ERR("ERR_NO_CUDA", "llama3 built without generated PTX overlay");
    return false;
#else
    CUmodule mod = NULL;
    CUresult r = st->cu.cuModuleLoadDataEx(&mod, RT_L3_PTX, 0, NULL, NULL);
    if (r != CUDA_SUCCESS) {
        RT_L3_ERR("ERR_CUDA", "cuModuleLoadDataEx(llama3) failed: %d", r);
        return false;
    }
    static const char *const names[RT_L3_NFN] = {
        "l3_w4_gemv_m1", "l3_w4_gemm_m16", "l3_w4_gemm_m32", "l3_w4_gemm_m64",
        "l3_w4_gemm_m64_fast", "l3_w4_gemm_sk_m64_fast",
        "l3_w4_dequant", "l3_step_prep", "l3_randn",
        "l3_add_rmsnorm_bf16", "l3_rope_kv_write_bf16", "l3_rope_kv_write_int8",
        "l3_rope_kv_write_fp8", "l3_swiglu_fused_bf16"
    };
    CUfunction fn[RT_L3_NFN];
    for (int i = 0; i < RT_L3_NFN; ++i) {
        if (st->cu.cuModuleGetFunction(&fn[i], mod, names[i]) != CUDA_SUCCESS) {
            st->cu.cuModuleUnload(mod);
            RT_L3_ERR("ERR_CUDA", "cuModuleGetFunction(%s) failed", names[i]);
            return false;
        }
    }
    /* Opt into max SMEM carveout (164 KB on A100) so 3-stage m64_fast / sk_m64_fast (48KB) hit full 2 CTAs/SM. */
    typedef CUresult (*RtL3SetAttrFn)(CUfunction, int, int);
    RtL3SetAttrFn set_attr = NULL;
    if (st->cu.dl_handle) {
        void *sym = dlsym(st->cu.dl_handle, "cuFuncSetAttribute");
        memcpy(&set_attr, &sym, sizeof(set_attr));
    }
    if (set_attr) {
        /* ONLY 3-stage 48KB m64_fast / sk_m64_fast need 100% SMEM carveout; keeping default carveout on
         * m16/m32/sk_m16 preserves their 128KB L1 cache (saves ~170us on B=1 and ~300us on B=8!). */
        (void)set_attr(fn[RT_L3_FN_GEMM_M64_FAST], 9 /* CU_FUNC_ATTRIBUTE_PREFERRED_SHARED_MEMORY_CARVEOUT */, 100);
        (void)set_attr(fn[RT_L3_FN_GEMM_SK_M64_FAST], 9 /* CU_FUNC_ATTRIBUTE_PREFERRED_SHARED_MEMORY_CARVEOUT */, 100);
    }
    memcpy(st->cu.l3_fn, fn, sizeof(fn));
    st->cu.l3_mod = mod;
    return true;
#endif
}

/* Resolves a handle token to a live CUDA slot (or NULL for "0" when optional). */
static bool rt_l3_slot(RtState *st, const char *tok, bool optional, RtSlot **out) {
    uint64_t h = 0;
    *out = NULL;
    if (!rt_parse_u64(tok, &h)) return false;
    if (h == 0) return optional;
    RtSlot *s = rt_lookup_handle(st, h);
    if (!s || !s->is_cuda || !s->dev_ptr) return false;
    *out = s;
    return true;
}

static bool rt_l3_fits(const RtSlot *s, RtDtype dt, uint64_t numel) {
    return s && s->dtype == dt && (uint64_t)s->numel >= numel;
}

/* Byte ranges [a, a+an) and [b, b+bn) overlap. */
static bool rt_l3_overlap(const RtSlot *a, const RtSlot *b) {
    if (!a || !b) return false;
    CUdeviceptr a0 = a->dev_ptr, a1 = a->dev_ptr + a->nbytes, b0 = b->dev_ptr, b1 = b->dev_ptr + b->nbytes;
    return a0 < b1 && b0 < a1;
}

static int rt_l3_launch(RtState *st, int fn, unsigned gx, unsigned gy, unsigned bx, void **params,
                        char *errcode, char *errbuf, size_t errsz) {
    CUresult r = st->cu.cuLaunchKernel(st->cu.l3_fn[fn], gx, gy, 1u, bx, 1u, 1u, 0u, st->cu.stream, params, NULL);
    if (r != CUDA_SUCCESS) {
        RT_L3_ERR("ERR_CUDA", "llama3 kernel %d launch failed: %d", fn, r);
        return -1;
    }
    st->cuda_launches++;
    return 1;
}

/* Default K split for L3_W4_GEMM (N_cta=128):
 *   - M==1: l3_w4_gemv_m1 (sp=1, 8 CTAs/SM = 8*SMs/wave) when N/8 fills waves cleanly; on N=8192 wave-tails
 *     (1024 CTAs = 1.185 waves) with K>=6144 or underfilled small-N with K>=8192, route to wave-aligned
 *     split-K l3_w4_gemm_m16 (4 CTAs/SM = 4*SMs/wave) for +22-49% higher HBM2e bandwidth!
 *   - 2<=M<=16: l3_w4_gemm_m16 (4 CTAs/SM = 4*SMs/wave), picking wave-aligned splits (<=4*SMs or <=8*SMs)
 *     to avoid tiny wave-tail overhangs on 70B & TP=4 shapes while preserving 8B throughput.
 *   - 17<=M<=64: l3_w4_gemm_m32 (3 CTAs/SM) / m64 (2 CTAs/SM), targeting ~2 waves with 70B large-K scaling. */
static uint32_t rt_l3_default_splits(RtState *st, uint32_t M, uint32_t N, uint32_t K) {
    uint32_t ctas = (N + RT_L3_CTA_ROWS - 1u) / RT_L3_CTA_ROWS;
    uint32_t groups = K / 128u;
    uint32_t sms = (uint32_t)rt_pa_query_sms(st);
    uint32_t sp = 1u;
    if (M == 1u) {
        uint32_t tiles = N >> 3;
        uint32_t w8 = 8u * sms;
        uint32_t w4 = 4u * sms;
        bool n8k_tail = (tiles > w8 && tiles < 12u * sms && groups >= 48u);
        bool small_deep = (tiles <= 512u && groups >= 64u);
        if (n8k_tail || small_deep) {
            if (groups >= 128u && ctas <= 64u) {
                sp = 12u;
            } else {
                sp = (ctas < w4) ? (w4 / ctas) : 1u;
                if (sp < 2u) sp = 2u;
            }
            uint32_t maxsp = groups / 4u;
            if (maxsp < 1u) maxsp = 1u;
            if (sp > maxsp) sp = maxsp;
            if (sp > 16u) sp = 16u;
        }
        return sp ? sp : 1u;
    }
    if (M <= 16u) {
        uint32_t w4 = 4u * sms;
        if (groups >= 48u) {
            /* 70B / TP=4 large-K projections (K >= 6144): fill 1 full wave (4*SMs) or 2 waves (8*SMs) */
            if (ctas <= 64u) {
                sp = (groups >= 128u) ? ((M <= 8u) ? 6u : 10u) : (w4 / ctas);
            } else if (ctas <= 2u * sms) {
                sp = (M <= 8u) ? 8u : 6u;
            } else if (ctas < 3u * sms) {
                sp = 4u;
            } else {
                sp = 1u;
            }
        } else {
            /* 8B / short-K projections (K <= 4096): preserve Cycle 8 wave balance + exact G=16 sp=4 for TP4-o */
            uint32_t target = (7u * sms) / 4u;
            if (ctas < target) {
                sp = (target + ctas - 1u) / ctas;
                if (groups == 16u && ctas == 64u) sp = 4u;
            } else {
                uint32_t wave2 = 2u * sms;
                uint32_t rem = wave2 ? (ctas % wave2) : 0u;
                sp = (ctas >= wave2 && rem > 0u && rem < (sms / 2u) && groups >= 16u) ? (groups >= 32u ? 3u : 2u) : 1u;
            }
        }
        uint32_t maxsp = (groups >= 16u) ? (groups / 4u) : (groups / 2u > 0 ? groups / 2u : 1u);
        if (maxsp < 1u) maxsp = 1u;
        if (sp > maxsp) sp = maxsp;
    } else {
        uint32_t target = (7u * sms) / 4u;
        if (ctas < target) {
            sp = (target + ctas - 1u) / ctas;
            if (groups == 16u && ctas == 64u) sp = 4u;
            if (M <= 32u && groups >= 128u && ctas <= 64u && sp < 8u) sp = 8u;
            if (M <= 32u && groups >= 48u && ctas > 64u && ctas <= 2u * sms && sp < 4u) sp = 4u;
        } else {
            uint32_t wave2 = 2u * sms;
            uint32_t rem = wave2 ? (ctas % wave2) : 0u;
            if (M <= 32u && groups >= 48u && ctas >= wave2 && ctas < 3u * sms) sp = 4u;
            else sp = (ctas >= wave2 && rem > 0u && rem < (sms / 2u) && groups >= 16u) ? 2u : 1u;
        }
        uint32_t maxsp = groups / 2u > 0 ? groups / 2u : 1u;
        if (sp > maxsp) sp = maxsp;
    }
    if (sp > 16u) sp = 16u;
    return sp ? sp : 1u;
}

/* The split-K reducer requires zero arrival counters. Use a capturable memset so
 * replays also start clean without assuming what other verbs did with the slot. */
static bool rt_l3_sem_zero(RtState *st, CUdeviceptr p, size_t ctas) {
    return st->cu.cuMemsetD32Async &&
           st->cu.cuMemsetD32Async(p, 0u, ctas, st->cu.stream) == CUDA_SUCCESS;
}

/* L3_W4_GEMM x packed scales residual out ws sem M N K splits */
static int rt_l3_gemm(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *x, *pk, *sc, *res, *out, *ws, *sem;
    int M = 0, N = 0, K = 0, sp = 0;
    if (!rt_parse_int(a[7], &M) || !rt_parse_int(a[8], &N) || !rt_parse_int(a[9], &K) || !rt_parse_int(a[10], &sp) ||
        M < 1 || M > (int)RT_L3_MAX_M || N < 8 || N % 8 || K < 128 || K % 128 || sp < 0 || sp > K / 128 ||
        sp > (int)RT_L3_MAX_SPLITS) {
        RT_L3_ERR("ERR_INVALID_ARG", "L3_W4_GEMM requires 1 <= M <= 64, N %% 8 == 0, K %% 128 == 0, "
                  "0 <= splits <= min(K/128, 65535)");
        return -1;
    }
    if (!rt_l3_slot(st, a[0], false, &x) || !rt_l3_slot(st, a[1], false, &pk) || !rt_l3_slot(st, a[2], false, &sc) ||
        !rt_l3_slot(st, a[3], true, &res) || !rt_l3_slot(st, a[4], false, &out) || !rt_l3_slot(st, a[5], true, &ws) ||
        !rt_l3_slot(st, a[6], true, &sem)) {
        RT_L3_ERR("ERR_STALE_HANDLE", "L3_W4_GEMM: invalid handle (residual, ws, sem may be 0)");
        return -1;
    }
    uint32_t m = (uint32_t)M, n = (uint32_t)N, k = (uint32_t)K;
    uint32_t splits = sp ? (uint32_t)sp : rt_l3_default_splits(st, m, n, k);
    uint64_t words = rt_w4t_packed_words(n, k);
    uint64_t ctas = (n + RT_L3_CTA_ROWS - 1u) / RT_L3_CTA_ROWS;
    /* Backwards-compatible fallback: if M==1 auto-split lacks ws/sem capacity, use splits=1 gemv_m1. */
    if (m == 1u && sp == 0 && splits > 1u &&
        (!rt_l3_fits(ws, DT_F32, (uint64_t)splits * n) ||
         !(rt_l3_fits(sem, DT_U32, ctas) || rt_l3_fits(sem, DT_I32, ctas)))) {
        splits = 1u;
    }
    /* Stream-K auto dispatch for wave-tail shapes (ctas > 2*SMs, e.g. gu=224 > 216) when M==64, N%128==0, !res, !out_f32:
     * 3-stage paired-HMMA Stream-K (l3_w4_gemm_sk_m64_fast, W=2*SMs, 0 spills sm_80 & sm_90, u32 overflow-free). */
    uint32_t sk_W = 0u;
    bool out_f32 = out->dtype == DT_F32;
    if (sp == 0 && !res && !out_f32 && m == 64u && (n & 127u) == 0u && ctas <= 1024u && k <= 32768u) {
        uint32_t sms = (uint32_t)rt_pa_query_sms(st);
        uint32_t w_base = 2u * sms;
        uint64_t rem = w_base ? (ctas % w_base) : 0u;
        bool has_tail = (ctas > w_base && rem > 0u && rem < sms);
        if (has_tail) {
            uint32_t w_use = w_base;
            uint64_t total_work = ctas * (uint64_t)(k / 128u);
            if (total_work < (uint64_t)w_use) w_use = (uint32_t)total_work;
            uint64_t sk_ws = (uint64_t)2u * (uint64_t)w_use * (uint64_t)m * 128u;
            if (w_use >= 2u && rt_l3_fits(ws, DT_F32, sk_ws) &&
                (rt_l3_fits(sem, DT_U32, ctas) || rt_l3_fits(sem, DT_I32, ctas))) {
                sk_W = w_use;
            }
        }
    }
    if (!rt_l3_fits(x, DT_BF16, (uint64_t)m * k) || pk->dtype != DT_U32 || (uint64_t)pk->numel != words ||
        sc->dtype != DT_F32 || (uint64_t)sc->numel != (uint64_t)n * (k / 128u) ||
        (res && !rt_l3_fits(res, DT_BF16, (uint64_t)m * n)) ||
        !(out_f32 || out->dtype == DT_BF16) || (uint64_t)out->numel < (uint64_t)m * n ||
        (!sk_W && splits > 1u && (!rt_l3_fits(ws, DT_F32, (uint64_t)splits * m * n) ||
                                  !(rt_l3_fits(sem, DT_U32, ctas) || rt_l3_fits(sem, DT_I32, ctas))))) {
        RT_L3_ERR("ERR_INVALID_ARG", "L3_W4_GEMM: x bf16[M*K], packed u32[W4T words], scales f32[N*K/128], residual "
                  "bf16[M*N]|0, out bf16|f32[M*N], ws f32[splits*M*N] + sem u32|i32[ceil(N/128)] when splits > 1");
        return -1;
    }
    /* out may equal residual exactly (in-place residual add); every other overlap is rejected. */
    const RtSlot *ro[] = {x, pk, sc, ws, sem};
    for (size_t i = 0; i < sizeof(ro) / sizeof(ro[0]); ++i) {
        if (rt_l3_overlap(out, ro[i])) {
            RT_L3_ERR("ERR_INVALID_ARG", "L3_W4_GEMM: out overlaps an input or the workspace");
            return -1;
        }
    }
    bool ws_alias = false;
    if (sk_W || splits > 1u) {
        const RtSlot *in[] = {x, pk, sc, res};
        for (size_t i = 0; i < sizeof(in) / sizeof(in[0]); ++i)
            ws_alias = ws_alias || rt_l3_overlap(ws, in[i]) || rt_l3_overlap(sem, in[i]);
        ws_alias = ws_alias || rt_l3_overlap(ws, sem);
    }
    if ((res && res != out && rt_l3_overlap(out, res)) || ws_alias) {
        RT_L3_ERR("ERR_INVALID_ARG", "L3_W4_GEMM: residual/workspace aliasing is not allowed");
        return -1;
    }
    if (!rt_l3_ensure_module(st, errcode, errbuf, errsz)) return -1;
    /* The reducing CTA is elected by counting arrivals in sem (split-K and PTX C10's Stream-K kernel alike), so its
     * ctas counters must start at zero, including on a graph replay. */
    if ((splits > 1u || sk_W) && !rt_l3_sem_zero(st, sem->dev_ptr, (size_t)ctas)) {
        RT_L3_ERR("ERR_CUDA", "L3_W4_GEMM: zeroing the split-K counters failed");
        return -1;
    }
    CUdeviceptr px = x->dev_ptr, pp = pk->dev_ptr, ps = sc->dev_ptr, pr = res ? res->dev_ptr : 0, po = out->dev_ptr;
    uint32_t of = out_f32 ? 1u : 0u;
    if (m == 1u && splits == 1u) {
        void *params[] = {&px, &pp, &ps, &pr, &po, &n, &k, &of};
        return rt_l3_launch(st, RT_L3_FN_GEMV_M1, (unsigned)(n >> 3), 1u, 128u, params, errcode, errbuf, errsz);
    }
    if (sk_W) {
        CUdeviceptr pw = ws->dev_ptr, pm = sem->dev_ptr;
        void *params[] = {&px, &pp, &ps, &po, &pw, &pm, &n, &k, &sk_W};
        return rt_l3_launch(st, RT_L3_FN_GEMM_SK_M64_FAST, sk_W, 1u, 256u, params, errcode, errbuf, errsz);
    }
    if (m == 64u && !res && !out_f32 && (n & 127u) == 0u) {
        CUdeviceptr pw = splits > 1u ? ws->dev_ptr : 0, pm = splits > 1u ? sem->dev_ptr : 0;
        void *params[] = {&px, &pp, &ps, &po, &pw, &pm, &n, &k, &splits};
        return rt_l3_launch(st, RT_L3_FN_GEMM_M64_FAST, (unsigned)ctas, splits, 256u, params, errcode, errbuf, errsz);
    }
    CUdeviceptr pw = splits > 1u ? ws->dev_ptr : 0, pm = splits > 1u ? sem->dev_ptr : 0;
    int fn = (m <= 16u) ? RT_L3_FN_GEMM_M16 : (m <= 32u ? RT_L3_FN_GEMM_M32 : RT_L3_FN_GEMM_M64);
    void *params[] = {&px, &pp, &ps, &pr, &po, &pw, &pm, &m, &n, &k, &of, &splits};
    return rt_l3_launch(st, fn, (unsigned)ctas, splits, 256u, params, errcode, errbuf, errsz);
}

/* persist-dist C6: pointer-level L3 W4A16 GEMM for engines that own their buffers (rt_cuda_llama3_tp4.h). Same kernel
 * choice as L3_W4_GEMM: M == 1 and splits == 1 -> l3_w4_gemv_m1, else l3_w4_gemm_m16/m32/m64 with grid.y = splits.
 * The caller guarantees the L3_W4_GEMM contract (W4T packed layout, f32 scales [N, K/128], 1 <= M <= 64,
 * N % 8 == 0, K % 128 == 0, no aliasing) and, when splits > 1, ws f32[splits*M*N] plus a zeroed, self-resetting
 * sem u32[ceil(N/128)] that no concurrently running kernel shares. Capture-safe once rt_l3_ensure_module ran. */
static int rt_l3_w4_linear_ptr(RtState *st, CUdeviceptr x, CUdeviceptr packed, CUdeviceptr scales,
                               CUdeviceptr residual, CUdeviceptr out, CUdeviceptr ws, CUdeviceptr sem,
                               uint32_t m, uint32_t n, uint32_t k, uint32_t splits,
                               char *errcode, char *errbuf, size_t errsz) {
    if (m < 1u || m > RT_L3_MAX_M || n < 8u || n % 8u || k < 128u || k % 128u || splits < 1u || splits > k / 128u ||
        (splits > 1u && (!ws || !sem))) {
        RT_L3_ERR("ERR_INVALID_ARG", "L3 W4 linear: bad shape or split (M %u N %u K %u splits %u)", m, n, k, splits);
        return -1;
    }
    if (!st->cu.l3_mod && !rt_l3_ensure_module(st, errcode, errbuf, errsz)) return -1;
    uint32_t of = 0u;
    if (m == 1u && splits == 1u) {
        void *params[] = {&x, &packed, &scales, &residual, &out, &n, &k, &of};
        return rt_l3_launch(st, RT_L3_FN_GEMV_M1, n >> 3, 1u, 128u, params, errcode, errbuf, errsz);
    }
    CUdeviceptr pw = splits > 1u ? ws : 0, pm = splits > 1u ? sem : 0;
    int fn = (m <= 16u) ? RT_L3_FN_GEMM_M16 : (m <= 32u ? RT_L3_FN_GEMM_M32 : RT_L3_FN_GEMM_M64);
    unsigned ctas = (unsigned)((n + RT_L3_CTA_ROWS - 1u) / RT_L3_CTA_ROWS);
    void *params[] = {&x, &packed, &scales, &residual, &out, &pw, &pm, &m, &n, &k, &of, &splits};
    return rt_l3_launch(st, fn, ctas, splits, 256u, params, errcode, errbuf, errsz);
}

/* L3_W4_DEQUANT packed scales out N K */
static int rt_l3_dequant(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *pk, *sc, *out;
    int N = 0, K = 0;
    if (!rt_parse_int(a[3], &N) || !rt_parse_int(a[4], &K) || N < 8 || N % 8 || K < 128 || K % 128 ||
        !rt_l3_slot(st, a[0], false, &pk) || !rt_l3_slot(st, a[1], false, &sc) || !rt_l3_slot(st, a[2], false, &out)) {
        RT_L3_ERR("ERR_INVALID_ARG", "L3_W4_DEQUANT expects packed scales out N K (N %% 8 == 0, K %% 128 == 0)");
        return -1;
    }
    uint32_t n = (uint32_t)N, k = (uint32_t)K;
    if (pk->dtype != DT_U32 || (uint64_t)pk->numel != rt_w4t_packed_words(n, k) || sc->dtype != DT_F32 ||
        (uint64_t)sc->numel != (uint64_t)n * (k / 128u) || !rt_l3_fits(out, DT_BF16, (uint64_t)n * k) ||
        rt_l3_overlap(out, pk) || rt_l3_overlap(out, sc)) {
        RT_L3_ERR("ERR_INVALID_ARG", "L3_W4_DEQUANT: packed u32[W4T words], scales f32[N*K/128], distinct out bf16[N*K]");
        return -1;
    }
    if (!rt_l3_ensure_module(st, errcode, errbuf, errsz)) return -1;
    uint64_t threads = (uint64_t)(n / 8u) * (k / 128u) * 32u;
    CUdeviceptr pp = pk->dev_ptr, ps = sc->dev_ptr, po = out->dev_ptr;
    void *params[] = {&pp, &ps, &po, &n, &k};
    return rt_l3_launch(st, RT_L3_FN_DEQUANT, (unsigned)((threads + 255u) / 256u), 1u, 256u, params, errcode, errbuf, errsz);
}

/* L3_STEP_PREP ctx bt ids hist pos slots attn cos_tab sin_tab cos_rows sin_rows B mbps H err */
static int rt_l3_step(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *ctx, *bt, *ids, *hist, *pos, *slots, *attn, *ct, *stb, *cr, *sr, *err;
    int B = 0, mbps = 0, H = 0;
    if (!rt_parse_int(a[11], &B) || !rt_parse_int(a[12], &mbps) || !rt_parse_int(a[13], &H) ||
        B < 1 || B > (int)RT_L3_MAX_STEP_B || mbps < 1 || mbps > (1 << 24) || H < 0) {
        RT_L3_ERR("ERR_INVALID_ARG", "L3_STEP_PREP requires 1 <= B <= 1024, mbps >= 1, H >= 0");
        return -1;
    }
    if (!rt_l3_slot(st, a[0], false, &ctx) || !rt_l3_slot(st, a[1], false, &bt) || !rt_l3_slot(st, a[2], false, &ids) ||
        !rt_l3_slot(st, a[3], true, &hist) || !rt_l3_slot(st, a[4], false, &pos) || !rt_l3_slot(st, a[5], false, &slots) ||
        !rt_l3_slot(st, a[6], false, &attn) || !rt_l3_slot(st, a[7], false, &ct) || !rt_l3_slot(st, a[8], false, &stb) ||
        !rt_l3_slot(st, a[9], false, &cr) || !rt_l3_slot(st, a[10], false, &sr) || !rt_l3_slot(st, a[14], false, &err)) {
        RT_L3_ERR("ERR_STALE_HANDLE", "L3_STEP_PREP: invalid handle (hist may be 0)");
        return -1;
    }
    uint32_t b = (uint32_t)B, mb = (uint32_t)mbps, h = hist ? (uint32_t)H : 0u;
    if (ct->dtype != DT_F32 || stb->dtype != DT_F32 || ct->numel != stb->numel || cr->dtype != DT_F32 ||
        cr->numel != sr->numel || sr->dtype != DT_F32 || cr->numel % b != 0 || cr->numel / b < 1 ||
        ct->numel % (cr->numel / b) != 0 || ct->numel < cr->numel / b ||
        (uint64_t)cr->numel > (uint64_t)(UINT32_MAX - 1024u)) { /* keep l3_step_prep's u32 i += 1024u loop wrap-free */
        RT_L3_ERR("ERR_INVALID_ARG", "L3_STEP_PREP: cos/sin tables f32[P*half] and rows f32[B*half]");
        return -1;
    }
    uint32_t half = (uint32_t)(cr->numel / b);
    uint64_t P = (uint64_t)ct->numel / half;
    if (P > 0x7fffffffULL) P = 0x7fffffffULL;
    uint32_t p32 = (uint32_t)P;
    if (!rt_l3_fits(ctx, DT_I32, b) || !rt_l3_fits(bt, DT_I32, (uint64_t)b * mb) || !rt_l3_fits(ids, DT_I32, b) ||
        (hist && !rt_l3_fits(hist, DT_I32, (uint64_t)b * h)) || !rt_l3_fits(pos, DT_I32, b) ||
        !rt_l3_fits(slots, DT_I32, b) || !rt_l3_fits(attn, DT_I32, b) || !(rt_l3_fits(err, DT_U32, 1) || rt_l3_fits(err, DT_I32, 1))) {
        RT_L3_ERR("ERR_INVALID_ARG", "L3_STEP_PREP: i32 ctx/ids/pos/slots/attn[B], bt[B*mbps], hist[B*H], u32|i32 err[1]");
        return -1;
    }
    /* Every written buffer must be disjoint from every other argument (including the same handle passed twice). */
    const RtSlot *all[] = {ctx, bt, ids, hist, pos, slots, attn, ct, stb, cr, sr, err};
    const bool written[] = {true, false, false, true, true, true, true, false, false, true, true, true};
    for (size_t i = 0; i < sizeof(all) / sizeof(all[0]); ++i) {
        for (size_t j = 0; j < sizeof(all) / sizeof(all[0]); ++j) {
            if (i != j && (written[i] || written[j]) && all[i] && all[j] && rt_l3_overlap(all[i], all[j])) {
                RT_L3_ERR("ERR_INVALID_ARG", "L3_STEP_PREP: buffers must be distinct");
                return -1;
            }
        }
    }
    if (!rt_l3_ensure_module(st, errcode, errbuf, errsz)) return -1;
    CUdeviceptr p0 = ctx->dev_ptr, p1 = bt->dev_ptr, p2 = ids->dev_ptr, p3 = hist ? hist->dev_ptr : 0;
    CUdeviceptr p4 = pos->dev_ptr, p5 = slots->dev_ptr, p6 = attn->dev_ptr, p7 = ct->dev_ptr, p8 = stb->dev_ptr;
    CUdeviceptr p9 = cr->dev_ptr, p10 = sr->dev_ptr, p11 = err->dev_ptr;
    void *params[] = {&p0, &p1, &p2, &p3, &p4, &p5, &p6, &p7, &p8, &p9, &p10, &b, &mb, &h, &half, &p32, &p11};
    return rt_l3_launch(st, RT_L3_FN_STEP, 1u, 1u, 1024u, params, errcode, errbuf, errsz);
}

/* L3_ROPE_TABLE cos sin P half theta
 * L3_ROPE_TABLE_LLAMA3 cos sin P half theta factor low_freq high_freq orig_max_pos
 * Host libm f64 tables (exact Llama-3.1 smooth-frequency scaling when llama3_scale is true),
 * rounded once to f32, synchronous upload. */
static int rt_l3_rope_table_ex(RtState *st, char **a, bool llama3_scale, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *c, *s;
    int P = 0, half = 0, orig_max_pos = 0;
    char *end = NULL;
    double theta = strtod(a[4], &end);
    double factor = 1.0, low_freq = 1.0, high_freq = 4.0;
    if (!rt_parse_int(a[2], &P) || !rt_parse_int(a[3], &half) || P < 1 || half < 1 || half > 4096 ||
        !end || *end || !(theta > 1.0) || !isfinite(theta) || !rt_l3_slot(st, a[0], false, &c) ||
        !rt_l3_slot(st, a[1], false, &s) || c->dtype != DT_F32 || s->dtype != DT_F32 ||
        (uint64_t)c->numel != (uint64_t)P * (uint64_t)half || s->numel != c->numel || c == s) {
        RT_L3_ERR("ERR_INVALID_ARG", "L3_ROPE_TABLE expects cos sin f32[P*half] P half theta>1");
        return -1;
    }
    if (llama3_scale) {
        char *ef = NULL, *el = NULL, *eh = NULL;
        factor = strtod(a[5], &ef);
        low_freq = strtod(a[6], &el);
        high_freq = strtod(a[7], &eh);
        if (!ef || *ef || !el || *el || !eh || *eh || !rt_parse_int(a[8], &orig_max_pos) ||
            !isfinite(factor) || !(factor >= 1.0) || !isfinite(low_freq) || !(low_freq > 0.0) ||
            !isfinite(high_freq) || !(high_freq > low_freq) || orig_max_pos < 1) {
            RT_L3_ERR("ERR_INVALID_ARG",
                      "L3_ROPE_TABLE_LLAMA3 expects factor>=1 low_freq>0 high_freq>low_freq orig_max_pos>=1");
            return -1;
        }
    }
    if (st->cu.is_capturing) {
        RT_L3_ERR("ERR_CAPTURE", "L3_ROPE_TABLE uploads synchronously; build tables before capture");
        return -1;
    }
    size_t n = (size_t)P * (size_t)half;
    float *hc = (float *)malloc(n * sizeof(float)), *hs = (float *)malloc(n * sizeof(float));
    double *inv = (double *)malloc((size_t)half * sizeof(double));
    if (!hc || !hs || !inv) {
        free(hc); free(hs); free(inv);
        RT_L3_ERR("ERR_OOM", "L3_ROPE_TABLE host buffers");
        return -1;
    }
    const double two_pi = 6.283185307179586476925286766559005768;
    double low_wavelen = llama3_scale ? (double)orig_max_pos / low_freq : 0.0;
    double high_wavelen = llama3_scale ? (double)orig_max_pos / high_freq : 0.0;
    for (int j = 0; j < half; ++j) {
        double f = pow(theta, -(double)(2 * j) / (double)(2 * half));
        if (llama3_scale && factor > 1.0) {
            double wavelen = two_pi / f;
            if (wavelen > low_wavelen) {
                f = f / factor;
            } else if (wavelen >= high_wavelen) {
                double smooth = ((double)orig_max_pos / wavelen - low_freq) / (high_freq - low_freq);
                f = (1.0 - smooth) * (f / factor) + smooth * f;
            }
        }
        inv[j] = f;
    }
    for (int p = 0; p < P; ++p) {
        for (int j = 0; j < half; ++j) {
            double ang = (double)p * inv[j];
            hc[(size_t)p * half + j] = (float)cos(ang);
            hs[(size_t)p * half + j] = (float)sin(ang);
        }
    }
    /* Stream-ordered copies, then a stream sync: the session stream may be a non-blocking side stream. */
    bool ok = st->cu.cuMemcpyHtoDAsync_v2 &&
              st->cu.cuMemcpyHtoDAsync_v2(c->dev_ptr, hc, n * 4u, st->cu.stream) == CUDA_SUCCESS &&
              st->cu.cuMemcpyHtoDAsync_v2(s->dev_ptr, hs, n * 4u, st->cu.stream) == CUDA_SUCCESS;
    CUresult sr = ok ? rt_cuda_sync(st) : CUDA_SUCCESS;
    free(hc); free(hs); free(inv);
    /* A bounded comm-join wait expired (streams drained, groups aborted): not a fault (persist-asan C5 review). */
    if (ok && sr == RT_CUDA_ERROR_DIST_TIMEOUT && !st->poisoned) {
        RT_L3_ERR("ERR_DIST_TIMEOUT", "L3_ROPE_TABLE: host sync behind a comm join timed out");
        return -1;
    }
    if (!ok || sr != CUDA_SUCCESS) {
        st->poisoned = true;
        RT_L3_ERR("ERR_SESSION_POISONED", "L3_ROPE_TABLE upload failed");
        return -1;
    }
    return 1;
}

/* L3_RANDN out seed stream mean std: deterministic Philox Box-Muller fill of an f32/bf16 slot. */
static int rt_l3_randn(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *o;
    uint64_t seed = 0, stream = 0;
    char *e1 = NULL, *e2 = NULL;
    double mean = strtod(a[3], &e1), sd = strtod(a[4], &e2);
    if (!rt_l3_slot(st, a[0], false, &o) || !rt_parse_u64(a[1], &seed) || !rt_parse_u64(a[2], &stream) ||
        stream > 0xffffffffULL || !e1 || *e1 || !e2 || *e2 || !isfinite(mean) || !isfinite(sd) ||
        fabs(mean) > (double)FLT_MAX || fabs(sd) > (double)FLT_MAX || /* both are rounded to f32 for the kernel */
        (o->dtype != DT_F32 && o->dtype != DT_BF16)) {
        RT_L3_ERR("ERR_INVALID_ARG", "L3_RANDN expects out(f32|bf16) seed stream mean std");
        return -1;
    }
    if (!rt_l3_ensure_module(st, errcode, errbuf, errsz)) return -1;
    if (o->numel == 0) return 1;
    CUdeviceptr po = o->dev_ptr;
    uint64_t n = (uint64_t)o->numel;
    uint32_t bf = o->dtype == DT_BF16 ? 1u : 0u, slo = (uint32_t)seed, shi = (uint32_t)(seed >> 32), s32 = (uint32_t)stream;
    float fm = (float)mean, fs = (float)sd;
    void *params[] = {&po, &n, &bf, &slo, &shi, &s32, &fm, &fs};
    uint64_t quads = (n + 3u) / 4u;
    uint64_t gx = (quads + 255u) / 256u;
    if (gx > 65535u) gx = 65535u;
    return rt_l3_launch(st, RT_L3_FN_RANDN, (unsigned)gx, 1u, 256u, params, errcode, errbuf, errsz);
}

/* L3_COPY_I32 src dst dst_off n: stream-ordered copy of n i32 elements from the start of src into dst at element
 * offset dst_off (per-slot rows of history / table buffers without re-uploading the whole buffer). */
static int rt_l3_copy_i32(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *src, *dst;
    uint64_t off = 0, n = 0;
    if (!rt_l3_slot(st, a[0], false, &src) || !rt_l3_slot(st, a[1], false, &dst) || !rt_parse_u64(a[2], &off) ||
        !rt_parse_u64(a[3], &n) || src->dtype != DT_I32 || dst->dtype != DT_I32 || n > (uint64_t)src->numel ||
        off > (uint64_t)dst->numel || n > (uint64_t)dst->numel - off || src == dst || !st->cu.cuMemcpyDtoDAsync_v2) {
        RT_L3_ERR("ERR_INVALID_ARG", "L3_COPY_I32 expects distinct i32 src dst, dst_off and n within both slots");
        return -1;
    }
    if (n == 0) return 1;
    CUresult r = st->cu.cuMemcpyDtoDAsync_v2(dst->dev_ptr + (CUdeviceptr)(off * 4u), src->dev_ptr, (size_t)(n * 4u),
                                            st->cu.stream);
    if (r != CUDA_SUCCESS) {
        RT_L3_ERR("ERR_CUDA", "L3_COPY_I32 failed: %d", r);
        return -1;
    }
    return 1;
}

/* L3_TRIM_POOL: returns every cached free device block to the driver (outside capture) so a following
 * CGRAPH_END cannot pin freed engine buffers into the new graph. Payload: bytes released. */
static int rt_l3_trim(RtState *st, char *payload, size_t psz, char *errcode, char *errbuf, size_t errsz) {
    if (st->cu.is_capturing) {
        RT_L3_ERR("ERR_CAPTURE", "L3_TRIM_POOL is not allowed during CUDA Graph capture");
        return -1;
    }
    if (!rt_streams_drain_all(st, false)) {
        RT_L3_ERR(st->poisoned ? "ERR_SESSION_POISONED" : "ERR_DIST_TIMEOUT", "%s",
                  st->poisoned ? "stream sync before pool trim failed"
                               : "comm stream drain before pool trim timed out");
        return -1;
    }
    size_t bytes = st->cu_pool_bytes;
    for (int i = 0; i < st->cu_pool_len; ++i) {
        if (st->cu_pool[i].dev_ptr) (void)st->cu.cuMemFree_v2(st->cu_pool[i].dev_ptr);
    }
    st->cu_pool_len = 0;
    st->cu_pool_bytes = 0;
    snprintf(payload, psz, "%zu", bytes);
    return 1;
}

/* L3_ADD_RMSNORM_BF16 x delta w x_out y M D eps
 * Fused x_out = x (+ delta); y = rmsnorm(x_out, w, eps) in one single-pass 128-bit kernel. */
static int rt_l3_add_rmsnorm_bf16(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *x, *delta, *w, *xout, *y;
    int M = 0, D = 0;
    char *end = NULL;
    double eps = strtod(a[7], &end);
    if (!rt_parse_int(a[5], &M) || !rt_parse_int(a[6], &D) || M < 1 || D < 1 || M > (1 << 24) || D > (1 << 24) ||
        !end || *end || !isfinite(eps) || eps < 0.0 ||
        !rt_l3_slot(st, a[0], false, &x) || !rt_l3_slot(st, a[1], true, &delta) || !rt_l3_slot(st, a[2], true, &w) ||
        !rt_l3_slot(st, a[3], true, &xout) || !rt_l3_slot(st, a[4], false, &y)) {
        RT_L3_ERR("ERR_INVALID_ARG", "L3_ADD_RMSNORM_BF16 expects x delta|0 w|0 x_out|0 y M D eps>=0");
        return -1;
    }
    uint64_t md = (uint64_t)(uint32_t)M * (uint64_t)(uint32_t)D;
    if (!rt_l3_fits(x, DT_BF16, md) || (delta && !rt_l3_fits(delta, DT_BF16, md)) ||
        (w && !rt_l3_fits(w, DT_BF16, (uint64_t)(uint32_t)D)) ||
        (xout && !rt_l3_fits(xout, DT_BF16, md)) || !rt_l3_fits(y, DT_BF16, md)) {
        RT_L3_ERR("ERR_INVALID_ARG", "L3_ADD_RMSNORM_BF16: bf16 shape mismatch");
        return -1;
    }
    if (xout && ((xout != x && rt_l3_overlap(xout, x)) || (delta && xout != delta && rt_l3_overlap(xout, delta)) ||
                 rt_l3_overlap(xout, w) || rt_l3_overlap(xout, y))) {
        RT_L3_ERR("ERR_INVALID_ARG", "L3_ADD_RMSNORM_BF16: invalid x_out aliasing");
        return -1;
    }
    bool y_inplace_ok = (!delta && !xout && y == x);
    if ((!y_inplace_ok && rt_l3_overlap(y, x)) || rt_l3_overlap(y, delta) || rt_l3_overlap(y, w)) {
        RT_L3_ERR("ERR_INVALID_ARG", "L3_ADD_RMSNORM_BF16: invalid y aliasing");
        return -1;
    }
    if (!rt_l3_ensure_module(st, errcode, errbuf, errsz)) return -1;
    CUdeviceptr px = x->dev_ptr, pd = delta ? delta->dev_ptr : 0, pw = w ? w->dev_ptr : 0;
    CUdeviceptr pxo = xout ? xout->dev_ptr : 0, py = y->dev_ptr;
    uint32_t m = (uint32_t)M, d = (uint32_t)D;
    float feps = (float)eps;
    void *params[] = {&px, &pd, &pw, &pxo, &py, &m, &d, &feps};
    return rt_l3_launch(st, RT_L3_FN_ADD_RMSNORM_BF16, m, 1u, 256u, params, errcode, errbuf, errsz);
}

/* L3_ROPE_KV_WRITE_BF16 qkv cos_rows sin_rows slots q_out k_cache v_cache B Hq Hkv D bs */
static int rt_l3_rope_kv_write_bf16(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *qkv, *cr, *sr, *slots, *qo, *kc, *vc;
    int B = 0, Hq = 0, Hkv = 0, D = 0, bs = 0;
    if (!rt_parse_int(a[7], &B) || !rt_parse_int(a[8], &Hq) || !rt_parse_int(a[9], &Hkv) ||
        !rt_parse_int(a[10], &D) || !rt_parse_int(a[11], &bs) ||
        B < 1 || Hq < 1 || Hkv < 1 || D < 2 || (D & 1) || bs < 1 ||
        B > (1 << 20) || Hq > 1024 || Hkv > 1024 || D > 4096 || bs > 1024 ||
        !rt_l3_slot(st, a[0], false, &qkv) || !rt_l3_slot(st, a[1], false, &cr) || !rt_l3_slot(st, a[2], false, &sr) ||
        !rt_l3_slot(st, a[3], false, &slots) || !rt_l3_slot(st, a[4], false, &qo) ||
        !rt_l3_slot(st, a[5], false, &kc) || !rt_l3_slot(st, a[6], false, &vc)) {
        RT_L3_ERR("ERR_INVALID_ARG", "L3_ROPE_KV_WRITE_BF16 expects qkv cos sin slots q_out kc vc B Hq Hkv D bs");
        return -1;
    }
    uint64_t nheads = (uint64_t)(uint32_t)Hq + 2u * (uint64_t)(uint32_t)Hkv;
    uint64_t blk_elems = (uint64_t)(uint32_t)Hkv * (uint64_t)(uint32_t)bs * (uint64_t)(uint32_t)D;
    if (!rt_l3_fits(qkv, DT_BF16, (uint64_t)(uint32_t)B * nheads * (uint64_t)(uint32_t)D) ||
        !rt_l3_fits(cr, DT_F32, (uint64_t)(uint32_t)B * (uint64_t)(uint32_t)(D / 2)) ||
        !rt_l3_fits(sr, DT_F32, (uint64_t)(uint32_t)B * (uint64_t)(uint32_t)(D / 2)) ||
        !rt_l3_fits(slots, DT_I32, (uint64_t)(uint32_t)B) ||
        !rt_l3_fits(qo, DT_BF16, (uint64_t)(uint32_t)B * (uint64_t)(uint32_t)Hq * (uint64_t)(uint32_t)D) ||
        kc->dtype != DT_BF16 || vc->dtype != DT_BF16 || kc->numel != vc->numel ||
        kc->numel == 0 || ((uint64_t)kc->numel % blk_elems) != 0) {
        RT_L3_ERR("ERR_INVALID_ARG", "L3_ROPE_KV_WRITE_BF16: dtype or shape mismatch");
        return -1;
    }
    uint64_t nblocks = (uint64_t)kc->numel / blk_elems;
    uint64_t nslots64 = nblocks * (uint64_t)(uint32_t)bs;
    if (nslots64 > 0x7fffffffULL) {
        RT_L3_ERR("ERR_INVALID_ARG", "L3_ROPE_KV_WRITE_BF16: cache slot count overflow");
        return -1;
    }
    const RtSlot *outs[] = {qo, kc, vc};
    const RtSlot *ins[] = {qkv, cr, sr, slots};
    for (size_t i = 0; i < 3; ++i) {
        for (size_t j = i + 1; j < 3; ++j) {
            if (rt_l3_overlap(outs[i], outs[j])) {
                RT_L3_ERR("ERR_INVALID_ARG", "L3_ROPE_KV_WRITE_BF16: outputs must be distinct");
                return -1;
            }
        }
        for (size_t j = 0; j < 4; ++j) {
            if (rt_l3_overlap(outs[i], ins[j])) {
                RT_L3_ERR("ERR_INVALID_ARG", "L3_ROPE_KV_WRITE_BF16: outputs must not overlap inputs");
                return -1;
            }
        }
    }
    if (!rt_l3_ensure_module(st, errcode, errbuf, errsz)) return -1;
    CUdeviceptr pqkv = qkv->dev_ptr, pcr = cr->dev_ptr, psr = sr->dev_ptr, psl = slots->dev_ptr;
    CUdeviceptr pqo = qo->dev_ptr, pkc = kc->dev_ptr, pvc = vc->dev_ptr;
    uint32_t ub = (uint32_t)B, uhq = (uint32_t)Hq, uhkv = (uint32_t)Hkv, ud = (uint32_t)D;
    uint32_t ubs = (uint32_t)bs, unslots = (uint32_t)nslots64;
    uint64_t warps = (uint64_t)ub * nheads;
    unsigned gx = (unsigned)((warps + 3u) / 4u);
    void *params[] = {&pqkv, &pcr, &psr, &psl, &pqo, &pkc, &pvc, &ub, &uhq, &uhkv, &ud, &ubs, &unslots};
    return rt_l3_launch(st, RT_L3_FN_ROPE_KV_BF16, gx, 1u, 128u, params, errcode, errbuf, errsz);
}

/* L3_ROPE_KV_WRITE_{INT8,FP8} qkv cos_rows sin_rows slots q_out kc vc ks vs B Hq Hkv D bs */
static int rt_l3_rope_kv_write_quant(RtState *st, bool is_fp8, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *qkv, *cr, *sr, *slots, *qo, *kc, *vc, *ks, *vs;
    int B = 0, Hq = 0, Hkv = 0, D = 0, bs = 0;
    if (!rt_parse_int(a[9], &B) || !rt_parse_int(a[10], &Hq) || !rt_parse_int(a[11], &Hkv) ||
        !rt_parse_int(a[12], &D) || !rt_parse_int(a[13], &bs) ||
        B < 1 || Hq < 1 || Hkv < 1 || (D != 64 && D != 128) || bs < 1 ||
        B > (1 << 20) || Hq > 1024 || Hkv > 1024 || bs > 1024 ||
        !rt_l3_slot(st, a[0], false, &qkv) || !rt_l3_slot(st, a[1], false, &cr) || !rt_l3_slot(st, a[2], false, &sr) ||
        !rt_l3_slot(st, a[3], false, &slots) || !rt_l3_slot(st, a[4], false, &qo) ||
        !rt_l3_slot(st, a[5], false, &kc) || !rt_l3_slot(st, a[6], false, &vc) ||
        !rt_l3_slot(st, a[7], false, &ks) || !rt_l3_slot(st, a[8], false, &vs)) {
        RT_L3_ERR("ERR_INVALID_ARG", "L3_ROPE_KV_WRITE_{INT8,FP8} expects qkv cos sin slots q_out kc vc ks vs B Hq Hkv D(64|128) bs");
        return -1;
    }
    uint64_t nheads = (uint64_t)(uint32_t)Hq + 2u * (uint64_t)(uint32_t)Hkv;
    uint64_t blk_elems = (uint64_t)(uint32_t)Hkv * (uint64_t)(uint32_t)bs * (uint64_t)(uint32_t)D;
    if (!rt_l3_fits(qkv, DT_BF16, (uint64_t)(uint32_t)B * nheads * (uint64_t)(uint32_t)D) ||
        !rt_l3_fits(cr, DT_F32, (uint64_t)(uint32_t)B * (uint64_t)(uint32_t)(D / 2)) ||
        !rt_l3_fits(sr, DT_F32, (uint64_t)(uint32_t)B * (uint64_t)(uint32_t)(D / 2)) ||
        !rt_l3_fits(slots, DT_I32, (uint64_t)(uint32_t)B) ||
        !rt_l3_fits(qo, DT_BF16, (uint64_t)(uint32_t)B * (uint64_t)(uint32_t)Hq * (uint64_t)(uint32_t)D) ||
        kc->dtype != DT_U8 || vc->dtype != DT_U8 || kc->numel != vc->numel ||
        kc->numel == 0 || ((uint64_t)kc->numel % blk_elems) != 0 ||
        ks->dtype != vs->dtype || (ks->dtype != DT_F16 && ks->dtype != DT_F32)) {
        RT_L3_ERR("ERR_INVALID_ARG", "L3_ROPE_KV_WRITE_{INT8,FP8}: dtype or shape mismatch");
        return -1;
    }
    uint64_t nblocks = (uint64_t)kc->numel / blk_elems;
    uint64_t sc_need = nblocks * (uint64_t)(uint32_t)Hkv * (uint64_t)(uint32_t)bs;
    uint64_t nslots64 = nblocks * (uint64_t)(uint32_t)bs;
    if ((uint64_t)ks->numel != sc_need || (uint64_t)vs->numel != sc_need || nslots64 > 0x7fffffffULL) {
        RT_L3_ERR("ERR_INVALID_ARG", "L3_ROPE_KV_WRITE_{INT8,FP8}: scale shape mismatch or slot overflow");
        return -1;
    }
    const RtSlot *outs[] = {qo, kc, vc, ks, vs};
    const RtSlot *ins[] = {qkv, cr, sr, slots};
    for (size_t i = 0; i < 5; ++i) {
        for (size_t j = i + 1; j < 5; ++j) {
            if (rt_l3_overlap(outs[i], outs[j])) {
                RT_L3_ERR("ERR_INVALID_ARG", "L3_ROPE_KV_WRITE_{INT8,FP8}: outputs must be distinct");
                return -1;
            }
        }
        for (size_t j = 0; j < 4; ++j) {
            if (rt_l3_overlap(outs[i], ins[j])) {
                RT_L3_ERR("ERR_INVALID_ARG", "L3_ROPE_KV_WRITE_{INT8,FP8}: outputs must not overlap inputs");
                return -1;
            }
        }
    }
    if (!rt_l3_ensure_module(st, errcode, errbuf, errsz)) return -1;
    CUdeviceptr pqkv = qkv->dev_ptr, pcr = cr->dev_ptr, psr = sr->dev_ptr, psl = slots->dev_ptr;
    CUdeviceptr pqo = qo->dev_ptr, pkc = kc->dev_ptr, pvc = vc->dev_ptr, pks = ks->dev_ptr, pvs = vs->dev_ptr;
    uint32_t ub = (uint32_t)B, uhq = (uint32_t)Hq, uhkv = (uint32_t)Hkv, ud = (uint32_t)D;
    uint32_t ubs = (uint32_t)bs, unslots = (uint32_t)nslots64, sc_f16 = (ks->dtype == DT_F16) ? 1u : 0u;
    uint64_t warps = (uint64_t)ub * nheads;
    unsigned gx = (unsigned)((warps + 3u) / 4u);
    void *params[] = {&pqkv, &pcr, &psr, &psl, &pqo, &pkc, &pvc, &pks, &pvs,
                      &ub, &uhq, &uhkv, &ud, &ubs, &unslots, &sc_f16};
    return rt_l3_launch(st, is_fp8 ? RT_L3_FN_ROPE_KV_FP8 : RT_L3_FN_ROPE_KV_INT8,
                        gx, 1u, 128u, params, errcode, errbuf, errsz);
}

/* L3_SWIGLU_FUSED_BF16 gate_up out M I */
static int rt_l3_swiglu_fused_bf16(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *gu, *out;
    int M = 0, I = 0;
    if (!rt_parse_int(a[2], &M) || !rt_parse_int(a[3], &I) || M < 1 || I < 1 ||
        M > (1 << 24) || I > (1 << 24) ||
        !rt_l3_slot(st, a[0], false, &gu) || !rt_l3_slot(st, a[1], false, &out)) {
        RT_L3_ERR("ERR_INVALID_ARG", "L3_SWIGLU_FUSED_BF16 expects gate_up out M I");
        return -1;
    }
    uint64_t mi = (uint64_t)(uint32_t)M * (uint64_t)(uint32_t)I;
    if (!rt_l3_fits(gu, DT_BF16, mi * 2u) || !rt_l3_fits(out, DT_BF16, mi) || rt_l3_overlap(gu, out)) {
        RT_L3_ERR("ERR_INVALID_ARG", "L3_SWIGLU_FUSED_BF16: distinct bf16 gate_up[M,2I] and out[M,I] required");
        return -1;
    }
    if (!rt_l3_ensure_module(st, errcode, errbuf, errsz)) return -1;
    CUdeviceptr pgu = gu->dev_ptr, po = out->dev_ptr;
    uint32_t um = (uint32_t)M, ui = (uint32_t)I;
    unsigned gx = ((ui & 7u) == 0u) ? (unsigned)(((ui >> 3) + 127u) / 128u) : (unsigned)((ui + 127u) / 128u);
    unsigned gy = um > 65535u ? 65535u : um;
    void *params[] = {&pgu, &po, &um, &ui};
    return rt_l3_launch(st, RT_L3_FN_SWIGLU_BF16, gx, gy, 128u, params, errcode, errbuf, errsz);
}

/* Returns 1 handled OK, -1 handled error, 0 not an L3_ verb. */
static int rt_cuda_llama3_try_dispatch(RtState *st, const char *verb, char **toks, int ntoks,
                                       char *payload, size_t psz, char *errcode, char *errbuf, size_t errsz) {
    if (strncmp(verb, "L3_", 3) != 0) return 0;
    payload[0] = '\0';
    static const struct { const char *name; int nargs; } verbs[] = {
        {"L3_PREPARE", 0}, {"L3_PLAN", 3}, {"L3_W4_GEMM", 11}, {"L3_W4_DEQUANT", 5},
        {"L3_STEP_PREP", 15}, {"L3_ROPE_TABLE", 5}, {"L3_RANDN", 5}, {"L3_TRIM_POOL", 0}, {"L3_COPY_I32", 4},
        {"L3_ADD_RMSNORM_BF16", 8}, {"L3_ROPE_KV_WRITE_BF16", 12},
        {"L3_ROPE_KV_WRITE_INT8", 14}, {"L3_ROPE_KV_WRITE_FP8", 14}, {"L3_SWIGLU_FUSED_BF16", 4},
        {"L3_ROPE_TABLE_LLAMA3", 9},
    };
    int vi = -1;
    for (int i = 0; i < (int)(sizeof(verbs) / sizeof(verbs[0])); ++i) {
        if (strcmp(verb, verbs[i].name) == 0) vi = i;
    }
    if (vi < 0) {
        RT_L3_ERR("ERR_PARSE", "unknown L3 verb");
        return -1;
    }
    if (ntoks != 3 + verbs[vi].nargs) {
        RT_L3_ERR("ERR_PARSE", "%s expects %d arguments", verb, verbs[vi].nargs);
        return -1;
    }
    if (!rt_l3_supported(st)) {
        RT_L3_ERR("ERR_UNSUPPORTED", "L3 kernels require a real NVIDIA CUDA device with sm_80 or newer");
        return -1;
    }
    char **a = toks + 3;
    switch (vi) {
        case 0: return rt_l3_ensure_module(st, errcode, errbuf, errsz) && rt_w4t_ensure_module(st, errcode, errbuf, errsz) ? 1 : -1;
        case 1: {
            int M = 0, N = 0, K = 0;
            if (!rt_parse_int(a[0], &M) || !rt_parse_int(a[1], &N) || !rt_parse_int(a[2], &K) || M < 1 ||
                M > (int)RT_L3_MAX_M || N < 8 || N % 8 || K < 128 || K % 128) {
                RT_L3_ERR("ERR_INVALID_ARG", "L3_PLAN expects M N K");
                return -1;
            }
            uint32_t sp = rt_l3_default_splits(st, (uint32_t)M, (uint32_t)N, (uint32_t)K);
            uint64_t ctas = ((uint64_t)N + RT_L3_CTA_ROWS - 1u) / RT_L3_CTA_ROWS;
            uint64_t ws_need = sp > 1u ? (uint64_t)sp * (uint64_t)M * (uint64_t)N : 0u;
            if (M == 64) {
                uint32_t sms = (uint32_t)rt_pa_query_sms(st);
                uint64_t total_work = ctas * (uint64_t)(K / 128);
                uint32_t w_want = 2u * sms;
                if (total_work < (uint64_t)w_want) w_want = (uint32_t)total_work;
                uint64_t sk_ws = (uint64_t)2u * (uint64_t)w_want * (uint64_t)M * 128u;
                if (w_want >= 2u && sk_ws > ws_need) ws_need = sk_ws;
            }
            snprintf(payload, psz, "%u %" PRIu64 " %" PRIu64, sp, ws_need, ctas);
            return 1;
        }
        case 2: return rt_l3_gemm(st, a, errcode, errbuf, errsz);
        case 3: return rt_l3_dequant(st, a, errcode, errbuf, errsz);
        case 4: return rt_l3_step(st, a, errcode, errbuf, errsz);
        case 5: return rt_l3_rope_table_ex(st, a, false, errcode, errbuf, errsz);
        case 6: return rt_l3_randn(st, a, errcode, errbuf, errsz);
        case 7: return rt_l3_trim(st, payload, psz, errcode, errbuf, errsz);
        case 8: return rt_l3_copy_i32(st, a, errcode, errbuf, errsz);
        case 9: return rt_l3_add_rmsnorm_bf16(st, a, errcode, errbuf, errsz);
        case 10: return rt_l3_rope_kv_write_bf16(st, a, errcode, errbuf, errsz);
        case 11: return rt_l3_rope_kv_write_quant(st, false, a, errcode, errbuf, errsz);
        case 12: return rt_l3_rope_kv_write_quant(st, true, a, errcode, errbuf, errsz);
        case 13: return rt_l3_swiglu_fused_bf16(st, a, errcode, errbuf, errsz);
        default: return rt_l3_rope_table_ex(st, a, true, errcode, errbuf, errsz);
    }
}

#endif /* ALIEN_ML_RT_CUDA_LLAMA3_H */
