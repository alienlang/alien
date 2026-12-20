#ifndef ALIEN_ML_RT_CUDA_GEMM_SYM_H
#define ALIEN_ML_RT_CUDA_GEMM_SYM_H

/* CR11-W1: zero-stall symbolic-M/N/K GEMM. One PTX module (lib/ml/cuda_gemm_sym.aln, rendered below)
 * holds three fixed-configuration kernels whose M, N, K, operand strides (ta / tb), output row stride
 * and epilogue (bias, ReLU, SiLU) are all launch arguments: alien_sym_gemm_tc_bf16 / _tc_f16
 * (mma.sync.m16n8k16, FP32 accumulation, 64x64x32 CTA tile, 128 threads) and alien_sym_gemm_f32
 * (strict fma.rn FP32, 64x64x16 tile, 256 threads). Every global access is bounds-predicated, so any
 * unaligned shape is safe. The module is loaded once (at cuBLASLt initialization when a mode is set,
 * otherwise on first use outside capture); a GEMM whose M was never seen before then launches a resident
 * kernel without a heuristic query, tuning, module or attribute load, or a device drain, and the launch
 * is legal inside CUDA Graph capture.
 *
 * ALIEN_ML_SYM_GEMM selects the route of LT_GEMM, POP_LT_GEMM, GEMM_EPI and plain GEMMs:
 *   unset / 0: off (cuBLASLt as before);
 *   1:         every eligible GEMM (f32 / bf16 / f16, epilogue none | bias | relu | silu | relu_bias |
 *              silu_bias, no _tf32) runs the symbolic kernels;
 *   auto:      shapes cuBLASLt has already prepared (LT_GEMM_PREPARE, the fused SiLU kernels once loaded,
 *              or an ALIEN_ML_LT_NO_STALL_CACHE bucket sibling) stay on cuBLASLt; every cold shape runs
 *              the symbolic kernels instead of a synchronous heuristic / tuning pass.
 * ALIEN_ML_LT_NO_STALL_CACHE=1 lets a cold cuBLASLt epilogue shape reuse the algorithm of a prepared
 * entry with the same N, K, transposes, dtype and epilogue (nearest power-of-two M bucket), validated by
 * cublasLtMatmulAlgoCheck: host-only descriptor work, no heuristic, no tuning and no new kernel. */

static void rt_cgraph_mark_failed(RtState *st);

/* Pure-Alien PTX emitted into build-time overlay rt_cuda_gemm_sym_ptx.h
 * by ext/ml/kernels/emit_ml_ptx.aln (source: lib/ml/cuda_gemm_sym.aln). */
#ifdef ALIEN_ML_HAVE_GENERATED_PTX
#include "rt_cuda_gemm_sym_ptx.h"
#endif

enum { RT_SYM_GEMM_TILE = 64, RT_SYM_GEMM_MAX_GY = 65535 };
enum { RT_SYM_EP_BIAS = 1, RT_SYM_EP_RELU = 2, RT_SYM_EP_SILU = 4 };
typedef enum { RT_SYM_MODE_OFF = 0, RT_SYM_MODE_ON = 1, RT_SYM_MODE_AUTO = 2 } RtSymMode;

/* Module state and telemetry (owned by struct RtCublasLt). */
typedef struct {
    CUmodule mod;
    CUfunction fn_bf16, fn_f16, fn_f32;
    int state; /* 0 = untested, 1 = loaded, -1 = unavailable */
    uint64_t load_ns;
    uint64_t hits, plain_hits, lt_cache_misses, lt_first_use_stalls, lt_bucket_hits, lt_cold_max_ns;
} RtSymGemm;

/* One resolved launch: kernel, grid, block size, op(A) / op(B) element strides, output stride, flags. */
typedef struct {
    CUfunction fn;
    unsigned int gx, gy, block;
    uint32_t sam, sak, sbk, sbn, ldc, flags;
} RtSymLaunch;

/* ALIEN_ML_SYM_GEMM: unset, empty or "0" = off, "1" = always, "auto" = cold shapes only. */
static RtSymMode rt_sym_gemm_mode(void) {
    const char *e = getenv("ALIEN_ML_SYM_GEMM");
    if (!e || !e[0]) return RT_SYM_MODE_OFF;
    if (strcmp(e, "1") == 0) return RT_SYM_MODE_ON;
    if (strcmp(e, "auto") == 0) return RT_SYM_MODE_AUTO;
    return RT_SYM_MODE_OFF;
}

/* ALIEN_ML_LT_NO_STALL_CACHE=1 enables the bucketed cuBLASLt algorithm reuse (cached per RtState). */
static bool rt_sym_gemm_no_stall_cache(RtState *st) {
    if (st && st->lt_no_stall_cache_state != 0) return st->lt_no_stall_cache_state == 2u;
    const char *e = getenv("ALIEN_ML_LT_NO_STALL_CACHE");
    bool on = (e && strcmp(e, "1") == 0);
    if (st) st->lt_no_stall_cache_state = on ? 2u : 1u;
    return on;
}

static uint64_t rt_sym_now_ns(void) {
    struct timespec ts;
    clock_gettime(CLOCK_MONOTONIC, &ts);
    return (uint64_t)ts.tv_sec * UINT64_C(1000000000) + (uint64_t)ts.tv_nsec;
}

/* Loads the module and resolves the three kernels, once, outside CUDA Graph capture (a capture may only
 * use an already loaded module). Needs sm_80 or newer and a physical driver. */
static bool rt_sym_gemm_ensure(RtState *st, RtSymGemm *sg) {
    if (sg->state != 0) return sg->state == 1;
    if (st->cu.is_capturing || st->cu.is_mock || !st->cu.loaded || !st->cu.cuModuleLoadDataEx ||
        !st->cu.cuModuleGetFunction || !st->cu.cuLaunchKernel)
        return false;
    int major = 0;
    if (!st->cu.cuDeviceGetAttribute ||
        st->cu.cuDeviceGetAttribute(&major, 75 /* COMPUTE_CAPABILITY_MAJOR */, st->cu.dev) != CUDA_SUCCESS ||
        major < 8) {
        sg->state = -1;
        return false;
    }
#ifndef ALIEN_ML_HAVE_GENERATED_PTX
    sg->state = -1;
    return false;
#else
    uint64_t t0 = rt_sym_now_ns();
    CUmodule mod = NULL;
    if (st->cu.cuModuleLoadDataEx(&mod, rt_sym_gemm_ptx, 0, NULL, NULL) != CUDA_SUCCESS || !mod) {
        sg->state = -1;
        return false;
    }
    if (st->cu.cuModuleGetFunction(&sg->fn_bf16, mod, "alien_sym_gemm_tc_bf16") != CUDA_SUCCESS ||
        st->cu.cuModuleGetFunction(&sg->fn_f16, mod, "alien_sym_gemm_tc_f16") != CUDA_SUCCESS ||
        st->cu.cuModuleGetFunction(&sg->fn_f32, mod, "alien_sym_gemm_f32") != CUDA_SUCCESS) {
        if (st->cu.cuModuleUnload) st->cu.cuModuleUnload(mod);
        sg->fn_bf16 = sg->fn_f16 = sg->fn_f32 = NULL;
        sg->state = -1;
        return false;
    }
    sg->mod = mod;
    sg->load_ns = rt_sym_now_ns() - t0;
    sg->state = 1;
    return true;
#endif
}

/* Releases the module at cuBLASLt shutdown. */
static void rt_sym_gemm_unload(RtState *st, RtSymGemm *sg) {
    bool cap_blocked = st && (st->cu.is_capturing || st->cu.capture_stuck);
    if (sg->mod) {
        if (st && st->cu.loaded && !cap_blocked && st->cu.cuModuleUnload) {
            (void)st->cu.cuModuleUnload(sg->mod);
        } else if (cap_blocked) {
            (void)rt_cublas_defer_stuck_handle((void *)sg->mod);
        }
    }
    sg->mod = NULL;
    sg->state = 0;
}

/* Resolves the launch of D[m, n] (row stride ldc) = epilogue(op(A) @ op(B)) with row-major leading
 * dimensions lda / ldb (ta / tb transpose), the same contract as cuBLASLt here. The kernel is resolved only
 * when the module is loaded (sg->state == 1). Returns false when dtype, a dimension, a stride or the grid
 * is out of range. Mirrors sym-gemm-launch in lib/ml/cuda_gemm_sym.aln. */
static bool rt_sym_gemm_plan(const RtSymGemm *sg, RtDtype dt, int64_t m, int64_t n, int64_t k, bool ta, bool tb,
                             int64_t lda, int64_t ldb, int64_t ldc, uint32_t flags, RtSymLaunch *out) {
    memset(out, 0, sizeof(*out));
    if (m <= 0 || n <= 0 || k <= 0 || m > INT32_MAX || n > INT32_MAX || k > INT32_MAX ||
        lda <= 0 || ldb <= 0 || ldc < n || lda > INT32_MAX || ldb > INT32_MAX || ldc > INT32_MAX ||
        lda < (ta ? m : k) || ldb < (tb ? k : n) || (flags & ~(uint32_t)7) != 0 ||
        (flags & (RT_SYM_EP_RELU | RT_SYM_EP_SILU)) == (RT_SYM_EP_RELU | RT_SYM_EP_SILU))
        return false;
    int64_t gy = (m + RT_SYM_GEMM_TILE - 1) / RT_SYM_GEMM_TILE, gx = (n + RT_SYM_GEMM_TILE - 1) / RT_SYM_GEMM_TILE;
    if (gy > RT_SYM_GEMM_MAX_GY) return false;
    if (dt == DT_BF16) out->fn = sg->fn_bf16;
    else if (dt == DT_F16) out->fn = sg->fn_f16;
    else if (dt == DT_F32) out->fn = sg->fn_f32;
    else return false;
    out->gx = (unsigned int)gx;
    out->gy = (unsigned int)gy;
    out->block = dt == DT_F32 ? 256u : 128u;
    out->sam = (uint32_t)(ta ? 1 : lda);
    out->sak = (uint32_t)(ta ? lda : 1);
    out->sbk = (uint32_t)(tb ? 1 : ldb);
    out->sbn = (uint32_t)(tb ? ldb : 1);
    out->ldc = (uint32_t)ldc;
    out->flags = flags;
    return sg->state == 1 && out->fn != NULL;
}

/* Enqueues one planned launch on the session stream (capture-safe). Returns 1, or -1 with the error set
 * (a failed launch marks any open capture failed and is never retried another way). */
static int rt_sym_gemm_launch(RtState *st, RtSymGemm *sg, const RtSymLaunch *l, CUdeviceptr a, CUdeviceptr b,
                              CUdeviceptr bias, CUdeviceptr d, int64_t m, int64_t n, int64_t k,
                              char *errcode, char *errbuf, size_t errsz) {
    uint32_t mm = (uint32_t)m, nn = (uint32_t)n, kk = (uint32_t)k;
    uint32_t sam = l->sam, sak = l->sak, sbk = l->sbk, sbn = l->sbn, ldc = l->ldc, flags = l->flags;
    void *params[] = {&a, &b, &bias, &d, &mm, &nn, &kk, &sam, &sak, &sbk, &sbn, &ldc, &flags};
    CUresult r = st->cu.cuLaunchKernel(l->fn, l->gx, l->gy, 1, l->block, 1, 1, 0, st->cu.stream, params, NULL);
    if (r != CUDA_SUCCESS) {
        if (errcode) strcpy(errcode, "ERR_CUDA");
        if (errbuf && errsz) snprintf(errbuf, errsz, "symbolic GEMM launch failed: CUDA status=%d", (int)r);
        rt_cgraph_mark_failed(st);
        return -1;
    }
    st->cuda_launches++;
    sg->hits++;
    return 1;
}

/* Records one synchronous cold cuBLASLt preparation on a dispatch path (a potential GPU-drain stall). */
static void rt_sym_gemm_note_stall(RtSymGemm *sg, uint64_t t0) {
    uint64_t dt = rt_sym_now_ns() - t0;
    sg->lt_first_use_stalls++;
    if (dt > sg->lt_cold_max_ns) sg->lt_cold_max_ns = dt;
}

/* LT_SYM_STATS payload: mode, module state, sym_gemm_hits, sym_gemm_plain_hits, lt_cache_misses,
 * lt_first_use_stalls, lt_bucket_hits, lt_cold_max_us, sym_load_us (9 i64 values). sg may be NULL. */
enum { RT_SYM_STATS_N = 9 };
static void rt_sym_gemm_stats(const RtSymGemm *sg, int64_t out[RT_SYM_STATS_N]) {
    out[0] = (int64_t)rt_sym_gemm_mode();
    out[1] = sg ? sg->state : 0;
    out[2] = sg ? (int64_t)sg->hits : 0;
    out[3] = sg ? (int64_t)sg->plain_hits : 0;
    out[4] = sg ? (int64_t)sg->lt_cache_misses : 0;
    out[5] = sg ? (int64_t)sg->lt_first_use_stalls : 0;
    out[6] = sg ? (int64_t)sg->lt_bucket_hits : 0;
    out[7] = sg ? (int64_t)(sg->lt_cold_max_ns / 1000u) : 0;
    out[8] = sg ? (int64_t)(sg->load_ns / 1000u) : 0;
}

/* Zeroes the counters (module state and load time are kept). */
static void rt_sym_gemm_stats_reset(RtSymGemm *sg) {
    sg->hits = sg->plain_hits = sg->lt_cache_misses = sg->lt_first_use_stalls = sg->lt_bucket_hits = 0;
    sg->lt_cold_max_ns = 0;
}

#endif
