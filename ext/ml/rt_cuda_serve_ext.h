#ifndef ALIEN_ML_RT_CUDA_SERVE_EXT_H
#define ALIEN_ML_RT_CUDA_SERVE_EXT_H

/* -------------------------------------------------------------------------
 * Production serving runtime kernels (Wave 4/5): thin C11 CUDA driver wrappers.
 * Pure-CPU validation, shape/overflow/aliasing/alignment checks and split/chunk/
 * grid planning live in ext/ml/kernels/rt_w4c_mla_serve_leaves.aln (w4c_sv_*).
 * Pure-Alien PTX overlay (rt_cuda_serve_ext_ptx.h) is emitted at build time
 * from ext/ml/kernels/emit_serve_ext.aln (0 .local, 0 spills, 0 B stack).
 * ------------------------------------------------------------------------- */

#include "rt_common.h"

#ifdef ALIEN_ML_HAVE_GENERATED_PTX
#ifndef ALIEN_ML_HAVE_W4C_LEAVES
#error "rt_cuda_serve_ext.h requires -DALIEN_ML_HAVE_W4C_LEAVES + rt_w4c_mla_serve_leaves.o on PTX builds"
#endif
#include "rt_cuda_serve_ext_ptx.h"
#endif


typedef struct { uint64_t ptr, base, nbytes, avail; uint32_t dtype, flags; } W4cSvSlot;
_Static_assert(sizeof(W4cSvSlot) == 40 && offsetof(W4cSvSlot, ptr) == 0 && offsetof(W4cSvSlot, base) == 8 &&
               offsetof(W4cSvSlot, nbytes) == 16 && offsetof(W4cSvSlot, avail) == 24 &&
               offsetof(W4cSvSlot, dtype) == 32 && offsetof(W4cSvSlot, flags) == 36, "W4cSvSlot");

#ifdef ALIEN_ML_HAVE_W4C_LEAVES
extern int64_t w4c_sv_w4_splits(int64_t base_sp, int64_t n, int64_t k, int64_t sms);
extern int64_t w4c_sv_w4_use_tc(int64_t tc_all, int64_t tc_off, int64_t m, int64_t n, int64_t splits);
extern int64_t w4c_sv_lora_maxch(int64_t t, int64_t a);
extern int64_t w4c_sv_plan_op(const uint8_t *req, int64_t req_len, const uint8_t *slots, int64_t slots_len,
                              uint8_t *out, int64_t out_len);
#endif

#define RT_SV_ERR(code, ...) do { \
        if (errcode) snprintf(errcode, 64, "%s", code); \
        if (errbuf && errsz > 0) snprintf(errbuf, errsz, __VA_ARGS__); \
    } while (0)
#define RT_SV_BAD(...) do { RT_SV_ERR("ERR_INVALID_ARG", __VA_ARGS__); return -1; } while (0)

enum {
    RT_SV_FN_PREP = 0, RT_SV_FN_RMSNORM, RT_SV_FN_ROPE_KV,
    RT_SV_FN_ATTN_BF16_D64, RT_SV_FN_ATTN_BF16_D128, RT_SV_FN_ATTN_INT8_D64, RT_SV_FN_ATTN_INT8_D128,
    RT_SV_FN_ATTN_FP8_D64, RT_SV_FN_ATTN_FP8_D128, RT_SV_FN_SAMPLE, RT_SV_FN_ACCEPT, RT_SV_FN_W4_GEMV, RT_SV_FN_ARGMAX,
    RT_SV_FN_W4_TC, RT_SV_FN_W4_TCF, RT_SV_FN_LORA_FIN, RT_SV_FN_LORA_PLAN, RT_SV_FN_LORA_SHRINK, RT_SV_FN_LORA_EXPAND, RT_SV_NFN
};
_Static_assert(RT_SV_FN_ATTN_BF16_D64 == 3 && RT_SV_NFN <= 19, "RT_SV_FN");

#define RT_SV_TC_STAGE 23040u
#define RT_SV_TC_SMEM (6u * RT_SV_TC_STAGE + 96u)
#define RT_SV_TC_SMEM_FOLD (4u * RT_SV_TC_STAGE + 65536u + 64u)

static inline bool rt_sv_ensure_module(RtState *st, char *errcode, char *errbuf, size_t errsz) {
    if (st->cu.sv_mod) return true;
    if (st->cu.is_capturing) { RT_SV_ERR("ERR_CAPTURE", "run SV_PREPARE before CUDA Graph capture"); return false; }
#ifndef ALIEN_ML_HAVE_GENERATED_PTX
    RT_SV_ERR("ERR_NO_CUDA", "serve_ext built without generated PTX overlay");
    return false;
#else
    CUmodule mod = NULL;
    CUresult r = st->cu.cuModuleLoadDataEx(&mod, RT_SV_PTX, 0, NULL, NULL);
    if (r != CUDA_SUCCESS) { RT_SV_ERR("ERR_CUDA", "cuModuleLoadDataEx(serve) failed: %d", r); return false; }
    static const char *const names[RT_SV_NFN] = {
        "sv_prep", "sv_rmsnorm", "sv_rope_kv", "sv_attn_bf16_d64", "sv_attn_bf16_d128", "sv_attn_int8_d64",
        "sv_attn_int8_d128", "sv_attn_fp8_d64", "sv_attn_fp8_d128", "sv_sample", "sv_spec_accept", "sv_w4_gemv", "sv_argmax",
        "sv_w4_gemm_tc", "sv_w4_gemm_tcf", "sv_lora_fin", "sv_lora_plan", "sv_lora_shrink", "sv_lora_expand"
    };
    CUfunction fn[RT_SV_NFN];
    for (int i = 0; i < RT_SV_NFN; ++i) {
        if (st->cu.cuModuleGetFunction(&fn[i], mod, names[i]) != CUDA_SUCCESS) {
            st->cu.cuModuleUnload(mod);
            RT_SV_ERR("ERR_CUDA", "cuModuleGetFunction(%s) failed", names[i]);
            return false;
        }
    }
    typedef CUresult (*RtSvSetAttrFn)(CUfunction, int, int);
    RtSvSetAttrFn set_attr = NULL;
    void *sym = st->cu.dl_handle ? dlsym(st->cu.dl_handle, "cuFuncSetAttribute") : NULL;
    memcpy(&set_attr, &sym, sizeof(set_attr));
    st->cu.sv_tc_ok = set_attr && set_attr(fn[RT_SV_FN_W4_TC], 8, (int)RT_SV_TC_SMEM) == CUDA_SUCCESS &&
                      set_attr(fn[RT_SV_FN_W4_TCF], 8, (int)RT_SV_TC_SMEM_FOLD) == CUDA_SUCCESS;
    memcpy(st->cu.sv_fn, fn, sizeof(fn));
    st->cu.sv_mod = mod;
    return true;
#endif
}

typedef struct { RtSlot *s; CUdeviceptr p; uint64_t avail; } RtSvArg;

#ifdef ALIEN_ML_HAVE_W4C_LEAVES
static bool rt_sv_parse_slot(RtState *st, const char *tok, RtSvArg *out, W4cSvSlot *ws) {
    *out = (RtSvArg){0, 0, 0};
    if (ws) *ws = (W4cSvSlot){0, 0, 0, 0, 0, 0};
    char buf[64];
    size_t n = strlen(tok);
    if (n == 0 || n >= sizeof(buf)) return false;
    memcpy(buf, tok, n + 1);
    uint64_t off = 0, h = 0;
    char *plus = strchr(buf, '+');
    if (plus) { *plus = '\0'; if (!rt_parse_u64(plus + 1, &off)) return false; }
    if (!rt_parse_u64(buf, &h)) return false;
    if (h == 0) return off == 0;
    RtSlot *s = rt_lookup_handle(st, h);
    if (!s || !s->is_cuda || !s->dev_ptr || s->numel < 0 || off > (uint64_t)s->numel) return false;
    size_t es = rt_dtype_size(s->dtype);
    out->s = s;
    out->p = s->dev_ptr + (CUdeviceptr)(off * es);
    out->avail = (uint64_t)s->numel - off;
    if (ws) *ws = (W4cSvSlot){(uint64_t)out->p, (uint64_t)s->dev_ptr, (uint64_t)s->nbytes, out->avail,
                              (uint32_t)s->dtype, 3u | ((uint32_t)(es & 255u) << 8)};
    return true;
}

static bool rt_sv_arg(RtState *st, const char *tok, bool optional, int dt, uint64_t need, RtSvArg *out) {
    W4cSvSlot ws;
    if (!rt_sv_parse_slot(st, tok, out, &ws)) return false;
    if (!out->s) return optional;
    if (dt >= 0 && (int)out->s->dtype != dt && !(dt == DT_I32 && out->s->dtype == DT_U32) && !(dt == DT_U32 && out->s->dtype == DT_I32))
        return false;
    return out->avail >= need;
}

static int rt_sv_launch_smem(RtState *st, int fn, unsigned gx, unsigned gy, unsigned gz, unsigned bx, unsigned smem,
                             void **params, char *errcode, char *errbuf, size_t errsz) {
    CUresult r = st->cu.cuLaunchKernel(st->cu.sv_fn[fn], gx, gy, gz, bx, 1u, 1u, smem, st->cu.stream, params, NULL);
    if (r != CUDA_SUCCESS) { RT_SV_ERR("ERR_CUDA", "serve kernel %d launch failed: %d", fn, r); return -1; }
    st->cuda_launches++;
    return 1;
}

static int rt_sv_launch(RtState *st, int fn, unsigned gx, unsigned gy, unsigned gz, unsigned bx, void **params,
                        char *errcode, char *errbuf, size_t errsz) {
    return rt_sv_launch_smem(st, fn, gx, gy, gz, bx, 0u, params, errcode, errbuf, errsz);
}

static bool rt_sv_u32(const char *s, uint32_t lo, uint32_t hi, uint32_t *out) {
    uint64_t v = 0;
    if (!rt_parse_u64(s, &v) || v < lo || v > hi) return false;
    *out = (uint32_t)v;
    return true;
}

static bool rt_sv_u64_i64(const char *s, int64_t *out) {
    uint64_t v = 0;
    if (!rt_parse_u64(s, &v)) return false;
    *out = (int64_t)v;
    return true;
}

static bool rt_sv_f64(const char *s, double *out) {
    char *end = NULL;
    double v = strtod(s, &end);
    if (!end || end == s || *end || !isfinite(v)) return false;
    *out = v;
    return true;
}

static int64_t rt_sv_plan(const W4cReq *req, const W4cSvSlot *ws, int ns, W4cPlan *pl,
                          char *errcode, char *errbuf, size_t errsz, const char *msg) {
    memset(pl, 0, sizeof(*pl));
    int64_t rc = w4c_sv_plan_op((const uint8_t *)req, (int64_t)sizeof(*req),
                                (const uint8_t *)ws, (int64_t)((size_t)ns * sizeof(W4cSvSlot)),
                                (uint8_t *)pl, (int64_t)sizeof(*pl));
    if (rc < 0) RT_SV_ERR("ERR_INVALID_ARG", "%s", msg);
    return rc;
}

static bool rt_sv_pack_idx(RtState *st, char **a, const int *idx, int n, RtSvArg *ar, W4cSvSlot *ws) {
    for (int i = 0; i < n; ++i)
        if (!rt_sv_parse_slot(st, a[idx[i]], &ar[i], &ws[i])) return false;
    return true;
}

static int rt_sv_prep(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    static const int sidx[11] = {0, 1, 2, 3, 4, 5, 17, 18, 21, 22, 30};
    static const int tidx[21] = {6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 19, 20, 23, 24, 25, 26, 27, 28, 29, 31};
    W4cReq req = {.op = 0};
    W4cSvSlot ws[21];
    RtSvArg g[21];
    W4cPlan pl;
    for (int i = 0; i < 11; ++i) if (!rt_sv_u64_i64(a[sidx[i]], &req.p[i])) RT_SV_BAD("SV_PREP: bad scalar argument");
    if (!rt_sv_pack_idx(st, a, tidx, 21, g, ws)) RT_SV_BAD("SV_PREP: invalid tensor argument");
    if (rt_sv_plan(&req, ws, 21, &pl, errcode, errbuf, errsz, "SV_PREP: invalid scalar or tensor argument") < 0) return -1;
    if (!rt_sv_ensure_module(st, errcode, errbuf, errsz)) return -1;
    uint32_t mode = (uint32_t)req.p[0], T = (uint32_t)req.p[1], nseg = (uint32_t)req.p[2], R = (uint32_t)req.p[3];
    uint32_t K = (uint32_t)req.p[4], step = (uint32_t)req.p[5], mbps = (uint32_t)req.p[6], nblocks = (uint32_t)req.p[7];
    uint32_t half = (uint32_t)req.p[8], P = (uint32_t)req.p[9], maxtiles = (uint32_t)req.p[10];
    uint32_t btrows = (uint32_t)pl.v[0], tcap = (uint32_t)pl.v[1];
    void *params[] = {&mode, &T, &nseg, &R, &K, &step, &g[0].p, &g[1].p, &g[2].p, &g[3].p, &g[4].p, &g[5].p, &g[6].p,
                      &g[7].p, &g[8].p, &g[9].p, &g[10].p, &btrows, &mbps, &nblocks, &g[11].p, &g[12].p, &half, &P,
                      &g[13].p, &g[14].p, &g[15].p, &g[16].p, &g[17].p, &g[18].p, &g[19].p, &maxtiles, &g[20].p, &tcap};
    return rt_sv_launch(st, RT_SV_FN_PREP, 1u, 1u, 1u, 1024u, params, errcode, errbuf, errsz);
}

static int rt_sv_rmsnorm(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    static const int tidx[4] = {0, 1, 2, 3};
    W4cReq req = {.op = 1};
    W4cSvSlot ws[4];
    RtSvArg g[4];
    W4cPlan pl;
    double eps = 0;
    if (!rt_sv_u64_i64(a[4], &req.p[0]) || !rt_sv_u64_i64(a[5], &req.p[1]) || !rt_sv_f64(a[6], &eps) || !(eps >= 0.0) ||
        !rt_sv_pack_idx(st, a, tidx, 4, g, ws))
        RT_SV_BAD("SV_RMSNORM expects x rowidx w y R D eps");
    if (rt_sv_plan(&req, ws, 4, &pl, errcode, errbuf, errsz, "SV_RMSNORM: invalid dims / slots / alignment") < 0) return -1;
    if (!rt_sv_ensure_module(st, errcode, errbuf, errsz)) return -1;
    uint32_t D = (uint32_t)req.p[1];
    float fe = (float)eps;
    void *params[] = {&g[0].p, &g[1].p, &g[2].p, &g[3].p, &D, &fe};
    return rt_sv_launch(st, RT_SV_FN_RMSNORM, (unsigned)pl.gx, 1u, 1u, 256u, params, errcode, errbuf, errsz);
}

static int rt_sv_rope_kv(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    static const int tidx[9] = {0, 5, 6, 7, 8, 9, 10, 11, 12};
    W4cReq req = {.op = 2};
    W4cSvSlot ws[9];
    RtSvArg g[9];
    W4cPlan pl;
    for (int i = 0; i < 4; ++i) if (!rt_sv_u64_i64(a[1 + i], &req.p[i])) RT_SV_BAD("SV_ROPE_KV expects T Hq Hkv D");
    if (!rt_sv_pack_idx(st, a, tidx, 9, g, ws)) RT_SV_BAD("SV_ROPE_KV: invalid tensor argument");
    if (rt_sv_plan(&req, ws, 9, &pl, errcode, errbuf, errsz, "SV_ROPE_KV: invalid dims or tensor arguments") < 0) return -1;
    if (!rt_sv_ensure_module(st, errcode, errbuf, errsz)) return -1;
    uint32_t Hq = (uint32_t)req.p[1], Hkv = (uint32_t)req.p[2], D = (uint32_t)req.p[3], nblk = (uint32_t)pl.v[0];
    void *params[] = {&g[0].p, &Hq, &Hkv, &D, &g[1].p, &g[2].p, &g[3].p, &g[4].p, &g[5].p, &g[6].p, &g[7].p, &g[8].p, &nblk};
    return rt_sv_launch(st, RT_SV_FN_ROPE_KV, (unsigned)pl.gx, (unsigned)pl.gy, 1u, 256u, params, errcode, errbuf, errsz);
}

static int rt_sv_attn(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    static const int sidx[7] = {7, 10, 11, 12, 14, 15, 16};
    static const int tidx[11] = {1, 2, 3, 4, 5, 6, 8, 9, 17, 18, 19};
    W4cReq req = {.op = 3};
    W4cSvSlot ws[11];
    RtSvArg g[11];
    W4cPlan pl;
    double scale = 0;
    req.p[0] = strcmp(a[0], "bf16") == 0 ? 0 : (strcmp(a[0], "int8") == 0 ? 1 : (strcmp(a[0], "fp8") == 0 ? 2 : -1));
    for (int i = 0; i < 7; ++i) if (!rt_sv_u64_i64(a[sidx[i]], &req.p[1 + i])) RT_SV_BAD("SV_ATTN: bad scalar argument");
    if (!rt_sv_f64(a[13], &scale) || !rt_sv_pack_idx(st, a, tidx, 11, g, ws)) RT_SV_BAD("SV_ATTN: invalid argument");
    if (rt_sv_plan(&req, ws, 11, &pl, errcode, errbuf, errsz, "SV_ATTN: invalid dims / slots / aliasing") < 0) return -1;
    if (!rt_sv_ensure_module(st, errcode, errbuf, errsz)) return -1;
    uint32_t mbps = (uint32_t)req.p[1], Hq = (uint32_t)req.p[2], Hkv = (uint32_t)req.p[3];
    uint32_t cb = (uint32_t)req.p[5], nchunk = (uint32_t)req.p[6], nblk = (uint32_t)pl.v[0];
    float sl2 = (float)(scale * 1.4426950408889634);
    void *params[] = {&g[0].p, &g[1].p, &g[2].p, &g[3].p, &g[4].p, &g[5].p, &mbps, &g[6].p, &g[7].p, &Hq, &Hkv, &sl2,
                      &cb, &nchunk, &nblk, &g[8].p, &g[9].p, &g[10].p};
    return rt_sv_launch(st, (int)pl.fn, (unsigned)pl.gx, (unsigned)pl.gy, (unsigned)pl.gz, (unsigned)pl.bx, params,
                        errcode, errbuf, errsz);
}

static int rt_sv_sample(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    static const int sidx[7] = {1, 2, 8, 10, 11, 13, 14};
    static const int tidx[8] = {0, 3, 4, 5, 6, 7, 9, 12};
    W4cReq req = {.op = 4};
    W4cSvSlot ws[8];
    RtSvArg g[8];
    W4cPlan pl;
    for (int i = 0; i < 7; ++i) if (!rt_sv_u64_i64(a[sidx[i]], &req.p[i])) RT_SV_BAD("SV_SAMPLE: bad scalar argument");
    if (!rt_sv_pack_idx(st, a, tidx, 8, g, ws)) RT_SV_BAD("SV_SAMPLE: invalid tensor argument");
    if (rt_sv_plan(&req, ws, 8, &pl, errcode, errbuf, errsz, "SV_SAMPLE: invalid dims or tensor arguments") < 0) return -1;
    if (!rt_sv_ensure_module(st, errcode, errbuf, errsz)) return -1;
    uint32_t V = (uint32_t)req.p[1], purpose = (uint32_t)req.p[2], nseq = (uint32_t)pl.v[0];
    uint32_t ostride = (uint32_t)req.p[5], ooff = (uint32_t)req.p[6];
    uint64_t pstride = (uint64_t)req.p[3], poff = (uint64_t)req.p[4];
    void *params[] = {&g[0].p, &V, &g[1].p, &nseq, &g[2].p, &g[3].p, &g[4].p, &g[5].p, &purpose, &g[6].p,
                      &pstride, &poff, &g[7].p, &ostride, &ooff};
    return rt_sv_launch(st, RT_SV_FN_SAMPLE, (unsigned)pl.gx, 1u, 1u, 1024u, params, errcode, errbuf, errsz);
}

static int rt_sv_accept(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    static const int tidx[12] = {4, 5, 6, 7, 8, 9, 10, 11, 12, 14, 15, 16};
    W4cReq req = {.op = 5};
    W4cSvSlot ws[12];
    RtSvArg g[12];
    W4cPlan pl;
    int cap = 0;
    for (int i = 0; i < 4; ++i) if (!rt_sv_u64_i64(a[i], &req.p[i])) RT_SV_BAD("SV_SPEC_ACCEPT: bad scalar argument");
    if (!rt_parse_int(a[13], &cap) || !rt_sv_pack_idx(st, a, tidx, 12, g, ws)) RT_SV_BAD("SV_SPEC_ACCEPT: invalid argument");
    if (rt_sv_plan(&req, ws, 12, &pl, errcode, errbuf, errsz, "SV_SPEC_ACCEPT: invalid dims or tensor arguments") < 0) return -1;
    if (!rt_sv_ensure_module(st, errcode, errbuf, errsz)) return -1;
    uint32_t mode = (uint32_t)req.p[0], K = (uint32_t)req.p[2], V = (uint32_t)req.p[3];
    void *params[] = {&mode, &K, &V, &g[0].p, &g[1].p, &g[2].p, &g[3].p, &g[4].p, &g[5].p, &g[6].p, &g[7].p,
                      &g[8].p, &cap, &g[9].p, &g[10].p, &g[11].p};
    return rt_sv_launch(st, RT_SV_FN_ACCEPT, (unsigned)pl.gx, 1u, 1u, 1024u, params, errcode, errbuf, errsz);
}

static uint32_t rt_sv_w4_splits(RtState *st, uint32_t N, uint32_t K) {
    uint32_t sp = rt_l3_default_splits(st, 16u, N, K), sms = (uint32_t)rt_pa_query_sms(st);
    return (uint32_t)w4c_sv_w4_splits((int64_t)sp, (int64_t)N, (int64_t)K, (int64_t)sms);
}

static inline bool rt_sv_w4_use_tc(const RtState *st, uint32_t M, uint32_t N, uint32_t splits) {
    return w4c_sv_w4_use_tc(st->cu.sv_tc_all ? 1 : 0, st->cu.sv_tc_off ? 1 : 0, (int64_t)M, (int64_t)N, (int64_t)splits) != 0;
}

static int rt_sv_w4_tc(RtState *st, CUdeviceptr px, CUdeviceptr pp, CUdeviceptr ps, CUdeviceptr pr, CUdeviceptr po,
                       uint32_t M, uint32_t N, uint32_t K, uint32_t of, uint32_t splits, char *errcode, char *errbuf, size_t errsz) {
    void *params[] = {&px, &pp, &ps, &pr, &po, &M, &N, &K, &of, &splits};
    bool fold = splits > 1u;
    return rt_sv_launch_smem(st, fold ? RT_SV_FN_W4_TCF : RT_SV_FN_W4_TC, (N + 127u) / 128u, (M + 127u) / 128u, 1u, 256u,
                             fold ? RT_SV_TC_SMEM_FOLD : RT_SV_TC_SMEM, params, errcode, errbuf, errsz);
}

static int rt_sv_w4_gemm(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    static const int tidx[7] = {0, 1, 2, 3, 4, 5, 6};
    W4cReq req = {.op = 6};
    W4cSvSlot ws[7];
    RtSvArg g[7];
    W4cPlan pl;
    for (int i = 0; i < 4; ++i) if (!rt_sv_u64_i64(a[7 + i], &req.p[i])) RT_SV_BAD("SV_W4_GEMM: bad scalar argument");
    bool sem_dirty0 = g_rt_l3_sem_dirty;
    if (!rt_sv_pack_idx(st, a, tidx, 7, g, ws)) RT_SV_BAD("SV_W4_GEMM: invalid tensor argument");
    if (g[6].s && g[6].s == g_rt_l3_sem_slot && g[0].s != g[6].s && g[1].s != g[6].s && g[2].s != g[6].s &&
        g[3].s != g[6].s && g[4].s != g[6].s && g[5].s != g[6].s) g_rt_l3_sem_dirty = sem_dirty0;
    req.p[4] = (req.p[1] >= 8 && req.p[1] <= (1 << 24) && req.p[2] >= 128 && req.p[2] <= (1 << 20))
                   ? (int64_t)rt_l3_default_splits(st, 16u, (uint32_t)req.p[1], (uint32_t)req.p[2]) : 1;
    req.p[5] = (int64_t)rt_pa_query_sms(st);
    req.p[6] = (st->cu.sv_gemv_off ? 1 : 0) | (st->cu.sv_tc_off ? 2 : 0) | (st->cu.sv_tc_all ? 4 : 0);
    if (rt_sv_plan(&req, ws, 7, &pl, errcode, errbuf, errsz, "SV_W4_GEMM: invalid dims / slots / alignment / aliasing") < 0) return -1;
    uint32_t M = (uint32_t)req.p[0], N = (uint32_t)req.p[1], K = (uint32_t)req.p[2];
    uint32_t splits = (uint32_t)pl.v[0], of = (uint32_t)pl.v[3];
    uint64_t ctas = pl.v[1];
    size_t osz = of ? 4u : 2u;
    if (pl.flags & 1u) {
        if (!rt_sv_ensure_module(st, errcode, errbuf, errsz)) return -1;
        void *params[] = {&g[0].p, &g[1].p, &g[2].p, &g[3].p, &g[4].p, &M, &N, &K, &of, &splits};
        return rt_sv_launch(st, RT_SV_FN_W4_GEMV, (unsigned)pl.gx, 1u, 1u, (unsigned)pl.bx, params, errcode, errbuf, errsz);
    }
    uint32_t mt = 0;
    if (pl.flags & 2u) {
        if (!rt_sv_ensure_module(st, errcode, errbuf, errsz)) return -1;
        mt = (uint32_t)pl.v[2];
        if (st->cu.sv_tc_ok &&
            rt_sv_w4_tc(st, g[0].p, g[1].p, g[2].p, g[3].p, g[4].p, mt, N, K, of, splits, errcode, errbuf, errsz) < 0) return -1;
        if (!st->cu.sv_tc_ok) mt = 0;
        if (mt == M) return 1;
    }
    if (!rt_l3_ensure_module(st, errcode, errbuf, errsz)) return -1;
    for (uint32_t m0 = mt; m0 < M; m0 += 64u) {
        uint32_t mm = (M - m0) < 64u ? (M - m0) : 64u;
        CUdeviceptr px = g[0].p + (CUdeviceptr)((uint64_t)m0 * K * 2u);
        CUdeviceptr pr = g[3].s ? g[3].p + (CUdeviceptr)((uint64_t)m0 * N * 2u) : 0;
        CUdeviceptr po = g[4].p + (CUdeviceptr)((uint64_t)m0 * N * osz);
        CUdeviceptr pw = splits > 1u ? g[5].p : 0, pm = splits > 1u ? g[6].p : 0;
        int fn = (mm <= 16u) ? RT_L3_FN_GEMM_M16 : (mm <= 32u ? RT_L3_FN_GEMM_M32 : RT_L3_FN_GEMM_M64);
        if (splits > 1u && !rt_l3_sem_zero(st, pm, (size_t)ctas)) { RT_SV_ERR("ERR_CUDA", "SV_W4_GEMM: zeroing split-K counters failed"); return -1; }
        void *params[] = {&px, &g[1].p, &g[2].p, &pr, &po, &pw, &pm, &mm, &N, &K, &of, &splits};
        if (rt_l3_launch(st, fn, (unsigned)ctas, splits, 256u, params, errcode, errbuf, errsz) < 0) return -1;
    }
    return 1;
}

static int rt_sv_lora_fin(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    static const int tidx[3] = {0, 1, 2};
    W4cReq req = {.op = 7};
    W4cSvSlot ws[3];
    RtSvArg g[3];
    W4cPlan pl;
    if (!rt_sv_u64_i64(a[3], &req.p[0]) || !rt_sv_pack_idx(st, a, tidx, 3, g, ws)) RT_SV_BAD("SV_LORA_FIN: bad argument");
    if (rt_sv_plan(&req, ws, 3, &pl, errcode, errbuf, errsz, "SV_LORA_FIN: invalid size / slots / alignment / aliasing") < 0) return -1;
    if (!rt_sv_ensure_module(st, errcode, errbuf, errsz)) return -1;
    uint64_t n = (uint64_t)req.p[0];
    void *params[] = {&g[0].p, &g[1].p, &g[2].p, &n};
    return rt_sv_launch(st, RT_SV_FN_LORA_FIN, (unsigned)pl.gx, 1u, 1u, 256u, params, errcode, errbuf, errsz);
}

static int rt_sv_lora_plan(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    static const int tidx[2] = {0, 3};
    W4cReq req = {.op = 8};
    W4cSvSlot ws[2];
    RtSvArg g[2];
    W4cPlan pl;
    if (!rt_sv_u64_i64(a[1], &req.p[0]) || !rt_sv_u64_i64(a[2], &req.p[1]) || !rt_sv_u64_i64(a[4], &req.p[2]) ||
        !rt_sv_pack_idx(st, a, tidx, 2, g, ws)) RT_SV_BAD("SV_LORA_PLAN: bad argument");
    if (rt_sv_plan(&req, ws, 2, &pl, errcode, errbuf, errsz, "SV_LORA_PLAN: invalid dims / slots / aliasing") < 0) return -1;
    if (!rt_sv_ensure_module(st, errcode, errbuf, errsz)) return -1;
    uint32_t T = (uint32_t)req.p[0], A = (uint32_t)req.p[1], maxch = (uint32_t)req.p[2];
    void *params[] = {&g[0].p, &T, &A, &g[1].p, &maxch};
    return rt_sv_launch_smem(st, RT_SV_FN_LORA_PLAN, 1u, 1u, 1u, 256u, (unsigned)pl.smem, params, errcode, errbuf, errsz);
}

static int rt_sv_lora_sgmv(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    static const int tidx[10] = {0, 1, 2, 3, 4, 5, 6, 7, 8, 9};
    W4cReq req = {.op = 9};
    W4cSvSlot ws[10];
    RtSvArg g[10];
    W4cPlan pl;
    for (int i = 0; i < 8; ++i) if (!rt_sv_u64_i64(a[10 + i], &req.p[i])) RT_SV_BAD("SV_LORA_SGMV: bad scalar argument");
    if (!rt_sv_pack_idx(st, a, tidx, 10, g, ws)) RT_SV_BAD("SV_LORA_SGMV: invalid tensor argument");
    if (rt_sv_plan(&req, ws, 10, &pl, errcode, errbuf, errsz, "SV_LORA_SGMV: invalid dims / pools / alignment / aliasing") < 0) return -1;
    if (!rt_sv_ensure_module(st, errcode, errbuf, errsz)) return -1;
    uint32_t T = (uint32_t)req.p[0], N = (uint32_t)req.p[1], K = (uint32_t)req.p[2], R = (uint32_t)req.p[3];
    uint32_t nseg = (uint32_t)req.p[4], n1 = (uint32_t)req.p[5], n2 = (uint32_t)req.p[6], maxch = (uint32_t)req.p[7];
    uint32_t bf16b = (uint32_t)pl.flags, NS = (uint32_t)pl.v[0], KC = (uint32_t)pl.v[1], NT = (uint32_t)pl.v[2], A = (uint32_t)pl.v[3];
    void *params[] = {&g[0].p, &g[1].p, &g[2].p, &g[3].p, &g[4].p, &g[5].p, &g[6].p, &g[7].p, &g[8].p, &g[9].p,
                      &T, &N, &K, &R, &nseg, &n1, &n2, &maxch, &bf16b, &NS, &NT, &A, &KC};
    if (rt_sv_launch(st, RT_SV_FN_LORA_SHRINK, (unsigned)pl.gx, 1u, 1u, 256u, params, errcode, errbuf, errsz) < 0) return -1;
    return rt_sv_launch(st, RT_SV_FN_LORA_EXPAND, (unsigned)pl.gy, 1u, 1u, 256u, params, errcode, errbuf, errsz);
}

static int rt_sv_rope_table(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    uint32_t P, half;
    double theta, factor, lowf, highf, orig;
    if (!rt_sv_u32(a[2], 1, 1u << 24, &P) || !rt_sv_u32(a[3], 1, 4096, &half) || !rt_sv_f64(a[4], &theta) ||
        !(theta > 1.0) || !rt_sv_f64(a[5], &factor) || !rt_sv_f64(a[6], &lowf) || !rt_sv_f64(a[7], &highf) ||
        !rt_sv_f64(a[8], &orig) || (factor > 1.0 && !(highf > lowf && lowf > 0.0 && orig > 0.0)))
        RT_SV_BAD("SV_ROPE_TABLE expects cos sin P half theta>1 factor low_ff high_ff orig_ctx");
    RtSvArg c, s;
    uint64_t n = (uint64_t)P * half;
    if (!rt_sv_arg(st, a[0], false, DT_F32, n, &c) || !rt_sv_arg(st, a[1], false, DT_F32, n, &s) || c.s == s.s)
        RT_SV_BAD("SV_ROPE_TABLE: distinct cos sin f32[P*half]");
    if (st->cu.is_capturing) { RT_SV_ERR("ERR_CAPTURE", "SV_ROPE_TABLE uploads synchronously; build tables before capture"); return -1; }
    float *hc = (float *)malloc(n * sizeof(float)), *hs = (float *)malloc(n * sizeof(float));
    double *inv = (double *)malloc((size_t)half * sizeof(double));
    if (!hc || !hs || !inv) { free(hc); free(hs); free(inv); RT_SV_ERR("ERR_OOM", "SV_ROPE_TABLE host buffers"); return -1; }
    const double pi2 = 6.283185307179586476925286766559;
    for (uint32_t j = 0; j < half; ++j) {
        double f = pow(theta, -(double)(2u * j) / (double)(2u * half));
        if (factor > 1.0) {
            double wl = pi2 / f, low_wl = orig / lowf, high_wl = orig / highf;
            if (wl > low_wl) f /= factor;
            else if (wl >= high_wl) { double sm = (orig / wl - lowf) / (highf - lowf); f = (1.0 - sm) * f / factor + sm * f; }
        }
        inv[j] = f;
    }
    for (uint32_t p = 0; p < P; ++p)
        for (uint32_t j = 0; j < half; ++j) {
            double ang = (double)p * inv[j];
            hc[(size_t)p * half + j] = (float)cos(ang);
            hs[(size_t)p * half + j] = (float)sin(ang);
        }
    bool cp1 = st->cu.cuMemcpyHtoDAsync_v2 && st->cu.cuMemcpyHtoDAsync_v2(c.p, hc, n * 4u, st->cu.stream) == CUDA_SUCCESS;
    bool cp2 = cp1 && st->cu.cuMemcpyHtoDAsync_v2(s.p, hs, n * 4u, st->cu.stream) == CUDA_SUCCESS;
    CUresult sr = cp1 ? rt_cuda_sync(st) : CUDA_SUCCESS;
    free(hc); free(hs); free(inv);
    if (!cp2 || sr != CUDA_SUCCESS) { st->poisoned = true; RT_SV_ERR("ERR_SESSION_POISONED", "SV_ROPE_TABLE upload failed"); return -1; }
    return 1;
}

static int rt_sv_set(RtState *st, char **a, bool is_f32, char *errcode, char *errbuf, size_t errsz) {
    const char *csv = a[1];
    uint64_t n = 1;
    for (const char *p = csv; *p; ++p) n += (*p == ',');
    if (!*csv) RT_SV_BAD("SV_SET: empty value list");
    RtSvArg d;
    if (!rt_sv_arg(st, a[0], false, -1, n, &d) || rt_dtype_size(d.s->dtype) != 4u ||
        (is_f32 ? d.s->dtype != DT_F32 : (d.s->dtype != DT_I32 && d.s->dtype != DT_U32)))
        RT_SV_BAD("SV_SET: destination must be a %s slot with room for %" PRIu64 " values", is_f32 ? "f32" : "i32|u32", n);
    if (st->cu.is_capturing) { RT_SV_ERR("ERR_CAPTURE", "SV_SET uploads synchronously; not allowed during capture"); return -1; }
    uint32_t *buf = (uint32_t *)malloc(n * 4u);
    if (!buf) { RT_SV_ERR("ERR_OOM", "SV_SET host buffer"); return -1; }
    const char *p = csv;
    for (uint64_t i = 0; i < n; ++i) {
        char *end = NULL;
        errno = 0;
        if (is_f32) { float f = strtof(p, &end); memcpy(&buf[i], &f, 4); }
        else { long long v = strtoll(p, &end, 10); if (errno || v < INT32_MIN || v > (long long)UINT32_MAX) end = NULL; buf[i] = (uint32_t)v; }
        if (!end || end == p || (*end != ',' && *end != '\0') || (*end == '\0' && i + 1 != n)) { free(buf); RT_SV_BAD("SV_SET: malformed value %" PRIu64, i); }
        p = end + (*end == ',' ? 1 : 0);
    }
    bool ok = st->cu.cuMemcpyHtoDAsync_v2 && st->cu.cuMemcpyHtoDAsync_v2(d.p, buf, n * 4u, st->cu.stream) == CUDA_SUCCESS &&
              rt_cuda_sync(st) == CUDA_SUCCESS;
    free(buf);
    if (!ok) { st->poisoned = true; RT_SV_ERR("ERR_SESSION_POISONED", "SV_SET upload failed"); return -1; }
    return 1;
}

static int rt_sv_get(RtState *st, char **a, char *payload, size_t psz, char *errcode, char *errbuf, size_t errsz) {
    uint32_t n;
    if (!rt_sv_u32(a[1], 1, 4096, &n)) RT_SV_BAD("SV_GET_I32: 1 <= n <= 4096");
    RtSvArg s;
    if (!rt_sv_arg(st, a[0], false, DT_I32, n, &s)) RT_SV_BAD("SV_GET_I32: source must be i32|u32 with n values");
    if (st->cu.is_capturing) { RT_SV_ERR("ERR_CAPTURE", "SV_GET_I32 is synchronous; not allowed during capture"); return -1; }
    int32_t buf[4096];
    bool ok = st->cu.cuMemcpyDtoHAsync_v2 && st->cu.cuMemcpyDtoHAsync_v2(buf, s.p, (size_t)n * 4u, st->cu.stream) == CUDA_SUCCESS &&
              rt_cuda_sync(st) == CUDA_SUCCESS;
    if (!ok) { st->poisoned = true; RT_SV_ERR("ERR_SESSION_POISONED", "SV_GET_I32 download failed"); return -1; }
    size_t used = 0;
    payload[0] = '\0';
    for (uint32_t i = 0; i < n; ++i) {
        int w = snprintf(payload + used, psz - used, i ? ",%d" : "%d", buf[i]);
        if (w < 0 || (size_t)w >= psz - used) RT_SV_BAD("SV_GET_I32: reply too large");
        used += (size_t)w;
    }
    return 1;
}

static int rt_sv_copy(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    static const int tidx[2] = {0, 1};
    W4cReq req = {.op = 11};
    W4cSvSlot ws[2];
    RtSvArg g[2];
    W4cPlan pl;
    if (!rt_sv_u64_i64(a[2], &req.p[0]) || !rt_sv_pack_idx(st, a, tidx, 2, g, ws)) RT_SV_BAD("SV_COPY: invalid argument");
    if (rt_sv_plan(&req, ws, 2, &pl, errcode, errbuf, errsz, "SV_COPY: invalid slots / element size / overlap") < 0) return -1;
    if (!st->cu.cuMemcpyDtoDAsync_v2 || st->cu.cuMemcpyDtoDAsync_v2(g[0].p, g[1].p, (size_t)pl.v[0], st->cu.stream) != CUDA_SUCCESS) {
        RT_SV_ERR("ERR_CUDA", "SV_COPY failed");
        return -1;
    }
    return 1;
}

static int rt_sv_zero(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    uint32_t n;
    RtSvArg d;
    if (!rt_sv_u32(a[1], 1, 0x7fffffffu, &n) || !rt_sv_arg(st, a[0], false, -1, n, &d) || rt_dtype_size(d.s->dtype) == 0)
        RT_SV_BAD("SV_ZERO: slot with n >= 1 elements after offset required");
    if (!st->cu.cuMemsetD8Async || st->cu.cuMemsetD8Async(d.p, 0, (size_t)n * rt_dtype_size(d.s->dtype), st->cu.stream) != CUDA_SUCCESS) {
        RT_SV_ERR("ERR_CUDA", "SV_ZERO failed");
        return -1;
    }
    return 1;
}

static int rt_sv_argmax(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    static const int sidx[5] = {1, 2, 7, 8, 9};
    static const int tidx[5] = {0, 3, 4, 5, 6};
    W4cReq req = {.op = 10};
    W4cSvSlot ws[5];
    RtSvArg g[5];
    W4cPlan pl;
    for (int i = 0; i < 5; ++i) if (!rt_sv_u64_i64(a[sidx[i]], &req.p[i])) RT_SV_BAD("SV_ARGMAX: bad scalar argument");
    if (!rt_sv_pack_idx(st, a, tidx, 5, g, ws)) RT_SV_BAD("SV_ARGMAX: invalid tensor argument");
    if (rt_sv_plan(&req, ws, 5, &pl, errcode, errbuf, errsz, "SV_ARGMAX: invalid dims / slots / aliasing") < 0) return -1;
    if (!rt_sv_ensure_module(st, errcode, errbuf, errsz)) return -1;
    uint32_t V = (uint32_t)req.p[1], ostride = (uint32_t)req.p[2], ooff = (uint32_t)req.p[3];
    void *params[] = {&g[0].p, &V, &g[1].p, &g[2].p, &g[3].p, &g[4].p, &ostride, &ooff};
    return rt_sv_launch(st, RT_SV_FN_ARGMAX, (unsigned)pl.gx, (unsigned)pl.gy, 1u, 256u, params, errcode, errbuf, errsz);
}

#endif

static int rt_cuda_serve_try_dispatch(RtState *st, const char *verb, char **toks, int ntoks,
                                      char *payload, size_t psz, char *errcode, char *errbuf, size_t errsz) {
    if (strncmp(verb, "SV_", 3) != 0) return 0;
    payload[0] = '\0';
#ifndef ALIEN_ML_HAVE_W4C_LEAVES
    (void)st; (void)toks; (void)ntoks; (void)psz;
    RT_SV_ERR("ERR_NO_CUDA", "serve_ext requires -DALIEN_ML_HAVE_W4C_LEAVES + rt_w4c_mla_serve_leaves.o");
    return -1;
#else
    static const struct { const char *name; int nargs; } verbs[] = {
        {"SV_PREPARE", 0}, {"SV_PREP", 32}, {"SV_RMSNORM", 7}, {"SV_ROPE_KV", 13}, {"SV_ATTN", 20},
        {"SV_SAMPLE", 15}, {"SV_SPEC_ACCEPT", 17}, {"SV_W4_GEMM", 11}, {"SV_W4_PLAN", 2}, {"SV_ROPE_TABLE", 9},
        {"SV_SET_I32", 2}, {"SV_SET_F32", 2}, {"SV_GET_I32", 2}, {"SV_COPY", 3}, {"SV_ZERO", 2}, {"SV_W4_MODE", 1},
        {"SV_ARGMAX", 10}, {"SV_LORA_FIN", 4}, {"SV_LORA_PLAN", 5}, {"SV_LORA_SGMV", 18},
    };
    int vi = -1;
    for (int i = 0; i < (int)(sizeof(verbs) / sizeof(verbs[0])); ++i)
        if (strcmp(verb, verbs[i].name) == 0) vi = i;
    if (vi < 0) { RT_SV_ERR("ERR_PARSE", "unknown SV verb"); return -1; }
    if (ntoks != 3 + verbs[vi].nargs) { RT_SV_ERR("ERR_PARSE", "%s expects %d arguments", verb, verbs[vi].nargs); return -1; }
    if (!rt_l3_supported(st)) { RT_SV_ERR("ERR_UNSUPPORTED", "SV kernels require a real NVIDIA CUDA device with sm_80 or newer"); return -1; }
    char **a = toks + 3;
    switch (vi) {
        case 0: return rt_sv_ensure_module(st, errcode, errbuf, errsz) && rt_l3_ensure_module(st, errcode, errbuf, errsz) ? 1 : -1;
        case 1: return rt_sv_prep(st, a, errcode, errbuf, errsz);
        case 2: return rt_sv_rmsnorm(st, a, errcode, errbuf, errsz);
        case 3: return rt_sv_rope_kv(st, a, errcode, errbuf, errsz);
        case 4: return rt_sv_attn(st, a, errcode, errbuf, errsz);
        case 5: return rt_sv_sample(st, a, errcode, errbuf, errsz);
        case 6: return rt_sv_accept(st, a, errcode, errbuf, errsz);
        case 7: return rt_sv_w4_gemm(st, a, errcode, errbuf, errsz);
        case 8: {
            uint32_t N, K;
            if (!rt_sv_u32(a[0], 8, 1u << 24, &N) || N % 8u || !rt_sv_u32(a[1], 128, 1u << 20, &K) || K % 128u)
                RT_SV_BAD("SV_W4_PLAN expects N K (N %% 8 == 0, K %% 128 == 0)");
            uint32_t sp = rt_sv_w4_splits(st, N, K);
            snprintf(payload, psz, "%u %" PRIu64, sp, sp > 1u ? (uint64_t)sp * (uint64_t)N : 0u);
            return 1;
        }
        case 9: return rt_sv_rope_table(st, a, errcode, errbuf, errsz);
        case 10: return rt_sv_set(st, a, false, errcode, errbuf, errsz);
        case 11: return rt_sv_set(st, a, true, errcode, errbuf, errsz);
        case 12: return rt_sv_get(st, a, payload, psz, errcode, errbuf, errsz);
        case 13: return rt_sv_copy(st, a, errcode, errbuf, errsz);
        case 14: return rt_sv_zero(st, a, errcode, errbuf, errsz);
        case 16: return rt_sv_argmax(st, a, errcode, errbuf, errsz);
        case 17: return rt_sv_lora_fin(st, a, errcode, errbuf, errsz);
        case 18: return rt_sv_lora_plan(st, a, errcode, errbuf, errsz);
        case 19: return rt_sv_lora_sgmv(st, a, errcode, errbuf, errsz);
        default:
            if (strcmp(a[0], "gemv") == 0) st->cu.sv_gemv_off = false;
            else if (strcmp(a[0], "l3") == 0) st->cu.sv_gemv_off = true;
            else if (strcmp(a[0], "tc") == 0) st->cu.sv_tc_off = false, st->cu.sv_tc_all = false;
            else if (strcmp(a[0], "tcall") == 0) st->cu.sv_tc_all = true;
            else if (strcmp(a[0], "slice") == 0) st->cu.sv_tc_off = true, st->cu.sv_tc_all = false;
            else RT_SV_BAD("SV_W4_MODE expects gemv|l3|tc|tcall|slice");
            return 1;
    }
#endif
}

#ifndef ALIEN_ML_HAVE_W4C_LEAVES
static inline bool rt_sv_w4_use_tc(const RtState *st, uint32_t M, uint32_t N, uint32_t splits) {
    (void)st; (void)M; (void)N; (void)splits; return false;
}
#endif

#endif /* ALIEN_ML_RT_CUDA_SERVE_EXT_H */
