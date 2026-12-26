#ifndef ALIEN_ML_RT_CUDA_JAGGED_ATTN_H
#define ALIEN_ML_RT_CUDA_JAGGED_ATTN_H

/* -------------------------------------------------------------------------
 * Thin C11 CUDA driver wrapper for zero-padding jagged (cu_seqlens) FlashAttention-2 +
 * HSTU + LayerNorm + jagged/padded conversion kernels (PTX 7.0, sm_80+).
 *
 * Pure-CPU shared-memory calculators, module-group selection, kernel naming, workspace
 * growth/reclaim policy, option-key matching, aliasing verification, shape/RAB/LayerNorm
 * validation, deterministic partial-reduction sizing, tile-map planning, BF16 RNE pad-value
 * packing, parameter packing, and launch schedules live in freestanding Typed Alien-S
 * (ext/ml/kernels/rt_jagged_attn_leaves.aln, jag_as_*).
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
    RT_JAG_PTX_G5, RT_JAG_PTX_G6, RT_JAG_PTX_G7, RT_JAG_PTX_G8,
};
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

_Static_assert(sizeof(RtJagAttnParams) == 2280 && offsetof(RtJagAttnParams, pos_w) == 104 &&
                   offsetof(RtJagAttnParams, total_q) == 152 && offsetof(RtJagAttnParams, scale) == 200 &&
                   offsetof(RtJagAttnParams, ts_thr) == 224,
               "RtJagAttnParams must match JagAttnParams");
_Static_assert(sizeof(RtJagMapParams) == 64, "RtJagMapParams must match JagMapParams");
_Static_assert(sizeof(RtJagNormParams) == 120 && offsetof(RtJagNormParams, rows) == 96 &&
                   offsetof(RtJagNormParams, eps) == 112,
               "RtJagNormParams must match JagNormParams");
_Static_assert(sizeof(RtJagRedParams) == 32, "RtJagRedParams must match JagRedParams");
_Static_assert(sizeof(RtJagNormPartParams) == 144 && offsetof(RtJagNormPartParams, part_g) == 120 &&
                   offsetof(RtJagNormPartParams, n_chunks) == 136,
               "RtJagNormPartParams must match JagNormPartParams");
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
    int64_t kind, fn_slot, gx, gy, bx, smem;
    int64_t a0, a1, a2, a3;
} RtJagStep;

_Static_assert(sizeof(RtJagSlotDesc) == 40 && offsetof(RtJagSlotDesc, dtype) == 32,
               "RtJagSlotDesc must match JagSlot");
_Static_assert(sizeof(RtJagPlanReq) == 1200 && offsetof(RtJagPlanReq, num_sms) == 120 &&
                   offsetof(RtJagPlanReq, slots) == 160,
               "RtJagPlanReq must match JagReqHdr + 26*JagSlot");
_Static_assert(sizeof(RtJagPlanOut) == 320 && offsetof(RtJagPlanOut, group) == 64 &&
                   offsetof(RtJagPlanOut, ws_need) == 128 && offsetof(RtJagPlanOut, h_rab) == 168 &&
                   offsetof(RtJagPlanOut, norm_rows) == 224 && offsetof(RtJagPlanOut, pad_bits) == 312 &&
                   sizeof(RtJagStep) == 80,
               "RtJagPlanOut must match JagPlanOut");

#ifndef ALIEN_ML_HAVE_W2E_LEAVES
#error "rt_cuda_jagged_attn.h requires -DALIEN_ML_HAVE_W2E_LEAVES and rt_jagged_attn_leaves.o"
#endif
extern int64_t jag_as_fwd_smem(int64_t bf, int64_t dim, int64_t hstu);
extern int64_t jag_as_bwd_smem(int64_t bf, int64_t dim, int64_t hstu, int64_t ko);
extern int64_t jag_as_bwd5_smem(int64_t dim);
extern int64_t jag_as_group(int64_t bf, int64_t dim, int64_t bwd);
extern int64_t jag_as_align256(int64_t x);
extern int64_t jag_as_ws_alloc_size(int64_t need, int64_t cur_bytes);
extern int64_t jag_as_match_opt_key(const uint8_t *key, int64_t key_len, int64_t allowed);
extern int64_t jag_as_plan(const uint8_t *req, int64_t req_len, uint8_t *out, int64_t out_len);
extern int64_t jag_as_arch_ok(const uint8_t *s, int64_t s_len);
extern int64_t jag_as_kernel_spec(int64_t g, int64_t idx, int64_t optin, uint8_t *out, int64_t out_len,
                                  uint8_t *out_io, int64_t out_io_len);
extern int64_t jag_as_ws_step(const uint8_t *ws_streams, int64_t ws_streams_len, const uint8_t *ws_ptrs,
                              int64_t ws_ptrs_len, const uint8_t *ws_bytes, int64_t ws_bytes_len, uint8_t *io,
                              int64_t io_len);
extern int64_t jag_as_classify_verb(const uint8_t *v, int64_t v_len, int64_t na);
extern int64_t jag_as_parse_prepare(const uint8_t *dt, int64_t dt_len, int64_t dim);
extern int64_t jag_as_plan_err_idx(int64_t rc);
extern int64_t jag_as_build_steps(const uint8_t *req, int64_t req_len, const uint8_t *po, int64_t po_len,
                                  const uint8_t *extra, int64_t extra_len, int64_t ws, uint8_t *ap, int64_t ap_len,
                                  uint8_t *np, int64_t np_len, uint8_t *steps, int64_t steps_len);

static inline size_t rt_jag_align(size_t x) { return (size_t)(uint64_t)jag_as_align256((int64_t)x); }

static inline uint64_t rt_jag_f32_bits(double v) {
    float f = (float)v;
    uint32_t u = 0;
    memcpy(&u, &f, 4);
    return u;
}

typedef CUresult (*RtJagSetAttrFn)(CUfunction, int, int);

typedef struct {
    CUmodule mod[RT_JAG_NGROUPS];
    CUfunction fn[RT_JAG_NFN];
    RtJagSetAttrFn set_attr;
    int optin_smem, num_sms, norm_bwd_smem;
    struct {
        CUstream stream;
        CUdeviceptr ptr;
        size_t bytes;
        RtGraphUses uses;
    } ws[RT_JAG_MAX_WS];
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
            if (floor(log((double)mid) / div) >= (double)k) hi = mid;
            else lo = mid;
        }
        thr[k] = hi;
    }
}

/* Never unload modules or free device buffers while stream capture is active or stuck. */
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
    if (!st->is_cuda || !st->cu.loaded) {
        rt_jag_err(errcode, "ERR_NO_CUDA", errbuf, errsz, "jagged attention requires a CUDA session");
        return NULL;
    }
    if (st->cu.is_mock || !jag_as_arch_ok((const uint8_t *)st->sm_arch, (int64_t)strlen(st->sm_arch))) {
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
    if (st->cu.cuDeviceGetAttribute && st->cu.cuDeviceGetAttribute(&v, 97, st->cu.dev) == CUDA_SUCCESS &&
        v > js->optin_smem && js->set_attr)
        js->optin_smem = v;
    js->num_sms = 108;
    if (st->cu.cuDeviceGetAttribute && st->cu.cuDeviceGetAttribute(&v, 16, st->cu.dev) == CUDA_SUCCESS && v > 0 &&
        v < 4096)
        js->num_sms = v;
    st->cu.jagged = js;
    st->cu.jagged_teardown = rt_jag_teardown;
    return js;
}

static bool rt_jag_load(RtState *st, RtJagState *js, int g, char *errcode, char *errbuf, size_t errsz) {
    if (js->mod[g]) return true;
    if (st->cu.is_capturing) {
        rt_jag_err(errcode, "ERR_INVALID_ARG", errbuf, errsz,
                   "jagged attention kernels must be loaded before CGRAPH_BEGIN "
                   "(JAGGED_ATTN_PREPARE or one eager call)");
        return false;
    }
#ifndef ALIEN_ML_HAVE_GENERATED_PTX
    rt_jag_err(errcode, "ERR_NO_CUDA", errbuf, errsz, "jagged attention built without generated PTX overlay");
    return false;
#else
    char jit_log[2048] = {0}, name[48];
    CUjit_option opts[2] = {5, 6};
    void *vals[2] = {jit_log, (void *)(uintptr_t)sizeof(jit_log)};
    CUmodule mod = NULL;
    CUresult r = st->cu.cuModuleLoadDataEx(&mod, RT_JAG_PTX[g], 2, opts, vals);
    if (r != CUDA_SUCCESS || !mod) {
        jit_log[sizeof(jit_log) - 1] = '\0';
        rt_jag_err(errcode, "ERR_CUDA", errbuf, errsz, "jagged PTX group %d JIT failed: %d %.160s", g, r, jit_log);
        return false;
    }
    int64_t spec[2];
    for (int i = 0;; ++i) {
        int64_t sr = jag_as_kernel_spec(g, i, js->optin_smem, (uint8_t *)name, sizeof(name), (uint8_t *)spec,
                                        sizeof(spec));
        if (sr <= 0) break;
        int slot = (int)spec[0], smem = (int)spec[1];
        if (g == 0 && slot == 11) js->norm_bwd_smem = smem;
        if (st->cu.cuModuleGetFunction(&js->fn[slot], mod, name) != CUDA_SUCCESS || !js->fn[slot]) {
            rt_jag_err(errcode, "ERR_CUDA", errbuf, errsz, "cuModuleGetFunction(%s) failed", name);
            st->cu.cuModuleUnload(mod);
            return false;
        }
        if (smem > 48 * 1024 &&
            (smem > js->optin_smem || !js->set_attr || js->set_attr(js->fn[slot], 8, smem) != CUDA_SUCCESS)) {
            rt_jag_err(errcode, "ERR_UNSUPPORTED", errbuf, errsz, "%s needs %d bytes of shared memory (opt-in %d)",
                       name, smem, js->optin_smem);
            st->cu.cuModuleUnload(mod);
            return false;
        }
    }
    js->mod[g] = mod;
    return true;
#endif
}

static bool rt_jag_stream_live(const RtState *st, CUstream s) {
    const RtCudaStreamsState *ss = (const RtCudaStreamsState *)st->streams_state;
    if (!ss || s == st->cu.stream || s == ss->default_stream || rt_streams_is_comm(ss, s)) return true;
    for (int i = 1; i < RT_MAX_STREAMS; ++i)
        if (ss->stream_used[i] && ss->streams[i] == s) return true;
    return false;
}

/* Per-stream workspace lease with CUDA Graph capture retirement (never free graph-live buffers). */
static bool rt_jag_ws(RtState *st, RtJagState *js, size_t need, CUdeviceptr *out, char *errcode, char *errbuf,
                      size_t errsz) {
    if (js->n_retired > 0 && !st->cu.is_capturing) {
        for (int i = 0; i < js->n_retired;) {
            if (js->retired[i] && rt_cgraph_uses_live(st, js->retired_uses[i])) {
                ++i;
                continue;
            }
            if (js->retired[i]) rt_cuda_free_quiesced(st, js->retired[i]);
            js->retired[i] = js->retired[js->n_retired - 1];
            js->retired_uses[i] = js->retired_uses[js->n_retired - 1];
            js->n_retired--;
        }
    }
    uint64_t wst[RT_JAG_MAX_WS] = {0}, wpt[RT_JAG_MAX_WS] = {0}, wby[RT_JAG_MAX_WS] = {0};
    uint64_t slm = 0, glm = 0;
    for (int i = 0; i < js->n_ws; ++i) {
        wst[i] = (uint64_t)(uintptr_t)js->ws[i].stream;
        wpt[i] = (uint64_t)js->ws[i].ptr;
        wby[i] = (uint64_t)js->ws[i].bytes;
        if (rt_jag_stream_live(st, js->ws[i].stream)) slm |= (UINT64_C(1) << i);
        if (rt_cgraph_uses_live(st, js->ws[i].uses)) glm |= (UINT64_C(1) << i);
    }
    int64_t io[8] = {(int64_t)need,    (int64_t)(uintptr_t)st->cu.stream, st->cu.is_capturing, js->n_ws,
                     js->n_retired,    (int64_t)slm,                      (int64_t)glm,        0};
    int64_t act = jag_as_ws_step((const uint8_t *)wst, sizeof(wst), (const uint8_t *)wpt, sizeof(wpt),
                                 (const uint8_t *)wby, sizeof(wby), (uint8_t *)io, sizeof(io));
    if (act == 1) {
        rt_cgraph_note_use(st, &js->ws[io[0]].uses);
        *out = js->ws[io[0]].ptr;
        return true;
    }
    if (act < 0) {
        if (act == -1) {
            rt_jag_err(errcode, "ERR_INVALID_ARG", errbuf, errsz,
                       "jagged attention workspace must be sized before CGRAPH_BEGIN (run one eager call first)");
        } else if (act == -2) {
            rt_jag_err(errcode, "ERR_OOM", errbuf, errsz, "jagged attention used on too many streams (max %d)",
                       RT_JAG_MAX_WS);
        } else if (act == -3) {
            rt_jag_err(errcode, "ERR_OOM", errbuf, errsz, "jagged workspace retire list full");
        } else {
            rt_jag_err(errcode, "ERR_OOM", errbuf, errsz, "jagged workspace size overflow (%zu)", need);
        }
        return false;
    }
    if (act != 2 || io[0] < 0 || io[0] >= RT_JAG_MAX_WS) {
        rt_jag_err(errcode, "ERR_INTERNAL", errbuf, errsz, "jagged workspace plan failed");
        return false;
    }
    for (int i = 0; i < js->n_ws; ++i) {
        uint64_t b = UINT64_C(1) << i;
        if ((uint64_t)io[6] & b) {
            if (js->n_retired >= RT_JAG_MAX_RETIRED) continue;
            js->retired_uses[js->n_retired] = js->ws[i].uses;
            js->retired[js->n_retired++] = js->ws[i].ptr;
        } else if ((uint64_t)io[5] & b) {
            rt_cuda_free_quiesced(st, js->ws[i].ptr);
        } else {
            continue;
        }
        js->ws[i].ptr = 0;
        js->ws[i].bytes = 0;
        js->ws[i].uses = (RtGraphUses){0, 0};
    }
    int e = (int)io[0];
    if (io[4] > js->n_ws && io[4] <= RT_JAG_MAX_WS) js->n_ws = (int)io[4];
    if (io[2] >= 0) {
        if (js->n_retired >= RT_JAG_MAX_RETIRED) {
            rt_jag_err(errcode, "ERR_OOM", errbuf, errsz, "jagged workspace retire list full");
            return false;
        }
        js->retired_uses[js->n_retired] = js->ws[e].uses;
        js->retired[js->n_retired++] = js->ws[e].ptr;
        js->ws[e].ptr = 0;
        js->ws[e].uses = (RtGraphUses){0, 0};
    } else if (io[3] >= 0) {
        if (rt_cuda_sync_quiesced(st) != CUDA_SUCCESS) {
            rt_jag_err(errcode, "ERR_CUDA", errbuf, errsz, "jagged workspace sync failed");
            return false;
        }
        rt_cuda_free_quiesced(st, js->ws[e].ptr);
        js->ws[e].ptr = 0;
        js->ws[e].uses = (RtGraphUses){0, 0};
    } else if (!js->ws[e].ptr) {
        js->ws[e].stream = st->cu.stream;
        js->ws[e].bytes = 0;
        js->ws[e].uses = (RtGraphUses){0, 0};
    }
    size_t alloc = (size_t)(uint64_t)io[1];
    CUdeviceptr p = 0;
    if ((st->cu.cuMemAlloc_v2(&p, alloc) != CUDA_SUCCESS || !p) &&
        (st->cu.cuMemAlloc_v2(&p, (alloc = need)) != CUDA_SUCCESS || !p)) {
        js->ws[e].bytes = 0;
        rt_jag_err(errcode, "ERR_OOM", errbuf, errsz, "jagged workspace cuMemAlloc(%zu) failed", need);
        return false;
    }
    js->ws[e].ptr = p;
    js->ws[e].bytes = alloc;
    *out = p;
    return true;
}

static bool rt_jag_launch(RtState *st, CUfunction fn, unsigned gx, unsigned gy, unsigned bx, unsigned smem,
                          void *params, const char *what, char *errcode, char *errbuf, size_t errsz) {
    void *args[1] = {params};
    CUresult r = st->cu.cuLaunchKernel(fn, gx, gy, 1, bx, 1, 1, smem, st->cu.stream, args, NULL);
    if (r != CUDA_SUCCESS) {
        rt_jag_err(errcode, "ERR_CUDA", errbuf, errsz, "%s launch failed: %d", what, r);
        return false;
    }
    st->cuda_launches++;
    return true;
}

/* ---------------------------------------------------------------------------
 * Thin argument helpers and Alien-S planner bridge
 * ------------------------------------------------------------------------- */
typedef struct {
    uint64_t h;
    RtSlot *s;
} RtJagRef;

static bool rt_jag_ref(RtState *st, const char *tok, bool optional, const char *role, RtJagRef *out, char *errcode,
                       char *errbuf, size_t errsz) {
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

enum {
    RJ_POS_W, RJ_TS_W, RJ_TS, RJ_TS_Q, RJ_DPOS_W, RJ_DTS_W, RJ_U, RJ_Y, RJ_MEAN, RJ_RSTD, RJ_GAMMA, RJ_BETA,
    RJ_ATTN, RJ_DY, RJ_DU, RJ_DGAMMA, RJ_DBETA, RJ_NREF
};
#define RT_JAG_BIT(k) (1u << (k))

typedef struct {
    RtJagRef r[RJ_NREF];
    int P, NB;
    double ts_div, eps;
    bool has_P, has_NB, has_eps, has_div;
} RtJagOpts;

static bool rt_jag_opts(RtState *st, char **toks, int from, int ntoks, unsigned allowed, RtJagOpts *o, char *errcode,
                        char *errbuf, size_t errsz) {
    memset(o, 0, sizeof(*o));
    o->ts_div = 0.301;
    o->eps = 1e-5;
    for (int i = from; i < ntoks; ++i) {
        char *eq = strchr(toks[i], '=');
        if (!eq || eq == toks[i]) {
            rt_jag_err(errcode, "ERR_PARSE", errbuf, errsz, "expected key=value, got '%.32s'", toks[i]);
            return false;
        }
        int64_t kid = jag_as_match_opt_key((const uint8_t *)toks[i], (int64_t)(eq - toks[i]), (int64_t)allowed);
        if (kid >= 0 && kid < RJ_NREF) {
            if (o->r[kid].h) {
                rt_jag_err(errcode, "ERR_PARSE", errbuf, errsz, "duplicate key '%.32s'", toks[i]);
                return false;
            }
            if (!rt_jag_ref(st, eq + 1, true, "option", &o->r[kid], errcode, errbuf, errsz)) return false;
            continue;
        }
        double v = 0.0;
        bool okv = rt_jag_parse_f(eq + 1, &v);
        if (kid == 17 && okv && v == floor(v) && !o->has_P) {
            o->P = (int)fmax(fmin(v, 1e9), -1.0);
            o->has_P = true;
        } else if (kid == 18 && okv && v == floor(v) && !o->has_NB) {
            o->NB = (int)fmax(fmin(v, 1e9), -1.0);
            o->has_NB = true;
        } else if (kid == 19 && okv && !o->has_div) {
            o->ts_div = v;
            o->has_div = true;
        } else if (kid == 20 && okv && !o->has_eps) {
            o->eps = v;
            o->has_eps = true;
        } else {
            rt_jag_err(errcode, "ERR_PARSE", errbuf, errsz, "unknown, duplicate or invalid option '%.40s'", toks[i]);
            return false;
        }
    }
    return true;
}

static void rt_jag_req_init(RtJagPlanReq *req, int verb, const RtJagState *js) {
    memset(req, 0, sizeof(*req));
    req->verb = verb;
    req->num_sms = js ? js->num_sms : 0;
    req->norm_bwd_smem = (js && js->mod[0]) ? js->norm_bwd_smem : -1;
    for (int i = 0; i < 26; ++i) req->slots[i].dtype = -1;
}

static void rt_jag_pack_slot(RtJagPlanReq *req, int idx, const RtSlot *s) {
    if (!s) return;
    req->slots[idx] = (RtJagSlotDesc){
        (uint64_t)(uintptr_t)s, (uint64_t)s->dev_ptr, (uint64_t)s->nbytes, (int64_t)s->numel, (int64_t)s->dtype};
}

static bool rt_jag_run_plan(const RtJagPlanReq *req, RtJagPlanOut *out, char *errcode, char *errbuf, size_t errsz) {
    memset(out, 0, sizeof(*out));
    int64_t rc = jag_as_plan((const uint8_t *)req, (int64_t)sizeof(*req), (uint8_t *)out, (int64_t)sizeof(*out));
    if (rc == 0) return true;
    static const char *const k_msg[7] = {
        "invalid jagged attention arguments",
        "jagged attention output aliases an input",
        "jagged attention outputs alias each other",
        "jagged workspace size overflow",
        "N too large for the dgamma/dbeta reduction",
        "i32 pad value out of range",
        "nonzero pad only supported for f32/bf16/i32",
    };
    rt_jag_err(errcode, "ERR_INVALID_ARG", errbuf, errsz, "%s (code %lld)", k_msg[jag_as_plan_err_idx(rc)],
               (long long)rc);
    return false;
}

static RtJagState *rt_jag_ready(RtState *st, int g, char *errcode, char *errbuf, size_t errsz) {
    RtJagState *js = rt_jag_state(st, errcode, errbuf, errsz);
    if (!js || !rt_jag_load(st, js, 0, errcode, errbuf, errsz)) return NULL;
    if (g >= 0 && !rt_jag_load(st, js, g, errcode, errbuf, errsz)) return NULL;
    return js;
}

static bool rt_jag_maps(RtState *st, RtJagState *js, const RtJagPlanOut *po, RtSlot *cu_q, RtSlot *cu_k, int causal,
                        CUdeviceptr *ws_out, char *errcode, char *errbuf, size_t errsz) {
    CUdeviceptr ws = 0;
    if (!rt_jag_ws(st, js, (size_t)(uint64_t)po->ws_need, &ws, errcode, errbuf, errsz)) return false;
    *ws_out = ws;
    if (po->l0 == 0 && (po->nmaps == 1 || po->l1 == 0)) return true;
    RtJagMapParams mp = {
        cu_q->dev_ptr,
        cu_k->dev_ptr,
        ws + (uint64_t)po->map0_off,
        po->nmaps > 1 ? ws + (uint64_t)po->map1_off : ws + (uint64_t)po->map0_off,
        (int32_t)po->nb,
        (int32_t)po->total_q,
        (int32_t)po->total_k,
        (causal & 1) | (st->deterministic ? 2 : 0),
        0,
        (int32_t)po->mode1,
        (int32_t)po->l0,
        (int32_t)(po->nmaps > 1 ? po->l1 : po->l0),
    };
    return rt_jag_launch(st, js->fn[0], (unsigned)po->nmaps, 1, 1024, 0, &mp, "JAGGED tile map", errcode, errbuf,
                         errsz);
}

/* Executes the ordered launch/memset/workspace schedule produced by jag_as_build_steps. */
static bool rt_jag_exec_steps(RtState *st, RtJagState *js, const RtJagPlanReq *req, const RtJagPlanOut *po,
                              const int64_t extra[9], CUdeviceptr ws, bool has_ts, int NB, double ts_div,
                              bool poison_on_fail, char *errcode, char *errbuf, size_t errsz) {
    RtJagAttnParams *ap = (RtJagAttnParams *)calloc(1, sizeof(*ap));
    if (!ap) {
        rt_jag_err(errcode, "ERR_OOM", errbuf, errsz, "params alloc failed");
        return false;
    }
    RtJagNormPartParams pp;
    RtJagStep steps[16];
    int64_t nst = jag_as_build_steps((const uint8_t *)req, sizeof(*req), (const uint8_t *)po, sizeof(*po),
                                     (const uint8_t *)extra, 72, (int64_t)ws, (uint8_t *)ap, sizeof(*ap),
                                     (uint8_t *)&pp, sizeof(pp), (uint8_t *)steps, sizeof(steps));
    if (nst < 0) {
        rt_jag_err(errcode, "ERR_INTERNAL", errbuf, errsz, "jagged attention step plan failed");
        free(ap);
        return false;
    }
    if (has_ts) {
        if (!js->ts_valid || js->ts_nb != NB || js->ts_div != ts_div) {
            rt_jag_ts_thresholds(NB, ts_div, js->ts_thr);
            js->ts_nb = NB;
            js->ts_div = ts_div;
            js->ts_valid = true;
        }
        memcpy(ap->ts_thr, js->ts_thr, sizeof(ap->ts_thr));
    }
    static const char *const k_jag_lbl[17] = {
        "FLASH_ATTN_VARLEN_BWD delta",       "FLASH_ATTN_VARLEN_BWD delta+zero",
        "FLASH_ATTN_VARLEN_BWD dQ conv",     "JAGGED layernorm fwd",
        "JAGGED layernorm bwd",              "JAGGED layernorm bwd det part",
        "FLASH_ATTN_VARLEN_FWD",             "HSTU_ATTN_FWD",
        "FLASH_ATTN_VARLEN_BWD dQ",          "FLASH_ATTN_VARLEN_BWD dK/dV",
        "HSTU_ATTN_BWD dQ",                  "HSTU_ATTN_BWD dK/dV",
        "FLASH_ATTN_VARLEN_BWD 5-GEMM",      "JAGGED layernorm bwd det reduce g",
        "JAGGED layernorm bwd det reduce b", "HSTU_ATTN_BWD dpos_w det reduce",
        "HSTU_ATTN_BWD dts_w det reduce",
    };
    static const uint8_t k_slot_lbl[RT_JAG_NFN] = {
        0, 0, 0, 0, 0, 1,  1,  2,  2,  3,  3,  4,  4,  5,  5,  13,
        0, 0, 0, 0, 0, 0,  6,  6,  6,  6,  7,  7,  7,  7,  8,  8,
        8, 8, 9, 9, 9, 9, 10, 10, 10, 10, 11, 11, 11, 11, 12, 12,
    };
    static const char *const k_jag_ms[3] = {
        "jagged gradient memset failed",
        "jagged det pos partial memset failed",
        "jagged det ts partial memset failed",
    };
    bool ok = true;
    CUdeviceptr det_ws = 0;
    for (int64_t i = 0; ok && i < nst; ++i) {
        const RtJagStep *s = &steps[i];
        if (s->kind == 1) {
            if (s->a0 || s->a1) {
                ap->map = (uint64_t)s->a0;
                ap->n_map = (int32_t)s->a1;
            }
            if (s->a2) ap->dq = (uint64_t)s->a2;
            if (s->a3) ap->o = (uint64_t)s->a3;
            const char *lbl = (uint64_t)s->fn_slot < RT_JAG_NFN ? k_jag_lbl[k_slot_lbl[s->fn_slot]] : "JAGGED attn";
            ok = rt_jag_launch(st, js->fn[s->fn_slot], (unsigned)s->gx, (unsigned)s->gy, (unsigned)s->bx,
                               (unsigned)s->smem, ap, lbl, errcode, errbuf, errsz);
        } else if (s->kind == 2 || s->kind == 3) {
            void *prm = s->kind == 2 ? (void *)&pp.np : (void *)&pp;
            const char *lbl =
                (uint64_t)s->fn_slot < RT_JAG_NFN ? k_jag_lbl[k_slot_lbl[s->fn_slot]] : "JAGGED layernorm";
            ok = rt_jag_launch(st, js->fn[s->fn_slot], (unsigned)s->gx, (unsigned)s->gy, (unsigned)s->bx,
                               (unsigned)s->smem, prm, lbl, errcode, errbuf, errsz);
        } else if (s->kind == 4 || s->kind == 7) {
            RtJagRedParams rp = {
                (s->kind == 7 ? det_ws : 0) + (uint64_t)s->a0,
                (uint64_t)s->a1,
                (int32_t)s->a2,
                (int32_t)(s->a2 >> 32),
                (int32_t)s->a3,
                (int32_t)(s->a3 >> 32),
            };
            const char *lbl = k_jag_lbl[13u + ((uint64_t)s->smem < 4u ? (unsigned)s->smem : 0u)];
            ok = rt_jag_launch(st, js->fn[s->fn_slot], (unsigned)s->gx, (unsigned)s->gy, (unsigned)s->bx, 0, &rp, lbl,
                               errcode, errbuf, errsz);
        } else if (s->kind == 5) {
            if (st->cu.cuMemsetD32Async((CUdeviceptr)s->a0, 0u, (size_t)s->a1, st->cu.stream) != CUDA_SUCCESS) {
                rt_jag_err(errcode, "ERR_CUDA", errbuf, errsz, "%s",
                           k_jag_ms[(uint64_t)s->a2 < 3u ? (unsigned)s->a2 : 0u]);
                ok = false;
            }
        } else if (s->kind == 6) {
            ok = rt_jag_ws(st, js, (size_t)(uint64_t)s->a0, &det_ws, errcode, errbuf, errsz);
            if (ok) {
                if (s->a1 >= 0) pp.part_g = det_ws + (uint64_t)s->a1;
                if (s->a2 >= 0) pp.part_b = det_ws + (uint64_t)s->a2;
            }
        }
    }
    if (!ok && poison_on_fail) st->poisoned = true;
    free(ap);
    return ok;
}

/* ---------------------------------------------------------------------------
 * Thin verb wrappers (all validation/sizing/planning delegated to jag_as_plan)
 * ------------------------------------------------------------------------- */
static bool rt_jag_attn(RtState *st, int verb, char **t, int nt, char *errcode, char *errbuf, size_t errsz) {
    static const char *const k_fa_fwd_nm[7] = {"q", "k", "v", "cu_seqlens_q", "cu_seqlens_k", "out", "lse"};
    static const char *const k_fa_bwd_nm[11] = {
        "q", "k", "v", "out", "dout", "lse", "cu_seqlens_q", "cu_seqlens_k", "dq", "dk", "dv"};
    static const char *const k_hstu_fwd_nm[5] = {"q", "k", "v", "cu_seqlens", "out"};
    static const char *const k_hstu_bwd_nm[8] = {"q", "k", "v", "cu_seqlens", "dout", "dq", "dk", "dv"};
    static const char *const k_scalar_msg[4] = {
        "FLASH_ATTN_VARLEN_FWD expects ... Hq Hkv D scale causal(0|1)",
        "FLASH_ATTN_VARLEN_BWD expects ... Hq Hkv D scale causal(0|1)",
        "HSTU_ATTN_FWD expects q k v cu out H D alpha inv_n causal [k=v...]",
        "HSTU_ATTN_BWD expects q k v cu dout dq dk dv H D alpha inv_n causal [k=v...]",
    };
    const char *const *nm =
        verb == 1 ? k_fa_fwd_nm : verb == 2 ? k_fa_bwd_nm : verb == 3 ? k_hstu_fwd_nm : k_hstu_bwd_nm;
    bool is_hstu = verb >= 3, is_bwd = (verb == 2 || verb == 4);
    int nref = verb == 1 ? 7 : verb == 2 ? 11 : verb == 3 ? 5 : 8;
    RtJagRef r[11];
    for (int i = 0; i < nref; ++i)
        if (!rt_jag_ref(st, t[i], verb == 1 && i == 6, nm[i], &r[i], errcode, errbuf, errsz)) return false;
    int Hq = 0, Hkv = 0, D = 0, causal = 0;
    double sc = 0.0, inv_n = 0.0;
    bool pok = is_hstu
                   ? (rt_parse_int(t[nref], &Hq) && rt_parse_int(t[nref + 1], &D) && rt_jag_parse_f(t[nref + 2], &sc) &&
                      rt_jag_parse_f(t[nref + 3], &inv_n) && rt_parse_int(t[nref + 4], &causal) &&
                      (causal == 0 || causal == 1))
                   : (rt_parse_int(t[nref], &Hq) && rt_parse_int(t[nref + 1], &Hkv) &&
                      rt_parse_int(t[nref + 2], &D) && rt_jag_parse_f(t[nref + 3], &sc) &&
                      rt_parse_int(t[nref + 4], &causal) && (causal == 0 || causal == 1));
    if (!pok) {
        rt_jag_err(errcode, "ERR_PARSE", errbuf, errsz, "%s", k_scalar_msg[verb - 1]);
        return false;
    }
    RtJagOpts op;
    memset(&op, 0, sizeof(op));
    op.ts_div = 0.301;
    op.eps = 1e-5;
    if (is_hstu) {
        unsigned al = is_bwd ? (RT_JAG_BIT(RJ_POS_W) | RT_JAG_BIT(RJ_TS_W) | RT_JAG_BIT(RJ_TS) | RT_JAG_BIT(RJ_TS_Q) |
                                RT_JAG_BIT(RJ_DPOS_W) | RT_JAG_BIT(RJ_DTS_W) | RT_JAG_BIT(RJ_U) | RT_JAG_BIT(RJ_MEAN) |
                                RT_JAG_BIT(RJ_RSTD) | RT_JAG_BIT(RJ_GAMMA) | RT_JAG_BIT(RJ_BETA) |
                                RT_JAG_BIT(RJ_ATTN) | RT_JAG_BIT(RJ_DY) | RT_JAG_BIT(RJ_DU) | RT_JAG_BIT(RJ_DGAMMA) |
                                RT_JAG_BIT(RJ_DBETA))
                             : (RT_JAG_BIT(RJ_POS_W) | RT_JAG_BIT(RJ_TS_W) | RT_JAG_BIT(RJ_TS) | RT_JAG_BIT(RJ_TS_Q) |
                                RT_JAG_BIT(RJ_U) | RT_JAG_BIT(RJ_Y) | RT_JAG_BIT(RJ_MEAN) | RT_JAG_BIT(RJ_RSTD) |
                                RT_JAG_BIT(RJ_GAMMA) | RT_JAG_BIT(RJ_BETA));
        if (!rt_jag_opts(st, t, nref + 5, nt, al, &op, errcode, errbuf, errsz)) return false;
    }
    RtJagPlanReq req;
    RtJagPlanOut po;
    rt_jag_req_init(&req, verb, (const RtJagState *)st->cu.jagged);
    for (int i = 0; i < nref; ++i) rt_jag_pack_slot(&req, i, r[i].s);
    if (is_hstu) {
        for (int i = 0; i < RJ_NREF; ++i) rt_jag_pack_slot(&req, nref + i, op.r[i].s);
        req.d[0] = Hq;
        req.d[1] = D;
        req.d[2] = causal;
        req.d[3] = fabs(sc) < 1e30;
        req.d[4] = fabs(inv_n) < 1e30;
        req.d[5] = op.P;
        req.d[6] = op.has_P;
        req.d[7] = op.NB;
        req.d[8] = op.has_NB;
        req.d[9] = op.ts_div >= 0.01 && op.ts_div <= 100.0;
        if (is_bwd) {
            req.d[10] = st->deterministic;
        } else {
            req.d[10] = op.eps > 0.0 && op.eps < 1.0;
            req.d[11] = op.has_eps;
        }
    } else {
        req.d[0] = Hq;
        req.d[1] = Hkv;
        req.d[2] = D;
        req.d[3] = causal;
        req.d[4] = sc > 0.0 && sc * 1.4426950408889634 < 1e30;
        if (is_bwd) req.d[5] = st->deterministic;
    }
    if (!rt_jag_run_plan(&req, &po, errcode, errbuf, errsz)) return false;
    RtJagState *js = rt_jag_ready(st, (int)po.group, errcode, errbuf, errsz);
    if (!js) return false;
    if (verb == 4 && req.norm_bwd_smem < 0) {
        req.num_sms = js->num_sms;
        req.norm_bwd_smem = js->norm_bwd_smem;
        if (!rt_jag_run_plan(&req, &po, errcode, errbuf, errsz)) return false;
    }
    CUdeviceptr ws = 0;
    RtSlot *cuq = r[verb == 2 ? 6 : 3].s;
    RtSlot *cuk = r[verb == 2 ? 7 : verb == 1 ? 4 : 3].s;
    if (!rt_jag_maps(st, js, &po, cuq, cuk, causal, &ws, errcode, errbuf, errsz)) return false;
    uint64_t ts_scale_bits = op.r[RJ_TS_W].s ? rt_jag_f32_bits(0.6931471805599453 / op.ts_div) : 0;
    int64_t extra[9] = {
        (int64_t)rt_jag_f32_bits(sc),
        (int64_t)rt_jag_f32_bits(sc * 1.4426950408889634),
        (int64_t)rt_jag_f32_bits(sc),
        (int64_t)rt_jag_f32_bits(inv_n),
        (int64_t)ts_scale_bits,
        (int64_t)rt_jag_f32_bits(op.eps),
        op.P,
        op.NB,
        st->deterministic,
    };
    return rt_jag_exec_steps(st, js, &req, &po, extra, ws, is_hstu && op.r[RJ_TS_W].s != NULL, op.NB, op.ts_div, true,
                             errcode, errbuf, errsz);
}

static bool rt_jag_ln(RtState *st, bool bwd, char **t, int nt, char *errcode, char *errbuf, size_t errsz) {
    RtJagRef a, b, c, mean, rstd;
    RtJagOpts op;
    RtJagPlanReq req;
    RtJagPlanOut po;
    int N = 0;
    double eps = 0.0;
    if (!bwd) {
        if (!rt_jag_ref(st, t[0], false, "x", &a, errcode, errbuf, errsz) ||
            !rt_jag_ref(st, t[1], false, "y", &b, errcode, errbuf, errsz))
            return false;
        if (!rt_parse_int(t[2], &N) || !rt_jag_parse_f(t[3], &eps)) {
            rt_jag_err(errcode, "ERR_PARSE", errbuf, errsz, "JAGGED_LAYERNORM_FWD expects x y N eps [k=v...]");
            return false;
        }
        unsigned al = RT_JAG_BIT(RJ_GAMMA) | RT_JAG_BIT(RJ_BETA) | RT_JAG_BIT(RJ_MEAN) | RT_JAG_BIT(RJ_RSTD) |
                      RT_JAG_BIT(RJ_U);
        if (!rt_jag_opts(st, t, 4, nt, al, &op, errcode, errbuf, errsz)) return false;
        rt_jag_req_init(&req, 5, (const RtJagState *)st->cu.jagged);
        RtSlot *ss[7] = {a.s, b.s, op.r[RJ_U].s, op.r[RJ_GAMMA].s, op.r[RJ_BETA].s, op.r[RJ_MEAN].s, op.r[RJ_RSTD].s};
        for (int i = 0; i < 7; ++i) rt_jag_pack_slot(&req, i, ss[i]);
        req.d[0] = N;
        req.d[1] = eps > 0.0 && eps < 1.0;
        req.d[2] = op.has_eps;
        if (!rt_jag_run_plan(&req, &po, errcode, errbuf, errsz)) return false;
        RtJagState *js = rt_jag_ready(st, -1, errcode, errbuf, errsz);
        int64_t ex[9] = {0, 0, 0, 0, 0, (int64_t)rt_jag_f32_bits(eps), 0, 0, 0};
        return js && rt_jag_exec_steps(st, js, &req, &po, ex, 0, false, 0, 0.301, false, errcode, errbuf, errsz);
    }
    if (!rt_jag_ref(st, t[0], false, "x", &a, errcode, errbuf, errsz) ||
        !rt_jag_ref(st, t[1], false, "dy", &b, errcode, errbuf, errsz) ||
        !rt_jag_ref(st, t[2], false, "dx", &c, errcode, errbuf, errsz))
        return false;
    if (!rt_parse_int(t[3], &N)) {
        rt_jag_err(errcode, "ERR_PARSE", errbuf, errsz, "JAGGED_LAYERNORM_BWD expects x dy dx N mean rstd [k=v...]");
        return false;
    }
    if (!rt_jag_ref(st, t[4], false, "mean", &mean, errcode, errbuf, errsz) ||
        !rt_jag_ref(st, t[5], false, "rstd", &rstd, errcode, errbuf, errsz))
        return false;
    unsigned al = RT_JAG_BIT(RJ_GAMMA) | RT_JAG_BIT(RJ_BETA) | RT_JAG_BIT(RJ_DGAMMA) | RT_JAG_BIT(RJ_DBETA) |
                  RT_JAG_BIT(RJ_U) | RT_JAG_BIT(RJ_DU);
    if (!rt_jag_opts(st, t, 6, nt, al, &op, errcode, errbuf, errsz)) return false;
    RtJagState *js = rt_jag_ready(st, -1, errcode, errbuf, errsz);
    if (!js) return false;
    rt_jag_req_init(&req, 6, js);
    RtSlot *ss[11] = {a.s,           b.s,           c.s,          mean.s,           rstd.s,          op.r[RJ_U].s,
                      op.r[RJ_DU].s, op.r[RJ_GAMMA].s, op.r[RJ_BETA].s, op.r[RJ_DGAMMA].s, op.r[RJ_DBETA].s};
    for (int i = 0; i < 11; ++i) rt_jag_pack_slot(&req, i, ss[i]);
    req.d[0] = N;
    req.d[1] = st->deterministic;
    if (!rt_jag_run_plan(&req, &po, errcode, errbuf, errsz)) return false;
    int64_t ex[9] = {0, 0, 0, 0, 0, 0, 0, 0, st->deterministic};
    return rt_jag_exec_steps(st, js, &req, &po, ex, 0, false, 0, 0.301, op.r[RJ_DGAMMA].s || op.r[RJ_DBETA].s, errcode,
                             errbuf, errsz);
}

static bool rt_jag_pad(RtState *st, bool to_padded, char **t, int nt, char *errcode, char *errbuf, size_t errsz) {
    RtJagRef a, cu, b;
    int max_len = 0, F = 0;
    double pad = 0.0;
    if (!rt_jag_ref(st, t[0], false, to_padded ? "values" : "padded", &a, errcode, errbuf, errsz) ||
        !rt_jag_ref(st, t[1], false, "cu_seqlens", &cu, errcode, errbuf, errsz) ||
        !rt_jag_ref(st, t[2], false, to_padded ? "padded" : "values", &b, errcode, errbuf, errsz))
        return false;
    if (!rt_parse_int(t[3], &max_len) || !rt_parse_int(t[4], &F) ||
        (nt == 6 && (!to_padded || strncmp(t[5], "pad=", 4) != 0 || !rt_jag_parse_f(t[5] + 4, &pad)))) {
        rt_jag_err(errcode, "ERR_PARSE", errbuf, errsz, "%s expects src cu dst max_len F%s",
                   to_padded ? "JAGGED_TO_PADDED" : "PADDED_TO_JAGGED", to_padded ? " [pad=v]" : "");
        return false;
    }
    RtJagPlanReq req;
    RtJagPlanOut po;
    rt_jag_req_init(&req, to_padded ? 7 : 8, (const RtJagState *)st->cu.jagged);
    rt_jag_pack_slot(&req, 0, a.s);
    rt_jag_pack_slot(&req, 1, cu.s);
    rt_jag_pack_slot(&req, 2, b.s);
    req.d[0] = max_len;
    req.d[1] = F;
    bool i32_ok = pad >= -2147483648.0 && pad <= 2147483647.0;
    req.pad_f32_bits = (int64_t)rt_jag_f32_bits(pad);
    req.pad_i32 = i32_ok ? (int64_t)(int32_t)pad : 0;
    req.pad_flags = (i32_ok ? 1 : 0) | (pad == 0.0 ? 2 : 0);
    if (!rt_jag_run_plan(&req, &po, errcode, errbuf, errsz)) return false;
    RtJagState *js = rt_jag_ready(st, -1, errcode, errbuf, errsz);
    if (!js) return false;
    if (req.num_sms <= 0) {
        req.num_sms = js->num_sms;
        if (!rt_jag_run_plan(&req, &po, errcode, errbuf, errsz)) return false;
    }
    if (po.pad_n == 0 || po.nb == 0) return true;
    RtJagPadParams p = {
        (to_padded ? a.s : b.s)->dev_ptr,
        cu.s->dev_ptr,
        (to_padded ? b.s : a.s)->dev_ptr,
        po.pad_vpr,
        (int32_t)po.nb,
        (int32_t)po.total_q,
        max_len,
        (int32_t)(uint32_t)po.pad_bits,
    };
    return rt_jag_launch(st, js->fn[(to_padded ? 16 : 19) + po.pad_vi], (unsigned)po.pad_blocks, 1, 256, 0, &p,
                         to_padded ? "JAGGED_TO_PADDED" : "PADDED_TO_JAGGED", errcode, errbuf, errsz);
}

static bool rt_jag_prepare(RtState *st, char **t, int nt, char *errcode, char *errbuf, size_t errsz) {
    RtJagState *js = rt_jag_ready(st, -1, errcode, errbuf, errsz);
    if (!js) return false;
    if (nt == 0) {
        for (int g = 1; g < RT_JAG_NGROUPS; ++g)
            if (!rt_jag_load(st, js, g, errcode, errbuf, errsz)) return false;
        return true;
    }
    int D = 0;
    int64_t gs = (nt == 2 && rt_parse_int(t[1], &D))
                     ? jag_as_parse_prepare((const uint8_t *)t[0], (int64_t)strlen(t[0]), D)
                     : -1;
    if (gs < 0) {
        rt_jag_err(errcode, "ERR_PARSE", errbuf, errsz, "JAGGED_ATTN_PREPARE takes no args or f32|bf16 64|128");
        return false;
    }
    return rt_jag_load(st, js, (int)(gs & 255), errcode, errbuf, errsz) &&
           rt_jag_load(st, js, (int)(gs >> 8), errcode, errbuf, errsz);
}

static int rt_cuda_jagged_try_dispatch(RtState *st, const char *verb, char **toks, int ntoks, char *payload,
                                       size_t payload_sz, char *errcode, char *errbuf, size_t errsz) {
    int na = ntoks - 3;
    int64_t vid = jag_as_classify_verb((const uint8_t *)verb, (int64_t)strlen(verb), na);
    if (vid == 0) return 0;
    payload[0] = '\0';
    if (vid < 0) {
        static const char *const k_argc_msg[8] = {
            "FLASH_ATTN_VARLEN_FWD expects 12 args",
            "FLASH_ATTN_VARLEN_BWD expects 16 args",
            "HSTU_ATTN_FWD expects >= 10 args",
            "HSTU_ATTN_BWD expects >= 13 args",
            "JAGGED_LAYERNORM_FWD: too few arguments",
            "JAGGED_LAYERNORM_BWD: too few arguments",
            "JAGGED_TO_PADDED: bad arg count",
            "PADDED_TO_JAGGED: bad arg count",
        };
        int64_t idx = -vid - 1;
        rt_jag_err(errcode, "ERR_PARSE", errbuf, errsz, "%s",
                   (idx >= 0 && idx < 8) ? k_argc_msg[idx] : "bad arg count");
        return -1;
    }
    char **a = toks + 3;
    if (vid == 10) {
        RtJagState *js = (RtJagState *)st->cu.jagged;
        int loaded = 0;
        size_t ws_tot = 0;
        for (int g = 0; js && g < RT_JAG_NGROUPS; ++g) loaded += js->mod[g] ? 1 : 0;
        for (int i = 0; js && i < js->n_ws; ++i) ws_tot += js->ws[i].bytes;
        snprintf(payload, payload_sz, "groups=%d ws_bytes=%zu ws_streams=%d retired=%d optin_smem=%d", loaded, ws_tot,
                 js ? js->n_ws : 0, js ? js->n_retired : 0, js ? js->optin_smem : 0);
        return 1;
    }
    bool ok = vid <= 4 ? rt_jag_attn(st, (int)vid, a, na, errcode, errbuf, errsz)
            : vid <= 6 ? rt_jag_ln(st, vid == 6, a, na, errcode, errbuf, errsz)
            : vid <= 8 ? rt_jag_pad(st, vid == 7, a, na, errcode, errbuf, errsz)
                       : rt_jag_prepare(st, a, na, errcode, errbuf, errsz);
    return ok ? 1 : -1;
}

#endif /* RT_JAG_GEN_ONLY */

#endif /* ALIEN_ML_RT_CUDA_JAGGED_ATTN_H */
