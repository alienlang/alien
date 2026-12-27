#ifndef ALIEN_ML_RT_CUDA_SHAMPOO_H
#define ALIEN_ML_RT_CUDA_SHAMPOO_H

#ifndef ALIEN_ML_HAVE_W4A_LEAVES
#error "rt_cuda_shampoo.h requires -DALIEN_ML_HAVE_W4A_LEAVES + rt_cuda_shampoo_leaves.o"
#endif
#ifndef ALIEN_ML_HAVE_W10D_CUDA_SHAMPOO_CG_LEAVES
#error "ext/ml/rt_cuda_shampoo.h requires -DALIEN_ML_HAVE_W10D_CUDA_SHAMPOO_CG_LEAVES and rt_w10d_cuda_shampoo_cg_leaves_{a,b}.o"
#endif

/* Opt-in optimizer C API (thin C11 CUDA driver + hardware-FMA CPU AdamClippy fast path).
 * Bit-exact IEEE-754 F32/BF16/F16 codec, hyperparameter/options/sparse/root/step
 * validation, Shampoo block sharding & layout planning, cuBLASLt GEMM cache
 * planning, graft-rate convergence, host launch/root/block/dispatch planners, and
 * portable CPU AdamClippy/RowwiseAdagrad/Shampoo kernels live in freestanding Typed
 * Alien-S (rt_cuda_shampoo_leaves.aln & rt_w10d_cuda_shampoo_cg_leaves_a.aln). */
#include <dlfcn.h>
#include <math.h>
#include <stdbool.h>
#include <stddef.h>
#include <stdlib.h>
#include <string.h>

#include "rt_device_abi.h"

typedef enum {
    RT_SHAMPOO_OK = 0, RT_SHAMPOO_INVALID = -1, RT_SHAMPOO_OOM = -2,
    RT_SHAMPOO_UNAVAILABLE = -3, RT_SHAMPOO_BACKEND = -4, RT_SHAMPOO_NO_CONVERGENCE = -5
} rt_shampoo_status_t;

typedef enum { RT_SHAMPOO_F32, RT_SHAMPOO_BF16, RT_SHAMPOO_F16 } rt_shampoo_dtype_t;
typedef enum { RT_SHAMPOO_ADAM, RT_SHAMPOO_RMSPROP } rt_shampoo_graft_t;

typedef struct {
    float lr, beta1, beta2, eps, weight_decay, grad_scale, gamma1, gamma2;
    uint64_t step;
} rt_adam_clippy_options_t;

#define RT_ADAM_CLIPPY_FLAG_NONE       0u
#define RT_ADAM_CLIPPY_FLAG_TENSORWISE (1u << 0)

typedef struct {
    rt_adam_clippy_options_t base;
    uint32_t flags;
    uint32_t reserved;
} rt_adam_clippy_v3_options_t;

typedef struct {
    float lr, beta1, beta2, eps, weight_decay;
    rt_shampoo_graft_t graft;
    unsigned root_iterations;
} rt_shampoo_options_t;

#define RT_SHAMPOO_DEFAULT_BLOCK 128u
#define RT_SHAMPOO_MAX_BLOCK 1024u
#define RT_SHAMPOO_MAX_ITERATIONS 64u
#define RT_SHAMPOO_REDUCTION_BLOCKS 1024u
#define RT_SHAMPOO_THREADS 256u

typedef struct {
    float b1, b2, c1, c2, bc1, bc2, lr, eps, decay, scale, gamma1, gamma2;
} rt_shampoo_adam_args;

typedef struct {
    size_t index, offset;
    unsigned nr, nc;
} rt_shampoo_block;

typedef struct {
    uint64_t step;
    uint32_t beta1, beta2, graft, failed;
} rt_shampoo_step_meta;

typedef struct {
    uint32_t rows, cols, count, wt, gt, lr, eps, wd;
} rt_shampoo_sparse_req;

typedef struct {
    uint32_t rows, cols, block, rank, world, maxdim;
    uint64_t pitch, count, state_bytes, scratch_bytes;
} rt_shampoo_plan;

typedef struct {
    uint32_t m, n, k, ta, tb, type, valid, pad;
} rt_shampoo_gemm_key;

typedef struct {
    uint32_t slot, hit, ct, first, second, ba, ca, bb, cb, next;
} rt_shampoo_gemm_out;

/* ABI layout & enum pins matching struct-layout definitions in rt_cuda_shampoo_leaves.aln & rt_w10d_cuda_shampoo_cg_leaves_a.aln. */
_Static_assert(sizeof(rt_shampoo_adam_args) == 48 && offsetof(rt_shampoo_adam_args, gamma2) == 44, "adam args ABI");
_Static_assert(sizeof(rt_adam_clippy_options_t) == 40 && offsetof(rt_adam_clippy_options_t, step) == 32, "adam opts ABI");
_Static_assert(sizeof(rt_adam_clippy_v3_options_t) == 48 && offsetof(rt_adam_clippy_v3_options_t, flags) == 40 &&
               offsetof(rt_adam_clippy_v3_options_t, reserved) == 44, "adam v3 opts ABI");
_Static_assert(sizeof(rt_shampoo_options_t) == 28 && offsetof(rt_shampoo_options_t, graft) == 20 &&
               offsetof(rt_shampoo_options_t, root_iterations) == 24, "shampoo opts ABI");
_Static_assert(sizeof(rt_shampoo_block) == 24 && offsetof(rt_shampoo_block, index) == 0 &&
               offsetof(rt_shampoo_block, offset) == 8 && offsetof(rt_shampoo_block, nr) == 16 &&
               offsetof(rt_shampoo_block, nc) == 20, "shampoo block ABI");
_Static_assert(sizeof(rt_shampoo_step_meta) == 24 && offsetof(rt_shampoo_step_meta, failed) == 20, "step meta ABI");
_Static_assert(sizeof(rt_shampoo_sparse_req) == 32 && offsetof(rt_shampoo_sparse_req, wd) == 28, "sparse req ABI");
_Static_assert(sizeof(rt_shampoo_plan) == 56 && offsetof(rt_shampoo_plan, pitch) == 24 &&
               offsetof(rt_shampoo_plan, scratch_bytes) == 48, "shampoo plan ABI");
_Static_assert(sizeof(rt_shampoo_gemm_key) == 32 && offsetof(rt_shampoo_gemm_key, valid) == 24, "gemm key ABI");
_Static_assert(sizeof(rt_shampoo_gemm_out) == 40 && offsetof(rt_shampoo_gemm_out, next) == 36, "gemm out ABI");
_Static_assert(RT_SHAMPOO_F32 == 0 && RT_SHAMPOO_BF16 == 1 && RT_SHAMPOO_F16 == 2 &&
               RT_SHAMPOO_ADAM == 0 && RT_SHAMPOO_RMSPROP == 1 &&
               CUDA_R_64F == 1 && CUBLAS_COMPUTE_32F == 68 && CUBLAS_COMPUTE_64F == 70 &&
               CUBLAS_OP_N == 0 && CUBLAS_OP_T == 1 && RT_SHAMPOO_REDUCTION_BLOCKS == 1024u, "Shampoo ABI");

#include "rt_cuda_shampoo_ptx.h"

typedef struct cublasLtContext *rt_shampoo_lt_handle;
typedef struct RtLtOpOpaque *rt_shampoo_lt_op;
typedef struct RtLtLayoutOpaque *rt_shampoo_lt_layout;
typedef struct RtLtAlgoOpaque rt_shampoo_lt_algo;

typedef struct {
    rt_shampoo_lt_op op;
    rt_shampoo_lt_layout a, b, c;
} rt_shampoo_gemm_entry;

typedef struct {
    void *lib; rt_shampoo_lt_handle handle; CUdeviceptr workspace;
    rt_shampoo_gemm_key keys[16]; rt_shampoo_gemm_entry cache[16]; unsigned next;
    cublasStatus_t (*create)(rt_shampoo_lt_handle *), (*destroy)(rt_shampoo_lt_handle);
    cublasStatus_t (*op_create)(rt_shampoo_lt_op *, cublasComputeType_t, cudaDataType_t);
    cublasStatus_t (*op_destroy)(rt_shampoo_lt_op);
    cublasStatus_t (*op_set)(rt_shampoo_lt_op, int, const void *, size_t);
    cublasStatus_t (*layout_create)(rt_shampoo_lt_layout *, cudaDataType_t, uint64_t, uint64_t, int64_t);
    cublasStatus_t (*layout_destroy)(rt_shampoo_lt_layout);
    cublasStatus_t (*matmul)(rt_shampoo_lt_handle, rt_shampoo_lt_op, const void *, const void *,
        rt_shampoo_lt_layout, const void *, rt_shampoo_lt_layout, const void *, const void *,
        rt_shampoo_lt_layout, void *, rt_shampoo_lt_layout, const rt_shampoo_lt_algo *, void *, size_t, CUstream);
} rt_shampoo_lt;

enum {
    RT_SH_ADAM, RT_SH_NORM, RT_SH_SPARSE, RT_SH_MATRIX, RT_SH_GRAFT, RT_SH_TILE,
    RT_SH_ADAM_TW_MAX, RT_SH_ADAM_TW_REDUCE, RT_SH_ADAM_TW_APPLY, RT_SH_NKERNELS
};
#define RT_SH_KERNEL_NAMES \
    "sh_adam", "sh_norm", "sh_sparse", "sh_matrix", "sh_graft", "sh_tile", \
    "sh_adam_tw_max", "sh_adam_tw_reduce", "sh_adam_tw_apply"

typedef struct rt_cuda_shampoo {
    void *lib; CUdevice dev; CUcontext ctx, previous; bool retained, bound;
    CUstream stream; CUmodule module; CUfunction fn[RT_SH_NKERNELS]; CUdeviceptr reduce; rt_shampoo_lt lt;
    CUresult (*cuInit)(unsigned), (*cuDriverGetVersion)(int *), (*cuDeviceGetCount)(int *);
    CUresult (*cuDeviceGet)(CUdevice *, int), (*cuDeviceGetAttribute)(int *, int, CUdevice);
    CUresult (*cuCtxGetCurrent)(CUcontext *), (*cuCtxSetCurrent)(CUcontext);
    CUresult (*cuDevicePrimaryCtxRetain)(CUcontext *, CUdevice), (*cuDevicePrimaryCtxRelease_v2)(CUdevice);
    CUresult (*cuStreamCreate)(CUstream *, unsigned), (*cuStreamDestroy_v2)(CUstream), (*cuStreamSynchronize)(CUstream);
    CUresult (*cuModuleLoadDataEx)(CUmodule *, const void *, unsigned, CUjit_option *, void **);
    CUresult (*cuModuleGetFunction)(CUfunction *, CUmodule, const char *), (*cuModuleUnload)(CUmodule);
    CUresult (*cuLaunchKernel)(CUfunction, unsigned, unsigned, unsigned, unsigned, unsigned,
                               unsigned, unsigned, CUstream, void **, void **);
    CUresult (*cuMemAlloc_v2)(CUdeviceptr *, size_t), (*cuMemFree_v2)(CUdeviceptr);
    CUresult (*cuMemsetD8Async)(CUdeviceptr, unsigned char, size_t, CUstream);
    CUresult (*cuMemcpyDtoH_v2)(void *, CUdeviceptr, size_t), (*cuMemcpyHtoD_v2)(CUdeviceptr, const void *, size_t);
} rt_cuda_shampoo_t;

typedef struct rt_cuda_shampoo_state {
    rt_cuda_shampoo_t *cu; unsigned cols; size_t count, pitch; uint64_t step;
    float beta1, beta2; rt_shampoo_graft_t graft; bool failed; rt_shampoo_block *tiles;
    void *host_state, *host_scratch; CUdeviceptr dev_state, dev_scratch;
} rt_cuda_shampoo_state_t;

extern int64_t w4a_sh_read_f32_bits(const uint8_t *buf, int64_t blen, int64_t idx, int64_t dtype);
extern int64_t w4a_sh_narrow_u16(int64_t f32_bits, int64_t dtype);
extern int64_t w4a_sh_adam_valid(int64_t dtype, const uint8_t *opts, int64_t olen, int64_t is_v3);
extern int64_t w4a_sh_sparse_valid(const uint8_t *req, int64_t rlen);
extern int64_t w4a_sh_root_valid(int64_t n, int64_t p, int64_t iters);
extern int64_t w4a_sh_check_iter(int64_t iter, int64_t limit);
extern int64_t w4a_sh_step_valid(const uint8_t *meta, int64_t mlen, const uint8_t *opts, int64_t olen);
extern int64_t w4a_sh_pitch(int64_t n);
extern int64_t w4a_sh_grid(int64_t n);
extern int64_t w4a_sh_block_layout(int64_t nr, int64_t nc, uint8_t *out, int64_t olen);
extern int64_t w4a_sh_plan_state(uint8_t *plan, int64_t plen);
extern int64_t w4a_sh_fill_blocks(uint8_t *plan, int64_t plen, uint8_t *tiles, int64_t tlen);
extern int64_t w4a_sh_gemm_cache_plan(const uint8_t *keys, int64_t klen, const uint8_t *req, int64_t rlen, uint8_t *out, int64_t olen);
extern int64_t w10d_sh_graft_rate(const uint8_t *norms, int64_t nlen, int64_t lr_bits, int64_t eps_bits, uint8_t *out, int64_t olen);
extern int64_t w10d_sh_plan_adam_v3_launch(int64_t red, int64_t cnt, int64_t fl, int64_t grid, int64_t mask);
extern int64_t w10d_sh_plan_norm_launch(int64_t grid, int64_t dt);
extern int64_t w10d_sh_plan_root_cfg(int64_t buf, int64_t red, int64_t pitch, int64_t n, int64_t p, int64_t lfp,
                                     uint8_t *ou, int64_t oul, uint8_t *of, int64_t ofl);
extern int64_t w10d_sh_plan_block_addrs(const uint8_t *blk, int64_t bl, const uint8_t *offs, int64_t ol,
                                        int64_t sb, int64_t sc, int64_t rb, int64_t pitch, uint8_t *out, int64_t outl);
extern int64_t w10d_sh_plan_step_dispatch(int64_t step, int64_t cnt, int64_t fl, int64_t gr, int64_t ver);
extern int64_t w10d_sh_cpu_adam_step(uint8_t *w, int64_t wl, uint8_t *sh, int64_t shl, const uint8_t *g, int64_t gl,
                                     uint8_t *m, int64_t ml, uint8_t *v, int64_t vl, uint8_t *vm, int64_t vml,
                                     const uint8_t *args, int64_t al, int64_t cnt_dt_tw);
extern int64_t w10d_sh_cpu_rowwise_adagrad(uint8_t *w, int64_t wl, uint8_t *acc, int64_t al, const uint8_t *ids,
                                           int64_t il, const uint8_t *g, int64_t gl, const uint8_t *req, int64_t rl);
extern int64_t w10d_sh_cpu_block(uint8_t *w, int64_t wl, const uint8_t *g, int64_t gl, uint8_t *st, int64_t stl,
                                 uint8_t *sc, int64_t scl, const uint8_t *blk, int64_t bl, const uint8_t *args,
                                 int64_t al, int64_t cols_pitch, int64_t lim);

static inline float rt_shampoo_bits_f32(uint32_t bits) { float f; memcpy(&f, &bits, sizeof(f)); return f; }
static inline uint32_t rt_shampoo_f32_bits(float f) { uint32_t bits; memcpy(&bits, &f, sizeof(bits)); return bits; }

static inline rt_shampoo_adam_args rt_shampoo_adam_constants(float lr, float b1, float b2, float eps, float wd,
        float scale, float g1, float g2, uint64_t step) {
    bool cum = (b2 == 1.0f);
    return (rt_shampoo_adam_args){b1, b2, 1.f - b1, cum ? 1.f : (1.f - b2),
        (float)(1. - pow((double)b1, (double)step)), cum ? 1.f : (float)(1. - pow((double)b2, (double)step)),
        lr, eps, lr * wd, scale, g1, g2};
}

static inline bool rt_shampoo_adam_valid(rt_shampoo_dtype_t dtype, const rt_adam_clippy_options_t *o) {
    return o && w4a_sh_adam_valid((int64_t)dtype, (const uint8_t *)o, (int64_t)sizeof(*o), 0) != 0;
}
static inline bool rt_shampoo_adam_v3_valid(rt_shampoo_dtype_t dtype, const rt_adam_clippy_v3_options_t *o) {
    return o && w4a_sh_adam_valid((int64_t)dtype, (const uint8_t *)o, (int64_t)sizeof(*o), 1) != 0;
}
static inline float rt_shampoo_read(const void *x, size_t i, rt_shampoo_dtype_t dtype) {
    size_t esz = (dtype == RT_SHAMPOO_F32) ? 4u : 2u;
    return rt_shampoo_bits_f32((uint32_t)w4a_sh_read_f32_bits((const uint8_t *)x + i * esz, (int64_t)esz, 0, (int64_t)dtype));
}
static inline uint16_t rt_shampoo_narrow(float f, rt_shampoo_dtype_t dtype) {
    return (uint16_t)w4a_sh_narrow_u16((int64_t)rt_shampoo_f32_bits(f), (int64_t)dtype);
}
static inline bool rt_shampoo_sparse_valid(uint32_t rows, uint32_t cols, uint32_t count,
        rt_shampoo_dtype_t wt, rt_shampoo_dtype_t gt, float lr, float eps, float wd) {
    rt_shampoo_sparse_req r = {rows, cols, count, (uint32_t)wt, (uint32_t)gt,
                               rt_shampoo_f32_bits(lr), rt_shampoo_f32_bits(eps), rt_shampoo_f32_bits(wd)};
    return w4a_sh_sparse_valid((const uint8_t *)&r, (int64_t)sizeof(r)) != 0;
}

#if defined(__FMA__) || defined(__aarch64__)
static inline bool rt_shampoo_span_disjoint(const void *a, size_t al, const void *b, size_t bl) {
    if (!a || !b || !al || !bl) return true;
    uintptr_t sa = (uintptr_t)a, sb = (uintptr_t)b;
    return sa <= sb ? (sb - sa) >= al : (sa - sb) >= bl;
}
static inline bool rt_shampoo_adam_disjoint(const float *w, const uint16_t *sh, const void *g, const float *m,
        const float *v, const float *vm, size_t n4, size_t n2, size_t ng) {
    const void *ptrs[6] = {w, m, v, g, vm, sh};
    const size_t lens[6] = {n4, n4, n4, ng, vm ? n4 : 0u, sh ? n2 : 0u};
    for (int i = 0; i < 6; ++i)
        for (int j = i + 1; j < 6; ++j)
            if (!rt_shampoo_span_disjoint(ptrs[i], lens[i], ptrs[j], lens[j])) return false;
    return true;
}
/* Zero ties pick b (Alien leaf/GCC scalar parent); Clang scalar picks a. NaN propagates via a+b. */
static inline float rt_shampoo_fmin_nan(float a, float b) { return (isnan(a) || isnan(b)) ? (a + b) : (a < b ? a : b); }
static inline float rt_shampoo_fmax_nan(float a, float b) { return (isnan(a) || isnan(b)) ? (a + b) : (a > b ? a : b); }
static inline double rt_shampoo_fmax_nan_f64(double a, double b) {
    return (isnan(a) || isnan(b)) ? (a + b) : (a > b ? a : b);
}
static inline double rt_shampoo_step_f64(float m, float vv, rt_shampoo_adam_args p) {
    return (double)p.lr * (((double)m / (double)p.bc1) / (sqrt((double)vv / (double)p.bc2) + (double)p.eps));
}
static inline uint16_t rt_shampoo_bf16_narrow(float f) {
    uint32_t u = rt_shampoo_f32_bits(f);
    return ((u & 0x7fffffffu) > 0x7f800000u) ? 0x7fffu : (uint16_t)((u + 0x7fffu + ((u >> 16) & 1u)) >> 16);
}
static inline float rt_shampoo_bf16_widen(uint16_t h) { return rt_shampoo_bits_f32((uint32_t)h << 16); }

/* Byte-backed gradients may be unaligned; fixed-size memcpy loads compile to plain unaligned loads. */
static inline float rt_shampoo_grad_f32(const void *restrict g, uint32_t i) {
    float x; memcpy(&x, (const uint8_t *)g + (size_t)i * 4u, sizeof(x)); return x;
}
static inline float rt_shampoo_grad_bf16(const void *restrict g, uint32_t i) {
    uint16_t x; memcpy(&x, (const uint8_t *)g + (size_t)i * 2u, sizeof(x)); return rt_shampoo_bf16_widen(x);
}

/* Hardware-FMA disjoint CPU AdamClippy V1/V3 fast path (0-ULP bit-exact with reference C). */
static inline void rt_shampoo_cpu_adam_fma(float *restrict w, uint16_t *restrict sh, const void *restrict g,
        float *restrict m, float *restrict v, float *restrict vm, uint32_t count, rt_shampoo_dtype_t dt,
        rt_shampoo_adam_args p, bool tw) {
    const bool bf16 = (dt == RT_SHAMPOO_BF16);
    if (!tw) {
        if (!bf16 && !vm && !sh) {
            for (uint32_t i = 0; i < count; ++i) {
                float wi = w[i], gi = p.scale * rt_shampoo_grad_f32(g, i);
                float mi = fmaf(p.c1, gi, p.b1 * m[i]), vi = fmaf(p.c2, gi * gi, p.b2 * v[i]);
                m[i] = mi; v[i] = vi;
                float step = p.lr * ((mi / p.bc1) / (sqrtf(vi / p.bc2) + p.eps));
                float lim = fmaf(p.gamma1, fabsf(wi), p.gamma2);
                w[i] = fmaf(-p.decay, wi, wi) - rt_shampoo_fmax_nan(-lim, rt_shampoo_fmin_nan(lim, step));
            }
            return;
        }
        for (uint32_t i = 0; i < count; ++i) {
            float wi = w[i], gi = p.scale * (bf16 ? rt_shampoo_grad_bf16(g, i) : rt_shampoo_grad_f32(g, i));
            float mi = fmaf(p.c1, gi, p.b1 * m[i]), vi = fmaf(p.c2, gi * gi, p.b2 * v[i]);
            m[i] = mi; v[i] = vi;
            float vv = vm ? (vm[i] = rt_shampoo_fmax_nan(vm[i], vi)) : vi;
            float step = p.lr * ((mi / p.bc1) / (sqrtf(vv / p.bc2) + p.eps));
            float lim = fmaf(p.gamma1, fabsf(wi), p.gamma2);
            float nw = fmaf(-p.decay, wi, wi) - rt_shampoo_fmax_nan(-lim, rt_shampoo_fmin_nan(lim, step));
            w[i] = nw;
            if (sh) sh[i] = rt_shampoo_bf16_narrow(nw);
        }
        return;
    }
    const double k1_hi = ((double)p.lr / (double)p.bc1) * 1.000001;
    const double k2_lo = (1.0 / (double)p.bc2) * 0.999999, eps_lo = (double)p.eps * 0.999999;
    const bool filt_ok = p.lr > 0.f && p.bc1 > 0.f && p.bc2 > 0.f && p.eps >= 0.f &&
                         k2_lo > 1e-200 && k2_lo < 1e70 && k1_hi > 1e-200 && k1_hi < 1e70;
    double mr = 0.0;
    for (uint32_t i = 0; i < count; ++i) {
        float wi = w[i], gi = p.scale * (bf16 ? rt_shampoo_grad_bf16(g, i) : rt_shampoo_grad_f32(g, i));
        float mi = fmaf(p.c1, gi, p.b1 * m[i]), vi = fmaf(p.c2, gi * gi, p.b2 * v[i]);
        float vv = vm ? rt_shampoo_fmax_nan(vm[i], vi) : vi;
        double lim = (double)p.gamma1 * fabs((double)wi) + (double)p.gamma2, vid = (double)vv;
        if (filt_ok && mr > 0.0 && mr < 1e70 && vid >= 0.0 && vid < 1e70) {
            double bb = mr * lim;
            if (bb > 1e-100 && bb < 1e70) {
                double d = k1_hi * fabs((double)mi) - bb * eps_lo;
                if (d < 0.0 || d * d < (bb * bb) * (vid * k2_lo)) continue;
            }
        }
        double a = fabs(rt_shampoo_step_f64(mi, vv, p));
        double rat = (lim == 0.0) ? ((a > 0.0) ? (double)INFINITY : a) : (a / lim);
        mr = rt_shampoo_fmax_nan_f64(mr, rat);
    }
    double csc = mr > 1.0 ? (1.0 / mr) : (isnan(mr) ? mr : 1.0);
    for (uint32_t i = 0; i < count; ++i) {
        float wi = w[i], gi = p.scale * (bf16 ? rt_shampoo_grad_bf16(g, i) : rt_shampoo_grad_f32(g, i));
        float mi = fmaf(p.c1, gi, p.b1 * m[i]), vi = fmaf(p.c2, gi * gi, p.b2 * v[i]);
        m[i] = mi; v[i] = vi;
        float vv = vm ? (vm[i] = rt_shampoo_fmax_nan(vm[i], vi)) : vi;
        float nw = fmaf(-p.decay, wi, wi) - (float)(rt_shampoo_step_f64(mi, vv, p) * csc);
        w[i] = nw;
        if (sh) sh[i] = rt_shampoo_bf16_narrow(nw);
    }
}
#endif

static inline rt_shampoo_status_t rt_shampoo_cpu_adam_run(float *w, uint16_t *sh, const void *g, float *m, float *v,
        float *vm, uint32_t count, rt_shampoo_dtype_t dt, const rt_adam_clippy_options_t *o, bool tw) {
    if (count && (!w || !g || !m || !v)) return RT_SHAMPOO_INVALID;
    if (!count) return RT_SHAMPOO_OK;
    rt_shampoo_adam_args p = rt_shampoo_adam_constants(o->lr, o->beta1, o->beta2, o->eps, o->weight_decay,
                                                       o->grad_scale, o->gamma1, o->gamma2, o->step);
    size_t n4 = (size_t)count * 4u, n2 = (size_t)count * 2u, ng = (dt == RT_SHAMPOO_F32) ? n4 : n2;
#if defined(__FMA__) || defined(__aarch64__)
    if (count >= 16u && rt_shampoo_adam_disjoint(w, sh, g, m, v, vm, n4, n2, ng)) {
        rt_shampoo_cpu_adam_fma(w, sh, g, m, v, vm, count, dt, p, tw);
        return RT_SHAMPOO_OK;
    }
#endif
    int64_t cdt = (int64_t)count | ((int64_t)dt << 32) | ((int64_t)(tw ? 1 : 0) << 36) |
                  ((int64_t)(sh ? 1 : 0) << 40) | ((int64_t)(vm ? 1 : 0) << 41);
    return (rt_shampoo_status_t)w10d_sh_cpu_adam_step((uint8_t *)w, (int64_t)n4, (uint8_t *)sh, sh ? (int64_t)n2 : 0,
                                                      (const uint8_t *)g, (int64_t)ng, (uint8_t *)m, (int64_t)n4,
                                                      (uint8_t *)v, (int64_t)n4, (uint8_t *)vm, vm ? (int64_t)n4 : 0,
                                                      (const uint8_t *)&p, (int64_t)sizeof(p), cdt);
}

static inline rt_shampoo_status_t rt_cpu_adam_clippy_step(float *weights, uint16_t *shadow, const void *grad, float *m,
        float *v, float *v_max, uint32_t count, rt_shampoo_dtype_t dtype, const rt_adam_clippy_options_t *o) {
    return rt_shampoo_adam_valid(dtype, o)
               ? rt_shampoo_cpu_adam_run(weights, shadow, grad, m, v, v_max, count, dtype, o, false)
               : RT_SHAMPOO_INVALID;
}

static inline rt_shampoo_status_t rt_cpu_adam_clippy_v3_step(float *weights, uint16_t *shadow, const void *grad,
        float *m, float *v, float *v_max, uint32_t count, rt_shampoo_dtype_t dtype,
        const rt_adam_clippy_v3_options_t *o) {
    return rt_shampoo_adam_v3_valid(dtype, o)
               ? rt_shampoo_cpu_adam_run(weights, shadow, grad, m, v, v_max, count, dtype, &o->base,
                                         (o->flags & RT_ADAM_CLIPPY_FLAG_TENSORWISE) != 0u)
               : RT_SHAMPOO_INVALID;
}

static inline rt_shampoo_status_t rt_cpu_rowwise_adagrad(void *weights, float *acc, const uint32_t *indices,
        const void *grad, uint32_t rows, uint32_t cols, uint32_t count, rt_shampoo_dtype_t wt, rt_shampoo_dtype_t gt,
        float lr, float eps, float weight_decay) {
    rt_shampoo_sparse_req r = {rows, cols, count, (uint32_t)wt, (uint32_t)gt,
                               rt_shampoo_f32_bits(lr), rt_shampoo_f32_bits(eps), rt_shampoo_f32_bits(weight_decay)};
    if (!w4a_sh_sparse_valid((const uint8_t *)&r, (int64_t)sizeof(r)) ||
        (count && (!weights || !acc || !indices || !grad)))
        return RT_SHAMPOO_INVALID;
    if (!count) return RT_SHAMPOO_OK;
    int64_t wl = (int64_t)((uint64_t)rows * cols * (wt == RT_SHAMPOO_F32 ? 4u : 2u));
    int64_t gl = (int64_t)((uint64_t)count * cols * (gt == RT_SHAMPOO_F32 ? 4u : 2u));
    return (rt_shampoo_status_t)w10d_sh_cpu_rowwise_adagrad((uint8_t *)weights, wl, (uint8_t *)acc,
                                                            (int64_t)((uint64_t)rows * 4u), (const uint8_t *)indices,
                                                            (int64_t)((uint64_t)count * 4u), (const uint8_t *)grad, gl,
                                                            (const uint8_t *)&r, (int64_t)sizeof(r));
}

static inline rt_shampoo_status_t rt_cpu_shampoo_inv_root_f32(float *out, const float *a,
        unsigned n, unsigned p, unsigned iterations) {
    if (!out || !a || !w4a_sh_root_valid((int64_t)n, (int64_t)p, (int64_t)iterations)) return RT_SHAMPOO_INVALID;
    size_t nn = (size_t)n * n, ssz = 7u * nn * sizeof(double);
    double *scratch = (double *)malloc(ssz);
    if (!scratch) return RT_SHAMPOO_OOM;
    int64_t cfg = (int64_t)n | ((int64_t)p << 16) | ((int64_t)iterations << 24);
    rt_shampoo_status_t rc = (rt_shampoo_status_t)w10d_sh_cpu_block((uint8_t *)out, (int64_t)(nn * 4u),
        (const uint8_t *)a, (int64_t)(nn * 4u), NULL, 0, (uint8_t *)scratch, (int64_t)ssz, NULL, 0, NULL, 0, cfg, 256);
    free(scratch);
    return rc;
}

#define RT_SH_LT_WORKSPACE (4u * 1024u * 1024u)
enum { RT_SH_LT_TRANSA = 3, RT_SH_LT_TRANSB = 4 };

static inline void rt_shampoo_gemm_clear(rt_shampoo_lt *lt, unsigned slot) {
    rt_shampoo_gemm_entry *e = &lt->cache[slot];
    if (e->a) lt->layout_destroy(e->a);
    if (e->b) lt->layout_destroy(e->b);
    if (e->c) lt->layout_destroy(e->c);
    if (e->op) lt->op_destroy(e->op);
    *e = (rt_shampoo_gemm_entry){0}; lt->keys[slot] = (rt_shampoo_gemm_key){0};
}
static inline void rt_shampoo_lt_close(rt_cuda_shampoo_t *cu) {
    rt_shampoo_lt *lt = &cu->lt;
    for (unsigned i = 0; i < 16u; ++i) rt_shampoo_gemm_clear(lt, i);
    if (lt->handle) lt->destroy(lt->handle);
    if (lt->workspace) cu->cuMemFree_v2(lt->workspace);
    if (lt->lib) dlclose(lt->lib);
    *lt = (rt_shampoo_lt){0};
}
static inline void rt_cuda_shampoo_close(rt_cuda_shampoo_t *cu) {
    if (!cu) return;
    if (cu->stream) cu->cuStreamSynchronize(cu->stream);
    rt_shampoo_lt_close(cu);
    if (cu->reduce) cu->cuMemFree_v2(cu->reduce);
    if (cu->module) cu->cuModuleUnload(cu->module);
    if (cu->stream) cu->cuStreamDestroy_v2(cu->stream);
    if (cu->bound) cu->cuCtxSetCurrent(cu->previous);
    if (cu->retained) cu->cuDevicePrimaryCtxRelease_v2(cu->dev);
    if (cu->lib) dlclose(cu->lib);
    free(cu);
}
static inline bool rt_shampoo_load_symbol(void *lib, const char *name, void *dst, size_t bytes) {
    void *symbol = dlsym(lib, name);
    if (!symbol || bytes != sizeof(symbol)) return false;
    memcpy(dst, &symbol, bytes); return true;
}
typedef struct { const char *name; size_t off; } rt_shampoo_sym_t;
static inline bool rt_shampoo_load_syms(void *lib, void *base, const rt_shampoo_sym_t *syms, size_t n) {
    for (size_t i = 0; i < n; ++i)
        if (!rt_shampoo_load_symbol(lib, syms[i].name, (char *)base + syms[i].off, sizeof(void *))) return false;
    return true;
}

static inline rt_shampoo_status_t rt_cuda_shampoo_open(rt_cuda_shampoo_t **out, int ordinal) {
    if (!out || ordinal < 0) return RT_SHAMPOO_INVALID;
    *out = NULL;
    rt_cuda_shampoo_t *cu = (rt_cuda_shampoo_t *)calloc(1, sizeof(*cu));
    if (!cu) return RT_SHAMPOO_OOM;
    rt_shampoo_status_t rc = RT_SHAMPOO_UNAVAILABLE;
    if (!(cu->lib = dlopen("libcuda.so.1", RTLD_LOCAL | RTLD_NOW))) goto fail;
    rc = RT_SHAMPOO_BACKEND;
#define RT_SH_S(f) {#f, offsetof(rt_cuda_shampoo_t, f)}
    static const rt_shampoo_sym_t csyms[] = {
        RT_SH_S(cuInit), RT_SH_S(cuDriverGetVersion), RT_SH_S(cuDeviceGetCount), RT_SH_S(cuDeviceGet),
        RT_SH_S(cuDeviceGetAttribute), RT_SH_S(cuCtxGetCurrent), RT_SH_S(cuCtxSetCurrent),
        RT_SH_S(cuDevicePrimaryCtxRetain), RT_SH_S(cuDevicePrimaryCtxRelease_v2), RT_SH_S(cuStreamCreate),
        RT_SH_S(cuStreamDestroy_v2), RT_SH_S(cuStreamSynchronize), RT_SH_S(cuModuleLoadDataEx),
        RT_SH_S(cuModuleGetFunction), RT_SH_S(cuModuleUnload), RT_SH_S(cuLaunchKernel), RT_SH_S(cuMemAlloc_v2),
        RT_SH_S(cuMemFree_v2), RT_SH_S(cuMemsetD8Async), RT_SH_S(cuMemcpyDtoH_v2), RT_SH_S(cuMemcpyHtoD_v2)};
#undef RT_SH_S
    if (!rt_shampoo_load_syms(cu->lib, cu, csyms, sizeof(csyms) / sizeof(csyms[0]))) goto fail;
    int devices = 0, major = 0; CUresult res = cu->cuInit(0);
    if (res == 100) { rc = RT_SHAMPOO_UNAVAILABLE; goto fail; }
    if (res != CUDA_SUCCESS || cu->cuDeviceGetCount(&devices) != CUDA_SUCCESS) goto fail;
    if (ordinal >= devices) { rc = RT_SHAMPOO_UNAVAILABLE; goto fail; }
    if (cu->cuDeviceGet(&cu->dev, ordinal) != CUDA_SUCCESS ||
        cu->cuDeviceGetAttribute(&major, CU_DEVICE_ATTRIBUTE_COMPUTE_CAPABILITY_MAJOR, cu->dev) != CUDA_SUCCESS) goto fail;
    if (major < 8) { rc = RT_SHAMPOO_UNAVAILABLE; goto fail; }
    if (cu->cuCtxGetCurrent(&cu->previous) != CUDA_SUCCESS || cu->cuDevicePrimaryCtxRetain(&cu->ctx, cu->dev) != CUDA_SUCCESS) goto fail;
    cu->retained = true;
    if (cu->cuCtxSetCurrent(cu->ctx) != CUDA_SUCCESS) goto fail;
    cu->bound = true;
    if (cu->cuStreamCreate(&cu->stream, 1) != CUDA_SUCCESS ||
        cu->cuModuleLoadDataEx(&cu->module, rt_shampoo_ptx, 0, NULL, NULL) != CUDA_SUCCESS) goto fail;
    static const char *const names[RT_SH_NKERNELS] = {RT_SH_KERNEL_NAMES};
    for (unsigned i = 0; i < RT_SH_NKERNELS; ++i)
        if (cu->cuModuleGetFunction(&cu->fn[i], cu->module, names[i]) != CUDA_SUCCESS) goto fail;
    if (cu->cuMemAlloc_v2(&cu->reduce, (RT_SHAMPOO_REDUCTION_BLOCKS + 2u) * sizeof(double)) != CUDA_SUCCESS) goto fail;
    *out = cu; return RT_SHAMPOO_OK;
fail:
    rt_cuda_shampoo_close(cu); return rc;
}

static inline rt_shampoo_status_t rt_cuda_shampoo_sync(rt_cuda_shampoo_t *cu) {
    if (!cu) return RT_SHAMPOO_INVALID;
    return cu->cuStreamSynchronize(cu->stream) == CUDA_SUCCESS ? RT_SHAMPOO_OK : RT_SHAMPOO_BACKEND;
}

static inline rt_shampoo_status_t rt_shampoo_lt_open(rt_cuda_shampoo_t *cu) {
    rt_shampoo_lt *lt = &cu->lt;
    if (lt->handle) return RT_SHAMPOO_OK;
    static const char *const libs[] = { "libcublasLt.so.13", "libcublasLt.so.12", "libcublasLt.so.11", "libcublasLt.so" };
    static const rt_shampoo_sym_t lsyms[] = {
        {"cublasLtCreate", offsetof(rt_shampoo_lt, create)}, {"cublasLtDestroy", offsetof(rt_shampoo_lt, destroy)},
        {"cublasLtMatmulDescCreate", offsetof(rt_shampoo_lt, op_create)},
        {"cublasLtMatmulDescDestroy", offsetof(rt_shampoo_lt, op_destroy)},
        {"cublasLtMatmulDescSetAttribute", offsetof(rt_shampoo_lt, op_set)},
        {"cublasLtMatrixLayoutCreate", offsetof(rt_shampoo_lt, layout_create)},
        {"cublasLtMatrixLayoutDestroy", offsetof(rt_shampoo_lt, layout_destroy)},
        {"cublasLtMatmul", offsetof(rt_shampoo_lt, matmul)}};
    int version = 0;
    if (cu->cuDriverGetVersion(&version) != CUDA_SUCCESS) return RT_SHAMPOO_BACKEND;
    for (unsigned i = (unsigned)w10d_sh_plan_step_dispatch(0, 0, 32, 0, (int64_t)(uint32_t)version); i < 4u; ++i) {
        if (!(lt->lib = dlopen(libs[i], RTLD_LOCAL | RTLD_NOW))) continue;
        if (rt_shampoo_load_syms(lt->lib, lt, lsyms, 8u) && lt->create(&lt->handle) == CUBLAS_STATUS_SUCCESS) {
            if (cu->cuMemAlloc_v2(&lt->workspace, RT_SH_LT_WORKSPACE) == CUDA_SUCCESS) return RT_SHAMPOO_OK;
            rt_shampoo_lt_close(cu);
            return RT_SHAMPOO_OOM;
        }
        rt_shampoo_lt_close(cu);
    }
    return RT_SHAMPOO_UNAVAILABLE;
}

static inline rt_shampoo_gemm_entry *rt_shampoo_gemm_plan(rt_shampoo_lt *lt, cudaDataType_t type,
        int m, int n, int k, int ta, int tb) {
    rt_shampoo_gemm_key req = {(uint32_t)m, (uint32_t)n, (uint32_t)k, (uint32_t)ta, (uint32_t)tb, (uint32_t)type,
                               (uint32_t)lt->next, 0u};
    rt_shampoo_gemm_out po = {0};
    int64_t rc = w4a_sh_gemm_cache_plan((const uint8_t *)lt->keys, (int64_t)sizeof(lt->keys),
                                        (const uint8_t *)&req, (int64_t)sizeof(req), (uint8_t *)&po, (int64_t)sizeof(po));
    if (rc < 0) return NULL;
    if (rc > 0) return &lt->cache[po.slot];
    lt->next = po.next;
    rt_shampoo_gemm_clear(lt, po.slot);
    rt_shampoo_gemm_entry *e = &lt->cache[po.slot];
    cublasOperation_t first = (cublasOperation_t)po.first, second = (cublasOperation_t)po.second;
    if (lt->op_create(&e->op, (cublasComputeType_t)po.ct, type) != CUBLAS_STATUS_SUCCESS ||
        lt->op_set(e->op, RT_SH_LT_TRANSA, &first, sizeof(first)) != CUBLAS_STATUS_SUCCESS ||
        lt->op_set(e->op, RT_SH_LT_TRANSB, &second, sizeof(second)) != CUBLAS_STATUS_SUCCESS ||
        lt->layout_create(&e->a, type, po.ba, po.ca, po.ba) != CUBLAS_STATUS_SUCCESS ||
        lt->layout_create(&e->b, type, po.bb, po.cb, po.bb) != CUBLAS_STATUS_SUCCESS ||
        lt->layout_create(&e->c, type, (uint64_t)n, (uint64_t)m, (int64_t)n) != CUBLAS_STATUS_SUCCESS) {
        rt_shampoo_gemm_clear(lt, po.slot); return NULL;
    }
    req.valid = 1u; lt->keys[po.slot] = req;
    return e;
}

static inline rt_shampoo_status_t rt_shampoo_gpu_gemm(rt_cuda_shampoo_t *cu, cudaDataType_t type,
        unsigned m, unsigned n, unsigned k, int ta, int tb, CUdeviceptr a, CUdeviceptr b, CUdeviceptr c,
        double alpha, double beta) {
    rt_shampoo_lt *lt = &cu->lt;
    rt_shampoo_gemm_entry *e = rt_shampoo_gemm_plan(lt, type, (int)m, (int)n, (int)k, ta, tb);
    if (!e) return RT_SHAMPOO_BACKEND;
    float af = (float)alpha, bf = (float)beta;
    void *pc = (void *)(uintptr_t)c;
    return lt->matmul(lt->handle, e->op, type == CUDA_R_64F ? (const void *)&alpha : &af, (void *)(uintptr_t)b, e->a,
                      (void *)(uintptr_t)a, e->b, type == CUDA_R_64F ? (const void *)&beta : &bf, pc, e->c, pc, e->c,
                      NULL, (void *)(uintptr_t)lt->workspace, RT_SH_LT_WORKSPACE, cu->stream) == CUBLAS_STATUS_SUCCESS
               ? RT_SHAMPOO_OK : RT_SHAMPOO_BACKEND;
}

static inline rt_shampoo_status_t rt_shampoo_launch(rt_cuda_shampoo_t *cu, unsigned fn, uint32_t grid, void **args) {
    return cu->cuLaunchKernel(cu->fn[fn], grid, 1, 1, RT_SHAMPOO_THREADS, 1, 1, 0, cu->stream, args, NULL) ==
           CUDA_SUCCESS ? RT_SHAMPOO_OK : RT_SHAMPOO_BACKEND;
}

static inline rt_shampoo_status_t rt_cuda_adam_clippy_step(rt_cuda_shampoo_t *cu, CUdeviceptr weights,
        CUdeviceptr shadow, CUdeviceptr grad, CUdeviceptr m, CUdeviceptr v, CUdeviceptr v_max,
        uint32_t count, rt_shampoo_dtype_t dtype, const rt_adam_clippy_options_t *o) {
    if (!cu || !rt_shampoo_adam_valid(dtype, o) || (count && (!weights || !grad || !m || !v))) return RT_SHAMPOO_INVALID;
    if (!count) return RT_SHAMPOO_OK;
    rt_shampoo_adam_args p = rt_shampoo_adam_constants(o->lr, o->beta1, o->beta2, o->eps, o->weight_decay,
                                                       o->grad_scale, o->gamma1, o->gamma2, o->step);
    uint32_t dt = dtype;
    void *args[] = {&weights, &shadow, &grad, &m, &v, &v_max, &count, &dt, &p};
    return rt_shampoo_launch(cu, RT_SH_ADAM, (uint32_t)w4a_sh_grid((int64_t)count), args);
}

static inline rt_shampoo_status_t rt_cuda_adam_clippy_v3_step(rt_cuda_shampoo_t *cu, CUdeviceptr weights,
        CUdeviceptr shadow, CUdeviceptr grad, CUdeviceptr m, CUdeviceptr v, CUdeviceptr v_max,
        uint32_t count, rt_shampoo_dtype_t dtype, const rt_adam_clippy_v3_options_t *o) {
    uint32_t agrid = (uint32_t)w4a_sh_grid((int64_t)count);
    int64_t mask = (cu ? 1 : 0) | (rt_shampoo_adam_v3_valid(dtype, o) ? 2 : 0) | ((weights && grad && m && v) ? 4 : 0);
    int64_t pl = w10d_sh_plan_adam_v3_launch(cu ? (int64_t)cu->reduce : 0, (int64_t)count, o ? (int64_t)o->flags : 0, (int64_t)agrid, mask);
    if (pl < 0) return RT_SHAMPOO_INVALID;
    if (pl <= 1)
        return pl == 0 ? RT_SHAMPOO_OK
                       : rt_cuda_adam_clippy_step(cu, weights, shadow, grad, m, v, v_max, count, dtype, &o->base);
    const rt_adam_clippy_options_t *b = &o->base;
    rt_shampoo_adam_args p = rt_shampoo_adam_constants(b->lr, b->beta1, b->beta2, b->eps, b->weight_decay,
                                                       b->grad_scale, b->gamma1, b->gamma2, b->step);
    uint32_t dt = dtype, grid = (uint32_t)((pl >> 4) & 0xffff);
    CUdeviceptr partial_out = cu->reduce, max_ratio_ptr = cu->reduce + (CUdeviceptr)(pl >> 20);
    void *max_args[] = {&weights, &grad, &m, &v, &v_max, &partial_out, &count, &dt, &p};
    void *red_args[] = {&partial_out, &max_ratio_ptr, &grid};
    void *apply_args[] = {&weights, &shadow, &grad, &m, &v, &v_max, &max_ratio_ptr, &count, &dt, &p};
    rt_shampoo_status_t rc = rt_shampoo_launch(cu, RT_SH_ADAM_TW_MAX, grid, max_args);
    if (rc == RT_SHAMPOO_OK && (pl & 15) == 3) rc = rt_shampoo_launch(cu, RT_SH_ADAM_TW_REDUCE, 1u, red_args);
    return rc == RT_SHAMPOO_OK ? rt_shampoo_launch(cu, RT_SH_ADAM_TW_APPLY, agrid, apply_args) : rc;
}

static inline rt_shampoo_status_t rt_shampoo_gpu_norm(rt_cuda_shampoo_t *cu, CUdeviceptr out,
        CUdeviceptr data, uint32_t count, uint32_t dt, uint32_t diag) {
    int64_t g = w10d_sh_plan_norm_launch(w4a_sh_grid((int64_t)count), (int64_t)dt);
    if (g < 0) return RT_SHAMPOO_INVALID;
    uint32_t sum = 0u, grid = (uint32_t)g;
    CUdeviceptr dst1 = grid > 1u ? cu->reduce : out;
    void *args[] = {&data, &dst1, &count, &dt, &diag, &sum};
    rt_shampoo_status_t rc = rt_shampoo_launch(cu, RT_SH_NORM, grid, args);
    if (rc != RT_SHAMPOO_OK || grid <= 1u) return rc;
    dt = 3u; diag = 0u; sum = 1u;
    void *final[] = {&cu->reduce, &out, &grid, &dt, &diag, &sum};
    return rt_shampoo_launch(cu, RT_SH_NORM, 1u, final);
}

static inline rt_shampoo_status_t rt_cuda_grad_norm_sq(rt_cuda_shampoo_t *cu, CUdeviceptr out,
        CUdeviceptr grad, uint32_t count, rt_shampoo_dtype_t dtype) {
    return (!cu || !out || (count && !grad) || (unsigned)dtype > RT_SHAMPOO_F16)
               ? RT_SHAMPOO_INVALID : rt_shampoo_gpu_norm(cu, out, grad, count, dtype, 0);
}

static inline rt_shampoo_status_t rt_cuda_rowwise_adagrad_sparse(rt_cuda_shampoo_t *cu, CUdeviceptr weights,
        CUdeviceptr acc, CUdeviceptr indices, CUdeviceptr grad, uint32_t rows, uint32_t cols,
        uint32_t count, rt_shampoo_dtype_t wt, rt_shampoo_dtype_t gt, float lr, float eps, float weight_decay) {
    if (!cu || !rt_shampoo_sparse_valid(rows, cols, count, wt, gt, lr, eps, weight_decay) ||
        (count && (!weights || !acc || !indices || !grad))) return RT_SHAMPOO_INVALID;
    if (!count) return RT_SHAMPOO_OK;
    uint32_t wtype = wt, gtype = gt;
    void *args[] = {&weights, &acc, &indices, &grad, &rows, &cols, &wtype, &gtype, &lr, &eps, &weight_decay};
    return rt_shampoo_launch(cu, RT_SH_SPARSE, count, args);
}

static inline rt_shampoo_status_t rt_shampoo_matrix(rt_cuda_shampoo_t *cu, CUdeviceptr a, CUdeviceptr b,
        uint32_t n, uint32_t mode, double scale, double diag) {
    void *args[] = {&a, &b, &n, &mode, &scale, &diag};
    return rt_shampoo_launch(cu, RT_SH_MATRIX, (uint32_t)w4a_sh_grid((int64_t)(n * n)), args);
}

static inline rt_shampoo_status_t rt_shampoo_read_sums(rt_cuda_shampoo_t *cu, CUdeviceptr from,
        double *sums, unsigned count) {
    return (rt_cuda_shampoo_sync(cu) == RT_SHAMPOO_OK &&
            cu->cuMemcpyDtoH_v2(sums, from, count * sizeof(*sums)) == CUDA_SUCCESS) ? RT_SHAMPOO_OK : RT_SHAMPOO_BACKEND;
}

#define RT_SH_TRY(expr) do { rt_shampoo_status_t sh_rc_ = (expr); if (sh_rc_ != RT_SHAMPOO_OK) return sh_rc_; } while (0)

static inline rt_shampoo_status_t rt_shampoo_gpu_root(rt_cuda_shampoo_t *cu, CUdeviceptr out,
        CUdeviceptr a, unsigned n, unsigned p, unsigned limit, float eps, bool fp64, CUdeviceptr buf, size_t pitch) {
    uint64_t rp[10] = {0}; double rc3[3] = {0}, norm = 0;
    if (!w4a_sh_root_valid((int64_t)n, (int64_t)p, (int64_t)limit) ||
        pitch < (size_t)w4a_sh_pitch((int64_t)((size_t)n * n)) ||
        w10d_sh_plan_root_cfg((int64_t)buf, (int64_t)cu->reduce, (int64_t)pitch, (int64_t)n, (int64_t)p,
                              (int64_t)limit | ((int64_t)(fp64 ? 1 : 0) << 32),
                              (uint8_t *)rp, 80, (uint8_t *)rc3, 24) != 0)
        return RT_SHAMPOO_INVALID;
    CUdeviceptr m = rp[0], x = rp[1], y = rp[3], j = rp[6], old;
    uint32_t eff_lim = (uint32_t)rp[8], nn = (uint32_t)rp[9];
    RT_SH_TRY(rt_shampoo_matrix(cu, a, m, n, (uint32_t)(rp[8] >> 32), 0, eps));
    RT_SH_TRY(rt_shampoo_gpu_norm(cu, rp[7], m, nn, 3, 0));
    RT_SH_TRY(rt_shampoo_read_sums(cu, rp[7], &norm, 1));
    norm = sqrt(norm);
    if (!(norm > 0) || !isfinite(norm)) return RT_SHAMPOO_NO_CONVERGENCE;
    RT_SH_TRY(rt_shampoo_matrix(cu, m, y, n, 1, 0.5 / norm, 0));
    old = m; m = y; y = old;
    RT_SH_TRY(rt_shampoo_matrix(cu, 0, x, n, 3, 0, 0));
    for (unsigned iter = 1; iter <= eff_lim; ++iter) {
        CUdeviceptr s = (p == 4) ? rp[4] : rp[2];
        CUdeviceptr g[4][3] = {{x, rp[2], y}, {rp[2], rp[2], rp[4]}, {s, m, rp[5]}, {rp[5], s, j}};
        RT_SH_TRY(rt_shampoo_matrix(cu, m, rp[2], n, 1, rc3[0], rc3[1]));
        for (int gi = 0; gi < 4; ++gi)
            if (gi != 1 || p == 4)
                RT_SH_TRY(rt_shampoo_gpu_gemm(cu, CUDA_R_64F, n, n, n, 0, 0, g[gi][0], g[gi][1], g[gi][2], 1, 0));
        old = x; x = y; y = old; old = m; m = j; j = old;
        if (!w4a_sh_check_iter((int64_t)iter, (int64_t)eff_lim)) continue;
        double residual;
        RT_SH_TRY(rt_shampoo_gpu_norm(cu, rp[7], m, nn, 3, (uint32_t)(rp[9] >> 32)));
        RT_SH_TRY(rt_shampoo_read_sums(cu, rp[7], &residual, 1));
        if (!isfinite(residual)) break;
        if (residual <= rc3[2]) return rt_shampoo_matrix(cu, x, out, n, 2, 0.5 * pow(norm, -1. / p), 0);
    }
    return RT_SHAMPOO_NO_CONVERGENCE;
}

static inline rt_shampoo_status_t rt_cuda_coupled_newton_schulz_inv_root(rt_cuda_shampoo_t *cu,
        CUdeviceptr out, CUdeviceptr a, unsigned n, unsigned p, unsigned iterations) {
    if (!cu || !out || !a || !w4a_sh_root_valid((int64_t)n, (int64_t)p, (int64_t)iterations)) return RT_SHAMPOO_INVALID;
    RT_SH_TRY(rt_shampoo_lt_open(cu));
    size_t pitch = (size_t)w4a_sh_pitch((int64_t)((size_t)n * n));
    CUdeviceptr buf = 0;
    if (cu->cuMemAlloc_v2(&buf, 7 * pitch * sizeof(double)) != CUDA_SUCCESS) return RT_SHAMPOO_OOM;
    rt_shampoo_status_t rc = rt_shampoo_gpu_root(cu, out, a, n, p, iterations, 0, false, buf, pitch);
    rt_shampoo_status_t sync = rt_cuda_shampoo_sync(cu);
    CUresult released = cu->cuMemFree_v2(buf);
    return rc != RT_SHAMPOO_OK ? rc : released != CUDA_SUCCESS ? RT_SHAMPOO_BACKEND : sync;
}

static inline void rt_shampoo_state_destroy(rt_cuda_shampoo_state_t *s) {
    if (!s) return;
    if (s->cu && (s->dev_state || s->dev_scratch)) {
        rt_cuda_shampoo_sync(s->cu);
        if (s->dev_state) s->cu->cuMemFree_v2(s->dev_state);
        if (s->dev_scratch) s->cu->cuMemFree_v2(s->dev_scratch);
    }
    free(s->host_scratch); free(s->host_state); free(s->tiles); free(s);
}

static inline void rt_shampoo_block_layout(unsigned nr, unsigned nc, size_t offsets[4]) {
    (void)w4a_sh_block_layout((int64_t)nr, (int64_t)nc, (uint8_t *)offsets, (int64_t)(4u * sizeof(size_t)));
}

static inline rt_shampoo_status_t rt_shampoo_state_init(rt_cuda_shampoo_state_t **out,
        rt_cuda_shampoo_t *cu, unsigned rows, unsigned cols, unsigned block, unsigned rank, unsigned world) {
    if (!out) return RT_SHAMPOO_INVALID;
    *out = NULL;
    rt_shampoo_plan pl = { rows, cols, block, rank, world, 0, 0, 0, 0, 0 };
    rt_shampoo_status_t rc = (rt_shampoo_status_t)w4a_sh_plan_state((uint8_t *)&pl, (int64_t)sizeof(pl));
    if (rc != RT_SHAMPOO_OK) return rc;
    rt_cuda_shampoo_state_t *s = (rt_cuda_shampoo_state_t *)calloc(1, sizeof(*s));
    if (!s) return RT_SHAMPOO_OOM;
    s->cu = cu; s->cols = cols; s->pitch = (size_t)pl.pitch; s->count = (size_t)pl.count;
    if (s->count) {
        s->tiles = (rt_shampoo_block *)malloc(s->count * sizeof(*s->tiles));
        rc = !s->tiles ? RT_SHAMPOO_OOM
                       : (rt_shampoo_status_t)w4a_sh_fill_blocks((uint8_t *)&pl, (int64_t)sizeof(pl),
                             (uint8_t *)s->tiles, (int64_t)(s->count * sizeof(*s->tiles)));
    }
    if (rc == RT_SHAMPOO_OK && pl.state_bytes) {
        size_t bytes = (size_t)pl.state_bytes, scratch = (size_t)pl.scratch_bytes;
        if (cu) {
            if (cu->cuMemAlloc_v2(&s->dev_state, bytes) != CUDA_SUCCESS ||
                cu->cuMemAlloc_v2(&s->dev_scratch, scratch) != CUDA_SUCCESS) rc = RT_SHAMPOO_OOM;
            else if (cu->cuMemsetD8Async(s->dev_state, 0, bytes, cu->stream) != CUDA_SUCCESS) rc = RT_SHAMPOO_BACKEND;
        } else {
            s->host_state = calloc(1, bytes); s->host_scratch = malloc(scratch);
            if (!s->host_state || !s->host_scratch) rc = RT_SHAMPOO_OOM;
        }
    }
    if (rc != RT_SHAMPOO_OK) rt_shampoo_state_destroy(s);
    else *out = s;
    return rc;
}

static inline bool rt_shampoo_step_valid(const rt_cuda_shampoo_state_t *s, const rt_shampoo_options_t *o) {
    if (!s || !o) return false;
    rt_shampoo_step_meta m = { s->step, rt_shampoo_f32_bits(s->beta1), rt_shampoo_f32_bits(s->beta2),
                               (uint32_t)s->graft, s->failed ? 1u : 0u };
    return w4a_sh_step_valid((const uint8_t *)&m, (int64_t)sizeof(m), (const uint8_t *)o, (int64_t)sizeof(*o)) != 0;
}

static inline rt_shampoo_status_t rt_shampoo_cpu_block(rt_cuda_shampoo_state_t *s, const rt_shampoo_block *b,
        float *weight, const float *grad, const rt_shampoo_adam_args *p, unsigned limit) {
    size_t offs[4];
    rt_shampoo_block_layout(b->nr, b->nc, offs);
    int64_t span = (int64_t)((((uint64_t)(b->nr - 1u) * s->cols) + b->nc) * 4u);
    return (rt_shampoo_status_t)w10d_sh_cpu_block((uint8_t *)(weight + b->index), span,
        (const uint8_t *)(grad + b->index), span, (uint8_t *)s->host_state + b->offset, (int64_t)offs[3],
        (uint8_t *)s->host_scratch, (int64_t)(s->pitch * 88u), (const uint8_t *)b, 24, (const uint8_t *)p, 48,
        (int64_t)s->cols | ((int64_t)s->pitch << 32), (int64_t)limit);
}

static inline rt_shampoo_status_t rt_shampoo_tile(rt_cuda_shampoo_t *cu, CUdeviceptr matrix,
        CUdeviceptr tile, uint32_t nr, uint32_t nc, uint32_t stride, uint32_t mode, float rate, float decay) {
    void *args[] = {&matrix, &tile, &nr, &nc, &stride, &mode, &rate, &decay};
    return rt_shampoo_launch(cu, RT_SH_TILE, (uint32_t)w4a_sh_grid((int64_t)(nr * nc)), args);
}

static inline rt_shampoo_status_t rt_shampoo_gpu_block(rt_cuda_shampoo_state_t *s, const rt_shampoo_block *b,
        CUdeviceptr weight, CUdeviceptr grad, rt_shampoo_adam_args p, unsigned limit) {
    rt_cuda_shampoo_t *cu = s->cu; size_t offs[4]; uint64_t ba[16] = {0};
    rt_shampoo_block_layout(b->nr, b->nc, offs);
    RT_SH_TRY((rt_shampoo_status_t)w10d_sh_plan_block_addrs((const uint8_t *)b, 24, (const uint8_t *)offs, 32,
        (int64_t)s->dev_state, (int64_t)s->dev_scratch, (int64_t)cu->reduce, (int64_t)s->pitch, (uint8_t *)ba, 128));
    uint32_t nr = b->nr, nc = b->nc, count = (uint32_t)ba[15];
    RT_SH_TRY(rt_shampoo_tile(cu, grad + ba[13], ba[4], nr, nc, s->cols, 0, 0, 0));
    RT_SH_TRY(rt_shampoo_tile(cu, ba[4], ba[10], nr, nc, nc, 2, 0, 0));
    struct { cudaDataType_t dt; unsigned m, n, k; int ta, tb; CUdeviceptr a, b, c; double al, be; } gm[4] = {
        {CUDA_R_64F, nr, nr, nc, 0, 1, ba[10], ba[10], ba[0], p.c2, p.b2},
        {CUDA_R_64F, nc, nc, nr, 1, 0, ba[10], ba[10], ba[1], p.c2, p.b2},
        {CUDA_R_32F, nr, nc, nr, 0, 0, ba[5], ba[4], ba[7], 1, 0},
        {CUDA_R_32F, nr, nc, nc, 0, 0, ba[7], ba[6], ba[8], 1, 0}};
    for (int i = 0; i < 2; ++i)
        RT_SH_TRY(rt_shampoo_gpu_gemm(cu, gm[i].dt, gm[i].m, gm[i].n, gm[i].k, gm[i].ta, gm[i].tb,
                                      gm[i].a, gm[i].b, gm[i].c, gm[i].al, gm[i].be));
    RT_SH_TRY(rt_shampoo_gpu_root(cu, ba[5], ba[0], nr, 4, limit, p.eps, true, ba[11], s->pitch));
    RT_SH_TRY(rt_shampoo_gpu_root(cu, ba[6], ba[1], nc, 4, limit, p.eps, true, ba[11], s->pitch));
    for (int i = 2; i < 4; ++i)
        RT_SH_TRY(rt_shampoo_gpu_gemm(cu, gm[i].dt, gm[i].m, gm[i].n, gm[i].k, gm[i].ta, gm[i].tb,
                                      gm[i].a, gm[i].b, gm[i].c, gm[i].al, gm[i].be));
    void *args[] = {&ba[4], &ba[2], &ba[3], &ba[9], &count, &p};
    RT_SH_TRY(rt_shampoo_launch(cu, RT_SH_GRAFT, (uint32_t)w4a_sh_grid((int64_t)count), args));
    RT_SH_TRY(rt_shampoo_gpu_norm(cu, ba[12], ba[9], count, RT_SHAMPOO_F32, 0));
    RT_SH_TRY(rt_shampoo_gpu_norm(cu, ba[12] + sizeof(double), ba[8], count, RT_SHAMPOO_F32, 0));
    double norms[2]; float rate;
    RT_SH_TRY(rt_shampoo_read_sums(cu, ba[12], norms, 2));
    RT_SH_TRY((rt_shampoo_status_t)w10d_sh_graft_rate((const uint8_t *)norms, 16,
        (int64_t)rt_shampoo_f32_bits(p.lr), (int64_t)rt_shampoo_f32_bits(p.eps), (uint8_t *)&rate, 4));
    return rt_shampoo_tile(cu, weight + ba[13], ba[8], nr, nc, s->cols, 1, rate, -p.decay);
}

static inline rt_shampoo_status_t rt_shampoo_step_run(rt_cuda_shampoo_state_t *s, bool is_gpu,
        float *fw, const float *fg, CUdeviceptr dw, CUdeviceptr dg, const rt_shampoo_options_t *o) {
    int64_t fl = (is_gpu ? 1 : 0) | ((s && s->cu) ? 2 : 0) | (rt_shampoo_step_valid(s, o) ? 4 : 0) |
                 ((is_gpu ? dw != 0 : fw != NULL) ? 8 : 0) | ((is_gpu ? dg != 0 : fg != NULL) ? 16 : 0);
    int64_t dp = w10d_sh_plan_step_dispatch(s ? (int64_t)s->step : 0, s ? (int64_t)s->count : 0, fl,
                                            o ? (int64_t)o->graft : -1, 0);
    if (dp < 0) return RT_SHAMPOO_INVALID;
    if ((dp & 1) != 0) RT_SH_TRY(rt_shampoo_lt_open(s->cu));
    rt_shampoo_adam_args p = rt_shampoo_adam_constants(o->lr, (dp & 2) ? 0.f : o->beta1, o->beta2,
                                                       o->eps, o->weight_decay, 1, 0, 0, s->step + 1);
    if ((dp & 2) != 0) p.bc2 = 1.f;
    rt_shampoo_status_t rc = RT_SHAMPOO_OK;
    for (size_t i = 0; i < s->count && rc == RT_SHAMPOO_OK; ++i)
        rc = is_gpu ? rt_shampoo_gpu_block(s, &s->tiles[i], dw, dg, p, o->root_iterations)
                    : rt_shampoo_cpu_block(s, &s->tiles[i], fw, fg, &p, o->root_iterations);
    if (is_gpu && s->count && rt_cuda_shampoo_sync(s->cu) != RT_SHAMPOO_OK) rc = RT_SHAMPOO_BACKEND;
    if (rc == RT_SHAMPOO_OK) { ++s->step; s->beta1 = o->beta1; s->beta2 = o->beta2; s->graft = o->graft; }
    else s->failed = true;
    return rc;
}
static inline rt_shampoo_status_t rt_cpu_shampoo_step(rt_cuda_shampoo_state_t *s, float *weights,
        const float *grad, const rt_shampoo_options_t *o) {
    return rt_shampoo_step_run(s, false, weights, grad, 0, 0, o);
}
static inline rt_shampoo_status_t rt_cuda_shampoo_step(rt_cuda_shampoo_state_t *s, CUdeviceptr weights,
        CUdeviceptr grad, const rt_shampoo_options_t *o) {
    return rt_shampoo_step_run(s, true, NULL, NULL, weights, grad, o);
}

#undef RT_SH_TRY
#endif
