#ifndef ALIEN_ML_RT_CUDA_SHAMPOO_H
#define ALIEN_ML_RT_CUDA_SHAMPOO_H

/* Opt-in optimizer C API. Dense buffers are contiguous and row-major. Calls
 * return rt_shampoo_status_t. No implicit transfers or CPU fallback on error. */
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
    uint64_t step; /* One-based; betas must stay fixed across steps. */
} rt_adam_clippy_options_t;

#define RT_ADAM_CLIPPY_FLAG_NONE       0u
#define RT_ADAM_CLIPPY_FLAG_TENSORWISE (1u << 0)

typedef struct {
    rt_adam_clippy_options_t base;
    uint32_t flags;    /* RT_ADAM_CLIPPY_FLAG_* bitmask (0 = elementwise, 1 = tensorwise). */
    uint32_t reserved; /* Must be 0. */
} rt_adam_clippy_v3_options_t;

typedef struct {
    float lr, beta1, beta2, eps, weight_decay;
    rt_shampoo_graft_t graft;
    unsigned root_iterations; /* 0: adaptive, up to 64; otherwise 1..64. */
} rt_shampoo_options_t;

#define RT_SHAMPOO_DEFAULT_BLOCK 128u
#define RT_SHAMPOO_MAX_BLOCK 1024u
#define RT_SHAMPOO_MAX_ITERATIONS 64u
#define RT_SHAMPOO_REDUCTION_BLOCKS 1024u
#define RT_SHAMPOO_THREADS 256u

/* CUDA and CPU use the same rounded constants and scalar operation order. */
typedef struct {
    float b1, b2, c1, c2, bc1, bc2, lr, eps, decay, scale, gamma1, gamma2;
} rt_shampoo_adam_args;
_Static_assert(sizeof(rt_shampoo_adam_args) == 48 && offsetof(rt_shampoo_adam_args, gamma2) == 44,
               "optimizer kernel argument ABI");

static inline bool rt_shampoo_hyper(float lr, float b1, float b2, float eps, float wd) {
    return lr >= 0 && isfinite(lr) && b1 >= 0 && b1 < 1 && b2 >= 0 && b2 < 1 &&
           eps > 0 && isfinite(eps) && wd >= 0 && isfinite(wd) && isfinite(lr * wd);
}

static inline bool rt_shampoo_adam_hyper(float lr, float b1, float b2, float eps, float wd) {
    return lr >= 0 && isfinite(lr) && b1 >= 0 && b1 < 1 && b2 >= 0 && b2 <= 1 &&
           eps > 0 && isfinite(eps) && wd >= 0 && isfinite(wd) && isfinite(lr * wd);
}

static inline rt_shampoo_adam_args rt_shampoo_adam_constants(float lr, float b1, float b2,
        float eps, float wd, float scale, float g1, float g2, uint64_t step) {
    bool cumulative_v = (b2 == 1.0f);
    return (rt_shampoo_adam_args){b1, b2, 1.f - b1, cumulative_v ? 1.f : (1.f - b2),
        (float)(1. - pow((double)b1, (double)step)),
        cumulative_v ? 1.f : (float)(1. - pow((double)b2, (double)step)),
        lr, eps, lr * wd, scale, g1, g2};
}

static inline bool rt_shampoo_adam_valid(rt_shampoo_dtype_t dtype, const rt_adam_clippy_options_t *o) {
    return (dtype == RT_SHAMPOO_F32 || dtype == RT_SHAMPOO_BF16) && o && o->step &&
           rt_shampoo_adam_hyper(o->lr, o->beta1, o->beta2, o->eps, o->weight_decay) &&
           o->grad_scale >= 0 && isfinite(o->grad_scale) && o->gamma1 >= 0 && isfinite(o->gamma1) &&
           o->gamma2 >= 0 && isfinite(o->gamma2);
}

static inline bool rt_shampoo_adam_v3_valid(rt_shampoo_dtype_t dtype, const rt_adam_clippy_v3_options_t *o) {
    return o && rt_shampoo_adam_valid(dtype, &o->base) &&
           (o->flags & ~RT_ADAM_CLIPPY_FLAG_TENSORWISE) == 0u && o->reserved == 0u;
}

static inline float rt_shampoo_bits_f32(uint32_t bits) {
    float f;
    memcpy(&f, &bits, sizeof(f));
    return f;
}

static inline uint32_t rt_shampoo_f32_bits(float f) {
    uint32_t bits;
    memcpy(&bits, &f, sizeof(bits));
    return bits;
}

static inline float rt_shampoo_read(const void *x, size_t i, rt_shampoo_dtype_t dtype) {
    if (dtype == RT_SHAMPOO_F32) return ((const float *)x)[i];
    uint16_t h = ((const uint16_t *)x)[i];
    if (dtype == RT_SHAMPOO_BF16) return rt_shampoo_bits_f32((uint32_t)h << 16);
    unsigned exp = (h >> 10) & 31, frac = h & 1023;
    if (!exp) return ldexpf((h & 0x8000) ? -(float)frac : (float)frac, -24);
    uint32_t sign = (uint32_t)(h & 0x8000) << 16;
    return rt_shampoo_bits_f32(sign | ((exp == 31 ? 255 : exp + 112) << 23) | (frac << 13));
}

static inline uint32_t rt_shampoo_rshift_rne(uint32_t n, unsigned shift) {
    uint32_t half = UINT32_C(1) << (shift - 1);
    return (n + half - 1 + ((n >> shift) & 1)) >> shift;
}

static inline uint16_t rt_shampoo_narrow(float f, rt_shampoo_dtype_t dtype) {
    uint32_t n = rt_shampoo_f32_bits(f), abs = n & UINT32_C(0x7fffffff);
    if (dtype == RT_SHAMPOO_BF16) {
        if (abs > UINT32_C(0x7f800000)) return UINT16_C(0x7fff);
        return (uint16_t)rt_shampoo_rshift_rne(n, 16);
    }
    uint16_t sign = (uint16_t)((n >> 16) & 0x8000);
    int exp = (int)(abs >> 23) - 127;
    uint32_t frac = n & UINT32_C(0x7fffff);
    /* NaN narrows to the canonical 0x7fff, as cvt.rn.f16.f32 does on the device and the BF16
     * path does here; keeping the sign made CPU and CUDA sparse Adagrad disagree on -NaN. */
    if (exp == 128 && frac) return UINT16_C(0x7fff);
    if (exp > 15) return (uint16_t)(sign | 0x7c00);
    if (exp < -25) return sign;
    if (exp < -14) return (uint16_t)(sign | rt_shampoo_rshift_rne(frac | UINT32_C(0x800000),
                                                               (unsigned)(-exp - 1)));
    return (uint16_t)(sign | (((uint32_t)(exp + 15) << 10) + rt_shampoo_rshift_rne(frac, 13)));
}

static inline float rt_shampoo_moments(float g, float *m, float *v, const rt_shampoo_adam_args *p) {
    *m = fmaf(p->c1, g, p->b1 * *m);
    *v = fmaf(p->c2, g * g, p->b2 * *v);
    return *v;
}

static inline float rt_shampoo_fmin_nan(float a, float b) {
    return (isnan(a) || isnan(b)) ? (a + b) : fminf(a, b);
}

static inline float rt_shampoo_fmax_nan(float a, float b) {
    return (isnan(a) || isnan(b)) ? (a + b) : fmaxf(a, b);
}

static inline double rt_shampoo_fmax_nan_f64(double a, double b) {
    return (isnan(a) || isnan(b)) ? (a + b) : fmax(a, b);
}

/* FP64 unclipped step prevents premature f32 overflow before tensorwise scaling. */
static inline double rt_shampoo_step_f64(float m, float vv, const rt_shampoo_adam_args *p) {
    return (double)p->lr * (((double)m / (double)p->bc1) / (sqrt((double)vv / (double)p->bc2) + (double)p->eps));
}

/* FP64 limit prevents premature f32 underflow (false zero-clip) and overflow (missed clip).
 * Two binary32 significands multiply in <= 48 bits (< 53 in binary64), so * then + is exact and
 * bit-identical to fma.rn.f64 on GPU without calling libm fma() on non-FMA x86-64 CPUs. */
static inline double rt_shampoo_limit_f64(float w, const rt_shampoo_adam_args *p) {
    return (double)p->gamma1 * fabs((double)w) + (double)p->gamma2;
}

/* FP64 ratio prevents premature f32 overflow on finite |step| / small limit. */
static inline double rt_shampoo_clip_ratio_f64(double step, double limit) {
    double a = fabs(step);
    if (limit == 0.0) return (a > 0.0) ? (double)INFINITY : a;
    return a / limit;
}

static inline double rt_shampoo_clip_scale_f64(double max_ratio) {
    if (max_ratio > 1.0) return 1.0 / max_ratio;
    return isnan(max_ratio) ? max_ratio : 1.0;
}

/* v_max is the running maximum of the uncorrected second moment. Clippy
 * bounds the adaptive step using the pre-decay weight; decoupled decay is
 * separate. v_max and shadow may independently be NULL/0. All buffers are
 * non-overlapping; inputs and initialized moments must be finite. */
static inline rt_shampoo_status_t rt_cpu_adam_clippy_step(float *weights, uint16_t *shadow,
        const void *grad, float *m, float *v, float *v_max, uint32_t count,
        rt_shampoo_dtype_t dtype, const rt_adam_clippy_options_t *o) {
    if (!rt_shampoo_adam_valid(dtype, o) || (count && (!weights || !grad || !m || !v)))
        return RT_SHAMPOO_INVALID;
    rt_shampoo_adam_args p = rt_shampoo_adam_constants(o->lr, o->beta1, o->beta2, o->eps,
        o->weight_decay, o->grad_scale, o->gamma1, o->gamma2, o->step);
    for (uint32_t i = 0; i < count; ++i) {
        float w = weights[i], g = p.scale * rt_shampoo_read(grad, i, dtype);
        float vv = rt_shampoo_moments(g, m + i, v + i, &p);
        if (v_max) vv = v_max[i] = rt_shampoo_fmax_nan(v_max[i], vv);
        float step = p.lr * ((m[i] / p.bc1) / (sqrtf(vv / p.bc2) + p.eps));
        float limit = fmaf(p.gamma1, fabsf(w), p.gamma2);
        weights[i] = fmaf(-p.decay, w, w) - rt_shampoo_fmax_nan(-limit, rt_shampoo_fmin_nan(limit, step));
        if (shadow) shadow[i] = rt_shampoo_narrow(weights[i], RT_SHAMPOO_BF16);
    }
    return RT_SHAMPOO_OK;
}

/* AdamClippy V3 step supporting beta2 == 1.0 (cumulative Adagrad-hybrid v) and
 * opt-in tensorwise relative clipping (RT_ADAM_CLIPPY_FLAG_TENSORWISE). Pass 1
 * is strictly read-only and reduces max_ratio in FP64; pass 2 commits moments
 * and weights atomically. When flags == 0, behavior matches rt_cpu_adam_clippy_step. */
static inline rt_shampoo_status_t rt_cpu_adam_clippy_v3_step(float *weights, uint16_t *shadow,
        const void *grad, float *m, float *v, float *v_max, uint32_t count,
        rt_shampoo_dtype_t dtype, const rt_adam_clippy_v3_options_t *o) {
    if (!rt_shampoo_adam_v3_valid(dtype, o) || (count && (!weights || !grad || !m || !v)))
        return RT_SHAMPOO_INVALID;
    if ((o->flags & RT_ADAM_CLIPPY_FLAG_TENSORWISE) == 0u) {
        return rt_cpu_adam_clippy_step(weights, shadow, grad, m, v, v_max, count, dtype, &o->base);
    }
    if (!count) return RT_SHAMPOO_OK;
    const rt_adam_clippy_options_t *b = &o->base;
    rt_shampoo_adam_args p = rt_shampoo_adam_constants(b->lr, b->beta1, b->beta2, b->eps,
        b->weight_decay, b->grad_scale, b->gamma1, b->gamma2, b->step);
    double max_ratio = 0.0;
    for (uint32_t i = 0; i < count; ++i) {
        float w = weights[i], g = p.scale * rt_shampoo_read(grad, i, dtype);
        float mi = m[i], vi = v[i];
        float vv = rt_shampoo_moments(g, &mi, &vi, &p);
        if (v_max) vv = rt_shampoo_fmax_nan(v_max[i], vv);
        double step = rt_shampoo_step_f64(mi, vv, &p);
        double limit = rt_shampoo_limit_f64(w, &p);
        max_ratio = rt_shampoo_fmax_nan_f64(max_ratio, rt_shampoo_clip_ratio_f64(step, limit));
    }
    double clip_scale = rt_shampoo_clip_scale_f64(max_ratio);
    for (uint32_t i = 0; i < count; ++i) {
        float w = weights[i], g = p.scale * rt_shampoo_read(grad, i, dtype);
        float vv = rt_shampoo_moments(g, m + i, v + i, &p);
        if (v_max) vv = v_max[i] = rt_shampoo_fmax_nan(v_max[i], vv);
        double step = rt_shampoo_step_f64(m[i], vv, &p);
        float clipped = (float)(step * clip_scale);
        weights[i] = fmaf(-p.decay, w, w) - clipped;
        if (shadow) shadow[i] = rt_shampoo_narrow(weights[i], RT_SHAMPOO_BF16);
    }
    return RT_SHAMPOO_OK;
}

static inline bool rt_shampoo_sparse_valid(uint32_t rows, uint32_t cols, uint32_t count,
        rt_shampoo_dtype_t wt, rt_shampoo_dtype_t gt, float lr, float eps, float wd) {
    return cols && (uint64_t)rows * cols <= SIZE_MAX / sizeof(float) &&
           (uint64_t)count * cols <= SIZE_MAX / sizeof(float) && count <= INT_MAX &&
           (unsigned)wt <= RT_SHAMPOO_F16 && (unsigned)gt <= RT_SHAMPOO_F16 &&
           rt_shampoo_hyper(lr, 0, 0, eps, wd);
}

/* Indices must already be deduplicated and corresponding gradient rows
 * scatter-added by the caller. Out-of-range rows (including UINT32_MAX) are
 * ignored. Coupled decay is included in the mean squared gradient. */
static inline rt_shampoo_status_t rt_cpu_rowwise_adagrad(void *weights, float *acc,
        const uint32_t *indices, const void *grad, uint32_t rows, uint32_t cols, uint32_t count,
        rt_shampoo_dtype_t wt, rt_shampoo_dtype_t gt, float lr, float eps, float weight_decay) {
    if (!rt_shampoo_sparse_valid(rows, cols, count, wt, gt, lr, eps, weight_decay) ||
        (count && (!weights || !acc || !indices || !grad))) return RT_SHAMPOO_INVALID;
    for (uint32_t j = 0; j < count; ++j) {
        uint32_t row = indices[j];
        if (row >= rows) continue;
        size_t w = (size_t)row * cols, g = (size_t)j * cols;
        double sq = 0;
        for (uint32_t i = 0; i < cols; ++i) {
            float d = fmaf(weight_decay, rt_shampoo_read(weights, w + i, wt), rt_shampoo_read(grad, g + i, gt));
            sq += (double)d * d;
        }
        acc[row] += (float)(sq / cols);
        float rate = -lr / (sqrtf(acc[row]) + eps);
        for (uint32_t i = 0; i < cols; ++i) {
            float x = rt_shampoo_read(weights, w + i, wt);
            float d = fmaf(weight_decay, x, rt_shampoo_read(grad, g + i, gt));
            x = fmaf(rate, d, x);
            if (wt == RT_SHAMPOO_F32) ((float *)weights)[w + i] = x;
            else ((uint16_t *)weights)[w + i] = rt_shampoo_narrow(x, wt);
        }
    }
    return RT_SHAMPOO_OK;
}

/* The scalar eigenvalue map is m -> m * (1 + (1-m)/p)^p, with
 * X <- X * (I + (I-M)/p). Starting at A/||A||_F puts SPD eigenvalues
 * in (0,1]. The congruence for M preserves symmetry and avoids amplifying
 * antisymmetric roundoff. Use FP64 inside the iteration even for FP32 I/O.
 * Eight to twelve iterations are a useful initial budget, not a guarantee
 * for an arbitrarily small eigenvalue. Check the residual before succeeding. */
static inline void rt_shampoo_cpu_dgemm(double *c, const double *a, const double *b, unsigned n) {
    size_t nn = (size_t)n * n;
    memset(c, 0, nn * sizeof(*c));
    for (unsigned i = 0; i < n; ++i) {
        for (unsigned k = 0; k < n; ++k) {
            double aik = a[(size_t)i * n + k];
            for (unsigned j = 0; j < n; ++j) c[(size_t)i * n + j] += aik * b[(size_t)k * n + j];
        }
    }
}

static inline bool rt_shampoo_root_valid(unsigned n, unsigned p, unsigned iterations) {
    return n && n <= RT_SHAMPOO_MAX_BLOCK && (p == 2 || p == 4) && iterations <= RT_SHAMPOO_MAX_ITERATIONS;
}

static inline bool rt_shampoo_check_iteration(unsigned iter, unsigned limit) {
    return iter == limit || (iter >= 8 && iter % 4 == 0);
}

static inline rt_shampoo_status_t rt_shampoo_cpu_root(float *out, const void *a, unsigned n,
        unsigned p, unsigned limit, float eps, bool fp64, double *buf) {
    size_t nn = (size_t)n * n;
    double *m = buf, *x = m + nn, *t = x + nn, *y = t + nn, *z = y + nn, *w = z + nn, *j = w + nn;
    double norm = 0;
    for (size_t i = 0; i < nn; ++i) {
        m[i] = (fp64 ? ((const double *)a)[i] : ((const float *)a)[i]) + (i % (n + 1) == 0 ? eps : 0.);
        norm += m[i] * m[i];
        x[i] = i % (n + 1) == 0 ? 1. : 0.;
    }
    norm = sqrt(norm);
    if (!(norm > 0) || !isfinite(norm)) return RT_SHAMPOO_NO_CONVERGENCE;
    /* Symmetrize initial normalized M to match rt_shampoo_gpu_root. */
    double inv_norm = 0.5 / norm;
    for (unsigned i = 0; i < n; ++i) {
        for (unsigned k = i; k < n; ++k) {
            double s = (m[(size_t)i * n + k] + m[(size_t)k * n + i]) * inv_norm;
            m[(size_t)i * n + k] = m[(size_t)k * n + i] = s;
        }
    }
    if (!limit) limit = RT_SHAMPOO_MAX_ITERATIONS;
    for (unsigned iter = 1; iter <= limit; ++iter) {
        for (unsigned i = 0; i < n; ++i) {
            for (unsigned k = 0; k < n; ++k)
                t[(size_t)i * n + k] = (i == k ? 1. + 1. / p : 0.) -
                    (m[(size_t)i * n + k] + m[(size_t)k * n + i]) * (0.5 / p);
        }
        rt_shampoo_cpu_dgemm(y, x, t, n);
        double *s = t;
        if (p == 4) { rt_shampoo_cpu_dgemm(z, t, t, n); s = z; }
        rt_shampoo_cpu_dgemm(w, s, m, n);
        rt_shampoo_cpu_dgemm(j, w, s, n);
        double *old = x; x = y; y = old;
        old = m; m = j; j = old;
        if (!rt_shampoo_check_iteration(iter, limit)) continue;
        double residual = 0;
        for (size_t i = 0; i < nn; ++i) {
            double d = m[i] - (i % (n + 1) == 0 ? 1. : 0.);
            residual += d * d;
        }
        if (!isfinite(residual)) break;
        if (residual <= n * 1e-20) {
            double scale = pow(norm, -1. / p);
            for (unsigned i = 0; i < n; ++i) {
                for (unsigned k = 0; k < n; ++k)
                    out[(size_t)i * n + k] = (float)((x[(size_t)i * n + k] + x[(size_t)k * n + i]) * (scale * 0.5));
            }
            return RT_SHAMPOO_OK;
        }
    }
    return RT_SHAMPOO_NO_CONVERGENCE;
}

/* A must be SPD. p is 2 or 4, for A^(-1/p). An iteration limit of zero
 * selects the adaptive default. Output is only written after convergence. */
static inline rt_shampoo_status_t rt_cpu_shampoo_inv_root_f32(float *out, const float *a,
        unsigned n, unsigned p, unsigned iterations) {
    if (!out || !a || !rt_shampoo_root_valid(n, p, iterations)) return RT_SHAMPOO_INVALID;
    double *scratch = malloc(7 * (size_t)n * n * sizeof(*scratch));
    if (!scratch) return RT_SHAMPOO_OOM;
    rt_shampoo_status_t rc = rt_shampoo_cpu_root(out, a, n, p, iterations, 0, false, scratch);
    free(scratch);
    return rc;
}

#include "rt_cuda_shampoo_ptx.h"

/* Reuse the runtime's SDK-free device ABI. This opt-in API owns its handles,
 * stream, and scratch independently. */
typedef struct cublasLtContext *rt_shampoo_lt_handle;
typedef struct RtLtOpOpaque *rt_shampoo_lt_op;
typedef struct RtLtLayoutOpaque *rt_shampoo_lt_layout;
typedef struct RtLtAlgoOpaque rt_shampoo_lt_algo;

typedef struct {
    int m, n, k, ta, tb;
    cudaDataType_t type;
    rt_shampoo_lt_op op;
    rt_shampoo_lt_layout a, b, c;
} rt_shampoo_gemm_entry;

typedef struct {
    void *lib;
    rt_shampoo_lt_handle handle;
    CUdeviceptr workspace;
    rt_shampoo_gemm_entry cache[16];
    unsigned next;
    cublasStatus_t (*create)(rt_shampoo_lt_handle *);
    cublasStatus_t (*destroy)(rt_shampoo_lt_handle);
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
    void *lib;
    CUdevice dev;
    CUcontext ctx, previous;
    bool retained, bound;
    CUstream stream;
    CUmodule module;
    CUfunction fn[RT_SH_NKERNELS];
    CUdeviceptr reduce;
    rt_shampoo_lt lt;
    CUresult (*cuInit)(unsigned);
    CUresult (*cuDriverGetVersion)(int *);
    CUresult (*cuDeviceGetCount)(int *);
    CUresult (*cuDeviceGet)(CUdevice *, int);
    CUresult (*cuDeviceGetAttribute)(int *, int, CUdevice);
    CUresult (*cuCtxGetCurrent)(CUcontext *);
    CUresult (*cuCtxSetCurrent)(CUcontext);
    CUresult (*cuDevicePrimaryCtxRetain)(CUcontext *, CUdevice);
    CUresult (*cuDevicePrimaryCtxRelease_v2)(CUdevice);
    CUresult (*cuStreamCreate)(CUstream *, unsigned);
    CUresult (*cuStreamDestroy_v2)(CUstream);
    CUresult (*cuStreamSynchronize)(CUstream);
    CUresult (*cuModuleLoadDataEx)(CUmodule *, const void *, unsigned, CUjit_option *, void **);
    CUresult (*cuModuleGetFunction)(CUfunction *, CUmodule, const char *);
    CUresult (*cuModuleUnload)(CUmodule);
    CUresult (*cuLaunchKernel)(CUfunction, unsigned, unsigned, unsigned, unsigned, unsigned, unsigned,
                              unsigned, CUstream, void **, void **);
    CUresult (*cuMemAlloc_v2)(CUdeviceptr *, size_t);
    CUresult (*cuMemFree_v2)(CUdeviceptr);
    CUresult (*cuMemsetD8Async)(CUdeviceptr, unsigned char, size_t, CUstream);
    CUresult (*cuMemcpyDtoH_v2)(void *, CUdeviceptr, size_t);
    CUresult (*cuMemcpyHtoD_v2)(CUdeviceptr, const void *, size_t);
} rt_cuda_shampoo_t;

#define RT_SH_LT_WORKSPACE (4u * 1024u * 1024u)
enum { RT_SH_LT_TRANSA = 3, RT_SH_LT_TRANSB = 4 };

static inline void rt_shampoo_gemm_clear(rt_shampoo_lt *lt, rt_shampoo_gemm_entry *e) {
    if (e->a) lt->layout_destroy(e->a);
    if (e->b) lt->layout_destroy(e->b);
    if (e->c) lt->layout_destroy(e->c);
    if (e->op) lt->op_destroy(e->op);
    memset(e, 0, sizeof(*e));
}

static inline void rt_shampoo_lt_close(rt_cuda_shampoo_t *cu) {
    rt_shampoo_lt *lt = &cu->lt;
    for (unsigned i = 0; i < sizeof(lt->cache) / sizeof(lt->cache[0]); ++i)
        rt_shampoo_gemm_clear(lt, &lt->cache[i]);
    if (lt->handle) lt->destroy(lt->handle);
    if (lt->workspace) cu->cuMemFree_v2(lt->workspace);
    if (lt->lib) dlclose(lt->lib);
    memset(lt, 0, sizeof(*lt));
}

/* Close on the opening thread with this context current, after destroying all
 * of its states. Both close and state destruction drain the owned stream. */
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
    memcpy(dst, &symbol, bytes);
    return true;
}

/* Opens and binds a primary CUDA context on the calling thread. Use the
 * returned stream for ordering external work. Keep the context current for
 * all calls; this handle is thread-confined and not CUDA Graph capturable. */
static inline rt_shampoo_status_t rt_cuda_shampoo_open(rt_cuda_shampoo_t **out, int ordinal) {
    if (!out || ordinal < 0) return RT_SHAMPOO_INVALID;
    *out = NULL;
    rt_cuda_shampoo_t *cu = calloc(1, sizeof(*cu));
    if (!cu) return RT_SHAMPOO_OOM;
    rt_shampoo_status_t rc = RT_SHAMPOO_UNAVAILABLE;
    cu->lib = dlopen("libcuda.so.1", RTLD_LOCAL | RTLD_NOW);
    if (!cu->lib) goto fail;
    rc = RT_SHAMPOO_BACKEND;
#define RT_SH_CU(name) if (!rt_shampoo_load_symbol(cu->lib, #name, &cu->name, sizeof(cu->name))) goto fail
    RT_SH_CU(cuInit); RT_SH_CU(cuDriverGetVersion); RT_SH_CU(cuDeviceGetCount); RT_SH_CU(cuDeviceGet);
    RT_SH_CU(cuDeviceGetAttribute); RT_SH_CU(cuCtxGetCurrent); RT_SH_CU(cuCtxSetCurrent);
    RT_SH_CU(cuDevicePrimaryCtxRetain); RT_SH_CU(cuDevicePrimaryCtxRelease_v2);
    RT_SH_CU(cuStreamCreate); RT_SH_CU(cuStreamDestroy_v2); RT_SH_CU(cuStreamSynchronize);
    RT_SH_CU(cuModuleLoadDataEx); RT_SH_CU(cuModuleGetFunction); RT_SH_CU(cuModuleUnload);
    RT_SH_CU(cuLaunchKernel); RT_SH_CU(cuMemAlloc_v2); RT_SH_CU(cuMemFree_v2);
    RT_SH_CU(cuMemsetD8Async); RT_SH_CU(cuMemcpyDtoH_v2); RT_SH_CU(cuMemcpyHtoD_v2);
#undef RT_SH_CU
    int devices = 0, major = 0;
    CUresult result = cu->cuInit(0);
    if (result == 100) { rc = RT_SHAMPOO_UNAVAILABLE; goto fail; } /* CUDA_ERROR_NO_DEVICE */
    if (result != CUDA_SUCCESS || cu->cuDeviceGetCount(&devices) != CUDA_SUCCESS) goto fail;
    if (ordinal >= devices) { rc = RT_SHAMPOO_UNAVAILABLE; goto fail; }
    if (cu->cuDeviceGet(&cu->dev, ordinal) != CUDA_SUCCESS ||
        cu->cuDeviceGetAttribute(&major, CU_DEVICE_ATTRIBUTE_COMPUTE_CAPABILITY_MAJOR, cu->dev) != CUDA_SUCCESS)
        goto fail;
    if (major < 8) { rc = RT_SHAMPOO_UNAVAILABLE; goto fail; }
    if (cu->cuCtxGetCurrent(&cu->previous) != CUDA_SUCCESS ||
        cu->cuDevicePrimaryCtxRetain(&cu->ctx, cu->dev) != CUDA_SUCCESS) goto fail;
    cu->retained = true;
    if (cu->cuCtxSetCurrent(cu->ctx) != CUDA_SUCCESS) goto fail;
    cu->bound = true;
    if (cu->cuStreamCreate(&cu->stream, 1) != CUDA_SUCCESS ||
        cu->cuModuleLoadDataEx(&cu->module, rt_shampoo_ptx, 0, NULL, NULL) != CUDA_SUCCESS) goto fail;
    static const char *const names[RT_SH_NKERNELS] = { RT_SH_KERNEL_NAMES };
    for (unsigned i = 0; i < RT_SH_NKERNELS; ++i)
        if (cu->cuModuleGetFunction(&cu->fn[i], cu->module, names[i]) != CUDA_SUCCESS) goto fail;
    if (cu->cuMemAlloc_v2(&cu->reduce, (RT_SHAMPOO_REDUCTION_BLOCKS + 2u) * sizeof(double)) != CUDA_SUCCESS)
        goto fail;
    *out = cu;
    return RT_SHAMPOO_OK;
fail:
    rt_cuda_shampoo_close(cu);
    return rc;
}

static inline rt_shampoo_status_t rt_cuda_shampoo_sync(rt_cuda_shampoo_t *cu) {
    if (!cu) return RT_SHAMPOO_INVALID;
    return cu->cuStreamSynchronize(cu->stream) == CUDA_SUCCESS ? RT_SHAMPOO_OK : RT_SHAMPOO_BACKEND;
}

static inline rt_shampoo_status_t rt_shampoo_lt_open(rt_cuda_shampoo_t *cu) {
    rt_shampoo_lt *lt = &cu->lt;
    if (lt->handle) return RT_SHAMPOO_OK;
    static const char *const libs[] = {
        "libcublasLt.so.13", "libcublasLt.so.12", "libcublasLt.so.11", "libcublasLt.so"
    };
    int version = 0;
    if (cu->cuDriverGetVersion(&version) != CUDA_SUCCESS) return RT_SHAMPOO_BACKEND;
    for (unsigned i = version >= 13000 ? 0 : 1; i < sizeof(libs) / sizeof(libs[0]); ++i) {
        lt->lib = dlopen(libs[i], RTLD_LOCAL | RTLD_NOW);
        if (!lt->lib) continue;
#define RT_SH_LT(member, name) rt_shampoo_load_symbol(lt->lib, #name, &lt->member, sizeof(lt->member))
        if (RT_SH_LT(create, cublasLtCreate) && RT_SH_LT(destroy, cublasLtDestroy) &&
            RT_SH_LT(op_create, cublasLtMatmulDescCreate) && RT_SH_LT(op_destroy, cublasLtMatmulDescDestroy) &&
            RT_SH_LT(op_set, cublasLtMatmulDescSetAttribute) && RT_SH_LT(layout_create, cublasLtMatrixLayoutCreate) &&
            RT_SH_LT(layout_destroy, cublasLtMatrixLayoutDestroy) && RT_SH_LT(matmul, cublasLtMatmul) &&
            lt->create(&lt->handle) == CUBLAS_STATUS_SUCCESS) {
            if (cu->cuMemAlloc_v2(&lt->workspace, RT_SH_LT_WORKSPACE) == CUDA_SUCCESS) return RT_SHAMPOO_OK;
            rt_shampoo_lt_close(cu);
            return RT_SHAMPOO_OOM;
        }
#undef RT_SH_LT
        rt_shampoo_lt_close(cu);
    }
    return RT_SHAMPOO_UNAVAILABLE;
}

static inline rt_shampoo_gemm_entry *rt_shampoo_gemm_plan(rt_shampoo_lt *lt, cudaDataType_t type,
        int m, int n, int k, int ta, int tb) {
    unsigned ncache = sizeof(lt->cache) / sizeof(lt->cache[0]);
    for (unsigned i = 0; i < ncache; ++i) {
        rt_shampoo_gemm_entry *e = &lt->cache[i];
        if (e->op && e->type == type && e->m == m && e->n == n && e->k == k && e->ta == ta && e->tb == tb)
            return e;
    }
    rt_shampoo_gemm_entry *e = &lt->cache[lt->next++ % ncache];
    rt_shampoo_gemm_clear(lt, e);
    e->type = type; e->m = m; e->n = n; e->k = k; e->ta = ta; e->tb = tb;
    cublasComputeType_t ct = type == CUDA_R_64F ? CUBLAS_COMPUTE_64F : CUBLAS_COMPUTE_32F;
    cublasOperation_t first = tb ? CUBLAS_OP_T : CUBLAS_OP_N, second = ta ? CUBLAS_OP_T : CUBLAS_OP_N;
    /* Transpose the product (swap A/B) to use column-major Lt layouts. */
    int ba = tb ? k : n, bb = ta ? m : k;
    if (lt->op_create(&e->op, ct, type) != CUBLAS_STATUS_SUCCESS ||
        lt->op_set(e->op, RT_SH_LT_TRANSA, &first, sizeof(first)) != CUBLAS_STATUS_SUCCESS ||
        lt->op_set(e->op, RT_SH_LT_TRANSB, &second, sizeof(second)) != CUBLAS_STATUS_SUCCESS ||
        lt->layout_create(&e->a, type, ba, tb ? n : k, ba) != CUBLAS_STATUS_SUCCESS ||
        lt->layout_create(&e->b, type, bb, ta ? k : m, bb) != CUBLAS_STATUS_SUCCESS ||
        lt->layout_create(&e->c, type, n, m, n) != CUBLAS_STATUS_SUCCESS) {
        rt_shampoo_gemm_clear(lt, e);
        return NULL;
    }
    return e;
}

static inline rt_shampoo_status_t rt_shampoo_gpu_gemm(rt_cuda_shampoo_t *cu, cudaDataType_t type,
        unsigned m, unsigned n, unsigned k, int ta, int tb, CUdeviceptr a, CUdeviceptr b, CUdeviceptr c,
        double alpha, double beta) {
    rt_shampoo_lt *lt = &cu->lt;
    rt_shampoo_gemm_entry *e = rt_shampoo_gemm_plan(lt, type, (int)m, (int)n, (int)k, ta, tb);
    if (!e) return RT_SHAMPOO_BACKEND;
    float af = (float)alpha, bf = (float)beta;
    const void *pa = type == CUDA_R_64F ? (const void *)&alpha : &af;
    const void *pb = type == CUDA_R_64F ? (const void *)&beta : &bf;
    void *pc = (void *)(uintptr_t)c;
    return lt->matmul(lt->handle, e->op, pa, (void *)(uintptr_t)b, e->a, (void *)(uintptr_t)a, e->b,
        pb, pc, e->c, pc, e->c, NULL, (void *)(uintptr_t)lt->workspace, RT_SH_LT_WORKSPACE, cu->stream) ==
        CUBLAS_STATUS_SUCCESS ? RT_SHAMPOO_OK : RT_SHAMPOO_BACKEND;
}

static inline uint32_t rt_shampoo_grid(uint32_t n) {
    return n / RT_SHAMPOO_THREADS + (n % RT_SHAMPOO_THREADS != 0);
}

static inline rt_shampoo_status_t rt_shampoo_launch(rt_cuda_shampoo_t *cu, unsigned fn, uint32_t grid, void **args) {
    return cu->cuLaunchKernel(cu->fn[fn], grid, 1, 1, RT_SHAMPOO_THREADS, 1, 1,
                              0, cu->stream, args, NULL) == CUDA_SUCCESS ? RT_SHAMPOO_OK : RT_SHAMPOO_BACKEND;
}

/* The element update, norm, and sparse step enqueue work on cu->stream.
 * Device buffers must stay alive until that stream completes. */
static inline rt_shampoo_status_t rt_cuda_adam_clippy_step(rt_cuda_shampoo_t *cu, CUdeviceptr weights,
        CUdeviceptr shadow, CUdeviceptr grad, CUdeviceptr m, CUdeviceptr v, CUdeviceptr v_max,
        uint32_t count, rt_shampoo_dtype_t dtype, const rt_adam_clippy_options_t *o) {
    if (!cu || !rt_shampoo_adam_valid(dtype, o) || (count && (!weights || !grad || !m || !v)))
        return RT_SHAMPOO_INVALID;
    if (!count) return RT_SHAMPOO_OK;
    rt_shampoo_adam_args p = rt_shampoo_adam_constants(o->lr, o->beta1, o->beta2, o->eps,
        o->weight_decay, o->grad_scale, o->gamma1, o->gamma2, o->step);
    uint32_t dt = dtype;
    void *args[] = {&weights, &shadow, &grad, &m, &v, &v_max, &count, &dt, &p};
    return rt_shampoo_launch(cu, RT_SH_ADAM, rt_shampoo_grid(count), args);
}

/* Async CUDA counterpart of rt_cpu_adam_clippy_v3_step. Uses cu->reduce for
 * FP64 tensorwise max_ratio reduction with zero extra allocations or host sync.
 * Pass 1 (sh_adam_tw_max) is read-only on all user tensors; only the final
 * sh_adam_tw_apply kernel mutates weights, shadow, m, v, and v_max, so a failed
 * earlier launch leaves all user state untouched. Callers sharing one thread-
 * confined rt_cuda_shampoo_t handle must serialize calls externally because
 * cu->reduce and cu->stream are handle-scoped. */
static inline rt_shampoo_status_t rt_cuda_adam_clippy_v3_step(rt_cuda_shampoo_t *cu, CUdeviceptr weights,
        CUdeviceptr shadow, CUdeviceptr grad, CUdeviceptr m, CUdeviceptr v, CUdeviceptr v_max,
        uint32_t count, rt_shampoo_dtype_t dtype, const rt_adam_clippy_v3_options_t *o) {
    if (!cu || !rt_shampoo_adam_v3_valid(dtype, o) || (count && (!weights || !grad || !m || !v)))
        return RT_SHAMPOO_INVALID;
    if ((o->flags & RT_ADAM_CLIPPY_FLAG_TENSORWISE) == 0u) {
        return rt_cuda_adam_clippy_step(cu, weights, shadow, grad, m, v, v_max, count, dtype, &o->base);
    }
    if (!count) return RT_SHAMPOO_OK;
    const rt_adam_clippy_options_t *b = &o->base;
    rt_shampoo_adam_args p = rt_shampoo_adam_constants(b->lr, b->beta1, b->beta2, b->eps,
        b->weight_decay, b->grad_scale, b->gamma1, b->gamma2, b->step);
    uint32_t dt = dtype;
    uint32_t grid = rt_shampoo_grid(count);
    if (grid > RT_SHAMPOO_REDUCTION_BLOCKS) grid = RT_SHAMPOO_REDUCTION_BLOCKS;
    CUdeviceptr partial_out = cu->reduce;
    void *max_args[] = {&weights, &grad, &m, &v, &v_max, &partial_out, &count, &dt, &p};
    rt_shampoo_status_t rc = rt_shampoo_launch(cu, RT_SH_ADAM_TW_MAX, grid, max_args);
    if (rc != RT_SHAMPOO_OK) return rc;
    CUdeviceptr max_ratio_ptr = partial_out;
    if (grid > 1u) {
        max_ratio_ptr = cu->reduce + (CUdeviceptr)(RT_SHAMPOO_REDUCTION_BLOCKS * sizeof(double));
        void *red_args[] = {&partial_out, &max_ratio_ptr, &grid};
        rc = rt_shampoo_launch(cu, RT_SH_ADAM_TW_REDUCE, 1u, red_args);
        if (rc != RT_SHAMPOO_OK) return rc;
    }
    void *apply_args[] = {&weights, &shadow, &grad, &m, &v, &v_max, &max_ratio_ptr, &count, &dt, &p};
    return rt_shampoo_launch(cu, RT_SH_ADAM_TW_APPLY, rt_shampoo_grid(count), apply_args);
}

static inline rt_shampoo_status_t rt_shampoo_gpu_norm(rt_cuda_shampoo_t *cu, CUdeviceptr out,
        CUdeviceptr data, uint32_t count, uint32_t dt, uint32_t diag) {
    uint32_t grid = rt_shampoo_grid(count);
    if (grid > RT_SHAMPOO_REDUCTION_BLOCKS) grid = RT_SHAMPOO_REDUCTION_BLOCKS;
    uint32_t sum = 0;
    if (grid <= 1) {
        void *args[] = {&data, &out, &count, &dt, &diag, &sum};
        return rt_shampoo_launch(cu, RT_SH_NORM, 1, args);
    }
    void *args[] = {&data, &cu->reduce, &count, &dt, &diag, &sum};
    rt_shampoo_status_t rc = rt_shampoo_launch(cu, RT_SH_NORM, grid, args);
    if (rc != RT_SHAMPOO_OK) return rc;
    dt = 3; diag = 0; sum = 1;
    void *final[] = {&cu->reduce, &out, &grid, &dt, &diag, &sum};
    return rt_shampoo_launch(cu, RT_SH_NORM, 1, final);
}

/* Writes one device FP64 sum of squares. Combine these across tensors/ranks
 * before choosing grad_scale. Nonfinite inputs propagate to the result. */
static inline rt_shampoo_status_t rt_cuda_grad_norm_sq(rt_cuda_shampoo_t *cu, CUdeviceptr out,
        CUdeviceptr grad, uint32_t count, rt_shampoo_dtype_t dtype) {
    if (!cu || !out || (count && !grad) || (unsigned)dtype > RT_SHAMPOO_F16) return RT_SHAMPOO_INVALID;
    return rt_shampoo_gpu_norm(cu, out, grad, count, dtype, 0);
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
    return rt_shampoo_launch(cu, RT_SH_MATRIX, rt_shampoo_grid(n * n), args);
}

static inline size_t rt_shampoo_pitch(size_t n) { return (n + 63) & ~(size_t)63; }

static inline rt_shampoo_status_t rt_shampoo_read_sums(rt_cuda_shampoo_t *cu, CUdeviceptr from,
        double *sums, unsigned count) {
    if (rt_cuda_shampoo_sync(cu) != RT_SHAMPOO_OK ||
        cu->cuMemcpyDtoH_v2(sums, from, count * sizeof(*sums)) != CUDA_SUCCESS) return RT_SHAMPOO_BACKEND;
    return RT_SHAMPOO_OK;
}

#define RT_SH_TRY(expr) do { rt_shampoo_status_t sh_rc_ = (expr); if (sh_rc_ != RT_SHAMPOO_OK) return sh_rc_; } while (0)

static inline rt_shampoo_status_t rt_shampoo_gpu_root(rt_cuda_shampoo_t *cu, CUdeviceptr out,
        CUdeviceptr a, unsigned n, unsigned p, unsigned limit, float eps, bool fp64, CUdeviceptr buf, size_t pitch) {
    size_t stride = pitch * sizeof(double);
    CUdeviceptr m = buf, x = m + stride, t = x + stride, y = t + stride, z = y + stride;
    CUdeviceptr w = z + stride, j = w + stride, sum = cu->reduce + RT_SHAMPOO_REDUCTION_BLOCKS * sizeof(double);
    double norm;
    RT_SH_TRY(rt_shampoo_matrix(cu, a, m, n, fp64 ? 4u : 0u, 0, eps));
    RT_SH_TRY(rt_shampoo_gpu_norm(cu, sum, m, n * n, 3, 0));
    RT_SH_TRY(rt_shampoo_read_sums(cu, sum, &norm, 1));
    norm = sqrt(norm);
    if (!(norm > 0) || !isfinite(norm)) return RT_SHAMPOO_NO_CONVERGENCE;
    RT_SH_TRY(rt_shampoo_matrix(cu, m, y, n, 1, 0.5 / norm, 0));
    CUdeviceptr old = m; m = y; y = old;
    RT_SH_TRY(rt_shampoo_matrix(cu, 0, x, n, 3, 0, 0));
    if (!limit) limit = RT_SHAMPOO_MAX_ITERATIONS;
    for (unsigned iter = 1; iter <= limit; ++iter) {
        RT_SH_TRY(rt_shampoo_matrix(cu, m, t, n, 1, -0.5 / p, 1. + 1. / p));
        RT_SH_TRY(rt_shampoo_gpu_gemm(cu, CUDA_R_64F, n, n, n, 0, 0, x, t, y, 1, 0));
        CUdeviceptr s = t;
        if (p == 4) {
            RT_SH_TRY(rt_shampoo_gpu_gemm(cu, CUDA_R_64F, n, n, n, 0, 0, t, t, z, 1, 0));
            s = z;
        }
        RT_SH_TRY(rt_shampoo_gpu_gemm(cu, CUDA_R_64F, n, n, n, 0, 0, s, m, w, 1, 0));
        RT_SH_TRY(rt_shampoo_gpu_gemm(cu, CUDA_R_64F, n, n, n, 0, 0, w, s, j, 1, 0));
        old = x; x = y; y = old; old = m; m = j; j = old;
        if (!rt_shampoo_check_iteration(iter, limit)) continue;
        double residual;
        RT_SH_TRY(rt_shampoo_gpu_norm(cu, sum, m, n * n, 3, n + 1));
        RT_SH_TRY(rt_shampoo_read_sums(cu, sum, &residual, 1));
        if (!isfinite(residual)) break;
        if (residual <= n * 1e-20) return rt_shampoo_matrix(cu, x, out, n, 2, 0.5 * pow(norm, -1. / p), 0);
    }
    return RT_SHAMPOO_NO_CONVERGENCE;
}

/* Synchronous device-to-device counterpart of rt_cpu_shampoo_inv_root_f32. */
static inline rt_shampoo_status_t rt_cuda_coupled_newton_schulz_inv_root(rt_cuda_shampoo_t *cu,
        CUdeviceptr out, CUdeviceptr a, unsigned n, unsigned p, unsigned iterations) {
    if (!cu || !out || !a || !rt_shampoo_root_valid(n, p, iterations)) return RT_SHAMPOO_INVALID;
    RT_SH_TRY(rt_shampoo_lt_open(cu));
    size_t pitch = rt_shampoo_pitch((size_t)n * n);
    CUdeviceptr buf = 0;
    if (cu->cuMemAlloc_v2(&buf, 7 * pitch * sizeof(double)) != CUDA_SUCCESS) return RT_SHAMPOO_OOM;
    rt_shampoo_status_t rc = rt_shampoo_gpu_root(cu, out, a, n, p, iterations, 0, false, buf, pitch);
    rt_shampoo_status_t sync = rt_cuda_shampoo_sync(cu);
    CUresult released = cu->cuMemFree_v2(buf);
    return rc != RT_SHAMPOO_OK ? rc : released != CUDA_SUCCESS ? RT_SHAMPOO_BACKEND : sync;
}

/* Dense matrix tiles are assigned round-robin in row-major tile order. Each
 * rank owns only its local factors and moments and touches only its weights.
 * Callers supply the common (typically reduced) gradient and combine/broadcast
 * the new weight tiles as needed. No collective or replicated optimizer state
 * is hidden in this API. Grafting preserves the Adam/RMSprop norm per tile. */
typedef struct {
    size_t index, offset;
    unsigned nr, nc;
} rt_shampoo_block;

typedef struct rt_cuda_shampoo_state {
    rt_cuda_shampoo_t *cu;
    unsigned cols;
    size_t count, pitch;
    uint64_t step;
    float beta1, beta2;
    rt_shampoo_graft_t graft;
    bool failed;
    rt_shampoo_block *tiles;
    void *host_state, *host_scratch;
    CUdeviceptr dev_state, dev_scratch;
} rt_cuda_shampoo_state_t;

static inline void rt_shampoo_state_destroy(rt_cuda_shampoo_state_t *s) {
    if (!s) return;
    if (s->cu && (s->dev_state || s->dev_scratch)) {
        rt_cuda_shampoo_sync(s->cu);
        if (s->dev_state) s->cu->cuMemFree_v2(s->dev_state);
        if (s->dev_scratch) s->cu->cuMemFree_v2(s->dev_scratch);
    }
    free(s->host_scratch);
    free(s->host_state);
    free(s->tiles);
    free(s);
}

static inline void rt_shampoo_block_layout(unsigned nr, unsigned nc, size_t offsets[4]) {
    offsets[0] = rt_shampoo_pitch((size_t)nr * nr) * sizeof(double);
    offsets[1] = offsets[0] + rt_shampoo_pitch((size_t)nc * nc) * sizeof(double);
    offsets[2] = offsets[1] + rt_shampoo_pitch((size_t)nr * nc) * sizeof(float);
    offsets[3] = offsets[2] + rt_shampoo_pitch((size_t)nr * nc) * sizeof(float);
}

static inline rt_shampoo_status_t rt_shampoo_blocks(rt_cuda_shampoo_state_t *s, unsigned rows,
        unsigned cols, unsigned block, unsigned rank, unsigned world, size_t *bytes) {
    size_t br = 1 + (rows - 1) / block, bc = 1 + (cols - 1) / block;
    size_t total = br * bc;
    s->count = rank < total ? 1 + (total - 1 - rank) / world : 0;
    if (!s->count) return RT_SHAMPOO_OK;
    if (s->count > SIZE_MAX / sizeof(*s->tiles)) return RT_SHAMPOO_OOM;
    s->tiles = malloc(s->count * sizeof(*s->tiles));
    if (!s->tiles) return RT_SHAMPOO_OOM;
    for (size_t i = 0; i < s->count; ++i) {
        size_t tile = rank + i * world;
        size_t row = (tile / bc) * block, col = (tile % bc) * block;
        unsigned nr = rows - (unsigned)row, nc = cols - (unsigned)col;
        if (nr > block) nr = block;
        if (nc > block) nc = block;
        size_t offsets[4];
        rt_shampoo_block_layout(nr, nc, offsets);
        if (*bytes > SIZE_MAX - offsets[3]) return RT_SHAMPOO_OOM;
        s->tiles[i] = (rt_shampoo_block){row * cols + col, *bytes, nr, nc};
        *bytes += offsets[3];
    }
    return RT_SHAMPOO_OK;
}

/* Set cu to NULL for CPU storage. block=0 selects 128; use rank=0, world=1
 * without sharding. Destroy with rt_shampoo_state_destroy before closing cu. */
static inline rt_shampoo_status_t rt_shampoo_state_init(rt_cuda_shampoo_state_t **out,
        rt_cuda_shampoo_t *cu, unsigned rows, unsigned cols, unsigned block, unsigned rank, unsigned world) {
    if (!out) return RT_SHAMPOO_INVALID;
    *out = NULL;
    if (!block) block = RT_SHAMPOO_DEFAULT_BLOCK;
    if (!rows || !cols || (uint64_t)rows * cols > SIZE_MAX / sizeof(float) ||
        block > RT_SHAMPOO_MAX_BLOCK || !world || rank >= world) return RT_SHAMPOO_INVALID;
    rt_cuda_shampoo_state_t *s = calloc(1, sizeof(*s));
    if (!s) return RT_SHAMPOO_OOM;
    s->cu = cu;
    s->cols = cols;
    unsigned maxdim = rows > cols ? rows : cols;
    if (maxdim > block) maxdim = block;
    s->pitch = rt_shampoo_pitch((size_t)maxdim * maxdim);
    size_t bytes = 0, scratch = s->pitch * (6 * sizeof(float) + 8 * sizeof(double));
    rt_shampoo_status_t rc = rt_shampoo_blocks(s, rows, cols, block, rank, world, &bytes);
    if (rc == RT_SHAMPOO_OK && bytes) {
        if (cu) {
            if (cu->cuMemAlloc_v2(&s->dev_state, bytes) != CUDA_SUCCESS ||
                cu->cuMemAlloc_v2(&s->dev_scratch, scratch) != CUDA_SUCCESS) rc = RT_SHAMPOO_OOM;
            else if (cu->cuMemsetD8Async(s->dev_state, 0, bytes, cu->stream) != CUDA_SUCCESS)
                rc = RT_SHAMPOO_BACKEND;
        } else {
            s->host_state = calloc(1, bytes);
            s->host_scratch = malloc(scratch);
            if (!s->host_state || !s->host_scratch) rc = RT_SHAMPOO_OOM;
        }
    }
    if (rc != RT_SHAMPOO_OK) rt_shampoo_state_destroy(s);
    else *out = s;
    return rc;
}

static inline bool rt_shampoo_step_valid(const rt_cuda_shampoo_state_t *s, const rt_shampoo_options_t *o) {
    return s && !s->failed && s->step < UINT64_MAX && o &&
           rt_shampoo_hyper(o->lr, o->beta1, o->beta2, o->eps, o->weight_decay) &&
           (unsigned)o->graft <= RT_SHAMPOO_RMSPROP && o->root_iterations <= RT_SHAMPOO_MAX_ITERATIONS &&
           (!s->step || (s->beta1 == o->beta1 && s->beta2 == o->beta2 && s->graft == o->graft));
}

static inline rt_shampoo_adam_args rt_shampoo_graft_args(const rt_cuda_shampoo_state_t *s,
        const rt_shampoo_options_t *o) {
    rt_shampoo_adam_args p = rt_shampoo_adam_constants(o->lr, o->graft == RT_SHAMPOO_ADAM ? o->beta1 : 0,
        o->beta2, o->eps, o->weight_decay, 1, 0, 0, s->step + 1);
    if (o->graft == RT_SHAMPOO_RMSPROP) p.bc2 = 1;
    return p;
}

static inline void rt_shampoo_advance(rt_cuda_shampoo_state_t *s, const rt_shampoo_options_t *o) {
    ++s->step;
    s->beta1 = o->beta1;
    s->beta2 = o->beta2;
    s->graft = o->graft;
}

/* EMA of the raw Gram factors. Apply damping only when solving a root, so
 * eps does not accumulate across steps or get rounded away in FP32. */
static inline void rt_shampoo_cpu_gram(double *out, const float *g, unsigned nr, unsigned nc, bool right,
        float beta, float update) {
    unsigned n = right ? nc : nr, k = right ? nr : nc;
    for (unsigned i = 0; i < n; ++i) {
        for (unsigned j = i; j < n; ++j) {
            double sum = 0;
            for (unsigned x = 0; x < k; ++x) {
                size_t a = right ? (size_t)x * nc + i : (size_t)i * nc + x;
                size_t b = right ? (size_t)x * nc + j : (size_t)j * nc + x;
                sum += (double)g[a] * g[b];
            }
            size_t a = (size_t)i * n + j, b = (size_t)j * n + i;
            out[a] = out[b] = (double)beta * out[a] + (double)update * sum;
        }
    }
}

static inline void rt_shampoo_cpu_sgemm(float *out, const float *a, const float *b,
        unsigned m, unsigned n, unsigned k) {
    for (unsigned i = 0; i < m; ++i) {
        for (unsigned j = 0; j < n; ++j) {
            float sum = 0;
            for (unsigned x = 0; x < k; ++x) sum = fmaf(a[(size_t)i * k + x], b[(size_t)x * n + j], sum);
            out[(size_t)i * n + j] = sum;
        }
    }
}

static inline rt_shampoo_status_t rt_shampoo_graft_rate(float *rate, double target, double pre,
        const rt_shampoo_adam_args *p) {
    double r = -(double)p->lr * sqrt(target) / (sqrt(pre) + p->eps);
    if (!isfinite(r) || fabs(r) > FLT_MAX) return RT_SHAMPOO_NO_CONVERGENCE;
    *rate = (float)r;
    return RT_SHAMPOO_OK;
}

static inline rt_shampoo_status_t rt_shampoo_cpu_block(rt_cuda_shampoo_state_t *s, const rt_shampoo_block *b,
        float *weight, const float *grad, const rt_shampoo_adam_args *p, unsigned limit) {
    unsigned nr = b->nr, nc = b->nc;
    size_t offsets[4], stride = s->pitch;
    rt_shampoo_block_layout(nr, nc, offsets);
    unsigned char *state = (unsigned char *)s->host_state + b->offset;
    double *l = (double *)state, *r = (double *)(state + offsets[0]);
    float *m = (float *)(state + offsets[1]), *v = (float *)(state + offsets[2]);
    float *g = s->host_scratch, *li = g + stride, *ri = li + stride, *tmp = ri + stride, *pre = tmp + stride;
    double *root = (double *)(g + 6 * stride);
    for (unsigned i = 0; i < nr; ++i)
        memcpy(g + (size_t)i * nc, grad + b->index + (size_t)i * s->cols, nc * sizeof(float));
    rt_shampoo_cpu_gram(l, g, nr, nc, false, p->b2, p->c2);
    rt_shampoo_cpu_gram(r, g, nr, nc, true, p->b2, p->c2);
    RT_SH_TRY(rt_shampoo_cpu_root(li, l, nr, 4, limit, p->eps, true, root));
    RT_SH_TRY(rt_shampoo_cpu_root(ri, r, nc, 4, limit, p->eps, true, root));
    rt_shampoo_cpu_sgemm(tmp, li, g, nr, nc, nr);
    rt_shampoo_cpu_sgemm(pre, tmp, ri, nr, nc, nc);
    double target = 0, norm = 0;
    for (unsigned i = 0; i < nr * nc; ++i) {
        float vv = rt_shampoo_moments(g[i], m + i, v + i, p);
        float d = (m[i] / p->bc1) / (sqrtf(vv / p->bc2) + p->eps);
        target += (double)d * d;
        norm += (double)pre[i] * pre[i];
    }
    float rate;
    RT_SH_TRY(rt_shampoo_graft_rate(&rate, target, norm, p));
    for (unsigned i = 0; i < nr; ++i) {
        for (unsigned j = 0; j < nc; ++j) {
            float *w = weight + b->index + (size_t)i * s->cols + j;
            *w = fmaf(rate, pre[(size_t)i * nc + j], fmaf(-p->decay, *w, *w));
        }
    }
    return RT_SHAMPOO_OK;
}

static inline rt_shampoo_status_t rt_shampoo_tile(rt_cuda_shampoo_t *cu, CUdeviceptr matrix,
        CUdeviceptr tile, uint32_t nr, uint32_t nc, uint32_t stride, uint32_t mode, float rate, float decay) {
    void *args[] = {&matrix, &tile, &nr, &nc, &stride, &mode, &rate, &decay};
    return rt_shampoo_launch(cu, RT_SH_TILE, rt_shampoo_grid(nr * nc), args);
}

static inline rt_shampoo_status_t rt_shampoo_gpu_block(rt_cuda_shampoo_state_t *s, const rt_shampoo_block *b,
        CUdeviceptr weight, CUdeviceptr grad, rt_shampoo_adam_args p, unsigned limit) {
    rt_cuda_shampoo_t *cu = s->cu;
    uint32_t nr = b->nr, nc = b->nc, count = nr * nc;
    size_t offsets[4], stride = s->pitch * sizeof(float), base = b->index * sizeof(float);
    rt_shampoo_block_layout(nr, nc, offsets);
    CUdeviceptr l = s->dev_state + b->offset, r = l + offsets[0], m = l + offsets[1], v = l + offsets[2];
    CUdeviceptr g = s->dev_scratch, li = g + stride, ri = li + stride, tmp = ri + stride, pre = tmp + stride;
    CUdeviceptr graft = pre + stride, gd = graft + stride, root = gd + s->pitch * sizeof(double);
    RT_SH_TRY(rt_shampoo_tile(cu, grad + base, g, nr, nc, s->cols, 0, 0, 0));
    RT_SH_TRY(rt_shampoo_tile(cu, g, gd, nr, nc, nc, 2, 0, 0));
    RT_SH_TRY(rt_shampoo_gpu_gemm(cu, CUDA_R_64F, nr, nr, nc, 0, 1, gd, gd, l, p.c2, p.b2));
    RT_SH_TRY(rt_shampoo_gpu_gemm(cu, CUDA_R_64F, nc, nc, nr, 1, 0, gd, gd, r, p.c2, p.b2));
    RT_SH_TRY(rt_shampoo_gpu_root(cu, li, l, nr, 4, limit, p.eps, true, root, s->pitch));
    RT_SH_TRY(rt_shampoo_gpu_root(cu, ri, r, nc, 4, limit, p.eps, true, root, s->pitch));
    RT_SH_TRY(rt_shampoo_gpu_gemm(cu, CUDA_R_32F, nr, nc, nr, 0, 0, li, g, tmp, 1, 0));
    RT_SH_TRY(rt_shampoo_gpu_gemm(cu, CUDA_R_32F, nr, nc, nc, 0, 0, tmp, ri, pre, 1, 0));
    void *args[] = {&g, &m, &v, &graft, &count, &p};
    RT_SH_TRY(rt_shampoo_launch(cu, RT_SH_GRAFT, rt_shampoo_grid(count), args));
    CUdeviceptr sums = cu->reduce + RT_SHAMPOO_REDUCTION_BLOCKS * sizeof(double);
    RT_SH_TRY(rt_shampoo_gpu_norm(cu, sums, graft, count, RT_SHAMPOO_F32, 0));
    RT_SH_TRY(rt_shampoo_gpu_norm(cu, sums + sizeof(double), pre, count, RT_SHAMPOO_F32, 0));
    double norms[2];
    RT_SH_TRY(rt_shampoo_read_sums(cu, sums, norms, 2));
    float rate;
    RT_SH_TRY(rt_shampoo_graft_rate(&rate, norms[0], norms[1], &p));
    return rt_shampoo_tile(cu, weight + base, pre, nr, nc, s->cols, 1, rate, -p.decay);
}

/* Weight decay is decoupled. Betas and graft type stay fixed across steps.
 * Errors after a step begins can leave partial weights/state; discard or
 * restore from a checkpoint rather than retrying on that state. */
static inline rt_shampoo_status_t rt_cpu_shampoo_step(rt_cuda_shampoo_state_t *s,
        float *weights, const float *grad, const rt_shampoo_options_t *o) {
    if (!rt_shampoo_step_valid(s, o) || s->cu || (s->count && (!weights || !grad))) return RT_SHAMPOO_INVALID;
    rt_shampoo_adam_args p = rt_shampoo_graft_args(s, o);
    for (size_t i = 0; i < s->count; ++i) {
        rt_shampoo_status_t rc = rt_shampoo_cpu_block(s, &s->tiles[i], weights, grad, &p, o->root_iterations);
        if (rc != RT_SHAMPOO_OK) { s->failed = true; return rc; }
    }
    rt_shampoo_advance(s, o);
    return RT_SHAMPOO_OK;
}

/* Synchronous GPU counterpart of rt_cpu_shampoo_step; only reductions cross
 * the host/device boundary. Weights and gradients must not overlap. */
static inline rt_shampoo_status_t rt_cuda_shampoo_step(rt_cuda_shampoo_state_t *s,
        CUdeviceptr weights, CUdeviceptr grad, const rt_shampoo_options_t *o) {
    if (!rt_shampoo_step_valid(s, o) || !s->cu || (s->count && (!weights || !grad))) return RT_SHAMPOO_INVALID;
    if (s->count) RT_SH_TRY(rt_shampoo_lt_open(s->cu));
    rt_shampoo_adam_args p = rt_shampoo_graft_args(s, o);
    rt_shampoo_status_t rc = RT_SHAMPOO_OK;
    for (size_t i = 0; i < s->count && rc == RT_SHAMPOO_OK; ++i)
        rc = rt_shampoo_gpu_block(s, &s->tiles[i], weights, grad, p, o->root_iterations);
    if (s->count && rt_cuda_shampoo_sync(s->cu) != RT_SHAMPOO_OK) rc = RT_SHAMPOO_BACKEND;
    if (rc == RT_SHAMPOO_OK) rt_shampoo_advance(s, o);
    else s->failed = true;
    return rc;
}

#undef RT_SH_TRY
#endif
