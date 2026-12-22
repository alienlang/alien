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

#ifdef ALIEN_ML_HAVE_GENERATED_PTX
#include "rt_cublaslt_fp4_ptx.h"
#endif

typedef struct {
    int m, n, k, d_cu_dt, scale_mode, has_c;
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
    bool initialized, has_hw_fp4, ptx_failed;
    int cc_major, cc_minor;
    size_t lt_version, ws_cap_bytes;
    CUmodule mod;
    CUfunction fn_gemv_m1_fast, fn_swizzle_e4m3, fn_mxfp4_to_nv_sf;
    CUfunction fn_quant_nvfp4, fn_quant_nvfp4_small_m, fn_rmsnorm_wide_bf16;
    CUfunction fn_swiglu_quant_nvfp4, fn_swiglu_quant_small_m, fn_res_rmsnorm_quant_nvfp4;
    RtLtPreference pref, no_ws_pref;
    CUdeviceptr ws_eager, ws_graph;
    CUevent ev_start, ev_stop;
    uint64_t clock;
    uint16_t cache_ht[256];
    RtFp4LtEntry cache[RT_FP4_LT_CACHE_SIZE];
} RtFp4LtState;

/* Pinned flat layouts matching Fp4Slot / Fp4Key / Fp4CacheMeta / Fp4TuneCfg / Fp4Args / Fp4Plan. */
typedef struct {
    int64_t dev_ptr, numel, nbytes, alloc_bytes, dtype, flags, slot_id;
} RtFp4SlotDesc;
typedef struct {
    int64_t stride, used_off, key_off, cap, slot_idx, is_hit;
    RtFp4LtKey key;
} RtFp4CacheMeta;
typedef struct {
    int64_t eligible, tune_bytes, prewarm, probe_rep, final_rep, ensure_first;
} RtFp4TuneCfg;
typedef struct {
    int64_t op, phase, d[8];
} RtFp4ArgsDesc;
typedef struct {
    int64_t err_code, fn_idx, gx, aux[8];
} RtFp4PlanDesc;
typedef struct {
    int32_t idx[4];
    uint32_t ms[4];
} RtFp4Top4;

_Static_assert(sizeof(RtFp4LtKey) == 24 && offsetof(RtFp4LtKey, has_c) == 20, "RtFp4LtKey must match Fp4Key");
_Static_assert(sizeof(RtFp4SlotDesc) == 56 && offsetof(RtFp4SlotDesc, flags) == 40 &&
                   offsetof(RtFp4SlotDesc, slot_id) == 48,
               "RtFp4SlotDesc must match Fp4Slot");
_Static_assert(sizeof(RtFp4CacheMeta) == 72 && offsetof(RtFp4CacheMeta, key) == 48,
               "RtFp4CacheMeta must match Fp4CacheMeta");
_Static_assert(sizeof(RtFp4TuneCfg) == 48 && offsetof(RtFp4TuneCfg, ensure_first) == 40,
               "RtFp4TuneCfg must match Fp4TuneCfg");
_Static_assert(sizeof(RtFp4ArgsDesc) == 80 && offsetof(RtFp4ArgsDesc, d) == 16, "RtFp4ArgsDesc must match Fp4Args");
_Static_assert(sizeof(RtFp4PlanDesc) == 88 && offsetof(RtFp4PlanDesc, aux) == 24, "RtFp4PlanDesc must match Fp4Plan");
_Static_assert(sizeof(RtFp4Top4) == 32 && offsetof(RtFp4Top4, ms) == 16, "RtFp4Top4 layout");

#if defined(ALIEN_ML_HAVE_GENERATED_PTX) && !defined(ALIEN_ML_HAVE_W3B_LEAVES)
#error "rt_cublaslt_fp4.h requires -DALIEN_ML_HAVE_W3B_LEAVES and ext/ml/kernels/rt_cublaslt_fp4_leaves.o"
#endif

#ifdef ALIEN_ML_HAVE_W3B_LEAVES
extern int64_t fp4_as_verb_id(const uint8_t *verb, int64_t verb_len, int64_t ntoks);
extern int64_t fp4_as_parse_mode(const uint8_t *s, int64_t s_len);
extern int64_t fp4_as_slot_overlap(const uint8_t *sa, int64_t sa_len, const uint8_t *sb, int64_t sb_len);
extern int64_t fp4_as_cache_lookup(const uint8_t *cache, int64_t cache_len, uint8_t *ht, int64_t ht_len, uint8_t *meta,
                                   int64_t meta_len);
extern int64_t fp4_as_tune_cfg(int64_t m, int64_t n, int64_t k, int64_t d_cu_dt, uint8_t *out, int64_t out_len);
extern int64_t fp4_as_top4_insert(uint8_t *top, int64_t top_len, int64_t n_top, int64_t cand_i, int64_t ms_u32);
extern int64_t fp4_as_top4_ensure(uint8_t *top, int64_t top_len, int64_t n_top, int64_t first_i);
extern int64_t fp4_as_median3_u32(int64_t a, int64_t b, int64_t c);
extern int64_t fp4_as_plan_op(const uint8_t *args, int64_t args_len, const uint8_t *slots, int64_t slots_len,
                              uint8_t *plan, int64_t plan_len);

static inline void rt_fp4_pack_slot(const RtSlot *s, RtFp4SlotDesc *d) {
    if (!s) {
        memset(d, 0, sizeof(*d));
        return;
    }
    d->dev_ptr = (int64_t)(uint64_t)s->dev_ptr;
    d->numel = s->numel;
    d->nbytes = (int64_t)(uint64_t)s->nbytes;
    d->alloc_bytes = (int64_t)(uint64_t)s->alloc_bytes;
    d->dtype = (int64_t)s->dtype;
    d->flags = 1 | (s->is_cuda ? 2 : 0);
    d->slot_id = (int64_t)(uintptr_t)s;
}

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
    if (!st || !st->is_cuda || !st->cu.loaded || st->cu.is_mock)
        return rt_op_errf(errcode, errbuf, errsz, "ERR_UNSUPPORTED",
                          "FP4 Blackwell kernels require a physical CUDA device");
    RtFp4LtState *fs = (RtFp4LtState *)st->fp4_lt_state;
    if (fs && fs->mod) return true;
    if (fs && fs->ptx_failed)
        return rt_op_errf(errcode, errbuf, errsz, "ERR_CUDA", "FP4 PTX module is unavailable (an earlier load failed)");
    if (st->cu.is_capturing)
        return rt_op_errf(errcode, errbuf, errsz, "ERR_CAPTURE", "call FP4_LT_PREPARE before CUDA Graph capture");
    int maj = 0, min_cc = 0;
    if (!st->cu.cuDeviceGetAttribute || st->cu.cuDeviceGetAttribute(&maj, 75, st->cu.dev) != CUDA_SUCCESS || maj < 8)
        return rt_op_errf(errcode, errbuf, errsz, "ERR_UNSUPPORTED", "FP4 kernels require sm_80 or newer");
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
    if (st->cu.is_capturing)
        return rt_op_errf(errcode, errbuf, errsz, "ERR_CAPTURE", "call FP4_LT_PREPARE before CUDA Graph capture");
    if (!st->cublaslt) {
        char eb[256] = {0};
        (void)rt_cublaslt_init(st, eb, sizeof(eb));
    }
    if (!st->cublaslt || !st->cublaslt->handle)
        return rt_op_errf(errcode, errbuf, errsz, "ERR_UNSUPPORTED", "FP4_LT_GEMM requires libcublasLt (CUDA 12.8+)");
    struct RtCublasLt *lt = st->cublaslt;
    typedef size_t (*FnLtVer)(void);
    FnLtVer fn_ver = (FnLtVer)dlsym(lt->lib, "cublasLtGetVersion");
    fs->lt_version = fn_ver ? fn_ver() : 0;
    fs->has_hw_fp4 = (fs->cc_major >= 10) && (fs->lt_version >= 120800u);
    size_t ws_try[3] = {RT_FP4_LT_WORKSPACE_BYTES, (size_t)64 << 20, (size_t)32 << 20};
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
    if (!fs->pref &&
        (lt->pref_create(&fs->pref) != CUBLAS_STATUS_SUCCESS ||
         lt->pref_set(fs->pref, RT_LT_PREF_MAX_WORKSPACE_BYTES, &ws_max, sizeof(ws_max)) != CUBLAS_STATUS_SUCCESS)) {
        if (fs->pref) {
            lt->pref_destroy(fs->pref);
            fs->pref = NULL;
        }
        return rt_op_errf(errcode, errbuf, errsz, "ERR_CUDA", "FP4 cuBLASLt preference creation failed");
    }
    if (!fs->no_ws_pref && (lt->pref_create(&fs->no_ws_pref) != CUBLAS_STATUS_SUCCESS ||
                            lt->pref_set(fs->no_ws_pref, RT_LT_PREF_MAX_WORKSPACE_BYTES, &ws_zero, sizeof(ws_zero)) !=
                                CUBLAS_STATUS_SUCCESS)) {
        if (fs->no_ws_pref) {
            lt->pref_destroy(fs->no_ws_pref);
            fs->no_ws_pref = NULL;
        }
        return rt_op_errf(errcode, errbuf, errsz, "ERR_CUDA", "FP4 cuBLASLt no-workspace preference creation failed");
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
    CUresult cr = st->cu.cuLaunchKernel(fs->fn_rmsnorm_wide_bf16, (unsigned)M, 1u, 1u, 256u, 1u, 1u, 0u, st->cu.stream,
                                        params, NULL);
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
    RtFp4ArgsDesc ar = {.op = 6, .d = {(int64_t)N, (int64_t)K, (int64_t)px, (int64_t)pw, (int64_t)ps1}};
    RtFp4PlanDesc pl;
    memset(&pl, 0, sizeof(pl));
    if (fp4_as_plan_op((const uint8_t *)&ar, sizeof(ar), NULL, 0, (uint8_t *)&pl, sizeof(pl)) != 0) return 0;
    RtFp4LtState *fs = (RtFp4LtState *)st->fp4_lt_state;
    if (!fs || !fs->fn_gemv_m1_fast) {
        if (st->cu.is_capturing) return 0;
        char ec[64] = {0}, eb[256] = {0};
        if (!rt_fp4_lt_ensure_ptx(st, ec, eb, sizeof(eb))) return 0;
        fs = (RtFp4LtState *)st->fp4_lt_state;
    }
    void *params[] = {&px, &pw, &ps1, &ps2, &pr, &po, &N, &K};
    CUresult cr = st->cu.cuLaunchKernel(fs->fn_gemv_m1_fast, (unsigned)pl.gx, 1u, 1u, 128u, 1u, 1u, 0u, st->cu.stream,
                                        params, NULL);
    if (cr != CUDA_SUCCESS) {
        rt_cgraph_mark_failed(st);
        rt_op_errf(errcode, errbuf, errsz, "ERR_CUDA", "alien_nvfp4_gemv_m1_fast launch failed: %d", (int)cr);
        return -1;
    }
    st->cuda_launches++;
    return 1;
}

static inline bool rt_fp4_slot_overlap(const RtSlot *a, const RtSlot *b) {
    RtFp4SlotDesc da, db;
    rt_fp4_pack_slot(a, &da);
    rt_fp4_pack_slot(b, &db);
    return fp4_as_slot_overlap((const uint8_t *)&da, sizeof(da), (const uint8_t *)&db, sizeof(db)) != 0;
}

static inline bool rt_fp4_time_batch(RtState *st, RtFp4LtState *fs, const RtFp4LtEntry *f, CUdeviceptr pa,
                                     CUdeviceptr pb, CUdeviceptr tune_d, float alpha, const RtLtHeuristic *h, int reps,
                                     float *ms_out) {
    struct RtCublasLt *lt = st->cublaslt;
    void *ws = h->workspace_size ? (void *)(uintptr_t)fs->ws_eager : NULL;
    float zb = 0.0f, ms = 0.0f;
    if (st->cu.cuEventRecord(fs->ev_start, st->cu.stream) != CUDA_SUCCESS) return false;
    for (int rr = 0; rr < reps; ++rr) {
        if (lt->matmul(lt->handle, f->op, &alpha, (const void *)(uintptr_t)pb, f->la, (const void *)(uintptr_t)pa,
                       f->lb, &zb, (const void *)(uintptr_t)tune_d, f->lc, (void *)(uintptr_t)tune_d, f->lc, &h->algo,
                       ws, h->workspace_size, st->cu.stream) != CUBLAS_STATUS_SUCCESS)
            return false;
    }
    if (st->cu.cuEventRecord(fs->ev_stop, st->cu.stream) != CUDA_SUCCESS ||
        st->cu.cuEventSynchronize(fs->ev_stop) != CUDA_SUCCESS ||
        st->cu.cuEventElapsedTime(&ms, fs->ev_start, fs->ev_stop) != CUDA_SUCCESS || !(ms > 0.0f && isfinite(ms)))
        return false;
    *ms_out = ms / (float)reps;
    return true;
}

static inline RtFp4LtEntry *rt_fp4_lt_lookup_or_prepare(RtState *st, RtFp4LtState *fs, const RtFp4LtKey *key,
                                                        CUdeviceptr pa, CUdeviceptr pb, CUdeviceptr psa,
                                                        CUdeviceptr psb, float alpha) {
    struct RtCublasLt *lt = st->cublaslt;
    RtFp4CacheMeta cm = {.stride = (int64_t)sizeof(RtFp4LtEntry),
                         .used_off = (int64_t)offsetof(RtFp4LtEntry, used),
                         .key_off = (int64_t)offsetof(RtFp4LtEntry, key),
                         .cap = RT_FP4_LT_CACHE_SIZE,
                         .key = *key};
    int64_t sl = fp4_as_cache_lookup((const uint8_t *)fs->cache, (int64_t)sizeof(fs->cache), (uint8_t *)fs->cache_ht,
                                     (int64_t)sizeof(fs->cache_ht), (uint8_t *)&cm, (int64_t)sizeof(cm));
    if (sl < 0 || sl >= RT_FP4_LT_CACHE_SIZE) return NULL;
    RtFp4LtEntry *lru = &fs->cache[sl];
    if (cm.is_hit) {
        lru->used = ++fs->clock;
        return lru;
    }
    if (st->cu.is_capturing) return NULL;
    rt_fp4_entry_destroy(lt, lru);

    RtFp4LtEntry f = {.key = *key};
    int32_t tr_t = CUBLAS_OP_T, tr_n = CUBLAS_OP_N, sm = key->scale_mode;
    const void *p_sb = (const void *)(uintptr_t)psb, *p_sa = (const void *)(uintptr_t)psa;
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
    if (ok &&
        lt->heuristic(lt->handle, f.op, f.la, f.lb, f.lc, f.lc, fs->pref, RT_FP4_LT_HEUR_MAX, hs, &cnt) ==
            CUBLAS_STATUS_SUCCESS &&
        cnt > 0) {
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
        RtFp4TuneCfg tc;
        memset(&tc, 0, sizeof(tc));
        if (best_i >= 0 && cnt > 1 && !st->cu.is_capturing && !st->deterministic && fs->ev_start && fs->ev_stop &&
            st->cu.cuEventRecord && st->cu.cuEventSynchronize && st->cu.cuEventElapsedTime &&
            fp4_as_tune_cfg(key->m, key->n, key->k, key->d_cu_dt, (uint8_t *)&tc, sizeof(tc))) {
            CUdeviceptr tune_d = 0;
            if (st->cu.cuMemAlloc_v2(&tune_d, (size_t)tc.tune_bytes) == CUDA_SUCCESS && tune_d) {
                float zb = 0.0f;
                int first_i = best_i;
                void *ws0 = hs[first_i].workspace_size ? (void *)(uintptr_t)fs->ws_eager : NULL;
                for (int pw = 0; pw < (int)tc.prewarm; ++pw)
                    (void)lt->matmul(lt->handle, f.op, &alpha, (const void *)(uintptr_t)pb, f.la,
                                     (const void *)(uintptr_t)pa, f.lb, &zb, (const void *)(uintptr_t)tune_d, f.lc,
                                     (void *)(uintptr_t)tune_d, f.lc, &hs[first_i].algo, ws0,
                                     hs[first_i].workspace_size, st->cu.stream);
                if (tc.prewarm > 0) (void)st->cu.cuStreamSynchronize(st->cu.stream);
                uint64_t deadline = rt_fp4_now_ns() + RT_FP4_LT_TUNE_BUDGET_NS;
                RtFp4Top4 top = {.idx = {first_i, -1, -1, -1},
                                 .ms = {0x7F7FFFFFu, 0x7F7FFFFFu, 0x7F7FFFFFu, 0x7F7FFFFFu}};
                int64_t n_top = 0;
                for (int i = 0; i < cnt; ++i) {
                    if (hs[i].state != CUBLAS_STATUS_SUCCESS || hs[i].workspace_size > ws_cap) continue;
                    if (i > 0 && rt_fp4_now_ns() > deadline) break;
                    void *ws = hs[i].workspace_size ? (void *)(uintptr_t)fs->ws_eager : NULL;
                    float p_ms = 0.0f;
                    if (lt->matmul(lt->handle, f.op, &alpha, (const void *)(uintptr_t)pb, f.la,
                                   (const void *)(uintptr_t)pa, f.lb, &zb, (const void *)(uintptr_t)tune_d, f.lc,
                                   (void *)(uintptr_t)tune_d, f.lc, &hs[i].algo, ws, hs[i].workspace_size,
                                   st->cu.stream) != CUBLAS_STATUS_SUCCESS ||
                        !rt_fp4_time_batch(st, fs, &f, pa, pb, tune_d, alpha, &hs[i], (int)tc.probe_rep, &p_ms))
                        continue;
                    uint32_t mu = 0;
                    memcpy(&mu, &p_ms, 4);
                    n_top = fp4_as_top4_insert((uint8_t *)&top, sizeof(top), n_top, i, mu);
                }
                if (tc.ensure_first) n_top = fp4_as_top4_ensure((uint8_t *)&top, sizeof(top), n_top, first_i);
                uint32_t best_u = 0x7F7FFFFFu;
                for (int k = 0; k < (int)n_top; ++k) {
                    int ci = top.idx[k];
                    if (ci < 0) continue;
                    void *ws = hs[ci].workspace_size ? (void *)(uintptr_t)fs->ws_eager : NULL;
                    bool ok_c = lt->matmul(lt->handle, f.op, &alpha, (const void *)(uintptr_t)pb, f.la,
                                           (const void *)(uintptr_t)pa, f.lb, &zb, (const void *)(uintptr_t)tune_d,
                                           f.lc, (void *)(uintptr_t)tune_d, f.lc, &hs[ci].algo, ws,
                                           hs[ci].workspace_size, st->cu.stream) == CUBLAS_STATUS_SUCCESS;
                    uint32_t su[3] = {0, 0, 0};
                    for (int s = 0; ok_c && s < 3; ++s) {
                        float ms = 0.0f;
                        ok_c = rt_fp4_time_batch(st, fs, &f, pa, pb, tune_d, alpha, &hs[ci], (int)tc.final_rep, &ms);
                        if (ok_c) memcpy(&su[s], &ms, 4);
                    }
                    if (!ok_c) continue;
                    uint32_t med = (uint32_t)fp4_as_median3_u32(su[0], su[1], su[2]);
                    if (med < best_u) {
                        best_u = med;
                        best_i = ci;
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
    } else
        f.valid = true;
    f.used = ++fs->clock;
    *lru = f;
    return lru;
}

static inline int rt_fp4_lt_gemm_verb(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    int64_t mode = fp4_as_parse_mode((const uint8_t *)a[0], (int64_t)strlen(a[0]));
    if (mode == 0) {
        rt_op_errf(errcode, errbuf, errsz, "ERR_PARSE", "FP4_LT_GEMM mode must be nvfp4 or mxfp4");
        return -1;
    }
    uint64_t ha = 0, hb = 0, hsa = 0, hsb = 0, hc = 0, hd = 0;
    int M = 0, N = 0, K = 0;
    double al_d = 1.0, be_d = 0.0;
    bool parsed = rt_parse_u64(a[1], &ha) && rt_parse_u64(a[2], &hb) && rt_parse_u64(a[3], &hsa) &&
                  rt_parse_u64(a[4], &hsb) && rt_parse_u64(a[5], &hc) && rt_parse_u64(a[6], &hd) &&
                  rt_parse_int(a[7], &M) && rt_parse_int(a[8], &N) && rt_parse_int(a[9], &K) &&
                  rt_parse_f64_str(a[10], &al_d) && rt_parse_f64_str(a[11], &be_d);
    bool ab_ok = parsed && isfinite(al_d) && isfinite(be_d) && isfinite((float)al_d) && isfinite((float)be_d);
    RtFp4ArgsDesc ar = {.op = 1, .phase = 0, .d = {mode, M, N, K, hc ? 1 : 0, be_d != 0.0 ? 1 : 0, ab_ok ? 1 : 0}};
    RtFp4PlanDesc pl;
    memset(&pl, 0, sizeof(pl));
    if (fp4_as_plan_op((const uint8_t *)&ar, sizeof(ar), NULL, 0, (uint8_t *)&pl, sizeof(pl)) != 0) {
        rt_op_errf(errcode, errbuf, errsz, "ERR_INVALID_ARG",
                   pl.err_code == 2
                       ? "FP4_LT_GEMM: shape overflow"
                       : "FP4_LT_GEMM: bad args/dims (need M>=1, N%%16==0, K%%32==0, finite f32 alpha/beta)");
        return -1;
    }
    if (!rt_fp4_lt_ensure_init(st, errcode, errbuf, errsz)) return -1;
    RtFp4LtState *fs = (RtFp4LtState *)st->fp4_lt_state;
    if (!fs->has_hw_fp4) { rt_op_errf(errcode, errbuf, errsz, "ERR_UNSUPPORTED", "FP4_LT_GEMM requires Blackwell (sm_100+) and cuBLASLt >= 12.8"); return -1; }
    RtSlot *sa = rt_lookup_handle(st, ha), *sb = rt_lookup_handle(st, hb);
    RtSlot *sfa = rt_lookup_handle(st, hsa), *sfb = rt_lookup_handle(st, hsb);
    RtSlot *sc = hc ? rt_lookup_handle(st, hc) : NULL, *sd = rt_lookup_handle(st, hd);
    RtFp4SlotDesc sl[6];
    rt_fp4_pack_slot(sa, &sl[0]);
    rt_fp4_pack_slot(sb, &sl[1]);
    rt_fp4_pack_slot(sfa, &sl[2]);
    rt_fp4_pack_slot(sfb, &sl[3]);
    rt_fp4_pack_slot(sc, &sl[4]);
    rt_fp4_pack_slot(sd, &sl[5]);
    ar.phase = 1;
    if (fp4_as_plan_op((const uint8_t *)&ar, sizeof(ar), (const uint8_t *)sl, sizeof(sl), (uint8_t *)&pl, sizeof(pl)) !=
        0) {
        const char *msg = pl.err_code == 3 ? "FP4_LT_GEMM: bad slot handles or dtypes"
                          : pl.err_code == 4
                              ? "FP4_LT_GEMM: beta != 0 requires non-zero C handle"
                              : "FP4_LT_GEMM: slot size (need ceil16(M) rows), alignment or alias violation";
        rt_op_errf(errcode, errbuf, errsz, "ERR_INVALID_ARG", "%s", msg);
        return -1;
    }
    int M_exec = (int)pl.aux[0];
    RtFp4LtKey key = {
        .m = M_exec, .n = N, .k = K, .d_cu_dt = (int)pl.aux[1], .scale_mode = (int)pl.aux[2], .has_c = (int)pl.aux[3]};
    float alpha = (float)al_d, beta = (float)be_d;
    CUdeviceptr pc_ptr = sc ? sc->dev_ptr : sd->dev_ptr;
    RtFp4LtEntry *e =
        rt_fp4_lt_lookup_or_prepare(st, fs, &key, sa->dev_ptr, sb->dev_ptr, sfa->dev_ptr, sfb->dev_ptr, alpha);
    if (!e || !e->valid) {
        rt_op_errf(errcode, errbuf, errsz, st->cu.is_capturing ? "ERR_CAPTURE" : "ERR_UNSUPPORTED",
                   "FP4_LT_GEMM: no cuBLASLt FP4 heuristic for %dx%dx%d", M_exec, N, K);
        return -1;
    }
    struct RtCublasLt *lt = st->cublaslt;
    const void *p_sb = (const void *)(uintptr_t)sfb->dev_ptr, *p_sa = (const void *)(uintptr_t)sfa->dev_ptr;
    if (lt->op_set(e->op, (RtLtOpAttr)RT_FP4_DESC_A_SCALE_POINTER, &p_sb, sizeof(p_sb)) != CUBLAS_STATUS_SUCCESS ||
        lt->op_set(e->op, (RtLtOpAttr)RT_FP4_DESC_B_SCALE_POINTER, &p_sa, sizeof(p_sa)) != CUBLAS_STATUS_SUCCESS) {
        rt_cgraph_mark_failed(st);
        rt_op_errf(errcode, errbuf, errsz, "ERR_CUDA", "FP4_LT_GEMM: failed binding scale pointers");
        return -1;
    }
    const RtLtAlgo *algo = st->deterministic ? &e->det_algo : &e->algo;
    size_t ws_bytes = st->deterministic ? e->det_ws_bytes : e->ws_bytes;
    void *ws = NULL;
    if (ws_bytes > 0) {
        if (st->cu.is_capturing) {
            if (fs->ws_graph) ws = (void *)(uintptr_t)fs->ws_graph;
            else if (e->has_no_ws) {
                algo = &e->no_ws_algo;
                ws_bytes = 0;
            } else {
                rt_cgraph_mark_failed(st);
                rt_op_errf(errcode, errbuf, errsz, "ERR_CAPTURE", "FP4_LT_GEMM: no capture workspace");
                return -1;
            }
        } else
            ws = (void *)(uintptr_t)fs->ws_eager;
    }
    cublasStatus_t cs = lt->matmul(lt->handle, e->op, &alpha, (const void *)(uintptr_t)sb->dev_ptr, e->la,
                                   (const void *)(uintptr_t)sa->dev_ptr, e->lb, &beta,
                                   (const void *)(uintptr_t)pc_ptr, e->lc, (void *)(uintptr_t)sd->dev_ptr, e->lc,
                                   algo, ws, ws_bytes, st->cu.stream);
    if (cs != CUBLAS_STATUS_SUCCESS) {
        rt_cgraph_mark_failed(st);
        rt_op_errf(errcode, errbuf, errsz, "ERR_CUDA", "FP4_LT_GEMM cublasLtMatmul failed: status=%d", (int)cs);
        return -1;
    }
    st->cublas_calls++;
    return 1;
}

static inline int rt_fp4_swizzle_sf_verb(RtState *st, char **a, int narg, char *errcode, char *errbuf, size_t errsz) {
    int64_t mode = fp4_as_parse_mode((const uint8_t *)a[0], (int64_t)strlen(a[0]));
    uint64_t hi = 0, ho = 0;
    int rows = 0, K = 0, exp_shift = 0;
    bool ok = mode != 0 && rt_parse_u64(a[1], &hi) && rt_parse_u64(a[2], &ho) && rt_parse_int(a[3], &rows) &&
              rt_parse_int(a[4], &K) && (narg != 6 || rt_parse_int(a[5], &exp_shift));
    RtFp4ArgsDesc ar = {.op = 2, .phase = 0, .d = {ok ? mode : 0, rows, K, exp_shift}};
    RtFp4PlanDesc pl;
    memset(&pl, 0, sizeof(pl));
    if (fp4_as_plan_op((const uint8_t *)&ar, sizeof(ar), NULL, 0, (uint8_t *)&pl, sizeof(pl)) != 0) {
        rt_op_errf(errcode, errbuf, errsz, "ERR_INVALID_ARG",
                   pl.err_code == 2 ? "FP4_SWIZZLE_SF: shape/grid overflow"
                                    : "FP4_SWIZZLE_SF expects mode sf_in sf_out rows K [exp_shift in -127..127]");
        return -1;
    }
    if (!rt_fp4_lt_ensure_ptx(st, errcode, errbuf, errsz)) return -1;
    RtFp4LtState *fs = (RtFp4LtState *)st->fp4_lt_state;
    RtSlot *si = rt_lookup_handle(st, hi), *so = rt_lookup_handle(st, ho);
    RtFp4SlotDesc sl[2];
    rt_fp4_pack_slot(si, &sl[0]);
    rt_fp4_pack_slot(so, &sl[1]);
    ar.phase = 1;
    if (fp4_as_plan_op((const uint8_t *)&ar, sizeof(ar), (const uint8_t *)sl, sizeof(sl), (uint8_t *)&pl, sizeof(pl)) !=
        0) {
        rt_op_errf(errcode, errbuf, errsz, "ERR_INVALID_ARG", "FP4_SWIZZLE_SF: bad slot dtype, size or alias"); return -1;
    }
    CUdeviceptr pi = si->dev_ptr, po = so->dev_ptr;
    uint32_t ur = (uint32_t)rows, cols_nv = (uint32_t)pl.aux[0], pad_r = (uint32_t)pl.aux[1],
             pad_c = (uint32_t)pl.aux[2];
    void *p_nv[] = {&pi, &po, &ur, &cols_nv, &pad_r, &pad_c};
    void *p_mx[] = {&pi, &po, &ur, &cols_nv, &pad_r, &pad_c, &exp_shift};
    CUresult cr = st->cu.cuLaunchKernel(pl.fn_idx == 0 ? fs->fn_swizzle_e4m3 : fs->fn_mxfp4_to_nv_sf, (unsigned)pl.gx,
                                        1u, 1u, 256u, 1u, 1u, 0u, st->cu.stream, pl.fn_idx == 0 ? p_nv : p_mx, NULL);
    if (cr != CUDA_SUCCESS) {
        rt_cgraph_mark_failed(st);
        rt_op_errf(errcode, errbuf, errsz, "ERR_CUDA", "FP4_SWIZZLE_SF launch failed: %d", (int)cr);
        return -1;
    }
    st->cuda_launches++;
    return 1;
}

static inline int rt_fp4_quant_pair_verb(RtState *st, bool is_sw, char **a, char *errcode, char *errbuf, size_t errsz) {
    uint64_t hx = 0, hq = 0, hsf = 0, hs2 = 0;
    int M = 0, K = 0;
    bool ok = rt_parse_u64(a[0], &hx) && rt_parse_u64(a[1], &hq) && rt_parse_u64(a[2], &hsf) &&
              (is_sw ? (rt_parse_int(a[3], &M) && rt_parse_int(a[4], &K))
                     : (rt_parse_u64(a[3], &hs2) && rt_parse_int(a[4], &M) && rt_parse_int(a[5], &K)));
    const char *tag = is_sw ? "FP4_SWIGLU_QUANT_NVFP4" : "FP4_QUANT_NVFP4";
    RtFp4ArgsDesc ar = {.op = is_sw ? 4 : 3, .phase = 0, .d = {ok ? M : 0, ok ? K : 0, hs2 ? 1 : 0}};
    RtFp4PlanDesc pl;
    memset(&pl, 0, sizeof(pl));
    if (fp4_as_plan_op((const uint8_t *)&ar, sizeof(ar), NULL, 0, (uint8_t *)&pl, sizeof(pl)) != 0) {
        rt_op_errf(errcode, errbuf, errsz, "ERR_INVALID_ARG", "%s: %s", tag,
                   pl.err_code == 2 ? "shape/grid overflow" : "bad args/dims (need M>=1, K%%32==0)");
        return -1;
    }
    if (!rt_fp4_lt_ensure_ptx(st, errcode, errbuf, errsz)) return -1;
    RtFp4LtState *fs = (RtFp4LtState *)st->fp4_lt_state;
    RtSlot *sx = rt_lookup_handle(st, hx), *sq = rt_lookup_handle(st, hq), *ssf = rt_lookup_handle(st, hsf);
    RtSlot *ss2 = (!is_sw && hs2) ? rt_lookup_handle(st, hs2) : NULL;
    RtFp4SlotDesc sl[4];
    rt_fp4_pack_slot(sx, &sl[0]);
    rt_fp4_pack_slot(sq, &sl[1]);
    rt_fp4_pack_slot(ssf, &sl[2]);
    rt_fp4_pack_slot(ss2, &sl[3]);
    ar.phase = 1;
    if (fp4_as_plan_op((const uint8_t *)&ar, sizeof(ar), (const uint8_t *)sl, sizeof(sl), (uint8_t *)&pl, sizeof(pl)) !=
        0) {
        rt_op_errf(errcode, errbuf, errsz, "ERR_INVALID_ARG", "%s: bad slot dtype, size, align or alias", tag);
        return -1;
    }
    CUdeviceptr px = sx->dev_ptr, pq = sq->dev_ptr, psf = ssf->dev_ptr, ps2 = ss2 ? ss2->dev_ptr : 0;
    uint32_t um = (uint32_t)M, uk = (uint32_t)K, pad_m = (uint32_t)pl.aux[0], pad_c = (uint32_t)pl.aux[1],
             qc = (uint32_t)pl.aux[2];
    CUfunction fn = is_sw ? (pl.fn_idx ? fs->fn_swiglu_quant_small_m : fs->fn_swiglu_quant_nvfp4)
                          : (pl.fn_idx ? fs->fn_quant_nvfp4_small_m : fs->fn_quant_nvfp4);
    void *p_q0[] = {&px, &pq, &psf, &ps2, &um, &uk, &pad_m, &pad_c};
    void *p_q1[] = {&px, &pq, &psf, &ps2, &um, &uk, &pad_c, &qc};
    void *p_s0[] = {&px, &pq, &psf, &um, &uk, &pad_m, &pad_c};
    void *p_s1[] = {&px, &pq, &psf, &um, &uk, &pad_c, &qc};
    void **pp = is_sw ? (pl.fn_idx ? p_s1 : p_s0) : (pl.fn_idx ? p_q1 : p_q0);
    CUresult cr = st->cu.cuLaunchKernel(fn, (unsigned)pl.gx, 1u, 1u, 256u, 1u, 1u, 0u, st->cu.stream, pp, NULL);
    if (cr != CUDA_SUCCESS) {
        rt_cgraph_mark_failed(st);
        rt_op_errf(errcode, errbuf, errsz, "ERR_CUDA", "%s launch failed: %d", tag, (int)cr);
        return -1;
    }
    st->cuda_launches++;
    return 1;
}

static inline int rt_fp4_quant_nvfp4_verb(RtState *st, char **a, char *ec, char *eb, size_t ez) {
    return rt_fp4_quant_pair_verb(st, false, a, ec, eb, ez);
}
static inline int rt_fp4_swiglu_quant_verb(RtState *st, char **a, char *ec, char *eb, size_t ez) {
    return rt_fp4_quant_pair_verb(st, true, a, ec, eb, ez);
}

static inline int rt_fp4_res_rmsnorm_quant_verb(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    uint64_t hx = 0, hr = 0, hw = 0, hxs = 0, hq = 0, hsf = 0;
    int M = 0, D = 0;
    double eps_d = 1e-5;
    bool ok = rt_parse_u64(a[0], &hx) && rt_parse_u64(a[1], &hr) && rt_parse_u64(a[2], &hw) &&
              rt_parse_u64(a[3], &hxs) && rt_parse_u64(a[4], &hq) && rt_parse_u64(a[5], &hsf) &&
              rt_parse_int(a[6], &M) && rt_parse_int(a[7], &D) && rt_parse_f64_str(a[8], &eps_d) && isfinite(eps_d) &&
              isfinite((float)eps_d) && eps_d >= 0.0;
    RtFp4ArgsDesc ar = {.op = 5, .phase = 0, .d = {M, D, hr ? 1 : 0, hw ? 1 : 0, hxs ? 1 : 0, ok ? 1 : 0}};
    RtFp4PlanDesc pl;
    memset(&pl, 0, sizeof(pl));
    if (fp4_as_plan_op((const uint8_t *)&ar, sizeof(ar), NULL, 0, (uint8_t *)&pl, sizeof(pl)) != 0) {
        rt_op_errf(errcode, errbuf, errsz, "ERR_INVALID_ARG",
                   pl.err_code == 2 ? "FP4_RESIDUAL_RMSNORM_QUANT_NVFP4: shape/grid overflow"
                                    : "FP4_RESIDUAL_RMSNORM_QUANT_NVFP4 expects x r|0 w|0 xs|0 q sf_swiz M D eps");
        return -1;
    }
    if (!rt_fp4_lt_ensure_ptx(st, errcode, errbuf, errsz)) return -1;
    RtFp4LtState *fs = (RtFp4LtState *)st->fp4_lt_state;
    RtSlot *sx = rt_lookup_handle(st, hx), *sr = hr ? rt_lookup_handle(st, hr) : NULL;
    RtSlot *sw = hw ? rt_lookup_handle(st, hw) : NULL, *sxs = hxs ? rt_lookup_handle(st, hxs) : NULL;
    RtSlot *sq = rt_lookup_handle(st, hq), *ssf = rt_lookup_handle(st, hsf);
    RtFp4SlotDesc sl[6];
    rt_fp4_pack_slot(sx, &sl[0]);
    rt_fp4_pack_slot(sr, &sl[1]);
    rt_fp4_pack_slot(sw, &sl[2]);
    rt_fp4_pack_slot(sxs, &sl[3]);
    rt_fp4_pack_slot(sq, &sl[4]);
    rt_fp4_pack_slot(ssf, &sl[5]);
    ar.phase = 1;
    if (fp4_as_plan_op((const uint8_t *)&ar, sizeof(ar), (const uint8_t *)sl, sizeof(sl), (uint8_t *)&pl, sizeof(pl)) !=
        0) {
        rt_op_errf(errcode, errbuf, errsz, "ERR_INVALID_ARG", "FP4_RESIDUAL_RMSNORM_QUANT_NVFP4: bad slot dtype, size, align or alias"); return -1;
    }
    CUdeviceptr px = sx->dev_ptr, pr = sr ? sr->dev_ptr : 0, pw = sw ? sw->dev_ptr : 0;
    CUdeviceptr pxs = sxs ? sxs->dev_ptr : 0, pq = sq->dev_ptr, psf = ssf->dev_ptr;
    uint32_t um = (uint32_t)M, ud = (uint32_t)D, pad_m = (uint32_t)pl.aux[0], pad_c = (uint32_t)pl.aux[1];
    float eps = (float)eps_d;
    void *params[] = {&px, &pr, &pw, &pxs, &pq, &psf, &um, &ud, &pad_m, &pad_c, &eps};
    CUresult cr = st->cu.cuLaunchKernel(fs->fn_res_rmsnorm_quant_nvfp4, (unsigned)pl.gx, 1u, 1u, 256u, 1u, 1u, 0u,
                                        st->cu.stream, params, NULL);
    if (cr != CUDA_SUCCESS) {
        rt_cgraph_mark_failed(st);
        rt_op_errf(errcode, errbuf, errsz, "ERR_CUDA", "FP4_RESIDUAL_RMSNORM_QUANT_NVFP4 launch failed: %d", (int)cr);
        return -1;
    }
    st->cuda_launches++;
    return 1;
}

static inline int rt_fp4_lt_try_dispatch(RtState *st, const char *verb, char **toks, int ntoks,
                                         char *errcode, char *errbuf, size_t errsz) {
    int64_t vid = fp4_as_verb_id((const uint8_t *)verb, (int64_t)strlen(verb), (int64_t)ntoks);
    if (vid == 0) return 0;
    if (vid < 0) {
        rt_op_errf(errcode, errbuf, errsz, "ERR_PARSE", "%s: wrong argument count", verb);
        return -1;
    }
    if (vid == 1) return rt_fp4_lt_ensure_init(st, errcode, errbuf, errsz) ? 1 : -1;
    if (vid == 2) return rt_fp4_lt_gemm_verb(st, toks + 3, errcode, errbuf, errsz);
    if (vid == 3) return rt_fp4_swizzle_sf_verb(st, toks + 3, ntoks - 3, errcode, errbuf, errsz);
    if (vid == 4) return rt_fp4_quant_pair_verb(st, false, toks + 3, errcode, errbuf, errsz);
    if (vid == 5) return rt_fp4_quant_pair_verb(st, true, toks + 3, errcode, errbuf, errsz);
    return rt_fp4_res_rmsnorm_quant_verb(st, toks + 3, errcode, errbuf, errsz);
}

#else /* Non-PTX CPU/Metal direct-compile build: fail closed, zero silent-wrong stubs. */

static inline int rt_fp4_try_gemv_m1_fast(RtState *st, CUdeviceptr px, CUdeviceptr pw, CUdeviceptr ps1, CUdeviceptr ps2,
                                          CUdeviceptr pr, CUdeviceptr po, uint32_t un, uint32_t uk, char *ec, char *eb,
                                          size_t ez) {
    (void)st;
    (void)px;
    (void)pw;
    (void)ps1;
    (void)ps2;
    (void)pr;
    (void)po;
    (void)un;
    (void)uk;
    (void)ec;
    (void)eb;
    (void)ez;
    return 0;
}
static bool rt_fp4_rmsnorm_wide_bf16(RtState *st, CUdeviceptr px, CUdeviceptr pr, CUdeviceptr pw, CUdeviceptr pxs,
                                     CUdeviceptr py, int m, int d, float eps, char *ec, char *eb, size_t ez) {
    (void)st;
    (void)px;
    (void)pr;
    (void)pw;
    (void)pxs;
    (void)py;
    (void)m;
    (void)d;
    (void)eps;
    return rt_op_errf(ec, eb, ez, "ERR_NO_CUDA", "FP4 wide RMSNorm unavailable (non-CUDA build)");
}
static inline int rt_fp4_lt_try_dispatch(RtState *st, const char *verb, char **toks, int ntoks, char *ec, char *eb,
                                         size_t ez) {
    (void)st;
    (void)toks;
    (void)ntoks;
    if (strncmp(verb, "FP4_", 4) != 0) return 0;
    rt_op_errf(ec, eb, ez, "ERR_NO_CUDA", "%s unavailable (non-CUDA build)", verb);
    return -1;
}

#endif /* ALIEN_ML_HAVE_W3B_LEAVES */
#endif /* ALIEN_ML_RT_CUBLASLT_FP4_H */
