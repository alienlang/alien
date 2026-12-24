#ifndef ALIEN_ML_RT_CUDA_TTS_H
#define ALIEN_ML_RT_CUDA_TTS_H

/* -------------------------------------------------------------------------
 * Qwen3-TTS-12Hz-1.7B-CustomVoice CUDA thin shell (Wave 5 Stream 17 + Wave C8B)
 *
 * Pure-CPU validation, overflow-safe sizing, PCM16 RIFF/WAVE encoding,
 * O(N log N) TTS_MEGA role/aliasing verification, and
 * kernel/grid planning live in freestanding Typed Alien-S
 * (ext/ml/kernels/rt_tts_leaves.aln).
 * Pure-CPU RoPE f32/BF16 tables, 24k->16k windowed-sinc resample taps,
 * TTS_MEGA registry/table/spec preparation, and all 35 TTS_* verb schemas +
 * parameter binding tables live in ext/ml/kernels/rt_c8b_tts_leaves.aln.
 * Pure-Alien PTX overlay (rt_cuda_tts_ptx.h) is emitted by emit_ml_ptx.aln.
 * ------------------------------------------------------------------------- */

#include <math.h>
#include <stdarg.h>
#include <stddef.h>
#include "rt_common.h"
#include "rt_path_guard.h"

#if defined(ALIEN_ML_HAVE_GENERATED_PTX) && !defined(ALIEN_ML_HAVE_C8B_LEAVES)
#error "ext/ml/rt_cuda_tts.h requires -DALIEN_ML_HAVE_C8B_LEAVES and rt_c8b_tts_leaves.o on PTX builds"
#endif

#ifdef ALIEN_ML_HAVE_GENERATED_PTX
#include "rt_cuda_tts_ptx.h"
#endif

enum {
    RT_TTS_FN_GEMV = 0, RT_TTS_FN_ATTN, RT_TTS_FN_SAMPLE, RT_TTS_FN_FRAME_EMBED, RT_TTS_FN_ADVANCE,
    RT_TTS_FN_GATHER, RT_TTS_FN_SILU, RT_TTS_FN_ADD_ROWS, RT_TTS_FN_ADD_RMSNORM, RT_TTS_FN_SWIGLU,
    RT_TTS_FN_RVQ, RT_TTS_FN_IM2COL, RT_TTS_FN_RMSNORM_F32, RT_TTS_FN_ROPE_F32, RT_TTS_FN_CODEC_ATTN,
    RT_TTS_FN_SWIGLU_F32, RT_TTS_FN_SCALE_ADD, RT_TTS_FN_GELU, RT_TTS_FN_DWCONV_LN, RT_TTS_FN_FINAL_CONV,
    RT_TTS_FN_RESAMPLE, RT_TTS_FN_CONV_WPREP, RT_TTS_FN_TCONV_WPREP, RT_TTS_FN_CB_NORM, RT_TTS_FN_SNAKE_PREP,
    RT_TTS_FN_COPY_COLS, RT_TTS_FN_BF16_TO_F32, RT_TTS_FN_GEMV_M1, RT_TTS_FN_GEMV1, RT_TTS_FN_MEGA,
    RT_TTS_FN_COUNT
};

static const char *const k_rt_tts_names[RT_TTS_FN_COUNT] = {
    "tts_gemv_bf16", "tts_attn_bf16", "tts_sample", "tts_frame_embed", "tts_advance", "tts_gather_bf16",
    "tts_silu_bf16", "tts_add_rows_bf16", "tts_add_rmsnorm_bf16", "tts_swiglu_bf16", "tts_rvq_dequant",
    "tts_im2col_f32", "tts_rmsnorm_f32", "tts_rope_f32", "tts_codec_attn_f32", "tts_swiglu_f32",
    "tts_scale_add_f32", "tts_gelu_f32", "tts_dwconv_ln_f32", "tts_final_conv_f32", "tts_resample_24k_16k",
    "tts_conv_wprep", "tts_tconv_wprep", "tts_cb_norm", "tts_snake_prep", "tts_copy_cols_f32", "tts_bf16_to_f32",
    "tts_gemv_bf16_m1", "tts_gemv1_bf16", "tts_frame_mega"
};

#define RT_TTS_MEGA_MAX 640
#define RT_TTS_MEGA_REGS 8

typedef struct { uint64_t tab; int n; uint64_t h[RT_TTS_MEGA_MAX]; CUdeviceptr p[RT_TTS_MEGA_MAX]; } RtTtsMegaReg;
typedef struct { CUcontext owner_ctx; CUmodule mod; CUfunction fn[RT_TTS_FN_COUNT]; RtTtsMegaReg mega[RT_TTS_MEGA_REGS]; } RtTtsState;
typedef struct { RtSlot *s; uint64_t h; CUdeviceptr p; } RtTtsArg;

/* Pinned flat layouts matching struct-layout TtsSlot / TtsArgs / TtsPlan / TtsMegaSpec in rt_tts_leaves.aln. */
typedef struct { int64_t dev_ptr, numel, nbytes, dtype, present, slot_id; } RtTtsSlotDesc;
typedef struct { int64_t op, d[17]; } RtTtsArgsDesc;
typedef struct { int64_t fn_idx, gx, gy, bx, off0_bytes, off1_bytes, n_elems, aux0, aux1, aux2, err_code; } RtTtsPlanDesc;
typedef struct {
    int64_t td, tf, tnh, tl, tv, cd, cf, cnh, cl, cv;
    int64_t max_ctx, max_frames, top_k, eos, sup_lo, sup_hi, min_new, seed, flags, reg_n;
} RtTtsMegaSpecDesc;

_Static_assert(sizeof(RtTtsSlotDesc) == 48 && offsetof(RtTtsSlotDesc, slot_id) == 40, "RtTtsSlotDesc must match TtsSlot");
_Static_assert(sizeof(RtTtsArgsDesc) == 144 && offsetof(RtTtsArgsDesc, d) == 8, "RtTtsArgsDesc must match TtsArgs");
_Static_assert(sizeof(RtTtsPlanDesc) == 88 && offsetof(RtTtsPlanDesc, off0_bytes) == 32 &&
               offsetof(RtTtsPlanDesc, err_code) == 80, "RtTtsPlanDesc must match TtsPlan");
_Static_assert(sizeof(RtTtsMegaSpecDesc) == 160 && offsetof(RtTtsMegaSpecDesc, max_ctx) == 80 &&
               offsetof(RtTtsMegaSpecDesc, reg_n) == 152, "RtTtsMegaSpecDesc must match TtsMegaSpec");

#ifndef ALIEN_ML_HAVE_W2F_LEAVES
#error "rt_cuda_tts.h requires -DALIEN_ML_HAVE_W2F_LEAVES and rt_tts_leaves.o"
#endif
extern int64_t tts_as_wav_encode(const uint8_t *pcm, int64_t pcm_len, uint8_t *out, int64_t out_len, int64_t n, int64_t sr);
extern int64_t tts_as_mega_validate(const uint8_t *sp, int64_t sp_len, const uint8_t *slots, int64_t slots_len,
                                    uint8_t *scratch, int64_t scratch_len);
extern int64_t tts_as_plan_op(const uint8_t *args, int64_t args_len, const uint8_t *slots, int64_t slots_len,
                              uint8_t *plan, int64_t plan_len);

#ifdef ALIEN_ML_HAVE_C8B_LEAVES
/* Pinned 64-byte verb descriptor matching C8bTtsVerbSpec in rt_c8b_tts_leaves.aln. */
typedef struct {
    uint8_t verb_id, plan_op, n_slots, n_ints, i64_tok, u64_tok, f0_tok, f1_tok;
    uint8_t f_flags, ar_mode, n_params, pad0;
    uint8_t slot_tok[11], int_tok[12], p_code[21], pad1[8];
} C8bTtsVerbSpecDesc;

/* Registry capacities hard-coded in c8b_tts_mega_{table_plan,prep,reg_find}. */
_Static_assert(RT_TTS_MEGA_MAX == 640 && RT_TTS_MEGA_REGS == 8 && RT_TTS_FN_MEGA == 29 && RT_TTS_FN_COUNT == 30,
               "TTS_MEGA capacities must match rt_c8b_tts_leaves.aln");
_Static_assert(sizeof(C8bTtsVerbSpecDesc) == 64 && offsetof(C8bTtsVerbSpecDesc, slot_tok) == 12 &&
               offsetof(C8bTtsVerbSpecDesc, int_tok) == 23 && offsetof(C8bTtsVerbSpecDesc, p_code) == 35,
               "C8bTtsVerbSpecDesc must match C8bTtsVerbSpec");

extern int64_t c8b_tts_fill_rope_table(int64_t maxp, int64_t half, int64_t theta_bits, int64_t bf,
                                       uint8_t *out_c, int64_t clen, uint8_t *out_s, int64_t slen);
extern int64_t c8b_tts_fill_resample_taps(uint8_t *out, int64_t olen);
extern int64_t c8b_tts_mega_reg_find(const uint8_t *tabs, int64_t tlen, int64_t live_mask, int64_t tab, int64_t create);
extern int64_t c8b_tts_mega_table_plan(int64_t na, int64_t off, int64_t tab_numel);
extern int64_t c8b_tts_mega_prep(const uint8_t *dims, int64_t dlen, const uint8_t *f32s, int64_t flen,
                                 int64_t reg_n, uint8_t *out_sp, int64_t splen);
extern int64_t c8b_tts_verb_spec_by_id(int64_t vid, uint8_t *out, int64_t olen);
extern int64_t c8b_tts_pack_args(const uint8_t *sp, int64_t splen, const uint8_t *iv, int64_t ivlen,
                                 int64_t i64v, int64_t u64v, int64_t f0_bits, int64_t f1_bits,
                                 int64_t ds2_pres, uint8_t *ar, int64_t arlen);
extern int64_t c8b_tts_classify_verb(const uint8_t *verb, int64_t vlen, int64_t na, uint8_t *out_spec, int64_t splen);
#endif /* ALIEN_ML_HAVE_C8B_LEAVES */

static RtTtsState *rt_tts_state(RtState *st, bool create) {
    RtTtsState *ts = st ? (RtTtsState *)st->tts_state : NULL;
    if (ts || !create || !st) return ts;
    ts = (RtTtsState *)calloc(1, sizeof(*ts));
    if (ts) st->tts_state = ts;
    return ts;
}

static int rt_tts_err(char *errcode, const char *code, char *errbuf, size_t errsz, const char *fmt, ...) {
    if (errcode) snprintf(errcode, 64, "%s", code);
    if (errbuf && errsz > 0) { va_list ap; va_start(ap, fmt); vsnprintf(errbuf, errsz, fmt, ap); va_end(ap); }
    return -1;
}

#define RT_TTS_BAD(...) rt_tts_err(errcode, "ERR_INVALID_ARG", errbuf, errsz, __VA_ARGS__)

static inline bool rt_tts_ensure_module(RtState *st, char *errcode, char *errbuf, size_t errsz) {
    if (!st->is_cuda || !st->cu.loaded || st->cu.is_mock) {
        rt_tts_err(errcode, "ERR_NO_CUDA", errbuf, errsz, "TTS kernels require a physical CUDA backend"); return false;
    }
    RtTtsState *ts = rt_tts_state(st, false);
    if (ts && ts->mod && ts->owner_ctx == st->cu.ctx) return true;
    if (st->cu.is_capturing) { rt_tts_err(errcode, "ERR_CAPTURE", errbuf, errsz, "call TTS_PREPARE before capture"); return false; }
    ts = rt_tts_state(st, true);
    if (!ts) { rt_tts_err(errcode, "ERR_OOM", errbuf, errsz, "TTS state alloc failed"); return false; }
    if (ts->mod && st->cu.cuModuleUnload && !st->poisoned) (void)st->cu.cuModuleUnload(ts->mod);
    ts->mod = NULL; ts->owner_ctx = NULL; memset(ts->fn, 0, sizeof(ts->fn));
#ifndef ALIEN_ML_HAVE_GENERATED_PTX
    rt_tts_err(errcode, "ERR_NO_CUDA", errbuf, errsz, "TTS built without generated PTX overlay"); return false;
#else
    CUresult r = st->cu.cuModuleLoadDataEx(&ts->mod, RT_TTS_PTX, 0, NULL, NULL);
    if (r != CUDA_SUCCESS || !ts->mod) { rt_tts_err(errcode, "ERR_CUDA", errbuf, errsz, "cuModuleLoadDataEx(tts): %d", (int)r); return false; }
    for (int i = 0; i < RT_TTS_FN_COUNT; ++i) {
        r = st->cu.cuModuleGetFunction(&ts->fn[i], ts->mod, k_rt_tts_names[i]);
        if (r != CUDA_SUCCESS || !ts->fn[i]) {
            st->cu.cuModuleUnload(ts->mod); ts->mod = NULL; memset(ts->fn, 0, sizeof(ts->fn));
            rt_tts_err(errcode, "ERR_CUDA", errbuf, errsz, "cuModuleGetFunction(%s): %d", k_rt_tts_names[i], (int)r);
            return false;
        }
    }
    ts->owner_ctx = st->cu.ctx;
    return true;
#endif
}

/* Shared helpers (also consumed by rt_cuda_conv1d_direct.h and rt_cuda_omni_talker.h). */
static void rt_tts_pack_slot(const RtSlot *s, RtTtsSlotDesc *d) {
    memset(d, 0, sizeof(*d));
    if (!s || !s->is_cuda) return;
    d->dev_ptr = (int64_t)(uint64_t)s->dev_ptr; d->numel = s->numel; d->nbytes = (int64_t)(uint64_t)s->nbytes;
    d->dtype = (int64_t)s->dtype; d->present = 1; d->slot_id = (int64_t)(uintptr_t)s;
}

static inline bool rt_tts_slot(RtState *st, const char *tok, RtDtype dt, bool opt, int64_t need, RtTtsArg *o) {
    uint64_t h = 0; memset(o, 0, sizeof(*o));
    if (!rt_parse_u64(tok, &h)) return false;
    o->h = h; if (h == 0) return opt;
    RtSlot *s = rt_lookup_handle(st, h);
    if (!s || !s->is_cuda || s->dtype != dt || need < 0 || s->numel < need) return false;
    o->s = s; o->p = s->dev_ptr; return true;
}

static bool rt_tts_ints(char **a, int n, int *out) {
    for (int i = 0; i < n; ++i) if (!rt_parse_int(a[i], &out[i])) return false;
    return true;
}

static bool rt_tts_f32(const char *tok, float *out) {
    char *end = NULL; errno = 0; double v = strtod(tok, &end);
    if (!end || *end != '\0' || end == tok || errno != 0 || !isfinite(v) || fabs(v) > 3.0e38) return false;
    *out = (float)v; return true;
}

static bool rt_tts_raw_slot(RtState *st, const char *tok, RtTtsArg *o, RtTtsSlotDesc *d) {
    uint64_t h = 0; memset(o, 0, sizeof(*o)); memset(d, 0, sizeof(*d));
    if (!rt_parse_u64(tok, &h)) return false;
    o->h = h; if (h == 0) return true;
    RtSlot *s = rt_lookup_handle(st, h);
    if (!s || !s->is_cuda) return false;
    o->s = s; o->p = s->dev_ptr; rt_tts_pack_slot(s, d); return true;
}

static bool rt_tts_plan(int64_t op, RtTtsArgsDesc *ar, const RtTtsSlotDesc *ds, int nslots, RtTtsPlanDesc *pl,
                        char *errcode, char *errbuf, size_t errsz) {
    ar->op = op; memset(pl, 0, sizeof(*pl));
    if (tts_as_plan_op((const uint8_t *)ar, (int64_t)sizeof(*ar), (const uint8_t *)ds,
                       (int64_t)((size_t)nslots * sizeof(RtTtsSlotDesc)), (uint8_t *)pl, (int64_t)sizeof(*pl)) != 0) {
        RT_TTS_BAD("TTS op %lld: invalid args, dtype, size or aliasing", (long long)op); return false;
    }
    return true;
}

/* ----------------------------- persistent frame megakernel (B = 1) ----------------------------- */

typedef struct {
    int td, tf, tnh, tl, tv, cd, cf, cnh, cl, cv;
    int max_ctx, max_frames, top_k, eos, sup_lo, sup_hi, min_new, nblk;
    uint32_t seed;
    float temp, cp_temp, rep, eps, scale;
} RtTtsMegaArgs;

static RtTtsMegaReg *rt_tts_mega_reg(RtState *st, uint64_t tab, bool create) {
    RtTtsState *ts = rt_tts_state(st, create);
    if (!ts) return NULL;
#ifdef ALIEN_ML_HAVE_C8B_LEAVES
    uint64_t tabs[RT_TTS_MEGA_REGS];
    int64_t live_mask = 0;
    for (int i = 0; i < RT_TTS_MEGA_REGS; ++i) {
        tabs[i] = ts->mega[i].tab;
        if (tabs[i] && rt_lookup_handle(st, tabs[i])) live_mask |= (1LL << i);
    }
    int64_t idx = c8b_tts_mega_reg_find((const uint8_t *)tabs, (int64_t)sizeof(tabs), live_mask,
                                        (int64_t)tab, create ? 1 : 0);
    if (idx < 0) return NULL;
    if (idx < RT_TTS_MEGA_REGS) return &ts->mega[idx];
    RtTtsMegaReg *fe = &ts->mega[idx - RT_TTS_MEGA_REGS];
    memset(fe, 0, sizeof(*fe));
    fe->tab = tab;
    return fe;
#else
    (void)tab;
    return NULL;
#endif
}

static inline int rt_tts_mega(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtTtsMegaArgs A;
    int d[13];
    uint64_t th = 0, seed = 0;
    memset(&A, 0, sizeof(A));
    if (!rt_parse_u64(a[0], &th) || !rt_tts_ints(a + 1, 13, d) || !rt_parse_u64(a[14], &seed) ||
        !rt_tts_f32(a[15], &A.temp) || !rt_tts_f32(a[16], &A.cp_temp) || !rt_tts_f32(a[17], &A.rep) ||
        !rt_parse_int(a[18], &A.eos) || !rt_parse_int(a[19], &A.sup_lo) || !rt_parse_int(a[20], &A.sup_hi) ||
        !rt_parse_int(a[21], &A.min_new) || !rt_tts_f32(a[22], &A.eps) || !rt_tts_f32(a[23], &A.scale))
        return RT_TTS_BAD("TTS_MEGA: parse error");
    A.td = d[0];
    A.tf = d[1];
    A.tnh = d[2];
    A.tl = d[3];
    A.tv = d[4];
    A.cd = d[5];
    A.cf = d[6];
    A.cnh = d[7];
    A.cl = d[8];
    A.cv = d[9];
    A.max_ctx = d[10];
    A.max_frames = d[11];
    A.top_k = d[12];
    A.seed = (uint32_t)seed;
    RtTtsMegaReg *r = rt_tts_mega_reg(st, th, false);
    if (!r) return RT_TTS_BAD("TTS_MEGA: bad table");
#ifndef ALIEN_ML_HAVE_C8B_LEAVES
    return rt_tts_err(errcode, "ERR_NO_CUDA", errbuf, errsz, "TTS_MEGA requires -DALIEN_ML_HAVE_C8B_LEAVES");
#else
    int64_t dims18[18] = {
        A.td, A.tf, A.tnh, A.tl, A.tv, A.cd, A.cf, A.cnh, A.cl, A.cv,
        A.max_ctx, A.max_frames, A.top_k, A.eos, A.sup_lo, A.sup_hi, A.min_new, (int64_t)seed
    };
    float fv[5] = {A.temp, A.cp_temp, A.rep, A.eps, A.scale};
    RtTtsMegaSpecDesc sp = {0};
    int64_t total64 = c8b_tts_mega_prep((const uint8_t *)dims18, (int64_t)sizeof(dims18),
                                        (const uint8_t *)fv, (int64_t)sizeof(fv), r->n,
                                        (uint8_t *)&sp, (int64_t)sizeof(sp));
    if (total64 < 44) return RT_TTS_BAD("TTS_MEGA: bad table");
    int total = (int)total64;
    RtTtsSlotDesc ds[RT_TTS_MEGA_MAX + 1];
    uint8_t scratch[RT_TTS_MEGA_MAX * 24];
    for (int i = 0; i < total; ++i) {
        rt_tts_pack_slot(rt_lookup_handle(st, r->h[i]), &ds[i]);
        ds[i].slot_id = (int64_t)(uint64_t)r->p[i];
    }
    RtSlot *tab_s = rt_lookup_handle(st, th);
    rt_tts_pack_slot(tab_s, &ds[total]);
    if (tts_as_mega_validate((const uint8_t *)&sp, (int64_t)sizeof(sp), (const uint8_t *)ds,
                             (int64_t)((size_t)(total + 1) * sizeof(RtTtsSlotDesc)),
                             scratch, (int64_t)sizeof(scratch)) != 0)
        return RT_TTS_BAD("TTS_MEGA: invalid dims, entry, or aliasing");
    int nsm = 0;
    if (st->cu.cuDeviceGetAttribute(&nsm, 16, st->cu.dev) != CUDA_SUCCESS || nsm < 1 || nsm > 1024)
        return rt_tts_err(errcode, "ERR_CUDA", errbuf, errsz, "TTS_MEGA: SM count query failed");
    A.nblk = nsm;
    uint64_t hs[11];
    int c = 0;
    hs[c++] = th;
    for (int k = 0; k < total; ++k) {
        hs[c++] = r->h[k];
        if (c == 11) {
            if (!rt_cuda_flash_capture_slots(st, hs, c, errcode, errbuf, errsz)) return -1;
            c = 0;
        }
    }
    if (c > 0 && !rt_cuda_flash_capture_slots(st, hs, c, errcode, errbuf, errsz)) return -1;
    CUdeviceptr tab_p = tab_s->dev_ptr;
    void *params[] = {&tab_p, &A};
    RtTtsState *ts = rt_tts_state(st, false);
    CUresult cr = st->cu.cuLaunchKernel(ts->fn[RT_TTS_FN_MEGA], (unsigned)nsm, 1u, 1u, 512u, 1u, 1u, 0u,
                                        st->cu.stream, params, NULL);
    if (cr != CUDA_SUCCESS) return rt_tts_err(errcode, "ERR_CUDA", errbuf, errsz, "tts_frame_mega: %d", (int)cr);
    st->cuda_launches++;
    return 1;
#endif
}

#ifdef ALIEN_ML_HAVE_C8B_LEAVES
/* ----------------------------- host-side verbs ----------------------------- */

static int rt_tts_rope_table(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    int maxp = 0, half = 0;
    float theta = 0.0f;
    bool bf = strcmp(a[5], "bf16") == 0;
    RtTtsArg ops[2];
    RtTtsSlotDesc ds[2];
    RtTtsArgsDesc ar = {0};
    RtTtsPlanDesc pl;
    if (st->cu.is_capturing) return rt_tts_err(errcode, "ERR_CAPTURE", errbuf, errsz, "TTS_ROPE_TABLE outside capture");
    if (!rt_parse_int(a[2], &maxp) || !rt_parse_int(a[3], &half) || !rt_tts_f32(a[4], &theta) ||
        theta <= 1.0f || (!bf && strcmp(a[5], "f32") != 0) ||
        !rt_tts_raw_slot(st, a[0], &ops[0], &ds[0]) || !rt_tts_raw_slot(st, a[1], &ops[1], &ds[1]))
        return RT_TTS_BAD("TTS_ROPE_TABLE: bad args");
    ar.d[0] = maxp;
    ar.d[1] = half;
    ar.d[2] = bf ? 1 : 0;
    if (!rt_tts_plan(2, &ar, ds, 2, &pl, errcode, errbuf, errsz)) return -1;
    size_t nb = (size_t)pl.aux0 * (bf ? 2u : 4u);
    uint8_t *bc = (uint8_t *)malloc(nb), *bs = (uint8_t *)malloc(nb);
    if (!bc || !bs) {
        free(bc);
        free(bs);
        return rt_tts_err(errcode, "ERR_OOM", errbuf, errsz, "TTS_ROPE_TABLE alloc");
    }
    uint32_t tb = 0;
    memcpy(&tb, &theta, 4);
    int64_t ok = c8b_tts_fill_rope_table(maxp, half, (int64_t)tb, bf ? 1 : 0, bc, (int64_t)nb, bs, (int64_t)nb);
    CUresult r = (ok == 0) ? st->cu.cuMemcpyHtoD_v2(ops[0].p, bc, nb) : (CUresult)1;
    if (r == CUDA_SUCCESS) r = st->cu.cuMemcpyHtoD_v2(ops[1].p, bs, nb);
    free(bc);
    free(bs);
    return (r == CUDA_SUCCESS) ? 1 : rt_tts_err(errcode, "ERR_CUDA", errbuf, errsz, "rope upload failed");
}

static int rt_tts_resample_taps(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    if (st->cu.is_capturing) return rt_tts_err(errcode, "ERR_CAPTURE", errbuf, errsz, "TTS_RESAMPLE_TAPS outside capture");
    RtTtsArg h;
    if (!rt_tts_slot(st, a[0], DT_F32, false, 128, &h)) return RT_TTS_BAD("TTS_RESAMPLE_TAPS expects f32[128]");
    float taps[128];
    if (c8b_tts_fill_resample_taps((uint8_t *)taps, (int64_t)sizeof(taps)) != 0)
        return rt_tts_err(errcode, "ERR_INTERNAL", errbuf, errsz, "taps synth failed");
    CUresult r = st->cu.cuMemcpyHtoD_v2(h.p, taps, sizeof(taps));
    return r == CUDA_SUCCESS ? 1 : rt_tts_err(errcode, "ERR_CUDA", errbuf, errsz, "taps upload failed");
}

static int rt_tts_wav_save(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    int n = 0, sr = 0; RtTtsArg pcm;
    if (st->cu.is_capturing) return rt_tts_err(errcode, "ERR_CAPTURE", errbuf, errsz, "TTS_WAV_SAVE outside capture");
    if (!rt_parse_int(a[1], &n) || !rt_parse_int(a[2], &sr) || n < 1 || n > 64 * 1024 * 1024 || sr < 8000 || sr > 192000 ||
        !rt_tts_slot(st, a[0], DT_F32, false, n, &pcm)) return RT_TTS_BAD("TTS_WAV_SAVE: bad args");
    size_t wlen = 44u + (size_t)n * 2u;
    float *f = (float *)malloc((size_t)n * 4u); uint8_t *buf = (uint8_t *)malloc(wlen);
    if (!f || !buf) { free(f); free(buf); return rt_tts_err(errcode, "ERR_OOM", errbuf, errsz, "TTS_WAV_SAVE alloc"); }
    if (rt_cuda_sync(st) != CUDA_SUCCESS || st->cu.cuMemcpyDtoH_v2(f, pcm.p, (size_t)n * 4u) != CUDA_SUCCESS ||
        tts_as_wav_encode((const uint8_t *)f, (int64_t)((size_t)n * 4u), buf, (int64_t)wlen, n, sr) != (int64_t)wlen) {
        free(f); free(buf); return rt_tts_err(errcode, "ERR_CUDA", errbuf, errsz, "TTS_WAV_SAVE download/encode failed");
    }
    free(f);
    RtPathRef ref; const char *pcode = NULL, *pmsg = NULL; char tmp[NAME_MAX + 1];
    if (!rt_pg_resolve(st, a[3], true, &ref, &pcode, &pmsg)) {
        free(buf); return rt_tts_err(errcode, pcode ? pcode : "ERR_ACCESS", errbuf, errsz, "%s", pmsg ? pmsg : "path denied");
    }
    int fd = rt_pg_create_tmp(&ref, (unsigned long long)st->cuda_launches, tmp, sizeof(tmp));
    size_t off = 0;
    while (fd >= 0 && off < wlen) {
        ssize_t w = write(fd, buf + off, wlen - off);
        if (w < 0 && errno == EINTR) continue;
        if (w <= 0) break;
        off += (size_t)w;
    }
    free(buf);
    bool wrote = fd >= 0 && off == wlen;
    int close_rc = fd >= 0 ? close(fd) : -1;
    bool ok = wrote && close_rc == 0;
    if (fd >= 0 && !ok) unlinkat(ref.dirfd, tmp, 0);
    if (!ok || !rt_pg_commit_tmp(&ref, tmp, &pmsg)) {
        rt_pg_release(&ref); return rt_tts_err(errcode, "ERR_IO", errbuf, errsz, "TTS_WAV_SAVE: %s", pmsg ? pmsg : "write failed");
    }
    rt_pg_release(&ref);
    return 1;
}

static int rt_tts_mega_table(RtState *st, char **a, int na, char *errcode, char *errbuf, size_t errsz) {
    int off = 0;
    uint64_t th = 0;
    RtTtsArg tab;
    if (st->cu.is_capturing) return rt_tts_err(errcode, "ERR_CAPTURE", errbuf, errsz, "TTS_MEGA_TABLE outside capture");
    if (!rt_parse_u64(a[0], &th) || !rt_parse_int(a[1], &off) || !rt_tts_slot(st, a[0], DT_U64, false, 1, &tab))
        return RT_TTS_BAD("TTS_MEGA_TABLE: bad table/args");
    int64_t nh64 = c8b_tts_mega_table_plan(na, off, tab.s->numel);
    if (nh64 < 1) return RT_TTS_BAD("TTS_MEGA_TABLE: bad table/args");
    int nh = (int)nh64;
    RtTtsMegaReg *r = rt_tts_mega_reg(st, th, true);
    if (!r) return rt_tts_err(errcode, "ERR_OOM", errbuf, errsz, "TTS_MEGA_TABLE: registry full");
    uint64_t ptrs[RT_TTS_MEGA_MAX];
    for (int i = 0; i < nh; ++i) {
        uint64_t h = 0;
        RtSlot *s = NULL;
        if (!rt_parse_u64(a[2 + i], &h) || h == th || !(s = rt_lookup_handle(st, h)) || !s->is_cuda)
            return RT_TTS_BAD("TTS_MEGA_TABLE: entry %d invalid", off + i);
        r->h[off + i] = h;
        r->p[off + i] = s->dev_ptr;
        ptrs[i] = (uint64_t)s->dev_ptr;
    }
    if (off + nh > r->n) r->n = off + nh;
    CUresult cr = st->cu.cuMemcpyHtoD_v2(tab.p + (CUdeviceptr)((uint64_t)(uint32_t)off * 8u), ptrs, (size_t)nh * 8u);
    return cr == CUDA_SUCCESS ? 1 : rt_tts_err(errcode, "ERR_CUDA", errbuf, errsz, "TTS_MEGA_TABLE upload: %d", (int)cr);
}

static int rt_tts_launch_ops(RtState *st, const RtTtsPlanDesc *pl, void **params,
                             const RtTtsArg *ops, int nops, char *errcode, char *errbuf, size_t errsz) {
    uint64_t hs[11];
    if (nops > 11) return rt_tts_err(errcode, "ERR_INTERNAL", errbuf, errsz, "too many captured operands");
    for (int i = 0; i < nops; ++i) hs[i] = ops[i].h;
    if (pl->gx <= 0 || pl->gy <= 0 || pl->gy > 65535)
        return RT_TTS_BAD("tts kernel %lld: invalid grid", (long long)pl->fn_idx);
    if (nops > 0 && !rt_cuda_flash_capture_slots(st, hs, nops, errcode, errbuf, errsz)) return -1;
    RtTtsState *ts = rt_tts_state(st, false);
    CUresult r = st->cu.cuLaunchKernel(ts->fn[pl->fn_idx], (unsigned)pl->gx, (unsigned)pl->gy, 1u,
                                       (unsigned)pl->bx, 1u, 1u, 0u, st->cu.stream, params, NULL);
    if (r != CUDA_SUCCESS)
        return rt_tts_err(errcode, "ERR_CUDA", errbuf, errsz, "tts kernel %s: %d", k_rt_tts_names[pl->fn_idx], (int)r);
    st->cuda_launches++;
    return 1;
}

/* Executes any of the 27 TTS device verbs driven by Alien-S C8bTtsVerbSpecDesc. ds stays zeroed past n_slots:
 * verbs with fewer than 3 slots still pass ds[2].present to the leaf. */
static int rt_tts_exec_device(RtState *st, const C8bTtsVerbSpecDesc *sp, char **a, const char *verb,
                              char *errcode, char *errbuf, size_t errsz) {
    RtTtsArg ops[11];
    RtTtsSlotDesc ds[11] = {0};
    RtTtsArgsDesc ar = {0};
    RtTtsPlanDesc pl;
    bool ok = true;
    int iv[12] = {0}, iv_i64 = 0;
    int64_t iv64[12] = {0}, i64 = 0;
    uint64_t u64 = 0;
    uint32_t u32_sd = 0, f0b = 0, f1b = 0;
    float f0 = 0.0f, f1 = 0.0f;
    for (int i = 0; ok && i < sp->n_slots; ++i) ok = rt_tts_raw_slot(st, a[sp->slot_tok[i]], &ops[i], &ds[i]);
    for (int i = 0; ok && i < sp->n_ints; ++i) {
        ok = rt_parse_int(a[sp->int_tok[i]], &iv[i]);
        iv64[i] = iv[i];
    }
    if (!ok || (sp->i64_tok != 0xFFu && !rt_parse_i64(a[sp->i64_tok], &i64)) ||
        (sp->u64_tok != 0xFFu && !rt_parse_u64(a[sp->u64_tok], &u64)) ||
        (sp->f0_tok != 0xFFu && !rt_tts_f32(a[sp->f0_tok], &f0)) ||
        (sp->f1_tok != 0xFFu && !rt_tts_f32(a[sp->f1_tok], &f1)))
        return RT_TTS_BAD("%s: bad slot, integer or float argument", verb);
    memcpy(&f0b, &f0, 4);
    memcpy(&f1b, &f1, 4);
    if (c8b_tts_pack_args((const uint8_t *)sp, (int64_t)sizeof(*sp), (const uint8_t *)iv64, (int64_t)sizeof(iv64),
                          i64, (int64_t)u64, (int64_t)f0b, (int64_t)f1b, ds[2].present,
                          (uint8_t *)&ar, (int64_t)sizeof(ar)) != 0)
        return RT_TTS_BAD("%s: float argument out of range", verb);
    if (!rt_tts_plan(sp->plan_op, &ar, ds, sp->n_slots, &pl, errcode, errbuf, errsz)) return -1;
    CUdeviceptr p_off0 = 0, p_off1 = 0;
    if (sp->i64_tok != 0xFFu) {
        u64 = (uint64_t)i64;
        iv_i64 = (int)i64;
    }
    u32_sd = (uint32_t)u64;
    void *params[21];
    for (int i = 0; i < sp->n_params; ++i) {
        uint8_t c = sp->p_code[i];
        if (c < 11u) params[i] = &ops[c].p;
        else if (c >= 11u && c <= 13u) {
            p_off0 = ops[c - 11u].p + (CUdeviceptr)pl.off0_bytes;
            params[i] = &p_off0;
        } else if (c == 14u) {
            p_off1 = ops[2].s ? ops[2].p + (CUdeviceptr)pl.off1_bytes : 0;
            params[i] = &p_off1;
        }
        else if (c >= 20u && c < 32u) params[i] = &iv[c - 20u];
        else if (c == 40u) params[i] = &u64;
        else if (c == 41u) params[i] = &u32_sd;
        else if (c == 42u) params[i] = &f0;
        else if (c == 43u) params[i] = &f1;
        else params[i] = &iv_i64;
    }
    return rt_tts_launch_ops(st, &pl, params, ops, sp->n_slots, errcode, errbuf, errsz);
}
#endif /* ALIEN_ML_HAVE_C8B_LEAVES */

/* ----------------------------- unified device & verb dispatch ----------------------------- */

enum {
    RT_TTS_V_ZERO = 1, RT_TTS_V_SET_I32, RT_TTS_V_ROPE_TABLE, RT_TTS_V_TAPS, RT_TTS_V_WAV, RT_TTS_V_GEMV,
    RT_TTS_V_ATTN, RT_TTS_V_SAMPLE, RT_TTS_V_FRAME, RT_TTS_V_ADVANCE, RT_TTS_V_GATHER, RT_TTS_V_SILU,
    RT_TTS_V_ADD_ROWS, RT_TTS_V_ADD_RMSNORM, RT_TTS_V_SWIGLU, RT_TTS_V_RVQ, RT_TTS_V_IM2COL, RT_TTS_V_RMSNORM_F32,
    RT_TTS_V_ROPE_F32, RT_TTS_V_CODEC_ATTN, RT_TTS_V_SWIGLU_F32, RT_TTS_V_SCALE_ADD, RT_TTS_V_GELU, RT_TTS_V_DWCONV,
    RT_TTS_V_FINAL, RT_TTS_V_RESAMPLE, RT_TTS_V_CONV_WPREP, RT_TTS_V_TCONV_WPREP, RT_TTS_V_CB_NORM, RT_TTS_V_SNAKE,
    RT_TTS_V_COPY_COLS, RT_TTS_V_CAST, RT_TTS_V_MEGA_TABLE, RT_TTS_V_MEGA
};

/* Verb ids returned by c8b_tts_classify_verb and accepted by c8b_tts_verb_spec_by_id (6..32). */
_Static_assert(RT_TTS_V_ZERO == 1 && RT_TTS_V_SET_I32 == 2 && RT_TTS_V_ROPE_TABLE == 3 && RT_TTS_V_TAPS == 4 &&
               RT_TTS_V_WAV == 5 && RT_TTS_V_GEMV == 6 && RT_TTS_V_ATTN == 7 && RT_TTS_V_SAMPLE == 8 &&
               RT_TTS_V_FRAME == 9 && RT_TTS_V_ADVANCE == 10 && RT_TTS_V_GATHER == 11 && RT_TTS_V_SILU == 12 &&
               RT_TTS_V_ADD_ROWS == 13 && RT_TTS_V_ADD_RMSNORM == 14 && RT_TTS_V_SWIGLU == 15 && RT_TTS_V_RVQ == 16 &&
               RT_TTS_V_IM2COL == 17 && RT_TTS_V_RMSNORM_F32 == 18 && RT_TTS_V_ROPE_F32 == 19 &&
               RT_TTS_V_CODEC_ATTN == 20 && RT_TTS_V_SWIGLU_F32 == 21 && RT_TTS_V_SCALE_ADD == 22 &&
               RT_TTS_V_GELU == 23 && RT_TTS_V_DWCONV == 24 && RT_TTS_V_FINAL == 25 && RT_TTS_V_RESAMPLE == 26 &&
               RT_TTS_V_CONV_WPREP == 27 && RT_TTS_V_TCONV_WPREP == 28 && RT_TTS_V_CB_NORM == 29 &&
               RT_TTS_V_SNAKE == 30 && RT_TTS_V_COPY_COLS == 31 && RT_TTS_V_CAST == 32 && RT_TTS_V_MEGA_TABLE == 33 &&
               RT_TTS_V_MEGA == 34, "RT_TTS_V_* order must match rt_c8b_tts_leaves.aln");

static inline int rt_tts_run_verb(RtState *st, int id, char **a, int na, char *errcode, char *errbuf, size_t errsz) {
    if (id == RT_TTS_V_ZERO) {
        uint64_t u64 = 0;
        RtSlot *s = NULL;
        if (!rt_parse_u64(a[0], &u64) || !(s = rt_lookup_handle(st, u64)) || !s->is_cuda) return RT_TTS_BAD("TTS_ZERO");
        if (!rt_cuda_flash_capture_slots(st, &u64, 1, errcode, errbuf, errsz)) return -1;
        if (s->nbytes == 0) return 1;
        return st->cu.cuMemsetD8Async(s->dev_ptr, 0, s->nbytes, st->cu.stream) == CUDA_SUCCESS
                   ? 1
                   : rt_tts_err(errcode, "ERR_CUDA", errbuf, errsz, "TTS_ZERO memset failed");
    }
    if (id == RT_TTS_V_SET_I32) {
        RtTtsArg ops[1];
        RtTtsSlotDesc ds[1];
        RtTtsArgsDesc ar = {0};
        RtTtsPlanDesc pl;
        int iv[17] = {0}, nv = na - 2;
        if (st->cu.is_capturing) return rt_tts_err(errcode, "ERR_CAPTURE", errbuf, errsz, "TTS_SET_I32 outside capture");
        if (nv < 1 || nv > 16 || !rt_parse_int(a[1], &iv[0]) || !rt_tts_ints(a + 2, nv, iv + 1) ||
            !rt_tts_raw_slot(st, a[0], &ops[0], &ds[0]))
            return RT_TTS_BAD("TTS_SET_I32");
        ar.d[0] = iv[0];
        ar.d[1] = nv;
        if (!rt_tts_plan(1, &ar, ds, 1, &pl, errcode, errbuf, errsz)) return -1;
        return st->cu.cuMemcpyHtoD_v2(ops[0].p + (CUdeviceptr)pl.off0_bytes, iv + 1, (size_t)nv * 4u) == CUDA_SUCCESS
                   ? 1
                   : rt_tts_err(errcode, "ERR_CUDA", errbuf, errsz, "TTS_SET_I32 copy");
    }
    if (id == RT_TTS_V_MEGA) return rt_tts_mega(st, a, errcode, errbuf, errsz);
#ifndef ALIEN_ML_HAVE_C8B_LEAVES
    return rt_tts_err(errcode, "ERR_NO_CUDA", errbuf, errsz, "TTS verb %d requires -DALIEN_ML_HAVE_C8B_LEAVES", id);
#else
    if (id == RT_TTS_V_ROPE_TABLE) return rt_tts_rope_table(st, a, errcode, errbuf, errsz);
    if (id == RT_TTS_V_TAPS) return rt_tts_resample_taps(st, a, errcode, errbuf, errsz);
    if (id == RT_TTS_V_WAV) return rt_tts_wav_save(st, a, errcode, errbuf, errsz);
    if (id == RT_TTS_V_MEGA_TABLE) return rt_tts_mega_table(st, a, na, errcode, errbuf, errsz);
    C8bTtsVerbSpecDesc sp = {0};
    if (c8b_tts_verb_spec_by_id(id, (uint8_t *)&sp, (int64_t)sizeof(sp)) != 0)
        return rt_tts_err(errcode, "ERR_INTERNAL", errbuf, errsz, "unknown TTS verb id %d", id);
    return rt_tts_exec_device(st, &sp, a, "TTS device verb", errcode, errbuf, errsz);
#endif
}

static int rt_cuda_tts_try_dispatch(RtState *st, const char *verb, char **toks, int ntoks,
                                    char *payload, size_t psz, char *errcode, char *errbuf, size_t errsz) {
    (void)payload;
    (void)psz;
    if (strncmp(verb, "TTS_", 4) != 0) return 0;
#ifndef ALIEN_ML_HAVE_C8B_LEAVES
    (void)st;
    (void)toks;
    (void)ntoks;
    return rt_tts_err(errcode, "ERR_NO_CUDA", errbuf, errsz, "TTS requires -DALIEN_ML_HAVE_C8B_LEAVES");
#else
    char **a = toks + 3;
    int na = ntoks - 3;
    C8bTtsVerbSpecDesc sp = {0};
    int64_t vid = c8b_tts_classify_verb((const uint8_t *)verb, (int64_t)strnlen(verb, 18u), na,
                                        (uint8_t *)&sp, (int64_t)sizeof(sp));
    if (vid == 0) return 0;
    if (vid < 0) return rt_tts_err(errcode, "ERR_PARSE", errbuf, errsz, "%s: wrong arg count %d", verb, na);
    if (!rt_tts_ensure_module(st, errcode, errbuf, errsz)) return -1;
    if (vid == 100) return 1;
    if (vid >= RT_TTS_V_GEMV && vid <= RT_TTS_V_CAST) return rt_tts_exec_device(st, &sp, a, verb, errcode, errbuf, errsz);
    return rt_tts_run_verb(st, (int)vid, a, na, errcode, errbuf, errsz);
#endif
}

static void rt_tts_shutdown(RtState *st) {
    RtTtsState *ts = st ? (RtTtsState *)st->tts_state : NULL;
    if (!ts) return;
    if (ts->mod && st->cu.loaded && st->cu.cuModuleUnload && !st->poisoned &&
        !st->cu.is_capturing && !st->cu.capture_stuck)
        (void)st->cu.cuModuleUnload(ts->mod);
    else if (ts->mod && (st->cu.is_capturing || st->cu.capture_stuck))
        (void)rt_cublas_defer_stuck_handle((void *)ts->mod);
    free(ts);
    st->tts_state = NULL;
}

#undef RT_TTS_BAD
#endif /* ALIEN_ML_RT_CUDA_TTS_H */
