#ifndef ALIEN_ML_RT_CUDA_OMNI_H
#define ALIEN_ML_RT_CUDA_OMNI_H

/* -------------------------------------------------------------------------
 * Qwen3-Omni native omni-modal kernels (Wave 5 Stream 22)
 *
 * Audio front end and audio-tower kernels for the Qwen3-Omni Thinker plus prefixed
 * bulk W4 MoE loading. Vision and language reuse the VLM_ / Q3_ / L3_ verbs.
 *   OMNI_PREPARE
 *   OMNI_WAV_LOAD path dst                               (host: RIFF PCM16 / f32 mono -> f32 slot; replies "n rate")
 *   OMNI_MEL_FILTERS fb n_fft n_mels sample_rate fmax    (host: slaney mel bank, f32 [n_fft/2+1, n_mels])
 *   OMNI_MEL wav fb mel out n T n_mels                   (Whisper log-mel: reflect-padded Hann STFT, power,
 *                                                         mel, log10, max-8 clamp, (x+4)/4 -> f32 mel + bf16 out)
 *   OMNI_AUDIO_CONV1 mel w b out T n_mels chunk C        (chunked Conv2d(1->C, 3x3, s2, p1) + exact GELU, NHWC)
 *   OMNI_IM2COL_S2 in col nch H W C act                  (3x3/s2/p1 im2col of NHWC, optional exact GELU)
 *   OMNI_FEAT_CF in out nch H W C                        (NHWC -> [nch*W, C*H] channel-major + exact GELU)
 *   OMNI_AUDIO_POS x rows D period                       (x += bf16(per-chunk sinusoid position embedding))
 *   OMNI_WIN_ATTN q k v out N H D win                    (block-diagonal bidirectional attention, head_dim 64)
 *   OMNI_LOAD_MOE_LAYER_W4 fid prefix layer E I D pgu sgu pdn sdn
 *                                                         (host: prefix 0 thinker.model, 1 talker.model)
 *   OMNI_MOE_GROUP topk_ids offs pairs T E K             (group (token, slot) pairs by expert)
 *   OMNI_MOE_W4_GU x pgu sgu offs pairs inter T I D E K  (tensor-core grouped W4A16 gate+up+SiLU, prefill)
 *   OMNI_MOE_W4_DOWN inter pdn sdn topk_w offs pairs dtmp out T D I E K
 *                                                         (tensor-core grouped W4A16 down * weight + K-reduce)
 *   OMNI_VIT_POS x pos grid_h grid_w merge side D        (HF-exact BF16 bilinear ViT position embedding add)
 *   OMNI_LOAD_W4 fid packed scales name1 [.. name8]      (host: MSE-optimal group-128 W4 quantization, rows fused)
 * W4 weights loaded here use omni_quant_w4_mse (12-candidate clip search, never worse than absmax/7 RTN).
 * Every slot operand is checked for residency, dtype, overflow-safe element count and
 * output aliasing; device verbs are stream-ordered and CUDA-Graph capturable after OMNI_PREPARE.
 *
 * Pure-Alien PTX overlay (rt_cuda_omni_ptx.h) is emitted at build time by
 * ext/ml/kernels/emit_ml_ptx.aln from ext/ml/kernels/emit_omni.aln
 * (PTX 7.0, sm_80+; 0 .local, 0 spills, 0 bytes stack frame on sm_80/sm_89/sm_90a/sm_100a/sm_103a).
 * ------------------------------------------------------------------------- */

#include <math.h>
#include <stdarg.h>
#include "rt_common.h"
#include "rt_path_guard.h"

/* Pure-Alien PTX emitted into build-time overlay rt_cuda_omni_ptx.h
 * by ext/ml/kernels/emit_ml_ptx.aln (source: ext/ml/kernels/emit_omni.aln). */
#ifdef ALIEN_ML_HAVE_GENERATED_PTX
#include "rt_cuda_omni_ptx.h"
#endif

enum {
    RT_OMNI_FN_MEL_POWER = 0,
    RT_OMNI_FN_MEL_NORM,
    RT_OMNI_FN_CONV1,
    RT_OMNI_FN_IM2COL,
    RT_OMNI_FN_FEAT_CF,
    RT_OMNI_FN_POS,
    RT_OMNI_FN_WIN_ATTN,
    RT_OMNI_FN_MOE_GROUP,
    RT_OMNI_FN_MOE_GU,
    RT_OMNI_FN_MOE_DOWN,
    RT_OMNI_FN_MOE_REDUCE,
    RT_OMNI_FN_VIT_POS,
    RT_OMNI_FN_QUANT_MSE,
    RT_OMNI_FN_COUNT
};

static const char *const k_rt_omni_names[RT_OMNI_FN_COUNT] = {
    "omni_mel_power", "omni_mel_norm", "omni_audio_conv1", "omni_im2col_s2", "omni_feat_cf",
    "omni_audio_pos", "omni_win_attn", "omni_moe_group", "omni_moe_w4_gu_mma", "omni_moe_w4_down_mma", "omni_moe_reduce",
    "omni_vit_pos", "omni_quant_w4_mse"
};

typedef struct {
    CUcontext owner_ctx;
    CUmodule mod;
    CUfunction fn[RT_OMNI_FN_COUNT];
} RtOmniState;

static void rt_omni_shutdown(RtState *st) {
    RtOmniState *os = st ? (RtOmniState *)st->omni_state : NULL;
    if (!os) return;
    if (os->mod && st->is_cuda && st->cu.loaded && !st->poisoned &&
        !st->cu.is_capturing && !st->cu.capture_stuck && st->cu.cuModuleUnload) {
        (void)st->cu.cuModuleUnload(os->mod);
    } else if (os->mod && (st->cu.is_capturing || st->cu.capture_stuck)) {
        (void)rt_cublas_defer_stuck_handle((void *)os->mod);
    }
    free(os);
    st->omni_state = NULL;
}

/* Parsed device slot operand. */
typedef struct {
    RtSlot *s;
    uint64_t h;
    CUdeviceptr p;
} RtOmniArg;

static int rt_omni_err(char *errcode, const char *code, char *errbuf, size_t errsz, const char *fmt, ...) {
    if (errcode) snprintf(errcode, 64, "%s", code);
    if (errbuf && errsz > 0) {
        va_list ap;
        va_start(ap, fmt);
        vsnprintf(errbuf, errsz, fmt, ap);
        va_end(ap);
    }
    return -1;
}

#define RT_OMNI_BAD(...) rt_omni_err(errcode, "ERR_INVALID_ARG", errbuf, errsz, __VA_ARGS__)

static bool rt_omni_ensure_module(RtState *st, char *errcode, char *errbuf, size_t errsz) {
    if (!st->is_cuda || !st->cu.loaded || st->cu.is_mock) {
        rt_omni_err(errcode, "ERR_NO_CUDA", errbuf, errsz, "OMNI kernels require a physical CUDA backend");
        return false;
    }
    RtOmniState *os = (RtOmniState *)st->omni_state;
    if (os && os->mod && os->owner_ctx == st->cu.ctx) return true;
    if (st->cu.is_capturing) {
        rt_omni_err(errcode, "ERR_CAPTURE", errbuf, errsz, "call OMNI_PREPARE before CUDA Graph capture");
        return false;
    }
#ifndef ALIEN_ML_HAVE_GENERATED_PTX
    rt_omni_err(errcode, "ERR_NO_CUDA", errbuf, errsz, "omni built without generated PTX overlay");
    return false;
#else
    if (!os) {
        os = (RtOmniState *)calloc(1, sizeof(*os));
        if (!os) {
            rt_omni_err(errcode, "ERR_OOM", errbuf, errsz, "OMNI state allocation failed");
            return false;
        }
        st->omni_state = os;
    }
    if (os->mod && st->cu.cuModuleUnload && !st->poisoned) (void)st->cu.cuModuleUnload(os->mod);
    memset(os, 0, sizeof(*os));
    CUresult r = st->cu.cuModuleLoadDataEx(&os->mod, RT_OMNI_PTX, 0, NULL, NULL);
    if (r != CUDA_SUCCESS || !os->mod) {
        rt_omni_err(errcode, "ERR_CUDA", errbuf, errsz, "cuModuleLoadDataEx(omni) failed: %d", (int)r);
        return false;
    }
    for (int i = 0; i < RT_OMNI_FN_COUNT; ++i) {
        r = st->cu.cuModuleGetFunction(&os->fn[i], os->mod, k_rt_omni_names[i]);
        if (r != CUDA_SUCCESS || !os->fn[i]) {
            st->cu.cuModuleUnload(os->mod);
            memset(os, 0, sizeof(*os));
            rt_omni_err(errcode, "ERR_CUDA", errbuf, errsz, "cuModuleGetFunction(%s) failed: %d", k_rt_omni_names[i], (int)r);
            return false;
        }
    }
    os->owner_ctx = st->cu.ctx;
    return true;
#endif
}

/* *out = a * b * c with overflow detection; false on overflow or a negative operand. */
static bool rt_omni_mul3(int64_t a, int64_t b, int64_t c, int64_t *out) {
    int64_t t;
    if (a < 0 || b < 0 || c < 0) return false;
    if (__builtin_mul_overflow(a, b, &t) || __builtin_mul_overflow(t, c, &t)) return false;
    *out = t;
    return true;
}

/* Parses a device slot of dtype dt holding at least need elements. */
static bool rt_omni_slot(RtState *st, const char *tok, RtDtype dt, int64_t need, RtOmniArg *o) {
    uint64_t h = 0;
    memset(o, 0, sizeof(*o));
    if (!rt_parse_u64(tok, &h) || h == 0) return false;
    RtSlot *s = rt_lookup_handle(st, h);
    if (!s || !s->is_cuda || s->dtype != dt || need < 1 || s->numel < need || !s->dev_ptr) return false;
    o->s = s;
    o->h = h;
    o->p = s->dev_ptr;
    return true;
}

/* True when two operands share any device bytes. */
static bool rt_omni_overlap(const RtOmniArg *a, const RtOmniArg *b) {
    if (!a->s || !b->s) return false;
    uint64_t a0 = (uint64_t)a->s->dev_ptr, a1 = a0 + (uint64_t)a->s->nbytes;
    uint64_t b0 = (uint64_t)b->s->dev_ptr, b1 = b0 + (uint64_t)b->s->nbytes;
    return a0 < b1 && b0 < a1;
}

static bool rt_omni_ints(char **a, int n, int *out) {
    for (int i = 0; i < n; ++i)
        if (!rt_parse_int(a[i], &out[i])) return false;
    return true;
}

static int rt_omni_launch(RtState *st, int fn, unsigned gx, unsigned gy, unsigned bx, void **params,
                          const RtOmniArg *const *ops, int nops, char *errcode, char *errbuf, size_t errsz) {
    uint64_t hs[8];
    if (nops > 8) return rt_omni_err(errcode, "ERR_INTERNAL", errbuf, errsz, "too many captured operands");
    for (int i = 0; i < nops; ++i) hs[i] = ops[i]->h;
    if (gx == 0 || gx > 0x7fffffffu || gy == 0 || gy > 65535u) return RT_OMNI_BAD("%s: empty or oversized grid", k_rt_omni_names[fn]);
    if (!rt_cuda_flash_capture_slots(st, hs, nops, errcode, errbuf, errsz)) return -1;
    RtOmniState *os = (RtOmniState *)st->omni_state;
    CUresult r = st->cu.cuLaunchKernel(os->fn[fn], gx, gy, 1u, bx, 1u, 1u, 0u, st->cu.stream, params, NULL);
    if (r != CUDA_SUCCESS) return rt_omni_err(errcode, "ERR_CUDA", errbuf, errsz, "omni kernel %s launch failed: %d",
                                              k_rt_omni_names[fn], (int)r);
    st->cuda_launches++;
    return 1;
}

/* ----------------------------- host-side verbs ----------------------------- */

static uint32_t rt_omni_le32(const unsigned char *p) {
    return (uint32_t)p[0] | ((uint32_t)p[1] << 8) | ((uint32_t)p[2] << 16) | ((uint32_t)p[3] << 24);
}

static uint16_t rt_omni_le16(const unsigned char *p) { return (uint16_t)(p[0] | (p[1] << 8)); }

/* Parses a RIFF/WAVE image (mono PCM16 or IEEE f32); on success sets data, nsamp, fmt and rate. */
static bool rt_omni_parse_wav(const unsigned char *buf, size_t len, const unsigned char **data, uint64_t *nsamp,
                              int *fmt, uint32_t *rate) {
    if (!buf || !data || !nsamp || !fmt || !rate) return false;
    if (len < 12u || memcmp(buf, "RIFF", 4) != 0 || memcmp(buf + 8, "WAVE", 4) != 0) return false;
    size_t off = 12u;
    bool have_fmt = false;
    uint16_t bits = 0;
    while (len - off >= 8u) {
        uint32_t csz = rt_omni_le32(buf + off + 4u);
        size_t body = off + 8u;
        if ((uint64_t)csz > (uint64_t)(len - body)) return false;
        if (memcmp(buf + off, "fmt ", 4) == 0) {
            if (csz < 16u) return false;
            uint16_t af = rt_omni_le16(buf + body), ch = rt_omni_le16(buf + body + 2u);
            *rate = rt_omni_le32(buf + body + 4u);
            bits = rt_omni_le16(buf + body + 14u);
            if (ch != 1u || !((af == 1u && bits == 16u) || (af == 3u && bits == 32u))) return false;
            *fmt = af;
            have_fmt = true;
        } else if (memcmp(buf + off, "data", 4) == 0) {
            if (!have_fmt || bits == 0u) return false;
            *data = buf + body;
            *nsamp = (uint64_t)csz / (uint64_t)(bits / 8u);
            return *rate >= 8000u && *rate <= 192000u;
        }
        size_t pad = (size_t)(csz & 1u);
        if (pad > len - body - (size_t)csz) break;
        off = body + (size_t)csz + pad;
    }
    return false;
}

/* OMNI_WAV_LOAD path dst: path-guarded read of a mono PCM16/f32 WAV into f32 dst; replies "n rate". */
static int rt_omni_wav_load(RtState *st, char **a, char *payload, size_t psz, char *errcode, char *errbuf, size_t errsz) {
    if (st->cu.is_capturing) return rt_omni_err(errcode, "ERR_CAPTURE", errbuf, errsz, "OMNI_WAV_LOAD outside capture");
    uint64_t h = 0;
    RtSlot *dst = rt_parse_u64(a[1], &h) && h ? rt_lookup_handle(st, h) : NULL;
    if (!dst || !dst->is_cuda || dst->dtype != DT_F32 || dst->numel < 1) return RT_OMNI_BAD("OMNI_WAV_LOAD: bad f32 dst slot");
    RtPathRef ref;
    const char *pcode = NULL, *pmsg = NULL;
    if (!rt_pg_resolve(st, a[0], false, &ref, &pcode, &pmsg))
        return rt_omni_err(errcode, pcode ? pcode : "ERR_INVALID_ARG", errbuf, errsz, "OMNI_WAV_LOAD: %s", pmsg ? pmsg : "bad path");
    int fd = rt_pg_open_read(&ref);
    rt_pg_release(&ref);
    if (fd < 0) return rt_omni_err(errcode, "ERR_IO", errbuf, errsz, "OMNI_WAV_LOAD: %s", RT_PG_MSG_OPEN);
    struct stat sb;
    if (fstat(fd, &sb) != 0 || !S_ISREG(sb.st_mode) || sb.st_size < 44 || sb.st_size > (off_t)(512u << 20)) {
        close(fd);
        return RT_OMNI_BAD("OMNI_WAV_LOAD: not a regular WAV file of 44 B .. 512 MiB");
    }
    size_t len = (size_t)sb.st_size, got = 0;
    unsigned char *buf = (unsigned char *)malloc(len);
    while (buf && got < len) {
        ssize_t r = read(fd, buf + got, len - got);
        if (r < 0 && errno == EINTR) continue;
        if (r <= 0) break;
        got += (size_t)r;
    }
    close(fd);
    const unsigned char *data = NULL;
    uint64_t ns = 0;
    int fmt = 0;
    uint32_t rate = 0;
    if (!buf || got != len || !rt_omni_parse_wav(buf, len, &data, &ns, &fmt, &rate) || ns < 1 ||
        ns > (uint64_t)dst->numel) {
        free(buf);
        return RT_OMNI_BAD("OMNI_WAV_LOAD: expected a mono PCM16/f32 RIFF WAV that fits the dst slot");
    }
    float *pcm = (float *)malloc((size_t)ns * sizeof(float));
    if (!pcm) {
        free(buf);
        return rt_omni_err(errcode, "ERR_OOM", errbuf, errsz, "OMNI_WAV_LOAD: host buffer allocation failed");
    }
    for (uint64_t i = 0; i < ns; ++i) {
        if (fmt == 1) {
            pcm[i] = (float)(int16_t)rt_omni_le16(data + 2u * i) / 32768.0f;
        } else {
            uint32_t bitsv = rt_omni_le32(data + 4u * i);
            float f;
            memcpy(&f, &bitsv, 4);
            pcm[i] = isfinite(f) ? f : 0.0f;
        }
    }
    free(buf);
    CUresult r = st->cu.cuMemcpyHtoD_v2(dst->dev_ptr, pcm, (size_t)ns * sizeof(float));
    free(pcm);
    if (r != CUDA_SUCCESS) return rt_omni_err(errcode, "ERR_CUDA", errbuf, errsz, "OMNI_WAV_LOAD upload failed: %d", (int)r);
    snprintf(payload, psz, "%" PRIu64 " %u", ns, rate);
    return 1;
}

static double rt_omni_hz_to_mel(double f) {
    return f >= 1000.0 ? 15.0 + log(f / 1000.0) * (27.0 / log(6.4)) : 3.0 * f / 200.0;
}

static double rt_omni_mel_to_hz(double m) {
    return m >= 15.0 ? 1000.0 * exp(log(6.4) / 27.0 * (m - 15.0)) : 200.0 * m / 3.0;
}

/* OMNI_MEL_FILTERS fb n_fft n_mels sample_rate fmax: slaney-normalized slaney-scale mel bank (fmin 0), f32 [n_fft/2+1, n_mels]. */
static int rt_omni_mel_filters(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    int v[4];
    if (st->cu.is_capturing) return rt_omni_err(errcode, "ERR_CAPTURE", errbuf, errsz, "OMNI_MEL_FILTERS outside capture");
    if (!rt_omni_ints(a + 1, 4, v) || v[0] != 400 || v[1] < 1 || v[1] > 256 || v[2] < 8000 || v[2] > 192000 ||
        v[3] < 1 || v[3] > v[2] / 2)
        return RT_OMNI_BAD("OMNI_MEL_FILTERS expects fb n_fft(400) n_mels(1..256) sample_rate fmax(<= rate/2)");
    const int nf = v[0] / 2 + 1, nm = v[1];
    RtOmniArg fb;
    if (!rt_omni_slot(st, a[0], DT_F32, (int64_t)nf * nm, &fb)) return RT_OMNI_BAD("OMNI_MEL_FILTERS: bad f32 fb slot");
    double *hz = (double *)malloc((size_t)(nm + 2) * sizeof(double));
    float *bank = (float *)malloc((size_t)nf * (size_t)nm * sizeof(float));
    if (!hz || !bank) {
        free(hz);
        free(bank);
        return rt_omni_err(errcode, "ERR_OOM", errbuf, errsz, "OMNI_MEL_FILTERS: host allocation failed");
    }
    const double m0 = rt_omni_hz_to_mel(0.0), m1 = rt_omni_hz_to_mel((double)v[3]);
    for (int i = 0; i < nm + 2; ++i) hz[i] = rt_omni_mel_to_hz(m0 + (m1 - m0) * (double)i / (double)(nm + 1));
    for (int k = 0; k < nf; ++k) {
        const double fk = (double)(v[2] / 2) * (double)k / (double)(nf - 1);
        for (int m = 0; m < nm; ++m) {
            const double down = (fk - hz[m]) / (hz[m + 1] - hz[m]);
            const double up = (hz[m + 2] - fk) / (hz[m + 2] - hz[m + 1]);
            double w = down < up ? down : up;
            if (w < 0.0) w = 0.0;
            bank[(size_t)k * (size_t)nm + (size_t)m] = (float)(w * 2.0 / (hz[m + 2] - hz[m]));
        }
    }
    CUresult r = st->cu.cuMemcpyHtoD_v2(fb.p, bank, (size_t)nf * (size_t)nm * sizeof(float));
    free(hz);
    free(bank);
    return r == CUDA_SUCCESS ? 1 : rt_omni_err(errcode, "ERR_CUDA", errbuf, errsz, "OMNI_MEL_FILTERS upload failed: %d", (int)r);
}

/* ----------------------------- device verbs ----------------------------- */

/* OMNI_MEL wav fb mel out n T n_mels */
static int rt_omni_mel(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    int v[3];
    if (!rt_omni_ints(a + 4, 3, v) || v[0] < 401 || v[0] > 536870912 || v[1] < 1 || v[1] != v[0] / 160 || v[2] < 1 || v[2] > 256)
        return RT_OMNI_BAD("OMNI_MEL expects wav fb mel out n(401..536870912) T(n/160) n_mels(1..256)");
    int64_t cnt = 0;
    if (!rt_omni_mul3(v[1], v[2], 1, &cnt) || cnt > 0x7fffffffll) return RT_OMNI_BAD("OMNI_MEL: mel size overflow");
    RtOmniArg w, fb, mel, out;
    if (!rt_omni_slot(st, a[0], DT_F32, v[0], &w) || !rt_omni_slot(st, a[1], DT_F32, 201ll * v[2], &fb) ||
        !rt_omni_slot(st, a[2], DT_F32, cnt, &mel) || !rt_omni_slot(st, a[3], DT_BF16, cnt, &out) ||
        rt_omni_overlap(&mel, &w) || rt_omni_overlap(&mel, &fb) || rt_omni_overlap(&out, &w) ||
        rt_omni_overlap(&out, &fb) || rt_omni_overlap(&out, &mel))
        return RT_OMNI_BAD("OMNI_MEL: dtype/shape/aliasing mismatch");
    if (!rt_omni_ensure_module(st, errcode, errbuf, errsz)) return -1;
    uint32_t n = (uint32_t)v[0], T = (uint32_t)v[1], nm = (uint32_t)v[2], c32 = (uint32_t)cnt;
    void *p1[] = {&w.p, &n, &fb.p, &mel.p, &T, &nm};
    const RtOmniArg *o1[] = {&w, &fb, &mel};
    if (rt_omni_launch(st, RT_OMNI_FN_MEL_POWER, T, 1u, 256u, p1, o1, 3, errcode, errbuf, errsz) < 0) return -1;
    void *p2[] = {&mel.p, &c32, &out.p};
    const RtOmniArg *o2[] = {&mel, &out};
    return rt_omni_launch(st, RT_OMNI_FN_MEL_NORM, 1u, 1u, 1024u, p2, o2, 2, errcode, errbuf, errsz);
}

/* OMNI_AUDIO_CONV1 mel w b out T n_mels chunk C */
static int rt_omni_conv1(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    int v[4];
    if (!rt_omni_ints(a + 4, 4, v) || v[0] < 1 || v[0] > 1000000 || v[1] < 3 || v[1] > 256 || v[2] < 8 ||
        v[2] > 4096 || v[3] < 1 || v[3] > 4096)
        return RT_OMNI_BAD("OMNI_AUDIO_CONV1 expects mel w b out T n_mels chunk C");
    const int64_t T = v[0], nm = v[1], ck = v[2], C = v[3];
    const int64_t nch = (T + ck - 1) / ck, W = T < ck ? T : ck;
    const int64_t H1 = (nm - 1) / 2 + 1, W1 = (W - 1) / 2 + 1;
    int64_t pix = 0, need = 0;
    if (!rt_omni_mul3(nch, H1, W1, &pix) || !rt_omni_mul3(pix, C, 1, &need) || pix > 0x7fffffffll)
        return RT_OMNI_BAD("OMNI_AUDIO_CONV1: output size overflow");
    RtOmniArg mel, w, b, out;
    if (!rt_omni_slot(st, a[0], DT_BF16, T * nm, &mel) || !rt_omni_slot(st, a[1], DT_BF16, C * 9, &w) ||
        !rt_omni_slot(st, a[2], DT_BF16, C, &b) || !rt_omni_slot(st, a[3], DT_BF16, need, &out) ||
        rt_omni_overlap(&out, &mel) || rt_omni_overlap(&out, &w) || rt_omni_overlap(&out, &b))
        return RT_OMNI_BAD("OMNI_AUDIO_CONV1: dtype/shape/aliasing mismatch");
    if (!rt_omni_ensure_module(st, errcode, errbuf, errsz)) return -1;
    uint32_t uT = (uint32_t)T, unm = (uint32_t)nm, uck = (uint32_t)ck, uW = (uint32_t)W;
    uint32_t uH1 = (uint32_t)H1, uW1 = (uint32_t)W1, uC = (uint32_t)C;
    void *p[] = {&mel.p, &uT, &unm, &uck, &uW, &w.p, &b.p, &out.p, &uH1, &uW1, &uC};
    const RtOmniArg *o[] = {&mel, &w, &b, &out};
    return rt_omni_launch(st, RT_OMNI_FN_CONV1, (unsigned)pix, 1u, 128u, p, o, 4, errcode, errbuf, errsz);
}

/* OMNI_IM2COL_S2 in col nch H W C act */
static int rt_omni_im2col(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    int v[5];
    if (!rt_omni_ints(a + 2, 5, v) || v[0] < 1 || v[1] < 1 || v[2] < 1 || v[3] < 1 || v[3] > 4096 ||
        (v[4] != 0 && v[4] != 1))
        return RT_OMNI_BAD("OMNI_IM2COL_S2 expects in col nch H W C act(0|1)");
    const int64_t nch = v[0], H = v[1], W = v[2], C = v[3];
    const int64_t Ho = (H - 1) / 2 + 1, Wo = (W - 1) / 2 + 1;
    int64_t rows = 0, need_in = 0, need_col = 0, t = 0;
    if (!rt_omni_mul3(nch, Ho, Wo, &rows) || rows > 0x7fffffffll || !rt_omni_mul3(nch, H, W, &t) ||
        !rt_omni_mul3(t, C, 1, &need_in) || !rt_omni_mul3(rows, C, 9, &need_col))
        return RT_OMNI_BAD("OMNI_IM2COL_S2: size overflow");
    RtOmniArg in, col;
    if (!rt_omni_slot(st, a[0], DT_BF16, need_in, &in) || !rt_omni_slot(st, a[1], DT_BF16, need_col, &col) ||
        rt_omni_overlap(&in, &col))
        return RT_OMNI_BAD("OMNI_IM2COL_S2: dtype/shape/aliasing mismatch");
    if (!rt_omni_ensure_module(st, errcode, errbuf, errsz)) return -1;
    uint32_t uH = (uint32_t)H, uW = (uint32_t)W, uC = (uint32_t)C, uHo = (uint32_t)Ho, uWo = (uint32_t)Wo, act = (uint32_t)v[4];
    void *p[] = {&in.p, &col.p, &uH, &uW, &uC, &uHo, &uWo, &act};
    const RtOmniArg *o[] = {&in, &col};
    return rt_omni_launch(st, RT_OMNI_FN_IM2COL, (unsigned)rows, 1u, 256u, p, o, 2, errcode, errbuf, errsz);
}

/* OMNI_FEAT_CF in out nch H W C */
static int rt_omni_feat_cf(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    int v[4];
    if (!rt_omni_ints(a + 2, 4, v) || v[0] < 1 || v[1] < 1 || v[1] > 4096 || v[2] < 1 || v[3] < 1 || v[3] > 4096)
        return RT_OMNI_BAD("OMNI_FEAT_CF expects in out nch H W C");
    int64_t rows = 0, need = 0;
    if (!rt_omni_mul3(v[0], v[2], 1, &rows) || rows > 0x7fffffffll || !rt_omni_mul3(rows, v[1], v[3], &need))
        return RT_OMNI_BAD("OMNI_FEAT_CF: size overflow");
    RtOmniArg in, out;
    if (!rt_omni_slot(st, a[0], DT_BF16, need, &in) || !rt_omni_slot(st, a[1], DT_BF16, need, &out) ||
        rt_omni_overlap(&in, &out))
        return RT_OMNI_BAD("OMNI_FEAT_CF: dtype/shape/aliasing mismatch");
    if (!rt_omni_ensure_module(st, errcode, errbuf, errsz)) return -1;
    uint32_t uH = (uint32_t)v[1], uW = (uint32_t)v[2], uC = (uint32_t)v[3];
    void *p[] = {&in.p, &out.p, &uH, &uW, &uC};
    const RtOmniArg *o[] = {&in, &out};
    return rt_omni_launch(st, RT_OMNI_FN_FEAT_CF, (unsigned)rows, 1u, 256u, p, o, 2, errcode, errbuf, errsz);
}

/* OMNI_AUDIO_POS x rows D period */
static int rt_omni_pos(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    int v[3];
    if (!rt_omni_ints(a + 1, 3, v) || v[0] < 1 || v[1] < 4 || v[1] > 16384 || (v[1] & 1) || v[2] < 1 || v[2] > 65536)
        return RT_OMNI_BAD("OMNI_AUDIO_POS expects x rows D(even, 4..16384) period");
    int64_t need = 0;
    RtOmniArg x;
    if (!rt_omni_mul3(v[0], v[1], 1, &need) || !rt_omni_slot(st, a[0], DT_BF16, need, &x))
        return RT_OMNI_BAD("OMNI_AUDIO_POS: dtype/shape mismatch");
    if (!rt_omni_ensure_module(st, errcode, errbuf, errsz)) return -1;
    /* SinusoidsPositionEmbedding: inv_j = exp(-(log(10000) / (D/2 - 1)) * j) with the scalar cast to f32. */
    float ninc = (float)(-(log(10000.0) / (double)(v[1] / 2 - 1)));
    uint32_t ur = (uint32_t)v[0], uD = (uint32_t)v[1], up = (uint32_t)v[2];
    void *p[] = {&x.p, &ur, &uD, &up, &ninc};
    const RtOmniArg *o[] = {&x};
    return rt_omni_launch(st, RT_OMNI_FN_POS, ur, 1u, 256u, p, o, 1, errcode, errbuf, errsz);
}

/* OMNI_WIN_ATTN q k v out N H D win */
static int rt_omni_win_attn(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    int v[4];
    if (!rt_omni_ints(a + 4, 4, v) || v[0] < 1 || v[0] > 1000000 || v[1] < 1 || v[1] > 65535 ||
        v[2] != v[1] * 64 || v[3] < 1 || v[3] > 128)
        return RT_OMNI_BAD("OMNI_WIN_ATTN expects q k v out N H D(H*64) win(1..128)");
    int64_t need = 0;
    if (!rt_omni_mul3(v[0], v[2], 1, &need)) return RT_OMNI_BAD("OMNI_WIN_ATTN: size overflow");
    RtOmniArg q, k, vv, o;
    if (!rt_omni_slot(st, a[0], DT_BF16, need, &q) || !rt_omni_slot(st, a[1], DT_BF16, need, &k) ||
        !rt_omni_slot(st, a[2], DT_BF16, need, &vv) || !rt_omni_slot(st, a[3], DT_BF16, need, &o) ||
        rt_omni_overlap(&o, &q) || rt_omni_overlap(&o, &k) || rt_omni_overlap(&o, &vv))
        return RT_OMNI_BAD("OMNI_WIN_ATTN: dtype/shape/aliasing mismatch");
    if (!rt_omni_ensure_module(st, errcode, errbuf, errsz)) return -1;
    uint32_t uN = (uint32_t)v[0], ld = (uint32_t)v[2], win = (uint32_t)v[3];
    float scale = 0.125f;
    unsigned nwin = (unsigned)((uN + win - 1u) / win);
    void *p[] = {&q.p, &k.p, &vv.p, &o.p, &uN, &ld, &win, &scale};
    const RtOmniArg *ops[] = {&q, &k, &vv, &o};
    return rt_omni_launch(st, RT_OMNI_FN_WIN_ATTN, nwin, (unsigned)v[1], 128u, p, ops, 4, errcode, errbuf, errsz);
}

/* OMNI_LOAD_MOE_LAYER_W4 fid prefix layer E I D gu_packed gu_scales dn_packed dn_scales
 * Streams & W4T-quantizes all E experts of "<prefix>.layers.<layer>.mlp.experts.*" in one RPC
 * (prefix 0: thinker.model, 1: talker.model). */
static int rt_omni_load_moe_layer_w4(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    static const char *const prefixes[2] = {"thinker.model", "talker.model"};
    if (st->cu.is_capturing) return rt_omni_err(errcode, "ERR_CAPTURE", errbuf, errsz, "OMNI_LOAD_MOE_LAYER_W4 outside capture");
    if (!rt_st_cuda_ok(st) || !rt_w4t_supported(st))
        return rt_omni_err(errcode, "ERR_UNSUPPORTED", errbuf, errsz, "OMNI_LOAD_MOE_LAYER_W4 requires an sm_80+ CUDA device");
    RtStState *s = rt_st_state(st);
    RtStFile *f = s ? rt_st_file(s, a[0]) : NULL;
    int v[5];
    RtSlot *pgu, *sgu, *pdn, *sdn;
    if (!f || !rt_omni_ints(a + 1, 5, v) || v[0] < 0 || v[0] > 1 || v[1] < 0 || v[1] > 4096 || v[2] < 1 || v[2] > 256 ||
        v[3] < 128 || (v[3] & 127) || v[3] > 65536 || v[4] < 128 || (v[4] & 127) || v[4] > 65536 ||
        !rt_l3_slot(st, a[6], false, &pgu) || !rt_l3_slot(st, a[7], false, &sgu) ||
        !rt_l3_slot(st, a[8], false, &pdn) || !rt_l3_slot(st, a[9], false, &sdn))
        return RT_OMNI_BAD("OMNI_LOAD_MOE_LAYER_W4 expects fid prefix(0|1) layer E I(%%128) D(%%128) pgu sgu pdn sdn");
    const char *pfx = prefixes[v[0]];
    const int layer = v[1], E = v[2];
    uint32_t uI = (uint32_t)v[3], uD = (uint32_t)v[4], u2I = 2u * uI, g128 = 128u;
    uint64_t gu_words = rt_w4t_packed_words(u2I, uD), dn_words = rt_w4t_packed_words(uD, uI);
    uint64_t gu_sc = (uint64_t)u2I * (uint64_t)(uD / 128u), dn_sc = (uint64_t)uD * (uint64_t)(uI / 128u);
    if (!rt_l3_fits(pgu, DT_U32, (uint64_t)(uint32_t)E * gu_words) || !rt_l3_fits(sgu, DT_F32, (uint64_t)(uint32_t)E * gu_sc) ||
        !rt_l3_fits(pdn, DT_U32, (uint64_t)(uint32_t)E * dn_words) || !rt_l3_fits(sdn, DT_F32, (uint64_t)(uint32_t)E * dn_sc) ||
        rt_l3_overlap(pgu, sgu) || rt_l3_overlap(pgu, pdn) || rt_l3_overlap(pgu, sdn) || rt_l3_overlap(sgu, pdn) ||
        rt_l3_overlap(sgu, sdn) || rt_l3_overlap(pdn, sdn))
        return RT_OMNI_BAD("OMNI_LOAD_MOE_LAYER_W4: destination buffer shape/aliasing mismatch");
    if (!rt_st_ensure_module(st, s, errcode, errbuf, errsz) || !rt_w4t_ensure_module(st, errcode, errbuf, errsz) ||
        !rt_omni_ensure_module(st, errcode, errbuf, errsz))
        return -1;
    uint64_t raw_bytes = (uint64_t)uI * (uint64_t)uD * 4u;
    uint64_t code_words = (uint64_t)u2I * (uint64_t)(uD / 8u);
    CUdeviceptr raw = 0, cbuf = 0, err = 0;
    size_t raw_alloc = 0, cbuf_alloc = 0, err_alloc = 0;
    bool ok = rt_cuda_alloc_dev(st, (size_t)raw_bytes, &raw, &raw_alloc) &&
              rt_cuda_alloc_dev(st, (size_t)(code_words * 4u), &cbuf, &cbuf_alloc) &&
              rt_cuda_alloc_dev(st, 4, &err, &err_alloc);
    if (!ok) rt_omni_err(errcode, "ERR_OOM", errbuf, errsz, "OMNI_LOAD_MOE_LAYER_W4: temporary allocation failed");
    if (ok && st->cu.cuMemsetD32Async(err, 0u, 1, st->cu.stream) != CUDA_SUCCESS) {
        rt_omni_err(errcode, "ERR_CUDA", errbuf, errsz, "OMNI_LOAD_MOE_LAYER_W4: cuMemsetD32Async failed");
        ok = false;
    }
    char nm[3][192];
    static const char *const proj[3] = {"gate", "up", "down"};
    for (int e = 0; ok && e < E; ++e) {
        int idx[3];
        const RtStTensor *ten[3];
        int sdt[3];
        for (int p = 0; p < 3; ++p) {
            snprintf(nm[p], sizeof(nm[p]), "%s.layers.%d.mlp.experts.%d.%s_proj.weight", pfx, layer, e, proj[p]);
            idx[p] = rt_st_lookup(f, nm[p]);
            if (idx[p] < 0) break;
            ten[p] = &f->tensors[idx[p]];
            int rtd = rt_st_dtypes[ten[p]->dtype].rt;
            sdt[p] = rtd >= 0 ? rt_st_float_code((RtDtype)rtd) : -1;
        }
        if (idx[0] < 0 || idx[1] < 0 || idx[2] < 0) {
            rt_omni_err(errcode, "ERR_NOT_FOUND", errbuf, errsz, "OMNI_LOAD_MOE_LAYER_W4: missing expert %d of layer %d", e, layer);
            ok = false;
            break;
        }
        if (ten[0]->rank != 2 || ten[1]->rank != 2 || ten[2]->rank != 2 || sdt[0] < 0 || sdt[1] < 0 || sdt[2] < 0 ||
            ten[0]->shape[0] != uI || ten[0]->shape[1] != uD || ten[1]->shape[0] != uI || ten[1]->shape[1] != uD ||
            ten[2]->shape[0] != uD || ten[2]->shape[1] != uI) {
            RT_OMNI_BAD("OMNI_LOAD_MOE_LAYER_W4: bad shape/dtype for expert %d of layer %d", e, layer);
            ok = false;
            break;
        }
        CUdeviceptr dgu = pgu->dev_ptr + (uint64_t)(uint32_t)e * gu_words * 4u;
        CUdeviceptr dsgu = sgu->dev_ptr + (uint64_t)(uint32_t)e * gu_sc * 4u;
        CUdeviceptr ddn = pdn->dev_ptr + (uint64_t)(uint32_t)e * dn_words * 4u;
        CUdeviceptr dsdn = sdn->dev_ptr + (uint64_t)(uint32_t)e * dn_sc * 4u;
        for (int p = 0; ok && p < 2; ++p) {
            const RtStShard *sh = &f->shards[ten[p]->shard];
            ok = rt_st_upload(st, s, sh, sh->data_off + ten[p]->begin, ten[p]->end - ten[p]->begin, raw, NULL,
                              errcode, errbuf, errsz);
            if (ok) {
                uint32_t roff = p == 0 ? 0u : uI;
                void *qp[] = {&raw, &sdt[p], &cbuf, &dsgu, &uI, &uD, &roff, &err};
                ok = rt_st_launch(st, ((RtOmniState *)st->omni_state)->fn[RT_OMNI_FN_QUANT_MSE], (uint64_t)uI * (uD / g128) * 32u, qp,
                                  errcode, errbuf, errsz) > 0;
            }
        }
        if (ok) {
            void *pp[] = {&cbuf, &dgu, &u2I, &uD, &uD};
            ok = rt_st_launch(st, st->cu.fn_w4t_pack, gu_words, pp, errcode, errbuf, errsz) > 0;
        }
        const RtStShard *shd = &f->shards[ten[2]->shard];
        if (ok) ok = rt_st_upload(st, s, shd, shd->data_off + ten[2]->begin, ten[2]->end - ten[2]->begin, raw, NULL,
                                  errcode, errbuf, errsz);
        if (ok) {
            uint32_t roff = 0u;
            void *qp[] = {&raw, &sdt[2], &cbuf, &dsdn, &uD, &uI, &roff, &err};
            ok = rt_st_launch(st, ((RtOmniState *)st->omni_state)->fn[RT_OMNI_FN_QUANT_MSE], (uint64_t)uD * (uI / g128) * 32u, qp,
                              errcode, errbuf, errsz) > 0;
        }
        if (ok) {
            void *pp[] = {&cbuf, &ddn, &uD, &uI, &uI};
            ok = rt_st_launch(st, st->cu.fn_w4t_pack, dn_words, pp, errcode, errbuf, errsz) > 0;
        }
    }
    uint32_t flag = 0;
    if (ok) {
        bool cp = st->cu.cuMemcpyDtoHAsync_v2 && st->cu.cuMemcpyDtoHAsync_v2(&flag, err, 4, st->cu.stream) == CUDA_SUCCESS;
        CUresult sr = cp ? rt_cuda_sync(st) : CUDA_SUCCESS;
        if (!cp || sr != CUDA_SUCCESS) {
            st->poisoned = true;
            rt_omni_err(errcode, "ERR_SESSION_POISONED", errbuf, errsz, "OMNI_LOAD_MOE_LAYER_W4: error-flag readback failed");
            ok = false;
        } else if (flag) {
            RT_OMNI_BAD("OMNI_LOAD_MOE_LAYER_W4: non-finite expert weights in layer %d", layer);
            ok = false;
        }
    }
    if (!ok && !st->poisoned && (raw || cbuf || err)) (void)rt_cuda_sync(st);
    if (raw) rt_cuda_free_dev(st, raw, raw_alloc);
    if (cbuf) rt_cuda_free_dev(st, cbuf, cbuf_alloc);
    if (err) rt_cuda_free_dev(st, err, err_alloc);
    if (ok) s->tensors_loaded += (uint64_t)(uint32_t)E * 3u;
    return ok ? 1 : -1;
}

/* Optional u32/i32 group buffer of at least need elements. */
static bool rt_omni_slot_u32(RtState *st, const char *tok, int64_t need, RtOmniArg *o) {
    if (rt_omni_slot(st, tok, DT_U32, need, o)) return true;
    return rt_omni_slot(st, tok, DT_I32, need, o);
}

/* OMNI_MOE_GROUP topk_ids offs pairs T E K: groups the T*K (token, slot) pairs by expert. */
static int rt_omni_moe_group(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    int v[3];
    int64_t total = 0;
    if (!rt_omni_ints(a + 3, 3, v) || v[0] < 1 || v[1] < 1 || v[1] > 256 || v[2] < 1 || v[2] > v[1] ||
        !rt_omni_mul3(v[0], v[2], 1, &total) || total > 0x7fffffffll)
        return RT_OMNI_BAD("OMNI_MOE_GROUP expects topk_ids offs pairs T E(1..256) K(1..E)");
    RtOmniArg ids, offs, pairs;
    if (!rt_omni_slot(st, a[0], DT_I32, total, &ids) || !rt_omni_slot_u32(st, a[1], (int64_t)v[1] + 1, &offs) ||
        !rt_omni_slot_u32(st, a[2], total, &pairs) || rt_omni_overlap(&offs, &pairs) || rt_omni_overlap(&offs, &ids) ||
        rt_omni_overlap(&pairs, &ids))
        return RT_OMNI_BAD("OMNI_MOE_GROUP: dtype/shape/aliasing mismatch");
    if (!rt_omni_ensure_module(st, errcode, errbuf, errsz)) return -1;
    uint32_t ut = (uint32_t)total, ue = (uint32_t)v[1];
    void *p[] = {&ids.p, &offs.p, &pairs.p, &ut, &ue};
    const RtOmniArg *o[] = {&ids, &offs, &pairs};
    return rt_omni_launch(st, RT_OMNI_FN_MOE_GROUP, 1u, 1u, 256u, p, o, 3, errcode, errbuf, errsz);
}

/* Shared W4T expert-bank validation: E experts of packed [N, Kd] + f32 group-128 scales. */
static bool rt_omni_w4_bank(RtState *st, char **a, int64_t E, int64_t N, int64_t Kd, RtOmniArg *pk, RtOmniArg *sc) {
    int64_t words = 0, scales = 0;
    if (!rt_omni_mul3(E, N, Kd / 8, &words) || !rt_omni_mul3(E, N, Kd / 128, &scales)) return false;
    return rt_omni_slot(st, a[0], DT_U32, words, pk) && rt_omni_slot(st, a[1], DT_F32, scales, sc);
}

/* OMNI_MOE_W4_GU x pgu sgu offs pairs inter T I D E K: tensor-core grouped gate+up+SiLU (after OMNI_MOE_GROUP). */
static int rt_omni_moe_gu(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    int v[5];
    int64_t total = 0, xin = 0, inn = 0;
    if (!rt_omni_ints(a + 6, 5, v) || v[0] < 1 || v[1] < 8 || (v[1] & 7) || v[1] > 65536 || v[2] < 128 || (v[2] & 127) ||
        v[2] > 65536 || v[3] < 1 || v[3] > 256 || v[4] < 1 || v[4] > v[3] || !rt_omni_mul3(v[0], v[4], 1, &total) ||
        total > 0x7fffffffll || !rt_omni_mul3(v[0], v[2], 1, &xin) || !rt_omni_mul3(total, v[1], 1, &inn))
        return RT_OMNI_BAD("OMNI_MOE_W4_GU expects x pgu sgu offs pairs inter T I(%%8) D(%%128) E K");
    RtOmniArg x, pk, sc, offs, pairs, inter;
    if (!rt_omni_slot(st, a[0], DT_BF16, xin, &x) || !rt_omni_w4_bank(st, a + 1, v[3], 2ll * v[1], v[2], &pk, &sc) ||
        !rt_omni_slot_u32(st, a[3], (int64_t)v[3] + 1, &offs) || !rt_omni_slot_u32(st, a[4], total, &pairs) ||
        !rt_omni_slot(st, a[5], DT_BF16, inn, &inter) || rt_omni_overlap(&inter, &x) || rt_omni_overlap(&inter, &pk) ||
        rt_omni_overlap(&inter, &sc) || rt_omni_overlap(&inter, &offs) || rt_omni_overlap(&inter, &pairs))
        return RT_OMNI_BAD("OMNI_MOE_W4_GU: dtype/shape/aliasing mismatch");
    if (!rt_omni_ensure_module(st, errcode, errbuf, errsz)) return -1;
    uint32_t ui = (uint32_t)v[1], ud = (uint32_t)v[2], uk = (uint32_t)v[4], utot = (uint32_t)total;
    void *p[] = {&x.p, &pk.p, &sc.p, &offs.p, &pairs.p, &inter.p, &ui, &ud, &uk, &utot};
    const RtOmniArg *o[] = {&x, &pk, &sc, &offs, &pairs, &inter};
    return rt_omni_launch(st, RT_OMNI_FN_MOE_GU, (ui / 8u + 3u) / 4u, (unsigned)v[3], 128u, p, o, 6, errcode, errbuf, errsz);
}

/* OMNI_MOE_W4_DOWN inter pdn sdn topk_w offs pairs dtmp out T D I E K: grouped down * routing weight, then K-reduce. */
static int rt_omni_moe_down(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    int v[5];
    int64_t total = 0, inn = 0, dt = 0, outn = 0;
    if (!rt_omni_ints(a + 8, 5, v) || v[0] < 1 || v[0] > 65535 || v[1] < 8 || (v[1] & 7) || v[1] > 65536 || v[2] < 128 ||
        (v[2] & 127) || v[2] > 65536 || v[3] < 1 || v[3] > 256 || v[4] < 1 || v[4] > v[3] ||
        !rt_omni_mul3(v[0], v[4], 1, &total) || total > 0x7fffffffll || !rt_omni_mul3(total, v[2], 1, &inn) ||
        !rt_omni_mul3(total, v[1], 1, &dt) || !rt_omni_mul3(v[0], v[1], 1, &outn))
        return RT_OMNI_BAD("OMNI_MOE_W4_DOWN expects inter pdn sdn topk_w offs pairs dtmp out T D(%%8) I(%%128) E K");
    RtOmniArg in, pk, sc, w, offs, pairs, tmp, out;
    if (!rt_omni_slot(st, a[0], DT_BF16, inn, &in) || !rt_omni_w4_bank(st, a + 1, v[3], v[1], v[2], &pk, &sc) ||
        !rt_omni_slot(st, a[3], DT_F32, total, &w) || !rt_omni_slot_u32(st, a[4], (int64_t)v[3] + 1, &offs) ||
        !rt_omni_slot_u32(st, a[5], total, &pairs) || !rt_omni_slot(st, a[6], DT_F32, dt, &tmp) ||
        !rt_omni_slot(st, a[7], DT_BF16, outn, &out) || rt_omni_overlap(&tmp, &in) || rt_omni_overlap(&tmp, &pk) ||
        rt_omni_overlap(&tmp, &sc) || rt_omni_overlap(&tmp, &w) || rt_omni_overlap(&tmp, &pairs) ||
        rt_omni_overlap(&tmp, &offs) || rt_omni_overlap(&tmp, &out) || rt_omni_overlap(&out, &in) ||
        rt_omni_overlap(&out, &pk) || rt_omni_overlap(&out, &sc) || rt_omni_overlap(&out, &w) ||
        rt_omni_overlap(&out, &offs) || rt_omni_overlap(&out, &pairs))
        return RT_OMNI_BAD("OMNI_MOE_W4_DOWN: dtype/shape/aliasing mismatch");
    if (!rt_omni_ensure_module(st, errcode, errbuf, errsz)) return -1;
    uint32_t ud = (uint32_t)v[1], ui = (uint32_t)v[2], uk = (uint32_t)v[4], utot = (uint32_t)total;
    void *p1[] = {&in.p, &pk.p, &sc.p, &w.p, &offs.p, &pairs.p, &tmp.p, &ud, &ui, &utot};
    const RtOmniArg *o1[] = {&in, &pk, &sc, &w, &offs, &pairs, &tmp};
    if (rt_omni_launch(st, RT_OMNI_FN_MOE_DOWN, (ud / 8u + 7u) / 8u, (unsigned)v[3], 128u, p1, o1, 7, errcode, errbuf, errsz) < 0)
        return -1;
    void *p2[] = {&tmp.p, &out.p, &ud, &uk};
    const RtOmniArg *o2[] = {&tmp, &out};
    return rt_omni_launch(st, RT_OMNI_FN_MOE_REDUCE, (ud + 255u) / 256u, (unsigned)v[0], 256u, p2, o2, 2, errcode, errbuf, errsz);
}

/* OMNI_VIT_POS x pos grid_h grid_w merge side D: HF-exact BF16 bilinear position-embedding interpolation + add. */
static int rt_omni_vit_pos(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    int v[5];
    if (!rt_omni_ints(a + 2, 5, v) || v[0] < 1 || v[1] < 1 || v[2] < 1 || v[2] > 8 || (v[0] % v[2]) || (v[1] % v[2]) ||
        v[0] > 4096 || v[1] > 4096 || v[3] < 2 || v[3] > 1024 || v[4] < 1 || v[4] > 16384)
        return RT_OMNI_BAD("OMNI_VIT_POS expects x pos grid_h grid_w merge(1..8, divides grid) side(2..1024) D");
    int64_t nx = 0, np = 0, rows = (int64_t)v[0] * v[1];
    RtOmniArg x, pos;
    if (!rt_omni_mul3(rows, v[4], 1, &nx) || !rt_omni_mul3(v[3], v[3], v[4], &np) || !rt_omni_slot(st, a[0], DT_BF16, nx, &x) ||
        !rt_omni_slot(st, a[1], DT_BF16, np, &pos) || rt_omni_overlap(&x, &pos))
        return RT_OMNI_BAD("OMNI_VIT_POS: dtype/shape/aliasing mismatch");
    if (!rt_omni_ensure_module(st, errcode, errbuf, errsz)) return -1;
    uint32_t gh = (uint32_t)v[0], gw = (uint32_t)v[1], ms = (uint32_t)v[2], side = (uint32_t)v[3], D = (uint32_t)v[4];
    void *p[] = {&x.p, &pos.p, &gh, &gw, &ms, &side, &D};
    const RtOmniArg *o[] = {&x, &pos};
    return rt_omni_launch(st, RT_OMNI_FN_VIT_POS, (unsigned)rows, 1u, 256u, p, o, 2, errcode, errbuf, errsz);
}

/* OMNI_LOAD_W4 fid packed scales name1 [.. name8]: rows-concatenated MSE-optimal W4 (group 128) quantization of 2-D
 * f32/bf16/f16 tensors sharing K, packed into the W4T layout (same buffers as SAFETENSORS_LOAD_QUANT_W4 group 128). */
static int rt_omni_load_w4(RtState *st, char **a, int nnames, char *errcode, char *errbuf, size_t errsz) {
    if (st->cu.is_capturing) return rt_omni_err(errcode, "ERR_CAPTURE", errbuf, errsz, "OMNI_LOAD_W4 outside capture");
    if (!rt_st_cuda_ok(st) || !rt_w4t_supported(st))
        return rt_omni_err(errcode, "ERR_UNSUPPORTED", errbuf, errsz, "OMNI_LOAD_W4 requires an sm_80+ CUDA device");
    RtStState *s = rt_st_state(st);
    RtStFile *f = s ? rt_st_file(s, a[0]) : NULL;
    RtSlot *packed, *scales;
    if (!f || nnames < 1 || nnames > 8 || !rt_l3_slot(st, a[1], false, &packed) || !rt_l3_slot(st, a[2], false, &scales))
        return RT_OMNI_BAD("OMNI_LOAD_W4 expects fid packed scales name1 [.. name8]");
    int idx[8];
    uint64_t K = 0, N = 0, max_bytes = 0;
    for (int i = 0; i < nnames; ++i) {
        idx[i] = rt_st_lookup(f, a[3 + i]);
        if (idx[i] < 0) return rt_omni_err(errcode, "ERR_NOT_FOUND", errbuf, errsz, "OMNI_LOAD_W4: tensor %d not found", i);
        const RtStTensor *t = &f->tensors[idx[i]];
        int rtd = rt_st_dtypes[t->dtype].rt;
        if (t->rank != 2 || rtd < 0 || rt_st_float_code((RtDtype)rtd) < 0 || t->shape[0] == 0 ||
            (i > 0 && t->shape[1] != K))
            return RT_OMNI_BAD("OMNI_LOAD_W4: tensor %d must be a 2-D float matrix sharing K", i);
        K = t->shape[1];
        if (__builtin_add_overflow(N, t->shape[0], &N))
            return RT_OMNI_BAD("OMNI_LOAD_W4: row count overflow");
        if (t->end - t->begin > max_bytes) max_bytes = t->end - t->begin;
    }
    if (K == 0 || K % 128u != 0 || K > 65536u || N > 1048576u) return RT_OMNI_BAD("OMNI_LOAD_W4: K must be a multiple of 128");
    uint32_t n32 = (uint32_t)N, k32 = (uint32_t)K;
    uint64_t words = rt_w4t_packed_words(n32, k32), code_words = N * (K / 8u), nscales = N * (K / 128u);
    if (!packed->is_cuda || packed->dtype != DT_U32 || (uint64_t)packed->numel != words || !scales->is_cuda ||
        scales->dtype != DT_F32 || (uint64_t)scales->numel != nscales || rt_l3_overlap(packed, scales))
        return RT_OMNI_BAD("OMNI_LOAD_W4: packed must be u32[%" PRIu64 "] and scales f32[%" PRIu64 "]", words, nscales);
    if (!rt_st_ensure_module(st, s, errcode, errbuf, errsz) || !rt_w4t_ensure_module(st, errcode, errbuf, errsz) ||
        !rt_omni_ensure_module(st, errcode, errbuf, errsz))
        return -1;
    CUdeviceptr raw = 0, cbuf = 0, err = 0;
    size_t raw_alloc = 0, cbuf_alloc = 0, err_alloc = 0;
    bool ok = rt_cuda_alloc_dev(st, (size_t)max_bytes, &raw, &raw_alloc) && rt_cuda_alloc_dev(st, 4, &err, &err_alloc) &&
              rt_cuda_alloc_dev(st, (size_t)(code_words * 4u), &cbuf, &cbuf_alloc);
    if (!ok) rt_omni_err(errcode, "ERR_OOM", errbuf, errsz, "OMNI_LOAD_W4: temporary allocation failed");
    if (ok && st->cu.cuMemsetD32Async(err, 0u, 1, st->cu.stream) != CUDA_SUCCESS) {
        rt_omni_err(errcode, "ERR_CUDA", errbuf, errsz, "OMNI_LOAD_W4: cuMemsetD32Async failed");
        ok = false;
    }
    CUdeviceptr ps = scales->dev_ptr, pp = packed->dev_ptr;
    uint32_t row_off = 0;
    for (int i = 0; ok && i < nnames; ++i) {
        const RtStTensor *t = &f->tensors[idx[i]];
        const RtStShard *sh = &f->shards[t->shard];
        ok = rt_st_upload(st, s, sh, sh->data_off + t->begin, t->end - t->begin, raw, NULL, errcode, errbuf, errsz);
        if (!ok) break;
        int sdt = rt_st_float_code((RtDtype)rt_st_dtypes[t->dtype].rt);
        uint32_t rows = (uint32_t)t->shape[0];
        void *qp[] = {&raw, &sdt, &cbuf, &ps, &rows, &k32, &row_off, &err};
        ok = rt_st_launch(st, ((RtOmniState *)st->omni_state)->fn[RT_OMNI_FN_QUANT_MSE], (uint64_t)rows * (k32 / 128u) * 32u, qp,
                          errcode, errbuf, errsz) > 0;
        row_off += rows;
    }
    if (ok) {
        void *pk[] = {&cbuf, &pp, &n32, &k32, &k32};
        ok = rt_st_launch(st, st->cu.fn_w4t_pack, words, pk, errcode, errbuf, errsz) > 0;
    }
    uint32_t flag = 0;
    if (ok) {
        bool cp = st->cu.cuMemcpyDtoHAsync_v2 && st->cu.cuMemcpyDtoHAsync_v2(&flag, err, 4, st->cu.stream) == CUDA_SUCCESS;
        CUresult sr = cp ? rt_cuda_sync(st) : CUDA_SUCCESS;
        if (!cp || sr != CUDA_SUCCESS) {
            st->poisoned = true;
            rt_omni_err(errcode, "ERR_SESSION_POISONED", errbuf, errsz, "OMNI_LOAD_W4: error-flag readback failed");
            ok = false;
        } else if (flag) {
            RT_OMNI_BAD("OMNI_LOAD_W4: non-finite weights");
            ok = false;
        }
    }
    if (!ok && !st->poisoned && (raw || cbuf || err)) (void)rt_cuda_sync(st);
    if (raw) rt_cuda_free_dev(st, raw, raw_alloc);
    if (cbuf) rt_cuda_free_dev(st, cbuf, cbuf_alloc);
    if (err) rt_cuda_free_dev(st, err, err_alloc);
    if (ok) s->tensors_loaded += (uint64_t)(uint32_t)nnames;
    return ok ? 1 : -1;
}

/* Returns 1 handled OK, -1 handled error, 0 not an OMNI_ verb. */
static int rt_cuda_omni_try_dispatch(RtState *st, const char *verb, char **toks, int ntoks,
                                     char *payload, size_t psz, char *errcode, char *errbuf, size_t errsz) {
    if (strncmp(verb, "OMNI_", 5) != 0) return 0;
    payload[0] = '\0';
    if (strcmp(verb, "OMNI_LOAD_W4") == 0) {
        if (ntoks < 7 || ntoks > 14) return rt_omni_err(errcode, "ERR_PARSE", errbuf, errsz, "OMNI_LOAD_W4 expects fid packed scales name1 [.. name8]");
        return rt_omni_load_w4(st, toks + 3, ntoks - 6, errcode, errbuf, errsz);
    }
    static const struct { const char *name; int nargs; } verbs[] = {
        {"OMNI_PREPARE", 0},      {"OMNI_WAV_LOAD", 2},   {"OMNI_MEL_FILTERS", 5}, {"OMNI_MEL", 7},
        {"OMNI_AUDIO_CONV1", 8},  {"OMNI_IM2COL_S2", 7},  {"OMNI_FEAT_CF", 6},     {"OMNI_AUDIO_POS", 4},
        {"OMNI_WIN_ATTN", 8},     {"OMNI_LOAD_MOE_LAYER_W4", 10}, {"OMNI_MOE_GROUP", 6}, {"OMNI_MOE_W4_GU", 11},
        {"OMNI_MOE_W4_DOWN", 13}, {"OMNI_VIT_POS", 7},
    };
    int vi = -1;
    for (int i = 0; i < (int)(sizeof(verbs) / sizeof(verbs[0])); ++i)
        if (strcmp(verb, verbs[i].name) == 0) vi = i;
    if (vi < 0) return rt_omni_err(errcode, "ERR_PARSE", errbuf, errsz, "unknown OMNI verb");
    if (ntoks != 3 + verbs[vi].nargs)
        return rt_omni_err(errcode, "ERR_PARSE", errbuf, errsz, "%s expects %d arguments", verb, verbs[vi].nargs);
    char **a = toks + 3;
    switch (vi) {
        case 0:
            return rt_omni_ensure_module(st, errcode, errbuf, errsz) ? 1 : -1;
        case 1: return rt_omni_wav_load(st, a, payload, psz, errcode, errbuf, errsz);
        case 2: return rt_omni_mel_filters(st, a, errcode, errbuf, errsz);
        case 3: return rt_omni_mel(st, a, errcode, errbuf, errsz);
        case 4: return rt_omni_conv1(st, a, errcode, errbuf, errsz);
        case 5: return rt_omni_im2col(st, a, errcode, errbuf, errsz);
        case 6: return rt_omni_feat_cf(st, a, errcode, errbuf, errsz);
        case 7: return rt_omni_pos(st, a, errcode, errbuf, errsz);
        case 8: return rt_omni_win_attn(st, a, errcode, errbuf, errsz);
        case 9: return rt_omni_load_moe_layer_w4(st, a, errcode, errbuf, errsz);
        case 10: return rt_omni_moe_group(st, a, errcode, errbuf, errsz);
        case 11: return rt_omni_moe_gu(st, a, errcode, errbuf, errsz);
        case 12: return rt_omni_moe_down(st, a, errcode, errbuf, errsz);
        default: return rt_omni_vit_pos(st, a, errcode, errbuf, errsz);
    }
}

#endif /* ALIEN_ML_RT_CUDA_OMNI_H */
