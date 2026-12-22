#ifndef ALIEN_ML_RT_CUDA_DCN_PROD_H
#define ALIEN_ML_RT_CUDA_DCN_PROD_H

/* -------------------------------------------------------------------------
 * Fused production ranking primitives (DCNv2 / DIN / multi-task heads)
 * Targets sm_80 (A100) and sm_90 (H100): 0-byte stack frames, 0 spills.
 *
 * Every kernel is stream-ordered and CUDA-Graph capturable. Float tensors are
 * f32 or bf16 (f32 math, one rounding per stored value); index tensors are i32.
 * Wire verbs (all handles are runtime slot handles, 0 = absent optional slot):
 *
 *   DCNV2_CROSS_FWD x0 xl h bias out B Dx
 *       out = x0 * (h + bias) + xl              h = xl @ W (full rank) or (xl @ V) @ U (low rank)
 *   DCNV2_CROSS_BWD gres gp x0 h bias gout dh dx0 db B Dx accum
 *       G = gres + gp; gout = G; dh = G * x0; dx0 (+)= G * (h + bias); db = colsum(G * x0)
 *       dx0 and db are f32. db is reduced deterministically in the same launch (last-CTA pass).
 *   DCN_ADD3 a b c out n                       out = a + b + c (a may be f32, c optional)
 *   MULTITASK_BCE_FWD_BWD logits labels mask params dlogits loss B K
 *       K-task masked, weighted sigmoid BCE / focal loss with pos_weight and alpha.
 *       params f32 [K,4] = (weight, pos_weight, gamma, alpha<0 disables alpha).
 *       loss f32 [K+1]: per-task masked means, then sum_k weight_k * loss_k.
 *       dlogits = weight_k * mask * dloss/dlogit / max(sum_b mask, 1).
 *   DENSE_PREPROC_FWD x scale shift out B F lo hi flags
 *       y = sign(x) * log1p(|x|) (flags bit 0), clamp(y, lo, hi) (bit 1), y * scale + shift.
 *   SEQ_ATTN_POOL_FWD q q_ld q_off k v cu out out_ld out_off lse B D scale
 *       DIN target attention over jagged histories: out_b = softmax(q_b . k_t * scale) @ v_t,
 *       t in [cu[b], cu[b+1]). Empty histories pool to 0. lse (f32 [B], optional) feeds BWD.
 *   SEQ_ATTN_POOL_BWD q q_ld q_off k v cu out out_ld out_off dout dout_ld dout_off lse
 *                     dq dq_ld dq_off dk dv B D scale accum_dq
 *       dk == dv (same handle) writes dk + dv once, for shared key/value embeddings.
 *       Jagged contract: cu is non-decreasing. Windows are clamped to the k/v rows (memory safe for
 *       any cu), but dk/dv rows outside [cu[0], cu[B]) are not written, and overlapping windows from a
 *       non-monotonic cu race (the last writer wins) instead of summing.
 *   Multi-task focal terms modulate each label side, y (1-p)^g log p and (1-y) p^g log(1-p): identical to
 *   torchvision sigmoid_focal_loss for hard 0/1 labels. gamma must be finite and >= 0.
 *   Last-CTA counters / row-chunk partials are per CUstream (see RtDcnStreamWs).
 *
 * Pure-Alien PTX overlay (rt_cuda_dcn_prod_ptx.h) is emitted at build time by
 * ext/ml/kernels/emit_ml_ptx.aln from ext/ml/kernels/emit_dcn_prod.aln
 * (PTX 7.0, sm_80+; 0 .local, 0 spills, 0 bytes stack frame across sm_80..sm_103a).
 * ------------------------------------------------------------------------- */

#include <stdarg.h>
#include "rt_common.h"

/* Pure-Alien PTX emitted into build-time overlay rt_cuda_dcn_prod_ptx.h
 * by ext/ml/kernels/emit_ml_ptx.aln (source: ext/ml/kernels/emit_dcn_prod.aln). */
#ifdef ALIEN_ML_HAVE_GENERATED_PTX
#include "rt_cuda_dcn_prod_ptx.h"
#endif

#define RT_DCN_CNT_SLOTS 4096u          /* u32 last-CTA counters; the last one belongs to MULTITASK */
#define RT_DCN_MT_CNT (RT_DCN_CNT_SLOTS - 1u)
#define RT_DCN_MAX_ROW_CHUNKS 64
#define RT_DCN_MAX_DIM (1 << 24)
#define RT_DCN_MAX_B (INT32_MAX - 1024)  /* keeps every int32 row/loop index in range on device */
/* > 15 user + default + comm streams (C4 X-5: 16 refused DCN/multi-task work on the 17th live stream) */
#define RT_DCN_MAX_STREAM_WS 32

/* Last-CTA counters and row-chunk partials are private to one CUstream: kernels on different
 * streams never share them. Kernels captured into a CUDA Graph keep the workspace of the capture
 * stream, so replaying such a graph concurrently with eager DCN/multi-task work on that same
 * capture stream (or replaying it on two streams at once) is unsupported. */
typedef struct {
    CUstream stream;
    CUdeviceptr cnt;           /* RT_DCN_CNT_SLOTS u32, zero between launches */
    CUdeviceptr part;          /* f32 row-chunk partial sums for DCNV2_CROSS_BWD */
    size_t part_floats;
    RtGraphUses uses;          /* captures that baked cnt/part in (C4 X-1) */
} RtDcnStreamWs;

/* A retired buffer and the captures that may still replay into it. */
typedef struct {
    CUdeviceptr ptr;
    RtGraphUses uses;
} RtDcnGrave;

typedef struct {
    CUmodule mod;
    CUfunction cross_fwd[2];   /* [dtype] */
    CUfunction cross_bwd[2][2]; /* [dtype][vector] */
    CUfunction add3[3];        /* f32, bf16, bf16 with f32 accumulator */
    CUfunction mt_bce[2];
    CUfunction preproc[2][2];  /* [in dtype][out dtype] */
    CUfunction att_fwd[2], att_bwd[2];
    int sm_count;
    RtDcnStreamWs ws[RT_DCN_MAX_STREAM_WS];
    int n_ws;
    RtDcnGrave *grave;         /* retired buffers still referenced by captured graphs */
    int n_grave, cap_grave;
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
        for (int i = 0; i < cx->n_grave; ++i) {
            if (cx->grave[i].ptr) (void)st->cu.cuMemFree_v2(cx->grave[i].ptr);
        }
    }
    if (cx->mod) {
        if (cu_ok && st->cu.cuModuleUnload) (void)st->cu.cuModuleUnload(cx->mod);
        else if (cap_blocked) (void)rt_cublas_defer_stuck_handle((void *)cx->mod);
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
                    "DCN/DIN module must be warmed up by one eager call before CUDA Graph capture");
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
    static const char *const names[] = {
        "alien_dcn_cross_fwd_f32", "alien_dcn_cross_fwd_bf16",
        "alien_dcn_cross_bwd_f32_s", "alien_dcn_cross_bwd_f32_v",
        "alien_dcn_cross_bwd_bf16_s", "alien_dcn_cross_bwd_bf16_v",
        "alien_dcn_add3_f32", "alien_dcn_add3_bf16", "alien_dcn_add3_bf16_af32",
        "alien_mt_bce_f32", "alien_mt_bce_bf16",
        "alien_dense_preproc_f32_f32", "alien_dense_preproc_f32_bf16",
        "alien_dense_preproc_bf16_f32", "alien_dense_preproc_bf16_bf16",
        "alien_seq_attn_fwd_f32", "alien_seq_attn_fwd_bf16",
        "alien_seq_attn_bwd_f32", "alien_seq_attn_bwd_bf16"
    };
    CUfunction *slots[] = {
        &cx->cross_fwd[0], &cx->cross_fwd[1],
        &cx->cross_bwd[0][0], &cx->cross_bwd[0][1], &cx->cross_bwd[1][0], &cx->cross_bwd[1][1],
        &cx->add3[0], &cx->add3[1], &cx->add3[2],
        &cx->mt_bce[0], &cx->mt_bce[1],
        &cx->preproc[0][0], &cx->preproc[0][1], &cx->preproc[1][0], &cx->preproc[1][1],
        &cx->att_fwd[0], &cx->att_fwd[1], &cx->att_bwd[0], &cx->att_bwd[1]
    };
    for (size_t i = 0; i < sizeof(names) / sizeof(names[0]); ++i) {
        if (st->cu.cuModuleGetFunction(slots[i], cx->mod, names[i]) != CUDA_SUCCESS) {
            st->cu.cuModuleUnload(cx->mod);
            free(cx);
            rt_dcn_fail(errcode, "ERR_CUDA", errbuf, errsz, "cuModuleGetFunction(%s) failed", names[i]);
            return NULL;
        }
    }
    int sms = 0;
    /* 16 == CU_DEVICE_ATTRIBUTE_MULTIPROCESSOR_COUNT */
    if (!st->cu.cuDeviceGetAttribute || st->cu.cuDeviceGetAttribute(&sms, 16, st->cu.dev) != CUDA_SUCCESS || sms <= 0)
        sms = 108;
    cx->sm_count = sms;
    st->cu.dcn_prod = cx;
    st->cu.dcn_prod_teardown = rt_cuda_dcn_prod_teardown;
    return cx;
#endif
}

/* True when s is still one of this session's streams (default, comm or a live user stream). */
static bool rt_dcn_stream_live(const RtState *st, CUstream s) {
    if (s == st->cu.stream) return true;
    const RtCudaStreamsState *ss = (const RtCudaStreamsState *)st->streams_state;
    if (!ss) return false;
    if (s == ss->default_stream || rt_streams_is_comm(ss, s)) return true;
    for (int i = 1; i < RT_MAX_STREAMS; ++i)
        if (ss->stream_used[i] && ss->streams[i] == s) return true;
    return false;
}

/* Makes room for n more graveyard entries (buffers a live captured graph may still reference). */
static bool rt_dcn_grave_reserve(RtDcnProdCtx *cx, int n) {
    if (!cx || n < 0 || cx->n_grave < 0 || cx->cap_grave < 0) return false;
    if (n == 0) return true;
    if (n > INT_MAX - cx->n_grave) return false;
    int need = cx->n_grave + n;
    if (need <= cx->cap_grave) return true;
    int nc = cx->cap_grave > 0 ? cx->cap_grave : 4;
    while (nc < need) nc = (nc > INT_MAX / 2) ? need : nc * 2;
    size_t gbytes = 0;
    if (__builtin_mul_overflow((size_t)nc, sizeof(RtDcnGrave), &gbytes)) return false;
    RtDcnGrave *ng = (RtDcnGrave *)realloc(cx->grave, gbytes);
    if (!ng) return false;
    cx->grave = ng;
    cx->cap_grave = nc;
    return true;
}

/* Returns the current stream's workspace with at least part_floats partial-sum floats, creating or
 * growing it outside capture. Counters are zeroed on the owning stream, so the first kernel that uses
 * them is ordered after the memset. A grown partial buffer is retired to the graveyard, never freed early. */
static RtDcnStreamWs *rt_dcn_ws(RtState *st, RtDcnProdCtx *cx, size_t part_floats,
                                char *errcode, char *errbuf, size_t errsz) {
    /* Drain each graveyard entry once no live captured graph can reference it (cuMemFree waits for queued eager
     * work), so partial-buffer growth and dead-stream recycling cannot accumulate device memory for the whole
     * session. C4 X-1: the graveyard used to be drained only when no graph at all was live, so one unrelated
     * long-lived graph made it grow on every stream cycle. */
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
        if (cx->ws[i].stream == st->cu.stream) { w = &cx->ws[i]; break; }
    if (w && (part_floats == 0 || (w->part && w->part_floats >= part_floats))) {
        rt_cgraph_note_use(st, &w->uses);
        return w;
    }
    if (st->cu.is_capturing) {
        rt_dcn_fail(errcode, "ERR_CAPTURE", errbuf, errsz,
                    "DCN/multi-task workspace for this stream and shape must be created by one eager call before capture");
        return NULL;
    }
    if (!w) {
        /* Recycle the entry of a stream the session destroyed (STREAM_FREE synchronized it, so its counters are
         * zero and its buffers idle) before claiming a new one; the table used to fill up with dead streams for
         * good. No live captured graph can reference its buffers: rebind them as they are (C4 X-1/X-5: this used
         * to wait for a full table and for no graph at all to be live). */
        RtDcnStreamWs *dead = NULL;
        for (int i = 0; i < cx->n_ws && !w; ++i) {
            if (rt_dcn_stream_live(st, cx->ws[i].stream)) continue;
            if (!rt_cgraph_uses_live(st, cx->ws[i].uses)) w = &cx->ws[i];
            else if (!dead) dead = &cx->ws[i];
        }
        if (w) {
            w->stream = st->cu.stream;
            w->uses = (RtGraphUses){0, 0};
        } else if (cx->n_ws < RT_DCN_MAX_STREAM_WS) {
            dead = NULL; /* a fresh entry rather than retiring buffers a live graph still replays */
        } else if (!dead) {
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
                /* A live graph may still replay with the dead stream's buffers: retire them. */
                if (dead->cnt) cx->grave[cx->n_grave++] = (RtDcnGrave){dead->cnt, dead->uses};
                if (dead->part) cx->grave[cx->n_grave++] = (RtDcnGrave){dead->part, dead->uses};
                w = dead;
            } else {
                w = &cx->ws[cx->n_ws++];
            }
            w->stream = st->cu.stream;
            w->cnt = c;
            w->part = 0;
            w->part_floats = 0;
            w->uses = (RtGraphUses){0, 0};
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

static int rt_dcn_dt(const RtSlot *s) {
    if (!s) return -1;
    if (s->dtype == DT_F32) return 0;
    if (s->dtype == DT_BF16) return 1;
    return -1;
}

static bool rt_dcn_slot(const RtSlot *s, int64_t min_numel) {
    return s && s->is_cuda && s->dev_ptr && s->numel >= min_numel;
}

static bool rt_dcn_aligned16(const RtSlot *s) { return !s || (s->dev_ptr & 15u) == 0; }

/* Outputs v[0..nout) must not share an allocation with each other or with inputs v[nout..n);
 * inputs may alias each other (they are only read). Absent (NULL) entries are skipped. */
static bool rt_dcn_outputs_distinct(const RtSlot *const *v, int nout, int n) {
    for (int i = 0; i < nout; ++i) {
        if (!v[i]) continue;
        for (int j = 0; j < n; ++j)
            if (j != i && v[j] && v[i]->dev_ptr == v[j]->dev_ptr) return false;
    }
    return true;
}

static bool rt_dcn_launch(RtState *st, CUfunction fn, unsigned gx, unsigned gy, unsigned bx, unsigned by,
                          void **params, const char *what, char *errcode, char *errbuf, size_t errsz) {
    CUresult r = st->cu.cuLaunchKernel(fn, gx, gy, 1u, bx, by, 1u, 0, st->cu.stream, params, NULL);
    if (r != CUDA_SUCCESS) return rt_dcn_fail(errcode, "ERR_CUDA", errbuf, errsz, "%s launch failed: %d", what, (int)r);
    st->cuda_launches++;
    return true;
}

static unsigned rt_dcn_grid(const RtDcnProdCtx *cx, int64_t work, unsigned per_block) {
    int64_t g = (work + per_block - 1) / per_block;
    int64_t cap = (int64_t)cx->sm_count * 16;
    if (g > cap) g = cap;
    if (g < 1) g = 1;
    return (unsigned)g;
}

static bool rt_dcn_cross_fwd(RtState *st, RtSlot *x0, RtSlot *xl, RtSlot *h, RtSlot *bias, RtSlot *out,
                             int32_t B, int32_t Dx, char *errcode, char *errbuf, size_t errsz) {
    RtDcnProdCtx *cx = rt_cuda_ensure_dcn_prod(st, errcode, errbuf, errsz);
    if (!cx) return false;
    const int dt = rt_dcn_dt(x0);
    const int64_t n = (int64_t)B * (int64_t)Dx;
    const RtSlot *all[5] = { out, x0, xl, h, bias };
    if (dt < 0 || B <= 0 || B > RT_DCN_MAX_B || Dx <= 0 || Dx > RT_DCN_MAX_DIM ||
        !rt_dcn_slot(x0, n) || !rt_dcn_slot(xl, n) || !rt_dcn_slot(h, n) || !rt_dcn_slot(bias, Dx) ||
        !rt_dcn_slot(out, n) || xl->dtype != x0->dtype || h->dtype != x0->dtype ||
        bias->dtype != x0->dtype || out->dtype != x0->dtype || !rt_dcn_outputs_distinct(all, 1, 5))
        return rt_dcn_fail(errcode, "ERR_INVALID_ARG", errbuf, errsz,
                           "DCNV2_CROSS_FWD needs f32/bf16 CUDA slots x0,xl,h,out [B,Dx], bias [Dx]; out distinct from inputs");
    const int vecw = dt == 0 ? 4 : 8;
    int32_t vec = (Dx % vecw == 0) && rt_dcn_aligned16(x0) && rt_dcn_aligned16(xl) && rt_dcn_aligned16(h) &&
                  rt_dcn_aligned16(bias) && rt_dcn_aligned16(out);
    CUdeviceptr p0 = x0->dev_ptr, p1 = xl->dev_ptr, p2 = h->dev_ptr, p3 = bias->dev_ptr, p4 = out->dev_ptr;
    void *params[8] = { &p0, &p1, &p2, &p3, &p4, &B, &Dx, &vec };
    unsigned gx = rt_dcn_grid(cx, vec ? n / vecw : n, 256u);
    return rt_dcn_launch(st, cx->cross_fwd[dt], gx, 1u, 256u, 1u, params, "DCNV2_CROSS_FWD", errcode, errbuf, errsz);
}

static bool rt_dcn_cross_bwd(RtState *st, RtSlot *gres, RtSlot *gp, RtSlot *x0, RtSlot *h, RtSlot *bias,
                             RtSlot *gout, RtSlot *dh, RtSlot *dx0, RtSlot *db, int32_t B, int32_t Dx,
                             int32_t accum, char *errcode, char *errbuf, size_t errsz) {
    RtDcnProdCtx *cx = rt_cuda_ensure_dcn_prod(st, errcode, errbuf, errsz);
    if (!cx) return false;
    const int dt = rt_dcn_dt(x0);
    const int64_t n = (int64_t)B * (int64_t)Dx;
    const RtSlot *all[9] = { gout, dh, dx0, db, gres, gp, x0, h, bias };
    if (dt < 0 || B <= 0 || B > RT_DCN_MAX_B || Dx <= 0 || Dx > RT_DCN_MAX_DIM || (accum & ~1) ||
        !rt_dcn_slot(gres, n) || !rt_dcn_slot(x0, n) || !rt_dcn_slot(h, n) || !rt_dcn_slot(bias, Dx) ||
        !rt_dcn_slot(dh, n) || !rt_dcn_slot(dx0, n) || !rt_dcn_slot(db, Dx) ||
        (gp && !rt_dcn_slot(gp, n)) || (gout && !rt_dcn_slot(gout, n)) ||
        gres->dtype != x0->dtype || h->dtype != x0->dtype || bias->dtype != x0->dtype || dh->dtype != x0->dtype ||
        (gp && gp->dtype != x0->dtype) || (gout && gout->dtype != x0->dtype) ||
        dx0->dtype != DT_F32 || db->dtype != DT_F32 || !rt_dcn_outputs_distinct(all, 4, 9))
        return rt_dcn_fail(errcode, "ERR_INVALID_ARG", errbuf, errsz,
                           "DCNV2_CROSS_BWD needs gres,gp?,x0,h,gout?,dh [B,Dx] and bias [Dx] of one f32/bf16 dtype, "
                           "f32 dx0 [B,Dx] and f32 db [Dx]; outputs gout,dh,dx0,db distinct from all other slots");
    const int vecw = dt == 0 ? 4 : 8;
    const bool vec = (Dx % vecw == 0) && rt_dcn_aligned16(gres) && rt_dcn_aligned16(gp) && rt_dcn_aligned16(x0) &&
                     rt_dcn_aligned16(h) && rt_dcn_aligned16(bias) && rt_dcn_aligned16(gout) &&
                     rt_dcn_aligned16(dh) && rt_dcn_aligned16(dx0);
    const int cols_per_cta = 32 * (vec ? vecw : 1);
    const int64_t gx = ((int64_t)Dx + cols_per_cta - 1) / cols_per_cta;
    if (gx >= (int64_t)RT_DCN_MT_CNT)
        return rt_dcn_fail(errcode, "ERR_INVALID_ARG", errbuf, errsz, "DCNV2_CROSS_BWD Dx too large for one launch");
    int64_t gy = ((int64_t)cx->sm_count * 4 + gx - 1) / gx;
    int64_t max_gy = ((int64_t)B + 7) / 8;
    if (gy > max_gy) gy = max_gy;
    if (gy > RT_DCN_MAX_ROW_CHUNKS) gy = RT_DCN_MAX_ROW_CHUNKS;
    if (gy < 1) gy = 1;
    int64_t rpc = ((int64_t)B + gy - 1) / gy;
    rpc = (rpc + 7) & ~(int64_t)7;
    gy = ((int64_t)B + rpc - 1) / rpc;
    RtDcnStreamWs *ws = rt_dcn_ws(st, cx, gy > 1 ? (size_t)gy * (size_t)Dx : 0, errcode, errbuf, errsz);
    if (!ws) return false;
    int32_t rows = (int32_t)rpc;
    int32_t flags = (gp ? 1 : 0) | (gout ? 2 : 0) | (accum ? 4 : 0);
    CUdeviceptr p0 = gres->dev_ptr, p1 = gp ? gp->dev_ptr : 0, p2 = x0->dev_ptr, p3 = h->dev_ptr,
                p4 = bias->dev_ptr, p5 = gout ? gout->dev_ptr : 0, p6 = dh->dev_ptr, p7 = dx0->dev_ptr,
                p8 = ws->part, p9 = ws->cnt, p10 = db->dev_ptr;
    void *params[15] = { &p0, &p1, &p2, &p3, &p4, &p5, &p6, &p7, &p8, &p9, &p10, &B, &Dx, &rows, &flags };
    return rt_dcn_launch(st, cx->cross_bwd[dt][vec ? 1 : 0], (unsigned)gx, (unsigned)gy, 32u, 8u, params,
                         "DCNV2_CROSS_BWD", errcode, errbuf, errsz);
}

static bool rt_dcn_add3(RtState *st, RtSlot *a, RtSlot *b, RtSlot *c, RtSlot *out, int64_t n,
                        char *errcode, char *errbuf, size_t errsz) {
    RtDcnProdCtx *cx = rt_cuda_ensure_dcn_prod(st, errcode, errbuf, errsz);
    if (!cx) return false;
    const int dt = rt_dcn_dt(out), dta = rt_dcn_dt(a);
    if (dt < 0 || dta < 0 || n <= 0 || !rt_dcn_slot(a, n) || !rt_dcn_slot(b, n) || !rt_dcn_slot(out, n) ||
        (c && !rt_dcn_slot(c, n)) || b->dtype != out->dtype || (c && c->dtype != out->dtype) ||
        (dt == 0 && dta != 0) ||
        out->dev_ptr == a->dev_ptr || out->dev_ptr == b->dev_ptr || (c && out->dev_ptr == c->dev_ptr))
        return rt_dcn_fail(errcode, "ERR_INVALID_ARG", errbuf, errsz,
                           "DCN_ADD3 needs a (f32 or out dtype), b, c? (out dtype) and a distinct out of >= n elements");
    int fi = dt == 0 ? 0 : (dta == 1 ? 1 : 2);
    int32_t has_c = c ? 1 : 0;
    int32_t vec = (n % 4 == 0) && (a->dev_ptr & 15u) == 0 && (b->dev_ptr & 15u) == 0 &&
                  (out->dev_ptr & 15u) == 0 && (!c || (c->dev_ptr & 15u) == 0);
    CUdeviceptr p0 = a->dev_ptr, p1 = b->dev_ptr, p2 = c ? c->dev_ptr : 0, p3 = out->dev_ptr;
    void *params[7] = { &p0, &p1, &p2, &p3, &n, &has_c, &vec };
    unsigned gx = rt_dcn_grid(cx, vec ? n / 4 : n, 256u);
    return rt_dcn_launch(st, cx->add3[fi], gx, 1u, 256u, 1u, params, "DCN_ADD3", errcode, errbuf, errsz);
}

static bool rt_dcn_multitask_bce(RtState *st, RtSlot *logits, RtSlot *labels, RtSlot *mask, RtSlot *params_s,
                                 RtSlot *dlogits, RtSlot *loss, int32_t B, int32_t K,
                                 char *errcode, char *errbuf, size_t errsz) {
    RtDcnProdCtx *cx = rt_cuda_ensure_dcn_prod(st, errcode, errbuf, errsz);
    if (!cx) return false;
    const int dt = rt_dcn_dt(logits);
    const int64_t n = (int64_t)B * (int64_t)K;
    const RtSlot *ins[4] = { logits, labels, mask, params_s };
    const RtSlot *outs[2] = { dlogits, loss };
    bool alias = false;
    for (int i = 0; i < 4; ++i)
        for (int j = 0; j < 2; ++j)
            if (ins[i] && outs[j] && ins[i]->dev_ptr == outs[j]->dev_ptr) alias = true;
    if (dlogits && loss && dlogits->dev_ptr == loss->dev_ptr) alias = true;
    if (dt < 0 || B <= 0 || B > RT_DCN_MAX_B || K <= 0 || K > 1024 || !rt_dcn_slot(logits, n) || !rt_dcn_slot(labels, n) ||
        labels->dtype != DT_F32 || (mask && (!rt_dcn_slot(mask, n) || mask->dtype != DT_F32)) ||
        !rt_dcn_slot(params_s, 4 * (int64_t)K) || params_s->dtype != DT_F32 ||
        (dlogits && (!rt_dcn_slot(dlogits, n) || dlogits->dtype != logits->dtype)) ||
        !rt_dcn_slot(loss, (int64_t)K + 1) || loss->dtype != DT_F32 || alias)
        return rt_dcn_fail(errcode, "ERR_INVALID_ARG", errbuf, errsz,
                           "MULTITASK_BCE_FWD_BWD needs logits [B,K] f32/bf16, f32 labels/mask? [B,K], f32 params "
                           "[K,4], dlogits? like logits, f32 loss [K+1]; outputs distinct from inputs, K <= 1024");
    RtDcnStreamWs *ws = rt_dcn_ws(st, cx, 0, errcode, errbuf, errsz);
    if (!ws) return false;
    int32_t flags = (mask ? 1 : 0) | (dlogits ? 2 : 0);
    CUdeviceptr p0 = logits->dev_ptr, p1 = labels->dev_ptr, p2 = mask ? mask->dev_ptr : 0, p3 = params_s->dev_ptr,
                p4 = dlogits ? dlogits->dev_ptr : 0, p5 = loss->dev_ptr, p6 = ws->cnt + (CUdeviceptr)RT_DCN_MT_CNT * 4u;
    void *params[10] = { &p0, &p1, &p2, &p3, &p4, &p5, &p6, &B, &K, &flags };
    unsigned bx = B >= 1024 ? 512u : 256u;
    return rt_dcn_launch(st, cx->mt_bce[dt], (unsigned)K, 1u, bx, 1u, params, "MULTITASK_BCE_FWD_BWD",
                         errcode, errbuf, errsz);
}

static bool rt_dcn_dense_preproc(RtState *st, RtSlot *x, RtSlot *scale, RtSlot *shift, RtSlot *out,
                                 int32_t B, int32_t F, float lo, float hi, int32_t uflags,
                                 char *errcode, char *errbuf, size_t errsz) {
    RtDcnProdCtx *cx = rt_cuda_ensure_dcn_prod(st, errcode, errbuf, errsz);
    if (!cx) return false;
    const int di = rt_dcn_dt(x), dout = rt_dcn_dt(out);
    const int64_t n = (int64_t)B * (int64_t)F;
    /* F <= RT_DCN_MAX_DIM keeps the kernels' int32 column cursor (c += stride % F) from overflowing. */
    if (di < 0 || dout < 0 || B <= 0 || B > RT_DCN_MAX_B || F <= 0 || F > RT_DCN_MAX_DIM || (uflags & ~3) ||
        ((uflags & 2) && !(lo <= hi)) ||
        !rt_dcn_slot(x, n) || !rt_dcn_slot(out, n) ||
        (scale && (!rt_dcn_slot(scale, F) || scale->dtype != DT_F32)) ||
        (shift && (!rt_dcn_slot(shift, F) || shift->dtype != DT_F32)) ||
        out->dev_ptr == x->dev_ptr || (scale && out->dev_ptr == scale->dev_ptr) ||
        (shift && out->dev_ptr == shift->dev_ptr))
        return rt_dcn_fail(errcode, "ERR_INVALID_ARG", errbuf, errsz,
                           "DENSE_PREPROC_FWD needs x,out [B,F] f32/bf16 (distinct, F <= 2^24), f32 scale?/shift? [F], "
                           "flags in 0..3 and lo <= hi when clamping");
    int32_t flags = uflags | (scale ? 4 : 0) | (shift ? 8 : 0);
    int32_t vec = (F % 4 == 0) && rt_dcn_aligned16(x) && rt_dcn_aligned16(out) && rt_dcn_aligned16(scale) &&
                  rt_dcn_aligned16(shift);
    CUdeviceptr p0 = x->dev_ptr, p1 = scale ? scale->dev_ptr : 0, p2 = shift ? shift->dev_ptr : 0, p3 = out->dev_ptr;
    void *params[10] = { &p0, &p1, &p2, &p3, &B, &F, &lo, &hi, &flags, &vec };
    unsigned gx = rt_dcn_grid(cx, vec ? n / 4 : n, 256u);
    return rt_dcn_launch(st, cx->preproc[di][dout], gx, 1u, 256u, 1u, params, "DENSE_PREPROC_FWD",
                         errcode, errbuf, errsz);
}

/* A [B, ld] window [off, off + D) fits when off >= 0, off + D <= ld and the slot holds B rows. */
static bool rt_dcn_window(const RtSlot *s, int32_t B, int32_t ld, int32_t off, int32_t D) {
    return s && ld > 0 && off >= 0 && (int64_t)off + D <= ld && rt_dcn_slot(s, (int64_t)B * ld);
}

/* Two windows of one slot may share it only with equal row strides and disjoint column ranges. */
static bool rt_dcn_windows_disjoint(const RtSlot *a, int32_t lda, int32_t offa,
                                    const RtSlot *b, int32_t ldb, int32_t offb, int32_t D) {
    if (!a || !b || a->dev_ptr != b->dev_ptr) return true;
    return lda == ldb && ((int64_t)offa + D <= offb || (int64_t)offb + D <= offa);
}

static bool rt_dcn_seq_attn_fwd(RtState *st, RtSlot *q, int32_t q_ld, int32_t q_off, RtSlot *k, RtSlot *v,
                                RtSlot *cu, RtSlot *out, int32_t out_ld, int32_t out_off, RtSlot *lse,
                                int32_t B, int32_t D, float scale, char *errcode, char *errbuf, size_t errsz) {
    RtDcnProdCtx *cx = rt_cuda_ensure_dcn_prod(st, errcode, errbuf, errsz);
    if (!cx) return false;
    const int dt = rt_dcn_dt(q);
    /* scale is parsed as f32: NaN, Inf and finite doubles that overflow f32 (1e39) are refused (they used to return
     * OK with NaN outputs). */
    if (dt < 0 || !isfinite(scale) || B <= 0 || B > RT_DCN_MAX_B || D <= 0 || D > 256 ||
        !rt_dcn_window(q, B, q_ld, q_off, D) ||
        !rt_dcn_window(out, B, out_ld, out_off, D) || !rt_dcn_slot(k, D) || !rt_dcn_slot(v, D) ||
        !rt_dcn_slot(cu, (int64_t)B + 1) || cu->dtype != DT_I32 ||
        k->dtype != q->dtype || v->dtype != q->dtype || out->dtype != q->dtype ||
        (lse && (!rt_dcn_slot(lse, B) || lse->dtype != DT_F32)) ||
        !rt_dcn_windows_disjoint(q, q_ld, q_off, out, out_ld, out_off, D) ||
        out->dev_ptr == k->dev_ptr || out->dev_ptr == v->dev_ptr || out->dev_ptr == cu->dev_ptr ||
        (lse && (lse->dev_ptr == out->dev_ptr || lse->dev_ptr == q->dev_ptr || lse->dev_ptr == k->dev_ptr ||
                 lse->dev_ptr == v->dev_ptr || lse->dev_ptr == cu->dev_ptr)))
        return rt_dcn_fail(errcode, "ERR_INVALID_ARG", errbuf, errsz,
                           "SEQ_ATTN_POOL_FWD needs q/out [B,ld] windows of D <= 256 (disjoint when sharing a slot), "
                           "k,v [N,D] of q's dtype, i32 cu [B+1], f32 lse? [B] and a finite f32 scale");
    int64_t nk = k->numel / D, nv = v->numel / D;
    int64_t nr = nk < nv ? nk : nv;
    /* Chunk loops step by 32 rows in int32: keep row indices clear of INT32_MAX. */
    if (nr > INT32_MAX - 64) nr = INT32_MAX - 64;
    int32_t nrows = (int32_t)nr;
    const int vecw = dt == 0 ? 4 : 8;
    int32_t vec = (D % vecw == 0) && rt_dcn_aligned16(k) && rt_dcn_aligned16(v);
    CUdeviceptr p0 = q->dev_ptr, p1 = k->dev_ptr, p2 = v->dev_ptr, p3 = cu->dev_ptr, p4 = out->dev_ptr,
                p5 = lse ? lse->dev_ptr : 0;
    void *params[15] = { &p0, &q_ld, &q_off, &p1, &p2, &p3, &p4, &out_ld, &out_off, &p5, &B, &D, &nrows,
                         &scale, &vec };
    unsigned gx = (unsigned)(((int64_t)B + 3) / 4);
    return rt_dcn_launch(st, cx->att_fwd[dt], gx, 1u, 128u, 1u, params, "SEQ_ATTN_POOL_FWD", errcode, errbuf, errsz);
}

static bool rt_dcn_seq_attn_bwd(RtState *st, RtSlot *q, int32_t q_ld, int32_t q_off, RtSlot *k, RtSlot *v,
                                RtSlot *cu, RtSlot *out, int32_t out_ld, int32_t out_off,
                                RtSlot *dout, int32_t dout_ld, int32_t dout_off, RtSlot *lse,
                                RtSlot *dq, int32_t dq_ld, int32_t dq_off, RtSlot *dk, RtSlot *dv,
                                int32_t B, int32_t D, float scale, int32_t accum_dq,
                                char *errcode, char *errbuf, size_t errsz) {
    RtDcnProdCtx *cx = rt_cuda_ensure_dcn_prod(st, errcode, errbuf, errsz);
    if (!cx) return false;
    const int dt = rt_dcn_dt(q);
    bool ok = dt >= 0 && isfinite(scale) && B > 0 && B <= RT_DCN_MAX_B && D > 0 && D <= 256 && !(accum_dq & ~1) &&
              rt_dcn_window(q, B, q_ld, q_off, D) && rt_dcn_window(out, B, out_ld, out_off, D) &&
              rt_dcn_window(dout, B, dout_ld, dout_off, D) && rt_dcn_window(dq, B, dq_ld, dq_off, D) &&
              rt_dcn_slot(k, D) && rt_dcn_slot(v, D) && rt_dcn_slot(cu, (int64_t)B + 1) && cu->dtype == DT_I32 &&
              rt_dcn_slot(lse, B) && lse->dtype == DT_F32 && dk && dv &&
              k->dtype == q->dtype && v->dtype == q->dtype && out->dtype == q->dtype && dout->dtype == q->dtype &&
              dq->dtype == q->dtype && dk->dtype == q->dtype && dv->dtype == q->dtype;
    int64_t nr = 0;
    if (ok) {
        int64_t nk = k->numel / D, nv = v->numel / D, ndk = dk->numel / D, ndv = dv->numel / D;
        nr = nk;
        if (nv < nr) nr = nv;
        if (ndk < nr) nr = ndk;
        if (ndv < nr) nr = ndv;
        if (nr > INT32_MAX - 64) nr = INT32_MAX - 64;
        /* dq may share a slot with q/out/dout only through disjoint windows; dk/dv are fresh outputs. */
        ok = rt_dcn_windows_disjoint(dq, dq_ld, dq_off, q, q_ld, q_off, D) &&
             rt_dcn_windows_disjoint(dq, dq_ld, dq_off, out, out_ld, out_off, D) &&
             rt_dcn_windows_disjoint(dq, dq_ld, dq_off, dout, dout_ld, dout_off, D);
        const RtSlot *srcs[7] = { q, k, v, cu, out, dout, lse };
        for (int i = 0; ok && i < 7; ++i) {
            if (srcs[i]->dev_ptr == dk->dev_ptr || srcs[i]->dev_ptr == dv->dev_ptr) ok = false;
        }
        if (ok && (dq->dev_ptr == dk->dev_ptr || dq->dev_ptr == dv->dev_ptr || dq->dev_ptr == k->dev_ptr ||
                   dq->dev_ptr == v->dev_ptr || dq->dev_ptr == cu->dev_ptr || dq->dev_ptr == lse->dev_ptr))
            ok = false;
    }
    if (!ok)
        return rt_dcn_fail(errcode, "ERR_INVALID_ARG", errbuf, errsz,
                           "SEQ_ATTN_POOL_BWD needs q/out/dout/dq [B,ld] windows (D <= 256; dq disjoint from shared "
                           "windows), k,v,dk,dv [N,D] of q's dtype (dk == dv fuses), i32 cu [B+1], f32 lse [B], "
                           "finite f32 scale");
    int32_t nrows = (int32_t)nr;
    int32_t flags = (accum_dq ? 1 : 0) | (dk->dev_ptr == dv->dev_ptr ? 2 : 0);
    const int vecw = dt == 0 ? 4 : 8;
    int32_t vec = (D % vecw == 0) && rt_dcn_aligned16(k) && rt_dcn_aligned16(v);
    CUdeviceptr p0 = q->dev_ptr, p1 = k->dev_ptr, p2 = v->dev_ptr, p3 = cu->dev_ptr, p4 = out->dev_ptr,
                p5 = dout->dev_ptr, p6 = lse->dev_ptr, p7 = dq->dev_ptr, p8 = dk->dev_ptr, p9 = dv->dev_ptr;
    void *params[24] = { &p0, &q_ld, &q_off, &p1, &p2, &p3, &p4, &out_ld, &out_off, &p5, &dout_ld, &dout_off,
                         &p6, &p7, &dq_ld, &dq_off, &p8, &p9, &B, &D, &nrows, &scale, &flags, &vec };
    unsigned gx = (unsigned)(((int64_t)B + 3) / 4);
    return rt_dcn_launch(st, cx->att_bwd[dt], gx, 1u, 128u, 1u, params, "SEQ_ATTN_POOL_BWD", errcode, errbuf, errsz);
}

/* Optional handle: "0" means absent; anything else must resolve to a live slot. */
static bool rt_dcn_opt_slot(RtState *st, const char *tok, RtSlot **out) {
    uint64_t h = 0;
    if (!rt_parse_u64(tok, &h)) return false;
    if (h == 0) { *out = NULL; return true; }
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

/* Returns 1 = handled OK, -1 = handled with error, 0 = not a DCN/DIN verb. */
static int rt_cuda_dcn_prod_try_dispatch(RtState *st, const char *verb, char **toks, int ntoks,
                                         char *payload, size_t payload_sz,
                                         char *errcode, char *errbuf, size_t errsz) {
    (void)payload_sz;
    if (strncmp(verb, "DCN", 3) != 0 && strncmp(verb, "MULTITASK_", 10) != 0 &&
        strncmp(verb, "DENSE_PREPROC", 13) != 0 && strncmp(verb, "SEQ_ATTN_POOL", 13) != 0)
        return 0;
    payload[0] = '\0';
    if (strcmp(verb, "DCNV2_CROSS_FWD") == 0) {
        int32_t iv[2];
        if (ntoks != 10 || !rt_dcn_ints(toks, 8, 2, iv)) {
            rt_dcn_fail(errcode, "ERR_PARSE", errbuf, errsz, "DCNV2_CROSS_FWD expects x0 xl h bias out B Dx");
            return -1;
        }
        return rt_dcn_cross_fwd(st, rt_ext_slot(st, toks[3]), rt_ext_slot(st, toks[4]), rt_ext_slot(st, toks[5]),
                                rt_ext_slot(st, toks[6]), rt_ext_slot(st, toks[7]), iv[0], iv[1],
                                errcode, errbuf, errsz) ? 1 : -1;
    }
    if (strcmp(verb, "DCNV2_CROSS_BWD") == 0) {
        int32_t iv[3];
        RtSlot *gp = NULL, *gout = NULL;
        if (ntoks != 15 || !rt_dcn_ints(toks, 12, 3, iv) || !rt_dcn_opt_slot(st, toks[4], &gp) ||
            !rt_dcn_opt_slot(st, toks[8], &gout)) {
            rt_dcn_fail(errcode, "ERR_PARSE", errbuf, errsz,
                        "DCNV2_CROSS_BWD expects gres gp x0 h bias gout dh dx0 db B Dx accum (gp/gout 0 = absent)");
            return -1;
        }
        return rt_dcn_cross_bwd(st, rt_ext_slot(st, toks[3]), gp, rt_ext_slot(st, toks[5]), rt_ext_slot(st, toks[6]),
                                rt_ext_slot(st, toks[7]), gout, rt_ext_slot(st, toks[9]), rt_ext_slot(st, toks[10]),
                                rt_ext_slot(st, toks[11]), iv[0], iv[1], iv[2], errcode, errbuf, errsz) ? 1 : -1;
    }
    if (strcmp(verb, "DCN_ADD3") == 0) {
        int64_t n = 0;
        RtSlot *c = NULL;
        if (ntoks != 8 || !rt_parse_i64(toks[7], &n) || !rt_dcn_opt_slot(st, toks[5], &c)) {
            rt_dcn_fail(errcode, "ERR_PARSE", errbuf, errsz, "DCN_ADD3 expects a b c out n (c 0 = absent)");
            return -1;
        }
        return rt_dcn_add3(st, rt_ext_slot(st, toks[3]), rt_ext_slot(st, toks[4]), c, rt_ext_slot(st, toks[6]), n,
                           errcode, errbuf, errsz) ? 1 : -1;
    }
    if (strcmp(verb, "MULTITASK_BCE_FWD_BWD") == 0) {
        int32_t iv[2];
        RtSlot *mask = NULL, *dl = NULL;
        if (ntoks != 11 || !rt_dcn_ints(toks, 9, 2, iv) || !rt_dcn_opt_slot(st, toks[5], &mask) ||
            !rt_dcn_opt_slot(st, toks[7], &dl)) {
            rt_dcn_fail(errcode, "ERR_PARSE", errbuf, errsz,
                        "MULTITASK_BCE_FWD_BWD expects logits labels mask params dlogits loss B K (mask/dlogits 0 = absent)");
            return -1;
        }
        return rt_dcn_multitask_bce(st, rt_ext_slot(st, toks[3]), rt_ext_slot(st, toks[4]), mask,
                                    rt_ext_slot(st, toks[6]), dl, rt_ext_slot(st, toks[8]), iv[0], iv[1],
                                    errcode, errbuf, errsz) ? 1 : -1;
    }
    if (strcmp(verb, "DENSE_PREPROC_FWD") == 0) {
        int32_t iv[2], fl[1];
        float lo = 0.0f, hi = 0.0f;
        RtSlot *sc = NULL, *sf = NULL;
        if (ntoks != 12 || !rt_dcn_ints(toks, 7, 2, iv) || !rt_ext_parse_f32(toks[9], &lo) ||
            !rt_ext_parse_f32(toks[10], &hi) || !rt_dcn_ints(toks, 11, 1, fl) ||
            !rt_dcn_opt_slot(st, toks[4], &sc) || !rt_dcn_opt_slot(st, toks[5], &sf)) {
            rt_dcn_fail(errcode, "ERR_PARSE", errbuf, errsz,
                        "DENSE_PREPROC_FWD expects x scale shift out B F lo hi flags (scale/shift 0 = absent)");
            return -1;
        }
        return rt_dcn_dense_preproc(st, rt_ext_slot(st, toks[3]), sc, sf, rt_ext_slot(st, toks[6]), iv[0], iv[1],
                                    lo, hi, fl[0], errcode, errbuf, errsz) ? 1 : -1;
    }
    if (strcmp(verb, "SEQ_ATTN_POOL_FWD") == 0) {
        int32_t a[2], o[2], bd[2];
        float scale = 0.0f;
        RtSlot *lse = NULL;
        if (ntoks != 16 || !rt_dcn_ints(toks, 4, 2, a) || !rt_dcn_ints(toks, 10, 2, o) ||
            !rt_dcn_ints(toks, 13, 2, bd) || !rt_ext_parse_f32(toks[15], &scale) || !rt_dcn_opt_slot(st, toks[12], &lse)) {
            rt_dcn_fail(errcode, "ERR_PARSE", errbuf, errsz,
                        "SEQ_ATTN_POOL_FWD expects q q_ld q_off k v cu out out_ld out_off lse B D scale (lse 0 = absent)");
            return -1;
        }
        return rt_dcn_seq_attn_fwd(st, rt_ext_slot(st, toks[3]), a[0], a[1], rt_ext_slot(st, toks[6]),
                                   rt_ext_slot(st, toks[7]), rt_ext_slot(st, toks[8]), rt_ext_slot(st, toks[9]),
                                   o[0], o[1], lse, bd[0], bd[1], scale, errcode, errbuf, errsz) ? 1 : -1;
    }
    if (strcmp(verb, "SEQ_ATTN_POOL_BWD") == 0) {
        int32_t a[2], o[2], g[2], dq[2], tail[2], acc[1];
        float scale = 0.0f;
        if (ntoks != 25 || !rt_dcn_ints(toks, 4, 2, a) || !rt_dcn_ints(toks, 10, 2, o) ||
            !rt_dcn_ints(toks, 13, 2, g) || !rt_dcn_ints(toks, 17, 2, dq) || !rt_dcn_ints(toks, 21, 2, tail) ||
            !rt_ext_parse_f32(toks[23], &scale) || !rt_dcn_ints(toks, 24, 1, acc)) {
            rt_dcn_fail(errcode, "ERR_PARSE", errbuf, errsz,
                        "SEQ_ATTN_POOL_BWD expects q q_ld q_off k v cu out out_ld out_off dout dout_ld dout_off lse "
                        "dq dq_ld dq_off dk dv B D scale accum_dq");
            return -1;
        }
        return rt_dcn_seq_attn_bwd(st, rt_ext_slot(st, toks[3]), a[0], a[1], rt_ext_slot(st, toks[6]),
                                   rt_ext_slot(st, toks[7]), rt_ext_slot(st, toks[8]), rt_ext_slot(st, toks[9]),
                                   o[0], o[1], rt_ext_slot(st, toks[12]), g[0], g[1], rt_ext_slot(st, toks[15]),
                                   rt_ext_slot(st, toks[16]), dq[0], dq[1], rt_ext_slot(st, toks[19]),
                                   rt_ext_slot(st, toks[20]), tail[0], tail[1], scale, acc[0],
                                   errcode, errbuf, errsz) ? 1 : -1;
    }
    return 0;
}

#endif /* ALIEN_ML_RT_CUDA_DCN_PROD_H */
