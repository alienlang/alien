#ifndef ALIEN_ML_RT_CUDA_TRAIN_FUSED_H
#define ALIEN_ML_RT_CUDA_TRAIN_FUSED_H

/* CUDA_CROSS_ENTROPY_FWD_BWD logits targets loss dlogits scratch N V ignore_index grad_scale [ld]
 *
 * The optional row stride ld defaults to V and may extend to the end of the last tile.
 * Padding is excluded from the loss and counts and is written as zero in dlogits. This lets
 * callers align the head projection's GEMM dimensions without adding any target classes.
 *
 * Read each 1,024-column tile once into registers and reduce it to a (max, sumexp) pair.
 * Merge the pairs with stable max rescaling, then reduce the row losses and valid counts.
 * A second logits read writes final dlogits directly, possibly over logits. Writing final
 * gradients on the first read would require retaining the entire row until its denominator
 * is known. No full-size FP32 log-probability or probability buffer is used.
 *
 * Scratch: 2*N*ceil(V/1024) FP32 tile scalars, 3*N FP32 row scalars, and 1 FP32 reciprocal
 * valid count. All are written before use on the compute stream, including on replay. A
 * target equal to ignore_index masks its entire row, even if it contains NaNs; all ignored
 * yields zero loss and gradient. An invalid non-ignored target yields NaN for that row and
 * loss without an out-of-bounds read. NaN, +inf and all -inf logits poison their valid row.
 */
#define RT_TRAIN_TILE 1024u
#define RT_TRAIN_TILE_THREADS 128u
#define RT_TRAIN_THREADS 256u

/* Pure-Alien PTX emitted into build-time overlay rt_cuda_train_fused_ptx.h
 * by ext/ml/kernels/emit_ml_ptx.aln (source: ext/ml/kernels/emit_train_fused.aln;
 * 4 .visible .entry kernels, PTX 7.0 sm_80, 0 .local, 0 spills, 0 B stack).
 * Dtype bits: 0 = bf16 logits, 1 = i64 targets, 2 = bf16 dlogits, 3 = packed bf16 reads,
 * 4 = packed bf16 writes, 5 = packed float4 f32 reads, 6 = packed float4 f32 writes. */
#ifdef ALIEN_ML_HAVE_GENERATED_PTX
#include "rt_cuda_train_fused_ptx.h"
#endif

#ifndef ALIEN_ML_HAVE_C8D2B_LEAVES
#error "ext/ml/rt_cuda_train_fused.h requires -DALIEN_ML_HAVE_C8D2B_LEAVES + rt_c8d2b_mla_train_leaves.o"
#endif

/* Host code shares pointer parsing, alias checks and capture failure handling
 * with the XFORM kernels (included before this header by the runtime). */
#define TR_ERR(code, ...)                                          \
    do {                                                           \
        if (errcode) snprintf(errcode, 64, "%s", (code));            \
        if (errbuf && errsz) snprintf(errbuf, errsz, __VA_ARGS__);    \
    } while (0)

typedef struct {
    int64_t n, v, has_ld, ld, gs_f64_bits, ignore_idx;
} C8d2bTfReq;
typedef struct {
    int64_t fn, grid, threads, n_params;
    uint64_t vals[12];
} C8d2bTfK;
typedef struct {
    int64_t tiles, ld, blocks, dt;
    uint64_t rows_ptr, inv_ptr;
    int64_t scale_f32_bits, n_launches;
    C8d2bTfK k[4];
} C8d2bTfPlan;
_Static_assert(sizeof(C8d2bTfReq) == 48 && offsetof(C8d2bTfReq, ignore_idx) == 40 &&
               sizeof(C8d2bTfK) == 128 && offsetof(C8d2bTfK, vals) == 32 &&
               sizeof(C8d2bTfPlan) == 576 && offsetof(C8d2bTfPlan, k) == 64,
               "C8d2bTf ABI");

extern int64_t c8d2b_tf_plan_xent(const uint8_t *req, int64_t rlen, const uint8_t *args, int64_t alen,
                                  uint8_t *out, int64_t olen);

enum { TR_TILES, TR_ROWS, TR_BATCH_MEAN, TR_WRITE_GRAD, TR_FN_COUNT };
_Static_assert(TR_TILES == 0 && TR_ROWS == 1 && TR_BATCH_MEAN == 2 && TR_WRITE_GRAD == 3 && TR_FN_COUNT == 4 &&
               RT_TRAIN_TILE == 1024 && RT_TRAIN_TILE_THREADS == 128 && RT_TRAIN_THREADS == 256,
               "train-fused constant pins for c8d2b_tf_plan_xent");
typedef struct {
    CUmodule mod;
    CUfunction fn[TR_FN_COUNT];
} RtTrainFused;

/* Lazy loading must happen outside stream capture. No graph owns the module. */
static bool rt_train_ensure(RtState *st, RtTrainFused *tf, char *errcode, char *errbuf, size_t errsz) {
    if (tf->mod) return true;
    if (st->cu.is_capturing) {
        TR_ERR("ERR_INVALID_ARG", "training PTX not loaded: warm up CUDA_CROSS_ENTROPY_FWD_BWD before capture");
        return false;
    }
#ifndef ALIEN_ML_HAVE_GENERATED_PTX
    TR_ERR("ERR_NO_CUDA", "train_fused built without generated PTX overlay");
    return false;
#else
    static const char *const names[TR_FN_COUNT] = {
        "alien_train_xent_tiles", "alien_train_xent_rows", "alien_train_xent_mean", "alien_train_xent_grad"
    };
    CUmodule mod = NULL;
    CUresult r = st->cu.cuModuleLoadDataEx(&mod, RT_CUDA_TRAIN_FUSED_PTX, 0, NULL, NULL);
    if (r != CUDA_SUCCESS || !mod) {
        TR_ERR("ERR_CUDA", "cuModuleLoadDataEx(train fused) failed: %d", r);
        return false;
    }
    for (int i = 0; i < TR_FN_COUNT; ++i) {
        r = st->cu.cuModuleGetFunction(&tf->fn[i], mod, names[i]);
        if (r != CUDA_SUCCESS) {
            st->cu.cuModuleUnload(mod);
            TR_ERR("ERR_CUDA", "cuModuleGetFunction(%s) failed: %d", names[i], r);
            return false;
        }
    }
    tf->mod = mod;
    return true;
#endif
}

/* An enqueue error after a write invalidates the capture or poisons the eager session. */
static bool rt_train_launch(RtState *st, CUfunction fn, unsigned grid, unsigned threads, void **params,
                            bool prior_write, const char *phase, char *errcode, char *errbuf, size_t errsz) {
    CUresult r = st->cu.cuLaunchKernel(fn, grid, 1u, 1u, threads, 1u, 1u, 0u,
                                      st->cu.stream, params, NULL);
    if (r != CUDA_SUCCESS) {
        rt_cgraph_mark_failed(st);
        TR_ERR("ERR_CUDA", "CUDA_CROSS_ENTROPY_FWD_BWD %s launch failed: %d", phase, r);
        return rt_xf_launch_after_write(st, false, prior_write);
    }
    st->cuda_launches++;
    return true;
}

/* Formats the exact diagnostic for a tensor c8d2b_tf_plan_xent rejected (only exact logits/dlogits aliases are safe).
 * Returns true if every view is valid, i.e. the leaf failed for another reason. */
static bool rt_train_xent_views(const XfArg *a, int n, int64_t nv, int64_t scratch,
                                char *errcode, char *errbuf, size_t errsz) {
    const char *verb = "CUDA_CROSS_ENTROPY_FWD_BWD";
    const XfArg *plain_out[] = {&a[2], &a[4]};
    const XfArg *plain_in[] = {&a[0], &a[1], &a[3]};
    const int64_t out_n[] = {1, scratch}, in_n[] = {nv, n, nv};
    return rt_xf_need(&a[0], true, XF_FLOAT, nv, "logits", errcode, errbuf, errsz) &&
           rt_xf_need(&a[1], true, XF_IDX, n, "targets", errcode, errbuf, errsz) &&
           rt_xf_need(&a[2], true, XF_F32, 1, "loss", errcode, errbuf, errsz) &&
           rt_xf_need(&a[3], false, XF_FLOAT, nv, "dlogits", errcode, errbuf, errsz) &&
           rt_xf_need(&a[4], true, XF_F32, scratch, "scratch", errcode, errbuf, errsz) &&
           rt_xf_check_disjoint(verb, plain_out, out_n, 2, plain_in, in_n, 3, errcode, errbuf, errsz) &&
           rt_xf_check_exact_alias(verb, &a[3], nv, &a[0], nv, true, errcode, errbuf, errsz) &&
           rt_xf_check_exact_alias(verb, &a[3], nv, &a[1], n, false, errcode, errbuf, errsz);
}

/* Bounds every leaf-returned index before the launch loop uses it. */
static bool rt_train_plan_ok(const C8d2bTfPlan *pl) {
    if (pl->n_launches < 3 || pl->n_launches > TR_FN_COUNT) return false;
    for (int i = 0; i < (int)pl->n_launches; ++i)
        if (pl->k[i].fn != i || pl->k[i].n_params < 1 || pl->k[i].n_params > 12) return false;
    return true;
}

/* Launch with caller-owned scratch so the full operation is capturable and stream ordered. */
static bool rt_train_xent(RtState *st, RtTrainFused *tf, char **toks, int ntoks,
                          char *errcode, char *errbuf, size_t errsz) {
    (void)rt_xf_bit; /* its last caller moved to the leaf; rt_cuda_xform_ops.h still defines it as plain static */
    if (ntoks != 12 && ntoks != 13) {
        TR_ERR("ERR_PARSE", "CUDA_CROSS_ENTROPY_FWD_BWD expects 9 args plus optional row stride");
        return false;
    }
    XfArg a[5];
    XfArgDesc ad[5];
    for (int i = 0; i < 5; ++i) {
        if (!rt_xf_arg(st, toks[3 + i], &a[i], errcode, errbuf, errsz)) return false;
        ad[i] = (XfArgDesc){a[i].present ? 1 : 0, (int64_t)a[i].ptr, a[i].avail, (int64_t)a[i].dt};
    }
    int n = 0, v = 0, ld_in = 0;
    int64_t ignore = 0;
    double gs = 0.0;
    bool dims_ok = rt_xf_int(toks[8], 1, XF_MAX_DIM, &n) && rt_xf_int(toks[9], 1, XF_MAX_DIM, &v) &&
                   rt_parse_i64(toks[10], &ignore) && rt_xf_f64(toks[11], &gs);
    if (ntoks == 13 && !rt_xf_int(toks[12], 0, INT32_MAX, &ld_in)) ld_in = -1;
    uint64_t gs_bits = 0;
    memcpy(&gs_bits, &gs, sizeof(gs_bits));
    C8d2bTfReq req = {n, v, ntoks == 13 ? 1 : 0, ld_in, (int64_t)gs_bits, ignore};
    C8d2bTfPlan pl = {0};
    int64_t rc = !dims_ok ? -1 : c8d2b_tf_plan_xent((const uint8_t *)&req, (int64_t)sizeof(req),
                                                    (const uint8_t *)ad, (int64_t)sizeof(ad),
                                                    (uint8_t *)&pl, (int64_t)sizeof(pl));
    static const char *const why[3] = {"bad N/V/ignore_index/grad_scale",
                                       "stride must be within V and the last tile end", "tile grid is too large"};
    if (rc < 0 && rc >= -3) {
        TR_ERR(rc == -1 ? "ERR_PARSE" : "ERR_INVALID_ARG", "CUDA_CROSS_ENTROPY_FWD_BWD: %s", why[-rc - 1]);
        return false;
    }
    if (rc != 0 || !rt_train_plan_ok(&pl)) {
        if (rt_train_xent_views(a, n, n * pl.ld, 2 * pl.blocks + 3 * (int64_t)n + 1, errcode, errbuf, errsz))
            TR_ERR("ERR_INVALID_ARG", "CUDA_CROSS_ENTROPY_FWD_BWD: invalid launch plan (%" PRId64 ")", rc);
        return false;
    }
    if (!rt_train_ensure(st, tf, errcode, errbuf, errsz)) return false;
    static const char *const phases[TR_FN_COUNT] = {"tiles", "rows", "mean", "dlogits"};
    for (int i = 0; i < (int)pl.n_launches; ++i) {
        C8d2bTfK *K = &pl.k[i];
        void *params[12];
        for (int j = 0; j < (int)K->n_params; ++j) params[j] = &K->vals[j];
        if (!rt_train_launch(st, tf->fn[K->fn], (unsigned)K->grid, (unsigned)K->threads, params, i > 0, phases[i],
                             errcode, errbuf, errsz))
            return false;
    }
    return true;
}

#undef TR_ERR

#endif /* ALIEN_ML_RT_CUDA_TRAIN_FUSED_H */
