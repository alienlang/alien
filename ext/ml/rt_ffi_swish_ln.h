#ifndef ALIEN_ML_RT_FFI_SWISH_LN_H
#define ALIEN_ML_RT_FFI_SWISH_LN_H

/* In-process C ABI bindings for fused SwishLN / RMSNorm + Dynamic-Amax FP8 Quantization
 * (ext/ml/rt_cuda_swish_ln.h) with an exact CPU reference implementation and strict
 * CUDA-Graph capture safety:
 *   - alien_ml_ffi_swish_ln_prepare
 *   - alien_ml_ffi_swish_ln_fwd
 *   - alien_ml_ffi_swish_ln_bwd
 *
 * Included by ext/ml/alien_ml_rt_lib.c after ffi_enter/ffi_leave/ffi_fail/ffi_check_poison/
 * ffi_join_async_if_pending and before ALIEN_ML_RT_FFI_SELFTEST.
 */

#ifndef ALIEN_ML_HAVE_W2G_LEAVES
#error "rt_ffi_swish_ln.h requires -DALIEN_ML_HAVE_W2G_LEAVES and rt_w2g_ffi_leaves.o"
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
#include "rt_cuda_swish_ln.h"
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
extern int64_t w2gf_as_e4m3_to_f32_bits(int64_t b);
extern int64_t w2gf_as_f32_bits_to_e4m3(int64_t u);
extern int64_t w2gf_as_f32_bits_to_e5m2(int64_t u);
extern int64_t w2gf_as_f32_amax_u32(const uint8_t *buf, int64_t len, int64_t n);
extern int64_t w2gf_as_quant_f32_to_fp8(const uint8_t *src, int64_t slen, uint8_t *dst, int64_t dlen, int64_t n, int64_t is_e5m2);
extern int64_t w2gf_as_validate_backing(const uint8_t *slot, int64_t slen);
extern int64_t w2gf_as_check_disjoint(const uint8_t *slots, int64_t slen, int64_t cnt, int64_t wmask, uint8_t *outp, int64_t olen);
extern int64_t w2gf_as_sid_find(const uint8_t *tbl, int64_t tlen, int64_t cnt, int64_t stride, int64_t sid);
extern int64_t w2gf_as_swish_fwd_desc_check(const uint8_t *desc, int64_t dlen, uint8_t *out, int64_t olen);
extern int64_t w2gf_as_swish_fwd_slots_check(const uint8_t *slots, int64_t slen, const uint8_t *desc, int64_t dlen, uint8_t *out, int64_t olen);
extern int64_t w2gf_as_swish_bwd_desc_check(const uint8_t *desc, int64_t dlen, uint8_t *out, int64_t olen);
extern int64_t w2gf_as_swish_bwd_slots_check(const uint8_t *slots, int64_t slen, const uint8_t *desc, int64_t dlen, uint8_t *out, int64_t olen);

_Static_assert(RT_FFI_SWISHLN_SILU_LN == (uint32_t)RT_SWISHLN_SILU_LN &&
                   RT_FFI_SWISHLN_GATED_LN == (uint32_t)RT_SWISHLN_GATED_LN &&
                   RT_FFI_SWISHLN_SILU_RMS == (uint32_t)RT_SWISHLN_SILU_RMS &&
                   RT_FFI_SWISHLN_GATED_RMS == (uint32_t)RT_SWISHLN_GATED_RMS,
               "RtFfiSwishLn mode enum mismatch");
_Static_assert(sizeof(RtFfiSwishLnFwdDesc) == 120 &&
                   offsetof(RtFfiSwishLnFwdDesc, M) == 88 &&
                   offsetof(RtFfiSwishLnFwdDesc, D) == 96 &&
                   offsetof(RtFfiSwishLnFwdDesc, eps) == 104 &&
                   offsetof(RtFfiSwishLnFwdDesc, fp8_inv_scale) == 108 &&
                   offsetof(RtFfiSwishLnFwdDesc, mode) == 112 &&
                   offsetof(RtFfiSwishLnFwdDesc, reserved) == 116,
               "RtFfiSwishLnFwdDesc ABI layout mismatch");
_Static_assert(sizeof(RtFfiSwishLnBwdDesc) == 144 &&
                   offsetof(RtFfiSwishLnBwdDesc, M) == 112 &&
                   offsetof(RtFfiSwishLnBwdDesc, D) == 120 &&
                   offsetof(RtFfiSwishLnBwdDesc, fp8_inv_scale) == 128 &&
                   offsetof(RtFfiSwishLnBwdDesc, mode) == 132 &&
                   offsetof(RtFfiSwishLnBwdDesc, tiles) == 136 &&
                   offsetof(RtFfiSwishLnBwdDesc, reserved) == 140,
               "RtFfiSwishLnBwdDesc ABI layout mismatch");

/* -------------------------------------------------------------------------
 * Session-scoped CUDA PTX module & dwdb scratch registry (guarded by g_ffi_mu)
 * ------------------------------------------------------------------------- */

typedef struct {
    uint64_t sid;
    RtSwishLnState cu;
    CUdeviceptr part_dg;
    CUdeviceptr part_db;
    int64_t part_cap_elems;
    bool part_pinned_by_capture;
    CUdeviceptr *retired_scratch;
    size_t retired_len;
    size_t retired_cap;
} FfiSwishLnEntry;

static FfiSidTable g_ffi_swish_ln = { NULL, 0, 0 };

static FfiSwishLnEntry *ffi_swish_ln_find(uint64_t sid) {
    return (FfiSwishLnEntry *)ffi_sid_table_find(&g_ffi_swish_ln, sizeof(FfiSwishLnEntry), sid);
}

static FfiSwishLnEntry *ffi_swish_ln_get_or_alloc(uint64_t sid) {
    return (FfiSwishLnEntry *)ffi_sid_table_get_or_alloc(&g_ffi_swish_ln, sizeof(FfiSwishLnEntry), sid);
}

/* Releases session-owned SwishLN CUDA modules and dwdb scratch (caller holds g_ffi_mu). */
static void ffi_swish_ln_cleanup_session(RtState *st, uint64_t sid, bool cuda_abandoned) {
    if (g_ffi_swish_ln.len == 0) { ffi_sid_table_free_if_empty(&g_ffi_swish_ln); return; }
    FfiSwishLnEntry *ents = (FfiSwishLnEntry *)g_ffi_swish_ln.data;
    size_t keep = 0;
    for (size_t i = 0; i < g_ffi_swish_ln.len; ++i) {
        FfiSwishLnEntry *e = &ents[i];
        if (e->sid != sid) { if (keep != i) ents[keep] = *e; keep++; continue; }
        if (!cuda_abandoned && st != NULL && st->is_cuda && st->cu.loaded) {
            if (st->cu.cuMemFree_v2 != NULL) {
                if (e->part_dg) (void)st->cu.cuMemFree_v2(e->part_dg);
                if (e->part_db) (void)st->cu.cuMemFree_v2(e->part_db);
                for (size_t r = 0; r < e->retired_len; ++r)
                    if (e->retired_scratch[r]) (void)st->cu.cuMemFree_v2(e->retired_scratch[r]);
            }
            if (e->cu.initialized) rt_cuda_swish_ln_free(st, &e->cu);
        }
        free(e->retired_scratch);
    }
    g_ffi_swish_ln.len = keep;
    ffi_sid_table_free_if_empty(&g_ffi_swish_ln);
}

/* Resets registry pointers in a fork() child without touching parent memory or CUDA handles. */
static void ffi_swish_ln_fork_reset(void) {
    g_ffi_swish_ln.data = NULL;
    g_ffi_swish_ln.len = 0;
    g_ffi_swish_ln.cap = 0;
}

/* Ensures CUDA PTX modules are loaded for session sid; never loads during capture. */
static int32_t ffi_swish_ln_ensure_cu(RtState *st, uint64_t sid, bool capturing,
                                      FfiSwishLnEntry **out_entry) {
    FfiSwishLnEntry *e = ffi_swish_ln_find(sid);
    if (e != NULL && e->cu.initialized) {
        *out_entry = e;
        return RT_FFI_OK;
    }
    if (capturing) {
        return ffi_fail(RT_FFI_E_UNSUPPORTED,
                        "ERR_CAPTURE swish_ln PTX modules not loaded; call alien_ml_ffi_swish_ln_prepare before capture");
    }
    int32_t arc = ffi_common_check_cu_launch_apis(st, "swish_ln");
    if (arc != RT_FFI_OK) return arc;
    e = ffi_swish_ln_get_or_alloc(sid);
    if (e == NULL) {
        return ffi_fail(RT_FFI_E_OOM, "ERR_OOM swish_ln failed to allocate session entry");
    }
    char errbuf[256] = {0};
    if (!rt_cuda_swish_ln_init(st, &e->cu, errbuf, sizeof(errbuf))) {
        return ffi_fail(RT_FFI_E_CUDA, "ERR_CUDA %s", errbuf[0] ? errbuf : "swish_ln PTX init failed");
    }
    *out_entry = e;
    return RT_FFI_OK;
}

/* Ensures e->retired_scratch has room for at least add_count additional pointers. */
static bool ffi_swish_ln_reserve_retired(FfiSwishLnEntry *e, size_t add_count) {
    if (add_count > SIZE_MAX - e->retired_len) return false;
    size_t need = e->retired_len + add_count;
    if (need <= e->retired_cap) return true;
    size_t new_cap = e->retired_cap ? e->retired_cap * 2u : 4u;
    while (new_cap < need) {
        if (new_cap > SIZE_MAX / 2u) {
            new_cap = need;
            break;
        }
        new_cap *= 2u;
    }
    if (new_cap > SIZE_MAX / sizeof(*e->retired_scratch)) return false;
    CUdeviceptr *grown = realloc(e->retired_scratch, new_cap * sizeof(*grown));
    if (!grown) return false;
    e->retired_scratch = grown;
    e->retired_cap = new_cap;
    return true;
}

/* Ensures session-owned dwdb partial-reduction scratch holds at least need_elems floats each.
 * During capture, reuses existing scratch if large enough and fails closed otherwise.
 * If the current scratch was previously referenced by a captured CUDA Graph, it is retired
 * (never freed early) until session destroy so earlier captured graphs remain memory-safe. */
static int32_t ffi_swish_ln_ensure_scratch(RtState *st, FfiSwishLnEntry *e,
                                           int64_t need_elems, bool capturing) {
    if (need_elems <= 0) return RT_FFI_OK;
    if (e->part_cap_elems >= need_elems && e->part_dg != 0 && e->part_db != 0) {
        return RT_FFI_OK;
    }
    if (capturing) {
        return ffi_fail(RT_FFI_E_UNSUPPORTED,
                        "ERR_CAPTURE swish_ln dwdb scratch (%" PRId64 " < %" PRId64 " elems) cannot grow during capture; "
                        "call alien_ml_ffi_swish_ln_prepare or pass part_dg_h/part_db_h",
                        e->part_cap_elems, need_elems);
    }
    if (!st->cu.cuMemAlloc_v2 || !st->cu.cuMemFree_v2) {
        return ffi_fail(RT_FFI_E_UNSUPPORTED, "ERR_NO_CUDA swish_ln scratch requires cuMemAlloc_v2/cuMemFree_v2");
    }
    if ((uint64_t)need_elems > SIZE_MAX / sizeof(float)) {
        return ffi_fail(RT_FFI_E_OOM, "ERR_OOM swish_ln dwdb scratch byte size overflow");
    }
    bool retire_old = e->part_pinned_by_capture && (e->part_dg != 0 || e->part_db != 0);
    if (retire_old && !ffi_swish_ln_reserve_retired(e, 2u)) {
        return ffi_fail(RT_FFI_E_OOM, "ERR_OOM swish_ln failed to reserve retired scratch table");
    }
    size_t bytes = (size_t)need_elems * sizeof(float);
    CUdeviceptr new_dg = 0, new_db = 0;
    CUresult cr = st->cu.cuMemAlloc_v2(&new_dg, bytes);
    if (cr != CUDA_SUCCESS) {
        bool is_oom = (cr == RT_CUDA_ERROR_OUT_OF_MEMORY);
        return ffi_fail(is_oom ? RT_FFI_E_OOM : RT_FFI_E_CUDA,
                        "%s swish_ln failed to allocate part_dg scratch (%zu bytes, rc=%d)",
                        is_oom ? "ERR_OOM" : "ERR_CUDA", bytes, (int)cr);
    }
    cr = st->cu.cuMemAlloc_v2(&new_db, bytes);
    if (cr != CUDA_SUCCESS) {
        (void)st->cu.cuMemFree_v2(new_dg);
        bool is_oom = (cr == RT_CUDA_ERROR_OUT_OF_MEMORY);
        return ffi_fail(is_oom ? RT_FFI_E_OOM : RT_FFI_E_CUDA,
                        "%s swish_ln failed to allocate part_db scratch (%zu bytes, rc=%d)",
                        is_oom ? "ERR_OOM" : "ERR_CUDA", bytes, (int)cr);
    }
    if (retire_old) {
        /* Keep old scratch alive until session destroy so captured graphs never UAF on replay. */
        if (e->part_dg) e->retired_scratch[e->retired_len++] = e->part_dg;
        if (e->part_db) e->retired_scratch[e->retired_len++] = e->part_db;
    } else if (e->part_dg != 0 || e->part_db != 0) {
        /* Drain prior launches before freeing unpinned old scratch. */
        CUresult sr = rt_cuda_sync(st);
        if (sr != CUDA_SUCCESS) {
            (void)st->cu.cuMemFree_v2(new_dg);
            (void)st->cu.cuMemFree_v2(new_db);
            st->poisoned = true;
            return ffi_fail(RT_FFI_E_POISONED,
                            "ERR_SESSION_POISONED swish_ln stream sync failed before scratch resize (%d)", (int)sr);
        }
        if (e->part_dg) (void)st->cu.cuMemFree_v2(e->part_dg);
        if (e->part_db) (void)st->cu.cuMemFree_v2(e->part_db);
    }
    e->part_dg = new_dg;
    e->part_db = new_db;
    e->part_cap_elems = need_elems;
    e->part_pinned_by_capture = false;
    return RT_FFI_OK;
}

/* -------------------------------------------------------------------------
 * Bit-exact OFP8 (E4M3FN & E5M2) and scalar math helpers for CPU reference
 * ------------------------------------------------------------------------- */

/* Shared bit-exact OFP8 E4M3FN / E5M2 codecs delegated to freestanding Alien-S (w2gf_as_*). */
static inline float ffi_ofp8_e4m3_to_f32(uint8_t b) {
    uint32_t bits = (uint32_t)w2gf_as_e4m3_to_f32_bits((int64_t)b);
    float out;
    memcpy(&out, &bits, sizeof(out));
    return out;
}

static inline uint8_t ffi_swish_ln_f32_to_e4m3(float src) {
    uint32_t u;
    memcpy(&u, &src, sizeof(u));
    return (uint8_t)w2gf_as_f32_bits_to_e4m3((int64_t)u);
}

static inline uint8_t ffi_swish_ln_f32_to_e5m2(float src) {
    uint32_t u;
    memcpy(&u, &src, sizeof(u));
    return (uint8_t)w2gf_as_f32_bits_to_e5m2((int64_t)u);
}

static inline uint32_t ffi_swish_ln_abs_u32(float v) {
    uint32_t u;
    memcpy(&u, &v, sizeof(u));
    return u & 0x7fffffffu;
}

static inline void ffi_swish_ln_row_scale_from_amax(uint32_t amax_u32, float fp8_max,
                                                    float *out_row_scale, float *out_q_inv) {
    uint32_t clamped = amax_u32 < 0x7f7fffffu ? amax_u32 : 0x7f7fffffu;
    float amax_f;
    memcpy(&amax_f, &clamped, sizeof(amax_f));
    float rsc = amax_f / fp8_max;
    if (rsc < 1e-12f) rsc = 1e-12f;
    *out_row_scale = rsc;
    *out_q_inv = 1.0f / rsc;
}

/* Shared sigmoid helper used by rt_ffi_swish_ln.h, rt_ffi_sm90a_wgmma.h, and rt_ffi_fp8_lt.h. */
static inline double ffi_common_sigmoid_d(double h) {
    if (isnan(h)) return h;
    if (h < -88.0) return 0.0;
    if (h >= 0.0) return 1.0 / (1.0 + exp(-h));
    double e = exp(h);
    return e / (1.0 + e);
}

static inline float ffi_swish_ln_sigmoid(float h) { return (float)ffi_common_sigmoid_d((double)h); }

static inline float ffi_swish_ln_load(const void *ptr, int64_t idx, bool is_f32) {
    if (is_f32) return ((const float *)ptr)[idx];
    return rt_bf16_to_f32(((const uint16_t *)ptr)[idx]);
}

static inline void ffi_swish_ln_store(void *ptr, int64_t idx, float val, bool is_f32) {
    if (is_f32) ((float *)ptr)[idx] = val;
    else ((uint16_t *)ptr)[idx] = rt_f32_to_bf16(val);
}

/* -------------------------------------------------------------------------
 * Slot validation, disjointness, and cache invalidation helpers
 * ------------------------------------------------------------------------- */

static int32_t ffi_common_lookup_slot(RtState *st, uint64_t h, bool required,
                                      const char *pfx, const char *name, RtSlot **out_slot) {
    *out_slot = NULL;
    if (h == 0) {
        if (required) return ffi_fail(RT_FFI_E_INVAL, "ERR_INVALID_ARG %s missing required %s handle", pfx, name);
        return RT_FFI_OK;
    }
    RtSlot *s = rt_lookup_handle(st, h);
    if (s == NULL) return ffi_fail(RT_FFI_E_STALE, "ERR_STALE_HANDLE %s stale %s handle", pfx, name);
    if (s->is_mmap || rt_slot_is_readonly(s) || s->is_kv_pool || s->is_metal)
        return ffi_fail(RT_FFI_E_INVAL, "ERR_INVALID_ARG %s %s rejects mmap, kv_pool, or Metal tensors", pfx, name);
    if (s->is_cuda != st->is_cuda)
        return ffi_fail(RT_FFI_E_INVAL, "ERR_INVALID_ARG %s %s backend mismatch", pfx, name);
    int32_t rc = ffi_common_validate_backing(s, pfx, name);
    if (rc != RT_FFI_OK) return rc;
    *out_slot = s;
    return RT_FFI_OK;
}

static void ffi_swish_ln_invalidate_writes(RtState *st, RtSlot *const *slots, const uint64_t *handles,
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
 * CPU Reference Implementations (bit-exact OFP8 codecs; double-precision
 * statistics and libm exp reference for all 4 modes)
 * ------------------------------------------------------------------------- */

static int32_t ffi_swish_ln_fwd_cpu(const RtSlot *sx, const RtSlot *sres,
                                    const RtSlot *sgam, const RtSlot *sbet,
                                    RtSlot *srout, RtSlot *syout, RtSlot *syfp8,
                                    RtSlot *smean, RtSlot *srstd, RtSlot *srsc, RtSlot *sgamax,
                                    int64_t M, int64_t D, float eps, float fp8_inv_scale,
                                    uint32_t mode, bool is_f32, bool wb_is_f32) {
    if (M == 0 || D == 0) return RT_FFI_OK;
    bool is_gated = (mode & 1u) != 0u;
    bool is_rms = (mode & 2u) != 0u;
    bool is_dyn = (fp8_inv_scale <= 0.0f);
    bool need_y_buf = (is_dyn && syfp8 != NULL);

    float *row_y = NULL;
    if (need_y_buf) {
        if ((uint64_t)D > SIZE_MAX / sizeof(float)) {
            return ffi_fail(RT_FFI_E_OOM, "ERR_OOM swish_ln_fwd CPU row buffer overflow");
        }
        row_y = (float *)malloc((size_t)D * sizeof(float));
        if (!row_y) {
            return ffi_fail(RT_FFI_E_OOM, "ERR_OOM swish_ln_fwd CPU row buffer allocation failed");
        }
    }

    uint32_t batch_amax_u32 = 0u;
    const double inv_d = 1.0 / (double)D;

    for (int64_t r = 0; r < M; ++r) {
        int64_t base = r * D;
        double mu_d = 0.0;
        if (!is_rms) {
            double sum = 0.0;
            for (int64_t c = 0; c < D; ++c) {
                float xv = ffi_swish_ln_load(sx->host_ptr, base + c, is_f32);
                if (sres) xv += ffi_swish_ln_load(sres->host_ptr, base + c, is_f32);
                if (srout) ffi_swish_ln_store(srout->host_ptr, base + c, xv, is_f32);
                sum += (double)xv;
            }
            mu_d = sum * inv_d;
        }
        double var_sum = 0.0;
        for (int64_t c = 0; c < D; ++c) {
            float xv = ffi_swish_ln_load(sx->host_ptr, base + c, is_f32);
            if (sres) xv += ffi_swish_ln_load(sres->host_ptr, base + c, is_f32);
            if (is_rms && srout) ffi_swish_ln_store(srout->host_ptr, base + c, xv, is_f32);
            double diff = (double)xv - mu_d;
            var_sum += diff * diff;
        }
        float mu = (float)mu_d;
        float rstd = (float)(1.0 / sqrt(var_sum * inv_d + (double)eps));
        if (smean) ((float *)smean->host_ptr)[r] = mu;
        if (srstd) ((float *)srstd->host_ptr)[r] = rstd;

        uint32_t row_amax_u32 = 0u;
        for (int64_t c = 0; c < D; ++c) {
            float xv = ffi_swish_ln_load(sx->host_ptr, base + c, is_f32);
            if (sres) xv += ffi_swish_ln_load(sres->host_ptr, base + c, is_f32);
            float xhat = (xv - mu) * rstd;
            float gv = sgam ? ffi_swish_ln_load(sgam->host_ptr, c, wb_is_f32) : 1.0f;
            float bv = sbet ? ffi_swish_ln_load(sbet->host_ptr, c, wb_is_f32) : 0.0f;
            float h = xhat * gv + bv;
            float sig = ffi_swish_ln_sigmoid(h);
            float yv = is_gated ? (xv * sig) : (h * sig);

            uint32_t au = ffi_swish_ln_abs_u32(yv);
            if (au > row_amax_u32) row_amax_u32 = au;
            if (syout) ffi_swish_ln_store(syout->host_ptr, base + c, yv, is_f32);
            if (row_y) row_y[c] = yv;
            if (syfp8 && !is_dyn) {
                ((uint8_t *)syfp8->host_ptr)[base + c] = ffi_swish_ln_f32_to_e4m3(yv * fp8_inv_scale);
            }
        }
        if (row_amax_u32 > batch_amax_u32) batch_amax_u32 = row_amax_u32;
        if (is_dyn && (srsc || syfp8)) {
            float rsc = 0.0f, q_inv = 0.0f;
            ffi_swish_ln_row_scale_from_amax(row_amax_u32, 448.0f, &rsc, &q_inv);
            if (srsc) ((float *)srsc->host_ptr)[r] = rsc;
            if (syfp8) {
                uint8_t *dst = (uint8_t *)syfp8->host_ptr + base;
                for (int64_t c = 0; c < D; ++c) {
                    dst[c] = ffi_swish_ln_f32_to_e4m3(row_y[c] * q_inv);
                }
            }
        }
    }

    if (sgamax) {
        uint32_t cur = 0u;
        memcpy(&cur, sgamax->host_ptr, sizeof(cur));
        if (batch_amax_u32 > cur) {
            memcpy(sgamax->host_ptr, &batch_amax_u32, sizeof(cur));
        }
    }
    free(row_y);
    return RT_FFI_OK;
}

static int32_t ffi_swish_ln_bwd_cpu(const RtSlot *sdy, const RtSlot *sxin,
                                    const RtSlot *sgam, const RtSlot *sbet,
                                    const RtSlot *smean, const RtSlot *srstd,
                                    RtSlot *sdx, RtSlot *sdx_fp8, RtSlot *srsc, RtSlot *sgamax,
                                    RtSlot *sdg, RtSlot *sdb,
                                    int64_t M, int64_t D, float fp8_inv_scale,
                                    uint32_t mode, bool is_f32, bool wb_is_f32, bool out_wb_bf16) {
    if (D == 0) return RT_FFI_OK;
    if (M == 0) {
        if (sdg) memset(sdg->host_ptr, 0, sdg->nbytes);
        if (sdb) memset(sdb->host_ptr, 0, sdb->nbytes);
        return RT_FFI_OK;
    }

    bool is_gated = (mode & 1u) != 0u;
    bool is_rms = (mode & 2u) != 0u;
    bool is_dyn = (fp8_inv_scale <= 0.0f);
    bool need_dx_pass = (sdx != NULL || sdx_fp8 != NULL || srsc != NULL || sgamax != NULL);
    bool need_dx_buf = (is_dyn && sdx_fp8 != NULL);

    float *row_dx = NULL;
    double *acc_dg = NULL;
    double *acc_db = NULL;
    if (need_dx_buf) {
        if ((uint64_t)D > SIZE_MAX / sizeof(float)) {
            return ffi_fail(RT_FFI_E_OOM, "ERR_OOM swish_ln_bwd CPU row buffer overflow");
        }
        row_dx = (float *)malloc((size_t)D * sizeof(float));
        if (!row_dx) return ffi_fail(RT_FFI_E_OOM, "ERR_OOM swish_ln_bwd CPU row buffer allocation failed");
    }
    if (sdg != NULL) {
        if ((uint64_t)D > SIZE_MAX / sizeof(double)) {
            free(row_dx);
            return ffi_fail(RT_FFI_E_OOM, "ERR_OOM swish_ln_bwd CPU dgamma buffer overflow");
        }
        acc_dg = (double *)calloc((size_t)D, sizeof(double));
        if (!acc_dg) {
            free(row_dx);
            return ffi_fail(RT_FFI_E_OOM, "ERR_OOM swish_ln_bwd CPU dgamma buffer allocation failed");
        }
    }
    if (sdb != NULL) {
        if ((uint64_t)D > SIZE_MAX / sizeof(double)) {
            free(row_dx);
            free(acc_dg);
            return ffi_fail(RT_FFI_E_OOM, "ERR_OOM swish_ln_bwd CPU dbeta buffer overflow");
        }
        acc_db = (double *)calloc((size_t)D, sizeof(double));
        if (!acc_db) {
            free(row_dx);
            free(acc_dg);
            return ffi_fail(RT_FFI_E_OOM, "ERR_OOM swish_ln_bwd CPU dbeta buffer allocation failed");
        }
    }

    uint32_t batch_amax_u32 = 0u;
    const double inv_d = 1.0 / (double)D;

    for (int64_t r = 0; r < M; ++r) {
        int64_t base = r * D;
        float mu = (!is_rms && smean) ? ((const float *)smean->host_ptr)[r] : 0.0f;
        float rstd = ((const float *)srstd->host_ptr)[r];

        double s1 = 0.0, s2 = 0.0;
        for (int64_t c = 0; c < D; ++c) {
            float xv = ffi_swish_ln_load(sxin->host_ptr, base + c, is_f32);
            float dyv = ffi_swish_ln_load(sdy->host_ptr, base + c, is_f32);
            float gv = sgam ? ffi_swish_ln_load(sgam->host_ptr, c, wb_is_f32) : 1.0f;
            float bv = sbet ? ffi_swish_ln_load(sbet->host_ptr, c, wb_is_f32) : 0.0f;
            float xhat = (xv - mu) * rstd;
            float h = xhat * gv + bv;
            float sig = ffi_swish_ln_sigmoid(h);
            float om_sig = 1.0f - sig;
            float dys = dyv * sig;
            float dh = is_gated ? (dys * xv * om_sig) : (dys * (1.0f + h * om_sig));
            if (acc_dg) acc_dg[c] += (double)dh * (double)xhat;
            if (acc_db) acc_db[c] += (double)dh;
            if (need_dx_pass) {
                double dhg = (double)dh * (double)gv;
                if (!is_rms) s1 += dhg;
                s2 += dhg * (double)xhat;
            }
        }

        if (!need_dx_pass) continue;

        double k1 = is_rms ? 0.0 : (s1 * inv_d * (double)rstd);
        double k2 = s2 * inv_d * (double)rstd;
        uint32_t row_amax_u32 = 0u;
        for (int64_t c = 0; c < D; ++c) {
            float xv = ffi_swish_ln_load(sxin->host_ptr, base + c, is_f32);
            float dyv = ffi_swish_ln_load(sdy->host_ptr, base + c, is_f32);
            float gv = sgam ? ffi_swish_ln_load(sgam->host_ptr, c, wb_is_f32) : 1.0f;
            float bv = sbet ? ffi_swish_ln_load(sbet->host_ptr, c, wb_is_f32) : 0.0f;
            float xhat = (xv - mu) * rstd;
            float h = xhat * gv + bv;
            float sig = ffi_swish_ln_sigmoid(h);
            float om_sig = 1.0f - sig;
            float dys = dyv * sig;
            float dh = is_gated ? (dys * xv * om_sig) : (dys * (1.0f + h * om_sig));
            float dx_dir = is_gated ? dys : 0.0f;
            float dxv = (float)((double)dx_dir + (double)dh * (double)gv * (double)rstd - k1 - k2 * (double)xhat);

            uint32_t au = ffi_swish_ln_abs_u32(dxv);
            if (au > row_amax_u32) row_amax_u32 = au;
            if (sdx) ffi_swish_ln_store(sdx->host_ptr, base + c, dxv, is_f32);
            if (row_dx) row_dx[c] = dxv;
            if (sdx_fp8 && !is_dyn) {
                ((uint8_t *)sdx_fp8->host_ptr)[base + c] = ffi_swish_ln_f32_to_e5m2(dxv * fp8_inv_scale);
            }
        }
        if (row_amax_u32 > batch_amax_u32) batch_amax_u32 = row_amax_u32;
        if (is_dyn && (srsc || sdx_fp8)) {
            float rsc = 0.0f, q_inv = 0.0f;
            ffi_swish_ln_row_scale_from_amax(row_amax_u32, 57344.0f, &rsc, &q_inv);
            if (srsc) ((float *)srsc->host_ptr)[r] = rsc;
            if (sdx_fp8) {
                uint8_t *dst = (uint8_t *)sdx_fp8->host_ptr + base;
                for (int64_t c = 0; c < D; ++c) {
                    dst[c] = ffi_swish_ln_f32_to_e5m2(row_dx[c] * q_inv);
                }
            }
        }
    }

    if (sgamax) {
        uint32_t cur = 0u;
        memcpy(&cur, sgamax->host_ptr, sizeof(cur));
        if (batch_amax_u32 > cur) {
            memcpy(sgamax->host_ptr, &batch_amax_u32, sizeof(cur));
        }
    }
    if (acc_dg) {
        for (int64_t c = 0; c < D; ++c) {
            ffi_swish_ln_store(sdg->host_ptr, c, (float)acc_dg[c], !out_wb_bf16);
        }
    }
    if (acc_db) {
        for (int64_t c = 0; c < D; ++c) {
            ffi_swish_ln_store(sdb->host_ptr, c, (float)acc_db[c], !out_wb_bf16);
        }
    }

    free(row_dx);
    free(acc_dg);
    free(acc_db);
    return RT_FFI_OK;
}

/* -------------------------------------------------------------------------
 * Public C ABI Entry Points
 * ------------------------------------------------------------------------- */

RT_FFI_API int32_t alien_ml_ffi_swish_ln_prepare(RtFfiState *handle, int64_t dwdb_scratch_elems) {
    if (dwdb_scratch_elems < 0) {
        return ffi_fail(RT_FFI_E_INVAL, "ERR_INVALID_ARG swish_ln_prepare negative dwdb_scratch_elems");
    }
    RtState *st = NULL;
    int32_t rc = ffi_enter(handle, false, &st);
    if (rc != RT_FFI_OK) return rc;
    rc = ffi_check_poison(st);
    if (rc != RT_FFI_OK) return ffi_leave(rc);

    if (!st->is_cuda) {
        return ffi_leave(RT_FFI_OK);
    }

    int cap_st = rt_cuda_capture_state(st);
    if (cap_st < 0) {
        st->poisoned = true;
        return ffi_leave(ffi_fail(RT_FFI_E_POISONED,
                                  "ERR_SESSION_POISONED CUDA stream query failed in swish_ln_prepare"));
    }
    if (cap_st > 0) {
        return ffi_leave(ffi_fail(RT_FFI_E_UNSUPPORTED,
                                  "ERR_CAPTURE alien_ml_ffi_swish_ln_prepare must be called before CUDA Graph capture"));
    }
    if (!ffi_join_async_if_pending(st)) {
        return ffi_leave(ffi_fail(RT_FFI_E_POISONED,
                                  "ERR_SESSION_POISONED async plan join failed before swish_ln_prepare"));
    }

    FfiSwishLnEntry *e = NULL;
    rc = ffi_swish_ln_ensure_cu(st, g_ffi_active_slot->session_id, false, &e);
    if (rc != RT_FFI_OK) return ffi_leave(rc);
    if (dwdb_scratch_elems > 0) {
        rc = ffi_swish_ln_ensure_scratch(st, e, dwdb_scratch_elems, false);
        if (rc != RT_FFI_OK) return ffi_leave(rc);
    }
    return ffi_leave(RT_FFI_OK);
}

RT_FFI_API int32_t alien_ml_ffi_swish_ln_fwd(RtFfiState *handle, const RtFfiSwishLnFwdDesc *desc) {
    if (desc == NULL) return ffi_fail(RT_FFI_E_INVAL, "ERR_INVALID_ARG swish_ln_fwd NULL desc");
    W2gFfiOut plan = {0};
    int64_t drc = w2gf_as_swish_fwd_desc_check((const uint8_t *)desc, (int64_t)sizeof(*desc),
                                               (uint8_t *)&plan, (int64_t)sizeof(plan));
    if (drc != 0) {
        return ffi_fail(RT_FFI_E_INVAL, "%s swish_ln_fwd invalid descriptor (%d)",
                        drc == 4 ? "ERR_SHAPE" : "ERR_INVALID_ARG", (int)drc);
    }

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
                                      "ERR_SESSION_POISONED CUDA stream query failed before swish_ln_fwd"));
        }
        capturing = (cap_st > 0);
        if (!capturing && !ffi_join_async_if_pending(st)) {
            return ffi_leave(ffi_fail(RT_FFI_E_POISONED,
                                      "ERR_SESSION_POISONED async plan join failed before swish_ln_fwd"));
        }
    }

    enum {
        F_X = 0, F_RES, F_GAM, F_BET, F_ROUT, F_YOUT, F_YFP8, F_MEAN, F_RSTD, F_RSC, F_GAMAX, F_COUNT
    };
    const uint64_t handles[F_COUNT] = {
        desc->x_h, desc->res_h, desc->gamma_h, desc->beta_h,
        desc->res_out_h, desc->y_out_h, desc->y_fp8_h, desc->mean_h, desc->rstd_h, desc->row_scale_h, desc->global_amax_h
    };
    static const char *const names[F_COUNT] = {
        "x", "res", "gamma", "beta", "res_out", "y_out", "y_fp8", "mean", "rstd", "row_scale", "global_amax"
    };
    const uint32_t write_mask = (1u << F_ROUT) | (1u << F_YOUT) | (1u << F_YFP8) |
                                (1u << F_MEAN) | (1u << F_RSTD) | (1u << F_RSC) | (1u << F_GAMAX);

    RtSlot *slots[F_COUNT] = {0};
    W2gFfiSlot ws[F_COUNT];
    for (unsigned i = 0; i < F_COUNT; ++i) {
        rc = ffi_common_lookup_slot(st, handles[i], i == F_X, "swish_ln", names[i], &slots[i]);
        if (rc != RT_FFI_OK) return ffi_leave(rc);
        w2gf_pack_slot(&ws[i], handles[i], slots[i]);
    }
    W2gFfiOut sinfo = {0};
    int64_t src = w2gf_as_swish_fwd_slots_check((const uint8_t *)ws, (int64_t)sizeof(ws),
                                                (const uint8_t *)desc, (int64_t)sizeof(*desc),
                                                (uint8_t *)&sinfo, (int64_t)sizeof(sinfo));
    if (src != 0) {
        if (src < 20) return ffi_leave(ffi_fail(RT_FFI_E_DTYPE, "ERR_DTYPE swish_ln_fwd dtype mismatch (%d)", (int)src));
        return ffi_leave(ffi_fail(RT_FFI_E_INVAL, "%s swish_ln_fwd operand shape or overlap error (%d)",
                                  src == 31 ? "ERR_INVALID_ARG" : "ERR_SHAPE", (int)src));
    }
    bool is_f32 = (sinfo.v0 != 0), wb_is_f32 = (sinfo.v1 != 0);
    if (plan.v1 != 0) return ffi_leave(RT_FFI_OK);

    if (!st->is_cuda) {
        rc = ffi_swish_ln_fwd_cpu(slots[F_X], slots[F_RES], slots[F_GAM], slots[F_BET],
                                  slots[F_ROUT], slots[F_YOUT], slots[F_YFP8],
                                  slots[F_MEAN], slots[F_RSTD], slots[F_RSC], slots[F_GAMAX],
                                  desc->M, desc->D, desc->eps, desc->fp8_inv_scale,
                                  desc->mode, is_f32, wb_is_f32);
        if (rc != RT_FFI_OK) return ffi_leave(rc);
        ffi_swish_ln_invalidate_writes(st, slots, handles, F_COUNT, write_mask);
        return ffi_leave(RT_FFI_OK);
    }

    FfiSwishLnEntry *e = NULL;
    rc = ffi_swish_ln_ensure_cu(st, g_ffi_active_slot->session_id, capturing, &e);
    if (rc != RT_FFI_OK) return ffi_leave(rc);

    CUresult cr = rt_cuda_swish_ln_fwd(
        st, &e->cu, is_f32, wb_is_f32,
        slots[F_X]->dev_ptr,
        slots[F_RES] ? slots[F_RES]->dev_ptr : 0,
        slots[F_GAM] ? slots[F_GAM]->dev_ptr : 0,
        slots[F_BET] ? slots[F_BET]->dev_ptr : 0,
        slots[F_ROUT] ? slots[F_ROUT]->dev_ptr : 0,
        slots[F_YOUT] ? slots[F_YOUT]->dev_ptr : 0,
        slots[F_YFP8] ? slots[F_YFP8]->dev_ptr : 0,
        slots[F_MEAN] ? slots[F_MEAN]->dev_ptr : 0,
        slots[F_RSTD] ? slots[F_RSTD]->dev_ptr : 0,
        slots[F_RSC] ? slots[F_RSC]->dev_ptr : 0,
        slots[F_GAMAX] ? slots[F_GAMAX]->dev_ptr : 0,
        desc->M, desc->D, desc->eps, desc->fp8_inv_scale, (RtSwishLnMode)desc->mode);
    if (cr != CUDA_SUCCESS) {
        return ffi_leave(ffi_fail(st->poisoned ? RT_FFI_E_POISONED : RT_FFI_E_CUDA,
                                  "ERR_CUDA swish_ln_fwd launch failed (%d)", (int)cr));
    }
    ffi_swish_ln_invalidate_writes(st, slots, handles, F_COUNT, write_mask);
    return ffi_leave(RT_FFI_OK);
}

RT_FFI_API int32_t alien_ml_ffi_swish_ln_bwd(RtFfiState *handle, const RtFfiSwishLnBwdDesc *desc) {
    if (desc == NULL) return ffi_fail(RT_FFI_E_INVAL, "ERR_INVALID_ARG swish_ln_bwd NULL desc");
    W2gFfiOut plan = {0};
    int64_t drc = w2gf_as_swish_bwd_desc_check((const uint8_t *)desc, (int64_t)sizeof(*desc),
                                               (uint8_t *)&plan, (int64_t)sizeof(plan));
    if (drc != 0) {
        return ffi_fail(RT_FFI_E_INVAL, "%s swish_ln_bwd invalid descriptor (%d)",
                        (drc == 4 || drc == 7) ? "ERR_SHAPE" : "ERR_INVALID_ARG", (int)drc);
    }
    int64_t tiles = plan.v1, part_elems = plan.v2;
    bool dwdb_grid_ok = (plan.v3 != 0);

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
                                      "ERR_SESSION_POISONED CUDA stream query failed before swish_ln_bwd"));
        }
        capturing = (cap_st > 0);
        if (!capturing && !ffi_join_async_if_pending(st)) {
            return ffi_leave(ffi_fail(RT_FFI_E_POISONED,
                                      "ERR_SESSION_POISONED async plan join failed before swish_ln_bwd"));
        }
    }

    enum {
        B_DY = 0, B_XIN, B_GAM, B_BET, B_MEAN, B_RSTD,
        B_DX, B_DXFP8, B_RSC, B_GAMAX, B_DG, B_DB, B_PDG, B_PDB, B_COUNT
    };
    const uint64_t handles[B_COUNT] = {
        desc->dy_h, desc->x_in_h, desc->gamma_h, desc->beta_h, desc->mean_h, desc->rstd_h,
        desc->dx_out_h, desc->dx_e5m2_h, desc->row_scale_h, desc->global_amax_h,
        desc->dgamma_h, desc->dbeta_h, desc->part_dg_h, desc->part_db_h
    };
    static const char *const names[B_COUNT] = {
        "dy", "x_in", "gamma", "beta", "mean", "rstd",
        "dx_out", "dx_e5m2", "row_scale", "global_amax",
        "dgamma", "dbeta", "part_dg", "part_db"
    };
    const uint32_t write_mask = (1u << B_DX) | (1u << B_DXFP8) | (1u << B_RSC) | (1u << B_GAMAX) |
                                (1u << B_DG) | (1u << B_DB) | (1u << B_PDG) | (1u << B_PDB);
    bool is_rms = (desc->mode & 2u) != 0u;

    RtSlot *slots[B_COUNT] = {0};
    W2gFfiSlot ws[B_COUNT];
    for (unsigned i = 0; i < B_COUNT; ++i) {
        bool req = (i == B_DY || i == B_XIN || i == B_RSTD || (!is_rms && i == B_MEAN));
        rc = ffi_common_lookup_slot(st, handles[i], req, "swish_ln", names[i], &slots[i]);
        if (rc != RT_FFI_OK) return ffi_leave(rc);
        w2gf_pack_slot(&ws[i], handles[i], slots[i]);
    }
    int64_t src = w2gf_as_swish_bwd_slots_check((const uint8_t *)ws, (int64_t)sizeof(ws),
                                                (const uint8_t *)desc, (int64_t)sizeof(*desc),
                                                (uint8_t *)&plan, (int64_t)sizeof(plan));
    if (src != 0) {
        if (src < 20) return ffi_leave(ffi_fail(RT_FFI_E_DTYPE, "ERR_DTYPE swish_ln_bwd dtype mismatch (%d)", (int)src));
        return ffi_leave(ffi_fail(RT_FFI_E_INVAL, "%s swish_ln_bwd operand shape or overlap error (%d)",
                                  src == 33 ? "ERR_INVALID_ARG" : "ERR_SHAPE", (int)src));
    }
    bool is_f32 = (plan.v0 != 0), wb_is_f32 = (plan.v1 != 0), out_wb_bf16 = (plan.v2 != 0);
    bool need_dx = (plan.v3 != 0), need_dwdb = (plan.v4 != 0);

    if (desc->D == 0 || (!need_dx && !need_dwdb)) {
        return ffi_leave(RT_FFI_OK);
    }

    if (!st->is_cuda) {
        rc = ffi_swish_ln_bwd_cpu(slots[B_DY], slots[B_XIN], slots[B_GAM], slots[B_BET],
                                  slots[B_MEAN], slots[B_RSTD],
                                  slots[B_DX], slots[B_DXFP8], slots[B_RSC], slots[B_GAMAX],
                                  slots[B_DG], slots[B_DB],
                                  desc->M, desc->D, desc->fp8_inv_scale,
                                  desc->mode, is_f32, wb_is_f32, out_wb_bf16);
        if (rc != RT_FFI_OK) return ffi_leave(rc);
        ffi_swish_ln_invalidate_writes(st, slots, handles, B_COUNT, write_mask);
        return ffi_leave(RT_FFI_OK);
    }

    if (desc->M == 0) {
        if (need_dwdb) {
            if (!st->cu.cuMemsetD8Async) {
                return ffi_leave(ffi_fail(RT_FFI_E_UNSUPPORTED,
                                          "ERR_NO_CUDA swish_ln_bwd M=0 zero-fill requires cuMemsetD8Async"));
            }
            if (slots[B_DG]) {
                CUresult mr = st->cu.cuMemsetD8Async(slots[B_DG]->dev_ptr, 0, slots[B_DG]->nbytes, st->cu.stream);
                if (mr != CUDA_SUCCESS) {
                    return ffi_leave(ffi_fail(st->poisoned ? RT_FFI_E_POISONED : RT_FFI_E_CUDA,
                                              "ERR_CUDA swish_ln_bwd M=0 dgamma zero failed (%d)", (int)mr));
                }
            }
            if (slots[B_DB]) {
                CUresult mr = st->cu.cuMemsetD8Async(slots[B_DB]->dev_ptr, 0, slots[B_DB]->nbytes, st->cu.stream);
                if (mr != CUDA_SUCCESS) {
                    return ffi_leave(ffi_fail(st->poisoned ? RT_FFI_E_POISONED : RT_FFI_E_CUDA,
                                              "ERR_CUDA swish_ln_bwd M=0 dbeta zero failed (%d)", (int)mr));
                }
            }
            ffi_swish_ln_invalidate_writes(st, slots, handles, B_COUNT, write_mask);
        }
        return ffi_leave(RT_FFI_OK);
    }

    FfiSwishLnEntry *e = NULL;
    rc = ffi_swish_ln_ensure_cu(st, g_ffi_active_slot->session_id, capturing, &e);
    if (rc != RT_FFI_OK) return ffi_leave(rc);

    /* Validate dwdb grid bounds and ensure scratch BEFORE launching bwd_dx so validation/OOM
     * errors never leave partial kernel launches. */
    CUdeviceptr pdg_ptr = 0, pdb_ptr = 0;
    bool used_internal_scratch = false;
    if (need_dwdb) {
        if (!dwdb_grid_ok) {
            return ffi_leave(ffi_fail(RT_FFI_E_INVAL, "ERR_SHAPE swish_ln_bwd D exceeds dwdb grid limit"));
        }
        bool need_internal = (slots[B_DG] != NULL && slots[B_PDG] == NULL) ||
                             (slots[B_DB] != NULL && slots[B_PDB] == NULL);
        if (need_internal) {
            rc = ffi_swish_ln_ensure_scratch(st, e, part_elems, capturing);
            if (rc != RT_FFI_OK) return ffi_leave(rc);
            used_internal_scratch = true;
        }
        if (slots[B_DG]) pdg_ptr = slots[B_PDG] ? slots[B_PDG]->dev_ptr : e->part_dg;
        if (slots[B_DB]) pdb_ptr = slots[B_PDB] ? slots[B_PDB]->dev_ptr : e->part_db;
    }

    if (need_dx) {
        CUresult cr = rt_cuda_swish_ln_bwd_dx(
            st, &e->cu, is_f32, wb_is_f32,
            slots[B_DY]->dev_ptr, slots[B_XIN]->dev_ptr,
            slots[B_GAM] ? slots[B_GAM]->dev_ptr : 0,
            slots[B_BET] ? slots[B_BET]->dev_ptr : 0,
            slots[B_MEAN] ? slots[B_MEAN]->dev_ptr : 0,
            slots[B_RSTD]->dev_ptr,
            slots[B_DX] ? slots[B_DX]->dev_ptr : 0,
            slots[B_DXFP8] ? slots[B_DXFP8]->dev_ptr : 0,
            slots[B_RSC] ? slots[B_RSC]->dev_ptr : 0,
            slots[B_GAMAX] ? slots[B_GAMAX]->dev_ptr : 0,
            desc->M, desc->D, desc->fp8_inv_scale, (RtSwishLnMode)desc->mode);
        if (cr != CUDA_SUCCESS) {
            return ffi_leave(ffi_fail(st->poisoned ? RT_FFI_E_POISONED : RT_FFI_E_CUDA,
                                      "ERR_CUDA swish_ln_bwd_dx launch failed (%d)", (int)cr));
        }
    }

    if (need_dwdb) {
        if (capturing && used_internal_scratch) {
            e->part_pinned_by_capture = true;
        }
        CUresult cr = rt_cuda_swish_ln_bwd_dwdb(
            st, &e->cu, is_f32, wb_is_f32, out_wb_bf16,
            slots[B_DY]->dev_ptr, slots[B_XIN]->dev_ptr,
            slots[B_GAM] ? slots[B_GAM]->dev_ptr : 0,
            slots[B_BET] ? slots[B_BET]->dev_ptr : 0,
            slots[B_MEAN] ? slots[B_MEAN]->dev_ptr : 0,
            slots[B_RSTD]->dev_ptr,
            pdg_ptr, pdb_ptr,
            slots[B_DG] ? slots[B_DG]->dev_ptr : 0,
            slots[B_DB] ? slots[B_DB]->dev_ptr : 0,
            desc->M, desc->D, tiles, (RtSwishLnMode)desc->mode);
        if (cr != CUDA_SUCCESS) {
            if (need_dx) ffi_swish_ln_invalidate_writes(st, slots, handles, B_COUNT, write_mask);
            return ffi_leave(ffi_fail(st->poisoned ? RT_FFI_E_POISONED : RT_FFI_E_CUDA,
                                      "ERR_CUDA swish_ln_bwd_dwdb launch failed (%d)", (int)cr));
        }
    }

    ffi_swish_ln_invalidate_writes(st, slots, handles, B_COUNT, write_mask);
    return ffi_leave(RT_FFI_OK);
}

#endif /* ALIEN_ML_RT_FFI_SWISH_LN_H */
