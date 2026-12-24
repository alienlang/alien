#ifndef ALIEN_ML_RT_CUDA_OPTIM_GUARD_H
#define ALIEN_ML_RT_CUDA_OPTIM_GUARD_H

#ifndef ALIEN_ML_HAVE_W10C_CUDA_ATTN_OPT_LEAVES
#error "ext/ml/rt_cuda_optim_guard.h requires -DALIEN_ML_HAVE_W10C_CUDA_ATTN_OPT_LEAVES and rt_w10c_cuda_attn_opt_leaves_{a,b,c}.o"
#endif

#include "rt_common.h"
#include <pthread.h>

/* -------------------------------------------------------------------------
 * CR11-W3: device-side non-blocking NaN/Inf optimizer guard.
 *
 * A finiteness flag is a resident i32 / u32 tensor (element 0: 0 = every checked gradient is
 * finite, nonzero = some element was NaN or +-Inf). Every op below is stream ordered on the
 * session compute stream, never synchronizes the host and records cleanly into a CUDA Graph:
 *
 *   GRAD_FINITE_INIT    <flag>                     flag = 0 (one memset node)
 *   GRAD_FINITE_CHECK   <grad> <flag>              flag |= any(!isfinite(grad)) for f32 / bf16 / f16
 *   ADAMW_STEP_GUARDED  <p> <g> <m> <v> <flag> <lr> <b1> <b2> <eps> <wd> <step|state> [inv_scale]
 *   ROWWISE_ADAGRAD_GUARDED <w> <g> <sum> <flag> <V> <D> <lr> <wd> <eps> [inv_scale]
 *   GRAD_GUARD_STEP_ADVANCE <flag> <state> <b1> <b2>
 *
 * The guarded optimizer kernels read the flag on the device and, when it is nonzero, return
 * before any store: param, moments, accumulators and the step state stay bit for bit unchanged.
 * The step token is a literal step t >= 1 or a resident f64[3] state {t, b1^t, b2^t} that
 * GRAD_GUARD_STEP_ADVANCE moves forward only on an applied (finite) step, so a captured graph
 * keeps the exact bias correction across replays and skipped steps never count. inv_scale is
 * a literal or a resident f32[1] (set without a host join by GRAD_GUARD_SCALE_SET).
 *
 * Arithmetic is one IEEE-754 round per operation (mul.rn / add.rn / div.rn / sqrt.rn, no FMA)
 * on both backends, so the CPU reference (in rt_w10c_cuda_attn_opt_leaves_a.aln) and the CUDA
 * kernels agree bit for bit. Every op returns an i32[1] verdict register in a plan (the flag
 * value the op observed).
 *
 * GRAD_FINITE_POLL_ASYNC <flag> queues a 4-byte D2H copy into a pinned ring slot plus an event
 * and returns a ticket; GRAD_FINITE_POLL_READ <ticket> answers 0 / 1 / pending from an event
 * query, so step t's host thread reads step t-1's skip verdict without stalling its enqueue.
 * GRAD_FINITE_POLL_WAIT <ticket> is the explicit blocking fallback (counted in cuda_syncs).
 * ------------------------------------------------------------------------- */

#define RT_OG_MAX_CTX 64
#define RT_OG_RING 16
#define RT_OG_THREADS 256u
#define RT_OG_MAX_BLOCKS 4096u
#define RT_OG_MAX_STATIC_STEP INT64_C(10000000)

/* Literal hyperparameters of one guarded optimizer op (parsed once per plan op or verb).
 * Layout pinned to W10cOgCfg in ext/ml/kernels/rt_w10c_cuda_attn_opt_leaves_a.aln. */
typedef struct {
    double lr, beta1, beta2, eps, wd;
    int64_t step;      /* static step when the op names no state tensor */
    int64_t V, D;      /* rowwise Adagrad shape */
    float inv_lit;
    float ss, bc2s;    /* precomputed static-step bias terms */
    bool has_inv_lit;  /* a literal inv_scale was given */
    bool bias_ready;   /* ss / bc2s hold the static-step bias terms */
    uint8_t pad0, pad1;
} RtOgCfg;

typedef struct {
    uint64_t ptr, nbytes;
    int64_t numel;
    uint64_t meta;
} W10cOgSlot;

typedef struct {
    int64_t err_kind, grid_x, grad_kind, nw, nw4, odd, mlo, mhi, use_inv, has_wd;
} W10cOgPlan;

typedef struct {
    int64_t verb_id;
    uint64_t h[7];
    int64_t ref_mask, i0, i1;
} W10cOgCmd;

typedef struct {
    float ss, bc2s, b1, omb1, b2, omb2, eps, decay, inv;
    uint32_t flags;
} W10cOgAdamScalars;

#define OG_OFF(T, f, o) (offsetof(T, f) == (o))
_Static_assert(sizeof(bool) == 1 && sizeof(RtOgCfg) == 80 &&
               OG_OFF(RtOgCfg, lr, 0) && OG_OFF(RtOgCfg, beta1, 8) && OG_OFF(RtOgCfg, beta2, 16) &&
               OG_OFF(RtOgCfg, eps, 24) && OG_OFF(RtOgCfg, wd, 32) && OG_OFF(RtOgCfg, step, 40) &&
               OG_OFF(RtOgCfg, V, 48) && OG_OFF(RtOgCfg, D, 56) && OG_OFF(RtOgCfg, inv_lit, 64) &&
               OG_OFF(RtOgCfg, ss, 68) && OG_OFF(RtOgCfg, bc2s, 72) &&
               OG_OFF(RtOgCfg, has_inv_lit, 76) && OG_OFF(RtOgCfg, bias_ready, 77) &&
               sizeof(W10cOgSlot) == 32 && OG_OFF(W10cOgSlot, ptr, 0) && OG_OFF(W10cOgSlot, nbytes, 8) &&
               OG_OFF(W10cOgSlot, numel, 16) && OG_OFF(W10cOgSlot, meta, 24) &&
               sizeof(W10cOgPlan) == 80 && OG_OFF(W10cOgPlan, err_kind, 0) && OG_OFF(W10cOgPlan, grid_x, 8) &&
               OG_OFF(W10cOgPlan, grad_kind, 16) && OG_OFF(W10cOgPlan, nw, 24) &&
               OG_OFF(W10cOgPlan, nw4, 32) && OG_OFF(W10cOgPlan, odd, 40) && OG_OFF(W10cOgPlan, mlo, 48) &&
               OG_OFF(W10cOgPlan, mhi, 56) && OG_OFF(W10cOgPlan, use_inv, 64) && OG_OFF(W10cOgPlan, has_wd, 72) &&
               sizeof(W10cOgCmd) == 88 && OG_OFF(W10cOgCmd, verb_id, 0) && OG_OFF(W10cOgCmd, h, 8) &&
               OG_OFF(W10cOgCmd, ref_mask, 64) && OG_OFF(W10cOgCmd, i0, 72) && OG_OFF(W10cOgCmd, i1, 80) &&
               sizeof(W10cOgAdamScalars) == 40 && OG_OFF(W10cOgAdamScalars, ss, 0) &&
               OG_OFF(W10cOgAdamScalars, bc2s, 4) && OG_OFF(W10cOgAdamScalars, b1, 8) &&
               OG_OFF(W10cOgAdamScalars, omb1, 12) && OG_OFF(W10cOgAdamScalars, b2, 16) &&
               OG_OFF(W10cOgAdamScalars, omb2, 20) && OG_OFF(W10cOgAdamScalars, eps, 24) &&
               OG_OFF(W10cOgAdamScalars, decay, 28) && OG_OFF(W10cOgAdamScalars, inv, 32) &&
               OG_OFF(W10cOgAdamScalars, flags, 36) &&
               RT_OG_THREADS == 256u && RT_OG_RING == 16 && RT_OG_MAX_BLOCKS == 4096u &&
               RT_OG_MAX_STATIC_STEP == 10000000 &&
               DT_F32 == 0 && DT_F64 == 1 && DT_I32 == 2 && DT_U32 == 3 && DT_I64 == 4 &&
               DT_U64 == 5 && DT_BOOL == 6 && DT_F16 == 7 && DT_BF16 == 8 && DT_U8 == 9,
               "W10C optim_guard ABI layouts and constants must match rt_w10c_cuda_attn_opt_leaves_a.aln");
#undef OG_OFF

extern int64_t w10c_og_classify_verb(const uint8_t *v, int64_t vn, int64_t ntoks);
extern int64_t w10c_og_parse_cmd(int64_t vid, const uint8_t *b, int64_t bn, const uint8_t *sp, int64_t spn,
                                 int64_t n, uint8_t *out, int64_t on);
extern int64_t w10c_og_validate_cfg(uint8_t *cfg, int64_t cn, int64_t mode, int64_t has_state);
extern int64_t w10c_og_plan_op(int64_t op_kind, int64_t is_cuda, const uint8_t *slots, int64_t sn,
                               int64_t n_slots, const uint8_t *cfg, int64_t cn, uint8_t *out, int64_t on);
extern int64_t w10c_og_cpu_nonfinite(const uint8_t *grad, int64_t gn, int64_t grad_kind, int64_t numel);
extern int64_t w10c_og_adamw_scalars(const uint8_t *aux, int64_t an, const uint8_t *cfg, int64_t cn,
                                     int64_t flags_in, uint8_t *out, int64_t on);
extern int64_t w10c_og_cpu_adagrad(uint8_t *w, int64_t wn, const uint8_t *g, int64_t gn, uint8_t *s, int64_t sn,
                                   const uint8_t *cfg, int64_t cn, uint8_t *lanes, int64_t ln,
                                   int64_t inv_bits, int64_t gk_flags);
extern int64_t w10c_og_cpu_step_advance(uint8_t *state, int64_t sn, int64_t b1_bits, int64_t b2_bits);
extern int64_t w10c_og_poll_query(int64_t ticket, int64_t next_ticket, int64_t has_ring,
                                  const uint8_t *ticket_of, int64_t tn, uint8_t *out_slot, int64_t on);
extern int64_t w10c_og_poll_next(int64_t next_ticket, uint8_t *out_triple, int64_t on);

/* Tensor operands of a guarded AdamW step (state and inv may be NULL). */
typedef struct {
    RtSlot *p, *g, *m, *v, *flag, *state, *inv;
} RtOgAdamArgs;

/* Tensor operands of a guarded rowwise Adagrad step (inv may be NULL). */
typedef struct {
    RtSlot *w, *g, *s, *flag, *inv;
} RtOgAdagradArgs;

/* Per-session guard context: PTX module, pinned poll ring and telemetry. */
typedef struct {
    RtState *st;
    bool used;
    CUmodule mod;
    CUfunction fn_check, fn_adamw, fn_adagrad, fn_advance;
    CUresult (*ev_query)(CUevent);
    CUresult (*host_alloc)(void **, size_t, unsigned int);
    CUresult (*host_free)(void *);
    uint32_t *ring;      /* pinned (CUDA) or heap (CPU) verdict ring */
    bool ring_pinned;
    CUevent ev[RT_OG_RING];
    uint64_t ticket_of[RT_OG_RING];
    uint64_t next_ticket;
    void (*prior_teardown)(void *);
    uint64_t n_init, n_check, n_adamw, n_adagrad, n_advance, n_scale_set, n_dry;
    uint64_t n_polls, n_poll_ready, n_poll_pending, n_waits;
} RtOgCtx;

static RtOgCtx g_og_ctx[RT_OG_MAX_CTX];
static pthread_mutex_t g_og_mu = PTHREAD_MUTEX_INITIALIZER;

/* Pure-Alien PTX overlay (rt_cuda_optim_guard_ptx.h) is emitted at build time by
 * ext/ml/kernels/emit_ml_ptx.aln from ext/ml/kernels/emit_optim_guard.aln
 * (PTX 7.0, sm_80; all 4 guarded optimizer kernels; zero .local). */
#ifdef ALIEN_ML_HAVE_GENERATED_PTX
#include "rt_cuda_optim_guard_ptx.h"
#else
static const char RT_OG_PTX[] = "";
#endif

/* ------------------------------------------------------------------------- */
/* Context registry & helpers                                                 */
/* ------------------------------------------------------------------------- */

/* Sets errcode / errbuf and returns false. */
static bool rt_og_err(char *errcode, char *errbuf, size_t errsz, const char *code, const char *msg) {
    if (errcode) strcpy(errcode, code);
    if (errbuf && errsz > 0) snprintf(errbuf, errsz, "%s", msg);
    return false;
}
#define OG_E(c, m) rt_og_err(errcode, errbuf, errsz, (c), (m))

/* Packs an RtSlot* (possibly NULL) into a flat 32-byte W10cOgSlot descriptor.
 * meta bits 16..63 carry slot identity so 0-element CPU slot aliasing is detected even when ptr == 0. */
static W10cOgSlot rt_og_pack_slot(const RtSlot *s) {
    W10cOgSlot o;
    memset(&o, 0, sizeof(o));
    if (!s) return o;
    o.ptr = s->is_cuda ? (uint64_t)s->dev_ptr : (uint64_t)(uintptr_t)s->host_ptr;
    o.nbytes = (uint64_t)s->nbytes;
    o.numel = s->numel;
    o.meta = ((uint64_t)s->dtype & 0xffu) | ((uint64_t)(s->is_cuda ? 1u : 0u) << 8) |
             ((uint64_t)(s->is_mmap ? 1u : 0u) << 9) | ((uint64_t)(s->is_kv_pool ? 1u : 0u) << 10) |
             ((uint64_t)(rt_slot_is_readonly(s) ? 1u : 0u) << 11) | (UINT64_C(1) << 12) |
             (((uint64_t)(uintptr_t)s & UINT64_C(0xFFFFFFFFFFFF)) << 16);
    return o;
}

/* Packs token array t[0..n) into a contiguous buffer + u32 (off,len) spans (heap fallback for large tokens). */
static bool rt_og_pack_toks(char **t, int n, char *sbuf, size_t scap, char **pbuf, size_t *out_len,
                            uint32_t *spans, int max_n) {
    *pbuf = sbuf;
    *out_len = 0;
    if (n < 0 || n > max_n) return false;
    size_t tot = 0, off = 0;
    for (int i = 0; i < n; ++i) {
        size_t l = t[i] ? strlen(t[i]) : 0;
        if (l > 65536u || tot > 65536u - l) return false;
        spans[2 * i] = (uint32_t)tot;
        spans[2 * i + 1] = (uint32_t)l;
        tot += l;
    }
    char *dst = tot > scap ? (char *)malloc(tot ? tot : 1u) : sbuf;
    if (!dst) return false;
    *pbuf = dst;
    for (int i = 0; i < n; ++i) {
        size_t l = spans[2 * i + 1];
        if (l) memcpy(dst + off, t[i], l);
        off += l;
    }
    *out_len = tot;
    return true;
}

/* Finds (or, with create, claims) the session's guard context; NULL when the table is full. */
static RtOgCtx *rt_og_ctx(RtState *st, bool create) {
    RtOgCtx *found = NULL, *free_e = NULL;
    pthread_mutex_lock(&g_og_mu);
    for (int i = 0; i < RT_OG_MAX_CTX && !found; ++i) {
        if (g_og_ctx[i].used && g_og_ctx[i].st == st) found = &g_og_ctx[i];
        else if (!g_og_ctx[i].used && !free_e) free_e = &g_og_ctx[i];
    }
    if (!found && create && free_e) {
        memset(free_e, 0, sizeof(*free_e));
        free_e->used = true;
        free_e->st = st;
        found = free_e;
    }
    pthread_mutex_unlock(&g_og_mu);
    return found;
}

/* Releases a context's driver resources (only while the driver is still loaded) and its entry. */
static void rt_og_release(RtState *st, RtOgCtx *cx) {
    bool cap_blocked = st && (st->cu.is_capturing || st->cu.capture_stuck);
    bool live = st && st->cu.loaded && !st->poisoned && !cap_blocked;
    for (int i = 0; i < RT_OG_RING; ++i)
        if (cx->ev[i] && live && st->cu.cuEventDestroy_v2) (void)st->cu.cuEventDestroy_v2(cx->ev[i]);
    if (cx->ring) {
        if (cx->ring_pinned) {
            if (live && cx->host_free) (void)cx->host_free(cx->ring);
            else if (cap_blocked) (void)rt_cublas_defer_stuck_handle(cx->ring);
        } else {
            free(cx->ring);
        }
    }
    if (cx->mod) {
        if (live && st->cu.cuModuleUnload) (void)st->cu.cuModuleUnload(cx->mod);
        else if (cap_blocked) (void)rt_cublas_defer_stuck_handle((void *)cx->mod);
    }
    pthread_mutex_lock(&g_og_mu);
    memset(cx, 0, sizeof(*cx));
    pthread_mutex_unlock(&g_og_mu);
}

/* Late teardown hook: runs after every CUDA Graph is destroyed and every stream drained. */
static void rt_og_late_teardown(void *opaque) {
    RtState *st = (RtState *)opaque;
    RtOgCtx *cx = rt_og_ctx(st, false);
    st->cu.sampling_teardown = cx ? cx->prior_teardown : NULL;
    if (cx) rt_og_release(st, cx);
    if (st->cu.sampling_teardown) st->cu.sampling_teardown(st);
}

/* Session cleanup entry (rt_cleanup_all_ex): CPU / unloaded contexts go now, CUDA ones chain late. */
static void rt_og_chain_teardown(RtState *st) {
    RtOgCtx *cx = rt_og_ctx(st, false);
    if (!cx || st->cu.sampling_teardown == rt_og_late_teardown) return;
    if (!st->is_cuda || !st->cu.loaded) {
        rt_og_release(st, cx);
        return;
    }
    cx->prior_teardown = st->cu.sampling_teardown;
    st->cu.sampling_teardown = rt_og_late_teardown;
}

/* Loads the guard PTX module (never inside a capture: module loading is not a stream op). */
static bool rt_og_ensure_mod(RtState *st, RtOgCtx *cx, char *errcode, char *errbuf, size_t errsz) {
    if (cx->mod) return true;
    if (st->cu.is_capturing)
        return OG_E("ERR_INVALID_ARG",
                    "optim guard PTX not loaded yet: run a guard op once before CGRAPH_BEGIN");
    CUmodule mod = NULL;
    CUresult r = st->cu.cuModuleLoadDataEx(&mod, RT_OG_PTX, 0, NULL, NULL);
    if (r != CUDA_SUCCESS || !mod) {
        if (errcode) strcpy(errcode, "ERR_CUDA");
        snprintf(errbuf, errsz, "cuModuleLoadDataEx(optim guard) failed: %d", (int)r);
        return false;
    }
    bool ok = st->cu.cuModuleGetFunction(&cx->fn_check, mod, "alien_og_finite_check") == CUDA_SUCCESS &&
              st->cu.cuModuleGetFunction(&cx->fn_adamw, mod, "alien_og_adamw") == CUDA_SUCCESS &&
              st->cu.cuModuleGetFunction(&cx->fn_adagrad, mod, "alien_og_adagrad") == CUDA_SUCCESS &&
              st->cu.cuModuleGetFunction(&cx->fn_advance, mod, "alien_og_step_advance") == CUDA_SUCCESS;
    if (!ok) {
        (void)st->cu.cuModuleUnload(mod);
        return OG_E("ERR_CUDA", "cuModuleGetFunction(optim guard) failed");
    }
    cx->mod = mod;
    return true;
}

/* The session's context, with the PTX module loaded on CUDA. */
static RtOgCtx *rt_og_ready(RtState *st, char *errcode, char *errbuf, size_t errsz) {
    RtOgCtx *cx = rt_og_ctx(st, true);
    if (!cx) {
        OG_E("ERR_OOM", "optim guard context table full");
        return NULL;
    }
    if (st->poisoned) {
        OG_E("ERR_SESSION_POISONED", "session poisoned");
        return NULL;
    }
    if (st->is_cuda && (!st->cu.loaded || !st->cu.cuMemsetD32Async || !st->cu.cuMemcpyDtoDAsync_v2)) {
        OG_E("ERR_NO_CUDA", "CUDA backend without cuMemsetD32Async / cuMemcpyDtoDAsync");
        return NULL;
    }
    if (st->is_cuda && !rt_og_ensure_mod(st, cx, errcode, errbuf, errsz)) return NULL;
    return cx;
}

/* Pre-capture hook for plans: loads the module outside the capture; false leaves capture off. */
static bool rt_og_prepare_capture(RtState *st) {
    char ec[64] = {0}, eb[256] = {0};
    return rt_og_ready(st, ec, eb, sizeof(eb)) != NULL;
}

/* Literal AdamW hyperparameters are finite with betas in [0, 1), eps > 0 and lr, wd >= 0, all checked after
 * the f32 narrowing too (eps must not underflow to 0, lr / wd / the decay factor must not overflow). */
static bool rt_og_adam_cfg_ok(const RtOgCfg *c) {
    RtOgCfg tmp = *c;
    return w10c_og_validate_cfg((uint8_t *)&tmp, (int64_t)sizeof(tmp), 0, 0) != 0;
}

/* Fills the static-step bias terms of a validated config once (a plan op keeps them across runs). */
static void rt_og_prepare_bias(RtOgCfg *c, bool has_state) {
    (void)w10c_og_validate_cfg((uint8_t *)c, (int64_t)sizeof(*c), 1, has_state ? 1 : 0);
}

/* True when the prepared bias terms are usable in f32: a finite step size and a finite bc2s > 0. */
static bool rt_og_bias_ok(const RtOgCfg *c) {
    RtOgCfg tmp = *c;
    tmp.bias_ready = true;
    return w10c_og_validate_cfg((uint8_t *)&tmp, (int64_t)sizeof(tmp), 1, 1) != 0;
}

/* Literal Adagrad hyperparameters: lr, wd >= 0 and eps > 0, finite after the f32 narrowing too. */
static bool rt_og_adagrad_cfg_ok(const RtOgCfg *c) {
    RtOgCfg tmp = *c;
    return w10c_og_validate_cfg((uint8_t *)&tmp, (int64_t)sizeof(tmp), 3, 0) != 0;
}

/* Allocates / frees / writes the i32[1] verdict register (none when out_h is NULL). */
static bool rt_og_alloc_out(RtState *st, uint64_t *out_h, RtSlot **out, char *errcode, char *errbuf, size_t errsz) {
    *out = NULL;
    if (!out_h) return true;
    *out_h = 0;
    int slot = rt_alloc_slot_ex(st, DT_I32, 1, true, out_h, errbuf, errsz);
    if (slot < 0) return rt_og_err(errcode, NULL, 0, "ERR_OOM", "");
    *out = &st->slots[slot];
    return true;
}

/* Frees a verdict register allocated by a failing op. */
static void rt_og_drop_out(RtState *st, uint64_t *out_h) {
    if (out_h && *out_h) {
        rt_free_slot_idx(st, rt_handle_slot(*out_h));
        *out_h = 0;
    }
}

/* Writes v into a verdict register on either backend (async memset on CUDA). */
static bool rt_og_set_out(RtState *st, RtSlot *out, uint32_t v) {
    if (!out) return true;
    if (!st->is_cuda) {
        ((uint32_t *)out->host_ptr)[0] = v;
        return true;
    }
    return st->cu.cuMemsetD32Async(out->dev_ptr, v, 1, st->cu.stream) == CUDA_SUCCESS;
}

/* Launches one guard kernel on the compute stream. */
static bool rt_og_launch(RtState *st, CUfunction fn, unsigned gx, unsigned bx, void **params, const char *what,
                         char *errcode, char *errbuf, size_t errsz) {
    CUresult r = st->cu.cuLaunchKernel(fn, gx, 1u, 1u, bx, 1u, 1u, 0, st->cu.stream, params, NULL);
    if (r != CUDA_SUCCESS) {
        if (errcode) strcpy(errcode, "ERR_CUDA");
        snprintf(errbuf, errsz, "%s launch failed: %d", what, (int)r);
        return false;
    }
    st->cuda_launches++;
    return true;
}

/* Shared epilogue for guarded ops: drops out_h and sets default error on failure, else increments telemetry. */
static bool rt_og_finish(RtState *st, RtOgCtx *cx, bool ok, bool dry, uint64_t *out_h, uint64_t *counter,
                         const char *fallback_msg, char *errcode, char *errbuf, size_t errsz) {
    if (!ok) {
        rt_og_drop_out(st, out_h);
        if (!errcode || !errcode[0]) OG_E("ERR_CUDA", fallback_msg);
        return false;
    }
    if (dry) cx->n_dry++;
    else (*counter)++;
    return true;
}

/* ------------------------------------------------------------------------- */
/* Guarded ops (validation + CPU reference in w10c_og_* leaves)               */
/* ------------------------------------------------------------------------- */

/* Resets the flag to 0 (verdict register 0). */
static bool rt_og_finite_init(RtState *st, RtSlot *flag, uint64_t *out_h, char *errcode, char *errbuf, size_t errsz) {
    RtOgCtx *cx = rt_og_ready(st, errcode, errbuf, errsz);
    if (!cx) return false;
    W10cOgSlot sl = rt_og_pack_slot(flag);
    W10cOgPlan pl;
    if (w10c_og_plan_op(0, st->is_cuda ? 1 : 0, (const uint8_t *)&sl, (int64_t)sizeof(sl), 1, NULL, 0,
                        (uint8_t *)&pl, (int64_t)sizeof(pl)) != 0)
        return OG_E("BAD_DTYPE", "GRAD_FINITE_INIT flag must be a writable resident i32/u32 tensor");
    RtSlot *out = NULL;
    if (!rt_og_alloc_out(st, out_h, &out, errcode, errbuf, errsz)) return false;
    bool dry = st->is_cuda && st->plan_warmup_dry;
    bool ok = rt_og_set_out(st, out, 0u);
    if (ok && !dry) {
        if (st->is_cuda) ok = st->cu.cuMemsetD32Async(flag->dev_ptr, 0u, 1, st->cu.stream) == CUDA_SUCCESS;
        else ((uint32_t *)flag->host_ptr)[0] = 0u;
    }
    return rt_og_finish(st, cx, ok, dry, out_h, &cx->n_init, "GRAD_FINITE_INIT memset failed",
                        errcode, errbuf, errsz);
}

/* flag |= any non-finite element of grad; the verdict register is the flag after the check. */
static bool rt_og_finite_check(RtState *st, RtSlot *grad, RtSlot *flag, uint64_t *out_h,
                               char *errcode, char *errbuf, size_t errsz) {
    RtOgCtx *cx = rt_og_ready(st, errcode, errbuf, errsz);
    if (!cx) return false;
    W10cOgSlot sl[2] = {rt_og_pack_slot(grad), rt_og_pack_slot(flag)};
    W10cOgPlan pl;
    int64_t pr = w10c_og_plan_op(1, st->is_cuda ? 1 : 0, (const uint8_t *)sl, (int64_t)sizeof(sl), 2, NULL, 0,
                                 (uint8_t *)&pl, (int64_t)sizeof(pl));
    if (pr == -1) return OG_E("BAD_DTYPE", "GRAD_FINITE_CHECK needs f32/bf16/f16 grad and writable i32/u32 flag");
    if (pr != 0) return OG_E("BAD_ARG", "GRAD_FINITE_CHECK grad aliases its flag");
    RtSlot *out = NULL;
    if (!rt_og_alloc_out(st, out_h, &out, errcode, errbuf, errsz)) return false;
    bool dry = st->is_cuda && st->plan_warmup_dry, ok = true;
    if (!st->is_cuda) {
        int64_t nf = w10c_og_cpu_nonfinite((const uint8_t *)grad->host_ptr, (int64_t)grad->nbytes,
                                           pl.grad_kind, grad->numel);
        if (nf < 0) {
            OG_E("ERR_INVALID_ARG", "GRAD_FINITE_CHECK CPU finiteness scan rejected buffer");
            ok = false;
        } else {
            if (nf > 0) ((uint32_t *)flag->host_ptr)[0] = 1u;
            ok = rt_og_set_out(st, out, ((const uint32_t *)flag->host_ptr)[0]);
        }
    } else if (dry) {
        ok = rt_og_set_out(st, out, 0u);
    } else {
        if (grad->numel > 0) {
            uint64_t nw = (uint64_t)pl.nw, nw4 = (uint64_t)pl.nw4;
            uint32_t mlo = (uint32_t)pl.mlo, mhi = (uint32_t)pl.mhi, odd = (uint32_t)pl.odd;
            CUdeviceptr src = grad->dev_ptr, fp = flag->dev_ptr;
            void *params[7] = {&src, &nw, &nw4, &mlo, &mhi, &odd, &fp};
            ok = rt_og_launch(st, cx->fn_check, (unsigned)pl.grid_x, RT_OG_THREADS, params, "GRAD_FINITE_CHECK",
                              errcode, errbuf, errsz);
        }
        if (ok && out)
            ok = st->cu.cuMemcpyDtoDAsync_v2(out->dev_ptr, flag->dev_ptr, 4, st->cu.stream) == CUDA_SUCCESS;
    }
    return rt_og_finish(st, cx, ok, dry, out_h, &cx->n_check, "GRAD_FINITE_CHECK enqueue failed",
                        errcode, errbuf, errsz);
}

/* The CPU reference must round every mul / add separately like the PTX (mul.rn / add.rn never fuse):
 * an earlier push / pop of GCC optimize options can leave -ffp-contract=fast in effect for this
 * translation unit, so contraction is switched off explicitly from the CPU optimizer kernels to the end of the header. */
#if defined(__clang__)
#pragma STDC FP_CONTRACT OFF
#elif defined(__GNUC__)
#pragma GCC push_options
#pragma GCC optimize("fp-contract=off")
#endif

/* Widens one IEEE-754 f16 bit pattern to f32 (inline fast path for normals/zero, exact fallback otherwise). */
static inline float rt_og_f16_fast(uint16_t h) {
    uint32_t a = (uint32_t)(h & 0x7fffu);
    if ((uint32_t)(a - 0x0400u) >= 0x7800u && a != 0u) return rt_f16_to_f32(h);
    uint32_t u = (((uint32_t)(h & 0x8000u)) << 16) | (a ? ((a << 13) + 0x38000000u) : 0u);
    float f;
    memcpy(&f, &u, 4);
    return f;
}

/* CPU AdamW specialized kernel body: one rounding per operation in the CUDA kernel's order. */
static inline void rt_og_cpu_adamw_kind(const RtOgAdamArgs *a, const W10cOgAdamScalars *sc, RtDtype gdt) {
    float *restrict P = (float *)a->p->host_ptr;
    float *restrict M = (float *)a->m->host_ptr;
    float *restrict V = (float *)a->v->host_ptr;
    const void *restrict G = a->g->host_ptr;
    const int64_t n = a->p->numel;
    const float b1 = sc->b1, omb1 = sc->omb1, b2 = sc->b2, omb2 = sc->omb2;
    const float eps = sc->eps, decay = sc->decay, ss = sc->ss, bc2s = sc->bc2s, inv = sc->inv;
    const bool use_inv = (sc->flags & 1u) != 0u, has_wd = (sc->flags & 2u) != 0u;
    for (int64_t i = 0; i < n; ++i) {
        float g;
        if (gdt == DT_BF16) g = rt_bf16_to_f32(((const uint16_t *)G)[i]);
        else if (gdt == DT_F16) g = rt_og_f16_fast(((const uint16_t *)G)[i]);
        else g = ((const float *)G)[i];
        if (use_inv) g = g * inv;
        float p = P[i];
        if (has_wd) p = p * decay;
        float m = (b1 * M[i]) + (omb1 * g);
        float v = (b2 * V[i]) + (omb2 * (g * g));
        float d = (sqrtf(v) / bc2s) + eps;
        P[i] = p - (ss * (m / d));
        M[i] = m;
        V[i] = v;
    }
}

#if defined(__GNUC__) || defined(__clang__)
#define RT_OG_NOINLINE __attribute__((noinline))
#else
#define RT_OG_NOINLINE
#endif

static RT_OG_NOINLINE void rt_og_adamw_f32(const RtOgAdamArgs *a, const W10cOgAdamScalars *sc) {
    rt_og_cpu_adamw_kind(a, sc, DT_F32);
}

static RT_OG_NOINLINE void rt_og_adamw_bf16(const RtOgAdamArgs *a, const W10cOgAdamScalars *sc) {
    rt_og_cpu_adamw_kind(a, sc, DT_BF16);
}

static RT_OG_NOINLINE void rt_og_adamw_f16(const RtOgAdamArgs *a, const W10cOgAdamScalars *sc) {
    rt_og_cpu_adamw_kind(a, sc, DT_F16);
}
#undef RT_OG_NOINLINE

/* CPU AdamW element loop: dispatches per grad dtype into compact unswitchable kernels. */
static void rt_og_cpu_adamw(const RtOgAdamArgs *a, const W10cOgAdamScalars *sc) {
    if (a->g->dtype == DT_F32) rt_og_adamw_f32(a, sc);
    else if (a->g->dtype == DT_BF16) rt_og_adamw_bf16(a, sc);
    else rt_og_adamw_f16(a, sc);
}

/* CPU rowwise Adagrad BF16 fast path: lets the host C compiler emit 256-bit AVX2 widening. */
static void rt_og_cpu_adagrad_bf16(const RtOgAdagradArgs *a, const RtOgCfg *c, bool use_inv, float inv) {
    float *W = (float *)a->w->host_ptr, *S = (float *)a->s->host_ptr;
    const uint16_t *G = (const uint16_t *)a->g->host_ptr;
    const float lr = (float)c->lr, wd = (float)c->wd, eps = (float)c->eps, df = (float)c->D;
    const bool has_wd = c->wd != 0.0;
    for (int64_t r = 0; r < c->V; ++r) {
        float lanes[32] = {0}, tmp[32];
        int64_t base = r * c->D;
        for (int64_t d = 0; d < c->D; ++d) {
            float g = rt_bf16_to_f32(G[base + d]);
            if (use_inv) g = g * inv;
            if (has_wd) g = g + (wd * W[base + d]);
            lanes[d & 31] = lanes[d & 31] + (g * g);
        }
        for (int k = 16; k >= 1; k >>= 1) {
            for (int i = 0; i < 32; ++i) tmp[i] = lanes[i] + lanes[i ^ k];
            memcpy(lanes, tmp, sizeof(lanes));
        }
        float s2 = S[r] + (lanes[0] / df);
        float scale = lr / (sqrtf(s2) + eps);
        for (int64_t d = 0; d < c->D; ++d) {
            float g = rt_bf16_to_f32(G[base + d]);
            if (use_inv) g = g * inv;
            float w = W[base + d];
            if (has_wd) g = g + (wd * w);
            W[base + d] = w - (g * scale);
        }
        S[r] = s2;
    }
}

/* Guarded AdamW step: a strict no-op (every operand bit for bit unchanged) when flag != 0. */
static bool rt_og_adamw(RtState *st, const RtOgAdamArgs *a, const RtOgCfg *cfg, uint64_t *out_h,
                        char *errcode, char *errbuf, size_t errsz) {
    RtOgCtx *cx = rt_og_ready(st, errcode, errbuf, errsz);
    if (!cx) return false;
    RtOgCfg c = *cfg;
    int64_t cr = w10c_og_validate_cfg((uint8_t *)&c, (int64_t)sizeof(c), 2, a->state ? 1 : 0);
    if (cr == -1) return OG_E("BAD_ARG", "ADAMW_STEP_GUARDED bad hyperparameters or step");
    if (cr == -2) return OG_E("BAD_ARG", "ADAMW_STEP_GUARDED bias-corrected step size overflows f32");
    W10cOgSlot sl[7] = {rt_og_pack_slot(a->p), rt_og_pack_slot(a->g), rt_og_pack_slot(a->m), rt_og_pack_slot(a->v),
                        rt_og_pack_slot(a->flag), rt_og_pack_slot(a->state), rt_og_pack_slot(a->inv)};
    W10cOgPlan pl;
    int64_t pr = w10c_og_plan_op(2, st->is_cuda ? 1 : 0, (const uint8_t *)sl, (int64_t)sizeof(sl), 7,
                                 (const uint8_t *)&c, (int64_t)sizeof(c), (uint8_t *)&pl, (int64_t)sizeof(pl));
    if (pr == -1) return OG_E("BAD_DTYPE", "ADAMW_STEP_GUARDED invalid operand dtype/backend/alignment");
    if (pr == -2) return OG_E("SHAPE_MISMATCH", "ADAMW_STEP_GUARDED param/grad/m/v sizes differ");
    if (pr != 0) return OG_E("BAD_ARG", "ADAMW_STEP_GUARDED updated tensors alias");
    RtSlot *out = NULL;
    if (!rt_og_alloc_out(st, out_h, &out, errcode, errbuf, errsz)) return false;
    bool dry = st->is_cuda && st->plan_warmup_dry, ok = true;
    if (!st->is_cuda) {
        uint32_t f = ((const uint32_t *)a->flag->host_ptr)[0];
        (void)rt_og_set_out(st, out, f);
        if (f == 0u) {
            uint8_t aux[24] = {0};
            if (a->state) memcpy(aux, (const uint8_t *)a->state->host_ptr + 8, 16);
            if (a->inv) memcpy(aux + 16, a->inv->host_ptr, 4);
            int64_t fl = (a->state ? 1 : 0) | (a->inv ? 2 : 0);
            W10cOgAdamScalars sc;
            if (w10c_og_adamw_scalars(aux, 24, (const uint8_t *)&c, (int64_t)sizeof(c), fl,
                                      (uint8_t *)&sc, (int64_t)sizeof(sc)) <= 0) {
                OG_E("ERR_INVALID_ARG", "ADAMW_STEP_GUARDED scalar preparation failed");
                ok = false;
            } else {
                rt_og_cpu_adamw(a, &sc);
            }
        }
    } else if (dry) {
        ok = rt_og_set_out(st, out, 0u);
    } else {
        W10cOgAdamScalars sc;
        if (w10c_og_adamw_scalars(NULL, 0, (const uint8_t *)&c, (int64_t)sizeof(c), 0,
                                  (uint8_t *)&sc, (int64_t)sizeof(sc)) <= 0) {
            OG_E("ERR_INVALID_ARG", "ADAMW_STEP_GUARDED CUDA scalar preparation failed");
            ok = false;
        } else {
            CUdeviceptr pp = a->p->dev_ptr, pg = a->g->dev_ptr, pm = a->m->dev_ptr, pv = a->v->dev_ptr;
            CUdeviceptr pf = a->flag->dev_ptr, po = out ? out->dev_ptr : 0;
            CUdeviceptr ps = a->state ? a->state->dev_ptr : 0, pi = a->inv ? a->inv->dev_ptr : 0;
            uint64_t n = (uint64_t)a->p->numel;
            uint32_t kind = (uint32_t)pl.grad_kind, use_inv = (uint32_t)pl.use_inv, has_wd = (uint32_t)pl.has_wd;
            float inv_lit = sc.inv, ss = sc.ss, bc2s = sc.bc2s;
            double lr = c.lr, b1d = c.beta1, b2d = c.beta2;
            float b1 = sc.b1, omb1 = sc.omb1, b2 = sc.b2, omb2 = sc.omb2, eps = sc.eps, decay = sc.decay;
            void *params[24] = {&pp, &pg, &pm, &pv, &n, &kind, &pf, &po, &ps, &pi, &inv_lit, &use_inv, &has_wd,
                                &lr, &b1d, &b2d, &b1, &omb1, &b2, &omb2, &eps, &decay, &ss, &bc2s};
            ok = rt_og_launch(st, cx->fn_adamw, (unsigned)pl.grid_x, RT_OG_THREADS, params, "ADAMW_STEP_GUARDED",
                              errcode, errbuf, errsz);
        }
    }
    return rt_og_finish(st, cx, ok, dry, out_h, &cx->n_adamw, "ADAMW_STEP_GUARDED enqueue failed",
                        errcode, errbuf, errsz);
}

/* Guarded rowwise Adagrad: sum[v] += mean_d(g_eff^2), w -= lr * g_eff / (sqrt(sum) + eps); no-op on flag != 0. */
static bool rt_og_adagrad(RtState *st, const RtOgAdagradArgs *a, const RtOgCfg *c, uint64_t *out_h,
                          char *errcode, char *errbuf, size_t errsz) {
    RtOgCtx *cx = rt_og_ready(st, errcode, errbuf, errsz);
    if (!cx) return false;
    if (!rt_og_adagrad_cfg_ok(c)) return OG_E("BAD_ARG", "ROWWISE_ADAGRAD_GUARDED bad hyperparameters");
    W10cOgSlot sl[5] = {rt_og_pack_slot(a->w), rt_og_pack_slot(a->g), rt_og_pack_slot(a->s),
                        rt_og_pack_slot(a->flag), rt_og_pack_slot(a->inv)};
    W10cOgPlan pl;
    int64_t pr = w10c_og_plan_op(3, st->is_cuda ? 1 : 0, (const uint8_t *)sl, (int64_t)sizeof(sl), 5,
                                 (const uint8_t *)c, (int64_t)sizeof(*c), (uint8_t *)&pl, (int64_t)sizeof(pl));
    if (pr == -1) return OG_E("BAD_DTYPE", "ROWWISE_ADAGRAD_GUARDED invalid operand dtype/backend/alignment");
    if (pr == -2) return OG_E("SHAPE_MISMATCH", "ROWWISE_ADAGRAD_GUARDED weight/grad [V, D] / sum [V] mismatch");
    if (pr != 0) return OG_E("BAD_ARG", "ROWWISE_ADAGRAD_GUARDED updated tensors alias");
    RtSlot *out = NULL;
    if (!rt_og_alloc_out(st, out_h, &out, errcode, errbuf, errsz)) return false;
    bool dry = st->is_cuda && st->plan_warmup_dry, ok = true;
    if (!st->is_cuda) {
        uint32_t f = ((const uint32_t *)a->flag->host_ptr)[0];
        (void)rt_og_set_out(st, out, f);
        if (f == 0u) {
            if (pl.grad_kind == 1) {
                bool use_inv = a->inv || c->has_inv_lit;
                float inv = a->inv ? ((const float *)a->inv->host_ptr)[0] : c->has_inv_lit ? c->inv_lit : 1.0f;
                rt_og_cpu_adagrad_bf16(a, c, use_inv, inv);
            } else {
                uint8_t lanes[128];
                uint32_t ib = 0;
                if (a->inv) memcpy(&ib, a->inv->host_ptr, 4);
                if (w10c_og_cpu_adagrad((uint8_t *)a->w->host_ptr, (int64_t)a->w->nbytes,
                                        (const uint8_t *)a->g->host_ptr, (int64_t)a->g->nbytes,
                                        (uint8_t *)a->s->host_ptr, (int64_t)a->s->nbytes,
                                        (const uint8_t *)c, (int64_t)sizeof(*c), lanes, 128,
                                        (int64_t)ib, pl.grad_kind | (a->inv ? 16 : 0)) <= 0) {
                    OG_E("ERR_INVALID_ARG", "ROWWISE_ADAGRAD_GUARDED CPU update rejected buffer");
                    ok = false;
                }
            }
        }
    } else if (dry) {
        ok = rt_og_set_out(st, out, 0u);
    } else {
        CUdeviceptr pw = a->w->dev_ptr, pg = a->g->dev_ptr, ps = a->s->dev_ptr, pf = a->flag->dev_ptr;
        CUdeviceptr po = out ? out->dev_ptr : 0, pi = a->inv ? a->inv->dev_ptr : 0;
        uint64_t V = (uint64_t)c->V, D = (uint64_t)c->D;
        uint32_t kind = (uint32_t)pl.grad_kind, use_inv = (uint32_t)pl.use_inv, has_wd = (uint32_t)pl.has_wd;
        float inv_lit = c->has_inv_lit ? c->inv_lit : 1.0f, lr = (float)c->lr, wd = (float)c->wd, eps = (float)c->eps;
        float df = (float)c->D;
        void *params[16] = {&pw, &pg, &ps, &V, &D, &kind, &pf, &po, &pi, &inv_lit, &use_inv, &has_wd, &lr, &wd, &eps, &df};
        ok = rt_og_launch(st, cx->fn_adagrad, (unsigned)pl.grid_x, RT_OG_THREADS, params, "ROWWISE_ADAGRAD_GUARDED",
                          errcode, errbuf, errsz);
    }
    return rt_og_finish(st, cx, ok, dry, out_h, &cx->n_adagrad, "ROWWISE_ADAGRAD_GUARDED enqueue failed",
                        errcode, errbuf, errsz);
}

/* state = {t + 1, b1^t * b1, b2^t * b2} when flag == 0 (applied step); unchanged otherwise. */
static bool rt_og_step_advance(RtState *st, RtSlot *flag, RtSlot *state, double b1, double b2, uint64_t *out_h,
                               char *errcode, char *errbuf, size_t errsz) {
    RtOgCtx *cx = rt_og_ready(st, errcode, errbuf, errsz);
    if (!cx) return false;
    W10cOgSlot sl[2] = {rt_og_pack_slot(flag), rt_og_pack_slot(state)};
    W10cOgPlan pl;
    int64_t pr = w10c_og_plan_op(4, st->is_cuda ? 1 : 0, (const uint8_t *)sl, (int64_t)sizeof(sl), 2, NULL, 0,
                                 (uint8_t *)&pl, (int64_t)sizeof(pl));
    if (pr == -1) return OG_E("BAD_DTYPE", "GRAD_GUARD_STEP_ADVANCE needs i32/u32 flag and writable f64[3] state");
    RtOgCfg bc;
    memset(&bc, 0, sizeof(bc));
    bc.beta1 = b1;
    bc.beta2 = b2;
    if (pr != 0 || w10c_og_validate_cfg((uint8_t *)&bc, (int64_t)sizeof(bc), 4, 0) == 0)
        return OG_E("BAD_ARG", "GRAD_GUARD_STEP_ADVANCE bad betas or aliasing flag/state");
    RtSlot *out = NULL;
    if (!rt_og_alloc_out(st, out_h, &out, errcode, errbuf, errsz)) return false;
    bool dry = st->is_cuda && st->plan_warmup_dry, ok = true;
    if (!st->is_cuda) {
        uint32_t f = ((const uint32_t *)flag->host_ptr)[0];
        (void)rt_og_set_out(st, out, f);
        if (f == 0u) {
            int64_t b1b = 0, b2b = 0;
            memcpy(&b1b, &b1, 8);
            memcpy(&b2b, &b2, 8);
            if (w10c_og_cpu_step_advance((uint8_t *)state->host_ptr, (int64_t)state->nbytes, b1b, b2b) <= 0) {
                OG_E("ERR_INVALID_ARG", "GRAD_GUARD_STEP_ADVANCE CPU advance rejected buffer");
                ok = false;
            }
        }
    } else if (dry) {
        ok = rt_og_set_out(st, out, 0u);
    } else {
        CUdeviceptr pf = flag->dev_ptr, ps = state->dev_ptr, po = out ? out->dev_ptr : 0;
        void *params[5] = {&pf, &ps, &po, &b1, &b2};
        ok = rt_og_launch(st, cx->fn_advance, 1u, 1u, params, "GRAD_GUARD_STEP_ADVANCE", errcode, errbuf, errsz);
    }
    return rt_og_finish(st, cx, ok, dry, out_h, &cx->n_advance, "GRAD_GUARD_STEP_ADVANCE enqueue failed",
                        errcode, errbuf, errsz);
}

/* Sets a resident f32[1] inverse scale without a host join (stream-ordered memset on CUDA). */
static bool rt_og_scale_set(RtState *st, RtSlot *inv, double value, char *errcode, char *errbuf, size_t errsz) {
    RtOgCtx *cx = rt_og_ready(st, errcode, errbuf, errsz);
    if (!cx) return false;
    W10cOgSlot sl = rt_og_pack_slot(inv);
    W10cOgPlan pl;
    RtOgCfg sc;
    memset(&sc, 0, sizeof(sc));
    sc.lr = value;
    if (w10c_og_plan_op(5, st->is_cuda ? 1 : 0, (const uint8_t *)&sl, (int64_t)sizeof(sl), 1, NULL, 0,
                        (uint8_t *)&pl, (int64_t)sizeof(pl)) != 0 ||
        w10c_og_validate_cfg((uint8_t *)&sc, (int64_t)sizeof(sc), 5, 0) == 0)
        return OG_E("BAD_ARG", "GRAD_GUARD_SCALE_SET needs a writable f32 tensor and a finite value > 0");
    if (!st->is_cuda) {
        ((float *)inv->host_ptr)[0] = sc.inv_lit;
    } else {
        uint32_t bits = 0;
        memcpy(&bits, &sc.inv_lit, sizeof(bits));
        if (st->cu.cuMemsetD32Async(inv->dev_ptr, bits, 1, st->cu.stream) != CUDA_SUCCESS)
            return OG_E("ERR_CUDA", "GRAD_GUARD_SCALE_SET memset failed");
    }
    cx->n_scale_set++;
    return true;
}

/* ------------------------------------------------------------------------- */
/* Non-blocking delayed verdict poll                                          */
/* ------------------------------------------------------------------------- */

/* Allocates the verdict ring (pinned on CUDA so the D2H copy is truly asynchronous) and its events. */
static bool rt_og_ring_ready(RtState *st, RtOgCtx *cx, char *errcode, char *errbuf, size_t errsz) {
    if (cx->ring) return true;
    if (!st->is_cuda) {
        cx->ring = (uint32_t *)calloc(RT_OG_RING, sizeof(uint32_t));
        return cx->ring ? true : OG_E("ERR_OOM", "poll ring allocation failed");
    }
    if (!cx->host_alloc) {
        rt_cuda_load_opt_sym(st->cu.dl_handle, "cuMemHostAlloc", &cx->host_alloc);
        rt_cuda_load_opt_sym(st->cu.dl_handle, "cuMemFreeHost", &cx->host_free);
        rt_cuda_load_opt_sym(st->cu.dl_handle, "cuEventQuery", &cx->ev_query);
    }
    if (!cx->host_alloc || !cx->host_free || !cx->ev_query || !st->cu.cuMemcpyDtoHAsync_v2)
        return OG_E("ERR_UNSUPPORTED", "driver lacks cuMemHostAlloc / cuEventQuery");
    int created = 0;
    for (; created < RT_OG_RING; ++created) {
        if (st->cu.cuEventCreate(&cx->ev[created], 0x2u /* CU_EVENT_DISABLE_TIMING */) != CUDA_SUCCESS) break;
    }
    void *p = NULL;
    if (created < RT_OG_RING || cx->host_alloc(&p, RT_OG_RING * sizeof(uint32_t), 0u) != CUDA_SUCCESS || !p) {
        for (int j = 0; j < created; ++j) (void)st->cu.cuEventDestroy_v2(cx->ev[j]);
        memset(cx->ev, 0, sizeof(cx->ev));
        return OG_E(created < RT_OG_RING ? "ERR_CUDA" : "ERR_OOM",
                    created < RT_OG_RING ? "poll event creation failed" : "pinned poll ring allocation failed");
    }
    memset(p, 0, RT_OG_RING * sizeof(uint32_t));
    cx->ring = (uint32_t *)p;
    cx->ring_pinned = true;
    return true;
}

/* Verdict of a ticket without blocking: 0 / 1 ready, 2 pending, 3 expired or unknown, -1 driver error. */
static int rt_og_poll_state(RtState *st, RtOgCtx *cx, uint64_t ticket, bool wait) {
    int64_t slot_idx = 0;
    if (w10c_og_poll_query((int64_t)ticket, (int64_t)cx->next_ticket, cx->ring ? 1 : 0,
                           (const uint8_t *)cx->ticket_of, (int64_t)sizeof(cx->ticket_of),
                           (uint8_t *)&slot_idx, 8) != 0)
        return 3;
    unsigned e = (unsigned)slot_idx;
    if (st->is_cuda) {
        CUresult r;
        if (wait) {
            r = st->cu.cuEventSynchronize(cx->ev[e]);
            cx->n_waits++;
            if (r == CUDA_SUCCESS) st->cuda_syncs++;
        } else {
            r = cx->ev_query(cx->ev[e]);
        }
        if (r == (CUresult)600 /* CUDA_ERROR_NOT_READY */) {
            cx->n_poll_pending++;
            return 2;
        }
        if (r != CUDA_SUCCESS) {
            st->poisoned = true;
            return -1;
        }
    }
    cx->n_poll_ready++;
    return __atomic_load_n(&cx->ring[e], __ATOMIC_ACQUIRE) != 0u ? 1 : 0;
}

/* Formats a poll state for the wire. */
static const char *rt_og_state_name(int s) {
    static const char *const nm[5] = {"0", "1", "pending", "expired", "error"};
    return (s >= 0 && s <= 3) ? nm[s] : nm[4];
}

/* Queues the D2H copy of flag[0] into the next ring slot plus its event; returns the new ticket. */
static bool rt_og_poll_async(RtState *st, RtSlot *flag, uint64_t *ticket, uint64_t *prev_ticket,
                             char *errcode, char *errbuf, size_t errsz) {
    RtOgCtx *cx = rt_og_ready(st, errcode, errbuf, errsz);
    if (!cx) return false;
    W10cOgSlot sl = rt_og_pack_slot(flag);
    W10cOgPlan pl;
    if (w10c_og_plan_op(6, st->is_cuda ? 1 : 0, (const uint8_t *)&sl, (int64_t)sizeof(sl), 1, NULL, 0,
                        (uint8_t *)&pl, (int64_t)sizeof(pl)) != 0)
        return OG_E("BAD_DTYPE", "GRAD_FINITE_POLL_ASYNC flag must be i32/u32");
    if (st->is_cuda && st->cu.is_capturing)
        return OG_E("ERR_INVALID_ARG", "GRAD_FINITE_POLL_ASYNC is not allowed during capture");
    if (!rt_og_ring_ready(st, cx, errcode, errbuf, errsz)) return false;
    int64_t tr[3] = {0, 0, 0};
    if (w10c_og_poll_next((int64_t)cx->next_ticket, (uint8_t *)tr, 24) <= 0)
        return OG_E("ERR_INVALID_ARG", "GRAD_FINITE_POLL_ASYNC next ticket allocation failed");
    uint64_t t = (uint64_t)tr[0];
    unsigned e = (unsigned)tr[1];
    if (st->is_cuda) {
        if (st->cu.cuMemcpyDtoHAsync_v2(&cx->ring[e], flag->dev_ptr, 4, st->cu.stream) != CUDA_SUCCESS ||
            st->cu.cuEventRecord(cx->ev[e], st->cu.stream) != CUDA_SUCCESS) {
            st->poisoned = true;
            return OG_E("ERR_CUDA", "GRAD_FINITE_POLL_ASYNC enqueue failed");
        }
    } else {
        cx->ring[e] = ((const uint32_t *)flag->host_ptr)[0];
    }
    cx->ticket_of[e] = t;
    cx->next_ticket = t;
    cx->n_polls++;
    *ticket = t;
    *prev_ticket = (uint64_t)tr[2];
    return true;
}

/* ------------------------------------------------------------------------- */
/* Token parsing shared by top-level verbs and the plan parser                */
/* ------------------------------------------------------------------------- */

/* Parses an f64 literal (decimal or 0x hex bits). */
static bool rt_og_f64(const char *tok, double *out) {
    AlienArg a;
    if (!rt_parse_scalar_val(DT_F64, tok, &a)) return false;
    *out = a.val.f64;
    return true;
}

/* Parses a literal inverse scale (a ref token is the caller's job). */
static bool rt_og_parse_inv_lit(const char *t, RtOgCfg *c) {
    double v = 0.0;
    if (!rt_og_f64(t, &v)) return false;
    c->has_inv_lit = true;
    c->inv_lit = (float)v;
    return true;
}

/* Records an error and returns -1 for the verb dispatcher. */
static int rt_og_fail(char *errcode, char *errbuf, size_t errsz, const char *code, const char *msg) {
    rt_og_err(errcode, errbuf, errsz, code, msg);
    return -1;
}
#define OG_F(c, m) rt_og_fail(errcode, errbuf, errsz, (c), (m))

/* Extension dispatcher: 0 = not a guard verb, 1 = OK (payload set), -1 = error. */
static int rt_og_try_dispatch(RtState *st, const char *verb, char **toks, int ntoks, char *payload, size_t psz,
                              char *errcode, char *errbuf, size_t errsz) {
    int64_t vid = w10c_og_classify_verb((const uint8_t *)verb, (int64_t)strlen(verb), (int64_t)ntoks);
    if (vid == 0) return 0;
    payload[0] = '\0';
    if (vid < 0) return OG_F("ERR_PARSE", vid == -1 ? "unknown optim guard verb" : "optim guard wrong argument count");
    if (vid == 10) {
        RtOgCtx z, *cx = rt_og_ctx(st, false);
        memset(&z, 0, sizeof(z));
        if (!cx) cx = &z;
        snprintf(payload, psz,
                 "inits=%" PRIu64 " checks=%" PRIu64 " adamw=%" PRIu64 " adagrad=%" PRIu64 " advances=%" PRIu64
                 " scale_sets=%" PRIu64 " dry=%" PRIu64 " polls=%" PRIu64 " poll_ready=%" PRIu64 " poll_pending=%" PRIu64
                 " poll_waits=%" PRIu64 " module=%d pinned=%d",
                 cx->n_init, cx->n_check, cx->n_adamw, cx->n_adagrad, cx->n_advance, cx->n_scale_set, cx->n_dry,
                 cx->n_polls, cx->n_poll_ready, cx->n_poll_pending, cx->n_waits, cx->mod ? 1 : 0, cx->ring_pinned ? 1 : 0);
        return 1;
    }
    char **t = toks + 3;
    int n = ntoks - 3;
    RtOgCfg c;
    memset(&c, 0, sizeof(c));
    /* Parse f64 scalars first on AdamW / Adagrad / Advance / ScaleSet to preserve ERR_PARSE precedence. */
    if (vid == 3 && (!rt_og_f64(t[5], &c.lr) || !rt_og_f64(t[6], &c.beta1) || !rt_og_f64(t[7], &c.beta2) ||
                     !rt_og_f64(t[8], &c.eps) || !rt_og_f64(t[9], &c.wd)))
        return OG_F("ERR_PARSE", "ADAMW_STEP_GUARDED bad hyperparameters");
    if (vid == 4 && (!rt_og_f64(t[6], &c.lr) || !rt_og_f64(t[7], &c.wd) || !rt_og_f64(t[8], &c.eps)))
        return OG_F("ERR_PARSE", "ROWWISE_ADAGRAD_GUARDED bad hyperparameters");
    if ((vid == 5 && (!rt_og_f64(t[2], &c.beta1) || !rt_og_f64(t[3], &c.beta2))) ||
        (vid == 6 && !rt_og_f64(t[1], &c.lr)))
        return OG_F("ERR_PARSE", "optim guard bad scalar argument");
    char tbuf[512], *pbuf = tbuf;
    size_t tlen = 0;
    uint32_t spans[24] = {0};
    W10cOgCmd cmd = {0};
    if (!rt_og_pack_toks(t, n, tbuf, sizeof(tbuf), &pbuf, &tlen, spans, 12)) {
        if (pbuf != tbuf) free(pbuf);
        return OG_F("ERR_PARSE", "optim guard token length exceeds limit");
    }
    int64_t pr = w10c_og_parse_cmd(vid, (const uint8_t *)pbuf, (int64_t)tlen, (const uint8_t *)spans,
                                   (int64_t)sizeof(spans), n, (uint8_t *)&cmd, (int64_t)sizeof(cmd));
    if (pbuf != tbuf) free(pbuf);
    if (pr == -2) return OG_F("ERR_STALE_HANDLE", "optim guard invalid handle");
    if (pr < 0 && vid != 3) return OG_F("ERR_PARSE", "optim guard parse error");
    RtSlot *hs[7] = {0};
    for (int i = 0; i < 7; ++i)
        if (cmd.h[i]) hs[i] = rt_lookup_handle(st, cmd.h[i]);
    if (vid == 1) {
        if (!hs[0]) return OG_F("ERR_STALE_HANDLE", "GRAD_FINITE_INIT stale handle");
        return rt_og_finite_init(st, hs[0], NULL, errcode, errbuf, errsz) ? 1 : -1;
    }
    if (vid == 2) {
        if (!hs[0] || !hs[1]) return OG_F("ERR_STALE_HANDLE", "GRAD_FINITE_CHECK stale handle");
        return rt_og_finite_check(st, hs[0], hs[1], NULL, errcode, errbuf, errsz) ? 1 : -1;
    }
    if (vid == 3) {
        bool sr = (cmd.ref_mask & 1) != 0, ir = (cmd.ref_mask & 2) != 0;
        RtOgAdamArgs a = {hs[0], hs[1], hs[2], hs[3], hs[4], sr ? hs[5] : NULL, ir ? hs[6] : NULL};
        if (!a.p || !a.g || !a.m || !a.v || !a.flag || (sr && !a.state) || (ir && !a.inv))
            return OG_F("ERR_STALE_HANDLE", "ADAMW_STEP_GUARDED stale handle");
        c.step = cmd.i0;
        if (pr < 0 || (n == 12 && !ir && !rt_og_parse_inv_lit(t[11], &c)))
            return OG_F("ERR_PARSE", "ADAMW_STEP_GUARDED bad step or inv_scale");
        return rt_og_adamw(st, &a, &c, NULL, errcode, errbuf, errsz) ? 1 : -1;
    }
    if (vid == 4) {
        bool ir = (cmd.ref_mask & 2) != 0;
        c.V = cmd.i0;
        c.D = cmd.i1;
        RtOgAdagradArgs a = {hs[0], hs[1], hs[2], hs[3], ir ? hs[6] : NULL};
        if (!a.w || !a.g || !a.s || !a.flag || (ir && !a.inv))
            return OG_F("ERR_STALE_HANDLE", "ROWWISE_ADAGRAD_GUARDED stale handle");
        if (n == 10 && !ir && !rt_og_parse_inv_lit(t[9], &c))
            return OG_F("ERR_PARSE", "ROWWISE_ADAGRAD_GUARDED bad inv_scale");
        return rt_og_adagrad(st, &a, &c, NULL, errcode, errbuf, errsz) ? 1 : -1;
    }
    if (vid == 5) {
        if (!hs[0] || !hs[1]) return OG_F("ERR_STALE_HANDLE", "GRAD_GUARD_STEP_ADVANCE stale handle");
        return rt_og_step_advance(st, hs[0], hs[1], c.beta1, c.beta2, NULL, errcode, errbuf, errsz) ? 1 : -1;
    }
    if (vid == 6) {
        if (!hs[0]) return OG_F("ERR_STALE_HANDLE", "GRAD_GUARD_SCALE_SET stale handle");
        return rt_og_scale_set(st, hs[0], c.lr, errcode, errbuf, errsz) ? 1 : -1;
    }
    if (vid == 7) {
        if (!hs[0]) return OG_F("ERR_STALE_HANDLE", "GRAD_FINITE_POLL_ASYNC stale handle");
        uint64_t ticket = 0, prev_t = 0;
        if (!rt_og_poll_async(st, hs[0], &ticket, &prev_t, errcode, errbuf, errsz)) return -1;
        RtOgCtx *cx = rt_og_ctx(st, false);
        int prev = prev_t && cx ? rt_og_poll_state(st, cx, prev_t, false) : 3;
        if (prev < 0) return OG_F("ERR_CUDA", "GRAD_FINITE_POLL_ASYNC previous ticket event query failed");
        snprintf(payload, psz, "%" PRIu64 " %s", ticket, prev_t ? rt_og_state_name(prev) : "none");
        return 1;
    }
    RtOgCtx *cx = rt_og_ready(st, errcode, errbuf, errsz);
    if (!cx) return -1;
    bool wait = (vid == 9);
    if (wait && st->is_cuda && st->cu.is_capturing)
        return OG_F("ERR_INVALID_ARG", "GRAD_FINITE_POLL_WAIT is not allowed during capture");
    int ps = rt_og_poll_state(st, cx, (uint64_t)cmd.i0, wait);
    if (ps < 0) return OG_F("ERR_CUDA", "poll event query failed");
    snprintf(payload, psz, "%s", rt_og_state_name(ps));
    return 1;
}
#undef OG_F

#if defined(__clang__)
#pragma STDC FP_CONTRACT DEFAULT
#elif defined(__GNUC__)
#pragma GCC pop_options
#endif

#undef OG_E
#endif /* ALIEN_ML_RT_CUDA_OPTIM_GUARD_H */
