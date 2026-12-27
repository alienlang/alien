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
 * (ext/ml/kernels/rt_jagged_attn_leaves.aln, jag_as_*). Every verb fills one call frame here,
 * and one executor submits the driver calls that the leaves queue for it.
 * Pure-Alien PTX overlay (rt_cuda_jagged_attn_ptx.h) is emitted at build time by
 * ext/ml/kernels/emit_ml_ptx.aln from ext/ml/kernels/emit_jagged_attn*.aln.
 * ------------------------------------------------------------------------- */

#define RT_JAG_NGROUPS 9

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
#define RT_JAG_MAX_WS 32
#define RT_JAG_NFN 48
#define RT_JAG_MAX_STEPS 16
#define RT_JAG_LOG2E 1.4426950408889634

/* One tensor of a request. dtype is -1 while it is absent. */
typedef struct {
    uint64_t slot_id, dev_ptr, nbytes;
    int64_t numel, dtype;
} RtJagSlotDesc;

/* Call frame of one verb, up to f as laid out in rt_jagged_attn_leaves.aln. d holds the integers and the range checks
 * of the floats, f the floats: the positional ones, then ts_div and eps. f32 holds them narrowed. */
typedef struct {
    int64_t verb, d[14];
    int64_t num_sms, norm_bwd_smem;
    union {
        struct {
            int64_t pad_f32_bits, pad_i32, pad_flags;
        };
        float f32[6];
    };
    RtJagSlotDesc slots[25];
    struct {
        int64_t dims[5], nb, total[2], group, grid[7], ws_need, pad_prm[6], sizes[12];
        union {
            struct {
                int64_t pad_vi, pad_vpr, pad_n, pad_blocks, pad_bits;
            };
            struct {
                int64_t map_gx;
                uint64_t map[8];
            };
        };
    } po;
    double f[4];
} RtJagFrame;

/* Kernel parameter blocks. The attention block ends with the time-bucket thresholds. */
typedef struct {
    uint8_t attn[224];
    uint64_t ts_thr[RT_JAG_TS_MAX + 2];
    uint8_t norm[144], reduce[4][32];
} RtJagParams;

enum { RT_JAG_LAUNCH = 1, RT_JAG_CLEAR, RT_JAG_LEASE };
typedef struct {
    uint16_t kind, fn, label, poison;
    uint32_t gx, gy, bx, smem, prm, pad;
    uint16_t off[4];
    uint64_t v[4];
} RtJagStep;

_Static_assert(sizeof(RtJagSlotDesc) == 40 && offsetof(RtJagSlotDesc, dtype) == 32 &&
                   offsetof(RtJagFrame, num_sms) == 120 && offsetof(RtJagFrame, slots) == 160 &&
                   offsetof(RtJagFrame, po) == 1160 && offsetof(RtJagFrame, po.group) == 1224 &&
                   offsetof(RtJagFrame, po.pad_prm) == 1296 && offsetof(RtJagFrame, po.pad_vi) == 1440 &&
                   offsetof(RtJagFrame, po.ws_need) == 1288 && offsetof(RtJagFrame, po.map) == 1448 &&
                   offsetof(RtJagFrame, f32) == 136 && offsetof(RtJagFrame, f) == 1512,
               "RtJagFrame must match rt_jagged_attn_leaves.aln");
_Static_assert(sizeof(RtJagParams) == 2552 && offsetof(RtJagParams, norm) == 2280 &&
                   offsetof(RtJagParams, reduce) == 2424,
               "RtJagParams must match rt_jagged_attn_leaves.aln");
_Static_assert(sizeof(RtJagStep) == 72 && offsetof(RtJagStep, gx) == 8 && offsetof(RtJagStep, prm) == 24 &&
                   offsetof(RtJagStep, off) == 32 && offsetof(RtJagStep, v) == 40,
               "RtJagStep must match jag_step");

#ifndef ALIEN_ML_HAVE_W2E_LEAVES
#error "rt_cuda_jagged_attn.h requires -DALIEN_ML_HAVE_W2E_LEAVES and rt_jagged_attn_leaves.o"
#endif
extern int64_t jag_as_match_opt_key(const uint8_t *key, int64_t key_len, int64_t vid);
extern int64_t jag_as_plan(const uint8_t *req, int64_t req_len, uint8_t *out, int64_t out_len);
extern int64_t jag_as_arch_ok(const uint8_t *s, int64_t s_len);
extern int64_t jag_as_kernel_spec(int64_t g, int64_t idx, int64_t optin, uint8_t *out, int64_t out_len,
                                  uint8_t *out_io, int64_t out_io_len);
extern int64_t jag_as_ws_step(uint8_t *ws, int64_t ws_len, uint8_t *ret, int64_t ret_len, uint8_t *uses,
                              int64_t uses_len, uint8_t *io, int64_t io_len);
extern int64_t jag_as_classify_verb(const uint8_t *v, int64_t v_len, int64_t na);
extern int64_t jag_as_parse_prepare(const uint8_t *dt, int64_t dt_len, int64_t dim);
extern int64_t jag_as_plan_err_idx(int64_t rc);
extern int64_t jag_as_build_steps(const uint8_t *f, int64_t f_len, int64_t ws, uint8_t *prm, int64_t prm_len,
                                  uint8_t *steps, int64_t steps_len);

#define RT_JAG_ERR(code, ...) rt_op_errf(errcode, errbuf, errsz, (code), __VA_ARGS__)

typedef CUresult (*RtJagSetAttrFn)(CUfunction, int, int);

typedef struct {
    CUstream stream;
    CUdeviceptr ptr;
    size_t bytes;
    RtGraphUses uses;
} RtJagWs;
_Static_assert(sizeof(RtJagWs) == 40 && offsetof(RtJagWs, ptr) == 8 && offsetof(RtJagWs, uses) == 24,
               "RtJagWs must match jag_as_ws_step");

typedef struct {
    CUmodule mod[RT_JAG_NGROUPS];
    CUfunction fn[RT_JAG_NFN];
    RtJagSetAttrFn set_attr;
    int optin_smem, num_sms, norm_bwd_smem;
    RtJagWs ws[RT_JAG_MAX_WS];
    int n_ws;
    CUdeviceptr retired[RT_JAG_MAX_RETIRED];
    RtGraphUses retired_uses[RT_JAG_MAX_RETIRED];
    int n_retired;
    int ts_nb;
    double ts_div;
    bool ts_valid;
    uint64_t ts_thr[RT_JAG_TS_MAX + 2];
} RtJagState;

/* Exact log time-bucket thresholds via libm log(), cached per (NB, div): bisection finds the first t with
 * log(t) / div >= k for thr[k]. */
static void rt_jag_ts_thresholds(int NB, double div, uint64_t *thr) {
    thr[0] = 0;
    for (int k = 1; k <= RT_JAG_TS_MAX + 1; ++k) thr[k] = UINT64_MAX;
    for (int k = 1; k <= NB; ++k) {
        if (log((double)UINT64_MAX) / div < (double)k) break;
        if (log(2.0) / div >= (double)k) {
            thr[k] = 2u;
            continue;
        }
        uint64_t lo = 2u, n = UINT64_MAX - 2u; /* the answer is in (lo, lo + n] */
        while (n > 1u) {
            const uint64_t half = n / 2u;
            if (log((double)(lo + half)) / div >= (double)k) {
                n = half;
            } else {
                lo += half;
                n -= half;
            }
        }
        thr[k] = lo + n;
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
        RT_JAG_ERR("ERR_NO_CUDA", "jagged attention requires a CUDA session");
        return NULL;
    }
    if (st->cu.is_mock || !jag_as_arch_ok((const uint8_t *)st->sm_arch, (int64_t)strlen(st->sm_arch))) {
        RT_JAG_ERR("ERR_UNSUPPORTED", "jagged attention requires a physical sm_80+ GPU");
        return NULL;
    }
    RtJagState *js = (RtJagState *)st->cu.jagged;
    if (js) return js;
    js = (RtJagState *)calloc(1, sizeof(*js));
    if (!js) {
        RT_JAG_ERR("ERR_OOM", "jagged attention state alloc failed");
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
    if (st->cu.is_capturing)
        return RT_JAG_ERR("ERR_INVALID_ARG", "jagged attention kernels must be loaded before CGRAPH_BEGIN "
                                             "(JAGGED_ATTN_PREPARE or one eager call)");
#ifndef ALIEN_ML_HAVE_GENERATED_PTX
    return RT_JAG_ERR("ERR_NO_CUDA", "jagged attention built without generated PTX overlay");
#else
    char jit_log[2048] = {0}, name[48];
    CUjit_option opts[2] = {5, 6};
    void *vals[2] = {jit_log, (void *)(uintptr_t)sizeof(jit_log)};
    CUmodule mod = NULL;
    CUresult r = st->cu.cuModuleLoadDataEx(&mod, RT_JAG_PTX[g], 2, opts, vals);
    if (r != CUDA_SUCCESS || !mod) {
        jit_log[sizeof(jit_log) - 1] = '\0';
        return RT_JAG_ERR("ERR_CUDA", "jagged PTX group %d JIT failed: %d %.160s", g, r, jit_log);
    }
    int64_t spec[2];
    for (int i = 0;; ++i) {
        int64_t sr = jag_as_kernel_spec(g, i, js->optin_smem, (uint8_t *)name, sizeof(name), (uint8_t *)spec,
                                        sizeof(spec));
        if (sr <= 0) break;
        int slot = (int)spec[0], smem = (int)spec[1];
        if (g == 0 && slot == 11) js->norm_bwd_smem = smem;
        if (st->cu.cuModuleGetFunction(&js->fn[slot], mod, name) != CUDA_SUCCESS || !js->fn[slot]) {
            st->cu.cuModuleUnload(mod);
            return RT_JAG_ERR("ERR_CUDA", "cuModuleGetFunction(%s) failed", name);
        }
        if (smem > 48 * 1024 &&
            (smem > js->optin_smem || !js->set_attr || js->set_attr(js->fn[slot], 8, smem) != CUDA_SUCCESS)) {
            st->cu.cuModuleUnload(mod);
            return RT_JAG_ERR("ERR_UNSUPPORTED", "%s needs %d bytes of shared memory (opt-in %d)", name, smem,
                              js->optin_smem);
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
    int64_t io[8 + RT_JAG_MAX_WS] = {(int64_t)need, (int64_t)(uintptr_t)st->cu.stream, st->cu.is_capturing, js->n_ws,
                                     js->n_retired};
    for (int i = 0; i < js->n_ws; ++i) {
        if (rt_jag_stream_live(st, js->ws[i].stream)) io[5] |= INT64_C(1) << i;
        if (rt_cgraph_uses_live(st, js->ws[i].uses)) io[6] |= INT64_C(1) << i;
    }
    int64_t act = jag_as_ws_step((uint8_t *)js->ws, sizeof(js->ws), (uint8_t *)js->retired, sizeof(js->retired),
                                 (uint8_t *)js->retired_uses, sizeof(js->retired_uses), (uint8_t *)io, sizeof(io));
    if (act < 0) {
        static const char *const k_msg[4] = {
            "jagged attention workspace must be sized before CGRAPH_BEGIN (run one eager call first)",
            "jagged attention used on too many streams (max 32)",
            "jagged workspace retire list full",
            "jagged workspace size overflow (%zu)",
        };
        return RT_JAG_ERR(act == -1 ? "ERR_INVALID_ARG" : "ERR_OOM", k_msg[-act - 1], need);
    }
    RtJagWs *w = &js->ws[io[0]];
    if (act == 1) {
        rt_cgraph_note_use(st, &w->uses);
        *out = w->ptr;
        return true;
    }
    for (int64_t i = 0; i < io[2]; ++i) rt_cuda_free_quiesced(st, (CUdeviceptr)io[8 + i]);
    js->n_ws = (int)io[3];
    js->n_retired = (int)io[4];
    if (io[5]) {
        if (rt_cuda_sync_quiesced(st) != CUDA_SUCCESS) return RT_JAG_ERR("ERR_CUDA", "jagged workspace sync failed");
        rt_cuda_free_quiesced(st, w->ptr);
        w->ptr = 0;
        w->uses = (RtGraphUses){0, 0};
    }
    size_t alloc = (size_t)io[1];
    CUdeviceptr p = 0;
    if ((st->cu.cuMemAlloc_v2(&p, alloc) != CUDA_SUCCESS || !p) &&
        (st->cu.cuMemAlloc_v2(&p, (alloc = need)) != CUDA_SUCCESS || !p)) {
        w->bytes = 0;
        return RT_JAG_ERR("ERR_OOM", "jagged workspace cuMemAlloc(%zu) failed", need);
    }
    w->ptr = p;
    w->bytes = alloc;
    *out = p;
    return true;
}

/* ---------------------------------------------------------------------------
 * Request parsing
 * ------------------------------------------------------------------------- */
static inline bool rt_jag_ref(RtState *st, const char *tok, bool optional, const char *role, RtJagSlotDesc *out,
                              char *errcode, char *errbuf, size_t errsz) {
    uint64_t h = 0;
    if (!rt_parse_u64(tok, &h)) return RT_JAG_ERR("ERR_PARSE", "invalid %s handle '%.32s'", role, tok);
    out->dtype = -1;
    if (h == 0) return optional || RT_JAG_ERR("ERR_INVALID_ARG", "%s handle is required", role);
    const RtSlot *s = rt_lookup_handle(st, h);
    if (!s) return RT_JAG_ERR("ERR_STALE_HANDLE", "stale %s handle", role);
    if (!s->is_cuda) return RT_JAG_ERR("ERR_INVALID_ARG", "%s must be a CUDA tensor", role);
    out->slot_id = (uint64_t)(uintptr_t)s;
    out->dev_ptr = s->dev_ptr;
    out->nbytes = s->nbytes;
    out->numel = s->numel;
    out->dtype = s->dtype;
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

/* Reads the key=value options of a HSTU or LayerNorm verb. d[has] says that number k was given. */
static bool rt_jag_opts(RtState *st, int vid, char **toks, int from, int ntoks, RtJagFrame *f, char *errcode,
                        char *errbuf, size_t errsz) {
    static const uint8_t k_has[4] = {6, 8, 12, 11}; /* P and NB, kept in the word before it, then ts_div and eps */
    static const uint8_t k_slots[4][2] = {{5, 22}, {8, 25}, {2, 7}, {5, 11}}; /* range of the tensor options */
    for (int i = k_slots[vid - 3][0]; i < k_slots[vid - 3][1]; ++i) f->slots[i].dtype = -1;
    for (int i = from; i < ntoks; ++i) {
        const char *eq = strchr(toks[i], '=');
        if (!eq || eq == toks[i]) return RT_JAG_ERR("ERR_PARSE", "expected key=value, got '%.32s'", toks[i]);
        const int64_t slot = jag_as_match_opt_key((const uint8_t *)toks[i], eq - toks[i], vid), k = slot - 32;
        if (slot >= 0 && k < 0) {
            if (f->slots[slot].dtype >= 0) return RT_JAG_ERR("ERR_PARSE", "duplicate key '%.32s'", toks[i]);
            if (!rt_jag_ref(st, eq + 1, true, "option", &f->slots[slot], errcode, errbuf, errsz)) return false;
            continue;
        }
        double v = 0.0;
        if (!rt_jag_parse_f(eq + 1, &v) || k < 0 || (k < 2 && v != floor(v)) || f->d[k_has[k]])
            return RT_JAG_ERR("ERR_PARSE", "unknown, duplicate or invalid option '%.40s'", toks[i]);
        f->d[k_has[k]] = 1;
        if (k < 2) f->d[k_has[k] - 1] = (int)fmax(fmin(v, 1e9), -1.0);
        else f->f[k] = v;
    }
    return true;
}

/* Reads the arguments of verb vid (1..8) into its frame. */
static bool rt_jag_args(RtState *st, int vid, char **t, int nt, RtJagFrame *f, char *errcode, char *errbuf,
                        size_t errsz) {
    /* A letter names a tensor role, upper case if 0 is allowed. 0 is an integer, 1 a float and 2 a flag. */
    static const char *const k_args[8] = {"abcdefG00012", "abcfhgdeijk00012", "abclf00112", "abclhijk00112",
                                          "mn01",         "mop0qr",           "slt00",      "tls00"};
    static const char *const k_role[20] = {
        "q",  "k",  "v",  "cu_seqlens_q", "cu_seqlens_k", "out", "lse", "dout", "dq",     "dk",
        "dv", "cu_seqlens", "x", "y",     "dy",           "dx",  "mean", "rstd", "values", "padded"};
    static const char *const k_expects[8] = {
        "FLASH_ATTN_VARLEN_FWD expects ... Hq Hkv D scale causal(0|1)",
        "FLASH_ATTN_VARLEN_BWD expects ... Hq Hkv D scale causal(0|1)",
        "HSTU_ATTN_FWD expects q k v cu out H D alpha inv_n causal [k=v...]",
        "HSTU_ATTN_BWD expects q k v cu dout dq dk dv H D alpha inv_n causal [k=v...]",
        "JAGGED_LAYERNORM_FWD expects x y N eps [k=v...]",
        "JAGGED_LAYERNORM_BWD expects x dy dx N mean rstd [k=v...]",
        "JAGGED_TO_PADDED expects src cu dst max_len F [pad=v]",
        "PADDED_TO_JAGGED expects src cu dst max_len F",
    };
    int i = 0, nref = 0, nint = 0, nflt = 0;
    bool ok = true;
    for (const char *a = k_args[vid - 1]; ok && *a; ++a, ++i) {
        if (*a >= 'A') {
            if (!rt_jag_ref(st, t[i], *a < 'a', k_role[(*a | 32) - 'a'], &f->slots[nref++], errcode, errbuf, errsz))
                return false;
        } else if (*a == '1') {
            ok = rt_jag_parse_f(t[i], &f->f[nflt++]);
        } else {
            int v = 0;
            ok = rt_parse_int(t[i], &v) && (*a == '0' || v == 0 || v == 1);
            f->d[nint++] = v;
        }
    }
    if (ok && vid == 7 && nt == 6) ok = strncmp(t[5], "pad=", 4) == 0 && rt_jag_parse_f(t[5] + 4, &f->f[0]);
    if (!ok) return RT_JAG_ERR("ERR_PARSE", "%s", k_expects[vid - 1]);
    return vid < 3 || vid > 6 || rt_jag_opts(st, vid, t, i, nt, f, errcode, errbuf, errsz);
}

/* Range checks and conversions of the float arguments that the plan needs. They stay in C to keep the caller's denormal
 * mode. */
static void rt_jag_check_floats(int vid, RtJagFrame *f) {
    const double a = f->f[0];
    if (vid <= 2) {
        f->d[4] = a > 0.0 && a * RT_JAG_LOG2E < 1e30;
    } else if (vid <= 4) {
        f->d[3] = fabs(a) < 1e30;
        f->d[4] = fabs(f->f[1]) < 1e30;
        f->d[9] = f->f[2] >= 0.01 && f->f[2] <= 100.0;
        f->d[10] = f->f[3] > 0.0 && f->f[3] < 1.0;
    } else if (vid == 5) {
        f->d[1] = a > 0.0 && a < 1.0;
    } else if (vid >= 7) {
        const bool i32_ok = a >= -2147483648.0 && a <= 2147483647.0;
        f->pad_f32_bits = rt_f32_bits((float)a);
        f->pad_i32 = i32_ok ? (int32_t)a : 0;
        f->pad_flags = (i32_ok ? 1 : 0) | (a == 0.0 ? 2 : 0);
    }
}

/* ---------------------------------------------------------------------------
 * Execution
 * ------------------------------------------------------------------------- */
static bool rt_jag_plan(RtJagFrame *f, char *errcode, char *errbuf, size_t errsz) {
    static const char *const k_msg[7] = {
        "invalid jagged attention arguments",
        "jagged attention output aliases an input",
        "jagged attention outputs alias each other",
        "jagged workspace size overflow",
        "N too large for the dgamma/dbeta reduction",
        "i32 pad value out of range",
        "nonzero pad only supported for f32/bf16/i32",
    };
    memset(&f->po, 0, sizeof(f->po));
    int64_t rc = jag_as_plan((const uint8_t *)f, offsetof(RtJagFrame, po), (uint8_t *)&f->po, sizeof(f->po));
    return rc == 0 || RT_JAG_ERR("ERR_INVALID_ARG", "%s (code %lld)", k_msg[jag_as_plan_err_idx(rc)], (long long)rc);
}

static RtJagState *rt_jag_ready(RtState *st, int g, char *errcode, char *errbuf, size_t errsz) {
    RtJagState *js = rt_jag_state(st, errcode, errbuf, errsz);
    if (!js || !rt_jag_load(st, js, 0, errcode, errbuf, errsz)) return NULL;
    if (g >= 0 && !rt_jag_load(st, js, g, errcode, errbuf, errsz)) return NULL;
    return js;
}

/* Starts the frame of verb vid with the default options. Parser and planner fill the rest that the verb reads. */
static void rt_jag_frame_init(RtJagFrame *f, int vid) {
    memset(f, 0, offsetof(RtJagFrame, slots));
    f->verb = vid;
    f->f[0] = f->f[1] = 0.0;
    f->f[2] = 0.301;
    f->f[3] = 1e-5;
}

/* Is the ts_w table of an HSTU frame given? */
static bool rt_jag_has_ts(const RtJagFrame *f) {
    return (f->verb == 3 || f->verb == 4) && f->slots[f->verb == 3 ? 6 : 9].dtype >= 0;
}

/* Narrows the floats of a request that passed its checks and launched its tile map. volatile: every conversion raises
 * its FP exceptions here, also when no kernel of the verb reads the result. */
static void rt_jag_narrow(RtJagFrame *f) {
    volatile float *v = f->f32;
    v[5] = (float)f->f[f->verb == 5 ? 0 : 3];
    if (f->verb == 5) return;
    v[0] = (float)f->f[0];
    v[1] = (float)(f->f[0] * RT_JAG_LOG2E);
    v[2] = (float)f->f[0];
    v[3] = (float)f->f[1];
    v[4] = rt_jag_has_ts(f) ? (float)(0.6931471805599453 / f->f[2]) : 0.0f;
}

/* Copies the time-bucket thresholds of an HSTU frame, and computes them if NB or ts_div changed. */
static void rt_jag_thresholds(RtJagState *js, const RtJagFrame *f, RtJagParams *p) {
    const int nb = (int)f->d[7];
    if (!js->ts_valid || js->ts_nb != nb || js->ts_div != f->f[2]) {
        rt_jag_ts_thresholds(nb, f->f[2], js->ts_thr);
        js->ts_nb = nb;
        js->ts_div = f->f[2];
        js->ts_valid = true;
    }
    memcpy(p->ts_thr, js->ts_thr, sizeof(p->ts_thr));
}

static bool rt_jag_launch(RtState *st, CUfunction fn, unsigned gx, unsigned gy, unsigned bx, unsigned smem, void *prm,
                          const char *label, char *errcode, char *errbuf, size_t errsz) {
    void *args[1] = {prm};
    CUresult r = st->cu.cuLaunchKernel(fn, gx, gy, 1, bx, 1, 1, smem, st->cu.stream, args, NULL);
    if (r != CUDA_SUCCESS) return RT_JAG_ERR("ERR_CUDA", "%s launch failed: %d", label, r);
    st->cuda_launches++;
    return true;
}

/* Submits the driver calls that the leaves queue for a planned frame. params is zeroed. Not inlined: verbs without a
 * queue need no stack for it. */
static __attribute__((noinline)) bool rt_jag_exec(RtState *st, RtJagState *js, const RtJagFrame *f, CUdeviceptr ws,
                                                  RtJagParams *params, char *errcode, char *errbuf, size_t errsz) {
    static const char *const k_label[20] = {
        "FLASH_ATTN_VARLEN_BWD delta",
        "FLASH_ATTN_VARLEN_BWD delta+zero",
        "FLASH_ATTN_VARLEN_BWD dQ conv",
        "JAGGED layernorm fwd",
        "JAGGED layernorm bwd",
        "JAGGED layernorm bwd det part",
        "FLASH_ATTN_VARLEN_FWD",
        "HSTU_ATTN_FWD",
        "FLASH_ATTN_VARLEN_BWD dQ",
        "FLASH_ATTN_VARLEN_BWD dK/dV",
        "HSTU_ATTN_BWD dQ",
        "HSTU_ATTN_BWD dK/dV",
        "FLASH_ATTN_VARLEN_BWD 5-GEMM",
        "JAGGED layernorm bwd det reduce g",
        "JAGGED layernorm bwd det reduce b",
        "HSTU_ATTN_BWD dpos_w det reduce",
        "HSTU_ATTN_BWD dts_w det reduce",
        "jagged gradient memset failed",
        "jagged det pos partial memset failed",
        "jagged det ts partial memset failed",
    };
    RtJagStep q[RT_JAG_MAX_STEPS];
    uint8_t *prm = (uint8_t *)params;
    int64_t n = jag_as_build_steps((const uint8_t *)f, offsetof(RtJagFrame, f), (int64_t)ws, prm, sizeof(*params),
                                   (uint8_t *)q, sizeof(q));
    if (n < 0) return RT_JAG_ERR("ERR_INTERNAL", "jagged attention step plan failed");
    if (rt_jag_has_ts(f)) rt_jag_thresholds(js, f, params);
    for (int64_t i = 0; i < n; ++i) {
        const RtJagStep *s = &q[i];
        CUdeviceptr base = 0;
        bool ok = true;
        if (s->kind == RT_JAG_CLEAR) {
            ok = st->cu.cuMemsetD32Async((CUdeviceptr)s->v[0], 0u, (size_t)s->v[1], st->cu.stream) == CUDA_SUCCESS ||
                 RT_JAG_ERR("ERR_CUDA", "%s", k_label[s->label - 1]);
        } else if (s->kind == RT_JAG_LAUNCH ||
                   (ok = rt_jag_ws(st, js, (size_t)s->v[0], &base, errcode, errbuf, errsz))) {
            for (int k = 0; k < 4 && s->off[k]; ++k) {
                uint64_t v = s->v[k];
                if (s->kind == RT_JAG_LEASE) {
                    memcpy(&v, prm + s->off[k], sizeof(v));
                    v += base;
                }
                memcpy(prm + s->off[k], &v, sizeof(v));
            }
            if (s->kind == RT_JAG_LAUNCH)
                ok = rt_jag_launch(st, js->fn[s->fn], s->gx, s->gy, s->bx, s->smem, prm + s->prm,
                                   k_label[s->label - 1], errcode, errbuf, errsz);
        }
        if (ok) continue;
        if (s->poison) st->poisoned = true;
        return false;
    }
    return true;
}

/* Runs verb vid (1..8) on its nt arguments. */
static bool rt_jag_verb(RtState *st, int vid, char **t, int nt, char *errcode, char *errbuf, size_t errsz) {
    RtJagFrame f;
    rt_jag_frame_init(&f, vid);
    f.d[13] = st->deterministic;
    if (!rt_jag_args(st, vid, t, nt, &f, errcode, errbuf, errsz)) return false;
    rt_jag_check_floats(vid, &f);
    RtJagState *js = NULL;
    if (vid == 6 && !(js = rt_jag_ready(st, -1, errcode, errbuf, errsz))) return false;
    /* The first request is planned before the device limits are known, and planned again if it depends on them. */
    for (bool again = true; again;) {
        const RtJagState *c = (const RtJagState *)st->cu.jagged;
        f.num_sms = c ? c->num_sms : 0;
        f.norm_bwd_smem = c && c->mod[0] ? c->norm_bwd_smem : -1;
        if (!rt_jag_plan(&f, errcode, errbuf, errsz)) return false;
        again = (vid == 4 && f.norm_bwd_smem < 0) || (vid >= 7 && f.num_sms <= 0);
        if (!js && !(js = rt_jag_ready(st, (int)f.po.group, errcode, errbuf, errsz))) return false;
    }
    if (vid >= 7) {
        if (f.po.pad_n == 0 || f.po.nb == 0) return true;
        return rt_jag_launch(st, js->fn[(vid == 7 ? 16 : 19) + f.po.pad_vi], (unsigned)f.po.pad_blocks, 1, 256, 0,
                             f.po.pad_prm, vid == 7 ? "JAGGED_TO_PADDED" : "PADDED_TO_JAGGED", errcode, errbuf, errsz);
    }
    CUdeviceptr ws = 0;
    if (vid <= 4) {
        if (!rt_jag_ws(st, js, (size_t)f.po.ws_need, &ws, errcode, errbuf, errsz)) return false;
        f.po.map[2] += ws;
        f.po.map[3] += ws;
        if (f.po.map_gx && !rt_jag_launch(st, js->fn[0], (unsigned)f.po.map_gx, 1, 1024, 0, f.po.map, "JAGGED tile map",
                                          errcode, errbuf, errsz))
            return false;
    }
    if (vid != 6) rt_jag_narrow(&f);
    RtJagParams *prm = (RtJagParams *)calloc(1, sizeof(*prm));
    if (!prm) return RT_JAG_ERR("ERR_OOM", "params alloc failed");
    bool ok = rt_jag_exec(st, js, &f, ws, prm, errcode, errbuf, errsz);
    free(prm);
    return ok;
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
    if (gs < 0) return RT_JAG_ERR("ERR_PARSE", "JAGGED_ATTN_PREPARE takes no args or f32|bf16 64|128");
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
        (void)RT_JAG_ERR("ERR_PARSE", "%s", k_argc_msg[-vid - 1]);
        return -1;
    }
    if (vid == 10) {
        const RtJagState *js = (const RtJagState *)st->cu.jagged;
        int loaded = 0;
        size_t ws_tot = 0;
        for (int g = 0; js && g < RT_JAG_NGROUPS; ++g) loaded += js->mod[g] ? 1 : 0;
        for (int i = 0; js && i < js->n_ws; ++i) ws_tot += js->ws[i].bytes;
        snprintf(payload, payload_sz, "groups=%d ws_bytes=%zu ws_streams=%d retired=%d optin_smem=%d", loaded, ws_tot,
                 js ? js->n_ws : 0, js ? js->n_retired : 0, js ? js->optin_smem : 0);
        return 1;
    }
    bool ok = vid == 9 ? rt_jag_prepare(st, toks + 3, na, errcode, errbuf, errsz)
                       : rt_jag_verb(st, (int)vid, toks + 3, na, errcode, errbuf, errsz);
    return ok ? 1 : -1;
}

#undef RT_JAG_ERR

#endif /* RT_JAG_GEN_ONLY */

#endif /* ALIEN_ML_RT_CUDA_JAGGED_ATTN_H */
