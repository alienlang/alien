#ifndef ALIEN_ML_RT_CUDA_OPTIM_GUARD_H
#define ALIEN_ML_RT_CUDA_OPTIM_GUARD_H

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
 * on both backends, so the CPU reference and the CUDA kernels agree bit for bit. Every op
 * returns an i32[1] verdict register in a plan (the flag value the op observed).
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

/* Literal hyperparameters of one guarded optimizer op (parsed once per plan op or verb). */
typedef struct {
    double lr, beta1, beta2, eps, wd;
    int64_t step;      /* static step when the op names no state tensor */
    bool has_inv_lit;  /* a literal inv_scale was given */
    float inv_lit;
    int64_t V, D;      /* rowwise Adagrad shape */
    bool bias_ready;   /* ss / bc2s below hold the static-step bias terms (precomputed at plan parse) */
    float ss, bc2s;
} RtOgCfg;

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

/* Builds the guard kernels' PTX: integer-bit finiteness test, then the no-FMA update math. */
#define OG_PTX_GTID \
    "  mov.u32 %r30, %ctaid.x; mov.u32 %r31, %ntid.x; mov.u32 %r32, %tid.x; mov.u32 %r33, %nctaid.x;\n" \
    "  mul.wide.u32 %rd30, %r30, %r31; cvt.u64.u32 %rd31, %r32; add.u64 %rd30, %rd30, %rd31;\n" \
    "  mul.wide.u32 %rd31, %r33, %r31;\n"

/* flag (%rd28) read, verdict store by global thread 0 into out (%rd29, 0 = none), early exit. */
#define OG_PTX_GUARD \
    "  cvta.to.global.u64 %rd28, %rd28; ld.global.u32 %r29, [%rd28];\n" \
    "  setp.eq.u64 %p20, %rd30, 0; setp.ne.u64 %p21, %rd29, 0; and.pred %p20, %p20, %p21;\n" \
    "  @%p20 cvta.to.global.u64 %rd29, %rd29; @%p20 st.global.u32 [%rd29], %r29;\n" \
    "  setp.ne.u32 %p22, %r29, 0; @%p22 bra L_DONE;\n"

/* inv_scale into %f29: literal (%f28) unless a device pointer (%rd27) is given. */
#define OG_PTX_INV \
    "  mov.f32 %f29, %f28; setp.eq.u64 %p23, %rd27, 0; @%p23 bra L_INV;\n" \
    "  cvta.to.global.u64 %rd27, %rd27; ld.global.f32 %f29, [%rd27];\n" \
    "L_INV:\n"

/* Gradient element idx (u64 reg) of kind %p24 (bf16) / %p25 (f16) / else f32 from base %rd26 into dst. */
#define OG_PTX_GLOAD(sfx, idx, dst) \
    "  shl.b64 %rd24, " idx ", 2; shl.b64 %rd25, " idx ", 1;\n" \
    "  @%p24 bra LB" sfx "; @%p25 bra LH" sfx ";\n" \
    "  add.u64 %rd23, %rd26, %rd24; ld.global.nc.f32 " dst ", [%rd23]; bra LG" sfx ";\n" \
    "LB" sfx ": add.u64 %rd23, %rd26, %rd25; ld.global.nc.u16 %h1, [%rd23]; cvt.u32.u16 %r28, %h1;\n" \
    "  shl.b32 %r28, %r28, 16; mov.b32 " dst ", %r28; bra LG" sfx ";\n" \
    "LH" sfx ": add.u64 %rd23, %rd26, %rd25; ld.global.nc.u16 %h1, [%rd23]; cvt.f32.f16 " dst ", %h1;\n" \
    "LG" sfx ":\n"

#define OG_PTX_REGS \
    "  .reg .pred %p<32>; .reg .b16 %h<4>; .reg .u32 %r<40>; .reg .u64 %rd<40>; .reg .f32 %f<40>; .reg .f64 %fd<16>;\n"

/* Non-finite test of word %r10..: lo / hi masks in %r1 / %r2, sticky result in %r9. */
#define OG_PTX_NF(w) \
    "  and.b32 %r14, " w ", %r1; setp.eq.u32 %p5, %r14, %r1; and.b32 %r14, " w ", %r2;\n" \
    "  setp.eq.u32 %p6, %r14, %r2; or.pred %p5, %p5, %p6; selp.u32 %r14, 1, 0, %p5; or.b32 %r9, %r9, %r14;\n"

static const char RT_OG_PTX[] =
    ".version 7.0\n.target sm_80\n.address_size 64\n"
    /* 1. finiteness check over 32-bit words (f32: one element, bf16 / f16: two halves) */
    ".visible .entry alien_og_finite_check(.param .u64 p_src, .param .u64 p_nw, .param .u64 p_nw4,\n"
    "  .param .u32 p_mlo, .param .u32 p_mhi, .param .u32 p_odd, .param .u64 p_flag)\n{\n" OG_PTX_REGS
    "  ld.param.u64 %rd1, [p_src]; ld.param.u64 %rd2, [p_nw]; ld.param.u64 %rd3, [p_nw4];\n"
    "  ld.param.u32 %r1, [p_mlo]; ld.param.u32 %r2, [p_mhi]; ld.param.u32 %r3, [p_odd]; ld.param.u64 %rd4, [p_flag];\n"
    "  cvta.to.global.u64 %rd1, %rd1; cvta.to.global.u64 %rd4, %rd4;\n"
    "  ld.global.u32 %r4, [%rd4]; setp.ne.u32 %p1, %r4, 0; @%p1 bra L_DONE;\n" OG_PTX_GTID
    "  mov.u32 %r9, 0; mov.u64 %rd8, %rd30;\n"
    "L_V:\n  setp.ge.u64 %p2, %rd8, %rd3; @%p2 bra L_VE;\n"
    "  shl.b64 %rd9, %rd8, 4; add.u64 %rd9, %rd1, %rd9; ld.global.nc.v4.u32 {%r10, %r11, %r12, %r13}, [%rd9];\n"
    OG_PTX_NF("%r10") OG_PTX_NF("%r11") OG_PTX_NF("%r12") OG_PTX_NF("%r13")
    "  add.u64 %rd8, %rd8, %rd31; bra L_V;\n"
    "L_VE:\n  shl.b64 %rd8, %rd3, 2; add.u64 %rd8, %rd8, %rd30;\n"
    "L_S:\n  setp.ge.u64 %p2, %rd8, %rd2; @%p2 bra L_SE;\n"
    "  shl.b64 %rd9, %rd8, 2; add.u64 %rd9, %rd1, %rd9; ld.global.nc.u32 %r10, [%rd9];\n" OG_PTX_NF("%r10")
    "  add.u64 %rd8, %rd8, %rd31; bra L_S;\n"
    "L_SE:\n  setp.ne.u32 %p3, %r3, 0; setp.eq.u64 %p4, %rd30, 0; and.pred %p3, %p3, %p4; @!%p3 bra L_RED;\n"
    "  shl.b64 %rd9, %rd2, 2; add.u64 %rd9, %rd1, %rd9; ld.global.nc.u16 %h1, [%rd9]; cvt.u32.u16 %r10, %h1;\n"
    "  and.b32 %r14, %r10, %r1; setp.eq.u32 %p5, %r14, %r1; selp.u32 %r14, 1, 0, %p5; or.b32 %r9, %r9, %r14;\n"
    "L_RED:\n  setp.ne.u32 %p7, %r9, 0; @%p7 red.global.or.b32 [%rd4], 1;\n"
    "L_DONE:\n  ret;\n}\n"
    /* 2. guarded AdamW: f32 param / moments, f32 / bf16 / f16 grad */
    ".visible .entry alien_og_adamw(.param .u64 p_p, .param .u64 p_g, .param .u64 p_m, .param .u64 p_v,\n"
    "  .param .u64 p_n, .param .u32 p_kind, .param .u64 p_flag, .param .u64 p_out, .param .u64 p_state,\n"
    "  .param .u64 p_inv, .param .f32 p_inv_lit, .param .u32 p_use_inv, .param .u32 p_has_wd,\n"
    "  .param .f64 p_lr, .param .f64 p_b1d, .param .f64 p_b2d, .param .f32 p_b1, .param .f32 p_omb1,\n"
    "  .param .f32 p_b2, .param .f32 p_omb2, .param .f32 p_eps, .param .f32 p_decay, .param .f32 p_ss,\n"
    "  .param .f32 p_bc2s)\n{\n" OG_PTX_REGS
    "  ld.param.u64 %rd1, [p_p]; ld.param.u64 %rd26, [p_g]; ld.param.u64 %rd2, [p_m]; ld.param.u64 %rd3, [p_v];\n"
    "  ld.param.u64 %rd4, [p_n]; ld.param.u32 %r1, [p_kind]; ld.param.u64 %rd28, [p_flag]; ld.param.u64 %rd29, [p_out];\n"
    "  ld.param.u64 %rd5, [p_state]; ld.param.u64 %rd27, [p_inv]; ld.param.f32 %f28, [p_inv_lit];\n"
    "  ld.param.u32 %r2, [p_use_inv]; ld.param.u32 %r3, [p_has_wd];\n" OG_PTX_GTID OG_PTX_GUARD
    "  ld.param.f32 %f20, [p_ss]; ld.param.f32 %f21, [p_bc2s]; setp.eq.u64 %p1, %rd5, 0; @%p1 bra L_SC;\n"
    "  cvta.to.global.u64 %rd5, %rd5; ld.global.f64 %fd1, [%rd5+8]; ld.global.f64 %fd2, [%rd5+16];\n"
    "  ld.param.f64 %fd6, [p_lr]; ld.param.f64 %fd7, [p_b1d]; ld.param.f64 %fd8, [p_b2d];\n"
    "  mul.rn.f64 %fd1, %fd1, %fd7; mul.rn.f64 %fd2, %fd2, %fd8; mov.f64 %fd3, 0d3FF0000000000000;\n"
    "  sub.rn.f64 %fd4, %fd3, %fd1; div.rn.f64 %fd4, %fd6, %fd4; cvt.rn.f32.f64 %f20, %fd4;\n"
    "  sub.rn.f64 %fd5, %fd3, %fd2; sqrt.rn.f64 %fd5, %fd5; cvt.rn.f32.f64 %f21, %fd5;\n"
    "L_SC:\n" OG_PTX_INV
    "  ld.param.f32 %f22, [p_b1]; ld.param.f32 %f23, [p_omb1]; ld.param.f32 %f24, [p_b2]; ld.param.f32 %f25, [p_omb2];\n"
    "  ld.param.f32 %f26, [p_eps]; ld.param.f32 %f27, [p_decay];\n"
    "  setp.ne.u32 %p26, %r2, 0; setp.ne.u32 %p27, %r3, 0; setp.eq.u32 %p24, %r1, 1; setp.eq.u32 %p25, %r1, 2;\n"
    "  cvta.to.global.u64 %rd1, %rd1; cvta.to.global.u64 %rd26, %rd26; cvta.to.global.u64 %rd2, %rd2;\n"
    "  cvta.to.global.u64 %rd3, %rd3; mov.u64 %rd12, %rd30;\n"
    "L_LOOP:\n  setp.ge.u64 %p2, %rd12, %rd4; @%p2 bra L_DONE;\n" OG_PTX_GLOAD("A", "%rd12", "%f1")
    "  @%p26 mul.rn.f32 %f1, %f1, %f29;\n"
    "  add.u64 %rd16, %rd1, %rd24; add.u64 %rd17, %rd2, %rd24; add.u64 %rd18, %rd3, %rd24;\n"
    "  ld.global.f32 %f2, [%rd16]; ld.global.f32 %f3, [%rd17]; ld.global.f32 %f4, [%rd18];\n"
    "  @%p27 mul.rn.f32 %f2, %f2, %f27;\n"
    "  mul.rn.f32 %f5, %f22, %f3; mul.rn.f32 %f6, %f23, %f1; add.rn.f32 %f3, %f5, %f6;\n"
    "  mul.rn.f32 %f7, %f1, %f1; mul.rn.f32 %f8, %f24, %f4; mul.rn.f32 %f9, %f25, %f7; add.rn.f32 %f4, %f8, %f9;\n"
    "  sqrt.rn.f32 %f10, %f4; div.rn.f32 %f10, %f10, %f21; add.rn.f32 %f10, %f10, %f26;\n"
    "  div.rn.f32 %f11, %f3, %f10; mul.rn.f32 %f11, %f20, %f11; sub.rn.f32 %f2, %f2, %f11;\n"
    "  st.global.f32 [%rd16], %f2; st.global.f32 [%rd17], %f3; st.global.f32 [%rd18], %f4;\n"
    "  add.u64 %rd12, %rd12, %rd31; bra L_LOOP;\n"
    "L_DONE:\n  ret;\n}\n"
    /* 3. guarded rowwise Adagrad: one warp per row, fixed lane-strided sum + butterfly tree */
    ".visible .entry alien_og_adagrad(.param .u64 p_w, .param .u64 p_g, .param .u64 p_s, .param .u64 p_V,\n"
    "  .param .u64 p_D, .param .u32 p_kind, .param .u64 p_flag, .param .u64 p_out, .param .u64 p_inv,\n"
    "  .param .f32 p_inv_lit, .param .u32 p_use_inv, .param .u32 p_has_wd, .param .f32 p_lr, .param .f32 p_wd,\n"
    "  .param .f32 p_eps, .param .f32 p_df)\n{\n" OG_PTX_REGS
    "  ld.param.u64 %rd1, [p_w]; ld.param.u64 %rd26, [p_g]; ld.param.u64 %rd2, [p_s]; ld.param.u64 %rd3, [p_V];\n"
    "  ld.param.u64 %rd4, [p_D]; ld.param.u32 %r1, [p_kind]; ld.param.u64 %rd28, [p_flag]; ld.param.u64 %rd29, [p_out];\n"
    "  ld.param.u64 %rd27, [p_inv]; ld.param.f32 %f28, [p_inv_lit]; ld.param.u32 %r2, [p_use_inv];\n"
    "  ld.param.u32 %r3, [p_has_wd]; ld.param.f32 %f22, [p_lr]; ld.param.f32 %f23, [p_wd];\n"
    "  ld.param.f32 %f24, [p_eps]; ld.param.f32 %f25, [p_df];\n" OG_PTX_GTID OG_PTX_GUARD OG_PTX_INV
    "  setp.ne.u32 %p26, %r2, 0; setp.ne.u32 %p27, %r3, 0; setp.eq.u32 %p24, %r1, 1; setp.eq.u32 %p25, %r1, 2;\n"
    "  cvta.to.global.u64 %rd1, %rd1; cvta.to.global.u64 %rd26, %rd26; cvta.to.global.u64 %rd2, %rd2;\n"
    "  and.b32 %r5, %r32, 31; cvt.u64.u32 %rd5, %r5; setp.eq.u32 %p28, %r5, 0;\n"
    "  shr.u64 %rd6, %rd30, 5; shr.u64 %rd7, %rd31, 5;\n"
    "L_ROW:\n  setp.ge.u64 %p2, %rd6, %rd3; @%p2 bra L_DONE;\n"
    "  mul.lo.u64 %rd8, %rd6, %rd4; mov.f32 %f10, 0f00000000; mov.u64 %rd9, %rd5;\n"
    "L_A:\n  setp.ge.u64 %p3, %rd9, %rd4; @%p3 bra L_AE;\n  add.u64 %rd10, %rd8, %rd9;\n"
    OG_PTX_GLOAD("A", "%rd10", "%f1")
    "  @%p26 mul.rn.f32 %f1, %f1, %f29;\n"
    "  @%p27 add.u64 %rd16, %rd1, %rd24; @%p27 ld.global.f32 %f2, [%rd16];\n"
    "  @%p27 mul.rn.f32 %f3, %f23, %f2; @%p27 add.rn.f32 %f1, %f1, %f3;\n"
    "  mul.rn.f32 %f4, %f1, %f1; add.rn.f32 %f10, %f10, %f4;\n"
    "  add.u64 %rd9, %rd9, 32; bra L_A;\n"
    "L_AE:\n"
    "  shfl.sync.bfly.b32 %f5, %f10, 16, 31, 0xffffffff; add.rn.f32 %f10, %f10, %f5;\n"
    "  shfl.sync.bfly.b32 %f5, %f10, 8, 31, 0xffffffff; add.rn.f32 %f10, %f10, %f5;\n"
    "  shfl.sync.bfly.b32 %f5, %f10, 4, 31, 0xffffffff; add.rn.f32 %f10, %f10, %f5;\n"
    "  shfl.sync.bfly.b32 %f5, %f10, 2, 31, 0xffffffff; add.rn.f32 %f10, %f10, %f5;\n"
    "  shfl.sync.bfly.b32 %f5, %f10, 1, 31, 0xffffffff; add.rn.f32 %f10, %f10, %f5;\n"
    "  div.rn.f32 %f6, %f10, %f25; shl.b64 %rd11, %rd6, 2; add.u64 %rd11, %rd2, %rd11;\n"
    "  ld.global.f32 %f7, [%rd11]; add.rn.f32 %f7, %f7, %f6;\n"
    "  sqrt.rn.f32 %f8, %f7; add.rn.f32 %f8, %f8, %f24; div.rn.f32 %f9, %f22, %f8;\n"
    "  mov.u64 %rd9, %rd5;\n"
    "L_B:\n  setp.ge.u64 %p3, %rd9, %rd4; @%p3 bra L_BE;\n  add.u64 %rd10, %rd8, %rd9;\n"
    OG_PTX_GLOAD("B", "%rd10", "%f1")
    "  @%p26 mul.rn.f32 %f1, %f1, %f29;\n"
    "  add.u64 %rd16, %rd1, %rd24; ld.global.f32 %f2, [%rd16];\n"
    "  @%p27 mul.rn.f32 %f3, %f23, %f2; @%p27 add.rn.f32 %f1, %f1, %f3;\n"
    "  mul.rn.f32 %f11, %f1, %f9; sub.rn.f32 %f2, %f2, %f11; st.global.f32 [%rd16], %f2;\n"
    "  add.u64 %rd9, %rd9, 32; bra L_B;\n"
    "L_BE:\n  bar.warp.sync 0xffffffff; @%p28 st.global.f32 [%rd11], %f7;\n"
    "  add.u64 %rd6, %rd6, %rd7; bra L_ROW;\n"
    "L_DONE:\n  ret;\n}\n"
    /* 4. step-state advance {t, b1^t, b2^t} on an applied step (one thread) */
    ".visible .entry alien_og_step_advance(.param .u64 p_flag, .param .u64 p_state, .param .u64 p_out,\n"
    "  .param .f64 p_b1, .param .f64 p_b2)\n{\n" OG_PTX_REGS
    "  ld.param.u64 %rd28, [p_flag]; ld.param.u64 %rd1, [p_state]; ld.param.u64 %rd29, [p_out];\n"
    "  mov.u64 %rd30, 0;\n" OG_PTX_GUARD
    "  cvta.to.global.u64 %rd1, %rd1; ld.param.f64 %fd4, [p_b1]; ld.param.f64 %fd5, [p_b2];\n"
    "  ld.global.f64 %fd1, [%rd1]; ld.global.f64 %fd2, [%rd1+8]; ld.global.f64 %fd3, [%rd1+16];\n"
    "  add.rn.f64 %fd1, %fd1, 0d3FF0000000000000; mul.rn.f64 %fd2, %fd2, %fd4; mul.rn.f64 %fd3, %fd3, %fd5;\n"
    "  st.global.f64 [%rd1], %fd1; st.global.f64 [%rd1+8], %fd2; st.global.f64 [%rd1+16], %fd3;\n"
    "L_DONE:\n  ret;\n}\n";

/* The CPU reference must round every mul / add separately like the PTX (mul.rn / add.rn never fuse):
 * an earlier push / pop of GCC optimize options can leave -ffp-contract=fast in effect for this
 * translation unit, so contraction is switched off explicitly for the whole header. */
#if defined(__clang__)
#pragma STDC FP_CONTRACT OFF
#elif defined(__GNUC__)
#pragma GCC push_options
#pragma GCC optimize("fp-contract=off")
#endif

/* ------------------------------------------------------------------------- */
/* Context registry                                                           */
/* ------------------------------------------------------------------------- */

/* Sets errcode / errbuf and returns false. */
static bool rt_og_err(char *errcode, char *errbuf, size_t errsz, const char *code, const char *msg) {
    if (errcode) strcpy(errcode, code);
    if (errbuf && errsz > 0) snprintf(errbuf, errsz, "%s", msg);
    return false;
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
        return rt_og_err(errcode, errbuf, errsz, "ERR_INVALID_ARG",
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
        return rt_og_err(errcode, errbuf, errsz, "ERR_CUDA", "cuModuleGetFunction(optim guard) failed");
    }
    cx->mod = mod;
    return true;
}

/* The session's context, with the PTX module loaded on CUDA. */
static RtOgCtx *rt_og_ready(RtState *st, char *errcode, char *errbuf, size_t errsz) {
    RtOgCtx *cx = rt_og_ctx(st, true);
    if (!cx) {
        rt_og_err(errcode, errbuf, errsz, "ERR_OOM", "optim guard context table full");
        return NULL;
    }
    if (st->poisoned) {
        rt_og_err(errcode, errbuf, errsz, "ERR_SESSION_POISONED", "session poisoned");
        return NULL;
    }
    if (st->is_cuda && (!st->cu.loaded || !st->cu.cuMemsetD32Async || !st->cu.cuMemcpyDtoDAsync_v2)) {
        rt_og_err(errcode, errbuf, errsz, "ERR_NO_CUDA", "CUDA backend without cuMemsetD32Async / cuMemcpyDtoDAsync");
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

/* ------------------------------------------------------------------------- */
/* Validation helpers                                                         */
/* ------------------------------------------------------------------------- */

/* True when a and b share bytes (both on the session backend). */
static bool rt_og_overlap(const RtSlot *a, const RtSlot *b) {
    if (!a || !b) return false;
    if (a == b) return true;
    uintptr_t pa = a->is_cuda ? (uintptr_t)a->dev_ptr : (uintptr_t)a->host_ptr;
    uintptr_t pb = b->is_cuda ? (uintptr_t)b->dev_ptr : (uintptr_t)b->host_ptr;
    size_t na = a->nbytes ? a->nbytes : 1, nb = b->nbytes ? b->nbytes : 1;
    if (!pa || !pb) return false;
    return pa < pb + nb && pb < pa + na;
}

/* True when the slot is a plain resident tensor (never a file-backed mmap or KV-pool block) on the session
 * backend with a buffer aligned for its element loads (the CUDA kernels read 16-bit grads as 32-bit words
 * and the step state as f64). */
static bool rt_og_on_backend(const RtState *st, const RtSlot *s) {
    if (!s || s->is_mmap || s->is_kv_pool || s->is_cuda != st->is_cuda) return false;
    uintptr_t a = s->is_cuda ? (uintptr_t)s->dev_ptr : (uintptr_t)s->host_ptr;
    uintptr_t align = s->dtype == DT_F64 ? 8u : 4u;
    if (!a) return !s->is_cuda && s->nbytes == 0;
    return (a & (align - 1u)) == 0;
}

/* A finiteness flag: i32 / u32 with at least one element. */
static bool rt_og_flag_ok(const RtState *st, const RtSlot *f) {
    return rt_og_on_backend(st, f) && (f->dtype == DT_I32 || f->dtype == DT_U32) && f->numel >= 1;
}

/* Gradient dtype code: 0 f32, 1 bf16, 2 f16, -1 unsupported. */
static int rt_og_grad_kind(RtDtype dt) {
    return dt == DT_F32 ? 0 : dt == DT_BF16 ? 1 : dt == DT_F16 ? 2 : -1;
}

/* True when v is finite after the f32 narrowing the kernels apply (and > 0 when positive is set). */
static bool rt_og_f32_ok(double v, bool positive) {
    float f = (float)v;
    return isfinite(v) && isfinite(f) && (!positive || f > 0.0f);
}

/* Literal AdamW hyperparameters are finite with betas in [0, 1), eps > 0 and lr, wd >= 0, all checked after
 * the f32 narrowing too (eps must not underflow to 0, lr / wd / the decay factor must not overflow). */
static bool rt_og_adam_cfg_ok(const RtOgCfg *c) {
    return rt_og_f32_ok(c->lr, false) && c->lr >= 0.0 && c->beta1 >= 0.0 && c->beta1 < 1.0 && c->beta2 >= 0.0 &&
           c->beta2 < 1.0 && rt_og_f32_ok(c->beta1, false) && rt_og_f32_ok(c->beta2, false) &&
           rt_og_f32_ok(c->eps, true) && rt_og_f32_ok(c->wd, false) && c->wd >= 0.0 &&
           rt_og_f32_ok(1.0 - c->lr * c->wd, false) &&
           (!c->has_inv_lit || (isfinite(c->inv_lit) && c->inv_lit > 0.0f));
}

/* Literal step-state / inv-scale operands: an f64[3] state and an f32[1] inverse scale. */
static bool rt_og_aux_ok(const RtState *st, const RtSlot *state, const RtSlot *inv) {
    return (!state || (rt_og_on_backend(st, state) && state->dtype == DT_F64 && state->numel >= 3)) &&
           (!inv || (rt_og_on_backend(st, inv) && inv->dtype == DT_F32 && inv->numel >= 1));
}

/* Allocates the i32[1] verdict register (none when out_h is NULL). */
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

/* Element 0 of a host flag. */
static uint32_t rt_og_host_flag(const RtSlot *f) {
    return ((const uint32_t *)f->host_ptr)[0];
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

/* Grid of a grid-stride kernel covering `work` items with RT_OG_THREADS threads per block. */
static unsigned rt_og_grid(uint64_t work, uint64_t per_block) {
    uint64_t b = (work + per_block - 1) / per_block;
    if (b < 1) b = 1;
    return b > RT_OG_MAX_BLOCKS ? RT_OG_MAX_BLOCKS : (unsigned)b;
}

/* ------------------------------------------------------------------------- */
/* GRAD_FINITE_INIT / GRAD_FINITE_CHECK                                      */
/* ------------------------------------------------------------------------- */

/* Resets the flag to 0 (verdict register 0). */
static bool rt_og_finite_init(RtState *st, RtSlot *flag, uint64_t *out_h, char *errcode, char *errbuf, size_t errsz) {
    RtOgCtx *cx = rt_og_ready(st, errcode, errbuf, errsz);
    if (!cx) return false;
    if (!rt_og_flag_ok(st, flag))
        return rt_og_err(errcode, errbuf, errsz, "BAD_DTYPE", "GRAD_FINITE_INIT flag must be a resident i32/u32 tensor");
    RtSlot *out = NULL;
    if (!rt_og_alloc_out(st, out_h, &out, errcode, errbuf, errsz)) return false;
    bool dry = st->is_cuda && st->plan_warmup_dry;
    bool ok = rt_og_set_out(st, out, 0u);
    if (ok && !dry) {
        if (st->is_cuda) ok = st->cu.cuMemsetD32Async(flag->dev_ptr, 0u, 1, st->cu.stream) == CUDA_SUCCESS;
        else ((uint32_t *)flag->host_ptr)[0] = 0u;
    }
    if (!ok) {
        rt_og_drop_out(st, out_h);
        return rt_og_err(errcode, errbuf, errsz, "ERR_CUDA", "GRAD_FINITE_INIT memset failed");
    }
    if (dry) cx->n_dry++;
    else cx->n_init++;
    return true;
}

/* CPU finiteness scan on the raw bits (exponent all ones = NaN or +-Inf). */
static bool rt_og_cpu_nonfinite(const RtSlot *g) {
    if (g->dtype == DT_F32) {
        const uint32_t *w = (const uint32_t *)g->host_ptr;
        for (int64_t i = 0; i < g->numel; ++i)
            if ((w[i] & 0x7f800000u) == 0x7f800000u) return true;
        return false;
    }
    uint16_t mask = g->dtype == DT_BF16 ? 0x7f80u : 0x7c00u;
    const uint16_t *h = (const uint16_t *)g->host_ptr;
    for (int64_t i = 0; i < g->numel; ++i)
        if ((h[i] & mask) == mask) return true;
    return false;
}

/* Launches the CUDA finiteness kernel over grad's 32-bit words (16-bit dtypes: an odd tail half). */
static bool rt_og_cuda_check(RtState *st, RtOgCtx *cx, const RtSlot *g, int kind, RtSlot *flag,
                             char *errcode, char *errbuf, size_t errsz) {
    uint64_t n = (uint64_t)g->numel;
    uint64_t nw = kind == 0 ? n : n / 2;
    uint32_t odd = kind != 0 && (n & 1u) ? 1u : 0u;
    uint64_t nw4 = (g->dev_ptr & 15u) == 0 ? nw / 4 : 0;
    uint32_t mlo = kind == 0 ? 0x7f800000u : kind == 1 ? 0x7f80u : 0x7c00u;
    uint32_t mhi = kind == 0 ? 0x7f800000u : kind == 1 ? 0x7f800000u : 0x7c000000u;
    CUdeviceptr src = g->dev_ptr, fp = flag->dev_ptr;
    void *params[7] = {&src, &nw, &nw4, &mlo, &mhi, &odd, &fp};
    unsigned gx = rt_og_grid(nw4 ? nw4 : nw, RT_OG_THREADS);
    return rt_og_launch(st, cx->fn_check, gx, RT_OG_THREADS, params, "GRAD_FINITE_CHECK", errcode, errbuf, errsz);
}

/* flag |= any non-finite element of grad; the verdict register is the flag after the check. */
static bool rt_og_finite_check(RtState *st, RtSlot *grad, RtSlot *flag, uint64_t *out_h,
                               char *errcode, char *errbuf, size_t errsz) {
    RtOgCtx *cx = rt_og_ready(st, errcode, errbuf, errsz);
    if (!cx) return false;
    int kind = grad ? rt_og_grad_kind(grad->dtype) : -1;
    if (!rt_og_flag_ok(st, flag) || kind < 0 || !rt_og_on_backend(st, grad))
        return rt_og_err(errcode, errbuf, errsz, "BAD_DTYPE",
                         "GRAD_FINITE_CHECK needs an f32/bf16/f16 grad and an i32/u32 flag on the session backend");
    if (rt_og_overlap(grad, flag)) return rt_og_err(errcode, errbuf, errsz, "BAD_ARG", "GRAD_FINITE_CHECK grad aliases its flag");
    RtSlot *out = NULL;
    if (!rt_og_alloc_out(st, out_h, &out, errcode, errbuf, errsz)) return false;
    bool dry = st->is_cuda && st->plan_warmup_dry, ok = true;
    if (!st->is_cuda) {
        if (rt_og_cpu_nonfinite(grad)) ((uint32_t *)flag->host_ptr)[0] = 1u;
        ok = rt_og_set_out(st, out, rt_og_host_flag(flag));
    } else if (dry) {
        ok = rt_og_set_out(st, out, 0u);
    } else {
        ok = (grad->numel == 0 || rt_og_cuda_check(st, cx, grad, kind, flag, errcode, errbuf, errsz)) &&
             (!out || st->cu.cuMemcpyDtoDAsync_v2(out->dev_ptr, flag->dev_ptr, 4, st->cu.stream) == CUDA_SUCCESS);
    }
    if (!ok) {
        rt_og_drop_out(st, out_h);
        if (!errcode || !errcode[0]) rt_og_err(errcode, errbuf, errsz, "ERR_CUDA", "GRAD_FINITE_CHECK enqueue failed");
        return false;
    }
    if (dry) cx->n_dry++;
    else cx->n_check++;
    return true;
}

/* ------------------------------------------------------------------------- */
/* Guarded AdamW                                                              */
/* ------------------------------------------------------------------------- */

/* Step size and sqrt(bias correction 2) from running products b1p / b2p already including this step. */
static void rt_og_bias_terms(const RtOgCfg *c, double b1p, double b2p, float *ss, float *bc2s) {
    *ss = (float)(c->lr / (1.0 - b1p));
    *bc2s = (float)sqrt(1.0 - b2p);
}

/* Static-step bias terms: b^t as t sequential products from 1.0, the exact sequence a state
 * tensor started at {0, 1, 1} accumulates over t applied steps. */
static void rt_og_bias_static(const RtOgCfg *c, float *ss, float *bc2s) {
    double b1p = 1.0, b2p = 1.0;
    for (int64_t t = 0; t < c->step; ++t) {
        b1p = b1p * c->beta1;
        b2p = b2p * c->beta2;
    }
    rt_og_bias_terms(c, b1p, b2p, ss, bc2s);
}

/* Widens gradient element i of an f32 / bf16 / f16 host buffer. */
static inline float rt_og_widen(const RtSlot *g, int64_t i) {
    if (g->dtype == DT_BF16) return rt_bf16_to_f32(((const uint16_t *)g->host_ptr)[i]);
    if (g->dtype == DT_F16) return rt_f16_to_f32(((const uint16_t *)g->host_ptr)[i]);
    return ((const float *)g->host_ptr)[i];
}

/* CPU AdamW element loop: one rounding per operation in the CUDA kernel's order. */
static void rt_og_cpu_adamw(const RtOgAdamArgs *a, const RtOgCfg *c, float ss, float bc2s, bool use_inv, float inv) {
    float *P = (float *)a->p->host_ptr, *M = (float *)a->m->host_ptr, *V = (float *)a->v->host_ptr;
    const float b1 = (float)c->beta1, omb1 = (float)(1.0 - c->beta1);
    const float b2 = (float)c->beta2, omb2 = (float)(1.0 - c->beta2);
    const float eps = (float)c->eps, decay = (float)(1.0 - c->lr * c->wd);
    const bool has_wd = c->wd != 0.0;
    for (int64_t i = 0; i < a->p->numel; ++i) {
        float g = rt_og_widen(a->g, i);
        if (use_inv) g = g * inv;
        float p = P[i];
        if (has_wd) p = p * decay;
        float t1 = b1 * M[i], t2 = omb1 * g;
        float m = t1 + t2;
        float gg = g * g, t3 = b2 * V[i], t4 = omb2 * gg;
        float v = t3 + t4;
        float d = sqrtf(v) / bc2s;
        d = d + eps;
        float u = m / d;
        float su = ss * u;
        P[i] = p - su;
        M[i] = m;
        V[i] = v;
    }
}

/* Validates the AdamW operands: f32 param / moments of one size, a matching grad, no aliasing. */
static bool rt_og_adamw_args_ok(const RtState *st, const RtOgAdamArgs *a, char *errcode, char *errbuf, size_t errsz) {
    if (!a->p || !a->g || !a->m || !a->v || !rt_og_flag_ok(st, a->flag) || !rt_og_on_backend(st, a->p) ||
        !rt_og_on_backend(st, a->g) || !rt_og_on_backend(st, a->m) || !rt_og_on_backend(st, a->v) ||
        a->p->dtype != DT_F32 || a->m->dtype != DT_F32 || a->v->dtype != DT_F32 || rt_og_grad_kind(a->g->dtype) < 0 ||
        !rt_og_aux_ok(st, a->state, a->inv))
        return rt_og_err(errcode, errbuf, errsz, "BAD_DTYPE",
                         "ADAMW_STEP_GUARDED needs f32 param/m/v, an f32/bf16/f16 grad, an i32/u32 flag, "
                         "an f64[3] step state and an f32[1] inv_scale on the session backend");
    int64_t n = a->p->numel;
    if (a->g->numel != n || a->m->numel != n || a->v->numel != n)
        return rt_og_err(errcode, errbuf, errsz, "SHAPE_MISMATCH", "ADAMW_STEP_GUARDED param/grad/m/v sizes differ");
    const RtSlot *upd[3] = {a->p, a->m, a->v}, *rd[4] = {a->g, a->flag, a->state, a->inv};
    for (int i = 0; i < 3; ++i) {
        for (int j = i + 1; j < 3; ++j)
            if (rt_og_overlap(upd[i], upd[j]))
                return rt_og_err(errcode, errbuf, errsz, "BAD_ARG", "ADAMW_STEP_GUARDED updated tensors alias");
        for (int j = 0; j < 4; ++j)
            if (rt_og_overlap(upd[i], rd[j]))
                return rt_og_err(errcode, errbuf, errsz, "BAD_ARG", "ADAMW_STEP_GUARDED updated tensor aliases an input");
    }
    return true;
}

/* CUDA AdamW launch with literal or state-derived bias terms. */
static bool rt_og_cuda_adamw(RtState *st, RtOgCtx *cx, const RtOgAdamArgs *a, const RtOgCfg *c, RtSlot *out,
                             char *errcode, char *errbuf, size_t errsz) {
    CUdeviceptr pp = a->p->dev_ptr, pg = a->g->dev_ptr, pm = a->m->dev_ptr, pv = a->v->dev_ptr;
    CUdeviceptr pf = a->flag->dev_ptr, po = out ? out->dev_ptr : 0;
    CUdeviceptr ps = a->state ? a->state->dev_ptr : 0, pi = a->inv ? a->inv->dev_ptr : 0;
    uint64_t n = (uint64_t)a->p->numel;
    uint32_t kind = (uint32_t)rt_og_grad_kind(a->g->dtype), use_inv = (a->inv || c->has_inv_lit) ? 1u : 0u;
    uint32_t has_wd = c->wd != 0.0 ? 1u : 0u;
    float inv_lit = c->has_inv_lit ? c->inv_lit : 1.0f, ss = c->ss, bc2s = c->bc2s;
    double lr = c->lr, b1d = c->beta1, b2d = c->beta2;
    float b1 = (float)c->beta1, omb1 = (float)(1.0 - c->beta1), b2 = (float)c->beta2, omb2 = (float)(1.0 - c->beta2);
    float eps = (float)c->eps, decay = (float)(1.0 - c->lr * c->wd);
    void *params[24] = {&pp, &pg, &pm, &pv, &n, &kind, &pf, &po, &ps, &pi, &inv_lit, &use_inv, &has_wd,
                        &lr, &b1d, &b2d, &b1, &omb1, &b2, &omb2, &eps, &decay, &ss, &bc2s};
    return rt_og_launch(st, cx->fn_adamw, rt_og_grid(n, RT_OG_THREADS), RT_OG_THREADS, params, "ADAMW_STEP_GUARDED",
                        errcode, errbuf, errsz);
}

/* Fills the static-step bias terms of a validated config once (a plan op keeps them across runs). */
static void rt_og_prepare_bias(RtOgCfg *c, bool has_state) {
    if (c->bias_ready) return;
    c->ss = 0.0f;
    c->bc2s = 1.0f;
    if (!has_state) rt_og_bias_static(c, &c->ss, &c->bc2s);
    c->bias_ready = true;
}

/* True when the prepared bias terms are usable in f32: a finite step size and a finite bc2s > 0. */
static bool rt_og_bias_ok(const RtOgCfg *c) {
    return isfinite(c->ss) && isfinite(c->bc2s) && c->bc2s > 0.0f;
}

/* Guarded AdamW step: a strict no-op (every operand bit for bit unchanged) when flag != 0. */
static bool rt_og_adamw(RtState *st, const RtOgAdamArgs *a, const RtOgCfg *cfg, uint64_t *out_h,
                        char *errcode, char *errbuf, size_t errsz) {
    RtOgCtx *cx = rt_og_ready(st, errcode, errbuf, errsz);
    if (!cx) return false;
    if (!rt_og_adam_cfg_ok(cfg) || (!a->state && (cfg->step < 1 || cfg->step > RT_OG_MAX_STATIC_STEP)))
        return rt_og_err(errcode, errbuf, errsz, "BAD_ARG", "ADAMW_STEP_GUARDED bad hyperparameters or step");
    RtOgCfg local = *cfg;
    const RtOgCfg *c = &local;
    rt_og_prepare_bias(&local, a->state != NULL);
    if (!rt_og_bias_ok(c))
        return rt_og_err(errcode, errbuf, errsz, "BAD_ARG", "ADAMW_STEP_GUARDED bias-corrected step size overflows f32");
    if (!rt_og_adamw_args_ok(st, a, errcode, errbuf, errsz)) return false;
    RtSlot *out = NULL;
    if (!rt_og_alloc_out(st, out_h, &out, errcode, errbuf, errsz)) return false;
    bool dry = st->is_cuda && st->plan_warmup_dry, ok = true;
    if (!st->is_cuda) {
        uint32_t f = rt_og_host_flag(a->flag);
        (void)rt_og_set_out(st, out, f);
        if (f == 0u) {
            float ss = c->ss, bc2s = c->bc2s;
            if (a->state) {
                const double *sv = (const double *)a->state->host_ptr;
                rt_og_bias_terms(c, sv[1] * c->beta1, sv[2] * c->beta2, &ss, &bc2s);
            }
            bool use_inv = a->inv || c->has_inv_lit;
            float inv = a->inv ? ((const float *)a->inv->host_ptr)[0] : c->has_inv_lit ? c->inv_lit : 1.0f;
            rt_og_cpu_adamw(a, c, ss, bc2s, use_inv, inv);
        }
    } else if (dry) {
        ok = rt_og_set_out(st, out, 0u);
    } else {
        ok = rt_og_cuda_adamw(st, cx, a, c, out, errcode, errbuf, errsz);
    }
    if (!ok) {
        rt_og_drop_out(st, out_h);
        if (!errcode || !errcode[0]) rt_og_err(errcode, errbuf, errsz, "ERR_CUDA", "ADAMW_STEP_GUARDED enqueue failed");
        return false;
    }
    if (dry) cx->n_dry++;
    else cx->n_adamw++;
    return true;
}

/* ------------------------------------------------------------------------- */
/* Guarded rowwise Adagrad                                                    */
/* ------------------------------------------------------------------------- */

/* CPU rowwise Adagrad: lane-strided partial sums over 32 lanes, then the CUDA butterfly tree. */
static void rt_og_cpu_adagrad(const RtOgAdagradArgs *a, const RtOgCfg *c, bool use_inv, float inv) {
    float *W = (float *)a->w->host_ptr, *S = (float *)a->s->host_ptr;
    const float lr = (float)c->lr, wd = (float)c->wd, eps = (float)c->eps, df = (float)c->D;
    const bool has_wd = c->wd != 0.0;
    for (int64_t r = 0; r < c->V; ++r) {
        float lanes[32] = {0}, tmp[32];
        int64_t base = r * c->D;
        for (int64_t d = 0; d < c->D; ++d) {
            float g = rt_og_widen(a->g, base + d);
            if (use_inv) g = g * inv;
            if (has_wd) { float t = wd * W[base + d]; g = g + t; }
            float sq = g * g;
            lanes[d & 31] = lanes[d & 31] + sq;
        }
        for (int k = 16; k >= 1; k >>= 1) {
            for (int i = 0; i < 32; ++i) tmp[i] = lanes[i] + lanes[i ^ k];
            memcpy(lanes, tmp, sizeof(lanes));
        }
        float mean = lanes[0] / df;
        float s2 = S[r] + mean;
        float denom = sqrtf(s2) + eps;
        float scale = lr / denom;
        for (int64_t d = 0; d < c->D; ++d) {
            float g = rt_og_widen(a->g, base + d);
            if (use_inv) g = g * inv;
            float w = W[base + d];
            if (has_wd) { float t = wd * w; g = g + t; }
            float u = g * scale;
            W[base + d] = w - u;
        }
        S[r] = s2;
    }
}

/* Validates the Adagrad operands: f32 weight [V, D] and accumulator [V], a matching grad, no aliasing. */
static bool rt_og_adagrad_args_ok(const RtState *st, const RtOgAdagradArgs *a, const RtOgCfg *c,
                                  char *errcode, char *errbuf, size_t errsz) {
    if (!a->w || !a->g || !a->s || !rt_og_flag_ok(st, a->flag) || !rt_og_on_backend(st, a->w) ||
        !rt_og_on_backend(st, a->g) || !rt_og_on_backend(st, a->s) || a->w->dtype != DT_F32 ||
        a->s->dtype != DT_F32 || rt_og_grad_kind(a->g->dtype) < 0 || !rt_og_aux_ok(st, NULL, a->inv))
        return rt_og_err(errcode, errbuf, errsz, "BAD_DTYPE",
                         "ROWWISE_ADAGRAD_GUARDED needs f32 weight/sum, an f32/bf16/f16 grad, an i32/u32 flag "
                         "and an f32[1] inv_scale on the session backend");
    int64_t vd = 0;
    if (c->V < 0 || c->D <= 0 || c->D > INT32_MAX || __builtin_mul_overflow(c->V, c->D, &vd) || a->w->numel != vd ||
        a->g->numel != vd || a->s->numel != c->V)
        return rt_og_err(errcode, errbuf, errsz, "SHAPE_MISMATCH", "ROWWISE_ADAGRAD_GUARDED weight/grad [V, D] / sum [V] mismatch");
    const RtSlot *rd[3] = {a->g, a->flag, a->inv};
    if (rt_og_overlap(a->w, a->s)) return rt_og_err(errcode, errbuf, errsz, "BAD_ARG", "ROWWISE_ADAGRAD_GUARDED weight aliases sum");
    for (int j = 0; j < 3; ++j)
        if (rt_og_overlap(a->w, rd[j]) || rt_og_overlap(a->s, rd[j]))
            return rt_og_err(errcode, errbuf, errsz, "BAD_ARG", "ROWWISE_ADAGRAD_GUARDED updated tensor aliases an input");
    return true;
}

/* Literal Adagrad hyperparameters: lr, wd >= 0 and eps > 0, finite after the f32 narrowing too. */
static bool rt_og_adagrad_cfg_ok(const RtOgCfg *c) {
    return rt_og_f32_ok(c->lr, false) && c->lr >= 0.0 && rt_og_f32_ok(c->wd, false) && c->wd >= 0.0 &&
           rt_og_f32_ok(c->eps, true) &&
           (!c->has_inv_lit || (isfinite(c->inv_lit) && c->inv_lit > 0.0f));
}

/* CUDA Adagrad launch: one warp per row, 8 rows per 256-thread block. */
static bool rt_og_cuda_adagrad(RtState *st, RtOgCtx *cx, const RtOgAdagradArgs *a, const RtOgCfg *c, RtSlot *out,
                               char *errcode, char *errbuf, size_t errsz) {
    CUdeviceptr pw = a->w->dev_ptr, pg = a->g->dev_ptr, ps = a->s->dev_ptr, pf = a->flag->dev_ptr;
    CUdeviceptr po = out ? out->dev_ptr : 0, pi = a->inv ? a->inv->dev_ptr : 0;
    uint64_t V = (uint64_t)c->V, D = (uint64_t)c->D;
    uint32_t kind = (uint32_t)rt_og_grad_kind(a->g->dtype), use_inv = (a->inv || c->has_inv_lit) ? 1u : 0u;
    uint32_t has_wd = c->wd != 0.0 ? 1u : 0u;
    float inv_lit = c->has_inv_lit ? c->inv_lit : 1.0f, lr = (float)c->lr, wd = (float)c->wd, eps = (float)c->eps;
    float df = (float)c->D;
    void *params[16] = {&pw, &pg, &ps, &V, &D, &kind, &pf, &po, &pi, &inv_lit, &use_inv, &has_wd, &lr, &wd, &eps, &df};
    return rt_og_launch(st, cx->fn_adagrad, rt_og_grid(V, RT_OG_THREADS / 32u), RT_OG_THREADS, params,
                        "ROWWISE_ADAGRAD_GUARDED", errcode, errbuf, errsz);
}

/* Guarded rowwise Adagrad: sum[v] += mean_d(g_eff^2), w -= lr * g_eff / (sqrt(sum) + eps); no-op on flag != 0. */
static bool rt_og_adagrad(RtState *st, const RtOgAdagradArgs *a, const RtOgCfg *c, uint64_t *out_h,
                          char *errcode, char *errbuf, size_t errsz) {
    RtOgCtx *cx = rt_og_ready(st, errcode, errbuf, errsz);
    if (!cx) return false;
    if (!rt_og_adagrad_cfg_ok(c)) return rt_og_err(errcode, errbuf, errsz, "BAD_ARG", "ROWWISE_ADAGRAD_GUARDED bad hyperparameters");
    if (!rt_og_adagrad_args_ok(st, a, c, errcode, errbuf, errsz)) return false;
    RtSlot *out = NULL;
    if (!rt_og_alloc_out(st, out_h, &out, errcode, errbuf, errsz)) return false;
    bool dry = st->is_cuda && st->plan_warmup_dry, ok = true;
    if (!st->is_cuda) {
        uint32_t f = rt_og_host_flag(a->flag);
        (void)rt_og_set_out(st, out, f);
        bool use_inv = a->inv || c->has_inv_lit;
        float inv = a->inv ? ((const float *)a->inv->host_ptr)[0] : c->has_inv_lit ? c->inv_lit : 1.0f;
        if (f == 0u) rt_og_cpu_adagrad(a, c, use_inv, inv);
    } else if (dry) {
        ok = rt_og_set_out(st, out, 0u);
    } else {
        ok = rt_og_cuda_adagrad(st, cx, a, c, out, errcode, errbuf, errsz);
    }
    if (!ok) {
        rt_og_drop_out(st, out_h);
        if (!errcode || !errcode[0]) rt_og_err(errcode, errbuf, errsz, "ERR_CUDA", "ROWWISE_ADAGRAD_GUARDED enqueue failed");
        return false;
    }
    if (dry) cx->n_dry++;
    else cx->n_adagrad++;
    return true;
}

/* ------------------------------------------------------------------------- */
/* Step-state advance and inverse-scale set                                   */
/* ------------------------------------------------------------------------- */

/* state = {t + 1, b1^t * b1, b2^t * b2} when flag == 0 (applied step); unchanged otherwise. */
static bool rt_og_step_advance(RtState *st, RtSlot *flag, RtSlot *state, double b1, double b2, uint64_t *out_h,
                               char *errcode, char *errbuf, size_t errsz) {
    RtOgCtx *cx = rt_og_ready(st, errcode, errbuf, errsz);
    if (!cx) return false;
    if (!rt_og_flag_ok(st, flag) || !state || !rt_og_aux_ok(st, state, NULL))
        return rt_og_err(errcode, errbuf, errsz, "BAD_DTYPE", "GRAD_GUARD_STEP_ADVANCE needs an i32/u32 flag and an f64[3] state");
    if (!(b1 >= 0.0 && b1 < 1.0 && b2 >= 0.0 && b2 < 1.0) || rt_og_overlap(flag, state))
        return rt_og_err(errcode, errbuf, errsz, "BAD_ARG", "GRAD_GUARD_STEP_ADVANCE bad betas or aliasing flag/state");
    RtSlot *out = NULL;
    if (!rt_og_alloc_out(st, out_h, &out, errcode, errbuf, errsz)) return false;
    bool dry = st->is_cuda && st->plan_warmup_dry, ok = true;
    if (!st->is_cuda) {
        uint32_t f = rt_og_host_flag(flag);
        (void)rt_og_set_out(st, out, f);
        if (f == 0u) {
            double *sv = (double *)state->host_ptr;
            sv[0] = sv[0] + 1.0;
            sv[1] = sv[1] * b1;
            sv[2] = sv[2] * b2;
        }
    } else if (dry) {
        ok = rt_og_set_out(st, out, 0u);
    } else {
        CUdeviceptr pf = flag->dev_ptr, ps = state->dev_ptr, po = out ? out->dev_ptr : 0;
        void *params[5] = {&pf, &ps, &po, &b1, &b2};
        ok = rt_og_launch(st, cx->fn_advance, 1u, 1u, params, "GRAD_GUARD_STEP_ADVANCE", errcode, errbuf, errsz);
    }
    if (!ok) {
        rt_og_drop_out(st, out_h);
        if (!errcode || !errcode[0]) rt_og_err(errcode, errbuf, errsz, "ERR_CUDA", "GRAD_GUARD_STEP_ADVANCE enqueue failed");
        return false;
    }
    if (dry) cx->n_dry++;
    else cx->n_advance++;
    return true;
}

/* Sets a resident f32[1] inverse scale without a host join (stream-ordered memset on CUDA). */
static bool rt_og_scale_set(RtState *st, RtSlot *inv, double value, char *errcode, char *errbuf, size_t errsz) {
    RtOgCtx *cx = rt_og_ready(st, errcode, errbuf, errsz);
    if (!cx) return false;
    float f = (float)value;
    if (!inv || !rt_og_aux_ok(st, NULL, inv) || !isfinite(f) || !(f > 0.0f))
        return rt_og_err(errcode, errbuf, errsz, "BAD_ARG", "GRAD_GUARD_SCALE_SET needs an f32 tensor and a finite value > 0");
    if (!st->is_cuda) {
        ((float *)inv->host_ptr)[0] = f;
    } else {
        uint32_t bits;
        memcpy(&bits, &f, sizeof(bits));
        if (st->cu.cuMemsetD32Async(inv->dev_ptr, bits, 1, st->cu.stream) != CUDA_SUCCESS)
            return rt_og_err(errcode, errbuf, errsz, "ERR_CUDA", "GRAD_GUARD_SCALE_SET memset failed");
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
        return cx->ring ? true : rt_og_err(errcode, errbuf, errsz, "ERR_OOM", "poll ring allocation failed");
    }
    if (!cx->host_alloc) {
        rt_cuda_load_opt_sym(st->cu.dl_handle, "cuMemHostAlloc", &cx->host_alloc);
        rt_cuda_load_opt_sym(st->cu.dl_handle, "cuMemFreeHost", &cx->host_free);
        rt_cuda_load_opt_sym(st->cu.dl_handle, "cuEventQuery", &cx->ev_query);
    }
    if (!cx->host_alloc || !cx->host_free || !cx->ev_query || !st->cu.cuMemcpyDtoHAsync_v2)
        return rt_og_err(errcode, errbuf, errsz, "ERR_UNSUPPORTED", "driver lacks cuMemHostAlloc / cuEventQuery");
    for (int i = 0; i < RT_OG_RING; ++i) {
        if (st->cu.cuEventCreate(&cx->ev[i], 0x2u /* CU_EVENT_DISABLE_TIMING */) != CUDA_SUCCESS) {
            for (int j = 0; j < i; ++j) (void)st->cu.cuEventDestroy_v2(cx->ev[j]);
            memset(cx->ev, 0, sizeof(cx->ev));
            return rt_og_err(errcode, errbuf, errsz, "ERR_CUDA", "poll event creation failed");
        }
    }
    void *p = NULL;
    if (cx->host_alloc(&p, RT_OG_RING * sizeof(uint32_t), 0u) != CUDA_SUCCESS || !p) {
        for (int j = 0; j < RT_OG_RING; ++j) (void)st->cu.cuEventDestroy_v2(cx->ev[j]);
        memset(cx->ev, 0, sizeof(cx->ev));
        return rt_og_err(errcode, errbuf, errsz, "ERR_OOM", "pinned poll ring allocation failed");
    }
    memset(p, 0, RT_OG_RING * sizeof(uint32_t));
    cx->ring = (uint32_t *)p;
    cx->ring_pinned = true;
    return true;
}

/* Verdict of a ticket without blocking: 0 / 1 ready, 2 pending, 3 expired or unknown, -1 driver error. */
static int rt_og_poll_state(RtState *st, RtOgCtx *cx, uint64_t ticket, bool wait) {
    if (ticket == 0 || ticket > cx->next_ticket || !cx->ring) return 3;
    unsigned e = (unsigned)(ticket % RT_OG_RING);
    if (cx->ticket_of[e] != ticket) return 3;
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
    return s == 0 ? "0" : s == 1 ? "1" : s == 2 ? "pending" : s == 3 ? "expired" : "error";
}

/* Queues the D2H copy of flag[0] into the next ring slot plus its event; returns the new ticket. */
static bool rt_og_poll_async(RtState *st, RtSlot *flag, uint64_t *ticket, char *errcode, char *errbuf, size_t errsz) {
    RtOgCtx *cx = rt_og_ready(st, errcode, errbuf, errsz);
    if (!cx) return false;
    if (!rt_og_flag_ok(st, flag)) return rt_og_err(errcode, errbuf, errsz, "BAD_DTYPE", "GRAD_FINITE_POLL_ASYNC flag must be i32/u32");
    if (st->is_cuda && st->cu.is_capturing)
        return rt_og_err(errcode, errbuf, errsz, "ERR_INVALID_ARG", "GRAD_FINITE_POLL_ASYNC is not allowed during capture");
    if (!rt_og_ring_ready(st, cx, errcode, errbuf, errsz)) return false;
    uint64_t t = cx->next_ticket + 1;
    unsigned e = (unsigned)(t % RT_OG_RING);
    if (st->is_cuda) {
        if (st->cu.cuMemcpyDtoHAsync_v2(&cx->ring[e], flag->dev_ptr, 4, st->cu.stream) != CUDA_SUCCESS ||
            st->cu.cuEventRecord(cx->ev[e], st->cu.stream) != CUDA_SUCCESS) {
            st->poisoned = true;
            return rt_og_err(errcode, errbuf, errsz, "ERR_CUDA", "GRAD_FINITE_POLL_ASYNC enqueue failed");
        }
    } else {
        cx->ring[e] = rt_og_host_flag(flag);
    }
    cx->ticket_of[e] = t;
    cx->next_ticket = t;
    cx->n_polls++;
    *ticket = t;
    return true;
}

/* ------------------------------------------------------------------------- */
/* Token parsing shared by the top-level verbs and the plan parser            */
/* ------------------------------------------------------------------------- */

/* True for an r: / p: / h: operand reference token. */
static bool rt_og_is_ref_tok(const char *t) {
    return t && (t[0] == 'r' || t[0] == 'p' || t[0] == 'h') && t[1] == ':';
}

/* Parses an f64 literal (decimal or 0x hex bits). */
static bool rt_og_f64(const char *tok, double *out) {
    AlienArg a;
    if (!rt_parse_scalar_val(DT_F64, tok, &a)) return false;
    *out = a.val.f64;
    return true;
}

/* Parses "lr b1 b2 eps wd" into c. */
static bool rt_og_parse_adam_scalars(char **t, RtOgCfg *c) {
    return rt_og_f64(t[0], &c->lr) && rt_og_f64(t[1], &c->beta1) && rt_og_f64(t[2], &c->beta2) &&
           rt_og_f64(t[3], &c->eps) && rt_og_f64(t[4], &c->wd);
}

/* Parses "V D lr wd eps" into c. */
static bool rt_og_parse_adagrad_scalars(char **t, RtOgCfg *c) {
    return rt_parse_i64(t[0], &c->V) && rt_parse_i64(t[1], &c->D) && rt_og_f64(t[2], &c->lr) &&
           rt_og_f64(t[3], &c->wd) && rt_og_f64(t[4], &c->eps);
}

/* Parses a literal inverse scale (a ref token is the caller's job). */
static bool rt_og_parse_inv_lit(const char *t, RtOgCfg *c) {
    double v = 0.0;
    if (!rt_og_f64(t, &v)) return false;
    c->has_inv_lit = true;
    c->inv_lit = (float)v;
    return true;
}

/* ------------------------------------------------------------------------- */
/* Top-level verbs (rt_try_ext_dispatch)                                      */
/* ------------------------------------------------------------------------- */

/* Resolves a bare handle token (or an "h:<handle>" one when allow_h) to a live slot. */
static RtSlot *rt_og_tok_slot(RtState *st, const char *tok, bool allow_h) {
    uint64_t h = 0;
    if (allow_h && tok[0] == 'h' && tok[1] == ':') tok += 2;
    return rt_parse_u64(tok, &h) ? rt_lookup_handle(st, h) : NULL;
}

/* ADAMW_STEP_GUARDED <p> <g> <m> <v> <flag> <lr> <b1> <b2> <eps> <wd> <step|h:state> [inv|h:inv]. */
static int rt_og_verb_adamw(RtState *st, char **t, int n, char *errcode, char *errbuf, size_t errsz) {
    RtOgCfg c;
    memset(&c, 0, sizeof(c));
    RtOgAdamArgs a;
    memset(&a, 0, sizeof(a));
    if ((n != 11 && n != 12) || !rt_og_parse_adam_scalars(t + 5, &c)) {
        rt_og_err(errcode, errbuf, errsz, "ERR_PARSE",
                  "ADAMW_STEP_GUARDED expects p g m v flag lr b1 b2 eps wd step|h:state [inv_scale|h:inv]");
        return -1;
    }
    a.p = rt_og_tok_slot(st, t[0], false);
    a.g = rt_og_tok_slot(st, t[1], false);
    a.m = rt_og_tok_slot(st, t[2], false);
    a.v = rt_og_tok_slot(st, t[3], false);
    a.flag = rt_og_tok_slot(st, t[4], false);
    bool st_ref = rt_og_is_ref_tok(t[10]), inv_ref = n == 12 && rt_og_is_ref_tok(t[11]);
    if (st_ref) a.state = rt_og_tok_slot(st, t[10], true);
    if (inv_ref) a.inv = rt_og_tok_slot(st, t[11], true);
    if (!a.p || !a.g || !a.m || !a.v || !a.flag || (st_ref && !a.state) || (inv_ref && !a.inv)) {
        rt_og_err(errcode, errbuf, errsz, "ERR_STALE_HANDLE", "ADAMW_STEP_GUARDED stale handle");
        return -1;
    }
    if ((!st_ref && !rt_parse_i64(t[10], &c.step)) || (n == 12 && !inv_ref && !rt_og_parse_inv_lit(t[11], &c))) {
        rt_og_err(errcode, errbuf, errsz, "ERR_PARSE", "ADAMW_STEP_GUARDED bad step or inv_scale");
        return -1;
    }
    return rt_og_adamw(st, &a, &c, NULL, errcode, errbuf, errsz) ? 1 : -1;
}

/* ROWWISE_ADAGRAD_GUARDED <w> <g> <sum> <flag> <V> <D> <lr> <wd> <eps> [inv|h:inv]. */
static int rt_og_verb_adagrad(RtState *st, char **t, int n, char *errcode, char *errbuf, size_t errsz) {
    RtOgCfg c;
    memset(&c, 0, sizeof(c));
    RtOgAdagradArgs a;
    memset(&a, 0, sizeof(a));
    if ((n != 9 && n != 10) || !rt_og_parse_adagrad_scalars(t + 4, &c)) {
        rt_og_err(errcode, errbuf, errsz, "ERR_PARSE", "ROWWISE_ADAGRAD_GUARDED expects w g sum flag V D lr wd eps [inv_scale|h:inv]");
        return -1;
    }
    a.w = rt_og_tok_slot(st, t[0], false);
    a.g = rt_og_tok_slot(st, t[1], false);
    a.s = rt_og_tok_slot(st, t[2], false);
    a.flag = rt_og_tok_slot(st, t[3], false);
    bool inv_ref = n == 10 && rt_og_is_ref_tok(t[9]);
    if (inv_ref) a.inv = rt_og_tok_slot(st, t[9], true);
    if (!a.w || !a.g || !a.s || !a.flag || (inv_ref && !a.inv)) {
        rt_og_err(errcode, errbuf, errsz, "ERR_STALE_HANDLE", "ROWWISE_ADAGRAD_GUARDED stale handle");
        return -1;
    }
    if (n == 10 && !inv_ref && !rt_og_parse_inv_lit(t[9], &c)) {
        rt_og_err(errcode, errbuf, errsz, "ERR_PARSE", "ROWWISE_ADAGRAD_GUARDED bad inv_scale");
        return -1;
    }
    return rt_og_adagrad(st, &a, &c, NULL, errcode, errbuf, errsz) ? 1 : -1;
}

/* GRAD_FINITE_POLL_READ / _WAIT <ticket>. */
static int rt_og_verb_poll_read(RtState *st, char **t, int n, bool wait, char *payload, size_t psz,
                                char *errcode, char *errbuf, size_t errsz) {
    uint64_t ticket = 0;
    if (n != 1 || !rt_parse_u64(t[0], &ticket)) {
        rt_og_err(errcode, errbuf, errsz, "ERR_PARSE", "GRAD_FINITE_POLL_READ/WAIT expects <ticket>");
        return -1;
    }
    RtOgCtx *cx = rt_og_ready(st, errcode, errbuf, errsz);
    if (!cx) return -1;
    if (wait && st->is_cuda && st->cu.is_capturing) {
        rt_og_err(errcode, errbuf, errsz, "ERR_INVALID_ARG", "GRAD_FINITE_POLL_WAIT is not allowed during capture");
        return -1;
    }
    int s = rt_og_poll_state(st, cx, ticket, wait);
    if (s < 0) {
        rt_og_err(errcode, errbuf, errsz, "ERR_CUDA", "poll event query failed");
        return -1;
    }
    snprintf(payload, psz, "%s", rt_og_state_name(s));
    return 1;
}

/* GRAD_FINITE_POLL_ASYNC <flag>: replies "<ticket> <state of ticket-1>". */
static int rt_og_verb_poll_async(RtState *st, char **t, int n, char *payload, size_t psz,
                                 char *errcode, char *errbuf, size_t errsz) {
    RtSlot *f = n == 1 ? rt_og_tok_slot(st, t[0], false) : NULL;
    if (!f) {
        rt_og_err(errcode, errbuf, errsz, n == 1 ? "ERR_STALE_HANDLE" : "ERR_PARSE", "GRAD_FINITE_POLL_ASYNC expects <flag>");
        return -1;
    }
    uint64_t ticket = 0;
    if (!rt_og_poll_async(st, f, &ticket, errcode, errbuf, errsz)) return -1;
    RtOgCtx *cx = rt_og_ctx(st, false);
    int prev = ticket > 1 && cx ? rt_og_poll_state(st, cx, ticket - 1, false) : 3;
    if (prev < 0) {
        rt_og_err(errcode, errbuf, errsz, "ERR_CUDA", "GRAD_FINITE_POLL_ASYNC previous ticket event query failed");
        return -1;
    }
    snprintf(payload, psz, "%" PRIu64 " %s", ticket, ticket > 1 ? rt_og_state_name(prev) : "none");
    return 1;
}

/* GRAD_FINITE_INFO: guard telemetry (ops recorded or executed, dry warm-up ops, polls). */
static int rt_og_verb_info(RtState *st, char *payload, size_t psz) {
    RtOgCtx *cx = rt_og_ctx(st, false);
    RtOgCtx z;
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

/* Small verbs: INIT, CHECK, STEP_ADVANCE, SCALE_SET. 0 when verb is not one of them. */
static int rt_og_verb_small(RtState *st, const char *verb, char **t, int n, char *errcode, char *errbuf, size_t errsz) {
    if (strcmp(verb, "GRAD_FINITE_INIT") == 0) {
        RtSlot *f = n == 1 ? rt_og_tok_slot(st, t[0], false) : NULL;
        if (!f) {
            rt_og_err(errcode, errbuf, errsz, n == 1 ? "ERR_STALE_HANDLE" : "ERR_PARSE", "GRAD_FINITE_INIT expects <flag>");
            return -1;
        }
        return rt_og_finite_init(st, f, NULL, errcode, errbuf, errsz) ? 1 : -1;
    }
    if (strcmp(verb, "GRAD_FINITE_CHECK") == 0) {
        RtSlot *g = n == 2 ? rt_og_tok_slot(st, t[0], false) : NULL, *f = n == 2 ? rt_og_tok_slot(st, t[1], false) : NULL;
        if (!g || !f) {
            rt_og_err(errcode, errbuf, errsz, n == 2 ? "ERR_STALE_HANDLE" : "ERR_PARSE", "GRAD_FINITE_CHECK expects <grad> <flag>");
            return -1;
        }
        return rt_og_finite_check(st, g, f, NULL, errcode, errbuf, errsz) ? 1 : -1;
    }
    if (strcmp(verb, "GRAD_GUARD_STEP_ADVANCE") == 0) {
        double b1 = 0.0, b2 = 0.0;
        if (n != 4 || !rt_og_f64(t[2], &b1) || !rt_og_f64(t[3], &b2)) {
            rt_og_err(errcode, errbuf, errsz, "ERR_PARSE", "GRAD_GUARD_STEP_ADVANCE expects <flag> <state> <b1> <b2>");
            return -1;
        }
        RtSlot *f = rt_og_tok_slot(st, t[0], false), *s = rt_og_tok_slot(st, t[1], false);
        if (!f || !s) {
            rt_og_err(errcode, errbuf, errsz, "ERR_STALE_HANDLE", "GRAD_GUARD_STEP_ADVANCE stale handle");
            return -1;
        }
        return rt_og_step_advance(st, f, s, b1, b2, NULL, errcode, errbuf, errsz) ? 1 : -1;
    }
    if (strcmp(verb, "GRAD_GUARD_SCALE_SET") == 0) {
        double v = 0.0;
        if (n != 2 || !rt_og_f64(t[1], &v)) {
            rt_og_err(errcode, errbuf, errsz, "ERR_PARSE", "GRAD_GUARD_SCALE_SET expects <inv_scale> <value>");
            return -1;
        }
        RtSlot *s = rt_og_tok_slot(st, t[0], false);
        if (!s) {
            rt_og_err(errcode, errbuf, errsz, "ERR_STALE_HANDLE", "GRAD_GUARD_SCALE_SET stale handle");
            return -1;
        }
        return rt_og_scale_set(st, s, v, errcode, errbuf, errsz) ? 1 : -1;
    }
    return 0;
}

/* Extension dispatcher: 0 = not a guard verb, 1 = OK (payload set), -1 = error. */
static int rt_og_try_dispatch(RtState *st, const char *verb, char **toks, int ntoks, char *payload, size_t psz,
                              char *errcode, char *errbuf, size_t errsz) {
    if (strncmp(verb, "GRAD_FINITE_", 12) != 0 && strncmp(verb, "GRAD_GUARD_", 11) != 0 &&
        strcmp(verb, "ADAMW_STEP_GUARDED") != 0 && strcmp(verb, "ROWWISE_ADAGRAD_GUARDED") != 0)
        return 0;
    payload[0] = '\0';
    char **t = toks + 3;
    int n = ntoks - 3;
    if (n < 0) n = 0;
    if (strcmp(verb, "ADAMW_STEP_GUARDED") == 0) return rt_og_verb_adamw(st, t, n, errcode, errbuf, errsz);
    if (strcmp(verb, "ROWWISE_ADAGRAD_GUARDED") == 0) return rt_og_verb_adagrad(st, t, n, errcode, errbuf, errsz);
    if (strcmp(verb, "GRAD_FINITE_POLL_ASYNC") == 0) return rt_og_verb_poll_async(st, t, n, payload, psz, errcode, errbuf, errsz);
    if (strcmp(verb, "GRAD_FINITE_POLL_READ") == 0) return rt_og_verb_poll_read(st, t, n, false, payload, psz, errcode, errbuf, errsz);
    if (strcmp(verb, "GRAD_FINITE_POLL_WAIT") == 0) return rt_og_verb_poll_read(st, t, n, true, payload, psz, errcode, errbuf, errsz);
    if (strcmp(verb, "GRAD_FINITE_INFO") == 0) return rt_og_verb_info(st, payload, psz);
    int r = rt_og_verb_small(st, verb, t, n, errcode, errbuf, errsz);
    if (r != 0) return r;
    rt_og_err(errcode, errbuf, errsz, "ERR_PARSE", "unknown optim guard verb");
    return -1;
}

#if defined(__clang__)
#pragma STDC FP_CONTRACT DEFAULT
#elif defined(__GNUC__)
#pragma GCC pop_options
#endif

#endif /* ALIEN_ML_RT_CUDA_OPTIM_GUARD_H */
