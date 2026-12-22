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

/* Host code shares pointer parsing, alias checks and capture failure handling
 * with the XFORM kernels (included before this header by the runtime). */
#define TR_ERR(code, ...)                                          \
    do {                                                           \
        if (errcode) snprintf(errcode, 64, "%s", (code));            \
        if (errbuf && errsz) snprintf(errbuf, errsz, __VA_ARGS__);    \
    } while (0)

enum { TR_TILES, TR_ROWS, TR_BATCH_MEAN, TR_WRITE_GRAD, TR_FN_COUNT };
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

/* Validate aliases and extents before any enqueue; only exact logits/dlogits aliases are safe. */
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

/* Launch with caller-owned scratch so the full operation is capturable and stream ordered. */
static bool rt_train_xent(RtState *st, RtTrainFused *tf, char **toks, int ntoks,
                          char *errcode, char *errbuf, size_t errsz) {
    if (ntoks != 12 && ntoks != 13) {
        TR_ERR("ERR_PARSE", "CUDA_CROSS_ENTROPY_FWD_BWD expects 9 args plus optional row stride");
        return false;
    }
    XfArg a[5];
    for (int i = 0; i < 5; ++i)
        if (!rt_xf_arg(st, toks[3 + i], &a[i], errcode, errbuf, errsz)) return false;
    int n, v;
    int64_t ignore;
    double gs;
    if (!rt_xf_int(toks[8], 1, XF_MAX_DIM, &n) || !rt_xf_int(toks[9], 1, XF_MAX_DIM, &v) ||
        !rt_parse_i64(toks[10], &ignore) || !rt_xf_f64(toks[11], &gs) || !isfinite(gs) || fabs(gs) > FLT_MAX) {
        TR_ERR("ERR_PARSE", "CUDA_CROSS_ENTROPY_FWD_BWD: bad N/V/ignore_index/grad_scale");
        return false;
    }
    unsigned tiles = ((unsigned)v + RT_TRAIN_TILE - 1u) / RT_TRAIN_TILE;
    int ld = v;
    if (ntoks == 13 && !rt_xf_int(toks[12], v, (int)(tiles * RT_TRAIN_TILE), &ld)) {
        TR_ERR("ERR_INVALID_ARG", "CUDA_CROSS_ENTROPY_FWD_BWD: stride must be within V and the last tile end");
        return false;
    }
    int64_t blocks = (int64_t)n * tiles;
    if (blocks > INT32_MAX) {
        TR_ERR("ERR_INVALID_ARG", "CUDA_CROSS_ENTROPY_FWD_BWD: tile grid is too large");
        return false;
    }
    int64_t scratch = 2 * blocks + 3 * (int64_t)n + 1;
    if (!rt_train_xent_views(a, n, (int64_t)n * ld, scratch, errcode, errbuf, errsz) ||
        !rt_train_ensure(st, tf, errcode, errbuf, errsz)) return false;
    CUdeviceptr logits = a[0].ptr, targets = a[1].ptr, loss = a[2].ptr, grad = rt_xf_p(&a[3]);
    CUdeviceptr stats = a[4].ptr, rows = stats + (CUdeviceptr)blocks * 8u, inv = rows + (CUdeviceptr)n * 12u;
    int dt = rt_xf_bit(&a[0], 0) | rt_xf_bit(&a[1], 1) | rt_xf_bit(&a[3], 2);
    if ((dt & 1) && !(ld & 1) && !(logits & 3u)) {
        dt |= 8;
        if ((dt & 4) && !(grad & 3u)) dt |= 16;
    } else if (!(dt & 1) && !(ld & 3) && !(logits & 15u)) {
        dt |= 32;
        if (a[3].present && !(dt & 4) && !(grad & 15u)) dt |= 64;
    }
    float scale = (float)gs;
    void *tile_p[] = {&logits, &targets, &stats, &v, &ld, &tiles, &dt, &ignore};
    void *row_p[] = {&logits, &targets, &stats, &rows, &v, &ld, &tiles, &dt, &ignore};
    void *mean_p[] = {&targets, &rows, &loss, &inv, &n, &dt, &ignore};
    void *grad_p[] = {&logits, &targets, &rows, &inv, &grad, &v, &ld, &tiles, &dt, &ignore, &scale};
    return rt_train_launch(st, tf->fn[TR_TILES], (unsigned)blocks, RT_TRAIN_TILE_THREADS, tile_p, false, "tiles",
                           errcode, errbuf, errsz) &&
           rt_train_launch(st, tf->fn[TR_ROWS], (unsigned)n, RT_TRAIN_THREADS, row_p, true, "rows",
                           errcode, errbuf, errsz) &&
           rt_train_launch(st, tf->fn[TR_BATCH_MEAN], 1u, RT_TRAIN_THREADS, mean_p, true, "mean",
                           errcode, errbuf, errsz) &&
           (!grad || rt_train_launch(st, tf->fn[TR_WRITE_GRAD], (unsigned)blocks, RT_TRAIN_THREADS, grad_p, true,
                                     "dlogits", errcode, errbuf, errsz));
}

#undef TR_ERR

#endif /* ALIEN_ML_RT_CUDA_TRAIN_FUSED_H */
