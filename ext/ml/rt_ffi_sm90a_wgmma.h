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

_Static_assert(RT_FFI_WGMMA_ATTN_SOFTMAX_FULL == (uint32_t)RT_SM90_ATTN_SOFTMAX_FULL &&
                   RT_FFI_WGMMA_ATTN_SOFTMAX_CAUSAL == (uint32_t)RT_SM90_ATTN_SOFTMAX_CAUSAL &&
                   RT_FFI_WGMMA_ATTN_HSTU_FULL == (uint32_t)RT_SM90_ATTN_HSTU_FULL &&
                   RT_FFI_WGMMA_ATTN_HSTU_CAUSAL == (uint32_t)RT_SM90_ATTN_HSTU_CAUSAL,
               "RtFfiWgmma attention mode enum mismatch");
_Static_assert(RT_FFI_WGMMA_EP_NONE == (uint32_t)RT_SM90_EP_NONE &&
                   RT_FFI_WGMMA_EP_RELU == (uint32_t)RT_SM90_EP_RELU &&
                   RT_FFI_WGMMA_EP_SILU == (uint32_t)RT_SM90_EP_SILU &&
                   RT_FFI_WGMMA_EP_GELU == (uint32_t)RT_SM90_EP_GELU,
               "RtFfiWgmma epilogue enum mismatch");
_Static_assert(sizeof(RtFfiWgmmaJaggedAttnDesc) == 128 &&
                   offsetof(RtFfiWgmmaJaggedAttnDesc, q_h) == 0 &&
                   offsetof(RtFfiWgmmaJaggedAttnDesc, lse_h) == 48 &&
                   offsetof(RtFfiWgmmaJaggedAttnDesc, B) == 56 &&
                   offsetof(RtFfiWgmmaJaggedAttnDesc, H_kv) == 96 &&
                   offsetof(RtFfiWgmmaJaggedAttnDesc, head_dim) == 104 &&
                   offsetof(RtFfiWgmmaJaggedAttnDesc, mode) == 108 &&
                   offsetof(RtFfiWgmmaJaggedAttnDesc, eff_scale) == 112 &&
                   offsetof(RtFfiWgmmaJaggedAttnDesc, out_scale) == 116 &&
                   offsetof(RtFfiWgmmaJaggedAttnDesc, reserved0) == 120 &&
                   offsetof(RtFfiWgmmaJaggedAttnDesc, reserved1) == 124,
               "RtFfiWgmmaJaggedAttnDesc ABI layout mismatch");
_Static_assert(sizeof(RtFfiWgmmaGroupedGemmDesc) == 96 &&
                   offsetof(RtFfiWgmmaGroupedGemmDesc, x_h) == 0 &&
                   offsetof(RtFfiWgmmaGroupedGemmDesc, out_h) == 40 &&
                   offsetof(RtFfiWgmmaGroupedGemmDesc, G) == 48 &&
                   offsetof(RtFfiWgmmaGroupedGemmDesc, N) == 72 &&
                   offsetof(RtFfiWgmmaGroupedGemmDesc, ab_scale) == 80 &&
                   offsetof(RtFfiWgmmaGroupedGemmDesc, out_inv_scale) == 84 &&
                   offsetof(RtFfiWgmmaGroupedGemmDesc, epilogue) == 88 &&
                   offsetof(RtFfiWgmmaGroupedGemmDesc, reserved) == 92,
               "RtFfiWgmmaGroupedGemmDesc ABI layout mismatch");

/* -------------------------------------------------------------------------
 * Session-scoped CUDA PTX module registry (guarded by g_ffi_mu)
 * ------------------------------------------------------------------------- */

typedef struct {
    uint64_t sid;
    RtSm90WgmmaState cu;
} FfiWgmmaEntry;

static FfiWgmmaEntry *g_ffi_wgmma = NULL;
static size_t g_ffi_wgmma_len = 0;
static size_t g_ffi_wgmma_cap = 0;

static FfiWgmmaEntry *ffi_wgmma_find(uint64_t sid) {
    for (size_t i = 0; i < g_ffi_wgmma_len; ++i) {
        if (g_ffi_wgmma[i].sid == sid) return &g_ffi_wgmma[i];
    }
    return NULL;
}

static FfiWgmmaEntry *ffi_wgmma_get_or_alloc(uint64_t sid) {
    FfiWgmmaEntry *e = ffi_wgmma_find(sid);
    if (e != NULL) return e;
    if (g_ffi_wgmma_len == g_ffi_wgmma_cap) {
        size_t new_cap = g_ffi_wgmma_cap ? g_ffi_wgmma_cap * 2u : 4u;
        if (new_cap < g_ffi_wgmma_cap || new_cap > SIZE_MAX / sizeof(*g_ffi_wgmma)) return NULL;
        FfiWgmmaEntry *grown = realloc(g_ffi_wgmma, new_cap * sizeof(*grown));
        if (grown == NULL) return NULL;
        g_ffi_wgmma = grown;
        g_ffi_wgmma_cap = new_cap;
    }
    e = &g_ffi_wgmma[g_ffi_wgmma_len++];
    memset(e, 0, sizeof(*e));
    e->sid = sid;
    return e;
}

/* Releases session-owned WGMMA CUDA modules (caller holds g_ffi_mu). */
static void ffi_wgmma_cleanup_session(RtState *st, uint64_t sid, bool cuda_abandoned) {
    if (g_ffi_wgmma_len == 0) {
        if (g_ffi_wgmma != NULL) {
            free(g_ffi_wgmma);
            g_ffi_wgmma = NULL;
            g_ffi_wgmma_cap = 0;
        }
        return;
    }
    size_t keep = 0;
    for (size_t i = 0; i < g_ffi_wgmma_len; ++i) {
        FfiWgmmaEntry *e = &g_ffi_wgmma[i];
        if (e->sid != sid) {
            if (keep != i) g_ffi_wgmma[keep] = *e;
            keep++;
            continue;
        }
        if (!cuda_abandoned && st != NULL && st->is_cuda && st->cu.loaded) {
            if (e->cu.initialized) {
                rt_cuda_sm90a_wgmma_free(st, &e->cu);
            }
        } else if (e->cu.cu_lib != NULL) {
            dlclose(e->cu.cu_lib);
            e->cu.cu_lib = NULL;
        }
    }
    g_ffi_wgmma_len = keep;
    if (g_ffi_wgmma_len == 0) {
        free(g_ffi_wgmma);
        g_ffi_wgmma = NULL;
        g_ffi_wgmma_cap = 0;
    }
}

/* Resets registry pointers in a fork() child without touching parent memory or CUDA handles. */
static void ffi_wgmma_fork_reset(void) {
    g_ffi_wgmma = NULL;
    g_ffi_wgmma_len = 0;
    g_ffi_wgmma_cap = 0;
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
    if (!st->cu.loaded || !st->cu.cuModuleLoadDataEx || !st->cu.cuModuleGetFunction ||
        !st->cu.cuLaunchKernel) {
        return ffi_fail(RT_FFI_E_UNSUPPORTED, "ERR_NO_CUDA wgmma requires CUDA driver module/launch APIs");
    }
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

/* -------------------------------------------------------------------------
 * Bit-exact OFP8 E4M3FN codecs & scalar math helpers for CPU references
 * ------------------------------------------------------------------------- */

/* Bit-exact match to _sw_e4m3_to_f32 in ptx_sm90a_wgmma.py and Hopper/Ada HW E4M3FN decode. */
static inline float ffi_wgmma_e4m3_to_f32(uint8_t b) {
    uint32_t sign = ((uint32_t)(b & 0x80u)) << 24;
    uint32_t e = ((uint32_t)(b & 0x78u)) >> 3;
    uint32_t m = (uint32_t)(b & 0x07u);
    uint32_t bits;
    if (e == 15u && m == 7u) {
        bits = 0x7fc00000u; /* canonical qNaN */
    } else if (e > 0u) {
        bits = sign | ((e + 120u) << 23) | (m << 20);
    } else if (m == 0u) {
        bits = sign;
    } else {
        /* Subnormal m in 1..7: value = m * 2^-9 */
        uint32_t shift = (m >= 4u) ? 1u : ((m >= 2u) ? 2u : 3u);
        uint32_t ef = 121u - shift;
        uint32_t mf = (m << shift) & 0x07u;
        bits = sign | (ef << 23) | (mf << 20);
    }
    float out;
    memcpy(&out, &bits, sizeof(out));
    return out;
}

/* Bit-exact match to _sw_f32_to_e4m3 in ptx_sm90a_wgmma.py and sm_89/sm_90a cvt.rn.satfinite.e4m3x2.f32. */
static inline uint8_t ffi_wgmma_f32_to_e4m3(float src) {
    uint32_t t0;
    memcpy(&t0, &src, sizeof(t0));
    uint32_t sign = (t0 & 0x80000000u) >> 24;
    uint32_t mag = t0 & 0x7fffffffu;
    if (mag > 0x7f800000u) return 0x7fu; /* canonical NaN */
    uint32_t exp = mag >> 23;
    uint32_t frac = mag & 0x007fffffu;
    uint32_t dst;
    if (mag < 0x3c800000u) {
        if (exp < 117u) {
            dst = 0u;
        } else {
            uint32_t sig = frac | 0x00800000u;
            uint32_t shift = 141u - exp; /* 21..24 */
            dst = sig >> shift;
            uint32_t rem = sig << (32u - shift);
            if (rem > 0x80000000u || (rem == 0x80000000u && (dst & 1u))) dst++;
        }
    } else if (exp >= 136u) {
        dst = 0x7eu;
    } else {
        dst = ((exp - 120u) << 3) | (frac >> 20);
        uint32_t tail = (frac & 0x000fffffu) + (dst & 1u);
        if (tail > 0x00080000u) dst++;
    }
    if (dst > 0x7eu) dst = 0x7eu;
    return (uint8_t)(dst | sign);
}

static inline double ffi_wgmma_load_val(const void *ptr, int64_t idx, RtSm90Dtype dt) {
    if (dt == RT_SM90_DT_E4M3) return (double)ffi_wgmma_e4m3_to_f32(((const uint8_t *)ptr)[idx]);
    if (dt == RT_SM90_DT_F32) return (double)((const float *)ptr)[idx];
    return (double)rt_bf16_to_f32(((const uint16_t *)ptr)[idx]);
}

static inline void ffi_wgmma_store_val(void *ptr, int64_t idx, double v, RtSm90Dtype dt) {
    float fv = (float)v;
    if (dt == RT_SM90_DT_E4M3) {
        ((uint8_t *)ptr)[idx] = ffi_wgmma_f32_to_e4m3(fv);
    } else if (dt == RT_SM90_DT_F32) {
        ((float *)ptr)[idx] = fv;
    } else {
        ((uint16_t *)ptr)[idx] = rt_f32_to_bf16(fv);
    }
}

static inline double ffi_wgmma_sigmoid_d(double x) {
    if (isnan(x)) return x;
    if (x < -88.0) return 0.0;
    if (x >= 0.0) return 1.0 / (1.0 + exp(-x));
    double e = exp(x);
    return e / (1.0 + e);
}

static inline double ffi_wgmma_apply_epilogue(double y, uint32_t ep) {
    if (ep == RT_FFI_WGMMA_EP_NONE) return y;
    /* NaN-propagating like the GPU epilogue's max.NaN.f32 (sm_90a / sm_89 / sm_80), so CPU and CUDA sessions agree. */
    if (ep == RT_FFI_WGMMA_EP_RELU) return (y > 0.0 || isnan(y)) ? y : 0.0;
    if (ep == RT_FFI_WGMMA_EP_SILU) return y * ffi_wgmma_sigmoid_d(y);
    /* Tanh-approx GELU: x * sigmoid(2 * sqrt(2/pi) * (x + 0.044715 * x^3)) */
    const double k_two_sqrt_2_over_pi = 1.5957691216057308;
    double inner = k_two_sqrt_2_over_pi * (y + 0.044715 * y * y * y);
    return y * ffi_wgmma_sigmoid_d(inner);
}

static inline void ffi_wgmma_clamp_range(const int32_t *offs, int64_t idx, int64_t total,
                                         int64_t *out_s, int64_t *out_e) {
    int32_t rs = offs[idx];
    int32_t re = offs[idx + 1];
    if (rs < 0) rs = 0;
    if (re < rs) re = rs;
    int64_t s = (int64_t)rs;
    int64_t e = (int64_t)re;
    if (s > total) s = total;
    if (e > total) e = total;
    *out_s = s;
    *out_e = e;
}

/* -------------------------------------------------------------------------
 * Slot validation, disjointness, and cache invalidation helpers
 * ------------------------------------------------------------------------- */

static int32_t ffi_wgmma_lookup_slot(RtState *st, uint64_t h, bool required,
                                     const char *name, RtSlot **out_slot) {
    *out_slot = NULL;
    if (h == 0) {
        if (required) {
            return ffi_fail(RT_FFI_E_INVAL, "ERR_INVALID_ARG wgmma missing required %s handle", name);
        }
        return RT_FFI_OK;
    }
    RtSlot *s = rt_lookup_handle(st, h);
    if (s == NULL) {
        return ffi_fail(RT_FFI_E_STALE, "ERR_STALE_HANDLE wgmma stale %s handle", name);
    }
    if (s->is_mmap || rt_slot_is_readonly(s) || s->is_kv_pool || s->is_metal) {
        return ffi_fail(RT_FFI_E_INVAL, "ERR_INVALID_ARG wgmma %s rejects mmap, kv_pool, or Metal tensors", name);
    }
    if (s->is_cuda != st->is_cuda) {
        return ffi_fail(RT_FFI_E_INVAL, "ERR_INVALID_ARG wgmma %s backend mismatch", name);
    }
    size_t eb = rt_dtype_size(s->dtype);
    if (eb == 0 || s->numel < 0 || (uint64_t)s->numel > SIZE_MAX / eb ||
        s->nbytes != (size_t)s->numel * eb || (!s->is_external && s->nbytes > s->alloc_bytes)) {
        return ffi_fail(RT_FFI_E_INVAL, "ERR_INVALID_ARG wgmma %s has malformed tensor backing", name);
    }
    if (s->nbytes > 0) {
        if (s->is_cuda) {
            if (!s->dev_ptr || ((uint64_t)s->dev_ptr % eb) != 0 || s->nbytes > UINT64_MAX - (uint64_t)s->dev_ptr) {
                return ffi_fail(RT_FFI_E_INVAL, "ERR_INVALID_ARG wgmma %s misaligned or null CUDA buffer", name);
            }
        } else {
            uintptr_t p = (uintptr_t)s->host_ptr;
            if (!s->host_ptr || (p % eb) != 0 || s->nbytes > UINTPTR_MAX - p) {
                return ffi_fail(RT_FFI_E_INVAL, "ERR_INVALID_ARG wgmma %s misaligned or null host buffer", name);
            }
        }
    }
    *out_slot = s;
    return RT_FFI_OK;
}

static bool ffi_wgmma_slots_overlap(const RtSlot *a, const RtSlot *b) {
    if (!a || !b || a->nbytes == 0 || b->nbytes == 0) return false;
    if (a->is_cuda) {
        uint64_t a0 = (uint64_t)a->dev_ptr, a1 = a0 + a->nbytes;
        uint64_t b0 = (uint64_t)b->dev_ptr, b1 = b0 + b->nbytes;
        return a0 < b1 && b0 < a1;
    }
    uintptr_t a0 = (uintptr_t)a->host_ptr, a1 = a0 + a->nbytes;
    uintptr_t b0 = (uintptr_t)b->host_ptr, b1 = b0 + b->nbytes;
    return a0 < b1 && b0 < a1;
}

/* Rejects any non-empty writable output overlapping any other non-empty input or output. */
static int32_t ffi_wgmma_check_disjoint(RtSlot *const *slots, const uint64_t *handles,
                                        unsigned count, uint32_t write_mask, const char *op) {
    for (unsigned i = 0; i < count; ++i) {
        if (!slots[i] || slots[i]->nbytes == 0) continue;
        for (unsigned j = i + 1; j < count; ++j) {
            if (!slots[j] || slots[j]->nbytes == 0) continue;
            if ((write_mask & ((1u << i) | (1u << j))) == 0u) continue;
            if (handles[i] == handles[j] || ffi_wgmma_slots_overlap(slots[i], slots[j])) {
                return ffi_fail(RT_FFI_E_INVAL,
                                "ERR_INVALID_ARG %s writable output overlaps another operand", op);
            }
        }
    }
    return RT_FFI_OK;
}

static void ffi_wgmma_invalidate_writes(RtState *st, RtSlot *const *slots, const uint64_t *handles,
                                        unsigned count, uint32_t write_mask) {
    bool any_written = false;
    bool any_external_cpu = false;
    for (unsigned i = 0; i < count; ++i) {
        if ((write_mask & (1u << i)) == 0u || !slots[i] || slots[i]->nbytes == 0) continue;
        any_written = true;
        if (!st->is_cuda) {
            rt_wpack_invalidate_slot(st, handles[i], slots[i]->host_ptr);
            if (slots[i]->is_external) any_external_cpu = true;
        }
    }
    if (any_written) ht_dense_invalidate(st);
    if (any_external_cpu) rt_wpack_release_state(st);
}

/* -------------------------------------------------------------------------
 * Double-precision CPU Reference Implementations (P1 Jagged Attn & P1.5 Grouped GEMM)
 * ------------------------------------------------------------------------- */

static int32_t ffi_wgmma_jagged_attn_cpu(
    const RtSlot *sq, const RtSlot *sk, const RtSlot *sv,
    const RtSlot *scuq, const RtSlot *scuk, RtSlot *sout, RtSlot *slse,
    RtSm90Dtype in_dt, RtSm90Dtype out_dt,
    int64_t B, int64_t total_q, int64_t total_k, int64_t max_q,
    int64_t H, int64_t H_kv, int head_dim,
    float eff_scale, float out_scale, uint32_t mode
) {
    if (B == 0 || total_q == 0 || max_q == 0) return RT_FFI_OK;
    const int32_t *cu_q = (const int32_t *)scuq->host_ptr;
    const int32_t *cu_k = (const int32_t *)scuk->host_ptr;
    const bool causal = (mode & 1u) != 0u;
    const bool hstu = (mode & 2u) != 0u;
    const int64_t gqa = H / H_kv;
    const int64_t D = (int64_t)head_dim;
    const double d_eff = (double)eff_scale;
    const double d_out = (double)out_scale;
    /* Cap query tiles per sequence identically to CUDA gridDim.y = ceil(max_q / 64). */
    const int64_t max_q_grid = ((max_q / 64) + ((max_q % 64) != 0 ? 1 : 0)) * 64;

    int64_t max_lk = 0;
    for (int64_t b = 0; b < B; ++b) {
        int64_t ks = 0, ke = 0;
        ffi_wgmma_clamp_range(cu_k, b, total_k, &ks, &ke);
        if (ke - ks > max_lk) max_lk = ke - ks;
    }

    double *scores = NULL;
    if (!hstu && max_lk > 0) {
        if ((uint64_t)max_lk > SIZE_MAX / sizeof(double)) {
            return ffi_fail(RT_FFI_E_OOM, "ERR_OOM wgmma_jagged_attn CPU score buffer overflow");
        }
        scores = (double *)malloc((size_t)max_lk * sizeof(double));
        if (!scores) {
            return ffi_fail(RT_FFI_E_OOM, "ERR_OOM wgmma_jagged_attn CPU score buffer allocation failed");
        }
    }

    double acc[256];
    for (int64_t b = 0; b < B; ++b) {
        int64_t qs = 0, qe = 0, ks = 0, ke = 0;
        ffi_wgmma_clamp_range(cu_q, b, total_q, &qs, &qe);
        ffi_wgmma_clamp_range(cu_k, b, total_k, &ks, &ke);
        int64_t lq = qe - qs;
        int64_t lk = ke - ks;
        if (lq <= 0) continue;
        int64_t lq_run = (lq < max_q_grid) ? lq : max_q_grid;

        for (int64_t h = 0; h < H; ++h) {
            int64_t hkv = h / gqa;
            for (int64_t qi = 0; qi < lq_run; ++qi) {
                int64_t q_tok = qs + qi;
                int64_t q_off = (q_tok * H + h) * D;
                int64_t out_off = q_off;

                int64_t k_lim = lk;
                if (causal) {
                    /* Visible keys satisfy: ki + lq <= qi + lk => ki <= qi + lk - lq. */
                    int64_t max_vis = qi + lk - lq + 1;
                    if (max_vis < 0) k_lim = 0;
                    else if (max_vis < k_lim) k_lim = max_vis;
                }

                if (k_lim <= 0) {
                    for (int64_t d = 0; d < D; ++d) {
                        ffi_wgmma_store_val(sout->host_ptr, out_off + d, 0.0, out_dt);
                    }
                    if (slse && !hstu) {
                        ((float *)slse->host_ptr)[h * total_q + q_tok] = -INFINITY;
                    }
                    continue;
                }

                for (int64_t d = 0; d < D; ++d) acc[d] = 0.0;

                if (hstu) {
                    for (int64_t ki = 0; ki < k_lim; ++ki) {
                        int64_t kv_off = ((ks + ki) * H_kv + hkv) * D;
                        double dot = 0.0;
                        for (int64_t d = 0; d < D; ++d) {
                            dot += ffi_wgmma_load_val(sq->host_ptr, q_off + d, in_dt) *
                                   ffi_wgmma_load_val(sk->host_ptr, kv_off + d, in_dt);
                        }
                        double s = dot * d_eff;
                        double p = s * ffi_wgmma_sigmoid_d(s);
                        for (int64_t d = 0; d < D; ++d) {
                            acc[d] += p * ffi_wgmma_load_val(sv->host_ptr, kv_off + d, in_dt);
                        }
                    }
                    for (int64_t d = 0; d < D; ++d) {
                        ffi_wgmma_store_val(sout->host_ptr, out_off + d, acc[d] * d_out, out_dt);
                    }
                } else {
                    double m = -INFINITY;
                    for (int64_t ki = 0; ki < k_lim; ++ki) {
                        int64_t kv_off = ((ks + ki) * H_kv + hkv) * D;
                        double dot = 0.0;
                        for (int64_t d = 0; d < D; ++d) {
                            dot += ffi_wgmma_load_val(sq->host_ptr, q_off + d, in_dt) *
                                   ffi_wgmma_load_val(sk->host_ptr, kv_off + d, in_dt);
                        }
                        double s = dot * d_eff;
                        scores[ki] = s;
                        if (s > m || isnan(s)) m = s;
                    }
                    if (m == -INFINITY) {
                        /* Every visible score is -inf: the GPU kernels use -inf as their mask sentinel, so
                         * treat the row as fully masked (out 0, lse -inf), as they do. */
                        for (int64_t d = 0; d < D; ++d) {
                            ffi_wgmma_store_val(sout->host_ptr, out_off + d, 0.0, out_dt);
                        }
                        if (slse) ((float *)slse->host_ptr)[h * total_q + q_tok] = -INFINITY;
                        continue;
                    }
                    double sum_w = 0.0;
                    for (int64_t ki = 0; ki < k_lim; ++ki) {
                        double w = exp(scores[ki] - m);
                        scores[ki] = w;
                        sum_w += w;
                    }
                    bool bad_sm = isnan(m) || isnan(sum_w);
                    if (slse) {
                        float lse_v = bad_sm ? (float)NAN
                                             : ((sum_w > 0.0) ? (float)(m + log(sum_w)) : -INFINITY);
                        ((float *)slse->host_ptr)[h * total_q + q_tok] = lse_v;
                    }
                    double inv_sum = bad_sm ? (double)NAN : ((sum_w > 0.0) ? (d_out / sum_w) : 0.0);
                    for (int64_t ki = 0; ki < k_lim; ++ki) {
                        int64_t kv_off = ((ks + ki) * H_kv + hkv) * D;
                        double w = scores[ki];
                        for (int64_t d = 0; d < D; ++d) {
                            acc[d] += w * ffi_wgmma_load_val(sv->host_ptr, kv_off + d, in_dt);
                        }
                    }
                    for (int64_t d = 0; d < D; ++d) {
                        ffi_wgmma_store_val(sout->host_ptr, out_off + d, acc[d] * inv_sum, out_dt);
                    }
                }
            }
        }
    }

    free(scores);
    return RT_FFI_OK;
}

static int32_t ffi_wgmma_grouped_gemm_cpu(
    const RtSlot *sx, const RtSlot *sw, const RtSlot *soff,
    const RtSlot *sbias, const RtSlot *salpha, RtSlot *sout,
    RtSm90Dtype in_dt, RtSm90Dtype out_dt, bool bias_is_f32,
    int64_t G, int64_t total_M, int64_t K, int64_t N,
    float ab_scale, float out_inv_scale, uint32_t epilogue
) {
    if (G == 0 || total_M == 0 || N == 0) return RT_FFI_OK;
    const int32_t *offs = (const int32_t *)soff->host_ptr;
    const float *alpha = salpha ? (const float *)salpha->host_ptr : NULL;
    const RtSm90Dtype bias_dt = bias_is_f32 ? RT_SM90_DT_F32 : RT_SM90_DT_BF16;
    const double d_out_inv = (double)out_inv_scale;

    for (int64_t g = 0; g < G; ++g) {
        int64_t m0 = 0, m1 = 0;
        ffi_wgmma_clamp_range(offs, g, total_M, &m0, &m1);
        if (m1 <= m0) continue;
        double ag = alpha ? (double)alpha[g] : (double)ab_scale;
        int64_t w_g_base = g * N * K;
        int64_t b_g_base = g * N;

        for (int64_t m = m0; m < m1; ++m) {
            int64_t x_base = m * K;
            int64_t o_base = m * N;
            for (int64_t n = 0; n < N; ++n) {
                double acc = 0.0;
                int64_t w_row = w_g_base + n * K;
                for (int64_t k = 0; k < K; ++k) {
                    acc += ffi_wgmma_load_val(sx->host_ptr, x_base + k, in_dt) *
                           ffi_wgmma_load_val(sw->host_ptr, w_row + k, in_dt);
                }
                double y = acc * ag;
                if (sbias) {
                    y += ffi_wgmma_load_val(sbias->host_ptr, b_g_base + n, bias_dt);
                }
                y = ffi_wgmma_apply_epilogue(y, epilogue) * d_out_inv;
                ffi_wgmma_store_val(sout->host_ptr, o_base + n, y, out_dt);
            }
        }
    }
    return RT_FFI_OK;
}

/* -------------------------------------------------------------------------
 * Public C ABI Entry Points
 * ------------------------------------------------------------------------- */

RT_FFI_API int32_t alien_ml_ffi_wgmma_prepare(RtFfiState *handle) {
    RtState *st = NULL;
    int32_t rc = ffi_enter(handle, false, &st);
    if (rc != RT_FFI_OK) return rc;
    rc = ffi_check_poison(st);
    if (rc != RT_FFI_OK) return ffi_leave(rc);
    if (!st->is_cuda) return ffi_leave(RT_FFI_OK);

    int cap_st = rt_cuda_capture_state(st);
    if (cap_st < 0) {
        st->poisoned = true;
        return ffi_leave(ffi_fail(RT_FFI_E_POISONED,
                                  "ERR_SESSION_POISONED CUDA stream query failed in wgmma_prepare"));
    }
    if (cap_st > 0) {
        return ffi_leave(ffi_fail(RT_FFI_E_UNSUPPORTED,
                                  "ERR_CAPTURE alien_ml_ffi_wgmma_prepare must be called before CUDA Graph capture"));
    }
    if (!ffi_join_async_if_pending(st)) {
        return ffi_leave(ffi_fail(RT_FFI_E_POISONED,
                                  "ERR_SESSION_POISONED async plan join failed before wgmma_prepare"));
    }

    FfiWgmmaEntry *e = NULL;
    rc = ffi_wgmma_ensure_cu(st, g_ffi_active_slot->session_id, false, &e);
    return ffi_leave(rc);
}

RT_FFI_API int32_t alien_ml_ffi_wgmma_jagged_attn_fwd(RtFfiState *handle,
                                                      const RtFfiWgmmaJaggedAttnDesc *desc) {
    if (desc == NULL) {
        return ffi_fail(RT_FFI_E_INVAL, "ERR_INVALID_ARG wgmma_jagged_attn_fwd NULL desc");
    }
    if (desc->reserved0 != 0u || desc->reserved1 != 0u) {
        return ffi_fail(RT_FFI_E_INVAL, "ERR_INVALID_ARG wgmma_jagged_attn_fwd non-zero reserved field");
    }
    if (rt_sm90_dim_idx(desc->head_dim) < 0) {
        return ffi_fail(RT_FFI_E_INVAL,
                        "ERR_INVALID_ARG wgmma_jagged_attn_fwd head_dim %d must be 64, 128, 192, or 256",
                        (int)desc->head_dim);
    }
    if (desc->mode > RT_FFI_WGMMA_ATTN_HSTU_CAUSAL) {
        return ffi_fail(RT_FFI_E_INVAL, "ERR_INVALID_ARG wgmma_jagged_attn_fwd invalid mode %u", desc->mode);
    }
    if (desc->B < 0 || desc->total_q < 0 || desc->total_k < 0 || desc->max_q < 0 ||
        desc->H <= 0 || desc->H_kv <= 0 || (desc->H % desc->H_kv) != 0) {
        return ffi_fail(RT_FFI_E_INVAL,
                        "ERR_INVALID_ARG wgmma_jagged_attn_fwd invalid shape B=%" PRId64 " H=%" PRId64 " H_kv=%" PRId64,
                        desc->B, desc->H, desc->H_kv);
    }
    if (!isfinite(desc->eff_scale) || !isfinite(desc->out_scale)) {
        return ffi_fail(RT_FFI_E_INVAL, "ERR_INVALID_ARG wgmma_jagged_attn_fwd scales must be finite");
    }
    if (desc->B == INT64_MAX) {
        return ffi_fail(RT_FFI_E_INVAL, "ERR_SHAPE wgmma_jagged_attn_fwd B+1 overflow");
    }
    int64_t D = (int64_t)desc->head_dim;
    if (desc->H > INT64_MAX / D || desc->H_kv > INT64_MAX / D) {
        return ffi_fail(RT_FFI_E_INVAL, "ERR_SHAPE wgmma_jagged_attn_fwd H*D overflow");
    }
    int64_t hd = desc->H * D;
    int64_t hkvd = desc->H_kv * D;
    if ((desc->total_q > 0 && desc->total_q > INT64_MAX / hd) ||
        (desc->total_k > 0 && desc->total_k > INT64_MAX / hkvd) ||
        (desc->total_q > 0 && desc->total_q > INT64_MAX / desc->H)) {
        return ffi_fail(RT_FFI_E_INVAL, "ERR_SHAPE wgmma_jagged_attn_fwd tensor numel overflow");
    }
    if (desc->B > 0 && desc->total_q > 0 && desc->max_q > 0) {
        int64_t qt = (desc->max_q / 64) + ((desc->max_q % 64) != 0 ? 1 : 0);
        if (desc->H > 0x7FFFFFFFLL / desc->B || qt > 65535LL) {
            return ffi_fail(RT_FFI_E_INVAL, "ERR_SHAPE wgmma_jagged_attn_fwd exceeds CUDA grid limits");
        }
    }

    int64_t q_numel = desc->total_q * hd;
    int64_t kv_numel = desc->total_k * hkvd;
    int64_t lse_numel = desc->H * desc->total_q;
    int64_t cu_numel = desc->B + 1;

    RtState *st = NULL;
    int32_t rc = ffi_enter(handle, false, &st);
    if (rc != RT_FFI_OK) return rc;
    rc = ffi_check_poison(st);
    if (rc != RT_FFI_OK) return ffi_leave(rc);

    bool capturing = false;
    if (st->is_cuda) {
        int cap_st = rt_cuda_capture_state(st);
        if (cap_st < 0) {
            st->poisoned = true;
            return ffi_leave(ffi_fail(RT_FFI_E_POISONED,
                                      "ERR_SESSION_POISONED CUDA stream query failed before wgmma_jagged_attn_fwd"));
        }
        capturing = (cap_st > 0);
        if (!capturing && !ffi_join_async_if_pending(st)) {
            return ffi_leave(ffi_fail(RT_FFI_E_POISONED,
                                      "ERR_SESSION_POISONED async plan join failed before wgmma_jagged_attn_fwd"));
        }
    }

    enum { A_Q = 0, A_K, A_V, A_CUQ, A_CUK, A_OUT, A_LSE, A_COUNT };
    const uint64_t handles[A_COUNT] = {
        desc->q_h, desc->k_h, desc->v_h, desc->cu_q_h, desc->cu_k_h, desc->out_h, desc->lse_h
    };
    static const char *const names[A_COUNT] = {
        "q", "k", "v", "cu_q", "cu_k", "out", "lse"
    };
    const uint32_t write_mask = (1u << A_OUT) | (1u << A_LSE);

    RtSlot *slots[A_COUNT] = {0};
    for (unsigned i = 0; i < A_COUNT; ++i) {
        rc = ffi_wgmma_lookup_slot(st, handles[i], i != A_LSE, names[i], &slots[i]);
        if (rc != RT_FFI_OK) return ffi_leave(rc);
    }

    RtSlot *sq = slots[A_Q];
    RtSlot *sk = slots[A_K];
    RtSlot *sv = slots[A_V];
    RtSlot *scuq = slots[A_CUQ];
    RtSlot *scuk = slots[A_CUK];
    RtSlot *sout = slots[A_OUT];
    RtSlot *slse = slots[A_LSE];

    if (sq->dtype != DT_BF16 && sq->dtype != DT_U8) {
        return ffi_leave(ffi_fail(RT_FFI_E_DTYPE, "ERR_DTYPE wgmma_jagged_attn_fwd q must be bf16 or u8 (e4m3)"));
    }
    if (sk->dtype != sq->dtype || sv->dtype != sq->dtype) {
        return ffi_leave(ffi_fail(RT_FFI_E_DTYPE, "ERR_DTYPE wgmma_jagged_attn_fwd k/v dtype must match q"));
    }
    if (scuq->dtype != DT_I32 || scuk->dtype != DT_I32) {
        return ffi_leave(ffi_fail(RT_FFI_E_DTYPE, "ERR_DTYPE wgmma_jagged_attn_fwd cu_q and cu_k must be i32"));
    }
    if (sq->dtype == DT_BF16) {
        if (sout->dtype != DT_BF16) {
            return ffi_leave(ffi_fail(RT_FFI_E_DTYPE,
                                      "ERR_DTYPE wgmma_jagged_attn_fwd bf16 input requires bf16 out"));
        }
    } else {
        if (sout->dtype != DT_BF16 && sout->dtype != DT_U8) {
            return ffi_leave(ffi_fail(RT_FFI_E_DTYPE,
                                      "ERR_DTYPE wgmma_jagged_attn_fwd e4m3 input requires bf16 or u8 (e4m3) out"));
        }
    }
    if (slse && slse->dtype != DT_F32) {
        return ffi_leave(ffi_fail(RT_FFI_E_DTYPE, "ERR_DTYPE wgmma_jagged_attn_fwd lse must be f32"));
    }

    if (sq->numel != q_numel || sout->numel != q_numel) {
        return ffi_leave(ffi_fail(RT_FFI_E_INVAL, "ERR_SHAPE wgmma_jagged_attn_fwd q/out numel != total_q*H*D"));
    }
    if (sk->numel != kv_numel || sv->numel != kv_numel) {
        return ffi_leave(ffi_fail(RT_FFI_E_INVAL, "ERR_SHAPE wgmma_jagged_attn_fwd k/v numel != total_k*H_kv*D"));
    }
    if (scuq->numel != cu_numel || scuk->numel != cu_numel) {
        return ffi_leave(ffi_fail(RT_FFI_E_INVAL, "ERR_SHAPE wgmma_jagged_attn_fwd cu_q/cu_k numel != B+1"));
    }
    if (slse && slse->numel != lse_numel) {
        return ffi_leave(ffi_fail(RT_FFI_E_INVAL, "ERR_SHAPE wgmma_jagged_attn_fwd lse numel != H*total_q"));
    }

    rc = ffi_wgmma_check_disjoint(slots, handles, A_COUNT, write_mask, "wgmma_jagged_attn_fwd");
    if (rc != RT_FFI_OK) return ffi_leave(rc);

    if (desc->B == 0 || desc->total_q == 0 || desc->max_q == 0) {
        return ffi_leave(RT_FFI_OK);
    }

    RtSm90Dtype in_dt = (sq->dtype == DT_U8) ? RT_SM90_DT_E4M3 : RT_SM90_DT_BF16;
    RtSm90Dtype out_dt = (sout->dtype == DT_U8) ? RT_SM90_DT_E4M3 : RT_SM90_DT_BF16;

    if (!st->is_cuda) {
        rc = ffi_wgmma_jagged_attn_cpu(
            sq, sk, sv, scuq, scuk, sout, slse, in_dt, out_dt,
            desc->B, desc->total_q, desc->total_k, desc->max_q,
            desc->H, desc->H_kv, (int)desc->head_dim,
            desc->eff_scale, desc->out_scale, desc->mode);
        if (rc != RT_FFI_OK) return ffi_leave(rc);
        ffi_wgmma_invalidate_writes(st, slots, handles, A_COUNT, write_mask);
        return ffi_leave(RT_FFI_OK);
    }

    FfiWgmmaEntry *e = NULL;
    rc = ffi_wgmma_ensure_cu(st, g_ffi_active_slot->session_id, capturing, &e);
    if (rc != RT_FFI_OK) return ffi_leave(rc);

    /* For external 0-element K/V tensors (total_k == 0, dev_ptr == 0), substitute q's valid aligned
     * pointer; total_k == 0 skips TMA and clamps every key range to 0 so k/v are never dereferenced. */
    CUdeviceptr q_ptr = sq->dev_ptr;
    CUdeviceptr k_ptr = (desc->total_k == 0 && sk->dev_ptr == 0) ? q_ptr : sk->dev_ptr;
    CUdeviceptr v_ptr = (desc->total_k == 0 && sv->dev_ptr == 0) ? q_ptr : sv->dev_ptr;
    CUresult cr = rt_cuda_sm90a_jagged_attn_fwd(
        st, &e->cu, in_dt, out_dt, (int)desc->head_dim,
        q_ptr, k_ptr, v_ptr, scuq->dev_ptr, scuk->dev_ptr,
        sout->dev_ptr, slse ? slse->dev_ptr : 0,
        desc->B, desc->total_q, desc->total_k, desc->max_q, desc->H, desc->H_kv,
        desc->eff_scale, desc->out_scale, (RtSm90AttnMode)desc->mode);
    if (cr != CUDA_SUCCESS) {
        return ffi_leave(ffi_fail(st->poisoned ? RT_FFI_E_POISONED : RT_FFI_E_CUDA,
                                  "ERR_CUDA wgmma_jagged_attn_fwd launch failed (%d)", (int)cr));
    }
    ffi_wgmma_invalidate_writes(st, slots, handles, A_COUNT, write_mask);
    return ffi_leave(RT_FFI_OK);
}

RT_FFI_API int32_t alien_ml_ffi_wgmma_grouped_gemm(RtFfiState *handle,
                                                   const RtFfiWgmmaGroupedGemmDesc *desc) {
    if (desc == NULL) {
        return ffi_fail(RT_FFI_E_INVAL, "ERR_INVALID_ARG wgmma_grouped_gemm NULL desc");
    }
    if (desc->reserved != 0u) {
        return ffi_fail(RT_FFI_E_INVAL, "ERR_INVALID_ARG wgmma_grouped_gemm non-zero reserved field");
    }
    if (desc->epilogue > RT_FFI_WGMMA_EP_GELU) {
        return ffi_fail(RT_FFI_E_INVAL, "ERR_INVALID_ARG wgmma_grouped_gemm invalid epilogue %u", desc->epilogue);
    }
    if (desc->G < 0 || desc->total_M < 0 || desc->K < 0 || desc->N < 0) {
        return ffi_fail(RT_FFI_E_INVAL,
                        "ERR_INVALID_ARG wgmma_grouped_gemm negative shape G=%" PRId64 " M=%" PRId64 " K=%" PRId64 " N=%" PRId64,
                        desc->G, desc->total_M, desc->K, desc->N);
    }
    if (!isfinite(desc->ab_scale) || !isfinite(desc->out_inv_scale)) {
        return ffi_fail(RT_FFI_E_INVAL, "ERR_INVALID_ARG wgmma_grouped_gemm scales must be finite");
    }
    if (desc->G == INT64_MAX) {
        return ffi_fail(RT_FFI_E_INVAL, "ERR_SHAPE wgmma_grouped_gemm G+1 overflow");
    }
    if ((desc->total_M > 0 && desc->K > 0 && desc->total_M > INT64_MAX / desc->K) ||
        (desc->G > 0 && desc->N > 0 && desc->G > INT64_MAX / desc->N) ||
        (desc->total_M > 0 && desc->N > 0 && desc->total_M > INT64_MAX / desc->N)) {
        return ffi_fail(RT_FFI_E_INVAL, "ERR_SHAPE wgmma_grouped_gemm tensor numel overflow");
    }
    int64_t gn = desc->G * desc->N;
    if (gn > 0 && desc->K > 0 && gn > INT64_MAX / desc->K) {
        return ffi_fail(RT_FFI_E_INVAL, "ERR_SHAPE wgmma_grouped_gemm G*N*K overflow");
    }

    int64_t x_numel = desc->total_M * desc->K;
    int64_t w_numel = gn * desc->K;
    int64_t off_numel = desc->G + 1;
    int64_t out_numel = desc->total_M * desc->N;

    RtState *st = NULL;
    int32_t rc = ffi_enter(handle, false, &st);
    if (rc != RT_FFI_OK) return rc;
    rc = ffi_check_poison(st);
    if (rc != RT_FFI_OK) return ffi_leave(rc);

    bool capturing = false;
    if (st->is_cuda) {
        int cap_st = rt_cuda_capture_state(st);
        if (cap_st < 0) {
            st->poisoned = true;
            return ffi_leave(ffi_fail(RT_FFI_E_POISONED,
                                      "ERR_SESSION_POISONED CUDA stream query failed before wgmma_grouped_gemm"));
        }
        capturing = (cap_st > 0);
        if (!capturing && !ffi_join_async_if_pending(st)) {
            return ffi_leave(ffi_fail(RT_FFI_E_POISONED,
                                      "ERR_SESSION_POISONED async plan join failed before wgmma_grouped_gemm"));
        }
    }

    enum { G_X = 0, G_W, G_OFF, G_BIAS, G_ALPHA, G_OUT, G_COUNT };
    const uint64_t handles[G_COUNT] = {
        desc->x_h, desc->w_h, desc->offsets_h, desc->bias_h, desc->alpha_h, desc->out_h
    };
    static const char *const names[G_COUNT] = {
        "x", "w", "offsets", "bias", "alpha", "out"
    };
    const uint32_t write_mask = (1u << G_OUT);

    RtSlot *slots[G_COUNT] = {0};
    for (unsigned i = 0; i < G_COUNT; ++i) {
        bool req = (i != G_BIAS && i != G_ALPHA);
        rc = ffi_wgmma_lookup_slot(st, handles[i], req, names[i], &slots[i]);
        if (rc != RT_FFI_OK) return ffi_leave(rc);
    }

    RtSlot *sx = slots[G_X];
    RtSlot *sw = slots[G_W];
    RtSlot *soff = slots[G_OFF];
    RtSlot *sbias = slots[G_BIAS];
    RtSlot *salpha = slots[G_ALPHA];
    RtSlot *sout = slots[G_OUT];

    if (sx->dtype != DT_BF16 && sx->dtype != DT_U8) {
        return ffi_leave(ffi_fail(RT_FFI_E_DTYPE, "ERR_DTYPE wgmma_grouped_gemm x must be bf16 or u8 (e4m3)"));
    }
    if (sw->dtype != sx->dtype) {
        return ffi_leave(ffi_fail(RT_FFI_E_DTYPE, "ERR_DTYPE wgmma_grouped_gemm w dtype must match x"));
    }
    if (soff->dtype != DT_I32) {
        return ffi_leave(ffi_fail(RT_FFI_E_DTYPE, "ERR_DTYPE wgmma_grouped_gemm offsets must be i32"));
    }
    if (sx->dtype == DT_BF16) {
        if (sout->dtype != DT_BF16 && sout->dtype != DT_F32) {
            return ffi_leave(ffi_fail(RT_FFI_E_DTYPE,
                                      "ERR_DTYPE wgmma_grouped_gemm bf16 input requires bf16 or f32 out"));
        }
    } else {
        if (sout->dtype != DT_BF16 && sout->dtype != DT_F32 && sout->dtype != DT_U8) {
            return ffi_leave(ffi_fail(RT_FFI_E_DTYPE,
                                      "ERR_DTYPE wgmma_grouped_gemm e4m3 input requires bf16, f32, or u8 (e4m3) out"));
        }
    }
    bool bias_is_f32 = false;
    if (sbias) {
        if (sbias->dtype != DT_BF16 && sbias->dtype != DT_F32) {
            return ffi_leave(ffi_fail(RT_FFI_E_DTYPE, "ERR_DTYPE wgmma_grouped_gemm bias must be bf16 or f32"));
        }
        bias_is_f32 = (sbias->dtype == DT_F32);
    }
    if (salpha && salpha->dtype != DT_F32) {
        return ffi_leave(ffi_fail(RT_FFI_E_DTYPE, "ERR_DTYPE wgmma_grouped_gemm alpha must be f32"));
    }

    if (sx->numel != x_numel) {
        return ffi_leave(ffi_fail(RT_FFI_E_INVAL, "ERR_SHAPE wgmma_grouped_gemm x numel != total_M*K"));
    }
    if (sw->numel != w_numel) {
        return ffi_leave(ffi_fail(RT_FFI_E_INVAL, "ERR_SHAPE wgmma_grouped_gemm w numel != G*N*K"));
    }
    if (soff->numel != off_numel) {
        return ffi_leave(ffi_fail(RT_FFI_E_INVAL, "ERR_SHAPE wgmma_grouped_gemm offsets numel != G+1"));
    }
    if (sbias && sbias->numel != gn) {
        return ffi_leave(ffi_fail(RT_FFI_E_INVAL, "ERR_SHAPE wgmma_grouped_gemm bias numel != G*N"));
    }
    if (salpha && salpha->numel != desc->G) {
        return ffi_leave(ffi_fail(RT_FFI_E_INVAL, "ERR_SHAPE wgmma_grouped_gemm alpha numel != G"));
    }
    if (sout->numel != out_numel) {
        return ffi_leave(ffi_fail(RT_FFI_E_INVAL, "ERR_SHAPE wgmma_grouped_gemm out numel != total_M*N"));
    }

    rc = ffi_wgmma_check_disjoint(slots, handles, G_COUNT, write_mask, "wgmma_grouped_gemm");
    if (rc != RT_FFI_OK) return ffi_leave(rc);

    if (desc->G == 0 || desc->total_M == 0 || desc->N == 0) {
        return ffi_leave(RT_FFI_OK);
    }

    RtSm90Dtype in_dt = (sx->dtype == DT_U8) ? RT_SM90_DT_E4M3 : RT_SM90_DT_BF16;
    RtSm90Dtype out_dt = (sout->dtype == DT_F32) ? RT_SM90_DT_F32
                         : ((sout->dtype == DT_U8) ? RT_SM90_DT_E4M3 : RT_SM90_DT_BF16);

    if (!st->is_cuda) {
        rc = ffi_wgmma_grouped_gemm_cpu(
            sx, sw, soff, sbias, salpha, sout, in_dt, out_dt, bias_is_f32,
            desc->G, desc->total_M, desc->K, desc->N,
            desc->ab_scale, desc->out_inv_scale, desc->epilogue);
        if (rc != RT_FFI_OK) return ffi_leave(rc);
        ffi_wgmma_invalidate_writes(st, slots, handles, G_COUNT, write_mask);
        return ffi_leave(RT_FFI_OK);
    }

    FfiWgmmaEntry *e = NULL;
    rc = ffi_wgmma_ensure_cu(st, g_ffi_active_slot->session_id, capturing, &e);
    if (rc != RT_FFI_OK) return ffi_leave(rc);

    /* For external 0-element X/W tensors when K == 0, substitute offsets's 4B-aligned dev_ptr;
     * K == 0 skips TMA and bypasses all X/W loads straight into the bias/epilogue store path. */
    CUdeviceptr x_ptr = (desc->K == 0 && sx->dev_ptr == 0) ? soff->dev_ptr : sx->dev_ptr;
    CUdeviceptr w_ptr = (desc->K == 0 && sw->dev_ptr == 0) ? soff->dev_ptr : sw->dev_ptr;
    CUresult cr = rt_cuda_sm90a_grouped_gemm(
        st, &e->cu, in_dt, out_dt, bias_is_f32,
        x_ptr, w_ptr, soff->dev_ptr,
        sbias ? sbias->dev_ptr : 0,
        salpha ? salpha->dev_ptr : 0,
        sout->dev_ptr,
        desc->G, desc->total_M, desc->K, desc->N,
        desc->ab_scale, desc->out_inv_scale, (RtSm90Epilogue)desc->epilogue);
    if (cr != CUDA_SUCCESS) {
        return ffi_leave(ffi_fail(st->poisoned ? RT_FFI_E_POISONED : RT_FFI_E_CUDA,
                                  "ERR_CUDA wgmma_grouped_gemm launch failed (%d)", (int)cr));
    }
    ffi_wgmma_invalidate_writes(st, slots, handles, G_COUNT, write_mask);
    return ffi_leave(RT_FFI_OK);
}

#endif /* ALIEN_ML_RT_FFI_SM90A_WGMMA_H */
