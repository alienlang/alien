#ifndef ALIEN_ML_RT_CUDA_GEMM_SYM_H
#define ALIEN_ML_RT_CUDA_GEMM_SYM_H

#ifndef ALIEN_ML_HAVE_C9A_LEAVES
#error "rt_cuda_gemm_sym.h requires ALIEN_ML_HAVE_C9A_LEAVES and rt_c9a_cuda_leaves.o"
#endif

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

/* Common C9A boundary. The driver supplies immutable diagnostic text, never
 * format strings to libc. The leaf renders both outputs, including truncation. */
extern int64_t c9a_error(const void *, int64_t, const void *, int64_t, int64_t, void *, int64_t, void *, int64_t);
extern int64_t c9a_mode(const void *, int64_t);
_Static_assert(sizeof(RtDtype) == 4 && DT_F32 == 0 && DT_F64 == 1 && DT_I32 == 2 && DT_U32 == 3 &&
               DT_I64 == 4 && DT_F16 == 7 && DT_BF16 == 8 && DT_U8 == 9, "C9A dtype ABI");

static int rt_c9a_error(int id, const char *name, int r, char *code, char *msg, size_t size) {
    static const char *const text[] = {
        [2] = "ERR_UNSUPPORTED|@ requires a CUDA device with sm_80 or later",
        [3] = "ERR_PARSE|QUANT_WARMUP takes no args",
        [4] = "ERR_INVALID_ARG|@ expects W packed scale N K",
        [5] = "ERR_INVALID_ARG|@ expects W packed scale zero N K group(32|64|128) symmetric(0|1), with K divisible by eight",
        [6] = "ERR_INVALID_ARG|@ expects X packed scale Y M N K bias residual",
        [7] = "ERR_INVALID_ARG|@ expects X packed scale zero Y M N K group bias residual",
        [8] = "ERR_INVALID_ARG|@ needs distinct CUDA slots with matching dtype and element counts",
        [9] = "ERR_INVALID_ARG|@ needs CUDA slots with matching dtype, element counts, and no output alias except residual",
        [10] = "ERR_PARSE|W4T_PACK expects src dst N K",
        [11] = "ERR_PARSE|W4T_GEMV expects x packed scales zeros bias residual out M N K group",
        [12] = "ERR_UNSUPPORTED|W4T requires a real NVIDIA CUDA device with sm_80 or newer",
        [13] = "ERR_INVALID_ARG|W4T_PACK requires live device buffers and positive N and K",
        [14] = "ERR_INVALID_ARG|W4T_PACK requires distinct u32 input and padded output of the exact sizes",
        [15] = "ERR_INVALID_ARG|W4T_GEMV requires M in [1,8], positive N and K, and group size 32, 64 or 128",
        [16] = "ERR_INVALID_ARG|W4T_GEMV requires live device buffers or 0 for zeros, bias and residual",
        [17] = "ERR_INVALID_ARG|W4T_GEMV activation dtype must be f16, bf16 or f32",
        [18] = "ERR_INVALID_ARG|W4T_GEMV buffer dtype or element count does not match the declared shape",
        [19] = "ERR_INVALID_ARG|W4T_GEMV output must be distinct from all inputs",
        [20] = "ERR_INVALID_ARG|@ grid exceeds CUDA grid limits",
        [21] = "ERR_INVALID_ARG|run QUANT_WARMUP before CUDA Graph capture",
        [22] = "ERR_NO_CUDA|quant built without generated PTX overlay",
        [23] = "ERR_CUDA|cuModuleLoadDataEx(quant) failed: #",
        [24] = "ERR_CUDA|cuModuleGetFunction(@) failed: #",
        [25] = "ERR_CUDA|cuFuncSetAttribute(@) failed: #",
        [26] = "ERR_CUDA|@ launch failed: #",
        [27] = "ERR_CUDA|@ tensor-core launch failed: #",
        [28] = "ERR_CUDA|W4T kernels could not be loaded before capture",
        [29] = "ERR_NO_CUDA|W4T built without generated PTX overlay",
        [30] = "ERR_CUDA|cuModuleLoadDataEx(W4T) failed: #",
        [31] = "ERR_CUDA|W4T kernel launch failed: #",
        [32] = "ERR_CUDA|symbolic GEMM launch failed: CUDA status=#",
        [33] = "ERR_CUDA|CUDA cast launch failed: #",
        [34] = "ERR_SESSION_POISONED|CUDA column reduction launch/sync failed: #",
        [35] = "ERR_OOM|CUDA column reduction launch/sync failed: #",
        [36] = "ERR_CUDA|CUDA column reduction launch/sync failed: #",
    };
    if (id < 2 || (size_t)id >= sizeof(text) / sizeof(*text) ||
        !c9a_error(text[id], strlen(text[id]), name, name ? strnlen(name, 64) : 0, r,
                   code, code ? 24 : 0, msg, msg ? size : 0)) {
        if (code) code[0] = 0;
        if (msg && size) msg[0] = 0;
    }
    return -1;
}

static int rt_c9a_mode(const char *key) {
    const char *s = getenv(key);
    return (int)c9a_mode(s, s ? strnlen(s, 5) : 0);
}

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
_Static_assert(sizeof(RtSymMode) == 4 && RT_SYM_MODE_OFF == 0 && RT_SYM_MODE_ON == 1 && RT_SYM_MODE_AUTO == 2 &&
               RT_SYM_EP_BIAS == 1 && RT_SYM_EP_RELU == 2 && RT_SYM_EP_SILU == 4 && RT_SYM_GEMM_TILE == 64 &&
               RT_SYM_GEMM_MAX_GY == 65535, "symbolic mode ABI");
_Static_assert(sizeof(RtSymLaunch) == 48 && offsetof(RtSymLaunch, fn) == 0 && offsetof(RtSymLaunch, gx) == 8 &&
               offsetof(RtSymLaunch, gy) == 12 && offsetof(RtSymLaunch, block) == 16 && offsetof(RtSymLaunch, sam) == 20 &&
               offsetof(RtSymLaunch, sak) == 24 && offsetof(RtSymLaunch, sbk) == 28 && offsetof(RtSymLaunch, sbn) == 32 &&
               offsetof(RtSymLaunch, ldc) == 36 && offsetof(RtSymLaunch, flags) == 40, "symbolic launch ABI");
_Static_assert(sizeof(RtSymGemm) == 96 && offsetof(RtSymGemm, mod) == 0 && offsetof(RtSymGemm, fn_bf16) == 8 &&
               offsetof(RtSymGemm, fn_f16) == 16 && offsetof(RtSymGemm, fn_f32) == 24 && offsetof(RtSymGemm, state) == 32 &&
               offsetof(RtSymGemm, load_ns) == 40 && offsetof(RtSymGemm, hits) == 48 && offsetof(RtSymGemm, plain_hits) == 56 &&
               offsetof(RtSymGemm, lt_cache_misses) == 64 && offsetof(RtSymGemm, lt_first_use_stalls) == 72 &&
               offsetof(RtSymGemm, lt_bucket_hits) == 80 && offsetof(RtSymGemm, lt_cold_max_ns) == 88, "symbolic stats ABI");
extern int64_t c9a_sym(int64_t, int64_t, int64_t, int64_t, int64_t, int64_t, int64_t, int64_t, int64_t, int64_t,
                       void *, int64_t);
extern int64_t c9a_stats(void *, int64_t, int64_t, void *, int64_t);

/* ALIEN_ML_SYM_GEMM: unset, empty or "0" = off, "1" = always, "auto" = cold shapes only. */
static RtSymMode rt_sym_gemm_mode(void) {
    int mode = rt_c9a_mode("ALIEN_ML_SYM_GEMM");
    return mode < 0 ? RT_SYM_MODE_OFF : (RtSymMode)mode;
}

/* ALIEN_ML_LT_NO_STALL_CACHE=1 enables the bucketed cuBLASLt algorithm reuse (cached per RtState). */
static bool rt_sym_gemm_no_stall_cache(RtState *st) {
    if (st && st->lt_no_stall_cache_state != 0) return st->lt_no_stall_cache_state == 2u;
    bool on = rt_c9a_mode("ALIEN_ML_LT_NO_STALL_CACHE") == 1;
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
    *out = (RtSymLaunch){0};
    int64_t i = c9a_sym(dt, m, n, k, ta, tb, lda, ldb, ldc, flags, out, sizeof(*out));
    if (i < 0) return false;
    CUfunction funcs[] = {sg->fn_bf16, sg->fn_f16, sg->fn_f32};
    out->fn = funcs[i];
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
        rt_cgraph_mark_failed(st);
        return rt_c9a_error(32, NULL, r, errcode, errbuf, errsz);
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
    if (!c9a_stats((void *)sg, sg ? sizeof(*sg) : 0, rt_sym_gemm_mode(), out, RT_SYM_STATS_N * sizeof(*out)))
        memset(out, 0, RT_SYM_STATS_N * sizeof(*out));
}

/* Zeroes the counters (module state and load time are kept). */
static void rt_sym_gemm_stats_reset(RtSymGemm *sg) {
    if (!c9a_stats(sg, sizeof(*sg), -1, NULL, 0)) return;
}

#endif
