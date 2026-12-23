#ifndef ALIEN_ML_RT_CUDA_JAGGED_ATTN_H
#define ALIEN_ML_RT_CUDA_JAGGED_ATTN_H

/* -------------------------------------------------------------------------
 * Thin C11 CUDA driver wrapper for zero-padding jagged (cu_seqlens) FlashAttention-2 +
 * HSTU + LayerNorm + jagged/padded conversion kernels (PTX 7.0, sm_80+).
 *
 * Pure-CPU shared-memory calculators, module-group selection, workspace growth/alignment,
 * option-key matching, aliasing verification, shape/RAB/LayerNorm validation, deterministic
 * partial-reduction workspace sizing, tile-map planning, and BF16 RNE pad-value bit packing
 * live in freestanding Typed Alien-S (ext/ml/kernels/rt_jagged_attn_leaves.aln).
 * Wave C8D-1 arch/verb classification, group kernel-name/SMEM tables, per-stream workspace
 * reclaim/retire state machine, prepare/info helpers, f64 option validation/clamping,
 * float-flag request prep, and device parameter/launch schedule construction live in
 * ext/ml/kernels/rt_c8d1_jagged_leaves.aln.
 * Pure-Alien PTX overlay (rt_cuda_jagged_attn_ptx.h) is emitted at build time by
 * ext/ml/kernels/emit_ml_ptx.aln from ext/ml/kernels/emit_jagged_attn*.aln.
 * ------------------------------------------------------------------------- */

#define RT_JAG_NGROUPS 9

#include <stdarg.h>
#include <stddef.h>

#ifdef ALIEN_ML_HAVE_GENERATED_PTX
#include "rt_cuda_jagged_attn_ptx.h"
static const char *const RT_JAG_PTX[RT_JAG_NGROUPS] = {
    RT_JAG_PTX_G0, RT_JAG_PTX_G1, RT_JAG_PTX_G2, RT_JAG_PTX_G3, RT_JAG_PTX_G4,
    RT_JAG_PTX_G5, RT_JAG_PTX_G6, RT_JAG_PTX_G7, RT_JAG_PTX_G8};
#endif

#ifndef RT_JAG_GEN_ONLY

#include <dlfcn.h>

#define RT_JAG_TS_MAX 255
#define RT_JAG_MAX_RETIRED 32
#define RT_JAG_NORM_MAX_N 16384
#define RT_JAG_MAX_WS 32
#define RT_JAG_NFN 48

/* Host mirrors of the device parameter blocks (natural alignment on both sides). */
typedef struct {
    uint64_t q, k, v, o, lse, dout, delta, dq, dk, dv;
    uint64_t cu_q, cu_k, map;
    uint64_t pos_w, ts_w, ts_q, ts_k, dpos_w, dts_w;
    int32_t total_q, total_k, Hq, Hkv;
    int32_t G, causal, P, NB;
    int32_t h_rab, rab_grad, n_map, det;
    float scale, scale_log2, alpha, inv_n;
    float ts_scale, pad1;
    uint64_t ts_thr[RT_JAG_TS_MAX + 2];
} RtJagAttnParams;

typedef struct {
    uint64_t cu_q, cu_k, map0, map1;
    int32_t B, total_q, total_k, causal;
    int32_t mode0, mode1, len0, len1;
} RtJagMapParams;

typedef struct {
    uint64_t x, u, gamma, beta, y, mean, rstd, dy, dx, du, dgamma, dbeta;
    int64_t rows;
    int32_t N, det;
    float eps, pad1;
} RtJagNormParams;

typedef struct {
    uint64_t src, dst;
    int32_t n_heads, h_rab, n_cta, stride;
} RtJagRedParams;

typedef struct {
    RtJagNormParams np;
    uint64_t part_g, part_b;
    int32_t n_chunks, pad0;
} RtJagNormPartParams;

typedef struct {
    uint64_t values, cu, padded;
    int64_t vpr;
    int32_t B, total, max_len, pad_bits;
} RtJagPadParams;

_Static_assert(sizeof(RtJagAttnParams) == 2280 && offsetof(RtJagAttnParams, ts_thr) == 224,
               "RtJagAttnParams must match JagAttnParams");
_Static_assert(sizeof(RtJagMapParams) == 64, "RtJagMapParams must match JagMapParams");
_Static_assert(sizeof(RtJagNormParams) == 120, "RtJagNormParams must match JagNormParams");
_Static_assert(sizeof(RtJagRedParams) == 32, "RtJagRedParams must match JagRedParams");
_Static_assert(sizeof(RtJagNormPartParams) == 144, "RtJagNormPartParams must match JagNormPartParams");
_Static_assert(sizeof(RtJagPadParams) == 48, "RtJagPadParams must match JagPadParams");

/* Pinned flat layouts matching struct-layout JagSlot, JagReqHdr, JagPlanOut in rt_jagged_attn_leaves.aln. */
typedef struct {
    uint64_t slot_id, dev_ptr, nbytes;
    int64_t numel, dtype;
} RtJagSlotDesc;

typedef struct {
    int64_t verb, d[14];
    int64_t num_sms, norm_bwd_smem, pad_f32_bits, pad_i32, pad_flags;
    RtJagSlotDesc slots[26];
} RtJagPlanReq;

typedef struct {
    int64_t status, bf, dim, hq, hkv, nb, total_q, total_k;
    int64_t group, nmaps, mode1, l0, l1;
    int64_t map0_off, map1_off, extra_off, ws_need;
    int64_t dbytes, dqbytes, use_bwd5, det_rab;
    int64_t h_rab, rab_grad, pos_elems, pos_bytes, ts_elems, ts_bytes;
    int64_t norm_det_bytes, norm_rows, norm_blocks, norm_chunks, norm_det_one;
    int64_t norm_gx, smem0, smem1;
    int64_t pad_vi, pad_vpr, pad_n, pad_blocks, pad_bits;
} RtJagPlanOut;

typedef struct {
    RtJagMapParams map;
    RtJagAttnParams attn;
    RtJagNormParams norm;
    RtJagNormPartParams norm_part;
    RtJagRedParams red[4];
    RtJagPadParams pad;
} RtJagParamBuf;

typedef struct {
    int64_t kind, a, b, c, d, e, f, g;
} RtJagStep;

typedef struct {
    int64_t n_steps, need_ts_thr, real_dq, m0;
    RtJagStep steps[16];
} RtJagSched;

typedef struct {
    CUstream stream;
    CUdeviceptr ptr;
    size_t bytes;
    RtGraphUses uses;
} RtJagWsEntry;

_Static_assert(sizeof(RtJagSlotDesc) == 40 && offsetof(RtJagSlotDesc, dtype) == 32,
               "RtJagSlotDesc must match JagSlot");
_Static_assert(sizeof(RtJagPlanReq) == 1200 && offsetof(RtJagPlanReq, num_sms) == 120 &&
               offsetof(RtJagPlanReq, slots) == 160,
               "RtJagPlanReq must match JagReqHdr + 26*JagSlot");
_Static_assert(sizeof(RtJagPlanOut) == 320 && offsetof(RtJagPlanOut, group) == 64 &&
               offsetof(RtJagPlanOut, ws_need) == 128 && offsetof(RtJagPlanOut, h_rab) == 168 &&
               offsetof(RtJagPlanOut, norm_rows) == 224 && offsetof(RtJagPlanOut, pad_bits) == 312,
               "RtJagPlanOut must match JagPlanOut");
_Static_assert(sizeof(RtJagParamBuf) == 2784 && offsetof(RtJagParamBuf, attn) == 64 &&
               offsetof(RtJagParamBuf, norm) == 2344 && offsetof(RtJagParamBuf, norm_part) == 2464 &&
               offsetof(RtJagParamBuf, red) == 2608 && offsetof(RtJagParamBuf, pad) == 2736,
               "RtJagParamBuf must match c8d1_jag_build_schedule layout");
_Static_assert(sizeof(RtJagSched) == 1056 && sizeof(RtJagStep) == 64 &&
               offsetof(RtJagSched, steps) == 32,
               "RtJagSched must match c8d1_jag_build_schedule layout");
_Static_assert(sizeof(RtJagWsEntry) == 40 && offsetof(RtJagWsEntry, bytes) == 16 &&
               offsetof(RtJagWsEntry, uses) == 24 && sizeof(RtGraphUses) == 16,
               "RtJagWsEntry must match c8d1_jag_ws_plan layout");

#ifndef ALIEN_ML_HAVE_W2E_LEAVES
#error "rt_cuda_jagged_attn.h requires -DALIEN_ML_HAVE_W2E_LEAVES and rt_jagged_attn_leaves.o"
#endif
#ifndef ALIEN_ML_HAVE_C8D1_LEAVES
#error "rt_cuda_jagged_attn.h requires -DALIEN_ML_HAVE_C8D1_LEAVES and rt_c8d1_jagged_leaves.o"
#endif
extern int64_t jag_as_align256(int64_t x);
extern int64_t jag_as_match_opt_key(const uint8_t *key, int64_t key_len, int64_t allowed);
extern int64_t jag_as_plan(const uint8_t *req, int64_t req_len, uint8_t *out, int64_t out_len);
extern int64_t c8d1_jag_check_arch(int64_t is_cuda, int64_t loaded, int64_t is_mock, const uint8_t *sm, int64_t n);
extern int64_t c8d1_jag_classify_verb(const uint8_t *verb, int64_t vlen, int64_t na, uint8_t *out, int64_t olen);
extern int64_t c8d1_jag_parse_prepare(const uint8_t *t0, int64_t l0, const uint8_t *t1, int64_t l1,
                                      int64_t nt, uint8_t *out, int64_t olen);
extern int64_t c8d1_jag_info_stats(const uint8_t *mods, int64_t mlen, const uint8_t *ws, int64_t wlen,
                                   int64_t n_ws, uint8_t *out, int64_t olen);
extern int64_t c8d1_jag_group_fn_spec(int64_t g, int64_t k, int64_t optin_smem,
                                      uint8_t *name_out, int64_t nlen, uint8_t *meta_out, int64_t mlen);
extern int64_t c8d1_jag_ws_plan(uint8_t *ws, int64_t wlen, uint8_t *ret, int64_t rlen, uint8_t *ru, int64_t rulen,
                                const uint8_t *ls, int64_t lslen, const uint8_t *cg, int64_t cgl,
                                uint8_t *io, int64_t iolen, uint8_t *fout, int64_t flen);
extern int64_t c8d1_jag_opt_num(int64_t kid, int64_t val_bits, int64_t has_mask, uint8_t *out, int64_t olen);
extern int64_t c8d1_jag_prep_req(int64_t verb, const uint8_t *din, int64_t dlen,
                                 const uint8_t *fin, int64_t flen, uint8_t *req, int64_t rlen);
extern int64_t c8d1_jag_ws_need(int64_t verb, const uint8_t *po, int64_t plen, int64_t has_dgb, int64_t det);
extern int64_t c8d1_jag_build_schedule(const uint8_t *ctx, int64_t clen, const uint8_t *po, int64_t plen,
                                       uint8_t *pb, int64_t pblen, uint8_t *sched, int64_t slen);

static inline size_t rt_jag_align(size_t x) { return (size_t)(uint64_t)jag_as_align256((int64_t)x); }

typedef CUresult (*RtJagSetAttrFn)(CUfunction, int, int);

typedef struct {
    CUmodule mod[RT_JAG_NGROUPS];
    CUfunction fns[RT_JAG_NFN];
    RtJagSetAttrFn set_attr;
    int optin_smem, num_sms, norm_bwd_smem;
    RtJagWsEntry ws[RT_JAG_MAX_WS];
    int n_ws;
    CUdeviceptr retired[RT_JAG_MAX_RETIRED];
    RtGraphUses retired_uses[RT_JAG_MAX_RETIRED];
    int n_retired;
    int ts_nb;
    double ts_div;
    bool ts_valid;
    uint64_t ts_thr[RT_JAG_TS_MAX + 2];
} RtJagState;

static void rt_jag_err(char *errcode, const char *code, char *errbuf, size_t errsz, const char *fmt, ...)
    __attribute__((format(printf, 5, 6)));
static void rt_jag_err(char *errcode, const char *code, char *errbuf, size_t errsz, const char *fmt, ...) {
    if (errcode) snprintf(errcode, 64, "%s", code);
    if (errbuf && errsz > 0) {
        va_list ap;
        va_start(ap, fmt);
        vsnprintf(errbuf, errsz, fmt, ap);
        va_end(ap);
    }
}

/* Exact log time-bucket thresholds via libm log()/floor(), cached per (NB, div). */
static void rt_jag_ts_thresholds(int NB, double div, uint64_t *thr) {
    thr[0] = 0;
    for (int k = 1; k <= RT_JAG_TS_MAX + 1; ++k) thr[k] = UINT64_MAX;
    for (int k = 1; k <= NB; ++k) {
        if (floor(log((double)UINT64_MAX) / div) < (double)k) break;
        if (floor(log(2.0) / div) >= (double)k) {
            thr[k] = 2u;
            continue;
        }
        uint64_t lo = 2u, hi = UINT64_MAX;
        while (hi - lo > 1u) {
            uint64_t mid = lo + (hi - lo) / 2u;
            if (floor(log((double)mid) / div) >= (double)k)
                hi = mid;
            else
                lo = mid;
        }
        thr[k] = hi;
    }
}

static void rt_jag_teardown(void *vst) {
    RtState *st = (RtState *)vst;
    RtJagState *js = (RtJagState *)st->cu.jagged;
    if (!js) return;
    bool cap_blocked = st->cu.is_capturing || st->cu.capture_stuck;
    if (st->cu.loaded && !st->poisoned && !cap_blocked) {
        for (int g = 0; g < RT_JAG_NGROUPS; ++g)
            if (js->mod[g] && st->cu.cuModuleUnload) (void)st->cu.cuModuleUnload(js->mod[g]);
        if (st->cu.cuMemFree_v2) {
            for (int i = 0; i < js->n_ws; ++i)
                if (js->ws[i].ptr) (void)st->cu.cuMemFree_v2(js->ws[i].ptr);
            for (int i = 0; i < js->n_retired; ++i)
                if (js->retired[i]) (void)st->cu.cuMemFree_v2(js->retired[i]);
        }
    } else if (cap_blocked) {
        for (int g = 0; g < RT_JAG_NGROUPS; ++g)
            if (js->mod[g]) (void)rt_cublas_defer_stuck_handle((void *)js->mod[g]);
    }
    free(js);
    st->cu.jagged = NULL;
    st->cu.jagged_teardown = NULL;
}

static RtJagState *rt_jag_state(RtState *st, char *errcode, char *errbuf, size_t errsz) {
    int64_t arc = c8d1_jag_check_arch(st->is_cuda ? 1 : 0, st->cu.loaded ? 1 : 0, st->cu.is_mock ? 1 : 0,
                                      (const uint8_t *)st->sm_arch, (int64_t)strnlen(st->sm_arch, sizeof(st->sm_arch)));
    if (arc == -1) {
        rt_jag_err(errcode, "ERR_NO_CUDA", errbuf, errsz, "jagged attention requires a CUDA session");
        return NULL;
    }
    if (arc != 0) {
        rt_jag_err(errcode, "ERR_UNSUPPORTED", errbuf, errsz, "jagged attention requires a physical sm_80+ GPU");
        return NULL;
    }
    RtJagState *js = (RtJagState *)st->cu.jagged;
    if (js) return js;
    js = (RtJagState *)calloc(1, sizeof(*js));
    if (!js) {
        rt_jag_err(errcode, "ERR_OOM", errbuf, errsz, "jagged attention state alloc failed");
        return NULL;
    }
    js->set_attr = st->cu.dl_handle ? (RtJagSetAttrFn)dlsym(st->cu.dl_handle, "cuFuncSetAttribute") : NULL;
    int v = 0;
    js->optin_smem = 48 * 1024;
    if (st->cu.cuDeviceGetAttribute &&
        st->cu.cuDeviceGetAttribute(&v, 97, st->cu.dev) == CUDA_SUCCESS && v > js->optin_smem && js->set_attr)
        js->optin_smem = v;
    js->num_sms = 108;
    if (st->cu.cuDeviceGetAttribute &&
        st->cu.cuDeviceGetAttribute(&v, 16, st->cu.dev) == CUDA_SUCCESS && v > 0 && v < 4096)
        js->num_sms = v;
    st->cu.jagged = js;
    st->cu.jagged_teardown = rt_jag_teardown;
    return js;
}

static bool rt_jag_load(RtState *st, RtJagState *js, int g, char *errcode, char *errbuf, size_t errsz) {
    if (js->mod[g]) return true;
    if (st->cu.is_capturing) {
        rt_jag_err(errcode, "ERR_INVALID_ARG", errbuf, errsz,
                   "jagged attention kernels must be loaded before CGRAPH_BEGIN (JAGGED_ATTN_PREPARE or one eager call)");
        return false;
    }
#ifndef ALIEN_ML_HAVE_GENERATED_PTX
    rt_jag_err(errcode, "ERR_NO_CUDA", errbuf, errsz, "jagged attention built without generated PTX overlay");
    return false;
#else
    char jit_log[2048];
    jit_log[0] = '\0';
    CUjit_option opts[2] = {5, 6};
    void *vals[2] = {jit_log, (void *)(uintptr_t)sizeof(jit_log)};
    CUmodule mod = NULL;
    CUresult r = st->cu.cuModuleLoadDataEx(&mod, RT_JAG_PTX[g], 2, opts, vals);
    if (r != CUDA_SUCCESS || !mod) {
        jit_log[sizeof(jit_log) - 1] = '\0';
        rt_jag_err(errcode, "ERR_CUDA", errbuf, errsz, "jagged PTX group %d JIT failed: %d %.160s", g, r, jit_log);
        return false;
    }
    char name[64];
    int64_t meta[3];
    for (int k = 0; ; ++k) {
        int64_t rc = c8d1_jag_group_fn_spec(g, k, js->optin_smem, (uint8_t *)name, sizeof(name),
                                           (uint8_t *)meta, sizeof(meta));
        if (!rc) break;
        if (rc != 1 || (uint64_t)meta[0] >= RT_JAG_NFN) {
            st->cu.cuModuleUnload(mod);
            rt_jag_err(errcode, "ERR_INVALID_ARG", errbuf, errsz, "invalid jagged group %d function %d", g, k);
            return false;
        }
        if (meta[2] >= 0) js->norm_bwd_smem = (int)meta[2];
        CUfunction *out = &js->fns[meta[0]];
        int smem = (int)meta[1];
        if (st->cu.cuModuleGetFunction(out, mod, name) != CUDA_SUCCESS || !*out) {
            st->cu.cuModuleUnload(mod);
            rt_jag_err(errcode, "ERR_CUDA", errbuf, errsz, "cuModuleGetFunction(%s) failed", name);
            return false;
        }
        if (smem > 48 * 1024 && (smem > js->optin_smem || !js->set_attr || js->set_attr(*out, 8, smem) != CUDA_SUCCESS)) {
            st->cu.cuModuleUnload(mod);
            rt_jag_err(errcode, "ERR_UNSUPPORTED", errbuf, errsz, "%s needs %d bytes of shared memory (opt-in %d)",
                       name, smem, js->optin_smem);
            return false;
        }
    }
    js->mod[g] = mod;
    return true;
#endif
}

static bool rt_jag_ws(RtState *st, RtJagState *js, size_t need, CUdeviceptr *out, char *errcode, char *errbuf,
                      size_t errsz) {
    uint64_t ls[RT_MAX_STREAMS + 3];
    int nls = 0;
    const RtCudaStreamsState *ss = (const RtCudaStreamsState *)st->streams_state;
    ls[nls++] = (uint64_t)(uintptr_t)st->cu.stream;
    if (ss) {
        ls[nls++] = (uint64_t)(uintptr_t)ss->default_stream;
        if (ss->comm_stream) ls[nls++] = (uint64_t)(uintptr_t)ss->comm_stream;
        for (int i = 1; i < RT_MAX_STREAMS; ++i)
            if (ss->stream_used[i]) ls[nls++] = (uint64_t)(uintptr_t)ss->streams[i];
    }
    int64_t cgm = (int64_t)((uint64_t)sizeof(RtCudaGraph) | ((uint64_t)offsetof(RtCudaGraph, in_use) << 16) |
                            ((uint64_t)offsetof(RtCudaGraph, cap_seq) << 32));
    int64_t io[14] = {js->n_ws, js->n_retired, (int64_t)(uint64_t)(uintptr_t)st->cu.stream, (int64_t)need,
                      st->cu.is_capturing ? 1 : 0, ss ? 1 : 0, nls, cgm, RT_MAX_CGRAPHS, 0, 0, 0, 0, 0};
    uint64_t free_ptrs[64];
    int64_t rc = c8d1_jag_ws_plan((uint8_t *)js->ws, (int64_t)sizeof(js->ws), (uint8_t *)js->retired,
                                  (int64_t)sizeof(js->retired), (uint8_t *)js->retired_uses,
                                  (int64_t)sizeof(js->retired_uses), (const uint8_t *)ls, (int64_t)sizeof(ls),
                                  (const uint8_t *)st->cgraphs, (int64_t)sizeof(st->cgraphs),
                                  (uint8_t *)io, (int64_t)sizeof(io), (uint8_t *)free_ptrs, (int64_t)sizeof(free_ptrs));
    js->n_ws = (int)io[0];
    js->n_retired = (int)io[1];
    for (int64_t i = 0; i < io[12]; ++i) rt_cuda_free_quiesced(st, (CUdeviceptr)free_ptrs[i]);
    if (rc == 1) {
        rt_cgraph_note_use(st, &js->ws[io[9]].uses);
        *out = (CUdeviceptr)(uint64_t)io[13];
        return true;
    }
    if (rc < 0) {
        if (rc == -1)
            rt_jag_err(errcode, "ERR_INVALID_ARG", errbuf, errsz,
                       "jagged attention workspace must be sized before CGRAPH_BEGIN (run one eager call first)");
        else if (rc == -2)
            rt_jag_err(errcode, "ERR_OOM", errbuf, errsz, "jagged attention used on too many streams (max %d)",
                       RT_JAG_MAX_WS);
        else if (rc == -3)
            rt_jag_err(errcode, "ERR_OOM", errbuf, errsz, "jagged workspace retire list full");
        else
            rt_jag_err(errcode, "ERR_OOM", errbuf, errsz, "jagged workspace size overflow (%zu)", need);
        return false;
    }
    int e = (int)io[9];
    if (io[11]) {
        if (rt_cuda_sync_quiesced(st) != CUDA_SUCCESS) {
            rt_jag_err(errcode, "ERR_CUDA", errbuf, errsz, "jagged workspace sync failed");
            return false;
        }
        rt_cuda_free_quiesced(st, (CUdeviceptr)(uint64_t)io[11]);
        js->ws[e].ptr = 0;
        js->ws[e].uses = (RtGraphUses){0, 0};
        js->ws[e].bytes = 0;
    }
    size_t alloc = (size_t)(uint64_t)io[10];
    CUdeviceptr p = 0;
    if (st->cu.cuMemAlloc_v2(&p, alloc) != CUDA_SUCCESS || !p) {
        alloc = need;
        if (st->cu.cuMemAlloc_v2(&p, alloc) != CUDA_SUCCESS || !p) {
            js->ws[e].bytes = 0;
            rt_jag_err(errcode, "ERR_OOM", errbuf, errsz, "jagged workspace cuMemAlloc(%zu) failed", need);
            return false;
        }
    }
    js->ws[e].ptr = p;
    js->ws[e].bytes = alloc;
    *out = p;
    return true;
}

/* ---------------------------------------------------------------------------
 * Thin argument helpers and Alien-S planner/schedule bridge
 * ------------------------------------------------------------------------- */
typedef struct {
    uint64_t h;
    RtSlot *s;
} RtJagRef;

static bool rt_jag_ref(RtState *st, const char *tok, bool optional, const char *role, RtJagRef *out,
                       char *errcode, char *errbuf, size_t errsz) {
    out->h = 0;
    out->s = NULL;
    if (!rt_parse_u64(tok, &out->h)) {
        rt_jag_err(errcode, "ERR_PARSE", errbuf, errsz, "invalid %s handle '%.32s'", role, tok);
        return false;
    }
    if (out->h == 0) {
        if (optional) return true;
        rt_jag_err(errcode, "ERR_INVALID_ARG", errbuf, errsz, "%s handle is required", role);
        return false;
    }
    out->s = rt_lookup_handle(st, out->h);
    if (!out->s) {
        rt_jag_err(errcode, "ERR_STALE_HANDLE", errbuf, errsz, "stale %s handle", role);
        return false;
    }
    if (!out->s->is_cuda) {
        rt_jag_err(errcode, "ERR_INVALID_ARG", errbuf, errsz, "%s must be a CUDA tensor", role);
        return false;
    }
    return true;
}

static bool rt_jag_parse_f(const char *tok, double *out) {
    char *end = NULL;
    if (!tok || !*tok) return false;
    double v = strtod(tok, &end);
    if (!end || *end != '\0' || !isfinite(v)) return false;
    *out = v;
    return true;
}

static inline int64_t rt_jag_f64_bits(double v) {
    int64_t b = 0;
    memcpy(&b, &v, 8);
    return b;
}

enum {
    RJ_POS_W, RJ_TS_W, RJ_TS, RJ_TS_Q, RJ_DPOS_W, RJ_DTS_W, RJ_U, RJ_Y, RJ_MEAN, RJ_RSTD, RJ_GAMMA, RJ_BETA,
    RJ_ATTN, RJ_DY, RJ_DU, RJ_DGAMMA, RJ_DBETA, RJ_NREF
};

typedef struct {
    RtJagRef r[RJ_NREF];
    int P, NB;
    double ts_div, eps;
    int64_t has_mask;
} RtJagOpts;

static bool rt_jag_opts(RtState *st, char **toks, int from, int ntoks, int64_t allowed, RtJagOpts *o,
                        char *errcode, char *errbuf, size_t errsz) {
    memset(o, 0, sizeof(*o));
    o->ts_div = 0.301;
    o->eps = 1e-5;
    for (int i = from; i < ntoks; ++i) {
        char *eq = strchr(toks[i], '=');
        if (!eq || eq == toks[i]) {
            rt_jag_err(errcode, "ERR_PARSE", errbuf, errsz, "expected key=value, got '%.32s'", toks[i]);
            return false;
        }
        int64_t kid = jag_as_match_opt_key((const uint8_t *)toks[i], (int64_t)(eq - toks[i]), allowed);
        if (kid >= 0 && kid < RJ_NREF) {
            if (o->r[kid].h) {
                rt_jag_err(errcode, "ERR_PARSE", errbuf, errsz, "duplicate key '%.32s'", toks[i]);
                return false;
            }
            if (!rt_jag_ref(st, eq + 1, true, "option", &o->r[kid], errcode, errbuf, errsz)) return false;
            continue;
        }
        double v = 0.0;
        int64_t nout[2] = {0, 0};
        if (!rt_jag_parse_f(eq + 1, &v) ||
            c8d1_jag_opt_num(kid, rt_jag_f64_bits(v), o->has_mask, (uint8_t *)nout, (int64_t)sizeof(nout)) != 0) {
            rt_jag_err(errcode, "ERR_PARSE", errbuf, errsz, "unknown, duplicate or invalid option '%.40s'", toks[i]);
            return false;
        }
        o->has_mask = nout[1];
        if (kid == 17)
            o->P = (int)nout[0];
        else if (kid == 18)
            o->NB = (int)nout[0];
        else if (kid == 19)
            memcpy(&o->ts_div, &nout[0], 8);
        else if (kid == 20)
            memcpy(&o->eps, &nout[0], 8);
    }
    return true;
}

static void rt_jag_pack_slot(RtJagPlanReq *req, int idx, const RtSlot *s) {
    if (!s) return;
    req->slots[idx] = (RtJagSlotDesc){(uint64_t)(uintptr_t)s, (uint64_t)s->dev_ptr, (uint64_t)s->nbytes,
                                      (int64_t)s->numel, (int64_t)s->dtype};
}

static bool rt_jag_run_plan(const RtJagPlanReq *req, RtJagPlanOut *out, char *errcode, char *errbuf, size_t errsz) {
    memset(out, 0, sizeof(*out));
    int64_t rc = jag_as_plan((const uint8_t *)req, (int64_t)sizeof(*req), (uint8_t *)out, (int64_t)sizeof(*out));
    if (rc == 0) return true;
    const char *msg = "invalid jagged attention arguments";
    if (rc == -20) msg = "jagged attention output aliases an input";
    else if (rc == -21) msg = "jagged attention outputs alias each other";
    else if (rc <= -22 && rc >= -24) msg = "jagged workspace size overflow";
    else if (rc == -46) msg = "N too large for the dgamma/dbeta reduction";
    else if (rc == -55) msg = "i32 pad value out of range";
    else if (rc == -56) msg = "nonzero pad only supported for f32/bf16/i32";
    rt_jag_err(errcode, "ERR_INVALID_ARG", errbuf, errsz, "%s (code %lld)", msg, (long long)rc);
    return false;
}

static RtJagState *rt_jag_ready(RtState *st, int g, char *errcode, char *errbuf, size_t errsz) {
    RtJagState *js = rt_jag_state(st, errcode, errbuf, errsz);
    if (!js || !rt_jag_load(st, js, 0, errcode, errbuf, errsz)) return NULL;
    if (g >= 0 && !rt_jag_load(st, js, g, errcode, errbuf, errsz)) return NULL;
    return js;
}

/* Unified executor for jagged verbs 1..8 (all validation, parameter packing & launch order live in Alien-S). */
static bool rt_jag_exec_verb(RtState *st, int vid, const int64_t vspec[6], char **t, int nt,
                             char *errcode, char *errbuf, size_t errsz) {
    RtJagRef pos[11];
    RtJagOpts op;
    memset(&op, 0, sizeof(op));
    int nsl = (int)vspec[0];
    for (int i = 0; i < nsl; ++i)
        if (!rt_jag_ref(st, t[i], ((vspec[1] >> i) & 1) != 0, "tensor", &pos[i], errcode, errbuf, errsz))
            return false;
    int64_t din[10] = {0};
    int64_t fin[4] = {0};
    int Hq = 0, Hkv = 0, D = 0, causal = 0, N = 0, max_len = 0, F = 0;
    double f0 = 0.0, f1 = 0.0;
    RtJagRef mean = {0, NULL}, rstd = {0, NULL};
    if (vid == 1 || vid == 2) {
        if (!rt_parse_int(t[nsl], &Hq) || !rt_parse_int(t[nsl + 1], &Hkv) || !rt_parse_int(t[nsl + 2], &D) ||
            !rt_jag_parse_f(t[nsl + 3], &f0) || !rt_parse_int(t[nsl + 4], &causal) || (causal != 0 && causal != 1)) {
            rt_jag_err(errcode, "ERR_PARSE", errbuf, errsz, "FLASH_ATTN_VARLEN expects ... Hq Hkv D scale causal(0|1)");
            return false;
        }
        din[0] = Hq;
        din[1] = Hkv;
        din[2] = D;
        din[3] = causal;
        din[4] = st->deterministic ? 1 : 0;
        fin[0] = rt_jag_f64_bits(f0);
    } else if (vid == 3 || vid == 4) {
        if (!rt_parse_int(t[nsl], &Hq) || !rt_parse_int(t[nsl + 1], &D) || !rt_jag_parse_f(t[nsl + 2], &f0) ||
            !rt_jag_parse_f(t[nsl + 3], &f1) || !rt_parse_int(t[nsl + 4], &causal) || (causal != 0 && causal != 1)) {
            rt_jag_err(errcode, "ERR_PARSE", errbuf, errsz, "HSTU_ATTN expects ... H D alpha inv_n causal [k=v...]");
            return false;
        }
        if (!rt_jag_opts(st, t, nsl + 5, nt, vspec[2], &op, errcode, errbuf, errsz)) return false;
        din[0] = Hq;
        din[1] = D;
        din[2] = causal;
        din[3] = op.P;
        din[4] = (op.has_mask & 1) ? 1 : 0;
        din[5] = op.NB;
        din[6] = (op.has_mask & 2) ? 1 : 0;
        din[7] = (op.has_mask & 8) ? 1 : 0;
        din[8] = st->deterministic ? 1 : 0;
        fin[0] = rt_jag_f64_bits(f0);
        fin[1] = rt_jag_f64_bits(f1);
        fin[2] = rt_jag_f64_bits(op.ts_div);
        fin[3] = rt_jag_f64_bits(op.eps);
    } else if (vid == 5) {
        if (!rt_parse_int(t[2], &N) || !rt_jag_parse_f(t[3], &f0)) {
            rt_jag_err(errcode, "ERR_PARSE", errbuf, errsz, "JAGGED_LAYERNORM_FWD expects x y N eps [k=v...]");
            return false;
        }
        if (!rt_jag_opts(st, t, 4, nt, vspec[2], &op, errcode, errbuf, errsz)) return false;
        din[0] = N;
        din[1] = (op.has_mask & 8) ? 1 : 0;
        fin[0] = rt_jag_f64_bits(f0);
    } else if (vid == 6) {
        if (!rt_parse_int(t[3], &N)) {
            rt_jag_err(errcode, "ERR_PARSE", errbuf, errsz, "JAGGED_LAYERNORM_BWD expects x dy dx N mean rstd [k=v...]");
            return false;
        }
        if (!rt_jag_ref(st, t[4], false, "mean", &mean, errcode, errbuf, errsz) ||
            !rt_jag_ref(st, t[5], false, "rstd", &rstd, errcode, errbuf, errsz) ||
            !rt_jag_opts(st, t, 6, nt, vspec[2], &op, errcode, errbuf, errsz))
            return false;
        din[0] = N;
        din[1] = st->deterministic ? 1 : 0;
    } else {
        bool tp = (vid == 7);
        if (!rt_parse_int(t[3], &max_len) || !rt_parse_int(t[4], &F) ||
            (nt == 6 && (!tp || strncmp(t[5], "pad=", 4) != 0 || !rt_jag_parse_f(t[5] + 4, &f0)))) {
            rt_jag_err(errcode, "ERR_PARSE", errbuf, errsz, "%s expects src cu dst max_len F%s",
                       tp ? "JAGGED_TO_PADDED" : "PADDED_TO_JAGGED", tp ? " [pad=v]" : "");
            return false;
        }
        din[0] = max_len;
        din[1] = F;
        fin[0] = rt_jag_f64_bits(f0);
    }
    RtJagState *js0 = (vid == 6) ? rt_jag_ready(st, -1, errcode, errbuf, errsz) : (RtJagState *)st->cu.jagged;
    if (vid == 6 && !js0) return false;
    RtJagPlanReq req;
    RtJagPlanOut po;
    memset(&req, 0, sizeof(req));
    req.verb = vid;
    req.num_sms = js0 ? js0->num_sms : 0;
    req.norm_bwd_smem = (js0 && js0->mod[0]) ? js0->norm_bwd_smem : -1;
    for (int i = 0; i < 26; ++i) req.slots[i].dtype = -1;
    if (vid == 5) {
        rt_jag_pack_slot(&req, 0, pos[0].s);
        rt_jag_pack_slot(&req, 1, pos[1].s);
        rt_jag_pack_slot(&req, 2, op.r[RJ_U].s);
        rt_jag_pack_slot(&req, 3, op.r[RJ_GAMMA].s);
        rt_jag_pack_slot(&req, 4, op.r[RJ_BETA].s);
        rt_jag_pack_slot(&req, 5, op.r[RJ_MEAN].s);
        rt_jag_pack_slot(&req, 6, op.r[RJ_RSTD].s);
    } else if (vid == 6) {
        for (int i = 0; i < 3; ++i) rt_jag_pack_slot(&req, i, pos[i].s);
        rt_jag_pack_slot(&req, 3, mean.s);
        rt_jag_pack_slot(&req, 4, rstd.s);
        rt_jag_pack_slot(&req, 5, op.r[RJ_U].s);
        rt_jag_pack_slot(&req, 6, op.r[RJ_DU].s);
        rt_jag_pack_slot(&req, 7, op.r[RJ_GAMMA].s);
        rt_jag_pack_slot(&req, 8, op.r[RJ_BETA].s);
        rt_jag_pack_slot(&req, 9, op.r[RJ_DGAMMA].s);
        rt_jag_pack_slot(&req, 10, op.r[RJ_DBETA].s);
    } else {
        for (int i = 0; i < nsl; ++i) rt_jag_pack_slot(&req, i, pos[i].s);
        if (vid == 3 || vid == 4)
            for (int i = 0; i < RJ_NREF; ++i) rt_jag_pack_slot(&req, nsl + i, op.r[i].s);
    }
    if (c8d1_jag_prep_req(vid, (const uint8_t *)din, (int64_t)sizeof(din),
                          (const uint8_t *)fin, (int64_t)sizeof(fin), (uint8_t *)&req, (int64_t)sizeof(req)) < 0) {
        rt_jag_err(errcode, "ERR_INVALID_ARG", errbuf, errsz, "invalid jagged request");
        return false;
    }
    if (!rt_jag_run_plan(&req, &po, errcode, errbuf, errsz)) return false;
    RtJagState *js = (vid == 6) ? js0 : rt_jag_ready(st, vid <= 4 ? (int)po.group : -1, errcode, errbuf, errsz);
    if (!js) return false;
    if ((vid == 4 && req.norm_bwd_smem < 0) || ((vid == 7 || vid == 8) && req.num_sms <= 0)) {
        req.num_sms = js->num_sms;
        req.norm_bwd_smem = js->norm_bwd_smem;
        if (!rt_jag_run_plan(&req, &po, errcode, errbuf, errsz)) return false;
    }
    int64_t ws_need = c8d1_jag_ws_need(vid, (const uint8_t *)&po, (int64_t)sizeof(po),
                                       (op.r[RJ_DGAMMA].s || op.r[RJ_DBETA].s) ? 1 : 0, st->deterministic ? 1 : 0);
    if (ws_need < 0) {
        rt_jag_err(errcode, "ERR_INVALID_ARG", errbuf, errsz, "invalid jagged workspace size");
        return false;
    }
    CUdeviceptr ws = 0;
    if (ws_need > 0 && !rt_jag_ws(st, js, (size_t)ws_need, &ws, errcode, errbuf, errsz)) return false;
    RtJagParamBuf storage = {0};
    RtJagParamBuf *pb = &storage;
    int64_t ctx[68] = {vid, Hq, Hkv, D, causal, op.P, op.NB, N, max_len, st->deterministic ? 1 : 0,
                       (int64_t)ws, fin[0], fin[1], fin[2], fin[3]};
    for (int i = 0; i < 26; ++i) {
        ctx[16 + i] = (int64_t)req.slots[i].dev_ptr;
        ctx[42 + i] = req.slots[i].numel;
    }
    RtJagSched sched;
    if (c8d1_jag_build_schedule((const uint8_t *)ctx, (int64_t)sizeof(ctx), (const uint8_t *)&po, (int64_t)sizeof(po),
                                (uint8_t *)pb, (int64_t)sizeof(*pb), (uint8_t *)&sched, (int64_t)sizeof(sched)) < 0 ||
        sched.n_steps < 0 || sched.n_steps > 16) {
        rt_jag_err(errcode, "ERR_INVALID_ARG", errbuf, errsz, "invalid jagged schedule");
        return false;
    }
    if (sched.need_ts_thr) {
        if (!js->ts_valid || js->ts_nb != op.NB || js->ts_div != op.ts_div) {
            rt_jag_ts_thresholds(op.NB, op.ts_div, js->ts_thr);
            js->ts_nb = op.NB;
            js->ts_div = op.ts_div;
            js->ts_valid = true;
        }
        memcpy(pb->attn.ts_thr, js->ts_thr, sizeof(pb->attn.ts_thr));
    }
    void *ptrs[9] = {&pb->map, &pb->attn, &pb->norm, &pb->norm_part,
                     &pb->red[0], &pb->red[1], &pb->red[2], &pb->red[3], &pb->pad};
    bool ok = true;
    for (int64_t si = 0; ok && si < sched.n_steps; ++si) {
        const RtJagStep *sp = &sched.steps[si];
        int poison = (int)((sp->f >> 16) & 1);
        if (sp->kind == 1) {
            if (st->cu.cuMemsetD32Async((CUdeviceptr)(uint64_t)sp->a, 0u, (size_t)(uint64_t)sp->b, st->cu.stream) !=
                CUDA_SUCCESS) {
                rt_jag_err(errcode, "ERR_CUDA", errbuf, errsz, "jagged gradient memset failed");
                ok = false;
            }
        } else {
            int pkind = (int)(sp->f & 255);
            int pmode = (int)((sp->f >> 8) & 255);
            if (pmode == 2) {
                pb->attn.dq = (uint64_t)sp->g;
            } else if (pmode == 3) {
                pb->attn.map = (uint64_t)ws + (uint64_t)po.map1_off;
                pb->attn.n_map = (int32_t)po.l1;
                pb->attn.dq = (uint64_t)sp->g;
            } else if (pmode == 4) {
                pb->attn.map = (uint64_t)ws + (uint64_t)po.map0_off;
                pb->attn.n_map = (int32_t)po.l0;
                pb->attn.o = (uint64_t)sp->g;
                pb->attn.dq = (uint64_t)sched.real_dq;
            } else if (pmode == 5) {
                pb->attn.map = (uint64_t)sp->g;
                pb->attn.n_map = (int32_t)po.l0;
            } else if (pmode == 6) {
                pb->attn.map = (uint64_t)sp->g;
                pb->attn.n_map = (int32_t)po.l1;
            }
            if (pkind >= 9 || (uint64_t)sp->a >= RT_JAG_NFN) {
                rt_jag_err(errcode, "ERR_INVALID_ARG", errbuf, errsz, "invalid jagged launch");
                if (poison) st->poisoned = true;
                return false;
            }
            void *args[1] = {ptrs[pkind]};
            CUresult r = st->cu.cuLaunchKernel(js->fns[sp->a], (unsigned)sp->b, (unsigned)sp->c, 1u,
                                               (unsigned)sp->d, 1u, 1u, (unsigned)sp->e, st->cu.stream, args, NULL);
            if (r != CUDA_SUCCESS) {
                rt_jag_err(errcode, "ERR_CUDA", errbuf, errsz, "jagged kernel %lld launch failed: %d",
                           (long long)sp->a, (int)r);
                ok = false;
            } else {
                st->cuda_launches++;
            }
        }
        if (!ok && poison) st->poisoned = true;
    }
    return ok;
}

static bool rt_jag_prepare(RtState *st, char **t, int nt, char *errcode, char *errbuf, size_t errsz) {
    RtJagState *js = rt_jag_ready(st, -1, errcode, errbuf, errsz);
    if (!js) return false;
    int64_t gs[2] = {0, 0};
    const uint8_t *t0 = (nt >= 1 && t[0]) ? (const uint8_t *)t[0] : (const uint8_t *)"";
    const uint8_t *t1 = (nt >= 2 && t[1]) ? (const uint8_t *)t[1] : (const uint8_t *)"";
    int64_t prc = c8d1_jag_parse_prepare(t0, (int64_t)strnlen((const char *)t0, 8u),
                                         t1, (int64_t)strnlen((const char *)t1, RT_MAX_LINE_BYTES + 1u), nt, (uint8_t *)gs, (int64_t)sizeof(gs));
    if (prc == 1) {
        for (int g = 1; g < RT_JAG_NGROUPS; ++g)
            if (!rt_jag_load(st, js, g, errcode, errbuf, errsz)) return false;
        return true;
    }
    if (prc == 2)
        return rt_jag_load(st, js, (int)gs[0], errcode, errbuf, errsz) &&
               rt_jag_load(st, js, (int)gs[1], errcode, errbuf, errsz);
    rt_jag_err(errcode, "ERR_PARSE", errbuf, errsz, "JAGGED_ATTN_PREPARE takes no args or f32|bf16 64|128");
    return false;
}

static int rt_cuda_jagged_try_dispatch(RtState *st, const char *verb, char **toks, int ntoks, char *payload,
                                       size_t payload_sz, char *errcode, char *errbuf, size_t errsz) {
    int64_t vspec[6] = {0};
    int na = ntoks - 3;
    int64_t vid = c8d1_jag_classify_verb((const uint8_t *)verb, (int64_t)strnlen(verb, 36u), na,
                                         (uint8_t *)vspec, (int64_t)sizeof(vspec));
    if (vid == 0) return 0;
    payload[0] = '\0';
    if (vid < 0) {
        rt_jag_err(errcode, "ERR_PARSE", errbuf, errsz, "%s: bad arg count", verb);
        return -1;
    }
    if (vid == 9) return rt_jag_prepare(st, toks + 3, na, errcode, errbuf, errsz) ? 1 : -1;
    if (vid == 10) {
        RtJagState *js = (RtJagState *)st->cu.jagged;
        int64_t st_out[2] = {0, 0};
        if (js)
            (void)c8d1_jag_info_stats((const uint8_t *)js->mod, (int64_t)sizeof(js->mod),
                                      (const uint8_t *)js->ws, (int64_t)sizeof(js->ws),
                                      js->n_ws, (uint8_t *)st_out, (int64_t)sizeof(st_out));
        snprintf(payload, payload_sz, "groups=%d ws_bytes=%zu ws_streams=%d retired=%d optin_smem=%d",
                 (int)st_out[0], (size_t)(uint64_t)st_out[1], js ? js->n_ws : 0,
                 js ? js->n_retired : 0, js ? js->optin_smem : 0);
        return 1;
    }
    return rt_jag_exec_verb(st, (int)vid, vspec, toks + 3, na, errcode, errbuf, errsz) ? 1 : -1;
}

#endif /* RT_JAG_GEN_ONLY */

#endif /* ALIEN_ML_RT_CUDA_JAGGED_ATTN_H */
