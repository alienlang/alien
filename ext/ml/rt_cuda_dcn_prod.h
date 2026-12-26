#ifndef ALIEN_ML_RT_CUDA_DCN_PROD_H
#define ALIEN_ML_RT_CUDA_DCN_PROD_H

/* -------------------------------------------------------------------------
 * Fused production ranking primitives (DCNv2 / DIN / multi-task heads):
 * thin C11 CUDA driver & stream-workspace wrappers. Pure-CPU verb schemas,
 * validation, dtype/alignment/window-disjointness/aliasing checks, grid and
 * parameter packing, and stream-workspace selection/growth policy live in
 * ext/ml/kernels/rt_w4c_qwen3_dcn_leaves.aln (w4c_dcn_*).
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
extern int64_t w4c_dcn_plan_op(const uint8_t *req_base, int64_t req_len, const uint8_t *slots_base, int64_t slots_len,
                               uint8_t *out_base, int64_t out_len);
extern int64_t w4c_dcn_verb_schema(const uint8_t *verb_base, int64_t verb_len, int64_t ntoks, uint8_t *out_base,
                                   int64_t out_len);
extern int64_t w4c_dcn_pack_launch(const uint8_t *req_base, int64_t req_len, const uint8_t *slots_base,
                                   int64_t slots_len, const uint8_t *plan_base, int64_t plan_len,
                                   const uint8_t *aux_base, int64_t aux_len, uint8_t *out_base, int64_t out_len);
extern int64_t w4c_dcn_ws_select(const uint8_t *entries_base, int64_t entries_len, int64_t n_ws, int64_t cur_stream,
                                 int64_t part_floats, int64_t is_cap, uint8_t *out_base, int64_t out_len);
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
    CUfunction fn[19];
    int sm_count, n_ws, n_grave, cap_grave;
    RtDcnStreamWs ws[RT_DCN_MAX_STREAM_WS];
    RtDcnGrave *grave;
} RtDcnProdCtx;

#ifdef ALIEN_ML_HAVE_W4C_LEAVES
typedef struct {
    uint8_t op, nslots, nargs, flags, kind[22], dst[22], pad[16];
} W4cDcnSchema;
typedef struct {
    uint64_t fn_idx, gx, gy, bx, by, argc, a[24];
} W4cDcnLaunch;
typedef struct {
    uint64_t stream, part_floats, flags;
} W4cDcnWsEntry;
typedef struct {
    int64_t action, idx, flags, new_pf;
} W4cDcnWsPlan;
_Static_assert(sizeof(W4cDcnSchema) == 64u && offsetof(W4cDcnSchema, kind) == 4u &&
                   offsetof(W4cDcnSchema, dst) == 26u && sizeof(W4cDcnLaunch) == 240u &&
                   offsetof(W4cDcnLaunch, a) == 48u && sizeof(W4cDcnWsEntry) == 24u && sizeof(W4cDcnWsPlan) == 32u,
               "W4cDcn ABI pin");
#endif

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
    static const char *const names[19] = {
        "alien_dcn_cross_fwd_f32",    "alien_dcn_cross_fwd_bf16",   "alien_dcn_cross_bwd_f32_s",
        "alien_dcn_cross_bwd_f32_v",  "alien_dcn_cross_bwd_bf16_s", "alien_dcn_cross_bwd_bf16_v",
        "alien_dcn_add3_f32",         "alien_dcn_add3_bf16",        "alien_dcn_add3_bf16_af32",
        "alien_mt_bce_f32",           "alien_mt_bce_bf16",          "alien_dense_preproc_f32_f32",
        "alien_dense_preproc_f32_bf16", "alien_dense_preproc_bf16_f32", "alien_dense_preproc_bf16_bf16",
        "alien_seq_attn_fwd_f32",     "alien_seq_attn_fwd_bf16",    "alien_seq_attn_bwd_f32",
        "alien_seq_attn_bwd_bf16"};
    for (size_t i = 0; i < 19u; ++i) {
        if (st->cu.cuModuleGetFunction(&cx->fn[i], cx->mod, names[i]) != CUDA_SUCCESS) {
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
    int hit = -1;
    for (int i = 0; i < cx->n_ws; ++i)
        if (cx->ws[i].stream == st->cu.stream) {
            hit = i;
            break;
        }
    if (hit >= 0) {
        RtDcnStreamWs *w = &cx->ws[hit];
        if (part_floats == 0 || (w->part && w->part_floats >= part_floats)) {
            rt_cgraph_note_use(st, &w->uses);
            return w;
        }
    }
    if (st->cu.is_capturing) {
        rt_dcn_fail(errcode, "ERR_CAPTURE", errbuf, errsz,
                    "DCN/multi-task workspace must be warmed up before capture");
        return NULL;
    }
    W4cDcnWsEntry ents[RT_DCN_MAX_STREAM_WS];
    int n_ent = hit >= 0 ? 1 : cx->n_ws;
    if (hit >= 0) {
        ents[0] = (W4cDcnWsEntry){(uint64_t)(uintptr_t)cx->ws[hit].stream, (uint64_t)cx->ws[hit].part_floats,
                                  cx->ws[hit].part ? 4ULL : 0ULL};
    } else {
        for (int i = 0; i < n_ent; ++i) {
            bool live = rt_dcn_stream_live(st, cx->ws[i].stream);
            uint64_t fl = (live ? 1ULL : 0ULL) | ((!live && rt_cgraph_uses_live(st, cx->ws[i].uses)) ? 2ULL : 0ULL) |
                          (cx->ws[i].part ? 4ULL : 0ULL);
            ents[i] = (W4cDcnWsEntry){(uint64_t)(uintptr_t)cx->ws[i].stream, (uint64_t)cx->ws[i].part_floats, fl};
            if (!(fl & 3ULL)) n_ent = i + 1;
        }
    }
    W4cDcnWsPlan wp = {0};
    int64_t rc = w4c_dcn_ws_select((const uint8_t *)ents, (int64_t)((size_t)n_ent * sizeof(ents[0])), n_ent,
                                   (int64_t)(uintptr_t)st->cu.stream, (int64_t)part_floats, 0, (uint8_t *)&wp,
                                   (int64_t)sizeof(wp));
    if (rc < 0) {
        if (rc == -3)
            rt_dcn_fail(errcode, "ERR_INVALID_ARG", errbuf, errsz, "too many streams used with DCN/multi-task kernels");
        else
            rt_dcn_fail(errcode, "ERR_OOM", errbuf, errsz, "DCN partial workspace cuMemAlloc failed");
        return NULL;
    }
    RtDcnStreamWs *w = NULL;
    if (wp.action == 1) {
        w = &cx->ws[hit >= 0 ? hit : wp.idx];
        if (wp.flags & 1) {
            w->stream = st->cu.stream;
            w->uses = (RtGraphUses){0, 0};
        }
    } else {
        bool evict = wp.action == 3;
        if (evict && !rt_dcn_grave_reserve(cx, 2)) {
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
        if (evict) {
            RtDcnStreamWs *dead = &cx->ws[wp.idx];
            if (dead->cnt) cx->grave[cx->n_grave++] = (RtDcnGrave){dead->cnt, dead->uses};
            if (dead->part) cx->grave[cx->n_grave++] = (RtDcnGrave){dead->part, dead->uses};
            w = dead;
        } else
            w = &cx->ws[cx->n_ws++];
        *w = (RtDcnStreamWs){st->cu.stream, c, 0, 0, {0, 0}};
    }
    if (!(wp.flags & 2)) return w;
    if (!rt_dcn_grave_reserve(cx, 1)) {
        rt_dcn_fail(errcode, "ERR_OOM", errbuf, errsz, "DCN graveyard alloc failed");
        return NULL;
    }
    CUdeviceptr p = 0;
    if (st->cu.cuMemAlloc_v2(&p, (size_t)wp.new_pf * 4u) != CUDA_SUCCESS || !p) {
        rt_dcn_fail(errcode, "ERR_OOM", errbuf, errsz, "DCN partial workspace cuMemAlloc failed");
        return NULL;
    }
    if (w->part) cx->grave[cx->n_grave++] = (RtDcnGrave){w->part, w->uses};
    w->part = p;
    w->part_floats = (size_t)wp.new_pf;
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
    static const char *const op_names[7] = {
        "DCNV2_CROSS_FWD", "DCNV2_CROSS_BWD", "DCN_ADD3", "MULTITASK_BCE_FWD_BWD",
        "DENSE_PREPROC_FWD", "SEQ_ATTN_POOL_FWD", "SEQ_ATTN_POOL_BWD"};
    static const char *const parse_msgs[7] = {
        "DCNV2_CROSS_FWD expects x0 xl h bias out B Dx",
        "DCNV2_CROSS_BWD expects gres gp x0 h bias gout dh dx0 db B Dx accum",
        "DCN_ADD3 expects a b c out n",
        "MULTITASK_BCE_FWD_BWD expects logits labels mask params dlogits loss B K",
        "DENSE_PREPROC_FWD expects x scale shift out B F lo hi flags",
        "SEQ_ATTN_POOL_FWD expects q q_ld q_off k v cu out out_ld out_off lse B D scale",
        "SEQ_ATTN_POOL_BWD expects 22 args"};
    static const char *const plan_msgs[7] = {
        "DCNV2_CROSS_FWD: invalid dims, dtypes, slots, or aliasing",
        "DCNV2_CROSS_BWD: invalid dims, dtypes, slots, or aliasing",
        "DCN_ADD3: invalid dtypes, sizes, or aliasing",
        "MULTITASK_BCE_FWD_BWD: invalid dims, dtypes, slots, or aliasing",
        "DENSE_PREPROC_FWD: invalid dims, dtypes, flags, or aliasing",
        "SEQ_ATTN_POOL_FWD: invalid windows, dtypes, slots, or aliasing",
        "SEQ_ATTN_POOL_BWD: invalid windows, dtypes, slots, or aliasing"};
    W4cDcnSchema sc = {0};
    int64_t sr = w4c_dcn_verb_schema((const uint8_t *)verb, (int64_t)strlen(verb), ntoks, (uint8_t *)&sc,
                                     (int64_t)sizeof(sc));
    if (sr == 0) return 0;
    if (sr < 0) {
        rt_dcn_fail(errcode, "ERR_PARSE", errbuf, errsz, "%s", sc.op < 7u ? parse_msgs[sc.op] : "invalid DCN verb");
        return -1;
    }
    W4cReq req = {.op = sc.op};
    RtSlot *slots[10] = {0};
    float fv[2] = {0.0f, 0.0f};
    /* Parse scalars first, then optional slots (ERR_PARSE), then required slots to preserve exact error precedence. */
    bool ok_parse = true;
    for (unsigned i = 0; i < sc.nargs && ok_parse; ++i) {
        uint8_t k = sc.kind[i], d = sc.dst[i];
        int iv = 0;
        if (k == 3) {
            ok_parse = rt_parse_int(toks[3 + i], &iv);
            req.p[d] = (int64_t)iv;
        } else if (k == 4)
            ok_parse = rt_parse_i64(toks[3 + i], &req.p[d]);
        else if (k == 5)
            ok_parse = rt_ext_parse_f32(toks[3 + i], &fv[d]);
    }
    for (unsigned i = 0; i < sc.nargs && ok_parse; ++i)
        if (sc.kind[i] == 2) ok_parse = rt_dcn_opt_slot(st, toks[3 + i], &slots[sc.dst[i]]);
    if (!ok_parse) {
        rt_dcn_fail(errcode, "ERR_PARSE", errbuf, errsz, "%s", parse_msgs[sc.op]);
        return -1;
    }
    for (unsigned i = 0; i < sc.nargs; ++i)
        if (sc.kind[i] == 1) slots[sc.dst[i]] = rt_ext_slot(st, toks[3 + i]);
    RtDcnProdCtx *cx = rt_cuda_ensure_dcn_prod(st, errcode, errbuf, errsz);
    if (!cx) return -1;
    if ((sc.flags & 4u) && !isfinite(fv[0])) {
        rt_dcn_fail(errcode, "ERR_INVALID_ARG", errbuf, errsz, "%s needs a finite f32 scale", op_names[sc.op]);
        return -1;
    }
    if (sc.flags & 8u) req.p[sc.flags >> 5] = cx->sm_count;
    if (sc.flags & 16u) req.p[3] = (fv[0] <= fv[1]) ? 1 : 0;
    W4cSlot ws_slots[10];
    for (unsigned i = 0; i < sc.nslots; ++i) ws_slots[i] = w4c_pack_slot(slots[i], false);
    W4cPlan pl = {0};
    if (w4c_dcn_plan_op((const uint8_t *)&req, (int64_t)sizeof(req), (const uint8_t *)ws_slots,
                        (int64_t)((size_t)sc.nslots * sizeof(W4cSlot)), (uint8_t *)&pl, (int64_t)sizeof(pl)) < 0) {
        rt_dcn_fail(errcode, "ERR_INVALID_ARG", errbuf, errsz, "%s", plan_msgs[sc.op]);
        return -1;
    }
    RtDcnStreamWs *ws = NULL;
    if (sc.flags & 1u) {
        ws = rt_dcn_ws(st, cx, (sc.flags & 2u) ? (size_t)pl.v[1] : 0u, errcode, errbuf, errsz);
        if (!ws) return -1;
    }
    uint32_t f0b = 0, f1b = 0;
    memcpy(&f0b, &fv[0], sizeof(f0b));
    memcpy(&f1b, &fv[1], sizeof(f1b));
    uint64_t aux[4] = {ws ? (uint64_t)ws->part : 0ULL, ws ? (uint64_t)ws->cnt : 0ULL, (uint64_t)f0b, (uint64_t)f1b};
    W4cDcnLaunch ln = {0};
    if (w4c_dcn_pack_launch((const uint8_t *)&req, (int64_t)sizeof(req), (const uint8_t *)ws_slots,
                            (int64_t)((size_t)sc.nslots * sizeof(W4cSlot)), (const uint8_t *)&pl, (int64_t)sizeof(pl),
                            (const uint8_t *)aux, (int64_t)sizeof(aux), (uint8_t *)&ln, (int64_t)sizeof(ln)) < 0 ||
        ln.fn_idx >= 19u || ln.argc > 24u) {
        rt_dcn_fail(errcode, "ERR_INVALID_ARG", errbuf, errsz, "%s", plan_msgs[sc.op]);
        return -1;
    }
    void *params[24];
    for (uint64_t i = 0; i < ln.argc; ++i) params[i] = &ln.a[i];
    CUresult cr = st->cu.cuLaunchKernel(cx->fn[ln.fn_idx], (unsigned)ln.gx, (unsigned)ln.gy, 1u, (unsigned)ln.bx,
                                        (unsigned)ln.by, 1u, 0, st->cu.stream, params, NULL);
    if (cr != CUDA_SUCCESS) {
        rt_dcn_fail(errcode, "ERR_CUDA", errbuf, errsz, "%s launch failed: %d", op_names[sc.op], (int)cr);
        return -1;
    }
    st->cuda_launches++;
    return 1;
#endif
}

#endif /* ALIEN_ML_RT_CUDA_DCN_PROD_H */
