#ifndef ALIEN_ML_RT_CUDA_NVFP4_H
#define ALIEN_ML_RT_CUDA_NVFP4_H

/* -------------------------------------------------------------------------
 * Native NVFP4 (E2M1 + FP8-E4M3 block-16 + FP32 macro-scale) and Gemma-4
 * hybrid dual-head-dim (D=256 sliding + D=512 global K==V) CUDA kernels.
 *
 * RPC verbs (rt_cuda_nvfp4_try_dispatch):
 *   NVFP4_PREPARE
 *   NVFP4_DEQUANT_BF16 w s1 s2 out N K
 *   NVFP4_GEMV_BF16 x w s1 s2 res out M N K
 *   NVFP4_GEMM_BF16 x w s1 s2 res out M N K
 *   NVFP4_GATE_UP_GEGLU_BF16 x gw gs1 gs2 uw us1 us2 out M N K
 *   NVFP4_GEMM_SPLITK_BF16 x w s1 s2 res scratch out M N K splits
 *   NVFP4_DEQ_ASYNC w s1 s2 out N K slot
 *   NVFP4_DEQ_WAIT slot
 *   NVFP4_DEQ_MARK slot
 *   NVFP4_DEQ_SYNC
 *   G4_EMBED_SCALE ids emb out M H scale_f32
 *   G4_RMSNORM x w out M D eps_f32
 *   G4_POST_NORM_RES x w res layer_scalar out M D eps_f32
 *   G4_POST_NORM_RES_RMSNORM x w1 res layer_scalar w2 h_out xn_out M D eps_f32
 *   G4_GEGLU gate up out M I
 *   G4_SOFTCAP logits out M V cap_f32
 *   G4_ROPE_TABLE cos sin max_pos head_dim theta_f64 partial_f64
 *   G4_QK_NORM_ROPE_KV qkv q_out q_norm k_norm cos_tab sin_tab k_cache v_cache pos_buf
 *                      B S Hq Hkv D q_off k_off v_off qkv_stride kv_cap kv_fp8 eps_f32
 *   G4_ATTN_PREFILL q k_cache v_cache out B S Hq Hkv D kv_cap window kv_fp8 scale_f32
 *   G4_ATTN_DECODE q k_cache v_cache pos_buf partial_o partial_ml out
 *                  B Hq Hkv D kv_cap window kv_fp8 splits scale_f32
 *   G4_STEP_INC pos_buf B
 *   G4_ARGMAX logits out_ids B V
 *
 * Pure-Alien PTX overlay (rt_cuda_nvfp4_ptx.h) is emitted at build time by
 * ext/ml/kernels/emit_ml_ptx.aln from ext/ml/kernels/emit_nvfp4*.aln
 * (PTX 7.0, sm_80+; 0 .local, 0 spills, 0 bytes stack frame on sm_80/sm_90a/sm_100a).
 * ------------------------------------------------------------------------- */

#include "rt_common.h"
#include <math.h>
#include <float.h>

/* Pure-Alien PTX emitted into build-time overlay rt_cuda_nvfp4_ptx.h
 * by ext/ml/kernels/emit_ml_ptx.aln (source: ext/ml/kernels/emit_nvfp4*.aln). */
#ifdef ALIEN_ML_HAVE_GENERATED_PTX
#include "rt_cuda_nvfp4_ptx.h"
#endif

/* -------------------------------------------------------------------------
 * Host module loader, strict validation helpers, and RPC dispatcher.
 * ------------------------------------------------------------------------- */
enum {
    RT_NVFP4_FN_DEQUANT = 0,
    RT_NVFP4_FN_GEMV_M1,
    RT_NVFP4_FN_GEMV_M4,
    RT_NVFP4_FN_GEMV_M8,
    RT_NVFP4_FN_GEMM_M16,
    RT_NVFP4_FN_GEMM_M32,
    RT_NVFP4_FN_GEMM_M64,
    RT_NVFP4_FN_GEMM_M16_BN8,
    RT_NVFP4_FN_GEMM_M32_BN8,
    RT_NVFP4_FN_GEMM_M64_BN8,
    RT_NVFP4_FN_GEMV_M1_GU_GEGLU,
    RT_NVFP4_FN_GEMV_M4_GU_GEGLU,
    RT_NVFP4_FN_GU_GEGLU_M16,
    RT_NVFP4_FN_GU_GEGLU_M32,
    RT_NVFP4_FN_GU_GEGLU_M64,
    RT_NVFP4_FN_GEMM_SPLITK_M16,
    RT_NVFP4_FN_GEMM_SPLITK_M32,
    RT_NVFP4_FN_GEMM_SPLITK_M64,
    RT_NVFP4_FN_SPLITK_REDUCE,
    RT_NVFP4_FN_EMBED_SCALE,
    RT_NVFP4_FN_RMSNORM,
    RT_NVFP4_FN_POST_NORM_RES,
    RT_NVFP4_FN_POST_NORM_RES_RMSNORM,
    RT_NVFP4_FN_GEGLU,
    RT_NVFP4_FN_SOFTCAP_BF16_F32,
    RT_NVFP4_FN_SOFTCAP_F32,
    RT_NVFP4_FN_SOFTCAP_BF16,
    RT_NVFP4_FN_QK_D256_BF16,
    RT_NVFP4_FN_QK_D512_BF16,
    RT_NVFP4_FN_QK_D256_FP8,
    RT_NVFP4_FN_QK_D512_FP8,
    RT_NVFP4_FN_PREFILL_D256_BF16,
    RT_NVFP4_FN_PREFILL_D512_BF16,
    RT_NVFP4_FN_PREFILL_D256_FP8,
    RT_NVFP4_FN_PREFILL_D512_FP8,
    RT_NVFP4_FN_DECODE_D256_BF16,
    RT_NVFP4_FN_DECODE_D512_BF16,
    RT_NVFP4_FN_DECODE_D256_FP8,
    RT_NVFP4_FN_DECODE_D512_FP8,
    RT_NVFP4_FN_DECODE_REDUCE,
    RT_NVFP4_FN_STEP_INC,
    RT_NVFP4_FN_ARGMAX_BF16,
    RT_NVFP4_FN_ARGMAX_F32,
    RT_NVFP4_FN_KV_COPY_RING,
    RT_NVFP4_FN_SLICE_LAST_BF16,
    RT_NVFP4_FN_BF16_GEMV_M1,
    RT_NVFP4_NFNS
};

#define RT_NVFP4_ERR(code, fmt, ...) \
    do { strcpy(errcode, (code)); snprintf(errbuf, errsz, fmt, ##__VA_ARGS__); } while (0)

static bool rt_nvfp4_supported(RtState *st) {
    if (!st->is_cuda || !st->cu.loaded || st->cu.is_mock) return false;
    int major = 0;
    if (st->cu.cuDeviceGetAttribute &&
        st->cu.cuDeviceGetAttribute(&major, 75 /* CU_DEVICE_ATTRIBUTE_COMPUTE_CAPABILITY_MAJOR */, st->cu.dev) ==
            CUDA_SUCCESS) {
        return major >= 8;
    }
    return false;
}

static bool rt_nvfp4_ensure_module(RtState *st, char *errcode, char *errbuf, size_t errsz) {
    if (st->cu.nvfp4_mod) return true;
    if (st->cu.is_capturing) {
        RT_NVFP4_ERR("ERR_CAPTURE", "NVFP4 module is cold; call NVFP4_PREPARE before CUDA Graph capture");
        return false;
    }
#ifndef ALIEN_ML_HAVE_GENERATED_PTX
    RT_NVFP4_ERR("ERR_NO_CUDA", "NVFP4 built without generated PTX overlay");
    return false;
#else
    static const char *const names[RT_NVFP4_NFNS] = {
        "nvfp4_dequant_bf16", "nvfp4_gemv_m1_bf16", "nvfp4_gemv_m4_bf16", "nvfp4_gemv_m8_bf16",
        "nvfp4_gemm_m16_bf16", "nvfp4_gemm_m32_bf16", "nvfp4_gemm_m64_bf16",
        "nvfp4_gemm_m16_bn8_bf16", "nvfp4_gemm_m32_bn8_bf16", "nvfp4_gemm_m64_bn8_bf16",
        "nvfp4_gemv_m1_gu_geglu_bf16", "nvfp4_gemv_m4_gu_geglu_bf16",
        "nvfp4_gu_geglu_m16_bf16", "nvfp4_gu_geglu_m32_bf16", "nvfp4_gu_geglu_m64_bf16",
        "nvfp4_gemm_splitk_m16_bf16", "nvfp4_gemm_splitk_m32_bf16", "nvfp4_gemm_splitk_m64_bf16",
        "nvfp4_splitk_reduce_bf16",
        "g4_embed_scale_bf16", "g4_rmsnorm_bf16", "g4_post_norm_res_bf16",
        "g4_post_norm_res_rmsnorm_bf16",
        "g4_geglu_bf16", "g4_softcap_bf16_to_f32", "g4_softcap_f32", "g4_softcap_bf16",
        "g4_qk_norm_rope_kv_d256_bf16", "g4_qk_norm_rope_kv_d512_bf16",
        "g4_qk_norm_rope_kv_d256_fp8", "g4_qk_norm_rope_kv_d512_fp8",
        "g4_attn_prefill_d256_bf16", "g4_attn_prefill_d512_bf16",
        "g4_attn_prefill_d256_fp8", "g4_attn_prefill_d512_fp8",
        "g4_attn_decode_d256_bf16", "g4_attn_decode_d512_bf16",
        "g4_attn_decode_d256_fp8", "g4_attn_decode_d512_fp8",
        "g4_attn_decode_reduce", "g4_step_inc_i32",
        "g4_argmax_bf16", "g4_argmax_f32", "g4_kv_copy_ring", "g4_slice_last_bf16",
        "g4_bf16_gemv_m1",
    };
    CUmodule mod = NULL;
    CUresult r = st->cu.cuModuleLoadDataEx(&mod, RT_NVFP4_PTX, 0, NULL, NULL);
    if (r != CUDA_SUCCESS) {
        RT_NVFP4_ERR("ERR_CUDA", "NVFP4 PTX module load failed: %d", r);
        return false;
    }
    for (int i = 0; i < RT_NVFP4_NFNS; ++i) {
        CUfunction fn = NULL;
        r = st->cu.cuModuleGetFunction(&fn, mod, names[i]);
        if (r != CUDA_SUCCESS) {
            st->cu.cuModuleUnload(mod);
            RT_NVFP4_ERR("ERR_CUDA", "NVFP4 kernel %s missing: %d", names[i], r);
            return false;
        }
        st->cu.nvfp4_fn[i] = fn;
    }
    if (!st->cu.cuFuncSetAttribute) {
        st->cu.cuModuleUnload(mod);
        RT_NVFP4_ERR("ERR_CUDA", "NVFP4 FA2 prefill requires cuFuncSetAttribute");
        return false;
    }
    if (st->cu.cuFuncSetAttribute(st->cu.nvfp4_fn[RT_NVFP4_FN_PREFILL_D256_BF16],
                                  CU_FUNC_ATTRIBUTE_MAX_DYNAMIC_SHARED_SIZE_BYTES, 50688) != CUDA_SUCCESS ||
        st->cu.cuFuncSetAttribute(st->cu.nvfp4_fn[RT_NVFP4_FN_PREFILL_D512_BF16],
                                  CU_FUNC_ATTRIBUTE_MAX_DYNAMIC_SHARED_SIZE_BYTES, 74752) != CUDA_SUCCESS) {
        st->cu.cuModuleUnload(mod);
        RT_NVFP4_ERR("ERR_CUDA", "NVFP4 FA2 cuFuncSetAttribute failed");
        return false;
    }
    (void)st->cu.cuFuncSetAttribute(st->cu.nvfp4_fn[RT_NVFP4_FN_PREFILL_D256_BF16],
                                    CU_FUNC_ATTRIBUTE_PREFERRED_SHARED_MEMORY_CARVEOUT, 100);
    (void)st->cu.cuFuncSetAttribute(st->cu.nvfp4_fn[RT_NVFP4_FN_PREFILL_D512_BF16],
                                    CU_FUNC_ATTRIBUTE_PREFERRED_SHARED_MEMORY_CARVEOUT, 100);
    st->cu.nvfp4_mod = mod;
    return true;
#endif
}

static bool rt_nvfp4_ensure_aux(RtState *st, char *errcode, char *errbuf, size_t errsz) {
    if (st->cu.nvfp4_aux_stream && st->cu.nvfp4_deq_done[0] && st->cu.nvfp4_deq_done[1] &&
        st->cu.nvfp4_gemm_done[0] && st->cu.nvfp4_gemm_done[1] &&
        st->cu.nvfp4_main_ready[0] && st->cu.nvfp4_main_ready[1]) {
        return true;
    }
    if (st->cu.is_capturing) {
        RT_NVFP4_ERR("ERR_CAPTURE", "NVFP4 aux stream is cold; call NVFP4_PREPARE before capture");
        return false;
    }
    if (!st->cu.nvfp4_aux_stream) {
        CUresult r = st->cu.cuStreamCreate(&st->cu.nvfp4_aux_stream, 1u /* CU_STREAM_NON_BLOCKING */);
        if (r != CUDA_SUCCESS) {
            RT_NVFP4_ERR("ERR_CUDA", "NVFP4 aux cuStreamCreate failed: %d", r);
            return false;
        }
    }
    for (int i = 0; i < 2; ++i) {
        if (!st->cu.nvfp4_deq_done[i]) {
            CUresult r = st->cu.cuEventCreate(&st->cu.nvfp4_deq_done[i], 2u /* CU_EVENT_DISABLE_TIMING */);
            if (r != CUDA_SUCCESS) {
                RT_NVFP4_ERR("ERR_CUDA", "NVFP4 cuEventCreate deq failed: %d", r);
                return false;
            }
            st->cu.nvfp4_deq_rec[i] = false;
        }
        if (!st->cu.nvfp4_gemm_done[i]) {
            CUresult r = st->cu.cuEventCreate(&st->cu.nvfp4_gemm_done[i], 2u /* CU_EVENT_DISABLE_TIMING */);
            if (r != CUDA_SUCCESS) {
                RT_NVFP4_ERR("ERR_CUDA", "NVFP4 cuEventCreate gemm failed: %d", r);
                return false;
            }
            st->cu.nvfp4_gemm_rec[i] = false;
        }
        if (!st->cu.nvfp4_main_ready[i]) {
            CUresult r = st->cu.cuEventCreate(&st->cu.nvfp4_main_ready[i], 2u /* CU_EVENT_DISABLE_TIMING */);
            if (r != CUDA_SUCCESS) {
                RT_NVFP4_ERR("ERR_CUDA", "NVFP4 cuEventCreate main_ready failed: %d", r);
                return false;
            }
        }
    }
    return true;
}

static bool rt_nvfp4_parse_f64(const char *s, double *out) {
    if (!s || !s[0]) return false;
    char *end = NULL;
    double v = strtod(s, &end);
    if (!end || *end != '\0' || !isfinite(v)) return false;
    *out = v;
    return true;
}

static bool rt_nvfp4_slot(RtState *st, const char *tok, bool allow_zero, RtSlot **out) {
    uint64_t h = 0;
    if (!rt_parse_u64(tok, &h)) return false;
    if (h == 0) {
        if (!allow_zero) return false;
        *out = NULL;
        return true;
    }
    RtSlot *s = rt_lookup_handle(st, h);
    if (!s || !s->dev_ptr) return false;
    *out = s;
    return true;
}

static bool rt_nvfp4_mul_u64(uint64_t a, uint64_t b, uint64_t *res) {
    return !__builtin_mul_overflow(a, b, res);
}

static bool rt_nvfp4_fits(const RtSlot *s, RtDtype dt, uint64_t need) {
    if (!s || s->dtype != dt || s->numel < 0 || (uint64_t)s->numel < need) return false;
    size_t es = rt_dtype_size(dt);
    if (es > 1u && ((uint64_t)s->dev_ptr & (uint64_t)(es - 1u)) != 0ULL) return false;
    return true;
}

static bool rt_nvfp4_overlap(const RtSlot *a, const RtSlot *b) {
    if (!a || !b) return false;
    if (a == b) return true;
    if (a->numel < 0 || b->numel < 0) return true;
    uint64_t alen = (uint64_t)(a->nbytes > a->alloc_bytes ? a->nbytes : a->alloc_bytes);
    uint64_t blen = (uint64_t)(b->nbytes > b->alloc_bytes ? b->nbytes : b->alloc_bytes);
    uint64_t an = 0, bn = 0;
    if (__builtin_mul_overflow((uint64_t)a->numel, (uint64_t)rt_dtype_size(a->dtype), &an)) return true;
    if (__builtin_mul_overflow((uint64_t)b->numel, (uint64_t)rt_dtype_size(b->dtype), &bn)) return true;
    if (an > alen) alen = an;
    if (bn > blen) blen = bn;
    if (alen == 0u || blen == 0u) return false;
    uint64_t a0 = (uint64_t)a->dev_ptr, b0 = (uint64_t)b->dev_ptr;
    uint64_t a1 = (a0 <= UINT64_MAX - alen) ? (a0 + alen) : UINT64_MAX;
    uint64_t b1 = (b0 <= UINT64_MAX - blen) ? (b0 + blen) : UINT64_MAX;
    return a0 < b1 && b0 < a1;
}

static int rt_nvfp4_launch_ex(RtState *st, int fn_idx, unsigned gx, unsigned gy, unsigned gz,
                              unsigned bx, unsigned smem_bytes, CUstream stream,
                              void **params, char *errcode, char *errbuf, size_t errsz) {
    if (gx == 0 || gy == 0 || gz == 0 || bx == 0) return 1;
    CUresult r = st->cu.cuLaunchKernel(st->cu.nvfp4_fn[fn_idx], gx, gy, gz, bx, 1u, 1u,
                                       smem_bytes, stream, params, NULL);
    if (r != CUDA_SUCCESS) {
        RT_NVFP4_ERR("ERR_CUDA", "NVFP4 kernel %d launch failed: %d", fn_idx, r);
        return -1;
    }
    st->cuda_launches++;
    return 1;
}

static int rt_nvfp4_launch(RtState *st, int fn_idx, unsigned gx, unsigned gy, unsigned bx,
                           void **params, char *errcode, char *errbuf, size_t errsz) {
    return rt_nvfp4_launch_ex(st, fn_idx, gx, gy, 1u, bx, 0u, st->cu.stream, params, errcode, errbuf, errsz);
}

static int rt_nvfp4_dequant(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *w = NULL, *s1 = NULL, *s2 = NULL, *out = NULL;
    int N = 0, K = 0;
    if (!rt_nvfp4_slot(st, a[0], false, &w) || !rt_nvfp4_slot(st, a[1], false, &s1) ||
        !rt_nvfp4_slot(st, a[2], false, &s2) || !rt_nvfp4_slot(st, a[3], false, &out) ||
        !rt_parse_int(a[4], &N) || !rt_parse_int(a[5], &K) ||
        N < 1 || K < 16 || (K & 15) != 0) {
        RT_NVFP4_ERR("ERR_INVALID_ARG", "NVFP4_DEQUANT_BF16 expects w s1 s2 out N K (K%%16==0)");
        return -1;
    }
    uint64_t nk = 0, w_bytes = 0, s1_bytes = 0;
    if (!rt_nvfp4_mul_u64((uint64_t)N, (uint64_t)K, &nk) ||
        !rt_nvfp4_mul_u64((uint64_t)N, (uint64_t)(K >> 1), &w_bytes) ||
        !rt_nvfp4_mul_u64((uint64_t)N, (uint64_t)(K >> 4), &s1_bytes) ||
        !rt_nvfp4_fits(w, DT_U8, w_bytes) || !rt_nvfp4_fits(s1, DT_U8, s1_bytes) ||
        !rt_nvfp4_fits(s2, DT_F32, 1u) || !rt_nvfp4_fits(out, DT_BF16, nk) ||
        rt_nvfp4_overlap(out, w) || rt_nvfp4_overlap(out, s1) || rt_nvfp4_overlap(out, s2) ||
        ((uint64_t)w->dev_ptr & 7u) != 0 || ((uint64_t)out->dev_ptr & 15u) != 0) {
        RT_NVFP4_ERR("ERR_INVALID_ARG", "NVFP4_DEQUANT_BF16: bad slot dtype, size, alignment or alias");
        return -1;
    }
    if (!rt_nvfp4_ensure_module(st, errcode, errbuf, errsz)) return -1;
    uint64_t gx64 = (s1_bytes + 255ULL) / 256ULL;
    if (gx64 > 0x7FFFFFFFULL) { RT_NVFP4_ERR("ERR_INVALID_ARG", "NVFP4_DEQUANT_BF16: grid overflow"); return -1; }
    CUdeviceptr pw = w->dev_ptr, ps1 = s1->dev_ptr, ps2 = s2->dev_ptr, po = out->dev_ptr;
    uint32_t un = (uint32_t)N, uk = (uint32_t)K;
    void *params[] = {&pw, &ps1, &ps2, &po, &un, &uk};
    return rt_nvfp4_launch(st, RT_NVFP4_FN_DEQUANT, (unsigned)gx64, 1u, 256u, params, errcode, errbuf, errsz);
}

static int rt_nvfp4_matmul(RtState *st, bool allow_gemm, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *x = NULL, *w = NULL, *s1 = NULL, *s2 = NULL, *res = NULL, *out = NULL;
    int M = 0, N = 0, K = 0;
    if (!rt_nvfp4_slot(st, a[0], false, &x) || !rt_nvfp4_slot(st, a[1], false, &w) ||
        !rt_nvfp4_slot(st, a[2], false, &s1) || !rt_nvfp4_slot(st, a[3], false, &s2) ||
        !rt_nvfp4_slot(st, a[4], true, &res) || !rt_nvfp4_slot(st, a[5], false, &out) ||
        !rt_parse_int(a[6], &M) || !rt_parse_int(a[7], &N) || !rt_parse_int(a[8], &K) ||
        M < 1 || M > (allow_gemm ? 64 : 8) || N < 1 || K < 16 || (K & 15) != 0) {
        RT_NVFP4_ERR("ERR_INVALID_ARG", "NVFP4_%s_BF16 expects x w s1 s2 res|0 out M N K",
                     allow_gemm ? "GEMM" : "GEMV");
        return -1;
    }
    if (M > 8 && ((K & 63) != 0 || (N & 7) != 0)) {
        RT_NVFP4_ERR("ERR_INVALID_ARG", "NVFP4_GEMM_BF16 for M>8 requires N%%8==0 and K%%64==0");
        return -1;
    }
    uint64_t mk = 0, mn = 0, w_bytes = 0, s1_bytes = 0;
    if (!rt_nvfp4_mul_u64((uint64_t)M, (uint64_t)K, &mk) ||
        !rt_nvfp4_mul_u64((uint64_t)M, (uint64_t)N, &mn) ||
        !rt_nvfp4_mul_u64((uint64_t)N, (uint64_t)(K >> 1), &w_bytes) ||
        !rt_nvfp4_mul_u64((uint64_t)N, (uint64_t)(K >> 4), &s1_bytes) ||
        !rt_nvfp4_fits(x, DT_BF16, mk) || !rt_nvfp4_fits(w, DT_U8, w_bytes) ||
        !rt_nvfp4_fits(s1, DT_U8, s1_bytes) || !rt_nvfp4_fits(s2, DT_F32, 1u) ||
        !rt_nvfp4_fits(out, DT_BF16, mn) || (res && !rt_nvfp4_fits(res, DT_BF16, mn)) ||
        rt_nvfp4_overlap(out, x) || rt_nvfp4_overlap(out, w) ||
        rt_nvfp4_overlap(out, s1) || rt_nvfp4_overlap(out, s2) ||
        (res && res != out && rt_nvfp4_overlap(out, res)) ||
        ((uint64_t)x->dev_ptr & 15u) != 0 || ((uint64_t)w->dev_ptr & 7u) != 0 ||
        (M > 8 && ((uint64_t)s1->dev_ptr & 3u) != 0)) {
        RT_NVFP4_ERR("ERR_INVALID_ARG", "NVFP4 matmul: bad slot dtype, size, alignment or alias");
        return -1;
    }
    if (!rt_nvfp4_ensure_module(st, errcode, errbuf, errsz)) return -1;
    CUdeviceptr px = x->dev_ptr, pw = w->dev_ptr, ps1 = s1->dev_ptr, ps2 = s2->dev_ptr;
    CUdeviceptr pr = res ? res->dev_ptr : (CUdeviceptr)0;
    CUdeviceptr po = out->dev_ptr;
    uint32_t um = (uint32_t)M, un = (uint32_t)N, uk = (uint32_t)K;
    if (M == 1) {
        int fast_rc = rt_fp4_try_gemv_m1_fast(st, px, pw, ps1, ps2, pr, po, un, uk, errcode, errbuf, errsz);
        if (fast_rc != 0) return fast_rc;
        unsigned gx = (unsigned)(((uint64_t)N + 3ULL) / 4ULL);
        void *params[] = {&px, &pw, &ps1, &ps2, &pr, &po, &un, &uk};
        return rt_nvfp4_launch(st, RT_NVFP4_FN_GEMV_M1, gx, 1u, 128u, params, errcode, errbuf, errsz);
    }
    if (M <= 4) {
        unsigned gx = (unsigned)(((uint64_t)N + 3ULL) / 4ULL);
        void *params[] = {&px, &pw, &ps1, &ps2, &pr, &po, &um, &un, &uk};
        return rt_nvfp4_launch(st, RT_NVFP4_FN_GEMV_M4, gx, 1u, 128u, params, errcode, errbuf, errsz);
    }
    if (M <= 8 && (!allow_gemm || (K & 63) != 0 || (N & 7) != 0 || ((uint64_t)s1->dev_ptr & 3u) != 0)) {
        unsigned gx = (unsigned)(((uint64_t)N + 3ULL) / 4ULL);
        void *params[] = {&px, &pw, &ps1, &ps2, &pr, &po, &um, &un, &uk};
        return rt_nvfp4_launch(st, RT_NVFP4_FN_GEMV_M8, gx, 1u, 128u, params, errcode, errbuf, errsz);
    }
    int use_bn8 = (N < 10240 && K >= 1024 && (K & 255) == 0);
    int fn_idx = use_bn8
                 ? ((M <= 16) ? RT_NVFP4_FN_GEMM_M16_BN8
                              : (M <= 32 ? RT_NVFP4_FN_GEMM_M32_BN8 : RT_NVFP4_FN_GEMM_M64_BN8))
                 : ((M <= 16) ? RT_NVFP4_FN_GEMM_M16
                              : (M <= 32 ? RT_NVFP4_FN_GEMM_M32 : RT_NVFP4_FN_GEMM_M64));
    uint32_t bm = (M <= 16) ? 16u : (M <= 32 ? 32u : 64u);
    unsigned gx = use_bn8 ? (unsigned)(((uint64_t)N + 7ULL) / 8ULL)
                          : (unsigned)(((uint64_t)N + 31ULL) / 32ULL);
    unsigned gy = (unsigned)(((uint64_t)M + bm - 1ULL) / bm);
    void *params[] = {&px, &pw, &ps1, &ps2, &pr, &po, &um, &un, &uk};
    return rt_nvfp4_launch(st, fn_idx, gx, gy, 128u, params, errcode, errbuf, errsz);
}

static int rt_g4_embed_scale(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *ids = NULL, *emb = NULL, *out = NULL;
    int M = 0, H = 0;
    double sc_d = 0.0;
    if (!rt_nvfp4_slot(st, a[0], false, &ids) || !rt_nvfp4_slot(st, a[1], false, &emb) ||
        !rt_nvfp4_slot(st, a[2], false, &out) || !rt_parse_int(a[3], &M) || !rt_parse_int(a[4], &H) ||
        !rt_nvfp4_parse_f64(a[5], &sc_d) || !isfinite(sc_d) || !isfinite((float)sc_d) ||
        M < 1 || M > 65535 || H < 1) {
        RT_NVFP4_ERR("ERR_INVALID_ARG", "G4_EMBED_SCALE expects ids emb out M H scale");
        return -1;
    }
    uint64_t mh = 0;
    if (!rt_nvfp4_mul_u64((uint64_t)M, (uint64_t)H, &mh) ||
        !rt_nvfp4_fits(ids, DT_I32, (uint64_t)M) || emb->dtype != DT_BF16 ||
        emb->numel < (int64_t)H || (uint64_t)emb->numel % (uint64_t)H != 0 ||
        ((uint64_t)emb->dev_ptr & 1ULL) != 0ULL ||
        !rt_nvfp4_fits(out, DT_BF16, mh) || rt_nvfp4_overlap(out, ids) || rt_nvfp4_overlap(out, emb) ||
        (((H & 7) == 0) && ((((uint64_t)emb->dev_ptr & 15ULL) != 0ULL) ||
                            (((uint64_t)out->dev_ptr & 15ULL) != 0ULL)))) {
        RT_NVFP4_ERR("ERR_INVALID_ARG", "G4_EMBED_SCALE: bad slot dtype, size, alignment or alias");
        return -1;
    }
    uint64_t vocab64 = (uint64_t)emb->numel / (uint64_t)H;
    if (vocab64 > 0x7FFFFFFFULL) { RT_NVFP4_ERR("ERR_INVALID_ARG", "G4_EMBED_SCALE: vocab too large"); return -1; }
    if (!rt_nvfp4_ensure_module(st, errcode, errbuf, errsz)) return -1;
    CUdeviceptr pi = ids->dev_ptr, pe = emb->dev_ptr, po = out->dev_ptr;
    uint32_t um = (uint32_t)M, uh = (uint32_t)H, uv = (uint32_t)vocab64;
    float sc = (float)sc_d;
    unsigned gx = (unsigned)((((uint64_t)H + 7ULL) / 8ULL + 255ULL) / 256ULL);
    void *params[] = {&pi, &pe, &po, &um, &uh, &uv, &sc};
    return rt_nvfp4_launch(st, RT_NVFP4_FN_EMBED_SCALE, gx, (unsigned)M, 256u, params, errcode, errbuf, errsz);
}

static int rt_g4_rmsnorm(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *x = NULL, *w = NULL, *out = NULL;
    int M = 0, D = 0;
    double eps_d = 0.0;
    if (!rt_nvfp4_slot(st, a[0], false, &x) || !rt_nvfp4_slot(st, a[1], true, &w) ||
        !rt_nvfp4_slot(st, a[2], false, &out) || !rt_parse_int(a[3], &M) || !rt_parse_int(a[4], &D) ||
        !rt_nvfp4_parse_f64(a[5], &eps_d) || !isfinite(eps_d) || eps_d <= 0.0 ||
        !isfinite((float)eps_d) || (float)eps_d <= 0.0f || M < 1 || D < 1) {
        RT_NVFP4_ERR("ERR_INVALID_ARG", "G4_RMSNORM expects x w|0 out M D eps");
        return -1;
    }
    uint64_t md = 0;
    if (!rt_nvfp4_mul_u64((uint64_t)M, (uint64_t)D, &md) ||
        !rt_nvfp4_fits(x, DT_BF16, md) || !rt_nvfp4_fits(out, DT_BF16, md) ||
        (w && !rt_nvfp4_fits(w, DT_BF16, (uint64_t)D)) ||
        (out != x && rt_nvfp4_overlap(out, x)) || (w && rt_nvfp4_overlap(out, w))) {
        RT_NVFP4_ERR("ERR_INVALID_ARG", "G4_RMSNORM: bad slot dtype, size or alias");
        return -1;
    }
    if (!rt_nvfp4_ensure_module(st, errcode, errbuf, errsz)) return -1;
    CUdeviceptr px = x->dev_ptr, pw = w ? w->dev_ptr : (CUdeviceptr)0, po = out->dev_ptr;
    uint32_t um = (uint32_t)M, ud = (uint32_t)D;
    float eps = (float)eps_d;
    void *params[] = {&px, &pw, &po, &um, &ud, &eps};
    return rt_nvfp4_launch(st, RT_NVFP4_FN_RMSNORM, (unsigned)M, 1u, 256u, params, errcode, errbuf, errsz);
}

static int rt_g4_post_norm_res(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *x = NULL, *w = NULL, *res = NULL, *ls = NULL, *out = NULL;
    int M = 0, D = 0;
    double eps_d = 0.0;
    if (!rt_nvfp4_slot(st, a[0], false, &x) || !rt_nvfp4_slot(st, a[1], false, &w) ||
        !rt_nvfp4_slot(st, a[2], false, &res) || !rt_nvfp4_slot(st, a[3], true, &ls) ||
        !rt_nvfp4_slot(st, a[4], false, &out) || !rt_parse_int(a[5], &M) || !rt_parse_int(a[6], &D) ||
        !rt_nvfp4_parse_f64(a[7], &eps_d) || !isfinite(eps_d) || eps_d <= 0.0 ||
        !isfinite((float)eps_d) || (float)eps_d <= 0.0f || M < 1 || D < 1) {
        RT_NVFP4_ERR("ERR_INVALID_ARG", "G4_POST_NORM_RES expects x w res ls|0 out M D eps");
        return -1;
    }
    uint64_t md = 0;
    if (!rt_nvfp4_mul_u64((uint64_t)M, (uint64_t)D, &md) ||
        !rt_nvfp4_fits(x, DT_BF16, md) || !rt_nvfp4_fits(w, DT_BF16, (uint64_t)D) ||
        !rt_nvfp4_fits(res, DT_BF16, md) || !rt_nvfp4_fits(out, DT_BF16, md) ||
        (ls && !rt_nvfp4_fits(ls, DT_BF16, 1u)) ||
        rt_nvfp4_overlap(out, x) || rt_nvfp4_overlap(out, w) ||
        (res != out && rt_nvfp4_overlap(out, res)) || (ls && rt_nvfp4_overlap(out, ls))) {
        RT_NVFP4_ERR("ERR_INVALID_ARG", "G4_POST_NORM_RES: bad slot dtype, size or alias");
        return -1;
    }
    if (!rt_nvfp4_ensure_module(st, errcode, errbuf, errsz)) return -1;
    CUdeviceptr px = x->dev_ptr, pw = w->dev_ptr, pr = res->dev_ptr;
    CUdeviceptr pls = ls ? ls->dev_ptr : (CUdeviceptr)0, po = out->dev_ptr;
    uint32_t um = (uint32_t)M, ud = (uint32_t)D;
    float eps = (float)eps_d;
    void *params[] = {&px, &pw, &pr, &pls, &po, &um, &ud, &eps};
    return rt_nvfp4_launch(st, RT_NVFP4_FN_POST_NORM_RES, (unsigned)M, 1u, 256u, params, errcode, errbuf, errsz);
}

static int rt_g4_geglu(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *gate = NULL, *up = NULL, *out = NULL;
    int M = 0, I = 0;
    if (!rt_nvfp4_slot(st, a[0], false, &gate) || !rt_nvfp4_slot(st, a[1], false, &up) ||
        !rt_nvfp4_slot(st, a[2], false, &out) || !rt_parse_int(a[3], &M) || !rt_parse_int(a[4], &I) ||
        M < 1 || I < 1) {
        RT_NVFP4_ERR("ERR_INVALID_ARG", "G4_GEGLU expects gate up out M I");
        return -1;
    }
    uint64_t n = 0;
    if (!rt_nvfp4_mul_u64((uint64_t)M, (uint64_t)I, &n) ||
        !rt_nvfp4_fits(gate, DT_BF16, n) || !rt_nvfp4_fits(up, DT_BF16, n) || !rt_nvfp4_fits(out, DT_BF16, n) ||
        (out != gate && rt_nvfp4_overlap(out, gate)) || (out != up && rt_nvfp4_overlap(out, up)) ||
        (n >= 2ULL && ((((uint64_t)gate->dev_ptr & 3ULL) != 0ULL) ||
                       (((uint64_t)up->dev_ptr & 3ULL) != 0ULL) ||
                       (((uint64_t)out->dev_ptr & 3ULL) != 0ULL)))) {
        RT_NVFP4_ERR("ERR_INVALID_ARG", "G4_GEGLU: bad slot dtype, size, alignment or alias");
        return -1;
    }
    if (!rt_nvfp4_ensure_module(st, errcode, errbuf, errsz)) return -1;
    uint64_t vec_n = (((n & 7ULL) == 0ULL) && (((uint64_t)gate->dev_ptr & 15ULL) == 0ULL) && (((uint64_t)up->dev_ptr & 15ULL) == 0ULL) && (((uint64_t)out->dev_ptr & 15ULL) == 0ULL)) ? (n >> 3) : ((n + 1ULL) >> 1);
    uint64_t gx64 = (vec_n + 255ULL) / 256ULL;
    if (gx64 > 0x7FFFFFFFULL) { RT_NVFP4_ERR("ERR_INVALID_ARG", "G4_GEGLU: grid overflow"); return -1; }
    CUdeviceptr pg = gate->dev_ptr, pu = up->dev_ptr, po = out->dev_ptr;
    void *params[] = {&pg, &pu, &po, &n};
    return rt_nvfp4_launch(st, RT_NVFP4_FN_GEGLU, (unsigned)gx64, 1u, 256u, params, errcode, errbuf, errsz);
}

static int rt_g4_softcap(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *logits = NULL, *out = NULL;
    int M = 0, V = 0;
    double cap_d = 0.0;
    if (!rt_nvfp4_slot(st, a[0], false, &logits) || !rt_nvfp4_slot(st, a[1], false, &out) ||
        !rt_parse_int(a[2], &M) || !rt_parse_int(a[3], &V) ||
        !rt_nvfp4_parse_f64(a[4], &cap_d) || !isfinite(cap_d) || cap_d <= 0.0 ||
        !isfinite((float)cap_d) || (float)cap_d <= 0.0f || M < 1 || V < 1) {
        RT_NVFP4_ERR("ERR_INVALID_ARG", "G4_SOFTCAP expects logits out M V cap");
        return -1;
    }
    uint64_t n = 0;
    if (!rt_nvfp4_mul_u64((uint64_t)M, (uint64_t)V, &n) ||
        (logits->dtype != DT_BF16 && logits->dtype != DT_F32) ||
        (out->dtype != DT_BF16 && out->dtype != DT_F32) ||
        (logits->dtype == DT_F32 && out->dtype == DT_BF16) ||
        !rt_nvfp4_fits(logits, logits->dtype, n) || !rt_nvfp4_fits(out, out->dtype, n) ||
        (out != logits && rt_nvfp4_overlap(out, logits))) {
        RT_NVFP4_ERR("ERR_INVALID_ARG", "G4_SOFTCAP: bad slot dtype, size or alias");
        return -1;
    }
    if (!rt_nvfp4_ensure_module(st, errcode, errbuf, errsz)) return -1;
    uint64_t gx64 = (n + 255ULL) / 256ULL;
    if (gx64 > 0x7FFFFFFFULL) { RT_NVFP4_ERR("ERR_INVALID_ARG", "G4_SOFTCAP: grid overflow"); return -1; }
    int fn_idx = (logits->dtype == DT_F32) ? RT_NVFP4_FN_SOFTCAP_F32
                 : (out->dtype == DT_F32 ? RT_NVFP4_FN_SOFTCAP_BF16_F32 : RT_NVFP4_FN_SOFTCAP_BF16);
    CUdeviceptr pl = logits->dev_ptr, po = out->dev_ptr;
    float cap = (float)cap_d;
    void *params[] = {&pl, &po, &n, &cap};
    return rt_nvfp4_launch(st, fn_idx, (unsigned)gx64, 1u, 256u, params, errcode, errbuf, errsz);
}

static uint16_t rt_nvfp4_f32_to_bf16_host(float f) {
    uint32_t u = 0;
    memcpy(&u, &f, 4);
    if ((u & 0x7FFFFFFFu) > 0x7F800000u) return (uint16_t)((u >> 16) | 0x0040u);
    uint32_t lsb = (u >> 16) & 1u;
    uint32_t bias = 0x7FFFu + lsb;
    return (uint16_t)((u + bias) >> 16);
}

static int rt_g4_rope_table(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *cos_s = NULL, *sin_s = NULL;
    int max_pos = 0, D = 0;
    double theta = 0.0, partial = 0.0;
    if (st->cu.is_capturing) {
        RT_NVFP4_ERR("ERR_CAPTURE", "G4_ROPE_TABLE is synchronous; build tables before CUDA Graph capture");
        return -1;
    }
    if (!rt_nvfp4_slot(st, a[0], false, &cos_s) || !rt_nvfp4_slot(st, a[1], false, &sin_s) ||
        !rt_parse_int(a[2], &max_pos) || !rt_parse_int(a[3], &D) ||
        !rt_nvfp4_parse_f64(a[4], &theta) || !rt_nvfp4_parse_f64(a[5], &partial) ||
        !isfinite(theta) || theta <= 0.0 || !isfinite(partial) || partial <= 0.0 || partial > 1.0 ||
        max_pos < 1 || max_pos > 262144 || D < 2 || (D & 1) != 0 || D > 2048) {
        RT_NVFP4_ERR("ERR_INVALID_ARG", "G4_ROPE_TABLE expects cos sin max_pos head_dim theta partial");
        return -1;
    }
    uint64_t ne = 0;
    if (!rt_nvfp4_mul_u64((uint64_t)max_pos, (uint64_t)D, &ne) ||
        !rt_nvfp4_fits(cos_s, DT_BF16, ne) || !rt_nvfp4_fits(sin_s, DT_BF16, ne) ||
        rt_nvfp4_overlap(cos_s, sin_s)) {
        RT_NVFP4_ERR("ERR_INVALID_ARG", "G4_ROPE_TABLE: bad bf16 table slots");
        return -1;
    }
    int half = D / 2;
    int rope_angles = (int)(partial * (double)D * 0.5);
    if (rope_angles < 0) rope_angles = 0;
    if (rope_angles > half) rope_angles = half;
    double *inv = (double *)malloc((size_t)half * sizeof(double));
    uint16_t *hc = (uint16_t *)malloc((size_t)ne * sizeof(uint16_t));
    uint16_t *hs = (uint16_t *)malloc((size_t)ne * sizeof(uint16_t));
    if (!inv || !hc || !hs) {
        free(inv); free(hc); free(hs);
        RT_NVFP4_ERR("ERR_OOM", "G4_ROPE_TABLE: host allocation failed");
        return -1;
    }
    for (int i = 0; i < half; ++i) {
        inv[i] = (i < rope_angles) ? (1.0 / pow(theta, (double)(2 * i) / (double)D)) : 0.0;
    }
    for (int p = 0; p < max_pos; ++p) {
        size_t base = (size_t)p * (size_t)D;
        for (int i = 0; i < half; ++i) {
            double ang = (double)p * inv[i];
            uint16_t cv = rt_nvfp4_f32_to_bf16_host((float)cos(ang));
            uint16_t sv = rt_nvfp4_f32_to_bf16_host((float)sin(ang));
            hc[base + (size_t)i] = cv;
            hc[base + (size_t)(i + half)] = cv;
            hs[base + (size_t)i] = sv;
            hs[base + (size_t)(i + half)] = sv;
        }
    }
    CUresult r1 = st->cu.cuMemcpyHtoD_v2(cos_s->dev_ptr, hc, (size_t)ne * sizeof(uint16_t));
    CUresult r2 = (r1 == CUDA_SUCCESS) ? st->cu.cuMemcpyHtoD_v2(sin_s->dev_ptr, hs, (size_t)ne * sizeof(uint16_t)) : r1;
    free(inv); free(hc); free(hs);
    if (r2 != CUDA_SUCCESS) {
        RT_NVFP4_ERR("ERR_CUDA", "G4_ROPE_TABLE HtoD copy failed: %d", r2);
        return -1;
    }
    return 1;
}

static int rt_g4_qk_norm_rope_kv(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *qkv = NULL, *q_out = NULL, *qn = NULL, *kn = NULL, *ct = NULL, *st_tab = NULL;
    RtSlot *kc = NULL, *vc = NULL, *pb = NULL;
    int B = 0, S = 0, Hq = 0, Hkv = 0, D = 0, q_off = 0, k_off = 0, v_off = 0;
    int qkv_stride = 0, kv_cap = 0, kv_fp8 = 0;
    double eps_d = 0.0;
    if (!rt_nvfp4_slot(st, a[0], false, &qkv) || !rt_nvfp4_slot(st, a[1], false, &q_out) ||
        !rt_nvfp4_slot(st, a[2], false, &qn) || !rt_nvfp4_slot(st, a[3], false, &kn) ||
        !rt_nvfp4_slot(st, a[4], false, &ct) || !rt_nvfp4_slot(st, a[5], false, &st_tab) ||
        !rt_nvfp4_slot(st, a[6], false, &kc) || !rt_nvfp4_slot(st, a[7], false, &vc) ||
        !rt_nvfp4_slot(st, a[8], true, &pb) ||
        !rt_parse_int(a[9], &B) || !rt_parse_int(a[10], &S) || !rt_parse_int(a[11], &Hq) ||
        !rt_parse_int(a[12], &Hkv) || !rt_parse_int(a[13], &D) || !rt_parse_int(a[14], &q_off) ||
        !rt_parse_int(a[15], &k_off) || !rt_parse_int(a[16], &v_off) || !rt_parse_int(a[17], &qkv_stride) ||
        !rt_parse_int(a[18], &kv_cap) || !rt_parse_int(a[19], &kv_fp8) || !rt_nvfp4_parse_f64(a[20], &eps_d) ||
        !isfinite(eps_d) || eps_d <= 0.0 || !isfinite((float)eps_d) || (float)eps_d <= 0.0f ||
        B < 1 || S < 1 || Hq < 1 || Hkv < 1 || (Hq % Hkv) != 0 ||
        (D != 256 && D != 512) || q_off < 0 || k_off < 0 || v_off < 0 || kv_cap < 1 ||
        (kv_fp8 != 0 && kv_fp8 != 1) || qkv_stride < D) {
        RT_NVFP4_ERR("ERR_INVALID_ARG", "G4_QK_NORM_ROPE_KV: invalid arguments");
        return -1;
    }
    uint64_t bs = 0, qkv_need = 0, q_need = 0, kv_need = 0, q_end = 0, k_end = 0, v_end = 0;
    uint64_t hqd = 0, hkvd = 0, bhkv = 0, bhkv_c = 0;
    if (!rt_nvfp4_mul_u64((uint64_t)B, (uint64_t)S, &bs) ||
        !rt_nvfp4_mul_u64(bs, (uint64_t)qkv_stride, &qkv_need) ||
        !rt_nvfp4_mul_u64((uint64_t)Hq, (uint64_t)D, &hqd) ||
        !rt_nvfp4_mul_u64((uint64_t)Hkv, (uint64_t)D, &hkvd) ||
        !rt_nvfp4_mul_u64(bs, hqd, &q_need) ||
        !rt_nvfp4_mul_u64((uint64_t)B, (uint64_t)Hkv, &bhkv) ||
        !rt_nvfp4_mul_u64(bhkv, (uint64_t)kv_cap, &bhkv_c) ||
        !rt_nvfp4_mul_u64(bhkv_c, (uint64_t)D, &kv_need)) {
        RT_NVFP4_ERR("ERR_INVALID_ARG", "G4_QK_NORM_ROPE_KV: dimension overflow");
        return -1;
    }
    q_end = (uint64_t)q_off + hqd;
    k_end = (uint64_t)k_off + hkvd;
    v_end = (uint64_t)v_off + hkvd;
    RtDtype kv_dt = kv_fp8 ? DT_U8 : DT_BF16;
    if (q_end > (uint64_t)qkv_stride || k_end > (uint64_t)qkv_stride || v_end > (uint64_t)qkv_stride ||
        !rt_nvfp4_fits(qkv, DT_BF16, qkv_need) || !rt_nvfp4_fits(q_out, DT_BF16, q_need) ||
        !rt_nvfp4_fits(qn, DT_BF16, (uint64_t)D) || !rt_nvfp4_fits(kn, DT_BF16, (uint64_t)D) ||
        ct->dtype != DT_BF16 || st_tab->dtype != DT_BF16 ||
        ct->numel < (int64_t)D || st_tab->numel < (int64_t)D || ct->numel != st_tab->numel ||
        ((uint64_t)ct->numel % (uint64_t)D) != 0 ||
        ((uint64_t)ct->numel / (uint64_t)D) > 0xFFFFFFFFULL ||
        (((uint64_t)ct->dev_ptr & 1ULL) != 0ULL) || (((uint64_t)st_tab->dev_ptr & 1ULL) != 0ULL) ||
        !rt_nvfp4_fits(kc, kv_dt, kv_need) || !rt_nvfp4_fits(vc, kv_dt, kv_need) ||
        (pb && !rt_nvfp4_fits(pb, DT_I32, (uint64_t)B)) ||
        rt_nvfp4_overlap(q_out, qkv) || rt_nvfp4_overlap(kc, vc) ||
        rt_nvfp4_overlap(q_out, kc) || rt_nvfp4_overlap(q_out, vc) ||
        rt_nvfp4_overlap(kc, qkv) || rt_nvfp4_overlap(vc, qkv) ||
        rt_nvfp4_overlap(q_out, qn) || rt_nvfp4_overlap(q_out, kn) ||
        rt_nvfp4_overlap(q_out, ct) || rt_nvfp4_overlap(q_out, st_tab) || rt_nvfp4_overlap(q_out, pb) ||
        rt_nvfp4_overlap(kc, qn) || rt_nvfp4_overlap(kc, kn) ||
        rt_nvfp4_overlap(kc, ct) || rt_nvfp4_overlap(kc, st_tab) || rt_nvfp4_overlap(kc, pb) ||
        rt_nvfp4_overlap(vc, qn) || rt_nvfp4_overlap(vc, kn) ||
        rt_nvfp4_overlap(vc, ct) || rt_nvfp4_overlap(vc, st_tab) || rt_nvfp4_overlap(vc, pb)) {
        RT_NVFP4_ERR("ERR_INVALID_ARG", "G4_QK_NORM_ROPE_KV: bad slot dtype, size or alias");
        return -1;
    }
    if (bs > 0x7FFFFFFFULL || ((uint64_t)Hq + (uint64_t)Hkv) > 65535ULL) {
        RT_NVFP4_ERR("ERR_INVALID_ARG", "G4_QK_NORM_ROPE_KV: grid overflow");
        return -1;
    }
    if (!rt_nvfp4_ensure_module(st, errcode, errbuf, errsz)) return -1;
    uint32_t max_pos = (uint32_t)((uint64_t)ct->numel / (uint64_t)D);
    int fn_idx = (D == 256) ? (kv_fp8 ? RT_NVFP4_FN_QK_D256_FP8 : RT_NVFP4_FN_QK_D256_BF16)
                            : (kv_fp8 ? RT_NVFP4_FN_QK_D512_FP8 : RT_NVFP4_FN_QK_D512_BF16);
    CUdeviceptr pqkv = qkv->dev_ptr, pqo = q_out->dev_ptr, pqn = qn->dev_ptr, pkn = kn->dev_ptr;
    CUdeviceptr pct = ct->dev_ptr, pst = st_tab->dev_ptr, pkc = kc->dev_ptr, pvc = vc->dev_ptr;
    CUdeviceptr ppb = pb ? pb->dev_ptr : (CUdeviceptr)0;
    uint32_t uB = (uint32_t)B, uS = (uint32_t)S, uHq = (uint32_t)Hq, uHkv = (uint32_t)Hkv;
    uint32_t uqo = (uint32_t)q_off, uko = (uint32_t)k_off, uvo = (uint32_t)v_off;
    uint32_t uqs = (uint32_t)qkv_stride, ucap = (uint32_t)kv_cap;
    float eps = (float)eps_d;
    void *params[] = {&pqkv, &pqo, &pqn, &pkn, &pct, &pst, &pkc, &pvc, &ppb,
                      &uB, &uS, &uHq, &uHkv, &uqo, &uko, &uvo, &uqs, &ucap, &max_pos, &eps};
    return rt_nvfp4_launch(st, fn_idx, (unsigned)bs, (unsigned)(Hq + Hkv), 32u, params, errcode, errbuf, errsz);
}

static int rt_g4_attn_prefill(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *q = NULL, *kc = NULL, *vc = NULL, *out = NULL;
    int B = 0, S = 0, Hq = 0, Hkv = 0, D = 0, kv_cap = 0, window = 0, kv_fp8 = 0;
    double scale_d = 0.0;
    if (!rt_nvfp4_slot(st, a[0], false, &q) || !rt_nvfp4_slot(st, a[1], false, &kc) ||
        !rt_nvfp4_slot(st, a[2], false, &vc) || !rt_nvfp4_slot(st, a[3], false, &out) ||
        !rt_parse_int(a[4], &B) || !rt_parse_int(a[5], &S) || !rt_parse_int(a[6], &Hq) ||
        !rt_parse_int(a[7], &Hkv) || !rt_parse_int(a[8], &D) || !rt_parse_int(a[9], &kv_cap) ||
        !rt_parse_int(a[10], &window) || !rt_parse_int(a[11], &kv_fp8) || !rt_nvfp4_parse_f64(a[12], &scale_d) ||
        !isfinite(scale_d) || !isfinite((float)scale_d) || B < 1 || S < 1 || Hq < 1 || Hkv < 1 || (Hq % Hkv) != 0 ||
        (D != 256 && D != 512) || kv_cap < 1 || window < 0 || (kv_fp8 != 0 && kv_fp8 != 1)) {
        RT_NVFP4_ERR("ERR_INVALID_ARG", "G4_ATTN_PREFILL: invalid arguments");
        return -1;
    }
    if (kv_cap < S) {
        RT_NVFP4_ERR("ERR_INVALID_ARG", "G4_ATTN_PREFILL: kv_cap must be >= S");
        return -1;
    }
    uint64_t bs = 0, hqd = 0, q_need = 0, bhkv = 0, bhkv_c = 0, kv_need = 0, bhq = 0;
    if (!rt_nvfp4_mul_u64((uint64_t)B, (uint64_t)S, &bs) ||
        !rt_nvfp4_mul_u64((uint64_t)Hq, (uint64_t)D, &hqd) ||
        !rt_nvfp4_mul_u64(bs, hqd, &q_need) ||
        !rt_nvfp4_mul_u64((uint64_t)B, (uint64_t)Hq, &bhq) ||
        !rt_nvfp4_mul_u64((uint64_t)B, (uint64_t)Hkv, &bhkv) ||
        !rt_nvfp4_mul_u64(bhkv, (uint64_t)kv_cap, &bhkv_c) ||
        !rt_nvfp4_mul_u64(bhkv_c, (uint64_t)D, &kv_need)) {
        RT_NVFP4_ERR("ERR_INVALID_ARG", "G4_ATTN_PREFILL: dimension overflow");
        return -1;
    }
    RtDtype kv_dt = kv_fp8 ? DT_U8 : DT_BF16;
    if (!rt_nvfp4_fits(q, DT_BF16, q_need) || !rt_nvfp4_fits(out, DT_BF16, q_need) ||
        !rt_nvfp4_fits(kc, kv_dt, kv_need) || !rt_nvfp4_fits(vc, kv_dt, kv_need) ||
        rt_nvfp4_overlap(out, q) || rt_nvfp4_overlap(out, kc) || rt_nvfp4_overlap(out, vc) ||
        bhq > 65535ULL) {
        RT_NVFP4_ERR("ERR_INVALID_ARG", "G4_ATTN_PREFILL: bad slot dtype, size or alias");
        return -1;
    }
    if (((uint64_t)q->dev_ptr & 15ULL) != 0ULL || ((uint64_t)out->dev_ptr & 15ULL) != 0ULL ||
        (!kv_fp8 && (((uint64_t)kc->dev_ptr & 15ULL) != 0ULL || ((uint64_t)vc->dev_ptr & 15ULL) != 0ULL))) {
        RT_NVFP4_ERR("ERR_INVALID_ARG", "G4_ATTN_PREFILL: q, out, and bf16 kv_cache must be 16-byte aligned");
        return -1;
    }
    if (!rt_nvfp4_ensure_module(st, errcode, errbuf, errsz)) return -1;
    int fn_idx = (D == 256) ? (kv_fp8 ? RT_NVFP4_FN_PREFILL_D256_FP8 : RT_NVFP4_FN_PREFILL_D256_BF16)
                            : (kv_fp8 ? RT_NVFP4_FN_PREFILL_D512_FP8 : RT_NVFP4_FN_PREFILL_D512_BF16);
    CUdeviceptr pq = q->dev_ptr, pkc = kc->dev_ptr, pvc = vc->dev_ptr, po = out->dev_ptr;
    uint32_t uB = (uint32_t)B, uS = (uint32_t)S, uHq = (uint32_t)Hq, uHkv = (uint32_t)Hkv;
    uint32_t ucap = (uint32_t)kv_cap, uwin = (uint32_t)window;
    float sc = (float)scale_d;
    unsigned bm_pf = (kv_fp8 == 0) ? ((D == 256) ? 64u : 32u) : 16u;
    unsigned smem_pf = (kv_fp8 == 0) ? ((D == 256) ? 50688u : 74752u) : 0u;
    unsigned gx = (unsigned)(((uint64_t)S + (uint64_t)bm_pf - 1ULL) / (uint64_t)bm_pf);
    void *params[] = {&pq, &pkc, &pvc, &po, &uB, &uS, &uHq, &uHkv, &ucap, &uwin, &sc};
    return rt_nvfp4_launch_ex(st, fn_idx, gx, (unsigned)bhq, 1u, 128u, smem_pf, st->cu.stream,
                              params, errcode, errbuf, errsz);
}

static int rt_g4_attn_decode(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *q = NULL, *kc = NULL, *vc = NULL, *pb = NULL, *po_s = NULL, *pml_s = NULL, *out = NULL;
    int B = 0, Hq = 0, Hkv = 0, D = 0, kv_cap = 0, window = 0, kv_fp8 = 0, splits = 0;
    double scale_d = 0.0;
    if (!rt_nvfp4_slot(st, a[0], false, &q) || !rt_nvfp4_slot(st, a[1], false, &kc) ||
        !rt_nvfp4_slot(st, a[2], false, &vc) || !rt_nvfp4_slot(st, a[3], false, &pb) ||
        !rt_nvfp4_slot(st, a[4], true, &po_s) || !rt_nvfp4_slot(st, a[5], true, &pml_s) ||
        !rt_nvfp4_slot(st, a[6], false, &out) ||
        !rt_parse_int(a[7], &B) || !rt_parse_int(a[8], &Hq) || !rt_parse_int(a[9], &Hkv) ||
        !rt_parse_int(a[10], &D) || !rt_parse_int(a[11], &kv_cap) || !rt_parse_int(a[12], &window) ||
        !rt_parse_int(a[13], &kv_fp8) || !rt_parse_int(a[14], &splits) || !rt_nvfp4_parse_f64(a[15], &scale_d) ||
        !isfinite(scale_d) || !isfinite((float)scale_d) || B < 1 || Hq < 1 || Hkv < 1 || (Hq % Hkv) != 0 || (Hq / Hkv) > 8 ||
        (D != 256 && D != 512) || kv_cap < 1 || window < 0 ||
        (kv_fp8 != 0 && kv_fp8 != 1) || splits < 1 || splits > 256) {
        RT_NVFP4_ERR("ERR_INVALID_ARG", "G4_ATTN_DECODE: invalid arguments");
        return -1;
    }
    uint64_t bhq = 0, q_need = 0, bhkv = 0, bhkv_c = 0, kv_need = 0, bhq_sp = 0, po_need = 0, pml_need = 0;
    if (!rt_nvfp4_mul_u64((uint64_t)B, (uint64_t)Hq, &bhq) ||
        !rt_nvfp4_mul_u64(bhq, (uint64_t)D, &q_need) ||
        !rt_nvfp4_mul_u64((uint64_t)B, (uint64_t)Hkv, &bhkv) ||
        !rt_nvfp4_mul_u64(bhkv, (uint64_t)kv_cap, &bhkv_c) ||
        !rt_nvfp4_mul_u64(bhkv_c, (uint64_t)D, &kv_need) ||
        !rt_nvfp4_mul_u64(bhq, (uint64_t)splits, &bhq_sp) ||
        !rt_nvfp4_mul_u64(bhq_sp, (uint64_t)D, &po_need) ||
        !rt_nvfp4_mul_u64(bhq_sp, 2ULL, &pml_need)) {
        RT_NVFP4_ERR("ERR_INVALID_ARG", "G4_ATTN_DECODE: dimension overflow");
        return -1;
    }
    RtDtype kv_dt = kv_fp8 ? DT_U8 : DT_BF16;
    if (!rt_nvfp4_fits(q, DT_BF16, q_need) || !rt_nvfp4_fits(out, DT_BF16, q_need) ||
        !rt_nvfp4_fits(kc, kv_dt, kv_need) || !rt_nvfp4_fits(vc, kv_dt, kv_need) ||
        !rt_nvfp4_fits(pb, DT_I32, (uint64_t)B) ||
        bhkv > 0x7FFFFFFFULL || bhq > 0x7FFFFFFFULL ||
        rt_nvfp4_overlap(out, q) || rt_nvfp4_overlap(out, kc) || rt_nvfp4_overlap(out, vc) ||
        rt_nvfp4_overlap(out, pb) ||
        (splits > 1 && (!po_s || !pml_s || !rt_nvfp4_fits(po_s, DT_F32, po_need) ||
                        !rt_nvfp4_fits(pml_s, DT_F32, pml_need) ||
                        rt_nvfp4_overlap(po_s, pml_s) || rt_nvfp4_overlap(po_s, out) ||
                        rt_nvfp4_overlap(pml_s, out) ||
                        rt_nvfp4_overlap(po_s, q) || rt_nvfp4_overlap(po_s, kc) ||
                        rt_nvfp4_overlap(po_s, vc) || rt_nvfp4_overlap(po_s, pb) ||
                        rt_nvfp4_overlap(pml_s, q) || rt_nvfp4_overlap(pml_s, kc) ||
                        rt_nvfp4_overlap(pml_s, vc) || rt_nvfp4_overlap(pml_s, pb)))) {
        RT_NVFP4_ERR("ERR_INVALID_ARG", "G4_ATTN_DECODE: bad slot dtype, size or alias");
        return -1;
    }
    if (((uint64_t)q->dev_ptr & 15ULL) != 0ULL || ((uint64_t)out->dev_ptr & 15ULL) != 0ULL ||
        (!kv_fp8 && (((uint64_t)kc->dev_ptr & 15ULL) != 0ULL || ((uint64_t)vc->dev_ptr & 15ULL) != 0ULL)) ||
        (kv_fp8 && (((uint64_t)kc->dev_ptr & 3ULL) != 0ULL || ((uint64_t)vc->dev_ptr & 3ULL) != 0ULL))) {
        RT_NVFP4_ERR("ERR_INVALID_ARG",
                     "G4_ATTN_DECODE: q, out, and bf16 kv_cache require 16-byte alignment; fp8 kv_cache requires 4-byte alignment");
        return -1;
    }
    if (!rt_nvfp4_ensure_module(st, errcode, errbuf, errsz)) return -1;
    int fn_idx = (D == 256) ? (kv_fp8 ? RT_NVFP4_FN_DECODE_D256_FP8 : RT_NVFP4_FN_DECODE_D256_BF16)
                            : (kv_fp8 ? RT_NVFP4_FN_DECODE_D512_FP8 : RT_NVFP4_FN_DECODE_D512_BF16);
    CUdeviceptr pq = q->dev_ptr, pkc = kc->dev_ptr, pvc = vc->dev_ptr, ppb = pb->dev_ptr;
    CUdeviceptr ppo = po_s ? po_s->dev_ptr : (CUdeviceptr)0;
    CUdeviceptr ppml = pml_s ? pml_s->dev_ptr : (CUdeviceptr)0;
    CUdeviceptr pout = out->dev_ptr;
    uint32_t uB = (uint32_t)B, uHq = (uint32_t)Hq, uHkv = (uint32_t)Hkv;
    uint32_t ucap = (uint32_t)kv_cap, uwin = (uint32_t)window, usp = (uint32_t)splits;
    float sc = (float)scale_d;
    unsigned bx = (unsigned)((Hq / Hkv) * 32);
    void *params[] = {&pq, &pkc, &pvc, &ppb, &ppo, &ppml, &pout, &uB, &uHq, &uHkv, &ucap, &uwin, &usp, &sc};
    int rc = rt_nvfp4_launch(st, fn_idx, (unsigned)bhkv, (unsigned)splits, bx, params, errcode, errbuf, errsz);
    if (rc != 1 || splits == 1) return rc;
    uint32_t uD = (uint32_t)D;
    void *rparams[] = {&ppo, &ppml, &pout, &uB, &uHq, &uD, &usp};
    return rt_nvfp4_launch(st, RT_NVFP4_FN_DECODE_REDUCE, (unsigned)bhq, 1u, 256u, rparams, errcode, errbuf, errsz);
}

static int rt_g4_step_inc(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *pb = NULL;
    int B = 0;
    if (!rt_nvfp4_slot(st, a[0], false, &pb) || !rt_parse_int(a[1], &B) || B < 1 ||
        !rt_nvfp4_fits(pb, DT_I32, (uint64_t)B)) {
        RT_NVFP4_ERR("ERR_INVALID_ARG", "G4_STEP_INC expects pos_buf B");
        return -1;
    }
    if (!rt_nvfp4_ensure_module(st, errcode, errbuf, errsz)) return -1;
    CUdeviceptr ppb = pb->dev_ptr;
    uint32_t uB = (uint32_t)B;
    unsigned gx = (unsigned)(((uint64_t)B + 63ULL) / 64ULL);
    void *params[] = {&ppb, &uB};
    return rt_nvfp4_launch(st, RT_NVFP4_FN_STEP_INC, gx, 1u, 64u, params, errcode, errbuf, errsz);
}

static int rt_g4_argmax(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *logits = NULL, *out_ids = NULL;
    int B = 0, V = 0;
    if (!rt_nvfp4_slot(st, a[0], false, &logits) || !rt_nvfp4_slot(st, a[1], false, &out_ids) ||
        !rt_parse_int(a[2], &B) || !rt_parse_int(a[3], &V) || B < 1 || V < 1) {
        RT_NVFP4_ERR("ERR_INVALID_ARG", "G4_ARGMAX expects logits out_ids B V");
        return -1;
    }
    uint64_t bv = 0;
    if (!rt_nvfp4_mul_u64((uint64_t)B, (uint64_t)V, &bv) ||
        (logits->dtype != DT_BF16 && logits->dtype != DT_F32) ||
        !rt_nvfp4_fits(logits, logits->dtype, bv) || !rt_nvfp4_fits(out_ids, DT_I32, (uint64_t)B) ||
        rt_nvfp4_overlap(logits, out_ids)) {
        RT_NVFP4_ERR("ERR_INVALID_ARG", "G4_ARGMAX: bad slot dtype, size or alias");
        return -1;
    }
    if (!rt_nvfp4_ensure_module(st, errcode, errbuf, errsz)) return -1;
    CUdeviceptr pl = logits->dev_ptr, po = out_ids->dev_ptr;
    uint32_t uB = (uint32_t)B, uV = (uint32_t)V;
    int fn_idx = (logits->dtype == DT_BF16) ? RT_NVFP4_FN_ARGMAX_BF16 : RT_NVFP4_FN_ARGMAX_F32;
    void *params[] = {&pl, &po, &uB, &uV};
    return rt_nvfp4_launch(st, fn_idx, (unsigned)B, 1u, 256u, params, errcode, errbuf, errsz);
}

static int rt_g4_kv_copy_ring(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *src = NULL, *dst = NULL;
    int B = 0, Hkv = 0, S = 0, kv_cap = 0, D = 0, kv_fp8 = 0;
    if (!rt_nvfp4_slot(st, a[0], false, &src) || !rt_nvfp4_slot(st, a[1], false, &dst) ||
        !rt_parse_int(a[2], &B) || !rt_parse_int(a[3], &Hkv) || !rt_parse_int(a[4], &S) ||
        !rt_parse_int(a[5], &kv_cap) || !rt_parse_int(a[6], &D) || !rt_parse_int(a[7], &kv_fp8) ||
        B < 1 || Hkv < 1 || S < 1 || kv_cap < 1 || (D != 256 && D != 512) || (kv_fp8 != 0 && kv_fp8 != 1)) {
        RT_NVFP4_ERR("ERR_INVALID_ARG", "G4_KV_COPY_RING expects src dst B Hkv S kv_cap D kv_fp8");
        return -1;
    }
    uint64_t bh = 0, bhs = 0, src_n = 0, bhc = 0, dst_n = 0;
    if (!rt_nvfp4_mul_u64((uint64_t)B, (uint64_t)Hkv, &bh) ||
        !rt_nvfp4_mul_u64(bh, (uint64_t)S, &bhs) || !rt_nvfp4_mul_u64(bhs, (uint64_t)D, &src_n) ||
        !rt_nvfp4_mul_u64(bh, (uint64_t)kv_cap, &bhc) || !rt_nvfp4_mul_u64(bhc, (uint64_t)D, &dst_n)) {
        RT_NVFP4_ERR("ERR_INVALID_ARG", "G4_KV_COPY_RING: dimension overflow");
        return -1;
    }
    RtDtype dt = kv_fp8 ? DT_U8 : DT_BF16;
    if (!rt_nvfp4_fits(src, dt, src_n) || !rt_nvfp4_fits(dst, dt, dst_n) || rt_nvfp4_overlap(src, dst) ||
        ((uint64_t)src->dev_ptr & 3u) != 0 || ((uint64_t)dst->dev_ptr & 3u) != 0) {
        RT_NVFP4_ERR("ERR_INVALID_ARG", "G4_KV_COPY_RING: bad slot dtype, size, alignment or alias");
        return -1;
    }
    if (!rt_nvfp4_ensure_module(st, errcode, errbuf, errsz)) return -1;
    uint32_t eb = kv_fp8 ? 1u : 2u;
    uint32_t n_copy = (S < kv_cap) ? (uint32_t)S : (uint32_t)kv_cap;
    uint64_t words = (bh * (uint64_t)n_copy * (uint64_t)D * (uint64_t)eb) / 4ULL;
    uint64_t gx64 = (words + 255ULL) / 256ULL;
    if (gx64 > 0x7FFFFFFFULL) { RT_NVFP4_ERR("ERR_INVALID_ARG", "G4_KV_COPY_RING: grid overflow"); return -1; }
    CUdeviceptr ps = src->dev_ptr, pd = dst->dev_ptr;
    uint32_t uB = (uint32_t)B, uH = (uint32_t)Hkv, uS = (uint32_t)S, uc = (uint32_t)kv_cap, uD = (uint32_t)D;
    void *params[] = {&ps, &pd, &uB, &uH, &uS, &uc, &uD, &eb};
    return rt_nvfp4_launch(st, RT_NVFP4_FN_KV_COPY_RING, (unsigned)gx64, 1u, 256u, params, errcode, errbuf, errsz);
}

static int rt_g4_slice_last_bf16(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *src = NULL, *dst = NULL;
    int B = 0, S = 0, W = 0;
    if (!rt_nvfp4_slot(st, a[0], false, &src) || !rt_nvfp4_slot(st, a[1], false, &dst) ||
        !rt_parse_int(a[2], &B) || !rt_parse_int(a[3], &S) || !rt_parse_int(a[4], &W) ||
        B < 1 || S < 1 || W < 1) {
        RT_NVFP4_ERR("ERR_INVALID_ARG", "G4_SLICE_LAST_BF16 expects src dst B S W");
        return -1;
    }
    uint64_t bs = 0, src_n = 0, dst_n = 0;
    if (!rt_nvfp4_mul_u64((uint64_t)B, (uint64_t)S, &bs) ||
        !rt_nvfp4_mul_u64(bs, (uint64_t)W, &src_n) ||
        !rt_nvfp4_mul_u64((uint64_t)B, (uint64_t)W, &dst_n) ||
        !rt_nvfp4_fits(src, DT_BF16, src_n) || !rt_nvfp4_fits(dst, DT_BF16, dst_n) ||
        rt_nvfp4_overlap(src, dst)) {
        RT_NVFP4_ERR("ERR_INVALID_ARG", "G4_SLICE_LAST_BF16: bad slot dtype, size or alias");
        return -1;
    }
    if (!rt_nvfp4_ensure_module(st, errcode, errbuf, errsz)) return -1;
    uint64_t gx64 = (dst_n + 255ULL) / 256ULL;
    if (gx64 > 0x7FFFFFFFULL) { RT_NVFP4_ERR("ERR_INVALID_ARG", "G4_SLICE_LAST_BF16: grid overflow"); return -1; }
    CUdeviceptr ps = src->dev_ptr, pd = dst->dev_ptr;
    uint32_t uB = (uint32_t)B, uS = (uint32_t)S, uW = (uint32_t)W;
    void *params[] = {&ps, &pd, &uB, &uS, &uW};
    return rt_nvfp4_launch(st, RT_NVFP4_FN_SLICE_LAST_BF16, (unsigned)gx64, 1u, 256u, params, errcode, errbuf, errsz);
}


static int rt_nvfp4_gate_up_geglu(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *x = NULL, *gw = NULL, *gs1 = NULL, *gs2 = NULL, *uw = NULL, *us1 = NULL, *us2 = NULL, *out = NULL;
    int M = 0, N = 0, K = 0;
    if (!rt_nvfp4_slot(st, a[0], false, &x) || !rt_nvfp4_slot(st, a[1], false, &gw) ||
        !rt_nvfp4_slot(st, a[2], false, &gs1) || !rt_nvfp4_slot(st, a[3], false, &gs2) ||
        !rt_nvfp4_slot(st, a[4], false, &uw) || !rt_nvfp4_slot(st, a[5], false, &us1) ||
        !rt_nvfp4_slot(st, a[6], false, &us2) || !rt_nvfp4_slot(st, a[7], false, &out) ||
        !rt_parse_int(a[8], &M) || !rt_parse_int(a[9], &N) || !rt_parse_int(a[10], &K) ||
        M < 1 || M > 64 || N < 1 || K < 16 || (K & 15) != 0) {
        RT_NVFP4_ERR("ERR_INVALID_ARG", "NVFP4_GATE_UP_GEGLU_BF16 expects x gw gs1 gs2 uw us1 us2 out M(1..64) N K");
        return -1;
    }
    if (M > 4 && ((K & 63) != 0 || (N & 7) != 0)) {
        RT_NVFP4_ERR("ERR_INVALID_ARG", "NVFP4_GATE_UP_GEGLU_BF16 for M>4 requires N%%8==0 and K%%64==0");
        return -1;
    }
    uint64_t mk = 0, mn = 0, w_bytes = 0, s1_bytes = 0;
    if (!rt_nvfp4_mul_u64((uint64_t)M, (uint64_t)K, &mk) ||
        !rt_nvfp4_mul_u64((uint64_t)M, (uint64_t)N, &mn) ||
        !rt_nvfp4_mul_u64((uint64_t)N, (uint64_t)(K >> 1), &w_bytes) ||
        !rt_nvfp4_mul_u64((uint64_t)N, (uint64_t)(K >> 4), &s1_bytes) ||
        !rt_nvfp4_fits(x, DT_BF16, mk) || !rt_nvfp4_fits(gw, DT_U8, w_bytes) ||
        !rt_nvfp4_fits(gs1, DT_U8, s1_bytes) || !rt_nvfp4_fits(gs2, DT_F32, 1u) ||
        !rt_nvfp4_fits(uw, DT_U8, w_bytes) || !rt_nvfp4_fits(us1, DT_U8, s1_bytes) ||
        !rt_nvfp4_fits(us2, DT_F32, 1u) || !rt_nvfp4_fits(out, DT_BF16, mn) ||
        rt_nvfp4_overlap(out, x) || rt_nvfp4_overlap(out, gw) || rt_nvfp4_overlap(out, gs1) ||
        rt_nvfp4_overlap(out, gs2) || rt_nvfp4_overlap(out, uw) || rt_nvfp4_overlap(out, us1) ||
        rt_nvfp4_overlap(out, us2) ||
        ((uint64_t)x->dev_ptr & 15u) != 0 || ((uint64_t)gw->dev_ptr & 7u) != 0 ||
        ((uint64_t)uw->dev_ptr & 7u) != 0 ||
        (M > 4 && ((((uint64_t)gw->dev_ptr & 15u) != 0) || (((uint64_t)uw->dev_ptr & 15u) != 0) ||
                   (((uint64_t)gs1->dev_ptr & 3u) != 0) || (((uint64_t)us1->dev_ptr & 3u) != 0) ||
                   (((uint64_t)out->dev_ptr & 3u) != 0)))) {
        RT_NVFP4_ERR("ERR_INVALID_ARG", "NVFP4_GATE_UP_GEGLU_BF16: bad slot dtype, size, alignment or alias");
        return -1;
    }
    if (!rt_nvfp4_ensure_module(st, errcode, errbuf, errsz)) return -1;
    CUdeviceptr px = x->dev_ptr, pgw = gw->dev_ptr, pgs1 = gs1->dev_ptr, pgs2 = gs2->dev_ptr;
    CUdeviceptr puw = uw->dev_ptr, pus1 = us1->dev_ptr, pus2 = us2->dev_ptr, po = out->dev_ptr;
    uint32_t um = (uint32_t)M, un = (uint32_t)N, uk = (uint32_t)K;
    if (M == 1) {
        unsigned gx = (unsigned)(((uint64_t)N + 7ULL) / 8ULL);
        void *params[] = {&px, &pgw, &pgs1, &pgs2, &puw, &pus1, &pus2, &po, &un, &uk};
        return rt_nvfp4_launch(st, RT_NVFP4_FN_GEMV_M1_GU_GEGLU, gx, 1u, 128u, params, errcode, errbuf, errsz);
    }
    if (M <= 4) {
        unsigned gx = (unsigned)(((uint64_t)N + 3ULL) / 4ULL);
        void *params[] = {&px, &pgw, &pgs1, &pgs2, &puw, &pus1, &pus2, &po, &um, &un, &uk};
        return rt_nvfp4_launch(st, RT_NVFP4_FN_GEMV_M4_GU_GEGLU, gx, 1u, 128u, params, errcode, errbuf, errsz);
    }
    int fn_idx = (M <= 16) ? RT_NVFP4_FN_GU_GEGLU_M16
                           : (M <= 32 ? RT_NVFP4_FN_GU_GEGLU_M32 : RT_NVFP4_FN_GU_GEGLU_M64);
    uint32_t bm = (M <= 16) ? 16u : (M <= 32 ? 32u : 64u);
    unsigned gx = (unsigned)(((uint64_t)N + 31ULL) / 32ULL);
    unsigned gy = (unsigned)(((uint64_t)M + bm - 1ULL) / bm);
    void *params[] = {&px, &pgw, &pgs1, &pgs2, &puw, &pus1, &pus2, &po, &um, &un, &uk};
    return rt_nvfp4_launch(st, fn_idx, gx, gy, 128u, params, errcode, errbuf, errsz);
}

static int rt_nvfp4_gemm_splitk(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *x = NULL, *w = NULL, *s1 = NULL, *s2 = NULL, *res = NULL, *scratch = NULL, *out = NULL;
    int M = 0, N = 0, K = 0, splits = 0;
    if (!rt_nvfp4_slot(st, a[0], false, &x) || !rt_nvfp4_slot(st, a[1], false, &w) ||
        !rt_nvfp4_slot(st, a[2], false, &s1) || !rt_nvfp4_slot(st, a[3], false, &s2) ||
        !rt_nvfp4_slot(st, a[4], true, &res) || !rt_nvfp4_slot(st, a[5], false, &scratch) ||
        !rt_nvfp4_slot(st, a[6], false, &out) ||
        !rt_parse_int(a[7], &M) || !rt_parse_int(a[8], &N) || !rt_parse_int(a[9], &K) ||
        !rt_parse_int(a[10], &splits) ||
        M < 1 || M > 64 || N < 8 || (N & 7) != 0 || K < 64 || (K & 63) != 0 || splits < 1 || splits > 32) {
        RT_NVFP4_ERR("ERR_INVALID_ARG", "NVFP4_GEMM_SPLITK_BF16 expects x w s1 s2 res|0 scratch out M(1..64) N(%%8) K(%%64) splits(1..32)");
        return -1;
    }
    int max_sp = (int)(((uint64_t)K + 127ULL) / 128ULL);
    if (splits > max_sp) splits = max_sp;
    uint64_t mk = 0, mn = 0, w_bytes = 0, s1_bytes = 0, sc_need = 0;
    if (!rt_nvfp4_mul_u64((uint64_t)M, (uint64_t)K, &mk) ||
        !rt_nvfp4_mul_u64((uint64_t)M, (uint64_t)N, &mn) ||
        !rt_nvfp4_mul_u64((uint64_t)N, (uint64_t)(K >> 1), &w_bytes) ||
        !rt_nvfp4_mul_u64((uint64_t)N, (uint64_t)(K >> 4), &s1_bytes) ||
        !rt_nvfp4_mul_u64((uint64_t)splits, mn, &sc_need) ||
        !rt_nvfp4_fits(x, DT_BF16, mk) || !rt_nvfp4_fits(w, DT_U8, w_bytes) ||
        !rt_nvfp4_fits(s1, DT_U8, s1_bytes) || !rt_nvfp4_fits(s2, DT_F32, 1u) ||
        !rt_nvfp4_fits(scratch, DT_F32, sc_need) || !rt_nvfp4_fits(out, DT_BF16, mn) ||
        (res && !rt_nvfp4_fits(res, DT_BF16, mn)) ||
        rt_nvfp4_overlap(scratch, x) || rt_nvfp4_overlap(scratch, w) ||
        rt_nvfp4_overlap(scratch, s1) || rt_nvfp4_overlap(scratch, s2) ||
        rt_nvfp4_overlap(scratch, out) || (res && rt_nvfp4_overlap(scratch, res)) ||
        rt_nvfp4_overlap(out, x) || rt_nvfp4_overlap(out, w) ||
        rt_nvfp4_overlap(out, s1) || rt_nvfp4_overlap(out, s2) ||
        (res && res != out && rt_nvfp4_overlap(out, res)) ||
        ((uint64_t)x->dev_ptr & 15u) != 0 || ((uint64_t)w->dev_ptr & 15u) != 0 ||
        ((uint64_t)s1->dev_ptr & 3u) != 0 || ((uint64_t)out->dev_ptr & 3u) != 0 ||
        (res && ((uint64_t)res->dev_ptr & 3u) != 0)) {
        RT_NVFP4_ERR("ERR_INVALID_ARG", "NVFP4_GEMM_SPLITK_BF16: bad slot dtype, size, alignment or alias");
        return -1;
    }
    if (!rt_nvfp4_ensure_module(st, errcode, errbuf, errsz)) return -1;
    CUdeviceptr px = x->dev_ptr, pw = w->dev_ptr, ps1 = s1->dev_ptr, ps2 = s2->dev_ptr;
    CUdeviceptr psc = scratch->dev_ptr, pr = res ? res->dev_ptr : (CUdeviceptr)0, po = out->dev_ptr;
    uint32_t um = (uint32_t)M, un = (uint32_t)N, uk = (uint32_t)K, usp = (uint32_t)splits;
    int fn_idx = (M <= 16) ? RT_NVFP4_FN_GEMM_SPLITK_M16
                           : (M <= 32 ? RT_NVFP4_FN_GEMM_SPLITK_M32 : RT_NVFP4_FN_GEMM_SPLITK_M64);
    uint32_t bm = (M <= 16) ? 16u : (M <= 32 ? 32u : 64u);
    unsigned gx = (unsigned)(((uint64_t)N + 63ULL) / 64ULL);
    unsigned gy = (unsigned)(((uint64_t)M + bm - 1ULL) / bm);
    void *p1[] = {&px, &pw, &ps1, &ps2, &psc, &um, &un, &uk, &usp};
    int rc = rt_nvfp4_launch_ex(st, fn_idx, gx, gy, (unsigned)splits, 256u, 0u, st->cu.stream,
                                p1, errcode, errbuf, errsz);
    if (rc != 1) return rc;
    unsigned long long mn_u64 = (unsigned long long)mn;
    uint64_t rgx = ((mn + 1ULL) / 2ULL + 255ULL) / 256ULL;
    void *p2[] = {&psc, &pr, &po, &mn_u64, &usp};
    return rt_nvfp4_launch(st, RT_NVFP4_FN_SPLITK_REDUCE, (unsigned)rgx, 1u, 256u, p2, errcode, errbuf, errsz);
}

static int rt_g4_post_norm_res_rmsnorm(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *x = NULL, *w1 = NULL, *res = NULL, *ls = NULL, *w2 = NULL, *h_out = NULL, *xn_out = NULL;
    int M = 0, D = 0;
    double eps_d = 0.0;
    if (!rt_nvfp4_slot(st, a[0], false, &x) || !rt_nvfp4_slot(st, a[1], false, &w1) ||
        !rt_nvfp4_slot(st, a[2], false, &res) || !rt_nvfp4_slot(st, a[3], true, &ls) ||
        !rt_nvfp4_slot(st, a[4], false, &w2) || !rt_nvfp4_slot(st, a[5], false, &h_out) ||
        !rt_nvfp4_slot(st, a[6], false, &xn_out) ||
        !rt_parse_int(a[7], &M) || !rt_parse_int(a[8], &D) ||
        !rt_nvfp4_parse_f64(a[9], &eps_d) || !isfinite(eps_d) || eps_d <= 0.0 ||
        !isfinite((float)eps_d) || (float)eps_d <= 0.0f || M < 1 || D < 1) {
        RT_NVFP4_ERR("ERR_INVALID_ARG", "G4_POST_NORM_RES_RMSNORM expects x w1 res ls|0 w2 h_out xn_out M D eps");
        return -1;
    }
    uint64_t md = 0;
    if (!rt_nvfp4_mul_u64((uint64_t)M, (uint64_t)D, &md) ||
        !rt_nvfp4_fits(x, DT_BF16, md) || !rt_nvfp4_fits(w1, DT_BF16, (uint64_t)D) ||
        !rt_nvfp4_fits(res, DT_BF16, md) || !rt_nvfp4_fits(w2, DT_BF16, (uint64_t)D) ||
        !rt_nvfp4_fits(h_out, DT_BF16, md) || !rt_nvfp4_fits(xn_out, DT_BF16, md) ||
        (ls && !rt_nvfp4_fits(ls, DT_BF16, 1u)) ||
        rt_nvfp4_overlap(h_out, xn_out) || rt_nvfp4_overlap(h_out, x) || rt_nvfp4_overlap(h_out, w1) ||
        rt_nvfp4_overlap(h_out, w2) || (ls && rt_nvfp4_overlap(h_out, ls)) ||
        (res != h_out && rt_nvfp4_overlap(h_out, res)) ||
        rt_nvfp4_overlap(xn_out, x) || rt_nvfp4_overlap(xn_out, w1) || rt_nvfp4_overlap(xn_out, w2) ||
        rt_nvfp4_overlap(xn_out, res) || (ls && rt_nvfp4_overlap(xn_out, ls))) {
        RT_NVFP4_ERR("ERR_INVALID_ARG", "G4_POST_NORM_RES_RMSNORM: bad slot dtype, size or alias");
        return -1;
    }
    if (!rt_nvfp4_ensure_module(st, errcode, errbuf, errsz)) return -1;
    CUdeviceptr px = x->dev_ptr, pw1 = w1->dev_ptr, pr = res->dev_ptr;
    CUdeviceptr pls = ls ? ls->dev_ptr : (CUdeviceptr)0, pw2 = w2->dev_ptr;
    CUdeviceptr ph = h_out->dev_ptr, pxn = xn_out->dev_ptr;
    uint32_t um = (uint32_t)M, ud = (uint32_t)D;
    float eps = (float)eps_d;
    void *params[] = {&px, &pw1, &pr, &pls, &pw2, &ph, &pxn, &um, &ud, &eps};
    return rt_nvfp4_launch(st, RT_NVFP4_FN_POST_NORM_RES_RMSNORM, (unsigned)M, 1u, 256u, params, errcode, errbuf, errsz);
}

static int rt_nvfp4_deq_async(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    if (st->cu.is_capturing) {
        RT_NVFP4_ERR("ERR_CAPTURE", "NVFP4_DEQ_ASYNC is not supported during CUDA Graph capture");
        return -1;
    }
    RtSlot *w = NULL, *s1 = NULL, *s2 = NULL, *out = NULL;
    int N = 0, K = 0, slot = 0;
    if (!rt_nvfp4_slot(st, a[0], false, &w) || !rt_nvfp4_slot(st, a[1], false, &s1) ||
        !rt_nvfp4_slot(st, a[2], false, &s2) || !rt_nvfp4_slot(st, a[3], false, &out) ||
        !rt_parse_int(a[4], &N) || !rt_parse_int(a[5], &K) || !rt_parse_int(a[6], &slot) ||
        N < 1 || K < 16 || (K & 15) != 0 || (slot != 0 && slot != 1)) {
        RT_NVFP4_ERR("ERR_INVALID_ARG", "NVFP4_DEQ_ASYNC expects w s1 s2 out N K slot(0|1)");
        return -1;
    }
    uint64_t nk = 0, w_bytes = 0, s1_bytes = 0;
    if (!rt_nvfp4_mul_u64((uint64_t)N, (uint64_t)K, &nk) ||
        !rt_nvfp4_mul_u64((uint64_t)N, (uint64_t)(K >> 1), &w_bytes) ||
        !rt_nvfp4_mul_u64((uint64_t)N, (uint64_t)(K >> 4), &s1_bytes) ||
        !rt_nvfp4_fits(w, DT_U8, w_bytes) || !rt_nvfp4_fits(s1, DT_U8, s1_bytes) ||
        !rt_nvfp4_fits(s2, DT_F32, 1u) || !rt_nvfp4_fits(out, DT_BF16, nk) ||
        rt_nvfp4_overlap(out, w) || rt_nvfp4_overlap(out, s1) || rt_nvfp4_overlap(out, s2) ||
        ((uint64_t)w->dev_ptr & 7u) != 0 || ((uint64_t)out->dev_ptr & 15u) != 0) {
        RT_NVFP4_ERR("ERR_INVALID_ARG", "NVFP4_DEQ_ASYNC: bad slot dtype, size, alignment or alias");
        return -1;
    }
    if (!rt_nvfp4_ensure_module(st, errcode, errbuf, errsz)) return -1;
    if (!rt_nvfp4_ensure_aux(st, errcode, errbuf, errsz)) return -1;
    /* Order aux dequant after all prior main-stream ops (including prior writes/reads of out/w/s1/s2),
     * while allowing all subsequent main-stream kernels to overlap with aux dequant. */
    CUresult mr = st->cu.cuEventRecord(st->cu.nvfp4_main_ready[slot], st->cu.stream);
    if (mr != CUDA_SUCCESS) { RT_NVFP4_ERR("ERR_CUDA", "NVFP4_DEQ_ASYNC record main failed: %d", mr); return -1; }
    if (st->cu.cuStreamWaitEvent) {
        CUresult mw = st->cu.cuStreamWaitEvent(st->cu.nvfp4_aux_stream, st->cu.nvfp4_main_ready[slot], 0u);
        if (mw != CUDA_SUCCESS) { RT_NVFP4_ERR("ERR_CUDA", "NVFP4_DEQ_ASYNC wait main failed: %d", mw); return -1; }
    } else {
        CUresult ms = st->cu.cuEventSynchronize(st->cu.nvfp4_main_ready[slot]);
        if (ms != CUDA_SUCCESS) { RT_NVFP4_ERR("ERR_CUDA", "NVFP4_DEQ_ASYNC sync main failed: %d", ms); return -1; }
    }
    if (st->cu.nvfp4_gemm_rec[slot]) {
        if (st->cu.cuStreamWaitEvent) {
            CUresult wr = st->cu.cuStreamWaitEvent(st->cu.nvfp4_aux_stream, st->cu.nvfp4_gemm_done[slot], 0u);
            if (wr != CUDA_SUCCESS) { RT_NVFP4_ERR("ERR_CUDA", "NVFP4_DEQ_ASYNC wait gemm failed: %d", wr); return -1; }
        } else {
            CUresult ws = st->cu.cuEventSynchronize(st->cu.nvfp4_gemm_done[slot]);
            if (ws != CUDA_SUCCESS) { RT_NVFP4_ERR("ERR_CUDA", "NVFP4_DEQ_ASYNC sync gemm failed: %d", ws); return -1; }
        }
    }
    uint64_t gx64 = (s1_bytes + 255ULL) / 256ULL;
    if (gx64 > 0x7FFFFFFFULL) { RT_NVFP4_ERR("ERR_INVALID_ARG", "NVFP4_DEQ_ASYNC: grid overflow"); return -1; }
    CUdeviceptr pw = w->dev_ptr, ps1 = s1->dev_ptr, ps2 = s2->dev_ptr, po = out->dev_ptr;
    uint32_t un = (uint32_t)N, uk = (uint32_t)K;
    void *params[] = {&pw, &ps1, &ps2, &po, &un, &uk};
    int rc = rt_nvfp4_launch_ex(st, RT_NVFP4_FN_DEQUANT, (unsigned)gx64, 1u, 1u, 256u, 0u,
                                st->cu.nvfp4_aux_stream, params, errcode, errbuf, errsz);
    if (rc != 1) return rc;
    CUresult er = st->cu.cuEventRecord(st->cu.nvfp4_deq_done[slot], st->cu.nvfp4_aux_stream);
    if (er != CUDA_SUCCESS) { RT_NVFP4_ERR("ERR_CUDA", "NVFP4_DEQ_ASYNC record failed: %d", er); return -1; }
    st->cu.nvfp4_deq_rec[slot] = true;
    return 1;
}

static int rt_nvfp4_deq_wait(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    if (st->cu.is_capturing) {
        RT_NVFP4_ERR("ERR_CAPTURE", "NVFP4_DEQ_WAIT is not supported during CUDA Graph capture");
        return -1;
    }
    int slot = 0;
    if (!rt_parse_int(a[0], &slot) || (slot != 0 && slot != 1)) {
        RT_NVFP4_ERR("ERR_INVALID_ARG", "NVFP4_DEQ_WAIT expects slot(0|1)");
        return -1;
    }
    if (!st->cu.nvfp4_deq_rec[slot]) return 1;
    if (!st->cu.cuStreamWaitEvent) {
        CUresult r = st->cu.cuEventSynchronize(st->cu.nvfp4_deq_done[slot]);
        if (r != CUDA_SUCCESS) { RT_NVFP4_ERR("ERR_CUDA", "NVFP4_DEQ_WAIT sync failed: %d", r); return -1; }
        return 1;
    }
    CUresult r = st->cu.cuStreamWaitEvent(st->cu.stream, st->cu.nvfp4_deq_done[slot], 0u);
    if (r != CUDA_SUCCESS) { RT_NVFP4_ERR("ERR_CUDA", "NVFP4_DEQ_WAIT wait failed: %d", r); return -1; }
    return 1;
}

static int rt_nvfp4_deq_mark(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    if (st->cu.is_capturing) {
        RT_NVFP4_ERR("ERR_CAPTURE", "NVFP4_DEQ_MARK is not supported during CUDA Graph capture");
        return -1;
    }
    int slot = 0;
    if (!rt_parse_int(a[0], &slot) || (slot != 0 && slot != 1)) {
        RT_NVFP4_ERR("ERR_INVALID_ARG", "NVFP4_DEQ_MARK expects slot(0|1)");
        return -1;
    }
    if (!rt_nvfp4_ensure_aux(st, errcode, errbuf, errsz)) return -1;
    CUresult r = st->cu.cuEventRecord(st->cu.nvfp4_gemm_done[slot], st->cu.stream);
    if (r != CUDA_SUCCESS) { RT_NVFP4_ERR("ERR_CUDA", "NVFP4_DEQ_MARK record failed: %d", r); return -1; }
    st->cu.nvfp4_gemm_rec[slot] = true;
    return 1;
}

static int rt_nvfp4_deq_sync(RtState *st, char *errcode, char *errbuf, size_t errsz) {
    if (st->cu.is_capturing) {
        RT_NVFP4_ERR("ERR_CAPTURE", "NVFP4_DEQ_SYNC is not supported during CUDA Graph capture");
        return -1;
    }
    for (int i = 0; i < 2; ++i) {
        if (st->cu.nvfp4_deq_rec[i] && st->cu.cuStreamWaitEvent) {
            (void)st->cu.cuStreamWaitEvent(st->cu.stream, st->cu.nvfp4_deq_done[i], 0u);
        }
    }
    if (st->cu.nvfp4_aux_stream) {
        CUresult r = st->cu.cuStreamSynchronize(st->cu.nvfp4_aux_stream);
        if (r != CUDA_SUCCESS) { RT_NVFP4_ERR("ERR_CUDA", "NVFP4_DEQ_SYNC failed: %d", r); return -1; }
        st->cu.nvfp4_deq_rec[0] = false;
        st->cu.nvfp4_deq_rec[1] = false;
    }
    return 1;
}


static int rt_g4_bf16_gemv_m1(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *x = NULL, *w = NULL, *o = NULL;
    int N = 0, K = 0;
    if (!rt_nvfp4_slot(st, a[0], false, &x) || !rt_nvfp4_slot(st, a[1], false, &w) ||
        !rt_nvfp4_slot(st, a[2], false, &o) || !rt_parse_int(a[3], &N) || !rt_parse_int(a[4], &K) ||
        N < 1 || K < 8 || (K & 7) != 0) {
        RT_NVFP4_ERR("ERR_INVALID_ARG", "G4_BF16_GEMV_M1 expects x w out N K (K multiple of 8)");
        return -1;
    }
    uint64_t nk = 0;
    if (!rt_nvfp4_mul_u64((uint64_t)N, (uint64_t)K, &nk) ||
        !rt_nvfp4_fits(x, DT_BF16, (uint64_t)K) || !rt_nvfp4_fits(w, DT_BF16, nk) ||
        !rt_nvfp4_fits(o, DT_BF16, (uint64_t)N) ||
        rt_nvfp4_overlap(o, x) || rt_nvfp4_overlap(o, w) ||
        ((uint64_t)x->dev_ptr & 15ULL) != 0ULL || ((uint64_t)w->dev_ptr & 15ULL) != 0ULL) {
        RT_NVFP4_ERR("ERR_INVALID_ARG", "G4_BF16_GEMV_M1: bad slot dtype, size, alignment or alias");
        return -1;
    }
    if (!rt_nvfp4_ensure_module(st, errcode, errbuf, errsz)) return -1;
    CUdeviceptr px = x->dev_ptr, pw = w->dev_ptr, po = o->dev_ptr;
    uint32_t un = (uint32_t)N, uk = (uint32_t)K;
    void *params[] = {&px, &pw, &po, &un, &uk};
    uint64_t gx64 = ((uint64_t)N + 3ULL) / 4ULL;
    if (gx64 > 0x7FFFFFFFULL) { RT_NVFP4_ERR("ERR_INVALID_ARG", "G4_BF16_GEMV_M1: grid overflow"); return -1; }
    return rt_nvfp4_launch(st, RT_NVFP4_FN_BF16_GEMV_M1, (unsigned)gx64, 1u, 128u, params, errcode, errbuf, errsz);
}

/* Returns 1 handled OK, -1 handled error, 0 not an NVFP4_/G4_ verb. */
static int rt_cuda_nvfp4_try_dispatch(RtState *st, const char *verb, char **toks, int ntoks,
                                      char *payload, size_t psz, char *errcode, char *errbuf, size_t errsz) {
    (void)psz;
    if (strncmp(verb, "NVFP4_", 6) != 0 && strncmp(verb, "G4_", 3) != 0) return 0;
    payload[0] = '\0';
    static const struct { const char *name; int nargs; } verbs[] = {
        {"NVFP4_PREPARE", 0},
        {"NVFP4_DEQUANT_BF16", 6},
        {"NVFP4_GEMV_BF16", 9},
        {"NVFP4_GEMM_BF16", 9},
        {"G4_EMBED_SCALE", 6},
        {"G4_RMSNORM", 6},
        {"G4_POST_NORM_RES", 8},
        {"G4_GEGLU", 5},
        {"G4_SOFTCAP", 5},
        {"G4_ROPE_TABLE", 6},
        {"G4_QK_NORM_ROPE_KV", 21},
        {"G4_ATTN_PREFILL", 13},
        {"G4_ATTN_DECODE", 16},
        {"G4_STEP_INC", 2},
        {"G4_ARGMAX", 4},
        {"G4_KV_COPY_RING", 8},
        {"G4_SLICE_LAST_BF16", 5},
        {"NVFP4_GATE_UP_GEGLU_BF16", 11},
        {"NVFP4_GEMM_SPLITK_BF16", 11},
        {"G4_POST_NORM_RES_RMSNORM", 10},
        {"NVFP4_DEQ_ASYNC", 7},
        {"NVFP4_DEQ_WAIT", 1},
        {"NVFP4_DEQ_MARK", 1},
        {"NVFP4_DEQ_SYNC", 0},
        {"G4_BF16_GEMV_M1", 5},
    };
    int vi = -1;
    for (int i = 0; i < (int)(sizeof(verbs) / sizeof(verbs[0])); ++i) {
        if (strcmp(verb, verbs[i].name) == 0) { vi = i; break; }
    }
    if (vi < 0) {
        RT_NVFP4_ERR("ERR_PARSE", "unknown NVFP4/G4 verb");
        return -1;
    }
    if (ntoks != 3 + verbs[vi].nargs) {
        RT_NVFP4_ERR("ERR_PARSE", "%s expects %d arguments", verb, verbs[vi].nargs);
        return -1;
    }
    if (!rt_nvfp4_supported(st)) {
        RT_NVFP4_ERR("ERR_UNSUPPORTED", "NVFP4/G4 kernels require a real NVIDIA CUDA device with sm_80 or newer");
        return -1;
    }
    char **a = toks + 3;
    switch (vi) {
        case 0: return (rt_nvfp4_ensure_module(st, errcode, errbuf, errsz) && rt_nvfp4_ensure_aux(st, errcode, errbuf, errsz)) ? 1 : -1;
        case 1: return rt_nvfp4_dequant(st, a, errcode, errbuf, errsz);
        case 2: return rt_nvfp4_matmul(st, false, a, errcode, errbuf, errsz);
        case 3: return rt_nvfp4_matmul(st, true, a, errcode, errbuf, errsz);
        case 4: return rt_g4_embed_scale(st, a, errcode, errbuf, errsz);
        case 5: return rt_g4_rmsnorm(st, a, errcode, errbuf, errsz);
        case 6: return rt_g4_post_norm_res(st, a, errcode, errbuf, errsz);
        case 7: return rt_g4_geglu(st, a, errcode, errbuf, errsz);
        case 8: return rt_g4_softcap(st, a, errcode, errbuf, errsz);
        case 9: return rt_g4_rope_table(st, a, errcode, errbuf, errsz);
        case 10: return rt_g4_qk_norm_rope_kv(st, a, errcode, errbuf, errsz);
        case 11: return rt_g4_attn_prefill(st, a, errcode, errbuf, errsz);
        case 12: return rt_g4_attn_decode(st, a, errcode, errbuf, errsz);
        case 13: return rt_g4_step_inc(st, a, errcode, errbuf, errsz);
        case 14: return rt_g4_argmax(st, a, errcode, errbuf, errsz);
        case 15: return rt_g4_kv_copy_ring(st, a, errcode, errbuf, errsz);
        case 16: return rt_g4_slice_last_bf16(st, a, errcode, errbuf, errsz);
        case 17: return rt_nvfp4_gate_up_geglu(st, a, errcode, errbuf, errsz);
        case 18: return rt_nvfp4_gemm_splitk(st, a, errcode, errbuf, errsz);
        case 19: return rt_g4_post_norm_res_rmsnorm(st, a, errcode, errbuf, errsz);
        case 20: return rt_nvfp4_deq_async(st, a, errcode, errbuf, errsz);
        case 21: return rt_nvfp4_deq_wait(st, a, errcode, errbuf, errsz);
        case 22: return rt_nvfp4_deq_mark(st, a, errcode, errbuf, errsz);
        case 23: return rt_nvfp4_deq_sync(st, errcode, errbuf, errsz);
        default: return rt_g4_bf16_gemv_m1(st, a, errcode, errbuf, errsz);
    }
}

#endif /* ALIEN_ML_RT_CUDA_NVFP4_H */
