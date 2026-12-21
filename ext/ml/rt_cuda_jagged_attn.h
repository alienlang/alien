#ifndef ALIEN_ML_RT_CUDA_JAGGED_ATTN_H
#define ALIEN_ML_RT_CUDA_JAGGED_ATTN_H

/* -------------------------------------------------------------------------
 * Zero-padding jagged (cu_seqlens) FlashAttention-2 + HSTU kernels (PTX 7.0, sm_80+).
 *
 * Layouts (token-major, no padding anywhere):
 *   Q, O, dQ   [total_q, Hq, D]      K, V, dK, dV  [total_k, Hkv, D]     (f32 or bf16, D in {64, 128})
 *   cu_seqlens i32 [B+1] (non-decreasing; sequence b = rows [cu[b], cu[b+1]); len 0 allowed)
 *   LSE        f32 [Hq, total_q] natural-log softmax normalizer (+inf for rows with no visible key)
 * Rows outside [cu[0], cu[B]) are never read or written. Causal masks are bottom-right aligned
 * (key j visible to query i iff j <= i + len_k - len_q), which is the usual mask when len_q == len_k.
 *
 * Pure-Alien PTX overlay (rt_cuda_jagged_attn_ptx.h) emitted at build time by
 * ext/ml/kernels/emit_ml_ptx.aln from ext/ml/kernels/emit_jagged_attn*.aln:
 *   - A one-CTA tile scheduler turns cu_seqlens into a heaviest-first list of (sequence, 64-row tile)
 *     work items (counting sort on visited-tile counts). Grids are sized by the static upper bound
 *     ceil(total/64) + B, surplus CTAs exit at once, so skewed batches (min 1, max 4096) waste nothing
 *     and launches stay CUDA-Graph-replayable when the lengths change in place.
 *   - FLASH_ATTN_VARLEN_FWD/BWD: FlashAttention-2 tiling over each sequence (online base-2 softmax,
 *     O(N) HBM). bf16 uses mma.sync m16n8k16 + ldmatrix + cp.async double buffering; f32 uses 3xTF32
 *     split mma.sync m16n8k8 (fp32-class accuracy). GQA maps query head h to KV head h / (Hq/Hkv).
 *     Backward: delta = rowsum(dO*O), then a query-owner dQ kernel and a key-owner dK/dV kernel that
 *     loops over the GQA group; every gradient row has one owner (no atomics, deterministic).
 *   - HSTU_ATTN_FWD/BWD: HSTU pointwise aggregated attention
 *         O_i = inv_n * sum_{j visible} SiLU(alpha * q_i . k_j + rab(i, j)) * v_j
 *     (no softmax denominator), with an optional relative attention bias computed on the fly:
 *         rab(i, j) = pos_w[h][clamp(j - i, 1-P, P-1) + P - 1] + ts_w[h][bucket(ts_q[i] - ts[j])]
 *         bucket(dt) = min(NB, floor(ln(max(|dt|, 1)) / ts_div))   (exact: integer thresholds)
 *     pos_w/ts_w are f32 [1 or H, ...] tables, ts/ts_q are i64 [total] timestamps. The optional fused
 *     output stage computes y = (LayerNorm(O_token) * gamma + beta) * SiLU(u) over the H*D features of
 *     each token. Backward produces dQ/dK/dV, d_pos_w/d_ts_w (shared-memory reduced, atomics) and the
 *     LayerNorm/gate gradients (du, dgamma, dbeta).
 *   - JAGGED_LAYERNORM_FWD/BWD (row LayerNorm with optional SiLU gate), JAGGED_TO_PADDED and
 *     PADDED_TO_JAGGED (coalesced 16/4/2-byte vector copies).
 *
 * RPC verbs (rt_cuda_jagged_try_dispatch; handles are slot ids, "0" = absent):
 *   JAGGED_ATTN_PREPARE [f32|bf16 D]           JIT the module groups (required before CGRAPH_BEGIN)
 *   JAGGED_ATTN_INFO                            -> "groups=.. ws_bytes=.. retired=.. optin_smem=.."
 *   FLASH_ATTN_VARLEN_FWD q k v cu_q cu_k out lse|0 Hq Hkv D scale causal
 *   FLASH_ATTN_VARLEN_BWD q k v out dout lse cu_q cu_k dq dk dv Hq Hkv D scale causal
 *   HSTU_ATTN_FWD q k v cu out H D alpha inv_n causal [pos_w= P=] [ts_w= NB= ts= ts_q= ts_div=]
 *                 [y= u= gamma= beta= mean= rstd= eps=]
 *   HSTU_ATTN_BWD q k v cu dout dq dk dv H D alpha inv_n causal [rab options] [dpos_w= dts_w=]
 *                 [dy= attn= u= gamma= beta= mean= rstd= du= dgamma= dbeta=]
 *                 (with dy=, the LayerNorm/gate backward first writes d(attn) into dout)
 *   JAGGED_LAYERNORM_FWD x y N eps [gamma= beta= mean= rstd= u=]
 *   JAGGED_LAYERNORM_BWD x dy dx N mean rstd [gamma= beta= dgamma= dbeta= u= du=]
 *   JAGGED_TO_PADDED values cu padded max_len F [pad=v]     PADDED_TO_JAGGED padded cu values max_len F
 *
 * CUDA Graphs: every launch is stream-ordered with grid sizes that depend only on static shapes.
 * Load the modules (JAGGED_ATTN_PREPARE or one eager call) and size the workspace (one eager call
 * with the largest shape) before CGRAPH_BEGIN; the grow-only workspace is retired, never freed,
 * while any graph is alive. Gradient accumulators are cleared with cuMemsetD32Async inside the verb.
 * Scratch (tile maps, FA delta) is per CUDA stream: replay a captured graph on the stream it was
 * captured on and do not run it concurrently with eager jagged calls on that stream. Workspaces of
 * streams destroyed by STREAM_FREE are reclaimed (retired while a graph is alive).
 * ------------------------------------------------------------------------- */

#define RT_JAG_NGROUPS 9


#include <stdarg.h>

/* Pure-Alien PTX emitted into build-time overlay rt_cuda_jagged_attn_ptx.h
 * by ext/ml/kernels/emit_ml_ptx.aln (source: ext/ml/kernels/emit_jagged_attn*.aln). */
#ifdef ALIEN_ML_HAVE_GENERATED_PTX
#include "rt_cuda_jagged_attn_ptx.h"
static const char *const RT_JAG_PTX[RT_JAG_NGROUPS] = {
    RT_JAG_PTX_G0, RT_JAG_PTX_G1, RT_JAG_PTX_G2, RT_JAG_PTX_G3, RT_JAG_PTX_G4,
    RT_JAG_PTX_G5, RT_JAG_PTX_G6, RT_JAG_PTX_G7, RT_JAG_PTX_G8};
#endif

/* ---------------------------------------------------------------------------
 * Host side (daemon): state, lazy module groups, workspace, validation, RPC verbs.
 * ------------------------------------------------------------------------- */
#ifndef RT_JAG_GEN_ONLY

#include <dlfcn.h>

#define RT_JAG_TS_MAX 255
#define RT_JAG_MAX_RETIRED 32
#define RT_JAG_NORM_MAX_N 16384
/* LayerNorm row width bound: the row kernels walk columns with an int32 cursor in 4x-unrolled 32-lane loops whose
 * exit test runs after "j += 128"; N within 31 of INT32_MAX wraps that cursor negative, so the loops ran on past the
 * row (out-of-bounds reads and a poisoned session; the store loops share the exit test). The 4096 margin also covers
 * any wider unroll. */
#define RT_JAG_NORM_MAX_ROW (INT32_MAX - 4096)
#define RT_JAG_MAX_WS 32 /* > 15 user + default + comm streams, with STREAM_FREE churn */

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

typedef CUresult (*RtJagSetAttrFn)(CUfunction, int, int);

typedef struct {
    CUmodule mod[RT_JAG_NGROUPS];
    /* attention kernels indexed [bf16][D == 128] */
    CUfunction fa_fwd[2][2], hstu_fwd[2][2], fa_dq[2][2], fa_dkv[2][2], hstu_dq[2][2], hstu_dkv[2][2];
    CUfunction fa_bwd5[2], delta_zero[2], dq_conv[2]; /* bf16 single-pass 5-GEMM backward [D == 128] */
    CUfunction delta[2][2], tile_map, norm_fwd[2], norm_bwd[2], norm_bwd_part[2], reduce_cta, to_padded[3], to_jagged[3];
    RtJagSetAttrFn set_attr;
    int optin_smem, num_sms, norm_bwd_smem;
    /* one grow-only workspace per CUDA stream (tile maps + FA delta are stream-private) */
    struct {
        CUstream stream;
        CUdeviceptr ptr;
        size_t bytes;
        RtGraphUses uses; /* captures that baked ptr in (C4 X-1) */
    } ws[RT_JAG_MAX_WS];
    int n_ws;
    CUdeviceptr retired[RT_JAG_MAX_RETIRED];
    RtGraphUses retired_uses[RT_JAG_MAX_RETIRED];
    int n_retired;
    /* cached exact time-bucket thresholds for the last (NB, ts_div) */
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

/* Dynamic shared memory per kernel; must mirror FwdCfg / BwdCfg / RabSmem in the device source. */
#define RT_JAG_RAB_SMEM (2 * 128 * 4 + (RT_JAG_TS_MAX + 1) * 4 + (RT_JAG_TS_MAX + 2) * 8 + 2 * 64 * 8)
static int rt_jag_fwd_smem(int bf, int D, int hstu) {
    int alias_q = (bf && !hstu && D == 64);
    int pipe48 = (bf && !hstu && D == 128);
    int bc = bf ? 64 : 32, nbuf = (bf && !pipe48) ? 2 : 1, ld = bf ? D : D + 4, es = bf ? 2 : 4;
    return ((alias_q ? 0 : 64 * ld) + 2 * nbuf * bc * ld) * es + (hstu ? RT_JAG_RAB_SMEM : 0);
}
static int rt_jag_bwd_bv(int bf, int D, int hstu, int ko) {
    if (bf && D == 128 && !hstu && !ko) return 64;
    if (bf && D == 64 && hstu) return 64;
    return D == 128 ? (bf ? 32 : 8) : 32;
}
static int rt_jag_bwd_smem(int bf, int D, int hstu, int ko) {
    int dq64 = (bf && D == 128 && !hstu && !ko);
    int bv = rt_jag_bwd_bv(bf, D, hstu, ko), nvbuf = dq64 ? 1 : 2, ld = bf ? D : D + 4, es = bf ? 2 : 4;
    int main_b = (2 * 64 * ld + 2 * nvbuf * bv * ld) * es;
    int scratch = (RT_JAG_TS_MAX + 1) * 4 + 64 * (bv + 1) * 4 + 64 * (bv + 4);
    int aux = hstu ? RT_JAG_RAB_SMEM + (ko ? 0 : scratch) : (ko ? 4 * bv * 4 : 0);
    return main_b + aux;
}
static int rt_jag_bwd5_smem(int D) {
    /* sK + sV (2*128*D bf16) + sQO[2] (4*64*D bf16) + sPdS (64*128 bf16) + vlse[2][64] + vdel[2][64] (f32) */
    return (2 * 128 * D + 4 * 64 * D + 64 * 128) * 2 + 4 * 64 * 4;
}

/* Exact log time-bucket thresholds: thr[k] = smallest integer a >= 2 with floor(ln((double)a) / div) >= k
 * (UINT64_MAX when no int64 |dt| reaches bucket k). The predicate is monotone in a and in k, so each
 * threshold is a 64-step binary search (bounded, no wrap-around); results are cached per (NB, div). */
static bool rt_jag_ts_reach(uint64_t a, int k, double div) {
    return floor(log((double)a) / div) >= (double)k;
}
static void rt_jag_ts_thresholds(int NB, double div, uint64_t *thr) {
    thr[0] = 0;
    for (int k = 1; k <= RT_JAG_TS_MAX + 1; ++k) thr[k] = UINT64_MAX;
    for (int k = 1; k <= NB; ++k) {
        if (!rt_jag_ts_reach(UINT64_MAX, k, div)) break;
        if (rt_jag_ts_reach(2u, k, div)) {
            thr[k] = 2u;
            continue;
        }
        uint64_t lo = 2u, hi = UINT64_MAX; /* reach(lo) false, reach(hi) true */
        while (hi - lo > 1u) {
            uint64_t mid = lo + (hi - lo) / 2u;
            if (rt_jag_ts_reach(mid, k, div)) hi = mid; else lo = mid;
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
        st->cu.cuDeviceGetAttribute(&v, 97 /* MAX_SHARED_MEMORY_PER_BLOCK_OPTIN */, st->cu.dev) == CUDA_SUCCESS &&
        v > js->optin_smem && js->set_attr)
        js->optin_smem = v;
    js->num_sms = 108;
    if (st->cu.cuDeviceGetAttribute &&
        st->cu.cuDeviceGetAttribute(&v, 16 /* MULTIPROCESSOR_COUNT */, st->cu.dev) == CUDA_SUCCESS && v > 0 && v < 4096)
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
    if (smem > 48 * 1024) {
        if (smem > optin || !set_attr || set_attr(*out, 8 /* MAX_DYNAMIC_SHARED_SIZE_BYTES */, smem) != CUDA_SUCCESS) {
            rt_jag_err(errcode, "ERR_UNSUPPORTED", errbuf, errsz, "%s needs %d bytes of shared memory (opt-in %d)",
                       name, smem, optin);
            return false;
        }
    }
    return true;
}
#endif

/* Loads one module group (JIT once per session); never during CUDA Graph capture. */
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
    CUjit_option opts[2] = {5 /* CU_JIT_ERROR_LOG_BUFFER */, 6 /* CU_JIT_ERROR_LOG_BUFFER_SIZE_BYTES */};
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
            /* norm backward stages 2 * N floats for the gamma/beta reduction */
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
            ok = rt_jag_fn(st, mod, name, rt_jag_fwd_smem(bf, D, 0), js->optin_smem, js->set_attr,
                           &js->fa_fwd[bf][d128], errcode, errbuf, errsz);
            snprintf(name, sizeof(name), "jag_hstu_fwd_%s_d%d", tn, D);
            ok = ok && rt_jag_fn(st, mod, name, rt_jag_fwd_smem(bf, D, 1), js->optin_smem, js->set_attr,
                                 &js->hstu_fwd[bf][d128], errcode, errbuf, errsz);
        } else {
            snprintf(name, sizeof(name), "jag_fa_dq_%s_d%d", tn, D);
            ok = rt_jag_fn(st, mod, name, rt_jag_bwd_smem(bf, D, 0, 0), js->optin_smem, js->set_attr,
                           &js->fa_dq[bf][d128], errcode, errbuf, errsz);
            snprintf(name, sizeof(name), "jag_fa_dkv_%s_d%d", tn, D);
            ok = ok && rt_jag_fn(st, mod, name, rt_jag_bwd_smem(bf, D, 0, 1), js->optin_smem, js->set_attr,
                                 &js->fa_dkv[bf][d128], errcode, errbuf, errsz);
            snprintf(name, sizeof(name), "jag_hstu_dq_%s_d%d", tn, D);
            ok = ok && rt_jag_fn(st, mod, name, rt_jag_bwd_smem(bf, D, 1, 0), js->optin_smem, js->set_attr,
                                 &js->hstu_dq[bf][d128], errcode, errbuf, errsz);
            snprintf(name, sizeof(name), "jag_hstu_dkv_%s_d%d", tn, D);
            ok = ok && rt_jag_fn(st, mod, name, rt_jag_bwd_smem(bf, D, 1, 1), js->optin_smem, js->set_attr,
                                 &js->hstu_dkv[bf][d128], errcode, errbuf, errsz);
            if (bf) {
                snprintf(name, sizeof(name), "jag_fa_bwd5_bf16_d%d", D);
                ok = ok && rt_jag_fn(st, mod, name, rt_jag_bwd5_smem(D), js->optin_smem, js->set_attr,
                                     &js->fa_bwd5[d128], errcode, errbuf, errsz);
            }
        }
    }
    if (!ok) {
        st->cu.cuModuleUnload(mod);
        return false;
    }
    js->mod[g] = mod;
    return true;
#endif
}

static int rt_jag_group(int bf, int D, int bwd) {
    return 1 + 2 * (2 * bf + (D == 128)) + bwd;
}

/* True while s can still queue work: the current, default or comm stream, or a STREAM_CREATE stream that
 * STREAM_FREE has not destroyed. Every stream the runtime switches to comes from that set. */
static bool rt_jag_stream_live(const RtState *st, CUstream s) {
    const RtCudaStreamsState *ss = (const RtCudaStreamsState *)st->streams_state;
    if (!ss || s == st->cu.stream || s == ss->default_stream || rt_streams_is_comm(ss, s))
        return true;
    for (int i = 1; i < RT_MAX_STREAMS; ++i)
        if (ss->stream_used[i] && ss->streams[i] == s) return true;
    return false;
}

/* Releases the workspaces of destroyed streams (STREAM_FREE synchronizes a stream before destroying it, so
 * none of their work is pending). A buffer a live CUDA Graph may reference is retired instead, or kept when
 * the retire list is full. Without this, STREAM_CREATE/STREAM_FREE churn exhausted the RT_JAG_MAX_WS table
 * (every later jagged call on a new stream failed ERR_OOM) and leaked one workspace per freed stream. */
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
        js->ws[i].ptr = 0;
        js->ws[i].bytes = 0;
        js->ws[i].uses = (RtGraphUses){0, 0};
    }
}

/* Grow-only workspace (tile maps + FA delta) of the current stream. Work queued on one stream never
 * shares scratch with another stream. A replaced buffer is freed after syncing its own stream when no
 * live CUDA Graph was captured with it; otherwise it is retired until those graphs are gone (captured
 * launches keep its address). */
static bool rt_jag_ws(RtState *st, RtJagState *js, size_t need, CUdeviceptr *out, char *errcode, char *errbuf,
                      size_t errsz) {
    /* Once no live CUDA Graph captured with a retired buffer remains, nothing can replay into it: free it (cuMemFree
     * waits for any eager work still queued on it), so stream churn under a long-lived graph cannot pin the retire
     * list (C4 X-1: an unrelated live graph used to keep every retired buffer until it died). */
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
        /* reuse an empty slot (failed allocation) before claiming a new one */
        int f = 0;
        while (f < js->n_ws && js->ws[f].ptr) ++f;
        if (f == js->n_ws) {
            if (js->n_ws >= RT_JAG_MAX_WS) {
                rt_jag_err(errcode, "ERR_OOM", errbuf, errsz, "jagged attention used on too many streams (max %d)",
                           RT_JAG_MAX_WS);
                return false;
            }
            js->n_ws++;
        }
        e = f;
        js->ws[e].stream = st->cu.stream;
        js->ws[e].ptr = 0;
        js->ws[e].bytes = 0;
        js->ws[e].uses = (RtGraphUses){0, 0};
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
            if (rt_cuda_sync_quiesced(st) != CUDA_SUCCESS) { /* poisons the session on failure */
                rt_jag_err(errcode, "ERR_CUDA", errbuf, errsz, "jagged workspace sync failed");
                return false;
            }
            rt_cuda_free_quiesced(st, js->ws[e].ptr);
        }
        js->ws[e].ptr = 0;
        js->ws[e].uses = (RtGraphUses){0, 0};
    }
    size_t alloc;
    if (need > ((size_t)16 << 20)) {
        if (need > SIZE_MAX - (((size_t)1 << 20) - 1u)) {
            js->ws[e].bytes = 0;
            rt_jag_err(errcode, "ERR_OOM", errbuf, errsz, "jagged workspace size overflow (%zu)", need);
            return false;
        }
        alloc = (need + (((size_t)1 << 20) - 1u)) & ~(((size_t)1 << 20) - 1u);
    } else {
        alloc = js->ws[e].bytes ? js->ws[e].bytes * 2u : (size_t)1 << 20;
        while (alloc < need) alloc *= 2u;
    }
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

static size_t rt_jag_ws_total(const RtJagState *js) {
    size_t t = 0;
    for (int i = 0; js && i < js->n_ws; ++i) t += js->ws[i].bytes;
    return t;
}

static size_t rt_jag_align(size_t x) {
    if (x > SIZE_MAX - 255u) return SIZE_MAX;
    return (x + 255u) & ~(size_t)255u;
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

static bool rt_jag_zero(RtState *st, RtSlot *s, char *errcode, char *errbuf, size_t errsz) {
    if (!s || s->numel == 0) return true;
    if (st->cu.cuMemsetD32Async(s->dev_ptr, 0u, (size_t)s->numel, st->cu.stream) != CUDA_SUCCESS) {
        rt_jag_err(errcode, "ERR_CUDA", errbuf, errsz, "jagged gradient memset failed");
        return false;
    }
    return true;
}

/* ---------------------------------------------------------------------------
 * Argument parsing
 * ------------------------------------------------------------------------- */
typedef struct {
    uint64_t h;
    RtSlot *s;
} RtJagRef;

/* Resolves a handle token; "0" means absent (allowed only when optional). */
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

/* Optional key=value arguments shared by the HSTU and LayerNorm verbs. */
enum {
    RJ_POS_W, RJ_TS_W, RJ_TS, RJ_TS_Q, RJ_DPOS_W, RJ_DTS_W, RJ_U, RJ_Y, RJ_MEAN, RJ_RSTD, RJ_GAMMA, RJ_BETA,
    RJ_ATTN, RJ_DY, RJ_DU, RJ_DGAMMA, RJ_DBETA, RJ_NREF
};
static const char *const rt_jag_ref_keys[RJ_NREF] = {"pos_w", "ts_w", "ts", "ts_q", "dpos_w", "dts_w", "u", "y",
                                                     "mean", "rstd", "gamma", "beta", "attn", "dy", "du",
                                                     "dgamma", "dbeta"};
typedef struct {
    RtJagRef r[RJ_NREF];
    int P, NB;
    double ts_div, eps, pad;
    bool has_P, has_NB, has_eps, has_pad, has_div;
} RtJagOpts;

static bool rt_jag_opts(RtState *st, char **toks, int from, int ntoks, unsigned allowed, RtJagOpts *o,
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
        size_t kl = (size_t)(eq - toks[i]);
        const char *val = eq + 1;
        bool done = false;
        for (int k = 0; k < RJ_NREF && !done; ++k) {
            if (strlen(rt_jag_ref_keys[k]) == kl && strncmp(toks[i], rt_jag_ref_keys[k], kl) == 0) {
                if (!(allowed & (1u << k))) break;
                if (o->r[k].h) {
                    rt_jag_err(errcode, "ERR_PARSE", errbuf, errsz, "duplicate key '%s'", rt_jag_ref_keys[k]);
                    return false;
                }
                if (!rt_jag_ref(st, val, true, rt_jag_ref_keys[k], &o->r[k], errcode, errbuf, errsz)) return false;
                done = true;
            }
        }
        if (done) continue;
        double v = 0.0;
        bool okv = rt_jag_parse_f(val, &v);
        if (kl == 1 && toks[i][0] == 'P' && (allowed & (1u << RJ_POS_W)) && okv && v == floor(v) && !o->has_P) {
            o->P = (int)fmax(fmin(v, 1e9), -1.0);
            o->has_P = true;
        } else if (kl == 2 && strncmp(toks[i], "NB", 2) == 0 && (allowed & (1u << RJ_TS_W)) && okv && v == floor(v) &&
                   !o->has_NB) {
            o->NB = (int)fmax(fmin(v, 1e9), -1.0);
            o->has_NB = true;
        } else if (kl == 6 && strncmp(toks[i], "ts_div", 6) == 0 && (allowed & (1u << RJ_TS_W)) && okv && !o->has_div) {
            o->ts_div = v;
            o->has_div = true;
        } else if (kl == 3 && strncmp(toks[i], "eps", 3) == 0 && okv && !o->has_eps) {
            o->eps = v;
            o->has_eps = true;
        } else {
            rt_jag_err(errcode, "ERR_PARSE", errbuf, errsz, "unknown, duplicate or invalid option '%.40s'", toks[i]);
            return false;
        }
    }
    return true;
}

static bool rt_jag_check(bool cond, const char *msg, char *errcode, char *errbuf, size_t errsz) {
    if (!cond) rt_jag_err(errcode, "ERR_INVALID_ARG", errbuf, errsz, "%s", msg);
    return cond;
}

/* Aliasing guard: no output may overlap (or be) an input, and outputs must be pairwise disjoint. */
static bool rt_jag_overlap(const RtSlot *a, const RtSlot *b) {
    if (a == b) return true;
    CUdeviceptr a0 = a->dev_ptr, a1 = a0 + a->nbytes, b0 = b->dev_ptr, b1 = b0 + b->nbytes;
    return a0 < b1 && b0 < a1;
}
static bool rt_jag_no_alias(RtSlot *const *outs, int nout, RtSlot *const *ins, int nin, char *errcode, char *errbuf,
                            size_t errsz) {
    for (int i = 0; i < nout; ++i) {
        if (!outs[i]) continue;
        for (int j = 0; j < nin; ++j) {
            if (ins[j] && rt_jag_overlap(outs[i], ins[j])) {
                rt_jag_err(errcode, "ERR_INVALID_ARG", errbuf, errsz, "jagged attention output aliases an input");
                return false;
            }
        }
        for (int j = i + 1; j < nout; ++j) {
            if (outs[j] && rt_jag_overlap(outs[i], outs[j])) {
                rt_jag_err(errcode, "ERR_INVALID_ARG", errbuf, errsz, "jagged attention outputs alias each other");
                return false;
            }
        }
    }
    return true;
}

/* Shared shape validation for [total, H, D] attention operands. */
typedef struct {
    int bf, D, Hq, Hkv, B, total_q, total_k;
} RtJagShape;

static bool rt_jag_shape(RtSlot *q, RtSlot *k, RtSlot *v, RtSlot *cu_q, RtSlot *cu_k, int Hq, int Hkv, int D,
                         RtJagShape *sh, char *errcode, char *errbuf, size_t errsz) {
    if (!rt_jag_check(q->dtype == DT_F32 || q->dtype == DT_BF16, "q/k/v must be f32 or bf16", errcode, errbuf, errsz) ||
        !rt_jag_check(k->dtype == q->dtype && v->dtype == q->dtype, "q/k/v dtypes differ", errcode, errbuf, errsz) ||
        !rt_jag_check(D == 64 || D == 128, "head dim D must be 64 or 128", errcode, errbuf, errsz) ||
        !rt_jag_check(Hq > 0 && Hkv > 0 && Hq <= 65535 && Hq % Hkv == 0, "need Hq % Hkv == 0, 0 < Hq <= 65535",
                      errcode, errbuf, errsz) ||
        !rt_jag_check(cu_q->dtype == DT_I32 && cu_k->dtype == DT_I32 && cu_q->numel >= 1 && cu_q->numel == cu_k->numel,
                      "cu_seqlens must be i32 [B+1] (q and k with equal B)", errcode, errbuf, errsz))
        return false;
    int64_t rq = (int64_t)Hq * D, rk = (int64_t)Hkv * D;
    if (!rt_jag_check(q->numel % rq == 0 && k->numel % rk == 0 && v->numel == k->numel,
                      "q must be [total_q, Hq, D] and k/v [total_k, Hkv, D]", errcode, errbuf, errsz))
        return false;
    int64_t tq = q->numel / rq, tk = k->numel / rk, B = cu_q->numel - 1;
    int64_t l0 = (tq + 63) / 64 + B, l1 = (tk + 63) / 64 + B;
    if (!rt_jag_check(tq <= (int64_t)INT32_MAX - 4096 && tk <= (int64_t)INT32_MAX - 4096 && B <= (int64_t)INT32_MAX / 4 &&
                          l0 <= (int64_t)INT32_MAX / 2 && l1 <= (int64_t)INT32_MAX / 2 &&
                          l0 <= (int64_t)INT32_MAX / Hq && l1 <= (int64_t)INT32_MAX / Hkv,
                      "jagged sizes overflow 32-bit token or grid indexing", errcode, errbuf, errsz))
        return false;
    sh->bf = q->dtype == DT_BF16;
    sh->D = D;
    sh->Hq = Hq;
    sh->Hkv = Hkv;
    sh->B = (int)B;
    sh->total_q = (int)tq;
    sh->total_k = (int)tk;
    return true;
}

/* Builds the heaviest-first (sequence, tile) maps into the workspace prefix; returns extra offset.
 * nmaps: 1 = query map only, 2 = query (64) + key (64), 3 = query (64) + key (128, for 5-GEMM bwd5). */
static bool rt_jag_maps(RtState *st, RtJagState *js, const RtJagShape *sh, RtSlot *cu_q, RtSlot *cu_k, int causal,
                        int nmaps, size_t extra, CUdeviceptr *map0, int *len0, CUdeviceptr *map1, int *len1,
                        CUdeviceptr *extra_ptr, char *errcode, char *errbuf, size_t errsz) {
    int mode1 = (nmaps == 3) ? 2 : 1;
    int nm = (nmaps > 1) ? 2 : 1;
    int l0 = (sh->total_q + 63) / 64 + sh->B;
    int l1 = (mode1 == 2) ? ((sh->total_k + 127) / 128 + sh->B) : ((sh->total_k + 63) / 64 + sh->B);
    size_t b0 = rt_jag_align((size_t)(l0 > 0 ? l0 : 1) * 8u);
    size_t b1 = nm > 1 ? rt_jag_align((size_t)(l1 > 0 ? l1 : 1) * 8u) : 0;
    size_t need = 0;
    if (__builtin_add_overflow(b0, b1, &need) || __builtin_add_overflow(need, extra, &need)) {
        rt_jag_err(errcode, "ERR_INVALID_ARG", errbuf, errsz, "jagged workspace size overflow");
        return false;
    }
    CUdeviceptr ws = 0;
    if (!rt_jag_ws(st, js, need, &ws, errcode, errbuf, errsz)) return false;
    *map0 = ws;
    *len0 = l0;
    if (map1) {
        *map1 = ws + b0;
        *len1 = l1;
    }
    if (extra_ptr) *extra_ptr = ws + b0 + b1;
    if (l0 == 0 && (nm == 1 || l1 == 0)) return true; /* empty batch: nothing to schedule */
    RtJagMapParams mp;
    memset(&mp, 0, sizeof(mp));
    mp.cu_q = cu_q->dev_ptr;
    mp.cu_k = cu_k->dev_ptr;
    mp.map0 = *map0;
    mp.map1 = nm > 1 ? *map1 : *map0;
    mp.B = sh->B;
    mp.total_q = sh->total_q;
    mp.total_k = sh->total_k;
    mp.causal = (causal & 1) | (st->deterministic ? 2 : 0);
    mp.mode0 = 0;
    mp.mode1 = mode1;
    mp.len0 = l0;
    mp.len1 = nm > 1 ? l1 : l0;
    return rt_jag_launch(st, js->tile_map, (unsigned)nm, 1, 1024, 0, &mp, "JAGGED tile map", errcode, errbuf, errsz);
}

/* ---------------------------------------------------------------------------
 * Relative attention bias (HSTU): position table pos_w [h_rab, 2P-1] and log time-bucket
 * table ts_w [h_rab, NB+1] (f32) with i64 timestamps ts (keys) / ts_q (queries, default ts).
 * ------------------------------------------------------------------------- */
static bool rt_jag_rab(RtJagState *js, const RtJagOpts *o, int H, int total, RtJagAttnParams *p, bool grad,
                       char *errcode, char *errbuf, size_t errsz) {
    RtSlot *pw = o->r[RJ_POS_W].s, *tw = o->r[RJ_TS_W].s, *ts = o->r[RJ_TS].s;
    RtSlot *tq = o->r[RJ_TS_Q].s ? o->r[RJ_TS_Q].s : ts;
    int hr_pos = 0, hr_ts = 0;
    if (pw) {
        if (!rt_jag_check(o->has_P && o->P >= 1 && o->P <= (1 << 28), "pos_w needs P=<max relative distance >= 1>",
                          errcode, errbuf, errsz) ||
            !rt_jag_check(pw->dtype == DT_F32, "pos_w must be f32", errcode, errbuf, errsz))
            return false;
        int64_t w = 2 * (int64_t)o->P - 1;
        hr_pos = pw->numel == w ? 1 : (pw->numel == w * H ? H : 0);
        if (!rt_jag_check(hr_pos != 0, "pos_w must be [1 or H, 2P-1]", errcode, errbuf, errsz)) return false;
        p->pos_w = pw->dev_ptr;
        p->P = o->P;
    }
    if (tw) {
        if (!rt_jag_check(o->has_NB && o->NB >= 0 && o->NB <= RT_JAG_TS_MAX, "ts_w needs NB=<0..255>", errcode,
                          errbuf, errsz) ||
            !rt_jag_check(tw->dtype == DT_F32, "ts_w must be f32", errcode, errbuf, errsz) ||
            !rt_jag_check(o->ts_div >= 0.01 && o->ts_div <= 100.0, "ts_div must be in [0.01, 100]", errcode, errbuf,
                          errsz) ||
            !rt_jag_check(ts && ts->dtype == DT_I64 && ts->numel == total && tq->dtype == DT_I64 && tq->numel == total,
                          "ts_w needs i64 timestamps ts=[total] (and optional ts_q=[total])", errcode, errbuf, errsz))
            return false;
        int64_t w = (int64_t)o->NB + 1;
        hr_ts = tw->numel == w ? 1 : (tw->numel == w * H ? H : 0);
        if (!rt_jag_check(hr_ts != 0, "ts_w must be [1 or H, NB+1]", errcode, errbuf, errsz)) return false;
        p->ts_w = tw->dev_ptr;
        p->ts_k = ts->dev_ptr;
        p->ts_q = tq->dev_ptr;
        p->NB = o->NB;
        p->ts_scale = (float)(0.6931471805599453 / o->ts_div);
        if (!js->ts_valid || js->ts_nb != o->NB || js->ts_div != o->ts_div) {
            rt_jag_ts_thresholds(o->NB, o->ts_div, js->ts_thr);
            js->ts_nb = o->NB;
            js->ts_div = o->ts_div;
            js->ts_valid = true;
        }
        memcpy(p->ts_thr, js->ts_thr, sizeof(p->ts_thr));
    } else if (!rt_jag_check(!ts && !o->r[RJ_TS_Q].s, "ts/ts_q given without ts_w", errcode, errbuf, errsz)) {
        return false;
    }
    if (!rt_jag_check(!(pw && tw) || hr_pos == hr_ts, "pos_w and ts_w must share the head count", errcode, errbuf,
                      errsz))
        return false;
    p->h_rab = (hr_pos ? hr_pos : (hr_ts ? hr_ts : 1)) == 1 ? 1 : H;
    if (grad) {
        RtSlot *dpw = o->r[RJ_DPOS_W].s, *dtw = o->r[RJ_DTS_W].s;
        if (!rt_jag_check(!dpw || (pw && dpw->dtype == DT_F32 && dpw->numel == pw->numel),
                          "dpos_w must match pos_w (f32)", errcode, errbuf, errsz) ||
            !rt_jag_check(!dtw || (tw && dtw->dtype == DT_F32 && dtw->numel == tw->numel),
                          "dts_w must match ts_w (f32)", errcode, errbuf, errsz))
            return false;
        p->dpos_w = dpw ? dpw->dev_ptr : 0;
        p->dts_w = dtw ? dtw->dev_ptr : 0;
        p->rab_grad = (dpw || dtw) ? 1 : 0;
    }
    return true;
}

/* ---------------------------------------------------------------------------
 * Row LayerNorm (+ optional SiLU(U) gate): validation is separate from the launch so fused verbs
 * can reject bad arguments before any kernel is queued.
 * ------------------------------------------------------------------------- */
typedef struct {
    RtSlot *x, *y, *u, *gamma, *beta, *mean, *rstd;      /* forward */
    RtSlot *dy, *dx, *du, *dgamma, *dbeta;               /* backward */
    int N;
    double eps;
    int64_t rows;
} RtJagNorm;

static bool rt_jag_norm_check(const RtJagState *js, RtJagNorm *n, bool bwd, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *x = n->x;
    int N = n->N;
    if (!rt_jag_check(x->dtype == DT_F32 || x->dtype == DT_BF16, "layernorm x must be f32 or bf16", errcode, errbuf,
                      errsz) ||
        !rt_jag_check(N > 0 && x->numel % N == 0, "layernorm x must be [rows, N]", errcode, errbuf, errsz) ||
        !rt_jag_check(N <= RT_JAG_NORM_MAX_ROW, "layernorm N must be <= 2^31 - 4097", errcode, errbuf, errsz) ||
        !rt_jag_check(!n->u || (n->u->dtype == x->dtype && n->u->numel == x->numel), "gate u must match x", errcode,
                      errbuf, errsz) ||
        !rt_jag_check(!n->gamma || (n->gamma->dtype == DT_F32 && n->gamma->numel == N), "gamma must be f32 [N]",
                      errcode, errbuf, errsz) ||
        !rt_jag_check(!n->beta || (n->beta->dtype == DT_F32 && n->beta->numel == N), "beta must be f32 [N]", errcode,
                      errbuf, errsz))
        return false;
    n->rows = x->numel / N;
    int64_t rows = n->rows;
    if (!rt_jag_check((rows + 7) / 8 <= INT32_MAX, "too many layernorm rows", errcode, errbuf, errsz)) return false;
    if (!bwd) {
        if (!rt_jag_check(n->y && n->y->dtype == x->dtype && n->y->numel == x->numel, "layernorm y must match x",
                          errcode, errbuf, errsz) ||
            !rt_jag_check(n->eps > 0.0 && n->eps < 1.0, "eps must be in (0, 1)", errcode, errbuf, errsz) ||
            !rt_jag_check((!n->mean || (n->mean->dtype == DT_F32 && n->mean->numel == rows)) &&
                              (!n->rstd || (n->rstd->dtype == DT_F32 && n->rstd->numel == rows)),
                          "mean/rstd must be f32 [rows]", errcode, errbuf, errsz))
            return false;
        RtSlot *outs[3] = {n->y, n->mean, n->rstd}, *ins[4] = {x, n->u, n->gamma, n->beta};
        return rt_jag_no_alias(outs, 3, ins, 4, errcode, errbuf, errsz);
    }
    if (!rt_jag_check(n->dy && n->dx && n->dy->dtype == x->dtype && n->dy->numel == x->numel &&
                          n->dx->dtype == x->dtype && n->dx->numel == x->numel,
                      "dy/dx must match x", errcode, errbuf, errsz) ||
        !rt_jag_check(!n->du || (n->u && n->du->dtype == x->dtype && n->du->numel == x->numel),
                      "du needs u and must match x", errcode, errbuf, errsz) ||
        !rt_jag_check(!n->dgamma || (n->dgamma->dtype == DT_F32 && n->dgamma->numel == N), "dgamma must be f32 [N]",
                      errcode, errbuf, errsz) ||
        !rt_jag_check(!n->dbeta || (n->dbeta->dtype == DT_F32 && n->dbeta->numel == N), "dbeta must be f32 [N]",
                      errcode, errbuf, errsz) ||
        !rt_jag_check(n->mean && n->rstd && n->mean->dtype == DT_F32 && n->mean->numel == rows &&
                          n->rstd->dtype == DT_F32 && n->rstd->numel == rows,
                      "mean/rstd must be f32 [rows]", errcode, errbuf, errsz))
        return false;
    bool red = n->dgamma || n->dbeta;
    if (!rt_jag_check(!red || (N <= RT_JAG_NORM_MAX_N && (int64_t)N * 8 <= (int64_t)(js ? js->norm_bwd_smem : 0)),
                      "N too large for the dgamma/dbeta reduction", errcode, errbuf, errsz))
        return false;
    RtSlot *outs[4] = {n->dx, n->du, n->dgamma, n->dbeta};
    RtSlot *ins[7] = {x, n->dy, n->mean, n->rstd, n->u, n->gamma, n->beta};
    return rt_jag_no_alias(outs, 4, ins, 7, errcode, errbuf, errsz);
}

/* Deterministic chunk count and workspace bytes for LayerNorm dgamma/dbeta reduction. */
static int rt_jag_norm_det_chunks(int64_t rows) {
    if (rows <= 512) return 1;
    int64_t c = (rows + 255) / 256;
    if (c > 64) c = 64;
    return (int)c;
}

static size_t rt_jag_norm_det_ws(const RtJagNorm *n, bool det) {
    if (!det || n->rows <= 0 || (!n->dgamma && !n->dbeta)) return 0;
    int n_chunks = rt_jag_norm_det_chunks(n->rows);
    if (n_chunks <= 1) return 0;
    size_t one = rt_jag_align((size_t)n_chunks * (size_t)n->N * 4u);
    return (n->dgamma ? one : 0u) + (n->dbeta ? one : 0u);
}

/* Launches a validated LayerNorm (fwd, or bwd with dgamma/dbeta cleared first).
 * det_ws is an optional pre-allocated workspace slice for deterministic multi-chunk dgamma/dbeta. */
static bool rt_jag_norm_launch(RtState *st, RtJagState *js, const RtJagNorm *n, bool bwd, CUdeviceptr det_ws,
                               char *errcode, char *errbuf, size_t errsz) {
    if (bwd && (!rt_jag_zero(st, n->dgamma, errcode, errbuf, errsz) || !rt_jag_zero(st, n->dbeta, errcode, errbuf, errsz)))
        return false;
    if (n->rows == 0) return true;
    RtJagNormParams p;
    memset(&p, 0, sizeof(p));
    p.x = n->x->dev_ptr;
    p.u = n->u ? n->u->dev_ptr : 0;
    p.gamma = n->gamma ? n->gamma->dev_ptr : 0;
    p.beta = n->beta ? n->beta->dev_ptr : 0;
    p.mean = n->mean ? n->mean->dev_ptr : 0;
    p.rstd = n->rstd ? n->rstd->dev_ptr : 0;
    p.rows = n->rows;
    p.N = n->N;
    int64_t blocks = (n->rows + 7) / 8;
    int bf = n->x->dtype == DT_BF16;
    if (!bwd) {
        p.y = n->y->dev_ptr;
        p.eps = (float)n->eps;
        return rt_jag_launch(st, js->norm_fwd[bf], (unsigned)blocks, 1, 256, 0, &p, "JAGGED layernorm fwd", errcode,
                             errbuf, errsz);
    }
    bool red = n->dgamma || n->dbeta;
    bool det_red = red && st->deterministic;
    p.dy = n->dy->dev_ptr;
    p.dx = n->dx->dev_ptr;
    p.du = n->du ? n->du->dev_ptr : 0;
    p.dgamma = n->dgamma ? n->dgamma->dev_ptr : 0;
    p.dbeta = n->dbeta ? n->dbeta->dev_ptr : 0;
    p.det = det_red ? 1 : 0;
    int64_t cap = (int64_t)js->num_sms * 4;
    if (blocks > cap) blocks = cap;
    if (!rt_jag_launch(st, js->norm_bwd[bf], (unsigned)blocks, 1, 256, (red && !det_red) ? (unsigned)(n->N * 8) : 0, &p,
                       "JAGGED layernorm bwd", errcode, errbuf, errsz))
        return false;
    if (!det_red) return true;
    int n_chunks = rt_jag_norm_det_chunks(n->rows);
    size_t one = rt_jag_align((size_t)n_chunks * (size_t)n->N * 4u);
    CUdeviceptr part_g = 0, part_b = 0;
    if (n_chunks > 1) {
        CUdeviceptr ws = det_ws;
        if (!ws) {
            size_t need = (n->dgamma ? one : 0u) + (n->dbeta ? one : 0u);
            if (!rt_jag_ws(st, js, need, &ws, errcode, errbuf, errsz)) return false;
        }
        size_t off = 0;
        if (n->dgamma) { part_g = ws + off; off += one; }
        if (n->dbeta) { part_b = ws + off; }
    }
    RtJagNormPartParams pp;
    memset(&pp, 0, sizeof(pp));
    pp.np = p;
    pp.part_g = part_g;
    pp.part_b = part_b;
    pp.n_chunks = n_chunks;
    unsigned gx = (unsigned)((n->N + 255) / 256);
    if (!rt_jag_launch(st, js->norm_bwd_part[bf], gx, (unsigned)n_chunks, 256, 0, &pp,
                       "JAGGED layernorm bwd det part", errcode, errbuf, errsz))
        return false;
    if (n_chunks > 1) {
        if (n->dgamma) {
            RtJagRedParams rp = {part_g, p.dgamma, 1, 1, n_chunks, n->N};
            if (!rt_jag_launch(st, js->reduce_cta, gx, 1, 256, 0, &rp, "JAGGED layernorm bwd det reduce g",
                               errcode, errbuf, errsz))
                return false;
        }
        if (n->dbeta) {
            RtJagRedParams rp = {part_b, p.dbeta, 1, 1, n_chunks, n->N};
            if (!rt_jag_launch(st, js->reduce_cta, gx, 1, 256, 0, &rp, "JAGGED layernorm bwd det reduce b",
                               errcode, errbuf, errsz))
                return false;
        }
    }
    return true;
}

/* Loads the core module plus the attention group (or just core when g < 0). */
static RtJagState *rt_jag_ready(RtState *st, int g, char *errcode, char *errbuf, size_t errsz) {
    RtJagState *js = rt_jag_state(st, errcode, errbuf, errsz);
    if (!js || !rt_jag_load(st, js, 0, errcode, errbuf, errsz)) return NULL;
    if (g >= 0 && !rt_jag_load(st, js, g, errcode, errbuf, errsz)) return NULL;
    return js;
}

/* ---------------------------------------------------------------------------
 * Verb implementations. Every argument is validated before the first launch; once any work has
 * been queued (st->poisoned is then set on a later failure) the verb either completes or poisons.
 * ------------------------------------------------------------------------- */
static bool rt_jag_fa_fwd(RtState *st, char **t, char *errcode, char *errbuf, size_t errsz) {
    RtJagRef q, k, v, cq, ck, o, lse;
    int Hq = 0, Hkv = 0, D = 0, causal = 0;
    double scale = 0.0;
    if (!rt_jag_ref(st, t[0], false, "q", &q, errcode, errbuf, errsz) ||
        !rt_jag_ref(st, t[1], false, "k", &k, errcode, errbuf, errsz) ||
        !rt_jag_ref(st, t[2], false, "v", &v, errcode, errbuf, errsz) ||
        !rt_jag_ref(st, t[3], false, "cu_seqlens_q", &cq, errcode, errbuf, errsz) ||
        !rt_jag_ref(st, t[4], false, "cu_seqlens_k", &ck, errcode, errbuf, errsz) ||
        !rt_jag_ref(st, t[5], false, "out", &o, errcode, errbuf, errsz) ||
        !rt_jag_ref(st, t[6], true, "lse", &lse, errcode, errbuf, errsz))
        return false;
    if (!rt_parse_int(t[7], &Hq) || !rt_parse_int(t[8], &Hkv) || !rt_parse_int(t[9], &D) ||
        !rt_jag_parse_f(t[10], &scale) || !rt_parse_int(t[11], &causal) || (causal != 0 && causal != 1)) {
        rt_jag_err(errcode, "ERR_PARSE", errbuf, errsz, "FLASH_ATTN_VARLEN_FWD expects ... Hq Hkv D scale causal(0|1)");
        return false;
    }
    RtJagShape sh;
    if (!rt_jag_shape(q.s, k.s, v.s, cq.s, ck.s, Hq, Hkv, D, &sh, errcode, errbuf, errsz)) return false;
    if (!rt_jag_check(o.s->dtype == q.s->dtype && o.s->numel == q.s->numel, "out must match q", errcode, errbuf, errsz) ||
        !rt_jag_check(!lse.s || (lse.s->dtype == DT_F32 && lse.s->numel == (int64_t)Hq * sh.total_q),
                      "lse must be f32 [Hq, total_q]", errcode, errbuf, errsz) ||
        !rt_jag_check(scale > 0.0 && scale * 1.4426950408889634 < 1e30, "scale must be positive and finite", errcode,
                      errbuf, errsz))
        return false;
    RtSlot *outs[2] = {o.s, lse.s}, *ins[5] = {q.s, k.s, v.s, cq.s, ck.s};
    if (!rt_jag_no_alias(outs, 2, ins, 5, errcode, errbuf, errsz)) return false;
    RtJagState *js = rt_jag_ready(st, rt_jag_group(sh.bf, D, 0), errcode, errbuf, errsz);
    if (!js) return false;
    RtJagAttnParams *p = (RtJagAttnParams *)calloc(1, sizeof(*p));
    if (!p) {
        rt_jag_err(errcode, "ERR_OOM", errbuf, errsz, "params alloc failed");
        return false;
    }
    CUdeviceptr m0 = 0;
    int l0 = 0;
    bool ok = rt_jag_maps(st, js, &sh, cq.s, ck.s, causal, 1, 0, &m0, &l0, NULL, NULL, NULL, errcode, errbuf, errsz);
    if (ok && l0 > 0) {
        p->q = q.s->dev_ptr; p->k = k.s->dev_ptr; p->v = v.s->dev_ptr; p->o = o.s->dev_ptr;
        p->lse = lse.s ? lse.s->dev_ptr : 0;
        p->cu_q = cq.s->dev_ptr; p->cu_k = ck.s->dev_ptr; p->map = m0; p->n_map = l0;
        p->total_q = sh.total_q; p->total_k = sh.total_k; p->Hq = Hq; p->Hkv = Hkv; p->G = Hq / Hkv;
        p->causal = causal; p->scale = (float)scale; p->scale_log2 = (float)(scale * 1.4426950408889634);
        p->h_rab = 1;
        ok = rt_jag_launch(st, js->fa_fwd[sh.bf][D == 128], (unsigned)l0 * (unsigned)Hq, 1, 128,
                           (unsigned)rt_jag_fwd_smem(sh.bf, D, 0), p, "FLASH_ATTN_VARLEN_FWD", errcode, errbuf, errsz);
        if (!ok) st->poisoned = true; /* the tile map is already queued */
    }
    free(p);
    return ok;
}

static bool rt_jag_fa_bwd(RtState *st, char **t, char *errcode, char *errbuf, size_t errsz) {
    RtJagRef q, k, v, o, dout, lse, cq, ck, dq, dk, dv;
    int Hq = 0, Hkv = 0, D = 0, causal = 0;
    double scale = 0.0;
    if (!rt_jag_ref(st, t[0], false, "q", &q, errcode, errbuf, errsz) ||
        !rt_jag_ref(st, t[1], false, "k", &k, errcode, errbuf, errsz) ||
        !rt_jag_ref(st, t[2], false, "v", &v, errcode, errbuf, errsz) ||
        !rt_jag_ref(st, t[3], false, "out", &o, errcode, errbuf, errsz) ||
        !rt_jag_ref(st, t[4], false, "dout", &dout, errcode, errbuf, errsz) ||
        !rt_jag_ref(st, t[5], false, "lse", &lse, errcode, errbuf, errsz) ||
        !rt_jag_ref(st, t[6], false, "cu_seqlens_q", &cq, errcode, errbuf, errsz) ||
        !rt_jag_ref(st, t[7], false, "cu_seqlens_k", &ck, errcode, errbuf, errsz) ||
        !rt_jag_ref(st, t[8], false, "dq", &dq, errcode, errbuf, errsz) ||
        !rt_jag_ref(st, t[9], false, "dk", &dk, errcode, errbuf, errsz) ||
        !rt_jag_ref(st, t[10], false, "dv", &dv, errcode, errbuf, errsz))
        return false;
    if (!rt_parse_int(t[11], &Hq) || !rt_parse_int(t[12], &Hkv) || !rt_parse_int(t[13], &D) ||
        !rt_jag_parse_f(t[14], &scale) || !rt_parse_int(t[15], &causal) || (causal != 0 && causal != 1)) {
        rt_jag_err(errcode, "ERR_PARSE", errbuf, errsz, "FLASH_ATTN_VARLEN_BWD expects ... Hq Hkv D scale causal(0|1)");
        return false;
    }
    RtJagShape sh;
    if (!rt_jag_shape(q.s, k.s, v.s, cq.s, ck.s, Hq, Hkv, D, &sh, errcode, errbuf, errsz)) return false;
    if (!rt_jag_check(o.s->dtype == q.s->dtype && o.s->numel == q.s->numel && dout.s->dtype == q.s->dtype &&
                          dout.s->numel == q.s->numel,
                      "out/dout must match q", errcode, errbuf, errsz) ||
        !rt_jag_check(lse.s->dtype == DT_F32 && lse.s->numel == (int64_t)Hq * sh.total_q,
                      "lse must be f32 [Hq, total_q]", errcode, errbuf, errsz) ||
        !rt_jag_check(dq.s->dtype == q.s->dtype && dq.s->numel == q.s->numel && dk.s->dtype == q.s->dtype &&
                          dk.s->numel == k.s->numel && dv.s->dtype == q.s->dtype && dv.s->numel == k.s->numel,
                      "dq/dk/dv must match q/k/v", errcode, errbuf, errsz) ||
        !rt_jag_check(scale > 0.0 && scale * 1.4426950408889634 < 1e30, "scale must be positive and finite", errcode,
                      errbuf, errsz))
        return false;
    RtSlot *outs[3] = {dq.s, dk.s, dv.s};
    RtSlot *ins[8] = {q.s, k.s, v.s, o.s, dout.s, lse.s, cq.s, ck.s};
    if (!rt_jag_no_alias(outs, 3, ins, 8, errcode, errbuf, errsz)) return false;
    RtJagState *js = rt_jag_ready(st, rt_jag_group(sh.bf, D, 1), errcode, errbuf, errsz);
    if (!js) return false;
    RtJagAttnParams *p = (RtJagAttnParams *)calloc(1, sizeof(*p));
    if (!p) {
        rt_jag_err(errcode, "ERR_OOM", errbuf, errsz, "params alloc failed");
        return false;
    }
    CUdeviceptr m0 = 0, m1 = 0, dl = 0;
    int l0 = 0, l1 = 0;
    bool use_bwd5 = (sh.bf && !st->deterministic);
    size_t d_raw = 0u, dq_raw = 0u, d_elems = 0u, dq_elems = 0u, bwd_ws = 0u;
    bool ws_ok = !__builtin_mul_overflow((size_t)Hq, (size_t)sh.total_q, &d_elems) &&
                 !__builtin_mul_overflow(d_elems, (size_t)4u, &d_raw) && d_raw <= SIZE_MAX - 255u;
    size_t dbytes = ws_ok ? rt_jag_align(d_raw) : 0u;
    size_t dqbytes = 0u;
    if (ws_ok && use_bwd5) {
        ws_ok = !__builtin_mul_overflow(d_elems, (size_t)D, &dq_elems) &&
                !__builtin_mul_overflow(dq_elems, (size_t)4u, &dq_raw) && dq_raw <= SIZE_MAX - 255u;
        if (ws_ok) dqbytes = rt_jag_align(dq_raw);
    }
    if (!ws_ok || __builtin_add_overflow(dbytes, dqbytes, &bwd_ws)) {
        free(p);
        rt_jag_err(errcode, "ERR_INVALID_ARG", errbuf, errsz, "FLASH_ATTN_VARLEN_BWD workspace size overflow");
        return false;
    }
    bool ok = rt_jag_maps(st, js, &sh, cq.s, ck.s, causal, use_bwd5 ? 3 : 2, bwd_ws, &m0, &l0, &m1, &l1, &dl, errcode, errbuf, errsz);
    if (ok) {
        p->q = q.s->dev_ptr; p->k = k.s->dev_ptr; p->v = v.s->dev_ptr; p->o = o.s->dev_ptr; p->lse = lse.s->dev_ptr;
        p->dout = dout.s->dev_ptr; p->delta = dl; p->dq = dq.s->dev_ptr; p->dk = dk.s->dev_ptr; p->dv = dv.s->dev_ptr;
        p->cu_q = cq.s->dev_ptr; p->cu_k = ck.s->dev_ptr;
        p->total_q = sh.total_q; p->total_k = sh.total_k; p->Hq = Hq; p->Hkv = Hkv; p->G = Hq / Hkv;
        p->causal = causal; p->scale = (float)scale; p->scale_log2 = (float)(scale * 1.4426950408889634);
        p->h_rab = 1;
        int64_t rows = (int64_t)sh.total_q * Hq;
        if (use_bwd5) {
            CUdeviceptr dq_accum = dl + dbytes;
            if (rows > 0 && l0 > 0) {
                p->dq = dq_accum;
                ok = rt_jag_launch(st, js->delta_zero[D == 128], (unsigned)((rows + 7) / 8), 1, 256, 0, p,
                                   "FLASH_ATTN_VARLEN_BWD delta+zero", errcode, errbuf, errsz);
            }
            if (ok && l1 > 0) {
                p->map = m1; p->n_map = l1; p->dq = dq_accum;
                ok = rt_jag_launch(st, js->fa_bwd5[D == 128], (unsigned)l1 * (unsigned)Hkv, 1, 256,
                                   (unsigned)rt_jag_bwd5_smem(D), p, "FLASH_ATTN_VARLEN_BWD 5-GEMM", errcode,
                                   errbuf, errsz);
            }
            if (ok && l0 > 0) {
                p->map = m0; p->n_map = l0; p->o = dq_accum; p->dq = dq.s->dev_ptr;
                ok = rt_jag_launch(st, js->dq_conv[D == 128], (unsigned)l0 * (unsigned)Hq, 1, 128, 0, p,
                                   "FLASH_ATTN_VARLEN_BWD dQ conv", errcode, errbuf, errsz);
            }
        } else {
            if (rows > 0 && l0 > 0)
                ok = rt_jag_launch(st, js->delta[sh.bf][D == 128], (unsigned)((rows + 7) / 8), 1, 256, 0, p,
                                   "FLASH_ATTN_VARLEN_BWD delta", errcode, errbuf, errsz);
            if (ok && l0 > 0) {
                p->map = m0; p->n_map = l0;
                ok = rt_jag_launch(st, js->fa_dq[sh.bf][D == 128], (unsigned)l0 * (unsigned)Hq, 1, 128,
                                   (unsigned)rt_jag_bwd_smem(sh.bf, D, 0, 0), p, "FLASH_ATTN_VARLEN_BWD dQ", errcode,
                                   errbuf, errsz);
            }
            if (ok && l1 > 0) {
                p->map = m1; p->n_map = l1;
                ok = rt_jag_launch(st, js->fa_dkv[sh.bf][D == 128], (unsigned)l1 * (unsigned)Hkv, 1, 128,
                                   (unsigned)rt_jag_bwd_smem(sh.bf, D, 0, 1), p, "FLASH_ATTN_VARLEN_BWD dK/dV", errcode,
                                   errbuf, errsz);
            }
        }
        if (!ok) st->poisoned = true; /* a partial backward may already be queued */
    }
    free(p);
    return ok;
}

#define RT_JAG_BIT(k) (1u << (k))

static bool rt_jag_hstu_fwd(RtState *st, char **t, int nt, char *errcode, char *errbuf, size_t errsz) {
    RtJagRef q, k, v, cu, o;
    int H = 0, D = 0, causal = 0;
    double alpha = 0.0, inv_n = 0.0;
    if (!rt_jag_ref(st, t[0], false, "q", &q, errcode, errbuf, errsz) ||
        !rt_jag_ref(st, t[1], false, "k", &k, errcode, errbuf, errsz) ||
        !rt_jag_ref(st, t[2], false, "v", &v, errcode, errbuf, errsz) ||
        !rt_jag_ref(st, t[3], false, "cu_seqlens", &cu, errcode, errbuf, errsz) ||
        !rt_jag_ref(st, t[4], false, "out", &o, errcode, errbuf, errsz))
        return false;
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
    RtJagShape sh;
    if (!rt_jag_shape(q.s, k.s, v.s, cu.s, cu.s, H, H, D, &sh, errcode, errbuf, errsz)) return false;
    if (!rt_jag_check(k.s->numel == q.s->numel, "HSTU q/k/v must all be [total, H, D]", errcode, errbuf, errsz) ||
        !rt_jag_check(o.s->dtype == q.s->dtype && o.s->numel == q.s->numel, "out must match q", errcode, errbuf, errsz) ||
        !rt_jag_check(fabs(alpha) < 1e30 && fabs(inv_n) < 1e30, "alpha/inv_n must be finite", errcode, errbuf, errsz))
        return false;
    RtSlot *y = op.r[RJ_Y].s;
    bool gate = y != NULL;
    if (!rt_jag_check(gate || (!op.r[RJ_U].s && !op.r[RJ_MEAN].s && !op.r[RJ_RSTD].s && !op.r[RJ_GAMMA].s &&
                               !op.r[RJ_BETA].s && !op.has_eps),
                      "u/mean/rstd/gamma/beta/eps need y=<output>", errcode, errbuf, errsz))
        return false;
    RtSlot *outs[4] = {o.s, y, op.r[RJ_MEAN].s, op.r[RJ_RSTD].s};
    RtSlot *ins[11] = {q.s, k.s, v.s, cu.s, op.r[RJ_POS_W].s, op.r[RJ_TS_W].s, op.r[RJ_TS].s, op.r[RJ_TS_Q].s,
                       op.r[RJ_U].s, op.r[RJ_GAMMA].s, op.r[RJ_BETA].s};
    if (!rt_jag_no_alias(outs, 4, ins, 11, errcode, errbuf, errsz)) return false;
    RtJagNorm nm;
    memset(&nm, 0, sizeof(nm));
    nm.x = o.s; nm.y = y; nm.u = op.r[RJ_U].s; nm.gamma = op.r[RJ_GAMMA].s; nm.beta = op.r[RJ_BETA].s;
    nm.mean = op.r[RJ_MEAN].s; nm.rstd = op.r[RJ_RSTD].s; nm.N = H * D; nm.eps = op.eps;
    if (gate && !rt_jag_norm_check(NULL, &nm, false, errcode, errbuf, errsz)) return false;
    RtJagState *js = rt_jag_ready(st, rt_jag_group(sh.bf, D, 0), errcode, errbuf, errsz);
    if (!js) return false;
    RtJagAttnParams *p = (RtJagAttnParams *)calloc(1, sizeof(*p));
    if (!p) {
        rt_jag_err(errcode, "ERR_OOM", errbuf, errsz, "params alloc failed");
        return false;
    }
    bool ok = rt_jag_rab(js, &op, H, sh.total_q, p, false, errcode, errbuf, errsz);
    CUdeviceptr m0 = 0;
    int l0 = 0;
    ok = ok && rt_jag_maps(st, js, &sh, cu.s, cu.s, causal, 1, 0, &m0, &l0, NULL, NULL, NULL, errcode, errbuf, errsz);
    if (ok) {
        p->q = q.s->dev_ptr; p->k = k.s->dev_ptr; p->v = v.s->dev_ptr; p->o = o.s->dev_ptr;
        p->cu_q = p->cu_k = cu.s->dev_ptr; p->map = m0; p->n_map = l0;
        p->total_q = p->total_k = sh.total_q; p->Hq = p->Hkv = H; p->G = 1; p->causal = causal;
        p->alpha = (float)alpha; p->inv_n = (float)inv_n;
        if (l0 > 0)
            ok = rt_jag_launch(st, js->hstu_fwd[sh.bf][D == 128], (unsigned)l0 * (unsigned)H, 1, 128,
                               (unsigned)rt_jag_fwd_smem(sh.bf, D, 1), p, "HSTU_ATTN_FWD", errcode, errbuf, errsz);
        if (ok && gate) ok = rt_jag_norm_launch(st, js, &nm, false, 0, errcode, errbuf, errsz);
        if (!ok) st->poisoned = true;
    }
    free(p);
    return ok;
}

static bool rt_jag_hstu_bwd(RtState *st, char **t, int nt, char *errcode, char *errbuf, size_t errsz) {
    RtJagRef q, k, v, cu, dout, dq, dk, dv;
    int H = 0, D = 0, causal = 0;
    double alpha = 0.0, inv_n = 0.0;
    if (!rt_jag_ref(st, t[0], false, "q", &q, errcode, errbuf, errsz) ||
        !rt_jag_ref(st, t[1], false, "k", &k, errcode, errbuf, errsz) ||
        !rt_jag_ref(st, t[2], false, "v", &v, errcode, errbuf, errsz) ||
        !rt_jag_ref(st, t[3], false, "cu_seqlens", &cu, errcode, errbuf, errsz) ||
        !rt_jag_ref(st, t[4], false, "dout", &dout, errcode, errbuf, errsz) ||
        !rt_jag_ref(st, t[5], false, "dq", &dq, errcode, errbuf, errsz) ||
        !rt_jag_ref(st, t[6], false, "dk", &dk, errcode, errbuf, errsz) ||
        !rt_jag_ref(st, t[7], false, "dv", &dv, errcode, errbuf, errsz))
        return false;
    if (!rt_parse_int(t[8], &H) || !rt_parse_int(t[9], &D) || !rt_jag_parse_f(t[10], &alpha) ||
        !rt_jag_parse_f(t[11], &inv_n) || !rt_parse_int(t[12], &causal) || (causal != 0 && causal != 1)) {
        rt_jag_err(errcode, "ERR_PARSE", errbuf, errsz,
                   "HSTU_ATTN_BWD expects q k v cu dout dq dk dv H D alpha inv_n causal [k=v...]");
        return false;
    }
    RtJagOpts op;
    unsigned allowed = RT_JAG_BIT(RJ_POS_W) | RT_JAG_BIT(RJ_TS_W) | RT_JAG_BIT(RJ_TS) | RT_JAG_BIT(RJ_TS_Q) |
                       RT_JAG_BIT(RJ_DPOS_W) | RT_JAG_BIT(RJ_DTS_W) | RT_JAG_BIT(RJ_U) | RT_JAG_BIT(RJ_MEAN) |
                       RT_JAG_BIT(RJ_RSTD) | RT_JAG_BIT(RJ_GAMMA) | RT_JAG_BIT(RJ_BETA) | RT_JAG_BIT(RJ_ATTN) |
                       RT_JAG_BIT(RJ_DY) | RT_JAG_BIT(RJ_DU) | RT_JAG_BIT(RJ_DGAMMA) | RT_JAG_BIT(RJ_DBETA);
    if (!rt_jag_opts(st, t, 13, nt, allowed, &op, errcode, errbuf, errsz)) return false;
    RtJagShape sh;
    if (!rt_jag_shape(q.s, k.s, v.s, cu.s, cu.s, H, H, D, &sh, errcode, errbuf, errsz)) return false;
    if (!rt_jag_check(k.s->numel == q.s->numel, "HSTU q/k/v must all be [total, H, D]", errcode, errbuf, errsz) ||
        !rt_jag_check(dout.s->dtype == q.s->dtype && dout.s->numel == q.s->numel, "dout must match q", errcode, errbuf,
                      errsz) ||
        !rt_jag_check(dq.s->dtype == q.s->dtype && dq.s->numel == q.s->numel && dk.s->dtype == q.s->dtype &&
                          dk.s->numel == q.s->numel && dv.s->dtype == q.s->dtype && dv.s->numel == q.s->numel,
                      "dq/dk/dv must match q", errcode, errbuf, errsz) ||
        !rt_jag_check(fabs(alpha) < 1e30 && fabs(inv_n) < 1e30, "alpha/inv_n must be finite", errcode, errbuf, errsz))
        return false;
    RtSlot *dy = op.r[RJ_DY].s;
    bool gate = dy != NULL;
    if (!rt_jag_check(!gate || (op.r[RJ_ATTN].s && op.r[RJ_MEAN].s && op.r[RJ_RSTD].s),
                      "gated backward (dy=) needs attn=, mean=, rstd=", errcode, errbuf, errsz) ||
        !rt_jag_check(gate || (!op.r[RJ_ATTN].s && !op.r[RJ_U].s && !op.r[RJ_DU].s && !op.r[RJ_DGAMMA].s &&
                               !op.r[RJ_DBETA].s && !op.r[RJ_MEAN].s && !op.r[RJ_RSTD].s && !op.r[RJ_GAMMA].s &&
                               !op.r[RJ_BETA].s),
                      "gate options need dy=", errcode, errbuf, errsz) ||
        !rt_jag_check(!gate || (op.r[RJ_ATTN].s->dtype == q.s->dtype && op.r[RJ_ATTN].s->numel == q.s->numel),
                      "attn must match q", errcode, errbuf, errsz))
        return false;
    /* With dy= the gate backward writes d(attn) into dout, so dout is an output there. */
    RtSlot *outs[9] = {dq.s, dk.s, dv.s, op.r[RJ_DPOS_W].s, op.r[RJ_DTS_W].s, op.r[RJ_DU].s,
                       op.r[RJ_DGAMMA].s, op.r[RJ_DBETA].s, gate ? dout.s : NULL};
    RtSlot *ins[16] = {q.s, k.s, v.s, cu.s, op.r[RJ_POS_W].s, op.r[RJ_TS_W].s, op.r[RJ_TS].s, op.r[RJ_TS_Q].s,
                       op.r[RJ_ATTN].s, dy, op.r[RJ_U].s, op.r[RJ_MEAN].s, op.r[RJ_RSTD].s, op.r[RJ_GAMMA].s,
                       op.r[RJ_BETA].s, gate ? NULL : dout.s};
    if (!rt_jag_no_alias(outs, 9, ins, 16, errcode, errbuf, errsz)) return false;
    RtJagState *js = rt_jag_ready(st, rt_jag_group(sh.bf, D, 1), errcode, errbuf, errsz);
    if (!js) return false;
    RtJagNorm nm;
    memset(&nm, 0, sizeof(nm));
    nm.x = op.r[RJ_ATTN].s; nm.dy = dy; nm.dx = dout.s; nm.u = op.r[RJ_U].s; nm.du = op.r[RJ_DU].s;
    nm.gamma = op.r[RJ_GAMMA].s; nm.beta = op.r[RJ_BETA].s; nm.mean = op.r[RJ_MEAN].s; nm.rstd = op.r[RJ_RSTD].s;
    nm.dgamma = op.r[RJ_DGAMMA].s; nm.dbeta = op.r[RJ_DBETA].s; nm.N = H * D;
    if (gate && !rt_jag_norm_check(js, &nm, true, errcode, errbuf, errsz)) return false;
    RtJagAttnParams *p = (RtJagAttnParams *)calloc(1, sizeof(*p));
    if (!p) {
        rt_jag_err(errcode, "ERR_OOM", errbuf, errsz, "params alloc failed");
        return false;
    }
    bool ok = rt_jag_rab(js, &op, H, sh.total_q, p, true, errcode, errbuf, errsz);
    CUdeviceptr m0 = 0, m1 = 0, extra_ptr = 0;
    int l0 = 0, l1 = 0;
    int est_l0 = (sh.total_q + 63) / 64 + sh.B;
    bool det_rab = ok && st->deterministic && p->rab_grad && est_l0 > 0;
    size_t pos_elems = 0u, ts_elems = 0u, pos_bytes = 0u, ts_bytes = 0u, extra_bytes = 0u;
    size_t norm_det_bytes = (ok && gate) ? rt_jag_norm_det_ws(&nm, st->deterministic) : 0u;
    if (det_rab && p->dpos_w) {
        size_t tmp = 0u, raw = 0u;
        if (__builtin_mul_overflow((size_t)H, (size_t)est_l0, &tmp) ||
            __builtin_mul_overflow(tmp, (size_t)(2 * p->P - 1), &pos_elems) ||
            __builtin_mul_overflow(pos_elems, (size_t)4u, &raw) ||
            raw > SIZE_MAX - 255u) {
            rt_jag_err(errcode, "ERR_INVALID_ARG", errbuf, errsz, "HSTU_ATTN_BWD deterministic dpos_w workspace overflow");
            ok = false;
        } else {
            pos_bytes = rt_jag_align(raw);
        }
    }
    if (ok && det_rab && p->dts_w) {
        size_t tmp = 0u, raw = 0u;
        if (__builtin_mul_overflow((size_t)H, (size_t)est_l0, &tmp) ||
            __builtin_mul_overflow(tmp, (size_t)(p->NB + 1), &ts_elems) ||
            __builtin_mul_overflow(ts_elems, (size_t)4u, &raw) ||
            raw > SIZE_MAX - 255u) {
            rt_jag_err(errcode, "ERR_INVALID_ARG", errbuf, errsz, "HSTU_ATTN_BWD deterministic dts_w workspace overflow");
            ok = false;
        } else {
            ts_bytes = rt_jag_align(raw);
        }
    }
    if (ok && (__builtin_add_overflow(pos_bytes, ts_bytes, &extra_bytes) ||
               __builtin_add_overflow(extra_bytes, norm_det_bytes, &extra_bytes))) {
        rt_jag_err(errcode, "ERR_INVALID_ARG", errbuf, errsz, "HSTU_ATTN_BWD workspace size overflow");
        ok = false;
    }
    /* workspace + tile maps first: nothing is queued if sizing fails (e.g. during capture) */
    ok = ok && rt_jag_maps(st, js, &sh, cu.s, cu.s, causal, 2, extra_bytes, &m0, &l0, &m1, &l1, &extra_ptr,
                           errcode, errbuf, errsz);
    if (ok) {
        CUdeviceptr det_pos_ptr = pos_bytes ? extra_ptr : 0;
        CUdeviceptr det_ts_ptr = ts_bytes ? (extra_ptr + pos_bytes) : 0;
        CUdeviceptr norm_det_ptr = norm_det_bytes ? (extra_ptr + pos_bytes + ts_bytes) : 0;
        uint64_t real_dpos = p->dpos_w, real_dts = p->dts_w;
        ok = rt_jag_zero(st, op.r[RJ_DPOS_W].s, errcode, errbuf, errsz) &&
             rt_jag_zero(st, op.r[RJ_DTS_W].s, errcode, errbuf, errsz);
        if (ok && pos_elems &&
            st->cu.cuMemsetD32Async(det_pos_ptr, 0u, pos_elems, st->cu.stream) != CUDA_SUCCESS) {
            rt_jag_err(errcode, "ERR_CUDA", errbuf, errsz, "jagged det pos partial memset failed");
            ok = false;
        }
        if (ok && ts_elems &&
            st->cu.cuMemsetD32Async(det_ts_ptr, 0u, ts_elems, st->cu.stream) != CUDA_SUCCESS) {
            rt_jag_err(errcode, "ERR_CUDA", errbuf, errsz, "jagged det ts partial memset failed");
            ok = false;
        }
        if (ok && gate) ok = rt_jag_norm_launch(st, js, &nm, true, norm_det_ptr, errcode, errbuf, errsz);
        p->q = q.s->dev_ptr; p->k = k.s->dev_ptr; p->v = v.s->dev_ptr; p->dout = dout.s->dev_ptr;
        p->dq = dq.s->dev_ptr; p->dk = dk.s->dev_ptr; p->dv = dv.s->dev_ptr;
        p->cu_q = p->cu_k = cu.s->dev_ptr;
        p->total_q = p->total_k = sh.total_q; p->Hq = p->Hkv = H; p->G = 1; p->causal = causal;
        p->alpha = (float)alpha; p->inv_n = (float)inv_n;
        p->det = det_rab ? 1 : 0;
        if (det_rab) {
            if (det_pos_ptr) p->dpos_w = det_pos_ptr;
            if (det_ts_ptr) p->dts_w = det_ts_ptr;
        }
        if (ok && l0 > 0) {
            p->map = m0; p->n_map = l0;
            ok = rt_jag_launch(st, js->hstu_dq[sh.bf][D == 128], (unsigned)l0 * (unsigned)H, 1, 128,
                               (unsigned)rt_jag_bwd_smem(sh.bf, D, 1, 0), p, "HSTU_ATTN_BWD dQ", errcode, errbuf, errsz);
        }
        if (ok && det_rab && det_pos_ptr) {
            int stride = 2 * p->P - 1;
            RtJagRedParams rp = {det_pos_ptr, real_dpos, H, p->h_rab, l0, stride};
            ok = rt_jag_launch(st, js->reduce_cta, (unsigned)((stride + 255) / 256), (unsigned)p->h_rab, 256, 0, &rp,
                               "HSTU_ATTN_BWD dpos_w det reduce", errcode, errbuf, errsz);
        }
        if (ok && det_rab && det_ts_ptr) {
            int stride = p->NB + 1;
            RtJagRedParams rp = {det_ts_ptr, real_dts, H, p->h_rab, l0, stride};
            ok = rt_jag_launch(st, js->reduce_cta, (unsigned)((stride + 255) / 256), (unsigned)p->h_rab, 256, 0, &rp,
                               "HSTU_ATTN_BWD dts_w det reduce", errcode, errbuf, errsz);
        }
        if (ok && l1 > 0) {
            p->map = m1; p->n_map = l1;
            ok = rt_jag_launch(st, js->hstu_dkv[sh.bf][D == 128], (unsigned)l1 * (unsigned)H, 1, 128,
                               (unsigned)rt_jag_bwd_smem(sh.bf, D, 1, 1), p, "HSTU_ATTN_BWD dK/dV", errcode, errbuf,
                               errsz);
        }
        if (!ok) st->poisoned = true; /* tile maps (and possibly more) are already queued */
    }
    free(p);
    return ok;
}

static bool rt_jag_ln(RtState *st, bool bwd, char **t, int nt, char *errcode, char *errbuf, size_t errsz) {
    RtJagRef a, b, c, mean, rstd;
    RtJagOpts op;
    RtJagNorm nm;
    memset(&nm, 0, sizeof(nm));
    if (!bwd) {
        /* JAGGED_LAYERNORM_FWD x y N eps [gamma= beta= mean= rstd= u=] */
        if (!rt_jag_ref(st, t[0], false, "x", &a, errcode, errbuf, errsz) ||
            !rt_jag_ref(st, t[1], false, "y", &b, errcode, errbuf, errsz))
            return false;
        if (!rt_parse_int(t[2], &nm.N) || !rt_jag_parse_f(t[3], &nm.eps)) {
            rt_jag_err(errcode, "ERR_PARSE", errbuf, errsz, "JAGGED_LAYERNORM_FWD expects x y N eps [k=v...]");
            return false;
        }
        unsigned allowed = RT_JAG_BIT(RJ_GAMMA) | RT_JAG_BIT(RJ_BETA) | RT_JAG_BIT(RJ_MEAN) | RT_JAG_BIT(RJ_RSTD) |
                           RT_JAG_BIT(RJ_U);
        if (!rt_jag_opts(st, t, 4, nt, allowed, &op, errcode, errbuf, errsz)) return false;
        if (!rt_jag_check(!op.has_eps, "eps is positional for JAGGED_LAYERNORM_FWD", errcode, errbuf, errsz))
            return false;
        nm.x = a.s; nm.y = b.s; nm.u = op.r[RJ_U].s; nm.gamma = op.r[RJ_GAMMA].s; nm.beta = op.r[RJ_BETA].s;
        nm.mean = op.r[RJ_MEAN].s; nm.rstd = op.r[RJ_RSTD].s;
        if (!rt_jag_norm_check(NULL, &nm, false, errcode, errbuf, errsz)) return false;
        RtJagState *js = rt_jag_ready(st, -1, errcode, errbuf, errsz);
        return js && rt_jag_norm_launch(st, js, &nm, false, 0, errcode, errbuf, errsz);
    }
    /* JAGGED_LAYERNORM_BWD x dy dx N mean rstd [gamma= beta= dgamma= dbeta= u= du=] */
    if (!rt_jag_ref(st, t[0], false, "x", &a, errcode, errbuf, errsz) ||
        !rt_jag_ref(st, t[1], false, "dy", &b, errcode, errbuf, errsz) ||
        !rt_jag_ref(st, t[2], false, "dx", &c, errcode, errbuf, errsz))
        return false;
    if (!rt_parse_int(t[3], &nm.N)) {
        rt_jag_err(errcode, "ERR_PARSE", errbuf, errsz, "JAGGED_LAYERNORM_BWD expects x dy dx N mean rstd [k=v...]");
        return false;
    }
    if (!rt_jag_ref(st, t[4], false, "mean", &mean, errcode, errbuf, errsz) ||
        !rt_jag_ref(st, t[5], false, "rstd", &rstd, errcode, errbuf, errsz))
        return false;
    unsigned allowed = RT_JAG_BIT(RJ_GAMMA) | RT_JAG_BIT(RJ_BETA) | RT_JAG_BIT(RJ_DGAMMA) | RT_JAG_BIT(RJ_DBETA) |
                       RT_JAG_BIT(RJ_U) | RT_JAG_BIT(RJ_DU);
    if (!rt_jag_opts(st, t, 6, nt, allowed, &op, errcode, errbuf, errsz)) return false;
    nm.x = a.s; nm.dy = b.s; nm.dx = c.s; nm.mean = mean.s; nm.rstd = rstd.s; nm.u = op.r[RJ_U].s;
    nm.du = op.r[RJ_DU].s; nm.gamma = op.r[RJ_GAMMA].s; nm.beta = op.r[RJ_BETA].s; nm.dgamma = op.r[RJ_DGAMMA].s;
    nm.dbeta = op.r[RJ_DBETA].s;
    RtJagState *js = rt_jag_ready(st, -1, errcode, errbuf, errsz);
    if (!js || !rt_jag_norm_check(js, &nm, true, errcode, errbuf, errsz)) return false;
    if (!rt_jag_norm_launch(st, js, &nm, true, 0, errcode, errbuf, errsz)) {
        if (nm.dgamma || nm.dbeta) st->poisoned = true; /* the gradient memsets are already queued */
        return false;
    }
    return true;
}

/* JAGGED_TO_PADDED values cu padded max_len F [pad=v] / PADDED_TO_JAGGED padded cu values max_len F */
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
    RtSlot *vals = to_padded ? a.s : b.s, *padded = to_padded ? b.s : a.s;
    size_t es = rt_dtype_size(vals->dtype);
    if (!rt_jag_check(es == 2 || es == 4 || es == 8, "unsupported element size", errcode, errbuf, errsz) ||
        !rt_jag_check(padded->dtype == vals->dtype, "values/padded dtypes differ", errcode, errbuf, errsz) ||
        !rt_jag_check(cu.s->dtype == DT_I32 && cu.s->numel >= 1, "cu_seqlens must be i32 [B+1]", errcode, errbuf,
                      errsz) ||
        !rt_jag_check(max_len >= 0 && F > 0 && vals->numel % F == 0, "values must be [total, F], max_len >= 0", errcode,
                      errbuf, errsz))
        return false;
    int64_t B = cu.s->numel - 1, total = vals->numel / F, pn = 0;
    /* Overflow-checked: a wrapped B * max_len * F could match a small padded slot while the kernels address
     * B * max_len rows of it (device out-of-bounds write/read; signed overflow is also UB on the host). */
    bool pn_ok = !__builtin_mul_overflow(B, (int64_t)max_len, &pn) && !__builtin_mul_overflow(pn, (int64_t)F, &pn);
    if (!rt_jag_check(pn_ok && padded->numel == pn, "padded must be [B, max_len, F]", errcode, errbuf, errsz) ||
        !rt_jag_check(total <= INT32_MAX && B <= INT32_MAX, "jagged sizes overflow", errcode, errbuf, errsz))
        return false;
    RtSlot *outs[1] = {b.s}, *ins[2] = {a.s, cu.s};
    if (!rt_jag_no_alias(outs, 1, ins, 2, errcode, errbuf, errsz)) return false;
    if (!rt_jag_check(vals->dtype != DT_I32 || (pad >= -2147483648.0 && pad <= 2147483647.0),
                      "i32 pad value out of range", errcode, errbuf, errsz))
        return false;
    RtJagState *js = rt_jag_ready(st, -1, errcode, errbuf, errsz);
    if (!js) return false;
    size_t row_bytes = (size_t)F * es;
    int vi = (row_bytes % 16u == 0) ? 0 : ((row_bytes % 4u == 0) ? 1 : 2);
    size_t vec = vi == 0 ? 16u : (vi == 1 ? 4u : 2u);
    uint32_t bits = 0;
    if (vals->dtype == DT_F32) {
        float f = (float)pad;
        memcpy(&bits, &f, 4);
    } else if (vals->dtype == DT_BF16) {
        float f = (float)pad;
        uint32_t u32;
        memcpy(&u32, &f, 4);
        uint32_t h = (u32 + 0x7fffu + ((u32 >> 16) & 1u)) >> 16; /* round-to-nearest-even */
        bits = h | (h << 16);
    } else if (vals->dtype == DT_I32) {
        int32_t iv = (int32_t)pad;
        memcpy(&bits, &iv, 4);
    } else if (!rt_jag_check(pad == 0.0, "nonzero pad only supported for f32/bf16/i32", errcode, errbuf, errsz)) {
        return false;
    }
    RtJagPadParams p;
    memset(&p, 0, sizeof(p));
    p.values = vals->dev_ptr;
    p.cu = cu.s->dev_ptr;
    p.padded = padded->dev_ptr;
    p.vpr = (int64_t)(row_bytes / vec);
    p.B = (int)B;
    p.total = (int)total;
    p.max_len = max_len;
    p.pad_bits = (int32_t)bits;
    int64_t n = 0; /* < padded->numel or values->numel elements of >= 2 bytes: cannot overflow, kept checked */
    if (!rt_jag_check(to_padded ? !__builtin_mul_overflow(B * (int64_t)max_len, p.vpr, &n)
                                : !__builtin_mul_overflow(total, p.vpr, &n),
                      "jagged sizes overflow", errcode, errbuf, errsz))
        return false;
    if (n == 0 || B == 0) return true;
    int64_t blocks = (n + 255) / 256, cap = (int64_t)js->num_sms * 16;
    if (blocks > cap) blocks = cap;
    return rt_jag_launch(st, to_padded ? js->to_padded[vi] : js->to_jagged[vi], (unsigned)blocks, 1, 256, 0, &p,
                         to_padded ? "JAGGED_TO_PADDED" : "PADDED_TO_JAGGED", errcode, errbuf, errsz);
}

/* JAGGED_ATTN_PREPARE [f32|bf16 D] : load modules (all groups or one dtype/D) before graph capture. */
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
    return rt_jag_load(st, js, rt_jag_group(bf, D, 0), errcode, errbuf, errsz) &&
           rt_jag_load(st, js, rt_jag_group(bf, D, 1), errcode, errbuf, errsz);
}

/* RPC dispatcher: 1 = handled OK, -1 = handled with error, 0 = not a jagged verb. */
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
        if (na != 12) {
            rt_jag_err(errcode, "ERR_PARSE", errbuf, errsz,
                       "FLASH_ATTN_VARLEN_FWD expects q k v cu_q cu_k out lse Hq Hkv D scale causal");
            return -1;
        }
        ok = rt_jag_fa_fwd(st, a, errcode, errbuf, errsz);
    } else if (strcmp(verb, "FLASH_ATTN_VARLEN_BWD") == 0) {
        if (na != 16) {
            rt_jag_err(errcode, "ERR_PARSE", errbuf, errsz,
                       "FLASH_ATTN_VARLEN_BWD expects q k v out dout lse cu_q cu_k dq dk dv Hq Hkv D scale causal");
            return -1;
        }
        ok = rt_jag_fa_bwd(st, a, errcode, errbuf, errsz);
    } else if (strcmp(verb, "HSTU_ATTN_FWD") == 0) {
        if (na < 10) {
            rt_jag_err(errcode, "ERR_PARSE", errbuf, errsz, "HSTU_ATTN_FWD expects q k v cu out H D alpha inv_n causal [k=v...]");
            return -1;
        }
        ok = rt_jag_hstu_fwd(st, a, na, errcode, errbuf, errsz);
    } else if (strcmp(verb, "HSTU_ATTN_BWD") == 0) {
        if (na < 13) {
            rt_jag_err(errcode, "ERR_PARSE", errbuf, errsz,
                       "HSTU_ATTN_BWD expects q k v cu dout dq dk dv H D alpha inv_n causal [k=v...]");
            return -1;
        }
        ok = rt_jag_hstu_bwd(st, a, na, errcode, errbuf, errsz);
    } else if (strcmp(verb, "JAGGED_LAYERNORM_FWD") == 0 || strcmp(verb, "JAGGED_LAYERNORM_BWD") == 0) {
        bool bwd = verb[17] == 'B';
        if (na < (bwd ? 6 : 4)) {
            rt_jag_err(errcode, "ERR_PARSE", errbuf, errsz, "%s: too few arguments", verb);
            return -1;
        }
        ok = rt_jag_ln(st, bwd, a, na, errcode, errbuf, errsz);
    } else if (strcmp(verb, "JAGGED_TO_PADDED") == 0 || strcmp(verb, "PADDED_TO_JAGGED") == 0) {
        bool tp = verb[0] == 'J';
        if (na != 5 && !(tp && na == 6)) {
            rt_jag_err(errcode, "ERR_PARSE", errbuf, errsz, "%s expects src cu dst max_len F%s", verb, tp ? " [pad=v]" : "");
            return -1;
        }
        ok = rt_jag_pad(st, tp, a, na, errcode, errbuf, errsz);
    } else if (strcmp(verb, "JAGGED_ATTN_PREPARE") == 0) {
        ok = rt_jag_prepare(st, a, na, errcode, errbuf, errsz);
    } else if (strcmp(verb, "JAGGED_ATTN_INFO") == 0) {
        RtJagState *js = (RtJagState *)st->cu.jagged;
        int loaded = 0;
        for (int g = 0; js && g < RT_JAG_NGROUPS; ++g) loaded += js->mod[g] ? 1 : 0;
        snprintf(payload, payload_sz, "groups=%d ws_bytes=%zu ws_streams=%d retired=%d optin_smem=%d", loaded,
                 rt_jag_ws_total(js), js ? js->n_ws : 0, js ? js->n_retired : 0, js ? js->optin_smem : 0);
        return 1;
    } else {
        return 0;
    }
    return ok ? 1 : -1;
}

#endif /* RT_JAG_GEN_ONLY */

#endif /* ALIEN_ML_RT_CUDA_JAGGED_ATTN_H */
