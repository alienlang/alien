#ifndef ALIEN_ML_RT_CUDA_RL_H
#define ALIEN_ML_RT_CUDA_RL_H

/* -------------------------------------------------------------------------
 * Fused RL post-training (DPO + GRPO) & batched W4A16+LoRA decode kernels.
 * Targets sm_80 (A100) and sm_90 (H100): 0-byte stack frames, 0 spills.
 *
 * Every kernel is stream-ordered and CUDA-Graph capturable.
 * Wire verbs (tensor tokens accept handle or handle+elem_offset; 0 = absent):
 *
 *   RL_WARMUP
 *   RL_LOGPROB_FWD logits targets out_lp N V ignore_index
 *   RL_WEIGHTED_XENT_BWD logits targets weights dlogits N V ignore_index
 *   RL_GRPO_FWD_BWD logits targets lp_old lp_ref adv out_lp metrics dlogits N V ignore_index clip_eps beta_kl inv_nvalid
 *   RL_W4_DECODE_GEMM x packed scales h b y M N K group rank alpha
 *   RL_KV_BROADCAST src dst P G Hkv plen max_seq dh
 *   RL_PACK_QKV q k v qkv B qd kv
 *   RL_TP_LOGPROB_PART logits targets out_lse out_tgt N V_loc v0 ignore
 *   RL_TP_LOGPROB_FINISH mode loc_lse glob_max glob_se glob_tgt targets out_lse out_lp N ignore
 *   RL_TP_GRPO_WEIGHTS lp_theta lp_old lp_ref adv targets weights metrics N ignore clip_eps beta_kl inv_nvalid
 *   RL_TP_SOFTMAX_BWD logits targets glob_lse weights dlogits N V_loc v0 ignore
 *   RL_TP_DPO_WEIGHTS lp_theta lp_ref targets weights metrics n_pairs seq ignore beta
 *   RL_RECORD_TOKS tok_buf gen_ids pos_ptr base_pos_ptr col_off b_gen hb max_steps
 *   RL_LORA_A_BF16 x a16 h16 M R K
 *   RL_LORA_B_ADD_BF16 h16 b16 y M N R scale
 *
 * Pure-Alien PTX overlay (rt_cuda_rl_ptx.h) is built by
 * ext/ml/kernels/emit_ml_ptx.aln from ext/ml/kernels/emit_train_mods/emit_rl.aln
 * (PTX 7.0, sm_80+; 0 .local, 0 spills, 0 bytes stack frame across
 * sm_80/sm_89/sm_90a/sm_100a/sm_103a).
 * ------------------------------------------------------------------------- */

#include <stddef.h>
#include "rt_common.h"

/* ---- Verb call frames, shared with rt_cuda_{ann,hstu_prefix,recsys_quant}.h ----
 * A leaf names the argument kinds of every verb, plans the request held in a call frame and queues its driver calls. C
 * parses the tokens into the frame, submits the queue and reports errors. */

/* Argument kinds: tensor (required, optional, or with an element offset), then scalars. INT2 has its own error text, and
 * F32 also has to be finite after rounding to f32. */
enum { RT_VF_SLOT = 1, RT_VF_OPT, RT_VF_OFF, RT_VF_INT, RT_VF_INT2, RT_VF_I64, RT_VF_U64, RT_VF_FLOAT, RT_VF_F32 };

/* Contract of one verb. lo and hi hold one kind per argument, 4 bits each from the low end. */
typedef struct {
    uint16_t nargs, nslots, aux, pad;
    uint64_t lo, hi;
} RtVfVerb;

/* One queued driver call. A kernel parameter is the 4-byte frame word named by a byte of lo, then hi, from the low end;
 * the driver reads only the kernel's own parameters. fn -1 sets n words at lo to gx, fn -2 copies n bytes from hi to lo, where
 * n is gy and gz as 64 bits. */
typedef struct {
    uint64_t lo, hi;
    int32_t fn;
    uint32_t gx, gy, gz, bx, smem;
} RtVfStep;
_Static_assert(sizeof(RtVfVerb) == 24 && offsetof(RtVfVerb, nslots) == 2 && offsetof(RtVfVerb, aux) == 4 &&
                   offsetof(RtVfVerb, lo) == 8 && sizeof(RtVfStep) == 40 && offsetof(RtVfStep, fn) == 16 &&
                   offsetof(RtVfStep, gx) == 20 && offsetof(RtVfStep, gy) == 24 && offsetof(RtVfStep, smem) == 36,
               "RtVf layout");

/* Parses a tensor token into the slot descriptor at dst. Returns 0 or an error kind. */
typedef int (*RtVfSlotFn)(RtState *st, const char *tok, unsigned kind, void *dst);

static inline bool rt_vf_f32(const char *s, bool strict, void *dst) {
    char *end = NULL;
    if (!s || !s[0]) return false;
    const double d = strtod(s, &end);
    if (!end || *end != '\0' || !isfinite(d)) return false;
    const float v = (float)d;
    if (strict && !isfinite(v)) return false;
    memcpy(dst, &v, sizeof(v));
    return true;
}

/* Parses the arguments of verb v in order: tensors into slots, integers into p, floats into the 8-byte cells at f. Returns
 * 0, or the kind (or slot error) of the first bad one. */
static inline __attribute__((always_inline)) int rt_vf_args(RtState *st, char **a, const RtVfVerb *v, RtVfSlotFn slot,
                                                            void *slots, size_t slot_size, int64_t *p, void *f) {
    char *sp = slots, *fp = f;
    uint64_t kinds = v->lo;
    for (int i = 0;; ++i, kinds >>= 4) {
        if (i == 16) kinds = v->hi;
        const unsigned kind = (unsigned)kinds & 15u;
        if (kind == 0) return 0;
        if (kind <= RT_VF_OFF) {
            const int bad = slot(st, a[i], kind, sp);
            if (bad) return bad;
            sp += slot_size;
        } else if (kind <= RT_VF_INT2) {
            int n = 0;
            if (!rt_parse_int(a[i], &n)) return (int)kind;
            *p++ = n;
        } else if (kind <= RT_VF_U64) {
            if (kind == RT_VF_I64 ? !rt_parse_i64(a[i], p) : !rt_parse_u64(a[i], (uint64_t *)p)) return (int)kind;
            ++p;
        } else {
            if (!rt_vf_f32(a[i], kind == RT_VF_F32, fp)) return (int)kind;
            fp += 8;
        }
    }
}

/* Points p at the parameters of step q. Out of line: GCC vectorizes it, and an inlined copy would make the caller align its
 * stack. */
static __attribute__((noinline, unused)) void rt_vf_params(void *frame, const RtVfStep *q, void *p[16]) {
    const uint8_t *b = (const uint8_t *)q;
#if defined(__GNUC__) && !defined(__clang__)
#pragma GCC unroll 8 /* Clang does it at -O2 */
#endif
    for (int i = 0; i < 8; ++i) p[i] = (char *)frame + 4u * b[i];
    if (q->hi == 0) return;
#if defined(__GNUC__) && !defined(__clang__)
#pragma GCC unroll 8
#endif
    for (int i = 8; i < 16; ++i) p[i] = (char *)frame + 4u * b[i];
}

static inline CUresult rt_vf_launch(RtState *st, const CUfunction *fns, const RtVfStep *q, void **p, bool count) {
    const CUresult r = st->cu.cuLaunchKernel(fns[q->fn], q->gx, q->gy, q->gz, q->bx, 1u, 1u, q->smem, st->cu.stream, p, NULL);
    if (count && r == CUDA_SUCCESS) st->cuda_launches++;
    return r;
}

static inline size_t rt_vf_len(const RtVfStep *q) { return (size_t)(q->gy | (uint64_t)q->gz << 32); }

static inline CUresult rt_vf_copy(RtState *st, const RtVfStep *q) {
    return st->cu.cuMemcpyDtoDAsync_v2 ? st->cu.cuMemcpyDtoDAsync_v2(q->lo, q->hi, rt_vf_len(q), st->cu.stream) : (CUresult)1;
}

/* Submits n queued calls in order. Returns 0, or the result of the first failed call, which *at then names. */
static __attribute__((noinline, unused)) CUresult rt_vf_submit(RtState *st, const CUfunction *fns, void *frame,
                                                               const RtVfStep *q, int64_t n, bool count, const RtVfStep **at) {
    for (; n > 0; --n, ++q) {
        CUresult r;
        if (q->fn >= 0) {
            void *p[16];
            rt_vf_params(frame, q, p);
            r = rt_vf_launch(st, fns, q, p, count);
        } else {
            r = q->fn == -1 ? st->cu.cuMemsetD32Async(q->lo, q->gx, rt_vf_len(q), st->cu.stream) : rt_vf_copy(st, q);
        }
        if (r != CUDA_SUCCESS) {
            *at = q;
            return r;
        }
    }
    return CUDA_SUCCESS;
}

/* ---- RL verbs ---- */

#if defined(ALIEN_ML_HAVE_GENERATED_PTX) && !defined(ALIEN_ML_HAVE_W4D_LEAVES)
#error "rt_cuda_rl.h requires -DALIEN_ML_HAVE_W4D_LEAVES + W4D leaf .o on PTX builds"
#endif

#ifdef ALIEN_ML_HAVE_GENERATED_PTX
#include "rt_cuda_rl_ptx.h"
#endif

enum { RL_FN_COUNT = 16 };

/* Module state of a verb family with n kernels. */
typedef struct {
    CUmodule mod;
    CUfunction fn[];
} RtRlCtx;
#define RT_VF_CTX_SIZE(n) (sizeof(RtRlCtx) + (n) * sizeof(CUfunction))

typedef struct {
    uint64_t present, dtype;
    int64_t rem;
    uint64_t ptr, slot_id;
} W4dRlSlot;
typedef struct {
    uint64_t op;
    int64_t p[6];
    uint64_t f[3], nslots;
} W4dRlReq;
typedef struct {
    uint64_t gx, gy, bx, aux0, aux1;
} W4dRlPlan;
/* Call frame of one verb. The leaf writes the plan and the step. derived holds the x, LoRA h, LoRA b, y and row count of a
 * W4_DECODE_GEMM launch. */
typedef struct {
    W4dRlReq req;
    W4dRlSlot slots[8];
    W4dRlPlan plan;
    uint64_t derived[6];
    RtVfStep step;
} RtRlFrame;

_Static_assert(sizeof(W4dRlSlot) == 40 && offsetof(W4dRlSlot, present) == 0 && offsetof(W4dRlSlot, dtype) == 8 &&
                   offsetof(W4dRlSlot, rem) == 16 && offsetof(W4dRlSlot, ptr) == 24 &&
                   offsetof(W4dRlSlot, slot_id) == 32,
               "W4dRlSlot layout");
_Static_assert(sizeof(W4dRlReq) == 88 && offsetof(W4dRlReq, op) == 0 && offsetof(W4dRlReq, p) == 8 &&
                   offsetof(W4dRlReq, f) == 56 && offsetof(W4dRlReq, nslots) == 80,
               "W4dRlReq layout");
_Static_assert(sizeof(W4dRlPlan) == 40 && offsetof(W4dRlPlan, gx) == 0 && offsetof(W4dRlPlan, gy) == 8 &&
                   offsetof(W4dRlPlan, bx) == 16 && offsetof(W4dRlPlan, aux0) == 24 && offsetof(W4dRlPlan, aux1) == 32,
               "W4dRlPlan layout");
_Static_assert(offsetof(RtRlFrame, slots) == 88 && offsetof(RtRlFrame, plan) == 408 && offsetof(RtRlFrame, derived) == 448 &&
                   offsetof(RtRlFrame, step) == 496 && sizeof(RtRlFrame) == 536,
               "RtRlFrame layout");
_Static_assert(DT_F32 == 0 && DT_I32 == 2 && DT_U32 == 3 && DT_BF16 == 8, "RL RtDtype pin");

/* Copies a fixed message, cut to sz. */
static inline __attribute__((always_inline)) int rt_rl_err(char *code, char *err, size_t sz, const char *c, const char *msg) {
    const size_t n = strlen(msg);
    strcpy(code, c);
    if (n < sz) {
        memcpy(err, msg, n + 1u);
        return -1;
    }
    if (sz > 0) {
        memcpy(err, msg, sz - 1u);
        err[sz - 1u] = '\0';
    }
    return -1;
}

/* The same out of line, for callers that must not align their stack for the copy. */
static __attribute__((cold, noinline, unused)) int rt_rl_err_cold(char *code, char *err, size_t sz, const char *c, const char *msg) {
    return rt_rl_err(code, err, sz, c, msg);
}

#ifdef ALIEN_ML_HAVE_W4D_LEAVES
extern int64_t w4d_rl_parse_tok(const uint8_t *tok, int64_t tlen, uint8_t *out, int64_t olen);
extern int64_t w4d_rl_w4_chunk(int64_t rem);
extern int64_t w4d_rl_verb(const uint8_t *verb, int64_t vlen, uint8_t *out, int64_t olen);
extern int64_t w4d_rl_run(const uint8_t *req, int64_t rlen, const uint8_t *slots, int64_t slen, uint8_t *out, int64_t olen);

static const char *const RT_RL_FN_NAMES[RL_FN_COUNT] = {
    "rl_logprob_fwd",     "rl_weighted_xent_bwd", "rl_grpo_fwd_bwd",      "rl_w4_decode_m1",
    "rl_w4_decode_m8",    "rl_w4_decode_m16",     "rl_kv_broadcast_bf16", "rl_pack_qkv_bf16",
    "rl_tp_logprob_part", "rl_tp_logprob_finish", "rl_tp_grpo_weights",   "rl_tp_softmax_bwd",
    "rl_tp_dpo_weights",  "rl_record_toks",       "rl_lora_a_bf16",       "rl_lora_b_add_bf16"};

/* Finishes a module load that returned r: looks up n kernels. A failure unloads the module and reports ERR_CUDA: load_fmt takes
 * the result code, fn_fmt the kernel name and the result code. A null module is a failed load, and so is a null kernel if
 * check_fn is set. The load call stays with the caller, because the PTX packer leaves an image uncompressed unless its name is
 * an argument of that call. */
static inline __attribute__((always_inline)) bool rt_vf_bind(RtState *st, CUresult r, const CUmodule *mod, const char *const *names,
                                                             int n, CUfunction *fn, bool check_fn, const char *load_fmt,
                                                             const char *fn_fmt, char *code, char *err, size_t sz) {
    if (r != CUDA_SUCCESS || !*mod) {
        snprintf(err, sz, load_fmt, (int)r);
    } else {
        int i = 0;
        while (i < n && (r = st->cu.cuModuleGetFunction(&fn[i], *mod, names[i])) == CUDA_SUCCESS && (!check_fn || fn[i])) ++i;
        if (i == n) return true;
        (void)st->cu.cuModuleUnload(*mod);
        snprintf(err, sz, fn_fmt, names[i], (int)r);
    }
    strcpy(code, "ERR_CUDA");
    return false;
}

/* Frees the module state at *slot. A stuck capture keeps the module. */
static void rt_vf_ctx_free(RtState *st, void **slot) {
    RtRlCtx *cx = (RtRlCtx *)*slot;
    const bool cap_blocked = st->cu.is_capturing || st->cu.capture_stuck;
    if (cx && cx->mod) {
        if (st->cu.loaded && !st->poisoned && !cap_blocked && st->cu.cuModuleUnload)
            (void)st->cu.cuModuleUnload(cx->mod);
        else if (cap_blocked)
            (void)rt_cublas_defer_stuck_handle((void *)cx->mod);
    }
    free(cx);
    *slot = NULL;
}

static void rt_cuda_rl_teardown(void *vp) {
    RtState *st = (RtState *)vp;
    if (!st) return;
    rt_vf_ctx_free(st, &st->cu.rl_ctx);
    st->cu.rl_teardown = NULL;
}

/* Slot and session error kinds, after the argument kinds. */
enum { RT_RL_BAD_TOK = 10, RT_RL_STALE, RT_RL_RANGE, RT_RL_ARCH, RT_RL_CAPTURE, RT_RL_DRIVER, RT_RL_NO_PTX, RT_RL_OOM };

/* Reports a fixed error from a table: a message copied inline would make the caller align its stack. */
static __attribute__((cold, noinline)) int rt_rl_fail(int kind, char *code, char *err, size_t sz) {
    static const struct { char code[24], msg[48]; } e[RT_RL_OOM + 1] = {
        [RT_VF_INT] = {"ERR_PARSE", "RL bad integer arg"},
        [RT_VF_INT2] = {"ERR_PARSE", "RL_TP_LOGPROB_FINISH bad mode"},
        [RT_VF_I64] = {"ERR_PARSE", "RL bad ignore_index"},
        [RT_VF_F32] = {"ERR_PARSE", "RL bad float arg"},
        [RT_RL_BAD_TOK] = {"ERR_PARSE", "RL bad handle+offset token"},
        [RT_RL_STALE] = {"ERR_STALE_HANDLE", "RL invalid handle"},
        [RT_RL_RANGE] = {"ERR_INVALID_ARG", "RL offset out of bounds"},
        [RT_RL_ARCH] = {"ERR_UNSUPPORTED", "RL kernels require CUDA sm_80 or newer"},
        [RT_RL_CAPTURE] = {"ERR_CAPTURE", "RL_WARMUP must run before CUDA Graph capture"},
        [RT_RL_DRIVER] = {"ERR_UNSUPPORTED", "RL requires CUDA driver module/launch symbols"},
        [RT_RL_NO_PTX] = {"ERR_NO_CUDA", "rl built without generated PTX overlay"},
        [RT_RL_OOM] = {"ERR_OOM", "rl ctx alloc failed"}};
    return rt_rl_err(code, err, sz, e[kind].code, e[kind].msg);
}

/* Loads the module into st->cu.rl_ctx. Returns 0 or -1. */
static int rt_rl_ensure(RtState *st, char *code, char *err, size_t sz) {
    if (st->cu.is_capturing) return rt_rl_fail(RT_RL_CAPTURE, code, err, sz);
    if (!st->cu.cuModuleLoadDataEx || !st->cu.cuModuleGetFunction || !st->cu.cuModuleUnload || !st->cu.cuLaunchKernel)
        return rt_rl_fail(RT_RL_DRIVER, code, err, sz);
#ifndef ALIEN_ML_HAVE_GENERATED_PTX
    (void)rt_cuda_rl_teardown;
    return rt_rl_fail(RT_RL_NO_PTX, code, err, sz);
#else
    RtRlCtx *cx = st->cu.rl_ctx = calloc(1, RT_VF_CTX_SIZE(RL_FN_COUNT));
    if (!cx) return rt_rl_fail(RT_RL_OOM, code, err, sz);
    const CUresult r = st->cu.cuModuleLoadDataEx(&cx->mod, RT_CUDA_RL_PTX, 0, NULL, NULL);
    if (rt_vf_bind(st, r, &cx->mod, RT_RL_FN_NAMES, RL_FN_COUNT, cx->fn, false, "RL cuModuleLoadData failed: %d",
                   "RL cuModuleGetFunction(%s) failed: %d", code, err, sz)) {
        st->cu.rl_teardown = rt_cuda_rl_teardown;
        return 0;
    }
    free(st->cu.rl_ctx);
    st->cu.rl_ctx = NULL;
    return -1;
#endif
}

static int rt_rl_slot(RtState *st, const char *tok, unsigned kind, void *dst) {
    (void)kind;
    uint64_t pair[2] = {0, 0};
    const int64_t prc = w4d_rl_parse_tok((const uint8_t *)tok, (int64_t)strlen(tok), (uint8_t *)pair, 16);
    if (prc <= 0) return prc < 0 ? RT_RL_BAD_TOK : 0;
    const RtSlot *s = rt_lookup_handle(st, pair[0]);
    if (!s || !s->is_cuda || !s->dev_ptr || s->numel < 0) return RT_RL_STALE;
    const int64_t off = (int64_t)pair[1];
    if (off > s->numel) return RT_RL_RANGE;
    *(W4dRlSlot *)dst = (W4dRlSlot){1u, (uint64_t)s->dtype, s->numel - off,
                                    (uint64_t)s->dev_ptr + (uint64_t)off * (uint64_t)rt_dtype_size(s->dtype),
                                    (uint64_t)(uintptr_t)s};
    return 0;
}

/* Runs one verb on a loaded module. Its arguments start at toks[3]. */
RT_NOINLINE static int rt_rl_op(RtState *st, const char *verb, char **toks, int ntoks, char *code, char *err, size_t sz) {
    const RtRlCtx *cx = st->cu.rl_ctx;
    RtVfVerb v;
    const int64_t op = w4d_rl_verb((const uint8_t *)verb, (int64_t)strlen(verb), (uint8_t *)&v, (int64_t)sizeof(v));
    if (op < 0) return rt_rl_err(code, err, sz, "ERR_PARSE", "unknown RL verb");
    if (ntoks != 3 + v.nargs) return rt_rl_err(code, err, sz, "ERR_PARSE", "RL wrong argument count");
    RtRlFrame fr;
    memset(&fr, 0, offsetof(RtRlFrame, derived));
    fr.req.op = (uint64_t)op;
    fr.req.nslots = v.nslots;
    const int bad = rt_vf_args(st, toks + 3, &v, rt_rl_slot, fr.slots, sizeof(fr.slots[0]), fr.req.p, fr.req.f);
    if (bad) return rt_rl_fail(bad, code, err, sz);
    const uint8_t *req = (const uint8_t *)&fr.req, *slots = (const uint8_t *)fr.slots;
    uint8_t *out = (uint8_t *)&fr.plan;
    const int64_t rlen = (int64_t)sizeof(fr.req), slen = (int64_t)sizeof(fr.slots);
    const int64_t olen = (int64_t)(sizeof(fr) - offsetof(RtRlFrame, plan)), rc = w4d_rl_run(req, rlen, slots, slen, out, olen);
    if (rc != 0)
        return rt_rl_err(code, err, sz, rc == -1 ? "ERR_PARSE" : "ERR_INVALID_ARG",
                         rc == -1 ? "RL bad scalar args" : "RL dtype/size/align/aliasing mismatch");
    const RtVfStep *at = &fr.step;
    CUresult r = CUDA_SUCCESS;
    if (op == 3) { /* W4_DECODE_GEMM: one launch per 16 rows. The FPU compares alpha, in the caller's denormal mode. */
        void *p[16];
        float alpha;
        memcpy(&alpha, &fr.req.f[0], sizeof(alpha));
        rt_vf_params(&fr, &fr.step, p);
        const int64_t *n = fr.req.p; /* rows, outputs, inputs, group shift, LoRA rank */
        const bool on = alpha != 0.0f && n[4] > 0;
        for (int64_t m = 0, rows; r == CUDA_SUCCESS && m < n[0]; m += rows) {
            const int64_t cw = w4d_rl_w4_chunk(n[0] - m);
            rows = cw & 0xff;
            fr.step.fn = (int32_t)(cw >> 8);
            fr.derived[0] = fr.slots[0].ptr + (uint64_t)m * (uint64_t)n[2] * 2u;
            fr.derived[1] = on && fr.slots[3].present ? fr.slots[3].ptr + (uint64_t)m * (uint64_t)n[4] * 4u : 0;
            fr.derived[2] = on ? fr.slots[4].ptr : 0;
            fr.derived[3] = fr.slots[5].ptr + (uint64_t)m * (uint64_t)n[1] * 2u;
            fr.derived[4] = (uint64_t)rows;
            r = rt_vf_launch(st, cx->fn, &fr.step, p, true);
        }
    } else {
        r = rt_vf_submit(st, cx->fn, &fr, &fr.step, 1, true, &at);
    }
    if (r == CUDA_SUCCESS) return 1;
    snprintf(code, 32, "ERR_CUDA");
    snprintf(err, sz, "RL launch %s failed: %d", RT_RL_FN_NAMES[at->fn], (int)r);
    return -1;
}
#endif

#ifdef ALIEN_ML_HAVE_W4D_LEAVES
static inline bool rt_rl_supported(const RtState *st) {
    int arch = 0;
    return st->is_cuda && st->cu.loaded && !st->cu.is_mock && strncmp(st->sm_arch, "sm_", 3) == 0 &&
           rt_parse_int(st->sm_arch + 3, &arch) && arch >= 80;
}

static inline int rt_rl_run(RtState *st, const char *verb, char **toks, int ntoks, char *code, char *err, size_t sz) {
    if (strcmp(verb, "RL_WARMUP") == 0)
        return ntoks == 3 ? 1 : rt_rl_err(code, err, sz, "ERR_PARSE", "RL_WARMUP takes 0 args");
    return rt_rl_op(st, verb, toks, ntoks, code, err, sz);
}

static int rt_rl_loaded(RtState *st, const char *verb, char **toks, int ntoks, char *code, char *err, size_t sz) {
    if (!rt_rl_supported(st)) return rt_rl_fail(RT_RL_ARCH, code, err, sz);
    return rt_rl_run(st, verb, toks, ntoks, code, err, sz);
}

/* Loads the module first. */
static int rt_rl_first(RtState *st, const char *verb, char **toks, int ntoks, char *code, char *err, size_t sz) {
    if (!rt_rl_supported(st)) return rt_rl_fail(RT_RL_ARCH, code, err, sz);
    return rt_rl_ensure(st, code, err, sz) ? -1 : rt_rl_run(st, verb, toks, ntoks, code, err, sz);
}
#endif

static int rt_cuda_rl_try_dispatch(RtState *st, const char *verb, char **toks, int ntoks, char *code, char *err,
                                   size_t sz) {
    if (strncmp(verb, "RL_", 3) != 0)
        return 0;
#ifndef ALIEN_ML_HAVE_W4D_LEAVES
    (void)st;
    (void)toks;
    (void)ntoks;
    return rt_rl_err(code, err, sz, "ERR_NO_CUDA", "RL kernels require -DALIEN_ML_HAVE_W4D_LEAVES");
#else
    /* One call through a pointer, so that Clang too makes it a tail call and this frame costs no stack. */
    int (*const run)(RtState *, const char *, char **, int, char *, char *, size_t) = st->cu.rl_ctx ? rt_rl_loaded : rt_rl_first;
    return run(st, verb, toks, ntoks, code, err, sz);
#endif
}

#endif /* ALIEN_ML_RT_CUDA_RL_H */
