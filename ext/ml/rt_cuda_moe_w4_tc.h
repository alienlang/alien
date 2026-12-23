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
 * Validation, alignment, disjointness, and launch planning: ext/ml/kernels/w5a_cuda_plan_leaves.aln.
 * ------------------------------------------------------------------------- */

#ifndef ALIEN_ML_HAVE_W5A_LEAVES
#error "ext/ml/rt_cuda_moe_w4_tc.h requires -DALIEN_ML_HAVE_W5A_LEAVES + w5a_cuda_plan_leaves.o"
#endif
#ifndef ALIEN_ML_HAVE_C8D2B_LEAVES
#error "ext/ml/rt_cuda_moe_w4_tc.h requires -DALIEN_ML_HAVE_C8D2B_LEAVES + rt_c8d2b_moe_leaves.o"
#endif

#include <stddef.h>
#include <stdint.h>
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

typedef struct {
    int64_t kind, d0, d1, d2, d3, d4, d5, f64_bits;
} W5aMwReq;
typedef struct {
    int64_t fn_idx, gx, gy, gz, rgx, bucket, total, pad0;
} W5aMwOut;
_Static_assert(sizeof(W5aMwReq) == 64 && offsetof(W5aMwReq, f64_bits) == 56 &&
               sizeof(W5aMwOut) == 64 && offsetof(W5aMwOut, total) == 48, "W5aMw ABI");
_Static_assert(DT_F32 == 0 && DT_I32 == 2 && DT_U32 == 3 && DT_BF16 == 8 &&
               RT_MW_FN_GU8 == 1 && RT_MW_FN_GU8_SK2 == 2 && RT_MW_FN_GU32 == 3 &&
               RT_MW_FN_DN8 == 4 && RT_MW_FN_DN32 == 5 && RT_MW_FN_DNANY == 6, "W5aMw enum pin");
_Static_assert(RT_MW_FN_GROUP == 0 && RT_MW_FN_REDUCE == 7 && RT_MW_FN_ROUTE == 8 && RT_MW_FN_COUNT == 9,
               "RT_MW_FN pin for c8d2b_mw_build_launch");

/* Kernel selection & grid-planning thresholds enforced in w5a_cp_mw_plan (ext/ml/kernels/w5a_cuda_plan_leaves.aln):
 *   n32 threshold = 8 average pairs/expert (prefill chunks take 32-token kernels; batched decode takes 8-token
 *   kernels; one shape per call measured faster than splitting experts between both), max parallel pass phases = 8,
 *   row-streaming down kernel inter-column cap = 512, dn_n8 rows/block = 512, dn_n32 rows/block = 256. */
typedef struct {
    int64_t fn, gx, gy, gz, bx, smem, n_params, flags;
    uint64_t vals[20];
} C8d2bMwK;
typedef struct {
    int64_t n_launches, count_inc, bucket, pad0;
    C8d2bMwK k[2];
} C8d2bMwExec;
_Static_assert(sizeof(C8d2bMwK) == 224 && offsetof(C8d2bMwK, vals) == 64 &&
               sizeof(C8d2bMwExec) == 480 && offsetof(C8d2bMwExec, k) == 32, "C8d2bMw ABI");

extern int64_t w5a_cp_mw_plan(const uint8_t *req, int64_t rlen, const uint8_t *slots, int64_t slen,
                              uint8_t *out, int64_t olen);
extern int64_t c8d2b_mw_match_verb(const uint8_t *verb, int64_t vlen, int64_t ntoks, uint8_t *out, int64_t olen);
extern int64_t c8d2b_mw_prep_req(int64_t kind, const uint8_t *dims, int64_t dlen, int64_t f64_bits,
                                 uint8_t *req_out, int64_t rlen, uint8_t *f32_out, int64_t flen);
extern int64_t c8d2b_mw_build_launch(int64_t kind, const uint8_t *dims, int64_t dlen, const uint8_t *ptrs,
                                     int64_t plen, const uint8_t *pl, int64_t pllen, int64_t f32_bits,
                                     uint8_t *out, int64_t olen);
extern int64_t c8d2b_mw_cleanup_action(int64_t has_mod, int64_t cu_loaded, int64_t has_unload,
                                       int64_t poisoned, int64_t is_capturing, int64_t capture_stuck);

#define RT_MW_ERR(code, ...) do { strcpy(errcode, code); snprintf(errbuf, errsz, __VA_ARGS__); } while (0)
#define RT_MW_MAX_E 512
_Static_assert(RT_MW_MAX_E == 512, "RT_MW_MAX_E pin for c8d2b_mw_prep_req");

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
    static const char *const names[RT_MW_FN_COUNT] = {
        "ds_moe_w4_tc_group", "ds_moe_w4_tc_gu_n8", "ds_moe_w4_tc_gu_n8_sk2",
        "ds_moe_w4_tc_gu_n32", "ds_moe_w4_tc_dn_n8", "ds_moe_w4_tc_dn_n32",
        "ds_moe_w4_tc_dn_any", "ds_moe_w4_tc_reduce", "ds_moe_w4_tc_route"
    };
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

static bool rt_mw_plan_call(const W5aMwReq *req, RtSlot *const *s, int ns, W5aMwOut *pl, CUdeviceptr *p,
                            const char *e1, const char *e2, const char *e3,
                            char *errcode, char *errbuf, size_t errsz) {
    W5aSlot ws[9];
    for (int i = 0; i < ns; ++i) {
        ws[i] = (W5aSlot){1, (int64_t)s[i]->dtype, s[i]->numel, (uint64_t)s[i]->dev_ptr, (uint64_t)s[i]->nbytes};
        p[i] = s[i]->dev_ptr;
    }
    int64_t prc = w5a_cp_mw_plan((const uint8_t *)req, (int64_t)sizeof(*req),
                                 (const uint8_t *)ws, (int64_t)(ns * (int)sizeof(W5aSlot)),
                                 (uint8_t *)pl, (int64_t)sizeof(*pl));
    if (prc == 0) return true;
    RT_MW_ERR("ERR_INVALID_ARG", "%s", prc == -1 ? e1 : (prc == -2 ? e2 : e3));
    return false;
}

/* Bounds every leaf-returned index before the launch loop uses it. */
static bool rt_mw_exec_ok(const C8d2bMwExec *ex) {
    if (ex->n_launches < 1 || ex->n_launches > 2 || ex->bucket < 0 || ex->bucket > 3) return false;
    for (int i = 0; i < (int)ex->n_launches; ++i)
        if (ex->k[i].fn < 0 || ex->k[i].fn >= RT_MW_FN_COUNT || ex->k[i].n_params < 1 || ex->k[i].n_params > 20)
            return false;
    return true;
}

/* DSTC_MOE_GU x packed_gu scales_gu ids offs pairs inter T I D E K (kind 0)
 *   Pass phases: an expert holds at most T tokens, so up to ceil(T / pass) passes; they run in parallel blocks (at
 *   most 8) instead of one after another in one block (hot experts, skewed routing).
 * DSTC_MOE_DN inter packed_dn scales_dn ids wts offs pairs dtmp out T D I E K (kind 1)
 * DSTC_ROUTE logits bias ids wts T E ngroup topk_group K norm rscale (kind 2): DS_ROUTE / KIMI_ROUTE's contract and
 *   outputs (bit-identical) for E <= 512 with a K-round block argmax instead of the E^2 ranking. */
static int rt_mw_exec_verb(RtState *st, int64_t kind, char **a, int ns, int nd, bool has_f64,
                           const char *e1, const char *e2, const char *e3,
                           char *errcode, char *errbuf, size_t errsz) {
    RtSlot *s[9] = {NULL};
    int64_t dims[6] = {0};
    double rs = 0.0;
    uint64_t fb = 0;
    W5aMwReq req = {0};
    W5aMwOut pl = {0};
    CUdeviceptr p[9] = {0};
    uint32_t fbits = 0;
    bool ok = rt_ds_slots(st, a, ns, s, NULL) && rt_ds_parse_raw_ints(a + ns, nd, dims) &&
              (!has_f64 || rt_ds_parse_f64(a[ns + nd], &rs));
    memcpy(&fb, &rs, sizeof(fb));
    if (!ok || c8d2b_mw_prep_req(kind, (const uint8_t *)dims, (int64_t)sizeof(dims), (int64_t)fb,
                                 (uint8_t *)&req, (int64_t)sizeof(req), (uint8_t *)&fbits, 4) != 0) {
        RT_MW_ERR("ERR_INVALID_ARG", "%s", e1);
        return -1;
    }
    if (!rt_mw_plan_call(&req, s, ns, &pl, p, e1, e2, e3, errcode, errbuf, errsz) ||
        !rt_mw_ensure_module(st, errcode, errbuf, errsz) ||
        !rt_ds_capture(st, a, ns, errcode, errbuf, errsz))
        return -1;
    C8d2bMwExec ex = {0};
    if (c8d2b_mw_build_launch(kind, (const uint8_t *)dims, (int64_t)sizeof(dims), (const uint8_t *)p,
                              (int64_t)sizeof(p), (const uint8_t *)&pl, (int64_t)sizeof(pl), (int64_t)fbits,
                              (uint8_t *)&ex, (int64_t)sizeof(ex)) != 0 ||
        !rt_mw_exec_ok(&ex)) {
        RT_MW_ERR("ERR_INVALID_ARG", "%s", e1);
        return -1;
    }
    for (int i = 0; i < (int)ex.n_launches; ++i) {
        C8d2bMwK *K = &ex.k[i];
        void *params[20];
        for (int j = 0; j < (int)K->n_params; ++j) params[j] = &K->vals[j];
        if (rt_mw_launch3(st, (int)K->fn, (unsigned)K->gx, (unsigned)K->gy, (unsigned)K->gz, (unsigned)K->bx,
                          params, errcode, errbuf, errsz) < 0)
            return -1;
    }
    RtMwState *mw = rt_mw_state(st, false);
    if (ex.count_inc && mw) mw->n_launch[ex.bucket]++;
    return 1;
}

/* Returns 1 handled OK, -1 handled error, 0 not a DSTC_ verb. */
static int rt_cuda_mw_try_dispatch(RtState *st, const char *verb, char **toks, int ntoks, char *payload,
                                   size_t payload_sz, char *errcode, char *errbuf, size_t errsz) {
    uint64_t want = 0;
    /* O(1): the longest DSTC_ verb is 12 bytes, and messages format at most 200 bytes of a huge one. */
    int64_t vid = c8d2b_mw_match_verb((const uint8_t *)verb, (int64_t)strnlen(verb, 40), (int64_t)ntoks,
                                      (uint8_t *)&want, 8);
    if (vid == 0) return 0;
    payload[0] = '\0';
    if (!rt_st_cuda_ok(st)) {
        RT_MW_ERR("ERR_UNSUPPORTED", "%.200s requires a CUDA device", verb);
        return -1;
    }
    if (vid == -1) {
        RT_MW_ERR("ERR_PARSE", "unknown DSTC_ verb %.200s", verb);
        return -1;
    }
    if (vid < 0 && want == 0) {
        RT_MW_ERR("ERR_PARSE", "%s takes no arguments", verb);
        return -1;
    }
    if (vid < 0) {
        RT_MW_ERR("ERR_PARSE", "%s expects %" PRIu64 " arguments, got %d", verb, want, ntoks - 3);
        return -1;
    }
    char **a = toks + 3;
    if (vid == 1) return rt_mw_ensure_module(st, errcode, errbuf, errsz) ? 1 : -1;
    if (vid == 2) {
        RtMwState *mw = rt_mw_state(st, false);
        snprintf(payload, payload_sz, "%llu %llu %llu %llu",
                 (unsigned long long)(mw ? mw->n_launch[0] : 0ULL),
                 (unsigned long long)(mw ? mw->n_launch[1] : 0ULL),
                 (unsigned long long)(mw ? mw->n_launch[2] : 0ULL),
                 (unsigned long long)(mw ? mw->n_launch[3] : 0ULL));
        return 1;
    }
    if (vid == 3)
        return rt_mw_exec_verb(
            st, 0, a, 7, 5, false,
            "DSTC_MOE_GU expects x packed_gu scales_gu ids offs pairs inter T(<=65535) I(%64) D(%128) E(<=512) K(<=16)",
            "DSTC_MOE_GU: slot dtype / size / 16-byte alignment mismatch",
            "DSTC_MOE_GU: offs / pairs / inter must be distinct and must not alias an input", errcode, errbuf, errsz);
    if (vid == 4)
        return rt_mw_exec_verb(
            st, 1, a, 9, 5, false,
            "DSTC_MOE_DN expects inter packed_dn scales_dn ids wts offs pairs dtmp out T(<=65535) D(%128) I(%128) E(<=512) K(<=16)",
            "DSTC_MOE_DN: slot dtype / size / 16-byte alignment mismatch",
            "DSTC_MOE_DN: dtmp / out must be distinct and must not alias an input", errcode, errbuf, errsz);
    return rt_mw_exec_verb(
        st, 2, a, 4, 6, true,
        "DSTC_ROUTE expects logits bias ids wts T E(<=512) ngroup(|E, E/ngroup>=2) topk_group(<=ngroup) K(<=16, <=topk_group*E/ngroup) norm(0|1) rscale>0",
        "DSTC_ROUTE: f32 logits[T*E] bias[E], i32 ids / f32 wts [T*K] required",
        "DSTC_ROUTE: ids / wts must be distinct and must not alias an input", errcode, errbuf, errsz);
}

static void rt_mw_cleanup(RtState *st) {
    RtMwState *mw = st ? (RtMwState *)st->mw_state : NULL;
    if (!mw) return;
    int64_t act = c8d2b_mw_cleanup_action(mw->mod != NULL, st->cu.loaded, st->cu.cuModuleUnload != NULL,
                                          st->poisoned, st->cu.is_capturing, st->cu.capture_stuck);
    if (act == 1) (void)st->cu.cuModuleUnload(mw->mod);
    else if (act == 2) (void)rt_cublas_defer_stuck_handle((void *)mw->mod);
    free(mw);
    st->mw_state = NULL;
}

#endif /* ALIEN_ML_RT_CUDA_MOE_W4_TC_H */
