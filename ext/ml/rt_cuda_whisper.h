#ifndef ALIEN_ML_RT_CUDA_WHISPER_H
#define ALIEN_ML_RT_CUDA_WHISPER_H

/* Whisper-Large-v3 Native FP16 Speech-to-Text CUDA kernels (Wave 5 Stream 10 + Wave C8B).
 * Pure-CPU RIFF/WAVE parsing and all 22 Whisper op validators/planners live in
 * freestanding Typed Alien-S leaves: ext/ml/kernels/rt_whisper_leaves.aln.
 * Pure-CPU Slaney Mel + Hann DFT table synthesis, multi-channel PCM16/PCM32/F32 WAV
 * downmixing, and 26-verb WHISPER_* classification + param binding live in
 * freestanding Typed Alien-S leaves: ext/ml/kernels/rt_c8b_audio_omni_leaves.aln. */

#include <math.h>
#include <stdarg.h>
#include <stddef.h>
#include "rt_common.h"
#include "rt_path_guard.h"

#if defined(ALIEN_ML_HAVE_GENERATED_PTX) && (!defined(ALIEN_ML_HAVE_W4B_LEAVES) || !defined(ALIEN_ML_HAVE_C8B_LEAVES))
#error "ext/ml/rt_cuda_whisper.h requires -DALIEN_ML_HAVE_W4B_LEAVES and -DALIEN_ML_HAVE_C8B_LEAVES on PTX builds"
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

#ifdef ALIEN_ML_HAVE_C8B_LEAVES
/* Pinned 32-byte verb descriptor matching C8bWhVerbSpec in rt_c8b_audio_omni_leaves.aln. */
typedef struct {
    uint8_t op, nsl, opt, ni, i64_p, nf, f_nn, is_adv, n_params;
    uint8_t p_code[13];
    uint8_t pad[10];
} C8bWhVerbSpecDesc;

_Static_assert(sizeof(C8bWhVerbSpecDesc) == 32 && offsetof(C8bWhVerbSpecDesc, p_code) == 9,
               "C8bWhVerbSpecDesc must match C8bWhVerbSpec");

/* Kernel ordinals used directly by the two-stage WHISPER_CROSS_ATTN_DECODE launch. */
_Static_assert(RT_WH_FN_CROSS_SPLITK_D64 == 15 && RT_WH_FN_CROSS_REDUCE_D64 == 16 && RT_WH_FN_COUNT == 24,
               "RT_WH_FN_* order must match rt_whisper_leaves.aln");

extern int64_t c8b_wh_fill_mel_tables(uint8_t *dft, int64_t dlen, uint8_t *fb, int64_t flen);
extern int64_t c8b_wh_decode_wav_pcm(const uint8_t *raw, int64_t rlen, int64_t data_off, int64_t frame_bytes,
                                     int64_t fmt_tag, int64_t nch, int64_t bps, int64_t lim, int64_t n_samples,
                                     uint8_t *out_f32, int64_t olen);
extern int64_t c8b_wh_classify_verb(const uint8_t *verb, int64_t vlen, int64_t na, uint8_t *out_spec, int64_t splen);
#endif /* ALIEN_ML_HAVE_C8B_LEAVES */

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

#if defined(ALIEN_ML_HAVE_W4B_LEAVES) && defined(ALIEN_ML_HAVE_C8B_LEAVES)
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

/* Host Slaney Mel filterbank + periodic-Hann DFT matrix upload: WHISPER_MEL_TABLES dft_out fb_out */
static int rt_wh_mel_tables(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    if (st->cu.is_capturing) return rt_wh_err(errcode, "ERR_CAPTURE", errbuf, errsz, "WHISPER_MEL_TABLES outside capture");
    RtSlot *sdft = NULL, *sfb = NULL;
    if (!rt_wh_slot(st, a[0], false, &sdft, NULL) || !rt_wh_slot(st, a[1], false, &sfb, NULL) ||
        sdft->dtype != DT_F32 || sfb->dtype != DT_F32 ||
        sdft->numel < (int64_t)402 * 400 || sfb->numel < (int64_t)128 * 201) {
        return rt_wh_err(errcode, "ERR_INVALID_ARG", errbuf, errsz, "WHISPER_MEL_TABLES expects f32 dft[402*400] fb[128*201]");
    }
    size_t dsz = sizeof(float) * 402u * 400u, fsz = sizeof(float) * 128u * 201u;
    uint8_t *dft = (uint8_t *)malloc(dsz), *fb = (uint8_t *)malloc(fsz);
    if (!dft || !fb) { free(dft); free(fb); return rt_wh_err(errcode, "ERR_OOM", errbuf, errsz, "WHISPER_MEL_TABLES host alloc failed"); }
    int64_t ok = c8b_wh_fill_mel_tables(dft, (int64_t)dsz, fb, (int64_t)fsz);
    CUresult r1 = (ok == 0) ? st->cu.cuMemcpyHtoD_v2(sdft->dev_ptr, dft, dsz) : (CUresult)1;
    CUresult r2 = (r1 == CUDA_SUCCESS) ? st->cu.cuMemcpyHtoD_v2(sfb->dev_ptr, fb, fsz) : r1;
    free(dft); free(fb);
    return (r1 == CUDA_SUCCESS && r2 == CUDA_SUCCESS) ? 1 : rt_wh_err(errcode, "ERR_CUDA", errbuf, errsz, "WHISPER_MEL_TABLES upload failed");
}

/* Host WAV loader (PCM16/PCM32/IEEE-F32 16kHz -> padded/truncated F32 on GPU). */
static int rt_wh_wav_load(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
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
    size_t bsz = (size_t)n_samples * sizeof(float);
    uint8_t *buf = (uint8_t *)malloc(bsz);
    if (!buf) { free(raw); return rt_wh_err(errcode, "ERR_OOM", errbuf, errsz, "wav f32 alloc failed"); }
    int64_t dok = c8b_wh_decode_wav_pcm(raw, (int64_t)fsz, (int64_t)wi.data_off, (int64_t)wi.frame_bytes,
                                        (int64_t)wi.fmt_tag, (int64_t)wi.nch, (int64_t)wi.bps,
                                        (int64_t)wi.lim, (int64_t)n_samples, buf, (int64_t)bsz);
    free(raw);
    CUresult r = (dok == 0) ? st->cu.cuMemcpyHtoD_v2((CUdeviceptr)pl.out_ptr, buf, bsz) : (CUresult)1;
    free(buf);
    if (r != CUDA_SUCCESS) return rt_wh_err(errcode, "ERR_CUDA", errbuf, errsz, "wav upload failed: %d", (int)r);
    return 1;
}
#endif

RT_NOINLINE static int rt_cuda_whisper_try_dispatch(RtState *st, const char *verb, char **toks, int ntoks,
                                                    char *payload, size_t psz,
                                                    char *errcode, char *errbuf, size_t errsz) {
    (void)payload; (void)psz;
    if (strncmp(verb, "WHISPER_", 8) != 0) return 0;
#if !defined(ALIEN_ML_HAVE_W4B_LEAVES) || !defined(ALIEN_ML_HAVE_C8B_LEAVES)
    (void)st;
    (void)toks;
    (void)ntoks;
    return rt_wh_err(errcode, "ERR_NO_CUDA", errbuf, errsz, "Whisper requires -DALIEN_ML_HAVE_W4B_LEAVES and -DALIEN_ML_HAVE_C8B_LEAVES");
#else
    char **a = toks + 3;
    int na = ntoks - 3;
    C8bWhVerbSpecDesc sp = {0};
    int64_t vid = c8b_wh_classify_verb((const uint8_t *)verb, (int64_t)strnlen(verb, 26u), na, (uint8_t *)&sp, (int64_t)sizeof(sp));
    if (vid == -1) return rt_wh_err(errcode, "ERR_PARSE", errbuf, errsz, "%s: wrong argument count %d", verb, na);
    if (vid == -3) return rt_wh_err(errcode, "ERR_INVALID_ARG", errbuf, errsz, "WHISPER_ZERO expects slot");
    if (vid == 100) return rt_wh_ensure_module(st, errcode, errbuf, errsz) ? 1 : -1;
    if (vid == 101) {
        RtSlot *dst = NULL;
        uint64_t hs[1];
        if (!rt_wh_slot(st, a[0], false, &dst, &hs[0]))
            return rt_wh_err(errcode, "ERR_INVALID_ARG", errbuf, errsz, "WHISPER_ZERO expects slot");
        if (!rt_cuda_flash_capture_slots(st, hs, 1, errcode, errbuf, errsz)) return -1;
        size_t nb = dst->numel > 0 ? (size_t)dst->numel * rt_dtype_size(dst->dtype) : 0u;
        if (nb == 0u) return 1;
        CUresult r = st->cu.cuMemsetD8Async(dst->dev_ptr, 0, nb, st->cu.stream);
        return (r == CUDA_SUCCESS) ? 1 : rt_wh_err(errcode, "ERR_CUDA", errbuf, errsz, "cuMemsetD8Async failed: %d", (int)r);
    }
    if (vid == 102) return rt_wh_mel_tables(st, a, errcode, errbuf, errsz);
    if (vid == 103) return rt_wh_wav_load(st, a, errcode, errbuf, errsz);
    /* Unknown and wrong-arity kernel verbs report a missing CUDA backend or module first. */
    if (!rt_wh_ensure_module(st, errcode, errbuf, errsz)) return -1;
    if (vid == 0) return 0;
    if (vid == -2) return rt_wh_err(errcode, "ERR_INVALID_ARG", errbuf, errsz, "%s bad args", verb);
    W4bWhReq req = {0};
    W4bWhPlan pl = {0};
    RtSlot *sl[8] = {0};
    uint64_t hs[8] = {0};
    CUdeviceptr dp[8] = {0};
    req.op = sp.op;
    for (int i = 0; i < sp.nsl; ++i) {
        if (!rt_wh_slot(st, a[i], ((sp.opt >> i) & 1u) != 0u, &sl[i], &hs[i]))
            return rt_wh_err(errcode, "ERR_INVALID_ARG", errbuf, errsz, "%s bad args", verb);
        if (sl[i]) {
            dp[i] = sl[i]->dev_ptr;
            req.slots[i] = (W4bWhSlot){ 1u, (uint32_t)sl[i]->dtype, sl[i]->numel, (uint64_t)sl[i]->dev_ptr, (uint64_t)(uintptr_t)sl[i] };
        }
    }
    int ni = sp.ni + ((sp.op == 3u && na == 6) ? 1 : 0);
    for (int i = 0; i < ni; ++i) {
        if (sp.i64_p) {
            if (!rt_parse_i64(a[sp.nsl + i], &req.p[i])) return rt_wh_err(errcode, "ERR_INVALID_ARG", errbuf, errsz, "%s bad args", verb);
        } else {
            int iv = 0;
            if (!rt_parse_int(a[sp.nsl + i], &iv)) return rt_wh_err(errcode, "ERR_INVALID_ARG", errbuf, errsz, "%s bad args", verb);
            req.p[i] = (int64_t)iv;
        }
    }
    if (sp.is_adv) req.p[1] = 1;
    float fv[2] = {0.0f, 0.0f};
    for (int i = 0; i < sp.nf; ++i) {
        char *end = NULL;
        double dv = strtod(a[sp.nsl + sp.ni + i], &end);
        if (!end || *end || !isfinite(dv) || (sp.f_nn && dv < 0.0))
            return rt_wh_err(errcode, "ERR_INVALID_ARG", errbuf, errsz, "%s bad float arg", verb);
        fv[i] = (float)dv;
    }
    int64_t rc = w4b_wh_plan_op((const uint8_t *)&req, (int64_t)sizeof(req), (uint8_t *)&pl, (int64_t)sizeof(pl));
    if (rc < 0) return rt_wh_err(errcode, "ERR_INVALID_ARG", errbuf, errsz, "%s bad args", verb);
    if (rc > 0) return 1;
    uint32_t uv[5] = {(uint32_t)req.p[0], (uint32_t)req.p[1], (uint32_t)req.p[2], (uint32_t)req.p[3], (uint32_t)req.p[4]};
    uint32_t a0 = pl.aux0, a1 = pl.aux1;
    uint64_t u64 = pl.u64_arg;
    int32_t v32 = (int32_t)req.p[0];
    CUdeviceptr op_ptr = (CUdeviceptr)pl.out_ptr;
    void *params[13];
    int np = 0;
    for (int i = 0; i < sp.n_params; ++i) {
        if (sp.op == 17u && uv[0] == 1u && i == 4) continue;
        uint8_t c = sp.p_code[i];
        if (c < 8u) params[np++] = &dp[c];
        else if (c == 8u) params[np++] = &op_ptr;
        else if (c >= 10u && c <= 14u) params[np++] = &uv[c - 10u];
        else if (c == 15u) params[np++] = &a0;
        else if (c == 16u) params[np++] = &a1;
        else if (c == 17u) params[np++] = &u64;
        else if (c == 18u || c == 19u) params[np++] = &fv[c - 18u];
        else params[np++] = &v32;
    }
    int fn_id = (sp.op == 16u) ? RT_WH_FN_CROSS_SPLITK_D64 : (int)pl.fn_id;
    if (rt_wh_launch(st, fn_id, pl.gx, pl.gy, pl.bx, params, hs, sp.nsl, errcode, errbuf, errsz) < 0) return -1;
    if (sp.op == 16u && a1) {
        void *p2[] = {&dp[4], &dp[3], &a0, &uv[4]};
        if (rt_wh_launch(st, RT_WH_FN_CROSS_REDUCE_D64, a0, 1u, 64u, p2, NULL, 0, errcode, errbuf, errsz) < 0) return -1;
    }
    return 1;
#endif
}

#endif /* ALIEN_ML_RT_CUDA_WHISPER_H */
