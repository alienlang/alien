#ifndef ALIEN_ML_RT_CUDA_MLA_FP8_H
#define ALIEN_ML_RT_CUDA_MLA_FP8_H

/* -------------------------------------------------------------------------
 * FP8-E4M3 compressed latent MLA KV cache, materialized-KV MLA prefill attention, tiled graph all-reduces and
 * tensor-core grouped W4A16 MoE kernels (Wave 6 frontier turbo). lib/ml/deepseek_r1_tp8.aln (DeepSeek-V3 / R1 and
 * Kimi-K2) and lib/ml/llama4_maverick_tp8.aln drive them as opt-in engine modes.
 *
 * FP8 latent cache. The MLA cache row [RMSNorm(c_kv) (512) | RoPE(k_pe) (64)] is 1,152 bytes in bf16. The FP8 cache
 * stores the 512 c_kv values as E4M3 codes (OCP "fn": bias 7, subnormals, max 448) with one f32 per-token scale and
 * keeps k_pe in bf16: 512 + 4 + 128 = 644 bytes per token and layer (1.79x smaller). The scale is a power of two
 * 2^e, e = the smallest exponent with amax / 2^e <= 448 (clamped to [-100, 7]), so code * scale is exact in f32 and in
 * bf16: decoding reproduces the quantized value bit for bit, and the attention kernels see exactly what a bf16 cache
 * holding the dequantized rows would hold. Codes round to nearest even (software encode: sm_80 has no FP8 converts).
 * A cache of nslots tokens (nslots % 16 == 0) is one byte region (a u8 slot, or an i32 slot that XFORM_ZERO can
 * clear): codes [nslots, 512] | scales f32 [nslots] | k_pe bf16 [nslots, 64] (the cache's rotated halves layout).
 *
 * RPC verbs (rt_cuda_mla_try_dispatch). Launch verbs are stream-ordered and CUDA-Graph capturable once MLA_PREPARE has
 * run. Every slot is dtype-, bounds- and 16-byte-alignment-checked with overflow-checked products, and outputs may not
 * alias inputs or each other.
 *   MLA_PREPARE                                     loads this module and the DeepSeek module (split combine)
 *   MLA_FP8_KV_WRITE qkva qnw kvnw cos sin pos slots qa_out cache T rq P eps
 *       DS_MLA_PREP's contract writing an FP8 cache row (bf16 RMSNorm(c_kv) -> E4M3 + scale, RoPE(k_pe) -> bf16)
 *   MLA_FP8_ATTN_DECODE qlat q cos sin cache bt rowseq rowlen part_o|0 part_ml|0 out T H mbps nseq P chunk nsplit scale
 *       DS_MLA_ATTN's contract over an FP8 cache on tensor cores: each 64-position tile is decoded once into shared
 *       memory as exact bf16, then S = Q K^T and O += P V run as mma.sync m16n8k16 with the 16 heads of a group as M
 *       (P split into bf16 hi + lo, f32 accumulation, ds_mla_combine for splits); 102,848 bytes of dynamic smem
 *   MLA_FP8_ATTN_DECODE_SIMT (same arguments)       the SIMT reference: c_kv decoded in registers, the scale folded
 *       into the decode multiply; 8-head groups when H <= 8, else 16. Equals DS_MLA_ATTN bit for bit on dequantized rows
 *   MLA_ATTN_DECODE_TC (same arguments, bf16 [nslots, 576] cache)   the tensor-core kernel over a bf16 latent cache
 *   MLA_KV_GATHER cache fmt bt nbt npos ckv kpe     positions [0, npos) of one sequence -> contiguous bf16 c_kv / k_pe
 *       (fmt 0: bf16 576-wide cache, 1: FP8 region, decoded exactly)
 *   MLA_PREFILL_ATTN q kn vn kpe cos sin out T H npos p0 P scale
 *       causal prefill attention on materialized keys / values (K_h = [c_kv W_UK_h^T | k_pe], V_h = c_kv W_UV_h^T,
 *       built by two GEMMs per chunk): mma.sync m16n8k16 with qk dim 192 / v dim 128, P split into bf16 hi + lo;
 *       320 multiply-adds per (row, key, head) instead of the absorbed form's 1,088
 *   MLA_MOE_GU_MMA x packed_gu scales_gu ids offs pairs inter T I D E K
 *   MLA_MOE_DN_MMA inter packed_dn scales_dn ids wts offs pairs dtmp out T D I E K
 *       Q3's grouped W4A16 expert contracts (E <= 512) on tensor cores: W4T words are mma B fragments as stored, each
 *       expert's weights stream once per 32-token pass (the SIMT kernels re-stream them every 4 tokens)
 *   MLA_COPY_I32 src src_off dst dst_off n          bounds-checked i32 range copy (per-chunk routing records)
 *   MLA_AR_TILED pg seq src dst numel tile         (capture only) ceil(numel / tile) captured all-reduces, so a
 *       prefill chunk's multi-MiB partial sums take the host-SHM two-shot kernel tile by tile instead of NCCL
 *
 * Pure-Alien PTX overlay (rt_cuda_mla_fp8_ptx.h) is emitted at build time by
 * ext/ml/kernels/emit_ml_ptx.aln from ext/ml/kernels/emit_mla_fp8.aln
 * (PTX 7.0, sm_80+; 0 .local, 0 spills, 0 bytes stack frame on sm_80/sm_89/sm_90a/sm_100a/sm_103a).
 * ------------------------------------------------------------------------- */

#include "rt_common.h"

/* Pure-Alien PTX emitted into build-time overlay rt_cuda_mla_fp8_ptx.h
 * by ext/ml/kernels/emit_ml_ptx.aln (source: ext/ml/kernels/emit_mla_fp8.aln). */
#ifdef ALIEN_ML_HAVE_GENERATED_PTX
#include "rt_cuda_mla_fp8_ptx.h"
#endif

enum {
    RT_MX_FN_PREP8,
    RT_MX_FN_ATTN16,
    RT_MX_FN_ATTN8,
    RT_MX_FN_GATHER,
    RT_MX_FN_PF_ATTN,
    RT_MX_FN_MOE_GU,
    RT_MX_FN_MOE_DN,
    RT_MX_FN_MOE_GROUP,
    RT_MX_FN_MOE_REDUCE,
    RT_MX_FN_TC_ATTN,
    RT_MX_FN_COUNT
};

typedef struct {
    CUmodule mod;
    CUfunction fn[RT_MX_FN_COUNT];
    uint64_t n_tiled_ar;   /* captured MLA_AR_TILED tiles (INFO-style counter for tests) */
    bool tc_ok;            /* mla_tc_attn may use RT_MX_TC_SMEM bytes of dynamic shared memory */
} RtMlaState;

#define RT_MLA_ERR(code, ...) do { strcpy(errcode, code); snprintf(errbuf, errsz, __VA_ARGS__); } while (0)
#define RT_MX_FP8_ROW 644u
#define RT_MX_MAX_E 512
#define RT_MX_TILE_MAX (1u << 20)
#define RT_MX_TC_SMEM 102848u /* TC_SMEM of mla_tc_attn */

static RtMlaState *rt_mx_state(RtState *st, bool create) {
    RtMlaState *mx = st ? (RtMlaState *)st->mx_state : NULL;
    if (mx || !create || !st) return mx;
    mx = (RtMlaState *)calloc(1, sizeof(*mx));
    if (mx) st->mx_state = mx;
    return mx;
}

/* Loads this module (and the DeepSeek module whose split combine MLA_FP8_ATTN_DECODE reuses); never during capture. */
static bool rt_mx_ensure_module(RtState *st, char *errcode, char *errbuf, size_t errsz) {
    RtMlaState *mx = rt_mx_state(st, false);
    if (mx && mx->mod) return true;
    if (st->cu.is_capturing) {
        RT_MLA_ERR("ERR_CAPTURE", "run MLA_PREPARE before CUDA Graph capture");
        return false;
    }
#ifndef ALIEN_ML_HAVE_GENERATED_PTX
    RT_MLA_ERR("ERR_NO_CUDA", "mla_fp8 built without generated PTX overlay");
    return false;
#else
    if (!rt_ds_ensure_module(st, errcode, errbuf, errsz)) return false;
    mx = rt_mx_state(st, true);
    if (!mx) {
        RT_MLA_ERR("ERR_OOM", "MLA state allocation failed");
        return false;
    }
    static const char *const names[RT_MX_FN_COUNT] = {"mla8_prep", "mla8_attn16", "mla8_attn8", "mla_kv_gather",
                                                      "mla_pf_attn", "mla_moe_gu_mma", "mla_moe_dn_mma",
                                                      "mla_moe_group", "mla_moe_reduce", "mla_tc_attn"};
    CUmodule mod = NULL;
    bool ok = st->cu.cuModuleLoadDataEx(&mod, RT_MLA_PTX, 0, NULL, NULL) == CUDA_SUCCESS && mod;
    for (int i = 0; ok && i < RT_MX_FN_COUNT; ++i)
        ok = st->cu.cuModuleGetFunction(&mx->fn[i], mod, names[i]) == CUDA_SUCCESS;
    if (!ok) {
        if (mod && st->cu.cuModuleUnload) (void)st->cu.cuModuleUnload(mod);
        memset(mx, 0, sizeof(*mx));
        RT_MLA_ERR("ERR_CUDA", "MLA FP8 / prefill module load failed");
        return false;
    }
    /* The tensor-core decode attention stages a 64-position bf16 tile in dynamic shared memory (opt-in above 48 KB). */
    typedef CUresult (*RtMxSetAttrFn)(CUfunction, int, int);
    RtMxSetAttrFn set_attr = NULL;
    if (st->cu.dl_handle) {
        void *sym = dlsym(st->cu.dl_handle, "cuFuncSetAttribute");
        memcpy(&set_attr, &sym, sizeof(set_attr));
    }
    mx->tc_ok = set_attr && set_attr(mx->fn[RT_MX_FN_TC_ATTN], 8 /* MAX_DYNAMIC_SHARED_SIZE_BYTES */,
                                     (int)RT_MX_TC_SMEM) == CUDA_SUCCESS;
    mx->mod = mod;
    return true;
#endif
}

static int rt_mla_launch(RtState *st, int fn, unsigned gx, unsigned gy, unsigned gz, unsigned bx, void **params,
                        char *errcode, char *errbuf, size_t errsz) {
    if (gx == 0u || gx > 0x7FFFFFFFu || gy == 0u || gy > 65535u || gz == 0u || gz > 65535u) {
        RT_MLA_ERR("ERR_INVALID_ARG", "MLA kernel %d grid overflow (%u,%u,%u)", fn, gx, gy, gz);
        return -1;
    }
    RtMlaState *mx = rt_mx_state(st, false);
    unsigned smem = fn == RT_MX_FN_TC_ATTN ? RT_MX_TC_SMEM : 0u;
    CUresult r = st->cu.cuLaunchKernel(mx->fn[fn], gx, gy, gz, bx, 1u, 1u, smem, st->cu.stream, params, NULL);
    if (r != CUDA_SUCCESS) {
        RT_MLA_ERR("ERR_CUDA", "MLA kernel %d launch failed: %d", fn, (int)r);
        return -1;
    }
    st->cuda_launches++;
    return 1;
}

/* Rows of an FP8 latent cache region: a u8 (or 4-byte i32 / u32 / f32, so XFORM_ZERO can clear it) slot of exactly
 * nslots * 644 bytes, nslots a multiple of 16 (0 when malformed). */
static uint64_t rt_mx_fp8_rows(const RtSlot *s) {
    if (!s || (s->dev_ptr & 15u) != 0) return 0;
    uint64_t esz = s->dtype == DT_U8 ? 1u : ((s->dtype == DT_I32 || s->dtype == DT_U32 || s->dtype == DT_F32) ? 4u : 0u);
    uint64_t bytes = 0;
    if (esz == 0 || !rt_ds_mul3((uint64_t)s->numel, esz, 1, &bytes) || bytes % RT_MX_FP8_ROW != 0) return 0;
    uint64_t n = bytes / RT_MX_FP8_ROW;
    return (n % 16u == 0 && n <= 0x7fffffffu) ? n : 0;
}

/* True when no slot of outs[0..no) overlaps any slot of ins[0..ni) or another output (NULL entries skipped). */
static bool rt_mx_disjoint(RtSlot *const *outs, int no, RtSlot *const *ins, int ni) {
    for (int i = 0; i < no; ++i) {
        if (!outs[i]) continue;
        for (int j = 0; j < ni; ++j)
            if (ins[j] && rt_l3_overlap(outs[i], ins[j])) return false;
        for (int j = i + 1; j < no; ++j)
            if (outs[j] && rt_l3_overlap(outs[i], outs[j])) return false;
    }
    return true;
}

/* MLA_FP8_KV_WRITE qkva qnw kvnw cos sin pos slots qa_out cache T rq P eps: DS_MLA_PREP's contract with an FP8 latent
 * cache region (u8, nslots * 644 bytes: codes [nslots, 512] | f32 scales [nslots] | bf16 k_pe [nslots, 64]). */
static int rt_mx_kv_write(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *s[9];
    int v[3];
    static const int lo[3] = {1, 16, 1}, hi[3] = {1 << 20, 16384, 1 << 22};
    double eps = 0;
    if (!rt_ds_slots(st, a, 9, s, NULL) || !rt_ds_ints(a + 9, 3, v, lo, hi) || !rt_ds_parse_f64(a[12], &eps) ||
        !(eps > 0.0) || !(eps < 1.0) || (v[1] & 7)) {
        RT_MLA_ERR("ERR_INVALID_ARG", "MLA_FP8_KV_WRITE expects qkva qnw kvnw cos sin pos slots qa_out cache T rq(%%8) P eps");
        return -1;
    }
    uint64_t T = (uint64_t)v[0], rq = (uint64_t)v[1], P = (uint64_t)v[2], nrow = 0, nqa = 0, ncs = 0;
    uint64_t nslots = rt_mx_fp8_rows(s[8]);
    if (!rt_ds_mul3(T, rq + 576u, 1, &nrow) || !rt_ds_mul3(T, rq, 1, &nqa) || !rt_ds_mul3(P, 32u, 1, &ncs) ||
        nslots < 16 || !rt_ds_fits(s[0], DT_BF16, nrow) || !rt_ds_fits(s[1], DT_BF16, rq) ||
        !rt_ds_fits(s[2], DT_BF16, 512) || !rt_ds_fits(s[3], DT_F32, ncs) || !rt_ds_fits(s[4], DT_F32, ncs) ||
        !rt_ds_fits(s[5], DT_I32, T) || !rt_ds_fits(s[6], DT_I32, T) || !rt_ds_fits(s[7], DT_BF16, nqa)) {
        RT_MLA_ERR("ERR_INVALID_ARG", "MLA_FP8_KV_WRITE: slot dtype / size / 16-byte alignment mismatch (cache: u8 or "
                                     "4-byte slot of nslots * 644 bytes, nslots %% 16 == 0)");
        return -1;
    }
    RtSlot *outs[2] = {s[7], s[8]};
    if (!rt_mx_disjoint(outs, 2, s, 7)) {
        RT_MLA_ERR("ERR_INVALID_ARG", "MLA_FP8_KV_WRITE: qa_out / cache must be distinct and must not alias an input");
        return -1;
    }
    if (!rt_mx_ensure_module(st, errcode, errbuf, errsz) || !rt_ds_capture(st, a, 9, errcode, errbuf, errsz)) return -1;
    CUdeviceptr p[9];
    for (int i = 0; i < 9; ++i) p[i] = s[i]->dev_ptr;
    uint32_t urq = (uint32_t)rq, up = (uint32_t)P, uns = (uint32_t)nslots;
    float feps = (float)eps;
    void *params[] = {&p[0], &p[1], &p[2], &p[3], &p[4], &p[5], &p[6], &p[7], &p[8], &urq, &up, &uns, &feps};
    return rt_mla_launch(st, RT_MX_FN_PREP8, (unsigned)T, 1u, 1u, 256u, params, errcode, errbuf, errsz);
}

/* Absorbed MLA decode attention over a paged latent cache (DS_MLA_ATTN's contract: qlat q cos sin cache bt rowseq rowlen
 * part_o|0 part_ml|0 out T H mbps nseq P chunk nsplit scale). mode 0: MLA_FP8_ATTN_DECODE_SIMT (FP8 cache, SIMT
 * kernels: 8-head groups when H <= 8, else 16), 1: MLA_FP8_ATTN_DECODE (FP8 cache, tensor cores), 2:
 * MLA_ATTN_DECODE_TC (bf16 [nslots, 576] cache, tensor cores). */
static int rt_mx_attn_mode(RtState *st, char **a, int mode, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *s[11];
    int d[7];
    static const bool opt[11] = {false, false, false, false, false, false, false, false, true, true, false};
    static const int lo[7] = {1, 1, 1, 1, 1, 1, 1}, hi[7] = {65535, 128, 1 << 20, 65535, 1 << 22, 1 << 24, 4096};
    double scale = 0;
    if (!rt_ds_slots(st, a, 11, s, opt) || !rt_ds_ints(a + 11, 7, d, lo, hi) || !rt_ds_parse_f64(a[18], &scale) ||
        !(scale > 0.0) || (d[6] > 1 && (!s[8] || !s[9]))) {
        RT_MLA_ERR("ERR_INVALID_ARG", "MLA decode attention expects qlat q cos sin cache bt rowseq rowlen part_o|0 "
                                     "part_ml|0 out T H mbps nseq P chunk nsplit scale");
        return -1;
    }
    uint64_t T = (uint64_t)d[0], H = (uint64_t)d[1], mbps = (uint64_t)d[2], nseq = (uint64_t)d[3], P = (uint64_t)d[4];
    uint64_t nsp = (uint64_t)d[6], nlat = 0, nq = 0, nbt = 0, npo = 0, npm = 0, cover = 0, ncs = 0;
    uint64_t nslots = mode == 2 ? (rt_ds_fits(s[4], DT_BF16, 576) ? (uint64_t)s[4]->numel / 576u : 0) : rt_mx_fp8_rows(s[4]);
    bool split = nsp > 1;
    if (!rt_ds_mul3(T, H, 512, &nlat) || !rt_ds_mul3(T, H, 192, &nq) || !rt_ds_mul3(nseq, mbps, 1, &nbt) ||
        !rt_ds_mul3(T * nsp, H, 512, &npo) || !rt_ds_mul3(T * nsp, H, 2, &npm) ||
        !rt_ds_mul3((uint64_t)d[5], nsp, 1, &cover) || cover < mbps * 16u || !rt_ds_mul3(P, 32u, 1, &ncs) ||
        nslots < 1 || nslots > 0x7fffffffu || !rt_ds_fits(s[0], DT_BF16, nlat) || !rt_ds_fits(s[1], DT_BF16, nq) ||
        !rt_ds_fits(s[2], DT_F32, ncs) || !rt_ds_fits(s[3], DT_F32, ncs) || !rt_ds_fits(s[5], DT_I32, nbt) ||
        !rt_ds_fits(s[6], DT_I32, T) || !rt_ds_fits(s[7], DT_I32, T) || !rt_ds_fits(s[10], DT_BF16, nlat) ||
        (split && (!rt_ds_fits(s[8], DT_F32, npo) || !rt_ds_fits(s[9], DT_F32, npm)))) {
        RT_MLA_ERR("ERR_INVALID_ARG", "MLA decode attention: dimension overflow, chunk * nsplit < mbps * 16, or slot "
                                     "dtype / size / alignment mismatch");
        return -1;
    }
    RtSlot *outs[3] = {s[10], split ? s[8] : NULL, split ? s[9] : NULL};
    if (!rt_mx_disjoint(outs, 3, s, 8)) {
        RT_MLA_ERR("ERR_INVALID_ARG", "MLA decode attention: outputs must be distinct and must not alias an input");
        return -1;
    }
    if (!rt_mx_ensure_module(st, errcode, errbuf, errsz) || !rt_ds_capture(st, a, 11, errcode, errbuf, errsz)) return -1;
    RtMlaState *mx = rt_mx_state(st, false);
    if (mode != 0 && (!mx || !mx->tc_ok)) {
        RT_MLA_ERR("ERR_UNSUPPORTED", "MLA tensor-core decode attention needs %u bytes of dynamic shared memory", RT_MX_TC_SMEM);
        return -1;
    }
    CUdeviceptr p[11];
    for (int i = 0; i < 11; ++i) p[i] = s[i] ? s[i]->dev_ptr : 0;
    uint32_t uH = (uint32_t)H, umb = (uint32_t)mbps, uns = (uint32_t)nseq, usl = (uint32_t)nslots, uP = (uint32_t)P;
    uint32_t uch = (uint32_t)d[5], fmt = mode == 2 ? 0u : 1u;
    float sl2 = (float)(scale * 1.4426950408889634);
    void *params[] = {&p[0], &p[1], &p[2], &p[3], &p[4], &p[5], &p[6], &p[7], &p[8], &p[9], &p[10],
                      &uH, &umb, &uns, &usl, &uP, &uch, &sl2, &fmt};
    const bool narrow = H <= 8;
    int fn = mode != 0 ? RT_MX_FN_TC_ATTN : (narrow ? RT_MX_FN_ATTN8 : RT_MX_FN_ATTN16);
    unsigned gz = (unsigned)(mode == 0 && narrow ? 1u : (H + 15u) / 16u);
    if (rt_mla_launch(st, fn, (unsigned)nsp, (unsigned)T, gz, 256u, params, errcode, errbuf, errsz) < 0) return -1;
    if (!split) return 1;
    uint32_t usp = (uint32_t)nsp;
    void *cparams[] = {&p[8], &p[9], &p[10], &uH, &usp};
    return rt_ds_launch(st, RT_DS_FN_COMBINE, (unsigned)T, uH, 1u, 128u, cparams, errcode, errbuf, errsz);
}

static int rt_mx_attn(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    return rt_mx_attn_mode(st, a, 1, errcode, errbuf, errsz);
}

static int rt_mx_attn_simt(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    return rt_mx_attn_mode(st, a, 0, errcode, errbuf, errsz);
}

static int rt_mx_attn_tc_bf16(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    return rt_mx_attn_mode(st, a, 2, errcode, errbuf, errsz);
}

/* MLA_KV_GATHER cache fmt bt nbt npos ckv kpe: positions [0, npos) of the sequence whose block table row is bt (nbt
 * i32 entries, 16-token blocks) from a paged latent cache (fmt 0: bf16 [nslots, 576]; fmt 1: FP8 region) into bf16
 * ckv [npos, 512] and kpe [npos, 64] (FP8 decodes exactly). */
static int rt_mx_gather(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *c = NULL, *bt = NULL, *ckv = NULL, *kpe = NULL;
    int d[3];
    static const int lo[3] = {0, 1, 1}, hi[3] = {1, 1 << 20, 1 << 24};
    if (!rt_l3_slot(st, a[0], false, &c) || !rt_ds_ints(a + 1, 1, d, lo, hi) || !rt_l3_slot(st, a[2], false, &bt) ||
        !rt_ds_ints(a + 3, 2, d + 1, lo + 1, hi + 1) || !rt_l3_slot(st, a[5], false, &ckv) ||
        !rt_l3_slot(st, a[6], false, &kpe)) {
        RT_MLA_ERR("ERR_INVALID_ARG", "MLA_KV_GATHER expects cache fmt(0|1) bt nbt npos ckv kpe");
        return -1;
    }
    uint64_t nbt = (uint64_t)d[1], npos = (uint64_t)d[2], nck = 0, npe = 0;
    uint64_t nslots = d[0] ? rt_mx_fp8_rows(c) : (rt_ds_fits(c, DT_BF16, 576) ? (uint64_t)c->numel / 576u : 0);
    if (nslots < 1 || nslots > 0x7fffffffu || npos > nbt * 16u || !rt_ds_mul3(npos, 512, 1, &nck) ||
        !rt_ds_mul3(npos, 64, 1, &npe) || !rt_ds_fits(bt, DT_I32, nbt) || !rt_ds_fits(ckv, DT_BF16, nck) ||
        !rt_ds_fits(kpe, DT_BF16, npe)) {
        RT_MLA_ERR("ERR_INVALID_ARG", "MLA_KV_GATHER: cache format / slot dtype / size / alignment mismatch or npos > "
                                     "nbt * 16");
        return -1;
    }
    RtSlot *ins[2] = {c, bt}, *outs[2] = {ckv, kpe};
    if (!rt_mx_disjoint(outs, 2, ins, 2)) {
        RT_MLA_ERR("ERR_INVALID_ARG", "MLA_KV_GATHER: ckv / kpe must be distinct and must not alias an input");
        return -1;
    }
    if (!rt_mx_ensure_module(st, errcode, errbuf, errsz) || !rt_ds_capture(st, a + 5, 2, errcode, errbuf, errsz) ||
        !rt_ds_capture(st, a, 1, errcode, errbuf, errsz) || !rt_ds_capture(st, a + 2, 1, errcode, errbuf, errsz))
        return -1;
    CUdeviceptr pc = c->dev_ptr, pb = bt->dev_ptr, pk = ckv->dev_ptr, pp = kpe->dev_ptr;
    uint32_t fmt = (uint32_t)d[0], unbt = (uint32_t)nbt, uns = (uint32_t)nslots;
    void *params[] = {&pc, &fmt, &pb, &unbt, &uns, &pk, &pp};
    return rt_mla_launch(st, RT_MX_FN_GATHER, (unsigned)npos, 1u, 1u, 64u, params, errcode, errbuf, errsz);
}

/* MLA_PREFILL_ATTN q kn vn kpe cos sin out T H npos p0 P scale: causal attention of query rows t (position p0 + t)
 * over keys [0, min(npos, p0 + t + 1)) on materialized per-head keys / values (see mla_pf_attn). */
static int rt_mx_pf_attn(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *s[7];
    int d[5];
    static const int lo[5] = {1, 1, 1, 0, 1}, hi[5] = {1 << 20, 128, 1 << 22, 1 << 22, 1 << 23};
    double scale = 0;
    if (!rt_ds_slots(st, a, 7, s, NULL) || !rt_ds_ints(a + 7, 5, d, lo, hi) || !rt_ds_parse_f64(a[12], &scale) ||
        !(scale > 0.0)) {
        RT_MLA_ERR("ERR_INVALID_ARG", "MLA_PREFILL_ATTN expects q kn vn kpe cos sin out T H npos p0 P scale");
        return -1;
    }
    uint64_t T = (uint64_t)d[0], H = (uint64_t)d[1], npos = (uint64_t)d[2], p0 = (uint64_t)d[3], P = (uint64_t)d[4];
    uint64_t nq = 0, nkv = 0, npe = 0, no = 0, ncs = 0;
    if (!rt_ds_mul3(T, H, 192, &nq) || !rt_ds_mul3(npos, H, 128, &nkv) || !rt_ds_mul3(npos, 64, 1, &npe) ||
        !rt_ds_mul3(T, H, 128, &no) || !rt_ds_mul3(P, 32, 1, &ncs) || p0 + T > P || T > 65535u * 64u ||
        !rt_ds_fits(s[0], DT_BF16, nq) || !rt_ds_fits(s[1], DT_BF16, nkv) || !rt_ds_fits(s[2], DT_BF16, nkv) ||
        !rt_ds_fits(s[3], DT_BF16, npe) || !rt_ds_fits(s[4], DT_F32, ncs) || !rt_ds_fits(s[5], DT_F32, ncs) ||
        !rt_ds_fits(s[6], DT_BF16, no)) {
        RT_MLA_ERR("ERR_INVALID_ARG", "MLA_PREFILL_ATTN: dimension overflow, p0 + T > P, or slot dtype / size / "
                                     "alignment mismatch");
        return -1;
    }
    RtSlot *outs[1] = {s[6]};
    if (!rt_mx_disjoint(outs, 1, s, 6)) {
        RT_MLA_ERR("ERR_INVALID_ARG", "MLA_PREFILL_ATTN: out must not alias an input");
        return -1;
    }
    if (!rt_mx_ensure_module(st, errcode, errbuf, errsz) || !rt_ds_capture(st, a, 7, errcode, errbuf, errsz)) return -1;
    CUdeviceptr p[7];
    for (int i = 0; i < 7; ++i) p[i] = s[i]->dev_ptr;
    uint32_t uT = (uint32_t)T, uH = (uint32_t)H, un = (uint32_t)npos, up0 = (uint32_t)p0, uP = (uint32_t)P;
    float c2 = (float)(scale * 1.4426950408889634);
    void *params[] = {&p[0], &p[1], &p[2], &p[3], &p[4], &p[5], &p[6], &uT, &uH, &un, &up0, &uP, &c2};
    return rt_mla_launch(st, RT_MX_FN_PF_ATTN, (unsigned)((T + 63u) / 64u), uH, 1u, 128u, params, errcode, errbuf, errsz);
}

/* Shared validation of the MoE verbs: dims {T, I, D, E, K} and the W4T expert stack (rows x cols per expert). */
static bool rt_mx_moe_dims(const int *v, uint64_t rows, uint64_t cols, RtSlot *packed, RtSlot *scales, RtSlot *ids,
                           RtSlot *offs, RtSlot *pairs, uint64_t *total) {
    uint64_t E = (uint64_t)v[3], words = 0, nsc = 0;
    *total = (uint64_t)v[0] * (uint64_t)v[4];
    return rows % 16u == 0 && cols % 128u == 0 && *total <= 0x7fffffffu &&
           rt_ds_mul3(E, rt_w4t_packed_words((uint32_t)rows, (uint32_t)cols), 1, &words) &&
           rt_ds_mul3(E, rows, cols / 128u, &nsc) && rt_ds_fits(packed, DT_U32, words) &&
           rt_ds_fits(scales, DT_F32, nsc) && rt_ds_fits(ids, DT_I32, *total) &&
           (offs->dtype == DT_U32 || offs->dtype == DT_I32) && (uint64_t)offs->numel >= E + 1u &&
           (pairs->dtype == DT_U32 || pairs->dtype == DT_I32) && (uint64_t)pairs->numel >= *total &&
           (offs->dev_ptr & 15u) == 0 && (pairs->dev_ptr & 15u) == 0;
}

/* MLA_MOE_GU_MMA x packed_gu scales_gu ids offs pairs inter T I D E K: groups the T * K (token, expert) pairs by
 * expert (E <= 512; ids outside [0, E) are skipped) and runs the tensor-core gate / up + SiLU (Q3's grouped contract:
 * inter [T * K, I] bf16, I % 32 == 0, D % 128 == 0). */
static int rt_mx_moe_gu(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *s[7];
    int v[5];
    static const int lo[5] = {1, 32, 128, 1, 1}, hi[5] = {1 << 16, 1 << 16, 1 << 16, RT_MX_MAX_E, 16};
    if (!rt_ds_slots(st, a, 7, s, NULL) || !rt_ds_ints(a + 7, 5, v, lo, hi) || (v[1] & 31) || (v[2] & 127)) {
        RT_MLA_ERR("ERR_INVALID_ARG", "MLA_MOE_GU_MMA expects x packed_gu scales_gu ids offs pairs inter T I(%%32) "
                                     "D(%%128) E(<=512) K(<=16)");
        return -1;
    }
    uint64_t total = 0, nx = 0, ni = 0;
    if (!rt_mx_moe_dims(v, 2u * (uint64_t)v[1], (uint64_t)v[2], s[1], s[2], s[3], s[4], s[5], &total) ||
        !rt_ds_mul3((uint64_t)v[0], (uint64_t)v[2], 1, &nx) || !rt_ds_mul3(total, (uint64_t)v[1], 1, &ni) ||
        !rt_ds_fits(s[0], DT_BF16, nx) || !rt_ds_fits(s[6], DT_BF16, ni)) {
        RT_MLA_ERR("ERR_INVALID_ARG", "MLA_MOE_GU_MMA: slot dtype / size / 16-byte alignment mismatch");
        return -1;
    }
    RtSlot *outs[3] = {s[4], s[5], s[6]};
    if (!rt_mx_disjoint(outs, 3, s, 4)) {
        RT_MLA_ERR("ERR_INVALID_ARG", "MLA_MOE_GU_MMA: offs / pairs / inter must be distinct and must not alias an input");
        return -1;
    }
    if (!rt_mx_ensure_module(st, errcode, errbuf, errsz) || !rt_ds_capture(st, a, 7, errcode, errbuf, errsz)) return -1;
    CUdeviceptr p[7];
    for (int i = 0; i < 7; ++i) p[i] = s[i]->dev_ptr;
    uint32_t ut = (uint32_t)v[0], ui = (uint32_t)v[1], ud = (uint32_t)v[2], ue = (uint32_t)v[3], uk = (uint32_t)v[4];
    uint32_t utot = (uint32_t)total;
    void *gparams[] = {&p[3], &p[4], &p[5], &utot, &ue};
    if (rt_mla_launch(st, RT_MX_FN_MOE_GROUP, 1u, 1u, 1u, 512u, gparams, errcode, errbuf, errsz) < 0) return -1;
    void *params[] = {&p[0], &p[1], &p[2], &p[4], &p[5], &p[6], &ut, &ui, &ud, &ue, &uk};
    return rt_mla_launch(st, RT_MX_FN_MOE_GU, ui / 32u, ue, 1u, 128u, params, errcode, errbuf, errsz);
}

/* MLA_MOE_DN_MMA inter packed_dn scales_dn ids wts offs pairs dtmp out T D I E K: tensor-core down projection of the
 * grouping MLA_MOE_GU_MMA built (dtmp [T * K, D] f32 = weight * down), then out [T, D] = bf16(sum over the K pairs)
 * (Q3_MOE_W4_DOWN_ACC's grouped contract; D % 64 == 0, I % 128 == 0). */
static int rt_mx_moe_dn(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *s[9];
    int v[5], dv[5];
    static const int lo[5] = {1, 64, 128, 1, 1}, hi[5] = {65535, 1 << 16, 1 << 16, RT_MX_MAX_E, 16};
    if (!rt_ds_slots(st, a, 9, s, NULL) || !rt_ds_ints(a + 9, 5, v, lo, hi) || (v[1] & 63) || (v[2] & 127)) {
        RT_MLA_ERR("ERR_INVALID_ARG", "MLA_MOE_DN_MMA expects inter packed_dn scales_dn ids wts offs pairs dtmp out T "
                                     "D(%%64) I(%%128) E(<=512) K(<=16)");
        return -1;
    }
    dv[0] = v[0]; dv[1] = v[2]; dv[2] = v[1]; dv[3] = v[3]; dv[4] = v[4];
    uint64_t total = 0, ni = 0, nd = 0, no = 0;
    if (!rt_mx_moe_dims(dv, (uint64_t)v[1], (uint64_t)v[2], s[1], s[2], s[3], s[5], s[6], &total) ||
        !rt_ds_mul3(total, (uint64_t)v[2], 1, &ni) || !rt_ds_mul3(total, (uint64_t)v[1], 1, &nd) ||
        !rt_ds_mul3((uint64_t)v[0], (uint64_t)v[1], 1, &no) || !rt_ds_fits(s[0], DT_BF16, ni) ||
        !rt_ds_fits(s[4], DT_F32, total) || !rt_ds_fits(s[7], DT_F32, nd) || !rt_ds_fits(s[8], DT_BF16, no)) {
        RT_MLA_ERR("ERR_INVALID_ARG", "MLA_MOE_DN_MMA: slot dtype / size / 16-byte alignment mismatch");
        return -1;
    }
    RtSlot *outs[2] = {s[7], s[8]};
    if (!rt_mx_disjoint(outs, 2, s, 7)) {
        RT_MLA_ERR("ERR_INVALID_ARG", "MLA_MOE_DN_MMA: dtmp / out must be distinct and must not alias an input");
        return -1;
    }
    if (!rt_mx_ensure_module(st, errcode, errbuf, errsz) || !rt_ds_capture(st, a, 9, errcode, errbuf, errsz)) return -1;
    CUdeviceptr p[9];
    for (int i = 0; i < 9; ++i) p[i] = s[i]->dev_ptr;
    uint32_t ut = (uint32_t)v[0], ud = (uint32_t)v[1], ui = (uint32_t)v[2], ue = (uint32_t)v[3], uk = (uint32_t)v[4];
    void *params[] = {&p[0], &p[1], &p[2], &p[4], &p[5], &p[6], &p[7], &ut, &ud, &ui, &ue, &uk};
    if (rt_mla_launch(st, RT_MX_FN_MOE_DN, ud / 64u, ue, 1u, 128u, params, errcode, errbuf, errsz) < 0) return -1;
    void *rparams[] = {&p[7], &p[8], &ut, &ud, &uk};
    return rt_mla_launch(st, RT_MX_FN_MOE_REDUCE, (ud + 255u) / 256u, ut, 1u, 256u, rparams, errcode, errbuf, errsz);
}

/* MLA_AR_TILED pg seq src dst numel tile: inside a CUDA Graph capture only, sums bf16 / f32 src [numel] over group pg
 * into dst as ceil(numel / tile) captured all-reduces of at most `tile` elements (each one tile of the host one-shot /
 * two-shot transport when it fits the agreed threshold, else NCCL). Tile i is recorded with seq * 4096 + i, so every
 * rank must capture the same tiling. tile * elem_size must be a multiple of 16 bytes and at most 1 MiB; src and dst
 * must be distinct, non-overlapping slots of the same dtype. */
static int rt_mx_ar_tiled(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    int pg = 0;
    int64_t seq = 0;
    RtSlot *src = NULL, *dst = NULL;
    int d[2];
    static const int lo[2] = {1, 8}, hi[2] = {1 << 30, 1 << 19};
    if (!rt_parse_int(a[0], &pg) || !rt_parse_i64(a[1], &seq) || seq < 0 || seq > ((int64_t)1 << 40) ||
        !rt_l3_slot(st, a[2], false, &src) || !rt_l3_slot(st, a[3], false, &dst) || !rt_ds_ints(a + 4, 2, d, lo, hi)) {
        RT_MLA_ERR("ERR_INVALID_ARG", "MLA_AR_TILED expects pg seq(0..2^40) src dst numel tile");
        return -1;
    }
    if (!st->cu.is_capturing) {
        RT_MLA_ERR("ERR_CAPTURE", "MLA_AR_TILED is only valid inside a CUDA Graph capture");
        return -1;
    }
    uint64_t esz = src->dtype == DT_BF16 ? 2u : (src->dtype == DT_F32 ? 4u : 0u), numel = (uint64_t)d[0];
    uint64_t tile = (uint64_t)d[1], tiles = (numel + tile - 1u) / tile;
    if (esz == 0 || dst->dtype != src->dtype || !rt_ds_fits(src, src->dtype, numel) ||
        !rt_ds_fits(dst, dst->dtype, numel) || (tile * esz) % 16u != 0 || tile * esz > RT_MX_TILE_MAX ||
        (numel * esz) % 16u != 0 || tiles > 4096u || rt_l3_overlap(src, dst)) {
        RT_MLA_ERR("ERR_INVALID_ARG", "MLA_AR_TILED: bf16|f32 distinct src / dst of numel elements (16-byte aligned "
                                     "sizes), tile * elem_size %% 16 == 0 and <= 1 MiB, <= 4096 tiles");
        return -1;
    }
    if (!rt_ds_capture(st, a + 2, 2, errcode, errbuf, errsz)) return -1;
    for (uint64_t i = 0; i < tiles; ++i) {
        uint64_t off = i * tile, n = numel - off < tile ? numel - off : tile;
        if (!rt_dist_graph_capture_allreduce_ptr(st, pg, seq * 4096 + (int64_t)i, 0, src->dev_ptr + off * esz,
                                                 dst->dev_ptr + off * esz, (int64_t)n, src->dtype, errcode, errbuf,
                                                 errsz))
            return -1;
        RtMlaState *mx = rt_mx_state(st, true);
        if (mx) mx->n_tiled_ar++;
    }
    return 1;
}

/* MLA_COPY_I32 src src_off dst dst_off n: stream-ordered copy of n i32 elements src[src_off..) -> dst[dst_off..)
 * (bounds-checked; the two ranges must not overlap). Used to scatter per-chunk routing records. */
static int rt_mx_copy_i32(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *src = NULL, *dst = NULL;
    int64_t so = 0, dof = 0, n = 0;
    if (!rt_l3_slot(st, a[0], false, &src) || !rt_parse_i64(a[1], &so) || !rt_l3_slot(st, a[2], false, &dst) ||
        !rt_parse_i64(a[3], &dof) || !rt_parse_i64(a[4], &n) || so < 0 || dof < 0 || n < 0 || n > (1ll << 40) ||
        so > (1ll << 40) || dof > (1ll << 40)) {
        RT_MLA_ERR("ERR_INVALID_ARG", "MLA_COPY_I32 expects src src_off dst dst_off n (non-negative)");
        return -1;
    }
    if (src->dtype != DT_I32 || dst->dtype != DT_I32 || so + n > (int64_t)src->numel || dof + n > (int64_t)dst->numel) {
        RT_MLA_ERR("ERR_INVALID_ARG", "MLA_COPY_I32: i32 slots with src_off + n and dst_off + n within their sizes");
        return -1;
    }
    CUdeviceptr ps = src->dev_ptr + (CUdeviceptr)so * 4u, pd = dst->dev_ptr + (CUdeviceptr)dof * 4u;
    if (n > 0 && ps < pd + (CUdeviceptr)n * 4u && pd < ps + (CUdeviceptr)n * 4u) {
        RT_MLA_ERR("ERR_INVALID_ARG", "MLA_COPY_I32: source and destination ranges overlap");
        return -1;
    }
    if (!rt_ds_capture(st, a, 1, errcode, errbuf, errsz) || !rt_ds_capture(st, a + 2, 1, errcode, errbuf, errsz)) return -1;
    if (n == 0) return 1;
    if (!st->cu.cuMemcpyDtoDAsync_v2) {
        RT_MLA_ERR("ERR_UNSUPPORTED", "MLA_COPY_I32: cuMemcpyDtoDAsync_v2 unavailable");
        return -1;
    }
    if (st->cu.cuMemcpyDtoDAsync_v2(pd, ps, (size_t)n * 4u, st->cu.stream) != CUDA_SUCCESS) {
        RT_MLA_ERR("ERR_CUDA", "MLA_COPY_I32: device copy failed");
        return -1;
    }
    return 1;
}

/* Returns 1 handled OK, -1 handled error, 0 not an MLA_ verb. */
static int rt_cuda_mla_try_dispatch(RtState *st, const char *verb, char **toks, int ntoks, char *payload,
                                    size_t payload_sz, char *errcode, char *errbuf, size_t errsz) {
    if (strncmp(verb, "MLA_", 4) != 0) return 0;
    payload[0] = '\0';
    int nargs = ntoks - 3;
    char **a = toks + 3;
    if (!rt_st_cuda_ok(st)) {
        RT_MLA_ERR("ERR_UNSUPPORTED", "%s requires a CUDA device", verb);
        return -1;
    }
    if (strcmp(verb, "MLA_PREPARE") == 0) {
        if (nargs != 0) {
            RT_MLA_ERR("ERR_PARSE", "MLA_PREPARE takes no arguments");
            return -1;
        }
        return rt_mx_ensure_module(st, errcode, errbuf, errsz) ? 1 : -1;
    }
    if (strcmp(verb, "MLA_TILED_COUNT") == 0) {
        RtMlaState *mx = rt_mx_state(st, false);
        snprintf(payload, payload_sz, "%llu", (unsigned long long)(mx ? mx->n_tiled_ar : 0ULL));
        return 1;
    }
    static const struct { const char *name; int nargs; int (*fn)(RtState *, char **, char *, char *, size_t); } verbs[] = {
        {"MLA_FP8_KV_WRITE", 13, rt_mx_kv_write}, {"MLA_FP8_ATTN_DECODE", 19, rt_mx_attn},
        {"MLA_FP8_ATTN_DECODE_SIMT", 19, rt_mx_attn_simt}, {"MLA_ATTN_DECODE_TC", 19, rt_mx_attn_tc_bf16},
        {"MLA_KV_GATHER", 7, rt_mx_gather},       {"MLA_PREFILL_ATTN", 13, rt_mx_pf_attn},
        {"MLA_MOE_GU_MMA", 12, rt_mx_moe_gu},     {"MLA_MOE_DN_MMA", 14, rt_mx_moe_dn},
        {"MLA_AR_TILED", 6, rt_mx_ar_tiled},      {"MLA_COPY_I32", 5, rt_mx_copy_i32},
    };
    for (size_t i = 0; i < sizeof(verbs) / sizeof(verbs[0]); ++i) {
        if (strcmp(verb, verbs[i].name) != 0) continue;
        if (nargs != verbs[i].nargs) {
            RT_MLA_ERR("ERR_PARSE", "%s expects %d arguments, got %d", verb, verbs[i].nargs, nargs);
            return -1;
        }
        return verbs[i].fn(st, a, errcode, errbuf, errsz);
    }
    RT_MLA_ERR("ERR_PARSE", "unknown MLA_ verb %s", verb);
    return -1;
}

static void rt_mx_cleanup(RtState *st) {
    RtMlaState *mx = st ? (RtMlaState *)st->mx_state : NULL;
    if (!mx) return;
    if (mx->mod && st->cu.loaded && st->cu.cuModuleUnload && !st->poisoned &&
        !st->cu.is_capturing && !st->cu.capture_stuck) {
        (void)st->cu.cuModuleUnload(mx->mod);
    } else if (mx->mod && (st->cu.is_capturing || st->cu.capture_stuck)) {
        (void)rt_cublas_defer_stuck_handle((void *)mx->mod);
    }
    free(mx);
    st->mx_state = NULL;
}

#endif /* ALIEN_ML_RT_CUDA_MLA_FP8_H */
