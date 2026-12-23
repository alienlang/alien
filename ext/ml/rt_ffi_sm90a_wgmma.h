#ifndef ALIEN_ML_RT_FFI_SM90A_WGMMA_H
#define ALIEN_ML_RT_FFI_SM90A_WGMMA_H

/* In-process C ABI bindings for Hopper sm_90a WGMMA + TMA (with sm_89 Ada/Blackwell
 * and sm_80 Ampere fallbacks):
 *   - alien_ml_ffi_wgmma_prepare
 *   - alien_ml_ffi_wgmma_jagged_attn_fwd  (P1: D in {64, 128, 192, 256}, BF16/FP8 E4M3,
 *                                          Softmax & HSTU Full/Causal, GQA, Cross-Attn, optional LSE)
 *   - alien_ml_ffi_wgmma_grouped_gemm     (P1.5: dynamic offsets[0..G], BF16/FP8 E4M3,
 *                                          per-group alpha, optional BF16/F32 bias, relu/silu/gelu)
 *
 * Included by ext/ml/alien_ml_rt_lib.c after rt_ffi_swish_ln.h and before ALIEN_ML_RT_FFI_SELFTEST.
 * Strictly CUDA-Graph capture safe once prepared (zero host syncs, zero module loads or device
 * allocations/frees during capture; initialized CUDA modules remain pinned until session destroy).
 */

#ifndef ALIEN_ML_HAVE_W2G_LEAVES
#error "rt_ffi_sm90a_wgmma.h requires -DALIEN_ML_HAVE_W2G_LEAVES and rt_w2g_ffi_leaves.o"
#endif
#ifndef ALIEN_ML_HAVE_W10_HOPPER_FLASH_LEAVES
#error "rt_ffi_sm90a_wgmma.h requires -DALIEN_ML_HAVE_W10_HOPPER_FLASH_LEAVES and rt_w10_wgmma_leaves.o"
#endif

#include <float.h>
#include <math.h>
#include <stddef.h>
#include <stdint.h>
#include <stdlib.h>
#include <string.h>

#if defined(__GNUC__) || defined(__clang__)
#pragma GCC diagnostic push
#pragma GCC diagnostic ignored "-Wunused-function"
#endif
#include "rt_cuda_sm90a_wgmma.h"
#if defined(__GNUC__) || defined(__clang__)
#pragma GCC diagnostic pop
#endif

#ifndef ALIEN_ML_W2G_FFI_DECLS_DEFINED
#define ALIEN_ML_W2G_FFI_DECLS_DEFINED
typedef struct { uint64_t handle, addr, nbytes, alloc_bytes; int64_t numel; uint64_t meta; } W2gFfiSlot;
typedef struct { int64_t v0, v1, v2, v3, v4, v5, v6, v7; } W2gFfiOut;
static inline void w2gf_pack_slot(W2gFfiSlot *dst, uint64_t h, const RtSlot *s) {
    if (!s) { memset(dst, 0, sizeof(*dst)); return; }
    size_t eb = rt_dtype_size(s->dtype);
    dst->handle = h; dst->addr = s->is_cuda ? (uint64_t)s->dev_ptr : (uint64_t)(uintptr_t)s->host_ptr;
    dst->nbytes = (uint64_t)s->nbytes; dst->alloc_bytes = (uint64_t)s->alloc_bytes; dst->numel = s->numel;
    dst->meta = ((uint64_t)(uint8_t)s->dtype) | (((uint64_t)(uint8_t)eb) << 8) | (UINT64_C(1) << 16) |
                (s->is_cuda ? (UINT64_C(1) << 17) : 0u) | (s->is_external ? (UINT64_C(1) << 18) : 0u);
}
#endif
extern int64_t w2gf_as_clamp_range(const uint8_t *offs, int64_t olen, int64_t idx, int64_t total, uint8_t *out_se, int64_t out_len);
extern int64_t w2gf_as_max_range(const uint8_t *offs, int64_t olen, int64_t b_cnt, int64_t total);
extern int64_t w2gf_as_wgmma_attn_desc_check(const uint8_t *desc, int64_t dlen, uint8_t *out, int64_t olen);
extern int64_t w2gf_as_wgmma_attn_slots_check(const uint8_t *slots, int64_t slen, const uint8_t *plan, int64_t plen, uint8_t *out, int64_t olen);
extern int64_t w2gf_as_wgmma_gemm_desc_check(const uint8_t *desc, int64_t dlen, uint8_t *out, int64_t olen);
extern int64_t w2gf_as_wgmma_gemm_slots_check(const uint8_t *slots, int64_t slen, const uint8_t *plan, int64_t plen, uint8_t *out, int64_t olen);

typedef struct { int64_t causal, hstu, gqa, max_q_grid; uint64_t score_bytes; int64_t q_stride, kv_stride; } RtW10AttnCpuPlan;
#define W10_O(T, f, o) (offsetof(T, f) == (o))
_Static_assert(sizeof(RtW10AttnCpuPlan) == 56u && W10_O(RtW10AttnCpuPlan, causal, 0u) && W10_O(RtW10AttnCpuPlan, hstu, 8u) &&
               W10_O(RtW10AttnCpuPlan, gqa, 16u) && W10_O(RtW10AttnCpuPlan, max_q_grid, 24u) && W10_O(RtW10AttnCpuPlan, score_bytes, 32u) &&
               W10_O(RtW10AttnCpuPlan, q_stride, 40u) && W10_O(RtW10AttnCpuPlan, kv_stride, 48u) &&
               (int)RT_SM90_DT_BF16 == 0 && (int)RT_SM90_DT_E4M3 == 1 && (int)RT_SM90_DT_F32 == 2, "RtW10AttnCpuPlan");

extern int64_t w10_wg_sid_partition(uint8_t *, int64_t, int64_t, int64_t, int64_t);
extern int64_t w10_wg_unpack_row_f32(const uint8_t *, int64_t, int64_t, int64_t, int64_t, uint8_t *, int64_t);
extern int64_t w10_wg_pack_row_f32(const uint8_t *, int64_t, uint8_t *, int64_t, int64_t, int64_t, int64_t);
extern int64_t w10_wg_zero_row(uint8_t *, int64_t, int64_t, int64_t, int64_t);
extern int64_t w10_wg_attn_cpu_plan(int64_t, int64_t, int64_t, int64_t, int64_t, int64_t, int64_t, int64_t, uint8_t *, int64_t);
extern int64_t w10_wg_attn_seq_plan(int64_t, int64_t, int64_t, int64_t, int64_t);
extern int64_t w10_wg_attn_causal_klim(int64_t, int64_t, int64_t, int64_t);
extern int64_t w10_wg_ggemm_group_plan(int64_t, int64_t, int64_t, int64_t, int64_t, int64_t, uint8_t *, int64_t);
extern int64_t w10_wg_ffi_capture_action(int64_t, int64_t, int64_t, int64_t);
extern int64_t w10_wg_ffi_err_class(int64_t, int64_t);
extern int64_t w10_wg_ffi_sub_ptr(int64_t, int64_t, int64_t);

_Static_assert(RT_FFI_WGMMA_ATTN_SOFTMAX_FULL == 0 && (int)RT_SM90_ATTN_SOFTMAX_FULL == 0 &&
               RT_FFI_WGMMA_ATTN_SOFTMAX_CAUSAL == 1 && (int)RT_SM90_ATTN_SOFTMAX_CAUSAL == 1 &&
               RT_FFI_WGMMA_ATTN_HSTU_FULL == 2 && (int)RT_SM90_ATTN_HSTU_FULL == 2 &&
               RT_FFI_WGMMA_ATTN_HSTU_CAUSAL == 3 && (int)RT_SM90_ATTN_HSTU_CAUSAL == 3 &&
               RT_FFI_WGMMA_EP_NONE == 0 && (int)RT_SM90_EP_NONE == 0 && RT_FFI_WGMMA_EP_RELU == 1 && (int)RT_SM90_EP_RELU == 1 &&
               RT_FFI_WGMMA_EP_SILU == 2 && (int)RT_SM90_EP_SILU == 2 && RT_FFI_WGMMA_EP_GELU == 3 && (int)RT_SM90_EP_GELU == 3 &&
               (int)CUDA_SUCCESS == 0 && (int)RT_SM90_CUDA_EINVAL == 1 && (int)RT_SM90_CUDA_INELIGIBLE == -1, "Wgmma enums");
_Static_assert(sizeof(RtFfiWgmmaJaggedAttnDesc) == 128 && W10_O(RtFfiWgmmaJaggedAttnDesc, q_h, 0) &&
               W10_O(RtFfiWgmmaJaggedAttnDesc, lse_h, 48) && W10_O(RtFfiWgmmaJaggedAttnDesc, B, 56) &&
               W10_O(RtFfiWgmmaJaggedAttnDesc, H_kv, 96) && W10_O(RtFfiWgmmaJaggedAttnDesc, head_dim, 104) &&
               W10_O(RtFfiWgmmaJaggedAttnDesc, mode, 108) && W10_O(RtFfiWgmmaJaggedAttnDesc, eff_scale, 112) &&
               W10_O(RtFfiWgmmaJaggedAttnDesc, out_scale, 116) && W10_O(RtFfiWgmmaJaggedAttnDesc, reserved0, 120) &&
               W10_O(RtFfiWgmmaJaggedAttnDesc, reserved1, 124), "AttnDesc");
_Static_assert(sizeof(RtFfiWgmmaGroupedGemmDesc) == 96 && W10_O(RtFfiWgmmaGroupedGemmDesc, x_h, 0) &&
               W10_O(RtFfiWgmmaGroupedGemmDesc, out_h, 40) && W10_O(RtFfiWgmmaGroupedGemmDesc, G, 48) &&
               W10_O(RtFfiWgmmaGroupedGemmDesc, N, 72) && W10_O(RtFfiWgmmaGroupedGemmDesc, ab_scale, 80) &&
               W10_O(RtFfiWgmmaGroupedGemmDesc, out_inv_scale, 84) && W10_O(RtFfiWgmmaGroupedGemmDesc, epilogue, 88) &&
               W10_O(RtFfiWgmmaGroupedGemmDesc, reserved, 92), "GemmDesc");
#undef W10_O

/* Session-scoped CUDA PTX module registry (guarded by g_ffi_mu) */

typedef struct {
    uint64_t sid;
    RtSm90WgmmaState cu;
} FfiWgmmaEntry;
_Static_assert(offsetof(FfiWgmmaEntry, sid) == 0u && sizeof(((FfiWgmmaEntry *)0)->sid) == 8u, "FfiWgmmaEntry.sid");

static FfiSidTable g_ffi_wgmma = { NULL, 0, 0 };

static FfiWgmmaEntry *ffi_wgmma_find(uint64_t sid) {
    return (FfiWgmmaEntry *)ffi_sid_table_find(&g_ffi_wgmma, sizeof(FfiWgmmaEntry), sid);
}

static FfiWgmmaEntry *ffi_wgmma_get_or_alloc(uint64_t sid) {
    return (FfiWgmmaEntry *)ffi_sid_table_get_or_alloc(&g_ffi_wgmma, sizeof(FfiWgmmaEntry), sid);
}

/* Releases session-owned WGMMA CUDA modules (caller holds g_ffi_mu). */
static void ffi_wgmma_cleanup_session(RtState *st, uint64_t sid, bool cuda_abandoned) {
    if (g_ffi_wgmma.len > 0) {
        FfiWgmmaEntry *ents = (FfiWgmmaEntry *)g_ffi_wgmma.data;
        int64_t keep = w10_wg_sid_partition((uint8_t *)ents, (int64_t)(g_ffi_wgmma.len * sizeof(FfiWgmmaEntry)),
                                            (int64_t)g_ffi_wgmma.len, (int64_t)sizeof(FfiWgmmaEntry), (int64_t)sid);
        if (keep >= 0) {
            for (size_t i = (size_t)keep; i < g_ffi_wgmma.len; ++i) {
                if (!cuda_abandoned && st && st->is_cuda && st->cu.loaded) {
                    if (ents[i].cu.initialized) rt_cuda_sm90a_wgmma_free(st, &ents[i].cu);
                } else if (ents[i].cu.cu_lib) {
                    dlclose(ents[i].cu.cu_lib);
                    ents[i].cu.cu_lib = NULL;
                }
            }
            g_ffi_wgmma.len = (size_t)keep;
        }
    }
    ffi_sid_table_free_if_empty(&g_ffi_wgmma);
}

/* Resets registry pointers in a fork() child without touching parent memory or CUDA handles. */
static void ffi_wgmma_fork_reset(void) {
    g_ffi_wgmma.data = NULL;
    g_ffi_wgmma.len = 0;
    g_ffi_wgmma.cap = 0;
}

/* Ensures CUDA PTX modules are loaded for session sid; never loads during capture, and once
 * initialized never unloads/reloads so captured CUDA Graphs remain valid until session destroy. */
static int32_t ffi_wgmma_ensure_cu(RtState *st, uint64_t sid, bool capturing,
                                   FfiWgmmaEntry **out_entry) {
    FfiWgmmaEntry *e = ffi_wgmma_find(sid);
    if (e != NULL && e->cu.initialized) {
        *out_entry = e;
        return RT_FFI_OK;
    }
    if (capturing) {
        return ffi_fail(RT_FFI_E_UNSUPPORTED,
                        "ERR_CAPTURE wgmma PTX modules not loaded; call alien_ml_ffi_wgmma_prepare before capture");
    }
    int32_t arc = ffi_common_check_cu_launch_apis(st, "wgmma");
    if (arc != RT_FFI_OK) return arc;
    e = ffi_wgmma_get_or_alloc(sid);
    if (e == NULL) {
        return ffi_fail(RT_FFI_E_OOM, "ERR_OOM wgmma failed to allocate session entry");
    }
    char errbuf[256] = {0};
    if (!rt_cuda_sm90a_wgmma_init(st, &e->cu, errbuf, sizeof(errbuf))) {
        return ffi_fail(RT_FFI_E_CUDA, "ERR_CUDA %s", errbuf[0] ? errbuf : "sm90a_wgmma PTX init failed");
    }
    *out_entry = e;
    return RT_FFI_OK;
}

/* Scalar math & range helpers for CPU references (codecs in w10_wg_* leaves) */

static inline double ffi_wgmma_apply_epilogue(double y, uint32_t ep) {
    if (ep == RT_FFI_WGMMA_EP_NONE) return y;
    /* NaN-propagating like the GPU epilogue's max.NaN.f32 (sm_90a / sm_89 / sm_80), so CPU and CUDA sessions agree. */
    if (ep == RT_FFI_WGMMA_EP_RELU) return (y > 0.0 || isnan(y)) ? y : 0.0;
    if (ep == RT_FFI_WGMMA_EP_SILU) return y * ffi_common_sigmoid_d(y);
    /* Tanh-approx GELU: x * sigmoid(2 * sqrt(2/pi) * (x + 0.044715 * x^3)) */
    return y * ffi_common_sigmoid_d(1.5957691216057308 * (y + 0.044715 * y * y * y));
}

static inline bool ffi_wgmma_clamp_range(const RtSlot *soffs, int64_t idx, int64_t total,
                                         int64_t *out_s, int64_t *out_e) {
    int64_t se[2] = {0, 0};
    if (!soffs || !soffs->host_ptr) return false;
    if (w2gf_as_clamp_range((const uint8_t *)soffs->host_ptr, (int64_t)soffs->nbytes,
                            idx, total, (uint8_t *)se, (int64_t)sizeof(se)) != 0)
        return false;
    *out_s = se[0];
    *out_e = se[1];
    return true;
}

static inline bool ffi_wgmma_unpack(const RtSlot *s, int64_t off, int64_t n, int64_t dt, float *dst) {
    return w10_wg_unpack_row_f32((const uint8_t *)s->host_ptr, (int64_t)s->nbytes, off, n, dt, (uint8_t *)dst, n * 4) == 0;
}

static inline bool ffi_wgmma_pack(const float *src, RtSlot *s, int64_t off, int64_t n, int64_t dt) {
    return w10_wg_pack_row_f32((const uint8_t *)src, n * 4, (uint8_t *)s->host_ptr, (int64_t)s->nbytes, off, n, dt) == 0;
}

static inline double ffi_wgmma_dot_acc(double s, const float *a, const float *b, int64_t n) {
    for (int64_t i = 0; i < n; ++i) s += (double)a[i] * (double)b[i];
    return s;
}

static inline void ffi_wgmma_axpy(double *acc, const float *v, double w, int64_t n) {
    for (int64_t i = 0; i < n; ++i) acc[i] += w * (double)v[i];
}

static inline bool ffi_wgmma_zero_attn_row(RtSlot *sout, RtSlot *slse, int64_t out_off, int64_t D,
                                           RtSm90Dtype out_dt, bool write_lse, int64_t lse_idx) {
    if (w10_wg_zero_row((uint8_t *)sout->host_ptr, (int64_t)sout->nbytes, out_off, D, (int64_t)out_dt) != 0)
        return false;
    if (write_lse && slse) ((float *)slse->host_ptr)[lse_idx] = -INFINITY;
    return true;
}

/* Double-precision CPU Reference Implementations (P1 Jagged Attn & P1.5 Grouped GEMM) */

static int32_t ffi_wgmma_jagged_attn_cpu(
    const RtSlot *sq, const RtSlot *sk, const RtSlot *sv,
    const RtSlot *scuq, const RtSlot *scuk, RtSlot *sout, RtSlot *slse,
    RtSm90Dtype in_dt, RtSm90Dtype out_dt,
    int64_t B, int64_t total_q, int64_t total_k, int64_t max_q,
    int64_t H, int64_t H_kv, int head_dim,
    float eff_scale, float out_scale, uint32_t mode
) {
    if (B == 0 || total_q == 0 || max_q == 0) return RT_FFI_OK;
    const int64_t D = (int64_t)head_dim;
    const double d_eff = (double)eff_scale, d_out = (double)out_scale;
    int64_t max_lk = scuk && scuk->host_ptr
                         ? w2gf_as_max_range((const uint8_t *)scuk->host_ptr, (int64_t)scuk->nbytes, B, total_k)
                         : -1;
    RtW10AttnCpuPlan cp = {0};
    int64_t prc = w10_wg_attn_cpu_plan(B, total_q, max_q, H, H_kv, D, (int64_t)mode, max_lk,
                                       (uint8_t *)&cp, (int64_t)sizeof(cp));
    if (prc == 1) return RT_FFI_OK;
    if (prc == -2) return ffi_fail(RT_FFI_E_OOM, "ERR_OOM wgmma_jagged_attn CPU score buffer overflow");
    if (prc < 0) return ffi_fail(RT_FFI_E_INVAL, "ERR_INVALID_ARG wgmma_jagged_attn invalid cu_k offset span");

    double *scores = NULL;
    if (cp.score_bytes > 0) {
        if (cp.score_bytes > SIZE_MAX) return ffi_fail(RT_FFI_E_OOM, "ERR_OOM wgmma_jagged_attn CPU score buffer overflow");
        scores = (double *)malloc((size_t)cp.score_bytes);
        if (!scores) return ffi_fail(RT_FFI_E_OOM, "ERR_OOM wgmma_jagged_attn CPU score buffer allocation failed");
    }

    double acc[256];
    float qrow[256], krow[256], vrow[256], orow[256];
    for (int64_t b = 0; b < B; ++b) {
        int64_t qs = 0, qe = 0, ks = 0, ke = 0;
        if (!ffi_wgmma_clamp_range(scuq, b, total_q, &qs, &qe) ||
            !ffi_wgmma_clamp_range(scuk, b, total_k, &ks, &ke)) {
            free(scores);
            return ffi_fail(RT_FFI_E_INVAL, "ERR_INVALID_ARG wgmma_jagged_attn invalid cu_q/cu_k offset span");
        }
        int64_t lq_run = w10_wg_attn_seq_plan(qs, qe, ks, ke, cp.max_q_grid);
        if (lq_run <= 0) continue;
        int64_t lq = qe - qs, lk = ke - ks;

        for (int64_t h = 0; h < H; ++h) {
            int64_t hkv = h / cp.gqa;
            for (int64_t qi = 0; qi < lq_run; ++qi) {
                int64_t q_tok = qs + qi, q_off = q_tok * cp.q_stride + h * D, lse_idx = h * total_q + q_tok;
                int64_t k_lim = w10_wg_attn_causal_klim(qi, lq, lk, cp.causal);
                if (k_lim <= 0) {
                    if (!ffi_wgmma_zero_attn_row(sout, slse, q_off, D, out_dt, !cp.hstu, lse_idx)) goto row_err;
                    continue;
                }
                if (!ffi_wgmma_unpack(sq, q_off, D, (int64_t)in_dt, qrow)) goto row_err;
                for (int64_t d = 0; d < D; ++d) acc[d] = 0.0;
                double out_mul = d_out;
                if (cp.hstu) {
                    for (int64_t ki = 0; ki < k_lim; ++ki) {
                        int64_t kv_off = (ks + ki) * cp.kv_stride + hkv * D;
                        if (!ffi_wgmma_unpack(sk, kv_off, D, (int64_t)in_dt, krow) ||
                            !ffi_wgmma_unpack(sv, kv_off, D, (int64_t)in_dt, vrow)) goto row_err;
                        double s = ffi_wgmma_dot_acc(0.0, qrow, krow, D) * d_eff;
                        ffi_wgmma_axpy(acc, vrow, s * ffi_common_sigmoid_d(s), D);
                    }
                } else {
                    double m = -INFINITY;
                    for (int64_t ki = 0; ki < k_lim; ++ki) {
                        if (!ffi_wgmma_unpack(sk, (ks + ki) * cp.kv_stride + hkv * D, D, (int64_t)in_dt, krow)) goto row_err;
                        double s = ffi_wgmma_dot_acc(0.0, qrow, krow, D) * d_eff;
                        scores[ki] = s;
                        if (s > m || isnan(s)) m = s;
                    }
                    if (m == -INFINITY) {
                        /* Every visible score is -inf: match GPU -inf mask sentinel (out 0, lse -inf). */
                        if (!ffi_wgmma_zero_attn_row(sout, slse, q_off, D, out_dt, true, lse_idx)) goto row_err;
                        continue;
                    }
                    double sum_w = 0.0;
                    for (int64_t ki = 0; ki < k_lim; ++ki) {
                        scores[ki] = exp(scores[ki] - m);
                        sum_w += scores[ki];
                    }
                    bool bad_sm = isnan(m) || isnan(sum_w);
                    if (slse) {
                        ((float *)slse->host_ptr)[lse_idx] =
                            bad_sm ? (float)NAN : ((sum_w > 0.0) ? (float)(m + log(sum_w)) : -INFINITY);
                    }
                    out_mul = bad_sm ? (double)NAN : ((sum_w > 0.0) ? (d_out / sum_w) : 0.0);
                    for (int64_t ki = 0; ki < k_lim; ++ki) {
                        if (!ffi_wgmma_unpack(sv, (ks + ki) * cp.kv_stride + hkv * D, D, (int64_t)in_dt, vrow)) goto row_err;
                        ffi_wgmma_axpy(acc, vrow, scores[ki], D);
                    }
                }
                for (int64_t d = 0; d < D; ++d) orow[d] = (float)(acc[d] * out_mul);
                if (!ffi_wgmma_pack(orow, sout, q_off, D, (int64_t)out_dt)) goto row_err;
            }
        }
    }

    free(scores);
    return RT_FFI_OK;
row_err:
    free(scores);
    return ffi_fail(RT_FFI_E_INVAL, "ERR_INVALID_ARG wgmma_jagged_attn CPU row bounds error");
}

static int32_t ffi_wgmma_grouped_gemm_cpu(
    const RtSlot *sx, const RtSlot *sw, const RtSlot *soff,
    const RtSlot *sbias, const RtSlot *salpha, RtSlot *sout,
    RtSm90Dtype in_dt, RtSm90Dtype out_dt, bool bias_is_f32,
    int64_t G, int64_t total_M, int64_t K, int64_t N,
    float ab_scale, float out_inv_scale, uint32_t epilogue
) {
    if (G == 0 || total_M == 0 || N == 0) return RT_FFI_OK;
    const float *alpha = salpha ? (const float *)salpha->host_ptr : NULL;
    const int64_t bias_dt = bias_is_f32 ? (int64_t)RT_SM90_DT_F32 : (int64_t)RT_SM90_DT_BF16;
    const double d_out_inv = (double)out_inv_scale;
    float xt[256], wt[256], bt[256], ot[256];

    for (int64_t g = 0; g < G; ++g) {
        int64_t m0 = 0, m1 = 0, bases[2] = {0, 0};
        int64_t grc = ffi_wgmma_clamp_range(soff, g, total_M, &m0, &m1)
                          ? w10_wg_ggemm_group_plan(g, m0, m1, total_M, K, N, (uint8_t *)bases, (int64_t)sizeof(bases))
                          : -1;
        if (grc < 0) return ffi_fail(RT_FFI_E_INVAL, "ERR_INVALID_ARG wgmma_grouped_gemm invalid offsets span");
        if (grc == 0) continue;
        double ag = alpha ? (double)alpha[g] : (double)ab_scale;

        for (int64_t m = m0; m < m1; ++m) {
            int64_t x_base = m * K, o_base = m * N;
            for (int64_t n0 = 0; n0 < N; n0 += 256) {
                int64_t nc = (N - n0 < 256) ? (N - n0) : 256;
                if (sbias && !ffi_wgmma_unpack(sbias, bases[1] + n0, nc, bias_dt, bt)) goto gg_err;
                for (int64_t j = 0; j < nc; ++j) {
                    double acc = 0.0;
                    int64_t w_row = bases[0] + (n0 + j) * K;
                    for (int64_t k0 = 0; k0 < K; k0 += 256) {
                        int64_t kc = (K - k0 < 256) ? (K - k0) : 256;
                        if (!ffi_wgmma_unpack(sx, x_base + k0, kc, (int64_t)in_dt, xt) ||
                            !ffi_wgmma_unpack(sw, w_row + k0, kc, (int64_t)in_dt, wt)) goto gg_err;
                        acc = ffi_wgmma_dot_acc(acc, xt, wt, kc);
                    }
                    double y = acc * ag;
                    if (sbias) y += (double)bt[j];
                    ot[j] = (float)(ffi_wgmma_apply_epilogue(y, epilogue) * d_out_inv);
                }
                if (!ffi_wgmma_pack(ot, sout, o_base + n0, nc, (int64_t)out_dt)) goto gg_err;
            }
        }
    }
    return RT_FFI_OK;
gg_err:
    return ffi_fail(RT_FFI_E_INVAL, "ERR_INVALID_ARG wgmma_grouped_gemm CPU row bounds error");
}

/* Shared FFI Entry Helpers & Public C ABI Entry Points */

static int32_t ffi_wgmma_enter_session(RtFfiState *handle, bool forbid_cap, const char *op,
                                       RtState **out_st, bool *out_capturing) {
    RtState *st = NULL;
    int32_t rc = ffi_enter(handle, false, &st);
    if (rc != RT_FFI_OK) return rc;
    rc = ffi_check_poison(st);
    if (rc != RT_FFI_OK) return ffi_leave(rc);
    int cap_st = st->is_cuda ? rt_cuda_capture_state(st) : 0;
    int64_t async_ok = (st->is_cuda && cap_st == 0) ? (ffi_join_async_if_pending(st) ? 1 : 0) : 1;
    int64_t act = w10_wg_ffi_capture_action(st->is_cuda ? 1 : 0, (int64_t)cap_st, forbid_cap ? 1 : 0, async_ok);
    if (act == -1) {
        st->poisoned = true;
        return ffi_leave(ffi_fail(RT_FFI_E_POISONED, "ERR_SESSION_POISONED CUDA stream query failed %s %s",
                                  forbid_cap ? "in" : "before", op));
    }
    if (act == -2) {
        return ffi_leave(ffi_fail(RT_FFI_E_UNSUPPORTED, "ERR_CAPTURE alien_ml_ffi_%s must be called before CUDA Graph capture", op));
    }
    if (act == -3) {
        return ffi_leave(ffi_fail(RT_FFI_E_POISONED, "ERR_SESSION_POISONED async plan join failed before %s", op));
    }
    *out_st = st;
    if (out_capturing) *out_capturing = (act == 1);
    return RT_FFI_OK;
}

static int32_t ffi_wgmma_fail_class(int64_t stage, int64_t rc, const char *op, const char *detail) {
    int64_t cls = w10_wg_ffi_err_class(stage, rc);
    if (cls == 3) return ffi_fail(RT_FFI_E_DTYPE, "ERR_DTYPE %s dtype mismatch (%d)", op, (int)rc);
    return ffi_fail(RT_FFI_E_INVAL, "%s %s %s (%d)", (cls == 2) ? "ERR_SHAPE" : "ERR_INVALID_ARG", op, detail, (int)rc);
}

static int32_t ffi_wgmma_lookup_slots(RtState *st, const uint64_t *handles, const char *const *names,
                                      unsigned count, uint32_t req_mask, RtSlot **slots, W2gFfiSlot *ws) {
    for (unsigned i = 0; i < count; ++i) {
        int32_t rc = ffi_common_lookup_slot(st, handles[i], ((req_mask >> i) & 1u) != 0u, "wgmma", names[i], &slots[i]);
        if (rc != RT_FFI_OK) return rc;
        w2gf_pack_slot(&ws[i], handles[i], slots[i]);
    }
    return RT_FFI_OK;
}

static int32_t ffi_wgmma_finish(RtState *st, int32_t rc, RtSlot **slots, const uint64_t *handles,
                                unsigned count, uint32_t write_mask) {
    if (rc == RT_FFI_OK) ffi_swish_ln_invalidate_writes(st, slots, handles, count, write_mask);
    return ffi_leave(rc);
}

static int32_t ffi_wgmma_finish_cu(RtState *st, CUresult cr, const char *op, RtSlot **slots,
                                   const uint64_t *handles, unsigned count, uint32_t write_mask) {
    if (cr != CUDA_SUCCESS) {
        return ffi_leave(ffi_fail(st->poisoned ? RT_FFI_E_POISONED : RT_FFI_E_CUDA,
                                  "ERR_CUDA %s launch failed (%d)", op, (int)cr));
    }
    return ffi_wgmma_finish(st, RT_FFI_OK, slots, handles, count, write_mask);
}

RT_FFI_API int32_t alien_ml_ffi_wgmma_prepare(RtFfiState *handle) {
    RtState *st = NULL;
    int32_t rc = ffi_wgmma_enter_session(handle, true, "wgmma_prepare", &st, NULL);
    if (rc != RT_FFI_OK) return rc;
    if (!st->is_cuda) return ffi_leave(RT_FFI_OK);
    FfiWgmmaEntry *e = NULL;
    return ffi_leave(ffi_wgmma_ensure_cu(st, g_ffi_active_slot->session_id, false, &e));
}

RT_FFI_API int32_t alien_ml_ffi_wgmma_jagged_attn_fwd(RtFfiState *handle,
                                                      const RtFfiWgmmaJaggedAttnDesc *desc) {
    if (desc == NULL) return ffi_fail(RT_FFI_E_INVAL, "ERR_INVALID_ARG wgmma_jagged_attn_fwd NULL desc");
    W2gFfiOut plan = {0}, sinfo = {0};
    int64_t drc = w2gf_as_wgmma_attn_desc_check((const uint8_t *)desc, (int64_t)sizeof(*desc),
                                                (uint8_t *)&plan, (int64_t)sizeof(plan));
    if (drc != 0) return ffi_wgmma_fail_class(0, drc, "wgmma_jagged_attn_fwd", "invalid descriptor");

    RtState *st = NULL;
    bool capturing = false;
    int32_t rc = ffi_wgmma_enter_session(handle, false, "wgmma_jagged_attn_fwd", &st, &capturing);
    if (rc != RT_FFI_OK) return rc;

    enum { A_Q = 0, A_K, A_V, A_CUQ, A_CUK, A_OUT, A_LSE, A_COUNT };
    const uint64_t handles[A_COUNT] = {
        desc->q_h, desc->k_h, desc->v_h, desc->cu_q_h, desc->cu_k_h, desc->out_h, desc->lse_h
    };
    static const char *const names[A_COUNT] = { "q", "k", "v", "cu_q", "cu_k", "out", "lse" };
    const uint32_t write_mask = (1u << A_OUT) | (1u << A_LSE);

    RtSlot *slots[A_COUNT] = {0};
    W2gFfiSlot ws[A_COUNT];
    rc = ffi_wgmma_lookup_slots(st, handles, names, A_COUNT, 0x3Fu, slots, ws);
    if (rc != RT_FFI_OK) return ffi_leave(rc);
    int64_t src = w2gf_as_wgmma_attn_slots_check((const uint8_t *)ws, (int64_t)sizeof(ws),
                                                 (const uint8_t *)&plan, (int64_t)sizeof(plan),
                                                 (uint8_t *)&sinfo, (int64_t)sizeof(sinfo));
    if (src != 0) return ffi_leave(ffi_wgmma_fail_class(1, src, "wgmma_jagged_attn_fwd", "shape or overlap error"));
    if (plan.v5 != 0) return ffi_leave(RT_FFI_OK);

    RtSm90Dtype in_dt = (RtSm90Dtype)sinfo.v0, out_dt = (RtSm90Dtype)sinfo.v1;
    if (!st->is_cuda) {
        rc = ffi_wgmma_jagged_attn_cpu(
            slots[A_Q], slots[A_K], slots[A_V], slots[A_CUQ], slots[A_CUK], slots[A_OUT], slots[A_LSE],
            in_dt, out_dt, desc->B, desc->total_q, desc->total_k, desc->max_q, desc->H, desc->H_kv,
            (int)desc->head_dim, desc->eff_scale, desc->out_scale, desc->mode);
        return ffi_wgmma_finish(st, rc, slots, handles, A_COUNT, write_mask);
    }

    FfiWgmmaEntry *e = NULL;
    rc = ffi_wgmma_ensure_cu(st, g_ffi_active_slot->session_id, capturing, &e);
    if (rc != RT_FFI_OK) return ffi_leave(rc);

    /* For external 0-element K/V tensors (total_k == 0, dev_ptr == 0), substitute q's valid aligned pointer. */
    CUdeviceptr q_ptr = slots[A_Q]->dev_ptr;
    CUdeviceptr k_ptr = (CUdeviceptr)w10_wg_ffi_sub_ptr(desc->total_k, (int64_t)slots[A_K]->dev_ptr, (int64_t)q_ptr);
    CUdeviceptr v_ptr = (CUdeviceptr)w10_wg_ffi_sub_ptr(desc->total_k, (int64_t)slots[A_V]->dev_ptr, (int64_t)q_ptr);
    CUresult cr = rt_cuda_sm90a_jagged_attn_fwd(
        st, &e->cu, in_dt, out_dt, (int)desc->head_dim, q_ptr, k_ptr, v_ptr,
        slots[A_CUQ]->dev_ptr, slots[A_CUK]->dev_ptr, slots[A_OUT]->dev_ptr,
        slots[A_LSE] ? slots[A_LSE]->dev_ptr : 0, desc->B, desc->total_q, desc->total_k,
        desc->max_q, desc->H, desc->H_kv, desc->eff_scale, desc->out_scale, (RtSm90AttnMode)desc->mode);
    return ffi_wgmma_finish_cu(st, cr, "wgmma_jagged_attn_fwd", slots, handles, A_COUNT, write_mask);
}

RT_FFI_API int32_t alien_ml_ffi_wgmma_grouped_gemm(RtFfiState *handle,
                                                   const RtFfiWgmmaGroupedGemmDesc *desc) {
    if (desc == NULL) return ffi_fail(RT_FFI_E_INVAL, "ERR_INVALID_ARG wgmma_grouped_gemm NULL desc");
    W2gFfiOut plan = {0}, sinfo = {0};
    int64_t drc = w2gf_as_wgmma_gemm_desc_check((const uint8_t *)desc, (int64_t)sizeof(*desc),
                                                (uint8_t *)&plan, (int64_t)sizeof(plan));
    if (drc != 0) return ffi_wgmma_fail_class(2, drc, "wgmma_grouped_gemm", "invalid descriptor");

    RtState *st = NULL;
    bool capturing = false;
    int32_t rc = ffi_wgmma_enter_session(handle, false, "wgmma_grouped_gemm", &st, &capturing);
    if (rc != RT_FFI_OK) return rc;

    enum { G_X = 0, G_W, G_OFF, G_BIAS, G_ALPHA, G_OUT, G_COUNT };
    const uint64_t handles[G_COUNT] = {
        desc->x_h, desc->w_h, desc->offsets_h, desc->bias_h, desc->alpha_h, desc->out_h
    };
    static const char *const names[G_COUNT] = { "x", "w", "offsets", "bias", "alpha", "out" };
    const uint32_t write_mask = (1u << G_OUT);

    RtSlot *slots[G_COUNT] = {0};
    W2gFfiSlot ws[G_COUNT];
    rc = ffi_wgmma_lookup_slots(st, handles, names, G_COUNT, 0x27u, slots, ws);
    if (rc != RT_FFI_OK) return ffi_leave(rc);
    int64_t src = w2gf_as_wgmma_gemm_slots_check((const uint8_t *)ws, (int64_t)sizeof(ws),
                                                 (const uint8_t *)&plan, (int64_t)sizeof(plan),
                                                 (uint8_t *)&sinfo, (int64_t)sizeof(sinfo));
    if (src != 0) return ffi_leave(ffi_wgmma_fail_class(3, src, "wgmma_grouped_gemm", "shape or overlap error"));
    if (plan.v5 != 0) return ffi_leave(RT_FFI_OK);

    RtSm90Dtype in_dt = (RtSm90Dtype)sinfo.v0, out_dt = (RtSm90Dtype)sinfo.v1;
    bool bias_is_f32 = (sinfo.v2 != 0);
    if (!st->is_cuda) {
        rc = ffi_wgmma_grouped_gemm_cpu(
            slots[G_X], slots[G_W], slots[G_OFF], slots[G_BIAS], slots[G_ALPHA], slots[G_OUT],
            in_dt, out_dt, bias_is_f32, desc->G, desc->total_M, desc->K, desc->N,
            desc->ab_scale, desc->out_inv_scale, desc->epilogue);
        return ffi_wgmma_finish(st, rc, slots, handles, G_COUNT, write_mask);
    }

    FfiWgmmaEntry *e = NULL;
    rc = ffi_wgmma_ensure_cu(st, g_ffi_active_slot->session_id, capturing, &e);
    if (rc != RT_FFI_OK) return ffi_leave(rc);

    /* For external 0-element X/W tensors when K == 0, substitute offsets's 4B-aligned dev_ptr. */
    CUdeviceptr off_ptr = slots[G_OFF]->dev_ptr;
    CUdeviceptr x_ptr = (CUdeviceptr)w10_wg_ffi_sub_ptr(desc->K, (int64_t)slots[G_X]->dev_ptr, (int64_t)off_ptr);
    CUdeviceptr w_ptr = (CUdeviceptr)w10_wg_ffi_sub_ptr(desc->K, (int64_t)slots[G_W]->dev_ptr, (int64_t)off_ptr);
    CUresult cr = rt_cuda_sm90a_grouped_gemm(
        st, &e->cu, in_dt, out_dt, bias_is_f32, x_ptr, w_ptr, off_ptr,
        slots[G_BIAS] ? slots[G_BIAS]->dev_ptr : 0, slots[G_ALPHA] ? slots[G_ALPHA]->dev_ptr : 0,
        slots[G_OUT]->dev_ptr, desc->G, desc->total_M, desc->K, desc->N,
        desc->ab_scale, desc->out_inv_scale, (RtSm90Epilogue)desc->epilogue);
    return ffi_wgmma_finish_cu(st, cr, "wgmma_grouped_gemm", slots, handles, G_COUNT, write_mask);
}

#endif /* ALIEN_ML_RT_FFI_SM90A_WGMMA_H */
