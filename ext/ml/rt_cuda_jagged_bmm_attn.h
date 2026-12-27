#ifndef ALIEN_ML_RT_CUDA_JAGGED_BMM_ATTN_H
#define ALIEN_ML_RT_CUDA_JAGGED_BMM_ATTN_H

/* -------------------------------------------------------------------------
 * Zero-Python Native CUDA Driver PTX Runtime:
 *   - Fused BF16 (sm_80/sm_90) & FP8 e4m3/e5m2 (sm_89/sm_90 native MMA +
 *     sm_80 bit-exact OFP8->BF16 Tensor Core fallback) Jagged Multi-Head
 *     Attention Forward & Deterministic Zero-Atomic Backward (FlashAttention-2
 *     Softmax Full/Causal + HSTU SiLU Full/Causal + GQA + Cross-Attn, D=32/64/128).
 *   - Fused jagged_dense_bmm (X_jag @ Y_dense -> O_jag, optional trans_y & silu).
 *
 * Build-time PTX overlay (rt_cuda_jagged_bmm_attn_ptx.h) is emitted by
 * ext/ml/kernels/emit_ml_ptx.aln from ext/ml/kernels/emit_jagged_bmm_attn.aln.
 * All kernels verified 0-spill / 0-stack on sm_80, sm_89, and sm_90.
 * Static 2D grids (gx, gy, 1) are 100% CUDA-Graph-capturable (zero host sync).
 * The modules also hold jagged_jagged_bmm and FP8 quantize / dequantize kernels, which no verb launches.
 * ------------------------------------------------------------------------- */

#ifndef ALIEN_ML_RT_COMMON_H
#include "rt_common.h"
#endif

#if defined(RT_STANDALONE_TEST_NO_CUBLAS_DEFER) && !defined(ALIEN_ML_HAVE_GENERATED_PTX)
#error "Standalone jagged BMM/Attn tests require -DALIEN_ML_HAVE_GENERATED_PTX and -I<ptx-overlay-dir> (run ext/ml/kernels/emit_ml_ptx.aln --only jagged-bmm-attn)"
#endif

#define RT_JAG_CUDA_EINVAL ((CUresult)1)

typedef enum {
    RT_JAG_DT_BF16 = 0,
    RT_JAG_DT_E4M3 = 1,
    RT_JAG_DT_E5M2 = 2,
    RT_JAG_DT_F32  = 3
} RtJagDtype;

typedef enum {
    RT_JAG_ATTN_SOFTMAX_FULL   = 0,
    RT_JAG_ATTN_SOFTMAX_CAUSAL = 1,
    RT_JAG_ATTN_HSTU_FULL      = 2,
    RT_JAG_ATTN_HSTU_CAUSAL    = 3
} RtJagAttnMode;

/* Kernels in the order of k_fn below: 15 that take no head dimension, then 9 attention kernels for each. */
#define RT_JAG_BMM_NFN (15 + 3 * 9)

typedef struct {
    CUmodule mod_sm80;
    CUmodule mod_sm89;
    int cc_major;
    int cc_minor;
    bool has_sm89;
    bool initialized;
    CUfunction fn[RT_JAG_BMM_NFN];
} RtJagBmmAttnState;

/* Pure-Alien PTX emitted into build-time overlay rt_cuda_jagged_bmm_attn_ptx.h
 * by ext/ml/kernels/emit_ml_ptx.aln (source: ext/ml/kernels/emit_jagged_bmm_attn*.aln). */
#ifdef ALIEN_ML_HAVE_GENERATED_PTX
#include "rt_cuda_jagged_bmm_attn_ptx.h"
#endif

static inline void rt_cuda_jag_bmm_attn_free(RtState *st, RtJagBmmAttnState *js) {
    if (!js) return;
    bool cap_blocked = st && (st->cu.is_capturing || st->cu.capture_stuck);
    if (st && st->cu.loaded && !st->poisoned && !cap_blocked && st->cu.cuModuleUnload) {
        if (js->mod_sm89) (void)st->cu.cuModuleUnload(js->mod_sm89);
        if (js->mod_sm80) (void)st->cu.cuModuleUnload(js->mod_sm80);
    } else if (cap_blocked) {
#if defined(RT_HAVE_CUBLAS_DEFER_STUCK_HANDLE)
        if (js->mod_sm89) (void)rt_cublas_defer_stuck_handle((void *)js->mod_sm89);
        if (js->mod_sm80) (void)rt_cublas_defer_stuck_handle((void *)js->mod_sm80);
#elif !defined(RT_STANDALONE_TEST_NO_CUBLAS_DEFER)
#error "rt_cublas.h must be included before rt_cuda_jagged_bmm_attn.h"
#endif
    }
    memset(js, 0, sizeof(*js));
}

static inline bool rt_cuda_jag_bmm_attn_init(RtState *st, RtJagBmmAttnState *js, char *errbuf, size_t errsz) {
    if (!st || !js || !st->is_cuda || !st->cu.loaded) {
        if (errbuf && errsz > 0) snprintf(errbuf, errsz, "jag_bmm_attn: CUDA runtime not initialized");
        return false;
    }
    if (js->initialized) return true;
    if (st->cu.is_capturing) {
        if (errbuf && errsz > 0) snprintf(errbuf, errsz, "jag_bmm_attn: call init before CGRAPH_BEGIN");
        return false;
    }
    memset(js, 0, sizeof(*js));
    int maj = 8, min_cc = 0;
    if (st->cu.cuDeviceGetAttribute) {
        (void)st->cu.cuDeviceGetAttribute(&maj, 75 /* COMPUTE_CAPABILITY_MAJOR */, st->cu.dev);
        (void)st->cu.cuDeviceGetAttribute(&min_cc, 76 /* COMPUTE_CAPABILITY_MINOR */, st->cu.dev);
    }
    js->cc_major = maj;
    js->cc_minor = min_cc;
    js->has_sm89 = (maj > 8) || (maj == 8 && min_cc >= 9);

#ifndef ALIEN_ML_HAVE_GENERATED_PTX
    if (errbuf && errsz > 0) snprintf(errbuf, errsz, "jag_bmm_attn: built without generated PTX overlay");
    rt_cuda_jag_bmm_attn_free(st, js);
    return false;
#else
    CUresult r = st->cu.cuModuleLoadDataEx(&js->mod_sm80, RT_CUDA_JAG_BMM_ATTN_SM80_PTX, 0, NULL, NULL);
    if (r != CUDA_SUCCESS) {
        if (errbuf && errsz > 0) snprintf(errbuf, errsz, "jag_bmm_attn: sm_80 module load failed (%d)", (int)r);
        rt_cuda_jag_bmm_attn_free(st, js);
        return false;
    }
    if (js->has_sm89) {
        r = st->cu.cuModuleLoadDataEx(&js->mod_sm89, RT_CUDA_JAG_BMM_ATTN_SM89_PTX, 0, NULL, NULL);
        if (r != CUDA_SUCCESS) {
            js->mod_sm89 = NULL;
            js->has_sm89 = false;
        }
    }

    /* Kernel names without "alien_" and the architecture. 8 comes from the sm_80 module,
     * 9 only from the sm_89 one, F from the best one loaded. */
    static const char *const k_fn[15 + 9] = {
        "Ffp8_quant_e4m3_bf16", "Ffp8_quant_e5m2_bf16", "Ffp8_dequant_e4m3_bf16", "Ffp8_dequant_e5m2_bf16",
        "8jag_dense_bmm_bf16_bf16_ty0_b0_none", "8jag_dense_bmm_bf16_bf16_ty1_b0_none",
        "8jag_dense_bmm_bf16_bf16_ty0_b0_silu", "Fjag_dense_bmm_e4m3_bf16_ty0_b0_none",
        "Fjag_dense_bmm_e4m3_bf16_ty1_b0_none", "9jag_dense_bmm_e4m3_e4m3_ty0_b0_none",
        "Fjag_dense_bmm_e5m2_bf16_ty0_b0_none", "8jag_jagged_bmm_bf16_bf16_bf16", "8jag_jagged_bmm_bf16_bf16_f32",
        "Fjag_jagged_bmm_e4m3_e4m3_bf16", "Fjag_jagged_bmm_e4m3_e5m2_f32",
        "8jag_attn_fwd_bf16_bf16_d", "Fjag_attn_fwd_e4m3_bf16_d", "9jag_attn_fwd_e4m3_e4m3_d",
        "8jag_attn_bwd_delta_bf16_bf16_d", "Fjag_attn_bwd_delta_bf16_e5m2_d", "8jag_attn_bwd_dq_bf16_bf16_bf16_d",
        "Fjag_attn_bwd_dq_e4m3_e5m2_bf16_d", "8jag_attn_bwd_dkv_bf16_bf16_bf16_d",
        "Fjag_attn_bwd_dkv_e4m3_e5m2_bf16_d"};
    static const char *const k_dim[3] = {"32", "64", "128"};
    for (int i = 0; i < RT_JAG_BMM_NFN; ++i) {
        const int d = i < 15 ? 0 : (i - 15) / 9;
        const char *k = k_fn[i - 9 * d];
        const bool sm89 = *k != '8' && js->has_sm89;
        if (*k == '9' && !sm89) continue;
        char name[80] = "alien_", *e = name + 6;
        for (const char *p = k + 1; *p; ++p) *e++ = *p;
        for (const char *p = i < 15 ? "" : k_dim[d]; *p; ++p) *e++ = *p;
        memcpy(e, sm89 ? "_sm_89" : "_sm_80", 7);
        if (st->cu.cuModuleGetFunction(&js->fn[i], sm89 ? js->mod_sm89 : js->mod_sm80, name) == CUDA_SUCCESS) continue;
        if (errbuf && errsz > 0) snprintf(errbuf, errsz, "jag_bmm_attn: cuModuleGetFunction failed");
        rt_cuda_jag_bmm_attn_free(st, js);
        return false;
    }
    js->initialized = true;
    return true;
#endif
}

/* Tiles that cover n > 0 rows. */
static inline int64_t rt_cuda_jag_tiles(int64_t n, int64_t tile) { return n / tile + (n % tile != 0); }

/* Does the driver take a grid of batch * cols by rows? Callers branch on it, so that no launch waits for the division. */
static inline bool rt_cuda_jag_grid_ok(int64_t batch, int64_t cols, int64_t rows) {
    return cols <= 0x7FFFFFFFLL / batch && rows <= 65535;
}

static inline CUresult rt_cuda_jag_launch(RtState *st, CUfunction fn, int64_t gx, int64_t gy, unsigned bx,
                                          void **args) {
    return st->cu.cuLaunchKernel(fn, (unsigned)gx, (unsigned)gy, 1u, bx, 1u, 1u, 0u, st->cu.stream, args, NULL);
}

/* Index of the first attention kernel of a head dimension, or -1. */
static inline int rt_cuda_jag_dim_base(int head_dim) {
    return head_dim == 32 ? 15 : head_dim == 64 ? 24 : head_dim == 128 ? 33 : -1;
}

static inline CUresult rt_cuda_jag_dense_bmm(
    RtState *st, const RtJagBmmAttnState *js, RtJagDtype in_dt, RtJagDtype out_dt,
    bool trans_y, bool silu_epilogue,
    CUdeviceptr x_jag, CUdeviceptr y_dense, CUdeviceptr offsets_i32, CUdeviceptr out_jag,
    int64_t B, int64_t total_L, int64_t max_L, int64_t K, int64_t N,
    float ab_scale, float out_inv_scale
) {
    if (!st || !js || !js->initialized || K < 0) return RT_JAG_CUDA_EINVAL;
    /* K == 0 still launches: an empty reduction must write zero rows, not leave out_jag stale. */
    if (B <= 0 || total_L <= 0 || max_L <= 0 || N <= 0) return CUDA_SUCCESS;
    int k = -1;
    if (in_dt == RT_JAG_DT_BF16 && out_dt == RT_JAG_DT_BF16)
        k = trans_y && silu_epilogue ? -1 : silu_epilogue ? 6 : 4 + trans_y;
    else if (in_dt == RT_JAG_DT_E4M3 && out_dt == RT_JAG_DT_BF16 && !silu_epilogue) k = 7 + trans_y;
    else if (in_dt == RT_JAG_DT_E4M3 && out_dt == RT_JAG_DT_E4M3 && !trans_y && !silu_epilogue) k = 9;
    else if (in_dt == RT_JAG_DT_E5M2 && out_dt == RT_JAG_DT_BF16 && !trans_y && !silu_epilogue) k = 10;
    if (k < 0 || !js->fn[k]) return RT_JAG_CUDA_EINVAL;
    const int64_t nt = rt_cuda_jag_tiles(N, 64), mt = rt_cuda_jag_tiles(max_L, 64);
    if (!rt_cuda_jag_grid_ok(B, nt, mt)) return RT_JAG_CUDA_EINVAL;
    void *args[] = { &x_jag, &y_dense, &offsets_i32, &out_jag, &B, &total_L, &K, &N, &ab_scale, &out_inv_scale };
    return rt_cuda_jag_launch(st, js->fn[k], B * nt, mt, 128u, args);
}

/* Note: rows outside all [cu_q[b], cu_q[b+1]) / [cu_k[b], cu_k[b+1]) ranges are untouched;
 * callers with gapped offsets should zero-initialize output/grad buffers before launch. */
static inline CUresult rt_cuda_jag_attn_fwd(
    RtState *st, const RtJagBmmAttnState *js, RtJagDtype in_dt, RtJagDtype out_dt, int head_dim,
    CUdeviceptr q, CUdeviceptr k, CUdeviceptr v, CUdeviceptr cu_q, CUdeviceptr cu_k,
    CUdeviceptr out, CUdeviceptr lse_f32_or_zero,
    int64_t B, int64_t total_q, int64_t total_k, int64_t max_q, int64_t H, int64_t H_kv,
    float eff_scale, float out_scale, RtJagAttnMode mode
) {
    const int base = rt_cuda_jag_dim_base(head_dim);
    if (!st || !js || !js->initialized || base < 0 || H <= 0 || H_kv <= 0 || (H % H_kv) != 0 ||
        total_k < 0 || (unsigned)mode > 3u)
        return RT_JAG_CUDA_EINVAL;
    if (B <= 0 || total_q <= 0 || max_q <= 0) return CUDA_SUCCESS;
    const bool in_ok = in_dt == RT_JAG_DT_E4M3 || (in_dt == RT_JAG_DT_BF16 && out_dt == RT_JAG_DT_BF16);
    if (!in_ok || (out_dt != RT_JAG_DT_BF16 && out_dt != RT_JAG_DT_E4M3)) return RT_JAG_CUDA_EINVAL;
    const CUfunction fn = js->fn[base + (in_dt == RT_JAG_DT_E4M3) + (out_dt == RT_JAG_DT_E4M3)];
    const int64_t qt = rt_cuda_jag_tiles(max_q, 64);
    if (!fn || !rt_cuda_jag_grid_ok(B, H, qt)) return RT_JAG_CUDA_EINVAL;
    int32_t m_i32 = (int32_t)mode;
    void *args[] = {
        &q, &k, &v, &cu_q, &cu_k, &out, &lse_f32_or_zero,
        &B, &total_q, &total_k, &H, &H_kv, &eff_scale, &out_scale, &m_i32
    };
    return rt_cuda_jag_launch(st, fn, B * H, qt, 128u, args);
}

static inline CUresult rt_cuda_jag_attn_bwd(
    RtState *st, const RtJagBmmAttnState *js, bool fp8_e4m3_e5m2, int head_dim,
    CUdeviceptr q, CUdeviceptr k, CUdeviceptr v, CUdeviceptr out_bf16, CUdeviceptr dout,
    CUdeviceptr lse_f32, CUdeviceptr delta_f32, CUdeviceptr cu_q, CUdeviceptr cu_k,
    CUdeviceptr dq_bf16, CUdeviceptr dk_bf16, CUdeviceptr dv_bf16,
    int64_t B, int64_t total_q, int64_t total_k, int64_t max_q, int64_t max_k, int64_t H, int64_t H_kv,
    float qk_scale, float dp_scale, float dq_scale, float dk_scale, float dv_scale, float o_do_scale,
    RtJagAttnMode mode
) {
    const int base = rt_cuda_jag_dim_base(head_dim);
    if (!st || !js || !js->initialized || base < 0 || H <= 0 || H_kv <= 0 || (H % H_kv) != 0 || (unsigned)mode > 3u)
        return RT_JAG_CUDA_EINVAL;
    if (B <= 0) return CUDA_SUCCESS;
    /* Validate all kernel grid bounds up front so an EINVAL never leaves partial work queued on the stream. */
    int32_t m_i32 = (int32_t)mode;
    int64_t gx_d = 0, qt = 0, kvt = 0;
    if ((m_i32 & 2) == 0 && total_q > 0) {
        if (total_q > (INT64_MAX - 7) / H) return RT_JAG_CUDA_EINVAL;
        gx_d = (total_q * H + 7) / 8;
        if (gx_d > 65535) gx_d = 65535;
    }
    if (total_q > 0 && max_q > 0) {
        qt = rt_cuda_jag_tiles(max_q, 64);
        if (!rt_cuda_jag_grid_ok(B, H, qt)) return RT_JAG_CUDA_EINVAL;
    }
    if (total_k > 0 && max_k > 0) {
        kvt = rt_cuda_jag_tiles(max_k, head_dim == 128 ? 32 : 64);
        if (!rt_cuda_jag_grid_ok(B, H_kv, kvt)) return RT_JAG_CUDA_EINVAL;
    }
    const CUfunction *fn = &js->fn[base + 3 + fp8_e4m3_e5m2];
    CUresult r = CUDA_SUCCESS;
    if (gx_d) {
        void *a_del[] = { &out_bf16, &dout, &delta_f32, &total_q, &H, &o_do_scale };
        r = rt_cuda_jag_launch(st, fn[0], gx_d, 1, 256u, a_del);
    }
    if (r == CUDA_SUCCESS && qt) {
        void *a_dq[] = {
            &q, &k, &v, &dout, &lse_f32, &delta_f32, &cu_q, &cu_k, &dq_bf16,
            &B, &total_q, &total_k, &H, &H_kv, &qk_scale, &dp_scale, &dq_scale, &m_i32
        };
        r = rt_cuda_jag_launch(st, fn[2], B * H, qt, 128u, a_dq);
    }
    if (r == CUDA_SUCCESS && kvt) {
        void *a_dkv[] = {
            &q, &k, &v, &dout, &lse_f32, &delta_f32, &cu_q, &cu_k, &dk_bf16, &dv_bf16,
            &B, &total_q, &total_k, &H, &H_kv, &qk_scale, &dp_scale, &dk_scale, &dv_scale, &m_i32
        };
        r = rt_cuda_jag_launch(st, fn[4], B * H_kv, kvt, 128u, a_dkv);
    }
    return r;
}

#endif /* ALIEN_ML_RT_CUDA_JAGGED_BMM_ATTN_H */
