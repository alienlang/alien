#ifndef ALIEN_ML_RT_CUDA_GRAMMAR_H
#define ALIEN_ML_RT_CUDA_GRAMMAR_H

/* -------------------------------------------------------------------------
 * Zero-Overhead GPU Constrained Structured Decoding Kernels (Wave 5 Stream 16)
 * Targets sm_80 (A100) and sm_90 (H100): 0-byte stack frames, 0 spills.
 *
 * Every kernel is 100% stream-ordered, CUDA-Graph capturable, and requires zero
 * host synchronization per decode step. Supports arbitrary batched schemas by
 * packing multiple DFAs into one unified state space [0..num_states-1].
 *
 * Wire verbs (handles accept optional "+elements" offsets; 0 = absent optional):
 *   GRAMMAR_PREPARE
 *       Loads RT_GRAMMAR_PTX before CUDA Graph capture (idempotent).
 *   GRAMMAR_APPLY_MASK_F32 logits state_ids bitmask row_map B V num_states max_seqs err_out
 *       Masks disallowed f32 logits [B, V] to exact -inf (0xff800000); allowed tokens
 *       are bit-for-bit untouched. Vectorized 128-bit (uint4) fast path skips reads on
 *       all-0 mask nibbles and skips reads+writes on all-1 mask nibbles.
 *   GRAMMAR_APPLY_MASK_BF16 logits state_ids bitmask row_map B V num_states max_seqs err_out
 *       Same for bf16 logits [B, V] (exact bf16 -inf = 0xff80, vectorized uint4).
 *   GRAMMAR_ADVANCE_STATE state_ids sampled_tok next_state row_map B V num_states max_seqs err_out
 *       On-GPU O(1) transition: state_ids[seq] = next_state[state_ids[seq], sampled_tok[row]].
 *       Guarded against OOB state_ids, row_map, sampled_tok, and invalid (-1) transitions.
 *   GRAMMAR_DECODE_FEED sampled meta_ids meta_pos0 history step_ctr B max_steps
 *       On-GPU decode-loop state step for 100% zero-sync CUDA-Graph decode loops.
 *   GRAMMAR_SET_STATES dst csv num_states
 *       Host-validated synchronous upload of i32 state_ids (rejects OOB with ERR_INVALID_ARG).
 *   GRAMMAR_CHECK_ERR err_out
 *       Synchronous read+clear of device err_out; fails with ERR_INVALID_ARG if nonzero.
 *
 * Verb classification, scalar/slot/bounds/alignment/aliasing validation, CSV parsing,
 * and kernel launch packing live in freestanding Typed Alien-S (ext/ml/kernels/rt_dist_llm_leaves.aln).
 * Pure-Alien PTX overlay (rt_cuda_grammar_ptx.h) is emitted by emit_ml_ptx.aln from emit_grammar.aln.
 * ------------------------------------------------------------------------- */

#include "rt_common.h"

#ifndef ALIEN_ML_HAVE_DIST_LLM_LEAVES
#error "rt_cuda_grammar.h requires -DALIEN_ML_HAVE_DIST_LLM_LEAVES and rt_dist_llm_leaves.o"
#endif

#ifdef ALIEN_ML_HAVE_GENERATED_PTX
#include "rt_cuda_grammar_ptx.h"
#endif

enum {
    RT_GR_FN_MASK_F32 = 0,
    RT_GR_FN_MASK_BF16 = 1,
    RT_GR_FN_ADVANCE = 2,
    RT_GR_FN_FEED = 3,
    RT_GR_FN_COUNT = 4
};

#define RT_GR_ERR(code, ...) do { strcpy(errcode, (code)); snprintf(errbuf, errsz, __VA_ARGS__); } while (0)
#define RT_GR_BAD(...) do { RT_GR_ERR("ERR_INVALID_ARG", __VA_ARGS__); return -1; } while (0)

typedef struct {
    int64_t is_cuda, dtype, numel;
    uint64_t dev_ptr;
    int64_t dt1, dt2;
    uint64_t off, need;
} DllmGrArgReq;
typedef struct { int64_t present; uint64_t ptr, bytes; } DllmGrArgDesc;
typedef struct { int64_t words, n0, n1, gx, vec_req; } DllmGrOpPlan;
typedef struct { int64_t optional, dt1, dt2, need, tok_idx; } DllmGrSlotReq;
typedef struct { uint64_t fn_idx, gx, gy, nargs, args[10]; } DllmGrLaunch;

#define GR_F(T, f, o) (offsetof(T, f) == (o))
_Static_assert(__BYTE_ORDER__ == __ORDER_LITTLE_ENDIAN__ && sizeof(CUdeviceptr) == sizeof(uint64_t) &&
               DT_F32 == 0 && DT_I32 == 2 && DT_U32 == 3 && DT_BF16 == 8 && RT_GR_FN_COUNT == 4 &&
               sizeof(DllmGrArgReq) == 64 && GR_F(DllmGrArgReq, is_cuda, 0) && GR_F(DllmGrArgReq, dtype, 8) &&
               GR_F(DllmGrArgReq, numel, 16) && GR_F(DllmGrArgReq, dev_ptr, 24) && GR_F(DllmGrArgReq, dt1, 32) &&
               GR_F(DllmGrArgReq, dt2, 40) && GR_F(DllmGrArgReq, off, 48) && GR_F(DllmGrArgReq, need, 56) &&
               sizeof(DllmGrArgDesc) == 24 && GR_F(DllmGrArgDesc, present, 0) && GR_F(DllmGrArgDesc, ptr, 8) &&
               GR_F(DllmGrArgDesc, bytes, 16) && sizeof(DllmGrOpPlan) == 40 && GR_F(DllmGrOpPlan, words, 0) &&
               GR_F(DllmGrOpPlan, n0, 8) && GR_F(DllmGrOpPlan, n1, 16) && GR_F(DllmGrOpPlan, gx, 24) &&
               GR_F(DllmGrOpPlan, vec_req, 32) && sizeof(DllmGrSlotReq) == 40 &&
               GR_F(DllmGrSlotReq, optional, 0) && GR_F(DllmGrSlotReq, dt1, 8) &&
               GR_F(DllmGrSlotReq, dt2, 16) && GR_F(DllmGrSlotReq, need, 24) &&
               GR_F(DllmGrSlotReq, tok_idx, 32) && sizeof(DllmGrLaunch) == 112 &&
               GR_F(DllmGrLaunch, fn_idx, 0) && GR_F(DllmGrLaunch, gx, 8) && GR_F(DllmGrLaunch, gy, 16) &&
               GR_F(DllmGrLaunch, nargs, 24) && GR_F(DllmGrLaunch, args, 32), "grammar ABI pin");
#undef GR_F

extern int64_t dllm_as_gr_classify_verb(const uint8_t *verb_base, int64_t verb_len, int64_t ntoks);
extern int64_t dllm_as_gr_parse_u32(const uint8_t *s_base, int64_t s_len, int64_t lo, int64_t hi,
                                    uint8_t *out_base, int64_t out_len);
extern int64_t dllm_as_gr_parse_arg_tok(const uint8_t *tok, int64_t tlen, int64_t optional,
                                        uint8_t *out, int64_t olen);
extern int64_t dllm_as_gr_check_arg_bounds(const uint8_t *req_base, int64_t req_len,
                                           uint8_t *out_base, int64_t out_len);
extern int64_t dllm_as_gr_op_slot_reqs(int64_t op, int64_t p0, int64_t p1, int64_t p2, int64_t p3,
                                       uint8_t *out_plan_base, int64_t out_plan_len,
                                       uint8_t *out_reqs_base, int64_t out_reqs_len);
extern int64_t dllm_as_gr_build_launch(int64_t op, int64_t p0, int64_t p1, int64_t p2, int64_t p3,
                                       const uint8_t *plan_base, int64_t plan_len,
                                       const uint8_t *descs_base, int64_t descs_len,
                                       uint8_t *out_base, int64_t out_len);
extern int64_t dllm_as_gr_parse_states_csv(const uint8_t *csv, int64_t clen, int64_t num_states,
                                           uint8_t *out_i32, int64_t olen, uint8_t *out_bad, int64_t blen);

static bool rt_gr_u32(const char *s, uint32_t lo, uint32_t hi, uint32_t *out) {
    uint64_t v = 0;
    if (!s || dllm_as_gr_parse_u32((const uint8_t *)s, (int64_t)strlen(s), lo, hi, (uint8_t *)&v, 8) != 1) return false;
    *out = (uint32_t)v;
    return true;
}

static bool rt_gr_arg(RtState *st, const char *tok, bool optional, int dt1, int dt2, uint64_t need,
                      DllmGrArgDesc *out) {
    *out = (DllmGrArgDesc){ 0, 0, 0 };
    if (!tok) return false;
    uint64_t ho[2] = { 0, 0 };
    int64_t pr = dllm_as_gr_parse_arg_tok((const uint8_t *)tok, (int64_t)strlen(tok),
                                          optional ? 1 : 0, (uint8_t *)ho, 16);
    if (pr == 2) return true;
    if (pr != 1) return false;
    RtSlot *s = rt_lookup_handle(st, ho[0]);
    if (!s) return false;
    DllmGrArgReq req = { s->is_cuda ? 1 : 0, (int64_t)s->dtype, s->numel, (uint64_t)s->dev_ptr, dt1, dt2, ho[1], need };
    uint64_t pb[2] = { 0, 0 };
    if (dllm_as_gr_check_arg_bounds((const uint8_t *)&req, sizeof(req), (uint8_t *)pb, 16) != 1) return false;
    *out = (DllmGrArgDesc){ 1, pb[0], pb[1] };
    return true;
}

static bool rt_cuda_grammar_ensure_module(RtState *st, char *errcode, char *errbuf, size_t errsz) {
    if (st->cu.grammar_mod) return true;
    if (!st->is_cuda || !st->cu.loaded) {
        RT_GR_ERR("ERR_UNSUPPORTED", "GRAMMAR verbs require CUDA");
        return false;
    }
    if (st->cu.is_capturing) {
        RT_GR_ERR("ERR_CUDA", "GRAMMAR module must be prepared before CUDA Graph capture (call GRAMMAR_PREPARE)");
        return false;
    }
#ifndef ALIEN_ML_HAVE_GENERATED_PTX
    RT_GR_ERR("ERR_NO_CUDA", "GRAMMAR built without generated PTX overlay");
    return false;
#else
    CUmodule mod = NULL;
    CUresult r = st->cu.cuModuleLoadDataEx(&mod, RT_GRAMMAR_PTX, 0, NULL, NULL);
    if (r != CUDA_SUCCESS) {
        RT_GR_ERR("ERR_CUDA", "GRAMMAR module load failed (%d)", (int)r);
        return false;
    }
    static const char *const names[RT_GR_FN_COUNT] = {
        "grammar_apply_mask_f32", "grammar_apply_mask_bf16", "grammar_advance_state", "grammar_decode_feed"
    };
    for (int i = 0; i < RT_GR_FN_COUNT; ++i) {
        r = st->cu.cuModuleGetFunction(&st->cu.grammar_fn[i], mod, names[i]);
        if (r != CUDA_SUCCESS) {
            st->cu.cuModuleUnload(mod);
            RT_GR_ERR("ERR_CUDA", "GRAMMAR symbol %s lookup failed (%d)", names[i], (int)r);
            return false;
        }
    }
    st->cu.grammar_mod = mod;
    return true;
#endif
}

static void rt_cuda_grammar_prepare_capture(RtState *st) {
    if (!st || !st->is_cuda || !st->cu.loaded || st->cu.is_capturing || st->cu.grammar_mod) return;
    char ec[64] = { 0 }, eb[256] = { 0 };
    (void)rt_cuda_grammar_ensure_module(st, ec, eb, sizeof(eb));
}

/* Unified executor for op=0 (MASK_F32), 1 (MASK_BF16), 2 (ADVANCE_STATE), 3 (DECODE_FEED). */
static int rt_gr_exec_op(RtState *st, int op, char **a, char *errcode, char *errbuf, size_t errsz) {
    static const char *const tag[4] = {
        "GRAMMAR_APPLY_MASK", "GRAMMAR_APPLY_MASK", "GRAMMAR_ADVANCE_STATE", "GRAMMAR_DECODE_FEED"
    };
    static const char *const bad_sc[4] = {
        "bad scalar bounds (B, V, num_states, max_seqs)", "bad scalar bounds (B, V, num_states, max_seqs)",
        "bad scalar bounds", "bad scalar bounds (1 <= B <= 256, 1 <= max_steps <= 65536)"
    };
    static const char *const bad_ov[4] = {
        "dimension overflow", "dimension overflow", "next_state table overflow", "history size overflow"
    };
    static const char *const bad_sl[4][5] = {
        { "invalid logits tensor or bounds", "invalid state_ids tensor or bounds",
          "invalid bitmask tensor or bounds", "invalid row_map tensor or bounds", "invalid err_out tensor" },
        { "invalid logits tensor or bounds", "invalid state_ids tensor or bounds",
          "invalid bitmask tensor or bounds", "invalid row_map tensor or bounds", "invalid err_out tensor" },
        { "invalid state_ids tensor", "invalid sampled_tok tensor", "invalid next_state tensor",
          "invalid row_map tensor", "invalid err_out tensor" },
        { "invalid tensor argument", "invalid tensor argument", "invalid tensor argument",
          "invalid tensor argument", "invalid tensor argument" }
    };
    uint32_t p[4] = { 0, 0, 0, 0 };
    int sc0 = op == 3 ? 5 : 4, nsc = op == 3 ? 2 : 4;
    for (int i = 0; i < nsc; ++i)
        if (!rt_gr_u32(a[sc0 + i], 0u, 0xffffffffu, &p[i])) RT_GR_BAD("%s: %s", tag[op], bad_sc[op]);
    DllmGrOpPlan pl = { 0 };
    DllmGrSlotReq sr[5];
    int64_t prc = dllm_as_gr_op_slot_reqs(op, p[0], p[1], p[2], p[3], (uint8_t *)&pl, sizeof(pl),
                                          (uint8_t *)sr, sizeof(sr));
    if (prc == -1) RT_GR_BAD("%s: %s", tag[op], bad_sc[op]);
    if (prc != 0) RT_GR_BAD("%s: %s", tag[op], bad_ov[op]);
    DllmGrArgDesc d[5];
    for (int i = 0; i < 5; ++i) {
        if (!rt_gr_arg(st, a[sr[i].tok_idx], sr[i].optional != 0, (int)sr[i].dt1, (int)sr[i].dt2,
                       (uint64_t)sr[i].need, &d[i]))
            RT_GR_BAD("%s: %s", tag[op], bad_sl[op][i]);
    }
    DllmGrLaunch ln = { 0 };
    int64_t crc = dllm_as_gr_build_launch(op, p[0], p[1], p[2], p[3], (const uint8_t *)&pl, sizeof(pl),
                                          (const uint8_t *)d, sizeof(d), (uint8_t *)&ln, sizeof(ln));
    if (crc != 0) {
        if (op == 3) RT_GR_BAD("GRAMMAR_DECODE_FEED: overlapping buffers");
        if (crc == -1) RT_GR_BAD("%s: max_seqs must be >= B when row_map is 0", tag[op]);
        if (crc == -2) RT_GR_BAD("GRAMMAR_APPLY_MASK: logits pointer must be 16-byte aligned for vectorized path");
        if (crc == -3) RT_GR_BAD("GRAMMAR_APPLY_MASK: misaligned auxiliary buffer");
        if (crc == -4) RT_GR_BAD("%s: %s", tag[op],
                                 op == 2 ? "state_ids aliases input/err buffer" : "logits aliases auxiliary buffer");
        RT_GR_BAD("%s: err_out aliases input buffer", tag[op]);
    }
    if (ln.fn_idx >= RT_GR_FN_COUNT) RT_GR_BAD("%s: invalid kernel index", tag[op]);
    if (!rt_cuda_grammar_ensure_module(st, errcode, errbuf, errsz)) return -1;
    void *params[10];
    for (int i = 0; i < 10; ++i) params[i] = &ln.args[i];
    CUresult r = st->cu.cuLaunchKernel(st->cu.grammar_fn[ln.fn_idx], (uint32_t)ln.gx, (uint32_t)ln.gy, 1u,
                                       256u, 1u, 1u, 0u, st->cu.stream, params, NULL);
    if (r != CUDA_SUCCESS) { RT_GR_ERR("ERR_CUDA", "%s launch failed (%d)", tag[op], (int)r); return -1; }
    st->cuda_launches++;
    return 1;
}

static int rt_gr_set_states(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    if (st->cu.is_capturing) RT_GR_BAD("GRAMMAR_SET_STATES cannot run during CUDA Graph capture");
    uint32_t num_states = 0;
    if (!rt_gr_u32(a[2], 1u, 1u << 20, &num_states)) RT_GR_BAD("GRAMMAR_SET_STATES: invalid num_states");
    const char *csv = a[1];
    int64_t clen = csv ? (int64_t)strlen(csv) : 0, bad_v = 0;
    int64_t cnt = dllm_as_gr_parse_states_csv((const uint8_t *)(csv ? csv : ""), clen, num_states, NULL, 0,
                                              (uint8_t *)&bad_v, 8);
    if (cnt == -1) RT_GR_BAD("GRAMMAR_SET_STATES: empty state list");
    if (cnt == -2) RT_GR_BAD("GRAMMAR_SET_STATES: too many states");
    if (cnt <= 0) RT_GR_BAD("GRAMMAR_SET_STATES: malformed integer");
    DllmGrArgDesc dst;
    if (!rt_gr_arg(st, a[0], false, DT_I32, -1, (uint64_t)cnt, &dst))
        RT_GR_BAD("GRAMMAR_SET_STATES: invalid dst slot or insufficient capacity");
    int32_t *host = (int32_t *)malloc((size_t)cnt * sizeof(int32_t));
    if (!host) { RT_GR_ERR("ERR_OOM", "GRAMMAR_SET_STATES: host allocation failed"); return -1; }
    int64_t prc = dllm_as_gr_parse_states_csv((const uint8_t *)csv, clen, num_states, (uint8_t *)host,
                                              cnt * (int64_t)sizeof(int32_t), (uint8_t *)&bad_v, 8);
    if (prc != cnt) {
        free(host);
        if (prc == -3) RT_GR_BAD("GRAMMAR_SET_STATES: malformed integer");
        RT_GR_BAD("GRAMMAR_SET_STATES: state_id %" PRId64 " out of range [0, %u)", bad_v, num_states);
    }
    if (rt_cuda_sync(st) != CUDA_SUCCESS ||
        st->cu.cuMemcpyHtoD_v2((CUdeviceptr)dst.ptr, host, (size_t)cnt * sizeof(int32_t)) != CUDA_SUCCESS) {
        free(host);
        RT_GR_ERR("ERR_CUDA", "GRAMMAR_SET_STATES HtoD failed");
        return -1;
    }
    free(host);
    return 1;
}

static int rt_gr_check_err(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    if (st->cu.is_capturing) RT_GR_BAD("GRAMMAR_CHECK_ERR cannot run during CUDA Graph capture");
    DllmGrArgDesc errout;
    if (!rt_gr_arg(st, a[0], false, DT_I32, DT_U32, 1u, &errout))
        RT_GR_BAD("GRAMMAR_CHECK_ERR: invalid err_out tensor");
    uint32_t flag = 0u;
    if (rt_cuda_sync(st) != CUDA_SUCCESS ||
        st->cu.cuMemcpyDtoH_v2(&flag, (CUdeviceptr)errout.ptr, sizeof(flag)) != CUDA_SUCCESS) {
        RT_GR_ERR("ERR_CUDA", "GRAMMAR_CHECK_ERR DtoH failed");
        return -1;
    }
    if (flag != 0u) {
        uint32_t zero = 0u;
        (void)st->cu.cuMemcpyHtoD_v2((CUdeviceptr)errout.ptr, &zero, sizeof(zero));
        RT_GR_BAD("GRAMMAR_CHECK_ERR: device OOB fault (mask=0x%x: %s%s%s)", flag,
                  (flag & 1u) ? "oob_state_or_seq " : "",
                  (flag & 2u) ? "oob_token " : "",
                  (flag & 4u) ? "invalid_transition" : "");
    }
    return 1;
}

static int rt_cuda_grammar_try_dispatch(RtState *st, const char *verb, char **toks, int ntoks,
                                        char *payload, size_t psz, char *errcode, char *errbuf, size_t errsz) {
    int64_t vid = dllm_as_gr_classify_verb((const uint8_t *)verb, (int64_t)strlen(verb), ntoks);
    if (vid == 0) return 0;
    (void)psz;
    payload[0] = '\0';
    if (vid == -1) { RT_GR_ERR("ERR_PARSE", "unknown GRAMMAR verb"); return -1; }
    if (vid <= -10) { RT_GR_ERR("ERR_PARSE", "%s expects %d arguments", verb, (int)(-vid - 10)); return -1; }
    if (!st->is_cuda || !st->cu.loaded) {
        RT_GR_ERR("ERR_UNSUPPORTED", "GRAMMAR kernels require a live CUDA device");
        return -1;
    }
    char **a = toks + 3;
    if (vid == 1) return rt_cuda_grammar_ensure_module(st, errcode, errbuf, errsz) ? 1 : -1;
    if (vid >= 2 && vid <= 5) return rt_gr_exec_op(st, (int)(vid - 2), a, errcode, errbuf, errsz);
    if (vid == 6) return rt_gr_set_states(st, a, errcode, errbuf, errsz);
    if (vid == 7) return rt_gr_check_err(st, a, errcode, errbuf, errsz);
    return -1;
}

#undef RT_GR_ERR
#undef RT_GR_BAD

#endif /* ALIEN_ML_RT_CUDA_GRAMMAR_H */
