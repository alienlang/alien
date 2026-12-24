#ifndef ALIEN_ML_RT_CUDA_KIMI_FP8_H
#define ALIEN_ML_RT_CUDA_KIMI_FP8_H

#ifndef ALIEN_ML_HAVE_W10C_CUDA_ATTN_OPT_LEAVES
#error "ext/ml/rt_cuda_kimi_fp8.h requires -DALIEN_ML_HAVE_W10C_CUDA_ATTN_OPT_LEAVES and rt_w10c_cuda_attn_opt_leaves_{a,b,c}.o"
#endif

/* -------------------------------------------------------------------------
 * Blockwise FP8-E4M3 checkpoints and wide (E <= 512) MoE routing for DeepSeek-V3-architecture models (Wave 6,
 * Kimi-K2: 384 routed experts, top-8, FP8 weights with [128, 128] weight_scale_inv blocks). lib/ml/
 * kimi_k2_1t_tp8.aln drives the loaders; lib/ml/deepseek_r1_tp8.aln switches to the KIMI_ compute verbs when a
 * layer has more than 256 (local) experts.
 *
 * FP8 format: a weight NAME.weight of dtype F8_E4M3 (OCP "fn" encoding: bias 7, subnormals, no infinities,
 * S.1111.111 = NaN) and NAME.weight_scale_inv (F32 [ceil(R / 128), ceil(C / 128)]); element (r, c) is
 * e4m3(NAME.weight[r, c]) * NAME.weight_scale_inv[r / 128, c / 128].
 *   DS_FP8_TO_BF16 forms that product in f32 (exact decode, one mul.rn) and rounds it once to bf16 (or keeps f32), so
 *     it matches a NumPy float32 reference bit for bit.
 *   DS_FP8_TO_W4T quantizes the f32 product directly to the W4T (L3 layout) format with f32 group-128 scales using
 *     exactly st_quant_w4's symmetric INT4 rule (scale = amax / 7 with IEEE division, q = rint(w / scale) clamped to
 *     [-8, 7], zero point 8). A W4 group of 128 columns lies inside one 128 x 128 FP8 block, so each group reads one
 *     weight_scale_inv scalar. The result equals SAFETENSORS_LOAD_QUANT_W4 of the f32-dequantized weight.
 *
 * RPC verbs (rt_cuda_kimi_try_dispatch, consulted before the DS_ dispatcher). Launch verbs are stream-ordered and
 * CUDA-Graph capturable after KIMI_PREPARE; loaders are synchronous and rejected during capture. Every slot is bounds-,
 * dtype- and 16-byte-alignment-checked with overflow-checked products, and outputs may not alias inputs. All verb,
 * shape, alignment, overlap, staging, and grid validation runs in freestanding Typed Alien-S (w10c_km_*).
 *   KIMI_PREPARE                                       loads this module and the DS / Q3 modules the wide verbs use
 *   DS_FP8_TO_BF16 src scale out N K                   u8 src [N, K] + f32 scale [ceil(N/128), ceil(K/128)] -> bf16|f32
 *   DS_FP8_TO_W4T src scale packed scales N K           -> W4T u32 packed + f32 scales [N, K / 128] (N % 16, K % 128)
 *   KIMI_LOAD_WINDOW fid name[@r0:nr:c0:nc] dst off    DS_LOAD_WINDOW that dequantizes F8_E4M3 weights on the GPU
 *   KIMI_LOAD_MOE_FP8_W4 fid layer E e0 I i0 I_full D gu_p gu_s dn_p dn_s
 *       DS_LOAD_MOE_W4's contract for FP8 experts: experts e0 .. e0 + E - 1 streamed shard -> GPU -> W4T (gate / up rows
 *       and down columns [i0, i0 + I) of I_full), no host-side dequantization
 *   KIMI_ROUTE logits bias ids wts T E ngroup topk_group K norm rscale        DS_ROUTE for E <= 512
 *   KIMI_ROUTER_GEMV x w logits T E D                                         Q3_MOE_ROUTER_GEMV_BF16 for E <= 512
 *   KIMI_MOE_GU_W4 x packed scales ids inter T I D E K                        DS_MOE_GU_W4 for E <= 512
 *   KIMI_MOE_W4_GATE_UP_SILU x pgu sgu ids offs|0 pairs|0 inter T I D E K     Q3 contract for E <= 512
 *   KIMI_MOE_W4_DOWN_ACC inter pdn sdn ids wts offs|0 pairs|0 dtmp|0 out T D I E K
 *   KIMI_EMBED_VP table ids out N D v0 vl          vocab-parallel embedding rows (zeros for other ranks' IDs)
 * The wide MoE verbs reuse the E-agnostic Q3 / DS expert kernels; only the router (one thread per expert) and the
 * token grouping (shared-memory counters) needed E <= 512 versions (kimi_route, kimi_moe_group).
 *
 * Pure-Alien PTX overlay (rt_cuda_kimi_fp8_ptx.h) is emitted at build time by
 * ext/ml/kernels/emit_ml_ptx.aln from ext/ml/kernels/emit_kimi_fp8.aln (PTX 7.0, sm_80+; 0 .local).
 * ------------------------------------------------------------------------- */

#include "rt_common.h"

#ifdef ALIEN_ML_HAVE_GENERATED_PTX
#include "rt_cuda_kimi_fp8_ptx.h"
#endif

enum { RT_KM_FN_DEQ, RT_KM_FN_W4, RT_KM_FN_ROUTE, RT_KM_FN_GROUP, RT_KM_FN_EMBED, RT_KM_FN_COUNT };

typedef struct {
    CUmodule mod;
    CUfunction fn[RT_KM_FN_COUNT];
} RtKimiState;

typedef struct {
    uint64_t ptr, nbytes;
    int64_t numel;
    uint64_t meta;
} W10cKmSlot;

typedef struct {
    int64_t sp, out_f32, grid_x, w4_blocks, codes_bytes;
    int64_t pack_words, sc_bytes, dst_byte_off, r0_mod, c0_mod;
} W10cKmFp8Plan;

typedef struct {
    int64_t rb0, rb_cnt, cb0, cb_cnt, sp, r0_mod, c0_mod, launch_grid;
} W10cKmStagePlan;

typedef struct {
    int64_t guw, dnw, gus, dns, raw_bytes, sc_bytes, codes_bytes, err_kind, pad0, pad1;
} W10cKmMoeLoadPlan;

typedef struct {
    int64_t grouped, gx1, gy1, bx1, gx2, gy2, bx2, d8, err_kind, pad0;
} W10cKmMoeExecPlan;

#define RT_KM_ERR(code, ...) do { strcpy(errcode, code); snprintf(errbuf, errsz, __VA_ARGS__); } while (0)
#define RT_KM_MAX_E 512

#define KM_OFF(T, f, o) (offsetof(T, f) == (o))
_Static_assert(sizeof(W10cKmSlot) == 32 && KM_OFF(W10cKmSlot, ptr, 0) && KM_OFF(W10cKmSlot, nbytes, 8) &&
               KM_OFF(W10cKmSlot, numel, 16) && KM_OFF(W10cKmSlot, meta, 24) &&
               sizeof(W10cKmFp8Plan) == 80 && KM_OFF(W10cKmFp8Plan, sp, 0) && KM_OFF(W10cKmFp8Plan, out_f32, 8) &&
               KM_OFF(W10cKmFp8Plan, grid_x, 16) && KM_OFF(W10cKmFp8Plan, w4_blocks, 24) &&
               KM_OFF(W10cKmFp8Plan, codes_bytes, 32) && KM_OFF(W10cKmFp8Plan, pack_words, 40) &&
               KM_OFF(W10cKmFp8Plan, sc_bytes, 48) && KM_OFF(W10cKmFp8Plan, dst_byte_off, 56) &&
               KM_OFF(W10cKmFp8Plan, r0_mod, 64) && KM_OFF(W10cKmFp8Plan, c0_mod, 72) &&
               sizeof(W10cKmStagePlan) == 64 && KM_OFF(W10cKmStagePlan, rb0, 0) &&
               KM_OFF(W10cKmStagePlan, rb_cnt, 8) && KM_OFF(W10cKmStagePlan, cb0, 16) &&
               KM_OFF(W10cKmStagePlan, cb_cnt, 24) && KM_OFF(W10cKmStagePlan, sp, 32) &&
               KM_OFF(W10cKmStagePlan, r0_mod, 40) && KM_OFF(W10cKmStagePlan, c0_mod, 48) &&
               KM_OFF(W10cKmStagePlan, launch_grid, 56) &&
               sizeof(W10cKmMoeLoadPlan) == 80 && KM_OFF(W10cKmMoeLoadPlan, guw, 0) &&
               KM_OFF(W10cKmMoeLoadPlan, dnw, 8) && KM_OFF(W10cKmMoeLoadPlan, gus, 16) &&
               KM_OFF(W10cKmMoeLoadPlan, dns, 24) && KM_OFF(W10cKmMoeLoadPlan, raw_bytes, 32) &&
               KM_OFF(W10cKmMoeLoadPlan, sc_bytes, 40) && KM_OFF(W10cKmMoeLoadPlan, codes_bytes, 48) &&
               sizeof(W10cKmMoeExecPlan) == 80 && KM_OFF(W10cKmMoeExecPlan, grouped, 0) &&
               KM_OFF(W10cKmMoeExecPlan, gx1, 8) && KM_OFF(W10cKmMoeExecPlan, gy1, 16) &&
               KM_OFF(W10cKmMoeExecPlan, bx1, 24) && KM_OFF(W10cKmMoeExecPlan, gx2, 32) &&
               KM_OFF(W10cKmMoeExecPlan, gy2, 40) && KM_OFF(W10cKmMoeExecPlan, bx2, 48) &&
               KM_OFF(W10cKmMoeExecPlan, d8, 56) && RT_KM_MAX_E == 512 &&
               DT_F32 == 0 && DT_I32 == 2 && DT_U32 == 3 && DT_BF16 == 8 && DT_U8 == 9,
               "W10C kimi_fp8 ABI layouts and constants must match rt_w10c_cuda_attn_opt_leaves_c.aln");
#undef KM_OFF

extern int64_t w10c_km_classify_verb(const uint8_t *v, int64_t vn, int64_t ntoks, uint8_t *out_nargs, int64_t on);
extern int64_t w10c_km_scale_name(const uint8_t *name, int64_t nl, int64_t rank, uint8_t *out, int64_t on);
extern int64_t w10c_km_scale_shape_ok(int64_t wr, int64_t wc, int64_t s_rt_dt, int64_t s_rank, int64_t sr, int64_t sc);
extern int64_t w10c_km_stage_plan(int64_t r0, int64_t nr, int64_t c0, int64_t nc, int64_t want_w4,
                                  uint8_t *out, int64_t on);
extern int64_t w10c_km_fp8_op_plan(int64_t is_w4t, int64_t N, int64_t K, const uint8_t *slots, int64_t sn,
                                   uint8_t *out, int64_t on);
extern int64_t w10c_km_load_window_plan(int64_t r0, int64_t nr, int64_t c0, int64_t nc, int64_t off,
                                        const uint8_t *dst_slot, int64_t sn, uint8_t *out, int64_t on);
extern int64_t w10c_km_load_moe_plan(const uint8_t *dims, int64_t dn, const uint8_t *slots, int64_t sn,
                                     uint8_t *out, int64_t on);
extern int64_t w10c_km_expert_name(int64_t layer, int64_t ge, int64_t proj, uint8_t *out, int64_t on);
extern int64_t w10c_km_route_plan(const uint8_t *dims, int64_t dn, int64_t rscale_bits,
                                  const uint8_t *slots, int64_t sn);
extern int64_t w10c_km_moe_embed_plan(int64_t kind, const uint8_t *dims, int64_t dn,
                                      const uint8_t *slots, int64_t sn, uint8_t *out, int64_t on);

static void rt_km_pack_slots(RtSlot *const *s, int n, W10cKmSlot *out) {
    for (int i = 0; i < n; ++i) {
        memset(&out[i], 0, sizeof(out[i]));
        if (!s[i]) continue;
        out[i].ptr = (uint64_t)s[i]->dev_ptr;
        out[i].nbytes = (uint64_t)s[i]->nbytes;
        out[i].numel = s[i]->numel;
        out[i].meta = ((uint64_t)s[i]->dtype & 0xffu) | ((uint64_t)(s[i]->is_cuda ? 1u : 0u) << 8) | (UINT64_C(1) << 9);
    }
}

/* Loads the module once per session (never during a capture). */
static bool rt_km_ensure_module(RtState *st, char *errcode, char *errbuf, size_t errsz) {
    RtKimiState *km = (RtKimiState *)st->km_state;
    if (km && km->mod) return true;
    if (st->cu.is_capturing) {
        RT_KM_ERR("ERR_CAPTURE", "run KIMI_PREPARE before CUDA Graph capture");
        return false;
    }
    if (!km) {
        km = (RtKimiState *)calloc(1, sizeof(*km));
        if (!km) {
            RT_KM_ERR("ERR_OOM", "Kimi FP8 state allocation failed");
            return false;
        }
        st->km_state = km;
    }
#ifndef ALIEN_ML_HAVE_GENERATED_PTX
    RT_KM_ERR("ERR_NO_CUDA", "Kimi FP8 built without generated PTX overlay");
    return false;
#else
    static const char *const names[RT_KM_FN_COUNT] = {
        "ds_fp8_to_bf16", "ds_fp8_to_w4", "kimi_route", "kimi_moe_group", "kimi_embed_vp"
    };
    CUmodule mod = NULL;
    bool ok = st->cu.cuModuleLoadDataEx(&mod, RT_KIMI_PTX, 0, NULL, NULL) == CUDA_SUCCESS && mod;
    for (int i = 0; ok && i < RT_KM_FN_COUNT; ++i)
        ok = st->cu.cuModuleGetFunction(&km->fn[i], mod, names[i]) == CUDA_SUCCESS;
    if (!ok) {
        if (mod && st->cu.cuModuleUnload) (void)st->cu.cuModuleUnload(mod);
        memset(km, 0, sizeof(*km));
        RT_KM_ERR("ERR_CUDA", "Kimi FP8 module load failed");
        return false;
    }
    km->mod = mod;
    return true;
#endif
}

static int rt_km_launch(RtState *st, int fn, unsigned gx, unsigned gy, unsigned bx, void **params, char *errcode,
                        char *errbuf, size_t errsz) {
    RtKimiState *km = (RtKimiState *)st->km_state;
    CUresult r = st->cu.cuLaunchKernel(km->fn[fn], gx, gy, 1u, bx, 1u, 1u, 0u, st->cu.stream, params, NULL);
    if (r != CUDA_SUCCESS) {
        RT_KM_ERR("ERR_CUDA", "Kimi kernel %d launch failed: %d", fn, (int)r);
        return -1;
    }
    st->cuda_launches++;
    return 1;
}

/* Launches ds_fp8_to_bf16 over a dense window [nr, nc]; sc points at the window's first scale block. */
static bool rt_km_deq_launch(RtState *st, CUdeviceptr src, CUdeviceptr sc, CUdeviceptr out, uint32_t nr, uint32_t nc,
                             uint32_t r0, uint32_t c0, uint32_t sp, uint32_t out_f32, unsigned gx,
                             char *errcode, char *errbuf, size_t errsz) {
    void *params[] = {&src, &sc, &out, &nr, &nc, &r0, &c0, &sp, &out_f32};
    return rt_km_launch(st, RT_KM_FN_DEQ, gx, 1u, 256u, params, errcode, errbuf, errsz) > 0;
}

/* Launches ds_fp8_to_w4 over a dense window [nr, nc] (one warp per (row, group)). */
static bool rt_km_w4_launch(RtState *st, CUdeviceptr src, CUdeviceptr sc, CUdeviceptr codes, CUdeviceptr scales,
                            uint32_t nr, uint32_t nc, uint32_t r0, uint32_t sp, uint32_t row_off, CUdeviceptr err,
                            unsigned blocks, char *errcode, char *errbuf, size_t errsz) {
    void *params[] = {&src, &sc, &codes, &scales, &nr, &nc, &r0, &sp, &row_off, &err};
    return rt_km_launch(st, RT_KM_FN_W4, blocks, 1u, 256u, params, errcode, errbuf, errsz) > 0;
}

/* Packs n x k codes (W4T_PACK input) into the L3 W4T layout at dst. */
static bool rt_km_pack(RtState *st, CUdeviceptr codes, CUdeviceptr dst, uint32_t n, uint32_t k,
                       char *errcode, char *errbuf, size_t errsz) {
    void *pp[] = {&codes, &dst, &n, &k, &k};
    return rt_st_launch(st, st->cu.fn_w4t_pack, rt_w4t_packed_words(n, k), pp, errcode, errbuf, errsz) > 0;
}

/* Syncs stream (and reads back device error flag when err != 0): false on sync failure or raised flag. */
static bool rt_km_check_flag(RtState *st, CUdeviceptr err, const char *verb, char *errcode, char *errbuf, size_t errsz) {
    uint32_t flag = 0;
    bool cp = !err || (st->cu.cuMemcpyDtoHAsync_v2 && st->cu.cuMemcpyDtoHAsync_v2(&flag, err, 4, st->cu.stream) == CUDA_SUCCESS);
    CUresult sr = cp ? rt_cuda_sync(st) : CUDA_SUCCESS;
    if (!cp || sr != CUDA_SUCCESS) {
        st->poisoned = st->poisoned || sr != RT_CUDA_ERROR_DIST_TIMEOUT;
        RT_KM_ERR(cp ? rt_cuda_sync_errcode(st, sr) : "ERR_SESSION_POISONED", "%s: stream sync / flag readback failed", verb);
        return false;
    }
    if (flag) {
        RT_KM_ERR("ERR_INVALID_ARG", "%s: non-finite FP8 weight or scale", verb);
        return false;
    }
    return true;
}

/* Temporary device buffers of one FP8 op/loader call: raw codes, scale window, W4 codes and error flag. */
typedef struct {
    CUdeviceptr raw, sc, codes, err;
    size_t raw_a, sc_a, codes_a, err_a;
} RtKmTmp;

/* Allocates requested temporaries (raw/sc when raw_bytes > 0; codes/err when codes_bytes > 0). */
static bool rt_km_tmp_alloc(RtState *st, RtKmTmp *t, uint64_t raw_bytes, uint64_t sc_bytes, uint64_t codes_bytes,
                            char *errcode, char *errbuf, size_t errsz) {
    memset(t, 0, sizeof(*t));
    bool ok = true;
    if (raw_bytes > 0)
        ok = rt_cuda_alloc_dev(st, (size_t)raw_bytes, &t->raw, &t->raw_a) &&
             rt_cuda_alloc_dev(st, (size_t)sc_bytes, &t->sc, &t->sc_a);
    if (ok && codes_bytes > 0)
        ok = rt_cuda_alloc_dev(st, (size_t)codes_bytes, &t->codes, &t->codes_a) &&
             rt_cuda_alloc_dev(st, 4, &t->err, &t->err_a) &&
             st->cu.cuMemsetD32Async(t->err, 0u, 1, st->cu.stream) == CUDA_SUCCESS;
    if (!ok) RT_KM_ERR("ERR_OOM", "FP8 temporary device buffer allocation failed");
    return ok;
}

static void rt_km_tmp_free(RtState *st, RtKmTmp *t) {
    if (t->raw) rt_cuda_free_dev(st, t->raw, t->raw_a);
    if (t->sc) rt_cuda_free_dev(st, t->sc, t->sc_a);
    if (t->codes) rt_cuda_free_dev(st, t->codes, t->codes_a);
    if (t->err) rt_cuda_free_dev(st, t->err, t->err_a);
    memset(t, 0, sizeof(*t));
}

/* DS_FP8_TO_BF16 src scale out N K: dense FP8 [N, K] (u8 slot) with f32 block scales [ceil(N/128), ceil(K/128)] into
 * bf16 or f32 out [N, K] (K % 4 == 0, N * K < 2^32). Stream-ordered and capturable. */
static int rt_km_fp8_to_bf16(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *s[3];
    int64_t d[2];
    if (!rt_ds_slots(st, a, 3, s, NULL) || !rt_ds_parse_raw_ints(a + 3, 2, d)) {
        RT_KM_ERR("ERR_INVALID_ARG", "DS_FP8_TO_BF16 expects src scale out N K(%%4)");
        return -1;
    }
    W10cKmSlot ks[3];
    W10cKmFp8Plan pl;
    rt_km_pack_slots(s, 3, ks);
    if (w10c_km_fp8_op_plan(0, d[0], d[1], (const uint8_t *)ks, (int64_t)sizeof(ks), (uint8_t *)&pl, (int64_t)sizeof(pl)) != 0) {
        RT_KM_ERR("ERR_INVALID_ARG", "DS_FP8_TO_BF16 invalid dims, slots, alignment, or aliasing");
        return -1;
    }
    if (!rt_km_ensure_module(st, errcode, errbuf, errsz) || !rt_ds_capture(st, a, 3, errcode, errbuf, errsz)) return -1;
    return rt_km_deq_launch(st, s[0]->dev_ptr, s[1]->dev_ptr, s[2]->dev_ptr, (uint32_t)d[0], (uint32_t)d[1], 0u, 0u,
                            (uint32_t)pl.sp, (uint32_t)pl.out_f32, (unsigned)pl.grid_x, errcode, errbuf, errsz) ? 1 : -1;
}

/* DS_FP8_TO_W4T src scale packed scales N K: dense FP8 [N, K] -> W4T (L3 layout) u32 packed [rt_w4t_packed_words] and
 * f32 scales [N, K / 128] (N % 16 == 0, K % 128 == 0). Synchronous (temporary codes, non-finite check). */
static int rt_km_fp8_to_w4t(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    if (st->cu.is_capturing) {
        RT_KM_ERR("ERR_CAPTURE", "DS_FP8_TO_W4T is not allowed during CUDA Graph capture");
        return -1;
    }
    RtSlot *s[4];
    int64_t d[2];
    if (!rt_ds_slots(st, a, 4, s, NULL) || !rt_ds_parse_raw_ints(a + 4, 2, d)) {
        RT_KM_ERR("ERR_INVALID_ARG", "DS_FP8_TO_W4T expects src scale packed scales N(%%16) K(%%128)");
        return -1;
    }
    W10cKmSlot ks[4];
    W10cKmFp8Plan pl;
    rt_km_pack_slots(s, 4, ks);
    if (w10c_km_fp8_op_plan(1, d[0], d[1], (const uint8_t *)ks, (int64_t)sizeof(ks), (uint8_t *)&pl, (int64_t)sizeof(pl)) != 0) {
        RT_KM_ERR("ERR_INVALID_ARG", "DS_FP8_TO_W4T invalid dims, slots, alignment, or aliasing");
        return -1;
    }
    RtStState *ss = rt_st_state(st);
    if (!ss || !rt_w4t_supported(st) || !rt_st_ensure_module(st, ss, errcode, errbuf, errsz) ||
        !rt_w4t_ensure_module(st, errcode, errbuf, errsz) || !rt_km_ensure_module(st, errcode, errbuf, errsz)) {
        if (!errcode[0]) RT_KM_ERR("ERR_UNSUPPORTED", "DS_FP8_TO_W4T requires an sm_80+ CUDA device");
        return -1;
    }
    RtKmTmp tmp;
    bool ok = rt_km_tmp_alloc(st, &tmp, 0, 0, (uint64_t)pl.codes_bytes, errcode, errbuf, errsz);
    bool launched = ok && rt_km_w4_launch(st, s[0]->dev_ptr, s[1]->dev_ptr, tmp.codes, s[3]->dev_ptr, (uint32_t)d[0],
                                          (uint32_t)d[1], 0u, (uint32_t)pl.sp, 0u, tmp.err, (unsigned)pl.w4_blocks,
                                          errcode, errbuf, errsz);
    ok = launched && rt_km_pack(st, tmp.codes, s[2]->dev_ptr, (uint32_t)d[0], (uint32_t)d[1], errcode, errbuf, errsz) &&
         rt_km_check_flag(st, tmp.err, "DS_FP8_TO_W4T", errcode, errbuf, errsz);
    if (!ok && launched && !st->poisoned) (void)rt_cuda_sync(st);
    rt_km_tmp_free(st, &tmp);
    return ok ? 1 : -1;
}

/* Index of the F32 NAME.weight_scale_inv of the 2-D FP8 tensor t (named NAME.weight) with shape
 * [ceil(R / 128), ceil(C / 128)], or -1 (errcode set). */
static int rt_km_scale_tensor(const RtStFile *f, const RtStTensor *t, char *errcode, char *errbuf, size_t errsz) {
    char name[RT_ST_MAX_NAME + 16];
    int64_t nl = w10c_km_scale_name((const uint8_t *)t->name, (int64_t)t->name_len, t->rank,
                                    (uint8_t *)name, (int64_t)sizeof(name));
    if (nl < 0) {
        RT_KM_ERR("ERR_INVALID_ARG", "FP8 weight must be a 2-D tensor named NAME.weight");
        return -1;
    }
    int i = rt_st_bsearch_name(f->tensors, f->by_name, f->n, name, (size_t)nl);
    if (i < 0) {
        RT_KM_ERR("ERR_NOT_FOUND", "FP8 weight %.*s has no weight_scale_inv",
                  (int)(t->name_len < 150u ? t->name_len : 150u), t->name);
        return -1;
    }
    const RtStTensor *c = &f->tensors[i];
    if (w10c_km_scale_shape_ok((int64_t)t->shape[0], (int64_t)t->shape[1], rt_st_dtypes[c->dtype].rt,
                               c->rank, (int64_t)c->shape[0], (int64_t)c->shape[1]) == 0) {
        RT_KM_ERR("ERR_INVALID_ARG", "weight_scale_inv shape/dtype mismatch");
        return -1;
    }
    return i;
}

/* Uploads rows [r0, r0 + nr) x bytes [c0 * es, (c0 + nc) * es) of tensor t into dense device rows at dst. */
static bool rt_km_upload_window(RtState *st, RtStState *s, const RtStFile *f, const RtStTensor *t, uint64_t r0,
                                uint64_t nr, uint64_t c0, uint64_t nc, CUdeviceptr dst, char *errcode, char *errbuf,
                                size_t errsz) {
    const RtStShard *sh = &f->shards[t->shard];
    uint64_t es = rt_st_dtypes[t->dtype].size, pitch, skip, bytes;
    if (!rt_ds_mul3(t->shape[1], es, 1, &pitch) || !rt_ds_mul3(r0, t->shape[1], es, &skip) ||
        !rt_ds_mul3(nr, nc, es, &bytes) || sh->data_off > UINT64_MAX - t->begin || skip > UINT64_MAX - sh->data_off - t->begin) {
        RT_KM_ERR("ERR_INVALID_ARG", "Kimi upload extent overflow");
        return false;
    }
    uint64_t off = sh->data_off + t->begin + skip;
    if (c0 == 0 && nc == t->shape[1]) return rt_st_upload(st, s, sh, off, bytes, dst, NULL, errcode, errbuf, errsz);
    return rt_ds_upload_strided(st, s, sh, off, nr, pitch, c0 * es, nc * es, dst, errcode, errbuf, errsz);
}

/* Uploads FP8 window [r0, r0+nr) x [c0, c0+nc) and its covering scale blocks into tmp->raw / tmp->sc. */
static bool rt_km_stage(RtState *st, RtStState *s, const RtStFile *f, const RtStTensor *tw, const RtStTensor *ts,
                        uint64_t r0, uint64_t nr, uint64_t c0, uint64_t nc, bool want_w4, const RtKmTmp *tmp,
                        W10cKmStagePlan *sp, char *errcode, char *errbuf, size_t errsz) {
    if (w10c_km_stage_plan((int64_t)r0, (int64_t)nr, (int64_t)c0, (int64_t)nc, want_w4 ? 1 : 0,
                           (uint8_t *)sp, (int64_t)sizeof(*sp)) == 0) {
        RT_KM_ERR("ERR_INVALID_ARG", "FP8 window staging bounds invalid");
        return false;
    }
    return rt_km_upload_window(st, s, f, tw, r0, nr, c0, nc, tmp->raw, errcode, errbuf, errsz) &&
           rt_km_upload_window(st, s, f, ts, (uint64_t)sp->rb0, (uint64_t)sp->rb_cnt,
                               (uint64_t)sp->cb0, (uint64_t)sp->cb_cnt, tmp->sc, errcode, errbuf, errsz);
}

/* KIMI_LOAD_WINDOW fid name[@r0:nr:c0:nc] dst elem_off: DS_LOAD_WINDOW for FP8 weights. An F8_E4M3 NAME.weight is
 * staged raw with its covering weight_scale_inv blocks and dequantized on the GPU into the bf16 / f32 slot (nc % 4 == 0,
 * c0 % 4 == 0, elem_off % 4 == 0); any other dtype takes DS_LOAD_WINDOW's path. */
static int rt_km_load_window(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtStState *s = NULL;
    RtStFile *f = rt_ds_loader_file(st, a[0], "KIMI_LOAD_WINDOW", &s, errcode, errbuf, errsz);
    if (!f) return -1;
    RtStQuantSrc q;
    int ti = rt_st_quant_src(f, a[1], &q);
    if (ti >= 0 && strcmp(rt_st_dtypes[f->tensors[ti].dtype].name, "F8_E4M3") != 0)
        return rt_ds_load_window(st, a, errcode, errbuf, errsz);
    RtSlot *dst = NULL;
    uint64_t off = 0;
    if (ti < 0 || !rt_l3_slot(st, a[2], false, &dst) || !rt_parse_u64(a[3], &off)) {
        RT_KM_ERR(ti == -1 ? "ERR_NOT_FOUND" : "ERR_INVALID_ARG", "KIMI_LOAD_WINDOW: unknown tensor, bad window or slot");
        return -1;
    }
    const RtStTensor *t = &f->tensors[ti];
    int si = rt_km_scale_tensor(f, t, errcode, errbuf, errsz);
    if (si < 0) return -1;
    W10cKmSlot dks;
    W10cKmFp8Plan pl;
    rt_km_pack_slots(&dst, 1, &dks);
    if (w10c_km_load_window_plan((int64_t)q.r0, (int64_t)q.nr, (int64_t)q.c0, (int64_t)q.nc, (int64_t)off,
                                 (const uint8_t *)&dks, (int64_t)sizeof(dks), (uint8_t *)&pl, (int64_t)sizeof(pl)) <= 0 ||
        !rt_ds_fits(dst, pl.out_f32 ? DT_F32 : DT_BF16, off + (uint64_t)pl.codes_bytes)) {
        RT_KM_ERR("ERR_INVALID_ARG", "KIMI_LOAD_WINDOW: FP8 window alignment, dtype, or bounds mismatch");
        return -1;
    }
    if (!rt_km_ensure_module(st, errcode, errbuf, errsz)) return -1;
    RtKmTmp tmp;
    W10cKmStagePlan sp;
    bool ok = rt_km_tmp_alloc(st, &tmp, (uint64_t)pl.codes_bytes, (uint64_t)pl.sc_bytes, 0, errcode, errbuf, errsz) &&
              rt_km_stage(st, s, f, t, &f->tensors[si], q.r0, q.nr, q.c0, q.nc, false, &tmp, &sp, errcode, errbuf, errsz) &&
              rt_km_deq_launch(st, tmp.raw, tmp.sc, dst->dev_ptr + (CUdeviceptr)pl.dst_byte_off, (uint32_t)q.nr,
                               (uint32_t)q.nc, (uint32_t)pl.r0_mod, (uint32_t)pl.c0_mod, (uint32_t)sp.sp,
                               (uint32_t)pl.out_f32, (unsigned)pl.grid_x, errcode, errbuf, errsz);
    if (ok) ok = rt_km_check_flag(st, 0, "KIMI_LOAD_WINDOW", errcode, errbuf, errsz);
    else if (!st->poisoned && (tmp.raw || tmp.sc)) (void)rt_cuda_sync(st);
    rt_km_tmp_free(st, &tmp);
    if (ok) s->tensors_loaded++;
    return ok ? 1 : -1;
}

/* Index of the FP8 weight NAME (dtype F8_E4M3, shape [rows, cols]) and its scale tensor, or false (errcode set). */
static bool rt_km_fp8_pair(const RtStFile *f, const char *name, uint64_t rows, uint64_t cols, int *iw, int *is,
                           char *errcode, char *errbuf, size_t errsz) {
    int w = rt_st_lookup(f, name);
    if (w < 0) {
        RT_KM_ERR("ERR_NOT_FOUND", "FP8 expert weight %.150s not found", name);
        return false;
    }
    const RtStTensor *t = &f->tensors[w];
    if (strcmp(rt_st_dtypes[t->dtype].name, "F8_E4M3") != 0 || t->rank != 2 || t->shape[0] != rows || t->shape[1] != cols) {
        RT_KM_ERR("ERR_INVALID_ARG", "FP8 expert weight %.150s shape/dtype mismatch", name);
        return false;
    }
    *iw = w;
    *is = rt_km_scale_tensor(f, t, errcode, errbuf, errsz);
    return *is >= 0;
}

/* Geometry of one KIMI_LOAD_MOE_FP8_W4 call: local slice [i0, i0 + I) of experts with intermediate size If, hidden D. */
typedef struct {
    int layer;
    uint32_t I, i0, If, D;
} RtKmMoeGeom;

/* Quantizes window rows [r0, r0 + nr) x [c0, c0 + nc) of one FP8 projection into code rows [row_off, row_off + nr) of
 * tmp->codes and f32 scales at dsc (rows row_off ..). */
static bool rt_km_quant_window(RtState *st, RtStState *s, const RtStFile *f, int iw, int is, uint64_t r0, uint64_t nr,
                               uint64_t c0, uint64_t nc, uint32_t row_off, CUdeviceptr dsc, const RtKmTmp *tmp,
                               char *errcode, char *errbuf, size_t errsz) {
    W10cKmStagePlan sp;
    return rt_km_stage(st, s, f, &f->tensors[iw], &f->tensors[is], r0, nr, c0, nc, true, tmp, &sp, errcode, errbuf, errsz) &&
           rt_km_w4_launch(st, tmp->raw, tmp->sc, tmp->codes, dsc, (uint32_t)nr, (uint32_t)nc, (uint32_t)sp.r0_mod,
                           (uint32_t)sp.sp, row_off, tmp->err, (unsigned)sp.launch_grid, errcode, errbuf, errsz);
}

/* Expert ge: gate then up rows [i0, i0 + I) into one [2I, D] W4T matrix (dpgu / dsgu), down columns [i0, i0 + I) into
 * [D, I] (dpdn / dsdn). */
static bool rt_km_load_expert(RtState *st, RtStState *s, const RtStFile *f, const RtKmMoeGeom *g, int ge,
                              CUdeviceptr dpgu, CUdeviceptr dsgu, CUdeviceptr dpdn, CUdeviceptr dsdn, const RtKmTmp *tmp,
                              char *errcode, char *errbuf, size_t errsz) {
    int iw[3], is[3];
    for (int k = 0; k < 3; ++k) {
        char name[160];
        if (w10c_km_expert_name(g->layer, ge, k, (uint8_t *)name, (int64_t)sizeof(name)) < 0 ||
            !rt_km_fp8_pair(f, name, k < 2 ? g->If : g->D, k < 2 ? g->D : g->If, &iw[k], &is[k], errcode, errbuf, errsz))
            return false;
    }
    return rt_km_quant_window(st, s, f, iw[0], is[0], g->i0, g->I, 0, g->D, 0u, dsgu, tmp, errcode, errbuf, errsz) &&
           rt_km_quant_window(st, s, f, iw[1], is[1], g->i0, g->I, 0, g->D, g->I, dsgu, tmp, errcode, errbuf, errsz) &&
           rt_km_pack(st, tmp->codes, dpgu, 2u * g->I, g->D, errcode, errbuf, errsz) &&
           rt_km_quant_window(st, s, f, iw[2], is[2], 0, g->D, g->i0, g->I, 0u, dsdn, tmp, errcode, errbuf, errsz) &&
           rt_km_pack(st, tmp->codes, dpdn, g->D, g->I, errcode, errbuf, errsz);
}

/* KIMI_LOAD_MOE_FP8_W4 fid layer E e0 I i0 I_full D gu_p gu_s dn_p dn_s. */
static int rt_km_load_moe(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtStState *s = NULL;
    RtStFile *f = rt_ds_loader_file(st, a[0], "KIMI_LOAD_MOE_FP8_W4", &s, errcode, errbuf, errsz);
    if (!f) return -1;
    RtSlot *sl[4];
    int64_t d[7];
    if (!rt_ds_parse_raw_ints(a + 1, 7, d) || !rt_ds_slots(st, a + 8, 4, sl, NULL)) {
        RT_KM_ERR("ERR_INVALID_ARG", "KIMI_LOAD_MOE_FP8_W4 bad integer or slot arguments");
        return -1;
    }
    W10cKmSlot ks[4];
    W10cKmMoeLoadPlan pl;
    rt_km_pack_slots(sl, 4, ks);
    if (w10c_km_load_moe_plan((const uint8_t *)d, (int64_t)sizeof(d), (const uint8_t *)ks, (int64_t)sizeof(ks),
                              (uint8_t *)&pl, (int64_t)sizeof(pl)) != 0) {
        RT_KM_ERR("ERR_INVALID_ARG", "KIMI_LOAD_MOE_FP8_W4 dims, shape, or destination aliasing error");
        return -1;
    }
    if (!rt_km_ensure_module(st, errcode, errbuf, errsz)) return -1;
    RtKmMoeGeom g = {(int)d[0], (uint32_t)d[3], (uint32_t)d[4], (uint32_t)d[5], (uint32_t)d[6]};
    RtKmTmp tmp;
    bool ok = rt_km_tmp_alloc(st, &tmp, (uint64_t)pl.raw_bytes, (uint64_t)pl.sc_bytes, (uint64_t)pl.codes_bytes,
                              errcode, errbuf, errsz);
    for (uint64_t e = 0; ok && e < (uint64_t)d[1]; ++e) {
        ok = rt_km_load_expert(st, s, f, &g, (int)d[2] + (int)e,
                               sl[0]->dev_ptr + e * (uint64_t)pl.guw * 4u, sl[1]->dev_ptr + e * (uint64_t)pl.gus * 4u,
                               sl[2]->dev_ptr + e * (uint64_t)pl.dnw * 4u, sl[3]->dev_ptr + e * (uint64_t)pl.dns * 4u,
                               &tmp, errcode, errbuf, errsz);
    }
    ok = ok && rt_km_check_flag(st, tmp.err, "KIMI_LOAD_MOE_FP8_W4", errcode, errbuf, errsz);
    if (!ok && !st->poisoned && (tmp.raw || tmp.sc || tmp.codes || tmp.err)) (void)rt_cuda_sync(st);
    rt_km_tmp_free(st, &tmp);
    if (ok) s->tensors_loaded += (uint64_t)d[1] * 6u;
    return ok ? 1 : -1;
}

/* KIMI_ROUTE logits bias ids wts T E ngroup topk_group K norm rscale: DS_ROUTE for E <= 512. */
static int rt_km_route(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *s[4];
    int64_t d[6];
    double rs = 0.0;
    if (!rt_ds_slots(st, a, 4, s, NULL) || !rt_ds_parse_raw_ints(a + 4, 6, d) || !rt_ds_parse_f64(a[10], &rs)) {
        RT_KM_ERR("ERR_INVALID_ARG", "KIMI_ROUTE expects logits bias ids wts T E ngroup topk_group K norm rscale");
        return -1;
    }
    int64_t rsb = 0;
    memcpy(&rsb, &rs, 8);
    W10cKmSlot ks[4];
    rt_km_pack_slots(s, 4, ks);
    if (w10c_km_route_plan((const uint8_t *)d, (int64_t)sizeof(d), rsb, (const uint8_t *)ks, (int64_t)sizeof(ks)) != 0) {
        RT_KM_ERR("ERR_INVALID_ARG", "KIMI_ROUTE invalid dims, rscale, slots, or aliasing");
        return -1;
    }
    if (!rt_km_ensure_module(st, errcode, errbuf, errsz) || !rt_ds_capture(st, a, 4, errcode, errbuf, errsz)) return -1;
    CUdeviceptr p0 = s[0]->dev_ptr, p1 = s[1]->dev_ptr, p2 = s[2]->dev_ptr, p3 = s[3]->dev_ptr;
    uint32_t uE = (uint32_t)d[1], ug = (uint32_t)d[2], utg = (uint32_t)d[3], uK = (uint32_t)d[4], un = (uint32_t)d[5];
    float frs = (float)rs;
    void *params[] = {&p0, &p1, &p2, &p3, &uE, &ug, &utg, &uK, &un, &frs};
    return rt_km_launch(st, RT_KM_FN_ROUTE, (unsigned)d[0], 1u, 512u, params, errcode, errbuf, errsz);
}

/* Unified launcher for KIMI_ROUTER_GEMV (0), KIMI_MOE_GU_W4 (1), KIMI_MOE_W4_GATE_UP_SILU (2),
 * KIMI_MOE_W4_DOWN_ACC (3), and KIMI_EMBED_VP (4) backed by w10c_km_moe_embed_plan.
 * Optional grouping buffers (offs [E + 1], pairs [T * K]) must be both given or both absent, distinct from each other
 * and from outputs. With grouping buffers and T > 2, GATE_UP_SILU runs kimi_moe_group + Q3 grouped kernel (reused by
 * DOWN_ACC when dtmp is also provided); otherwise Q3 direct kernels run (T * K <= 65535). EMBED_VP zeroes rows owned
 * by other TP ranks outside [v0, v0 + vl). */
static int rt_km_moe_or_embed(RtState *st, int kind, char **a, char *errcode, char *errbuf, size_t errsz) {
    static const int ns_tab[5] = {3, 5, 7, 9, 3};
    static const int nd_tab[5] = {3, 5, 5, 5, 4};
    static const bool opt_gu[7] = {false, false, false, false, true, true, false};
    static const bool opt_dn[9] = {false, false, false, false, false, true, true, true, false};
    int ns = ns_tab[kind], nd = nd_tab[kind];
    RtSlot *s[9] = {0};
    int64_t d[5] = {0};
    const bool *opt = (kind == 2) ? opt_gu : (kind == 3 ? opt_dn : NULL);
    if (!rt_ds_slots(st, a, ns, s, opt) || !rt_ds_parse_raw_ints(a + ns, nd, d)) {
        RT_KM_ERR("ERR_INVALID_ARG", "Kimi MoE/Embed bad slot or integer arguments");
        return -1;
    }
    W10cKmSlot ks[9];
    W10cKmMoeExecPlan pl;
    rt_km_pack_slots(s, ns, ks);
    if (w10c_km_moe_embed_plan(kind, (const uint8_t *)d, (int64_t)(nd * 8), (const uint8_t *)ks, (int64_t)(ns * 32),
                               (uint8_t *)&pl, (int64_t)sizeof(pl)) != 0) {
        RT_KM_ERR("ERR_INVALID_ARG", "Kimi MoE/Embed invalid dims, slots, alignment, or aliasing");
        return -1;
    }
    bool need_q3 = (kind == 0 || kind == 2 || kind == 3), need_ds = (kind == 1), need_km = (kind == 2 || kind == 4);
    if ((need_q3 && !rt_q3_ensure_module(st, errcode, errbuf, errsz)) ||
        (need_ds && !rt_ds_ensure_module(st, errcode, errbuf, errsz)) ||
        (need_km && !rt_km_ensure_module(st, errcode, errbuf, errsz)) ||
        !rt_ds_capture(st, a, ns, errcode, errbuf, errsz))
        return -1;
    CUdeviceptr p[9];
    for (int i = 0; i < ns; ++i) p[i] = s[i] ? s[i]->dev_ptr : 0;
    uint32_t u0 = (uint32_t)d[0], u1 = (uint32_t)d[1], u2 = (uint32_t)d[2], u3 = (uint32_t)d[3], u4 = (uint32_t)d[4];
    unsigned gx = (unsigned)pl.gx1, gy = (unsigned)pl.gy1, bx = (unsigned)pl.bx1;
    if (kind == 0) {
        void *params[] = {&p[0], &p[1], &p[2], &u0, &u1, &u2};
        return rt_q3_launch(st, RT_Q3_FN_ROUTER_GEMV, gx, gy, bx, params, errcode, errbuf, errsz);
    }
    if (kind == 1) {
        void *params[] = {&p[0], &p[1], &p[2], &p[3], &p[4], &u1, &u2, &u3, &u4};
        return rt_ds_launch(st, RT_DS_FN_MOE_GU, gx, gy, 1u, bx, params, errcode, errbuf, errsz);
    }
    if (kind == 2) {
        if (!pl.grouped) {
            void *params[] = {&p[0], &p[1], &p[2], &p[3], &p[6], &u0, &u1, &u2, &u3, &u4};
            return rt_q3_launch(st, RT_Q3_FN_GU_DIRECT, gx, gy, bx, params, errcode, errbuf, errsz);
        }
        void *gp[] = {&p[3], &p[4], &p[5], &u0, &u3, &u4};
        if (rt_km_launch(st, RT_KM_FN_GROUP, 1u, 1u, 256u, gp, errcode, errbuf, errsz) < 0) return -1;
        void *params[] = {&p[0], &p[1], &p[2], &p[4], &p[5], &p[6], &u0, &u1, &u2, &u3, &u4};
        return rt_q3_launch(st, RT_Q3_FN_GU_GROUPED, gx, gy, bx, params, errcode, errbuf, errsz);
    }
    if (kind == 3) {
        if (!pl.grouped) {
            void *params[] = {&p[0], &p[1], &p[2], &p[3], &p[4], &p[8], &u0, &u1, &u2, &u3, &u4};
            return rt_q3_launch(st, RT_Q3_FN_DN_DIRECT, gx, gy, bx, params, errcode, errbuf, errsz);
        }
        void *params[] = {&p[0], &p[1], &p[2], &p[4], &p[5], &p[6], &p[7], &u0, &u1, &u2, &u3, &u4};
        if (rt_q3_launch(st, RT_Q3_FN_DN_GROUPED, gx, gy, bx, params, errcode, errbuf, errsz) < 0) return -1;
        void *rp[] = {&p[7], &p[8], &u0, &u1, &u4};
        return rt_q3_launch(st, RT_Q3_FN_REDUCE_TOPK, (unsigned)pl.gx2, (unsigned)pl.gy2, (unsigned)pl.bx2, rp, errcode, errbuf, errsz);
    }
    uint32_t d8 = (uint32_t)pl.d8;
    int32_t v0 = (int32_t)d[2], vl = (int32_t)d[3];
    void *params[] = {&p[0], &p[1], &p[2], &d8, &v0, &vl};
    return rt_km_launch(st, RT_KM_FN_EMBED, gx, gy, bx, params, errcode, errbuf, errsz);
}

/* Returns 1 handled OK, -1 handled error, 0 not a Kimi verb (KIMI_*, DS_FP8_TO_BF16, DS_FP8_TO_W4T). */
static int rt_cuda_kimi_try_dispatch(RtState *st, const char *verb, char **toks, int ntoks, char *payload, size_t psz,
                                     char *errcode, char *errbuf, size_t errsz) {
    (void)psz;
    int64_t want_nargs = 0;
    int64_t vi = w10c_km_classify_verb((const uint8_t *)verb, (int64_t)strlen(verb), ntoks, (uint8_t *)&want_nargs, 8);
    if (vi == -3) return 0;
    payload[0] = '\0';
    if (vi == -1) {
        RT_KM_ERR("ERR_PARSE", "unknown KIMI verb");
        return -1;
    }
    if (vi == -2) {
        RT_KM_ERR("ERR_PARSE", "%s expects %" PRId64 " arguments", verb, want_nargs);
        return -1;
    }
    if (!rt_l3_supported(st)) {
        RT_KM_ERR("ERR_UNSUPPORTED", "Kimi verbs require an sm_80+ NVIDIA CUDA device");
        return -1;
    }
    char **a = toks + 3;
    if (vi == 0)
        return (rt_km_ensure_module(st, errcode, errbuf, errsz) && rt_ds_ensure_module(st, errcode, errbuf, errsz) &&
                rt_q3_ensure_module(st, errcode, errbuf, errsz)) ? 1 : -1;
    if (vi == 1) return rt_km_fp8_to_bf16(st, a, errcode, errbuf, errsz);
    if (vi == 2) return rt_km_fp8_to_w4t(st, a, errcode, errbuf, errsz);
    if (vi == 3) return rt_km_load_window(st, a, errcode, errbuf, errsz);
    if (vi == 4) return rt_km_load_moe(st, a, errcode, errbuf, errsz);
    if (vi == 5) return rt_km_route(st, a, errcode, errbuf, errsz);
    return rt_km_moe_or_embed(st, (int)(vi - 6), a, errcode, errbuf, errsz);
}

/* Session teardown: unloads the module. */
static void rt_km_cleanup(RtState *st) {
    RtKimiState *km = st ? (RtKimiState *)st->km_state : NULL;
    if (!km) return;
    if (km->mod && st->cu.loaded && st->cu.cuModuleUnload && !st->poisoned &&
        !st->cu.is_capturing && !st->cu.capture_stuck) {
        (void)st->cu.cuModuleUnload(km->mod);
    } else if (km->mod && (st->cu.is_capturing || st->cu.capture_stuck)) {
        (void)rt_cublas_defer_stuck_handle((void *)km->mod);
    }
    free(km);
    st->km_state = NULL;
}

#endif /* ALIEN_ML_RT_CUDA_KIMI_FP8_H */
