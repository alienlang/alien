#ifndef ALIEN_ML_RT_CUDA_OPTIM_H
#define ALIEN_ML_RT_CUDA_OPTIM_H

#include <float.h>
#include <stddef.h>

#include "rt_common.h"
#include "rt_cuda_train_fused.h"

#ifndef ALIEN_ML_HAVE_W7_CUDA_OPS_LEAVES
#error "ext/ml/rt_cuda_optim.h requires -DALIEN_ML_HAVE_W7_CUDA_OPS_LEAVES + rt_w7_optim_leaves.o"
#endif
#ifndef ALIEN_ML_HAVE_W11_CUDA_DIST_GRAPH_LEAVES
#error "ext/ml/rt_cuda_optim.h requires -DALIEN_ML_HAVE_W11_CUDA_DIST_GRAPH_LEAVES + rt_w11_optim_etbe_leaves.o"
#endif

/* CUDA optimizer and training-span boundary. Descriptors remain private, and
 * graph readers retain released storage. rt_w7_optim_leaves.aln owns descriptor,
 * clipping, step-order, span and state-image policy; PTX comes from emit_cuda_optim. */

#define RT_OPTIM_MAX_LISTS 256
#define RT_OPTIM_MAX_STATES 64
#define RT_OPTIM_MAX_TENSORS 65536
#define RT_OPTIM_STATE_LANES 64
#define RT_OPTIM_THREADS 256u
#define RT_OPTIM_MAGIC 0x4F50544DULL

enum { RT_OPTIM_KIND_G = 1, RT_OPTIM_KIND_ADAM = 2, RT_OPTIM_KIND_AMP = 3, RT_OPTIM_KIND_SGD = 4 };

/* Optimizer launch flags (OPTIM_MULTI_ADAMW / OPTIM_MULTI_SGD).
 * USE_NORM skips the whole step (no param/moment update, step not advanced,
 * skipped_steps++) whenever GRAD_NORM saw an inf/NaN grad. */
#define RT_OPTIM_F_USE_NORM      1u   /* honour found_inf skip + clip_coef from GRAD_NORM */
#define RT_OPTIM_F_USE_SCALER    2u   /* unscale grads by 1/scale (GPU-resident scale)   */
#define RT_OPTIM_F_DECOUPLED     4u   /* AdamW decoupled wd (ADAMW) / nesterov (SGD)     */
#define RT_OPTIM_F_ZERO_GRAD     8u   /* zero the grads in the same pass                 */
#define RT_OPTIM_F_SCALER_UPDATE 16u  /* last CTA runs the GradScaler growth/backoff     */
#define RT_OPTIM_F_LR_FROM_STATE 32u  /* read lr (f64) from state instead of the param   */
#define RT_OPTIM_F_NO_ADVANCE    64u  /* skip step advance / scaler update (multi-list)  */
#define RT_OPTIM_F_ALL           127u
/* Grad-norm flags (OPTIM_MULTI_GRAD_NORM). */
#define RT_OPTIM_N_USE_SCALER    1u
#define RT_OPTIM_N_NO_FINALIZE   2u   /* accumulate only (multi-list norm)               */
#define RT_OPTIM_N_ALL           3u

#ifdef ALIEN_ML_HAVE_GENERATED_PTX
#include "rt_cuda_optim_ptx.h"
#endif

typedef struct {
    bool in_use, packed;
    int kind, arity, n_tensors, n_added; /* declared and appended tuple counts */
    uint64_t *handles;   /* n_tensors * arity tensor handles */
    double *wd;          /* per-tensor weight-decay override (< 0 = launch default) */
    CUdeviceptr desc_dev;
    size_t desc_alloc;
    uint64_t desc_bytes, blk_off, part_off; /* block table and per-CTA f64 partials */
    uint64_t graph_mask; /* CUDA Graph ids (bits 1..63) captured with this descriptor */
    uint64_t chunk, total_numel;
    uint32_t n_blocks;
    RtDtype grad_dt;
} RtOptimList;

/* A final norm opens a round. Only its advancing launch may close it. */
typedef struct {
    uint64_t h, norm_round, adv_round;
    uint64_t step_ub;    /* upper bound on device img.step; exact while step_exact is true */
    bool norm_pending;   /* NO_FINALIZE partials accumulated but not yet published */
    bool step_exact;     /* true iff no skippable USE_NORM advance since last exact sync */
} RtOptimStateReg;

/* Descriptor released while a live CUDA Graph may still replay kernels reading it. */
typedef struct { CUdeviceptr dev; size_t alloc; uint64_t graph_mask; } RtOptimZombie;

typedef struct {
    CUmodule mod;
    CUfunction adamw, sumsq, reduce, eclear, escatter, esumsq;
} RtTrainOpt;

enum { RT_TS_P, RT_TS_G, RT_TS_M, RT_TS_V, RT_TS_SHADOW, RT_TS_MASK, RT_TS_NOPS };
typedef struct {
    uint64_t h[RT_TS_NOPS];
    int64_t off[RT_TS_NOPS];
    CUdeviceptr base[RT_TS_NOPS];
    int64_t numel[RT_TS_NOPS];
    int64_t count, gkind, rowlen;
    bool set;
} RtTrainSpanRec;

typedef struct {
    bool in_use, packed;
    int n;
    RtTrainSpanRec *recs;
    CUdeviceptr dev;
    size_t alloc;
    uint64_t bytes, graph_mask;
} RtTrainSpanList;

#define RT_TRAIN_MAX_LISTS 16
#define RT_TRAIN_SPAN_WORDS 8
#define RT_TRAIN_MAX_SPANS 4096

/* Host image of the GPU-resident state (64 f32 lanes = 256 B). */
typedef struct {
    double acc_sq;
    uint32_t acc_inf, norm_ticket;
    float total_norm, found_inf, clip_coef;
    uint32_t opt_ticket;
    double beta1_pow, beta2_pow;
    float step, scale;
    uint32_t growth_tracker, growth_interval;
    double growth_factor;
    float norm_sq;
    uint32_t skipped;
    double backoff_factor;
    double lr;
    uint8_t reserved[RT_OPTIM_STATE_LANES * 4 - 96];
} RtOptimStateImg;

typedef struct {
    RtState *st;
    RtTrainFused train;
    RtTrainOpt topt;
    RtTrainSpanList tspans[RT_TRAIN_MAX_LISTS];
    CUfunction fn_gnorm_f32, fn_gnorm_bf16, fn_adamw_f32, fn_adamw_amp, fn_sgd_f32, fn_zero;
    RtOptimList lists[RT_OPTIM_MAX_LISTS];
    RtOptimStateReg states[RT_OPTIM_MAX_STATES];
    RtOptimZombie *zombies;
    int n_zombies, cap_zombies;
    CUdeviceptr multi_step_dev;
    size_t multi_step_alloc;
} RtOptimCtx;

/* Flat IPC descriptors pinned to struct-layout definitions in rt_w7_optim_leaves.aln. */
typedef struct { uint64_t flags, dtype; int64_t numel; uint64_t dev_ptr; } RtOptSlotMeta;
typedef struct { uint64_t chunk, nblk, words, blk_off, part_off, desc_bytes, dummy; } RtOptDescPlan;
typedef struct { uint64_t present, dt; int64_t avail; uint64_t ptr, handle, slot_base; int64_t slot_numel; } RtOptXfArg;

_Static_assert(sizeof(bool) == 1 && sizeof(CUdeviceptr) == 8, "ABI bool/CUdeviceptr pin");
_Static_assert(RT_OPTIM_MAGIC == 0x4F50544DULL && RT_OPTIM_F_USE_NORM == 1u && RT_OPTIM_F_USE_SCALER == 2u &&
               RT_OPTIM_F_DECOUPLED == 4u && RT_OPTIM_F_ZERO_GRAD == 8u &&
               RT_OPTIM_F_SCALER_UPDATE == 16u && RT_OPTIM_F_LR_FROM_STATE == 32u &&
               RT_OPTIM_F_NO_ADVANCE == 64u && RT_OPTIM_F_ALL == 127u &&
               RT_OPTIM_N_USE_SCALER == 1u && RT_OPTIM_N_NO_FINALIZE == 2u && RT_OPTIM_N_ALL == 3u &&
               RT_OPTIM_KIND_G == 1 && RT_OPTIM_KIND_ADAM == 2 && RT_OPTIM_KIND_AMP == 3 && RT_OPTIM_KIND_SGD == 4 &&
               RT_OPTIM_MAX_STATES == 64 && RT_OPTIM_MAX_TENSORS == 65536 &&
               RT_TRAIN_MAX_SPANS == 4096 && RT_MAX_SLOT_BYTES == 68719476736ULL, "RT_OPTIM constants/flags/kinds ABI pin");
_Static_assert(DT_F32 == 0 && DT_F64 == 1 && DT_I32 == 2 && DT_U32 == 3 && DT_I64 == 4 &&
               DT_U64 == 5 && DT_BOOL == 6 && DT_F16 == 7 && DT_BF16 == 8 && DT_U8 == 9, "RtDtype ABI pin");
#define OI(f, off) (offsetof(RtOptimStateImg, f) == (off))
_Static_assert(sizeof(RtOptimStateImg) == RT_OPTIM_STATE_LANES * 4 && OI(acc_sq, 0) && OI(acc_inf, 8) &&
               OI(norm_ticket, 12) && OI(total_norm, 16) && OI(found_inf, 20) && OI(clip_coef, 24) &&
               OI(opt_ticket, 28) && OI(beta1_pow, 32) && OI(beta2_pow, 40) && OI(step, 48) &&
               OI(scale, 52) && OI(growth_tracker, 56) && OI(growth_interval, 60) && OI(growth_factor, 64) &&
               OI(norm_sq, 72) && OI(skipped, 76) && OI(backoff_factor, 80) && OI(lr, 88) && OI(reserved, 96),
               "RtOptimStateImg ABI pin");
#undef OI
#define OR(f, off) (offsetof(RtOptimStateReg, f) == (off))
_Static_assert(sizeof(RtOptimStateReg) == 40 && OR(h, 0) && OR(norm_round, 8) && OR(adv_round, 16) &&
               OR(step_ub, 24) && OR(norm_pending, 32) && OR(step_exact, 33), "RtOptimStateReg ABI pin");
#undef OR
#define OG(f, off) (offsetof(RtCudaGraph, f) - offsetof(RtCudaGraph, optim_state_h) == (off))
_Static_assert(OG(optim_adv, 32) && OG(optim_req, 48) && OG(optim_skip, 64) && OG(optim_norm, 68) &&
               OG(n_optim_adv, 72), "RtCudaGraph optim block ABI pin");
#undef OG
#define OS(f, off) (offsetof(RtTrainSpanRec, f) == (off))
_Static_assert(sizeof(RtTrainSpanRec) == 224 && OS(h, 0) && OS(off, 48) && OS(base, 96) &&
               OS(numel, 144) && OS(count, 192) && OS(gkind, 200) && OS(rowlen, 208) && OS(set, 216),
               "RtTrainSpanRec ABI pin");
#undef OS
#define OM(f, off) (offsetof(RtOptSlotMeta, f) == (off))
_Static_assert(sizeof(RtOptSlotMeta) == 32 && OM(flags, 0) && OM(dtype, 8) && OM(numel, 16) && OM(dev_ptr, 24),
               "RtOptSlotMeta ABI pin");
#undef OM
#define OD(f, off) (offsetof(RtOptDescPlan, f) == (off))
_Static_assert(sizeof(RtOptDescPlan) == 56 && OD(chunk, 0) && OD(nblk, 8) && OD(words, 16) &&
               OD(blk_off, 24) && OD(part_off, 32) && OD(desc_bytes, 40) && OD(dummy, 48), "RtOptDescPlan ABI pin");
#undef OD
#define OX(f, off) (offsetof(RtOptXfArg, f) == (off))
_Static_assert(sizeof(RtOptXfArg) == 56 && OX(present, 0) && OX(dt, 8) && OX(avail, 16) &&
               OX(ptr, 24) && OX(handle, 32) && OX(slot_base, 40) && OX(slot_numel, 48), "RtOptXfArg ABI pin");
#undef OX

/* Flattened Alien-S slices: address followed by a signed byte count. */
#define OPT_ERROR char *errcode, char *errbuf, size_t errsz
#define OPT_ERR errcode, errbuf, errsz
#define OPT_RO(x) (const uint8_t *)&(x), sizeof(x)
#define OPT_RW(x) (uint8_t *)&(x), sizeof(x)
#define OPT_IN const uint8_t *, int64_t
#define OPT_OUT uint8_t *, int64_t
extern int64_t w7_opt_scale_ok(int64_t);
extern int64_t w7_opt_decode_step(int64_t);
extern int64_t w7_opt_parse_kind(OPT_IN);
extern int64_t w7_opt_kind_info(int64_t);
extern int64_t w7_opt_parse_hex(OPT_IN, int64_t, OPT_OUT);
extern int64_t w7_opt_classify_verb(OPT_IN);
extern int64_t w7_opt_validate_gnorm(int64_t, int64_t);
extern int64_t w7_opt_validate_adamw(int64_t, int64_t, int64_t, int64_t, int64_t, int64_t);
extern int64_t w7_opt_validate_sgd(int64_t, int64_t, int64_t, int64_t, int64_t);
extern int64_t w7_opt_state_init(OPT_OUT, int64_t, int64_t, int64_t, int64_t, int64_t);
extern int64_t w7_opt_state_restore_check(OPT_OUT, int64_t, int64_t, int64_t, int64_t, int64_t);
extern int64_t w7_opt_state_dump_fmt(OPT_IN, int64_t, OPT_OUT);
extern int64_t w7_opt_find_state(OPT_IN, int64_t);
extern int64_t w7_opt_note_opt(OPT_OUT, int64_t);
extern int64_t w7_opt_validate_list(int64_t, int64_t, int64_t, OPT_IN, OPT_OUT, OPT_OUT);
extern int64_t w7_opt_plan_desc(int64_t, int64_t, int64_t, OPT_IN, OPT_OUT);
extern int64_t w7_opt_fill_desc(int64_t, int64_t, int64_t, OPT_IN, OPT_IN, OPT_IN, OPT_OUT);
extern int64_t w7_opt_check_round(OPT_IN, int64_t);
extern int64_t w7_opt_cgraph_slot(OPT_OUT, int64_t, int64_t);
extern int64_t w7_opt_cgraph_opt_step(OPT_IN, OPT_OUT, int64_t, int64_t, int64_t);
extern int64_t w7_opt_cgraph_norm_pending(OPT_OUT, OPT_OUT, int64_t, int64_t);
extern int64_t w7_opt_note_gnorm(OPT_OUT, OPT_OUT, int64_t, int64_t);
extern int64_t w7_opt_cgraph_replay_entry(OPT_OUT, OPT_IN, int64_t, int64_t, int64_t);
extern int64_t w7_opt_train_validate_span(OPT_IN, int64_t, int64_t, int64_t, OPT_OUT);
extern int64_t w7_opt_train_state_disjoint(OPT_IN, int64_t, int64_t, int64_t);
extern int64_t w7_opt_train_pack_table(OPT_IN, int64_t, OPT_OUT);
extern int64_t w7_opt_train_disjoint(OPT_IN, int64_t, int64_t, int64_t, OPT_OUT);
extern int64_t w7_opt_train_validate_adamw(int64_t, int64_t, int64_t, int64_t, int64_t, int64_t, int64_t, int64_t, int64_t);
extern int64_t w7_opt_train_plan_splitk(int64_t, int64_t, int64_t, int64_t, int64_t, int64_t, int64_t, int64_t, int64_t, int64_t, int64_t);
extern int64_t w7_opt_train_plan_embed(int64_t, int64_t, int64_t, int64_t, OPT_IN);
_Static_assert(sizeof(RtOptimZombie) == 24 && offsetof(RtOptimZombie, dev) == 0 && offsetof(RtOptimZombie, alloc) == 8 &&
               offsetof(RtOptimZombie, graph_mask) == 16 && RT_OPTIM_STATE_LANES == 64 && sizeof(bool) == 1 &&
               RT_OPTIM_KIND_ADAM == 2 && RT_OPTIM_KIND_AMP == 3 && RT_OPTIM_KIND_SGD == 4, "W11 optim ABI");
extern int64_t w11_oe_opt_graphs_live(const uint8_t *, int64_t, int64_t, int64_t, int64_t, int64_t),
    w11_oe_opt_reap_pick(uint8_t *, int64_t, int64_t, const uint8_t *, int64_t, int64_t, int64_t, int64_t, uint8_t *, int64_t),
    w11_oe_opt_zombie_grow(int64_t, int64_t, int64_t), w11_oe_opt_find_free_list(const uint8_t *, int64_t, int64_t, int64_t, int64_t),
    w11_oe_opt_list_add_check(int64_t, int64_t, int64_t, int64_t), w11_oe_opt_list_wd_check(int64_t, int64_t, int64_t, int64_t),
    w11_oe_opt_train_sm_ok(int64_t, const uint8_t *, int64_t, int64_t),
    w11_oe_opt_restore_parse(int64_t, int64_t, const uint8_t *, int64_t, const uint8_t *, int64_t,
                             uint8_t *, int64_t, uint8_t *, int64_t),
    w11_oe_opt_state_slot_check(int64_t, int64_t, int64_t, int64_t, int64_t), w11_oe_opt_step_check(int64_t, int64_t, int64_t, int64_t);

#undef OPT_IN
#undef OPT_OUT

static inline int64_t rt_opt_f64b(double v) { return (int64_t)rt_f64_bits(v); }
static inline int64_t rt_opt_f32b(float v) { return rt_f32_bits(v); }
#define O_ERR(c, m) rt_op_errf(OPT_ERR, (c), "%s", (m))
#define OPT_FAIL(c, m) (O_ERR(c, m), -1)
#define OPT_BAD(m) OPT_FAIL("ERR_INVALID_ARG", m)
#define OPT_PARSE(m) OPT_FAIL("ERR_PARSE", m)
#define OPT_OOM(m) OPT_FAIL("ERR_OOM", m)

static void rt_optim_list_reset(RtOptimList *l) {
    free(l->handles);
    free(l->wd);
    memset(l, 0, sizeof(*l));
}

static bool rt_optim_graphs_live(RtState *st, uint64_t m) {
    return w11_oe_opt_graphs_live(OPT_RO(st->cgraphs), sizeof(RtCudaGraph),
                                  offsetof(RtCudaGraph, in_use), RT_MAX_CGRAPHS, (int64_t)m) != 0;
}

static void rt_optim_reap_zombies(RtState *st, RtOptimCtx *cx) {
    uint64_t sb[64];
    int skip = 0;
    while (skip < cx->n_zombies) {
        int rem = cx->n_zombies - skip;
        int64_t r = w11_oe_opt_reap_pick((uint8_t *)(cx->zombies + skip), (int64_t)rem * sizeof(RtOptimZombie),
            rem, OPT_RO(st->cgraphs), sizeof(RtCudaGraph), offsetof(RtCudaGraph, in_use), RT_MAX_CGRAPHS, OPT_RW(sb));
        if (r < 0) break;
        int64_t nf = r & 0xffffffffLL;
        skip += (int)((uint64_t)r >> 32);
        cx->n_zombies -= (int)nf;
        for (int64_t i = 0; i < nf; ++i) rt_cuda_free_dev(st, (CUdeviceptr)sb[2 * i], (size_t)sb[2 * i + 1]);
        if (nf == 0) break;
    }
}

/* Park descriptor as zombie if captured by a live graph; never let pool alias live graph VRAM. */
static void rt_optim_release_desc(RtState *st, RtOptimCtx *cx, RtOptimList *l) {
    if (!l->desc_dev) return;
    st->active_bytes = st->active_bytes >= l->desc_bytes ? st->active_bytes - l->desc_bytes : 0;
    if (rt_optim_graphs_live(st, l->graph_mask)) {
        int64_t nc = w11_oe_opt_zombie_grow(cx->n_zombies, cx->cap_zombies, sizeof(RtOptimZombie));
        if (nc > 0) {
            RtOptimZombie *nz = (RtOptimZombie *)realloc(cx->zombies, (size_t)nc * sizeof(RtOptimZombie));
            if (nz) { cx->zombies = nz; cx->cap_zombies = (int)nc; }
        }
        if (cx->n_zombies < cx->cap_zombies)
            cx->zombies[cx->n_zombies++] = (RtOptimZombie){ l->desc_dev, l->desc_alloc, l->graph_mask };
    } else {
        if (!st->poisoned && st->cu.stream) (void)rt_cuda_sync(st);
        rt_cuda_free_dev(st, l->desc_dev, l->desc_alloc);
    }
    l->desc_dev = 0; l->desc_alloc = 0; l->desc_bytes = 0; l->graph_mask = 0; l->packed = false;
}

/* Frees host registry plus every private descriptor/zombie. Called by rt_cuda_shutdown after graphs finish. */
static void rt_cuda_optim_ctx_free(void *p) {
    RtOptimCtx *cx = (RtOptimCtx *)p;
    if (!cx) return;
    RtState *st = cx->st;
    bool cap_blocked = st && (st->cu.is_capturing || st->cu.capture_stuck);
    bool cu_ok = st && st->cu.loaded && !st->poisoned && !cap_blocked;
    for (int i = 0; i < RT_OPTIM_MAX_LISTS; ++i) {
        if (cu_ok && cx->lists[i].desc_dev && st->cu.cuMemFree_v2) st->cu.cuMemFree_v2(cx->lists[i].desc_dev);
        if (cx->lists[i].in_use) rt_optim_list_reset(&cx->lists[i]);
    }
    if (cu_ok && st->cu.cuMemFree_v2)
        for (int i = 0; i < cx->n_zombies; ++i) if (cx->zombies[i].dev) st->cu.cuMemFree_v2(cx->zombies[i].dev);
    if (cu_ok && cx->multi_step_dev && st->cu.cuMemFree_v2) st->cu.cuMemFree_v2(cx->multi_step_dev);
    CUmodule mods[2] = { cx->train.mod, cx->topt.mod };
    for (int i = 0; i < 2; ++i) {
        if (!mods[i]) continue;
        if (cu_ok && st->cu.cuModuleUnload) st->cu.cuModuleUnload(mods[i]);
        else if (cap_blocked) (void)rt_cublas_defer_stuck_handle((void *)mods[i]);
    }
    for (int i = 0; i < RT_TRAIN_MAX_LISTS; ++i) {
        if (cu_ok && cx->tspans[i].dev && st->cu.cuMemFree_v2) st->cu.cuMemFree_v2(cx->tspans[i].dev);
        free(cx->tspans[i].recs);
    }
    free(cx->zombies);
    free(cx);
}

static RtOptimCtx *rt_optim_ctx(RtState *st, OPT_ERROR) {
    if (!st->is_cuda || !st->cu.loaded)
        return O_ERR("ERR_NO_CUDA", "training and optimizer verbs require the CUDA backend"), NULL;
    if (!st->cu.optim_ctx) {
        RtOptimCtx *cx = (RtOptimCtx *)calloc(1, sizeof(RtOptimCtx));
        if (!cx) return O_ERR("ERR_OOM", "optim context allocation failed"), NULL;
        cx->st = st;
        st->cu.optim_ctx = cx;
        st->cu.optim_ctx_free = rt_cuda_optim_ctx_free;
    }
    return st->cu.optim_ctx;
}

/* Shared symbol binder for optim and OPTIM_TRAIN PTX modules (caller invokes cuModuleLoadDataEx directly for PTX packing). */
__attribute__((unused))
static bool rt_opt_bind_mod(RtState *st, CUmodule mod, CUresult load_r, CUmodule *dst_mod,
                            CUfunction **dsts, const char *const *names, int n, const char *tag, OPT_ERROR) {
    if (load_r != CUDA_SUCCESS || !mod)
        return rt_op_errf(OPT_ERR, "ERR_CUDA", "cuModuleLoadDataEx(%s) failed: %d", tag, load_r);
    for (int i = 0; i < n; ++i) {
        if (st->cu.cuModuleGetFunction(dsts[i], mod, names[i]) != CUDA_SUCCESS) {
            st->cu.cuModuleUnload(mod);
            return rt_op_errf(OPT_ERR, "ERR_CUDA", "cuModuleGetFunction(%s) failed", tag);
        }
    }
    *dst_mod = mod;
    return true;
}

static bool rt_cuda_ensure_optim_mod(RtState *st, OPT_ERROR) {
    RtOptimCtx *cx = rt_optim_ctx(st, OPT_ERR);
    if (!cx) return false;
    if (st->cu.optim_mod) return true;
    if (st->cu.is_capturing)
        return O_ERR("ERR_INVALID_ARG", "optim PTX module not loaded yet: issue an OPTIM_* setup call before CGRAPH_BEGIN");
#ifndef ALIEN_ML_HAVE_GENERATED_PTX
    return O_ERR("ERR_NO_CUDA", "optim: built without generated PTX overlay");
#else
    static const char *const k_names[6] = {
        "alien_optim_gnorm_f32", "alien_optim_gnorm_bf16", "alien_optim_adamw_f32",
        "alien_optim_adamw_amp_bf16", "alien_optim_sgd_f32", "alien_optim_zero"
    };
    CUfunction *dsts[6] = {
        &cx->fn_gnorm_f32, &cx->fn_gnorm_bf16, &cx->fn_adamw_f32, &cx->fn_adamw_amp, &cx->fn_sgd_f32, &cx->fn_zero
    };
    CUmodule mod = NULL;
    CUresult r = st->cu.cuModuleLoadDataEx(&mod, RT_CUDA_OPTIM_PTX, 0, NULL, NULL);
    return rt_opt_bind_mod(st, mod, r, &st->cu.optim_mod, dsts, k_names, 6, "optim", OPT_ERR);
#endif
}

static RtOptimList *rt_optim_get_list(RtState *st, const char *tok, OPT_ERROR) {
    RtOptimCtx *cx = rt_optim_ctx(st, OPT_ERR);
    if (!cx) return NULL;
    int lid = 0;
    if (!rt_parse_int(tok, &lid) || lid <= 0 || lid >= RT_OPTIM_MAX_LISTS || !cx->lists[lid].in_use)
        return O_ERR("ERR_INVALID_ARG", "invalid optimizer list id"), NULL;
    return &cx->lists[lid];
}

/* Re-checks at launch time that every tensor slot baked into the private descriptor is still live. */
static bool rt_optim_check_live(RtState *st, RtOptimList *l, OPT_ERROR) {
    if (!l->packed || !l->desc_dev) return O_ERR("ERR_INVALID_ARG", "optim list is not packed (OPTIM_PACK_LIST)");
    size_t n = (size_t)l->n_tensors * (size_t)l->arity;
    for (size_t i = 0; i < n; ++i) {
        RtSlot *s = rt_lookup_handle(st, l->handles[i]);
        if (!s || !s->is_cuda) return rt_op_errf(OPT_ERR, "ERR_INVALID_ARG",
                              "optim list tensor %zu member %zu was freed; repack the list",
                              i / (size_t)l->arity, i % (size_t)l->arity);
    }
    return true;
}

/* Returns the live CUDA state slot for handle h iff it was minted by OPTIM_STATE_NEW. */
static RtSlot *rt_optim_state_by_handle(RtState *st, uint64_t h, RtOptimStateReg **out_reg, OPT_ERROR) {
    RtOptimCtx *cx = st->cu.optim_ctx;
    int64_t idx = cx ? w7_opt_find_state(OPT_RO(cx->states), (int64_t)h) : -1;
    RtOptimStateReg *reg = idx >= 0 ? &cx->states[idx] : NULL;
    RtSlot *s = reg ? rt_lookup_any(st, h) : NULL;
    if (!s || !s->is_cuda || s->dtype != DT_F32 || s->numel < RT_OPTIM_STATE_LANES)
        return O_ERR("ERR_INVALID_ARG", "optim state must be a CUDA f32 slot from OPTIM_STATE_NEW"), NULL;
    if (out_reg) *out_reg = reg;
    return s;
}

static RtSlot *rt_optim_state_slot(RtState *st, const char *tok, RtOptimStateReg **out_reg, OPT_ERROR) {
    uint64_t h = 0;
    if (!rt_parse_u64(tok, &h)) h = 0;
    return rt_optim_state_by_handle(st, h, out_reg, OPT_ERR);
}

static bool rt_optim_parse_f64(const char *s, double *out) {
    if (!s || !*s) return false;
    char *end = NULL;
    errno = 0;
    double v = strtod(s, &end);
    if (!end || *end != '\0' || errno == ERANGE) return false;
    *out = v;
    return true;
}

static bool rt_opt_parse_f64s(char **toks, int off, int n, double *out) {
    for (int i = 0; i < n; ++i) if (!rt_optim_parse_f64(toks[off + i], &out[i])) return false;
    return true;
}

/* Consume host even on failure. Optimizer partials reserve VRAM but are never uploaded. */
static bool rt_opt_upload(RtState *st, void *host, size_t used, size_t bytes, bool spans,
                          CUdeviceptr *dev, size_t *alloc, OPT_ERROR) {
    if (!rt_cuda_alloc_dev(st, bytes, dev, alloc)) {
        free(host);
        return O_ERR("ERR_OOM", spans ? "OPTIM_TRAIN_SPANS_PACK: device table allocation failed"
                                     : "optim descriptor device allocation failed");
    }
    CUresult r = rt_cuda_sync(st);
    if (r == CUDA_SUCCESS && spans && st->poisoned) r = (CUresult)999;
    if (r == CUDA_SUCCESS) r = st->cu.cuMemcpyHtoD_v2(*dev, host, used);
    free(host);
    if (r != CUDA_SUCCESS) {
        rt_cuda_free_dev(st, *dev, *alloc);
        if (spans) return O_ERR("ERR_CUDA", "OPTIM_TRAIN_SPANS_PACK: table upload failed");
        return rt_op_errf(OPT_ERR, "ERR_CUDA", "optim descriptor upload failed: %d", r);
    }
    st->active_bytes += bytes;
    if (st->active_bytes > st->peak_bytes) st->peak_bytes = st->active_bytes;
    return true;
}

static bool rt_optim_pack(RtState *st, RtOptimList *l, uint64_t chunk_req, char *payload, size_t payload_sz, OPT_ERROR) {
    if (st->cu.is_capturing) return O_ERR("ERR_INVALID_ARG", "OPTIM_PACK_LIST is not allowed during CUDA Graph capture");
    if (l->n_added != l->n_tensors)
        return rt_op_errf(OPT_ERR, "ERR_INVALID_ARG", "optim list has %d of %d tensors", l->n_added, l->n_tensors);
    size_t nptr = (size_t)l->n_tensors * (size_t)l->arity;
    size_t pbuf_bytes = nptr * 2u * sizeof(uint64_t) + 1024u;
    RtOptSlotMeta *metas = (RtOptSlotMeta *)calloc(nptr > 0 ? nptr : 1, sizeof(RtOptSlotMeta));
    uint64_t *pbuf = (uint64_t *)malloc(pbuf_bytes);
    if (!metas || !pbuf) {
        free(metas);
        free(pbuf);
        return O_ERR("ERR_OOM", "optim validate alloc failed");
    }
    RtOptimCtx *cx = st->cu.optim_ctx;
    for (size_t i = 0; i < nptr; ++i) {
        /* rt_lookup_handle excludes optimizer states by slot tag, including
         * states from other registries. No second 64-entry scan per member. */
        RtSlot *s = rt_lookup_handle(st, l->handles[i]);
        if (s) metas[i] = (RtOptSlotMeta){s->is_cuda ? 3u : 1u, s->dtype, s->numel, s->dev_ptr};
    }
    uint64_t vinfo[4] = { 0 };
    int64_t vrc = w7_opt_validate_list(l->kind, l->arity, l->n_tensors, (const uint8_t *)metas,
                                       nptr * sizeof(*metas), (uint8_t *)pbuf, (int64_t)pbuf_bytes, OPT_RW(vinfo));
    free(pbuf);
    if (vrc < 0) {
        free(metas);
        int ft = (int)vinfo[2], fj = (int)vinfo[3];
        static const char *const reasons[] = {
            "optim list tensor %d member %d is not a live CUDA slot",
            "optim list tensor %d member %d is an optimizer state handle",
            "optim G list tensor %d must be f32 or bf16", "optim G list mixes f32 and bf16 grads (tensor %d)",
            "optim list tensor %d member %d has the wrong dtype", "optim list tensor %d members disagree on numel",
            "optim list repeats a buffer (all tuple members must be distinct)", "optim list total numel overflow"};
        return rt_op_errf(OPT_ERR, "ERR_INVALID_ARG", reasons[vrc >= -8 ? -vrc - 1 : 7], ft, fj);
    }
    RtOptDescPlan dp;
    int64_t prc = w7_opt_plan_desc(l->n_tensors, l->arity, (int64_t)chunk_req, (const uint8_t *)metas,
                                   nptr * sizeof(*metas), OPT_RW(dp));
    if (prc < 0) {
        free(metas);
        static const char *const k_pmsg[4] = {
            "optim chunk must be a multiple of 1024 in [1024, 2^24]", "optim tensor has too many chunks",
            "optim list needs more than 2^31-1 CTAs; raise the chunk", "optim descriptor too large"
        };
        return O_ERR("ERR_INVALID_ARG", k_pmsg[(-prc >= 1 && -prc <= 4) ? (-prc - 1) : 0]);
    }
    uint64_t *host = (uint64_t *)calloc((size_t)dp.words, sizeof(uint64_t));
    if (!host) {
        free(metas);
        return O_ERR("ERR_OOM", "optim descriptor host alloc failed");
    }
    int64_t frc = w7_opt_fill_desc(l->kind, l->arity, l->n_tensors, (const uint8_t *)metas,
                                   nptr * sizeof(*metas), (const uint8_t *)l->wd,
                                   l->wd ? (int64_t)((size_t)l->n_tensors * sizeof(double)) : 0, OPT_RO(dp),
                                   (uint8_t *)host, (int64_t)(dp.words * sizeof(uint64_t)));
    free(metas);
    if (frc != 0) {
        free(host);
        return O_ERR("ERR_INVALID_ARG", "optim descriptor build failed");
    }
    /* Release a previous descriptor of this list (parked if a live graph uses it). */
    rt_optim_release_desc(st, cx, l);
    CUdeviceptr dev = 0;
    size_t alloc = 0;
    if (!rt_opt_upload(st, host, dp.words * 8, dp.desc_bytes, false, &dev, &alloc, OPT_ERR)) return false;
    l->packed = true; l->desc_dev = dev; l->desc_alloc = alloc; l->desc_bytes = dp.desc_bytes;
    l->blk_off = dp.blk_off; l->part_off = dp.part_off; l->graph_mask = 0; l->chunk = dp.chunk;
    l->total_numel = vinfo[1]; l->n_blocks = (uint32_t)dp.nblk; l->grad_dt = (RtDtype)vinfo[0];
    snprintf(payload, payload_sz, "%u %" PRIu64 " %" PRIu64 " %" PRIu64, l->n_blocks, vinfo[1], dp.chunk, dp.desc_bytes);
    return true;
}

/* The W11 zombie registry can retain private descriptors for slots 1..63 only. */
static bool rt_opt_capture_reader(RtState *st, OPT_ERROR) {
    if (!st->cu.is_capturing || (st->cu.capturing_gid > 0 && st->cu.capturing_gid < 64)) return true;
    rt_cgraph_mark_failed(st);
    return O_ERR("ERR_CAPTURE", "optimizer descriptor requires a tracked CUDA Graph slot in 1..63");
}

/* List descriptors acquire a graph reader on success. Training spans register
 * their own readers before launch and must invalidate capture on failure. */
static bool rt_opt_launch(RtState *st, CUfunction fn, RtOptimList *l, unsigned gx, void **params, const char *what, OPT_ERROR) {
    if (l && !rt_opt_capture_reader(st, OPT_ERR)) return false;
    CUresult r = st->cu.cuLaunchKernel(fn, l ? l->n_blocks : gx, 1, 1, RT_OPTIM_THREADS, 1, 1, 0, st->cu.stream, params, NULL);
    if (r != CUDA_SUCCESS) {
        if (!l && st->cu.is_capturing) rt_cgraph_mark_failed(st);
        return rt_op_errf(OPT_ERR, "ERR_CUDA", "%s launch failed: %d", what, r);
    }
    if (l && st->cu.is_capturing) l->graph_mask |= 1ULL << st->cu.capturing_gid;
    st->cuda_launches++;
    return true;
}

/* Classifies capture mode for optimizer bookkeeping: 0 = eager, 1 = tracked CGRAPH capture, 2 = untracked capture. */
static uint8_t *rt_opt_cg_buf(RtState *st, int64_t *out_cap_mode) {
    int gid = st->cu.capturing_gid;
    *out_cap_mode = !st->cu.is_capturing ? 0 : (gid > 0 && gid < RT_MAX_CGRAPHS ? 1 : 2);
    return *out_cap_mode == 1 ? (uint8_t *)st->cgraphs[gid].optim_state_h : NULL;
}

static bool rt_optim_round_err(int64_t rc, char *ec, char *eb, size_t esz) {
    if (rc == 0) return true;
    static const char *const k_msg[4] = {
        "USE_SCALER / SCALER_UPDATE require USE_NORM (GRAD_NORM provides found_inf)",
        "GRAD_NORM partials (NO_FINALIZE) are not finalized", "no fresh GRAD_NORM since this state last advanced",
        "raw CGRAPH supports at most 4 optimizer states"
    };
    const char *code = (rc == -4) ? "ERR_CAPTURE" : "ERR_INVALID_ARG";
    return rt_op_errf(ec, eb, esz, code, "%s", k_msg[rc >= -4 && rc < 0 ? -rc - 1 : 0]);
}

static bool rt_optim_check_round(const RtOptimStateReg *reg, uint32_t flags, OPT_ERROR) {
    return rt_optim_round_err(w7_opt_check_round(OPT_RO(*reg), flags), OPT_ERR);
}

static bool rt_optim_cgraph_norm_pending(RtState *st, RtOptimStateReg *reg, bool commit, char *ec, char *eb, size_t esz) {
    int64_t cap_mode = 0;
    uint8_t *cg = reg ? rt_opt_cg_buf(st, &cap_mode) : NULL;
    int64_t rc = reg ? w7_opt_cgraph_norm_pending(OPT_RW(*reg), cg, cg ? 73 : 0, cap_mode, commit) : -1;
    if (rc == -4) return rt_optim_round_err(rc, ec, eb, esz);
    return !rc || rt_op_errf(ec, eb, esz, "ERR_INVALID_ARG", "PT_NORM_EXPORT: state has no pending NO_FINALIZE grad-norm partials");
}

static void rt_optim_note_opt(RtOptimStateReg *reg, uint32_t flags) {
    (void)w7_opt_note_opt(OPT_RW(*reg), (int64_t)flags);
}

/* Publish only after upload: SET=1, RESTORE=2 plus the validated norm status. */
static void rt_opt_publish(RtOptimStateReg *reg, int64_t mode, float step) {
    (void)w7_opt_note_opt(OPT_RW(*reg), (mode << 32) | rt_opt_f32b(step));
}

static bool rt_optim_state_io(RtState *st, RtSlot *s, RtOptimStateImg *img, bool upload, OPT_ERROR) {
    if (!st->is_cuda) {
        int64_t fl = s ? (1 | (s->is_cuda ? 2 : 0) | (s->host_ptr ? 4 : 0)) : 0;
        if (!w11_oe_opt_state_slot_check(fl, s ? (int64_t)s->dtype : 0, s ? s->numel : 0, 0, 0))
            return O_ERR("ERR_INVALID_ARG", "CPU optim state must be an f32[64] slot");
        if (upload) memcpy(s->host_ptr, img, sizeof(*img));
        else memcpy(img, s->host_ptr, sizeof(*img));
        return true;
    }
    if (st->poisoned) return O_ERR("ERR_SESSION_POISONED", "session is poisoned");
    if (st->cu.is_capturing) return O_ERR("ERR_INVALID_ARG", "optim state host I/O is not allowed during CUDA Graph capture");
    if (rt_cuda_sync(st) != CUDA_SUCCESS) return O_ERR("ERR_SESSION_POISONED", "CUDA sync before optim state I/O failed");
    CUresult r = upload ? st->cu.cuMemcpyHtoD_v2(s->dev_ptr, img, sizeof(*img))
                        : st->cu.cuMemcpyDtoH_v2(img, s->dev_ptr, sizeof(*img));
    if (r != CUDA_SUCCESS)
        return rt_op_errf(OPT_ERR, "ERR_CUDA", "optim state %s failed: %d", upload ? "upload" : "download", r);
    return true;
}

static inline uint64_t rt_optim_decode_step(float s) { return (uint64_t)w7_opt_decode_step(rt_opt_f32b(s)); }

static bool rt_optim_refresh_step(RtState *st, RtSlot *sl, RtOptimStateReg *reg, RtOptimStateImg *out_img,
                                  char *ec, char *eb, size_t esz) {
    RtOptimStateImg img;
    if (!sl || !rt_optim_state_io(st, sl, &img, false, ec, eb, esz)) return false;
    reg->step_ub = rt_optim_decode_step(img.step);
    reg->step_exact = true;
    if (out_img) *out_img = img;
    return true;
}

static bool rt_optim_sync_inexact_steps(RtState *st, char *ec, char *eb, size_t esz) {
    if (!st || !st->is_cuda || st->cu.is_capturing || !st->cu.optim_ctx) return true;
    if (st->poisoned) return rt_op_errf(ec, eb, esz, "ERR_SESSION_POISONED", "session is poisoned");
    RtOptimCtx *cx = st->cu.optim_ctx;
    for (int i = 0; i < RT_OPTIM_MAX_STATES; ++i) {
        if (cx->states[i].h && !cx->states[i].step_exact && cx->states[i].step_ub >= 16777216ULL) {
            RtSlot *sl = rt_lookup_any(st, cx->states[i].h);
            if (!sl) cx->states[i].h = 0;
            else if (!rt_optim_refresh_step(st, sl, &cx->states[i], NULL, ec, eb, esz)) return false;
        }
    }
    return true;
}

static bool rt_optim_check_step_ceiling(RtState *st, RtSlot *state, RtOptimStateReg *reg, uint32_t flags,
                                        char *ec, char *eb, size_t esz) {
    if (!reg) return true;
    int rc = (int)w7_opt_cgraph_opt_step(OPT_RO(*reg), NULL, 0, st->cu.is_capturing, flags, 2);
    if (rc == 1) {
        RtOptimStateImg img;
        if (!rt_optim_refresh_step(st, state, reg, &img, ec, eb, esz)) return false;
        rc = (int)w7_opt_cgraph_opt_step(OPT_RO(*reg), OPT_RW(img), 0, flags, 2);
    }
    return !rc || rt_op_errf(ec, eb, esz, "ERR_INVALID_ARG", "optimizer step counter reached 2^24 float32 ceiling");
}

static bool rt_optim_cgraph_check_and_note(RtState *st, const RtCudaGraph *cg, int repeat, bool commit,
                                           char *ec, char *eb, size_t esz) {
    if (!cg || cg->n_optim_adv == 0 || repeat <= 0) return true;
    static const char *const k_rmsg[5] = {
        "CGRAPH_LAUNCH: state has no pending NO_FINALIZE grad-norm partials",
        "CGRAPH_LAUNCH: repeat > 1 would reuse consumed pending GRAD_NORM",
        "CGRAPH_LAUNCH: no fresh finalized GRAD_NORM for optimizer state",
        "CGRAPH_LAUNCH: repeat > 1 would reuse consumed GRAD_NORM",
        "CGRAPH_LAUNCH: optimizer step counter would exceed 2^24 float32 ceiling"
    };
    const uint8_t *cgb = (const uint8_t *)&cg->optim_state_h[0];
    for (uint8_t i = 0; i < cg->n_optim_adv; ++i) {
        RtOptimStateReg *reg = NULL;
        RtSlot *sl = rt_lookup_any(st, cg->optim_state_h[i]);
        if (!sl || !rt_optim_state_by_handle(st, cg->optim_state_h[i], &reg, ec, eb, esz)) {
            if (commit) continue;
            return false;
        }
        int64_t rc = w7_opt_cgraph_replay_entry(OPT_RW(*reg), cgb, 73, i, repeat, commit);
        if (rc == 1) {
            if (!rt_optim_refresh_step(st, sl, reg, NULL, ec, eb, esz)) return false;
            rc = w7_opt_cgraph_replay_entry(OPT_RW(*reg), cgb, 73, i, repeat, 0);
        }
        if (rc < 0) return rt_op_errf(ec, eb, esz, "ERR_INVALID_ARG", "%s", k_rmsg[rc >= -5 ? -rc - 1 : 4]);
    }
    return true;
}

/* Shared handler for OPTIM_MULTI_GRAD_NORM (20), OPTIM_MULTI_ADAMW (21), and OPTIM_MULTI_SGD (22). */
static int rt_optim_step_verb(RtState *st, RtOptimCtx *cx, int64_t vid, bool fused_adamw, char **toks, int ntoks, OPT_ERROR) {
    int nf = (vid == 20) ? 1 : (vid == 21 ? 5 : 4);
    double fv[5] = { 0 };
    uint64_t flags = 0;
    if (w11_oe_opt_step_check(vid, ntoks, 0, -1) != 0 || !rt_opt_parse_f64s(toks, 5, nf, fv) ||
        !rt_parse_u64(toks[5 + nf], &flags) || w11_oe_opt_step_check(vid, ntoks, (int64_t)flags, -1) != 0)
        return OPT_PARSE(vid == 20 ? "OPTIM_MULTI_GRAD_NORM expects <lid> <state> <max_norm> <flags>"
                        : (vid == 21 ? "OPTIM_MULTI_ADAMW expects <lid> <state> <lr> <beta1> <beta2> <eps> <wd> <flags>"
                                     : "OPTIM_MULTI_SGD expects <lid> <state> <lr> <momentum> <dampening> <wd> <flags>"));
    RtOptimList *l = rt_optim_get_list(st, toks[3], OPT_ERR);
    RtOptimStateReg *reg = NULL;
    RtSlot *s = l ? rt_optim_state_slot(st, toks[4], &reg, OPT_ERR) : NULL;
    if (!l || !s || !rt_optim_check_live(st, l, OPT_ERR)) return -1;
    if (fused_adamw) flags |= RT_OPTIM_F_DECOUPLED;
    uint32_t fl = (uint32_t)flags, nb = l->n_blocks;
    CUdeviceptr pblk = l->desc_dev + (CUdeviceptr)l->blk_off, ptens = l->desc_dev + 64, pst = s->dev_ptr;
    uint64_t chunk = l->chunk;
    int64_t cap_mode = 0;
    uint8_t *cg = rt_opt_cg_buf(st, &cap_mode);
    if (vid == 20) {
        float mn = (float)fv[0];
        int64_t vrc = w7_opt_validate_gnorm(rt_opt_f32b(mn), fl);
        if (vrc < 0) return OPT_BAD(vrc == -1 ? "unknown OPTIM_MULTI_GRAD_NORM flags"
                                               : "max_norm must be finite and >= 0 (0 = no clipping)");
        if (cap_mode == 1 && w7_opt_cgraph_slot(cg, 73, (int64_t)reg->h, 0) == -3 && cg[72] >= 4u)
            return OPT_FAIL("ERR_CAPTURE", "raw CGRAPH supports at most 4 optimizer states");
        CUdeviceptr ppart = l->desc_dev + (CUdeviceptr)l->part_off;
        uint32_t gword = (uint32_t)(w7_opt_kind_info(l->kind) >> 8);
        void *params[9] = { &pblk, &ptens, &chunk, &pst, &nb, &gword, &mn, &fl, &ppart };
        CUfunction fn = (l->grad_dt == DT_BF16) ? cx->fn_gnorm_bf16 : cx->fn_gnorm_f32;
        if (!rt_opt_launch(st, fn, l, 0, params, "OPTIM_MULTI_GRAD_NORM", OPT_ERR)) return -1;
        (void)w7_opt_note_gnorm(OPT_RW(*reg), cg, cg ? 73 : 0, cap_mode, fl);
        return 1;
    }
    int64_t sk = w11_oe_opt_step_check(vid, ntoks, (int64_t)flags, l->kind);
    if (sk < 0)
        return OPT_BAD(sk == -2 ? "OPTIM_MULTI_ADAMW needs an ADAM or AMP list" : "OPTIM_MULTI_SGD needs an SGD list");
    int64_t vrc = (vid == 21) ? w7_opt_validate_adamw(rt_opt_f64b(fv[0]), rt_opt_f64b(fv[1]), rt_opt_f64b(fv[2]),
                                rt_opt_f64b(fv[3]), rt_opt_f64b(fv[4]), fl)
        : w7_opt_validate_sgd(rt_opt_f64b(fv[0]), rt_opt_f64b(fv[1]), rt_opt_f64b(fv[2]), rt_opt_f64b(fv[3]), fl);
    if (vrc < 0) return OPT_BAD(vrc == -1 ? (vid == 21 ? "unknown OPTIM_MULTI_ADAMW flags" : "unknown OPTIM_MULTI_SGD flags")
                                           : (vid == 21 ? "bad AdamW hyperparameters"
                                                        : "bad SGD hyperparameters (nesterov needs momentum > 0 and dampening = 0)"));
    int64_t rc = w7_opt_cgraph_opt_step(OPT_RO(*reg), cg, cg ? 73 : 0, cap_mode, fl, 0);
    if (!rt_optim_round_err(rc, OPT_ERR) || !rt_optim_check_step_ceiling(st, s, reg, fl, OPT_ERR)) return -1;
    void *pa[11] = { &pblk, &ptens, &chunk, &pst, &nb, &fl, &fv[0], &fv[1], &fv[2], &fv[3], &fv[4] };
    CUfunction fn = (vid == 22) ? cx->fn_sgd_f32 : (l->kind == RT_OPTIM_KIND_AMP ? cx->fn_adamw_amp : cx->fn_adamw_f32);
    if (!rt_opt_launch(st, fn, l, 0, pa, vid == 21 ? "OPTIM_MULTI_ADAMW" : "OPTIM_MULTI_SGD", OPT_ERR)) return -1;
    if (cap_mode == 1) (void)w7_opt_cgraph_opt_step(OPT_RO(*reg), cg, 73, 1, fl, 1);
    else if (cap_mode == 0) rt_optim_note_opt(reg, fl);
    return 1;
}

static RtSlot *rt_optim_state_slot_any(RtState *st, const char *tok, bool writable, RtOptimStateReg **out_reg, OPT_ERROR) {
    if (st->is_cuda) return rt_optim_state_slot(st, tok, out_reg, OPT_ERR);
    uint64_t h = 0;
    if (out_reg) *out_reg = NULL;
    if (!rt_parse_u64(tok, &h)) return O_ERR("ERR_INVALID_ARG", "bad CPU optim state handle"), NULL;
    RtSlot *s = rt_lookup_any(st, h);
    int64_t fl = s ? (1 | (s->is_cuda ? 2 : 0) | (s->host_ptr ? 4 : 0) | (s->is_mmap ? 8 : 0) | (s->is_readonly ? 16 : 0)) : 0;
    if (!w11_oe_opt_state_slot_check(fl, s ? (int64_t)s->dtype : 0, s ? s->numel : 0, writable, 1))
        return O_ERR("ERR_INVALID_ARG", "CPU optim state must be a writable f32[64] slot"), NULL;
    return s;
}

/* ---- OPTIM_TRAIN_* (training-step span kernels; RT_TRAIN_OPT_MODULE in rt_cuda_optim_ptx.h) ---- */

static bool rt_train_opt_ensure(RtState *st, RtOptimCtx *cx, OPT_ERROR) {
    if (cx->topt.mod) return true;
    if (st->cu.is_capturing)
        return O_ERR("ERR_INVALID_ARG", "OPTIM_TRAIN_* module not loaded yet: issue OPTIM_TRAIN_SPANS before CGRAPH_BEGIN");
#ifndef ALIEN_ML_HAVE_GENERATED_PTX
    return O_ERR("ERR_NO_CUDA", "train_opt: built without generated PTX overlay");
#else
    static const char *const k_names[6] = {
        "alien_train_span_adamw", "alien_train_span_sumsq", "alien_train_splitk_reduce",
        "alien_train_embed_clear", "alien_train_embed_scatter", "alien_train_embed_sumsq"
    };
    CUfunction *dsts[6] = {
        &cx->topt.adamw, &cx->topt.sumsq, &cx->topt.reduce, &cx->topt.eclear, &cx->topt.escatter, &cx->topt.esumsq
    };
    CUmodule mod = NULL;
    CUresult r = st->cu.cuModuleLoadDataEx(&mod, RT_TRAIN_OPT_MODULE, 0, NULL, NULL);
    return rt_opt_bind_mod(st, mod, r, &cx->topt.mod, dsts, k_names, 6, "OPTIM_TRAIN", OPT_ERR);
#endif
}

static RtTrainSpanList *rt_train_list(RtOptimCtx *cx, const char *tok, OPT_ERROR) {
    int64_t id = 0;
    if (!rt_parse_i64(tok, &id) || id < 1 || id >= RT_TRAIN_MAX_LISTS || !cx->tspans[id].in_use)
        return O_ERR("ERR_INVALID_ARG", "OPTIM_TRAIN: unknown span list id"), NULL;
    return &cx->tspans[id];
}

static void rt_train_release_desc(RtState *st, RtOptimCtx *cx, RtTrainSpanList *l) {
    if (!l->dev) return;
    RtOptimList tmp = {.desc_dev = l->dev, .desc_alloc = l->alloc, .desc_bytes = l->bytes, .graph_mask = l->graph_mask};
    rt_optim_release_desc(st, cx, &tmp);
    l->dev = l->alloc = l->bytes = l->graph_mask = 0;
    l->packed = false;
}

static bool rt_train_parse_xf_arg(RtState *st, const char *tok, XfArg *xa, RtOptXfArg *oa, OPT_ERROR) {
    if (!rt_xf_arg(st, tok, xa, OPT_ERR)) return false;
    /* rt_xf_arg already resolved and generation-checked the handle. */
    if (xa->present && strcspn(tok, "+") >= 32) return false;
    RtSlot *s = xa->slot;
    *oa = (RtOptXfArg){xa->present, xa->dt, xa->avail, xa->ptr, s ? rt_slot_handle(st, s) : 0,
                       s ? s->dev_ptr : 0, s ? s->numel : 0};
    return true;
}

static bool rt_train_live(RtState *st, const RtTrainSpanList *l) {
    for (int x = 0; x < l->n; ++x) {
        for (int i = 0; i < RT_TS_NOPS; ++i) {
            if (!l->recs[x].h[i]) continue;
            RtSlot *s = rt_lookup_handle(st, l->recs[x].h[i]);
            if (!s || !s->is_cuda || s->dev_ptr != l->recs[x].base[i] || s->numel != l->recs[x].numel[i]) return false;
        }
    }
    return true;
}

static int rt_train_spans_pack(RtState *st, RtOptimCtx *cx, char **toks, int ntoks, OPT_ERROR) {
    RtTrainSpanList *l = ntoks == 4 ? rt_train_list(cx, toks[3], OPT_ERR) : NULL;
    if (ntoks != 4 || (l && st->cu.is_capturing)) return OPT_PARSE("OPTIM_TRAIN_SPANS_PACK expects <id>, outside capture");
    if (!l) return -1;
    /* One allocation, bounded by RT_TRAIN_MAX_SPANS. Only the table prefix goes to the device. */
    size_t bytes = l->n * RT_TRAIN_SPAN_WORDS * sizeof(uint64_t), iv_bytes = l->n * 288u + 1024u;
    uint8_t *w = malloc(bytes + iv_bytes);
    if (!w) return OPT_OOM("OPTIM_TRAIN_SPANS_PACK: host table");
    const uint8_t *recs = (const uint8_t *)l->recs;
    size_t len = l->n * sizeof(*l->recs);
    bool packed = w7_opt_train_pack_table(recs, len, l->n, w, bytes) == 1;
    if (!packed || !rt_train_live(st, l) || w7_opt_train_disjoint(recs, len, l->n, 0, 0, w + bytes, iv_bytes) != 1) {
        free(w);
        return OPT_BAD(packed ? "OPTIM_TRAIN_SPANS_PACK: operand freed/reallocated or written range overlaps"
                              : "OPTIM_TRAIN_SPANS_PACK: unset span");
    }
    rt_optim_reap_zombies(st, cx);
    rt_train_release_desc(st, cx, l);
    CUdeviceptr dev = 0;
    size_t alloc = 0;
    if (!rt_opt_upload(st, w, bytes, bytes, true, &dev, &alloc, OPT_ERR)) return -1;
    *l = (RtTrainSpanList){.in_use = true, .packed = true, .n = l->n, .recs = l->recs, .dev = dev, .alloc = alloc, .bytes = bytes};
    return 1;
}

static int rt_train_span_op(RtState *st, RtOptimCtx *cx, bool adamw, char **toks, int ntoks, OPT_ERROR) {
    XfArg state;
    double lr = 0, b1 = 0, b2 = 0, eps = 0, wd = 0, mn = 0;
    uint64_t state_h = 0;
    if (ntoks != (adamw ? 11 : 5))
        return OPT_PARSE(adamw ? "OPTIM_TRAIN_SPAN_ADAMW expects <id> <state> <lr> <b1> <b2> <eps> <wd> <max_norm>"
                                 : "OPTIM_TRAIN_SPAN_SUMSQ expects <id> <state>");
    RtTrainSpanList *l = rt_train_list(cx, toks[3], OPT_ERR);
    if (!l || !rt_xf_arg(st, toks[4], &state, OPT_ERR)) return -1;
    if (adamw && (!rt_xf_f64(toks[5], &lr) || !rt_xf_f64(toks[6], &b1) || !rt_xf_f64(toks[7], &b2) ||
                  !rt_xf_f64(toks[8], &eps) || !rt_xf_f64(toks[9], &wd) || !rt_xf_f64(toks[10], &mn)))
        return OPT_PARSE("OPTIM_TRAIN_SPAN_ADAMW: bad lr/b1/b2/eps/wd/max_norm");
    float decay = (float)(1.0 - lr * wd), feps = (float)eps, fmn = (float)mn;
    if (adamw && w7_opt_train_validate_adamw(rt_opt_f64b(lr), rt_opt_f64b(b1), rt_opt_f64b(b2),
                                             rt_opt_f64b(eps), rt_opt_f64b(wd), rt_opt_f64b(mn),
                                             rt_opt_f32b(decay), rt_opt_f32b(feps), rt_opt_f32b(fmn)) != 1)
        return OPT_BAD("OPTIM_TRAIN_SPAN_ADAMW: invalid hyperparameters");
    RtOptXfArg arg = {.present = state.present, .dt = state.dt, .avail = state.avail, .ptr = state.ptr};
    int64_t gx = w7_opt_train_validate_span(OPT_RO(arg), l->n, adamw ? 35 : 34, st->cu.xform_sm_count, NULL, 0);
    if (!gx || !rt_parse_u64(toks[4], &state_h)) return OPT_BAD("OPTIM_TRAIN: state must be a whole f32 slot of >= 8");
    if (!l->packed || !l->dev) return OPT_BAD("OPTIM_TRAIN: span list is not packed (OPTIM_TRAIN_SPANS_PACK)");
    CUdeviceptr s_lo = state.ptr, s_hi = state.ptr + 8 * sizeof(float);
    if (!rt_train_live(st, l) || w7_opt_train_state_disjoint((const uint8_t *)l->recs, l->n * sizeof(*l->recs),
                                    l->n, (int64_t)s_lo, (int64_t)s_hi) != 1)
        return OPT_BAD("OPTIM_TRAIN: span operand freed/reallocated or overlaps state");
    if (!rt_train_opt_ensure(st, cx, OPT_ERR)) return -1;
    if (st->cu.is_capturing) {
        if (!rt_opt_capture_reader(st, OPT_ERR) || !rt_cuda_flash_capture_slots(st, &state_h, 1, OPT_ERR)) return -1;
        for (int x = 0; x < l->n; ++x)
            if (!rt_cuda_flash_capture_slots(st, l->recs[x].h, RT_TS_NOPS, OPT_ERR)) return -1;
        l->graph_mask |= 1ULL << st->cu.capturing_gid;
    }
    CUdeviceptr tp = l->dev, sp = state.ptr;
    int n = l->n;
    if (!adamw) {
        void *params[] = { &tp, &n, &sp };
        return rt_opt_launch(st, cx->topt.sumsq, NULL, gx, params, "OPTIM_TRAIN_SPAN_SUMSQ", OPT_ERR) ? 1 : -1;
    }
    float omb1 = (float)(1.0 - b1), fb2 = (float)b2, omb2 = (float)(1.0 - b2);
    void *params[] = { &tp, &n, &sp, &decay, &omb1, &fb2, &omb2, &feps, &fmn };
    return rt_opt_launch(st, cx->topt.adamw, NULL, gx, params, "OPTIM_TRAIN_SPAN_ADAMW", OPT_ERR) ? 1 : -1;
}

static int rt_train_opt_dispatch(RtState *st, int64_t vid, char **toks, int ntoks, char *payload,
                                 size_t payload_sz, OPT_ERROR) {
    RtOptimCtx *cx = rt_optim_ctx(st, OPT_ERR);
    if (!cx) return -1;
    int64_t fm = (st->cu.cuModuleLoadDataEx ? 1 : 0) | (st->cu.cuModuleGetFunction ? 2 : 0) |
                 (st->cu.cuLaunchKernel ? 4 : 0) | (st->cu.cuMemcpyHtoD_v2 ? 8 : 0) | (st->cu.cuModuleUnload ? 16 : 0);
    if (!w11_oe_opt_train_sm_ok(st->cu.is_mock, (const uint8_t *)st->sm_arch, strlen(st->sm_arch), fm))
        return OPT_FAIL("ERR_UNSUPPORTED", "OPTIM_TRAIN_* requires a physical sm_80 or later device and a complete driver API");
    if (vid == 30) { /* OPTIM_TRAIN_SPANS_NEW */
        if (!rt_train_opt_ensure(st, cx, OPT_ERR)) return -1;
        int64_t n = 0;
        if (ntoks != 4 || !rt_parse_i64(toks[3], &n) || n < 1 || n > RT_TRAIN_MAX_SPANS || st->cu.is_capturing)
            return OPT_PARSE("OPTIM_TRAIN_SPANS_NEW expects <n> (1..4096), outside capture");
        int id = (int)w11_oe_opt_find_free_list(OPT_RO(cx->tspans),
                                               sizeof(RtTrainSpanList), offsetof(RtTrainSpanList, in_use),
                                               RT_TRAIN_MAX_LISTS);
        if (id < 0) return OPT_OOM("OPTIM_TRAIN_SPANS_NEW: too many span lists");
        RtTrainSpanList *l = &cx->tspans[id];
        if (l->dev) rt_train_release_desc(st, cx, l);
        free(l->recs);
        memset(l, 0, sizeof(*l));
        l->recs = (RtTrainSpanRec *)calloc((size_t)n, sizeof(RtTrainSpanRec));
        if (!l->recs) return OPT_OOM("OPTIM_TRAIN_SPANS_NEW: host list");
        l->n = (int)n; l->in_use = true;
        snprintf(payload, payload_sz, "%d", id);
        return 1;
    }
    if (vid == 31) { /* OPTIM_TRAIN_SPANS */
        int64_t first = -1, nn = 0;
        RtTrainSpanList *l = ntoks >= 6 ? rt_train_list(cx, toks[3], OPT_ERR) : NULL;
        if (ntoks < 6) return OPT_PARSE("OPTIM_TRAIN_SPANS expects <id> <first> <k> ...");
        if (!l) return -1;
        if (!rt_parse_i64(toks[4], &first) || !rt_parse_i64(toks[5], &nn) || first < 0 || first >= l->n ||
            nn < 1 || nn > l->n - first || ntoks != 6 + 9 * nn || st->cu.is_capturing)
            return OPT_PARSE("OPTIM_TRAIN_SPANS bad range or token count, or capturing");
        l->packed = false;
        const int tokidx[RT_TS_NOPS] = { 0, 1, 2, 3, 4, 7 };
        for (int64_t i = 0; i < nn; ++i) {
            char **t = toks + 6 + 9 * i;
            XfArg xa[RT_TS_NOPS];
            RtOptXfArg oa[RT_TS_NOPS];
            int64_t cnt = 0, gk = -1, rl = 0;
            for (int k = 0; k < RT_TS_NOPS; ++k)
                if (!rt_train_parse_xf_arg(st, t[tokidx[k]], &xa[k], &oa[k], OPT_ERR)) return -1;
            RtTrainSpanRec r;
            if (!rt_parse_i64(t[5], &cnt) || !rt_parse_i64(t[6], &gk) || !rt_parse_i64(t[8], &rl) ||
                w7_opt_train_validate_span(OPT_RO(oa), cnt, gk, rl, OPT_RW(r)) != 1)
                return OPT_BAD("OPTIM_TRAIN_SPANS: invalid span operand/dtype/alignment/count");
            l->recs[first + i] = r;
        }
        return 1;
    }
    if (vid == 32) return rt_train_spans_pack(st, cx, toks, ntoks, OPT_ERR);
    if (vid == 33) { /* OPTIM_TRAIN_SPANS_FREE */
        RtTrainSpanList *l = ntoks == 4 ? rt_train_list(cx, toks[3], OPT_ERR) : NULL;
        if (ntoks != 4 || (l && st->cu.is_capturing)) return OPT_PARSE("OPTIM_TRAIN_SPANS_FREE expects <id>, outside capture");
        if (!l) return -1;
        rt_train_release_desc(st, cx, l);
        free(l->recs);
        memset(l, 0, sizeof(*l));
        rt_optim_reap_zombies(st, cx);
        return 1;
    }
    if (vid == 34 || vid == 35) return rt_train_span_op(st, cx, vid == 35, toks, ntoks, OPT_ERR);
    if (vid == 36) { /* OPTIM_TRAIN_SPLITK_REDUCE */
        XfArg parts, out;
        int64_t ns = 0, n = 0;
        if (ntoks != 7 || !rt_parse_i64(toks[4], &ns) || !rt_parse_i64(toks[5], &n))
            return OPT_PARSE("OPTIM_TRAIN_SPLITK_REDUCE expects <parts> <nsplit> <n> <out>");
        if (!rt_xf_arg(st, toks[3], &parts, OPT_ERR) || !rt_xf_arg(st, toks[6], &out, OPT_ERR)) return -1;
        int64_t gx = w7_opt_train_plan_splitk(ns, n, parts.present, parts.dt, parts.avail,
                                              (int64_t)parts.ptr, out.present, out.dt,
                                              out.avail, (int64_t)out.ptr, st->cu.xform_sm_count);
        if (gx < 0) return OPT_BAD("OPTIM_TRAIN_SPLITK_REDUCE: invalid/unaligned/overlapping args");
        if (!rt_train_opt_ensure(st, cx, OPT_ERR)) return -1;
        CUdeviceptr pp = parts.ptr, op = out.ptr;
        int nsplit = (int)ns, obf = out.dt == DT_BF16;
        void *params[] = { &pp, &nsplit, &n, &op, &obf };
        return rt_opt_launch(st, cx->topt.reduce, NULL, gx, params, "OPTIM_TRAIN_SPLITK_REDUCE", OPT_ERR) ? 1 : -1;
    }
    if (vid == 37 || vid == 38) { /* OPTIM_TRAIN_EMBED_BWD / EMBED_SUMSQ */
        bool bwd = (vid == 37);
        int nt = bwd ? 5 : 2;
        int64_t m64 = 0, d64 = 0, v64 = 0;
        if (ntoks != (bwd ? 11 : 9) || !rt_parse_i64(toks[3 + nt], &m64) ||
            !rt_parse_i64(toks[4 + nt], &d64) || !rt_parse_i64(toks[5 + nt], &v64) ||
            w7_opt_train_plan_embed(bwd, m64, d64, v64, NULL, 0) == -1)
            return OPT_PARSE(bwd ? "OPTIM_TRAIN_EMBED_BWD expects <dout> <ids> <prev> <grad> <mask> <m> <d> <v>"
                                   : "OPTIM_TRAIN_EMBED_SUMSQ expects <grad> <ids> <m> <d> <v> <state>");
        XfArg xa[5];
        RtOptXfArg oa[5];
        for (int i = 0; i < nt; ++i) if (!rt_train_parse_xf_arg(st, toks[3 + i], &xa[i], &oa[i], OPT_ERR)) return -1;
        if (!bwd && !rt_train_parse_xf_arg(st, toks[8], &xa[2], &oa[2], OPT_ERR)) return -1;
        int64_t gx = w7_opt_train_plan_embed(bwd, m64, d64, v64, OPT_RO(oa));
        if (gx < 0) return OPT_FAIL(gx == -1 ? "ERR_PARSE" : "ERR_INVALID_ARG",
                  gx == -1 ? "OPTIM_TRAIN_EMBED: bad m/d/v" : "OPTIM_TRAIN_EMBED: invalid operands, alignment, or overlap");
        if (!rt_train_opt_ensure(st, cx, OPT_ERR)) return -1;
        int m = (int)m64, d = (int)d64, v = (int)v64;
        if (!bwd) {
            CUdeviceptr gp = xa[0].ptr, ip = xa[1].ptr, sp = xa[2].ptr;
            void *params[] = { &gp, &ip, &m, &d, &v, &sp };
            return rt_opt_launch(st, cx->topt.esumsq, NULL, gx, params, "OPTIM_TRAIN_EMBED_SUMSQ", OPT_ERR) ? 1 : -1;
        }
        CUdeviceptr dp = xa[0].ptr, ip = xa[1].ptr, pp = xa[2].ptr, gp = xa[3].ptr, mp = xa[4].ptr;
        void *clear[] = { &pp, &gp, &mp, &m, &d, &v };
        void *scatter[] = { &dp, &ip, &pp, &gp, &mp, &m, &d, &v };
        return rt_opt_launch(st, cx->topt.eclear, NULL, gx, clear, "OPTIM_TRAIN_EMBED_BWD clear", OPT_ERR) &&
               rt_opt_launch(st, cx->topt.escatter, NULL, gx, scatter, "OPTIM_TRAIN_EMBED_BWD scatter", OPT_ERR) ? 1 : -1;
    }
    return OPT_PARSE("unknown OPTIM_TRAIN_* verb");
}

static int rt_opt_list_rpc(RtState *st, RtOptimCtx *cx, int64_t vid, char **toks, int ntoks,
                           char *payload, size_t payload_sz, OPT_ERROR) {
    if (vid == 10) { /* OPTIM_LIST_NEW */
        int n = 0;
        int64_t kind = ntoks == 5 ? w7_opt_parse_kind((const uint8_t *)toks[3], strlen(toks[3])) : 0;
        if (kind == 0 || !rt_parse_int(toks[4], &n) || n < 0 || n > RT_OPTIM_MAX_TENSORS)
            return OPT_PARSE("OPTIM_LIST_NEW expects <G|ADAM|AMP|SGD> <n_tensors>");
        int lid = (int)w11_oe_opt_find_free_list(OPT_RO(cx->lists), sizeof(RtOptimList), offsetof(RtOptimList, in_use),
                                                RT_OPTIM_MAX_LISTS);
        if (lid < 0) return OPT_OOM("too many optimizer lists");
        RtOptimList *l = &cx->lists[lid];
        memset(l, 0, sizeof(*l));
        l->kind = (int)kind;
        l->arity = (int)(w7_opt_kind_info(kind) & 255);
        l->n_tensors = n;
        size_t nh = (size_t)n * (size_t)l->arity;
        l->handles = (uint64_t *)calloc(nh > 0 ? nh : 1, sizeof(uint64_t));
        l->wd = (double *)malloc((n > 0 ? (size_t)n : 1) * sizeof(double));
        if (!l->handles || !l->wd) {
            rt_optim_list_reset(l);
            return OPT_OOM("optim list allocation failed");
        }
        for (int i = 0; i < n; ++i) l->wd[i] = -1.0;
        l->in_use = true;
        snprintf(payload, payload_sz, "%d", lid);
        return 1;
    }
    if (vid == 11) { /* OPTIM_LIST_ADD */
        if (ntoks < 4) return OPT_PARSE("OPTIM_LIST_ADD expects <lid> <handles...>");
        RtOptimList *l = rt_optim_get_list(st, toks[3], OPT_ERR);
        if (!l) return -1;
        int64_t base64 = w11_oe_opt_list_add_check(ntoks, l->arity, l->n_added, l->n_tensors);
        if (base64 < 0) return OPT_BAD("OPTIM_LIST_ADD handle count must be whole tuples within n_tensors");
        int nh = ntoks - 4;
        size_t base = (size_t)base64;
        for (int i = 0; i < nh; ++i) {
            uint64_t h = 0;
            if (!rt_parse_u64(toks[4 + i], &h) || !rt_lookup_handle(st, h))
                return OPT_BAD("OPTIM_LIST_ADD got an invalid handle");
            l->handles[base + (size_t)i] = h;
        }
        l->n_added += nh / l->arity;
        snprintf(payload, payload_sz, "%d", l->n_added);
        return 1;
    }
    if (vid == 12) { /* OPTIM_LIST_WD */
        int start = 0;
        if (ntoks < 5 || !rt_parse_int(toks[4], &start)) return OPT_PARSE("OPTIM_LIST_WD expects <lid> <start> <wd...>");
        RtOptimList *l = rt_optim_get_list(st, toks[3], OPT_ERR);
        if (!l) return -1;
        int64_t nv64 = w11_oe_opt_list_wd_check(ntoks, l->packed, start, l->n_tensors);
        if (nv64 < 0)
            return OPT_BAD(nv64 == -2 ? "OPTIM_LIST_WD must precede OPTIM_PACK_LIST" : "OPTIM_LIST_WD range out of bounds");
        int nv = (int)nv64;
        for (int i = 0; i < nv; ++i) {
            double w = 0.0;
            if (!rt_optim_parse_f64(toks[5 + i], &w) || !isfinite(w)) return OPT_PARSE("OPTIM_LIST_WD bad weight decay");
            l->wd[start + i] = w < 0.0 ? -1.0 : w;
        }
        snprintf(payload, payload_sz, "%d", nv);
        return 1;
    }
    if (vid == 13) { /* OPTIM_PACK_LIST */
        uint64_t chunk = 0;
        if (ntoks < 4 || ntoks > 5 || (ntoks == 5 && !rt_parse_u64(toks[4], &chunk)))
            return OPT_PARSE("OPTIM_PACK_LIST expects <lid> [chunk]");
        RtOptimList *l = rt_optim_get_list(st, toks[3], OPT_ERR);
        if (!l) return -1;
        if (!st->cu.is_capturing) rt_optim_reap_zombies(st, cx);
        return rt_optim_pack(st, l, chunk, payload, payload_sz, OPT_ERR) ? 1 : -1;
    }
    if (vid == 14) { /* OPTIM_LIST_FREE */
        if (ntoks != 4) return OPT_PARSE("OPTIM_LIST_FREE expects <lid>");
        RtOptimList *l = rt_optim_get_list(st, toks[3], OPT_ERR);
        if (!l) return -1;
        if (st->cu.is_capturing) return OPT_BAD("OPTIM_LIST_FREE is not allowed during CUDA Graph capture");
        rt_optim_release_desc(st, cx, l);
        rt_optim_list_reset(l);
        rt_optim_reap_zombies(st, cx);
        return 1;
    }
    return 0;
}

static int rt_opt_state_rpc(RtState *st, RtOptimCtx *cx, int64_t vid, char **toks, int ntoks,
                            char *payload, size_t payload_sz, OPT_ERROR) {
    if (vid == 15) { /* OPTIM_STATE_NEW */
        double scale = 1.0, growth = 2.0, backoff = 0.5;
        int interval = 2000;
        if (ntoks != 7 || !rt_optim_parse_f64(toks[3], &scale) || !rt_optim_parse_f64(toks[4], &growth) ||
            !rt_optim_parse_f64(toks[5], &backoff) || !rt_parse_int(toks[6], &interval))
            return OPT_PARSE("OPTIM_STATE_NEW expects <init_scale> <growth_factor> <backoff_factor> <growth_interval>");
        RtOptimStateImg img;
        if (w7_opt_state_init(OPT_RW(img), rt_opt_f64b(scale), rt_opt_f32b((float)scale),
                              rt_opt_f64b(growth), rt_opt_f64b(backoff), interval) != 1)
            return OPT_BAD("bad GradScaler parameters");
        if (st->is_cuda && st->cu.is_capturing) return OPT_BAD("OPTIM_STATE_NEW is not allowed during CUDA Graph capture");
        int reg = -1;
        if (st->is_cuda) {
            for (int i = 0; i < RT_OPTIM_MAX_STATES && reg < 0; ++i) {
                if (cx->states[i].h == 0 || !rt_lookup_any(st, cx->states[i].h)) reg = i;
            }
            if (reg < 0) return OPT_OOM("too many live optimizer states");
        }
        uint64_t h = 0;
        char ebuf[160] = { 0 };
        int slot = rt_alloc_slot_ex(st, DT_F32, RT_OPTIM_STATE_LANES, false, &h, ebuf, sizeof(ebuf));
        if (slot < 0) { rt_op_errf(OPT_ERR, "ERR_OOM", "optim state alloc failed: %s", ebuf); return -1; }
        if (!rt_optim_state_io(st, &st->slots[slot], &img, true, OPT_ERR)) {
            rt_free_slot_idx(st, slot);
            return -1;
        }
        st->slots[slot].is_optim_state = true;
        if (st->is_cuda) cx->states[reg] = (RtOptimStateReg){.h = h, .step_exact = true};
        snprintf(payload, payload_sz, "%" PRIu64, h);
        return 1;
    }
    if (vid == 16 || vid == 17) { /* OPTIM_STATE_READ / OPTIM_STATE_DUMP */
        if (ntoks != 4) return OPT_PARSE(vid == 16 ? "OPTIM_STATE_READ expects <state>" : "OPTIM_STATE_DUMP expects <state>");
        RtOptimStateReg *reg = NULL;
        RtSlot *s = rt_optim_state_slot_any(st, toks[3], false, &reg, OPT_ERR);
        if (!s) return -1;
        RtOptimStateImg img;
        if (!rt_optim_state_io(st, s, &img, false, OPT_ERR)) return -1;
        if (reg && !reg->step_exact) {
            reg->step_ub = rt_optim_decode_step(img.step);
            reg->step_exact = true;
        }
        if (vid == 16) {
            /* fabs() strips the NaN sign bit so clients always see "nan", never "-nan". */
            double tn = isnan(img.total_norm) ? fabs((double)img.total_norm) : (double)img.total_norm;
            double cc = isnan(img.clip_coef) ? fabs((double)img.clip_coef) : (double)img.clip_coef;
            double nsq = isnan(img.norm_sq) ? fabs((double)img.norm_sq) : (double)img.norm_sq;
            snprintf(payload, payload_sz, "%.9g %.9g %.9g %.9g %.9g %u %u %.9g",
                     tn, (double)img.found_inf, cc, (double)img.step, (double)img.scale,
                     img.growth_tracker, img.skipped, nsq);
            return 1;
        }
        uint32_t nf = st->is_cuda ? (reg && reg->norm_pending ? 1u : (reg && reg->norm_round > reg->adv_round ? 2u : 0u))
                                  : (uint32_t)(img.reserved[0] & 3u);
        if (w7_opt_state_dump_fmt(OPT_RO(img), nf, (uint8_t *)payload, (int64_t)payload_sz) < 0)
            return OPT_FAIL("ERR_INTERNAL", "OPTIM_STATE_DUMP buffer too small");
        return 1;
    }
    if (vid == 18) { /* OPTIM_STATE_RESTORE */
        uint8_t tb[1024];
        uint32_t sp[42] = { 0 };
        size_t tl = 0;
        uint64_t st_b = 0, rtail[3] = { 0 };
        bool pok = (ntoks == 14 || ntoks == 17 || ntoks == 18 || ntoks == 20 || ntoks == 21) && toks[4] &&
                   w7_opt_parse_hex((const uint8_t *)toks[4], strlen(toks[4]), 1, (uint8_t *)&st_b, 8) == 1;
        for (int i = 5; pok && i < ntoks; ++i) {
            const char *p = toks[i];
            int64_t len = p ? w7_opt_parse_hex((const uint8_t *)p, strlen(p), 2, tb + tl, sizeof(tb) - tl) : 0;
            if (!len) { pok = false; break; }
            sp[2 * i] = (uint32_t)tl;
            sp[2 * i + 1] = (uint32_t)len;
            tl += (size_t)len;
        }
        RtOptimStateImg img;
        bool rok = pok && w11_oe_opt_restore_parse(ntoks, (int64_t)st_b, tb, tl, OPT_RO(sp), OPT_RW(img), OPT_RW(rtail)) == 1;
        if (!rok) return OPT_PARSE("OPTIM_STATE_RESTORE expects <state> and 10..17 OPTIM_STATE_DUMP fields");
        RtOptimStateReg *reg = NULL;
        RtSlot *s = rt_optim_state_slot_any(st, toks[3], true, &reg, OPT_ERR);
        if (!s) return -1;
        if (ntoks < 18) img.total_norm = rtail[0] ? INFINITY : sqrtf(img.norm_sq);
        if (w7_opt_state_restore_check(OPT_RW(img), rt_opt_f64b((double)img.scale),
                                       (int64_t)rtail[1], (int64_t)rtail[0], (int64_t)rtail[2], ntoks == 21 ? 1 : 0) != 1)
            return OPT_BAD("OPTIM_STATE_RESTORE invalid field values");
        if (!rt_optim_state_io(st, s, &img, true, OPT_ERR)) return -1;
        if (reg) rt_opt_publish(reg, 2 + img.reserved[0], img.step);
        return 1;
    }
    return 0;
}

/* Handled success (1), error (-1) or unknown verb (0). */
static int rt_cuda_optim_try_dispatch(RtState *st, const char *verb, char **toks, int ntoks,
                                      char *payload, size_t payload_sz, OPT_ERROR) {
    int64_t vid = verb ? w7_opt_classify_verb((const uint8_t *)verb, strlen(verb)) : 0;
    if (vid == 0) return 0;
    payload[0] = '\0';
    bool fused_adamw = (vid == 1);
    if (vid == 1) vid = 21;
    else if (vid == 2) vid = 20;
    else if (vid >= 3 && vid <= 5) {
        if (vid == 3) {
            RtOptimCtx *cx = rt_optim_ctx(st, OPT_ERR);
            return cx && rt_train_xent(st, &cx->train, toks, ntoks, OPT_ERR) ? 1 : -1;
        }
        if (!st->is_cuda || !st->cu.loaded) return OPT_FAIL("ERR_NO_CUDA", "fused backward requires the CUDA backend");
        bool ok = (vid == 4) ? rt_xf_swiglu_bwd(st, toks, ntoks, OPT_ERR) : rt_xf_rmsnorm_bwd(st, toks, ntoks, OPT_ERR);
        return ok ? 1 : -1;
    }
    if (vid == -2 || (vid >= 30 && vid <= 38)) return rt_train_opt_dispatch(st, vid, toks, ntoks, payload, payload_sz, OPT_ERR);
    bool is_state_verb = (vid >= 15 && vid <= 19);
    if ((st->is_cuda || !is_state_verb) && !rt_cuda_ensure_optim_mod(st, OPT_ERR)) return -1;
    RtOptimCtx *cx = st->is_cuda ? st->cu.optim_ctx : NULL;

    if (vid >= 10 && vid <= 14) return rt_opt_list_rpc(st, cx, vid, toks, ntoks, payload, payload_sz, OPT_ERR);
    if (vid >= 15 && vid <= 18) return rt_opt_state_rpc(st, cx, vid, toks, ntoks, payload, payload_sz, OPT_ERR);
    if (vid == 19) { /* OPTIM_STATE_SET */
        if (ntoks == 8 && strcmp(toks[4], "step") == 0) {
            uint64_t step_n = 0;
            double b1 = 0.0, b2 = 0.0;
            if (!rt_parse_u64(toks[5], &step_n) || step_n > 16777215ULL ||
                !rt_optim_parse_f64(toks[6], &b1) || !rt_optim_parse_f64(toks[7], &b2) ||
                w7_opt_validate_adamw(0, rt_opt_f64b(b1), rt_opt_f64b(b2), 0, 0, 0) != 0)
                return OPT_BAD("OPTIM_STATE_SET step expects <N in 0..2^24-1> <beta1> <beta2>");
            RtOptimStateReg *reg = NULL;
            RtSlot *s = rt_optim_state_slot_any(st, toks[3], true, &reg, OPT_ERR);
            if (!s) return -1;
            RtOptimStateImg img;
            if (!rt_optim_state_io(st, s, &img, false, OPT_ERR)) return -1;
            img.step = (float)step_n;
            img.beta1_pow = step_n == 0 ? 1.0 : pow(b1, (double)step_n);
            img.beta2_pow = step_n == 0 ? 1.0 : pow(b2, (double)step_n);
            img.acc_sq = 0.0;
            img.acc_inf = 0u;
            img.norm_ticket = 0u;
            img.opt_ticket = 0u;
            img.reserved[0] = 0u;
            if (!rt_optim_state_io(st, s, &img, true, OPT_ERR)) return -1;
            if (reg) rt_opt_publish(reg, 1, img.step);
            return 1;
        }
        double v = 0.0;
        if (ntoks != 6 || !rt_optim_parse_f64(toks[5], &v) || !isfinite(v))
            return OPT_PARSE("OPTIM_STATE_SET expects <state> <lr|scale> <value> or step <N> <b1> <b2>");
        RtSlot *s = rt_optim_state_slot_any(st, toks[3], true, NULL, OPT_ERR);
        if (!s) return -1;
        RtOptimStateImg img;
        if (!rt_optim_state_io(st, s, &img, false, OPT_ERR)) return -1;
        if (strcmp(toks[4], "lr") == 0 && v >= 0.0) img.lr = v;
        else if (strcmp(toks[4], "scale") == 0 && w7_opt_scale_ok(rt_opt_f64b(v)) == 1) img.scale = (float)v;
        else return OPT_BAD("OPTIM_STATE_SET field must be lr (>= 0), scale (> 0), or step");
        return rt_optim_state_io(st, s, &img, true, OPT_ERR) ? 1 : -1;
    }
    if (vid >= 20 && vid <= 22) return rt_optim_step_verb(st, cx, vid, fused_adamw, toks, ntoks, OPT_ERR);
    if (vid == 23) { /* OPTIM_MULTI_ZERO */
        if (ntoks != 4) return OPT_PARSE("OPTIM_MULTI_ZERO expects <lid>");
        RtOptimList *l = rt_optim_get_list(st, toks[3], OPT_ERR);
        if (!l || !rt_optim_check_live(st, l, OPT_ERR)) return -1;
        CUdeviceptr pblk = l->desc_dev + (CUdeviceptr)l->blk_off, ptens = l->desc_dev + 64;
        uint64_t chunk = l->chunk;
        uint32_t word = (uint32_t)(w7_opt_kind_info(l->kind) >> 8), esize = (l->grad_dt == DT_BF16) ? 2u : 4u;
        void *params[5] = { &pblk, &ptens, &chunk, &word, &esize };
        return rt_opt_launch(st, cx->fn_zero, l, 0, params, "OPTIM_MULTI_ZERO", OPT_ERR) ? 1 : -1;
    }
    return OPT_PARSE("unknown OPTIM_* verb");
}

#undef O_ERR
#undef OPT_FAIL
#undef OPT_PARSE
#undef OPT_BAD
#undef OPT_OOM
#undef OPT_RO
#undef OPT_RW
#undef OPT_ERROR
#undef OPT_ERR
#endif /* ALIEN_ML_RT_CUDA_OPTIM_H */
