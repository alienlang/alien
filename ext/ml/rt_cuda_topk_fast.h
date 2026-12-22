/* CR7-W2: 2-pass multi-CTA radix-select CUDA TOPK_F32 for wide low-batch shapes.
 *
 * Part 1 (always): RT_CUDA_TOPK_FAST_PTX_SRC, a PTX 7.0 body (no .version header) that
 * rt_cuda_plan_ops.h appends to RT_CUDA_PLAN_RECSYS_PTX, so the kernels share that module's lazy
 * load, CUDA Graph rules and shutdown unload. Every entry is 0-spill / 0-stack on sm_80/86/90/100.
 *
 *   alien_topk_f32_stage1   Grid = (P, B, 1), block = (512, 1, 1), ~5.3 KiB shared memory.
 *                           Each CTA scans its contiguous 16-byte-aligned N/P slice with v4.b32
 *                           loads (2048 elements/iter; scalar fallback when unaligned or on tail),
 *                           runs 8-bit MSB warp-aggregated radix-select (CAP = 512), sorts <= 512
 *                           candidates with warp-butterfly bitonic sort (or ordered ballot-select
 *                           on >512 ties), and writes K u64 composites (key << 32 | ~orig_idx).
 *   alien_topk_f32_merge    Grid = (B, 1, 1), block = (512, 1, 1), ~5.1 KiB shared memory.
 *                           Loads all M = P * K (<= 4096) u64 composites per row into 8 registers
 *                           per thread, runs register-resident 8-bit MSB radix-select (falling
 *                           through to ~orig_idx radix-select if >512 candidates tie at the K-th
 *                           key), sorts <= 512 survivors with warp-butterfly bitonic sort, fetches
 *                           exact original f32 bits from x, and writes vals[B, K] and idx[B, K].
 *
 * Semantics are bit-identical to alien_topk_f32_radix and CPU rt_op_topk_f32:
 *   - NaN (any sign/payload) maps to key 0xFFFFFFFF (highest for largest=1, lowest for largest=0),
 *   - -0.0 and +0.0 map to the same key (0x80000000 for largest=1),
 *   - Ties break by smallest original index (~orig_idx descending),
 *   - Output f32 values preserve the exact original bit pattern from x.
 *
 * Part 2 (with rt_common.h): per-session (RtState*, CUcontext, CUmodule) CUfunction cache,
 * refreshed by rt_cuda_ensure_plan_recsys_mod and cleared by rt_topk_fast_unbind on shutdown.
 * Part 3 (RT_TOPK_FAST_HOST): host dispatch used by rt_cuda_topk_f32.
 * ALIEN_ML_TOPK_FAST=0 disables the fast kernels (single-CTA radix path), 1 (default) enables
 * them, 2 additionally fails an eligible call when the fast kernels are unavailable. */

#ifndef RT_CUDA_TOPK_FAST_PTX_DONE
#define RT_CUDA_TOPK_FAST_PTX_DONE 1

/* Pure-Alien PTX emitted into build-time overlay rt_cuda_topk_fast_ptx.h
 * by ext/ml/kernels/emit_ml_ptx.aln (source: ext/ml/kernels/emit_topk_fast.aln). */
#ifdef ALIEN_ML_HAVE_GENERATED_PTX
#include "rt_cuda_topk_fast_ptx.h"
#else
#define RT_CUDA_TOPK_FAST_PTX_SRC ""
#endif

#endif /* RT_CUDA_TOPK_FAST_PTX_DONE */

/* -------------------------------------------------------------------------
 * Part 2: per-session (RtState*, CUcontext, CUmodule) CUfunction cache.
 * ------------------------------------------------------------------------- */
#if defined(ALIEN_ML_RT_COMMON_H) && !defined(RT_CUDA_TOPK_FAST_BIND_DONE)
#define RT_CUDA_TOPK_FAST_BIND_DONE 1

#define RT_TOPK_FAST_ENTS 32

typedef struct RtTopkFastFns {
    CUfunction stage1;
    CUfunction merge;
} RtTopkFastFns;

typedef struct RtTopkFastEntry {
    const RtState *st;
    CUcontext ctx;
    CUmodule mod;
    RtTopkFastFns fn;
} RtTopkFastEntry;

static pthread_mutex_t g_rt_topk_fast_mu = PTHREAD_MUTEX_INITIALIZER;
static RtTopkFastEntry g_rt_topk_fast[RT_TOPK_FAST_ENTS];
static unsigned g_rt_topk_fast_next = 0;

/* 0 = disabled (single-CTA radix), 1 = default enabled, 2 = strict (error if unavailable). */
static inline int rt_topk_fast_mode(void) {
    const char *v = getenv("ALIEN_ML_TOPK_FAST");
    if (!v || !v[0]) return 1;
    if (strcmp(v, "0") == 0) return 0;
    if (strcmp(v, "2") == 0) return 2;
    return 1;
}

/* Binds the fast 2-pass top-K functions of mod for session st. */
__attribute__((unused)) static bool rt_topk_fast_bind(const RtState *st, CUmodule mod, RtTopkFastFns *out) {
    RtTopkFastFns fn;
    memset(&fn, 0, sizeof(fn));
    bool ok = mod != NULL && st->cu.cuModuleGetFunction != NULL &&
              st->cu.cuModuleGetFunction(&fn.stage1, mod, "alien_topk_f32_stage1") == CUDA_SUCCESS && fn.stage1 &&
              st->cu.cuModuleGetFunction(&fn.merge, mod, "alien_topk_f32_merge") == CUDA_SUCCESS && fn.merge;
    pthread_mutex_lock(&g_rt_topk_fast_mu);
    int hit = -1;
    for (int i = 0; i < RT_TOPK_FAST_ENTS && hit < 0; ++i)
        if (g_rt_topk_fast[i].st == st) hit = i;
    for (int i = 0; i < RT_TOPK_FAST_ENTS && hit < 0 && ok; ++i)
        if (!g_rt_topk_fast[i].st) hit = i;
    if (hit < 0 && ok) hit = (int)(g_rt_topk_fast_next++ % RT_TOPK_FAST_ENTS);
    if (hit >= 0) {
        g_rt_topk_fast[hit].st = ok ? st : NULL;
        g_rt_topk_fast[hit].ctx = ok ? st->cu.ctx : NULL;
        g_rt_topk_fast[hit].mod = ok ? mod : NULL;
        g_rt_topk_fast[hit].fn = fn;
    }
    pthread_mutex_unlock(&g_rt_topk_fast_mu);
    if (ok && out) *out = fn;
    return ok;
}

/* Drops every entry of st (called from rt_cuda_shutdown before unloading plan_recsys_mod). */
__attribute__((unused)) static void rt_topk_fast_unbind(const RtState *st) {
    pthread_mutex_lock(&g_rt_topk_fast_mu);
    for (int i = 0; i < RT_TOPK_FAST_ENTS; ++i)
        if (g_rt_topk_fast[i].st == st) memset(&g_rt_topk_fast[i], 0, sizeof(g_rt_topk_fast[i]));
    pthread_mutex_unlock(&g_rt_topk_fast_mu);
}

/* Looks up st's fast top-K functions for its current context and plan_recsys module. */
__attribute__((unused)) static bool rt_topk_fast_lookup(const RtState *st, RtTopkFastFns *out) {
    bool ok = false;
    pthread_mutex_lock(&g_rt_topk_fast_mu);
    for (int i = 0; i < RT_TOPK_FAST_ENTS && !ok; ++i) {
        if (g_rt_topk_fast[i].st == st && g_rt_topk_fast[i].mod &&
            g_rt_topk_fast[i].mod == st->cu.plan_recsys_mod && g_rt_topk_fast[i].ctx == st->cu.ctx) {
            *out = g_rt_topk_fast[i].fn;
            ok = true;
        }
    }
    pthread_mutex_unlock(&g_rt_topk_fast_mu);
    return ok;
}

#endif /* RT_CUDA_TOPK_FAST_BIND_DONE */

/* -------------------------------------------------------------------------
 * Part 3: host dispatch (RT_TOPK_FAST_HOST; used by rt_cuda_topk_f32).
 * ------------------------------------------------------------------------- */
#if defined(RT_TOPK_FAST_HOST) && defined(RT_CUDA_TOPK_FAST_BIND_DONE) && !defined(RT_CUDA_TOPK_FAST_HOST_DONE)
#define RT_CUDA_TOPK_FAST_HOST_DONE 1

/* Chooses partition count P (CTAs per row) to saturate SMs in whole waves while keeping P * K <= 4096. */
static inline uint32_t rt_topk_fast_parts(int64_t B, int64_t N, int64_t K) {
    uint32_t p_target = (B == 1) ? 64u : (B <= 4) ? 32u : (B <= 12) ? 18u : (B <= 16) ? 16u : (B <= 32) ? 8u : 4u;
    uint32_t p_max_k = (uint32_t)(4096 / K);
    uint32_t p_max_n = (uint32_t)(N / 512);
    uint32_t P = p_target;
    if (P > p_max_k) P = p_max_k;
    if (P > p_max_n) P = p_max_n;
    return P;
}

/* Resolves fast top-K functions. Returns 1 (use fast), 0 (fallback radix), -1 (strict error). */
static int rt_topk_fast_select(RtState *st, bool eligible, RtTopkFastFns *fn,
                               char *errcode, char *errbuf, size_t errsz) {
    int mode = rt_topk_fast_mode();
    if (mode == 0 || !eligible) return 0;
    if (rt_topk_fast_lookup(st, fn)) return 1;
    if (st->cu.plan_recsys_mod && rt_topk_fast_bind(st, st->cu.plan_recsys_mod, fn)) return 1;
    if (mode == 2) {
        rt_cuda_plan_err(errcode, errbuf, errsz, "ERR_CUDA", "ALIEN_ML_TOPK_FAST=2: fast TOPK kernels unavailable");
        return -1;
    }
    return 0;
}

/* Launches 2-pass multi-CTA TOPK_F32 for wide low-batch shapes (N >= 4096, 1 <= K <= 128, 1 <= B <= 64).
 * Scratch (B * P * K * 8 bytes) lives in an aligned tail of the output vals slot so it is 100%
 * CUDA-Graph capture/replay safe with zero extra cuMemAlloc calls and zero aliasing across ops.
 * Returns 1 when handled, 0 when the single-CTA radix kernel should run, -1 on error. */
static int rt_topk_fast_run(RtState *st, const RtSlot *x, int64_t B, int64_t N, int64_t K, int largest,
                            RtSlot *idx, uint64_t *out_h, char *errcode, char *errbuf, size_t errsz) {
    if (st->cu.is_mock || N < 4096 || K < 1 || K > 128 || B < 1 || B > 64) return 0;
    uint32_t P = rt_topk_fast_parts(B, N, K);
    if (P < 2u) return 0;
    RtTopkFastFns fn;
    int sel = rt_topk_fast_select(st, true, &fn, errcode, errbuf, errsz);
    if (sel <= 0) return sel;

    int64_t out_numel = B * K;
    /* Align scratch tail to 16 bytes (4 floats) after vals[B * K]. */
    int64_t tail_off = (out_numel + 3) & ~(int64_t)3;
    int64_t scratch_f32 = B * (int64_t)P * K * 2; /* 2 f32s = 8 bytes per u64 composite */
    int64_t alloc_numel = 0;
    if (__builtin_add_overflow(tail_off, scratch_f32, &alloc_numel)) return 0;

    int slot = rt_alloc_slot_ex(st, DT_F32, alloc_numel, false, out_h, errbuf, errsz);
    if (slot < 0) {
        rt_cuda_plan_err(errcode, NULL, 0, "ERR_OOM", "");
        return -1;
    }
    RtSlot *s = &st->slots[slot];
    size_t keep_bytes = (size_t)out_numel * 4u;
    if (st->active_bytes >= s->nbytes - keep_bytes) st->active_bytes -= s->nbytes - keep_bytes;
    s->numel = out_numel;
    s->nbytes = keep_bytes;

    CUdeviceptr px = x->dev_ptr;
    CUdeviceptr pv = s->dev_ptr;
    CUdeviceptr pi = idx->dev_ptr;
    CUdeviceptr pscr = pv + (CUdeviceptr)((size_t)tail_off * 4u);

    uint32_t n32 = (uint32_t)N, k32 = (uint32_t)K;
    uint32_t n4 = (n32 + 3u) / 4u;
    uint32_t chunk32 = ((n4 + P - 1u) / P) * 4u;
    uint32_t lg32 = largest ? 1u : 0u;
    uint32_t m32 = P * k32;

    void *p1[7] = { &px, &pscr, &n32, &k32, &P, &chunk32, &lg32 };
    CUresult r = st->cu.cuLaunchKernel(fn.stage1, P, (unsigned int)B, 1u, 512u, 1u, 1u,
                                       0, st->cu.stream, p1, NULL);
    if (r != CUDA_SUCCESS) {
        rt_free_slot_idx(st, slot);
        *out_h = 0;
        rt_cuda_plan_err(errcode, errbuf, errsz, "ERR_CUDA", "TOPK_F32 fast stage1 launch failed");
        return -1;
    }
    st->cuda_launches++;

    void *p2a[7] = { &px, &pscr, &pv, &pi, &n32, &k32, &m32 };
    r = st->cu.cuLaunchKernel(fn.merge, (unsigned int)B, 1u, 1u, 512u, 1u, 1u,
                              0, st->cu.stream, p2a, NULL);
    if (r != CUDA_SUCCESS) {
        rt_free_slot_idx(st, slot);
        *out_h = 0;
        rt_cuda_plan_err(errcode, errbuf, errsz, "ERR_CUDA", "TOPK_F32 fast merge launch failed");
        return -1;
    }
    st->cuda_launches++;
    return 1;
}

#endif /* RT_CUDA_TOPK_FAST_HOST_DONE */
