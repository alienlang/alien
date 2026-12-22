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

#if defined(ALIEN_ML_HAVE_GENERATED_PTX) && !defined(ALIEN_ML_HAVE_W4E_LEAVES)
#error                                                                                                                 \
    "rt_cuda_mla_fp8.h: ALIEN_ML_HAVE_GENERATED_PTX requires -DALIEN_ML_HAVE_W4E_LEAVES and W4E freestanding leaf objects"
#endif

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
    uint64_t n_tiled_ar;
    bool tc_ok;
} RtMlaState;

#define RT_MLA_ERR(code, ...)                                                                                          \
    do {                                                                                                               \
        strcpy(errcode, code);                                                                                         \
        snprintf(errbuf, errsz, __VA_ARGS__);                                                                          \
    } while (0)
#define RT_MX_TC_SMEM 102848u

/* TC_SMEM of mla_tc_attn */
static RtMlaState *rt_mx_state(RtState *st, bool create) {
    RtMlaState *mx = st ? (RtMlaState *)st->mx_state : NULL;
    if (mx || !create || !st)
        return mx;
    mx = (RtMlaState *)calloc(1, sizeof(*mx));
    if (mx)
        st->mx_state = mx;
    return mx;
}

/* Loads this module (and the DeepSeek module whose split combine MLA_FP8_ATTN_DECODE reuses); never during capture. */
static bool rt_mx_ensure_module(RtState *st, char *errcode, char *errbuf, size_t errsz) {
    RtMlaState *mx = rt_mx_state(st, false);
    if (mx && mx->mod)
        return true;
    if (st->cu.is_capturing) {
        RT_MLA_ERR("ERR_CAPTURE", "run MLA_PREPARE before CUDA Graph capture");
        return false;
    }
#ifndef ALIEN_ML_HAVE_GENERATED_PTX
    RT_MLA_ERR("ERR_NO_CUDA", "mla_fp8 built without generated PTX overlay");
    return false;
#else
    if (!rt_ds_ensure_module(st, errcode, errbuf, errsz))
        return false;
    mx = rt_mx_state(st, true);
    if (!mx) {
        RT_MLA_ERR("ERR_OOM", "MLA state allocation failed");
        return false;
    }
    static const char *const names[RT_MX_FN_COUNT] = {
        "mla8_prep",      "mla8_attn16",    "mla8_attn8",    "mla_kv_gather",  "mla_pf_attn",
        "mla_moe_gu_mma", "mla_moe_dn_mma", "mla_moe_group", "mla_moe_reduce", "mla_tc_attn"};
    CUmodule mod = NULL;
    bool ok = st->cu.cuModuleLoadDataEx(&mod, RT_MLA_PTX, 0, NULL, NULL) == CUDA_SUCCESS && mod;
    for (int i = 0; ok && i < RT_MX_FN_COUNT; ++i)
        ok = st->cu.cuModuleGetFunction(&mx->fn[i], mod, names[i]) == CUDA_SUCCESS;
    if (!ok) {
        if (mod && st->cu.cuModuleUnload)
            (void)st->cu.cuModuleUnload(mod);
        memset(mx, 0, sizeof(*mx));
        RT_MLA_ERR("ERR_CUDA", "MLA FP8 / prefill module load failed");
        return false;
    }
    typedef CUresult (*RtMxSetAttrFn)(CUfunction, int, int);
    RtMxSetAttrFn set_attr = NULL;
    if (st->cu.dl_handle) {
        void *sym = dlsym(st->cu.dl_handle, "cuFuncSetAttribute");
        memcpy(&set_attr, &sym, sizeof(set_attr));
    }
    mx->tc_ok = set_attr && set_attr(mx->fn[RT_MX_FN_TC_ATTN], 8, (int)RT_MX_TC_SMEM) == CUDA_SUCCESS;
    mx->mod = mod;
    return true;
#endif
}

#ifdef ALIEN_ML_HAVE_W4E_LEAVES
typedef struct {
    uint64_t dev_ptr;
    int64_t numel;
    uint64_t nbytes, alloc_bytes;
    uint32_t dtype, flags;
} RtMxW4eSlot;
typedef struct {
    int64_t op, flags, d[10];
} RtMxW4eReq;
typedef struct {
    uint64_t v[8];
} RtMxW4ePlan;

_Static_assert(sizeof(RtMxW4eSlot) == 40u && offsetof(RtMxW4eSlot, dtype) == 32u && offsetof(RtMxW4eSlot, flags) == 36u,
               "MLA W4eCSlot ABI pin");
_Static_assert(sizeof(RtMxW4eReq) == 96u && offsetof(RtMxW4eReq, d) == 16u, "MLA CudaOpReq ABI pin");
_Static_assert(sizeof(RtMxW4ePlan) == 64u, "MLA CudaOpPlan ABI pin");

extern int64_t w4e_as_mla_plan_op(const uint8_t *req, int64_t rlen, const uint8_t *slots, int64_t slen, uint8_t *out,
                                  int64_t olen);

static bool rt_mx_plan(int64_t op, const int64_t *dims, int nd, RtSlot *const *sl, int nsl, RtMxW4ePlan *po,
                       const char *what, char *errcode, char *errbuf, size_t errsz) {
    RtMxW4eSlot ds[11];
    memset(ds, 0, sizeof(ds));
    for (int i = 0; i < nsl; ++i)
        if (sl[i]) {
            ds[i] =
                (RtMxW4eSlot){(uint64_t)sl[i]->dev_ptr,     sl[i]->numel,           (uint64_t)sl[i]->nbytes,
                              (uint64_t)sl[i]->alloc_bytes, (uint32_t)sl[i]->dtype, 1u | (sl[i]->is_cuda ? 2u : 0u)};
        }
    RtMxW4eReq req = {op, 0, {0}};
    for (int i = 0; i < nd && i < 10; ++i)
        req.d[i] = dims[i];
    memset(po, 0, sizeof(*po));
    int64_t rc = w4e_as_mla_plan_op((const uint8_t *)&req, (int64_t)sizeof(req), (const uint8_t *)ds,
                                    (int64_t)sizeof(ds), (uint8_t *)po, (int64_t)sizeof(*po));
    if (rc == 0)
        return true;
    RT_MLA_ERR("ERR_INVALID_ARG", "%s: invalid dims, slot dtype/size/alignment, or output aliasing", what);
    return false;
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

static bool rt_mx_parse_i64s(char **a, int n, int64_t *v) {
    for (int i = 0; i < n; ++i)
        if (!rt_parse_i64(a[i], &v[i]))
            return false;
    return true;
}

/* MLA_FP8_KV_WRITE qkva qnw kvnw cos sin pos slots qa_out cache T rq P eps: DS_MLA_PREP's contract with an FP8 latent
 * cache region (u8, nslots * 644 bytes: codes [nslots, 512] | f32 scales [nslots] | bf16 k_pe [nslots, 64]). */
static int rt_mx_kv_write(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *s[9];
    int64_t v[3];
    double eps = 0;
    RtMxW4ePlan po;
    if (!rt_ds_slots(st, a, 9, s, NULL) || !rt_mx_parse_i64s(a + 9, 3, v) || !rt_ds_parse_f64(a[12], &eps) ||
        !(eps > 0.0) || !(eps < 1.0)) {
        RT_MLA_ERR("ERR_INVALID_ARG", "MLA_FP8_KV_WRITE bad args");
        return -1;
    }
    if (!rt_mx_plan(0, v, 3, s, 9, &po, "MLA_FP8_KV_WRITE", errcode, errbuf, errsz))
        return -1;
    if (!rt_mx_ensure_module(st, errcode, errbuf, errsz) || !rt_ds_capture(st, a, 9, errcode, errbuf, errsz))
        return -1;
    CUdeviceptr p[9];
    for (int i = 0; i < 9; ++i)
        p[i] = s[i]->dev_ptr;
    uint32_t urq = (uint32_t)v[1], up = (uint32_t)v[2], uns = (uint32_t)po.v[1];
    float feps = (float)eps;
    void *params[] = {&p[0], &p[1], &p[2], &p[3], &p[4], &p[5], &p[6], &p[7], &p[8], &urq, &up, &uns, &feps};
    return rt_mla_launch(st, RT_MX_FN_PREP8, (unsigned)po.v[0], 1u, 1u, 256u, params, errcode, errbuf, errsz);
}

/* Absorbed MLA decode attention over a paged latent cache (DS_MLA_ATTN's contract: qlat q cos sin cache bt rowseq rowlen
 * part_o|0 part_ml|0 out T H mbps nseq P chunk nsplit scale). mode 0: MLA_FP8_ATTN_DECODE_SIMT (FP8 cache, SIMT
 * kernels: 8-head groups when H <= 8, else 16), 1: MLA_FP8_ATTN_DECODE (FP8 cache, tensor cores), 2:
 * MLA_ATTN_DECODE_TC (bf16 [nslots, 576] cache, tensor cores). */
static int rt_mx_attn_mode(RtState *st, char **a, int mode, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *s[11];
    int64_t d[7];
    double scale = 0;
    RtMxW4ePlan po;
    static const bool opt[11] = {false, false, false, false, false, false, false, false, true, true, false};
    if (!rt_ds_slots(st, a, 11, s, opt) || !rt_mx_parse_i64s(a + 11, 7, d) || !rt_ds_parse_f64(a[18], &scale) ||
        !(scale > 0.0)) {
        RT_MLA_ERR("ERR_INVALID_ARG", "MLA decode attention bad args");
        return -1;
    }
    int64_t op = (mode == 0) ? 2 : ((mode == 1) ? 1 : 3);
    if (!rt_mx_plan(op, d, 7, s, 11, &po, "MLA decode attention", errcode, errbuf, errsz))
        return -1;
    if (!rt_mx_ensure_module(st, errcode, errbuf, errsz) || !rt_ds_capture(st, a, 11, errcode, errbuf, errsz))
        return -1;
    RtMlaState *mx = rt_mx_state(st, false);
    if (mode != 0 && (!mx || !mx->tc_ok)) {
        RT_MLA_ERR("ERR_UNSUPPORTED", "MLA tensor-core decode attention needs %u B dynamic smem", RT_MX_TC_SMEM);
        return -1;
    }
    CUdeviceptr p[11];
    for (int i = 0; i < 11; ++i)
        p[i] = s[i] ? s[i]->dev_ptr : 0;
    uint32_t uH = (uint32_t)d[1], umb = (uint32_t)d[2], uns = (uint32_t)d[3], usl = (uint32_t)po.v[3],
             uP = (uint32_t)d[4];
    uint32_t uch = (uint32_t)d[5], fmt = mode == 2 ? 0u : 1u, usp = (uint32_t)d[6];
    float sl2 = (float)(scale * 1.4426950408889634);
    void *params[] = {&p[0],  &p[1], &p[2], &p[3], &p[4], &p[5], &p[6], &p[7], &p[8], &p[9],
                      &p[10], &uH,   &umb,  &uns,  &usl,  &uP,   &uch,  &sl2,  &fmt};
    int fn = mode != 0 ? RT_MX_FN_TC_ATTN : (d[1] <= 8 ? RT_MX_FN_ATTN8 : RT_MX_FN_ATTN16);
    if (rt_mla_launch(st, fn, (unsigned)po.v[0], (unsigned)po.v[1], (unsigned)po.v[2], 256u, params, errcode, errbuf,
                      errsz) < 0)
        return -1;
    if (d[6] <= 1)
        return 1;
    void *cparams[] = {&p[8], &p[9], &p[10], &uH, &usp};
    return rt_ds_launch(st, RT_DS_FN_COMBINE, (unsigned)d[0], uH, 1u, 128u, cparams, errcode, errbuf, errsz);
}

static int rt_mx_attn(RtState *st, char **a, char *e, char *b, size_t z) {
    return rt_mx_attn_mode(st, a, 1, e, b, z);
}
static int rt_mx_attn_simt(RtState *st, char **a, char *e, char *b, size_t z) {
    return rt_mx_attn_mode(st, a, 0, e, b, z);
}
static int rt_mx_attn_tc_bf16(RtState *st, char **a, char *e, char *b, size_t z) {
    return rt_mx_attn_mode(st, a, 2, e, b, z);
}

/* MLA_KV_GATHER cache fmt bt nbt npos ckv kpe: positions [0, npos) of the sequence whose block table row is bt (nbt
 * i32 entries, 16-token blocks) from a paged latent cache (fmt 0: bf16 [nslots, 576]; fmt 1: FP8 region) into bf16
 * ckv [npos, 512] and kpe [npos, 64] (FP8 decodes exactly). */
static int rt_mx_gather(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *sl[4] = {NULL};
    int64_t d[3];
    RtMxW4ePlan po;
    if (!rt_l3_slot(st, a[0], false, &sl[0]) || !rt_parse_i64(a[1], &d[0]) || !rt_l3_slot(st, a[2], false, &sl[1]) ||
        !rt_parse_i64(a[3], &d[1]) || !rt_parse_i64(a[4], &d[2]) || !rt_l3_slot(st, a[5], false, &sl[2]) ||
        !rt_l3_slot(st, a[6], false, &sl[3])) {
        RT_MLA_ERR("ERR_INVALID_ARG", "MLA_KV_GATHER bad args");
        return -1;
    }
    if (!rt_mx_plan(4, d, 3, sl, 4, &po, "MLA_KV_GATHER", errcode, errbuf, errsz))
        return -1;
    if (!rt_mx_ensure_module(st, errcode, errbuf, errsz) || !rt_ds_capture(st, a + 5, 2, errcode, errbuf, errsz) ||
        !rt_ds_capture(st, a, 1, errcode, errbuf, errsz) || !rt_ds_capture(st, a + 2, 1, errcode, errbuf, errsz))
        return -1;
    CUdeviceptr pc = sl[0]->dev_ptr, pb = sl[1]->dev_ptr, pk = sl[2]->dev_ptr, pp = sl[3]->dev_ptr;
    uint32_t fmt = (uint32_t)d[0], unbt = (uint32_t)d[1], uns = (uint32_t)po.v[1];
    void *params[] = {&pc, &fmt, &pb, &unbt, &uns, &pk, &pp};
    return rt_mla_launch(st, RT_MX_FN_GATHER, (unsigned)po.v[0], 1u, 1u, 64u, params, errcode, errbuf, errsz);
}

/* MLA_PREFILL_ATTN q kn vn kpe cos sin out T H npos p0 P scale: causal attention of query rows t (position p0 + t)
 * over keys [0, min(npos, p0 + t + 1)) on materialized per-head keys / values (see mla_pf_attn). */
static int rt_mx_pf_attn(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *s[7];
    int64_t d[5];
    double scale = 0;
    RtMxW4ePlan po;
    if (!rt_ds_slots(st, a, 7, s, NULL) || !rt_mx_parse_i64s(a + 7, 5, d) || !rt_ds_parse_f64(a[12], &scale) ||
        !(scale > 0.0)) {
        RT_MLA_ERR("ERR_INVALID_ARG", "MLA_PREFILL_ATTN bad args");
        return -1;
    }
    if (!rt_mx_plan(5, d, 5, s, 7, &po, "MLA_PREFILL_ATTN", errcode, errbuf, errsz))
        return -1;
    if (!rt_mx_ensure_module(st, errcode, errbuf, errsz) || !rt_ds_capture(st, a, 7, errcode, errbuf, errsz))
        return -1;
    CUdeviceptr p[7];
    for (int i = 0; i < 7; ++i)
        p[i] = s[i]->dev_ptr;
    uint32_t uT = (uint32_t)d[0], uH = (uint32_t)d[1], un = (uint32_t)d[2], up0 = (uint32_t)d[3], uP = (uint32_t)d[4];
    float c2 = (float)(scale * 1.4426950408889634);
    void *params[] = {&p[0], &p[1], &p[2], &p[3], &p[4], &p[5], &p[6], &uT, &uH, &un, &up0, &uP, &c2};
    return rt_mla_launch(st, RT_MX_FN_PF_ATTN, (unsigned)po.v[0], (unsigned)po.v[1], 1u, 128u, params, errcode, errbuf,
                         errsz);
}

/* MLA_MOE_GU_MMA x packed_gu scales_gu ids offs pairs inter T I D E K: groups the T * K (token, expert) pairs by
 * expert (E <= 512; ids outside [0, E) are skipped) and runs the tensor-core gate / up + SiLU (Q3's grouped contract:
 * inter [T * K, I] bf16, I % 32 == 0, D % 128 == 0). */
static int rt_mx_moe_gu(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *s[7];
    int64_t v[5];
    RtMxW4ePlan po;
    if (!rt_ds_slots(st, a, 7, s, NULL) || !rt_mx_parse_i64s(a + 7, 5, v)) {
        RT_MLA_ERR("ERR_INVALID_ARG", "MLA_MOE_GU_MMA bad args");
        return -1;
    }
    if (!rt_mx_plan(6, v, 5, s, 7, &po, "MLA_MOE_GU_MMA", errcode, errbuf, errsz))
        return -1;
    if (!rt_mx_ensure_module(st, errcode, errbuf, errsz) || !rt_ds_capture(st, a, 7, errcode, errbuf, errsz))
        return -1;
    CUdeviceptr p[7];
    for (int i = 0; i < 7; ++i)
        p[i] = s[i]->dev_ptr;
    uint32_t ut = (uint32_t)v[0], ui = (uint32_t)v[1], ud = (uint32_t)v[2], ue = (uint32_t)v[3], uk = (uint32_t)v[4],
             utot = (uint32_t)po.v[2];
    void *gparams[] = {&p[3], &p[4], &p[5], &utot, &ue};
    if (rt_mla_launch(st, RT_MX_FN_MOE_GROUP, 1u, 1u, 1u, 512u, gparams, errcode, errbuf, errsz) < 0)
        return -1;
    void *params[] = {&p[0], &p[1], &p[2], &p[4], &p[5], &p[6], &ut, &ui, &ud, &ue, &uk};
    return rt_mla_launch(st, RT_MX_FN_MOE_GU, (unsigned)po.v[0], (unsigned)po.v[1], 1u, 128u, params, errcode, errbuf,
                         errsz);
}

/* MLA_MOE_DN_MMA inter packed_dn scales_dn ids wts offs pairs dtmp out T D I E K: tensor-core down projection of the
 * grouping MLA_MOE_GU_MMA built (dtmp [T * K, D] f32 = weight * down), then out [T, D] = bf16(sum over the K pairs)
 * (Q3_MOE_W4_DOWN_ACC's grouped contract; D % 64 == 0, I % 128 == 0). */
static int rt_mx_moe_dn(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *s[9];
    int64_t v[5];
    RtMxW4ePlan po;
    if (!rt_ds_slots(st, a, 9, s, NULL) || !rt_mx_parse_i64s(a + 9, 5, v)) {
        RT_MLA_ERR("ERR_INVALID_ARG", "MLA_MOE_DN_MMA bad args");
        return -1;
    }
    if (!rt_mx_plan(7, v, 5, s, 9, &po, "MLA_MOE_DN_MMA", errcode, errbuf, errsz))
        return -1;
    if (!rt_mx_ensure_module(st, errcode, errbuf, errsz) || !rt_ds_capture(st, a, 9, errcode, errbuf, errsz))
        return -1;
    CUdeviceptr p[9];
    for (int i = 0; i < 9; ++i)
        p[i] = s[i]->dev_ptr;
    uint32_t ut = (uint32_t)v[0], ud = (uint32_t)v[1], ui = (uint32_t)v[2], ue = (uint32_t)v[3], uk = (uint32_t)v[4];
    void *params[] = {&p[0], &p[1], &p[2], &p[4], &p[5], &p[6], &p[7], &ut, &ud, &ui, &ue, &uk};
    if (rt_mla_launch(st, RT_MX_FN_MOE_DN, (unsigned)po.v[0], (unsigned)po.v[1], 1u, 128u, params, errcode, errbuf,
                      errsz) < 0)
        return -1;
    void *rparams[] = {&p[7], &p[8], &ut, &ud, &uk};
    return rt_mla_launch(st, RT_MX_FN_MOE_REDUCE, (unsigned)po.v[2], ut, 1u, 256u, rparams, errcode, errbuf, errsz);
}

/* MLA_AR_TILED pg seq src dst numel tile: inside a CUDA Graph capture only, sums bf16 / f32 src [numel] over group pg
 * into dst as ceil(numel / tile) captured all-reduces of at most `tile` elements (each one tile of the host one-shot /
 * two-shot transport when it fits the agreed threshold, else NCCL). Tile i is recorded with seq * 4096 + i, so every
 * rank must capture the same tiling. tile * elem_size must be a multiple of 16 bytes and at most 1 MiB; src and dst
 * must be distinct, non-overlapping slots of the same dtype. */
static int rt_mx_ar_tiled(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    int pg = 0;
    int64_t seq = 0, d[2];
    RtSlot *sl[2] = {NULL};
    RtMxW4ePlan po;
    if (!rt_parse_int(a[0], &pg) || !rt_parse_i64(a[1], &seq) || seq < 0 || seq > ((int64_t)1 << 40) ||
        !rt_l3_slot(st, a[2], false, &sl[0]) || !rt_l3_slot(st, a[3], false, &sl[1]) ||
        !rt_mx_parse_i64s(a + 4, 2, d)) {
        RT_MLA_ERR("ERR_INVALID_ARG", "MLA_AR_TILED expects pg seq(0..2^40) src dst numel tile");
        return -1;
    }
    if (!st->cu.is_capturing) {
        RT_MLA_ERR("ERR_CAPTURE", "MLA_AR_TILED is only valid inside CUDA Graph capture");
        return -1;
    }
    if (!rt_mx_plan(8, d, 2, sl, 2, &po, "MLA_AR_TILED", errcode, errbuf, errsz))
        return -1;
    if (!rt_ds_capture(st, a + 2, 2, errcode, errbuf, errsz))
        return -1;
    uint64_t numel = (uint64_t)d[0], tile = (uint64_t)d[1], tiles = po.v[0], esz = po.v[1];
    for (uint64_t i = 0; i < tiles; ++i) {
        uint64_t off = i * tile, n = numel - off < tile ? numel - off : tile;
        if (!rt_dist_graph_capture_allreduce_ptr(st, pg, seq * 4096 + (int64_t)i, 0, sl[0]->dev_ptr + off * esz,
                                                 sl[1]->dev_ptr + off * esz, (int64_t)n, sl[0]->dtype, errcode, errbuf,
                                                 errsz))
            return -1;
        RtMlaState *mx = rt_mx_state(st, true);
        if (mx)
            mx->n_tiled_ar++;
    }
    return 1;
}

/* MLA_COPY_I32 src src_off dst dst_off n: stream-ordered copy of n i32 elements src[src_off..) -> dst[dst_off..)
 * (bounds-checked; the two ranges must not overlap). Used to scatter per-chunk routing records. */
static int rt_mx_copy_i32(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *sl[2] = {NULL};
    int64_t d[3];
    RtMxW4ePlan po;
    if (!rt_l3_slot(st, a[0], false, &sl[0]) || !rt_parse_i64(a[1], &d[0]) || !rt_l3_slot(st, a[2], false, &sl[1]) ||
        !rt_parse_i64(a[3], &d[1]) || !rt_parse_i64(a[4], &d[2])) {
        RT_MLA_ERR("ERR_INVALID_ARG", "MLA_COPY_I32 bad args");
        return -1;
    }
    if (!rt_mx_plan(9, d, 3, sl, 2, &po, "MLA_COPY_I32", errcode, errbuf, errsz))
        return -1;
    if (!rt_ds_capture(st, a, 1, errcode, errbuf, errsz) || !rt_ds_capture(st, a + 2, 1, errcode, errbuf, errsz))
        return -1;
    if (d[2] == 0)
        return 1;
    if (!st->cu.cuMemcpyDtoDAsync_v2) {
        RT_MLA_ERR("ERR_UNSUPPORTED", "MLA_COPY_I32: cuMemcpyDtoDAsync_v2 unavailable");
        return -1;
    }
    if (st->cu.cuMemcpyDtoDAsync_v2((CUdeviceptr)po.v[1], (CUdeviceptr)po.v[0], (size_t)po.v[2], st->cu.stream) !=
        CUDA_SUCCESS) {
        RT_MLA_ERR("ERR_CUDA", "MLA_COPY_I32: device copy failed");
        return -1;
    }
    return 1;
}
#endif

/* Returns 1 handled OK, -1 handled error, 0 not an MLA_ verb. */
static int rt_cuda_mla_try_dispatch(RtState *st, const char *verb, char **toks, int ntoks, char *payload,
                                    size_t payload_sz, char *errcode, char *errbuf, size_t errsz) {
    if (strncmp(verb, "MLA_", 4) != 0)
        return 0;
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
#ifndef ALIEN_ML_HAVE_W4E_LEAVES
    (void)a;
    RT_MLA_ERR("ERR_NO_CUDA", "%s requires generated PTX and ALIEN_ML_HAVE_W4E_LEAVES", verb);
    return -1;
#else
    static const struct {
        const char *name;
        int nargs;
        int (*fn)(RtState *, char **, char *, char *, size_t);
    } verbs[] = {
        {"MLA_FP8_KV_WRITE", 13, rt_mx_kv_write},
        {"MLA_FP8_ATTN_DECODE", 19, rt_mx_attn},
        {"MLA_FP8_ATTN_DECODE_SIMT", 19, rt_mx_attn_simt},
        {"MLA_ATTN_DECODE_TC", 19, rt_mx_attn_tc_bf16},
        {"MLA_KV_GATHER", 7, rt_mx_gather},
        {"MLA_PREFILL_ATTN", 13, rt_mx_pf_attn},
        {"MLA_MOE_GU_MMA", 12, rt_mx_moe_gu},
        {"MLA_MOE_DN_MMA", 14, rt_mx_moe_dn},
        {"MLA_AR_TILED", 6, rt_mx_ar_tiled},
        {"MLA_COPY_I32", 5, rt_mx_copy_i32},
    };
    for (size_t i = 0; i < sizeof(verbs) / sizeof(verbs[0]); ++i) {
        if (strcmp(verb, verbs[i].name) != 0)
            continue;
        if (nargs != verbs[i].nargs) {
            RT_MLA_ERR("ERR_PARSE", "%s expects %d args, got %d", verb, verbs[i].nargs, nargs);
            return -1;
        }
        return verbs[i].fn(st, a, errcode, errbuf, errsz);
    }
    RT_MLA_ERR("ERR_PARSE", "unknown MLA_ verb %s", verb);
    return -1;
#endif
}

static void rt_mx_cleanup(RtState *st) {
    RtMlaState *mx = st ? (RtMlaState *)st->mx_state : NULL;
    if (!mx)
        return;
    if (mx->mod && st->cu.loaded && st->cu.cuModuleUnload && !st->poisoned && !st->cu.is_capturing &&
        !st->cu.capture_stuck)
        (void)st->cu.cuModuleUnload(mx->mod);
    else if (mx->mod && (st->cu.is_capturing || st->cu.capture_stuck))
        (void)rt_cublas_defer_stuck_handle((void *)mx->mod);
    free(mx);
    st->mx_state = NULL;
}

#endif /* ALIEN_ML_RT_CUDA_MLA_FP8_H */
