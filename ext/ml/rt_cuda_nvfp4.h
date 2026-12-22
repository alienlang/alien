#ifndef ALIEN_ML_RT_CUDA_NVFP4_H
#define ALIEN_ML_RT_CUDA_NVFP4_H

/* -------------------------------------------------------------------------
 * Native NVFP4 (E2M1 + FP8-E4M3 block-16 + FP32 macro-scale) and Gemma-4
 * hybrid dual-head-dim (D=256 sliding + D=512 global K==V) CUDA thin shell.
 *
 * Pure-CPU validation, overflow-checked sizing, alignment/overlap guards,
 * kernel selection, grid planning, and IEEE-754 RNE f32->bf16 / RoPE packing
 * live in freestanding Typed Alien-S (ext/ml/kernels/rt_nvfp4_leaves.aln).
 * Pure-Alien PTX overlay (rt_cuda_nvfp4_ptx.h) is emitted by emit_ml_ptx.aln.
 * ------------------------------------------------------------------------- */

#include "rt_common.h"
#include <math.h>
#include <float.h>
#include <stddef.h>

#ifdef ALIEN_ML_HAVE_GENERATED_PTX
#include "rt_cuda_nvfp4_ptx.h"
#endif

enum {
    RT_NVFP4_FN_DEQUANT = 0,
    RT_NVFP4_FN_GEMV_M1, RT_NVFP4_FN_GEMV_M4, RT_NVFP4_FN_GEMV_M8,
    RT_NVFP4_FN_GEMM_M16, RT_NVFP4_FN_GEMM_M32, RT_NVFP4_FN_GEMM_M64,
    RT_NVFP4_FN_GEMM_M16_BN8, RT_NVFP4_FN_GEMM_M32_BN8, RT_NVFP4_FN_GEMM_M64_BN8,
    RT_NVFP4_FN_GEMV_M1_GU_GEGLU, RT_NVFP4_FN_GEMV_M4_GU_GEGLU,
    RT_NVFP4_FN_GU_GEGLU_M16, RT_NVFP4_FN_GU_GEGLU_M32, RT_NVFP4_FN_GU_GEGLU_M64,
    RT_NVFP4_FN_GEMM_SPLITK_M16, RT_NVFP4_FN_GEMM_SPLITK_M32, RT_NVFP4_FN_GEMM_SPLITK_M64,
    RT_NVFP4_FN_SPLITK_REDUCE,
    RT_NVFP4_FN_EMBED_SCALE, RT_NVFP4_FN_RMSNORM, RT_NVFP4_FN_POST_NORM_RES,
    RT_NVFP4_FN_POST_NORM_RES_RMSNORM,
    RT_NVFP4_FN_GEGLU, RT_NVFP4_FN_SOFTCAP_BF16_F32, RT_NVFP4_FN_SOFTCAP_F32, RT_NVFP4_FN_SOFTCAP_BF16,
    RT_NVFP4_FN_QK_D256_BF16, RT_NVFP4_FN_QK_D512_BF16, RT_NVFP4_FN_QK_D256_FP8, RT_NVFP4_FN_QK_D512_FP8,
    RT_NVFP4_FN_PREFILL_D256_BF16, RT_NVFP4_FN_PREFILL_D512_BF16,
    RT_NVFP4_FN_PREFILL_D256_FP8, RT_NVFP4_FN_PREFILL_D512_FP8,
    RT_NVFP4_FN_DECODE_D256_BF16, RT_NVFP4_FN_DECODE_D512_BF16,
    RT_NVFP4_FN_DECODE_D256_FP8, RT_NVFP4_FN_DECODE_D512_FP8,
    RT_NVFP4_FN_DECODE_REDUCE, RT_NVFP4_FN_STEP_INC, RT_NVFP4_FN_ARGMAX_BF16, RT_NVFP4_FN_ARGMAX_F32,
    RT_NVFP4_FN_KV_COPY_RING, RT_NVFP4_FN_SLICE_LAST_BF16, RT_NVFP4_FN_BF16_GEMV_M1,
    RT_NVFP4_NFNS
};

enum {
    RT_NV_OP_DEQUANT = 1, RT_NV_OP_MATMUL = 2, RT_NV_OP_EMBED_SCALE = 3, RT_NV_OP_RMSNORM = 4,
    RT_NV_OP_POST_NORM_RES = 5, RT_NV_OP_GEGLU = 6, RT_NV_OP_SOFTCAP = 7, RT_NV_OP_ROPE_TABLE = 8,
    RT_NV_OP_QK_ROPE = 9, RT_NV_OP_PREFILL = 10, RT_NV_OP_DECODE = 11, RT_NV_OP_STEP_INC = 12,
    RT_NV_OP_ARGMAX = 13, RT_NV_OP_KV_COPY = 14, RT_NV_OP_SLICE_LAST = 15, RT_NV_OP_GATE_UP = 16,
    RT_NV_OP_SPLITK = 17, RT_NV_OP_POST_NORM_RMS = 18, RT_NV_OP_BF16_GEMV = 19
};

/* Pinned flat layouts matching struct-layout NvSlot / NvArgs / NvPlan in rt_nvfp4_leaves.aln. */
typedef struct {
    int64_t dev_ptr, numel, nbytes, alloc_bytes, dtype, elem_size, present, slot_id;
} RtNvSlotDesc;

typedef struct {
    int64_t op, d[15];
} RtNvArgsDesc;

typedef struct {
    int64_t fn_idx, gx, gy, gz, bx, smem, fn_idx2, gx2, bx2, aux0, aux1, aux2, err_kind;
} RtNvPlanDesc;

_Static_assert(sizeof(RtNvSlotDesc) == 64 && offsetof(RtNvSlotDesc, dtype) == 32 &&
               offsetof(RtNvSlotDesc, slot_id) == 56, "RtNvSlotDesc must match NvSlot");
_Static_assert(sizeof(RtNvArgsDesc) == 128 && offsetof(RtNvArgsDesc, d) == 8,
               "RtNvArgsDesc must match NvArgs");
_Static_assert(sizeof(RtNvPlanDesc) == 104 && offsetof(RtNvPlanDesc, fn_idx2) == 48 &&
               offsetof(RtNvPlanDesc, err_kind) == 96, "RtNvPlanDesc must match NvPlan");

#ifndef ALIEN_ML_HAVE_W2F_LEAVES
#error "rt_cuda_nvfp4.h requires -DALIEN_ML_HAVE_W2F_LEAVES and rt_nvfp4_leaves.o"
#endif
extern int64_t nv_as_rope_mirror_u16(uint8_t *buf, int64_t buf_len, int64_t max_pos, int64_t dim);
extern int64_t nv_as_slot_fits(const uint8_t *slot, int64_t slot_len, int64_t dt, int64_t need, int64_t extra_al);
extern int64_t nv_as_slot_overlap(const uint8_t *a, int64_t a_len, const uint8_t *b, int64_t b_len);
extern int64_t nv_as_plan_op(const uint8_t *args, int64_t args_len, const uint8_t *slots, int64_t slots_len,
                             uint8_t *plan, int64_t plan_len);

#define RT_NVFP4_ERR(code, fmt, ...) \
    do { strcpy(errcode, (code)); snprintf(errbuf, errsz, fmt, ##__VA_ARGS__); } while (0)

static bool rt_nvfp4_supported(RtState *st) {
    if (!st->is_cuda || !st->cu.loaded || st->cu.is_mock) return false;
    int major = 0;
    return st->cu.cuDeviceGetAttribute &&
           st->cu.cuDeviceGetAttribute(&major, 75, st->cu.dev) == CUDA_SUCCESS && major >= 8;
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
        "g4_embed_scale_bf16", "g4_rmsnorm_bf16", "g4_post_norm_res_bf16", "g4_post_norm_res_rmsnorm_bf16",
        "g4_geglu_bf16", "g4_softcap_bf16_to_f32", "g4_softcap_f32", "g4_softcap_bf16",
        "g4_qk_norm_rope_kv_d256_bf16", "g4_qk_norm_rope_kv_d512_bf16",
        "g4_qk_norm_rope_kv_d256_fp8", "g4_qk_norm_rope_kv_d512_fp8",
        "g4_attn_prefill_d256_bf16", "g4_attn_prefill_d512_bf16",
        "g4_attn_prefill_d256_fp8", "g4_attn_prefill_d512_fp8",
        "g4_attn_decode_d256_bf16", "g4_attn_decode_d512_bf16",
        "g4_attn_decode_d256_fp8", "g4_attn_decode_d512_fp8",
        "g4_attn_decode_reduce", "g4_step_inc_i32",
        "g4_argmax_bf16", "g4_argmax_f32", "g4_kv_copy_ring", "g4_slice_last_bf16", "g4_bf16_gemv_m1",
    };
    CUmodule mod = NULL;
    CUresult r = st->cu.cuModuleLoadDataEx(&mod, RT_NVFP4_PTX, 0, NULL, NULL);
    if (r != CUDA_SUCCESS) { RT_NVFP4_ERR("ERR_CUDA", "NVFP4 PTX module load failed: %d", r); return false; }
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
    if (!st->cu.cuFuncSetAttribute ||
        st->cu.cuFuncSetAttribute(st->cu.nvfp4_fn[RT_NVFP4_FN_PREFILL_D256_BF16],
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
        st->cu.nvfp4_main_ready[0] && st->cu.nvfp4_main_ready[1]) return true;
    if (st->cu.is_capturing) {
        RT_NVFP4_ERR("ERR_CAPTURE", "NVFP4 aux stream is cold; call NVFP4_PREPARE before capture");
        return false;
    }
    if (!st->cu.nvfp4_aux_stream && st->cu.cuStreamCreate(&st->cu.nvfp4_aux_stream, 1u) != CUDA_SUCCESS) {
        RT_NVFP4_ERR("ERR_CUDA", "NVFP4 aux cuStreamCreate failed");
        return false;
    }
    for (int i = 0; i < 2; ++i) {
        if (!st->cu.nvfp4_deq_done[i]) {
            if (st->cu.cuEventCreate(&st->cu.nvfp4_deq_done[i], 2u) != CUDA_SUCCESS) {
                RT_NVFP4_ERR("ERR_CUDA", "NVFP4 cuEventCreate deq failed"); return false;
            }
            st->cu.nvfp4_deq_rec[i] = false;
        }
        if (!st->cu.nvfp4_gemm_done[i]) {
            if (st->cu.cuEventCreate(&st->cu.nvfp4_gemm_done[i], 2u) != CUDA_SUCCESS) {
                RT_NVFP4_ERR("ERR_CUDA", "NVFP4 cuEventCreate gemm failed"); return false;
            }
            st->cu.nvfp4_gemm_rec[i] = false;
        }
        if (!st->cu.nvfp4_main_ready[i] && st->cu.cuEventCreate(&st->cu.nvfp4_main_ready[i], 2u) != CUDA_SUCCESS) {
            RT_NVFP4_ERR("ERR_CUDA", "NVFP4 cuEventCreate main_ready failed"); return false;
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

static void rt_nvfp4_pack_slot(const RtSlot *s, RtNvSlotDesc *d) {
    memset(d, 0, sizeof(*d));
    if (!s) return;
    d->dev_ptr = (int64_t)(uint64_t)s->dev_ptr;
    d->numel = s->numel;
    d->nbytes = (int64_t)(uint64_t)s->nbytes;
    d->alloc_bytes = (int64_t)(uint64_t)s->alloc_bytes;
    d->dtype = (int64_t)s->dtype;
    d->elem_size = (int64_t)(uint64_t)rt_dtype_size(s->dtype);
    d->present = 1;
    d->slot_id = (int64_t)(uintptr_t)s;
}

static inline bool rt_nvfp4_fits(const RtSlot *s, RtDtype dt, uint64_t need) {
    RtNvSlotDesc d;
    rt_nvfp4_pack_slot(s, &d);
    return nv_as_slot_fits((const uint8_t *)&d, (int64_t)sizeof(d), (int64_t)dt, (int64_t)need, 1) != 0;
}

static inline bool rt_nvfp4_overlap(const RtSlot *a, const RtSlot *b) {
    RtNvSlotDesc da, db;
    rt_nvfp4_pack_slot(a, &da);
    rt_nvfp4_pack_slot(b, &db);
    return nv_as_slot_overlap((const uint8_t *)&da, (int64_t)sizeof(da),
                              (const uint8_t *)&db, (int64_t)sizeof(db)) != 0;
}

static inline uint16_t rt_nvfp4_f32_to_bf16_host(float f) {
    return rt_f32_to_bf16(f);
}

static bool rt_nvfp4_load_slots(RtState *st, char **a, int n, uint32_t opt_mask,
                                RtNvSlotDesc *ds, CUdeviceptr *ptrs) {
    for (int i = 0; i < n; ++i) {
        uint64_t h = 0;
        if (!rt_parse_u64(a[i], &h)) return false;
        if (h == 0) {
            if (((opt_mask >> i) & 1u) == 0u) return false;
            rt_nvfp4_pack_slot(NULL, &ds[i]);
            ptrs[i] = 0;
        } else {
            RtSlot *s = rt_lookup_handle(st, h);
            if (!s || !s->dev_ptr) return false;
            rt_nvfp4_pack_slot(s, &ds[i]);
            ptrs[i] = s->dev_ptr;
        }
    }
    return true;
}

static bool rt_nvfp4_parse_ints(char **a, int n, int64_t *out) {
    for (int i = 0; i < n; ++i) {
        int v = 0;
        if (!rt_parse_int(a[i], &v)) return false;
        out[i] = v;
    }
    return true;
}

static bool rt_nvfp4_plan(int64_t op, const RtNvArgsDesc *args, const RtNvSlotDesc *ds, int nslots,
                          RtNvPlanDesc *plan, const char *tag, char *errcode, char *errbuf, size_t errsz) {
    RtNvArgsDesc ar = *args;
    ar.op = op;
    memset(plan, 0, sizeof(*plan));
    if (nv_as_plan_op((const uint8_t *)&ar, (int64_t)sizeof(ar), (const uint8_t *)ds,
                      (int64_t)((size_t)nslots * sizeof(RtNvSlotDesc)),
                      (uint8_t *)plan, (int64_t)sizeof(*plan)) != 0) {
        RT_NVFP4_ERR("ERR_INVALID_ARG", "%s: invalid args, dtype, size, alignment or alias", tag);
        return false;
    }
    return true;
}

static int rt_nvfp4_launch_ex(RtState *st, int fn_idx, unsigned gx, unsigned gy, unsigned gz,
                              unsigned bx, unsigned smem_bytes, CUstream stream,
                              void **params, char *errcode, char *errbuf, size_t errsz) {
    if (gx == 0 || gy == 0 || gz == 0 || bx == 0) return 1;
    CUresult r = st->cu.cuLaunchKernel(st->cu.nvfp4_fn[fn_idx], gx, gy, gz, bx, 1u, 1u,
                                       smem_bytes, stream, params, NULL);
    if (r != CUDA_SUCCESS) { RT_NVFP4_ERR("ERR_CUDA", "NVFP4 kernel %d launch failed: %d", fn_idx, r); return -1; }
    st->cuda_launches++;
    return 1;
}

static int rt_nvfp4_launch_plan(RtState *st, const RtNvPlanDesc *pl, CUstream stream, void **params,
                                char *errcode, char *errbuf, size_t errsz) {
    return rt_nvfp4_launch_ex(st, (int)pl->fn_idx, (unsigned)pl->gx, (unsigned)pl->gy, (unsigned)pl->gz,
                              (unsigned)pl->bx, (unsigned)pl->smem, stream, params, errcode, errbuf, errsz);
}

static bool rt_nvfp4_parse_f32_arg(const char *s, bool pos_only, float *out) {
    double v = 0.0;
    if (!rt_nvfp4_parse_f64(s, &v) || !isfinite((float)v)) return false;
    if (pos_only && (!(v > 0.0) || !((float)v > 0.0f))) return false;
    *out = (float)v;
    return true;
}

static bool rt_nvfp4_prep(RtState *st, int64_t op, char **a, int ns, uint32_t opt_m, int ni,
                          CUdeviceptr *p, RtNvArgsDesc *ar, RtNvPlanDesc *pl, const char *tag,
                          char *errcode, char *errbuf, size_t errsz) {
    RtNvSlotDesc ds[9];
    if (!rt_nvfp4_load_slots(st, a, ns, opt_m, ds, p) || !rt_nvfp4_parse_ints(a + ns, ni, ar->d)) {
        RT_NVFP4_ERR("ERR_INVALID_ARG", "%s: invalid arguments", tag);
        return false;
    }
    return rt_nvfp4_plan(op, ar, ds, ns, pl, tag, errcode, errbuf, errsz) &&
           rt_nvfp4_ensure_module(st, errcode, errbuf, errsz);
}

static int rt_g4_embed_scale(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    CUdeviceptr p[3]; RtNvArgsDesc ar = {0}; RtNvPlanDesc pl; float sc = 0.0f;
    if (!rt_nvfp4_parse_f32_arg(a[5], false, &sc)) { RT_NVFP4_ERR("ERR_INVALID_ARG", "G4_EMBED_SCALE: bad scale"); return -1; }
    if (!rt_nvfp4_prep(st, RT_NV_OP_EMBED_SCALE, a, 3, 0u, 2, p, &ar, &pl, "G4_EMBED_SCALE", errcode, errbuf, errsz)) return -1;
    uint32_t um = (uint32_t)ar.d[0], uh = (uint32_t)ar.d[1], uv = (uint32_t)pl.aux0;
    void *params[] = {&p[0], &p[1], &p[2], &um, &uh, &uv, &sc};
    return rt_nvfp4_launch_plan(st, &pl, st->cu.stream, params, errcode, errbuf, errsz);
}

static int rt_g4_rmsnorm(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    CUdeviceptr p[3]; RtNvArgsDesc ar = {0}; RtNvPlanDesc pl; float eps = 0.0f;
    if (!rt_nvfp4_parse_f32_arg(a[5], true, &eps)) { RT_NVFP4_ERR("ERR_INVALID_ARG", "G4_RMSNORM: bad eps"); return -1; }
    if (!rt_nvfp4_prep(st, RT_NV_OP_RMSNORM, a, 3, 1u << 1, 2, p, &ar, &pl, "G4_RMSNORM", errcode, errbuf, errsz)) return -1;
    uint32_t um = (uint32_t)ar.d[0], ud = (uint32_t)ar.d[1];
    void *params[] = {&p[0], &p[1], &p[2], &um, &ud, &eps};
    return rt_nvfp4_launch_plan(st, &pl, st->cu.stream, params, errcode, errbuf, errsz);
}

static int rt_g4_post_norm_res(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    CUdeviceptr p[5]; RtNvArgsDesc ar = {0}; RtNvPlanDesc pl; float eps = 0.0f;
    if (!rt_nvfp4_parse_f32_arg(a[7], true, &eps)) { RT_NVFP4_ERR("ERR_INVALID_ARG", "G4_POST_NORM_RES: bad eps"); return -1; }
    if (!rt_nvfp4_prep(st, RT_NV_OP_POST_NORM_RES, a, 5, 1u << 3, 2, p, &ar, &pl, "G4_POST_NORM_RES", errcode, errbuf, errsz)) return -1;
    uint32_t um = (uint32_t)ar.d[0], ud = (uint32_t)ar.d[1];
    void *params[] = {&p[0], &p[1], &p[2], &p[3], &p[4], &um, &ud, &eps};
    return rt_nvfp4_launch_plan(st, &pl, st->cu.stream, params, errcode, errbuf, errsz);
}

static int rt_g4_softcap(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    CUdeviceptr p[2]; RtNvArgsDesc ar = {0}; RtNvPlanDesc pl; float cap = 0.0f;
    if (!rt_nvfp4_parse_f32_arg(a[4], true, &cap)) { RT_NVFP4_ERR("ERR_INVALID_ARG", "G4_SOFTCAP: bad cap"); return -1; }
    if (!rt_nvfp4_prep(st, RT_NV_OP_SOFTCAP, a, 2, 0u, 2, p, &ar, &pl, "G4_SOFTCAP", errcode, errbuf, errsz)) return -1;
    uint64_t n = (uint64_t)pl.aux0; void *params[] = {&p[0], &p[1], &n, &cap};
    return rt_nvfp4_launch_plan(st, &pl, st->cu.stream, params, errcode, errbuf, errsz);
}

static int rt_nvfp4_gemm_splitk(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    CUdeviceptr p[7]; RtNvArgsDesc ar = {0}; RtNvPlanDesc pl;
    if (!rt_nvfp4_prep(st, RT_NV_OP_SPLITK, a, 7, 1u << 4, 4, p, &ar, &pl, "NVFP4_GEMM_SPLITK_BF16", errcode, errbuf, errsz)) return -1;
    uint32_t um = (uint32_t)ar.d[0], un = (uint32_t)ar.d[1], uk = (uint32_t)ar.d[2], usp = (uint32_t)pl.aux0;
    void *p1[] = {&p[0], &p[1], &p[2], &p[3], &p[5], &um, &un, &uk, &usp};
    int rc = rt_nvfp4_launch_plan(st, &pl, st->cu.stream, p1, errcode, errbuf, errsz);
    if (rc != 1) return rc;
    unsigned long long mn_u64 = (unsigned long long)pl.aux1; void *p2[] = {&p[5], &p[4], &p[6], &mn_u64, &usp};
    return rt_nvfp4_launch_ex(st, (int)pl.fn_idx2, (unsigned)pl.gx2, 1u, 1u, (unsigned)pl.bx2, 0u, st->cu.stream, p2, errcode, errbuf, errsz);
}

static int rt_g4_post_norm_res_rmsnorm(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    CUdeviceptr p[7]; RtNvArgsDesc ar = {0}; RtNvPlanDesc pl; float eps = 0.0f;
    if (!rt_nvfp4_parse_f32_arg(a[9], true, &eps)) { RT_NVFP4_ERR("ERR_INVALID_ARG", "G4_POST_NORM_RES_RMSNORM: bad eps"); return -1; }
    if (!rt_nvfp4_prep(st, RT_NV_OP_POST_NORM_RMS, a, 7, 1u << 3, 2, p, &ar, &pl, "G4_POST_NORM_RES_RMSNORM", errcode, errbuf, errsz)) return -1;
    uint32_t um = (uint32_t)ar.d[0], ud = (uint32_t)ar.d[1];
    void *params[] = {&p[0], &p[1], &p[2], &p[3], &p[4], &p[5], &p[6], &um, &ud, &eps};
    return rt_nvfp4_launch_plan(st, &pl, st->cu.stream, params, errcode, errbuf, errsz);
}

static int rt_g4_rope_table(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    if (st->cu.is_capturing) { RT_NVFP4_ERR("ERR_CAPTURE", "G4_ROPE_TABLE is synchronous"); return -1; }
    RtNvSlotDesc ds[2]; CUdeviceptr p[2]; RtNvArgsDesc ar = {0}; RtNvPlanDesc pl;
    double theta = 0.0, partial = 0.0;
    if (!rt_nvfp4_load_slots(st, a, 2, 0u, ds, p) || !rt_nvfp4_parse_ints(a + 2, 2, ar.d) ||
        !rt_nvfp4_parse_f64(a[4], &theta) || !rt_nvfp4_parse_f64(a[5], &partial) ||
        !(theta > 0.0) || !(partial > 0.0) || partial > 1.0) {
        RT_NVFP4_ERR("ERR_INVALID_ARG", "G4_ROPE_TABLE expects cos sin max_pos head_dim theta partial"); return -1;
    }
    if (!rt_nvfp4_plan(RT_NV_OP_ROPE_TABLE, &ar, ds, 2, &pl, "G4_ROPE_TABLE", errcode, errbuf, errsz)) return -1;
    int max_pos = (int)ar.d[0], D = (int)ar.d[1], half = D / 2;
    int rope_angles = (int)(partial * (double)D * 0.5);
    if (rope_angles < 0) rope_angles = 0;
    if (rope_angles > half) rope_angles = half;
    size_t ne = (size_t)pl.aux0, nh = (size_t)max_pos * (size_t)half;
    double *inv = (double *)malloc((size_t)half * sizeof(double));
    float *fc = (float *)malloc(nh * sizeof(float)), *fs = (float *)malloc(nh * sizeof(float));
    uint16_t *hc = (uint16_t *)malloc(ne * sizeof(uint16_t)), *hs = (uint16_t *)malloc(ne * sizeof(uint16_t));
    if (!inv || !fc || !fs || !hc || !hs) {
        free(inv); free(fc); free(fs); free(hc); free(hs);
        RT_NVFP4_ERR("ERR_OOM", "G4_ROPE_TABLE: host allocation failed"); return -1;
    }
    for (int i = 0; i < half; ++i)
        inv[i] = (i < rope_angles) ? (1.0 / pow(theta, (double)(2 * i) / (double)D)) : 0.0;
    for (int pos = 0; pos < max_pos; ++pos) {
        for (int i = 0; i < half; ++i) {
            double ang = (double)pos * inv[i];
            fc[(size_t)pos * (size_t)half + (size_t)i] = (float)cos(ang);
            fs[(size_t)pos * (size_t)half + (size_t)i] = (float)sin(ang);
        }
    }
    int64_t ok1 = cmn_as_f32_to_lowp_buf((const uint8_t *)fc, (int64_t)(nh * 4u), (uint8_t *)hc, (int64_t)(nh * 2u), (int64_t)nh, 1) |
                  nv_as_rope_mirror_u16((uint8_t *)hc, (int64_t)(ne * 2u), max_pos, D);
    int64_t ok2 = cmn_as_f32_to_lowp_buf((const uint8_t *)fs, (int64_t)(nh * 4u), (uint8_t *)hs, (int64_t)(nh * 2u), (int64_t)nh, 1) |
                  nv_as_rope_mirror_u16((uint8_t *)hs, (int64_t)(ne * 2u), max_pos, D);
    CUresult r = (ok1 == 0 && ok2 == 0) ? st->cu.cuMemcpyHtoD_v2(p[0], hc, ne * 2u) : (CUresult)1;
    if (r == CUDA_SUCCESS) r = st->cu.cuMemcpyHtoD_v2(p[1], hs, ne * 2u);
    free(inv); free(fc); free(fs); free(hc); free(hs);
    if (r != CUDA_SUCCESS) { RT_NVFP4_ERR("ERR_CUDA", "G4_ROPE_TABLE HtoD copy failed: %d", r); return -1; }
    return 1;
}

static int rt_nvfp4_deq_async(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    if (st->cu.is_capturing) { RT_NVFP4_ERR("ERR_CAPTURE", "NVFP4_DEQ_ASYNC outside capture"); return -1; }
    RtNvSlotDesc ds[4]; CUdeviceptr p[4]; RtNvArgsDesc ar = {0}; RtNvPlanDesc pl; int slot = 0;
    if (!rt_nvfp4_load_slots(st, a, 4, 0u, ds, p) || !rt_nvfp4_parse_ints(a + 4, 2, ar.d) ||
        !rt_parse_int(a[6], &slot) || (slot != 0 && slot != 1)) { RT_NVFP4_ERR("ERR_INVALID_ARG", "NVFP4_DEQ_ASYNC: bad args"); return -1; }
    if (!rt_nvfp4_plan(RT_NV_OP_DEQUANT, &ar, ds, 4, &pl, "NVFP4_DEQ_ASYNC", errcode, errbuf, errsz) ||
        !rt_nvfp4_ensure_module(st, errcode, errbuf, errsz) || !rt_nvfp4_ensure_aux(st, errcode, errbuf, errsz)) return -1;
    if (st->cu.cuEventRecord(st->cu.nvfp4_main_ready[slot], st->cu.stream) != CUDA_SUCCESS ||
        (st->cu.cuStreamWaitEvent ? st->cu.cuStreamWaitEvent(st->cu.nvfp4_aux_stream, st->cu.nvfp4_main_ready[slot], 0u)
                                  : st->cu.cuEventSynchronize(st->cu.nvfp4_main_ready[slot])) != CUDA_SUCCESS) { RT_NVFP4_ERR("ERR_CUDA", "DEQ_ASYNC main sync"); return -1; }
    if (st->cu.nvfp4_gemm_rec[slot] &&
        (st->cu.cuStreamWaitEvent ? st->cu.cuStreamWaitEvent(st->cu.nvfp4_aux_stream, st->cu.nvfp4_gemm_done[slot], 0u)
                                  : st->cu.cuEventSynchronize(st->cu.nvfp4_gemm_done[slot])) != CUDA_SUCCESS) { RT_NVFP4_ERR("ERR_CUDA", "DEQ_ASYNC gemm sync"); return -1; }
    uint32_t un = (uint32_t)ar.d[0], uk = (uint32_t)ar.d[1]; void *params[] = {&p[0], &p[1], &p[2], &p[3], &un, &uk};
    int rc = rt_nvfp4_launch_plan(st, &pl, st->cu.nvfp4_aux_stream, params, errcode, errbuf, errsz);
    if (rc != 1) return rc;
    if (st->cu.cuEventRecord(st->cu.nvfp4_deq_done[slot], st->cu.nvfp4_aux_stream) != CUDA_SUCCESS) { RT_NVFP4_ERR("ERR_CUDA", "DEQ_ASYNC record"); return -1; }
    st->cu.nvfp4_deq_rec[slot] = true; return 1;
}

static int rt_nvfp4_run_dev(RtState *st, int vi, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtNvSlotDesc ds[9]; CUdeviceptr p[9]; RtNvArgsDesc ar = {0}; RtNvPlanDesc pl; float fv = 0.0f;
    switch (vi) {
        case 1: {
            if (!rt_nvfp4_prep(st, RT_NV_OP_DEQUANT, a, 4, 0u, 2, p, &ar, &pl, "NVFP4_DEQUANT", errcode, errbuf, errsz)) return -1;
            uint32_t un = (uint32_t)ar.d[0], uk = (uint32_t)ar.d[1]; void *pr[] = {&p[0], &p[1], &p[2], &p[3], &un, &uk};
            return rt_nvfp4_launch_plan(st, &pl, st->cu.stream, pr, errcode, errbuf, errsz);
        }
        case 2: case 3: {
            ar.d[0] = (vi == 3) ? 1 : 0;
            if (!rt_nvfp4_load_slots(st, a, 6, 1u << 4, ds, p) || !rt_nvfp4_parse_ints(a + 6, 3, ar.d + 1) ||
                !rt_nvfp4_plan(RT_NV_OP_MATMUL, &ar, ds, 6, &pl, "NVFP4 matmul", errcode, errbuf, errsz) ||
                !rt_nvfp4_ensure_module(st, errcode, errbuf, errsz)) { if (!errcode[0]) RT_NVFP4_ERR("ERR_INVALID_ARG", "NVFP4 matmul"); return -1; }
            uint32_t um = (uint32_t)ar.d[1], un = (uint32_t)ar.d[2], uk = (uint32_t)ar.d[3];
            if (pl.aux0 != 0) {
                int rc = rt_fp4_try_gemv_m1_fast(st, p[0], p[1], p[2], p[3], p[4], p[5], un, uk, errcode, errbuf, errsz);
                if (rc != 0) return rc;
                void *pr[] = {&p[0], &p[1], &p[2], &p[3], &p[4], &p[5], &un, &uk}; return rt_nvfp4_launch_plan(st, &pl, st->cu.stream, pr, errcode, errbuf, errsz);
            }
            void *pr[] = {&p[0], &p[1], &p[2], &p[3], &p[4], &p[5], &um, &un, &uk}; return rt_nvfp4_launch_plan(st, &pl, st->cu.stream, pr, errcode, errbuf, errsz);
        }
        case 7: {
            if (!rt_nvfp4_prep(st, RT_NV_OP_GEGLU, a, 3, 0u, 2, p, &ar, &pl, "G4_GEGLU", errcode, errbuf, errsz)) return -1;
            uint64_t n = (uint64_t)pl.aux0; void *pr[] = {&p[0], &p[1], &p[2], &n}; return rt_nvfp4_launch_plan(st, &pl, st->cu.stream, pr, errcode, errbuf, errsz);
        }
        case 10: {
            if (!rt_nvfp4_parse_f32_arg(a[20], true, &fv)) { RT_NVFP4_ERR("ERR_INVALID_ARG", "G4_QK_NORM_ROPE_KV: bad eps"); return -1; }
            if (!rt_nvfp4_prep(st, RT_NV_OP_QK_ROPE, a, 9, 1u << 8, 11, p, &ar, &pl, "G4_QK_NORM_ROPE_KV", errcode, errbuf, errsz)) return -1;
            uint32_t uB = (uint32_t)ar.d[0], uS = (uint32_t)ar.d[1], uHq = (uint32_t)ar.d[2], uHkv = (uint32_t)ar.d[3], uqo = (uint32_t)ar.d[5], uko = (uint32_t)ar.d[6], uvo = (uint32_t)ar.d[7], uqs = (uint32_t)ar.d[8], ucap = (uint32_t)ar.d[9], mp = (uint32_t)pl.aux0;
            void *pr[] = {&p[0], &p[1], &p[2], &p[3], &p[4], &p[5], &p[6], &p[7], &p[8], &uB, &uS, &uHq, &uHkv, &uqo, &uko, &uvo, &uqs, &ucap, &mp, &fv};
            return rt_nvfp4_launch_plan(st, &pl, st->cu.stream, pr, errcode, errbuf, errsz);
        }
        case 11: {
            if (!rt_nvfp4_parse_f32_arg(a[12], false, &fv)) { RT_NVFP4_ERR("ERR_INVALID_ARG", "G4_ATTN_PREFILL: bad scale"); return -1; }
            if (!rt_nvfp4_prep(st, RT_NV_OP_PREFILL, a, 4, 0u, 8, p, &ar, &pl, "G4_ATTN_PREFILL", errcode, errbuf, errsz)) return -1;
            uint32_t uB = (uint32_t)ar.d[0], uS = (uint32_t)ar.d[1], uHq = (uint32_t)ar.d[2], uHkv = (uint32_t)ar.d[3], uc = (uint32_t)ar.d[5], uw = (uint32_t)ar.d[6];
            void *pr[] = {&p[0], &p[1], &p[2], &p[3], &uB, &uS, &uHq, &uHkv, &uc, &uw, &fv}; return rt_nvfp4_launch_plan(st, &pl, st->cu.stream, pr, errcode, errbuf, errsz);
        }
        case 12: {
            if (!rt_nvfp4_parse_f32_arg(a[15], false, &fv)) { RT_NVFP4_ERR("ERR_INVALID_ARG", "G4_ATTN_DECODE: bad scale"); return -1; }
            if (!rt_nvfp4_prep(st, RT_NV_OP_DECODE, a, 7, (1u << 4) | (1u << 5), 8, p, &ar, &pl, "G4_ATTN_DECODE", errcode, errbuf, errsz)) return -1;
            uint32_t uB = (uint32_t)ar.d[0], uHq = (uint32_t)ar.d[1], uHkv = (uint32_t)ar.d[2], uD = (uint32_t)ar.d[3], uc = (uint32_t)ar.d[4], uw = (uint32_t)ar.d[5], usp = (uint32_t)ar.d[7];
            void *pr[] = {&p[0], &p[1], &p[2], &p[3], &p[4], &p[5], &p[6], &uB, &uHq, &uHkv, &uc, &uw, &usp, &fv};
            int rc = rt_nvfp4_launch_plan(st, &pl, st->cu.stream, pr, errcode, errbuf, errsz);
            if (rc != 1 || pl.fn_idx2 < 0) return rc;
            void *rpr[] = {&p[4], &p[5], &p[6], &uB, &uHq, &uD, &usp};
            return rt_nvfp4_launch_ex(st, (int)pl.fn_idx2, (unsigned)pl.gx2, 1u, 1u, (unsigned)pl.bx2, 0u, st->cu.stream, rpr, errcode, errbuf, errsz);
        }
        case 13: {
            if (!rt_nvfp4_prep(st, RT_NV_OP_STEP_INC, a, 1, 0u, 1, p, &ar, &pl, "G4_STEP_INC", errcode, errbuf, errsz)) return -1;
            uint32_t uB = (uint32_t)ar.d[0]; void *pr[] = {&p[0], &uB}; return rt_nvfp4_launch_plan(st, &pl, st->cu.stream, pr, errcode, errbuf, errsz);
        }
        case 14: {
            if (!rt_nvfp4_prep(st, RT_NV_OP_ARGMAX, a, 2, 0u, 2, p, &ar, &pl, "G4_ARGMAX", errcode, errbuf, errsz)) return -1;
            uint32_t uB = (uint32_t)ar.d[0], uV = (uint32_t)ar.d[1]; void *pr[] = {&p[0], &p[1], &uB, &uV}; return rt_nvfp4_launch_plan(st, &pl, st->cu.stream, pr, errcode, errbuf, errsz);
        }
        case 15: {
            if (!rt_nvfp4_prep(st, RT_NV_OP_KV_COPY, a, 2, 0u, 6, p, &ar, &pl, "G4_KV_COPY_RING", errcode, errbuf, errsz)) return -1;
            uint32_t uB = (uint32_t)ar.d[0], uH = (uint32_t)ar.d[1], uS = (uint32_t)ar.d[2], uc = (uint32_t)ar.d[3], uD = (uint32_t)ar.d[4], eb = (uint32_t)pl.aux0;
            void *pr[] = {&p[0], &p[1], &uB, &uH, &uS, &uc, &uD, &eb}; return rt_nvfp4_launch_plan(st, &pl, st->cu.stream, pr, errcode, errbuf, errsz);
        }
        case 16: {
            if (!rt_nvfp4_prep(st, RT_NV_OP_SLICE_LAST, a, 2, 0u, 3, p, &ar, &pl, "G4_SLICE_LAST_BF16", errcode, errbuf, errsz)) return -1;
            uint32_t uB = (uint32_t)ar.d[0], uS = (uint32_t)ar.d[1], uW = (uint32_t)ar.d[2]; void *pr[] = {&p[0], &p[1], &uB, &uS, &uW}; return rt_nvfp4_launch_plan(st, &pl, st->cu.stream, pr, errcode, errbuf, errsz);
        }
        case 17: {
            if (!rt_nvfp4_prep(st, RT_NV_OP_GATE_UP, a, 8, 0u, 3, p, &ar, &pl, "NVFP4_GATE_UP_GEGLU", errcode, errbuf, errsz)) return -1;
            uint32_t um = (uint32_t)ar.d[0], un = (uint32_t)ar.d[1], uk = (uint32_t)ar.d[2];
            if (um == 1u) { void *pr[] = {&p[0], &p[1], &p[2], &p[3], &p[4], &p[5], &p[6], &p[7], &un, &uk}; return rt_nvfp4_launch_plan(st, &pl, st->cu.stream, pr, errcode, errbuf, errsz); }
            void *pr[] = {&p[0], &p[1], &p[2], &p[3], &p[4], &p[5], &p[6], &p[7], &um, &un, &uk}; return rt_nvfp4_launch_plan(st, &pl, st->cu.stream, pr, errcode, errbuf, errsz);
        }
        case 21: case 22: {
            int slot = 0;
            if (st->cu.is_capturing) { RT_NVFP4_ERR("ERR_CAPTURE", "NVFP4_DEQ_WAIT/MARK outside capture"); return -1; }
            if (!rt_parse_int(a[0], &slot) || (slot != 0 && slot != 1)) { RT_NVFP4_ERR("ERR_INVALID_ARG", "expects slot(0|1)"); return -1; }
            if (vi == 21) {
                if (!st->cu.nvfp4_deq_rec[slot]) return 1;
                CUresult r = st->cu.cuStreamWaitEvent ? st->cu.cuStreamWaitEvent(st->cu.stream, st->cu.nvfp4_deq_done[slot], 0u) : st->cu.cuEventSynchronize(st->cu.nvfp4_deq_done[slot]);
                if (r != CUDA_SUCCESS) { RT_NVFP4_ERR("ERR_CUDA", "DEQ_WAIT failed: %d", r); return -1; }
                return 1;
            }
            if (!rt_nvfp4_ensure_aux(st, errcode, errbuf, errsz)) return -1;
            if (st->cu.cuEventRecord(st->cu.nvfp4_gemm_done[slot], st->cu.stream) != CUDA_SUCCESS) { RT_NVFP4_ERR("ERR_CUDA", "DEQ_MARK record"); return -1; }
            st->cu.nvfp4_gemm_rec[slot] = true; return 1;
        }
        case 23: {
            if (st->cu.is_capturing) { RT_NVFP4_ERR("ERR_CAPTURE", "NVFP4_DEQ_SYNC outside capture"); return -1; }
            for (int i = 0; i < 2; ++i) if (st->cu.nvfp4_deq_rec[i] && st->cu.cuStreamWaitEvent) (void)st->cu.cuStreamWaitEvent(st->cu.stream, st->cu.nvfp4_deq_done[i], 0u);
            if (st->cu.nvfp4_aux_stream) {
                if (st->cu.cuStreamSynchronize(st->cu.nvfp4_aux_stream) != CUDA_SUCCESS) { RT_NVFP4_ERR("ERR_CUDA", "DEQ_SYNC failed"); return -1; }
                st->cu.nvfp4_deq_rec[0] = st->cu.nvfp4_deq_rec[1] = false;
            }
            return 1;
        }
        default: {
            if (!rt_nvfp4_prep(st, RT_NV_OP_BF16_GEMV, a, 3, 0u, 2, p, &ar, &pl, "G4_BF16_GEMV_M1", errcode, errbuf, errsz)) return -1;
            uint32_t un = (uint32_t)ar.d[0], uk = (uint32_t)ar.d[1]; void *pr[] = {&p[0], &p[1], &p[2], &un, &uk};
            return rt_nvfp4_launch_plan(st, &pl, st->cu.stream, pr, errcode, errbuf, errsz);
        }
    }
}

static int rt_cuda_nvfp4_try_dispatch(RtState *st, const char *verb, char **toks, int ntoks,
                                      char *payload, size_t psz, char *errcode, char *errbuf, size_t errsz) {
    (void)psz;
    if (strncmp(verb, "NVFP4_", 6) != 0 && strncmp(verb, "G4_", 3) != 0) return 0;
    payload[0] = '\0';
    static const struct { const char *name; int nargs; } verbs[] = {
        {"NVFP4_PREPARE", 0}, {"NVFP4_DEQUANT_BF16", 6}, {"NVFP4_GEMV_BF16", 9}, {"NVFP4_GEMM_BF16", 9},
        {"G4_EMBED_SCALE", 6}, {"G4_RMSNORM", 6}, {"G4_POST_NORM_RES", 8}, {"G4_GEGLU", 5},
        {"G4_SOFTCAP", 5}, {"G4_ROPE_TABLE", 6}, {"G4_QK_NORM_ROPE_KV", 21}, {"G4_ATTN_PREFILL", 13},
        {"G4_ATTN_DECODE", 16}, {"G4_STEP_INC", 2}, {"G4_ARGMAX", 4}, {"G4_KV_COPY_RING", 8},
        {"G4_SLICE_LAST_BF16", 5}, {"NVFP4_GATE_UP_GEGLU_BF16", 11}, {"NVFP4_GEMM_SPLITK_BF16", 11},
        {"G4_POST_NORM_RES_RMSNORM", 10}, {"NVFP4_DEQ_ASYNC", 7}, {"NVFP4_DEQ_WAIT", 1},
        {"NVFP4_DEQ_MARK", 1}, {"NVFP4_DEQ_SYNC", 0}, {"G4_BF16_GEMV_M1", 5},
    };
    int vi = -1;
    for (int i = 0; i < (int)(sizeof(verbs) / sizeof(verbs[0])); ++i) if (strcmp(verb, verbs[i].name) == 0) { vi = i; break; }
    if (vi < 0) { RT_NVFP4_ERR("ERR_PARSE", "unknown NVFP4/G4 verb"); return -1; }
    if (ntoks != 3 + verbs[vi].nargs) { RT_NVFP4_ERR("ERR_PARSE", "%s expects %d args", verb, verbs[vi].nargs); return -1; }
    if (!rt_nvfp4_supported(st)) { RT_NVFP4_ERR("ERR_UNSUPPORTED", "NVFP4/G4 requires sm_80+ CUDA"); return -1; }
    char **a = toks + 3;
    switch (vi) {
        case 0: return (rt_nvfp4_ensure_module(st, errcode, errbuf, errsz) && rt_nvfp4_ensure_aux(st, errcode, errbuf, errsz)) ? 1 : -1;
        case 4: return rt_g4_embed_scale(st, a, errcode, errbuf, errsz);
        case 5: return rt_g4_rmsnorm(st, a, errcode, errbuf, errsz);
        case 6: return rt_g4_post_norm_res(st, a, errcode, errbuf, errsz);
        case 8: return rt_g4_softcap(st, a, errcode, errbuf, errsz);
        case 9: return rt_g4_rope_table(st, a, errcode, errbuf, errsz);
        case 18: return rt_nvfp4_gemm_splitk(st, a, errcode, errbuf, errsz);
        case 19: return rt_g4_post_norm_res_rmsnorm(st, a, errcode, errbuf, errsz);
        case 20: return rt_nvfp4_deq_async(st, a, errcode, errbuf, errsz);
        default: return rt_nvfp4_run_dev(st, vi, a, errcode, errbuf, errsz);
    }
}

#endif /* ALIEN_ML_RT_CUDA_NVFP4_H */
