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
extern int64_t w2gf_as_clamp_range(const uint8_t *offs, int64_t olen, int64_t idx, int64_t total, uint8_t *out_se,
                                   int64_t out_len);
extern int64_t w2gf_as_max_range(const uint8_t *offs, int64_t olen, int64_t b_cnt, int64_t total);
extern int64_t w2gf_as_wgmma_attn_desc_check(const uint8_t *desc, int64_t dlen, uint8_t *out, int64_t olen);
extern int64_t w2gf_as_wgmma_attn_slots_check(const uint8_t *slots, int64_t slen, const uint8_t *plan, int64_t plen,
                                              uint8_t *out, int64_t olen);
extern int64_t w2gf_as_wgmma_gemm_desc_check(const uint8_t *desc, int64_t dlen, uint8_t *out, int64_t olen);
extern int64_t w2gf_as_wgmma_gemm_slots_check(const uint8_t *slots, int64_t slen, const uint8_t *plan, int64_t plen,
                                              uint8_t *out, int64_t olen);

typedef struct {
    int64_t causal, hstu, gqa, max_q_grid;
    uint64_t score_bytes;
    int64_t q_stride, kv_stride;
} RtW10AttnCpuPlan;
typedef struct {
    int64_t count, req_mask, write_mask, desc_stage, slot_stage, sub_zero_dim, sub_fb_idx, sub_mask;
} RtW10FfiOpMeta;

#define W10_O(T, f, o) (offsetof(T, f) == (o))
_Static_assert(sizeof(RtW10AttnCpuPlan) == 56u && W10_O(RtW10AttnCpuPlan, causal, 0u) &&
                   W10_O(RtW10AttnCpuPlan, hstu, 8u) && W10_O(RtW10AttnCpuPlan, gqa, 16u) &&
                   W10_O(RtW10AttnCpuPlan, max_q_grid, 24u) && W10_O(RtW10AttnCpuPlan, score_bytes, 32u) &&
                   W10_O(RtW10AttnCpuPlan, q_stride, 40u) && W10_O(RtW10AttnCpuPlan, kv_stride, 48u) &&
                   sizeof(RtW10FfiOpMeta) == 64u && W10_O(RtW10FfiOpMeta, sub_mask, 56u) &&
                   (int)RT_SM90_DT_BF16 == 0 && (int)RT_SM90_DT_E4M3 == 1 && (int)RT_SM90_DT_F32 == 2,
               "RtW10 plans");

extern int64_t w10_wg_sid_partition(uint8_t *, int64_t, int64_t, int64_t, int64_t);
extern int64_t w10_wg_attn_cpu_plan(int64_t, int64_t, int64_t, int64_t, int64_t, int64_t, int64_t, int64_t,
                                    uint8_t *, int64_t);
extern int64_t w10_wg_attn_seq_prep(const uint8_t *, int64_t, const uint8_t *, int64_t, int64_t, int64_t, int64_t,
                                    int64_t, int64_t, uint8_t *, int64_t);
extern int64_t w10_wg_attn_seq_cpu(const uint8_t *, int64_t, const uint8_t *, int64_t, const uint8_t *, int64_t,
                                   const uint8_t *, int64_t, uint8_t *, int64_t, uint8_t *, int64_t,
                                   uint8_t *, int64_t, uint8_t *, int64_t);
extern int64_t w10_wg_grouped_gemm_cpu(const uint8_t *, int64_t, int64_t, const uint8_t *, int64_t,
                                       const uint8_t *, int64_t, const uint8_t *, int64_t, const uint8_t *, int64_t,
                                       const uint8_t *, int64_t, uint8_t *, int64_t);
extern int64_t w10_wg_ffi_capture_action(int64_t, int64_t, int64_t, int64_t);
extern int64_t w10_wg_ffi_err_class(int64_t, int64_t);
extern int64_t w10_wg_ffi_sub_ptr(int64_t, int64_t, int64_t);
extern int64_t w10_wg_ffi_op_spec(int64_t, const uint8_t *, int64_t, uint8_t *, int64_t, uint8_t *, int64_t);

_Static_assert(RT_FFI_WGMMA_ATTN_SOFTMAX_FULL == 0 && (int)RT_SM90_ATTN_SOFTMAX_FULL == 0 &&
                   RT_FFI_WGMMA_ATTN_SOFTMAX_CAUSAL == 1 && (int)RT_SM90_ATTN_SOFTMAX_CAUSAL == 1 &&
                   RT_FFI_WGMMA_ATTN_HSTU_FULL == 2 && (int)RT_SM90_ATTN_HSTU_FULL == 2 &&
                   RT_FFI_WGMMA_ATTN_HSTU_CAUSAL == 3 && (int)RT_SM90_ATTN_HSTU_CAUSAL == 3 &&
                   RT_FFI_WGMMA_EP_NONE == 0 && (int)RT_SM90_EP_NONE == 0 &&
                   RT_FFI_WGMMA_EP_RELU == 1 && (int)RT_SM90_EP_RELU == 1 &&
                   RT_FFI_WGMMA_EP_SILU == 2 && (int)RT_SM90_EP_SILU == 2 &&
                   RT_FFI_WGMMA_EP_GELU == 3 && (int)RT_SM90_EP_GELU == 3 &&
                   (int)CUDA_SUCCESS == 0 && (int)RT_SM90_CUDA_EINVAL == 1 && (int)RT_SM90_CUDA_INELIGIBLE == -1,
               "Wgmma enums");
_Static_assert(sizeof(RtFfiWgmmaJaggedAttnDesc) == 128 && W10_O(RtFfiWgmmaJaggedAttnDesc, q_h, 0) &&
                   W10_O(RtFfiWgmmaJaggedAttnDesc, lse_h, 48) && W10_O(RtFfiWgmmaJaggedAttnDesc, B, 56) &&
                   W10_O(RtFfiWgmmaJaggedAttnDesc, total_k, 72) && W10_O(RtFfiWgmmaJaggedAttnDesc, H_kv, 96) &&
                   W10_O(RtFfiWgmmaJaggedAttnDesc, head_dim, 104) && W10_O(RtFfiWgmmaJaggedAttnDesc, mode, 108) &&
                   W10_O(RtFfiWgmmaJaggedAttnDesc, eff_scale, 112) && W10_O(RtFfiWgmmaJaggedAttnDesc, out_scale, 116) &&
                   W10_O(RtFfiWgmmaJaggedAttnDesc, reserved0, 120) && W10_O(RtFfiWgmmaJaggedAttnDesc, reserved1, 124),
               "AttnDesc");
_Static_assert(sizeof(RtFfiWgmmaGroupedGemmDesc) == 96 && W10_O(RtFfiWgmmaGroupedGemmDesc, x_h, 0) &&
                   W10_O(RtFfiWgmmaGroupedGemmDesc, out_h, 40) && W10_O(RtFfiWgmmaGroupedGemmDesc, G, 48) &&
                   W10_O(RtFfiWgmmaGroupedGemmDesc, K, 64) && W10_O(RtFfiWgmmaGroupedGemmDesc, N, 72) &&
                   W10_O(RtFfiWgmmaGroupedGemmDesc, ab_scale, 80) &&
                   W10_O(RtFfiWgmmaGroupedGemmDesc, out_inv_scale, 84) &&
                   W10_O(RtFfiWgmmaGroupedGemmDesc, epilogue, 88) && W10_O(RtFfiWgmmaGroupedGemmDesc, reserved, 92),
               "GemmDesc");
#undef W10_O

/* Session-scoped CUDA PTX module registry (guarded by g_ffi_mu) */

typedef struct {
    uint64_t sid;
    RtSm90WgmmaState cu;
} FfiWgmmaEntry;
_Static_assert(offsetof(FfiWgmmaEntry, sid) == 0u && sizeof(((FfiWgmmaEntry *)0)->sid) == 8u, "FfiWgmmaEntry.sid");

static FfiSidTable g_ffi_wgmma = {NULL, 0, 0};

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
static void ffi_wgmma_fork_reset(void) { g_ffi_wgmma = (FfiSidTable){NULL, 0, 0}; }

/* Ensures CUDA PTX modules are loaded for session sid; never loads during capture, and once
 * initialized never unloads/reloads so captured CUDA Graphs remain valid until session destroy. */
static int32_t ffi_wgmma_ensure_cu(RtState *st, uint64_t sid, bool capturing, FfiWgmmaEntry **out_entry) {
    FfiWgmmaEntry *e = (FfiWgmmaEntry *)ffi_sid_table_find(&g_ffi_wgmma, sizeof(FfiWgmmaEntry), sid);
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
    e = (FfiWgmmaEntry *)ffi_sid_table_get_or_alloc(&g_ffi_wgmma, sizeof(FfiWgmmaEntry), sid);
    if (e == NULL) return ffi_fail(RT_FFI_E_OOM, "ERR_OOM wgmma failed to allocate session entry");
    char errbuf[256] = {0};
    if (!rt_cuda_sm90a_wgmma_init(st, &e->cu, errbuf, sizeof(errbuf))) {
        return ffi_fail(RT_FFI_E_CUDA, "ERR_CUDA %s", errbuf[0] ? errbuf : "sm90a_wgmma PTX init failed");
    }
    *out_entry = e;
    return RT_FFI_OK;
}

/* Double-precision CPU Reference Wrappers (complete FP64 kernels in w10_wg_* leaves) */

#define WG_SL_R(s) ((s) ? (const uint8_t *)(s)->host_ptr : NULL), ((s) ? (int64_t)(s)->nbytes : 0)
#define WG_SL_W(s) ((s) ? (uint8_t *)(s)->host_ptr : NULL), ((s) ? (int64_t)(s)->nbytes : 0)

static int32_t ffi_wgmma_jagged_attn_cpu(RtSlot *const *slots, RtSm90Dtype in_dt, RtSm90Dtype out_dt,
                                         const RtFfiWgmmaJaggedAttnDesc *desc) {
    if (desc->B == 0 || desc->total_q == 0 || desc->max_q == 0) return RT_FFI_OK;
    int64_t max_lk = slots[4] && slots[4]->host_ptr
                         ? w2gf_as_max_range((const uint8_t *)slots[4]->host_ptr, (int64_t)slots[4]->nbytes, desc->B,
                                             desc->total_k)
                         : -1;
    RtW10AttnCpuPlan cp = {0};
    int64_t prc = w10_wg_attn_cpu_plan(desc->B, desc->total_q, desc->max_q, desc->H, desc->H_kv,
                                       (int64_t)desc->head_dim, (int64_t)desc->mode, max_lk, (uint8_t *)&cp,
                                       (int64_t)sizeof(cp));
    if (prc == 1) return RT_FFI_OK;
    if (prc == -2) return ffi_fail(RT_FFI_E_OOM, "ERR_OOM wgmma_jagged_attn CPU score buffer overflow");
    if (prc < 0) return ffi_fail(RT_FFI_E_INVAL, "ERR_INVALID_ARG wgmma_jagged_attn invalid cu_k offset span");

    uint8_t *scores = NULL;
    if (cp.score_bytes > 0) {
        if (cp.score_bytes > SIZE_MAX)
            return ffi_fail(RT_FFI_E_OOM, "ERR_OOM wgmma_jagged_attn CPU score buffer overflow");
        scores = (uint8_t *)malloc((size_t)cp.score_bytes);
        if (!scores) return ffi_fail(RT_FFI_E_OOM, "ERR_OOM wgmma_jagged_attn CPU score buffer allocation failed");
    }
    double acc[256];
    int64_t dt_flags = (int64_t)in_dt | ((int64_t)out_dt << 8);
    for (int64_t b = 0; b < desc->B; ++b) {
        int64_t qse[2] = {0, 0}, kse[2] = {0, 0};
        uint8_t cfg[128];
        int64_t src = (slots[3] && slots[3]->host_ptr && slots[4] && slots[4]->host_ptr &&
                       w2gf_as_clamp_range(WG_SL_R(slots[3]), b, desc->total_q, (uint8_t *)qse, 16) == 0 &&
                       w2gf_as_clamp_range(WG_SL_R(slots[4]), b, desc->total_k, (uint8_t *)kse, 16) == 0)
                          ? w10_wg_attn_seq_prep((const uint8_t *)desc, (int64_t)sizeof(*desc), (const uint8_t *)&cp,
                                                 (int64_t)sizeof(cp), qse[0], qse[1], kse[0], kse[1], dt_flags, cfg,
                                                 (int64_t)sizeof(cfg))
                          : -1;
        if (src < 0) {
            free(scores);
            return ffi_fail(RT_FFI_E_INVAL, "ERR_INVALID_ARG wgmma_jagged_attn invalid cu_q/cu_k offset span");
        }
        if (src == 0) continue;
        if (w10_wg_attn_seq_cpu(cfg, (int64_t)sizeof(cfg), WG_SL_R(slots[0]), WG_SL_R(slots[1]), WG_SL_R(slots[2]),
                                WG_SL_W(slots[5]), WG_SL_W(slots[6]), scores, (int64_t)cp.score_bytes, (uint8_t *)acc,
                                (int64_t)sizeof(acc)) != 0) {
            free(scores);
            return ffi_fail(RT_FFI_E_INVAL, "ERR_INVALID_ARG wgmma_jagged_attn CPU row bounds error");
        }
    }
    free(scores);
    return RT_FFI_OK;
}

static int32_t ffi_wgmma_grouped_gemm_cpu(RtSlot *const *slots, RtSm90Dtype in_dt, RtSm90Dtype out_dt,
                                          bool bias_is_f32, const RtFfiWgmmaGroupedGemmDesc *desc) {
    int64_t dt_flags = (int64_t)in_dt | ((int64_t)out_dt << 8) | (bias_is_f32 ? (1LL << 16) : 0LL);
    int64_t krc = w10_wg_grouped_gemm_cpu(
        (const uint8_t *)desc, (int64_t)sizeof(*desc), dt_flags, WG_SL_R(slots[0]), WG_SL_R(slots[1]),
        WG_SL_R(slots[2]), WG_SL_R(slots[3]), WG_SL_R(slots[4]), WG_SL_W(slots[5]));
    if (krc == -1) return ffi_fail(RT_FFI_E_INVAL, "ERR_INVALID_ARG wgmma_grouped_gemm invalid offsets span");
    if (krc != 0) return ffi_fail(RT_FFI_E_INVAL, "ERR_INVALID_ARG wgmma_grouped_gemm CPU row bounds error");
    return RT_FFI_OK;
}
#undef WG_SL_R
#undef WG_SL_W

/* Shared FFI Entry Helpers & Public C ABI Entry Points */

static int32_t ffi_wgmma_enter_session(RtFfiState *handle, bool forbid_cap, const char *op,
                                       RtState **out_st, bool *out_capturing) {
    RtState *st = NULL;
    int32_t rc = ffi_enter(handle, false, &st);
    if (rc != RT_FFI_OK) return rc;
    if ((rc = ffi_check_poison(st)) != RT_FFI_OK) return ffi_leave(rc);
    int cap_st = st->is_cuda ? rt_cuda_capture_state(st) : 0;
    int64_t async_ok = (st->is_cuda && cap_st == 0) ? (ffi_join_async_if_pending(st) ? 1 : 0) : 1;
    int64_t act = w10_wg_ffi_capture_action(st->is_cuda ? 1 : 0, (int64_t)cap_st, forbid_cap ? 1 : 0, async_ok);
    if (act == -1) {
        st->poisoned = true;
        return ffi_leave(ffi_fail(RT_FFI_E_POISONED, "ERR_SESSION_POISONED CUDA stream query failed %s %s",
                                  forbid_cap ? "in" : "before", op));
    }
    if (act == -2) {
        return ffi_leave(ffi_fail(RT_FFI_E_UNSUPPORTED,
                                  "ERR_CAPTURE alien_ml_ffi_%s must be called before CUDA Graph capture", op));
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

typedef struct {
    RtState *st;
    FfiWgmmaEntry *cu_e;
    RtW10FfiOpMeta meta;
    W2gFfiOut sinfo;
    uint64_t handles[7];
    RtSlot *slots[7];
    CUdeviceptr dp[7];
    bool is_empty;
} FfiWgmmaPrep;

/* Unified pre-dispatch pipeline for WGMMA jagged attention (op=0) and grouped GEMM (op=1). */
static int32_t ffi_wgmma_prepare_op(RtFfiState *handle, int64_t op, const void *desc, size_t dsz,
                                    const char *op_name, const char *const *names, FfiWgmmaPrep *out) {
    memset(out, 0, sizeof(*out));
    if (desc == NULL) return ffi_fail(RT_FFI_E_INVAL, "ERR_INVALID_ARG %s NULL desc", op_name);
    if (w10_wg_ffi_op_spec(op, (const uint8_t *)desc, (int64_t)dsz, (uint8_t *)out->handles,
                           (int64_t)sizeof(out->handles), (uint8_t *)&out->meta, (int64_t)sizeof(out->meta)) != 0)
        return ffi_fail(RT_FFI_E_INVAL, "ERR_INVALID_ARG %s invalid descriptor", op_name);

    W2gFfiOut plan = {0};
    int64_t drc = (op == 0) ? w2gf_as_wgmma_attn_desc_check((const uint8_t *)desc, (int64_t)dsz, (uint8_t *)&plan,
                                                            (int64_t)sizeof(plan))
                            : w2gf_as_wgmma_gemm_desc_check((const uint8_t *)desc, (int64_t)dsz, (uint8_t *)&plan,
                                                            (int64_t)sizeof(plan));
    if (drc != 0) return ffi_wgmma_fail_class(out->meta.desc_stage, drc, op_name, "invalid descriptor");

    bool capturing = false;
    int32_t rc = ffi_wgmma_enter_session(handle, false, op_name, &out->st, &capturing);
    if (rc != RT_FFI_OK) return rc;

    W2gFfiSlot ws[7];
    memset(ws, 0, sizeof(ws));
    for (unsigned i = 0; i < (unsigned)out->meta.count; ++i) {
        bool req = (((uint64_t)out->meta.req_mask >> i) & 1u) != 0u;
        rc = ffi_common_lookup_slot(out->st, out->handles[i], req, "wgmma", names[i], &out->slots[i]);
        if (rc != RT_FFI_OK) return ffi_leave(rc);
        w2gf_pack_slot(&ws[i], out->handles[i], out->slots[i]);
    }
    int64_t sl_bytes = (int64_t)((size_t)out->meta.count * sizeof(W2gFfiSlot));
    int64_t src = (op == 0) ? w2gf_as_wgmma_attn_slots_check((const uint8_t *)ws, sl_bytes, (const uint8_t *)&plan,
                                                             (int64_t)sizeof(plan), (uint8_t *)&out->sinfo,
                                                             (int64_t)sizeof(out->sinfo))
                            : w2gf_as_wgmma_gemm_slots_check((const uint8_t *)ws, sl_bytes, (const uint8_t *)&plan,
                                                             (int64_t)sizeof(plan), (uint8_t *)&out->sinfo,
                                                             (int64_t)sizeof(out->sinfo));
    if (src != 0) return ffi_leave(ffi_wgmma_fail_class(out->meta.slot_stage, src, op_name, "shape or overlap error"));
    if (plan.v5 != 0) {
        out->is_empty = true;
        return ffi_leave(RT_FFI_OK);
    }
    if (out->st->is_cuda) {
        rc = ffi_wgmma_ensure_cu(out->st, g_ffi_active_slot->session_id, capturing, &out->cu_e);
        if (rc != RT_FFI_OK) return ffi_leave(rc);
        /* For external 0-element K/V (total_k==0) or X/W (K==0), substitute a valid aligned fallback dev_ptr. */
        CUdeviceptr fb = out->slots[out->meta.sub_fb_idx]->dev_ptr;
        for (unsigned i = 0; i < (unsigned)out->meta.count; ++i) {
            CUdeviceptr p = out->slots[i] ? out->slots[i]->dev_ptr : 0;
            if ((((uint64_t)out->meta.sub_mask >> i) & 1u) != 0u)
                p = (CUdeviceptr)w10_wg_ffi_sub_ptr(out->meta.sub_zero_dim, (int64_t)p, (int64_t)fb);
            out->dp[i] = p;
        }
    }
    return RT_FFI_OK;
}

static int32_t ffi_wgmma_complete(const FfiWgmmaPrep *p, int32_t rc, CUresult cr, const char *op) {
    if (cr != CUDA_SUCCESS) {
        return ffi_leave(ffi_fail(p->st->poisoned ? RT_FFI_E_POISONED : RT_FFI_E_CUDA,
                                  "ERR_CUDA %s launch failed (%d)", op, (int)cr));
    }
    if (rc == RT_FFI_OK) {
        ffi_swish_ln_invalidate_writes(p->st, p->slots, p->handles, (unsigned)p->meta.count,
                                       (uint32_t)p->meta.write_mask);
    }
    return ffi_leave(rc);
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
    static const char *const names[7] = {"q", "k", "v", "cu_q", "cu_k", "out", "lse"};
    FfiWgmmaPrep p;
    int32_t rc = ffi_wgmma_prepare_op(handle, 0, desc, sizeof(*desc), "wgmma_jagged_attn_fwd", names, &p);
    if (rc != RT_FFI_OK || p.is_empty) return rc;
    RtSm90Dtype in_dt = (RtSm90Dtype)p.sinfo.v0, out_dt = (RtSm90Dtype)p.sinfo.v1;
    if (!p.st->is_cuda) {
        rc = ffi_wgmma_jagged_attn_cpu(p.slots, in_dt, out_dt, desc);
        return ffi_wgmma_complete(&p, rc, CUDA_SUCCESS, "wgmma_jagged_attn_fwd");
    }
    CUresult cr = rt_cuda_sm90a_jagged_attn_fwd(
        p.st, &p.cu_e->cu, in_dt, out_dt, (int)desc->head_dim, p.dp[0], p.dp[1], p.dp[2], p.dp[3], p.dp[4], p.dp[5],
        p.dp[6], desc->B, desc->total_q, desc->total_k, desc->max_q, desc->H, desc->H_kv, desc->eff_scale,
        desc->out_scale, (RtSm90AttnMode)desc->mode);
    return ffi_wgmma_complete(&p, RT_FFI_OK, cr, "wgmma_jagged_attn_fwd");
}

RT_FFI_API int32_t alien_ml_ffi_wgmma_grouped_gemm(RtFfiState *handle,
                                                   const RtFfiWgmmaGroupedGemmDesc *desc) {
    static const char *const names[6] = {"x", "w", "offsets", "bias", "alpha", "out"};
    FfiWgmmaPrep p;
    int32_t rc = ffi_wgmma_prepare_op(handle, 1, desc, sizeof(*desc), "wgmma_grouped_gemm", names, &p);
    if (rc != RT_FFI_OK || p.is_empty) return rc;
    RtSm90Dtype in_dt = (RtSm90Dtype)p.sinfo.v0, out_dt = (RtSm90Dtype)p.sinfo.v1;
    bool bias_is_f32 = (p.sinfo.v2 != 0);
    if (!p.st->is_cuda) {
        rc = ffi_wgmma_grouped_gemm_cpu(p.slots, in_dt, out_dt, bias_is_f32, desc);
        return ffi_wgmma_complete(&p, rc, CUDA_SUCCESS, "wgmma_grouped_gemm");
    }
    CUresult cr = rt_cuda_sm90a_grouped_gemm(
        p.st, &p.cu_e->cu, in_dt, out_dt, bias_is_f32, p.dp[0], p.dp[1], p.dp[2], p.dp[3], p.dp[4], p.dp[5],
        desc->G, desc->total_M, desc->K, desc->N, desc->ab_scale, desc->out_inv_scale,
        (RtSm90Epilogue)desc->epilogue);
    return ffi_wgmma_complete(&p, RT_FFI_OK, cr, "wgmma_grouped_gemm");
}

#endif /* ALIEN_ML_RT_FFI_SM90A_WGMMA_H */
