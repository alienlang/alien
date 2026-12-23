#ifndef ALIEN_ML_RT_CUDA_NVFP4_H
#define ALIEN_ML_RT_CUDA_NVFP4_H

/* -------------------------------------------------------------------------
 * Native NVFP4 (E2M1 + FP8-E4M3 block-16 + FP32 macro-scale) and Gemma-4
 * hybrid dual-head-dim (D=256 sliding + D=512 global K==V) CUDA thin shell.
 *
 * Pure-CPU validation, overflow-checked sizing, alignment/overlap guards,
 * kernel selection, grid planning, and IEEE-754 RNE f32->bf16 / RoPE packing
 * live in freestanding Typed Alien-S (ext/ml/kernels/rt_nvfp4_leaves.aln and
 * ext/ml/kernels/rt_c8c_fp4_leaves.aln).
 * Pure-Alien PTX overlay (rt_cuda_nvfp4_ptx.h) is emitted by emit_ml_ptx.aln.
 * ------------------------------------------------------------------------- */

#include "rt_common.h"
#include <math.h>
#include <float.h>
#include <stddef.h>

#ifdef ALIEN_ML_HAVE_GENERATED_PTX
#ifndef ALIEN_ML_HAVE_C8C_QUANT_SAMPLING_LEAVES
#error "Wave C8C requires -DALIEN_ML_HAVE_C8C_QUANT_SAMPLING_LEAVES and rt_c8c_* leaf objects"
#endif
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

/* Pinned flat layouts matching NvSlot / NvArgs / NvPlan (rt_nvfp4_leaves.aln) and
 * C8cNvVerbSpec / C8cFp4LaunchHdr (rt_c8c_fp4_leaves.aln). */
typedef struct {
    int64_t dev_ptr, numel, nbytes, alloc_bytes, dtype, elem_size, present, slot_id;
} RtNvSlotDesc;

typedef struct {
    int64_t op, d[15];
} RtNvArgsDesc;

typedef struct {
    int64_t fn_idx, gx, gy, gz, bx, smem, fn_idx2, gx2, bx2, aux0, aux1, aux2, err_kind;
} RtNvPlanDesc;

typedef struct {
    int64_t vi, op, nslots, opt_mask, nints, farg_idx, farg_pos, nargs;
} RtNvC8cSpec;

typedef struct {
    int64_t nstage, use_m1_fast, fn1, gx1, gy1, gz1, bx1, smem1, np1, aux_emk;
    int64_t fn2, gx2, gy2, gz2, bx2, smem2, np2, rsv;
    uint8_t k1[24];
    uint64_t v1[24];
    uint8_t k2[8];
    uint64_t v2[8];
} RtNvC8cLaunch;

_Static_assert(sizeof(RtNvSlotDesc) == 64 && offsetof(RtNvSlotDesc, dtype) == 32 &&
               offsetof(RtNvSlotDesc, slot_id) == 56, "RtNvSlotDesc must match NvSlot");
_Static_assert(sizeof(RtNvArgsDesc) == 128 && offsetof(RtNvArgsDesc, d) == 8,
               "RtNvArgsDesc must match NvArgs");
_Static_assert(sizeof(RtNvPlanDesc) == 104 && offsetof(RtNvPlanDesc, fn_idx2) == 48 &&
               offsetof(RtNvPlanDesc, err_kind) == 96, "RtNvPlanDesc must match NvPlan");
_Static_assert(sizeof(RtNvC8cSpec) == 64 && offsetof(RtNvC8cSpec, nargs) == 56,
               "RtNvC8cSpec must match C8cNvVerbSpec");
_Static_assert(sizeof(RtNvC8cLaunch) == 432 && offsetof(RtNvC8cLaunch, k1) == 144 &&
               offsetof(RtNvC8cLaunch, v1) == 168 && offsetof(RtNvC8cLaunch, k2) == 360 &&
               offsetof(RtNvC8cLaunch, v2) == 368, "RtNvC8cLaunch must match C8cFp4LaunchHdr");

#ifndef ALIEN_ML_HAVE_W2F_LEAVES
#error "rt_cuda_nvfp4.h requires -DALIEN_ML_HAVE_W2F_LEAVES and rt_nvfp4_leaves.o"
#endif
extern int64_t nv_as_rope_mirror_u16(uint8_t *buf, int64_t buf_len, int64_t max_pos, int64_t dim);
extern int64_t nv_as_slot_fits(const uint8_t *slot, int64_t slot_len, int64_t dt, int64_t need, int64_t extra_al);
extern int64_t nv_as_slot_overlap(const uint8_t *a, int64_t a_len, const uint8_t *b, int64_t b_len);
extern int64_t nv_as_plan_op(const uint8_t *args, int64_t args_len, const uint8_t *slots, int64_t slots_len,
                             uint8_t *plan, int64_t plan_len);
extern int64_t c8c_nv_classify_verb(const uint8_t *verb, int64_t vlen, int64_t nargs, uint8_t *out, int64_t olen);
extern int64_t c8c_nv_check_f32(int64_t f64_bits, int64_t pos_only, uint8_t *out, int64_t olen);
extern int64_t c8c_nv_rope_prep(int64_t max_pos, int64_t dim, int64_t theta_bits, int64_t partial_bits,
                                uint8_t *out, int64_t olen);
extern int64_t c8c_nv_aux_state(int64_t ready_mask, int64_t is_cap);
extern int64_t c8c_nv_deq_guard(int64_t vi, int64_t slot, int64_t is_cap, int64_t deq_rec);
extern int64_t c8c_nv_build_launch(int64_t vi, const uint8_t *args, int64_t alen, const uint8_t *plan, int64_t plen,
                                   int64_t f32_bits, uint8_t *out, int64_t olen);

#define RT_NVFP4_ERR(...) rt_op_errf(errcode, errbuf, errsz, __VA_ARGS__)
#define RT_NVFP4_FAIL(...) (RT_NVFP4_ERR(__VA_ARGS__), -1)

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
    return RT_NVFP4_ERR("ERR_NO_CUDA", "NVFP4 built without generated PTX overlay");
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
    if (r != CUDA_SUCCESS)
        return RT_NVFP4_ERR("ERR_CUDA", "NVFP4 PTX module load failed: %d", r);
    for (int i = 0; i < RT_NVFP4_NFNS; ++i) {
        CUfunction fn = NULL;
        r = st->cu.cuModuleGetFunction(&fn, mod, names[i]);
        if (r != CUDA_SUCCESS) {
            st->cu.cuModuleUnload(mod);
            return RT_NVFP4_ERR("ERR_CUDA", "NVFP4 kernel %s missing: %d", names[i], r);
        }
        st->cu.nvfp4_fn[i] = fn;
    }
    if (!st->cu.cuFuncSetAttribute ||
        st->cu.cuFuncSetAttribute(st->cu.nvfp4_fn[RT_NVFP4_FN_PREFILL_D256_BF16],
                                  CU_FUNC_ATTRIBUTE_MAX_DYNAMIC_SHARED_SIZE_BYTES, 50688) != CUDA_SUCCESS ||
        st->cu.cuFuncSetAttribute(st->cu.nvfp4_fn[RT_NVFP4_FN_PREFILL_D512_BF16],
                                  CU_FUNC_ATTRIBUTE_MAX_DYNAMIC_SHARED_SIZE_BYTES, 74752) != CUDA_SUCCESS) {
        st->cu.cuModuleUnload(mod);
        return RT_NVFP4_ERR("ERR_CUDA", "NVFP4 FA2 cuFuncSetAttribute failed");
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
    int64_t mask = (st->cu.nvfp4_aux_stream ? 1 : 0) | (st->cu.nvfp4_deq_done[0] ? 2 : 0) |
                   (st->cu.nvfp4_deq_done[1] ? 4 : 0) | (st->cu.nvfp4_gemm_done[0] ? 8 : 0) |
                   (st->cu.nvfp4_gemm_done[1] ? 16 : 0) | (st->cu.nvfp4_main_ready[0] ? 32 : 0) |
                   (st->cu.nvfp4_main_ready[1] ? 64 : 0);
    int64_t as = c8c_nv_aux_state(mask, st->cu.is_capturing ? 1 : 0);
    if (as == 1) return true;
    if (as < 0) {
        RT_NVFP4_ERR("ERR_CAPTURE", "NVFP4 aux stream is cold; call NVFP4_PREPARE before capture");
        return false;
    }
    if (!st->cu.nvfp4_aux_stream && st->cu.cuStreamCreate(&st->cu.nvfp4_aux_stream, 1u) != CUDA_SUCCESS)
        return RT_NVFP4_ERR("ERR_CUDA", "NVFP4 aux cuStreamCreate failed");
    for (int i = 0; i < 2; ++i) {
        CUevent *evs[3] = {&st->cu.nvfp4_deq_done[i], &st->cu.nvfp4_gemm_done[i], &st->cu.nvfp4_main_ready[i]};
        bool *recs[3] = {&st->cu.nvfp4_deq_rec[i], &st->cu.nvfp4_gemm_rec[i], NULL};
        for (int j = 0; j < 3; ++j) {
            if (!*evs[j]) {
                if (st->cu.cuEventCreate(evs[j], 2u) != CUDA_SUCCESS) {
                    static const char *const event[] = {"deq", "gemm", "main_ready"};
                    return RT_NVFP4_ERR("ERR_CUDA", "NVFP4 cuEventCreate %s failed", event[j]);
                }
                if (recs[j]) *recs[j] = false;
            }
        }
    }
    return true;
}

static bool rt_nvfp4_parse_f64_bits(const char *s, double *out, int64_t *bits) {
    if (!s || !s[0]) return false;
    char *end = NULL;
    double v = strtod(s, &end);
    if (!end || *end != '\0') return false;
    uint64_t b = 0;
    memcpy(&b, &v, 8u);
    if (out) *out = v;
    if (bits) *bits = (int64_t)b;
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

static int rt_nvfp4_launch_stage(RtState *st, int fn_idx, unsigned gx, unsigned gy, unsigned gz,
                                 unsigned bx, unsigned smem, CUstream stream, const CUdeviceptr *p,
                                 const uint8_t *k, const uint64_t *v, int np,
                                 char *errcode, char *errbuf, size_t errsz) {
    if (gx == 0 || gy == 0 || gz == 0 || bx == 0) return 1;
    /* cuLaunchKernel copies argument bytes: integer and float immediates share their raw bits. */
    uint32_t bits[24];
    void *params[24];
    for (int i = 0; i < np; ++i) {
        bits[i] = (uint32_t)v[i];
        params[i] = k[i] == 0 ? (void *)&p[v[i]] : k[i] == 2 ? (void *)&v[i] : (void *)&bits[i];
    }
    CUresult r = st->cu.cuLaunchKernel(st->cu.nvfp4_fn[fn_idx], gx, gy, gz, bx, 1u, 1u,
                                       smem, stream, params, NULL);
    if (r != CUDA_SUCCESS)
        return RT_NVFP4_FAIL("ERR_CUDA", "NVFP4 kernel %d launch failed: %d", fn_idx, r);
    st->cuda_launches++;
    return 1;
}

static CUresult rt_nvfp4_wait_ev(RtState *st, CUstream stream, CUevent ev) {
    return st->cu.cuStreamWaitEvent ? st->cu.cuStreamWaitEvent(stream, ev, 0u) : st->cu.cuEventSynchronize(ev);
}

static int rt_nvfp4_exec_spec(RtState *st, const RtNvC8cSpec *sp, int deq_slot, char **a,
                              const char *verb, char *errcode, char *errbuf, size_t errsz) {
    const char *tag = sp->vi == 1 ? "NVFP4_DEQUANT" : sp->vi == 17 ? "NVFP4_GATE_UP_GEGLU" : verb;
    uint32_t fb = 0u;
    if (sp->farg_idx >= 0) {
        int64_t db = 0;
        if (!rt_nvfp4_parse_f64_bits(a[sp->farg_idx], NULL, &db) ||
            !c8c_nv_check_f32(db, sp->farg_pos, (uint8_t *)&fb, 4)) {
            const char *what = sp->vi == 8 ? "cap" : sp->farg_pos ? "eps" : "scale";
            return RT_NVFP4_FAIL("ERR_INVALID_ARG", "%s: bad %s", tag, what);
        }
    }
    RtNvSlotDesc ds[9];
    CUdeviceptr p[9];
    RtNvArgsDesc ar = {0};
    RtNvPlanDesc pl = {0};
    int int_off = (sp->vi == 2 || sp->vi == 3) ? 1 : 0;
    if (int_off) {
        ar.d[0] = sp->vi == 3;
        tag = "NVFP4 matmul";
    }
    if (!rt_nvfp4_load_slots(st, a, (int)sp->nslots, (uint32_t)sp->opt_mask, ds, p) ||
        !rt_nvfp4_parse_ints(a + sp->nslots, (int)sp->nints, ar.d + int_off))
        return RT_NVFP4_FAIL("ERR_INVALID_ARG", "%s%s", tag, int_off ? "" : deq_slot >= 0 ? ": bad args" : ": invalid arguments");
    ar.op = sp->op;
    if (nv_as_plan_op((const uint8_t *)&ar, (int64_t)sizeof(ar), (const uint8_t *)ds,
                      (int64_t)((size_t)sp->nslots * sizeof(RtNvSlotDesc)),
                      (uint8_t *)&pl, (int64_t)sizeof(pl)) != 0)
        return RT_NVFP4_FAIL("ERR_INVALID_ARG", "%s: invalid args, dtype, size, alignment or alias", tag);
    if (!rt_nvfp4_ensure_module(st, errcode, errbuf, errsz)) return -1;
    CUstream stream = st->cu.stream;
    if (deq_slot >= 0) {
        if (!rt_nvfp4_ensure_aux(st, errcode, errbuf, errsz)) return -1;
        if (st->cu.cuEventRecord(st->cu.nvfp4_main_ready[deq_slot], st->cu.stream) != CUDA_SUCCESS ||
            rt_nvfp4_wait_ev(st, st->cu.nvfp4_aux_stream, st->cu.nvfp4_main_ready[deq_slot]) != CUDA_SUCCESS)
            return RT_NVFP4_FAIL("ERR_CUDA", "DEQ_ASYNC main sync");
        if (st->cu.nvfp4_gemm_rec[deq_slot] &&
            rt_nvfp4_wait_ev(st, st->cu.nvfp4_aux_stream, st->cu.nvfp4_gemm_done[deq_slot]) != CUDA_SUCCESS)
            return RT_NVFP4_FAIL("ERR_CUDA", "DEQ_ASYNC gemm sync");
        stream = st->cu.nvfp4_aux_stream;
    }
    RtNvC8cLaunch kd;
    if (c8c_nv_build_launch(sp->vi, (const uint8_t *)&ar, (int64_t)sizeof(ar), (const uint8_t *)&pl,
                            (int64_t)sizeof(pl), (int64_t)fb, (uint8_t *)&kd, (int64_t)sizeof(kd)) != 0)
        return RT_NVFP4_FAIL("ERR_INVALID_ARG", "NVFP4/G4 launch build failed");
    if (kd.use_m1_fast) {
        int rc = rt_fp4_try_gemv_m1_fast(st, p[0], p[1], p[2], p[3], p[4], p[5],
                                         (uint32_t)ar.d[2], (uint32_t)ar.d[3], errcode, errbuf, errsz);
        if (rc != 0) return rc;
    }
    int rc = rt_nvfp4_launch_stage(st, (int)kd.fn1, (unsigned)kd.gx1, (unsigned)kd.gy1, (unsigned)kd.gz1,
                                   (unsigned)kd.bx1, (unsigned)kd.smem1, stream, p,
                                   kd.k1, kd.v1, (int)kd.np1, errcode, errbuf, errsz);
    if (rc != 1) return rc;
    if (deq_slot >= 0) {
        if (st->cu.cuEventRecord(st->cu.nvfp4_deq_done[deq_slot], stream) != CUDA_SUCCESS)
            return RT_NVFP4_FAIL("ERR_CUDA", "DEQ_ASYNC record");
        st->cu.nvfp4_deq_rec[deq_slot] = true;
        return 1;
    }
    if (kd.nstage < 2) return 1;
    return rt_nvfp4_launch_stage(st, (int)kd.fn2, (unsigned)kd.gx2, (unsigned)kd.gy2, (unsigned)kd.gz2,
                                 (unsigned)kd.bx2, (unsigned)kd.smem2, stream, p,
                                 kd.k2, kd.v2, (int)kd.np2, errcode, errbuf, errsz);
}

static int rt_nvfp4_exec_verb_name(RtState *st, const char *verb, int nargs, char **a,
                                   char *errcode, char *errbuf, size_t errsz) {
    RtNvC8cSpec sp;
    if (c8c_nv_classify_verb((const uint8_t *)verb, (int64_t)strnlen(verb, 33u), nargs,
                             (uint8_t *)&sp, (int64_t)sizeof(sp)) != 1)
        return RT_NVFP4_FAIL("ERR_INVALID_ARG", "%.32s: bad arguments", verb);
    return rt_nvfp4_exec_spec(st, &sp, -1, a, verb, errcode, errbuf, errsz);
}

static inline int rt_g4_embed_scale(RtState *st, char **a, char *ec, char *eb, size_t ez) {
    return rt_nvfp4_exec_verb_name(st, "G4_EMBED_SCALE", 6, a, ec, eb, ez);
}
static inline int rt_g4_rmsnorm(RtState *st, char **a, char *ec, char *eb, size_t ez) {
    return rt_nvfp4_exec_verb_name(st, "G4_RMSNORM", 6, a, ec, eb, ez);
}
static inline int rt_g4_post_norm_res(RtState *st, char **a, char *ec, char *eb, size_t ez) {
    return rt_nvfp4_exec_verb_name(st, "G4_POST_NORM_RES", 8, a, ec, eb, ez);
}
static inline int rt_g4_softcap(RtState *st, char **a, char *ec, char *eb, size_t ez) {
    return rt_nvfp4_exec_verb_name(st, "G4_SOFTCAP", 5, a, ec, eb, ez);
}
static inline int rt_nvfp4_gemm_splitk(RtState *st, char **a, char *ec, char *eb, size_t ez) {
    return rt_nvfp4_exec_verb_name(st, "NVFP4_GEMM_SPLITK_BF16", 11, a, ec, eb, ez);
}
static inline int rt_g4_post_norm_res_rmsnorm(RtState *st, char **a, char *ec, char *eb, size_t ez) {
    return rt_nvfp4_exec_verb_name(st, "G4_POST_NORM_RES_RMSNORM", 10, a, ec, eb, ez);
}

static int rt_g4_rope_table(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    if (st->cu.is_capturing)
        return RT_NVFP4_FAIL("ERR_CAPTURE", "G4_ROPE_TABLE is synchronous");
    RtNvSlotDesc ds[2];
    CUdeviceptr p[2];
    RtNvArgsDesc ar = {0};
    RtNvPlanDesc pl = {0};
    double theta = 0.0, partial = 0.0;
    int64_t tb = 0, pb = 0, rp[3] = {0};
    if (!rt_nvfp4_load_slots(st, a, 2, 0u, ds, p) || !rt_nvfp4_parse_ints(a + 2, 2, ar.d) ||
        !rt_nvfp4_parse_f64_bits(a[4], &theta, &tb) || !rt_nvfp4_parse_f64_bits(a[5], &partial, &pb) ||
        c8c_nv_rope_prep(ar.d[0], ar.d[1], tb, pb, (uint8_t *)rp, (int64_t)sizeof(rp)) != 1)
        return RT_NVFP4_FAIL("ERR_INVALID_ARG", "G4_ROPE_TABLE expects cos sin max_pos head_dim theta partial");
    ar.op = RT_NV_OP_ROPE_TABLE;
    if (nv_as_plan_op((const uint8_t *)&ar, (int64_t)sizeof(ar), (const uint8_t *)ds,
                      (int64_t)(2u * sizeof(RtNvSlotDesc)), (uint8_t *)&pl, (int64_t)sizeof(pl)) != 0)
        return RT_NVFP4_FAIL("ERR_INVALID_ARG", "G4_ROPE_TABLE: invalid args, dtype, size, alignment or alias");
    int max_pos = (int)ar.d[0], D = (int)ar.d[1], half = (int)rp[0], rope_angles = (int)rp[1];
    size_t ne = (size_t)pl.aux0, nh = (size_t)rp[2];
    double *inv = (double *)malloc((size_t)half * sizeof(double));
    float *fc = (float *)malloc(nh * sizeof(float)), *fs = (float *)malloc(nh * sizeof(float));
    uint16_t *hc = (uint16_t *)malloc(ne * sizeof(uint16_t)), *hs = (uint16_t *)malloc(ne * sizeof(uint16_t));
    if (!inv || !fc || !fs || !hc || !hs) {
        free(inv);
        free(fc);
        free(fs);
        free(hc);
        free(hs);
        return RT_NVFP4_FAIL("ERR_OOM", "G4_ROPE_TABLE: host allocation failed");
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
    free(inv);
    free(fc);
    free(fs);
    free(hc);
    free(hs);
    if (r != CUDA_SUCCESS)
        return RT_NVFP4_FAIL("ERR_CUDA", "G4_ROPE_TABLE HtoD copy failed: %d", r);
    return 1;
}

static int rt_nvfp4_deq_op(RtState *st, const RtNvC8cSpec *sp, char **a, char *errcode, char *errbuf, size_t errsz) {
    int vi = (int)sp->vi, slot = 0;
    bool cap = st->cu.is_capturing;
    if (!cap && vi != 23 && !rt_parse_int(a[vi == 20 ? 6 : 0], &slot)) slot = -1;
    bool rec = !cap && (unsigned)slot < 2 && st->cu.nvfp4_deq_rec[slot];
    int64_t g = c8c_nv_deq_guard(vi, slot, cap, rec);
    if (g == -1)
        return RT_NVFP4_FAIL("ERR_CAPTURE", "NVFP4_DEQ_%s outside capture", vi == 20 ? "ASYNC" : vi == 23 ? "SYNC" : "WAIT/MARK");
    if (g == -2)
        return RT_NVFP4_FAIL("ERR_INVALID_ARG", "%s", vi == 20 ? "NVFP4_DEQ_ASYNC: bad args" : "expects slot(0|1)");
    if (g == 0) return 1;
    if (vi == 20) return rt_nvfp4_exec_spec(st, sp, slot, a, "NVFP4_DEQ_ASYNC", errcode, errbuf, errsz);
    if (vi == 21) {
        CUresult r = rt_nvfp4_wait_ev(st, st->cu.stream, st->cu.nvfp4_deq_done[slot]);
        if (r != CUDA_SUCCESS)
            return RT_NVFP4_FAIL("ERR_CUDA", "DEQ_WAIT failed: %d", r);
        return 1;
    }
    if (vi == 22) {
        if (!rt_nvfp4_ensure_aux(st, errcode, errbuf, errsz)) return -1;
        if (st->cu.cuEventRecord(st->cu.nvfp4_gemm_done[slot], st->cu.stream) != CUDA_SUCCESS)
            return RT_NVFP4_FAIL("ERR_CUDA", "DEQ_MARK record");
        st->cu.nvfp4_gemm_rec[slot] = true;
        return 1;
    }
    for (int i = 0; i < 2; ++i)
        if (st->cu.nvfp4_deq_rec[i] && st->cu.cuStreamWaitEvent)
            (void)st->cu.cuStreamWaitEvent(st->cu.stream, st->cu.nvfp4_deq_done[i], 0u);
    if (st->cu.nvfp4_aux_stream) {
        if (st->cu.cuStreamSynchronize(st->cu.nvfp4_aux_stream) != CUDA_SUCCESS)
            return RT_NVFP4_FAIL("ERR_CUDA", "DEQ_SYNC failed");
        st->cu.nvfp4_deq_rec[0] = st->cu.nvfp4_deq_rec[1] = false;
    }
    return 1;
}

static int rt_cuda_nvfp4_try_dispatch(RtState *st, const char *verb, char **toks, int ntoks,
                                      char *payload, size_t psz, char *errcode, char *errbuf, size_t errsz) {
    (void)psz;
    RtNvC8cSpec sp;
    int64_t cls = c8c_nv_classify_verb((const uint8_t *)verb, (int64_t)strnlen(verb, 33u), (int64_t)(ntoks - 3),
                                       (uint8_t *)&sp, (int64_t)sizeof(sp));
    if (cls == 0) return 0;
    payload[0] = '\0';
    if (cls == -2)
        return RT_NVFP4_FAIL("ERR_PARSE", "unknown NVFP4/G4 verb");
    if (cls == -1)
        return RT_NVFP4_FAIL("ERR_PARSE", "%s expects %lld args", verb, (long long)sp.nargs);
    if (!rt_nvfp4_supported(st))
        return RT_NVFP4_FAIL("ERR_UNSUPPORTED", "NVFP4/G4 requires sm_80+ CUDA");
    char **a = toks + 3;
    if (sp.vi == 0)
        return (rt_nvfp4_ensure_module(st, errcode, errbuf, errsz) &&
                rt_nvfp4_ensure_aux(st, errcode, errbuf, errsz)) ? 1 : -1;
    if (sp.vi == 9) return rt_g4_rope_table(st, a, errcode, errbuf, errsz);
    if (sp.vi >= 20 && sp.vi <= 23) return rt_nvfp4_deq_op(st, &sp, a, errcode, errbuf, errsz);
    return rt_nvfp4_exec_spec(st, &sp, -1, a, verb, errcode, errbuf, errsz);
}

#undef RT_NVFP4_FAIL
#undef RT_NVFP4_ERR
#endif /* ALIEN_ML_RT_CUDA_NVFP4_H */
