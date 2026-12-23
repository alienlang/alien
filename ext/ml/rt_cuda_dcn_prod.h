#ifndef ALIEN_ML_RT_CUDA_DCN_PROD_H
#define ALIEN_ML_RT_CUDA_DCN_PROD_H

/* -------------------------------------------------------------------------
 * Fused production ranking primitives (DCNv2 / DIN / multi-task heads):
 * thin C11 CUDA driver & stream-workspace wrappers. Pure-CPU validation,
 * dtype/alignment/window-disjointness/aliasing checks and row-chunk/grid
 * planning live in ext/ml/kernels/rt_w4c_qwen3_dcn_leaves.aln (w4c_dcn_*).
 * Wave C8D-1 verb classification, parse/launch descriptors, f32 validation,
 * and stream-workspace/graveyard planning live in
 * ext/ml/kernels/rt_c8d1_dcn_hstu_rq_leaves.aln (c8d1_dcn_*).
 * Pure-Alien PTX overlay (rt_cuda_dcn_prod_ptx.h) is emitted at build time
 * from ext/ml/kernels/emit_dcn_prod.aln (0 .local, 0 spills, 0 B stack).
 * ------------------------------------------------------------------------- */

#include "rt_common.h"
#include <stdarg.h>

#ifdef ALIEN_ML_HAVE_GENERATED_PTX
#ifndef ALIEN_ML_HAVE_W4C_LEAVES
#error "rt_cuda_dcn_prod.h requires -DALIEN_ML_HAVE_W4C_LEAVES + rt_w4c_qwen3_dcn_leaves.o on PTX builds"
#endif
#ifndef ALIEN_ML_HAVE_C8D1_LEAVES
#error "rt_cuda_dcn_prod.h requires -DALIEN_ML_HAVE_C8D1_LEAVES + rt_c8d1_dcn_hstu_rq_leaves.o on PTX builds"
#endif
#include "rt_cuda_dcn_prod_ptx.h"
#endif

#ifdef ALIEN_ML_HAVE_W4C_LEAVES
#ifndef ALIEN_ML_HAVE_C8D1_LEAVES
#error "rt_cuda_dcn_prod.h requires -DALIEN_ML_HAVE_C8D1_LEAVES + rt_c8d1_dcn_hstu_rq_leaves.o"
#endif
extern int64_t w4c_dcn_grave_next_cap(int64_t ng, int64_t cg, int64_t add_n, int64_t esz);
extern int64_t w4c_dcn_plan_op(const uint8_t *req, int64_t req_len, const uint8_t *slots, int64_t slots_len,
                               uint8_t *out, int64_t out_len);
extern int64_t c8d1_dcn_check_ensure(int64_t is_cuda, int64_t loaded, int64_t is_mock, int64_t is_cap);
extern int64_t c8d1_dcn_classify_verb(const uint8_t *verb, int64_t vlen, int64_t ntoks, uint8_t *out, int64_t olen);
extern int64_t c8d1_dcn_prep_req(int64_t op, const uint8_t *ints, int64_t ilen, int64_t i64_0,
                                 const uint8_t *f32s, int64_t flen, int64_t sm_count, uint8_t *req, int64_t rlen);
extern int64_t c8d1_dcn_build_launch(int64_t op, const uint8_t *pl, int64_t plen, uint8_t *out, int64_t olen);
extern int64_t c8d1_dcn_ws_plan(uint8_t *ws, int64_t wlen, uint8_t *grave, int64_t glen,
                                const uint8_t *ls, int64_t lslen, const uint8_t *cg, int64_t cgl,
                                uint8_t *io, int64_t iolen, uint8_t *fout, int64_t flen);
#endif

#define RT_DCN_CNT_SLOTS 4096u
#define RT_DCN_MT_CNT (RT_DCN_CNT_SLOTS - 1u)
#define RT_DCN_MAX_ROW_CHUNKS 64
#define RT_DCN_MAX_DIM (1 << 24)
#define RT_DCN_MAX_B (INT32_MAX - 1024)
#define RT_DCN_MAX_STREAM_WS                                                                                           \
    32 /* > 15 user + default + comm streams (C4 X-5: 16 refused DCN/multi-task work on the 17th live stream) */
#define RT_DCN_NFN 19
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
    CUfunction fns[RT_DCN_NFN];
    int sm_count, n_ws, n_grave, cap_grave;
    RtDcnStreamWs ws[RT_DCN_MAX_STREAM_WS];
    RtDcnGrave *grave;
} RtDcnProdCtx;

_Static_assert(sizeof(RtDcnStreamWs) == 48 && offsetof(RtDcnStreamWs, part) == 16 &&
                   offsetof(RtDcnStreamWs, part_floats) == 24 && offsetof(RtDcnStreamWs, uses) == 32,
               "RtDcnStreamWs layout must match c8d1_dcn_ws_plan");
_Static_assert(sizeof(RtDcnGrave) == 24 && offsetof(RtDcnGrave, uses) == 8,
               "RtDcnGrave layout must match c8d1_dcn_ws_plan");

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
    int64_t chk = c8d1_dcn_check_ensure(st->is_cuda ? 1 : 0, st->cu.loaded ? 1 : 0, st->cu.is_mock ? 1 : 0,
                                        st->cu.is_capturing ? 1 : 0);
    if (chk == -1) {
        rt_dcn_fail(errcode, "ERR_NO_CUDA", errbuf, errsz, "CUDA not initialized");
        return NULL;
    }
    if (chk == -2) {
        rt_dcn_fail(errcode, "ERR_UNSUPPORTED", errbuf, errsz, "fused DCN/DIN kernels require a physical CUDA backend");
        return NULL;
    }
    if (chk == -3) {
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
    static const char *const names[RT_DCN_NFN] = {
        "alien_dcn_cross_fwd_f32",     "alien_dcn_cross_fwd_bf16",      "alien_dcn_cross_bwd_f32_s",
        "alien_dcn_cross_bwd_f32_v",   "alien_dcn_cross_bwd_bf16_s",    "alien_dcn_cross_bwd_bf16_v",
        "alien_dcn_add3_f32",          "alien_dcn_add3_bf16",           "alien_dcn_add3_bf16_af32",
        "alien_mt_bce_f32",            "alien_mt_bce_bf16",             "alien_dense_preproc_f32_f32",
        "alien_dense_preproc_f32_bf16", "alien_dense_preproc_bf16_f32", "alien_dense_preproc_bf16_bf16",
        "alien_seq_attn_fwd_f32",      "alien_seq_attn_fwd_bf16",       "alien_seq_attn_bwd_f32",
        "alien_seq_attn_bwd_bf16",
    };
    for (int i = 0; i < RT_DCN_NFN; ++i) {
        if (st->cu.cuModuleGetFunction(&cx->fns[i], cx->mod, names[i]) != CUDA_SUCCESS) {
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
    uint64_t ls[RT_MAX_STREAMS + 3];
    int nls = 0;
    ls[nls++] = (uint64_t)(uintptr_t)st->cu.stream;
    const RtCudaStreamsState *ss = (const RtCudaStreamsState *)st->streams_state;
    if (ss) {
        ls[nls++] = (uint64_t)(uintptr_t)ss->default_stream;
        if (ss->comm_stream) ls[nls++] = (uint64_t)(uintptr_t)ss->comm_stream;
        for (int i = 1; i < RT_MAX_STREAMS; ++i)
            if (ss->stream_used[i]) ls[nls++] = (uint64_t)(uintptr_t)ss->streams[i];
    }
    int64_t cgm = (int64_t)((uint64_t)sizeof(RtCudaGraph) | ((uint64_t)offsetof(RtCudaGraph, in_use) << 16) |
                            ((uint64_t)offsetof(RtCudaGraph, cap_seq) << 32));
    int64_t io[14] = {cx->n_ws, cx->n_grave, (int64_t)(uint64_t)(uintptr_t)st->cu.stream, (int64_t)part_floats,
                      st->cu.is_capturing ? 1 : 0, nls, cgm, RT_MAX_CGRAPHS, -1, -1, 0, 0, 0, 0};
    RtDcnGrave dummy_gr = {0, {0, 0}};
    uint64_t free_ptrs[64];
    int64_t rc;
    do {
        rc = c8d1_dcn_ws_plan((uint8_t *)cx->ws, (int64_t)sizeof(cx->ws),
                              cx->grave ? (uint8_t *)cx->grave : (uint8_t *)&dummy_gr,
                              cx->grave ? (int64_t)((size_t)cx->n_grave * sizeof(RtDcnGrave)) : 0,
                              (const uint8_t *)ls, (int64_t)sizeof(ls), (const uint8_t *)st->cgraphs,
                              (int64_t)sizeof(st->cgraphs), (uint8_t *)io, (int64_t)sizeof(io),
                              (uint8_t *)free_ptrs, (int64_t)sizeof(free_ptrs));
        cx->n_grave = (int)io[1];
        for (int64_t i = 0; i < io[11]; ++i)
            rt_cuda_free_quiesced(st, (CUdeviceptr)free_ptrs[i]);
    } while (rc == 4); /* Resume the sweep at io[13] before any allocation. */
    if (rc == 1) {
        RtDcnStreamWs *w = &cx->ws[io[8]];
        rt_cgraph_note_use(st, &w->uses);
        return w;
    }
    if (rc == -1) {
        rt_dcn_fail(errcode, "ERR_CAPTURE", errbuf, errsz, "DCN/multi-task workspace must be warmed up before capture");
        return NULL;
    }
    if (rc == -2) {
        rt_dcn_fail(errcode, "ERR_INVALID_ARG", errbuf, errsz, "too many streams used with DCN/multi-task kernels");
        return NULL;
    }
    if (rc < 0) {
        rt_dcn_fail(errcode, "ERR_OOM", errbuf, errsz, "DCN partial workspace size overflow");
        return NULL;
    }
    RtDcnStreamWs *w = (io[8] >= 0) ? &cx->ws[io[8]] : NULL;
    if (rc == 3) {
        RtDcnStreamWs *dead = (io[9] >= 0) ? &cx->ws[io[9]] : NULL;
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
        } else {
            w = &cx->ws[cx->n_ws++];
        }
        *w = (RtDcnStreamWs){st->cu.stream, c, 0, 0, {0, 0}};
    }
    size_t nf = (size_t)(uint64_t)io[10];
    if (nf == 0) return w;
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

typedef struct {
    int64_t fn, gx, gy, bx, by, need_ws, part_floats;
    int32_t d[3];
    uint32_t nparams;
    uint8_t tags[24];
} RtDcnLaunchDesc;

_Static_assert(sizeof(RtDcnLaunchDesc) == 96 && offsetof(RtDcnLaunchDesc, d) == 56 &&
                   offsetof(RtDcnLaunchDesc, nparams) == 68 && offsetof(RtDcnLaunchDesc, tags) == 72,
               "RtDcnLaunchDesc layout must match c8d1_dcn_build_launch");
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
    uint8_t vspec[64];
    memset(vspec, 0, sizeof(vspec));
    int64_t vrc = c8d1_dcn_classify_verb((const uint8_t *)verb, (int64_t)strnlen(verb, 36u), ntoks, vspec,
                                         (int64_t)sizeof(vspec));
    if (vrc == 0) return 0;
    if (vrc < 0) {
        rt_dcn_fail(errcode, "ERR_PARSE", errbuf, errsz, "%s: invalid argument count", verb);
        return -1;
    }
    int op = (int)vspec[0], nargs = (int)vspec[1], nslots = (int)vspec[2];
    RtSlot *slots[10] = {0};
    int32_t ints[12] = {0};
    int64_t i64_0 = 0;
    float f32s[2] = {0.0f, 0.0f};
    for (int i = 0; i < nargs; ++i) {
        uint8_t sp = vspec[8 + i];
        int kind = sp >> 4, idx = sp & 15;
        const char *tok = toks[3 + i];
        if (kind == 1) {
            slots[idx] = rt_ext_slot(st, tok);
        } else if (kind == 2) {
            if (!rt_dcn_opt_slot(st, tok, &slots[idx])) {
                rt_dcn_fail(errcode, "ERR_PARSE", errbuf, errsz, "%s: invalid optional handle", verb);
                return -1;
            }
        } else if (kind == 3) {
            int iv = 0;
            if (!rt_parse_int(tok, &iv)) {
                rt_dcn_fail(errcode, "ERR_PARSE", errbuf, errsz, "%s: invalid integer argument", verb);
                return -1;
            }
            ints[idx] = (int32_t)iv;
        } else if (kind == 4) {
            if (!rt_parse_i64(tok, &i64_0)) {
                rt_dcn_fail(errcode, "ERR_PARSE", errbuf, errsz, "%s: invalid i64 argument", verb);
                return -1;
            }
        } else if (kind == 5) {
            if (!rt_ext_parse_f32(tok, &f32s[idx])) {
                rt_dcn_fail(errcode, "ERR_PARSE", errbuf, errsz, "%s: invalid f32 argument", verb);
                return -1;
            }
        }
    }
    RtDcnProdCtx *cx = rt_cuda_ensure_dcn_prod(st, errcode, errbuf, errsz);
    if (!cx) return -1;
    W4cReq req;
    if (c8d1_dcn_prep_req(op, (const uint8_t *)ints, (int64_t)sizeof(ints), i64_0, (const uint8_t *)f32s,
                          (int64_t)sizeof(f32s), cx->sm_count, (uint8_t *)&req, (int64_t)sizeof(req)) != 0) {
        rt_dcn_fail(errcode, "ERR_INVALID_ARG", errbuf, errsz, "%s needs a finite f32 scale", verb);
        return -1;
    }
    W4cSlot wsl[10];
    for (int i = 0; i < nslots; ++i) wsl[i] = w4c_pack_slot(slots[vspec[32 + i]], false);
    W4cPlan pl;
    memset(&pl, 0, sizeof(pl));
    if (w4c_dcn_plan_op((const uint8_t *)&req, (int64_t)sizeof(req), (const uint8_t *)wsl,
                        (int64_t)((size_t)nslots * sizeof(W4cSlot)), (uint8_t *)&pl, (int64_t)sizeof(pl)) < 0) {
        rt_dcn_fail(errcode, "ERR_INVALID_ARG", errbuf, errsz, "%s: invalid dims, dtypes, slots, or aliasing", verb);
        return -1;
    }
    RtDcnLaunchDesc ld;
    if (c8d1_dcn_build_launch(op, (const uint8_t *)&pl, sizeof(pl), (uint8_t *)&ld, sizeof(ld)) < 0 ||
        ld.nparams > sizeof(ld.tags) || (uint64_t)ld.fn >= RT_DCN_NFN) {
        rt_dcn_fail(errcode, "ERR_INVALID_ARG", errbuf, errsz, "invalid DCN launch");
        return -1;
    }
    RtDcnStreamWs *ws = NULL;
    if (ld.need_ws) {
        ws = rt_dcn_ws(st, cx, (size_t)(uint64_t)ld.part_floats, errcode, errbuf, errsz);
        if (!ws) return -1;
    }
    CUdeviceptr dp[10] = {0};
    for (int i = 0; i < nslots; ++i) dp[i] = slots[i] ? slots[i]->dev_ptr : 0;
    CUdeviceptr wsp[3] = {ws ? ws->part : 0, ws ? ws->cnt : 0,
                          ws ? (ws->cnt + (CUdeviceptr)RT_DCN_MT_CNT * 4u) : 0};
    void *params[24];
    for (uint32_t i = 0; i < ld.nparams; ++i) {
        int cat = ld.tags[i] >> 4, idx = ld.tags[i] & 15;
        if (cat == 1) params[i] = &dp[idx];
        else if (cat == 2) params[i] = &wsp[idx];
        else if (cat == 3) params[i] = &ints[idx];
        else if (cat == 4) params[i] = &i64_0;
        else if (cat == 5) params[i] = &f32s[idx];
        else params[i] = &ld.d[idx];
    }
    CUresult r = st->cu.cuLaunchKernel(cx->fns[ld.fn], (unsigned)ld.gx, (unsigned)ld.gy, 1u, (unsigned)ld.bx,
                                       (unsigned)ld.by, 1u, 0, st->cu.stream, params, NULL);
    if (r != CUDA_SUCCESS) {
        rt_dcn_fail(errcode, "ERR_CUDA", errbuf, errsz, "%s launch failed: %d", verb, (int)r);
        return -1;
    }
    st->cuda_launches++;
    return 1;
#endif
}

#endif /* ALIEN_ML_RT_CUDA_DCN_PROD_H */
