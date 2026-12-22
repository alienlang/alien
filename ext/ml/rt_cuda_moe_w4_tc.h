#ifndef ALIEN_ML_RT_CUDA_MOE_W4_TC_H
#define ALIEN_ML_RT_CUDA_MOE_W4_TC_H

/* -------------------------------------------------------------------------
 * Zero-repack tensor-core W4A16 grouped MoE expert kernels (Wave 6 trillion-scale turbo). lib/ml/deepseek_r1_tp8.aln
 * (DeepSeek-V3 / R1 with 256 routed experts, Kimi-K2 with 384) drives them as the opt-in `tcmoe` engine mode for
 * batched decode (B >= 6) and for prefill.
 *
 * The kernels read the existing W4T (L3 layout) expert stacks in place: no repack and no extra device memory. An n8
 * tile of 8 weight rows x 128 K is 32 lanes x 4 u32 words; decoded to bf16 (q - 8), word w of two consecutive n8 tiles
 * is exactly the A fragment of two mma.sync m16n8k16 k-steps. The weights are therefore the M dimension and the tokens
 * routed to an expert the N dimension (8 per n8 tile): a decode step with one to eight tokens per expert issues one
 * mma per 16 weight rows and k-step, instead of padding its tokens to the 16 rows of an M tile (the W6-13 MLA_MOE_*_MMA
 * layout). Every active expert's weights stream from HBM once per token pass.
 *   gate / up  block (64 inter columns, expert, pass phase); 4 warps x (16 gate + 16 up rows); token rows staged in
 *              shared memory 4 K groups (512 columns) per barrier (cp.async, double-buffered); weights one group ahead
 *              in registers; a hot expert's token passes run in up to 8 parallel blocks (skewed routing);
 *              inter[pair] = bf16(silu(gate) * up)
 *   down       (I <= 256) block (512 output rows, expert): the pass's inter rows are staged once, then 4 chunks of
 *              128 rows stream with the next chunk's weights in flight; any I: a K loop over 128 rows per block;
 *              dtmp[pair, d] = weight * down (f32)
 *   reduce     out[t] = bf16(sum over k of dtmp[t * K + k]) in k order, skipping pairs whose expert is outside [0, E)
 * Passes are 8 tokens (decode-shaped, n8) or 32 tokens (prefill-shaped, n32): a call whose experts hold 8 or more
 * pairs on average (T * K >= 8 E) takes the n32 kernels, else the n8 kernels. The kernels also take a token-count
 * class [cmin, cmax) (blocks of experts outside it exit at once); the verbs pass every count, because splitting one
 * call's experts between both shapes measured slower than either shape alone.
 * Very few tokens (B <= 5 decode in the engines) keep the existing split-K W4 GEMV (DS_MOE_GU_W4 + the Q3 direct
 * down kernel): one token per expert leaves nothing for tensor cores to share, and a warp-GEMV variant with 4 K groups
 * in flight per warp measured slower than it.
 * Per 128-wide K group the exact (q - 8) x bf16 products accumulate in f32 and are then scaled by the group scale, the
 * grouping of the Q3 / MLA SIMT kernels.
 *
 * RPC verbs (rt_cuda_mw_try_dispatch). Launch verbs are stream-ordered and CUDA-Graph capturable once DSTC_PREPARE has
 * run. Every slot is dtype-, bounds- and 16-byte-alignment-checked with overflow-checked products, and outputs may not
 * alias inputs or each other.
 *   DSTC_PREPARE                                   loads this module
 *   DSTC_MOE_GU x packed_gu scales_gu ids offs pairs inter T I D E K
 *       groups the T * K (token, expert) pairs by expert (E <= 512; ids outside [0, E) skipped) into offs [E + 1] /
 *       pairs [T * K] and runs the gate / up + SiLU kernels (Q3_MOE_W4_GATE_UP_SILU's contract: x [T, D] bf16,
 *       inter [T * K, I] bf16; I % 64 == 0, D % 128 == 0)
 *   DSTC_MOE_DN inter packed_dn scales_dn ids wts offs pairs dtmp out T D I E K
 *       the down projection of the grouping DSTC_MOE_GU built (dtmp [T * K, D] f32) and the top-k sum into out [T, D]
 *       bf16 (Q3_MOE_W4_DOWN_ACC's grouped contract; D % 128 == 0, I % 128 == 0)
 *   DSTC_ROUTE logits bias ids wts T E ngroup topk_group K norm rscale
 *       DS_ROUTE / KIMI_ROUTE's contract with bit-identical outputs (E <= 512): the top-K is K rounds of a block-wide
 *       (score, lowest index) argmax instead of ranking every candidate against all E (E^2 comparisons per token)
 *   DSTC_COUNT                                     "n8 n32 any sk2" kernel launches so far (tests check the dispatch)
 *
 * Pure-Alien PTX overlay (rt_cuda_moe_w4_tc_ptx.h) is emitted at build time by
 * ext/ml/kernels/emit_ml_ptx.aln from ext/ml/kernels/emit_moe_w4_tc*.aln
 * (9 .visible .entry kernels, PTX 7.0 sm_80; 0 .local, 0 spills, 0 B stack on sm_80/sm_103a).
 * ------------------------------------------------------------------------- */

#include "rt_common.h"

#ifdef ALIEN_ML_HAVE_GENERATED_PTX
#include "rt_cuda_moe_w4_tc_ptx.h"
#endif

enum {
    RT_MW_FN_GROUP,
    RT_MW_FN_GU8,
    RT_MW_FN_GU8_SK2,
    RT_MW_FN_GU32,
    RT_MW_FN_DN8,
    RT_MW_FN_DN32,
    RT_MW_FN_DNANY,
    RT_MW_FN_REDUCE,
    RT_MW_FN_ROUTE,
    RT_MW_FN_COUNT
};

typedef struct {
    CUcontext ctx;
    CUmodule mod;
    CUfunction fn[RT_MW_FN_COUNT];
    uint64_t n_launch[4]; /* n8 / n32 / any-I / sk2 expert kernel launches (DSTC_COUNT) */
} RtMwState;

#define RT_MW_ERR(code, ...) do { strcpy(errcode, code); snprintf(errbuf, errsz, __VA_ARGS__); } while (0)
#define RT_MW_MAX_E 512
#define RT_MW_N32_AVG 8u       /* average pairs per expert from which the 32-token kernels take a call */
#define RT_MW_GU_PHASES 8u     /* most parallel pass phases of the gate / up & down kernels per (block, expert) */
#define RT_MW_DN_IMAX 512u     /* MW_DN_IMAX: the row-streaming down kernels stage up to 512 inter columns */
#define RT_MW_DN8_ROWS 512u    /* rows per block of ds_moe_w4_tc_dn_n8 (MW_DNR_MT 2 x 4 warps x 16 x MW_DNR_R 4) */
#define RT_MW_DN32_ROWS 256u   /* rows per block of ds_moe_w4_tc_dn_n32 (2 x 4 x 16 x 2) */

static RtMwState *rt_mw_state(RtState *st, bool create) {
    RtMwState *mw = st ? (RtMwState *)st->mw_state : NULL;
    if (mw || !create || !st) return mw;
    mw = (RtMwState *)calloc(1, sizeof(*mw));
    if (mw) st->mw_state = mw;
    return mw;
}

/* Loads this module per session; never during capture. */
static bool rt_mw_ensure_module(RtState *st, char *errcode, char *errbuf, size_t errsz) {
    RtMwState *mw = rt_mw_state(st, false);
    if (mw && mw->mod && mw->ctx == st->cu.ctx) return true;
    if (st->cu.is_capturing) {
        RT_MW_ERR("ERR_CAPTURE", "run DSTC_PREPARE before CUDA Graph capture");
        return false;
    }
#ifndef ALIEN_ML_HAVE_GENERATED_PTX
    RT_MW_ERR("ERR_NO_CUDA", "tensor-core W4 MoE built without generated PTX overlay");
    return false;
#else
    mw = rt_mw_state(st, true);
    if (!mw) {
        RT_MW_ERR("ERR_OOM", "tensor-core W4 MoE state allocation failed");
        return false;
    }
    if (mw->mod) {
        if (st->cu.cuModuleUnload && !st->poisoned) (void)st->cu.cuModuleUnload(mw->mod);
        memset(mw, 0, sizeof(*mw));
    }
    static const char *const names[RT_MW_FN_COUNT] = {"ds_moe_w4_tc_group", "ds_moe_w4_tc_gu_n8", "ds_moe_w4_tc_gu_n8_sk2",
                                                      "ds_moe_w4_tc_gu_n32", "ds_moe_w4_tc_dn_n8", "ds_moe_w4_tc_dn_n32",
                                                      "ds_moe_w4_tc_dn_any", "ds_moe_w4_tc_reduce", "ds_moe_w4_tc_route"};
    CUmodule mod = NULL;
    bool ok = st->cu.cuModuleLoadDataEx(&mod, RT_MW_PTX, 0, NULL, NULL) == CUDA_SUCCESS && mod;
    for (int i = 0; ok && i < RT_MW_FN_COUNT; ++i)
        ok = st->cu.cuModuleGetFunction(&mw->fn[i], mod, names[i]) == CUDA_SUCCESS;
    if (!ok) {
        if (mod && st->cu.cuModuleUnload) (void)st->cu.cuModuleUnload(mod);
        memset(mw, 0, sizeof(*mw));
        RT_MW_ERR("ERR_CUDA", "tensor-core W4 MoE module load failed");
        return false;
    }
    mw->ctx = st->cu.ctx;
    mw->mod = mod;
    if (st->cu.cuFuncSetAttribute) {
        (void)st->cu.cuFuncSetAttribute(mw->fn[RT_MW_FN_GU8_SK2], CU_FUNC_ATTRIBUTE_PREFERRED_SHARED_MEMORY_CARVEOUT, 100);
        (void)st->cu.cuFuncSetAttribute(mw->fn[RT_MW_FN_DN32], CU_FUNC_ATTRIBUTE_PREFERRED_SHARED_MEMORY_CARVEOUT, 100);
    }
    return true;
#endif
}

static int rt_mw_launch3(RtState *st, int fn, unsigned gx, unsigned gy, unsigned gz, unsigned bx, void **params,
                         char *errcode, char *errbuf, size_t errsz) {
    RtMwState *mw = rt_mw_state(st, false);
    CUresult r = st->cu.cuLaunchKernel(mw->fn[fn], gx, gy, gz, bx, 1u, 1u, 0u, st->cu.stream, params, NULL);
    if (r != CUDA_SUCCESS) {
        RT_MW_ERR("ERR_CUDA", "tensor-core W4 MoE kernel %d launch failed: %d", fn, (int)r);
        return -1;
    }
    st->cuda_launches++;
    return 1;
}

static int rt_mw_launch(RtState *st, int fn, unsigned gx, unsigned gy, unsigned bx, void **params, char *errcode,
                        char *errbuf, size_t errsz) {
    return rt_mw_launch3(st, fn, gx, gy, 1u, bx, params, errcode, errbuf, errsz);
}

/* Shared validation: dims {T, rows-dim, cols-dim, E, K} of a W4T expert stack (rows x cols per expert), the ids and
 * the grouping buffers (16-byte aligned, u32 / i32). *total = T * K. */
static bool rt_mw_moe_dims(const int *v, uint64_t rows, uint64_t cols, RtSlot *packed, RtSlot *scales, RtSlot *ids,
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

/* True when the 32-token kernels take this call: the experts hold RT_MW_N32_AVG or more pairs on average (prefill
 * chunks); below that (batched decode) the 8-token kernels do. One shape per call: splitting the experts of one call
 * between both kernels by their own token counts measured slower than either alone. */
static bool rt_mw_use_n32(uint32_t T, uint32_t E, uint32_t K) {
    return (uint64_t)T * K >= RT_MW_N32_AVG * (uint64_t)E;
}

/* DSTC_MOE_GU x packed_gu scales_gu ids offs pairs inter T I D E K */
static int rt_mw_moe_gu(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *s[7];
    int v[5];
    static const int lo[5] = {1, 64, 128, 1, 1}, hi[5] = {65535, 1 << 16, 1 << 16, RT_MW_MAX_E, 16};
    if (!rt_ds_slots(st, a, 7, s, NULL) || !rt_ds_ints(a + 7, 5, v, lo, hi) || (v[1] & 63) || (v[2] & 127)) {
        RT_MW_ERR("ERR_INVALID_ARG", "DSTC_MOE_GU expects x packed_gu scales_gu ids offs pairs inter T(<=65535) "
                                     "I(%%64) D(%%128) E(<=512) K(<=16)");
        return -1;
    }
    uint64_t total = 0, nx = 0, ni = 0;
    if (!rt_mw_moe_dims(v, 2u * (uint64_t)v[1], (uint64_t)v[2], s[1], s[2], s[3], s[4], s[5], &total) ||
        !rt_ds_mul3((uint64_t)v[0], (uint64_t)v[2], 1, &nx) || !rt_ds_mul3(total, (uint64_t)v[1], 1, &ni) ||
        !rt_ds_fits(s[0], DT_BF16, nx) || !rt_ds_fits(s[6], DT_BF16, ni)) {
        RT_MW_ERR("ERR_INVALID_ARG", "DSTC_MOE_GU: slot dtype / size / 16-byte alignment mismatch");
        return -1;
    }
    RtSlot *outs[3] = {s[4], s[5], s[6]};
    if (!rt_mx_disjoint(outs, 3, s, 4)) {
        RT_MW_ERR("ERR_INVALID_ARG", "DSTC_MOE_GU: offs / pairs / inter must be distinct and must not alias an input");
        return -1;
    }
    if (!rt_mw_ensure_module(st, errcode, errbuf, errsz) || !rt_ds_capture(st, a, 7, errcode, errbuf, errsz)) return -1;
    CUdeviceptr p[7];
    for (int i = 0; i < 7; ++i) p[i] = s[i]->dev_ptr;
    uint32_t ut = (uint32_t)v[0], ui = (uint32_t)v[1], ud = (uint32_t)v[2], ue = (uint32_t)v[3], uk = (uint32_t)v[4];
    uint32_t utot = (uint32_t)total, c0 = 0u, cmax = 0xffffffffu;
    bool n32 = rt_mw_use_n32(ut, ue, uk);
    void *gparams[] = {&p[3], &p[4], &p[5], &utot, &ue};
    if (rt_mw_launch(st, RT_MW_FN_GROUP, 1u, 1u, 256u, gparams, errcode, errbuf, errsz) < 0) return -1;
    void *pg[] = {&p[0], &p[1], &p[2], &p[4], &p[5], &p[6], &ut, &ui, &ud, &ue, &uk, &c0, &cmax};
    /* Pass phases: an expert holds at most T tokens, so up to ceil(T / pass) passes; they run in parallel blocks (at
     * most RT_MW_GU_PHASES) instead of one after another in one block (hot experts, skewed routing). */
    uint32_t pass = n32 ? 32u : 8u, gz = (ut + pass - 1u) / pass;
    if (gz > RT_MW_GU_PHASES) gz = RT_MW_GU_PHASES;
    bool use_sk2 = (!n32 && (ud & 511u) == 0u && ud >= 2048u && total < (uint64_t)ue);
    int fn_gu = n32 ? RT_MW_FN_GU32 : (use_sk2 ? RT_MW_FN_GU8_SK2 : RT_MW_FN_GU8);
    unsigned gx_gu = use_sk2 ? (ui / 32u) : (ui / 64u);
    int rc = rt_mw_launch3(st, fn_gu, gx_gu, ue, gz, 128u, pg, errcode, errbuf, errsz);
    RtMwState *mw = rt_mw_state(st, false);
    if (rc > 0 && mw) mw->n_launch[n32 ? 1 : (use_sk2 ? 3 : 0)]++;
    return rc;
}

/* DSTC_MOE_DN inter packed_dn scales_dn ids wts offs pairs dtmp out T D I E K */
static int rt_mw_moe_dn(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *s[9];
    int v[5], dv[5];
    static const int lo[5] = {1, 128, 128, 1, 1}, hi[5] = {65535, 1 << 16, 1 << 16, RT_MW_MAX_E, 16};
    if (!rt_ds_slots(st, a, 9, s, NULL) || !rt_ds_ints(a + 9, 5, v, lo, hi) || (v[1] & 127) || (v[2] & 127)) {
        RT_MW_ERR("ERR_INVALID_ARG", "DSTC_MOE_DN expects inter packed_dn scales_dn ids wts offs pairs dtmp out "
                                     "T(<=65535) D(%%128) I(%%128) E(<=512) K(<=16)");
        return -1;
    }
    dv[0] = v[0]; dv[1] = v[2]; dv[2] = v[1]; dv[3] = v[3]; dv[4] = v[4];
    uint64_t total = 0, ni = 0, nd = 0, no = 0;
    if (!rt_mw_moe_dims(dv, (uint64_t)v[1], (uint64_t)v[2], s[1], s[2], s[3], s[5], s[6], &total) ||
        !rt_ds_mul3(total, (uint64_t)v[2], 1, &ni) || !rt_ds_mul3(total, (uint64_t)v[1], 1, &nd) ||
        !rt_ds_mul3((uint64_t)v[0], (uint64_t)v[1], 1, &no) || !rt_ds_fits(s[0], DT_BF16, ni) ||
        !rt_ds_fits(s[4], DT_F32, total) || !rt_ds_fits(s[7], DT_F32, nd) || !rt_ds_fits(s[8], DT_BF16, no)) {
        RT_MW_ERR("ERR_INVALID_ARG", "DSTC_MOE_DN: slot dtype / size / 16-byte alignment mismatch");
        return -1;
    }
    RtSlot *outs[2] = {s[7], s[8]};
    if (!rt_mx_disjoint(outs, 2, s, 7)) {
        RT_MW_ERR("ERR_INVALID_ARG", "DSTC_MOE_DN: dtmp / out must be distinct and must not alias an input");
        return -1;
    }
    if (!rt_mw_ensure_module(st, errcode, errbuf, errsz) || !rt_ds_capture(st, a, 9, errcode, errbuf, errsz)) return -1;
    CUdeviceptr p[9];
    for (int i = 0; i < 9; ++i) p[i] = s[i]->dev_ptr;
    uint32_t ut = (uint32_t)v[0], ud = (uint32_t)v[1], ui = (uint32_t)v[2], ue = (uint32_t)v[3], uk = (uint32_t)v[4];
    uint32_t c0 = 0u, cmax = 0xffffffffu;
    bool n32 = rt_mw_use_n32(ut, ue, uk);
    int bucket = 0;
    if (ui > RT_MW_DN_IMAX) {
        void *pa[] = {&p[0], &p[1], &p[2], &p[4], &p[5], &p[6], &p[7], &ut, &ud, &ui, &ue, &uk, &c0, &cmax};
        if (rt_mw_launch(st, RT_MW_FN_DNANY, ud / 128u, ue, 128u, pa, errcode, errbuf, errsz) < 0) return -1;
        bucket = 2;
    } else {
        void *pd[] = {&p[0], &p[1], &p[2], &p[4], &p[5], &p[6], &p[7], &ut, &ud, &ui, &ue, &uk, &c0, &cmax};
        uint32_t rows = n32 ? RT_MW_DN32_ROWS : RT_MW_DN8_ROWS;
        uint32_t pass = n32 ? 32u : 8u, gz = (ut + pass - 1u) / pass;
        if (gz > RT_MW_GU_PHASES) gz = RT_MW_GU_PHASES;
        if (rt_mw_launch3(st, n32 ? RT_MW_FN_DN32 : RT_MW_FN_DN8, (ud + rows - 1u) / rows, ue, gz, 128u, pd, errcode,
                          errbuf, errsz) < 0)
            return -1;
        bucket = n32 ? 1 : 0;
    }
    void *rparams[] = {&p[7], &p[3], &p[8], &ut, &ud, &ue, &uk};
    int rc = rt_mw_launch(st, RT_MW_FN_REDUCE, (ud / 4u + 255u) / 256u, ut, 256u, rparams, errcode, errbuf, errsz);
    RtMwState *mw = rt_mw_state(st, false);
    if (rc > 0 && mw) mw->n_launch[bucket]++;
    return rc;
}

/* DSTC_ROUTE logits bias ids wts T E ngroup topk_group K norm rscale: DS_ROUTE / KIMI_ROUTE's contract and outputs
 * (bit-identical) for E <= 512 with a K-round block argmax instead of the E^2 ranking. */
static int rt_mw_route(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *s[4];
    int d[6];
    static const int lo[6] = {1, 2, 1, 1, 1, 0}, hi[6] = {1 << 24, RT_MW_MAX_E, 64, 64, 16, 1};
    double rs = 0;
    if (!rt_ds_slots(st, a, 4, s, NULL) || !rt_ds_ints(a + 4, 6, d, lo, hi) || !rt_ds_parse_f64(a[10], &rs) ||
        !(rs > 0.0) || rs > 1e6 || d[1] % d[2] != 0 || d[1] / d[2] < 2 || d[3] > d[2] || d[4] > d[3] * (d[1] / d[2])) {
        RT_MW_ERR("ERR_INVALID_ARG", "DSTC_ROUTE expects logits bias ids wts T E(<=512) ngroup(|E, E/ngroup>=2) "
                                     "topk_group(<=ngroup) K(<=16, <=topk_group*E/ngroup) norm(0|1) rscale>0");
        return -1;
    }
    uint64_t T = (uint64_t)d[0], E = (uint64_t)d[1], K = (uint64_t)d[4], te = 0, tk = 0;
    if (!rt_ds_mul3(T, E, 1, &te) || !rt_ds_mul3(T, K, 1, &tk) || !rt_ds_fits(s[0], DT_F32, te) ||
        !rt_ds_fits(s[1], DT_F32, E) || !rt_ds_fits(s[2], DT_I32, tk) || !rt_ds_fits(s[3], DT_F32, tk)) {
        RT_MW_ERR("ERR_INVALID_ARG", "DSTC_ROUTE: f32 logits[T*E] bias[E], i32 ids / f32 wts [T*K] required");
        return -1;
    }
    RtSlot *outs[2] = {s[2], s[3]};
    if (!rt_mx_disjoint(outs, 2, s, 2)) {
        RT_MW_ERR("ERR_INVALID_ARG", "DSTC_ROUTE: ids / wts must be distinct and must not alias an input");
        return -1;
    }
    if (!rt_mw_ensure_module(st, errcode, errbuf, errsz) || !rt_ds_capture(st, a, 4, errcode, errbuf, errsz)) return -1;
    CUdeviceptr p0 = s[0]->dev_ptr, p1 = s[1]->dev_ptr, p2 = s[2]->dev_ptr, p3 = s[3]->dev_ptr;
    uint32_t uE = (uint32_t)E, ug = (uint32_t)d[2], utg = (uint32_t)d[3], uK = (uint32_t)K, un = (uint32_t)d[5];
    float frs = (float)rs;
    void *params[] = {&p0, &p1, &p2, &p3, &uE, &ug, &utg, &uK, &un, &frs};
    return rt_mw_launch(st, RT_MW_FN_ROUTE, (unsigned)T, 1u, 512u, params, errcode, errbuf, errsz);
}

/* Returns 1 handled OK, -1 handled error, 0 not a DSTC_ verb. */
static int rt_cuda_mw_try_dispatch(RtState *st, const char *verb, char **toks, int ntoks, char *payload,
                                   size_t payload_sz, char *errcode, char *errbuf, size_t errsz) {
    if (strncmp(verb, "DSTC_", 5) != 0) return 0;
    payload[0] = '\0';
    int nargs = ntoks - 3;
    char **a = toks + 3;
    if (!rt_st_cuda_ok(st)) {
        RT_MW_ERR("ERR_UNSUPPORTED", "%s requires a CUDA device", verb);
        return -1;
    }
    if (strcmp(verb, "DSTC_PREPARE") == 0 || strcmp(verb, "DSTC_COUNT") == 0) {
        if (nargs != 0) {
            RT_MW_ERR("ERR_PARSE", "%s takes no arguments", verb);
            return -1;
        }
        if (verb[5] == 'P') return rt_mw_ensure_module(st, errcode, errbuf, errsz) ? 1 : -1;
        RtMwState *mw = rt_mw_state(st, false);
        snprintf(payload, payload_sz, "%llu %llu %llu %llu",
                 (unsigned long long)(mw ? mw->n_launch[0] : 0ULL),
                 (unsigned long long)(mw ? mw->n_launch[1] : 0ULL),
                 (unsigned long long)(mw ? mw->n_launch[2] : 0ULL),
                 (unsigned long long)(mw ? mw->n_launch[3] : 0ULL));
        return 1;
    }
    static const struct { const char *name; int nargs; int (*fn)(RtState *, char **, char *, char *, size_t); } verbs[] = {
        {"DSTC_MOE_GU", 12, rt_mw_moe_gu},
        {"DSTC_MOE_DN", 14, rt_mw_moe_dn},
        {"DSTC_ROUTE", 11, rt_mw_route},
    };
    for (size_t i = 0; i < sizeof(verbs) / sizeof(verbs[0]); ++i) {
        if (strcmp(verb, verbs[i].name) != 0) continue;
        if (nargs != verbs[i].nargs) {
            RT_MW_ERR("ERR_PARSE", "%s expects %d arguments, got %d", verb, verbs[i].nargs, nargs);
            return -1;
        }
        return verbs[i].fn(st, a, errcode, errbuf, errsz);
    }
    RT_MW_ERR("ERR_PARSE", "unknown DSTC_ verb %s", verb);
    return -1;
}

static void rt_mw_cleanup(RtState *st) {
    RtMwState *mw = st ? (RtMwState *)st->mw_state : NULL;
    if (!mw) return;
    if (mw->mod && st->cu.loaded && st->cu.cuModuleUnload && !st->poisoned &&
        !st->cu.is_capturing && !st->cu.capture_stuck) {
        (void)st->cu.cuModuleUnload(mw->mod);
    } else if (mw->mod && (st->cu.is_capturing || st->cu.capture_stuck)) {
        (void)rt_cublas_defer_stuck_handle((void *)mw->mod);
    }
    free(mw);
    st->mw_state = NULL;
}

#endif /* ALIEN_ML_RT_CUDA_MOE_W4_TC_H */
