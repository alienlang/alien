#ifndef ALIEN_ML_RT_CUDA_OPTIM_H
#define ALIEN_ML_RT_CUDA_OPTIM_H

#include <float.h>
#include <stddef.h>

#include "rt_common.h"
#include "rt_cuda_train_fused.h"

/* -------------------------------------------------------------------------
 * Built-in PTX 7.0 Multi-Tensor Optimizer, Global L2 Grad-Clip & GradScaler
 * Engine (sm_80 / sm_90, 0 spills, 100% stream-ordered, CUDA-Graph-capturable)
 *
 * A packed device descriptor maps every CTA to one (tensor, chunk) pair, so a
 * whole model (K tensors, any sizes, 64-bit element offsets) is updated by ONE
 * launch per op, and graph replay performs zero host allocations:
 *
 *   OPTIM_MULTI_GRAD_NORM  K grads -> f64 global sum((g * inv_scale)^2) + inf/NaN
 *                          flag; the last CTA (ticket) publishes total_norm,
 *                          found_inf and clip_coef = min(max/(norm+1e-6), 1)
 *                          into the GPU-resident state and re-arms the
 *                          accumulators for the next replay.
 *   OPTIM_MULTI_ADAMW      GradScaler unscale + found_inf skip + global clip +
 *                          Adam/AdamW (+ optional fused zero-grad) for all K
 *                          tensors; the last CTA advances the GPU-resident step /
 *                          bias-correction powers and runs the GradScaler
 *                          growth/backoff update (torch._amp_update_scale_).
 *                          AMP lists update f32 master weights and write the RNE
 *                          bf16 model copy in the same pass (bf16 grads).
 *   OPTIM_MULTI_SGD        Same fusion for SGD + momentum/dampening/nesterov/wd.
 *   OPTIM_MULTI_ZERO       Zeros all K grad buffers (f32 or bf16) in one launch.
 *   OPTIM_PACK_LIST        Packs host handle tuples into the reusable descriptor.
 *
 * Element arithmetic mirrors PyTorch 2.x foreach AdamW / SGD / clip_grad_norm_ /
 * GradScaler rounding step by step (explicit .rn mul/add/div/sqrt, fma exactly
 * where nvcc contracts ATen's a + b * c, clip_coef = reciprocal(norm + 1e-6) *
 * max_norm like Tensor.__rtruediv__), with host-precision (f64) bias correction
 * like PyTorch's default capturable=False path. Betas must stay constant over a
 * run (bias-correction powers are carried as running products in the state).
 * The global norm is bit-deterministic (fixed-order per-CTA partials).
 *
 * CUDA_ADAMW_FUSED_STEP uses OPTIM_MULTI_ADAMW's operands and always applies
 * decoupled weight decay. CUDA_CLIP_GRAD_NORM_FUSED uses OPTIM_MULTI_GRAD_NORM's
 * operands. It stages the clip coefficient without rewriting gradients: pass
 * USE_NORM (flag 1) to the AdamW step to apply it and honor nonfinite skipping.
 *
 * Step-order contract (host-enforced per state for USE_NORM launches): per step,
 * run GRAD_NORM over every list (all but the last with NO_FINALIZE), then the
 * optimizer over every list (all but the last with NO_ADVANCE). USE_SCALER and
 * SCALER_UPDATE require USE_NORM (GRAD_NORM is the inf/NaN detector).
 *
 * Descriptor layout (private device allocation owned by the list, never a slot
 * handle; u64 words):
 *   [0..7]   header: magic|kind<<32, n_tensors, n_blocks, chunk, stride=8, 64, blk_off, 0
 *   [8..]    tensor table, 64 B per tensor: numel, ptr0..ptr4, wd(f64 bits, <0 = default), 0
 *            (+ one all-zero dummy entry so an empty list still launches one CTA)
 *   [blk..]  block table, one u64 per CTA: (tensor_idx << 32) | chunk_idx
 *   [part..] one f64 grad-norm partial per CTA (device scratch, not uploaded)
 * A descriptor released while a live CUDA Graph captured it is parked until
 * that graph is freed, so replays never read recycled VRAM.
 *
 * GPU-resident state (one f32 CUDA slot of 64 lanes = 256 B, byte offsets):
 *    0 f64 acc_sq        8 u32 acc_inf      12 u32 norm_ticket
 *   16 f32 total_norm   20 f32 found_inf    24 f32 clip_coef    28 u32 opt_ticket
 *   32 f64 beta1_pow    40 f64 beta2_pow    48 f32 step         52 f32 scale
 *   56 u32 growth_tracker   60 u32 growth_interval   64 f64 growth_factor
 *   72 f32 norm_sq      76 u32 skipped_steps        80 f64 backoff_factor
 *   88 f64 lr (used with the LR_FROM_STATE flag)
 * ------------------------------------------------------------------------- */

#define RT_OPTIM_MAX_LISTS 256
#define RT_OPTIM_MAX_STATES 64
#define RT_OPTIM_MAX_TENSORS 65536
#define RT_OPTIM_STATE_LANES 64
#define RT_OPTIM_THREADS 256u
#define RT_OPTIM_MAGIC 0x4F50544DULL

enum { RT_OPTIM_KIND_G = 1, RT_OPTIM_KIND_ADAM = 2, RT_OPTIM_KIND_AMP = 3, RT_OPTIM_KIND_SGD = 4 };

/* Optimizer launch flags (OPTIM_MULTI_ADAMW / OPTIM_MULTI_SGD). */
/* USE_NORM skips the whole step (no param/moment update, step not advanced,
 * skipped_steps++) whenever GRAD_NORM saw an inf/NaN grad, i.e. GradScaler.step
 * semantics, even when the scaler itself is not used. */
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

/* ---- shared PTX fragments (fixed register conventions, see each kernel) ---- */

/* Decodes this CTA's (tensor, chunk): %rd6 = tensor entry, %rd8 = numel,
 * %rd11 = chunk start, %rd12 = chunk end, %rd13 = first element of this
 * thread (start + tid * 4), %r3 = ctaid, %r4 = tid. */
#define OPT_PTX_DECODE \
    "  ld.param.u64 %rd0, [p_blk]; ld.param.u64 %rd1, [p_tens]; ld.param.u64 %rd2, [p_chunk];\n" \
    "  mov.u32 %r3, %ctaid.x; mov.u32 %r4, %tid.x;\n" \
    "  mul.wide.u32 %rd4, %r3, 8; add.u64 %rd4, %rd0, %rd4; ld.global.nc.u64 %rd5, [%rd4];\n" \
    "  shr.u64 %rd6, %rd5, 32; and.b64 %rd7, %rd5, 0x00000000FFFFFFFF;\n" \
    "  shl.b64 %rd6, %rd6, 6; add.u64 %rd6, %rd1, %rd6;\n" \
    "  ld.global.nc.u64 %rd8, [%rd6];\n" \
    "  mul.lo.u64 %rd11, %rd7, %rd2;\n" \
    "  add.u64 %rd12, %rd11, %rd2; min.u64 %rd12, %rd12, %rd8;\n" \
    "  cvt.u64.u32 %rd13, %r4; shl.b64 %rd13, %rd13, 2; add.u64 %rd13, %rd13, %rd11;\n"

/* Loads found_inf / clip_coef (USE_NORM), inv_scale (USE_SCALER), lr
 * (LR_FROM_STATE) and the per-tensor weight decay override:
 *   %p15 found, %f1 clip_coef, %f0 inv_scale, %fd0 lr, %fd19 wd, %r23 = 0. */
#define OPT_PTX_PROLOGUE_COMMON \
    "  ld.param.u64 %rd3, [p_state]; ld.param.u32 %r0, [p_nblocks]; ld.param.u32 %r1, [p_flags];\n" \
    "  mov.u32 %r23, 0; setp.ne.u32 %p15, %r23, %r23;\n" \
    "  mov.f32 %f1, 0f3F800000; mov.f32 %f0, 0f3F800000;\n" \
    "  and.b32 %r5, %r1, 1; setp.eq.u32 %p6, %r5, 0; @%p6 bra L_PN;\n" \
    "  ld.global.f32 %f30, [%rd3+20]; setp.ne.f32 %p15, %f30, 0f00000000;\n" \
    "  ld.global.f32 %f1, [%rd3+24];\n" \
    "L_PN:\n" \
    "  and.b32 %r5, %r1, 2; setp.eq.u32 %p6, %r5, 0; @%p6 bra L_PS;\n" \
    "  ld.global.f32 %f30, [%rd3+52]; cvt.f64.f32 %fd5, %f30; rcp.rn.f64 %fd5, %fd5; cvt.rn.f32.f64 %f0, %fd5;\n" \
    "L_PS:\n" \
    "  ld.param.f64 %fd0, [p_lr];\n" \
    "  and.b32 %r5, %r1, 32; setp.eq.u32 %p6, %r5, 0; @%p6 bra L_PL;\n" \
    "  ld.global.f64 %fd0, [%rd3+88];\n" \
    "L_PL:\n" \
    "  ld.param.f64 %fd4, [p_wd];\n" \
    "  ld.global.nc.f64 %fd19, [%rd6+48]; setp.lt.f64 %p6, %fd19, 0d0000000000000000; @%p6 mov.f64 %fd19, %fd4;\n" \
    "  mov.f64 %fd12, 0d3FF0000000000000;\n" \
    "  and.b32 %r5, %r1, 8; setp.ne.u32 %p8, %r5, 0;\n"

/* Adam/AdamW constants: %f2 lerp weight (1-beta1), %f9 -(1-weight), %f3 beta2,
 * %f4 1-beta2, %f5 sqrt(bias_correction2), %f6 eps, %f7 -lr/bias_correction1,
 * %f8 decoupled factor (1-lr*wd) or coupled wd, %p3 decoupled-wd, %p4
 * coupled-wd, %p5 small lerp weight, %fd10/%fd11 next beta1^t/beta2^t. */
#define OPT_PTX_PROLOGUE_ADAM \
    "  ld.param.f64 %fd1, [p_beta1]; ld.param.f64 %fd2, [p_beta2]; ld.param.f64 %fd3, [p_eps];\n" \
    "  ld.global.f64 %fd10, [%rd3+32]; ld.global.f64 %fd11, [%rd3+40];\n" \
    "  mul.rn.f64 %fd10, %fd10, %fd1; mul.rn.f64 %fd11, %fd11, %fd2;\n" \
    "  sub.rn.f64 %fd13, %fd12, %fd10; sub.rn.f64 %fd14, %fd12, %fd11;\n" \
    "  div.rn.f64 %fd15, %fd0, %fd13; neg.f64 %fd15, %fd15; cvt.rn.f32.f64 %f7, %fd15;\n" \
    "  sqrt.rn.f64 %fd16, %fd14; cvt.rn.f32.f64 %f5, %fd16;\n" \
    "  sub.rn.f64 %fd17, %fd12, %fd1; cvt.rn.f32.f64 %f2, %fd17;\n" \
    "  cvt.rn.f32.f64 %f3, %fd2;\n" \
    "  sub.rn.f64 %fd18, %fd12, %fd2; cvt.rn.f32.f64 %f4, %fd18;\n" \
    "  cvt.rn.f32.f64 %f6, %fd3;\n" \
    "  abs.f32 %f30, %f2; setp.lt.f32 %p5, %f30, 0f3F000000;\n" \
    "  sub.rn.f32 %f31, 0f3F800000, %f2; neg.f32 %f9, %f31;\n" \
    "  setp.ne.f64 %p7, %fd19, 0d0000000000000000;\n" \
    "  and.b32 %r5, %r1, 4; setp.ne.u32 %p9, %r5, 0;\n" \
    "  and.pred %p3, %p7, %p9; not.pred %p10, %p9; and.pred %p4, %p7, %p10;\n" \
    "  mul.rn.f64 %fd20, %fd0, %fd19; sub.rn.f64 %fd20, %fd12, %fd20; cvt.rn.f32.f64 %f8, %fd20;\n" \
    "  @%p4 cvt.rn.f32.f64 %f8, %fd19;\n"

/* One Adam/AdamW element: P param, G grad, M exp_avg, V exp_avg_sq, T temp.
 * grad*inv_scale -> *clip_coef -> wd -> lerp_ -> mul_/addcmul_ -> sqrt/div/add
 * -> addcdiv_ (PyTorch foreach AdamW op order and rounding). */
#define OPT_PTX_ADAM_ELEM(P, G, M, V, T) \
    "  mul.rn.f32 " G ", " G ", %f0; mul.rn.f32 " G ", " G ", %f1;\n" \
    "  @%p3 mul.rn.f32 " P ", " P ", %f8;\n" \
    "  @%p4 fma.rn.f32 " G ", %f8, " P ", " G ";\n" \
    "  sub.rn.f32 " T ", " G ", " M ";\n" \
    "  @%p5 fma.rn.f32 " M ", %f2, " T ", " M ";\n" \
    "  @!%p5 fma.rn.f32 " M ", " T ", %f9, " G ";\n" \
    "  mul.rn.f32 " V ", " V ", %f3; mul.rn.f32 " T ", " G ", " G "; fma.rn.f32 " V ", %f4, " T ", " V ";\n" \
    "  sqrt.rn.f32 " T ", " V "; div.rn.f32 " T ", " T ", %f5; add.rn.f32 " T ", " T ", %f6;\n" \
    "  div.rn.f32 " T ", " M ", " T "; fma.rn.f32 " P ", %f7, " T ", " P ";\n"

/* One SGD element: P param, G grad, B momentum buffer (PyTorch foreach SGD:
 * wd add, buf = g on the first step else buf*mom + (1-damp)*g, nesterov). */
#define OPT_PTX_SGD_ELEM(P, G, B) \
    "  mul.rn.f32 " G ", " G ", %f0; mul.rn.f32 " G ", " G ", %f1;\n" \
    "  @%p3 fma.rn.f32 " G ", %f8, " P ", " G ";\n" \
    "  @%p7 mov.f32 " B ", " G ";\n" \
    "  @%p14 mul.rn.f32 " B ", " B ", %f2; @%p14 fma.rn.f32 " B ", %f3, " G ", " B ";\n" \
    "  @%p9 fma.rn.f32 " G ", %f2, " B ", " G ";\n" \
    "  @%p10 mov.f32 " G ", " B ";\n" \
    "  fma.rn.f32 " P ", %f4, " G ", " P ";\n"

/* Last-CTA finalize shared by ADAMW / AMP / SGD: advances step + bias powers
 * (or counts a skipped step on found_inf), runs the GradScaler update when
 * requested, then re-arms the ticket. Requires %rd3 state, %r0 nblocks, %r1
 * flags, %r4 tid, %r23 = 0, %p15 found, %fd10/%fd11 next beta powers. */
#define OPT_PTX_FINALIZE \
    "L_FIN:\n" \
    "  bar.sync 0;\n" \
    "  and.b32 %r20, %r1, 64; setp.ne.u32 %p16, %r20, 0; @%p16 bra L_RET;\n" \
    "  setp.ne.u32 %p16, %r4, 0; @%p16 bra L_RET;\n" \
    "  membar.gl;\n" \
    "  atom.global.add.u32 %r20, [%rd3+28], 1;\n" \
    "  sub.u32 %r21, %r0, 1; setp.ne.u32 %p16, %r20, %r21; @%p16 bra L_RET;\n" \
    "  membar.gl;\n" \
    "  @%p15 bra L_FIN_SKIP;\n" \
    "  st.global.f64 [%rd3+32], %fd10; st.global.f64 [%rd3+40], %fd11;\n" \
    "  ld.global.cg.f32 %f40, [%rd3+48]; add.rn.f32 %f40, %f40, 0f3F800000; st.global.f32 [%rd3+48], %f40;\n" \
    "  bra L_FIN_SC;\n" \
    "L_FIN_SKIP:\n" \
    "  ld.global.cg.u32 %r22, [%rd3+76]; add.u32 %r22, %r22, 1; st.global.u32 [%rd3+76], %r22;\n" \
    "L_FIN_SC:\n" \
    "  and.b32 %r20, %r1, 16; setp.eq.u32 %p16, %r20, 0; @%p16 bra L_FIN_DONE;\n" \
    "  ld.global.cg.f32 %f41, [%rd3+52]; cvt.f64.f32 %fd20, %f41;\n" \
    "  @!%p15 bra L_FIN_GROW;\n" \
    "  ld.global.cg.f64 %fd21, [%rd3+80]; mul.rn.f64 %fd20, %fd20, %fd21; cvt.rn.f32.f64 %f41, %fd20;\n" \
    "  st.global.f32 [%rd3+52], %f41; st.global.u32 [%rd3+56], %r23;\n" \
    "  bra L_FIN_DONE;\n" \
    "L_FIN_GROW:\n" \
    "  ld.global.cg.u32 %r22, [%rd3+56]; add.u32 %r22, %r22, 1;\n" \
    "  ld.global.cg.u32 %r21, [%rd3+60]; setp.ne.u32 %p17, %r22, %r21; @%p17 bra L_FIN_TRK;\n" \
    "  ld.global.cg.f64 %fd21, [%rd3+64]; mul.rn.f64 %fd20, %fd20, %fd21; cvt.rn.f32.f64 %f42, %fd20;\n" \
    "  abs.f32 %f40, %f42; setp.lt.f32 %p18, %f40, 0f7F800000;\n" \
    "  @%p18 st.global.f32 [%rd3+52], %f42;\n" \
    "  mov.u32 %r22, 0;\n" \
    "L_FIN_TRK:\n" \
    "  st.global.u32 [%rd3+56], %r22;\n" \
    "L_FIN_DONE:\n" \
    "  st.global.u32 [%rd3+28], %r23;\n" \
    "L_RET:\n" \
    "  ret;\n"

/* One grad-norm element (f32 value already in G): accumulates
 * (G * inv_scale)^2 in f64 and raises %r6 on inf/NaN. */
#define OPT_PTX_NORM_ELEM(G) \
    "  mul.rn.f32 %f7, " G ", %f0; cvt.f64.f32 %fd1, %f7; fma.rn.f64 %fd0, %fd1, %fd1, %fd0;\n" \
    "  abs.f32 %f8, " G "; setp.geu.f32 %p3, %f8, 0f7F800000; @%p3 mov.u32 %r6, 1;\n"

/* Deterministic f64 sum of %fd0 across the 32 lanes of a warp (fixed
 * shuffle tree); the result is valid in lane 0. Clobbers %fd1, %r7..%r10. */
#define OPT_PTX_WARP_SUM_F64 \
    "  mov.b64 {%r7, %r8}, %fd0;\n" \
    "  shfl.sync.down.b32 %r9, %r7, 16, 31, 0xffffffff; shfl.sync.down.b32 %r10, %r8, 16, 31, 0xffffffff;\n" \
    "  mov.b64 %fd1, {%r9, %r10}; add.rn.f64 %fd0, %fd0, %fd1; mov.b64 {%r7, %r8}, %fd0;\n" \
    "  shfl.sync.down.b32 %r9, %r7, 8, 31, 0xffffffff; shfl.sync.down.b32 %r10, %r8, 8, 31, 0xffffffff;\n" \
    "  mov.b64 %fd1, {%r9, %r10}; add.rn.f64 %fd0, %fd0, %fd1; mov.b64 {%r7, %r8}, %fd0;\n" \
    "  shfl.sync.down.b32 %r9, %r7, 4, 31, 0xffffffff; shfl.sync.down.b32 %r10, %r8, 4, 31, 0xffffffff;\n" \
    "  mov.b64 %fd1, {%r9, %r10}; add.rn.f64 %fd0, %fd0, %fd1; mov.b64 {%r7, %r8}, %fd0;\n" \
    "  shfl.sync.down.b32 %r9, %r7, 2, 31, 0xffffffff; shfl.sync.down.b32 %r10, %r8, 2, 31, 0xffffffff;\n" \
    "  mov.b64 %fd1, {%r9, %r10}; add.rn.f64 %fd0, %fd0, %fd1; mov.b64 {%r7, %r8}, %fd0;\n" \
    "  shfl.sync.down.b32 %r9, %r7, 1, 31, 0xffffffff; shfl.sync.down.b32 %r10, %r8, 1, 31, 0xffffffff;\n" \
    "  mov.b64 %fd1, {%r9, %r10}; add.rn.f64 %fd0, %fd0, %fd1;\n"

/* Sums the 8 per-warp partials in s_red (address %r13) in fixed order into %fd0. */
#define OPT_PTX_SMEM8_SUM_F64 \
    "  ld.shared.f64 %fd0, [%r13]; ld.shared.f64 %fd1, [%r13+8]; add.rn.f64 %fd0, %fd0, %fd1;\n" \
    "  ld.shared.f64 %fd1, [%r13+16]; add.rn.f64 %fd0, %fd0, %fd1; ld.shared.f64 %fd1, [%r13+24]; add.rn.f64 %fd0, %fd0, %fd1;\n" \
    "  ld.shared.f64 %fd1, [%r13+32]; add.rn.f64 %fd0, %fd0, %fd1; ld.shared.f64 %fd1, [%r13+40]; add.rn.f64 %fd0, %fd0, %fd1;\n" \
    "  ld.shared.f64 %fd1, [%r13+48]; add.rn.f64 %fd0, %fd0, %fd1; ld.shared.f64 %fd1, [%r13+56]; add.rn.f64 %fd0, %fd0, %fd1;\n"

/* Grad-norm kernel body after the per-thread loop. Bit-deterministic: each
 * CTA reduces in a fixed tree and stores its f64 partial into the list's
 * private partials array (p_part); the last CTA (ticket) sums all partials in
 * fixed index order, adds the list sum to state.acc_sq (stream-ordered across
 * multi-list launches), and unless NO_FINALIZE publishes total_norm /
 * found_inf / clip_coef (PyTorch rounding: reciprocal(norm + 1e-6) * max_norm,
 * clamped to 1) and re-arms acc_sq / acc_inf. Every path re-arms the ticket. */
#define OPT_PTX_NORM_REDUCE \
    "L_RED:\n" \
    OPT_PTX_WARP_SUM_F64 \
    "  and.b32 %r11, %r4, 31; shr.u32 %r12, %r4, 5;\n" \
    "  mov.u32 %r13, s_red; shl.b32 %r14, %r12, 3; add.u32 %r14, %r13, %r14;\n" \
    "  setp.eq.u32 %p5, %r11, 0; @%p5 st.shared.f64 [%r14], %fd0;\n" \
    "  setp.ne.u32 %p4, %r6, 0;\n" \
    "  bar.red.or.pred %p6, 0, %p4;\n" \
    "  setp.ne.u32 %p7, %r4, 0; @%p7 bra L_WAIT;\n" \
    OPT_PTX_SMEM8_SUM_F64 \
    "  ld.param.u64 %rd18, [p_part]; mul.wide.u32 %rd19, %r3, 8; add.u64 %rd19, %rd18, %rd19; st.global.f64 [%rd19], %fd0;\n" \
    "  mov.u32 %r15, 1; @%p6 red.global.or.b32 [%rd3+8], %r15;\n" \
    "  membar.gl;\n" \
    "  atom.global.add.u32 %r5, [%rd3+12], 1;\n" \
    "  sub.u32 %r9, %r0, 1; setp.eq.u32 %p0, %r5, %r9; selp.u32 %r10, 1, 0, %p0;\n" \
    "  st.shared.u32 [s_last], %r10;\n" \
    "L_WAIT:\n" \
    "  bar.sync 0;\n" \
    "  ld.shared.u32 %r10, [s_last]; setp.eq.u32 %p0, %r10, 0; @%p0 bra L_END;\n" \
    "  membar.gl;\n" \
    "  mov.f64 %fd0, 0d0000000000000000; ld.param.u64 %rd18, [p_part];\n" \
    "  cvt.u64.u32 %rd14, %r4; cvt.u64.u32 %rd15, %r0;\n" \
    "L_PSUM:\n" \
    "  setp.ge.u64 %p1, %rd14, %rd15; @%p1 bra L_PSUM_DONE;\n" \
    "  shl.b64 %rd16, %rd14, 3; add.u64 %rd16, %rd18, %rd16; ld.global.cg.f64 %fd1, [%rd16]; add.rn.f64 %fd0, %fd0, %fd1;\n" \
    "  add.u64 %rd14, %rd14, 256; bra L_PSUM;\n" \
    "L_PSUM_DONE:\n" \
    OPT_PTX_WARP_SUM_F64 \
    "  @%p5 st.shared.f64 [%r14], %fd0;\n" \
    "  bar.sync 0;\n" \
    "  @%p7 bra L_END;\n" \
    OPT_PTX_SMEM8_SUM_F64 \
    "  ld.global.cg.f64 %fd2, [%rd3]; add.rn.f64 %fd2, %fd2, %fd0;\n" \
    "  mov.u32 %r15, 0; st.global.u32 [%rd3+12], %r15;\n" \
    "  and.b32 %r5, %r2, 2; setp.eq.u32 %p0, %r5, 0; @%p0 bra L_PUB;\n" \
    "  st.global.f64 [%rd3], %fd2; bra L_END;\n" \
    "L_PUB:\n" \
    "  mov.u64 %rd17, 0; st.global.u64 [%rd3], %rd17;\n" \
    "  atom.global.exch.b32 %r10, [%rd3+8], %r15;\n" \
    "  sqrt.rn.f64 %fd3, %fd2; cvt.rn.f32.f64 %f9, %fd3; cvt.rn.f32.f64 %f10, %fd2;\n" \
    "  st.global.f32 [%rd3+16], %f9; st.global.f32 [%rd3+72], %f10;\n" \
    "  setp.ne.u32 %p1, %r10, 0; selp.f32 %f11, 0f3F800000, 0f00000000, %p1; st.global.f32 [%rd3+20], %f11;\n" \
    "  ld.param.f32 %f12, [p_max_norm]; mov.f32 %f13, 0f3F800000;\n" \
    "  setp.gt.f32 %p2, %f12, 0f00000000; @!%p2 bra L_STC;\n" \
    "  add.rn.f32 %f14, %f9, 0f358637BD; rcp.rn.f32 %f15, %f14; mul.rn.f32 %f15, %f15, %f12; min.f32 %f13, %f15, 0f3F800000;\n" \
    "L_STC:\n" \
    "  st.global.f32 [%rd3+24], %f13;\n" \
    "L_END:\n" \
    "  ret;\n"

#define OPT_PTX_NORM_HEAD(NAME) \
    ".visible .entry " NAME "(\n" \
    "  .param .u64 p_blk, .param .u64 p_tens, .param .u64 p_chunk, .param .u64 p_state,\n" \
    "  .param .u32 p_nblocks, .param .u32 p_gword, .param .f32 p_max_norm, .param .u32 p_flags,\n" \
    "  .param .u64 p_part\n" \
    ") {\n" \
    "  .reg .pred %p<8>; .reg .u32 %r<16>; .reg .u64 %rd<20>; .reg .f32 %f<16>; .reg .f64 %fd<4>;\n" \
    "  .reg .b16 %h<2>;\n" \
    "  .shared .align 8 .b8 s_red[64]; .shared .align 4 .u32 s_last;\n" \
    OPT_PTX_DECODE \
    "  ld.param.u64 %rd3, [p_state]; ld.param.u32 %r0, [p_nblocks]; ld.param.u32 %r1, [p_gword];\n" \
    "  ld.param.u32 %r2, [p_flags];\n" \
    "  mul.wide.u32 %rd9, %r1, 8; add.u64 %rd9, %rd6, %rd9; ld.global.nc.u64 %rd10, [%rd9];\n" \
    "  mov.f32 %f0, 0f3F800000;\n" \
    "  and.b32 %r5, %r2, 1; setp.eq.u32 %p0, %r5, 0; @%p0 bra L_NOSC;\n" \
    "  ld.global.f32 %f1, [%rd3+52]; cvt.f64.f32 %fd2, %f1; rcp.rn.f64 %fd2, %fd2; cvt.rn.f32.f64 %f0, %fd2;\n" \
    "L_NOSC:\n" \
    "  mov.f64 %fd0, 0d0000000000000000; mov.u32 %r6, 0;\n" \
    "L_LOOP:\n" \
    "  setp.ge.u64 %p1, %rd13, %rd12; @%p1 bra L_RED;\n" \
    "  add.u64 %rd14, %rd13, 4; setp.gt.u64 %p2, %rd14, %rd12; @%p2 bra L_TAIL;\n"

static const char RT_CUDA_OPTIM_PTX[] =
    ".version 7.0\n"
    ".target sm_80\n"
    ".address_size 64\n"
    /* 1. Multi-tensor global L2 grad-norm + inf/NaN detector (f32 grads) */
    OPT_PTX_NORM_HEAD("alien_optim_gnorm_f32")
    "  shl.b64 %rd15, %rd13, 2; add.u64 %rd15, %rd10, %rd15;\n"
    "  ld.global.nc.v4.f32 {%f2, %f3, %f4, %f5}, [%rd15];\n"
    OPT_PTX_NORM_ELEM("%f2") OPT_PTX_NORM_ELEM("%f3") OPT_PTX_NORM_ELEM("%f4") OPT_PTX_NORM_ELEM("%f5")
    "  add.u64 %rd13, %rd13, 1024; bra L_LOOP;\n"
    "L_TAIL:\n"
    "  shl.b64 %rd15, %rd13, 2; add.u64 %rd15, %rd10, %rd15; ld.global.nc.f32 %f2, [%rd15];\n"
    OPT_PTX_NORM_ELEM("%f2")
    "  add.u64 %rd13, %rd13, 1; setp.lt.u64 %p1, %rd13, %rd12; @%p1 bra L_TAIL;\n"
    OPT_PTX_NORM_REDUCE
    "}\n"
    /* 2. Multi-tensor global L2 grad-norm + inf/NaN detector (bf16 grads) */
    OPT_PTX_NORM_HEAD("alien_optim_gnorm_bf16")
    "  shl.b64 %rd15, %rd13, 1; add.u64 %rd15, %rd10, %rd15;\n"
    "  ld.global.nc.v2.u32 {%r7, %r8}, [%rd15];\n"
    "  shl.b32 %r9, %r7, 16; mov.b32 %f2, %r9; and.b32 %r9, %r7, 0xFFFF0000; mov.b32 %f3, %r9;\n"
    "  shl.b32 %r9, %r8, 16; mov.b32 %f4, %r9; and.b32 %r9, %r8, 0xFFFF0000; mov.b32 %f5, %r9;\n"
    OPT_PTX_NORM_ELEM("%f2") OPT_PTX_NORM_ELEM("%f3") OPT_PTX_NORM_ELEM("%f4") OPT_PTX_NORM_ELEM("%f5")
    "  add.u64 %rd13, %rd13, 1024; bra L_LOOP;\n"
    "L_TAIL:\n"
    "  shl.b64 %rd15, %rd13, 1; add.u64 %rd15, %rd10, %rd15; ld.global.nc.u16 %h0, [%rd15];\n"
    "  cvt.u32.u16 %r9, %h0; shl.b32 %r9, %r9, 16; mov.b32 %f2, %r9;\n"
    OPT_PTX_NORM_ELEM("%f2")
    "  add.u64 %rd13, %rd13, 1; setp.lt.u64 %p1, %rd13, %rd12; @%p1 bra L_TAIL;\n"
    OPT_PTX_NORM_REDUCE
    "}\n"
    /* 3. Fused multi-tensor unscale + skip + clip + Adam/AdamW (f32 params & grads) */
    ".visible .entry alien_optim_adamw_f32(\n"
    "  .param .u64 p_blk, .param .u64 p_tens, .param .u64 p_chunk, .param .u64 p_state,\n"
    "  .param .u32 p_nblocks, .param .u32 p_flags,\n"
    "  .param .f64 p_lr, .param .f64 p_beta1, .param .f64 p_beta2, .param .f64 p_eps, .param .f64 p_wd\n"
    ") {\n"
    "  .reg .pred %p<20>; .reg .u32 %r<24>; .reg .u64 %rd<32>; .reg .f32 %f<44>; .reg .f64 %fd<24>;\n"
    OPT_PTX_DECODE
    "  ld.global.nc.u64 %rd20, [%rd6+8]; ld.global.nc.u64 %rd21, [%rd6+16];\n"
    "  ld.global.nc.u64 %rd22, [%rd6+24]; ld.global.nc.u64 %rd23, [%rd6+32];\n"
    OPT_PTX_PROLOGUE_COMMON
    OPT_PTX_PROLOGUE_ADAM
    "  @%p15 bra L_SKIP;\n"
    "L_LOOP:\n"
    "  setp.ge.u64 %p11, %rd13, %rd12; @%p11 bra L_FIN;\n"
    "  add.u64 %rd14, %rd13, 4; setp.gt.u64 %p12, %rd14, %rd12; @%p12 bra L_TAIL;\n"
    "  shl.b64 %rd15, %rd13, 2;\n"
    "  add.u64 %rd24, %rd20, %rd15; add.u64 %rd25, %rd21, %rd15; add.u64 %rd26, %rd22, %rd15; add.u64 %rd27, %rd23, %rd15;\n"
    "  ld.global.v4.f32 {%f10, %f11, %f12, %f13}, [%rd24];\n"
    "  ld.global.v4.f32 {%f14, %f15, %f16, %f17}, [%rd25];\n"
    "  ld.global.v4.f32 {%f18, %f19, %f20, %f21}, [%rd26];\n"
    "  ld.global.v4.f32 {%f22, %f23, %f24, %f25}, [%rd27];\n"
    OPT_PTX_ADAM_ELEM("%f10", "%f14", "%f18", "%f22", "%f26")
    OPT_PTX_ADAM_ELEM("%f11", "%f15", "%f19", "%f23", "%f27")
    OPT_PTX_ADAM_ELEM("%f12", "%f16", "%f20", "%f24", "%f28")
    OPT_PTX_ADAM_ELEM("%f13", "%f17", "%f21", "%f25", "%f29")
    "  st.global.v4.f32 [%rd24], {%f10, %f11, %f12, %f13};\n"
    "  st.global.v4.f32 [%rd26], {%f18, %f19, %f20, %f21};\n"
    "  st.global.v4.f32 [%rd27], {%f22, %f23, %f24, %f25};\n"
    "  @%p8 st.global.v4.u32 [%rd25], {%r23, %r23, %r23, %r23};\n"
    "  add.u64 %rd13, %rd13, 1024; bra L_LOOP;\n"
    "L_TAIL:\n"
    "  shl.b64 %rd15, %rd13, 2;\n"
    "  add.u64 %rd24, %rd20, %rd15; add.u64 %rd25, %rd21, %rd15; add.u64 %rd26, %rd22, %rd15; add.u64 %rd27, %rd23, %rd15;\n"
    "  ld.global.f32 %f10, [%rd24]; ld.global.f32 %f14, [%rd25]; ld.global.f32 %f18, [%rd26]; ld.global.f32 %f22, [%rd27];\n"
    OPT_PTX_ADAM_ELEM("%f10", "%f14", "%f18", "%f22", "%f26")
    "  st.global.f32 [%rd24], %f10; st.global.f32 [%rd26], %f18; st.global.f32 [%rd27], %f22;\n"
    "  @%p8 st.global.u32 [%rd25], %r23;\n"
    "  add.u64 %rd13, %rd13, 1; setp.lt.u64 %p11, %rd13, %rd12; @%p11 bra L_TAIL;\n"
    "  bra L_FIN;\n"
    "L_SKIP:\n"
    "  @!%p8 bra L_FIN;\n"
    "L_ZL:\n"
    "  setp.ge.u64 %p11, %rd13, %rd12; @%p11 bra L_FIN;\n"
    "  add.u64 %rd14, %rd13, 4; setp.gt.u64 %p12, %rd14, %rd12; @%p12 bra L_ZT;\n"
    "  shl.b64 %rd15, %rd13, 2; add.u64 %rd25, %rd21, %rd15; st.global.v4.u32 [%rd25], {%r23, %r23, %r23, %r23};\n"
    "  add.u64 %rd13, %rd13, 1024; bra L_ZL;\n"
    "L_ZT:\n"
    "  shl.b64 %rd15, %rd13, 2; add.u64 %rd25, %rd21, %rd15; st.global.u32 [%rd25], %r23;\n"
    "  add.u64 %rd13, %rd13, 1; setp.lt.u64 %p11, %rd13, %rd12; @%p11 bra L_ZT;\n"
    OPT_PTX_FINALIZE
    "}\n"
    /* 4. Fused multi-tensor AMP AdamW: f32 master + bf16 grads -> f32 master/m/v + RNE bf16 model */
    ".visible .entry alien_optim_adamw_amp_bf16(\n"
    "  .param .u64 p_blk, .param .u64 p_tens, .param .u64 p_chunk, .param .u64 p_state,\n"
    "  .param .u32 p_nblocks, .param .u32 p_flags,\n"
    "  .param .f64 p_lr, .param .f64 p_beta1, .param .f64 p_beta2, .param .f64 p_eps, .param .f64 p_wd\n"
    ") {\n"
    "  .reg .pred %p<20>; .reg .u32 %r<24>; .reg .u64 %rd<32>; .reg .f32 %f<44>; .reg .f64 %fd<24>;\n"
    "  .reg .b16 %h<4>; .reg .b32 %bx<2>;\n"
    OPT_PTX_DECODE
    "  ld.global.nc.u64 %rd20, [%rd6+8]; ld.global.nc.u64 %rd21, [%rd6+16];\n"
    "  ld.global.nc.u64 %rd22, [%rd6+24]; ld.global.nc.u64 %rd23, [%rd6+32];\n"
    "  ld.global.nc.u64 %rd28, [%rd6+40];\n"
    OPT_PTX_PROLOGUE_COMMON
    OPT_PTX_PROLOGUE_ADAM
    "  mov.b16 %h2, 0;\n"
    "  @%p15 bra L_SKIP;\n"
    "L_LOOP:\n"
    "  setp.ge.u64 %p11, %rd13, %rd12; @%p11 bra L_FIN;\n"
    "  add.u64 %rd14, %rd13, 4; setp.gt.u64 %p12, %rd14, %rd12; @%p12 bra L_TAIL;\n"
    "  shl.b64 %rd15, %rd13, 2; shl.b64 %rd16, %rd13, 1;\n"
    "  add.u64 %rd24, %rd20, %rd15; add.u64 %rd25, %rd21, %rd16; add.u64 %rd26, %rd22, %rd15;\n"
    "  add.u64 %rd27, %rd23, %rd15; add.u64 %rd29, %rd28, %rd16;\n"
    "  ld.global.v4.f32 {%f10, %f11, %f12, %f13}, [%rd24];\n"
    "  ld.global.v2.u32 {%r6, %r7}, [%rd25];\n"
    "  ld.global.v4.f32 {%f18, %f19, %f20, %f21}, [%rd26];\n"
    "  ld.global.v4.f32 {%f22, %f23, %f24, %f25}, [%rd27];\n"
    "  shl.b32 %r8, %r6, 16; mov.b32 %f14, %r8; and.b32 %r8, %r6, 0xFFFF0000; mov.b32 %f15, %r8;\n"
    "  shl.b32 %r8, %r7, 16; mov.b32 %f16, %r8; and.b32 %r8, %r7, 0xFFFF0000; mov.b32 %f17, %r8;\n"
    OPT_PTX_ADAM_ELEM("%f10", "%f14", "%f18", "%f22", "%f26")
    OPT_PTX_ADAM_ELEM("%f11", "%f15", "%f19", "%f23", "%f27")
    OPT_PTX_ADAM_ELEM("%f12", "%f16", "%f20", "%f24", "%f28")
    OPT_PTX_ADAM_ELEM("%f13", "%f17", "%f21", "%f25", "%f29")
    "  st.global.v4.f32 [%rd24], {%f10, %f11, %f12, %f13};\n"
    "  st.global.v4.f32 [%rd26], {%f18, %f19, %f20, %f21};\n"
    "  st.global.v4.f32 [%rd27], {%f22, %f23, %f24, %f25};\n"
    "  cvt.rn.bf16x2.f32 %bx0, %f11, %f10; cvt.rn.bf16x2.f32 %bx1, %f13, %f12;\n"
    "  st.global.v2.b32 [%rd29], {%bx0, %bx1};\n"
    "  @%p8 st.global.v2.u32 [%rd25], {%r23, %r23};\n"
    "  add.u64 %rd13, %rd13, 1024; bra L_LOOP;\n"
    "L_TAIL:\n"
    "  shl.b64 %rd15, %rd13, 2; shl.b64 %rd16, %rd13, 1;\n"
    "  add.u64 %rd24, %rd20, %rd15; add.u64 %rd25, %rd21, %rd16; add.u64 %rd26, %rd22, %rd15;\n"
    "  add.u64 %rd27, %rd23, %rd15; add.u64 %rd29, %rd28, %rd16;\n"
    "  ld.global.f32 %f10, [%rd24]; ld.global.u16 %h0, [%rd25]; ld.global.f32 %f18, [%rd26]; ld.global.f32 %f22, [%rd27];\n"
    "  cvt.u32.u16 %r8, %h0; shl.b32 %r8, %r8, 16; mov.b32 %f14, %r8;\n"
    OPT_PTX_ADAM_ELEM("%f10", "%f14", "%f18", "%f22", "%f26")
    "  st.global.f32 [%rd24], %f10; st.global.f32 [%rd26], %f18; st.global.f32 [%rd27], %f22;\n"
    "  cvt.rn.bf16.f32 %h1, %f10; st.global.u16 [%rd29], %h1;\n"
    "  @%p8 st.global.u16 [%rd25], %h2;\n"
    "  add.u64 %rd13, %rd13, 1; setp.lt.u64 %p11, %rd13, %rd12; @%p11 bra L_TAIL;\n"
    "  bra L_FIN;\n"
    "L_SKIP:\n"
    "  @!%p8 bra L_FIN;\n"
    "L_ZL:\n"
    "  setp.ge.u64 %p11, %rd13, %rd12; @%p11 bra L_FIN;\n"
    "  add.u64 %rd14, %rd13, 4; setp.gt.u64 %p12, %rd14, %rd12; @%p12 bra L_ZT;\n"
    "  shl.b64 %rd16, %rd13, 1; add.u64 %rd25, %rd21, %rd16; st.global.v2.u32 [%rd25], {%r23, %r23};\n"
    "  add.u64 %rd13, %rd13, 1024; bra L_ZL;\n"
    "L_ZT:\n"
    "  shl.b64 %rd16, %rd13, 1; add.u64 %rd25, %rd21, %rd16; st.global.u16 [%rd25], %h2;\n"
    "  add.u64 %rd13, %rd13, 1; setp.lt.u64 %p11, %rd13, %rd12; @%p11 bra L_ZT;\n"
    OPT_PTX_FINALIZE
    "}\n"
    /* 5. Fused multi-tensor unscale + skip + clip + SGD (momentum / dampening / nesterov / wd) */
    ".visible .entry alien_optim_sgd_f32(\n"
    "  .param .u64 p_blk, .param .u64 p_tens, .param .u64 p_chunk, .param .u64 p_state,\n"
    "  .param .u32 p_nblocks, .param .u32 p_flags,\n"
    "  .param .f64 p_lr, .param .f64 p_mom, .param .f64 p_damp, .param .f64 p_wd\n"
    ") {\n"
    "  .reg .pred %p<20>; .reg .u32 %r<24>; .reg .u64 %rd<32>; .reg .f32 %f<44>; .reg .f64 %fd<24>;\n"
    OPT_PTX_DECODE
    "  ld.global.nc.u64 %rd20, [%rd6+8]; ld.global.nc.u64 %rd21, [%rd6+16]; ld.global.nc.u64 %rd22, [%rd6+24];\n"
    OPT_PTX_PROLOGUE_COMMON
    "  ld.param.f64 %fd1, [p_mom]; ld.param.f64 %fd2, [p_damp];\n"
    "  ld.global.f64 %fd10, [%rd3+32]; ld.global.f64 %fd11, [%rd3+40];\n"
    "  cvt.rn.f32.f64 %f2, %fd1;\n"
    "  sub.rn.f64 %fd17, %fd12, %fd2; cvt.rn.f32.f64 %f3, %fd17;\n"
    "  neg.f64 %fd15, %fd0; cvt.rn.f32.f64 %f4, %fd15;\n"
    "  cvt.rn.f32.f64 %f8, %fd19; setp.ne.f64 %p3, %fd19, 0d0000000000000000;\n"
    "  setp.ne.f64 %p4, %fd1, 0d0000000000000000;\n"
    "  ld.global.f32 %f30, [%rd3+48]; setp.eq.f32 %p5, %f30, 0f00000000;\n"
    "  and.pred %p7, %p4, %p5; not.pred %p13, %p5; and.pred %p14, %p4, %p13;\n"
    "  and.b32 %r5, %r1, 4; setp.ne.u32 %p9, %r5, 0;\n"
    "  and.pred %p9, %p4, %p9; not.pred %p13, %p9; and.pred %p10, %p4, %p13;\n"
    "  @%p15 bra L_SKIP;\n"
    "L_LOOP:\n"
    "  setp.ge.u64 %p11, %rd13, %rd12; @%p11 bra L_FIN;\n"
    "  add.u64 %rd14, %rd13, 4; setp.gt.u64 %p12, %rd14, %rd12; @%p12 bra L_TAIL;\n"
    "  shl.b64 %rd15, %rd13, 2;\n"
    "  add.u64 %rd24, %rd20, %rd15; add.u64 %rd25, %rd21, %rd15; add.u64 %rd26, %rd22, %rd15;\n"
    "  ld.global.v4.f32 {%f10, %f11, %f12, %f13}, [%rd24];\n"
    "  ld.global.v4.f32 {%f14, %f15, %f16, %f17}, [%rd25];\n"
    "  @%p14 ld.global.v4.f32 {%f18, %f19, %f20, %f21}, [%rd26];\n"
    OPT_PTX_SGD_ELEM("%f10", "%f14", "%f18")
    OPT_PTX_SGD_ELEM("%f11", "%f15", "%f19")
    OPT_PTX_SGD_ELEM("%f12", "%f16", "%f20")
    OPT_PTX_SGD_ELEM("%f13", "%f17", "%f21")
    "  st.global.v4.f32 [%rd24], {%f10, %f11, %f12, %f13};\n"
    "  @%p4 st.global.v4.f32 [%rd26], {%f18, %f19, %f20, %f21};\n"
    "  @%p8 st.global.v4.u32 [%rd25], {%r23, %r23, %r23, %r23};\n"
    "  add.u64 %rd13, %rd13, 1024; bra L_LOOP;\n"
    "L_TAIL:\n"
    "  shl.b64 %rd15, %rd13, 2;\n"
    "  add.u64 %rd24, %rd20, %rd15; add.u64 %rd25, %rd21, %rd15; add.u64 %rd26, %rd22, %rd15;\n"
    "  ld.global.f32 %f10, [%rd24]; ld.global.f32 %f14, [%rd25]; @%p14 ld.global.f32 %f18, [%rd26];\n"
    OPT_PTX_SGD_ELEM("%f10", "%f14", "%f18")
    "  st.global.f32 [%rd24], %f10; @%p4 st.global.f32 [%rd26], %f18;\n"
    "  @%p8 st.global.u32 [%rd25], %r23;\n"
    "  add.u64 %rd13, %rd13, 1; setp.lt.u64 %p11, %rd13, %rd12; @%p11 bra L_TAIL;\n"
    "  bra L_FIN;\n"
    "L_SKIP:\n"
    "  @!%p8 bra L_FIN;\n"
    "L_ZL:\n"
    "  setp.ge.u64 %p11, %rd13, %rd12; @%p11 bra L_FIN;\n"
    "  add.u64 %rd14, %rd13, 4; setp.gt.u64 %p12, %rd14, %rd12; @%p12 bra L_ZT;\n"
    "  shl.b64 %rd15, %rd13, 2; add.u64 %rd25, %rd21, %rd15; st.global.v4.u32 [%rd25], {%r23, %r23, %r23, %r23};\n"
    "  add.u64 %rd13, %rd13, 1024; bra L_ZL;\n"
    "L_ZT:\n"
    "  shl.b64 %rd15, %rd13, 2; add.u64 %rd25, %rd21, %rd15; st.global.u32 [%rd25], %r23;\n"
    "  add.u64 %rd13, %rd13, 1; setp.lt.u64 %p11, %rd13, %rd12; @%p11 bra L_ZT;\n"
    OPT_PTX_FINALIZE
    "}\n"
    /* 6. Multi-tensor zero (f32 or bf16 buffers, any pointer word of the list) */
    ".visible .entry alien_optim_zero(\n"
    "  .param .u64 p_blk, .param .u64 p_tens, .param .u64 p_chunk, .param .u32 p_word, .param .u32 p_esize\n"
    ") {\n"
    "  .reg .pred %p<4>; .reg .u32 %r<8>; .reg .u64 %rd<20>; .reg .b16 %h<2>;\n"
    OPT_PTX_DECODE
    "  ld.param.u32 %r1, [p_word]; ld.param.u32 %r2, [p_esize];\n"
    "  mul.wide.u32 %rd9, %r1, 8; add.u64 %rd9, %rd6, %rd9; ld.global.nc.u64 %rd10, [%rd9];\n"
    "  mov.u32 %r5, 0; mov.b16 %h0, 0;\n"
    "  setp.eq.u32 %p3, %r2, 2; @%p3 bra L_H;\n"
    "L_LOOP:\n"
    "  setp.ge.u64 %p1, %rd13, %rd12; @%p1 bra L_END;\n"
    "  add.u64 %rd14, %rd13, 4; setp.gt.u64 %p2, %rd14, %rd12; @%p2 bra L_TAIL;\n"
    "  shl.b64 %rd15, %rd13, 2; add.u64 %rd15, %rd10, %rd15; st.global.v4.u32 [%rd15], {%r5, %r5, %r5, %r5};\n"
    "  add.u64 %rd13, %rd13, 1024; bra L_LOOP;\n"
    "L_TAIL:\n"
    "  shl.b64 %rd15, %rd13, 2; add.u64 %rd15, %rd10, %rd15; st.global.u32 [%rd15], %r5;\n"
    "  add.u64 %rd13, %rd13, 1; setp.lt.u64 %p1, %rd13, %rd12; @%p1 bra L_TAIL;\n"
    "  bra L_END;\n"
    "L_H:\n"
    "  setp.ge.u64 %p1, %rd13, %rd12; @%p1 bra L_END;\n"
    "  add.u64 %rd14, %rd13, 4; setp.gt.u64 %p2, %rd14, %rd12; @%p2 bra L_HT;\n"
    "  shl.b64 %rd15, %rd13, 1; add.u64 %rd15, %rd10, %rd15; st.global.v2.u32 [%rd15], {%r5, %r5};\n"
    "  add.u64 %rd13, %rd13, 1024; bra L_H;\n"
    "L_HT:\n"
    "  shl.b64 %rd15, %rd13, 1; add.u64 %rd15, %rd10, %rd15; st.global.u16 [%rd15], %h0;\n"
    "  add.u64 %rd13, %rd13, 1; setp.lt.u64 %p1, %rd13, %rd12; @%p1 bra L_HT;\n"
    "L_END:\n"
    "  ret;\n"
    "}\n";

/* -------------------------------------------------------------------------
 * Host-side list registry + module loader
 * ------------------------------------------------------------------------- */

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

/* A GPU-resident state minted by OPTIM_STATE_NEW plus host-side step-order
 * bookkeeping: each finalizing GRAD_NORM opens a new norm round; a USE_NORM
 * optimizer launch must consume a fresh, fully finalized round, and the
 * advancing (non-NO_ADVANCE) launch closes it. This rejects mis-ordered
 * multi-list sequences that would read already-advanced step / scale values,
 * stale found_inf / clip_coef, or leak un-finalized norm partials. */
typedef struct {
    uint64_t h;
    uint64_t norm_round;
    uint64_t adv_round;
    bool norm_pending;   /* NO_FINALIZE partials accumulated but not yet published */
} RtOptimStateReg;

/* Descriptor released while a live CUDA Graph may still replay kernels that
 * read it: kept out of the allocator pool until all those graphs are freed. */
typedef struct {
    CUdeviceptr dev;
    size_t alloc;
    uint64_t graph_mask;
} RtOptimZombie;

typedef struct {
    RtState *st;
    RtTrainFused train;
    CUfunction fn_gnorm_f32;
    CUfunction fn_gnorm_bf16;
    CUfunction fn_adamw_f32;
    CUfunction fn_adamw_amp;
    CUfunction fn_sgd_f32;
    CUfunction fn_zero;
    RtOptimList lists[RT_OPTIM_MAX_LISTS];
    RtOptimStateReg states[RT_OPTIM_MAX_STATES];
    RtOptimZombie *zombies;
    int n_zombies;
    int cap_zombies;
} RtOptimCtx;

static void rt_optim_err(char *errcode, const char *code, char *errbuf, size_t errsz, const char *msg) {
    if (errcode) strcpy(errcode, code);
    if (errbuf && errsz > 0) snprintf(errbuf, errsz, "%s", msg);
}

/* Frees a list's host arrays and clears it (the descriptor must already be
 * released with rt_optim_release_desc). */
static void rt_optim_list_reset(RtOptimList *l) {
    free(l->handles);
    free(l->wd);
    memset(l, 0, sizeof(*l));
}

/* True iff any CUDA Graph id in mask is still live. */
static bool rt_optim_graphs_live(RtState *st, uint64_t mask) {
    for (int g = 1; g < RT_MAX_CGRAPHS && g < 64; ++g) {
        if ((mask & (1ULL << g)) && st->cgraphs[g].in_use) return true;
    }
    return false;
}

/* Returns zombie descriptors whose graphs have all been freed to the pool. */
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

/* Releases a list's private descriptor: back to the pool (after a stream sync)
 * unless a live CUDA Graph captured it, in which case it becomes a zombie that
 * is reaped once those graphs are freed (no graph replay can read reused VRAM). */
static void rt_optim_release_desc(RtState *st, RtOptimCtx *cx, RtOptimList *l) {
    if (!l->desc_dev) return;
    if (st->active_bytes >= l->desc_bytes) st->active_bytes -= l->desc_bytes;
    else st->active_bytes = 0;
    bool parked = false;
    if (rt_optim_graphs_live(st, l->graph_mask)) {
        if (cx->n_zombies == cx->cap_zombies) {
            int nc = cx->cap_zombies ? cx->cap_zombies * 2 : 16;
            RtOptimZombie *nz = (RtOptimZombie *)realloc(cx->zombies, (size_t)nc * sizeof(RtOptimZombie));
            if (nz) { cx->zombies = nz; cx->cap_zombies = nc; }
        }
        if (cx->n_zombies < cx->cap_zombies) {
            cx->zombies[cx->n_zombies].dev = l->desc_dev;
            cx->zombies[cx->n_zombies].alloc = l->desc_alloc;
            cx->zombies[cx->n_zombies].graph_mask = l->graph_mask;
            cx->n_zombies++;
            parked = true;
        }
        /* If the zombie table cannot grow, leak the (small) descriptor rather
         * than hand VRAM a live graph still reads back to the allocator. */
        if (!parked) parked = true;
    }
    if (!parked) {
        if (!st->poisoned && st->cu.stream) (void)rt_cuda_sync(st);
        rt_cuda_free_dev(st, l->desc_dev, l->desc_alloc);
    }
    l->desc_dev = 0;
    l->desc_alloc = 0;
    l->desc_bytes = 0;
    l->graph_mask = 0;
    l->packed = false;
}

/* Frees the host registry plus every private descriptor / zombie. Installed as
 * st->cu.optim_ctx_free and called by rt_cuda_shutdown after all CUDA Graph
 * execs are destroyed (memory is returned with cuMemFree directly because the
 * allocator pool may already be drained). */
static void rt_cuda_optim_ctx_free(void *p) {
    RtOptimCtx *cx = (RtOptimCtx *)p;
    if (!cx) return;
    RtState *st = cx->st;
    for (int i = 0; i < RT_OPTIM_MAX_LISTS; ++i) {
        RtOptimList *l = &cx->lists[i];
        if (l->desc_dev && st && st->cu.cuMemFree_v2) st->cu.cuMemFree_v2(l->desc_dev);
        if (l->in_use) rt_optim_list_reset(l);
    }
    for (int i = 0; i < cx->n_zombies; ++i) {
        if (cx->zombies[i].dev && st && st->cu.cuMemFree_v2) st->cu.cuMemFree_v2(cx->zombies[i].dev);
    }
    if (cx->train.mod && st && st->cu.cuModuleUnload) st->cu.cuModuleUnload(cx->train.mod);
    free(cx->zombies);
    free(cx);
}

static RtOptimCtx *rt_optim_ctx(RtState *st, char *errcode, char *errbuf, size_t errsz) {
    if (!st->is_cuda || !st->cu.loaded) {
        rt_optim_err(errcode, "ERR_NO_CUDA", errbuf, errsz, "training and optimizer verbs require the CUDA backend");
        return NULL;
    }
    if (!st->cu.optim_ctx) {
        RtOptimCtx *cx = (RtOptimCtx *)calloc(1, sizeof(RtOptimCtx));
        if (!cx) {
            rt_optim_err(errcode, "ERR_OOM", errbuf, errsz, "optim context allocation failed");
            return NULL;
        }
        cx->st = st;
        st->cu.optim_ctx = cx;
        st->cu.optim_ctx_free = rt_cuda_optim_ctx_free;
    }
    return (RtOptimCtx *)st->cu.optim_ctx;
}

static bool rt_cuda_ensure_optim_mod(RtState *st, char *errcode, char *errbuf, size_t errsz) {
    RtOptimCtx *cx = rt_optim_ctx(st, errcode, errbuf, errsz);
    if (!cx) return false;
    if (st->cu.optim_mod) return true;
    if (st->cu.is_capturing) {
        /* Module loading is not a stream op and must not run inside a capture. */
        rt_optim_err(errcode, "ERR_INVALID_ARG", errbuf, errsz,
                     "optim PTX module not loaded yet: issue an OPTIM_* setup call before CGRAPH_BEGIN");
        return false;
    }
    CUmodule mod = NULL;
    CUresult r = st->cu.cuModuleLoadDataEx(&mod, RT_CUDA_OPTIM_PTX, 0, NULL, NULL);
    if (r != CUDA_SUCCESS || !mod) {
        if (errcode) strcpy(errcode, "ERR_CUDA");
        if (errbuf && errsz > 0) snprintf(errbuf, errsz, "cuModuleLoadDataEx(optim) failed: %d", r);
        return false;
    }
    bool ok = true;
    ok = ok && st->cu.cuModuleGetFunction(&cx->fn_gnorm_f32, mod, "alien_optim_gnorm_f32") == CUDA_SUCCESS;
    ok = ok && st->cu.cuModuleGetFunction(&cx->fn_gnorm_bf16, mod, "alien_optim_gnorm_bf16") == CUDA_SUCCESS;
    ok = ok && st->cu.cuModuleGetFunction(&cx->fn_adamw_f32, mod, "alien_optim_adamw_f32") == CUDA_SUCCESS;
    ok = ok && st->cu.cuModuleGetFunction(&cx->fn_adamw_amp, mod, "alien_optim_adamw_amp_bf16") == CUDA_SUCCESS;
    ok = ok && st->cu.cuModuleGetFunction(&cx->fn_sgd_f32, mod, "alien_optim_sgd_f32") == CUDA_SUCCESS;
    ok = ok && st->cu.cuModuleGetFunction(&cx->fn_zero, mod, "alien_optim_zero") == CUDA_SUCCESS;
    if (!ok) {
        st->cu.cuModuleUnload(mod);
        rt_optim_err(errcode, "ERR_CUDA", errbuf, errsz, "cuModuleGetFunction(optim) failed");
        return false;
    }
    st->cu.optim_mod = mod;
    return true;
}

static int rt_optim_kind_arity(int kind) {
    switch (kind) {
        case RT_OPTIM_KIND_G: return 1;
        case RT_OPTIM_KIND_ADAM: return 4;
        case RT_OPTIM_KIND_AMP: return 5;
        case RT_OPTIM_KIND_SGD: return 3;
        default: return 0;
    }
}

static int rt_optim_parse_kind(const char *s) {
    if (strcmp(s, "G") == 0) return RT_OPTIM_KIND_G;
    if (strcmp(s, "ADAM") == 0) return RT_OPTIM_KIND_ADAM;
    if (strcmp(s, "AMP") == 0) return RT_OPTIM_KIND_AMP;
    if (strcmp(s, "SGD") == 0) return RT_OPTIM_KIND_SGD;
    return 0;
}

/* Pointer word (1-based inside the 64 B tensor entry) of each tuple's grad. */
static uint32_t rt_optim_grad_word(int kind) {
    return kind == RT_OPTIM_KIND_G ? 1u : 2u;
}

/* Expected dtype of tuple member j for a list kind (DT_F32 / DT_BF16), or -1
 * when G lists accept either f32 or bf16 grads (uniform per list). */
static int rt_optim_member_dtype(int kind, int j) {
    if (kind == RT_OPTIM_KIND_G) return -1;
    if (kind == RT_OPTIM_KIND_AMP && (j == 1 || j == 4)) return (int)DT_BF16;
    return (int)DT_F32;
}

static RtOptimList *rt_optim_get_list(RtState *st, const char *tok, char *errcode, char *errbuf, size_t errsz) {
    RtOptimCtx *cx = rt_optim_ctx(st, errcode, errbuf, errsz);
    if (!cx) return NULL;
    int lid = 0;
    if (!rt_parse_int(tok, &lid) || lid <= 0 || lid >= RT_OPTIM_MAX_LISTS || !cx->lists[lid].in_use) {
        rt_optim_err(errcode, "ERR_INVALID_ARG", errbuf, errsz, "invalid optimizer list id");
        return NULL;
    }
    return &cx->lists[lid];
}

static int rt_optim_cmp_u64(const void *a, const void *b) {
    uint64_t x = *(const uint64_t *)a, y = *(const uint64_t *)b;
    return (x > y) - (x < y);
}

/* Validates every tuple of a list (live CUDA slots, dtypes, equal numel,
 * all buffers distinct) and returns the grad dtype. */
static bool rt_optim_validate_list(RtState *st, RtOptimList *l, RtDtype *out_grad_dt,
                                   char *errcode, char *errbuf, size_t errsz) {
    size_t nptr = (size_t)l->n_tensors * (size_t)l->arity;
    uint64_t *ptrs = (uint64_t *)malloc((nptr > 0 ? nptr : 1) * sizeof(uint64_t));
    if (!ptrs) { rt_optim_err(errcode, "ERR_OOM", errbuf, errsz, "optim validate alloc failed"); return false; }
    RtDtype gdt = DT_F32;
    bool ok = true;
    RtOptimCtx *cx = (RtOptimCtx *)st->cu.optim_ctx;
    for (int t = 0; t < l->n_tensors && ok; ++t) {
        int64_t numel = -1;
        for (int j = 0; j < l->arity; ++j) {
            uint64_t hh = l->handles[(size_t)t * (size_t)l->arity + (size_t)j];
            RtSlot *s = rt_lookup_handle(st, hh);
            if (!s || !s->is_cuda || s->dev_ptr == 0) {
                if (errcode) strcpy(errcode, "ERR_INVALID_ARG");
                snprintf(errbuf, errsz, "optim list tensor %d member %d is not a live CUDA slot", t, j);
                ok = false; break;
            }
            for (int k = 0; cx && k < RT_OPTIM_MAX_STATES; ++k) {
                if (cx->states[k].h == hh) {
                    if (errcode) strcpy(errcode, "ERR_INVALID_ARG");
                    snprintf(errbuf, errsz, "optim list tensor %d member %d is an optimizer state handle", t, j);
                    ok = false; break;
                }
            }
            if (!ok) break;
            int want = rt_optim_member_dtype(l->kind, j);
            if (want < 0) {
                if (s->dtype != DT_F32 && s->dtype != DT_BF16) {
                    if (errcode) strcpy(errcode, "ERR_INVALID_ARG");
                    snprintf(errbuf, errsz, "optim G list tensor %d must be f32 or bf16", t);
                    ok = false; break;
                }
                if (t == 0) gdt = s->dtype;
                else if (s->dtype != gdt) {
                    if (errcode) strcpy(errcode, "ERR_INVALID_ARG");
                    snprintf(errbuf, errsz, "optim G list mixes f32 and bf16 grads (tensor %d)", t);
                    ok = false; break;
                }
            } else if ((int)s->dtype != want) {
                if (errcode) strcpy(errcode, "ERR_INVALID_ARG");
                snprintf(errbuf, errsz, "optim list tensor %d member %d has the wrong dtype", t, j);
                ok = false; break;
            }
            if (j == 0) numel = s->numel;
            else if (s->numel != numel) {
                if (errcode) strcpy(errcode, "ERR_INVALID_ARG");
                snprintf(errbuf, errsz, "optim list tensor %d members disagree on numel", t);
                ok = false; break;
            }
            ptrs[(size_t)t * (size_t)l->arity + (size_t)j] = (uint64_t)s->dev_ptr;
        }
    }
    if (ok && nptr > 1) {
        qsort(ptrs, nptr, sizeof(uint64_t), rt_optim_cmp_u64);
        for (size_t i = 1; i < nptr; ++i) {
            if (ptrs[i] == ptrs[i - 1]) {
                rt_optim_err(errcode, "ERR_INVALID_ARG", errbuf, errsz,
                             "optim list repeats a buffer (all tuple members must be distinct)");
                ok = false; break;
            }
        }
    }
    free(ptrs);
    if (ok) {
        if (l->kind == RT_OPTIM_KIND_AMP) gdt = DT_BF16;
        else if (l->kind != RT_OPTIM_KIND_G) gdt = DT_F32;
        *out_grad_dt = gdt;
    }
    return ok;
}

/* Re-checks at launch time that every tensor slot baked into the (private)
 * descriptor is still live: a slot keeps its device address for its whole
 * lifetime and freed handles fail the generation check, so a freed or
 * reallocated buffer is refused instead of corrupted on the GPU. */
static bool rt_optim_check_live(RtState *st, RtOptimList *l, char *errcode, char *errbuf, size_t errsz) {
    if (!l->packed || !l->desc_dev) {
        rt_optim_err(errcode, "ERR_INVALID_ARG", errbuf, errsz, "optim list is not packed (OPTIM_PACK_LIST)");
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

/* Only handles minted by OPTIM_STATE_NEW (and still live) are accepted, so an
 * ordinary f32 tensor can never be mistaken for (and corrupted as) the state. */
static RtSlot *rt_optim_state_slot(RtState *st, const char *tok, RtOptimStateReg **out_reg,
                                   char *errcode, char *errbuf, size_t errsz) {
    RtOptimCtx *cx = (RtOptimCtx *)st->cu.optim_ctx;
    uint64_t h = 0;
    RtOptimStateReg *reg = NULL;
    if (cx && rt_parse_u64(tok, &h) && h != 0) {
        for (int i = 0; i < RT_OPTIM_MAX_STATES; ++i) {
            if (cx->states[i].h == h) { reg = &cx->states[i]; break; }
        }
    }
    RtSlot *s = reg ? rt_lookup_handle(st, h) : NULL;
    if (!s || !s->is_cuda || s->dtype != DT_F32 || s->numel < RT_OPTIM_STATE_LANES) {
        rt_optim_err(errcode, "ERR_INVALID_ARG", errbuf, errsz,
                     "optim state must be a CUDA f32 slot from OPTIM_STATE_NEW");
        return NULL;
    }
    if (out_reg) *out_reg = reg;
    return s;
}

/* GradScaler scale must be a normal f32 whose f32 reciprocal is finite. */
static bool rt_optim_scale_ok(double scale) {
    float f = (float)scale;
    return isfinite(scale) && f >= FLT_MIN && isfinite(f) && isfinite((float)(1.0 / (double)f));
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

/* Default per-CTA chunk (elements, multiple of 1024). A100 sweep over GPT-4L
 * (3.3M) and GPT-12L (98M), f32 and AMP: 8192 is best or within noise of the
 * best everywhere (1024: +45% / +28%, 65536: +75% on small models). */
static uint64_t rt_optim_auto_chunk(uint64_t total) {
    (void)total;
    return 8192;
}

static bool rt_optim_pack(RtState *st, RtOptimList *l, uint64_t chunk_req,
                          char *payload, size_t payload_sz,
                          char *errcode, char *errbuf, size_t errsz) {
    if (st->cu.is_capturing) {
        rt_optim_err(errcode, "ERR_INVALID_ARG", errbuf, errsz, "OPTIM_PACK_LIST is not allowed during CUDA Graph capture");
        return false;
    }
    if (l->n_added != l->n_tensors) {
        if (errcode) strcpy(errcode, "ERR_INVALID_ARG");
        snprintf(errbuf, errsz, "optim list has %d of %d tensors", l->n_added, l->n_tensors);
        return false;
    }
    RtDtype gdt = DT_F32;
    if (!rt_optim_validate_list(st, l, &gdt, errcode, errbuf, errsz)) return false;
    uint64_t total = 0;
    for (int t = 0; t < l->n_tensors; ++t) {
        RtSlot *s = rt_lookup_handle(st, l->handles[(size_t)t * (size_t)l->arity]);
        total += (uint64_t)s->numel;
    }
    uint64_t chunk = chunk_req ? chunk_req : rt_optim_auto_chunk(total);
    if (chunk < 1024 || chunk > (1ULL << 24) || (chunk % 1024) != 0) {
        rt_optim_err(errcode, "ERR_INVALID_ARG", errbuf, errsz, "optim chunk must be a multiple of 1024 in [1024, 2^24]");
        return false;
    }
    uint64_t nblk = 0;
    for (int t = 0; t < l->n_tensors; ++t) {
        RtSlot *s = rt_lookup_handle(st, l->handles[(size_t)t * (size_t)l->arity]);
        uint64_t nc = ((uint64_t)s->numel + chunk - 1) / chunk;
        if (nc > 0xFFFFFFFFULL) {
            rt_optim_err(errcode, "ERR_INVALID_ARG", errbuf, errsz, "optim tensor has too many chunks");
            return false;
        }
        nblk += nc;
    }
    bool dummy = (nblk == 0);
    if (dummy) nblk = 1;
    if (nblk > 0x7FFFFFFFULL) {
        rt_optim_err(errcode, "ERR_INVALID_ARG", errbuf, errsz, "optim list needs more than 2^31-1 CTAs; raise the chunk");
        return false;
    }
    uint64_t tens_words = ((uint64_t)l->n_tensors + 1ULL) * 8ULL;
    uint64_t words = 8ULL + tens_words + nblk;          /* uploaded part */
    uint64_t part_off = words * 8ULL;                   /* f64 partials follow (device-only) */
    uint64_t desc_bytes = part_off + nblk * 8ULL;
    uint64_t *host = (uint64_t *)calloc((size_t)words, sizeof(uint64_t));
    if (!host) { rt_optim_err(errcode, "ERR_OOM", errbuf, errsz, "optim descriptor host alloc failed"); return false; }
    uint64_t blk_off = (8ULL + tens_words) * 8ULL;
    host[0] = RT_OPTIM_MAGIC | ((uint64_t)l->kind << 32);
    host[1] = (uint64_t)l->n_tensors;
    host[2] = nblk;
    host[3] = chunk;
    host[4] = 8;
    host[5] = 64;
    host[6] = blk_off;
    uint64_t b = 0;
    for (int t = 0; t < l->n_tensors; ++t) {
        uint64_t *e = host + 8 + (size_t)t * 8;
        RtSlot *s0 = rt_lookup_handle(st, l->handles[(size_t)t * (size_t)l->arity]);
        e[0] = (uint64_t)s0->numel;
        for (int j = 0; j < l->arity; ++j) {
            RtSlot *s = rt_lookup_handle(st, l->handles[(size_t)t * (size_t)l->arity + (size_t)j]);
            e[1 + j] = (uint64_t)s->dev_ptr;
        }
        double wd = l->wd ? l->wd[t] : -1.0;
        memcpy(&e[6], &wd, sizeof(double));
        uint64_t nc = ((uint64_t)s0->numel + chunk - 1) / chunk;
        for (uint64_t c = 0; c < nc; ++c) host[8 + tens_words + b++] = ((uint64_t)t << 32) | c;
    }
    {
        /* Zero-numel dummy entry (index n_tensors) with wd = -1. */
        double wd = -1.0;
        memcpy(&host[8 + (size_t)l->n_tensors * 8 + 6], &wd, sizeof(double));
    }
    if (dummy) host[8 + tens_words] = ((uint64_t)l->n_tensors << 32);

    if (desc_bytes > RT_MAX_SLOT_BYTES) {
        free(host);
        rt_optim_err(errcode, "ERR_INVALID_ARG", errbuf, errsz, "optim descriptor too large");
        return false;
    }
    /* Release a previous descriptor of this list (parked if a live graph uses it). */
    rt_optim_release_desc(st, (RtOptimCtx *)st->cu.optim_ctx, l);
    CUdeviceptr dev = 0;
    size_t alloc = 0;
    if (!rt_cuda_alloc_dev(st, (size_t)desc_bytes, &dev, &alloc)) {
        free(host);
        rt_optim_err(errcode, "ERR_OOM", errbuf, errsz, "optim descriptor device allocation failed");
        return false;
    }
    CUresult r = rt_cuda_sync(st);
    if (r == CUDA_SUCCESS) r = st->cu.cuMemcpyHtoD_v2(dev, host, (size_t)words * sizeof(uint64_t));
    free(host);
    if (r != CUDA_SUCCESS) {
        rt_cuda_free_dev(st, dev, alloc);
        if (errcode) strcpy(errcode, "ERR_CUDA");
        snprintf(errbuf, errsz, "optim descriptor upload failed: %d", r);
        return false;
    }
    st->active_bytes += (size_t)desc_bytes;
    if (st->active_bytes > st->peak_bytes) st->peak_bytes = st->active_bytes;
    l->packed = true;
    l->desc_dev = dev;
    l->desc_alloc = alloc;
    l->desc_bytes = desc_bytes;
    l->blk_off = blk_off;
    l->part_off = part_off;
    l->graph_mask = 0;
    l->chunk = chunk;
    l->total_numel = total;
    l->n_blocks = (uint32_t)nblk;
    l->grad_dt = gdt;
    snprintf(payload, payload_sz, "%u %" PRIu64 " %" PRIu64 " %" PRIu64, l->n_blocks, total, chunk, desc_bytes);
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

/* Host step-order rules for an optimizer launch (see RtOptimStateReg). The
 * scaler needs GRAD_NORM's inf/NaN detection, so USE_SCALER / SCALER_UPDATE
 * require USE_NORM; a USE_NORM launch needs a fresh, fully finalized norm. */
static bool rt_optim_check_round(const RtOptimStateReg *reg, uint32_t flags,
                                 char *errcode, char *errbuf, size_t errsz) {
    if ((flags & (RT_OPTIM_F_USE_SCALER | RT_OPTIM_F_SCALER_UPDATE)) && !(flags & RT_OPTIM_F_USE_NORM)) {
        rt_optim_err(errcode, "ERR_INVALID_ARG", errbuf, errsz,
                     "USE_SCALER / SCALER_UPDATE require USE_NORM (GRAD_NORM provides found_inf)");
        return false;
    }
    if (!(flags & RT_OPTIM_F_USE_NORM)) return true;
    if (reg->norm_pending) {
        rt_optim_err(errcode, "ERR_INVALID_ARG", errbuf, errsz,
                     "GRAD_NORM partials (NO_FINALIZE) are not finalized: the finalizing GRAD_NORM must be the last norm launch");
        return false;
    }
    if (reg->norm_round == reg->adv_round) {
        rt_optim_err(errcode, "ERR_INVALID_ARG", errbuf, errsz,
                     "no fresh GRAD_NORM since this state last advanced: run GRAD_NORM every step and make the "
                     "advancing optimizer launch the step's last (others NO_ADVANCE)");
        return false;
    }
    return true;
}

/* Records a successful optimizer launch in the step-order bookkeeping. */
static void rt_optim_note_opt(RtOptimStateReg *reg, uint32_t flags) {
    if ((flags & RT_OPTIM_F_USE_NORM) && !(flags & RT_OPTIM_F_NO_ADVANCE)) reg->adv_round = reg->norm_round;
}

static bool rt_optim_grad_norm(RtState *st, RtOptimList *l, RtSlot *state, RtOptimStateReg *reg,
                               float max_norm, uint32_t flags, char *errcode, char *errbuf, size_t errsz) {
    RtOptimCtx *cx = (RtOptimCtx *)st->cu.optim_ctx;
    if (!rt_optim_check_live(st, l, errcode, errbuf, errsz)) return false;
    if ((flags & ~RT_OPTIM_N_ALL) != 0) {
        rt_optim_err(errcode, "ERR_INVALID_ARG", errbuf, errsz, "unknown OPTIM_MULTI_GRAD_NORM flags");
        return false;
    }
    if (!(max_norm >= 0.0f) || isinf(max_norm)) {
        rt_optim_err(errcode, "ERR_INVALID_ARG", errbuf, errsz, "max_norm must be finite and >= 0 (0 = no clipping)");
        return false;
    }
    CUdeviceptr pblk = l->desc_dev + (CUdeviceptr)l->blk_off;
    CUdeviceptr ptens = l->desc_dev + 64;
    uint64_t chunk = l->chunk;
    CUdeviceptr pst = state->dev_ptr;
    uint32_t nb = l->n_blocks;
    uint32_t gword = rt_optim_grad_word(l->kind);
    CUdeviceptr ppart = l->desc_dev + (CUdeviceptr)l->part_off;
    void *params[9] = { &pblk, &ptens, &chunk, &pst, &nb, &gword, &max_norm, &flags, &ppart };
    CUfunction fn = (l->grad_dt == DT_BF16) ? cx->fn_gnorm_bf16 : cx->fn_gnorm_f32;
    if (!rt_optim_launch(st, fn, l, params, "OPTIM_MULTI_GRAD_NORM", errcode, errbuf, errsz)) return false;
    if (flags & RT_OPTIM_N_NO_FINALIZE) {
        reg->norm_pending = true;
    } else {
        reg->norm_pending = false;
        reg->norm_round++;
    }
    return true;
}

static bool rt_optim_adamw(RtState *st, RtOptimList *l, RtSlot *state, RtOptimStateReg *reg,
                           double lr, double b1, double b2, double eps, double wd, uint32_t flags,
                           char *errcode, char *errbuf, size_t errsz) {
    RtOptimCtx *cx = (RtOptimCtx *)st->cu.optim_ctx;
    if (!rt_optim_check_live(st, l, errcode, errbuf, errsz)) return false;
    if (l->kind != RT_OPTIM_KIND_ADAM && l->kind != RT_OPTIM_KIND_AMP) {
        rt_optim_err(errcode, "ERR_INVALID_ARG", errbuf, errsz, "OPTIM_MULTI_ADAMW needs an ADAM or AMP list");
        return false;
    }
    if ((flags & ~RT_OPTIM_F_ALL) != 0) {
        rt_optim_err(errcode, "ERR_INVALID_ARG", errbuf, errsz, "unknown OPTIM_MULTI_ADAMW flags");
        return false;
    }
    if (!isfinite(lr) || lr < 0.0 || !(b1 >= 0.0 && b1 < 1.0) || !(b2 >= 0.0 && b2 < 1.0) ||
        !(eps >= 0.0) || isinf(eps) || !(wd >= 0.0) || isinf(wd)) {
        rt_optim_err(errcode, "ERR_INVALID_ARG", errbuf, errsz, "bad AdamW hyperparameters");
        return false;
    }
    if (!rt_optim_check_round(reg, flags, errcode, errbuf, errsz)) return false;
    CUdeviceptr pblk = l->desc_dev + (CUdeviceptr)l->blk_off;
    CUdeviceptr ptens = l->desc_dev + 64;
    uint64_t chunk = l->chunk;
    CUdeviceptr pst = state->dev_ptr;
    uint32_t nb = l->n_blocks;
    void *params[11] = { &pblk, &ptens, &chunk, &pst, &nb, &flags, &lr, &b1, &b2, &eps, &wd };
    CUfunction fn = (l->kind == RT_OPTIM_KIND_AMP) ? cx->fn_adamw_amp : cx->fn_adamw_f32;
    if (!rt_optim_launch(st, fn, l, params, "OPTIM_MULTI_ADAMW", errcode, errbuf, errsz)) return false;
    rt_optim_note_opt(reg, flags);
    return true;
}

static bool rt_optim_sgd(RtState *st, RtOptimList *l, RtSlot *state, RtOptimStateReg *reg,
                         double lr, double mom, double damp, double wd, uint32_t flags,
                         char *errcode, char *errbuf, size_t errsz) {
    RtOptimCtx *cx = (RtOptimCtx *)st->cu.optim_ctx;
    if (!rt_optim_check_live(st, l, errcode, errbuf, errsz)) return false;
    if (l->kind != RT_OPTIM_KIND_SGD) {
        rt_optim_err(errcode, "ERR_INVALID_ARG", errbuf, errsz, "OPTIM_MULTI_SGD needs an SGD list");
        return false;
    }
    if ((flags & ~RT_OPTIM_F_ALL) != 0) {
        rt_optim_err(errcode, "ERR_INVALID_ARG", errbuf, errsz, "unknown OPTIM_MULTI_SGD flags");
        return false;
    }
    if (!isfinite(lr) || lr < 0.0 || !(mom >= 0.0) || isinf(mom) || !isfinite(damp) ||
        !(wd >= 0.0) || isinf(wd) || ((flags & RT_OPTIM_F_DECOUPLED) && (mom <= 0.0 || damp != 0.0))) {
        rt_optim_err(errcode, "ERR_INVALID_ARG", errbuf, errsz,
                     "bad SGD hyperparameters (nesterov needs momentum > 0 and dampening = 0)");
        return false;
    }
    if (!rt_optim_check_round(reg, flags, errcode, errbuf, errsz)) return false;
    CUdeviceptr pblk = l->desc_dev + (CUdeviceptr)l->blk_off;
    CUdeviceptr ptens = l->desc_dev + 64;
    uint64_t chunk = l->chunk;
    CUdeviceptr pst = state->dev_ptr;
    uint32_t nb = l->n_blocks;
    void *params[10] = { &pblk, &ptens, &chunk, &pst, &nb, &flags, &lr, &mom, &damp, &wd };
    if (!rt_optim_launch(st, cx->fn_sgd_f32, l, params, "OPTIM_MULTI_SGD", errcode, errbuf, errsz)) return false;
    rt_optim_note_opt(reg, flags);
    return true;
}

static bool rt_optim_zero(RtState *st, RtOptimList *l, char *errcode, char *errbuf, size_t errsz) {
    RtOptimCtx *cx = (RtOptimCtx *)st->cu.optim_ctx;
    if (!rt_optim_check_live(st, l, errcode, errbuf, errsz)) return false;
    CUdeviceptr pblk = l->desc_dev + (CUdeviceptr)l->blk_off;
    CUdeviceptr ptens = l->desc_dev + 64;
    uint64_t chunk = l->chunk;
    uint32_t word = rt_optim_grad_word(l->kind);
    uint32_t esize = (l->grad_dt == DT_BF16) ? 2u : 4u;
    void *params[5] = { &pblk, &ptens, &chunk, &word, &esize };
    return rt_optim_launch(st, cx->fn_zero, l, params, "OPTIM_MULTI_ZERO", errcode, errbuf, errsz);
}

/* Host image of the GPU-resident state (byte offsets documented above). */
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

_Static_assert(sizeof(RtOptimStateImg) == RT_OPTIM_STATE_LANES * 4, "optim state image size");
_Static_assert(offsetof(RtOptimStateImg, opt_ticket) == 28, "optim state opt_ticket offset");
_Static_assert(offsetof(RtOptimStateImg, beta1_pow) == 32, "optim state beta1_pow offset");
_Static_assert(offsetof(RtOptimStateImg, step) == 48, "optim state step offset");
_Static_assert(offsetof(RtOptimStateImg, scale) == 52, "optim state scale offset");
_Static_assert(offsetof(RtOptimStateImg, growth_factor) == 64, "optim state growth offset");
_Static_assert(offsetof(RtOptimStateImg, norm_sq) == 72, "optim state norm_sq offset");
_Static_assert(offsetof(RtOptimStateImg, backoff_factor) == 80, "optim state backoff offset");
_Static_assert(offsetof(RtOptimStateImg, lr) == 88, "optim state lr offset");

static bool rt_optim_state_io(RtState *st, RtSlot *s, RtOptimStateImg *img, bool upload,
                              char *errcode, char *errbuf, size_t errsz) {
    if (st->cu.is_capturing) {
        rt_optim_err(errcode, "ERR_INVALID_ARG", errbuf, errsz, "optim state host I/O is not allowed during CUDA Graph capture");
        return false;
    }
    if (rt_cuda_sync(st) != CUDA_SUCCESS) {
        rt_optim_err(errcode, "ERR_SESSION_POISONED", errbuf, errsz, "CUDA sync before optim state I/O failed");
        return false;
    }
    CUresult r = upload ? st->cu.cuMemcpyHtoD_v2(s->dev_ptr, img, sizeof(*img))
                        : st->cu.cuMemcpyDtoH_v2(img, s->dev_ptr, sizeof(*img));
    if (r != CUDA_SUCCESS) {
        if (errcode) strcpy(errcode, "ERR_CUDA");
        snprintf(errbuf, errsz, "optim state %s failed: %d", upload ? "upload" : "download", r);
        return false;
    }
    return true;
}

/* -------------------------------------------------------------------------
 * RPC dispatcher. Returns 1 = handled OK, -1 = handled ERROR, 0 = unknown verb.
 * ------------------------------------------------------------------------- */

static int rt_cuda_train_try_dispatch(RtState *st, const char *verb, char **toks, int ntoks,
                                       char *errcode, char *errbuf, size_t errsz) {
    if (strcmp(verb, "CUDA_CROSS_ENTROPY_FWD_BWD") == 0) {
        RtOptimCtx *cx = rt_optim_ctx(st, errcode, errbuf, errsz);
        return cx && rt_train_xent(st, &cx->train, toks, ntoks, errcode, errbuf, errsz) ? 1 : -1;
    }
    /* Reuse the XFORM fused backward kernels, including stride/alias validation. */
    bool swiglu = strcmp(verb, "CUDA_SWIGLU_BWD") == 0;
    if (!swiglu && strcmp(verb, "CUDA_RMSNORM_RESIDUAL_BWD") != 0) return 0;
    if (!st->is_cuda || !st->cu.loaded) {
        rt_optim_err(errcode, "ERR_NO_CUDA", errbuf, errsz, "fused backward requires the CUDA backend");
        return -1;
    }
    bool ok = swiglu ? rt_xf_swiglu_bwd(st, toks, ntoks, errcode, errbuf, errsz)
                     : rt_xf_rmsnorm_bwd(st, toks, ntoks, errcode, errbuf, errsz);
    return ok ? 1 : -1;
}

static int rt_cuda_optim_try_dispatch(RtState *st, const char *verb, char **toks, int ntoks,
                                      char *payload, size_t payload_sz,
                                      char *errcode, char *errbuf, size_t errsz) {
    bool fused_adamw = false;
    if (strncmp(verb, "CUDA_", 5) == 0) {
        if (strcmp(verb, "CUDA_ADAMW_FUSED_STEP") == 0) {
            fused_adamw = true;
            verb = "OPTIM_MULTI_ADAMW";
        } else if (strcmp(verb, "CUDA_CLIP_GRAD_NORM_FUSED") == 0) {
            verb = "OPTIM_MULTI_GRAD_NORM";
        } else {
            payload[0] = '\0';
            return rt_cuda_train_try_dispatch(st, verb, toks, ntoks, errcode, errbuf, errsz);
        }
    } else if (strncmp(verb, "OPTIM_", 6) != 0) {
        return 0;
    }
    payload[0] = '\0';
    if (!rt_cuda_ensure_optim_mod(st, errcode, errbuf, errsz)) return -1;
    RtOptimCtx *cx = (RtOptimCtx *)st->cu.optim_ctx;

    if (strcmp(verb, "OPTIM_LIST_NEW") == 0) {
        int n = 0;
        int kind = ntoks == 5 ? rt_optim_parse_kind(toks[3]) : 0;
        if (kind == 0 || !rt_parse_int(toks[4], &n) || n < 0 || n > RT_OPTIM_MAX_TENSORS) {
            rt_optim_err(errcode, "ERR_PARSE", errbuf, errsz, "OPTIM_LIST_NEW expects <G|ADAM|AMP|SGD> <n_tensors>");
            return -1;
        }
        int lid = -1;
        for (int i = 1; i < RT_OPTIM_MAX_LISTS; ++i) {
            if (!cx->lists[i].in_use) { lid = i; break; }
        }
        if (lid < 0) { rt_optim_err(errcode, "ERR_OOM", errbuf, errsz, "too many optimizer lists"); return -1; }
        RtOptimList *l = &cx->lists[lid];
        memset(l, 0, sizeof(*l));
        l->kind = kind;
        l->arity = rt_optim_kind_arity(kind);
        l->n_tensors = n;
        size_t nh = (size_t)n * (size_t)l->arity;
        l->handles = (uint64_t *)calloc(nh > 0 ? nh : 1, sizeof(uint64_t));
        l->wd = (double *)malloc((n > 0 ? (size_t)n : 1) * sizeof(double));
        if (!l->handles || !l->wd) {
            free(l->handles); free(l->wd);
            memset(l, 0, sizeof(*l));
            rt_optim_err(errcode, "ERR_OOM", errbuf, errsz, "optim list allocation failed");
            return -1;
        }
        for (int i = 0; i < n; ++i) l->wd[i] = -1.0;
        l->in_use = true;
        snprintf(payload, payload_sz, "%d", lid);
        return 1;
    }
    if (strcmp(verb, "OPTIM_LIST_ADD") == 0) {
        if (ntoks < 4) { rt_optim_err(errcode, "ERR_PARSE", errbuf, errsz, "OPTIM_LIST_ADD expects <lid> <handles...>"); return -1; }
        RtOptimList *l = rt_optim_get_list(st, toks[3], errcode, errbuf, errsz);
        if (!l) return -1;
        int nh = ntoks - 4;
        if (nh % l->arity != 0 || l->n_added + nh / l->arity > l->n_tensors) {
            rt_optim_err(errcode, "ERR_INVALID_ARG", errbuf, errsz, "OPTIM_LIST_ADD handle count must be whole tuples within n_tensors");
            return -1;
        }
        size_t base = (size_t)l->n_added * (size_t)l->arity;
        for (int i = 0; i < nh; ++i) {
            uint64_t h = 0;
            if (!rt_parse_u64(toks[4 + i], &h) || !rt_lookup_handle(st, h)) {
                rt_optim_err(errcode, "ERR_INVALID_ARG", errbuf, errsz, "OPTIM_LIST_ADD got an invalid handle");
                return -1;
            }
            l->handles[base + (size_t)i] = h;
        }
        l->n_added += nh / l->arity;
        snprintf(payload, payload_sz, "%d", l->n_added);
        return 1;
    }
    if (strcmp(verb, "OPTIM_LIST_WD") == 0) {
        int start = 0;
        if (ntoks < 5 || !rt_parse_int(toks[4], &start)) {
            rt_optim_err(errcode, "ERR_PARSE", errbuf, errsz, "OPTIM_LIST_WD expects <lid> <start> <wd...>");
            return -1;
        }
        RtOptimList *l = rt_optim_get_list(st, toks[3], errcode, errbuf, errsz);
        if (!l) return -1;
        if (l->packed) {
            rt_optim_err(errcode, "ERR_INVALID_ARG", errbuf, errsz,
                         "OPTIM_LIST_WD must precede OPTIM_PACK_LIST (weight decay is baked into the descriptor)");
            return -1;
        }
        int nv = ntoks - 5;
        if (start < 0 || start > l->n_tensors || nv > l->n_tensors - start) {
            rt_optim_err(errcode, "ERR_INVALID_ARG", errbuf, errsz, "OPTIM_LIST_WD range out of bounds");
            return -1;
        }
        for (int i = 0; i < nv; ++i) {
            double w = 0.0;
            if (!rt_optim_parse_f64(toks[5 + i], &w) || isnan(w) || isinf(w)) {
                rt_optim_err(errcode, "ERR_PARSE", errbuf, errsz, "OPTIM_LIST_WD bad weight decay");
                return -1;
            }
            l->wd[start + i] = w < 0.0 ? -1.0 : w;
        }
        snprintf(payload, payload_sz, "%d", nv);
        return 1;
    }
    if (strcmp(verb, "OPTIM_PACK_LIST") == 0) {
        uint64_t chunk = 0;
        if (ntoks < 4 || ntoks > 5 || (ntoks == 5 && !rt_parse_u64(toks[4], &chunk))) {
            rt_optim_err(errcode, "ERR_PARSE", errbuf, errsz, "OPTIM_PACK_LIST expects <lid> [chunk]");
            return -1;
        }
        RtOptimList *l = rt_optim_get_list(st, toks[3], errcode, errbuf, errsz);
        if (!l) return -1;
        if (!st->cu.is_capturing) rt_optim_reap_zombies(st, cx);
        return rt_optim_pack(st, l, chunk, payload, payload_sz, errcode, errbuf, errsz) ? 1 : -1;
    }
    if (strcmp(verb, "OPTIM_LIST_FREE") == 0) {
        if (ntoks != 4) { rt_optim_err(errcode, "ERR_PARSE", errbuf, errsz, "OPTIM_LIST_FREE expects <lid>"); return -1; }
        RtOptimList *l = rt_optim_get_list(st, toks[3], errcode, errbuf, errsz);
        if (!l) return -1;
        if (st->cu.is_capturing) {
            rt_optim_err(errcode, "ERR_INVALID_ARG", errbuf, errsz, "OPTIM_LIST_FREE is not allowed during CUDA Graph capture");
            return -1;
        }
        rt_optim_release_desc(st, cx, l);
        rt_optim_list_reset(l);
        rt_optim_reap_zombies(st, cx);
        return 1;
    }
    if (strcmp(verb, "OPTIM_STATE_NEW") == 0) {
        double scale = 1.0, growth = 2.0, backoff = 0.5;
        int interval = 2000;
        if (ntoks != 7 || !rt_optim_parse_f64(toks[3], &scale) || !rt_optim_parse_f64(toks[4], &growth) ||
            !rt_optim_parse_f64(toks[5], &backoff) || !rt_parse_int(toks[6], &interval)) {
            rt_optim_err(errcode, "ERR_PARSE", errbuf, errsz,
                         "OPTIM_STATE_NEW expects <init_scale> <growth_factor> <backoff_factor> <growth_interval>");
            return -1;
        }
        if (!rt_optim_scale_ok(scale) || !(growth > 1.0) || !isfinite(growth) ||
            !(backoff > 0.0 && backoff < 1.0) || interval <= 0) {
            rt_optim_err(errcode, "ERR_INVALID_ARG", errbuf, errsz, "bad GradScaler parameters");
            return -1;
        }
        if (st->cu.is_capturing) {
            rt_optim_err(errcode, "ERR_INVALID_ARG", errbuf, errsz, "OPTIM_STATE_NEW is not allowed during CUDA Graph capture");
            return -1;
        }
        int reg = -1;
        for (int i = 0; i < RT_OPTIM_MAX_STATES && reg < 0; ++i) {
            if (cx->states[i].h == 0 || !rt_lookup_handle(st, cx->states[i].h)) reg = i;
        }
        if (reg < 0) { rt_optim_err(errcode, "ERR_OOM", errbuf, errsz, "too many live optimizer states"); return -1; }
        uint64_t h = 0;
        char ebuf[160] = {0};
        int slot = rt_alloc_slot_ex(st, DT_F32, RT_OPTIM_STATE_LANES, false, &h, ebuf, sizeof(ebuf));
        if (slot < 0) {
            if (errcode) strcpy(errcode, "ERR_OOM");
            snprintf(errbuf, errsz, "optim state alloc failed: %s", ebuf);
            return -1;
        }
        RtOptimStateImg img;
        memset(&img, 0, sizeof(img));
        img.clip_coef = 1.0f;
        img.beta1_pow = 1.0;
        img.beta2_pow = 1.0;
        img.scale = (float)scale;
        img.growth_interval = (uint32_t)interval;
        img.growth_factor = growth;
        img.backoff_factor = backoff;
        if (!rt_optim_state_io(st, &st->slots[slot], &img, true, errcode, errbuf, errsz)) {
            rt_free_slot_idx(st, slot);
            return -1;
        }
        memset(&cx->states[reg], 0, sizeof(cx->states[reg]));
        cx->states[reg].h = h;
        snprintf(payload, payload_sz, "%" PRIu64, h);
        return 1;
    }
    if (strcmp(verb, "OPTIM_STATE_READ") == 0) {
        if (ntoks != 4) { rt_optim_err(errcode, "ERR_PARSE", errbuf, errsz, "OPTIM_STATE_READ expects <state>"); return -1; }
        RtSlot *s = rt_optim_state_slot(st, toks[3], NULL, errcode, errbuf, errsz);
        if (!s) return -1;
        RtOptimStateImg img;
        if (!rt_optim_state_io(st, s, &img, false, errcode, errbuf, errsz)) return -1;
        /* fabs() strips the NaN sign bit so clients always see "nan", never "-nan". */
        double tn = isnan(img.total_norm) ? fabs((double)img.total_norm) : (double)img.total_norm;
        double cc = isnan(img.clip_coef) ? fabs((double)img.clip_coef) : (double)img.clip_coef;
        double nsq = isnan(img.norm_sq) ? fabs((double)img.norm_sq) : (double)img.norm_sq;
        snprintf(payload, payload_sz, "%.9g %.9g %.9g %.9g %.9g %u %u %.9g",
                 tn, (double)img.found_inf, cc, (double)img.step, (double)img.scale,
                 img.growth_tracker, img.skipped, nsq);
        return 1;
    }
    if (strcmp(verb, "OPTIM_STATE_SET") == 0) {
        double v = 0.0;
        if (ntoks != 6 || !rt_optim_parse_f64(toks[5], &v) || !isfinite(v)) {
            rt_optim_err(errcode, "ERR_PARSE", errbuf, errsz, "OPTIM_STATE_SET expects <state> <lr|scale> <value>");
            return -1;
        }
        RtSlot *s = rt_optim_state_slot(st, toks[3], NULL, errcode, errbuf, errsz);
        if (!s) return -1;
        RtOptimStateImg img;
        if (!rt_optim_state_io(st, s, &img, false, errcode, errbuf, errsz)) return -1;
        if (strcmp(toks[4], "lr") == 0 && v >= 0.0) {
            img.lr = v;
        } else if (strcmp(toks[4], "scale") == 0 && rt_optim_scale_ok(v)) {
            img.scale = (float)v;
        } else {
            rt_optim_err(errcode, "ERR_INVALID_ARG", errbuf, errsz, "OPTIM_STATE_SET field must be lr (>= 0) or scale (normal f32 > 0)");
            return -1;
        }
        return rt_optim_state_io(st, s, &img, true, errcode, errbuf, errsz) ? 1 : -1;
    }
    if (strcmp(verb, "OPTIM_MULTI_GRAD_NORM") == 0) {
        double max_norm = 0.0;
        uint64_t flags = 0;
        if (ntoks != 7 || !rt_optim_parse_f64(toks[5], &max_norm) || !rt_parse_u64(toks[6], &flags) || flags > 0xFFFFFFFFULL) {
            rt_optim_err(errcode, "ERR_PARSE", errbuf, errsz, "OPTIM_MULTI_GRAD_NORM expects <lid> <state> <max_norm> <flags>");
            return -1;
        }
        RtOptimList *l = rt_optim_get_list(st, toks[3], errcode, errbuf, errsz);
        if (!l) return -1;
        RtOptimStateReg *reg = NULL;
        RtSlot *s = rt_optim_state_slot(st, toks[4], &reg, errcode, errbuf, errsz);
        if (!s) return -1;
        return rt_optim_grad_norm(st, l, s, reg, (float)max_norm, (uint32_t)flags, errcode, errbuf, errsz) ? 1 : -1;
    }
    if (strcmp(verb, "OPTIM_MULTI_ADAMW") == 0) {
        double lr = 0, b1 = 0, b2 = 0, eps = 0, wd = 0;
        uint64_t flags = 0;
        if (ntoks != 11 || !rt_optim_parse_f64(toks[5], &lr) || !rt_optim_parse_f64(toks[6], &b1) ||
            !rt_optim_parse_f64(toks[7], &b2) || !rt_optim_parse_f64(toks[8], &eps) ||
            !rt_optim_parse_f64(toks[9], &wd) || !rt_parse_u64(toks[10], &flags) || flags > 0xFFFFFFFFULL) {
            rt_optim_err(errcode, "ERR_PARSE", errbuf, errsz,
                         "OPTIM_MULTI_ADAMW expects <lid> <state> <lr> <beta1> <beta2> <eps> <wd> <flags>");
            return -1;
        }
        RtOptimList *l = rt_optim_get_list(st, toks[3], errcode, errbuf, errsz);
        if (!l) return -1;
        RtOptimStateReg *reg = NULL;
        RtSlot *s = rt_optim_state_slot(st, toks[4], &reg, errcode, errbuf, errsz);
        if (!s) return -1;
        if (fused_adamw) flags |= RT_OPTIM_F_DECOUPLED;
        return rt_optim_adamw(st, l, s, reg, lr, b1, b2, eps, wd, (uint32_t)flags, errcode, errbuf, errsz) ? 1 : -1;
    }
    if (strcmp(verb, "OPTIM_MULTI_SGD") == 0) {
        double lr = 0, mom = 0, damp = 0, wd = 0;
        uint64_t flags = 0;
        if (ntoks != 10 || !rt_optim_parse_f64(toks[5], &lr) || !rt_optim_parse_f64(toks[6], &mom) ||
            !rt_optim_parse_f64(toks[7], &damp) || !rt_optim_parse_f64(toks[8], &wd) ||
            !rt_parse_u64(toks[9], &flags) || flags > 0xFFFFFFFFULL) {
            rt_optim_err(errcode, "ERR_PARSE", errbuf, errsz,
                         "OPTIM_MULTI_SGD expects <lid> <state> <lr> <momentum> <dampening> <wd> <flags>");
            return -1;
        }
        RtOptimList *l = rt_optim_get_list(st, toks[3], errcode, errbuf, errsz);
        if (!l) return -1;
        RtOptimStateReg *reg = NULL;
        RtSlot *s = rt_optim_state_slot(st, toks[4], &reg, errcode, errbuf, errsz);
        if (!s) return -1;
        return rt_optim_sgd(st, l, s, reg, lr, mom, damp, wd, (uint32_t)flags, errcode, errbuf, errsz) ? 1 : -1;
    }
    if (strcmp(verb, "OPTIM_MULTI_ZERO") == 0) {
        if (ntoks != 4) { rt_optim_err(errcode, "ERR_PARSE", errbuf, errsz, "OPTIM_MULTI_ZERO expects <lid>"); return -1; }
        RtOptimList *l = rt_optim_get_list(st, toks[3], errcode, errbuf, errsz);
        if (!l) return -1;
        return rt_optim_zero(st, l, errcode, errbuf, errsz) ? 1 : -1;
    }
    rt_optim_err(errcode, "ERR_PARSE", errbuf, errsz, "unknown OPTIM_* verb");
    return -1;
}

#endif /* ALIEN_ML_RT_CUDA_OPTIM_H */
