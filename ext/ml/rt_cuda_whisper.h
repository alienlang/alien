#ifndef ALIEN_ML_RT_CUDA_WHISPER_H
#define ALIEN_ML_RT_CUDA_WHISPER_H

/* -------------------------------------------------------------------------
 * Whisper-Large-v3 Native FP16 Speech-to-Text CUDA kernels (Wave 5 Stream 10)
 *
 * Kernels (all stream-ordered and CUDA-Graph capturable once WHISPER_PREPARE
 * or any kernel has loaded RT_WHISPER_PTX):
 *   WHISPER_PREPARE
 *   WHISPER_MEL_TABLES dft_out fb_out
 *   WHISPER_WAV_LOAD_F32 path dst clip_idx n_samples
 *   WHISPER_AUDIO_FRAME wav frames B n_samples n_frames
 *   WHISPER_DFT_POWER dft power n_rows
 *   WHISPER_LOG_MEL_NORM mel_lin mel_out B n_mels n_frames [dst_clip]
 *   WHISPER_CONV1D_WPREP w_in w_out C_out C_in K
 *   WHISPER_IM2COL_CONV1 mel col B C_in T
 *   WHISPER_GELU_IM2COL_S2 x_in col B T_in C_in
 *   WHISPER_GELU_EXACT x y n
 *   WHISPER_GELU_ADD_POS x pos out B S D
 *   WHISPER_LAYERNORM_F16 x r rbias w b xsum y M D eps
 *   WHISPER_SPLIT_QKV_BHSD qkv q k v B S H D
 *   WHISPER_SPLIT_KV_BHSD kv k v B S H D
 *   WHISPER_BHSD_TO_BSD in out B H S D
 *   WHISPER_ENC_ATTN_F16 q k v o B H S D scale
 *   WHISPER_DEC_EMBED_LN tok pos_ptr tok_emb pos_emb ln_w ln_b h_out xn_out B D V max_pos eps
 *   WHISPER_SELF_ATTN_DECODE qkv self_k self_v out pos_ptr B H max_T D scale
 *   WHISPER_CROSS_ATTN_DECODE q cross_k cross_v out scratch B H S_enc D splits scale
 *   WHISPER_F16_GEMM_SMALLM x w bias out M N K gelu
 *   WHISPER_ARGMAX_STEP logits tok_out hist_out pos_ptr B V ld_v max_T write_hist
 *   WHISPER_CAST_F16_TO_F32 src dst n
 *   WHISPER_RANDN_F16 out seed mean std
 *
 * Pure-Alien PTX overlay (rt_cuda_whisper_ptx.h) is emitted at build time by
 * ext/ml/kernels/emit_ml_ptx.aln from ext/ml/kernels/emit_whisper*.aln
 * (24 .visible .entry kernels, PTX 7.0 sm_80; 0 .local, 0 spills, 0 B stack on sm_80/sm_103a).
 * ------------------------------------------------------------------------- */

#include <math.h>
#include <stdarg.h>
#include "rt_common.h"
#include "rt_path_guard.h"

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

static bool rt_wh_mul2(uint64_t a, uint64_t b, uint64_t *out) {
    return !__builtin_mul_overflow(a, b, out);
}

static bool rt_wh_mul3(uint64_t a, uint64_t b, uint64_t c, uint64_t *out) {
    uint64_t ab = 0;
    return !__builtin_mul_overflow(a, b, &ab) && !__builtin_mul_overflow(ab, c, out);
}

static bool rt_wh_mul4(uint64_t a, uint64_t b, uint64_t c, uint64_t d, uint64_t *out) {
    uint64_t ab = 0, abc = 0;
    return !__builtin_mul_overflow(a, b, &ab) && !__builtin_mul_overflow(ab, c, &abc) &&
           !__builtin_mul_overflow(abc, d, out);
}

static bool rt_wh_fits(const RtSlot *s, RtDtype dt, uint64_t need) {
    return s && s->is_cuda && s->dtype == dt && s->numel >= 0 && (uint64_t)s->numel >= need;
}

static unsigned rt_wh_grid_cap(uint64_t items, unsigned bx, unsigned cap) {
    uint64_t g = (items + (uint64_t)bx - 1u) / (uint64_t)bx;
    if (g > (uint64_t)cap) g = (uint64_t)cap;
    return (unsigned)g;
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
        if (!ws) {
            rt_wh_err(errcode, "ERR_OOM", errbuf, errsz, "Whisper state allocation failed");
            return false;
        }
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
        "whisper_audio_frame",
        "whisper_dft_power",
        "whisper_log_mel_norm",
        "whisper_conv1d_wprep",
        "whisper_im2col_conv1",
        "whisper_gelu_im2col_s2",
        "whisper_gelu_exact_v4",
        "whisper_gelu_add_pos",
        "whisper_layernorm_f16",
        "whisper_split_qkv_bhsd",
        "whisper_split_kv_bhsd",
        "whisper_bhsd_to_bsd",
        "whisper_enc_attn_f16_d64",
        "whisper_dec_embed_ln",
        "whisper_self_attn_decode_d64",
        "whisper_cross_attn_splitk_d64",
        "whisper_cross_attn_reduce_d64",
        "whisper_f16_gemv_m1",
        "whisper_f16_mma_smallm",
        "whisper_argmax_step",
        "whisper_cast_f16_to_f32",
        "whisper_randn_f16",
        "whisper_pos_set",
        "whisper_pos_advance"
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
    if (h == 0) {
        if (!opt) return false;
        *out = NULL;
        return true;
    }
    RtSlot *s = rt_lookup_handle(st, h);
    if (!s || !s->is_cuda) return false;
    *out = s;
    return true;
}

static int rt_wh_launch(RtState *st, int fn_id, unsigned gx, unsigned gy, unsigned bx,
                        void **params, const uint64_t *hs, int nh,
                        char *errcode, char *errbuf, size_t errsz) {
    if (nh > 0 && !rt_cuda_flash_capture_slots(st, hs, nh, errcode, errbuf, errsz)) return -1;
    RtWhisperState *ws = (RtWhisperState *)st->wh_state;
    CUresult r = st->cu.cuLaunchKernel(ws->fn[fn_id], gx, gy, 1u, bx, 1u, 1u,
                                       0u, st->cu.stream, params, NULL);
    if (r != CUDA_SUCCESS) {
        return rt_wh_err(errcode, "ERR_CUDA", errbuf, errsz, "whisper kernel %d launch failed: %d", fn_id, (int)r);
    }
    st->cuda_launches++;
    return 1;
}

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
    if (!dft || !fb) {
        free(dft); free(fb);
        return rt_wh_err(errcode, "ERR_OOM", errbuf, errsz, "WHISPER_MEL_TABLES host alloc failed");
    }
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
    const double f_sp = 200.0 / 3.0;
    const double min_log_hz = 1000.0;
    const double min_log_mel = min_log_hz / f_sp;
    const double logstep = log(6.4) / 27.0;
    double m_min = 0.0;
    double m_max = min_log_mel + log(8000.0 / min_log_hz) / logstep;
    double hz_pts[130];
    for (int i = 0; i < 130; ++i) {
        double m = m_min + (m_max - m_min) * (double)i / 129.0;
        hz_pts[i] = m < min_log_mel ? f_sp * m : min_log_hz * exp(logstep * (m - min_log_mel));
    }
    for (int m = 0; m < 128; ++m) {
        double f_lo = hz_pts[m], f_mid = hz_pts[m + 1], f_hi = hz_pts[m + 2];
        double enorm = 2.0 / (f_hi - f_lo);
        for (int k = 0; k < 201; ++k) {
            double ff = 8000.0 * (double)k / 200.0;
            double lo = (ff - f_lo) / (f_mid - f_lo);
            double hi = (f_hi - ff) / (f_hi - f_mid);
            double v = lo < hi ? lo : hi;
            if (v < 0.0) v = 0.0;
            fb[(size_t)m * 201u + (size_t)k] = (float)(v * enorm);
        }
    }
    CUresult r1 = st->cu.cuMemcpyHtoD_v2(sdft->dev_ptr, dft, sizeof(float) * 402u * 400u);
    CUresult r2 = st->cu.cuMemcpyHtoD_v2(sfb->dev_ptr, fb, sizeof(float) * 128u * 201u);
    free(dft);
    free(fb);
    if (r1 != CUDA_SUCCESS || r2 != CUDA_SUCCESS) {
        return rt_wh_err(errcode, "ERR_CUDA", errbuf, errsz, "WHISPER_MEL_TABLES upload failed");
    }
    return 1;
}

/* Host WAV loader (PCM16/PCM32/IEEE-F32 16kHz -> padded/truncated F32 on GPU):
 * WHISPER_WAV_LOAD_F32 path dst clip_idx n_samples */
static int rt_wh_wav_load(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    if (st->cu.is_capturing) return rt_wh_err(errcode, "ERR_CAPTURE", errbuf, errsz, "WHISPER_WAV_LOAD_F32 outside capture");
    RtSlot *dst = NULL;
    int clip_idx = 0, n_samples = 0;
    uint64_t need = 0;
    if (!rt_wh_slot(st, a[1], false, &dst, NULL) || dst->dtype != DT_F32 ||
        !rt_parse_int(a[2], &clip_idx) || !rt_parse_int(a[3], &n_samples) ||
        clip_idx < 0 || n_samples < 1 ||
        !rt_wh_mul2((uint64_t)(uint32_t)clip_idx + 1u, (uint64_t)(uint32_t)n_samples, &need) ||
        !rt_wh_fits(dst, DT_F32, need)) {
        return rt_wh_err(errcode, "ERR_INVALID_ARG", errbuf, errsz, "WHISPER_WAV_LOAD_F32 expects path dst clip_idx n_samples");
    }
    RtPathRef ref;
    const char *pcode = NULL, *pmsg = NULL;
    if (!rt_pg_resolve(st, a[0], false, &ref, &pcode, &pmsg)) {
        return rt_wh_err(errcode, pcode ? pcode : "ERR_ACCESS", errbuf, errsz, "%s", pmsg ? pmsg : "path denied");
    }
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
    if (memcmp(raw, "RIFF", 4) != 0 || memcmp(raw + 8, "WAVE", 4) != 0) {
        free(raw); return rt_wh_err(errcode, "ERR_INVALID_ARG", errbuf, errsz, "not a RIFF/WAVE file");
    }
    uint16_t fmt_tag = 0, nch = 0, bps = 0;
    uint32_t sr = 0, data_off = 0, data_sz = 0;
    size_t pos = 12u;
    while ((size_t)fsz - pos >= 8u) {
        uint32_t csz = 0;
        memcpy(&csz, raw + pos + 4u, 4u);
        size_t body = pos + 8u;
        if ((size_t)csz > (size_t)fsz - body) break;
        if (memcmp(raw + pos, "fmt ", 4) == 0) {
            if (csz < 16u) {
                fmt_tag = 0;
                break;
            }
            memcpy(&fmt_tag, raw + body, 2u);
            memcpy(&nch, raw + body + 2u, 2u);
            memcpy(&sr, raw + body + 4u, 4u);
            memcpy(&bps, raw + body + 14u, 2u);
        } else if (memcmp(raw + pos, "data", 4) == 0) {
            data_off = (uint32_t)body;
            data_sz = csz;
            break;
        }
        size_t pad = (size_t)(csz & 1u);
        if (pad > (size_t)fsz - body - (size_t)csz) break;
        pos = body + (size_t)csz + pad;
    }
    if (data_off == 0 || sr != 16000u || nch < 1u ||
        !((fmt_tag == 1u && (bps == 16u || bps == 32u)) || (fmt_tag == 3u && bps == 32u))) {
        free(raw);
        return rt_wh_err(errcode, "ERR_INVALID_ARG", errbuf, errsz,
                         "unsupported wav (need 16kHz PCM16/PCM32/F32, got tag=%u sr=%u bps=%u)",
                         (unsigned)fmt_tag, (unsigned)sr, (unsigned)bps);
    }
    float *buf = (float *)calloc((size_t)n_samples, sizeof(float));
    if (!buf) { free(raw); return rt_wh_err(errcode, "ERR_OOM", errbuf, errsz, "wav f32 alloc failed"); }
    size_t frame_bytes = (size_t)nch * (size_t)(bps / 8u);
    size_t nframes = frame_bytes > 0 ? (size_t)data_sz / frame_bytes : 0;
    size_t lim = nframes < (size_t)n_samples ? nframes : (size_t)n_samples;
    const uint8_t *dp = raw + data_off;
    for (size_t i = 0; i < lim; ++i) {
        double acc = 0.0;
        for (uint16_t c = 0; c < nch; ++c) {
            const uint8_t *p = dp + i * frame_bytes + (size_t)c * (size_t)(bps / 8u);
            if (fmt_tag == 1u && bps == 16u) {
                int16_t s16 = 0; memcpy(&s16, p, 2); acc += (double)s16 / 32768.0;
            } else if (fmt_tag == 1u && bps == 32u) {
                int32_t s32 = 0; memcpy(&s32, p, 4); acc += (double)s32 / 2147483648.0;
            } else {
                float sf = 0.0f; memcpy(&sf, p, 4u); acc += isfinite(sf) ? (double)sf : 0.0;
            }
        }
        buf[i] = (float)(acc / (double)nch);
    }
    free(raw);
    CUdeviceptr dp_dst = dst->dev_ptr + (CUdeviceptr)((uint64_t)(uint32_t)clip_idx * (uint64_t)(uint32_t)n_samples * sizeof(float));
    CUresult r = st->cu.cuMemcpyHtoD_v2(dp_dst, buf, (size_t)n_samples * sizeof(float));
    free(buf);
    if (r != CUDA_SUCCESS) return rt_wh_err(errcode, "ERR_CUDA", errbuf, errsz, "wav upload failed: %d", (int)r);
    return 1;
}

RT_NOINLINE static int rt_cuda_whisper_try_dispatch(RtState *st, const char *verb, char **toks, int ntoks,
                                        char *payload, size_t psz,
                                        char *errcode, char *errbuf, size_t errsz) {
    (void)payload; (void)psz;
    if (strncmp(verb, "WHISPER_", 8) != 0) return 0;
    char **a = toks + 3;
    int na = ntoks - 3;

    if (strcmp(verb, "WHISPER_PREPARE") == 0) {
        if (na != 0) return rt_wh_err(errcode, "ERR_PARSE", errbuf, errsz, "WHISPER_PREPARE takes no args");
        return rt_wh_ensure_module(st, errcode, errbuf, errsz) ? 1 : -1;
    }
    if (strcmp(verb, "WHISPER_ZERO") == 0) {
        RtSlot *dst = NULL;
        uint64_t hs[1];
        if (na != 1 || !rt_wh_slot(st, a[0], false, &dst, &hs[0])) {
            return rt_wh_err(errcode, "ERR_INVALID_ARG", errbuf, errsz, "WHISPER_ZERO expects slot");
        }
        if (!rt_cuda_flash_capture_slots(st, hs, 1, errcode, errbuf, errsz)) return -1;
        size_t nb = dst->numel > 0 ? (size_t)dst->numel * rt_dtype_size(dst->dtype) : 0u;
        if (nb == 0u) return 1;
        CUresult r = st->cu.cuMemsetD8Async(dst->dev_ptr, 0, nb, st->cu.stream);
        if (r != CUDA_SUCCESS) return rt_wh_err(errcode, "ERR_CUDA", errbuf, errsz, "cuMemsetD8Async failed: %d", (int)r);
        return 1;
    }
    if (strcmp(verb, "WHISPER_MEL_TABLES") == 0) {
        if (na != 2) return rt_wh_err(errcode, "ERR_PARSE", errbuf, errsz, "WHISPER_MEL_TABLES expects dft_out fb_out");
        return rt_wh_mel_tables(st, a, errcode, errbuf, errsz);
    }
    if (strcmp(verb, "WHISPER_WAV_LOAD_F32") == 0) {
        if (na != 4) return rt_wh_err(errcode, "ERR_PARSE", errbuf, errsz, "WHISPER_WAV_LOAD_F32 expects path dst clip_idx n_samples");
        return rt_wh_wav_load(st, a, errcode, errbuf, errsz);
    }
    if (!rt_wh_ensure_module(st, errcode, errbuf, errsz)) return -1;

    if (strcmp(verb, "WHISPER_AUDIO_FRAME") == 0) {
        RtSlot *wav = NULL, *fr = NULL;
        uint64_t hs[2], n_wav = 0, n_fr = 0, bf = 0;
        int B = 0, ns = 0, nf = 0;
        if (na != 5 || !rt_wh_slot(st, a[0], false, &wav, &hs[0]) || !rt_wh_slot(st, a[1], false, &fr, &hs[1]) ||
            !rt_parse_int(a[2], &B) || !rt_parse_int(a[3], &ns) || !rt_parse_int(a[4], &nf) ||
            B < 1 || ns < 400 || nf < 1 || wav == fr ||
            !rt_wh_mul2((uint64_t)(uint32_t)B, (uint64_t)(uint32_t)ns, &n_wav) ||
            !rt_wh_mul2((uint64_t)(uint32_t)B, (uint64_t)(uint32_t)nf, &bf) ||
            bf > 0x7fffffffULL || !rt_wh_mul2(bf, 400u, &n_fr) ||
            !rt_wh_fits(wav, DT_F32, n_wav) || !rt_wh_fits(fr, DT_F32, n_fr)) {
            return rt_wh_err(errcode, "ERR_INVALID_ARG", errbuf, errsz, "WHISPER_AUDIO_FRAME bad args");
        }
        CUdeviceptr pw = wav->dev_ptr, pf = fr->dev_ptr;
        uint32_t ub = (uint32_t)B, uns = (uint32_t)ns, unf = (uint32_t)nf;
        void *params[] = {&pw, &pf, &ub, &uns, &unf};
        return rt_wh_launch(st, RT_WH_FN_AUDIO_FRAME, (unsigned)bf, 1u, 256u, params, hs, 2, errcode, errbuf, errsz);
    }
    if (strcmp(verb, "WHISPER_DFT_POWER") == 0) {
        RtSlot *dft = NULL, *pw = NULL;
        uint64_t hs[2], n_dft = 0, n_pw = 0;
        int nr = 0;
        if (na != 3 || !rt_wh_slot(st, a[0], false, &dft, &hs[0]) || !rt_wh_slot(st, a[1], false, &pw, &hs[1]) ||
            !rt_parse_int(a[2], &nr) || nr < 1 || dft == pw ||
            !rt_wh_mul2((uint64_t)(uint32_t)nr, 402u, &n_dft) ||
            !rt_wh_mul2((uint64_t)(uint32_t)nr, 201u, &n_pw) ||
            ((n_pw + 255u) / 256u) > 0x7fffffffULL ||
            !rt_wh_fits(dft, DT_F32, n_dft) || !rt_wh_fits(pw, DT_F32, n_pw)) {
            return rt_wh_err(errcode, "ERR_INVALID_ARG", errbuf, errsz, "WHISPER_DFT_POWER bad args");
        }
        CUdeviceptr pd = dft->dev_ptr, pp = pw->dev_ptr;
        uint64_t unr = (uint64_t)(uint32_t)nr;
        void *params[] = {&pd, &pp, &unr};
        unsigned gx = (unsigned)((n_pw + 255ULL) / 256ULL);
        return rt_wh_launch(st, RT_WH_FN_DFT_POWER, gx, 1u, 256u, params, hs, 2, errcode, errbuf, errsz);
    }
    if (strcmp(verb, "WHISPER_LOG_MEL_NORM") == 0) {
        RtSlot *mi = NULL, *mo = NULL;
        uint64_t hs[2], n_mi = 0, n_mo = 0, clip_end = 0, clip_off = 0;
        int B = 0, nm = 0, nf = 0, dst_clip = 0;
        if ((na != 5 && na != 6) || !rt_wh_slot(st, a[0], false, &mi, &hs[0]) || !rt_wh_slot(st, a[1], false, &mo, &hs[1]) ||
            !rt_parse_int(a[2], &B) || !rt_parse_int(a[3], &nm) || !rt_parse_int(a[4], &nf) ||
            (na == 6 && !rt_parse_int(a[5], &dst_clip)) ||
            B < 1 || nm < 1 || nf < 1 || dst_clip < 0 || mi == mo ||
            mi->dtype != DT_F32 || (mo->dtype != DT_F16 && mo->dtype != DT_F32) ||
            __builtin_add_overflow((uint64_t)(uint32_t)dst_clip, (uint64_t)(uint32_t)B, &clip_end) ||
            !rt_wh_mul3((uint64_t)(uint32_t)B, (uint64_t)(uint32_t)nm, (uint64_t)(uint32_t)nf, &n_mi) ||
            !rt_wh_mul3(clip_end, (uint64_t)(uint32_t)nm, (uint64_t)(uint32_t)nf, &n_mo) ||
            !rt_wh_mul3((uint64_t)(uint32_t)dst_clip, (uint64_t)(uint32_t)nm, (uint64_t)(uint32_t)nf, &clip_off) ||
            !rt_wh_fits(mi, DT_F32, n_mi) || !rt_wh_fits(mo, mo->dtype, n_mo)) {
            return rt_wh_err(errcode, "ERR_INVALID_ARG", errbuf, errsz, "WHISPER_LOG_MEL_NORM bad args");
        }
        size_t esz = mo->dtype == DT_F16 ? 2u : 4u;
        CUdeviceptr pi = mi->dev_ptr;
        CUdeviceptr po = mo->dev_ptr + (CUdeviceptr)(clip_off * (uint64_t)esz);
        uint32_t ub = (uint32_t)B, unm = (uint32_t)nm, unf = (uint32_t)nf, of16 = mo->dtype == DT_F16 ? 1u : 0u;
        void *params[] = {&pi, &po, &ub, &unm, &unf, &of16};
        return rt_wh_launch(st, RT_WH_FN_LOG_MEL_NORM, ub, 1u, 256u, params, hs, 2, errcode, errbuf, errsz);
    }
    if (strcmp(verb, "WHISPER_CONV1D_WPREP") == 0) {
        RtSlot *wi = NULL, *wo = NULL;
        uint64_t hs[2], tot = 0;
        int co = 0, ci = 0, K = 0;
        if (na != 5 || !rt_wh_slot(st, a[0], false, &wi, &hs[0]) || !rt_wh_slot(st, a[1], false, &wo, &hs[1]) ||
            !rt_parse_int(a[2], &co) || !rt_parse_int(a[3], &ci) || !rt_parse_int(a[4], &K) ||
            co < 1 || ci < 1 || K < 1 || wi == wo ||
            !rt_wh_mul3((uint64_t)(uint32_t)co, (uint64_t)(uint32_t)ci, (uint64_t)(uint32_t)K, &tot) ||
            ((tot + 255u) / 256u) > 0x7fffffffULL ||
            !rt_wh_fits(wi, DT_F16, tot) || !rt_wh_fits(wo, DT_F16, tot)) {
            return rt_wh_err(errcode, "ERR_INVALID_ARG", errbuf, errsz, "WHISPER_CONV1D_WPREP bad args");
        }
        CUdeviceptr pi = wi->dev_ptr, po = wo->dev_ptr;
        uint32_t uco = (uint32_t)co, uci = (uint32_t)ci, uk = (uint32_t)K;
        void *params[] = {&pi, &po, &uco, &uci, &uk};
        unsigned gx = (unsigned)((tot + 255ULL) / 256ULL);
        return rt_wh_launch(st, RT_WH_FN_CONV1D_WPREP, gx, 1u, 256u, params, hs, 2, errcode, errbuf, errsz);
    }
    if (strcmp(verb, "WHISPER_IM2COL_CONV1") == 0) {
        RtSlot *mel = NULL, *col = NULL;
        uint64_t hs[2], n_mel = 0, n_col = 0;
        int B = 0, ci = 0, T = 0;
        if (na != 5 || !rt_wh_slot(st, a[0], false, &mel, &hs[0]) || !rt_wh_slot(st, a[1], false, &col, &hs[1]) ||
            !rt_parse_int(a[2], &B) || !rt_parse_int(a[3], &ci) || !rt_parse_int(a[4], &T) ||
            B < 1 || ci < 1 || T < 1 || mel == col ||
            !rt_wh_mul3((uint64_t)(uint32_t)B, (uint64_t)(uint32_t)ci, (uint64_t)(uint32_t)T, &n_mel) ||
            !rt_wh_mul2(n_mel, 3u, &n_col) || ((n_col + 255u) / 256u) > 0x7fffffffULL ||
            !rt_wh_fits(mel, DT_F16, n_mel) || !rt_wh_fits(col, DT_F16, n_col)) {
            return rt_wh_err(errcode, "ERR_INVALID_ARG", errbuf, errsz, "WHISPER_IM2COL_CONV1 bad args");
        }
        CUdeviceptr pm = mel->dev_ptr, pc = col->dev_ptr;
        uint32_t ub = (uint32_t)B, uci = (uint32_t)ci, ut = (uint32_t)T;
        void *params[] = {&pm, &pc, &ub, &uci, &ut};
        unsigned gx = (unsigned)((n_col + 255ULL) / 256ULL);
        return rt_wh_launch(st, RT_WH_FN_IM2COL_CONV1, gx, 1u, 256u, params, hs, 2, errcode, errbuf, errsz);
    }
    if (strcmp(verb, "WHISPER_GELU_IM2COL_S2") == 0) {
        RtSlot *xi = NULL, *col = NULL;
        uint64_t hs[2], n_xi = 0, n_col = 0, n_vec = 0;
        int B = 0, ti = 0, ci = 0;
        if (na != 5 || !rt_wh_slot(st, a[0], false, &xi, &hs[0]) || !rt_wh_slot(st, a[1], false, &col, &hs[1]) ||
            !rt_parse_int(a[2], &B) || !rt_parse_int(a[3], &ti) || !rt_parse_int(a[4], &ci) ||
            B < 1 || ti < 2 || (ti & 1) || ci < 8 || (ci & 7) || xi == col ||
            !rt_wh_mul3((uint64_t)(uint32_t)B, (uint64_t)(uint32_t)ti, (uint64_t)(uint32_t)ci, &n_xi) ||
            !rt_wh_mul4((uint64_t)(uint32_t)B, (uint64_t)(uint32_t)(ti >> 1), 3u, (uint64_t)(uint32_t)ci, &n_col) ||
            !rt_wh_mul4((uint64_t)(uint32_t)B, (uint64_t)(uint32_t)(ti >> 1), 3u, (uint64_t)(uint32_t)(ci >> 3), &n_vec) ||
            ((n_vec + 255u) / 256u) > 0x7fffffffULL ||
            !rt_wh_fits(xi, DT_F16, n_xi) || !rt_wh_fits(col, DT_F16, n_col)) {
            return rt_wh_err(errcode, "ERR_INVALID_ARG", errbuf, errsz, "WHISPER_GELU_IM2COL_S2 bad args");
        }
        CUdeviceptr px = xi->dev_ptr, pc = col->dev_ptr;
        uint32_t ub = (uint32_t)B, uti = (uint32_t)ti, uci = (uint32_t)ci;
        void *params[] = {&px, &pc, &ub, &uti, &uci};
        unsigned gx = (unsigned)((n_vec + 255ULL) / 256ULL);
        return rt_wh_launch(st, RT_WH_FN_GELU_IM2COL_S2, gx, 1u, 256u, params, hs, 2, errcode, errbuf, errsz);
    }
    if (strcmp(verb, "WHISPER_GELU_EXACT") == 0) {
        RtSlot *x = NULL, *y = NULL;
        uint64_t hs[2];
        int64_t n = 0;
        if (na != 3 || !rt_wh_slot(st, a[0], false, &x, &hs[0]) || !rt_wh_slot(st, a[1], false, &y, &hs[1]) ||
            !rt_parse_i64(a[2], &n) || n < 8 || (n & 7) ||
            !rt_wh_fits(x, DT_F16, (uint64_t)n) || !rt_wh_fits(y, DT_F16, (uint64_t)n)) {
            return rt_wh_err(errcode, "ERR_INVALID_ARG", errbuf, errsz, "WHISPER_GELU_EXACT expects f16 x y n(mult of 8)");
        }
        CUdeviceptr px = x->dev_ptr, py = y->dev_ptr;
        uint64_t n8 = (uint64_t)n >> 3;
        unsigned gx = rt_wh_grid_cap(n8, 256u, 65535u);
        void *params[] = {&px, &py, &n8};
        return rt_wh_launch(st, RT_WH_FN_GELU_EXACT_V4, gx, 1u, 256u, params, hs, 2, errcode, errbuf, errsz);
    }
    if (strcmp(verb, "WHISPER_GELU_ADD_POS") == 0) {
        RtSlot *x = NULL, *pos = NULL, *out = NULL;
        uint64_t hs[3], n_pos = 0, n_x = 0, n_vec = 0;
        int B = 0, S = 0, D = 0;
        if (na != 6 || !rt_wh_slot(st, a[0], false, &x, &hs[0]) || !rt_wh_slot(st, a[1], false, &pos, &hs[1]) ||
            !rt_wh_slot(st, a[2], false, &out, &hs[2]) ||
            !rt_parse_int(a[3], &B) || !rt_parse_int(a[4], &S) || !rt_parse_int(a[5], &D) ||
            B < 1 || S < 1 || D < 8 || (D & 7) || out == pos ||
            !rt_wh_mul2((uint64_t)(uint32_t)S, (uint64_t)(uint32_t)D, &n_pos) ||
            !rt_wh_mul2((uint64_t)(uint32_t)B, n_pos, &n_x) ||
            !rt_wh_mul3((uint64_t)(uint32_t)B, (uint64_t)(uint32_t)S, (uint64_t)(uint32_t)(D >> 3), &n_vec) ||
            !rt_wh_fits(x, DT_F16, n_x) || !rt_wh_fits(pos, DT_F16, n_pos) || !rt_wh_fits(out, DT_F16, n_x)) {
            return rt_wh_err(errcode, "ERR_INVALID_ARG", errbuf, errsz, "WHISPER_GELU_ADD_POS bad args");
        }
        CUdeviceptr px = x->dev_ptr, pp = pos->dev_ptr, po = out->dev_ptr;
        uint32_t ub = (uint32_t)B, us = (uint32_t)S, ud8 = (uint32_t)(D >> 3);
        unsigned gx = rt_wh_grid_cap(n_vec, 256u, 65535u);
        void *params[] = {&px, &pp, &po, &ub, &us, &ud8};
        return rt_wh_launch(st, RT_WH_FN_GELU_ADD_POS, gx, 1u, 256u, params, hs, 3, errcode, errbuf, errsz);
    }
    if (strcmp(verb, "WHISPER_LAYERNORM_F16") == 0) {
        RtSlot *x = NULL, *r = NULL, *rb = NULL, *w = NULL, *b = NULL, *xs = NULL, *y = NULL;
        uint64_t hs[7], n_md = 0;
        int M = 0, D = 0;
        char *end = NULL;
        if (na != 10 ||
            !rt_wh_slot(st, a[0], false, &x, &hs[0]) || !rt_wh_slot(st, a[1], true, &r, &hs[1]) ||
            !rt_wh_slot(st, a[2], true, &rb, &hs[2]) || !rt_wh_slot(st, a[3], false, &w, &hs[3]) ||
            !rt_wh_slot(st, a[4], false, &b, &hs[4]) || !rt_wh_slot(st, a[5], true, &xs, &hs[5]) ||
            !rt_wh_slot(st, a[6], false, &y, &hs[6]) ||
            !rt_parse_int(a[7], &M) || !rt_parse_int(a[8], &D) || M < 1 || D < 2 ||
            !rt_wh_mul2((uint64_t)(uint32_t)M, (uint64_t)(uint32_t)D, &n_md) ||
            !rt_wh_fits(x, DT_F16, n_md) || (r && !rt_wh_fits(r, DT_F16, n_md)) ||
            (rb && !rt_wh_fits(rb, DT_F16, (uint64_t)(uint32_t)D)) ||
            !rt_wh_fits(w, DT_F16, (uint64_t)(uint32_t)D) || !rt_wh_fits(b, DT_F16, (uint64_t)(uint32_t)D) ||
            (xs && !rt_wh_fits(xs, DT_F16, n_md)) || !rt_wh_fits(y, DT_F16, n_md) ||
            y == w || y == b || y == r || y == rb || (xs && (y == xs || xs == w || xs == b || xs == r || xs == rb))) {
            return rt_wh_err(errcode, "ERR_INVALID_ARG", errbuf, errsz, "WHISPER_LAYERNORM_F16 bad args");
        }
        double eps = strtod(a[9], &end);
        if (!end || *end || !isfinite(eps) || eps < 0.0) {
            return rt_wh_err(errcode, "ERR_INVALID_ARG", errbuf, errsz, "WHISPER_LAYERNORM_F16 bad eps");
        }
        CUdeviceptr px = x->dev_ptr, pr = r ? r->dev_ptr : 0, prb = rb ? rb->dev_ptr : 0;
        CUdeviceptr pw = w->dev_ptr, pb = b->dev_ptr, pxs = xs ? xs->dev_ptr : 0, py = y->dev_ptr;
        uint32_t um = (uint32_t)M, ud = (uint32_t)D;
        float feps = (float)eps;
        void *params[] = {&px, &pr, &prb, &pw, &pb, &pxs, &py, &um, &ud, &feps};
        return rt_wh_launch(st, RT_WH_FN_LAYERNORM_F16, um, 1u, 256u, params, hs, 7, errcode, errbuf, errsz);
    }
    if (strcmp(verb, "WHISPER_SPLIT_QKV_BHSD") == 0) {
        RtSlot *qkv = NULL, *q = NULL, *k = NULL, *v = NULL;
        uint64_t hs[4], n_one = 0, n_qkv = 0, n_vec = 0;
        int B = 0, S = 0, H = 0, D = 0;
        if (na != 8 || !rt_wh_slot(st, a[0], false, &qkv, &hs[0]) || !rt_wh_slot(st, a[1], false, &q, &hs[1]) ||
            !rt_wh_slot(st, a[2], false, &k, &hs[2]) || !rt_wh_slot(st, a[3], false, &v, &hs[3]) ||
            !rt_parse_int(a[4], &B) || !rt_parse_int(a[5], &S) || !rt_parse_int(a[6], &H) || !rt_parse_int(a[7], &D) ||
            B < 1 || S < 1 || H < 1 || D < 8 || (D & 7) ||
            q == k || q == v || k == v || q == qkv || k == qkv || v == qkv ||
            !rt_wh_mul4((uint64_t)(uint32_t)B, (uint64_t)(uint32_t)S, (uint64_t)(uint32_t)H, (uint64_t)(uint32_t)D, &n_one) ||
            !rt_wh_mul2(n_one, 3u, &n_qkv) ||
            !rt_wh_mul4((uint64_t)(uint32_t)B, (uint64_t)(uint32_t)S, (uint64_t)(uint32_t)H, (uint64_t)(uint32_t)(D >> 3), &n_vec) ||
            !rt_wh_fits(qkv, DT_F16, n_qkv) || !rt_wh_fits(q, DT_F16, n_one) ||
            !rt_wh_fits(k, DT_F16, n_one) || !rt_wh_fits(v, DT_F16, n_one)) {
            return rt_wh_err(errcode, "ERR_INVALID_ARG", errbuf, errsz, "WHISPER_SPLIT_QKV_BHSD bad args");
        }
        CUdeviceptr pqkv = qkv->dev_ptr, pq = q->dev_ptr, pk = k->dev_ptr, pv = v->dev_ptr;
        uint32_t ub = (uint32_t)B, us = (uint32_t)S, uh = (uint32_t)H, ud8 = (uint32_t)(D >> 3);
        unsigned gx = rt_wh_grid_cap(n_vec, 256u, 65535u);
        void *params[] = {&pqkv, &pq, &pk, &pv, &ub, &us, &uh, &ud8};
        return rt_wh_launch(st, RT_WH_FN_SPLIT_QKV_BHSD, gx, 1u, 256u, params, hs, 4, errcode, errbuf, errsz);
    }
    if (strcmp(verb, "WHISPER_SPLIT_KV_BHSD") == 0) {
        RtSlot *kv = NULL, *k = NULL, *v = NULL;
        uint64_t hs[3], n_one = 0, n_kv = 0, n_vec = 0;
        int B = 0, S = 0, H = 0, D = 0;
        if (na != 7 || !rt_wh_slot(st, a[0], false, &kv, &hs[0]) || !rt_wh_slot(st, a[1], false, &k, &hs[1]) ||
            !rt_wh_slot(st, a[2], false, &v, &hs[2]) ||
            !rt_parse_int(a[3], &B) || !rt_parse_int(a[4], &S) || !rt_parse_int(a[5], &H) || !rt_parse_int(a[6], &D) ||
            B < 1 || S < 1 || H < 1 || D < 8 || (D & 7) ||
            k == v || k == kv || v == kv ||
            !rt_wh_mul4((uint64_t)(uint32_t)B, (uint64_t)(uint32_t)S, (uint64_t)(uint32_t)H, (uint64_t)(uint32_t)D, &n_one) ||
            !rt_wh_mul2(n_one, 2u, &n_kv) ||
            !rt_wh_mul4((uint64_t)(uint32_t)B, (uint64_t)(uint32_t)S, (uint64_t)(uint32_t)H, (uint64_t)(uint32_t)(D >> 3), &n_vec) ||
            !rt_wh_fits(kv, DT_F16, n_kv) || !rt_wh_fits(k, DT_F16, n_one) || !rt_wh_fits(v, DT_F16, n_one)) {
            return rt_wh_err(errcode, "ERR_INVALID_ARG", errbuf, errsz, "WHISPER_SPLIT_KV_BHSD bad args");
        }
        CUdeviceptr pkv = kv->dev_ptr, pk = k->dev_ptr, pv = v->dev_ptr;
        uint32_t ub = (uint32_t)B, us = (uint32_t)S, uh = (uint32_t)H, ud8 = (uint32_t)(D >> 3);
        unsigned gx = rt_wh_grid_cap(n_vec, 256u, 65535u);
        void *params[] = {&pkv, &pk, &pv, &ub, &us, &uh, &ud8};
        return rt_wh_launch(st, RT_WH_FN_SPLIT_KV_BHSD, gx, 1u, 256u, params, hs, 3, errcode, errbuf, errsz);
    }
    if (strcmp(verb, "WHISPER_BHSD_TO_BSD") == 0) {
        RtSlot *in = NULL, *out = NULL;
        uint64_t hs[2], n_tot = 0, n_vec = 0;
        int B = 0, H = 0, S = 0, D = 0;
        if (na != 6 || !rt_wh_slot(st, a[0], false, &in, &hs[0]) || !rt_wh_slot(st, a[1], false, &out, &hs[1]) ||
            !rt_parse_int(a[2], &B) || !rt_parse_int(a[3], &H) || !rt_parse_int(a[4], &S) || !rt_parse_int(a[5], &D) ||
            B < 1 || H < 1 || S < 1 || D < 8 || (D & 7) || in == out ||
            !rt_wh_mul4((uint64_t)(uint32_t)B, (uint64_t)(uint32_t)H, (uint64_t)(uint32_t)S, (uint64_t)(uint32_t)D, &n_tot) ||
            !rt_wh_mul4((uint64_t)(uint32_t)B, (uint64_t)(uint32_t)H, (uint64_t)(uint32_t)S, (uint64_t)(uint32_t)(D >> 3), &n_vec) ||
            !rt_wh_fits(in, DT_F16, n_tot) || !rt_wh_fits(out, DT_F16, n_tot)) {
            return rt_wh_err(errcode, "ERR_INVALID_ARG", errbuf, errsz, "WHISPER_BHSD_TO_BSD bad args");
        }
        CUdeviceptr pi = in->dev_ptr, po = out->dev_ptr;
        uint32_t ub = (uint32_t)B, uh = (uint32_t)H, us = (uint32_t)S, ud8 = (uint32_t)(D >> 3);
        unsigned gx = rt_wh_grid_cap(n_vec, 256u, 65535u);
        void *params[] = {&pi, &po, &ub, &uh, &us, &ud8};
        return rt_wh_launch(st, RT_WH_FN_BHSD_TO_BSD, gx, 1u, 256u, params, hs, 2, errcode, errbuf, errsz);
    }
    if (strcmp(verb, "WHISPER_ENC_ATTN_F16") == 0) {
        RtSlot *q = NULL, *k = NULL, *v = NULL, *o = NULL;
        uint64_t hs[4], bh64 = 0, n_tot = 0;
        int B = 0, H = 0, S = 0, D = 0;
        char *end = NULL;
        if (na != 9 ||
            !rt_wh_slot(st, a[0], false, &q, &hs[0]) || !rt_wh_slot(st, a[1], false, &k, &hs[1]) ||
            !rt_wh_slot(st, a[2], false, &v, &hs[2]) || !rt_wh_slot(st, a[3], false, &o, &hs[3]) ||
            !rt_parse_int(a[4], &B) || !rt_parse_int(a[5], &H) || !rt_parse_int(a[6], &S) || !rt_parse_int(a[7], &D) ||
            B < 1 || H < 1 || S < 1 || D != 64 || o == q || o == k || o == v ||
            !rt_wh_mul2((uint64_t)(uint32_t)B, (uint64_t)(uint32_t)H, &bh64) || bh64 > 65535u ||
            !rt_wh_mul3(bh64, (uint64_t)(uint32_t)S, 64u, &n_tot) ||
            !rt_wh_fits(q, DT_F16, n_tot) || !rt_wh_fits(k, DT_F16, n_tot) ||
            !rt_wh_fits(v, DT_F16, n_tot) || !rt_wh_fits(o, DT_F16, n_tot)) {
            return rt_wh_err(errcode, "ERR_INVALID_ARG", errbuf, errsz, "WHISPER_ENC_ATTN_F16 expects D=64 f16");
        }
        double sc = strtod(a[8], &end);
        if (!end || *end || !isfinite(sc)) return rt_wh_err(errcode, "ERR_INVALID_ARG", errbuf, errsz, "bad scale");
        CUdeviceptr pq = q->dev_ptr, pk = k->dev_ptr, pv = v->dev_ptr, po = o->dev_ptr;
        uint32_t bh = (uint32_t)bh64, us = (uint32_t)S;
        float fsc = (float)sc;
        unsigned gx = (unsigned)(((uint64_t)us + 127u) / 128u);
        void *params[] = {&pq, &pk, &pv, &po, &bh, &us, &fsc};
        return rt_wh_launch(st, RT_WH_FN_ENC_ATTN_F16, gx, bh, 256u, params, hs, 4, errcode, errbuf, errsz);
    }
    if (strcmp(verb, "WHISPER_DEC_EMBED_LN") == 0) {
        RtSlot *tok = NULL, *pp = NULL, *te = NULL, *pe = NULL, *lw = NULL, *lb = NULL, *ho = NULL, *xo = NULL;
        uint64_t hs[8], n_bd = 0, n_vd = 0, n_pd = 0;
        int B = 0, D = 0, V = 0, mp = 0;
        char *end = NULL;
        if (na != 13 ||
            !rt_wh_slot(st, a[0], false, &tok, &hs[0]) || !rt_wh_slot(st, a[1], false, &pp, &hs[1]) ||
            !rt_wh_slot(st, a[2], false, &te, &hs[2]) || !rt_wh_slot(st, a[3], false, &pe, &hs[3]) ||
            !rt_wh_slot(st, a[4], false, &lw, &hs[4]) || !rt_wh_slot(st, a[5], false, &lb, &hs[5]) ||
            !rt_wh_slot(st, a[6], false, &ho, &hs[6]) || !rt_wh_slot(st, a[7], false, &xo, &hs[7]) ||
            !rt_parse_int(a[8], &B) || !rt_parse_int(a[9], &D) || !rt_parse_int(a[10], &V) || !rt_parse_int(a[11], &mp) ||
            B < 1 || D < 2 || V < 1 || mp < 1 ||
            !rt_wh_mul2((uint64_t)(uint32_t)B, (uint64_t)(uint32_t)D, &n_bd) ||
            !rt_wh_mul2((uint64_t)(uint32_t)V, (uint64_t)(uint32_t)D, &n_vd) ||
            !rt_wh_mul2((uint64_t)(uint32_t)mp, (uint64_t)(uint32_t)D, &n_pd) ||
            !rt_wh_fits(tok, DT_I32, (uint64_t)(uint32_t)B) || !rt_wh_fits(pp, DT_I32, 1u) ||
            !rt_wh_fits(te, DT_F16, n_vd) || !rt_wh_fits(pe, DT_F16, n_pd) ||
            !rt_wh_fits(lw, DT_F16, (uint64_t)(uint32_t)D) || !rt_wh_fits(lb, DT_F16, (uint64_t)(uint32_t)D) ||
            !rt_wh_fits(ho, DT_F16, n_bd) || !rt_wh_fits(xo, DT_F16, n_bd) ||
            ho == xo || ho == te || ho == pe || ho == lw || ho == lb ||
            xo == te || xo == pe || xo == lw || xo == lb) {
            return rt_wh_err(errcode, "ERR_INVALID_ARG", errbuf, errsz, "WHISPER_DEC_EMBED_LN bad args");
        }
        double eps = strtod(a[12], &end);
        if (!end || *end || !isfinite(eps) || eps < 0.0) {
            return rt_wh_err(errcode, "ERR_INVALID_ARG", errbuf, errsz, "WHISPER_DEC_EMBED_LN bad eps");
        }
        CUdeviceptr ptok = tok->dev_ptr, ppos = pp->dev_ptr, pte = te->dev_ptr, ppe = pe->dev_ptr;
        CUdeviceptr plw = lw->dev_ptr, plb = lb->dev_ptr, pho = ho->dev_ptr, pxo = xo->dev_ptr;
        uint32_t ub = (uint32_t)B, ud = (uint32_t)D, uv = (uint32_t)V, ump = (uint32_t)mp;
        float feps = (float)eps;
        void *params[] = {&ptok, &ppos, &pte, &ppe, &plw, &plb, &pho, &pxo, &ub, &ud, &uv, &ump, &feps};
        return rt_wh_launch(st, RT_WH_FN_DEC_EMBED_LN, ub, 1u, 256u, params, hs, 8, errcode, errbuf, errsz);
    }
    if (strcmp(verb, "WHISPER_SELF_ATTN_DECODE") == 0) {
        RtSlot *qkv = NULL, *sk = NULL, *sv = NULL, *out = NULL, *pp = NULL;
        uint64_t hs[5], bh64 = 0, n_out = 0, n_qkv = 0, n_kv = 0;
        int B = 0, H = 0, max_t = 0, D = 0;
        char *end = NULL;
        if (na != 10 ||
            !rt_wh_slot(st, a[0], false, &qkv, &hs[0]) || !rt_wh_slot(st, a[1], false, &sk, &hs[1]) ||
            !rt_wh_slot(st, a[2], false, &sv, &hs[2]) || !rt_wh_slot(st, a[3], false, &out, &hs[3]) ||
            !rt_wh_slot(st, a[4], false, &pp, &hs[4]) ||
            !rt_parse_int(a[5], &B) || !rt_parse_int(a[6], &H) || !rt_parse_int(a[7], &max_t) || !rt_parse_int(a[8], &D) ||
            B < 1 || H < 1 || max_t < 1 || D != 64 ||
            sk == sv || sk == qkv || sv == qkv || out == qkv || out == sk || out == sv ||
            !rt_wh_mul2((uint64_t)(uint32_t)B, (uint64_t)(uint32_t)H, &bh64) || bh64 > 0x7fffffffULL ||
            !rt_wh_mul2(bh64, 64u, &n_out) || !rt_wh_mul2(n_out, 3u, &n_qkv) ||
            !rt_wh_mul2(n_out, (uint64_t)(uint32_t)max_t, &n_kv) ||
            !rt_wh_fits(qkv, DT_F16, n_qkv) || !rt_wh_fits(sk, DT_F16, n_kv) ||
            !rt_wh_fits(sv, DT_F16, n_kv) || !rt_wh_fits(out, DT_F16, n_out) || !rt_wh_fits(pp, DT_I32, 1u)) {
            return rt_wh_err(errcode, "ERR_INVALID_ARG", errbuf, errsz, "WHISPER_SELF_ATTN_DECODE expects D=64 f16");
        }
        double sc = strtod(a[9], &end);
        if (!end || *end || !isfinite(sc)) return rt_wh_err(errcode, "ERR_INVALID_ARG", errbuf, errsz, "bad scale");
        CUdeviceptr pqkv = qkv->dev_ptr, psk = sk->dev_ptr, psv = sv->dev_ptr, po = out->dev_ptr, ppp = pp->dev_ptr;
        uint32_t ub = (uint32_t)B, uh = (uint32_t)H, umt = (uint32_t)max_t;
        float fsc = (float)sc;
        void *params[] = {&pqkv, &psk, &psv, &po, &ppp, &ub, &uh, &umt, &fsc};
        return rt_wh_launch(st, RT_WH_FN_SELF_ATTN_D64, (unsigned)bh64, 1u, 128u, params, hs, 5, errcode, errbuf, errsz);
    }
    if (strcmp(verb, "WHISPER_CROSS_ATTN_DECODE") == 0) {
        RtSlot *q = NULL, *ck = NULL, *cv = NULL, *out = NULL, *scr = NULL;
        uint64_t hs[5], bh64 = 0, n_q = 0, n_kv = 0, n_scr = 0;
        int B = 0, H = 0, S = 0, D = 0, splits = 0;
        char *end = NULL;
        if (na != 11 ||
            !rt_wh_slot(st, a[0], false, &q, &hs[0]) || !rt_wh_slot(st, a[1], false, &ck, &hs[1]) ||
            !rt_wh_slot(st, a[2], false, &cv, &hs[2]) || !rt_wh_slot(st, a[3], false, &out, &hs[3]) ||
            !rt_wh_slot(st, a[4], true, &scr, &hs[4]) ||
            !rt_parse_int(a[5], &B) || !rt_parse_int(a[6], &H) || !rt_parse_int(a[7], &S) ||
            !rt_parse_int(a[8], &D) || !rt_parse_int(a[9], &splits) ||
            B < 1 || H < 1 || S < 1 || D != 64 || splits < 1 || splits > 64 ||
            out == q || out == ck || out == cv ||
            !rt_wh_mul2((uint64_t)(uint32_t)B, (uint64_t)(uint32_t)H, &bh64) || bh64 > 0x7fffffffULL ||
            !rt_wh_mul2(bh64, 64u, &n_q) || !rt_wh_mul2(n_q, (uint64_t)(uint32_t)S, &n_kv) ||
            !rt_wh_mul3(bh64, (uint64_t)(uint32_t)splits, 66u, &n_scr) ||
            !rt_wh_fits(q, DT_F16, n_q) || !rt_wh_fits(ck, DT_F16, n_kv) ||
            !rt_wh_fits(cv, DT_F16, n_kv) || !rt_wh_fits(out, DT_F16, n_q) ||
            (splits > 1 && !rt_wh_fits(scr, DT_F32, n_scr))) {
            return rt_wh_err(errcode, "ERR_INVALID_ARG", errbuf, errsz, "WHISPER_CROSS_ATTN_DECODE bad args");
        }
        double sc = strtod(a[10], &end);
        if (!end || *end || !isfinite(sc)) return rt_wh_err(errcode, "ERR_INVALID_ARG", errbuf, errsz, "bad scale");
        CUdeviceptr pq = q->dev_ptr, pck = ck->dev_ptr, pcv = cv->dev_ptr, po = out->dev_ptr;
        CUdeviceptr pscr = scr ? scr->dev_ptr : 0;
        uint32_t ub = (uint32_t)B, uh = (uint32_t)H, us = (uint32_t)S, usp = (uint32_t)splits;
        float fsc = (float)sc;
        void *p1[] = {&pq, &pck, &pcv, &po, &pscr, &ub, &uh, &us, &usp, &fsc};
        if (rt_wh_launch(st, RT_WH_FN_CROSS_SPLITK_D64, (unsigned)bh64, usp, 128u, p1, hs, 5, errcode, errbuf, errsz) < 0) return -1;
        if (splits > 1) {
            uint32_t bh = (uint32_t)bh64;
            void *p2[] = {&pscr, &po, &bh, &usp};
            if (rt_wh_launch(st, RT_WH_FN_CROSS_REDUCE_D64, bh, 1u, 64u, p2, NULL, 0, errcode, errbuf, errsz) < 0) return -1;
        }
        return 1;
    }
    if (strcmp(verb, "WHISPER_F16_GEMM_SMALLM") == 0) {
        RtSlot *x = NULL, *w = NULL, *bias = NULL, *out = NULL;
        uint64_t hs[4], n_x = 0, n_w = 0, n_o = 0;
        int M = 0, N = 0, K = 0, gelu = 0;
        if (na != 8 ||
            !rt_wh_slot(st, a[0], false, &x, &hs[0]) || !rt_wh_slot(st, a[1], false, &w, &hs[1]) ||
            !rt_wh_slot(st, a[2], true, &bias, &hs[2]) || !rt_wh_slot(st, a[3], false, &out, &hs[3]) ||
            !rt_parse_int(a[4], &M) || !rt_parse_int(a[5], &N) || !rt_parse_int(a[6], &K) || !rt_parse_int(a[7], &gelu) ||
            M < 1 || M > 8 || N < 1 || K < 8 || (K & 7) || (gelu & ~1) ||
            out == x || out == w || (bias && out == bias) ||
            !rt_wh_mul2((uint64_t)(uint32_t)M, (uint64_t)(uint32_t)K, &n_x) ||
            !rt_wh_mul2((uint64_t)(uint32_t)N, (uint64_t)(uint32_t)K, &n_w) ||
            !rt_wh_mul2((uint64_t)(uint32_t)M, (uint64_t)(uint32_t)N, &n_o) ||
            !rt_wh_fits(x, DT_F16, n_x) || !rt_wh_fits(w, DT_F16, n_w) ||
            (bias && !rt_wh_fits(bias, DT_F16, (uint64_t)(uint32_t)N)) || !rt_wh_fits(out, DT_F16, n_o)) {
            return rt_wh_err(errcode, "ERR_INVALID_ARG", errbuf, errsz, "WHISPER_F16_GEMM_SMALLM expects M in 1..8, K%8==0");
        }
        CUdeviceptr px = x->dev_ptr, pw = w->dev_ptr, pb = bias ? bias->dev_ptr : 0, po = out->dev_ptr;
        uint32_t um = (uint32_t)M, un = (uint32_t)N, uk8 = (uint32_t)(K >> 3), ugelu = (uint32_t)gelu;
        unsigned gx = (unsigned)(((uint64_t)un + 3u) / 4u);
        if (M == 1) {
            void *params[] = {&px, &pw, &pb, &po, &un, &uk8, &ugelu};
            return rt_wh_launch(st, RT_WH_FN_F16_GEMV_M1, gx, 1u, 128u, params, hs, 4, errcode, errbuf, errsz);
        }
        void *params[] = {&px, &pw, &pb, &po, &um, &un, &uk8, &ugelu};
        return rt_wh_launch(st, RT_WH_FN_F16_MMA_SMALLM, gx, 1u, 128u, params, hs, 4, errcode, errbuf, errsz);
    }
    if (strcmp(verb, "WHISPER_ARGMAX_STEP") == 0) {
        RtSlot *lg = NULL, *to = NULL, *ho = NULL, *pp = NULL;
        uint64_t hs[4], n_lg = 0, n_ho = 0;
        int B = 0, V = 0, ldv = 0, max_t = 0, wh = 0;
        if (na != 9 ||
            !rt_wh_slot(st, a[0], false, &lg, &hs[0]) || !rt_wh_slot(st, a[1], false, &to, &hs[1]) ||
            !rt_wh_slot(st, a[2], true, &ho, &hs[2]) || !rt_wh_slot(st, a[3], true, &pp, &hs[3]) ||
            !rt_parse_int(a[4], &B) || !rt_parse_int(a[5], &V) || !rt_parse_int(a[6], &ldv) ||
            !rt_parse_int(a[7], &max_t) || !rt_parse_int(a[8], &wh) ||
            B < 1 || V < 1 || ldv < V || max_t < 1 ||
            (lg->dtype != DT_F16 && lg->dtype != DT_F32) ||
            !rt_wh_mul2((uint64_t)(uint32_t)B, (uint64_t)(uint32_t)ldv, &n_lg) ||
            !rt_wh_mul2((uint64_t)(uint32_t)B, (uint64_t)(uint32_t)max_t, &n_ho) ||
            !rt_wh_fits(lg, lg->dtype, n_lg) || !rt_wh_fits(to, DT_I32, (uint64_t)(uint32_t)B) ||
            (ho && !rt_wh_fits(ho, DT_I32, n_ho)) || (pp && !rt_wh_fits(pp, DT_I32, 1u)) ||
            (ho && to == ho) || (pp && (to == pp || ho == pp))) {
            return rt_wh_err(errcode, "ERR_INVALID_ARG", errbuf, errsz, "WHISPER_ARGMAX_STEP bad args");
        }
        CUdeviceptr plg = lg->dev_ptr, pto = to->dev_ptr, pho = ho ? ho->dev_ptr : 0, ppp = pp ? pp->dev_ptr : 0;
        uint32_t ub = (uint32_t)B, uv = (uint32_t)V, uld = (uint32_t)ldv, umt = (uint32_t)max_t;
        uint32_t isf = lg->dtype == DT_F32 ? 1u : 0u, uwh = wh ? 1u : 0u;
        void *params[] = {&plg, &pto, &pho, &ppp, &ub, &uv, &uld, &umt, &isf, &uwh};
        return rt_wh_launch(st, RT_WH_FN_ARGMAX_STEP, ub, 1u, 256u, params, hs, 4, errcode, errbuf, errsz);
    }
    if (strcmp(verb, "WHISPER_CAST_F16_TO_F32") == 0) {
        RtSlot *src = NULL, *dst = NULL;
        uint64_t hs[2];
        int64_t n = 0;
        if (na != 3 || !rt_wh_slot(st, a[0], false, &src, &hs[0]) || !rt_wh_slot(st, a[1], false, &dst, &hs[1]) ||
            !rt_parse_i64(a[2], &n) || n < 1 ||
            !rt_wh_fits(src, DT_F16, (uint64_t)n) || !rt_wh_fits(dst, DT_F32, (uint64_t)n)) {
            return rt_wh_err(errcode, "ERR_INVALID_ARG", errbuf, errsz, "WHISPER_CAST_F16_TO_F32 bad args");
        }
        CUdeviceptr ps = src->dev_ptr, pd = dst->dev_ptr;
        uint64_t un = (uint64_t)n;
        unsigned gx = rt_wh_grid_cap(un, 256u, 65535u);
        void *params[] = {&ps, &pd, &un};
        return rt_wh_launch(st, RT_WH_FN_CAST_F16_F32, gx, 1u, 256u, params, hs, 2, errcode, errbuf, errsz);
    }
    if (strcmp(verb, "WHISPER_RANDN_F16") == 0) {
        RtSlot *dst = NULL;
        uint64_t hs[1];
        int seed = 0;
        char *e1 = NULL, *e2 = NULL;
        if (na != 4 || !rt_wh_slot(st, a[0], false, &dst, &hs[0]) || dst->dtype != DT_F16 ||
            !rt_parse_int(a[1], &seed)) {
            return rt_wh_err(errcode, "ERR_INVALID_ARG", errbuf, errsz, "WHISPER_RANDN_F16 expects dst seed mean std");
        }
        double mean = strtod(a[2], &e1), sd = strtod(a[3], &e2);
        if (!e1 || *e1 || !e2 || *e2 || !isfinite(mean) || !isfinite(sd)) {
            return rt_wh_err(errcode, "ERR_INVALID_ARG", errbuf, errsz, "WHISPER_RANDN_F16 bad mean/std");
        }
        if (dst->numel <= 0) return 1;
        CUdeviceptr pd = dst->dev_ptr;
        uint64_t un = (uint64_t)dst->numel;
        uint32_t us = (uint32_t)seed;
        float fm = (float)mean, fs = (float)sd;
        unsigned gx = rt_wh_grid_cap(un, 256u, 65535u);
        void *params[] = {&pd, &un, &us, &fm, &fs};
        return rt_wh_launch(st, RT_WH_FN_RANDN_F16, gx, 1u, 256u, params, hs, 1, errcode, errbuf, errsz);
    }
    if (strcmp(verb, "WHISPER_POS_SET") == 0 || strcmp(verb, "WHISPER_POS_ADVANCE") == 0) {
        RtSlot *pp = NULL;
        uint64_t hs[1];
        int val = 0;
        if (na != 2 || !rt_wh_slot(st, a[0], false, &pp, &hs[0]) || pp->dtype != DT_I32 ||
            pp->numel < 1 || !rt_parse_int(a[1], &val)) {
            return rt_wh_err(errcode, "ERR_INVALID_ARG", errbuf, errsz, "%s expects i32_slot int", verb);
        }
        CUdeviceptr ppp = pp->dev_ptr;
        int32_t v32 = (int32_t)val;
        void *params[] = {&ppp, &v32};
        int fn = strcmp(verb, "WHISPER_POS_SET") == 0 ? RT_WH_FN_POS_SET : RT_WH_FN_POS_ADVANCE;
        return rt_wh_launch(st, fn, 1u, 1u, 32u, params, hs, 1, errcode, errbuf, errsz);
    }

    return 0;
}

#endif /* ALIEN_ML_RT_CUDA_WHISPER_H */
