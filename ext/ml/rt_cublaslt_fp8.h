#ifndef ALIEN_ML_RT_CUBLASLT_FP8_H
#define ALIEN_ML_RT_CUBLASLT_FP8_H

/* Weight-only QGEMM keeps its public activation and output dtypes. Lt sees
 * E4M3 activations converted by a guarded kernel and emits unscaled F32.
 * Use a workspace-free algorithm to keep graph captures and side streams
 * independent. Cache both usable and unsupported shapes. */
static void rt_fp8_lt_prepare(struct RtCublasLt *lt, RtLtEntry *e, RtLtKey key) {
    RtLtEntry f = {.key = key};
    int32_t trans = CUBLAS_OP_T;
    RtLtHeuristic h;
    int count = 0;
    /* Row-major O[M,N] = A[M,K] @ W[N,K]^T is column-major
     * O[N,M] = transpose(W[K,N]) @ A[K,M]. Lt FP8 requires TN. */
    if (lt->op_create(&f.op, CUBLAS_COMPUTE_32F, CUDA_R_32F) == CUBLAS_STATUS_SUCCESS &&
        lt->op_set(f.op, RT_LT_DESC_TRANSA, &trans, sizeof(trans)) == CUBLAS_STATUS_SUCCESS &&
        lt->layout_create(&f.first, CUDA_R_8F_E4M3, key.k, key.n, key.k) == CUBLAS_STATUS_SUCCESS &&
        lt->layout_create(&f.second, CUDA_R_8F_E4M3, key.k, key.m, key.k) == CUBLAS_STATUS_SUCCESS &&
        lt->layout_create(&f.out, CUDA_R_32F, key.n, key.m, key.n) == CUBLAS_STATUS_SUCCESS &&
        lt->heuristic(lt->handle, f.op, f.first, f.second, f.out, f.out,
                      lt->no_workspace_pref, 1, &h, &count) == CUBLAS_STATUS_SUCCESS &&
        count == 1 && h.state == CUBLAS_STATUS_SUCCESS && h.workspace_size == 0) {
        f.algo = h.algo;
    } else {
        rt_lt_entry_destroy(lt, &f);
        f = (RtLtEntry){.key = key};
    }
    rt_lt_entry_destroy(lt, e);
    *e = f;
}

/* Dry plan warm-up populates this cache; a cold manual capture just uses PTX. */
static const RtLtEntry *rt_fp8_lt_entry(RtState *st, int64_t m, int64_t n, int64_t k) {
    struct RtCublasLt *lt = st->cublaslt;
    if (!st->cu.fn_fp8_lt_pack || !lt || !lt->handle || !lt->plain_enabled || !lt->no_workspace_pref ||
        m > INT_MAX || n > INT_MAX || k > INT_MAX || ((m | n) & 15) || (k & 31)) return NULL;
    const char *opt = getenv("ALIEN_ML_FP8_LT");
    if (opt && strcmp(opt, "0") == 0) return NULL;
    RtLtKey key = {.m = (int)m, .n = (int)n, .k = (int)k, .tb = 1,
                   .lda = (int)k, .ldb = (int)k, .ldc = (int)n, .dtype = DT_U8, .ep = RT_LT_NONE};
    RtLtEntry *old = NULL;
    RtLtEntry *hit = rt_lt_find_entry(lt->plain_entries, lt->n_plain_entries, RT_LT_PLAIN_CACHE_SIZE, key, &old);
    if (!hit) {
        if (st->cu.is_capturing) return NULL;
        if (!old->used) ++lt->n_plain_entries;
        rt_fp8_lt_prepare(lt, old, key);
        hit = old;
    }
    hit->used = ++lt->plain_clock;
    return hit->op ? hit : NULL;
}

/* A launch error is not eligible for retry: it may have invalidated a CUDA
 * graph capture. The caller owns the output slot on both paths. */
static bool rt_fp8_lt_run(RtState *st, const RtLtEntry *e, CUdeviceptr a, CUdeviceptr w, CUdeviceptr c,
                           char *ec, char *eb, size_t ez) {
    const RtLtStreamBufs none = {0};
    RtSlot packed = {.dev_ptr = a};
    cublasStatus_t status = rt_lt_matmul_raw(st, &none, e, (const void *)(uintptr_t)w, &packed,
                                            (void *)(uintptr_t)c, &e->algo, 0);
    if (status != CUBLAS_STATUS_SUCCESS) {
        rt_cgraph_mark_failed(st);
        if (ec) strcpy(ec, "ERR_CUDA");
        if (eb && ez) snprintf(eb, ez, "cuBLASLt FP8 QGEMM launch failed: %d", status);
        return false;
    }
    st->cublas_calls++;
    return true;
}

#endif
