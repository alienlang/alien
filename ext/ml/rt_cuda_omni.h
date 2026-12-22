#ifndef ALIEN_ML_RT_CUDA_OMNI_H
#define ALIEN_ML_RT_CUDA_OMNI_H

/* -------------------------------------------------------------------------
 * Qwen3-Omni native omni-modal kernels (Wave 5 Stream 22): thin C11 wrappers.
 * Pure-CPU RIFF/WAVE parsing, shape/overflow/aliasing validation and grid
 * planning live in ext/ml/kernels/rt_w4c_omni_mamba2_leaves.aln (w4c_om_*).
 * Pure-Alien PTX overlay (rt_cuda_omni_ptx.h) is emitted at build time from
 * ext/ml/kernels/emit_omni.aln (0 .local, 0 spills, 0 B stack).
 * ------------------------------------------------------------------------- */

#include <math.h>
#include <stdarg.h>
#include "rt_common.h"
#include "rt_path_guard.h"

#ifdef ALIEN_ML_HAVE_GENERATED_PTX
#ifndef ALIEN_ML_HAVE_W4C_LEAVES
#error "rt_cuda_omni.h requires -DALIEN_ML_HAVE_W4C_LEAVES + rt_w4c_omni_mamba2_leaves.o on PTX builds"
#endif
#include "rt_cuda_omni_ptx.h"
#endif


typedef struct { uint64_t data_off, nsamp; uint32_t fmt, rate; } W4cWavOut;
_Static_assert(sizeof(W4cWavOut) == 24 && offsetof(W4cWavOut, data_off) == 0 && offsetof(W4cWavOut, nsamp) == 8 &&
               offsetof(W4cWavOut, fmt) == 16 && offsetof(W4cWavOut, rate) == 20, "W4cWavOut");

#ifdef ALIEN_ML_HAVE_W4C_LEAVES
extern int64_t w4c_om_parse_wav(const uint8_t *buf, int64_t len, uint8_t *out, int64_t out_len);
extern int64_t w4c_om_plan_op(const uint8_t *req, int64_t req_len, const uint8_t *slots, int64_t slots_len,
                              uint8_t *out, int64_t out_len);
#endif

enum {
    RT_OMNI_FN_MEL_POWER = 0, RT_OMNI_FN_MEL_NORM, RT_OMNI_FN_CONV1, RT_OMNI_FN_IM2COL,
    RT_OMNI_FN_FEAT_CF, RT_OMNI_FN_POS, RT_OMNI_FN_WIN_ATTN, RT_OMNI_FN_MOE_GROUP,
    RT_OMNI_FN_MOE_GU, RT_OMNI_FN_MOE_DOWN, RT_OMNI_FN_MOE_REDUCE, RT_OMNI_FN_VIT_POS,
    RT_OMNI_FN_QUANT_MSE, RT_OMNI_FN_COUNT
};

static const char *const k_rt_omni_names[RT_OMNI_FN_COUNT] = {
    "omni_mel_power", "omni_mel_norm", "omni_audio_conv1", "omni_im2col_s2", "omni_feat_cf",
    "omni_audio_pos", "omni_win_attn", "omni_moe_group", "omni_moe_w4_gu_mma", "omni_moe_w4_down_mma",
    "omni_moe_reduce", "omni_vit_pos", "omni_quant_w4_mse"
};

typedef struct { CUcontext owner_ctx; CUmodule mod; CUfunction fn[RT_OMNI_FN_COUNT]; } RtOmniState;
typedef struct { RtSlot *s; uint64_t h; CUdeviceptr p; } RtOmniArg;

static void rt_omni_shutdown(RtState *st) {
    RtOmniState *os = st ? (RtOmniState *)st->omni_state : NULL;
    if (!os) return;
    if (os->mod && st->is_cuda && st->cu.loaded && !st->poisoned &&
        !st->cu.is_capturing && !st->cu.capture_stuck && st->cu.cuModuleUnload) (void)st->cu.cuModuleUnload(os->mod);
    else if (os->mod && (st->cu.is_capturing || st->cu.capture_stuck)) (void)rt_cublas_defer_stuck_handle((void *)os->mod);
    free(os);
    st->omni_state = NULL;
}

static int rt_omni_err(char *errcode, const char *code, char *errbuf, size_t errsz, const char *fmt, ...) {
    if (errcode) snprintf(errcode, 64, "%s", code);
    if (errbuf && errsz > 0) { va_list ap; va_start(ap, fmt); vsnprintf(errbuf, errsz, fmt, ap); va_end(ap); }
    return -1;
}
#define RT_OMNI_BAD(...) rt_omni_err(errcode, "ERR_INVALID_ARG", errbuf, errsz, __VA_ARGS__)

static inline bool rt_omni_ensure_module(RtState *st, char *errcode, char *errbuf, size_t errsz) {
    if (!st->is_cuda || !st->cu.loaded || st->cu.is_mock) {
        rt_omni_err(errcode, "ERR_NO_CUDA", errbuf, errsz, "OMNI kernels require a physical CUDA backend");
        return false;
    }
    RtOmniState *os = (RtOmniState *)st->omni_state;
    if (os && os->mod && os->owner_ctx == st->cu.ctx) return true;
    if (st->cu.is_capturing) { rt_omni_err(errcode, "ERR_CAPTURE", errbuf, errsz, "call OMNI_PREPARE before CUDA Graph capture"); return false; }
#ifndef ALIEN_ML_HAVE_GENERATED_PTX
    rt_omni_err(errcode, "ERR_NO_CUDA", errbuf, errsz, "omni built without generated PTX overlay");
    return false;
#else
    if (!os) {
        os = (RtOmniState *)calloc(1, sizeof(*os));
        if (!os) { rt_omni_err(errcode, "ERR_OOM", errbuf, errsz, "OMNI state allocation failed"); return false; }
        st->omni_state = os;
    }
    if (os->mod && st->cu.cuModuleUnload && !st->poisoned) (void)st->cu.cuModuleUnload(os->mod);
    memset(os, 0, sizeof(*os));
    CUresult r = st->cu.cuModuleLoadDataEx(&os->mod, RT_OMNI_PTX, 0, NULL, NULL);
    if (r != CUDA_SUCCESS || !os->mod) { rt_omni_err(errcode, "ERR_CUDA", errbuf, errsz, "cuModuleLoadDataEx(omni) failed: %d", (int)r); return false; }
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

#ifdef ALIEN_ML_HAVE_W4C_LEAVES
static bool rt_omni_lookup_args(RtState *st, char **a, int n, RtOmniArg *o, W4cSlot *ws) {
    for (int i = 0; i < n; ++i) {
        uint64_t h = 0;
        o[i] = (RtOmniArg){0, 0, 0};
        if (!rt_parse_u64(a[i], &h) || h == 0) return false;
        RtSlot *s = rt_lookup_handle(st, h);
        if (!s || !s->is_cuda || !s->dev_ptr) return false;
        o[i] = (RtOmniArg){s, h, s->dev_ptr};
        ws[i] = w4c_pack_slot(s, false);
    }
    return true;
}

static bool rt_omni_raw_ints(char **a, int n, int64_t *dst) {
    for (int i = 0; i < n; ++i) { int v = 0; if (!rt_parse_int(a[i], &v)) return false; dst[i] = (int64_t)v; }
    return true;
}

static int64_t rt_omni_plan(const W4cReq *req, const W4cSlot *ws, int ns, W4cPlan *pl,
                            char *errcode, char *errbuf, size_t errsz, const char *msg) {
    memset(pl, 0, sizeof(*pl));
    int64_t rc = w4c_om_plan_op((const uint8_t *)req, (int64_t)sizeof(*req),
                                (const uint8_t *)ws, (int64_t)((size_t)ns * sizeof(W4cSlot)),
                                (uint8_t *)pl, (int64_t)sizeof(*pl));
    if (rc < 0) RT_OMNI_BAD("%s", msg);
    return rc;
}

static int rt_omni_launch(RtState *st, int fn, unsigned gx, unsigned gy, unsigned bx, void **params,
                          const RtOmniArg *ops, int nops, char *errcode, char *errbuf, size_t errsz) {
    uint64_t hs[8];
    if (nops > 8) return rt_omni_err(errcode, "ERR_INTERNAL", errbuf, errsz, "too many captured operands");
    for (int i = 0; i < nops; ++i) hs[i] = ops[i].h;
    if (gx == 0 || gx > 0x7fffffffu || gy == 0 || gy > 65535u) return RT_OMNI_BAD("%s: empty or oversized grid", k_rt_omni_names[fn]);
    if (!rt_cuda_flash_capture_slots(st, hs, nops, errcode, errbuf, errsz)) return -1;
    RtOmniState *os = (RtOmniState *)st->omni_state;
    CUresult r = st->cu.cuLaunchKernel(os->fn[fn], gx, gy, 1u, bx, 1u, 1u, 0u, st->cu.stream, params, NULL);
    if (r != CUDA_SUCCESS) return rt_omni_err(errcode, "ERR_CUDA", errbuf, errsz, "omni kernel %s launch failed: %d", k_rt_omni_names[fn], (int)r);
    st->cuda_launches++;
    return 1;
}

static uint32_t rt_omni_le32(const unsigned char *p) {
    return (uint32_t)p[0] | ((uint32_t)p[1] << 8) | ((uint32_t)p[2] << 16) | ((uint32_t)p[3] << 24);
}
static uint16_t rt_omni_le16(const unsigned char *p) { return (uint16_t)(p[0] | (p[1] << 8)); }

static bool rt_omni_parse_wav(const unsigned char *buf, size_t len, const unsigned char **data, uint64_t *nsamp,
                              int *fmt, uint32_t *rate) {
    if (!buf || !data || !nsamp || !fmt || !rate) return false;
    W4cWavOut wo = {0, 0, 0, 0};
    if (w4c_om_parse_wav(buf, (int64_t)len, (uint8_t *)&wo, (int64_t)sizeof(wo)) == 0) return false;
    *data = buf + wo.data_off;
    *nsamp = wo.nsamp;
    *fmt = (int)wo.fmt;
    *rate = wo.rate;
    return true;
}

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
        close(fd); return RT_OMNI_BAD("OMNI_WAV_LOAD: not a regular WAV file of 44 B .. 512 MiB");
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
    uint64_t ns = 0; int fmt = 0; uint32_t rate = 0;
    if (!buf || got != len || !rt_omni_parse_wav(buf, len, &data, &ns, &fmt, &rate) || ns < 1 || ns > (uint64_t)dst->numel) {
        free(buf); return RT_OMNI_BAD("OMNI_WAV_LOAD: expected a mono PCM16/f32 RIFF WAV that fits the dst slot");
    }
    float *pcm = (float *)malloc((size_t)ns * sizeof(float));
    if (!pcm) { free(buf); return rt_omni_err(errcode, "ERR_OOM", errbuf, errsz, "OMNI_WAV_LOAD: host buffer allocation failed"); }
    for (uint64_t i = 0; i < ns; ++i) {
        if (fmt == 1) pcm[i] = (float)(int16_t)rt_omni_le16(data + 2u * i) / 32768.0f;
        else { uint32_t bv = rt_omni_le32(data + 4u * i); float f; memcpy(&f, &bv, 4); pcm[i] = isfinite(f) ? f : 0.0f; }
    }
    free(buf);
    CUresult r = st->cu.cuMemcpyHtoD_v2(dst->dev_ptr, pcm, (size_t)ns * sizeof(float));
    free(pcm);
    if (r != CUDA_SUCCESS) return rt_omni_err(errcode, "ERR_CUDA", errbuf, errsz, "OMNI_WAV_LOAD upload failed: %d", (int)r);
    snprintf(payload, psz, "%" PRIu64 " %u", ns, rate);
    return 1;
}

static double rt_omni_hz_to_mel(double f) { return f >= 1000.0 ? 15.0 + log(f / 1000.0) * (27.0 / log(6.4)) : 3.0 * f / 200.0; }
static double rt_omni_mel_to_hz(double m) { return m >= 15.0 ? 1000.0 * exp(log(6.4) / 27.0 * (m - 15.0)) : 200.0 * m / 3.0; }

static int rt_omni_mel_filters(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    if (st->cu.is_capturing) return rt_omni_err(errcode, "ERR_CAPTURE", errbuf, errsz, "OMNI_MEL_FILTERS outside capture");
    W4cReq req = {.op = 0}; W4cSlot ws[1]; RtOmniArg fb[1]; W4cPlan pl;
    if (!rt_omni_raw_ints(a + 1, 4, req.p) || !rt_omni_lookup_args(st, a, 1, fb, ws))
        return RT_OMNI_BAD("OMNI_MEL_FILTERS expects fb n_fft(400) n_mels sample_rate fmax");
    if (rt_omni_plan(&req, ws, 1, &pl, errcode, errbuf, errsz, "OMNI_MEL_FILTERS: invalid params or f32 fb slot") < 0) return -1;
    const int nf = (int)req.p[0] / 2 + 1, nm = (int)req.p[1], sr = (int)req.p[2], fmax = (int)req.p[3];
    double *hz = (double *)malloc((size_t)(nm + 2) * sizeof(double));
    float *bank = (float *)malloc((size_t)nf * (size_t)nm * sizeof(float));
    if (!hz || !bank) { free(hz); free(bank); return rt_omni_err(errcode, "ERR_OOM", errbuf, errsz, "OMNI_MEL_FILTERS: host allocation failed"); }
    const double m0 = rt_omni_hz_to_mel(0.0), m1 = rt_omni_hz_to_mel((double)fmax);
    for (int i = 0; i < nm + 2; ++i) hz[i] = rt_omni_mel_to_hz(m0 + (m1 - m0) * (double)i / (double)(nm + 1));
    for (int k = 0; k < nf; ++k) {
        const double fk = (double)(sr / 2) * (double)k / (double)(nf - 1);
        for (int m = 0; m < nm; ++m) {
            const double down = (fk - hz[m]) / (hz[m + 1] - hz[m]), up = (hz[m + 2] - fk) / (hz[m + 2] - hz[m + 1]);
            double w = down < up ? down : up;
            bank[(size_t)k * (size_t)nm + (size_t)m] = (float)((w < 0.0 ? 0.0 : w) * 2.0 / (hz[m + 2] - hz[m]));
        }
    }
    CUresult r = st->cu.cuMemcpyHtoD_v2(fb[0].p, bank, (size_t)nf * (size_t)nm * sizeof(float));
    free(hz); free(bank);
    return r == CUDA_SUCCESS ? 1 : rt_omni_err(errcode, "ERR_CUDA", errbuf, errsz, "OMNI_MEL_FILTERS upload failed: %d", (int)r);
}

static int rt_omni_mel(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    W4cReq req = {.op = 1}; W4cSlot ws[4]; RtOmniArg o[4]; W4cPlan pl;
    if (!rt_omni_raw_ints(a + 4, 3, req.p) || !rt_omni_lookup_args(st, a, 4, o, ws))
        return RT_OMNI_BAD("OMNI_MEL expects wav fb mel out n T n_mels");
    if (rt_omni_plan(&req, ws, 4, &pl, errcode, errbuf, errsz, "OMNI_MEL: dims/dtype/shape/aliasing mismatch") < 0) return -1;
    if (!rt_omni_ensure_module(st, errcode, errbuf, errsz)) return -1;
    uint32_t n = (uint32_t)req.p[0], T = (uint32_t)req.p[1], nm = (uint32_t)req.p[2], c32 = (uint32_t)pl.v[0];
    void *p1[] = {&o[0].p, &n, &o[1].p, &o[2].p, &T, &nm};
    if (rt_omni_launch(st, RT_OMNI_FN_MEL_POWER, (unsigned)pl.gx, 1u, 256u, p1, o, 3, errcode, errbuf, errsz) < 0) return -1;
    void *p2[] = {&o[2].p, &c32, &o[3].p};
    return rt_omni_launch(st, RT_OMNI_FN_MEL_NORM, 1u, 1u, 1024u, p2, o + 2, 2, errcode, errbuf, errsz);
}

static int rt_omni_conv1(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    W4cReq req = {.op = 2}; W4cSlot ws[4]; RtOmniArg o[4]; W4cPlan pl;
    if (!rt_omni_raw_ints(a + 4, 4, req.p) || !rt_omni_lookup_args(st, a, 4, o, ws))
        return RT_OMNI_BAD("OMNI_AUDIO_CONV1 expects mel w b out T n_mels chunk C");
    if (rt_omni_plan(&req, ws, 4, &pl, errcode, errbuf, errsz, "OMNI_AUDIO_CONV1: dims/dtype/shape/aliasing mismatch") < 0) return -1;
    if (!rt_omni_ensure_module(st, errcode, errbuf, errsz)) return -1;
    uint32_t uT = (uint32_t)req.p[0], unm = (uint32_t)req.p[1], uck = (uint32_t)req.p[2], uC = (uint32_t)req.p[3];
    uint32_t uW = (uint32_t)pl.v[0], uH1 = (uint32_t)pl.v[1], uW1 = (uint32_t)pl.v[2];
    void *p[] = {&o[0].p, &uT, &unm, &uck, &uW, &o[1].p, &o[2].p, &o[3].p, &uH1, &uW1, &uC};
    return rt_omni_launch(st, RT_OMNI_FN_CONV1, (unsigned)pl.gx, 1u, 128u, p, o, 4, errcode, errbuf, errsz);
}

static int rt_omni_im2col(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    W4cReq req = {.op = 3}; W4cSlot ws[2]; RtOmniArg o[2]; W4cPlan pl;
    if (!rt_omni_raw_ints(a + 2, 5, req.p) || !rt_omni_lookup_args(st, a, 2, o, ws))
        return RT_OMNI_BAD("OMNI_IM2COL_S2 expects in col nch H W C act(0|1)");
    if (rt_omni_plan(&req, ws, 2, &pl, errcode, errbuf, errsz, "OMNI_IM2COL_S2: dims/dtype/shape/aliasing mismatch") < 0) return -1;
    if (!rt_omni_ensure_module(st, errcode, errbuf, errsz)) return -1;
    uint32_t uH = (uint32_t)req.p[1], uW = (uint32_t)req.p[2], uC = (uint32_t)req.p[3];
    uint32_t uHo = (uint32_t)pl.v[0], uWo = (uint32_t)pl.v[1], act = (uint32_t)req.p[4];
    void *p[] = {&o[0].p, &o[1].p, &uH, &uW, &uC, &uHo, &uWo, &act};
    return rt_omni_launch(st, RT_OMNI_FN_IM2COL, (unsigned)pl.gx, 1u, 256u, p, o, 2, errcode, errbuf, errsz);
}

static int rt_omni_feat_cf(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    W4cReq req = {.op = 4}; W4cSlot ws[2]; RtOmniArg o[2]; W4cPlan pl;
    if (!rt_omni_raw_ints(a + 2, 4, req.p) || !rt_omni_lookup_args(st, a, 2, o, ws))
        return RT_OMNI_BAD("OMNI_FEAT_CF expects in out nch H W C");
    if (rt_omni_plan(&req, ws, 2, &pl, errcode, errbuf, errsz, "OMNI_FEAT_CF: dims/dtype/shape/aliasing mismatch") < 0) return -1;
    if (!rt_omni_ensure_module(st, errcode, errbuf, errsz)) return -1;
    uint32_t uH = (uint32_t)req.p[1], uW = (uint32_t)req.p[2], uC = (uint32_t)req.p[3];
    void *p[] = {&o[0].p, &o[1].p, &uH, &uW, &uC};
    return rt_omni_launch(st, RT_OMNI_FN_FEAT_CF, (unsigned)pl.gx, 1u, 256u, p, o, 2, errcode, errbuf, errsz);
}

static int rt_omni_pos(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    W4cReq req = {.op = 5}; W4cSlot ws[1]; RtOmniArg o[1]; W4cPlan pl;
    if (!rt_omni_raw_ints(a + 1, 3, req.p) || !rt_omni_lookup_args(st, a, 1, o, ws))
        return RT_OMNI_BAD("OMNI_AUDIO_POS expects x rows D period");
    if (rt_omni_plan(&req, ws, 1, &pl, errcode, errbuf, errsz, "OMNI_AUDIO_POS: dims/dtype/shape mismatch") < 0) return -1;
    if (!rt_omni_ensure_module(st, errcode, errbuf, errsz)) return -1;
    float ninc = (float)(-(log(10000.0) / (double)(req.p[1] / 2 - 1)));
    uint32_t ur = (uint32_t)req.p[0], uD = (uint32_t)req.p[1], up = (uint32_t)req.p[2];
    void *p[] = {&o[0].p, &ur, &uD, &up, &ninc};
    return rt_omni_launch(st, RT_OMNI_FN_POS, (unsigned)pl.gx, 1u, 256u, p, o, 1, errcode, errbuf, errsz);
}

static int rt_omni_win_attn(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    W4cReq req = {.op = 6}; W4cSlot ws[4]; RtOmniArg o[4]; W4cPlan pl;
    if (!rt_omni_raw_ints(a + 4, 4, req.p) || !rt_omni_lookup_args(st, a, 4, o, ws))
        return RT_OMNI_BAD("OMNI_WIN_ATTN expects q k v out N H D win");
    if (rt_omni_plan(&req, ws, 4, &pl, errcode, errbuf, errsz, "OMNI_WIN_ATTN: dims/dtype/shape/aliasing mismatch") < 0) return -1;
    if (!rt_omni_ensure_module(st, errcode, errbuf, errsz)) return -1;
    uint32_t uN = (uint32_t)req.p[0], ld = (uint32_t)req.p[2], win = (uint32_t)req.p[3];
    float scale = 0.125f;
    void *p[] = {&o[0].p, &o[1].p, &o[2].p, &o[3].p, &uN, &ld, &win, &scale};
    return rt_omni_launch(st, RT_OMNI_FN_WIN_ATTN, (unsigned)pl.gx, (unsigned)pl.gy, 128u, p, o, 4, errcode, errbuf, errsz);
}

static int rt_omni_load_moe_layer_w4(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    static const char *const prefixes[2] = {"thinker.model", "talker.model"};
    if (st->cu.is_capturing) return rt_omni_err(errcode, "ERR_CAPTURE", errbuf, errsz, "OMNI_LOAD_MOE_LAYER_W4 outside capture");
    if (!rt_st_cuda_ok(st) || !rt_w4t_supported(st))
        return rt_omni_err(errcode, "ERR_UNSUPPORTED", errbuf, errsz, "OMNI_LOAD_MOE_LAYER_W4 requires an sm_80+ CUDA device");
    RtStState *s = rt_st_state(st);
    RtStFile *f = s ? rt_st_file(s, a[0]) : NULL;
    W4cReq req = {.op = 7}; W4cSlot ws[4]; RtOmniArg o[4]; W4cPlan pl;
    if (!f || !rt_omni_raw_ints(a + 1, 5, req.p) || !rt_omni_lookup_args(st, a + 6, 4, o, ws))
        return RT_OMNI_BAD("OMNI_LOAD_MOE_LAYER_W4 expects fid prefix(0|1) layer E I D pgu sgu pdn sdn");
    if (rt_omni_plan(&req, ws, 4, &pl, errcode, errbuf, errsz, "OMNI_LOAD_MOE_LAYER_W4: destination shape/aliasing mismatch") < 0) return -1;
    if (!rt_st_ensure_module(st, s, errcode, errbuf, errsz) || !rt_w4t_ensure_module(st, errcode, errbuf, errsz) ||
        !rt_omni_ensure_module(st, errcode, errbuf, errsz)) return -1;
    const char *pfx = prefixes[req.p[0]];
    const int layer = (int)req.p[1], E = (int)req.p[2];
    uint32_t uI = (uint32_t)req.p[3], uD = (uint32_t)req.p[4], u2I = 2u * uI, g128 = 128u;
    uint64_t gu_words = pl.v[0], dn_words = pl.v[1], gu_sc = pl.v[2], dn_sc = pl.v[3];
    CUdeviceptr raw = 0, cbuf = 0, err = 0;
    size_t raw_alloc = 0, cbuf_alloc = 0, err_alloc = 0;
    bool ok = rt_cuda_alloc_dev(st, (size_t)pl.gx, &raw, &raw_alloc) &&
              rt_cuda_alloc_dev(st, (size_t)(pl.gy * 4u), &cbuf, &cbuf_alloc) && rt_cuda_alloc_dev(st, 4, &err, &err_alloc);
    if (!ok) rt_omni_err(errcode, "ERR_OOM", errbuf, errsz, "OMNI_LOAD_MOE_LAYER_W4: temporary allocation failed");
    if (ok && st->cu.cuMemsetD32Async(err, 0u, 1, st->cu.stream) != CUDA_SUCCESS) {
        rt_omni_err(errcode, "ERR_CUDA", errbuf, errsz, "OMNI_LOAD_MOE_LAYER_W4: cuMemsetD32Async failed"); ok = false;
    }
    char nm[3][192];
    static const char *const proj[3] = {"gate", "up", "down"};
    for (int e = 0; ok && e < E; ++e) {
        int idx[3], sdt[3]; const RtStTensor *ten[3];
        for (int p = 0; p < 3; ++p) {
            snprintf(nm[p], sizeof(nm[p]), "%s.layers.%d.mlp.experts.%d.%s_proj.weight", pfx, layer, e, proj[p]);
            idx[p] = rt_st_lookup(f, nm[p]);
            if (idx[p] < 0) break;
            ten[p] = &f->tensors[idx[p]];
            int rtd = rt_st_dtypes[ten[p]->dtype].rt;
            sdt[p] = rtd >= 0 ? rt_st_float_code((RtDtype)rtd) : -1;
        }
        if (idx[0] < 0 || idx[1] < 0 || idx[2] < 0) { rt_omni_err(errcode, "ERR_NOT_FOUND", errbuf, errsz, "OMNI_LOAD_MOE_LAYER_W4: missing expert %d of layer %d", e, layer); ok = false; break; }
        if (ten[0]->rank != 2 || ten[1]->rank != 2 || ten[2]->rank != 2 || sdt[0] < 0 || sdt[1] < 0 || sdt[2] < 0 ||
            ten[0]->shape[0] != uI || ten[0]->shape[1] != uD || ten[1]->shape[0] != uI || ten[1]->shape[1] != uD ||
            ten[2]->shape[0] != uD || ten[2]->shape[1] != uI) { RT_OMNI_BAD("OMNI_LOAD_MOE_LAYER_W4: bad shape/dtype for expert %d of layer %d", e, layer); ok = false; break; }
        CUdeviceptr dgu = o[0].p + (uint64_t)(uint32_t)e * gu_words * 4u, dsgu = o[1].p + (uint64_t)(uint32_t)e * gu_sc * 4u;
        CUdeviceptr ddn = o[2].p + (uint64_t)(uint32_t)e * dn_words * 4u, dsdn = o[3].p + (uint64_t)(uint32_t)e * dn_sc * 4u;
        CUfunction fnq = ((RtOmniState *)st->omni_state)->fn[RT_OMNI_FN_QUANT_MSE];
        for (int p = 0; ok && p < 2; ++p) {
            const RtStShard *sh = &f->shards[ten[p]->shard];
            ok = rt_st_upload(st, s, sh, sh->data_off + ten[p]->begin, ten[p]->end - ten[p]->begin, raw, NULL, errcode, errbuf, errsz);
            if (ok) { uint32_t roff = p == 0 ? 0u : uI; void *qp[] = {&raw, &sdt[p], &cbuf, &dsgu, &uI, &uD, &roff, &err}; ok = rt_st_launch(st, fnq, (uint64_t)uI * (uD / g128) * 32u, qp, errcode, errbuf, errsz) > 0; }
        }
        if (ok) { void *pp[] = {&cbuf, &dgu, &u2I, &uD, &uD}; ok = rt_st_launch(st, st->cu.fn_w4t_pack, gu_words, pp, errcode, errbuf, errsz) > 0; }
        const RtStShard *shd = &f->shards[ten[2]->shard];
        if (ok) ok = rt_st_upload(st, s, shd, shd->data_off + ten[2]->begin, ten[2]->end - ten[2]->begin, raw, NULL, errcode, errbuf, errsz);
        if (ok) { uint32_t roff = 0u; void *qp[] = {&raw, &sdt[2], &cbuf, &dsdn, &uD, &uI, &roff, &err}; ok = rt_st_launch(st, fnq, (uint64_t)uD * (uI / g128) * 32u, qp, errcode, errbuf, errsz) > 0; }
        if (ok) { void *pp[] = {&cbuf, &ddn, &uD, &uI, &uI}; ok = rt_st_launch(st, st->cu.fn_w4t_pack, dn_words, pp, errcode, errbuf, errsz) > 0; }
    }
    uint32_t flag = 0;
    if (ok) {
        bool cp = st->cu.cuMemcpyDtoHAsync_v2 && st->cu.cuMemcpyDtoHAsync_v2(&flag, err, 4, st->cu.stream) == CUDA_SUCCESS;
        CUresult sr = cp ? rt_cuda_sync(st) : CUDA_SUCCESS;
        if (!cp || sr != CUDA_SUCCESS) { st->poisoned = true; rt_omni_err(errcode, "ERR_SESSION_POISONED", errbuf, errsz, "OMNI_LOAD_MOE_LAYER_W4: error-flag readback failed"); ok = false; }
        else if (flag) { RT_OMNI_BAD("OMNI_LOAD_MOE_LAYER_W4: non-finite expert weights in layer %d", layer); ok = false; }
    }
    if (!ok && !st->poisoned && (raw || cbuf || err)) (void)rt_cuda_sync(st);
    if (raw) rt_cuda_free_dev(st, raw, raw_alloc);
    if (cbuf) rt_cuda_free_dev(st, cbuf, cbuf_alloc);
    if (err) rt_cuda_free_dev(st, err, err_alloc);
    if (ok) s->tensors_loaded += (uint64_t)(uint32_t)E * 3u;
    return ok ? 1 : -1;
}

static int rt_omni_moe_group(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    W4cReq req = {.op = 8}; W4cSlot ws[3]; RtOmniArg o[3]; W4cPlan pl;
    if (!rt_omni_raw_ints(a + 3, 3, req.p) || !rt_omni_lookup_args(st, a, 3, o, ws))
        return RT_OMNI_BAD("OMNI_MOE_GROUP expects topk_ids offs pairs T E K");
    if (rt_omni_plan(&req, ws, 3, &pl, errcode, errbuf, errsz, "OMNI_MOE_GROUP: dims/dtype/shape/aliasing mismatch") < 0) return -1;
    if (!rt_omni_ensure_module(st, errcode, errbuf, errsz)) return -1;
    uint32_t ut = (uint32_t)pl.v[0], ue = (uint32_t)req.p[1];
    void *p[] = {&o[0].p, &o[1].p, &o[2].p, &ut, &ue};
    return rt_omni_launch(st, RT_OMNI_FN_MOE_GROUP, 1u, 1u, 256u, p, o, 3, errcode, errbuf, errsz);
}

static int rt_omni_moe_gu(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    W4cReq req = {.op = 9}; W4cSlot ws[6]; RtOmniArg o[6]; W4cPlan pl;
    if (!rt_omni_raw_ints(a + 6, 5, req.p) || !rt_omni_lookup_args(st, a, 6, o, ws))
        return RT_OMNI_BAD("OMNI_MOE_W4_GU expects x pgu sgu offs pairs inter T I D E K");
    if (rt_omni_plan(&req, ws, 6, &pl, errcode, errbuf, errsz, "OMNI_MOE_W4_GU: dims/dtype/shape/aliasing mismatch") < 0) return -1;
    if (!rt_omni_ensure_module(st, errcode, errbuf, errsz)) return -1;
    uint32_t ui = (uint32_t)req.p[1], ud = (uint32_t)req.p[2], uk = (uint32_t)req.p[4], utot = (uint32_t)pl.v[0];
    void *p[] = {&o[0].p, &o[1].p, &o[2].p, &o[3].p, &o[4].p, &o[5].p, &ui, &ud, &uk, &utot};
    return rt_omni_launch(st, RT_OMNI_FN_MOE_GU, (unsigned)pl.gx, (unsigned)pl.gy, 128u, p, o, 6, errcode, errbuf, errsz);
}

static int rt_omni_moe_down(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    W4cReq req = {.op = 10}; W4cSlot ws[8]; RtOmniArg o[8]; W4cPlan pl;
    if (!rt_omni_raw_ints(a + 8, 5, req.p) || !rt_omni_lookup_args(st, a, 8, o, ws))
        return RT_OMNI_BAD("OMNI_MOE_W4_DOWN expects inter pdn sdn topk_w offs pairs dtmp out T D I E K");
    if (rt_omni_plan(&req, ws, 8, &pl, errcode, errbuf, errsz, "OMNI_MOE_W4_DOWN: dims/dtype/shape/aliasing mismatch") < 0) return -1;
    if (!rt_omni_ensure_module(st, errcode, errbuf, errsz)) return -1;
    uint32_t ud = (uint32_t)req.p[1], ui = (uint32_t)req.p[2], uk = (uint32_t)req.p[4], utot = (uint32_t)pl.v[0];
    void *p1[] = {&o[0].p, &o[1].p, &o[2].p, &o[3].p, &o[4].p, &o[5].p, &o[6].p, &ud, &ui, &utot};
    if (rt_omni_launch(st, RT_OMNI_FN_MOE_DOWN, (unsigned)pl.gx, (unsigned)pl.gy, 128u, p1, o, 7, errcode, errbuf, errsz) < 0) return -1;
    void *p2[] = {&o[6].p, &o[7].p, &ud, &uk};
    return rt_omni_launch(st, RT_OMNI_FN_MOE_REDUCE, (unsigned)pl.gz, (unsigned)req.p[0], 256u, p2, o + 6, 2, errcode, errbuf, errsz);
}

static int rt_omni_vit_pos(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    W4cReq req = {.op = 11}; W4cSlot ws[2]; RtOmniArg o[2]; W4cPlan pl;
    if (!rt_omni_raw_ints(a + 2, 5, req.p) || !rt_omni_lookup_args(st, a, 2, o, ws))
        return RT_OMNI_BAD("OMNI_VIT_POS expects x pos grid_h grid_w merge side D");
    if (rt_omni_plan(&req, ws, 2, &pl, errcode, errbuf, errsz, "OMNI_VIT_POS: dims/dtype/shape/aliasing mismatch") < 0) return -1;
    if (!rt_omni_ensure_module(st, errcode, errbuf, errsz)) return -1;
    uint32_t gh = (uint32_t)req.p[0], gw = (uint32_t)req.p[1], ms = (uint32_t)req.p[2], side = (uint32_t)req.p[3], D = (uint32_t)req.p[4];
    void *p[] = {&o[0].p, &o[1].p, &gh, &gw, &ms, &side, &D};
    return rt_omni_launch(st, RT_OMNI_FN_VIT_POS, (unsigned)pl.gx, 1u, 256u, p, o, 2, errcode, errbuf, errsz);
}

static int rt_omni_load_w4(RtState *st, char **a, int nnames, char *errcode, char *errbuf, size_t errsz) {
    if (st->cu.is_capturing) return rt_omni_err(errcode, "ERR_CAPTURE", errbuf, errsz, "OMNI_LOAD_W4 outside capture");
    if (!rt_st_cuda_ok(st) || !rt_w4t_supported(st))
        return rt_omni_err(errcode, "ERR_UNSUPPORTED", errbuf, errsz, "OMNI_LOAD_W4 requires an sm_80+ CUDA device");
    RtStState *s = rt_st_state(st);
    RtStFile *f = s ? rt_st_file(s, a[0]) : NULL;
    W4cSlot ws[2]; RtOmniArg o[2];
    if (!f || nnames < 1 || nnames > 8 || !rt_omni_lookup_args(st, a + 1, 2, o, ws))
        return RT_OMNI_BAD("OMNI_LOAD_W4 expects fid packed scales name1 [.. name8]");
    int idx[8]; uint64_t K = 0, N = 0, max_bytes = 0;
    for (int i = 0; i < nnames; ++i) {
        idx[i] = rt_st_lookup(f, a[3 + i]);
        if (idx[i] < 0) return rt_omni_err(errcode, "ERR_NOT_FOUND", errbuf, errsz, "OMNI_LOAD_W4: tensor %d not found", i);
        const RtStTensor *t = &f->tensors[idx[i]];
        int rtd = rt_st_dtypes[t->dtype].rt;
        if (t->rank != 2 || rtd < 0 || rt_st_float_code((RtDtype)rtd) < 0 || t->shape[0] == 0 || (i > 0 && t->shape[1] != K))
            return RT_OMNI_BAD("OMNI_LOAD_W4: tensor %d must be a 2-D float matrix sharing K", i);
        K = t->shape[1];
        if (__builtin_add_overflow(N, t->shape[0], &N)) return RT_OMNI_BAD("OMNI_LOAD_W4: row count overflow");
        if (t->end - t->begin > max_bytes) max_bytes = t->end - t->begin;
    }
    W4cReq req = {.op = 12, .p = {(int64_t)N, (int64_t)K}}; W4cPlan pl;
    if (rt_omni_plan(&req, ws, 2, &pl, errcode, errbuf, errsz, "OMNI_LOAD_W4: invalid K/N or packed/scales slots") < 0) return -1;
    if (!rt_st_ensure_module(st, s, errcode, errbuf, errsz) || !rt_w4t_ensure_module(st, errcode, errbuf, errsz) ||
        !rt_omni_ensure_module(st, errcode, errbuf, errsz)) return -1;
    uint32_t n32 = (uint32_t)N, k32 = (uint32_t)K;
    uint64_t words = pl.v[0], code_words = pl.v[1];
    CUdeviceptr raw = 0, cbuf = 0, err = 0;
    size_t raw_alloc = 0, cbuf_alloc = 0, err_alloc = 0;
    bool ok = rt_cuda_alloc_dev(st, (size_t)max_bytes, &raw, &raw_alloc) && rt_cuda_alloc_dev(st, 4, &err, &err_alloc) &&
              rt_cuda_alloc_dev(st, (size_t)(code_words * 4u), &cbuf, &cbuf_alloc);
    if (!ok) rt_omni_err(errcode, "ERR_OOM", errbuf, errsz, "OMNI_LOAD_W4: temporary allocation failed");
    if (ok && st->cu.cuMemsetD32Async(err, 0u, 1, st->cu.stream) != CUDA_SUCCESS) {
        rt_omni_err(errcode, "ERR_CUDA", errbuf, errsz, "OMNI_LOAD_W4: cuMemsetD32Async failed"); ok = false;
    }
    CUdeviceptr ps = o[1].p, pp = o[0].p;
    uint32_t row_off = 0;
    for (int i = 0; ok && i < nnames; ++i) {
        const RtStTensor *t = &f->tensors[idx[i]]; const RtStShard *sh = &f->shards[t->shard];
        ok = rt_st_upload(st, s, sh, sh->data_off + t->begin, t->end - t->begin, raw, NULL, errcode, errbuf, errsz);
        if (!ok) break;
        int sdt = rt_st_float_code((RtDtype)rt_st_dtypes[t->dtype].rt);
        uint32_t rows = (uint32_t)t->shape[0];
        void *qp[] = {&raw, &sdt, &cbuf, &ps, &rows, &k32, &row_off, &err};
        ok = rt_st_launch(st, ((RtOmniState *)st->omni_state)->fn[RT_OMNI_FN_QUANT_MSE], (uint64_t)rows * (k32 / 128u) * 32u, qp, errcode, errbuf, errsz) > 0;
        row_off += rows;
    }
    if (ok) { void *pk[] = {&cbuf, &pp, &n32, &k32, &k32}; ok = rt_st_launch(st, st->cu.fn_w4t_pack, words, pk, errcode, errbuf, errsz) > 0; }
    uint32_t flag = 0;
    if (ok) {
        bool cp = st->cu.cuMemcpyDtoHAsync_v2 && st->cu.cuMemcpyDtoHAsync_v2(&flag, err, 4, st->cu.stream) == CUDA_SUCCESS;
        CUresult sr = cp ? rt_cuda_sync(st) : CUDA_SUCCESS;
        if (!cp || sr != CUDA_SUCCESS) { st->poisoned = true; rt_omni_err(errcode, "ERR_SESSION_POISONED", errbuf, errsz, "OMNI_LOAD_W4: error-flag readback failed"); ok = false; }
        else if (flag) { RT_OMNI_BAD("OMNI_LOAD_W4: non-finite weights"); ok = false; }
    }
    if (!ok && !st->poisoned && (raw || cbuf || err)) (void)rt_cuda_sync(st);
    if (raw) rt_cuda_free_dev(st, raw, raw_alloc);
    if (cbuf) rt_cuda_free_dev(st, cbuf, cbuf_alloc);
    if (err) rt_cuda_free_dev(st, err, err_alloc);
    if (ok) s->tensors_loaded += (uint64_t)(uint32_t)nnames;
    return ok ? 1 : -1;
}

#endif

static int rt_cuda_omni_try_dispatch(RtState *st, const char *verb, char **toks, int ntoks,
                                     char *payload, size_t psz, char *errcode, char *errbuf, size_t errsz) {
    if (strncmp(verb, "OMNI_", 5) != 0) return 0;
    payload[0] = '\0';
#ifndef ALIEN_ML_HAVE_W4C_LEAVES
    (void)st; (void)toks; (void)ntoks; (void)psz;
    return rt_omni_err(errcode, "ERR_NO_CUDA", errbuf, errsz, "omni requires -DALIEN_ML_HAVE_W4C_LEAVES + rt_w4c_omni_mamba2_leaves.o");
#else
    if (strcmp(verb, "OMNI_LOAD_W4") == 0) {
        if (ntoks < 7 || ntoks > 14) return rt_omni_err(errcode, "ERR_PARSE", errbuf, errsz, "OMNI_LOAD_W4 expects fid packed scales name1 [.. name8]");
        return rt_omni_load_w4(st, toks + 3, ntoks - 6, errcode, errbuf, errsz);
    }
    static const struct { const char *name; int nargs; } verbs[] = {
        {"OMNI_PREPARE", 0}, {"OMNI_WAV_LOAD", 2}, {"OMNI_MEL_FILTERS", 5}, {"OMNI_MEL", 7},
        {"OMNI_AUDIO_CONV1", 8}, {"OMNI_IM2COL_S2", 7}, {"OMNI_FEAT_CF", 6}, {"OMNI_AUDIO_POS", 4},
        {"OMNI_WIN_ATTN", 8}, {"OMNI_LOAD_MOE_LAYER_W4", 10}, {"OMNI_MOE_GROUP", 6}, {"OMNI_MOE_W4_GU", 11},
        {"OMNI_MOE_W4_DOWN", 13}, {"OMNI_VIT_POS", 7},
    };
    int vi = -1;
    for (int i = 0; i < (int)(sizeof(verbs) / sizeof(verbs[0])); ++i)
        if (strcmp(verb, verbs[i].name) == 0) vi = i;
    if (vi < 0) return rt_omni_err(errcode, "ERR_PARSE", errbuf, errsz, "unknown OMNI verb");
    if (ntoks != 3 + verbs[vi].nargs) return rt_omni_err(errcode, "ERR_PARSE", errbuf, errsz, "%s expects %d arguments", verb, verbs[vi].nargs);
    char **a = toks + 3;
    switch (vi) {
        case 0: return rt_omni_ensure_module(st, errcode, errbuf, errsz) ? 1 : -1;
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
#endif
}

#endif /* ALIEN_ML_RT_CUDA_OMNI_H */
