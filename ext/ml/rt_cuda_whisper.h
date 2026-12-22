#ifndef ALIEN_ML_RT_CUDA_WHISPER_H
#define ALIEN_ML_RT_CUDA_WHISPER_H

/* Whisper-Large-v3 Native FP16 Speech-to-Text CUDA kernels (Wave 5 Stream 10).
 * Pure-CPU RIFF/WAVE parsing and all 22 Whisper op validators/planners live in
 * freestanding Typed Alien-S leaves: ext/ml/kernels/rt_whisper_leaves.aln. */

#include <math.h>
#include <stdarg.h>
#include <stddef.h>
#include "rt_common.h"
#include "rt_path_guard.h"

#if defined(ALIEN_ML_HAVE_GENERATED_PTX) && !defined(ALIEN_ML_HAVE_W4B_LEAVES)
#error "ext/ml/rt_cuda_whisper.h requires -DALIEN_ML_HAVE_W4B_LEAVES + rt_whisper_leaves.o on PTX builds"
#endif

#ifdef ALIEN_ML_HAVE_GENERATED_PTX
#include "rt_cuda_whisper_ptx.h"
#endif

enum {
    RT_WH_FN_AUDIO_FRAME = 0,
    RT_WH_FN_DFT_POWER,
    RT_WH_FN_LOG_MEL_NORM,
    RT_WH_FN_CONV1D_WPREP,
    RT_WH_FN_IM2COL_CONV1,
    RT_WH_FN_GELU_IM2COL_S2,
    RT_WH_FN_GELU_EXACT_V4,
    RT_WH_FN_GELU_ADD_POS,
    RT_WH_FN_LAYERNORM_F16,
    RT_WH_FN_SPLIT_QKV_BHSD,
    RT_WH_FN_SPLIT_KV_BHSD,
    RT_WH_FN_BHSD_TO_BSD,
    RT_WH_FN_ENC_ATTN_F16,
    RT_WH_FN_DEC_EMBED_LN,
    RT_WH_FN_SELF_ATTN_D64,
    RT_WH_FN_CROSS_SPLITK_D64,
    RT_WH_FN_CROSS_REDUCE_D64,
    RT_WH_FN_F16_GEMV_M1,
    RT_WH_FN_F16_MMA_SMALLM,
    RT_WH_FN_ARGMAX_STEP,
    RT_WH_FN_CAST_F16_F32,
    RT_WH_FN_RANDN_F16,
    RT_WH_FN_POS_SET,
    RT_WH_FN_POS_ADVANCE,
    RT_WH_FN_COUNT
};

typedef struct {
    CUcontext owner_ctx;
    CUmodule mod;
    CUfunction fn[RT_WH_FN_COUNT];
} RtWhisperState;

#ifdef ALIEN_ML_HAVE_W4B_LEAVES
typedef struct {
    uint32_t present, dtype;
    int64_t numel;
    uint64_t dev_ptr, slot_ptr;
} W4bWhSlot;

typedef struct {
    uint32_t op, flags;
    int64_t p[5];
    uint64_t rsv0, rsv1;
    W4bWhSlot slots[8];
} W4bWhReq;

typedef struct {
    uint32_t fn_id, gx, gy, bx, aux0, aux1;
    uint64_t out_ptr, u64_arg, pad;
} W4bWhPlan;

typedef struct {
    uint32_t fmt_tag, nch, sr, bps, data_off, data_sz, frame_bytes, lim;
} W4bWhWavInfo;

_Static_assert(DT_F32 == 0 && DT_I32 == 2 && DT_F16 == 7, "W4bWh RtDtype enum pin");
_Static_assert(sizeof(W4bWhSlot) == 32 && offsetof(W4bWhSlot, dtype) == 4 && offsetof(W4bWhSlot, numel) == 8 &&
               offsetof(W4bWhSlot, dev_ptr) == 16 && offsetof(W4bWhSlot, slot_ptr) == 24, "W4bWhSlot layout pin");
_Static_assert(sizeof(W4bWhReq) == 320 && offsetof(W4bWhReq, flags) == 4 && offsetof(W4bWhReq, p) == 8 &&
               offsetof(W4bWhReq, slots) == 64, "W4bWhReq layout pin");
_Static_assert(sizeof(W4bWhPlan) == 48 && offsetof(W4bWhPlan, gx) == 4 && offsetof(W4bWhPlan, gy) == 8 &&
               offsetof(W4bWhPlan, bx) == 12 && offsetof(W4bWhPlan, aux0) == 16 && offsetof(W4bWhPlan, aux1) == 20 &&
               offsetof(W4bWhPlan, out_ptr) == 24 && offsetof(W4bWhPlan, u64_arg) == 32 &&
               offsetof(W4bWhPlan, pad) == 40, "W4bWhPlan layout pin");
_Static_assert(sizeof(W4bWhWavInfo) == 32 && offsetof(W4bWhWavInfo, nch) == 4 && offsetof(W4bWhWavInfo, sr) == 8 &&
               offsetof(W4bWhWavInfo, bps) == 12 && offsetof(W4bWhWavInfo, data_off) == 16 &&
               offsetof(W4bWhWavInfo, data_sz) == 20 && offsetof(W4bWhWavInfo, frame_bytes) == 24 &&
               offsetof(W4bWhWavInfo, lim) == 28, "W4bWhWavInfo layout pin");

extern int64_t w4b_wh_parse_wav(const uint8_t *raw, int64_t rlen, int64_t n_samples, uint8_t *info, int64_t ilen);
extern int64_t w4b_wh_plan_op(const uint8_t *req, int64_t rlen, uint8_t *out, int64_t olen);
#endif /* ALIEN_ML_HAVE_W4B_LEAVES */

static void rt_wh_shutdown(RtState *st) {
    RtWhisperState *ws = st ? (RtWhisperState *)st->wh_state : NULL;
    if (!ws) return;
    if (ws->mod && st->is_cuda && st->cu.loaded && !st->poisoned &&
        !st->cu.is_capturing && !st->cu.capture_stuck &&
        st->cu.cuModuleUnload && ws->owner_ctx == st->cu.ctx) {
        (void)st->cu.cuModuleUnload(ws->mod);
    } else if (ws->mod && (st->cu.is_capturing || st->cu.capture_stuck)) {
        (void)rt_cublas_defer_stuck_handle((void *)ws->mod);
    }
    free(ws);
    st->wh_state = NULL;
}

static int rt_wh_err(char *errcode, const char *code, char *errbuf, size_t errsz, const char *fmt, ...) {
    if (errcode) snprintf(errcode, 64, "%s", code);
    if (errbuf && errsz > 0) {
        va_list ap;
        va_start(ap, fmt);
        vsnprintf(errbuf, errsz, fmt, ap);
        va_end(ap);
    }
    return -1;
}

static bool rt_wh_ensure_module(RtState *st, char *errcode, char *errbuf, size_t errsz) {
    if (!st->is_cuda || !st->cu.loaded || st->cu.is_mock) {
        rt_wh_err(errcode, "ERR_NO_CUDA", errbuf, errsz, "Whisper kernels require a physical CUDA backend");
        return false;
    }
    RtWhisperState *ws = (RtWhisperState *)st->wh_state;
    if (ws && ws->mod && ws->owner_ctx == st->cu.ctx) return true;
    if (st->cu.is_capturing) {
        rt_wh_err(errcode, "ERR_CAPTURE", errbuf, errsz, "call WHISPER_PREPARE before CUDA Graph capture");
        return false;
    }
#ifndef ALIEN_ML_HAVE_GENERATED_PTX
    rt_wh_err(errcode, "ERR_NO_CUDA", errbuf, errsz, "Whisper built without generated PTX overlay");
    return false;
#else
    if (!ws) {
        ws = (RtWhisperState *)calloc(1, sizeof(*ws));
        if (!ws) { rt_wh_err(errcode, "ERR_OOM", errbuf, errsz, "Whisper state allocation failed"); return false; }
        st->wh_state = ws;
    }
    if (ws->mod && st->cu.cuModuleUnload && !st->poisoned) (void)st->cu.cuModuleUnload(ws->mod);
    memset(ws, 0, sizeof(*ws));
    CUresult r = st->cu.cuModuleLoadDataEx(&ws->mod, RT_WHISPER_PTX, 0, NULL, NULL);
    if (r != CUDA_SUCCESS || !ws->mod) {
        rt_wh_err(errcode, "ERR_CUDA", errbuf, errsz, "cuModuleLoadDataEx(whisper) failed: %d", (int)r);
        return false;
    }
    static const char *const k_names[RT_WH_FN_COUNT] = {
        "whisper_audio_frame", "whisper_dft_power", "whisper_log_mel_norm", "whisper_conv1d_wprep",
        "whisper_im2col_conv1", "whisper_gelu_im2col_s2", "whisper_gelu_exact_v4", "whisper_gelu_add_pos",
        "whisper_layernorm_f16", "whisper_split_qkv_bhsd", "whisper_split_kv_bhsd", "whisper_bhsd_to_bsd",
        "whisper_enc_attn_f16_d64", "whisper_dec_embed_ln", "whisper_self_attn_decode_d64",
        "whisper_cross_attn_splitk_d64", "whisper_cross_attn_reduce_d64", "whisper_f16_gemv_m1",
        "whisper_f16_mma_smallm", "whisper_argmax_step", "whisper_cast_f16_to_f32", "whisper_randn_f16",
        "whisper_pos_set", "whisper_pos_advance"
    };
    for (int i = 0; i < RT_WH_FN_COUNT; ++i) {
        r = st->cu.cuModuleGetFunction(&ws->fn[i], ws->mod, k_names[i]);
        if (r != CUDA_SUCCESS || !ws->fn[i]) {
            st->cu.cuModuleUnload(ws->mod);
            memset(ws, 0, sizeof(*ws));
            rt_wh_err(errcode, "ERR_CUDA", errbuf, errsz, "cuModuleGetFunction(%s) failed: %d", k_names[i], (int)r);
            return false;
        }
    }
    ws->owner_ctx = st->cu.ctx;
    return true;
#endif
}

static bool rt_wh_slot(RtState *st, const char *tok, bool opt, RtSlot **out, uint64_t *hout) {
    uint64_t h = 0;
    if (!rt_parse_u64(tok, &h)) return false;
    if (hout) *hout = h;
    if (h == 0) { if (!opt) return false; *out = NULL; return true; }
    RtSlot *s = rt_lookup_handle(st, h);
    if (!s || !s->is_cuda) return false;
    *out = s;
    return true;
}

#ifdef ALIEN_ML_HAVE_W4B_LEAVES
static int rt_wh_launch(RtState *st, int fn_id, unsigned gx, unsigned gy, unsigned bx,
                        void **params, const uint64_t *hs, int nh,
                        char *errcode, char *errbuf, size_t errsz) {
    if (nh > 0 && !rt_cuda_flash_capture_slots(st, hs, nh, errcode, errbuf, errsz)) return -1;
    RtWhisperState *ws = (RtWhisperState *)st->wh_state;
    CUresult r = st->cu.cuLaunchKernel(ws->fn[fn_id], gx, gy, 1u, bx, 1u, 1u, 0u, st->cu.stream, params, NULL);
    if (r != CUDA_SUCCESS)
        return rt_wh_err(errcode, "ERR_CUDA", errbuf, errsz, "whisper kernel %d launch failed: %d", fn_id, (int)r);
    st->cuda_launches++;
    return 1;
}
#endif /* ALIEN_ML_HAVE_W4B_LEAVES */

/* Host Slaney Mel filterbank + periodic-Hann DFT matrix upload: WHISPER_MEL_TABLES dft_out fb_out */
static int rt_wh_mel_tables(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    if (st->cu.is_capturing) return rt_wh_err(errcode, "ERR_CAPTURE", errbuf, errsz, "WHISPER_MEL_TABLES outside capture");
    RtSlot *sdft = NULL, *sfb = NULL;
    if (!rt_wh_slot(st, a[0], false, &sdft, NULL) || !rt_wh_slot(st, a[1], false, &sfb, NULL) ||
        sdft->dtype != DT_F32 || sfb->dtype != DT_F32 ||
        sdft->numel < (int64_t)402 * 400 || sfb->numel < (int64_t)128 * 201) {
        return rt_wh_err(errcode, "ERR_INVALID_ARG", errbuf, errsz, "WHISPER_MEL_TABLES expects f32 dft[402*400] fb[128*201]");
    }
    float *dft = (float *)malloc(sizeof(float) * 402u * 400u);
    float *fb = (float *)calloc(128u * 201u, sizeof(float));
    if (!dft || !fb) { free(dft); free(fb); return rt_wh_err(errcode, "ERR_OOM", errbuf, errsz, "WHISPER_MEL_TABLES host alloc failed"); }
    const double two_pi = 6.283185307179586476925286766559;
    double hann[400];
    for (int n = 0; n < 400; ++n) hann[n] = 0.5 * (1.0 - cos(two_pi * (double)n / 400.0));
    for (int k = 0; k < 201; ++k) {
        for (int n = 0; n < 400; ++n) {
            double ang = two_pi * (double)k * (double)n / 400.0;
            dft[(size_t)k * 400u + (size_t)n] = (float)(hann[n] * cos(ang));
            dft[(size_t)(201 + k) * 400u + (size_t)n] = (float)(-hann[n] * sin(ang));
        }
    }
    const double f_sp = 200.0 / 3.0, min_log_hz = 1000.0, min_log_mel = min_log_hz / f_sp, logstep = log(6.4) / 27.0;
    double m_max = min_log_mel + log(8000.0 / min_log_hz) / logstep, hz_pts[130];
    for (int i = 0; i < 130; ++i) {
        double m = m_max * (double)i / 129.0;
        hz_pts[i] = m < min_log_mel ? f_sp * m : min_log_hz * exp(logstep * (m - min_log_mel));
    }
    for (int m = 0; m < 128; ++m) {
        double f_lo = hz_pts[m], f_mid = hz_pts[m + 1], f_hi = hz_pts[m + 2], enorm = 2.0 / (f_hi - f_lo);
        for (int k = 0; k < 201; ++k) {
            double ff = 8000.0 * (double)k / 200.0;
            double lo = (ff - f_lo) / (f_mid - f_lo), hi = (f_hi - ff) / (f_hi - f_mid), v = lo < hi ? lo : hi;
            fb[(size_t)m * 201u + (size_t)k] = (float)((v > 0.0 ? v : 0.0) * enorm);
        }
    }
    CUresult r1 = st->cu.cuMemcpyHtoD_v2(sdft->dev_ptr, dft, sizeof(float) * 402u * 400u);
    CUresult r2 = st->cu.cuMemcpyHtoD_v2(sfb->dev_ptr, fb, sizeof(float) * 128u * 201u);
    free(dft); free(fb);
    return (r1 == CUDA_SUCCESS && r2 == CUDA_SUCCESS) ? 1 : rt_wh_err(errcode, "ERR_CUDA", errbuf, errsz, "WHISPER_MEL_TABLES upload failed");
}

/* Host WAV loader (PCM16/PCM32/IEEE-F32 16kHz -> padded/truncated F32 on GPU). */
static int rt_wh_wav_load(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
#ifndef ALIEN_ML_HAVE_W4B_LEAVES
    (void)st; (void)a;
    return rt_wh_err(errcode, "ERR_NO_CUDA", errbuf, errsz, "Whisper requires -DALIEN_ML_HAVE_W4B_LEAVES");
#else
    if (st->cu.is_capturing) return rt_wh_err(errcode, "ERR_CAPTURE", errbuf, errsz, "WHISPER_WAV_LOAD_F32 outside capture");
    RtSlot *dst = NULL;
    int clip_idx = 0, n_samples = 0;
    W4bWhReq req = {0};
    W4bWhPlan pl = {0};
    if (!rt_wh_slot(st, a[1], false, &dst, NULL) || !rt_parse_int(a[2], &clip_idx) || !rt_parse_int(a[3], &n_samples))
        return rt_wh_err(errcode, "ERR_INVALID_ARG", errbuf, errsz, "WHISPER_WAV_LOAD_F32 expects path dst clip_idx n_samples");
    req.op = 22u; req.p[0] = clip_idx; req.p[1] = n_samples;
    req.slots[0] = (W4bWhSlot){ 1u, (uint32_t)dst->dtype, dst->numel, (uint64_t)dst->dev_ptr, (uint64_t)(uintptr_t)dst };
    if (w4b_wh_plan_op((const uint8_t *)&req, (int64_t)sizeof(req), (uint8_t *)&pl, (int64_t)sizeof(pl)) < 0)
        return rt_wh_err(errcode, "ERR_INVALID_ARG", errbuf, errsz, "WHISPER_WAV_LOAD_F32 expects path dst clip_idx n_samples");
    RtPathRef ref;
    const char *pcode = NULL, *pmsg = NULL;
    if (!rt_pg_resolve(st, a[0], false, &ref, &pcode, &pmsg))
        return rt_wh_err(errcode, pcode ? pcode : "ERR_ACCESS", errbuf, errsz, "%s", pmsg ? pmsg : "path denied");
    int fd = rt_pg_open_read(&ref);
    rt_pg_release(&ref);
    if (fd < 0) return rt_wh_err(errcode, "ERR_IO", errbuf, errsz, "%s", RT_PG_MSG_OPEN);
    struct stat sb;
    if (fstat(fd, &sb) != 0 || !S_ISREG(sb.st_mode)) {
        close(fd); return rt_wh_err(errcode, "ERR_INVALID_ARG", errbuf, errsz, "wav path is not a regular file");
    }
    FILE *fp = fdopen(fd, "rb");
    if (!fp) { close(fd); return rt_wh_err(errcode, "ERR_IO", errbuf, errsz, "fdopen failed"); }
    if (fseek(fp, 0, SEEK_END) != 0) { fclose(fp); return rt_wh_err(errcode, "ERR_IO", errbuf, errsz, "wav seek failed"); }
    long fsz = ftell(fp);
    if (fsz < 44 || fsz > 256L * 1024L * 1024L || fseek(fp, 0, SEEK_SET) != 0) {
        fclose(fp); return rt_wh_err(errcode, "ERR_INVALID_ARG", errbuf, errsz, "invalid wav size");
    }
    uint8_t *raw = (uint8_t *)malloc((size_t)fsz);
    if (!raw || fread(raw, 1, (size_t)fsz, fp) != (size_t)fsz) {
        free(raw); fclose(fp); return rt_wh_err(errcode, "ERR_IO", errbuf, errsz, "wav read failed");
    }
    fclose(fp);
    W4bWhWavInfo wi = {0};
    int64_t wrc = w4b_wh_parse_wav(raw, (int64_t)fsz, (int64_t)n_samples, (uint8_t *)&wi, (int64_t)sizeof(wi));
    if (wrc == -1) { free(raw); return rt_wh_err(errcode, "ERR_INVALID_ARG", errbuf, errsz, "not a RIFF/WAVE file"); }
    if (wrc < 0) {
        free(raw);
        return rt_wh_err(errcode, "ERR_INVALID_ARG", errbuf, errsz,
                         "unsupported wav (need 16kHz PCM16/PCM32/F32, got tag=%u sr=%u bps=%u)",
                         (unsigned)wi.fmt_tag, (unsigned)wi.sr, (unsigned)wi.bps);
    }
    float *buf = (float *)calloc((size_t)n_samples, sizeof(float));
    if (!buf) { free(raw); return rt_wh_err(errcode, "ERR_OOM", errbuf, errsz, "wav f32 alloc failed"); }
    const uint8_t *dp = raw + wi.data_off;
    size_t step_c = (size_t)(wi.bps / 8u);
    for (size_t i = 0; i < (size_t)wi.lim; ++i) {
        double acc = 0.0;
        for (uint32_t c = 0; c < wi.nch; ++c) {
            const uint8_t *p = dp + i * (size_t)wi.frame_bytes + (size_t)c * step_c;
            if (wi.fmt_tag == 1u && wi.bps == 16u) { int16_t s16 = 0; memcpy(&s16, p, 2); acc += (double)s16 / 32768.0; }
            else if (wi.fmt_tag == 1u && wi.bps == 32u) { int32_t s32 = 0; memcpy(&s32, p, 4); acc += (double)s32 / 2147483648.0; }
            else { float sf = 0.0f; memcpy(&sf, p, 4u); acc += isfinite(sf) ? (double)sf : 0.0; }
        }
        buf[i] = (float)(acc / (double)wi.nch);
    }
    free(raw);
    CUresult r = st->cu.cuMemcpyHtoD_v2((CUdeviceptr)pl.out_ptr, buf, (size_t)n_samples * sizeof(float));
    free(buf);
    if (r != CUDA_SUCCESS) return rt_wh_err(errcode, "ERR_CUDA", errbuf, errsz, "wav upload failed: %d", (int)r);
    return 1;
#endif
}

RT_NOINLINE static int rt_cuda_whisper_try_dispatch(RtState *st, const char *verb, char **toks, int ntoks,
                                                    char *payload, size_t psz,
                                                    char *errcode, char *errbuf, size_t errsz) {
    (void)payload; (void)psz;
    if (strncmp(verb, "WHISPER_", 8) != 0) return 0;
    char **a = toks + 3;
    int na = ntoks - 3;
    if (strcmp(verb, "WHISPER_PREPARE") == 0)
        return (na == 0) ? (rt_wh_ensure_module(st, errcode, errbuf, errsz) ? 1 : -1)
                         : rt_wh_err(errcode, "ERR_PARSE", errbuf, errsz, "WHISPER_PREPARE takes no args");
    if (strcmp(verb, "WHISPER_ZERO") == 0) {
        RtSlot *dst = NULL;
        uint64_t hs[1];
        if (na != 1 || !rt_wh_slot(st, a[0], false, &dst, &hs[0]))
            return rt_wh_err(errcode, "ERR_INVALID_ARG", errbuf, errsz, "WHISPER_ZERO expects slot");
        if (!rt_cuda_flash_capture_slots(st, hs, 1, errcode, errbuf, errsz)) return -1;
        size_t nb = dst->numel > 0 ? (size_t)dst->numel * rt_dtype_size(dst->dtype) : 0u;
        if (nb == 0u) return 1;
        CUresult r = st->cu.cuMemsetD8Async(dst->dev_ptr, 0, nb, st->cu.stream);
        return (r == CUDA_SUCCESS) ? 1 : rt_wh_err(errcode, "ERR_CUDA", errbuf, errsz, "cuMemsetD8Async failed: %d", (int)r);
    }
    if (strcmp(verb, "WHISPER_MEL_TABLES") == 0)
        return (na == 2) ? rt_wh_mel_tables(st, a, errcode, errbuf, errsz)
                         : rt_wh_err(errcode, "ERR_PARSE", errbuf, errsz, "WHISPER_MEL_TABLES expects dft_out fb_out");
    if (strcmp(verb, "WHISPER_WAV_LOAD_F32") == 0)
        return (na == 4) ? rt_wh_wav_load(st, a, errcode, errbuf, errsz)
                         : rt_wh_err(errcode, "ERR_PARSE", errbuf, errsz, "WHISPER_WAV_LOAD_F32 expects path dst clip_idx n_samples");
    if (!rt_wh_ensure_module(st, errcode, errbuf, errsz)) return -1;
#ifndef ALIEN_ML_HAVE_W4B_LEAVES
    return rt_wh_err(errcode, "ERR_NO_CUDA", errbuf, errsz, "Whisper requires -DALIEN_ML_HAVE_W4B_LEAVES");
#else
    static const struct { const char *name; uint8_t op, na_lo, na_hi, nsl, opt, ni, i64_p, nf, f_nn; } tab[] = {
        {"WHISPER_AUDIO_FRAME", 1, 5, 5, 2, 0, 3, 0, 0, 0},
        {"WHISPER_DFT_POWER", 2, 3, 3, 2, 0, 1, 0, 0, 0},
        {"WHISPER_LOG_MEL_NORM", 3, 5, 6, 2, 0, 3, 0, 0, 0},
        {"WHISPER_CONV1D_WPREP", 4, 5, 5, 2, 0, 3, 0, 0, 0},
        {"WHISPER_IM2COL_CONV1", 5, 5, 5, 2, 0, 3, 0, 0, 0},
        {"WHISPER_GELU_IM2COL_S2", 6, 5, 5, 2, 0, 3, 0, 0, 0},
        {"WHISPER_GELU_EXACT", 7, 3, 3, 2, 0, 1, 1, 0, 0},
        {"WHISPER_GELU_ADD_POS", 8, 6, 6, 3, 0, 3, 0, 0, 0},
        {"WHISPER_LAYERNORM_F16", 9, 10, 10, 7, 38, 2, 0, 1, 1},
        {"WHISPER_SPLIT_QKV_BHSD", 10, 8, 8, 4, 0, 4, 0, 0, 0},
        {"WHISPER_SPLIT_KV_BHSD", 11, 7, 7, 3, 0, 4, 0, 0, 0},
        {"WHISPER_BHSD_TO_BSD", 12, 6, 6, 2, 0, 4, 0, 0, 0},
        {"WHISPER_ENC_ATTN_F16", 13, 9, 9, 4, 0, 4, 0, 1, 0},
        {"WHISPER_DEC_EMBED_LN", 14, 13, 13, 8, 0, 4, 0, 1, 1},
        {"WHISPER_SELF_ATTN_DECODE", 15, 10, 10, 5, 0, 4, 0, 1, 0},
        {"WHISPER_CROSS_ATTN_DECODE", 16, 11, 11, 5, 16, 5, 0, 1, 0},
        {"WHISPER_F16_GEMM_SMALLM", 17, 8, 8, 4, 4, 4, 0, 0, 0},
        {"WHISPER_ARGMAX_STEP", 18, 9, 9, 4, 12, 5, 0, 0, 0},
        {"WHISPER_CAST_F16_TO_F32", 19, 3, 3, 2, 0, 1, 1, 0, 0},
        {"WHISPER_RANDN_F16", 20, 4, 4, 1, 0, 1, 0, 2, 0},
        {"WHISPER_POS_SET", 21, 2, 2, 1, 0, 1, 0, 0, 0},
        {"WHISPER_POS_ADVANCE", 21, 2, 2, 1, 0, 1, 0, 0, 0},
    };
    int ti = -1;
    for (int i = 0; i < (int)(sizeof(tab) / sizeof(tab[0])); ++i)
        if (strcmp(verb, tab[i].name) == 0) { ti = i; break; }
    if (ti < 0) return 0;
    if (na < tab[ti].na_lo || na > tab[ti].na_hi)
        return rt_wh_err(errcode, "ERR_INVALID_ARG", errbuf, errsz, "%s bad args", verb);
    W4bWhReq req = {0};
    W4bWhPlan pl = {0};
    RtSlot *sl[8] = {0};
    uint64_t hs[8] = {0};
    CUdeviceptr dp[8] = {0};
    req.op = tab[ti].op;
    for (int i = 0; i < tab[ti].nsl; ++i) {
        if (!rt_wh_slot(st, a[i], ((tab[ti].opt >> i) & 1u) != 0u, &sl[i], &hs[i]))
            return rt_wh_err(errcode, "ERR_INVALID_ARG", errbuf, errsz, "%s bad args", verb);
        if (sl[i]) {
            dp[i] = sl[i]->dev_ptr;
            req.slots[i] = (W4bWhSlot){ 1u, (uint32_t)sl[i]->dtype, sl[i]->numel, (uint64_t)sl[i]->dev_ptr, (uint64_t)(uintptr_t)sl[i] };
        }
    }
    int ni = tab[ti].ni + ((tab[ti].op == 3 && na == 6) ? 1 : 0);
    for (int i = 0; i < ni; ++i) {
        if (tab[ti].i64_p) {
            if (!rt_parse_i64(a[tab[ti].nsl + i], &req.p[i]))
                return rt_wh_err(errcode, "ERR_INVALID_ARG", errbuf, errsz, "%s bad args", verb);
        } else {
            int iv = 0;
            if (!rt_parse_int(a[tab[ti].nsl + i], &iv))
                return rt_wh_err(errcode, "ERR_INVALID_ARG", errbuf, errsz, "%s bad args", verb);
            req.p[i] = (int64_t)iv;
        }
    }
    if (tab[ti].op == 21 && strcmp(verb, "WHISPER_POS_ADVANCE") == 0) req.p[1] = 1;
    float fv[2] = {0.0f, 0.0f};
    for (int i = 0; i < tab[ti].nf; ++i) {
        char *end = NULL;
        double dv = strtod(a[tab[ti].nsl + tab[ti].ni + i], &end);
        if (!end || *end || !isfinite(dv) || (tab[ti].f_nn && dv < 0.0))
            return rt_wh_err(errcode, "ERR_INVALID_ARG", errbuf, errsz, "%s bad float arg", verb);
        fv[i] = (float)dv;
    }
    int64_t rc = w4b_wh_plan_op((const uint8_t *)&req, (int64_t)sizeof(req), (uint8_t *)&pl, (int64_t)sizeof(pl));
    if (rc < 0) return rt_wh_err(errcode, "ERR_INVALID_ARG", errbuf, errsz, "%s bad args", verb);
    if (rc > 0) return 1;
    uint32_t u0 = (uint32_t)req.p[0], u1 = (uint32_t)req.p[1], u2 = (uint32_t)req.p[2], u3 = (uint32_t)req.p[3], u4 = (uint32_t)req.p[4];
    uint32_t a0 = pl.aux0, a1 = pl.aux1;
    uint64_t u64 = pl.u64_arg;
    CUdeviceptr op_ptr = (CUdeviceptr)pl.out_ptr;
    int nh = tab[ti].nsl;
    switch (tab[ti].op) {
        case 1: { void *p[] = {&dp[0], &dp[1], &u0, &u1, &u2}; return rt_wh_launch(st, (int)pl.fn_id, pl.gx, pl.gy, pl.bx, p, hs, nh, errcode, errbuf, errsz); }
        case 2: { void *p[] = {&dp[0], &dp[1], &u64}; return rt_wh_launch(st, (int)pl.fn_id, pl.gx, pl.gy, pl.bx, p, hs, nh, errcode, errbuf, errsz); }
        case 3: { void *p[] = {&dp[0], &op_ptr, &u0, &u1, &u2, &a0}; return rt_wh_launch(st, (int)pl.fn_id, pl.gx, pl.gy, pl.bx, p, hs, nh, errcode, errbuf, errsz); }
        case 4: case 5: case 6: { void *p[] = {&dp[0], &dp[1], &u0, &u1, &u2}; return rt_wh_launch(st, (int)pl.fn_id, pl.gx, pl.gy, pl.bx, p, hs, nh, errcode, errbuf, errsz); }
        case 7: case 19: { void *p[] = {&dp[0], &dp[1], &u64}; return rt_wh_launch(st, (int)pl.fn_id, pl.gx, pl.gy, pl.bx, p, hs, nh, errcode, errbuf, errsz); }
        case 8: { void *p[] = {&dp[0], &dp[1], &dp[2], &u0, &u1, &a0}; return rt_wh_launch(st, (int)pl.fn_id, pl.gx, pl.gy, pl.bx, p, hs, nh, errcode, errbuf, errsz); }
        case 9: { void *p[] = {&dp[0], &dp[1], &dp[2], &dp[3], &dp[4], &dp[5], &dp[6], &u0, &u1, &fv[0]}; return rt_wh_launch(st, (int)pl.fn_id, pl.gx, pl.gy, pl.bx, p, hs, nh, errcode, errbuf, errsz); }
        case 10: { void *p[] = {&dp[0], &dp[1], &dp[2], &dp[3], &u0, &u1, &u2, &a0}; return rt_wh_launch(st, (int)pl.fn_id, pl.gx, pl.gy, pl.bx, p, hs, nh, errcode, errbuf, errsz); }
        case 11: { void *p[] = {&dp[0], &dp[1], &dp[2], &u0, &u1, &u2, &a0}; return rt_wh_launch(st, (int)pl.fn_id, pl.gx, pl.gy, pl.bx, p, hs, nh, errcode, errbuf, errsz); }
        case 12: { void *p[] = {&dp[0], &dp[1], &u0, &u1, &u2, &a0}; return rt_wh_launch(st, (int)pl.fn_id, pl.gx, pl.gy, pl.bx, p, hs, nh, errcode, errbuf, errsz); }
        case 13: { void *p[] = {&dp[0], &dp[1], &dp[2], &dp[3], &a0, &u2, &fv[0]}; return rt_wh_launch(st, (int)pl.fn_id, pl.gx, pl.gy, pl.bx, p, hs, nh, errcode, errbuf, errsz); }
        case 14: { void *p[] = {&dp[0], &dp[1], &dp[2], &dp[3], &dp[4], &dp[5], &dp[6], &dp[7], &u0, &u1, &u2, &u3, &fv[0]}; return rt_wh_launch(st, (int)pl.fn_id, pl.gx, pl.gy, pl.bx, p, hs, nh, errcode, errbuf, errsz); }
        case 15: { void *p[] = {&dp[0], &dp[1], &dp[2], &dp[3], &dp[4], &u0, &u1, &u2, &fv[0]}; return rt_wh_launch(st, (int)pl.fn_id, pl.gx, pl.gy, pl.bx, p, hs, nh, errcode, errbuf, errsz); }
        case 16: {
            void *p1[] = {&dp[0], &dp[1], &dp[2], &dp[3], &dp[4], &u0, &u1, &u2, &u4, &fv[0]};
            if (rt_wh_launch(st, RT_WH_FN_CROSS_SPLITK_D64, pl.gx, pl.gy, pl.bx, p1, hs, nh, errcode, errbuf, errsz) < 0) return -1;
            if (a1) {
                void *p2[] = {&dp[4], &dp[3], &a0, &u4};
                if (rt_wh_launch(st, RT_WH_FN_CROSS_REDUCE_D64, a0, 1u, 64u, p2, NULL, 0, errcode, errbuf, errsz) < 0) return -1;
            }
            return 1;
        }
        case 17: {
            if (u0 == 1u) { void *p[] = {&dp[0], &dp[1], &dp[2], &dp[3], &u1, &a0, &u3}; return rt_wh_launch(st, (int)pl.fn_id, pl.gx, pl.gy, pl.bx, p, hs, nh, errcode, errbuf, errsz); }
            void *p[] = {&dp[0], &dp[1], &dp[2], &dp[3], &u0, &u1, &a0, &u3};
            return rt_wh_launch(st, (int)pl.fn_id, pl.gx, pl.gy, pl.bx, p, hs, nh, errcode, errbuf, errsz);
        }
        case 18: { void *p[] = {&dp[0], &dp[1], &dp[2], &dp[3], &u0, &u1, &u2, &u3, &a0, &a1}; return rt_wh_launch(st, (int)pl.fn_id, pl.gx, pl.gy, pl.bx, p, hs, nh, errcode, errbuf, errsz); }
        case 20: { void *p[] = {&dp[0], &u64, &u0, &fv[0], &fv[1]}; return rt_wh_launch(st, (int)pl.fn_id, pl.gx, pl.gy, pl.bx, p, hs, nh, errcode, errbuf, errsz); }
        default: { int32_t v32 = (int32_t)req.p[0]; void *p[] = {&dp[0], &v32}; return rt_wh_launch(st, (int)pl.fn_id, pl.gx, pl.gy, pl.bx, p, hs, nh, errcode, errbuf, errsz); }
    }
#endif
}

#endif /* ALIEN_ML_RT_CUDA_WHISPER_H */
