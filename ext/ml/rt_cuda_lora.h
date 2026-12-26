#ifndef ALIEN_ML_RT_CUDA_LORA_H
#define ALIEN_ML_RT_CUDA_LORA_H

/* The S18 W4 format stores unsigned nibbles in [N,K/8] words and F32
 * scales and zero points in [N,ceil(K/group)]. Small or F32 projections
 * dequantize in the SIMT CTA. Tensor Core projections use session scratch.
 * Pure shape/slot/alias validation, TC/SIMT/SGMV schedule generation, and
 * verb/sm_arch dispatch checks live in ext/ml/kernels/rt_w4e_cuda_ops_leaves.aln. */
_Static_assert(DT_F32 == 0 && DT_F16 == 7 && DT_BF16 == 8, "LoRA PTX dtype constants");

#if defined(ALIEN_ML_HAVE_GENERATED_PTX) && !defined(ALIEN_ML_HAVE_W4E_LEAVES)
#error                                                                                                                 \
    "rt_cuda_lora.h: ALIEN_ML_HAVE_GENERATED_PTX requires -DALIEN_ML_HAVE_W4E_LEAVES and W4E freestanding leaf objects"
#endif

#ifdef ALIEN_ML_HAVE_GENERATED_PTX
/* Pure-Alien PTX emitted into build-time overlay rt_cuda_lora_ptx.h
 * by ext/ml/kernels/emit_ml_ptx.aln (source: ext/ml/kernels/emit_lora*.aln). */
#include "rt_cuda_lora_ptx.h"
#endif

typedef enum {
    RT_LORA_PROJECT_FN,
    RT_LORA_LINEAR_FN,
    RT_LORA_GRAD_FN,
    RT_LORA_DEQUANT_FN,
    RT_LORA_SPLIT_FN,
    RT_LORA_COMBINE_FN,
    RT_LORA_CHECK_F16_FN,
    RT_LORA_SHRINK_FN,
    RT_LORA_EXPAND_FN,
    RT_LORA_FN_COUNT
} RtLoraFn;

_Static_assert(RT_LORA_FN_COUNT == sizeof(((CudaApi *)0)->lora_fn) / sizeof(CUfunction), "LoRA kernel table size");

static const char *const rt_lora_entries[] = {
    [RT_LORA_PROJECT_FN] = "lora_project",     [RT_LORA_LINEAR_FN] = "lora_linear",
    [RT_LORA_GRAD_FN] = "lora_grad",           [RT_LORA_DEQUANT_FN] = "alien_w4_dequant_to_bf16",
    [RT_LORA_SPLIT_FN] = "lora_split",         [RT_LORA_COMBINE_FN] = "lora_combine",
    [RT_LORA_CHECK_F16_FN] = "lora_check_f16", [RT_LORA_SHRINK_FN] = "lora_sgmv_shrink",
    [RT_LORA_EXPAND_FN] = "lora_sgmv_expand",
};

#define RT_LORA_SCRATCH_MAX ((size_t)118 * 1024 * 1024)

static inline int rt_lora_error(char *code, char *error, size_t size, const char *msg) {
    strcpy(code, "ERR_INVALID_ARG");
    snprintf(error, size, "%s", msg);
    return -1;
}

static void rt_cuda_lora_teardown(RtState *st) {
    bool cap_blocked = st->cu.is_capturing || st->cu.capture_stuck;
    if (st->cu.loaded) {
        if (st->cu.lora_scratch && st->cu.cuMemFree_v2 && !cap_blocked)
            st->cu.cuMemFree_v2(st->cu.lora_scratch);
        if (st->cu.lora_scratch_done) {
            if (!cap_blocked && st->cu.cuEventDestroy_v2)
                st->cu.cuEventDestroy_v2(st->cu.lora_scratch_done);
            else if (cap_blocked)
                (void)rt_cublas_defer_stuck_handle((void *)st->cu.lora_scratch_done);
        }
    }
    st->cu.lora_scratch = 0;
    st->cu.lora_scratch_bytes = 0;
    st->cu.lora_scratch_done = NULL;
    st->cu.lora_scratch_stream = NULL;
    for (size_t i = 0; i < sizeof(st->cu.lora_mod) / sizeof(st->cu.lora_mod[0]); ++i) {
        if (st->cu.loaded && st->cu.lora_mod[i]) {
            if (!cap_blocked && st->cu.cuModuleUnload)
                (void)st->cu.cuModuleUnload(st->cu.lora_mod[i]);
            else if (cap_blocked)
                (void)rt_cublas_defer_stuck_handle((void *)st->cu.lora_mod[i]);
        }
        st->cu.lora_mod[i] = NULL;
    }
    memset(st->cu.lora_fn, 0, sizeof(st->cu.lora_fn));
}

#ifdef ALIEN_ML_HAVE_W4E_LEAVES
typedef struct {
    uint64_t dev_ptr;
    int64_t numel;
    uint64_t nbytes, alloc_bytes;
    uint32_t dtype, flags;
} RtLoraW4eSlot;
typedef struct {
    int64_t op, flags, d[10];
} RtLoraW4eReq;
typedef struct {
    uint64_t v[8];
} RtLoraW4ePlan;
typedef struct {
    uint64_t use_tc, scratch, retry, alpha_bits;
} RtLoraSchedCfg;
typedef struct {
    uint64_t kind, fn, gx, gy, bx, argc, a[19];
} RtLoraStep;
typedef struct {
    uint64_t nsteps;
    RtLoraStep steps[24];
} RtLoraSchedule;

_Static_assert(sizeof(RtLoraW4eSlot) == 40u && offsetof(RtLoraW4eSlot, dtype) == 32u &&
                   offsetof(RtLoraW4eSlot, flags) == 36u && sizeof(RtLoraW4eReq) == 96u &&
                   offsetof(RtLoraW4eReq, d) == 16u && sizeof(RtLoraW4ePlan) == 64u &&
                   sizeof(RtLoraSchedCfg) == 32u && sizeof(RtLoraStep) == 200u && offsetof(RtLoraStep, a) == 48u &&
                   sizeof(RtLoraSchedule) == 4808u && offsetof(RtLoraSchedule, steps) == 8u &&
                   RT_LORA_SCRATCH_MAX == 123731968u && RT_MAX_CGRAPHS == 258,
               "LoRA W4e ABI pin");

extern int64_t w4e_as_lora_plan_qlora(const uint8_t *req_base, int64_t req_len, const uint8_t *slots_base,
                                      int64_t slots_len, uint8_t *out_base, int64_t out_len);
extern int64_t w4e_as_lora_dispatch_check(const uint8_t *verb_base, int64_t verb_len, const uint8_t *sm_base,
                                          int64_t sm_len, int64_t flags);
extern int64_t w4e_as_lora_build_qlora_sched(const uint8_t *req_base, int64_t req_len, const uint8_t *slots_base,
                                             int64_t slots_len, const uint8_t *plan_base, int64_t plan_len,
                                             const uint8_t *cfg_base, int64_t cfg_len, uint8_t *out_base,
                                             int64_t out_len);
extern int64_t w4e_as_lora_scratch_policy(int64_t mode, int64_t bytes, int64_t cur_bytes, int64_t gid, int64_t flags);
extern int64_t w4e_as_lora_build_sgmv_sched(const uint8_t *req_base, int64_t req_len, const uint8_t *slots_base,
                                            int64_t slots_len, int64_t alpha_bits, uint8_t *out_base, int64_t out_len);

static void rt_lora_pack_slot(RtLoraW4eSlot *o, const RtSlot *s) {
    memset(o, 0, sizeof(*o));
    if (!s) return;
    o->dev_ptr = (uint64_t)s->dev_ptr;
    o->numel = s->numel;
    o->nbytes = (uint64_t)s->nbytes;
    o->alloc_bytes = (uint64_t)s->alloc_bytes;
    o->dtype = (uint32_t)s->dtype;
    o->flags = 1u | (s->is_cuda ? 2u : 0u);
}

static bool rt_lora_load(RtState *st, char *code, char *error, size_t size) {
    if (st->cu.lora_mod[0]) return true;
    if (st->cu.is_capturing) {
        rt_lora_error(code, error, size, "run LORA_WARMUP before CUDA Graph capture");
        return false;
    }
#ifndef ALIEN_ML_HAVE_GENERATED_PTX
    strcpy(code, "ERR_NO_CUDA");
    snprintf(error, size, "LoRA: built without generated PTX overlay");
    return false;
#else
    const char *const ptx[] = {RT_LORA_LINEAR_PTX, RT_LORA_SGMV_PTX};
    CUmodule mods[2] = {NULL, NULL};
    CUfunction fn[RT_LORA_FN_COUNT];
    CUresult rc = CUDA_SUCCESS;
    for (size_t i = 0; i < 2; ++i) {
        rc = st->cu.cuModuleLoadDataEx(&mods[i], ptx[i], 0, NULL, NULL);
        if (rc != CUDA_SUCCESS) {
            snprintf(error, size, "LoRA module %zu load failed: %d", i, rc);
            goto failed;
        }
    }
    for (size_t i = 0; i < RT_LORA_FN_COUNT; ++i) {
        rc = st->cu.cuModuleGetFunction(&fn[i], mods[i >= RT_LORA_SHRINK_FN], rt_lora_entries[i]);
        if (rc != CUDA_SUCCESS) {
            snprintf(error, size, "LoRA entry %s lookup failed: %d", rt_lora_entries[i], rc);
            goto failed;
        }
    }
    memcpy(st->cu.lora_mod, mods, sizeof(mods));
    memcpy(st->cu.lora_fn, fn, sizeof(fn));
    return true;
failed:
    for (size_t i = 0; i < 2; ++i)
        if (mods[i]) st->cu.cuModuleUnload(mods[i]);
    strcpy(code, "ERR_CUDA");
    return false;
#endif
}

/* Eager calls share one allocation. A stream change needs an ordering edge;
 * a resize waits for the last submission before releasing the previous buffer. */
static bool rt_lora_scratch_edge(RtState *st, bool record, char *code, char *error, size_t size) {
    CudaApi *cu = &st->cu;
    const RtCudaStreamsState *ss = st->streams_state;
    CUresult rc;
    if (record) {
        rc = cu->cuEventRecord(cu->lora_scratch_done, cu->stream);
        if (rc == CUDA_SUCCESS) cu->lora_scratch_stream = cu->stream;
    } else {
        if (!cu->lora_scratch_stream || cu->lora_scratch_stream == cu->stream) return true;
        rc = ss && ss->cuStreamWaitEvent ? ss->cuStreamWaitEvent(cu->stream, cu->lora_scratch_done, 0)
                                         : cu->cuEventSynchronize(cu->lora_scratch_done);
    }
    if (rc == CUDA_SUCCESS) return true;
    st->poisoned = true;
    strcpy(code, "ERR_SESSION_POISONED");
    snprintf(error, size, "LoRA scratch %s failed: %d", record ? "record" : "wait", rc);
    return false;
}

static inline int64_t rt_lora_cb_flags(const RtState *st) {
    return ((st->cublas.loaded && st->cublas.handle && st->cublas.cublasGemmEx) ? 1 : 0) |
           (st->cu.is_capturing ? 2 : 0);
}

/* Caps the eager allocation, independently of graph-private buffers. */
static int rt_lora_reserve(RtState *st, uint64_t bytes, char *code, char *error, size_t size) {
    int64_t act = w4e_as_lora_scratch_policy(0, (int64_t)bytes, (int64_t)st->cu.lora_scratch_bytes, 0,
                                             rt_lora_cb_flags(st));
    if (act <= 1) return (int)act;
    if (!st->cu.lora_scratch_done && st->cu.cuEventCreate(&st->cu.lora_scratch_done, 0x2u) != CUDA_SUCCESS) return 0;
    CUdeviceptr ptr = 0;
    if (st->cu.cuMemAlloc_v2(&ptr, (size_t)bytes) != CUDA_SUCCESS || !ptr) return 0;
    if (st->cu.lora_scratch) {
        CUresult rc = st->cu.cuEventSynchronize(st->cu.lora_scratch_done);
        if (rc == CUDA_SUCCESS) rc = st->cu.cuMemFree_v2(st->cu.lora_scratch);
        if (rc != CUDA_SUCCESS) {
            st->poisoned = true;
            strcpy(code, "ERR_SESSION_POISONED");
            snprintf(error, size, "LoRA scratch release failed: %d", rc);
            (void)st->cu.cuMemFree_v2(ptr);
            return -1;
        }
        st->cu.lora_scratch_stream = NULL;
    }
    st->cu.lora_scratch = ptr;
    st->cu.lora_scratch_bytes = (size_t)bytes;
    st->cuda_allocs++;
    return 1;
}

/* Executes a leaf-built schedule of CUDA kernel launches, row-major cuBLAS GEMMs, and zero-alpha memsets. */
static bool rt_lora_exec_schedule(RtState *st, const RtLoraSchedule *sc, cudaDataType_t cdt, char *code, char *error,
                                  size_t size) {
    if (!sc || sc->nsteps == 0 || sc->nsteps > 24u) {
        rt_lora_error(code, error, size, "LoRA schedule invalid");
        return false;
    }
    for (uint64_t i = 0; i < sc->nsteps; ++i) {
        const RtLoraStep *s = &sc->steps[i];
        if (s->kind == 1u) {
            if (s->fn >= RT_LORA_FN_COUNT || s->argc > 19u) {
                rt_lora_error(code, error, size, "LoRA kernel step invalid");
                return false;
            }
            void *args[19];
            for (uint64_t j = 0; j < s->argc; ++j) args[j] = (void *)&s->a[j];
            CUresult rc = st->cu.cuLaunchKernel(st->cu.lora_fn[s->fn], (uint32_t)s->gx, (uint32_t)s->gy, 1u,
                                                (uint32_t)s->bx, 1u, 1u, 0u, st->cu.stream, args, NULL);
            if (rc != CUDA_SUCCESS) {
                strcpy(code, "ERR_CUDA");
                snprintf(error, size, "%s launch failed: %d", rt_lora_entries[s->fn], rc);
                return false;
            }
            st->cuda_launches++;
        } else if (s->kind == 2u) {
            uint32_t m = (uint32_t)s->gx, n = (uint32_t)s->gy, k = (uint32_t)s->bx;
            bool ta = (s->argc & 1u) != 0, tb = (s->argc & 2u) != 0;
            uint32_t ab = (uint32_t)s->a[3], bb = (uint32_t)s->a[4];
            float alpha = 0.0f, beta = 0.0f;
            memcpy(&alpha, &ab, sizeof(alpha));
            memcpy(&beta, &bb, sizeof(beta));
            /* Row-major C[M,N] = alpha op(A) op(B) + beta C. cuBLAS sees C^T. */
            cublasStatus_t rc = st->cublas.cublasGemmEx(
                st->cublas.handle, tb ? CUBLAS_OP_T : CUBLAS_OP_N, ta ? CUBLAS_OP_T : CUBLAS_OP_N, (int)n, (int)m,
                (int)k, &alpha, (const void *)(uintptr_t)s->a[1], cdt, (int)(tb ? k : n),
                (const void *)(uintptr_t)s->a[0], cdt, (int)(ta ? m : k), &beta, (void *)(uintptr_t)s->a[2],
                s->fn ? CUDA_R_32F : cdt, (int)n, CUBLAS_COMPUTE_32F, CUBLAS_GEMM_DEFAULT_TENSOR_OP);
            if (rc != CUBLAS_STATUS_SUCCESS) {
                strcpy(code, "ERR_CUDA");
                snprintf(error, size, "LoRA cublasGemmEx failed (%ux%ux%u): %d", m, n, k, rc);
                return false;
            }
            st->cublas_calls++;
        } else if (s->kind == 3u) {
            if (st->cu.cuMemsetD32Async((CUdeviceptr)s->a[0], 0u, (size_t)s->argc, st->cu.stream) != CUDA_SUCCESS) {
                strcpy(code, "ERR_CUDA");
                snprintf(error, size, "LoRA zero-alpha grad memset failed");
                return false;
            }
        } else {
            rt_lora_error(code, error, size, "LoRA schedule step kind invalid");
            return false;
        }
    }
    return true;
}

/* The slot table owns non-overlapping buffers. Check write/read and write/write pairs before
 * any launch so malformed RPCs never mutate inputs; every staged extent includes rank (8*k).
 * Full-precision adapters participate in H/G via three 16-bit components without dropping
 * low bits; alpha == 0 fast-paths da/db to zero memsets after the base GEMM. */
static int rt_lora_qlora(RtState *st, char **arg, int nargs, bool reverse, char *code, char *error, size_t size) {
    int nslots = reverse ? 12 : 8;
    uint64_t m64, n64, k64, g64, r64;
    float alpha;
    if (nargs != nslots + 6 || !rt_parse_u64(arg[nslots], &m64) || !rt_parse_u64(arg[nslots + 1], &n64) ||
        !rt_parse_u64(arg[nslots + 2], &k64) || !rt_parse_u64(arg[nslots + 3], &g64) ||
        !rt_parse_u64(arg[nslots + 4], &r64) || !rt_ext_parse_f32(arg[nslots + 5], &alpha) || !isfinite(alpha))
        return rt_lora_error(code, error, size, "QLORA_LINEAR bad arguments");
    RtSlot *slots[12];
    RtLoraW4eSlot ds[12];
    memset(ds, 0, sizeof(ds));
    for (int i = 0; i < nslots; ++i) {
        slots[i] = rt_ext_slot(st, arg[i]);
        rt_lora_pack_slot(&ds[i], slots[i]);
    }
    RtLoraW4eReq req = {
        reverse ? 1 : 0, 0, {(int64_t)m64, (int64_t)n64, (int64_t)k64, (int64_t)g64, (int64_t)r64, 0, 0, 0, 0, 0}};
    RtLoraW4ePlan po = {0};
    int64_t prc = w4e_as_lora_plan_qlora((const uint8_t *)&req, (int64_t)sizeof(req), (const uint8_t *)ds,
                                         (int64_t)sizeof(ds), (uint8_t *)&po, (int64_t)sizeof(po));
    if (prc != 0)
        return rt_lora_error(code, error, size,
                             prc == -1 ? "QLoRA invalid dims or grid limits"
                                       : "QLoRA needs device buffers matching dtype, size and write alias rules");
    if (!rt_lora_load(st, code, error, size)) return -1;
    uint32_t alpha_bits = 0;
    memcpy(&alpha_bits, &alpha, sizeof(alpha_bits));
    RtLoraSchedule sched;
    if (po.v[2]) {
        bool f16 = slots[0]->dtype == DT_F16;
        uint64_t need = po.v[3], bytes = po.v[4];
        CublasApi *cb = &st->cublas;
        CUdeviceptr scratch = 0, graph_ws = 0;
        if (st->cu.is_capturing) {
            int gid = st->cu.capturing_gid;
            /* A capture never depends on eager scratch. SIMT is the fallback if either lease fails. */
            if (w4e_as_lora_scratch_policy(1, (int64_t)need, 0, gid, rt_lora_cb_flags(st)) == 1) {
                graph_ws = rt_cublaslt_classic_graph_workspace(st);
                if (graph_ws) {
                    scratch = rt_cg_capture_stream_ws(st, gid, &st->cgraphs[gid].lora_ws, st->cu.stream, (size_t)need);
                    if (st->poisoned) {
                        strcpy(code, "ERR_SESSION_POISONED");
                        snprintf(error, size, "LoRA capture ws poisoned");
                        return -1;
                    }
                }
            }
        } else {
            int ready = rt_lora_reserve(st, need, code, error, size);
            if (ready < 0) return -1;
            if (ready) scratch = st->cu.lora_scratch;
        }
        if (scratch) {
            if (!graph_ws) {
                rt_lt_warm_graph_workspace(st);
                if (!rt_lora_scratch_edge(st, false, code, error, size)) return -1;
            }
            cublasStatus_t mode = cb->cublasSetMathMode(cb->handle, CUBLAS_DEFAULT_MATH);
            if (mode != CUBLAS_STATUS_SUCCESS) {
                strcpy(code, "ERR_CUDA");
                snprintf(error, size, "LoRA math mode failed: %d", mode);
                return -1;
            }
            CUdeviceptr original = 0;
            cublasStatus_t ws = CUBLAS_STATUS_SUCCESS;
            if (graph_ws) {
                original = rt_cublas_stream_workspace(cb, st->cu.stream);
                ws = cb->cublasSetWorkspace_v2(cb->handle, (void *)(uintptr_t)graph_ws, RT_CUBLAS_WORKSPACE_BYTES);
                if (ws != CUBLAS_STATUS_SUCCESS) {
                    strcpy(code, "ERR_CUDA");
                    snprintf(error, size, "LoRA graph ws bind failed: %d", ws);
                }
            }
            CUdeviceptr retry = f16 ? scratch + bytes : 0;
            CUresult cleared = (f16 && ws == CUBLAS_STATUS_SUCCESS)
                                   ? st->cu.cuMemsetD32Async(retry, 0, 1, st->cu.stream)
                                   : CUDA_SUCCESS;
            if (cleared != CUDA_SUCCESS) {
                strcpy(code, "ERR_CUDA");
                snprintf(error, size, "LoRA FP16 reset failed: %d", cleared);
            }
            RtLoraSchedCfg cfg = {1u, (uint64_t)scratch, (uint64_t)retry, alpha_bits};
            bool ok = ws == CUBLAS_STATUS_SUCCESS && cleared == CUDA_SUCCESS;
            if (ok && w4e_as_lora_build_qlora_sched((const uint8_t *)&req, (int64_t)sizeof(req), (const uint8_t *)ds,
                                                    (int64_t)sizeof(ds), (const uint8_t *)&po, (int64_t)sizeof(po),
                                                    (const uint8_t *)&cfg, (int64_t)sizeof(cfg), (uint8_t *)&sched,
                                                    (int64_t)sizeof(sched)) <= 0) {
                rt_lora_error(code, error, size, "QLoRA schedule build failed");
                ok = false;
            }
            if (ok) ok = rt_lora_exec_schedule(st, &sched, f16 ? CUDA_R_16F : CUDA_R_16BF, code, error, size);
            if (!graph_ws && !rt_lora_scratch_edge(st, true, code, error, size)) ok = false;
            bool restored = !graph_ws || cb->cublasSetWorkspace_v2(cb->handle, (void *)(uintptr_t)original,
                                                                   RT_CUBLAS_WORKSPACE_BYTES) == CUBLAS_STATUS_SUCCESS;
            if (cb->cublasSetMathMode(cb->handle, CUBLAS_PEDANTIC_MATH) != CUBLAS_STATUS_SUCCESS || !restored) {
                st->poisoned = true;
                strcpy(code, "ERR_SESSION_POISONED");
                snprintf(error, size, "LoRA could not restore cuBLAS handle state");
                return -1;
            }
            return ok ? 1 : -1;
        }
    }
    RtLoraSchedCfg cfg = {0u, 0u, 0u, alpha_bits};
    if (w4e_as_lora_build_qlora_sched((const uint8_t *)&req, (int64_t)sizeof(req), (const uint8_t *)ds,
                                      (int64_t)sizeof(ds), (const uint8_t *)&po, (int64_t)sizeof(po),
                                      (const uint8_t *)&cfg, (int64_t)sizeof(cfg), (uint8_t *)&sched,
                                      (int64_t)sizeof(sched)) <= 0)
        return rt_lora_error(code, error, size, "QLoRA schedule build failed");
    return rt_lora_exec_schedule(st, &sched, CUDA_R_32F, code, error, size) ? 1 : -1;
}

static int rt_lora_sgmv(RtState *st, char **arg, int nargs, bool expand, char *code, char *error, size_t size) {
    int dims = expand ? 5 : 4;
    uint64_t d[4], base_id = 0;
    float alpha = 0;
    if (nargs != (expand ? 10 : 8) || !rt_parse_u64(arg[dims], &d[0]) || !rt_parse_u64(arg[dims + 1], &d[1]) ||
        !rt_parse_u64(arg[dims + 2], &d[2]) || !rt_parse_u64(arg[dims + 3], &d[3]) ||
        (expand && (!rt_ext_parse_f32(arg[9], &alpha) || !isfinite(alpha) || !rt_parse_u64(arg[3], &base_id))))
        return rt_lora_error(code, error, size, "LORA_SGMV invalid arguments");
    RtLoraW4eSlot ds[5];
    rt_lora_pack_slot(&ds[0], rt_ext_slot(st, arg[0]));
    rt_lora_pack_slot(&ds[1], rt_ext_slot(st, arg[1]));
    rt_lora_pack_slot(&ds[2], rt_ext_slot(st, arg[2]));
    rt_lora_pack_slot(&ds[3], rt_ext_slot(st, arg[dims - 1]));
    rt_lora_pack_slot(&ds[4], (expand && base_id) ? rt_lookup_handle(st, base_id) : NULL);
    RtLoraW4eReq req = {expand ? 1 : 0, 0,
                        {(int64_t)d[0], (int64_t)d[1], (int64_t)d[2], (int64_t)d[3], base_id ? 1 : 0}};
    uint32_t alpha_bits = 0;
    memcpy(&alpha_bits, &alpha, sizeof(alpha_bits));
    RtLoraSchedule sched;
    int64_t src = w4e_as_lora_build_sgmv_sched((const uint8_t *)&req, (int64_t)sizeof(req), (const uint8_t *)ds,
                                               (int64_t)sizeof(ds), (int64_t)alpha_bits, (uint8_t *)&sched,
                                               (int64_t)sizeof(sched));
    if (src <= 0)
        return rt_lora_error(code, error, size,
                             src == -4 ? "SGMV output can alias only expand base"
                                       : "SGMV invalid dims, dtype, or buffer size");
    if (!rt_lora_load(st, code, error, size)) return -1;
    return rt_lora_exec_schedule(st, &sched, CUDA_R_32F, code, error, size) ? 1 : -1;
}
#endif

static int rt_cuda_lora_try_dispatch(RtState *st, const char *verb, char **toks, int ntoks, char *code, char *error,
                                     size_t size) {
#ifndef ALIEN_ML_HAVE_W4E_LEAVES
    if (strcmp(verb, "QLORA_LINEAR_FWD") != 0 && strcmp(verb, "QLORA_LINEAR_BWD") != 0 &&
        strcmp(verb, "LORA_SGMV_SHRINK") != 0 && strcmp(verb, "LORA_SGMV_EXPAND") != 0 &&
        strcmp(verb, "LORA_WARMUP") != 0)
        return 0;
    (void)st;
    (void)toks;
    (void)ntoks;
    strcpy(code, "ERR_NO_CUDA");
    snprintf(error, size, "LoRA requires generated PTX and ALIEN_ML_HAVE_W4E_LEAVES");
    return -1;
#else
    int64_t fl = (st->is_cuda ? 1 : 0) | (st->cu.loaded ? 2 : 0) | (st->cu.is_mock ? 4 : 0);
    int64_t vid = w4e_as_lora_dispatch_check((const uint8_t *)verb, verb ? (int64_t)strlen(verb) : 0,
                                             (const uint8_t *)st->sm_arch, (int64_t)strlen(st->sm_arch), fl);
    if (vid == 0) return 0;
    if (vid < 0) {
        strcpy(code, "ERR_UNSUPPORTED");
        snprintf(error, size, "LoRA requires a CUDA device with sm_80 or later");
        return -1;
    }
    if (vid == 5) {
        uint64_t bytes = 0;
        bool parsed = ntoks == 4 && rt_parse_u64(toks[3], &bytes);
        int64_t wr = w4e_as_lora_scratch_policy(2, (int64_t)bytes, ntoks, 0, parsed ? 4 : 0);
        if (wr < 0)
            return rt_lora_error(code, error, size, "LORA_WARMUP takes optional scratch bytes (16 to 118 MiB)");
        if (!rt_lora_load(st, code, error, size)) return -1;
        if (wr == 1) {
            int result = rt_lora_reserve(st, bytes, code, error, size);
            if (result < 0) return result;
            if (!result) return rt_lora_error(code, error, size, "LoRA scratch unavailable for requested size");
        }
        return 1;
    }
    return vid <= 2 ? rt_lora_qlora(st, toks + 3, ntoks - 3, vid == 2, code, error, size)
                    : rt_lora_sgmv(st, toks + 3, ntoks - 3, vid == 4, code, error, size);
#endif
}

#endif /* ALIEN_ML_RT_CUDA_LORA_H */
