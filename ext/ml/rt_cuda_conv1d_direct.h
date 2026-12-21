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
 *   C1D_CONV x w bias res gamma sa sib oa oib y y2 T L Ci N K dil pad oc epi mode
 *                          (y[t, n] = epi(sum_{k, c} act(x[t + k dil - pad, c]) w[n, k Ci + c]); mode 3 =
 *                           error-compensated 3xTF32 tensor cores (FP32-level accuracy), mode 1 = TF32)
 * Weights are [N][K * Ci] (TTS_CONV_WPREP / TTS_TCONV_WPREP / nn.Linear layout). Every slot operand is checked
 * for residency, dtype, overflow-safe element count and aliasing (helpers shared with rt_cuda_tts.h, which must
 * be included first). Launches are stream-ordered and CUDA-Graph capturable after C1D_PREPARE; reductions have
 * a fixed order, so results are bitwise reproducible.
 *
 * Pure-Alien PTX overlay (rt_cuda_conv1d_direct_ptx.h) is emitted at build time by
 * ext/ml/kernels/emit_ml_ptx.aln from ext/ml/kernels/emit_conv1d_direct.aln
 * (PTX 7.0, sm_80+; 0 spills and 0 stack on sm_80 & sm_90).
 * ------------------------------------------------------------------------- */

#include <math.h>
#include <stdarg.h>
#include "rt_common.h"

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

static const char *const k_rt_c1d_names[RT_C1D_NFN] = {
    "c1d_conv_128x96_x3", "c1d_conv_128x64_x3", "c1d_conv_64x128_x3", "c1d_conv_64x64_x3",
    "c1d_conv_128x96_x1", "c1d_conv_128x64_x1", "c1d_conv_64x128_x1", "c1d_conv_64x64_x1",
    "c1d_conv_128x96k32_x3", "c1d_conv_128x64k32_x3", "c1d_conv_64x128k32_x3", "c1d_splitk_epi", "c1d_final_conv", "c1d_window_attn", "c1d_res_64x96k32_x3"
};
static const int k_rt_c1d_tile[RT_C1D_NTILES][2] = {{128, 96}, {128, 64}, {64, 128}, {64, 64}};
/* Relative throughput of a full wave of each tile on A100 (measured on the Code2Wav conv shapes). */
static const double k_rt_c1d_eff[RT_C1D_NTILES] = {1.0, 0.9, 0.85, 0.7};

#define RT_C1D_BAD(...) rt_tts_err(errcode, "ERR_INVALID_ARG", errbuf, errsz, __VA_ARGS__)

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
    st->cu.c1d_force_tile = -1;
    const char *ft = getenv("ALIEN_C1D_TILE");
    if (ft && ft[0] >= '0' && ft[0] < '0' + RT_C1D_NTILES && ft[1] == '\0') st->cu.c1d_force_tile = ft[0] - '0';
    st->cu.c1d_mod = mod;
    return true;
#endif
}

/* Dynamic shared memory of tile t with bk-float rows: NA A stages of (BM + (K-1) dil) rows + 3 B stages of BN rows. */
static int64_t rt_c1d_smem_bk(int t, int K, int dil, int bk) {
    const int64_t na = K == 1 ? 3 : 2;
    return (na * ((int64_t)k_rt_c1d_tile[t][0] + (int64_t)(K - 1) * dil) + 3 * (int64_t)k_rt_c1d_tile[t][1]) * 4 * bk;
}
static int64_t rt_c1d_smem(int t, int K, int dil) { return rt_c1d_smem_bk(t, K, dil, 16); }

/* Picks the tile and split-K factor with the smallest modeled time: waves (2 CTAs per SM) x per-CTA MACs at the tile
 * efficiency (about 25 TFLOP/s effective for a full wave of 128x96 tiles), plus the split-K reduction (HBM traffic +
 * launch) when nsplit > 1. Tiles whose BN does not divide N are used only when none does. ws_cap bounds nsplit * T * N
 * (0: no split-K). Returns the tile, or -1 when no tile fits in shared memory. */
static int rt_c1d_pick(const RtState *st, int T, int N, int Ci, int K, int dil, int64_t ny, int64_t ws_cap, int *nsplit) {
    const double slots = 2.0 * (double)(st->cu.c1d_sms > 0 ? st->cu.c1d_sms : 108), per_slot = 25e12 / 216.0;
    const int nck = Ci / 16;
    const int64_t max_s_ws = (ny > 0 && ws_cap > 0) ? (ws_cap / ny) : 0;
    int best = -1;
    double best_ns = 0.0;
    *nsplit = 1;
    for (int pass = 0; pass < 2 && best < 0; ++pass)
        for (int t = 0; t < RT_C1D_NTILES; ++t) {
            const int bm = k_rt_c1d_tile[t][0], bn = k_rt_c1d_tile[t][1];
            if (st->cu.c1d_force_tile >= 0 && t != st->cu.c1d_force_tile &&
                rt_c1d_smem(st->cu.c1d_force_tile, K, dil) <= st->cu.c1d_max_smem)
                continue;
            if ((pass == 0 && N % bn != 0) || rt_c1d_smem(t, K, dil) > st->cu.c1d_max_smem) continue;
            const double ctas = (double)((T + bm - 1) / bm) * (double)((N + bn - 1) / bn);
            /* The 128x96 kernels are built without split-K (register budget). */
            for (int s = 1; s <= (t == RT_C1D_T128x96 ? 1 : RT_C1D_MAX_SPLIT) && s <= nck; ++s) {
                if (s > 1 && (int64_t)s > max_s_ws) break;
                const double macs = (double)bm * (double)bn * (double)K * (double)Ci / (double)s;
                double ns = ceil(ctas * s / slots) * 2.0 * macs / (k_rt_c1d_eff[t] * per_slot) * 1e9;
                if (s > 1) ns += (double)(s + 2) * (double)T * (double)N * 4.0 / 1.3e12 * 1e9 + 4000.0;
                if (best < 0 || ns < best_ns) {
                    best = t;
                    best_ns = ns;
                    *nsplit = s;
                }
            }
        }
    return best;
}

/* C1D_CONV x w bias res gamma sa sib oa oib y y2 ws T L Ci N K dil pad oc epi mode
 *   y[t, n] = epi(sum_{k, c} act(x[t + k dil - pad, c]) w[n, k Ci + c]) for t < T, n < N; x rows outside [0, L) are
 *   zero. act = SnakeBeta(sa, sib) per input channel when sa != 0. Epilogue: v = acc + bias[n]; GELU when epi = 1;
 *   v = res + gamma[n] v when res != 0 (res may be y itself); with oa: SnakeBeta(oa, oib)[n % oc] of v goes to y2
 *   (y keeps v) or, when y2 = 0, replaces v. mode 3 = 3xTF32 (FP32 accuracy), mode 1 = one TF32 product. ws (optional
 *   f32 scratch, not aliasing anything) enables split-K for under-filled grids; results depend only on the shape. */
static int rt_c1d_conv(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    int d[10];
    if (!rt_tts_ints(a + 12, 10, d)) return RT_C1D_BAD("C1D_CONV: integer parse error");
    const int T = d[0], L = d[1], Ci = d[2], N = d[3], K = d[4], dil = d[5], pad = d[6], oc = d[7], epi = d[8], mode = d[9];
    if (T < 1 || T > (1 << 26) || L < 1 || L > (1 << 26) || Ci < 16 || Ci > 16384 || Ci % 16 != 0 || N < 8 ||
        N > 65536 || N % 8 != 0 || K < 1 || K > 16 || dil < 1 || dil > 64 || pad < 0 || pad > (K - 1) * dil ||
        (epi != 0 && epi != 1) || (mode != 1 && mode != 3))
        return RT_C1D_BAD("C1D_CONV: need 1<=T,L<=2^26, 16<=Ci<=16384 (multiple of 16), 8<=N<=65536 (multiple of 8), "
                          "1<=K<=16, 1<=dil<=64, 0<=pad<=(K-1)*dil, epi 0|1, mode 1|3");
    int64_t nx, nw, ny;
    if (!rt_tts_mad(L, Ci, 0, &nx) || !rt_tts_mad((int64_t)N * K, Ci, 0, &nw) || !rt_tts_mad(T, N, 0, &ny))
        return RT_C1D_BAD("C1D_CONV: size overflow");
    RtTtsArg x, w, bias, res, gamma, sa, sib, oa, oib, y, y2, ws;
    if (!rt_tts_slot(st, a[0], DT_F32, false, nx, &x) || !rt_tts_slot(st, a[1], DT_F32, false, nw, &w) ||
        !rt_tts_slot(st, a[2], DT_F32, true, N, &bias) || !rt_tts_slot(st, a[3], DT_F32, true, ny, &res) ||
        !rt_tts_slot(st, a[4], DT_F32, true, N, &gamma) || !rt_tts_slot(st, a[5], DT_F32, true, Ci, &sa) ||
        !rt_tts_slot(st, a[6], DT_F32, true, Ci, &sib) || !rt_tts_slot(st, a[9], DT_F32, false, ny, &y) ||
        !rt_tts_slot(st, a[10], DT_F32, true, ny, &y2) || !rt_tts_slot(st, a[11], DT_F32, true, 1, &ws))
        return RT_C1D_BAD("C1D_CONV: slot dtype/size mismatch");
    if (!sa.s != !sib.s) return RT_C1D_BAD("C1D_CONV: sa and sib must be given together");
    if (!rt_tts_slot(st, a[7], DT_F32, true, oc > 0 ? oc : 1, &oa) || !rt_tts_slot(st, a[8], DT_F32, true, oc > 0 ? oc : 1, &oib) ||
        !oa.s != !oib.s)
        return RT_C1D_BAD("C1D_CONV: oa/oib slot mismatch (both or neither, >= oc elements)");
    if (oa.s && (oc < 2 || oc % 2 != 0 || N % oc != 0)) return RT_C1D_BAD("C1D_CONV: output snake needs an even oc dividing N");
    if (y2.s && !oa.s) return RT_C1D_BAD("C1D_CONV: y2 requires an output snake (oa, oib)");
    if (gamma.s && !res.s) return RT_C1D_BAD("C1D_CONV: gamma requires a residual");
    /* y may BE res (in-place residual: each element is read then written by one thread), nothing else may overlap. */
    const RtTtsArg *ins[] = {&x, &w, &bias, &gamma, &sa, &sib, &oa, &oib};
    for (int i = 0; i < 8; ++i)
        if (rt_tts_overlap(&y, ins[i]) || rt_tts_overlap(&y2, ins[i])) return RT_C1D_BAD("C1D_CONV: output aliases an input");
    if (rt_tts_overlap(&y2, &y) || rt_tts_overlap(&y2, &res)) return RT_C1D_BAD("C1D_CONV: y2 aliases y or res");
    const RtTtsArg *all[] = {&x, &w, &bias, &res, &gamma, &sa, &sib, &oa, &oib, &y, &y2};
    for (int i = 0; i < 11; ++i)
        if (rt_tts_overlap(&ws, all[i])) return RT_C1D_BAD("C1D_CONV: ws aliases an operand");
    if (res.s && rt_tts_overlap(&y, &res) && res.p != y.p) return RT_C1D_BAD("C1D_CONV: res partially overlaps y");
    int nsplit = 1;
    const int t = rt_c1d_pick(st, T, N, Ci, K, dil, ny, ws.s ? (int64_t)ws.s->numel : 0, &nsplit);
    if (t < 0) return RT_C1D_BAD("C1D_CONV: (K-1)*dil too large for shared memory");
    const unsigned rb = nsplit > 1 ? rt_tts_blocks((uint64_t)ny / 2u, 256u) : 1u;
    if (nsplit > 1 && rb == 0) return RT_C1D_BAD("C1D_CONV: split-K grid too large");
    const unsigned gx = (unsigned)((T + k_rt_c1d_tile[t][0] - 1) / k_rt_c1d_tile[t][0]);
    const unsigned gy = (unsigned)((N + k_rt_c1d_tile[t][1] - 1) / k_rt_c1d_tile[t][1]);
    /* 3xTF32 multi-tap convs with Ci % 32 == 0 use 32-channel stages when two CTAs still fit per SM. */
    const bool k32 = mode == 3 && K > 1 && Ci % 32 == 0 && nsplit <= Ci / 32 && t < 3 &&
                     rt_c1d_smem_bk(t, K, dil, 32) <= 80 * 1024 &&
                     rt_c1d_smem_bk(t, K, dil, 32) <= st->cu.c1d_max_smem;
    const unsigned smem = (unsigned)rt_c1d_smem_bk(t, K, dil, k32 ? 32 : 16);
    int Tv = T, Lv = L, Civ = Ci, Nv = N, Kv = K, dilv = dil, padv = pad, ocv = oa.s ? oc : N, epiv = epi;
    CUdeviceptr zero = 0;   /* fused-residual operands (unused by plain convs) */
    void *params[] = {&x.p, &w.p, &bias.p, &res.p, &gamma.p, &sa.p, &sib.p, &oa.p, &oib.p, &y.p, &y2.p,
                      &Tv, &Lv, &Civ, &Nv, &Kv, &dilv, &padv, &ocv, &epiv, &ws.p, &nsplit, &zero, &zero, &zero, &zero};
    /* Captured slots are recorded in two batches (the recorder takes at most 11 handles per call; zeros are skipped). */
    uint64_t hs[12] = {x.h, w.h, bias.h, res.h, gamma.h, sa.h, sib.h, oa.h, oib.h, y.h, y2.h, ws.h};
    if (!rt_cuda_flash_capture_slots(st, hs, 6, errcode, errbuf, errsz) ||
        !rt_cuda_flash_capture_slots(st, hs + 6, 6, errcode, errbuf, errsz))
        return -1;
    const int fn = k32 ? RT_C1D_FN_K32 + t : t + (mode == 1 ? RT_C1D_NTILES : 0);
    CUresult r = st->cu.cuLaunchKernel(st->cu.c1d_fn[fn], gx, gy, (unsigned)nsplit, 256u, 1u, 1u, smem, st->cu.stream,
                                       params, NULL);
    if (r != CUDA_SUCCESS)
        return rt_tts_err(errcode, "ERR_CUDA", errbuf, errsz, "c1d kernel %s launch failed: %d", k_rt_c1d_names[fn], (int)r);
    st->cuda_launches++;
    if (nsplit > 1) {
        void *rp[] = {&ws.p, &nsplit, &bias.p, &res.p, &gamma.p, &oa.p, &oib.p, &y.p, &y2.p, &Tv, &Nv, &ocv, &epiv};
        r = st->cu.cuLaunchKernel(st->cu.c1d_fn[RT_C1D_FN_SPLITK], rb, 1u, 1u, 256u, 1u, 1u, 0u, st->cu.stream, rp, NULL);
        if (r != CUDA_SUCCESS)
            return rt_tts_err(errcode, "ERR_CUDA", errbuf, errsz, "c1d_splitk_epi launch failed: %d", (int)r);
        st->cuda_launches++;
    }
    return 1;
}

/* C1D_FINAL x pcm T C w b: pcm[t] = clamp(b + sum_{k < 7, c} w[c, k] x[t + k - 6, c], -1, 1) over a pre-activated input
 * (rows before 0 are zero); w is the raw [1][C][7] conv weight. */
static int rt_c1d_final(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    int T = 0, C = 0;
    if (!rt_parse_int(a[2], &T) || !rt_parse_int(a[3], &C)) return RT_C1D_BAD("C1D_FINAL: integer parse error");
    if (T < 1 || T > (1 << 26) || C < 1 || C > 4096) return RT_C1D_BAD("C1D_FINAL: need 1<=T<=2^26, 1<=C<=4096");
    int64_t nx;
    if (!rt_tts_mad(T, C, 0, &nx)) return RT_C1D_BAD("C1D_FINAL: size overflow");
    RtTtsArg x, pcm, w, b;
    if (!rt_tts_slot(st, a[0], DT_F32, false, nx, &x) || !rt_tts_slot(st, a[1], DT_F32, false, T, &pcm) ||
        !rt_tts_slot(st, a[4], DT_F32, false, (int64_t)C * 7, &w) || !rt_tts_slot(st, a[5], DT_F32, false, 1, &b) ||
        rt_tts_overlap(&pcm, &x) || rt_tts_overlap(&pcm, &w) || rt_tts_overlap(&pcm, &b))
        return RT_C1D_BAD("C1D_FINAL: slot dtype/size/aliasing mismatch");
    const unsigned gx = rt_tts_blocks((uint64_t)T, 8u);
    if (gx == 0) return RT_C1D_BAD("C1D_FINAL: grid too large");
    uint64_t hs[4] = {x.h, pcm.h, w.h, b.h};
    if (!rt_cuda_flash_capture_slots(st, hs, 4, errcode, errbuf, errsz)) return -1;
    int Tv = T, Cv = C;
    void *params[] = {&x.p, &pcm.p, &Tv, &Cv, &w.p, &b.p};
    CUresult r = st->cu.cuLaunchKernel(st->cu.c1d_fn[RT_C1D_FN_FINAL], gx, 1u, 1u, 256u, 1u, 1u, 0u, st->cu.stream, params, NULL);
    if (r != CUDA_SUCCESS) return rt_tts_err(errcode, "ERR_CUDA", errbuf, errsz, "c1d_final_conv launch failed: %d", (int)r);
    st->cuda_launches++;
    return 1;
}

/* C1D_WATTN qkv out T H window scale: sliding-window causal attention over rows [q | k | v] (H heads of 64 fp32 each);
 * out[t, h] = softmax_{j in (t - window, t]}(scale q_t . k_j) v_j (exact two-pass softmax, fixed reduction order). */
static int rt_c1d_wattn(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    int T = 0, H = 0, win = 0;
    float scale = 0.0f;
    if (!rt_parse_int(a[2], &T) || !rt_parse_int(a[3], &H) || !rt_parse_int(a[4], &win) || !rt_tts_f32(a[5], &scale))
        return RT_C1D_BAD("C1D_WATTN: integer/float parse error");
    if (T < 1 || T > (1 << 24) || H < 1 || H > 256 || win < 1 || win > 96 || !isfinite(scale) || !(scale > 0.0f))
        return RT_C1D_BAD("C1D_WATTN: need 1<=T<=2^24, 1<=H<=256, 1<=window<=96, finite scale>0");
    int64_t nq, no;
    if (!rt_tts_mad((int64_t)T * 3, (int64_t)H * 64, 0, &nq) || !rt_tts_mad(T, (int64_t)H * 64, 0, &no))
        return RT_C1D_BAD("C1D_WATTN: size overflow");
    RtTtsArg qkv, out;
    if (!rt_tts_slot(st, a[0], DT_F32, false, nq, &qkv) || !rt_tts_slot(st, a[1], DT_F32, false, no, &out) ||
        rt_tts_overlap(&qkv, &out))
        return RT_C1D_BAD("C1D_WATTN: slot dtype/size/aliasing mismatch");
    const unsigned gx = rt_tts_blocks((uint64_t)T * (uint64_t)H, 4u);
    if (gx == 0) return RT_C1D_BAD("C1D_WATTN: grid too large");
    uint64_t hs[2] = {qkv.h, out.h};
    if (!rt_cuda_flash_capture_slots(st, hs, 2, errcode, errbuf, errsz)) return -1;
    int Tv = T, Hv = H, wv = win;
    void *params[] = {&qkv.p, &out.p, &Tv, &Hv, &wv, &scale};
    CUresult r = st->cu.cuLaunchKernel(st->cu.c1d_fn[RT_C1D_FN_WATTN], gx, 1u, 1u, 128u, 1u, 1u, 0u, st->cu.stream, params, NULL);
    if (r != CUDA_SUCCESS) return rt_tts_err(errcode, "ERR_CUDA", errbuf, errsz, "c1d_window_attn launch failed: %d", (int)r);
    st->cuda_launches++;
    return 1;
}

/* C1D_RES s w1 b1 qa qib w2 b2 x na nib y2 T C K dil pad: fused residual unit over C = 96 channels (one CTA owns whole
 * rows): q = snake_{qa,qib}(conv_{K,dil,pad}(s; w1) + b1), x += q . w2^T + b2 (w2 [C][C]) in place, y2 =
 * snake_{na,nib}(x) when na is given. 3xTF32 (FP32 accuracy). */
static int rt_c1d_res(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    int d[5];
    if (!rt_tts_ints(a + 11, 5, d)) return RT_C1D_BAD("C1D_RES: integer parse error");
    const int T = d[0], C = d[1], K = d[2], dil = d[3], pad = d[4];
    if (T < 1 || T > (1 << 26) || C != 96 || K < 1 || K > 16 || dil < 1 || dil > 64 || pad < 0 || pad > (K - 1) * dil)
        return RT_C1D_BAD("C1D_RES: need 1<=T<=2^26, C=96, 1<=K<=16, 1<=dil<=64, 0<=pad<=(K-1)*dil");
    int64_t nx, nw1;
    if (!rt_tts_mad(T, C, 0, &nx) || !rt_tts_mad((int64_t)C * K, C, 0, &nw1)) return RT_C1D_BAD("C1D_RES: size overflow");
    RtTtsArg s_, w1, b1, qa, qib, w2, b2, x, na, nib, y2;
    if (!rt_tts_slot(st, a[0], DT_F32, false, nx, &s_) || !rt_tts_slot(st, a[1], DT_F32, false, nw1, &w1) ||
        !rt_tts_slot(st, a[2], DT_F32, false, C, &b1) || !rt_tts_slot(st, a[3], DT_F32, false, C, &qa) ||
        !rt_tts_slot(st, a[4], DT_F32, false, C, &qib) || !rt_tts_slot(st, a[5], DT_F32, false, (int64_t)C * C, &w2) ||
        !rt_tts_slot(st, a[6], DT_F32, false, C, &b2) || !rt_tts_slot(st, a[7], DT_F32, false, nx, &x) ||
        !rt_tts_slot(st, a[8], DT_F32, true, C, &na) || !rt_tts_slot(st, a[9], DT_F32, true, C, &nib) ||
        !rt_tts_slot(st, a[10], DT_F32, true, nx, &y2) || !na.s != !nib.s || (y2.s && !na.s))
        return RT_C1D_BAD("C1D_RES: slot dtype/size mismatch (na/nib together; y2 needs na)");
    const RtTtsArg *ins[] = {&s_, &w1, &b1, &qa, &qib, &w2, &b2, &na, &nib};
    for (int i = 0; i < 9; ++i)
        if (rt_tts_overlap(&x, ins[i]) || rt_tts_overlap(&y2, ins[i])) return RT_C1D_BAD("C1D_RES: output aliases an input");
    if (rt_tts_overlap(&y2, &x)) return RT_C1D_BAD("C1D_RES: y2 aliases x");
    const int bk = 32;
    /* c1d_body uses NA = 3 A stages when K == 1 and NA = 2 otherwise. */
    const int64_t na_stages = (K == 1) ? 3 : 2;
    const int64_t ring = (na_stages * ((int64_t)64 + (int64_t)(K - 1) * dil) + 3 * 96) * 4 * bk;
    const int64_t fuse = 6 * 64 * 64 + 2 * 96 * 64;
    const int64_t smem64 = ring > fuse ? ring : fuse;
    if (smem64 > st->cu.c1d_max_smem) return RT_C1D_BAD("C1D_RES: (K-1)*dil too large for shared memory");
    uint64_t hs[11] = {s_.h, w1.h, b1.h, qa.h, qib.h, w2.h, b2.h, x.h, na.h, nib.h, y2.h};
    if (!rt_cuda_flash_capture_slots(st, hs, 11, errcode, errbuf, errsz)) return -1;
    CUdeviceptr zero = 0;
    int Tv = T, Lv = T, Cv = C, Nv = C, Kv = K, dv = dil, pv = pad, ocv = C, epiv = 0, ns = 1;
    void *params[] = {&s_.p, &w1.p, &b1.p, &x.p, &zero, &zero, &zero, &qa.p, &qib.p, &x.p, &y2.p, &Tv, &Lv, &Cv, &Nv, &Kv,
                      &dv, &pv, &ocv, &epiv, &zero, &ns, &w2.p, &b2.p, &na.p, &nib.p};
    CUresult r = st->cu.cuLaunchKernel(st->cu.c1d_fn[RT_C1D_FN_RES], (unsigned)((T + 63) / 64), 1u, 1u, 256u, 1u, 1u,
                                       (unsigned)smem64, st->cu.stream, params, NULL);
    if (r != CUDA_SUCCESS) return rt_tts_err(errcode, "ERR_CUDA", errbuf, errsz, "c1d_res launch failed: %d", (int)r);
    st->cuda_launches++;
    return 1;
}

static int rt_cuda_conv1d_try_dispatch(RtState *st, const char *verb, char **toks, int ntoks, char *payload, size_t psz,
                                       char *errcode, char *errbuf, size_t errsz) {
    (void)payload; (void)psz;
    if (strncmp(verb, "C1D_", 4) != 0) return 0;
    char **a = toks + 3;
    const int na = ntoks - 3;
    if (strcmp(verb, "C1D_PREPARE") == 0) {
        if (na != 0) return rt_tts_err(errcode, "ERR_PARSE", errbuf, errsz, "C1D_PREPARE takes no args");
        return rt_c1d_ensure_module(st, errcode, errbuf, errsz) ? 1 : -1;
    }
    if (strcmp(verb, "C1D_CONV") == 0) {
        if (na != 22) return rt_tts_err(errcode, "ERR_PARSE", errbuf, errsz, "C1D_CONV: wrong argument count %d", na);
        if (!rt_c1d_ensure_module(st, errcode, errbuf, errsz)) return -1;
        return rt_c1d_conv(st, a, errcode, errbuf, errsz);
    }
    if (strcmp(verb, "C1D_RES") == 0) {
        if (na != 16) return rt_tts_err(errcode, "ERR_PARSE", errbuf, errsz, "C1D_RES: wrong argument count %d", na);
        if (!rt_c1d_ensure_module(st, errcode, errbuf, errsz)) return -1;
        return rt_c1d_res(st, a, errcode, errbuf, errsz);
    }
    if (strcmp(verb, "C1D_WATTN") == 0) {
        if (na != 6) return rt_tts_err(errcode, "ERR_PARSE", errbuf, errsz, "C1D_WATTN: wrong argument count %d", na);
        if (!rt_c1d_ensure_module(st, errcode, errbuf, errsz)) return -1;
        return rt_c1d_wattn(st, a, errcode, errbuf, errsz);
    }
    if (strcmp(verb, "C1D_FINAL") == 0) {
        if (na != 6) return rt_tts_err(errcode, "ERR_PARSE", errbuf, errsz, "C1D_FINAL: wrong argument count %d", na);
        if (!rt_c1d_ensure_module(st, errcode, errbuf, errsz)) return -1;
        return rt_c1d_final(st, a, errcode, errbuf, errsz);
    }
    return 0;
}

#undef RT_C1D_BAD

#endif /* ALIEN_ML_RT_CUDA_CONV1D_DIRECT_H */
