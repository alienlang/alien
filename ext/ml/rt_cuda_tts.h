#ifndef ALIEN_ML_RT_CUDA_TTS_H
#define ALIEN_ML_RT_CUDA_TTS_H

/* -------------------------------------------------------------------------
 * Qwen3-TTS-12Hz-1.7B-CustomVoice CUDA thin shell (Wave 5 Stream 17)
 *
 * Pure-CPU validation, overflow-safe sizing, PCM16 RIFF/WAVE encoding,
 * RoPE BF16 packing, O(N log N) TTS_MEGA role/aliasing verification, and
 * kernel/grid planning live in freestanding Typed Alien-S
 * (ext/ml/kernels/rt_tts_leaves.aln).
 * Pure-Alien PTX overlay (rt_cuda_tts_ptx.h) is emitted by emit_ml_ptx.aln.
 * ------------------------------------------------------------------------- */

#include <math.h>
#include <stdarg.h>
#include <stddef.h>
#include "rt_common.h"
#include "rt_path_guard.h"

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
extern int64_t tts_as_mad(int64_t a, int64_t b, int64_t c, uint8_t *out, int64_t out_len);
extern int64_t tts_as_blocks(int64_t n, int64_t per);
extern int64_t tts_as_slot_overlap(const uint8_t *sa, int64_t sa_len, const uint8_t *sb, int64_t sb_len);
extern int64_t tts_as_wav_encode(const uint8_t *pcm, int64_t pcm_len, uint8_t *out, int64_t out_len, int64_t n, int64_t sr);
extern int64_t tts_as_mega_validate(const uint8_t *sp, int64_t sp_len, const uint8_t *slots, int64_t slots_len,
                                    uint8_t *scratch, int64_t scratch_len);
extern int64_t tts_as_plan_op(const uint8_t *args, int64_t args_len, const uint8_t *slots, int64_t slots_len,
                              uint8_t *plan, int64_t plan_len);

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

static bool rt_tts_ensure_module(RtState *st, char *errcode, char *errbuf, size_t errsz) {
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
static bool rt_tts_mad(int64_t a, int64_t b, int64_t c, int64_t *need) { return tts_as_mad(a, b, c, (uint8_t *)need, 8) != 0; }
static unsigned rt_tts_blocks(uint64_t n, unsigned per) { return (unsigned)tts_as_blocks((int64_t)n, (int64_t)per); }

static void rt_tts_pack_slot(const RtSlot *s, RtTtsSlotDesc *d) {
    memset(d, 0, sizeof(*d));
    if (!s || !s->is_cuda) return;
    d->dev_ptr = (int64_t)(uint64_t)s->dev_ptr; d->numel = s->numel; d->nbytes = (int64_t)(uint64_t)s->nbytes;
    d->dtype = (int64_t)s->dtype; d->present = 1; d->slot_id = (int64_t)(uintptr_t)s;
}

static bool rt_tts_slot(RtState *st, const char *tok, RtDtype dt, bool opt, int64_t need, RtTtsArg *o) {
    uint64_t h = 0; memset(o, 0, sizeof(*o));
    if (!rt_parse_u64(tok, &h)) return false;
    o->h = h; if (h == 0) return opt;
    RtSlot *s = rt_lookup_handle(st, h);
    if (!s || !s->is_cuda || s->dtype != dt || need < 0 || s->numel < need) return false;
    o->s = s; o->p = s->dev_ptr; return true;
}

static bool rt_tts_overlap(const RtTtsArg *a, const RtTtsArg *b) {
    RtTtsSlotDesc da, db; rt_tts_pack_slot(a->s, &da); rt_tts_pack_slot(b->s, &db);
    return tts_as_slot_overlap((const uint8_t *)&da, (int64_t)sizeof(da), (const uint8_t *)&db, (int64_t)sizeof(db)) != 0;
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

static bool rt_tts_load_idx(RtState *st, char **a, const int *idx, int n, RtTtsArg *ops, RtTtsSlotDesc *ds) {
    for (int i = 0; i < n; ++i) if (!rt_tts_raw_slot(st, a[idx[i]], &ops[i], &ds[i])) return false;
    return true;
}

static int rt_tts_launch_ops(RtState *st, const RtTtsPlanDesc *pl, void **params,
                             const RtTtsArg *ops, int nops, char *errcode, char *errbuf, size_t errsz) {
    uint64_t hs[11];
    if (nops > 11) return rt_tts_err(errcode, "ERR_INTERNAL", errbuf, errsz, "too many captured operands");
    for (int i = 0; i < nops; ++i) hs[i] = ops[i].h;
    if (pl->gx <= 0 || pl->gy <= 0 || pl->gy > 65535) return RT_TTS_BAD("tts kernel %lld: invalid grid", (long long)pl->fn_idx);
    if (nops > 0 && !rt_cuda_flash_capture_slots(st, hs, nops, errcode, errbuf, errsz)) return -1;
    RtTtsState *ts = rt_tts_state(st, false);
    CUresult r = st->cu.cuLaunchKernel(ts->fn[pl->fn_idx], (unsigned)pl->gx, (unsigned)pl->gy, 1u,
                                       (unsigned)pl->bx, 1u, 1u, 0u, st->cu.stream, params, NULL);
    if (r != CUDA_SUCCESS) return rt_tts_err(errcode, "ERR_CUDA", errbuf, errsz, "tts kernel %s: %d", k_rt_tts_names[pl->fn_idx], (int)r);
    st->cuda_launches++;
    return 1;
}

static void rt_tts_copy_iv(RtTtsArgsDesc *ar, const int *iv, int n) {
    for (int i = 0; i < n; ++i) ar->d[i] = iv[i];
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

/* ----------------------------- host-side verbs ----------------------------- */

static int rt_tts_rope_table(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    int maxp = 0, half = 0; float theta = 0.0f; bool bf = strcmp(a[5], "bf16") == 0;
    RtTtsArg ops[2]; RtTtsSlotDesc ds[2]; RtTtsArgsDesc ar = {0}; RtTtsPlanDesc pl;
    if (st->cu.is_capturing) return rt_tts_err(errcode, "ERR_CAPTURE", errbuf, errsz, "TTS_ROPE_TABLE outside capture");
    if (!rt_parse_int(a[2], &maxp) || !rt_parse_int(a[3], &half) || !rt_tts_f32(a[4], &theta) ||
        theta <= 1.0f || (!bf && strcmp(a[5], "f32") != 0) ||
        !rt_tts_raw_slot(st, a[0], &ops[0], &ds[0]) || !rt_tts_raw_slot(st, a[1], &ops[1], &ds[1]))
        return RT_TTS_BAD("TTS_ROPE_TABLE: bad args");
    ar.d[0] = maxp; ar.d[1] = half; ar.d[2] = bf ? 1 : 0;
    if (!rt_tts_plan(2, &ar, ds, 2, &pl, errcode, errbuf, errsz)) return -1;
    size_t n = (size_t)pl.aux0, esz = bf ? 2u : 4u;
    float *fc = (float *)malloc(n * 4u), *fs = (float *)malloc(n * 4u), inv[256];
    uint8_t *hc = bf ? (uint8_t *)malloc(n * 2u) : NULL, *hsn = bf ? (uint8_t *)malloc(n * 2u) : NULL;
    if (!fc || !fs || (bf && (!hc || !hsn))) {
        free(fc); free(fs); free(hc); free(hsn); return rt_tts_err(errcode, "ERR_OOM", errbuf, errsz, "TTS_ROPE_TABLE alloc");
    }
    for (int f = 0; f < half; ++f) inv[f] = (float)(1.0 / pow((double)theta, (double)(2 * f) / (double)(2 * half)));
    for (size_t i = 0; i < n; ++i) {
        float ang = inv[i % (size_t)half] * (float)(i / (size_t)half);
        fc[i] = (float)cos((double)ang); fs[i] = (float)sin((double)ang);
    }
    int64_t ok = bf ? (cmn_as_f32_to_lowp_buf((const uint8_t *)fc, (int64_t)(n * 4u), hc, (int64_t)(n * 2u), (int64_t)n, 1) |
                       cmn_as_f32_to_lowp_buf((const uint8_t *)fs, (int64_t)(n * 4u), hsn, (int64_t)(n * 2u), (int64_t)n, 1)) : 0;
    CUresult r = (ok == 0) ? st->cu.cuMemcpyHtoD_v2(ops[0].p, bf ? (const void *)hc : (const void *)fc, n * esz) : (CUresult)1;
    if (r == CUDA_SUCCESS) r = st->cu.cuMemcpyHtoD_v2(ops[1].p, bf ? (const void *)hsn : (const void *)fs, n * esz);
    free(fc); free(fs); free(hc); free(hsn);
    return (r == CUDA_SUCCESS) ? 1 : rt_tts_err(errcode, "ERR_CUDA", errbuf, errsz, "rope upload failed");
}

static int rt_tts_resample_taps(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    if (st->cu.is_capturing) return rt_tts_err(errcode, "ERR_CAPTURE", errbuf, errsz, "TTS_RESAMPLE_TAPS outside capture");
    RtTtsArg h; if (!rt_tts_slot(st, a[0], DT_F32, false, 128, &h)) return RT_TTS_BAD("TTS_RESAMPLE_TAPS expects f32[128]");
    float taps[128]; const double pi = 3.14159265358979323846, fc = 7600.0 / 24000.0;
    for (int ph = 0; ph < 2; ++ph) {
        double sum = 0.0, tmp[64];
        for (int i = 0; i < 64; ++i) {
            double dt = 0.5 * ph + 31.0 - (double)i, arg = 2.0 * pi * fc * dt;
            double sinc = dt == 0.0 ? 1.0 : sin(arg) / arg;
            double win = fabs(dt) >= 32.0 ? 0.0 : 0.5 + 0.5 * cos(pi * dt / 32.0);
            tmp[i] = 2.0 * fc * sinc * win; sum += tmp[i];
        }
        for (int i = 0; i < 64; ++i) taps[ph * 64 + i] = (float)(tmp[i] / sum);
    }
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
    RtTtsMegaReg *free_e = NULL;
    for (int i = 0; i < RT_TTS_MEGA_REGS; ++i) {
        RtTtsMegaReg *r = &ts->mega[i];
        if (r->tab == tab && rt_lookup_handle(st, tab)) return r;
        if (!free_e && (r->tab == 0 || !rt_lookup_handle(st, r->tab))) free_e = r;
    }
    if (!create || !free_e) return NULL;
    memset(free_e, 0, sizeof(*free_e)); free_e->tab = tab; return free_e;
}

static int rt_tts_mega_table(RtState *st, char **a, int na, char *errcode, char *errbuf, size_t errsz) {
    int off = 0, nh = na - 2; uint64_t th = 0; RtTtsArg tab;
    if (st->cu.is_capturing) return rt_tts_err(errcode, "ERR_CAPTURE", errbuf, errsz, "TTS_MEGA_TABLE outside capture");
    if (!rt_parse_u64(a[0], &th) || !rt_parse_int(a[1], &off) || nh < 1 || off < 0 || (int64_t)off + nh > RT_TTS_MEGA_MAX ||
        !rt_tts_slot(st, a[0], DT_U64, false, (int64_t)off + nh, &tab)) return RT_TTS_BAD("TTS_MEGA_TABLE: bad table/args");
    RtTtsMegaReg *r = rt_tts_mega_reg(st, th, true);
    if (!r) return rt_tts_err(errcode, "ERR_OOM", errbuf, errsz, "TTS_MEGA_TABLE: registry full");
    uint64_t ptrs[RT_TTS_MEGA_MAX];
    for (int i = 0; i < nh; ++i) {
        uint64_t h = 0; RtSlot *s = NULL;
        if (!rt_parse_u64(a[2 + i], &h) || h == th || !(s = rt_lookup_handle(st, h)) || !s->is_cuda)
            return RT_TTS_BAD("TTS_MEGA_TABLE: entry %d invalid", off + i);
        r->h[off + i] = h; r->p[off + i] = s->dev_ptr; ptrs[i] = (uint64_t)s->dev_ptr;
    }
    if (off + nh > r->n) r->n = off + nh;
    CUresult cr = st->cu.cuMemcpyHtoD_v2(tab.p + (CUdeviceptr)((uint64_t)(uint32_t)off * 8u), ptrs, (size_t)nh * 8u);
    return cr == CUDA_SUCCESS ? 1 : rt_tts_err(errcode, "ERR_CUDA", errbuf, errsz, "TTS_MEGA_TABLE upload: %d", (int)cr);
}

static int rt_tts_mega(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtTtsMegaArgs A; int d[13]; uint64_t th = 0, seed = 0; memset(&A, 0, sizeof(A));
    if (!rt_parse_u64(a[0], &th) || !rt_tts_ints(a + 1, 13, d) || !rt_parse_u64(a[14], &seed) ||
        !rt_tts_f32(a[15], &A.temp) || !rt_tts_f32(a[16], &A.cp_temp) || !rt_tts_f32(a[17], &A.rep) ||
        !rt_parse_int(a[18], &A.eos) || !rt_parse_int(a[19], &A.sup_lo) || !rt_parse_int(a[20], &A.sup_hi) ||
        !rt_parse_int(a[21], &A.min_new) || !rt_tts_f32(a[22], &A.eps) || !rt_tts_f32(a[23], &A.scale))
        return RT_TTS_BAD("TTS_MEGA: parse error");
    A.td = d[0]; A.tf = d[1]; A.tnh = d[2]; A.tl = d[3]; A.tv = d[4]; A.cd = d[5]; A.cf = d[6]; A.cnh = d[7];
    A.cl = d[8]; A.cv = d[9]; A.max_ctx = d[10]; A.max_frames = d[11]; A.top_k = d[12]; A.seed = (uint32_t)seed;
    RtTtsMegaReg *r = rt_tts_mega_reg(st, th, false);
    if (A.tl < 0 || A.cl < 0 || A.tl > RT_TTS_MEGA_MAX || A.cl > RT_TTS_MEGA_MAX) return RT_TTS_BAD("TTS_MEGA: bad table");
    int64_t total64 = 44LL + 10LL * (int64_t)A.tl + 10LL * (int64_t)A.cl;
    if (!r || total64 < 44 || total64 > RT_TTS_MEGA_MAX || r->n != (int)total64) return RT_TTS_BAD("TTS_MEGA: bad table");
    int total = (int)total64;
    RtTtsMegaSpecDesc sp = {A.td, A.tf, A.tnh, A.tl, A.tv, A.cd, A.cf, A.cnh, A.cl, A.cv,
                            A.max_ctx, A.max_frames, A.top_k, A.eos, A.sup_lo, A.sup_hi, A.min_new, (int64_t)seed,
                            (A.temp >= 0.0f && A.cp_temp >= 0.0f && A.rep > 0.0f && A.eps > 0.0f && A.scale > 0.0f) ? 1 : 0, r->n};
    RtTtsSlotDesc ds[RT_TTS_MEGA_MAX + 1]; uint8_t scratch[RT_TTS_MEGA_MAX * 24];
    for (int i = 0; i < total; ++i) { rt_tts_pack_slot(rt_lookup_handle(st, r->h[i]), &ds[i]); ds[i].slot_id = (int64_t)(uint64_t)r->p[i]; }
    RtSlot *tab_s = rt_lookup_handle(st, th); rt_tts_pack_slot(tab_s, &ds[total]);
    if (tts_as_mega_validate((const uint8_t *)&sp, (int64_t)sizeof(sp), (const uint8_t *)ds,
                             (int64_t)((size_t)(total + 1) * sizeof(RtTtsSlotDesc)), scratch, (int64_t)sizeof(scratch)) != 0)
        return RT_TTS_BAD("TTS_MEGA: invalid dims, entry, or aliasing");
    int nsm = 0;
    if (st->cu.cuDeviceGetAttribute(&nsm, 16, st->cu.dev) != CUDA_SUCCESS || nsm < 1 || nsm > 1024)
        return rt_tts_err(errcode, "ERR_CUDA", errbuf, errsz, "TTS_MEGA: SM count query failed");
    A.nblk = nsm;
    uint64_t hs[11]; int c = 0; hs[c++] = th;
    for (int k = 0; k < total; ++k) {
        hs[c++] = r->h[k];
        if (c == 11) { if (!rt_cuda_flash_capture_slots(st, hs, c, errcode, errbuf, errsz)) return -1; c = 0; }
    }
    if (c > 0 && !rt_cuda_flash_capture_slots(st, hs, c, errcode, errbuf, errsz)) return -1;
    CUdeviceptr tab_p = tab_s->dev_ptr; void *params[] = {&tab_p, &A};
    RtTtsState *ts = rt_tts_state(st, false);
    CUresult cr = st->cu.cuLaunchKernel(ts->fn[RT_TTS_FN_MEGA], (unsigned)nsm, 1u, 1u, 512u, 1u, 1u, 0u, st->cu.stream, params, NULL);
    if (cr != CUDA_SUCCESS) return rt_tts_err(errcode, "ERR_CUDA", errbuf, errsz, "tts_frame_mega: %d", (int)cr);
    st->cuda_launches++; return 1;
}

/* ----------------------------- unified device & verb dispatch ----------------------------- */

enum {
    RT_TTS_V_ZERO = 1, RT_TTS_V_SET_I32, RT_TTS_V_ROPE_TABLE, RT_TTS_V_TAPS, RT_TTS_V_WAV, RT_TTS_V_GEMV,
    RT_TTS_V_ATTN, RT_TTS_V_SAMPLE, RT_TTS_V_FRAME, RT_TTS_V_ADVANCE, RT_TTS_V_GATHER, RT_TTS_V_SILU,
    RT_TTS_V_ADD_ROWS, RT_TTS_V_ADD_RMSNORM, RT_TTS_V_SWIGLU, RT_TTS_V_RVQ, RT_TTS_V_IM2COL, RT_TTS_V_RMSNORM_F32,
    RT_TTS_V_ROPE_F32, RT_TTS_V_CODEC_ATTN, RT_TTS_V_SWIGLU_F32, RT_TTS_V_SCALE_ADD, RT_TTS_V_GELU, RT_TTS_V_DWCONV,
    RT_TTS_V_FINAL, RT_TTS_V_RESAMPLE, RT_TTS_V_CONV_WPREP, RT_TTS_V_TCONV_WPREP, RT_TTS_V_CB_NORM, RT_TTS_V_SNAKE,
    RT_TTS_V_COPY_COLS, RT_TTS_V_CAST, RT_TTS_V_MEGA_TABLE, RT_TTS_V_MEGA
};

static int rt_tts_run_codec(RtState *st, int id, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtTtsArg ops[11]; RtTtsSlotDesc ds[11]; RtTtsArgsDesc ar = {0}; RtTtsPlanDesc pl;
    int iv[17] = {0}; float f0 = 0.0f; uint64_t u64 = 0; int64_t i64 = 0;
    switch (id) {
        case RT_TTS_V_RVQ: {
            static const int si[4] = {0, 3, 4, 7};
            if (!rt_parse_int(a[1], &iv[0]) || !rt_parse_int(a[2], &iv[1]) || !rt_parse_int(a[5], &iv[2]) ||
                !rt_parse_int(a[6], &iv[3]) || !rt_parse_int(a[8], &iv[4]) || !rt_tts_load_idx(st, a, si, 4, ops, ds)) return RT_TTS_BAD("TTS_RVQ");
            rt_tts_copy_iv(&ar, iv, 5); if (!rt_tts_plan(12, &ar, ds, 4, &pl, errcode, errbuf, errsz)) return -1;
            CUdeviceptr pc = ops[0].p + (CUdeviceptr)pl.off0_bytes;
            void *p[] = {&pc, &iv[0], &ops[1].p, &ops[2].p, &iv[2], &iv[3], &ops[3].p}; return rt_tts_launch_ops(st, &pl, p, ops, 4, errcode, errbuf, errsz);
        }
        case RT_TTS_V_IM2COL: {
            static const int si[4] = {0, 1, 7, 8};
            if (!rt_tts_ints(a + 2, 5, iv) || !rt_tts_load_idx(st, a, si, 4, ops, ds)) return RT_TTS_BAD("TTS_IM2COL");
            rt_tts_copy_iv(&ar, iv, 5); if (!rt_tts_plan(13, &ar, ds, 4, &pl, errcode, errbuf, errsz)) return -1;
            void *p[] = {&ops[0].p, &ops[1].p, &iv[0], &iv[1], &iv[2], &iv[3], &iv[4], &ops[2].p, &ops[3].p};
            return rt_tts_launch_ops(st, &pl, p, ops, 4, errcode, errbuf, errsz);
        }
        case RT_TTS_V_ROPE_F32: {
            static const int si[3] = {0, 4, 5};
            if (!rt_tts_ints(a + 1, 3, iv) || !rt_tts_load_idx(st, a, si, 3, ops, ds)) return RT_TTS_BAD("TTS_ROPE_F32");
            rt_tts_copy_iv(&ar, iv, 3); if (!rt_tts_plan(14, &ar, ds, 3, &pl, errcode, errbuf, errsz)) return -1;
            void *p[] = {&ops[0].p, &iv[0], &iv[1], &iv[2], &ops[1].p, &ops[2].p}; return rt_tts_launch_ops(st, &pl, p, ops, 3, errcode, errbuf, errsz);
        }
        case RT_TTS_V_CODEC_ATTN: {
            static const int si[2] = {0, 1};
            if (!rt_tts_ints(a + 2, 3, iv) || !rt_tts_f32(a[5], &f0) || !(f0 > 0.0f) || !rt_tts_load_idx(st, a, si, 2, ops, ds)) return RT_TTS_BAD("TTS_CODEC_ATTN");
            rt_tts_copy_iv(&ar, iv, 3); if (!rt_tts_plan(15, &ar, ds, 2, &pl, errcode, errbuf, errsz)) return -1;
            void *p[] = {&ops[0].p, &ops[1].p, &iv[0], &iv[1], &iv[2], &f0}; return rt_tts_launch_ops(st, &pl, p, ops, 2, errcode, errbuf, errsz);
        }
        case RT_TTS_V_SCALE_ADD: {
            static const int si[3] = {0, 1, 2};
            if (!rt_parse_i64(a[3], &i64) || !rt_parse_int(a[4], &iv[0]) || !rt_tts_load_idx(st, a, si, 3, ops, ds)) return RT_TTS_BAD("TTS_SCALE_ADD");
            ar.d[0] = i64; ar.d[1] = iv[0]; if (!rt_tts_plan(16, &ar, ds, 3, &pl, errcode, errbuf, errsz)) return -1;
            u64 = (uint64_t)i64; void *p[] = {&ops[0].p, &ops[1].p, &ops[2].p, &u64, &iv[0]}; return rt_tts_launch_ops(st, &pl, p, ops, 3, errcode, errbuf, errsz);
        }
        case RT_TTS_V_DWCONV: case RT_TTS_V_FINAL: {
            static const int si[6] = {0, 1, 4, 5, 6, 7};
            if (!rt_tts_ints(a + 2, 2, iv) || !rt_tts_load_idx(st, a, si, 6, ops, ds)) return RT_TTS_BAD("TTS_CONV");
            ar.d[0] = iv[0]; ar.d[1] = iv[1]; if (!rt_tts_plan(id == RT_TTS_V_DWCONV ? 17 : 18, &ar, ds, 6, &pl, errcode, errbuf, errsz)) return -1;
            void *p[] = {&ops[0].p, &ops[1].p, &iv[0], &iv[1], &ops[2].p, &ops[3].p, &ops[4].p, &ops[5].p};
            return rt_tts_launch_ops(st, &pl, p, ops, 6, errcode, errbuf, errsz);
        }
        case RT_TTS_V_RESAMPLE: {
            static const int si[3] = {0, 1, 4};
            if (!rt_tts_ints(a + 2, 2, iv) || !rt_tts_load_idx(st, a, si, 3, ops, ds)) return RT_TTS_BAD("TTS_RESAMPLE");
            ar.d[0] = iv[0]; ar.d[1] = iv[1]; if (!rt_tts_plan(19, &ar, ds, 3, &pl, errcode, errbuf, errsz)) return -1;
            void *p[] = {&ops[0].p, &ops[1].p, &iv[0], &iv[1], &ops[2].p}; return rt_tts_launch_ops(st, &pl, p, ops, 3, errcode, errbuf, errsz);
        }
        case RT_TTS_V_CONV_WPREP: case RT_TTS_V_TCONV_WPREP: {
            bool tc = id == RT_TTS_V_TCONV_WPREP; static const int si[4] = {0, 1, 2, 3}; iv[3] = 1;
            if (!rt_tts_ints(a + (tc ? 4 : 2), tc ? 4 : 3, iv) || !rt_tts_load_idx(st, a, si, tc ? 4 : 2, ops, ds)) return RT_TTS_BAD("TTS_WPREP");
            ar.d[0] = tc ? 1 : 0; for (int i = 0; i < 4; ++i) ar.d[1 + i] = iv[i];
            if (!rt_tts_plan(20, &ar, ds, tc ? 4 : 2, &pl, errcode, errbuf, errsz)) return -1;
            if (tc) { void *p[] = {&ops[0].p, &ops[1].p, &ops[2].p, &ops[3].p, &iv[0], &iv[1], &iv[2], &iv[3]}; return rt_tts_launch_ops(st, &pl, p, ops, 4, errcode, errbuf, errsz); }
            void *p[] = {&ops[0].p, &ops[1].p, &iv[0], &iv[1], &iv[2]}; return rt_tts_launch_ops(st, &pl, p, ops, 2, errcode, errbuf, errsz);
        }
        case RT_TTS_V_CB_NORM: {
            static const int si[3] = {0, 1, 2};
            if (!rt_tts_ints(a + 3, 2, iv) || !rt_tts_f32(a[5], &f0) || !(f0 > 0.0f) || !rt_tts_load_idx(st, a, si, 3, ops, ds)) return RT_TTS_BAD("TTS_CB_NORM");
            ar.d[0] = iv[0]; ar.d[1] = iv[1]; if (!rt_tts_plan(21, &ar, ds, 3, &pl, errcode, errbuf, errsz)) return -1;
            void *p[] = {&ops[0].p, &ops[1].p, &ops[2].p, &iv[0], &iv[1], &f0}; return rt_tts_launch_ops(st, &pl, p, ops, 3, errcode, errbuf, errsz);
        }
        case RT_TTS_V_SNAKE: {
            static const int si[4] = {0, 1, 2, 3};
            if (!rt_parse_int(a[4], &iv[0]) || !rt_tts_load_idx(st, a, si, 4, ops, ds)) return RT_TTS_BAD("TTS_SNAKE");
            ar.d[0] = iv[0]; if (!rt_tts_plan(22, &ar, ds, 4, &pl, errcode, errbuf, errsz)) return -1;
            void *p[] = {&ops[0].p, &ops[1].p, &ops[2].p, &ops[3].p, &iv[0]}; return rt_tts_launch_ops(st, &pl, p, ops, 4, errcode, errbuf, errsz);
        }
        case RT_TTS_V_COPY_COLS: {
            static const int si[2] = {0, 2};
            if (!rt_parse_int(a[1], &iv[0]) || !rt_tts_ints(a + 3, 4, iv + 1) || !rt_tts_load_idx(st, a, si, 2, ops, ds)) return RT_TTS_BAD("TTS_COPY_COLS");
            rt_tts_copy_iv(&ar, iv, 5); if (!rt_tts_plan(23, &ar, ds, 2, &pl, errcode, errbuf, errsz)) return -1;
            CUdeviceptr ps = ops[0].p + (CUdeviceptr)pl.off0_bytes;
            void *p[] = {&ps, &ops[1].p, &iv[1], &iv[2], &iv[3], &iv[4]}; return rt_tts_launch_ops(st, &pl, p, ops, 2, errcode, errbuf, errsz);
        }
        case RT_TTS_V_CAST: {
            static const int si[2] = {0, 1};
            if (!rt_parse_i64(a[2], &i64) || !rt_tts_load_idx(st, a, si, 2, ops, ds)) return RT_TTS_BAD("TTS_CAST");
            ar.d[0] = i64; if (!rt_tts_plan(24, &ar, ds, 2, &pl, errcode, errbuf, errsz)) return -1;
            u64 = (uint64_t)i64; void *p[] = {&ops[0].p, &ops[1].p, &u64}; return rt_tts_launch_ops(st, &pl, p, ops, 2, errcode, errbuf, errsz);
        }
        default: return rt_tts_err(errcode, "ERR_INTERNAL", errbuf, errsz, "unknown TTS verb id %d", id);
    }
}

static int rt_tts_run_verb(RtState *st, int id, char **a, int na, char *errcode, char *errbuf, size_t errsz) {
    RtTtsArg ops[11]; RtTtsSlotDesc ds[11]; RtTtsArgsDesc ar = {0}; RtTtsPlanDesc pl;
    int iv[17] = {0}; float f0 = 0.0f, f1 = 0.0f; uint64_t u64 = 0; int64_t i64 = 0;
    switch (id) {
        case RT_TTS_V_ZERO: {
            RtSlot *s = NULL;
            if (!rt_parse_u64(a[0], &u64) || !(s = rt_lookup_handle(st, u64)) || !s->is_cuda) return RT_TTS_BAD("TTS_ZERO");
            if (!rt_cuda_flash_capture_slots(st, &u64, 1, errcode, errbuf, errsz)) return -1;
            if (s->nbytes == 0) return 1;
            return st->cu.cuMemsetD8Async(s->dev_ptr, 0, s->nbytes, st->cu.stream) == CUDA_SUCCESS ? 1 : rt_tts_err(errcode, "ERR_CUDA", errbuf, errsz, "TTS_ZERO memset failed");
        }
        case RT_TTS_V_SET_I32: {
            int nv = na - 2;
            if (st->cu.is_capturing) return rt_tts_err(errcode, "ERR_CAPTURE", errbuf, errsz, "TTS_SET_I32 outside capture");
            if (nv < 1 || nv > 16 || !rt_parse_int(a[1], &iv[0]) || !rt_tts_ints(a + 2, nv, iv + 1) ||
                !rt_tts_raw_slot(st, a[0], &ops[0], &ds[0])) return RT_TTS_BAD("TTS_SET_I32");
            ar.d[0] = iv[0]; ar.d[1] = nv;
            if (!rt_tts_plan(1, &ar, ds, 1, &pl, errcode, errbuf, errsz)) return -1;
            return st->cu.cuMemcpyHtoD_v2(ops[0].p + (CUdeviceptr)pl.off0_bytes, iv + 1, (size_t)nv * 4u) == CUDA_SUCCESS ? 1 : rt_tts_err(errcode, "ERR_CUDA", errbuf, errsz, "TTS_SET_I32 copy");
        }
        case RT_TTS_V_ROPE_TABLE: return rt_tts_rope_table(st, a, errcode, errbuf, errsz);
        case RT_TTS_V_TAPS: return rt_tts_resample_taps(st, a, errcode, errbuf, errsz);
        case RT_TTS_V_WAV: return rt_tts_wav_save(st, a, errcode, errbuf, errsz);
        case RT_TTS_V_MEGA_TABLE: return rt_tts_mega_table(st, a, na, errcode, errbuf, errsz);
        case RT_TTS_V_MEGA: return rt_tts_mega(st, a, errcode, errbuf, errsz);
        case RT_TTS_V_GEMV: {
            static const int si[8] = {0, 1, 3, 7, 8, 9, 10, 17};
            if (!rt_parse_int(a[2], &iv[0]) || !rt_tts_ints(a + 4, 3, iv + 1) || !rt_tts_ints(a + 11, 5, iv + 4) ||
                !rt_tts_f32(a[16], &f0) || !(f0 > 0.0f) || !rt_tts_load_idx(st, a, si, 8, ops, ds)) return RT_TTS_BAD("TTS_GEMV");
            rt_tts_copy_iv(&ar, iv, 9); ar.d[9] = ds[2].present;
            if (!rt_tts_plan(3, &ar, ds, 8, &pl, errcode, errbuf, errsz)) return -1;
            CUdeviceptr px = ops[1].p + (CUdeviceptr)pl.off0_bytes, pi = ops[2].s ? ops[2].p + (CUdeviceptr)pl.off1_bytes : 0;
            void *p[] = {&px, &pi, &iv[2], &iv[3], &ops[3].p, &ops[4].p, &ops[5].p, &ops[6].p, &ops[0].p,
                         &iv[4], &iv[5], &iv[6], &iv[7], &iv[8], &f0, &ops[7].p};
            return rt_tts_launch_ops(st, &pl, p, ops, 8, errcode, errbuf, errsz);
        }
        case RT_TTS_V_ATTN: {
            static const int si[11] = {0, 2, 3, 4, 5, 7, 8, 9, 10, 11, 20};
            if (!rt_parse_int(a[1], &iv[0]) || !rt_parse_int(a[6], &iv[1]) || !rt_tts_ints(a + 12, 6, iv + 2) ||
                !rt_tts_f32(a[18], &f0) || !rt_tts_f32(a[19], &f1) || !(f0 > 0.0f) || !(f1 > 0.0f) ||
                !rt_parse_int(a[21], &iv[8]) || !rt_tts_load_idx(st, a, si, 11, ops, ds)) return RT_TTS_BAD("TTS_ATTN");
            for (int i = 0; i < 9; ++i) ar.d[i] = iv[i];
            if (!rt_tts_plan(4, &ar, ds, 11, &pl, errcode, errbuf, errsz)) return -1;
            void *p[] = {&ops[0].p, &iv[0], &ops[1].p, &ops[2].p, &ops[3].p, &ops[4].p, &iv[1], &ops[5].p, &ops[6].p,
                         &ops[7].p, &ops[8].p, &ops[9].p, &iv[2], &iv[3], &iv[4], &iv[5], &iv[6], &iv[7], &f0, &f1, &ops[10].p};
            return rt_tts_launch_ops(st, &pl, p, ops, 11, errcode, errbuf, errsz);
        }
        case RT_TTS_V_SAMPLE: {
            static const int si[4] = {0, 10, 15, 17};
            if (!rt_parse_int(a[1], &iv[0]) || !rt_parse_int(a[2], &iv[1]) || !rt_parse_int(a[3], &iv[2]) ||
                !rt_tts_f32(a[4], &f0) || !rt_parse_u64(a[5], &u64) || !rt_parse_int(a[6], &iv[3]) ||
                !rt_parse_int(a[7], &iv[4]) || !rt_parse_int(a[8], &iv[5]) || !rt_tts_f32(a[9], &f1) ||
                !rt_tts_ints(a + 11, 4, iv + 6) || !rt_parse_int(a[16], &iv[10]) || !rt_parse_int(a[18], &iv[11]) ||
                f0 < 0.0f || !(f1 > 0.0f) || !rt_tts_load_idx(st, a, si, 4, ops, ds)) return RT_TTS_BAD("TTS_SAMPLE");
            rt_tts_copy_iv(&ar, iv, 12); ar.d[12] = u64 <= 0xffffffffull ? 1 : 0;
            if (!rt_tts_plan(5, &ar, ds, 4, &pl, errcode, errbuf, errsz)) return -1;
            uint32_t sd = (uint32_t)u64;
            void *p[] = {&ops[0].p, &iv[0], &iv[1], &iv[2], &f0, &sd, &iv[3], &iv[4], &iv[5], &f1, &ops[1].p,
                         &iv[6], &iv[7], &iv[8], &iv[9], &ops[2].p, &iv[10], &ops[3].p};
            return rt_tts_launch_ops(st, &pl, p, ops, 4, errcode, errbuf, errsz);
        }
        case RT_TTS_V_FRAME: {
            static const int si[7] = {0, 1, 3, 5, 6, 8, 10};
            if (!rt_parse_int(a[2], &iv[0]) || !rt_parse_int(a[4], &iv[1]) || !rt_parse_int(a[7], &iv[2]) ||
                !rt_parse_int(a[9], &iv[3]) || !rt_parse_int(a[11], &iv[4]) || !rt_tts_load_idx(st, a, si, 7, ops, ds)) return RT_TTS_BAD("TTS_FRAME");
            for (int i = 0; i < 5; ++i) ar.d[i] = iv[i];
            if (!rt_tts_plan(6, &ar, ds, 7, &pl, errcode, errbuf, errsz)) return -1;
            void *p[] = {&ops[0].p, &ops[1].p, &iv[0], &ops[2].p, &iv[1], &ops[3].p, &ops[4].p, &iv[2], &ops[5].p, &iv[3], &ops[6].p};
            return rt_tts_launch_ops(st, &pl, p, ops, 7, errcode, errbuf, errsz);
        }
        case RT_TTS_V_ADVANCE: {
            static const int si[2] = {0, 1};
            if (!rt_parse_int(a[2], &iv[0]) || !rt_tts_load_idx(st, a, si, 2, ops, ds)) return RT_TTS_BAD("TTS_ADVANCE");
            ar.d[0] = iv[0]; if (!rt_tts_plan(7, &ar, ds, 2, &pl, errcode, errbuf, errsz)) return -1;
            void *p[] = {&ops[0].p, &ops[1].p, &iv[0]}; return rt_tts_launch_ops(st, &pl, p, ops, 2, errcode, errbuf, errsz);
        }
        case RT_TTS_V_GATHER: case RT_TTS_V_ADD_ROWS: {
            bool add = id == RT_TTS_V_ADD_ROWS; const int si[3] = {add ? 1 : 0, add ? 2 : 1, add ? 0 : 3};
            if (!rt_parse_int(a[add ? 3 : 2], &iv[0]) || !rt_parse_int(a[add ? 4 : 5], &iv[1]) || !rt_parse_int(a[add ? 5 : 6], &iv[2]) ||
                (!add && !rt_parse_int(a[4], &iv[3])) || !rt_tts_load_idx(st, a, si, 3, ops, ds)) return RT_TTS_BAD("TTS_ROWS");
            ar.d[0] = add ? 1 : 0; ar.d[1] = iv[0]; ar.d[2] = iv[1]; ar.d[3] = iv[2]; ar.d[4] = iv[3];
            if (!rt_tts_plan(8, &ar, ds, 3, &pl, errcode, errbuf, errsz)) return -1;
            CUdeviceptr po = ops[2].p + (CUdeviceptr)pl.off0_bytes;
            if (add) { void *p[] = {&ops[2].p, &ops[0].p, &ops[1].p, &iv[0], &iv[2]}; return rt_tts_launch_ops(st, &pl, p, ops, 3, errcode, errbuf, errsz); }
            void *p[] = {&ops[0].p, &ops[1].p, &iv[0], &po, &iv[2]}; return rt_tts_launch_ops(st, &pl, p, ops, 3, errcode, errbuf, errsz);
        }
        case RT_TTS_V_ADD_RMSNORM: case RT_TTS_V_RMSNORM_F32: {
            bool f32 = id == RT_TTS_V_RMSNORM_F32; static const int si[4] = {0, 1, 2, 3}; int b = f32 ? 3 : 4;
            if (!rt_parse_int(a[b], &iv[0]) || !rt_parse_int(a[b + 1], &iv[1]) || !rt_tts_f32(a[b + 2], &f0) || !(f0 > 0.0f) ||
                !rt_tts_load_idx(st, a, si, f32 ? 3 : 4, ops, ds)) return RT_TTS_BAD("TTS_NORM");
            ar.d[0] = f32 ? 1 : 0; ar.d[1] = iv[0]; ar.d[2] = iv[1];
            if (!rt_tts_plan(9, &ar, ds, f32 ? 3 : 4, &pl, errcode, errbuf, errsz)) return -1;
            if (f32) { void *p[] = {&ops[0].p, &ops[1].p, &ops[2].p, &iv[1], &f0}; return rt_tts_launch_ops(st, &pl, p, ops, 3, errcode, errbuf, errsz); }
            void *p[] = {&ops[0].p, &ops[1].p, &ops[2].p, &ops[3].p, &iv[1], &f0}; return rt_tts_launch_ops(st, &pl, p, ops, 4, errcode, errbuf, errsz);
        }
        case RT_TTS_V_SWIGLU: case RT_TTS_V_SWIGLU_F32: {
            static const int si[2] = {0, 1};
            if (!rt_parse_int(a[2], &iv[0]) || !rt_parse_int(a[3], &iv[1]) || !rt_tts_load_idx(st, a, si, 2, ops, ds)) return RT_TTS_BAD("TTS_SWIGLU");
            ar.d[0] = id == RT_TTS_V_SWIGLU_F32 ? 1 : 0; ar.d[1] = iv[0]; ar.d[2] = iv[1];
            if (!rt_tts_plan(10, &ar, ds, 2, &pl, errcode, errbuf, errsz)) return -1;
            void *p[] = {&ops[0].p, &ops[1].p, &iv[0], &iv[1]}; return rt_tts_launch_ops(st, &pl, p, ops, 2, errcode, errbuf, errsz);
        }
        case RT_TTS_V_SILU: case RT_TTS_V_GELU: {
            bool gl = id == RT_TTS_V_GELU;
            if (!rt_parse_i64(a[1], &i64) || !rt_tts_raw_slot(st, a[0], &ops[0], &ds[0])) return RT_TTS_BAD("TTS_ACT");
            ar.d[0] = gl ? 1 : 0; ar.d[1] = i64; if (!rt_tts_plan(11, &ar, ds, 1, &pl, errcode, errbuf, errsz)) return -1;
            if (gl) { u64 = (uint64_t)i64; void *p[] = {&ops[0].p, &u64}; return rt_tts_launch_ops(st, &pl, p, ops, 1, errcode, errbuf, errsz); }
            iv[0] = (int)i64; void *p[] = {&ops[0].p, &iv[0]}; return rt_tts_launch_ops(st, &pl, p, ops, 1, errcode, errbuf, errsz);
        }
        default: return rt_tts_run_codec(st, id, a, errcode, errbuf, errsz);
    }
}

static int rt_cuda_tts_try_dispatch(RtState *st, const char *verb, char **toks, int ntoks,
                                    char *payload, size_t psz, char *errcode, char *errbuf, size_t errsz) {
    static const struct { const char *verb; int nargs; int id; } k_verbs[] = {
        {"TTS_ZERO", 1, RT_TTS_V_ZERO}, {"TTS_SET_I32", -1, RT_TTS_V_SET_I32}, {"TTS_ROPE_TABLE", 6, RT_TTS_V_ROPE_TABLE},
        {"TTS_RESAMPLE_TAPS", 1, RT_TTS_V_TAPS}, {"TTS_WAV_SAVE", 4, RT_TTS_V_WAV}, {"TTS_GEMV", 18, RT_TTS_V_GEMV},
        {"TTS_ATTN", 22, RT_TTS_V_ATTN}, {"TTS_SAMPLE", 19, RT_TTS_V_SAMPLE}, {"TTS_FRAME_EMBED", 12, RT_TTS_V_FRAME},
        {"TTS_ADVANCE", 3, RT_TTS_V_ADVANCE}, {"TTS_GATHER", 7, RT_TTS_V_GATHER}, {"TTS_SILU", 2, RT_TTS_V_SILU},
        {"TTS_ADD_ROWS", 6, RT_TTS_V_ADD_ROWS}, {"TTS_ADD_RMSNORM", 7, RT_TTS_V_ADD_RMSNORM}, {"TTS_SWIGLU", 4, RT_TTS_V_SWIGLU},
        {"TTS_RVQ", 9, RT_TTS_V_RVQ}, {"TTS_IM2COL", 9, RT_TTS_V_IM2COL}, {"TTS_RMSNORM_F32", 6, RT_TTS_V_RMSNORM_F32},
        {"TTS_ROPE_F32", 6, RT_TTS_V_ROPE_F32}, {"TTS_CODEC_ATTN", 6, RT_TTS_V_CODEC_ATTN},
        {"TTS_SWIGLU_F32", 4, RT_TTS_V_SWIGLU_F32}, {"TTS_SCALE_ADD", 5, RT_TTS_V_SCALE_ADD}, {"TTS_GELU", 2, RT_TTS_V_GELU},
        {"TTS_DWCONV_LN", 8, RT_TTS_V_DWCONV}, {"TTS_FINAL_CONV", 8, RT_TTS_V_FINAL}, {"TTS_RESAMPLE", 5, RT_TTS_V_RESAMPLE},
        {"TTS_CONV_WPREP", 5, RT_TTS_V_CONV_WPREP}, {"TTS_TCONV_WPREP", 8, RT_TTS_V_TCONV_WPREP},
        {"TTS_CB_NORM", 6, RT_TTS_V_CB_NORM}, {"TTS_SNAKE_PREP", 5, RT_TTS_V_SNAKE}, {"TTS_COPY_COLS", 7, RT_TTS_V_COPY_COLS},
        {"TTS_BF16_TO_F32", 3, RT_TTS_V_CAST}, {"TTS_MEGA_TABLE", -2, RT_TTS_V_MEGA_TABLE}, {"TTS_MEGA", 24, RT_TTS_V_MEGA},
    };
    (void)payload; (void)psz;
    if (strncmp(verb, "TTS_", 4) != 0) return 0;
    char **a = toks + 3; int na = ntoks - 3;
    if (strcmp(verb, "TTS_PREPARE") == 0) {
        if (na != 0) return rt_tts_err(errcode, "ERR_PARSE", errbuf, errsz, "TTS_PREPARE takes no args");
        return rt_tts_ensure_module(st, errcode, errbuf, errsz) ? 1 : -1;
    }
    for (size_t i = 0; i < sizeof(k_verbs) / sizeof(k_verbs[0]); ++i) {
        if (strcmp(verb, k_verbs[i].verb) != 0) continue;
        if ((k_verbs[i].nargs >= 0 && na != k_verbs[i].nargs) || (k_verbs[i].nargs == -1 && (na < 3 || na > 18)) ||
            (k_verbs[i].nargs == -2 && (na < 3 || na > 240)))
            return rt_tts_err(errcode, "ERR_PARSE", errbuf, errsz, "%s: wrong arg count %d", verb, na);
        if (!rt_tts_ensure_module(st, errcode, errbuf, errsz)) return -1;
        return rt_tts_run_verb(st, k_verbs[i].id, a, na, errcode, errbuf, errsz);
    }
    return 0;
}

static void rt_tts_shutdown(RtState *st) {
    RtTtsState *ts = st ? (RtTtsState *)st->tts_state : NULL;
    if (!ts) return;
    if (ts->mod && st->cu.loaded && st->cu.cuModuleUnload && !st->poisoned && !st->cu.is_capturing && !st->cu.capture_stuck)
        (void)st->cu.cuModuleUnload(ts->mod);
    else if (ts->mod && (st->cu.is_capturing || st->cu.capture_stuck))
        (void)rt_cublas_defer_stuck_handle((void *)ts->mod);
    free(ts);
    st->tts_state = NULL;
}

#undef RT_TTS_BAD
#endif /* ALIEN_ML_RT_CUDA_TTS_H */
