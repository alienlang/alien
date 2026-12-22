#ifndef ALIEN_ML_RT_CUDA_LLAMA3_TP4_KERNELS_H
#define ALIEN_ML_RT_CUDA_LLAMA3_TP4_KERNELS_H

#include "rt_common.h"

/* The serving path reuses the W4T, Transformer, PagedAttention, and sampling
 * modules. These kernels handle weight fixtures and the vocab shard layout. */
/* Pure-Alien PTX emitted into build-time overlay rt_cuda_llama3_tp4_ptx.h
 * by ext/ml/kernels/emit_ml_ptx.aln (source: ext/ml/kernels/emit_llama3_tp4.aln). */
#ifdef ALIEN_ML_HAVE_GENERATED_PTX
#include "rt_cuda_llama3_tp4_ptx.h"
#endif

typedef struct {
    CUmodule mod;
    CUfunction fill, embed, transpose, metadata, metadata_dev, add_rmsnorm, qkv_split, fold_gain_bf16, spec_unpack;
} RtLlama3Kernels;

static bool rt_llama3_kernel_error(CUresult result, const char *op, char *errcode, char *errbuf, size_t errsz) {
    strcpy(errcode, "ERR_CUDA");
    snprintf(errbuf, errsz, "%s failed: %d", op, result);
    return false;
}

static void rt_llama3_kernels_destroy(RtState *st, RtLlama3Kernels *ops) {
    bool cap_blocked = st && (st->cu.is_capturing || st->cu.capture_stuck);
    bool cu_ok = st && st->cu.loaded && !st->poisoned && !cap_blocked;
    if (ops->mod) {
        if (cu_ok && st->cu.cuModuleUnload) (void)st->cu.cuModuleUnload(ops->mod);
        else if (cap_blocked) (void)rt_cublas_defer_stuck_handle((void *)ops->mod);
    }
    *ops = (RtLlama3Kernels){0};
}

static bool rt_llama3_kernels_init(RtState *st, RtLlama3Kernels *ops, char *errcode, char *errbuf, size_t errsz) {
    if (ops->mod) return true;
#ifndef ALIEN_ML_HAVE_GENERATED_PTX
    (void)st;
    strcpy(errcode, "ERR_NO_CUDA");
    snprintf(errbuf, errsz, "Llama 3 TP4 built without generated PTX overlay");
    return false;
#else
    CUresult result = st->cu.cuModuleLoadDataEx(&ops->mod, rt_llama3_tp4_ptx, 0, NULL, NULL);
    if (result != CUDA_SUCCESS) {
        ops->mod = NULL;
        return rt_llama3_kernel_error(result, "cuModuleLoadDataEx(Llama 3)", errcode, errbuf, errsz);
    }
    const char *const names[] = {
        "alien_llama3_fill_words", "alien_llama3_embed", "alien_llama3_transpose_logits",
        "alien_llama3_metadata", "alien_llama3_metadata_dev", "alien_llama3_add_rmsnorm", "alien_llama3_qkv_split",
        "alien_llama3_fold_gain_bf16", "alien_llama3_spec_unpack"
    };
    CUfunction *const functions[] = {&ops->fill, &ops->embed, &ops->transpose, &ops->metadata, &ops->metadata_dev,
                                     &ops->add_rmsnorm, &ops->qkv_split, &ops->fold_gain_bf16, &ops->spec_unpack};
    for (size_t i = 0; i < sizeof(names) / sizeof(names[0]); ++i) {
        result = st->cu.cuModuleGetFunction(functions[i], ops->mod, names[i]);
        if (result != CUDA_SUCCESS) {
            rt_llama3_kernels_destroy(st, ops);
            return rt_llama3_kernel_error(result, names[i], errcode, errbuf, errsz);
        }
    }
    return true;
#endif
}

/* All entries use 256 threads along their contiguous dimension. */
static bool rt_llama3_launch_helper(RtState *st, CUfunction fn, const char *op,
                                   unsigned cols, unsigned gy, unsigned gz, void **args,
                                   char *errcode, char *errbuf, size_t errsz) {
    if (!cols || !gy || gy > 65535u || !gz || gz > 65535u) {
        strcpy(errcode, "ERR_INVALID_ARG");
        snprintf(errbuf, errsz, "%s exceeds CUDA grid limits", op);
        return false;
    }
    unsigned gx = cols / 256u + (cols % 256u != 0);
    CUresult result = st->cu.cuLaunchKernel(fn, gx, gy, gz, 256, 1, 1, 0, st->cu.stream, args, NULL);
    if (result != CUDA_SUCCESS) return rt_llama3_kernel_error(result, op, errcode, errbuf, errsz);
    st->cuda_launches++;
    return true;
}

static bool rt_llama3_fill_words(RtState *st, RtLlama3Kernels *ops, CUdeviceptr out,
                                unsigned rows, unsigned word_cols, unsigned row_off, unsigned col_words_off,
                                uint32_t seed, char *errcode, char *errbuf, size_t errsz) {
    void *args[] = {&out, &word_cols, &row_off, &col_words_off, &seed};
    return rt_llama3_launch_helper(st, ops->fill, "alien_llama3_fill_words", word_cols, rows, 1, args,
                                  errcode, errbuf, errsz);
}

static bool rt_llama3_embed(RtState *st, RtLlama3Kernels *ops, CUdeviceptr out, CUdeviceptr weights,
                           CUdeviceptr scales, CUdeviceptr tokens, unsigned batch, unsigned dim,
                           unsigned local_vocab, unsigned vocab_off, char *errcode, char *errbuf, size_t errsz) {
    unsigned weight_stride = dim / 8u + (dim % 8u != 0);
    unsigned scale_stride = dim / 128u + (dim % 128u != 0);
    void *args[] = {&out, &weights, &scales, &tokens, &dim, &local_vocab, &vocab_off, &weight_stride, &scale_stride};
    return rt_llama3_launch_helper(st, ops->embed, "alien_llama3_embed", dim, batch, 1, args, errcode, errbuf, errsz);
}

static bool rt_llama3_transpose_logits(RtState *st, RtLlama3Kernels *ops, CUdeviceptr out, CUdeviceptr in,
                                       unsigned world, unsigned batch, unsigned local_vocab,
                                       char *errcode, char *errbuf, size_t errsz) {
    void *args[] = {&out, &in, &local_vocab};
    return rt_llama3_launch_helper(st, ops->transpose, "alien_llama3_transpose_logits", local_vocab, batch, world,
                                  args, errcode, errbuf, errsz);
}

static bool rt_llama3_metadata(RtState *st, RtLlama3Kernels *ops, CUdeviceptr pos,
                               CUdeviceptr ctx, CUdeviceptr slots, unsigned step,
                               unsigned batch, unsigned capacity_rounded,
                               char *errcode, char *errbuf, size_t errsz) {
    if (!batch || step >= capacity_rounded || step >= INT32_MAX ||
        (uint64_t)(batch - 1u) * capacity_rounded + step > INT32_MAX) {
        strcpy(errcode, "ERR_INVALID_ARG");
        snprintf(errbuf, errsz, "LLAMA3 metadata exceeds I32 slot or context limits");
        return false;
    }
    void *args[] = {&pos, &ctx, &slots, &step, &batch, &capacity_rounded};
    return rt_llama3_launch_helper(st, ops->metadata, "alien_llama3_metadata", batch, 1u, 1u, args,
                                  errcode, errbuf, errsz);
}

/* C5 whole-step graph: the step is read from (and advanced in) the device word at step_ptr. */
static bool rt_llama3_metadata_dev(RtState *st, RtLlama3Kernels *ops, CUdeviceptr pos,
                                   CUdeviceptr ctx, CUdeviceptr slots, CUdeviceptr step_ptr,
                                   unsigned batch, unsigned capacity_rounded,
                                   char *errcode, char *errbuf, size_t errsz) {
    if (!batch || batch > 256u || !capacity_rounded ||
        (uint64_t)batch * capacity_rounded > INT32_MAX) {
        strcpy(errcode, "ERR_INVALID_ARG");
        snprintf(errbuf, errsz, "LLAMA3 device metadata exceeds one CTA or I32 slot limits");
        return false;
    }
    void *args[] = {&pos, &ctx, &slots, &step_ptr, &batch, &capacity_rounded};
    return rt_llama3_launch_helper(st, ops->metadata_dev, "alien_llama3_metadata_dev", batch, 1u, 1u, args,
                                  errcode, errbuf, errsz);
}

/* C6: y = RMSNorm(x (+ r)) * w with xsum = x + r (r, xsum optional), bf16, one CTA per row. Requires D % 256 == 0 and
 * D <= 8192 (one 16-byte chunk per thread, whole warps) and 16-byte aligned rows. */
static bool rt_llama3_add_rmsnorm(RtState *st, RtLlama3Kernels *ops, CUdeviceptr x, CUdeviceptr r, CUdeviceptr w,
                                  CUdeviceptr xsum, CUdeviceptr y, unsigned rows, unsigned dim, float eps,
                                  char *errcode, char *errbuf, size_t errsz) {
    if (!rows || rows > 65535u || dim % 256u || dim > 8192u || ((x | r | w | xsum | y) & 15u)) {
        strcpy(errcode, "ERR_INVALID_ARG");
        snprintf(errbuf, errsz, "Llama-3 fused RMSNorm needs D %% 256 == 0, D <= 8192 and aligned rows");
        return false;
    }
    int d8 = (int)(dim / 8u), d = (int)dim;
    void *args[] = {&x, &r, &w, &xsum, &y, &d8, &d, &eps};
    CUresult result = st->cu.cuLaunchKernel(ops->add_rmsnorm, rows, 1, 1, (unsigned)d8, 1, 1, 0, st->cu.stream,
                                            args, NULL);
    if (result != CUDA_SUCCESS) return rt_llama3_kernel_error(result, "alien_llama3_add_rmsnorm", errcode, errbuf, errsz);
    st->cuda_launches++;
    return true;
}

/* C6: fused QKV output [rows, nq + 2 nk] -> contiguous q, k, v (nq, nk multiples of 8, 16-byte aligned). */
static bool rt_llama3_qkv_split(RtState *st, RtLlama3Kernels *ops, CUdeviceptr qkv, CUdeviceptr q, CUdeviceptr k,
                                CUdeviceptr v, unsigned rows, unsigned nq, unsigned nk,
                                char *errcode, char *errbuf, size_t errsz) {
    if (!rows || rows > 65535u || nq % 8u || nk % 8u || ((qkv | q | k | v) & 15u)) {
        strcpy(errcode, "ERR_INVALID_ARG");
        snprintf(errbuf, errsz, "Llama-3 QKV split needs 8-column multiples and aligned rows");
        return false;
    }
    int nq8 = (int)(nq / 8u), nk8 = (int)(nk / 8u);
    void *args[] = {&qkv, &q, &k, &v, &nq8, &nk8};
    CUresult result = st->cu.cuLaunchKernel(ops->qkv_split, rows, 1, 1, 256, 1, 1, 0, st->cu.stream, args, NULL);
    if (result != CUDA_SUCCESS) return rt_llama3_kernel_error(result, "alien_llama3_qkv_split", errcode, errbuf, errsz);
    st->cuda_launches++;
    return true;
}

/* Wave 4: in-place BF16 column-wise multiplication mat[rows, cols] *= gain[cols] prior to W4 quantization. */
static bool rt_llama3_fold_gain_bf16(RtState *st, RtLlama3Kernels *ops, CUdeviceptr mat, CUdeviceptr gain,
                                     unsigned rows, unsigned cols, char *errcode, char *errbuf, size_t errsz) {
    void *args[] = {&mat, &gain, &cols};
    return rt_llama3_launch_helper(st, ops->fold_gain_bf16, "alien_llama3_fold_gain_bf16", cols, rows, 1u, args,
                                   errcode, errbuf, errsz);
}

/* W5: speculative verify metadata from the broadcast record bc = {p, t_0 .. t_{rows-1}} (see the PTX comment). */
static bool rt_llama3_spec_unpack(RtState *st, RtLlama3Kernels *ops, CUdeviceptr bc, CUdeviceptr tokens, CUdeviceptr pos,
                                  CUdeviceptr ctx, CUdeviceptr slots, unsigned rows, unsigned capacity, unsigned vocab,
                                  char *errcode, char *errbuf, size_t errsz) {
    if (!rows || rows > 256u || rows > capacity || capacity > INT32_MAX || !vocab) {
        strcpy(errcode, "ERR_INVALID_ARG");
        snprintf(errbuf, errsz, "LLAMA3 speculative metadata exceeds one CTA or the cache");
        return false;
    }
    void *args[] = {&bc, &tokens, &pos, &ctx, &slots, &rows, &capacity, &vocab};
    return rt_llama3_launch_helper(st, ops->spec_unpack, "alien_llama3_spec_unpack", rows, 1u, 1u, args,
                                  errcode, errbuf, errsz);
}

#endif /* ALIEN_ML_RT_CUDA_LLAMA3_TP4_KERNELS_H */
