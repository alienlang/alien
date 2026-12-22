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

_Static_assert(sizeof(RtJagAttnParams) == 2280, "RtJagAttnParams must match JagAttnParams");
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

_Static_assert(sizeof(RtJagSlotDesc) == 40 && offsetof(RtJagSlotDesc, dtype) == 32,
               "RtJagSlotDesc must match JagSlot");
_Static_assert(sizeof(RtJagPlanReq) == 1200 && offsetof(RtJagPlanReq, num_sms) == 120 &&
               offsetof(RtJagPlanReq, slots) == 160,
               "RtJagPlanReq must match JagReqHdr + 26*JagSlot");
_Static_assert(sizeof(RtJagPlanOut) == 320 && offsetof(RtJagPlanOut, group) == 64 &&
               offsetof(RtJagPlanOut, ws_need) == 128 && offsetof(RtJagPlanOut, h_rab) == 168 &&
               offsetof(RtJagPlanOut, norm_rows) == 224 && offsetof(RtJagPlanOut, pad_bits) == 312,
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

static inline size_t rt_jag_align(size_t x) { return (size_t)(uint64_t)jag_as_align256((int64_t)x); }

typedef CUresult (*RtJagSetAttrFn)(CUfunction, int, int);

typedef struct {
    CUmodule mod[RT_JAG_NGROUPS];
    CUfunction fa_fwd[2][2], hstu_fwd[2][2], fa_dq[2][2], fa_dkv[2][2], hstu_dq[2][2], hstu_dkv[2][2];
    CUfunction fa_bwd5[2], delta_zero[2], dq_conv[2];
    CUfunction delta[2][2], tile_map, norm_fwd[2], norm_bwd[2], norm_bwd_part[2], reduce_cta, to_padded[3], to_jagged[3];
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
        va_list ap; va_start(ap, fmt); vsnprintf(errbuf, errsz, fmt, ap); va_end(ap);
    }
}

/* Exact log time-bucket thresholds via libm log()/floor(), cached per (NB, div). */
static void rt_jag_ts_thresholds(int NB, double div, uint64_t *thr) {
    thr[0] = 0;
    for (int k = 1; k <= RT_JAG_TS_MAX + 1; ++k) thr[k] = UINT64_MAX;
    for (int k = 1; k <= NB; ++k) {
        if (floor(log((double)UINT64_MAX) / div) < (double)k) break;
        if (floor(log(2.0) / div) >= (double)k) { thr[k] = 2u; continue; }
        uint64_t lo = 2u, hi = UINT64_MAX;
        while (hi - lo > 1u) {
            uint64_t mid = lo + (hi - lo) / 2u;
            if (floor(log((double)mid) / div) >= (double)k) hi = mid; else lo = mid;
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
    if (!st->is_cuda || !st->cu.loaded) {
        rt_jag_err(errcode, "ERR_NO_CUDA", errbuf, errsz, "jagged attention requires a CUDA session");
        return NULL;
    }
    if (st->cu.is_mock || strncmp(st->sm_arch, "sm_", 3) != 0 || strtoul(st->sm_arch + 3, NULL, 10) < 80) {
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

#ifdef ALIEN_ML_HAVE_GENERATED_PTX
static bool rt_jag_fn(RtState *st, CUmodule mod, const char *name, int smem, int optin, RtJagSetAttrFn set_attr,
                      CUfunction *out, char *errcode, char *errbuf, size_t errsz) {
    if (st->cu.cuModuleGetFunction(out, mod, name) != CUDA_SUCCESS || !*out) {
        rt_jag_err(errcode, "ERR_CUDA", errbuf, errsz, "cuModuleGetFunction(%s) failed", name);
        return false;
    }
    if (smem > 48 * 1024 && (smem > optin || !set_attr || set_attr(*out, 8, smem) != CUDA_SUCCESS)) {
        rt_jag_err(errcode, "ERR_UNSUPPORTED", errbuf, errsz, "%s needs %d bytes of shared memory (opt-in %d)",
                   name, smem, optin);
        return false;
    }
    return true;
}
#endif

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
    bool ok = true;
    char name[64];
    if (g == 0) {
        const char *tn[2] = {"f32", "bf16"};
        ok = ok && rt_jag_fn(st, mod, "jag_tile_map", 0, js->optin_smem, js->set_attr, &js->tile_map, errcode, errbuf, errsz);
        for (int b = 0; b < 2 && ok; ++b) {
            for (int d = 0; d < 2 && ok; ++d) {
                snprintf(name, sizeof(name), "jag_fa_delta_%s_d%d", tn[b], d ? 128 : 64);
                ok = rt_jag_fn(st, mod, name, 0, js->optin_smem, js->set_attr, &js->delta[b][d], errcode, errbuf, errsz);
            }
            if (b == 1) {
                for (int d = 0; d < 2 && ok; ++d) {
                    snprintf(name, sizeof(name), "jag_fa_delta_zero_bf16_d%d", d ? 128 : 64);
                    ok = rt_jag_fn(st, mod, name, 0, js->optin_smem, js->set_attr, &js->delta_zero[d], errcode, errbuf, errsz);
                    snprintf(name, sizeof(name), "jag_fa_dq_conv_bf16_d%d", d ? 128 : 64);
                    ok = ok && rt_jag_fn(st, mod, name, 0, js->optin_smem, js->set_attr, &js->dq_conv[d], errcode, errbuf, errsz);
                }
            }
            snprintf(name, sizeof(name), "jag_norm_fwd_%s", tn[b]);
            ok = ok && rt_jag_fn(st, mod, name, 0, js->optin_smem, js->set_attr, &js->norm_fwd[b], errcode, errbuf, errsz);
            int nb_smem = 2 * RT_JAG_NORM_MAX_N * 4;
            if (nb_smem > js->optin_smem) nb_smem = js->optin_smem;
            js->norm_bwd_smem = nb_smem;
            snprintf(name, sizeof(name), "jag_norm_bwd_%s", tn[b]);
            ok = ok && rt_jag_fn(st, mod, name, nb_smem, js->optin_smem, js->set_attr, &js->norm_bwd[b], errcode, errbuf, errsz);
            snprintf(name, sizeof(name), "jag_norm_bwd_part_%s", tn[b]);
            ok = ok && rt_jag_fn(st, mod, name, 0, js->optin_smem, js->set_attr, &js->norm_bwd_part[b], errcode, errbuf, errsz);
        }
        ok = ok && rt_jag_fn(st, mod, "jag_reduce_cta_f32", 0, js->optin_smem, js->set_attr, &js->reduce_cta, errcode, errbuf, errsz);
        const int vec[3] = {16, 4, 2};
        for (int i = 0; i < 3 && ok; ++i) {
            snprintf(name, sizeof(name), "jag_to_padded_v%d", vec[i]);
            ok = rt_jag_fn(st, mod, name, 0, js->optin_smem, js->set_attr, &js->to_padded[i], errcode, errbuf, errsz);
            snprintf(name, sizeof(name), "jag_to_jagged_v%d", vec[i]);
            ok = ok && rt_jag_fn(st, mod, name, 0, js->optin_smem, js->set_attr, &js->to_jagged[i], errcode, errbuf, errsz);
        }
    } else {
        int idx = (g - 1) / 2, bwd = (g - 1) % 2, bf = idx / 2, d128 = idx % 2, D = d128 ? 128 : 64;
        const char *tn = bf ? "bf16" : "f32";
        if (!bwd) {
            snprintf(name, sizeof(name), "jag_fa_fwd_%s_d%d", tn, D);
            ok = rt_jag_fn(st, mod, name, (int)jag_as_fwd_smem(bf, D, 0), js->optin_smem, js->set_attr,
                           &js->fa_fwd[bf][d128], errcode, errbuf, errsz);
            snprintf(name, sizeof(name), "jag_hstu_fwd_%s_d%d", tn, D);
            ok = ok && rt_jag_fn(st, mod, name, (int)jag_as_fwd_smem(bf, D, 1), js->optin_smem, js->set_attr,
                                 &js->hstu_fwd[bf][d128], errcode, errbuf, errsz);
        } else {
            snprintf(name, sizeof(name), "jag_fa_dq_%s_d%d", tn, D);
            ok = rt_jag_fn(st, mod, name, (int)jag_as_bwd_smem(bf, D, 0, 0), js->optin_smem, js->set_attr,
                           &js->fa_dq[bf][d128], errcode, errbuf, errsz);
            snprintf(name, sizeof(name), "jag_fa_dkv_%s_d%d", tn, D);
            ok = ok && rt_jag_fn(st, mod, name, (int)jag_as_bwd_smem(bf, D, 0, 1), js->optin_smem, js->set_attr,
                                 &js->fa_dkv[bf][d128], errcode, errbuf, errsz);
            snprintf(name, sizeof(name), "jag_hstu_dq_%s_d%d", tn, D);
            ok = ok && rt_jag_fn(st, mod, name, (int)jag_as_bwd_smem(bf, D, 1, 0), js->optin_smem, js->set_attr,
                                 &js->hstu_dq[bf][d128], errcode, errbuf, errsz);
            snprintf(name, sizeof(name), "jag_hstu_dkv_%s_d%d", tn, D);
            ok = ok && rt_jag_fn(st, mod, name, (int)jag_as_bwd_smem(bf, D, 1, 1), js->optin_smem, js->set_attr,
                                 &js->hstu_dkv[bf][d128], errcode, errbuf, errsz);
            if (bf) {
                snprintf(name, sizeof(name), "jag_fa_bwd5_bf16_d%d", D);
                ok = ok && rt_jag_fn(st, mod, name, (int)jag_as_bwd5_smem(D), js->optin_smem, js->set_attr,
                                     &js->fa_bwd5[d128], errcode, errbuf, errsz);
            }
        }
    }
    if (!ok) { st->cu.cuModuleUnload(mod); return false; }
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

static void rt_jag_ws_reclaim(RtState *st, RtJagState *js) {
    for (int i = 0; i < js->n_ws; ++i) {
        if (!js->ws[i].ptr || rt_jag_stream_live(st, js->ws[i].stream)) continue;
        if (rt_cgraph_uses_live(st, js->ws[i].uses)) {
            if (js->n_retired >= RT_JAG_MAX_RETIRED) continue;
            js->retired_uses[js->n_retired] = js->ws[i].uses;
            js->retired[js->n_retired++] = js->ws[i].ptr;
        } else {
            rt_cuda_free_quiesced(st, js->ws[i].ptr);
        }
        js->ws[i].ptr = 0; js->ws[i].bytes = 0; js->ws[i].uses = (RtGraphUses){0, 0};
    }
}

static bool rt_jag_ws(RtState *st, RtJagState *js, size_t need, CUdeviceptr *out, char *errcode, char *errbuf,
                      size_t errsz) {
    if (js->n_retired > 0 && !st->cu.is_capturing) {
        for (int i = 0; i < js->n_retired;) {
            if (js->retired[i] && rt_cgraph_uses_live(st, js->retired_uses[i])) { ++i; continue; }
            if (js->retired[i]) rt_cuda_free_quiesced(st, js->retired[i]);
            js->retired[i] = js->retired[js->n_retired - 1];
            js->retired_uses[i] = js->retired_uses[js->n_retired - 1];
            js->n_retired--;
        }
    }
    int e = 0;
    while (e < js->n_ws && js->ws[e].stream != st->cu.stream) ++e;
    if (e < js->n_ws && need <= js->ws[e].bytes) {
        rt_cgraph_note_use(st, &js->ws[e].uses);
        *out = js->ws[e].ptr;
        return true;
    }
    if (st->cu.is_capturing) {
        rt_jag_err(errcode, "ERR_INVALID_ARG", errbuf, errsz,
                   "jagged attention workspace must be sized before CGRAPH_BEGIN (run one eager call first)");
        return false;
    }
    if (e == js->n_ws) {
        rt_jag_ws_reclaim(st, js);
        int f = 0;
        while (f < js->n_ws && js->ws[f].ptr) ++f;
        if (f == js->n_ws) {
            if (js->n_ws >= RT_JAG_MAX_WS) {
                rt_jag_err(errcode, "ERR_OOM", errbuf, errsz, "jagged attention used on too many streams (max %d)", RT_JAG_MAX_WS);
                return false;
            }
            js->n_ws++;
        }
        e = f;
        js->ws[e].stream = st->cu.stream; js->ws[e].ptr = 0; js->ws[e].bytes = 0; js->ws[e].uses = (RtGraphUses){0, 0};
    }
    if (js->ws[e].ptr) {
        if (rt_cgraph_uses_live(st, js->ws[e].uses)) {
            if (js->n_retired >= RT_JAG_MAX_RETIRED) {
                rt_jag_err(errcode, "ERR_OOM", errbuf, errsz, "jagged workspace retire list full");
                return false;
            }
            js->retired_uses[js->n_retired] = js->ws[e].uses;
            js->retired[js->n_retired++] = js->ws[e].ptr;
        } else {
            if (rt_cuda_sync_quiesced(st) != CUDA_SUCCESS) {
                rt_jag_err(errcode, "ERR_CUDA", errbuf, errsz, "jagged workspace sync failed");
                return false;
            }
            rt_cuda_free_quiesced(st, js->ws[e].ptr);
        }
        js->ws[e].ptr = 0; js->ws[e].uses = (RtGraphUses){0, 0};
    }
    int64_t al64 = jag_as_ws_alloc_size((int64_t)need, (int64_t)js->ws[e].bytes);
    if (al64 == -1) {
        js->ws[e].bytes = 0;
        rt_jag_err(errcode, "ERR_OOM", errbuf, errsz, "jagged workspace size overflow (%zu)", need);
        return false;
    }
    size_t alloc = (size_t)(uint64_t)al64;
    CUdeviceptr p = 0;
    if (st->cu.cuMemAlloc_v2(&p, alloc) != CUDA_SUCCESS || !p) {
        alloc = need;
        if (st->cu.cuMemAlloc_v2(&p, alloc) != CUDA_SUCCESS || !p) {
            js->ws[e].bytes = 0;
            rt_jag_err(errcode, "ERR_OOM", errbuf, errsz, "jagged workspace cuMemAlloc(%zu) failed", need);
            return false;
        }
    }
    js->ws[e].ptr = p; js->ws[e].bytes = alloc; *out = p;
    return true;
}

static bool rt_jag_launch(RtState *st, CUfunction fn, unsigned gx, unsigned gy, unsigned bx, unsigned smem,
                          void *params, const char *what, char *errcode, char *errbuf, size_t errsz) {
    void *args[1] = {params};
    CUresult r = st->cu.cuLaunchKernel(fn, gx, gy, 1, bx, 1, 1, smem, st->cu.stream, args, NULL);
    if (r != CUDA_SUCCESS) { rt_jag_err(errcode, "ERR_CUDA", errbuf, errsz, "%s launch failed: %d", what, r); return false; }
    st->cuda_launches++;
    return true;
}

static bool rt_jag_zero(RtState *st, RtSlot *s, char *errcode, char *errbuf, size_t errsz) {
    if (!s || s->numel == 0) return true;
    if (st->cu.cuMemsetD32Async(s->dev_ptr, 0u, (size_t)s->numel, st->cu.stream) != CUDA_SUCCESS) {
        rt_jag_err(errcode, "ERR_CUDA", errbuf, errsz, "jagged gradient memset failed");
        return false;
    }
    return true;
}

/* ---------------------------------------------------------------------------
 * Thin argument helpers and Alien-S planner bridge
 * ------------------------------------------------------------------------- */
typedef struct { uint64_t h; RtSlot *s; } RtJagRef;

static bool rt_jag_ref(RtState *st, const char *tok, bool optional, const char *role, RtJagRef *out,
                       char *errcode, char *errbuf, size_t errsz) {
    out->h = 0; out->s = NULL;
    if (!rt_parse_u64(tok, &out->h)) { rt_jag_err(errcode, "ERR_PARSE", errbuf, errsz, "invalid %s handle '%.32s'", role, tok); return false; }
    if (out->h == 0) {
        if (optional) return true;
        rt_jag_err(errcode, "ERR_INVALID_ARG", errbuf, errsz, "%s handle is required", role);
        return false;
    }
    out->s = rt_lookup_handle(st, out->h);
    if (!out->s) { rt_jag_err(errcode, "ERR_STALE_HANDLE", errbuf, errsz, "stale %s handle", role); return false; }
    if (!out->s->is_cuda) { rt_jag_err(errcode, "ERR_INVALID_ARG", errbuf, errsz, "%s must be a CUDA tensor", role); return false; }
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

static bool rt_jag_opts(RtState *st, char **toks, int from, int ntoks, unsigned allowed, RtJagOpts *o,
                        char *errcode, char *errbuf, size_t errsz) {
    memset(o, 0, sizeof(*o));
    o->ts_div = 0.301;
    o->eps = 1e-5;
    for (int i = from; i < ntoks; ++i) {
        char *eq = strchr(toks[i], '=');
        if (!eq || eq == toks[i]) { rt_jag_err(errcode, "ERR_PARSE", errbuf, errsz, "expected key=value, got '%.32s'", toks[i]); return false; }
        size_t kl = (size_t)(eq - toks[i]);
        const char *val = eq + 1;
        int64_t kid = jag_as_match_opt_key((const uint8_t *)toks[i], (int64_t)kl, (int64_t)allowed);
        if (kid >= 0 && kid < RJ_NREF) {
            if (o->r[kid].h) { rt_jag_err(errcode, "ERR_PARSE", errbuf, errsz, "duplicate key '%.32s'", toks[i]); return false; }
            if (!rt_jag_ref(st, val, true, "option", &o->r[kid], errcode, errbuf, errsz)) return false;
            continue;
        }
        double v = 0.0;
        bool okv = rt_jag_parse_f(val, &v);
        if (kid == 17 && okv && v == floor(v) && !o->has_P) { o->P = (int)fmax(fmin(v, 1e9), -1.0); o->has_P = true; }
        else if (kid == 18 && okv && v == floor(v) && !o->has_NB) { o->NB = (int)fmax(fmin(v, 1e9), -1.0); o->has_NB = true; }
        else if (kid == 19 && okv && !o->has_div) { o->ts_div = v; o->has_div = true; }
        else if (kid == 20 && okv && !o->has_eps) { o->eps = v; o->has_eps = true; }
        else { rt_jag_err(errcode, "ERR_PARSE", errbuf, errsz, "unknown, duplicate or invalid option '%.40s'", toks[i]); return false; }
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
    req->slots[idx].slot_id = (uint64_t)(uintptr_t)s;
    req->slots[idx].dev_ptr = (uint64_t)s->dev_ptr;
    req->slots[idx].nbytes = (uint64_t)s->nbytes;
    req->slots[idx].numel = (int64_t)s->numel;
    req->slots[idx].dtype = (int64_t)s->dtype;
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

static bool rt_jag_maps(RtState *st, RtJagState *js, const RtJagPlanOut *po, RtSlot *cu_q, RtSlot *cu_k, int causal,
                        CUdeviceptr *ws_out, char *errcode, char *errbuf, size_t errsz) {
    CUdeviceptr ws = 0;
    if (!rt_jag_ws(st, js, (size_t)(uint64_t)po->ws_need, &ws, errcode, errbuf, errsz)) return false;
    *ws_out = ws;
    if (po->l0 == 0 && (po->nmaps == 1 || po->l1 == 0)) return true;
    RtJagMapParams mp;
    memset(&mp, 0, sizeof(mp));
    mp.cu_q = cu_q->dev_ptr; mp.cu_k = cu_k->dev_ptr;
    mp.map0 = ws + (uint64_t)po->map0_off;
    mp.map1 = po->nmaps > 1 ? ws + (uint64_t)po->map1_off : mp.map0;
    mp.B = (int32_t)po->nb; mp.total_q = (int32_t)po->total_q; mp.total_k = (int32_t)po->total_k;
    mp.causal = (causal & 1) | (st->deterministic ? 2 : 0);
    mp.mode0 = 0; mp.mode1 = (int32_t)po->mode1;
    mp.len0 = (int32_t)po->l0; mp.len1 = (int32_t)(po->nmaps > 1 ? po->l1 : po->l0);
    return rt_jag_launch(st, js->tile_map, (unsigned)po->nmaps, 1, 1024, 0, &mp, "JAGGED tile map", errcode, errbuf, errsz);
}

static void rt_jag_fill_rab(RtJagState *js, const RtJagOpts *o, const RtJagPlanOut *po, RtJagAttnParams *p, bool grad) {
    RtSlot *pw = o->r[RJ_POS_W].s, *tw = o->r[RJ_TS_W].s, *ts = o->r[RJ_TS].s;
    RtSlot *tq = o->r[RJ_TS_Q].s ? o->r[RJ_TS_Q].s : ts;
    if (pw) { p->pos_w = pw->dev_ptr; p->P = o->P; }
    if (tw) {
        p->ts_w = tw->dev_ptr; p->ts_k = ts->dev_ptr; p->ts_q = tq->dev_ptr;
        p->NB = o->NB; p->ts_scale = (float)(0.6931471805599453 / o->ts_div);
        if (!js->ts_valid || js->ts_nb != o->NB || js->ts_div != o->ts_div) {
            rt_jag_ts_thresholds(o->NB, o->ts_div, js->ts_thr);
            js->ts_nb = o->NB; js->ts_div = o->ts_div; js->ts_valid = true;
        }
        memcpy(p->ts_thr, js->ts_thr, sizeof(p->ts_thr));
    }
    p->h_rab = (int32_t)po->h_rab;
    if (grad) {
        p->dpos_w = o->r[RJ_DPOS_W].s ? o->r[RJ_DPOS_W].s->dev_ptr : 0;
        p->dts_w = o->r[RJ_DTS_W].s ? o->r[RJ_DTS_W].s->dev_ptr : 0;
        p->rab_grad = (int32_t)po->rab_grad;
    }
}

typedef struct {
    RtSlot *x, *y, *u, *gamma, *beta, *mean, *rstd, *dy, *dx, *du, *dgamma, *dbeta;
    int N;
    double eps;
} RtJagNorm;

static bool rt_jag_norm_launch(RtState *st, RtJagState *js, const RtJagNorm *n, const RtJagPlanOut *po, bool bwd,
                               CUdeviceptr det_ws, char *errcode, char *errbuf, size_t errsz) {
    if (bwd && (!rt_jag_zero(st, n->dgamma, errcode, errbuf, errsz) || !rt_jag_zero(st, n->dbeta, errcode, errbuf, errsz)))
        return false;
    if (po->norm_rows == 0) return true;
    RtJagNormParams p;
    memset(&p, 0, sizeof(p));
    p.x = n->x->dev_ptr; p.u = n->u ? n->u->dev_ptr : 0;
    p.gamma = n->gamma ? n->gamma->dev_ptr : 0; p.beta = n->beta ? n->beta->dev_ptr : 0;
    p.mean = n->mean ? n->mean->dev_ptr : 0; p.rstd = n->rstd ? n->rstd->dev_ptr : 0;
    p.rows = po->norm_rows; p.N = n->N;
    int bf = (int)po->bf;
    if (!bwd) {
        p.y = n->y->dev_ptr; p.eps = (float)n->eps;
        return rt_jag_launch(st, js->norm_fwd[bf], (unsigned)po->norm_blocks, 1, 256, 0, &p,
                             "JAGGED layernorm fwd", errcode, errbuf, errsz);
    }
    bool red = n->dgamma || n->dbeta, det_red = red && st->deterministic;
    p.dy = n->dy->dev_ptr; p.dx = n->dx->dev_ptr; p.du = n->du ? n->du->dev_ptr : 0;
    p.dgamma = n->dgamma ? n->dgamma->dev_ptr : 0; p.dbeta = n->dbeta ? n->dbeta->dev_ptr : 0;
    p.det = det_red ? 1 : 0;
    if (!rt_jag_launch(st, js->norm_bwd[bf], (unsigned)po->norm_blocks, 1, 256,
                       (red && !det_red) ? (unsigned)(n->N * 8) : 0, &p, "JAGGED layernorm bwd", errcode, errbuf, errsz))
        return false;
    if (!det_red) return true;
    int n_chunks = (int)po->norm_chunks;
    size_t one = (size_t)(uint64_t)po->norm_det_one;
    CUdeviceptr part_g = 0, part_b = 0;
    if (n_chunks > 1) {
        CUdeviceptr ws = det_ws;
        if (!ws && !rt_jag_ws(st, js, (size_t)(uint64_t)po->norm_det_bytes, &ws, errcode, errbuf, errsz)) return false;
        size_t off = 0;
        if (n->dgamma) { part_g = ws + off; off += one; }
        if (n->dbeta) part_b = ws + off;
    }
    RtJagNormPartParams pp;
    memset(&pp, 0, sizeof(pp));
    pp.np = p; pp.part_g = part_g; pp.part_b = part_b; pp.n_chunks = n_chunks;
    unsigned gx = (unsigned)po->norm_gx;
    if (!rt_jag_launch(st, js->norm_bwd_part[bf], gx, (unsigned)n_chunks, 256, 0, &pp,
                       "JAGGED layernorm bwd det part", errcode, errbuf, errsz))
        return false;
    if (n_chunks > 1) {
        if (n->dgamma) {
            RtJagRedParams rp = {part_g, p.dgamma, 1, 1, n_chunks, n->N};
            if (!rt_jag_launch(st, js->reduce_cta, gx, 1, 256, 0, &rp, "JAGGED layernorm bwd det reduce g", errcode, errbuf, errsz))
                return false;
        }
        if (n->dbeta) {
            RtJagRedParams rp = {part_b, p.dbeta, 1, 1, n_chunks, n->N};
            if (!rt_jag_launch(st, js->reduce_cta, gx, 1, 256, 0, &rp, "JAGGED layernorm bwd det reduce b", errcode, errbuf, errsz))
                return false;
        }
    }
    return true;
}

/* ---------------------------------------------------------------------------
 * Thin verb wrappers (all validation/sizing/planning delegated to jag_as_plan)
 * ------------------------------------------------------------------------- */
static bool rt_jag_fa_fwd(RtState *st, char **t, char *errcode, char *errbuf, size_t errsz) {
    RtJagRef r[7];
    static const char *const nm[7] = {"q", "k", "v", "cu_seqlens_q", "cu_seqlens_k", "out", "lse"};
    for (int i = 0; i < 7; ++i)
        if (!rt_jag_ref(st, t[i], i == 6, nm[i], &r[i], errcode, errbuf, errsz)) return false;
    int Hq = 0, Hkv = 0, D = 0, causal = 0;
    double scale = 0.0;
    if (!rt_parse_int(t[7], &Hq) || !rt_parse_int(t[8], &Hkv) || !rt_parse_int(t[9], &D) ||
        !rt_jag_parse_f(t[10], &scale) || !rt_parse_int(t[11], &causal) || (causal != 0 && causal != 1)) {
        rt_jag_err(errcode, "ERR_PARSE", errbuf, errsz, "FLASH_ATTN_VARLEN_FWD expects ... Hq Hkv D scale causal(0|1)");
        return false;
    }
    RtJagPlanReq req; RtJagPlanOut po;
    rt_jag_req_init(&req, 1, (const RtJagState *)st->cu.jagged);
    for (int i = 0; i < 7; ++i) rt_jag_pack_slot(&req, i, r[i].s);
    req.d[0] = Hq; req.d[1] = Hkv; req.d[2] = D; req.d[3] = causal;
    req.d[4] = (scale > 0.0 && scale * 1.4426950408889634 < 1e30) ? 1 : 0;
    if (!rt_jag_run_plan(&req, &po, errcode, errbuf, errsz)) return false;
    RtJagState *js = rt_jag_ready(st, (int)po.group, errcode, errbuf, errsz);
    if (!js) return false;
    RtJagAttnParams *p = (RtJagAttnParams *)calloc(1, sizeof(*p));
    if (!p) { rt_jag_err(errcode, "ERR_OOM", errbuf, errsz, "params alloc failed"); return false; }
    CUdeviceptr ws = 0;
    bool ok = rt_jag_maps(st, js, &po, r[3].s, r[4].s, causal, &ws, errcode, errbuf, errsz);
    if (ok && po.l0 > 0) {
        p->q = r[0].s->dev_ptr; p->k = r[1].s->dev_ptr; p->v = r[2].s->dev_ptr; p->o = r[5].s->dev_ptr;
        p->lse = r[6].s ? r[6].s->dev_ptr : 0; p->cu_q = r[3].s->dev_ptr; p->cu_k = r[4].s->dev_ptr;
        p->map = ws + (uint64_t)po.map0_off; p->n_map = (int32_t)po.l0;
        p->total_q = (int32_t)po.total_q; p->total_k = (int32_t)po.total_k; p->Hq = Hq; p->Hkv = Hkv; p->G = Hq / Hkv;
        p->causal = causal; p->scale = (float)scale; p->scale_log2 = (float)(scale * 1.4426950408889634); p->h_rab = 1;
        ok = rt_jag_launch(st, js->fa_fwd[po.bf][D == 128], (unsigned)po.l0 * (unsigned)Hq, 1, 128, (unsigned)po.smem0,
                           p, "FLASH_ATTN_VARLEN_FWD", errcode, errbuf, errsz);
        if (!ok) st->poisoned = true;
    }
    free(p);
    return ok;
}

static bool rt_jag_fa_bwd(RtState *st, char **t, char *errcode, char *errbuf, size_t errsz) {
    RtJagRef r[11];
    static const char *const nm[11] = {"q", "k", "v", "out", "dout", "lse", "cu_seqlens_q", "cu_seqlens_k", "dq", "dk", "dv"};
    for (int i = 0; i < 11; ++i)
        if (!rt_jag_ref(st, t[i], false, nm[i], &r[i], errcode, errbuf, errsz)) return false;
    int Hq = 0, Hkv = 0, D = 0, causal = 0;
    double scale = 0.0;
    if (!rt_parse_int(t[11], &Hq) || !rt_parse_int(t[12], &Hkv) || !rt_parse_int(t[13], &D) ||
        !rt_jag_parse_f(t[14], &scale) || !rt_parse_int(t[15], &causal) || (causal != 0 && causal != 1)) {
        rt_jag_err(errcode, "ERR_PARSE", errbuf, errsz, "FLASH_ATTN_VARLEN_BWD expects ... Hq Hkv D scale causal(0|1)");
        return false;
    }
    RtJagPlanReq req; RtJagPlanOut po;
    rt_jag_req_init(&req, 2, (const RtJagState *)st->cu.jagged);
    for (int i = 0; i < 11; ++i) rt_jag_pack_slot(&req, i, r[i].s);
    req.d[0] = Hq; req.d[1] = Hkv; req.d[2] = D; req.d[3] = causal;
    req.d[4] = (scale > 0.0 && scale * 1.4426950408889634 < 1e30) ? 1 : 0; req.d[5] = st->deterministic ? 1 : 0;
    if (!rt_jag_run_plan(&req, &po, errcode, errbuf, errsz)) return false;
    RtJagState *js = rt_jag_ready(st, (int)po.group, errcode, errbuf, errsz);
    if (!js) return false;
    RtJagAttnParams *p = (RtJagAttnParams *)calloc(1, sizeof(*p));
    if (!p) { rt_jag_err(errcode, "ERR_OOM", errbuf, errsz, "params alloc failed"); return false; }
    CUdeviceptr ws = 0;
    bool ok = rt_jag_maps(st, js, &po, r[6].s, r[7].s, causal, &ws, errcode, errbuf, errsz);
    if (ok) {
        CUdeviceptr m0 = ws + (uint64_t)po.map0_off, m1 = ws + (uint64_t)po.map1_off, dl = ws + (uint64_t)po.extra_off;
        p->q = r[0].s->dev_ptr; p->k = r[1].s->dev_ptr; p->v = r[2].s->dev_ptr; p->o = r[3].s->dev_ptr;
        p->dout = r[4].s->dev_ptr; p->lse = r[5].s->dev_ptr; p->cu_q = r[6].s->dev_ptr; p->cu_k = r[7].s->dev_ptr;
        p->dq = r[8].s->dev_ptr; p->dk = r[9].s->dev_ptr; p->dv = r[10].s->dev_ptr; p->delta = dl;
        p->total_q = (int32_t)po.total_q; p->total_k = (int32_t)po.total_k; p->Hq = Hq; p->Hkv = Hkv; p->G = Hq / Hkv;
        p->causal = causal; p->scale = (float)scale; p->scale_log2 = (float)(scale * 1.4426950408889634); p->h_rab = 1;
        int64_t rows = po.total_q * Hq;
        if (po.use_bwd5) {
            CUdeviceptr dq_accum = dl + (uint64_t)po.dbytes;
            if (rows > 0 && po.l0 > 0) {
                p->dq = dq_accum;
                ok = rt_jag_launch(st, js->delta_zero[D == 128], (unsigned)((rows + 7) / 8), 1, 256, 0, p,
                                   "FLASH_ATTN_VARLEN_BWD delta+zero", errcode, errbuf, errsz);
            }
            if (ok && po.l1 > 0) {
                p->map = m1; p->n_map = (int32_t)po.l1; p->dq = dq_accum;
                ok = rt_jag_launch(st, js->fa_bwd5[D == 128], (unsigned)po.l1 * (unsigned)Hkv, 1, 256, (unsigned)po.smem0,
                                   p, "FLASH_ATTN_VARLEN_BWD 5-GEMM", errcode, errbuf, errsz);
            }
            if (ok && po.l0 > 0) {
                p->map = m0; p->n_map = (int32_t)po.l0; p->o = dq_accum; p->dq = r[8].s->dev_ptr;
                ok = rt_jag_launch(st, js->dq_conv[D == 128], (unsigned)po.l0 * (unsigned)Hq, 1, 128, 0, p,
                                   "FLASH_ATTN_VARLEN_BWD dQ conv", errcode, errbuf, errsz);
            }
        } else {
            if (rows > 0 && po.l0 > 0)
                ok = rt_jag_launch(st, js->delta[po.bf][D == 128], (unsigned)((rows + 7) / 8), 1, 256, 0, p,
                                   "FLASH_ATTN_VARLEN_BWD delta", errcode, errbuf, errsz);
            if (ok && po.l0 > 0) {
                p->map = m0; p->n_map = (int32_t)po.l0;
                ok = rt_jag_launch(st, js->fa_dq[po.bf][D == 128], (unsigned)po.l0 * (unsigned)Hq, 1, 128,
                                   (unsigned)po.smem0, p, "FLASH_ATTN_VARLEN_BWD dQ", errcode, errbuf, errsz);
            }
            if (ok && po.l1 > 0) {
                p->map = m1; p->n_map = (int32_t)po.l1;
                ok = rt_jag_launch(st, js->fa_dkv[po.bf][D == 128], (unsigned)po.l1 * (unsigned)Hkv, 1, 128,
                                   (unsigned)po.smem1, p, "FLASH_ATTN_VARLEN_BWD dK/dV", errcode, errbuf, errsz);
            }
        }
        if (!ok) st->poisoned = true;
    }
    free(p);
    return ok;
}

static bool rt_jag_hstu_fwd(RtState *st, char **t, int nt, char *errcode, char *errbuf, size_t errsz) {
    RtJagRef r[5];
    static const char *const nm[5] = {"q", "k", "v", "cu_seqlens", "out"};
    for (int i = 0; i < 5; ++i)
        if (!rt_jag_ref(st, t[i], false, nm[i], &r[i], errcode, errbuf, errsz)) return false;
    int H = 0, D = 0, causal = 0;
    double alpha = 0.0, inv_n = 0.0;
    if (!rt_parse_int(t[5], &H) || !rt_parse_int(t[6], &D) || !rt_jag_parse_f(t[7], &alpha) ||
        !rt_jag_parse_f(t[8], &inv_n) || !rt_parse_int(t[9], &causal) || (causal != 0 && causal != 1)) {
        rt_jag_err(errcode, "ERR_PARSE", errbuf, errsz, "HSTU_ATTN_FWD expects q k v cu out H D alpha inv_n causal [k=v...]");
        return false;
    }
    RtJagOpts op;
    unsigned allowed = RT_JAG_BIT(RJ_POS_W) | RT_JAG_BIT(RJ_TS_W) | RT_JAG_BIT(RJ_TS) | RT_JAG_BIT(RJ_TS_Q) |
                       RT_JAG_BIT(RJ_U) | RT_JAG_BIT(RJ_Y) | RT_JAG_BIT(RJ_MEAN) | RT_JAG_BIT(RJ_RSTD) |
                       RT_JAG_BIT(RJ_GAMMA) | RT_JAG_BIT(RJ_BETA);
    if (!rt_jag_opts(st, t, 10, nt, allowed, &op, errcode, errbuf, errsz)) return false;
    RtJagPlanReq req; RtJagPlanOut po;
    rt_jag_req_init(&req, 3, (const RtJagState *)st->cu.jagged);
    for (int i = 0; i < 5; ++i) rt_jag_pack_slot(&req, i, r[i].s);
    for (int i = 0; i < RJ_NREF; ++i) rt_jag_pack_slot(&req, 5 + i, op.r[i].s);
    req.d[0] = H; req.d[1] = D; req.d[2] = causal;
    req.d[3] = fabs(alpha) < 1e30 ? 1 : 0; req.d[4] = fabs(inv_n) < 1e30 ? 1 : 0;
    req.d[5] = op.P; req.d[6] = op.has_P ? 1 : 0; req.d[7] = op.NB; req.d[8] = op.has_NB ? 1 : 0;
    req.d[9] = (op.ts_div >= 0.01 && op.ts_div <= 100.0) ? 1 : 0;
    req.d[10] = (op.eps > 0.0 && op.eps < 1.0) ? 1 : 0; req.d[11] = op.has_eps ? 1 : 0;
    if (!rt_jag_run_plan(&req, &po, errcode, errbuf, errsz)) return false;
    RtJagState *js = rt_jag_ready(st, (int)po.group, errcode, errbuf, errsz);
    if (!js) return false;
    RtJagAttnParams *p = (RtJagAttnParams *)calloc(1, sizeof(*p));
    if (!p) { rt_jag_err(errcode, "ERR_OOM", errbuf, errsz, "params alloc failed"); return false; }
    rt_jag_fill_rab(js, &op, &po, p, false);
    CUdeviceptr ws = 0;
    bool ok = rt_jag_maps(st, js, &po, r[3].s, r[3].s, causal, &ws, errcode, errbuf, errsz);
    if (ok) {
        p->q = r[0].s->dev_ptr; p->k = r[1].s->dev_ptr; p->v = r[2].s->dev_ptr; p->o = r[4].s->dev_ptr;
        p->cu_q = p->cu_k = r[3].s->dev_ptr; p->map = ws + (uint64_t)po.map0_off; p->n_map = (int32_t)po.l0;
        p->total_q = p->total_k = (int32_t)po.total_q; p->Hq = p->Hkv = H; p->G = 1; p->causal = causal;
        p->alpha = (float)alpha; p->inv_n = (float)inv_n;
        if (po.l0 > 0)
            ok = rt_jag_launch(st, js->hstu_fwd[po.bf][D == 128], (unsigned)po.l0 * (unsigned)H, 1, 128,
                               (unsigned)po.smem0, p, "HSTU_ATTN_FWD", errcode, errbuf, errsz);
        if (ok && op.r[RJ_Y].s) {
            RtJagNorm nm_st = {r[4].s, op.r[RJ_Y].s, op.r[RJ_U].s, op.r[RJ_GAMMA].s, op.r[RJ_BETA].s,
                               op.r[RJ_MEAN].s, op.r[RJ_RSTD].s, NULL, NULL, NULL, NULL, NULL, H * D, op.eps};
            ok = rt_jag_norm_launch(st, js, &nm_st, &po, false, 0, errcode, errbuf, errsz);
        }
        if (!ok) st->poisoned = true;
    }
    free(p);
    return ok;
}

static bool rt_jag_hstu_bwd(RtState *st, char **t, int nt, char *errcode, char *errbuf, size_t errsz) {
    RtJagRef r[8];
    static const char *const nm[8] = {"q", "k", "v", "cu_seqlens", "dout", "dq", "dk", "dv"};
    for (int i = 0; i < 8; ++i)
        if (!rt_jag_ref(st, t[i], false, nm[i], &r[i], errcode, errbuf, errsz)) return false;
    int H = 0, D = 0, causal = 0;
    double alpha = 0.0, inv_n = 0.0;
    if (!rt_parse_int(t[8], &H) || !rt_parse_int(t[9], &D) || !rt_jag_parse_f(t[10], &alpha) ||
        !rt_jag_parse_f(t[11], &inv_n) || !rt_parse_int(t[12], &causal) || (causal != 0 && causal != 1)) {
        rt_jag_err(errcode, "ERR_PARSE", errbuf, errsz, "HSTU_ATTN_BWD expects q k v cu dout dq dk dv H D alpha inv_n causal [k=v...]");
        return false;
    }
    RtJagOpts op;
    unsigned allowed = RT_JAG_BIT(RJ_POS_W) | RT_JAG_BIT(RJ_TS_W) | RT_JAG_BIT(RJ_TS) | RT_JAG_BIT(RJ_TS_Q) |
                       RT_JAG_BIT(RJ_DPOS_W) | RT_JAG_BIT(RJ_DTS_W) | RT_JAG_BIT(RJ_U) | RT_JAG_BIT(RJ_MEAN) |
                       RT_JAG_BIT(RJ_RSTD) | RT_JAG_BIT(RJ_GAMMA) | RT_JAG_BIT(RJ_BETA) | RT_JAG_BIT(RJ_ATTN) |
                       RT_JAG_BIT(RJ_DY) | RT_JAG_BIT(RJ_DU) | RT_JAG_BIT(RJ_DGAMMA) | RT_JAG_BIT(RJ_DBETA);
    if (!rt_jag_opts(st, t, 13, nt, allowed, &op, errcode, errbuf, errsz)) return false;
    RtJagPlanReq req; RtJagPlanOut po;
    rt_jag_req_init(&req, 4, (const RtJagState *)st->cu.jagged);
    for (int i = 0; i < 8; ++i) rt_jag_pack_slot(&req, i, r[i].s);
    for (int i = 0; i < RJ_NREF; ++i) rt_jag_pack_slot(&req, 8 + i, op.r[i].s);
    req.d[0] = H; req.d[1] = D; req.d[2] = causal;
    req.d[3] = fabs(alpha) < 1e30 ? 1 : 0; req.d[4] = fabs(inv_n) < 1e30 ? 1 : 0;
    req.d[5] = op.P; req.d[6] = op.has_P ? 1 : 0; req.d[7] = op.NB; req.d[8] = op.has_NB ? 1 : 0;
    req.d[9] = (op.ts_div >= 0.01 && op.ts_div <= 100.0) ? 1 : 0; req.d[10] = st->deterministic ? 1 : 0;
    if (!rt_jag_run_plan(&req, &po, errcode, errbuf, errsz)) return false;
    RtJagState *js = rt_jag_ready(st, (int)po.group, errcode, errbuf, errsz);
    if (!js) return false;
    if (req.norm_bwd_smem < 0) {
        req.num_sms = js->num_sms; req.norm_bwd_smem = js->norm_bwd_smem;
        if (!rt_jag_run_plan(&req, &po, errcode, errbuf, errsz)) return false;
    }
    RtJagAttnParams *p = (RtJagAttnParams *)calloc(1, sizeof(*p));
    if (!p) { rt_jag_err(errcode, "ERR_OOM", errbuf, errsz, "params alloc failed"); return false; }
    rt_jag_fill_rab(js, &op, &po, p, true);
    CUdeviceptr ws = 0;
    bool ok = rt_jag_maps(st, js, &po, r[3].s, r[3].s, causal, &ws, errcode, errbuf, errsz);
    if (ok) {
        CUdeviceptr m0 = ws + (uint64_t)po.map0_off, m1 = ws + (uint64_t)po.map1_off, ex = ws + (uint64_t)po.extra_off;
        CUdeviceptr det_pos = po.pos_bytes ? ex : 0;
        CUdeviceptr det_ts = po.ts_bytes ? (ex + (uint64_t)po.pos_bytes) : 0;
        CUdeviceptr norm_det = po.norm_det_bytes ? (ex + (uint64_t)po.pos_bytes + (uint64_t)po.ts_bytes) : 0;
        uint64_t real_dpos = p->dpos_w, real_dts = p->dts_w;
        ok = rt_jag_zero(st, op.r[RJ_DPOS_W].s, errcode, errbuf, errsz) &&
             rt_jag_zero(st, op.r[RJ_DTS_W].s, errcode, errbuf, errsz);
        if (ok && po.pos_elems && st->cu.cuMemsetD32Async(det_pos, 0u, (size_t)po.pos_elems, st->cu.stream) != CUDA_SUCCESS) {
            rt_jag_err(errcode, "ERR_CUDA", errbuf, errsz, "jagged det pos partial memset failed"); ok = false;
        }
        if (ok && po.ts_elems && st->cu.cuMemsetD32Async(det_ts, 0u, (size_t)po.ts_elems, st->cu.stream) != CUDA_SUCCESS) {
            rt_jag_err(errcode, "ERR_CUDA", errbuf, errsz, "jagged det ts partial memset failed"); ok = false;
        }
        if (ok && op.r[RJ_DY].s) {
            RtJagNorm nm_st = {op.r[RJ_ATTN].s, NULL, op.r[RJ_U].s, op.r[RJ_GAMMA].s, op.r[RJ_BETA].s,
                               op.r[RJ_MEAN].s, op.r[RJ_RSTD].s, op.r[RJ_DY].s, r[4].s, op.r[RJ_DU].s,
                               op.r[RJ_DGAMMA].s, op.r[RJ_DBETA].s, H * D, 0.0};
            ok = rt_jag_norm_launch(st, js, &nm_st, &po, true, norm_det, errcode, errbuf, errsz);
        }
        p->q = r[0].s->dev_ptr; p->k = r[1].s->dev_ptr; p->v = r[2].s->dev_ptr; p->dout = r[4].s->dev_ptr;
        p->dq = r[5].s->dev_ptr; p->dk = r[6].s->dev_ptr; p->dv = r[7].s->dev_ptr; p->cu_q = p->cu_k = r[3].s->dev_ptr;
        p->total_q = p->total_k = (int32_t)po.total_q; p->Hq = p->Hkv = H; p->G = 1; p->causal = causal;
        p->alpha = (float)alpha; p->inv_n = (float)inv_n; p->det = (int32_t)po.det_rab;
        if (po.det_rab) { if (det_pos) p->dpos_w = det_pos; if (det_ts) p->dts_w = det_ts; }
        if (ok && po.l0 > 0) {
            p->map = m0; p->n_map = (int32_t)po.l0;
            ok = rt_jag_launch(st, js->hstu_dq[po.bf][D == 128], (unsigned)po.l0 * (unsigned)H, 1, 128,
                               (unsigned)po.smem0, p, "HSTU_ATTN_BWD dQ", errcode, errbuf, errsz);
        }
        if (ok && po.det_rab && det_pos) {
            int stride = 2 * p->P - 1;
            RtJagRedParams rp = {det_pos, real_dpos, H, p->h_rab, (int32_t)po.l0, stride};
            ok = rt_jag_launch(st, js->reduce_cta, (unsigned)((stride + 255) / 256), (unsigned)p->h_rab, 256, 0, &rp,
                               "HSTU_ATTN_BWD dpos_w det reduce", errcode, errbuf, errsz);
        }
        if (ok && po.det_rab && det_ts) {
            int stride = p->NB + 1;
            RtJagRedParams rp = {det_ts, real_dts, H, p->h_rab, (int32_t)po.l0, stride};
            ok = rt_jag_launch(st, js->reduce_cta, (unsigned)((stride + 255) / 256), (unsigned)p->h_rab, 256, 0, &rp,
                               "HSTU_ATTN_BWD dts_w det reduce", errcode, errbuf, errsz);
        }
        if (ok && po.l1 > 0) {
            p->map = m1; p->n_map = (int32_t)po.l1;
            ok = rt_jag_launch(st, js->hstu_dkv[po.bf][D == 128], (unsigned)po.l1 * (unsigned)H, 1, 128,
                               (unsigned)po.smem1, p, "HSTU_ATTN_BWD dK/dV", errcode, errbuf, errsz);
        }
        if (!ok) st->poisoned = true;
    }
    free(p);
    return ok;
}

static bool rt_jag_ln(RtState *st, bool bwd, char **t, int nt, char *errcode, char *errbuf, size_t errsz) {
    RtJagRef a, b, c, mean, rstd;
    RtJagOpts op;
    RtJagNorm nm;
    RtJagPlanReq req; RtJagPlanOut po;
    memset(&nm, 0, sizeof(nm));
    if (!bwd) {
        if (!rt_jag_ref(st, t[0], false, "x", &a, errcode, errbuf, errsz) ||
            !rt_jag_ref(st, t[1], false, "y", &b, errcode, errbuf, errsz)) return false;
        if (!rt_parse_int(t[2], &nm.N) || !rt_jag_parse_f(t[3], &nm.eps)) {
            rt_jag_err(errcode, "ERR_PARSE", errbuf, errsz, "JAGGED_LAYERNORM_FWD expects x y N eps [k=v...]");
            return false;
        }
        unsigned al = RT_JAG_BIT(RJ_GAMMA) | RT_JAG_BIT(RJ_BETA) | RT_JAG_BIT(RJ_MEAN) | RT_JAG_BIT(RJ_RSTD) | RT_JAG_BIT(RJ_U);
        if (!rt_jag_opts(st, t, 4, nt, al, &op, errcode, errbuf, errsz)) return false;
        nm.x = a.s; nm.y = b.s; nm.u = op.r[RJ_U].s; nm.gamma = op.r[RJ_GAMMA].s; nm.beta = op.r[RJ_BETA].s;
        nm.mean = op.r[RJ_MEAN].s; nm.rstd = op.r[RJ_RSTD].s;
        rt_jag_req_init(&req, 5, (const RtJagState *)st->cu.jagged);
        rt_jag_pack_slot(&req, 0, nm.x); rt_jag_pack_slot(&req, 1, nm.y); rt_jag_pack_slot(&req, 2, nm.u);
        rt_jag_pack_slot(&req, 3, nm.gamma); rt_jag_pack_slot(&req, 4, nm.beta);
        rt_jag_pack_slot(&req, 5, nm.mean); rt_jag_pack_slot(&req, 6, nm.rstd);
        req.d[0] = nm.N; req.d[1] = (nm.eps > 0.0 && nm.eps < 1.0) ? 1 : 0; req.d[2] = op.has_eps ? 1 : 0;
        if (!rt_jag_run_plan(&req, &po, errcode, errbuf, errsz)) return false;
        RtJagState *js = rt_jag_ready(st, -1, errcode, errbuf, errsz);
        return js && rt_jag_norm_launch(st, js, &nm, &po, false, 0, errcode, errbuf, errsz);
    }
    if (!rt_jag_ref(st, t[0], false, "x", &a, errcode, errbuf, errsz) ||
        !rt_jag_ref(st, t[1], false, "dy", &b, errcode, errbuf, errsz) ||
        !rt_jag_ref(st, t[2], false, "dx", &c, errcode, errbuf, errsz)) return false;
    if (!rt_parse_int(t[3], &nm.N)) {
        rt_jag_err(errcode, "ERR_PARSE", errbuf, errsz, "JAGGED_LAYERNORM_BWD expects x dy dx N mean rstd [k=v...]");
        return false;
    }
    if (!rt_jag_ref(st, t[4], false, "mean", &mean, errcode, errbuf, errsz) ||
        !rt_jag_ref(st, t[5], false, "rstd", &rstd, errcode, errbuf, errsz)) return false;
    unsigned al = RT_JAG_BIT(RJ_GAMMA) | RT_JAG_BIT(RJ_BETA) | RT_JAG_BIT(RJ_DGAMMA) | RT_JAG_BIT(RJ_DBETA) | RT_JAG_BIT(RJ_U) | RT_JAG_BIT(RJ_DU);
    if (!rt_jag_opts(st, t, 6, nt, al, &op, errcode, errbuf, errsz)) return false;
    nm.x = a.s; nm.dy = b.s; nm.dx = c.s; nm.mean = mean.s; nm.rstd = rstd.s; nm.u = op.r[RJ_U].s;
    nm.du = op.r[RJ_DU].s; nm.gamma = op.r[RJ_GAMMA].s; nm.beta = op.r[RJ_BETA].s;
    nm.dgamma = op.r[RJ_DGAMMA].s; nm.dbeta = op.r[RJ_DBETA].s;
    RtJagState *js = rt_jag_ready(st, -1, errcode, errbuf, errsz);
    if (!js) return false;
    rt_jag_req_init(&req, 6, js);
    rt_jag_pack_slot(&req, 0, nm.x); rt_jag_pack_slot(&req, 1, nm.dy); rt_jag_pack_slot(&req, 2, nm.dx);
    rt_jag_pack_slot(&req, 3, nm.mean); rt_jag_pack_slot(&req, 4, nm.rstd); rt_jag_pack_slot(&req, 5, nm.u);
    rt_jag_pack_slot(&req, 6, nm.du); rt_jag_pack_slot(&req, 7, nm.gamma); rt_jag_pack_slot(&req, 8, nm.beta);
    rt_jag_pack_slot(&req, 9, nm.dgamma); rt_jag_pack_slot(&req, 10, nm.dbeta);
    req.d[0] = nm.N; req.d[1] = st->deterministic ? 1 : 0;
    if (!rt_jag_run_plan(&req, &po, errcode, errbuf, errsz)) return false;
    if (!rt_jag_norm_launch(st, js, &nm, &po, true, 0, errcode, errbuf, errsz)) {
        if (nm.dgamma || nm.dbeta) st->poisoned = true;
        return false;
    }
    return true;
}

static bool rt_jag_pad(RtState *st, bool to_padded, char **t, int nt, char *errcode, char *errbuf, size_t errsz) {
    RtJagRef a, cu, b;
    int max_len = 0, F = 0;
    double pad = 0.0;
    if (!rt_jag_ref(st, t[0], false, to_padded ? "values" : "padded", &a, errcode, errbuf, errsz) ||
        !rt_jag_ref(st, t[1], false, "cu_seqlens", &cu, errcode, errbuf, errsz) ||
        !rt_jag_ref(st, t[2], false, to_padded ? "padded" : "values", &b, errcode, errbuf, errsz)) return false;
    if (!rt_parse_int(t[3], &max_len) || !rt_parse_int(t[4], &F) ||
        (nt == 6 && (!to_padded || strncmp(t[5], "pad=", 4) != 0 || !rt_jag_parse_f(t[5] + 4, &pad)))) {
        rt_jag_err(errcode, "ERR_PARSE", errbuf, errsz, "%s expects src cu dst max_len F%s",
                   to_padded ? "JAGGED_TO_PADDED" : "PADDED_TO_JAGGED", to_padded ? " [pad=v]" : "");
        return false;
    }
    RtJagPlanReq req; RtJagPlanOut po;
    rt_jag_req_init(&req, to_padded ? 7 : 8, (const RtJagState *)st->cu.jagged);
    rt_jag_pack_slot(&req, 0, a.s); rt_jag_pack_slot(&req, 1, cu.s); rt_jag_pack_slot(&req, 2, b.s);
    req.d[0] = max_len; req.d[1] = F;
    float pf = (float)pad; uint32_t fbits = 0; memcpy(&fbits, &pf, 4);
    bool i32_ok = pad >= -2147483648.0 && pad <= 2147483647.0;
    req.pad_f32_bits = (int64_t)fbits;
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
    RtSlot *vals = to_padded ? a.s : b.s, *padded = to_padded ? b.s : a.s;
    RtJagPadParams p;
    memset(&p, 0, sizeof(p));
    p.values = vals->dev_ptr; p.cu = cu.s->dev_ptr; p.padded = padded->dev_ptr;
    p.vpr = po.pad_vpr; p.B = (int32_t)po.nb; p.total = (int32_t)po.total_q;
    p.max_len = max_len; p.pad_bits = (int32_t)(uint32_t)po.pad_bits;
    return rt_jag_launch(st, to_padded ? js->to_padded[po.pad_vi] : js->to_jagged[po.pad_vi],
                         (unsigned)po.pad_blocks, 1, 256, 0, &p,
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
    if (nt != 2 || (strcmp(t[0], "f32") != 0 && strcmp(t[0], "bf16") != 0) || !rt_parse_int(t[1], &D) ||
        (D != 64 && D != 128)) {
        rt_jag_err(errcode, "ERR_PARSE", errbuf, errsz, "JAGGED_ATTN_PREPARE takes no args or f32|bf16 64|128");
        return false;
    }
    int bf = strcmp(t[0], "bf16") == 0;
    return rt_jag_load(st, js, (int)jag_as_group(bf, D, 0), errcode, errbuf, errsz) &&
           rt_jag_load(st, js, (int)jag_as_group(bf, D, 1), errcode, errbuf, errsz);
}

static int rt_cuda_jagged_try_dispatch(RtState *st, const char *verb, char **toks, int ntoks, char *payload,
                                       size_t payload_sz, char *errcode, char *errbuf, size_t errsz) {
    if (strncmp(verb, "JAGGED_", 7) != 0 && strncmp(verb, "HSTU_", 5) != 0 &&
        strncmp(verb, "FLASH_ATTN_VARLEN_", 18) != 0 && strcmp(verb, "PADDED_TO_JAGGED") != 0)
        return 0;
    payload[0] = '\0';
    char **a = toks + 3;
    int na = ntoks - 3;
    bool ok;
    if (strcmp(verb, "FLASH_ATTN_VARLEN_FWD") == 0) {
        if (na != 12) { rt_jag_err(errcode, "ERR_PARSE", errbuf, errsz, "FLASH_ATTN_VARLEN_FWD expects 12 args"); return -1; }
        ok = rt_jag_fa_fwd(st, a, errcode, errbuf, errsz);
    } else if (strcmp(verb, "FLASH_ATTN_VARLEN_BWD") == 0) {
        if (na != 16) { rt_jag_err(errcode, "ERR_PARSE", errbuf, errsz, "FLASH_ATTN_VARLEN_BWD expects 16 args"); return -1; }
        ok = rt_jag_fa_bwd(st, a, errcode, errbuf, errsz);
    } else if (strcmp(verb, "HSTU_ATTN_FWD") == 0) {
        if (na < 10) { rt_jag_err(errcode, "ERR_PARSE", errbuf, errsz, "HSTU_ATTN_FWD expects >= 10 args"); return -1; }
        ok = rt_jag_hstu_fwd(st, a, na, errcode, errbuf, errsz);
    } else if (strcmp(verb, "HSTU_ATTN_BWD") == 0) {
        if (na < 13) { rt_jag_err(errcode, "ERR_PARSE", errbuf, errsz, "HSTU_ATTN_BWD expects >= 13 args"); return -1; }
        ok = rt_jag_hstu_bwd(st, a, na, errcode, errbuf, errsz);
    } else if (strcmp(verb, "JAGGED_LAYERNORM_FWD") == 0 || strcmp(verb, "JAGGED_LAYERNORM_BWD") == 0) {
        bool bwd = verb[17] == 'B';
        if (na < (bwd ? 6 : 4)) { rt_jag_err(errcode, "ERR_PARSE", errbuf, errsz, "%s: too few arguments", verb); return -1; }
        ok = rt_jag_ln(st, bwd, a, na, errcode, errbuf, errsz);
    } else if (strcmp(verb, "JAGGED_TO_PADDED") == 0 || strcmp(verb, "PADDED_TO_JAGGED") == 0) {
        bool tp = verb[0] == 'J';
        if (na != 5 && !(tp && na == 6)) { rt_jag_err(errcode, "ERR_PARSE", errbuf, errsz, "%s: bad arg count", verb); return -1; }
        ok = rt_jag_pad(st, tp, a, na, errcode, errbuf, errsz);
    } else if (strcmp(verb, "JAGGED_ATTN_PREPARE") == 0) {
        ok = rt_jag_prepare(st, a, na, errcode, errbuf, errsz);
    } else if (strcmp(verb, "JAGGED_ATTN_INFO") == 0) {
        RtJagState *js = (RtJagState *)st->cu.jagged;
        int loaded = 0; size_t ws_tot = 0;
        for (int g = 0; js && g < RT_JAG_NGROUPS; ++g) loaded += js->mod[g] ? 1 : 0;
        for (int i = 0; js && i < js->n_ws; ++i) ws_tot += js->ws[i].bytes;
        snprintf(payload, payload_sz, "groups=%d ws_bytes=%zu ws_streams=%d retired=%d optin_smem=%d", loaded,
                 ws_tot, js ? js->n_ws : 0, js ? js->n_retired : 0, js ? js->optin_smem : 0);
        return 1;
    } else {
        return 0;
    }
    return ok ? 1 : -1;
}

#endif /* RT_JAG_GEN_ONLY */

#endif /* ALIEN_ML_RT_CUDA_JAGGED_ATTN_H */
