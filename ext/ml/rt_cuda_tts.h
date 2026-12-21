#ifndef ALIEN_ML_RT_CUDA_TTS_H
#define ALIEN_ML_RT_CUDA_TTS_H

/* -------------------------------------------------------------------------
 * Qwen3-TTS-12Hz-1.7B-CustomVoice CUDA kernels (Wave 5 Stream 17)
 *
 * BF16 talker / code-predictor decode and FP32 12 Hz neural codec decoder.
 * All verbs are stream-ordered; the device verbs are CUDA-Graph capturable
 * once TTS_PREPARE (or any device verb) has loaded RT_TTS_PTX:
 *   TTS_PREPARE
 *   TTS_ZERO slot
 *   TTS_SET_I32 slot off v0 [v1 .. v15]                      (host, outside capture)
 *   TTS_ROPE_TABLE cos sin max_pos half theta bf16|f32        (host, outside capture)
 *   TTS_RESAMPLE_TAPS h                                       (host, outside capture)
 *   TTS_WAV_SAVE pcm n sample_rate path                       (host, outside capture)
 *   TTS_GEMV y x x_row_off idx idx_off idx_stride idx_rows w bias res nw M N K ldy mode eps ctl
 *   TTS_ATTN qkv ld_qkv kc vc qbuf out ld_out qnw knw cos sin pos p0 seq0 NH NKV max_ctx mode eps scale ctl M
 *   TTS_SAMPLE logits ld V top_k temp seed step_add cb mode rep seen sup_lo sup_hi eos min_new codes ld_codes ctl B
 *   TTS_FRAME_EMBED codes cemb cv cpemb pv pad out D hist max_frames ctl B
 *   TTS_ADVANCE ctl pos B
 *   TTS_GATHER table idx rows out out_off M D
 *   TTS_SILU x n
 *   TTS_ADD_ROWS x table idx rows M D
 *   TTS_ADD_RMSNORM x y w xn M D eps
 *   TTS_SWIGLU gu out M N
 *   TTS_RVQ codes ld_codes row_off cbf cbr bins nq out T
 *   TTS_IM2COL x col T C K dil pad a ib
 *   TTS_RMSNORM_F32 x w out M D eps
 *   TTS_ROPE_F32 qkv T H half cos sin
 *   TTS_CODEC_ATTN qkv out T H window scale
 *   TTS_SWIGLU_F32 gu out M N
 *   TTS_SCALE_ADD x y s n D
 *   TTS_GELU x n
 *   TTS_DWCONV_LN x out T C w b lw lb
 *   TTS_FINAL_CONV x pcm T C w b a ib
 *   TTS_RESAMPLE in out n_in n_out h
 *   TTS_CONV_WPREP w o Co Ci K
 *   TTS_TCONV_WPREP w b o ob Ci Co s taps
 *   TTS_CB_NORM sum usage cb rows D eps
 *   TTS_SNAKE_PREP alpha beta a ib C
 *   TTS_COPY_COLS src src_off dst rows cols dst_ld off
 *   TTS_BF16_TO_F32 src dst n
 *   TTS_MEGA_TABLE tab off h0 [h1 ..]                        (host, outside capture)
 *   TTS_MEGA tab td tf tnh tl tv cd cf cnh cl cv max_ctx max_frames top_k seed temp cp_temp rep eos sup_lo sup_hi min_new eps scale
 * Optional slots take handle 0. Every slot is checked for device residency,
 * dtype, overflow-safe minimum element count and output aliasing.
 *
 * Pure-Alien PTX overlay (rt_cuda_tts_ptx.h) is emitted at build time by
 * ext/ml/kernels/emit_ml_ptx.aln from ext/ml/kernels/emit_tts.aln
 * (PTX 7.0, sm_80+; 0 .local, 0 spills, 0 bytes stack frame on sm_80/sm_90a/sm_100a/sm_103a).
 * ------------------------------------------------------------------------- */

#include <math.h>
#include <stdarg.h>
#include "rt_common.h"
#include "rt_path_guard.h"

/* Pure-Alien PTX emitted into build-time overlay rt_cuda_tts_ptx.h
 * by ext/ml/kernels/emit_ml_ptx.aln (source: ext/ml/kernels/emit_tts.aln). */
#ifdef ALIEN_ML_HAVE_GENERATED_PTX
#include "rt_cuda_tts_ptx.h"
#endif

enum {
    RT_TTS_FN_GEMV = 0,
    RT_TTS_FN_ATTN,
    RT_TTS_FN_SAMPLE,
    RT_TTS_FN_FRAME_EMBED,
    RT_TTS_FN_ADVANCE,
    RT_TTS_FN_GATHER,
    RT_TTS_FN_SILU,
    RT_TTS_FN_ADD_ROWS,
    RT_TTS_FN_ADD_RMSNORM,
    RT_TTS_FN_SWIGLU,
    RT_TTS_FN_RVQ,
    RT_TTS_FN_IM2COL,
    RT_TTS_FN_RMSNORM_F32,
    RT_TTS_FN_ROPE_F32,
    RT_TTS_FN_CODEC_ATTN,
    RT_TTS_FN_SWIGLU_F32,
    RT_TTS_FN_SCALE_ADD,
    RT_TTS_FN_GELU,
    RT_TTS_FN_DWCONV_LN,
    RT_TTS_FN_FINAL_CONV,
    RT_TTS_FN_RESAMPLE,
    RT_TTS_FN_CONV_WPREP,
    RT_TTS_FN_TCONV_WPREP,
    RT_TTS_FN_CB_NORM,
    RT_TTS_FN_SNAKE_PREP,
    RT_TTS_FN_COPY_COLS,
    RT_TTS_FN_BF16_TO_F32,
    RT_TTS_FN_GEMV_M1,
    RT_TTS_FN_GEMV1,
    RT_TTS_FN_MEGA,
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
typedef struct {
    uint64_t tab;
    int n;
    uint64_t h[RT_TTS_MEGA_MAX];
    CUdeviceptr p[RT_TTS_MEGA_MAX];
} RtTtsMegaReg;

typedef struct {
    CUcontext owner_ctx;
    CUmodule mod;
    CUfunction fn[RT_TTS_FN_COUNT];
    RtTtsMegaReg mega[RT_TTS_MEGA_REGS];
} RtTtsState;

static RtTtsState *rt_tts_state(RtState *st, bool create) {
    RtTtsState *ts = st ? (RtTtsState *)st->tts_state : NULL;
    if (ts || !create || !st) return ts;
    ts = (RtTtsState *)calloc(1, sizeof(*ts));
    if (ts) st->tts_state = ts;
    return ts;
}

/* Parsed device slot operand (s == NULL for an optional handle 0). */
typedef struct {
    RtSlot *s;
    uint64_t h;
    CUdeviceptr p;
} RtTtsArg;

static int rt_tts_err(char *errcode, const char *code, char *errbuf, size_t errsz, const char *fmt, ...) {
    if (errcode) snprintf(errcode, 64, "%s", code);
    if (errbuf && errsz > 0) {
        va_list ap;
        va_start(ap, fmt);
        vsnprintf(errbuf, errsz, fmt, ap);
        va_end(ap);
    }
    return -1;
}

#define RT_TTS_BAD(...) rt_tts_err(errcode, "ERR_INVALID_ARG", errbuf, errsz, __VA_ARGS__)

static bool rt_tts_ensure_module(RtState *st, char *errcode, char *errbuf, size_t errsz) {
    if (!st->is_cuda || !st->cu.loaded || st->cu.is_mock) {
        rt_tts_err(errcode, "ERR_NO_CUDA", errbuf, errsz, "TTS kernels require a physical CUDA backend");
        return false;
    }
    RtTtsState *ts = rt_tts_state(st, false);
    if (ts && ts->mod && ts->owner_ctx == st->cu.ctx) return true;
    if (st->cu.is_capturing) {
        rt_tts_err(errcode, "ERR_CAPTURE", errbuf, errsz, "call TTS_PREPARE before CUDA Graph capture");
        return false;
    }
    ts = rt_tts_state(st, true);
    if (!ts) {
        rt_tts_err(errcode, "ERR_OOM", errbuf, errsz, "TTS state allocation failed");
        return false;
    }
    if (ts->mod && st->cu.cuModuleUnload && !st->poisoned) (void)st->cu.cuModuleUnload(ts->mod);
    ts->mod = NULL;
    ts->owner_ctx = NULL;
    memset(ts->fn, 0, sizeof(ts->fn));
#ifndef ALIEN_ML_HAVE_GENERATED_PTX
    rt_tts_err(errcode, "ERR_NO_CUDA", errbuf, errsz, "TTS built without generated PTX overlay");
    return false;
#else
    CUresult r = st->cu.cuModuleLoadDataEx(&ts->mod, RT_TTS_PTX, 0, NULL, NULL);
    if (r != CUDA_SUCCESS || !ts->mod) {
        rt_tts_err(errcode, "ERR_CUDA", errbuf, errsz, "cuModuleLoadDataEx(tts) failed: %d", (int)r);
        return false;
    }
    for (int i = 0; i < RT_TTS_FN_COUNT; ++i) {
        r = st->cu.cuModuleGetFunction(&ts->fn[i], ts->mod, k_rt_tts_names[i]);
        if (r != CUDA_SUCCESS || !ts->fn[i]) {
            st->cu.cuModuleUnload(ts->mod);
            ts->mod = NULL;
            memset(ts->fn, 0, sizeof(ts->fn));
            rt_tts_err(errcode, "ERR_CUDA", errbuf, errsz, "cuModuleGetFunction(%s) failed: %d", k_rt_tts_names[i], (int)r);
            return false;
        }
    }
    ts->owner_ctx = st->cu.ctx;
    return true;
#endif
}

/* need = a * b + c with signed-overflow detection; false on overflow or a negative operand. */
static bool rt_tts_mad(int64_t a, int64_t b, int64_t c, int64_t *need) {
    int64_t t;
    if (a < 0 || b < 0 || c < 0) return false;
    if (__builtin_mul_overflow(a, b, &t) || __builtin_add_overflow(t, c, &t)) return false;
    *need = t;
    return true;
}

/* Parses a device slot of dtype dt holding at least need elements (need < 0: overflow -> reject). */
static bool rt_tts_slot(RtState *st, const char *tok, RtDtype dt, bool opt, int64_t need, RtTtsArg *o) {
    uint64_t h = 0;
    memset(o, 0, sizeof(*o));
    if (!rt_parse_u64(tok, &h)) return false;
    o->h = h;
    if (h == 0) return opt;
    RtSlot *s = rt_lookup_handle(st, h);
    if (!s || !s->is_cuda || s->dtype != dt || need < 0 || s->numel < need) return false;
    o->s = s;
    o->p = s->dev_ptr;
    return true;
}

/* True when two (present) operands share any device bytes. */
static bool rt_tts_overlap(const RtTtsArg *a, const RtTtsArg *b) {
    if (!a->s || !b->s) return false;
    uint64_t a0 = (uint64_t)a->s->dev_ptr, a1 = a0 + (uint64_t)a->s->nbytes;
    uint64_t b0 = (uint64_t)b->s->dev_ptr, b1 = b0 + (uint64_t)b->s->nbytes;
    return a0 < b1 && b0 < a1;
}

static bool rt_tts_ints(char **a, int n, int *out) {
    for (int i = 0; i < n; ++i)
        if (!rt_parse_int(a[i], &out[i])) return false;
    return true;
}

static bool rt_tts_f32(const char *tok, float *out) {
    char *end = NULL;
    errno = 0;
    double v = strtod(tok, &end);
    if (!end || *end != '\0' || end == tok || errno != 0 || !isfinite(v) || fabs(v) > 3.0e38) return false;
    *out = (float)v;
    return true;
}

static int rt_tts_launch(RtState *st, int fn, unsigned gx, unsigned gy, unsigned bx, void **params,
                         const RtTtsArg *const *ops, int nops, char *errcode, char *errbuf, size_t errsz) {
    uint64_t hs[11];
    if (nops > 11) return rt_tts_err(errcode, "ERR_INTERNAL", errbuf, errsz, "too many captured operands");
    for (int i = 0; i < nops; ++i) hs[i] = ops[i]->h;
    if (gx == 0 || gy == 0 || gy > 65535u) return RT_TTS_BAD("tts kernel %d: empty or oversized grid", fn);
    if (nops > 0 && !rt_cuda_flash_capture_slots(st, hs, nops, errcode, errbuf, errsz)) return -1;
    RtTtsState *ts = rt_tts_state(st, false);
    CUresult r = st->cu.cuLaunchKernel(ts->fn[fn], gx, gy, 1u, bx, 1u, 1u, 0u, st->cu.stream, params, NULL);
    if (r != CUDA_SUCCESS) return rt_tts_err(errcode, "ERR_CUDA", errbuf, errsz, "tts kernel %s launch failed: %d",
                                             k_rt_tts_names[fn], (int)r);
    st->cuda_launches++;
    return 1;
}

static unsigned rt_tts_blocks(uint64_t n, unsigned per) {
    uint64_t b = (n + per - 1u) / per;
    return b > 0x7fffffffull ? 0u : (unsigned)b;
}

/* Elementwise kernels share this grid: 256 threads, ceil(n / 256) blocks. */
static int rt_tts_launch_1d(RtState *st, int fn, uint64_t n, void **params, const RtTtsArg *const *ops, int nops,
                            char *errcode, char *errbuf, size_t errsz) {
    unsigned g = rt_tts_blocks(n, 256u);
    if (g == 0) return RT_TTS_BAD("%s: empty or oversized element count", k_rt_tts_names[fn]);
    return rt_tts_launch(st, fn, g, 1u, 256u, params, ops, nops, errcode, errbuf, errsz);
}

/* ----------------------------- host-side verbs ----------------------------- */

/* TTS_SET_I32 slot off v0 [v1 .. v15]: synchronous host write of up to 16 int32 values at element offset off. */
static int rt_tts_set_i32(RtState *st, char **a, int na, char *errcode, char *errbuf, size_t errsz) {
    int off = 0, vals[16];
    int nv = na - 2;
    if (st->cu.is_capturing) return rt_tts_err(errcode, "ERR_CAPTURE", errbuf, errsz, "TTS_SET_I32 outside capture");
    if (nv < 1 || nv > 16 || !rt_parse_int(a[1], &off) || off < 0 || !rt_tts_ints(a + 2, nv, vals))
        return RT_TTS_BAD("TTS_SET_I32 expects slot off v0 [.. v15]");
    RtTtsArg s;
    if (!rt_tts_slot(st, a[0], DT_I32, false, (int64_t)off + nv, &s)) return RT_TTS_BAD("TTS_SET_I32: bad i32 slot");
    CUresult r = st->cu.cuMemcpyHtoD_v2(s.p + (CUdeviceptr)((uint64_t)(uint32_t)off * 4u), vals, (size_t)nv * 4u);
    return r == CUDA_SUCCESS ? 1 : rt_tts_err(errcode, "ERR_CUDA", errbuf, errsz, "TTS_SET_I32 copy failed: %d", (int)r);
}

/* TTS_ROPE_TABLE cos sin max_pos half theta dtype: cos/sin[p][f] of inv_f * p, inv_f = 1 / theta^(2f / (2 half)). */
static int rt_tts_rope_table(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    int maxp = 0, half = 0;
    float theta = 0.0f;
    if (st->cu.is_capturing) return rt_tts_err(errcode, "ERR_CAPTURE", errbuf, errsz, "TTS_ROPE_TABLE outside capture");
    bool bf = strcmp(a[5], "bf16") == 0;
    if (!rt_parse_int(a[2], &maxp) || !rt_parse_int(a[3], &half) || !rt_tts_f32(a[4], &theta) ||
        maxp < 1 || maxp > 65536 || half < 1 || half > 256 || theta <= 1.0f || (!bf && strcmp(a[5], "f32") != 0))
        return RT_TTS_BAD("TTS_ROPE_TABLE expects cos sin max_pos(1..65536) half(1..256) theta(>1) bf16|f32");
    int64_t n = (int64_t)maxp * half;
    RtTtsArg c, s;
    if (!rt_tts_slot(st, a[0], bf ? DT_BF16 : DT_F32, false, n, &c) ||
        !rt_tts_slot(st, a[1], bf ? DT_BF16 : DT_F32, false, n, &s) || rt_tts_overlap(&c, &s))
        return RT_TTS_BAD("TTS_ROPE_TABLE: bad cos/sin slots");
    size_t esz = bf ? 2u : 4u;
    uint8_t *hc = (uint8_t *)malloc((size_t)n * esz), *hsn = (uint8_t *)malloc((size_t)n * esz);
    float inv[256];
    if (!hc || !hsn) { free(hc); free(hsn); return rt_tts_err(errcode, "ERR_OOM", errbuf, errsz, "TTS_ROPE_TABLE alloc"); }
    for (int f = 0; f < half; ++f) inv[f] = (float)(1.0 / pow((double)theta, (double)(2 * f) / (double)(2 * half)));
    for (int64_t i = 0; i < n; ++i) {
        float ang = inv[i % half] * (float)(i / half);
        float cv = (float)cos((double)ang), sv = (float)sin((double)ang);
        if (bf) {
            uint16_t cb = rt_f32_to_bf16(cv), sb = rt_f32_to_bf16(sv);
            memcpy(hc + i * 2, &cb, 2);
            memcpy(hsn + i * 2, &sb, 2);
        } else {
            memcpy(hc + i * 4, &cv, 4);
            memcpy(hsn + i * 4, &sv, 4);
        }
    }
    CUresult r1 = st->cu.cuMemcpyHtoD_v2(c.p, hc, (size_t)n * esz);
    CUresult r2 = st->cu.cuMemcpyHtoD_v2(s.p, hsn, (size_t)n * esz);
    free(hc);
    free(hsn);
    if (r1 != CUDA_SUCCESS || r2 != CUDA_SUCCESS) return rt_tts_err(errcode, "ERR_CUDA", errbuf, errsz, "rope upload failed");
    return 1;
}

/* TTS_RESAMPLE_TAPS h: two 64-tap Hann-windowed sinc phases (cutoff 7.6 kHz at 24 kHz), unit DC gain each. */
static int rt_tts_resample_taps(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    if (st->cu.is_capturing) return rt_tts_err(errcode, "ERR_CAPTURE", errbuf, errsz, "TTS_RESAMPLE_TAPS outside capture");
    RtTtsArg h;
    if (!rt_tts_slot(st, a[0], DT_F32, false, 128, &h)) return RT_TTS_BAD("TTS_RESAMPLE_TAPS expects f32[128]");
    float taps[128];
    const double pi = 3.14159265358979323846, fc = 7600.0 / 24000.0;
    for (int ph = 0; ph < 2; ++ph) {
        double sum = 0.0, tmp[64];
        for (int i = 0; i < 64; ++i) {
            double dt = 0.5 * ph + 31.0 - (double)i;
            double arg = 2.0 * pi * fc * dt;
            double sinc = dt == 0.0 ? 1.0 : sin(arg) / arg;
            double win = fabs(dt) >= 32.0 ? 0.0 : 0.5 + 0.5 * cos(pi * dt / 32.0);
            tmp[i] = 2.0 * fc * sinc * win;
            sum += tmp[i];
        }
        for (int i = 0; i < 64; ++i) taps[ph * 64 + i] = (float)(tmp[i] / sum);
    }
    CUresult r = st->cu.cuMemcpyHtoD_v2(h.p, taps, sizeof(taps));
    return r == CUDA_SUCCESS ? 1 : rt_tts_err(errcode, "ERR_CUDA", errbuf, errsz, "taps upload failed");
}

static bool rt_tts_write_all(int fd, const void *buf, size_t n) {
    const uint8_t *p = (const uint8_t *)buf;
    while (n > 0) {
        ssize_t w = write(fd, p, n);
        if (w < 0) {
            if (errno == EINTR) continue;
            return false;
        }
        p += w;
        n -= (size_t)w;
    }
    return true;
}

/* TTS_WAV_SAVE pcm n sample_rate path: writes n f32 samples as a mono PCM16 RIFF/WAVE via the path guard. */
static int rt_tts_wav_save(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    int n = 0, sr = 0;
    if (st->cu.is_capturing) return rt_tts_err(errcode, "ERR_CAPTURE", errbuf, errsz, "TTS_WAV_SAVE outside capture");
    if (!rt_parse_int(a[1], &n) || !rt_parse_int(a[2], &sr) || n < 1 || n > 64 * 1024 * 1024 || sr < 8000 || sr > 192000)
        return RT_TTS_BAD("TTS_WAV_SAVE expects pcm n(1..64M) sample_rate(8000..192000) path");
    RtTtsArg pcm;
    if (!rt_tts_slot(st, a[0], DT_F32, false, n, &pcm)) return RT_TTS_BAD("TTS_WAV_SAVE: bad f32 pcm slot");
    float *f = (float *)malloc((size_t)n * 4u);
    uint8_t *buf = (uint8_t *)malloc(44u + (size_t)n * 2u);
    if (!f || !buf) { free(f); free(buf); return rt_tts_err(errcode, "ERR_OOM", errbuf, errsz, "TTS_WAV_SAVE alloc"); }
    if (rt_cuda_sync(st) != CUDA_SUCCESS || st->cu.cuMemcpyDtoH_v2(f, pcm.p, (size_t)n * 4u) != CUDA_SUCCESS) {
        free(f); free(buf);
        return rt_tts_err(errcode, "ERR_CUDA", errbuf, errsz, "TTS_WAV_SAVE download failed");
    }
    uint32_t data = (uint32_t)n * 2u, riff = 36u + data, fmt_len = 16u, rate = (uint32_t)sr, bps = (uint32_t)sr * 2u;
    uint16_t pcm_tag = 1, ch = 1, align = 2, bits = 16;
    memcpy(buf, "RIFF", 4); memcpy(buf + 4, &riff, 4); memcpy(buf + 8, "WAVEfmt ", 8);
    memcpy(buf + 16, &fmt_len, 4); memcpy(buf + 20, &pcm_tag, 2); memcpy(buf + 22, &ch, 2);
    memcpy(buf + 24, &rate, 4); memcpy(buf + 28, &bps, 4); memcpy(buf + 32, &align, 2); memcpy(buf + 34, &bits, 2);
    memcpy(buf + 36, "data", 4); memcpy(buf + 40, &data, 4);
    for (int i = 0; i < n; ++i) {
        float v = f[i] != f[i] ? 0.0f : (f[i] < -1.0f ? -1.0f : (f[i] > 1.0f ? 1.0f : f[i]));
        int16_t s = (int16_t)lrintf(v * 32767.0f);
        memcpy(buf + 44 + (size_t)i * 2u, &s, 2);
    }
    free(f);
    RtPathRef ref;
    const char *pcode = NULL, *pmsg = NULL;
    if (!rt_pg_resolve(st, a[3], true, &ref, &pcode, &pmsg)) {
        free(buf);
        return rt_tts_err(errcode, pcode ? pcode : "ERR_ACCESS", errbuf, errsz, "%s", pmsg ? pmsg : "path denied");
    }
    char tmp[NAME_MAX + 1];
    int fd = rt_pg_create_tmp(&ref, (unsigned long long)st->cuda_launches, tmp, sizeof(tmp));
    if (fd < 0) {
        free(buf);
        rt_pg_release(&ref);
        return rt_tts_err(errcode, "ERR_IO", errbuf, errsz, "TTS_WAV_SAVE: cannot create the output file");
    }
    bool ok = rt_tts_write_all(fd, buf, 44u + (size_t)n * 2u);
    free(buf);
    if (close(fd) != 0) ok = false;
    if (!ok) {
        unlinkat(ref.dirfd, tmp, 0);
        rt_pg_release(&ref);
        return rt_tts_err(errcode, "ERR_IO", errbuf, errsz, "TTS_WAV_SAVE: write failed");
    }
    if (!rt_pg_commit_tmp(&ref, tmp, &pmsg)) {
        rt_pg_release(&ref);
        return rt_tts_err(errcode, "ERR_IO", errbuf, errsz, "TTS_WAV_SAVE: %s", pmsg);
    }
    rt_pg_release(&ref);
    return 1;
}

/* ----------------------------- device verbs: decode ----------------------------- */

/* TTS_GEMV y x x_row_off idx idx_off idx_stride idx_rows w bias res nw M N K ldy mode eps ctl */
static int rt_tts_gemv(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    int xoff = 0, v[3], d[6];
    float eps = 0.0f;
    if (!rt_parse_int(a[2], &xoff) || !rt_tts_ints(a + 4, 3, v) || !rt_tts_ints(a + 11, 5, d) || !rt_tts_f32(a[16], &eps))
        return RT_TTS_BAD("TTS_GEMV: integer/float parse error");
    int idx_off = v[0], idx_stride = v[1], idx_rows = v[2];
    int M = d[0], N = d[1], K = d[2], ldy = d[3], mode = d[4];
    if (M < 1 || M > 8 || N < 1 || K < 8 || K % 8 != 0 || ldy < N || mode < 0 || mode > 2 || !(eps > 0.0f))
        return RT_TTS_BAD("TTS_GEMV: need 1<=M<=8, N>=1, K%%8==0, ldy>=N, mode 0..2, eps>0");
    int64_t nx, ny, nw, ni = 0;
    bool gather = strcmp(a[3], "0") != 0;
    if (xoff < 0 || (gather && (idx_off < 0 || idx_stride < 1 || idx_rows < 1))) return RT_TTS_BAD("TTS_GEMV: bad gather params");
    if (!rt_tts_mad((int64_t)xoff + (gather ? idx_rows : M), K, 0, &nx) || !rt_tts_mad(M - 1, ldy, N, &ny) ||
        !rt_tts_mad(mode == 2 ? 2LL * N : N, K, 0, &nw) || (gather && !rt_tts_mad(M - 1, idx_stride, (int64_t)idx_off + 1, &ni)))
        return RT_TTS_BAD("TTS_GEMV: size overflow");
    RtTtsArg y, x, idx, w, bias, res, nwt, ctl;
    if (!rt_tts_slot(st, a[0], DT_BF16, false, ny, &y) || !rt_tts_slot(st, a[1], DT_BF16, false, nx, &x) ||
        !rt_tts_slot(st, a[3], DT_I32, true, ni, &idx) || !rt_tts_slot(st, a[7], DT_BF16, false, nw, &w) ||
        !rt_tts_slot(st, a[8], DT_BF16, true, N, &bias) || !rt_tts_slot(st, a[9], DT_BF16, mode != 1, ny, &res) ||
        !rt_tts_slot(st, a[10], DT_BF16, true, K, &nwt) || !rt_tts_slot(st, a[17], DT_I32, true, 3, &ctl))
        return RT_TTS_BAD("TTS_GEMV: slot dtype/size mismatch");
    if (rt_tts_overlap(&y, &x) || rt_tts_overlap(&y, &w) || rt_tts_overlap(&y, &bias) || rt_tts_overlap(&y, &nwt) ||
        rt_tts_overlap(&y, &idx) || rt_tts_overlap(&y, &ctl) || (res.s && res.s != y.s && rt_tts_overlap(&y, &res)) ||
        (mode != 0 && bias.s) || (mode != 1 && res.s))
        return RT_TTS_BAD("TTS_GEMV: output aliases an input (only res == y is allowed) or operand/mode mismatch");
    CUdeviceptr pidx = idx.s ? idx.p + (CUdeviceptr)((uint64_t)(uint32_t)idx_off * 4u) : 0;
    CUdeviceptr px = x.p + (CUdeviceptr)((uint64_t)(uint32_t)xoff * (uint64_t)(uint32_t)K * 2u);
    void *params[] = {&px, &pidx, &idx_stride, &idx_rows, &w.p, &bias.p, &res.p, &nwt.p, &y.p,
                      &M, &N, &K, &ldy, &mode, &eps, &ctl.p};
    const RtTtsArg *ops[] = {&y, &x, &idx, &w, &bias, &res, &nwt, &ctl};
    int fn = M > 1 ? RT_TTS_FN_GEMV : (K % 256 == 0 && K <= 8192 ? RT_TTS_FN_GEMV1 : RT_TTS_FN_GEMV_M1);
    return rt_tts_launch(st, fn, rt_tts_blocks((uint64_t)N, 4u), 1u, 128u, params, ops, 8, errcode, errbuf, errsz);
}

/* TTS_ATTN qkv ld_qkv kc vc qbuf out ld_out qnw knw cos sin pos p0 seq0 NH NKV max_ctx mode eps scale ctl M */
static int rt_tts_attn(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    int ld_qkv = 0, ld_out = 0, d[6], M = 0;
    float eps = 0.0f, scale = 0.0f;
    if (!rt_parse_int(a[1], &ld_qkv) || !rt_parse_int(a[6], &ld_out) || !rt_tts_ints(a + 12, 6, d) ||
        !rt_tts_f32(a[18], &eps) || !rt_tts_f32(a[19], &scale) || !rt_parse_int(a[21], &M))
        return RT_TTS_BAD("TTS_ATTN: integer/float parse error");
    int p0 = d[0], seq0 = d[1], NH = d[2], NKV = d[3], max_ctx = d[4], mode = d[5];
    if (NKV < 1 || NKV > 64 || NH != 2 * NKV || max_ctx < 1 || max_ctx > 4096 || mode < 1 || mode > 3 || M < 1 ||
        M > 65535 || p0 < 0 || seq0 < 0 ||
        (mode != 1 && (int64_t)p0 + (int64_t)M > (int64_t)max_ctx) || (mode == 1 && p0 >= max_ctx) ||
        !(eps > 0.0f) || !(scale > 0.0f))
        return RT_TTS_BAD("TTS_ATTN: need NH == 2*NKV, head_dim 128, max_ctx<=4096, mode 1..3, ld/pos in range");
    int width = (NH + 2 * NKV) * 128;
    if (ld_qkv < width || ld_qkv % 4 != 0 || ld_out < NH * 128)
        return RT_TTS_BAD("TTS_ATTN: need NH == 2*NKV, head_dim 128, max_ctx<=4096, mode 1..3, ld/pos in range");
    int64_t seqs = mode == 1 ? M : (int64_t)seq0 + 1, ncache, nq, nout, nqb, ntab;
    if (!rt_tts_mad(seqs * NKV, (int64_t)max_ctx * 128, 0, &ncache) || !rt_tts_mad(M - 1, ld_qkv, width, &nq) ||
        !rt_tts_mad(M - 1, ld_out, (int64_t)NH * 128, &nout) || !rt_tts_mad(M, (int64_t)NH * 128, 0, &nqb) ||
        !rt_tts_mad(max_ctx, 64, 0, &ntab))
        return RT_TTS_BAD("TTS_ATTN: size overflow");
    RtTtsArg qkv, kc, vc, qb, out, qn, kn, cs, sn, pos, ctl;
    bool need_cache = true, need_out = mode != 2, need_qb = mode != 1;
    if (!rt_tts_slot(st, a[0], DT_BF16, mode == 3, nq, &qkv) || !rt_tts_slot(st, a[2], DT_BF16, !need_cache, ncache, &kc) ||
        !rt_tts_slot(st, a[3], DT_BF16, !need_cache, ncache, &vc) || !rt_tts_slot(st, a[4], DT_BF16, !need_qb, nqb, &qb) ||
        !rt_tts_slot(st, a[5], DT_BF16, !need_out, nout, &out) || !rt_tts_slot(st, a[7], DT_BF16, mode == 3, 128, &qn) ||
        !rt_tts_slot(st, a[8], DT_BF16, mode == 3, 128, &kn) || !rt_tts_slot(st, a[9], DT_BF16, mode == 3, ntab, &cs) ||
        !rt_tts_slot(st, a[10], DT_BF16, mode == 3, ntab, &sn) || !rt_tts_slot(st, a[11], DT_I32, true, M, &pos) ||
        !rt_tts_slot(st, a[20], DT_I32, true, 3, &ctl))
        return RT_TTS_BAD("TTS_ATTN: slot dtype/size mismatch");
    if ((mode != 1 && pos.s) || (mode != 3 && (!qkv.s || !qn.s || !kn.s || !cs.s || !sn.s)) ||
        rt_tts_overlap(&kc, &vc) || rt_tts_overlap(&kc, &qkv) || rt_tts_overlap(&vc, &qkv) || rt_tts_overlap(&out, &qkv) ||
        rt_tts_overlap(&out, &kc) || rt_tts_overlap(&out, &vc) || rt_tts_overlap(&qb, &qkv) || rt_tts_overlap(&qb, &kc) ||
        rt_tts_overlap(&qb, &vc) || rt_tts_overlap(&qb, &out) ||
        rt_tts_overlap(&kc, &qn) || rt_tts_overlap(&kc, &kn) || rt_tts_overlap(&kc, &cs) || rt_tts_overlap(&kc, &sn) ||
        rt_tts_overlap(&vc, &qn) || rt_tts_overlap(&vc, &kn) || rt_tts_overlap(&vc, &cs) || rt_tts_overlap(&vc, &sn) ||
        rt_tts_overlap(&qb, &qn) || rt_tts_overlap(&qb, &kn) || rt_tts_overlap(&qb, &cs) || rt_tts_overlap(&qb, &sn) ||
        rt_tts_overlap(&out, &qn) || rt_tts_overlap(&out, &kn) || rt_tts_overlap(&out, &cs) || rt_tts_overlap(&out, &sn))
        return RT_TTS_BAD("TTS_ATTN: aliasing or operand/mode mismatch");
    void *params[] = {&qkv.p, &ld_qkv, &kc.p, &vc.p, &qb.p, &out.p, &ld_out, &qn.p, &kn.p, &cs.p, &sn.p,
                      &pos.p, &p0, &seq0, &NH, &NKV, &max_ctx, &mode, &eps, &scale, &ctl.p};
    const RtTtsArg *ops[] = {&qkv, &kc, &vc, &qb, &out, &qn, &kn, &cs, &sn, &pos, &ctl};
    return rt_tts_launch(st, RT_TTS_FN_ATTN, (unsigned)NKV, (unsigned)M, 256u, params, ops, 11, errcode, errbuf, errsz);
}

/* TTS_SAMPLE logits ld V top_k temp seed step_add cb mode rep seen sup_lo sup_hi eos min_new codes ld_codes ctl B */
static int rt_tts_sample(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    int ld = 0, V = 0, top_k = 0, step_add = 0, cb = 0, mode = 0, sup[4], ld_codes = 0, B = 0;
    uint64_t seed64 = 0;
    float temp = 0.0f, rep = 0.0f;
    if (!rt_parse_int(a[1], &ld) || !rt_parse_int(a[2], &V) || !rt_parse_int(a[3], &top_k) || !rt_tts_f32(a[4], &temp) ||
        !rt_parse_u64(a[5], &seed64) || !rt_parse_int(a[6], &step_add) || !rt_parse_int(a[7], &cb) ||
        !rt_parse_int(a[8], &mode) || !rt_tts_f32(a[9], &rep) || !rt_tts_ints(a + 11, 4, sup) ||
        !rt_parse_int(a[16], &ld_codes) || !rt_parse_int(a[18], &B))
        return RT_TTS_BAD("TTS_SAMPLE: integer/float parse error");
    if (V < 2 || V > 4096 || ld < V || top_k < 1 || temp < 0.0f || seed64 > 0xffffffffull || step_add < 0 ||
        step_add > 1 || cb < 0 || cb >= ld_codes || ld_codes > 64 || mode < 0 || mode > 1 || !(rep > 0.0f) ||
        B < 1 || B > 1024 || sup[0] < 0 || sup[1] < sup[0] || sup[1] > V || sup[2] < 0 || sup[2] >= V || sup[3] < 0)
        return RT_TTS_BAD("TTS_SAMPLE: need 2<=V<=4096, ld>=V, top_k>=1, temp>=0, 0<=cb<ld_codes<=64, mode 0..1, B<=1024");
    int64_t nl, nc, ns, nctl;
    if (!rt_tts_mad(B - 1, ld, V, &nl) || !rt_tts_mad(B - 1, ld_codes, (int64_t)cb + 1, &nc) || !rt_tts_mad(B, V, 0, &ns) ||
        !rt_tts_mad(2, B, 4, &nctl))
        return RT_TTS_BAD("TTS_SAMPLE: size overflow");
    RtTtsArg lg, seen, codes, ctl;
    if (!rt_tts_slot(st, a[0], DT_BF16, false, nl, &lg) || !rt_tts_slot(st, a[10], DT_I32, true, ns, &seen) ||
        !rt_tts_slot(st, a[15], DT_I32, false, nc, &codes) || !rt_tts_slot(st, a[17], DT_I32, true, nctl, &ctl) ||
        rt_tts_overlap(&codes, &lg) || rt_tts_overlap(&seen, &lg) || rt_tts_overlap(&ctl, &lg) ||
        rt_tts_overlap(&codes, &seen) || rt_tts_overlap(&codes, &ctl) || rt_tts_overlap(&seen, &ctl) ||
        (mode == 0 && seen.s))
        return RT_TTS_BAD("TTS_SAMPLE: slot dtype/size/aliasing mismatch");
    uint32_t seed = (uint32_t)seed64;
    void *params[] = {&lg.p, &ld, &V, &top_k, &temp, &seed, &step_add, &cb, &mode, &rep, &seen.p,
                      &sup[0], &sup[1], &sup[2], &sup[3], &codes.p, &ld_codes, &ctl.p};
    const RtTtsArg *ops[] = {&lg, &seen, &codes, &ctl};
    return rt_tts_launch(st, RT_TTS_FN_SAMPLE, (unsigned)B, 1u, 1024u, params, ops, 4, errcode, errbuf, errsz);
}

/* TTS_FRAME_EMBED codes cemb cv cpemb pv pad out D hist max_frames ctl B */
static int rt_tts_frame_embed(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    int cv = 0, pv = 0, D = 0, mf = 0, B = 0;
    if (!rt_parse_int(a[2], &cv) || !rt_parse_int(a[4], &pv) || !rt_parse_int(a[7], &D) || !rt_parse_int(a[9], &mf) ||
        !rt_parse_int(a[11], &B) || cv < 1 || pv < 1 || D < 1 || mf < 0 || B < 1 || B > 1024)
        return RT_TTS_BAD("TTS_FRAME_EMBED: bad integer arguments");
    int64_t nce, npe, nout, nh, nctl;
    if (!rt_tts_mad(cv, D, 0, &nce) || !rt_tts_mad(15LL * pv, D, 0, &npe) || !rt_tts_mad(B, D, 0, &nout) ||
        !rt_tts_mad((int64_t)B * mf, 16, 0, &nh) || !rt_tts_mad(2, B, 4, &nctl))
        return RT_TTS_BAD("TTS_FRAME_EMBED: size overflow");
    RtTtsArg codes, ce, pe, pad, out, hist, ctl;
    if (!rt_tts_slot(st, a[0], DT_I32, false, (int64_t)B * 16, &codes) || !rt_tts_slot(st, a[1], DT_BF16, false, nce, &ce) ||
        !rt_tts_slot(st, a[3], DT_BF16, false, npe, &pe) || !rt_tts_slot(st, a[5], DT_BF16, false, D, &pad) ||
        !rt_tts_slot(st, a[6], DT_BF16, false, nout, &out) || !rt_tts_slot(st, a[8], DT_I32, true, nh, &hist) ||
        !rt_tts_slot(st, a[10], DT_I32, true, nctl, &ctl) || rt_tts_overlap(&out, &ce) || rt_tts_overlap(&out, &pe) ||
        rt_tts_overlap(&out, &pad) || rt_tts_overlap(&out, &codes) || rt_tts_overlap(&out, &hist) || rt_tts_overlap(&out, &ctl) ||
        rt_tts_overlap(&hist, &codes) || rt_tts_overlap(&hist, &ctl) || rt_tts_overlap(&hist, &ce) ||
        rt_tts_overlap(&hist, &pe) || rt_tts_overlap(&hist, &pad))
        return RT_TTS_BAD("TTS_FRAME_EMBED: slot dtype/size/aliasing mismatch");
    void *params[] = {&codes.p, &ce.p, &cv, &pe.p, &pv, &pad.p, &out.p, &D, &hist.p, &mf, &ctl.p};
    const RtTtsArg *ops[] = {&codes, &ce, &pe, &pad, &out, &hist, &ctl};
    return rt_tts_launch(st, RT_TTS_FN_FRAME_EMBED, rt_tts_blocks((uint64_t)D, 256u), (unsigned)B, 256u, params, ops, 7,
                         errcode, errbuf, errsz);
}

/* TTS_ADVANCE ctl pos B */
static int rt_tts_advance(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    int B = 0;
    if (!rt_parse_int(a[2], &B) || B < 1 || B > 32) return RT_TTS_BAD("TTS_ADVANCE: need 1<=B<=32");
    RtTtsArg ctl, pos;
    if (!rt_tts_slot(st, a[0], DT_I32, false, 4 + 2 * B, &ctl) || !rt_tts_slot(st, a[1], DT_I32, false, B, &pos) ||
        rt_tts_overlap(&ctl, &pos))
        return RT_TTS_BAD("TTS_ADVANCE: bad ctl/pos slots");
    void *params[] = {&ctl.p, &pos.p, &B};
    const RtTtsArg *ops[] = {&ctl, &pos};
    return rt_tts_launch(st, RT_TTS_FN_ADVANCE, 1u, 1u, 32u, params, ops, 2, errcode, errbuf, errsz);
}

/* ----------------------------- device verbs: prefill ----------------------------- */

/* TTS_GATHER table idx rows out out_off M D | TTS_ADD_ROWS x table idx rows M D */
static int rt_tts_rows(RtState *st, char **a, bool add, char *errcode, char *errbuf, size_t errsz) {
    int rows = 0, M = 0, D = 0, ooff = 0;
    int mi = add ? 4 : 5;
    if (!rt_parse_int(a[add ? 3 : 2], &rows) || !rt_parse_int(a[mi], &M) || !rt_parse_int(a[mi + 1], &D) ||
        (!add && !rt_parse_int(a[4], &ooff)) || rows < 1 || M < 1 || M > 65535 || D < 1 || ooff < 0)
        return RT_TTS_BAD("TTS_GATHER/TTS_ADD_ROWS: bad integer arguments");
    int64_t nt, no;
    if (!rt_tts_mad(rows, D, 0, &nt) || !rt_tts_mad((int64_t)M + ooff, D, 0, &no)) return RT_TTS_BAD("TTS_GATHER: size overflow");
    RtTtsArg table, idx, out;
    const char *tt = add ? a[1] : a[0], *ot = add ? a[0] : a[3], *it = a[add ? 2 : 1];
    if (!rt_tts_slot(st, tt, DT_BF16, false, nt, &table) || !rt_tts_slot(st, it, DT_I32, false, M, &idx) ||
        !rt_tts_slot(st, ot, DT_BF16, false, no, &out) || rt_tts_overlap(&out, &table) || rt_tts_overlap(&out, &idx))
        return RT_TTS_BAD("TTS_GATHER/TTS_ADD_ROWS: slot dtype/size/aliasing mismatch");
    const RtTtsArg *ops[] = {&table, &idx, &out};
    if (add) {
        void *params[] = {&out.p, &table.p, &idx.p, &rows, &D};
        return rt_tts_launch(st, RT_TTS_FN_ADD_ROWS, rt_tts_blocks((uint64_t)D, 256u), (unsigned)M, 256u, params, ops, 3,
                             errcode, errbuf, errsz);
    }
    CUdeviceptr po = out.p + (CUdeviceptr)((uint64_t)(uint32_t)ooff * (uint64_t)(uint32_t)D * 2u);
    void *params[] = {&table.p, &idx.p, &rows, &po, &D};
    return rt_tts_launch(st, RT_TTS_FN_GATHER, rt_tts_blocks((uint64_t)D, 256u), (unsigned)M, 256u, params, ops, 3,
                         errcode, errbuf, errsz);
}

/* TTS_ADD_RMSNORM x y w xn M D eps (bf16) | TTS_RMSNORM_F32 x w out M D eps */
static int rt_tts_norm(RtState *st, char **a, bool f32, char *errcode, char *errbuf, size_t errsz) {
    int M = 0, D = 0;
    float eps = 0.0f;
    int base = f32 ? 3 : 4;
    if (!rt_parse_int(a[base], &M) || !rt_parse_int(a[base + 1], &D) || !rt_tts_f32(a[base + 2], &eps) || M < 1 ||
        D < 1 || D > 4096 || !(eps > 0.0f))
        return RT_TTS_BAD("norm: need M>=1, 1<=D<=4096, eps>0");
    int64_t n;
    if (!rt_tts_mad(M, D, 0, &n)) return RT_TTS_BAD("norm: size overflow");
    RtTtsArg x, y, w, o;
    if (f32) {
        if (!rt_tts_slot(st, a[0], DT_F32, false, n, &x) || !rt_tts_slot(st, a[1], DT_F32, false, D, &w) ||
            !rt_tts_slot(st, a[2], DT_F32, false, n, &o) || rt_tts_overlap(&o, &w) ||
            (o.s != x.s && rt_tts_overlap(&o, &x)))
            return RT_TTS_BAD("TTS_RMSNORM_F32: slot dtype/size/aliasing mismatch");
        void *params[] = {&x.p, &w.p, &o.p, &D, &eps};
        const RtTtsArg *ops[] = {&x, &w, &o};
        return rt_tts_launch(st, RT_TTS_FN_RMSNORM_F32, (unsigned)M, 1u, 256u, params, ops, 3, errcode, errbuf, errsz);
    }
    if (!rt_tts_slot(st, a[0], DT_BF16, false, n, &x) || !rt_tts_slot(st, a[1], DT_BF16, true, n, &y) ||
        !rt_tts_slot(st, a[2], DT_BF16, false, D, &w) || !rt_tts_slot(st, a[3], DT_BF16, false, n, &o) ||
        rt_tts_overlap(&o, &x) || rt_tts_overlap(&o, &y) || rt_tts_overlap(&o, &w) || rt_tts_overlap(&x, &y) ||
        rt_tts_overlap(&x, &w))
        return RT_TTS_BAD("TTS_ADD_RMSNORM: slot dtype/size/aliasing mismatch");
    void *params[] = {&x.p, &y.p, &w.p, &o.p, &D, &eps};
    const RtTtsArg *ops[] = {&x, &y, &w, &o};
    return rt_tts_launch(st, RT_TTS_FN_ADD_RMSNORM, (unsigned)M, 1u, 256u, params, ops, 4, errcode, errbuf, errsz);
}

/* TTS_SWIGLU gu out M N (bf16) | TTS_SWIGLU_F32 gu out M N */
static int rt_tts_swiglu(RtState *st, char **a, bool f32, char *errcode, char *errbuf, size_t errsz) {
    int M = 0, N = 0;
    int64_t no, ni;
    if (!rt_parse_int(a[2], &M) || !rt_parse_int(a[3], &N) || M < 1 || N < 1 || !rt_tts_mad(M, N, 0, &no) ||
        !rt_tts_mad(M, 2LL * N, 0, &ni))
        return RT_TTS_BAD("swiglu: bad M/N");
    RtTtsArg gu, out;
    RtDtype dt = f32 ? DT_F32 : DT_BF16;
    if (!rt_tts_slot(st, a[0], dt, false, ni, &gu) || !rt_tts_slot(st, a[1], dt, false, no, &out) || rt_tts_overlap(&gu, &out))
        return RT_TTS_BAD("swiglu: slot dtype/size/aliasing mismatch");
    void *params[] = {&gu.p, &out.p, &M, &N};
    const RtTtsArg *ops[] = {&gu, &out};
    return rt_tts_launch_1d(st, f32 ? RT_TTS_FN_SWIGLU_F32 : RT_TTS_FN_SWIGLU, (uint64_t)no, params, ops, 2,
                            errcode, errbuf, errsz);
}

/* TTS_SILU x n (bf16, in place) | TTS_GELU x n (f32, in place) */
static int rt_tts_act(RtState *st, char **a, bool gelu, char *errcode, char *errbuf, size_t errsz) {
    int64_t n = 0;
    if (!rt_parse_i64(a[1], &n) || n < 1 || (!gelu && n > INT32_MAX)) return RT_TTS_BAD("activation: bad n");
    RtTtsArg x;
    if (!rt_tts_slot(st, a[0], gelu ? DT_F32 : DT_BF16, false, n, &x)) return RT_TTS_BAD("activation: bad slot");
    const RtTtsArg *ops[] = {&x};
    if (gelu) {
        uint64_t un = (uint64_t)n;
        void *params[] = {&x.p, &un};
        return rt_tts_launch_1d(st, RT_TTS_FN_GELU, un, params, ops, 1, errcode, errbuf, errsz);
    }
    int ni = (int)n;
    void *params[] = {&x.p, &ni};
    return rt_tts_launch_1d(st, RT_TTS_FN_SILU, (uint64_t)n, params, ops, 1, errcode, errbuf, errsz);
}

/* ----------------------------- device verbs: codec decoder ----------------------------- */

/* TTS_RVQ codes ld_codes row_off cbf cbr bins nq out T */
static int rt_tts_rvq(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    int ldc = 0, roff = 0, bins = 0, nq = 0, T = 0;
    if (!rt_parse_int(a[1], &ldc) || !rt_parse_int(a[2], &roff) || !rt_parse_int(a[5], &bins) || !rt_parse_int(a[6], &nq) ||
        !rt_parse_int(a[8], &T) || nq < 2 || nq > 64 || ldc < nq || bins < 1 || T < 1 || roff < 0)
        return RT_TTS_BAD("TTS_RVQ: need 2<=nq<=64, ld_codes>=nq, bins>=1, T>=1");
    int64_t nc, nf, nr, no;
    if (!rt_tts_mad((int64_t)roff + T - 1, ldc, nq, &nc) || !rt_tts_mad(bins, 256, 0, &nf) || !rt_tts_mad((int64_t)(nq - 1) * bins, 256, 0, &nr) ||
        !rt_tts_mad(T, 512, 0, &no))
        return RT_TTS_BAD("TTS_RVQ: size overflow");
    RtTtsArg codes, cbf, cbr, out;
    if (!rt_tts_slot(st, a[0], DT_I32, false, nc, &codes) || !rt_tts_slot(st, a[3], DT_F32, false, nf, &cbf) ||
        !rt_tts_slot(st, a[4], DT_F32, false, nr, &cbr) || !rt_tts_slot(st, a[7], DT_F32, false, no, &out) ||
        rt_tts_overlap(&out, &codes) || rt_tts_overlap(&out, &cbf) || rt_tts_overlap(&out, &cbr))
        return RT_TTS_BAD("TTS_RVQ: slot dtype/size/aliasing mismatch");
    CUdeviceptr pc = codes.p + (CUdeviceptr)((uint64_t)(uint32_t)roff * (uint64_t)(uint32_t)ldc * 4u);
    void *params[] = {&pc, &ldc, &cbf.p, &cbr.p, &bins, &nq, &out.p};
    const RtTtsArg *ops[] = {&codes, &cbf, &cbr, &out};
    return rt_tts_launch(st, RT_TTS_FN_RVQ, (unsigned)T, 1u, 256u, params, ops, 4, errcode, errbuf, errsz);
}

/* TTS_IM2COL x col T C K dil pad a ib */
static int rt_tts_im2col(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    int d[5];
    if (!rt_tts_ints(a + 2, 5, d)) return RT_TTS_BAD("TTS_IM2COL: parse error");
    int T = d[0], C = d[1], K = d[2], dil = d[3], pad = d[4];
    if (T < 1 || C < 1 || K < 1 || K > 64 || dil < 1 || dil > 1024 || pad < 0 || pad > (K - 1) * dil)
        return RT_TTS_BAD("TTS_IM2COL: need T,C>=1, 1<=K<=64, 1<=dil<=1024, 0<=pad<=(K-1)*dil");
    int64_t nx, ncol;
    if (!rt_tts_mad(T, C, 0, &nx) || !rt_tts_mad(nx, K, 0, &ncol)) return RT_TTS_BAD("TTS_IM2COL: size overflow");
    RtTtsArg x, col, al, ib;
    if (!rt_tts_slot(st, a[0], DT_F32, false, nx, &x) || !rt_tts_slot(st, a[1], DT_F32, false, ncol, &col) ||
        !rt_tts_slot(st, a[7], DT_F32, true, C, &al) || !rt_tts_slot(st, a[8], DT_F32, true, C, &ib) ||
        (!al.s) != (!ib.s) || rt_tts_overlap(&col, &x) || rt_tts_overlap(&col, &al) || rt_tts_overlap(&col, &ib))
        return RT_TTS_BAD("TTS_IM2COL: slot dtype/size/aliasing mismatch");
    void *params[] = {&x.p, &col.p, &T, &C, &K, &dil, &pad, &al.p, &ib.p};
    const RtTtsArg *ops[] = {&x, &col, &al, &ib};
    return rt_tts_launch_1d(st, RT_TTS_FN_IM2COL, (uint64_t)ncol, params, ops, 4, errcode, errbuf, errsz);
}

/* TTS_ROPE_F32 qkv T H half cos sin */
static int rt_tts_rope_f32(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    int T = 0, H = 0, half = 0;
    if (!rt_parse_int(a[1], &T) || !rt_parse_int(a[2], &H) || !rt_parse_int(a[3], &half) || T < 1 || H < 1 || half < 1)
        return RT_TTS_BAD("TTS_ROPE_F32: bad dims");
    int64_t nq, nt;
    if (!rt_tts_mad((int64_t)T * 6, (int64_t)H * half, 0, &nq) || !rt_tts_mad(T, half, 0, &nt))
        return RT_TTS_BAD("TTS_ROPE_F32: size overflow");
    RtTtsArg qkv, cs, sn;
    if (!rt_tts_slot(st, a[0], DT_F32, false, nq, &qkv) || !rt_tts_slot(st, a[4], DT_F32, false, nt, &cs) ||
        !rt_tts_slot(st, a[5], DT_F32, false, nt, &sn) || rt_tts_overlap(&qkv, &cs) || rt_tts_overlap(&qkv, &sn))
        return RT_TTS_BAD("TTS_ROPE_F32: slot dtype/size/aliasing mismatch");
    void *params[] = {&qkv.p, &T, &H, &half, &cs.p, &sn.p};
    const RtTtsArg *ops[] = {&qkv, &cs, &sn};
    return rt_tts_launch_1d(st, RT_TTS_FN_ROPE_F32, (uint64_t)T * 2u * (uint64_t)H * (uint64_t)half, params, ops, 3,
                            errcode, errbuf, errsz);
}

/* TTS_CODEC_ATTN qkv out T H window scale (head_dim 64) */
static int rt_tts_codec_attn(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    int T = 0, H = 0, win = 0;
    float scale = 0.0f;
    if (!rt_parse_int(a[2], &T) || !rt_parse_int(a[3], &H) || !rt_parse_int(a[4], &win) || !rt_tts_f32(a[5], &scale) ||
        T < 1 || H < 1 || win < 1 || !(scale > 0.0f))
        return RT_TTS_BAD("TTS_CODEC_ATTN: bad dims");
    int64_t nq, no;
    if (!rt_tts_mad((int64_t)T * 3, (int64_t)H * 64, 0, &nq) || !rt_tts_mad(T, (int64_t)H * 64, 0, &no))
        return RT_TTS_BAD("TTS_CODEC_ATTN: size overflow");
    RtTtsArg qkv, out;
    if (!rt_tts_slot(st, a[0], DT_F32, false, nq, &qkv) || !rt_tts_slot(st, a[1], DT_F32, false, no, &out) ||
        rt_tts_overlap(&qkv, &out))
        return RT_TTS_BAD("TTS_CODEC_ATTN: slot dtype/size/aliasing mismatch");
    void *params[] = {&qkv.p, &out.p, &T, &H, &win, &scale};
    const RtTtsArg *ops[] = {&qkv, &out};
    return rt_tts_launch(st, RT_TTS_FN_CODEC_ATTN, rt_tts_blocks((uint64_t)T * (uint64_t)H, 4u), 1u, 128u, params, ops, 2,
                         errcode, errbuf, errsz);
}

/* TTS_SCALE_ADD x y s n D: x += s[i % D] * y (s optional) */
static int rt_tts_scale_add(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    int64_t n = 0;
    int D = 0;
    if (!rt_parse_i64(a[3], &n) || !rt_parse_int(a[4], &D) || n < 1 || D < 1) return RT_TTS_BAD("TTS_SCALE_ADD: bad n/D");
    RtTtsArg x, y, s;
    if (!rt_tts_slot(st, a[0], DT_F32, false, n, &x) || !rt_tts_slot(st, a[1], DT_F32, false, n, &y) ||
        !rt_tts_slot(st, a[2], DT_F32, true, D, &s) || rt_tts_overlap(&x, &y) || rt_tts_overlap(&x, &s))
        return RT_TTS_BAD("TTS_SCALE_ADD: slot dtype/size/aliasing mismatch");
    uint64_t un = (uint64_t)n;
    void *params[] = {&x.p, &y.p, &s.p, &un, &D};
    const RtTtsArg *ops[] = {&x, &y, &s};
    return rt_tts_launch_1d(st, RT_TTS_FN_SCALE_ADD, un, params, ops, 3, errcode, errbuf, errsz);
}

/* TTS_DWCONV_LN x out T C w b lw lb */
static int rt_tts_dwconv_ln(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    int T = 0, C = 0;
    if (!rt_parse_int(a[2], &T) || !rt_parse_int(a[3], &C) || T < 1 || C < 1 || C > 2048)
        return RT_TTS_BAD("TTS_DWCONV_LN: need T>=1, 1<=C<=2048");
    int64_t n;
    if (!rt_tts_mad(T, C, 0, &n)) return RT_TTS_BAD("TTS_DWCONV_LN: size overflow");
    RtTtsArg x, out, w, b, lw, lb;
    if (!rt_tts_slot(st, a[0], DT_F32, false, n, &x) || !rt_tts_slot(st, a[1], DT_F32, false, n, &out) ||
        !rt_tts_slot(st, a[4], DT_F32, false, (int64_t)C * 7, &w) || !rt_tts_slot(st, a[5], DT_F32, false, C, &b) ||
        !rt_tts_slot(st, a[6], DT_F32, false, C, &lw) || !rt_tts_slot(st, a[7], DT_F32, false, C, &lb) ||
        rt_tts_overlap(&out, &x) || rt_tts_overlap(&out, &w) || rt_tts_overlap(&out, &b) || rt_tts_overlap(&out, &lw) ||
        rt_tts_overlap(&out, &lb))
        return RT_TTS_BAD("TTS_DWCONV_LN: slot dtype/size/aliasing mismatch");
    void *params[] = {&x.p, &out.p, &T, &C, &w.p, &b.p, &lw.p, &lb.p};
    const RtTtsArg *ops[] = {&x, &out, &w, &b, &lw, &lb};
    return rt_tts_launch(st, RT_TTS_FN_DWCONV_LN, (unsigned)T, 1u, 512u, params, ops, 6, errcode, errbuf, errsz);
}

/* TTS_FINAL_CONV x pcm T C w b a ib */
static int rt_tts_final_conv(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    int T = 0, C = 0;
    if (!rt_parse_int(a[2], &T) || !rt_parse_int(a[3], &C) || T < 1 || C < 1) return RT_TTS_BAD("TTS_FINAL_CONV: bad dims");
    int64_t n;
    if (!rt_tts_mad(T, C, 0, &n)) return RT_TTS_BAD("TTS_FINAL_CONV: size overflow");
    RtTtsArg x, pcm, w, b, al, ib;
    if (!rt_tts_slot(st, a[0], DT_F32, false, n, &x) || !rt_tts_slot(st, a[1], DT_F32, false, T, &pcm) ||
        !rt_tts_slot(st, a[4], DT_F32, false, (int64_t)C * 7, &w) || !rt_tts_slot(st, a[5], DT_F32, false, 1, &b) ||
        !rt_tts_slot(st, a[6], DT_F32, false, C, &al) || !rt_tts_slot(st, a[7], DT_F32, false, C, &ib) ||
        rt_tts_overlap(&pcm, &x) || rt_tts_overlap(&pcm, &w) || rt_tts_overlap(&pcm, &b) || rt_tts_overlap(&pcm, &al) ||
        rt_tts_overlap(&pcm, &ib))
        return RT_TTS_BAD("TTS_FINAL_CONV: slot dtype/size/aliasing mismatch");
    void *params[] = {&x.p, &pcm.p, &T, &C, &w.p, &b.p, &al.p, &ib.p};
    const RtTtsArg *ops[] = {&x, &pcm, &w, &b, &al, &ib};
    return rt_tts_launch(st, RT_TTS_FN_FINAL_CONV, rt_tts_blocks((uint64_t)T, 8u), 1u, 256u, params, ops, 6,
                         errcode, errbuf, errsz);
}

/* TTS_RESAMPLE in out n_in n_out h */
static int rt_tts_resample(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    int ni = 0, no = 0;
    if (!rt_parse_int(a[2], &ni) || !rt_parse_int(a[3], &no) || ni < 1 || no < 1 || (int64_t)no * 3 > (int64_t)ni * 2 + 3)
        return RT_TTS_BAD("TTS_RESAMPLE: need n_out <= ceil(2 n_in / 3)");
    RtTtsArg in, out, h;
    if (!rt_tts_slot(st, a[0], DT_F32, false, ni, &in) || !rt_tts_slot(st, a[1], DT_F32, false, no, &out) ||
        !rt_tts_slot(st, a[4], DT_F32, false, 128, &h) || rt_tts_overlap(&in, &out) || rt_tts_overlap(&out, &h))
        return RT_TTS_BAD("TTS_RESAMPLE: slot dtype/size/aliasing mismatch");
    void *params[] = {&in.p, &out.p, &ni, &no, &h.p};
    const RtTtsArg *ops[] = {&in, &out, &h};
    return rt_tts_launch_1d(st, RT_TTS_FN_RESAMPLE, (uint64_t)no, params, ops, 3, errcode, errbuf, errsz);
}

/* ----------------------------- device verbs: weight prep ----------------------------- */

/* TTS_CONV_WPREP w o Co Ci K | TTS_TCONV_WPREP w b o ob Ci Co s taps */
static int rt_tts_wprep(RtState *st, char **a, bool tconv, char *errcode, char *errbuf, size_t errsz) {
    int d[4] = {0, 0, 0, 1};
    if (!rt_tts_ints(a + (tconv ? 4 : 2), tconv ? 4 : 3, d)) return RT_TTS_BAD("wprep: parse error");
    int64_t n;
    if (tconv) {
        int Ci = d[0], Co = d[1], s = d[2], taps = d[3];
        int64_t nb;
        if (Ci < 1 || Co < 1 || s < 1 || s > 64 || taps < 1 || taps > 2 || !rt_tts_mad((int64_t)Ci * Co, (int64_t)s * taps, 0, &n) ||
            !rt_tts_mad(s, Co, 0, &nb))
            return RT_TTS_BAD("TTS_TCONV_WPREP: bad dims");
        RtTtsArg w, b, o, ob;
        if (!rt_tts_slot(st, a[0], DT_F32, false, n, &w) || !rt_tts_slot(st, a[1], DT_F32, false, Co, &b) ||
            !rt_tts_slot(st, a[2], DT_F32, false, n, &o) || !rt_tts_slot(st, a[3], DT_F32, false, nb, &ob) ||
            rt_tts_overlap(&o, &w) || rt_tts_overlap(&o, &b) || rt_tts_overlap(&ob, &w) || rt_tts_overlap(&ob, &b) ||
            rt_tts_overlap(&o, &ob))
            return RT_TTS_BAD("TTS_TCONV_WPREP: slot dtype/size/aliasing mismatch");
        void *params[] = {&w.p, &b.p, &o.p, &ob.p, &Ci, &Co, &s, &taps};
        const RtTtsArg *ops[] = {&w, &b, &o, &ob};
        return rt_tts_launch_1d(st, RT_TTS_FN_TCONV_WPREP, (uint64_t)(n > nb ? n : nb), params, ops, 4, errcode, errbuf, errsz);
    }
    int Co = d[0], Ci = d[1], K = d[2];
    if (Co < 1 || Ci < 1 || K < 1 || K > 64 || !rt_tts_mad((int64_t)Co * Ci, K, 0, &n)) return RT_TTS_BAD("TTS_CONV_WPREP: bad dims");
    RtTtsArg w, o;
    if (!rt_tts_slot(st, a[0], DT_F32, false, n, &w) || !rt_tts_slot(st, a[1], DT_F32, false, n, &o) || rt_tts_overlap(&o, &w))
        return RT_TTS_BAD("TTS_CONV_WPREP: slot dtype/size/aliasing mismatch");
    void *params[] = {&w.p, &o.p, &Co, &Ci, &K};
    const RtTtsArg *ops[] = {&w, &o};
    return rt_tts_launch_1d(st, RT_TTS_FN_CONV_WPREP, (uint64_t)n, params, ops, 2, errcode, errbuf, errsz);
}

/* TTS_CB_NORM sum usage cb rows D eps */
static int rt_tts_cb_norm(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    int rows = 0, D = 0;
    float eps = 0.0f;
    int64_t n;
    if (!rt_parse_int(a[3], &rows) || !rt_parse_int(a[4], &D) || !rt_tts_f32(a[5], &eps) || rows < 1 || D < 1 ||
        !(eps > 0.0f) || !rt_tts_mad(rows, D, 0, &n))
        return RT_TTS_BAD("TTS_CB_NORM: bad dims");
    RtTtsArg sum, use, cb;
    if (!rt_tts_slot(st, a[0], DT_F32, false, n, &sum) || !rt_tts_slot(st, a[1], DT_F32, false, rows, &use) ||
        !rt_tts_slot(st, a[2], DT_F32, false, n, &cb) || rt_tts_overlap(&cb, &sum) || rt_tts_overlap(&cb, &use))
        return RT_TTS_BAD("TTS_CB_NORM: slot dtype/size/aliasing mismatch");
    void *params[] = {&sum.p, &use.p, &cb.p, &rows, &D, &eps};
    const RtTtsArg *ops[] = {&sum, &use, &cb};
    return rt_tts_launch_1d(st, RT_TTS_FN_CB_NORM, (uint64_t)n, params, ops, 3, errcode, errbuf, errsz);
}

/* TTS_SNAKE_PREP alpha beta a ib C */
static int rt_tts_snake_prep(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    int C = 0;
    if (!rt_parse_int(a[4], &C) || C < 1) return RT_TTS_BAD("TTS_SNAKE_PREP: bad C");
    RtTtsArg al, be, ao, io;
    if (!rt_tts_slot(st, a[0], DT_F32, false, C, &al) || !rt_tts_slot(st, a[1], DT_F32, false, C, &be) ||
        !rt_tts_slot(st, a[2], DT_F32, false, C, &ao) || !rt_tts_slot(st, a[3], DT_F32, false, C, &io) ||
        rt_tts_overlap(&ao, &al) || rt_tts_overlap(&ao, &be) || rt_tts_overlap(&io, &al) || rt_tts_overlap(&io, &be) ||
        rt_tts_overlap(&ao, &io))
        return RT_TTS_BAD("TTS_SNAKE_PREP: slot dtype/size/aliasing mismatch");
    void *params[] = {&al.p, &be.p, &ao.p, &io.p, &C};
    const RtTtsArg *ops[] = {&al, &be, &ao, &io};
    return rt_tts_launch_1d(st, RT_TTS_FN_SNAKE_PREP, (uint64_t)C, params, ops, 4, errcode, errbuf, errsz);
}

/* TTS_COPY_COLS src src_off dst rows cols dst_ld off: dst[r * dst_ld + off + c] = src[src_off + r * cols + c] */
static int rt_tts_copy_cols(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    int d[4], soff = 0;
    int64_t ns, nd;
    if (!rt_parse_int(a[1], &soff) || !rt_tts_ints(a + 3, 4, d) || soff < 0 || d[0] < 1 || d[1] < 1 || d[3] < 0 ||
        (int64_t)d[2] < (int64_t)d[3] + (int64_t)d[1] || !rt_tts_mad(d[0], d[1], soff, &ns) ||
        !rt_tts_mad(d[0] - 1, d[2], (int64_t)d[3] + (int64_t)d[1], &nd))
        return RT_TTS_BAD("TTS_COPY_COLS: need rows,cols>=1, src_off>=0, off>=0, dst_ld>=off+cols");
    RtTtsArg src, dst;
    if (!rt_tts_slot(st, a[0], DT_F32, false, ns, &src) || !rt_tts_slot(st, a[2], DT_F32, false, nd, &dst) ||
        rt_tts_overlap(&src, &dst))
        return RT_TTS_BAD("TTS_COPY_COLS: slot dtype/size/aliasing mismatch");
    CUdeviceptr ps = src.p + (CUdeviceptr)((uint64_t)(uint32_t)soff * 4u);
    void *params[] = {&ps, &dst.p, &d[0], &d[1], &d[2], &d[3]};
    const RtTtsArg *ops[] = {&src, &dst};
    return rt_tts_launch_1d(st, RT_TTS_FN_COPY_COLS, (uint64_t)d[0] * (uint64_t)d[1], params, ops, 2, errcode, errbuf, errsz);
}

/* TTS_BF16_TO_F32 src dst n */
static int rt_tts_cast(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    int64_t n = 0;
    if (!rt_parse_i64(a[2], &n) || n < 1) return RT_TTS_BAD("TTS_BF16_TO_F32: bad n");
    RtTtsArg src, dst;
    if (!rt_tts_slot(st, a[0], DT_BF16, false, n, &src) || !rt_tts_slot(st, a[1], DT_F32, false, n, &dst) ||
        rt_tts_overlap(&src, &dst))
        return RT_TTS_BAD("TTS_BF16_TO_F32: slot dtype/size/aliasing mismatch");
    uint64_t un = (uint64_t)n;
    void *params[] = {&src.p, &dst.p, &un};
    const RtTtsArg *ops[] = {&src, &dst};
    return rt_tts_launch_1d(st, RT_TTS_FN_BF16_TO_F32, un, params, ops, 2, errcode, errbuf, errsz);
}


/* ----------------------------- persistent frame megakernel (B = 1) ----------------------------- */

typedef struct {
    int td, tf, tnh, tl, tv;
    int cd, cf, cnh, cl, cv;
    int max_ctx, max_frames, top_k, eos, sup_lo, sup_hi, min_new, nblk;
    uint32_t seed;
    float temp, cp_temp, rep, eps, scale;
} RtTtsMegaArgs;

enum {
    RT_TTS_MT_TH = 0, RT_TTS_MT_PAST, RT_TTS_MT_TQKV, RT_TTS_MT_TATT, RT_TTS_MT_TSW, RT_TTS_MT_TLG, RT_TTS_MT_CH,
    RT_TTS_MT_CQKV, RT_TTS_MT_CATT, RT_TTS_MT_CSW, RT_TTS_MT_CLG, RT_TTS_MT_FCODES, RT_TTS_MT_HIST, RT_TTS_MT_SEEN,
    RT_TTS_MT_CTL, RT_TTS_MT_POS, RT_TTS_MT_TCOS, RT_TTS_MT_TSIN, RT_TTS_MT_CCOS, RT_TTS_MT_CSIN, RT_TTS_MT_BAR,
    RT_TTS_MT_TNORM, RT_TTS_MT_THEAD, RT_TTS_MT_TCEMB, RT_TTS_MT_TPAD, RT_TTS_MT_CEMB, RT_TTS_MT_CMTP, RT_TTS_MT_CMTPB,
    RT_TTS_MT_CNORM, RT_TTS_MT_CHEAD, RT_TTS_MT_FIXED = RT_TTS_MT_CHEAD + 15
};

/* Registry for table slot `tab` (reusing entries whose table slot is gone); NULL when full. */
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
    memset(free_e, 0, sizeof(*free_e));
    free_e->tab = tab;
    return free_e;
}

/* TTS_MEGA_TABLE tab off h0 [h1 ..]: records handles at table index off.. and writes their device pointers. */
static int rt_tts_mega_table(RtState *st, char **a, int na, char *errcode, char *errbuf, size_t errsz) {
    int off = 0, nh = na - 2;
    uint64_t th = 0;
    if (st->cu.is_capturing) return rt_tts_err(errcode, "ERR_CAPTURE", errbuf, errsz, "TTS_MEGA_TABLE outside capture");
    if (!rt_parse_u64(a[0], &th) || !rt_parse_int(a[1], &off) || nh < 1 || off < 0 ||
        (int64_t)off + (int64_t)nh > (int64_t)RT_TTS_MEGA_MAX)
        return RT_TTS_BAD("TTS_MEGA_TABLE expects tab off h0 [h1 ..] with off + n <= %d", RT_TTS_MEGA_MAX);
    RtTtsArg tab;
    if (!rt_tts_slot(st, a[0], DT_U64, false, (int64_t)off + nh, &tab)) return RT_TTS_BAD("TTS_MEGA_TABLE: bad u64 table slot");
    RtTtsMegaReg *r = rt_tts_mega_reg(st, th, true);
    if (!r) return rt_tts_err(errcode, "ERR_OOM", errbuf, errsz, "TTS_MEGA_TABLE: registry full");
    uint64_t ptrs[RT_TTS_MEGA_MAX];
    for (int i = 0; i < nh; ++i) {
        uint64_t h = 0;
        RtSlot *s = NULL;
        if (!rt_parse_u64(a[2 + i], &h) || h == th || !(s = rt_lookup_handle(st, h)) || !s->is_cuda)
            return RT_TTS_BAD("TTS_MEGA_TABLE: entry %d is not a live device slot", off + i);
        r->h[off + i] = h;
        r->p[off + i] = s->dev_ptr;
        ptrs[i] = (uint64_t)s->dev_ptr;
    }
    if (off + nh > r->n) r->n = off + nh;
    CUresult cr = st->cu.cuMemcpyHtoD_v2(tab.p + (CUdeviceptr)((uint64_t)(uint32_t)off * 8u), ptrs, (size_t)nh * 8u);
    return cr == CUDA_SUCCESS ? 1 : rt_tts_err(errcode, "ERR_CUDA", errbuf, errsz, "TTS_MEGA_TABLE upload failed: %d", (int)cr);
}

/* Required dtype / minimum element count of table entry i (0 dtype = invalid index); w = writable. */
static RtDtype rt_tts_mega_role(const RtTtsMegaArgs *A, int i, int64_t *need, bool *w) {
    const int64_t td = A->td, tf = A->tf, cd = A->cd, cf = A->cf, tv = A->tv, cv = A->cv, mc = A->max_ctx;
    const int64_t tq = 128LL * A->tnh, cq = 128LL * A->cnh, tkv = 128LL * (A->tnh / 2), ckv = 128LL * (A->cnh / 2);
    const int64_t tkvb = RT_TTS_MT_FIXED, ckvb = tkvb + 2LL * A->tl, twb = ckvb + 2LL * A->cl, cwb = twb + 8LL * A->tl;
    *w = false;
    if (i >= RT_TTS_MT_CHEAD && i < RT_TTS_MT_FIXED) { *need = cv * cd; return DT_BF16; }
    if (i < RT_TTS_MT_CHEAD) {
        const int64_t sz[RT_TTS_MT_CHEAD] = {td, td, tq + 2 * tkv, tq, tf, tv, cd, cq + 2 * ckv, cq, cf, cv, 16,
                                             (int64_t)A->max_frames * 16, tv, 6, 1, mc * 64, mc * 64, 16 * 64, 16 * 64, 2,
                                             td, tv * td, tv * td, td, 15 * cv * td, cd * td, cd, cd};
        *need = sz[i];
        *w = i <= RT_TTS_MT_BAR && i != RT_TTS_MT_TCOS && i != RT_TTS_MT_TSIN && i != RT_TTS_MT_CCOS && i != RT_TTS_MT_CSIN;
        if (i >= RT_TTS_MT_FCODES && i <= RT_TTS_MT_POS) return DT_I32;
        if (i == RT_TTS_MT_BAR) return DT_U32;
        return DT_BF16;
    }
    if (i < ckvb) { *need = tkv * mc; *w = true; return DT_BF16; }
    if (i < twb) { *need = ckv * 16; *w = true; return DT_BF16; }
    bool talker = i < cwb;
    int64_t j = (i - (talker ? twb : cwb)) % 8, d = talker ? td : cd, f = talker ? tf : cf, q = talker ? tq : cq;
    int64_t kv = talker ? tkv : ckv;
    if (i >= cwb + 8LL * A->cl) return (RtDtype)0;
    const int64_t sz[8] = {d, (q + 2 * kv) * d, 128, 128, d * q, d, 2 * f * d, d * f};
    *need = sz[j];
    return DT_BF16;
}

/* TTS_MEGA tab td tf tnh tl tv cd cf cnh cl cv max_ctx max_frames top_k seed temp cp_temp rep eos sup_lo sup_hi
 * min_new eps scale: validates every registered entry against the model dims and launches one CTA per SM. */
static int rt_tts_mega(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtTtsMegaArgs A;
    int d[13];
    uint64_t th = 0, seed = 0;
    memset(&A, 0, sizeof(A));
    if (!rt_parse_u64(a[0], &th) || !rt_tts_ints(a + 1, 13, d) || !rt_parse_u64(a[14], &seed) || !rt_tts_f32(a[15], &A.temp) ||
        !rt_tts_f32(a[16], &A.cp_temp) || !rt_tts_f32(a[17], &A.rep) || !rt_parse_int(a[18], &A.eos) ||
        !rt_parse_int(a[19], &A.sup_lo) || !rt_parse_int(a[20], &A.sup_hi) || !rt_parse_int(a[21], &A.min_new) ||
        !rt_tts_f32(a[22], &A.eps) || !rt_tts_f32(a[23], &A.scale))
        return RT_TTS_BAD("TTS_MEGA: parse error");
    A.td = d[0]; A.tf = d[1]; A.tnh = d[2]; A.tl = d[3]; A.tv = d[4]; A.cd = d[5]; A.cf = d[6]; A.cnh = d[7];
    A.cl = d[8]; A.cv = d[9]; A.max_ctx = d[10]; A.max_frames = d[11]; A.top_k = d[12]; A.seed = (uint32_t)seed;
    if (A.tnh < 2 || A.tnh % 2 || A.cnh < 2 || A.cnh % 2 || A.tnh / 2 > 64 || A.cnh / 2 > 64 || A.tl < 1 || A.tl > 64 ||
        A.cl < 1 || A.cl > 16 || A.tv < 2 || A.tv > 4096 || A.cv < 2 || A.cv > 4096 || A.max_ctx < 16 || A.max_ctx > 2048 ||
        A.max_frames < 1 || A.top_k < 1 || seed > 0xffffffffull || A.temp < 0.0f || A.cp_temp < 0.0f || !(A.rep > 0.0f) ||
        A.eos < 0 || A.eos >= A.tv || A.sup_lo < 0 || A.sup_hi < A.sup_lo || A.sup_hi > A.tv || A.min_new < 0 ||
        !(A.eps > 0.0f) || !(A.scale > 0.0f))
        return RT_TTS_BAD("TTS_MEGA: dims/sampling parameters out of range");
    const int dims[6] = {A.td, A.tf, A.cd, A.cf, 128 * A.tnh, 128 * A.cnh};
    for (int i = 0; i < 6; ++i)
        if (dims[i] < 256 || dims[i] > 8192 || dims[i] % 256 != 0) return RT_TTS_BAD("TTS_MEGA: GEMV dims must be 256..8192, %%256");
    RtTtsMegaReg *r = rt_tts_mega_reg(st, th, false);
    const int total = RT_TTS_MT_FIXED + 2 * A.tl + 2 * A.cl + 8 * A.tl + 8 * A.cl;
    RtTtsArg tab;
    if (!r || r->n != total || total > RT_TTS_MEGA_MAX || !rt_tts_slot(st, a[0], DT_U64, false, total, &tab))
        return RT_TTS_BAD("TTS_MEGA: table not registered with exactly %d entries", total);
    RtSlot *sl[RT_TTS_MEGA_MAX];
    bool wr[RT_TTS_MEGA_MAX];
    for (int i = 0; i < total; ++i) {
        int64_t need = 0;
        RtDtype dt = rt_tts_mega_role(&A, i, &need, &wr[i]);
        sl[i] = rt_lookup_handle(st, r->h[i]);
        if (!dt || !sl[i] || !sl[i]->is_cuda || sl[i]->dtype != dt || sl[i]->numel < need || sl[i]->dev_ptr != r->p[i])
            return RT_TTS_BAD("TTS_MEGA: table entry %d has wrong dtype/size or was freed", i);
    }
    for (int i = 0; i < total; ++i) {
        if (!wr[i]) continue;
        uint64_t a0 = sl[i]->dev_ptr, a1 = a0 + sl[i]->nbytes;
        for (int k = 0; k < total; ++k) {
            uint64_t b0 = sl[k]->dev_ptr, b1 = b0 + sl[k]->nbytes;
            if (k != i && a0 < b1 && b0 < a1) return RT_TTS_BAD("TTS_MEGA: writable entry %d aliases entry %d", i, k);
        }
    }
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
    void *params[] = {&tab.p, &A};
    RtTtsState *ts = rt_tts_state(st, false);
    CUresult cr = st->cu.cuLaunchKernel(ts->fn[RT_TTS_FN_MEGA], (unsigned)nsm, 1u, 1u, 512u, 1u, 1u, 0u,
                                        st->cu.stream, params, NULL);
    if (cr != CUDA_SUCCESS) return rt_tts_err(errcode, "ERR_CUDA", errbuf, errsz, "tts_frame_mega launch failed: %d", (int)cr);
    st->cuda_launches++;
    return 1;
}

/* ----------------------------- dispatch ----------------------------- */

typedef struct {
    const char *verb;
    int nargs;  /* -1: variable (TTS_SET_I32) */
    int id;
} RtTtsVerb;

enum {
    RT_TTS_V_ZERO = 1, RT_TTS_V_SET_I32, RT_TTS_V_ROPE_TABLE, RT_TTS_V_TAPS, RT_TTS_V_WAV, RT_TTS_V_GEMV,
    RT_TTS_V_ATTN, RT_TTS_V_SAMPLE, RT_TTS_V_FRAME, RT_TTS_V_ADVANCE, RT_TTS_V_GATHER, RT_TTS_V_SILU,
    RT_TTS_V_ADD_ROWS, RT_TTS_V_ADD_RMSNORM, RT_TTS_V_SWIGLU, RT_TTS_V_RVQ, RT_TTS_V_IM2COL, RT_TTS_V_RMSNORM_F32,
    RT_TTS_V_ROPE_F32, RT_TTS_V_CODEC_ATTN, RT_TTS_V_SWIGLU_F32, RT_TTS_V_SCALE_ADD, RT_TTS_V_GELU, RT_TTS_V_DWCONV,
    RT_TTS_V_FINAL, RT_TTS_V_RESAMPLE, RT_TTS_V_CONV_WPREP, RT_TTS_V_TCONV_WPREP, RT_TTS_V_CB_NORM, RT_TTS_V_SNAKE,
    RT_TTS_V_COPY_COLS, RT_TTS_V_CAST, RT_TTS_V_MEGA_TABLE, RT_TTS_V_MEGA
};

static const RtTtsVerb k_rt_tts_verbs[] = {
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

/* TTS_ZERO slot: async memset of a whole device slot. */
static int rt_tts_zero(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    uint64_t h = 0;
    RtSlot *s = NULL;
    if (!rt_parse_u64(a[0], &h) || !(s = rt_lookup_handle(st, h)) || !s->is_cuda) return RT_TTS_BAD("TTS_ZERO expects slot");
    if (!rt_cuda_flash_capture_slots(st, &h, 1, errcode, errbuf, errsz)) return -1;
    if (s->nbytes == 0) return 1;
    CUresult r = st->cu.cuMemsetD8Async(s->dev_ptr, 0, s->nbytes, st->cu.stream);
    return r == CUDA_SUCCESS ? 1 : rt_tts_err(errcode, "ERR_CUDA", errbuf, errsz, "cuMemsetD8Async failed: %d", (int)r);
}

static int rt_tts_run_verb(RtState *st, int id, char **a, int na, char *errcode, char *errbuf, size_t errsz) {
    switch (id) {
        case RT_TTS_V_ZERO: return rt_tts_zero(st, a, errcode, errbuf, errsz);
        case RT_TTS_V_SET_I32: return rt_tts_set_i32(st, a, na, errcode, errbuf, errsz);
        case RT_TTS_V_ROPE_TABLE: return rt_tts_rope_table(st, a, errcode, errbuf, errsz);
        case RT_TTS_V_TAPS: return rt_tts_resample_taps(st, a, errcode, errbuf, errsz);
        case RT_TTS_V_WAV: return rt_tts_wav_save(st, a, errcode, errbuf, errsz);
        case RT_TTS_V_GEMV: return rt_tts_gemv(st, a, errcode, errbuf, errsz);
        case RT_TTS_V_ATTN: return rt_tts_attn(st, a, errcode, errbuf, errsz);
        case RT_TTS_V_SAMPLE: return rt_tts_sample(st, a, errcode, errbuf, errsz);
        case RT_TTS_V_FRAME: return rt_tts_frame_embed(st, a, errcode, errbuf, errsz);
        case RT_TTS_V_ADVANCE: return rt_tts_advance(st, a, errcode, errbuf, errsz);
        case RT_TTS_V_GATHER: return rt_tts_rows(st, a, false, errcode, errbuf, errsz);
        case RT_TTS_V_SILU: return rt_tts_act(st, a, false, errcode, errbuf, errsz);
        case RT_TTS_V_ADD_ROWS: return rt_tts_rows(st, a, true, errcode, errbuf, errsz);
        case RT_TTS_V_ADD_RMSNORM: return rt_tts_norm(st, a, false, errcode, errbuf, errsz);
        case RT_TTS_V_SWIGLU: return rt_tts_swiglu(st, a, false, errcode, errbuf, errsz);
        case RT_TTS_V_RVQ: return rt_tts_rvq(st, a, errcode, errbuf, errsz);
        case RT_TTS_V_IM2COL: return rt_tts_im2col(st, a, errcode, errbuf, errsz);
        case RT_TTS_V_RMSNORM_F32: return rt_tts_norm(st, a, true, errcode, errbuf, errsz);
        case RT_TTS_V_ROPE_F32: return rt_tts_rope_f32(st, a, errcode, errbuf, errsz);
        case RT_TTS_V_CODEC_ATTN: return rt_tts_codec_attn(st, a, errcode, errbuf, errsz);
        case RT_TTS_V_SWIGLU_F32: return rt_tts_swiglu(st, a, true, errcode, errbuf, errsz);
        case RT_TTS_V_SCALE_ADD: return rt_tts_scale_add(st, a, errcode, errbuf, errsz);
        case RT_TTS_V_GELU: return rt_tts_act(st, a, true, errcode, errbuf, errsz);
        case RT_TTS_V_DWCONV: return rt_tts_dwconv_ln(st, a, errcode, errbuf, errsz);
        case RT_TTS_V_FINAL: return rt_tts_final_conv(st, a, errcode, errbuf, errsz);
        case RT_TTS_V_RESAMPLE: return rt_tts_resample(st, a, errcode, errbuf, errsz);
        case RT_TTS_V_CONV_WPREP: return rt_tts_wprep(st, a, false, errcode, errbuf, errsz);
        case RT_TTS_V_TCONV_WPREP: return rt_tts_wprep(st, a, true, errcode, errbuf, errsz);
        case RT_TTS_V_CB_NORM: return rt_tts_cb_norm(st, a, errcode, errbuf, errsz);
        case RT_TTS_V_SNAKE: return rt_tts_snake_prep(st, a, errcode, errbuf, errsz);
        case RT_TTS_V_COPY_COLS: return rt_tts_copy_cols(st, a, errcode, errbuf, errsz);
        case RT_TTS_V_CAST: return rt_tts_cast(st, a, errcode, errbuf, errsz);
        case RT_TTS_V_MEGA_TABLE: return rt_tts_mega_table(st, a, na, errcode, errbuf, errsz);
        case RT_TTS_V_MEGA: return rt_tts_mega(st, a, errcode, errbuf, errsz);
        default: return rt_tts_err(errcode, "ERR_INTERNAL", errbuf, errsz, "unknown TTS verb id %d", id);
    }
}

static int rt_cuda_tts_try_dispatch(RtState *st, const char *verb, char **toks, int ntoks,
                                    char *payload, size_t psz, char *errcode, char *errbuf, size_t errsz) {
    (void)payload; (void)psz;
    if (strncmp(verb, "TTS_", 4) != 0) return 0;
    char **a = toks + 3;
    int na = ntoks - 3;
    if (strcmp(verb, "TTS_PREPARE") == 0) {
        if (na != 0) return rt_tts_err(errcode, "ERR_PARSE", errbuf, errsz, "TTS_PREPARE takes no args");
        return rt_tts_ensure_module(st, errcode, errbuf, errsz) ? 1 : -1;
    }
    for (size_t i = 0; i < sizeof(k_rt_tts_verbs) / sizeof(k_rt_tts_verbs[0]); ++i) {
        const RtTtsVerb *v = &k_rt_tts_verbs[i];
        if (strcmp(verb, v->verb) != 0) continue;
        if ((v->nargs >= 0 && na != v->nargs) || (v->nargs == -1 && (na < 3 || na > 18)) ||
            (v->nargs == -2 && (na < 3 || na > 240)))
            return rt_tts_err(errcode, "ERR_PARSE", errbuf, errsz, "%s: wrong argument count %d", verb, na);
        if (!rt_tts_ensure_module(st, errcode, errbuf, errsz)) return -1;
        return rt_tts_run_verb(st, v->id, a, na, errcode, errbuf, errsz);
    }
    return 0;
}

/* Session teardown: unloads the TTS PTX module and clears mega-table registry. */
static void rt_tts_shutdown(RtState *st) {
    RtTtsState *ts = st ? (RtTtsState *)st->tts_state : NULL;
    if (!ts) return;
    if (ts->mod && st->cu.loaded && st->cu.cuModuleUnload && !st->poisoned &&
        !st->cu.is_capturing && !st->cu.capture_stuck) {
        (void)st->cu.cuModuleUnload(ts->mod);
    } else if (ts->mod && (st->cu.is_capturing || st->cu.capture_stuck)) {
        (void)rt_cublas_defer_stuck_handle((void *)ts->mod);
    }
    free(ts);
    st->tts_state = NULL;
}

#undef RT_TTS_BAD

#endif /* ALIEN_ML_RT_CUDA_TTS_H */
