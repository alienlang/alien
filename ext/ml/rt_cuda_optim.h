#ifndef ALIEN_ML_RT_CUDA_OPTIM_H
#define ALIEN_ML_RT_CUDA_OPTIM_H

#include <float.h>
#include <stddef.h>

#include "rt_common.h"
#include "rt_cuda_train_fused.h"

#ifndef ALIEN_ML_HAVE_W7_CUDA_OPS_LEAVES
#error "ext/ml/rt_cuda_optim.h requires -DALIEN_ML_HAVE_W7_CUDA_OPS_LEAVES + rt_w7_optim_leaves.o"
#endif

/* -------------------------------------------------------------------------
 * Built-in PTX 7.0 Multi-Tensor Optimizer, Global L2 Grad-Clip & GradScaler
 * Engine + Training-Step Span Kernels (OPTIM_TRAIN_*)
 *
 * Thin C11 CUDA driver & registry shell:
 *   - Pure-Alien PTX emitted into build-time overlay rt_cuda_optim_ptx.h from
 *     ext/ml/kernels/emit_cuda_optim.aln (RT_TRAIN_OPT_MODULE [6] +
 *     RT_CUDA_OPTIM_PTX [6], sm_80/sm_90, 0 .local, 0 spills, 0 B stack).
 *   - All host-side verb/kind classification, hex & IEEE-754 f32/f64 checks,
 *     step decoding, state init/restore validation, O(P) LSB radix duplicate-buffer
 *     checking & descriptor packing, CUDA Graph + step-order state machine,
 *     and OPTIM_TRAIN_* span validation, O(M log M) sweep-line disjointness,
 *     table packing, SplitK, and Embed planning live in freestanding Typed
 *     Alien-S (ext/ml/kernels/rt_w7_optim_leaves.aln).
 * ------------------------------------------------------------------------- */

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
    bool in_use;
    bool packed;
    int kind;
    int arity;
    int n_tensors;       /* declared tensor count */
    int n_added;         /* complete tuples appended so far */
    uint64_t *handles;   /* n_tensors * arity tensor handles */
    double *wd;          /* per-tensor weight-decay override (< 0 = launch default) */
    /* Private device descriptor (never exposed as a slot handle, so no user
     * RPC can free, overwrite or epoch-drop it): header + tensor table + block
     * table + f64 per-CTA norm partials. */
    CUdeviceptr desc_dev;
    size_t desc_alloc;
    uint64_t desc_bytes;
    uint64_t blk_off;    /* byte offset of the block table inside the descriptor */
    uint64_t part_off;   /* byte offset of the per-CTA f64 norm partials */
    uint64_t graph_mask; /* CUDA Graph ids (bits 1..63) captured with this descriptor */
    uint64_t chunk;
    uint64_t total_numel;
    uint32_t n_blocks;
    RtDtype grad_dt;
} RtOptimList;

/* Step-order contract: a GPU-resident state minted by OPTIM_STATE_NEW plus
 * host-side step-order bookkeeping. Each finalizing GRAD_NORM opens a new norm
 * round; a USE_NORM optimizer launch must consume a fresh, fully finalized
 * round, and the advancing (non-NO_ADVANCE) launch closes it. This rejects
 * mis-ordered multi-list sequences that would read already-advanced step/scale
 * values, stale found_inf/clip_coef, or leak un-finalized norm partials. */
typedef struct {
    uint64_t h;
    uint64_t norm_round;
    uint64_t adv_round;
    uint64_t step_ub;    /* upper bound on device img.step; exact while step_exact is true */
    bool norm_pending;   /* NO_FINALIZE partials accumulated but not yet published */
    bool step_exact;     /* true iff no skippable USE_NORM advance since last exact sync */
} RtOptimStateReg;

/* Descriptor released while a live CUDA Graph may still replay kernels reading it. */
typedef struct {
    CUdeviceptr dev;
    size_t alloc;
    uint64_t graph_mask;
} RtOptimZombie;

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
typedef struct {
    uint64_t flags, dtype;
    int64_t numel;
    uint64_t dev_ptr;
} RtOptSlotMeta;

typedef struct {
    uint64_t chunk, nblk, words, blk_off, part_off, desc_bytes, dummy;
} RtOptDescPlan;

typedef struct {
    uint64_t present, dt;
    int64_t avail;
    uint64_t ptr, handle, slot_base;
    int64_t slot_numel;
} RtOptXfArg;

_Static_assert(sizeof(bool) == 1 && sizeof(CUdeviceptr) == 8, "ABI bool/CUdeviceptr pin");
_Static_assert(RT_OPTIM_MAGIC == 0x4F50544DULL &&
               RT_OPTIM_F_USE_NORM == 1u && RT_OPTIM_F_USE_SCALER == 2u &&
               RT_OPTIM_F_DECOUPLED == 4u && RT_OPTIM_F_ZERO_GRAD == 8u &&
               RT_OPTIM_F_SCALER_UPDATE == 16u && RT_OPTIM_F_LR_FROM_STATE == 32u &&
               RT_OPTIM_F_NO_ADVANCE == 64u && RT_OPTIM_F_ALL == 127u &&
               RT_OPTIM_N_USE_SCALER == 1u && RT_OPTIM_N_NO_FINALIZE == 2u && RT_OPTIM_N_ALL == 3u &&
               RT_OPTIM_KIND_G == 1 && RT_OPTIM_KIND_ADAM == 2 &&
               RT_OPTIM_KIND_AMP == 3 && RT_OPTIM_KIND_SGD == 4 &&
               RT_OPTIM_MAX_STATES == 64 && RT_OPTIM_MAX_TENSORS == 65536 &&
               RT_TRAIN_MAX_SPANS == 4096 && RT_MAX_SLOT_BYTES == 68719476736ULL,
               "RT_OPTIM constants/flags/kinds ABI pin");
_Static_assert(DT_F32 == 0 && DT_F64 == 1 && DT_I32 == 2 && DT_U32 == 3 && DT_I64 == 4 &&
               DT_U64 == 5 && DT_BOOL == 6 && DT_F16 == 7 && DT_BF16 == 8 && DT_U8 == 9,
               "RtDtype ABI pin");
_Static_assert(sizeof(RtOptimStateImg) == RT_OPTIM_STATE_LANES * 4 &&
               offsetof(RtOptimStateImg, acc_sq) == 0 && offsetof(RtOptimStateImg, acc_inf) == 8 &&
               offsetof(RtOptimStateImg, norm_ticket) == 12 && offsetof(RtOptimStateImg, total_norm) == 16 &&
               offsetof(RtOptimStateImg, found_inf) == 20 && offsetof(RtOptimStateImg, clip_coef) == 24 &&
               offsetof(RtOptimStateImg, opt_ticket) == 28 && offsetof(RtOptimStateImg, beta1_pow) == 32 &&
               offsetof(RtOptimStateImg, beta2_pow) == 40 && offsetof(RtOptimStateImg, step) == 48 &&
               offsetof(RtOptimStateImg, scale) == 52 && offsetof(RtOptimStateImg, growth_tracker) == 56 &&
               offsetof(RtOptimStateImg, growth_interval) == 60 && offsetof(RtOptimStateImg, growth_factor) == 64 &&
               offsetof(RtOptimStateImg, norm_sq) == 72 && offsetof(RtOptimStateImg, skipped) == 76 &&
               offsetof(RtOptimStateImg, backoff_factor) == 80 && offsetof(RtOptimStateImg, lr) == 88 &&
               offsetof(RtOptimStateImg, reserved) == 96,
               "RtOptimStateImg ABI pin");
_Static_assert(sizeof(RtOptimStateReg) == 40 && offsetof(RtOptimStateReg, h) == 0 &&
               offsetof(RtOptimStateReg, norm_round) == 8 && offsetof(RtOptimStateReg, adv_round) == 16 &&
               offsetof(RtOptimStateReg, step_ub) == 24 && offsetof(RtOptimStateReg, norm_pending) == 32 &&
               offsetof(RtOptimStateReg, step_exact) == 33,
               "RtOptimStateReg ABI pin");
_Static_assert(offsetof(RtCudaGraph, optim_adv) - offsetof(RtCudaGraph, optim_state_h) == 32 &&
               offsetof(RtCudaGraph, optim_req) - offsetof(RtCudaGraph, optim_state_h) == 48 &&
               offsetof(RtCudaGraph, optim_skip) - offsetof(RtCudaGraph, optim_state_h) == 64 &&
               offsetof(RtCudaGraph, optim_norm) - offsetof(RtCudaGraph, optim_state_h) == 68 &&
               offsetof(RtCudaGraph, n_optim_adv) - offsetof(RtCudaGraph, optim_state_h) == 72,
               "RtCudaGraph optim block ABI pin");
_Static_assert(sizeof(RtTrainSpanRec) == 224 && offsetof(RtTrainSpanRec, h) == 0 &&
               offsetof(RtTrainSpanRec, off) == 48 && offsetof(RtTrainSpanRec, base) == 96 &&
               offsetof(RtTrainSpanRec, numel) == 144 && offsetof(RtTrainSpanRec, count) == 192 &&
               offsetof(RtTrainSpanRec, gkind) == 200 && offsetof(RtTrainSpanRec, rowlen) == 208 &&
               offsetof(RtTrainSpanRec, set) == 216,
               "RtTrainSpanRec ABI pin");
_Static_assert(sizeof(RtOptSlotMeta) == 32 && offsetof(RtOptSlotMeta, flags) == 0 &&
               offsetof(RtOptSlotMeta, dtype) == 8 && offsetof(RtOptSlotMeta, numel) == 16 &&
               offsetof(RtOptSlotMeta, dev_ptr) == 24,
               "RtOptSlotMeta ABI pin");
_Static_assert(sizeof(RtOptDescPlan) == 56 && offsetof(RtOptDescPlan, chunk) == 0 &&
               offsetof(RtOptDescPlan, nblk) == 8 && offsetof(RtOptDescPlan, words) == 16 &&
               offsetof(RtOptDescPlan, blk_off) == 24 && offsetof(RtOptDescPlan, part_off) == 32 &&
               offsetof(RtOptDescPlan, desc_bytes) == 40 && offsetof(RtOptDescPlan, dummy) == 48,
               "RtOptDescPlan ABI pin");
_Static_assert(sizeof(RtOptXfArg) == 56 && offsetof(RtOptXfArg, present) == 0 &&
               offsetof(RtOptXfArg, dt) == 8 && offsetof(RtOptXfArg, avail) == 16 &&
               offsetof(RtOptXfArg, ptr) == 24 && offsetof(RtOptXfArg, handle) == 32 &&
               offsetof(RtOptXfArg, slot_base) == 40 && offsetof(RtOptXfArg, slot_numel) == 48,
               "RtOptXfArg ABI pin");

extern int64_t w7_opt_scale_ok(int64_t scale_bits);
extern int64_t w7_opt_decode_step(int64_t s_bits);
extern int64_t w7_opt_parse_kind(const uint8_t *s, int64_t slen);
extern int64_t w7_opt_kind_info(int64_t kind);
extern int64_t w7_opt_parse_hex(const uint8_t *s, int64_t slen, int64_t is32, uint8_t *out, int64_t olen);
extern int64_t w7_opt_classify_verb(const uint8_t *v, int64_t vlen);
extern int64_t w7_opt_validate_gnorm(int64_t max_norm_u32, int64_t flags);
extern int64_t w7_opt_validate_adamw(int64_t lr, int64_t b1, int64_t b2, int64_t eps, int64_t wd, int64_t fl);
extern int64_t w7_opt_validate_sgd(int64_t lr, int64_t mom, int64_t damp, int64_t wd, int64_t fl);
extern int64_t w7_opt_state_init(uint8_t *img, int64_t ilen, int64_t sc_b, int64_t sc_u32,
                                 int64_t gr_b, int64_t bk_b, int64_t interval);
extern int64_t w7_opt_state_restore_check(uint8_t *img, int64_t ilen, int64_t sc_f64_b, int64_t ai,
                                          int64_t fi, int64_t nf_in, int64_t has_nf);
extern int64_t w7_opt_state_dump_fmt(const uint8_t *img, int64_t ilen, int64_t nf, uint8_t *out, int64_t olen);
extern int64_t w7_opt_find_state(const uint8_t *states, int64_t slen, int64_t h);
extern int64_t w7_opt_note_opt(uint8_t *reg, int64_t rlen, int64_t flags);
extern int64_t w7_opt_validate_list(int64_t kind, int64_t arity, int64_t nt, const uint8_t *metas, int64_t mlen,
                                    uint8_t *pbuf, int64_t plen, uint8_t *out_info, int64_t olen);
extern int64_t w7_opt_plan_desc(int64_t nt, int64_t arity, int64_t chunk_req, const uint8_t *metas, int64_t mlen,
                                uint8_t *out, int64_t olen);
extern int64_t w7_opt_fill_desc(int64_t kind, int64_t arity, int64_t nt, const uint8_t *metas, int64_t mlen,
                                const uint8_t *wd, int64_t wlen, const uint8_t *plan, int64_t plen,
                                uint8_t *host, int64_t hlen);
extern int64_t w7_opt_check_round(const uint8_t *reg, int64_t rlen, int64_t flags);
extern int64_t w7_opt_cgraph_slot(uint8_t *cg, int64_t clen, int64_t sh, int64_t create);
extern int64_t w7_opt_cgraph_opt_step(const uint8_t *reg, int64_t rlen, uint8_t *cg, int64_t clen,
                                      int64_t cap_mode, int64_t flags, int64_t commit);
extern int64_t w7_opt_cgraph_norm_pending(uint8_t *reg, int64_t rlen, uint8_t *cg, int64_t clen,
                                          int64_t cap_mode, int64_t commit);
extern int64_t w7_opt_note_gnorm(uint8_t *reg, int64_t rlen, uint8_t *cg, int64_t clen,
                                 int64_t cap_mode, int64_t flags);
extern int64_t w7_opt_cgraph_replay_entry(uint8_t *reg, int64_t rlen, const uint8_t *cg, int64_t clen,
                                          int64_t idx, int64_t repeat, int64_t commit);
extern int64_t w7_opt_train_validate_span(const uint8_t *args, int64_t alen, int64_t count, int64_t gkind,
                                          int64_t rowlen, uint8_t *rec, int64_t rlen);
extern int64_t w7_opt_train_state_disjoint(const uint8_t *recs, int64_t rlen, int64_t n, int64_t s_lo, int64_t s_hi);
extern int64_t w7_opt_train_pack_table(const uint8_t *recs, int64_t rlen, int64_t n, uint8_t *tab, int64_t tlen);
extern int64_t w7_opt_train_disjoint(const uint8_t *recs, int64_t rlen, int64_t n, int64_t s_lo, int64_t s_hi,
                                     uint8_t *ivs, int64_t ilen);
extern int64_t w7_opt_train_validate_adamw(int64_t lr, int64_t b1, int64_t b2, int64_t eps, int64_t wd,
                                           int64_t mn, int64_t dec_u, int64_t eps_u, int64_t mn_u);
extern int64_t w7_opt_train_plan_splitk(int64_t ns, int64_t n, int64_t p_pr, int64_t p_dt, int64_t p_av,
                                        int64_t p_ptr, int64_t o_pr, int64_t o_dt, int64_t o_av,
                                        int64_t o_ptr, int64_t sms);
extern int64_t w7_opt_train_plan_embed(int64_t bwd, int64_t m, int64_t d, int64_t v,
                                       const uint8_t *args, int64_t alen);

static inline int64_t rt_opt_f64b(double v) {
    int64_t b = 0;
    memcpy(&b, &v, 8);
    return b;
}

static inline int64_t rt_opt_f32b(float v) {
    uint32_t u = 0;
    memcpy(&u, &v, 4);
    return (int64_t)u;
}

static void rt_optim_err(char *errcode, const char *code, char *errbuf, size_t errsz, const char *msg) {
    if (errcode) strcpy(errcode, code);
    if (errbuf && errsz > 0) snprintf(errbuf, errsz, "%s", msg);
}
#define O_ERR(c, m) rt_optim_err(errcode, (c), errbuf, errsz, (m))

static void rt_optim_list_reset(RtOptimList *l) {
    free(l->handles);
    free(l->wd);
    memset(l, 0, sizeof(*l));
}

static bool rt_optim_graphs_live(RtState *st, uint64_t mask) {
    for (int g = 1; g < RT_MAX_CGRAPHS && g < 64; ++g) {
        if ((mask & (1ULL << g)) && st->cgraphs[g].in_use) return true;
    }
    return false;
}

static void rt_optim_reap_zombies(RtState *st, RtOptimCtx *cx) {
    for (int i = 0; i < cx->n_zombies;) {
        if (!rt_optim_graphs_live(st, cx->zombies[i].graph_mask)) {
            rt_cuda_free_dev(st, cx->zombies[i].dev, cx->zombies[i].alloc);
            cx->zombies[i] = cx->zombies[--cx->n_zombies];
        } else {
            ++i;
        }
    }
}

/* Releases a list's private descriptor: back to the pool (after a stream sync) unless a live CUDA Graph
 * captured it, in which case it is parked as a zombie until all capturing graphs are freed. */
static void rt_optim_release_desc(RtState *st, RtOptimCtx *cx, RtOptimList *l) {
    if (!l->desc_dev) return;
    if (st->active_bytes >= l->desc_bytes) st->active_bytes -= l->desc_bytes;
    else st->active_bytes = 0;
    if (rt_optim_graphs_live(st, l->graph_mask)) {
        if (cx->n_zombies == cx->cap_zombies && cx->cap_zombies >= 0 && cx->cap_zombies <= INT_MAX / 2) {
            int nc = cx->cap_zombies ? cx->cap_zombies * 2 : 16;
            size_t zb = 0;
            if (!__builtin_mul_overflow((size_t)nc, sizeof(RtOptimZombie), &zb)) {
                RtOptimZombie *nz = (RtOptimZombie *)realloc(cx->zombies, zb);
                if (nz) {
                    cx->zombies = nz;
                    cx->cap_zombies = nc;
                }
            }
        }
        if (cx->n_zombies < cx->cap_zombies) {
            cx->zombies[cx->n_zombies++] = (RtOptimZombie){ l->desc_dev, l->desc_alloc, l->graph_mask };
        }
        /* If zombie table cannot grow, keep descriptor out of allocator pool rather than alias live graph VRAM. */
    } else {
        if (!st->poisoned && st->cu.stream) (void)rt_cuda_sync(st);
        rt_cuda_free_dev(st, l->desc_dev, l->desc_alloc);
    }
    l->desc_dev = 0;
    l->desc_alloc = 0;
    l->desc_bytes = 0;
    l->graph_mask = 0;
    l->packed = false;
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
    for (int i = 0; i < cx->n_zombies; ++i) {
        if (cu_ok && cx->zombies[i].dev && st->cu.cuMemFree_v2) st->cu.cuMemFree_v2(cx->zombies[i].dev);
    }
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

static RtOptimCtx *rt_optim_ctx(RtState *st, char *errcode, char *errbuf, size_t errsz) {
    if (!st->is_cuda || !st->cu.loaded) {
        O_ERR("ERR_NO_CUDA", "training and optimizer verbs require the CUDA backend");
        return NULL;
    }
    if (!st->cu.optim_ctx) {
        RtOptimCtx *cx = (RtOptimCtx *)calloc(1, sizeof(RtOptimCtx));
        if (!cx) {
            O_ERR("ERR_OOM", "optim context allocation failed");
            return NULL;
        }
        cx->st = st;
        st->cu.optim_ctx = cx;
        st->cu.optim_ctx_free = rt_cuda_optim_ctx_free;
    }
    return (RtOptimCtx *)st->cu.optim_ctx;
}

/* Shared symbol binder for optim and OPTIM_TRAIN PTX modules (caller invokes cuModuleLoadDataEx directly for PTX packing). */
__attribute__((unused))
static bool rt_opt_bind_mod(RtState *st, CUmodule mod, CUresult load_r, CUmodule *dst_mod,
                            CUfunction **dsts, const char *const *names, int n,
                            const char *tag, char *errcode, char *errbuf, size_t errsz) {
    if (load_r != CUDA_SUCCESS || !mod) {
        if (errcode) strcpy(errcode, "ERR_CUDA");
        if (errbuf && errsz > 0) snprintf(errbuf, errsz, "cuModuleLoadDataEx(%s) failed: %d", tag, load_r);
        return false;
    }
    for (int i = 0; i < n; ++i) {
        if (st->cu.cuModuleGetFunction(dsts[i], mod, names[i]) != CUDA_SUCCESS) {
            st->cu.cuModuleUnload(mod);
            if (errcode) strcpy(errcode, "ERR_CUDA");
            if (errbuf && errsz > 0) snprintf(errbuf, errsz, "cuModuleGetFunction(%s) failed", tag);
            return false;
        }
    }
    *dst_mod = mod;
    return true;
}

static bool rt_cuda_ensure_optim_mod(RtState *st, char *errcode, char *errbuf, size_t errsz) {
    RtOptimCtx *cx = rt_optim_ctx(st, errcode, errbuf, errsz);
    if (!cx) return false;
    if (st->cu.optim_mod) return true;
    if (st->cu.is_capturing) {
        O_ERR("ERR_INVALID_ARG", "optim PTX module not loaded yet: issue an OPTIM_* setup call before CGRAPH_BEGIN");
        return false;
    }
#ifndef ALIEN_ML_HAVE_GENERATED_PTX
    O_ERR("ERR_NO_CUDA", "optim: built without generated PTX overlay");
    return false;
#else
    static const char *const k_names[6] = {
        "alien_optim_gnorm_f32", "alien_optim_gnorm_bf16", "alien_optim_adamw_f32",
        "alien_optim_adamw_amp_bf16", "alien_optim_sgd_f32", "alien_optim_zero"
    };
    CUfunction *dsts[6] = {
        &cx->fn_gnorm_f32, &cx->fn_gnorm_bf16, &cx->fn_adamw_f32,
        &cx->fn_adamw_amp, &cx->fn_sgd_f32, &cx->fn_zero
    };
    CUmodule mod = NULL;
    CUresult r = st->cu.cuModuleLoadDataEx(&mod, RT_CUDA_OPTIM_PTX, 0, NULL, NULL);
    return rt_opt_bind_mod(st, mod, r, &st->cu.optim_mod, dsts, k_names, 6, "optim", errcode, errbuf, errsz);
#endif
}

static RtOptimList *rt_optim_get_list(RtState *st, const char *tok, char *errcode, char *errbuf, size_t errsz) {
    RtOptimCtx *cx = rt_optim_ctx(st, errcode, errbuf, errsz);
    if (!cx) return NULL;
    int lid = 0;
    if (!rt_parse_int(tok, &lid) || lid <= 0 || lid >= RT_OPTIM_MAX_LISTS || !cx->lists[lid].in_use) {
        O_ERR("ERR_INVALID_ARG", "invalid optimizer list id");
        return NULL;
    }
    return &cx->lists[lid];
}

/* Re-checks at launch time that every tensor slot baked into the private descriptor is still live. */
static bool rt_optim_check_live(RtState *st, RtOptimList *l, char *errcode, char *errbuf, size_t errsz) {
    if (!l->packed || !l->desc_dev) {
        O_ERR("ERR_INVALID_ARG", "optim list is not packed (OPTIM_PACK_LIST)");
        return false;
    }
    size_t n = (size_t)l->n_tensors * (size_t)l->arity;
    for (size_t i = 0; i < n; ++i) {
        RtSlot *s = rt_lookup_handle(st, l->handles[i]);
        if (!s || !s->is_cuda) {
            if (errcode) strcpy(errcode, "ERR_INVALID_ARG");
            snprintf(errbuf, errsz, "optim list tensor %zu member %zu was freed; repack the list",
                     i / (size_t)l->arity, i % (size_t)l->arity);
            return false;
        }
    }
    return true;
}

/* Returns the live CUDA state slot for handle h iff it was minted by OPTIM_STATE_NEW. */
static RtSlot *rt_optim_state_by_handle(RtState *st, uint64_t h, RtOptimStateReg **out_reg,
                                        char *errcode, char *errbuf, size_t errsz) {
    RtOptimCtx *cx = (RtOptimCtx *)st->cu.optim_ctx;
    int64_t idx = cx ? w7_opt_find_state((const uint8_t *)cx->states, (int64_t)sizeof(cx->states), (int64_t)h) : -1;
    RtOptimStateReg *reg = idx >= 0 ? &cx->states[idx] : NULL;
    RtSlot *s = reg ? rt_lookup_any(st, h) : NULL;
    if (!s || !s->is_cuda || s->dtype != DT_F32 || s->numel < RT_OPTIM_STATE_LANES) {
        O_ERR("ERR_INVALID_ARG", "optim state must be a CUDA f32 slot from OPTIM_STATE_NEW");
        return NULL;
    }
    if (out_reg) *out_reg = reg;
    return s;
}

static RtSlot *rt_optim_state_slot(RtState *st, const char *tok, RtOptimStateReg **out_reg,
                                   char *errcode, char *errbuf, size_t errsz) {
    uint64_t h = 0;
    if (!rt_parse_u64(tok, &h)) {
        O_ERR("ERR_INVALID_ARG", "optim state must be a CUDA f32 slot from OPTIM_STATE_NEW");
        return NULL;
    }
    return rt_optim_state_by_handle(st, h, out_reg, errcode, errbuf, errsz);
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
    for (int i = 0; i < n; ++i) {
        if (!rt_optim_parse_f64(toks[off + i], &out[i])) return false;
    }
    return true;
}

static bool rt_optim_pack(RtState *st, RtOptimList *l, uint64_t chunk_req,
                          char *payload, size_t payload_sz, char *errcode, char *errbuf, size_t errsz) {
    if (st->cu.is_capturing) {
        O_ERR("ERR_INVALID_ARG", "OPTIM_PACK_LIST is not allowed during CUDA Graph capture");
        return false;
    }
    if (l->n_added != l->n_tensors) {
        if (errcode) strcpy(errcode, "ERR_INVALID_ARG");
        snprintf(errbuf, errsz, "optim list has %d of %d tensors", l->n_added, l->n_tensors);
        return false;
    }
    size_t nptr = (size_t)l->n_tensors * (size_t)l->arity;
    size_t pbuf_bytes = nptr * 2u * sizeof(uint64_t) + 1024u;
    RtOptSlotMeta *metas = (RtOptSlotMeta *)calloc(nptr > 0 ? nptr : 1, sizeof(RtOptSlotMeta));
    uint64_t *pbuf = (uint64_t *)malloc(pbuf_bytes);
    if (!metas || !pbuf) {
        free(metas);
        free(pbuf);
        O_ERR("ERR_OOM", "optim validate alloc failed");
        return false;
    }
    RtOptimCtx *cx = (RtOptimCtx *)st->cu.optim_ctx;
    for (size_t i = 0; i < nptr; ++i) {
        uint64_t hh = l->handles[i];
        RtSlot *s = rt_lookup_handle(st, hh);
        uint64_t fl = s ? (1u | (s->is_cuda ? 2u : 0u)) : 0u;
        for (int k = 0; cx && k < RT_OPTIM_MAX_STATES; ++k) {
            if (cx->states[k].h == hh) {
                fl |= 4u;
                break;
            }
        }
        metas[i] = (RtOptSlotMeta){ fl, s ? (uint64_t)s->dtype : 0u, s ? s->numel : 0, s ? (uint64_t)s->dev_ptr : 0u };
    }
    uint64_t vinfo[4] = { 0 };
    int64_t vrc = w7_opt_validate_list(l->kind, l->arity, l->n_tensors, (const uint8_t *)metas,
                                       (int64_t)(nptr * sizeof(RtOptSlotMeta)), (uint8_t *)pbuf,
                                       (int64_t)pbuf_bytes, (uint8_t *)vinfo, (int64_t)sizeof(vinfo));
    free(pbuf);
    if (vrc < 0) {
        free(metas);
        int ft = (int)vinfo[2], fj = (int)vinfo[3];
        if (errcode) strcpy(errcode, "ERR_INVALID_ARG");
        if (errbuf && errsz > 0) {
            if (vrc == -1) snprintf(errbuf, errsz, "optim list tensor %d member %d is not a live CUDA slot", ft, fj);
            else if (vrc == -2) snprintf(errbuf, errsz, "optim list tensor %d member %d is an optimizer state handle", ft, fj);
            else if (vrc == -3) snprintf(errbuf, errsz, "optim G list tensor %d must be f32 or bf16", ft);
            else if (vrc == -4) snprintf(errbuf, errsz, "optim G list mixes f32 and bf16 grads (tensor %d)", ft);
            else if (vrc == -5) snprintf(errbuf, errsz, "optim list tensor %d member %d has the wrong dtype", ft, fj);
            else if (vrc == -6) snprintf(errbuf, errsz, "optim list tensor %d members disagree on numel", ft);
            else if (vrc == -7) snprintf(errbuf, errsz, "optim list repeats a buffer (all tuple members must be distinct)");
            else snprintf(errbuf, errsz, "optim list total numel overflow");
        }
        return false;
    }
    RtOptDescPlan dp;
    int64_t prc = w7_opt_plan_desc(l->n_tensors, l->arity, (int64_t)chunk_req, (const uint8_t *)metas,
                                   (int64_t)(nptr * sizeof(RtOptSlotMeta)), (uint8_t *)&dp, (int64_t)sizeof(dp));
    if (prc < 0) {
        free(metas);
        static const char *const k_pmsg[4] = {
            "optim chunk must be a multiple of 1024 in [1024, 2^24]",
            "optim tensor has too many chunks",
            "optim list needs more than 2^31-1 CTAs; raise the chunk",
            "optim descriptor too large"
        };
        O_ERR("ERR_INVALID_ARG", k_pmsg[(-prc >= 1 && -prc <= 4) ? (-prc - 1) : 0]);
        return false;
    }
    uint64_t *host = (uint64_t *)calloc((size_t)dp.words, sizeof(uint64_t));
    if (!host) {
        free(metas);
        O_ERR("ERR_OOM", "optim descriptor host alloc failed");
        return false;
    }
    int64_t frc = w7_opt_fill_desc(l->kind, l->arity, l->n_tensors, (const uint8_t *)metas,
                                   (int64_t)(nptr * sizeof(RtOptSlotMeta)), (const uint8_t *)l->wd,
                                   l->wd ? (int64_t)((size_t)l->n_tensors * sizeof(double)) : 0,
                                   (const uint8_t *)&dp, (int64_t)sizeof(dp),
                                   (uint8_t *)host, (int64_t)(dp.words * sizeof(uint64_t)));
    free(metas);
    if (frc != 0) {
        free(host);
        O_ERR("ERR_INVALID_ARG", "optim descriptor build failed");
        return false;
    }
    /* Release a previous descriptor of this list (parked if a live graph uses it). */
    rt_optim_release_desc(st, cx, l);
    CUdeviceptr dev = 0;
    size_t alloc = 0;
    if (!rt_cuda_alloc_dev(st, (size_t)dp.desc_bytes, &dev, &alloc)) {
        free(host);
        O_ERR("ERR_OOM", "optim descriptor device allocation failed");
        return false;
    }
    CUresult r = rt_cuda_sync(st);
    if (r == CUDA_SUCCESS) r = st->cu.cuMemcpyHtoD_v2(dev, host, (size_t)dp.words * sizeof(uint64_t));
    free(host);
    if (r != CUDA_SUCCESS) {
        rt_cuda_free_dev(st, dev, alloc);
        if (errcode) strcpy(errcode, "ERR_CUDA");
        snprintf(errbuf, errsz, "optim descriptor upload failed: %d", r);
        return false;
    }
    st->active_bytes += (size_t)dp.desc_bytes;
    if (st->active_bytes > st->peak_bytes) st->peak_bytes = st->active_bytes;
    l->packed = true;
    l->desc_dev = dev;
    l->desc_alloc = alloc;
    l->desc_bytes = dp.desc_bytes;
    l->blk_off = dp.blk_off;
    l->part_off = dp.part_off;
    l->graph_mask = 0;
    l->chunk = dp.chunk;
    l->total_numel = vinfo[1];
    l->n_blocks = (uint32_t)dp.nblk;
    l->grad_dt = (RtDtype)vinfo[0];
    snprintf(payload, payload_sz, "%u %" PRIu64 " %" PRIu64 " %" PRIu64, l->n_blocks, vinfo[1], dp.chunk, dp.desc_bytes);
    return true;
}

static bool rt_optim_launch(RtState *st, CUfunction fn, RtOptimList *l, void **params, const char *what,
                            char *errcode, char *errbuf, size_t errsz) {
    CUresult r = st->cu.cuLaunchKernel(fn, l->n_blocks, 1u, 1u, RT_OPTIM_THREADS, 1u, 1u, 0,
                                       st->cu.stream, params, NULL);
    if (r != CUDA_SUCCESS) {
        if (errcode) strcpy(errcode, "ERR_CUDA");
        snprintf(errbuf, errsz, "%s launch failed: %d", what, r);
        return false;
    }
    /* Remember graphs that baked this descriptor in (see rt_optim_release_desc). */
    if (st->cu.is_capturing && st->cu.capturing_gid > 0 && st->cu.capturing_gid < 64) {
        l->graph_mask |= 1ULL << st->cu.capturing_gid;
    }
    st->cuda_launches++;
    return true;
}

/* Classifies capture mode for optimizer bookkeeping: 0 = eager, 1 = tracked CGRAPH capture, 2 = untracked capture. */
static uint8_t *rt_opt_cg_buf(RtState *st, int64_t *out_cap_mode) {
    if (!st->cu.is_capturing) {
        *out_cap_mode = 0;
        return NULL;
    }
    if (st->cu.capturing_gid > 0 && st->cu.capturing_gid < RT_MAX_CGRAPHS) {
        *out_cap_mode = 1;
        return (uint8_t *)&st->cgraphs[st->cu.capturing_gid].optim_state_h[0];
    }
    *out_cap_mode = 2;
    return NULL;
}

static bool rt_optim_round_err(int64_t rc, char *ec, char *eb, size_t esz) {
    if (rc == 0) return true;
    static const char *const k_msg[4] = {
        "USE_SCALER / SCALER_UPDATE require USE_NORM (GRAD_NORM provides found_inf)",
        "GRAD_NORM partials (NO_FINALIZE) are not finalized",
        "no fresh GRAD_NORM since this state last advanced",
        "raw CGRAPH supports at most 4 optimizer states"
    };
    const char *code = (rc == -4) ? "ERR_CAPTURE" : "ERR_INVALID_ARG";
    rt_optim_err(ec, code, eb, esz, k_msg[(-rc >= 1 && -rc <= 4) ? (-rc - 1) : 0]);
    return false;
}

static bool rt_optim_check_round(const RtOptimStateReg *reg, uint32_t flags,
                                 char *errcode, char *errbuf, size_t errsz) {
    int64_t rc = w7_opt_check_round((const uint8_t *)reg, (int64_t)sizeof(*reg), (int64_t)flags);
    return rt_optim_round_err(rc, errcode, errbuf, errsz);
}

static bool rt_optim_cgraph_norm_pending(RtState *st, RtOptimStateReg *reg, bool commit,
                                         char *ec, char *eb, size_t esz) {
    if (!reg) {
        rt_optim_err(ec, "ERR_INVALID_ARG", eb, esz, "PT_NORM_EXPORT: state has no pending NO_FINALIZE grad-norm partials");
        return false;
    }
    int64_t cap_mode = 0;
    uint8_t *cg = rt_opt_cg_buf(st, &cap_mode);
    int64_t rc = w7_opt_cgraph_norm_pending((uint8_t *)reg, (int64_t)sizeof(*reg), cg, cg ? 73 : 0, cap_mode, commit ? 1 : 0);
    if (rc == 0) return true;
    rt_optim_err(ec, rc == -4 ? "ERR_CAPTURE" : "ERR_INVALID_ARG", eb, esz,
                 rc == -4 ? "raw CGRAPH supports at most 4 optimizer states"
                          : "PT_NORM_EXPORT: state has no pending NO_FINALIZE grad-norm partials");
    return false;
}

static void rt_optim_note_opt(RtOptimStateReg *reg, uint32_t flags) {
    (void)w7_opt_note_opt((uint8_t *)reg, (int64_t)sizeof(*reg), (int64_t)flags);
}

static bool rt_optim_state_io(RtState *st, RtSlot *s, RtOptimStateImg *img, bool upload,
                              char *errcode, char *errbuf, size_t errsz) {
    if (!st->is_cuda) {
        if (!s || s->is_cuda || s->dtype != DT_F32 || s->numel < RT_OPTIM_STATE_LANES || !s->host_ptr) {
            O_ERR("ERR_INVALID_ARG", "CPU optim state must be an f32[64] slot");
            return false;
        }
        if (upload) memcpy(s->host_ptr, img, sizeof(*img));
        else memcpy(img, s->host_ptr, sizeof(*img));
        return true;
    }
    if (st->poisoned) {
        O_ERR("ERR_SESSION_POISONED", "session is poisoned");
        return false;
    }
    if (st->cu.is_capturing) {
        O_ERR("ERR_INVALID_ARG", "optim state host I/O is not allowed during CUDA Graph capture");
        return false;
    }
    if (rt_cuda_sync(st) != CUDA_SUCCESS) {
        O_ERR("ERR_SESSION_POISONED", "CUDA sync before optim state I/O failed");
        return false;
    }
    CUresult r = upload ? st->cu.cuMemcpyHtoD_v2(s->dev_ptr, img, sizeof(*img))
                        : st->cu.cuMemcpyDtoH_v2(img, s->dev_ptr, sizeof(*img));
    if (r != CUDA_SUCCESS) {
        if (errcode) strcpy(errcode, "ERR_CUDA");
        if (errbuf && errsz > 0) snprintf(errbuf, errsz, "optim state %s failed: %d", upload ? "upload" : "download", r);
        return false;
    }
    return true;
}

static inline uint64_t rt_optim_decode_step(float s) {
    return (uint64_t)w7_opt_decode_step(rt_opt_f32b(s));
}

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
    if (st->poisoned) {
        rt_optim_err(ec, "ERR_SESSION_POISONED", eb, esz, "session is poisoned");
        return false;
    }
    RtOptimCtx *cx = (RtOptimCtx *)st->cu.optim_ctx;
    for (int i = 0; i < RT_OPTIM_MAX_STATES; ++i) {
        if (cx->states[i].h && !cx->states[i].step_exact && cx->states[i].step_ub >= 16777216ULL) {
            RtSlot *sl = rt_lookup_any(st, cx->states[i].h);
            if (!sl) {
                cx->states[i].h = 0;
                continue;
            }
            if (!rt_optim_refresh_step(st, sl, &cx->states[i], NULL, ec, eb, esz)) return false;
        }
    }
    return true;
}

static bool rt_optim_check_step_ceiling(RtState *st, RtSlot *state, RtOptimStateReg *reg, uint32_t flags,
                                        char *ec, char *eb, size_t esz) {
    if (!reg || reg->step_ub < 16777216ULL) return true;
    if (!st->cu.is_capturing && (!reg->step_exact || (flags & RT_OPTIM_F_USE_NORM))) {
        RtOptimStateImg img;
        if (!rt_optim_refresh_step(st, state, reg, &img, ec, eb, esz)) return false;
        if (reg->step_ub < 16777216ULL ||
            ((flags & RT_OPTIM_F_USE_NORM) && img.found_inf != 0.0f && img.step == 16777216.0f))
            return true;
    }
    rt_optim_err(ec, "ERR_INVALID_ARG", eb, esz, "optimizer step counter reached 2^24 float32 ceiling");
    return false;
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
        int64_t rc = w7_opt_cgraph_replay_entry((uint8_t *)reg, (int64_t)sizeof(*reg), cgb, 73, i, repeat, commit ? 1 : 0);
        if (rc == 1) {
            if (!rt_optim_refresh_step(st, sl, reg, NULL, ec, eb, esz)) return false;
            rc = w7_opt_cgraph_replay_entry((uint8_t *)reg, (int64_t)sizeof(*reg), cgb, 73, i, repeat, 0);
        }
        if (rc < 0) {
            rt_optim_err(ec, "ERR_INVALID_ARG", eb, esz, k_rmsg[(-rc >= 1 && -rc <= 5) ? (-rc - 1) : 4]);
            return false;
        }
    }
    return true;
}

/* Shared handler for OPTIM_MULTI_GRAD_NORM (20), OPTIM_MULTI_ADAMW (21), and OPTIM_MULTI_SGD (22). */
static int rt_optim_step_verb(RtState *st, RtOptimCtx *cx, int64_t vid, bool fused_adamw,
                              char **toks, int ntoks, char *errcode, char *errbuf, size_t errsz) {
    int nf = (vid == 20) ? 1 : (vid == 21 ? 5 : 4);
    double fv[5] = { 0 };
    uint64_t flags = 0;
    if (ntoks != 6 + nf || !rt_opt_parse_f64s(toks, 5, nf, fv) ||
        !rt_parse_u64(toks[5 + nf], &flags) || flags > 0xFFFFFFFFULL) {
        O_ERR("ERR_PARSE", vid == 20 ? "OPTIM_MULTI_GRAD_NORM expects <lid> <state> <max_norm> <flags>"
                                     : (vid == 21 ? "OPTIM_MULTI_ADAMW expects <lid> <state> <lr> <beta1> <beta2> <eps> <wd> <flags>"
                                                  : "OPTIM_MULTI_SGD expects <lid> <state> <lr> <momentum> <dampening> <wd> <flags>"));
        return -1;
    }
    RtOptimList *l = rt_optim_get_list(st, toks[3], errcode, errbuf, errsz);
    RtOptimStateReg *reg = NULL;
    RtSlot *s = l ? rt_optim_state_slot(st, toks[4], &reg, errcode, errbuf, errsz) : NULL;
    if (!l || !s || !rt_optim_check_live(st, l, errcode, errbuf, errsz)) return -1;
    if (fused_adamw) flags |= RT_OPTIM_F_DECOUPLED;
    uint32_t fl = (uint32_t)flags, nb = l->n_blocks;
    CUdeviceptr pblk = l->desc_dev + (CUdeviceptr)l->blk_off, ptens = l->desc_dev + 64, pst = s->dev_ptr;
    uint64_t chunk = l->chunk;
    int64_t cap_mode = 0;
    uint8_t *cg = rt_opt_cg_buf(st, &cap_mode);
    if (vid == 20) {
        float mn = (float)fv[0];
        int64_t vrc = w7_opt_validate_gnorm(rt_opt_f32b(mn), (int64_t)fl);
        if (vrc < 0) {
            O_ERR("ERR_INVALID_ARG", vrc == -1 ? "unknown OPTIM_MULTI_GRAD_NORM flags"
                                               : "max_norm must be finite and >= 0 (0 = no clipping)");
            return -1;
        }
        if (cap_mode == 1 && w7_opt_cgraph_slot(cg, 73, (int64_t)reg->h, 0) == -3 && cg[72] >= 4u) {
            O_ERR("ERR_CAPTURE", "raw CGRAPH supports at most 4 optimizer states");
            return -1;
        }
        CUdeviceptr ppart = l->desc_dev + (CUdeviceptr)l->part_off;
        uint32_t gword = (uint32_t)(w7_opt_kind_info(l->kind) >> 8);
        void *params[9] = { &pblk, &ptens, &chunk, &pst, &nb, &gword, &mn, &fl, &ppart };
        CUfunction fn = (l->grad_dt == DT_BF16) ? cx->fn_gnorm_bf16 : cx->fn_gnorm_f32;
        if (!rt_optim_launch(st, fn, l, params, "OPTIM_MULTI_GRAD_NORM", errcode, errbuf, errsz)) return -1;
        (void)w7_opt_note_gnorm((uint8_t *)reg, (int64_t)sizeof(*reg), cg, cg ? 73 : 0, cap_mode, (int64_t)fl);
        return 1;
    }
    if (vid == 21 && l->kind != RT_OPTIM_KIND_ADAM && l->kind != RT_OPTIM_KIND_AMP) {
        O_ERR("ERR_INVALID_ARG", "OPTIM_MULTI_ADAMW needs an ADAM or AMP list");
        return -1;
    }
    if (vid == 22 && l->kind != RT_OPTIM_KIND_SGD) {
        O_ERR("ERR_INVALID_ARG", "OPTIM_MULTI_SGD needs an SGD list");
        return -1;
    }
    int64_t vrc = (vid == 21)
        ? w7_opt_validate_adamw(rt_opt_f64b(fv[0]), rt_opt_f64b(fv[1]), rt_opt_f64b(fv[2]),
                                rt_opt_f64b(fv[3]), rt_opt_f64b(fv[4]), (int64_t)fl)
        : w7_opt_validate_sgd(rt_opt_f64b(fv[0]), rt_opt_f64b(fv[1]), rt_opt_f64b(fv[2]),
                              rt_opt_f64b(fv[3]), (int64_t)fl);
    if (vrc < 0) {
        O_ERR("ERR_INVALID_ARG", vrc == -1 ? (vid == 21 ? "unknown OPTIM_MULTI_ADAMW flags" : "unknown OPTIM_MULTI_SGD flags")
                                           : (vid == 21 ? "bad AdamW hyperparameters"
                                                        : "bad SGD hyperparameters (nesterov needs momentum > 0 and dampening = 0)"));
        return -1;
    }
    int64_t rc = w7_opt_cgraph_opt_step((const uint8_t *)reg, (int64_t)sizeof(*reg), cg, cg ? 73 : 0, cap_mode, (int64_t)fl, 0);
    if (!rt_optim_round_err(rc, errcode, errbuf, errsz) ||
        !rt_optim_check_step_ceiling(st, s, reg, fl, errcode, errbuf, errsz))
        return -1;
    void *pa[11] = { &pblk, &ptens, &chunk, &pst, &nb, &fl, &fv[0], &fv[1], &fv[2], &fv[3], &fv[4] };
    CUfunction fn = (vid == 22) ? cx->fn_sgd_f32 : (l->kind == RT_OPTIM_KIND_AMP ? cx->fn_adamw_amp : cx->fn_adamw_f32);
    if (!rt_optim_launch(st, fn, l, pa, vid == 21 ? "OPTIM_MULTI_ADAMW" : "OPTIM_MULTI_SGD", errcode, errbuf, errsz))
        return -1;
    if (cap_mode == 1) {
        (void)w7_opt_cgraph_opt_step((const uint8_t *)reg, (int64_t)sizeof(*reg), cg, 73, 1, (int64_t)fl, 1);
    } else if (cap_mode == 0) {
        rt_optim_note_opt(reg, fl);
    }
    return 1;
}

static bool rt_optim_parse_hex64(const char *s, uint64_t *out) {
    return s && w7_opt_parse_hex((const uint8_t *)s, (int64_t)strlen(s), 0, (uint8_t *)out, 8) == 1;
}

static bool rt_optim_parse_hex32(const char *s, uint32_t *out) {
    uint64_t v = 0;
    if (!s || w7_opt_parse_hex((const uint8_t *)s, (int64_t)strlen(s), 1, (uint8_t *)&v, 8) != 1) return false;
    *out = (uint32_t)v;
    return true;
}

static RtSlot *rt_optim_state_slot_any(RtState *st, const char *tok, bool writable, RtOptimStateReg **out_reg,
                                       char *errcode, char *errbuf, size_t errsz) {
    if (st->is_cuda) return rt_optim_state_slot(st, tok, out_reg, errcode, errbuf, errsz);
    uint64_t h = 0;
    if (out_reg) *out_reg = NULL;
    if (!rt_parse_u64(tok, &h)) {
        O_ERR("ERR_INVALID_ARG", "bad CPU optim state handle");
        return NULL;
    }
    RtSlot *s = rt_lookup_any(st, h);
    if (!s || s->is_cuda || s->dtype != DT_F32 || s->numel < RT_OPTIM_STATE_LANES || !s->host_ptr ||
        s->is_mmap || (writable && s->is_readonly)) {
        O_ERR("ERR_INVALID_ARG", "CPU optim state must be a writable f32[64] slot");
        return NULL;
    }
    return s;
}

/* ---- OPTIM_TRAIN_* (training-step span kernels; RT_TRAIN_OPT_MODULE in rt_cuda_optim_ptx.h) ---- */

static bool rt_train_opt_ensure(RtState *st, RtOptimCtx *cx, char *errcode, char *errbuf, size_t errsz) {
    if (cx->topt.mod) return true;
    if (st->cu.is_capturing) {
        O_ERR("ERR_INVALID_ARG", "OPTIM_TRAIN_* module not loaded yet: issue OPTIM_TRAIN_SPANS before CGRAPH_BEGIN");
        return false;
    }
#ifndef ALIEN_ML_HAVE_GENERATED_PTX
    O_ERR("ERR_NO_CUDA", "train_opt: built without generated PTX overlay");
    return false;
#else
    static const char *const k_names[6] = {
        "alien_train_span_adamw", "alien_train_span_sumsq", "alien_train_splitk_reduce",
        "alien_train_embed_clear", "alien_train_embed_scatter", "alien_train_embed_sumsq"
    };
    CUfunction *dsts[6] = {
        &cx->topt.adamw, &cx->topt.sumsq, &cx->topt.reduce,
        &cx->topt.eclear, &cx->topt.escatter, &cx->topt.esumsq
    };
    CUmodule mod = NULL;
    CUresult r = st->cu.cuModuleLoadDataEx(&mod, RT_TRAIN_OPT_MODULE, 0, NULL, NULL);
    return rt_opt_bind_mod(st, mod, r, &cx->topt.mod, dsts, k_names, 6, "OPTIM_TRAIN", errcode, errbuf, errsz);
#endif
}

static bool rt_train_opt_launch(RtState *st, CUfunction fn, unsigned gx, void **params, const char *what,
                                char *errcode, char *errbuf, size_t errsz) {
    CUresult r = st->cu.cuLaunchKernel(fn, gx, 1u, 1u, 256u, 1u, 1u, 0, st->cu.stream, params, NULL);
    if (r != CUDA_SUCCESS) {
        if (st->cu.is_capturing) rt_cgraph_mark_failed(st);
        if (errcode) strcpy(errcode, "ERR_CUDA");
        snprintf(errbuf, errsz, "%s launch failed: %d", what, r);
        return false;
    }
    st->cuda_launches++;
    return true;
}

static RtTrainSpanList *rt_train_list(RtOptimCtx *cx, const char *tok, char *errcode, char *errbuf, size_t errsz) {
    int64_t id = 0;
    if (!rt_parse_i64(tok, &id) || id < 1 || id >= RT_TRAIN_MAX_LISTS || !cx->tspans[id].in_use) {
        O_ERR("ERR_INVALID_ARG", "OPTIM_TRAIN: unknown span list id");
        return NULL;
    }
    return &cx->tspans[id];
}

static void rt_train_release_desc(RtState *st, RtOptimCtx *cx, RtTrainSpanList *l) {
    if (!l->dev) return;
    RtOptimList tmp;
    memset(&tmp, 0, sizeof(tmp));
    tmp.desc_dev = l->dev;
    tmp.desc_alloc = l->alloc;
    tmp.desc_bytes = l->bytes;
    tmp.graph_mask = l->graph_mask;
    rt_optim_release_desc(st, cx, &tmp);
    l->dev = 0;
    l->alloc = 0;
    l->bytes = 0;
    l->graph_mask = 0;
    l->packed = false;
}

static bool rt_train_parse_xf_arg(RtState *st, const char *tok, XfArg *xa, RtOptXfArg *oa,
                                  char *errcode, char *errbuf, size_t errsz) {
    if (!rt_xf_arg(st, tok, xa, errcode, errbuf, errsz)) return false;
    uint64_t h = 0;
    if (xa->present) {
        char hb[32];
        size_t hl = strcspn(tok, "+");
        if (hl >= sizeof(hb)) return false;
        memcpy(hb, tok, hl);
        hb[hl] = '\0';
        if (!rt_parse_u64(hb, &h)) return false;
    }
    *oa = (RtOptXfArg){
        xa->present ? 1u : 0u, (uint64_t)xa->dt, xa->avail, (uint64_t)xa->ptr,
        h, xa->present ? (uint64_t)xa->slot->dev_ptr : 0u, xa->present ? xa->slot->numel : 0
    };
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

static unsigned rt_train_grid(RtState *st) {
    int sms = st->cu.xform_sm_count > 0 ? st->cu.xform_sm_count : 108;
    return (unsigned)(16 * sms);
}

static int rt_train_spans_pack(RtState *st, RtOptimCtx *cx, char **toks, int ntoks,
                               char *errcode, char *errbuf, size_t errsz) {
    RtTrainSpanList *l = ntoks == 4 ? rt_train_list(cx, toks[3], errcode, errbuf, errsz) : NULL;
    if (!l || st->cu.is_capturing) {
        if (l || ntoks != 4) O_ERR("ERR_PARSE", "OPTIM_TRAIN_SPANS_PACK expects <id>, outside capture");
        return -1;
    }
    uint64_t bytes = (uint64_t)l->n * RT_TRAIN_SPAN_WORDS * sizeof(uint64_t);
    uint64_t *w = (uint64_t *)calloc((size_t)l->n * RT_TRAIN_SPAN_WORDS, sizeof(uint64_t));
    size_t iv_bytes = (size_t)l->n * 288u + 1024u;
    uint8_t *ivs = (uint8_t *)malloc(iv_bytes);
    if (!w || !ivs) {
        free(w);
        free(ivs);
        O_ERR("ERR_OOM", "OPTIM_TRAIN_SPANS_PACK: host table");
        return -1;
    }
    bool pack_ok = w7_opt_train_pack_table((const uint8_t *)l->recs, (int64_t)((size_t)l->n * sizeof(RtTrainSpanRec)),
                                           l->n, (uint8_t *)w, (int64_t)bytes) == 1;
    if (!pack_ok) {
        free(w);
        free(ivs);
        O_ERR("ERR_INVALID_ARG", "OPTIM_TRAIN_SPANS_PACK: unset span");
        return -1;
    }
    bool disj_ok = rt_train_live(st, l) &&
                   w7_opt_train_disjoint((const uint8_t *)l->recs, (int64_t)((size_t)l->n * sizeof(RtTrainSpanRec)),
                                         l->n, 0, 0, ivs, (int64_t)iv_bytes) == 1;
    free(ivs);
    if (!disj_ok) {
        free(w);
        O_ERR("ERR_INVALID_ARG", "OPTIM_TRAIN_SPANS_PACK: operand freed/reallocated or written range overlaps");
        return -1;
    }
    rt_optim_reap_zombies(st, cx);
    rt_train_release_desc(st, cx, l);
    CUdeviceptr dev = 0;
    size_t alloc = 0;
    if (!rt_cuda_alloc_dev(st, (size_t)bytes, &dev, &alloc)) {
        free(w);
        O_ERR("ERR_OOM", "OPTIM_TRAIN_SPANS_PACK: device table allocation failed");
        return -1;
    }
    CUresult r = rt_cuda_sync(st);
    if (r == CUDA_SUCCESS && !st->poisoned) r = st->cu.cuMemcpyHtoD_v2(dev, w, (size_t)bytes);
    else if (r == CUDA_SUCCESS) r = (CUresult)999; /* poisoned session: fail closed */
    free(w);
    if (r != CUDA_SUCCESS) {
        rt_cuda_free_dev(st, dev, alloc);
        O_ERR("ERR_CUDA", "OPTIM_TRAIN_SPANS_PACK: table upload failed");
        return -1;
    }
    st->active_bytes += (size_t)bytes;
    if (st->active_bytes > st->peak_bytes) st->peak_bytes = st->active_bytes;
    l->dev = dev;
    l->alloc = alloc;
    l->bytes = bytes;
    l->graph_mask = 0;
    l->packed = true;
    return 1;
}

static int rt_train_span_op(RtState *st, RtOptimCtx *cx, bool adamw, char **toks, int ntoks,
                            char *errcode, char *errbuf, size_t errsz) {
    XfArg state;
    double lr = 0, b1 = 0, b2 = 0, eps = 0, wd = 0, mn = 0;
    uint64_t state_h = 0;
    if (ntoks != (adamw ? 11 : 5)) {
        O_ERR("ERR_PARSE", adamw ? "OPTIM_TRAIN_SPAN_ADAMW expects <id> <state> <lr> <b1> <b2> <eps> <wd> <max_norm>"
                                 : "OPTIM_TRAIN_SPAN_SUMSQ expects <id> <state>");
        return -1;
    }
    RtTrainSpanList *l = rt_train_list(cx, toks[3], errcode, errbuf, errsz);
    if (!l || !rt_xf_arg(st, toks[4], &state, errcode, errbuf, errsz)) return -1;
    if (adamw && (!rt_xf_f64(toks[5], &lr) || !rt_xf_f64(toks[6], &b1) || !rt_xf_f64(toks[7], &b2) ||
                  !rt_xf_f64(toks[8], &eps) || !rt_xf_f64(toks[9], &wd) || !rt_xf_f64(toks[10], &mn))) {
        O_ERR("ERR_PARSE", "OPTIM_TRAIN_SPAN_ADAMW: bad lr/b1/b2/eps/wd/max_norm");
        return -1;
    }
    float decay = (float)(1.0 - lr * wd), feps = (float)eps, fmn = (float)mn;
    if (adamw && w7_opt_train_validate_adamw(rt_opt_f64b(lr), rt_opt_f64b(b1), rt_opt_f64b(b2),
                                             rt_opt_f64b(eps), rt_opt_f64b(wd), rt_opt_f64b(mn),
                                             rt_opt_f32b(decay), rt_opt_f32b(feps), rt_opt_f32b(fmn)) != 1) {
        O_ERR("ERR_INVALID_ARG", "OPTIM_TRAIN_SPAN_ADAMW: invalid hyperparameters");
        return -1;
    }
    if (!state.present || state.dt != DT_F32 || state.avail < 8 || !rt_parse_u64(toks[4], &state_h)) {
        O_ERR("ERR_INVALID_ARG", "OPTIM_TRAIN: state must be a whole f32 slot of >= 8");
        return -1;
    }
    if (!l->packed || !l->dev) {
        O_ERR("ERR_INVALID_ARG", "OPTIM_TRAIN: span list is not packed (OPTIM_TRAIN_SPANS_PACK)");
        return -1;
    }
    CUdeviceptr s_lo = state.ptr, s_hi = state.ptr + 8 * sizeof(float);
    if (!rt_train_live(st, l) ||
        w7_opt_train_state_disjoint((const uint8_t *)l->recs, (int64_t)((size_t)l->n * sizeof(RtTrainSpanRec)),
                                    l->n, (int64_t)s_lo, (int64_t)s_hi) != 1) {
        O_ERR("ERR_INVALID_ARG", "OPTIM_TRAIN: span operand freed/reallocated or overlaps state");
        return -1;
    }
    if (!rt_train_opt_ensure(st, cx, errcode, errbuf, errsz)) return -1;
    if (st->cu.is_capturing) {
        if (!rt_cuda_flash_capture_slots(st, &state_h, 1, errcode, errbuf, errsz)) return -1;
        for (int x = 0; x < l->n; ++x) {
            if (!rt_cuda_flash_capture_slots(st, l->recs[x].h, RT_TS_NOPS, errcode, errbuf, errsz)) return -1;
        }
        if (st->cu.capturing_gid > 0 && st->cu.capturing_gid < 64) l->graph_mask |= 1ULL << st->cu.capturing_gid;
    }
    CUdeviceptr tp = l->dev, sp = state.ptr;
    int n = l->n;
    if (!adamw) {
        void *params[] = { &tp, &n, &sp };
        return rt_train_opt_launch(st, cx->topt.sumsq, rt_train_grid(st) / 4, params, "OPTIM_TRAIN_SPAN_SUMSQ",
                                   errcode, errbuf, errsz) ? 1 : -1;
    }
    float omb1 = (float)(1.0 - b1), fb2 = (float)b2, omb2 = (float)(1.0 - b2);
    void *params[] = { &tp, &n, &sp, &decay, &omb1, &fb2, &omb2, &feps, &fmn };
    return rt_train_opt_launch(st, cx->topt.adamw, rt_train_grid(st), params, "OPTIM_TRAIN_SPAN_ADAMW",
                               errcode, errbuf, errsz) ? 1 : -1;
}

static int rt_train_opt_dispatch(RtState *st, int64_t vid, char **toks, int ntoks, char *payload,
                                 size_t payload_sz, char *errcode, char *errbuf, size_t errsz) {
    RtOptimCtx *cx = rt_optim_ctx(st, errcode, errbuf, errsz);
    if (!cx) return -1;
    /* Targets sm_80 PTX; reject mock drivers and older devices before any driver call. */
    if (st->cu.is_mock || strncmp(st->sm_arch, "sm_", 3) != 0 || strtoul(st->sm_arch + 3, NULL, 10) < 80 ||
        !st->cu.cuModuleLoadDataEx || !st->cu.cuModuleGetFunction || !st->cu.cuLaunchKernel ||
        !st->cu.cuMemcpyHtoD_v2 || !st->cu.cuModuleUnload) {
        O_ERR("ERR_UNSUPPORTED", "OPTIM_TRAIN_* requires a physical sm_80 or later device and a complete driver API");
        return -1;
    }
    if (vid == 30) { /* OPTIM_TRAIN_SPANS_NEW */
        if (!rt_train_opt_ensure(st, cx, errcode, errbuf, errsz)) return -1;
        int64_t n = 0;
        if (ntoks != 4 || !rt_parse_i64(toks[3], &n) || n < 1 || n > RT_TRAIN_MAX_SPANS || st->cu.is_capturing) {
            O_ERR("ERR_PARSE", "OPTIM_TRAIN_SPANS_NEW expects <n> (1..4096), outside capture");
            return -1;
        }
        for (int id = 1; id < RT_TRAIN_MAX_LISTS; ++id) {
            RtTrainSpanList *l = &cx->tspans[id];
            if (l->in_use) continue;
            if (l->dev) rt_train_release_desc(st, cx, l);
            free(l->recs);
            memset(l, 0, sizeof(*l));
            l->recs = (RtTrainSpanRec *)calloc((size_t)n, sizeof(RtTrainSpanRec));
            if (!l->recs) {
                O_ERR("ERR_OOM", "OPTIM_TRAIN_SPANS_NEW: host list");
                return -1;
            }
            l->n = (int)n;
            l->in_use = true;
            snprintf(payload, payload_sz, "%d", id);
            return 1;
        }
        O_ERR("ERR_OOM", "OPTIM_TRAIN_SPANS_NEW: too many span lists");
        return -1;
    }
    if (vid == 31) { /* OPTIM_TRAIN_SPANS */
        int64_t first = -1, nn = 0;
        RtTrainSpanList *l = ntoks >= 6 ? rt_train_list(cx, toks[3], errcode, errbuf, errsz) : NULL;
        if (!l) {
            if (ntoks < 6) O_ERR("ERR_PARSE", "OPTIM_TRAIN_SPANS expects <id> <first> <k> ...");
            return -1;
        }
        if (!rt_parse_i64(toks[4], &first) || !rt_parse_i64(toks[5], &nn) || first < 0 || first >= l->n ||
            nn < 1 || nn > l->n - first || ntoks != 6 + 9 * nn || st->cu.is_capturing) {
            O_ERR("ERR_PARSE", "OPTIM_TRAIN_SPANS bad range or token count, or capturing");
            return -1;
        }
        l->packed = false;
        const int tokidx[RT_TS_NOPS] = { 0, 1, 2, 3, 4, 7 };
        for (int64_t i = 0; i < nn; ++i) {
            char **t = toks + 6 + 9 * i;
            XfArg xa[RT_TS_NOPS];
            RtOptXfArg oa[RT_TS_NOPS];
            int64_t cnt = 0, gk = -1, rl = 0;
            for (int k = 0; k < RT_TS_NOPS; ++k) {
                if (!rt_train_parse_xf_arg(st, t[tokidx[k]], &xa[k], &oa[k], errcode, errbuf, errsz)) return -1;
            }
            RtTrainSpanRec r;
            if (!rt_parse_i64(t[5], &cnt) || !rt_parse_i64(t[6], &gk) || !rt_parse_i64(t[8], &rl) ||
                w7_opt_train_validate_span((const uint8_t *)oa, (int64_t)sizeof(oa), cnt, gk, rl,
                                           (uint8_t *)&r, (int64_t)sizeof(r)) != 1) {
                O_ERR("ERR_INVALID_ARG", "OPTIM_TRAIN_SPANS: invalid span operand/dtype/alignment/count");
                return -1;
            }
            l->recs[first + i] = r;
        }
        return 1;
    }
    if (vid == 32) return rt_train_spans_pack(st, cx, toks, ntoks, errcode, errbuf, errsz);
    if (vid == 33) { /* OPTIM_TRAIN_SPANS_FREE */
        RtTrainSpanList *l = ntoks == 4 ? rt_train_list(cx, toks[3], errcode, errbuf, errsz) : NULL;
        if (!l || st->cu.is_capturing) {
            if (l || ntoks != 4) O_ERR("ERR_PARSE", "OPTIM_TRAIN_SPANS_FREE expects <id>, outside capture");
            return -1;
        }
        rt_train_release_desc(st, cx, l);
        free(l->recs);
        memset(l, 0, sizeof(*l));
        rt_optim_reap_zombies(st, cx);
        return 1;
    }
    if (vid == 34 || vid == 35) return rt_train_span_op(st, cx, vid == 35, toks, ntoks, errcode, errbuf, errsz);
    if (vid == 36) { /* OPTIM_TRAIN_SPLITK_REDUCE */
        XfArg parts, out;
        int64_t ns = 0, n = 0;
        if (ntoks != 7 || !rt_parse_i64(toks[4], &ns) || !rt_parse_i64(toks[5], &n)) {
            O_ERR("ERR_PARSE", "OPTIM_TRAIN_SPLITK_REDUCE expects <parts> <nsplit> <n> <out>");
            return -1;
        }
        if (!rt_xf_arg(st, toks[3], &parts, errcode, errbuf, errsz) ||
            !rt_xf_arg(st, toks[6], &out, errcode, errbuf, errsz))
            return -1;
        int64_t gx = w7_opt_train_plan_splitk(ns, n, parts.present ? 1 : 0, (int64_t)parts.dt, parts.avail,
                                              (int64_t)parts.ptr, out.present ? 1 : 0, (int64_t)out.dt,
                                              out.avail, (int64_t)out.ptr, st->cu.xform_sm_count);
        if (gx < 0) {
            O_ERR("ERR_INVALID_ARG", "OPTIM_TRAIN_SPLITK_REDUCE: invalid/unaligned/overlapping args");
            return -1;
        }
        if (!rt_train_opt_ensure(st, cx, errcode, errbuf, errsz)) return -1;
        CUdeviceptr pp = parts.ptr, op = out.ptr;
        int nsplit = (int)ns, obf = out.dt == DT_BF16;
        void *params[] = { &pp, &nsplit, &n, &op, &obf };
        return rt_train_opt_launch(st, cx->topt.reduce, (unsigned)gx, params, "OPTIM_TRAIN_SPLITK_REDUCE",
                                   errcode, errbuf, errsz) ? 1 : -1;
    }
    if (vid == 37 || vid == 38) { /* OPTIM_TRAIN_EMBED_BWD / EMBED_SUMSQ */
        bool bwd = (vid == 37);
        int nt = bwd ? 5 : 2;
        int64_t m64 = 0, d64 = 0, v64 = 0;
        if (ntoks != (bwd ? 11 : 9) || !rt_parse_i64(toks[3 + nt], &m64) ||
            !rt_parse_i64(toks[4 + nt], &d64) || !rt_parse_i64(toks[5 + nt], &v64) ||
            m64 < 1 || d64 < 4 || (d64 & 3) != 0 || v64 < 1 ||
            m64 > INT32_MAX - 4096 || d64 > INT32_MAX - 4096 || v64 > INT32_MAX - 4096) {
            O_ERR("ERR_PARSE", bwd ? "OPTIM_TRAIN_EMBED_BWD expects <dout> <ids> <prev> <grad> <mask> <m> <d> <v>"
                                   : "OPTIM_TRAIN_EMBED_SUMSQ expects <grad> <ids> <m> <d> <v> <state>");
            return -1;
        }
        XfArg xa[5];
        RtOptXfArg oa[5];
        for (int i = 0; i < nt; ++i) {
            if (!rt_train_parse_xf_arg(st, toks[3 + i], &xa[i], &oa[i], errcode, errbuf, errsz)) return -1;
        }
        if (!bwd && !rt_train_parse_xf_arg(st, toks[8], &xa[2], &oa[2], errcode, errbuf, errsz)) return -1;
        int64_t gx = w7_opt_train_plan_embed(bwd ? 1 : 0, m64, d64, v64, (const uint8_t *)oa, (int64_t)sizeof(oa));
        if (gx == -1) {
            O_ERR("ERR_PARSE", "OPTIM_TRAIN_EMBED: bad m/d/v");
            return -1;
        }
        if (gx < 0) {
            O_ERR("ERR_INVALID_ARG", "OPTIM_TRAIN_EMBED: invalid operands, alignment, or overlap");
            return -1;
        }
        if (!rt_train_opt_ensure(st, cx, errcode, errbuf, errsz)) return -1;
        int m = (int)m64, d = (int)d64, v = (int)v64;
        if (!bwd) {
            CUdeviceptr gp = xa[0].ptr, ip = xa[1].ptr, sp = xa[2].ptr;
            void *params[] = { &gp, &ip, &m, &d, &v, &sp };
            return rt_train_opt_launch(st, cx->topt.esumsq, (unsigned)gx, params, "OPTIM_TRAIN_EMBED_SUMSQ",
                                       errcode, errbuf, errsz) ? 1 : -1;
        }
        CUdeviceptr dp = xa[0].ptr, ip = xa[1].ptr, pp = xa[2].ptr, gp = xa[3].ptr, mp = xa[4].ptr;
        void *clear[] = { &pp, &gp, &mp, &m, &d, &v };
        void *scatter[] = { &dp, &ip, &pp, &gp, &mp, &m, &d, &v };
        return rt_train_opt_launch(st, cx->topt.eclear, (unsigned)gx, clear, "OPTIM_TRAIN_EMBED_BWD clear",
                                   errcode, errbuf, errsz) &&
               rt_train_opt_launch(st, cx->topt.escatter, (unsigned)gx, scatter, "OPTIM_TRAIN_EMBED_BWD scatter",
                                   errcode, errbuf, errsz) ? 1 : -1;
    }
    O_ERR("ERR_PARSE", "unknown OPTIM_TRAIN_* verb");
    return -1;
}

/* -------------------------------------------------------------------------
 * RPC dispatcher. Returns 1 = handled OK, -1 = handled ERROR, 0 = unknown verb.
 * ------------------------------------------------------------------------- */
static int rt_cuda_optim_try_dispatch(RtState *st, const char *verb, char **toks, int ntoks,
                                      char *payload, size_t payload_sz,
                                      char *errcode, char *errbuf, size_t errsz) {
    int64_t vid = verb ? w7_opt_classify_verb((const uint8_t *)verb, (int64_t)strlen(verb)) : 0;
    if (vid == 0) return 0;
    payload[0] = '\0';
    bool fused_adamw = (vid == 1);
    if (vid == 1) vid = 21;
    else if (vid == 2) vid = 20;
    else if (vid >= 3 && vid <= 5) {
        if (vid == 3) {
            RtOptimCtx *cx = rt_optim_ctx(st, errcode, errbuf, errsz);
            return cx && rt_train_xent(st, &cx->train, toks, ntoks, errcode, errbuf, errsz) ? 1 : -1;
        }
        if (!st->is_cuda || !st->cu.loaded) {
            O_ERR("ERR_NO_CUDA", "fused backward requires the CUDA backend");
            return -1;
        }
        bool ok = (vid == 4) ? rt_xf_swiglu_bwd(st, toks, ntoks, errcode, errbuf, errsz)
                             : rt_xf_rmsnorm_bwd(st, toks, ntoks, errcode, errbuf, errsz);
        return ok ? 1 : -1;
    }
    if (vid == -2 || (vid >= 30 && vid <= 38)) {
        return rt_train_opt_dispatch(st, vid, toks, ntoks, payload, payload_sz, errcode, errbuf, errsz);
    }
    bool is_state_verb = (vid >= 15 && vid <= 19);
    if ((st->is_cuda || !is_state_verb) && !rt_cuda_ensure_optim_mod(st, errcode, errbuf, errsz)) return -1;
    RtOptimCtx *cx = st->is_cuda ? (RtOptimCtx *)st->cu.optim_ctx : NULL;

    if (vid == 10) { /* OPTIM_LIST_NEW */
        int n = 0;
        int64_t kind = ntoks == 5 ? w7_opt_parse_kind((const uint8_t *)toks[3], (int64_t)strlen(toks[3])) : 0;
        if (kind == 0 || !rt_parse_int(toks[4], &n) || n < 0 || n > RT_OPTIM_MAX_TENSORS) {
            O_ERR("ERR_PARSE", "OPTIM_LIST_NEW expects <G|ADAM|AMP|SGD> <n_tensors>");
            return -1;
        }
        int lid = -1;
        for (int i = 1; i < RT_OPTIM_MAX_LISTS; ++i) {
            if (!cx->lists[i].in_use) {
                lid = i;
                break;
            }
        }
        if (lid < 0) {
            O_ERR("ERR_OOM", "too many optimizer lists");
            return -1;
        }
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
            O_ERR("ERR_OOM", "optim list allocation failed");
            return -1;
        }
        for (int i = 0; i < n; ++i) l->wd[i] = -1.0;
        l->in_use = true;
        snprintf(payload, payload_sz, "%d", lid);
        return 1;
    }
    if (vid == 11) { /* OPTIM_LIST_ADD */
        if (ntoks < 4) {
            O_ERR("ERR_PARSE", "OPTIM_LIST_ADD expects <lid> <handles...>");
            return -1;
        }
        RtOptimList *l = rt_optim_get_list(st, toks[3], errcode, errbuf, errsz);
        if (!l) return -1;
        int nh = ntoks - 4;
        if (nh % l->arity != 0 || l->n_added + nh / l->arity > l->n_tensors) {
            O_ERR("ERR_INVALID_ARG", "OPTIM_LIST_ADD handle count must be whole tuples within n_tensors");
            return -1;
        }
        size_t base = (size_t)l->n_added * (size_t)l->arity;
        for (int i = 0; i < nh; ++i) {
            uint64_t h = 0;
            if (!rt_parse_u64(toks[4 + i], &h) || !rt_lookup_handle(st, h)) {
                O_ERR("ERR_INVALID_ARG", "OPTIM_LIST_ADD got an invalid handle");
                return -1;
            }
            l->handles[base + (size_t)i] = h;
        }
        l->n_added += nh / l->arity;
        snprintf(payload, payload_sz, "%d", l->n_added);
        return 1;
    }
    if (vid == 12) { /* OPTIM_LIST_WD */
        int start = 0;
        if (ntoks < 5 || !rt_parse_int(toks[4], &start)) {
            O_ERR("ERR_PARSE", "OPTIM_LIST_WD expects <lid> <start> <wd...>");
            return -1;
        }
        RtOptimList *l = rt_optim_get_list(st, toks[3], errcode, errbuf, errsz);
        if (!l) return -1;
        if (l->packed) {
            O_ERR("ERR_INVALID_ARG", "OPTIM_LIST_WD must precede OPTIM_PACK_LIST");
            return -1;
        }
        int nv = ntoks - 5;
        if (start < 0 || start > l->n_tensors || nv > l->n_tensors - start) {
            O_ERR("ERR_INVALID_ARG", "OPTIM_LIST_WD range out of bounds");
            return -1;
        }
        for (int i = 0; i < nv; ++i) {
            double w = 0.0;
            if (!rt_optim_parse_f64(toks[5 + i], &w) || !isfinite(w)) {
                O_ERR("ERR_PARSE", "OPTIM_LIST_WD bad weight decay");
                return -1;
            }
            l->wd[start + i] = w < 0.0 ? -1.0 : w;
        }
        snprintf(payload, payload_sz, "%d", nv);
        return 1;
    }
    if (vid == 13) { /* OPTIM_PACK_LIST */
        uint64_t chunk = 0;
        if (ntoks < 4 || ntoks > 5 || (ntoks == 5 && !rt_parse_u64(toks[4], &chunk))) {
            O_ERR("ERR_PARSE", "OPTIM_PACK_LIST expects <lid> [chunk]");
            return -1;
        }
        RtOptimList *l = rt_optim_get_list(st, toks[3], errcode, errbuf, errsz);
        if (!l) return -1;
        if (!st->cu.is_capturing) rt_optim_reap_zombies(st, cx);
        return rt_optim_pack(st, l, chunk, payload, payload_sz, errcode, errbuf, errsz) ? 1 : -1;
    }
    if (vid == 14) { /* OPTIM_LIST_FREE */
        if (ntoks != 4) {
            O_ERR("ERR_PARSE", "OPTIM_LIST_FREE expects <lid>");
            return -1;
        }
        RtOptimList *l = rt_optim_get_list(st, toks[3], errcode, errbuf, errsz);
        if (!l) return -1;
        if (st->cu.is_capturing) {
            O_ERR("ERR_INVALID_ARG", "OPTIM_LIST_FREE is not allowed during CUDA Graph capture");
            return -1;
        }
        rt_optim_release_desc(st, cx, l);
        rt_optim_list_reset(l);
        rt_optim_reap_zombies(st, cx);
        return 1;
    }
    if (vid == 15) { /* OPTIM_STATE_NEW */
        double scale = 1.0, growth = 2.0, backoff = 0.5;
        int interval = 2000;
        if (ntoks != 7 || !rt_optim_parse_f64(toks[3], &scale) || !rt_optim_parse_f64(toks[4], &growth) ||
            !rt_optim_parse_f64(toks[5], &backoff) || !rt_parse_int(toks[6], &interval)) {
            O_ERR("ERR_PARSE", "OPTIM_STATE_NEW expects <init_scale> <growth_factor> <backoff_factor> <growth_interval>");
            return -1;
        }
        RtOptimStateImg img;
        if (w7_opt_state_init((uint8_t *)&img, (int64_t)sizeof(img), rt_opt_f64b(scale), rt_opt_f32b((float)scale),
                              rt_opt_f64b(growth), rt_opt_f64b(backoff), interval) != 1) {
            O_ERR("ERR_INVALID_ARG", "bad GradScaler parameters");
            return -1;
        }
        if (st->is_cuda && st->cu.is_capturing) {
            O_ERR("ERR_INVALID_ARG", "OPTIM_STATE_NEW is not allowed during CUDA Graph capture");
            return -1;
        }
        int reg = -1;
        if (st->is_cuda) {
            for (int i = 0; i < RT_OPTIM_MAX_STATES && reg < 0; ++i) {
                if (cx->states[i].h == 0 || !rt_lookup_any(st, cx->states[i].h)) reg = i;
            }
            if (reg < 0) {
                O_ERR("ERR_OOM", "too many live optimizer states");
                return -1;
            }
        }
        uint64_t h = 0;
        char ebuf[160] = { 0 };
        int slot = rt_alloc_slot_ex(st, DT_F32, RT_OPTIM_STATE_LANES, false, &h, ebuf, sizeof(ebuf));
        if (slot < 0) {
            if (errcode) strcpy(errcode, "ERR_OOM");
            snprintf(errbuf, errsz, "optim state alloc failed: %s", ebuf);
            return -1;
        }
        if (!rt_optim_state_io(st, &st->slots[slot], &img, true, errcode, errbuf, errsz)) {
            rt_free_slot_idx(st, slot);
            return -1;
        }
        st->slots[slot].is_optim_state = true;
        if (st->is_cuda) {
            memset(&cx->states[reg], 0, sizeof(cx->states[reg]));
            cx->states[reg].h = h;
            cx->states[reg].step_exact = true;
        }
        snprintf(payload, payload_sz, "%" PRIu64, h);
        return 1;
    }
    if (vid == 16 || vid == 17) { /* OPTIM_STATE_READ / OPTIM_STATE_DUMP */
        if (ntoks != 4) {
            O_ERR("ERR_PARSE", vid == 16 ? "OPTIM_STATE_READ expects <state>" : "OPTIM_STATE_DUMP expects <state>");
            return -1;
        }
        RtOptimStateReg *reg = NULL;
        RtSlot *s = rt_optim_state_slot_any(st, toks[3], false, &reg, errcode, errbuf, errsz);
        if (!s) return -1;
        RtOptimStateImg img;
        if (!rt_optim_state_io(st, s, &img, false, errcode, errbuf, errsz)) return -1;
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
        if (w7_opt_state_dump_fmt((const uint8_t *)&img, (int64_t)sizeof(img), nf,
                                  (uint8_t *)payload, (int64_t)payload_sz) < 0) {
            O_ERR("ERR_INTERNAL", "OPTIM_STATE_DUMP buffer too small");
            return -1;
        }
        return 1;
    }
    if (vid == 18) { /* OPTIM_STATE_RESTORE */
        uint32_t st_b = 0, sc_b = 0, ns_b = 0, tn_b = 0, cc_b = 0x3F800000u;
        uint64_t b1_b = 0, b2_b = 0, lr_b = 0, gf_b = 0, bf_b = 0, gt = 0, gi = 0, sk = 0, fi = 0, as_b = 0, ai = 0, nf = 0;
        if ((ntoks != 14 && ntoks != 17 && ntoks != 18 && ntoks != 20 && ntoks != 21) ||
            !rt_optim_parse_hex32(toks[4], &st_b) || !rt_optim_parse_hex64(toks[5], &b1_b) ||
            !rt_optim_parse_hex64(toks[6], &b2_b) || !rt_optim_parse_hex32(toks[7], &sc_b) ||
            !rt_optim_parse_hex64(toks[8], &lr_b) || !rt_parse_u64(toks[9], &gt) || !rt_parse_u64(toks[10], &gi) ||
            !rt_optim_parse_hex64(toks[11], &gf_b) || !rt_optim_parse_hex64(toks[12], &bf_b) ||
            !rt_parse_u64(toks[13], &sk) ||
            (ntoks == 17 && (!rt_optim_parse_hex32(toks[14], &ns_b) || !rt_parse_u64(toks[15], &fi) ||
                             !rt_optim_parse_hex32(toks[16], &cc_b) || fi > 1u)) ||
            (ntoks >= 18 && (!rt_optim_parse_hex32(toks[14], &ns_b) || !rt_optim_parse_hex32(toks[15], &tn_b) ||
                             !rt_parse_u64(toks[16], &fi) || !rt_optim_parse_hex32(toks[17], &cc_b) || fi > 1u)) ||
            (ntoks >= 20 && (!rt_optim_parse_hex64(toks[18], &as_b) || !rt_parse_u64(toks[19], &ai) || ai > 1u)) ||
            (ntoks == 21 && (!rt_parse_u64(toks[20], &nf) || nf > 2u)) ||
            gt > UINT32_MAX || gi == 0 || gi > UINT32_MAX || sk > UINT32_MAX) {
            O_ERR("ERR_PARSE", "OPTIM_STATE_RESTORE expects <state> and 10..17 OPTIM_STATE_DUMP fields");
            return -1;
        }
        RtOptimStateReg *reg = NULL;
        RtSlot *s = rt_optim_state_slot_any(st, toks[3], true, &reg, errcode, errbuf, errsz);
        if (!s) return -1;
        RtOptimStateImg img;
        memset(&img, 0, sizeof(img));
        memcpy(&img.step, &st_b, 4);
        memcpy(&img.scale, &sc_b, 4);
        memcpy(&img.norm_sq, &ns_b, 4);
        memcpy(&img.clip_coef, &cc_b, 4);
        memcpy(&img.beta1_pow, &b1_b, 8);
        memcpy(&img.beta2_pow, &b2_b, 8);
        memcpy(&img.acc_sq, &as_b, 8);
        memcpy(&img.lr, &lr_b, 8);
        memcpy(&img.growth_factor, &gf_b, 8);
        memcpy(&img.backoff_factor, &bf_b, 8);
        img.growth_tracker = (uint32_t)gt;
        img.growth_interval = (uint32_t)gi;
        img.skipped = (uint32_t)sk;
        img.found_inf = (float)fi;
        img.acc_inf = (uint32_t)ai;
        if (ntoks >= 18) memcpy(&img.total_norm, &tn_b, 4);
        else img.total_norm = fi ? INFINITY : sqrtf(img.norm_sq);
        if (w7_opt_state_restore_check((uint8_t *)&img, (int64_t)sizeof(img), rt_opt_f64b((double)img.scale),
                                       (int64_t)ai, (int64_t)fi, (int64_t)nf, ntoks == 21 ? 1 : 0) != 1) {
            O_ERR("ERR_INVALID_ARG", "OPTIM_STATE_RESTORE invalid field values");
            return -1;
        }
        if (!rt_optim_state_io(st, s, &img, true, errcode, errbuf, errsz)) return -1;
        if (reg) {
            uint8_t rnf = img.reserved[0];
            reg->norm_pending = (rnf == 1u);
            reg->norm_round = reg->adv_round + (rnf == 2u ? 1u : 0u);
            reg->step_ub = rt_optim_decode_step(img.step);
            reg->step_exact = true;
        }
        return 1;
    }
    if (vid == 19) { /* OPTIM_STATE_SET */
        if (ntoks == 8 && strcmp(toks[4], "step") == 0) {
            uint64_t step_n = 0;
            double b1 = 0.0, b2 = 0.0;
            if (!rt_parse_u64(toks[5], &step_n) || step_n > 16777215ULL ||
                !rt_optim_parse_f64(toks[6], &b1) || !rt_optim_parse_f64(toks[7], &b2) ||
                w7_opt_validate_adamw(0, rt_opt_f64b(b1), rt_opt_f64b(b2), 0, 0, 0) != 0) {
                O_ERR("ERR_INVALID_ARG", "OPTIM_STATE_SET step expects <N in 0..2^24-1> <beta1> <beta2>");
                return -1;
            }
            RtOptimStateReg *reg = NULL;
            RtSlot *s = rt_optim_state_slot_any(st, toks[3], true, &reg, errcode, errbuf, errsz);
            if (!s) return -1;
            RtOptimStateImg img;
            if (!rt_optim_state_io(st, s, &img, false, errcode, errbuf, errsz)) return -1;
            img.step = (float)step_n;
            img.beta1_pow = step_n == 0 ? 1.0 : pow(b1, (double)step_n);
            img.beta2_pow = step_n == 0 ? 1.0 : pow(b2, (double)step_n);
            img.acc_sq = 0.0;
            img.acc_inf = 0u;
            img.norm_ticket = 0u;
            img.opt_ticket = 0u;
            img.reserved[0] = 0u;
            if (!rt_optim_state_io(st, s, &img, true, errcode, errbuf, errsz)) return -1;
            if (reg) {
                reg->norm_pending = false;
                reg->adv_round = reg->norm_round;
                reg->step_ub = step_n;
                reg->step_exact = true;
            }
            return 1;
        }
        double v = 0.0;
        if (ntoks != 6 || !rt_optim_parse_f64(toks[5], &v) || !isfinite(v)) {
            O_ERR("ERR_PARSE", "OPTIM_STATE_SET expects <state> <lr|scale> <value> or step <N> <b1> <b2>");
            return -1;
        }
        RtSlot *s = rt_optim_state_slot_any(st, toks[3], true, NULL, errcode, errbuf, errsz);
        if (!s) return -1;
        RtOptimStateImg img;
        if (!rt_optim_state_io(st, s, &img, false, errcode, errbuf, errsz)) return -1;
        if (strcmp(toks[4], "lr") == 0 && v >= 0.0) img.lr = v;
        else if (strcmp(toks[4], "scale") == 0 && w7_opt_scale_ok(rt_opt_f64b(v)) == 1) img.scale = (float)v;
        else {
            O_ERR("ERR_INVALID_ARG", "OPTIM_STATE_SET field must be lr (>= 0), scale (> 0), or step");
            return -1;
        }
        return rt_optim_state_io(st, s, &img, true, errcode, errbuf, errsz) ? 1 : -1;
    }
    if (vid >= 20 && vid <= 22)
        return rt_optim_step_verb(st, cx, vid, fused_adamw, toks, ntoks, errcode, errbuf, errsz);
    if (vid == 23) { /* OPTIM_MULTI_ZERO */
        if (ntoks != 4) {
            O_ERR("ERR_PARSE", "OPTIM_MULTI_ZERO expects <lid>");
            return -1;
        }
        RtOptimList *l = rt_optim_get_list(st, toks[3], errcode, errbuf, errsz);
        if (!l || !rt_optim_check_live(st, l, errcode, errbuf, errsz)) return -1;
        CUdeviceptr pblk = l->desc_dev + (CUdeviceptr)l->blk_off, ptens = l->desc_dev + 64;
        uint64_t chunk = l->chunk;
        uint32_t word = (uint32_t)(w7_opt_kind_info(l->kind) >> 8), esize = (l->grad_dt == DT_BF16) ? 2u : 4u;
        void *params[5] = { &pblk, &ptens, &chunk, &word, &esize };
        return rt_optim_launch(st, cx->fn_zero, l, params, "OPTIM_MULTI_ZERO", errcode, errbuf, errsz) ? 1 : -1;
    }
    O_ERR("ERR_PARSE", "unknown OPTIM_* verb");
    return -1;
}

#undef O_ERR
#endif /* ALIEN_ML_RT_CUDA_OPTIM_H */
