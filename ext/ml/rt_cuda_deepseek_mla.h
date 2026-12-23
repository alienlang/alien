#ifndef ALIEN_ML_RT_CUDA_DEEPSEEK_MLA_H
#define ALIEN_ML_RT_CUDA_DEEPSEEK_MLA_H

/* -------------------------------------------------------------------------
 * DeepSeek-V3 / R1 serving kernels (Wave 6): thin C11 CUDA driver wrappers.
 * Pure-CPU validation, shape/overflow/aliasing/alignment checks and grid/chunk
 * planning live in ext/ml/kernels/rt_w4c_mla_serve_leaves.aln (w4c_ds_plan_op).
 * Pure-Alien PTX overlay (rt_cuda_deepseek_mla_ptx.h) is emitted at build time
 * from ext/ml/kernels/emit_deepseek_mla.aln (0 .local, 0 spills, 0 B stack).
 * ------------------------------------------------------------------------- */

#include "rt_common.h"

#ifdef ALIEN_ML_HAVE_GENERATED_PTX
#ifndef ALIEN_ML_HAVE_W4C_LEAVES
#error "rt_cuda_deepseek_mla.h requires -DALIEN_ML_HAVE_W4C_LEAVES + rt_w4c_mla_serve_leaves.o on PTX builds"
#endif
#include "rt_cuda_deepseek_mla_ptx.h"
#endif


#ifdef ALIEN_ML_HAVE_W4C_LEAVES
extern int64_t w4c_ds_plan_op(const uint8_t *req, int64_t req_len, const uint8_t *slots, int64_t slots_len,
                              uint8_t *out, int64_t out_len);
#endif

enum {
    RT_DS_FN_PREP, RT_DS_FN_ATTN, RT_DS_FN_COMBINE, RT_DS_FN_ROUTE, RT_DS_FN_ARGMAX_PART,
    RT_DS_FN_ARGMAX_FINAL, RT_DS_FN_UNPACK, RT_DS_FN_ADD_RMSNORM, RT_DS_FN_MOE_GU, RT_DS_FN_COUNT
};

typedef struct {
    CUmodule mod;
    CUfunction fn[RT_DS_FN_COUNT];
} RtDsState;

#define RT_DS_ERR(code, ...) do { strcpy(errcode, code); snprintf(errbuf, errsz, __VA_ARGS__); } while (0)
#define RT_DS_LAT 576u
#define RT_DS_HALF 32u

static bool rt_ds_ensure_module(RtState *st, char *errcode, char *errbuf, size_t errsz) {
    RtDsState *ds = (RtDsState *)st->ds_state;
    if (ds && ds->mod) return true;
    if (st->cu.is_capturing) { RT_DS_ERR("ERR_CAPTURE", "run DS_PREPARE before CUDA Graph capture"); return false; }
#ifndef ALIEN_ML_HAVE_GENERATED_PTX
    RT_DS_ERR("ERR_NO_CUDA", "deepseek_mla built without generated PTX overlay");
    return false;
#else
    if (!ds) {
        ds = (RtDsState *)calloc(1, sizeof(*ds));
        if (!ds) { RT_DS_ERR("ERR_OOM", "DeepSeek MLA state allocation failed"); return false; }
        st->ds_state = ds;
    }
    static const char *const names[RT_DS_FN_COUNT] = {
        "ds_mla_prep", "ds_mla_attn", "ds_mla_combine", "ds_route", "ds_argmax_part",
        "ds_argmax_final", "ds_w4_unpack_f32", "ds_add_rmsnorm", "ds_moe_gu_w4",
    };
    CUmodule mod = NULL;
    bool ok = st->cu.cuModuleLoadDataEx(&mod, RT_DS_PTX, 0, NULL, NULL) == CUDA_SUCCESS && mod;
    for (int i = 0; ok && i < RT_DS_FN_COUNT; ++i)
        ok = st->cu.cuModuleGetFunction(&ds->fn[i], mod, names[i]) == CUDA_SUCCESS;
    if (!ok) {
        if (mod && st->cu.cuModuleUnload) (void)st->cu.cuModuleUnload(mod);
        memset(ds, 0, sizeof(*ds));
        RT_DS_ERR("ERR_CUDA", "DeepSeek MLA module load failed");
        return false;
    }
    ds->mod = mod;
    return true;
#endif
}

static int rt_ds_launch(RtState *st, int fn, unsigned gx, unsigned gy, unsigned gz, unsigned bx, void **params,
                        char *errcode, char *errbuf, size_t errsz) {
    RtDsState *ds = (RtDsState *)st->ds_state;
    CUresult r = st->cu.cuLaunchKernel(ds->fn[fn], gx, gy, gz, bx, 1u, 1u, 0u, st->cu.stream, params, NULL);
    if (r != CUDA_SUCCESS) { RT_DS_ERR("ERR_CUDA", "DeepSeek kernel %d launch failed: %d", fn, (int)r); return -1; }
    st->cuda_launches++;
    return 1;
}

/* Shared helpers also reused by rt_cuda_{kimi_fp8,llama4,mla_fp8,moe_w4_tc}.h. */
static bool rt_ds_mul3(uint64_t a, uint64_t b, uint64_t c, uint64_t *out) {
    uint64_t ab = 0;
    return !__builtin_mul_overflow(a, b, &ab) && !__builtin_mul_overflow(ab, c, out);
}

static bool rt_ds_fits(const RtSlot *s, RtDtype dt, uint64_t n) {
    return rt_l3_fits(s, dt, n) && (s->dev_ptr & 15u) == 0;
}

static bool rt_ds_parse_f64(const char *tok, double *out) {
    char *end = NULL;
    double v = strtod(tok, &end);
    if (!end || end == tok || *end || !isfinite(v)) return false;
    *out = v;
    return true;
}

static bool rt_ds_ints(char **a, int n, int *v, const int *lo, const int *hi) {
    for (int i = 0; i < n; ++i)
        if (!rt_parse_int(a[i], &v[i]) || v[i] < lo[i] || v[i] > hi[i]) return false;
    return true;
}

static bool rt_ds_slots(RtState *st, char **a, int n, RtSlot **out, const bool *optional) {
    for (int i = 0; i < n; ++i)
        if (!rt_l3_slot(st, a[i], optional ? optional[i] : false, &out[i])) return false;
    return true;
}

static bool rt_ds_capture(RtState *st, char **a, int n, char *errcode, char *errbuf, size_t errsz) {
    uint64_t h[RT_FLASH_NSLOTS];
    if (n > RT_FLASH_NSLOTS) n = RT_FLASH_NSLOTS;
    for (int i = 0; i < n; ++i) if (!rt_parse_u64(a[i], &h[i])) h[i] = 0;
    return rt_cuda_flash_capture_slots(st, h, n, errcode, errbuf, errsz);
}

static bool rt_ds_parse_raw_ints(char **a, int n, int64_t *dst) {
    for (int i = 0; i < n; ++i) {
        int v = 0;
        if (!rt_parse_int(a[i], &v)) return false;
        dst[i] = (int64_t)v;
    }
    return true;
}

static int64_t rt_ds_plan(const W4cReq *req, RtSlot *const *s, int ns, int tag_i, const RtSlot *tag_ref,
                          W4cPlan *out, char *errcode, char *errbuf, size_t errsz, const char *msg) {
    memset(out, 0, sizeof(*out));
#ifdef ALIEN_ML_HAVE_W4C_LEAVES
    W4cSlot ws[11] = {{0}};
    for (int i = 0; i < ns; ++i) ws[i] = w4c_pack_slot(s[i], i == tag_i && s[i] && s[i] == tag_ref);
    int64_t rc = w4c_ds_plan_op((const uint8_t *)req, (int64_t)sizeof(*req),
                                (const uint8_t *)ws, (int64_t)((size_t)ns * sizeof(W4cSlot)),
                                (uint8_t *)out, (int64_t)sizeof(*out));
    if (rc < 0) RT_DS_ERR("ERR_INVALID_ARG", "%s", msg);
    return rc;
#else
    (void)req; (void)s; (void)ns; (void)tag_i; (void)tag_ref; (void)msg;
    RT_DS_ERR("ERR_NO_CUDA", "deepseek_mla requires -DALIEN_ML_HAVE_W4C_LEAVES + rt_w4c_mla_serve_leaves.o");
    return -1;
#endif
}

/* DS_YARN_TABLE cos sin P half theta factor orig_max beta_fast beta_slow mscale mscale_all_dim qk_head_dim */
static int rt_ds_yarn_table(RtState *st, char **a, char *payload, size_t psz, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *s[2] = {NULL, NULL};
    W4cReq req = {.op = 0};
    W4cPlan pl;
    double theta = 0, factor = 0, bf = 0, bs = 0, msc = 0, msa = 0;
    int pi[4];
    if (!rt_ds_slots(st, a, 2, s, NULL) || !rt_parse_int(a[2], &pi[0]) || !rt_parse_int(a[3], &pi[1]) ||
        !rt_ds_parse_f64(a[4], &theta) || !rt_ds_parse_f64(a[5], &factor) || !rt_parse_int(a[6], &pi[2]) ||
        !rt_ds_parse_f64(a[7], &bf) || !rt_ds_parse_f64(a[8], &bs) || !rt_ds_parse_f64(a[9], &msc) ||
        !rt_ds_parse_f64(a[10], &msa) || !rt_parse_int(a[11], &pi[3]) ||
        !(theta > 1.0) || !(factor >= 1.0) || !(bf > 0.0) || !(bs > 0.0) || msc < 0.0 || msa < 0.0) {
        RT_DS_ERR("ERR_INVALID_ARG", "DS_YARN_TABLE expects cos sin f32[P*half] P half theta factor>=1 orig beta_fast beta_slow mscale mscale_all_dim qk_head_dim");
        return -1;
    }
    for (int i = 0; i < 4; ++i) req.p[i] = pi[i];
    if (rt_ds_plan(&req, s, 2, 1, s[0], &pl, errcode, errbuf, errsz, "DS_YARN_TABLE: invalid dims or f32 cos/sin slots") < 0)
        return -1;
    if (st->cu.is_capturing) { RT_DS_ERR("ERR_CAPTURE", "DS_YARN_TABLE uploads synchronously; build tables before capture"); return -1; }
    int P = pi[0], half = pi[1], orig = pi[2], qkd = pi[3];
    const double two_pi = 6.283185307179586476925286766559005768, dim = 2.0 * half;
    double lo = floor(dim * log((double)orig / (bf * two_pi)) / (2.0 * log(theta)));
    double hi = ceil(dim * log((double)orig / (bs * two_pi)) / (2.0 * log(theta)));
    if (lo < 0.0) lo = 0.0;
    if (hi > dim - 1.0) hi = dim - 1.0;
    if (hi == lo) hi += 0.001;
    double ms_num = factor <= 1.0 ? 1.0 : 0.1 * msc * log(factor) + 1.0;
    double ms_den = factor <= 1.0 ? 1.0 : 0.1 * msa * log(factor) + 1.0;
    double cs_scale = ms_num / ms_den;
    size_t n = (size_t)pl.v[0];
    float *hc = (float *)malloc(n * sizeof(float)), *hs = (float *)malloc(n * sizeof(float));
    float *inv = (float *)malloc((size_t)half * sizeof(float));
    if (!hc || !hs || !inv) { free(hc); free(hs); free(inv); RT_DS_ERR("ERR_OOM", "DS_YARN_TABLE host buffers"); return -1; }
    for (int j = 0; j < half; ++j) {
        double extra = pow(theta, -(double)(2 * j) / dim), inter = extra / factor;
        double ramp = ((double)j - lo) / (hi - lo);
        ramp = ramp < 0.0 ? 0.0 : ramp > 1.0 ? 1.0 : ramp;
        inv[j] = (float)(inter * ramp + extra * (1.0 - ramp));
    }
    for (int p = 0; p < P; ++p)
        for (int j = 0; j < half; ++j) {
            volatile float ang = (float)p * inv[j];
            hc[(size_t)p * half + j] = (float)(cos((double)ang) * cs_scale);
            hs[(size_t)p * half + j] = (float)(sin((double)ang) * cs_scale);
        }
    bool cp1 = st->cu.cuMemcpyHtoDAsync_v2 && st->cu.cuMemcpyHtoDAsync_v2(s[0]->dev_ptr, hc, n * 4u, st->cu.stream) == CUDA_SUCCESS;
    bool cp2 = cp1 && st->cu.cuMemcpyHtoDAsync_v2(s[1]->dev_ptr, hs, n * 4u, st->cu.stream) == CUDA_SUCCESS;
    CUresult sr = cp1 ? rt_cuda_sync(st) : CUDA_SUCCESS;
    free(hc); free(hs); free(inv);
    if (!cp2 || sr != CUDA_SUCCESS) {
        if (sr != RT_CUDA_ERROR_DIST_TIMEOUT || st->poisoned) st->poisoned = true;
        RT_DS_ERR(sr == RT_CUDA_ERROR_DIST_TIMEOUT && !st->poisoned ? "ERR_DIST_TIMEOUT" : "ERR_SESSION_POISONED",
                  "DS_YARN_TABLE upload failed");
        return -1;
    }
    double m_all = (factor <= 1.0 || msa == 0.0) ? 1.0 : 0.1 * msa * log(factor) + 1.0;
    snprintf(payload, psz, "%.9g", (1.0 / sqrt((double)qkd)) * m_all * m_all);
    return 1;
}

static int rt_ds_mla_prep(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *s[9];
    W4cReq req = {.op = 1};
    W4cPlan pl;
    double eps = 0;
    if (!rt_ds_slots(st, a, 9, s, NULL) || !rt_ds_parse_raw_ints(a + 9, 3, req.p) ||
        !rt_ds_parse_f64(a[12], &eps) || !(eps > 0.0) || !(eps < 1.0)) {
        RT_DS_ERR("ERR_INVALID_ARG", "DS_MLA_PREP expects qkva qnw kvnw cos sin pos slots qa_out cache T rq P eps");
        return -1;
    }
    if (rt_ds_plan(&req, s, 9, -1, NULL, &pl, errcode, errbuf, errsz,
                   "DS_MLA_PREP: slot dtype / size / 16-byte alignment / aliasing mismatch") < 0) return -1;
    if (!rt_ds_ensure_module(st, errcode, errbuf, errsz) || !rt_ds_capture(st, a, 9, errcode, errbuf, errsz)) return -1;
    CUdeviceptr p[9];
    for (int i = 0; i < 9; ++i) p[i] = s[i]->dev_ptr;
    uint32_t urq = (uint32_t)req.p[1], up = (uint32_t)req.p[2], uns = (uint32_t)pl.v[0];
    float feps = (float)eps;
    void *params[] = {&p[0], &p[1], &p[2], &p[3], &p[4], &p[5], &p[6], &p[7], &p[8], &urq, &up, &uns, &feps};
    return rt_ds_launch(st, RT_DS_FN_PREP, (unsigned)pl.gx, 1u, 1u, 256u, params, errcode, errbuf, errsz);
}

static int rt_ds_mla_attn(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *s[11];
    static const bool opt[11] = {false, false, false, false, false, false, false, false, true, true, false};
    W4cReq req = {.op = 2};
    W4cPlan pl;
    double scale = 0;
    if (!rt_ds_slots(st, a, 11, s, opt) || !rt_ds_parse_raw_ints(a + 11, 7, req.p) ||
        !rt_ds_parse_f64(a[18], &scale) || !(scale > 0.0)) {
        RT_DS_ERR("ERR_INVALID_ARG", "DS_MLA_ATTN expects qlat q cos sin cache bt rowseq rowlen part_o|0 part_ml|0 out T H mbps nseq P chunk nsplit scale");
        return -1;
    }
    if (rt_ds_plan(&req, s, 11, -1, NULL, &pl, errcode, errbuf, errsz,
                   "DS_MLA_ATTN: dim / slot / alignment / aliasing mismatch") < 0) return -1;
    if (!rt_ds_ensure_module(st, errcode, errbuf, errsz) || !rt_ds_capture(st, a, 11, errcode, errbuf, errsz)) return -1;
    CUdeviceptr p[11];
    for (int i = 0; i < 11; ++i) p[i] = s[i] ? s[i]->dev_ptr : 0;
    uint32_t uH = (uint32_t)req.p[1], umb = (uint32_t)req.p[2], uns = (uint32_t)req.p[3];
    uint32_t nslots = (uint32_t)pl.v[0], uP = (uint32_t)req.p[4], uch = (uint32_t)req.p[5];
    float sl2 = (float)(scale * 1.4426950408889634);
    void *params[] = {&p[0], &p[1], &p[2], &p[3], &p[4], &p[5], &p[6], &p[7], &p[8], &p[9], &p[10],
                      &uH, &umb, &uns, &nslots, &uP, &uch, &sl2};
    if (rt_ds_launch(st, RT_DS_FN_ATTN, (unsigned)pl.gx, (unsigned)pl.gy, (unsigned)pl.gz, 256u, params,
                     errcode, errbuf, errsz) < 0) return -1;
    if (req.p[6] == 1) return 1;
    uint32_t usp = (uint32_t)req.p[6];
    void *cparams[] = {&p[8], &p[9], &p[10], &uH, &usp};
    return rt_ds_launch(st, RT_DS_FN_COMBINE, (unsigned)pl.gy, uH, 1u, 128u, cparams, errcode, errbuf, errsz);
}

static int rt_ds_route(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *s[4];
    W4cReq req = {.op = 3};
    W4cPlan pl;
    double rs = 0;
    if (!rt_ds_slots(st, a, 4, s, NULL) || !rt_ds_parse_raw_ints(a + 4, 6, req.p) ||
        !rt_ds_parse_f64(a[10], &rs) || !(rs > 0.0)) {
        RT_DS_ERR("ERR_INVALID_ARG", "DS_ROUTE expects logits bias ids wts T E ngroup topk_group K norm rscale>0");
        return -1;
    }
    if (rt_ds_plan(&req, s, 4, -1, NULL, &pl, errcode, errbuf, errsz, "DS_ROUTE: invalid dims or slots") < 0) return -1;
    if (!rt_ds_ensure_module(st, errcode, errbuf, errsz) || !rt_ds_capture(st, a, 4, errcode, errbuf, errsz)) return -1;
    CUdeviceptr p0 = s[0]->dev_ptr, p1 = s[1]->dev_ptr, p2 = s[2]->dev_ptr, p3 = s[3]->dev_ptr;
    uint32_t uE = (uint32_t)req.p[1], ug = (uint32_t)req.p[2], utg = (uint32_t)req.p[3];
    uint32_t uK = (uint32_t)req.p[4], un = (uint32_t)req.p[5];
    float frs = (float)rs;
    void *params[] = {&p0, &p1, &p2, &p3, &uE, &ug, &utg, &uK, &un, &frs};
    return rt_ds_launch(st, RT_DS_FN_ROUTE, (unsigned)pl.gx, 1u, 1u, 256u, params, errcode, errbuf, errsz);
}

static int rt_ds_argmax_part(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *s[2];
    W4cReq req = {.op = 4};
    W4cPlan pl;
    if (!rt_ds_slots(st, a, 2, s, NULL) || !rt_ds_parse_raw_ints(a + 2, 4, req.p)) {
        RT_DS_ERR("ERR_INVALID_ARG", "DS_ARGMAX_PART expects logits out B Vl W rank");
        return -1;
    }
    if (rt_ds_plan(&req, s, 2, -1, NULL, &pl, errcode, errbuf, errsz, "DS_ARGMAX_PART: invalid dims or slots") < 0) return -1;
    if (!rt_ds_ensure_module(st, errcode, errbuf, errsz) || !rt_ds_capture(st, a, 2, errcode, errbuf, errsz)) return -1;
    CUdeviceptr p0 = s[0]->dev_ptr, p1 = s[1]->dev_ptr;
    uint32_t uv = (uint32_t)req.p[1], uw = (uint32_t)req.p[2], ur = (uint32_t)req.p[3];
    void *params[] = {&p0, &p1, &uv, &uw, &ur};
    return rt_ds_launch(st, RT_DS_FN_ARGMAX_PART, (unsigned)pl.gx, 1u, 1u, 256u, params, errcode, errbuf, errsz);
}

static int rt_ds_argmax_final(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *s[2];
    W4cReq req = {.op = 5};
    W4cPlan pl;
    if (!rt_ds_slots(st, a, 2, s, NULL) || !rt_ds_parse_raw_ints(a + 2, 2, req.p)) {
        RT_DS_ERR("ERR_INVALID_ARG", "DS_ARGMAX_FINAL expects cand tok B W");
        return -1;
    }
    if (rt_ds_plan(&req, s, 2, -1, NULL, &pl, errcode, errbuf, errsz, "DS_ARGMAX_FINAL: invalid dims or slots") < 0) return -1;
    if (!rt_ds_ensure_module(st, errcode, errbuf, errsz) || !rt_ds_capture(st, a, 2, errcode, errbuf, errsz)) return -1;
    CUdeviceptr p0 = s[0]->dev_ptr, p1 = s[1]->dev_ptr;
    uint32_t ub = (uint32_t)req.p[0], uw = (uint32_t)req.p[1];
    void *params[] = {&p0, &p1, &ub, &uw};
    return rt_ds_launch(st, RT_DS_FN_ARGMAX_FINAL, 1u, 1u, 1u, 64u, params, errcode, errbuf, errsz);
}

static int rt_ds_w4_unpack(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *s[3];
    W4cReq req = {.op = 6};
    W4cPlan pl;
    if (!rt_ds_slots(st, a, 3, s, NULL) || !rt_ds_parse_raw_ints(a + 3, 2, req.p)) {
        RT_DS_ERR("ERR_INVALID_ARG", "DS_W4_UNPACK_F32 expects packed scales out N K");
        return -1;
    }
    if (rt_ds_plan(&req, s, 3, -1, NULL, &pl, errcode, errbuf, errsz, "DS_W4_UNPACK_F32: invalid dims or slots") < 0) return -1;
    if (!rt_ds_ensure_module(st, errcode, errbuf, errsz) || !rt_ds_capture(st, a, 3, errcode, errbuf, errsz)) return -1;
    CUdeviceptr p0 = s[0]->dev_ptr, p1 = s[1]->dev_ptr, p2 = s[2]->dev_ptr;
    uint32_t un = (uint32_t)req.p[0], uk = (uint32_t)req.p[1];
    void *params[] = {&p0, &p1, &p2, &un, &uk};
    return rt_ds_launch(st, RT_DS_FN_UNPACK, (unsigned)pl.gx, 1u, 1u, 256u, params, errcode, errbuf, errsz);
}

static int rt_ds_add_rmsnorm(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *s[5];
    static const bool opt[5] = {false, true, false, true, false};
    W4cReq req = {.op = 7};
    W4cPlan pl;
    double eps = 0;
    if (!rt_ds_slots(st, a, 5, s, opt) || !rt_ds_parse_raw_ints(a + 5, 2, req.p) ||
        !rt_ds_parse_f64(a[7], &eps) || !(eps >= 0.0) || !(eps < 1.0)) {
        RT_DS_ERR("ERR_INVALID_ARG", "DS_ADD_RMSNORM expects x delta|0 w x_out|0 y M D eps");
        return -1;
    }
    if (rt_ds_plan(&req, s, 5, 3, s[0], &pl, errcode, errbuf, errsz, "DS_ADD_RMSNORM: invalid dims / slots / aliasing") < 0)
        return -1;
    if (!rt_ds_ensure_module(st, errcode, errbuf, errsz) || !rt_ds_capture(st, a, 5, errcode, errbuf, errsz)) return -1;
    CUdeviceptr p[5];
    for (int i = 0; i < 5; ++i) p[i] = s[i] ? s[i]->dev_ptr : 0;
    uint32_t ud = (uint32_t)req.p[1];
    float fe = (float)eps;
    void *params[] = {&p[0], &p[1], &p[2], &p[3], &p[4], &ud, &fe};
    return rt_ds_launch(st, RT_DS_FN_ADD_RMSNORM, (unsigned)pl.gx, 1u, 1u, 1024u, params, errcode, errbuf, errsz);
}

static int rt_ds_moe_gu(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *s[5];
    W4cReq req = {.op = 8};
    W4cPlan pl;
    if (!rt_ds_slots(st, a, 5, s, NULL) || !rt_ds_parse_raw_ints(a + 5, 5, req.p)) {
        RT_DS_ERR("ERR_INVALID_ARG", "DS_MOE_GU_W4 expects x packed scales ids inter T I D E K");
        return -1;
    }
    if (rt_ds_plan(&req, s, 5, -1, NULL, &pl, errcode, errbuf, errsz, "DS_MOE_GU_W4: invalid dims / slots / aliasing") < 0)
        return -1;
    if (!rt_ds_ensure_module(st, errcode, errbuf, errsz) || !rt_ds_capture(st, a, 5, errcode, errbuf, errsz)) return -1;
    CUdeviceptr p[5];
    for (int i = 0; i < 5; ++i) p[i] = s[i]->dev_ptr;
    uint32_t ui = (uint32_t)req.p[1], ud = (uint32_t)req.p[2], ue = (uint32_t)req.p[3], uk = (uint32_t)req.p[4];
    void *params[] = {&p[0], &p[1], &p[2], &p[3], &p[4], &ui, &ud, &ue, &uk};
    return rt_ds_launch(st, RT_DS_FN_MOE_GU, (unsigned)pl.gx, (unsigned)pl.gy, 1u, 128u, params, errcode, errbuf, errsz);
}

static RtStFile *rt_ds_loader_file(RtState *st, const char *fid, const char *verb, RtStState **out_s, char *errcode,
                                   char *errbuf, size_t errsz) {
    if (st->cu.is_capturing) { RT_DS_ERR("ERR_CAPTURE", "%s is not allowed during CUDA Graph capture", verb); return NULL; }
    if (!rt_st_cuda_ok(st) || !rt_w4t_supported(st)) { RT_DS_ERR("ERR_UNSUPPORTED", "%s requires an sm_80+ CUDA device", verb); return NULL; }
    RtStState *s = rt_st_state(st);
    RtStFile *f = s ? rt_st_file(s, fid) : NULL;
    if (!f) { RT_DS_ERR("ERR_STALE_HANDLE", "%s: invalid safetensors handle", verb); return NULL; }
    if (!rt_st_ensure_module(st, s, errcode, errbuf, errsz) || !rt_w4t_ensure_module(st, errcode, errbuf, errsz)) return NULL;
    *out_s = s;
    return f;
}

static int rt_ds_load_window(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtStState *s = NULL;
    RtStFile *f = rt_ds_loader_file(st, a[0], "DS_LOAD_WINDOW", &s, errcode, errbuf, errsz);
    if (!f) return -1;
    RtSlot *dst = NULL;
    uint64_t off = 0, n = 0, end = 0;
    RtStQuantSrc q;
    int ti = rt_st_quant_src(f, a[1], &q);
    if (ti == -2 || ti < 0 || !rt_l3_slot(st, a[2], false, &dst) || !rt_parse_u64(a[3], &off)) {
        RT_DS_ERR(ti == -1 ? "ERR_NOT_FOUND" : "ERR_INVALID_ARG", "DS_LOAD_WINDOW: unknown tensor, bad window or slot");
        return -1;
    }
    const RtStTensor *t = &f->tensors[ti];
    int trt = rt_st_dtypes[t->dtype].rt;
    int sc = trt >= 0 ? rt_st_float_code((RtDtype)trt) : -1, dc = rt_st_float_code(dst->dtype);
    if (t->rank != 2 || sc < 0 || dc < 0 || !rt_ds_mul3(q.nr, q.nc, 1, &n) || __builtin_add_overflow(off, n, &end) ||
        end > (uint64_t)dst->numel) {
        RT_DS_ERR("ERR_INVALID_ARG", "DS_LOAD_WINDOW: 2-D float tensor window must fit the float slot");
        return -1;
    }
    CUdeviceptr d = dst->dev_ptr + (CUdeviceptr)(off * rt_dtype_size(dst->dtype));
    if ((RtDtype)trt == dst->dtype) return rt_st_quant_upload(st, s, f, &q, d, errcode, errbuf, errsz) ? 1 : -1;
    CUdeviceptr tmp = 0;
    size_t talloc = 0;
    if (!rt_cuda_alloc_dev(st, (size_t)(n * (uint64_t)rt_st_dtypes[t->dtype].size), &tmp, &talloc)) {
        RT_DS_ERR("ERR_OOM", "DS_LOAD_WINDOW: temporary device buffer allocation failed");
        return -1;
    }
    bool ok = rt_st_quant_upload(st, s, f, &q, tmp, errcode, errbuf, errsz);
    if (ok) {
        void *params[] = {&tmp, &d, &n, &sc, &dc};
        ok = rt_st_launch(st, s->fn_convert, n < ((uint64_t)1 << 26) ? n : ((uint64_t)1 << 26), params, errcode, errbuf, errsz) > 0;
    }
    if (!st->poisoned) (void)rt_cuda_sync(st);
    rt_cuda_free_dev(st, tmp, talloc);
    return ok ? 1 : -1;
}

static bool rt_ds_ct_tensor(RtState *st, RtStState *s, const RtStFile *f, const char *base, uint64_t rows,
                            uint64_t cols, int *ip, int *is, char *errcode, char *errbuf, size_t errsz) {
    char np[192], ns[192], nshape[192];
    snprintf(np, sizeof(np), "%s.weight_packed", base);
    snprintf(ns, sizeof(ns), "%s.weight_scale", base);
    snprintf(nshape, sizeof(nshape), "%s.weight_shape", base);
    int a = rt_st_lookup(f, np), b = rt_st_lookup(f, ns), c = rt_st_lookup(f, nshape);
    if (a < 0 || b < 0 || c < 0) { RT_DS_ERR("ERR_NOT_FOUND", "compressed-tensors weight %.150s not found", base); return false; }
    const RtStTensor *tp = &f->tensors[a], *ts = &f->tensors[b], *tsh = &f->tensors[c];
    int prt = rt_st_dtypes[tp->dtype].rt, srt = rt_st_dtypes[ts->dtype].rt;
    int64_t shape[2] = {0, 0};
    bool ok = (prt == (int)DT_I32 || prt == (int)DT_U32) && tp->rank == 2 && tp->shape[0] == rows &&
              tp->shape[1] == cols / 8u && srt >= 0 && rt_st_float_code((RtDtype)srt) >= 0 && ts->rank == 2 &&
              ts->shape[0] == rows && ts->shape[1] == cols / 128u && rt_st_dtypes[tsh->dtype].rt == (int)DT_I64 &&
              tsh->rank == 1 && tsh->shape[0] == 2u;
    if (ok) {
        const RtStShard *sh = &f->shards[tsh->shard];
        ok = rt_st_upload(st, s, sh, sh->data_off + tsh->begin, 16u, 0, shape, errcode, errbuf, errsz) &&
             shape[0] == (int64_t)rows && shape[1] == (int64_t)cols;
    }
    if (!ok) {
        if (!errcode[0]) RT_DS_ERR("ERR_INVALID_ARG", "compressed-tensors weight %.150s: bad dtype or shape", base);
        return false;
    }
    *ip = a; *is = b;
    return true;
}

static bool rt_ds_guarded_rows(uint8_t *dst, const uint8_t *src, uint64_t rows, uint64_t src_pitch, uint64_t len) {
    if (len > (uint64_t)SIZE_MAX || src_pitch > (uint64_t)SIZE_MAX) return false;
    return rt_st_guarded_copy_rows(dst, (size_t)len, src, (size_t)src_pitch, (size_t)len, rows);
}

static bool rt_ds_upload_strided(RtState *st, RtStState *s, const RtStShard *sh, uint64_t off, uint64_t rows,
                                 uint64_t src_pitch, uint64_t col_off, uint64_t len, CUdeviceptr dst, char *errcode,
                                 char *errbuf, size_t errsz) {
    if (!rt_st_check_size(sh, errcode, errbuf, errsz)) return false;
    W4cReq req = {.op = 10, .p = {(int64_t)off, (int64_t)rows, (int64_t)src_pitch, (int64_t)col_off,
                                  (int64_t)len, (int64_t)sh->map_len, (int64_t)RT_ST_CHUNK}};
    W4cPlan pl;
    int64_t rc = rt_ds_plan(&req, NULL, 0, -1, NULL, &pl, errcode, errbuf, errsz, "strided tensor slice outside the mapping");
    if (rc < 0) return false;
    if (rc > 0) return true;
    rt_st_pinned_init(st, s);
    uint64_t max_rows = pl.v[0];
    if (!s->pinned[0] || max_rows == 0)
        return rt_st_upload_strided_rows(st, s, sh, off, rows, src_pitch, col_off, len, len, dst, errcode, errbuf, errsz);
    const uint8_t *src = sh->map + off + col_off;
    double t0 = rt_st_now();
    int b = 0;
    for (uint64_t r = 0; r < rows;) {
        uint64_t take = rows - r < max_rows ? rows - r : max_rows;
        if (!rt_st_wait_buf(st, s, b)) { RT_DS_ERR("ERR_SESSION_POISONED", "staging event sync failed"); return false; }
        if (!rt_ds_guarded_rows(s->pinned[b], src + r * src_pitch, take, src_pitch, len)) {
            RT_DS_ERR("ERR_IO", "safetensors file pages vanished during load (truncated?)");
            return false;
        }
        CUresult cr = st->cu.cuMemcpyHtoDAsync_v2(dst + (CUdeviceptr)(r * len), s->pinned[b], (size_t)(take * len), st->cu.stream);
        if (cr == CUDA_SUCCESS) cr = st->cu.cuEventRecord(s->ev[b], st->cu.stream);
        if (cr != CUDA_SUCCESS) { st->poisoned = true; RT_DS_ERR("ERR_CUDA", "staged strided upload failed: %d", (int)cr); return false; }
        s->ev_pending[b] = true;
        b ^= 1;
        r += take;
    }
    s->bytes_loaded += rows * len;
    s->load_seconds += rt_st_now() - t0;
    return true;
}

static bool rt_ds_scales_f32(RtState *st, RtStState *s, const RtStTensor *t, CUdeviceptr raw, CUdeviceptr dst,
                             uint64_t n, char *errcode, char *errbuf, size_t errsz) {
    int sc = rt_st_float_code((RtDtype)rt_st_dtypes[t->dtype].rt), dc = 0;
    void *params[] = {&raw, &dst, &n, &sc, &dc};
    return rt_st_launch(st, s->fn_convert, n, params, errcode, errbuf, errsz) > 0;
}

typedef struct { int layer; uint32_t I, i0, If, D; CUdeviceptr cbuf, raw; } RtDsMoeGeom;

static bool rt_ds_load_gate_up(RtState *st, RtStState *s, const RtStFile *f, const RtDsMoeGeom *g, int ge,
                               CUdeviceptr dpgu, CUdeviceptr dsgu, char *errcode, char *errbuf, size_t errsz) {
    static const char *const proj[2] = {"gate_proj", "up_proj"};
    uint64_t wrow = (uint64_t)g->D / 8u * 4u, srow_n = g->D / 128u;
    for (int k = 0; k < 2; ++k) {
        char base[160];
        int ip = -1, is = -1;
        snprintf(base, sizeof(base), "model.layers.%d.mlp.experts.%d.%s", g->layer, ge, proj[k]);
        if (!rt_ds_ct_tensor(st, s, f, base, g->If, g->D, &ip, &is, errcode, errbuf, errsz)) return false;
        const RtStTensor *tp = &f->tensors[ip], *ts = &f->tensors[is];
        const RtStShard *shp = &f->shards[tp->shard], *shs = &f->shards[ts->shard];
        uint64_t es = rt_st_dtypes[ts->dtype].size;
        if (!rt_st_upload(st, s, shp, shp->data_off + tp->begin + (uint64_t)g->i0 * wrow, (uint64_t)g->I * wrow,
                          g->cbuf + (uint64_t)k * g->I * wrow, NULL, errcode, errbuf, errsz) ||
            !rt_st_upload(st, s, shs, shs->data_off + ts->begin + (uint64_t)g->i0 * srow_n * es,
                          (uint64_t)g->I * srow_n * es, g->raw, NULL, errcode, errbuf, errsz) ||
            !rt_ds_scales_f32(st, s, ts, g->raw, dsgu + (uint64_t)k * g->I * srow_n * 4u, (uint64_t)g->I * srow_n,
                              errcode, errbuf, errsz)) return false;
    }
    uint32_t n2 = 2u * g->I, k = g->D;
    CUdeviceptr cb = g->cbuf;
    void *pp[] = {&cb, &dpgu, &n2, &k, &k};
    return rt_st_launch(st, st->cu.fn_w4t_pack, rt_w4t_packed_words(n2, k), pp, errcode, errbuf, errsz) > 0;
}

static bool rt_ds_load_down(RtState *st, RtStState *s, const RtStFile *f, const RtDsMoeGeom *g, int ge,
                            CUdeviceptr dpdn, CUdeviceptr dsdn, char *errcode, char *errbuf, size_t errsz) {
    char base[160];
    int ip = -1, is = -1;
    snprintf(base, sizeof(base), "model.layers.%d.mlp.experts.%d.down_proj", g->layer, ge);
    if (!rt_ds_ct_tensor(st, s, f, base, g->D, g->If, &ip, &is, errcode, errbuf, errsz)) return false;
    const RtStTensor *tp = &f->tensors[ip], *ts = &f->tensors[is];
    const RtStShard *shp = &f->shards[tp->shard], *shs = &f->shards[ts->shard];
    uint64_t es = rt_st_dtypes[ts->dtype].size;
    uint64_t wrow = (uint64_t)g->If / 8u * 4u, wcol = (uint64_t)g->i0 / 8u * 4u, wlen = (uint64_t)g->I / 8u * 4u;
    uint64_t srow = (uint64_t)g->If / 128u * es, scol = (uint64_t)g->i0 / 128u * es, slen = (uint64_t)g->I / 128u * es;
    if (!rt_ds_upload_strided(st, s, shp, shp->data_off + tp->begin, g->D, wrow, wcol, wlen, g->cbuf, errcode, errbuf, errsz) ||
        !rt_ds_upload_strided(st, s, shs, shs->data_off + ts->begin, g->D, srow, scol, slen, g->raw, errcode, errbuf, errsz) ||
        !rt_ds_scales_f32(st, s, ts, g->raw, dsdn, (uint64_t)g->D * (g->I / 128u), errcode, errbuf, errsz)) return false;
    uint32_t n = g->D, k = g->I;
    CUdeviceptr cb = g->cbuf;
    void *pp[] = {&cb, &dpdn, &n, &k, &k};
    return rt_st_launch(st, st->cu.fn_w4t_pack, rt_w4t_packed_words(n, k), pp, errcode, errbuf, errsz) > 0;
}

static int rt_ds_load_moe_w4(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtStState *s = NULL;
    RtStFile *f = rt_ds_loader_file(st, a[0], "DS_LOAD_MOE_W4", &s, errcode, errbuf, errsz);
    if (!f) return -1;
    RtSlot *sl[4];
    W4cReq req = {.op = 9};
    W4cPlan pl;
    if (!rt_ds_parse_raw_ints(a + 1, 7, req.p) || !rt_ds_slots(st, a + 8, 4, sl, NULL)) {
        RT_DS_ERR("ERR_INVALID_ARG", "DS_LOAD_MOE_W4 expects fid layer E e0 I i0 I_full D gu_p gu_s dn_p dn_s");
        return -1;
    }
    if (rt_ds_plan(&req, sl, 4, -1, NULL, &pl, errcode, errbuf, errsz,
                   "DS_LOAD_MOE_W4: destination buffer shape / dim / aliasing mismatch") < 0) return -1;
    RtDsMoeGeom g = {(int)req.p[0], (uint32_t)req.p[3], (uint32_t)req.p[4], (uint32_t)req.p[5], (uint32_t)req.p[6], 0, 0};
    uint64_t E = (uint64_t)req.p[1], guw = pl.v[0], dnw = pl.v[1], gus = pl.v[2], dns = pl.v[3];
    size_t ca = 0, ra = 0;
    bool ok = rt_cuda_alloc_dev(st, (size_t)pl.gx, &g.cbuf, &ca) && rt_cuda_alloc_dev(st, (size_t)pl.gy, &g.raw, &ra);
    if (!ok) RT_DS_ERR("ERR_OOM", "DS_LOAD_MOE_W4: temporary device buffer allocation failed");
    for (uint64_t e = 0; ok && e < E; ++e) {
        int ge = (int)req.p[2] + (int)e;
        ok = rt_ds_load_gate_up(st, s, f, &g, ge, sl[0]->dev_ptr + e * guw * 4u, sl[1]->dev_ptr + e * gus * 4u,
                                errcode, errbuf, errsz) &&
             rt_ds_load_down(st, s, f, &g, ge, sl[2]->dev_ptr + e * dnw * 4u, sl[3]->dev_ptr + e * dns * 4u,
                             errcode, errbuf, errsz);
    }
    if (ok) {
        CUresult sr = rt_cuda_sync(st);
        if (sr != CUDA_SUCCESS) {
            st->poisoned = st->poisoned || sr != RT_CUDA_ERROR_DIST_TIMEOUT;
            RT_DS_ERR(rt_cuda_sync_errcode(st, sr), "DS_LOAD_MOE_W4: stream sync failed");
            ok = false;
        }
    } else if ((g.cbuf || g.raw) && !st->poisoned) (void)rt_cuda_sync(st);
    if (g.cbuf) rt_cuda_free_dev(st, g.cbuf, ca);
    if (g.raw) rt_cuda_free_dev(st, g.raw, ra);
    if (ok) s->tensors_loaded += E * 9u;
    return ok ? 1 : -1;
}

static int rt_cuda_deepseek_try_dispatch(RtState *st, const char *verb, char **toks, int ntoks, char *payload,
                                         size_t psz, char *errcode, char *errbuf, size_t errsz) {
    if (strncmp(verb, "DS_", 3) != 0) return 0;
    payload[0] = '\0';
    static const struct { const char *name; int nargs; } verbs[] = {
        {"DS_PREPARE", 0}, {"DS_YARN_TABLE", 12}, {"DS_MLA_PREP", 13}, {"DS_MLA_ATTN", 19}, {"DS_ROUTE", 11},
        {"DS_ARGMAX_PART", 6}, {"DS_ARGMAX_FINAL", 4}, {"DS_W4_UNPACK_F32", 5}, {"DS_LOAD_WINDOW", 4},
        {"DS_LOAD_MOE_W4", 12}, {"DS_ADD_RMSNORM", 8}, {"DS_MOE_GU_W4", 10},
    };
    int vi = -1;
    for (int i = 0; i < (int)(sizeof(verbs) / sizeof(verbs[0])); ++i)
        if (strcmp(verb, verbs[i].name) == 0) vi = i;
    if (vi < 0) { RT_DS_ERR("ERR_PARSE", "unknown DS verb"); return -1; }
    if (ntoks != 3 + verbs[vi].nargs) { RT_DS_ERR("ERR_PARSE", "%s expects %d arguments", verb, verbs[vi].nargs); return -1; }
    if (!rt_l3_supported(st)) { RT_DS_ERR("ERR_UNSUPPORTED", "DS verbs require an sm_80+ NVIDIA CUDA device"); return -1; }
    char **a = toks + 3;
    switch (vi) {
        case 0: return rt_ds_ensure_module(st, errcode, errbuf, errsz) ? 1 : -1;
        case 1: return rt_ds_yarn_table(st, a, payload, psz, errcode, errbuf, errsz);
        case 2: return rt_ds_mla_prep(st, a, errcode, errbuf, errsz);
        case 3: return rt_ds_mla_attn(st, a, errcode, errbuf, errsz);
        case 4: return rt_ds_route(st, a, errcode, errbuf, errsz);
        case 5: return rt_ds_argmax_part(st, a, errcode, errbuf, errsz);
        case 6: return rt_ds_argmax_final(st, a, errcode, errbuf, errsz);
        case 7: return rt_ds_w4_unpack(st, a, errcode, errbuf, errsz);
        case 8: return rt_ds_load_window(st, a, errcode, errbuf, errsz);
        case 9: return rt_ds_load_moe_w4(st, a, errcode, errbuf, errsz);
        case 10: return rt_ds_add_rmsnorm(st, a, errcode, errbuf, errsz);
        default: return rt_ds_moe_gu(st, a, errcode, errbuf, errsz);
    }
}

static void rt_ds_cleanup(RtState *st) {
    RtDsState *ds = st ? (RtDsState *)st->ds_state : NULL;
    if (!ds) return;
    if (ds->mod && st->cu.loaded && st->cu.cuModuleUnload && !st->poisoned &&
        !st->cu.is_capturing && !st->cu.capture_stuck) (void)st->cu.cuModuleUnload(ds->mod);
    else if (ds->mod && (st->cu.is_capturing || st->cu.capture_stuck)) (void)rt_cublas_defer_stuck_handle((void *)ds->mod);
    free(ds);
    st->ds_state = NULL;
}

#endif /* ALIEN_ML_RT_CUDA_DEEPSEEK_MLA_H */
