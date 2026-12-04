#ifndef ALIEN_ML_RT_OPS_H
#define ALIEN_ML_RT_OPS_H

#if defined(__AVX512F__) || defined(__AVX2__)
#include <immintrin.h>
#endif

#if defined(__AVX512F__)
/* Accurate (< 1 ULP) AVX-512F expf for |x| <= 87.0f (caller guards larger/NaN lanes). */
static inline __m512 rt_avx512_exp_ps(__m512 x) {
    const __m512 inv_ln2 = _mm512_set1_ps(1.44269504088896341f);
    const __m512 ln2_hi  = _mm512_set1_ps(0.693359375f);
    const __m512 ln2_lo  = _mm512_set1_ps(-2.12194440e-4f);
    __m512 fx = _mm512_roundscale_ps(_mm512_mul_ps(x, inv_ln2),
                                     _MM_FROUND_TO_NEAREST_INT | _MM_FROUND_NO_EXC);
    __m512 r = _mm512_sub_ps(x, _mm512_mul_ps(fx, ln2_hi));
    r = _mm512_sub_ps(r, _mm512_mul_ps(fx, ln2_lo));
    __m512 p = _mm512_set1_ps(1.3888889e-3f);
    p = _mm512_add_ps(_mm512_mul_ps(p, r), _mm512_set1_ps(8.3333338e-3f));
    p = _mm512_add_ps(_mm512_mul_ps(p, r), _mm512_set1_ps(4.1666668e-2f));
    p = _mm512_add_ps(_mm512_mul_ps(p, r), _mm512_set1_ps(1.6666667e-1f));
    p = _mm512_add_ps(_mm512_mul_ps(p, r), _mm512_set1_ps(5.0000000e-1f));
    p = _mm512_add_ps(_mm512_mul_ps(p, r), _mm512_set1_ps(1.0f));
    p = _mm512_add_ps(_mm512_mul_ps(p, r), _mm512_set1_ps(1.0f));
    __m512i ki = _mm512_cvtps_epi32(fx);
    __m512i pow2i = _mm512_slli_epi32(_mm512_add_epi32(ki, _mm512_set1_epi32(127)), 23);
    return _mm512_mul_ps(p, _mm512_castsi512_ps(pow2i));
}
#endif

static inline bool rt_op_err(char *errcode, char *errbuf, size_t errsz,
                             const char *code, const char *msg) {
    if (errcode) strcpy(errcode, code);
    if (errbuf && errsz > 0) snprintf(errbuf, errsz, "%s", msg);
    return false;
}

static inline bool rt_is_std_dtype(RtDtype dt) {
    return dt == DT_F32 || dt == DT_F64 || dt == DT_F16 || dt == DT_BF16 ||
           dt == DT_I32 || dt == DT_U32 || dt == DT_I64 || dt == DT_U64 ||
           dt == DT_BOOL || dt == DT_U8;
}

static inline float rt_max_f32(float a, float b) {
    return (isnan(a) || isnan(b)) ? (float)NAN :
        (a > b ? a : (b > a ? b : ((signbit(a) && !signbit(b)) ? b : a)));
}

static inline float rt_min_f32(float a, float b) {
    return (isnan(a) || isnan(b)) ? (float)NAN :
        (a < b ? a : (b < a ? b : ((signbit(a) && !signbit(b)) ? a : b)));
}

static inline double rt_max_f64(double a, double b) {
    return (isnan(a) || isnan(b)) ? (double)NAN :
        (a > b ? a : (b > a ? b : ((signbit(a) && !signbit(b)) ? b : a)));
}

static inline double rt_min_f64(double a, double b) {
    return (isnan(a) || isnan(b)) ? (double)NAN :
        (a < b ? a : (b < a ? b : ((signbit(a) && !signbit(b)) ? a : b)));
}

static inline double rt_get_f64(const RtSlot *s, int64_t i) {
    switch (s->dtype) {
        case DT_F32:  return (double)((const float *)s->host_ptr)[i];
        case DT_F64:  return ((const double *)s->host_ptr)[i];
        case DT_F16:  return (double)rt_f16_to_f32(((const uint16_t *)s->host_ptr)[i]);
        case DT_BF16: return (double)rt_bf16_to_f32(((const uint16_t *)s->host_ptr)[i]);
        case DT_I32:  return (double)((const int32_t *)s->host_ptr)[i];
        case DT_U32:  return (double)((const uint32_t *)s->host_ptr)[i];
        case DT_I64:  return (double)((const int64_t *)s->host_ptr)[i];
        case DT_U64:  return (double)((const uint64_t *)s->host_ptr)[i];
        case DT_BOOL: return (double)((const uint8_t *)s->host_ptr)[i];
        case DT_U8:   return (double)((const uint8_t *)s->host_ptr)[i];
        default:      return 0.0;
    }
}

static inline uint8_t rt_f64_to_u8(double v) {
    if (isnan(v) || v <= 0.0) return 0;
    if (v >= 255.0) return 255;
    return (uint8_t)v;
}

static inline int32_t rt_f64_to_i32(double v) {
    if (isnan(v)) return 0;
    if (v >= (double)INT32_MAX) return INT32_MAX;
    if (v <= (double)INT32_MIN) return INT32_MIN;
    return (int32_t)v;
}

static inline uint32_t rt_f64_to_u32(double v) {
    if (isnan(v) || v <= 0.0) return 0;
    if (v >= (double)UINT32_MAX) return UINT32_MAX;
    return (uint32_t)v;
}

static inline int64_t rt_f64_to_i64(double v) {
    if (isnan(v)) return 0;
    if (v >= 9223372036854775808.0) return INT64_MAX;
    if (v <= -9223372036854775808.0) return INT64_MIN;
    return (int64_t)v;
}

static inline uint64_t rt_f64_to_u64(double v) {
    if (isnan(v) || v <= 0.0) return 0;
    if (v >= 18446744073709551616.0) return UINT64_MAX;
    return (uint64_t)v;
}

static inline int64_t rt_get_i64(const RtSlot *s, int64_t i) {
    switch (s->dtype) {
        case DT_F32:  return rt_f64_to_i64((double)((const float *)s->host_ptr)[i]);
        case DT_F64:  return rt_f64_to_i64(((const double *)s->host_ptr)[i]);
        case DT_F16:  return rt_f64_to_i64((double)rt_f16_to_f32(((const uint16_t *)s->host_ptr)[i]));
        case DT_BF16: return rt_f64_to_i64((double)rt_bf16_to_f32(((const uint16_t *)s->host_ptr)[i]));
        case DT_I32:  return (int64_t)((const int32_t *)s->host_ptr)[i];
        case DT_U32:  return (int64_t)((const uint32_t *)s->host_ptr)[i];
        case DT_I64:  return ((const int64_t *)s->host_ptr)[i];
        case DT_U64:  return (int64_t)((const uint64_t *)s->host_ptr)[i];
        case DT_BOOL: return (int64_t)((const uint8_t *)s->host_ptr)[i];
        case DT_U8:   return (int64_t)((const uint8_t *)s->host_ptr)[i];
        default:      return 0;
    }
}

static inline uint64_t rt_get_u64(const RtSlot *s, int64_t i) {
    switch (s->dtype) {
        case DT_F32:  return rt_f64_to_u64((double)((const float *)s->host_ptr)[i]);
        case DT_F64:  return rt_f64_to_u64(((const double *)s->host_ptr)[i]);
        case DT_F16:  return rt_f64_to_u64((double)rt_f16_to_f32(((const uint16_t *)s->host_ptr)[i]));
        case DT_BF16: return rt_f64_to_u64((double)rt_bf16_to_f32(((const uint16_t *)s->host_ptr)[i]));
        case DT_I32:  return (uint64_t)((const int32_t *)s->host_ptr)[i];
        case DT_U32:  return (uint64_t)((const uint32_t *)s->host_ptr)[i];
        case DT_I64:  return (uint64_t)((const int64_t *)s->host_ptr)[i];
        case DT_U64:  return ((const uint64_t *)s->host_ptr)[i];
        case DT_BOOL: return (uint64_t)((const uint8_t *)s->host_ptr)[i];
        case DT_U8:   return (uint64_t)((const uint8_t *)s->host_ptr)[i];
        default:      return 0;
    }
}

static inline void rt_set_f64(RtSlot *s, int64_t i, double v) {
    switch (s->dtype) {
        case DT_F32:  ((float *)s->host_ptr)[i] = (float)v; break;
        case DT_F64:  ((double *)s->host_ptr)[i] = v; break;
        case DT_F16:  ((uint16_t *)s->host_ptr)[i] = rt_f64_to_f16(v); break;
        case DT_BF16: ((uint16_t *)s->host_ptr)[i] = rt_f64_to_bf16(v); break;
        case DT_I32:  ((int32_t *)s->host_ptr)[i] = rt_f64_to_i32(v); break;
        case DT_U32:  ((uint32_t *)s->host_ptr)[i] = rt_f64_to_u32(v); break;
        case DT_I64:  ((int64_t *)s->host_ptr)[i] = rt_f64_to_i64(v); break;
        case DT_U64:  ((uint64_t *)s->host_ptr)[i] = rt_f64_to_u64(v); break;
        case DT_BOOL: ((uint8_t *)s->host_ptr)[i] = (uint8_t)(v != 0.0 ? 1 : 0); break;
        case DT_U8:   ((uint8_t *)s->host_ptr)[i] = rt_f64_to_u8(v); break;
        default:      break;
    }
}

static inline void rt_set_i64(RtSlot *s, int64_t i, int64_t v) {
    switch (s->dtype) {
        case DT_F32:  ((float *)s->host_ptr)[i] = (float)v; break;
        case DT_F64:  ((double *)s->host_ptr)[i] = (double)v; break;
        case DT_F16:  ((uint16_t *)s->host_ptr)[i] = rt_f64_to_f16((double)v); break;
        case DT_BF16: ((uint16_t *)s->host_ptr)[i] = rt_f64_to_bf16((double)v); break;
        case DT_I32:  ((int32_t *)s->host_ptr)[i] = (int32_t)v; break;
        case DT_U32:  ((uint32_t *)s->host_ptr)[i] = (uint32_t)v; break;
        case DT_I64:  ((int64_t *)s->host_ptr)[i] = v; break;
        case DT_U64:  ((uint64_t *)s->host_ptr)[i] = (uint64_t)v; break;
        case DT_BOOL: ((uint8_t *)s->host_ptr)[i] = (uint8_t)(v != 0 ? 1 : 0); break;
        case DT_U8:   ((uint8_t *)s->host_ptr)[i] = (uint8_t)((uint64_t)v & 0xFFu); break;
        default:      break;
    }
}

static inline void rt_set_u64(RtSlot *s, int64_t i, uint64_t v) {
    switch (s->dtype) {
        case DT_F32:  ((float *)s->host_ptr)[i] = (float)v; break;
        case DT_F64:  ((double *)s->host_ptr)[i] = (double)v; break;
        case DT_F16:  ((uint16_t *)s->host_ptr)[i] = rt_f64_to_f16((double)v); break;
        case DT_BF16: ((uint16_t *)s->host_ptr)[i] = rt_f64_to_bf16((double)v); break;
        case DT_I32:  ((int32_t *)s->host_ptr)[i] = (int32_t)v; break;
        case DT_U32:  ((uint32_t *)s->host_ptr)[i] = (uint32_t)v; break;
        case DT_I64:  ((int64_t *)s->host_ptr)[i] = (int64_t)v; break;
        case DT_U64:  ((uint64_t *)s->host_ptr)[i] = v; break;
        case DT_BOOL: ((uint8_t *)s->host_ptr)[i] = (uint8_t)(v != 0 ? 1 : 0); break;
        case DT_U8:   ((uint8_t *)s->host_ptr)[i] = (uint8_t)(v & 0xFFu); break;
        default:      break;
    }
}

/* 1. Fill */
static bool rt_op_fill(RtState *st, RtDtype dt, int64_t numel, const AlienArg *val,
                       uint64_t *out_h, char *errcode, char *errbuf, size_t errsz) {
    if (st->is_cuda)
        return rt_op_err(errcode, errbuf, errsz, "ERR_INVALID_ARG", "CPU op not supported on CUDA backend");
    if (!val || numel < 0 || (!rt_is_std_dtype(dt) && dt != DT_U8))
        return rt_op_err(errcode, errbuf, errsz, "BAD_ARG", "invalid fill args");
    int slot = rt_alloc_slot_ex(st, dt, numel, false, out_h, errbuf, errsz);
    if (slot < 0) return rt_op_err(errcode, NULL, 0, "ALLOC_FAIL", "");
    RtSlot *out = &st->slots[slot];
    switch (dt) {
        case DT_F32: {
            float *p = (float *)out->host_ptr;
            float v = val->val.f32;
            int64_t i = 0;
#if defined(__AVX512F__)
            __m512 vv = _mm512_set1_ps(v);
            for (; i + 16 <= numel; i += 16) _mm512_storeu_ps(p + i, vv);
#endif
            for (; i < numel; ++i) p[i] = v;
            break;
        }
        case DT_F64: {
            double *p = (double *)out->host_ptr;
            double v = val->val.f64;
            int64_t i = 0;
#if defined(__AVX512F__)
            __m512d vv = _mm512_set1_pd(v);
            for (; i + 8 <= numel; i += 8) _mm512_storeu_pd(p + i, vv);
#endif
            for (; i < numel; ++i) p[i] = v;
            break;
        }
        case DT_F16:
        case DT_BF16: { uint16_t *p = (uint16_t *)out->host_ptr; uint16_t v = val->val.u16; for (int64_t i = 0; i < numel; ++i) p[i] = v; break; }
        case DT_I32:  { int32_t *p = (int32_t *)out->host_ptr; int32_t v = val->val.i32; for (int64_t i = 0; i < numel; ++i) p[i] = v; break; }
        case DT_U32:  { uint32_t *p = (uint32_t *)out->host_ptr; uint32_t v = val->val.u32; for (int64_t i = 0; i < numel; ++i) p[i] = v; break; }
        case DT_I64:  { int64_t *p = (int64_t *)out->host_ptr; int64_t v = val->val.i64; for (int64_t i = 0; i < numel; ++i) p[i] = v; break; }
        case DT_U64:  { uint64_t *p = (uint64_t *)out->host_ptr; uint64_t v = val->val.u64; for (int64_t i = 0; i < numel; ++i) p[i] = v; break; }
        case DT_BOOL: { uint8_t *p = (uint8_t *)out->host_ptr; uint8_t v = val->val.b ? 1 : 0; if (numel > 0) memset(p, v, (size_t)numel); break; }
        case DT_U8:   { uint8_t *p = (uint8_t *)out->host_ptr; if (numel > 0) memset(p, val->val.b, (size_t)numel); break; }
        default: break;
    }
    return true;
}

/* 2. Arange */
static bool rt_op_arange(RtState *st, RtDtype dt, int64_t n, uint64_t *out_h,
                         char *errcode, char *errbuf, size_t errsz) {
    if (st->is_cuda)
        return rt_op_err(errcode, errbuf, errsz, "ERR_INVALID_ARG", "CPU op not supported on CUDA backend");
    if (n < 0 || !rt_is_std_dtype(dt))
        return rt_op_err(errcode, errbuf, errsz, "BAD_ARG", "invalid arange args");
    int slot = rt_alloc_slot_ex(st, dt, n, false, out_h, errbuf, errsz);
    if (slot < 0) return rt_op_err(errcode, NULL, 0, "ALLOC_FAIL", "");
    RtSlot *out = &st->slots[slot];
    switch (dt) {
        case DT_F32:  { float *p = (float *)out->host_ptr; for (int64_t i = 0; i < n; ++i) p[i] = (float)i; break; }
        case DT_F64:  { double *p = (double *)out->host_ptr; for (int64_t i = 0; i < n; ++i) p[i] = (double)i; break; }
        case DT_F16:  { uint16_t *p = (uint16_t *)out->host_ptr; for (int64_t i = 0; i < n; ++i) p[i] = rt_f64_to_f16((double)i); break; }
        case DT_BF16: { uint16_t *p = (uint16_t *)out->host_ptr; for (int64_t i = 0; i < n; ++i) p[i] = rt_f64_to_bf16((double)i); break; }
        case DT_I32:  { int32_t *p = (int32_t *)out->host_ptr; for (int64_t i = 0; i < n; ++i) p[i] = (int32_t)i; break; }
        case DT_U32:  { uint32_t *p = (uint32_t *)out->host_ptr; for (int64_t i = 0; i < n; ++i) p[i] = (uint32_t)i; break; }
        case DT_I64:  { int64_t *p = (int64_t *)out->host_ptr; for (int64_t i = 0; i < n; ++i) p[i] = i; break; }
        case DT_U64:  { uint64_t *p = (uint64_t *)out->host_ptr; for (int64_t i = 0; i < n; ++i) p[i] = (uint64_t)i; break; }
        case DT_BOOL: { uint8_t *p = (uint8_t *)out->host_ptr; for (int64_t i = 0; i < n; ++i) p[i] = (uint8_t)(i != 0 ? 1 : 0); break; }
        case DT_U8:   { uint8_t *p = (uint8_t *)out->host_ptr; for (int64_t i = 0; i < n; ++i) p[i] = (uint8_t)((uint64_t)i & 0xFFu); break; }
        default: break;
    }
    return true;
}

/* 3. Elementwise unary */
typedef enum {
    UOP_NEG, UOP_ABS, UOP_EXP, UOP_LOG, UOP_SQRT, UOP_RSQRT, UOP_TANH,
    UOP_SIGMOID, UOP_RELU, UOP_SILU, UOP_GELU, UOP_SIN, UOP_COS
} RtUnaryOp;

static inline double rt_eval_unary_f64(RtUnaryOp uop, double x) {
    static const double INV_SQRT2 = 0.70710678118654752440;
    switch (uop) {
        case UOP_NEG:     return -x;
        case UOP_ABS:     return fabs(x);
        case UOP_EXP:     return exp(x);
        case UOP_LOG:     return log(x);
        case UOP_SQRT:    return sqrt(x);
        case UOP_RSQRT:   return 1.0 / sqrt(x);
        case UOP_TANH:    return tanh(x);
        case UOP_SIGMOID: return x >= 0.0 ? (1.0 / (1.0 + exp(-x))) : (exp(x) / (1.0 + exp(x)));
        case UOP_RELU:    return isnan(x) ? x : (x > 0.0 ? x : 0.0);
        case UOP_SILU:    return x * (x >= 0.0 ? (1.0 / (1.0 + exp(-x))) : (exp(x) / (1.0 + exp(x))));
        case UOP_GELU:    return (x < -2.0) ? (0.5 * x * erfc(-x * INV_SQRT2))
                                            : (0.5 * x * (1.0 + erf(x * INV_SQRT2)));
        case UOP_SIN:     return sin(x);
        case UOP_COS:     return cos(x);
    }
    return 0.0;
}

static bool rt_op_ew_unary(RtState *st, const char *op, const RtSlot *in, uint64_t *out_h,
                           char *errcode, char *errbuf, size_t errsz) {
    if (st->is_cuda || (in && in->is_cuda))
        return rt_op_err(errcode, errbuf, errsz, "ERR_INVALID_ARG", "CPU op not supported on CUDA backend");
    if (!op || !in || !rt_is_std_dtype(in->dtype))
        return rt_op_err(errcode, errbuf, errsz, "BAD_ARG", "invalid unary args");
    RtUnaryOp uop;
    if (strcmp(op, "neg") == 0) uop = UOP_NEG;
    else if (strcmp(op, "abs") == 0) uop = UOP_ABS;
    else if (strcmp(op, "exp") == 0) uop = UOP_EXP;
    else if (strcmp(op, "log") == 0) uop = UOP_LOG;
    else if (strcmp(op, "sqrt") == 0) uop = UOP_SQRT;
    else if (strcmp(op, "rsqrt") == 0) uop = UOP_RSQRT;
    else if (strcmp(op, "tanh") == 0) uop = UOP_TANH;
    else if (strcmp(op, "sigmoid") == 0) uop = UOP_SIGMOID;
    else if (strcmp(op, "relu") == 0) uop = UOP_RELU;
    else if (strcmp(op, "silu") == 0) uop = UOP_SILU;
    else if (strcmp(op, "gelu") == 0) uop = UOP_GELU;
    else if (strcmp(op, "sin") == 0) uop = UOP_SIN;
    else if (strcmp(op, "cos") == 0) uop = UOP_COS;
    else return rt_op_err(errcode, errbuf, errsz, "BAD_OP", "unknown unary op");

    int slot = rt_alloc_slot_ex(st, in->dtype, in->numel, false, out_h, errbuf, errsz);
    if (slot < 0) return rt_op_err(errcode, NULL, 0, "ALLOC_FAIL", "");
    RtSlot *out = &st->slots[slot];
    int64_t n = in->numel;
    if (in->dtype == DT_F32) {
        const float * __restrict__ ip = (const float *)in->host_ptr;
        float * __restrict__ op_p = (float *)out->host_ptr;
        int64_t i = 0;
        switch (uop) {
            case UOP_RELU: {
#if defined(__AVX512F__)
                __m512 vzero = _mm512_setzero_ps();
                for (; i + 16 <= n; i += 16) {
                    __m512 vx = _mm512_loadu_ps(ip + i);
                    __mmask16 m = _mm512_cmp_ps_mask(vx, vzero, _CMP_NLE_US);
                    _mm512_storeu_ps(op_p + i, _mm512_mask_mov_ps(vzero, m, vx));
                }
#endif
                for (; i < n; ++i) {
                    float x = ip[i];
                    op_p[i] = isnan(x) ? x : (x > 0.0f ? x : 0.0f);
                }
                break;
            }
            case UOP_NEG: {
#if defined(__AVX512F__)
                __m512i vsign = _mm512_set1_epi32((int)0x80000000u);
                for (; i + 16 <= n; i += 16) {
                    __m512i vx = _mm512_loadu_si512((const void *)(ip + i));
                    _mm512_storeu_si512((void *)(op_p + i), _mm512_xor_si512(vx, vsign));
                }
#endif
                for (; i < n; ++i) op_p[i] = -ip[i];
                break;
            }
            case UOP_ABS: {
#if defined(__AVX512F__)
                __m512i vmask = _mm512_set1_epi32(0x7fffffff);
                for (; i + 16 <= n; i += 16) {
                    __m512i vx = _mm512_loadu_si512((const void *)(ip + i));
                    _mm512_storeu_si512((void *)(op_p + i), _mm512_and_si512(vx, vmask));
                }
#endif
                for (; i < n; ++i) op_p[i] = fabsf(ip[i]);
                break;
            }
            case UOP_SQRT: {
#if defined(__AVX512F__)
                for (; i + 16 <= n; i += 16) {
                    _mm512_storeu_ps(op_p + i, _mm512_sqrt_ps(_mm512_loadu_ps(ip + i)));
                }
#endif
                for (; i < n; ++i) op_p[i] = sqrtf(ip[i]);
                break;
            }
            case UOP_RSQRT: {
#if defined(__AVX512F__)
                __m512 vone = _mm512_set1_ps(1.0f);
                for (; i + 16 <= n; i += 16) {
                    _mm512_storeu_ps(op_p + i, _mm512_div_ps(vone, _mm512_sqrt_ps(_mm512_loadu_ps(ip + i))));
                }
#endif
                for (; i < n; ++i) op_p[i] = 1.0f / sqrtf(ip[i]);
                break;
            }
            case UOP_EXP: {
#if defined(__AVX512F__)
                __m512i vabs_mask = _mm512_set1_epi32(0x7fffffff);
                __m512 vlim = _mm512_set1_ps(87.0f);
                for (; i + 16 <= n; i += 16) {
                    __m512 vx = _mm512_loadu_ps(ip + i);
                    __m512 ax = _mm512_castsi512_ps(_mm512_and_si512(_mm512_castps_si512(vx), vabs_mask));
                    __mmask16 bad = _mm512_cmp_ps_mask(ax, vlim, _CMP_NLE_US);
                    if (__builtin_expect(bad == 0, 1)) {
                        _mm512_storeu_ps(op_p + i, rt_avx512_exp_ps(vx));
                    } else {
                        for (int64_t j = 0; j < 16; ++j) op_p[i + j] = expf(ip[i + j]);
                    }
                }
#endif
                for (; i < n; ++i) op_p[i] = expf(ip[i]);
                break;
            }
            case UOP_LOG:
                for (i = 0; i < n; ++i) op_p[i] = logf(ip[i]);
                break;
            case UOP_TANH: {
#if defined(__AVX512F__)
                __m512i vabs_mask = _mm512_set1_epi32(0x7fffffff);
                __m512i vsign_mask = _mm512_set1_epi32((int)0x80000000u);
                __m512 vlim = _mm512_set1_ps(10.0f);
                __m512 vtiny = _mm512_set1_ps(1.0e-3f);
                __m512 vm2 = _mm512_set1_ps(-2.0f);
                __m512 vone = _mm512_set1_ps(1.0f);
                __m512 vm_third = _mm512_set1_ps(-1.0f / 3.0f);
                for (; i + 16 <= n; i += 16) {
                    __m512 vx = _mm512_loadu_ps(ip + i);
                    __m512i vxi = _mm512_castps_si512(vx);
                    __m512 ax = _mm512_castsi512_ps(_mm512_and_si512(vxi, vabs_mask));
                    __mmask16 bad = _mm512_cmp_ps_mask(ax, vlim, _CMP_NLE_US);
                    if (__builtin_expect(bad == 0, 1)) {
                        __m512 e = rt_avx512_exp_ps(_mm512_mul_ps(vm2, ax));
                        __m512 t = _mm512_div_ps(_mm512_sub_ps(vone, e), _mm512_add_ps(vone, e));
                        __m512 res = _mm512_castsi512_ps(_mm512_or_si512(_mm512_castps_si512(t),
                                                                         _mm512_and_si512(vxi, vsign_mask)));
                        __mmask16 sm = _mm512_cmp_ps_mask(ax, vtiny, _CMP_LT_OQ);
                        if (__builtin_expect(sm != 0, 0)) {
                            __m512 x2 = _mm512_mul_ps(vx, vx);
                            __m512 poly = _mm512_add_ps(vx, _mm512_mul_ps(_mm512_mul_ps(vx, x2), vm_third));
                            res = _mm512_mask_mov_ps(res, sm, poly);
                        }
                        _mm512_storeu_ps(op_p + i, res);
                    } else {
                        for (int64_t j = 0; j < 16; ++j) op_p[i + j] = tanhf(ip[i + j]);
                    }
                }
#endif
                for (; i < n; ++i) op_p[i] = tanhf(ip[i]);
                break;
            }
            case UOP_SIGMOID: {
#if defined(__AVX512F__)
                __m512i vabs_mask = _mm512_set1_epi32(0x7fffffff);
                __m512 vlim = _mm512_set1_ps(87.0f);
                __m512 vzero = _mm512_setzero_ps();
                __m512 vone = _mm512_set1_ps(1.0f);
                __m512 vm1 = _mm512_set1_ps(-1.0f);
                for (; i + 16 <= n; i += 16) {
                    __m512 vx = _mm512_loadu_ps(ip + i);
                    __m512 ax = _mm512_castsi512_ps(_mm512_and_si512(_mm512_castps_si512(vx), vabs_mask));
                    __mmask16 bad = _mm512_cmp_ps_mask(ax, vlim, _CMP_NLE_US);
                    if (__builtin_expect(bad == 0, 1)) {
                        __m512 e = rt_avx512_exp_ps(_mm512_mul_ps(vm1, ax));
                        __m512 inv = _mm512_div_ps(vone, _mm512_add_ps(vone, e));
                        __mmask16 neg = _mm512_cmp_ps_mask(vx, vzero, _CMP_LT_OQ);
                        __m512 res = _mm512_mask_mov_ps(inv, neg, _mm512_mul_ps(e, inv));
                        _mm512_storeu_ps(op_p + i, res);
                    } else {
                        for (int64_t j = 0; j < 16; ++j) {
                            float x = ip[i + j];
                            op_p[i + j] = x >= 0.0f ? (1.0f / (1.0f + expf(-x))) : (expf(x) / (1.0f + expf(x)));
                        }
                    }
                }
#endif
                for (; i < n; ++i) {
                    float x = ip[i];
                    op_p[i] = x >= 0.0f ? (1.0f / (1.0f + expf(-x))) : (expf(x) / (1.0f + expf(x)));
                }
                break;
            }
            case UOP_SILU: {
#if defined(__AVX512F__)
                __m512i vabs_mask = _mm512_set1_epi32(0x7fffffff);
                __m512 vlim = _mm512_set1_ps(87.0f);
                __m512 vzero = _mm512_setzero_ps();
                __m512 vone = _mm512_set1_ps(1.0f);
                __m512 vm1 = _mm512_set1_ps(-1.0f);
                for (; i + 16 <= n; i += 16) {
                    __m512 vx = _mm512_loadu_ps(ip + i);
                    __m512 ax = _mm512_castsi512_ps(_mm512_and_si512(_mm512_castps_si512(vx), vabs_mask));
                    __mmask16 bad = _mm512_cmp_ps_mask(ax, vlim, _CMP_NLE_US);
                    if (__builtin_expect(bad == 0, 1)) {
                        __m512 e = rt_avx512_exp_ps(_mm512_mul_ps(vm1, ax));
                        __m512 inv = _mm512_div_ps(vone, _mm512_add_ps(vone, e));
                        __mmask16 neg = _mm512_cmp_ps_mask(vx, vzero, _CMP_LT_OQ);
                        __m512 s = _mm512_mask_mov_ps(inv, neg, _mm512_mul_ps(e, inv));
                        _mm512_storeu_ps(op_p + i, _mm512_mul_ps(vx, s));
                    } else {
                        for (int64_t j = 0; j < 16; ++j) {
                            float x = ip[i + j];
                            float s = x >= 0.0f ? (1.0f / (1.0f + expf(-x))) : (expf(x) / (1.0f + expf(x)));
                            op_p[i + j] = x * s;
                        }
                    }
                }
#endif
                for (; i < n; ++i) {
                    float x = ip[i];
                    float s = x >= 0.0f ? (1.0f / (1.0f + expf(-x))) : (expf(x) / (1.0f + expf(x)));
                    op_p[i] = x * s;
                }
                break;
            }
            case UOP_GELU: {
                static const float INV_SQRT2_F = 0.7071067811865475f;
#if defined(__AVX512F__)
                __m512i vabs_mask = _mm512_set1_epi32(0x7fffffff);
                __m512 vlim = _mm512_set1_ps(12.0f);
                __m512 vzero = _mm512_setzero_ps();
                __m512 vhalf = _mm512_set1_ps(0.5f);
                __m512 vone = _mm512_set1_ps(1.0f);
                __m512 vtwo = _mm512_set1_ps(2.0f);
                __m512 vm1 = _mm512_set1_ps(-1.0f);
                __m512 vinv_s2 = _mm512_set1_ps(INV_SQRT2_F);
                __m512 vp = _mm512_set1_ps(0.3275911f);
                __m512 va1 = _mm512_set1_ps(0.254829592f);
                __m512 va2 = _mm512_set1_ps(-0.284496736f);
                __m512 va3 = _mm512_set1_ps(1.421413741f);
                __m512 va4 = _mm512_set1_ps(-1.453152027f);
                __m512 va5 = _mm512_set1_ps(1.061405429f);
                for (; i + 16 <= n; i += 16) {
                    __m512 vx = _mm512_loadu_ps(ip + i);
                    __m512 ax = _mm512_castsi512_ps(_mm512_and_si512(_mm512_castps_si512(vx), vabs_mask));
                    __mmask16 bad = _mm512_cmp_ps_mask(ax, vlim, _CMP_NLE_US);
                    if (__builtin_expect(bad == 0, 1)) {
                        __m512 y = _mm512_mul_ps(ax, vinv_s2);
                        __m512 t = _mm512_div_ps(vone, _mm512_add_ps(vone, _mm512_mul_ps(vp, y)));
                        __m512 poly = _mm512_add_ps(_mm512_mul_ps(va5, t), va4);
                        poly = _mm512_add_ps(_mm512_mul_ps(poly, t), va3);
                        poly = _mm512_add_ps(_mm512_mul_ps(poly, t), va2);
                        poly = _mm512_add_ps(_mm512_mul_ps(poly, t), va1);
                        poly = _mm512_mul_ps(poly, t);
                        __m512 erfc_y = _mm512_mul_ps(poly, rt_avx512_exp_ps(_mm512_mul_ps(vm1, _mm512_mul_ps(y, y))));
                        __mmask16 neg = _mm512_cmp_ps_mask(vx, vzero, _CMP_LT_OQ);
                        __m512 factor = _mm512_mask_mov_ps(_mm512_sub_ps(vtwo, erfc_y), neg, erfc_y);
                        _mm512_storeu_ps(op_p + i, _mm512_mul_ps(_mm512_mul_ps(vhalf, vx), factor));
                    } else {
                        for (int64_t j = 0; j < 16; ++j) {
                            float x = ip[i + j];
                            op_p[i + j] = (x < -2.0f) ? (0.5f * x * erfcf(-x * INV_SQRT2_F))
                                                      : (0.5f * x * (1.0f + erff(x * INV_SQRT2_F)));
                        }
                    }
                }
#endif
                for (; i < n; ++i) {
                    float x = ip[i];
                    op_p[i] = (x < -2.0f) ? (0.5f * x * erfcf(-x * INV_SQRT2_F))
                                          : (0.5f * x * (1.0f + erff(x * INV_SQRT2_F)));
                }
                break;
            }
            case UOP_SIN:
                for (i = 0; i < n; ++i) op_p[i] = sinf(ip[i]);
                break;
            case UOP_COS:
                for (i = 0; i < n; ++i) op_p[i] = cosf(ip[i]);
                break;
        }
    } else if (in->dtype == DT_F64) {
        const double * __restrict__ ip = (const double *)in->host_ptr;
        double * __restrict__ op_p = (double *)out->host_ptr;
        int64_t i = 0;
#if defined(__AVX512F__)
        if (uop == UOP_RELU) {
            __m512d vzero = _mm512_setzero_pd();
            for (; i + 8 <= n; i += 8) {
                __m512d vx = _mm512_loadu_pd(ip + i);
                __mmask8 m = _mm512_cmp_pd_mask(vx, vzero, _CMP_NLE_US);
                _mm512_storeu_pd(op_p + i, _mm512_mask_mov_pd(vzero, m, vx));
            }
        } else if (uop == UOP_SQRT) {
            for (; i + 8 <= n; i += 8) {
                _mm512_storeu_pd(op_p + i, _mm512_sqrt_pd(_mm512_loadu_pd(ip + i)));
            }
        } else if (uop == UOP_RSQRT) {
            __m512d vone = _mm512_set1_pd(1.0);
            for (; i + 8 <= n; i += 8) {
                _mm512_storeu_pd(op_p + i, _mm512_div_pd(vone, _mm512_sqrt_pd(_mm512_loadu_pd(ip + i))));
            }
        }
#endif
        for (; i < n; ++i) op_p[i] = rt_eval_unary_f64(uop, ip[i]);
    } else if (in->dtype == DT_F16) {
        const uint16_t *ip = (const uint16_t *)in->host_ptr;
        uint16_t *op_p = (uint16_t *)out->host_ptr;
        for (int64_t i = 0; i < n; ++i)
            op_p[i] = rt_f32_to_f16((float)rt_eval_unary_f64(uop, (double)rt_f16_to_f32(ip[i])));
    } else if (in->dtype == DT_BF16) {
        const uint16_t *ip = (const uint16_t *)in->host_ptr;
        uint16_t *op_p = (uint16_t *)out->host_ptr;
        for (int64_t i = 0; i < n; ++i)
            op_p[i] = rt_f32_to_bf16((float)rt_eval_unary_f64(uop, (double)rt_bf16_to_f32(ip[i])));
    } else {
        for (int64_t i = 0; i < n; ++i) rt_set_f64(out, i, rt_eval_unary_f64(uop, rt_get_f64(in, i)));
    }
    return true;
}

/* 4. Elementwise binary */
typedef enum {
    BOP_ADD, BOP_SUB, BOP_MUL, BOP_DIV, BOP_POW, BOP_MAX, BOP_MIN,
    BOP_EQ, BOP_NE, BOP_LT, BOP_LE, BOP_GT, BOP_GE
} RtBinaryOp;

static bool rt_op_ew_binary(RtState *st, const char *op, const RtSlot *a, const RtSlot *b,
                            uint64_t *out_h, char *errcode, char *errbuf, size_t errsz) {
    if (st->is_cuda || (a && a->is_cuda) || (b && b->is_cuda))
        return rt_op_err(errcode, errbuf, errsz, "ERR_INVALID_ARG", "CPU op not supported on CUDA backend");
    if (!op || !a || !b || !rt_is_std_dtype(a->dtype))
        return rt_op_err(errcode, errbuf, errsz, "BAD_ARG", "invalid binary args");
    if (a->dtype != b->dtype)
        return rt_op_err(errcode, errbuf, errsz, "BAD_DTYPE", "binary dtype mismatch");
    if (!(a->numel == b->numel || (a->numel == 1 && b->numel > 0) || (b->numel == 1 && a->numel > 0)))
        return rt_op_err(errcode, errbuf, errsz, "SHAPE_MISMATCH", "binary numel mismatch");

    RtBinaryOp bop;
    if (strcmp(op, "add") == 0) bop = BOP_ADD;
    else if (strcmp(op, "sub") == 0) bop = BOP_SUB;
    else if (strcmp(op, "mul") == 0) bop = BOP_MUL;
    else if (strcmp(op, "div") == 0) bop = BOP_DIV;
    else if (strcmp(op, "pow") == 0) bop = BOP_POW;
    else if (strcmp(op, "max") == 0) bop = BOP_MAX;
    else if (strcmp(op, "min") == 0) bop = BOP_MIN;
    else if (strcmp(op, "eq") == 0) bop = BOP_EQ;
    else if (strcmp(op, "ne") == 0) bop = BOP_NE;
    else if (strcmp(op, "lt") == 0) bop = BOP_LT;
    else if (strcmp(op, "le") == 0) bop = BOP_LE;
    else if (strcmp(op, "gt") == 0) bop = BOP_GT;
    else if (strcmp(op, "ge") == 0) bop = BOP_GE;
    else return rt_op_err(errcode, errbuf, errsz, "BAD_OP", "unknown binary op");

    bool is_cmp = (bop >= BOP_EQ);
    RtDtype out_dt = is_cmp ? DT_BOOL : a->dtype;
    int64_t n = a->numel > b->numel ? a->numel : b->numel;
    int64_t sa = (a->numel == 1) ? 0 : 1;
    int64_t sb = (b->numel == 1) ? 0 : 1;

    int slot = rt_alloc_slot_ex(st, out_dt, n, false, out_h, errbuf, errsz);
    if (slot < 0) return rt_op_err(errcode, NULL, 0, "ALLOC_FAIL", "");
    RtSlot *out = &st->slots[slot];

    if (a->dtype == DT_F32) {
        const float *ap = (const float *)a->host_ptr;
        const float *bp = (const float *)b->host_ptr;
        if (is_cmp) {
            uint8_t *op_p = (uint8_t *)out->host_ptr;
            for (int64_t i = 0; i < n; ++i) {
                float x = ap[i * sa], y = bp[i * sb];
                bool r = (bop == BOP_EQ) ? (x == y) : (bop == BOP_NE) ? (x != y) :
                         (bop == BOP_LT) ? (x < y)  : (bop == BOP_LE) ? (x <= y) :
                         (bop == BOP_GT) ? (x > y)  : (x >= y);
                op_p[i] = (uint8_t)(r ? 1 : 0);
            }
        } else if (sa == 1 && sb == 1) {
            const float * __restrict__ rap = ap;
            const float * __restrict__ rbp = bp;
            float * __restrict__ op_p = (float *)out->host_ptr;
            int64_t i = 0;
            switch (bop) {
                case BOP_ADD:
#if defined(__AVX512F__)
                    for (; i + 16 <= n; i += 16)
                        _mm512_storeu_ps(op_p + i, _mm512_add_ps(_mm512_loadu_ps(rap + i), _mm512_loadu_ps(rbp + i)));
#endif
                    for (; i < n; ++i) op_p[i] = rap[i] + rbp[i];
                    break;
                case BOP_SUB:
#if defined(__AVX512F__)
                    for (; i + 16 <= n; i += 16)
                        _mm512_storeu_ps(op_p + i, _mm512_sub_ps(_mm512_loadu_ps(rap + i), _mm512_loadu_ps(rbp + i)));
#endif
                    for (; i < n; ++i) op_p[i] = rap[i] - rbp[i];
                    break;
                case BOP_MUL:
#if defined(__AVX512F__)
                    for (; i + 16 <= n; i += 16)
                        _mm512_storeu_ps(op_p + i, _mm512_mul_ps(_mm512_loadu_ps(rap + i), _mm512_loadu_ps(rbp + i)));
#endif
                    for (; i < n; ++i) op_p[i] = rap[i] * rbp[i];
                    break;
                case BOP_DIV:
#if defined(__AVX512F__)
                    for (; i + 16 <= n; i += 16)
                        _mm512_storeu_ps(op_p + i, _mm512_div_ps(_mm512_loadu_ps(rap + i), _mm512_loadu_ps(rbp + i)));
#endif
                    for (; i < n; ++i) op_p[i] = rap[i] / rbp[i];
                    break;
                case BOP_POW:
                    for (; i < n; ++i) op_p[i] = powf(rap[i], rbp[i]);
                    break;
                case BOP_MAX:
                    for (; i < n; ++i) op_p[i] = rt_max_f32(rap[i], rbp[i]);
                    break;
                case BOP_MIN:
                    for (; i < n; ++i) op_p[i] = rt_min_f32(rap[i], rbp[i]);
                    break;
                default: break;
            }
        } else if (sa == 1 && sb == 0) {
            const float * __restrict__ rap = ap;
            float y = bp[0];
            float * __restrict__ op_p = (float *)out->host_ptr;
            int64_t i = 0;
            switch (bop) {
                case BOP_ADD: {
#if defined(__AVX512F__)
                    __m512 vy = _mm512_set1_ps(y);
                    for (; i + 16 <= n; i += 16) _mm512_storeu_ps(op_p + i, _mm512_add_ps(_mm512_loadu_ps(rap + i), vy));
#endif
                    for (; i < n; ++i) op_p[i] = rap[i] + y;
                    break;
                }
                case BOP_SUB: {
#if defined(__AVX512F__)
                    __m512 vy = _mm512_set1_ps(y);
                    for (; i + 16 <= n; i += 16) _mm512_storeu_ps(op_p + i, _mm512_sub_ps(_mm512_loadu_ps(rap + i), vy));
#endif
                    for (; i < n; ++i) op_p[i] = rap[i] - y;
                    break;
                }
                case BOP_MUL: {
#if defined(__AVX512F__)
                    __m512 vy = _mm512_set1_ps(y);
                    for (; i + 16 <= n; i += 16) _mm512_storeu_ps(op_p + i, _mm512_mul_ps(_mm512_loadu_ps(rap + i), vy));
#endif
                    for (; i < n; ++i) op_p[i] = rap[i] * y;
                    break;
                }
                case BOP_DIV: {
#if defined(__AVX512F__)
                    __m512 vy = _mm512_set1_ps(y);
                    for (; i + 16 <= n; i += 16) _mm512_storeu_ps(op_p + i, _mm512_div_ps(_mm512_loadu_ps(rap + i), vy));
#endif
                    for (; i < n; ++i) op_p[i] = rap[i] / y;
                    break;
                }
                case BOP_POW:
                    for (; i < n; ++i) op_p[i] = powf(rap[i], y);
                    break;
                case BOP_MAX:
                    for (; i < n; ++i) op_p[i] = rt_max_f32(rap[i], y);
                    break;
                case BOP_MIN:
                    for (; i < n; ++i) op_p[i] = rt_min_f32(rap[i], y);
                    break;
                default: break;
            }
        } else if (sa == 0 && sb == 1) {
            float x = ap[0];
            const float * __restrict__ rbp = bp;
            float * __restrict__ op_p = (float *)out->host_ptr;
            int64_t i = 0;
            switch (bop) {
                case BOP_ADD: {
#if defined(__AVX512F__)
                    __m512 vx = _mm512_set1_ps(x);
                    for (; i + 16 <= n; i += 16) _mm512_storeu_ps(op_p + i, _mm512_add_ps(vx, _mm512_loadu_ps(rbp + i)));
#endif
                    for (; i < n; ++i) op_p[i] = x + rbp[i];
                    break;
                }
                case BOP_SUB: {
#if defined(__AVX512F__)
                    __m512 vx = _mm512_set1_ps(x);
                    for (; i + 16 <= n; i += 16) _mm512_storeu_ps(op_p + i, _mm512_sub_ps(vx, _mm512_loadu_ps(rbp + i)));
#endif
                    for (; i < n; ++i) op_p[i] = x - rbp[i];
                    break;
                }
                case BOP_MUL: {
#if defined(__AVX512F__)
                    __m512 vx = _mm512_set1_ps(x);
                    for (; i + 16 <= n; i += 16) _mm512_storeu_ps(op_p + i, _mm512_mul_ps(vx, _mm512_loadu_ps(rbp + i)));
#endif
                    for (; i < n; ++i) op_p[i] = x * rbp[i];
                    break;
                }
                case BOP_DIV: {
#if defined(__AVX512F__)
                    __m512 vx = _mm512_set1_ps(x);
                    for (; i + 16 <= n; i += 16) _mm512_storeu_ps(op_p + i, _mm512_div_ps(vx, _mm512_loadu_ps(rbp + i)));
#endif
                    for (; i < n; ++i) op_p[i] = x / rbp[i];
                    break;
                }
                case BOP_POW:
                    for (; i < n; ++i) op_p[i] = powf(x, rbp[i]);
                    break;
                case BOP_MAX:
                    for (; i < n; ++i) op_p[i] = rt_max_f32(x, rbp[i]);
                    break;
                case BOP_MIN:
                    for (; i < n; ++i) op_p[i] = rt_min_f32(x, rbp[i]);
                    break;
                default: break;
            }
        } else if (bop <= BOP_DIV) {
            /* Specialize scalar broadcasting before the loop so each column
             * is independent and the compiler can vectorize it. */
            float * __restrict__ op_p = (float *)out->host_ptr;
            if (sa == 0) {
                float scalar = ap[0];
                switch (bop) {
                    case BOP_ADD: for (int64_t i = 0; i < n; ++i) op_p[i] = scalar + bp[i]; break;
                    case BOP_SUB: for (int64_t i = 0; i < n; ++i) op_p[i] = scalar - bp[i]; break;
                    case BOP_MUL: for (int64_t i = 0; i < n; ++i) op_p[i] = scalar * bp[i]; break;
                    case BOP_DIV: for (int64_t i = 0; i < n; ++i) op_p[i] = scalar / bp[i]; break;
                    default: break;
                }
            } else {
                float scalar = bp[0];
                switch (bop) {
                    case BOP_ADD: for (int64_t i = 0; i < n; ++i) op_p[i] = ap[i] + scalar; break;
                    case BOP_SUB: for (int64_t i = 0; i < n; ++i) op_p[i] = ap[i] - scalar; break;
                    case BOP_MUL: for (int64_t i = 0; i < n; ++i) op_p[i] = ap[i] * scalar; break;
                    case BOP_DIV: for (int64_t i = 0; i < n; ++i) op_p[i] = ap[i] / scalar; break;
                    default: break;
                }
            }
        } else {
            float * __restrict__ op_p = (float *)out->host_ptr;
            for (int64_t i = 0; i < n; ++i) {
                float x = ap[0], y = bp[0];
                switch (bop) {
                    case BOP_POW: op_p[i] = powf(x, y); break;
                    case BOP_MAX: op_p[i] = rt_max_f32(x, y); break;
                    case BOP_MIN: op_p[i] = rt_min_f32(x, y); break;
                    default: break;
                }
            }
        }
    } else if (a->dtype == DT_F64) {
        const double *ap = (const double *)a->host_ptr;
        const double *bp = (const double *)b->host_ptr;
        if (is_cmp) {
            uint8_t *op_p = (uint8_t *)out->host_ptr;
            for (int64_t i = 0; i < n; ++i) {
                double x = ap[i * sa], y = bp[i * sb];
                bool r = (bop == BOP_EQ) ? (x == y) : (bop == BOP_NE) ? (x != y) :
                         (bop == BOP_LT) ? (x < y)  : (bop == BOP_LE) ? (x <= y) :
                         (bop == BOP_GT) ? (x > y)  : (x >= y);
                op_p[i] = (uint8_t)(r ? 1 : 0);
            }
        } else if (sa == 1 && sb == 1) {
            const double * __restrict__ rap = ap;
            const double * __restrict__ rbp = bp;
            double * __restrict__ op_p = (double *)out->host_ptr;
            int64_t i = 0;
            switch (bop) {
                case BOP_ADD:
#if defined(__AVX512F__)
                    for (; i + 8 <= n; i += 8)
                        _mm512_storeu_pd(op_p + i, _mm512_add_pd(_mm512_loadu_pd(rap + i), _mm512_loadu_pd(rbp + i)));
#endif
                    for (; i < n; ++i) op_p[i] = rap[i] + rbp[i];
                    break;
                case BOP_SUB:
#if defined(__AVX512F__)
                    for (; i + 8 <= n; i += 8)
                        _mm512_storeu_pd(op_p + i, _mm512_sub_pd(_mm512_loadu_pd(rap + i), _mm512_loadu_pd(rbp + i)));
#endif
                    for (; i < n; ++i) op_p[i] = rap[i] - rbp[i];
                    break;
                case BOP_MUL:
#if defined(__AVX512F__)
                    for (; i + 8 <= n; i += 8)
                        _mm512_storeu_pd(op_p + i, _mm512_mul_pd(_mm512_loadu_pd(rap + i), _mm512_loadu_pd(rbp + i)));
#endif
                    for (; i < n; ++i) op_p[i] = rap[i] * rbp[i];
                    break;
                case BOP_DIV:
#if defined(__AVX512F__)
                    for (; i + 8 <= n; i += 8)
                        _mm512_storeu_pd(op_p + i, _mm512_div_pd(_mm512_loadu_pd(rap + i), _mm512_loadu_pd(rbp + i)));
#endif
                    for (; i < n; ++i) op_p[i] = rap[i] / rbp[i];
                    break;
                case BOP_POW:
                    for (; i < n; ++i) op_p[i] = pow(rap[i], rbp[i]);
                    break;
                case BOP_MAX:
                    for (; i < n; ++i) op_p[i] = rt_max_f64(rap[i], rbp[i]);
                    break;
                case BOP_MIN:
                    for (; i < n; ++i) op_p[i] = rt_min_f64(rap[i], rbp[i]);
                    break;
                default: break;
            }
        } else {
            double *op_p = (double *)out->host_ptr;
            for (int64_t i = 0; i < n; ++i) {
                double x = ap[i * sa], y = bp[i * sb];
                switch (bop) {
                    case BOP_ADD: op_p[i] = x + y; break;
                    case BOP_SUB: op_p[i] = x - y; break;
                    case BOP_MUL: op_p[i] = x * y; break;
                    case BOP_DIV: op_p[i] = x / y; break;
                    case BOP_POW: op_p[i] = pow(x, y); break;
                    case BOP_MAX: op_p[i] = rt_max_f64(x, y); break;
                    case BOP_MIN: op_p[i] = rt_min_f64(x, y); break;
                    default: break;
                }
            }
        }
    } else if (a->dtype == DT_F16 || a->dtype == DT_BF16) {
        const uint16_t *ap = (const uint16_t *)a->host_ptr;
        const uint16_t *bp = (const uint16_t *)b->host_ptr;
        bool is_f16 = (a->dtype == DT_F16);
        if (is_cmp) {
            uint8_t *op_p = (uint8_t *)out->host_ptr;
            for (int64_t i = 0; i < n; ++i) {
                float x = is_f16 ? rt_f16_to_f32(ap[i * sa]) : rt_bf16_to_f32(ap[i * sa]);
                float y = is_f16 ? rt_f16_to_f32(bp[i * sb]) : rt_bf16_to_f32(bp[i * sb]);
                bool r = (bop == BOP_EQ) ? (x == y) : (bop == BOP_NE) ? (x != y) :
                         (bop == BOP_LT) ? (x < y)  : (bop == BOP_LE) ? (x <= y) :
                         (bop == BOP_GT) ? (x > y)  : (x >= y);
                op_p[i] = (uint8_t)(r ? 1 : 0);
            }
        } else {
            uint16_t *op_p = (uint16_t *)out->host_ptr;
            for (int64_t i = 0; i < n; ++i) {
                float x = is_f16 ? rt_f16_to_f32(ap[i * sa]) : rt_bf16_to_f32(ap[i * sa]);
                float y = is_f16 ? rt_f16_to_f32(bp[i * sb]) : rt_bf16_to_f32(bp[i * sb]);
                float r = 0.0f;
                switch (bop) {
                    case BOP_ADD: r = x + y; break;
                    case BOP_SUB: r = x - y; break;
                    case BOP_MUL: r = x * y; break;
                    case BOP_DIV: r = x / y; break;
                    case BOP_POW: r = powf(x, y); break;
                    case BOP_MAX: r = rt_max_f32(x, y); break;
                    case BOP_MIN: r = rt_min_f32(x, y); break;
                    default: break;
                }
                op_p[i] = is_f16 ? rt_f32_to_f16(r) : rt_f32_to_bf16(r);
            }
        }
    } else if (a->dtype == DT_U32 || a->dtype == DT_U64 || a->dtype == DT_BOOL || a->dtype == DT_U8) {
        for (int64_t i = 0; i < n; ++i) {
            uint64_t x = rt_get_u64(a, i * sa), y = rt_get_u64(b, i * sb);
            if (is_cmp) {
                bool r = (bop == BOP_EQ) ? (x == y) : (bop == BOP_NE) ? (x != y) :
                         (bop == BOP_LT) ? (x < y)  : (bop == BOP_LE) ? (x <= y) :
                         (bop == BOP_GT) ? (x > y)  : (x >= y);
                ((uint8_t *)out->host_ptr)[i] = (uint8_t)(r ? 1 : 0);
            } else {
                uint64_t r = 0;
                if (bop == BOP_DIV && y == 0) {
                    rt_free_slot_idx(st, slot); *out_h = 0;
                    return rt_op_err(errcode, errbuf, errsz, "DIV_ZERO", "integer division by zero");
                }
                switch (bop) {
                    case BOP_ADD: r = x + y; break;
                    case BOP_SUB: r = x - y; break;
                    case BOP_MUL: r = x * y; break;
                    case BOP_DIV: r = x / y; break;
                    case BOP_POW: r = rt_f64_to_u64(pow((double)x, (double)y)); break;
                    case BOP_MAX: r = x > y ? x : y; break;
                    case BOP_MIN: r = x < y ? x : y; break;
                    default: break;
                }
                rt_set_u64(out, i, r);
            }
        }
    } else { /* DT_I32, DT_I64 */
        for (int64_t i = 0; i < n; ++i) {
            int64_t x = rt_get_i64(a, i * sa), y = rt_get_i64(b, i * sb);
            if (is_cmp) {
                bool r = (bop == BOP_EQ) ? (x == y) : (bop == BOP_NE) ? (x != y) :
                         (bop == BOP_LT) ? (x < y)  : (bop == BOP_LE) ? (x <= y) :
                         (bop == BOP_GT) ? (x > y)  : (x >= y);
                ((uint8_t *)out->host_ptr)[i] = (uint8_t)(r ? 1 : 0);
            } else {
                int64_t r = 0;
                if (bop == BOP_DIV && y == 0) {
                    rt_free_slot_idx(st, slot); *out_h = 0;
                    return rt_op_err(errcode, errbuf, errsz, "DIV_ZERO", "integer division by zero");
                }
                switch (bop) {
                    case BOP_ADD: r = (int64_t)((uint64_t)x + (uint64_t)y); break;
                    case BOP_SUB: r = (int64_t)((uint64_t)x - (uint64_t)y); break;
                    case BOP_MUL: r = (int64_t)((uint64_t)x * (uint64_t)y); break;
                    case BOP_DIV: r = (x == INT64_MIN && y == -1) ? INT64_MIN : (x / y); break;
                    case BOP_POW: r = rt_f64_to_i64(pow((double)x, (double)y)); break;
                    case BOP_MAX: r = x > y ? x : y; break;
                    case BOP_MIN: r = x < y ? x : y; break;
                    default: break;
                }
                rt_set_i64(out, i, r);
            }
        }
    }
    return true;
}

/* 5. Elementwise ternary where */
static bool rt_op_ew_ternary_where(RtState *st, const RtSlot *cond, const RtSlot *a, const RtSlot *b,
                                   uint64_t *out_h, char *errcode, char *errbuf, size_t errsz) {
    if (st->is_cuda || (cond && cond->is_cuda) || (a && a->is_cuda) || (b && b->is_cuda))
        return rt_op_err(errcode, errbuf, errsz, "ERR_INVALID_ARG", "CPU op not supported on CUDA backend");
    if (!cond || !a || !b || !rt_is_std_dtype(cond->dtype) || !rt_is_std_dtype(a->dtype))
        return rt_op_err(errcode, errbuf, errsz, "BAD_ARG", "invalid where args");
    if (a->dtype != b->dtype)
        return rt_op_err(errcode, errbuf, errsz, "BAD_DTYPE", "where dtype mismatch");
    int64_t n = cond->numel;
    if (a->numel > n) n = a->numel;
    if (b->numel > n) n = b->numel;
    bool ok = (cond->numel == n || (cond->numel == 1 && n > 0)) &&
              (a->numel == n || (a->numel == 1 && n > 0)) &&
              (b->numel == n || (b->numel == 1 && n > 0));
    if (!ok) return rt_op_err(errcode, errbuf, errsz, "SHAPE_MISMATCH", "where broadcast mismatch");

    int slot = rt_alloc_slot_ex(st, a->dtype, n, false, out_h, errbuf, errsz);
    if (slot < 0) return rt_op_err(errcode, NULL, 0, "ALLOC_FAIL", "");
    RtSlot *out = &st->slots[slot];

    int64_t sc = (cond->numel == 1) ? 0 : 1;
    int64_t sa = (a->numel == 1) ? 0 : 1;
    int64_t sb = (b->numel == 1) ? 0 : 1;
    if (cond->dtype == DT_BOOL && a->dtype == DT_F32) {
        const uint8_t *cp = (const uint8_t *)cond->host_ptr;
        const float *ap = (const float *)a->host_ptr;
        const float *bp = (const float *)b->host_ptr;
        float *op_p = (float *)out->host_ptr;
        for (int64_t i = 0; i < n; ++i) {
            op_p[i] = cp[i * sc] ? ap[i * sa] : bp[i * sb];
        }
        return true;
    }
    size_t esz = rt_dtype_size(a->dtype);
    const uint8_t *ap = (const uint8_t *)a->host_ptr;
    const uint8_t *bp = (const uint8_t *)b->host_ptr;
    uint8_t *op_p = (uint8_t *)out->host_ptr;
    bool cond_is_float = (cond->dtype == DT_F32 || cond->dtype == DT_F64 ||
                          cond->dtype == DT_F16 || cond->dtype == DT_BF16);

    for (int64_t i = 0; i < n; ++i) {
        bool c = cond_is_float ? (rt_get_f64(cond, i * sc) != 0.0) : (rt_get_u64(cond, i * sc) != 0);
        const uint8_t *src = c ? (ap + (size_t)(i * sa) * esz) : (bp + (size_t)(i * sb) * esz);
        memcpy(op_p + (size_t)i * esz, src, esz);
    }
    return true;
}

/* 6. Cast */
static bool rt_op_cast(RtState *st, RtDtype dst_dt, const RtSlot *in, uint64_t *out_h,
                       char *errcode, char *errbuf, size_t errsz) {
    if (st->is_cuda || (in && in->is_cuda))
        return rt_op_err(errcode, errbuf, errsz, "ERR_INVALID_ARG", "CPU op not supported on CUDA backend");
    if (!in || !rt_is_std_dtype(in->dtype) || !rt_is_std_dtype(dst_dt))
        return rt_op_err(errcode, errbuf, errsz, "BAD_DTYPE", "invalid cast dtype");
    int slot = rt_alloc_slot_ex(st, dst_dt, in->numel, false, out_h, errbuf, errsz);
    if (slot < 0) return rt_op_err(errcode, NULL, 0, "ALLOC_FAIL", "");
    RtSlot *out = &st->slots[slot];
    int64_t n = in->numel;
    if (in->dtype == dst_dt) {
        if (out->nbytes > 0) memcpy(out->host_ptr, in->host_ptr, out->nbytes);
    } else if (in->dtype == DT_F32 && dst_dt == DT_F64) {
        const float *ip = (const float *)in->host_ptr;
        double *op_p = (double *)out->host_ptr;
        int64_t i = 0;
#if defined(__AVX512F__)
        for (; i + 8 <= n; i += 8)
            _mm512_storeu_pd(op_p + i, _mm512_cvtps_pd(_mm256_loadu_ps(ip + i)));
#endif
        for (; i < n; ++i) op_p[i] = (double)ip[i];
    } else if (in->dtype == DT_F64 && dst_dt == DT_F32) {
        const double *ip = (const double *)in->host_ptr;
        float *op_p = (float *)out->host_ptr;
        int64_t i = 0;
#if defined(__AVX512F__)
        for (; i + 8 <= n; i += 8)
            _mm256_storeu_ps(op_p + i, _mm512_cvtpd_ps(_mm512_loadu_pd(ip + i)));
#endif
        for (; i < n; ++i) op_p[i] = (float)ip[i];
    } else if (in->dtype == DT_F16 && dst_dt == DT_F32) {
        const uint16_t *ip = (const uint16_t *)in->host_ptr;
        float *op_p = (float *)out->host_ptr;
        int64_t i = 0;
#if defined(__AVX512F__) && defined(__F16C__)
        for (; i + 16 <= n; i += 16)
            _mm512_storeu_ps(op_p + i, _mm512_cvtph_ps(_mm256_loadu_si256((const __m256i *)(const void *)(ip + i))));
#elif defined(__AVX2__) && defined(__F16C__)
        for (; i + 8 <= n; i += 8)
            _mm256_storeu_ps(op_p + i, _mm256_cvtph_ps(_mm_loadu_si128((const __m128i *)(const void *)(ip + i))));
#endif
        for (; i < n; ++i) op_p[i] = rt_f16_to_f32(ip[i]);
    } else if (in->dtype == DT_F32 && dst_dt == DT_F16) {
        const float *ip = (const float *)in->host_ptr;
        uint16_t *op_p = (uint16_t *)out->host_ptr;
        int64_t i = 0;
#if defined(__AVX512F__) && defined(__F16C__)
        for (; i + 16 <= n; i += 16)
            _mm256_storeu_si256((__m256i *)(void *)(op_p + i),
                                _mm512_cvtps_ph(_mm512_loadu_ps(ip + i), _MM_FROUND_TO_NEAREST_INT | _MM_FROUND_NO_EXC));
#elif defined(__AVX2__) && defined(__F16C__)
        for (; i + 8 <= n; i += 8)
            _mm_storeu_si128((__m128i *)(void *)(op_p + i),
                             _mm256_cvtps_ph(_mm256_loadu_ps(ip + i), _MM_FROUND_TO_NEAREST_INT | _MM_FROUND_NO_EXC));
#endif
        for (; i < n; ++i) op_p[i] = rt_f32_to_f16(ip[i]);
    } else if (in->dtype == DT_BF16 && dst_dt == DT_F32) {
        const uint16_t *ip = (const uint16_t *)in->host_ptr;
        float *op_p = (float *)out->host_ptr;
        int64_t i = 0;
#if defined(__AVX512F__)
        for (; i + 16 <= n; i += 16) {
            __m512i u32 = _mm512_slli_epi32(_mm512_cvtepu16_epi32(_mm256_loadu_si256((const __m256i *)(const void *)(ip + i))), 16);
            _mm512_storeu_ps(op_p + i, _mm512_castsi512_ps(u32));
        }
#endif
        for (; i < n; ++i) op_p[i] = rt_bf16_to_f32(ip[i]);
    } else if (in->dtype == DT_F32 && dst_dt == DT_BF16) {
        const float *ip = (const float *)in->host_ptr;
        uint16_t *op_p = (uint16_t *)out->host_ptr;
        for (int64_t i = 0; i < n; ++i) op_p[i] = rt_f32_to_bf16(ip[i]);
    } else if (in->dtype == DT_F16 && dst_dt == DT_BF16) {
        const uint16_t *ip = (const uint16_t *)in->host_ptr;
        uint16_t *op_p = (uint16_t *)out->host_ptr;
        for (int64_t i = 0; i < n; ++i) op_p[i] = rt_f32_to_bf16(rt_f16_to_f32(ip[i]));
    } else if (in->dtype == DT_BF16 && dst_dt == DT_F16) {
        const uint16_t *ip = (const uint16_t *)in->host_ptr;
        uint16_t *op_p = (uint16_t *)out->host_ptr;
        for (int64_t i = 0; i < n; ++i) op_p[i] = rt_f32_to_f16(rt_bf16_to_f32(ip[i]));
    } else if (in->dtype == DT_U64) {
        for (int64_t i = 0; i < n; ++i) rt_set_u64(out, i, rt_get_u64(in, i));
    } else if (in->dtype == DT_I64) {
        for (int64_t i = 0; i < n; ++i) rt_set_i64(out, i, rt_get_i64(in, i));
    } else {
        for (int64_t i = 0; i < n; ++i) rt_set_f64(out, i, rt_get_f64(in, i));
    }
    return true;
}

/* 7. Copy strided */
static inline void rt_fill_row_u32(uint32_t * __restrict__ dst, int64_t n, uint32_t v) {
    int64_t i = 0;
#if defined(__AVX512F__)
    __m512i vv = _mm512_set1_epi32((int)v);
    for (; i + 16 <= n; i += 16) _mm512_storeu_si512((void *)(dst + i), vv);
#elif defined(__AVX2__)
    __m256i vv = _mm256_set1_epi32((int)v);
    for (; i + 8 <= n; i += 8) _mm256_storeu_si256((__m256i *)(void *)(dst + i), vv);
#endif
    for (; i < n; ++i) dst[i] = v;
}

static inline void rt_fill_row_u64(uint64_t * __restrict__ dst, int64_t n, uint64_t v) {
    int64_t i = 0;
#if defined(__AVX512F__)
    __m512i vv = _mm512_set1_epi64((long long)v);
    for (; i + 8 <= n; i += 8) _mm512_storeu_si512((void *)(dst + i), vv);
#endif
    for (; i < n; ++i) dst[i] = v;
}

static bool rt_op_copy_strided(RtState *st, const RtSlot *in, int rank, int64_t in_off,
                               const int64_t *shape, const int64_t *in_strides,
                               int64_t out_numel, int64_t out_off, const int64_t *out_strides,
                               uint64_t *out_h, char *errcode, char *errbuf, size_t errsz) {
    if (st->is_cuda || (in && in->is_cuda))
        return rt_op_err(errcode, errbuf, errsz, "ERR_INVALID_ARG", "CPU op not supported on CUDA backend");
    if (!in || rank < 1 || rank > 8 || !shape || !in_strides || !out_strides || out_numel < 0)
        return rt_op_err(errcode, errbuf, errsz, "BAD_ARG", "invalid copy_strided args");
    for (int d = 0; d < rank; ++d) {
        if (shape[d] < 0)
            return rt_op_err(errcode, errbuf, errsz, "BAD_ARG", "negative shape dim");
    }
    int64_t total = 1;
    for (int d = 0; d < rank; ++d) {
        if (shape[d] == 0) { total = 0; break; }
        if (__builtin_mul_overflow(total, shape[d], &total))
            return rt_op_err(errcode, errbuf, errsz, "BAD_ARG", "shape overflow");
    }
    if (total > out_numel)
        return rt_op_err(errcode, errbuf, errsz, "BAD_ARG", "copy_strided shape exceeds out_numel");
    if (total == 0) {
        int slot = rt_alloc_slot(st, in->dtype, out_numel, out_h, errbuf, errsz);
        if (slot < 0) return rt_op_err(errcode, NULL, 0, "ALLOC_FAIL", "");
        return true;
    }

    /* Upfront O(rank) exact min/max bounds proof eliminates per-element overflow checks. */
    int64_t in_min = in_off, in_max = in_off;
    int64_t out_min = out_off, out_max = out_off;
    for (int d = 0; d < rank; ++d) {
        int64_t span = shape[d] - 1;
        if (span > 0) {
            int64_t idelta = 0, odelta = 0;
            if (__builtin_mul_overflow(span, in_strides[d], &idelta) ||
                __builtin_mul_overflow(span, out_strides[d], &odelta)) {
                return rt_op_err(errcode, errbuf, errsz, "OOB", "copy_strided index overflow");
            }
            if (idelta >= 0) {
                if (__builtin_add_overflow(in_max, idelta, &in_max))
                    return rt_op_err(errcode, errbuf, errsz, "OOB", "copy_strided index overflow");
            } else {
                if (__builtin_add_overflow(in_min, idelta, &in_min))
                    return rt_op_err(errcode, errbuf, errsz, "OOB", "copy_strided index overflow");
            }
            if (odelta >= 0) {
                if (__builtin_add_overflow(out_max, odelta, &out_max))
                    return rt_op_err(errcode, errbuf, errsz, "OOB", "copy_strided index overflow");
            } else {
                if (__builtin_add_overflow(out_min, odelta, &out_min))
                    return rt_op_err(errcode, errbuf, errsz, "OOB", "copy_strided index overflow");
            }
        }
    }
    if (in_min < 0 || in_max >= in->numel || out_min < 0 || out_max >= out_numel) {
        return rt_op_err(errcode, errbuf, errsz, "OOB", "copy_strided index out of bounds");
    }

    bool in_contig = true, out_contig = true;
    int64_t expect_stride = 1;
    for (int d = rank - 1; d >= 0; --d) {
        if (shape[d] > 1) {
            if (in_strides[d] != expect_stride) in_contig = false;
            if (out_strides[d] != expect_stride) out_contig = false;
            expect_stride *= shape[d];
        }
    }
    bool full_overwrite = (out_contig && out_off == 0 && total == out_numel);
    int slot = rt_alloc_slot_ex(st, in->dtype, out_numel, !full_overwrite, out_h, errbuf, errsz);
    if (slot < 0) return rt_op_err(errcode, NULL, 0, "ALLOC_FAIL", "");
    RtSlot *out = &st->slots[slot];

    size_t esz = rt_dtype_size(in->dtype);
    const uint8_t *ip = (const uint8_t *)in->host_ptr;
    uint8_t *op_p = (uint8_t *)out->host_ptr;

    /* Fast path 1: fully contiguous bulk copy */
    if (in_contig && out_contig) {
        memcpy(op_p + (size_t)out_off * esz, ip + (size_t)in_off * esz, (size_t)total * esz);
        return true;
    }

    int64_t inner_len = shape[rank - 1];
    int64_t outer_total = total / inner_len;
    int64_t in_s_last = in_strides[rank - 1];
    int64_t out_s_last = out_strides[rank - 1];

    /* Fast path 2: inner contiguous row memcpy */
    if (in_s_last == 1 && out_s_last == 1) {
        size_t row_bytes = (size_t)inner_len * esz;
        if (rank == 2) {
            int64_t s0 = in_strides[0], d0 = out_strides[0];
            for (int64_t r = 0; r < outer_total; ++r) {
                memcpy(op_p + (size_t)(out_off + r * d0) * esz,
                       ip + (size_t)(in_off + r * s0) * esz, row_bytes);
            }
            return true;
        }
        int64_t coord[8] = {0};
        int64_t si = in_off, di = out_off;
        for (int64_t step = 0; step < outer_total; ++step) {
            memcpy(op_p + (size_t)di * esz, ip + (size_t)si * esz, row_bytes);
            for (int d = rank - 2; d >= 0; --d) {
                coord[d]++;
                si += in_strides[d];
                di += out_strides[d];
                if (coord[d] < shape[d]) break;
                si -= coord[d] * in_strides[d];
                di -= coord[d] * out_strides[d];
                coord[d] = 0;
            }
        }
        return true;
    }

    /* Fast path 3: inner broadcast (in_s_last == 0, out_s_last == 1) */
    if (in_s_last == 0 && out_s_last == 1) {
        int64_t coord[8] = {0};
        int64_t si = in_off, di = out_off;
        for (int64_t step = 0; step < outer_total; ++step) {
            if (esz == 4) {
                uint32_t v = ((const uint32_t *)ip)[si];
                rt_fill_row_u32(((uint32_t *)op_p) + di, inner_len, v);
            } else if (esz == 8) {
                uint64_t v = ((const uint64_t *)ip)[si];
                rt_fill_row_u64(((uint64_t *)op_p) + di, inner_len, v);
            } else if (esz == 2) {
                uint16_t v = ((const uint16_t *)ip)[si];
                uint16_t *dst = ((uint16_t *)op_p) + di;
                for (int64_t j = 0; j < inner_len; ++j) dst[j] = v;
            } else {
                memset(op_p + (size_t)di, ip[si], (size_t)inner_len);
            }
            for (int d = rank - 2; d >= 0; --d) {
                coord[d]++;
                si += in_strides[d];
                di += out_strides[d];
                if (coord[d] < shape[d]) break;
                si -= coord[d] * in_strides[d];
                di -= coord[d] * out_strides[d];
                coord[d] = 0;
            }
        }
        return true;
    }

    /* Fast path 4: 2D / batched-2D 32-bit cache-tiled transpose */
    if (esz == 4 && rank >= 2 && out_s_last == 1 && in_strides[rank - 2] == 1 && in_s_last > 1) {
        int64_t rows = shape[rank - 2];
        int64_t cols = inner_len;
        int64_t out_row_s = out_strides[rank - 2];
        int64_t batch_total = outer_total / rows;
        const uint32_t *uip = (const uint32_t *)ip;
        uint32_t *uop = (uint32_t *)op_p;
        int64_t coord[8] = {0};
        int64_t b_si = in_off, b_di = out_off;
        for (int64_t b = 0; b < batch_total; ++b) {
            const uint32_t *src_b = uip + b_si;
            uint32_t *dst_b = uop + b_di;
            for (int64_t r0 = 0; r0 < rows; r0 += 8) {
                int64_t r1 = (r0 + 8 < rows) ? (r0 + 8) : rows;
                for (int64_t c0 = 0; c0 < cols; c0 += 8) {
                    int64_t c1 = (c0 + 8 < cols) ? (c0 + 8) : cols;
                    for (int64_t r = r0; r < r1; ++r) {
                        uint32_t *dr = dst_b + r * out_row_s;
                        const uint32_t *sr = src_b + r;
                        for (int64_t c = c0; c < c1; ++c) {
                            dr[c] = sr[c * in_s_last];
                        }
                    }
                }
            }
            for (int d = rank - 3; d >= 0; --d) {
                coord[d]++;
                b_si += in_strides[d];
                b_di += out_strides[d];
                if (coord[d] < shape[d]) break;
                b_si -= coord[d] * in_strides[d];
                b_di -= coord[d] * out_strides[d];
                coord[d] = 0;
            }
        }
        return true;
    }

    /* Fast path 5: contiguous output inner dim with arbitrary strided input */
    if (out_s_last == 1) {
        int64_t coord[8] = {0};
        int64_t si = in_off, di = out_off;
        if (esz == 4) {
            const uint32_t *uip = (const uint32_t *)ip;
            uint32_t *uop = (uint32_t *)op_p;
            for (int64_t step = 0; step < outer_total; ++step) {
                uint32_t * __restrict__ dst = uop + di;
                const uint32_t *src = uip + si;
                for (int64_t j = 0; j < inner_len; ++j) dst[j] = src[j * in_s_last];
                for (int d = rank - 2; d >= 0; --d) {
                    coord[d]++;
                    si += in_strides[d];
                    di += out_strides[d];
                    if (coord[d] < shape[d]) break;
                    si -= coord[d] * in_strides[d];
                    di -= coord[d] * out_strides[d];
                    coord[d] = 0;
                }
            }
            return true;
        }
        if (esz == 8) {
            const uint64_t *uip = (const uint64_t *)ip;
            uint64_t *uop = (uint64_t *)op_p;
            for (int64_t step = 0; step < outer_total; ++step) {
                uint64_t * __restrict__ dst = uop + di;
                const uint64_t *src = uip + si;
                for (int64_t j = 0; j < inner_len; ++j) dst[j] = src[j * in_s_last];
                for (int d = rank - 2; d >= 0; --d) {
                    coord[d]++;
                    si += in_strides[d];
                    di += out_strides[d];
                    if (coord[d] < shape[d]) break;
                    si -= coord[d] * in_strides[d];
                    di -= coord[d] * out_strides[d];
                    coord[d] = 0;
                }
            }
            return true;
        }
        if (esz == 2) {
            const uint16_t *uip = (const uint16_t *)ip;
            uint16_t *uop = (uint16_t *)op_p;
            for (int64_t step = 0; step < outer_total; ++step) {
                uint16_t * __restrict__ dst = uop + di;
                const uint16_t *src = uip + si;
                for (int64_t j = 0; j < inner_len; ++j) dst[j] = src[j * in_s_last];
                for (int d = rank - 2; d >= 0; --d) {
                    coord[d]++;
                    si += in_strides[d];
                    di += out_strides[d];
                    if (coord[d] < shape[d]) break;
                    si -= coord[d] * in_strides[d];
                    di -= coord[d] * out_strides[d];
                    coord[d] = 0;
                }
            }
            return true;
        }
        for (int64_t step = 0; step < outer_total; ++step) {
            uint8_t * __restrict__ dst = op_p + di;
            const uint8_t *src = ip + si;
            for (int64_t j = 0; j < inner_len; ++j) dst[j] = src[j * in_s_last];
            for (int d = rank - 2; d >= 0; --d) {
                coord[d]++;
                si += in_strides[d];
                di += out_strides[d];
                if (coord[d] < shape[d]) break;
                si -= coord[d] * in_strides[d];
                di -= coord[d] * out_strides[d];
                coord[d] = 0;
            }
        }
        return true;
    }

    /* Fast path 6: general arbitrary input & output strides (bounds already proven) */
    int64_t coord[8] = {0};
    int64_t si = in_off, di = out_off;
    for (int64_t step = 0; step < outer_total; ++step) {
        if (esz == 4) {
            const uint32_t *src = ((const uint32_t *)ip) + si;
            uint32_t *dst = ((uint32_t *)op_p) + di;
            for (int64_t j = 0; j < inner_len; ++j) dst[j * out_s_last] = src[j * in_s_last];
        } else if (esz == 8) {
            const uint64_t *src = ((const uint64_t *)ip) + si;
            uint64_t *dst = ((uint64_t *)op_p) + di;
            for (int64_t j = 0; j < inner_len; ++j) dst[j * out_s_last] = src[j * in_s_last];
        } else if (esz == 2) {
            const uint16_t *src = ((const uint16_t *)ip) + si;
            uint16_t *dst = ((uint16_t *)op_p) + di;
            for (int64_t j = 0; j < inner_len; ++j) dst[j * out_s_last] = src[j * in_s_last];
        } else {
            const uint8_t *src = ip + si;
            uint8_t *dst = op_p + di;
            for (int64_t j = 0; j < inner_len; ++j) dst[j * out_s_last] = src[j * in_s_last];
        }
        for (int d = rank - 2; d >= 0; --d) {
            coord[d]++;
            si += in_strides[d];
            di += out_strides[d];
            if (coord[d] < shape[d]) break;
            si -= coord[d] * in_strides[d];
            di -= coord[d] * out_strides[d];
            coord[d] = 0;
        }
    }
    return true;
}

/* Append two packed axis slices per outer row without padded temporaries.
 * Copy bytes, not floating values, so signed zeros and NaN payloads survive. */
static bool rt_op_concat2(RtState *st, const RtSlot *a, const RtSlot *b,
                          int64_t rows, int64_t a_cols, int64_t b_cols,
                          uint64_t *out_h, char *errcode, char *errbuf, size_t errsz) {
    if (!a || !b || a->dtype != b->dtype || rows < 0 || a_cols < 0 || b_cols < 0)
        return rt_op_err(errcode, errbuf, errsz, "BAD_ARG", "invalid concat2 args");
    if (st->is_cuda || a->is_cuda || b->is_cuda)
        return rt_op_err(errcode, errbuf, errsz, "ERR_NO_CUDA", "CONCAT2 is CPU-only");
    int64_t an, bn, total;
    if (__builtin_mul_overflow(rows, a_cols, &an) ||
        __builtin_mul_overflow(rows, b_cols, &bn) ||
        __builtin_add_overflow(an, bn, &total) || an != a->numel || bn != b->numel)
        return rt_op_err(errcode, errbuf, errsz, "SHAPE_MISMATCH", "concat2 numel mismatch");

    int slot = rt_alloc_slot(st, a->dtype, total, out_h, errbuf, errsz);
    if (slot < 0) return rt_op_err(errcode, NULL, 0, "ALLOC_FAIL", "");
    if (total == 0) return true;
    uint8_t *dst = st->slots[slot].host_ptr;
    const uint8_t *src_a = a->host_ptr, *src_b = b->host_ptr;
    if (an == 0 || bn == 0) {
        const RtSlot *src = an != 0 ? a : b;
        memcpy(dst, src->host_ptr, src->nbytes);
    } else {
        size_t esz = rt_dtype_size(a->dtype);
        size_t ab = (size_t)a_cols * esz, bb = (size_t)b_cols * esz;
        for (int64_t i = 0; i < rows; ++i) {
            memcpy(dst, src_a, ab);
            memcpy(dst + ab, src_b, bb);
            dst += ab + bb;
            src_a += ab;
            src_b += bb;
        }
    }
    return true;
}

/* 8 & 9. GEMM and BMM */
#if defined(__AVX2__)
/* Transpose one full 8-by-8 panel from contiguous input rows. This is a
 * bitwise shuffle, independent of the accumulator's floating-point rules. */
static inline void rt_store_transpose8_f32(float *dst, int64_t ld, const __m256 r[8]) {
    __m256 a0 = _mm256_unpacklo_ps(r[0], r[1]);
    __m256 a1 = _mm256_unpackhi_ps(r[0], r[1]);
    __m256 a2 = _mm256_unpacklo_ps(r[2], r[3]);
    __m256 a3 = _mm256_unpackhi_ps(r[2], r[3]);
    __m256 a4 = _mm256_unpacklo_ps(r[4], r[5]);
    __m256 a5 = _mm256_unpackhi_ps(r[4], r[5]);
    __m256 a6 = _mm256_unpacklo_ps(r[6], r[7]);
    __m256 a7 = _mm256_unpackhi_ps(r[6], r[7]);
    __m256 b0 = _mm256_shuffle_ps(a0, a2, 0x44);
    __m256 b1 = _mm256_shuffle_ps(a0, a2, 0xee);
    __m256 b2 = _mm256_shuffle_ps(a1, a3, 0x44);
    __m256 b3 = _mm256_shuffle_ps(a1, a3, 0xee);
    __m256 b4 = _mm256_shuffle_ps(a4, a6, 0x44);
    __m256 b5 = _mm256_shuffle_ps(a4, a6, 0xee);
    __m256 b6 = _mm256_shuffle_ps(a5, a7, 0x44);
    __m256 b7 = _mm256_shuffle_ps(a5, a7, 0xee);
    _mm256_storeu_ps(dst + 0 * ld, _mm256_permute2f128_ps(b0, b4, 0x20));
    _mm256_storeu_ps(dst + 1 * ld, _mm256_permute2f128_ps(b1, b5, 0x20));
    _mm256_storeu_ps(dst + 2 * ld, _mm256_permute2f128_ps(b2, b6, 0x20));
    _mm256_storeu_ps(dst + 3 * ld, _mm256_permute2f128_ps(b3, b7, 0x20));
    _mm256_storeu_ps(dst + 4 * ld, _mm256_permute2f128_ps(b0, b4, 0x31));
    _mm256_storeu_ps(dst + 5 * ld, _mm256_permute2f128_ps(b1, b5, 0x31));
    _mm256_storeu_ps(dst + 6 * ld, _mm256_permute2f128_ps(b2, b6, 0x31));
    _mm256_storeu_ps(dst + 7 * ld, _mm256_permute2f128_ps(b3, b7, 0x31));
}

/* Pack strided input as contiguous transposed rows, without touching tile tails. */
static inline void rt_pack_transpose_f32(const float * __restrict__ src, int64_t ld,
                                         float * __restrict__ dst, int64_t rows, int64_t cols) {
    int64_t r = 0;
    for (; r + 8 <= rows; r += 8) {
        int64_t c = 0;
        for (; c + 8 <= cols; c += 8) {
            __m256 v[8];
            for (int i = 0; i < 8; ++i) v[i] = _mm256_loadu_ps(src + (r + i) * ld + c);
            rt_store_transpose8_f32(dst + c * rows + r, rows, v);
        }
        for (; c < cols; ++c)
            for (int i = 0; i < 8; ++i) dst[c * rows + r + i] = src[(r + i) * ld + c];
    }
    for (; r < rows; ++r)
        for (int64_t c = 0; c < cols; ++c) dst[c * rows + r] = src[r * ld + c];
}
#endif

#if defined(__AVX512F__)
static void rt_gemm_f32_kernel_avx512(const float * __restrict__ Ablk, int64_t lda,
                                      const float * __restrict__ Bblk, int64_t ldb,
                                      float * __restrict__ Cblk, int64_t ldc,
                                      int64_t mc, int64_t nc, int64_t kc) {
    int64_t i = 0;
    for (; i + 8 <= mc; i += 8) {
        const float *a0 = Ablk + (i + 0) * lda;
        const float *a1 = Ablk + (i + 1) * lda;
        const float *a2 = Ablk + (i + 2) * lda;
        const float *a3 = Ablk + (i + 3) * lda;
        const float *a4 = Ablk + (i + 4) * lda;
        const float *a5 = Ablk + (i + 5) * lda;
        const float *a6 = Ablk + (i + 6) * lda;
        const float *a7 = Ablk + (i + 7) * lda;
        float *c0 = Cblk + (i + 0) * ldc;
        float *c1 = Cblk + (i + 1) * ldc;
        float *c2 = Cblk + (i + 2) * ldc;
        float *c3 = Cblk + (i + 3) * ldc;
        float *c4 = Cblk + (i + 4) * ldc;
        float *c5 = Cblk + (i + 5) * ldc;
        float *c6 = Cblk + (i + 6) * ldc;
        float *c7 = Cblk + (i + 7) * ldc;
        int64_t j = 0;
        for (; j + 32 <= nc; j += 32) {
            __m512 r00 = _mm512_loadu_ps(c0 + j), r01 = _mm512_loadu_ps(c0 + j + 16);
            __m512 r10 = _mm512_loadu_ps(c1 + j), r11 = _mm512_loadu_ps(c1 + j + 16);
            __m512 r20 = _mm512_loadu_ps(c2 + j), r21 = _mm512_loadu_ps(c2 + j + 16);
            __m512 r30 = _mm512_loadu_ps(c3 + j), r31 = _mm512_loadu_ps(c3 + j + 16);
            __m512 r40 = _mm512_loadu_ps(c4 + j), r41 = _mm512_loadu_ps(c4 + j + 16);
            __m512 r50 = _mm512_loadu_ps(c5 + j), r51 = _mm512_loadu_ps(c5 + j + 16);
            __m512 r60 = _mm512_loadu_ps(c6 + j), r61 = _mm512_loadu_ps(c6 + j + 16);
            __m512 r70 = _mm512_loadu_ps(c7 + j), r71 = _mm512_loadu_ps(c7 + j + 16);
            for (int64_t k = 0; k < kc; ++k) {
                const float *bk = Bblk + k * ldb + j;
                __m512 vb0 = _mm512_loadu_ps(bk);
                __m512 vb1 = _mm512_loadu_ps(bk + 16);
                __m512 va0 = _mm512_set1_ps(a0[k]);
                r00 = _mm512_add_ps(r00, _mm512_mul_ps(va0, vb0));
                r01 = _mm512_add_ps(r01, _mm512_mul_ps(va0, vb1));
                __m512 va1 = _mm512_set1_ps(a1[k]);
                r10 = _mm512_add_ps(r10, _mm512_mul_ps(va1, vb0));
                r11 = _mm512_add_ps(r11, _mm512_mul_ps(va1, vb1));
                __m512 va2 = _mm512_set1_ps(a2[k]);
                r20 = _mm512_add_ps(r20, _mm512_mul_ps(va2, vb0));
                r21 = _mm512_add_ps(r21, _mm512_mul_ps(va2, vb1));
                __m512 va3 = _mm512_set1_ps(a3[k]);
                r30 = _mm512_add_ps(r30, _mm512_mul_ps(va3, vb0));
                r31 = _mm512_add_ps(r31, _mm512_mul_ps(va3, vb1));
                __m512 va4 = _mm512_set1_ps(a4[k]);
                r40 = _mm512_add_ps(r40, _mm512_mul_ps(va4, vb0));
                r41 = _mm512_add_ps(r41, _mm512_mul_ps(va4, vb1));
                __m512 va5 = _mm512_set1_ps(a5[k]);
                r50 = _mm512_add_ps(r50, _mm512_mul_ps(va5, vb0));
                r51 = _mm512_add_ps(r51, _mm512_mul_ps(va5, vb1));
                __m512 va6 = _mm512_set1_ps(a6[k]);
                r60 = _mm512_add_ps(r60, _mm512_mul_ps(va6, vb0));
                r61 = _mm512_add_ps(r61, _mm512_mul_ps(va6, vb1));
                __m512 va7 = _mm512_set1_ps(a7[k]);
                r70 = _mm512_add_ps(r70, _mm512_mul_ps(va7, vb0));
                r71 = _mm512_add_ps(r71, _mm512_mul_ps(va7, vb1));
            }
            _mm512_storeu_ps(c0 + j, r00); _mm512_storeu_ps(c0 + j + 16, r01);
            _mm512_storeu_ps(c1 + j, r10); _mm512_storeu_ps(c1 + j + 16, r11);
            _mm512_storeu_ps(c2 + j, r20); _mm512_storeu_ps(c2 + j + 16, r21);
            _mm512_storeu_ps(c3 + j, r30); _mm512_storeu_ps(c3 + j + 16, r31);
            _mm512_storeu_ps(c4 + j, r40); _mm512_storeu_ps(c4 + j + 16, r41);
            _mm512_storeu_ps(c5 + j, r50); _mm512_storeu_ps(c5 + j + 16, r51);
            _mm512_storeu_ps(c6 + j, r60); _mm512_storeu_ps(c6 + j + 16, r61);
            _mm512_storeu_ps(c7 + j, r70); _mm512_storeu_ps(c7 + j + 16, r71);
        }
        if (j + 16 <= nc) {
            __m512 r0 = _mm512_loadu_ps(c0 + j), r1 = _mm512_loadu_ps(c1 + j);
            __m512 r2 = _mm512_loadu_ps(c2 + j), r3 = _mm512_loadu_ps(c3 + j);
            __m512 r4 = _mm512_loadu_ps(c4 + j), r5 = _mm512_loadu_ps(c5 + j);
            __m512 r6 = _mm512_loadu_ps(c6 + j), r7 = _mm512_loadu_ps(c7 + j);
            for (int64_t k = 0; k < kc; ++k) {
                __m512 vb = _mm512_loadu_ps(Bblk + k * ldb + j);
                r0 = _mm512_add_ps(r0, _mm512_mul_ps(_mm512_set1_ps(a0[k]), vb));
                r1 = _mm512_add_ps(r1, _mm512_mul_ps(_mm512_set1_ps(a1[k]), vb));
                r2 = _mm512_add_ps(r2, _mm512_mul_ps(_mm512_set1_ps(a2[k]), vb));
                r3 = _mm512_add_ps(r3, _mm512_mul_ps(_mm512_set1_ps(a3[k]), vb));
                r4 = _mm512_add_ps(r4, _mm512_mul_ps(_mm512_set1_ps(a4[k]), vb));
                r5 = _mm512_add_ps(r5, _mm512_mul_ps(_mm512_set1_ps(a5[k]), vb));
                r6 = _mm512_add_ps(r6, _mm512_mul_ps(_mm512_set1_ps(a6[k]), vb));
                r7 = _mm512_add_ps(r7, _mm512_mul_ps(_mm512_set1_ps(a7[k]), vb));
            }
            _mm512_storeu_ps(c0 + j, r0); _mm512_storeu_ps(c1 + j, r1);
            _mm512_storeu_ps(c2 + j, r2); _mm512_storeu_ps(c3 + j, r3);
            _mm512_storeu_ps(c4 + j, r4); _mm512_storeu_ps(c5 + j, r5);
            _mm512_storeu_ps(c6 + j, r6); _mm512_storeu_ps(c7 + j, r7);
            j += 16;
        }
        if (j < nc) {
            __mmask16 m = (__mmask16)((1u << (unsigned)(nc - j)) - 1u);
            __m512 r0 = _mm512_maskz_loadu_ps(m, c0 + j), r1 = _mm512_maskz_loadu_ps(m, c1 + j);
            __m512 r2 = _mm512_maskz_loadu_ps(m, c2 + j), r3 = _mm512_maskz_loadu_ps(m, c3 + j);
            __m512 r4 = _mm512_maskz_loadu_ps(m, c4 + j), r5 = _mm512_maskz_loadu_ps(m, c5 + j);
            __m512 r6 = _mm512_maskz_loadu_ps(m, c6 + j), r7 = _mm512_maskz_loadu_ps(m, c7 + j);
            for (int64_t k = 0; k < kc; ++k) {
                __m512 vb = _mm512_maskz_loadu_ps(m, Bblk + k * ldb + j);
                r0 = _mm512_add_ps(r0, _mm512_mul_ps(_mm512_set1_ps(a0[k]), vb));
                r1 = _mm512_add_ps(r1, _mm512_mul_ps(_mm512_set1_ps(a1[k]), vb));
                r2 = _mm512_add_ps(r2, _mm512_mul_ps(_mm512_set1_ps(a2[k]), vb));
                r3 = _mm512_add_ps(r3, _mm512_mul_ps(_mm512_set1_ps(a3[k]), vb));
                r4 = _mm512_add_ps(r4, _mm512_mul_ps(_mm512_set1_ps(a4[k]), vb));
                r5 = _mm512_add_ps(r5, _mm512_mul_ps(_mm512_set1_ps(a5[k]), vb));
                r6 = _mm512_add_ps(r6, _mm512_mul_ps(_mm512_set1_ps(a6[k]), vb));
                r7 = _mm512_add_ps(r7, _mm512_mul_ps(_mm512_set1_ps(a7[k]), vb));
            }
            _mm512_mask_storeu_ps(c0 + j, m, r0); _mm512_mask_storeu_ps(c1 + j, m, r1);
            _mm512_mask_storeu_ps(c2 + j, m, r2); _mm512_mask_storeu_ps(c3 + j, m, r3);
            _mm512_mask_storeu_ps(c4 + j, m, r4); _mm512_mask_storeu_ps(c5 + j, m, r5);
            _mm512_mask_storeu_ps(c6 + j, m, r6); _mm512_mask_storeu_ps(c7 + j, m, r7);
        }
    }
    if (i + 4 <= mc) {
        const float *a0 = Ablk + (i + 0) * lda;
        const float *a1 = Ablk + (i + 1) * lda;
        const float *a2 = Ablk + (i + 2) * lda;
        const float *a3 = Ablk + (i + 3) * lda;
        float *c0 = Cblk + (i + 0) * ldc;
        float *c1 = Cblk + (i + 1) * ldc;
        float *c2 = Cblk + (i + 2) * ldc;
        float *c3 = Cblk + (i + 3) * ldc;
        int64_t j = 0;
        for (; j + 32 <= nc; j += 32) {
            __m512 r00 = _mm512_loadu_ps(c0 + j), r01 = _mm512_loadu_ps(c0 + j + 16);
            __m512 r10 = _mm512_loadu_ps(c1 + j), r11 = _mm512_loadu_ps(c1 + j + 16);
            __m512 r20 = _mm512_loadu_ps(c2 + j), r21 = _mm512_loadu_ps(c2 + j + 16);
            __m512 r30 = _mm512_loadu_ps(c3 + j), r31 = _mm512_loadu_ps(c3 + j + 16);
            for (int64_t k = 0; k < kc; ++k) {
                const float *bk = Bblk + k * ldb + j;
                __m512 vb0 = _mm512_loadu_ps(bk), vb1 = _mm512_loadu_ps(bk + 16);
                __m512 va0 = _mm512_set1_ps(a0[k]);
                r00 = _mm512_add_ps(r00, _mm512_mul_ps(va0, vb0));
                r01 = _mm512_add_ps(r01, _mm512_mul_ps(va0, vb1));
                __m512 va1 = _mm512_set1_ps(a1[k]);
                r10 = _mm512_add_ps(r10, _mm512_mul_ps(va1, vb0));
                r11 = _mm512_add_ps(r11, _mm512_mul_ps(va1, vb1));
                __m512 va2 = _mm512_set1_ps(a2[k]);
                r20 = _mm512_add_ps(r20, _mm512_mul_ps(va2, vb0));
                r21 = _mm512_add_ps(r21, _mm512_mul_ps(va2, vb1));
                __m512 va3 = _mm512_set1_ps(a3[k]);
                r30 = _mm512_add_ps(r30, _mm512_mul_ps(va3, vb0));
                r31 = _mm512_add_ps(r31, _mm512_mul_ps(va3, vb1));
            }
            _mm512_storeu_ps(c0 + j, r00); _mm512_storeu_ps(c0 + j + 16, r01);
            _mm512_storeu_ps(c1 + j, r10); _mm512_storeu_ps(c1 + j + 16, r11);
            _mm512_storeu_ps(c2 + j, r20); _mm512_storeu_ps(c2 + j + 16, r21);
            _mm512_storeu_ps(c3 + j, r30); _mm512_storeu_ps(c3 + j + 16, r31);
        }
        if (j + 16 <= nc) {
            __m512 r0 = _mm512_loadu_ps(c0 + j), r1 = _mm512_loadu_ps(c1 + j);
            __m512 r2 = _mm512_loadu_ps(c2 + j), r3 = _mm512_loadu_ps(c3 + j);
            for (int64_t k = 0; k < kc; ++k) {
                __m512 vb = _mm512_loadu_ps(Bblk + k * ldb + j);
                r0 = _mm512_add_ps(r0, _mm512_mul_ps(_mm512_set1_ps(a0[k]), vb));
                r1 = _mm512_add_ps(r1, _mm512_mul_ps(_mm512_set1_ps(a1[k]), vb));
                r2 = _mm512_add_ps(r2, _mm512_mul_ps(_mm512_set1_ps(a2[k]), vb));
                r3 = _mm512_add_ps(r3, _mm512_mul_ps(_mm512_set1_ps(a3[k]), vb));
            }
            _mm512_storeu_ps(c0 + j, r0); _mm512_storeu_ps(c1 + j, r1);
            _mm512_storeu_ps(c2 + j, r2); _mm512_storeu_ps(c3 + j, r3);
            j += 16;
        }
        if (j < nc) {
            __mmask16 m = (__mmask16)((1u << (unsigned)(nc - j)) - 1u);
            __m512 r0 = _mm512_maskz_loadu_ps(m, c0 + j), r1 = _mm512_maskz_loadu_ps(m, c1 + j);
            __m512 r2 = _mm512_maskz_loadu_ps(m, c2 + j), r3 = _mm512_maskz_loadu_ps(m, c3 + j);
            for (int64_t k = 0; k < kc; ++k) {
                __m512 vb = _mm512_maskz_loadu_ps(m, Bblk + k * ldb + j);
                r0 = _mm512_add_ps(r0, _mm512_mul_ps(_mm512_set1_ps(a0[k]), vb));
                r1 = _mm512_add_ps(r1, _mm512_mul_ps(_mm512_set1_ps(a1[k]), vb));
                r2 = _mm512_add_ps(r2, _mm512_mul_ps(_mm512_set1_ps(a2[k]), vb));
                r3 = _mm512_add_ps(r3, _mm512_mul_ps(_mm512_set1_ps(a3[k]), vb));
            }
            _mm512_mask_storeu_ps(c0 + j, m, r0); _mm512_mask_storeu_ps(c1 + j, m, r1);
            _mm512_mask_storeu_ps(c2 + j, m, r2); _mm512_mask_storeu_ps(c3 + j, m, r3);
        }
        i += 4;
    }
    for (; i < mc; ++i) {
        const float *ai = Ablk + i * lda;
        float *ci = Cblk + i * ldc;
        int64_t j = 0;
        for (; j + 32 <= nc; j += 32) {
            __m512 r0 = _mm512_loadu_ps(ci + j), r1 = _mm512_loadu_ps(ci + j + 16);
            for (int64_t k = 0; k < kc; ++k) {
                const float *bk = Bblk + k * ldb + j;
                __m512 va = _mm512_set1_ps(ai[k]);
                r0 = _mm512_add_ps(r0, _mm512_mul_ps(va, _mm512_loadu_ps(bk)));
                r1 = _mm512_add_ps(r1, _mm512_mul_ps(va, _mm512_loadu_ps(bk + 16)));
            }
            _mm512_storeu_ps(ci + j, r0); _mm512_storeu_ps(ci + j + 16, r1);
        }
        if (j + 16 <= nc) {
            __m512 r0 = _mm512_loadu_ps(ci + j);
            for (int64_t k = 0; k < kc; ++k) {
                r0 = _mm512_add_ps(r0, _mm512_mul_ps(_mm512_set1_ps(ai[k]), _mm512_loadu_ps(Bblk + k * ldb + j)));
            }
            _mm512_storeu_ps(ci + j, r0);
            j += 16;
        }
        if (j < nc) {
            __mmask16 m = (__mmask16)((1u << (unsigned)(nc - j)) - 1u);
            __m512 r0 = _mm512_maskz_loadu_ps(m, ci + j);
            for (int64_t k = 0; k < kc; ++k) {
                r0 = _mm512_add_ps(r0, _mm512_mul_ps(_mm512_set1_ps(ai[k]), _mm512_maskz_loadu_ps(m, Bblk + k * ldb + j)));
            }
            _mm512_mask_storeu_ps(ci + j, m, r0);
        }
    }
}

/* Dedicated L1D-resident 32-column packed micro-panel kernel (64-byte aligned B, 2x K-unrolled). */
static void rt_gemm_f32_panel32_avx512(const float * __restrict__ Ablk, int64_t lda,
                                       const float * __restrict__ Bpack,
                                       float * __restrict__ Cblk, int64_t ldc,
                                       int64_t mc, int64_t kc) {
    int64_t i = 0;
    for (; i + 8 <= mc; i += 8) {
        const float *a0 = Ablk + (i + 0) * lda;
        const float *a1 = Ablk + (i + 1) * lda;
        const float *a2 = Ablk + (i + 2) * lda;
        const float *a3 = Ablk + (i + 3) * lda;
        const float *a4 = Ablk + (i + 4) * lda;
        const float *a5 = Ablk + (i + 5) * lda;
        const float *a6 = Ablk + (i + 6) * lda;
        const float *a7 = Ablk + (i + 7) * lda;
        float *c0 = Cblk + (i + 0) * ldc;
        float *c1 = Cblk + (i + 1) * ldc;
        float *c2 = Cblk + (i + 2) * ldc;
        float *c3 = Cblk + (i + 3) * ldc;
        float *c4 = Cblk + (i + 4) * ldc;
        float *c5 = Cblk + (i + 5) * ldc;
        float *c6 = Cblk + (i + 6) * ldc;
        float *c7 = Cblk + (i + 7) * ldc;
        __m512 r00 = _mm512_loadu_ps(c0), r01 = _mm512_loadu_ps(c0 + 16);
        __m512 r10 = _mm512_loadu_ps(c1), r11 = _mm512_loadu_ps(c1 + 16);
        __m512 r20 = _mm512_loadu_ps(c2), r21 = _mm512_loadu_ps(c2 + 16);
        __m512 r30 = _mm512_loadu_ps(c3), r31 = _mm512_loadu_ps(c3 + 16);
        __m512 r40 = _mm512_loadu_ps(c4), r41 = _mm512_loadu_ps(c4 + 16);
        __m512 r50 = _mm512_loadu_ps(c5), r51 = _mm512_loadu_ps(c5 + 16);
        __m512 r60 = _mm512_loadu_ps(c6), r61 = _mm512_loadu_ps(c6 + 16);
        __m512 r70 = _mm512_loadu_ps(c7), r71 = _mm512_loadu_ps(c7 + 16);
        const float *bk = Bpack;
        int64_t k = 0;
        for (; k + 2 <= kc; k += 2, bk += 64) {
            __m512 vb0 = _mm512_load_ps(bk);
            __m512 vb1 = _mm512_load_ps(bk + 16);
            __m512 va0 = _mm512_set1_ps(a0[k]);
            r00 = _mm512_add_ps(r00, _mm512_mul_ps(va0, vb0));
            r01 = _mm512_add_ps(r01, _mm512_mul_ps(va0, vb1));
            __m512 va1 = _mm512_set1_ps(a1[k]);
            r10 = _mm512_add_ps(r10, _mm512_mul_ps(va1, vb0));
            r11 = _mm512_add_ps(r11, _mm512_mul_ps(va1, vb1));
            __m512 va2 = _mm512_set1_ps(a2[k]);
            r20 = _mm512_add_ps(r20, _mm512_mul_ps(va2, vb0));
            r21 = _mm512_add_ps(r21, _mm512_mul_ps(va2, vb1));
            __m512 va3 = _mm512_set1_ps(a3[k]);
            r30 = _mm512_add_ps(r30, _mm512_mul_ps(va3, vb0));
            r31 = _mm512_add_ps(r31, _mm512_mul_ps(va3, vb1));
            __m512 va4 = _mm512_set1_ps(a4[k]);
            r40 = _mm512_add_ps(r40, _mm512_mul_ps(va4, vb0));
            r41 = _mm512_add_ps(r41, _mm512_mul_ps(va4, vb1));
            __m512 va5 = _mm512_set1_ps(a5[k]);
            r50 = _mm512_add_ps(r50, _mm512_mul_ps(va5, vb0));
            r51 = _mm512_add_ps(r51, _mm512_mul_ps(va5, vb1));
            __m512 va6 = _mm512_set1_ps(a6[k]);
            r60 = _mm512_add_ps(r60, _mm512_mul_ps(va6, vb0));
            r61 = _mm512_add_ps(r61, _mm512_mul_ps(va6, vb1));
            __m512 va7 = _mm512_set1_ps(a7[k]);
            r70 = _mm512_add_ps(r70, _mm512_mul_ps(va7, vb0));
            r71 = _mm512_add_ps(r71, _mm512_mul_ps(va7, vb1));

            vb0 = _mm512_load_ps(bk + 32);
            vb1 = _mm512_load_ps(bk + 48);
            va0 = _mm512_set1_ps(a0[k + 1]);
            r00 = _mm512_add_ps(r00, _mm512_mul_ps(va0, vb0));
            r01 = _mm512_add_ps(r01, _mm512_mul_ps(va0, vb1));
            va1 = _mm512_set1_ps(a1[k + 1]);
            r10 = _mm512_add_ps(r10, _mm512_mul_ps(va1, vb0));
            r11 = _mm512_add_ps(r11, _mm512_mul_ps(va1, vb1));
            va2 = _mm512_set1_ps(a2[k + 1]);
            r20 = _mm512_add_ps(r20, _mm512_mul_ps(va2, vb0));
            r21 = _mm512_add_ps(r21, _mm512_mul_ps(va2, vb1));
            va3 = _mm512_set1_ps(a3[k + 1]);
            r30 = _mm512_add_ps(r30, _mm512_mul_ps(va3, vb0));
            r31 = _mm512_add_ps(r31, _mm512_mul_ps(va3, vb1));
            va4 = _mm512_set1_ps(a4[k + 1]);
            r40 = _mm512_add_ps(r40, _mm512_mul_ps(va4, vb0));
            r41 = _mm512_add_ps(r41, _mm512_mul_ps(va4, vb1));
            va5 = _mm512_set1_ps(a5[k + 1]);
            r50 = _mm512_add_ps(r50, _mm512_mul_ps(va5, vb0));
            r51 = _mm512_add_ps(r51, _mm512_mul_ps(va5, vb1));
            va6 = _mm512_set1_ps(a6[k + 1]);
            r60 = _mm512_add_ps(r60, _mm512_mul_ps(va6, vb0));
            r61 = _mm512_add_ps(r61, _mm512_mul_ps(va6, vb1));
            va7 = _mm512_set1_ps(a7[k + 1]);
            r70 = _mm512_add_ps(r70, _mm512_mul_ps(va7, vb0));
            r71 = _mm512_add_ps(r71, _mm512_mul_ps(va7, vb1));
        }
        if (k < kc) {
            __m512 vb0 = _mm512_load_ps(bk);
            __m512 vb1 = _mm512_load_ps(bk + 16);
            __m512 va0 = _mm512_set1_ps(a0[k]);
            r00 = _mm512_add_ps(r00, _mm512_mul_ps(va0, vb0));
            r01 = _mm512_add_ps(r01, _mm512_mul_ps(va0, vb1));
            __m512 va1 = _mm512_set1_ps(a1[k]);
            r10 = _mm512_add_ps(r10, _mm512_mul_ps(va1, vb0));
            r11 = _mm512_add_ps(r11, _mm512_mul_ps(va1, vb1));
            __m512 va2 = _mm512_set1_ps(a2[k]);
            r20 = _mm512_add_ps(r20, _mm512_mul_ps(va2, vb0));
            r21 = _mm512_add_ps(r21, _mm512_mul_ps(va2, vb1));
            __m512 va3 = _mm512_set1_ps(a3[k]);
            r30 = _mm512_add_ps(r30, _mm512_mul_ps(va3, vb0));
            r31 = _mm512_add_ps(r31, _mm512_mul_ps(va3, vb1));
            __m512 va4 = _mm512_set1_ps(a4[k]);
            r40 = _mm512_add_ps(r40, _mm512_mul_ps(va4, vb0));
            r41 = _mm512_add_ps(r41, _mm512_mul_ps(va4, vb1));
            __m512 va5 = _mm512_set1_ps(a5[k]);
            r50 = _mm512_add_ps(r50, _mm512_mul_ps(va5, vb0));
            r51 = _mm512_add_ps(r51, _mm512_mul_ps(va5, vb1));
            __m512 va6 = _mm512_set1_ps(a6[k]);
            r60 = _mm512_add_ps(r60, _mm512_mul_ps(va6, vb0));
            r61 = _mm512_add_ps(r61, _mm512_mul_ps(va6, vb1));
            __m512 va7 = _mm512_set1_ps(a7[k]);
            r70 = _mm512_add_ps(r70, _mm512_mul_ps(va7, vb0));
            r71 = _mm512_add_ps(r71, _mm512_mul_ps(va7, vb1));
        }
        _mm512_storeu_ps(c0, r00); _mm512_storeu_ps(c0 + 16, r01);
        _mm512_storeu_ps(c1, r10); _mm512_storeu_ps(c1 + 16, r11);
        _mm512_storeu_ps(c2, r20); _mm512_storeu_ps(c2 + 16, r21);
        _mm512_storeu_ps(c3, r30); _mm512_storeu_ps(c3 + 16, r31);
        _mm512_storeu_ps(c4, r40); _mm512_storeu_ps(c4 + 16, r41);
        _mm512_storeu_ps(c5, r50); _mm512_storeu_ps(c5 + 16, r51);
        _mm512_storeu_ps(c6, r60); _mm512_storeu_ps(c6 + 16, r61);
        _mm512_storeu_ps(c7, r70); _mm512_storeu_ps(c7 + 16, r71);
    }
    if (i < mc) {
        rt_gemm_f32_kernel_avx512(Ablk + i * lda, lda, Bpack, 32, Cblk + i * ldc, ldc, mc - i, 32, kc);
    }
}

static void rt_gemm_f32_range(const float *A, const float *B, float *C,
                              int64_t M, int64_t N, int64_t K,
                              bool trans_a, bool trans_b,
                              int64_t m_start, int64_t m_end) {
    if (m_start >= m_end || N <= 0 || K <= 0) return;
    enum { MC = 64, KC = 128, NR = 32 };
    _Alignas(64) float packA[MC * KC];
    _Alignas(64) float packB[KC * NR];
    for (int64_t pc = 0; pc < K; pc += KC) {
        int64_t kc = (K - pc < KC) ? (K - pc) : KC;
        int64_t jc = 0;
        for (; jc + NR <= N; jc += NR) {
            if (!trans_b) {
                for (int64_t k = 0; k < kc; ++k) {
                    const float *src = B + (pc + k) * N + jc;
                    _mm512_store_ps(packB + k * NR, _mm512_loadu_ps(src));
                    _mm512_store_ps(packB + k * NR + 16, _mm512_loadu_ps(src + 16));
                }
            } else {
                for (int64_t k = 0; k < kc; ++k) {
                    float *dst = packB + k * NR;
                    for (int64_t j = 0; j < NR; ++j) {
                        dst[j] = B[(jc + j) * K + (pc + k)];
                    }
                }
            }
            for (int64_t ic = m_start; ic < m_end; ic += MC) {
                int64_t mc = (m_end - ic < MC) ? (m_end - ic) : MC;
                const float *Ablk;
                int64_t lda;
                if (!trans_a) {
                    Ablk = A + ic * K + pc;
                    lda = K;
                } else {
                    for (int64_t i = 0; i < mc; ++i) {
                        float *dst = packA + i * kc;
                        for (int64_t k = 0; k < kc; ++k) {
                            dst[k] = A[(pc + k) * M + (ic + i)];
                        }
                    }
                    Ablk = packA;
                    lda = kc;
                }
                rt_gemm_f32_panel32_avx512(Ablk, lda, packB, C + ic * N + jc, N, mc, kc);
            }
        }
        if (jc < N) {
            int64_t nc = N - jc;
            const float *Bblk;
            int64_t ldb;
            if (!trans_b) {
                Bblk = B + pc * N + jc;
                ldb = N;
            } else {
                for (int64_t k = 0; k < kc; ++k) {
                    float *dst = packB + k * nc;
                    for (int64_t j = 0; j < nc; ++j) {
                        dst[j] = B[(jc + j) * K + (pc + k)];
                    }
                }
                Bblk = packB;
                ldb = nc;
            }
            for (int64_t ic = m_start; ic < m_end; ic += MC) {
                int64_t mc = (m_end - ic < MC) ? (m_end - ic) : MC;
                const float *Ablk;
                int64_t lda;
                if (!trans_a) {
                    Ablk = A + ic * K + pc;
                    lda = K;
                } else {
                    for (int64_t i = 0; i < mc; ++i) {
                        float *dst = packA + i * kc;
                        for (int64_t k = 0; k < kc; ++k) {
                            dst[k] = A[(pc + k) * M + (ic + i)];
                        }
                    }
                    Ablk = packA;
                    lda = kc;
                }
                rt_gemm_f32_kernel_avx512(Ablk, lda, Bblk, ldb, C + ic * N + jc, N, mc, nc, kc);
            }
        }
    }
}

static void rt_gemm_f64_kernel_avx512(const double * __restrict__ Ablk, int64_t lda,
                                      const double * __restrict__ Bblk, int64_t ldb,
                                      double * __restrict__ Cblk, int64_t ldc,
                                      int64_t mc, int64_t nc, int64_t kc) {
    int64_t i = 0;
    for (; i + 8 <= mc; i += 8) {
        const double *a0 = Ablk + (i + 0) * lda, *a1 = Ablk + (i + 1) * lda;
        const double *a2 = Ablk + (i + 2) * lda, *a3 = Ablk + (i + 3) * lda;
        const double *a4 = Ablk + (i + 4) * lda, *a5 = Ablk + (i + 5) * lda;
        const double *a6 = Ablk + (i + 6) * lda, *a7 = Ablk + (i + 7) * lda;
        double *c0 = Cblk + (i + 0) * ldc, *c1 = Cblk + (i + 1) * ldc;
        double *c2 = Cblk + (i + 2) * ldc, *c3 = Cblk + (i + 3) * ldc;
        double *c4 = Cblk + (i + 4) * ldc, *c5 = Cblk + (i + 5) * ldc;
        double *c6 = Cblk + (i + 6) * ldc, *c7 = Cblk + (i + 7) * ldc;
        int64_t j = 0;
        for (; j + 16 <= nc; j += 16) {
            __m512d r00 = _mm512_loadu_pd(c0 + j), r01 = _mm512_loadu_pd(c0 + j + 8);
            __m512d r10 = _mm512_loadu_pd(c1 + j), r11 = _mm512_loadu_pd(c1 + j + 8);
            __m512d r20 = _mm512_loadu_pd(c2 + j), r21 = _mm512_loadu_pd(c2 + j + 8);
            __m512d r30 = _mm512_loadu_pd(c3 + j), r31 = _mm512_loadu_pd(c3 + j + 8);
            __m512d r40 = _mm512_loadu_pd(c4 + j), r41 = _mm512_loadu_pd(c4 + j + 8);
            __m512d r50 = _mm512_loadu_pd(c5 + j), r51 = _mm512_loadu_pd(c5 + j + 8);
            __m512d r60 = _mm512_loadu_pd(c6 + j), r61 = _mm512_loadu_pd(c6 + j + 8);
            __m512d r70 = _mm512_loadu_pd(c7 + j), r71 = _mm512_loadu_pd(c7 + j + 8);
            for (int64_t k = 0; k < kc; ++k) {
                const double *bk = Bblk + k * ldb + j;
                __m512d vb0 = _mm512_loadu_pd(bk), vb1 = _mm512_loadu_pd(bk + 8);
                __m512d va0 = _mm512_set1_pd(a0[k]);
                r00 = _mm512_add_pd(r00, _mm512_mul_pd(va0, vb0));
                r01 = _mm512_add_pd(r01, _mm512_mul_pd(va0, vb1));
                __m512d va1 = _mm512_set1_pd(a1[k]);
                r10 = _mm512_add_pd(r10, _mm512_mul_pd(va1, vb0));
                r11 = _mm512_add_pd(r11, _mm512_mul_pd(va1, vb1));
                __m512d va2 = _mm512_set1_pd(a2[k]);
                r20 = _mm512_add_pd(r20, _mm512_mul_pd(va2, vb0));
                r21 = _mm512_add_pd(r21, _mm512_mul_pd(va2, vb1));
                __m512d va3 = _mm512_set1_pd(a3[k]);
                r30 = _mm512_add_pd(r30, _mm512_mul_pd(va3, vb0));
                r31 = _mm512_add_pd(r31, _mm512_mul_pd(va3, vb1));
                __m512d va4 = _mm512_set1_pd(a4[k]);
                r40 = _mm512_add_pd(r40, _mm512_mul_pd(va4, vb0));
                r41 = _mm512_add_pd(r41, _mm512_mul_pd(va4, vb1));
                __m512d va5 = _mm512_set1_pd(a5[k]);
                r50 = _mm512_add_pd(r50, _mm512_mul_pd(va5, vb0));
                r51 = _mm512_add_pd(r51, _mm512_mul_pd(va5, vb1));
                __m512d va6 = _mm512_set1_pd(a6[k]);
                r60 = _mm512_add_pd(r60, _mm512_mul_pd(va6, vb0));
                r61 = _mm512_add_pd(r61, _mm512_mul_pd(va6, vb1));
                __m512d va7 = _mm512_set1_pd(a7[k]);
                r70 = _mm512_add_pd(r70, _mm512_mul_pd(va7, vb0));
                r71 = _mm512_add_pd(r71, _mm512_mul_pd(va7, vb1));
            }
            _mm512_storeu_pd(c0 + j, r00); _mm512_storeu_pd(c0 + j + 8, r01);
            _mm512_storeu_pd(c1 + j, r10); _mm512_storeu_pd(c1 + j + 8, r11);
            _mm512_storeu_pd(c2 + j, r20); _mm512_storeu_pd(c2 + j + 8, r21);
            _mm512_storeu_pd(c3 + j, r30); _mm512_storeu_pd(c3 + j + 8, r31);
            _mm512_storeu_pd(c4 + j, r40); _mm512_storeu_pd(c4 + j + 8, r41);
            _mm512_storeu_pd(c5 + j, r50); _mm512_storeu_pd(c5 + j + 8, r51);
            _mm512_storeu_pd(c6 + j, r60); _mm512_storeu_pd(c6 + j + 8, r61);
            _mm512_storeu_pd(c7 + j, r70); _mm512_storeu_pd(c7 + j + 8, r71);
        }
        if (j + 8 <= nc) {
            __m512d r0 = _mm512_loadu_pd(c0 + j), r1 = _mm512_loadu_pd(c1 + j);
            __m512d r2 = _mm512_loadu_pd(c2 + j), r3 = _mm512_loadu_pd(c3 + j);
            __m512d r4 = _mm512_loadu_pd(c4 + j), r5 = _mm512_loadu_pd(c5 + j);
            __m512d r6 = _mm512_loadu_pd(c6 + j), r7 = _mm512_loadu_pd(c7 + j);
            for (int64_t k = 0; k < kc; ++k) {
                __m512d vb = _mm512_loadu_pd(Bblk + k * ldb + j);
                r0 = _mm512_add_pd(r0, _mm512_mul_pd(_mm512_set1_pd(a0[k]), vb));
                r1 = _mm512_add_pd(r1, _mm512_mul_pd(_mm512_set1_pd(a1[k]), vb));
                r2 = _mm512_add_pd(r2, _mm512_mul_pd(_mm512_set1_pd(a2[k]), vb));
                r3 = _mm512_add_pd(r3, _mm512_mul_pd(_mm512_set1_pd(a3[k]), vb));
                r4 = _mm512_add_pd(r4, _mm512_mul_pd(_mm512_set1_pd(a4[k]), vb));
                r5 = _mm512_add_pd(r5, _mm512_mul_pd(_mm512_set1_pd(a5[k]), vb));
                r6 = _mm512_add_pd(r6, _mm512_mul_pd(_mm512_set1_pd(a6[k]), vb));
                r7 = _mm512_add_pd(r7, _mm512_mul_pd(_mm512_set1_pd(a7[k]), vb));
            }
            _mm512_storeu_pd(c0 + j, r0); _mm512_storeu_pd(c1 + j, r1);
            _mm512_storeu_pd(c2 + j, r2); _mm512_storeu_pd(c3 + j, r3);
            _mm512_storeu_pd(c4 + j, r4); _mm512_storeu_pd(c5 + j, r5);
            _mm512_storeu_pd(c6 + j, r6); _mm512_storeu_pd(c7 + j, r7);
            j += 8;
        }
        if (j < nc) {
            __mmask8 m = (__mmask8)((1u << (unsigned)(nc - j)) - 1u);
            __m512d r0 = _mm512_maskz_loadu_pd(m, c0 + j), r1 = _mm512_maskz_loadu_pd(m, c1 + j);
            __m512d r2 = _mm512_maskz_loadu_pd(m, c2 + j), r3 = _mm512_maskz_loadu_pd(m, c3 + j);
            __m512d r4 = _mm512_maskz_loadu_pd(m, c4 + j), r5 = _mm512_maskz_loadu_pd(m, c5 + j);
            __m512d r6 = _mm512_maskz_loadu_pd(m, c6 + j), r7 = _mm512_maskz_loadu_pd(m, c7 + j);
            for (int64_t k = 0; k < kc; ++k) {
                __m512d vb = _mm512_maskz_loadu_pd(m, Bblk + k * ldb + j);
                r0 = _mm512_add_pd(r0, _mm512_mul_pd(_mm512_set1_pd(a0[k]), vb));
                r1 = _mm512_add_pd(r1, _mm512_mul_pd(_mm512_set1_pd(a1[k]), vb));
                r2 = _mm512_add_pd(r2, _mm512_mul_pd(_mm512_set1_pd(a2[k]), vb));
                r3 = _mm512_add_pd(r3, _mm512_mul_pd(_mm512_set1_pd(a3[k]), vb));
                r4 = _mm512_add_pd(r4, _mm512_mul_pd(_mm512_set1_pd(a4[k]), vb));
                r5 = _mm512_add_pd(r5, _mm512_mul_pd(_mm512_set1_pd(a5[k]), vb));
                r6 = _mm512_add_pd(r6, _mm512_mul_pd(_mm512_set1_pd(a6[k]), vb));
                r7 = _mm512_add_pd(r7, _mm512_mul_pd(_mm512_set1_pd(a7[k]), vb));
            }
            _mm512_mask_storeu_pd(c0 + j, m, r0); _mm512_mask_storeu_pd(c1 + j, m, r1);
            _mm512_mask_storeu_pd(c2 + j, m, r2); _mm512_mask_storeu_pd(c3 + j, m, r3);
            _mm512_mask_storeu_pd(c4 + j, m, r4); _mm512_mask_storeu_pd(c5 + j, m, r5);
            _mm512_mask_storeu_pd(c6 + j, m, r6); _mm512_mask_storeu_pd(c7 + j, m, r7);
        }
    }
    for (; i < mc; ++i) {
        const double *ai = Ablk + i * lda;
        double *ci = Cblk + i * ldc;
        int64_t j = 0;
        for (; j + 16 <= nc; j += 16) {
            __m512d r0 = _mm512_loadu_pd(ci + j), r1 = _mm512_loadu_pd(ci + j + 8);
            for (int64_t k = 0; k < kc; ++k) {
                const double *bk = Bblk + k * ldb + j;
                __m512d va = _mm512_set1_pd(ai[k]);
                r0 = _mm512_add_pd(r0, _mm512_mul_pd(va, _mm512_loadu_pd(bk)));
                r1 = _mm512_add_pd(r1, _mm512_mul_pd(va, _mm512_loadu_pd(bk + 8)));
            }
            _mm512_storeu_pd(ci + j, r0); _mm512_storeu_pd(ci + j + 8, r1);
        }
        if (j + 8 <= nc) {
            __m512d r0 = _mm512_loadu_pd(ci + j);
            for (int64_t k = 0; k < kc; ++k) {
                r0 = _mm512_add_pd(r0, _mm512_mul_pd(_mm512_set1_pd(ai[k]), _mm512_loadu_pd(Bblk + k * ldb + j)));
            }
            _mm512_storeu_pd(ci + j, r0);
            j += 8;
        }
        if (j < nc) {
            __mmask8 m = (__mmask8)((1u << (unsigned)(nc - j)) - 1u);
            __m512d r0 = _mm512_maskz_loadu_pd(m, ci + j);
            for (int64_t k = 0; k < kc; ++k) {
                r0 = _mm512_add_pd(r0, _mm512_mul_pd(_mm512_set1_pd(ai[k]), _mm512_maskz_loadu_pd(m, Bblk + k * ldb + j)));
            }
            _mm512_mask_storeu_pd(ci + j, m, r0);
        }
    }
}

static void rt_gemm_f64_range(const double *A, const double *B, double *C,
                              int64_t M, int64_t N, int64_t K,
                              bool trans_a, bool trans_b,
                              int64_t m_start, int64_t m_end) {
    if (m_start >= m_end || N <= 0 || K <= 0) return;
    enum { MC = 32, KC = 64, NC = 64 };
    _Alignas(64) double packA[MC * KC];
    _Alignas(64) double packB[KC * NC];
    for (int64_t pc = 0; pc < K; pc += KC) {
        int64_t kc = (K - pc < KC) ? (K - pc) : KC;
        for (int64_t jc = 0; jc < N; jc += NC) {
            int64_t nc = (N - jc < NC) ? (N - jc) : NC;
            const double *Bblk;
            int64_t ldb;
            if (!trans_b) {
                Bblk = B + pc * N + jc;
                ldb = N;
            } else {
                for (int64_t k = 0; k < kc; ++k) {
                    double *dst = packB + k * nc;
                    for (int64_t j = 0; j < nc; ++j) {
                        dst[j] = B[(jc + j) * K + (pc + k)];
                    }
                }
                Bblk = packB;
                ldb = nc;
            }
            for (int64_t ic = m_start; ic < m_end; ic += MC) {
                int64_t mc = (m_end - ic < MC) ? (m_end - ic) : MC;
                const double *Ablk;
                int64_t lda;
                if (!trans_a) {
                    Ablk = A + ic * K + pc;
                    lda = K;
                } else {
                    for (int64_t i = 0; i < mc; ++i) {
                        double *dst = packA + i * kc;
                        for (int64_t k = 0; k < kc; ++k) {
                            dst[k] = A[(pc + k) * M + (ic + i)];
                        }
                    }
                    Ablk = packA;
                    lda = kc;
                }
                rt_gemm_f64_kernel_avx512(Ablk, lda, Bblk, ldb, C + ic * N + jc, N, mc, nc, kc);
            }
        }
    }
}
#elif defined(__AVX2__)
static void rt_gemm_f32_kernel_avx2(const float * __restrict__ Ablk, int64_t lda,
                                    const float * __restrict__ Bblk, int64_t ldb,
                                    float * __restrict__ Cblk, int64_t ldc,
                                    int64_t mc, int64_t nc, int64_t kc) {
    int64_t i = 0;
    for (; i + 4 <= mc; i += 4) {
        const float *a0 = Ablk + (i + 0) * lda;
        const float *a1 = Ablk + (i + 1) * lda;
        const float *a2 = Ablk + (i + 2) * lda;
        const float *a3 = Ablk + (i + 3) * lda;
        float *c0 = Cblk + (i + 0) * ldc;
        float *c1 = Cblk + (i + 1) * ldc;
        float *c2 = Cblk + (i + 2) * ldc;
        float *c3 = Cblk + (i + 3) * ldc;
        int64_t j = 0;
        for (; j + 16 <= nc; j += 16) {
            __m256 r00 = _mm256_loadu_ps(c0 + j);
            __m256 r01 = _mm256_loadu_ps(c0 + j + 8);
            __m256 r10 = _mm256_loadu_ps(c1 + j);
            __m256 r11 = _mm256_loadu_ps(c1 + j + 8);
            __m256 r20 = _mm256_loadu_ps(c2 + j);
            __m256 r21 = _mm256_loadu_ps(c2 + j + 8);
            __m256 r30 = _mm256_loadu_ps(c3 + j);
            __m256 r31 = _mm256_loadu_ps(c3 + j + 8);
            for (int64_t k = 0; k < kc; ++k) {
                const float *bk = Bblk + k * ldb + j;
                __m256 vb0 = _mm256_loadu_ps(bk);
                __m256 vb1 = _mm256_loadu_ps(bk + 8);
                __m256 va0 = _mm256_set1_ps(a0[k]);
                r00 = _mm256_add_ps(r00, _mm256_mul_ps(va0, vb0));
                r01 = _mm256_add_ps(r01, _mm256_mul_ps(va0, vb1));
                __m256 va1 = _mm256_set1_ps(a1[k]);
                r10 = _mm256_add_ps(r10, _mm256_mul_ps(va1, vb0));
                r11 = _mm256_add_ps(r11, _mm256_mul_ps(va1, vb1));
                __m256 va2 = _mm256_set1_ps(a2[k]);
                r20 = _mm256_add_ps(r20, _mm256_mul_ps(va2, vb0));
                r21 = _mm256_add_ps(r21, _mm256_mul_ps(va2, vb1));
                __m256 va3 = _mm256_set1_ps(a3[k]);
                r30 = _mm256_add_ps(r30, _mm256_mul_ps(va3, vb0));
                r31 = _mm256_add_ps(r31, _mm256_mul_ps(va3, vb1));
            }
            _mm256_storeu_ps(c0 + j, r00);
            _mm256_storeu_ps(c0 + j + 8, r01);
            _mm256_storeu_ps(c1 + j, r10);
            _mm256_storeu_ps(c1 + j + 8, r11);
            _mm256_storeu_ps(c2 + j, r20);
            _mm256_storeu_ps(c2 + j + 8, r21);
            _mm256_storeu_ps(c3 + j, r30);
            _mm256_storeu_ps(c3 + j + 8, r31);
        }
        if (j + 8 <= nc) {
            __m256 r00 = _mm256_loadu_ps(c0 + j);
            __m256 r10 = _mm256_loadu_ps(c1 + j);
            __m256 r20 = _mm256_loadu_ps(c2 + j);
            __m256 r30 = _mm256_loadu_ps(c3 + j);
            for (int64_t k = 0; k < kc; ++k) {
                __m256 vb0 = _mm256_loadu_ps(Bblk + k * ldb + j);
                r00 = _mm256_add_ps(r00, _mm256_mul_ps(_mm256_set1_ps(a0[k]), vb0));
                r10 = _mm256_add_ps(r10, _mm256_mul_ps(_mm256_set1_ps(a1[k]), vb0));
                r20 = _mm256_add_ps(r20, _mm256_mul_ps(_mm256_set1_ps(a2[k]), vb0));
                r30 = _mm256_add_ps(r30, _mm256_mul_ps(_mm256_set1_ps(a3[k]), vb0));
            }
            _mm256_storeu_ps(c0 + j, r00);
            _mm256_storeu_ps(c1 + j, r10);
            _mm256_storeu_ps(c2 + j, r20);
            _mm256_storeu_ps(c3 + j, r30);
            j += 8;
        }
        for (; j < nc; ++j) {
            float s0 = c0[j], s1 = c1[j], s2 = c2[j], s3 = c3[j];
            for (int64_t k = 0; k < kc; ++k) {
                float bv = Bblk[k * ldb + j];
                s0 += a0[k] * bv;
                s1 += a1[k] * bv;
                s2 += a2[k] * bv;
                s3 += a3[k] * bv;
            }
            c0[j] = s0; c1[j] = s1; c2[j] = s2; c3[j] = s3;
        }
    }
    for (; i < mc; ++i) {
        const float *ai = Ablk + i * lda;
        float *ci = Cblk + i * ldc;
        int64_t j = 0;
        for (; j + 16 <= nc; j += 16) {
            __m256 r0 = _mm256_loadu_ps(ci + j);
            __m256 r1 = _mm256_loadu_ps(ci + j + 8);
            for (int64_t k = 0; k < kc; ++k) {
                const float *bk = Bblk + k * ldb + j;
                __m256 va = _mm256_set1_ps(ai[k]);
                r0 = _mm256_add_ps(r0, _mm256_mul_ps(va, _mm256_loadu_ps(bk)));
                r1 = _mm256_add_ps(r1, _mm256_mul_ps(va, _mm256_loadu_ps(bk + 8)));
            }
            _mm256_storeu_ps(ci + j, r0);
            _mm256_storeu_ps(ci + j + 8, r1);
        }
        if (j + 8 <= nc) {
            __m256 r0 = _mm256_loadu_ps(ci + j);
            for (int64_t k = 0; k < kc; ++k) {
                __m256 va = _mm256_set1_ps(ai[k]);
                r0 = _mm256_add_ps(r0, _mm256_mul_ps(va, _mm256_loadu_ps(Bblk + k * ldb + j)));
            }
            _mm256_storeu_ps(ci + j, r0);
            j += 8;
        }
        for (; j < nc; ++j) {
            float s = ci[j];
            for (int64_t k = 0; k < kc; ++k) s += ai[k] * Bblk[k * ldb + j];
            ci[j] = s;
        }
    }
}

static void rt_gemm_f32_range(const float *A, const float *B, float *C,
                              int64_t M, int64_t N, int64_t K,
                              bool trans_a, bool trans_b,
                              int64_t m_start, int64_t m_end) {
    if (m_start >= m_end || N <= 0 || K <= 0) return;
    enum { MC = 64, KC = 64, NC = 64 };
    float packA[MC * KC];
    float packB[KC * NC];
    for (int64_t pc = 0; pc < K; pc += KC) {
        int64_t kc = (K - pc < KC) ? (K - pc) : KC;
        for (int64_t jc = 0; jc < N; jc += NC) {
            int64_t nc = (N - jc < NC) ? (N - jc) : NC;
            const float *Bblk;
            int64_t ldb;
            if (!trans_b) {
                Bblk = B + pc * N + jc;
                ldb = N;
            } else {
                rt_pack_transpose_f32(B + jc * K + pc, K, packB, nc, kc);
                Bblk = packB;
                ldb = nc;
            }
            for (int64_t ic = m_start; ic < m_end; ic += MC) {
                int64_t mc = (m_end - ic < MC) ? (m_end - ic) : MC;
                const float *Ablk;
                int64_t lda;
                if (!trans_a) {
                    Ablk = A + ic * K + pc;
                    lda = K;
                } else {
                    rt_pack_transpose_f32(A + pc * M + ic, M, packA, kc, mc);
                    Ablk = packA;
                    lda = kc;
                }
                rt_gemm_f32_kernel_avx2(Ablk, lda, Bblk, ldb, C + ic * N + jc, N, mc, nc, kc);
            }
        }
    }
}

static void rt_gemm_f64_kernel_avx2(const double * __restrict__ Ablk, int64_t lda,
                                    const double * __restrict__ Bblk, int64_t ldb,
                                    double * __restrict__ Cblk, int64_t ldc,
                                    int64_t mc, int64_t nc, int64_t kc) {
    int64_t i = 0;
    for (; i + 4 <= mc; i += 4) {
        const double *a0 = Ablk + (i + 0) * lda;
        const double *a1 = Ablk + (i + 1) * lda;
        const double *a2 = Ablk + (i + 2) * lda;
        const double *a3 = Ablk + (i + 3) * lda;
        double *c0 = Cblk + (i + 0) * ldc;
        double *c1 = Cblk + (i + 1) * ldc;
        double *c2 = Cblk + (i + 2) * ldc;
        double *c3 = Cblk + (i + 3) * ldc;
        int64_t j = 0;
        for (; j + 8 <= nc; j += 8) {
            __m256d r00 = _mm256_loadu_pd(c0 + j);
            __m256d r01 = _mm256_loadu_pd(c0 + j + 4);
            __m256d r10 = _mm256_loadu_pd(c1 + j);
            __m256d r11 = _mm256_loadu_pd(c1 + j + 4);
            __m256d r20 = _mm256_loadu_pd(c2 + j);
            __m256d r21 = _mm256_loadu_pd(c2 + j + 4);
            __m256d r30 = _mm256_loadu_pd(c3 + j);
            __m256d r31 = _mm256_loadu_pd(c3 + j + 4);
            for (int64_t k = 0; k < kc; ++k) {
                const double *bk = Bblk + k * ldb + j;
                __m256d vb0 = _mm256_loadu_pd(bk);
                __m256d vb1 = _mm256_loadu_pd(bk + 4);
                __m256d va0 = _mm256_set1_pd(a0[k]);
                r00 = _mm256_add_pd(r00, _mm256_mul_pd(va0, vb0));
                r01 = _mm256_add_pd(r01, _mm256_mul_pd(va0, vb1));
                __m256d va1 = _mm256_set1_pd(a1[k]);
                r10 = _mm256_add_pd(r10, _mm256_mul_pd(va1, vb0));
                r11 = _mm256_add_pd(r11, _mm256_mul_pd(va1, vb1));
                __m256d va2 = _mm256_set1_pd(a2[k]);
                r20 = _mm256_add_pd(r20, _mm256_mul_pd(va2, vb0));
                r21 = _mm256_add_pd(r21, _mm256_mul_pd(va2, vb1));
                __m256d va3 = _mm256_set1_pd(a3[k]);
                r30 = _mm256_add_pd(r30, _mm256_mul_pd(va3, vb0));
                r31 = _mm256_add_pd(r31, _mm256_mul_pd(va3, vb1));
            }
            _mm256_storeu_pd(c0 + j, r00);
            _mm256_storeu_pd(c0 + j + 4, r01);
            _mm256_storeu_pd(c1 + j, r10);
            _mm256_storeu_pd(c1 + j + 4, r11);
            _mm256_storeu_pd(c2 + j, r20);
            _mm256_storeu_pd(c2 + j + 4, r21);
            _mm256_storeu_pd(c3 + j, r30);
            _mm256_storeu_pd(c3 + j + 4, r31);
        }
        if (j + 4 <= nc) {
            __m256d r00 = _mm256_loadu_pd(c0 + j);
            __m256d r10 = _mm256_loadu_pd(c1 + j);
            __m256d r20 = _mm256_loadu_pd(c2 + j);
            __m256d r30 = _mm256_loadu_pd(c3 + j);
            for (int64_t k = 0; k < kc; ++k) {
                __m256d vb0 = _mm256_loadu_pd(Bblk + k * ldb + j);
                r00 = _mm256_add_pd(r00, _mm256_mul_pd(_mm256_set1_pd(a0[k]), vb0));
                r10 = _mm256_add_pd(r10, _mm256_mul_pd(_mm256_set1_pd(a1[k]), vb0));
                r20 = _mm256_add_pd(r20, _mm256_mul_pd(_mm256_set1_pd(a2[k]), vb0));
                r30 = _mm256_add_pd(r30, _mm256_mul_pd(_mm256_set1_pd(a3[k]), vb0));
            }
            _mm256_storeu_pd(c0 + j, r00);
            _mm256_storeu_pd(c1 + j, r10);
            _mm256_storeu_pd(c2 + j, r20);
            _mm256_storeu_pd(c3 + j, r30);
            j += 4;
        }
        for (; j < nc; ++j) {
            double s0 = c0[j], s1 = c1[j], s2 = c2[j], s3 = c3[j];
            for (int64_t k = 0; k < kc; ++k) {
                double bv = Bblk[k * ldb + j];
                s0 += a0[k] * bv;
                s1 += a1[k] * bv;
                s2 += a2[k] * bv;
                s3 += a3[k] * bv;
            }
            c0[j] = s0; c1[j] = s1; c2[j] = s2; c3[j] = s3;
        }
    }
    for (; i < mc; ++i) {
        const double *ai = Ablk + i * lda;
        double *ci = Cblk + i * ldc;
        int64_t j = 0;
        for (; j + 8 <= nc; j += 8) {
            __m256d r0 = _mm256_loadu_pd(ci + j);
            __m256d r1 = _mm256_loadu_pd(ci + j + 4);
            for (int64_t k = 0; k < kc; ++k) {
                const double *bk = Bblk + k * ldb + j;
                __m256d va = _mm256_set1_pd(ai[k]);
                r0 = _mm256_add_pd(r0, _mm256_mul_pd(va, _mm256_loadu_pd(bk)));
                r1 = _mm256_add_pd(r1, _mm256_mul_pd(va, _mm256_loadu_pd(bk + 4)));
            }
            _mm256_storeu_pd(ci + j, r0);
            _mm256_storeu_pd(ci + j + 4, r1);
        }
        if (j + 4 <= nc) {
            __m256d r0 = _mm256_loadu_pd(ci + j);
            for (int64_t k = 0; k < kc; ++k) {
                __m256d va = _mm256_set1_pd(ai[k]);
                r0 = _mm256_add_pd(r0, _mm256_mul_pd(va, _mm256_loadu_pd(Bblk + k * ldb + j)));
            }
            _mm256_storeu_pd(ci + j, r0);
            j += 4;
        }
        for (; j < nc; ++j) {
            double s = ci[j];
            for (int64_t k = 0; k < kc; ++k) s += ai[k] * Bblk[k * ldb + j];
            ci[j] = s;
        }
    }
}

static void rt_gemm_f64_range(const double *A, const double *B, double *C,
                              int64_t M, int64_t N, int64_t K,
                              bool trans_a, bool trans_b,
                              int64_t m_start, int64_t m_end) {
    if (m_start >= m_end || N <= 0 || K <= 0) return;
    enum { MC = 32, KC = 64, NC = 32 };
    double packA[MC * KC];
    double packB[KC * NC];
    for (int64_t pc = 0; pc < K; pc += KC) {
        int64_t kc = (K - pc < KC) ? (K - pc) : KC;
        for (int64_t jc = 0; jc < N; jc += NC) {
            int64_t nc = (N - jc < NC) ? (N - jc) : NC;
            const double *Bblk;
            int64_t ldb;
            if (!trans_b) {
                Bblk = B + pc * N + jc;
                ldb = N;
            } else {
                for (int64_t k = 0; k < kc; ++k) {
                    double *dst = packB + k * nc;
                    for (int64_t j = 0; j < nc; ++j) {
                        dst[j] = B[(jc + j) * K + (pc + k)];
                    }
                }
                Bblk = packB;
                ldb = nc;
            }
            for (int64_t ic = m_start; ic < m_end; ic += MC) {
                int64_t mc = (m_end - ic < MC) ? (m_end - ic) : MC;
                const double *Ablk;
                int64_t lda;
                if (!trans_a) {
                    Ablk = A + ic * K + pc;
                    lda = K;
                } else {
                    for (int64_t i = 0; i < mc; ++i) {
                        double *dst = packA + i * kc;
                        for (int64_t k = 0; k < kc; ++k) {
                            dst[k] = A[(pc + k) * M + (ic + i)];
                        }
                    }
                    Ablk = packA;
                    lda = kc;
                }
                rt_gemm_f64_kernel_avx2(Ablk, lda, Bblk, ldb, C + ic * N + jc, N, mc, nc, kc);
            }
        }
    }
}
#else
static void rt_gemm_f32_range(const float *A, const float *B, float *C,
                              int64_t M, int64_t N, int64_t K,
                              bool trans_a, bool trans_b,
                              int64_t m_start, int64_t m_end) {
    if (!trans_b) {
        for (int64_t m = m_start; m < m_end; ++m) {
            float *cm = C + m * N;
            for (int64_t k = 0; k < K; ++k) {
                float av = trans_a ? A[k * M + m] : A[m * K + k];
                const float *bk = B + k * N;
                for (int64_t n = 0; n < N; ++n) cm[n] += av * bk[n];
            }
        }
    } else {
        for (int64_t m = m_start; m < m_end; ++m) {
            for (int64_t n = 0; n < N; ++n) {
                const float *bn = B + n * K;
                float acc = 0.0f;
                if (!trans_a) {
                    const float *am = A + m * K;
                    for (int64_t k = 0; k < K; ++k) acc += am[k] * bn[k];
                } else {
                    for (int64_t k = 0; k < K; ++k) acc += A[k * M + m] * bn[k];
                }
                C[m * N + n] = acc;
            }
        }
    }
}

static void rt_gemm_f64_range(const double *A, const double *B, double *C,
                              int64_t M, int64_t N, int64_t K,
                              bool trans_a, bool trans_b,
                              int64_t m_start, int64_t m_end) {
    if (!trans_b) {
        for (int64_t m = m_start; m < m_end; ++m) {
            double *cm = C + m * N;
            for (int64_t k = 0; k < K; ++k) {
                double av = trans_a ? A[k * M + m] : A[m * K + k];
                const double *bk = B + k * N;
                for (int64_t n = 0; n < N; ++n) cm[n] += av * bk[n];
            }
        }
    } else {
        for (int64_t m = m_start; m < m_end; ++m) {
            for (int64_t n = 0; n < N; ++n) {
                const double *bn = B + n * K;
                double acc = 0.0;
                if (!trans_a) {
                    const double *am = A + m * K;
                    for (int64_t k = 0; k < K; ++k) acc += am[k] * bn[k];
                } else {
                    for (int64_t k = 0; k < K; ++k) acc += A[k * M + m] * bn[k];
                }
                C[m * N + n] = acc;
            }
        }
    }
}
#endif

static void rt_gemm_f32(const float *A, const float *B, float *C,
                        int64_t M, int64_t N, int64_t K, bool trans_a, bool trans_b) {
    rt_gemm_f32_range(A, B, C, M, N, K, trans_a, trans_b, 0, M);
}

static void rt_gemm_f64(const double *A, const double *B, double *C,
                        int64_t M, int64_t N, int64_t K, bool trans_a, bool trans_b) {
    rt_gemm_f64_range(A, B, C, M, N, K, trans_a, trans_b, 0, M);
}

/* Accumulate an unpacked FP32 tile in monotonically increasing K order. */
static void rt_half_tile_accumulate(const float *a, const float *b, float *c,
                                    int64_t mc, int64_t nc, int64_t kc) {
#if defined(__AVX512F__)
    rt_gemm_f32_kernel_avx512(a, kc, b, nc, c, nc, mc, nc, kc);
#elif defined(__AVX2__)
    rt_gemm_f32_kernel_avx2(a, kc, b, nc, c, nc, mc, nc, kc);
#else
    for (int64_t i = 0; i < mc; ++i) {
        float *row = c + i * nc;
        for (int64_t k = 0; k < kc; ++k) {
            float av = a[i * kc + k];
            const float *brow = b + k * nc;
            for (int64_t j = 0; j < nc; ++j) row[j] += av * brow[j];
        }
    }
#endif
}

static inline float rt_half_decode(uint16_t x, bool bf16) {
    return bf16 ? rt_bf16_to_f32(x) : rt_f16_to_f32(x);
}

static inline uint16_t rt_half_encode(float x, bool bf16) {
    return bf16 ? rt_f32_to_bf16(x) : rt_f32_to_f16(x);
}

/* Widen a full row group without rounding. F16C also quiets half NaNs,
 * matching rt_f16_to_f32; BF16 widening preserves every input bit. */
#if defined(__AVX2__)
static inline __m256 rt_half_load8(const uint16_t *src, bool bf16) {
    if (bf16) {
        __m128i bits = _mm_loadu_si128((const __m128i_u *)src);
        return _mm256_castsi256_ps(_mm256_slli_epi32(_mm256_cvtepu16_epi32(bits), 16));
    }
#if defined(__F16C__)
    return _mm256_cvtph_ps(_mm_loadu_si128((const __m128i_u *)src));
#else
    return _mm256_setr_ps(rt_f16_to_f32(src[0]), rt_f16_to_f32(src[1]),
                          rt_f16_to_f32(src[2]), rt_f16_to_f32(src[3]),
                          rt_f16_to_f32(src[4]), rt_f16_to_f32(src[5]),
                          rt_f16_to_f32(src[6]), rt_f16_to_f32(src[7]));
#endif
}
#endif

static inline void rt_half_decode_row(const uint16_t * __restrict__ src, float * __restrict__ dst,
                                      int64_t n, bool bf16) {
    int64_t i = 0;
    if (bf16) {
#if defined(__AVX512F__)
        for (; i + 16 <= n; i += 16) {
            __m512i u32 = _mm512_slli_epi32(
                _mm512_cvtepu16_epi32(_mm256_loadu_si256((const __m256i *)(const void *)(src + i))), 16);
            _mm512_storeu_ps(dst + i, _mm512_castsi512_ps(u32));
        }
#elif defined(__AVX2__)
        for (; i + 8 <= n; i += 8) {
            __m256i u32 = _mm256_slli_epi32(
                _mm256_cvtepu16_epi32(_mm_loadu_si128((const __m128i *)(const void *)(src + i))), 16);
            _mm256_storeu_ps(dst + i, _mm256_castsi256_ps(u32));
        }
#endif
        for (; i < n; ++i) dst[i] = rt_bf16_to_f32(src[i]);
    } else {
#if defined(__AVX512F__) && defined(__F16C__)
        for (; i + 16 <= n; i += 16) {
            _mm512_storeu_ps(dst + i, _mm512_cvtph_ps(_mm256_loadu_si256((const __m256i *)(const void *)(src + i))));
        }
#elif defined(__AVX2__) && defined(__F16C__)
        for (; i + 8 <= n; i += 8) {
            _mm256_storeu_ps(dst + i, _mm256_cvtph_ps(_mm_loadu_si128((const __m128i *)(const void *)(src + i))));
        }
#endif
        for (; i < n; ++i) dst[i] = rt_f16_to_f32(src[i]);
    }
}

/* Pack a K panel into FP32, optionally transposing while the rows are in registers. */
static inline void rt_pack_half(const uint16_t * __restrict__ src, int64_t ld,
                                float * __restrict__ dst, int64_t rows, int64_t cols,
                                bool transpose, bool bf16) {
    if (!transpose) {
        for (int64_t r = 0; r < rows; ++r) {
            rt_half_decode_row(src + r * ld, dst + r * cols, cols, bf16);
        }
        return;
    }

    int64_t r = 0;
#if defined(__AVX2__)
#if !defined(__F16C__)
    if (bf16)
#endif
    for (; r + 8 <= rows; r += 8) {
        int64_t c = 0;
        for (; c + 8 <= cols; c += 8) {
            __m256 v[8];
            for (int i = 0; i < 8; ++i) v[i] = rt_half_load8(src + (r + i) * ld + c, bf16);
            rt_store_transpose8_f32(dst + c * rows + r, rows, v);
        }
        for (; c < cols; ++c)
            for (int i = 0; i < 8; ++i) dst[c * rows + r + i] = rt_half_decode(src[(r + i) * ld + c], bf16);
    }
#endif
    for (; r < rows; ++r)
        for (int64_t c = 0; c < cols; ++c) dst[c * rows + r] = rt_half_decode(src[r * ld + c], bf16);
}

/* Narrow each completed accumulator once, with the scalar ties-to-even and NaN rules. */
static inline void rt_store_half(uint16_t * __restrict__ dst, const float * __restrict__ src,
                                 int64_t n, bool bf16) {
    int64_t i = 0;
#if defined(__AVX2__)
    if (bf16) {
        const __m256i ones = _mm256_set1_epi32(1);
        const __m256i bias = _mm256_set1_epi32(0x7fff);
        const __m256i abs_mask = _mm256_set1_epi32(0x7fffffff);
        const __m256i inf = _mm256_set1_epi32(0x7f800000);
        const __m256i quiet = _mm256_set1_epi32(0x0040);
        for (; i + 8 <= n; i += 8) {
            __m256i bits = _mm256_castps_si256(_mm256_loadu_ps(src + i));
            __m256i top = _mm256_srli_epi32(bits, 16);
            __m256i lsb = _mm256_and_si256(top, ones);
            __m256i rounded = _mm256_srli_epi32(_mm256_add_epi32(bits, _mm256_add_epi32(bias, lsb)), 16);
            __m256i nan_mask = _mm256_cmpgt_epi32(_mm256_and_si256(bits, abs_mask), inf);
            __m256i half = _mm256_blendv_epi8(rounded, _mm256_or_si256(top, quiet), nan_mask);
            __m128i packed = _mm_packus_epi32(_mm256_castsi256_si128(half), _mm256_extracti128_si256(half, 1));
            _mm_storeu_si128((__m128i_u *)(dst + i), packed);
        }
    }
#if defined(__F16C__)
    else {
#if defined(__AVX512F__)
        for (; i + 16 <= n; i += 16) {
            _mm256_storeu_si256((__m256i *)(void *)(dst + i),
                                _mm512_cvtps_ph(_mm512_loadu_ps(src + i), _MM_FROUND_TO_NEAREST_INT | _MM_FROUND_NO_EXC));
        }
#endif
        for (; i + 8 <= n; i += 8) {
            __m128i packed = _mm256_cvtps_ph(_mm256_loadu_ps(src + i), _MM_FROUND_TO_NEAREST_INT | _MM_FROUND_NO_EXC);
            _mm_storeu_si128((__m128i_u *)(dst + i), packed);
        }
    }
#endif
#endif
    for (; i < n; ++i) dst[i] = rt_half_encode(src[i], bf16);
}

/* Packing amortizes half-to-float conversions over a tile. Keep the FP32
 * accumulators across all K panels and narrow each result exactly once. */
static inline void rt_gemm_half_range(const uint16_t *a, const uint16_t *b, uint16_t *c,
                                      int64_t m, int64_t n, int64_t k,
                                      bool ta, bool tb, bool bf16,
                                      int64_t m_start, int64_t m_end) {
    if (m_start >= m_end || n <= 0) return;
    if (k <= 0) {
        memset(c + m_start * n, 0, (size_t)((m_end - m_start) * n) * sizeof(*c));
        return;
    }
#if defined(__AVX2__) && defined(__F16C__)
    const bool narrow_rows_fast = true;
#elif defined(__AVX2__)
    const bool narrow_rows_fast = bf16;
#else
    const bool narrow_rows_fast = false;
#endif
    if ((!narrow_rows_fast && m_end - m_start < 4) || n < 8 || k < 8) {
        for (int64_t i = m_start; i < m_end; ++i) {
            for (int64_t j = 0; j < n; ++j) {
                float acc = 0.0f;
                for (int64_t p = 0; p < k; ++p) {
                    float av = rt_half_decode(ta ? a[p * m + i] : a[i * k + p], bf16);
                    float bv = rt_half_decode(tb ? b[j * k + p] : b[p * n + j], bf16);
                    acc += av * bv;
                }
                c[i * n + j] = rt_half_encode(acc, bf16);
            }
        }
        return;
    }
    enum { TM = 32, TN = 64, TK = 64 };
    _Alignas(64) float pa[TM * TK];
    _Alignas(64) float pb[TK * TN];
    _Alignas(64) float acc[TM * TN];
    for (int64_t i = m_start; i < m_end; ) {
        int64_t mc = m_end - i < TM ? m_end - i : TM;
        for (int64_t j = 0; j < n; ) {
            int64_t nc = n - j < TN ? n - j : TN;
            memset(acc, 0, (size_t)(mc * nc) * sizeof(float));
            for (int64_t p = 0; p < k; ) {
                int64_t kc = k - p < TK ? k - p : TK;
                if (ta) rt_pack_half(a + p * m + i, m, pa, kc, mc, true, bf16);
                else rt_pack_half(a + i * k + p, k, pa, mc, kc, false, bf16);
                if (tb) rt_pack_half(b + j * k + p, k, pb, nc, kc, true, bf16);
                else rt_pack_half(b + p * n + j, n, pb, kc, nc, false, bf16);
                rt_half_tile_accumulate(pa, pb, acc, mc, nc, kc);
                p += kc;
            }
            for (int64_t r = 0; r < mc; ++r)
                rt_store_half(c + (i + r) * n + j, acc + r * nc, nc, bf16);
            j += nc;
        }
        i += mc;
    }
}

static void rt_gemm_f16_range(const uint16_t *a, const uint16_t *b, uint16_t *c,
                              int64_t m, int64_t n, int64_t k, bool ta, bool tb,
                              int64_t m_start, int64_t m_end) {
    rt_gemm_half_range(a, b, c, m, n, k, ta, tb, false, m_start, m_end);
}

static void rt_gemm_bf16_range(const uint16_t *a, const uint16_t *b, uint16_t *c,
                               int64_t m, int64_t n, int64_t k, bool ta, bool tb,
                               int64_t m_start, int64_t m_end) {
    rt_gemm_half_range(a, b, c, m, n, k, ta, tb, true, m_start, m_end);
}

typedef struct {
    RtDtype dtype;
    const void *A;
    const void *B;
    void *C;
    int64_t M, N, K;
    bool trans_a, trans_b;
} RtGemmPoolCtx;

static void rt_gemm_pool_task(void *ctx, int tid, int nthreads) {
    RtGemmPoolCtx *c = (RtGemmPoolCtx *)ctx;
    int64_t chunk = (c->M + nthreads - 1) / nthreads;
    if (c->M >= 8 * (int64_t)nthreads) chunk = (chunk + 7) & ~7LL;
    else if (c->M >= 4 * (int64_t)nthreads) chunk = (chunk + 3) & ~3LL;
    int64_t m0 = (int64_t)tid * chunk;
    int64_t m1 = m0 + chunk;
    if (m0 >= c->M) return;
    if (m1 > c->M) m1 = c->M;
    if (c->dtype == DT_F32)
        rt_gemm_f32_range((const float *)c->A, (const float *)c->B, (float *)c->C,
                          c->M, c->N, c->K, c->trans_a, c->trans_b, m0, m1);
    else if (c->dtype == DT_F64)
        rt_gemm_f64_range((const double *)c->A, (const double *)c->B, (double *)c->C,
                          c->M, c->N, c->K, c->trans_a, c->trans_b, m0, m1);
    else if (c->dtype == DT_F16)
        rt_gemm_f16_range((const uint16_t *)c->A, (const uint16_t *)c->B, (uint16_t *)c->C,
                          c->M, c->N, c->K, c->trans_a, c->trans_b, m0, m1);
    else
        rt_gemm_bf16_range((const uint16_t *)c->A, (const uint16_t *)c->B, (uint16_t *)c->C,
                           c->M, c->N, c->K, c->trans_a, c->trans_b, m0, m1);
}

static bool rt_op_gemm(RtState *st, const RtSlot *a, const RtSlot *b,
                       int64_t M, int64_t N, int64_t K, bool trans_a, bool trans_b,
                       uint64_t *out_h, char *errcode, char *errbuf, size_t errsz) {
    if (st->is_cuda || (a && a->is_cuda) || (b && b->is_cuda))
        return rt_op_err(errcode, errbuf, errsz, "ERR_INVALID_ARG", "CPU op not supported on CUDA backend");
    if (!a || !b || a->dtype != b->dtype ||
        (a->dtype != DT_F32 && a->dtype != DT_F64 && a->dtype != DT_F16 && a->dtype != DT_BF16))
        return rt_op_err(errcode, errbuf, errsz, "BAD_DTYPE", "gemm requires matching f32/f64/f16/bf16");
    int64_t mk = 0, kn = 0, mn = 0;
    if (M < 0 || N < 0 || K < 0 ||
        __builtin_mul_overflow(M, K, &mk) ||
        __builtin_mul_overflow(K, N, &kn) ||
        __builtin_mul_overflow(M, N, &mn) ||
        a->numel < mk || b->numel < kn)
        return rt_op_err(errcode, errbuf, errsz, "SHAPE_MISMATCH", "gemm shape mismatch");
    int slot = rt_alloc_slot(st, a->dtype, mn, out_h, errbuf, errsz);
    if (slot < 0) return rt_op_err(errcode, NULL, 0, "ALLOC_FAIL", "");
    RtSlot *out = &st->slots[slot];
    /* CPU slots are zeroed by allocation. An empty result or inner dimension
     * needs no traversal, irrespective of the nominal matrix dimensions. */
    if (mn == 0 || K == 0) return true;
    if (M >= 2 && (double)M * (double)N * (double)K >= 262144.0) {
        RtGemmPoolCtx gctx = {
            a->dtype, a->host_ptr, b->host_ptr, out->host_ptr,
            M, N, K, trans_a, trans_b
        };
        int max_t = M < RT_POOL_MAX_THREADS ? (int)M : RT_POOL_MAX_THREADS;
        rt_pool_run(&st->pool, max_t, rt_gemm_pool_task, &gctx);
    } else if (a->dtype == DT_F32) {
        rt_gemm_f32((const float *)a->host_ptr, (const float *)b->host_ptr,
                    (float *)out->host_ptr, M, N, K, trans_a, trans_b);
    } else if (a->dtype == DT_F64) {
        rt_gemm_f64((const double *)a->host_ptr, (const double *)b->host_ptr,
                    (double *)out->host_ptr, M, N, K, trans_a, trans_b);
    } else if (a->dtype == DT_F16) {
        rt_gemm_f16_range((const uint16_t *)a->host_ptr, (const uint16_t *)b->host_ptr,
                          (uint16_t *)out->host_ptr, M, N, K, trans_a, trans_b, 0, M);
    } else {
        rt_gemm_bf16_range((const uint16_t *)a->host_ptr, (const uint16_t *)b->host_ptr,
                           (uint16_t *)out->host_ptr, M, N, K, trans_a, trans_b, 0, M);
    }
    return true;
}

typedef struct {
    RtDtype dtype;
    const void *A;
    const void *B;
    void *C;
    int64_t B_cnt, M, N, K;
    int64_t mk, kn, mn;
    bool trans_a, trans_b;
} RtBmmPoolCtx;

static void rt_bmm_pool_task(void *ctx, int tid, int nthreads) {
    RtBmmPoolCtx *c = (RtBmmPoolCtx *)ctx;
    int64_t base = c->B_cnt / nthreads;
    int64_t rem = c->B_cnt % nthreads;
    int64_t b0 = (int64_t)tid * base + (tid < rem ? tid : rem);
    int64_t b1 = b0 + base + (tid < rem ? 1 : 0);
    if (c->dtype == DT_F32) {
        const float *ap = (const float *)c->A;
        const float *bp = (const float *)c->B;
        float *cp = (float *)c->C;
        for (int64_t bi = b0; bi < b1; ++bi)
            rt_gemm_f32(ap + bi * c->mk, bp + bi * c->kn, cp + bi * c->mn,
                        c->M, c->N, c->K, c->trans_a, c->trans_b);
    } else if (c->dtype == DT_F64) {
        const double *ap = (const double *)c->A;
        const double *bp = (const double *)c->B;
        double *cp = (double *)c->C;
        for (int64_t bi = b0; bi < b1; ++bi)
            rt_gemm_f64(ap + bi * c->mk, bp + bi * c->kn, cp + bi * c->mn,
                        c->M, c->N, c->K, c->trans_a, c->trans_b);
    } else if (c->dtype == DT_F16) {
        const uint16_t *ap = (const uint16_t *)c->A;
        const uint16_t *bp = (const uint16_t *)c->B;
        uint16_t *cp = (uint16_t *)c->C;
        for (int64_t bi = b0; bi < b1; ++bi)
            rt_gemm_f16_range(ap + bi * c->mk, bp + bi * c->kn, cp + bi * c->mn,
                              c->M, c->N, c->K, c->trans_a, c->trans_b, 0, c->M);
    } else {
        const uint16_t *ap = (const uint16_t *)c->A;
        const uint16_t *bp = (const uint16_t *)c->B;
        uint16_t *cp = (uint16_t *)c->C;
        for (int64_t bi = b0; bi < b1; ++bi)
            rt_gemm_bf16_range(ap + bi * c->mk, bp + bi * c->kn, cp + bi * c->mn,
                               c->M, c->N, c->K, c->trans_a, c->trans_b, 0, c->M);
    }
}

static bool rt_op_bmm(RtState *st, const RtSlot *a, const RtSlot *b,
                      int64_t B, int64_t M, int64_t N, int64_t K, bool trans_a, bool trans_b,
                      uint64_t *out_h, char *errcode, char *errbuf, size_t errsz) {
    if (st->is_cuda || (a && a->is_cuda) || (b && b->is_cuda))
        return rt_op_err(errcode, errbuf, errsz, "ERR_INVALID_ARG", "CPU op not supported on CUDA backend");
    if (!a || !b || a->dtype != b->dtype ||
        (a->dtype != DT_F32 && a->dtype != DT_F64 && a->dtype != DT_F16 && a->dtype != DT_BF16))
        return rt_op_err(errcode, errbuf, errsz, "BAD_DTYPE", "bmm requires matching f32/f64/f16/bf16");
    int64_t mk = 0, bmk = 0, kn = 0, bkn = 0, mn = 0, bmn = 0;
    if (B < 0 || M < 0 || N < 0 || K < 0 ||
        __builtin_mul_overflow(M, K, &mk) || __builtin_mul_overflow(B, mk, &bmk) ||
        __builtin_mul_overflow(K, N, &kn) || __builtin_mul_overflow(B, kn, &bkn) ||
        __builtin_mul_overflow(M, N, &mn) || __builtin_mul_overflow(B, mn, &bmn) ||
        a->numel < bmk || b->numel < bkn)
        return rt_op_err(errcode, errbuf, errsz, "SHAPE_MISMATCH", "bmm shape mismatch");
    int slot = rt_alloc_slot(st, a->dtype, bmn, out_h, errbuf, errsz);
    if (slot < 0) return rt_op_err(errcode, NULL, 0, "ALLOC_FAIL", "");
    RtSlot *out = &st->slots[slot];
    if (bmn == 0 || K == 0) return true;
    if (B >= 2 && (double)B * (double)M * (double)N * (double)K >= 262144.0) {
        RtBmmPoolCtx bctx = {
            a->dtype, a->host_ptr, b->host_ptr, out->host_ptr,
            B, M, N, K, mk, kn, mn, trans_a, trans_b
        };
        int max_t = B < RT_POOL_MAX_THREADS ? (int)B : RT_POOL_MAX_THREADS;
        rt_pool_run(&st->pool, max_t, rt_bmm_pool_task, &bctx);
    } else if (a->dtype == DT_F32) {
        const float *ap = (const float *)a->host_ptr;
        const float *bp = (const float *)b->host_ptr;
        float *cp = (float *)out->host_ptr;
        for (int64_t bi = 0; bi < B; ++bi)
            rt_gemm_f32(ap + bi * mk, bp + bi * kn, cp + bi * mn, M, N, K, trans_a, trans_b);
    } else if (a->dtype == DT_F64) {
        const double *ap = (const double *)a->host_ptr;
        const double *bp = (const double *)b->host_ptr;
        double *cp = (double *)out->host_ptr;
        for (int64_t bi = 0; bi < B; ++bi)
            rt_gemm_f64(ap + bi * mk, bp + bi * kn, cp + bi * mn, M, N, K, trans_a, trans_b);
    } else if (a->dtype == DT_F16) {
        const uint16_t *ap = (const uint16_t *)a->host_ptr;
        const uint16_t *bp = (const uint16_t *)b->host_ptr;
        uint16_t *cp = (uint16_t *)out->host_ptr;
        for (int64_t bi = 0; bi < B; ++bi)
            rt_gemm_f16_range(ap + bi * mk, bp + bi * kn, cp + bi * mn, M, N, K, trans_a, trans_b, 0, M);
    } else {
        const uint16_t *ap = (const uint16_t *)a->host_ptr;
        const uint16_t *bp = (const uint16_t *)b->host_ptr;
        uint16_t *cp = (uint16_t *)out->host_ptr;
        for (int64_t bi = 0; bi < B; ++bi)
            rt_gemm_bf16_range(ap + bi * mk, bp + bi * kn, cp + bi * mn, M, N, K, trans_a, trans_b, 0, M);
    }
    return true;
}

/* 10. Reduce axis */
static bool rt_op_reduce_axis(RtState *st, const char *op, const RtSlot *in,
                              int64_t outer, int64_t axis_len, int64_t inner,
                              uint64_t *out_h, char *errcode, char *errbuf, size_t errsz) {
    if (st->is_cuda || (in && in->is_cuda))
        return rt_op_err(errcode, errbuf, errsz, "ERR_INVALID_ARG", "CPU op not supported on CUDA backend");
    if (!op || !in || !rt_is_std_dtype(in->dtype) || outer < 0 || axis_len < 0 || inner < 0)
        return rt_op_err(errcode, errbuf, errsz, "BAD_ARG", "invalid reduce_axis args");
    bool is_sum = (strcmp(op, "sum") == 0);
    bool is_max = (strcmp(op, "max") == 0);
    if (!is_sum && !is_max)
        return rt_op_err(errcode, errbuf, errsz, "BAD_OP", "reduce_axis op must be sum or max");
    if (is_max && axis_len <= 0)
        return rt_op_err(errcode, errbuf, errsz, "BAD_ARG", "reduce max requires axis_len > 0");
    int64_t oa = 0, oai = 0, oi = 0;
    if (__builtin_mul_overflow(outer, axis_len, &oa) ||
        __builtin_mul_overflow(oa, inner, &oai) ||
        __builtin_mul_overflow(outer, inner, &oi) ||
        oai != in->numel)
        return rt_op_err(errcode, errbuf, errsz, "SHAPE_MISMATCH", "reduce_axis numel mismatch");

    int slot = rt_alloc_slot_ex(st, in->dtype, oi, is_sum && inner > 1, out_h, errbuf, errsz);
    if (slot < 0) return rt_op_err(errcode, NULL, 0, "ALLOC_FAIL", "");
    RtSlot *out = &st->slots[slot];
    if (axis_len == 0 || outer == 0 || inner == 0) {
        if (out->nbytes > 0) memset(out->host_ptr, 0, out->nbytes);
        return true;
    }

    if (in->dtype == DT_F32) {
        const float * __restrict__ ip = (const float *)in->host_ptr;
        float * __restrict__ op_p = (float *)out->host_ptr;
        if (inner == 1) {
            if (is_sum) {
                for (int64_t o = 0; o < outer; ++o) {
                    const float * __restrict__ base = ip + o * axis_len;
                    int64_t a = 0;
                    float acc = 0.0f;
#if defined(__AVX512F__)
                    if (axis_len >= 16) {
                        __m512 vacc = _mm512_setzero_ps();
                        for (; a + 16 <= axis_len; a += 16) {
                            vacc = _mm512_add_ps(vacc, _mm512_loadu_ps(base + a));
                        }
                        acc = _mm512_reduce_add_ps(vacc);
                    }
#endif
                    for (; a < axis_len; ++a) acc += base[a];
                    op_p[o] = acc;
                }
            } else {
                for (int64_t o = 0; o < outer; ++o) {
                    const float * __restrict__ base = ip + o * axis_len;
                    float acc = base[0];
                    for (int64_t a = 1; a < axis_len; ++a) acc = rt_max_f32(acc, base[a]);
                    op_p[o] = acc;
                }
            }
        } else {
            for (int64_t o = 0; o < outer; ++o) {
                float * __restrict__ dst = op_p + o * inner;
                const float * __restrict__ base = ip + o * axis_len * inner;
                if (is_sum) {
                    for (int64_t a = 0; a < axis_len; ++a) {
                        const float * __restrict__ src = base + a * inner;
                        int64_t i = 0;
#if defined(__AVX512F__)
                        for (; i + 16 <= inner; i += 16) {
                            _mm512_storeu_ps(dst + i, _mm512_add_ps(_mm512_loadu_ps(dst + i), _mm512_loadu_ps(src + i)));
                        }
#endif
                        for (; i < inner; ++i) dst[i] += src[i];
                    }
                } else {
                    memcpy(dst, base, (size_t)inner * sizeof(float));
                    for (int64_t a = 1; a < axis_len; ++a) {
                        const float * __restrict__ src = base + a * inner;
                        for (int64_t i = 0; i < inner; ++i) dst[i] = rt_max_f32(dst[i], src[i]);
                    }
                }
            }
        }
    } else if (in->dtype == DT_F64) {
        if (is_sum && inner == 1 && out->nbytes > 0) memset(out->host_ptr, 0, out->nbytes);
        const double *ip = (const double *)in->host_ptr;
        double *op_p = (double *)out->host_ptr;
        for (int64_t o = 0; o < outer; ++o) {
            double *dst = op_p + o * inner;
            const double *base = ip + o * axis_len * inner;
            if (is_sum) {
                for (int64_t a = 0; a < axis_len; ++a) {
                    const double *src = base + a * inner;
                    int64_t i = 0;
#if defined(__AVX512F__)
                    for (; i + 8 <= inner; i += 8) {
                        _mm512_storeu_pd(dst + i, _mm512_add_pd(_mm512_loadu_pd(dst + i), _mm512_loadu_pd(src + i)));
                    }
#endif
                    for (; i < inner; ++i) dst[i] += src[i];
                }
            } else {
                for (int64_t i = 0; i < inner; ++i) dst[i] = base[i];
                for (int64_t a = 1; a < axis_len; ++a)
                    for (int64_t i = 0; i < inner; ++i) dst[i] = rt_max_f64(dst[i], base[a * inner + i]);
            }
        }
    } else if (in->dtype == DT_F16 || in->dtype == DT_BF16) {
        const uint16_t *ip = (const uint16_t *)in->host_ptr;
        uint16_t *op_p = (uint16_t *)out->host_ptr;
        bool is_f16 = (in->dtype == DT_F16);
        for (int64_t o = 0; o < outer; ++o) {
            uint16_t *dst = op_p + o * inner;
            const uint16_t *base = ip + o * axis_len * inner;
            for (int64_t i = 0; i < inner; ++i) {
                if (is_sum) {
                    float acc = 0.0f;
                    for (int64_t a = 0; a < axis_len; ++a) {
                        uint16_t bits = base[a * inner + i];
                        acc += is_f16 ? rt_f16_to_f32(bits) : rt_bf16_to_f32(bits);
                    }
                    dst[i] = is_f16 ? rt_f32_to_f16(acc) : rt_f32_to_bf16(acc);
                } else {
                    uint16_t b0 = base[i];
                    float acc = is_f16 ? rt_f16_to_f32(b0) : rt_bf16_to_f32(b0);
                    for (int64_t a = 1; a < axis_len; ++a) {
                        uint16_t bits = base[a * inner + i];
                        float v = is_f16 ? rt_f16_to_f32(bits) : rt_bf16_to_f32(bits);
                        acc = rt_max_f32(acc, v);
                    }
                    dst[i] = is_f16 ? rt_f32_to_f16(acc) : rt_f32_to_bf16(acc);
                }
            }
        }
    } else if (in->dtype == DT_I32 || in->dtype == DT_I64) {
        for (int64_t o = 0; o < outer; ++o) {
            for (int64_t i = 0; i < inner; ++i) {
                int64_t acc = is_sum ? 0 : rt_get_i64(in, o * axis_len * inner + i);
                int64_t start = is_sum ? 0 : 1;
                for (int64_t a = start; a < axis_len; ++a) {
                    int64_t v = rt_get_i64(in, (o * axis_len + a) * inner + i);
                    acc = is_sum ? (int64_t)((uint64_t)acc + (uint64_t)v) : (v > acc ? v : acc);
                }
                rt_set_i64(out, o * inner + i, acc);
            }
        }
    } else {
        for (int64_t o = 0; o < outer; ++o) {
            for (int64_t i = 0; i < inner; ++i) {
                uint64_t acc = is_sum ? 0 : rt_get_u64(in, o * axis_len * inner + i);
                int64_t start = is_sum ? 0 : 1;
                for (int64_t a = start; a < axis_len; ++a) {
                    uint64_t v = rt_get_u64(in, (o * axis_len + a) * inner + i);
                    acc = is_sum ? (acc + v) : (v > acc ? v : acc);
                }
                rt_set_u64(out, o * inner + i, acc);
            }
        }
    }
    return true;
}

/* 11. Gather */
static bool rt_op_gather(RtState *st, const RtSlot *table, const RtSlot *idx,
                         int64_t rows, int64_t cols, uint64_t *out_h,
                         char *errcode, char *errbuf, size_t errsz) {
    if (st->is_cuda || (table && table->is_cuda) || (idx && idx->is_cuda))
        return rt_op_err(errcode, errbuf, errsz, "ERR_INVALID_ARG", "CPU op not supported on CUDA backend");
    int64_t rc = 0, out_n = 0;
    if (!table || !idx || !rt_is_std_dtype(table->dtype) ||
        (idx->dtype != DT_I32 && idx->dtype != DT_I64) ||
        rows < 0 || cols < 0 ||
        __builtin_mul_overflow(rows, cols, &rc) ||
        __builtin_mul_overflow(idx->numel, cols, &out_n) ||
        table->numel < rc)
        return rt_op_err(errcode, errbuf, errsz, "BAD_ARG", "invalid gather args");
    int slot = rt_alloc_slot_ex(st, table->dtype, out_n, false, out_h, errbuf, errsz);
    if (slot < 0) return rt_op_err(errcode, NULL, 0, "ALLOC_FAIL", "");
    RtSlot *out = &st->slots[slot];
    size_t row_bytes = (size_t)cols * rt_dtype_size(table->dtype);
    const uint8_t *tp = (const uint8_t *)table->host_ptr;
    uint8_t *op_p = (uint8_t *)out->host_ptr;
    for (int64_t i = 0; i < idx->numel; ++i) {
        int64_t r = (idx->dtype == DT_I32) ? (int64_t)((const int32_t *)idx->host_ptr)[i]
                                           : ((const int64_t *)idx->host_ptr)[i];
        if (r < 0 || r >= rows) {
            rt_free_slot_idx(st, slot); *out_h = 0;
            return rt_op_err(errcode, errbuf, errsz, "OOB", "gather index out of bounds");
        }
        if (row_bytes > 0) memcpy(op_p + (size_t)i * row_bytes, tp + (size_t)r * row_bytes, row_bytes);
    }
    return true;
}

/* 12. Scatter add */
static bool rt_op_scatter_add(RtState *st, int64_t rows, int64_t cols,
                              const RtSlot *idx, const RtSlot *src, uint64_t *out_h,
                              char *errcode, char *errbuf, size_t errsz) {
    if (st->is_cuda || (idx && idx->is_cuda) || (src && src->is_cuda))
        return rt_op_err(errcode, errbuf, errsz, "ERR_INVALID_ARG", "CPU op not supported on CUDA backend");
    int64_t ic = 0, rc = 0;
    if (!idx || !src || (idx->dtype != DT_I32 && idx->dtype != DT_I64) ||
        (src->dtype != DT_F32 && src->dtype != DT_F64 && src->dtype != DT_F16 && src->dtype != DT_BF16) ||
        rows < 0 || cols < 0 ||
        __builtin_mul_overflow(idx->numel, cols, &ic) ||
        __builtin_mul_overflow(rows, cols, &rc) ||
        src->numel != ic)
        return rt_op_err(errcode, errbuf, errsz, "BAD_ARG", "invalid scatter_add args");
    int slot = rt_alloc_slot(st, src->dtype, rc, out_h, errbuf, errsz);
    if (slot < 0) return rt_op_err(errcode, NULL, 0, "ALLOC_FAIL", "");
    RtSlot *out = &st->slots[slot];
    if (out->nbytes > 0) memset(out->host_ptr, 0, out->nbytes);
    if (src->dtype == DT_F16 || src->dtype == DT_BF16) {
        bool is_f16 = (src->dtype == DT_F16);
        float *acc = (float *)calloc((size_t)(rc > 0 ? rc : 1), sizeof(float));
        if (!acc) {
            rt_free_slot_idx(st, slot); *out_h = 0;
            return rt_op_err(errcode, errbuf, errsz, "ALLOC_FAIL", "scatter_add f32 accumulator OOM");
        }
        for (int64_t i = 0; i < idx->numel; ++i) {
            int64_t r = (idx->dtype == DT_I32) ? (int64_t)((const int32_t *)idx->host_ptr)[i]
                                               : ((const int64_t *)idx->host_ptr)[i];
            if (r < 0 || r >= rows) {
                free(acc);
                rt_free_slot_idx(st, slot); *out_h = 0;
                return rt_op_err(errcode, errbuf, errsz, "OOB", "scatter_add index out of bounds");
            }
            const uint16_t *sp = (const uint16_t *)src->host_ptr + i * cols;
            float *dp = acc + r * cols;
            for (int64_t c = 0; c < cols; ++c) {
                dp[c] += is_f16 ? rt_f16_to_f32(sp[c]) : rt_bf16_to_f32(sp[c]);
            }
        }
        uint16_t *op_p = (uint16_t *)out->host_ptr;
        for (int64_t j = 0; j < rc; ++j) {
            op_p[j] = is_f16 ? rt_f32_to_f16(acc[j]) : rt_f32_to_bf16(acc[j]);
        }
        free(acc);
        return true;
    }
    for (int64_t i = 0; i < idx->numel; ++i) {
        int64_t r = (idx->dtype == DT_I32) ? (int64_t)((const int32_t *)idx->host_ptr)[i]
                                           : ((const int64_t *)idx->host_ptr)[i];
        if (r < 0 || r >= rows) {
            rt_free_slot_idx(st, slot); *out_h = 0;
            return rt_op_err(errcode, errbuf, errsz, "OOB", "scatter_add index out of bounds");
        }
        if (src->dtype == DT_F32) {
            const float *sp = (const float *)src->host_ptr + i * cols;
            float *dp = (float *)out->host_ptr + r * cols;
            for (int64_t c = 0; c < cols; ++c) dp[c] += sp[c];
        } else {
            const double *sp = (const double *)src->host_ptr + i * cols;
            double *dp = (double *)out->host_ptr + r * cols;
            for (int64_t c = 0; c < cols; ++c) dp[c] += sp[c];
        }
    }
    return true;
}

/* -------------------------------------------------------------------------
 * M9: Deterministic Quantization, QGEMM (AVX-512 VNNI/F, AVX2, Scalar),
 *     Typed KV Pool Allocation/Apply, and Ragged GQA PagedAttention
 * ------------------------------------------------------------------------- */

typedef enum {
    RT_QUANT_NONE = 0,
    RT_QUANT_Q8_0 = 1,
    RT_QUANT_Q8_VNNI = 2,
    RT_QUANT_Q4_G32 = 3,
    RT_QUANT_Q4_G64 = 4,
    RT_QUANT_Q4_G128 = 5
} RtQuantScheme;

typedef enum {
    RT_QGEMM_IMPL_SCALAR = 0,
    RT_QGEMM_IMPL_AVX2 = 1,
    RT_QGEMM_IMPL_AVX512 = 2
} RtQgemmImpl;

static inline bool rt_parse_quant_pack_scheme(const char *s, int64_t group_size,
                                              RtQuantScheme *out_scheme, int64_t *out_g) {
    if (!s) return false;
    if (strcmp(s, "q8_0") == 0) {
        if (group_size != 0) return false;
        *out_scheme = RT_QUANT_Q8_0;
        *out_g = 0;
        return true;
    }
    if (strcmp(s, "q4_g32") == 0) {
        if (group_size != 32) return false;
        *out_scheme = RT_QUANT_Q4_G32;
        *out_g = 32;
        return true;
    }
    if (strcmp(s, "q4_g64") == 0) {
        if (group_size != 64) return false;
        *out_scheme = RT_QUANT_Q4_G64;
        *out_g = 64;
        return true;
    }
    if (strcmp(s, "q4_g128") == 0) {
        if (group_size != 128) return false;
        *out_scheme = RT_QUANT_Q4_G128;
        *out_g = 128;
        return true;
    }
    return false;
}

static inline bool rt_parse_qgemm_mode(const char *s, RtQuantScheme *out_mode, int64_t *out_g) {
    if (!s) return false;
    if (strcmp(s, "q8_0") == 0) { *out_mode = RT_QUANT_Q8_0; *out_g = 0; return true; }
    if (strcmp(s, "q8_vnni") == 0) { *out_mode = RT_QUANT_Q8_VNNI; *out_g = 0; return true; }
    if (strcmp(s, "q4_g32") == 0) { *out_mode = RT_QUANT_Q4_G32; *out_g = 32; return true; }
    if (strcmp(s, "q4_g64") == 0) { *out_mode = RT_QUANT_Q4_G64; *out_g = 64; return true; }
    if (strcmp(s, "q4_g128") == 0) { *out_mode = RT_QUANT_Q4_G128; *out_g = 128; return true; }
    return false;
}

static inline RtQgemmImpl rt_qgemm_select_impl(void) {
    const char *env = getenv("ALIEN_ML_QGEMM_IMPL");
    if (env && env[0] != '\0') {
        if (strcmp(env, "scalar") == 0) return RT_QGEMM_IMPL_SCALAR;
        if (strcmp(env, "avx2") == 0) {
#if defined(__AVX2__)
            return RT_QGEMM_IMPL_AVX2;
#else
            return RT_QGEMM_IMPL_SCALAR;
#endif
        }
        if (strcmp(env, "avx512") == 0) {
#if defined(__AVX512F__)
            return RT_QGEMM_IMPL_AVX512;
#elif defined(__AVX2__)
            return RT_QGEMM_IMPL_AVX2;
#else
            return RT_QGEMM_IMPL_SCALAR;
#endif
        }
    }
#if defined(__AVX512F__)
    return RT_QGEMM_IMPL_AVX512;
#elif defined(__AVX2__)
    return RT_QGEMM_IMPL_AVX2;
#else
    return RT_QGEMM_IMPL_SCALAR;
#endif
}

/* Portable IEEE-754 integer-bit round-to-nearest-even (independent of fesetround & roundf). */
static inline int32_t rt_rne_i32(float x) {
    uint32_t u = 0;
    memcpy(&u, &x, sizeof(u));
    uint32_t sign = u >> 31;
    uint32_t exp = (u >> 23) & 0xFFu;
    uint32_t frac = u & 0x7FFFFFu;
    if (exp == 0xFFu) return 0;
    int32_t e = (int32_t)exp - 127;
    if (e < -1) return 0;
    if (e == -1) {
        if (frac == 0u) return 0;
        return sign ? -1 : 1;
    }
    if (e >= 31) {
        return sign ? INT32_MIN : INT32_MAX;
    }
    if (e >= 23) {
        uint32_t mag = (0x800000u | frac) << (uint32_t)(e - 23);
        return sign ? -(int32_t)mag : (int32_t)mag;
    }
    uint32_t sig = 0x800000u | frac;
    uint32_t shift = (uint32_t)(23 - e);
    uint32_t ipart = sig >> shift;
    uint32_t rem = sig & ((1u << shift) - 1u);
    uint32_t half = 1u << (shift - 1u);
    if (rem > half || (rem == half && (ipart & 1u) != 0u)) {
        ipart++;
    }
    return sign ? -(int32_t)ipart : (int32_t)ipart;
}

/* Shared deterministic scale helper used by QUANT_PACK_W, QUANT_PACK_S, and q8_vnni.
 * Fails closed (returns false) on any NaN or +/-Inf; canonicalizes -0.0f to +0.0f. */
static inline bool rt_quant_compute_scale_f32(const float *data, int64_t len, float qmax,
                                              float *out_scale, bool *out_all_zero) {
    float amax = 0.0f;
    for (int64_t i = 0; i < len; ++i) {
        float x = data[i];
        if (!isfinite(x)) return false;
        if (x == 0.0f) x = 0.0f;
        float ax = (x < 0.0f) ? -x : x;
        if (ax > amax) amax = ax;
    }
    if (out_all_zero) *out_all_zero = (amax == 0.0f);
    if (amax == 0.0f) {
        *out_scale = 1.0f;
    } else {
        float sc = amax / qmax;
        *out_scale = (sc > 0.0f && isfinite(sc)) ? sc : 1.0f;
    }
    return true;
}

#if defined(__AVX512F__)
static inline float rt_avx512_hsum_ps(__m512 v) {
    __m256 lo = _mm512_castps512_ps256(v);
    __m256 hi = _mm512_extractf32x8_ps(v, 1);
    __m256 s8 = _mm256_add_ps(lo, hi);
    __m128 lo4 = _mm256_castps256_ps128(s8);
    __m128 hi4 = _mm256_extractf128_ps(s8, 1);
    __m128 s4 = _mm_add_ps(lo4, hi4);
    __m128 shuf = _mm_movehdup_ps(s4);
    s4 = _mm_add_ps(s4, shuf);
    shuf = _mm_movehl_ps(shuf, s4);
    s4 = _mm_add_ss(s4, shuf);
    return _mm_cvtss_f32(s4);
}
#endif

#if defined(__AVX512VNNI__) && defined(__AVX512BW__) && defined(__AVX512F__)
static inline int32_t rt_avx512_hsum_epi32(__m512i v) {
    __m256i lo = _mm512_castsi512_si256(v);
    __m256i hi = _mm512_extracti32x8_epi32(v, 1);
    __m256i s8 = _mm256_add_epi32(lo, hi);
    __m128i lo4 = _mm256_castsi256_si128(s8);
    __m128i hi4 = _mm256_extracti128_si256(s8, 1);
    __m128i s4 = _mm_add_epi32(lo4, hi4);
    s4 = _mm_add_epi32(s4, _mm_srli_si128(s4, 8));
    s4 = _mm_add_epi32(s4, _mm_srli_si128(s4, 4));
    return _mm_cvtsi128_si32(s4);
}
#endif

#if defined(__AVX2__)
static inline float rt_avx2_hsum_ps(__m256 v) {
    __m128 lo = _mm256_castps256_ps128(v);
    __m128 hi = _mm256_extractf128_ps(v, 1);
    __m128 s = _mm_add_ps(lo, hi);
    __m128 shuf = _mm_movehdup_ps(s);
    s = _mm_add_ps(s, shuf);
    shuf = _mm_movehl_ps(shuf, s);
    s = _mm_add_ss(s, shuf);
    return _mm_cvtss_f32(s);
}

static inline int32_t rt_avx2_hsum_epi32(__m256i v) {
    __m128i lo = _mm256_castsi256_si128(v);
    __m128i hi = _mm256_extracti128_si256(v, 1);
    __m128i s = _mm_add_epi32(lo, hi);
    s = _mm_add_epi32(s, _mm_srli_si128(s, 8));
    s = _mm_add_epi32(s, _mm_srli_si128(s, 4));
    return _mm_cvtsi128_si32(s);
}
#endif

/* 13a. QUANT_PACK_W & QUANT_PACK_S */
typedef struct {
    const float *src;
    uint8_t *out_u8;
    float *out_f32;
    RtQuantScheme scheme;
    int64_t n;
    int64_t k;
    int64_t group_size;
    bool pack_weights;
    _Atomic bool non_finite;
} RtQuantPackTask;

static void rt_quant_pack_worker(void *arg, int tid, int nthreads) {
    RtQuantPackTask *t = (RtQuantPackTask *)arg;
    int64_t n0 = (t->n * tid) / nthreads;
    int64_t n1 = (t->n * (tid + 1)) / nthreads;
    int64_t k = t->k;
    int64_t gsz = t->group_size;

    if (t->scheme == RT_QUANT_Q8_0) {
        for (int64_t row = n0; row < n1; ++row) {
            const float *srow = t->src + row * k;
            float sc = 1.0f;
            if (!rt_quant_compute_scale_f32(srow, k, 127.0f, &sc, NULL)) {
                atomic_store_explicit(&t->non_finite, true, memory_order_relaxed);
                return;
            }
            if (!t->pack_weights) {
                t->out_f32[row] = sc;
            } else {
                uint8_t *drow = t->out_u8 + row * k;
                for (int64_t j = 0; j < k; ++j) {
                    float x = srow[j];
                    if (x == 0.0f) x = 0.0f;
                    int32_t q = rt_rne_i32(x / sc);
                    if (q < -127) q = -127;
                    if (q > 127) q = 127;
                    drow[j] = (uint8_t)(int8_t)q;
                }
            }
        }
    } else {
        int64_t ng = k / gsz;
        int64_t half_k = k / 2;
        int64_t half_g = gsz / 2;
        for (int64_t row = n0; row < n1; ++row) {
            const float *srow = t->src + row * k;
            for (int64_t g = 0; g < ng; ++g) {
                const float *sg = srow + g * gsz;
                float sc = 1.0f;
                if (!rt_quant_compute_scale_f32(sg, gsz, 7.0f, &sc, NULL)) {
                    atomic_store_explicit(&t->non_finite, true, memory_order_relaxed);
                    return;
                }
                if (!t->pack_weights) {
                    t->out_f32[row * ng + g] = sc;
                } else {
                    uint8_t *dg = t->out_u8 + row * half_k + g * half_g;
                    for (int64_t i = 0; i < half_g; ++i) {
                        float x0 = sg[2 * i];
                        float x1 = sg[2 * i + 1];
                        if (x0 == 0.0f) x0 = 0.0f;
                        if (x1 == 0.0f) x1 = 0.0f;
                        int32_t q0 = rt_rne_i32(x0 / sc);
                        int32_t q1 = rt_rne_i32(x1 / sc);
                        if (q0 < -7) q0 = -7;
                        if (q0 > 7) q0 = 7;
                        if (q1 < -7) q1 = -7;
                        if (q1 > 7) q1 = 7;
                        uint8_t lo = (uint8_t)(q0 + 8);
                        uint8_t hi = (uint8_t)(q1 + 8);
                        dg[i] = (uint8_t)((lo & 0x0Fu) | ((hi & 0x0Fu) << 4));
                    }
                }
            }
        }
    }
}

static bool rt_op_quant_pack(RtState *st, bool pack_weights, const char *scheme_str,
                             const RtSlot *src, int64_t n, int64_t k, int64_t group_size,
                             uint64_t *out_h, char *errcode, char *errbuf, size_t errsz) {
    if (st->is_cuda || (src && src->is_cuda))
        return rt_op_err(errcode, errbuf, errsz, "UNSUPPORTED_BACKEND", "QUANT_PACK is CPU-only");
    if (!src)
        return rt_op_err(errcode, errbuf, errsz, "BAD_HANDLE", "invalid source handle");
    if (src->dtype != DT_F32)
        return rt_op_err(errcode, errbuf, errsz, "BAD_DTYPE", "QUANT_PACK requires f32 source");
    RtQuantScheme scheme = RT_QUANT_NONE;
    int64_t gsz = 0;
    if (!rt_parse_quant_pack_scheme(scheme_str, group_size, &scheme, &gsz))
        return rt_op_err(errcode, errbuf, errsz, "BAD_ARGS", "invalid scheme or group_size");
    if (n < 1 || k < 1)
        return rt_op_err(errcode, errbuf, errsz, "BAD_ARGS", "n and k must be >= 1");
    if (scheme != RT_QUANT_Q8_0 && (k % gsz) != 0)
        return rt_op_err(errcode, errbuf, errsz, "BAD_SHAPE", "k must be divisible by group_size");
    int64_t nk = 0;
    if (__builtin_mul_overflow(n, k, &nk))
        return rt_op_err(errcode, errbuf, errsz, "OVERFLOW", "n*k overflow");
    if (src->numel != nk)
        return rt_op_err(errcode, errbuf, errsz, "BAD_SHAPE", "source numel != n*k");

    RtDtype out_dt = pack_weights ? DT_U8 : DT_F32;
    int64_t out_numel = 0;
    if (scheme == RT_QUANT_Q8_0) {
        out_numel = pack_weights ? nk : n;
    } else {
        if (pack_weights) {
            if (__builtin_mul_overflow(n, k / 2, &out_numel))
                return rt_op_err(errcode, errbuf, errsz, "OVERFLOW", "packed byte size overflow");
        } else {
            if (__builtin_mul_overflow(n, k / gsz, &out_numel))
                return rt_op_err(errcode, errbuf, errsz, "OVERFLOW", "scale count overflow");
        }
    }

    int slot = rt_alloc_slot_ex(st, out_dt, out_numel, false, out_h, errbuf, errsz);
    if (slot < 0) return rt_op_err(errcode, NULL, 0, "OOM", "");
    RtSlot *out = &st->slots[slot];

    RtQuantPackTask task;
    task.src = (const float *)src->host_ptr;
    task.out_u8 = pack_weights ? (uint8_t *)out->host_ptr : NULL;
    task.out_f32 = pack_weights ? NULL : (float *)out->host_ptr;
    task.scheme = scheme;
    task.n = n;
    task.k = k;
    task.group_size = gsz;
    task.pack_weights = pack_weights;
    atomic_init(&task.non_finite, false);

    int max_t = (nk >= 32768 && n >= 4) ? (n < RT_POOL_MAX_THREADS ? (int)n : RT_POOL_MAX_THREADS) : 1;
    rt_pool_run(&st->pool, max_t, rt_quant_pack_worker, &task);

    if (atomic_load_explicit(&task.non_finite, memory_order_acquire)) {
        rt_free_slot_idx(st, slot);
        *out_h = 0;
        return rt_op_err(errcode, errbuf, errsz, "NON_FINITE", "NaN or Inf in QUANT_PACK source");
    }
    return true;
}

/* 13b. QGEMM (q8_0, q8_vnni, q4_g32/g64/g128) */
static inline float rt_dot_q8_f32_row(const float *a, const int8_t *w, int64_t k, RtQgemmImpl impl) {
    int64_t j = 0;
    float acc = 0.0f;
#if defined(__AVX512F__)
    if (impl == RT_QGEMM_IMPL_AVX512) {
        __m512 vsum0 = _mm512_setzero_ps();
        __m512 vsum1 = _mm512_setzero_ps();
        for (; j + 32 <= k; j += 32) {
            __m128i w0_8 = _mm_loadu_si128((const __m128i *)(const void *)(w + j));
            __m128i w1_8 = _mm_loadu_si128((const __m128i *)(const void *)(w + j + 16));
            __m512 w0 = _mm512_cvtepi32_ps(_mm512_cvtepi8_epi32(w0_8));
            __m512 w1 = _mm512_cvtepi32_ps(_mm512_cvtepi8_epi32(w1_8));
            __m512 a0 = _mm512_loadu_ps(a + j);
            __m512 a1 = _mm512_loadu_ps(a + j + 16);
            vsum0 = _mm512_add_ps(vsum0, _mm512_mul_ps(a0, w0));
            vsum1 = _mm512_add_ps(vsum1, _mm512_mul_ps(a1, w1));
        }
        for (; j + 16 <= k; j += 16) {
            __m128i w0_8 = _mm_loadu_si128((const __m128i *)(const void *)(w + j));
            __m512 w0 = _mm512_cvtepi32_ps(_mm512_cvtepi8_epi32(w0_8));
            __m512 a0 = _mm512_loadu_ps(a + j);
            vsum0 = _mm512_add_ps(vsum0, _mm512_mul_ps(a0, w0));
        }
        acc = rt_avx512_hsum_ps(_mm512_add_ps(vsum0, vsum1));
        for (; j < k; ++j) acc += a[j] * (float)w[j];
        return acc;
    }
#endif
#if defined(__AVX2__)
    if (impl == RT_QGEMM_IMPL_AVX2) {
        __m256 vsum = _mm256_setzero_ps();
        for (; j + 8 <= k; j += 8) {
            __m128i w8 = _mm_loadl_epi64((const __m128i *)(const void *)(w + j));
            __m256 wf = _mm256_cvtepi32_ps(_mm256_cvtepi8_epi32(w8));
            __m256 af = _mm256_loadu_ps(a + j);
            vsum = _mm256_add_ps(vsum, _mm256_mul_ps(af, wf));
        }
        acc = rt_avx2_hsum_ps(vsum);
        for (; j < k; ++j) acc += a[j] * (float)w[j];
        return acc;
    }
#endif
    (void)impl;
    for (; j < k; ++j) acc += a[j] * (float)w[j];
    return acc;
}

static inline float rt_dot_q4_group_f32(const float *ag, const uint8_t *wg, int64_t gsz, RtQgemmImpl impl) {
    int64_t j = 0;
    float acc = 0.0f;
#if defined(__AVX512F__)
    if (impl == RT_QGEMM_IMPL_AVX512) {
        __m512 vsum = _mm512_setzero_ps();
        const __m128i mask0f = _mm_set1_epi8(0x0F);
        const __m512i bias8 = _mm512_set1_epi32(8);
        for (; j + 16 <= gsz; j += 16) {
            __m128i b8 = _mm_loadl_epi64((const __m128i *)(const void *)(wg + (j >> 1)));
            __m128i lo = _mm_and_si128(b8, mask0f);
            __m128i hi = _mm_and_si128(_mm_srli_epi16(b8, 4), mask0f);
            __m128i nibs = _mm_unpacklo_epi8(lo, hi);
            __m512i wi = _mm512_sub_epi32(_mm512_cvtepu8_epi32(nibs), bias8);
            __m512 wf = _mm512_cvtepi32_ps(wi);
            __m512 af = _mm512_loadu_ps(ag + j);
            vsum = _mm512_add_ps(vsum, _mm512_mul_ps(af, wf));
        }
        acc = rt_avx512_hsum_ps(vsum);
        for (; j < gsz; j += 2) {
            uint8_t b = wg[j >> 1];
            acc += ag[j] * (float)((int)(b & 0x0Fu) - 8);
            acc += ag[j + 1] * (float)((int)((b >> 4) & 0x0Fu) - 8);
        }
        return acc;
    }
#endif
#if defined(__AVX2__)
    if (impl == RT_QGEMM_IMPL_AVX2) {
        __m256 vsum = _mm256_setzero_ps();
        const __m128i mask0f = _mm_set1_epi8(0x0F);
        const __m256i bias8 = _mm256_set1_epi32(8);
        for (; j + 8 <= gsz; j += 8) {
            uint32_t p4 = 0;
            memcpy(&p4, wg + (j >> 1), 4);
            __m128i b4 = _mm_cvtsi32_si128((int)p4);
            __m128i lo = _mm_and_si128(b4, mask0f);
            __m128i hi = _mm_and_si128(_mm_srli_epi16(b4, 4), mask0f);
            __m128i nibs = _mm_unpacklo_epi8(lo, hi);
            __m256i wi = _mm256_sub_epi32(_mm256_cvtepu8_epi32(nibs), bias8);
            __m256 wf = _mm256_cvtepi32_ps(wi);
            __m256 af = _mm256_loadu_ps(ag + j);
            vsum = _mm256_add_ps(vsum, _mm256_mul_ps(af, wf));
        }
        acc = rt_avx2_hsum_ps(vsum);
        for (; j < gsz; j += 2) {
            uint8_t b = wg[j >> 1];
            acc += ag[j] * (float)((int)(b & 0x0Fu) - 8);
            acc += ag[j + 1] * (float)((int)((b >> 4) & 0x0Fu) - 8);
        }
        return acc;
    }
#endif
    (void)impl;
    for (; j < gsz; j += 2) {
        uint8_t b = wg[j >> 1];
        float q0 = (float)((int)(b & 0x0Fu) - 8);
        float q1 = (float)((int)((b >> 4) & 0x0Fu) - 8);
        acc += ag[j] * q0;
        acc += ag[j + 1] * q1;
    }
    return acc;
}

/* Overflow-safe chunked u8 * i8 - 128 * w_sum integer dot product (bit-identical across tiers). */
static inline int64_t rt_dot_q8_vnni_row(const uint8_t *au, const int8_t *wi, int64_t k, RtQgemmImpl impl) {
    const int64_t CHUNK = 16384;
    int64_t total_dot = 0;
    for (int64_t k0 = 0; k0 < k; k0 += CHUNK) {
        int64_t k1 = k0 + CHUNK;
        if (k1 > k) k1 = k;
        int32_t raw_dot = 0;
        int32_t w_sum = 0;
        int64_t j = k0;
#if defined(__AVX512VNNI__) && defined(__AVX512BW__) && defined(__AVX512F__)
        if (impl == RT_QGEMM_IMPL_AVX512) {
            __m512i dot_acc = _mm512_setzero_si512();
            __m512i wsum_acc = _mm512_setzero_si512();
            const __m512i ones_u8 = _mm512_set1_epi8(1);
            for (; j + 64 <= k1; j += 64) {
                __m512i va = _mm512_loadu_si512((const void *)(au + j));
                __m512i vw = _mm512_loadu_si512((const void *)(wi + j));
                dot_acc = _mm512_dpbusd_epi32(dot_acc, va, vw);
                wsum_acc = _mm512_dpbusd_epi32(wsum_acc, ones_u8, vw);
            }
            raw_dot = rt_avx512_hsum_epi32(dot_acc);
            w_sum = rt_avx512_hsum_epi32(wsum_acc);
            for (; j < k1; ++j) {
                raw_dot += (int32_t)au[j] * (int32_t)wi[j];
                w_sum += (int32_t)wi[j];
            }
            total_dot += (int64_t)raw_dot - 128LL * (int64_t)w_sum;
            continue;
        }
#endif
#if defined(__AVX2__)
        if (impl == RT_QGEMM_IMPL_AVX2 || impl == RT_QGEMM_IMPL_AVX512) {
            __m256i dot_acc = _mm256_setzero_si256();
            __m256i wsum_acc = _mm256_setzero_si256();
            const __m256i ones16 = _mm256_set1_epi16(1);
            for (; j + 16 <= k1; j += 16) {
                __m128i va8 = _mm_loadu_si128((const __m128i *)(const void *)(au + j));
                __m128i vw8 = _mm_loadu_si128((const __m128i *)(const void *)(wi + j));
                __m256i va16 = _mm256_cvtepu8_epi16(va8);
                __m256i vw16 = _mm256_cvtepi8_epi16(vw8);
                dot_acc = _mm256_add_epi32(dot_acc, _mm256_madd_epi16(va16, vw16));
                wsum_acc = _mm256_add_epi32(wsum_acc, _mm256_madd_epi16(ones16, vw16));
            }
            raw_dot = rt_avx2_hsum_epi32(dot_acc);
            w_sum = rt_avx2_hsum_epi32(wsum_acc);
            for (; j < k1; ++j) {
                raw_dot += (int32_t)au[j] * (int32_t)wi[j];
                w_sum += (int32_t)wi[j];
            }
            total_dot += (int64_t)raw_dot - 128LL * (int64_t)w_sum;
            continue;
        }
#endif
        (void)impl;
        for (; j < k1; ++j) {
            raw_dot += (int32_t)au[j] * (int32_t)wi[j];
            w_sum += (int32_t)wi[j];
        }
        total_dot += (int64_t)raw_dot - 128LL * (int64_t)w_sum;
    }
    return total_dot;
}

typedef struct {
    const float *a;
    const uint8_t *a_u8;
    const float *a_scales;
    const uint8_t *a_zero;
    const uint8_t *qw;
    const float *sw;
    float *out;
    RtQuantScheme mode;
    RtQgemmImpl impl;
    int64_t m;
    int64_t n;
    int64_t k;
    int64_t group_size;
} RtQgemmTask;

static void rt_qgemm_worker(void *arg, int tid, int nthreads) {
    RtQgemmTask *t = (RtQgemmTask *)arg;
    int64_t n0 = (t->n * tid) / nthreads;
    int64_t n1 = (t->n * (tid + 1)) / nthreads;
    int64_t m = t->m;
    int64_t n = t->n;
    int64_t k = t->k;
    RtQgemmImpl impl = t->impl;

    if (t->mode == RT_QUANT_Q8_0) {
        const int8_t *wi = (const int8_t *)t->qw;
        for (int64_t mi = 0; mi < m; ++mi) {
            const float *arow = t->a + mi * k;
            float *crow = t->out + mi * n;
            int64_t ni = n0;
#if defined(__AVX512F__)
            if (impl == RT_QGEMM_IMPL_AVX512 && m <= 4) {
                for (; ni + 4 <= n1; ni += 4) {
                    const int8_t *w0 = wi + (ni + 0) * k;
                    const int8_t *w1 = wi + (ni + 1) * k;
                    const int8_t *w2 = wi + (ni + 2) * k;
                    const int8_t *w3 = wi + (ni + 3) * k;
                    __m512 s0 = _mm512_setzero_ps();
                    __m512 s1 = _mm512_setzero_ps();
                    __m512 s2 = _mm512_setzero_ps();
                    __m512 s3 = _mm512_setzero_ps();
                    int64_t j = 0;
                    for (; j + 16 <= k; j += 16) {
                        __m512 va = _mm512_loadu_ps(arow + j);
                        __m512 vw0 = _mm512_cvtepi32_ps(_mm512_cvtepi8_epi32(_mm_loadu_si128((const __m128i *)(const void *)(w0 + j))));
                        __m512 vw1 = _mm512_cvtepi32_ps(_mm512_cvtepi8_epi32(_mm_loadu_si128((const __m128i *)(const void *)(w1 + j))));
                        __m512 vw2 = _mm512_cvtepi32_ps(_mm512_cvtepi8_epi32(_mm_loadu_si128((const __m128i *)(const void *)(w2 + j))));
                        __m512 vw3 = _mm512_cvtepi32_ps(_mm512_cvtepi8_epi32(_mm_loadu_si128((const __m128i *)(const void *)(w3 + j))));
                        s0 = _mm512_add_ps(s0, _mm512_mul_ps(va, vw0));
                        s1 = _mm512_add_ps(s1, _mm512_mul_ps(va, vw1));
                        s2 = _mm512_add_ps(s2, _mm512_mul_ps(va, vw2));
                        s3 = _mm512_add_ps(s3, _mm512_mul_ps(va, vw3));
                    }
                    float a0 = rt_avx512_hsum_ps(s0);
                    float a1 = rt_avx512_hsum_ps(s1);
                    float a2 = rt_avx512_hsum_ps(s2);
                    float a3 = rt_avx512_hsum_ps(s3);
                    for (; j < k; ++j) {
                        float av = arow[j];
                        a0 += av * (float)w0[j];
                        a1 += av * (float)w1[j];
                        a2 += av * (float)w2[j];
                        a3 += av * (float)w3[j];
                    }
                    crow[ni + 0] = a0 * t->sw[ni + 0];
                    crow[ni + 1] = a1 * t->sw[ni + 1];
                    crow[ni + 2] = a2 * t->sw[ni + 2];
                    crow[ni + 3] = a3 * t->sw[ni + 3];
                }
            }
#endif
            for (; ni < n1; ++ni) {
                float dot = rt_dot_q8_f32_row(arow, wi + ni * k, k, impl);
                crow[ni] = dot * t->sw[ni];
            }
        }
    } else if (t->mode == RT_QUANT_Q8_VNNI) {
        const int8_t *wi = (const int8_t *)t->qw;
        for (int64_t mi = 0; mi < m; ++mi) {
            float *crow = t->out + mi * n;
            if (t->a_zero[mi]) {
                for (int64_t ni = n0; ni < n1; ++ni) crow[ni] = 0.0f;
                continue;
            }
            const uint8_t *au = t->a_u8 + mi * k;
            double as = (double)t->a_scales[mi];
            for (int64_t ni = n0; ni < n1; ++ni) {
                int64_t total_dot = rt_dot_q8_vnni_row(au, wi + ni * k, k, impl);
                crow[ni] = (float)((double)total_dot * as * (double)t->sw[ni]);
            }
        }
    } else {
        int64_t gsz = t->group_size;
        int64_t ng = k / gsz;
        int64_t half_k = k / 2;
        int64_t half_g = gsz / 2;
        for (int64_t mi = 0; mi < m; ++mi) {
            const float *arow = t->a + mi * k;
            float *crow = t->out + mi * n;
            int64_t ni = n0;
#if defined(__AVX512F__)
            if (impl == RT_QGEMM_IMPL_AVX512 && m <= 4) {
                const __m128i mask0f = _mm_set1_epi8(0x0F);
                const __m512i bias8 = _mm512_set1_epi32(8);
                for (; ni + 4 <= n1; ni += 4) {
                    const uint8_t *w0 = t->qw + (ni + 0) * half_k;
                    const uint8_t *w1 = t->qw + (ni + 1) * half_k;
                    const uint8_t *w2 = t->qw + (ni + 2) * half_k;
                    const uint8_t *w3 = t->qw + (ni + 3) * half_k;
                    const float *s0 = t->sw + (ni + 0) * ng;
                    const float *s1 = t->sw + (ni + 1) * ng;
                    const float *s2 = t->sw + (ni + 2) * ng;
                    const float *s3 = t->sw + (ni + 3) * ng;
                    float acc0 = 0.0f, acc1 = 0.0f, acc2 = 0.0f, acc3 = 0.0f;
                    for (int64_t g = 0; g < ng; ++g) {
                        const float *ag = arow + g * gsz;
                        const uint8_t *wg0 = w0 + g * half_g;
                        const uint8_t *wg1 = w1 + g * half_g;
                        const uint8_t *wg2 = w2 + g * half_g;
                        const uint8_t *wg3 = w3 + g * half_g;
                        __m512 v0 = _mm512_setzero_ps();
                        __m512 v1 = _mm512_setzero_ps();
                        __m512 v2 = _mm512_setzero_ps();
                        __m512 v3 = _mm512_setzero_ps();
                        for (int64_t j = 0; j < gsz; j += 16) {
                            __m512 af = _mm512_loadu_ps(ag + j);
                            __m128i b0 = _mm_loadl_epi64((const __m128i *)(const void *)(wg0 + (j >> 1)));
                            __m128i b1 = _mm_loadl_epi64((const __m128i *)(const void *)(wg1 + (j >> 1)));
                            __m128i b2 = _mm_loadl_epi64((const __m128i *)(const void *)(wg2 + (j >> 1)));
                            __m128i b3 = _mm_loadl_epi64((const __m128i *)(const void *)(wg3 + (j >> 1)));
                            __m512 wf0 = _mm512_cvtepi32_ps(_mm512_sub_epi32(_mm512_cvtepu8_epi32(
                                _mm_unpacklo_epi8(_mm_and_si128(b0, mask0f), _mm_and_si128(_mm_srli_epi16(b0, 4), mask0f))), bias8));
                            __m512 wf1 = _mm512_cvtepi32_ps(_mm512_sub_epi32(_mm512_cvtepu8_epi32(
                                _mm_unpacklo_epi8(_mm_and_si128(b1, mask0f), _mm_and_si128(_mm_srli_epi16(b1, 4), mask0f))), bias8));
                            __m512 wf2 = _mm512_cvtepi32_ps(_mm512_sub_epi32(_mm512_cvtepu8_epi32(
                                _mm_unpacklo_epi8(_mm_and_si128(b2, mask0f), _mm_and_si128(_mm_srli_epi16(b2, 4), mask0f))), bias8));
                            __m512 wf3 = _mm512_cvtepi32_ps(_mm512_sub_epi32(_mm512_cvtepu8_epi32(
                                _mm_unpacklo_epi8(_mm_and_si128(b3, mask0f), _mm_and_si128(_mm_srli_epi16(b3, 4), mask0f))), bias8));
                            v0 = _mm512_add_ps(v0, _mm512_mul_ps(af, wf0));
                            v1 = _mm512_add_ps(v1, _mm512_mul_ps(af, wf1));
                            v2 = _mm512_add_ps(v2, _mm512_mul_ps(af, wf2));
                            v3 = _mm512_add_ps(v3, _mm512_mul_ps(af, wf3));
                        }
                        acc0 += rt_avx512_hsum_ps(v0) * s0[g];
                        acc1 += rt_avx512_hsum_ps(v1) * s1[g];
                        acc2 += rt_avx512_hsum_ps(v2) * s2[g];
                        acc3 += rt_avx512_hsum_ps(v3) * s3[g];
                    }
                    crow[ni + 0] = acc0;
                    crow[ni + 1] = acc1;
                    crow[ni + 2] = acc2;
                    crow[ni + 3] = acc3;
                }
            }
#endif
            for (; ni < n1; ++ni) {
                const uint8_t *wrow = t->qw + ni * half_k;
                const float *srow = t->sw + ni * ng;
                float acc = 0.0f;
                for (int64_t g = 0; g < ng; ++g) {
                    float gdot = rt_dot_q4_group_f32(arow + g * gsz, wrow + g * half_g, gsz, impl);
                    acc += gdot * srow[g];
                }
                crow[ni] = acc;
            }
        }
    }
}

static bool rt_op_qgemm(RtState *st, const char *mode_str,
                        const RtSlot *a, const RtSlot *qw, const RtSlot *sc,
                        int64_t m, int64_t n, int64_t k,
                        uint64_t *out_h, char *errcode, char *errbuf, size_t errsz) {
    if (st->is_cuda || (a && a->is_cuda) || (qw && qw->is_cuda) || (sc && sc->is_cuda))
        return rt_op_err(errcode, errbuf, errsz, "UNSUPPORTED_BACKEND", "QGEMM is CPU-only");
    if (!a || !qw || !sc)
        return rt_op_err(errcode, errbuf, errsz, "BAD_HANDLE", "invalid QGEMM input handle");
    RtQuantScheme mode = RT_QUANT_NONE;
    int64_t gsz = 0;
    if (!rt_parse_qgemm_mode(mode_str, &mode, &gsz))
        return rt_op_err(errcode, errbuf, errsz, "BAD_ARGS", "invalid QGEMM mode");
    if (a->dtype != DT_F32 || qw->dtype != DT_U8 || sc->dtype != DT_F32)
        return rt_op_err(errcode, errbuf, errsz, "BAD_DTYPE", "QGEMM expects f32 a, u8 qw, f32 scales");
    if (m < 1 || n < 1 || k < 1)
        return rt_op_err(errcode, errbuf, errsz, "BAD_ARGS", "QGEMM m, n, k must be >= 1");

    int64_t mk = 0, mn = 0, nk = 0;
    if (__builtin_mul_overflow(m, k, &mk) ||
        __builtin_mul_overflow(m, n, &mn) ||
        __builtin_mul_overflow(n, k, &nk))
        return rt_op_err(errcode, errbuf, errsz, "OVERFLOW", "QGEMM dimension overflow");
    if (a->numel != mk)
        return rt_op_err(errcode, errbuf, errsz, "BAD_SHAPE", "QGEMM a numel != m*k");

    if (mode == RT_QUANT_Q8_0 || mode == RT_QUANT_Q8_VNNI) {
        if (qw->numel != nk || sc->numel != n)
            return rt_op_err(errcode, errbuf, errsz, "BAD_SHAPE", "QGEMM q8 qw/scale shape mismatch");
    } else {
        if ((k % gsz) != 0)
            return rt_op_err(errcode, errbuf, errsz, "BAD_SHAPE", "QGEMM q4 k not divisible by group_size");
        int64_t exp_qw = 0, exp_sc = 0;
        if (__builtin_mul_overflow(n, k / 2, &exp_qw) ||
            __builtin_mul_overflow(n, k / gsz, &exp_sc))
            return rt_op_err(errcode, errbuf, errsz, "OVERFLOW", "QGEMM q4 shape overflow");
        if (qw->numel != exp_qw || sc->numel != exp_sc)
            return rt_op_err(errcode, errbuf, errsz, "BAD_SHAPE", "QGEMM q4 qw/scale shape mismatch");
    }

    uint8_t *a_u8 = NULL;
    float *a_scales = NULL;
    uint8_t *a_zero = NULL;
    if (mode == RT_QUANT_Q8_VNNI) {
        a_u8 = (uint8_t *)malloc((size_t)mk);
        a_scales = (float *)malloc((size_t)m * sizeof(float));
        a_zero = (uint8_t *)malloc((size_t)m);
        if (!a_u8 || !a_scales || !a_zero) {
            free(a_u8); free(a_scales); free(a_zero);
            return rt_op_err(errcode, errbuf, errsz, "OOM", "q8_vnni temp allocation failed");
        }
        const float *ap = (const float *)a->host_ptr;
        for (int64_t mi = 0; mi < m; ++mi) {
            const float *arow = ap + mi * k;
            float asc = 1.0f;
            bool all_zero = false;
            if (!rt_quant_compute_scale_f32(arow, k, 127.0f, &asc, &all_zero)) {
                free(a_u8); free(a_scales); free(a_zero);
                return rt_op_err(errcode, errbuf, errsz, "NON_FINITE", "NaN or Inf in QGEMM q8_vnni activation");
            }
            a_zero[mi] = all_zero ? 1 : 0;
            a_scales[mi] = all_zero ? 0.0f : asc;
            if (!all_zero) {
                uint8_t *au = a_u8 + mi * k;
                for (int64_t j = 0; j < k; ++j) {
                    float x = arow[j];
                    if (x == 0.0f) x = 0.0f;
                    int32_t q = rt_rne_i32(x / asc);
                    if (q < -127) q = -127;
                    if (q > 127) q = 127;
                    au[j] = (uint8_t)(q + 128);
                }
            }
        }
    }

    int slot = rt_alloc_slot_ex(st, DT_F32, mn, false, out_h, errbuf, errsz);
    if (slot < 0) {
        free(a_u8); free(a_scales); free(a_zero);
        return rt_op_err(errcode, NULL, 0, "OOM", "");
    }
    RtSlot *out = &st->slots[slot];

    RtQgemmTask task;
    task.a = (const float *)a->host_ptr;
    task.a_u8 = a_u8;
    task.a_scales = a_scales;
    task.a_zero = a_zero;
    task.qw = (const uint8_t *)qw->host_ptr;
    task.sw = (const float *)sc->host_ptr;
    task.out = (float *)out->host_ptr;
    task.mode = mode;
    task.impl = rt_qgemm_select_impl();
    task.m = m;
    task.n = n;
    task.k = k;
    task.group_size = gsz;

    bool big_work = (mn >= 32768) || (k >= 32768) || (mn * k >= 32768);
    int max_t = (big_work && n >= 4) ? (n < RT_POOL_MAX_THREADS ? (int)n : RT_POOL_MAX_THREADS) : 1;
    rt_pool_run(&st->pool, max_t, rt_qgemm_worker, &task);

    free(a_u8);
    free(a_scales);
    free(a_zero);
    return true;
}

/* 14. KV_POOL_ALLOC */
static bool rt_op_kv_pool_alloc(RtState *st, RtDtype dt,
                                int64_t num_blocks, int64_t n_kv_heads,
                                int64_t block_size, int64_t head_dim,
                                uint64_t *out_h, char *errcode, char *errbuf, size_t errsz) {
    if (st->is_cuda)
        return rt_op_err(errcode, errbuf, errsz, "UNSUPPORTED_BACKEND", "KV_POOL_ALLOC is CPU-only");
    if (dt != DT_F32)
        return rt_op_err(errcode, errbuf, errsz, "BAD_DTYPE", "KV_POOL_ALLOC requires f32 dtype");
    if (num_blocks < 1 || n_kv_heads < 1 || head_dim < 1)
        return rt_op_err(errcode, errbuf, errsz, "BAD_ARGS", "KV_POOL_ALLOC dims must be >= 1");
    if (block_size != 1 && block_size != 2 && block_size != 4 &&
        block_size != 8 && block_size != 16 && block_size != 32 && block_size != 64)
        return rt_op_err(errcode, errbuf, errsz, "BAD_ARGS", "block_size must be power of 2 in {1..64}");
    int64_t bh = 0, bhs = 0, total = 0, bs = 0;
    if (__builtin_mul_overflow(num_blocks, block_size, &bs) ||
        __builtin_mul_overflow(num_blocks, n_kv_heads, &bh) ||
        __builtin_mul_overflow(bh, block_size, &bhs) ||
        __builtin_mul_overflow(bhs, head_dim, &total))
        return rt_op_err(errcode, errbuf, errsz, "OVERFLOW", "KV_POOL_ALLOC size overflow");
    size_t nbytes = 0;
    if (__builtin_mul_overflow((size_t)total, sizeof(float), &nbytes) || nbytes > RT_MAX_SLOT_BYTES)
        return rt_op_err(errcode, errbuf, errsz, "OVERFLOW", "KV_POOL_ALLOC exceeds RT_MAX_SLOT_BYTES");

    int slot = rt_alloc_slot_ex(st, DT_F32, total, true, out_h, errbuf, errsz);
    if (slot < 0) return rt_op_err(errcode, NULL, 0, "OOM", "");
    RtSlot *s = &st->slots[slot];
    s->epoch = 0; /* Root epoch 0: immune to EPOCH_POP */
    s->is_kv_pool = true;
    s->kv_meta.num_blocks = num_blocks;
    s->kv_meta.n_kv_heads = n_kv_heads;
    s->kv_meta.block_size = block_size;
    s->kv_meta.head_dim = head_dim;
    return true;
}

/* 15. KV_POOL_APPLY (Atomic 2-phase pre-validation + parallel commit) */
typedef struct {
    float *k_pool;
    float *v_pool;
    const int32_t *copy_ops;
    int64_t num_copies;
    const float *k_new;
    const float *v_new;
    const int32_t *slot_map;
    int64_t num_tokens;
    int64_t n_kv_heads;
    int64_t block_size;
    int64_t head_dim;
} RtKvApplyTask;

static void rt_kv_copy_worker(void *arg, int tid, int nthreads) {
    RtKvApplyTask *t = (RtKvApplyTask *)arg;
    int64_t c0 = (t->num_copies * tid) / nthreads;
    int64_t c1 = (t->num_copies * (tid + 1)) / nthreads;
    int64_t H = t->n_kv_heads;
    int64_t S = t->block_size;
    int64_t D = t->head_dim;
    for (int64_t c = c0; c < c1; ++c) {
        int64_t src = (int64_t)t->copy_ops[3 * c + 0];
        int64_t dst = (int64_t)t->copy_ops[3 * c + 1];
        int64_t valid = (int64_t)t->copy_ops[3 * c + 2];
        size_t valid_bytes = (size_t)valid * (size_t)D * sizeof(float);
        size_t tail_bytes = (size_t)(S - valid) * (size_t)D * sizeof(float);
        for (int64_t h = 0; h < H; ++h) {
            int64_t src_off = ((src * H + h) * S) * D;
            int64_t dst_off = ((dst * H + h) * S) * D;
            if (valid_bytes > 0) {
                memcpy(t->k_pool + dst_off, t->k_pool + src_off, valid_bytes);
                memcpy(t->v_pool + dst_off, t->v_pool + src_off, valid_bytes);
            }
            if (tail_bytes > 0) {
                memset(t->k_pool + dst_off + valid * D, 0, tail_bytes);
                memset(t->v_pool + dst_off + valid * D, 0, tail_bytes);
            }
        }
    }
}

static void rt_kv_write_worker(void *arg, int tid, int nthreads) {
    RtKvApplyTask *t = (RtKvApplyTask *)arg;
    int64_t i0 = (t->num_tokens * tid) / nthreads;
    int64_t i1 = (t->num_tokens * (tid + 1)) / nthreads;
    int64_t H = t->n_kv_heads;
    int64_t S = t->block_size;
    int64_t D = t->head_dim;
    size_t head_bytes = (size_t)D * sizeof(float);
    for (int64_t tok = i0; tok < i1; ++tok) {
        int64_t phys = (int64_t)t->slot_map[2 * tok + 0];
        int64_t off = (int64_t)t->slot_map[2 * tok + 1];
        for (int64_t h = 0; h < H; ++h) {
            int64_t dst_off = (((phys * H + h) * S + off) * D);
            int64_t src_off = ((tok * H + h) * D);
            memcpy(t->k_pool + dst_off, t->k_new + src_off, head_bytes);
            memcpy(t->v_pool + dst_off, t->v_new + src_off, head_bytes);
        }
    }
}

static bool rt_op_kv_pool_apply(RtState *st,
                                uint64_t k_pool_h, uint64_t v_pool_h,
                                uint64_t copy_ops_h, int64_t num_copies,
                                uint64_t k_new_h, uint64_t v_new_h,
                                uint64_t slot_map_h, int64_t num_tokens,
                                char *errcode, char *errbuf, size_t errsz) {
    if (st->is_cuda)
        return rt_op_err(errcode, errbuf, errsz, "UNSUPPORTED_BACKEND", "KV_POOL_APPLY is CPU-only");
    if (num_copies < 0 || num_tokens < 0)
        return rt_op_err(errcode, errbuf, errsz, "BAD_ARGS", "num_copies and num_tokens must be >= 0");

    RtSlot *kp = rt_lookup_handle(st, k_pool_h);
    RtSlot *vp = rt_lookup_handle(st, v_pool_h);
    if (!kp || !vp)
        return rt_op_err(errcode, errbuf, errsz, "BAD_HANDLE", "invalid k_pool or v_pool handle");
    if (kp->is_cuda || vp->is_cuda)
        return rt_op_err(errcode, errbuf, errsz, "UNSUPPORTED_BACKEND", "KV_POOL_APPLY requires CPU pools");
    if (!kp->is_kv_pool || !vp->is_kv_pool)
        return rt_op_err(errcode, errbuf, errsz, "BAD_ARGS", "handles must be KV_POOL_ALLOC pools");
    if (kp == vp)
        return rt_op_err(errcode, errbuf, errsz, "ALIAS_ERR", "k_pool and v_pool must be distinct");
    if (kp->dtype != DT_F32 || vp->dtype != DT_F32)
        return rt_op_err(errcode, errbuf, errsz, "BAD_DTYPE", "KV pools must be f32");
    if (kp->kv_meta.num_blocks != vp->kv_meta.num_blocks ||
        kp->kv_meta.n_kv_heads != vp->kv_meta.n_kv_heads ||
        kp->kv_meta.block_size != vp->kv_meta.block_size ||
        kp->kv_meta.head_dim != vp->kv_meta.head_dim)
        return rt_op_err(errcode, errbuf, errsz, "BAD_SHAPE", "k_pool and v_pool metadata mismatch");

    int64_t B = kp->kv_meta.num_blocks;
    int64_t H = kp->kv_meta.n_kv_heads;
    int64_t S = kp->kv_meta.block_size;
    int64_t D = kp->kv_meta.head_dim;

    /* Phase 1a: Validate copy_ops (read-only) */
    const int32_t *copy_ops = NULL;
    if (num_copies == 0) {
        if (copy_ops_h != 0)
            return rt_op_err(errcode, errbuf, errsz, "BAD_ARGS", "copy_ops_h must be 0 when num_copies == 0");
    } else {
        RtSlot *sc = rt_lookup_handle(st, copy_ops_h);
        if (!sc) return rt_op_err(errcode, errbuf, errsz, "BAD_HANDLE", "invalid copy_ops handle");
        if (sc->is_cuda) return rt_op_err(errcode, errbuf, errsz, "UNSUPPORTED_BACKEND", "copy_ops must be CPU");
        if (sc == kp || sc == vp) return rt_op_err(errcode, errbuf, errsz, "ALIAS_ERR", "copy_ops aliases KV pool");
        if (sc->dtype != DT_I32) return rt_op_err(errcode, errbuf, errsz, "BAD_DTYPE", "copy_ops must be i32");
        int64_t c3 = 0;
        if (__builtin_mul_overflow(num_copies, 3, &c3))
            return rt_op_err(errcode, errbuf, errsz, "OVERFLOW", "num_copies*3 overflow");
        if (sc->numel != c3)
            return rt_op_err(errcode, errbuf, errsz, "BAD_SHAPE", "copy_ops numel != num_copies*3");

        size_t nwords = (size_t)((B + 63) / 64);
        uint64_t *src_bits = (uint64_t *)calloc(nwords, sizeof(uint64_t));
        uint64_t *dst_bits = (uint64_t *)calloc(nwords, sizeof(uint64_t));
        if (!src_bits || !dst_bits) {
            free(src_bits); free(dst_bits);
            return rt_op_err(errcode, errbuf, errsz, "OOM", "copy bitset OOM");
        }
        copy_ops = (const int32_t *)sc->host_ptr;
        for (int64_t c = 0; c < num_copies; ++c) {
            int64_t src_b = (int64_t)copy_ops[3 * c + 0];
            int64_t dst_b = (int64_t)copy_ops[3 * c + 1];
            int64_t valid = (int64_t)copy_ops[3 * c + 2];
            if (src_b < 0 || src_b >= B || dst_b < 0 || dst_b >= B ||
                src_b == dst_b || valid < 0 || valid > S) {
                free(src_bits); free(dst_bits);
                return rt_op_err(errcode, errbuf, errsz, "BAD_ARGS", "copy_op out of range or src == dst");
            }
            uint64_t dm = UINT64_C(1) << (uint64_t)(dst_b & 63);
            if ((dst_bits[dst_b >> 6] & dm) != 0) {
                free(src_bits); free(dst_bits);
                return rt_op_err(errcode, errbuf, errsz, "ALIAS_ERR", "duplicate dst_blk in copy_ops");
            }
            dst_bits[dst_b >> 6] |= dm;
            src_bits[src_b >> 6] |= (UINT64_C(1) << (uint64_t)(src_b & 63));
        }
        for (size_t w = 0; w < nwords; ++w) {
            if ((src_bits[w] & dst_bits[w]) != 0) {
                free(src_bits); free(dst_bits);
                return rt_op_err(errcode, errbuf, errsz, "ALIAS_ERR", "copy_ops dst_set intersects src_set");
            }
        }
        free(src_bits);
        free(dst_bits);
    }

    /* Phase 1b: Validate scatter token writes (read-only) */
    const float *k_new = NULL;
    const float *v_new = NULL;
    const int32_t *slot_map = NULL;
    if (num_tokens == 0) {
        if (k_new_h != 0 || v_new_h != 0 || slot_map_h != 0)
            return rt_op_err(errcode, errbuf, errsz, "BAD_ARGS", "k_new/v_new/slot_map must be 0 when num_tokens == 0");
    } else {
        RtSlot *skn = rt_lookup_handle(st, k_new_h);
        RtSlot *svn = rt_lookup_handle(st, v_new_h);
        RtSlot *ssm = rt_lookup_handle(st, slot_map_h);
        if (!skn || !svn || !ssm)
            return rt_op_err(errcode, errbuf, errsz, "BAD_HANDLE", "invalid k_new/v_new/slot_map handle");
        if (skn->is_cuda || svn->is_cuda || ssm->is_cuda)
            return rt_op_err(errcode, errbuf, errsz, "UNSUPPORTED_BACKEND", "KV_POOL_APPLY inputs must be CPU");
        if (skn == kp || skn == vp || svn == kp || svn == vp || ssm == kp || ssm == vp)
            return rt_op_err(errcode, errbuf, errsz, "ALIAS_ERR", "input aliases KV pool");
        if (skn->dtype != DT_F32 || svn->dtype != DT_F32 || ssm->dtype != DT_I32)
            return rt_op_err(errcode, errbuf, errsz, "BAD_DTYPE", "k_new/v_new must be f32 and slot_map i32");

        int64_t hd = 0, thd = 0, t2 = 0;
        if (__builtin_mul_overflow(H, D, &hd) ||
            __builtin_mul_overflow(num_tokens, hd, &thd) ||
            __builtin_mul_overflow(num_tokens, 2, &t2))
            return rt_op_err(errcode, errbuf, errsz, "OVERFLOW", "KV_POOL_APPLY token shape overflow");
        if (skn->numel != thd || svn->numel != thd || ssm->numel != t2)
            return rt_op_err(errcode, errbuf, errsz, "BAD_SHAPE", "k_new/v_new/slot_map shape mismatch");

        slot_map = (const int32_t *)ssm->host_ptr;
        int64_t total_slots = B * S;
        if (total_slots <= 16777216) {
            size_t nwords = (size_t)((total_slots + 63) / 64);
            uint64_t *used_bits = (uint64_t *)calloc(nwords, sizeof(uint64_t));
            if (!used_bits)
                return rt_op_err(errcode, errbuf, errsz, "OOM", "slot_map bitset OOM");
            for (int64_t tok = 0; tok < num_tokens; ++tok) {
                int64_t phys = (int64_t)slot_map[2 * tok + 0];
                int64_t off = (int64_t)slot_map[2 * tok + 1];
                if (phys < 0 || phys >= B || off < 0 || off >= S) {
                    free(used_bits);
                    return rt_op_err(errcode, errbuf, errsz, "BAD_ARGS", "slot_map (phys_blk, slot_off) out of bounds");
                }
                int64_t flat = phys * S + off;
                uint64_t m = UINT64_C(1) << (uint64_t)(flat & 63);
                if ((used_bits[flat >> 6] & m) != 0) {
                    free(used_bits);
                    return rt_op_err(errcode, errbuf, errsz, "ALIAS_ERR", "duplicate (phys_blk, slot_off) in slot_map");
                }
                used_bits[flat >> 6] |= m;
            }
            free(used_bits);
        } else {
            /* Large-pool O(num_tokens) open-addressed hash table for uniqueness */
            size_t cap = 16;
            while (cap < (size_t)num_tokens * 2u) cap <<= 1;
            int64_t *ht = (int64_t *)malloc(cap * sizeof(int64_t));
            if (!ht)
                return rt_op_err(errcode, errbuf, errsz, "OOM", "slot_map hash table OOM");
            for (size_t i = 0; i < cap; ++i) ht[i] = -1;
            size_t mask = cap - 1;
            for (int64_t tok = 0; tok < num_tokens; ++tok) {
                int64_t phys = (int64_t)slot_map[2 * tok + 0];
                int64_t off = (int64_t)slot_map[2 * tok + 1];
                if (phys < 0 || phys >= B || off < 0 || off >= S) {
                    free(ht);
                    return rt_op_err(errcode, errbuf, errsz, "BAD_ARGS", "slot_map (phys_blk, slot_off) out of bounds");
                }
                int64_t flat = phys * S + off;
                size_t idx = ((uint64_t)flat * UINT64_C(11400714819323198485)) & mask;
                while (ht[idx] != -1) {
                    if (ht[idx] == flat) {
                        free(ht);
                        return rt_op_err(errcode, errbuf, errsz, "ALIAS_ERR", "duplicate (phys_blk, slot_off) in slot_map");
                    }
                    idx = (idx + 1) & mask;
                }
                ht[idx] = flat;
            }
            free(ht);
        }
        k_new = (const float *)skn->host_ptr;
        v_new = (const float *)svn->host_ptr;
    }

    /* Phase 2: Atomic commit (copies complete before scatter writes begin) */
    RtKvApplyTask task;
    task.k_pool = (float *)kp->host_ptr;
    task.v_pool = (float *)vp->host_ptr;
    task.copy_ops = copy_ops;
    task.num_copies = num_copies;
    task.k_new = k_new;
    task.v_new = v_new;
    task.slot_map = slot_map;
    task.num_tokens = num_tokens;
    task.n_kv_heads = H;
    task.block_size = S;
    task.head_dim = D;

    if (num_copies > 0) {
        int max_t = (num_copies >= 2) ? (num_copies < RT_POOL_MAX_THREADS ? (int)num_copies : RT_POOL_MAX_THREADS) : 1;
        rt_pool_run(&st->pool, max_t, rt_kv_copy_worker, &task);
    }
    if (num_tokens > 0) {
        int max_t = (num_tokens >= 4) ? (num_tokens < RT_POOL_MAX_THREADS ? (int)num_tokens : RT_POOL_MAX_THREADS) : 1;
        rt_pool_run(&st->pool, max_t, rt_kv_write_worker, &task);
    }
    return true;
}

/* 16. PAGED_ATTN (Unified ragged prefill + decode, GQA, FlashAttention-2 online softmax) */
static inline float rt_dot_f32_vec(const float *a, const float *b, int64_t d) {
    int64_t i = 0;
    float acc = 0.0f;
#if defined(__AVX512F__)
    __m512 vsum = _mm512_setzero_ps();
    for (; i + 16 <= d; i += 16) {
        __m512 va = _mm512_loadu_ps(a + i);
        __m512 vb = _mm512_loadu_ps(b + i);
        vsum = _mm512_add_ps(vsum, _mm512_mul_ps(va, vb));
    }
    acc = rt_avx512_hsum_ps(vsum);
#elif defined(__AVX2__)
    __m256 vsum = _mm256_setzero_ps();
    for (; i + 8 <= d; i += 8) {
        __m256 va = _mm256_loadu_ps(a + i);
        __m256 vb = _mm256_loadu_ps(b + i);
        vsum = _mm256_add_ps(vsum, _mm256_mul_ps(va, vb));
    }
    acc = rt_avx2_hsum_ps(vsum);
#endif
    for (; i < d; ++i) acc += a[i] * b[i];
    return acc;
}

static inline void rt_online_acc_update(float *acc, const float *v, float alpha, float p, int64_t d) {
    int64_t i = 0;
#if defined(__AVX512F__)
    __m512 va = _mm512_set1_ps(alpha);
    __m512 vp = _mm512_set1_ps(p);
    for (; i + 16 <= d; i += 16) {
        __m512 vo = _mm512_loadu_ps(acc + i);
        __m512 vv = _mm512_loadu_ps(v + i);
        vo = _mm512_add_ps(_mm512_mul_ps(vo, va), _mm512_mul_ps(vv, vp));
        _mm512_storeu_ps(acc + i, vo);
    }
#elif defined(__AVX2__)
    __m256 va = _mm256_set1_ps(alpha);
    __m256 vp = _mm256_set1_ps(p);
    for (; i + 8 <= d; i += 8) {
        __m256 vo = _mm256_loadu_ps(acc + i);
        __m256 vv = _mm256_loadu_ps(v + i);
        vo = _mm256_add_ps(_mm256_mul_ps(vo, va), _mm256_mul_ps(vv, vp));
        _mm256_storeu_ps(acc + i, vo);
    }
#endif
    for (; i < d; ++i) acc[i] = acc[i] * alpha + p * v[i];
}

typedef struct {
    const float *q;
    const float *k_pool;
    const float *v_pool;
    const int32_t *block_table;
    const int32_t *q_lens;
    const int32_t *seq_lens;
    const int64_t *tok_to_b;
    const int64_t *tok_to_qlocal;
    float *out;
    float *scratch; /* NULL when head_dim <= 256 */
    int64_t total_tokens;
    int64_t n_heads;
    int64_t n_kv_heads;
    int64_t block_size;
    int64_t head_dim;
    int64_t max_blocks_per_seq;
    bool causal;
    float scale;
} RtPagedAttnTask;

static void rt_paged_attn_worker(void *arg, int tid, int nthreads) {
    RtPagedAttnTask *t = (RtPagedAttnTask *)arg;
    int64_t total_work = t->total_tokens * t->n_heads;
    int64_t w0 = (total_work * tid) / nthreads;
    int64_t w1 = (total_work * (tid + 1)) / nthreads;
    int64_t n_heads = t->n_heads;
    int64_t n_kv_heads = t->n_kv_heads;
    int64_t gqa_ratio = n_heads / n_kv_heads;
    int64_t S = t->block_size;
    int64_t D = t->head_dim;
    int64_t max_blk = t->max_blocks_per_seq;
    float scale = t->scale;
    float stack_acc[256];
    float *acc = t->scratch ? (t->scratch + (size_t)tid * (size_t)D) : stack_acc;

    for (int64_t w = w0; w < w1; ++w) {
        int64_t tok = w / n_heads;
        int64_t qh = w % n_heads;
        int64_t kv_h = qh / gqa_ratio;
        int64_t b = t->tok_to_b[tok];
        int64_t qlocal = t->tok_to_qlocal[tok];
        int64_t sl = (int64_t)t->seq_lens[b];
        int64_t ql = (int64_t)t->q_lens[b];
        int64_t q_abs = sl - ql + qlocal;
        int64_t k_limit = t->causal ? (q_abs + 1) : sl;

        const float *q_row = t->q + (tok * n_heads + qh) * D;
        const int32_t *bt_row = t->block_table + b * max_blk;

        float m = -INFINITY;
        float l = 0.0f;
        for (int64_t kp = 0; kp < k_limit; ++kp) {
            int64_t phys = (int64_t)bt_row[kp / S];
            int64_t off = kp % S;
            int64_t kv_off = (((phys * n_kv_heads + kv_h) * S + off) * D);
            const float *k_row = t->k_pool + kv_off;
            const float *v_row = t->v_pool + kv_off;
            float s = rt_dot_f32_vec(q_row, k_row, D) * scale;
            if (kp == 0) {
                m = s;
                l = 1.0f;
                memcpy(acc, v_row, (size_t)D * sizeof(float));
            } else {
                float m_new = (s > m || isnan(s)) ? s : m;
                float alpha = (m == m_new && !isnan(m)) ? 1.0f : expf(m - m_new);
                float p = (s == m_new && !isnan(s)) ? 1.0f : expf(s - m_new);
                l = l * alpha + p;
                rt_online_acc_update(acc, v_row, alpha, p, D);
                m = m_new;
            }
        }
        float *out_row = t->out + (tok * n_heads + qh) * D;
        for (int64_t d = 0; d < D; ++d) {
            out_row[d] = acc[d] / l;
        }
    }
}

static bool rt_op_paged_attn(RtState *st,
                             const RtSlot *q, const RtSlot *kp, const RtSlot *vp,
                             const RtSlot *bt, const RtSlot *qlens, const RtSlot *seqlens,
                             int64_t batch, int64_t n_heads, int64_t n_kv_heads,
                             int64_t max_blocks_per_seq, int64_t causal, float scale,
                             uint64_t *out_h, char *errcode, char *errbuf, size_t errsz) {
    if (st->is_cuda ||
        (q && q->is_cuda) || (kp && kp->is_cuda) || (vp && vp->is_cuda) ||
        (bt && bt->is_cuda) || (qlens && qlens->is_cuda) || (seqlens && seqlens->is_cuda))
        return rt_op_err(errcode, errbuf, errsz, "UNSUPPORTED_BACKEND", "PAGED_ATTN is CPU-only");
    if (!q || !kp || !vp || !bt || !qlens || !seqlens)
        return rt_op_err(errcode, errbuf, errsz, "BAD_HANDLE", "invalid PAGED_ATTN input handle");
    if (!kp->is_kv_pool || !vp->is_kv_pool)
        return rt_op_err(errcode, errbuf, errsz, "BAD_ARGS", "k_pool and v_pool must be KV_POOL_ALLOC slots");
    if (q->dtype != DT_F32 || kp->dtype != DT_F32 || vp->dtype != DT_F32 ||
        bt->dtype != DT_I32 || qlens->dtype != DT_I32 || seqlens->dtype != DT_I32)
        return rt_op_err(errcode, errbuf, errsz, "BAD_DTYPE", "PAGED_ATTN expects f32 Q/K/V and i32 metadata");
    if (kp->kv_meta.num_blocks != vp->kv_meta.num_blocks ||
        kp->kv_meta.n_kv_heads != vp->kv_meta.n_kv_heads ||
        kp->kv_meta.block_size != vp->kv_meta.block_size ||
        kp->kv_meta.head_dim != vp->kv_meta.head_dim)
        return rt_op_err(errcode, errbuf, errsz, "BAD_SHAPE", "k_pool and v_pool metadata mismatch");
    if (!isfinite(scale))
        return rt_op_err(errcode, errbuf, errsz, "NON_FINITE", "PAGED_ATTN scale must be finite");
    if (batch < 1 || n_heads < 1 || n_kv_heads < 1 ||
        (n_heads % n_kv_heads) != 0 || n_kv_heads != kp->kv_meta.n_kv_heads ||
        max_blocks_per_seq < 1 || (causal != 0 && causal != 1) || !(scale > 0.0f))
        return rt_op_err(errcode, errbuf, errsz, "BAD_ARGS", "invalid PAGED_ATTN parameters");

    int64_t B = kp->kv_meta.num_blocks;
    int64_t S = kp->kv_meta.block_size;
    int64_t D = kp->kv_meta.head_dim;

    int64_t bt_numel = 0, max_seq_cap = 0;
    if (__builtin_mul_overflow(batch, max_blocks_per_seq, &bt_numel) ||
        __builtin_mul_overflow(max_blocks_per_seq, S, &max_seq_cap))
        return rt_op_err(errcode, errbuf, errsz, "OVERFLOW", "PAGED_ATTN block_table size overflow");
    if (qlens->numel != batch || seqlens->numel != batch || bt->numel != bt_numel)
        return rt_op_err(errcode, errbuf, errsz, "BAD_SHAPE", "PAGED_ATTN metadata shape mismatch");

    const int32_t *ql_p = (const int32_t *)qlens->host_ptr;
    const int32_t *sl_p = (const int32_t *)seqlens->host_ptr;
    const int32_t *bt_p = (const int32_t *)bt->host_ptr;

    int64_t total_tokens = 0;
    for (int64_t b = 0; b < batch; ++b) {
        int64_t ql = (int64_t)ql_p[b];
        int64_t sl = (int64_t)sl_p[b];
        if (ql < 1 || sl < ql || sl > max_seq_cap)
            return rt_op_err(errcode, errbuf, errsz, "BAD_ARGS", "invalid q_lens/seq_lens entry");
        if (__builtin_add_overflow(total_tokens, ql, &total_tokens))
            return rt_op_err(errcode, errbuf, errsz, "OVERFLOW", "total_tokens overflow");
        int64_t needed_blocks = (sl + S - 1) / S;
        for (int64_t bi = 0; bi < needed_blocks; ++bi) {
            int64_t pb = (int64_t)bt_p[b * max_blocks_per_seq + bi];
            if (pb < 0 || pb >= B)
                return rt_op_err(errcode, errbuf, errsz, "BAD_ARGS", "in-range block_table entry out of bounds");
        }
    }

    int64_t th = 0, q_numel = 0;
    if (__builtin_mul_overflow(total_tokens, n_heads, &th) ||
        __builtin_mul_overflow(th, D, &q_numel))
        return rt_op_err(errcode, errbuf, errsz, "OVERFLOW", "PAGED_ATTN Q/output numel overflow");
    if (q->numel != q_numel)
        return rt_op_err(errcode, errbuf, errsz, "BAD_SHAPE", "Q numel != total_tokens * n_heads * head_dim");

    int64_t *tok_to_b = (int64_t *)malloc((size_t)total_tokens * sizeof(int64_t));
    int64_t *tok_to_qlocal = (int64_t *)malloc((size_t)total_tokens * sizeof(int64_t));
    if (!tok_to_b || !tok_to_qlocal) {
        free(tok_to_b); free(tok_to_qlocal);
        return rt_op_err(errcode, errbuf, errsz, "OOM", "PAGED_ATTN token map OOM");
    }
    int64_t cursor = 0;
    for (int64_t b = 0; b < batch; ++b) {
        int64_t ql = (int64_t)ql_p[b];
        for (int64_t j = 0; j < ql; ++j) {
            tok_to_b[cursor] = b;
            tok_to_qlocal[cursor] = j;
            cursor++;
        }
    }

    int max_t = (th >= 2) ? (th < RT_POOL_MAX_THREADS ? (int)th : RT_POOL_MAX_THREADS) : 1;
    float *scratch = NULL;
    if (D > 256) {
        size_t sc_cnt = 0;
        if (__builtin_mul_overflow((size_t)RT_POOL_MAX_THREADS, (size_t)D, &sc_cnt) ||
            __builtin_mul_overflow(sc_cnt, sizeof(float), &sc_cnt)) {
            free(tok_to_b); free(tok_to_qlocal);
            return rt_op_err(errcode, errbuf, errsz, "OVERFLOW", "PAGED_ATTN scratch overflow");
        }
        scratch = (float *)malloc(sc_cnt);
        if (!scratch) {
            free(tok_to_b); free(tok_to_qlocal);
            return rt_op_err(errcode, errbuf, errsz, "OOM", "PAGED_ATTN scratch OOM");
        }
    }

    int slot = rt_alloc_slot_ex(st, DT_F32, q_numel, false, out_h, errbuf, errsz);
    if (slot < 0) {
        free(scratch); free(tok_to_b); free(tok_to_qlocal);
        return rt_op_err(errcode, NULL, 0, "OOM", "");
    }
    RtSlot *out = &st->slots[slot];

    RtPagedAttnTask task;
    task.q = (const float *)q->host_ptr;
    task.k_pool = (const float *)kp->host_ptr;
    task.v_pool = (const float *)vp->host_ptr;
    task.block_table = bt_p;
    task.q_lens = ql_p;
    task.seq_lens = sl_p;
    task.tok_to_b = tok_to_b;
    task.tok_to_qlocal = tok_to_qlocal;
    task.out = (float *)out->host_ptr;
    task.scratch = scratch;
    task.total_tokens = total_tokens;
    task.n_heads = n_heads;
    task.n_kv_heads = n_kv_heads;
    task.block_size = S;
    task.head_dim = D;
    task.max_blocks_per_seq = max_blocks_per_seq;
    task.causal = (causal != 0);
    task.scale = scale;

    rt_pool_run(&st->pool, max_t, rt_paged_attn_worker, &task);

    free(scratch);
    free(tok_to_b);
    free(tok_to_qlocal);
    return true;
}

#endif /* ALIEN_ML_RT_OPS_H */
