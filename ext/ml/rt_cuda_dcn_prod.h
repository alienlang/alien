#ifndef ALIEN_ML_RT_CUDA_DCN_PROD_H
#define ALIEN_ML_RT_CUDA_DCN_PROD_H

/* -------------------------------------------------------------------------
 * Fused production ranking primitives (DCNv2 / DIN / multi-task heads):
 * thin C11 CUDA driver & stream-workspace wrappers. Pure-CPU validation,
 * dtype/alignment/window-disjointness/aliasing checks and row-chunk/grid
 * planning live in ext/ml/kernels/rt_w4c_qwen3_dcn_leaves.aln (w4c_dcn_*).
 * Pure-Alien PTX overlay (rt_cuda_dcn_prod_ptx.h) is emitted at build time
 * from ext/ml/kernels/emit_dcn_prod.aln (0 .local, 0 spills, 0 B stack).
 * ------------------------------------------------------------------------- */

#include "rt_common.h"
#include <stdarg.h>

#ifdef ALIEN_ML_HAVE_GENERATED_PTX
#ifndef ALIEN_ML_HAVE_W4C_LEAVES
#error "rt_cuda_dcn_prod.h requires -DALIEN_ML_HAVE_W4C_LEAVES + rt_w4c_qwen3_dcn_leaves.o on PTX builds"
#endif
#include "rt_cuda_dcn_prod_ptx.h"
#endif

#ifdef ALIEN_ML_HAVE_W4C_LEAVES
extern int64_t w4c_dcn_grave_next_cap(int64_t ng, int64_t cg, int64_t add_n, int64_t esz);
extern int64_t w4c_dcn_plan_op(const uint8_t *req, int64_t req_len, const uint8_t *slots, int64_t slots_len,
                               uint8_t *out, int64_t out_len);
#endif

#define RT_DCN_CNT_SLOTS 4096u
#define RT_DCN_MT_CNT (RT_DCN_CNT_SLOTS - 1u)
#define RT_DCN_MAX_ROW_CHUNKS 64
#define RT_DCN_MAX_DIM (1 << 24)
#define RT_DCN_MAX_B (INT32_MAX - 1024)
#define RT_DCN_MAX_STREAM_WS                                                                                           \
    32 /* > 15 user + default + comm streams (C4 X-5: 16 refused DCN/multi-task work on the 17th live stream) */
_Static_assert(RT_DCN_MT_CNT == 4095u && RT_DCN_MAX_ROW_CHUNKS == 64 && RT_DCN_MAX_DIM == 16777216 &&
                   RT_DCN_MAX_B == 2147482623,
               "DcnConsts");

/* Last-CTA counters and row-chunk partials are private to one CUstream: kernels on different
 * streams never share them. Kernels captured into a CUDA Graph keep the workspace of the capture
 * stream, so replaying such a graph concurrently with eager DCN/multi-task work on that same
 * capture stream (or replaying it on two streams at once) is unsupported. */
typedef struct {
    CUstream stream;
    CUdeviceptr cnt, part;
    size_t part_floats;
    RtGraphUses uses;
} RtDcnStreamWs;
/* A retired buffer and the captures that may still replay into it. */
typedef struct {
    CUdeviceptr ptr;
    RtGraphUses uses;
} RtDcnGrave;

typedef struct {
    CUmodule mod;
    CUfunction cross_fwd[2], cross_bwd[2][2], add3[3], mt_bce[2], preproc[2][2], att_fwd[2], att_bwd[2];
    int sm_count, n_ws, n_grave, cap_grave;
    RtDcnStreamWs ws[RT_DCN_MAX_STREAM_WS];
    RtDcnGrave *grave;
} RtDcnProdCtx;

#ifdef ALIEN_ML_HAVE_GENERATED_PTX
static void rt_cuda_dcn_prod_teardown(void *vst) {
    RtState *st = (RtState *)vst;
    RtDcnProdCtx *cx = (RtDcnProdCtx *)st->cu.dcn_prod;
    if (!cx) return;
    bool cap_blocked = st->cu.is_capturing || st->cu.capture_stuck;
    bool cu_ok = st->cu.loaded && !st->poisoned && !cap_blocked;
    if (cu_ok && st->cu.cuMemFree_v2) {
        for (int i = 0; i < cx->n_ws; ++i) {
            if (cx->ws[i].cnt) (void)st->cu.cuMemFree_v2(cx->ws[i].cnt);
            if (cx->ws[i].part) (void)st->cu.cuMemFree_v2(cx->ws[i].part);
        }
        for (int i = 0; i < cx->n_grave; ++i)
            if (cx->grave[i].ptr) (void)st->cu.cuMemFree_v2(cx->grave[i].ptr);
    }
    if (cx->mod) {
        if (cu_ok && st->cu.cuModuleUnload)
            (void)st->cu.cuModuleUnload(cx->mod);
        else if (cap_blocked)
            (void)rt_cublas_defer_stuck_handle((void *)cx->mod);
    }
    free(cx->grave);
    free(cx);
    st->cu.dcn_prod = NULL;
    st->cu.dcn_prod_teardown = NULL;
}
#endif

static bool rt_dcn_fail(char *errcode, const char *code, char *errbuf, size_t errsz, const char *fmt, ...) {
    if (errcode) snprintf(errcode, 64, "%s", code);
    if (errbuf && errsz > 0) {
        va_list ap;
        va_start(ap, fmt);
        vsnprintf(errbuf, errsz, fmt, ap);
        va_end(ap);
    }
    return false;
}

#ifdef ALIEN_ML_HAVE_W4C_LEAVES
static RtDcnProdCtx *rt_cuda_ensure_dcn_prod(RtState *st, char *errcode, char *errbuf, size_t errsz) {
    if (st->cu.dcn_prod) return (RtDcnProdCtx *)st->cu.dcn_prod;
    if (!st->is_cuda || !st->cu.loaded) {
        rt_dcn_fail(errcode, "ERR_NO_CUDA", errbuf, errsz, "CUDA not initialized");
        return NULL;
    }
    if (st->cu.is_mock) {
        rt_dcn_fail(errcode, "ERR_UNSUPPORTED", errbuf, errsz, "fused DCN/DIN kernels require a physical CUDA backend");
        return NULL;
    }
    if (st->cu.is_capturing) {
        rt_dcn_fail(errcode, "ERR_CAPTURE", errbuf, errsz,
                    "DCN/DIN module must be warmed up before CUDA Graph capture");
        return NULL;
    }
#ifndef ALIEN_ML_HAVE_GENERATED_PTX
    rt_dcn_fail(errcode, "ERR_NO_CUDA", errbuf, errsz, "dcn_prod built without generated PTX overlay");
    return NULL;
#else
    RtDcnProdCtx *cx = (RtDcnProdCtx *)calloc(1, sizeof(RtDcnProdCtx));
    if (!cx) {
        rt_dcn_fail(errcode, "ERR_OOM", errbuf, errsz, "DCN ctx alloc failed");
        return NULL;
    }
    CUresult r = st->cu.cuModuleLoadDataEx(&cx->mod, RT_CUDA_DCN_PROD_PTX, 0, NULL, NULL);
    if (r != CUDA_SUCCESS || !cx->mod) {
        free(cx);
        rt_dcn_fail(errcode, "ERR_CUDA", errbuf, errsz, "cuModuleLoadDataEx(dcn_prod) failed: %d", (int)r);
        return NULL;
    }
    static const char *const names[] = {"alien_dcn_cross_fwd_f32",
                                        "alien_dcn_cross_fwd_bf16",
                                        "alien_dcn_cross_bwd_f32_s",
                                        "alien_dcn_cross_bwd_f32_v",
                                        "alien_dcn_cross_bwd_bf16_s",
                                        "alien_dcn_cross_bwd_bf16_v",
                                        "alien_dcn_add3_f32",
                                        "alien_dcn_add3_bf16",
                                        "alien_dcn_add3_bf16_af32",
                                        "alien_mt_bce_f32",
                                        "alien_mt_bce_bf16",
                                        "alien_dense_preproc_f32_f32",
                                        "alien_dense_preproc_f32_bf16",
                                        "alien_dense_preproc_bf16_f32",
                                        "alien_dense_preproc_bf16_bf16",
                                        "alien_seq_attn_fwd_f32",
                                        "alien_seq_attn_fwd_bf16",
                                        "alien_seq_attn_bwd_f32",
                                        "alien_seq_attn_bwd_bf16"};
    CUfunction *slots[] = {&cx->cross_fwd[0],    &cx->cross_fwd[1],    &cx->cross_bwd[0][0], &cx->cross_bwd[0][1],
                           &cx->cross_bwd[1][0], &cx->cross_bwd[1][1], &cx->add3[0],         &cx->add3[1],
                           &cx->add3[2],         &cx->mt_bce[0],       &cx->mt_bce[1],       &cx->preproc[0][0],
                           &cx->preproc[0][1],   &cx->preproc[1][0],   &cx->preproc[1][1],   &cx->att_fwd[0],
                           &cx->att_fwd[1],      &cx->att_bwd[0],      &cx->att_bwd[1]};
    for (size_t i = 0; i < sizeof(names) / sizeof(names[0]); ++i) {
        if (st->cu.cuModuleGetFunction(slots[i], cx->mod, names[i]) != CUDA_SUCCESS) {
            st->cu.cuModuleUnload(cx->mod);
            free(cx);
            rt_dcn_fail(errcode, "ERR_CUDA", errbuf, errsz, "cuModuleGetFunction(%s) failed", names[i]);
            return NULL;
        }
    }
    int sms = 0;
    if (!st->cu.cuDeviceGetAttribute || st->cu.cuDeviceGetAttribute(&sms, 16, st->cu.dev) != CUDA_SUCCESS || sms <= 0)
        sms = 108;
    cx->sm_count = sms;
    st->cu.dcn_prod = cx;
    st->cu.dcn_prod_teardown = rt_cuda_dcn_prod_teardown;
    return cx;
#endif
}

static bool rt_dcn_stream_live(const RtState *st, CUstream s) {
    if (s == st->cu.stream) return true;
    const RtCudaStreamsState *ss = (const RtCudaStreamsState *)st->streams_state;
    if (!ss) return false;
    if (s == ss->default_stream || rt_streams_is_comm(ss, s)) return true;
    for (int i = 1; i < RT_MAX_STREAMS; ++i)
        if (ss->stream_used[i] && ss->streams[i] == s) return true;
    return false;
}

static bool rt_dcn_grave_reserve(RtDcnProdCtx *cx, int n) {
    if (!cx) return false;
    int64_t nc = w4c_dcn_grave_next_cap(cx->n_grave, cx->cap_grave, n, (int64_t)sizeof(RtDcnGrave));
    if (nc < 0) return false;
    if (nc == 0) return true;
    RtDcnGrave *ng = (RtDcnGrave *)realloc(cx->grave, (size_t)nc * sizeof(RtDcnGrave));
    if (!ng) return false;
    cx->grave = ng;
    cx->cap_grave = (int)nc;
    return true;
}

static RtDcnStreamWs *rt_dcn_ws(RtState *st, RtDcnProdCtx *cx, size_t part_floats, char *errcode, char *errbuf,
                                size_t errsz) {
    if (cx->n_grave > 0 && !st->cu.is_capturing) {
        for (int i = 0; i < cx->n_grave;) {
            if (cx->grave[i].ptr && rt_cgraph_uses_live(st, cx->grave[i].uses)) {
                ++i;
                continue;
            }
            if (cx->grave[i].ptr) rt_cuda_free_quiesced(st, cx->grave[i].ptr);
            cx->grave[i] = cx->grave[--cx->n_grave];
        }
    }
    RtDcnStreamWs *w = NULL;
    for (int i = 0; i < cx->n_ws; ++i)
        if (cx->ws[i].stream == st->cu.stream) {
            w = &cx->ws[i];
            break;
        }
    if (w && (part_floats == 0 || (w->part && w->part_floats >= part_floats))) {
        rt_cgraph_note_use(st, &w->uses);
        return w;
    }
    if (st->cu.is_capturing) {
        rt_dcn_fail(errcode, "ERR_CAPTURE", errbuf, errsz, "DCN/multi-task workspace must be warmed up before capture");
        return NULL;
    }
    if (!w) {
        RtDcnStreamWs *dead = NULL;
        for (int i = 0; i < cx->n_ws && !w; ++i) {
            if (rt_dcn_stream_live(st, cx->ws[i].stream)) continue;
            if (!rt_cgraph_uses_live(st, cx->ws[i].uses))
                w = &cx->ws[i];
            else if (!dead)
                dead = &cx->ws[i];
        }
        if (w) {
            w->stream = st->cu.stream;
            w->uses = (RtGraphUses){0, 0};
        } else if (cx->n_ws < RT_DCN_MAX_STREAM_WS)
            dead = NULL;
        else if (!dead) {
            rt_dcn_fail(errcode, "ERR_INVALID_ARG", errbuf, errsz, "too many streams used with DCN/multi-task kernels");
            return NULL;
        }
        if (!w) {
            if (dead && !rt_dcn_grave_reserve(cx, 2)) {
                rt_dcn_fail(errcode, "ERR_OOM", errbuf, errsz, "DCN graveyard alloc failed");
                return NULL;
            }
            CUdeviceptr c = 0;
            if (st->cu.cuMemAlloc_v2(&c, (size_t)RT_DCN_CNT_SLOTS * 4u) != CUDA_SUCCESS || !c) {
                rt_dcn_fail(errcode, "ERR_OOM", errbuf, errsz, "DCN counter workspace alloc failed");
                return NULL;
            }
            if (st->cu.cuMemsetD32Async(c, 0u, RT_DCN_CNT_SLOTS, st->cu.stream) != CUDA_SUCCESS) {
                rt_cuda_free_quiesced(st, c);
                rt_dcn_fail(errcode, "ERR_CUDA", errbuf, errsz, "DCN counter workspace memset failed");
                return NULL;
            }
            if (dead) {
                if (dead->cnt) cx->grave[cx->n_grave++] = (RtDcnGrave){dead->cnt, dead->uses};
                if (dead->part) cx->grave[cx->n_grave++] = (RtDcnGrave){dead->part, dead->uses};
                w = dead;
            } else
                w = &cx->ws[cx->n_ws++];
            *w = (RtDcnStreamWs){st->cu.stream, c, 0, 0, {0, 0}};
        }
    }
    if (part_floats == 0 || (w->part && w->part_floats >= part_floats)) return w;
    size_t nf = w->part_floats * 2;
    if (nf < part_floats) nf = part_floats;
    nf = (nf + 65535u) & ~(size_t)65535u;
    if (!rt_dcn_grave_reserve(cx, 1)) {
        rt_dcn_fail(errcode, "ERR_OOM", errbuf, errsz, "DCN graveyard alloc failed");
        return NULL;
    }
    CUdeviceptr p = 0;
    if (st->cu.cuMemAlloc_v2(&p, nf * 4u) != CUDA_SUCCESS || !p) {
        rt_dcn_fail(errcode, "ERR_OOM", errbuf, errsz, "DCN partial workspace cuMemAlloc failed");
        return NULL;
    }
    if (w->part) cx->grave[cx->n_grave++] = (RtDcnGrave){w->part, w->uses};
    w->part = p;
    w->part_floats = nf;
    return w;
}

static bool rt_dcn_launch(RtState *st, CUfunction fn, unsigned gx, unsigned gy, unsigned bx, unsigned by, void **params,
                          const char *what, char *errcode, char *errbuf, size_t errsz) {
    CUresult r = st->cu.cuLaunchKernel(fn, gx, gy, 1u, bx, by, 1u, 0, st->cu.stream, params, NULL);
    if (r != CUDA_SUCCESS) return rt_dcn_fail(errcode, "ERR_CUDA", errbuf, errsz, "%s launch failed: %d", what, (int)r);
    st->cuda_launches++;
    return true;
}

static bool rt_dcn_plan(const W4cReq *req, const RtSlot *const *s, int ns, W4cPlan *pl, char *errcode, char *errbuf,
                        size_t errsz, const char *msg) {
    memset(pl, 0, sizeof(*pl));
    W4cSlot ws[10];
    for (int i = 0; i < ns; ++i)
        ws[i] = w4c_pack_slot(s[i], false);
    if (w4c_dcn_plan_op((const uint8_t *)req, (int64_t)sizeof(*req), (const uint8_t *)ws,
                        (int64_t)((size_t)ns * sizeof(W4cSlot)), (uint8_t *)pl, (int64_t)sizeof(*pl)) < 0)
        return rt_dcn_fail(errcode, "ERR_INVALID_ARG", errbuf, errsz, "%s", msg);
    return true;
}

static bool rt_dcn_cross_fwd(RtState *st, RtSlot *x0, RtSlot *xl, RtSlot *h, RtSlot *bias, RtSlot *out, int32_t B,
                             int32_t Dx, char *errcode, char *errbuf, size_t errsz) {
    RtDcnProdCtx *cx = rt_cuda_ensure_dcn_prod(st, errcode, errbuf, errsz);
    if (!cx) return false;
    W4cReq req = {.op = 0, .p = {B, Dx, cx->sm_count}};
    const RtSlot *all[5] = {out, x0, xl, h, bias};
    W4cPlan pl;
    if (!rt_dcn_plan(&req, all, 5, &pl, errcode, errbuf, errsz,
                     "DCNV2_CROSS_FWD: invalid dims, dtypes, slots, or aliasing"))
        return false;
    int32_t vec = (int32_t)pl.v[0];
    CUdeviceptr p0 = x0->dev_ptr, p1 = xl->dev_ptr, p2 = h->dev_ptr, p3 = bias->dev_ptr, p4 = out->dev_ptr;
    void *params[8] = {&p0, &p1, &p2, &p3, &p4, &B, &Dx, &vec};
    return rt_dcn_launch(st, cx->cross_fwd[pl.fn], (unsigned)pl.gx, 1u, 256u, 1u, params, "DCNV2_CROSS_FWD", errcode,
                         errbuf, errsz);
}

static bool rt_dcn_cross_bwd(RtState *st, RtSlot *gres, RtSlot *gp, RtSlot *x0, RtSlot *h, RtSlot *bias, RtSlot *gout,
                             RtSlot *dh, RtSlot *dx0, RtSlot *db, int32_t B, int32_t Dx, int32_t accum, char *errcode,
                             char *errbuf, size_t errsz) {
    RtDcnProdCtx *cx = rt_cuda_ensure_dcn_prod(st, errcode, errbuf, errsz);
    if (!cx) return false;
    W4cReq req = {.op = 1, .p = {B, Dx, accum, cx->sm_count}};
    const RtSlot *all[9] = {gout, dh, dx0, db, gres, gp, x0, h, bias};
    W4cPlan pl;
    if (!rt_dcn_plan(&req, all, 9, &pl, errcode, errbuf, errsz,
                     "DCNV2_CROSS_BWD: invalid dims, dtypes, slots, or aliasing"))
        return false;
    RtDcnStreamWs *ws = rt_dcn_ws(st, cx, (size_t)pl.v[1], errcode, errbuf, errsz);
    if (!ws) return false;
    int32_t rows = (int32_t)pl.v[0], flags = (int32_t)pl.flags;
    CUdeviceptr p0 = gres->dev_ptr, p1 = gp ? gp->dev_ptr : 0, p2 = x0->dev_ptr, p3 = h->dev_ptr, p4 = bias->dev_ptr,
                p5 = gout ? gout->dev_ptr : 0, p6 = dh->dev_ptr, p7 = dx0->dev_ptr, p8 = ws->part, p9 = ws->cnt,
                p10 = db->dev_ptr;
    void *params[15] = {&p0, &p1, &p2, &p3, &p4, &p5, &p6, &p7, &p8, &p9, &p10, &B, &Dx, &rows, &flags};
    return rt_dcn_launch(st, cx->cross_bwd[pl.fn][pl.v[2]], (unsigned)pl.gx, (unsigned)pl.gy, 32u, 8u, params,
                         "DCNV2_CROSS_BWD", errcode, errbuf, errsz);
}

static bool rt_dcn_add3(RtState *st, RtSlot *a, RtSlot *b, RtSlot *c, RtSlot *out, int64_t n, char *errcode,
                        char *errbuf, size_t errsz) {
    RtDcnProdCtx *cx = rt_cuda_ensure_dcn_prod(st, errcode, errbuf, errsz);
    if (!cx) return false;
    W4cReq req = {.op = 2, .p = {n, cx->sm_count}};
    const RtSlot *all[4] = {a, b, c, out};
    W4cPlan pl;
    if (!rt_dcn_plan(&req, all, 4, &pl, errcode, errbuf, errsz, "DCN_ADD3: invalid dtypes, sizes, or aliasing"))
        return false;
    int32_t has_c = (int32_t)pl.flags, vec = (int32_t)pl.v[0];
    CUdeviceptr p0 = a->dev_ptr, p1 = b->dev_ptr, p2 = c ? c->dev_ptr : 0, p3 = out->dev_ptr;
    void *params[7] = {&p0, &p1, &p2, &p3, &n, &has_c, &vec};
    return rt_dcn_launch(st, cx->add3[pl.fn], (unsigned)pl.gx, 1u, 256u, 1u, params, "DCN_ADD3", errcode, errbuf,
                         errsz);
}

static bool rt_dcn_multitask_bce(RtState *st, RtSlot *logits, RtSlot *labels, RtSlot *mask, RtSlot *params_s,
                                 RtSlot *dlogits, RtSlot *loss, int32_t B, int32_t K, char *errcode, char *errbuf,
                                 size_t errsz) {
    RtDcnProdCtx *cx = rt_cuda_ensure_dcn_prod(st, errcode, errbuf, errsz);
    if (!cx) return false;
    W4cReq req = {.op = 3, .p = {B, K}};
    const RtSlot *all[6] = {dlogits, loss, logits, labels, mask, params_s};
    W4cPlan pl;
    if (!rt_dcn_plan(&req, all, 6, &pl, errcode, errbuf, errsz,
                     "MULTITASK_BCE_FWD_BWD: invalid dims, dtypes, slots, or aliasing"))
        return false;
    RtDcnStreamWs *ws = rt_dcn_ws(st, cx, 0, errcode, errbuf, errsz);
    if (!ws) return false;
    int32_t flags = (int32_t)pl.flags;
    CUdeviceptr p0 = logits->dev_ptr, p1 = labels->dev_ptr, p2 = mask ? mask->dev_ptr : 0, p3 = params_s->dev_ptr,
                p4 = dlogits ? dlogits->dev_ptr : 0, p5 = loss->dev_ptr, p6 = ws->cnt + (CUdeviceptr)RT_DCN_MT_CNT * 4u;
    void *params[10] = {&p0, &p1, &p2, &p3, &p4, &p5, &p6, &B, &K, &flags};
    return rt_dcn_launch(st, cx->mt_bce[pl.fn], (unsigned)pl.gx, 1u, (unsigned)pl.bx, 1u, params,
                         "MULTITASK_BCE_FWD_BWD", errcode, errbuf, errsz);
}

static bool rt_dcn_dense_preproc(RtState *st, RtSlot *x, RtSlot *scale, RtSlot *shift, RtSlot *out, int32_t B,
                                 int32_t F, float lo, float hi, int32_t uflags, char *errcode, char *errbuf,
                                 size_t errsz) {
    RtDcnProdCtx *cx = rt_cuda_ensure_dcn_prod(st, errcode, errbuf, errsz);
    if (!cx) return false;
    W4cReq req = {.op = 4, .p = {B, F, uflags, (lo <= hi) ? 1 : 0, cx->sm_count}};
    const RtSlot *all[4] = {out, x, scale, shift};
    W4cPlan pl;
    if (!rt_dcn_plan(&req, all, 4, &pl, errcode, errbuf, errsz,
                     "DENSE_PREPROC_FWD: invalid dims, dtypes, flags, or aliasing"))
        return false;
    int32_t flags = (int32_t)pl.flags, vec = (int32_t)pl.v[0];
    CUdeviceptr p0 = x->dev_ptr, p1 = scale ? scale->dev_ptr : 0, p2 = shift ? shift->dev_ptr : 0, p3 = out->dev_ptr;
    void *params[10] = {&p0, &p1, &p2, &p3, &B, &F, &lo, &hi, &flags, &vec};
    return rt_dcn_launch(st, cx->preproc[pl.fn >> 1][pl.fn & 1u], (unsigned)pl.gx, 1u, 256u, 1u, params,
                         "DENSE_PREPROC_FWD", errcode, errbuf, errsz);
}

static bool rt_dcn_seq_attn_fwd(RtState *st, RtSlot *q, int32_t q_ld, int32_t q_off, RtSlot *k, RtSlot *v, RtSlot *cu,
                                RtSlot *out, int32_t out_ld, int32_t out_off, RtSlot *lse, int32_t B, int32_t D,
                                float scale, char *errcode, char *errbuf, size_t errsz) {
    RtDcnProdCtx *cx = rt_cuda_ensure_dcn_prod(st, errcode, errbuf, errsz);
    if (!cx) return false;
    if (!isfinite(scale))
        return rt_dcn_fail(errcode, "ERR_INVALID_ARG", errbuf, errsz, "SEQ_ATTN_POOL_FWD needs a finite f32 scale");
    W4cReq req = {.op = 5, .p = {q_ld, q_off, out_ld, out_off, B, D}};
    const RtSlot *all[6] = {q, k, v, cu, out, lse};
    W4cPlan pl;
    if (!rt_dcn_plan(&req, all, 6, &pl, errcode, errbuf, errsz,
                     "SEQ_ATTN_POOL_FWD: invalid windows, dtypes, slots, or aliasing"))
        return false;
    int32_t nrows = (int32_t)pl.v[0], vec = (int32_t)pl.v[1];
    CUdeviceptr p0 = q->dev_ptr, p1 = k->dev_ptr, p2 = v->dev_ptr, p3 = cu->dev_ptr, p4 = out->dev_ptr,
                p5 = lse ? lse->dev_ptr : 0;
    void *params[15] = {&p0, &q_ld, &q_off, &p1, &p2, &p3, &p4, &out_ld, &out_off, &p5, &B, &D, &nrows, &scale, &vec};
    return rt_dcn_launch(st, cx->att_fwd[pl.fn], (unsigned)pl.gx, 1u, 128u, 1u, params, "SEQ_ATTN_POOL_FWD", errcode,
                         errbuf, errsz);
}

static bool rt_dcn_seq_attn_bwd(RtState *st, RtSlot *q, int32_t q_ld, int32_t q_off, RtSlot *k, RtSlot *v, RtSlot *cu,
                                RtSlot *out, int32_t out_ld, int32_t out_off, RtSlot *dout, int32_t dout_ld,
                                int32_t dout_off, RtSlot *lse, RtSlot *dq, int32_t dq_ld, int32_t dq_off, RtSlot *dk,
                                RtSlot *dv, int32_t B, int32_t D, float scale, int32_t accum_dq, char *errcode,
                                char *errbuf, size_t errsz) {
    RtDcnProdCtx *cx = rt_cuda_ensure_dcn_prod(st, errcode, errbuf, errsz);
    if (!cx) return false;
    if (!isfinite(scale))
        return rt_dcn_fail(errcode, "ERR_INVALID_ARG", errbuf, errsz, "SEQ_ATTN_POOL_BWD needs a finite f32 scale");
    W4cReq req = {.op = 6, .p = {q_ld, q_off, out_ld, out_off, dout_ld, dout_off, dq_ld, dq_off, B, D, accum_dq}};
    const RtSlot *all[10] = {q, k, v, cu, out, dout, lse, dq, dk, dv};
    W4cPlan pl;
    if (!rt_dcn_plan(&req, all, 10, &pl, errcode, errbuf, errsz,
                     "SEQ_ATTN_POOL_BWD: invalid windows, dtypes, slots, or aliasing"))
        return false;
    int32_t nrows = (int32_t)pl.v[0], vec = (int32_t)pl.v[1], flags = (int32_t)pl.flags;
    CUdeviceptr p0 = q->dev_ptr, p1 = k->dev_ptr, p2 = v->dev_ptr, p3 = cu->dev_ptr, p4 = out->dev_ptr,
                p5 = dout->dev_ptr, p6 = lse->dev_ptr, p7 = dq->dev_ptr, p8 = dk->dev_ptr, p9 = dv->dev_ptr;
    void *params[24] = {&p0, &q_ld, &q_off, &p1,     &p2, &p3, &p4, &out_ld, &out_off, &p5,    &dout_ld, &dout_off,
                        &p6, &p7,   &dq_ld, &dq_off, &p8, &p9, &B,  &D,      &nrows,   &scale, &flags,   &vec};
    return rt_dcn_launch(st, cx->att_bwd[pl.fn], (unsigned)pl.gx, 1u, 128u, 1u, params, "SEQ_ATTN_POOL_BWD", errcode,
                         errbuf, errsz);
}

static bool rt_dcn_opt_slot(RtState *st, const char *tok, RtSlot **out) {
    uint64_t h = 0;
    if (!rt_parse_u64(tok, &h)) return false;
    if (h == 0) {
        *out = NULL;
        return true;
    }
    *out = rt_lookup_handle(st, h);
    return *out != NULL;
}

static bool rt_dcn_ints(char **toks, int first, int n, int32_t *out) {
    for (int i = 0; i < n; ++i) {
        int v = 0;
        if (!rt_parse_int(toks[first + i], &v)) return false;
        out[i] = (int32_t)v;
    }
    return true;
}

#endif

static int rt_cuda_dcn_prod_try_dispatch(RtState *st, const char *verb, char **toks, int ntoks, char *payload,
                                         size_t payload_sz, char *errcode, char *errbuf, size_t errsz) {
    (void)payload_sz;
    if (strncmp(verb, "DCN", 3) != 0 && strncmp(verb, "MULTITASK_", 10) != 0 &&
        strncmp(verb, "DENSE_PREPROC", 13) != 0 && strncmp(verb, "SEQ_ATTN_POOL", 13) != 0)
        return 0;
    payload[0] = '\0';
#ifndef ALIEN_ML_HAVE_W4C_LEAVES
    (void)st;
    (void)toks;
    (void)ntoks;
    rt_dcn_fail(errcode, "ERR_NO_CUDA", errbuf, errsz,
                "dcn_prod requires -DALIEN_ML_HAVE_W4C_LEAVES + rt_w4c_qwen3_dcn_leaves.o");
    return -1;
#else
    if (strcmp(verb, "DCNV2_CROSS_FWD") == 0) {
        int32_t iv[2];
        if (ntoks != 10 || !rt_dcn_ints(toks, 8, 2, iv)) {
            rt_dcn_fail(errcode, "ERR_PARSE", errbuf, errsz, "DCNV2_CROSS_FWD expects x0 xl h bias out B Dx");
            return -1;
        }
        return rt_dcn_cross_fwd(st, rt_ext_slot(st, toks[3]), rt_ext_slot(st, toks[4]), rt_ext_slot(st, toks[5]),
                                rt_ext_slot(st, toks[6]), rt_ext_slot(st, toks[7]), iv[0], iv[1], errcode, errbuf,
                                errsz)
                   ? 1
                   : -1;
    }
    if (strcmp(verb, "DCNV2_CROSS_BWD") == 0) {
        int32_t iv[3];
        RtSlot *gp = NULL, *gout = NULL;
        if (ntoks != 15 || !rt_dcn_ints(toks, 12, 3, iv) || !rt_dcn_opt_slot(st, toks[4], &gp) ||
            !rt_dcn_opt_slot(st, toks[8], &gout)) {
            rt_dcn_fail(errcode, "ERR_PARSE", errbuf, errsz,
                        "DCNV2_CROSS_BWD expects gres gp x0 h bias gout dh dx0 db B Dx accum");
            return -1;
        }
        return rt_dcn_cross_bwd(st, rt_ext_slot(st, toks[3]), gp, rt_ext_slot(st, toks[5]), rt_ext_slot(st, toks[6]),
                                rt_ext_slot(st, toks[7]), gout, rt_ext_slot(st, toks[9]), rt_ext_slot(st, toks[10]),
                                rt_ext_slot(st, toks[11]), iv[0], iv[1], iv[2], errcode, errbuf, errsz)
                   ? 1
                   : -1;
    }
    if (strcmp(verb, "DCN_ADD3") == 0) {
        int64_t n = 0;
        RtSlot *c = NULL;
        if (ntoks != 8 || !rt_parse_i64(toks[7], &n) || !rt_dcn_opt_slot(st, toks[5], &c)) {
            rt_dcn_fail(errcode, "ERR_PARSE", errbuf, errsz, "DCN_ADD3 expects a b c out n");
            return -1;
        }
        return rt_dcn_add3(st, rt_ext_slot(st, toks[3]), rt_ext_slot(st, toks[4]), c, rt_ext_slot(st, toks[6]), n,
                           errcode, errbuf, errsz)
                   ? 1
                   : -1;
    }
    if (strcmp(verb, "MULTITASK_BCE_FWD_BWD") == 0) {
        int32_t iv[2];
        RtSlot *mask = NULL, *dl = NULL;
        if (ntoks != 11 || !rt_dcn_ints(toks, 9, 2, iv) || !rt_dcn_opt_slot(st, toks[5], &mask) ||
            !rt_dcn_opt_slot(st, toks[7], &dl)) {
            rt_dcn_fail(errcode, "ERR_PARSE", errbuf, errsz,
                        "MULTITASK_BCE_FWD_BWD expects logits labels mask params dlogits loss B K");
            return -1;
        }
        return rt_dcn_multitask_bce(st, rt_ext_slot(st, toks[3]), rt_ext_slot(st, toks[4]), mask,
                                    rt_ext_slot(st, toks[6]), dl, rt_ext_slot(st, toks[8]), iv[0], iv[1], errcode,
                                    errbuf, errsz)
                   ? 1
                   : -1;
    }
    if (strcmp(verb, "DENSE_PREPROC_FWD") == 0) {
        int32_t iv[2], fl[1];
        float lo = 0.0f, hi = 0.0f;
        RtSlot *sc = NULL, *sf = NULL;
        if (ntoks != 12 || !rt_dcn_ints(toks, 7, 2, iv) || !rt_ext_parse_f32(toks[9], &lo) ||
            !rt_ext_parse_f32(toks[10], &hi) || !rt_dcn_ints(toks, 11, 1, fl) || !rt_dcn_opt_slot(st, toks[4], &sc) ||
            !rt_dcn_opt_slot(st, toks[5], &sf)) {
            rt_dcn_fail(errcode, "ERR_PARSE", errbuf, errsz,
                        "DENSE_PREPROC_FWD expects x scale shift out B F lo hi flags");
            return -1;
        }
        return rt_dcn_dense_preproc(st, rt_ext_slot(st, toks[3]), sc, sf, rt_ext_slot(st, toks[6]), iv[0], iv[1], lo,
                                    hi, fl[0], errcode, errbuf, errsz)
                   ? 1
                   : -1;
    }
    if (strcmp(verb, "SEQ_ATTN_POOL_FWD") == 0) {
        int32_t a[2], o[2], bd[2];
        float scale = 0.0f;
        RtSlot *lse = NULL;
        if (ntoks != 16 || !rt_dcn_ints(toks, 4, 2, a) || !rt_dcn_ints(toks, 10, 2, o) ||
            !rt_dcn_ints(toks, 13, 2, bd) || !rt_ext_parse_f32(toks[15], &scale) ||
            !rt_dcn_opt_slot(st, toks[12], &lse)) {
            rt_dcn_fail(errcode, "ERR_PARSE", errbuf, errsz,
                        "SEQ_ATTN_POOL_FWD expects q q_ld q_off k v cu out out_ld out_off lse B D scale");
            return -1;
        }
        return rt_dcn_seq_attn_fwd(st, rt_ext_slot(st, toks[3]), a[0], a[1], rt_ext_slot(st, toks[6]),
                                   rt_ext_slot(st, toks[7]), rt_ext_slot(st, toks[8]), rt_ext_slot(st, toks[9]), o[0],
                                   o[1], lse, bd[0], bd[1], scale, errcode, errbuf, errsz)
                   ? 1
                   : -1;
    }
    if (strcmp(verb, "SEQ_ATTN_POOL_BWD") == 0) {
        int32_t a[2], o[2], g[2], dq[2], tail[2], acc[1];
        float scale = 0.0f;
        if (ntoks != 25 || !rt_dcn_ints(toks, 4, 2, a) || !rt_dcn_ints(toks, 10, 2, o) ||
            !rt_dcn_ints(toks, 13, 2, g) || !rt_dcn_ints(toks, 17, 2, dq) || !rt_dcn_ints(toks, 21, 2, tail) ||
            !rt_ext_parse_f32(toks[23], &scale) || !rt_dcn_ints(toks, 24, 1, acc)) {
            rt_dcn_fail(errcode, "ERR_PARSE", errbuf, errsz, "SEQ_ATTN_POOL_BWD expects 22 args");
            return -1;
        }
        return rt_dcn_seq_attn_bwd(st, rt_ext_slot(st, toks[3]), a[0], a[1], rt_ext_slot(st, toks[6]),
                                   rt_ext_slot(st, toks[7]), rt_ext_slot(st, toks[8]), rt_ext_slot(st, toks[9]), o[0],
                                   o[1], rt_ext_slot(st, toks[12]), g[0], g[1], rt_ext_slot(st, toks[15]),
                                   rt_ext_slot(st, toks[16]), dq[0], dq[1], rt_ext_slot(st, toks[19]),
                                   rt_ext_slot(st, toks[20]), tail[0], tail[1], scale, acc[0], errcode, errbuf, errsz)
                   ? 1
                   : -1;
    }
    return 0;
#endif
}

#endif /* ALIEN_ML_RT_CUDA_DCN_PROD_H */
