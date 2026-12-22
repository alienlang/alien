#ifndef ALIEN_ML_RT_CUBLASLT_FP4_H
#define ALIEN_ML_RT_CUBLASLT_FP4_H

/* Native Blackwell (sm_100 / sm_103) Hardware FP4 (NVFP4 & MXFP4) cuBLASLt 13+ Engine,
 * Fused BF16->NVFP4 Quant+Swizzle, 4-Rows/Warp HBM3e NVFP4 GEMV, and Wide BF16 RMSNorm (D <= 65536).
 *
 * Pure-Alien PTX overlay (rt_cublaslt_fp4_ptx.h) is emitted at build time by
 * ext/ml/kernels/emit_ml_ptx.aln from ext/ml/kernels/emit_cublaslt_fp4.aln
 * (9 .visible .entry kernels, PTX 7.0 sm_80, 0 .local, 0 spills, 0 B stack on sm_80..sm_103a).
 *
 * Verbs:
 *   FP4_LT_PREPARE
 *   FP4_LT_GEMM mode a b sa sb c|0 d M N K alpha beta
 *     (M >= 1; when M % 16 != 0, A/D/C buffers must be allocated for ceil16(M) rows and
 *      FP4_QUANT_NVFP4 zero-pads SFA rows >= M so Blackwell tcgen05 computes exact rows 0..M-1)
 *   FP4_SWIZZLE_SF mode sf_in sf_out rows K [exp_shift]
 *   FP4_QUANT_NVFP4 x q sf_swiz s2|0 M K
 *   FP4_SWIGLU_QUANT_NVFP4 ff q sf_swiz M F
 *   FP4_RESIDUAL_RMSNORM_QUANT_NVFP4 x r|0 w|0 xs|0 q sf_swiz M D eps
 */

#include <dlfcn.h>
#include <limits.h>
#include <math.h>
#include <stdbool.h>
#include <stddef.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <time.h>

#define RT_FP4_CUDA_R_4F_E2M1            ((cudaDataType_t)33)
#define RT_FP4_LT_SCALE_VEC16_UE4M3      1
#define RT_FP4_LT_SCALE_VEC32_UE8M0      2
#define RT_FP4_DESC_A_SCALE_POINTER      17
#define RT_FP4_DESC_B_SCALE_POINTER      18
#define RT_FP4_DESC_A_SCALE_MODE         31
#define RT_FP4_DESC_B_SCALE_MODE         32
#define RT_FP4_LT_CACHE_SIZE             128
#define RT_FP4_LT_HEUR_MAX               64
#define RT_FP4_LT_WORKSPACE_BYTES        ((size_t)256 * 1024 * 1024)
#define RT_FP4_LT_TUNE_BUDGET_NS         UINT64_C(800000000)

/* Pure-Alien PTX emitted into build-time overlay rt_cublaslt_fp4_ptx.h
 * by ext/ml/kernels/emit_ml_ptx.aln (source: ext/ml/kernels/emit_cublaslt_fp4.aln;
 * 9 .visible .entry kernels, PTX 7.0 sm_80, 0 .local, 0 spills, 0 B stack on sm_80..sm_103a). */
#ifdef ALIEN_ML_HAVE_GENERATED_PTX
#include "rt_cublaslt_fp4_ptx.h"
#endif

typedef struct {
    int m, n, k;
    int d_cu_dt;
    int scale_mode;
    int has_c;
} RtFp4LtKey;

typedef struct {
    uint64_t used;
    RtFp4LtKey key;
    RtLtOp op;
    RtLtLayout la, lb, lc;
    RtLtAlgo algo, no_ws_algo, det_algo;
    size_t ws_bytes, det_ws_bytes;
    bool valid, has_no_ws, tuned;
} RtFp4LtEntry;

typedef struct {
    bool initialized;
    bool has_hw_fp4;
    bool ptx_failed; /* PTX module load or kernel lookup failed once: do not retry cuModuleLoadDataEx on every call */
    int cc_major, cc_minor;
    size_t lt_version;
    size_t ws_cap_bytes;
    CUmodule mod;
    CUfunction fn_gemv_m1_fast;
    CUfunction fn_swizzle_e4m3;
    CUfunction fn_mxfp4_to_nv_sf;
    CUfunction fn_quant_nvfp4;
    CUfunction fn_quant_nvfp4_small_m;
    CUfunction fn_rmsnorm_wide_bf16;
    CUfunction fn_swiglu_quant_nvfp4;
    CUfunction fn_swiglu_quant_small_m;
    CUfunction fn_res_rmsnorm_quant_nvfp4;
    RtLtPreference pref, no_ws_pref;
    CUdeviceptr ws_eager;
    CUdeviceptr ws_graph;
    CUevent ev_start, ev_stop;
    uint64_t clock;
    RtFp4LtEntry cache[RT_FP4_LT_CACHE_SIZE];
} RtFp4LtState;

static inline uint64_t rt_fp4_now_ns(void) {
    struct timespec ts;
    if (clock_gettime(CLOCK_MONOTONIC, &ts) != 0) return 0;
    return (uint64_t)ts.tv_sec * UINT64_C(1000000000) + (uint64_t)ts.tv_nsec;
}

static inline void rt_fp4_entry_destroy(struct RtCublasLt *lt, RtFp4LtEntry *e) {
    if (!lt || !e) return;
    if (e->la) lt->layout_destroy(e->la);
    if (e->lb) lt->layout_destroy(e->lb);
    if (e->lc) lt->layout_destroy(e->lc);
    if (e->op) lt->op_destroy(e->op);
    memset(e, 0, sizeof(*e));
}

static inline void rt_fp4_lt_shutdown(void *vst) {
    RtState *st = (RtState *)vst;
    if (!st || !st->fp4_lt_state) return;
    RtFp4LtState *fs = (RtFp4LtState *)st->fp4_lt_state;
    if (st->cublaslt && st->cublaslt->handle) {
#if defined(__linux__)
        if (!st->cu.is_mock && st->cublaslt->destroy) {
            Dl_info dli;
            memset(&dli, 0, sizeof(dli));
            if (dladdr((void *)(uintptr_t)st->cublaslt->destroy, &dli) && dli.dli_fname && dli.dli_fname[0]) {
                void *pin = dlopen(dli.dli_fname, RTLD_LAZY | RTLD_NOLOAD | RTLD_NODELETE);
                if (pin) dlclose(pin);
            }
        }
#endif
        for (int i = 0; i < RT_FP4_LT_CACHE_SIZE; ++i)
            rt_fp4_entry_destroy(st->cublaslt, &fs->cache[i]);
        if (fs->pref) { st->cublaslt->pref_destroy(fs->pref); fs->pref = NULL; }
        if (fs->no_ws_pref) { st->cublaslt->pref_destroy(fs->no_ws_pref); fs->no_ws_pref = NULL; }
    }
    bool cap_blocked = st->cu.is_capturing || st->cu.capture_stuck;
    if (st->cu.loaded && !st->poisoned && !cap_blocked) {
        if (fs->ws_eager && st->cu.cuMemFree_v2) { (void)st->cu.cuMemFree_v2(fs->ws_eager); fs->ws_eager = 0; }
        if (fs->ws_graph && st->cu.cuMemFree_v2) { (void)st->cu.cuMemFree_v2(fs->ws_graph); fs->ws_graph = 0; }
        if (fs->ev_start && st->cu.cuEventDestroy_v2) { (void)st->cu.cuEventDestroy_v2(fs->ev_start); fs->ev_start = NULL; }
        if (fs->ev_stop && st->cu.cuEventDestroy_v2) { (void)st->cu.cuEventDestroy_v2(fs->ev_stop); fs->ev_stop = NULL; }
        if (fs->mod && st->cu.cuModuleUnload) { (void)st->cu.cuModuleUnload(fs->mod); fs->mod = NULL; }
    } else if (cap_blocked && fs->mod) {
        (void)rt_cublas_defer_stuck_handle((void *)fs->mod);
        fs->mod = NULL;
    }
    free(fs);
    st->fp4_lt_state = NULL;
}

static inline bool rt_fp4_lt_ensure_ptx(RtState *st, char *errcode, char *errbuf, size_t errsz) {
    if (!st || !st->is_cuda || !st->cu.loaded || st->cu.is_mock) return rt_op_errf(errcode, errbuf, errsz, "ERR_UNSUPPORTED", "FP4 Blackwell kernels require a physical CUDA device");
    RtFp4LtState *fs = (RtFp4LtState *)st->fp4_lt_state;
    if (fs && fs->mod) return true;
    if (fs && fs->ptx_failed) return rt_op_errf(errcode, errbuf, errsz, "ERR_CUDA", "FP4 PTX module is unavailable (an earlier load failed)");
    if (st->cu.is_capturing) return rt_op_errf(errcode, errbuf, errsz, "ERR_CAPTURE", "call FP4_LT_PREPARE before CUDA Graph capture");
    int maj = 0, min_cc = 0;
    if (!st->cu.cuDeviceGetAttribute ||
        st->cu.cuDeviceGetAttribute(&maj, 75, st->cu.dev) != CUDA_SUCCESS || maj < 8) {
        return rt_op_errf(errcode, errbuf, errsz, "ERR_UNSUPPORTED", "FP4 kernels require sm_80 or newer");
    }
    (void)st->cu.cuDeviceGetAttribute(&min_cc, 76, st->cu.dev);
    if (!fs) {
        fs = (RtFp4LtState *)calloc(1, sizeof(*fs));
        if (!fs) return rt_op_errf(errcode, errbuf, errsz, "ERR_OOM", "FP4 state host OOM");
        st->fp4_lt_state = fs;
        st->fp4_lt_teardown = rt_fp4_lt_shutdown;
    }
    fs->cc_major = maj;
    fs->cc_minor = min_cc;
#ifndef ALIEN_ML_HAVE_GENERATED_PTX
    fs->ptx_failed = true;
    return rt_op_errf(errcode, errbuf, errsz, "ERR_NO_CUDA", "FP4 Blackwell runtime built without generated PTX overlay");
#else
    CUmodule mod = NULL;
    CUresult cr = st->cu.cuModuleLoadDataEx(&mod, RT_FP4_BLACKWELL_PTX, 0, NULL, NULL);
    if (cr != CUDA_SUCCESS || !mod) {
        fs->ptx_failed = true;
        return rt_op_errf(errcode, errbuf, errsz, "ERR_CUDA", "FP4 PTX load failed: %d", (int)cr);
    }
    if (st->cu.cuModuleGetFunction(&fs->fn_gemv_m1_fast, mod, "alien_nvfp4_gemv_m1_fast") != CUDA_SUCCESS ||
        st->cu.cuModuleGetFunction(&fs->fn_swizzle_e4m3, mod, "alien_fp4_swizzle_e4m3") != CUDA_SUCCESS ||
        st->cu.cuModuleGetFunction(&fs->fn_mxfp4_to_nv_sf, mod, "alien_fp4_mxfp4_to_nv_sf") != CUDA_SUCCESS ||
        st->cu.cuModuleGetFunction(&fs->fn_quant_nvfp4, mod, "alien_fp4_quant_nvfp4") != CUDA_SUCCESS ||
        st->cu.cuModuleGetFunction(&fs->fn_quant_nvfp4_small_m, mod, "alien_fp4_quant_nvfp4_small_m") != CUDA_SUCCESS ||
        st->cu.cuModuleGetFunction(&fs->fn_rmsnorm_wide_bf16, mod, "alien_rmsnorm_wide_bf16") != CUDA_SUCCESS ||
        st->cu.cuModuleGetFunction(&fs->fn_swiglu_quant_nvfp4, mod, "alien_fp4_swiglu_quant_nvfp4") != CUDA_SUCCESS ||
        st->cu.cuModuleGetFunction(&fs->fn_swiglu_quant_small_m, mod, "alien_fp4_swiglu_quant_small_m") != CUDA_SUCCESS ||
        st->cu.cuModuleGetFunction(&fs->fn_res_rmsnorm_quant_nvfp4, mod, "alien_fp4_res_rmsnorm_quant_nvfp4") != CUDA_SUCCESS) {
        (void)st->cu.cuModuleUnload(mod);
        fs->ptx_failed = true;
        return rt_op_errf(errcode, errbuf, errsz, "ERR_CUDA", "FP4 PTX kernel lookup failed");
    }
    fs->mod = mod;
    return true;
#endif
}

static inline bool rt_fp4_lt_ensure_init(RtState *st, char *errcode, char *errbuf, size_t errsz) {
    if (!rt_fp4_lt_ensure_ptx(st, errcode, errbuf, errsz)) return false;
    RtFp4LtState *fs = (RtFp4LtState *)st->fp4_lt_state;
    if (fs->initialized) return true;
    if (st->cu.is_capturing) return rt_op_errf(errcode, errbuf, errsz, "ERR_CAPTURE", "call FP4_LT_PREPARE before CUDA Graph capture");
    if (!st->cublaslt) {
        char eb[256] = {0};
        (void)rt_cublaslt_init(st, eb, sizeof(eb));
    }
    if (!st->cublaslt || !st->cublaslt->handle) return rt_op_errf(errcode, errbuf, errsz, "ERR_UNSUPPORTED", "FP4_LT_GEMM requires libcublasLt (CUDA 12.8+)");
    struct RtCublasLt *lt = st->cublaslt;
    typedef size_t (*FnLtVer)(void);
    FnLtVer fn_ver = (FnLtVer)dlsym(lt->lib, "cublasLtGetVersion");
    fs->lt_version = fn_ver ? fn_ver() : 0;
    fs->has_hw_fp4 = (fs->cc_major >= 10) && (fs->lt_version >= 120800u);

    /* Allocate up to 256 MiB cuBLASLt workspace, degrading gracefully to 64/32 MiB on smaller GPUs. */
    size_t ws_try[3] = { RT_FP4_LT_WORKSPACE_BYTES, (size_t)64 * 1024 * 1024, (size_t)32 * 1024 * 1024 };
    if (fs->has_hw_fp4 && (!fs->ws_eager || !fs->ws_graph)) {
        size_t chosen = 0;
        for (int ti = 0; ti < 3; ++ti) {
            CUdeviceptr we = 0, wg = 0;
            if (st->cu.cuMemAlloc_v2(&we, ws_try[ti]) == CUDA_SUCCESS && we) {
                if (st->cu.cuMemAlloc_v2(&wg, ws_try[ti]) == CUDA_SUCCESS && wg) {
                    if (fs->ws_eager) (void)st->cu.cuMemFree_v2(fs->ws_eager);
                    if (fs->ws_graph) (void)st->cu.cuMemFree_v2(fs->ws_graph);
                    fs->ws_eager = we;
                    fs->ws_graph = wg;
                    chosen = ws_try[ti];
                    break;
                }
                (void)st->cu.cuMemFree_v2(we);
            }
        }
        if (chosen == 0) return rt_op_errf(errcode, errbuf, errsz, "ERR_OOM", "FP4 workspace alloc failed");
        fs->ws_cap_bytes = chosen;
    } else if (fs->ws_cap_bytes == 0) {
        fs->ws_cap_bytes = RT_FP4_LT_WORKSPACE_BYTES;
    }

    const uint64_t ws_max = (uint64_t)fs->ws_cap_bytes, ws_zero = 0;
    /* Retry-safe preference creation (L3: never leak descriptors across failed retries). */
    if (!fs->pref) {
        if (lt->pref_create(&fs->pref) != CUBLAS_STATUS_SUCCESS ||
            lt->pref_set(fs->pref, RT_LT_PREF_MAX_WORKSPACE_BYTES, &ws_max, sizeof(ws_max)) != CUBLAS_STATUS_SUCCESS) {
            if (fs->pref) { lt->pref_destroy(fs->pref); fs->pref = NULL; }
            return rt_op_errf(errcode, errbuf, errsz, "ERR_CUDA", "FP4 cuBLASLt preference creation failed");
        }
    }
    if (!fs->no_ws_pref) {
        if (lt->pref_create(&fs->no_ws_pref) != CUBLAS_STATUS_SUCCESS ||
            lt->pref_set(fs->no_ws_pref, RT_LT_PREF_MAX_WORKSPACE_BYTES, &ws_zero, sizeof(ws_zero)) != CUBLAS_STATUS_SUCCESS) {
            if (fs->no_ws_pref) { lt->pref_destroy(fs->no_ws_pref); fs->no_ws_pref = NULL; }
            return rt_op_errf(errcode, errbuf, errsz, "ERR_CUDA", "FP4 cuBLASLt no-workspace preference creation failed");
        }
    }
    if (fs->has_hw_fp4 && st->cu.cuEventCreate && st->cu.cuEventElapsedTime) {
        if (!fs->ev_start) (void)st->cu.cuEventCreate(&fs->ev_start, 0);
        if (!fs->ev_stop) (void)st->cu.cuEventCreate(&fs->ev_stop, 0);
    }
    fs->initialized = true;
    return true;
}

/* Wide BF16 RMSNorm (+ optional fused residual add) for frontier hidden widths D in (8192, 65536]. */
static bool rt_fp4_rmsnorm_wide_bf16(RtState *st, CUdeviceptr px, CUdeviceptr pr, CUdeviceptr pw,
                                     CUdeviceptr pxs, CUdeviceptr py, int M, int D, float eps,
                                     char *errcode, char *errbuf, size_t errsz) {
    if (!rt_fp4_lt_ensure_ptx(st, errcode, errbuf, errsz)) return false;
    RtFp4LtState *fs = (RtFp4LtState *)st->fp4_lt_state;
    uint32_t ud = (uint32_t)D;
    void *params[] = {&px, &pr, &pw, &pxs, &py, &ud, &eps};
    CUresult cr = st->cu.cuLaunchKernel(fs->fn_rmsnorm_wide_bf16, (unsigned)M, 1u, 1u, 256u, 1u, 1u,
                                        0u, st->cu.stream, params, NULL);
    if (cr != CUDA_SUCCESS) {
        rt_cgraph_mark_failed(st);
        return rt_op_errf(errcode, errbuf, errsz, "ERR_CUDA", "alien_rmsnorm_wide_bf16 launch failed: %d", (int)cr);
    }
    st->cuda_launches++;
    return true;
}

/* Fast 4-rows/warp HBM3e NVFP4 M=1 GEMV hook (called by rt_nvfp4_matmul for unswizzled legacy W). */
static inline int rt_fp4_try_gemv_m1_fast(RtState *st, CUdeviceptr px, CUdeviceptr pw, CUdeviceptr ps1,
                                          CUdeviceptr ps2, CUdeviceptr pr, CUdeviceptr po,
                                          uint32_t N, uint32_t K, char *errcode, char *errbuf, size_t errsz) {
    const char *dis = getenv("ALIEN_ML_NVFP4_FAST_GEMV");
    if (dis && strcmp(dis, "0") == 0) return 0;
    if ((K & 31u) != 0u || (px & 15ULL) != 0ULL || (pw & 15ULL) != 0ULL || (ps1 & 1ULL) != 0ULL) return 0;
    RtFp4LtState *fs = (RtFp4LtState *)st->fp4_lt_state;
    if (!fs || !fs->fn_gemv_m1_fast) {
        if (st->cu.is_capturing) return 0;
        char ec[64] = {0}, eb[256] = {0};
        if (!rt_fp4_lt_ensure_ptx(st, ec, eb, sizeof(eb))) return 0;
        fs = (RtFp4LtState *)st->fp4_lt_state;
    }
    unsigned gx = (unsigned)(((uint64_t)N + 3ULL) / 4ULL);
    void *params[] = {&px, &pw, &ps1, &ps2, &pr, &po, &N, &K};
    CUresult cr = st->cu.cuLaunchKernel(fs->fn_gemv_m1_fast, gx, 1u, 1u, 128u, 1u, 1u, 0u, st->cu.stream, params, NULL);
    if (cr != CUDA_SUCCESS) {
        rt_cgraph_mark_failed(st);
        rt_op_errf(errcode, errbuf, errsz, "ERR_CUDA", "alien_nvfp4_gemv_m1_fast launch failed: %d", (int)cr); return -1;
    }
    st->cuda_launches++;
    return 1;
}

static inline bool rt_fp4_slot_overlap(const RtSlot *a, const RtSlot *b) {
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

static inline RtFp4LtEntry *rt_fp4_lt_lookup_or_prepare(RtState *st, RtFp4LtState *fs, const RtFp4LtKey *key,
                                                        CUdeviceptr pa, CUdeviceptr pb, CUdeviceptr psa,
                                                        CUdeviceptr psb, float alpha) {
    struct RtCublasLt *lt = st->cublaslt;
    RtFp4LtEntry *lru = &fs->cache[0];
    for (int i = 0; i < RT_FP4_LT_CACHE_SIZE; ++i) {
        RtFp4LtEntry *e = &fs->cache[i];
        if (e->used && e->key.m == key->m && e->key.n == key->n && e->key.k == key->k &&
            e->key.d_cu_dt == key->d_cu_dt && e->key.scale_mode == key->scale_mode &&
            e->key.has_c == key->has_c) {
            e->used = ++fs->clock;
            return e;
        }
        if (e->used < lru->used) lru = e;
    }
    if (st->cu.is_capturing) return NULL;
    rt_fp4_entry_destroy(lt, lru);

    RtFp4LtEntry f = {.key = *key};
    int32_t tr_t = CUBLAS_OP_T, tr_n = CUBLAS_OP_N, sm = key->scale_mode;
    const void *p_sb = (const void *)(uintptr_t)psb;
    const void *p_sa = (const void *)(uintptr_t)psa;
    bool ok = lt->op_create(&f.op, CUBLAS_COMPUTE_32F, CUDA_R_32F) == CUBLAS_STATUS_SUCCESS &&
              lt->op_set(f.op, RT_LT_DESC_TRANSA, &tr_t, sizeof(tr_t)) == CUBLAS_STATUS_SUCCESS &&
              lt->op_set(f.op, RT_LT_DESC_TRANSB, &tr_n, sizeof(tr_n)) == CUBLAS_STATUS_SUCCESS &&
              lt->op_set(f.op, (RtLtOpAttr)RT_FP4_DESC_A_SCALE_MODE, &sm, sizeof(sm)) == CUBLAS_STATUS_SUCCESS &&
              lt->op_set(f.op, (RtLtOpAttr)RT_FP4_DESC_B_SCALE_MODE, &sm, sizeof(sm)) == CUBLAS_STATUS_SUCCESS &&
              lt->op_set(f.op, (RtLtOpAttr)RT_FP4_DESC_A_SCALE_POINTER, &p_sb, sizeof(p_sb)) == CUBLAS_STATUS_SUCCESS &&
              lt->op_set(f.op, (RtLtOpAttr)RT_FP4_DESC_B_SCALE_POINTER, &p_sa, sizeof(p_sa)) == CUBLAS_STATUS_SUCCESS &&
              lt->layout_create(&f.la, RT_FP4_CUDA_R_4F_E2M1, (uint64_t)key->k, (uint64_t)key->n, key->k) == CUBLAS_STATUS_SUCCESS &&
              lt->layout_create(&f.lb, RT_FP4_CUDA_R_4F_E2M1, (uint64_t)key->k, (uint64_t)key->m, key->k) == CUBLAS_STATUS_SUCCESS &&
              lt->layout_create(&f.lc, (cudaDataType_t)key->d_cu_dt, (uint64_t)key->n, (uint64_t)key->m, key->n) == CUBLAS_STATUS_SUCCESS;

    bool found = false;
    RtLtHeuristic hs[RT_FP4_LT_HEUR_MAX];
    int cnt = 0;
    size_t ws_cap = fs->ws_cap_bytes ? fs->ws_cap_bytes : RT_FP4_LT_WORKSPACE_BYTES;
    if (ok && lt->heuristic(lt->handle, f.op, f.la, f.lb, f.lc, f.lc,
                            fs->pref, RT_FP4_LT_HEUR_MAX, hs, &cnt) == CUBLAS_STATUS_SUCCESS && cnt > 0) {
        if (cnt > RT_FP4_LT_HEUR_MAX) cnt = RT_FP4_LT_HEUR_MAX;
        int best_i = -1;
        for (int i = 0; i < cnt; ++i) {
            if (hs[i].state == CUBLAS_STATUS_SUCCESS && hs[i].workspace_size <= ws_cap) {
                if (best_i < 0) best_i = i;
                if (!f.has_no_ws && hs[i].workspace_size == 0) {
                    f.no_ws_algo = hs[i].algo;
                    f.has_no_ws = true;
                }
            }
        }
        int heur0_i = best_i;
        /* Empirically autotune up to RT_FP4_LT_HEUR_MAX (64) candidates into a temporary scratch output buffer
         * (skipped under SET_DETERMINISTIC 1 so heuristic #0 stays bitwise reproducible across runs). */
        if (best_i >= 0 && cnt > 1 && !st->cu.is_capturing && !st->deterministic && fs->ev_start && fs->ev_stop &&
            st->cu.cuEventRecord && st->cu.cuEventSynchronize && st->cu.cuEventElapsedTime) {
            size_t elem_b = (key->d_cu_dt == (int)CUDA_R_32F) ? 4u : 2u;
            size_t tune_bytes = (size_t)key->m * (size_t)key->n * elem_b;
            CUdeviceptr tune_d = 0;
            if (tune_bytes > 0 && tune_bytes <= ((size_t)1024 * 1024 * 1024) &&
                st->cu.cuMemAlloc_v2(&tune_d, tune_bytes) == CUDA_SUCCESS && tune_d) {
                float zero_beta = 0.0f;
                /* Hybrid accuracy/TDP sweep:
                 *  - <= 5e11 FLOPs (e.g. 4096^3): light 3-rep pre-warm + fast 1-probe screen (>1.20x pruned) +
                 *    median of 3 batched timings (24 reps -> ~2 ms total, zero jitter & zero TDP droop).
                 *  - > 5e11 FLOPs (8192^3 / 8192x28672): ultra-lean 1 warmup + 1 batched pair of 2 reps (~4-10 ms
                 *    total) so Blackwell GPUs stay cool across back-to-back NVFP4 & MXFP4 shapes. */
                double flops = 2.0 * (double)key->m * (double)key->n * (double)key->k;
                uint64_t deadline = rt_fp4_now_ns() + RT_FP4_LT_TUNE_BUDGET_NS;
                float best_ms = 1e30f;
                if (flops <= 5.0e11) {
                    int first_i = best_i;
                    void *ws0 = hs[first_i].workspace_size ? (void *)(uintptr_t)fs->ws_eager : NULL;
                    for (int pw = 0; pw < 3; ++pw) {
                        (void)lt->matmul(lt->handle, f.op, &alpha, (const void *)(uintptr_t)pb, f.la,
                                         (const void *)(uintptr_t)pa, f.lb, &zero_beta,
                                         (const void *)(uintptr_t)tune_d, f.lc,
                                         (void *)(uintptr_t)tune_d, f.lc, &hs[first_i].algo, ws0,
                                         hs[first_i].workspace_size, st->cu.stream);
                    }
                    (void)st->cu.cuStreamSynchronize(st->cu.stream);
                    const int probe_rep = 8;
                    const int n_rep = 24;
                    int top_i[4] = {first_i, -1, -1, -1};
                    float top_ms[4] = {1e30f, 1e30f, 1e30f, 1e30f};
                    int n_top = 0;
                    for (int i = 0; i < cnt; ++i) {
                        if (hs[i].state != CUBLAS_STATUS_SUCCESS || hs[i].workspace_size > ws_cap) continue;
                        if (i > 0 && rt_fp4_now_ns() > deadline) break;
                        void *ws = hs[i].workspace_size ? (void *)(uintptr_t)fs->ws_eager : NULL;
                        bool ok_c = true;
                        if (lt->matmul(lt->handle, f.op, &alpha, (const void *)(uintptr_t)pb, f.la,
                                       (const void *)(uintptr_t)pa, f.lb, &zero_beta,
                                       (const void *)(uintptr_t)tune_d, f.lc,
                                       (void *)(uintptr_t)tune_d, f.lc, &hs[i].algo, ws, hs[i].workspace_size,
                                       st->cu.stream) != CUBLAS_STATUS_SUCCESS) ok_c = false;
                        if (!ok_c) continue;
                        float p_ms = 0.0f;
                        if (st->cu.cuEventRecord(fs->ev_start, st->cu.stream) != CUDA_SUCCESS) continue;
                        for (int rr = 0; rr < probe_rep; ++rr) {
                            if (lt->matmul(lt->handle, f.op, &alpha, (const void *)(uintptr_t)pb, f.la,
                                           (const void *)(uintptr_t)pa, f.lb, &zero_beta,
                                           (const void *)(uintptr_t)tune_d, f.lc,
                                           (void *)(uintptr_t)tune_d, f.lc, &hs[i].algo, ws, hs[i].workspace_size,
                                           st->cu.stream) != CUBLAS_STATUS_SUCCESS) { ok_c = false; break; }
                        }
                        if (!ok_c ||
                            st->cu.cuEventRecord(fs->ev_stop, st->cu.stream) != CUDA_SUCCESS ||
                            st->cu.cuEventSynchronize(fs->ev_stop) != CUDA_SUCCESS ||
                            st->cu.cuEventElapsedTime(&p_ms, fs->ev_start, fs->ev_stop) != CUDA_SUCCESS ||
                            !(p_ms > 0.0f && isfinite(p_ms))) continue;
                        p_ms /= (float)probe_rep;
                        if (n_top < 4 || p_ms < top_ms[n_top - 1]) {
                            int pos = n_top < 4 ? n_top++ : 3;
                            while (pos > 0 && p_ms < top_ms[pos - 1]) {
                                top_ms[pos] = top_ms[pos - 1];
                                top_i[pos] = top_i[pos - 1];
                                --pos;
                            }
                            top_ms[pos] = p_ms;
                            top_i[pos] = i;
                        }
                    }
                    /* Ensure heuristic #0 is always included in Pass 2 head-to-head ranking (immune to cool-down drift). */
                    bool has_first = false;
                    for (int k = 0; k < n_top; ++k) if (top_i[k] == first_i) has_first = true;
                    if (!has_first) {
                        if (n_top < 4) top_i[n_top++] = first_i;
                        else top_i[3] = first_i;
                    }
                    for (int k = 0; k < n_top; ++k) {
                        int ci = top_i[k];
                        if (ci < 0) continue;
                        void *ws = hs[ci].workspace_size ? (void *)(uintptr_t)fs->ws_eager : NULL;
                        bool ok_c = (lt->matmul(lt->handle, f.op, &alpha, (const void *)(uintptr_t)pb, f.la,
                                                (const void *)(uintptr_t)pa, f.lb, &zero_beta,
                                                (const void *)(uintptr_t)tune_d, f.lc,
                                                (void *)(uintptr_t)tune_d, f.lc, &hs[ci].algo, ws, hs[ci].workspace_size,
                                                st->cu.stream) == CUBLAS_STATUS_SUCCESS);
                        float ms_s[3];
                        for (int s = 0; ok_c && s < 3; ++s) {
                            if (st->cu.cuEventRecord(fs->ev_start, st->cu.stream) != CUDA_SUCCESS) { ok_c = false; break; }
                            for (int rr = 0; rr < n_rep; ++rr) {
                                if (lt->matmul(lt->handle, f.op, &alpha, (const void *)(uintptr_t)pb, f.la,
                                               (const void *)(uintptr_t)pa, f.lb, &zero_beta,
                                               (const void *)(uintptr_t)tune_d, f.lc,
                                               (void *)(uintptr_t)tune_d, f.lc, &hs[ci].algo, ws, hs[ci].workspace_size,
                                               st->cu.stream) != CUBLAS_STATUS_SUCCESS) { ok_c = false; break; }
                            }
                            if (!ok_c ||
                                st->cu.cuEventRecord(fs->ev_stop, st->cu.stream) != CUDA_SUCCESS ||
                                st->cu.cuEventSynchronize(fs->ev_stop) != CUDA_SUCCESS ||
                                st->cu.cuEventElapsedTime(&ms_s[s], fs->ev_start, fs->ev_stop) != CUDA_SUCCESS ||
                                !(ms_s[s] > 0.0f && isfinite(ms_s[s]))) {
                                ok_c = false; break;
                            }
                            ms_s[s] /= (float)n_rep;
                        }
                        if (!ok_c) continue;
                        if (ms_s[0] > ms_s[1]) { float t = ms_s[0]; ms_s[0] = ms_s[1]; ms_s[1] = t; }
                        if (ms_s[1] > ms_s[2]) { float t = ms_s[1]; ms_s[1] = ms_s[2]; ms_s[2] = t; }
                        if (ms_s[0] > ms_s[1]) { float t = ms_s[0]; ms_s[0] = ms_s[1]; ms_s[1] = t; }
                        if (ms_s[1] < best_ms) { best_ms = ms_s[1]; best_i = ci; }
                    }
                } else {
                    /* Two-pass low-TDP sweep for > 5e11 FLOPs:
                     *  Pass 1: 1 warmup + 2-rep screen across candidates, tracking the top-4 finalists.
                     *  Pass 2: head-to-head median-of-3 (2-rep each) on only the top-4 finalists in matched
                     *          thermal state (immune to single-sample clock-blip mispicks). */
                    int top_i[4] = {best_i, -1, -1, -1};
                    float top_ms[4] = {1e30f, 1e30f, 1e30f, 1e30f};
                    int n_top = 0;
                    for (int i = 0; i < cnt; ++i) {
                        if (hs[i].state != CUBLAS_STATUS_SUCCESS || hs[i].workspace_size > ws_cap) continue;
                        if (i > 0 && rt_fp4_now_ns() > deadline) break;
                        void *ws = hs[i].workspace_size ? (void *)(uintptr_t)fs->ws_eager : NULL;
                        if (lt->matmul(lt->handle, f.op, &alpha, (const void *)(uintptr_t)pb, f.la,
                                       (const void *)(uintptr_t)pa, f.lb, &zero_beta,
                                       (const void *)(uintptr_t)tune_d, f.lc,
                                       (void *)(uintptr_t)tune_d, f.lc, &hs[i].algo, ws, hs[i].workspace_size,
                                       st->cu.stream) != CUBLAS_STATUS_SUCCESS) continue;
                        float ms = 0.0f;
                        bool ok_c = (st->cu.cuEventRecord(fs->ev_start, st->cu.stream) == CUDA_SUCCESS);
                        for (int rr = 0; ok_c && rr < 2; ++rr) {
                            if (lt->matmul(lt->handle, f.op, &alpha, (const void *)(uintptr_t)pb, f.la,
                                           (const void *)(uintptr_t)pa, f.lb, &zero_beta,
                                           (const void *)(uintptr_t)tune_d, f.lc,
                                           (void *)(uintptr_t)tune_d, f.lc, &hs[i].algo, ws, hs[i].workspace_size,
                                           st->cu.stream) != CUBLAS_STATUS_SUCCESS) ok_c = false;
                        }
                        if (!ok_c ||
                            st->cu.cuEventRecord(fs->ev_stop, st->cu.stream) != CUDA_SUCCESS ||
                            st->cu.cuEventSynchronize(fs->ev_stop) != CUDA_SUCCESS ||
                            st->cu.cuEventElapsedTime(&ms, fs->ev_start, fs->ev_stop) != CUDA_SUCCESS ||
                            !(ms > 0.0f && isfinite(ms))) continue;
                        ms *= 0.5f;
                        if (n_top < 4 || ms < top_ms[n_top - 1]) {
                            int pos = n_top < 4 ? n_top++ : 3;
                            while (pos > 0 && ms < top_ms[pos - 1]) {
                                top_ms[pos] = top_ms[pos - 1];
                                top_i[pos] = top_i[pos - 1];
                                --pos;
                            }
                            top_ms[pos] = ms;
                            top_i[pos] = i;
                        }
                    }
                    for (int k = 0; k < n_top; ++k) {
                        int ci = top_i[k];
                        if (ci < 0) continue;
                        void *ws = hs[ci].workspace_size ? (void *)(uintptr_t)fs->ws_eager : NULL;
                        if (lt->matmul(lt->handle, f.op, &alpha, (const void *)(uintptr_t)pb, f.la,
                                       (const void *)(uintptr_t)pa, f.lb, &zero_beta,
                                       (const void *)(uintptr_t)tune_d, f.lc,
                                       (void *)(uintptr_t)tune_d, f.lc, &hs[ci].algo, ws, hs[ci].workspace_size,
                                       st->cu.stream) != CUBLAS_STATUS_SUCCESS) continue;
                        float ms_s[3];
                        bool ok_c = true;
                        for (int s = 0; ok_c && s < 3; ++s) {
                            if (st->cu.cuEventRecord(fs->ev_start, st->cu.stream) != CUDA_SUCCESS) { ok_c = false; break; }
                            for (int rr = 0; rr < 2; ++rr) {
                                if (lt->matmul(lt->handle, f.op, &alpha, (const void *)(uintptr_t)pb, f.la,
                                               (const void *)(uintptr_t)pa, f.lb, &zero_beta,
                                               (const void *)(uintptr_t)tune_d, f.lc,
                                               (void *)(uintptr_t)tune_d, f.lc, &hs[ci].algo, ws, hs[ci].workspace_size,
                                               st->cu.stream) != CUBLAS_STATUS_SUCCESS) { ok_c = false; break; }
                            }
                            if (!ok_c ||
                                st->cu.cuEventRecord(fs->ev_stop, st->cu.stream) != CUDA_SUCCESS ||
                                st->cu.cuEventSynchronize(fs->ev_stop) != CUDA_SUCCESS ||
                                st->cu.cuEventElapsedTime(&ms_s[s], fs->ev_start, fs->ev_stop) != CUDA_SUCCESS ||
                                !(ms_s[s] > 0.0f && isfinite(ms_s[s]))) { ok_c = false; break; }
                            ms_s[s] *= 0.5f;
                        }
                        if (!ok_c) continue;
                        if (ms_s[0] > ms_s[1]) { float t = ms_s[0]; ms_s[0] = ms_s[1]; ms_s[1] = t; }
                        if (ms_s[1] > ms_s[2]) { float t = ms_s[1]; ms_s[1] = ms_s[2]; ms_s[2] = t; }
                        if (ms_s[0] > ms_s[1]) { float t = ms_s[0]; ms_s[0] = ms_s[1]; ms_s[1] = t; }
                        if (ms_s[1] < best_ms) { best_ms = ms_s[1]; best_i = ci; }
                    }
                }
                (void)st->cu.cuStreamSynchronize(st->cu.stream);
                (void)st->cu.cuMemFree_v2(tune_d);
                f.tuned = true;
            }
        }
        if (best_i >= 0) {
            f.algo = hs[best_i].algo;
            f.ws_bytes = hs[best_i].workspace_size;
            f.det_algo = hs[heur0_i].algo;
            f.det_ws_bytes = hs[heur0_i].workspace_size;
            found = true;
        }
    }
    if (ok && !f.has_no_ws) {
        RtLtHeuristic h0;
        int c0 = 0;
        if (lt->heuristic(lt->handle, f.op, f.la, f.lb, f.lc, f.lc, fs->no_ws_pref, 1, &h0, &c0) == CUBLAS_STATUS_SUCCESS &&
            c0 == 1 && h0.state == CUBLAS_STATUS_SUCCESS && h0.workspace_size == 0) {
            f.no_ws_algo = h0.algo;
            f.has_no_ws = true;
            if (!found) { f.algo = h0.algo; f.ws_bytes = 0; f.det_algo = h0.algo; f.det_ws_bytes = 0; found = true; }
        }
    }
    if (!found) {
        rt_fp4_entry_destroy(lt, &f);
        f.key = *key;
        f.valid = false;
    } else {
        f.valid = true;
    }
    f.used = ++fs->clock;
    *lru = f;
    return lru;
}

static inline int rt_fp4_lt_gemm_verb(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    /* mode a b sa sb c|0 d M N K alpha beta */
    bool is_nv = strcmp(a[0], "nvfp4") == 0;
    bool is_mx = strcmp(a[0], "mxfp4") == 0;
    if (!is_nv && !is_mx) { rt_op_errf(errcode, errbuf, errsz, "ERR_PARSE", "FP4_LT_GEMM mode must be nvfp4 or mxfp4"); return -1; }
    uint64_t ha = 0, hb = 0, hsa = 0, hsb = 0, hc = 0, hd = 0;
    int M = 0, N = 0, K = 0;
    double al_d = 1.0, be_d = 0.0;
    if (!rt_parse_u64(a[1], &ha) || !rt_parse_u64(a[2], &hb) || !rt_parse_u64(a[3], &hsa) ||
        !rt_parse_u64(a[4], &hsb) || !rt_parse_u64(a[5], &hc) || !rt_parse_u64(a[6], &hd) ||
        !rt_parse_int(a[7], &M) || !rt_parse_int(a[8], &N) || !rt_parse_int(a[9], &K) ||
        !rt_parse_f64_str(a[10], &al_d) || !rt_parse_f64_str(a[11], &be_d) ||
        !isfinite(al_d) || !isfinite(be_d) || !isfinite((float)al_d) || !isfinite((float)be_d) ||
        M < 1 || M > INT_MAX - 15 || N < 16 || K < 32 || (N & 15) != 0 || (K & 31) != 0) {
        rt_op_errf(errcode, errbuf, errsz, "ERR_INVALID_ARG", "FP4_LT_GEMM: bad args/dims (need M>=1, N%%16==0, K%%32==0, finite f32 alpha/beta)"); return -1;
    }
    /* H3: Support M >= 1 on Blackwell tcgen05 via zero-copy M_exec = ceil16(M) when caller allocates
     * ceil16(M) rows for A/D(/C); FP4 E2M1 has no NaN/Inf patterns and SFA rows >= M are zero-padded. */
    int M_exec = (int)(((uint64_t)M + 15ULL) & ~15ULL);
    uint64_t a_need = 0, b_need = 0, d_need = 0, sfa_need = 0, sfb_need = 0;
    uint64_t pad_m = ((uint64_t)M_exec + 127ULL) & ~127ULL;
    uint64_t pad_n = ((uint64_t)N + 127ULL) & ~127ULL;
    uint64_t pad_k16 = (((uint64_t)(K >> 4)) + 3ULL) & ~3ULL;
    if (__builtin_mul_overflow((uint64_t)M_exec, (uint64_t)(K >> 1), &a_need) ||
        __builtin_mul_overflow((uint64_t)N, (uint64_t)(K >> 1), &b_need) ||
        __builtin_mul_overflow((uint64_t)M_exec, (uint64_t)N, &d_need) ||
        __builtin_mul_overflow(pad_m, pad_k16, &sfa_need) ||
        __builtin_mul_overflow(pad_n, pad_k16, &sfb_need)) {
        rt_op_errf(errcode, errbuf, errsz, "ERR_INVALID_ARG", "FP4_LT_GEMM: shape overflow"); return -1;
    }
    if (!rt_fp4_lt_ensure_init(st, errcode, errbuf, errsz)) return -1;
    RtFp4LtState *fs = (RtFp4LtState *)st->fp4_lt_state;
    if (!fs->has_hw_fp4) { rt_op_errf(errcode, errbuf, errsz, "ERR_UNSUPPORTED", "FP4_LT_GEMM requires Blackwell (sm_100+) and cuBLASLt >= 12.8"); return -1; }
    RtSlot *sa = rt_lookup_handle(st, ha), *sb = rt_lookup_handle(st, hb);
    RtSlot *sfa = rt_lookup_handle(st, hsa), *sfb = rt_lookup_handle(st, hsb);
    RtSlot *sd = rt_lookup_handle(st, hd);
    RtSlot *sc = hc ? rt_lookup_handle(st, hc) : NULL;
    if (!sa || !sb || !sfa || !sfb || !sd || (hc && !sc) ||
        !sa->is_cuda || !sb->is_cuda || !sfa->is_cuda || !sfb->is_cuda || !sd->is_cuda || (sc && !sc->is_cuda) ||
        sa->dtype != DT_U8 || sb->dtype != DT_U8 || sfa->dtype != DT_U8 || sfb->dtype != DT_U8 ||
        (sd->dtype != DT_BF16 && sd->dtype != DT_F32) || (sc && sc->dtype != sd->dtype)) {
        rt_op_errf(errcode, errbuf, errsz, "ERR_INVALID_ARG", "FP4_LT_GEMM: bad slot handles or dtypes"); return -1;
    }
    if (be_d != 0.0 && !sc) { rt_op_errf(errcode, errbuf, errsz, "ERR_INVALID_ARG", "FP4_LT_GEMM: beta != 0 requires non-zero C handle"); return -1; }
    if ((uint64_t)sa->numel < a_need || (uint64_t)sb->numel < b_need ||
        (uint64_t)sfa->numel < sfa_need || (uint64_t)sfb->numel < sfb_need ||
        (uint64_t)sd->numel < d_need || (sc && (uint64_t)sc->numel < d_need) ||
        ((uint64_t)sa->dev_ptr & 15ULL) || ((uint64_t)sb->dev_ptr & 15ULL) ||
        ((uint64_t)sfa->dev_ptr & 15ULL) || ((uint64_t)sfb->dev_ptr & 15ULL) ||
        ((uint64_t)sd->dev_ptr & 15ULL) || (sc && ((uint64_t)sc->dev_ptr & 15ULL)) ||
        rt_fp4_slot_overlap(sd, sa) || rt_fp4_slot_overlap(sd, sb) ||
        rt_fp4_slot_overlap(sd, sfa) || rt_fp4_slot_overlap(sd, sfb) ||
        (sc && sc != sd && rt_fp4_slot_overlap(sd, sc))) {
        rt_op_errf(errcode, errbuf, errsz, "ERR_INVALID_ARG", "FP4_LT_GEMM: slot size (need ceil16(M) rows), alignment or alias violation"); return -1;
    }
    int scale_mode = RT_FP4_LT_SCALE_VEC16_UE4M3;
    int d_cu_dt = (sd->dtype == DT_BF16) ? (int)CUDA_R_16BF : (int)CUDA_R_32F;
    RtFp4LtKey key = {.m = M_exec, .n = N, .k = K, .d_cu_dt = d_cu_dt, .scale_mode = scale_mode, .has_c = (be_d != 0.0) ? 1 : 0};
    float alpha = (float)al_d, beta = (float)be_d;
    CUdeviceptr pc_ptr = sc ? sc->dev_ptr : sd->dev_ptr;
    RtFp4LtEntry *e = rt_fp4_lt_lookup_or_prepare(st, fs, &key, sa->dev_ptr, sb->dev_ptr,
                                                  sfa->dev_ptr, sfb->dev_ptr, alpha);
    if (!e || !e->valid) { rt_op_errf(errcode, errbuf, errsz, st->cu.is_capturing ? "ERR_CAPTURE" : "ERR_UNSUPPORTED", "FP4_LT_GEMM: no cuBLASLt FP4 heuristic for %dx%dx%d", M_exec, N, K); return -1; }
    struct RtCublasLt *lt = st->cublaslt;
    const void *p_sb = (const void *)(uintptr_t)sfb->dev_ptr;
    const void *p_sa = (const void *)(uintptr_t)sfa->dev_ptr;
    if (lt->op_set(e->op, (RtLtOpAttr)RT_FP4_DESC_A_SCALE_POINTER, &p_sb, sizeof(p_sb)) != CUBLAS_STATUS_SUCCESS ||
        lt->op_set(e->op, (RtLtOpAttr)RT_FP4_DESC_B_SCALE_POINTER, &p_sa, sizeof(p_sa)) != CUBLAS_STATUS_SUCCESS) {
        rt_cgraph_mark_failed(st);
        rt_op_errf(errcode, errbuf, errsz, "ERR_CUDA", "FP4_LT_GEMM: failed binding scale pointers"); return -1;
    }
    const RtLtAlgo *algo = st->deterministic ? &e->det_algo : &e->algo;
    size_t ws_bytes = st->deterministic ? e->det_ws_bytes : e->ws_bytes;
    void *ws = NULL;
    if (ws_bytes > 0) {
        if (st->cu.is_capturing) {
            if (fs->ws_graph) ws = (void *)(uintptr_t)fs->ws_graph;
            else if (e->has_no_ws) { algo = &e->no_ws_algo; ws_bytes = 0; }
            else {
                rt_cgraph_mark_failed(st);
                rt_op_errf(errcode, errbuf, errsz, "ERR_CAPTURE", "FP4_LT_GEMM: no capture workspace"); return -1;
            }
        } else {
            ws = (void *)(uintptr_t)fs->ws_eager;
        }
    }
    cublasStatus_t cs = lt->matmul(lt->handle, e->op, &alpha, (const void *)(uintptr_t)sb->dev_ptr, e->la,
                                   (const void *)(uintptr_t)sa->dev_ptr, e->lb, &beta,
                                   (const void *)(uintptr_t)pc_ptr, e->lc, (void *)(uintptr_t)sd->dev_ptr, e->lc,
                                   algo, ws, ws_bytes, st->cu.stream);
    if (cs != CUBLAS_STATUS_SUCCESS) {
        rt_cgraph_mark_failed(st);
        rt_op_errf(errcode, errbuf, errsz, "ERR_CUDA", "FP4_LT_GEMM cublasLtMatmul failed: status=%d", (int)cs); return -1;
    }
    st->cublas_calls++;
    return 1;
}

static inline int rt_fp4_swizzle_sf_verb(RtState *st, char **a, int narg, char *errcode, char *errbuf, size_t errsz) {
    /* mode sf_in sf_out rows K [exp_shift] */
    bool is_nv = strcmp(a[0], "nvfp4") == 0;
    bool is_mx = strcmp(a[0], "mxfp4") == 0;
    uint64_t hi = 0, ho = 0;
    int rows = 0, K = 0, exp_shift = 0;
    if ((!is_nv && !is_mx) || !rt_parse_u64(a[1], &hi) || !rt_parse_u64(a[2], &ho) ||
        !rt_parse_int(a[3], &rows) || !rt_parse_int(a[4], &K) ||
        (narg == 6 && !rt_parse_int(a[5], &exp_shift)) ||
        rows < 1 || K < 32 || (K & 31) != 0 || exp_shift < -127 || exp_shift > 127) {
        rt_op_errf(errcode, errbuf, errsz, "ERR_INVALID_ARG", "FP4_SWIZZLE_SF expects mode sf_in sf_out rows K [exp_shift in -127..127]"); return -1;
    }
    uint64_t cols_nv64 = (uint64_t)(K >> 4);
    uint64_t in_cols64 = is_nv ? cols_nv64 : (uint64_t)(K >> 5);
    uint64_t pad_r64 = ((uint64_t)rows + 127ULL) & ~127ULL;
    uint64_t pad_c64 = (cols_nv64 + 3ULL) & ~3ULL;
    uint64_t in_need = 0, out_need = 0;
    if (pad_r64 > UINT32_MAX || pad_c64 > UINT32_MAX ||
        __builtin_mul_overflow((uint64_t)rows, in_cols64, &in_need) ||
        __builtin_mul_overflow(pad_r64, pad_c64, &out_need) ||
        out_need > UINT64_MAX - 255ULL || ((out_need + 255ULL) / 256ULL) > 0x7fffffffULL) {
        rt_op_errf(errcode, errbuf, errsz, "ERR_INVALID_ARG", "FP4_SWIZZLE_SF: shape/grid overflow"); return -1;
    }
    if (!rt_fp4_lt_ensure_ptx(st, errcode, errbuf, errsz)) return -1;
    RtFp4LtState *fs = (RtFp4LtState *)st->fp4_lt_state;
    RtSlot *si = rt_lookup_handle(st, hi), *so = rt_lookup_handle(st, ho);
    uint32_t cols_nv = (uint32_t)cols_nv64;
    uint32_t pad_r = (uint32_t)pad_r64;
    uint32_t pad_c = (uint32_t)pad_c64;
    if (!si || !so || !si->is_cuda || !so->is_cuda || si->dtype != DT_U8 || so->dtype != DT_U8 ||
        (uint64_t)si->numel < in_need || (uint64_t)so->numel < out_need || rt_fp4_slot_overlap(si, so)) {
        rt_op_errf(errcode, errbuf, errsz, "ERR_INVALID_ARG", "FP4_SWIZZLE_SF: bad slot dtype, size or alias"); return -1;
    }
    CUdeviceptr pi = si->dev_ptr, po = so->dev_ptr;
    uint32_t ur = (uint32_t)rows;
    unsigned gx = (unsigned)((out_need + 255ULL) / 256ULL);
    CUresult cr;
    if (is_nv) {
        void *params[] = {&pi, &po, &ur, &cols_nv, &pad_r, &pad_c};
        cr = st->cu.cuLaunchKernel(fs->fn_swizzle_e4m3, gx, 1u, 1u, 256u, 1u, 1u, 0u, st->cu.stream, params, NULL);
    } else {
        void *params[] = {&pi, &po, &ur, &cols_nv, &pad_r, &pad_c, &exp_shift};
        cr = st->cu.cuLaunchKernel(fs->fn_mxfp4_to_nv_sf, gx, 1u, 1u, 256u, 1u, 1u, 0u, st->cu.stream, params, NULL);
    }
    if (cr != CUDA_SUCCESS) {
        rt_cgraph_mark_failed(st);
        rt_op_errf(errcode, errbuf, errsz, "ERR_CUDA", "FP4_SWIZZLE_SF launch failed: %d", (int)cr); return -1;
    }
    st->cuda_launches++;
    return 1;
}

static inline int rt_fp4_quant_nvfp4_verb(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    /* x q sf_swiz s2|0 M K (L7: K >= 32 and K % 32 == 0, consistent with FP4_SWIZZLE_SF & FP4_LT_GEMM). */
    uint64_t hx = 0, hq = 0, hsf = 0, hs2 = 0;
    int M = 0, K = 0;
    if (!rt_parse_u64(a[0], &hx) || !rt_parse_u64(a[1], &hq) || !rt_parse_u64(a[2], &hsf) ||
        !rt_parse_u64(a[3], &hs2) || !rt_parse_int(a[4], &M) || !rt_parse_int(a[5], &K) ||
        M < 1 || K < 32 || (K & 31) != 0) {
        rt_op_errf(errcode, errbuf, errsz, "ERR_INVALID_ARG", "FP4_QUANT_NVFP4 expects x q sf_swiz s2|0 M K (M>=1, K%%32==0)"); return -1;
    }
    uint64_t pad_m64 = ((uint64_t)M + 127ULL) & ~127ULL;
    uint64_t pad_c64 = (((uint64_t)(K >> 4)) + 3ULL) & ~3ULL;
    uint64_t x_need = 0, q_need = 0, sf_need = 0;
    if (pad_m64 > UINT32_MAX || pad_c64 > UINT32_MAX ||
        __builtin_mul_overflow((uint64_t)M, (uint64_t)K, &x_need) ||
        __builtin_mul_overflow((uint64_t)M, (uint64_t)(K >> 1), &q_need) ||
        __builtin_mul_overflow(pad_m64, pad_c64, &sf_need) ||
        sf_need > UINT64_MAX - 255ULL || ((sf_need + 255ULL) / 256ULL) > 0x7fffffffULL) {
        rt_op_errf(errcode, errbuf, errsz, "ERR_INVALID_ARG", "FP4_QUANT_NVFP4: shape/grid overflow"); return -1;
    }
    if (!rt_fp4_lt_ensure_ptx(st, errcode, errbuf, errsz)) return -1;
    RtFp4LtState *fs = (RtFp4LtState *)st->fp4_lt_state;
    RtSlot *sx = rt_lookup_handle(st, hx), *sq = rt_lookup_handle(st, hq), *ssf = rt_lookup_handle(st, hsf);
    RtSlot *ss2 = hs2 ? rt_lookup_handle(st, hs2) : NULL;
    uint32_t pad_m = (uint32_t)pad_m64;
    uint32_t pad_c = (uint32_t)pad_c64;
    if (!sx || !sq || !ssf || (hs2 && !ss2) ||
        !sx->is_cuda || !sq->is_cuda || !ssf->is_cuda || (ss2 && !ss2->is_cuda) ||
        sx->dtype != DT_BF16 || sq->dtype != DT_U8 || ssf->dtype != DT_U8 || (ss2 && ss2->dtype != DT_F32) ||
        (uint64_t)sx->numel < x_need || (uint64_t)sq->numel < q_need || (uint64_t)ssf->numel < sf_need ||
        (ss2 && ss2->numel < 1) || ((uint64_t)sx->dev_ptr & 15ULL) || ((uint64_t)sq->dev_ptr & 7ULL) ||
        (ss2 && ((uint64_t)ss2->dev_ptr & 3ULL)) || ((uint64_t)ssf->dev_ptr & 15ULL) ||
        rt_fp4_slot_overlap(sq, sx) || rt_fp4_slot_overlap(ssf, sx) || rt_fp4_slot_overlap(sq, ssf) ||
        (ss2 && (rt_fp4_slot_overlap(sq, ss2) || rt_fp4_slot_overlap(ssf, ss2)))) {
        rt_op_errf(errcode, errbuf, errsz, "ERR_INVALID_ARG", "FP4_QUANT_NVFP4: bad slot dtype, size, align or alias"); return -1;
    }
    CUdeviceptr px = sx->dev_ptr, pq = sq->dev_ptr, psf = ssf->dev_ptr, ps2 = ss2 ? ss2->dev_ptr : 0;
    uint32_t um = (uint32_t)M, uk = (uint32_t)K;
    CUresult cr;
    uint32_t cols = (uint32_t)(K >> 4);
    if (M <= 32 && pad_m == 128u && cols == pad_c) {
        uint32_t q_ctas = (uint32_t)(((uint64_t)M * (uint64_t)cols + 255ULL) / 256ULL);
        uint32_t z_ctas = (M < 32) ? (uint32_t)(((uint64_t)(pad_c >> 2) * (uint64_t)(32 - M) + 255ULL) / 256ULL) : 0u;
        unsigned gx = q_ctas + z_ctas;
        void *params[] = {&px, &pq, &psf, &ps2, &um, &uk, &pad_c, &q_ctas};
        cr = st->cu.cuLaunchKernel(fs->fn_quant_nvfp4_small_m, gx, 1u, 1u, 256u, 1u, 1u, 0u, st->cu.stream, params, NULL);
    } else {
        unsigned gx = (unsigned)((sf_need + 255ULL) / 256ULL);
        void *params[] = {&px, &pq, &psf, &ps2, &um, &uk, &pad_m, &pad_c};
        cr = st->cu.cuLaunchKernel(fs->fn_quant_nvfp4, gx, 1u, 1u, 256u, 1u, 1u, 0u, st->cu.stream, params, NULL);
    }
    if (cr != CUDA_SUCCESS) {
        rt_cgraph_mark_failed(st);
        rt_op_errf(errcode, errbuf, errsz, "ERR_CUDA", "FP4_QUANT_NVFP4 launch failed: %d", (int)cr); return -1;
    }
    st->cuda_launches++;
    return 1;
}

static inline int rt_fp4_swiglu_quant_verb(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    /* ff q_out sf_swiz M F */
    uint64_t hff = 0, hq = 0, hsf = 0;
    int M = 0, F = 0;
    if (!rt_parse_u64(a[0], &hff) || !rt_parse_u64(a[1], &hq) || !rt_parse_u64(a[2], &hsf) ||
        !rt_parse_int(a[3], &M) || !rt_parse_int(a[4], &F) ||
        M < 1 || F < 32 || (F & 31) != 0) {
        rt_op_errf(errcode, errbuf, errsz, "ERR_INVALID_ARG", "FP4_SWIGLU_QUANT_NVFP4 expects ff q sf_swiz M F (M>=1, F%%32==0)"); return -1;
    }
    uint64_t pad_m64 = ((uint64_t)M + 127ULL) & ~127ULL;
    uint64_t pad_c64 = (((uint64_t)(F >> 4)) + 3ULL) & ~3ULL;
    uint64_t mf_need = 0, ff_need = 0, q_need = 0, sf_need = 0;
    if (pad_m64 > UINT32_MAX || pad_c64 > UINT32_MAX ||
        __builtin_mul_overflow((uint64_t)M, (uint64_t)F, &mf_need) ||
        __builtin_mul_overflow(mf_need, 2ULL, &ff_need) ||
        __builtin_mul_overflow((uint64_t)M, (uint64_t)(F >> 1), &q_need) ||
        __builtin_mul_overflow(pad_m64, pad_c64, &sf_need) ||
        sf_need > UINT64_MAX - 255ULL || ((sf_need + 255ULL) / 256ULL) > 0x7fffffffULL) {
        rt_op_errf(errcode, errbuf, errsz, "ERR_INVALID_ARG", "FP4_SWIGLU_QUANT_NVFP4: shape/grid overflow"); return -1;
    }
    if (!rt_fp4_lt_ensure_ptx(st, errcode, errbuf, errsz)) return -1;
    RtFp4LtState *fs = (RtFp4LtState *)st->fp4_lt_state;
    RtSlot *sff = rt_lookup_handle(st, hff), *sq = rt_lookup_handle(st, hq), *ssf = rt_lookup_handle(st, hsf);
    uint32_t pad_m = (uint32_t)pad_m64;
    uint32_t pad_c = (uint32_t)pad_c64;
    if (!sff || !sq || !ssf || !sff->is_cuda || !sq->is_cuda || !ssf->is_cuda ||
        sff->dtype != DT_BF16 || sq->dtype != DT_U8 || ssf->dtype != DT_U8 ||
        (uint64_t)sff->numel < ff_need || (uint64_t)sq->numel < q_need || (uint64_t)ssf->numel < sf_need ||
        ((uint64_t)sff->dev_ptr & 15ULL) || ((uint64_t)sq->dev_ptr & 7ULL) || ((uint64_t)ssf->dev_ptr & 15ULL) ||
        rt_fp4_slot_overlap(sq, sff) || rt_fp4_slot_overlap(ssf, sff) || rt_fp4_slot_overlap(sq, ssf)) {
        rt_op_errf(errcode, errbuf, errsz, "ERR_INVALID_ARG", "FP4_SWIGLU_QUANT_NVFP4: bad slot dtype, size, align or alias"); return -1;
    }
    CUdeviceptr pff = sff->dev_ptr, pq = sq->dev_ptr, psf = ssf->dev_ptr;
    uint32_t um = (uint32_t)M, uf = (uint32_t)F;
    CUresult cr;
    uint32_t cols = (uint32_t)(F >> 4);
    if (M <= 32 && pad_m == 128u && cols == pad_c) {
        uint32_t q_ctas = (uint32_t)(((uint64_t)M * (uint64_t)cols + 255ULL) / 256ULL);
        uint32_t z_ctas = (M < 32) ? (uint32_t)(((uint64_t)(pad_c >> 2) * (uint64_t)(32 - M) + 255ULL) / 256ULL) : 0u;
        unsigned gx = q_ctas + z_ctas;
        void *params[] = {&pff, &pq, &psf, &um, &uf, &pad_c, &q_ctas};
        cr = st->cu.cuLaunchKernel(fs->fn_swiglu_quant_small_m, gx, 1u, 1u, 256u, 1u, 1u, 0u, st->cu.stream, params, NULL);
    } else {
        unsigned gx = (unsigned)((sf_need + 255ULL) / 256ULL);
        void *params[] = {&pff, &pq, &psf, &um, &uf, &pad_m, &pad_c};
        cr = st->cu.cuLaunchKernel(fs->fn_swiglu_quant_nvfp4, gx, 1u, 1u, 256u, 1u, 1u, 0u, st->cu.stream, params, NULL);
    }
    if (cr != CUDA_SUCCESS) {
        rt_cgraph_mark_failed(st);
        rt_op_errf(errcode, errbuf, errsz, "ERR_CUDA", "FP4_SWIGLU_QUANT_NVFP4 launch failed: %d", (int)cr); return -1;
    }
    st->cuda_launches++;
    return 1;
}

static inline int rt_fp4_res_rmsnorm_quant_verb(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    /* x r|0 w|0 xs|0 q_out sf_swiz M D eps */
    uint64_t hx = 0, hr = 0, hw = 0, hxs = 0, hq = 0, hsf = 0;
    int M = 0, D = 0;
    double eps_d = 1e-5;
    if (!rt_parse_u64(a[0], &hx) || !rt_parse_u64(a[1], &hr) || !rt_parse_u64(a[2], &hw) ||
        !rt_parse_u64(a[3], &hxs) || !rt_parse_u64(a[4], &hq) || !rt_parse_u64(a[5], &hsf) ||
        !rt_parse_int(a[6], &M) || !rt_parse_int(a[7], &D) || !rt_parse_f64_str(a[8], &eps_d) ||
        !isfinite(eps_d) || !isfinite((float)eps_d) || eps_d < 0.0 ||
        M < 1 || D < 32 || D > 65536 || (D & 31) != 0) {
        rt_op_errf(errcode, errbuf, errsz, "ERR_INVALID_ARG", "FP4_RESIDUAL_RMSNORM_QUANT_NVFP4 expects x r|0 w|0 xs|0 q sf_swiz M D eps"); return -1;
    }
    uint64_t pad_m64 = ((uint64_t)M + 127ULL) & ~127ULL;
    uint64_t cols64 = (uint64_t)(D >> 4);
    uint64_t pad_c64 = (cols64 + 3ULL) & ~3ULL;
    uint64_t x_need = 0, q_need = 0, sf_need = 0;
    if (pad_m64 > UINT32_MAX || (uint64_t)M > 0x7fffffffULL - 256ULL ||
        __builtin_mul_overflow((uint64_t)M, (uint64_t)D, &x_need) ||
        __builtin_mul_overflow((uint64_t)M, (uint64_t)(D >> 1), &q_need) ||
        __builtin_mul_overflow(pad_m64, pad_c64, &sf_need)) {
        rt_op_errf(errcode, errbuf, errsz, "ERR_INVALID_ARG", "FP4_RESIDUAL_RMSNORM_QUANT_NVFP4: shape/grid overflow"); return -1;
    }
    if (!rt_fp4_lt_ensure_ptx(st, errcode, errbuf, errsz)) return -1;
    RtFp4LtState *fs = (RtFp4LtState *)st->fp4_lt_state;
    RtSlot *sx = rt_lookup_handle(st, hx);
    RtSlot *sr = hr ? rt_lookup_handle(st, hr) : NULL;
    RtSlot *sw = hw ? rt_lookup_handle(st, hw) : NULL;
    RtSlot *sxs = hxs ? rt_lookup_handle(st, hxs) : NULL;
    RtSlot *sq = rt_lookup_handle(st, hq), *ssf = rt_lookup_handle(st, hsf);
    uint32_t pad_m = (uint32_t)pad_m64;
    uint32_t cols = (uint32_t)cols64;
    uint32_t pad_c = (uint32_t)pad_c64;
    if (!sx || (hr && !sr) || (hw && !sw) || (hxs && !sxs) || !sq || !ssf ||
        !sx->is_cuda || (sr && !sr->is_cuda) || (sw && !sw->is_cuda) || (sxs && !sxs->is_cuda) ||
        !sq->is_cuda || !ssf->is_cuda ||
        sx->dtype != DT_BF16 || (sr && sr->dtype != DT_BF16) || (sw && sw->dtype != DT_BF16) ||
        (sxs && sxs->dtype != DT_BF16) || sq->dtype != DT_U8 || ssf->dtype != DT_U8 ||
        (uint64_t)sx->numel < x_need || (sr && (uint64_t)sr->numel < x_need) ||
        (sw && (uint64_t)sw->numel < (uint64_t)D) || (sxs && (uint64_t)sxs->numel < x_need) ||
        (uint64_t)sq->numel < q_need || (uint64_t)ssf->numel < sf_need ||
        ((uint64_t)sx->dev_ptr & 15ULL) || (sr && ((uint64_t)sr->dev_ptr & 15ULL)) ||
        (sw && ((uint64_t)sw->dev_ptr & 15ULL)) || (sxs && ((uint64_t)sxs->dev_ptr & 15ULL)) ||
        ((uint64_t)sq->dev_ptr & 7ULL) || ((uint64_t)ssf->dev_ptr & 15ULL) ||
        rt_fp4_slot_overlap(sq, sx) || rt_fp4_slot_overlap(ssf, sx) || rt_fp4_slot_overlap(sq, ssf) ||
        (sr && (rt_fp4_slot_overlap(sq, sr) || rt_fp4_slot_overlap(ssf, sr))) ||
        (sxs && (rt_fp4_slot_overlap(sq, sxs) || rt_fp4_slot_overlap(ssf, sxs) ||
                 (sxs->dev_ptr != sx->dev_ptr && rt_fp4_slot_overlap(sxs, sx)) ||
                 (sr && sxs->dev_ptr != sr->dev_ptr && rt_fp4_slot_overlap(sxs, sr)))) ||
        (sw && (rt_fp4_slot_overlap(sq, sw) || rt_fp4_slot_overlap(ssf, sw) ||
                (sxs && rt_fp4_slot_overlap(sxs, sw))))) {
        rt_op_errf(errcode, errbuf, errsz, "ERR_INVALID_ARG", "FP4_RESIDUAL_RMSNORM_QUANT_NVFP4: bad slot dtype, size, align or alias"); return -1;
    }
    CUdeviceptr px = sx->dev_ptr, pr = sr ? sr->dev_ptr : 0, pw = sw ? sw->dev_ptr : 0;
    CUdeviceptr pxs = sxs ? sxs->dev_ptr : 0, pq = sq->dev_ptr, psf = ssf->dev_ptr;
    uint32_t um = (uint32_t)M, ud = (uint32_t)D;
    float eps = (float)eps_d;
    unsigned extra = 0;
    if (um < pad_m) {
        if (um <= 32u && pad_m == 128u && cols == pad_c) {
            uint64_t tz = (uint64_t)(pad_c >> 2) * (uint64_t)(32u - um);
            extra = (unsigned)((tz + 255ULL) / 256ULL);
            if (extra < 1u) extra = 1u;
            if (extra > 64u) extra = 64u;
        } else {
            uint64_t tz = (uint64_t)(pad_m - um) * (uint64_t)pad_c;
            extra = (unsigned)((tz + 255ULL) / 256ULL);
            if (extra < 1u) extra = 1u;
            if (extra > 256u) extra = 256u;
        }
    }
    unsigned gx = um + extra;
    void *params[] = {&px, &pr, &pw, &pxs, &pq, &psf, &um, &ud, &pad_m, &pad_c, &eps};
    CUresult cr = st->cu.cuLaunchKernel(fs->fn_res_rmsnorm_quant_nvfp4, gx, 1u, 1u, 256u, 1u, 1u,
                                        0u, st->cu.stream, params, NULL);
    if (cr != CUDA_SUCCESS) {
        rt_cgraph_mark_failed(st);
        rt_op_errf(errcode, errbuf, errsz, "ERR_CUDA", "FP4_RESIDUAL_RMSNORM_QUANT_NVFP4 launch failed: %d", (int)cr); return -1;
    }
    st->cuda_launches++;
    return 1;
}

static inline int rt_fp4_lt_try_dispatch(RtState *st, const char *verb, char **toks, int ntoks,
                                         char *errcode, char *errbuf, size_t errsz) {
    if (strcmp(verb, "FP4_LT_PREPARE") == 0) {
        if (ntoks != 3) { strcpy(errcode, "ERR_PARSE"); snprintf(errbuf, errsz, "FP4_LT_PREPARE takes 0 args"); return -1; }
        return rt_fp4_lt_ensure_init(st, errcode, errbuf, errsz) ? 1 : -1;
    }
    if (strcmp(verb, "FP4_LT_GEMM") == 0) {
        if (ntoks != 15) { strcpy(errcode, "ERR_PARSE"); snprintf(errbuf, errsz, "FP4_LT_GEMM takes 12 args"); return -1; }
        return rt_fp4_lt_gemm_verb(st, toks + 3, errcode, errbuf, errsz);
    }
    if (strcmp(verb, "FP4_SWIZZLE_SF") == 0) {
        if (ntoks != 8 && ntoks != 9) { strcpy(errcode, "ERR_PARSE"); snprintf(errbuf, errsz, "FP4_SWIZZLE_SF takes 5 or 6 args"); return -1; }
        return rt_fp4_swizzle_sf_verb(st, toks + 3, ntoks - 3, errcode, errbuf, errsz);
    }
    if (strcmp(verb, "FP4_QUANT_NVFP4") == 0) {
        if (ntoks != 9) { strcpy(errcode, "ERR_PARSE"); snprintf(errbuf, errsz, "FP4_QUANT_NVFP4 takes 6 args"); return -1; }
        return rt_fp4_quant_nvfp4_verb(st, toks + 3, errcode, errbuf, errsz);
    }
    if (strcmp(verb, "FP4_SWIGLU_QUANT_NVFP4") == 0) {
        if (ntoks != 8) { strcpy(errcode, "ERR_PARSE"); snprintf(errbuf, errsz, "FP4_SWIGLU_QUANT_NVFP4 takes 5 args"); return -1; }
        return rt_fp4_swiglu_quant_verb(st, toks + 3, errcode, errbuf, errsz);
    }
    if (strcmp(verb, "FP4_RESIDUAL_RMSNORM_QUANT_NVFP4") == 0) {
        if (ntoks != 12) { strcpy(errcode, "ERR_PARSE"); snprintf(errbuf, errsz, "FP4_RESIDUAL_RMSNORM_QUANT_NVFP4 takes 9 args"); return -1; }
        return rt_fp4_res_rmsnorm_quant_verb(st, toks + 3, errcode, errbuf, errsz);
    }
    return 0;
}

#endif /* ALIEN_ML_RT_CUBLASLT_FP4_H */
