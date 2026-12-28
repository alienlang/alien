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

#define RT_C1D_NTILES 4

/* Function table: [0, 4) 3xTF32 BK = 16, [4, 8) TF32 BK = 16, [8, 11) 3xTF32 BK = 32 (tiles 0..2), then split-K finish. */
#define RT_C1D_FN_K32 (2 * RT_C1D_NTILES)
#define RT_C1D_FN_SPLITK (RT_C1D_FN_K32 + 3)
#define RT_C1D_FN_FINAL (RT_C1D_FN_SPLITK + 1)
#define RT_C1D_FN_WATTN (RT_C1D_FN_FINAL + 1)
#define RT_C1D_FN_RES (RT_C1D_FN_WATTN + 1)
#define RT_C1D_NFN (RT_C1D_FN_RES + 1)
#define RT_C1D_MAX_SPLIT 16

#ifdef ALIEN_ML_HAVE_C8B_LEAVES
/* One launch of a call frame. A frame is a launch count followed by each launch and its
 * parameters, which are 8-byte words holding a device pointer or a 32-bit value in the low half. */
typedef struct { uint32_t fn, gx, gy, gz, bx, smem, n_params, err; } C8bC1dLaunchDesc;

_Static_assert(sizeof(C8bC1dLaunchDesc) == 32 &&
                   offsetof(C8bC1dLaunchDesc, n_params) == 24,
               "C1D call frame must match rt_c8b_conv1d_leaves.aln");
/* Tile, kernel and split-K ordinals hard-coded in rt_c8b_conv1d_leaves.aln. */
_Static_assert(RT_C1D_NTILES == 4 && RT_C1D_FN_K32 == 8 && RT_C1D_FN_SPLITK == 11 && RT_C1D_FN_FINAL == 12 &&
                   RT_C1D_FN_WATTN == 13 && RT_C1D_FN_RES == 14 && RT_C1D_NFN == 15 && RT_C1D_MAX_SPLIT == 16,
               "C1D tile/kernel ordinals must match rt_c8b_conv1d_leaves.aln");

extern int64_t c8b_c1d_classify_verb(const uint8_t *verb, int64_t vlen, int64_t na);
extern int64_t c8b_c1d_parse_force_tile(const uint8_t *env, int64_t elen);
extern int64_t c8b_c1d_plan_conv_dims(int64_t tv, int64_t lv, int64_t ci, int64_t nv, int64_t kv, int64_t dil,
                                      int64_t pad, int64_t oc, int64_t mode, int64_t sms, int64_t max_smem,
                                      int64_t force, const uint8_t *slots, int64_t slen, uint8_t *out, int64_t olen);
extern int64_t c8b_c1d_plan_res(int64_t tv, int64_t cv, int64_t kv, int64_t dil, int64_t pad, int64_t max_smem,
                                const uint8_t *slots, int64_t slen, uint8_t *out, int64_t olen);
extern int64_t c8b_c1d_frame_conv(const uint8_t *ints, int64_t ilen, const uint8_t *pl, int64_t plen,
                                  const uint8_t *slots, int64_t slen, uint8_t *out, int64_t olen);
extern int64_t c8b_c1d_frame_res(const uint8_t *ints, int64_t ilen, const uint8_t *pl, int64_t plen,
                                 const uint8_t *slots, int64_t slen, uint8_t *out, int64_t olen);
extern int64_t c8b_c1d_plan_final(int64_t tv, int64_t cv, const uint8_t *slots, int64_t slen, uint8_t *out, int64_t olen);
extern int64_t c8b_c1d_plan_wattn(int64_t tv, int64_t hv, int64_t win, int64_t scale_bits, const uint8_t *slots,
                                  int64_t slen, uint8_t *out, int64_t olen);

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

/* Runs one kernel verb from its call frame. The buffers come from the verb's own wrapper, sized
 * for that verb alone, and the executor is inlined there so a small verb never carries the conv
 * buffers. An unknown handle clears every descriptor, so the leaf planners still report bad dims
 * and size overflow first and then the slot mismatch. */
static inline __attribute__((always_inline)) int
rt_c1d_exec(RtState *st, int vid, char **a, int *d,
            RtTtsSlotDesc *ds, uint64_t *hs, void **params, uint64_t *fr, size_t frsz,
            char *errcode, char *errbuf, size_t errsz) {
    float scale = 0.0f;
    uint32_t sb = 0;
    const int nsl = vid == 2 ? 12 : vid == 3 ? 11 : vid == 4 ? 2 : 4;
    const int ni = vid == 2 ? 10 : vid == 3 ? 5 : vid == 4 ? 3 : 2;
    const int int0 = vid == 2 ? 12 : vid == 3 ? 11 : 2;
    const int cap0 = vid == 2 ? 6 : nsl;
    if (!rt_tts_ints(a + int0, ni, d) ||
        ((vid == 4) && !rt_tts_f32(a[int0 + ni], &scale)))
        return vid == 2 ? RT_C1D_BAD("C1D_CONV: integer parse error")
             : vid == 3 ? RT_C1D_BAD("C1D_RES: integer parse error")
             : vid == 4 ? RT_C1D_BAD("C1D_WATTN: integer/float parse error")
                        : RT_C1D_BAD("C1D_FINAL: integer parse error");
    if (vid == 4) memcpy(&sb, &scale, 4);
    for (int i = 0; i < nsl; ++i) {
        RtTtsArg o;
        if (!rt_tts_raw_slot(st, a[vid == 5 && i >= 2 ? i + 2 : i], &o, &ds[i])) {
            memset(ds, 0, (size_t)nsl * sizeof(*ds));
            break;
        }
        ds[i].slot_id = (int64_t)o.h; /* the planners don't read it, and capture needs the handle */
    }
    /* Each wrapper inlines this with its own vid and its own buffers. */
    uint64_t *pl = vid < 4 ? fr + 16 : fr; /* plan scratch inside the frame */
    const int64_t slen = (int64_t)((size_t)nsl * sizeof(*ds));
    int64_t rc = vid == 2 ? (d[8] != 0 && d[8] != 1 ? -1
                                : c8b_c1d_plan_conv_dims(d[0], d[1], d[2], d[3], d[4], d[5], d[6], d[7], d[9],
                                                         st->cu.c1d_sms, st->cu.c1d_max_smem,
                                                         st->cu.c1d_force_tile, (const uint8_t *)ds, slen,
                                                         (uint8_t *)pl, 64))
                 : vid == 3 ? c8b_c1d_plan_res(d[0], d[1], d[2], d[3], d[4], st->cu.c1d_max_smem,
                                               (const uint8_t *)ds, slen, (uint8_t *)pl, 16)
                 : vid == 5 ? c8b_c1d_plan_final(d[0], d[1], (const uint8_t *)ds, slen, (uint8_t *)fr, 8)
                            : c8b_c1d_plan_wattn(d[0], d[1], d[2], (int64_t)sb, (const uint8_t *)ds, slen,
                                                 (uint8_t *)fr, 8);
    if (rc != 0) return vid == 2 ? RT_C1D_BAD("C1D_CONV: %s", k_rt_c1d_conv_err[-rc - 1])
             : vid == 3 ? RT_C1D_BAD("C1D_RES: %s", k_rt_c1d_res_err[-rc - 1])
             : vid == 4 ? RT_C1D_BAD("C1D_WATTN: %s", k_rt_c1d_wattn_err[-rc - 1])
                        : RT_C1D_BAD("C1D_FINAL: %s", k_rt_c1d_final_err[-rc - 1]);
    (void)(vid == 2 ? c8b_c1d_frame_conv((const uint8_t *)d, 40, (const uint8_t *)pl, 64, (const uint8_t *)ds,
                                         slen, (uint8_t *)fr, (int64_t)frsz)
           : vid == 3 ? c8b_c1d_frame_res((const uint8_t *)d, 20, (const uint8_t *)pl, 16, (const uint8_t *)ds,
                                          slen, (uint8_t *)fr, (int64_t)frsz)
                      : 0);
    if (vid >= 4) for (int i = 0; i < nsl; ++i) fr[1 + i] = ds[i].dev_ptr;
    for (int i = 0; i < nsl; ++i) hs[i] = (uint64_t)ds[i].slot_id;
    /* Captured slots are recorded in the parent's batches; the recorder takes at most 11 handles. */
    if (!rt_cuda_flash_capture_slots(st, hs, cap0, errcode, errbuf, errsz) ||
        (cap0 < nsl &&
         !rt_cuda_flash_capture_slots(st, hs + cap0, nsl - cap0, errcode, errbuf, errsz)))
        return -1;
    if (vid >= 4) {
        /* These two are too small for a leaf frame to pay for itself, so C launches them directly. */
        void *fp[] = {&fr[1], &fr[2], &d[0], &d[1], &fr[3], &fr[4]};
        void *wp[] = {&fr[1], &fr[2], &d[0], &d[1], &d[2], &sb};
        CUresult r = st->cu.cuLaunchKernel(st->cu.c1d_fn[vid == 4 ? RT_C1D_FN_WATTN : RT_C1D_FN_FINAL],
                                           (unsigned)fr[0], 1u, 1u, vid == 4 ? 128u : 256u, 1u, 1u, 0u,
                                           st->cu.stream, vid == 4 ? wp : fp, NULL);
        if (r != CUDA_SUCCESS)
            return vid == 4 ? rt_tts_err(errcode, "ERR_CUDA", errbuf, errsz, "c1d_window_attn launch failed: %d", (int)r)
                            : rt_tts_err(errcode, "ERR_CUDA", errbuf, errsz, "c1d_final_conv launch failed: %d", (int)r);
        st->cuda_launches++;
        return 1;
    }
    C8bC1dLaunchDesc ld; memcpy(&ld, fr + 1, sizeof(ld)); const C8bC1dLaunchDesc *l = &ld;
    for (int j = 0; j < 26; ++j) params[j] = &fr[5 + j];
    CUresult r = st->cu.cuLaunchKernel(st->cu.c1d_fn[l->fn], l->gx, l->gy, l->gz, 256u, 1u, 1u,
                                       l->smem, st->cu.stream, params, NULL);
    if (r != CUDA_SUCCESS)
        return vid == 3 ? rt_tts_err(errcode, "ERR_CUDA", errbuf, errsz, "c1d_res launch failed: %d", (int)r)
                        : rt_tts_err(errcode, "ERR_CUDA", errbuf, errsz, "c1d kernel %s launch failed: %d",
                                     k_rt_c1d_names[l->fn], (int)r);
    st->cuda_launches++;
    if (vid == 2 && fr[0] > 1) {
        C8bC1dLaunchDesc ed; memcpy(&ed, fr + 31, sizeof(ed)); const C8bC1dLaunchDesc *e = &ed;
        for (int j = 0; j < 13; ++j) params[j] = &fr[35 + j];
        r = st->cu.cuLaunchKernel(st->cu.c1d_fn[e->fn], e->gx, 1u, 1u, 256u, 1u, 1u, 0u,
                                  st->cu.stream, params, NULL);
        if (r != CUDA_SUCCESS)
            return rt_tts_err(errcode, "ERR_CUDA", errbuf, errsz, "c1d_splitk_epi launch failed: %d", (int)r);
        st->cuda_launches++;
    }
    return 1;
}

/* C1D_CONV x w bias res gamma sa sib oa oib y y2 ws T L Ci N K dil pad oc epi mode
 *   y[t, n] = epi(sum_{k, c} act(x[t + k dil - pad, c]) w[n, k Ci + c]) for t < T, n < N; x rows outside [0, L) are
 *   zero. act = SnakeBeta(sa, sib) per input channel when sa != 0. Epilogue: v = acc + bias[n]; GELU when epi = 1;
 *   v = res + gamma[n] v when res != 0 (res may be y itself); with oa: SnakeBeta(oa, oib)[n % oc] of v goes to y2
 *   (y keeps v) or, when y2 = 0, replaces v. mode 3 = 3xTF32 (FP32 accuracy), mode 1 = one TF32 product. ws (optional
 *   f32 scratch, not aliasing anything) enables split-K for under-filled grids; results depend only on the shape. */
RT_NOINLINE static int rt_c1d_conv(RtState *st, char **a,
                   char *errcode, char *errbuf, size_t errsz) {
    int d[10];
    uint64_t fr[48];
    union { RtTtsSlotDesc ds[12]; uint64_t hs[12]; void *params[26]; } u;
    return rt_c1d_exec(st, 2, a, d, u.ds, u.hs, u.params, fr, sizeof(fr), errcode, errbuf, errsz);
}

/* C1D_FINAL x pcm T C w b: pcm[t] = clamp(b + sum_{k < 7, c} w[c, k] x[t + k - 6, c], -1, 1) over a pre-activated input
 * (rows before 0 are zero); w is the raw [1][C][7] conv weight. */
static int rt_c1d_final(RtState *st, char **a,
                   char *errcode, char *errbuf, size_t errsz) {
    int d[2];
    uint64_t fr[5];
    union { RtTtsSlotDesc ds[4]; uint64_t hs[4]; void *params[6]; } u;
    return rt_c1d_exec(st, 5, a, d, u.ds, u.hs, u.params, fr, sizeof(fr), errcode, errbuf, errsz);
}

/* C1D_WATTN qkv out T H window scale: sliding-window causal attention over rows [q | k | v] (H heads of 64 fp32 each);
 * out[t, h] = softmax_{j in (t - window, t]}(scale q_t . k_j) v_j (exact two-pass softmax, fixed reduction order). */
static int rt_c1d_wattn(RtState *st, char **a,
                   char *errcode, char *errbuf, size_t errsz) {
    int d[3];
    uint64_t fr[5];
    union { RtTtsSlotDesc ds[2]; uint64_t hs[2]; void *params[6]; } u;
    return rt_c1d_exec(st, 4, a, d, u.ds, u.hs, u.params, fr, sizeof(fr), errcode, errbuf, errsz);
}

/* C1D_RES s w1 b1 qa qib w2 b2 x na nib y2 T C K dil pad: fused residual unit over C = 96 channels (one CTA owns whole
 * rows): q = snake_{qa,qib}(conv_{K,dil,pad}(s; w1) + b1), x += q . w2^T + b2 (w2 [C][C]) in place, y2 =
 * snake_{na,nib}(x) when na is given. 3xTF32 (FP32 accuracy). */
static int rt_c1d_res(RtState *st, char **a,
                   char *errcode, char *errbuf, size_t errsz) {
    int d[5];
    uint64_t fr[31];
    union { RtTtsSlotDesc ds[11]; uint64_t hs[11]; void *params[26]; } u;
    return rt_c1d_exec(st, 3, a, d, u.ds, u.hs, u.params, fr, sizeof(fr), errcode, errbuf, errsz);
}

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
