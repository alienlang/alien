#ifndef ALIEN_ML_RT_CUDA_KIMI_FP8_H
#define ALIEN_ML_RT_CUDA_KIMI_FP8_H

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
 * dtype- and 16-byte-alignment-checked with overflow-checked products, and outputs may not alias inputs.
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
 * ext/ml/kernels/emit_ml_ptx.aln from ext/ml/kernels/emit_kimi_fp8.aln
 * (PTX 7.0, sm_80+; 0 .local).
 * ------------------------------------------------------------------------- */

#include "rt_common.h"

/* Pure-Alien PTX overlay (rt_cuda_kimi_fp8_ptx.h) is emitted at build time by
 * ext/ml/kernels/emit_ml_ptx.aln (source: ext/ml/kernels/emit_kimi_fp8.aln;
 * 5 entry kernels, PTX 7.0 sm_80, 0 .local). */
#ifdef ALIEN_ML_HAVE_GENERATED_PTX
#include "rt_cuda_kimi_fp8_ptx.h"
#endif

enum { RT_KM_FN_DEQ, RT_KM_FN_W4, RT_KM_FN_ROUTE, RT_KM_FN_GROUP, RT_KM_FN_EMBED, RT_KM_FN_COUNT };

typedef struct {
    CUmodule mod;
    CUfunction fn[RT_KM_FN_COUNT];
} RtKimiState;

#define RT_KM_ERR(code, ...) do { strcpy(errcode, code); snprintf(errbuf, errsz, __VA_ARGS__); } while (0)
#define RT_KM_MAX_E 512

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
    static const char *const names[RT_KM_FN_COUNT] = {"ds_fp8_to_bf16", "ds_fp8_to_w4", "kimi_route", "kimi_moe_group",
                                                      "kimi_embed_vp"};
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

/* ceil(n / 128). */
static uint64_t rt_km_blocks(uint64_t n) {
    return (n + 127u) / 128u;
}

/* Grid for a grid-stride launch of n 256-thread work items (capped at 65535 blocks). */
static unsigned rt_km_grid(uint64_t n) {
    uint64_t g = (n + 255u) / 256u;
    return g == 0 ? 1u : (g > 65535u ? 65535u : (unsigned)g);
}

/* Launches ds_fp8_to_bf16 over a dense window [nr, nc]; sc points at the window's first scale block. */
static bool rt_km_deq_launch(RtState *st, CUdeviceptr src, CUdeviceptr sc, CUdeviceptr out, uint32_t nr, uint32_t nc,
                             uint32_t r0, uint32_t c0, uint32_t sp, uint32_t out_f32, char *errcode, char *errbuf,
                             size_t errsz) {
    void *params[] = {&src, &sc, &out, &nr, &nc, &r0, &c0, &sp, &out_f32};
    return rt_km_launch(st, RT_KM_FN_DEQ, rt_km_grid((uint64_t)nr * (nc / 4u)), 1u, 256u, params, errcode, errbuf,
                        errsz) > 0;
}

/* Launches ds_fp8_to_w4 over a dense window [nr, nc] (one warp per (row, group)). */
static bool rt_km_w4_launch(RtState *st, CUdeviceptr src, CUdeviceptr sc, CUdeviceptr codes, CUdeviceptr scales,
                            uint32_t nr, uint32_t nc, uint32_t r0, uint32_t sp, uint32_t row_off, CUdeviceptr err,
                            char *errcode, char *errbuf, size_t errsz) {
    uint64_t warps = (uint64_t)nr * (nc / 128u), blocks = (warps + 7u) / 8u;
    if (blocks == 0 || blocks > 0x7fffffffu) {
        RT_KM_ERR("ERR_INVALID_ARG", "ds_fp8_to_w4: window too large");
        return false;
    }
    void *params[] = {&src, &sc, &codes, &scales, &nr, &nc, &r0, &sp, &row_off, &err};
    return rt_km_launch(st, RT_KM_FN_W4, (unsigned)blocks, 1u, 256u, params, errcode, errbuf, errsz) > 0;
}

/* Packs n x k codes (W4T_PACK input) into the L3 W4T layout at dst. */
static bool rt_km_pack(RtState *st, CUdeviceptr codes, CUdeviceptr dst, uint32_t n, uint32_t k,
                       char *errcode, char *errbuf, size_t errsz) {
    void *pp[] = {&codes, &dst, &n, &k, &k};
    return rt_st_launch(st, st->cu.fn_w4t_pack, rt_w4t_packed_words(n, k), pp, errcode, errbuf, errsz) > 0;
}

/* Reads back the device error flag after a sync: false (with errcode set) on a sync failure or a raised flag. */
static bool rt_km_check_flag(RtState *st, CUdeviceptr err, const char *verb, char *errcode, char *errbuf, size_t errsz) {
    uint32_t flag = 0;
    bool cp = st->cu.cuMemcpyDtoHAsync_v2 && st->cu.cuMemcpyDtoHAsync_v2(&flag, err, 4, st->cu.stream) == CUDA_SUCCESS;
    CUresult sr = cp ? rt_cuda_sync(st) : CUDA_SUCCESS;
    if (!cp || sr != CUDA_SUCCESS) {
        st->poisoned = st->poisoned || sr != RT_CUDA_ERROR_DIST_TIMEOUT;
        RT_KM_ERR(cp ? rt_cuda_sync_errcode(st, sr) : "ERR_SESSION_POISONED", "%s: stream sync / flag readback failed",
                  verb);
        return false;
    }
    if (flag) {
        RT_KM_ERR("ERR_INVALID_ARG", "%s: non-finite FP8 weight or scale", verb);
        return false;
    }
    return true;
}

/* DS_FP8_TO_BF16 src scale out N K: dense FP8 [N, K] (u8 slot) with f32 block scales [ceil(N/128), ceil(K/128)] into
 * bf16 or f32 out [N, K] (K % 4 == 0, N * K < 2^32). Stream-ordered and capturable. */
static int rt_km_fp8_to_bf16(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *s[3];
    int d[2];
    static const int lo[2] = {1, 4}, hi[2] = {1 << 30, 1 << 30};
    if (!rt_ds_slots(st, a, 3, s, NULL) || !rt_ds_ints(a + 3, 2, d, lo, hi) || (d[1] & 3)) {
        RT_KM_ERR("ERR_INVALID_ARG", "DS_FP8_TO_BF16 expects src scale out N K(%%4)");
        return -1;
    }
    uint64_t N = (uint64_t)d[0], K = (uint64_t)d[1], n = 0, nsc = 0;
    if (!rt_ds_mul3(N, K, 1, &n) || n >= ((uint64_t)1 << 32) || !rt_ds_mul3(rt_km_blocks(N), rt_km_blocks(K), 1, &nsc) ||
        !rt_ds_fits(s[0], DT_U8, n) || !rt_ds_fits(s[1], DT_F32, nsc) ||
        !(rt_ds_fits(s[2], DT_BF16, n) || rt_ds_fits(s[2], DT_F32, n)) || rt_l3_overlap(s[2], s[0]) ||
        rt_l3_overlap(s[2], s[1])) {
        RT_KM_ERR("ERR_INVALID_ARG", "DS_FP8_TO_BF16: u8 src[N*K], f32 scale[ceil(N/128)*ceil(K/128)], distinct bf16|f32 "
                                     "out[N*K] (16-byte aligned, N*K < 2^32) required");
        return -1;
    }
    if (!rt_km_ensure_module(st, errcode, errbuf, errsz) || !rt_ds_capture(st, a, 3, errcode, errbuf, errsz)) return -1;
    return rt_km_deq_launch(st, s[0]->dev_ptr, s[1]->dev_ptr, s[2]->dev_ptr, (uint32_t)N, (uint32_t)K, 0u, 0u,
                            (uint32_t)rt_km_blocks(K), s[2]->dtype == DT_F32 ? 1u : 0u, errcode, errbuf, errsz)
               ? 1
               : -1;
}

/* DS_FP8_TO_W4T src scale packed scales N K: dense FP8 [N, K] -> W4T (L3 layout) u32 packed [rt_w4t_packed_words] and
 * f32 scales [N, K / 128] (N % 16 == 0, K % 128 == 0). Synchronous (temporary codes, non-finite check). */
static int rt_km_fp8_to_w4t(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *s[4];
    int d[2];
    static const int lo[2] = {16, 128}, hi[2] = {1 << 24, 1 << 20};
    if (st->cu.is_capturing) {
        RT_KM_ERR("ERR_CAPTURE", "DS_FP8_TO_W4T is not allowed during CUDA Graph capture");
        return -1;
    }
    if (!rt_ds_slots(st, a, 4, s, NULL) || !rt_ds_ints(a + 4, 2, d, lo, hi) || (d[0] & 15) || (d[1] & 127)) {
        RT_KM_ERR("ERR_INVALID_ARG", "DS_FP8_TO_W4T expects src scale packed scales N(%%16) K(%%128)");
        return -1;
    }
    uint64_t N = (uint64_t)d[0], K = (uint64_t)d[1], n = 0, nsc = 0;
    uint64_t words = rt_w4t_packed_words((uint32_t)N, (uint32_t)K), ng = N * (K / 128u);
    if (!rt_ds_mul3(N, K, 1, &n) || n >= ((uint64_t)1 << 32) || !rt_ds_mul3(rt_km_blocks(N), rt_km_blocks(K), 1, &nsc) ||
        !rt_ds_fits(s[0], DT_U8, n) || !rt_ds_fits(s[1], DT_F32, nsc) || !rt_ds_fits(s[2], DT_U32, words) ||
        !rt_ds_fits(s[3], DT_F32, ng) || rt_l3_overlap(s[2], s[3])) {
        RT_KM_ERR("ERR_INVALID_ARG", "DS_FP8_TO_W4T: u8 src[N*K], f32 scale blocks, distinct u32 packed / f32 scales "
                                     "outputs (16-byte aligned) required");
        return -1;
    }
    for (int i = 2; i < 4; ++i) {
        if (rt_l3_overlap(s[i], s[0]) || rt_l3_overlap(s[i], s[1])) {
            RT_KM_ERR("ERR_INVALID_ARG", "DS_FP8_TO_W4T: outputs must not alias an input");
            return -1;
        }
    }
    RtStState *ss = rt_st_state(st);
    if (!ss || !rt_w4t_supported(st) || !rt_st_ensure_module(st, ss, errcode, errbuf, errsz) ||
        !rt_w4t_ensure_module(st, errcode, errbuf, errsz) || !rt_km_ensure_module(st, errcode, errbuf, errsz)) {
        if (!errcode[0]) RT_KM_ERR("ERR_UNSUPPORTED", "DS_FP8_TO_W4T requires an sm_80+ CUDA device");
        return -1;
    }
    CUdeviceptr codes = 0, err = 0;
    size_t ca = 0, ea = 0;
    bool ok = rt_cuda_alloc_dev(st, (size_t)(n / 2u), &codes, &ca) && rt_cuda_alloc_dev(st, 4, &err, &ea) &&
              st->cu.cuMemsetD32Async(err, 0u, 1, st->cu.stream) == CUDA_SUCCESS;
    if (!ok) RT_KM_ERR("ERR_OOM", "DS_FP8_TO_W4T: temporary device buffer allocation failed");
    bool launched = ok && rt_km_w4_launch(st, s[0]->dev_ptr, s[1]->dev_ptr, codes, s[3]->dev_ptr, (uint32_t)N, (uint32_t)K, 0u,
                               (uint32_t)rt_km_blocks(K), 0u, err, errcode, errbuf, errsz);
    ok = launched &&
         rt_km_pack(st, codes, s[2]->dev_ptr, (uint32_t)N, (uint32_t)K, errcode, errbuf, errsz) &&
         rt_km_check_flag(st, err, "DS_FP8_TO_W4T", errcode, errbuf, errsz);
    if (!ok && launched && !st->poisoned) (void)rt_cuda_sync(st);
    if (codes) rt_cuda_free_dev(st, codes, ca);
    if (err) rt_cuda_free_dev(st, err, ea);
    return ok ? 1 : -1;
}

/* True when tensor t holds F8_E4M3 codes. */
static bool rt_km_is_fp8(const RtStTensor *t) {
    return strcmp(rt_st_dtypes[t->dtype].name, "F8_E4M3") == 0;
}

/* Index of the F32 NAME.weight_scale_inv of the 2-D FP8 tensor t (named NAME.weight) with shape
 * [ceil(R / 128), ceil(C / 128)], or -1 (errcode set). */
static int rt_km_scale_tensor(const RtStFile *f, const RtStTensor *t, char *errcode, char *errbuf, size_t errsz) {
    static const char suffix[] = ".weight";
    char name[RT_ST_MAX_NAME + 16];
    size_t sl = sizeof(suffix) - 1u;
    if (t->rank != 2 || t->name_len < sl || t->name_len + 10u >= sizeof(name) ||
        memcmp(t->name + t->name_len - sl, suffix, sl) != 0) {
        RT_KM_ERR("ERR_INVALID_ARG", "FP8 weight must be a 2-D tensor named NAME.weight");
        return -1;
    }
    memcpy(name, t->name, t->name_len);
    memcpy(name + t->name_len, "_scale_inv", 11u);
    int i = rt_st_bsearch_name(f->tensors, f->by_name, f->n, name, t->name_len + 10u);
    if (i < 0) {
        RT_KM_ERR("ERR_NOT_FOUND", "FP8 weight %.*s has no weight_scale_inv", (int)(t->name_len < 150u ? t->name_len : 150u),
                  t->name);
        return -1;
    }
    const RtStTensor *c = &f->tensors[i];
    if (rt_st_dtypes[c->dtype].rt != (int)DT_F32 || c->rank != 2 || c->shape[0] != rt_km_blocks(t->shape[0]) ||
        c->shape[1] != rt_km_blocks(t->shape[1])) {
        RT_KM_ERR("ERR_INVALID_ARG", "weight_scale_inv of %.*s must be F32 [ceil(R/128), ceil(C/128)]",
                  (int)(t->name_len < 150u ? t->name_len : 150u), t->name);
        return -1;
    }
    return i;
}

/* Uploads rows [r0, r0 + nr) x bytes [c0 * es, (c0 + nc) * es) of tensor t into dense device rows at dst. */
static bool rt_km_upload_window(RtState *st, RtStState *s, const RtStFile *f, const RtStTensor *t, uint64_t r0,
                                uint64_t nr, uint64_t c0, uint64_t nc, CUdeviceptr dst, char *errcode, char *errbuf,
                                size_t errsz) {
    const RtStShard *sh = &f->shards[t->shard];
    uint64_t es = rt_st_dtypes[t->dtype].size, pitch = t->shape[1] * es;
    uint64_t off = sh->data_off + t->begin + r0 * pitch;
    if (c0 == 0 && nc == t->shape[1]) return rt_st_upload(st, s, sh, off, nr * pitch, dst, NULL, errcode, errbuf, errsz);
    return rt_ds_upload_strided(st, s, sh, off, nr, pitch, c0 * es, nc * es, dst, errcode, errbuf, errsz);
}

/* Temporary device buffers of one FP8 loader call: raw codes, scale window, W4 codes and the error flag. */
typedef struct {
    CUdeviceptr raw, sc, codes, err;
    size_t raw_a, sc_a, codes_a, err_a;
} RtKmTmp;

/* Allocates the loader temporaries (codes / err only when codes_bytes > 0). */
static bool rt_km_tmp_alloc(RtState *st, RtKmTmp *t, uint64_t raw_bytes, uint64_t sc_bytes, uint64_t codes_bytes,
                            char *errcode, char *errbuf, size_t errsz) {
    memset(t, 0, sizeof(*t));
    bool ok = rt_cuda_alloc_dev(st, (size_t)raw_bytes, &t->raw, &t->raw_a) &&
              rt_cuda_alloc_dev(st, (size_t)sc_bytes, &t->sc, &t->sc_a);
    if (ok && codes_bytes > 0)
        ok = rt_cuda_alloc_dev(st, (size_t)codes_bytes, &t->codes, &t->codes_a) &&
             rt_cuda_alloc_dev(st, 4, &t->err, &t->err_a) &&
             st->cu.cuMemsetD32Async(t->err, 0u, 1, st->cu.stream) == CUDA_SUCCESS;
    if (!ok) RT_KM_ERR("ERR_OOM", "FP8 loader: temporary device buffer allocation failed");
    return ok;
}

static void rt_km_tmp_free(RtState *st, RtKmTmp *t) {
    if (t->raw) rt_cuda_free_dev(st, t->raw, t->raw_a);
    if (t->sc) rt_cuda_free_dev(st, t->sc, t->sc_a);
    if (t->codes) rt_cuda_free_dev(st, t->codes, t->codes_a);
    if (t->err) rt_cuda_free_dev(st, t->err, t->err_a);
    memset(t, 0, sizeof(*t));
}

/* Uploads the FP8 window [r0, r0 + nr) x [c0, c0 + nc) of tensor tw and the scale blocks covering it (tensor ts) into
 * tmp->raw / tmp->sc (dense); *sp = scale blocks per window row. */
static bool rt_km_stage(RtState *st, RtStState *s, const RtStFile *f, const RtStTensor *tw, const RtStTensor *ts,
                        uint64_t r0, uint64_t nr, uint64_t c0, uint64_t nc, const RtKmTmp *tmp, uint32_t *sp,
                        char *errcode, char *errbuf, size_t errsz) {
    uint64_t rb0 = r0 / 128u, rb1 = (r0 + nr - 1u) / 128u, cb0 = c0 / 128u, cb1 = (c0 + nc - 1u) / 128u;
    *sp = (uint32_t)(cb1 - cb0 + 1u);
    return rt_km_upload_window(st, s, f, tw, r0, nr, c0, nc, tmp->raw, errcode, errbuf, errsz) &&
           rt_km_upload_window(st, s, f, ts, rb0, rb1 - rb0 + 1u, cb0, cb1 - cb0 + 1u, tmp->sc, errcode, errbuf, errsz);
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
    if (ti >= 0 && !rt_km_is_fp8(&f->tensors[ti])) return rt_ds_load_window(st, a, errcode, errbuf, errsz);
    RtSlot *dst = NULL;
    uint64_t off = 0, n = 0, end = 0;
    if (ti < 0 || !rt_l3_slot(st, a[2], false, &dst) || !rt_parse_u64(a[3], &off)) {
        RT_KM_ERR(ti == -1 ? "ERR_NOT_FOUND" : "ERR_INVALID_ARG", "KIMI_LOAD_WINDOW: unknown tensor, bad window or slot");
        return -1;
    }
    const RtStTensor *t = &f->tensors[ti];
    int si = rt_km_scale_tensor(f, t, errcode, errbuf, errsz);
    if (si < 0) return -1;
    if (!rt_ds_mul3(q.nr, q.nc, 1, &n) || n >= ((uint64_t)1 << 32) || (q.nc & 3u) || (q.c0 & 3u) || (off & 3u) ||
        __builtin_add_overflow(off, n, &end) || end > (uint64_t)dst->numel ||
        (dst->dtype != DT_BF16 && dst->dtype != DT_F32) || (dst->dev_ptr & 15u)) {
        RT_KM_ERR("ERR_INVALID_ARG", "KIMI_LOAD_WINDOW: FP8 window (nc %% 4, c0 %% 4, < 2^32 elements) must fit the "
                                     "bf16|f32 slot at a 4-element offset");
        return -1;
    }
    if (!rt_km_ensure_module(st, errcode, errbuf, errsz)) return -1;
    uint64_t sc_bytes = (rt_km_blocks(q.nr) + 1u) * (rt_km_blocks(q.nc) + 1u) * 4u;
    RtKmTmp tmp;
    uint32_t sp = 0;
    bool ok = rt_km_tmp_alloc(st, &tmp, n, sc_bytes, 0, errcode, errbuf, errsz) &&
              rt_km_stage(st, s, f, t, &f->tensors[si], q.r0, q.nr, q.c0, q.nc, &tmp, &sp, errcode, errbuf, errsz) &&
              rt_km_deq_launch(st, tmp.raw, tmp.sc, dst->dev_ptr + (CUdeviceptr)(off * rt_dtype_size(dst->dtype)),
                               (uint32_t)q.nr, (uint32_t)q.nc, (uint32_t)(q.r0 & 127u), (uint32_t)(q.c0 & 127u), sp,
                               dst->dtype == DT_F32 ? 1u : 0u, errcode, errbuf, errsz);
    if (ok) {
        CUresult sr = rt_cuda_sync(st);
        if (sr != CUDA_SUCCESS) {
            st->poisoned = st->poisoned || sr != RT_CUDA_ERROR_DIST_TIMEOUT;
            RT_KM_ERR(rt_cuda_sync_errcode(st, sr), "KIMI_LOAD_WINDOW: stream sync failed");
            ok = false;
        }
    } else if (!st->poisoned && (tmp.raw || tmp.sc)) {
        (void)rt_cuda_sync(st);
    }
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
    if (!rt_km_is_fp8(t) || t->rank != 2 || t->shape[0] != rows || t->shape[1] != cols) {
        RT_KM_ERR("ERR_INVALID_ARG", "FP8 expert weight %.150s: expected F8_E4M3 [%" PRIu64 ", %" PRIu64 "]", name, rows,
                  cols);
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
    uint32_t sp = 0;
    return rt_km_stage(st, s, f, &f->tensors[iw], &f->tensors[is], r0, nr, c0, nc, tmp, &sp, errcode, errbuf, errsz) &&
           rt_km_w4_launch(st, tmp->raw, tmp->sc, tmp->codes, dsc, (uint32_t)nr, (uint32_t)nc, (uint32_t)(r0 & 127u), sp,
                           row_off, tmp->err, errcode, errbuf, errsz);
}

/* Expert ge: gate then up rows [i0, i0 + I) into one [2I, D] W4T matrix (dpgu / dsgu), down columns [i0, i0 + I) into
 * [D, I] (dpdn / dsdn). */
static bool rt_km_load_expert(RtState *st, RtStState *s, const RtStFile *f, const RtKmMoeGeom *g, int ge,
                              CUdeviceptr dpgu, CUdeviceptr dsgu, CUdeviceptr dpdn, CUdeviceptr dsdn, const RtKmTmp *tmp,
                              char *errcode, char *errbuf, size_t errsz) {
    static const char *const proj[3] = {"gate_proj", "up_proj", "down_proj"};
    int iw[3], is[3];
    for (int k = 0; k < 3; ++k) {
        char name[160];
        snprintf(name, sizeof(name), "model.layers.%d.mlp.experts.%d.%s.weight", g->layer, ge, proj[k]);
        if (!rt_km_fp8_pair(f, name, k < 2 ? g->If : g->D, k < 2 ? g->D : g->If, &iw[k], &is[k], errcode, errbuf, errsz))
            return false;
    }
    return rt_km_quant_window(st, s, f, iw[0], is[0], g->i0, g->I, 0, g->D, 0u, dsgu, tmp, errcode, errbuf, errsz) &&
           rt_km_quant_window(st, s, f, iw[1], is[1], g->i0, g->I, 0, g->D, g->I, dsgu, tmp, errcode, errbuf, errsz) &&
           rt_km_pack(st, tmp->codes, dpgu, 2u * g->I, g->D, errcode, errbuf, errsz) &&
           rt_km_quant_window(st, s, f, iw[2], is[2], 0, g->D, g->i0, g->I, 0u, dsdn, tmp, errcode, errbuf, errsz) &&
           rt_km_pack(st, tmp->codes, dpdn, g->D, g->I, errcode, errbuf, errsz);
}

/* KIMI_LOAD_MOE_FP8_W4 fid layer E e0 I i0 I_full D gu_p gu_s dn_p dn_s: the FP8 experts e0 .. e0 + E - 1 of one layer
 * quantized straight from the shards into the Q3 MoE W4T layout (local slots 0 .. E - 1, intermediate slice
 * [i0, i0 + I) of I_full: gate / up rows, down columns; DS_LOAD_MOE_W4's buffer shapes). Rejects non-finite weights. */
static int rt_km_load_moe(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtStState *s = NULL;
    RtStFile *f = rt_ds_loader_file(st, a[0], "KIMI_LOAD_MOE_FP8_W4", &s, errcode, errbuf, errsz);
    if (!f) return -1;
    RtSlot *sl[4];
    int d[7];
    static const int lo[7] = {0, 1, 0, 128, 0, 128, 128}, hi[7] = {4096, RT_KM_MAX_E, 4096, 65536, 65536, 65536, 65536};
    if (!rt_ds_ints(a + 1, 7, d, lo, hi) || !rt_ds_slots(st, a + 8, 4, sl, NULL) || (d[3] & 127) || (d[4] & 127) ||
        (d[5] & 127) || (d[6] & 127) || d[4] + d[3] > d[5] || d[2] + d[1] > 4096) {
        RT_KM_ERR("ERR_INVALID_ARG", "KIMI_LOAD_MOE_FP8_W4 expects fid layer E(1..512) e0 I(%%128) i0(%%128) I_full(%%128) "
                                     "D(%%128) gu_p gu_s dn_p dn_s with i0 + I <= I_full, e0 + E <= 4096");
        return -1;
    }
    RtKmMoeGeom g = {d[0], (uint32_t)d[3], (uint32_t)d[4], (uint32_t)d[5], (uint32_t)d[6]};
    uint64_t E = (uint64_t)d[1], guw = rt_w4t_packed_words(2u * g.I, g.D), dnw = rt_w4t_packed_words(g.D, g.I);
    uint64_t gus = 2ull * g.I * (g.D / 128u), dns = (uint64_t)g.D * (g.I / 128u), raw = (uint64_t)g.I * g.D;
    if (!rt_ds_fits(sl[0], DT_U32, E * guw) || !rt_ds_fits(sl[1], DT_F32, E * gus) || !rt_ds_fits(sl[2], DT_U32, E * dnw) ||
        !rt_ds_fits(sl[3], DT_F32, E * dns)) {
        RT_KM_ERR("ERR_INVALID_ARG", "KIMI_LOAD_MOE_FP8_W4: destination buffer shape mismatch");
        return -1;
    }
    for (int i = 0; i < 4; ++i) {
        for (int j = i + 1; j < 4; ++j) {
            if (rt_l3_overlap(sl[i], sl[j])) {
                RT_KM_ERR("ERR_INVALID_ARG", "KIMI_LOAD_MOE_FP8_W4: destination buffers must be distinct");
                return -1;
            }
        }
    }
    if (!rt_km_ensure_module(st, errcode, errbuf, errsz)) return -1;
    uint64_t sc_bytes = (rt_km_blocks(g.D) + 1u) * (rt_km_blocks(g.I) + 1u) * 4u;
    RtKmTmp tmp;
    bool ok = rt_km_tmp_alloc(st, &tmp, raw, sc_bytes, (guw > dnw ? guw : dnw) * 4u, errcode, errbuf, errsz);
    for (uint64_t e = 0; ok && e < E; ++e) {
        ok = rt_km_load_expert(st, s, f, &g, d[2] + (int)e, sl[0]->dev_ptr + e * guw * 4u, sl[1]->dev_ptr + e * gus * 4u,
                               sl[2]->dev_ptr + e * dnw * 4u, sl[3]->dev_ptr + e * dns * 4u, &tmp, errcode, errbuf,
                               errsz);
    }
    ok = ok && rt_km_check_flag(st, tmp.err, "KIMI_LOAD_MOE_FP8_W4", errcode, errbuf, errsz);
    if (!ok && !st->poisoned && (tmp.raw || tmp.sc || tmp.codes || tmp.err)) (void)rt_cuda_sync(st);
    rt_km_tmp_free(st, &tmp);
    if (ok) s->tensors_loaded += E * 6u;
    return ok ? 1 : -1;
}

/* KIMI_ROUTE logits bias ids wts T E ngroup topk_group K norm rscale: DS_ROUTE for E <= 512. */
static int rt_km_route(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *s[4];
    int d[6];
    static const int lo[6] = {1, 2, 1, 1, 1, 0}, hi[6] = {1 << 24, RT_KM_MAX_E, 64, 64, 16, 1};
    double rs = 0;
    if (!rt_ds_slots(st, a, 4, s, NULL) || !rt_ds_ints(a + 4, 6, d, lo, hi) || !rt_ds_parse_f64(a[10], &rs) ||
        !(rs > 0.0) || rs > 1e6 || d[1] % d[2] != 0 || d[1] / d[2] < 2 || d[3] > d[2] || d[4] > d[3] * (d[1] / d[2])) {
        RT_KM_ERR("ERR_INVALID_ARG", "KIMI_ROUTE expects logits bias ids wts T E(<=512) ngroup(|E, E/ngroup>=2) "
                                     "topk_group(<=ngroup) K(<=16, <=topk_group*E/ngroup) norm(0|1) rscale>0");
        return -1;
    }
    uint64_t T = (uint64_t)d[0], E = (uint64_t)d[1], K = (uint64_t)d[4], te = 0, tk = 0;
    if (!rt_ds_mul3(T, E, 1, &te) || !rt_ds_mul3(T, K, 1, &tk) || !rt_ds_fits(s[0], DT_F32, te) ||
        !rt_ds_fits(s[1], DT_F32, E) || !rt_ds_fits(s[2], DT_I32, tk) || !rt_ds_fits(s[3], DT_F32, tk) ||
        rt_l3_overlap(s[2], s[3]) || rt_l3_overlap(s[2], s[0]) || rt_l3_overlap(s[2], s[1]) ||
        rt_l3_overlap(s[3], s[0]) || rt_l3_overlap(s[3], s[1])) {
        RT_KM_ERR("ERR_INVALID_ARG", "KIMI_ROUTE: f32 logits[T*E] bias[E], i32 ids / f32 wts [T*K] (distinct) required");
        return -1;
    }
    if (!rt_km_ensure_module(st, errcode, errbuf, errsz) || !rt_ds_capture(st, a, 4, errcode, errbuf, errsz)) return -1;
    CUdeviceptr p0 = s[0]->dev_ptr, p1 = s[1]->dev_ptr, p2 = s[2]->dev_ptr, p3 = s[3]->dev_ptr;
    uint32_t uE = (uint32_t)E, ug = (uint32_t)d[2], utg = (uint32_t)d[3], uK = (uint32_t)K, un = (uint32_t)d[5];
    float frs = (float)rs;
    void *params[] = {&p0, &p1, &p2, &p3, &uE, &ug, &utg, &uK, &un, &frs};
    return rt_km_launch(st, RT_KM_FN_ROUTE, (unsigned)T, 1u, 512u, params, errcode, errbuf, errsz);
}

/* KIMI_ROUTER_GEMV x w logits T E D: f32 logits [T, E] = x [T, D] @ w [E, D]^T (bf16), Q3's router GEMV kernel. */
static int rt_km_router_gemv(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *s[3];
    int d[3];
    static const int lo[3] = {1, 1, 8}, hi[3] = {65535, RT_KM_MAX_E, 65536};
    if (!rt_ds_slots(st, a, 3, s, NULL) || !rt_ds_ints(a + 3, 3, d, lo, hi) || (d[2] & 7)) {
        RT_KM_ERR("ERR_INVALID_ARG", "KIMI_ROUTER_GEMV expects x w logits T E(<=512) D(%%8)");
        return -1;
    }
    uint64_t T = (uint64_t)d[0], E = (uint64_t)d[1], D = (uint64_t)d[2];
    if (!rt_ds_fits(s[0], DT_BF16, T * D) || !rt_ds_fits(s[1], DT_BF16, E * D) || !rt_ds_fits(s[2], DT_F32, T * E) ||
        rt_l3_overlap(s[2], s[0]) || rt_l3_overlap(s[2], s[1])) {
        RT_KM_ERR("ERR_INVALID_ARG", "KIMI_ROUTER_GEMV: bf16 x[T*D] w[E*D], distinct f32 logits[T*E] required");
        return -1;
    }
    if (!rt_q3_ensure_module(st, errcode, errbuf, errsz) || !rt_ds_capture(st, a, 3, errcode, errbuf, errsz)) return -1;
    CUdeviceptr px = s[0]->dev_ptr, pw = s[1]->dev_ptr, pl = s[2]->dev_ptr;
    uint32_t ut = (uint32_t)T, ue = (uint32_t)E, ud = (uint32_t)D;
    void *params[] = {&px, &pw, &pl, &ut, &ue, &ud};
    return rt_q3_launch(st, RT_Q3_FN_ROUTER_GEMV, ue, ut, 64u, params, errcode, errbuf, errsz);
}

/* KIMI_MOE_GU_W4 x packed scales ids inter T I D E K: DS_MOE_GU_W4 (split-K gate / up + SiLU) for E <= 512. */
static int rt_km_moe_gu(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *s[5];
    int d[5];
    static const int lo[5] = {1, 8, 128, 1, 1}, hi[5] = {65535, 65536, 16384, RT_KM_MAX_E, 16};
    if (!rt_ds_slots(st, a, 5, s, NULL) || !rt_ds_ints(a + 5, 5, d, lo, hi) || (d[1] & 7) || (d[2] & 127) ||
        (uint64_t)d[0] * (uint64_t)d[4] > 65535u) {
        RT_KM_ERR("ERR_INVALID_ARG", "KIMI_MOE_GU_W4 expects x packed scales ids inter T I(%%8) D(%%128, <=16384) E(<=512) "
                                     "K, T*K <= 65535");
        return -1;
    }
    uint64_t T = (uint64_t)d[0], I = (uint64_t)d[1], D = (uint64_t)d[2], E = (uint64_t)d[3], K = (uint64_t)d[4];
    uint64_t words = E * rt_w4t_packed_words((uint32_t)(2u * I), (uint32_t)D), sc = E * 2u * I * (D / 128u);
    if (!rt_ds_fits(s[0], DT_BF16, T * D) || !rt_ds_fits(s[1], DT_U32, words) || !rt_ds_fits(s[2], DT_F32, sc) ||
        !rt_ds_fits(s[3], DT_I32, T * K) || !rt_ds_fits(s[4], DT_BF16, T * K * I)) {
        RT_KM_ERR("ERR_INVALID_ARG", "KIMI_MOE_GU_W4: slot dtype / size / 16-byte alignment mismatch");
        return -1;
    }
    for (int i = 0; i < 4; ++i) {
        if (rt_l3_overlap(s[4], s[i])) {
            RT_KM_ERR("ERR_INVALID_ARG", "KIMI_MOE_GU_W4: inter must not alias an input");
            return -1;
        }
    }
    if (!rt_ds_ensure_module(st, errcode, errbuf, errsz) || !rt_ds_capture(st, a, 5, errcode, errbuf, errsz)) return -1;
    CUdeviceptr p[5];
    for (int i = 0; i < 5; ++i) p[i] = s[i]->dev_ptr;
    uint32_t ui = (uint32_t)I, ud = (uint32_t)D, ue = (uint32_t)E, uk = (uint32_t)K;
    void *params[] = {&p[0], &p[1], &p[2], &p[3], &p[4], &ui, &ud, &ue, &uk};
    return rt_ds_launch(st, RT_DS_FN_MOE_GU, (unsigned)(I / 8u), (unsigned)(T * K), 1u, 128u, params, errcode, errbuf,
                        errsz);
}

/* Shared argument checks of the wide gate / up and down verbs: the optional grouping buffers (offs [E + 1], pairs
 * [T * K]) are both given or both absent, distinct from each other and from `out`. */
static bool rt_km_group_bufs(const RtSlot *offs, const RtSlot *pairs, const RtSlot *out, uint64_t E, uint64_t total) {
    if (!offs && !pairs) return true;
    return offs && pairs && rt_ds_fits(offs, DT_U32, E + 1u) && rt_ds_fits(pairs, DT_U32, total) &&
           !rt_l3_overlap(offs, pairs) && !rt_l3_overlap(offs, out) && !rt_l3_overlap(pairs, out);
}

/* KIMI_MOE_W4_GATE_UP_SILU x pgu sgu ids offs|0 pairs|0 inter T I D E K: Q3_MOE_W4_GATE_UP_SILU for E <= 512. With the
 * grouping buffers and T > 2 the pairs are grouped by kimi_moe_group (which the grouped down launch then reuses) and
 * Q3's grouped kernel runs; otherwise Q3's direct kernel (T * K <= 65535). */
static int rt_km_moe_gate_up(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *s[7];
    int d[5];
    static const bool opt[7] = {false, false, false, false, true, true, false};
    static const int lo[5] = {1, 8, 128, 1, 1}, hi[5] = {1 << 16, 65536, 65536, RT_KM_MAX_E, 16};
    if (!rt_ds_slots(st, a, 7, s, opt) || !rt_ds_ints(a + 7, 5, d, lo, hi) || (d[1] & 7) || (d[2] & 127)) {
        RT_KM_ERR("ERR_INVALID_ARG", "KIMI_MOE_W4_GATE_UP_SILU expects x pgu sgu ids offs|0 pairs|0 inter T I(%%8) D(%%128) "
                                     "E(<=512) K");
        return -1;
    }
    uint64_t T = (uint64_t)d[0], I = (uint64_t)d[1], D = (uint64_t)d[2], E = (uint64_t)d[3], K = (uint64_t)d[4];
    uint64_t total = T * K, words = E * rt_w4t_packed_words((uint32_t)(2u * I), (uint32_t)D), sc = E * 2u * I * (D / 128u);
    if (!rt_ds_fits(s[0], DT_BF16, T * D) || !rt_ds_fits(s[1], DT_U32, words) || !rt_ds_fits(s[2], DT_F32, sc) ||
        !rt_ds_fits(s[3], DT_I32, total) || !rt_ds_fits(s[6], DT_BF16, total * I) ||
        !rt_km_group_bufs(s[4], s[5], s[6], E, total)) {
        RT_KM_ERR("ERR_INVALID_ARG", "KIMI_MOE_W4_GATE_UP_SILU: dtype / shape / group-buffer mismatch");
        return -1;
    }
    for (int i = 0; i < 6; ++i) {
        if (rt_l3_overlap(s[6], s[i]) || (i < 4 && s[4] && (rt_l3_overlap(s[4], s[i]) || rt_l3_overlap(s[5], s[i])))) {
            RT_KM_ERR("ERR_INVALID_ARG", "KIMI_MOE_W4_GATE_UP_SILU: outputs must not alias an input");
            return -1;
        }
    }
    bool grouped = T > 2u && s[4] != NULL;
    if (!grouped && total > 65535u) {
        RT_KM_ERR("ERR_INVALID_ARG", "KIMI_MOE_W4_GATE_UP_SILU: direct path requires T*K <= 65535 (pass group buffers)");
        return -1;
    }
    if (!rt_q3_ensure_module(st, errcode, errbuf, errsz) || !rt_km_ensure_module(st, errcode, errbuf, errsz) ||
        !rt_ds_capture(st, a, 7, errcode, errbuf, errsz))
        return -1;
    CUdeviceptr px = s[0]->dev_ptr, pp = s[1]->dev_ptr, ps = s[2]->dev_ptr, pi = s[3]->dev_ptr, pout = s[6]->dev_ptr;
    uint32_t ut = (uint32_t)T, ui = (uint32_t)I, ud = (uint32_t)D, ue = (uint32_t)E, uk = (uint32_t)K;
    if (!grouped) {
        void *params[] = {&px, &pp, &ps, &pi, &pout, &ut, &ui, &ud, &ue, &uk};
        return rt_q3_launch(st, RT_Q3_FN_GU_DIRECT, ui / 8u, (unsigned)total, 128u, params, errcode, errbuf,
                            errsz);
    }
    CUdeviceptr po = s[4]->dev_ptr, psrt = s[5]->dev_ptr;
    void *gparams[] = {&pi, &po, &psrt, &ut, &ue, &uk};
    if (rt_km_launch(st, RT_KM_FN_GROUP, 1u, 1u, 256u, gparams, errcode, errbuf, errsz) < 0) return -1;
    void *params[] = {&px, &pp, &ps, &po, &psrt, &pout, &ut, &ui, &ud, &ue, &uk};
    return rt_q3_launch(st, RT_Q3_FN_GU_GROUPED, (ui / 8u + 3u) / 4u, ue, 128u, params, errcode, errbuf, errsz);
}

/* KIMI_MOE_W4_DOWN_ACC inter pdn sdn ids wts offs|0 pairs|0 dtmp|0 out T D I E K: Q3_MOE_W4_DOWN_ACC for E <= 512
 * (grouped when the grouping buffers, dtmp and T > 2 are given: it reads the grouping of the preceding wide gate / up
 * launch). */
static int rt_km_moe_down(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *s[9];
    int d[5];
    static const bool opt[9] = {false, false, false, false, false, true, true, true, false};
    static const int lo[5] = {1, 16, 128, 1, 1}, hi[5] = {65535, 65536, 65536, RT_KM_MAX_E, 16};
    if (!rt_ds_slots(st, a, 9, s, opt) || !rt_ds_ints(a + 9, 5, d, lo, hi) || (d[1] & 15) || (d[2] & 127)) {
        RT_KM_ERR("ERR_INVALID_ARG", "KIMI_MOE_W4_DOWN_ACC expects inter pdn sdn ids wts offs|0 pairs|0 dtmp|0 out T "
                                     "D(%%16) I(%%128) E(<=512) K");
        return -1;
    }
    uint64_t T = (uint64_t)d[0], D = (uint64_t)d[1], I = (uint64_t)d[2], E = (uint64_t)d[3], K = (uint64_t)d[4];
    uint64_t total = T * K, words = E * rt_w4t_packed_words((uint32_t)D, (uint32_t)I), sc = E * D * (I / 128u);
    bool grouped = T > 2u && s[5] != NULL && s[7] != NULL;
    if (!rt_ds_fits(s[0], DT_BF16, total * I) || !rt_ds_fits(s[1], DT_U32, words) || !rt_ds_fits(s[2], DT_F32, sc) ||
        !rt_ds_fits(s[3], DT_I32, total) || !rt_ds_fits(s[4], DT_F32, total) || !rt_ds_fits(s[8], DT_BF16, T * D) ||
        !rt_km_group_bufs(s[5], s[6], s[8], E, total) || (s[7] && !rt_ds_fits(s[7], DT_F32, total * D))) {
        RT_KM_ERR("ERR_INVALID_ARG", "KIMI_MOE_W4_DOWN_ACC: dtype / shape / workspace mismatch");
        return -1;
    }
    for (int i = 0; i < 8; ++i) {
        if (rt_l3_overlap(s[8], s[i]) || (s[7] && i != 7 && rt_l3_overlap(s[7], s[i]))) {
            RT_KM_ERR("ERR_INVALID_ARG", "KIMI_MOE_W4_DOWN_ACC: outputs must not alias an input");
            return -1;
        }
    }
    if (!rt_q3_ensure_module(st, errcode, errbuf, errsz) || !rt_ds_capture(st, a, 9, errcode, errbuf, errsz)) return -1;
    CUdeviceptr pin = s[0]->dev_ptr, pp = s[1]->dev_ptr, ps = s[2]->dev_ptr, pi = s[3]->dev_ptr, pw = s[4]->dev_ptr;
    CUdeviceptr pout = s[8]->dev_ptr;
    uint32_t ut = (uint32_t)T, ud = (uint32_t)D, ui = (uint32_t)I, ue = (uint32_t)E, uk = (uint32_t)K;
    if (!grouped) {
        void *params[] = {&pin, &pp, &ps, &pi, &pw, &pout, &ut, &ud, &ui, &ue, &uk};
        return rt_q3_launch(st, RT_Q3_FN_DN_DIRECT, ud / 8u, ut, 128u, params, errcode, errbuf, errsz);
    }
    CUdeviceptr po = s[5]->dev_ptr, psrt = s[6]->dev_ptr, pdt = s[7]->dev_ptr;
    void *params[] = {&pin, &pp, &ps, &pw, &po, &psrt, &pdt, &ut, &ud, &ui, &ue, &uk};
    if (rt_q3_launch(st, RT_Q3_FN_DN_GROUPED, (ud / 8u + 3u) / 4u, ue, 128u, params, errcode, errbuf, errsz) < 0) return -1;
    void *rparams[] = {&pdt, &pout, &ut, &ud, &uk};
    return rt_q3_launch(st, RT_Q3_FN_REDUCE_TOPK, (ud + 255u) / 256u, ut, 256u, rparams, errcode, errbuf, errsz);
}

/* KIMI_EMBED_VP table ids out N D v0 vl: vocab-parallel embedding rows (kimi_embed_vp) of a rank holding bf16 table
 * rows [v0, v0 + vl) (D % 8 == 0); out [N, D] bf16 gets zeros for the IDs another rank owns. Capturable. */
static int rt_km_embed_vp(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *s[3];
    int d[4];
    static const int lo[4] = {1, 8, 0, 1}, hi[4] = {1 << 24, 65536, 1 << 30, 1 << 30};
    if (!rt_ds_slots(st, a, 3, s, NULL) || !rt_ds_ints(a + 3, 4, d, lo, hi) || (d[1] & 7)) {
        RT_KM_ERR("ERR_INVALID_ARG", "KIMI_EMBED_VP expects table ids out N D(%%8) v0 vl");
        return -1;
    }
    uint64_t N = (uint64_t)d[0], D = (uint64_t)d[1], tv = 0, nd = 0;
    if (!rt_ds_mul3((uint64_t)d[3], D, 1, &tv) || !rt_ds_mul3(N, D, 1, &nd) || !rt_ds_fits(s[0], DT_BF16, tv) ||
        !rt_ds_fits(s[1], DT_I32, N) || !rt_ds_fits(s[2], DT_BF16, nd) || rt_l3_overlap(s[2], s[0]) ||
        rt_l3_overlap(s[2], s[1])) {
        RT_KM_ERR("ERR_INVALID_ARG", "KIMI_EMBED_VP: bf16 table[vl*D], i32 ids[N], distinct bf16 out[N*D] required");
        return -1;
    }
    if (!rt_km_ensure_module(st, errcode, errbuf, errsz) || !rt_ds_capture(st, a, 3, errcode, errbuf, errsz)) return -1;
    CUdeviceptr p0 = s[0]->dev_ptr, p1 = s[1]->dev_ptr, p2 = s[2]->dev_ptr;
    uint32_t d8 = (uint32_t)(D / 8u);
    int32_t v0 = d[2], vl = d[3];
    void *params[] = {&p0, &p1, &p2, &d8, &v0, &vl};
    return rt_km_launch(st, RT_KM_FN_EMBED, (unsigned)N, 1u, 128u, params, errcode, errbuf, errsz);
}

/* KIMI_PREPARE: this module plus the DS and Q3 modules the wide verbs launch (all before any capture). */
static int rt_km_prepare(RtState *st, char *errcode, char *errbuf, size_t errsz) {
    return rt_km_ensure_module(st, errcode, errbuf, errsz) && rt_ds_ensure_module(st, errcode, errbuf, errsz) &&
                   rt_q3_ensure_module(st, errcode, errbuf, errsz)
               ? 1
               : -1;
}

/* Returns 1 handled OK, -1 handled error, 0 not a Kimi verb (KIMI_*, DS_FP8_TO_BF16, DS_FP8_TO_W4T). */
static int rt_cuda_kimi_try_dispatch(RtState *st, const char *verb, char **toks, int ntoks, char *payload, size_t psz,
                                     char *errcode, char *errbuf, size_t errsz) {
    (void)psz;
    static const struct { const char *name; int nargs; } verbs[] = {
        {"KIMI_PREPARE", 0}, {"DS_FP8_TO_BF16", 5}, {"DS_FP8_TO_W4T", 6}, {"KIMI_LOAD_WINDOW", 4},
        {"KIMI_LOAD_MOE_FP8_W4", 12}, {"KIMI_ROUTE", 11}, {"KIMI_ROUTER_GEMV", 6}, {"KIMI_MOE_GU_W4", 10},
        {"KIMI_MOE_W4_GATE_UP_SILU", 12}, {"KIMI_MOE_W4_DOWN_ACC", 14}, {"KIMI_EMBED_VP", 7},
    };
    int vi = -1;
    for (int i = 0; i < (int)(sizeof(verbs) / sizeof(verbs[0])); ++i) {
        if (strcmp(verb, verbs[i].name) == 0) vi = i;
    }
    if (vi < 0) {
        if (strncmp(verb, "KIMI_", 5) != 0) return 0;
        RT_KM_ERR("ERR_PARSE", "unknown KIMI verb");
        return -1;
    }
    payload[0] = '\0';
    if (ntoks != 3 + verbs[vi].nargs) {
        RT_KM_ERR("ERR_PARSE", "%s expects %d arguments", verb, verbs[vi].nargs);
        return -1;
    }
    if (!rt_l3_supported(st)) {
        RT_KM_ERR("ERR_UNSUPPORTED", "Kimi verbs require an sm_80+ NVIDIA CUDA device");
        return -1;
    }
    char **a = toks + 3;
    switch (vi) {
        case 0: return rt_km_prepare(st, errcode, errbuf, errsz);
        case 1: return rt_km_fp8_to_bf16(st, a, errcode, errbuf, errsz);
        case 2: return rt_km_fp8_to_w4t(st, a, errcode, errbuf, errsz);
        case 3: return rt_km_load_window(st, a, errcode, errbuf, errsz);
        case 4: return rt_km_load_moe(st, a, errcode, errbuf, errsz);
        case 5: return rt_km_route(st, a, errcode, errbuf, errsz);
        case 6: return rt_km_router_gemv(st, a, errcode, errbuf, errsz);
        case 7: return rt_km_moe_gu(st, a, errcode, errbuf, errsz);
        case 8: return rt_km_moe_gate_up(st, a, errcode, errbuf, errsz);
        case 9: return rt_km_moe_down(st, a, errcode, errbuf, errsz);
        default: return rt_km_embed_vp(st, a, errcode, errbuf, errsz);
    }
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
