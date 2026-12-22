#ifndef ALIEN_ML_RT_CUDA_DEEPSEEK_MLA_H
#define ALIEN_ML_RT_CUDA_DEEPSEEK_MLA_H

/* -------------------------------------------------------------------------
 * DeepSeek-V3 / R1 serving kernels (Wave 6): Multi-head Latent Attention over a compressed latent KV cache, the
 * "noaux_tc" sigmoid-grouped MoE router, vocab-parallel greedy argmax and the GPU repack of compressed-tensors
 * pack-quantized W4A16 experts into the Q3 MoE W4T layout (lib/ml/deepseek_r1_tp8.aln drives them).
 *
 * MLA (kv_lora_rank 512, qk_rope_head_dim 64, qk_nope_head_dim 128, v_head_dim 128): the cache holds one 576-wide
 * bf16 row per token, [RMSNorm(c_kv) (512) | RoPE(k_pe) (64)], shared by every head (14x smaller than materialized
 * K / V of 128 heads x (192 + 128)). The engine absorbs W_UK into the query (q_lat = q_nope W_UK, a batched GEMM) and
 * W_UV into the output (o = o_lat W_UV^T), so attention runs directly on the latent rows:
 *   score(h, j) = (q_lat[h] . c_kv[j] + q_pe[h] . k_pe[j]) * softmax_scale,  o_lat[h] = sum_j p(h, j) c_kv[j].
 * RoPE is DeepSeek's interleaved form (pairs (2i, 2i + 1) rotated by YaRN frequency i); the cache and the query store
 * the rotated halves [even', odd'], which leaves every dot product unchanged.
 *
 * RPC verbs (rt_cuda_deepseek_try_dispatch). Launch verbs are stream-ordered and CUDA-Graph capturable once DS_PREPARE
 * has run; YARN_TABLE and the loaders are synchronous and rejected during capture. Every slot is bounds-, dtype- and
 * 16-byte-alignment-checked (products with overflow checks) and outputs may not alias inputs.
 *   DS_PREPARE
 *   DS_YARN_TABLE cos sin P half theta factor orig_max beta_fast beta_slow mscale mscale_all_dim qk_head_dim
 *       -> "softmax_scale" (f32 [P, half] tables; see rt_ds_yarn_table)
 *   DS_MLA_PREP qkva qnw kvnw cos sin pos slots qa_out cache T rq P eps
 *       per row: qa_out = RMSNorm(q_a); cache[slots[t]] = [RMSNorm(c_kv), RoPE(k_pe, pos[t])] (slot < 0: no write)
 *   DS_MLA_ATTN qlat q cos sin cache bt rowseq rowlen part_o|0 part_ml|0 out T H mbps nseq P chunk nsplit scale
 *       row t of sequence rowseq[t] attends to its first rowlen[t] positions through block table bt [nseq, mbps]
 *       (16-token blocks); q_lat / out are head-major bf16 [H, T, 512], q is the raw q projection [T, H * 192];
 *       nsplit > 1 splits the positions into chunk-sized pieces (f32 partials, then a combine)
 *   DS_ROUTE logits bias ids wts T E ngroup topk_group K norm rscale
 *   DS_ARGMAX_PART logits out B Vl W rank      DS_ARGMAX_FINAL cand tok B W
 *   DS_W4_UNPACK_F32 packed scales out N K     exact f32 dequantization of a W4T matrix (repack verification)
 *   DS_LOAD_WINDOW fid name[@r0:nr:c0:nc] dst elem_off
 *   DS_LOAD_MOE_W4 fid layer E e0 I i0 I_full D gu_p gu_s dn_p dn_s
 *   DS_ADD_RMSNORM x delta|0 w x_out|0 y M D eps   fused residual add + RMSNorm (1024 threads per row)
 *   DS_MOE_GU_W4 x packed_gu scales_gu ids inter T I D E K   split-K W4A16 expert gate / up + SiLU for few tokens
 *
 * Pure-Alien PTX overlay (rt_cuda_deepseek_mla_ptx.h) is emitted at build time by
 * ext/ml/kernels/emit_ml_ptx.aln from ext/ml/kernels/emit_deepseek_mla.aln
 * (PTX 7.0, sm_80+; 0 .local, 0 spills, 0 bytes stack frame on sm_80/sm_89/sm_90a/sm_100a/sm_103a).
 * ------------------------------------------------------------------------- */

#include "rt_common.h"

/* Pure-Alien PTX emitted into build-time overlay rt_cuda_deepseek_mla_ptx.h
 * by ext/ml/kernels/emit_ml_ptx.aln (source: ext/ml/kernels/emit_deepseek_mla.aln). */
#ifdef ALIEN_ML_HAVE_GENERATED_PTX
#include "rt_cuda_deepseek_mla_ptx.h"
#endif

enum {
    RT_DS_FN_PREP,
    RT_DS_FN_ATTN,
    RT_DS_FN_COMBINE,
    RT_DS_FN_ROUTE,
    RT_DS_FN_ARGMAX_PART,
    RT_DS_FN_ARGMAX_FINAL,
    RT_DS_FN_UNPACK,
    RT_DS_FN_ADD_RMSNORM,
    RT_DS_FN_MOE_GU,
    RT_DS_FN_COUNT
};

typedef struct {
    CUmodule mod;
    CUfunction fn[RT_DS_FN_COUNT];
} RtDsState;

#define RT_DS_ERR(code, ...) do { strcpy(errcode, code); snprintf(errbuf, errsz, __VA_ARGS__); } while (0)
#define RT_DS_LAT 576u
#define RT_DS_HALF 32u

/* Loads the module once per session (never during a capture). */
static bool rt_ds_ensure_module(RtState *st, char *errcode, char *errbuf, size_t errsz) {
    RtDsState *ds = (RtDsState *)st->ds_state;
    if (ds && ds->mod) return true;
    if (st->cu.is_capturing) {
        RT_DS_ERR("ERR_CAPTURE", "run DS_PREPARE before CUDA Graph capture");
        return false;
    }
#ifndef ALIEN_ML_HAVE_GENERATED_PTX
    RT_DS_ERR("ERR_NO_CUDA", "deepseek_mla built without generated PTX overlay");
    return false;
#else
    if (!ds) {
        ds = (RtDsState *)calloc(1, sizeof(*ds));
        if (!ds) {
            RT_DS_ERR("ERR_OOM", "DeepSeek MLA state allocation failed");
            return false;
        }
        st->ds_state = ds;
    }
    static const char *const names[RT_DS_FN_COUNT] = {
        "ds_mla_prep", "ds_mla_attn", "ds_mla_combine", "ds_route", "ds_argmax_part", "ds_argmax_final",
        "ds_w4_unpack_f32", "ds_add_rmsnorm", "ds_moe_gu_w4",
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
    if (r != CUDA_SUCCESS) {
        RT_DS_ERR("ERR_CUDA", "DeepSeek kernel %d launch failed: %d", fn, (int)r);
        return -1;
    }
    st->cuda_launches++;
    return 1;
}

/* a * b * c without u64 overflow. */
static bool rt_ds_mul3(uint64_t a, uint64_t b, uint64_t c, uint64_t *out) {
    uint64_t ab = 0;
    return !__builtin_mul_overflow(a, b, &ab) && !__builtin_mul_overflow(ab, c, out);
}

/* Slot of dtype dt holding at least n elements at a 16-byte aligned device address. */
static bool rt_ds_fits(const RtSlot *s, RtDtype dt, uint64_t n) {
    return rt_l3_fits(s, dt, n) && (s->dev_ptr & 15u) == 0;
}

/* Strict finite float token. */
static bool rt_ds_parse_f64(const char *tok, double *out) {
    char *end = NULL;
    double v = strtod(tok, &end);
    if (!end || end == tok || *end || !isfinite(v)) return false;
    *out = v;
    return true;
}

/* Parses n integer tokens into v, each in [lo[i], hi[i]]. */
static bool rt_ds_ints(char **a, int n, int *v, const int *lo, const int *hi) {
    for (int i = 0; i < n; ++i) {
        if (!rt_parse_int(a[i], &v[i]) || v[i] < lo[i] || v[i] > hi[i]) return false;
    }
    return true;
}

/* Parses n handle tokens (optional[i]: 0 allowed). */
static bool rt_ds_slots(RtState *st, char **a, int n, RtSlot **out, const bool *optional) {
    for (int i = 0; i < n; ++i) {
        if (!rt_l3_slot(st, a[i], optional ? optional[i] : false, &out[i])) return false;
    }
    return true;
}

/* Records the handles of a captured launch so CGRAPH_RUN rejects replays after any of them was freed. */
static bool rt_ds_capture(RtState *st, char **a, int n, char *errcode, char *errbuf, size_t errsz) {
    uint64_t h[RT_FLASH_NSLOTS];
    if (n > RT_FLASH_NSLOTS) n = RT_FLASH_NSLOTS;
    for (int i = 0; i < n; ++i) {
        if (!rt_parse_u64(a[i], &h[i])) h[i] = 0;
    }
    return rt_cuda_flash_capture_slots(st, h, n, errcode, errbuf, errsz);
}

/* DS_YARN_TABLE cos sin P half theta factor orig_max beta_fast beta_slow mscale mscale_all_dim qk_head_dim
 * -> "softmax_scale". DeepSeek YaRN: inv_freq blends the interpolated (theta^(-2j/d) / factor) and extrapolated
 * frequencies with a linear ramp over the correction range of (beta_fast, beta_slow) rotations; the angle p * inv_freq
 * is formed in f32 (as the reference implementations do) and cos / sin are taken in f64, scaled by
 * mscale(factor, mscale) / mscale(factor, mscale_all_dim) and rounded once to f32. softmax_scale =
 * qk_head_dim^-0.5 * mscale(factor, mscale_all_dim)^2. Synchronous; not capturable. */
static int rt_ds_yarn_table(RtState *st, char **a, char *payload, size_t psz, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *c = NULL, *s = NULL;
    int P = 0, half = 0, orig = 0, qkd = 0;
    double theta = 0, factor = 0, bf = 0, bs = 0, msc = 0, msa = 0;
    if (!rt_l3_slot(st, a[0], false, &c) || !rt_l3_slot(st, a[1], false, &s) || !rt_parse_int(a[2], &P) ||
        !rt_parse_int(a[3], &half) || !rt_ds_parse_f64(a[4], &theta) || !rt_ds_parse_f64(a[5], &factor) ||
        !rt_parse_int(a[6], &orig) || !rt_ds_parse_f64(a[7], &bf) || !rt_ds_parse_f64(a[8], &bs) ||
        !rt_ds_parse_f64(a[9], &msc) || !rt_ds_parse_f64(a[10], &msa) || !rt_parse_int(a[11], &qkd) || P < 1 ||
        P > (1 << 22) || half < 1 || half > 512 || !(theta > 1.0) || !(factor >= 1.0) || orig < 1 || !(bf > 0.0) ||
        !(bs > 0.0) || msc < 0.0 || msa < 0.0 || qkd < 1 || c == s || c->dtype != DT_F32 || s->dtype != DT_F32 ||
        (uint64_t)c->numel < (uint64_t)P * (uint64_t)half || (uint64_t)s->numel < (uint64_t)P * (uint64_t)half) {
        RT_DS_ERR("ERR_INVALID_ARG", "DS_YARN_TABLE expects cos sin f32[P*half] P half theta factor>=1 orig beta_fast "
                                     "beta_slow mscale mscale_all_dim qk_head_dim");
        return -1;
    }
    if (st->cu.is_capturing) {
        RT_DS_ERR("ERR_CAPTURE", "DS_YARN_TABLE uploads synchronously; build tables before capture");
        return -1;
    }
    const double two_pi = 6.283185307179586476925286766559005768, dim = 2.0 * half;
    double lo = floor(dim * log((double)orig / (bf * two_pi)) / (2.0 * log(theta)));
    double hi = ceil(dim * log((double)orig / (bs * two_pi)) / (2.0 * log(theta)));
    if (lo < 0.0) lo = 0.0;
    if (hi > dim - 1.0) hi = dim - 1.0;
    if (hi == lo) hi += 0.001;
    double ms_num = factor <= 1.0 ? 1.0 : 0.1 * msc * log(factor) + 1.0;
    double ms_den = factor <= 1.0 ? 1.0 : 0.1 * msa * log(factor) + 1.0;
    double cs_scale = ms_num / ms_den;
    size_t n = (size_t)P * (size_t)half;
    float *hc = (float *)malloc(n * sizeof(float)), *hs = (float *)malloc(n * sizeof(float));
    float *inv = (float *)malloc((size_t)half * sizeof(float));
    if (!hc || !hs || !inv) {
        free(hc); free(hs); free(inv);
        RT_DS_ERR("ERR_OOM", "DS_YARN_TABLE host buffers");
        return -1;
    }
    for (int j = 0; j < half; ++j) {
        double extra = pow(theta, -(double)(2 * j) / dim), inter = extra / factor;
        double ramp = ((double)j - lo) / (hi - lo);
        ramp = ramp < 0.0 ? 0.0 : ramp > 1.0 ? 1.0 : ramp;
        inv[j] = (float)(inter * ramp + extra * (1.0 - ramp));
    }
    for (int p = 0; p < P; ++p) {
        for (int j = 0; j < half; ++j) {
            volatile float ang = (float)p * inv[j];
            hc[(size_t)p * half + j] = (float)(cos((double)ang) * cs_scale);
            hs[(size_t)p * half + j] = (float)(sin((double)ang) * cs_scale);
        }
    }
    bool cp1 = st->cu.cuMemcpyHtoDAsync_v2 &&
               st->cu.cuMemcpyHtoDAsync_v2(c->dev_ptr, hc, n * 4u, st->cu.stream) == CUDA_SUCCESS;
    bool cp2 = cp1 &&
               st->cu.cuMemcpyHtoDAsync_v2(s->dev_ptr, hs, n * 4u, st->cu.stream) == CUDA_SUCCESS;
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

/* DS_MLA_PREP qkva qnw kvnw cos sin pos slots qa_out cache T rq P eps
 * qkva bf16 [T, rq + 576] = [q_a | c_kv | k_pe] rows; cos / sin f32 [P, 32]; pos / slots i32 [T]; qa_out bf16 [T, rq];
 * cache bf16 [nslots, 576] (nslots = its element count / 576). */
static int rt_ds_mla_prep(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *s[9];
    int v[3];
    static const int lo[3] = {1, 16, 1}, hi[3] = {1 << 20, 16384, 1 << 22};
    double eps = 0;
    if (!rt_ds_slots(st, a, 9, s, NULL) || !rt_ds_ints(a + 9, 3, v, lo, hi) || !rt_ds_parse_f64(a[12], &eps) ||
        !(eps > 0.0) || !(eps < 1.0)) {
        RT_DS_ERR("ERR_INVALID_ARG", "DS_MLA_PREP expects qkva qnw kvnw cos sin pos slots qa_out cache T rq P eps");
        return -1;
    }
    uint64_t T = (uint64_t)v[0], rq = (uint64_t)v[1], P = (uint64_t)v[2], nrow = 0, nqa = 0;
    uint64_t nslots = s[8]->numel / RT_DS_LAT;
    if (!rt_ds_mul3(T, rq + RT_DS_LAT, 1, &nrow) || !rt_ds_mul3(T, rq, 1, &nqa) || nslots < 1 ||
        nslots > 0x7fffffffu || !rt_ds_fits(s[0], DT_BF16, nrow) || !rt_ds_fits(s[1], DT_BF16, rq) ||
        !rt_ds_fits(s[2], DT_BF16, 512) || !rt_ds_fits(s[3], DT_F32, P * RT_DS_HALF) ||
        !rt_ds_fits(s[4], DT_F32, P * RT_DS_HALF) || !rt_ds_fits(s[5], DT_I32, T) || !rt_ds_fits(s[6], DT_I32, T) ||
        !rt_ds_fits(s[7], DT_BF16, nqa) || !rt_ds_fits(s[8], DT_BF16, RT_DS_LAT)) {
        RT_DS_ERR("ERR_INVALID_ARG", "DS_MLA_PREP: slot dtype / size / 16-byte alignment mismatch");
        return -1;
    }
    for (int i = 0; i < 7; ++i) {
        if (rt_l3_overlap(s[7], s[i]) || rt_l3_overlap(s[8], s[i])) {
            RT_DS_ERR("ERR_INVALID_ARG", "DS_MLA_PREP: outputs qa_out / cache must not alias an input");
            return -1;
        }
    }
    if (rt_l3_overlap(s[7], s[8])) {
        RT_DS_ERR("ERR_INVALID_ARG", "DS_MLA_PREP: qa_out and cache must be distinct");
        return -1;
    }
    if (!rt_ds_ensure_module(st, errcode, errbuf, errsz) || !rt_ds_capture(st, a, 9, errcode, errbuf, errsz)) return -1;
    CUdeviceptr p[9];
    for (int i = 0; i < 9; ++i) p[i] = s[i]->dev_ptr;
    uint32_t urq = (uint32_t)rq, up = (uint32_t)P, uns = (uint32_t)nslots;
    float feps = (float)eps;
    void *params[] = {&p[0], &p[1], &p[2], &p[3], &p[4], &p[5], &p[6], &p[7], &p[8], &urq, &up, &uns, &feps};
    return rt_ds_launch(st, RT_DS_FN_PREP, (unsigned)T, 1u, 1u, 256u, params, errcode, errbuf, errsz);
}

/* Validates DS_MLA_ATTN's slots against its dimensions; dims = {T, H, mbps, nseq, P, chunk, nsplit}. */
static bool rt_ds_attn_check(RtSlot **s, const int *d, char *errcode, char *errbuf, size_t errsz) {
    uint64_t T = (uint64_t)d[0], H = (uint64_t)d[1], mbps = (uint64_t)d[2], nseq = (uint64_t)d[3];
    uint64_t P = (uint64_t)d[4], chunk = (uint64_t)d[5], nsplit = (uint64_t)d[6];
    uint64_t nlat = 0, nq = 0, nbt = 0, npo = 0, npm = 0, cover = 0;
    bool split = nsplit > 1;
    if (!rt_ds_mul3(T, H, 512, &nlat) || !rt_ds_mul3(T, H, 192, &nq) || !rt_ds_mul3(nseq, mbps, 1, &nbt) ||
        !rt_ds_mul3(T * nsplit, H, 512, &npo) || !rt_ds_mul3(T * nsplit, H, 2, &npm) ||
        !rt_ds_mul3(chunk, nsplit, 1, &cover) || cover < mbps * 16u) {
        RT_DS_ERR("ERR_INVALID_ARG", "DS_MLA_ATTN: dimension overflow or chunk * nsplit < mbps * 16");
        return false;
    }
    uint64_t nslots = s[4]->numel / RT_DS_LAT;
    if (!rt_ds_fits(s[0], DT_BF16, nlat) || !rt_ds_fits(s[1], DT_BF16, nq) || !rt_ds_fits(s[2], DT_F32, P * 32u) ||
        !rt_ds_fits(s[3], DT_F32, P * 32u) || nslots < 1 || nslots > 0x7fffffffu || !rt_ds_fits(s[4], DT_BF16, 576) ||
        !rt_ds_fits(s[5], DT_I32, nbt) || !rt_ds_fits(s[6], DT_I32, T) || !rt_ds_fits(s[7], DT_I32, T) ||
        (split && (!rt_ds_fits(s[8], DT_F32, npo) || !rt_ds_fits(s[9], DT_F32, npm))) ||
        !rt_ds_fits(s[10], DT_BF16, nlat)) {
        RT_DS_ERR("ERR_INVALID_ARG", "DS_MLA_ATTN: slot dtype / size / 16-byte alignment mismatch");
        return false;
    }
    for (int i = 0; i < 8; ++i) {
        if (rt_l3_overlap(s[10], s[i]) || (split && (rt_l3_overlap(s[8], s[i]) || rt_l3_overlap(s[9], s[i])))) {
            RT_DS_ERR("ERR_INVALID_ARG", "DS_MLA_ATTN: outputs must not alias an input");
            return false;
        }
    }
    if (split && (rt_l3_overlap(s[8], s[9]) || rt_l3_overlap(s[8], s[10]) || rt_l3_overlap(s[9], s[10]))) {
        RT_DS_ERR("ERR_INVALID_ARG", "DS_MLA_ATTN: part_o, part_ml and out must be distinct");
        return false;
    }
    return true;
}

/* DS_MLA_ATTN qlat q cos sin cache bt rowseq rowlen part_o|0 part_ml|0 out T H mbps nseq P chunk nsplit scale */
static int rt_ds_mla_attn(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *s[11];
    int d[7];
    static const bool opt[11] = {false, false, false, false, false, false, false, false, true, true, false};
    static const int lo[7] = {1, 1, 1, 1, 1, 1, 1}, hi[7] = {65535, 128, 1 << 20, 65535, 1 << 22, 1 << 24, 4096};
    double scale = 0;
    if (!rt_ds_slots(st, a, 11, s, opt) || !rt_ds_ints(a + 11, 7, d, lo, hi) || !rt_ds_parse_f64(a[18], &scale) ||
        !(scale > 0.0) || (d[6] > 1 && (!s[8] || !s[9]))) {
        RT_DS_ERR("ERR_INVALID_ARG", "DS_MLA_ATTN expects qlat q cos sin cache bt rowseq rowlen part_o|0 part_ml|0 out "
                                     "T H mbps nseq P chunk nsplit scale (partials required when nsplit > 1)");
        return -1;
    }
    if (!rt_ds_attn_check(s, d, errcode, errbuf, errsz)) return -1;
    if (!rt_ds_ensure_module(st, errcode, errbuf, errsz) || !rt_ds_capture(st, a, 11, errcode, errbuf, errsz)) return -1;
    CUdeviceptr p[11];
    for (int i = 0; i < 11; ++i) p[i] = s[i] ? s[i]->dev_ptr : 0;
    uint32_t uH = (uint32_t)d[1], umb = (uint32_t)d[2], uns = (uint32_t)d[3];
    uint32_t nslots = (uint32_t)(s[4]->numel / RT_DS_LAT), uP = (uint32_t)d[4], uch = (uint32_t)d[5];
    float sl2 = (float)(scale * 1.4426950408889634);
    void *params[] = {&p[0], &p[1], &p[2], &p[3], &p[4], &p[5], &p[6], &p[7], &p[8], &p[9], &p[10],
                      &uH, &umb, &uns, &nslots, &uP, &uch, &sl2};
    unsigned gz = (unsigned)((d[1] + 15) / 16);
    if (rt_ds_launch(st, RT_DS_FN_ATTN, (unsigned)d[6], (unsigned)d[0], gz, 256u, params, errcode, errbuf, errsz) < 0)
        return -1;
    if (d[6] == 1) return 1;
    uint32_t usp = (uint32_t)d[6];
    void *cparams[] = {&p[8], &p[9], &p[10], &uH, &usp};
    return rt_ds_launch(st, RT_DS_FN_COMBINE, (unsigned)d[0], uH, 1u, 128u, cparams, errcode, errbuf, errsz);
}

/* DS_ROUTE logits bias ids wts T E ngroup topk_group K norm rscale */
static int rt_ds_route(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *s[4];
    int d[6];
    static const int lo[6] = {1, 2, 1, 1, 1, 0}, hi[6] = {1 << 24, 256, 64, 64, 16, 1};
    double rs = 0;
    if (!rt_ds_slots(st, a, 4, s, NULL) || !rt_ds_ints(a + 4, 6, d, lo, hi) || !rt_ds_parse_f64(a[10], &rs) ||
        !(rs > 0.0) || d[1] % d[2] != 0 || d[1] / d[2] < 2 || d[3] > d[2] || d[4] > d[3] * (d[1] / d[2])) {
        RT_DS_ERR("ERR_INVALID_ARG", "DS_ROUTE expects logits bias ids wts T E(<=256) ngroup(|E, E/ngroup>=2) "
                                     "topk_group(<=ngroup) K(<=16, <=topk_group*E/ngroup) norm(0|1) rscale>0");
        return -1;
    }
    uint64_t T = (uint64_t)d[0], E = (uint64_t)d[1], K = (uint64_t)d[4];
    if (!rt_ds_fits(s[0], DT_F32, T * E) || !rt_ds_fits(s[1], DT_F32, E) || !rt_ds_fits(s[2], DT_I32, T * K) ||
        !rt_ds_fits(s[3], DT_F32, T * K) || rt_l3_overlap(s[2], s[3]) || rt_l3_overlap(s[2], s[0]) ||
        rt_l3_overlap(s[2], s[1]) || rt_l3_overlap(s[3], s[0]) || rt_l3_overlap(s[3], s[1])) {
        RT_DS_ERR("ERR_INVALID_ARG", "DS_ROUTE: f32 logits[T*E] bias[E], i32 ids / f32 wts [T*K] (distinct) required");
        return -1;
    }
    if (!rt_ds_ensure_module(st, errcode, errbuf, errsz) || !rt_ds_capture(st, a, 4, errcode, errbuf, errsz)) return -1;
    CUdeviceptr p0 = s[0]->dev_ptr, p1 = s[1]->dev_ptr, p2 = s[2]->dev_ptr, p3 = s[3]->dev_ptr;
    uint32_t uE = (uint32_t)E, ug = (uint32_t)d[2], utg = (uint32_t)d[3], uK = (uint32_t)K, un = (uint32_t)d[5];
    float frs = (float)rs;
    void *params[] = {&p0, &p1, &p2, &p3, &uE, &ug, &utg, &uK, &un, &frs};
    return rt_ds_launch(st, RT_DS_FN_ROUTE, (unsigned)T, 1u, 1u, 256u, params, errcode, errbuf, errsz);
}

/* DS_ARGMAX_PART logits out B Vl W rank */
static int rt_ds_argmax_part(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *s[2];
    int d[4];
    static const int lo[4] = {1, 1, 1, 0}, hi[4] = {65535, 1 << 24, 256, 255};
    if (!rt_ds_slots(st, a, 2, s, NULL) || !rt_ds_ints(a + 2, 4, d, lo, hi) || d[3] >= d[2] ||
        (uint64_t)d[1] * (uint64_t)d[2] > (1u << 24)) {
        RT_DS_ERR("ERR_INVALID_ARG", "DS_ARGMAX_PART expects logits out B Vl W(<=256) rank(<W), W*Vl <= 2^24");
        return -1;
    }
    uint64_t B = (uint64_t)d[0], Vl = (uint64_t)d[1], W = (uint64_t)d[2];
    if (!rt_ds_fits(s[0], DT_F32, B * Vl) || !rt_ds_fits(s[1], DT_F32, B * W * 2u) || rt_l3_overlap(s[0], s[1])) {
        RT_DS_ERR("ERR_INVALID_ARG", "DS_ARGMAX_PART: f32 logits[B*Vl], distinct f32 out[B*W*2] required");
        return -1;
    }
    if (!rt_ds_ensure_module(st, errcode, errbuf, errsz) || !rt_ds_capture(st, a, 2, errcode, errbuf, errsz)) return -1;
    CUdeviceptr p0 = s[0]->dev_ptr, p1 = s[1]->dev_ptr;
    uint32_t uv = (uint32_t)Vl, uw = (uint32_t)W, ur = (uint32_t)d[3];
    void *params[] = {&p0, &p1, &uv, &uw, &ur};
    return rt_ds_launch(st, RT_DS_FN_ARGMAX_PART, (unsigned)B, 1u, 1u, 256u, params, errcode, errbuf, errsz);
}

/* DS_ARGMAX_FINAL cand tok B W */
static int rt_ds_argmax_final(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *s[2];
    int d[2];
    static const int lo[2] = {1, 1}, hi[2] = {64, 256};
    if (!rt_ds_slots(st, a, 2, s, NULL) || !rt_ds_ints(a + 2, 2, d, lo, hi)) {
        RT_DS_ERR("ERR_INVALID_ARG", "DS_ARGMAX_FINAL expects cand tok B(<=64) W(<=256)");
        return -1;
    }
    uint64_t B = (uint64_t)d[0], W = (uint64_t)d[1];
    if (!rt_ds_fits(s[0], DT_F32, B * W * 2u) || !rt_ds_fits(s[1], DT_I32, B) || rt_l3_overlap(s[0], s[1])) {
        RT_DS_ERR("ERR_INVALID_ARG", "DS_ARGMAX_FINAL: f32 cand[B*W*2], distinct i32 tok[B] required");
        return -1;
    }
    if (!rt_ds_ensure_module(st, errcode, errbuf, errsz) || !rt_ds_capture(st, a, 2, errcode, errbuf, errsz)) return -1;
    CUdeviceptr p0 = s[0]->dev_ptr, p1 = s[1]->dev_ptr;
    uint32_t ub = (uint32_t)B, uw = (uint32_t)W;
    void *params[] = {&p0, &p1, &ub, &uw};
    return rt_ds_launch(st, RT_DS_FN_ARGMAX_FINAL, 1u, 1u, 1u, 64u, params, errcode, errbuf, errsz);
}

/* DS_W4_UNPACK_F32 packed scales out N K: exact f32 dequantization of a W4T (L3 layout) matrix. */
static int rt_ds_w4_unpack(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *s[3];
    int d[2];
    static const int lo[2] = {16, 128}, hi[2] = {1 << 20, 1 << 20};
    if (!rt_ds_slots(st, a, 3, s, NULL) || !rt_ds_ints(a + 3, 2, d, lo, hi) || (d[0] & 15) || (d[1] & 127)) {
        RT_DS_ERR("ERR_INVALID_ARG", "DS_W4_UNPACK_F32 expects packed scales out N(%%16) K(%%128)");
        return -1;
    }
    uint64_t N = (uint64_t)d[0], K = (uint64_t)d[1];
    if (!rt_ds_fits(s[0], DT_U32, rt_w4t_packed_words((uint32_t)N, (uint32_t)K)) ||
        !rt_ds_fits(s[1], DT_F32, N * (K / 128u)) || !rt_ds_fits(s[2], DT_F32, N * K) || rt_l3_overlap(s[2], s[0]) ||
        rt_l3_overlap(s[2], s[1])) {
        RT_DS_ERR("ERR_INVALID_ARG", "DS_W4_UNPACK_F32: u32 packed, f32 scales[N*K/128], distinct f32 out[N*K]");
        return -1;
    }
    if (!rt_ds_ensure_module(st, errcode, errbuf, errsz) || !rt_ds_capture(st, a, 3, errcode, errbuf, errsz)) return -1;
    CUdeviceptr p0 = s[0]->dev_ptr, p1 = s[1]->dev_ptr, p2 = s[2]->dev_ptr;
    uint32_t un = (uint32_t)N, uk = (uint32_t)K;
    uint64_t blocks = (N * K + 255u) / 256u;
    void *params[] = {&p0, &p1, &p2, &un, &uk};
    return rt_ds_launch(st, RT_DS_FN_UNPACK, (unsigned)(blocks < 65535u ? blocks : 65535u), 1u, 1u, 256u, params,
                        errcode, errbuf, errsz);
}

/* DS_ADD_RMSNORM x delta|0 w x_out|0 y M D eps: per row x_out = bf16(x + delta), y = RMSNorm(x_out) * w (bf16). x_out
 * may be x itself (in place); y must not overlap any other operand. One 1024-thread block per row. */
static int rt_ds_add_rmsnorm(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *s[5];
    int d[2];
    static const bool opt[5] = {false, true, false, true, false};
    static const int lo[2] = {1, 8}, hi[2] = {1 << 24, 16384};
    double eps = 0;
    if (!rt_ds_slots(st, a, 5, s, opt) || !rt_ds_ints(a + 5, 2, d, lo, hi) || (d[1] & 7) ||
        !rt_ds_parse_f64(a[7], &eps) || !(eps >= 0.0) || !(eps < 1.0)) {
        RT_DS_ERR("ERR_INVALID_ARG", "DS_ADD_RMSNORM expects x delta|0 w x_out|0 y M D(%%8, <=16384) eps");
        return -1;
    }
    uint64_t n = (uint64_t)d[0] * (uint64_t)d[1];
    if (!rt_ds_fits(s[0], DT_BF16, n) || (s[1] && !rt_ds_fits(s[1], DT_BF16, n)) ||
        !rt_ds_fits(s[2], DT_BF16, (uint64_t)d[1]) || (s[3] && !rt_ds_fits(s[3], DT_BF16, n)) ||
        !rt_ds_fits(s[4], DT_BF16, n)) {
        RT_DS_ERR("ERR_INVALID_ARG", "DS_ADD_RMSNORM: bf16 slot size / 16-byte alignment mismatch");
        return -1;
    }
    for (int i = 0; i < 4; ++i) {
        if (rt_l3_overlap(s[4], s[i]) || (s[3] && i != 0 && i != 3 && rt_l3_overlap(s[3], s[i])) ||
            (s[3] && s[3] != s[0] && rt_l3_overlap(s[3], s[0]))) {
            RT_DS_ERR("ERR_INVALID_ARG", "DS_ADD_RMSNORM: y must be distinct; x_out may only alias x exactly");
            return -1;
        }
    }
    if (!rt_ds_ensure_module(st, errcode, errbuf, errsz) || !rt_ds_capture(st, a, 5, errcode, errbuf, errsz)) return -1;
    CUdeviceptr p[5];
    for (int i = 0; i < 5; ++i) p[i] = s[i] ? s[i]->dev_ptr : 0;
    uint32_t ud = (uint32_t)d[1];
    float fe = (float)eps;
    void *params[] = {&p[0], &p[1], &p[2], &p[3], &p[4], &ud, &fe};
    return rt_ds_launch(st, RT_DS_FN_ADD_RMSNORM, (unsigned)d[0], 1u, 1u, 1024u, params, errcode, errbuf, errsz);
}

/* DS_MOE_GU_W4 x packed_gu scales_gu ids inter T I D E K: Q3_MOE_W4_GATE_UP_SILU's direct-path contract (same W4T
 * expert layout, ids outside [0, E) skipped as zeros) with a split-K launch for DeepSeek's narrow expert slices. */
static int rt_ds_moe_gu(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *s[5];
    int d[5];
    static const int lo[5] = {1, 8, 128, 1, 1}, hi[5] = {65535, 65536, 16384, 256, 16};
    if (!rt_ds_slots(st, a, 5, s, NULL) || !rt_ds_ints(a + 5, 5, d, lo, hi) || (d[1] & 7) || (d[2] & 127) ||
        (uint64_t)d[0] * (uint64_t)d[4] > 65535u) {
        RT_DS_ERR("ERR_INVALID_ARG", "DS_MOE_GU_W4 expects x packed scales ids inter T I(%%8) D(%%128, <=16384) E K, "
                                     "T*K <= 65535");
        return -1;
    }
    uint64_t T = (uint64_t)d[0], I = (uint64_t)d[1], D = (uint64_t)d[2], E = (uint64_t)d[3], K = (uint64_t)d[4];
    uint64_t words = E * rt_w4t_packed_words((uint32_t)(2u * I), (uint32_t)D), sc = E * 2u * I * (D / 128u);
    if (!rt_ds_fits(s[0], DT_BF16, T * D) || !rt_ds_fits(s[1], DT_U32, words) || !rt_ds_fits(s[2], DT_F32, sc) ||
        !rt_ds_fits(s[3], DT_I32, T * K) || !rt_ds_fits(s[4], DT_BF16, T * K * I)) {
        RT_DS_ERR("ERR_INVALID_ARG", "DS_MOE_GU_W4: slot dtype / size / 16-byte alignment mismatch");
        return -1;
    }
    for (int i = 0; i < 4; ++i) {
        if (rt_l3_overlap(s[4], s[i])) {
            RT_DS_ERR("ERR_INVALID_ARG", "DS_MOE_GU_W4: inter must not alias an input");
            return -1;
        }
    }
    if (!rt_ds_ensure_module(st, errcode, errbuf, errsz) || !rt_ds_capture(st, a, 5, errcode, errbuf, errsz)) return -1;
    CUdeviceptr p[5];
    for (int i = 0; i < 5; ++i) p[i] = s[i]->dev_ptr;
    uint32_t ui = (uint32_t)I, ud = (uint32_t)D, ue = (uint32_t)E, uk = (uint32_t)K;
    void *params[] = {&p[0], &p[1], &p[2], &p[3], &p[4], &ui, &ud, &ue, &uk};
    return rt_ds_launch(st, RT_DS_FN_MOE_GU, (unsigned)(I / 8u), (unsigned)(T * K), 1u, 128u, params, errcode, errbuf,
                        errsz);
}

/* Common prologue of the loader verbs: no capture, a real sm_80+ device, the open file and both modules. */
static RtStFile *rt_ds_loader_file(RtState *st, const char *fid, const char *verb, RtStState **out_s, char *errcode,
                                   char *errbuf, size_t errsz) {
    if (st->cu.is_capturing) {
        RT_DS_ERR("ERR_CAPTURE", "%s is not allowed during CUDA Graph capture", verb);
        return NULL;
    }
    if (!rt_st_cuda_ok(st) || !rt_w4t_supported(st)) {
        RT_DS_ERR("ERR_UNSUPPORTED", "%s requires an sm_80+ CUDA device", verb);
        return NULL;
    }
    RtStState *s = rt_st_state(st);
    RtStFile *f = s ? rt_st_file(s, fid) : NULL;
    if (!f) {
        RT_DS_ERR("ERR_STALE_HANDLE", "%s: invalid safetensors handle", verb);
        return NULL;
    }
    if (!rt_st_ensure_module(st, s, errcode, errbuf, errsz) || !rt_w4t_ensure_module(st, errcode, errbuf, errsz))
        return NULL;
    *out_s = s;
    return f;
}

/* DS_LOAD_WINDOW fid name[@r0:nr:c0:nc] dst elem_off: rows [r0, r0 + nr) x columns [c0, c0 + nc) of a 2-D tensor
 * into dst at an element offset as dense [nr, nc] rows (same dtype, or f32/bf16/f16 converted on the GPU). */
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
    size_t es = rt_dtype_size(dst->dtype);
    CUdeviceptr d = dst->dev_ptr + (CUdeviceptr)(off * es);
    if ((RtDtype)trt == dst->dtype) return rt_st_quant_upload(st, s, f, &q, d, errcode, errbuf, errsz) ? 1 : -1;
    CUdeviceptr tmp = 0;
    size_t talloc = 0;
    uint64_t tbytes = n * (uint64_t)rt_st_dtypes[t->dtype].size;
    if (!rt_cuda_alloc_dev(st, (size_t)tbytes, &tmp, &talloc)) {
        RT_DS_ERR("ERR_OOM", "DS_LOAD_WINDOW: temporary device buffer allocation failed");
        return -1;
    }
    bool ok = rt_st_quant_upload(st, s, f, &q, tmp, errcode, errbuf, errsz);
    if (ok) {
        void *params[] = {&tmp, &d, &n, &sc, &dc};
        ok = rt_st_launch(st, s->fn_convert, n < ((uint64_t)1 << 26) ? n : ((uint64_t)1 << 26), params, errcode, errbuf,
                          errsz) > 0;
    }
    if (!st->poisoned) (void)rt_cuda_sync(st);
    rt_cuda_free_dev(st, tmp, talloc);
    return ok ? 1 : -1;
}

/* One compressed-tensors pack-quantized projection of an expert: index of NAME.weight_packed / .weight_scale after
 * checking dtypes (I32|U32 codes, float scales), shapes [rows, cols / 8] / [rows, cols / 128] and that the I64
 * NAME.weight_shape holds [rows, cols]. */
static bool rt_ds_ct_tensor(RtState *st, RtStState *s, const RtStFile *f, const char *base, uint64_t rows,
                            uint64_t cols, int *ip, int *is, char *errcode, char *errbuf, size_t errsz) {
    char np[192], ns[192], nshape[192];
    snprintf(np, sizeof(np), "%s.weight_packed", base);
    snprintf(ns, sizeof(ns), "%s.weight_scale", base);
    snprintf(nshape, sizeof(nshape), "%s.weight_shape", base);
    int a = rt_st_lookup(f, np), b = rt_st_lookup(f, ns), c = rt_st_lookup(f, nshape);
    if (a < 0 || b < 0 || c < 0) {
        RT_DS_ERR("ERR_NOT_FOUND", "compressed-tensors weight %.150s not found", base);
        return false;
    }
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
    *ip = a;
    *is = b;
    return true;
}

/* Copies `rows` rows of len bytes (source pitch src_pitch) out of a mapping into dense rows under ONE SIGBUS guard.
 * rt_st_upload_strided_rows guards every row (two sigaction calls and a mask-saving sigsetjmp each), which made the
 * 7168-row down-projection slices of a 671B checkpoint cost ~3 syscalls per row and dominated the load. */
static bool rt_ds_guarded_rows(uint8_t *dst, const uint8_t *src, uint64_t rows, uint64_t src_pitch, uint64_t len) {
    if (len > (uint64_t)SIZE_MAX || src_pitch > (uint64_t)SIZE_MAX) return false;
    return rt_st_guarded_copy_rows(dst, (size_t)len, src, (size_t)src_pitch, (size_t)len, rows);
}

/* Streams rows [0, rows) x bytes [col_off, col_off + len) of a pitched shard slice at off into dense device rows at
 * dst through the two pinned staging buffers (one guarded copy per 32 MiB chunk). Same bounds checks as
 * rt_st_upload_strided_rows, whose per-row path remains the fallback without pinned staging. */
static bool rt_ds_upload_strided(RtState *st, RtStState *s, const RtStShard *sh, uint64_t off, uint64_t rows,
                                 uint64_t src_pitch, uint64_t col_off, uint64_t len, CUdeviceptr dst, char *errcode,
                                 char *errbuf, size_t errsz) {
    if (!rt_st_check_size(sh, errcode, errbuf, errsz)) return false;
    if (rows == 0) return true;
    uint64_t span = 0;
    if (len == 0 || col_off > src_pitch || len > src_pitch - col_off ||
        __builtin_mul_overflow(rows - 1u, src_pitch, &span) || __builtin_add_overflow(span, col_off + len, &span) ||
        off > sh->map_len || span > sh->map_len - off) {
        RT_DS_ERR("ERR_INVALID_ARG", "strided tensor slice outside the mapping");
        return false;
    }
    rt_st_pinned_init(st, s);
    uint64_t max_rows = RT_ST_CHUNK / len;
    if (!s->pinned[0] || max_rows == 0)
        return rt_st_upload_strided_rows(st, s, sh, off, rows, src_pitch, col_off, len, len, dst, errcode, errbuf, errsz);
    const uint8_t *src = sh->map + off + col_off;
    double t0 = rt_st_now();
    int b = 0;
    for (uint64_t r = 0; r < rows;) {
        uint64_t take = rows - r < max_rows ? rows - r : max_rows;
        if (!rt_st_wait_buf(st, s, b)) {
            RT_DS_ERR("ERR_SESSION_POISONED", "staging event sync failed");
            return false;
        }
        if (!rt_ds_guarded_rows(s->pinned[b], src + r * src_pitch, take, src_pitch, len)) {
            RT_DS_ERR("ERR_IO", "safetensors file pages vanished during load (truncated?)");
            return false;
        }
        CUresult cr = st->cu.cuMemcpyHtoDAsync_v2(dst + (CUdeviceptr)(r * len), s->pinned[b], (size_t)(take * len),
                                                  st->cu.stream);
        if (cr == CUDA_SUCCESS) cr = st->cu.cuEventRecord(s->ev[b], st->cu.stream);
        if (cr != CUDA_SUCCESS) {
            st->poisoned = true;
            RT_DS_ERR("ERR_CUDA", "staged strided upload failed: %d", (int)cr);
            return false;
        }
        s->ev_pending[b] = true;
        b ^= 1;
        r += take;
    }
    s->bytes_loaded += rows * len;
    s->load_seconds += rt_st_now() - t0;
    return true;
}

/* Converts n scales (any float dtype, staged in raw) into f32 at dst. */
static bool rt_ds_scales_f32(RtState *st, RtStState *s, const RtStTensor *t, CUdeviceptr raw, CUdeviceptr dst,
                             uint64_t n, char *errcode, char *errbuf, size_t errsz) {
    int sc = rt_st_float_code((RtDtype)rt_st_dtypes[t->dtype].rt), dc = 0;
    void *params[] = {&raw, &dst, &n, &sc, &dc};
    return rt_st_launch(st, s->fn_convert, n, params, errcode, errbuf, errsz) > 0;
}

/* Geometry of one DS_LOAD_MOE_W4 call: local slice [i0, i0 + I) of experts with intermediate size If, hidden D. */
typedef struct {
    int layer;
    uint32_t I, i0, If, D;
    CUdeviceptr cbuf, raw;
} RtDsMoeGeom;

/* Gate and up rows [i0, i0 + I) of expert ge: raw int32 codes straight into cbuf (gate rows, then up rows), W4T pack
 * into dpgu; scales to f32 in dsgu (same row order). No dequantization: the compressed-tensors nibbles (q + 8, column
 * 8 w + j in nibble j of word w) are exactly the W4T_PACK input codes. */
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
                              errcode, errbuf, errsz))
            return false;
    }
    uint32_t n2 = 2u * g->I, k = g->D;
    CUdeviceptr cb = g->cbuf;
    void *pp[] = {&cb, &dpgu, &n2, &k, &k};
    return rt_st_launch(st, st->cu.fn_w4t_pack, rt_w4t_packed_words(n2, k), pp, errcode, errbuf, errsz) > 0;
}

/* Down columns [i0, i0 + I) of expert ge (strided code words and scale groups of every row) into dpdn / dsdn. */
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
    if (!rt_ds_upload_strided(st, s, shp, shp->data_off + tp->begin, g->D, wrow, wcol, wlen, g->cbuf, errcode, errbuf,
                              errsz) ||
        !rt_ds_upload_strided(st, s, shs, shs->data_off + ts->begin, g->D, srow, scol, slen, g->raw, errcode, errbuf,
                              errsz) ||
        !rt_ds_scales_f32(st, s, ts, g->raw, dsdn, (uint64_t)g->D * (g->I / 128u), errcode, errbuf, errsz))
        return false;
    uint32_t n = g->D, k = g->I;
    CUdeviceptr cb = g->cbuf;
    void *pp[] = {&cb, &dpdn, &n, &k, &k};
    return rt_st_launch(st, st->cu.fn_w4t_pack, rt_w4t_packed_words(n, k), pp, errcode, errbuf, errsz) > 0;
}

/* DS_LOAD_MOE_W4 fid layer E e0 I i0 I_full D gu_p gu_s dn_p dn_s
 * Repacks the pre-quantized (compressed-tensors pack-quantized, symmetric INT4, group 128) experts e0 .. e0 + E - 1 of
 * one layer into the Q3 MoE W4T layout on the GPU: local slots 0 .. E - 1, intermediate slice [i0, i0 + I) of
 * I_full (gate / up rows, down columns), bf16 scales widened to f32 exactly. Same buffer shapes as
 * Q3_LOAD_MOE_LAYER_W4, so Q3_MOE_W4_GATE_UP_SILU / Q3_MOE_W4_DOWN_ACC consume the result. */
static int rt_ds_load_moe_w4(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtStState *s = NULL;
    RtStFile *f = rt_ds_loader_file(st, a[0], "DS_LOAD_MOE_W4", &s, errcode, errbuf, errsz);
    if (!f) return -1;
    RtSlot *sl[4];
    int d[7];
    static const int lo[7] = {0, 1, 0, 128, 0, 128, 128}, hi[7] = {4096, 256, 4096, 65536, 65536, 65536, 65536};
    if (!rt_ds_ints(a + 1, 7, d, lo, hi) || !rt_ds_slots(st, a + 8, 4, sl, NULL) || (d[3] & 127) || (d[4] & 127) ||
        (d[5] & 127) || (d[6] & 127) || d[4] + d[3] > d[5]) {
        RT_DS_ERR("ERR_INVALID_ARG", "DS_LOAD_MOE_W4 expects fid layer E(1..256) e0 I(%%128) i0(%%128) I_full(%%128) "
                                     "D(%%128) gu_p gu_s dn_p dn_s with i0 + I <= I_full");
        return -1;
    }
    RtDsMoeGeom g = {d[0], (uint32_t)d[3], (uint32_t)d[4], (uint32_t)d[5], (uint32_t)d[6], 0, 0};
    uint64_t E = (uint64_t)d[1], guw = rt_w4t_packed_words(2u * g.I, g.D), dnw = rt_w4t_packed_words(g.D, g.I);
    uint64_t gus = 2ull * g.I * (g.D / 128u), dns = (uint64_t)g.D * (g.I / 128u);
    if (!rt_ds_fits(sl[0], DT_U32, E * guw) || !rt_ds_fits(sl[1], DT_F32, E * gus) || !rt_ds_fits(sl[2], DT_U32, E * dnw) ||
        !rt_ds_fits(sl[3], DT_F32, E * dns) || rt_l3_overlap(sl[0], sl[2]) || rt_l3_overlap(sl[1], sl[3])) {
        RT_DS_ERR("ERR_INVALID_ARG", "DS_LOAD_MOE_W4: destination buffer shape or aliasing mismatch");
        return -1;
    }
    uint64_t code_bytes = (guw > dnw ? guw : dnw) * 4u, raw_bytes = (gus > dns ? gus : dns) * 4u;
    size_t ca = 0, ra = 0;
    bool ok = rt_cuda_alloc_dev(st, (size_t)code_bytes, &g.cbuf, &ca) && rt_cuda_alloc_dev(st, (size_t)raw_bytes, &g.raw, &ra);
    if (!ok) RT_DS_ERR("ERR_OOM", "DS_LOAD_MOE_W4: temporary device buffer allocation failed");
    for (uint64_t e = 0; ok && e < E; ++e) {
        int ge = d[2] + (int)e;
        ok = rt_ds_load_gate_up(st, s, f, &g, ge, sl[0]->dev_ptr + e * guw * 4u, sl[1]->dev_ptr + e * gus * 4u, errcode,
                                errbuf, errsz) &&
             rt_ds_load_down(st, s, f, &g, ge, sl[2]->dev_ptr + e * dnw * 4u, sl[3]->dev_ptr + e * dns * 4u, errcode,
                             errbuf, errsz);
    }
    if (ok) {
        CUresult sr = rt_cuda_sync(st);
        if (sr != CUDA_SUCCESS) {
            st->poisoned = st->poisoned || sr != RT_CUDA_ERROR_DIST_TIMEOUT;
            RT_DS_ERR(rt_cuda_sync_errcode(st, sr), "DS_LOAD_MOE_W4: stream sync failed");
            ok = false;
        }
    } else if ((g.cbuf || g.raw) && !st->poisoned) {
        (void)rt_cuda_sync(st);
    }
    if (g.cbuf) rt_cuda_free_dev(st, g.cbuf, ca);
    if (g.raw) rt_cuda_free_dev(st, g.raw, ra);
    if (ok) s->tensors_loaded += E * 9u;
    return ok ? 1 : -1;
}

/* Returns 1 handled OK, -1 handled error, 0 not a DS_ verb. */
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
    for (int i = 0; i < (int)(sizeof(verbs) / sizeof(verbs[0])); ++i) {
        if (strcmp(verb, verbs[i].name) == 0) vi = i;
    }
    if (vi < 0) {
        RT_DS_ERR("ERR_PARSE", "unknown DS verb");
        return -1;
    }
    if (ntoks != 3 + verbs[vi].nargs) {
        RT_DS_ERR("ERR_PARSE", "%s expects %d arguments", verb, verbs[vi].nargs);
        return -1;
    }
    if (!rt_l3_supported(st)) {
        RT_DS_ERR("ERR_UNSUPPORTED", "DS verbs require an sm_80+ NVIDIA CUDA device");
        return -1;
    }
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

/* Session teardown: unloads the module. */
static void rt_ds_cleanup(RtState *st) {
    RtDsState *ds = st ? (RtDsState *)st->ds_state : NULL;
    if (!ds) return;
    if (ds->mod && st->cu.loaded && st->cu.cuModuleUnload && !st->poisoned &&
        !st->cu.is_capturing && !st->cu.capture_stuck) {
        (void)st->cu.cuModuleUnload(ds->mod);
    } else if (ds->mod && (st->cu.is_capturing || st->cu.capture_stuck)) {
        (void)rt_cublas_defer_stuck_handle((void *)ds->mod);
    }
    free(ds);
    st->ds_state = NULL;
}

#endif /* ALIEN_ML_RT_CUDA_DEEPSEEK_MLA_H */
