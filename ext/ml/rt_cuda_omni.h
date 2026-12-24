#ifndef ALIEN_ML_RT_CUDA_OMNI_H
#define ALIEN_ML_RT_CUDA_OMNI_H

/* -------------------------------------------------------------------------
 * Qwen3-Omni native omni-modal kernels (Wave 5 Stream 22 + Wave C8B): thin C11 wrappers.
 * Pure-CPU RIFF/WAVE parsing, shape/overflow/aliasing validation and grid
 * planning live in ext/ml/kernels/rt_w4c_omni_mamba2_leaves.aln (w4c_om_*).
 * Pure-CPU WAV PCM decoding, Slaney Mel filterbank synthesis, audio-pos ninc,
 * 15-verb OMNI_* classification + 1/2-stage launch binding, and MoE/W4 tensor
 * validation live in ext/ml/kernels/rt_c8b_audio_omni_leaves.aln (c8b_om_*).
 * Pure-Alien PTX overlay (rt_cuda_omni_ptx.h) is emitted at build time from
 * ext/ml/kernels/emit_omni.aln (0 .local, 0 spills, 0 B stack).
 * ------------------------------------------------------------------------- */

#include <math.h>
#include <stdarg.h>
#include <stddef.h>
#include "rt_common.h"
#include "rt_path_guard.h"

#ifdef ALIEN_ML_HAVE_GENERATED_PTX
#if !defined(ALIEN_ML_HAVE_W4C_LEAVES) || !defined(ALIEN_ML_HAVE_C8B_LEAVES)
#error "rt_cuda_omni.h requires -DALIEN_ML_HAVE_W4C_LEAVES and -DALIEN_ML_HAVE_C8B_LEAVES on PTX builds"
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

#ifdef ALIEN_ML_HAVE_C8B_LEAVES
/* Pinned 32-byte verb descriptor matching C8bOmVerbSpec in rt_c8b_audio_omni_leaves.aln. */
typedef struct {
    uint8_t w4c_op, n_slots, n_ints, fn1, bx1_sh, gy1_mode, n_p1, n_p2, fn2, bx2_sh, cap1, cap2;
    uint8_t p1[12], p2[4], pad[4];
} C8bOmVerbSpecDesc;

_Static_assert(sizeof(C8bOmVerbSpecDesc) == 32 && offsetof(C8bOmVerbSpecDesc, p1) == 12 &&
               offsetof(C8bOmVerbSpecDesc, p2) == 24, "C8bOmVerbSpecDesc must match C8bOmVerbSpec");

extern int64_t c8b_om_decode_wav_pcm(const uint8_t *raw, int64_t rlen, int64_t data_off, int64_t ns,
                                     int64_t fmt, uint8_t *out_f32, int64_t olen);
extern int64_t c8b_om_fill_mel_filters(int64_t n_fft, int64_t n_mels, int64_t sr, int64_t fmax,
                                       uint8_t *out_f32, int64_t olen);
extern int64_t c8b_om_audio_pos_ninc(int64_t dv);
extern int64_t c8b_om_classify_verb(const uint8_t *verb, int64_t vlen, int64_t ntoks, uint8_t *out_spec, int64_t splen);
extern int64_t c8b_om_check_moe_expert(const uint8_t *meta, int64_t mlen, int64_t ui, int64_t ud, int64_t e,
                                       const uint8_t *words, int64_t wlen, uint8_t *out_offs, int64_t olen);
extern int64_t c8b_om_plan_w4_tensors(const uint8_t *meta, int64_t mlen, int64_t nnames, uint8_t *out, int64_t olen);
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

/* Kernel ordinals emitted as fn1 / fn2 by c8b_om_classify_verb. */
_Static_assert(RT_OMNI_FN_MEL_POWER == 0 && RT_OMNI_FN_MEL_NORM == 1 && RT_OMNI_FN_CONV1 == 2 && RT_OMNI_FN_IM2COL == 3 &&
               RT_OMNI_FN_FEAT_CF == 4 && RT_OMNI_FN_POS == 5 && RT_OMNI_FN_WIN_ATTN == 6 && RT_OMNI_FN_MOE_GROUP == 7 &&
               RT_OMNI_FN_MOE_GU == 8 && RT_OMNI_FN_MOE_DOWN == 9 && RT_OMNI_FN_MOE_REDUCE == 10 &&
               RT_OMNI_FN_VIT_POS == 11 && RT_OMNI_FN_COUNT == 13, "RT_OMNI_FN_* order must match rt_c8b_audio_omni_leaves.aln");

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
static inline bool rt_omni_parse_wav(const unsigned char *buf, size_t len, const unsigned char **data, uint64_t *nsamp,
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
#endif

#if defined(ALIEN_ML_HAVE_W4C_LEAVES) && defined(ALIEN_ML_HAVE_C8B_LEAVES)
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
    size_t psz_b = (size_t)ns * sizeof(float);
    uint8_t *pcm = (uint8_t *)malloc(psz_b);
    if (!pcm) { free(buf); return rt_omni_err(errcode, "ERR_OOM", errbuf, errsz, "OMNI_WAV_LOAD: host buffer allocation failed"); }
    int64_t dok = c8b_om_decode_wav_pcm(buf, (int64_t)len, (int64_t)(data - buf), (int64_t)ns, fmt, pcm, (int64_t)psz_b);
    free(buf);
    CUresult r = (dok == 0) ? st->cu.cuMemcpyHtoD_v2(dst->dev_ptr, pcm, psz_b) : (CUresult)1;
    free(pcm);
    if (r != CUDA_SUCCESS) return rt_omni_err(errcode, "ERR_CUDA", errbuf, errsz, "OMNI_WAV_LOAD upload failed: %d", (int)r);
    snprintf(payload, psz, "%" PRIu64 " %u", ns, rate);
    return 1;
}

static int rt_omni_mel_filters(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    if (st->cu.is_capturing) return rt_omni_err(errcode, "ERR_CAPTURE", errbuf, errsz, "OMNI_MEL_FILTERS outside capture");
    W4cReq req = {.op = 0}; W4cSlot ws[1]; RtOmniArg fb[1]; W4cPlan pl;
    if (!rt_omni_raw_ints(a + 1, 4, req.p) || !rt_omni_lookup_args(st, a, 1, fb, ws))
        return RT_OMNI_BAD("OMNI_MEL_FILTERS expects fb n_fft(400) n_mels sample_rate fmax");
    if (rt_omni_plan(&req, ws, 1, &pl, errcode, errbuf, errsz, "OMNI_MEL_FILTERS: invalid params or f32 fb slot") < 0) return -1;
    size_t bsz = (size_t)(req.p[0] / 2 + 1) * (size_t)req.p[1] * sizeof(float);
    uint8_t *bank = (uint8_t *)malloc(bsz);
    if (!bank) return rt_omni_err(errcode, "ERR_OOM", errbuf, errsz, "OMNI_MEL_FILTERS: host allocation failed");
    int64_t ok = c8b_om_fill_mel_filters(req.p[0], req.p[1], req.p[2], req.p[3], bank, (int64_t)bsz);
    CUresult r = (ok == 0) ? st->cu.cuMemcpyHtoD_v2(fb[0].p, bank, bsz) : (CUresult)1;
    free(bank);
    return r == CUDA_SUCCESS ? 1 : rt_omni_err(errcode, "ERR_CUDA", errbuf, errsz, "OMNI_MEL_FILTERS upload failed: %d", (int)r);
}

/* Executes any of the 10 Omni device kernel verbs driven by Alien-S C8bOmVerbSpecDesc (vid = 1..10). */
static int rt_omni_exec_device(RtState *st, const C8bOmVerbSpecDesc *sp, int64_t vid, char **a, const char *verb,
                               char *errcode, char *errbuf, size_t errsz) {
    static const char *const k_usage[10] = {
        "wav fb mel out n T n_mels", "mel w b out T n_mels chunk C", "in col nch H W C act(0|1)", "in out nch H W C",
        "x rows D period", "q k v out N H D win", "topk_ids offs pairs T E K", "x pgu sgu offs pairs inter T I D E K",
        "inter pdn sdn topk_w offs pairs dtmp out T D I E K", "x pos grid_h grid_w merge side D"
    };
    W4cReq req = {.op = sp->w4c_op};
    W4cSlot ws[8];
    RtOmniArg o[8];
    W4cPlan pl;
    if (!rt_omni_raw_ints(a + sp->n_slots, sp->n_ints, req.p) || !rt_omni_lookup_args(st, a, sp->n_slots, o, ws))
        return RT_OMNI_BAD("%s expects %s", verb, k_usage[vid - 1]);
    if (rt_omni_plan(&req, ws, sp->n_slots, &pl, errcode, errbuf, errsz, "") < 0)
        return RT_OMNI_BAD("%s: dims/dtype/shape/aliasing mismatch", verb);
    if (!rt_omni_ensure_module(st, errcode, errbuf, errsz)) return -1;
    uint32_t up[5] = {(uint32_t)req.p[0], (uint32_t)req.p[1], (uint32_t)req.p[2], (uint32_t)req.p[3], (uint32_t)req.p[4]};
    uint32_t uv[3] = {(uint32_t)pl.v[0], (uint32_t)pl.v[1], (uint32_t)pl.v[2]};
    float f_aux = 0.125f;
    if (sp->w4c_op == 5u) {
        uint32_t nb = (uint32_t)c8b_om_audio_pos_ninc(req.p[1]);
        memcpy(&f_aux, &nb, 4);
    }
    void *p1[12], *p2[4];
    for (int i = 0; i < sp->n_p1; ++i) {
        uint8_t c = sp->p1[i];
        p1[i] = (c < 8u) ? (void *)&o[c].p : (c < 20u ? (void *)&up[c - 10u] : (c < 30u ? (void *)&uv[c - 20u] : (void *)&f_aux));
    }
    unsigned gx1 = (sp->gy1_mode == 2u) ? 1u : (unsigned)pl.gx;
    unsigned gy1 = (sp->gy1_mode == 1u) ? (unsigned)pl.gy : 1u;
    if (rt_omni_launch(st, sp->fn1, gx1, gy1, 1u << sp->bx1_sh, p1, o, sp->cap1, errcode, errbuf, errsz) < 0) return -1;
    if (sp->n_p2 > 0u) {
        for (int i = 0; i < sp->n_p2; ++i) {
            uint8_t c = sp->p2[i];
            p2[i] = (c < 8u) ? (void *)&o[c].p : (c < 20u ? (void *)&up[c - 10u] : (void *)&uv[c - 20u]);
        }
        unsigned gx2 = (sp->w4c_op == 10u) ? (unsigned)pl.gz : 1u;
        unsigned gy2 = (sp->w4c_op == 10u) ? (unsigned)req.p[0] : 1u;
        return rt_omni_launch(st, sp->fn2, gx2, gy2, 1u << sp->bx2_sh, p2, o + (sp->cap2 >> 4), sp->cap2 & 15u, errcode, errbuf, errsz);
    }
    return 1;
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
    uint32_t uI = (uint32_t)req.p[3], uD = (uint32_t)req.p[4], u2I = 2u * uI;
    uint64_t words[4] = {pl.v[0], pl.v[1], pl.v[2], pl.v[3]};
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
        int idx[3], sdt[3];
        const RtStTensor *ten[3];
        int64_t meta[12];
        uint64_t offs[6];
        for (int p = 0; p < 3; ++p) {
            snprintf(nm[p], sizeof(nm[p]), "%s.layers.%d.mlp.experts.%d.%s_proj.weight", pfx, layer, e, proj[p]);
            idx[p] = rt_st_lookup(f, nm[p]);
            if (idx[p] < 0) break;
            ten[p] = &f->tensors[idx[p]];
            int rtd = rt_st_dtypes[ten[p]->dtype].rt;
            sdt[p] = rtd >= 0 ? rt_st_float_code((RtDtype)rtd) : -1;
            meta[p * 4 + 0] = ten[p]->rank;
            meta[p * 4 + 1] = sdt[p];
            meta[p * 4 + 2] = (int64_t)ten[p]->shape[0];
            meta[p * 4 + 3] = (int64_t)ten[p]->shape[1];
        }
        if (idx[0] < 0 || idx[1] < 0 || idx[2] < 0) {
            rt_omni_err(errcode, "ERR_NOT_FOUND", errbuf, errsz, "OMNI_LOAD_MOE_LAYER_W4: missing expert %d of layer %d", e, layer);
            ok = false;
            break;
        }
        if (c8b_om_check_moe_expert((const uint8_t *)meta, (int64_t)sizeof(meta), uI, uD, e,
                                    (const uint8_t *)words, (int64_t)sizeof(words), (uint8_t *)offs, (int64_t)sizeof(offs)) != 0) {
            RT_OMNI_BAD("OMNI_LOAD_MOE_LAYER_W4: bad shape/dtype for expert %d of layer %d", e, layer);
            ok = false;
            break;
        }
        CUdeviceptr dgu = o[0].p + offs[0], dsgu = o[1].p + offs[1], ddn = o[2].p + offs[2], dsdn = o[3].p + offs[3];
        CUfunction fnq = ((RtOmniState *)st->omni_state)->fn[RT_OMNI_FN_QUANT_MSE];
        for (int p = 0; ok && p < 2; ++p) {
            const RtStShard *sh = &f->shards[ten[p]->shard];
            ok = rt_st_upload(st, s, sh, sh->data_off + ten[p]->begin, ten[p]->end - ten[p]->begin, raw, NULL, errcode, errbuf, errsz);
            if (ok) {
                uint32_t roff = p == 0 ? 0u : uI;
                void *qp[] = {&raw, &sdt[p], &cbuf, &dsgu, &uI, &uD, &roff, &err};
                ok = rt_st_launch(st, fnq, offs[4], qp, errcode, errbuf, errsz) > 0;
            }
        }
        if (ok) {
            void *pp[] = {&cbuf, &dgu, &u2I, &uD, &uD};
            ok = rt_st_launch(st, st->cu.fn_w4t_pack, words[0], pp, errcode, errbuf, errsz) > 0;
        }
        const RtStShard *shd = &f->shards[ten[2]->shard];
        if (ok) ok = rt_st_upload(st, s, shd, shd->data_off + ten[2]->begin, ten[2]->end - ten[2]->begin, raw, NULL, errcode, errbuf, errsz);
        if (ok) {
            uint32_t roff = 0u;
            void *qp[] = {&raw, &sdt[2], &cbuf, &dsdn, &uD, &uI, &roff, &err};
            ok = rt_st_launch(st, fnq, offs[5], qp, errcode, errbuf, errsz) > 0;
        }
        if (ok) {
            void *pp[] = {&cbuf, &ddn, &uD, &uI, &uI};
            ok = rt_st_launch(st, st->cu.fn_w4t_pack, words[1], pp, errcode, errbuf, errsz) > 0;
        }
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

static int rt_omni_load_w4(RtState *st, char **a, int nnames, char *errcode, char *errbuf, size_t errsz) {
    if (st->cu.is_capturing) return rt_omni_err(errcode, "ERR_CAPTURE", errbuf, errsz, "OMNI_LOAD_W4 outside capture");
    if (!rt_st_cuda_ok(st) || !rt_w4t_supported(st))
        return rt_omni_err(errcode, "ERR_UNSUPPORTED", errbuf, errsz, "OMNI_LOAD_W4 requires an sm_80+ CUDA device");
    RtStState *s = rt_st_state(st);
    RtStFile *f = s ? rt_st_file(s, a[0]) : NULL;
    W4cSlot ws[2]; RtOmniArg o[2];
    if (!f || nnames < 1 || nnames > 8 || !rt_omni_lookup_args(st, a + 1, 2, o, ws))
        return RT_OMNI_BAD("OMNI_LOAD_W4 expects fid packed scales name1 [.. name8]");
    int idx[8], found = 0;
    int64_t meta[8 * 5];
    uint64_t plan3[3] = {0, 0, 0};
    for (; found < nnames && (idx[found] = rt_st_lookup(f, a[3 + found])) >= 0; ++found) {
        const int i = found;
        const RtStTensor *t = &f->tensors[idx[i]];
        int rtd = rt_st_dtypes[t->dtype].rt;
        meta[i * 5 + 0] = t->rank;
        meta[i * 5 + 1] = rtd >= 0 ? rt_st_float_code((RtDtype)rtd) : -1;
        meta[i * 5 + 2] = (int64_t)t->shape[0];
        meta[i * 5 + 3] = (int64_t)t->shape[1];
        meta[i * 5 + 4] = (int64_t)(t->end - t->begin);
    }
    /* The found prefix is validated first: a malformed earlier tensor outranks a missing later one. */
    if (found > 0 && c8b_om_plan_w4_tensors((const uint8_t *)meta, (int64_t)sizeof(meta), found, (uint8_t *)plan3,
                                            (int64_t)sizeof(plan3)) != 0)
        return RT_OMNI_BAD("OMNI_LOAD_W4: tensors must be 2-D float matrices sharing K without overflow");
    if (found < nnames)
        return rt_omni_err(errcode, "ERR_NOT_FOUND", errbuf, errsz, "OMNI_LOAD_W4: tensor %d not found", found);
    uint64_t N = plan3[0], K = plan3[1], max_bytes = plan3[2];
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
#if !defined(ALIEN_ML_HAVE_W4C_LEAVES) || !defined(ALIEN_ML_HAVE_C8B_LEAVES)
    (void)st; (void)toks; (void)ntoks; (void)psz;
    return rt_omni_err(errcode, "ERR_NO_CUDA", errbuf, errsz, "omni requires -DALIEN_ML_HAVE_W4C_LEAVES and -DALIEN_ML_HAVE_C8B_LEAVES");
#else
    C8bOmVerbSpecDesc sp = {0};
    int64_t vid = c8b_om_classify_verb((const uint8_t *)verb, (int64_t)strnlen(verb, 23u), ntoks, (uint8_t *)&sp, (int64_t)sizeof(sp));
    if (vid == 0) return 0;
    if (vid == -1) return rt_omni_err(errcode, "ERR_PARSE", errbuf, errsz, "unknown OMNI verb");
    if (vid == -2) return rt_omni_err(errcode, "ERR_PARSE", errbuf, errsz, "%s: wrong argument count", verb);
    char **a = toks + 3;
    if (vid == 100) return rt_omni_ensure_module(st, errcode, errbuf, errsz) ? 1 : -1;
    if (vid == 101) return rt_omni_wav_load(st, a, payload, psz, errcode, errbuf, errsz);
    if (vid == 102) return rt_omni_mel_filters(st, a, errcode, errbuf, errsz);
    if (vid == 103) return rt_omni_load_moe_layer_w4(st, a, errcode, errbuf, errsz);
    if (vid == 104) return rt_omni_load_w4(st, a, ntoks - 6, errcode, errbuf, errsz);
    return rt_omni_exec_device(st, &sp, vid, a, verb, errcode, errbuf, errsz);
#endif
}

#undef RT_OMNI_BAD
#endif /* ALIEN_ML_RT_CUDA_OMNI_H */
