#ifndef ALIEN_ML_RT_CUDA_CONV1D_DIRECT_H
#define ALIEN_ML_RT_CUDA_CONV1D_DIRECT_H

/* -------------------------------------------------------------------------
 * Direct 1-D convolution / transposed-convolution kernels (FP32 activations and weights)
 *
 * Implicit-GEMM direct conv over channels-last [rows][channels] activations with fused SnakeBeta input
 * activation and a fused epilogue (bias, GELU, scaled residual, SnakeBeta output / dual output). No im2col
 * buffer: each 16-channel chunk of the input span is staged once in shared memory and read by every tap.
 * Transposed convs with kernel = taps * stride run as K = taps convs over the stride-tiled weight layout of
 * TTS_TCONV_WPREP (output column p * Co + co), and point-wise convs / Linear layers as K = 1.
 *   C1D_PREPARE
 *   C1D_CONV x w bias res gamma sa sib oa oib y y2 ws T L Ci N K dil pad oc epi mode
 *                          (y[t, n] = epi(sum_{k, c} act(x[t + k dil - pad, c]) w[n, k Ci + c]); mode 3 =
 *                           error-compensated 3xTF32 tensor cores (FP32-level accuracy), mode 1 = TF32)
 * Weights are [N][K * Ci] (TTS_CONV_WPREP / TTS_TCONV_WPREP / nn.Linear layout). Every slot operand is checked
 * for residency, dtype, overflow-safe element count and aliasing (helpers shared with rt_cuda_tts.h, which must
 * be included first). Pure host validation, shared-memory sizing, FP64 tile/split-K cost modeling, verb
 * classification, and launch planning live in freestanding Typed Alien-S (ext/ml/kernels/rt_c8b_conv1d_leaves.aln).
 * Launches are stream-ordered and CUDA-Graph capturable after C1D_PREPARE; reductions have a fixed order, so
 * results are bitwise reproducible.
 *
 * Pure-Alien PTX overlay (rt_cuda_conv1d_direct_ptx.h) is emitted at build time by
 * ext/ml/kernels/emit_ml_ptx.aln from ext/ml/kernels/emit_conv1d_direct.aln
 * (PTX 7.0, sm_80+; 0 spills and 0 stack on sm_80 & sm_90).
 * ------------------------------------------------------------------------- */

#include <stdarg.h>
#include <stddef.h>
#include "rt_common.h"

#if defined(ALIEN_ML_HAVE_GENERATED_PTX) && !defined(ALIEN_ML_HAVE_C8B_LEAVES)
#error "ext/ml/rt_cuda_conv1d_direct.h requires -DALIEN_ML_HAVE_C8B_LEAVES and rt_c8b_conv1d_leaves.o on PTX builds"
#endif

/* Pure-Alien PTX emitted into build-time overlay rt_cuda_conv1d_direct_ptx.h
 * by ext/ml/kernels/emit_ml_ptx.aln (source: ext/ml/kernels/emit_conv1d_direct.aln). */
#ifdef ALIEN_ML_HAVE_GENERATED_PTX
#include "rt_cuda_conv1d_direct_ptx.h"
#endif

enum {
    RT_C1D_T128x96 = 0,
    RT_C1D_T128x64,
    RT_C1D_T64x128,
    RT_C1D_T64x64,
    RT_C1D_NTILES
};

/* Function table: [0, 4) 3xTF32 BK = 16, [4, 8) TF32 BK = 16, [8, 11) 3xTF32 BK = 32 (tiles 0..2), then split-K finish. */
#define RT_C1D_FN_K32 (2 * RT_C1D_NTILES)
#define RT_C1D_FN_SPLITK (RT_C1D_FN_K32 + 3)
#define RT_C1D_FN_FINAL (RT_C1D_FN_SPLITK + 1)
#define RT_C1D_FN_WATTN (RT_C1D_FN_FINAL + 1)
#define RT_C1D_FN_RES (RT_C1D_FN_WATTN + 1)
#define RT_C1D_NFN (RT_C1D_FN_RES + 1)
#define RT_C1D_MAX_SPLIT 16

#ifdef ALIEN_ML_HAVE_C8B_LEAVES
/* Pinned flat layouts matching struct-layout C8bC1dConvReq / C8bC1dConvPlan in rt_c8b_conv1d_leaves.aln. */
typedef struct {
    int64_t dim_t, dim_l, dim_ci, dim_n, dim_k, dil, pad;
    int64_t oc, epi, mode, sms, max_smem, force_tile, rsv;
} C8bC1dConvReqDesc;

typedef struct {
    int64_t fn_idx, gx, gy, nsplit, smem, ocv, rb, tile;
} C8bC1dConvPlanDesc;

_Static_assert(sizeof(C8bC1dConvReqDesc) == 112 && offsetof(C8bC1dConvReqDesc, oc) == 56 &&
                   offsetof(C8bC1dConvReqDesc, force_tile) == 96,
               "C8bC1dConvReqDesc must match C8bC1dConvReq");
_Static_assert(sizeof(C8bC1dConvPlanDesc) == 64 && offsetof(C8bC1dConvPlanDesc, smem) == 32 &&
                   offsetof(C8bC1dConvPlanDesc, tile) == 56,
               "C8bC1dConvPlanDesc must match C8bC1dConvPlan");

/* Tile, kernel and split-K ordinals hard-coded in rt_c8b_conv1d_leaves.aln. */
_Static_assert(RT_C1D_T128x96 == 0 && RT_C1D_T128x64 == 1 && RT_C1D_T64x128 == 2 && RT_C1D_T64x64 == 3 &&
                   RT_C1D_NTILES == 4 && RT_C1D_FN_K32 == 8 && RT_C1D_FN_SPLITK == 11 && RT_C1D_FN_FINAL == 12 &&
                   RT_C1D_FN_WATTN == 13 && RT_C1D_FN_RES == 14 && RT_C1D_NFN == 15 && RT_C1D_MAX_SPLIT == 16,
               "C1D tile/kernel ordinals must match rt_c8b_conv1d_leaves.aln");

extern int64_t c8b_c1d_classify_verb(const uint8_t *verb, int64_t vlen, int64_t na);
extern int64_t c8b_c1d_parse_force_tile(const uint8_t *env, int64_t elen);
/* Dynamic shared memory of tile t with bk-float rows: NA A stages of (BM + (K-1) dil) rows + 3 B stages of BN rows.
 * c1d_body uses NA = 3 A stages when K == 1 and NA = 2 otherwise. */
extern int64_t c8b_c1d_smem_bk(int64_t ti, int64_t kv, int64_t dil, int64_t bk);
/* Picks the tile and split-K factor with the smallest modeled time: waves (2 CTAs per SM) x per-CTA MACs at the tile
 * efficiency (about 25 TFLOP/s effective for a full wave of 128x96 tiles), plus the split-K reduction (HBM traffic +
 * launch) when nsplit > 1. Tiles whose BN does not divide N are used only when none does. ws_cap bounds nsplit * T * N
 * (0: no split-K). Returns the tile, or -1 when no tile fits in shared memory. Tile efficiency:
 * Relative throughput of a full wave of each tile on A100 (measured on the Code2Wav conv shapes).
 * The 128x96 kernels are built without split-K (register budget). */
extern int64_t c8b_c1d_pick(int64_t sms, int64_t max_smem, int64_t force_tile, int64_t tv, int64_t nv, int64_t ci,
                            int64_t kv, int64_t dil, int64_t ny, int64_t ws_cap, uint8_t *out, int64_t olen);
extern int64_t c8b_c1d_plan_conv(const uint8_t *req, int64_t rlen, const uint8_t *slots, int64_t slen, uint8_t *out,
                                 int64_t olen);
extern int64_t c8b_c1d_plan_final(int64_t tv, int64_t cv, const uint8_t *slots, int64_t slen, uint8_t *out,
                                  int64_t olen);
extern int64_t c8b_c1d_plan_wattn(int64_t tv, int64_t hv, int64_t win, int64_t scale_bits, const uint8_t *slots,
                                  int64_t slen, uint8_t *out, int64_t olen);
extern int64_t c8b_c1d_plan_res(int64_t tv, int64_t cv, int64_t kv, int64_t dil, int64_t pad, int64_t max_smem,
                                const uint8_t *slots, int64_t slen, uint8_t *out, int64_t olen);

static const char *const k_rt_c1d_names[RT_C1D_NFN] = {
    "c1d_conv_128x96_x3", "c1d_conv_128x64_x3", "c1d_conv_64x128_x3", "c1d_conv_64x64_x3",
    "c1d_conv_128x96_x1", "c1d_conv_128x64_x1", "c1d_conv_64x128_x1", "c1d_conv_64x64_x1",
    "c1d_conv_128x96k32_x3", "c1d_conv_128x64k32_x3", "c1d_conv_64x128k32_x3", "c1d_splitk_epi",
    "c1d_final_conv", "c1d_window_attn", "c1d_res_64x96k32_x3"
};

#define RT_C1D_BAD(...) rt_tts_err(errcode, "ERR_INVALID_ARG", errbuf, errsz, __VA_ARGS__)

/* Diagnostics indexed by -rc - 1 for the negative codes of c8b_c1d_plan_{conv,final,wattn,res}. */
static const char *const k_rt_c1d_conv_err[14] = {
    ("need 1<=T,L<=2^26, 16<=Ci<=16384 (multiple of 16), 8<=N<=65536 (multiple of 8), 1<=K<=16, 1<=dil<=64, "
     "0<=pad<=(K-1)*dil, epi 0|1, mode 1|3"),
    "size overflow", "slot dtype/size mismatch", "sa and sib must be given together",
    "oa/oib slot mismatch (both or neither, >= oc elements)", "output snake needs an even oc dividing N",
    "y2 requires an output snake (oa, oib)", "gamma requires a residual", "output aliases an input",
    "y2 aliases y or res", "ws aliases an operand", "res partially overlaps y",
    "(K-1)*dil too large for shared memory", "split-K grid too large"
};
static const char *const k_rt_c1d_final_err[4] = {
    "need 1<=T<=2^26, 1<=C<=4096", "size overflow", "slot dtype/size/aliasing mismatch", "grid too large"
};
static const char *const k_rt_c1d_wattn_err[4] = {
    "need 1<=T<=2^24, 1<=H<=256, 1<=window<=96, finite scale>0", "size overflow",
    "slot dtype/size/aliasing mismatch", "grid too large"
};
static const char *const k_rt_c1d_res_err[6] = {
    "need 1<=T<=2^26, C=96, 1<=K<=16, 1<=dil<=64, 0<=pad<=(K-1)*dil", "size overflow",
    "slot dtype/size mismatch (na/nib together; y2 needs na)", "output aliases an input", "y2 aliases x",
    "(K-1)*dil too large for shared memory"
};
#define RT_C1D_BAD_RC(verb, tab, rc) RT_C1D_BAD(verb ": %s", (tab)[-(rc) - 1])

static bool rt_c1d_ensure_module(RtState *st, char *errcode, char *errbuf, size_t errsz) {
    if (!st->is_cuda || !st->cu.loaded || st->cu.is_mock) {
        rt_tts_err(errcode, "ERR_NO_CUDA", errbuf, errsz, "C1D kernels require a physical CUDA backend");
        return false;
    }
    if (st->cu.c1d_mod) return true;
    if (st->cu.is_capturing) {
        rt_tts_err(errcode, "ERR_CAPTURE", errbuf, errsz, "call C1D_PREPARE before CUDA Graph capture");
        return false;
    }
#ifndef ALIEN_ML_HAVE_GENERATED_PTX
    rt_tts_err(errcode, "ERR_NO_CUDA", errbuf, errsz, "conv1d direct built without generated PTX overlay");
    return false;
#else
    CUmodule mod = NULL;
    CUresult r = st->cu.cuModuleLoadDataEx(&mod, RT_C1D_PTX, 0, NULL, NULL);
    if (r != CUDA_SUCCESS || !mod) {
        rt_tts_err(errcode, "ERR_CUDA", errbuf, errsz, "cuModuleLoadDataEx(conv1d direct) failed: %d", (int)r);
        return false;
    }
    typedef CUresult (*RtC1dSetAttrFn)(CUfunction, int, int);
    RtC1dSetAttrFn set_attr = NULL;
    if (st->cu.dl_handle) {
        void *sym = dlsym(st->cu.dl_handle, "cuFuncSetAttribute");
        memcpy(&set_attr, &sym, sizeof(set_attr));
    }
    int optin = 48 * 1024, sms = 108;
    if (st->cu.cuDeviceGetAttribute) {
        int v = 0;
        if (st->cu.cuDeviceGetAttribute(&v, 97 /* MAX_SHARED_MEMORY_PER_BLOCK_OPTIN */, st->cu.dev) == CUDA_SUCCESS && v > 0)
            optin = v;
        if (st->cu.cuDeviceGetAttribute(&v, 16 /* MULTIPROCESSOR_COUNT */, st->cu.dev) == CUDA_SUCCESS && v > 0) sms = v;
    }
    if (!set_attr) optin = 48 * 1024;
    CUfunction fn[RT_C1D_NFN];
    memset(fn, 0, sizeof(fn));
    for (int i = 0; i < RT_C1D_NFN; ++i) {
        r = st->cu.cuModuleGetFunction(&fn[i], mod, k_rt_c1d_names[i]);
        if (r == CUDA_SUCCESS && set_attr && optin > 48 * 1024 && (i < RT_C1D_FN_SPLITK || i == RT_C1D_FN_RES))
            r = set_attr(fn[i], 8 /* MAX_DYNAMIC_SHARED_SIZE_BYTES */, optin);
        if (r != CUDA_SUCCESS || !fn[i]) {
            st->cu.cuModuleUnload(mod);
            rt_tts_err(errcode, "ERR_CUDA", errbuf, errsz, "c1d module setup (%s) failed: %d", k_rt_c1d_names[i], (int)r);
            return false;
        }
    }
    memcpy(st->cu.c1d_fn, fn, sizeof(fn));
    st->cu.c1d_max_smem = optin;
    st->cu.c1d_sms = sms;
    const char *ft = getenv("ALIEN_C1D_TILE");
    st->cu.c1d_force_tile = ft ? (int)c8b_c1d_parse_force_tile((const uint8_t *)ft, (int64_t)strnlen(ft, 2u)) : -1;
    st->cu.c1d_mod = mod;
    return true;
#endif
}

/* Loads n operand slots. An unknown handle clears every descriptor, so the leaf planners still report bad dims and
 * size overflow first and then the slot mismatch. */
static void rt_c1d_load_raw(RtState *st, char **a, const int *pos, int n, RtTtsArg *ops, RtTtsSlotDesc *ds) {
    for (int i = 0; i < n; ++i) {
        if (rt_tts_raw_slot(st, a[pos[i]], &ops[i], &ds[i])) continue;
        memset(ds, 0, (size_t)n * sizeof(*ds));
        return;
    }
}

/* C1D_CONV x w bias res gamma sa sib oa oib y y2 ws T L Ci N K dil pad oc epi mode
 *   y[t, n] = epi(sum_{k, c} act(x[t + k dil - pad, c]) w[n, k Ci + c]) for t < T, n < N; x rows outside [0, L) are
 *   zero. act = SnakeBeta(sa, sib) per input channel when sa != 0. Epilogue: v = acc + bias[n]; GELU when epi = 1;
 *   v = res + gamma[n] v when res != 0 (res may be y itself); with oa: SnakeBeta(oa, oib)[n % oc] of v goes to y2
 *   (y keeps v) or, when y2 = 0, replaces v. mode 3 = 3xTF32 (FP32 accuracy), mode 1 = one TF32 product. ws (optional
 *   f32 scratch, not aliasing anything) enables split-K for under-filled grids; results depend only on the shape. */
static int rt_c1d_conv(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    static const int k_sp[12] = {0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11};
    int d[10];
    RtTtsArg ops[12];
    RtTtsSlotDesc ds[12];
    if (!rt_tts_ints(a + 12, 10, d)) return RT_C1D_BAD("C1D_CONV: integer parse error");
    rt_c1d_load_raw(st, a, k_sp, 12, ops, ds);
    C8bC1dConvReqDesc req = {
        d[0], d[1], d[2], d[3], d[4], d[5], d[6], d[7], d[8], d[9],
        st->cu.c1d_sms, st->cu.c1d_max_smem, st->cu.c1d_force_tile, 0
    };
    C8bC1dConvPlanDesc pl = {0};
    /* y may BE res (in-place residual: each element is read then written by one thread), nothing else may overlap.
     * 3xTF32 multi-tap convs with Ci % 32 == 0 use 32-channel stages when two CTAs still fit per SM. */
    int64_t rc = c8b_c1d_plan_conv((const uint8_t *)&req, (int64_t)sizeof(req), (const uint8_t *)ds, (int64_t)sizeof(ds),
                                   (uint8_t *)&pl, (int64_t)sizeof(pl));
    if (rc != 0) return RT_C1D_BAD_RC("C1D_CONV", k_rt_c1d_conv_err, rc);
    /* Captured slots are recorded in two batches (the recorder takes at most 11 handles per call; zeros are skipped). */
    uint64_t hs[12];
    for (int i = 0; i < 12; ++i) hs[i] = ops[i].h;
    if (!rt_cuda_flash_capture_slots(st, hs, 6, errcode, errbuf, errsz) ||
        !rt_cuda_flash_capture_slots(st, hs + 6, 6, errcode, errbuf, errsz))
        return -1;
    int Tv = d[0], Lv = d[1], Civ = d[2], Nv = d[3], Kv = d[4], dilv = d[5], padv = d[6];
    int ocv = (int)pl.ocv, epiv = d[8], nsplit = (int)pl.nsplit;
    CUdeviceptr zero = 0;   /* fused-residual operands (unused by plain convs) */
    void *params[] = {
        &ops[0].p, &ops[1].p, &ops[2].p, &ops[3].p, &ops[4].p, &ops[5].p, &ops[6].p, &ops[7].p,
        &ops[8].p, &ops[9].p, &ops[10].p, &Tv, &Lv, &Civ, &Nv, &Kv, &dilv, &padv, &ocv, &epiv,
        &ops[11].p, &nsplit, &zero, &zero, &zero, &zero
    };
    CUresult r = st->cu.cuLaunchKernel(st->cu.c1d_fn[pl.fn_idx], (unsigned)pl.gx, (unsigned)pl.gy, (unsigned)nsplit,
                                       256u, 1u, 1u, (unsigned)pl.smem, st->cu.stream, params, NULL);
    if (r != CUDA_SUCCESS)
        return rt_tts_err(errcode, "ERR_CUDA", errbuf, errsz, "c1d kernel %s launch failed: %d",
                          k_rt_c1d_names[pl.fn_idx], (int)r);
    st->cuda_launches++;
    if (nsplit > 1) {
        void *rp[] = {
            &ops[11].p, &nsplit, &ops[2].p, &ops[3].p, &ops[4].p, &ops[7].p, &ops[8].p,
            &ops[9].p, &ops[10].p, &Tv, &Nv, &ocv, &epiv
        };
        r = st->cu.cuLaunchKernel(st->cu.c1d_fn[RT_C1D_FN_SPLITK], (unsigned)pl.rb, 1u, 1u, 256u, 1u, 1u, 0u,
                                  st->cu.stream, rp, NULL);
        if (r != CUDA_SUCCESS)
            return rt_tts_err(errcode, "ERR_CUDA", errbuf, errsz, "c1d_splitk_epi launch failed: %d", (int)r);
        st->cuda_launches++;
    }
    return 1;
}

/* C1D_FINAL x pcm T C w b: pcm[t] = clamp(b + sum_{k < 7, c} w[c, k] x[t + k - 6, c], -1, 1) over a pre-activated input
 * (rows before 0 are zero); w is the raw [1][C][7] conv weight. */
static int rt_c1d_final(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    static const int k_sp[4] = {0, 1, 4, 5};
    int T = 0, C = 0;
    RtTtsArg ops[4];
    RtTtsSlotDesc ds[4];
    int64_t gx = 0;
    if (!rt_parse_int(a[2], &T) || !rt_parse_int(a[3], &C)) return RT_C1D_BAD("C1D_FINAL: integer parse error");
    rt_c1d_load_raw(st, a, k_sp, 4, ops, ds);
    int64_t rc = c8b_c1d_plan_final(T, C, (const uint8_t *)ds, (int64_t)sizeof(ds), (uint8_t *)&gx, 8);
    if (rc != 0) return RT_C1D_BAD_RC("C1D_FINAL", k_rt_c1d_final_err, rc);
    uint64_t hs[4] = {ops[0].h, ops[1].h, ops[2].h, ops[3].h};
    if (!rt_cuda_flash_capture_slots(st, hs, 4, errcode, errbuf, errsz)) return -1;
    void *params[] = {&ops[0].p, &ops[1].p, &T, &C, &ops[2].p, &ops[3].p};
    CUresult r = st->cu.cuLaunchKernel(st->cu.c1d_fn[RT_C1D_FN_FINAL], (unsigned)gx, 1u, 1u, 256u, 1u, 1u, 0u,
                                       st->cu.stream, params, NULL);
    if (r != CUDA_SUCCESS)
        return rt_tts_err(errcode, "ERR_CUDA", errbuf, errsz, "c1d_final_conv launch failed: %d", (int)r);
    st->cuda_launches++;
    return 1;
}

/* C1D_WATTN qkv out T H window scale: sliding-window causal attention over rows [q | k | v] (H heads of 64 fp32 each);
 * out[t, h] = softmax_{j in (t - window, t]}(scale q_t . k_j) v_j (exact two-pass softmax, fixed reduction order). */
static int rt_c1d_wattn(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    static const int k_sp[2] = {0, 1};
    int T = 0, H = 0, win = 0;
    float scale = 0.0f;
    uint32_t sb = 0;
    RtTtsArg ops[2];
    RtTtsSlotDesc ds[2];
    int64_t gx = 0;
    if (!rt_parse_int(a[2], &T) || !rt_parse_int(a[3], &H) || !rt_parse_int(a[4], &win) || !rt_tts_f32(a[5], &scale))
        return RT_C1D_BAD("C1D_WATTN: integer/float parse error");
    memcpy(&sb, &scale, 4);
    rt_c1d_load_raw(st, a, k_sp, 2, ops, ds);
    int64_t rc = c8b_c1d_plan_wattn(T, H, win, (int64_t)sb, (const uint8_t *)ds, (int64_t)sizeof(ds), (uint8_t *)&gx, 8);
    if (rc != 0) return RT_C1D_BAD_RC("C1D_WATTN", k_rt_c1d_wattn_err, rc);
    uint64_t hs[2] = {ops[0].h, ops[1].h};
    if (!rt_cuda_flash_capture_slots(st, hs, 2, errcode, errbuf, errsz)) return -1;
    void *params[] = {&ops[0].p, &ops[1].p, &T, &H, &win, &scale};
    CUresult r = st->cu.cuLaunchKernel(st->cu.c1d_fn[RT_C1D_FN_WATTN], (unsigned)gx, 1u, 1u, 128u, 1u, 1u, 0u,
                                       st->cu.stream, params, NULL);
    if (r != CUDA_SUCCESS)
        return rt_tts_err(errcode, "ERR_CUDA", errbuf, errsz, "c1d_window_attn launch failed: %d", (int)r);
    st->cuda_launches++;
    return 1;
}

/* C1D_RES s w1 b1 qa qib w2 b2 x na nib y2 T C K dil pad: fused residual unit over C = 96 channels (one CTA owns whole
 * rows): q = snake_{qa,qib}(conv_{K,dil,pad}(s; w1) + b1), x += q . w2^T + b2 (w2 [C][C]) in place, y2 =
 * snake_{na,nib}(x) when na is given. 3xTF32 (FP32 accuracy). */
static int rt_c1d_res(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    static const int k_sp[11] = {0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10};
    int d[5];
    RtTtsArg ops[11];
    RtTtsSlotDesc ds[11];
    int64_t out[2] = {0, 0};
    if (!rt_tts_ints(a + 11, 5, d)) return RT_C1D_BAD("C1D_RES: integer parse error");
    rt_c1d_load_raw(st, a, k_sp, 11, ops, ds);
    int64_t rc = c8b_c1d_plan_res(d[0], d[1], d[2], d[3], d[4], st->cu.c1d_max_smem, (const uint8_t *)ds,
                                  (int64_t)sizeof(ds), (uint8_t *)out, (int64_t)sizeof(out));
    if (rc != 0) return RT_C1D_BAD_RC("C1D_RES", k_rt_c1d_res_err, rc);
    uint64_t hs[11];
    for (int i = 0; i < 11; ++i) hs[i] = ops[i].h;
    if (!rt_cuda_flash_capture_slots(st, hs, 11, errcode, errbuf, errsz)) return -1;
    CUdeviceptr zero = 0;
    int Tv = d[0], Lv = d[0], Cv = d[1], Nv = d[1], Kv = d[2], dv = d[3], pv = d[4], ocv = d[1], epiv = 0, ns = 1;
    void *params[] = {
        &ops[0].p, &ops[1].p, &ops[2].p, &ops[7].p, &zero, &zero, &zero, &ops[3].p, &ops[4].p, &ops[7].p, &ops[10].p,
        &Tv, &Lv, &Cv, &Nv, &Kv, &dv, &pv, &ocv, &epiv, &zero, &ns, &ops[5].p, &ops[6].p, &ops[8].p, &ops[9].p
    };
    CUresult r = st->cu.cuLaunchKernel(st->cu.c1d_fn[RT_C1D_FN_RES], (unsigned)out[0], 1u, 1u, 256u, 1u, 1u,
                                       (unsigned)out[1], st->cu.stream, params, NULL);
    if (r != CUDA_SUCCESS) return rt_tts_err(errcode, "ERR_CUDA", errbuf, errsz, "c1d_res launch failed: %d", (int)r);
    st->cuda_launches++;
    return 1;
}

#undef RT_C1D_BAD_RC
#undef RT_C1D_BAD
#endif /* ALIEN_ML_HAVE_C8B_LEAVES */

static int rt_cuda_conv1d_try_dispatch(RtState *st, const char *verb, char **toks, int ntoks, char *payload, size_t psz,
                                       char *errcode, char *errbuf, size_t errsz) {
    (void)payload;
    (void)psz;
    if (strncmp(verb, "C1D_", 4) != 0) return 0;
#ifndef ALIEN_ML_HAVE_C8B_LEAVES
    (void)st;
    (void)toks;
    (void)ntoks;
    return rt_tts_err(errcode, "ERR_NO_CUDA", errbuf, errsz, "C1D requires -DALIEN_ML_HAVE_C8B_LEAVES");
#else
    char **a = toks + 3;
    const int na = ntoks - 3;
    int64_t vid = c8b_c1d_classify_verb((const uint8_t *)verb, (int64_t)strnlen(verb, 12u), na);
    if (vid == 0) return 0;
    if (vid < 0) return rt_tts_err(errcode, "ERR_PARSE", errbuf, errsz, "%s: wrong argument count %d", verb, na);
    if (!rt_c1d_ensure_module(st, errcode, errbuf, errsz)) return -1;
    if (vid == 1) return 1;
    if (vid == 2) return rt_c1d_conv(st, a, errcode, errbuf, errsz);
    if (vid == 3) return rt_c1d_res(st, a, errcode, errbuf, errsz);
    if (vid == 4) return rt_c1d_wattn(st, a, errcode, errbuf, errsz);
    return rt_c1d_final(st, a, errcode, errbuf, errsz);
#endif
}

#endif /* ALIEN_ML_RT_CUDA_CONV1D_DIRECT_H */
