#ifndef ALIEN_ML_RT_CUDA_LORA_H
#define ALIEN_ML_RT_CUDA_LORA_H

/* The S18 W4 format stores unsigned nibbles in [N,K/8] words and F32
 * scales and zero points in [N,ceil(K/group)]. Small or F32 projections
 * dequantize in the SIMT CTA. Tensor Core projections use session scratch. */
_Static_assert(DT_F32 == 0 && DT_F16 == 7 && DT_BF16 == 8, "LoRA PTX dtype constants");

/* Pure-Alien PTX emitted into build-time overlay rt_cuda_lora_ptx.h
 * by ext/ml/kernels/emit_ml_ptx.aln (source: ext/ml/kernels/emit_lora*.aln). */
#ifdef ALIEN_ML_HAVE_GENERATED_PTX
#include "rt_cuda_lora_ptx.h"
#endif

typedef enum {
    RT_LORA_PROJECT_FN, RT_LORA_LINEAR_FN, RT_LORA_GRAD_FN,
    RT_LORA_DEQUANT_FN, RT_LORA_SPLIT_FN, RT_LORA_COMBINE_FN, RT_LORA_CHECK_F16_FN,
    RT_LORA_SHRINK_FN, RT_LORA_EXPAND_FN, RT_LORA_FN_COUNT
} RtLoraFn;

_Static_assert(RT_LORA_FN_COUNT == sizeof(((CudaApi *)0)->lora_fn) / sizeof(CUfunction),
               "LoRA kernel table size");

static const char *const rt_lora_entries[] = {
    [RT_LORA_PROJECT_FN] = "lora_project",
    [RT_LORA_LINEAR_FN] = "lora_linear",
    [RT_LORA_GRAD_FN] = "lora_grad",
    [RT_LORA_DEQUANT_FN] = "alien_w4_dequant_to_bf16",
    [RT_LORA_SPLIT_FN] = "lora_split",
    [RT_LORA_COMBINE_FN] = "lora_combine",
    [RT_LORA_CHECK_F16_FN] = "lora_check_f16",
    [RT_LORA_SHRINK_FN] = "lora_sgmv_shrink",
    [RT_LORA_EXPAND_FN] = "lora_sgmv_expand",
};

static int rt_lora_error(char *code, char *error, size_t size, const char *msg) {
    strcpy(code, "ERR_INVALID_ARG");
    snprintf(error, size, "%s", msg);
    return -1;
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
    for (size_t i = 0; i < sizeof(mods) / sizeof(mods[0]); ++i) {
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
    for (size_t i = 0; i < sizeof(mods) / sizeof(mods[0]); ++i) {
        if (mods[i]) st->cu.cuModuleUnload(mods[i]);
    }
    strcpy(code, "ERR_CUDA");
    return false;
#endif
}

static void rt_cuda_lora_teardown(RtState *st) {
    bool cap_blocked = st->cu.is_capturing || st->cu.capture_stuck;
    if (st->cu.loaded) {
        if (st->cu.lora_scratch && st->cu.cuMemFree_v2 && !cap_blocked) {
            st->cu.cuMemFree_v2(st->cu.lora_scratch);
        }
        if (st->cu.lora_scratch_done) {
            if (!cap_blocked && st->cu.cuEventDestroy_v2) st->cu.cuEventDestroy_v2(st->cu.lora_scratch_done);
            else if (cap_blocked) (void)rt_cublas_defer_stuck_handle((void *)st->cu.lora_scratch_done);
        }
    }
    st->cu.lora_scratch = 0;
    st->cu.lora_scratch_bytes = 0;
    st->cu.lora_scratch_done = NULL;
    st->cu.lora_scratch_stream = NULL;
    for (size_t i = 0; i < sizeof(st->cu.lora_mod) / sizeof(st->cu.lora_mod[0]); ++i) {
        if (st->cu.loaded && st->cu.lora_mod[i]) {
            if (!cap_blocked && st->cu.cuModuleUnload) (void)st->cu.cuModuleUnload(st->cu.lora_mod[i]);
            else if (cap_blocked) (void)rt_cublas_defer_stuck_handle((void *)st->cu.lora_mod[i]);
        }
        st->cu.lora_mod[i] = NULL;
    }
    memset(st->cu.lora_fn, 0, sizeof(st->cu.lora_fn));
}

static int rt_lora_launch(RtState *st, RtLoraFn fn, uint32_t gx, uint32_t gy, uint32_t bx,
                          void **args, char *code, char *error, size_t size) {
    CUresult rc = st->cu.cuLaunchKernel(st->cu.lora_fn[fn], gx, gy, 1, bx, 1, 1,
                                        0, st->cu.stream, args, NULL);
    if (rc == CUDA_SUCCESS) {
        st->cuda_launches++;
        return 1;
    }
    strcpy(code, "ERR_CUDA");
    snprintf(error, size, "%s launch failed: %d", rt_lora_entries[fn], rc);
    return -1;
}

static bool rt_lora_rank(const char *token, uint32_t *rank) {
    return rt_quant_dim(token, rank) && (*rank == 8 || *rank == 16 || *rank == 32 || *rank == 64);
}

/* The slot table owns non-overlapping buffers. Check write/read and
 * write/write pairs before any launch so malformed RPCs never mutate inputs. */
static bool rt_lora_disjoint(RtSlot *const *slots, size_t first_write, size_t count) {
    for (size_t i = first_write; i < count; ++i) {
        for (size_t j = 0; j < i; ++j) {
            if (slots[j] && slots[i]->dev_ptr == slots[j]->dev_ptr) return false;
        }
    }
    return true;
}

#define RT_LORA_SCRATCH_MAX ((size_t)118 * 1024 * 1024)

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

/* Caps the eager allocation, independently of graph-private buffers. */
static int rt_lora_reserve(RtState *st, uint64_t bytes, char *code, char *error, size_t size) {
    if (!st->cublas.loaded || !st->cublas.handle || !st->cublas.cublasGemmEx ||
        bytes > RT_LORA_SCRATCH_MAX) return 0;
    if (bytes <= st->cu.lora_scratch_bytes) return 1;
    if (st->cu.is_capturing) return 0;
    if (!st->cu.lora_scratch_done &&
        st->cu.cuEventCreate(&st->cu.lora_scratch_done, 0x2u /* CU_EVENT_DISABLE_TIMING */) != CUDA_SUCCESS) {
        return 0;
    }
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

typedef struct {
    RtState *st;
    uint32_t dtype;
    cudaDataType_t cublas_dtype;
    CUdeviceptr scratch, retry;
    char *code, *error;
    size_t size;
} RtLoraTc;

/* Row-major C[M,N] = alpha op(A) op(B) + beta C. cuBLAS sees C^T. */
static bool rt_lora_gemm(const RtLoraTc *tc, uint32_t m, uint32_t n, uint32_t k,
                         CUdeviceptr a, bool ta, CUdeviceptr b, bool tb, CUdeviceptr c,
                         cudaDataType_t ct, float alpha, float beta) {
    RtState *st = tc->st;
    cublasStatus_t rc = st->cublas.cublasGemmEx(
        st->cublas.handle, tb ? CUBLAS_OP_T : CUBLAS_OP_N, ta ? CUBLAS_OP_T : CUBLAS_OP_N,
        (int)n, (int)m, (int)k, &alpha,
        (const void *)(uintptr_t)b, tc->cublas_dtype, (int)(tb ? k : n),
        (const void *)(uintptr_t)a, tc->cublas_dtype, (int)(ta ? m : k), &beta,
        (void *)(uintptr_t)c, ct, (int)n, CUBLAS_COMPUTE_32F, CUBLAS_GEMM_DEFAULT_TENSOR_OP);
    if (rc != CUBLAS_STATUS_SUCCESS) {
        strcpy(tc->code, "ERR_CUDA");
        snprintf(tc->error, tc->size, "LoRA cublasGemmEx failed for %ux%ux%u: %d", m, n, k, rc);
        return false;
    }
    st->cublas_calls++;
    return true;
}

static uint32_t rt_lora_grid256(uint64_t count) {
    uint64_t blocks = (count + 255u) / 256u;
    if (blocks > 16777216u) blocks = 16777216u;
    return (uint32_t)blocks;
}

static bool rt_lora_split(const RtLoraTc *tc, const RtSlot *src, CUdeviceptr dst,
                           bool residual, uint32_t width) {
    uint64_t count = (uint64_t)src->numel;
    uint32_t input = src->dtype, output = tc->dtype, has_residual = residual;
    float scale = output == DT_F16 ? 2048.0f : 1.0f;
    CUdeviceptr ptr = src->dev_ptr, retry = tc->retry;
    bool v4 = (input == DT_F32 && output == DT_BF16 && (count & 3u) == 0 && (width & 3u) == 0);
    void *args[] = {&ptr, &dst, &count, &width, &input, &output, &has_residual, &scale, &retry};
    return rt_lora_launch(tc->st, RT_LORA_SPLIT_FN, rt_lora_grid256(v4 ? (count >> 2) : count), 1, 256,
                          args, tc->code, tc->error, tc->size) > 0;
}

/* A full-precision adapter participates in H and G without dropping its low
 * bits. Gradients likewise use the FP32 H/G via three 16-bit components. */
static bool rt_lora_rank_gemm(const RtLoraTc *tc, uint32_t m, uint32_t n, uint32_t k,
                              const RtSlot *a, bool ta, const RtSlot *b, bool tb,
                              CUdeviceptr c, float alpha) {
    bool split_left = a->dtype != tc->dtype;
    if (!split_left && b->dtype == tc->dtype) {
        return rt_lora_gemm(tc, m, n, k, a->dev_ptr, ta, b->dev_ptr, tb, c, CUDA_R_32F, alpha, 0.0f);
    }
    const RtSlot *split = split_left ? a : b;
    CUdeviceptr part = tc->scratch;
    /* Every staged extent includes the rank, a multiple of eight. */
    CUdeviceptr out = part + (size_t)split->numel * 6;
    uint32_t source_width = split_left ? m : tb ? 0 : n;
    if (!rt_lora_split(tc, split, part, true, source_width) ||
        !rt_lora_gemm(tc, split_left ? m * 3 : m, split_left ? n : n * 3, k,
                       split_left ? part : a->dev_ptr, ta, split_left ? b->dev_ptr : part, tb,
                       out, CUDA_R_32F, 1.0f, 0.0f)) return false;
    float unscale = tc->dtype == DT_F16 ? 1.0f / 2048.0f : 1.0f;
    uint64_t count = (uint64_t)m * n;
    uint32_t output_width = split_left ? 0 : n;
    bool v4 = ((count & 3u) == 0 && (output_width & 3u) == 0);
    void *args[] = {&out, &c, &count, &output_width, &unscale, &alpha};
    return rt_lora_launch(tc->st, RT_LORA_COMBINE_FN, rt_lora_grid256(v4 ? (count >> 2) : count), 1, 256,
                          args, tc->code, tc->error, tc->size) > 0;
}

static bool rt_lora_tc_linear(const RtLoraTc *tc, uint32_t m, uint32_t n, uint32_t k,
                               uint32_t groups, uint32_t shift, uint32_t r, float alpha,
                               RtSlot *x, RtSlot *dy, RtSlot *const *weight,
                               RtSlot *g, RtSlot *y, RtSlot *da, RtSlot *db) {
    RtState *st = tc->st;
    RtSlot *w = weight[0], *s = weight[1], *z = weight[2], *a = weight[3], *b = weight[4], *h = weight[5];
    CUdeviceptr scratch = tc->scratch, retry = tc->retry;
    uint64_t count = (uint64_t)w->numel;
    uint32_t group_shift = shift - 3;
    uint32_t pitch = k % (1u << shift) ? k / 8 : 0, dtype = tc->dtype;
    void *dequant[] = {&w->dev_ptr, &s->dev_ptr, &z->dev_ptr, &scratch,
                       &count, &pitch, &groups, &group_shift, &dtype, &retry};
    if (rt_lora_launch(st, RT_LORA_DEQUANT_FN, rt_lora_grid256(count), 1, 256,
                        dequant, tc->code, tc->error, tc->size) < 0) return false;
    if (!rt_lora_gemm(tc, m, dy ? k : n, dy ? n : k, (dy ? dy : x)->dev_ptr, false,
                       scratch, !dy, y->dev_ptr, tc->cublas_dtype, 1.0f, 0.0f)) return false;

    /* Fast path when alpha == 0 (e.g. reference policy / frozen projections):
     * base GEMM already wrote y (or dx); da and db are mathematically zero. */
    if (alpha == 0.0f) {
        if (!dy) return true;
        if (st->cu.cuMemsetD32Async(db->dev_ptr, 0, (size_t)db->numel, st->cu.stream) != CUDA_SUCCESS ||
            st->cu.cuMemsetD32Async(da->dev_ptr, 0, (size_t)da->numel, st->cu.stream) != CUDA_SUCCESS) {
            strcpy(tc->code, "ERR_CUDA");
            snprintf(tc->error, tc->size, "LoRA zero-alpha grad memset failed");
            return false;
        }
        return true;
    }

    /* The stream is done reading dequantized W when these rank GEMMs reuse it. */
    if (!rt_lora_rank_gemm(tc, m, r, k, x, false, a, true, h->dev_ptr, 1.0f)) return false;
    if (dy && !rt_lora_rank_gemm(tc, m, r, n, dy, false, b, false, g->dev_ptr, 1.0f)) return false;
    {
        RtSlot *low = dy ? g : h, *adapter = dy ? a : b;
        CUdeviceptr adapter_ptr = adapter->dev_ptr;
        if (!rt_lora_split(tc, low, scratch, false, 0)) return false;
        if (adapter->dtype != dtype) {
            adapter_ptr = scratch + (size_t)low->numel * 2;
            if (!rt_lora_split(tc, adapter, adapter_ptr, false, 0)) return false;
        }
        if (!rt_lora_gemm(tc, m, dy ? k : n, r, scratch, false, adapter_ptr, !dy, y->dev_ptr,
                           tc->cublas_dtype, alpha, 1.0f)) return false;
    }
    return !dy ||
        (rt_lora_rank_gemm(tc, n, r, m, dy, true, h, false, db->dev_ptr, alpha) &&
         rt_lora_rank_gemm(tc, r, k, m, g, true, x, false, da->dev_ptr, alpha));
}

static int rt_lora_simt_linear(RtState *st, uint32_t m, uint32_t n, uint32_t k,
                                uint32_t groups, uint32_t shift, uint32_t r, float alpha,
                                RtSlot *x, RtSlot *dy, RtSlot *const *weight,
                                RtSlot *g, RtSlot *y, RtSlot *da, RtSlot *db, CUdeviceptr retry,
                                char *code, char *error, size_t size) {
    RtSlot *w = weight[0], *s = weight[1], *z = weight[2], *a = weight[3], *b = weight[4], *h = weight[5];
    uint32_t project_grid = (uint32_t)((uint64_t)m * r / 4);
    uint32_t nt = (n + 31) / 32, kt = (k + 31) / 32;
    uint32_t base_grid = ((m + 31) / 32) * (dy ? kt : nt);
    uint32_t xt = x->dtype, at = a->dtype, bt = b->dtype, forward = 0, backward = 1;
    void *proj_h[] = {&x->dev_ptr, &a->dev_ptr, &h->dev_ptr, &k, &r, &xt, &at, &forward, &retry};
    int result = rt_lora_launch(st, RT_LORA_PROJECT_FN, project_grid, 1, 128,
                                proj_h, code, error, size);
    if (result < 0) return result;

    RtSlot *left = x, *low = h, *adapter = b;
    uint32_t lt = xt, adt = bt, mode = forward;
    if (dy) {
        lt = dy->dtype;
        void *proj_g[] = {&dy->dev_ptr, &b->dev_ptr, &g->dev_ptr, &n, &r, &lt, &bt, &backward, &retry};
        result = rt_lora_launch(st, RT_LORA_PROJECT_FN, project_grid, 1, 128,
                                proj_g, code, error, size);
        if (result < 0) return result;
        void *grad[] = {&x->dev_ptr, &dy->dev_ptr, &h->dev_ptr, &g->dev_ptr, &da->dev_ptr,
                        &db->dev_ptr, &m, &n, &k, &r, &xt, &lt, &alpha, &retry};
        result = rt_lora_launch(st, RT_LORA_GRAD_FN, kt + nt, r, 256, grad, code, error, size);
        if (result < 0) return result;
        left = dy;
        low = g;
        adapter = a;
        adt = at;
        mode = backward;
    }

    void *linear[] = {&left->dev_ptr, &w->dev_ptr, &s->dev_ptr, &z->dev_ptr, &low->dev_ptr,
                      &adapter->dev_ptr, &y->dev_ptr, &m, &n, &k, &groups, &shift, &r,
                      &lt, &adt, &xt, &mode, &alpha, &retry};
    return rt_lora_launch(st, RT_LORA_LINEAR_FN, base_grid, 1, 256,
                          linear, code, error, size);
}

static int rt_lora_qlora(RtState *st, char **arg, int nargs, bool reverse,
                         char *code, char *error, size_t size) {
    int nslots = reverse ? 12 : 8;
    uint32_t m, n, k, group, r;
    float alpha;
    if (nargs != nslots + 6 ||
        !rt_quant_dim(arg[nslots], &m) || !rt_quant_dim(arg[nslots + 1], &n) ||
        !rt_quant_dim(arg[nslots + 2], &k) || !rt_quant_group(arg[nslots + 3], k, &group) ||
        !rt_lora_rank(arg[nslots + 4], &r) ||
        !rt_ext_parse_f32(arg[nslots + 5], &alpha) || !isfinite(alpha)) {
        return rt_lora_error(code, error, size, reverse
            ? "QLORA_LINEAR_BWD expects x dy packed scale zero a b h g dx da db M N K group rank alpha"
            : "QLORA_LINEAR_FWD expects x packed scale zero a b h y M N K group rank alpha");
    }

    uint32_t groups = (k + group - 1) / group;
    uint32_t shift = group == 32 ? 5 : group == 64 ? 6 : 7;
    uint64_t x_len = (uint64_t)m * k, dy_len = (uint64_t)m * n, w_len = (uint64_t)n * k / 8;
    uint64_t meta_len = (uint64_t)n * groups, h_len = (uint64_t)m * r;
    uint64_t a_len = (uint64_t)r * k, b_len = (uint64_t)n * r;
    uint32_t nt = (n + 31) / 32, kt = (k + 31) / 32;
    uint64_t project_grid = h_len / 4;
    uint64_t base_grid = (uint64_t)((m + 31) / 32) * (reverse ? kt : nt);
    if (project_grid > INT32_MAX || base_grid > INT32_MAX) {
        return rt_lora_error(code, error, size, "QLoRA shape exceeds kernel indexing or grid limits");
    }

    RtSlot *slots[12];
    for (int i = 0; i < nslots; ++i) slots[i] = rt_ext_slot(st, arg[i]);
    RtSlot *x = slots[0], *dy = reverse ? slots[1] : NULL;
    RtSlot **weight = slots + (reverse ? 2 : 1);
    RtSlot *w = weight[0], *s = weight[1], *z = weight[2], *a = weight[3], *b = weight[4], *h = weight[5];
    RtSlot *g = reverse ? slots[8] : NULL, *y = reverse ? slots[9] : slots[7];
    RtSlot *da = reverse ? slots[10] : NULL, *db = reverse ? slots[11] : NULL;
    if (!rt_quant_float_slot(x, x_len) || !rt_quant_packed_slot(w, w_len, true) ||
        !rt_quant_f32_slot(s, meta_len) || !rt_quant_f32_slot(z, meta_len) ||
        !rt_quant_float_slot(a, a_len) || !rt_quant_float_slot(b, b_len) ||
        !rt_quant_f32_slot(h, h_len) || !rt_quant_extent(y, reverse ? x_len : dy_len) ||
        y->dtype != x->dtype ||
        (reverse && (!rt_quant_float_slot(dy, dy_len) || !rt_quant_f32_slot(g, h_len) ||
                     !rt_quant_f32_slot(da, a_len) || !rt_quant_f32_slot(db, b_len))) ||
        !rt_lora_disjoint(slots, reverse ? 7 : 6, nslots)) {
        return rt_lora_error(code, error, size, "QLoRA needs device buffers matching dtype, size and write alias rules");
    }
    if (!rt_lora_load(st, code, error, size)) return -1;

    /* Mixed X/dY formats have no direct GemmEx configuration. F32 and
     * decode-sized projections retain their original FP32 SIMT contractions. */
    if (m >= 16 && x->dtype != DT_F32 && (!reverse || dy->dtype == x->dtype)) {
        uint64_t biggest = a_len > b_len ? a_len : b_len;
        if (h_len > biggest) biggest = h_len;
        uint64_t bytes = biggest * 18;
        if (bytes < w_len * 16) bytes = w_len * 16;
        bool f16 = x->dtype == DT_F16;
        uint64_t need = bytes + (f16 ? 16 : 0);
        CublasApi *cb = &st->cublas;
        CUdeviceptr scratch = 0, graph_ws = 0;
        if (st->cu.is_capturing) {
            int gid = st->cu.capturing_gid;
            /* A capture never depends on eager scratch. SIMT is the fallback if either lease fails. */
            if (cb->loaded && cb->handle && cb->cublasGemmEx && need <= RT_LORA_SCRATCH_MAX &&
                gid > 0 && gid < RT_MAX_CGRAPHS) {
                graph_ws = rt_cublaslt_classic_graph_workspace(st);
                if (graph_ws) {
                    scratch = rt_cg_capture_stream_ws(st, gid, &st->cgraphs[gid].lora_ws, st->cu.stream, (size_t)need);
                    if (st->poisoned) {
                        strcpy(code, "ERR_SESSION_POISONED");
                        snprintf(error, size, "LoRA capture workspace allocation poisoned session");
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
                snprintf(error, size, "LoRA could not enable cuBLAS Tensor Core math: %d", mode);
                return -1;
            }
            CUdeviceptr original = 0;
            cublasStatus_t workspace = CUBLAS_STATUS_SUCCESS;
            if (graph_ws) {
                original = rt_cublas_stream_workspace(cb, st->cu.stream);
                workspace = cb->cublasSetWorkspace_v2(cb->handle, (void *)(uintptr_t)graph_ws,
                                                      RT_CUBLAS_WORKSPACE_BYTES);
                if (workspace != CUBLAS_STATUS_SUCCESS) {
                    strcpy(code, "ERR_CUDA");
                    snprintf(error, size, "LoRA could not bind cuBLAS graph workspace: %d", workspace);
                }
            }
            CUdeviceptr retry = f16 ? scratch + bytes : 0;
            RtLoraTc tc = {st, x->dtype, f16 ? CUDA_R_16F : CUDA_R_16BF, scratch, retry, code, error, size};
            CUresult cleared = f16 && workspace == CUBLAS_STATUS_SUCCESS
                ? st->cu.cuMemsetD32Async(retry, 0, 1, st->cu.stream) : CUDA_SUCCESS;
            if (cleared != CUDA_SUCCESS) {
                strcpy(code, "ERR_CUDA");
                snprintf(error, size, "LoRA FP16 range flag reset failed: %d", cleared);
            }
            bool ok = workspace == CUBLAS_STATUS_SUCCESS && cleared == CUDA_SUCCESS &&
                rt_lora_tc_linear(&tc, m, n, k, groups, shift, r, alpha, x, dy, weight, g, y, da, db);
            if (ok && f16) {
                uint64_t count = (uint64_t)y->numel;
                uint32_t grid = count > 262144 ? 1024 : (uint32_t)((count + 255) / 256);
                void *args[] = {&y->dev_ptr, &retry, &count};
                ok = rt_lora_launch(st, RT_LORA_CHECK_F16_FN, grid, 1, 256, args, code, error, size) > 0 &&
                    rt_lora_simt_linear(st, m, n, k, groups, shift, r, alpha, x, dy, weight,
                                         g, y, da, db, retry, code, error, size) > 0;
            }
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

    return rt_lora_simt_linear(st, m, n, k, groups, shift, r, alpha, x, dy, weight,
                               g, y, da, db, 0, code, error, size);
}

static int rt_lora_sgmv(RtState *st, char **arg, int nargs, bool expand,
                        char *code, char *error, size_t size) {
    int dims = expand ? 5 : 4;
    uint32_t batch, adapters, width, rank;
    float alpha = 0;
    if (nargs != (expand ? 10 : 8) ||
        !rt_quant_dim(arg[dims], &batch) || batch > 65535 ||
        !rt_quant_dim(arg[dims + 1], &adapters) || !rt_quant_dim(arg[dims + 2], &width) ||
        !rt_lora_rank(arg[dims + 3], &rank) ||
        (expand && (!rt_ext_parse_f32(arg[9], &alpha) || !isfinite(alpha)))) {
        return rt_lora_error(code, error, size, expand
            ? "LORA_SGMV_EXPAND expects h b_pool ids base y batch adapters N rank alpha"
            : "LORA_SGMV_SHRINK expects x a_pool ids h batch adapters K rank");
    }
    uint64_t pool_stride = (uint64_t)width * rank;
    if (pool_stride > (RT_MAX_SLOT_BYTES / 2) / adapters) {
        return rt_lora_error(code, error, size, "SGMV adapter pool exceeds device slot limits");
    }

    uint64_t low_len = (uint64_t)batch * rank, dense_len = (uint64_t)batch * width;
    RtSlot *in = rt_ext_slot(st, arg[0]), *pool = rt_ext_slot(st, arg[1]);
    RtSlot *ids = rt_ext_slot(st, arg[2]), *out = rt_ext_slot(st, arg[dims - 1]);
    if (!rt_quant_float_slot(pool, pool_stride * adapters) ||
        !rt_quant_extent(ids, batch) || ids->dtype != DT_I32 ||
        !(expand ? rt_quant_f32_slot(in, low_len) : rt_quant_float_slot(in, dense_len)) ||
        !(expand ? rt_quant_float_slot(out, dense_len) : rt_quant_f32_slot(out, low_len))) {
        return rt_lora_error(code, error, size, "SGMV needs device buffers matching dtype and size");
    }
    RtSlot *slots[] = {in, pool, ids, out};
    if (!rt_lora_disjoint(slots, 3, 4)) {
        return rt_lora_error(code, error, size, "SGMV output can alias only the expand base");
    }

    CUdeviceptr base_ptr = 0;
    if (expand) {
        uint64_t base_id;
        if (!rt_parse_u64(arg[3], &base_id)) {
            return rt_lora_error(code, error, size, "SGMV expand needs a base handle or 0");
        }
        if (base_id) {
            RtSlot *base = rt_lookup_handle(st, base_id);
            if (!rt_quant_extent(base, dense_len) || base->dtype != out->dtype) {
                return rt_lora_error(code, error, size, "SGMV base must have the same size and dtype as output");
            }
            base_ptr = base->dev_ptr;
        }
    }
    if (!rt_lora_load(st, code, error, size)) return -1;

    uint32_t it = in->dtype, pt = pool->dtype, ot = out->dtype;
    if (expand) {
        void *args[] = {&in->dev_ptr, &pool->dev_ptr, &ids->dev_ptr, &base_ptr, &out->dev_ptr,
                        &batch, &adapters, &width, &rank, &pt, &ot, &alpha};
        return rt_lora_launch(st, RT_LORA_EXPAND_FN, (width + 63) / 64, batch, 128,
                              args, code, error, size);
    }
    void *args[] = {&in->dev_ptr, &pool->dev_ptr, &ids->dev_ptr, &out->dev_ptr,
                    &batch, &adapters, &width, &rank, &it, &pt};
    return rt_lora_launch(st, RT_LORA_SHRINK_FN, rank / 4, batch, 128, args, code, error, size);
}

static int rt_cuda_lora_try_dispatch(RtState *st, const char *verb, char **toks, int ntoks,
                                     char *code, char *error, size_t size) {
    bool fwd = strcmp(verb, "QLORA_LINEAR_FWD") == 0;
    bool bwd = strcmp(verb, "QLORA_LINEAR_BWD") == 0;
    bool shrink = strcmp(verb, "LORA_SGMV_SHRINK") == 0;
    bool expand = strcmp(verb, "LORA_SGMV_EXPAND") == 0;
    bool warmup = strcmp(verb, "LORA_WARMUP") == 0;
    if (!fwd && !bwd && !shrink && !expand && !warmup) return 0;
    int arch;
    if (!st->is_cuda || !st->cu.loaded || st->cu.is_mock ||
        strncmp(st->sm_arch, "sm_", 3) != 0 || !rt_parse_int(st->sm_arch + 3, &arch) || arch < 80) {
        strcpy(code, "ERR_UNSUPPORTED");
        snprintf(error, size, "LoRA requires a CUDA device with sm_80 or later");
        return -1;
    }
    if (warmup) {
        uint64_t bytes = 0;
        if (ntoks != 3 && (ntoks != 4 || !rt_parse_u64(toks[3], &bytes) ||
                           bytes < 16 || bytes > RT_LORA_SCRATCH_MAX)) {
            return rt_lora_error(code, error, size, "LORA_WARMUP takes optional scratch bytes (16 to 118 MiB)");
        }
        if (!rt_lora_load(st, code, error, size)) return -1;
        if (bytes) {
            int result = rt_lora_reserve(st, bytes, code, error, size);
            if (result < 0) return result;
            if (!result) return rt_lora_error(code, error, size, "LoRA scratch unavailable for the requested size");
        }
        return 1;
    }
    if (fwd || bwd) return rt_lora_qlora(st, toks + 3, ntoks - 3, bwd, code, error, size);
    return rt_lora_sgmv(st, toks + 3, ntoks - 3, expand, code, error, size);
}

#endif /* ALIEN_ML_RT_CUDA_LORA_H */
